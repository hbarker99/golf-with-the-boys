extends Node3D
## The finished look of the neon street: a wet city at night, full of adverts. It only changes
## how things look, never how they play, and nothing it adds can be hit. For the plain
## blocks, set `"on": false` on this piece.
##
## The city is models/`model`.glb, with the light already in its colours, and what moves is in
## models/`model`-parts.glb. Both are made from the concept pictures by tools/models/neon/.
## Their materials are named after the kinds below, and a colour's alpha is one more number:
## how bright a tube is, or whether wet ground is road (1) or pavement (0).
##
## Pieces named in `keep` stay to be seen. All others are in the model already.

enum {PLAIN, NEON, METAL, GLOSS, WALL, ADVERT, PAINT, TURF, TILE, PANEL, CARPET, GRID, CANDY}

const KINDS := {"plain": PLAIN, "neon": NEON, "metal": METAL, "gloss": GLOSS, "ad": ADVERT, "tile": TILE, "panel": PANEL, "grid": GRID}
## Which places are out in the rain, and which have streets' reflections: one from each side.
const WET_PLACES := ["street", "roofs"]
const TWO_SIDED := ["street", "train"]
## Which places have no wet ground at all, and so need no reflections.
const INDOORS := ["arcade", "game"]
const MOST_BALLS := 8
const DROPS := 1100

## Where flying taxis go: from, to, and metres a second.
const ROUTES := {
	"street": [
		[Vector3(-4.5, 12, 115), Vector3(-4.5, 12, -115), 9.0], [Vector3(5.5, 20.5, -115), Vector3(5.5, 20.5, 115), 11.0],
		[Vector3(-6.5, 17.1, 115), Vector3(-6.5, 17.1, -115), 13.0], [Vector3(4.5, 13.7, -115), Vector3(4.5, 13.7, 115), 9.0],
		[Vector3(-5.5, 22.2, 115), Vector3(-5.5, 22.2, -115), 11.0], [Vector3(6.5, 18.8, -115), Vector3(6.5, 18.8, 115), 13.0]],
	"roofs": [
		[Vector3(-130, -5, 34.5), Vector3(150, -5, 34.5), 14.0], [Vector3(29.8, -14, -140), Vector3(29.8, -14, 140), 12.0],
		[Vector3(150, 15, -33), Vector3(-130, 12, -33), 13.0], [Vector3(-26, 8, 140), Vector3(-26, 11, -140), 11.0],
		[Vector3(-130, 20, -18), Vector3(150, 17, 14), 15.0], [Vector3(78, 9, -140), Vector3(74, 9, 140), 12.0]],
}
const DRONES := {
	"street": [Vector3(-3, 6.4, 14), Vector3(-6, 5.8, -30)],
	"roofs": [Vector3(-5, 5.5, 34), Vector3(30, 8, -20)],
	"train": [Vector3(12, 5.6, 16), Vector3(-13, 5.4, -20)],
}

const COMMON := """
const vec3 PINK = vec3(1.0, 0.08, 0.35);
const vec3 CYAN = vec3(0.03, 0.70, 1.0);
// The colours of a model hold up to half the brightest light. This is how much of it to show.
const float LIGHT_UP = 3.2;
const vec3 HAZE = vec3(0.190, 0.028, 0.215);
// Bright paint keeps its colour instead of going white.
vec3 lit(vec3 kept) {
	vec3 light = kept * kept * LIGHT_UP;
	return light / (1.0 + 1.1 * max(light.r, max(light.g, light.b)));
}
// Far things fade into the glow of the city.
vec3 far_off(vec3 color, vec3 at, vec3 eye) {
	float far = distance(at, eye);
	float much = (1.0 - exp(-max(0.0, far - 18.0) / 120.0)) * 0.85 * (1.0 - 0.9 * smoothstep(55.0, 90.0, at.y));
	return mix(color, HAZE * (1.0 - 0.7 * smoothstep(10.0, 90.0, at.y)), much);
}
// What something shiny sees when it doesn't matter where it is.
vec3 anywhere(vec3 d) {
	float bars = smoothstep(0.55, 0.9, sin(d.y * 17.0 + d.z * 3.0)) * smoothstep(-0.1, 0.25, d.y);
	vec3 side = mix(PINK, CYAN, smoothstep(-0.5, 0.5, d.x));
	return HAZE * (1.3 - d.y) + side * (0.10 + 0.55 * bars) * smoothstep(0.2, 0.8, abs(d.x));
}
"""

