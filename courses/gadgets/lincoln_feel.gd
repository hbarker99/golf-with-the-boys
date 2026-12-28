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
##   things          the market's stalls, crates and doors, and everything else in plain paint: see STUFF
##   many            the same for what there are many of, drawn in one go: fences, bunting, bales and trees
##   faces           the least light there is on the people who move, so their faces don't go dark in the shade. The
##                   market's shade is about 0.5 by itself
##   glare           how far the sun spreads in the haze
##   cafe            the BookStop Cafe's own entrance, instead of a flat picture with grass in front: see _build_cafe
##   bounced_light   how strong the light is that comes off the walls, the road and the sky: see BOUNCED.
##                   Corners come out darker by themselves then, so it does without `corners`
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
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0018, "fog_color": "f0c795", "corners": 2.0, "deep": 5.0, "film": true, "contrast": 1.06, "colour": 1.05, "matched": true, "cafe": true},
	"bounced": {"sun_turn": [-25, -60, 0], "sun": "ffbf7d", "sun_energy": 2.0, "soft": 1.6, "ambient": 2.6, "bounce": "ffe0c4", "bounced": 0.2,
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0018, "fog_color": "f0c795", "deep": 5.0, "film": true, "contrast": 1.06, "colour": 1.05, "matched": true, "cafe": true, "rooms": 1.0, "bounced_light": 1.65},
	"square": {"sun_turn": [-25, -60, 0], "sun": "ffbf7d", "sun_energy": 2.0, "soft": 1.6, "ambient": 2.6, "bounce": "ffe0c4", "bounced": 0.2,
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0011, "fog_color": "f0c795", "glare": 0.1, "deep": 5.0, "film": true, "contrast": 1.06, "colour": 1.05, "matched": true, "things": true, "rooms": 1.0, "bounced_light": 1.65},
	"yard": {"sun_turn": [-25, -60, 0], "sun": "ffbf7d", "sun_energy": 2.0, "soft": 1.6, "ambient": 2.6, "bounce": "ffe0c4", "bounced": 0.2,
			"sky": [1.0, 0.93, 0.86], "haze": "f6d9b4", "fog": 0.0005, "fog_color": "f0c795", "glare": 0.05, "deep": 5.0, "film": true, "contrast": 1.06, "colour": 1.05, "matched": true, "things": true, "many": true, "faces": 0.85, "rooms": 1.0, "bounced_light": 1.65},
	"night": {"sun_turn": [-26, 25, 0], "sun": "b9ccff", "sun_energy": 1.15, "soft": 0.9, "shell": 60.0, "ambient": 1.0, "bounce": "3e5284", "bounced": 0.0,
			"stars": true, "fog": 0.0016, "fog_color": "24345c", "glare": 0.1, "film": true, "contrast": 1.05, "colour": 1.05},
	# `shell` is how far behind the camera's view things still keep the sun out: the walls are a long way off.
	"chapel": {"sun_turn": [-11, 18.4, 0], "shell": 120.0, "sun": "ffcc99", "sun_energy": 2.4, "soft": 1.2, "ambient": 1.0, "bounce": "ffe0c4", "bounced": 0.0,
			"film": true, "contrast": 1.05, "colour": 1.05, "matched": true, "things": true, "many": true, "faces": 0.75, "wood": true, "bounced_light": 3.1},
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
	"Brick": ["brick", 3.0], "Slate": ["slate", 1.33],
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
## The castle's lawn and drive with real blades and pebbles, and the joust's earth with clods in it.
const TURF := """	vec2 near_ = p / 2.4;
	vec3 blades = texture(turf, near_).rgb / vec3(0.32, 0.387, 0.156);
	vec3 blades_far = texture(turf, near_.yx * 0.41 + 0.3).rgb / vec3(0.32, 0.387, 0.156);
	grass *= mix(blades, blades_far, 0.35);
"""
const PEBBLES := """	vec3 pebble = texture(gravels, near_ * 1.15).rgb / vec3(0.50, 0.453, 0.371);
	gravel *= mix(vec3(1.0), pebble, 0.85);
"""
## The lawn's own little bumps, which the pebbles and blades take the place of.
const BUMPS := """	vec2 tip = vec2(smoothly(p * 9.0) - smoothly(p * 9.0 + vec2(1.5, 0.0)), smoothly(p * 9.0) - smoothly(p * 9.0 + vec2(0.0, 1.5)));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tip.x, 0.0, tip.y, 0.0)).xyz * 0.55 * clear);
"""
const RELIEF := """	{
		vec3 g = texture(turf_slope, near_).rgb;
		vec3 s = texture(gravels_slope, near_ * 1.15).rgb;
		vec2 slope = clamp(mix((g.rg * 2.0 - 1.0) * 0.9, (s.rg * 2.0 - 1.0) * 2.2, path), vec2(-1.2), vec2(1.2));
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
		AO = mix(0.55 + 0.45 * smoothstep(0.1, 0.6, g.b), 0.6 + 0.4 * smoothstep(0.05, 0.4, s.b), path);
		AO_LIGHT_AFFECT = 0.4;
	}
"""
const CLODS := """	{
		vec2 on_ = p / 3.3;
		vec2 wide_ = p.yx / 9.0;
		ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.3, 0.59, 0.11))) * vec3(1.1, 1.0, 0.86), 0.35);
		ALBEDO *= mix(1.0, texture(gravels, on_).g / 0.453, 0.45) * mix(1.0, texture(gravels, wide_).g / 0.453, 0.25);
		vec2 s = (texture(gravels_slope, on_).rg * 2.0 - 1.0) * 2.4;
		s = clamp(s, vec2(-1.2), vec2(1.2));
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(s.x, 0.0, s.y, 0.0)).xyz);
	}
"""
const GROUNDS := """uniform sampler2D turf : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_slope : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravels : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravels_slope : filter_linear_mipmap_anisotropic, repeat_enable;
"""
## A clear night with a full moon, and some thin cloud that catches its light.
const STARS := """
shader_type sky;
uniform vec3 moon = vec3(0.0, 0.5, 0.8);
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
float cloudy(vec2 p) {
	float sum = 0.0;
	float part = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += part * smoothly(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.7;
		part *= 0.5;
	}
	return sum;
}
float star(vec2 p, float share) {
	vec2 cell = floor(p);
	if (some(cell) > share) { return 0.0; }
	vec2 at = vec2(some(cell + 11.0), some(cell + 29.0)) * 0.6 + 0.2;
	float bright = pow(some(cell + 47.0), 3.0) * 0.9 + 0.1;
	return bright * smoothstep(0.16, 0.0, length(fract(p) - at) * (1.5 - bright * 0.6));
}
void sky() {
	vec3 way = normalize(EYEDIR);
	vec3 m = normalize(moon);
	float near = max(dot(way, m), 0.0);
	float up = max(way.y, 0.0);
	vec3 all = mix(vec3(0.135, 0.185, 0.33), vec3(0.022, 0.036, 0.095), pow(up, 0.45));
	all += vec3(0.16, 0.21, 0.33) * pow(near, 7.0) * 0.55;
	if (!AT_CUBEMAP_PASS && way.y > 0.0) {
		vec3 a = abs(way);
		vec2 on = a.y > a.x && a.y > a.z ? way.xz / a.y : a.x > a.z ? way.yz / a.x + 5.0 : way.xy / a.z + 9.0;
		float stars = star(on * 46.0, 0.22) + star(on * 95.0 + 31.0, 0.18) * 0.5;
		vec2 p = way.xz / (way.y + 0.16);
		float cloud = smoothstep(0.42, 0.82, cloudy(p * vec2(0.9, 1.7) + vec2(TIME * 0.004, 0.0)));
		cloud *= smoothstep(0.0, 0.14, way.y);
		all += vec3(0.85, 0.92, 1.0) * stars * smoothstep(0.02, 0.25, way.y) * (1.0 - cloud) * (1.0 - 0.8 * pow(near, 30.0));
		float disc = smoothstep(0.99936, 0.99952, near);
		vec3 face = vec3(1.0, 0.97, 0.88) * (0.86 + 0.24 * smoothly((way.xy - m.xy) * 95.0 + 40.0) - 0.16 * smoothly((way.xy - m.xy) * 40.0 + 9.0));
		all = mix(all, face * 1.25, disc);
		vec3 lit = vec3(0.10, 0.14, 0.25) + vec3(0.62, 0.70, 0.86) * pow(near, 14.0) + vec3(0.10, 0.13, 0.20) * pow(near, 2.0);
		all = mix(all, lit, cloud * mix(0.62, 0.42, disc));
		all += vec3(0.75, 0.80, 0.92) * (pow(near, 420.0) * 0.45 + pow(near, 60.0) * 0.12);
	}
	COLOR = all;
}
"""
## The chapel's stalls and floor as varnished pine, and lime on its walls that isn't quite flat. The grain runs up what
## stands, and along rails and boards. Added to the end of chapel_room.gd's own code.
const PINE := """
	vec3 out_ = normalize(cross(dFdy(stood), dFdx(stood)));
	float round_ = length(stood.xz);
	float round_at = atan(stood.x, stood.z) * round_;
	vec2 on_ = vec2(UV.y * UV2.y, UV.x);
	if (stood.z > -3.0 && UV2.x > -0.05) {
		bool level = abs(out_.y) > 0.7;
		bool beside = !level && abs(dot(normalize(out_.xz + 0.0001), stood.xz / round_)) < 0.5;
		on_ = level ? vec2(round_at, round_) : beside ? vec2(stood.y, round_ + floor(round_at / 2.0) * 0.37) : UV2.y < 1.0 ? vec2(round_at, stood.y + round_) : vec2(stood.y, round_at);
	}
	float board_ = UV2.x < -0.05 ? floor(UV.x / -UV2.x) : floor(on_.y / 1.1);
	on_ = vec2(on_.x / 5.0 + board_ * 0.37, on_.y / 1.6 + board_ * 0.413);
	vec3 grain_ = texture(pine, on_).rgb / 0.392;
	ALBEDO = pow(ALBEDO, vec3(1.25)) * vec3(0.80, 0.70, 0.57) * pow(grain_, vec3(1.15));
	ROUGHNESS = 0.574;
}
"""
const FLOORED := """
	vec2 on_ = vec2(UV.x / 5.0 + own * 7.3, (fract(line) * 0.62 + floor(line) * 0.71 + floor(along) * 0.29) / 1.6);
	ALBEDO *= pow(texture(pine, on_).rgb / 0.392, vec3(1.3)) * 0.92;
	// Trodden dull in places.
	ROUGHNESS = mix(0.40, 0.62, smoothly(vec2(UV.x * 0.3, line * 0.25)) * 0.7 + 0.14);
}
"""
const LIMED := """
	vec3 out_ = normalize(cross(dFdy(stood), dFdx(stood)));
	vec3 side_ = abs(out_.y) > 0.7 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), out_));
	vec3 up_ = cross(out_, side_);
	vec2 on_ = vec2(dot(stood, side_), dot(stood, up_)) / 7.0;
	vec2 rise_ = texture(lime_slope, on_).rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4((side_ * rise_.x + up_ * rise_.y) * 2.2, 0.0)).xyz);
	ALBEDO *= texture(lime, on_).rgb / vec3(0.924, 0.918, 0.902) * vec3(1.0, 0.975, 0.93);
}
"""
const WOODS := """uniform sampler2D pine : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lime : filter_linear_mipmap, repeat_enable;
uniform sampler2D lime_slope : filter_linear_mipmap, repeat_enable;
varying vec3 stood;
void vertex() {
	stood = VERTEX;
}
void fragment() {"""
## Things in plain paint or painted at their corners. On the market, brown is wood with a grain, what's over 1.9 up on
## a stall is an awning that the sun shines through, with a wavy edge, and what's rounded is for sale and shines a bit.
const STUFF := """
shader_type spatial;
render_mode CULL;
uniform sampler2D paintwork : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint = vec3(1.0);
uniform bool corners = false;
uniform float rough = 0.85;
// 0 for anything, 1 for what's made of planks, 2 for a stall.
uniform int kind = 0;
varying vec3 own;
varying vec3 facing;
float dice(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float blotch(vec2 p) {
	vec2 at = floor(p);
	vec2 on = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(dice(at), dice(at + vec2(1.0, 0.0)), on.x), mix(dice(at + vec2(0.0, 1.0)), dice(at + vec2(1.0, 1.0)), on.x), on.y);
}
void vertex() {
	own = VERTEX;
	facing = NORMAL;
}
void fragment() {
	vec3 color = corners ? COLOR.rgb : paint;
	vec3 out_way = abs(normalize(facing));
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	if (kind > 0) {
		SPECULAR = 0.35;
		bool flat_ = max(out_way.x, max(out_way.y, out_way.z)) > 0.98;
		if (kind == 2 && own.y > 1.9 && (abs(own.z) > 0.9 || own.y > 2.27)) {
			if (out_way.z > 0.9 && own.y < 2.1) {
				float across = fract((own.x + 1.88) / 0.376) * 2.0 - 1.0;
				if (own.y < 1.985 + 0.10 * (1.0 - sqrt(max(0.0, 1.0 - across * across)))) {
					discard;
				}
			}
			// Cloth: threads close by, a little sag between the poles, and weather on it.
			float near = 1.0 - smoothstep(0.004, 0.02, fwidth(own.x) + fwidth(own.z));
			vec2 thread = sin(vec2(own.x, own.z + own.y) * 700.0);
			color *= 1.0 + 0.05 * thread.x * thread.y * near;
			color *= 0.82 + 0.3 * texture(paintwork, own.xz * 0.21 + own.y * 0.1).r;
			color *= mix(0.86, 1.0, smoothstep(1.97, 2.25, own.y));
			BACKLIGHT = color * 0.55;
			ROUGHNESS = 0.95;
			SPECULAR = 0.15;
		} else if (flat_ && color.r > color.g * 1.25 && color.g > color.b * 1.2 && color.g > color.r * 0.5) {
			vec2 on = out_way.y > 0.9 ? own.zx : out_way.x > 0.9 ? own.zy : own.xy;
			if (kind == 1 && out_way.y < 0.9 && UPRIGHT < 0.5) {
				on = on.yx;
			}
			// Lines of three widths, long the way the plank goes. They blur into one colour far off.
			vec2 thin = fwidth(on);
			float grain = 0.5;
			for (int i = 0; i < 3; i++) {
				vec2 size = vec2(14.0, 0.7) * exp2(float(i) * 1.3);
				grain += (blotch(on * size + color.rg * 90.0) - 0.5) * (0.75 - 0.15 * float(i)) * (1.0 - smoothstep(0.3, 1.0, thin.x * size.x));
			}
			grain = clamp(grain, 0.0, 1.0);
			color *= mix(0.66, 1.3, grain);
			ROUGHNESS = mix(0.9, 0.62, grain);
		} else if (!flat_ && kind == 2) {
			color *= 0.86 + 0.28 * texture(paintwork, own.xy * 1.7 + own.z).r;
			ROUGHNESS = 0.48;
			SPECULAR = 0.5;
		}
	}
	ALBEDO = color;
}
"""
## Light that has come off something else first. generators/bake.py followed it round the street and wrote down,
## for a grid of places 1.6 apart, how much comes from where: lincoln-light.webp. That grid follows the hill down.
## lincoln-mirror.webp is what the street looks like from 20 places along it, and how far off everything is (its
## see-through part), so that glass and paint show what's really across the road.
## These two built-ins take real amounts of light, not the colours you see: hence the squares and powers.
const BOUNCED := """
uniform sampler3D light_much : filter_linear, repeat_disable;
uniform sampler3D light_way : filter_linear, repeat_disable;
uniform sampler2D light_low : filter_linear, repeat_disable;
uniform vec3 light_from;
uniform vec3 light_size;
uniform float light_step;
uniform float bounced_light = 1.0;
uniform sampler2DArray street_seen : filter_linear_mipmap, repeat_disable;
uniform vec3 seen_from[20];
vec3 light_place(vec3 at) {
	float along = ((at.z - light_from.z) / light_step + 0.5) / light_size.z;
	float low = textureLod(light_low, vec2(along, 0.5), 0.0).r;
	return vec3(((at.x - light_from.x) / light_step + 0.5) / light_size.x, ((at.y - low - light_from.y) / light_step + 0.5) / light_size.y, along);
}
// What falls on a place that faces one way. Which way it comes from is kept once for all colours.
vec3 light_at(vec3 at, vec3 out_way) {
	vec3 place = light_place(at + out_way * light_step * 0.8);
	vec3 much = textureLod(light_much, place, 0.0).rgb;
	much *= much * bounced_light;
	return much * max(0.12, 1.0 + dot(textureLod(light_way, place, 0.0).rgb * 4.0 - 2.0, out_way));
}
vec2 seen_uv(vec3 way) {
	way = normalize(way);
	return vec2(atan(way.x, -way.z) / TAU + 0.5, acos(clamp(way.y, -1.0, 1.0)) / PI);
}
vec3 seen_at(float place, vec3 at, vec3 way, float lod) {
	vec3 from = at - seen_from[int(place)];
	float far = 9.0;
	for (int i = 0; i < 3; i++) {
		vec3 there = from + way * far;
		float near = max(textureLod(street_seen, vec3(seen_uv(there), place), 1.0).a, 0.012);
		far = clamp(far + (12.0 / near - 12.0 - length(there)) * 0.8, 0.3, 600.0);
	}
	return textureLod(street_seen, vec3(seen_uv(from + way * far), place), lod).rgb;
}
// What's in a mirror at a place, in the colours you see.
vec3 seen_in(vec3 at, vec3 way, float lod) {
	float along = clamp((at.z - seen_from[0].z) / 21.0, 0.0, 18.999);
	float place = floor(along);
	float part = smoothstep(0.35, 0.65, along - place);
	vec3 seen = part < 1.0 ? seen_at(place, at, way, lod) : vec3(0.0);
	return part > 0.0 ? mix(seen, seen_at(place + 1.0, at, way, lod), part) : seen;
}
// The same for things that are only a bit shiny, where it doesn't have to be in quite the right place.
vec3 seen_roughly(vec3 at, vec3 way, float lod) {
	float along = clamp((at.z - seen_from[0].z) / 21.0, 0.0, 18.999);
	float place = floor(along);
	float part = smoothstep(0.44, 0.56, along - place);
	vec3 there = at + way * 8.0;
	vec3 seen = part < 1.0 ? textureLod(street_seen, vec3(seen_uv(there - seen_from[int(place)]), place), lod).rgb : vec3(0.0);
	return part > 0.0 ? mix(seen, textureLod(street_seen, vec3(seen_uv(there - seen_from[int(place) + 1]), place + 1.0), lod).rgb, part) : seen;
}
"""
const BOUNCES := """
	{
		vec3 at_ = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 out_ = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 on_it = light_at(at_, out_);
		vec3 off_it = on_it;
		float gloss = smoothstep(0.62, 0.4, ROUGHNESS);
		if (gloss > 0.02) {
			// Less of the blue than there is, or the road looks painted.
			vec3 seen_ = seen_roughly(at_, reflect(normalize(at_ - CAMERA_POSITION_WORLD), out_), ROUGHNESS * 7.0);
			seen_ *= seen_ * 2.0;
			off_it = mix(off_it, mix(vec3(dot(seen_, vec3(0.3, 0.59, 0.11))) * vec3(1.06, 1.0, 0.9), seen_, 0.4), gloss);
		}
		IRRADIANCE = vec4(on_it, 1.0);
		RADIANCE = vec4(off_it, 1.0);
	}
}
"""
## Glass is flatter than it was, now that there's something to see in it.
const TRUE_MIRROR := """vec4 mirrored(vec3 looking, vec3 out_of, vec3 at) {
	vec3 wavy = vec3(smoothly(at * 0.9), smoothly(at * 0.9 + 17.0), smoothly(at * 0.9 + 41.0)) - 0.5;
	vec3 back = reflect(looking, normalize(out_of + wavy * 0.035));
	return vec4(seen_in(at, back, 0.0) * 1.37, 0.2 + 0.8 * pow(1.0 - clamp(-dot(looking, out_of), 0.0, 1.0), 3.0));
}
"""
## Where feet and tyres have polished the tops of the setts.
const POLISHED := """	float polish = hard * (1.0 - path) * (1.0 - kerb) * (1.0 - joint) * smoothstep(0.3, 0.6, smoothly(p * 0.5 + 5.0)) * mix(0.3, 1.0, sett.w);
	ROUGHNESS = mix(ROUGHNESS, 0.34, polish);
	SPECULAR = mix(SPECULAR, 0.8, polish);
}
"""
## The end wall of the Norman House, from its corner: along it, and out into the street.
const CAFE_CORNER := Vector3(8.48, -6.56, 42.88)
const CAFE_ALONG := Vector3(0.9927, 0.0, 0.1203)
const CAFE_OUT := Vector3(-0.1203, 0.0, 0.9927)
const KNOBS := [Vector2(2.29, 2.04), Vector2(3.9, 1.64), Vector2(5.04, 1.91), Vector2(6.72, 1.65)]
## A board with things written on it, from lincoln-cafe.webp.
const PRINTED := """
shader_type spatial;
uniform sampler2D board : filter_linear_mipmap_anisotropic, repeat_disable;
void fragment() {
	ALBEDO = texture(board, UV).rgb * COLOR.rgb;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
"""
## Parts of the code above for a street that runs another way, with another number of views.
const ALONG := "(at.z - seen_from[0].z) / 21.0, 0.0, 18.999"
## Materials with these are moved by the gadget that made them, all the time, so they mustn't be swapped for a copy.
const MOVED := ["uniform float stride", "uniform float hit", "uniform float clock"]
const AIR := ["ambient_light_energy", "ambient_light_color", "ambient_light_sky_contribution", "sky", "fog_enabled", "fog_light_color",
		"fog_density", "fog_sky_affect", "fog_sun_scatter", "ssao_enabled", "ssao_radius", "ssao_intensity", "ssao_power", "ssao_light_affect",
		"tonemap_mode", "tonemap_exposure", "tonemap_white", "adjustment_contrast", "adjustment_saturation"]
