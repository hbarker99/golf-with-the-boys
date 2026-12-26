extends Node3D
## The top of Steep Hill in Lincoln: the ground, every building, and straw bales where the
## street would carry on. The shapes are in the .ground file next to the course, made by
## hole-ideas/lincoln/game/make_street.py in the project folder.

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
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	float north = 150.0 - p.y;
	// The two rows of shops, as straight lines.
	float west = p.x + 3.0 - (-1.7 + (north - 153.3) * 0.094);
	float east = 1.4 + (north - 147.3) * 0.196 - p.x - 3.0;
	float path = (1.0 - smoothstep(0.0, 0.05, min(west, east) - 1.15)) * step(north, 191.0);
	vec4 sett = stones(p.yx, vec2(0.24, 0.13), 0.006);
	vec4 flag = stones(p.yx + 0.3, vec2(0.9, 0.62), 0.008);
	vec3 set_color = mix(vec3(0.22, 0.185, 0.155), vec3(0.37, 0.31, 0.25), mix(0.5, sett.x, sett.w));
	set_color = mix(set_color, vec3(0.31, 0.18, 0.13), step(0.82, sett.y) * sett.w * 0.7);
	set_color *= 1.0 - 0.6 * sett.z * sett.w;
	vec3 flag_color = mix(vec3(0.42, 0.375, 0.3), vec3(0.55, 0.49, 0.39), mix(0.5, flag.x, flag.w));
	flag_color *= 1.0 - 0.6 * flag.z * flag.w;
	float worn = 0.82 + 0.36 * smoothly(p * 0.7) * (0.6 + 0.4 * smoothly(p * 3.1));
	vec3 paved = mix(set_color, flag_color, path) * worn;
	// Paving in the street and the square, grass and yards behind the houses.
	float street = step(-2.0, west) * step(-2.0, east) * step(100.0, north);
	float square = step(190.0, north) * (1.0 - step(236.0, north)) * step(-32.0, p.x) * (1.0 - step(62.0, p.x));
	float town = max(street, square);
	vec3 rest = mix(vec3(0.11, 0.17, 0.05), vec3(0.18, 0.22, 0.08), smoothly(p * 0.3));
	ALBEDO = mix(rest, paved, town);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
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
	float string = 1.0 - smoothstep(0.008, 0.014, abs(abs(here.x) - 0.32));
	ALBEDO = mix(straw, vec3(0.12, 0.2, 0.32), string);
	ROUGHNESS = 1.0;
}
"""

## Kept between holes, since reading the buildings takes a moment.
static var _scenes := {}
static var _looks := {}


func setup(piece: Piece) -> void:
	var file := piece.course.ground(str(piece.data.get("shapes", "")))
	if file.is_empty():
		piece.course.problem.emit("The ground file for %s doesn't work" % piece.id)
		return
	var ground := _shader(GROUND)
	_land(file.near, ground, file.green, true)
	_land(file.far, ground, [], false, file.near)
	_walls(file.solid)
	_bales(file.bales)
	var path := piece.course.gadget_folder.path_join("../models/%s" % str(piece.data.get("model", ""))).simplify_path()
	if not _add_buildings(path):
		piece.course.problem.emit("The model for %s doesn't work" % piece.id)


func _shader(code: String) -> ShaderMaterial:
	if not _looks.has(code):
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = code
		_looks[code] = made
	return _looks[code]


## A sheet of ground from a grid of heights. It leaves out the square that the green fills,
## and with `within`, whatever that other sheet covers.
func _land(from: Dictionary, look: Material, green: Array, solid: bool, within := {}) -> void:
	var step := float(from.step)
	var corner := Vector2(from.at[0], from.at[1])
	var rows: Array = from.heights
	var columns: int = rows[0].size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in rows.size():
		for i in columns:
			var across := float(rows[j][mini(i + 1, columns - 1)]) - float(rows[j][maxi(i - 1, 0)])
			var along := float(rows[mini(j + 1, rows.size() - 1)][i]) - float(rows[maxi(j - 1, 0)][i])
			points.append(Vector3(corner.x + i * step, rows[j][i], corner.y + j * step))
			normals.append(Vector3(-across, 2.0 * step, -along).normalized())
	var hole := Rect2()
	if green:
		hole = Rect2(green[0] - green[3], green[2] - green[3], green[3] * 2.0, green[3] * 2.0)
	elif within:
		hole = Rect2(within.at[0], within.at[1], (within.heights[0].size() - 1) * within.step, (within.heights.size() - 1) * within.step)
	var order := PackedInt32Array()
	for j in rows.size() - 1:
		for i in columns - 1:
			if hole.has_point(corner + Vector2(i + 0.5, j + 0.5) * step):
				continue
			var a := j * columns + i
			order.append_array([a, a + 1, a + columns, a + 1, a + columns + 1, a + columns])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var sheet := ArrayMesh.new()
	sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Build.mesh(self, sheet, Vector3.ZERO, look)
	if solid:
		var body := StaticBody3D.new()
		add_child(body)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(sheet.get_faces())
		Build.collision(body, shape)


## Every building is a solid block, as far as the ball can tell.
func _walls(solid: Array) -> void:
	for each: Dictionary in solid:
		var corners := PackedVector3Array()
		for at: Array in each.outline:
			corners.append(Vector3(at[0], -12, at[1]))
			corners.append(Vector3(at[0], 16, at[1]))
		var shape := ConvexPolygonShape3D.new()
		shape.points = corners
		var body := StaticBody3D.new()
		body.name = str(each.name)
		add_child(body)
		Build.collision(body, shape)


## Two bales high. The solid part goes down into the ground, so nothing slips under.
func _bales(places: Array) -> void:
	var look := _shader(STRAW)
	for i in places.size():
		var at: Array = places[i]
		var body := StaticBody3D.new()
		body.position = Vector3(at[0], at[1], at[2])
		body.rotation.y = deg_to_rad(at[3])
		add_child(body)
		Build.collision(body, Build.box_shape(Vector3(float(at[4]) + 0.06, 2.0, 0.6)), Vector3(0, 0.02, 0))
		for layer in 2:
			var bale := Build.mesh(body, Build.box_mesh(Vector3(float(at[4]) - 0.03, 0.5, 0.58)), Vector3(0, 0.25 + layer * 0.51, 0), look)
			bale.rotation.y = 0.012 * float((i * 7 + layer * 3) % 5 - 2)
		var foot := Build.mesh(body, Build.box_mesh(Vector3(at[4], 0.5, 0.56)), Vector3(0, -0.24, 0), look)
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_buildings(path: String) -> bool:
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
			while parent:
				place = parent.transform * place
				parent = parent.get_parent() as Node3D
			parts.append([each.mesh, place])
		made.free()
		_scenes[path] = parts
	for part: Array in _scenes[path]:
		var shown := MeshInstance3D.new()
		shown.mesh = part[0]
		shown.transform = part[1]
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