const SOLID := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform int kind = 0;
uniform vec4 base : source_color = vec4(1.0);
uniform float power = 1.0;
uniform float mains = 1.0;
uniform vec4 torch;
uniform sampler2D art : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
COMMON
varying vec3 world;
varying vec3 facing;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	n = dot(n, eye) < 0.0 ? -n : n;
	float straight = max(0.0, dot(n, eye));
	float skim = pow(1.0 - straight, 4.0);
	vec3 light = lit(COLOR.rgb);
	vec3 seen = light;
	if (kind == 1) {
		// A tube: white hot in the middle, its own colour at the edges.
		vec3 own = COLOR.rgb * COLOR.rgb * base.rgb;
		float on = min(sqrt(COLOR.a * 16.0) * 0.68, 1.2) * power;
		// Big soft ones are shop windows, which are lit from their ceiling.
		float window = 1.0 - smoothstep(0.088, 0.096, COLOR.a);
		on *= mix(1.0, mix(0.75, 1.9, smoothstep(0.3, 3.2, world.y)), window);
		seen = mix(own, vec3(1.0), 0.55 * pow(straight, 3.0) * smoothstep(0.7, 1.1, on)) * on;
	} else if (kind == 2) {
		seen = light * 0.7 + anywhere(reflect(-eye, n)) * (0.5 + 0.5 * skim) * (0.3 + light);
	} else if (kind == 3) {
		seen = light + anywhere(reflect(-eye, n)) * (0.10 + 0.8 * skim);
	} else if (kind == 4) {
		seen = light * 1.2 + texture(art, UV).rgb * 1.25;
	} else if (kind == 5) {
		float lines = 0.93 + 0.07 * sin(world.y * 90.0) * (1.0 - smoothstep(20.0, 45.0, distance(world, CAMERA_POSITION_WORLD)));
		seen = texture(art, UV).rgb * lines * power;
	} else if (kind == 6) {
		// Paint on something that isn't in the model: lit by the street in general.
		vec3 air = mix(PINK, CYAN, 0.5 + 0.5 * n.x) * 0.30 + vec3(0.30, 0.24, 0.34) * (0.55 + 0.45 * n.y);
		seen = base.rgb * COLOR.rgb * air * power + anywhere(reflect(-eye, n)) * (0.05 + 0.6 * skim);
	} else if (kind == 7) {
		float blades = fract(sin(dot(floor(world.xz * 26.0), vec2(12.9898, 78.233))) * 43758.5453);
		float near = 1.0 - smoothstep(8.0, 26.0, distance(world, CAMERA_POSITION_WORLD));
		float mown = smoothstep(-0.1, 0.1, sin(world.z * 2.1));
		seen = mix(vec3(0.02, 0.17, 0.06), vec3(0.05, 0.30, 0.10), 0.35 + 0.35 * mown + 0.3 * near * (blades - 0.5));
	} else if (kind == 8) {
		// Glazed bricks, every other row half a brick along.
		vec2 p = abs(n.x) > 0.6 ? world.zy : (abs(n.y) > 0.6 ? world.zx : world.xy);
		p = p / vec2(0.9, 0.45);
		p.x += 0.5 * mod(floor(p.y), 2.0);
		vec2 edge = abs(fract(p) - 0.5);
		float away = distance(world, CAMERA_POSITION_WORLD);
		vec2 soft = fwidth(p) + 0.01;
		float joint = max(smoothstep(0.48 - soft.x, 0.49, edge.x), smoothstep(0.47 - soft.y, 0.48, edge.y)) * (1.0 - smoothstep(14.0, 38.0, away));
		float own = fract(sin(dot(floor(p), vec2(12.9, 78.2))) * 43758.5);
		vec3 tipped = normalize(n + (vec3(own, fract(own * 57.0), fract(own * 131.0)) - 0.5) * 0.10);
		seen = light * (0.8 + 0.4 * own) * (1.0 - 0.6 * joint) + anywhere(reflect(-eye, tipped)) * (0.12 + 0.6 * skim) * (1.0 - joint);
	} else if (kind == 9) {
		// Shiny wall panels with a dark gap round each.
		vec2 p = (abs(n.x) > 0.6 ? world.zy : world.xy) / vec2(3.0, 2.2);
		vec2 edge = abs(fract(p) - 0.5);
		vec2 soft = fwidth(p) + 0.004;
		float gap = max(smoothstep(0.492 - soft.x, 0.496, edge.x), smoothstep(0.488 - soft.y, 0.494, edge.y));
		seen = light * (0.92 + 0.16 * mod(floor(p.x) + floor(p.y), 2.0)) * (1.0 - 0.75 * gap) + anywhere(reflect(-eye, n)) * (0.05 + 0.6 * skim) * (1.0 - gap);
	} else if (kind == 10) {
		// The carpet's pattern glows a little by itself, like all arcade carpets.
		vec3 thread = texture(art, vec2((world.x + 34.0) / 68.0 * 4.6, (world.z - 26.0) / 52.0 * 3.5)).rgb;
		seen = thread * (light * 1.5 + 0.22);
	} else if (kind == 11) {
		// A floor of light: lines every two metres, in the colour that goes with its number.
		vec3 line = COLOR.a < 0.3 ? vec3(0.02, 0.80, 0.22) : (COLOR.a < 0.6 ? vec3(0.05, 0.35, 1.0) : (COLOR.a < 0.9 ? vec3(0.85, 0.06, 0.75) : vec3(0.07, 0.012, 0.26)));
		bool far = COLOR.a > 0.9;
		vec2 p = (abs(n.y) > 0.5 ? world.xz : (abs(n.x) > 0.5 ? world.zy : world.xy)) / (far ? 8.0 : 2.0);
		vec2 soft = fwidth(p) + 0.001;
		vec2 off = abs(fract(p + 0.5) - 0.5);
		float thin = far ? 0.02 : 0.012;
		// Lines thinner than a dot get fainter instead, or they would flicker far away.
		vec2 on = (1.0 - smoothstep(vec2(thin), thin + soft * 1.2, off)) * clamp(vec2(thin * 3.0) / soft, 0.0, 1.0);
		float glow = exp(-min(off.x, off.y) * 16.0);
		float tile = fract(sin(dot(floor(p + 0.001), vec2(12.9, 78.2))) * 43758.5);
		seen = light * line * 0.55 + line * (0.05 + 0.04 * tile) + line * (max(on.x, on.y) * 1.1 + glow * 0.16);
		seen += anywhere(reflect(-eye, n)) * (0.05 + 0.5 * skim);
	} else if (kind == 12) {
		// Blocks that move or break, so they aren't in the model: shiny, with bright edges.
		vec3 own = base.rgb * COLOR.rgb;
		vec2 p = fract(UV * vec2(3.0, 2.0));
		vec2 edge = min(p, 1.0 - p);
		float rim = 1.0 - smoothstep(0.03, 0.09, min(edge.x, edge.y));
		float sky = 0.62 + 0.38 * n.y;
		vec3 air = mix(vec3(1.0, 0.75, 0.95), vec3(0.75, 0.9, 1.0), 0.5 + 0.5 * n.x);
		seen = own * (air * sky * 0.85 + power) + (own * 0.5 + 0.12) * rim * (0.35 + 0.4 * n.y) + anywhere(reflect(-eye, n)) * (0.05 + 0.6 * skim);
	}
	seen = far_off(seen, world, CAMERA_POSITION_WORLD);
	if (mains < 1.0) {
		// The power is off. What light there is comes from the ball.
		float near = max(0.0, 1.0 - distance(world, torch.xyz) / 9.0) * torch.w;
		seen *= kind == 1 || kind == 5 ? 0.03 : 0.05 + 1.1 * near * near;
	}
	ALBEDO = seen;
}
"""

## Glass. It only adds light, so whatever is behind it can be seen.
const PANE := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform float mains = 1.0;
COMMON
varying vec3 world;
varying vec3 facing;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	n = dot(n, eye) < 0.0 ? -n : n;
	float streak = smoothstep(0.6, 1.0, sin(dot(world, vec3(1.3, 0.8, 1.3)))) * 0.03;
	ALBEDO = (vec3(0.35, 0.75, 1.0) * (0.025 + streak) + anywhere(reflect(-eye, n)) * (0.04 + 0.5 * pow(1.0 - max(0.0, dot(n, eye)), 4.0))) * max(mains, 0.05);
}
"""

