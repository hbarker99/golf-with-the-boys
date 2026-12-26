extends Node3D
## The finished look of the station: leaky glass domes on the sea bed, a diver who will
## never finish mopping, a badly parked submarine, and a squid that wants to come in. It only
## changes how things look, never how they play, and nothing it adds can be hit. For the
## plain blocks, set `"on": false` on this piece.
##
## It knows the pieces of the course by their ids. The models come from
## tools/models/station.py, the paint from sea_paint.gd, and what is outside from sea_bed.gd.

## The floor and the walls. A wall is painted at the bottom, then a brass rail, and glass
## above that. `glass` picks which of the two this material draws.
const DECK := """
shader_type spatial;
RENDER_MODE
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 lamps[8];
uniform vec3 lawn = vec3(0.0, -99.0, 0.0);
uniform float power = 1.0;
// A plain box as a wall, instead of a wall of the road.
uniform float box = 0.0;
varying vec3 world;
varying vec3 facing;
varying float up;
float seam(float at, float size, float width, float pixel) {
	float blur = pixel / size;
	float d = abs(fract(at / size - 0.5) - 0.5);
	return (1.0 - smoothstep(width / size, width / size + blur * 1.5, d)) * (1.0 - clamp(blur * 3.0, 0.0, 1.0));
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	up = VERTEX.y;
}
void fragment() {
	float x = abs(UV.x);
	float rim = step(76.0, x) * (1.0 - box);
	float wall = mix(mod(x, 76.0) - 38.0, up + 2.2 + 0.9, box);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 out_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 back = reflect(eye, out_way);
	float fresnel = pow(1.0 - abs(dot(eye, out_way)), 4.0);
	float pixel = length(fwidth(world));
	PART
}
"""
const DECK_SOLID := """
	if (wall > 3.0 && rim < 0.5) discard;
	float mid = texture(sea, world.xz * 0.11).g;
	vec2 cell = floor(world.xz / 1.1 + 0.5);
	vec3 color = mix(vec3(0.33, 0.49, 0.53), vec3(0.42, 0.58, 0.61), hash(cell)) * (0.84 + 0.26 * mid);
	color = mix(color, vec3(0.36, 0.52, 0.47), smoothstep(0.55, 0.75, texture(sea, world.xz * 0.05).g) * 0.35);
	float grout = max(seam(world.x, 1.1, 0.016, pixel), seam(world.z, 1.1, 0.016, pixel));
	color = mix(color, vec3(0.17, 0.29, 0.33), grout * 0.8);
	float wet = 0.55 + 0.45 * smoothstep(0.4, 0.65, texture(sea, world.xz * 0.07 + 0.3).g);
	float grass = smoothstep(0.05, -0.05, length(world.xz - lawn.xy) - lawn.z) * step(x, 30.0) * (1.0 - box);
	float blades = mix(0.5, texture(sea, world.xz * 0.55).b, 0.75 * exp(-length(VERTEX) * 0.06));
	color = mix(color, mix(vec3(0.12, 0.38, 0.14), vec3(0.24, 0.60, 0.22), smoothstep(0.2, 0.8, blades)), grass);
	float side = smoothstep(1.15, 1.2, wall);
	vec3 teal = vec3(0.16, 0.44, 0.47) * (0.8 + 0.35 * texture(sea, vec2(world.x + world.z, world.y) * 0.13).g);
	teal *= 1.0 - 0.5 * seam(UV.y, 2.0, 0.02, pixel);
	color = mix(color, teal, side);
	float rail = smoothstep(2.62, 2.66, wall);
	vec3 brass = mix(vec3(0.42, 0.27, 0.10), vec3(1.0, 0.78, 0.42), smoothstep(-0.3, 0.8, back.y)) * (0.85 + 0.3 * mid);
	color = mix(color, brass, max(rail, rim));
	vec3 light = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		vec3 to = lamps[i].xyz - world;
		float d = dot(to, to);
		light += vec3(1.0, 0.80, 0.52) * lamps[i].w * 0.62 * exp(-d / 70.0) * (0.35 + 0.65 * max(0.0, dot(out_way, normalize(to))));
		// The lamp itself, mirrored in a wet floor.
		light += vec3(1.0, 0.88, 0.66) * lamps[i].w * wet * 1.1 * pow(max(0.0, dot(back, normalize(to))), 220.0) * (1.0 - grass) * step(0.5, out_way.y);
	}
	float net = min(texture(sea, world.xz * 0.05 + TIME * 0.012).r, texture(sea, world.zx * 0.043 - TIME * 0.010).r);
	ALBEDO = color;
	EMISSION = color * light * power + vec3(0.35, 0.75, 0.85) * (net * net * 0.35 + fresnel * 0.20 * wet) * (1.0 - grass) * mix(0.3, 1.0, power);
	ROUGHNESS = mix(0.45, 0.95, grass);
	SPECULAR = 0.25;
"""
const DECK_GLASS := """
	if (wall <= 3.0 || rim > 0.5) discard;
	float streak = smoothstep(0.02, 0.0, abs(fract((UV.y + wall) * 0.16) - 0.4) - 0.06);
	float frame = seam(UV.y, 4.0, 0.05, pixel) * (1.0 - box);
	vec3 color = mix(vec3(0.62, 0.92, 1.0), vec3(1.0), 0.5 * streak);
	color = mix(color, vec3(0.80, 0.84, 0.83) * mix(0.35, 1.0, power), frame);
	float drops = smoothstep(0.80, 0.86, texture(sea, vec2(UV.y * 0.5, wall * 0.22 + TIME * 0.012)).g);
	ALBEDO = color;
	ALPHA = max(clamp(0.055 + 0.40 * fresnel + 0.045 * streak + 0.10 * drops, 0.0, 0.7), frame);
"""
const SEE_THROUGH := "render_mode unshaded, depth_draw_never, shadows_disabled;"
## Any other glass, and water in a tank.
const GLASS := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform vec4 base : source_color = vec4(0.62, 0.92, 1.0, 0.06);
uniform float waves = 0.0;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float net = min(texture(sea, world.xz * 0.12 + TIME * 0.02).r, texture(sea, world.zx * 0.10 - TIME * 0.017).r);
	ALBEDO = base.rgb + vec3(0.5) * net * waves;
	ALPHA = clamp(base.a + 0.35 * rim + net * waves * 0.5, 0.0, 0.85);
}
"""
## The black water under the station, seen through the hole in the floor.
const POOL := """
shader_type spatial;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
render_mode unshaded, depth_draw_never, shadows_disabled;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float net = min(texture(sea, world.xz * 0.11 + TIME * 0.025).r, texture(sea, world.zx * 0.09 - TIME * 0.02).r);
	vec2 edge = smoothstep(vec2(0.42), vec2(0.5), abs(UV - 0.5));
	ALBEDO = vec3(0.02, 0.22, 0.32) + vec3(0.55, 0.95, 1.0) * (net * 0.8 + 0.35 * max(edge.x, edge.y));
	ALPHA = clamp(0.62 + net + 0.3 * max(edge.x, edge.y), 0.0, 0.95);
}
"""
## Water that has been coming in for years.
const LEAK := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
void fragment() {
	float run = texture(sea, vec2(UV.x * 0.5, UV.y * 0.7 - TIME * 0.9)).g;
	ALBEDO = vec3(0.86, 0.97, 1.0);
	ALPHA = smoothstep(0.48, 0.70, run) * 0.6 + 0.05;
}
"""
const PUDDLE := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float turn = atan(at.z, at.x);
	float far = length(at.xz) / (2.4 + 0.45 * sin(turn * 3.0 + 1.0) + 0.22 * sin(turn * 7.0));
	float rings = sin(length(at.xz) * 9.0 - TIME * 7.0) * exp(-length(at.xz) * 1.1);
	float net = min(texture(sea, at.xz * 0.12 + TIME * 0.02).r, texture(sea, at.zx * 0.1 - TIME * 0.016).r);
	ALBEDO = vec3(0.20, 0.62, 0.74) + vec3(0.6, 0.7, 0.7) * (net + max(0.0, rings) * 0.35) + vec3(0.35) * smoothstep(0.90, 0.99, far);
	ALPHA = (1.0 - smoothstep(0.98, 1.0, far)) * (0.55 + 0.3 * net);
}
"""
const BULB := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float power = 1.0;
void fragment() { ALBEDO = mix(vec3(0.16, 0.18, 0.18), vec3(1.0, 0.95, 0.80), power); }
"""
const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
uniform float power = 1.0;
void vertex() {
	mat4 at = MODEL_MATRIX;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], at[3]);
}
void fragment() {
	float far = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = vec3(1.0, 0.86, 0.60);
	ALPHA = far * far * far * 0.42 * power;
}
"""
const HAZE := Color("0b3c6e")
const ABOVE := Color("2480b8")
const LAMPS: Array[Vector3] = [Vector3(-6, 6.7, 3.5), Vector3(6, 6.7, 3.5), Vector3(0, 6.9, -6)]

var _course: Course
var _settings := {}
var _paint: RefCounted
var _bed: RefCounted
var _air: Environment
var _fog := {}
var _squid: Node
var _lit: Array[ShaderMaterial] = []
## The lamps that light each half.
var _rooms: Array[PackedVector4Array] = []
var _power := -1.0
var _shark: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	set_process(false)
	if bool(_settings.get("on", true)):
		# The rest of the course is still being built.
		_dress.call_deferred()


func _exit_tree() -> void:
	if _bed:
		_bed.finish()
	if _air:
		for key: String in _fog:
			_air.set(key, _fog[key])


func _dress() -> void:
	if not is_inside_tree():
		return
	_paint = _course.gadget("sea_paint.gd").new()
	if _gadget("lower") == null or not _paint.start(_course, "station"):
		return
	# Dry in here, whatever the last hole set.
	_paint.ripples = 0.0
	_bed = _course.gadget("sea_bed.gd").new()
	_bed.start(self, _paint, _course.gadget("reef_look.gd"), 21)
	_grow_reef()
	_dress_rooms()
	_dress_gadgets()
	_dress_squid()
	set_process(true)


func _gadget(id: String) -> Node:
	var piece: Piece = _course.pieces.get(id)
	return piece.get_child(0) if piece and piece.get_child_count() else null


func _process(_delta: float) -> void:
	var time := _course.clock
	# When the squid gets at the wiring, our lamps go out too.
	var power := 1.0
	if is_instance_valid(_squid) and _squid._air and _squid._light > 0.0:
		power = clampf((_squid._air.ambient_light_energy / _squid._light - 0.1) / 0.9, 0.0, 1.0)
	if not is_equal_approx(power, _power):
		_power = power
		for each in _lit:
			each.set_shader_parameter("power", power)
	if _shark:
		var turn := time * 0.09
		var out := Vector3(cos(turn), 0, sin(turn))
		_shark[0].transform = Transform3D(Basis.looking_at(Vector3(-out.z, 0, out.x), Vector3.UP).scaled(Vector3.ONE * 1.6), Vector3(22, 5.0 + sin(time * 0.3) * 2.0, -40) + out * Vector3(24, 0, 15))
		_shark[1].rotation.y = sin(time * 2.6) * 0.35


# --- Outside ---------------------------------------------------------------------

func _ground(x: float, z: float) -> float:
	return -11.2 + 1.0 * sin(x * 0.055 + 0.7) * cos(z * 0.048) + 0.35 * sin(x * 0.17 + z * 0.13)


func _room(x: float, z: float) -> float:
	# Only the tall things have to stay out from under it.
	var near := INF
	for id: String in ["lower", "upper-a", "upper-b"]:
		var road: Array = _gadget(id)._road
		for i in range(0, road.size(), 4):
			near = minf(near, Vector2(road[i][0] - x, road[i][2] - z).length() - float(road[i][3]) - 3.0)
	return minf(near, Vector2(21.3 - x, -46.8 - z).length() - 9.0)


func _grow_reef() -> void:
	for id: String in _course.pieces:
		if id.begins_with("rock-") or id == "seabed":
			_course.pieces[id].visible = false
	_bed.ground = _ground
	_bed.room = _room
	_bed.middle = Vector3(8, -11, -55)
	_bed.light(HAZE, ABOVE, 0.7)
	_bed.shadows(60.0)
	_air = get_world_3d().environment
	if _air:
		# The sea is only outside, so what is near stays clear.
		var fog := {"fog_enabled": true, "fog_mode": Environment.FOG_MODE_DEPTH, "fog_light_color": HAZE, "fog_light_energy": 1.0,
			"fog_sun_scatter": 0.0, "fog_density": 0.96, "fog_depth_begin": 18.0, "fog_depth_end": 105.0, "fog_depth_curve": 0.8, "fog_sky_affect": 0.0}
		for key: String in fog:
			_fog[key] = _air.get(key)
			_air.set(key, fog[key])
	_bed.shafts(14, 80.0, 12.0)
	_bed.bed(_bed.steps(8.0, 5.0, 70.0, 300.0), _bed.steps(-55.0, 5.0, 90.0, 300.0))
	_bed.heads(80, Vector2(75, 95), 1.3, 0.0)
	for kind in 6:
		_bed.sprinkle("coral-%d" % kind, 18, Vector2(70, 90), 1.0, 1.0, 2.2)
	for kind in 3:
		_bed.sprinkle("kelp-%d" % kind, 34, Vector2(75, 90), 1.0, 1.0, 1.9)
	_bed.school(3, 60, Vector3(-13, 6, -42), Vector2(9, 6), 0.16)
	_bed.school(4, 14, Vector3(33, 5, -28), Vector2(5, 6), 0.2)
	_bed.school(0, 40, Vector3(38, 9, -66), Vector2(7, 9), -0.18)
	_bed.school(3, 50, Vector3(-6, 12, -78), Vector2(8, 10), 0.15)
	_bed.school(2, 24, Vector3(-22, 4, -8), Vector2(5, 7), 0.2)
	for at: Vector3 in [Vector3(-17, -10, -24), Vector3(12, -10, -24), Vector3(32, -10, -50), Vector3(0, -10, -70), Vector3(31, -10, -96)]:
		_bed.bubbles(self, at, 26, 0.24, 14.0)
	_shark = _bed.animal("shark")


# --- The rooms ----------------------------------------------------------------------

func _deck_paint(glass: bool, lamps: PackedVector4Array, lawn := Vector3(0, -99, 0), box := 0.0) -> ShaderMaterial:
	var code := DECK.replace("RENDER_MODE", SEE_THROUGH if glass else "").replace("PART", DECK_GLASS if glass else DECK_SOLID)
	var made: ShaderMaterial = _paint.special(code, {"lamps": lamps, "lawn": lawn, "box": box})
	_lit.append(made)
	return made


## Only the part of a deck that is glass, or only the part that isn't. The paint leaves out
## the other part too, but that costs as much as painting it.
func _half(mesh: ArrayMesh, glass: bool) -> ArrayMesh:
	var was := mesh.surface_get_arrays(0)
	var uvs: PackedVector2Array = was[Mesh.ARRAY_TEX_UV]
	var made := []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	made[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	made[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	for i in range(0, uvs.size(), 3):
		var low := INF
		var high := -INF
		for k in 3:
			# As in DECK, where everything from 76 on is a rim.
			var across := absf(uvs[i + k].x)
			var wall := 0.0 if across >= 76.0 else across - 38.0
			low = minf(low, wall)
			high = maxf(high, wall)
		if (high > 3.0) if glass else (low <= 3.0):
			for k in 3:
				made[Mesh.ARRAY_VERTEX].append(was[Mesh.ARRAY_VERTEX][i + k])
				made[Mesh.ARRAY_NORMAL].append(was[Mesh.ARRAY_NORMAL][i + k])
				made[Mesh.ARRAY_TEX_UV].append(uvs[i + k])
	var half := ArrayMesh.new()
	if made[Mesh.ARRAY_VERTEX]:
		half.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
	return half


func _dress_rooms() -> void:
	var domes: Array = _course.pieces["dome"].data["domes"]
	var hoops: Array = _course.pieces["dome"].data["hoops"]
	var glows: Array[Transform3D] = []
	for i in 2:
		var lamps := PackedVector4Array()
		for each in LAMPS:
			var at := each + Vector3(domes[i][0], domes[i][1], domes[i][2])
			lamps.append(Vector4(at.x, at.y, at.z, 0.85))
			glows.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 5.0), at))
		_rooms.append(lamps)
	for k in hoops.size():
		var hoop: Array = hoops[k]
		var at := Vector3(hoop[0], hoop[1] + hoop[3] - 0.25, hoop[2])
		glows.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.6), at))
		if k in [1, 3, 5, 7]:
			_rooms[0].append(Vector4(at.x, at.y, at.z, 0.45))
		elif k in [8, 9, 10, 11, 12]:
			if _rooms[1].size() < 8:
				_rooms[1].append(Vector4(at.x, at.y, at.z, 0.45))
	for room in _rooms:
		while room.size() < 8:
			room.append(Vector4.ZERO)
	var tee := Vector3(0, -2.4, 5.0)
	for line: Array in [["lower", _rooms[0], tee], ["upper-a", _rooms[1], Vector3(0, 99, 0)], ["upper-b", _rooms[1], Vector3(0, 99, 0)]]:
		var deck := _gadget(line[0])
		var mesh: ArrayMesh = _paint.skin_deck(deck, 0, deck._road.size() - 1)
		Build.mesh(self, _half(mesh, false), Vector3.ZERO, _deck_paint(false, line[1], line[2]))
		_see_through(self, _half(mesh, true), _deck_paint(true, line[1]))
	for id: String in ["back", "end"]:
		var room: int = 0 if id == "back" else 1
		for each: MeshInstance3D in _course.pieces[id].find_children("*", "MeshInstance3D", true, false):
			each.material_override = _deck_paint(false, _rooms[room], Vector3(0, -99, 0), 1.0)
			_see_through(each, each.mesh, _deck_paint(true, _rooms[room], Vector3.ZERO, 1.0))
		for each: CSGShape3D in _course.pieces[id].find_children("*", "CSGShape3D", true, false):
			each.material_override = _deck_paint(false, _rooms[room], Vector3(0, -99, 0), 1.0)
			_see_through(each, Build.box_mesh(each.size), _deck_paint(true, _rooms[room], Vector3.ZERO, 1.0))
	_paint.hide(_gadget("dome"))
	_paint.put(self, "frames")
	for place: Array in [["lower", -1], ["upper-a", 0], ["upper-a", -1], ["upper-b", 0]]:
		_collar(_gadget(place[0]), place[1])
	_paint.put(self, "notice", Vector3(3.6, 4.6, -15.0), -0.12)
	var bulbs: MeshInstance3D = _paint.put(self, "bulbs")
	var bulb: ShaderMaterial = _paint.special(BULB)
	var glow: ShaderMaterial = _paint.special(GLOW)
	_lit.append_array([bulb, glow])
	if bulbs:
		bulbs.material_override = bulb
	var quad := QuadMesh.new()
	for at in glows:
		quad.size = Vector2.ONE
	_glows(glows, quad, glow)
	for dome: Array in domes:
		var shell := SphereMesh.new()
		shell.radius = float(dome[3])
		shell.height = float(dome[3])
		shell.is_hemisphere = true
		_see_through(self, shell, _paint.special(GLASS, {"base": Color(0.62, 0.92, 1.0, 0.03)}), Transform3D(Basis.IDENTITY.scaled(Vector3(1, float(dome[4]) / float(dome[3]), 1)), Vector3(dome[0], dome[1], dome[2])))
	for i in 6:
		if _course.pieces.has("desk-%d" % i):
			_paint.hide(_course.pieces["desk-%d" % i])
			_paint.hide(_course.pieces["screen-%d" % i])
			_paint.put(_course.pieces["desk-%d" % i], "bench", Vector3.DOWN * 0.6)
	for each: CSGBox3D in _course.pieces["green"].find_children("*", "CSGBox3D", true, false):
		each.material = _paint.look("turf")


## A brass rim round the end of a floor and its walls, where you would see how thin they are.
func _collar(deck: Node, end: int) -> void:
	if deck == null:
		return
	var i: int = deck._road.size() - 1 if end < 0 else 0
	var line := []
	for side: int in [-1, 1]:
		var wall: Array = deck._side(i, side).map(func(spot: Array) -> Vector3: return spot[0] - spot[1] * deck.THICK * 0.55)
		if side < 0:
			wall.reverse()
		line.append_array(wall)
	var parts: Array[Transform3D] = []
	for k in line.size() - 1:
		var way: Vector3 = line[k + 1] - line[k]
		if way.length() > 0.02:
			parts.append(Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1, way.length() + 0.08, 1)), (line[k] + line[k + 1]) / 2.0))
	_paint.many(self, Build.cylinder_mesh(0.19, 1.0), parts, _paint.look("brass", Color("d9a548")), false)


func _glows(places: Array[Transform3D], quad: Mesh, look: Material) -> void:
	for at in places:
		var shown := Build.mesh(self, quad.duplicate(), at.origin, look)
		shown.mesh.size = Vector2.ONE * at.basis.x.length()
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _see_through(under: Node3D, mesh: Mesh, look: Material, at := Transform3D.IDENTITY) -> MeshInstance3D:
	var shown := Build.mesh(under, mesh, Vector3.ZERO, look)
	shown.transform = at
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shown


# --- What moves ---------------------------------------------------------------------

## Swaps the plain colours that a gadget is made of for proper paint.
func _repaint(what: Node, looks: Dictionary) -> void:
	for each: MeshInstance3D in what.find_children("*", "MeshInstance3D", true, false):
		var was := each.material_override as StandardMaterial3D
		if was == null:
			continue
		for color: Color in looks:
			if was.albedo_color.is_equal_approx(color):
				each.material_override = looks[color]
				if looks[color] is ShaderMaterial and looks[color].shader.code.contains("depth_draw_never"):
					each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _dress_gadgets() -> void:
	var mopper := _gadget("mopper")
	if mopper:
		_paint.hide(mopper)
		# All of the diver turns with the mop, or their hands would come off it.
		_paint.put(mopper._mop, "diver")
		_paint.put(mopper._mop, "mop")
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(6.6, 6.6)
		_see_through(mopper, sheet, _paint.special(PUDDLE), Transform3D(Basis.IDENTITY, Vector3(0, 0.024, -1.6)))
		var over: Vector3 = mopper.to_global(Vector3(0, 0, -1.6))
		for i in 3:
			var foot := over + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.5 * i
			var top := foot + Vector3(-0.7 + 0.5 * i, 8.6, 1.0 - 0.6 * i)
			_leak(top, foot)
	for spot: Array in [["sub", 0], ["sub-2", 0]]:
		var pool := _gadget(spot[0])
		if pool == null:
			continue
		for each: MeshInstance3D in pool.find_children("*", "MeshInstance3D", true, false):
			each.visible = each.material_override == pool._lamp
		_paint.put(pool, "pool")
		_paint.put(pool._sub, "sub")
		var water := PlaneMesh.new()
		water.size = Vector2(4, 4)
		_see_through(pool, water, _paint.special(POOL), Transform3D(Basis.IDENTITY, Vector3(0, -1.1, 0)))
	for i in 2:
		var door := _gadget("door-%d" % (i + 1))
		if door == null:
			continue
		for each: MeshInstance3D in door.find_children("*", "MeshInstance3D", true, false):
			each.visible = each.material_override == door._lamp
		for leaf: Node3D in door._leaves:
			_paint.put(leaf, "leaf")
		_paint.put(door, "beam-%d" % (i + 1))
	var pipe := _gadget("pipe")
	if pipe:
		_paint.hide(pipe)
		_paint.put(self, "pipe")
	var tank := _gadget("tank")
	if tank:
		var tiles := _deck_paint(false, _rooms[0])
		_repaint(tank, {Color("c9d3da"): _paint.look("paint", Color("dfe6e4")), Color("c8812c"): _paint.look("brass", Color("d9a548")),
			Color(0.62, 0.9, 1.0, 0.14): _paint.special(GLASS), Color(0.25, 0.7, 0.95, 0.4): _paint.special(GLASS, {"base": Color(0.12, 0.55, 0.72, 0.34), "waves": 0.5}),
			Color(0.95, 0.55, 0.3, 0.45): _paint.special(GLASS, {"base": Color(0.95, 0.5, 0.22, 0.45)}), Color("f2f0e6"): _paint.look("gloss", Color("f6f2e4")),
			Color("8fd06f"): _paint.look("turf"), Color("e2432f"): _paint.look("gloss", Color("e2432f"))})
		for each: MeshInstance3D in tank.find_children("*", "MeshInstance3D", true, false):
			if each.mesh is CylinderMesh and is_equal_approx(each.mesh.height, 0.5):
				each.material_override = tiles
				# Just under the end of the corridor.
				each.position.y -= 0.015


func _leak(top: Vector3, foot: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	for i in rows + 1:
		var t := float(i) / rows
		# It falls like water does: straight down in the end.
		var at := Vector3(lerpf(top.x, foot.x, sqrt(t)), lerpf(top.y, foot.y, t), lerpf(top.z, foot.z, sqrt(t)))
		for k in 7:
			var turn := TAU * k / 6.0
			tool.set_uv(Vector2(k / 6.0, t * 3.0))
			tool.add_vertex(at + Vector3(cos(turn), 0, sin(turn)) * (0.05 + 0.07 * t))
	for i in rows:
		for k in 6:
			var a := i * 7 + k
			for corner: int in [a, a + 7, a + 1, a + 1, a + 7, a + 8]:
				tool.add_index(corner)
	_see_through(self, tool.commit(), _paint.special(LEAK))


func _dress_squid() -> void:
	_squid = _gadget("squid")
	if _squid == null:
		return
	var tiles := _deck_paint(false, _rooms[1])
	for slice: Node3D in _squid._slices:
		for each in slice.get_children():
			if each is MeshInstance3D:
				if (each.material_override as StandardMaterial3D).albedo_color.a < 1.0:
					each.material_override = _paint.special(GLASS, {"base": Color(0.62, 0.92, 1.0, 0.045)})
				else:
					each.material_override = tiles
	for arm: Node3D in _squid._arms:
		_paint.hide(arm)
		_paint.put(arm, "coil")
	_paint.hide(_squid._body)
	_paint.put(_squid._body, "squid")
	_paint.put(_squid._eye, "squid-eye", Vector3(0, 0, -6.6))
