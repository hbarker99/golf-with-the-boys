extends Node3D
## Other light and weather for Steep Hill, laid over what lincoln_view.gd and lincoln_street.gd
## make. Neither of them is changed: this takes copies of their materials, and puts everything
## back when it leaves. The piece goes last on a course, and its `look` is one of LOOKS. With
## "off", or without the piece, nothing here does anything at all.

## What each look changes. Anything left out stays as it is.
##   sun_turn, sun, sun_energy   where the sun is, its colour and its strength
##   soft            how blurred the edges of shadows are, and `shine` how much the sun glints
##   ambient         how strong the light in the shadows is, and `bounce` a colour mixed into it by `bounced`
##   sky             what the sky picture is multiplied by, and `haze` the colour it fades to low down
##   fog             how thick the air is, in `fog_color`
##   corners         darker corners, where things meet
##   deep            how deep the joints between stones and bricks are
##   wet             how wet the ground is
##   lamps, rooms    how bright the street lamps and the rooms behind the windows are
##   exposure, contrast, colour, film    the picture as a whole
##   matched         the matching set of surface pictures instead of the old ones: see NEW
const LOOKS := {
	"off": {},
	"soft": {"soft": 1.8, "ambient": 2.3, "bounce": "ffe8cf", "bounced": 0.3, "corners": 2.0, "sun_energy": 1.12, "film": true, "contrast": 1.05, "colour": 1.06},
	"deep": {"deep": 5.0},
	"golden": {"sun_turn": [-25, -60, 0], "sun": "ffbf7d", "sun_energy": 2.0, "soft": 1.6, "ambient": 2.1, "bounce": "ffe0c4", "bounced": 0.15,
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0018, "fog_color": "f0c795", "film": true, "contrast": 1.05, "colour": 1.05},
	"rain": {"sun_energy": 0.0, "sun": "dfe8f2", "soft": 4.0, "shine": 0.0, "ambient": 2.5, "bounce": "c3ccd4", "bounced": 0.5, "sky": [0.74, 0.79, 0.84], "grey_sky": 0.8,
			"haze": "b9c2c9", "fog": 0.004, "fog_color": "a9b3bb", "corners": 2.0, "wet": 1.0, "rooms": 1.25, "film": true, "contrast": 1.1, "colour": 1.05},
	"dusk": {"sun_turn": [-30, 128, 0], "sun": "a9b6e6", "sun_energy": 0.3, "soft": 2.5, "shine": 0.2, "ambient": 2.6, "bounce": "7480a8", "bounced": 0.5, "sky": [0.34, 0.36, 0.50],
			"haze": "d99a7c", "fog": 0.002, "fog_color": "5d6283", "lamps": 1.0, "rooms": 1.5, "film": true, "exposure": 1.1, "colour": 1.05},
	"mix": {"sun_turn": [-25, -60, 0], "sun": "ffbf7d", "sun_energy": 2.0, "soft": 1.6, "ambient": 2.6, "bounce": "ffe0c4", "bounced": 0.2,
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0018, "fog_color": "f0c795", "corners": 2.0, "deep": 5.0, "film": true, "contrast": 1.06, "colour": 1.05},
	"matched": {"sun_turn": [-25, -60, 0], "sun": "ffbf7d", "sun_energy": 2.0, "soft": 1.6, "ambient": 2.6, "bounce": "ffe0c4", "bounced": 0.2,
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0018, "fog_color": "f0c795", "corners": 2.0, "deep": 5.0, "film": true, "contrast": 1.06, "colour": 1.05, "matched": true},
}

## The new pictures by the names the old ones have in the models, and how many times more often each
## repeats. All made for this: bricks and slate by make_street_textures.py, the others painted by Codex.
const NEW := {
	"lin21": ["brick", 1.0], "brick": ["brick", 1.0],
	"lin25": ["stock", 1.0], "lin36": ["stock", 1.0], "stock": ["stock", 1.0],
	"lin32": ["pale", 1.0], "pale": ["pale", 1.0],
	"lin27": ["white", 1.0], "lin31": ["white", 1.0], "white": ["white", 1.0],
	"lin23": ["slate", 1.0], "slate": ["slate", 1.0],
	"lin29": ["pantiles", 1.2], "pantiles": ["pantiles", 1.2],
	"lin24": ["render", 1.37], "render": ["render", 1.37],
}
## How deep the joints are in each of those, next to how deep they were.
const DEPTHS := {"brick": 0.5, "stock": 0.5, "pale": 0.5, "white": 0.22, "render": 0.35, "slate": 0.6, "pantiles": 1.6}

