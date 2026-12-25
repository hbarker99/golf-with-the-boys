extends Node3D
## The finished look of the seaside pier: painted boards, turf, brass, a moving sea, a
## town along the front and a cruise ship far out. It only changes how things look, never
## how they play, and nothing it adds can be hit.
##
## `day` is the time: 0 is morning, 6 is dusk and 7 is night, with a line for each in DAY.
## While a boat or the chopper carries everyone on, it moves to the next one.
##
## Every mesh of the course gets a paint that suits what it is, picked in _kind(). The rest
## are models from tools/models/pier.py, whose materials are named after the paint they want.

const KINDS := ["plain", "gloss", "paint", "turf", "timber", "deck", "wood", "brass", "rough", "cloth", "wing",
	"bulb", "window", "glass", "sand", "baize", "coat", "mane", "saddle", "green", "metal"]
## Four colours of the sky from the top down to the horizon, then the clouds, the sun (its
## place is [how high, how far round from out at sea towards +x]), the light in the shade,
## the sea far out and near the beach, how far the lamps are on, and the stars.
const DAY := [
	{"sky": ["3f8fd8", "7fbbe6", "b4daf0", "d9edf5"], "cloud": "ffffff", "cover": 0.5, "sun": "fff0d2", "power": 0.72, "place": [36, 112], "shade": "dbe6f2", "fill": 0.42, "deep": "12688a", "near": "3fb3b5", "lit": 0.0, "stars": 0.0},
	{"sky": ["3388da", "74b6e8", "aed9f2", "d6eef7"], "cloud": "ffffff", "cover": 0.47, "sun": "fff4de", "power": 0.75, "place": [46, 88], "shade": "dde8f2", "fill": 0.42, "deep": "10698e", "near": "42b7b9", "lit": 0.0, "stars": 0.0},
	{"sky": ["2f86d8", "6cb2e8", "a8d7f2", "d2ecf7"], "cloud": "ffffff", "cover": 0.45, "sun": "fff8ea", "power": 0.77, "place": [55, 58], "shade": "dfe9f2", "fill": 0.42, "deep": "0e6b90", "near": "45bdc0", "lit": 0.0, "stars": 0.0},
	{"sky": ["2f86d8", "6cb2e8", "a8d7f2", "d2ecf7"], "cloud": "ffffff", "cover": 0.48, "sun": "fff8ea", "power": 0.77, "place": [58, 15], "shade": "dfe9f2", "fill": 0.43, "deep": "0e6b90", "near": "45bdc0", "lit": 0.0, "stars": 0.0},
	{"sky": ["3a86cc", "7fb4dc", "bcd8e6", "f0e6d2"], "cloud": "fff6e6", "cover": 0.5, "sun": "ffe9c4", "power": 0.75, "place": [40, -40], "shade": "e6e2e2", "fill": 0.42, "deep": "15678a", "near": "52b4b0", "lit": 0.0, "stars": 0.0},
	{"sky": ["4f7db8", "9db4c8", "f0c79a", "ffb878"], "cloud": "ffd9b0", "cover": 0.5, "sun": "ffb468", "power": 0.95, "place": [17, -62], "shade": "c9b4c0", "fill": 0.4, "deep": "1f5d78", "near": "7fa79c", "lit": 0.65, "stars": 0.0},
	{"sky": ["2a3878", "6a5a96", "d97a86", "ff9a68"], "cloud": "e58c94", "cover": 0.5, "sun": "ff8658", "power": 0.55, "place": [8, -78], "shade": "8f86b8", "fill": 0.42, "deep": "1c3a62", "near": "5a5f86", "lit": 1.0, "stars": 0.12},
	{"sky": ["060b22", "0d1736", "1a2650", "2c3a70"], "cloud": "232c52", "cover": 0.5, "sun": "8fa8ff", "power": 0.2, "place": [40, -130], "shade": "5a6cb0", "fill": 0.3, "deep": "081630", "near": "16305a", "lit": 1.0, "stars": 1.0}]
## Where lamps light the pier once it gets dark: [place, how strong].
const LAMPS := [[Vector3(6, 11, -17.5), 60.0], [Vector3(-8.5, 5, -11.5), 26.0], [Vector3(-31, 10, -4), 60.0], [Vector3(5, 9.6, -66), 50.0], [Vector3(-8.5, 5, -66), 26.0],
	[Vector3(-34, 5, -46), 26.0], [Vector3(-57, 5, -46), 26.0], [Vector3(13.6, 6.4, -92), 40.0], [Vector3(0, 5, -90), 26.0], [Vector3(-50, 4.6, -94), 60.0], [Vector3(-50, 5, -105.6), 26.0],
	[Vector3(-20.5, 5.2, -88.4), 30.0], [Vector3(-24, 11, -104), 40.0], [Vector3(-24, 9, -121), 40.0], [Vector3(-20.5, 9, -142), 46.0], [Vector3(-20.5, 8.5, -155), 40.0]]
## These make way for the models.
const GONE := ["sea", "beach", "boardwalk", "h4-sign", "h5-sign", "h5-bulb"]
const HORSES := [["f7f2e6", "c99a3a", "d9483a"], ["2f6f9e", "f2ece0", "f0c24b"], ["8a4a34", "2a1c16", "3f8fc4"], ["f7f2e6", "8a5a34", "3f8fc4"], ["d8c4a8", "4a3a30", "6db58a"], ["34343e", "d8d2c8", "d9483a"]]
const SAILS := [Vector3(60, 1, -60), Vector3(85, 1.3, -120), Vector3(-95, 1, -40), Vector3(-120, 1.4, -110), Vector3(50, 1.2, -170), Vector3(-75, 1.2, -190), Vector3(-30, 1.1, -240)]
const BUOYS := [Vector3(-2, 1, -40), Vector3(28, 1, -30), Vector3(-38, 1, -72), Vector3(-70, 1, -80), Vector3(2, 1, -112), Vector3(-4, 1, -128), Vector3(-36, 1, -126)]
const WATER := -3.5
const GULLS := 11
const BURSTS := ["ffc02e", "ff5238", "ff4fae", "3fa9ff", "5fe06a", "ffe9b0"]

