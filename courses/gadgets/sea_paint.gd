extends RefCounted
## Not a gadget: the finished looks of the underwater holes use this for their paint and
## their models. The models come from tools/models/, and each part of one says which of the
## KINDS it is painted with. Keep the same one for a whole look, so that everything of the
## same kind is drawn with the same material.

## Where the boards of a wall start counting, in skin_deck().
const WALL := 38.0
const KINDS := ["plain", "gloss", "paint", "turf", "planks", "wood", "oldwood", "brass", "glass", "cloth",
	"stripe", "glow", "stack", "cloud", "wing", "tile", "coral", "kelp", "sand", "hull", "fairway", "iron",
	"skin", "clay", "dusk", "lit", "flesh", "pearl"]

## The net of light that waves throw on whatever is under them. `out_way` is the way that a
## place faces.
const SUNLIGHT := """
vec3 sunlight(sampler2D net, vec3 world, vec3 out_way) {
	vec2 at = world.xz + world.y * vec2(0.4, 0.25);
	float light = min(texture(net, at * 0.055 + TIME * vec2(0.013, 0.008)).r, texture(net, at.yx * 0.044 - TIME * vec2(0.009, 0.014)).r);
	return vec3(0.62, 0.95, 0.85) * light * light * 4.4 * smoothstep(0.05, 0.6, abs(out_way.y));
}
"""
## `base` is the colour of what has none of its own, and of the odd stripes of `stripe`.
const SURFACE := """
shader_type spatial;
""" + SUNLIGHT + """
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
// 1 for models, whose colours are painted on.
uniform float painted = 0.0;
// Sunlight through the waves, for places under water.
uniform float ripples = 0.0;
uniform vec3 sky_top = vec3(0.16, 0.50, 0.80);
uniform vec3 sky_low = vec3(0.72, 0.89, 0.95);
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 place;
varying vec3 facing;
float seam(float at, float size, float width, float pixel) {
	float blur = pixel / size;
	float d = abs(fract(at / size - 0.5) - 0.5);
	// Thinner than a point of the picture it gets fainter, not wider.
	float faint = min(1.0, 1.5 * width / max(pixel, 0.0001));
	return (1.0 - smoothstep(width / size, width / size + blur * 1.5, d)) * faint * (1.0 - clamp(blur * 3.0, 0.0, 1.0));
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
	if (kind == 17) {
		float high = VERTEX.y * VERTEX.y * 0.012;
		VERTEX.x += sin(TIME * 0.8 + MODEL_MATRIX[3].x + VERTEX.y * 0.35) * high;
		VERTEX.z += cos(TIME * 0.63 + MODEL_MATRIX[3].z + VERTEX.y * 0.3) * high;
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
		// Seen from low down, a point covers much more along the boards than across them.
		float caulk = max(seam(across, 0.32, 0.014, fwidth(place.x) + fwidth(place.y)), seam(place.z + own * 5.0, 5.0, 0.012, fwidth(place.z)));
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
	if (kind == 16 || kind == 17) {
		color *= 0.80 + 0.40 * texture(sea, p * 0.23).g;
		ROUGHNESS = 0.7;
	} else if (kind == 18) {
		float ripple = sin(place.x * 1.1 + place.z * 2.0 + texture(sea, place.xz * 0.02).g * 26.0);
		color = mix(vec3(0.62, 0.52, 0.32), vec3(0.86, 0.76, 0.54), smoothstep(0.3, 0.7, texture(sea, place.xz * 0.013).g)) * (0.86 + 0.2 * texture(sea, place.xz * 0.31).b) * (0.94 + 0.08 * ripple * smoothstep(0.6, 0.9, n.y));
		// Bare rock where it is steep, and the dark further down.
		vec3 cliff = mix(vec3(0.20, 0.27, 0.33), vec3(0.47, 0.52, 0.53), texture(sea, vec2((place.x + place.z) * 0.05, place.y * 0.022)).g * 0.7 + 0.3 * mid);
		color = mix(cliff, color, smoothstep(0.55, 0.85, n.y));
		color = mix(color, vec3(0.01, 0.05, 0.10), smoothstep(-7.0, -24.0, place.y));
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (kind == 19 || kind == 20) {
		// The old boards of a wreck, which follow the road by their UV: across, and along.
		float board = floor(UV.x / 0.38);
		float own = hash(vec2(board, 5.0));
		float end = floor((UV.y + own * 9.0) / 4.5);
		float each = hash(vec2(board, end));
		float grain = texture(sea, vec2(UV.x * 0.8, UV.y * 0.04 + each)).b * 0.5 + texture(sea, vec2(UV.x * 0.3, UV.y * 0.02 + each * 7.0)).g * 0.5;
		vec3 old = base.rgb * (0.62 + 0.38 * each) * (0.70 + 0.55 * mix(0.5, grain, fine));
		float gap = max(seam(UV.x, 0.38, 0.018, pixel), seam(UV.y + own * 9.0, 4.5, 0.02, pixel));
		old *= 1.0 - 0.8 * gap;
		float slime = smoothstep(0.52, 0.72, texture(sea, place.xz * 0.045 + place.y * 0.05).g * 0.7 + 0.3 * texture(sea, p * 0.21).g);
		old = mix(old, vec3(0.30, 0.50, 0.22) * (0.75 + 0.5 * grain), slime * 0.5 * (1.0 - 0.5 * gap));
		ROUGHNESS = 0.8;
		if (kind == 20) {
			float blades = mix(0.5, texture(sea, place.xz * 0.55).b, 0.75 * exp(-length(VERTEX) * 0.06));
			float stripe = smoothstep(-0.05, 0.05, sin(UV.y * 1.5708)) * (1.0 - clamp(pixel * 1.6, 0.0, 1.0));
			vec3 grass = mix(vec3(0.115, 0.37, 0.12), vec3(0.22, 0.57, 0.19), smoothstep(0.2, 0.8, blades)) * (0.95 + 0.09 * stripe);
			old = mix(old, grass, smoothstep(0.62, 0.80, n.y + 0.12 * (mid - 0.5)) * step(abs(UV.x), 50.0));
		}
		color = old;
	} else if (kind == 21) {
		float rust = smoothstep(0.35, 0.65, texture(sea, p * 0.37).g * 0.6 + 0.4 * mid);
		color = mix(color * (0.8 + 0.3 * grit), mix(vec3(0.42, 0.20, 0.11), vec3(0.66, 0.38, 0.20), grit), rust * 0.75);
		ROUGHNESS = 0.7;
		shine = 0.06;
	} else if (kind == 22) {
		// Wet skin with darker freckles. The suckers are painted on by how see-through it is.
		float spot = smoothstep(0.60, 0.76, texture(sea, p * 0.7 + 0.1).g);
		color *= 0.86 + 0.24 * mid;
		color = mix(color, color * vec3(0.72, 0.42, 0.55), spot * 0.7 * (1.0 - COLOR.a));
		ROUGHNESS = 0.3;
		shine = 0.12;
	} else if (kind == 23) {
		color *= (0.78 + 0.34 * mid) * (0.95 + 0.05 * sin(place.y * 55.0) * fine);
		color = mix(color, vec3(0.45, 0.58, 0.46), smoothstep(0.66, 0.76, texture(sea, p * 0.29).g) * 0.6);
		ROUGHNESS = 0.6;
	}
	if (kind == 24) {
		// Violet rock, with specks of something that glows.
		color *= 0.50 + 0.55 * texture(sea, p * 0.07).g + 0.25 * grit;
		color = mix(color, vec3(0.70, 0.65, 0.92), smoothstep(0.55, 0.95, n.y + 0.5 * (mid - 0.5)) * 0.55);
		vec2 cell = p * 1.6;
		vec2 off = fract(cell) - 0.5 - 0.3 * (vec2(hash(floor(cell)), hash(floor(cell) + 7.0)) - 0.5);
		glow = vec3(1.0, 0.55, 0.88) * smoothstep(0.07, 0.03, length(off)) * step(0.80, hash(floor(cell) + 3.0)) * fine;
		ROUGHNESS = 0.95;
	} else if (kind == 25) {
		// Coral that glows a little. What has hardly any colour is the rock it sits on.
		float grey = dot(color, vec3(0.333));
		float strong = smoothstep(0.10, 0.28, max(color.r, max(color.g, color.b)) - min(color.r, min(color.g, color.b)));
		bool own = base.r + base.g + base.b < 2.9;
		if (own) {
			// All in one colour: only how light it is comes from the model.
			strong = 1.0;
			color = base.rgb * (0.55 + 0.75 * dot(COLOR.rgb, vec3(0.333)));
		}
		vec3 bright = own ? color * (0.8 + 0.4 * mid) : clamp(vec3(grey) + (color - grey) * 1.55 + 0.10, 0.0, 1.0) * (0.75 + 0.45 * mid);
		color = mix(vec3(0.42, 0.37, 0.68) * (0.6 + 0.8 * grey) * (0.7 + 0.5 * mid), bright, strong);
		glow = color * 0.42 * strong;
		ROUGHNESS = 0.7;
	} else if (kind == 26) {
		color *= 0.82 + 0.3 * mid;
		glow = color * 0.55;
		ROUGHNESS = 0.25;
		shine = 0.10;
	} else if (kind == 27) {
		glow = color * (0.35 + 0.35 * max(0.0, dot(eye, -out_way))) + vec3(0.25, 0.10, 0.22) * rim;
		ROUGHNESS = 0.15;
	}
	if (shine > 0.0) glow += mix(sky_low, sky_top, clamp(back.y, 0.0, 1.0)) * shine * smoothstep(-0.1, 0.3, back.y) * (0.2 + 2.4 * rim);
	if (ripples > 0.0) glow += sunlight(sea, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, out_way) * ripples;
	ALBEDO = color;
	EMISSION = glow;
}
"""