## How high a stone stands is read from its height picture. Without one it is read from its own
## picture: joints are darker than what's round them.
const STANDS := """
uniform float deep = 0.0;
uniform float again = 1.0;
uniform bool carved = false;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
float stands(vec2 uv, float lod) {
	if (carved) {
		return textureLod(relief, uv, max(lod - 1.0, 0.0)).r;
	}
	const vec3 GREY = vec3(0.3, 0.59, 0.11);
	float here = dot(textureLod(picture, uv, lod).rgb, GREY);
	float around = dot(textureLod(picture, uv, lod + 4.0).rgb, GREY);
	return smoothstep(-0.13, 0.02, here - around) * 0.85 + 0.15 * smoothstep(-0.2, 0.2, here - around);
}
void vertex() {
	UV *= again;"""
const DEEPER := """if (bumps > 0.0) {
		vec2 across = dFdx(UV);
		vec2 down = dFdy(UV);
		float lod = log2(max(max(length(across), length(down)) * float(textureSize(picture, 0).x), 0.001));
		float near = 1.0 - smoothstep(1.0, 3.2, lod);
		if (near > 0.0) {
			// Which way u and v go over the surface, for each step along it.
			vec3 to_right = dFdx(VERTEX);
			vec3 to_below = dFdy(VERTEX);
			vec3 r1 = cross(to_below, NORMAL);
			vec3 r2 = cross(NORMAL, to_right);
			float size = dot(to_right, r1);
			size = abs(size) < 0.00000001 ? 0.00000001 : size;
			vec3 along_u = (r1 * across.x + r2 * down.x) / size;
			vec3 along_v = (r1 * across.y + r2 * down.y) / size;
			float depth = bumps * deep * near;
			lod = max(lod, 0.6);
			// Follow the line of sight into the joints until it meets a stone.
			vec2 slide = -vec2(dot(along_u, VIEW), dot(along_v, VIEW)) / max(dot(VIEW, NORMAL), 0.3) * depth / 8.0;
			vec2 on = UV;
			float under = 1.0;
			float height = stands(on, lod);
			for (int i = 0; i < 8 && under > height; i++) {
				on += slide;
				under -= 0.125;
				height = stands(on, lod);
			}
			vec2 e = vec2(1.4 * exp2(lod)) / vec2(textureSize(picture, 0));
			float rise_u = (stands(on + vec2(e.x, 0.0), lod) - stands(on - vec2(e.x, 0.0), lod)) / (2.0 * e.x);
			float rise_v = (stands(on + vec2(0.0, e.y), lod) - stands(on - vec2(0.0, e.y), lod)) / (2.0 * e.y);
			vec3 lean = (along_u * rise_u + along_v * rise_v) * depth;
			NORMAL = normalize(NORMAL - lean / max(1.0, length(lean) / 1.3));
			color = textureGrad(picture, on, across, down).rgb;
			// Light doesn't get down into the joints.
			AO = mix(1.0, 0.45 + 0.55 * height, near);
			AO_LIGHT_AFFECT = 0.5;
		}
	}
	"""