const SUN := ["rotation_degrees", "light_color", "light_energy", "light_specular", "shadow_blur", "directional_shadow_pancake_size"]
const VIEW := ["sun_way", "sun_color", "shade", "haze"]
## How high the light hangs in a lamp, in real metres.
const LAMP := 3.45

var _course: Course
var _look := "off"
## Whether it was taken off because the hole went out of sight.
var _hidden := false
## Whether the surfaces wear the look already, and only the light is still to come.
var _dressed_early := false
var _lanterns: Array = []
var _shapes := ""
## Which light: the name that its files in textures/ begin with.
var _light := "lincoln"
var _air: Environment
var _sun: DirectionalLight3D
var _before := {}
var _sun_before := {}
## What wore something else: [the thing, which surface or -1 for all of it, what it wore].
var _dressed: Array[Array] = []
var _copies := {}
## Materials that kept their place and got other code: [the material, the code it had].
var _reshaded: Array[Array] = []
## What had a piece taken out for the cafe, and its whole shape.
var _cut := {}
## Kept between holes, like the street's own.
static var _pictures := {}
var _added: Array[Node] = []
var _view: Node


func setup(piece: Piece) -> void:
	_course = piece.course
	_look = str(piece.data.get("look", "off"))
	_shapes = str(piece.data.get("shapes", ""))
	_light = str(piece.data.get("light", "lincoln"))
	_lanterns = piece.data.get("lanterns", [])


