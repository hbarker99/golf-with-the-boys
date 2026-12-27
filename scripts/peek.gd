class_name Peek
extends Node
## Lets you see through whatever is between the camera and the ball: one wide round window
## with a soft edge. The rest of a wall stays as it was.
##
## A mesh in the way gets a copy of its own material with the window added, and its real one
## back once it is out of the way. However many things stand behind each other there, only the
## nearest shows as they fade, so they go together like one wall. From behind, a wall is dark.
##
## Rooms under the ground have earth behind their walls, see Course.rooms. When the camera is
## out there, a sheet of earth with the same window in it hides everything else.

## Seconds between looks at what is in the way.
const PAUSE := 0.05
const PACE := 5.0
## Anything this near the ball stays solid, such as the wall it leans on.
const CLOSE := 0.7

## How far from the ball the window is clear, and where it ends. In parts of the distance, so
## it is as big on the screen however near a wall is. The picture reaches 0.64 up and down.
const WINDOW := """
float peek_window(vec2 ray, vec2 ball) {
	return 1.0 - smoothstep(0.36, 1.0, distance(ray, ball));
}
"""
const SETTINGS := """
uniform vec3 peek_ball;
uniform vec3 peek_up;
uniform float peek_amount;
uniform float peek_solid = 1.0;
// 0 for a house, where a flat top is a window sill or a floor and never the ground.
uniform float peek_ground = 1.0;
// How steeply the ground may climb to one side of the ball.
uniform float peek_climb;
// How much of the earth is up, and the room inside it.
uniform float peek_earth;
uniform vec3 peek_low;
uniform vec3 peek_high;
""" + WINDOW
## It comes first, so that nothing is worked out for what won't be drawn.
const PATCH := """
	float peek = 0.0;
	if (!IN_SHADOW_PASS) {
		vec3 peek_to = (VIEW_MATRIX * vec4(peek_ball, 1.0)).xyz;
		vec3 peek_world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// The walls of a room are right on its edge, and stay.
		if (peek_earth > 0.99 && (any(lessThan(peek_world.xz, peek_low.xz - 0.1)) || any(greaterThan(peek_world.xz, peek_high.xz + 0.1)))) {
			discard;
		}
		peek = peek_window(VERTEX.xy / -VERTEX.z, peek_to.xy / -peek_to.z);
		peek *= smoothstep(0.4, 1.8, VERTEX.z - peek_to.z);
		// Never the ground that the ball is on, nor a slope that comes up towards the camera.
		peek *= smoothstep(-0.05, 0.4, dot(peek_world - peek_ball, peek_up));
		vec3 peek_line = (INV_VIEW_MATRIX * vec4(peek_to * (VERTEX.z / peek_to.z), 1.0)).xyz;
		vec3 peek_side = normalize(cross(dFdx(peek_world), dFdy(peek_world)));
		if (peek_ground > 0.5 && FRONT_FACING && abs(dot(peek_side, peek_up)) > 0.7) {
			// A street that climbs to one side is above the line there, and hides nothing.
			vec3 peek_off = peek_world - peek_line;
			float peek_over = dot(peek_off, peek_up);
			if (peek_over < peek_climb * length(peek_off - peek_up * peek_over)) {
				peek = 0.0;
			}
		}
		peek *= peek_amount;
		/*LAYER*/
	}
	/*LOOK*/
"""
const DARK_BACK := """
	/*DONE*/
	if (!IN_SHADOW_PASS && !FRONT_FACING && peek_solid > 0.5) {
		ALBEDO *= 0.4;
		EMISSION *= 0.4;
	}
"""
## What is solid, then how far away the nearest half-clear thing is, then what it looks like.
const LAYERS := [
	["", "if (peek > 0.002) { discard; }", 0],
	["depth_draw_always, ", "if (peek <= 0.002 || peek > 0.995) { discard; } ALPHA = 0.0;", 3],
	["depth_draw_never, ", "if (peek <= 0.002 || peek > 0.995) { discard; } ALPHA = 1.0 - peek;", 4],
]
## Everything the window needs to know. The same for each thing in the way.
const KEYS: Array[String] = ["peek_ball", "peek_up", "peek_amount", "peek_earth", "peek_low", "peek_high"]

