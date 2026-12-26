extends Node3D
## The finished look of the S.S. Mulligan: a painted steamer with a teak deck, real waves,
## stacks of rock and gulls. It only changes how things look, never how they play, and
## nothing it adds can be hit. For the plain blocks, set `"on": false` on this piece.
##
## It knows the pieces of the course by their ids. The models come from tools/models/ship.py,
## and the paint from sea_paint.gd.

const SEA := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
// How far the ship has sailed. Everything repeats after 1024 metres.
uniform float run = 0.0;
uniform float along = 0.0;
uniform vec3 sky_top = vec3(0.16, 0.50, 0.80);
uniform vec3 sky_low = vec3(0.72, 0.89, 0.95);
uniform vec3 sun_way = vec3(0.3, 0.8, 0.3);
varying vec3 at;
varying float crest;
// How far a place is from the hull at the waterline. Below 0 is inside.
float hull(vec2 p) {
	float s = -p.y - 55.0;
	float wide = mix(7.0, 9.6, smoothstep(0.0, 12.0, s)) * (1.0 - pow(clamp((s - 76.0) / 47.0, 0.0, 1.0), 1.7));
	return max(abs(p.x) - wide, max(-s, s - 123.0));
}
float swell(vec2 q) {
	return 0.42 * sin(q.y * 0.1534 + q.x * 0.092) + 0.30 * sin(q.x * 0.21 - q.y * 0.2454) + 0.17 * sin(q.y * 0.4295 + q.x * 0.33 + 1.0);
}
void vertex() {
	at = VERTEX;
	float near = 1.0 - smoothstep(60.0, 260.0, length(at.xz));
	crest = swell(vec2(at.x, at.z - run)) * near;
	VERTEX.y += crest * smoothstep(-1.0, 9.0, hull(at.xz)) * 1.3;
}
void fragment() {
	vec2 p = vec2(at.x, at.z - run);
	float far = length(at.xz);
	vec3 a = texture(sea, p / 16.0 + TIME * vec2(0.012, 0.0)).rgb;
	vec3 b = texture(sea, p.yx / 42.6667 - TIME * vec2(0.0, 0.007)).rgb;
	vec3 c = texture(sea, p / 128.0).rgb;
	float e = 0.6;
	vec2 tilt = vec2(swell(p + vec2(e, 0.0)) - swell(p - vec2(e, 0.0)), swell(p + vec2(0.0, e)) - swell(p - vec2(0.0, e))) / (2.0 * e);
	tilt = tilt * (1.0 - smoothstep(60.0, 260.0, far)) + (vec2(a.g, b.g) - 0.5) * 0.55 * (1.0 - smoothstep(80.0, 420.0, far) * 0.75);
	vec3 n = normalize(vec3(-tilt.x, 1.0, -tilt.y));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 back = reflect(eye, n);
	back.y = abs(back.y);
	vec3 body = mix(vec3(0.025, 0.27, 0.47), vec3(0.06, 0.53, 0.70), smoothstep(-0.7, 0.9, crest + (c.g - 0.5) * 1.6 + tilt.y));
	float skim = 0.03 + 0.97 * pow(1.0 - max(0.0, dot(-eye, n)), 5.0);
	vec3 made = mix(body, mix(sky_low, sky_top, clamp(back.y * 1.5, 0.0, 1.0)), min(skim, 0.6));
	float glint = max(0.0, dot(back, normalize(sun_way)));
	made += vec3(1.0, 0.96, 0.85) * (pow(glint, 260.0) * 0.9 + pow(glint, 20.0) * 0.10);
	// Foam: on the tops of the waves, along the ship, off its bow and in its wake.
	float s = -at.z - 55.0;
	float off = hull(at.xz);
	float foam = smoothstep(0.45, 0.95, crest + 0.9 * (c.g - 0.5)) * 0.55;
	foam = max(foam, 1.05 - off / (1.5 + 2.5 * (1.0 - smoothstep(0.0, 110.0, s))));
	float arm = (123.0 - s) * 0.33 + 0.5;
	foam = max(foam, (1.0 - abs(abs(at.x) - arm) / (1.0 + (123.0 - s) * 0.035)) * step(s, 124.0) * smoothstep(126.0, 122.0, s) * (1.0 - smoothstep(20.0, 95.0, 123.0 - s)));
	if (s < 3.0) foam = max(foam, (0.95 - abs(at.x) / (9.0 - s * 0.05)) * (1.0 - smoothstep(10.0, 210.0, -s)) + 0.12 * step(abs(at.x), 9.0));
	foam = min(foam, 0.80 + 0.35 * (c.g - 0.5) + 0.25 * (b.g - 0.5));
	float lace = max(texture(sea, p / 10.6667 + (b.gb - 0.5) * 0.12).r, texture(sea, p.yx / 7.111 + (a.gb - 0.5) * 0.1).r * 0.9);
	float white = smoothstep(0.0, 0.2, foam - (1.0 - lace) * 0.95 + 0.05) * smoothstep(0.03, 0.2, foam);
	made = mix(made, vec3(0.16, 0.68, 0.76), smoothstep(0.0, 0.8, foam) * 0.6);
	made = mix(made, vec3(0.95, 0.99, 1.0), white * 0.94);
	made = mix(made, sky_low, smoothstep(170.0, 720.0, far) * 0.95);
	ALBEDO = made;
}
"""

## The ring of foam round a rock. UV.y goes outwards.
const SURF := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
varying vec2 at;
void vertex() { at = VERTEX.xz * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz)); }
void fragment() {
	float lace = max(texture(sea, at / 11.0 + TIME * vec2(0.01, 0.02)).r, texture(sea, at.yx / 7.0 - TIME * 0.015).r);
	float out_at = UV.y + 0.16 * (texture(sea, at / 19.0).g - 0.5) + 0.04 * sin(TIME * 1.3);
	float foam = (1.0 - smoothstep(0.25, 0.95, out_at)) + 0.3 * smoothstep(0.10, 0.0, abs(out_at - 0.68));
	ALBEDO = mix(vec3(0.30, 0.78, 0.84), vec3(0.96, 0.99, 1.0), smoothstep(0.1, 0.35, foam - (1.0 - lace) * 0.7));
	ALPHA = smoothstep(0.0, 0.25, foam - (1.0 - lace) * 0.75 + 0.08) * 0.95;
}
"""