## Wet ground. In a street it has flat pictures of both sides to look at, so that every sign
## and window is in the right puddle. In the open it has one picture of all there is around.
const WET := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sides : source_color, filter_linear_mipmap;
uniform sampler2D dots : repeat_enable, filter_linear;
uniform vec4 balls[8];
uniform bool open = false;
uniform bool dry = false;
COMMON
varying vec3 world;
varying vec3 facing;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
float noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(dots, (floor(p) + f * f * (3.0 - 2.0 * f) + 0.5) / 128.0, 0.0).r;
}
vec3 all_round(vec3 d, float blur) {
	vec2 at = vec2(atan(d.x, -d.z) / 6.28319 + 0.5, 1.0 - asin(clamp(d.y, 0.0, 1.0)) / 1.5708);
	return mix(textureLod(sides, at, 1.0 + blur * 6.0).rgb * 1.5, HAZE, 0.25);
}
vec3 street(vec3 p, vec3 d, float blur) {
	// Down the street there are lanterns and the glow of everything further on.
	float low = 1.0 - smoothstep(0.05, 0.75, d.y);
	float strings = 0.5 + 0.5 * sin((p.z + d.z / max(d.y, 0.05) * 9.0) * 0.45);
	vec3 sky = HAZE * (0.4 + 2.2 * low) + mix(PINK, vec3(1.0, 0.5, 0.08), strings) * 0.35 * low * strings;
	if (abs(d.x) < 0.002) { return sky; }
	float side = sign(d.x);
	float far = (side * 21.0 - p.x) / d.x;
	vec3 q = p + d * far;
	float along = side < 0.0 ? (115.0 - q.z) / 230.0 : (q.z + 115.0) / 230.0;
	float down = clamp((40.96 - q.y) / 41.33, 0.02, 0.98);
	float in_it = smoothstep(0.0, 0.16, along) * (1.0 - smoothstep(0.84, 1.0, along)) * (1.0 - smoothstep(36.0, 41.0, q.y));
	vec3 there = textureLod(sides, vec2(along, (side < 0.0 ? 0.0 : 0.5) + down * 0.5), log2(1.0 + blur * far * 1.6)).rgb;
	there = mix(there, HAZE, (1.0 - exp(-max(0.0, far - 18.0) / 120.0)) * 0.85);
	return mix(sky, there * 1.7, in_it);
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	vec3 light = lit(COLOR.rgb);
	vec3 seen = light;
	if (n.y > 0.5) {
		float away = distance(world, CAMERA_POSITION_WORLD);
		light *= open ? 0.6 : 1.0;
		float near = 1.0 - smoothstep(12.0, 40.0, away);
		float road = COLOR.a;
		float big = noise(world.xz * 0.23) * 0.6 + noise(world.xz * 0.61 + 7.0) * 0.4;
		float pool = dry ? 0.65 : smoothstep(0.42, 0.62, big);
		float joint = 0.0;
		if (road < 0.5) {
			// Slabs, every other row half a slab along.
			float size = open ? 2.4 : (dry ? 1.6 : 1.5);
			vec2 p = world.xz / size;
			p.x += open || dry ? 0.0 : 0.5 * mod(floor(p.y), 2.0);
			vec2 edge = abs(fract(p) - 0.5);
			vec2 soft = fwidth(world.xz / size) + 0.012;
			joint = max(smoothstep(0.5 - soft.x - 0.012, 0.5 - 0.006, edge.x), smoothstep(0.5 - soft.y - 0.012, 0.5 - 0.006, edge.y)) * (1.0 - smoothstep(25.0, 60.0, away));
			vec2 slab = floor(p);
			light *= 0.85 + 0.3 * fract(sin(dot(slab, vec2(12.9, 78.2))) * 43758.5);
			pool *= 0.75;
		} else {
			light *= 0.8 + 0.4 * noise(world.xz * 9.0) * near;
		}
		// Rain lands in the puddles.
		vec2 drops = world.xz * 1.7;
		vec2 cell = floor(drops);
		float luck = fract(sin(dot(cell, vec2(41.3, 289.1))) * 9173.7);
		float beat = fract(TIME * 1.1 + luck * 7.0);
		vec2 to = fract(drops) - 0.5 - (vec2(fract(luck * 53.0), fract(luck * 97.0)) - 0.5) * 0.4;
		float ring = sin((length(to) - beat * 0.45) * 42.0) * (1.0 - smoothstep(0.0, 0.09, abs(length(to) - beat * 0.45))) * (1.0 - beat) * near * (dry ? 0.0 : 1.0);
		vec2 rough = (vec2(noise(world.xz * 7.0), noise(world.xz * 7.0 + 31.0)) - 0.5) * mix(0.05, 0.008, pool);
		vec3 up = normalize(n + vec3(rough.x, 0.0, rough.y) + vec3(to.x, 0.0, to.y) * ring * 0.25);
		float skim = pow(1.0 - max(0.0, dot(up, eye)), 3.0);
		float shine = mix(0.13, 0.42, pool) + mix(0.35, 0.5, pool) * skim;
		vec3 to_see = reflect(-eye, up);
		vec3 back = open ? all_round(to_see, mix(0.55, 0.05, pool)) : street(world, to_see, mix(0.55, 0.05, pool));
		seen = light * (1.0 - 0.35 * pool) * (1.0 - 0.75 * joint) + back * shine * (1.0 - 0.7 * joint);
		for (int i = 0; i < 8; i++) {
			vec3 off = world - balls[i].xyz;
			float high = clamp(1.0 + off.y / 3.5, 0.0, 1.0);
			seen *= 1.0 - 0.75 * high * balls[i].w * (1.0 - smoothstep(0.02, 0.34 + (1.0 - high) * 0.5, length(off.xz)));
		}
	}
	ALBEDO = far_off(seen, world, CAMERA_POSITION_WORLD);
}
"""

## Holograms, and the light that taxis throw on the road.
const LIGHT := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform vec4 base : source_color = vec4(1.0);
uniform float power = 1.0;
uniform bool pool = false;
uniform sampler2D art : source_color, filter_linear_mipmap;
varying vec3 world;
varying vec3 facing;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	if (pool) {
		float out_ = 1.0 - smoothstep(0.0, 1.0, length(UV - 0.5) * 2.0);
		ALBEDO = base.rgb * power * out_ * out_;
	} else {
		vec3 own = UV.x < -0.5 ? COLOR.rgb * COLOR.rgb : texture(art, UV).rgb;
		float edge = 1.0 - abs(dot(normalize(facing), normalize(CAMERA_POSITION_WORLD - world)));
		float line = 0.55 + 0.45 * sin(world.y * 14.0 - TIME * 3.0);
		float slip = step(0.985, fract(sin(floor(TIME * 9.0) * 12.9 + floor(world.y * 1.5)) * 4375.5));
		ALBEDO = own * (UV.x < -0.5 ? 0.10 + 0.55 * edge * edge : 0.45) * (0.45 + 0.55 * line) * (1.0 - 0.6 * slip) * power;
	}
}
"""

const STEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float thick = max(0.0, dot(NORMAL, VIEW));
	float wisps = 0.7 + 0.3 * sin(world.x * 5.0 + TIME * 6.0) * sin(world.y * 6.0 - TIME * 4.0) * sin(world.z * 4.0);
	ALBEDO = vec3(0.42, 0.50, 0.85) * 0.42 * thick * thick * wisps;
}
"""

## Every drop stays in a box round the camera, so the rain is wherever you look.
const RAIN := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
varying float much;
void vertex() {
	vec3 room = vec3(26.0, 16.0, 26.0);
	vec3 at = INSTANCE_CUSTOM.xyz * room;
	at.y -= TIME * (19.0 + 6.0 * INSTANCE_CUSTOM.w);
	at.x -= at.y * -0.10;
	vec3 middle = CAMERA_POSITION_WORLD;
	at = middle + mod(at - middle, room) - room * 0.5;
	vec3 to = at - middle;
	vec3 across = normalize(cross(to, vec3(0.1, 1.0, 0.0)));
	bool under = middle.y < -200.0;      // down a drain it's dry
	at += across * VERTEX.x * 0.011 + normalize(vec3(0.1, 1.0, 0.0)) * VERTEX.y * (0.55 + 0.5 * INSTANCE_CUSTOM.w);
	much = smoothstep(3.0, 6.0, length(to)) * (1.0 - smoothstep(9.0, 13.0, length(to))) * (under ? 0.0 : 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.45, 0.6, 1.0) * 0.30 * much;
}
"""

## These stay for the next hole, so that each is only loaded once.
static var _shaders := {}
static var _pictures := {}
static var _models := {}
static var _letters: Font

var _course: Course
var _settings := {}
var _air: Environment
var _before := {}
var _glow_before: Array[float] = []
var _looks := {}
var _wet: Array[ShaderMaterial] = []
var _name := "street"
var _hover: Array[Dictionary] = []
var _dark := false


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data
	_name = str(piece.data.get("model", _name))


func _ready() -> void:
	set_process(false)
	if bool(_settings.get("on", true)):
		# The rest of the course is still being built.
		_dress.call_deferred()


func _exit_tree() -> void:
	if _air:
		for key: String in _before:
			_air.set(key, _before[key])
		for i in _glow_before.size():
			_air.set_glow_level(i, _glow_before[i])


func _dress() -> void:
	if not is_inside_tree():
		return
	var needed := ["neon-ads.jpg", "neon-wall0.png", "neon-wall1.png", "neon-wall2.png", "neon-wall3.png"]
	if not _name in INDOORS:
		needed.append(_name + "-sides.jpg")
	for file: String in needed:
		if not _load_picture(file):
			_course.problem.emit("The texture %s is missing, so the city stays plain" % file)
			return
	if _model(_name).is_empty() or _model(_name + "-parts").is_empty():
		return
	if not _pictures.has("dots"):
		_make_dots()
	_dim_the_lights()
	var keep: Array = _settings.get("keep", [])
	for id: String in _course.pieces:
		_dress_piece(id, _course.pieces[id], id in keep)
	for part: String in _model(_name):
		_add_part(self, _name, part)
	for each in get_tree().get_nodes_in_group("arcade_screens"):
		# The power cut would bring back what has just been hidden.
		if _course.is_ancestor_of(each) and not each.visible:
			each.remove_from_group("arcade_screens")
	_fill_the_sky()
	_make_rain()
	set_process(true)


