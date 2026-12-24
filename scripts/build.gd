class_name Build
## Helpers for putting together plain grey shapes in code.

## Physics layers: things that stay put, and things that get knocked about.
const SOLID := 1
const LOOSE := 2
## How far the curve at the foot of a ramp reaches, at most.
const RAMP_FOOT := 2.0

static var _materials := {}
static var _grid: Shader


static func material(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := [color, glow]
	if not _materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = 0.85
		if color.a < 1.0:
			made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if glow > 0.0:
			made.emission_enabled = true
			made.emission = color
			made.emission_energy_multiplier = glow
		_materials[key] = made
	return _materials[key]


## Lines every metre, heavier every five, to judge distance by. They stay where they
## are when something moves, unless they are `stuck` to it.
static func grid_material(color: Color, stuck := false) -> ShaderMaterial:
	if _grid == null:
		_grid = Shader.new()
		_grid.code = """
shader_type spatial;
uniform vec4 base : source_color;
uniform bool stuck = false;
varying vec3 world;
varying vec3 world_normal;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (stuck) {
		world = VERTEX;
		world_normal = NORMAL;
	}
}
float lines(vec2 p, float size, float width) {
	vec2 cell = p / size;
	vec2 blur = fwidth(cell);
	vec2 d = abs(fract(cell - 0.5) - 0.5);
	vec2 line = 1.0 - smoothstep(vec2(width / size), vec2(width / size) + blur * 1.5, d);
	float fade = 1.0 - clamp(max(blur.x, blur.y) * 2.5, 0.0, 1.0);
	return max(line.x, line.y) * fade;
}
void fragment() {
	vec3 n = abs(world_normal);
	vec2 p = n.y > 0.6 ? world.xz : (n.x > n.z ? world.zy : world.xy);
	float shade = max(lines(p, 1.0, 0.012) * 0.10, lines(p, 5.0, 0.04) * 0.28);
	ALBEDO = base.rgb * COLOR.rgb * (1.0 - shade);
	ROUGHNESS = 0.9;
}
"""
	var made := ShaderMaterial.new()
	made.shader = _grid
	made.set_shader_parameter("base", color)
	made.set_shader_parameter("stuck", stuck)
	return made


static func mesh(parent: Node, shape: Mesh, at: Vector3, look: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.position = at
	instance.material_override = look
	parent.add_child(instance)
	return instance


static func box_mesh(size: Vector3) -> BoxMesh:
	var made := BoxMesh.new()
	made.size = size
	return made


static func cylinder_mesh(radius: float, height: float, top := -1.0) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.bottom_radius = radius
	made.top_radius = radius if top < 0.0 else top
	made.height = height
	return made


static func sphere_mesh(radius: float, detail := 14) -> SphereMesh:
	var made := SphereMesh.new()
	made.radius = radius
	made.height = radius * 2.0
	made.radial_segments = detail
	made.rings = maxi(3, detail / 2)
	return made


## A solid with the given outline, `depth` thick along z. The outline has to be
## convex, and can go round either way.
static func slab(outline: PackedVector2Array, depth: float) -> Dictionary:
	if Geometry2D.is_polygon_clockwise(outline):
		outline = outline.duplicate()
		outline.reverse()
	var points := PackedVector3Array()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var count := outline.size()
	var back := func(i: int) -> Vector3: return Vector3(outline[i].x, outline[i].y, -depth / 2.0)
	var front := func(i: int) -> Vector3: return Vector3(outline[i].x, outline[i].y, depth / 2.0)
	for i in count:
		points.append(back.call(i))
		points.append(front.call(i))
		var next := (i + 1) % count
		for corner: Vector3 in [front.call(i), back.call(next), back.call(i), front.call(i), front.call(next), back.call(next)]:
			tool.add_vertex(corner)
		if i > 0 and i < count - 1:
			for corner: Vector3 in [front.call(0), front.call(next), front.call(i), back.call(0), back.call(i), back.call(next)]:
				tool.add_vertex(corner)
	tool.generate_normals()
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return {"shape": shape, "mesh": tool.commit()}


## A cylinder that is narrower or wider at the top.
static func cone_shape(radius: float, height: float, top: float) -> ConvexPolygonShape3D:
	var points := PackedVector3Array()
	for i in 16:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0)
		points.append(way * radius + Vector3.DOWN * height / 2.0)
		points.append(way * maxf(top, 0.01) + Vector3.UP * height / 2.0)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	return shape


static func collision(parent: Node, shape: Shape3D, at := Vector3.ZERO) -> CollisionShape3D:
	var made := CollisionShape3D.new()
	made.shape = shape
	made.position = at
	parent.add_child(made)
	return made


static func box_shape(size: Vector3) -> BoxShape3D:
	var made := BoxShape3D.new()
	made.size = size
	return made


static func box(parent: Node, at: Vector3, size: Vector3, color: Color, yaw := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = deg_to_rad(yaw)
	parent.add_child(body)
	collision(body, box_shape(size))
	mesh(body, box_mesh(size), Vector3.ZERO, grid_material(color))
	return body


## A slope that starts at the floor and climbs away from you (towards -Z).
## `at` is the middle of its low edge.
static func ramp(parent: Node, at: Vector3, width: float, length: float, height: float,
		color: Color, yaw := 0.0) -> StaticBody3D:
	var w := width / 2.0
	var points := PackedVector3Array([
		Vector3(-w, 0, 0), Vector3(w, 0, 0),
		Vector3(-w, 0, -length), Vector3(w, 0, -length),
		Vector3(-w, height, -length), Vector3(w, height, -length),
	])
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in [0, 4, 5, 0, 5, 1, 2, 3, 5, 2, 5, 4, 0, 2, 4, 1, 5, 3]:
		tool.set_smooth_group(-1)
		tool.add_vertex(points[index])
	tool.generate_normals()
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = deg_to_rad(yaw)
	parent.add_child(body)
	collision(body, shape)
	mesh(body, tool.commit(), Vector3.ZERO, grid_material(color))
	_ramp_foot(body, width, length, height, color)
	return body


## A curve that eases the floor into the foot of a ramp. It reaches as far out in
## front as it does up the slope, and leaves the rest of the ramp as it is.
static func _ramp_foot(body: Node3D, width: float, length: float, height: float, color: Color) -> void:
	var reach := minf(RAMP_FOOT, length * 0.3)
	var steep := height / length
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var parts := 10
	for i in parts:
		var edges: Array[Vector3] = []
		for along: float in [lerpf(-reach, reach, float(i) / parts), lerpf(-reach, reach, float(i + 1) / parts)]:
			for side: float in [-width / 2.0, width / 2.0]:
				edges.append(Vector3(side, steep * (along + reach) ** 2 / (4.0 * reach) + 0.002, -along))
				edges.append(Vector3(side, maxf(0.0, steep * along), -along))
		# Near left, its base, near right, its base, then the same four further on.
		for corner: int in [0, 4, 6, 0, 6, 2, 0, 1, 5, 0, 5, 4, 2, 7, 3, 2, 6, 7]:
			tool.add_vertex(edges[corner])
	tool.generate_normals()
	var skin := tool.commit()
	mesh(body, skin, Vector3.ZERO, grid_material(color))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(skin.get_faces())
	collision(body, shape)


static func label(parent: Node, at: Vector3, text: String, size := 96) -> Label3D:
	var made := Label3D.new()
	made.text = text
	made.position = at
	made.font_size = size
	made.pixel_size = 0.012
	made.outline_size = 24
	made.outline_modulate = Color(0.1, 0.11, 0.13)
	made.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(made)
	return made


static func area(parent: Node, at: Vector3, shape: Shape3D) -> Area3D:
	var made := Area3D.new()
	made.position = at
	made.collision_mask = LOOSE
	parent.add_child(made)
	collision(made, shape)
	return made
