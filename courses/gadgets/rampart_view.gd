extends Node3D
## What you see from the castle wall by night, in plain colours for now: the rest of the
## castle, the roofs below and the cathedral with its floodlights on. `castle` lists models in
## real metres on the same map as Steep Hill, and `hide` the parts of them that the hole has
## its own version of. Nothing here can be hit but `solid`, a list of [x, y, z, w, h, d].

const SCALE := 1.6
const NIGHT := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float bright = 0.0;
uniform vec3 stone : source_color = vec3(0.93, 0.70, 0.38);
varying vec3 world;
varying vec3 paint;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = COLOR.rgb;
}
void fragment() {
	vec3 normal = normalize(cross(dFdx(world), dFdy(world)));
	if (dot(normal, CAMERA_POSITION_WORLD - world) < 0.0) { normal = -normal; }
	vec3 paint_ = paint;
	float moon = 0.35 + 0.65 * max(dot(normal, normalize(vec3(0.35, 0.8, -0.4))), 0.0);
	paint_ = normal.y > 0.3 && bright < 0.5 ? vec3(0.95, 0.42, 0.30) : paint_;
	vec3 dark = mix(vec3(dot(paint_, vec3(0.33))), paint_, 0.8) * vec3(0.24, 0.27, 0.42) * moon * 1.8;
	float low = 1.0 - smoothstep(0.0, 130.0, world.y);
	vec3 lit = stone * (0.35 + 0.55 * abs(normal.x) + 0.25 * abs(normal.z)) * (0.55 + 0.5 * low);
	lit = normal.y > 0.35 ? vec3(0.10, 0.13, 0.22) : lit;
	ALBEDO = mix(dark, lit, bright);
}
"""

static var _read := {}
## The cut models, which take a while to make.
static var _cuts := {}
## Where the castle is among the houses, in real metres.
const CASTLE := AABB(Vector3(-245, -100, -205), Vector3(188, 300, 179))
## Nothing further from the walk than this, in real metres, or lower, can stand on it.
const NEAR := Vector2(-92, 14)

static var _shader: Shader


func setup(piece: Piece) -> void:
	if _shader == null or _shader.code != NIGHT:
		_shader = Shader.new()
		_shader.code = NIGHT
	var folder := piece.course.gadget_folder.path_join("../models").simplify_path()
	var hidden: Array = piece.data.get("hide", [])
	for file: String in piece.data.get("castle", []):
		for part: Array in _parts(folder.path_join(file)):
			if part[0] in hidden:
				continue
			_show(_clear(part[1], piece.course.gadget("rampart_walk.gd")) if file.contains("east_gate") or file.contains("observatory") or file.contains("castle_walls") else part[1], Vector3.ZERO, null)
	for part: Array in _parts(folder.path_join("lincoln-cathedral.glb")):
		_show(part[1], Vector3(90.9 - 3.0, 64.74 - 60.0, 150.0 - 185.3) * SCALE, _paint(1.0))
	for part: Array in _parts(folder.path_join("lincoln-plain.glb")):
		_show(_town(part[1]), Vector3.ZERO, _paint(0.0))
	var ground := Build.mesh(self, Build.cylinder_mesh(700.0, 0.2), Vector3(-150, 8.0, -120), Build.material(Color("26351f")))
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for each: Array in piece.data.get("solid", []):
		var body := StaticBody3D.new()
		body.position = Vector3(each[0], each[1], each[2])
		add_child(body)
		Build.collision(body, Build.box_shape(Vector3(each[3], each[4], each[5])))
	var moon := Build.mesh(self, Build.sphere_mesh(16.0, 32), Vector3(150, 330, 420), Build.material(Color("fff3d0"), 1.6))
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The houses without the plain castle that is among them, in real metres.
func _town(shape: Mesh) -> Mesh:
	if not CASTLE.intersects(shape.get_aabb()):
		return shape
	return _without(shape, func(at: Vector3) -> bool: return CASTLE.has_point(at))


## The same model without whatever would stand on the walk, which is wider than the real one.
func _clear(shape: Mesh, walk: GDScript) -> Mesh:
	return _without(shape, func(at: Vector3) -> bool:
		if at.x < NEAR.x or at.y < NEAR.y:
			return false
		var spot: Vector3 = walk.where(at * SCALE)
		return spot.z > -1.0 and spot.y > -8.0 and spot.y < walk.half(spot.x) + (3.4 if spot.x < 165.0 else 1.5))


## A mesh without the triangles that have a corner, or their middle, where `out` says so.
func _without(shape: Mesh, out: Callable) -> Mesh:
	if _cuts.has(shape):
		return _cuts[shape]
	var made := ArrayMesh.new()
	for i in shape.get_surface_count():
		var parts := shape.surface_get_arrays(i)
		var all: PackedVector3Array = parts[Mesh.ARRAY_VERTEX]
		var corners := PackedInt32Array(range(all.size())) if parts[Mesh.ARRAY_INDEX] == null else parts[Mesh.ARRAY_INDEX] as PackedInt32Array
		var gone := PackedByteArray()
		for at in all:
			gone.append(1 if out.call(at) else 0)
		var kept := PackedInt32Array()
		for k in range(0, corners.size(), 3):
			var a := corners[k]
			var b := corners[k + 1]
			var c := corners[k + 2]
			if gone[a] + gone[b] + gone[c] == 0 and not out.call((all[a] + all[b] + all[c]) / 3.0):
				kept.append_array([a, b, c])
		if kept.is_empty():
			continue
		parts[Mesh.ARRAY_INDEX] = kept
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
		made.surface_set_material(made.get_surface_count() - 1, shape.surface_get_material(i))
	_cuts[shape] = made
	return made


func _paint(bright: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _shader
	made.set_shader_parameter("bright", bright)
	return made


func _show(shape: Mesh, at: Vector3, look: Material) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = shape
	shown.scale = Vector3.ONE * SCALE
	shown.position = at
	shown.material_override = look
	add_child(shown)


static func _parts(path: String) -> Array:
	if not _read.has(path):
		var found := []
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var made := document.generate_scene(state)
			for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
				found.append([str(each.name), each.mesh])
			made.free()
		_read[path] = found
	return _read[path]