## This renderer uses a picture's colours as they are, `source_color` or not. The paving and the smooth stone
## are turned down by hand, with pow, to sit with the colours that lincoln_street.gd gives in numbers.
## The garden wall wears the same bricks as the houses.
const SAME_BRICKS := """
uniform sampler2D bricks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec2 at = vec2(abs(here.x) + here.z, -here.y) / 3.56;
	vec3 along = cross(vec3(0.0, 1.0, 0.0), facing);
	along *= sign(dot(along, vec3(sign(here.x), 0.0, 1.0)) + 0.0001);
	vec3 brick = texture(bricks, at).rgb;
	brick = mix(vec3(dot(brick, vec3(0.3, 0.59, 0.11))), brick, 0.62) * vec3(0.86, 0.88, 0.80);
	float e = 1.5 / 1024.0;
	float height = texture(relief, at).r;
	vec2 lean = vec2(texture(relief, at + vec2(e, 0.0)).r - texture(relief, at - vec2(e, 0.0)).r, texture(relief, at - vec2(0.0, e)).r - texture(relief, at + vec2(0.0, e)).r) * 1.5;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(along * lean.x + vec3(0.0, lean.y, 0.0), 0.0)).xyz);
	float worn = smoothly(here.xz * 0.9 + here.y) * 0.6 + smoothly(vec2(here.x + here.z, here.y) * 3.1) * 0.4;
	brick *= 0.76 + 0.44 * worn;
	// Damp and moss at the foot of it and under the coping.
	brick = mix(brick, vec3(0.10, 0.12, 0.045), smoothstep(0.60, 0.9, smoothly(at * 4.6 + 7.0)) * 0.35);
	ALBEDO = brick;
	AO = 0.5 + 0.5 * height;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = 0.93;
}
"""
## Paint is never one flat colour: brush marks, chips and shine that comes and goes. The picture lies
## on whichever side of a thing you see. Bare stone in the shop pictures gets the grain of limestone.
const WORN := """
	{
		vec3 out_way = abs(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
		vec3 spot = WORLD / 3.2;
		vec2 on = out_way.y > 0.7 ? spot.xz : out_way.x > out_way.z ? vec2(spot.z, -spot.y) : vec2(spot.x, -spot.y);
		float stone = smoothstep(0.10, 0.22, ALBEDO.r - ALBEDO.b) * smoothstep(0.30, 0.42, ALBEDO.r) * smoothstep(0.62, 0.72, ALBEDO.g / max(ALBEDO.r, 0.01)) * STONY;
		float coat = texture(paintwork, on).r / COAT;
		vec3 grain = pow(texture(limestone, on).rgb, vec3(2.2)) / GRAIN;
		ALBEDO *= mix(vec3(mix(1.0, coat, 0.85)), mix(vec3(1.0), grain, 0.9), stone);
		ALBEDO += (1.0 - stone) * vec3(0.012, 0.011, 0.010) * smoothstep(0.75, 1.15, coat);
		ROUGHNESS = clamp(mix(mix(0.85, 0.42, smoothstep(0.7, 1.05, coat)), 0.92, stone), 0.0, 1.0);
	}
"""
const PAINTED := """
shader_type spatial;
uniform sampler2D paintwork : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D limestone : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	SPECULAR = 0.4;
WORN
}
"""
const SLABS := """slab *= 0.9 + 0.2 * softly(p * 11.0, blur * 11.0);
			vec2 on_slab = p / 3.4;
			slab = pow(texture(paving, on_slab).rgb, vec3(2.2));
			float edge_ = 1.5 / 1024.0;
			lean_flag = clamp(-vec2(texture(paving_relief, on_slab + vec2(0.0, edge_)).r - texture(paving_relief, on_slab - vec2(0.0, edge_)).r,
					texture(paving_relief, on_slab + vec2(edge_, 0.0)).r - texture(paving_relief, on_slab - vec2(edge_, 0.0)).r) * 3.5, vec2(-1.2), vec2(1.2));
			flag.x = 0.02 * smoothstep(0.1, 0.5, texture(paving_relief, on_slab).r);
"""
const BRICKS := """ROUGHNESS = 0.93;
	vec2 from_middle = sign(fract(p) - 0.5);
	vec2 lean = from_middle * vec2(1.0 - smoothstep(0.0, 0.017, edge.x), 1.0 - smoothstep(0.0, 0.017, edge.y));
	lean += (vec2(some(p + 11.0), some(p + 23.0)) - 0.5) * 0.35 + (vec2(smoothly(at * 40.0), smoothly(at * 40.0 + 9.0)) - 0.5) * 0.3;
	vec3 along = cross(vec3(0.0, 1.0, 0.0), facing);
	along *= sign(dot(along, vec3(sign(here.x), 0.0, 1.0)) + 0.0001);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(along * lean.x + vec3(0.0, lean.y, 0.0), 0.0)).xyz * 0.9 * clear);
	ALBEDO *= 1.0 - 0.2 * gap;
"""
const WETTER := """SPECULAR = 0.35;
	// Rain darkens stone, runs together in the joints and stands in the worn places.
	float pool = smoothstep(0.53, 0.68, smoothly(p * vec2(0.9, 0.5) + 3.0) * 0.7 + smoothly(p * 2.3) * 0.3) * hard;
	float brim = mix(smoothstep(0.42, 0.24, height) * close, 1.0, pool);
	vec3 flat_ = normalize((VIEW_MATRIX * vec4(normalize(cross(dFdy(world), dFdx(world))), 0.0)).xyz);
	flat_ *= sign(dot(flat_, VIEW));
	NORMAL = normalize(mix(NORMAL, flat_, wet * mix(0.25, 0.94, brim) * hard));
	ALBEDO *= mix(1.0, mix(0.62, 0.36, brim), wet * mix(0.5, 1.0, hard));
	ROUGHNESS = mix(ROUGHNESS, mix(0.34, 0.06, brim), wet * hard);
	SPECULAR = mix(SPECULAR, 0.6, wet * hard);
	// The sky between the roofs, seen in the water. It shows most when you look along the ground.
	vec3 to_eye = normalize(CAMERA_POSITION_WORLD - world * scale);
	vec3 up_from = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 back = reflect(-to_eye, up_from);
	float open = smoothstep(0.05, 0.6, back.y + 0.35 * abs(back.z) - 0.45 * abs(back.x));
	float glancing = 0.04 + 0.96 * pow(1.0 - clamp(dot(to_eye, up_from), 0.0, 1.0), 3.0);
	EMISSION = wet * hard * glancing * mix(0.35, 1.0, brim) * mix(vec3(0.10, 0.09, 0.08), vec3(0.66, 0.71, 0.76), open);
"""
const AIR := ["ambient_light_energy", "ambient_light_color", "ambient_light_sky_contribution", "sky", "fog_enabled", "fog_light_color",
		"fog_density", "fog_sky_affect", "fog_sun_scatter", "ssao_enabled", "ssao_radius", "ssao_intensity", "ssao_power", "ssao_light_affect",
		"tonemap_mode", "tonemap_exposure", "tonemap_white", "adjustment_contrast", "adjustment_saturation"]
