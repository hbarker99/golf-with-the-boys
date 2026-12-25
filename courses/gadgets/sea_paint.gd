extends RefCounted
## Not a gadget: the finished looks of the underwater holes use this for their paint and
## their models. The models come from tools/models/, and each part of one says which of the
## KINDS it is painted with. Keep the same one for a whole look, so that everything of the
## same kind is drawn with the same material.

const KINDS := ["plain", "gloss", "paint", "turf", "planks", "wood", "oldwood", "brass", "glass", "cloth",
	"stripe", "glow", "stack", "cloud", "wing", "tile"]

## `base` is the colour of what has none of its own, and of the odd stripes of `stripe`.
const SURFACE := """
shader_type spatial;
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
// 1 for models, whose colours are painted on.
uniform float painted = 0.0;
uniform vec3 sky_top = vec3(0.16, 0.50, 0.80);
uniform vec3 sky_low = vec3(0.72, 0.89, 0.95);
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 place;
varying vec3 facing;
float seam(float at, float size, float width, float pixel) {
	float blur = pixel / size;
	float d = abs(fract(at / size - 0.5) - 0.5);
	return (1.0 - smoothstep(width / size, width / size + blur * 1.5, d)) * (1.0 - clamp(blur * 3.0, 0.0, 1.0));
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float loose = painted * COLOR.a;
	if (kind == 9) {
		VERTEX += vec3(0.14, 0.03, 0.10) * loose * (sin(TIME * 5.0 + root.x * 1.7 + root.z * 1.3) + 0.5 * sin(TIME * 8.3 + root.z * 2.9));
	} else if (kind == 14) {
		// Gulls flap for a while, then glide.
		float own = length(MODEL_MATRIX[0].xyz) * 85.0;
		VERTEX.y += loose * (0.08 + 0.34 * smoothstep(-0.2, 0.5, sin(TIME * 0.7 + own * 2.0)) * sin(TIME * 9.0 + own));
	}
	// In metres, but moving along with whatever it is.
	place = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	facing = NORMAL;
}
void fragment() {
	vec3 color = base.rgb;
	if (painted > 0.5) color = kind == 10 ? mix(COLOR.rgb, base.rgb, step(0.5, COLOR.a)) : color * COLOR.rgb;
	vec3 n = normalize(facing);
	vec3 side = abs(n);
	vec3 out_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	vec3 back = reflect(eye, out_way);
	float rim = pow(1.0 - abs(dot(eye, out_way)), 4.0);
	vec2 p = side.y > 0.6 ? place.xz : (side.x > side.z ? place.zy : place.xy);
	float pixel = length(fwidth(place));
	float fine = clamp(1.0 - pixel * 14.0, 0.0, 1.0);
	float big = texture(sea, p * 0.031).g;
	float mid = texture(sea, p * 0.17 + 0.3).g;
	float grit = texture(sea, p * 0.6).b;
	vec3 glow = vec3(0.0);
	float shine = 0.0;
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	if (kind == 1 || kind == 10) {
		ROUGHNESS = kind == 1 ? 0.3 : 0.8;
		shine = kind == 1 ? 0.16 : 0.0;
		color *= 0.93 + 0.12 * mid;
	} else if (kind == 2) {
		// Thick boat paint, chipped here and there, with rust running down from it.
		float wear = texture(sea, p * vec2(0.13, 0.09)).g * 0.7 + texture(sea, p * 0.53 + 0.4).g * 0.3;
		float chip = smoothstep(0.835, 0.85, wear) * fine;
		float run = smoothstep(0.62, 0.8, texture(sea, vec2(p.x * 0.45, p.y * 0.05)).g) * (1.0 - side.y);
		color *= 0.75 + 0.14 * big + 0.05 * mid;
		color = mix(color, color * vec3(0.86, 0.72, 0.55), run * 0.3);
		color = mix(color, mix(vec3(0.33, 0.16, 0.08), vec3(0.58, 0.31, 0.16), grit), chip * 0.9);
		ROUGHNESS = mix(0.4, 0.9, chip);
		shine = 0.12 * (1.0 - chip);
	} else if (kind == 3) {
		float blades = mix(0.5, texture(sea, place.xz * 0.55).b, 0.75 * exp(-length(VERTEX) * 0.06));
		float stripe = smoothstep(-0.05, 0.05, sin(place.z * 1.5708)) * (1.0 - clamp(pixel * 1.6, 0.0, 1.0));
		color = mix(vec3(0.115, 0.37, 0.12), vec3(0.22, 0.57, 0.19), smoothstep(0.2, 0.8, blades)) * (0.95 + 0.09 * stripe);
		color = mix(color, color * vec3(1.35, 1.1, 0.8), smoothstep(0.35, 0.7, texture(sea, place.xz * 0.05).g) * 0.45);
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
	} else if (kind == 4) {
		// A teak deck. Its boards run along z, and where it turns up it becomes a painted wall.
		float across = abs(place.x) + max(0.0, place.y);
		float board = floor(across / 0.32);
		float own = hash(vec2(board, 3.0 + sign(place.x)));
		float grain = texture(sea, vec2(across * 0.9, place.z * 0.045 + own)).b * 0.55 + texture(sea, vec2(across * 0.35, place.z * 0.02 + own * 7.0)).g * 0.45;
		color *= (0.70 + 0.16 * own) * (0.78 + 0.42 * mix(0.5, grain, fine));
		float caulk = max(seam(across, 0.32, 0.014, pixel), seam(place.z + own * 5.0, 5.0, 0.012, pixel));
		color *= 1.0 - 0.7 * caulk;
		ROUGHNESS = 0.42;
		shine = 0.10;
	}
	if (kind == 3 || kind == 4) {
		float wall = smoothstep(0.78, 0.66, side.y);
		vec3 white = vec3(0.93, 0.92, 0.87) * (0.78 + 0.16 * texture(sea, vec2(place.z, place.y) * 0.11).g) * (1.0 - 0.25 * seam(place.z, 4.0, 0.05, pixel));
		color = mix(color, white, wall);
	} else if (kind == 5 || kind == 6) {
		vec2 q = side.y > 0.6 && side.x < 0.6 ? place.zx : p.yx;
		float grain = texture(sea, q * vec2(0.05, 1.3)).b * 0.5 + texture(sea, q * vec2(0.03, 0.45)).g * 0.5;
		color *= 0.7 + 0.55 * mix(0.5, grain, max(fine, 0.3));
		if (kind == 6) color = mix(color, vec3(0.33, 0.42, 0.26), smoothstep(0.55, 0.75, mid) * 0.5);
		else { ROUGHNESS = 0.4; shine = 0.10; }
	} else if (kind == 7) {
		float up = back.y + 0.06 * (mid - 0.5);
		vec3 seen = mix(vec3(0.62, 0.45, 0.28), mix(vec3(1.0, 0.95, 0.8), sky_low, 0.25), smoothstep(-0.3, 0.2, up));
		color = mix(color * vec3(1.04, 0.97, 0.84), vec3(0.30, 0.55, 0.45), smoothstep(0.66, 0.78, mid) * 0.6) * (seen * (0.9 + 0.3 * smoothstep(0.35, 0.75, up) * (1.0 - smoothstep(0.75, 1.0, up))));
		ROUGHNESS = 0.3;
		SPECULAR = 0.7;
	} else if (kind == 8) {
		color = mix(color, mix(sky_low, sky_top, clamp(back.y * 1.4, 0.0, 1.0)), 0.22 + 0.5 * rim);
		// A streak of light across it, as on every window in a cartoon.
		color += 0.10 * smoothstep(0.03, 0.0, abs(fract((p.x + p.y) * 0.31) - 0.4) - 0.07);
		ROUGHNESS = 0.1;
	} else if (kind == 11) {
		glow = color * 1.1;
	} else if (kind == 12) {
		// A stack of rock out at sea: layers, grass on top and weed where the waves reach.
		float layer = texture(sea, vec2((place.x + place.z) * 0.006, place.y * 0.09 + big * 0.25)).g;
		color *= 0.62 + 0.62 * smoothstep(0.25, 0.75, layer * 0.6 + texture(sea, p * 0.045).g * 0.4) + 0.08 * grit;
		float grass = smoothstep(0.62, 0.80, n.y + 0.35 * (mid - 0.5)) * smoothstep(5.0, 11.0, place.y);
		color = mix(color, mix(vec3(0.28, 0.50, 0.20), vec3(0.56, 0.74, 0.30), mid), grass);
		color = mix(color, vec3(0.16, 0.21, 0.18) * (0.8 + 0.5 * mid), 1.0 - smoothstep(1.6, 3.6, place.y + 3.0 * (mid - 0.5)));
		float off = length(VERTEX);
		glow = sky_low * smoothstep(90.0, 620.0, off) * 0.8;
		color *= 1.0 - smoothstep(90.0, 620.0, off) * 0.85;
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
	} else if (kind == 13) {
		// Clouds and smoke are bright all over, with a hint of blue underneath.
		glow = mix(vec3(0.74, 0.85, 0.94), vec3(1.0), smoothstep(-0.7, 0.6, out_way.y + 0.3 * out_way.x)) * 0.92;
		color = vec3(0.05);
		SPECULAR = 0.0;
	} else if (kind == 15) {
		float grout = max(seam(p.x, 0.5, 0.02, pixel), seam(p.y, 0.5, 0.02, pixel));
		color = mix(color * (0.9 + 0.16 * hash(floor(p / 0.5 + 0.5))), vec3(0.9, 0.97, 0.97), grout * 0.7);
		vec2 at = place.xz * 0.12;
		color *= 0.9 + 0.8 * min(texture(sea, at + TIME * 0.018).r, texture(sea, at.yx * 0.8 - TIME * 0.014).r);
		ROUGHNESS = 0.25;
	}
	if (shine > 0.0) glow += mix(sky_low, sky_top, clamp(back.y, 0.0, 1.0)) * shine * smoothstep(-0.1, 0.3, back.y) * (0.2 + 2.4 * rim);
	ALBEDO = color;
	EMISSION = glow;
}
"""