const SKY := """
shader_type sky;
uniform vec3 sky_top = vec3(0.16, 0.50, 0.80);
uniform vec3 sky_low = vec3(0.72, 0.89, 0.95);
void sky() {
	float up = max(0.0, EYEDIR.y);
	vec3 made = mix(sky_low, mix(sky_low, sky_top, 0.62), smoothstep(0.0, 0.26, up));
	made = mix(made, sky_top, smoothstep(0.2, 0.9, up));
	float sun = max(0.0, dot(EYEDIR, LIGHT0_DIRECTION));
	COLOR = made + vec3(1.0, 0.93, 0.74) * (pow(sun, 12.0) * 0.16 + pow(sun, 700.0));
}
"""

const WATER := """
shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float net = min(texture(sea, at.xz * 0.13 + TIME * vec2(0.03, 0.02)).r, texture(sea, at.zx * 0.10 - TIME * vec2(0.02, 0.03)).r);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	float edge = smoothstep(0.35, 0.0, min(3.5 - abs(at.x), 4.7 - abs(at.z)) + 0.25 * (net - 0.4));
	ALBEDO = mix(mix(vec3(0.05, 0.62, 0.82), vec3(0.65, 0.95, 1.0), smoothstep(0.25, 0.7, net)), vec3(0.97), edge * 0.8);
	ALPHA = clamp(0.42 + 0.35 * rim + 0.4 * net + 0.4 * edge, 0.0, 0.92);
}
"""

const CLOTHS := {"ff8b5a": "e2412f", "5fb8ff": "2f86cf", "ffd45a": "f2b622"}
const GULLS := 6
const SHADOWS := {"directional_shadow_split_1": 0.08, "directional_shadow_split_2": 0.2, "directional_shadow_split_3": 0.45, "shadow_blur": 2.0}
const SUN := Vector3(0.45, 0.79, 0.42)

var _course: Course
var _settings := {}
var _paint: RefCounted
var _ship: Node
var _water: ShaderMaterial
var _air: Environment
var _sky_was: Sky
var _sun: DirectionalLight3D
var _sun_was := {}
var _gulls: Array[MeshInstance3D] = []
var _hanging: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	set_process(false)
	if bool(_settings.get("on", true)):
		# The rest of the course is still being built.
		_dress.call_deferred()