const SUN := ["rotation_degrees", "light_color", "light_energy", "light_specular", "shadow_blur"]
const VIEW := ["sun_way", "sun_color", "shade", "haze"]
## How high the light hangs in a lamp, in real metres.
const LAMP := 3.45

var _course: Course
var _look := "off"
var _shapes := ""
var _air: Environment
var _sun: DirectionalLight3D
var _before := {}
var _sun_before := {}
## What wore something else: [the thing, which surface or -1 for all of it, what it wore].
var _dressed: Array[Array] = []
var _copies := {}
## Kept between holes, like the street's own.
static var _pictures := {}
var _added: Array[Node] = []
var _view: Node


func setup(piece: Piece) -> void:
	_course = piece.course
	_look = str(piece.data.get("look", "off"))
	_shapes = str(piece.data.get("shapes", ""))


func _ready() -> void:
	# After the game's own light, and after lincoln_view.gd has put its sky over that.
	if _look != "off" and _course.process_mode != PROCESS_MODE_DISABLED:
		wear.call_deferred(_look)


func lit() -> void:
	if _look != "off":
		wear.call_deferred(_look)


func _exit_tree() -> void:
	take_off()


func wear(called: String) -> void:
	take_off()
	var look: Dictionary = LOOKS.get(called, {})
	var game := _course.get_parent() as Sandbox if _course else null
	if look.is_empty() or game == null or not is_inside_tree():
		return
	_air = game._air
	_sun = game._sun
	for key: String in AIR:
		_before[key] = _air.get(key)
	for key: String in SUN:
		_sun_before[key] = _sun.get(key)
	_shine(look)
	_breathe(look)
	_dress(look)
	if look.has("lamps"):
		_light_lamps(look.lamps)