## The parts of the light that every paint needs.
const LIGHT := """
uniform vec4 lamps[16];
uniform float lit = 0.0;
uniform vec3 sky_top = vec3(0.1, 0.3, 0.7);
uniform vec3 sky_low = vec3(0.7, 0.85, 0.95);
uniform vec3 flash_at = vec3(0.0, 40.0, 0.0);
uniform vec3 flash = vec3(0.0);
const vec3 WARM = vec3(1.0, 0.68, 0.34);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Soft blotches. A picture of random dots is far less for a graphics card to get ready than working them out.
uniform sampler2D dots : repeat_enable, filter_linear;
float noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(dots, (floor(p) + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}
vec3 lamplight(vec3 at, vec3 n) {
	vec3 sum = vec3(0.0);
	if (lit > 0.01) {
		float all = 0.0;
		for (int i = 0; i < 16; i++) {
			vec3 to = lamps[i].xyz - at;
			float far = dot(to, to);
			all += lamps[i].w * (0.35 + 0.65 * max(0.0, dot(n, to) / sqrt(far))) / (18.0 + far);
		}
		sum = WARM * min(all * 1.5, 1.2) * lit;
	}
	return sum + flash * max(0.0, 0.3 + 0.7 * dot(n, normalize(flash_at - at)));
}
"""

