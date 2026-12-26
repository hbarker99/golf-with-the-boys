extends Node3D
## The dragon's lair's finished look: a hall of rock columns with a hole in the roof,
## torches, and everything he has collected over the years. That is mostly golf trophies.
##
## None of it can be hit, and it finds everything from the pieces that are there. Set
## `"on": false` to get the plain blocks back. ps1_look.gd gives it its textures.

const ROCK := Color("8a7484")
const BACK := Color("2e2030")
const IRON := Color("4a4658")
const GOLD := Color("ffc23a")
const DARK_GOLD := Color("e08a20")
const SILVER := Color("c4c8d8")
const GREEN := Color("2c8a62")
const RED := Color("b02838")
const BONE := Color("eadfc6")
const GEMS: Array[Color] = [Color("ff4060"), Color("40e0a0"), Color("60a0ff"), Color("ffffff")]
## How far the hall goes, and how high it is.
const HALL := Vector3(52.0, 44.0, 47.0)
const LOTS := 14
const TORCHES := 13

const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
varying float high;
void vertex() { high = UV.y * 2.0; }
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint.rgb * edge * tint.a * (1.0 - smoothstep(0.2, 0.9, high));
}
"""

var _course: Course
var _bones: RefCounted
var _basalt: RefCounted
var _road: Node3D
var _on := true
var _dice := RandomNumberGenerator.new()
var _flames: Array[Node3D] = []
var _time := 0.0
var _lots := {}
var _shapes := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_on = bool(piece.data.get("on", true))
	_bones = piece.course.gadget("bones.gd").new()
	_basalt = piece.course.gadget("basalt.gd").new()
	_dice.seed = 5
	_basalt.dice = _dice


func _ready() -> void:
	if _on:
		# It looks at where everything else is, so that has to be there first.
		_dress.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	for i in _flames.size():
		_flames[i].scale.y = 1.0 + 0.28 * sin(floor(_time * 10.0) * 2.1 + i * 1.3)


func _dress() -> void:
	var piece: Piece = _course.pieces.get("road")
	if not is_inside_tree() or piece == null or piece.get_child_count() == 0:
		return
	_road = piece.get_child(0)
	_hall()
	_torches()
	_coins()
	_tee()
	_dragon()
	_trophies()
	_green()
	_air()
	_basalt.finish(self, _bones, ROCK)
	for key: Array in _lots:
		_bones.many(self, key[1], _lots[key], key[2], key[3])


## Things that are drawn together: `where` keeps far apart ones in lots of their own.
func _add(where: Variant, shape: Mesh, at: Transform3D, color: Color, kind: String) -> void:
	var key := [where, shape, color, kind]
	if not _lots.has(key):
		_lots[key] = []
	_lots[key].append(at)


func _tapered(bottom: float, top: float, tall: float) -> CylinderMesh:
	var key := [bottom, top, tall]
	if not _shapes.has(key):
		var shape := Build.cylinder_mesh(bottom, tall, top)
		shape.radial_segments = 8
		shape.rings = 0
		_shapes[key] = shape
	return _shapes[key]


func _wall(turn: float, up: float, out := 0.0) -> Vector3:
	# It leans in towards the hole in the roof.
	var close := 1.0 - 0.66 * pow(clampf(up / HALL.y, 0.0, 1.0), 1.7)
	return Vector3(cos(turn) * (HALL.x * close + out), up, sin(turn) * (HALL.z * close + out))


func _hall() -> void:
	var count := 132
	for i in count:
		var turn := TAU * i / count
		var lot := i * LOTS / count
		for row in 3:
			var wave := 0.5 + 0.5 * sin(turn * 7.0 + row) * sin(turn * 3.0 + 2.0 * row)
			var top: float = [lerpf(2.0, 9.0, wave), lerpf(9.0, 24.0, wave), HALL.y][row] + _dice.randf_range(-1.5, 2.0)
			var out: float = [0.6, 2.4, 4.4][row]
			# In two or three lengths, so that they follow the curve of the roof.
			var parts: int = [1, 2, 4][row]
			for k in parts:
				var low := lerpf(-3.0, top, float(k) / parts)
				var high := lerpf(-3.0, top, float(k + 1) / parts) + (0.6 if k < parts - 1 else 0.0)
				_basalt.column([lot, mini(k, 2)], _wall(turn, low, out), _wall(turn, high, out), 1.35 + 0.15 * row)
	# Dark rock behind them, so that nothing shows through.
	for lot in LOTS:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for step in 4:
			var a := TAU * (lot + step / 4.0) / LOTS
			var b := TAU * (lot + (step + 1) / 4.0) / LOTS
			for k in 8:
				var low := -3.0 + k * 6.0
				for corner: Array in [[a, 0], [b, 0], [a, 6], [a, 6], [b, 0], [b, 6]]:
					tool.add_vertex(_wall(corner[0], low + corner[1], 6.2))
		tool.generate_normals()
		_bones.mesh(self, tool.commit(), Transform3D(), BACK, "rock")
	for i in 30:
		var turn := _dice.randf() * TAU
		var up := _dice.randf_range(24.0, 40.0)
		var from := _wall(turn, up, -_dice.randf_range(0.0, 5.0)) + Vector3.UP * 3.0
		_bones.rod(self, from, from + Vector3.DOWN * _dice.randf_range(6.0, 13.0), _dice.randf_range(0.8, 1.6), BACK.lightened(0.18), "rock", 0.05)
	# Old brick pillars, from when somebody else lived here.
	for each: Array in [[-0.05, 16.0], [0.55, 20.0], [1.9, 14.0], [2.75, 18.0], [3.7, 22.0], [4.45, 17.0], [5.6, 21.0]]:
		var foot := _wall(each[0], -2.0, -3.2)
		var pillar := Build.cylinder_mesh(1.9, each[1], 1.6)
		pillar.radial_segments = 10
		_bones.mesh(self, pillar, Transform3D(Basis(), foot + Vector3.UP * each[1] / 2.0), Color("9a6a5c"), "roof")
		_bones.box(self, foot + Vector3.UP * each[1], Vector3(4.4, 0.8, 4.4), Color("7c5650"), "stone")
		_torch(foot + Vector3(-foot.x, 0, -foot.z).normalized() * 2.0 + Vector3.UP * 8.0)


func _torch(at: Vector3) -> void:
	_add("iron", _tapered(0.1, 0.12, 1.3), Transform3D(Basis(), at + Vector3.UP * 0.65), IRON, "metal")
	_add("iron", _tapered(0.16, 0.4, 0.4), Transform3D(Basis(), at + Vector3.UP * 1.4), IRON, "metal")
	for i in 2:
		_flames.append(_bones.mesh(self, _tapered(0.3 - 0.1 * i, 0.02, 1.1 - 0.25 * i),
			Transform3D(Basis(), at + Vector3(0.1 * i, 2.0, 0.07 * i)), Color("ff6a18") if i == 0 else Color("ffc048"), "glow"))


func _open(side: int, i: int) -> bool:
	return [i - 1, i, i + 1].any(func(k: int) -> bool: return _road._open(side, k))


## On top of the kerbs, first one side and then the other.
func _torches() -> void:
	var last: int = _road._road.size() - 2
	var side := 1
	for s in range(6, last, TORCHES):
		for try: int in [s, s + 3, s - 3, s + 6]:
			if try < last and not _open(side, try):
				_torch(_road._at(try, side * 5.45, 0.8))
				break
		side = -side


## All along the edges, thicker towards the green. They lie flat.
func _coins() -> void:
	var last: int = _road._road.size() - 2
	for i in 620:
		var s := int(last * pow(_dice.randf(), 0.7))
		var side := -1 if _dice.randf() < 0.5 else 1
		var on_kerb := _dice.randf() < 0.4 and not _open(side, s)
		var at: Vector3 = _road._at(s, side * (_dice.randf_range(5.15, 5.75) if on_kerb else 4.9 - absf(_dice.randfn(0.0, 0.5))), 0.85 if on_kerb else 0.05)
		at = at.lerp(_road._at(s + 1, side * 5.0, at.y - _road._road[s].y), _dice.randf() * 0.2)
		var tilt := Basis.from_euler(Vector3(_dice.randfn(0.0, 0.08), _dice.randf() * TAU, _dice.randfn(0.0, 0.08)))
		_add(["coin", s / 40], _tapered(0.32, 0.32, 0.08), Transform3D(tilt, at), GOLD if i % 3 else DARK_GOLD, "metal")


## You start off standing on one of the knights' shields. It is flat, and only painted on.
func _tee() -> void:
	var at: Vector3 = _road._at(3, 0.0, 0.0)
	for each: Array in [[2.9, 0.015, DARK_GOLD], [2.6, 0.025, Color("a03048")], [0.7, 0.045, GOLD]]:
		_bones.mesh(self, Build.cylinder_mesh(each[0], 0.02), Transform3D(Basis(), at + Vector3.UP * each[1]), each[2], "metal")
	for i in 2:
		_bones.mesh(self, Build.box_mesh(Vector3(5.2, 0.02, 0.5)), Transform3D(Basis(Vector3.UP, PI / 2.0 * i + 0.3), at + Vector3.UP * (0.034 + 0.002 * i)), GOLD, "metal")


## Something made in Blender, from the models folder.
func _model(file: String, place: Transform3D, color := Color.WHITE, kind := "painted") -> void:
	var path := _course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		_course.problem.emit("The model %s doesn't work" % file)
		return
	var scene := document.generate_scene(state)
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		_bones.mesh(self, each.mesh, place, color, kind)
	scene.free()


func _hill() -> Vector3:
	return _course.pieces["dragon"].get_child(0)._hill


func _hill_size() -> Vector3:
	return Piece.to_vector(_course.pieces["dragon"].data.get("hill_size"), Vector3(14, 10, 12))


## The rest of him: his rump, a folded wing, and a paw by the green.
func _dragon() -> void:
	var hill := _hill()
	_bones.ball(self, hill + Vector3(3.5, 9.3, -6.6), 6.2, GREEN, "scales", Vector3(1.25, 0.8, 0.95))
	_bones.ball(self, hill + Vector3(-5.0, 8.2, -7.0), 4.4, GREEN, "scales", Vector3(1.2, 0.8, 0.9))
	_model("graveyard-wing.glb", Transform3D(Basis.from_euler(Vector3(0.45, 2.75, -0.25)) * Basis.from_scale(Vector3.ONE * 1.2), hill + Vector3(3.0, 15.0, -7.5)), Color.WHITE, "scales")
	for i in 6:
		var foot := hill + Vector3(9.0 - 3.4 * i, 13.6 - 0.45 * absf(i - 1.5), -7.0 - 0.3 * i)
		_bones.rod(self, foot, foot + Vector3(1.0, 2.4, -0.4), 0.7, RED, "plain", 0.03)
	var elbow := hill + Vector3(-9.0, 8.6, 5.4)
	var wrist := hill + Vector3(-15.5, 9.4, 7.6)
	_bones.rod(self, hill + Vector3(-1.0, 8.0, 1.5), elbow, 1.9, GREEN, "scales", 1.4)
	_bones.rod(self, elbow, wrist, 1.4, GREEN, "scales", 1.1)
	_bones.ball(self, elbow, 1.5, GREEN, "scales")
	_bones.ball(self, wrist, 1.25, GREEN, "scales")
	for k in 4:
		var knuckle := wrist + Vector3(-1.4, -0.25, -1.35 + 0.9 * k)
		_bones.rod(self, wrist + Vector3(-0.2, 0, -0.9 + 0.6 * k), knuckle, 0.5, GREEN, "scales", 0.42)
		_bones.rod(self, knuckle, knuckle + Vector3(-1.3, -0.55, -0.1 + 0.08 * k), 0.3, BONE, "bone", 0.02)


## A place on his gold, `turn` round it from its right and `high` up it from 0 to 1.
func _on_hill(turn: float, high: float) -> Vector3:
	var size := _hill_size()
	var flat := sqrt(1.0 - high * high)
	return _hill() + Vector3(cos(turn) * flat * size.x, high * size.y, sin(turn) * flat * size.z)


## A cup with two handles, and somebody's lucky ball in it.
func _cup(at: Vector3, big: float, color: Color, tilt := 0.0) -> void:
	var place := Transform3D(Basis(Vector3(0.6, 0, 0.8), tilt) * Basis.from_scale(Vector3.ONE * big), at)
	var part := func(shape: Mesh, up: float, paint: Color, kind: String) -> void:
		_bones.mesh(self, shape, place * Transform3D(Basis(), Vector3.UP * up), paint, kind)
	part.call(_tapered(0.62, 0.5, 0.3), 0.15, color.darkened(0.3), "metal")
	part.call(_tapered(0.18, 0.2, 0.7), 0.6, color, "metal")
	part.call(_tapered(0.4, 1.0, 1.4), 1.6, color, "metal")
	part.call(Build.sphere_mesh(0.8, 10), 2.35, Color.WHITE, "plain")
	for side: float in [-1.0, 1.0]:
		var ends := [Vector3(0.85 * side, 2.15, 0), Vector3(1.4 * side, 1.9, 0), Vector3(1.25 * side, 1.3, 0), Vector3(0.6 * side, 1.15, 0)]
		for k in 3:
			_bones.rod(self, place * ends[k], place * ends[k + 1], 0.11 * big, color, "metal")


func _trophies() -> void:
	# On the side of his gold that you look at from the road.
	for each: Array in [[1.9, 0.42, 1.5, GOLD, 0.2], [2.6, 0.3, 1.2, SILVER, -0.3], [1.2, 0.35, 1.3, SILVER, 0.3], [0.8, 0.5, 1.0, GOLD, 0.9],
			[2.25, 0.62, 1.1, GOLD, -0.2], [1.55, 0.2, 1.0, GOLD, -0.7], [3.0, 0.45, 1.3, GOLD, 0.2]]:
		_cup(_on_hill(each[0], each[1]) + Vector3.DOWN * 0.25, each[2], each[3], each[4])
	# Clubs and flags that people left behind in a hurry.
	for each: Array in [[1.4, 0.55, 0.3], [2.05, 0.25, -0.4], [2.8, 0.6, 0.25], [1.0, 0.18, -0.25], [0.5, 0.3, 0.35]]:
		var foot := _on_hill(each[0], each[1])
		var up := Vector3(each[2], 1, 0.2).normalized()
		_bones.rod(self, foot, foot + up * 3.4, 0.07, SILVER, "metal")
		_bones.box(self, foot + up * 3.5 + Vector3(0.3, 0, 0), Vector3(0.95, 0.4, 0.35), IRON, "metal")
	for each: Array in [[1.7, 0.5, Color("e0503f")], [2.45, 0.42, Color("2f9a4a")], [0.95, 0.6, Color("e0503f")]]:
		var foot := _on_hill(each[0], each[1])
		_bones.rod(self, foot, foot + Vector3(0.3, 4.2, 0), 0.06, BONE, "bone")
		_bones.box(self, foot + Vector3(-0.45, 3.8, 0), Vector3(1.3, 0.8, 0.05), each[2], "cloth")
	for i in 8:
		var crown := _on_hill(_dice.randf_range(0.3, 3.1), _dice.randf_range(0.15, 0.7))
		_bones.mesh(self, _tapered(0.5, 0.6, 0.5), Transform3D(Basis(), crown + Vector3.UP * 0.2), GOLD, "metal")
		for k in 5:
			var point := crown + Vector3(cos(k * TAU / 5.0), 0, sin(k * TAU / 5.0)) * 0.52 + Vector3.UP * 0.42
			_add("points", _tapered(0.15, 0.01, 0.45), Transform3D(Basis(), point + Vector3.UP * 0.2), GOLD, "metal")
	for i in 60:
		_add("gems", Build.sphere_mesh(0.34, 5), Transform3D(Basis(), _on_hill(_dice.randf() * TAU, _dice.randf_range(0.05, 0.9))), GEMS[i % 4], "glow")


## The cup is his goblet, let into the grass right up to its rim.
func _green() -> void:
	var green: Piece = _course.pieces.get("green")
	if green == null:
		return
	var cup: Array = green.data.get("cup", [0, 0])
	var high := green.size(Vector3.ONE).y
	var middle := green.global_transform * Vector3(cup[0], high, cup[1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for i in 24:
		var a := Vector3(cos(i * TAU / 24.0), 0, sin(i * TAU / 24.0))
		var b := Vector3(cos((i + 1) * TAU / 24.0), 0, sin((i + 1) * TAU / 24.0))
		for corner: Vector3 in [a * 0.71, a * 1.05, b * 0.71, b * 0.71, a * 1.05, b * 1.05]:
			tool.add_vertex(corner)
	_bones.mesh(self, tool.commit(), Transform3D(Basis(), middle + Vector3.UP * 0.02), GOLD, "metal")
	for i in 8:
		var at := middle + Vector3(cos(i * TAU / 8.0), 0, sin(i * TAU / 8.0)) * 0.9
		_bones.mesh(self, Build.cylinder_mesh(0.09, 0.02), Transform3D(Basis(), at + Vector3.UP * 0.03), GEMS[i % 2], "glow")
	# What it stands on, all the way down.
	var size := green.size(Vector3.ONE)
	_bones.mesh(self, Build.box_mesh(Vector3(size.x + 1.4, 12.0, size.z + 0.6)), green.global_transform * Transform3D(Basis(), Vector3(0, -6.0, 0.2)), Color("6a4a5c"), "stone")
	for i in 90:
		var side := -1.0 if i % 2 else 1.0
		var at := Vector3(side * (size.x / 2.0 - 0.15 - absf(_dice.randfn(0.0, 0.35))), high + 0.05, (_dice.randf() - 0.5) * (size.z - 1.0))
		_add("green coins", _tapered(0.32, 0.32, 0.08), green.global_transform * Transform3D(Basis.from_euler(Vector3(_dice.randfn(0.0, 0.08), 0, _dice.randfn(0.0, 0.08))), at), GOLD if i % 3 else DARK_GOLD, "metal")
	for x: float in [-1.0, 1.0]:
		_torch(green.global_transform * Vector3(x * (size.x / 2.0 + 0.4), high + 0.8, -size.z / 2.0 - 0.2))


func _air() -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = 7.0
	shape.bottom_radius = 15.0
	shape.height = 44.0
	shape.radial_segments = 40
	shape.rings = 1
	shape.cap_top = false
	shape.cap_bottom = false
	var beam: MeshInstance3D = _bones.mesh(self, shape, Transform3D(Basis(Vector3.FORWARD, 0.12), Vector3(9, 26, -14)), Color.WHITE, "keep")
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = BEAM
	look.set_shader_parameter("tint", Color(0.85, 0.5, 0.8, 0.1))
	beam.material_override = look
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sparks := CPUParticles3D.new()
	sparks.amount = 110
	sparks.lifetime = 10.0
	sparks.preprocess = 10.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(38, 1, 34)
	sparks.direction = Vector3.UP
	sparks.spread = 20.0
	sparks.gravity = Vector3(0, 0.3, 0)
	sparks.initial_velocity_min = 0.6
	sparks.initial_velocity_max = 2.4
	sparks.scale_amount_min = 0.5
	sparks.mesh = Build.box_mesh(Vector3.ONE * 0.16)
	sparks.material_override = Build.material(Color("ffa63a"), 1.0)
	sparks.set_meta("ps1", "glow")
	add_child(sparks)