func _ready() -> void:
	# After the game's own light, and after lincoln_view.gd has put its sky over that.
	if _look == "off":
		return
	if _course.process_mode != PROCESS_MODE_DISABLED:
		wear.call_deferred(_look)
	elif not LOOKS.get(_look, {}).has("cafe"):
		# Put together while a ride is still on the hole before. That one keeps its light for now.
		_dressed_early = true
		_dress.call_deferred(LOOKS.get(_look, {}))


## The game has just set its own light again, over whatever was there.
func lit() -> void:
	if _look == "off":
		return
	if not _before.is_empty():
		_before.clear()
		_sun_before.clear()
		_dressed_early = true
	wear.call_deferred(_look)


## On the ride to the next hole this one is hidden halfway, and the next one shows. That one has light of its own.
func _notification(what: int) -> void:
	if what != NOTIFICATION_VISIBILITY_CHANGED or not is_inside_tree():
		return
	if not is_visible_in_tree() and not _before.is_empty():
		take_off()
		_hidden = true
	elif is_visible_in_tree() and (_hidden or _dressed_early):
		_hidden = false
		wear.call_deferred(_look)


func _exit_tree() -> void:
	take_off()


func wear(called: String) -> void:
	var only_light := _dressed_early and called == _look
	_dressed_early = false
	if not only_light:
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
	if only_light:
		return
	if look.has("cafe"):
		_build_cafe(look)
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
	for each in _reshaded:
		each[0].shader = each[1]
	_reshaded.clear()
	for shape: Variant in _cut:
		if is_instance_valid(shape):
			_swap(shape, _cut[shape])
	_cut.clear()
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
	_sun.directional_shadow_pancake_size = look.get("shell", _sun.directional_shadow_pancake_size)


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
		_air.fog_sun_scatter = look.get("glare", 0.25)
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
	if look.has("stars"):
		var night := ShaderMaterial.new()
		night.shader = _code(STARS)
		night.set_shader_parameter("moon", _sun.global_basis.z)
		var dark := Sky.new()
		dark.radiance_size = Sky.RADIANCE_SIZE_32
		dark.sky_material = night
		_air.sky = dark
	if not look.has("sky"):
		return
	var way := _sun.global_basis.z
	var tint := Vector3(look.sky[0], look.sky[1], look.sky[2])
	for each in _course.find_children("*", "Node3D", true, false):
		if "KEPT" in each and "SKY" in each:
			_view = each
	if _view == null:
		return
	if not _air.sky.sky_material is ShaderMaterial:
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
		if shape in _added or shape.is_queued_for_deletion():
			continue
		if look.has("cafe") and shape.mesh is ArrayMesh and (shape.global_transform * shape.get_aabb()).intersects(_cafe_box()):
			_make_room(shape)
		if shape.material_override:
			var other := _copy(shape.material_override, look) if not look.has("things") or shape.material_override is ShaderMaterial else _stuff(shape, shape.material_override, look)
			if other:
				_dressed.append([shape, -1, shape.material_override])
				shape.material_override = other
			continue
		if shape.mesh == null:
			continue
		for i in shape.mesh.get_surface_count():
			var other := _copy(shape.get_active_material(i), look) if not look.has("things") or shape.get_active_material(i) is ShaderMaterial else _stuff(shape, shape.get_active_material(i), look)
			if other:
				_dressed.append([shape, i, shape.get_surface_override_material(i)])
				shape.set_surface_override_material(i, other)
	if look.has("many"):
		for shape: MultiMeshInstance3D in _course.find_children("*", "MultiMeshInstance3D", true, false):
			if shape.multimesh == null or shape.multimesh.mesh == null or shape.multimesh.mesh.get_surface_count() != 1:
				continue
			var worn := shape.material_override if shape.material_override else shape.multimesh.mesh.surface_get_material(0)
			var other := _copy(worn, look) if worn is ShaderMaterial else _stuff(shape, worn, look)
			if other:
				_dressed.append([shape, -1, shape.material_override])
				shape.material_override = other
	if look.has("matched"):
		_paint_things(look)
	_hang_lanterns()