const SURFACE := """
shader_type spatial;
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
// The sides of a green.
uniform vec4 skirt : source_color = vec4(1.0);
// 1 for models, whose colours are painted on.
uniform float painted = 0.0;
// 1 for things that move, so that their boards move with them.
uniform float local = 0.0;
varying vec3 place;
varying vec3 facing;
varying vec3 world;
LIGHT
// A line every `size` metres, that fades out before it gets thinner than a pixel.
float seam(float at, float size, float width, float pixel) {
	float cell = at / size;
	float blur = pixel / size;
	float d = abs(fract(cell - 0.5) - 0.5);
	return (1.0 - smoothstep(width / size, width / size + blur * 1.5, d)) * (1.0 - clamp(blur * 3.0, 0.0, 1.0));
}

void vertex() {
	float loose = painted * COLOR.a;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == 9) {
		float wind = sin(TIME * 5.0 + world.x * 1.7 + world.z * 1.3) + 0.5 * sin(TIME * 8.3 + world.z * 2.9);
		VERTEX += vec3(0.11, 0.03, 0.09) * wind * loose;
	} else if (kind == 10) {
		// Gulls flap for a while, then glide.
		// Each is a slightly different size.
		float own = length(MODEL_MATRIX[0].xyz) * 85.0;
		float flap = smoothstep(-0.2, 0.5, sin(TIME * 0.7 + own * 2.0));
		VERTEX.y += loose * (0.08 + 0.34 * flap * sin(TIME * 9.0 + own));
	}
	place = mix(world, VERTEX, local);
	facing = mix(normalize(mat3(MODEL_MATRIX) * NORMAL), NORMAL, local);
}

void fragment() {
	vec3 color = base.rgb * mix(vec3(1.0), COLOR.rgb, painted);
	vec3 n = abs(facing);
	vec3 out_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	bool top = n.y > 0.6;
	int what = kind;
	if (kind == 19) {
		// A green is only turf on top. Its sides are boards.
		what = facing.y > 0.6 ? 3 : 2;
		if (what == 2) { color = skirt.rgb; }
	}
	// Along the surface, and up it.
	vec2 p = top ? place.xz : (n.x > n.z ? place.zy : place.xy);
	float pixel = length(fwidth(place));
	float fine = clamp(1.0 - pixel * 18.0, 0.0, 1.0);
	float shine = 0.0;
	vec3 glow = vec3(0.0);
	ROUGHNESS = 0.85;
	SPECULAR = 0.3;
	if (what == 1 || what == 2) {
		// Old gloss paint, on boards if it is `paint`.
		ROUGHNESS = 0.38;
		shine = 0.12;
		color *= 0.94 + 0.1 * noise(p * 0.9) + 0.05 * (noise(p * vec2(3.0, 22.0)) - 0.5) * fine;
		if (what == 2) {
			float board = top ? (n.x > n.z ? p.x : p.y) : p.y;
			color *= 0.95 + 0.08 * hash(vec2(floor(board / 0.27 + 0.5), 3.0));
			color *= 1.0 - 0.42 * seam(board, 0.27, 0.008, pixel);
			float chip = noise(p * vec2(5.0, 16.0)) * 0.6 + noise(p * vec2(17.0, 41.0)) * 0.4;
			color = mix(color, vec3(0.42, 0.33, 0.24), smoothstep(0.83, 0.87, chip) * 0.55 * fine);
		}
	} else if (what == 3) {
		// Turf, mown in stripes a metre wide so that you can still judge how far it is.
		float stripe = smoothstep(-0.04, 0.04, sin((place.x + place.z) * 2.2214)) * (1.0 - clamp(pixel * 1.6, 0.0, 1.0));
		float blade = noise(p * vec2(62.0, 34.0)) * 0.6 + noise(p.yx * 27.0) * 0.4;
		color *= 0.86 + 0.09 * stripe + 0.13 * noise(p * 0.55) + 0.3 * (blade - 0.5) * fine;
		color *= vec3(0.76 + 0.2 * noise(p * 0.23 + 7.0), 0.84, 0.66);
		ROUGHNESS = 0.95;
		SPECULAR = 0.12;
	} else if (what == 4 || what == 5 || what == 6) {
		// Bare wood: upright timber, the boards of the boardwalk, and small bits.
		vec2 q = what == 5 ? p : (n.y > 0.6 ? p : p.yx);
		float grain = noise(q * vec2(2.2, 26.0)) * 0.6 + noise(q * vec2(6.0, 70.0)) * 0.4;
		color *= 0.74 + 0.4 * mix(0.5, grain, fine);
		if (what == 5) {
			color *= 0.8 + 0.34 * hash(vec2(floor(place.z / 0.46 + 0.5), 1.0));
			color *= 1.0 - 0.75 * seam(place.z, 0.46, 0.018, pixel);
		}
	} else if (what == 7) {
		// Brass, which is mostly what it reflects.
		vec3 back = reflect(eye, out_way);
		float up = back.y + 0.06 * (noise(p * 3.0) - 0.5);
		vec3 seen = mix(vec3(0.66, 0.5, 0.34), mix(vec3(1.0, 0.95, 0.8), sky_low, 0.25), smoothstep(-0.3, 0.2, up));
		color = color * vec3(1.04, 0.97, 0.84) * (seen * (0.9 + 0.3 * smoothstep(0.35, 0.75, up) * (1.0 - smoothstep(0.75, 1.0, up))));
		ROUGHNESS = 0.3;
		SPECULAR = 0.7;
	} else if (what == 8 || what == 14) {
		color *= 0.84 + 0.2 * noise(p * 0.8) + 0.16 * noise(p * 7.0) * fine;
		if (what == 14) { color *= 0.94 + 0.1 * sin(place.x * 7.0 + 2.5 * noise(p * 1.4)) * fine; }
	} else if (what == 11) {
		// Bulbs. At night they run round in turn, like at any fair.
		float turn = 0.78 + 0.22 * step(0.5, fract(TIME * 0.9 + COLOR.a * painted));
		glow = mix(color * 0.3, (color * 1.25 + 0.15) * turn, lit);
		color *= 1.0 - 0.8 * lit;
		ROUGHNESS = 0.2;
	} else if (what == 12 || what == 13) {
		vec3 back = reflect(eye, out_way);
		color = mix(color, mix(sky_low, sky_top, clamp(back.y, 0.0, 1.0)), 0.18 + 0.4 * pow(1.0 - abs(dot(eye, out_way)), 3.0));
		ROUGHNESS = 0.1;
		if (what == 12 && COLOR.a < 0.72) {
			// They don't all come on at once.
			float on = smoothstep(COLOR.a * 0.8, COLOR.a * 0.8 + 0.1, lit);
			glow = vec3(1.0, 0.72, 0.36) * on * (0.75 + 0.35 * hash(vec2(COLOR.a, 2.0)));
			color *= 1.0 - on;
		}
	} else if (what == 15) {
		// Baize, rubbed thin by the coins, with what is left of its printed diamonds.
		float rubbed = noise(p * vec2(0.45, 2.4)) * 0.6 + noise(p * vec2(1.6, 7.0)) * 0.4;
		color *= (0.86 + 0.24 * mix(0.5, noise(p * 44.0), fine)) * (0.86 + 0.3 * rubbed);
		vec2 cell = abs(fract(p / 1.5) - 0.5) * 1.5;
		float edge = abs(cell.x + cell.y - 0.3);
		color = mix(color, vec3(0.9, 0.78, 0.45), (1.0 - smoothstep(0.03, 0.035 + pixel, edge)) * float(top) * smoothstep(0.75, 0.35, rubbed) * 0.6);
	} else if (what == 20) {
		// Brushed metal plates with rivets, rubbed bright where the coins go.
		vec2 q = top ? p.yx : p;
		float brushed = noise(q * vec2(1.3, 60.0)) * 0.6 + noise(q * vec2(4.0, 140.0)) * 0.4;
		float rubbed = noise(q * vec2(0.6, 1.9)) * 0.6 + noise(q * vec2(3.0, 9.0)) * 0.4;
		color = mix(color, vec3(0.5, 0.56, 0.62), 0.86) * (0.95 + 0.1 * mix(0.5, brushed, fine));
		color = mix(color, vec3(0.8, 0.84, 0.87), smoothstep(0.45, 0.8, rubbed) * 0.5);
		color *= 1.0 - 0.22 * smoothstep(0.5, 0.85, noise(q * 1.1 + 9.0));
		color *= 1.0 - 0.55 * seam(q.x, 1.5, 0.008, pixel);
		vec2 off = vec2(abs(fract(q.x / 1.5 - 0.5) - 0.5) * 1.5 - 0.09, (fract(q.y / 0.24) - 0.5) * 0.24);
		float far = length(off);
		color *= 1.0 + fine * (0.35 * (1.0 - smoothstep(0.022, 0.03, far)) - 0.4 * smoothstep(0.02, 0.03, far) * (1.0 - smoothstep(0.036, 0.05, far)));
		ROUGHNESS = 0.42;
		SPECULAR = 0.6;
		shine = 0.45;
	} else if (what == 16) {
		ROUGHNESS = 0.25;
		shine = 0.16;
	} else if (what == 18) {
		ROUGHNESS = 0.4;
	}
	if (what == 2 || what == 4 || what == 8) {
		// Weed and wet wood up to where the tide comes.
		float edge = world.y + 0.35 * noise(world.xz * 5.0 + world.y);
		color = mix(color, vec3(0.1, 0.17, 0.07) * (0.6 + 0.8 * noise(p * 9.0)), (1.0 - smoothstep(-2.75, -2.1, edge)) * (what == 8 ? 0.6 : 0.88) * (1.0 - smoothstep(20.0, 32.0, world.z)));
	}
	if (shine > 0.0) {
		vec3 back = reflect(eye, out_way);
		glow += mix(sky_low, sky_top, clamp(back.y, 0.0, 1.0)) * shine * smoothstep(-0.1, 0.3, back.y) * (0.15 + pow(1.0 - abs(dot(eye, out_way)), 4.0));
	}
	ALBEDO = color;
	EMISSION = glow + color * lamplight(world, out_way);
}
"""