func _exit_tree() -> void:
	if _air:
		_air.sky = _sky_was
	if is_instance_valid(_sun):
		for key: String in _sun_was:
			_sun.set(key, _sun_was[key])


func _dress() -> void:
	if not is_inside_tree():
		return
	_paint = _course.gadget("sea_paint.gd").new()
	_ship = _gadget("sea")
	if _ship == null or not _paint.start(_course, "ship"):
		return
	# Up here there is no water above it, whatever the last hole set.
	_paint.ripples = 0.0
	_fill_sea()
	_place_rocks()
	_dress_ship()
	_dress_boats()
	_dress_junk()
	_add_smoke()
	for i in GULLS:
		var gull: MeshInstance3D = _paint.put(self, "gull", Vector3.ZERO, 0.0, Color.WHITE, "pier")
		if gull:
			gull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_gulls.append(gull)
	_sharpen_shadows()
	set_process(true)


## The sun nearly runs along the sides of the houses, which gives their shadows teeth. More
## of the detail goes to what is near, and the edges are softer.
func _sharpen_shadows() -> void:
	for sun: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		for key: String in SHADOWS:
			_sun_was[key] = sun.get(key)
			sun.set(key, SHADOWS[key])
		_sun = sun


func _gadget(id: String) -> Node:
	var piece: Piece = _course.pieces.get(id)
	return piece.get_child(0) if piece and piece.get_child_count() else null


func _process(_delta: float) -> void:
	if not is_instance_valid(_ship):
		return
	var time := _course.clock
	_water.set_shader_parameter("run", fposmod(time * _ship._speed, 1024.0))
	# Whatever hangs from the ship hangs straight down, so it swings out when she leans.
	for each in _hanging:
		each.rotation.z = _ship._world.rotation.z * 1.3
	for i in _gulls.size():
		var turn := time * (0.16 + 0.012 * i) + i * 1.9
		var wide := 13.0 + 3.0 * (i % 3)
		var at := Vector3(sin(turn) * wide, 13.0 + 1.7 * i + sin(turn * 2.3) * 1.5, -48.0 + 14.0 * (i % 4) + sin(turn * 2.0) * 16.0)
		var ahead := Vector3(cos(turn) * wide, 0.0, cos(turn * 2.0) * 32.0 - 9.0).normalized()
		_gulls[i].transform = Transform3D((Basis.looking_at(ahead) * Basis(Vector3.BACK, -sin(turn) * 0.35)).scaled(Vector3.ONE * (1.5 + 0.02 * i)), at)


# --- The sea --------------------------------------------------------------------

func _fill_sea() -> void:
	_water = _paint.special(SEA, {"sun_way": SUN})
	var water: MeshInstance3D = null
	for each in _ship._world.get_children():
		if each is MeshInstance3D and each.mesh is PlaneMesh:
			water = each
	if water:
		water.mesh = _round_sheet()
		water.material_override = _water
		water.custom_aabb = AABB(Vector3(-900, -3, -900), Vector3(1800, 6, 1800))
	_air = get_world_3d().environment
	if _air:
		_sky_was = _air.sky
		_air.sky = Sky.new()
		_air.sky.sky_material = ShaderMaterial.new()
		_air.sky.sky_material.shader = _paint.shader(SKY)
	var rock: Mesh = _paint.model("rock-1")
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for each: MeshInstance3D in _ship._far.find_children("*", "MeshInstance3D", true, false):
		if rock:
			each.mesh = rock
			each.material_override = null
			each.rotation.y = dice.randf() * TAU
	for kind in 2:
		var places: Array[Transform3D] = []
		for i in 9:
			var turn := TAU * (i + 0.5 * kind) / 9.0 + dice.randf_range(-0.2, 0.2)
			var size := dice.randf_range(55, 110)
			places.append(Transform3D(Basis(Vector3.UP, -turn).scaled_local(Vector3(size, size * 0.75, size)), Vector3(sin(turn), 0, cos(turn)) * dice.randf_range(560, 640) + Vector3.UP * dice.randf_range(20, 85)))
		_paint.many(_ship._far, _paint.model("cloud-%d" % kind), places, null, false)


