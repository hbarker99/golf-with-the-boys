extends Node3D
## What you see from Steep Hill: the lower city, the Brayford, the South Common and the
## fields beyond, 25 km of it, under a summer sky. The model is made by hole-ideas/lincoln/
## view/make_view.py in the project folder from open map data, in real metres. Nothing here
## can be hit.
##
## The camera can't see further than 900, so everything beyond NEAR is pulled in towards it
## along the line of sight. That looks exactly the same, and things keep their order.

const LIGHT := """
uniform float scale = 1.6;
uniform vec3 sun_way = vec3(-0.59, 0.65, 0.47);
uniform vec3 sun_color = vec3(1.1, 0.95, 0.78);
uniform vec3 shade = vec3(0.56, 0.64, 0.78);
uniform vec3 haze : source_color = vec3(0.77, 0.85, 0.92);
const float NEAR = 330.0;
varying vec3 world;
varying float away;
vec4 pulled_in(vec3 seen, float real) {
	float shown = real < NEAR ? real : NEAR + (870.0 - NEAR) * log(real / NEAR) / log(140.0);
	return vec4(seen * (shown / max(real, 0.001)), 1.0);
}
vec3 lit(vec3 color, vec3 normal) {
	float sky = 0.72 + 0.28 * normal.y;
	return color * (shade * sky + sun_color * max(dot(normal, sun_way), 0.0));
}
vec3 far_off(vec3 color, float seen) {
	float real = seen / scale;
	float thick = 1.0 - exp(-pow(real / 5200.0, 0.8));
	return mix(color, haze, thick * 0.97);
}
"""
const HOUSES := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
LIGHT
varying vec3 paint;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Lincoln's red, weathered.
	paint = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.59, 0.11))), COLOR.rgb, 0.6) * vec3(1.0, 0.98, 0.94);
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	away = length(seen);
	POSITION = PROJECTION_MATRIX * pulled_in(seen, away);
}
void fragment() {
	vec3 normal = normalize(cross(dFdx(world), dFdy(world)));
	if (dot(normal, CAMERA_POSITION_WORLD - world) < 0.0) {
		normal = -normal;
	}
	vec3 color = paint;
	if (UV.y > -5.0) {
		// Rows of windows, which melt into the wall from further off.
		vec2 room = vec2(UV.x / 2.7, (UV.y - 1.5) / 2.75);
		vec2 blur = fwidth(room);
		float clear = 1.0 - smoothstep(0.25, 0.8, max(blur.x, blur.y));
		vec2 f = fract(room);
		vec2 in_x = smoothstep(vec2(0.33), vec2(0.33) + blur + 0.01, f) * (1.0 - smoothstep(vec2(0.67), vec2(0.67) + blur + 0.01, f));
		float pane = in_x.x * smoothstep(0.32, 0.33 + blur.y, f.y) * (1.0 - smoothstep(0.8, 0.81 + blur.y, f.y)) * step(0.0, room.y);
		color = mix(color, vec3(0.035, 0.045, 0.06), mix(0.14, pane * 0.9, clear));
	}
	ALBEDO = far_off(lit(color, normal), away);
}
"""
const LAND := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
LIGHT
varying vec3 up;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	away = length(seen);
	POSITION = PROJECTION_MATRIX * pulled_in(seen, away);
}
void fragment() {
	vec3 color = texture(picture, UV).rgb;
	color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, 0.86);
	// Water is the only blue in the picture. It carries the sky.
	float water = smoothstep(0.01, 0.045, color.b - color.r);
	vec3 way = normalize(CAMERA_POSITION_WORLD - world);
	vec3 shown = lit(color * 0.82, normalize(up));
	shown = mix(shown, mix(vec3(0.16, 0.25, 0.33), vec3(0.62, 0.76, 0.9), pow(1.0 - max(way.y, 0.0), 4.0)), water);
	ALBEDO = far_off(shown, away);
}
"""
const LEAVES := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
LIGHT
varying vec3 paint;
varying vec3 round_;
varying vec3 inside;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = COLOR.rgb;
	round_ = normalize(mat3(MODEL_MATRIX) * NORMAL);
	inside = VERTEX;
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	away = length(seen);
	POSITION = PROJECTION_MATRIX * pulled_in(seen, away);
}
float some(vec3 p) {
	return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5);
}
void fragment() {
	vec3 normal = normalize(round_);
	float near = 1.0 - smoothstep(250.0, 900.0, away);
	float tuft = mix(0.5, some(world * 0.9) * 0.6 + some(world * 2.3) * 0.4, near);
	vec3 color = paint * (0.45 + 0.55 * smoothstep(-0.7, 0.8, normal.y)) * (0.6 + 0.8 * tuft);
	ALBEDO = far_off(lit(color, normalize(normal + (tuft - 0.5) * 0.9)), away);
}
"""
## Nothing here may use TIME: the light from the sky would be worked out again for every single frame.
const SKY := """
shader_type sky;
uniform sampler2D picture : source_color, filter_linear, repeat_enable;
uniform vec3 sun_way = vec3(-0.59, 0.65, 0.47);
uniform vec3 haze : source_color = vec3(0.77, 0.85, 0.92);
void sky() {
	vec3 way = EYEDIR;
	if (AT_CUBEMAP_PASS && way.y < 0.0) {
		// Light thrown back up by the street and the walls.
		COLOR = mix(vec3(0.42, 0.40, 0.37), vec3(0.24, 0.20, 0.155), smoothstep(0.0, -0.5, way.y));
	} else {
		float up = asin(clamp(way.y, -1.0, 1.0));
		vec2 at = vec2(atan(way.x, -way.z) / TAU, (PI * 0.5 - up) / (PI * 0.6667) / 0.7598);
		vec3 color = textureLod(picture, vec2(at.x, clamp(at.y, 0.001, 0.985)), 0.0).rgb;
		color = mix(color, haze, smoothstep(0.045, -0.004, way.y));
		float near = dot(way, sun_way);
		if (!AT_CUBEMAP_PASS) {
			color += vec3(1.0, 0.93, 0.8) * (smoothstep(0.99985, 0.99993, near) * 3.0 + 0.35 * pow(max(near, 0.0), 900.0));
		}
		COLOR = color;
	}
}
"""
const KEPT := ["sky", "ambient_light_source", "ambient_light_sky_contribution", "ambient_light_energy", "ambient_light_color",
		"reflected_light_source", "glow_enabled", "glow_intensity", "glow_bloom", "glow_hdr_threshold", "glow_blend_mode",
		"tonemap_mode", "tonemap_exposure", "tonemap_white", "adjustment_enabled", "adjustment_contrast", "adjustment_saturation"]

## Places on the street to look from, and how far off things start being pulled in: see LIGHT.
const STREET := [Vector3(-6, -28, 212), Vector3(20, -10, 110), Vector3(0, 6, -20), Vector3(-40, 30, -60), Vector3(30, 25, 60)]
const NEAR := 330.0 / 1.6

## Kept between holes, since reading it all takes a moment.
static var _parts := []
static var _looks := {}
static var _picture: Texture2D

var _course: Course
var _scale := 1.6
var _air: Environment
var _before := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_scale = float(piece.data.get("scale", _scale))
	if not _read(_course.gadget_folder.path_join("../models/" + str(piece.data.get("model", ""))).simplify_path()):
		_course.problem.emit("The view for %s doesn't work" % piece.id)
		return
	for part: Array in _parts:
		_add(part[0], part[1])


func _ready() -> void:
	# The game sets its own light once the course is there, and ours goes on top.
	if _course.process_mode != PROCESS_MODE_DISABLED:
		_weather.call_deferred()


## The course was there already, and it is only now that the light is its own.
func lit() -> void:
	_weather()


func _exit_tree() -> void:
	if _air:
		for key: String in _before:
			_air.set(key, _before[key])


func _weather() -> void:
	if not is_inside_tree():
		return
	_air = get_world_3d().environment
	if _air == null:
		return
	for key: String in KEPT:
		_before[key] = _air.get(key)
	if _picture == null:
		var file := _course.gadget_folder.path_join("../textures/lincoln-sky.jpg").simplify_path()
		var made := Image.load_from_file(file)
		if made == null:
			_course.problem.emit("The sky picture for Lincoln is missing")
			return
		_picture = ImageTexture.create_from_image(made)
	var paint := ShaderMaterial.new()
	paint.shader = _shader(SKY)
	paint.set_shader_parameter("picture", _picture)
	_air.sky = Sky.new()
	_air.sky.sky_material = paint
	_air.sky.radiance_size = Sky.RADIANCE_SIZE_64
	_air.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_air.ambient_light_sky_contribution = 1.0
	_air.ambient_light_energy = 1.7
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_air.glow_enabled = true
	_air.glow_intensity = 0.5
	_air.glow_bloom = 0.0
	_air.glow_hdr_threshold = 0.95
	_air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_air.adjustment_enabled = true
	_air.adjustment_contrast = 1.0
	_air.adjustment_saturation = 1.06


static func _shader(code: String) -> Shader:
	var made := Shader.new()
	made.code = code.replace("\nLIGHT\n", LIGHT)
	return made


static func _look(kind: String) -> ShaderMaterial:
	if not _looks.has(kind):
		var made := ShaderMaterial.new()
		made.shader = _shader({"houses": HOUSES, "pylons": HOUSES, "trees": LEAVES}.get(kind, LAND))
		_looks[kind] = made
	return _looks[kind]


## Turns the file into meshes, and its dots into trees.
static func _read(path: String) -> bool:
	if not _parts.is_empty():
		return true
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return false
	var made := document.generate_scene(state)
	for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		var kind := str(each.name).get_slice("_", 0)
		var look := _look(kind)
		if kind == "trees":
			for many: MultiMesh in _trees(each.mesh, int(str(each.name).get_slice("_", 2))):
				_parts.append([many, look])
			continue
		var plain := each.mesh.surface_get_material(0)
		if plain is BaseMaterial3D and plain.albedo_texture:
			look.set_shader_parameter("picture", plain.albedo_texture)
		each.mesh.surface_set_material(0, null)
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.mesh = each.mesh
		one.instance_count = 1
		one.set_instance_transform(0, Transform3D.IDENTITY)
		_parts.append([one, look])
	made.free()
	return true


## In lots by which way they are, and near or far, so that those behind you needn't be drawn.
static func _trees(dots: Mesh, far: int) -> Array[MultiMesh]:
	var arrays := dots.surface_get_arrays(0)
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var sizes: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var ways := {}
	for i in places.size():
		var out := Vector2(places[i].x, places[i].z)
		var way := floori((out.angle() + PI) / TAU * 16.0) % 16 + 16 * clampi(floori(log(maxf(out.length(), 1.0) / 500.0) / log(2.0)), 0, 5)
		if not ways.has(way):
			ways[way] = PackedInt32Array()
		ways[way].append(i)
	var crown := _crown([[9, 7], [6, 4], [4, 1]][mini(far, 2)])
	var all: Array[MultiMesh] = []
	for way: int in ways:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.mesh = crown
		many.instance_count = ways[way].size()
		for k in many.instance_count:
			var i: int = ways[way][k]
			var turn := Basis(Vector3.UP, i * 2.4).scaled(Vector3(sizes[i].y, sizes[i].x * 0.47, sizes[i].y))
			many.set_instance_transform(k, Transform3D(turn, places[i] + Vector3(0, sizes[i].x * 0.52, 0)))
			many.set_instance_color(k, colors[i])
		all.append(many)
	return all


## A lumpy ball of leaves.
static func _crown(cuts: Array) -> Mesh:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = cuts[0]
	ball.rings = cuts[1]
	var arrays := ball.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var p := points[i]
		points[i] = p * (1.0 + 0.17 * sin(p.x * 5.1 + 1.0) * cos(p.z * 4.7) + 0.13 * sin(p.y * 6.3 + p.x * 3.0))
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_TEX_UV] = null
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func _add(many: MultiMesh, look: Material) -> void:
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = look
	shown.scale = Vector3.ONE * _scale
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.custom_aabb = _reach(many)
	add_child(shown)


## Roughly where a part ends up once it's pulled in, seen from any place on the street.
static func _reach(many: MultiMesh) -> AABB:
	var dots := PackedVector3Array()
	if many.use_colors:   # trees
		for i in range(0, many.instance_count, clampi(many.instance_count / 150, 1, 7)):
			dots.append(many.get_instance_transform(i).origin)
	else:
		var corners: PackedVector3Array = many.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, corners.size(), clampi(corners.size() / 150, 1, 97)):
			dots.append(corners[i])
	var found := AABB()
	var first := true
	for from: Vector3 in STREET:
		for dot in dots:
			var way := dot - from
			var real := way.length()
			# In real metres, like the parts. The shaders do the same in the game's.
			if real > NEAR:
				dot = from + way * ((NEAR + (870.0 / 1.6 - NEAR) * log(real / NEAR) / log(140.0)) / real)
			if first:
				found = AABB(dot, Vector3.ZERO)
				first = false
			found = found.expand(dot)
	return found.grow(45.0)