static var _shaders := {}
## What every underwater hole shares, so that it is only read once. None of it belongs to
## one game: the picture of water, the paint of each kind, and the models with their paint.
static var _sea: Texture2D
static var _looks := {}
static var _models := {}
## Models that have been read ahead, by file: [the mesh, what each surface is made of].
static var _read := {}
static var _lock := Mutex.new()
static var _decks := {}

var sea: Texture2D
## How strong the sunlight is that comes down through the water. Set it before anything else.
## The paint is shared, so this counts for everything in the hole.
var ripples := 0.0:
	set(value):
		ripples = value
		for each: ShaderMaterial in _looks.values():
			each.set_shader_parameter("ripples", value)

var _course: Course
var _prefix := ""


## `prefix` is what the names of this look's models start with. False if the paint is missing.
func start(course: Course, prefix: String) -> bool:
	_course = course
	_prefix = prefix
	sea = water_picture(course.gadget_folder)
	if sea == null:
		course.problem.emit("The texture sea.png is missing, so this course stays plain")
		return false
	return true


static func water_picture(folder: String) -> Texture2D:
	if _sea == null:
		var path := folder.path_join("../textures/sea.png").simplify_path()
		var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if picture == null:
			return null
		picture.generate_mipmaps()
		_sea = ImageTexture.create_from_image(picture)
	return _sea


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
		_looks[key] = special(SURFACE, {"kind": maxi(0, KINDS.find(kind)), "base": color, "painted": 1.0 if painted else 0.0, "ripples": ripples})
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
	var path := model_path(_course.gadget_folder, prefix, file)
	var key := [path, color]
	if _models.has(key):
		return _models[key]
	var found := read_model(path)
	if found.is_empty():
		_course.problem.emit("The model %s-%s.glb doesn't work" % [prefix, file])
		return null
	var mesh: ArrayMesh = found[0]
	var kinds: Array = found[1]
	if "stripe" in kinds:
		# This one is ours: another colour of stripes needs a mesh of its own.
		_lock.lock()
		_read.erase(path)
		_lock.unlock()
	for i in kinds.size():
		mesh.surface_set_material(i, look(kinds[i], color if kinds[i] == "stripe" else Color.WHITE, true))
	_models[key] = mesh
	return mesh