## The same paint with this look's light on it, for a plain thing. Null for what glows, is see-through or has a picture.
func _stuff(shape: GeometryInstance3D, from: Material, look: Dictionary) -> ShaderMaterial:
	var plain := from as StandardMaterial3D
	if plain == null or not _bake() or plain.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or plain.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED \
			or plain.emission_enabled or plain.albedo_texture or plain.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or shape.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return null
	var kind := 0
	var upright := 1.0
	var on := shape.get_parent()
	while on and on != _course:
		if on.has_method("_crate") and on.has_method("_on_knock"):
			kind = 1 if shape.get_parent() is RigidBody3D else 2
			upright = 0.0 if kind == 1 else 1.0
		elif on.has_method("_build_doors"):
			kind = 1
		on = on.get_parent()
	var key := [plain, kind]
	if _copies.has(key):
		return _copies[key]
	var made := ShaderMaterial.new()
	made.shader = _code(_bouncing(STUFF.replace("UPRIGHT", str(upright)).replace("CULL", "cull_disabled" if plain.cull_mode == BaseMaterial3D.CULL_DISABLED else "cull_back")))
	made.set_shader_parameter("paintwork", _picture("paintwork"))
	var paint := plain.albedo_color
	made.set_shader_parameter("paint", Vector3(paint.r, paint.g, paint.b))
	made.set_shader_parameter("corners", plain.vertex_color_use_as_albedo)
	made.set_shader_parameter("rough", plain.roughness)
	made.set_shader_parameter("kind", kind)
	_lay_light(made, look.bounced_light)
	_copies[key] = made
	return made


## The lamps, benches, posts and bins.
func _paint_things(look: Dictionary) -> void:
	var coat := _painted(PAINTED, look)
	for shape: MultiMeshInstance3D in _course.find_children("*", "MultiMeshInstance3D", true, false):
		if shape.material_override or shape.multimesh == null or shape.multimesh.mesh == null or not shape.get_parent().has_method("_furnish"):
			continue
		var plain := shape.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		if plain and plain.vertex_color_use_as_albedo and shape.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			_dressed.append([shape, -1, null])
			shape.material_override = coat