func take_off() -> void:
	for each in _dressed:
		if is_instance_valid(each[0]):
			if each[1] < 0:
				each[0].material_override = each[2]
			else:
				each[0].set_surface_override_material(each[1], each[2])
	_dressed.clear()
	for each in _added:
		if is_instance_valid(each):
			each.queue_free()
	_added.clear()
	for key: String in _before:
		_air.set(key, _before[key])
	_before.clear()
	if is_instance_valid(_sun):
		for key: String in _sun_before:
			_sun.set(key, _sun_before[key])
	_sun_before.clear()
	if is_instance_valid(_view):
		for look: ShaderMaterial in _view._looks.values():
			for key: String in VIEW:
				look.set_shader_parameter(key, null)
	_view = null


func _shine(look: Dictionary) -> void:
	if look.has("sun_turn"):
		_sun.rotation_degrees = Piece.to_vector(look.sun_turn, _sun.rotation_degrees)
	_sun.light_color = Color(look.get("sun", _sun.light_color))
	_sun.light_energy = look.get("sun_energy", _sun.light_energy)
	_sun.light_specular = look.get("shine", _sun.light_specular)
	_sun.shadow_blur = look.get("soft", _sun.shadow_blur)


func _breathe(look: Dictionary) -> void:
	_air.ambient_light_energy = look.get("ambient", _air.ambient_light_energy)
	if look.has("bounce"):
		_air.ambient_light_color = Color(look.bounce)
		_air.ambient_light_sky_contribution = 1.0 - float(look.bounced)
	if look.has("fog"):
		_air.fog_enabled = true
		_air.fog_light_color = Color(look.fog_color)
		_air.fog_density = look.fog
		_air.fog_sky_affect = 0.0
		_air.fog_sun_scatter = 0.25
	if look.has("corners"):
		_air.ssao_enabled = true
		_air.ssao_radius = 1.6
		_air.ssao_intensity = look.corners
		_air.ssao_light_affect = 0.15
	if look.get("film", false):
		_air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		_air.tonemap_white = 3.0
	_air.tonemap_exposure = look.get("exposure", _air.tonemap_exposure)
	_air.adjustment_contrast = look.get("contrast", _air.adjustment_contrast)
	_air.adjustment_saturation = look.get("colour", _air.adjustment_saturation)
	if not look.has("sky"):
		return
	var way := _sun.global_basis.z
	var tint := Vector3(look.sky[0], look.sky[1], look.sky[2])
	for each in _course.find_children("*", "Node3D", true, false):
		if "KEPT" in each and "SKY" in each:
			_view = each
	if _view == null:
		return
	var paint := (_air.sky.sky_material as ShaderMaterial).duplicate() as ShaderMaterial
	paint.shader = Shader.new()
	paint.shader.code = str(_view.SKY).replace("void sky() {", "uniform vec3 tint = vec3(1.0);\nuniform float grey = 0.0;\nvoid sky() {") \
			.replace("COLOR = mix(vec3(0.42, 0.40, 0.37), vec3(0.24, 0.20, 0.155), smoothstep(0.0, -0.5, way.y));", "COLOR = tint * mix(vec3(0.42, 0.40, 0.37), vec3(0.24, 0.20, 0.155), smoothstep(0.0, -0.5, way.y));") \
			.replace("color = mix(color, haze,", "color = mix(color, vec3(0.5 + 0.4 * dot(color, vec3(0.3, 0.59, 0.11))), grey) * tint;\n\t\tcolor = mix(color, haze,")
	paint.set_shader_parameter("tint", tint)
	paint.set_shader_parameter("grey", look.get("grey_sky", 0.0))
	paint.set_shader_parameter("sun_way", way if look.get("grey_sky", 0.0) < 0.5 and not look.has("lamps") else Vector3.DOWN)
	paint.set_shader_parameter("haze", Color(look.haze))
	var sky := _air.sky.duplicate() as Sky
	sky.sky_material = paint
	_air.sky = sky
	var sun := _sun.light_color.srgb_to_linear() * _sun.light_energy
	for each: ShaderMaterial in _view._looks.values():
		each.set_shader_parameter("sun_way", way)
		each.set_shader_parameter("sun_color", Vector3(sun.r, sun.g, sun.b) * 0.9)
		each.set_shader_parameter("shade", Vector3(0.56, 0.64, 0.78) * tint)
		each.set_shader_parameter("haze", Color(look.haze))