func _process(_delta: float) -> void:
	var places := PackedVector4Array()
	for ball: Node3D in get_tree().get_nodes_in_group("balls"):
		if places.size() < MOST_BALLS and ball.is_visible_in_tree():
			places.append(Vector4(ball.global_position.x, ball.global_position.y, ball.global_position.z, 1.0))
	places.resize(MOST_BALLS)
	for look in _wet:
		look.set_shader_parameter("balls", places)
	for each in _hover:
		each.move.call(each.node, _course.clock)


# --- Materials ------------------------------------------------------------------

func _load_picture(file: String) -> bool:
	if _pictures.has(file):
		return true
	var path := _course.gadget_folder.path_join("../textures/" + file).simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		return false
	picture.generate_mipmaps()
	_pictures[file] = ImageTexture.create_from_image(picture)
	return true


func _make_dots() -> void:
	var dots := Image.create(128, 128, false, Image.FORMAT_L8)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i in 128 * 128:
		dots.set_pixel(i % 128, i / 128, Color.from_hsv(0, 0, dice.randf()))
	_pictures.dots = ImageTexture.create_from_image(dots)


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code.replace("COMMON\n", COMMON)
		_shaders[code] = shader
	return _shaders[code]


## One of each kind of surface, for a ride that is about to show the next place.
static func every_look() -> Array[Material]:
	var all: Array[Material] = []
	for code: String in [SOLID, PANE, WET, LIGHT, STEAM, RAIN]:
		var made := ShaderMaterial.new()
		made.shader = _shader(code)
		all.append(made)
	return all


func looks_later() -> Array[Material]:
	return every_look()


func _made_of(code: String, settings: Dictionary) -> ShaderMaterial:
	var key := [code.length(), settings]
	if _looks.has(key):
		return _looks[key]
	var made := ShaderMaterial.new()
	made.shader = _shader(code)
	for each: String in settings:
		made.set_shader_parameter(each, settings[each])
	_looks[key] = made
	return made


## Letters made of dots, for the signs whose words change.
func letters() -> Font:
	if _letters == null:
		var made := FontFile.new()
		if made.load_dynamic_font(_course.gadget_folder.path_join("../textures/neon-pixels.ttf").simplify_path()) == OK:
			made.fallbacks = [ThemeDB.fallback_font]
			_letters = made
	return _letters


## `wide` is how many metres one letter takes up.
func _set_letters(sign_: Label3D, wide: float) -> void:
	sign_.font = letters()
	sign_.pixel_size = wide / sign_.font_size
	sign_.outline_size = 0


func _look(kind: int, color := Color.WHITE, power := 1.0) -> ShaderMaterial:
	return _made_of(SOLID, {"kind": kind, "base": color, "power": power})


## The paint for a material in one of the models.
func _named(kind: String) -> ShaderMaterial:
	if kind == "wet":
		var look := _made_of(WET, {"sides": _pictures[_name + "-sides.jpg"], "dots": _pictures.dots, "open": not _name in TWO_SIDED, "dry": not _name in WET_PLACES})
		if not look in _wet:
			_wet.append(look)
		return look
	if kind == "glass":
		return _made_of(PANE, {})
	if kind == "holo":
		return _made_of(LIGHT, {"art": _pictures["neon-ads.jpg"], "power": 1.0})
	if kind.begins_with("wall"):
		return _made_of(SOLID, {"kind": WALL, "art": _pictures["neon-%s.png" % kind]})
	if kind == "ad":
		return _made_of(SOLID, {"kind": ADVERT, "art": _pictures["neon-ads.jpg"], "power": 0.95})
	if kind == "carpet" or kind.begins_with("pic-"):
		# A picture that only this place has.
		var file := "%s-%s.png" % [_name, kind.trim_prefix("pic-")]
		if not _pictures.has(file) and not _load_picture(file):
			_course.problem.emit("The texture %s is missing" % file)
			return _look(PLAIN)
		return _made_of(SOLID, {"kind": CARPET if kind == "carpet" else ADVERT, "art": _pictures[file], "power": 1.25})
	return _look(KINDS.get(kind, PLAIN))


## One that nothing else uses, so that it can change by itself.
func _lamp(color: Color, power := 1.0) -> ShaderMaterial:
	return _made_of(SOLID, {"kind": NEON, "base": color, "power": power, "mine": _looks.size()})


func _dim_the_lights() -> void:
	_air = get_world_3d().environment
	if _air == null:
		return
	for key: String in ["glow_enabled", "glow_intensity", "glow_strength", "glow_bloom", "glow_blend_mode", "glow_hdr_threshold"]:
		_before[key] = _air.get(key)
	for i in 7:
		_glow_before.append(_air.get_glow_level(i))
	_air.glow_enabled = bool(_settings.get("glow", true))
	_air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_air.glow_intensity = 1.5
	_air.glow_strength = 1.05
	for i in 7:
		_air.set_glow_level(i, 1.0 if i in [1, 3, 4] else 0.0)
	_air.glow_bloom = 0.0
	_air.glow_hdr_threshold = 0.5


# --- Models ---------------------------------------------------------------------

func _model(file: String) -> Dictionary:
	if not _models.has(file):
		_models[file] = {}
		var path := _course.gadget_folder.path_join("../models/neon-%s.glb" % file).simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var scene := document.generate_scene(state)
			for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[file][str(each.name)] = each.mesh
			scene.free()
		else:
			_course.problem.emit("The model neon-%s.glb doesn't work" % file)
	return _models[file]


func _add_part(parent: Node3D, file: String, part: String) -> MeshInstance3D:
	var mesh: Mesh = _model(file).get(part)
	if mesh == null:
		_course.problem.emit("There is no %s in neon-%s.glb" % [part, file])
		return null
	var shown := MeshInstance3D.new()
	shown.name = "City " + part
	shown.mesh = mesh
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in mesh.get_surface_count():
		var called := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else ""
		shown.set_surface_override_material(i, _named(called.trim_prefix("kind-")))
	parent.add_child(shown)
	return shown