const SEA := """
shader_type spatial;
render_mode specular_disabled;
uniform sampler2D ripples : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 deep = vec3(0.0, 0.1, 0.2);
uniform vec3 near = vec3(0.1, 0.4, 0.4);
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color = vec3(1.0);
varying vec3 world;
LIGHT
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	vec3 a = texture(ripples, p / 9.0 + TIME * vec2(0.013, 0.021)).xyz - 0.5;
	vec3 b = texture(ripples, p.yx / 23.0 - TIME * vec2(0.011, 0.006)).xyz - 0.5;
	vec3 c = texture(ripples, p / 71.0 + TIME * vec2(-0.004, 0.003)).xyz - 0.5;
	vec3 eye = (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz;
	float far = length(world - CAMERA_POSITION_WORLD);
	vec2 tilt = a.xy * 0.55 + b.xy * 0.5 + c.xy * 0.35;
	vec3 n = normalize(vec3(tilt.x, 1.0 + far * 0.006, tilt.y));
	vec3 back = reflect(eye, n);
	back.y = abs(back.y);
	float shore = smoothstep(-70.0, 18.0, p.y);
	vec3 body = mix(deep, near, clamp(shore + 0.5 * (noise(p * 0.035) - 0.5) + tilt.x * 0.5, 0.0, 1.0));
	// Shallow right by the sand, with a little surf running up it.
	body = mix(body, near * 1.35 + 0.08, smoothstep(6.0, 17.0, p.y));
	float skim = 0.03 + 0.97 * pow(1.0 - max(0.0, dot(-eye, n)), 5.0);
	vec3 seen = mix(sky_low, sky_top, clamp(back.y * 1.5, 0.0, 1.0));
	vec3 made = mix(body, seen, min(skim, 0.75));
	float glint = max(0.0, dot(back, sun_way));
	made += sun_color * (pow(glint, 420.0) * 1.6 + pow(glint, 24.0) * 0.16);
	float surf = p.y + 1.6 * sin(p.x * 0.11) + 1.2 * noise(p * 0.3) + 0.9 * sin(TIME * 0.7 + p.x * 0.05);
	made = mix(made, vec3(0.95), (smoothstep(15.2, 15.9, surf) * (1.0 - smoothstep(16.0, 17.6, surf)) * (0.4 + 0.6 * noise(p * 3.0))) * (1.0 - 0.6 * lit));
	made = mix(made, vec3(0.92), smoothstep(0.7, 0.8, noise(p * vec2(0.7, 1.5) + tilt * 3.0)) * smoothstep(0.18, 0.3, tilt.y + tilt.x) * 0.5 * (1.0 - lit) * (1.0 - smoothstep(30.0, 90.0, far)));
	if (lit > 0.01) {
		// Every lamp leaves a streak on the water.
		float all = 0.0;
		vec3 low = normalize(vec3(back.x, back.y * 0.55, back.z));
		for (int i = 0; i < 16; i++) {
			vec3 to = lamps[i].xyz - world;
			float off = length(to);
			vec3 flat_way = normalize(vec3(to.x, to.y * 0.55, to.z));
			all += pow(max(0.0, dot(low, flat_way)), 70.0) * lamps[i].w / (22.0 + off);
		}
		made += WARM * min(all, 0.9) * lit * 0.8;
	}
	made += flash * (0.08 + 0.5 * pow(max(0.0, dot(back, normalize(flash_at - world))), 12.0));
	// Into the haze, so that there is no edge.
	made = mix(made, sky_low, smoothstep(220.0, 780.0, far) * 0.92);
	ALBEDO = vec3(0.0);
	EMISSION = made;
	ROUGHNESS = 1.0;
	FOG = vec4(0.0);
}
"""

const SKY := """
shader_type sky;
uniform vec3 band[4];
uniform vec3 cloud = vec3(1.0);
uniform float cover = 0.5;
uniform vec3 sun_way = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_color = vec3(1.0);
uniform float stars = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Soft blotches. A picture of random dots is far less for a graphics card to get ready than working them out.
uniform sampler2D dots : repeat_enable, filter_linear;
float noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(dots, (floor(p) + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}
void sky() {
	float up = max(0.0, EYEDIR.y);
	vec3 made = mix(band[3], band[2], smoothstep(0.0, 0.13, up));
	made = mix(made, band[1], smoothstep(0.08, 0.32, up));
	made = mix(made, band[0], smoothstep(0.25, 0.8, up));
	if (stars > 0.0) {
		vec2 p = vec2(atan(EYEDIR.x, EYEDIR.z) * 90.0, asin(clamp(EYEDIR.y, -1.0, 1.0)) * 95.0);
		float own = hash(floor(p));
		float dot_ = length(fract(p) - 0.3 - 0.4 * vec2(hash(floor(p) + 5.0), hash(floor(p) + 9.0)));
		made += vec3(0.9, 0.92, 1.0) * stars * step(0.93, own) * (1.0 - smoothstep(0.03, 0.14, dot_)) * smoothstep(0.03, 0.2, up) * (0.3 + 10.0 * (own - 0.93));
	}
	float toward = max(0.0, dot(EYEDIR, sun_way));
	made += sun_color * (pow(toward, 9.0) * 0.16 + pow(toward, 90.0) * 0.22) * (1.0 - stars);
	// Flat-bottomed clouds that get thinner towards the horizon.
	vec2 q = EYEDIR.xz / (up + 0.2) * 1.5 + 3.0;
	float puff = noise(q) * 0.5 + noise(q * 2.1 + 4.0) * 0.26 + noise(q * 4.3) * 0.14 + noise(q * 8.9) * 0.07 + noise(q * 17.0) * 0.03;
	made = mix(made, cloud, smoothstep(cover, cover + 0.22, puff) * smoothstep(0.02, 0.16, up) * 0.85);
	made = mix(made, vec3(1.0, 0.97, 0.88), smoothstep(0.99955, 0.9997, toward) * (1.0 - stars));
	COLOR = made;
}
"""

