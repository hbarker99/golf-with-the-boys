extends Node3D
## Steep Hill in Lincoln, from the Jew's House up to Castle Hill square: the ground, every
## building, garden walls, and straw bales where other streets lead off. The shapes are in the
## .ground file next to the course, in real metres and made by hole-ideas/lincoln/game/
## make_street.py in the project folder. Everything is built `scale` times bigger than life,
## so that the ball looks small.

const BUILDINGS := """
shader_type spatial;
render_mode RENDER;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.9;
void fragment() {
	ALBEDO = texture(picture, UV).rgb * tint.rgb * COLOR.rgb;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
}
"""
## Setts down the middle, flagstones along the shops, and plain ground further off.
const GROUND := """
shader_type spatial;
uniform sampler2D paint : filter_linear, repeat_disable;
uniform vec2 corner;
uniform vec2 reach;
uniform float scale = 1.0;
varying vec3 world;
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
vec4 stones(vec2 p, vec2 size, float gap) {
	vec2 cell = p / size;
	cell.x += 0.5 * mod(floor(cell.y), 2.0);
	vec2 blur = fwidth(p / size);
	vec2 edge = min(fract(cell), 1.0 - fract(cell)) * size;
	float line = 1.0 - smoothstep(gap, gap + 0.012 + max(blur.x * size.x, blur.y * size.y), min(edge.x, edge.y));
	return vec4(some(cell), some(cell + 71.0), line, 1.0 - clamp(max(blur.x, blur.y) * 1.6, 0.0, 1.0));
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / scale;
}
void fragment() {
	vec2 p = world.xz;
	vec3 here = texture(paint, (p - corner) / reach).rgb;
	float wall = here.r * 8.0;
	// Flagstones along the walls of the street, and setts in the middle.
	float path = (1.0 - smoothstep(1.12, 1.2, wall)) * smoothstep(-41.0, -40.0, p.y);
	vec4 sett = stones(p.yx, vec2(0.24, 0.13), 0.006);
	vec4 flag = stones(p.yx + 0.3, vec2(0.9, 0.62), 0.008);
	vec3 set_color = mix(vec3(0.22, 0.185, 0.155), vec3(0.37, 0.31, 0.25), mix(0.5, sett.x, sett.w));
	set_color = mix(set_color, vec3(0.31, 0.18, 0.13), step(0.82, sett.y) * sett.w * 0.7);
	set_color *= 1.0 - 0.6 * sett.z * sett.w;
	vec3 flag_color = mix(vec3(0.42, 0.375, 0.3), vec3(0.55, 0.49, 0.39), mix(0.5, flag.x, flag.w));
	flag_color *= 1.0 - 0.6 * flag.z * flag.w;
	float worn = 0.82 + 0.36 * smoothly(p * 0.7) * (0.6 + 0.4 * smoothly(p * 3.1));
	vec3 paved = mix(set_color, flag_color, path) * worn;
	vec2 blades = p * vec2(9.0, 7.0);
	vec3 rest = mix(vec3(0.1, 0.16, 0.045), vec3(0.19, 0.23, 0.08), smoothly(p * 0.35) * 0.6 + 0.4 * smoothly(blades));
	ALBEDO = mix(rest, paved, smoothstep(0.4, 0.6, here.g));
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
"""
const STONE := """
shader_type spatial;
varying vec3 here;
varying vec3 facing;
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
}
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
void fragment() {
	vec2 p = vec2(abs(here.x) + here.z, here.y) / vec2(0.62, 0.3);
	if (facing.y > 0.5) {
		p = vec2(here.x + here.z, 0.5) / vec2(1.3, 1.0);
	}
	p.x += 0.5 * mod(floor(p.y), 2.0) + 0.3 * some(vec2(floor(p.y), 3.0));
	vec2 edge = min(fract(p), 1.0 - fract(p));
	float gap = 1.0 - smoothstep(0.03, 0.09, min(edge.x * 2.0, edge.y));
	vec3 stone = mix(vec3(0.36, 0.31, 0.22), vec3(0.58, 0.51, 0.38), some(p));
	ALBEDO = stone * (1.0 - 0.5 * gap);
	ROUGHNESS = 0.95;
}
"""
const STRAW := """
shader_type spatial;
varying vec3 here;
void vertex() {
	here = VERTEX;
}
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
void fragment() {
	vec2 p = vec2(here.x + here.z, here.y);
	float strand = some(vec2(p.x * 16.0 + 5.0 * some(p * vec2(3.0, 90.0)), p.y * 95.0));
	vec3 straw = mix(vec3(0.33, 0.21, 0.06), vec3(0.72, 0.52, 0.2), strand);
	float string = 1.0 - smoothstep(0.008, 0.014, abs(abs(here.x) - 0.5));
	ALBEDO = mix(straw, vec3(0.12, 0.2, 0.32), string);
	ROUGHNESS = 1.0;
}
"""