## A round sheet with small cells in the middle, where the waves are.
func _round_sheet() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 56
	var parts := 96
	for i in rings:
		var far := 860.0 * pow(float(i) / (rings - 1), 2.1)
		for k in parts:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(cos(TAU * k / parts), 0, sin(TAU * k / parts)) * far)
	for i in rings - 1:
		for k in parts:
			var next := (k + 1) % parts
			for corner: int in [i * parts + k, (i + 1) * parts + k, i * parts + next, i * parts + next, (i + 1) * parts + k, (i + 1) * parts + next]:
				tool.add_index(corner)
	return tool.commit()


func _place_rocks() -> void:
	var surf := _surf_ring()
	var foam: ShaderMaterial = _paint.special(SURF)
	for i: int in _ship._rocks.size():
		var rock: Node3D = _ship._rocks[i]
		var plain := rock.get_child(0) as MeshInstance3D
		var wide: float = plain.mesh.bottom_radius
		var high: float = plain.mesh.height
		_paint.hide(rock)
		# The big one, and a small one for company on its far side or behind it.
		for each: Array in [[Vector3.ZERO, wide * 1.12, high * 1.12], [Vector3(0, 0, wide * 2.1), wide * 0.36, high * 0.27], [Vector3(0, 0, -wide * 1.7), wide * 0.24, high * 0.15]]:
			var shown: MeshInstance3D = _paint.put(rock, "rock-%d" % (i % 3), each[0], i * 2.0 + each[1])
			if shown == null:
				continue
			shown.scale = Vector3(each[1], each[2], each[1])
			var ring := Build.mesh(rock, surf, each[0] + Vector3.UP * 0.5, foam)
			ring.scale = Vector3(each[1], 1, each[1])
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spray(rock, Vector3(0, 0.5, 0), wide * 1.15, 26, 7.0)


