class_name Peek
extends Node
## Lets you see through whatever is between the camera and the ball. Only the part
## in front of the ball fades, so a wall stays a wall around the edges.
##
## A mesh in the way gets a copy of its own material with a soft see-through patch
## added, and its real one back once it is out of the way.

## Seconds between looks at what is in the way.
const PAUSE := 0.05
const PACE := 5.0
## Anything this near the ball stays solid, such as the wall it leans on.
const CLOSE := 0.7

const SETTINGS := """
uniform vec3 peek_ball;
uniform vec3 peek_up;
uniform float peek_amount;
"""
const PATCH := """
	if (!IN_SHADOW_PASS) {
		vec3 peek_to = (VIEW_MATRIX * vec4(peek_ball, 1.0)).xyz;
		vec3 peek_world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float peek_part = clamp(VERTEX.z / peek_to.z, 0.0, 1.0);
		// Metres, so a wall right behind the camera goes completely, and one close
		// to the ball only gets a window.
		float peek_ball_size = max(2.6, -0.33 * peek_to.z);
		float peek_size = mix(max(4.0, peek_ball_size), peek_ball_size, peek_part);
		float peek = 1.0 - smoothstep(peek_size, peek_size * 1.7, distance(VERTEX.xy, peek_to.xy * peek_part));
		peek *= smoothstep(0.4, 1.2, VERTEX.z - peek_to.z);
		// Never the ground that the ball is on.
		peek *= smoothstep(-0.12, 0.08, dot(peek_world - peek_ball, peek_up));
		ALPHA *= 1.0 - 0.93 * peek * peek_amount;
	}
"""

const PLAIN := """
shader_type spatial;
uniform vec4 base : source_color;
uniform vec4 glow : source_color = vec4(0.0);
uniform float rough = 0.85;
void fragment() {
	ALBEDO = base.rgb;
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


## `on` is whether you are looking at the ball in the usual way, or about to. With `at_once`
## a wall goes without fading, for when the picture has only just turned up behind it.
func run(course: Course, camera: Camera3D, at: Vector3, up: Vector3, on: bool, delta: float, at_once := false) -> void:
	_wait -= delta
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
		for look in faded.after:
			if look:
				look.set_shader_parameter("peek_ball", at)
				look.set_shader_parameter("peek_up", up)
				look.set_shader_parameter("peek_amount", smoothstep(0.0, 1.0, faded.amount))


## Puts everything back at once.
func clear() -> void:
	for each: Variant in _faded.keys():
		if is_instance_valid(each):
			_restore(each, _faded[each])
	_faded.clear()
	_shapes.clear()


func _in_the_way(course: Course, camera: Camera3D, at: Vector3, up: Vector3) -> Array:
	var found := []
	var from := camera.global_position
	var across := camera.global_basis.x
	for target: Vector3 in [at, at + up * 0.7, at + (across + up * 0.3) * 0.8, at + (up * 0.3 - across) * 0.8]:
		_look_along(course, from, target, found)
	if found.is_empty():
		return found
	# Its neighbours have to go as well, or you'd be looking at those.
	for i in 12:
		var turn := TAU * i / 12.0
		var side := across * cos(turn)
		var high := camera.global_basis.y * sin(turn)
		for wide: float in [2.0, 4.0]:
			_look_along(course, from + (side + high) * wide, at + side * wide * 0.5 + up * maxf(0.3, sin(turn) * wide * 0.5), found)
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
	return made


## Godot doesn't show the code of its own materials, so this stands in for them. The
## game only ever gives them a colour and a glow.
static func _plain(look: StandardMaterial3D) -> ShaderMaterial:
	if look.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	if not _shaders.has(PLAIN):
		_shaders[PLAIN] = _with_patch(PLAIN)
	var made := ShaderMaterial.new()
	made.shader = _shaders[PLAIN]
	made.set_shader_parameter("base", look.albedo_color)
	made.set_shader_parameter("rough", look.roughness)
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
	code = code.insert(end, PATCH)
	var modes := code.find("render_mode")
	if modes >= 0:
		code = RegEx.create_from_string("depth_draw_\\w+\\s*,?").sub(code, "")
		code = code.insert(modes + "render_mode".length(), " depth_prepass_alpha,")
		code = code.insert(code.find(";", modes) + 1, SETTINGS)
	else:
		code = code.insert(code.find(";", code.find("shader_type")) + 1, "\nrender_mode depth_prepass_alpha;" + SETTINGS)
	code = RegEx.create_from_string(",\\s*;").sub(code, ";")
	var made := Shader.new()
	made.code = code
	return made