func _meshes(from: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	found.assign(from.find_children("*", "MeshInstance3D", true, false))
	return found


func _hide_all(from: Node) -> void:
	for each in from.find_children("*", "VisualInstance3D", true, false):
		each.visible = false


## Glowing plastic becomes a tube and the rest paint, both in the colours they had.
func _repaint(from: Node, color := Color.WHITE) -> void:
	for each in _meshes(from):
		each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var old := each.material_override if each.material_override else each.get_active_material(0)
		if old is StandardMaterial3D:
			if old.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			each.material_override = _look(NEON, old.albedo_color, 0.9) if old.emission_enabled and old.emission_energy_multiplier > 0.6 else _look(PAINT, old.albedo_color)
		elif old is ShaderMaterial and old.shader != null and not old.shader in _shaders.values():
			var base: Variant = old.get_shader_parameter("base")
			each.material_override = _look(PAINT, base if base is Color else color)


# --- The pieces ------------------------------------------------------------------

func _dress_piece(id: String, piece: Piece, keep: bool) -> void:
	if piece.get_child_count() == 0 or piece.is_ancestor_of(self) or id == "ride":
		return
	var gadget: Node = piece.get_child(0)
	match str(piece.data.get("file", piece.data.get("type", ""))):
		"green":
			_dress_green(piece)
		"bumper":
			_dress_bumper(piece, gadget.visual, piece.number("radius", 1.2), piece.number("height", 1.6), piece.color("ff4fa0"))
		"street_umbrella.gd":
			_hide_all(piece)
			_dress_bumper(piece, gadget.get_child(0).visual, 0.95, 1.2, piece.color("ff4fa0"))
		"street_traffic.gd":
			_repaint(piece)
			for taxi: Dictionary in gadget._taxis:
				_dress_taxi(taxi)
		"street_sweeper.gd":
			_hide_all(piece)
			_add_part(gadget, _name + "-parts", "sweeper")
			_add_part(gadget._head, _name + "-parts", "sweeper-head")
			_add_pool(gadget, Vector3(-0.4, 0.04, 0), Vector2(5, 7), Color("ff8a2a"), 0.5)
		"street_scooter.gd":
			_hide_all(piece)
			_add_part(gadget._rider, _name + "-parts", "rider")
			_add_pool(gadget._rider, Vector3(0, 0.05, -3), Vector2(3, 7), Color("fff0d0"), 0.6)
			for i in gadget._dragon.size():
				_add_part(gadget._dragon[i], _name + "-parts", "dragon-head" if i == 0 else "dragon%d" % (1 + i % 2))
		"street_vending.gd":
			var flap: Node3D = gadget._flap
			_hide_all(piece)
			flap.visible = true
			flap.material_override = _look(PAINT, Color("2a2050"))
			flap.position.z += 0.06
			_add_part(gadget, _name + "-parts", "vending")
			_add_pool(gadget, Vector3(0, 0.03, 2.6), Vector2(6, 5), Color("a8e8ff"), 0.5)
			gadget.child_entered_tree.connect(_dress_can)
		"roof_cat.gd":
			_dress_cat(gadget)
		"roof_cradle.gd":
			_swap(gadget, gadget, "cradle")
		"roof_blimp.gd":
			_swap(gadget, gadget._ship, "blimp")
		"roof_vent.gd":
			_swap(gadget, gadget, "vent")
			for cloud: MeshInstance3D in gadget._clouds:
				cloud.visible = true
				cloud.material_override = _made_of(STEAM, {})
		"metro_train.gd":
			_dress_train(gadget)
		"metro_inspector.gd":
			_swap(gadget, gadget, "inspector")
			gadget._arm.position = Vector3(-0.95, 2.8, 0)
			_add_part(gadget._arm, _name + "-parts", "inspector-arm")
			_add_part(gadget._hat, _name + "-parts", "inspector-hat")
		"metro_gates.gd":
			_dress_gates(gadget)
		"metro_busker.gd":
			_dress_busker(gadget)
		"metro_escalator.gd":
			_dress_escalator(gadget)
		"metro_glass.gd":
			for pane in _meshes(piece):
				pane.material_override = _made_of(PANE, {})
		"arcade_claw.gd":
			_dress_claw(gadget)
		"arcade_dance.gd":
			_dress_dance(gadget)
		"arcade_hockey.gd":
			_hide_all(gadget)
			for i in 2:
				_add_part(gadget._paddles[i], _name + "-parts", "paddle%d" % (i + 1))
			gadget._puck.mesh = null
			gadget._puck.visible = true
			_add_part(gadget._puck, _name + "-parts", "puck").position.y = -0.06
		"arcade_rocket.gd":
			_swap(gadget, gadget, "rocket")
		"arcade_slot.gd":
			_dress_slot(gadget)
		"arcade_power_cut.gd":
			_hover.append({"node": gadget, "move": _follow_power})
		"game_belt.gd":
			_hide_all(gadget)
			for arrow: Node3D in gadget._arrows:
				for bar in _meshes(arrow):
					bar.visible = true
					bar.material_override = _look(NEON, piece.color("ffd21f"), 0.8)
		"game_bricks.gd", "game_invaders.gd", "game_boss.gd":
			_sweeten(gadget)
		"game_glitch.gd":
			pass
		"kid_mouth.gd":
			_dress_kid(gadget)
		"roof_awning.gd":
			_repaint(piece)
		_:
			if keep:
				_repaint(piece)
			else:
				_hide_all(piece)


func _swap(old: Node, parent: Node3D, part: String) -> void:
	_hide_all(old)
	_add_part(parent, _name + "-parts", part)


func _dress_train(line: Node3D) -> void:
	for each: Label3D in line._boards:
		each.modulate = Color("ffb020")
		_set_letters(each, 0.46)
	var train: Node3D = line._train
	_hide_all(train)
	for i: int in line._cars:
		var car := _add_part(train, _name + "-parts", "car")
		car.position.z = -i * (line._long + 1.0)
	for leaf: Dictionary in line._leaves:
		var node: MeshInstance3D = leaf.node
		node.mesh = null
		node.visible = true
		_add_part(node, _name + "-parts", "leaf")
	if line._ghost:
		_repaint(line._ghost)


func _dress_gates(gates: Node3D) -> void:
	_hide_all(gates)
	for flap: Dictionary in gates._flaps:
		flap.red.visible = flap.shut
		flap.lamp.visible = not flap.shut
		flap.red.material_override = _look(NEON, Color("ff3b4a"), 0.56)
		flap.lamp.material_override = _look(NEON, Color("5dff6a"), 0.58)


func _dress_busker(busker: Node3D) -> void:
	_swap(busker, busker, "busker")
	var woofer := _add_part(busker, _name + "-parts", "woofer")
	woofer.position = Vector3(0, 1.25, -0.66)
	woofer.rotation.y = PI
	_hover.append({"node": woofer, "move": func(it: Node3D, _t: float) -> void: it.scale = busker._amp.scale})
	_add_part(busker._player, _name + "-parts", "player")
	busker._ring.mesh = null
	busker._ring.visible = true
	_add_part(busker._ring, _name + "-parts", "noise")


## Forty steps that come down as fast as it pushes.
func _dress_escalator(stairs: Node3D) -> void:
	_hide_all(stairs)
	var size: Vector3 = stairs._size
	for i in 40:
		_hover.append({"node": _add_part(stairs, _name + "-parts", "step"), "move": func(it: Node3D, t: float) -> void:
			var up := 1.0 - fposmod(i / 40.0 + t * 0.09, 1.0)
			it.position = Vector3(0, up * size.y, -up * size.z)
			it.rotation.x = atan2(size.y, size.z)})


## Blocks that can be broken keep their own meshes, in shinier paint.
func _sweeten(from: Node) -> void:
	for each in _meshes(from):
		each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var old := (each.material_override if each.material_override else each.get_active_material(0)) as StandardMaterial3D
		if old:
			var white := old.albedo_color.s < 0.05 and old.albedo_color.v > 0.9
			each.material_override = _look(NEON, old.albedo_color, 0.75) if white else _look(CANDY, old.albedo_color, 0.28 if old.emission_energy_multiplier > 0.2 else 0.05)


func _dress_kid(kid: Node3D) -> void:
	_swap(kid, kid, "kid")
	for i in 2:
		_add_part(kid._folds[i], _name + "-parts", "kid-lip").rotation.x = PI * i
		_add_part(kid._pupils[i], _name + "-parts", "kid-iris")
	_add_part(kid._upper, _name + "-parts", "kid-teeth")


func _dress_claw(claw: Node3D) -> void:
	var floor_: Array[MeshInstance3D] = []
	for each in _meshes(claw):
		if each.material_override == claw._lamp or each.get_active_material(0) == claw._lamp:
			floor_.append(each)
	_swap(claw, claw._claw, "claw")
	claw._sign.visible = true
	claw._sign.position += Vector3(0, -0.55, 0.24)
	_set_letters(claw._sign, 0.72)
	var lit := _lamp(Color.WHITE, 0.4)
	for each in floor_:
		each.visible = true
		each.material_override = lit
		_hover.append({"node": each, "move": func(_it: Node3D, _t: float) -> void:
			lit.set_shader_parameter("base", claw._lamp.albedo_color)})


func _dress_dance(machine: Node3D) -> void:
	var pads: Array[ShaderMaterial] = []
	var arrows: Array[ShaderMaterial] = []
	for old: StandardMaterial3D in machine._looks:
		pads.append(_lamp(old.albedo_color))
		arrows.append(_lamp(Color.WHITE))
	for i in 9:
		# A pad and its arrow come one after the other.
		machine.get_child(i * 2).material_override = pads[i]
		for bar in _meshes(machine.get_child(i * 2 + 1)):
			bar.material_override = arrows[i]
	_hover.append({"node": machine, "move": func(_it: Node3D, _t: float) -> void:
		var lit: Array = machine._lit()
		for i in 9:
			pads[i].set_shader_parameter("power", 0.75 if i in lit else 0.13)
			arrows[i].set_shader_parameter("power", 0.9 if i in lit else 0.3)})


func _dress_slot(slot: Node3D) -> void:
	# Its words go on the plate over the slot.
	slot._credits.position = Vector3(0, 1.92, 0.4)
	slot._credits.modulate = Color("c01048")
	_set_letters(slot._credits, 0.3)
	var lit := _lamp(slot._lamp.albedo_color)
	for each in _meshes(slot):
		var old := each.material_override if each.material_override else each.get_active_material(0)
		each.material_override = lit if old == slot._lamp else _look(NEON, old.albedo_color, 0.7) if old.albedo_color.v > 0.5 else _look(PAINT, old.albedo_color)
	_hover.append({"node": slot, "move": func(_it: Node3D, _t: float) -> void:
		lit.set_shader_parameter("power", clampf(slot._lamp.emission_energy_multiplier, 0.35, 1.0))})


## Everything here makes its own light, so it has to be told that the power is off.
func _follow_power(cut: Node3D, _clock: float) -> void:
	var at: Vector3 = cut._glow.global_position
	if not cut._off and not _dark:
		return
	_dark = cut._off
	for look: ShaderMaterial in _looks.values():
		look.set_shader_parameter("mains", 0.0 if _dark else 1.0)
		look.set_shader_parameter("torch", Vector4(at.x, at.y, at.z, 1.0))


func _dress_cat(cat: Node3D) -> void:
	_hide_all(cat)
	_add_part(cat._head, _name + "-parts", "cat-head")
	_add_part(cat._arm, _name + "-parts", "cat-arm")
	cat._hand.mesh = null
	cat._hand.visible = true
	# It waves with the pads to the front and comes down on them.
	_hover.append({"node": _add_part(cat._hand, _name + "-parts", "cat-paw"), "move": func(it: Node3D, _t: float) -> void:
		it.rotation.x = PI / 2.0 * (1.0 - smoothstep(0.5, 5.0, cat._height().x))})


## What gives when it is hit is only a lit hoop. The thing itself is in the model.
func _dress_bumper(piece: Piece, shown: MeshInstance3D, radius: float, height: float, color: Color) -> void:
	var hoops := ArrayMesh.new()
	for part: float in [-0.12, 0.3]:
		var hoop := TorusMesh.new()
		hoop.inner_radius = radius - 0.02
		hoop.outer_radius = radius + 0.09
		hoop.rings = 28
		hoop.ring_segments = 6
		var tool := SurfaceTool.new()
		tool.append_from(hoop, 0, Transform3D(Basis.IDENTITY, Vector3.UP * height * part))
		tool.commit(hoops)
	shown.mesh = hoops
	shown.material_override = _look(NEON, color)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.visible = true
	_add_pool(piece, Vector3(0, 0.03 - (height / 2.0 if piece.data.get("type") == "bumper" else 0.0), 0), Vector2.ONE * radius * 5.0, color, 0.35)


func _dress_taxi(taxi: Dictionary) -> void:
	var body: Node3D = taxi.body
	_hide_all(body)
	var kind := str(taxi.kind).to_lower()
	_add_part(body, _name + "-parts", kind if kind in ["taxi", "nope", "busy"] else "taxi")
	var color: Color = {"nope": Color("2fd8ff"), "busy": Color("ff4fa0")}.get(kind, Color("ffd21f"))
	_add_pool(body, Vector3(0, 0.04, 0), Vector2(7, 11), color, 0.55)
	_add_pool(body, Vector3(0, 0.05, -8), Vector2(6, 11), Color("fff0d0"), 0.7)
	_add_pool(body, Vector3(0, 0.05, 5), Vector2(5, 5), Color("ff2a3c"), 0.6)


func _dress_can(can: Node) -> void:
	if can is RigidBody3D:
		# Its own meshes come after it.
		await get_tree().process_frame
		if is_instance_valid(can):
			_hide_all(can)
			_add_part(can, _name + "-parts", "can")


func _add_pool(parent: Node3D, at: Vector3, size: Vector2, color: Color, power: float) -> void:
	var quad := PlaneMesh.new()
	quad.size = size
	Build.mesh(parent, quad, at, _made_of(LIGHT, {"pool": true, "base": color, "power": power})).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _dress_green(piece: Piece) -> void:
	for each in piece.find_children("*", "CSGBox3D", true, false):
		each.material = _look(TURF)
	for each in _meshes(piece):
		each.visible = false
	var cup: Array = piece.data.get("cup", [0, 0])
	var foot := Vector3(cup[0], piece.size(Vector3(18, 1.2, 16)).y, cup[1])
	var pole := Build.mesh(piece, Build.cylinder_mesh(0.07, 7.0), foot + Vector3.UP * 2.6, _look(NEON))
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector3 in [Vector3(0, 6.1, 0), Vector3(3.2, 5.1, 0), Vector3(0, 4.1, 0)]:
		cloth.add_vertex(foot + corner)
	Build.mesh(piece, cloth.commit(), Vector3.ZERO, _look(NEON, Color("20ff50"), 0.7)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_pool(piece, foot + Vector3.UP * 0.03, Vector2(7, 7), Color("30ff60"), 0.45)


# --- What nobody can reach --------------------------------------------------------

func _fill_the_sky() -> void:
	# Taxis that have given up on roads.
	var ways: Array = ROUTES.get(_name, [])
	for i in ways.size():
		var from: Vector3 = ways[i][0]
		var way: Vector3 = ways[i][1] - from
		var pace: float = ways[i][2]
		var turn := atan2(-way.x, -way.z)
		_hover.append({"node": _add_part(self, _name + "-parts", "flyer%d" % (1 + i % 2)), "move": func(it: Node3D, t: float) -> void:
			var sway := Vector3(sin(t * 0.4 + i) * 0.8, sin(t * 0.9 + i * 2.0) * 0.4, 0.0).rotated(Vector3.UP, turn)
			it.position = from + way.normalized() * fposmod(t * pace + i * 47.0, way.length()) + sway
			it.rotation = Vector3(0, turn, sin(t * 0.4 + i) * 0.06)})
	var homes: Array = DRONES.get(_name, [])
	for i in homes.size():
		_hover.append({"node": _add_part(self, _name + "-parts", "drone%d" % (i % 2 + 1)), "move": func(it: Node3D, t: float) -> void:
			it.position = homes[i] + Vector3(sin(t * 0.31 + i) * 3.0, sin(t * 1.3 + i) * 0.35, cos(t * 0.23 + i) * 6.0)
			it.rotation.y = sin(t * 0.27 + i) * 0.9})


func _make_rain() -> void:
	var drops := MultiMesh.new()
	drops.transform_format = MultiMesh.TRANSFORM_3D
	drops.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	drops.mesh = quad
	drops.instance_count = DROPS
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	for i in DROPS:
		drops.set_instance_transform(i, Transform3D.IDENTITY)
		drops.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf()))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = drops
	# Where it's dry it is only here to be ready for the next place, where it may not be.
	shown.visible = _name in WET_PLACES
	shown.material_override = _made_of(RAIN, {})
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	add_child(shown)