func _painted(code: String, look: Dictionary, stony := "0.0") -> ShaderMaterial:
	var made := ShaderMaterial.new()
	code = _wearing(code, stony)
	if look.has("bounced_light") and _bake():
		code = _bouncing(code)
		_lay_light(made, look.bounced_light)
	made.shader = _code(code)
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
	for each: String in MOVED:
		if each in plain.shader.code:
			if look.has("bounced_light") and _bake() and not "light_place(" in plain.shader.code:
				_reshaded.append([plain, plain.shader])
				# Cloth, so less shine than usual, or all that light makes it look like leather.
				var made := _bouncing(plain.shader.code.replace("ROUGHNESS = 0.85;", "ROUGHNESS = 0.85;\n\tSPECULAR = 0.12;"))
				if look.has("faces"):
					made = made.replace("vec3 on_it = light_at(at_, out_);", "vec3 on_it = light_at(at_, out_);\n\t\ton_it += max(0.0, %f - dot(on_it, vec3(0.3, 0.59, 0.11))) * vec3(1.05, 1.0, 0.89);" % look.faces)
				plain.shader = _code(made)
				_lay_light(plain, look.bounced_light)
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
		elif look.has("many") and "vec3 gravel = " in code and _picture("grass"):
			code = code.replace("	grass *= mix(1.0, 0.78 + 0.44 * smoothly(p * vec2(23.0, 15.0)), clear * 0.8);\n", TURF) \
					.replace("	gravel *= mix(1.0, 0.92 + 0.16 * stones, clear);\n", PEBBLES) \
					.replace(BUMPS, RELIEF) \
					.replace("varying vec3 here;", GROUNDS + "varying vec3 here;")
		elif look.has("many") and "// Hoof prints" in code and _picture("gravel"):
			var close := code.rfind("}")
			code = code.substr(0, close).replace("varying vec3 here;", GROUNDS + "varying vec3 here;") + CLODS + "}\n"
		elif "uniform int glass" in code and int(plain.get_shader_parameter("glass")) == 0 and float(plain.get_shader_parameter("bumps")) == 0.0 and _picture("paintwork"):
			var end := code.rfind("}")
			code = _wearing(code.substr(0, end) + "WORN\n}\n", "1.0").replace("void fragment() {", "uniform sampler2D paintwork : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D limestone : filter_linear_mipmap_anisotropic, repeat_enable;\nvoid fragment() {")
	if look.has("wood") and _picture("wood"):
		var end := code.rfind("}")
		if "float bevel = " in code:
			code = code.substr(0, end).replace("void fragment() {", WOODS) + PINE
		elif "float board = some(" in code:
			code = code.substr(0, end).replace("void fragment() {", WOODS) + FLOORED
		elif "float worn = smoothly(at * 0.22)" in code:
			code = code.substr(0, end).replace("void fragment() {", WOODS) + LIMED
		elif "vec3(0.80, 0.88, 0.95), vec3(1.0, 0.98, 0.93)" in code:   # the sky behind the windows
			code = code.replace("vec3(0.80, 0.88, 0.95), vec3(1.0, 0.98, 0.93)", "vec3(1.7, 1.45, 1.1), vec3(1.5, 1.42, 1.3)")
	if look.has("bounced_light") and _bake():
		code = _bouncing(code)
		if look.has("wood") and "float bevel = " in code:
			# So dull that what it mirrors can't be seen.
			code = code.replace("if (gloss > 0.02) {", "if (false) {")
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
		if look.has("cafe") and "vec4 here = texture(paint" in code:
			made.set_shader_parameter("paint", _paved(made))
		if "uniform sampler2D turf " in code:
			made.set_shader_parameter("turf", _picture("grass"))
			made.set_shader_parameter("turf_slope", _picture("grass-slope"))
			made.set_shader_parameter("gravels", _picture("gravel"))
			made.set_shader_parameter("gravels_slope", _picture("gravel-slope"))
		if "uniform sampler2D pine " in code:
			made.set_shader_parameter("pine", _picture("wood"))
			made.set_shader_parameter("lime", _picture("render"))
			made.set_shader_parameter("lime_slope", _picture("render-slope"))
		# The yard's ground costs the most of anything in it, so it's drawn last, and only where nothing stands on it.
		# The joust's earth lies over the lawn.
		if "uniform sampler2D turf " in code:
			made.render_priority = 1 if "// Hoof prints" in code else 2
		# The chapel's walls and floors cost the most there, and the stalls and the people hide a lot of both.
		if "uniform sampler2D pine " in code:
			made.render_priority = 2 if "float worn = smoothly(at * 0.22)" in code else 1 if "float board = some(" in code else 0
		if look.has("matched"):
			made.set_shader_parameter("paintwork", _picture("paintwork"))
			made.set_shader_parameter("limestone", _picture("limestone-dressed"))
			made.set_shader_parameter("paving", _picture("paving"))
			made.set_shader_parameter("paving_relief", _picture("paving-height"))
		made.set_shader_parameter("wet", look.get("wet", 0.0))
		made.set_shader_parameter("rooms", look.get("rooms", 1.0))
		if look.has("bounced_light"):
			_lay_light(made, look.bounced_light)
		if look.has("sky"):
			made.set_shader_parameter("above", Vector3(look.sky[0], look.sky[1], look.sky[2]))
	_copies[key] = made
	return made


## Code for a material that takes its light from the grid and its shine from the street.
func _bouncing(code: String) -> String:
	if "unshaded" in code or not "void fragment() {" in code:
		return code
	var from := code.find("vec4 mirrored(")
	if from > 0:
		code = code.substr(0, from) + TRUE_MIRROR + code.substr(code.find("\n}\n", from) + 3)
		from = code.find("vec4 mirrored(")
	else:
		from = code.find("void fragment() {")
	if "float cushion(" in code:
		code = code.substr(0, code.rfind("}")) + POLISHED
		from = code.find("void fragment() {")
	var made: Dictionary = _pictures[_light + " light"]
	var views: int = made.seen_from.size()
	var bounced := BOUNCED.replace("seen_from[20]", "seen_from[%d]" % views)
	if made.has("way"):
		var way: Vector3 = made.way
		bounced = bounced.replace(ALONG, "dot(at - seen_from[0], vec3(%f, %f, %f)), 0.0, %f" % [way.x, way.y, way.z, views - 1.001])
	if made.flat:
		bounced = bounced.replace("textureLod(light_low, vec2(along, 0.5), 0.0).r", "0.0")
	code = code.insert(from, bounced)
	return code.substr(0, code.rfind("}")) + BOUNCES


func _lay_light(on: ShaderMaterial, strength: float) -> void:
	var made: Dictionary = _pictures[_light + " light"]
	for key: String in made:
		if key in ["way", "flat"]:
			continue
		on.set_shader_parameter(key, made[key])
	on.set_shader_parameter("bounced_light", strength)


## Reads the grid of light and the views, once. False if they aren't there.
func _bake() -> bool:
	if _pictures.has(_light + " light"):
		return not _pictures[_light + " light"].is_empty()
	var folder := _course.gadget_folder.path_join("../textures").simplify_path()
	var made := {}
	_pictures[_light + " light"] = made
	for file in [_light + "-light.json", _light + "-light.webp", _light + "-mirror.webp"]:
		if not FileAccess.file_exists(folder.path_join(file)):
			return false
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(_light + "-light.json")))
	var sheet := Image.load_from_file(folder.path_join(_light + "-light.webp"))
	sheet.convert(Image.FORMAT_RGB8)
	var size := Vector3i(int(about.n[0]), int(about.n[1]), int(about.n[2]))
	var keys := ["light_much", "light_way"]
	for which in 2:
		# The sheet has a column for each height; a picture in space wants a sheet for each step along the street.
		var part := sheet.get_region(Rect2i(0, which * size.z, size.x * size.y, size.z))
		var bytes := part.get_data()
		var layers: Array[Image] = []
		for z in size.z:
			layers.append(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGB8, bytes.slice(z * size.x * size.y * 3, (z + 1) * size.x * size.y * 3)))
		var space := ImageTexture3D.new()
		space.create(Image.FORMAT_RGB8, size.x, size.y, size.z, false, layers)
		made[keys[which]] = space
	var low := Image.create_empty(size.z, 1, false, Image.FORMAT_RF)
	for z in size.z:
		low.set_pixel(z, 0, Color(about.h[z], 0, 0))
	made.light_low = ImageTexture.create_from_image(low)
	made.flat = about.h.max() == 0.0 and about.h.min() == 0.0
	made.light_from = Vector3(about.x0, about.low, about.z0)
	made.light_size = Vector3(size)
	made.light_step = float(about.step)
	var views := Image.load_from_file(folder.path_join(_light + "-mirror.webp"))
	views.convert(Image.FORMAT_RGBA8)
	var shown: Array[Image] = []
	var places := PackedVector3Array()
	for i in about.places.size():
		var view := views.get_region(Rect2i(i % 4 * 1024, i / 4 * 512, 1024, 512))
		view.generate_mipmaps()
		shown.append(view)
		places.append(Vector3(about.places[i][0], about.places[i][1], about.places[i][2]))
	var seen := Texture2DArray.new()
	seen.create_from_images(shown)
	made.street_seen = seen
	made.seen_from = places
	if about.has("way"):   # along which the views lie, one for each time its own length
		made.way = Vector3(about.way[0], about.way[1], about.way[2])
	return true