static func model_path(folder: String, prefix: String, file: String) -> String:
	return folder.path_join("../models/%s-%s.glb" % [prefix, file]).simplify_path()


## A model as it is in its file, or nothing. This can run in the background too.
static func read_model(path: String) -> Array:
	_lock.lock()
	var found: Array = _read.get(path, [])
	_lock.unlock()
	if found:
		return found
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return []
	var scene := document.generate_scene(state)
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var kinds := []
		for i in each.mesh.get_surface_count():
			var was: Material = each.mesh.surface_get_material(i)
			# The models of the glass tube don't say, so they are all coral.
			kinds.append(str(was.resource_name) if was else "coral")
		found = [each.mesh, kinds]
	scene.free()
	_lock.lock()
	# Whoever was first wins, so that there is only one of it.
	if _read.has(path):
		found = _read[path]
	elif found:
		_read[path] = found
	_lock.unlock()
	return found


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


## Places for things that grow out of the walls of a ship_deck.gd road, in little groups,
## between two of its points. Only high up, where hardly any ball gets. Gives a list of
## places for each of the kinds.
func up_the_walls(deck: Node, first: int, last: int, groups: int, kinds: int, dice: RandomNumberGenerator, size := 0.6) -> Array:
	var places := []
	for kind in kinds:
		var none: Array[Transform3D] = []
		places.append(none)
	for i in groups:
		var side := 1 if i % 2 else -1
		var at := dice.randi_range(first, last - 1)
		var high := dice.randf_range(0.0, 0.7)
		for k in dice.randi_range(2, 4):
			var wall: Array = deck._side(clampi(at + k / 2, first, last), side)
			if wall.size() < 10:
				continue
			var foot: Vector3 = wall[-2][0]
			var top: Vector3 = wall[-1][0]
			var least := foot.y + maxf(0.0, 2.1 - deck.CURL)
			if top.y - least < 0.5:
				continue
			var up := clampf((least - foot.y) / (top.y - foot.y), 0.0, 1.0)
			var spot := foot.lerp(top, lerpf(up, 0.95, clampf(high + dice.randf_range(-0.2, 0.2), 0.0, 1.0)))
			var off: Vector3 = wall[-1][1]
			var out := (off + Vector3.UP * dice.randf_range(0.5, 1.0)).normalized()
			var turned := Basis(Quaternion(Vector3.UP, out)) * Basis(Vector3.UP, dice.randf() * TAU)
			places[dice.randi_range(0, kinds - 1)].append(Transform3D(turned.scaled(Vector3.ONE * size * dice.randf_range(0.7, 1.35)), spot - off * 0.06))
	return places