const EARTH := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
uniform vec3 peek_ball;
uniform float amount;
uniform vec3 low;
uniform vec3 high;
uniform vec4 earth : source_color;
// Dots to a metre, for places that look like an old console. 0 is smooth.
uniform float chunky;
uniform float stones = 1.0;
varying vec2 place;
/*DEPTH*/
""" + WINDOW + """
float dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}
float lumps(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	vec2 i = floor(p);
	return mix(mix(dice(i), dice(i + vec2(1, 0)), f.x), mix(dice(i + vec2(0, 1)), dice(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	place = VERTEX.xy * 2.0;
	POSITION = vec4(place, 0.5, 1.0);
}
void fragment() {
	vec2 ray = place / vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]);
	vec3 to = (VIEW_MATRIX * vec4(peek_ball, 1.0)).xyz;
	float clear = peek_window(ray, to.xy / -to.z);
	vec3 way = (INV_VIEW_MATRIX * vec4(ray, -1.0, 0.0)).xyz;
	vec3 a = (low - CAMERA_POSITION_WORLD) / way;
	vec3 b = (high - CAMERA_POSITION_WORLD) / way;
	vec3 near = min(a, b);
	vec3 far = max(a, b);
	bool along_x = near.x > near.z;
	float wall = max(near.x, near.z);
	vec3 at = CAMERA_POSITION_WORLD + way * wall;
	// Earth under the floor and past the ends of the wall as well.
	clear *= smoothstep(-0.1, 0.5, at.y - low.y) * smoothstep(-0.1, 0.8, min(far.x, min(far.y, far.z)) - max(wall, near.y));
	/*BEYOND*/
	// It lies where the wall is, so it stays put as you look about.
	vec2 on = wall > 0.0 ? (along_x ? at.zy : at.xy) : ray * 6.0;
	if (chunky > 0.0) {
		on = floor(on * chunky) / chunky;
	}
	float blur = clamp(length(fwidth(on)) * 4.0, 0.0, 1.0);
	float soil = lumps(on * 1.3) * 0.4 + mix(lumps(on * 5.0), 0.5, blur) * 0.35 + mix(lumps(on * 14.0), 0.5, blur) * 0.25;
	vec2 cell = floor(on * 1.4);
	vec2 middle = vec2(dice(cell + 3.1), dice(cell + 7.7)) * 0.6 + 0.2;
	float size = 0.05 + 0.10 * dice(cell + 1.3);
	vec2 off = fract(on * 1.4) - middle;
	float stone = step(0.55, dice(cell)) * smoothstep(size, size * 0.75, length(off * vec2(0.8, 1.1)));
	ALBEDO = earth.rgb * mix(0.45 + 1.1 * soil, 1.7 + 0.9 * off.y / size, stone * stones * (1.0 - blur));
	ALPHA = (1.0 - clear) * amount;
}
"""

## For a room with holes in it, that has nothing round it to see: past its far side is earth too.
const BEYOND := """
	vec4 seen = INV_PROJECTION_MATRIX * vec4(place, textureLod(depths, SCREEN_UV, 0.0).r * 2.0 - 1.0, 1.0);
	clear *= 1.0 - smoothstep(-0.2, 0.2, -seen.z / seen.w - min(far.x, far.z));
"""
const PLAIN := """
shader_type spatial;
uniform vec4 base : source_color;
uniform vec4 glow : source_color = vec4(0.0);
uniform float rough = 0.85;
// 1 for a mesh with its own colours, and 2 where those are as you'd pick them.
uniform int painted = 0;
void fragment() {
	ALBEDO = base.rgb;
	if (painted == 1) {
		ALBEDO *= COLOR.rgb;
	} else if (painted == 2) {
		ALBEDO *= mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	}
	EMISSION = glow.rgb;
	ROUGHNESS = rough;
}
"""

class Faded:
	var amount := 0.0
	var wanted := true
	## What it looked like before: the material for the whole mesh, then one for each surface.
	var before: Array[Material] = []
	var after: Array[ShaderMaterial] = []

static var _shaders := {}

var _faded := {}
var _shapes := {}
var _wait := 0.0
var _earth: MeshInstance3D
var _earthed := 0.0
var _low := Vector3.ZERO
var _high := Vector3.ZERO


func _ready() -> void:
	_earth = MeshInstance3D.new()
	_earth.mesh = QuadMesh.new()
	# It covers the picture wherever it is.
	_earth.extra_cull_margin = 16384.0
	_earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := ShaderMaterial.new()
	look.shader = _soil(false)
	look.render_priority = 6
	_earth.material_override = look
	_earth.visible = false
	add_child(_earth)


## `on` is whether you are looking at the ball in the usual way, or about to. With `at_once`
## a wall goes without fading, for when the picture has only just turned up behind it.
func run(course: Course, camera: Camera3D, at: Vector3, up: Vector3, on: bool, delta: float, at_once := false) -> void:
	_wait -= delta
	_bury(course, camera, at, on, 1.0 if at_once else 6.0 * delta)
	if _wait <= 0.0 or at_once or not on:
		_wait = PAUSE
		var hiding := _in_the_way(course, camera, at, up) if on else []
		for each: MeshInstance3D in hiding:
			if not _faded.has(each):
				var made := _fade(each)
				if made:
					made.amount = 1.0 if at_once else 0.0
					_faded[each] = made
		for each: Variant in _faded.keys():
			if is_instance_valid(each):
				_faded[each].wanted = each in hiding
	for each: Variant in _faded.keys():
		var faded: Faded = _faded[each]
		if not is_instance_valid(each):
			_faded.erase(each)
			continue
		faded.amount = move_toward(faded.amount, 1.0 if faded.wanted else 0.0, PACE * delta)
		if faded.amount <= 0.0 and not faded.wanted:
			_restore(each, faded)
			_faded.erase(each)
			continue
		var now := [at, up, smoothstep(0.0, 1.0, faded.amount), _earthed, _low, _high]
		for look in faded.after:
			for i in KEYS.size():
				tell(look, KEYS[i], now[i])


## Sets something on every layer of a material from _see_through.
static func tell(look: Material, key: String, what: Variant) -> void:
	while look is ShaderMaterial:
		look.set_shader_parameter(key, what)
		look = look.next_pass


## Puts the earth up when the ball is in a room and the camera is behind one of its walls.
func _bury(course: Course, camera: Camera3D, at: Vector3, on: bool, pace: float) -> void:
	var out := false
	var rooms := course.rooms()
	if on and not rooms.is_empty():
		var room := AABB()
		# A ball right by a wall can be a little past the edge of its room.
		for spare: float in [0.0, 1.0]:
			for each in rooms:
				if not room.has_volume() and each.grow(spare).has_point(at):
					room = each
		if room.has_volume():
			_low = Vector3(room.position.x, at.y - 0.25, room.position.z)
			_high = room.end
			out = not room.has_point(camera.global_position) and _walled_off(course, camera, at)
	_earthed = move_toward(_earthed, 1.0 if out else 0.0, pace) if on else 0.0
	_earth.visible = _earthed > 0.0
	if _earth.visible:
		_earth.global_position = camera.global_position
		var look: ShaderMaterial = _earth.material_override
		look.shader = _soil(course.data.get("earth_beyond", false))
		look.set_shader_parameter("peek_ball", at)
		look.set_shader_parameter("amount", _earthed)
		look.set_shader_parameter("low", _low)
		look.set_shader_parameter("high", _high)
		look.set_shader_parameter("earth", Color(str(course.data.get("earth", "2a1c13"))))
		look.set_shader_parameter("chunky", float(course.data.get("earth_dots", 0.0)))
		look.set_shader_parameter("stones", float(course.data.get("earth_stones", 1.0)))


static func _soil(beyond: bool) -> Shader:
	var key := "earth %s" % beyond
	if not _shaders.has(key):
		_shaders[key] = Shader.new()
		_shaders[key].code = EARTH if not beyond else EARTH.replace("/*BEYOND*/", BEYOND) \
				.replace("/*DEPTH*/", "uniform sampler2D depths : hint_depth_texture, filter_nearest;")
	return _shaders[key]


## Whether something solid is in the way all across, and not just a post or the bars of a gate.
func _walled_off(course: Course, camera: Camera3D, at: Vector3) -> bool:
	var space := course.get_world_3d().direct_space_state
	for side: float in [-0.6, 0.0, 0.6]:
		var from := at + Vector3.UP * 0.3
		var to := camera.global_position + camera.global_basis.x * side
		# From the ball, since a wall can only be hit from the front.
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Build.SOLID)).is_empty():
			return false
	return true


## Puts everything back at once.
func clear() -> void:
	for each: Variant in _faded.keys():
		if is_instance_valid(each):
			_restore(each, _faded[each])
	_faded.clear()
	_shapes.clear()
	_earthed = 0.0
	_earth.visible = false


func _in_the_way(course: Course, camera: Camera3D, at: Vector3, up: Vector3) -> Array:
	var found := []
	var from := camera.global_position
	var across := camera.global_basis.x
	for target: Vector3 in [at, at + up * 0.7, at + (across + up * 0.3) * 0.8, at + (up * 0.3 - across) * 0.8]:
		_look_along(course, from, target, found)
	if found.is_empty() and _earthed == 0.0:
		return found
	# Whatever else is in the window has to go as well, or you'd be looking at that.
	var far := from.distance_to(at)
	for wide: float in [0.25, 0.5, 0.75, 0.95]:
		for i in 12:
			var turn := TAU * (i + wide) / 12.0
			var way := (at - from) + (across * cos(turn) + camera.global_basis.y * sin(turn)) * wide * far
			# No further than the height of the ball, or it would only find the ground.
			var drop := -way.dot(up)
			var most := (from - at).dot(up) - 0.1
			if drop > most:
				way *= maxf(most, 0.0) / drop
			_look_along(course, from, from + way, found)
	return found


## Adds every mesh between two places to the list.
func _look_along(course: Course, from: Vector3, target: Vector3, found: Array) -> void:
	var way := target - from
	if way.length() <= CLOSE * 2.0:
		return
	var to := target - way.normalized() * CLOSE
	for id in RenderingServer.instances_cull_ray(from, to, course.get_world_3d().scenario):
		var shown := instance_from_id(id) as MeshInstance3D
		if shown and not shown in found and shown.mesh and shown.is_visible_in_tree() \
				and course.is_ancestor_of(shown) and _crosses(shown, from, to):
			found.append(shown)


## Works out the shape of a mesh, which takes a moment, before it is needed.
func study(shown: MeshInstance3D) -> void:
	if shown.mesh and not _shapes.has(shown.mesh):
		_shapes[shown.mesh] = shown.mesh.generate_triangle_mesh()


func _crosses(shown: MeshInstance3D, from: Vector3, to: Vector3) -> bool:
	study(shown)
	var shape: TriangleMesh = _shapes[shown.mesh]
	if shape == null or is_zero_approx(shown.global_basis.determinant()):
		return false
	var turn := shown.global_transform.affine_inverse()
	return not shape.intersect_segment(turn * from, turn * to).is_empty()


func _fade(shown: MeshInstance3D) -> Faded:
	var faded := Faded.new()
	faded.before.append(shown.material_override)
	faded.after.append(_see_through(shown.material_override))
	if shown.material_override == null:
		for i in shown.mesh.get_surface_count():
			faded.before.append(shown.get_surface_override_material(i))
			faded.after.append(_see_through(shown.get_active_material(i)))
	if faded.after.all(func(look: ShaderMaterial) -> bool: return look == null):
		return null
	for look in faded.after:
		if shown.has_meta("house"):
			tell(look, "peek_ground", 0.0)
		elif shown.has_meta("ground"):
			tell(look, "peek_climb", 0.5)
	if faded.after[0]:
		shown.material_override = faded.after[0]
	for i in range(1, faded.after.size()):
		if faded.after[i]:
			shown.set_surface_override_material(i - 1, faded.after[i])
	return faded


## Something else may have given it a new look in the meantime, so that stays.
func _restore(shown: MeshInstance3D, faded: Faded) -> void:
	if faded.after[0] and shown.material_override == faded.after[0]:
		shown.material_override = faded.before[0]
	for i in range(1, faded.after.size()):
		if faded.after[i] and i <= shown.get_surface_override_material_count() \
				and shown.get_surface_override_material(i - 1) == faded.after[i]:
			shown.set_surface_override_material(i - 1, faded.before[i])


## The same material with the patch added. Null if it can't have one.
static func _see_through(look: Material) -> ShaderMaterial:
	var made := _windowed(look)
	if made == null:
		return null
	var code := made.shader.code
	var last: ShaderMaterial = null
	for i in [2, 1, 0]:
		var layer: Array = LAYERS[i]
		var key := "%d %s" % [i, code]
		if not _shaders.has(key):
			var its := code.replace("/*LAYER*/", layer[1]).replace("render_mode ", "render_mode " + layer[0])
			if i == 1:
				# How far away it is doesn't depend on what it looks like.
				var look_at := its.find("/*LOOK*/")
				its = its.erase(look_at, its.find("/*DONE*/") - look_at)
				if not "unshaded" in its:
					its = its.replace("render_mode ", "render_mode unshaded, ")
			_shaders[key] = Shader.new()
			_shaders[key].code = its
		var one: ShaderMaterial = made if i == 0 else made.duplicate()
		one.shader = _shaders[key]
		one.render_priority += layer[2]
		one.next_pass = last
		last = one
	return last


static func _windowed(look: Material) -> ShaderMaterial:
	# It has a window already.
	if look is ShaderMaterial and look.shader and "peek_ball" in look.shader.code:
		return null
	if look is StandardMaterial3D:
		return _plain(look)
	if not look is ShaderMaterial or look.shader == null:
		return null
	var code: String = look.shader.code
	if not _shaders.has(code):
		_shaders[code] = _with_patch(code)
	if _shaders[code] == null:
		return null
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	made.render_priority = look.render_priority
	for each: Dictionary in look.shader.get_shader_uniform_list():
		made.set_shader_parameter(each.name, look.get_shader_parameter(each.name))
	if "cull_disabled" in look.shader.code:
		made.set_shader_parameter("peek_solid", 0.0)
	return made


## Godot doesn't show the code of its own materials, so this stands in for them. The
## game only ever gives them a colour, a glow, and the colours of the mesh.
static func _plain(look: StandardMaterial3D) -> ShaderMaterial:
	if look.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	if not _shaders.has(PLAIN):
		_shaders[PLAIN] = _with_patch(PLAIN)
	var made := ShaderMaterial.new()
	made.shader = _shaders[PLAIN]
	made.set_shader_parameter("base", look.albedo_color)
	made.set_shader_parameter("rough", look.roughness)
	if look.vertex_color_use_as_albedo:
		made.set_shader_parameter("painted", 2 if look.vertex_color_is_srgb else 1)
	if look.cull_mode == BaseMaterial3D.CULL_DISABLED:
		made.set_shader_parameter("peek_solid", 0.0)
	if look.emission_enabled:
		made.set_shader_parameter("glow", look.emission * look.emission_energy_multiplier)
	return made


static func _with_patch(code: String) -> Shader:
	# Leave alone what is see-through already.
	var start := code.find("void fragment()")
	if start < 0 or RegEx.create_from_string("\\bALPHA\\b").search(code) or "blend_add" in code:
		return null
	var depth := 0
	var end := -1
	for i in range(code.find("{", start), code.length()):
		if code[i] == "{":
			depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0:
				end = i
				break
	if end < 0:
		return null
	code = code.insert(end, DARK_BACK).insert(code.find("{", start) + 1, PATCH)
	# Both sides are drawn, so that a wall isn't hollow from behind.
	var modes := code.find("render_mode")
	if modes >= 0:
		code = RegEx.create_from_string("(depth_draw|cull)_\\w+\\s*,?").sub(code, "", true)
		code = code.insert(modes + "render_mode".length(), " cull_disabled,")
		code = code.insert(code.find(";", modes) + 1, SETTINGS)
	else:
		code = code.insert(code.find(";", code.find("shader_type")) + 1, "\nrender_mode cull_disabled;" + SETTINGS)
	code = RegEx.create_from_string(",\\s*;").sub(code, ";")
	var made := Shader.new()
	made.code = code
	return made