## Lanterns on chains: where the flame is, and how far the chain goes up. What they light is in the bounced light.
func _hang_lanterns() -> void:
	if _lanterns.is_empty():
		return
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("1c1917")
	iron.roughness = 0.6
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.9, 1.4, 0.75)
	for each: Array in _lanterns:
		var parts := Node3D.new()
		parts.position = Vector3(each[0], each[1], each[2])
		parts.rotation.y = 0.4
		add_child(parts)
		_added.append(parts)
		_lantern_part(parts, _tapered(0.0, 0.34, 0.3), iron, Vector3(0, 0.55, 0))
		_lantern_part(parts, _tapered(0.3, 0.24, 0.08), iron, Vector3(0, -0.42, 0))
		_lantern_part(parts, _tapered(0.26, 0.2, 0.76), glow, Vector3.ZERO, true)
		for i in 4:
			_lantern_part(parts, _tapered(0.03, 0.03, 0.8), iron, Vector3(0.21, 0, 0).rotated(Vector3.UP, i * PI / 2 + PI / 4))
		var up := maxf(float(each[3]) - 0.65, 0.05)
		_lantern_part(parts, _tapered(0.025, 0.025, up), iron, Vector3(0, 0.65 + up / 2, 0))


func _tapered(top: float, bottom: float, tall: float) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.top_radius = top
	made.bottom_radius = bottom
	made.height = tall
	made.radial_segments = 4
	made.rings = 1
	return made


func _lantern_part(on: Node3D, mesh: Mesh, look: Material, at: Vector3, bright := false) -> void:
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.material_override = look
	shown.position = at
	if bright:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(shown)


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


## Where the cafe is, to find what's in the way.
func _cafe_box() -> AABB:
	return AABB(_at_cafe(1.05, -1.6, -1.5), Vector3.ZERO).expand(_at_cafe(6.95, 2.25, 0.12)).expand(_at_cafe(1.05, 2.25, 0.12)).expand(_at_cafe(6.95, -1.6, -1.5))


func _at_cafe(along: float, up: float, out: float) -> Vector3:
	return CAFE_CORNER + (CAFE_ALONG * along + Vector3.UP * up + CAFE_OUT * out) * 1.6


## Whether a place is where the old entrance was: the opening, or the board over it.
static func _in_the_way(at: Vector3) -> bool:
	var off := at - CAFE_CORNER
	var on := Vector3(off.dot(CAFE_ALONG), off.y, off.dot(CAFE_OUT)) / 1.6
	return (on.x > 1.285 and on.x < 3.815 and on.y > -1.6 and on.y < 1.13 and on.z > -1.5 and on.z < 0.001) \
			or (on.x > 1.05 and on.x < 3.93 and on.y > 1.0 and on.y < 1.44 and on.z > 0.012 and on.z < 0.12)


## Whether a triangle is part of one of the plain knobs that the flower baskets hang in place of. They go a little way
## into the wall, whose own triangles are much bigger, so all three corners have to be there.
static func _of_a_knob(corners: Array[Vector3]) -> bool:
	return KNOBS.any(func(knob: Vector2) -> bool:
		return corners.all(func(at: Vector3) -> bool:
			var off := at - CAFE_CORNER
			return absf(off.dot(CAFE_OUT)) < 0.11 and Vector2(off.dot(CAFE_ALONG), off.y).distance_to(knob * 1.6) < 0.3))


## Takes the old cafe entrance, and the grass that grew in it, out of a shape. It's done once, to the shape. In its
## material, every dot of the street would have to work out whether it's there.
func _make_room(shape: MeshInstance3D) -> void:
	var whole := shape.mesh as ArrayMesh
	var made := ArrayMesh.new()
	var changed := false
	for i in whole.get_surface_count():
		if whole.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return
		var look := shape.get_active_material(i) as ShaderMaterial
		var arrays := whole.surface_get_arrays(i)
		var bumps: Variant = look.get_shader_parameter("bumps") if look else null
		if (bumps == null or float(bumps) == 0.0) and _take_out(arrays, shape.global_transform, look != null and "float cushion(" in look.shader.code):
			changed = true
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(i, whole.surface_get_material(i))
	if changed:
		_cut[shape] = whole
		_swap(shape, made)


## Another shape for a thing, which goes on wearing what it wore.
static func _swap(shape: MeshInstance3D, mesh: Mesh) -> void:
	var worn: Array[Material] = []
	for i in shape.get_surface_override_material_count():
		worn.append(shape.get_surface_override_material(i))
	shape.mesh = mesh
	for i in worn.size():
		shape.set_surface_override_material(i, worn[i])


## Leaves out the triangles that are in the way. Ground is cut along the edges of the opening.
func _take_out(arrays: Array, at: Transform3D, ground: bool) -> bool:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var order := PackedInt32Array()
	if arrays[Mesh.ARRAY_INDEX] != null:
		order = arrays[Mesh.ARRAY_INDEX]
	else:
		order.resize(points.size())
		for i in points.size():
			order[i] = i
	var box := _cafe_box().grow(1.5)
	var near := PackedByteArray()
	near.resize(points.size())
	var any := false
	for i in points.size():
		if box.has_point(at * points[i]):
			near[i] = 1
			any = true
	if not any:
		return false
	var kept := PackedInt32Array()
	var found := false
	for i in range(0, order.size(), 3):
		var a := order[i]
		var b := order[i + 1]
		var c := order[i + 2]
		var close := near[a] + near[b] + near[c]
		if close == 0 or (not ground and (close < 3 or not (_in_the_way(at * ((points[a] + points[b] + points[c]) / 3.0)) or _of_a_knob([at * points[a], at * points[b], at * points[c]])))):
			kept.append(a)
			kept.append(b)
			kept.append(c)
			continue
		if not ground:
			found = true
			continue
		# What's outside each edge of the opening stays, and the rest goes on to the next edge.
		var rest: Array = [[points[a], normals[a]], [points[b], normals[b]], [points[c], normals[c]]]
		var pieces := []
		for edge: Array in [[CAFE_ALONG, 1.295, -1.0], [CAFE_ALONG, 3.805, 1.0], [CAFE_OUT, 0.0, 1.0], [CAFE_OUT, -1.5, -1.0]]:
			pieces.append(_side_of(rest, at, edge, 1.0))
			rest = _side_of(rest, at, edge, -1.0)
		if rest.size() < 3:
			kept.append_array([a, b, c])
			continue
		found = true
		for piece: Array in pieces:
			for k in range(1, piece.size() - 1):
				for each: Array in [piece[0], piece[k], piece[k + 1]]:
					kept.append(points.size())
					points.append(each[0])
					normals.append(each[1])
	if found:
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		if ground:
			arrays[Mesh.ARRAY_TANGENT] = null   # one for each point, and nobody uses them
		arrays[Mesh.ARRAY_INDEX] = kept
	return found


## The part of a flat shape on one side of an edge.
static func _side_of(shape: Array, at: Transform3D, edge: Array, side: float) -> Array:
	var out := []
	for i in shape.size():
		var from: Array = shape[i]
		var to: Array = shape[(i + 1) % shape.size()]
		var a: float = ((at * from[0] - CAFE_CORNER).dot(edge[0]) / 1.6 - edge[1]) * edge[2] * side
		var b: float = ((at * to[0] - CAFE_CORNER).dot(edge[0]) / 1.6 - edge[1]) * edge[2] * side
		if a >= 0.0:
			out.append(from)
		if (a > 0.0 and b < 0.0) or (a < 0.0 and b > 0.0):
			var part := a / (a - b)
			out.append([from[0].lerp(to[0], part), from[1].lerp(to[1], part)])
	return out


## The street's plan, with the pavement right up to that wall and no grass in between.
func _paved(ground: ShaderMaterial) -> Texture2D:
	if not _pictures.has("paved"):
		var plan: Image = (ground.get_shader_parameter("paint") as Texture2D).get_image()
		var corner: Vector2 = ground.get_shader_parameter("corner")
		var reach: Vector2 = ground.get_shader_parameter("reach")
		for u in range(-2, 48):
			for d in range(-3, 6):
				var at := CAFE_CORNER / 1.6 + CAFE_ALONG * u * 0.2 + CAFE_OUT * d * 0.2
				var dot := Vector2i((Vector2(at.x, at.z) - corner) / reach * Vector2(plan.get_size()))
				var was := plan.get_pixelv(dot)
				plan.set_pixelv(dot, Color(was.r, 1.0, was.b, was.a))
		_pictures["paved"] = ImageTexture.create_from_image(plan)
	return _pictures["paved"]