## A mesh for a stretch of a road made by ship_deck.gd, just like the one it is solid with
## but smooth, and with UVs: metres across and metres along. It hides the plain one.
func skin_deck(deck: Node, first: int, last: int) -> ArrayMesh:
	for each in deck.get_children():
		if each is MeshInstance3D:
			each.visible = false
	return deck_skin(deck, first, last)


## The same without a course around it, so that it can be made in the background too.
static func deck_skin(deck: Node, first: int, last: int) -> ArrayMesh:
	var key := hash([deck._road, deck._holes, first, last])
	_lock.lock()
	var done: ArrayMesh = _decks.get(key)
	_lock.unlock()
	if done:
		return done
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(first, last):
		for strip: Array in deck._strips(i):
			var near: Array = deck._across(i, strip[0], strip[1])
			var far: Array = deck._across(i + 1, strip[0], strip[1])
			var from := -float(deck._road[i][3]) if strip[0] == null else float(strip[0])
			var to := float(deck._road[i][4]) if strip[1] == null else float(strip[1])
			var from_next := -float(deck._road[i + 1][3]) if strip[0] == null else float(strip[0])
			var to_next := float(deck._road[i + 1][4]) if strip[1] == null else float(strip[1])
			# In strips, or the light on a wide floor that turns would show its triangles.
			for k in 4:
				var a := lerpf(from, to, k / 4.0)
				var b := lerpf(from, to, (k + 1) / 4.0)
				_both(tool, deck.THICK, [near[0].lerp(near[1], k / 4.0), near[0].lerp(near[1], (k + 1) / 4.0), far[0].lerp(far[1], k / 4.0), far[0].lerp(far[1], (k + 1) / 4.0)],
					[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], [Vector2(a, i), Vector2(b, i), Vector2(lerpf(from_next, to_next, k / 4.0), i + 1), Vector2(lerpf(from_next, to_next, (k + 1) / 4.0), i + 1)], strip[0] != null and k == 0, strip[1] != null and k == 3)
		for side: int in [-1, 1]:
			var here: Array = deck._side(i, side)
			var next: Array = deck._side(i + 1, side)
			var count := mini(here.size(), next.size())
			# The boards of a wall are counted from its foot, and from WALL on, so that they
			# stay in line where the road gets wider.
			var gone := [WALL, WALL]
			for k in count - 1:
				var on := [gone[0] + here[k][0].distance_to(here[k + 1][0]), gone[1] + next[k][0].distance_to(next[k + 1][0])]
				_both(tool, deck.THICK, [here[k][0], here[k + 1][0], next[k][0], next[k + 1][0]], [here[k][1], here[k + 1][1], next[k][1], next[k + 1][1]],
					[Vector2(side * gone[0], i), Vector2(side * on[0], i), Vector2(side * gone[1], i + 1), Vector2(side * on[1], i + 1)], false, k == count - 2)
				gone = on
	done = tool.commit()
	_lock.lock()
	_decks[key] = done
	_lock.unlock()
	return done


