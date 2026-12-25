extends Node3D
## Makes a whole course look like an old console game: chunky textures, edges that
## wobble a little, few colours and big pixels. It only changes how things look.
##
## Every mesh gets a texture that suits what it is. A mesh made for show can ask for
## one with set_meta("ps1", "wood"), using a name from KINDS, or "keep" to be left alone.
## Settings: `lines` is how many rows of pixels the picture has, `fog` how thick the
## haze is and `fog_color` its colour, `stars` how many stars there are in the sky.

const KINDS := ["plain", "ground", "stone", "roof", "wood", "bone", "rock", "scales", "metal",
	"mushroom", "wool", "flow", "tuft", "glow", "cloth", "painted", "mown", "basalt", "streaks",
	"gem", "powder"]
## Things that move carry their texture with them.
const MOVING := ["axe", "drawbridge", "crate", "barrel", "crystal", "sheep", "falling", "dragon",
	"whirlwind", "mushroom", "lever", "script", "rib"]

const SURFACE := """
shader_type spatial;
render_mode cull_disabled, specular_disabled, diffuse_lambert;
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
uniform bool local = false;
uniform float tube = 0.0;
uniform float texels = 9.0;
uniform vec2 grid = vec2(320.0, 180.0);
varying vec3 place;
varying vec3 way;
varying vec3 world;
varying float own;

float hash1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 hash2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

// How much of a pattern to draw, from 1 when it is close to 0 when its bits are
// smaller than a pixel. Without this, anything far away flickers as you move.
float clear_at(float size, float pixel) { return 1.0 - smoothstep(0.35 * size, size, pixel); }

void vertex() {
	if (kind == 12) {
		// Tufts are too thin to draw far away, so they shrink into the ground.
		VERTEX *= 1.0 - smoothstep(35.0, 60.0, distance(CAMERA_POSITION_WORLD, MODEL_MATRIX[3].xyz));
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	place = local ? VERTEX : world;
	way = local ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (kind == 17) {
		// Columns are drawn many at a time. Each has its own shade in the red of its
		// colours, and is cracked in different places. Its UV is in metres, round it and
		// up it, and there is green on its top.
		own = COLOR.r;
		place = vec3(UV, 0.0);
		way = vec3(0.0, COLOR.g, 1.0);
	}
	if (kind == 14) {
		VERTEX.z += sin(TIME * 5.0 + VERTEX.x * 2.5 + world.x) * 0.22 * clamp(abs(VERTEX.x), 0.0, 2.0);
	}
	// Corners land on whole pixels, so they jitter as you move.
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (clip.w > 0.0) {
		clip.xy = floor(clip.xy / clip.w * grid + 0.5) / grid * clip.w;
	}
	POSITION = clip;
}

// Distance to the edge of a cobble, and a number for which cobble it is.
vec2 cobble(vec2 p) {
	vec2 cell = floor(p);
	float near = 9.0;
	float next = 9.0;
	vec2 mine = vec2(0.0);
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = cell + vec2(float(x), float(y));
			float d = distance(p, c + 0.2 + 0.6 * hash2(c));
			if (d < near) { next = near; near = d; mine = c; } else if (d < next) { next = d; }
		}
	}
	return vec2(next - near, hash1(mine + 3.0));
}

vec3 paving(vec2 p, vec3 color, float pixel) {
	vec2 c = cobble(p / 1.7);
	float speck = mix(0.5, hash1(floor(p * texels)), clear_at(0.11, pixel));
	vec3 made = color * (0.82 + 0.28 * c.y) * (0.92 + 0.12 * speck);
	return made * mix(0.85, c.x < 0.07 ? 0.3 : (c.x < 0.15 ? 0.78 : 1.0), clear_at(0.45, pixel));
}

vec3 bricks(vec2 p, vec3 color, float speck, float pixel) {
	vec2 size = vec2(2.0, 1.0);
	vec2 q = p / size;
	q.x += 0.5 * mod(floor(q.y), 2.0) + 0.15 * hash1(vec2(floor(q.y), 1.0));
	vec2 f = fract(q) * size;
	float tint = hash1(floor(q));
	vec3 made = color * (0.78 + 0.36 * tint) * (0.9 + 0.16 * speck);
	made = mix(made, made * vec3(1.12, 0.94, 0.98), step(0.7, tint));
	vec3 plain = made * 0.88;
	if (f.x < 0.12 || f.y < 0.12) { made = color * 0.36; }
	else if (f.y > 0.86) { made *= 1.2; }
	else if (f.y < 0.24 || f.x > 1.88) { made *= 0.76; }
	return mix(plain, made, clear_at(0.4, pixel));
}

vec3 rough(vec2 p, vec3 color, float speck) {
	float big = hash1(floor(p * 0.55 + 0.25 * floor(p.yx)));
	float mid = hash1(floor(p * 2.2));
	return color * (0.74 + 0.2 * big + 0.2 * mid + 0.2 * speck);
}

// A skull, 11 pixels wide and 10 high, one number for each row from the top.
const int SKULL[10] = int[](252, 1022, 1022, 1639, 1639, 2015, 1022, 252, 170, 170);

// A red barrel with iron hoops, and a skull on a pale band in case that wasn't clear.
// `a` is metres round it and `y` metres up from its middle.
vec3 powder(float a, float y, vec3 color, float pixel) {
	const float DOT = 0.036;
	vec2 dot_ = floor(vec2(a, y) / DOT);
	float stave = floor(a / 0.26);
	float grain = hash1(vec2(floor(a / DOT / 1.5), floor(y / 0.16) + stave * 3.0));
	vec3 made = color * (0.72 + 0.3 * hash1(vec2(stave, 5.0))) * (0.82 + 0.26 * grain);
	made *= mix(0.9, fract(a / 0.26) < 0.14 ? 0.4 : 1.0, clear_at(0.12, pixel));
	float high = abs(y);
	if (high < 0.225) {
		made = vec3(0.88, 0.72, 0.42) * (0.84 + 0.2 * grain);
		if (high > 0.19) { made *= 0.45; }
		ivec2 spot = ivec2(int(mod(dot_.x, 29.0)) - 9, 4 - int(dot_.y));
		if (spot.x >= 0 && spot.x < 11 && spot.y >= 0 && spot.y < 10 && ((SKULL[spot.y] >> spot.x) & 1) == 1) {
			made = vec3(0.09, 0.05, 0.08);
		}
	} else if (high > 0.31 && high < 0.41 || high > 0.53) {
		made = vec3(0.2, 0.18, 0.24) * (0.8 + 0.4 * grain);
		if (high < 0.335 || high > 0.575) { made *= 1.7; }
		if (mod(dot_.x, 11.0) < 1.0 && high < 0.41) { made = vec3(0.55, 0.5, 0.56); }
	}
	return made;
}

vec3 turf(vec2 p, vec3 color, float pixel) {
	float blade = hash1(floor(p * vec2(texels * 0.55, texels * 0.2)));
	float fine = clear_at(0.25, pixel);
	float patch = hash1(floor(p * 0.35)) * 0.5 + mix(0.5, hash1(floor(p * 1.1)), clear_at(0.9, pixel)) * 0.5;
	vec3 made = color * (0.72 + 0.36 * mix(0.5, blade, fine) + 0.22 * patch);
	return mix(made, made * vec3(1.35, 1.12, 0.6), mix(0.14, step(0.86, blade), fine) * 0.7);
}

void fragment() {
	vec3 n = abs(way);
	// How many metres of this surface one pixel covers.
	float pixel = length(fwidth(place));
	vec3 at = floor(place * texels + 0.001) / texels;
	bool top = n.y > 0.6;
	vec2 p = top ? at.xz : (n.x > n.z ? at.zy : at.xy);
	if (tube > 0.0 && !top) {
		p = vec2(floor(atan(place.x, place.z) * tube * texels) / texels, at.y);
	}
	if (kind == 17) { p = at.xy; }
	float speck = mix(0.5, hash1(floor(p * texels + 0.5)), clear_at(1.0 / texels, pixel));
	vec3 color = base.rgb;
	vec3 made = color * (0.88 + 0.2 * speck);
	vec3 shine = vec3(0.0);
	if (kind == 1) {
		vec3 paint = COLOR.rgb;
		if (paint.g > paint.r * 1.4) { made = turf(p, paint * 1.15, pixel); }
		else if (paint.g < paint.r * 0.62) { made = rough(p, paint * 1.25, speck); }
		else { made = paving(p, paint * 0.92, pixel); }
	} else if (kind == 2) {
		made = top ? paving(p, color, pixel) : bricks(p, color, speck, pixel);
	} else if (kind == 3) {
		vec2 q = p / vec2(1.3, 1.1);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		float curve = 0.6 * abs(f.x - 0.5);
		made = color * (0.75 + 0.45 * hash1(floor(q))) * (f.y < 0.1 + curve ? 0.5 : 0.8 + 0.4 * f.y);
	} else if (kind == 4) {
		float board = floor(p.y / 0.8);
		float grain = hash1(vec2(floor(p.x * 1.6), floor(p.y * texels)));
		made = color * (0.74 + 0.3 * hash1(vec2(board, 5.0))) * (0.82 + 0.3 * grain);
		if (fract(p.y / 0.8) < 0.13) { made *= 0.42; }
		if (fract(p.x / 4.0 + 0.37 * board) < 0.03) { made *= 0.45; }
	} else if (kind == 5) {
		float band = hash1(vec2(floor(p.y * 1.3), floor(p.x * 0.4)));
		made = color * vec3(0.95, 0.8, 0.64) * (0.78 + 0.16 * band + 0.16 * speck);
		if (hash1(floor(p * 1.7)) > 0.95) { made *= 0.72; }
	} else if (kind == 6) {
		made = rough(p, color, speck);
	} else if (kind == 7) {
		// Scales, tinted by the colours painted on the model.
		vec2 q = p / vec2(0.62, 0.5);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 f = fract(q);
		float d = length(vec2((f.x - 0.5) * 1.1, 1.0 - f.y));
		made = color * COLOR.rgb * (0.75 + 0.35 * hash1(floor(q))) * (d > 0.8 ? 0.5 : 1.25 - 0.45 * d);
	} else if (kind == 8) {
		made = color * (0.82 + 0.16 * hash1(vec2(floor(p.x * 2.0 + p.y), 1.0)) + 0.08 * speck);
	} else if (kind == 9) {
		// A cap on top, and pale gills under it.
		float up = way.y;
		made = color * (0.84 + 0.22 * speck) * (0.8 + 0.3 * up);
		if (up < -0.12) {
			made = vec3(0.86, 0.7, 0.56) * (fract(atan(place.x, place.z) * 4.0) < 0.3 ? 0.6 : 0.95);
		} else if (up < -0.02) { made *= 0.55; }
		shine = made * 0.16;
	} else if (kind == 10) {
		made = color * (0.8 + 0.28 * hash1(floor(p * 5.0)));
	} else if (kind == 11) {
		// Lava running down a slope.
		vec2 q = vec2(p.x, floor((place.y + TIME * 5.0) * 0.8) / 0.8) / 5.0;
		vec2 c = cobble(q);
		made = vec3(0.0);
		shine = c.x < 0.1 ? vec3(1.0, 0.85, 0.35) : (c.x < 0.28 ? vec3(1.0, 0.45, 0.07) : vec3(0.72, 0.13, 0.03));
	} else if (kind == 12) {
		made = color * (0.7 + 0.5 * hash1(floor(world.xz * 0.9)));
	} else if (kind == 13) {
		made = vec3(0.0);
		shine = color * (0.9 + 0.18 * sin(TIME * 6.0 + world.x + world.z));
	} else if (kind == 15) {
		// Bone, or whatever else, tinted by the colours painted on the model.
		made = color * COLOR.rgb * (0.86 + 0.2 * speck);
	} else if (kind == 16) {
		made = color * (0.5 + 0.12 * mix(0.5, hash1(floor(p * 4.0)), clear_at(0.25, pixel)))
			* mix(0.9, mod(floor((at.x + at.z) / 3.0), 2.0) < 0.5 ? 0.8 : 1.0, clear_at(2.0, pixel));
	} else if (kind == 17) {
		// Columns of volcanic rock, cracked across every couple of metres.
		made = rough(p, color, speck) * (0.65 + 0.55 * own);
		if (!top) { made *= mix(1.0, fract(p.y / 2.6 + own * 7.0) < 0.05 ? 0.4 : 1.0, clear_at(0.3, pixel)); }
		else { made *= 1.2; }
	} else if (kind == 18) {
		// Lava falling fast: long streaks, each going at its own speed.
		float lane = floor((top ? place.z : p.x) * 3.0);
		float fall = world.y / 5.0 + TIME * (1.6 + 0.9 * hash1(vec2(lane, 2.0))) + hash1(vec2(lane, 1.0)) * 9.0;
		float heat_ = mix(hash1(vec2(lane, floor(fall))), hash1(vec2(floor(lane / 3.0), floor(fall * 0.5))), 0.4);
		made = vec3(0.0);
		shine = heat_ > 0.72 ? vec3(1.0, 0.85, 0.42) : (heat_ > 0.42 ? vec3(1.0, 0.42, 0.08) : vec3(0.8, 0.15, 0.03));
	} else if (kind == 19) {
		// Cut crystal. Each face has its own shade, with bright edges and a glint that
		// slides over it. Its UV is how far across the face, and metres up it.
		float face = floor((0.5 + 0.5 * dot(way, normalize(vec3(0.6, 0.55, 0.35)))) * 5.0 + 0.5) / 5.0;
		float up = floor(UV.y * 9.0) / 9.0;
		made = color * (0.28 + 0.62 * face) * (0.7 + 0.22 * up) * (0.9 + 0.16 * speck);
		made = mix(made, made * vec3(0.6, 0.5, 1.15), clamp(0.6 - up * 0.6, 0.0, 1.0));
		float edge = 0.5 - abs(UV.x - 0.5);
		if (edge < 0.09) { made = mix(made, mix(color, vec3(1.0), 0.55), 0.75 * clear_at(0.12, pixel)); }
		float glint = fract(UV.x * 0.35 + up * 0.5 - TIME * 0.18 + face * 3.0);
		if (glint < 0.06 && edge > 0.09) { made = mix(made, vec3(1.0), 0.45); }
		shine = made * 0.55;
	} else if (kind == 20) {
		if (top) {
			float out_ = length(at.xz);
			made = color * 0.62 * (0.8 + 0.3 * hash1(vec2(floor(at.x / 0.2), 3.0))) * (0.85 + 0.2 * speck);
			if (fract(at.x / 0.2) < 0.2) { made *= 0.5; }
			if (out_ > 0.4) { made = vec3(0.24, 0.22, 0.28); }
			else if (out_ < 0.13) { made = vec3(0.09, 0.05, 0.08); }
		} else { made = powder((atan(place.x, place.z) + 3.14159) * 0.5, place.y, color, pixel); }
	}
	// Whatever is close to the lava sea catches its light.
	float heat = clamp((3.5 - world.y) / 9.0, 0.0, 1.0);
	shine += made * vec3(3.2, 1.0, 0.25) * heat;
	ALBEDO = made;
	EMISSION = shine;
	ROUGHNESS = 1.0;
}
"""