## The BookStop Cafe, below the Norman House: down two steps from the pavement to a pair of glass doors, with
## its board over them and railings on both sides. From photos, with some guesses. Measured from
## CAFE_CORNER in real metres.
func _build_cafe(look: Dictionary) -> void:
	const TIMBER := Color(0.115, 0.115, 0.125)
	const EDGE := Color(0.17, 0.165, 0.17)
	const STONE := Color(0.70, 0.62, 0.47)
	const WALL := Color(0.62, 0.53, 0.38)
	const BRASS := Color(0.72, 0.52, 0.22)
	const DOWN := -0.86
	const BACK := -1.0
	var wood := _surface()
	var stone := _surface()
	var board := _surface()
	var glass := _surface()
	# The sides and the back of the way in, darker the further down.
	for side in 2:
		var u := 1.295 if side == 0 else 3.805
		var into := CAFE_ALONG if side == 0 else -CAFE_ALONG
		var top := WALL * 0.8
		var foot := WALL * 0.42
		_quad(stone, [_at_cafe(u, DOWN, 0.0), _at_cafe(u, DOWN, BACK), _at_cafe(u, 1.13, BACK), _at_cafe(u, 1.13, 0.0)], into, [foot, foot * 0.7, top * 0.7, top])
	_box(wood, [1.29, 3.81], [1.05, 1.125], [BACK, 0.0], TIMBER * 0.8)
	# Two steps down, worn in the middle, to a landing.
	_box(stone, [1.29, 3.81], [-0.9, -0.43], [-0.27, 0.02], STONE)
	_box(stone, [1.29, 3.81], [-0.9, -0.64], [-0.56, -0.27], STONE * 0.86)
	_box(stone, [1.29, 3.81], [-0.95, DOWN], [BACK - 0.1, -0.56], STONE * 0.7)
	_box(wood, [1.5, 3.6], [DOWN, DOWN + 0.012], [-0.94, -0.62], Color(0.21, 0.15, 0.10))
	# A window of books on the left, then a pair of doors.
	var frames := [[1.29, 2.02], [2.02, 2.91], [2.91, 3.81]]
	for i in 3:
		var from: float = frames[i][0]
		var to: float = frames[i][1]
		var sill := -0.12 if i == 0 else -0.33
		_box(wood, [from, to], [DOWN, sill], [BACK - 0.05, BACK + 0.03], TIMBER)
		_box(wood, [from + 0.12, to - 0.12], [DOWN + 0.12, sill - 0.1], [BACK, BACK + 0.045], EDGE)
		_box(wood, [from, from + 0.085], [DOWN, 1.05], [BACK - 0.05, BACK + 0.05], TIMBER)
		_box(wood, [to - 0.085, to], [DOWN, 1.05], [BACK - 0.05, BACK + 0.05], TIMBER)
		_box(wood, [from, to], [0.95, 1.05], [BACK - 0.05, BACK + 0.05], TIMBER)
		_box(wood, [from, to], [sill, sill + 0.05], [BACK - 0.05, BACK + 0.07], EDGE)
		for k in range(1, 3):
			var bar := lerpf(sill, 0.95, k / 3.0)
			_box(wood, [from, to], [bar - 0.013, bar + 0.013], [BACK - 0.02, BACK + 0.02], TIMBER)
		_box(wood, [(from + to) / 2 - 0.013, (from + to) / 2 + 0.013], [sill, 0.95], [BACK - 0.02, BACK + 0.02], TIMBER)
		_pane(glass, from + 0.08, to - 0.08, sill, 0.96, BACK - 0.01, DOWN, 8 if i == 0 else 1)
	for u: float in [2.84, 2.98]:
		_box(wood, [u - 0.013, u + 0.013], [-0.28, 0.12], [BACK + 0.07, BACK + 0.095], BRASS)
		for v: float in [-0.25, 0.08]:
			_box(wood, [u - 0.011, u + 0.011], [v, v + 0.022], [BACK + 0.04, BACK + 0.08], BRASS)
	_print(board, [3.14, 3.58], [0.22, 0.44], BACK + 0.026, Rect2(260, 160, 240, 120))
	_print(board, [2.2, 2.52], [-0.02, 0.25], BACK + 0.026, Rect2(260, 300, 240, 200))
	# Posts, the board over the way in, and the ledge that keeps the rain off it. It leans a little, as it does there.
	for u: Array in [[1.17, 1.325], [3.775, 3.93]]:
		_box(wood, u, [-0.55, 1.08], [-0.08, 0.075], TIMBER)
		_box(wood, [u[0] - 0.02, u[1] + 0.02], [-0.55, -0.12 if u[0] < 2.0 else -0.24], [-0.08, 0.095], EDGE)
	_box(wood, [1.0, 4.1], [1.03, 1.44], [0.0, 0.13], TIMBER, 0.05)
	_box(wood, [0.95, 4.15], [1.435, 1.485], [0.0, 0.24], EDGE, 0.05)
	_box(wood, [0.98, 4.12], [1.40, 1.44], [0.0, 0.18], TIMBER, 0.05)
	_print(board, [1.29, 3.81], [1.055, 1.395], 0.134, Rect2(0, 0, 1024, 150), 0.042)
	# Today's menu, in a frame beside the way in.
	_box(wood, [4.08, 4.44], [0.50, 1.02], [0.0, 0.035], TIMBER)
	_print(board, [4.11, 4.41], [0.53, 0.99], 0.038, Rect2(0, 160, 240, 340))
	# Railings along the drop, close to the wall, and solid like the rest of the street.
	for run: Array in [[0.32, 1.17], [3.93, 4.98]]:
		var low := func(u: float) -> float: return -0.085 - 0.088 * u
		for k in 2:
			var rail: float = 0.18 if k == 0 else 0.68
			_rail(wood, run[0], run[1], low.call(run[0]) + rail, low.call(run[1]) + rail, 0.2, 0.03, TIMBER)
		var count := roundi((run[1] - run[0]) / 0.115)
		for k in count + 1:
			var u := lerpf(run[0], run[1], float(k) / count)
			var foot: float = low.call(u)
			var post := k == 0 or k == count
			var wide := 0.032 if post else 0.022
			var top: float = foot + (0.94 if post else 0.84)
			_box(wood, [u - wide, u + wide], [foot - 0.1, top], [0.235 - wide, 0.235 + wide * 0.6], TIMBER)
			_point(wood, u, top, 0.235 - wide * 0.2, wide, TIMBER)
		_stop_balls(run[0], run[1], low.call((run[0] + run[1]) / 2))
	# Baskets of flowers where there were four plain knobs.
	var baskets: Array[SurfaceTool] = []
	var picks := RandomNumberGenerator.new()
	picks.seed = 46
	for at: Vector2 in [Vector2(2.29, 2.04), Vector2(3.9, 1.8), Vector2(5.04, 1.91), Vector2(6.72, 1.65)]:
		var basket := _surface()
		_basket(basket, at, picks)
		baskets.append(basket)
	var paint := _painted(PAINTED, look)
	_show_cafe(wood, paint)
	for each in baskets:
		# Not when the camera is right up against one, or it fills the picture.
		_show_cafe(each, paint).visibility_range_begin = 3.2
	_show_cafe(stone, _painted(PAINTED, look, "1.0"))
	var written := ShaderMaterial.new()
	var code := _bouncing(PRINTED) if look.has("bounced_light") and _bake() else PRINTED
	written.shader = _code(code)
	if look.has("bounced_light") and _bake():
		_lay_light(written, look.bounced_light)
	var path := _course.gadget_folder.path_join("../textures/lincoln-cafe.webp").simplify_path()
	if not _pictures.has("cafe"):
		var sheet := Image.load_from_file(path) if FileAccess.file_exists(path) else Image.create_empty(8, 8, false, Image.FORMAT_RGB8)
		sheet.generate_mipmaps()
		_pictures["cafe"] = ImageTexture.create_from_image(sheet)
	written.set_shader_parameter("board", _pictures["cafe"])
	_show_cafe(board, written)
	var rooms := _street_glass()
	if rooms:
		_show_cafe(glass, _copy(rooms, look) if _copy(rooms, look) else rooms)