## Kept between holes, since reading the buildings takes a moment.
static var _scenes := {}
static var _looks := {}


var _course: Course
var _scale := 1.0
## Where a ball may lie, and how long each has been anywhere else.
var _inside: Image
var _corner := Vector2.ZERO
var _reach := Vector2.ONE
var _outside := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	var file := _course.ground(str(piece.data.get("shapes", "")))
	if file.is_empty():
		_course.problem.emit("The ground file for %s doesn't work" % piece.id)
		return
	_scale = float(file.scale)
	_corner = Vector2(file.paint.at[0], file.paint.at[1])
	_reach = Vector2(file.paint.size[0], file.paint.size[1])
	_inside = Image.new()
	_inside.load_png_from_buffer(Marshalls.base64_to_raw(file.paint.png))
	var ground := _shader(GROUND)
	ground.set_shader_parameter("paint", ImageTexture.create_from_image(_inside))
	ground.set_shader_parameter("corner", _corner)
	ground.set_shader_parameter("reach", _reach)
	ground.set_shader_parameter("scale", _scale)
	_land(file.near, ground, file.green)
	_land(file.far, ground)
	_walls(file.solid)
	_fence(file.fence)
	for model: String in piece.data.get("models", []):
		var path := _course.gadget_folder.path_join("../models/" + model).simplify_path()
		if not _add_buildings(path, file.lift):
			_course.problem.emit("The model %s doesn't work" % model)


## Over a wall and into a garden is lost, once it touches the ground there.
func _physics_process(delta: float) -> void:
	if _inside == null:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := (Vector2(ball.global_position.x, ball.global_position.z) / _scale - _corner) / _reach * Vector2(_inside.get_size())
		var dot := Vector2i(at)
		if ball.held or not ball.grounded or not Rect2i(Vector2i.ZERO, _inside.get_size()).has_point(dot) or _inside.get_pixelv(dot).b > 0.5:
			_outside.erase(ball)
			continue
		_outside[ball] = float(_outside.get(ball, 0.0)) + delta
		if _outside[ball] > 0.6:
			_outside.erase(ball)
			_course.lost.emit(ball, "Over the wall and into a garden. One stroke penalty.")


func _shader(code: String) -> ShaderMaterial:
	if not _looks.has(code):
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = code
		_looks[code] = made
	return _looks[code]