const SCREEN := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform float lines = 360.0;
const float LEVELS = 31.0;
float bayer(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int v = ((x ^ y) & 1) * 8 + (y & 1) * 4 + (((x >> 1) ^ (y >> 1)) & 1) * 2 + ((y >> 1) & 1);
	return (float(v) + 0.5) / 16.0;
}
void fragment() {
	vec2 full = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 count = vec2(floor(lines * full.x / full.y), lines);
	vec2 cell = floor(SCREEN_UV * count);
	vec3 seen = textureLod(screen, (cell + 0.5) / count, 0.0).rgb;
	COLOR = vec4(floor(seen * LEVELS + bayer(ivec2(cell))) / LEVELS, 1.0);
}
"""

const SKY := """
shader_type sky;
uniform vec4 top : source_color;
uniform vec4 horizon : source_color;
uniform float stars = 1.0;
float hash1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	float up = EYEDIR.y;
	float t = pow(clamp(up, 0.0, 1.0), 0.55);
	vec3 middle = mix(horizon.rgb, top.rgb, 0.55) + vec3(0.12, 0.0, 0.1);
	vec3 made = t < 0.5 ? mix(horizon.rgb, middle, t * 2.0) : mix(middle, top.rgb, t * 2.0 - 1.0);
	vec2 p = vec2(atan(EYEDIR.x, EYEDIR.z) * 60.0, up * 75.0);
	float s = hash1(floor(p));
	vec2 f = abs(fract(p) - 0.5);
	if (up > 0.12 && s > 1.0 - 0.02 * stars && max(f.x, f.y) < 0.16) {
		made += vec3(0.8, 0.75, 0.7) * (0.55 + 0.45 * sin(TIME * 2.0 + s * 900.0));
	}
	COLOR = made;
}
"""

static var _surface: Shader
static var _shapes := {}

var _course: Course
var _settings := {}
var _looks := {}
var _air: Environment
var _before := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	_picture()
	get_tree().node_added.connect(_on_added)
	# The rest of the course is still being built.
	_paint_all.call_deferred()


func _exit_tree() -> void:
	get_viewport().scaling_3d_scale = 1.0
	if _air:
		for key: String in _before:
			_air.set(key, _before[key])


func _lines() -> float:
	return float(_settings.get("lines", 360))


func _picture() -> void:
	var layer := CanvasLayer.new()
	# Under the scores and menus, so those stay sharp.
	layer.layer = -1
	add_child(layer)
	var cover := ColorRect.new()
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = SCREEN
	look.set_shader_parameter("lines", _lines())
	cover.material = look
	layer.add_child(cover)
	get_viewport().size_changed.connect(_fit)
	_fit()


## There is no point drawing pixels that get thrown away.
func _fit() -> void:
	var tall := float(get_window().size.y)
	get_viewport().scaling_3d_scale = clampf(_lines() / maxf(tall, 1.0) * 1.5, 0.3, 1.0)


func _weather() -> void:
	_air = get_world_3d().environment
	if _air == null:
		return
	for key in ["fog_enabled", "fog_light_color", "fog_density", "fog_sky_affect", "fog_light_energy", "sky"]:
		_before[key] = _air.get(key)
	_air.fog_enabled = true
	_air.fog_light_color = Color(str(_settings.get("fog_color", "a8508c")))
	_air.fog_light_energy = 1.0
	_air.fog_density = float(_settings.get("fog", 0.0022))
	_air.fog_sky_affect = 0.0
	var sky: Dictionary = _course.data.get("sky", {})
	if sky.is_empty():
		return
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = SKY
	paint.set_shader_parameter("top", Color(str(sky.get("top", "24104f"))))
	paint.set_shader_parameter("horizon", Color(str(sky.get("horizon", "e07a72"))))
	paint.set_shader_parameter("stars", float(_settings.get("stars", 1.0)))
	_air.sky = Sky.new()
	_air.sky.sky_material = paint


func _paint_all() -> void:
	if not is_inside_tree():
		return
	_weather()
	for each in _course.find_children("*", "GeometryInstance3D", true, false):
		_paint(each)


func _on_added(node: Node) -> void:
	if node is GeometryInstance3D and _course.is_ancestor_of(node):
		_paint.call_deferred(node)


func _paint(what: Variant) -> void:
	if not is_instance_valid(what) or what is Label3D or what.has_meta("ps1_done"):
		return
	var shape: GeometryInstance3D = what
	var old: Material = shape.get("material") if shape is CSGPrimitive3D else shape.material_override
	var color := Color.WHITE
	if old is StandardMaterial3D:
		color = old.albedo_color
	elif old is ShaderMaterial and old.get_shader_parameter("base") != null:
		color = old.get_shader_parameter("base")
	elif not shape.has_meta("ps1"):
		return
	var piece := Piece.owner_of(shape)
	if shape is MeshInstance3D and shape.get_parent() is Crate:
		_dress(shape, shape.get_parent())
	var kind := str(shape.get_meta("ps1")) if shape.has_meta("ps1") else _kind(piece, shape, old, color)
	if not kind in KINDS:
		return
	shape.set_meta("ps1_done", true)
	var tube := 0.0
	# What came out of `_dress` turns with the thing it is on.
	var dressed: bool = shape.has_meta("ps1_shape")
	if shape is MeshInstance3D and shape.mesh is CylinderMesh:
		tube = maxf(shape.mesh.top_radius, shape.mesh.bottom_radius)
	var moves: bool = dressed or tube > 0.0 or (piece != null and (
		piece.data.get("type") in MOVING or piece.rotation != Vector3.ZERO))
	var look: ShaderMaterial = _look(kind, color, moves, tube)
	if kind in ["glow", "flow", "streaks"]:
		# Flames and sparks give light. Their shadows made the grass flicker.
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if shape is CSGPrimitive3D:
		shape.set("material", look)
	else:
		shape.material_override = look


## Gives a crystal its points, and a barrel its bulge and its fuse. Only what they
## look like changes, and it stays inside the shape that the ball hits.
func _dress(shape: MeshInstance3D, crate: Crate) -> void:
	if not shape.mesh is CylinderMesh or shape.has_meta("ps1"):
		return
	var mesh: CylinderMesh = shape.mesh
	if crate.crystal:
		var key := [mesh.height, shape.get_index()]
		if not _shapes.has(key):
			_shapes[key] = _point(mesh.height, mesh.bottom_radius, shape.get_index())
		shape.mesh = _shapes[key]
		# They stand in a bunch that leans outwards from the middle one.
		var out := Vector3(shape.position.x, 0, shape.position.z)
		if out.length() > 0.1:
			shape.basis = Basis(Vector3.UP.cross(out).normalized(), 0.24)
			shape.position -= out * 0.35
		shape.position.y = -Crate.SIZE
		shape.set_meta("ps1", "gem")
		shape.set_meta("ps1_shape", true)
	elif crate.explosive:
		if mesh.height < Crate.SIZE * 0.5:
			# The plain band is painted on instead.
			shape.hide()
			shape.set_meta("ps1", "keep")
			return
		if not _shapes.has("keg"):
			_shapes["keg"] = _keg(mesh.bottom_radius, mesh.height)
		shape.mesh = _shapes["keg"]
		shape.set_meta("ps1", "powder")
		shape.set_meta("ps1_shape", true)
		_fuse(crate)


func _fuse(crate: Crate) -> void:
	var from := Vector3(0, Crate.SIZE / 2.0, 0)
	for step: Vector3 in [Vector3(0.05, 0.12, 0), Vector3(0.1, 0.07, 0.03), Vector3(0.09, -0.03, 0.05)]:
		var bit := Build.mesh(crate, Build.cylinder_mesh(0.035, step.length() + 0.03), from + step / 2.0, Build.material(Color("e0c890")))
		bit.basis = Basis(Quaternion(Vector3.UP, step.normalized()))
		bit.set_meta("ps1", "plain")
		from += step
	Build.mesh(crate, Build.sphere_mesh(0.06, 5), from, Build.material(Color("ffb040"))).set_meta("ps1", "glow")


## A six-sided crystal standing on 0, with a point that is a little off centre.
func _point(height: float, radius: float, number: int) -> ArrayMesh:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.06 * (number % 3 - 1), height, 0.05 * (number % 2))
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for i in 6:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 0.3 * number) / 6.0)
		low.append(way * radius * 0.72)
		high.append(way * radius * (0.92 if i % 2 else 1.0) + Vector3.UP * height * (0.62 + 0.09 * ((i * 5 + number) % 3)))
	for i in 6:
		var j := (i + 1) % 6
		_face(made, [low[i], low[j], high[j], high[i]])
		_face(made, [high[i], high[j], tip])
	return made.commit()


## One flat face. UV is how far across it, and how many metres up.
func _face(made: SurfaceTool, corners: Array[Vector3]) -> void:
	var normal := (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if normal.dot(Vector3(corners[0].x + corners[1].x, 0, corners[0].z + corners[1].z)) < 0.0:
		normal = -normal
	for i: int in ([0, 1, 2, 0, 2, 3] if corners.size() == 4 else [0, 1, 2]):
		made.set_normal(normal)
		made.set_uv(Vector2([0.0, 1.0, 1.0, 0.0][i] if corners.size() == 4 else [0.0, 1.0, 0.5][i], corners[i].y))
		made.add_vertex(corners[i])


## A barrel that is `radius` across its middle and less at the ends.
func _keg(radius: float, height: float) -> ArrayMesh:
	const SIDES := 14
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Vector2] = []
	for i in 7:
		var up := i / 3.0 - 1.0
		rows.append(Vector2(radius * (1.0 - 0.15 * up * up), up * height / 2.0))
	for side in SIDES:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * side / SIDES)
		var b := Vector3.BACK.rotated(Vector3.UP, TAU * (side + 1) / SIDES)
		for i in rows.size() - 1:
			var low := rows[i]
			var high := rows[i + 1]
			for each: Array in [[a, low], [b, high], [b, low], [a, low], [a, high], [b, high]]:
				made.set_normal(each[0])
				made.add_vertex(each[0] * each[1].x + Vector3.UP * each[1].y)
		for end: Vector2 in [rows[0], rows[-1]]:
			made.set_normal(Vector3.UP * signf(end.y))
			made.add_vertex(Vector3.UP * end.y)
			made.add_vertex((a if end.y < 0.0 else b) * end.x + Vector3.UP * end.y)
			made.add_vertex((b if end.y < 0.0 else a) * end.x + Vector3.UP * end.y)
	return made.commit()


func _look(kind: String, color: Color, moves: bool, tube: float) -> ShaderMaterial:
	var key := [kind, color, moves, tube]
	if not _looks.has(key):
		if _surface == null:
			_surface = Shader.new()
			_surface.code = SURFACE
		var made := ShaderMaterial.new()
		made.shader = _surface
		made.set_shader_parameter("base", color)
		made.set_shader_parameter("kind", KINDS.find(kind))
		made.set_shader_parameter("local", moves)
		made.set_shader_parameter("tube", tube)
		made.set_shader_parameter("texels", 0.5 if tube > 30.0 else 9.0)
		made.set_shader_parameter("grid", Vector2(_lines() * 8.0 / 9.0, _lines() / 2.0))
		_looks[key] = made
	return _looks[key]


## What something is made of, going by what it is and its colour.
func _kind(piece: Piece, shape: GeometryInstance3D, old: Material, color: Color) -> String:
	if color.a < 1.0 or piece == null:
		return "keep"
	var type := str(piece.data.get("type", ""))
	match type:
		"ground":
			return "ground"
		"mushroom":
			return "mushroom" if shape.get_parent() is Contraptions.Bumper else "plain"
		"sheep":
			return "wool"
		"falling", "rib":
			return "bone"
		"crystal":
			return "gem"
		"blinker", "lava", "portal":
			return "keep"
		"green":
			return "mown" if shape is CSGPrimitive3D and color.g > 0.4 else "keep"
	if piece.id.begins_with("bone-") and color.get_luminance() > 0.3:
		return "bone"
	if piece.id.begins_with("roof-") or piece.id.begins_with("tower-roof-"):
		return "roof"
	if "mountain" in piece.id or piece.id.begins_with("bank-block"):
		return "rock"
	if piece.id.begins_with("volcano-stream"):
		return "flow"
	if old is StandardMaterial3D and old.emission_enabled and not type in ["axe", "lever"]:
		return "keep"
	match color.to_html(false):
		"7d7594", "a59bb0":
			return "stone"
		"8f7a60", "b9a184", "9a6a42":
			return "wood"
		"c9d0de":
			return "metal"
		"5d4152", "74506a":
			return "rock"
		"e8dcc6", "fff4e4":
			return "bone"
		"4e9a86":
			return "scales"
	return "wood" if type in ["crate", "barrel"] else "plain"