static var _shaders := {}

var sea: Texture2D

var _course: Course
var _prefix := ""
var _looks := {}
var _models := {}


## `prefix` is what the names of this look's models start with. False if the paint is missing.
func start(course: Course, prefix: String) -> bool:
	_course = course
	_prefix = prefix
	var path := course.gadget_folder.path_join("../textures/sea.png").simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		course.problem.emit("The texture sea.png is missing, so this course stays plain")
		return false
	picture.generate_mipmaps()
	sea = ImageTexture.create_from_image(picture)
	return true


static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var made := Shader.new()
		made.code = code
		_shaders[code] = made
	return _shaders[code]


## Paint of one of the KINDS. `painted` is for models, whose colours are in the mesh.
func look(kind: String, color := Color.WHITE, painted := false) -> ShaderMaterial:
	var key := [kind, color, painted]
	if not _looks.has(key):
		_looks[key] = special(SURFACE, {"kind": maxi(0, KINDS.find(kind)), "base": color, "painted": 1.0 if painted else 0.0})
	return _looks[key]


## A material with a shader of its own.
func special(code: String, settings := {}) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader(code)
	made.set_shader_parameter("sea", sea)
	for key: String in settings:
		made.set_shader_parameter(key, settings[key])
	return made


## The mesh of a model, painted. `color` is for its stripes. Null if it doesn't work.
func model(file: String, color := Color.WHITE, prefix := _prefix) -> Mesh:
	var key := [prefix, file, color]
	if _models.has(key):
		return _models[key]
	_models[key] = null
	var path := _course.gadget_folder.path_join("../models/%s-%s.glb" % [prefix, file]).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		_course.problem.emit("The model %s-%s.glb doesn't work" % [prefix, file])
		return null
	var scene := document.generate_scene(state)
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = each.mesh
		for i in mesh.get_surface_count():
			var kind := str(mesh.surface_get_material(i).resource_name)
			mesh.surface_set_material(i, look(kind, color if kind == "stripe" else Color.WHITE, true))
		_models[key] = mesh
	scene.free()
	return _models[key]


## Puts a model somewhere, and gives it back. Null if it doesn't work.
func put(under: Node3D, file: String, at := Vector3.ZERO, turn := 0.0, color := Color.WHITE, prefix := _prefix) -> MeshInstance3D:
	var mesh := model(file, color, prefix)
	if mesh == null:
		return null
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.position = at
	shown.rotation.y = turn
	under.add_child(shown)
	return shown


## Many of the same mesh. These never fade when they are in front of the ball, so they
## are for things that never are.
func many(under: Node3D, mesh: Mesh, places: Array[Transform3D], paint: Material = null, shadows := true) -> MultiMeshInstance3D:
	if mesh == null or places.is_empty():
		return null
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = mesh
	all.instance_count = places.size()
	for i in places.size():
		all.set_instance_transform(i, places[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	shown.material_override = paint
	if not shadows:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(shown)
	return shown


## Gives everything you can see of a piece the same paint.
func paint(what: Node, material: Material) -> void:
	for each: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
		each.material_override = material


## Hides everything you can see of something, but leaves it as solid as it was.
func hide(what: Node) -> void:
	for each: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
		each.visible = false
