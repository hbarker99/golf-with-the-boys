extends Node3D
## Real sun through the chapel's windows, for its look in lincoln_feel.gd. The room itself keeps no light out, so this
## puts a shell round it that's only there for the shadows, with a hole and bars at every window. It also puts shafts of
## light in the air where that sun comes in, instead of the room's own beams.
## The windows are where chapel_room.gd puts them: `_line` is the way round the room that its `_walls` takes.

const OUT := 0.35
const SHAFT := 54.0
## How thick the dust in the air is.
const AIR := """
shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D depth_seen : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 light = vec3(1.0, 0.74, 0.46);
uniform float thick = 0.06;
varying vec3 from;
varying vec3 at;
varying vec3 sunward;
void vertex() {
	from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	at = VERTEX;
	sunward = MODEL_MATRIX[2].xyz;
}
void fragment() {
	float seen = textureLod(depth_seen, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 there = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, seen) * 2.0 - 1.0, 1.0);
#else
	vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, seen, 1.0);
#endif
	// The shaft is a box from -0.5 to 0.5 in its own space. Go along the line of sight from where it gets in to where
	// it gets out, or meets something.
	vec3 way = at - from;
	vec3 one = (-0.5 - from) / way;
	vec3 two = (0.5 - from) / way;
	vec3 near = min(one, two);
	float in_ = max(max(near.x, near.y), max(near.z, 0.0));
	float out_ = min(1.0, (there.z / there.w) / VERTEX.z);
	float sum = 0.0;
	if (out_ > in_) {
		for (int i = 0; i < 4; i++) {
			vec3 p = from + way * mix(in_, out_, (float(i) + 0.5) / 4.0);
			float far = 0.5 - p.z;
			vec2 side = smoothstep(vec2(0.5), vec2(0.5 - mix(0.06, 0.28, far)), abs(p.xy));
			float bars = 1.0 - 0.45 * (1.0 - smoothstep(0.02, 0.07, abs(p.x))) * (1.0 - far);
			sum += side.x * side.y * bars * exp(-far * 1.7) * smoothstep(1.0, 0.75, far);
		}
		sum *= (out_ - in_) / 4.0 * length(VERTEX);
	}
	// Dust is brightest when you look towards the light.
	float towards = max(dot(normalize(VERTEX), normalize((VIEW_MATRIX * vec4(sunward, 0.0)).xyz)), 0.0);
	ALBEDO = light * (1.0 - exp(-sum * thick * (0.75 + 2.2 * pow(towards, 4.0))));
}
"""

