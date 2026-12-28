extends Node3D
## The nave of Lincoln Cathedral, at its true size times SCALE. Everything here stays put
## except the chairs, which go over when a ball or the moon gets to them.
##
## Real places in this code are metres east of the first pillars, metres north of the middle
## line, and metres up. In the course, east is -z and north is -x. `spot()` does the sums.
## The model has its light in it already: see hole-ideas/lincoln-nave/models/ in the project
## folder, make_nave.py and then bake_nave.py.

const SCALE := 1.6
const BAY := 7.8
const CROSSING := 54.6
const SCREEN := 66.0
const AISLE := 11.42
## The chairs: rows along the nave, and seats each side of the middle.
const ROWS := 44
const SEATS := 7
const FIRST_ROW := 4.0
const ROW := 1.02
const AISLE_SEAT := 1.35
const SEAT := 0.52
## How much of its speed a ball keeps for every chair it knocks over.
const KEEPS := 0.9
const GENTLE := 2.4

const NAVE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float shaded = 0.0;
void fragment() {
	vec3 own = texture(picture, UV).rgb * tint.rgb;
	vec3 lit = texture(light, UV2).rgb;
	lit = lit * lit * 5.0;
	lit = mix(lit, vec3(dot(lit, vec3(0.3, 0.55, 0.15))), 0.38);
	vec3 all = 1.0 - exp(-own * lit * 1.9);
	all = mix(all, own * 1.6, glow);
	// Things that move only show as a shadow on the floor.
	ALBEDO = all * shaded;
	EMISSION = all * (1.0 - shaded);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
## The floor is one sheet, so it has to stop where the cup is or it lies across it.
const CUT := ["void fragment() {", """uniform vec2 cup = vec2(0.0, 9999.0);
varying vec3 on_floor;
void vertex() {
	on_floor = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (distance(on_floor.xz, cup) < 1.0) {
		discard;
	}"""]
const CLOTH := """
shader_type spatial;
uniform vec4 tint : source_color;
void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
"""

static var _model := {}
static var _shaders := {}

var _course: Course
var _chairs: Array[MultiMesh] = []
var _stood: Array[Transform3D] = []
## What a chair is doing: {"i", "at", "long", "from", "to", "high", "spin"}, and which are down.
var _falling: Array[Dictionary] = []
var _down := PackedByteArray()
var _due: Array[Array] = []


static func spot(east: float, north: float, up := 0.0) -> Vector3:
	return Vector3(-north, up, -east) * SCALE


func setup(piece: Piece) -> void:
	_course = piece.course
	if _model.is_empty() and not _read():
		_course.problem.emit("The model lincoln-nave.glb doesn't work")
	for each: Dictionary in _course.data.pieces:
		if each.type == "green":
			(_model.cathedral_floor as Mesh).surface_get_material(0).set_shader_parameter("cup", Vector2(each.at[0] + each.cup[0], each.at[2] + each.cup[1]))
	_put_up()
	_solids()
	_set_out_chairs()
	_turf()


func _ready() -> void:
	# After the course has cleared out the last hole's zones.
	_add_zone.call_deferred()


func _add_zone() -> void:
	if is_inside_tree():
		Surfaces.add_zone(name + "-stone", "stone", global_transform.translated_local(Vector3(0, 0, -50)), Vector3(60, 30, 140))


func _read() -> bool:
	var folder := _course.gadget_folder.path_join("../models")
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var path := folder.path_join("lincoln-nave.glb").simplify_path()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return false
	var made := document.generate_scene(state)
	for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var lamp := Image.new()
		var file := folder.path_join("lincoln-nave-%s.webp" % each.name).simplify_path()
		var light: Texture2D = null
		if FileAccess.file_exists(file) and lamp.load(file) == OK:
			light = ImageTexture.create_from_image(lamp)
		for i in each.mesh.get_surface_count():
			var plain := each.mesh.surface_get_material(i) as BaseMaterial3D
			var floor_ := str(each.name).ends_with("floor")
			var look := paint(NAVE.replace(CUT[0], CUT[1]) if light and floor_ else NAVE if light else CLOTH)
			if light:
				look.set_shader_parameter("picture", plain.albedo_texture)
				look.set_shader_parameter("light", light)
				look.set_shader_parameter("glow", 1.0 if plain.resource_name.begins_with("StainedGlass") else 0.0)
				look.set_shader_parameter("shaded", 0.45 if floor_ else 0.0)
			look.set_shader_parameter("tint", plain.albedo_color)
			each.mesh.surface_set_material(i, look)
			if plain.albedo_texture:
				_model["picture_" + plain.resource_name] = plain.albedo_texture
			if each.name == "moon":
				_model["moon_picture"] = plain.albedo_texture
		_model[str(each.name)] = each.mesh
	made.free()
	return true


static func paint(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	return made


static func part(called: String) -> Variant:
	return _model.get(called)


func _put_up() -> void:
	var stand := Node3D.new()
	stand.basis = Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * SCALE)
	add_child(stand)
	for called: String in ["nave_bay", "nave_floor", "cathedral_crossing", "cathedral_west", "choir_screen", "organ", "cathedral_floor"]:
		if not _model.has(called):
			continue
		for i in 7 if called.begins_with("nave") else 1:
			var shown := MeshInstance3D.new()
			shown.mesh = _model[called]
			shown.position.x = BAY * i
			# The light is in the paint, and nothing here keeps it off the balls.
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stand.add_child(shown)


func _solids() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var box := func(from: Vector2, to: Vector2, low: float, high: float) -> void:
		var a := spot(from.x, from.y, low)
		var b := spot(to.x, to.y, high)
		Build.collision(body, Build.box_shape((b - a).abs()), (a + b) / 2.0)
	# The floor, all but the green.
	var g0 := 62.0
	var g1 := 68.75
	var side := 2.1875
	box.call(Vector2(-10, -20), Vector2(g0, 20), -4.0, 0.0)
	box.call(Vector2(g0, side), Vector2(76, 20), -4.0, 0.0)
	box.call(Vector2(g0, -20), Vector2(76, -side), -4.0, 0.0)
	box.call(Vector2(g1, -side), Vector2(76, side), -4.0, 0.0)
	# Walls, several metres thick so that nothing gets through, and a ceiling.
	for way: float in [-1.0, 1.0]:
		box.call(Vector2(-10, AISLE * way), Vector2(76, (AISLE + 5.0) * way), -1.0, 26.0)
		box.call(Vector2(SCREEN, 0.9 * way), Vector2(76, 13.0 * way), 0.0, 26.0)
	box.call(Vector2(-10, -13), Vector2(-5, 13), -1.0, 26.0)
	box.call(Vector2(68.7, -2), Vector2(76, 2), -1.0, 26.0)
	box.call(Vector2(SCREEN, -1), Vector2(76, 1), 3.3, 26.0)
	box.call(Vector2(-10, -13), Vector2(76, 13), 14.0, 17.0)
	# The pillars, and the four great ones round the crossing.
	for way: float in [-1.0, 1.0]:
		for i in 8:
			var big := i == 7
			var thick := (1.85 if big else 1.06) * SCALE
			Build.collision(body, Build.cone_shape(thick, 24.0, thick), spot(CROSSING if big else BAY * i, (6.9 if big else 6.75) * way, 0.0) + Vector3.UP * 11.0)
		Build.collision(body, Build.cone_shape(1.8, 24.0, 1.8), spot(-4.7, 6.75 * way) + Vector3.UP * 11.0)
		Build.collision(body, Build.cone_shape(3.0, 24.0, 3.0), spot(68.0, 6.9 * way) + Vector3.UP * 11.0)
		_ropes(way)
	var doors := paint(CLOTH)
	doors.set_shader_parameter("tint", Color("3a2110"))
	for way: float in [-1.0, 1.0]:
		for i in 4:
			Build.mesh(self, Build.box_mesh(Vector3(0.21, 3.4, 0.05) * SCALE), spot(68.68, way * (0.12 + i * 0.225), 1.7), doors)


## Red ropes on brass posts across the way into the transepts, on a kerb that balls come back off.
func _ropes(way: float) -> void:
	var brass := paint(CLOTH)
	brass.set_shader_parameter("tint", Color("b98a3a"))
	var red := paint(CLOTH)
	red.set_shader_parameter("tint", Color("8c1720"))
	var oak := paint(CLOTH)
	oak.set_shader_parameter("tint", Color("4a2c17"))
	var from := CROSSING + 0.6
	var to := 67.6
	Build.mesh(self, Build.box_mesh(Vector3(0.3, 0.36, to - from) * SCALE), spot((from + to) / 2.0, (AISLE + 0.15) * way, 0.18), oak)
	var posts := 6
	for i in posts:
		var east := lerpf(from + 0.3, to - 0.3, i / (posts - 1.0))
		Build.mesh(self, Build.cylinder_mesh(0.05, 1.7), spot(east, (AISLE + 0.15) * way, 0.36) + Vector3.UP * 0.8, brass)
		Build.mesh(self, Build.sphere_mesh(0.1), spot(east, (AISLE + 0.15) * way, 0.36) + Vector3.UP * 1.7, brass)
		if i == 0:
			continue
		var before := lerpf(from + 0.3, to - 0.3, (i - 1) / (posts - 1.0))
		for k in 6:
			var a := k / 6.0
			var b := (k + 1) / 6.0
			var start := spot(lerpf(before, east, a), (AISLE + 0.15) * way, 1.36 - 1.2 * a * (1.0 - a))
			var end := spot(lerpf(before, east, b), (AISLE + 0.15) * way, 1.36 - 1.2 * b * (1.0 - b))
			var rope := Build.mesh(self, Build.cylinder_mesh(0.05, start.distance_to(end) + 0.02), (start + end) / 2.0, red)
			rope.basis = Basis(Quaternion(Vector3.UP, (end - start).normalized()))


func _turf() -> void:
	var life: Node3D = _course.gadget("lincoln_life.gd").new()
	life._course = _course
	life._scale = SCALE
	add_child(life)
	life._dress_green.call_deferred()


# The chairs ------------------------------------------------------------------

func _set_out_chairs() -> void:
	var some := RandomNumberGenerator.new()
	some.seed = 4
	var shape: Mesh = _model.get("chair")
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = shape
	many.instance_count = ROWS * SEATS * 2
	_down.resize(many.instance_count)
	for i in many.instance_count:
		var north := (AISLE_SEAT + (i / 2 % SEATS) * SEAT) * (1.0 if i % 2 else -1.0)
		var east := FIRST_ROW + (i / (SEATS * 2)) * ROW
		var turn := Basis(Vector3.UP, PI / 2.0 + some.randf_range(-0.05, 0.05)).scaled(Vector3.ONE * SCALE)
		_stood.append(Transform3D(turn, spot(east + some.randf_range(-0.03, 0.03), north)))
		many.set_instance_transform(i, _stood[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	add_child(shown)
	_chairs.append(many)


## Which chair is at a place, or -1.
func chair_at(at: Vector3) -> int:
	var row := roundi((-at.z / SCALE - FIRST_ROW) / ROW)
	var seat := roundi((absf(at.x) / SCALE - AISLE_SEAT) / SEAT)
	if row < 0 or row >= ROWS or seat < 0 or seat >= SEATS:
		return -1
	return row * SEATS * 2 + seat * 2 + (1 if at.x < 0.0 else 0)


## Knocks a chair over along `way`, and with enough `left` the next one after it.
func topple(i: int, way: Vector3, left: int) -> void:
	if _down[i]:
		return
	_down[i] = 1
	var stood := _stood[i]
	var flat := Vector3(way.x, 0, way.z).normalized()
	var mess := RandomNumberGenerator.new()
	mess.seed = i
	var over := Basis(Vector3.UP.cross(flat).normalized(), 1.42).rotated(Vector3.UP, mess.randf_range(-0.35, 0.35))
	var to := Transform3D(over * stood.basis, stood.origin + flat * 0.55 + Vector3.UP * 0.36)
	_falling.append({"i": i, "at": _course.clock, "long": 0.42, "from": stood, "to": to, "high": 0.12, "spin": 0.0})
	if left > 0:
		_due.append([_course.clock + 0.11, stood.origin + flat * (ROW if absf(flat.z) > 0.7 else SEAT) * SCALE, flat, left - 1])


## Throws a chair out of the moon's way, to lie at the side.
func fling(i: int, way: float) -> void:
	if _down[i] == 2:
		return
	var from := _stood[i]
	for each in _falling:
		if each.i == i:
			from = each.to
	_falling = _falling.filter(func(each: Dictionary) -> bool: return each.i != i)
	_down[i] = 2
	var mess := RandomNumberGenerator.new()
	mess.seed = i * 7
	var side := signf(from.origin.x) if absf(from.origin.x) > 0.1 else 1.0
	var to := Vector3(side * mess.randf_range(3.3, 5.6) * SCALE, 0.36, from.origin.z + way * mess.randf_range(1.0, 6.0))
	var lying := Basis(Vector3.UP, mess.randf() * TAU) * Basis(Vector3.RIGHT, 1.42) * Basis.from_scale(Vector3.ONE * SCALE)
	_falling.append({"i": i, "at": _course.clock, "long": mess.randf_range(0.7, 1.2), "from": from, "to": Transform3D(lying, to),
		"high": mess.randf_range(1.5, 5.5), "spin": mess.randf_range(-9.0, 9.0)})


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		var going := ball.linear_velocity
		var speed := going.length()
		if at.y > 1.5 or speed < GENTLE:
			continue
		# A fast ball passes more than one between two looks.
		var steps := ceili(speed / 60.0 / 0.5)
		for k in steps:
			var i := chair_at(at + going / 60.0 * k / steps)
			if i < 0 or _down[i] or Vector2(at.x - _stood[i].origin.x, at.z - _stood[i].origin.z).length() > 0.55 + speed / 60.0:
				continue
			_course.announce(self, &"topple", [i, going, int(speed / 4.0)])
			ball.linear_velocity = (ball.linear_velocity * KEEPS).rotated(Vector3.UP, _course.dice.randf_range(-0.09, 0.09))
	for next: Array in _due.duplicate():
		if _course.clock > next[0]:
			_due.erase(next)
			var i := chair_at(next[1])
			if i >= 0:
				topple(i, next[2], next[3])


func _process(_delta: float) -> void:
	for each in _falling.duplicate():
		var part_ := clampf((_course.clock - each.at) / each.long, 0.0, 1.0)
		var from: Transform3D = each.from
		var to: Transform3D = each.to
		var now := from.interpolate_with(to, part_ if each.spin else part_ * part_)
		now.origin.y += 4.0 * each.high * part_ * (1.0 - part_)
		if each.spin:
			now.basis = now.basis.rotated(Vector3(0.6, 0.0, 0.8), each.spin * (1.0 - part_))
		_chairs[0].set_instance_transform(each.i, now)
		if part_ >= 1.0:
			_falling.erase(each)