## Copies of the street's materials, with only those parts of their code changed that a look needs.
func _dress(look: Dictionary) -> void:
	if not (look.has("deep") or look.has("wet") or look.has("rooms") or look.has("sky") or look.has("matched")):
		return
	for shape: GeometryInstance3D in _course.find_children("*", "MeshInstance3D", true, false):
		if shape.material_override:
			var other := _copy(shape.material_override, look)
			if other:
				_dressed.append([shape, -1, shape.material_override])
				shape.material_override = other
			continue
		if shape.mesh == null:
			continue
		for i in shape.mesh.get_surface_count():
			var other := _copy(shape.get_active_material(i), look)
			if other:
				_dressed.append([shape, i, shape.get_surface_override_material(i)])
				shape.set_surface_override_material(i, other)
	if look.has("matched"):
		_paint_things()


## The lamps, benches, posts and bins.
func _paint_things() -> void:
	var coat := _painted(PAINTED)
	for shape: MultiMeshInstance3D in _course.find_children("*", "MultiMeshInstance3D", true, false):
		if shape.material_override or shape.multimesh == null or shape.multimesh.mesh == null or not shape.get_parent().has_method("_furnish"):
			continue
		var plain := shape.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		if plain and plain.vertex_color_use_as_albedo and shape.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_dressed.append([shape, -1, null])
			shape.material_override = coat