## A piece of board: its face, its back and any edges that show. The corners are two
## across and then the same two further along.
static func _both(tool: SurfaceTool, thick: float, at: Array, ups: Array, uvs: Array, before: bool, after: bool) -> void:
	var turned: bool = (at[1] - at[0]).cross(at[2] - at[0]).dot(ups[0]) > 0.0
	var backs := []
	for k in 4:
		backs.append(at[k] - ups[k] * thick)
	var faces := [[at, ups, turned], [backs, ups.map(func(up: Vector3) -> Vector3: return -up), not turned]]
	for k: int in ([0] if before else []) + ([1] if after else []):
		var out: Vector3 = (at[k] - at[1 - k]).normalized()
		var edge := [at[k], backs[k], at[k + 2], backs[k + 2]]
		faces.append([edge, [out, out, out, out], (edge[1] - edge[0]).cross(edge[2] - edge[0]).dot(out) > 0.0])
	for face: Array in faces:
		# Rims are bare wood, also where the floor is grass.
		var rim := 0.0 if face in faces.slice(0, 2) else WALL * 2.0
		for corner: int in ([0, 2, 1, 1, 2, 3] if face[2] else [0, 1, 2, 2, 1, 3]):
			tool.set_uv(uvs[corner] + Vector2(rim * signf(uvs[corner].x), 0))
			tool.set_normal(face[1][corner])
			tool.add_vertex(face[0][corner])


## Gives everything you can see of a piece the same paint.
func paint(what: Node, material: Material) -> void:
	for each: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
		each.material_override = material


## Hides everything you can see of something, but leaves it as solid as it was.
func hide(what: Node) -> void:
	for each: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
		each.visible = false