## The street's own material for the rooms behind its windows.
func _street_glass() -> ShaderMaterial:
	for shape: MeshInstance3D in _course.find_children("*", "MeshInstance3D", true, false):
		if shape.mesh and shape.material_override == null:
			for i in shape.mesh.get_surface_count():
				var look := shape.get_active_material(i) as ShaderMaterial
				if look and look.shader and "vec4 hung(" in look.shader.code:
					return look
	return null


func _surface() -> SurfaceTool:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	return made


func _show_cafe(from: SurfaceTool, look: Material) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = from.commit()
	shown.material_override = look
	add_child(shown)
	_added.append(shown)
	return shown


## Four corners in order round the edge, seen from `out`. One colour, or one for each corner.
func _quad(on: SurfaceTool, corners: Array, out: Vector3, color: Variant, uvs := []) -> void:
	var turned: bool = (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(out) < 0.0
	for i: int in ([0, 1, 2, 0, 2, 3] if turned else [0, 2, 1, 0, 3, 2]):
		var shade: Color = color[i] if color is Array else color
		shade.a = 1.0 if uvs.is_empty() or not color is Color else color.a
		on.set_color(shade)
		on.set_normal(out)
		on.set_uv(uvs[i] if uvs else Vector2.ZERO)
		on.add_vertex(corners[i])


## A block. `lean` is how much higher it is for each metre along.
func _box(on: SurfaceTool, along: Array, up: Array, out: Array, color: Color, lean := 0.0) -> void:
	var c := []
	for i in 8:
		var u: float = along[i & 1]
		c.append(_at_cafe(u, up[(i >> 1) & 1] + lean * (u - 2.5), out[(i >> 2) & 1]))
	_quad(on, [c[4], c[5], c[7], c[6]], CAFE_OUT, color)
	_quad(on, [c[0], c[1], c[3], c[2]], -CAFE_OUT, color)
	_quad(on, [c[0], c[2], c[6], c[4]], -CAFE_ALONG, color)
	_quad(on, [c[1], c[3], c[7], c[5]], CAFE_ALONG, color)
	_quad(on, [c[2], c[3], c[7], c[6]], Vector3.UP, color)
	_quad(on, [c[0], c[1], c[5], c[4]], Vector3.DOWN, color)


## A rail between two heights.
func _rail(on: SurfaceTool, from: float, to: float, start: float, end: float, out: float, thick: float, color: Color) -> void:
	var lean := (end - start) / (to - from)
	var middle := start + lean * (2.5 - from)
	_box(on, [from, to], [middle - thick, middle + thick], [out, out + thick], color, lean)


## The cut top of a picket.
func _point(on: SurfaceTool, u: float, v: float, d: float, wide: float, color: Color) -> void:
	var tip := _at_cafe(u, v + wide * 2.0, d)
	var ring := [_at_cafe(u - wide, v, d + wide * 0.8), _at_cafe(u + wide, v, d + wide * 0.8), _at_cafe(u + wide, v, d - wide * 0.8), _at_cafe(u - wide, v, d - wide * 0.8)]
	var ways := [CAFE_OUT, CAFE_ALONG, -CAFE_OUT, -CAFE_ALONG]
	for i in 4:
		_quad(on, [ring[i], ring[(i + 1) % 4], tip, tip], (ways[i] + Vector3.UP * 0.5).normalized(), color)


## Part of the sheet of writing, given in its dots.
func _print(on: SurfaceTool, along: Array, up: Array, out: float, part: Rect2, lean := 0.0) -> void:
	var from := part.position / Vector2(1024, 512)
	var to := part.end / Vector2(1024, 512)
	var rise := func(u: float) -> float: return lean * (u - 2.5)
	_quad(on, [_at_cafe(along[0], up[0] + rise.call(along[0]), out), _at_cafe(along[1], up[0] + rise.call(along[1]), out),
			_at_cafe(along[1], up[1] + rise.call(along[1]), out), _at_cafe(along[0], up[1] + rise.call(along[0]), out)], CAFE_OUT, Color.WHITE,
			[Vector2(from.x, to.y), to, Vector2(to.x, from.y), from])


## Glass with a room behind it: see ROOMS in lincoln_street.gd for what the numbers mean.
func _pane(on: SurfaceTool, from: float, to: float, low: float, high: float, out: float, floor_: float, kind: int) -> void:
	var start := 1.3 if kind == 8 else 1.9
	var wide := 2.2 if kind == 8 else 3.0
	var says := Color(kind * 16.0 / 255.0, wide / 16.0, 0.0, 2.4 / 4.0)
	_quad(on, [_at_cafe(from, low, out), _at_cafe(to, low, out), _at_cafe(to, high, out), _at_cafe(from, high, out)], CAFE_OUT, says,
			[Vector2(from - start, low - floor_), Vector2(to - start, low - floor_), Vector2(to - start, high - floor_), Vector2(from - start, high - floor_)])


func _basket(on: SurfaceTool, at: Vector2, picks: RandomNumberGenerator) -> void:
	# Half a bowl against the wall, then leaves and flowers heaped over its edge.
	var rings := [[0.0, -0.17], [0.13, -0.12], [0.2, 0.0], [0.215, 0.03]]
	for k in 3:
		for i in 8:
			var a := PI * i / 8.0
			var b := PI * (i + 1) / 8.0
			var corners := []
			for each: Array in [[k, a], [k, b], [k + 1, b], [k + 1, a]]:
				corners.append(_at_cafe(at.x + cos(each[1]) * rings[each[0]][0], at.y + rings[each[0]][1], 0.004 + sin(each[1]) * rings[each[0]][0]))
			var way := (CAFE_ALONG * cos((a + b) / 2) + CAFE_OUT * sin((a + b) / 2) + Vector3.DOWN * (0.5 - 0.15 * k)).normalized()
			_quad(on, corners, way, Color(0.10, 0.10, 0.105) if k < 2 else Color(0.16, 0.16, 0.165))
	for i in 150:
		var a := picks.randf_range(0.05, PI - 0.05)
		var r := sqrt(picks.randf()) * 0.25
		var high := 0.02 + 0.17 * sqrt(maxf(0.0, 1.0 - r * r / 0.07)) - (0.12 * picks.randf() if r > 0.2 else 0.0)
		var middle := _at_cafe(at.x + cos(a) * r, at.y + high, 0.02 + sin(a) * r)
		var out := (CAFE_ALONG * cos(a) * r * 3.0 + CAFE_OUT * (sin(a) * r * 3.0 + 0.35) + Vector3.UP * 0.7 + Vector3(picks.randfn(), picks.randfn(), picks.randfn()) * 0.3).normalized()
		var side := out.cross(Vector3(picks.randfn(), picks.randfn(), picks.randfn())).normalized()
		var flower := i > 112
		var size := (picks.randf_range(0.028, 0.04) if flower else picks.randf_range(0.035, 0.06)) * 1.6
		var over := out.cross(side) * (1.0 if flower else 0.55)
		var color := Color(0.16, 0.27, 0.10).lerp(Color(0.36, 0.46, 0.17), picks.randf())
		if flower:
			middle += out * 0.03
			color = [Color(0.78, 0.13, 0.16), Color(0.93, 0.89, 0.84), Color(0.86, 0.36, 0.52)][picks.randi() % 3]
		var corners := [middle - side * size, middle - over * size, middle + side * size, middle + over * size]
		_quad(on, corners, out, color)
		_quad(on, corners, -out, color * 0.7)


## The railings are solid.
func _stop_balls(from: float, to: float, foot: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(to - from + 0.06, 1.1, 0.27) * 1.6
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(Basis(CAFE_ALONG, Vector3.UP, CAFE_OUT), _at_cafe((from + to) / 2, foot + 0.45, 0.135))
	_added.append(body)