var _course: Course
var _room: GDScript
var _shafts: Array[Transform3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_room = _course.gadget("chapel_room.gd")
	var turn: Array = piece.data.get("sun_turn", [-11, 18.4, 0])
	var sun := Basis.from_euler(Vector3(deg_to_rad(turn[0]), deg_to_rad(turn[1]), 0.0)).z
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := _line()
	for side: float in [-1.0, 1.0]:
		for i in line.size() - 1:
			_wall(shell, line[i] * Vector3(side, 1, 1), line[i + 1] * Vector3(side, 1, 1), i < 3, sun)
	_wall(shell, line[0] * Vector3(-1, 1, 1), line[0], true, sun)
	_wall(shell, line[-1], line[-1] * Vector3(-1, 1, 1), false, sun)
	var up: float = _room.HIGH - 1.6
	_quad(shell, Vector3(-60, up, 60), Vector3(60, up, 60), Vector3(60, up, -14), Vector3(-60, up, -14))
	var dark := StandardMaterial3D.new()
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	shell.generate_normals()
	_many(shell.commit(), dark, [Transform3D.IDENTITY], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	var air := ShaderMaterial.new()
	air.shader = _shader()
	_many(BoxMesh.new(), air, _shafts, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_hide_beams.call_deferred()
	_back_first.call_deferred()


## The rows are a mesh each for the stalls and the floors, and what's drawn first in it is the bottom of the room. From
## the tee and the back rows, where most shots are taken, that's all painted and then painted over. So draw the back
## rows first: the faces stay as they are, only their order changes.
func _back_first() -> void:
	for shape: MeshInstance3D in _course.find_children("*", "MeshInstance3D", true, false):
		var worn := shape.material_override as ShaderMaterial
		if worn == null and shape.mesh and shape.mesh.get_surface_count():
			worn = shape.get_active_material(0) as ShaderMaterial
		if worn == null or worn.shader == null or not shape.mesh is ArrayMesh or shape.mesh.get_surface_count() != 1 \
				or not ("float bevel = " in worn.shader.code or "float board = some(" in worn.shader.code):
			continue
		var arrays: Array = shape.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
		var faces := PackedInt64Array()
		for i in old.size() / 3:
			var at := points[old[i * 3]] + points[old[i * 3 + 1]] + points[old[i * 3 + 2]]
			faces.append((int((400.0 - Vector2(at.x, at.z).length()) * 100.0) << 24) + i)
		faces.sort()
		var order := PackedInt32Array()
		for each in faces:
			var i := (each & 0xffffff) * 3
			order.append_array([old[i], old[i + 1], old[i + 2]])
		arrays[Mesh.ARRAY_INDEX] = order
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(0, shape.mesh.surface_get_material(0))
		shape.mesh = made


func _hide_beams() -> void:
	for shape: MeshInstance3D in _course.find_children("*", "MeshInstance3D", true, false):
		var worn := shape.material_override as ShaderMaterial
		if worn == null and shape.mesh and shape.mesh.get_surface_count():
			worn = shape.get_active_material(0) as ShaderMaterial
		if worn and worn.shader and "UV.y * UV.y * 0.11" in worn.shader.code:
			shape.visible = false


func _line() -> Array[Vector3]:
	var line: Array[Vector3] = []
	for degrees: float in [10.5, 31.5, 52.5]:
		line.append(_room.place(_room.WALL + 1.0, deg_to_rad(degrees), 0.0))
	line.append(_room.place(_room.WALL + 1.0, _room.END + 0.13, 0.0))
	line.append(_room.place(_room.FIRST - 1.5, _room.END + 0.10, 0.0))
	line.append(Vector3(15.8, 0, _room.BACK - 3.2))
	return line


func _wall(on: SurfaceTool, a: Vector3, b: Vector3, window: bool, sun: Vector3) -> void:
	var along := (b - a).normalized()
	var out := along.cross(Vector3.UP)
	if out.dot((a + b) / 2.0 - Vector3(0, 0, 8)) < 0.0:
		out = -out
	var high := Vector3.UP * float(_room.HIGH)
	var past := along * 0.6
	if not window:
		_quad(on, a - past + out * OUT, b + past + out * OUT, b + past + out * OUT + high, a - past + out * OUT + high)
		return
	var stand := Basis(Vector3.UP, atan2(out.x, out.z))
	var sill := (a + b) / 2.0 + Vector3.UP * 20.6
	var half := a.distance_to(b) / 2.0 + 0.6
	var at := func(x: float, y: float) -> Vector3: return sill + stand * Vector3(x, y, OUT)
	var top: float = _room.HIGH - 20.6
	_quad(on, at.call(-half, -20.6), at.call(half, -20.6), at.call(half, 0), at.call(-half, 0))
	_quad(on, at.call(-half, 0), at.call(-1.9, 0), at.call(-1.9, top), at.call(-half, top))
	_quad(on, at.call(1.9, 0), at.call(half, 0), at.call(half, top), at.call(1.9, top))
	for i in 6:
		var one := PI * i / 6.0
		var two := PI * (i + 1) / 6.0
		_quad(on, at.call(1.9 * cos(one), 5.0 + 0.75 * sin(one)), at.call(1.9 * cos(two), 5.0 + 0.75 * sin(two)), at.call(1.9 * cos(two), top), at.call(1.9 * cos(one), top))
	for bar: Array in [[-1.14, 0.12], [-0.38, 0.12], [0.38, 0.12], [1.14, 0.12], [0.0, 0.26]]:
		_quad(on, at.call(bar[0] - bar[1] / 2, 0), at.call(bar[0] + bar[1] / 2, 0), at.call(bar[0] + bar[1] / 2, 5.8), at.call(bar[0] - bar[1] / 2, 5.8))
	for y: float in [1.1, 2.2, 3.3, 4.4]:
		_quad(on, at.call(-1.9, y - 0.06), at.call(1.9, y - 0.06), at.call(1.9, y + 0.06), at.call(-1.9, y + 0.06))
	if sun.dot(out) < 0.15:
		return
	# Its +z end is at the window.
	_shafts.append(Transform3D(Basis(stand.x * 3.8, Vector3.UP * 5.5, sun * SHAFT), sill + Vector3.UP * 2.8 - out * 0.1 - sun * SHAFT / 2.0))


## As a MultiMesh even for one, because peek.gd makes holes in any other kind that's between the camera and the ball, and
## a hole in the shell would let sun in.
func _many(mesh: Mesh, look: Material, at: Array[Transform3D], shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = MultiMesh.new()
	shown.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shown.multimesh.mesh = mesh
	shown.multimesh.instance_count = at.size()
	for i in at.size():
		shown.multimesh.set_instance_transform(i, at[i])
	shown.material_override = look
	shown.cast_shadow = shadow
	add_child(shown)


static var _air: Shader


static func _shader() -> Shader:
	if _air == null:
		_air = Shader.new()
		_air.code = AIR
	return _air


## Both sides, because a MultiMesh throws shadows with the front ones only.
func _quad(on: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for corner: Vector3 in [a, b, c, a, c, d, c, b, a, d, c, a]:
		on.add_vertex(corner)