func _painted(code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _code(_wearing(code, "0.0"))
	made.set_shader_parameter("paintwork", _picture("paintwork"))
	made.set_shader_parameter("limestone", _picture("limestone-dressed"))
	return made


static func _wearing(code: String, stony: String) -> String:
	return code.replace("WORN", WORN.replace("STONY", stony).replace("WORLD", "world").replace("COAT", "0.78").replace("GRAIN", "vec3(0.62, 0.53, 0.38)"))


func _code(code: String) -> Shader:
	if not _copies.has(code):
		_copies[code] = Shader.new()
		_copies[code].code = code
	return _copies[code]


## One of the new pictures, or nothing if it isn't there.
func _picture(called: String) -> Texture2D:
	if not _pictures.has(called):
		var path := _course.gadget_folder.path_join("../textures/lincoln-new-%s.webp" % called).simplify_path()
		var made := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if made:
			made.generate_mipmaps()
		_pictures[called] = ImageTexture.create_from_image(made) if made else null
	return _pictures[called]


func _copy(from: Material, look: Dictionary) -> ShaderMaterial:
	var plain := from as ShaderMaterial
	if plain == null or plain.shader == null:
		return null
	var key := [plain, look]
	if _copies.has(key):
		return _copies[key]
	var code := plain.shader.code
	var was := code
	if look.has("deep"):
		var start := code.find("if (bumps > 0.0) {")
		var end := code.find("color *= COLOR.rgb;", start)
		if start > 0 and end > 0 and "uniform sampler2D picture" in code and float(plain.get_shader_parameter("bumps")) > 0.0:
			code = (code.substr(0, start) + DEEPER + code.substr(end)).replace("void vertex() {", STANDS)
		if "vec3 brick = " in code and not look.has("matched"):
			code = code.replace("ROUGHNESS = 0.93;", BRICKS)
	if look.has("wet") and "float cushion(" in code:
		code = code.replace("void fragment() {", "uniform float wet = 0.0;\nvoid fragment() {").replace("SPECULAR = 0.35;", WETTER)
	if "vec4 mirrored(" in code and look.has("sky"):
		code = code.replace("vec4 mirrored(", "uniform vec3 above = vec3(1.0);\nvec4 mirrored(").replace("return vec4(mix(across_the_road, sky,", "return vec4(above * mix(across_the_road, sky,")
	if "color * color * 0.45" in code and look.has("rooms"):
		code = code.replace("void fragment() {", "uniform float rooms = 1.0;\nvoid fragment() {").replace("mix(color * color * 0.45 + color * 0.72,", "mix((color * color * 0.45 + color * 0.72) * rooms * vec3(1.0, 0.82, 0.58),")
	var news: Array = []
	if look.has("matched"):
		var old: Texture2D = plain.get_shader_parameter("picture")
		news = NEW.get(old.resource_name if old else "", [])
		if news and _picture(news[0]) == null:
			news = []
		if "vec3 brick = " in code and _picture("brick"):
			code = code.substr(0, code.find("void fragment() {")) + SAME_BRICKS
			news = ["brick", 1.0]
		elif "vec3 slab = " in code and _picture("paving"):
			code = code.replace("slab *= 0.9 + 0.2 * softly(p * 11.0, blur * 11.0);", SLABS) \
					.replace("vec3(0.43, 0.41, 0.36) * (0.9 + 0.2 * softly(p * 9.0, blur * 9.0))", "vec3(0.43, 0.41, 0.36) * pow(texture(limestone, p / 1.7).g / 0.755, 3.0)") \
					.replace("void fragment() {", "uniform sampler2D limestone : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D paving : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D paving_relief : filter_linear_mipmap_anisotropic, repeat_enable;\nvoid fragment() {")
		elif "uniform int glass" in code and int(plain.get_shader_parameter("glass")) == 0 and float(plain.get_shader_parameter("bumps")) == 0.0 and _picture("paintwork"):
			var end := code.rfind("}")
			code = _wearing(code.substr(0, end) + "WORN\n}\n", "1.0").replace("void fragment() {", "uniform sampler2D paintwork : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D limestone : filter_linear_mipmap_anisotropic, repeat_enable;\nvoid fragment() {")
	var made: ShaderMaterial = null
	if code != was or news:
		made = plain.duplicate() as ShaderMaterial
		made.shader = _code(code)
		made.set_shader_parameter("deep", look.get("deep", 0.0))
		if news:
			made.set_shader_parameter("picture", _picture(news[0]))
			made.set_shader_parameter("bricks", _picture("brick"))
			made.set_shader_parameter("relief", _picture(news[0] + "-height"))
			made.set_shader_parameter("carved", true)
			made.set_shader_parameter("again", news[1])
			made.set_shader_parameter("deep", float(look.get("deep", 0.0)) * float(DEPTHS.get(news[0], 1.0)))
		if look.has("matched"):
			made.set_shader_parameter("paintwork", _picture("paintwork"))
			made.set_shader_parameter("limestone", _picture("limestone-dressed"))
			made.set_shader_parameter("paving", _picture("paving"))
			made.set_shader_parameter("paving_relief", _picture("paving-height"))
		made.set_shader_parameter("wet", look.get("wet", 0.0))
		made.set_shader_parameter("rooms", look.get("rooms", 1.0))
		if look.has("sky"):
			made.set_shader_parameter("above", Vector3(look.sky[0], look.sky[1], look.sky[2]))
	_copies[key] = made
	return made


func _light_lamps(bright: float) -> void:
	var bulb := SphereMesh.new()
	bulb.radius = 0.36
	bulb.height = 1.1
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.9, 1.45, 0.85)
	bulb.material = glow
	for thing: Dictionary in _course.ground(_shapes).get("things", []):
		if thing.kind != "lamp":
			continue
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(thing.at[0], thing.at[1] + LAMP, thing.at[2]) * 1.6
		lamp.light_color = Color("ffb866")
		lamp.light_energy = 16.0 * bright
		lamp.omni_range = 24.0
		lamp.omni_attenuation = 1.1
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		add_child(lamp)
		_added.append(lamp)
		var shown := MeshInstance3D.new()
		shown.mesh = bulb
		shown.position = lamp.position
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shown)
		_added.append(shown)