func _surf_ring() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		for k in 41:
			tool.set_uv(Vector2(k / 40.0, i / 4.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(cos(TAU * k / 40.0), 0, sin(TAU * k / 40.0)) * lerpf(0.85, 1.75, i / 4.0))
	for i in 4:
		for k in 40:
			for corner: int in [i * 41 + k, i * 41 + 41 + k, i * 41 + k + 1, i * 41 + k + 1, i * 41 + 41 + k, i * 41 + 42 + k]:
				tool.add_index(corner)
	return tool.commit()


func _spray(under: Node3D, at: Vector3, wide: float, count: int, up: float) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.amount = count
	made.lifetime = 1.3
	made.position = at
	made.local_coords = true
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	made.emission_ring_axis = Vector3.UP
	made.emission_ring_height = 0.2
	made.emission_ring_radius = wide
	made.emission_ring_inner_radius = wide * 0.85
	made.direction = Vector3.UP
	made.spread = 22.0
	made.initial_velocity_min = up * 0.4
	made.initial_velocity_max = up
	made.gravity = Vector3.DOWN * 9.0
	made.scale_amount_min = 0.05
	made.scale_amount_max = 0.24
	made.mesh = Build.sphere_mesh(1.0, 6)
	made.mesh.rings = 4
	made.material_override = _paint.look("cloud")
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(made)
	return made


# --- The ship -------------------------------------------------------------------

func _dress_ship() -> void:
	var deck := _gadget("deck")
	if deck:
		# Two sections, each with the floor from both sides and then its back from both sides.
		var shown := deck.get_children().filter(func(each: Node) -> bool: return each is MeshInstance3D)
		for i in shown.size():
			var kind := "paint" if i % 4 >= 2 else ("turf" if i < 4 else "planks")
			shown[i].material_override = _paint.look(kind, Color("cf8f55") if kind == "planks" else Color("ece8dc"))
	for id: String in _course.pieces:
		for start: String in ["house-", "bridge", "funnel", "window", "hull-", "vent", "spare-"]:
			if id.begins_with(start):
				_course.pieces[id].visible = false
	for file: String in ["house-1", "house-1-top", "house-2", "bridge", "rigging", "hull"]:
		_paint.put(self, file)
	for id: String in ["funnel-a", "funnel-b"]:
		var piece: Piece = _course.pieces.get(id)
		if piece:
			var funnel: MeshInstance3D = _paint.put(self, "funnel", piece.position)
			if funnel:
				funnel.basis = piece.basis
	var vent: Piece = _course.pieces.get("vent")
	if vent:
		_paint.put(self, "cowl", Vector3(vent.position.x, 0, vent.position.z), PI)
	for id: String in ["capstan-a", "capstan-b"]:
		var bumper := _gadget(id)
		var mesh: Mesh = _paint.model("capstan")
		if bumper and mesh:
			bumper.visual.mesh = mesh
			bumper.visual.material_override = null
	if _course.pieces.has("jump"):
		_paint.paint(_course.pieces["jump"], _paint.look("planks", Color("d8503a")))
		for each: MeshInstance3D in _course.pieces["jump"].find_children("*", "MeshInstance3D", true, false):
			# A hair higher than it is, so that its foot doesn't flicker in the deck.
			each.position.y += 0.012
	if _course.pieces.has("green"):
		for each: CSGBox3D in _course.pieces["green"].find_children("*", "CSGBox3D", true, false):
			each.material = _paint.look("turf")
	if _course.pieces.has("boards"):
		_paint.paint(_course.pieces["boards"], _paint.look("oldwood", Color("9c7a4c")))
	if _course.pieces.has("pool"):
		for each: MeshInstance3D in _course.pieces["pool"].find_children("*", "MeshInstance3D", true, false):
			each.material_override = _paint.special(WATER) if each.mesh is PlaneMesh else _paint.look("tile", Color("7fd3e6"))


func _add_smoke() -> void:
	for at: Vector3 in [Vector3(3.75, 14.3, -25.5), Vector3(3.75, 14.3, -37.5)]:
		var smoke := CPUParticles3D.new()
		smoke.position = at
		smoke.amount = 26
		smoke.lifetime = 4.0
		smoke.preprocess = 4.0
		smoke.direction = Vector3(0.1, 0.8, 1.0)
		smoke.spread = 5.0
		smoke.initial_velocity_min = 3.4
		smoke.initial_velocity_max = 4.4
		smoke.gravity = Vector3(0.25, 0.15, 0.9)
		smoke.angular_velocity_min = -25.0
		smoke.angular_velocity_max = 25.0
		smoke.angle_max = 360.0
		smoke.scale_amount_min = 2.2
		smoke.scale_amount_max = 3.0
		var grows := Curve.new()
		for point: Vector2 in [Vector2(0, 0.4), Vector2(0.45, 1.0), Vector2(0.7, 0.8), Vector2(1, 0.0)]:
			grows.add_point(point)
		smoke.scale_amount_curve = grows
		smoke.mesh = _paint.model("puff")
		smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(smoke)
	for side: float in [-1.0, 1.0]:
		var bow := _spray(self, Vector3(side * 3.0, -7.0, -115), 1.6, 40, 8.0)
		bow.gravity = Vector3(side * 3.0, -9.0, 14.0)


# --- Things on board --------------------------------------------------------------

func _davits(under: Node3D, at: Vector3, out: float) -> void:
	for z: float in [-2.2, 2.2]:
		_paint.put(under, "davit", at + Vector3(0, 0, z), 0.0 if out < 0.0 else PI)


func _dress_boats() -> void:
	var boat := _gadget("lifeboat")
	if boat:
		_paint.hide(boat)
		_paint.put(boat._boat, "lifeboat")
		_davits(boat, Vector3(1.6, -1.4, 0), -1.0)
		for rope: MeshInstance3D in boat._ropes:
			rope.visible = true
			rope.material_override = _paint.look("plain", Color("dccda6"))
	for id: String in _course.pieces:
		if id.begins_with("spare-"):
			var at: Vector3 = _course.pieces[id].position
			var out := signf(at.x)
			_davits(self, Vector3(out * 11.6, 0.2, at.z), out)
			var hook := Node3D.new()
			hook.position = Vector3(out * 13.6, 5.2, at.z)
			add_child(hook)
			_paint.put(hook, "lifeboat", Vector3.DOWN * 2.7)
			for z: float in [-2.2, 2.2]:
				Build.mesh(hook, Build.cylinder_mesh(0.04, 2.6), Vector3(0, -1.3, z), _paint.look("plain", Color("dccda6")))
			_hanging.append(hook)


func _dress_junk() -> void:
	for id: String in _course.pieces:
		var piece: Piece = _course.pieces[id]
		if str(piece.data.get("file", "")) != "deck_junk.gd":
			continue
		var junk := _gadget(id)
		var piano := str(piece.data.get("what", "chair")) == "piano"
		var cloth := str(piece.data.get("color", "ff8b5a"))
		_paint.hide(junk._body)
		_paint.put(junk._body, "piano" if piano else "chair", Vector3.ZERO, 0.0, Color(CLOTHS.get(cloth, cloth)))