## One firework. Every spark is a ribbon, and its corners carry the way it flies.
const BURST := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
uniform vec4 color : source_color;
uniform float age = 9.0;
uniform float size = 14.0;
varying float left;
vec3 spot(vec3 way, float t) { return way * size * (1.0 - exp(-2.6 * t)) + vec3(0.0, -1.9 * t * t, 0.0); }
void vertex() {
	float t = max(0.0, age - UV.y * 0.38);
	vec4 here = MODELVIEW_MATRIX * vec4(spot(VERTEX, t), 1.0);
	vec4 next = MODELVIEW_MATRIX * vec4(spot(VERTEX, t + 0.05), 1.0);
	vec2 along = normalize(next.xy - here.xy + vec2(0.0001));
	here.xy += vec2(-along.y, along.x) * UV.x * 0.0022 * -here.z * (1.0 - 0.7 * UV.y);
	POSITION = PROJECTION_MATRIX * here;
	left = (1.0 - UV.y) * (1.0 - smoothstep(1.1, 2.4, age + 0.5 * fract(VERTEX.x * 91.0))) * step(0.0, age);
}
void fragment() {
	ALBEDO = mix(color.rgb, vec3(1.0, 0.95, 0.85), pow(left, 6.0) * 0.6) * left;
}
"""

static var _shaders := {}
static var _ripples: ImageTexture
static var _dots: ImageTexture
## The paints and models stay from one hole to the next, so that the rides don't stop for them.
static var _looks := {}
static var _models := {}
static var _sparks: Mesh

var _course: Course
var _settings := {}
var _day := 0.0
var _shown := -1.0
var _air: Environment
var _before := {}
var _sun: DirectionalLight3D
var _sky: ShaderMaterial
var _sea: ShaderMaterial
var _ship: Node3D
var _gulls: Array[Node3D] = []
var _sails: Array[Node3D] = []
var _buoys: Array[Node3D] = []
var _ride: Node3D
## The windows of the two towers, and the towers' own meshes.
var _panes: Array[Node3D] = []
var _towers := [[], []]
var _clear := [[], []]
var _bursts: Array[Dictionary] = []
var _next_burst := 0.0
var _show := 0.0
var _shine := 1.0
var _dice := RandomNumberGenerator.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data
	_day = float(_settings.get("day", 0))
	_dice.seed = 11


func _ready() -> void:
	get_tree().node_added.connect(_on_added)
	_scene()
	# The rest of the course is still being built.
	_paint_all.call_deferred()


func _exit_tree() -> void:
	for look: ShaderMaterial in _looks.values():
		look.set_shader_parameter("flash", Vector3.ZERO)
	if _air:
		for key: String in _before:
			_air.set(key, _before[key])
	if is_instance_valid(_sun):
		_sun.light_specular = _shine


# ---- Light -----------------------------------------------------------------------

func _weather() -> void:
	_air = get_world_3d().environment
	if _air == null:
		return
	for key in ["sky", "fog_enabled", "fog_light_color", "fog_density", "fog_sky_affect", "fog_light_energy", "reflected_light_source",
			"glow_enabled", "glow_intensity", "glow_bloom", "glow_hdr_threshold", "glow_blend_mode"]:
		_before[key] = _air.get(key)
	_sky = ShaderMaterial.new()
	_sky.shader = _shader(SKY)
	_sky.set_shader_parameter("dots", _speckle())
	_air.sky = Sky.new()
	_air.sky.sky_material = _sky
	_air.sky.radiance_size = Sky.RADIANCE_SIZE_32
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_air.fog_enabled = true
	_air.fog_density = 0.0004
	_air.fog_sky_affect = 0.0
	_air.fog_light_energy = 1.0
	for each in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		if each.get_world_3d() == get_world_3d():
			_sun = each
	if _sun:
		# A sun this low would glare off every flat board. The sea makes its own glints.
		_shine = _sun.light_specular
		_sun.light_specular = 0.12


static func _way_to_sun(place: Array) -> Vector3:
	var high := deg_to_rad(place[0])
	var round_way := deg_to_rad(place[1])
	return Vector3(sin(round_way) * cos(high), sin(high), -cos(round_way) * cos(high))


static func _plain(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## Sets everything to a time of day. Halves are a mix of two.
func _set_day(day: float) -> void:
	if is_equal_approx(day, _shown) or _air == null:
		return
	_shown = day
	var from: Dictionary = DAY[clampi(floori(day), 0, DAY.size() - 1)]
	var to: Dictionary = DAY[clampi(floori(day) + 1, 0, DAY.size() - 1)]
	var share := day - floorf(day)
	var tint := func(key: String) -> Color: return Color(str(from[key])).lerp(Color(str(to[key])), share)
	var much := func(key: String) -> float: return lerpf(from[key], to[key], share)
	var bands := PackedVector3Array()
	for i in 4:
		bands.append(_plain(Color(str(from.sky[i])).lerp(Color(str(to.sky[i])), share)))
	var sun := _way_to_sun(from.place).slerp(_way_to_sun(to.place), share)
	var sunlight: Color = tint.call("sun")
	var lit: float = much.call("lit")
	_sky.set_shader_parameter("band", bands)
	_sky.set_shader_parameter("cloud", _plain(tint.call("cloud")))
	_sky.set_shader_parameter("cover", much.call("cover"))
	_sky.set_shader_parameter("sun_way", sun)
	_sky.set_shader_parameter("sun_color", _plain(sunlight))
	_sky.set_shader_parameter("stars", much.call("stars"))
	_air.ambient_light_color = tint.call("shade")
	_air.ambient_light_energy = much.call("fill")
	_air.fog_light_color = Color(str(from.sky[3])).lerp(Color(str(to.sky[3])), share)
	if _sun:
		_sun.light_color = sunlight
		_sun.light_energy = much.call("power")
		_sun.look_at_from_position(Vector3.ZERO, -sun)
	_sea.set_shader_parameter("deep", _plain(tint.call("deep")))
	_sea.set_shader_parameter("near", _plain(tint.call("near")))
	_sea.set_shader_parameter("sun_way", sun)
	_sea.set_shader_parameter("sun_color", _plain(sunlight) * much.call("power"))
	for look: ShaderMaterial in _looks.values() + [_sea]:
		look.set_shader_parameter("lit", lit)
		look.set_shader_parameter("sky_top", bands[1])
		look.set_shader_parameter("sky_low", bands[3])
	_air.glow_enabled = lit > 0.05
	_air.glow_intensity = 2.5 * lit
	_air.glow_bloom = 0.0
	_air.glow_hdr_threshold = 0.6
	_air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN


# ---- Paint -----------------------------------------------------------------------

func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code.replace("\nLIGHT\n", LIGHT)
	return _shaders[code]


func _look(kind: String, color := Color.WHITE, painted := false, local := false, skirt := Color.WHITE) -> ShaderMaterial:
	var key := [kind, color, painted, local, skirt]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		made.shader = _shader(SURFACE)
		made.set_shader_parameter("base", color)
		made.set_shader_parameter("kind", maxi(0, KINDS.find(kind)))
		made.set_shader_parameter("painted", 1.0 if painted else 0.0)
		made.set_shader_parameter("local", 1.0 if local else 0.0)
		made.set_shader_parameter("skirt", skirt)
		made.set_shader_parameter("lamps", _lamps())
		made.set_shader_parameter("dots", _speckle())
		_looks[key] = made
		if _shown >= 0.0:
			_shown = -1.0
	return _looks[key]


func _lamps() -> PackedVector4Array:
	var made := PackedVector4Array()
	for lamp: Array in LAMPS:
		made.append(Vector4(lamp[0].x, lamp[0].y, lamp[0].z, lamp[1]))
	return made


func _paint_all() -> void:
	if not is_inside_tree():
		return
	_weather()
	for piece in _course.get_children():
		if piece is Piece:
			_dress(piece)
	for each in _course.find_children("*", "GeometryInstance3D", true, false):
		_paint(each)
	_set_day(_day)


func _on_added(node: Node) -> void:
	if node is GeometryInstance3D and _course.is_ancestor_of(node):
		_paint.call_deferred(node)


func _paint(what: Variant) -> void:
	if not is_instance_valid(what) or what is Label3D or is_ancestor_of(what) or what.has_meta("pier_done"):
		return
	var shape: GeometryInstance3D = what
	var piece := Piece.owner_of(shape)
	if piece == null:
		return
	var old: Material = shape.get("material") if shape is CSGPrimitive3D else shape.material_override
	var color := Color.WHITE
	if old is StandardMaterial3D:
		color = old.albedo_color
	elif old is ShaderMaterial and old.get_shader_parameter("base") != null:
		color = old.get_shader_parameter("base")
	else:
		return
	var file := str(piece.data.get("file", ""))
	if file in ["ferry.gd", "chopper.gd"] and shape.get_parent().get_parent() == piece.get_child(0):
		# Somebody's ball, which keeps its own colour.
		return
	var kind := _kind(piece, file, color)
	if kind == "metal" and shape.get_parent() is RigidBody3D:
		kind = "brass"
	if kind == "":
		return
	shape.set_meta("pier_done", true)
	if shape is MeshInstance3D:
		for i in 2:
			if piece.id.begins_with(["lighthouse-", "h2-tower-"][i]):
				_towers[i].append(shape)
	var moves: bool = file in ["carousel.gd", "swing_boat.gd", "ferry.gd", "chopper.gd"] or (file == "penny_falls.gd" and shape.get_parent() != piece.get_child(0))
	var look := _look(kind, color, false, moves, _rail_color(piece) if kind == "green" else Color.WHITE)
	if shape is CSGPrimitive3D:
		shape.set("material", look)
	else:
		shape.material_override = look


## The colour of the rails round a green.
func _rail_color(green: Piece) -> Color:
	var start := "green-rail-" if green.id == "green" else green.id.trim_suffix("green") + "rail-"
	for each in _course.get_children():
		if each is Piece and each.id.begins_with(start):
			return Color(str(each.data.get("color", "f2ece0")))
	return Color("f2ece0")


## What something is made of, going by what it is and its colour.
func _kind(piece: Piece, file: String, color: Color) -> String:
	if color.a < 1.0:
		return ""
	var id := piece.id
	var hex := color.to_html(false)
	if hex == "7cc46a" and id.ends_with("green"):
		return "green"
	if hex in ["5fae5a", "4f9d55", "7cc46a"]:
		return "turf"
	if hex == "2b2f36":
		return ""
	if hex in ["b78d5f"]:
		return "timber"
	match file:
		"pier_lane.gd":
			return "brass" if id == "h2-lane" else "paint"
		"penny_falls.gd":
			if hex == "5b8f86":
				return "baize"
			if hex == "3f8fc4":
				return "paint"
			return "gloss" if hex == "d9574a" else ("brass" if hex == "f3cf57" else "metal")
		"carousel.gd":
			return "brass" if hex == "e0b23a" else "gloss"
		"swing_boat.gd", "ferry.gd", "chopper.gd":
			return "gloss"
	if piece.data.get("type") == "surface" or hex == "e6cf9a":
		return "sand"
	if id == "lighthouse-lamp":
		return "bulb"
	if id == "rock" or id.begins_with("pad"):
		return "rough"
	if id.begins_with("stall-top") or "-flag" in id or "-pole" in id or piece.data.get("type") == "green":
		return "gloss"
	return "paint"


# ---- Models ----------------------------------------------------------------------

func _model(file: String) -> Mesh:
	if not _models.has(file):
		_models[file] = null
		var path := _course.gadget_folder.path_join("../models/pier-%s.glb" % file).simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var scene := document.generate_scene(state)
			for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[file] = each.mesh
			scene.free()
			for i in _models[file].get_surface_count():
				var kind: String = _models[file].surface_get_material(i).resource_name
				_models[file].surface_set_material(i, _look(kind, Color.WHITE, true, file in ["swing", "ferry", "carousel", "ship", "chopper"]))
		else:
			_course.problem.emit("The model pier-%s.glb doesn't work" % file)
			# It may only be half copied, so the next hole tries again.
			_models.erase(file)
			return null
	return _models[file]


## A lot of one model. The game never makes these see-through, so it is for anything that
## can't get between the camera and the ball, even if there's only one of it.
## They aren't MultiMeshes, because a graphics card has to get its paint ready once more for those.
func _many(file: String, places: Array[Transform3D], shadow := false) -> Array[Node3D]:
	var made: Array[Node3D] = []
	var mesh := _model(file)
	if mesh == null:
		return made
	for place in places:
		var shown := VisualInstance3D.new()
		shown.set_base(mesh.get_rid())
		var how := RenderingServer.SHADOW_CASTING_SETTING_ON if shadow else RenderingServer.SHADOW_CASTING_SETTING_OFF
		RenderingServer.instance_geometry_set_cast_shadows_setting(shown.get_instance(), how)
		shown.transform = place
		add_child(shown)
		made.append(shown)
	return made


func _scene() -> void:
	_sea = ShaderMaterial.new()
	_sea.shader = _shader(SEA)
	_sea.set_shader_parameter("lamps", _lamps())
	_sea.set_shader_parameter("dots", _speckle())
	if _ripples == null:
		_ripples = _make_ripples()
	_sea.set_shader_parameter("ripples", _ripples)
	var flat := PlaneMesh.new()
	flat.size = Vector2(1900, 1900)
	var water := MultiMesh.new()
	water.transform_format = MultiMesh.TRANSFORM_3D
	water.mesh = flat
	water.instance_count = 1
	water.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(-20, WATER, -40)))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = water
	shown.material_override = _sea
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	var here: Array[Transform3D] = [Transform3D.IDENTITY]
	_many("walk", here, true)
	_many("holes", here, true)
	_many("shore", here)
	# These two can hide the ball, so the game has to be able to make them see-through.
	_put(self, "arch")
	_put(self, "gap")
	for i in 2:
		_panes.append_array(_many("panes-%d" % (i + 1), here))
	_ship = Node3D.new()
	add_child(_ship)
	_many("ship", here)
	get_child(-1).reparent(_ship, false)
	_sails = _many("sail", _spread(SAILS))
	_buoys = _many("buoy", _spread(BUOYS))
	var none: Array[Transform3D] = []
	none.resize(GULLS)
	none.fill(Transform3D.IDENTITY)
	_gulls = _many("gull", none)
	_live()


func _spread(places: Array) -> Array[Transform3D]:
	var made: Array[Transform3D] = []
	for each: Vector3 in places:
		made.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * each.y), Vector3(each.x, WATER, each.z)))
	return made


static func _speckle() -> ImageTexture:
	if _dots == null:
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		var bytes := PackedByteArray()
		for i in 256 * 256:
			bytes.append(dice.randi() % 256)
		_dots = ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_R8, bytes))
	return _dots


## The slopes of some small waves, that fit together at the edges.
static func _make_ripples() -> ImageTexture:
	var rough := FastNoiseLite.new()
	rough.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rough.frequency = 0.02
	rough.fractal_octaves = 4
	var picture := rough.get_seamless_image(256, 256)
	picture.convert(Image.FORMAT_RGBA8)
	picture.bump_map_to_normal_map(9.0)
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


## Swaps the plain shapes of the things that move for their models.
func _dress(piece: Piece) -> void:
	for gone: String in GONE:
		if piece.id == gone or (gone == "h5-bulb" and piece.id.begins_with(gone)):
			piece.visible = false
	if piece.get_child_count() == 0:
		return
	var gadget := piece.get_child(0) as Node3D
	match str(piece.data.get("file", "")):
		"swing_boat.gd":
			_swap(gadget, "swing", [])
		"ferry.gd":
			_swap(gadget.get("_boat"), "ferry", [])
			if gadget.is_in_group("ride"):
				_ride = gadget
		"chopper.gd":
			_swap(gadget.get("_body"), "chopper", [gadget.get("_rope")])
			if not piece.data.get("scenery", false):
				_ride = gadget
		"carousel.gd":
			var turning: Node3D = gadget.get("_floor")
			for each in turning.get_children():
				if each is MeshInstance3D and (each.mesh is ArrayMesh or each.mesh is SphereMesh and each.position.y > 7.0):
					each.visible = each.mesh is SphereMesh
			_put(turning, "carousel")
			var horses: Array = gadget.get("_horses")
			for i in horses.size():
				_swap(horses[i], "", [])
				var horse := _put(horses[i], "horse")
				if horse:
					horse.scale = Vector3.ONE * 0.92
					for s in horse.mesh.get_surface_count():
						var part := ["coat", "mane", "saddle"].find(str(KINDS[horse.mesh.surface_get_material(s).get_shader_parameter("kind")]))
						if part >= 0:
							horse.set_surface_override_material(s, _look(["coat", "mane", "saddle"][part], Color(HORSES[i % HORSES.size()][part])))


func _put(on: Node3D, file: String) -> MeshInstance3D:
	var mesh := _model(file)
	if mesh == null:
		return null
	var made := MeshInstance3D.new()
	made.mesh = mesh
	on.add_child(made)
	return made


func _swap(on: Node3D, file: String, but: Array) -> void:
	if file != "" and _model(file) == null:
		return
	for each in on.get_children():
		if each is MeshInstance3D and not each in but:
			each.visible = false
	if file != "":
		_put(on, file)


# ---- What moves ------------------------------------------------------------------

func _process(delta: float) -> void:
	_live()
	for i in _panes.size():
		_fade_panes(i)
	if is_instance_valid(_ride):
		_set_day(_day + _travelled(delta))
	else:
		_set_day(_day)
	_burn(delta)


## When the game makes a tower see-through, its windows go the same way.
func _fade_panes(i: int) -> void:
	var tower: ShaderMaterial = null
	var most := 0.0
	for each: Variant in _towers[i]:
		if is_instance_valid(each) and each.material_override is ShaderMaterial:
			var much: Variant = each.material_override.get_shader_parameter("peek_amount")
			if much != null and much > most:
				most = much
				tower = each.material_override
	var id: RID = _panes[i].get_instance()
	if tower == null:
		for s in _clear[i].size():
			RenderingServer.instance_set_surface_override_material(id, s, RID())
		_clear[i].clear()
		return
	if _clear[i].is_empty():
		var mesh := _model("panes-%d" % (i + 1))
		for s in mesh.get_surface_count():
			_clear[i].append(Peek._see_through(mesh.surface_get_material(s)))
			RenderingServer.instance_set_surface_override_material(id, s, _clear[i][s].get_rid())
	for look: ShaderMaterial in _clear[i]:
		for key: String in ["peek_ball", "peek_up", "peek_amount"]:
			look.set_shader_parameter(key, tower.get_shader_parameter(key))


func _live() -> void:
	var now := float(_course.clock)
	if _ship:
		# Far away and in no hurry.
		_ship.position = Vector3(-70.0 - 22.0 * maxf(_shown, _day) - 0.5 * minf(now, 60.0), WATER + 0.2 * sin(now * 0.4), -310.0)
		_ship.rotation = Vector3(0, PI + 0.16, 0.004 * sin(now * 0.5))
	if _sails:
		for i in SAILS.size():
			var each: Vector3 = SAILS[i]
			var tack := now * 0.02 + i * 1.9
			var at := Vector3(each.x + 14.0 * sin(tack), WATER + 0.12 * sin(now * 1.1 + i), each.z + 5.0 * cos(tack))
			var turn := 0.35 * sin(tack) + (PI if i % 2 else 0.0)
			_sails[i].transform = Transform3D(Basis.from_euler(Vector3(0.07 * sin(now * 0.8 + i), turn, 0.03 * sin(now * 1.3 + i))).scaled(Vector3.ONE * each.y), at)
	if _buoys:
		for i in BUOYS.size():
			var each: Vector3 = BUOYS[i]
			_buoys[i].transform = Transform3D(Basis.from_euler(Vector3(0.16 * sin(now * 1.2 + i), 0, 0.14 * cos(now * 1.0 + i * 2))), Vector3(each.x, WATER + 0.1 * sin(now * 1.4 + i), each.z))
	if _gulls:
		for i in GULLS:
			var wide := 11.0 + 5.0 * (i % 4)
			var pace := (0.32 - 0.03 * (i % 4)) * (1.0 if i % 2 else -1.0)
			var turn := now * pace + i * 2.4
			var middle := Vector3(-20.0 + 24.0 * sin(i * 2.1), 11.0 + 1.7 * (i % 5) + 1.2 * sin(now * 0.3 + i), 4.0 - 14.5 * i)
			var at := middle + Vector3(cos(turn), 0, sin(turn)) * wide
			var ahead := Vector3(-sin(turn), 0, cos(turn)) * signf(pace)
			var lean := Basis(Vector3.BACK, -0.32 * signf(pace))
			_gulls[i].transform = Transform3D((Basis.looking_at(ahead) * lean).scaled(Vector3.ONE * (1.4 + 0.02 * i)), at)


## How far the ride to the next hole has got, from 0 to 1. The gadgets' own states.
func _travelled(delta: float) -> float:
	var state: int = _ride.get("_state")
	var time: float = _ride.get("_time")
	var file := str(Piece.owner_of(_ride).data.get("file"))
	if file == "ferry.gd":
		if state == 3:
			return smoothstep(0.0, 1.0, clampf(time / _ride.call("_long", _ride.get("_way")), 0.0, 1.0))
		return 1.0 if state > 3 else 0.0
	# The chopper: night falls while it lifts off, and once it is away the fireworks start.
	if state == 0:
		return 0.0
	_show += delta
	if state >= 3:
		_fireworks(delta)
	return smoothstep(0.0, 6.0, _show)


# ---- Fireworks -------------------------------------------------------------------

func _fireworks(delta: float) -> void:
	_next_burst -= delta
	if _next_burst > 0.0 or _show > 60.0:
		return
	_next_burst = _dice.randf_range(0.22, 0.75)
	if _bursts.is_empty():
		for i in 7:
			_bursts.append(_make_burst())
	for burst in _bursts:
		if burst.age > 2.6:
			burst.age = 0.0
			burst.size = _dice.randf_range(10.0, 19.0)
			burst.color = Color(BURSTS[_dice.randi() % BURSTS.size()])
			burst.node.position = Vector3(_dice.randf_range(-95, 55), _dice.randf_range(27, 45), _dice.randf_range(20, 62))
			burst.look.set_shader_parameter("color", burst.color)
			burst.look.set_shader_parameter("size", burst.size)
			return


## The fireworks only turn up in the last ride, so the game gets their look ready early.
func looks_later() -> Array[Material]:
	var look := ShaderMaterial.new()
	look.shader = _shader(BURST)
	return [look] as Array[Material]


func _make_sparks() -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 110:
		var way := Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()).normalized() * _dice.randf_range(0.82, 1.05)
		for k in 4:
			for corner: Vector2 in [Vector2(-1, k), Vector2(1, k), Vector2(1, k + 1), Vector2(-1, k), Vector2(1, k + 1), Vector2(-1, k + 1)]:
				tool.set_uv(Vector2(corner.x, corner.y / 4.0))
				tool.add_vertex(way)
	return tool.commit()


func _make_burst() -> Dictionary:
	if _sparks == null:
		_sparks = _make_sparks()
	var look := ShaderMaterial.new()
	look.shader = _shader(BURST)
	var node := MeshInstance3D.new()
	node.mesh = _sparks
	node.rotation.y = _dice.randf() * TAU
	node.material_override = look
	node.extra_cull_margin = 40.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return {"node": node, "look": look, "age": 9.0, "size": 14.0, "color": Color.WHITE}


## Sparks fly on, and the brightest one lights up the pier.
func _burn(delta: float) -> void:
	if _bursts.is_empty():
		return
	var flash := Vector3.ZERO
	var at := Vector3(0, 40, 0)
	for burst in _bursts:
		burst.age += delta
		burst.node.visible = burst.age < 2.6
		burst.look.set_shader_parameter("age", burst.age)
		var bright := _plain(burst.color) * 0.5 * exp(-3.0 * burst.age)
		if bright.length() > flash.length():
			flash = bright
			at = burst.node.position
	for look: ShaderMaterial in _looks.values() + [_sea]:
		look.set_shader_parameter("flash", flash)
		look.set_shader_parameter("flash_at", at)