## A sheet of ground from a grid of heights, for the blocks of it that are wanted. With `green`
## it is solid, and leaves out the square that the green fills.
func _land(from: Dictionary, look: Material, green := []) -> void:
	var step := float(from.step)
	var corner := Vector2(from.at[0], from.at[1])
	var rows: Array = from.heights
	var columns: int = rows[0].size()
	var block := int(from.block)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	var known := {}
	var hole := Rect2()
	if green:
		hole = Rect2(green[0] - green[3], green[2] - green[3], green[3] * 2.0, green[3] * 2.0)
	for j in rows.size() - 1:
		var wanted: String = from.blocks[j / block]
		for i in columns - 1:
			if wanted[i / block] == "0" or hole.has_point(corner + Vector2(i + 0.5, j + 0.5) * step):
				continue
			var four := PackedInt32Array()
			for each: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1)]:
				var key := each.y * columns + each.x
				if not known.has(key):
					known[key] = points.size()
					points.append(Vector3(corner.x + each.x * step, rows[each.y][each.x], corner.y + each.y * step) * _scale)
					var across := float(rows[each.y][mini(each.x + 1, columns - 1)]) - float(rows[each.y][maxi(each.x - 1, 0)])
					var along := float(rows[mini(each.y + 1, rows.size() - 1)][each.x]) - float(rows[maxi(each.y - 1, 0)][each.x])
					normals.append(Vector3(-across, 2.0 * step, -along).normalized())
				four.append(known[key])
			order.append_array([four[0], four[1], four[2], four[1], four[3], four[2]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Build.mesh(self, sheet, Vector3.ZERO, look)
	if green:
		var body := StaticBody3D.new()
		add_child(body)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(sheet.get_faces())
		Build.collision(body, shape)


## Every building is a solid block, as far as the ball can tell.
func _walls(solid: Array) -> void:
	for each: Dictionary in solid:
		var outline := PackedVector2Array()
		for at: Array in each.outline:
			outline.append(Vector2(at[0], at[1]) * _scale)
		var body := StaticBody3D.new()
		body.name = str(each.name)
		add_child(body)
		for part in Geometry2D.decompose_polygon_in_convex(outline):
			var corners := PackedVector3Array()
			for at in part:
				corners.append(Vector3(at.x, each.y[0] * _scale, at.y))
				corners.append(Vector3(at.x, each.y[1] * _scale, at.y))
			var shape := ConvexPolygonShape3D.new()
			shape.points = corners
			Build.collision(body, shape)


## Garden walls, and bales two high. The solid part goes down into the ground, so nothing
## slips under, and each piece leans with the hill.
func _fence(pieces: Array) -> void:
	var stone := _shader(STONE)
	var straw := _shader(STRAW)
	for i in pieces.size():
		var from: Dictionary = pieces[i]
		var long := float(from.long) * _scale
		var body := StaticBody3D.new()
		body.position = Vector3(from.at[0], from.at[1], from.at[2]) * _scale
		body.rotation.y = deg_to_rad(from.turn)
		add_child(body)
		var lean := Node3D.new()
		lean.rotation.z = deg_to_rad(from.tilt)
		body.add_child(lean)
		var high := (1.3 if from.kind == "wall" else 1.0) * _scale
		var thick := (0.4 if from.kind == "wall" else 0.58) * _scale
		var solid := Build.collision(body, Build.box_shape(Vector3(long + 0.12, high * 2.0, thick)))
		solid.rotation.z = lean.rotation.z
		if from.kind == "wall":
			Build.mesh(lean, Build.box_mesh(Vector3(long + 0.06, high * 1.6, thick - 0.06)), Vector3(0, high * 0.2 - 0.06, 0), stone)
			Build.mesh(lean, Build.box_mesh(Vector3(long + 0.1, 0.12, thick + 0.1)), Vector3(0, high - 0.06, 0), stone)
			continue
		for layer in 2:
			var bale := Build.mesh(lean, Build.box_mesh(Vector3(long - 0.05, high * 0.49, thick - 0.02)), Vector3(0, high * (0.25 + layer * 0.505), 0), straw)
			bale.rotation.y = 0.012 * float((i * 7 + layer * 3) % 5 - 2)
		Build.mesh(lean, Build.box_mesh(Vector3(long, high * 0.5, thick - 0.05)), Vector3(0, high * -0.25, 0), straw)


func _add_buildings(path: String, lift: Dictionary) -> bool:
	if not _scenes.has(path):
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
			return false
		var made := document.generate_scene(state)
		var parts := []
		var looks := {}
		for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			for i in each.mesh.get_surface_count():
				var plain := each.mesh.surface_get_material(i)
				if plain is BaseMaterial3D:
					if not looks.has(plain):
						looks[plain] = _look(plain)
					each.mesh.surface_set_material(i, looks[plain])
			var place := each.transform
			var parent := each.get_parent() as Node3D
			var called := ""
			while parent:
				if parent.get_parent() and parent.get_parent().get_parent() == null:
					called = parent.name
				place = parent.transform * place
				parent = parent.get_parent() as Node3D
			parts.append([each.mesh, place, called])
		made.free()
		_scenes[path] = parts
	for part: Array in _scenes[path]:
		var shown := MeshInstance3D.new()
		shown.mesh = part[0]
		var place: Transform3D = part[1]
		place.origin.y += float(lift.get(part[2], 0.0))
		shown.transform = Transform3D(Basis.from_scale(Vector3.ONE * _scale), Vector3.ZERO) * place
		add_child(shown)
	return true


## Godot's own materials lose their pictures when a wall fades in front of the ball,
## so the buildings get one of ours.
func _look(plain: BaseMaterial3D) -> ShaderMaterial:
	var sides := "cull_disabled" if plain.cull_mode == BaseMaterial3D.CULL_DISABLED else "cull_back"
	var code := BUILDINGS.replace("RENDER", sides)
	var made := ShaderMaterial.new()
	made.shader = _shader(code).shader
	made.set_shader_parameter("picture", plain.albedo_texture)
	made.set_shader_parameter("tint", plain.albedo_color)
	made.set_shader_parameter("rough", plain.roughness)
	return made
