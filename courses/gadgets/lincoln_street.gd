extends Node3D
## Steep Hill in Lincoln, from the Jew's House up to Castle Hill square: the ground, every
## building, garden walls, railings where other streets lead off, and the things that stand in
## the street: the handrail, lamp posts, benches and trees. The shapes are in the
## .ground file next to the course, in real metres and made by hole-ideas/lincoln/game/
## make_street.py in the project folder. Everything is built `scale` times bigger than life,
## so that the ball looks small.

const BUILDINGS := """
shader_type spatial;
render_mode RENDER;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 0.9;
uniform float strong = 1.0;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform float bumps = 0.0;
// Where the glass is: 0 nowhere, 1 all of it, 2 where the paint is see-through.
uniform int glass = 0;
varying vec3 world;
// Soft blotches, about one for every whole step of p. Read from a picture, which is far cheaper than working them out.
float smoothly(vec3 p) {
	return texture(noise, vec2(p.x + p.z * 0.83, p.y + p.z * 0.31) / 64.0).r;
}
MIRROR
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 color = texture(picture, UV).rgb;
	float light = dot(color, vec3(0.3, 0.59, 0.11));
	if (bumps > 0.0) {
		// The dark lines between bricks and stones are dents.
		vec2 across = dFdx(UV);
		vec2 down = dFdy(UV);
		float near = 1.0 - smoothstep(0.002, 0.012, max(length(across), length(down)));
		if (near > 0.0) {
			float right = dot(texture(picture, UV + across).rgb, vec3(0.3, 0.59, 0.11)) - light;
			float below = dot(texture(picture, UV + down).rgb, vec3(0.3, 0.59, 0.11)) - light;
			vec3 to_right = dFdx(VERTEX);
			vec3 to_below = dFdy(VERTEX);
			vec3 r1 = cross(to_below, NORMAL);
			vec3 r2 = cross(NORMAL, to_right);
			float size = dot(to_right, r1);
			vec3 lean = sign(size) * (clamp(right, -0.3, 0.3) * r1 + clamp(below, -0.3, 0.3) * r2);
			NORMAL = normalize(abs(size) * NORMAL - bumps * near * lean);
		}
	}
	color *= COLOR.rgb;
	color = mix(vec3(dot(color, vec3(0.3, 0.59, 0.11))), color, strong) * tint.rgb;
	// Weather: walls are never one colour all over.
	float worn = smoothly(world * vec3(0.55, 0.3, 0.55)) * 0.6 + smoothly(world * vec3(2.1, 0.7, 2.1)) * 0.4;
	ALBEDO = color * mix(1.0, 0.74 + 0.5 * worn, step(0.001, bumps));
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	float pane = glass == 1 ? 1.0 : glass == 2 ? 1.0 - COLOR.a : 0.0;
	if (pane > 0.01) {
		vec4 shine = mirrored(normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz), normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), world);
		ALBEDO *= mix(1.0, 0.75, pane);
		EMISSION = shine.rgb * shine.a * pane;
		ROUGHNESS = mix(ROUGHNESS, 0.08, pane);
		SPECULAR = mix(SPECULAR, 0.6, pane);
	}
}
"""
## What glass shows of the street: the colour, and how much of it.
const MIRROR := """
vec4 mirrored(vec3 looking, vec3 out_of, vec3 at) {
	// Old glass is never quite flat, so each window shows its own bit of sky and rooftops.
	vec3 wavy = vec3(smoothly(at * 0.9), smoothly(at * 0.9 + 17.0), smoothly(at * 0.9 + 41.0)) - 0.5;
	vec3 back = reflect(looking, normalize(out_of + wavy * 0.16));
	float roofs = 0.26 + 0.22 * smoothly(vec3(back.x * 5.0, 0.0, back.z * 5.0) + floor(at * 0.2));
	vec3 sky = mix(vec3(0.70, 0.76, 0.80), vec3(0.25, 0.42, 0.68), smoothstep(0.2, 0.9, back.y));
	vec3 across_the_road = mix(vec3(0.10, 0.085, 0.07), vec3(0.23, 0.18, 0.135), smoothstep(-0.3, 0.3, back.y));
	return vec4(mix(across_the_road, sky, smoothstep(roofs - 0.03, roofs + 0.03, back.y)),
			0.07 + 0.93 * pow(1.0 - clamp(-dot(looking, out_of), 0.0, 1.0), 4.0));
}
"""
## The rooms behind the glass. There's nothing there: each pane knows where it sits in a room and how
## big the room is, and the line of sight is followed to the walls, or to one of the flat pictures
## hung in between, which hole-ideas/lincoln/shops/make_shops.py draws. Life-size metres.
## UV is along the room and up from its floor. COLOR is the kind of shop, how wide, leaded or not, how high.
const ROOMS := """
shader_type spatial;
uniform sampler2D shops : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec3 facing;
float smoothly(vec3 p) {
	return texture(noise, vec2(p.x + p.z * 0.83, p.y + p.z * 0.31) / 64.0).r;
}
MIRROR
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
}
// A picture 3 m wide and 2.4 m high from the sheet: which shop, which layer, and where on it.
vec4 hung(float kind, float layer, vec2 at, float lod) {
	vec2 on = vec2(fract(at.x / 3.0), 1.0 - clamp(at.y / 2.4, 0.0, 1.0));
	float edge = 0.004 * exp2(lod);
	on = clamp(on, vec2(edge), vec2(1.0 - edge));
	return textureLod(shops, (vec2(mod(kind, 8.0), floor(kind / 8.0) * 3.0 + layer) + on) / vec2(8.0, 6.0), lod);
}
void fragment() {
	const float DEEP = 3.2;
	vec3 out_of = normalize(facing);
	vec3 looking = normalize(world - CAMERA_POSITION_WORLD);
	vec3 along = normalize(vec3(out_of.z, 0.0, -out_of.x));
	vec3 way = vec3(dot(looking, along), looking.y, max(-dot(looking, out_of), 0.02));
	float kind = floor(COLOR.r * 255.0 / 16.0 + 0.5);
	vec2 room = vec2(COLOR.g * 16.0, COLOR.a * 4.0);
	vec3 from = vec3(UV, 0.0);
	float dot_size = max(length(dFdx(UV)), length(dFdy(UV)));
	float far = length(world - CAMERA_POSITION_WORLD) / 1.6;
	float side = ((way.x > 0.0 ? room.x : 0.0) - from.x) / (abs(way.x) < 0.0001 ? 0.0001 : way.x);
	float flat_ = ((way.y > 0.0 ? room.y : 0.0) - from.y) / (abs(way.y) < 0.0001 ? 0.0001 : way.y);
	float end = DEEP / way.z;
	float reach = min(end, min(side, flat_));
	vec3 hit = from + way * reach;
	float lod = clamp(log2(dot_size * (far + reach) / far * 170.0), 0.0, 5.0);
	float shift = 1.5 - room.x * 0.5;
	vec3 color;
	if (reach == flat_) {
		float board = step(0.04, fract(hit.x / 0.16)) * (0.8 + 0.4 * fract(sin(floor(hit.x / 0.16) * 12.9) * 437.5));
		color = way.y > 0.0 ? vec3(0.62, 0.57, 0.48) : vec3(0.23, 0.14, 0.08) * mix(board, 0.95, clamp(lod * 0.4, 0.0, 1.0));
	} else if (reach == end) {
		color = hung(kind, 0.0, vec2(hit.x + shift, hit.y), lod).rgb;
	} else {
		color = hung(kind, 0.0, vec2(hit.z, hit.y), lod).rgb * 0.62;
	}
	color *= mix(1.0, 0.62, hit.z / DEEP);
	// What stands in the room, then what's in the window.
	for (int i = 0; i < 2; i++) {
		float in_ = i == 0 ? 1.5 : 0.28;
		vec3 there = from + way * (in_ / way.z);
		if (there.x > 0.0 && there.x < room.x && there.y > 0.0 && there.y < 2.4) {
			vec4 thing = hung(kind, i == 0 ? 1.0 : 2.0, vec2(there.x + shift, there.y), lod);
			color = mix(color, thing.rgb * (i == 0 ? 0.85 : 1.0), thing.a);
		}
	}
	if (COLOR.b > 0.5) {
		vec2 lattice = abs(fract(vec2(UV.x / 0.13 + UV.y / 0.17, UV.x / 0.13 - UV.y / 0.17)) - 0.5);
		float thin = max(fwidth(UV.x / 0.13 + UV.y / 0.17), 0.02);
		color = mix(color, vec3(0.16, 0.165, 0.17), (1.0 - smoothstep(0.05, 0.05 + thin, min(lattice.x, lattice.y))) * clamp(0.16 / thin, 0.0, 1.0));
	}
	vec4 shine = mirrored(looking, out_of, world);
	ALBEDO = vec3(0.02);
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = mix(color * color * 0.45 + color * 0.72, shine.rgb, clamp(shine.a, 0.0, 1.0));
}
"""
## Setts down the middle, flagstones along the shops, and plain ground further off.
const GROUND := """
shader_type spatial;
uniform sampler2D paint : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform sampler2D dice : filter_nearest, repeat_enable;
uniform vec2 corner;
uniform vec2 reach;
uniform float scale = 1.0;
varying vec3 world;
// Four numbers that belong to one stone, read from a picture of nothing but dice.
vec4 rolled(vec2 cell) {
	return texelFetch(dice, ivec2(cell) & ivec2(127), 0);
}
float smoothly(vec2 p) {
	return texture(noise, p / 64.0).r;
}
// The same where only some dots need it. How far off it is has to be given: the size of a dot, times what p was.
float softly(vec2 p, float dot_size) {
	return textureLod(noise, p / 64.0, log2(max(dot_size * 4.0, 0.001))).r;
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / scale;
}
// Which stone a dot is on. at is where it is from the middle of the stone, in metres.
vec2 stone(vec2 p, vec2 size, out vec2 at) {
	vec2 cell = p / size;
	float row = floor(cell.y);
	cell.x += 0.5 * mod(row, 2.0) + 0.35 * rolled(vec2(row, 5.0)).r;
	at = (fract(cell) - 0.5) * size;
	return floor(cell);
}
// How far each dot is from the edge of its stone, two numbers of the stone's own, and how clear stones are from here.
vec4 rounded(vec2 p, vec2 size, float blur, out vec2 lean) {
	vec2 at;
	vec2 cell = stone(p, size, at);
	float clear = 1.0 - smoothstep(0.3, 0.9, blur / size.y);
	vec2 edge = 0.5 * size - abs(at);
	lean = sign(at) * vec2(1.0 - smoothstep(0.0, 0.05, edge.x), 1.0 - smoothstep(0.0, 0.05, edge.y)) * clear;
	return vec4(min(edge.x, edge.y), rolled(cell).rg, clear);
}
// Setts are worn to cushions with sunken joints. How high a dot stands, 0 to 1, and which way it leans.
const vec2 SETT = vec2(0.21, 0.125);
float cushion(vec2 p) {
	vec2 at;
	vec4 own = rolled(stone(p, SETT, at));
	// Every one is cut a little differently, and its corners are worn off.
	vec2 half_ = SETT * 0.5 - vec2(0.004, 0.003) - 0.005 * own.ba;
	vec2 q = abs(at) - half_ + 0.028;
	float out_ = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.028;
	float top = 1.0 - smoothstep(-0.026, 0.006, out_);
	float dome = 1.0 - 0.22 * dot(at / SETT, at / SETT) * 4.0;
	return top * dome * (0.82 + 0.18 * fract(own.b * 7.0 + own.a * 5.0));
}
void fragment() {
	vec2 p = world.xz;
	vec4 here = texture(paint, (p - corner) / reach);
	// The distance to the walls comes in coarse steps, so it's smoothed over a little.
	vec2 dot_ = 0.8 / vec2(textureSize(paint, 0));
	vec2 spot = (p - corner) / reach;
	float wall = 0.625 * (texture(paint, spot + dot_).r + texture(paint, spot - dot_).r + texture(paint, spot + vec2(dot_.x, -dot_.y)).r + texture(paint, spot + vec2(-dot_.x, dot_.y)).r);
	// Pavements squeeze up where the street is narrow.
	float side = 1.3 * here.a;
	// York stone along the walls of the street, a kerb, a drain of long setts, and setts in the middle.
	float street = smoothstep(-41.0, -40.0, p.y);
	float wave = 0.02 * smoothly(p * 0.8);
	float path = (1.0 - smoothstep(side - 0.03, side, wall + wave)) * street;
	float kerb = (1.0 - smoothstep(side + 0.13, side + 0.16, wall + wave)) * street - path;
	float patches = smoothly(p * 0.45) * 0.6 + smoothly(p * 1.7) * 0.4;
	vec2 lean = vec2(0.0);
	vec2 lean_flag = vec2(0.0);
	float blur = max(length(dFdx(p)), length(dFdy(p)));
	vec2 on = p + 0.02 * vec2(smoothly(p * 3.0), smoothly(p * 3.0 + 9.0));
	float close = (1.0 - smoothstep(0.012, 0.035, blur)) * (1.0 - path) * (1.0 - kerb) * smoothstep(0.4, 0.6, here.g);
	float height = 1.0;
	if (close > 0.0) {
		// Follow the line of sight down into the joints until it meets a stone.
		vec3 looking = normalize(world - CAMERA_POSITION_WORLD / scale);
		vec2 slide = looking.xz / max(-looking.y, 0.2) * 0.03 * close / 7.0;
		float under = 1.0;
		height = cushion(on);
		float before = 0.0;
		for (int i = 0; i < 7 && under > height; i++) {
			before = under - height;
			on += slide;
			under -= 1.0 / 7.0;
			height = cushion(on);
		}
		// Between the last two places, where the line and the stone cross.
		float past = max(height - under, 0.0);
		on -= slide * past / max(past + before, 0.001);
		height = cushion(on);
	}
	float hard = smoothstep(0.4, 0.6, here.g);
	vec4 sett = vec4(0.0);
	vec4 flag = vec4(0.0);
	float joint = 0.0;
	vec3 paved = vec3(0.0);
	vec3 rest = vec3(0.0);
	if (hard > 0.0) {
		vec3 dirt = mix(vec3(0.085, 0.075, 0.055), vec3(0.09, 0.115, 0.04), smoothstep(0.45, 0.75, patches));
		if (path < 1.0) {
			sett = rounded(on, SETT, blur, lean);
			if (close > 0.0) {
				float e = max(blur, 0.003);
				vec2 falls = (height - vec2(cushion(on + vec2(e, 0.0)), cushion(on + vec2(0.0, e)))) * 0.03 / e;
				lean = mix(lean, clamp(falls, vec2(-1.6), vec2(1.6)), close);
			}
			vec3 granite = mix(vec3(0.215, 0.195, 0.165), vec3(0.40, 0.365, 0.30), mix(0.5, sett.y, sett.w));
			granite = mix(granite, vec3(0.28, 0.20, 0.155), step(0.86, sett.z) * sett.w * 0.8);
			granite = mix(granite, vec3(0.17, 0.175, 0.175), step(sett.z, 0.12) * sett.w * 0.7);
			joint = mix((1.0 - smoothstep(0.004, 0.02, sett.x)) * sett.w, 1.0 - smoothstep(0.05, 0.3, height), close);
			granite = mix(granite, dirt, joint * 0.9);
			if (sett.w < 1.0) {
				// Too far off to see single setts, rows and clumps of them still show.
				granite = mix(granite, dirt * 1.8, 0.16 * (1.0 - sett.w));
				float rows = softly(vec2(p.x * 1.3, p.y * 6.5), blur * 6.5) * 0.5 + softly(vec2(p.x * 3.1 + 7.0, p.y * 3.3), blur * 3.3) * 0.5;
				granite *= mix(1.0, 0.66 + 0.68 * rows, 1.0 - sett.w);
			}
			if (sett.w > 0.0) {
				// Chisel marks and grit.
				granite *= mix(1.0, (0.8 + 0.4 * softly(on * 60.0, blur * 60.0)) * (0.86 + 0.28 * softly(on * 190.0, blur * 190.0)), sett.w);
			}
			if (sett.w < 1.0) {
				vec2 lean_far;
				vec4 far = rounded(p + 3.1, vec2(0.5, 0.42), blur, lean_far);
				float beyond = (1.0 - sett.w) * far.w;
				granite *= mix(1.0, 0.74 + 0.52 * far.y, beyond);
				granite = mix(granite, dirt * 1.3, (1.0 - smoothstep(0.012, 0.06, far.x)) * beyond * 0.55);
			}
			paved = granite;
		}
		if (path > 0.0) {
			flag = rounded(p.yx + 0.3, vec2(0.85, 0.6), blur, lean_flag);
			vec3 slab = mix(vec3(0.34, 0.31, 0.255), vec3(0.47, 0.43, 0.355), mix(0.5, flag.y, flag.w));
			slab = mix(slab, vec3(0.13, 0.115, 0.09), (1.0 - smoothstep(0.003, 0.014, flag.x)) * flag.w * 0.85);
			slab *= 0.9 + 0.2 * softly(p * 11.0, blur * 11.0);
			paved = mix(paved, slab, path);
		}
		if (kerb > 0.0) {
			float ends = 1.0 - smoothstep(0.0, 0.012, abs(fract(p.y / 0.9) - 0.5) * 0.9 - 0.438);
			paved = mix(paved, vec3(0.43, 0.41, 0.36) * (0.9 + 0.2 * softly(p * 9.0, blur * 9.0)) * mix(0.55, 1.0, ends), kerb);
		}
		float gutter = smoothstep(side + 0.14, side + 0.17, wall + wave) * (1.0 - smoothstep(side + 0.25, side + 0.37, wall + wave)) * street;
		paved *= 1.0 - 0.35 * gutter;
		paved *= 0.74 + 0.5 * patches;
		// Less sky reaches the foot of a wall.
		paved *= mix(0.55, 1.0, smoothstep(0.0, 0.55, wall));
	}
	if (hard < 1.0) {
		vec2 blades = p * vec2(9.0, 7.0);
		rest = mix(vec3(0.075, 0.125, 0.03), vec3(0.17, 0.22, 0.07), softly(p * 0.35, blur * 0.35) * 0.6 + 0.4 * softly(blades, blur * 9.0));
		rest = mix(rest, vec3(0.13, 0.10, 0.065), smoothstep(0.62, 0.8, softly(p * 0.6 + 4.0, blur * 0.6)) * 0.6);
		rest *= 0.8 + 0.4 * softly(p * 23.0, blur * 23.0);
	}
	// Setts are worn round, and light doesn't get down between them.
	float down_in = mix(mix((1.0 - smoothstep(0.0, 0.03, sett.x)) * sett.w, 1.0 - smoothstep(0.1, 0.75, height), close), (1.0 - smoothstep(0.0, 0.015, flag.x)) * flag.w * 0.7, path) * hard * (1.0 - kerb);
	ALBEDO = mix(rest, paved, hard) * (1.0 - 0.45 * down_in);
	AO = 1.0 - 0.6 * down_in;
	AO_LIGHT_AFFECT = 0.4;
	vec2 tip = mix(lean * 0.95, vec2(lean_flag.y, lean_flag.x) * 0.45, path) * hard * (1.0 - kerb);
	tip += (vec2(sett.y, sett.z) - 0.5) * 0.22 * sett.w * (1.0 - path) * hard;
	tip += (vec2(smoothly(p * 6.0), smoothly(p * 6.0 + 31.0)) - 0.5) * 0.16;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tip.x, 0.0, tip.y, 0.0)).xyz);
	ROUGHNESS = mix(0.95, mix(0.62, 0.75, path) + 0.25 * joint * (1.0 - path), hard);
	SPECULAR = 0.35;
}
"""
## Old garden brick with a few courses that lean, and stone on top.
const BRICK := """
shader_type spatial;
varying vec3 here;
varying vec3 facing;
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / 1.6;
	facing = NORMAL;
}
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 at = vec2(abs(here.x) + here.z, here.y);
	vec2 size = vec2(0.225, 0.075);
	vec2 p = at / size;
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 blur = fwidth(p);
	float clear = 1.0 - smoothstep(0.35, 1.0, max(blur.x, blur.y));
	vec2 edge = min(fract(p), 1.0 - fract(p)) * size;
	float gap = (1.0 - smoothstep(0.004, 0.009 + blur.y * 0.03, min(edge.x, edge.y))) * clear;
	float one = mix(0.5, some(p), clear);
	vec3 brick = mix(vec3(0.20, 0.085, 0.055), vec3(0.42, 0.185, 0.11), one);
	brick = mix(brick, vec3(0.12, 0.075, 0.065), step(0.88, some(p + 31.0)) * clear * 0.8);
	brick = mix(brick, vec3(0.42, 0.375, 0.30), gap * 0.75);
	float worn = smoothly(at * 0.9) * 0.6 + smoothly(at * 3.7) * 0.4;
	brick *= 0.68 + 0.6 * worn;
	brick = mix(brick, vec3(0.10, 0.12, 0.045), smoothstep(0.62, 0.85, smoothly(at * 1.3 + 7.0)) * 0.45);
	ALBEDO = brick;
	ROUGHNESS = 0.93;
}
"""
const COPING := """
shader_type spatial;
varying vec3 here;
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / 1.6;
}
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
void fragment() {
	float along = (here.x + here.z) / 0.7;
	vec3 stone = mix(vec3(0.29, 0.265, 0.21), vec3(0.42, 0.38, 0.30), some(vec2(along, 3.0)));
	stone *= 0.8 + 0.4 * some(vec2(here.x + here.z, here.y) * 40.0);
	ALBEDO = stone * mix(0.5, 1.0, smoothstep(0.0, 0.02, min(fract(along), 1.0 - fract(along))));
	ROUGHNESS = 0.95;
}
"""
## Leaves are cards with a cut-out picture. They let some light through and stir in the wind.
const LEAVES := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 shade;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.xz += 0.035 * vec2(sin(TIME * 1.3 + at.x * 0.7 + at.y), cos(TIME * 1.1 + at.z * 0.8)) * clamp(VERTEX.y * 0.12, 0.0, 1.0);
	shade = COLOR.rgb;
}
void fragment() {
	vec4 leaf = texture(picture, UV);
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float grey = dot(leaf.rgb, vec3(0.3, 0.59, 0.11));
	ALBEDO = mix(vec3(grey), leaf.rgb, 0.78) * shade * vec3(0.66, 0.6, 0.62);
	BACKLIGHT = leaf.rgb * vec3(0.16, 0.18, 0.05);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
"""
## The green paint of Lincoln's lamps and railings.
const GREEN_PAINT := Color("0f4a35")
const BLACK_PAINT := Color("151617")

## Materials by name: how strong their colours are, a tint, and how deep the joints between the stones.
const TONES := {
	"brick": [0.5, Color(0.86, 0.9, 0.8), 0.05],
	"lincoln bond": [0.62, Color(0.92, 0.9, 0.86), 0.05],
	"lincoln limestone": [0.95, Color(0.86, 0.79, 0.66), 0.06],
	"rolled lead": [0.35, Color(0.6, 0.61, 0.62), 0.0],
	"rubble": [0.85, Color(0.95, 0.95, 0.95), 0.06],
	"limestone": [0.85, Color(0.95, 0.95, 0.95), 0.06],
	"stock": [0.72, Color(0.88, 0.86, 0.85), 0.05],
	"stone": [0.72, Color(0.9, 0.9, 0.9), 0.07],
	"pantiles": [0.75, Color(0.9, 0.92, 0.95), 0.05],
	"tiles": [0.6, Color(0.78, 0.76, 0.74), 0.05],
	"slate": [1.0, Color.WHITE, 0.04],
	"white": [1.0, Color(0.93, 0.93, 0.93), 0.03],
	"render": [1.0, Color(0.93, 0.93, 0.93), 0.03],
	"pale": [1.0, Color(0.95, 0.95, 0.95), 0.03],
}

## How long a stretch of street is drawn as one, in the game's metres.
const BLOCK := 40.0
## Trees this far away are drawn with fewer leaves.
const SIMPLER := 55.0

## Which materials are windows, or have windows in them: see `glass` in BUILDINGS.
const GLASS := {"leaded glass": 1, "shop glass": 1, "quarries": 1, "plain": 2}

## How wide a piece of the street is hidden from or shown at once, in the game's metres.
const LOT := 9.0
## How far round a camera inside a house nothing is hidden.
const INSIDE := 24.0

## Kept between holes, since reading the buildings takes a moment.
static var _scenes := {}
static var _looks := {}
static var _blotches: Texture2D
static var _rolls: Texture2D
static var _shops: Texture2D


var _course: Course
var _scale := 1.0
## Where a ball may lie, and how long each has been anywhere else.
var _inside: Image
var _corner := Vector2.ZERO
var _reach := Vector2.ONE
var _outside := {}
var _gathered := {}
## The hiding boxes, a few neighbours at a time: {"hider", "around"}.
var _hiders: Array[Dictionary] = []
## How high they reach over each metre of ground they cover.
var _houses := {}
var _look_again := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	var file := _course.ground(str(piece.data.get("shapes", "")))
	if file.is_empty():
		_course.problem.emit("The ground file for %s doesn't work" % piece.id)
		return
	_scale = float(file.scale)
	if _shops == null:
		var sheet := Image.load_from_file(_course.gadget_folder.path_join("../textures/lincoln-shops.webp").simplify_path())
		if sheet:
			sheet.generate_mipmaps()
			_shops = ImageTexture.create_from_image(sheet)
		else:
			_course.problem.emit("The picture of what's in Lincoln's shops is missing")
	_corner = Vector2(file.paint.at[0], file.paint.at[1])
	_reach = Vector2(file.paint.size[0], file.paint.size[1])
	_inside = Image.new()
	_inside.load_png_from_buffer(Marshalls.base64_to_raw(file.paint.png))
	var ground := _shader(GROUND)
	ground.set_shader_parameter("paint", ImageTexture.create_from_image(_inside))
	ground.set_shader_parameter("corner", _corner)
	ground.set_shader_parameter("reach", _reach)
	ground.set_shader_parameter("scale", _scale)
	ground.set_shader_parameter("noise", _noise())
	ground.set_shader_parameter("dice", _dice())
	_land(file.near, ground, file.green)
	_land(file.far, ground)
	_walls(file.solid)
	_fence(file.fence)
	_furnish(_course.gadget_folder.path_join("../models/" + str(piece.data.get("things", ""))).simplify_path(), file.get("things", []))
	for model: String in piece.data.get("models", []):
		var path := _course.gadget_folder.path_join("../models/" + model).simplify_path()
		if not _add_buildings(path, file.lift):
			_course.problem.emit("The model %s doesn't work" % model)
	_show_gathered()
	_hide_behind(file.get("hide", []))
	if "buildings" in _course:
		_course.buildings.append(_indoors)


## Whether a place is inside a house, for the camera.
func _indoors(at: Vector3) -> bool:
	return at.y <= float(_houses.get(Vector2i(floori(at.x / _scale), floori(at.z / _scale)), -INF))


## Boxes that fit inside the houses, made by hole-ideas/lincoln/game/make_hiders.py. Whatever
## is wholly behind them isn't drawn. Its shadow still is.
func _hide_behind(boxes: Array) -> void:
	if boxes.is_empty():
		return
	var lots := {}
	for each: Array in boxes:
		var box := AABB(Vector3(each[0], each[4], each[1]) * _scale, Vector3(each[2], each[5] - each[4], each[3]) * _scale)
		for x in int(each[2]):
			for z in int(each[3]):
				var cell := Vector2i(int(each[0]) + x, int(each[1]) + z)
				_houses[cell] = maxf(_houses.get(cell, -INF), box.end.y)
		var middle := box.get_center() / LOT
		var lot := Vector2i(floori(middle.x), floori(middle.z))
		if not lots.has(lot):
			lots[lot] = []
		lots[lot].append(box)
	for lot: Vector2i in lots:
		var dots := PackedVector3Array()
		var corners := PackedInt32Array()
		var around: AABB = lots[lot][0]
		for box: AABB in lots[lot]:
			around = around.merge(box)
			var first := dots.size()
			for i in 8:
				dots.append(box.get_endpoint(i))
			# Its four sides and its top. Nobody sees one from below.
			for side: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5], [2, 3, 7, 6]]:
				var a: int = first + side[0]
				var b: int = first + side[1]
				var c: int = first + side[2]
				var d: int = first + side[3]
				corners.append_array([a, b, c, a, c, d])
		var shape := ArrayOccluder3D.new()
		shape.set_arrays(dots, corners)
		var hider := OccluderInstance3D.new()
		hider.occluder = shape
		add_child(hider)
		_hiders.append({"hider": hider, "around": around})


## Houses hide nothing where a wall between you and the ball is see-through, nor round the
## camera when it's inside one. The rest go on hiding what's behind them, or the whole street
## would be drawn. Everything has to be there while the hole is being got ready behind the cover.
func _process(delta: float) -> void:
	if _hiders.is_empty():
		return
	var game := _course.get_parent() as Sandbox
	var eye := get_viewport().get_camera_3d()
	var on := eye != null and not (game and game.cover.down())
	if get_viewport().use_occlusion_culling != on:
		get_viewport().use_occlusion_culling = on
	_look_again -= delta
	if not on or _look_again > 0.0:
		return
	_look_again = 0.08
	var from := eye.global_position
	var to := from
	var wide := -1.0
	if _indoors(from):
		wide = INSIDE
	elif game and is_instance_valid(game.ball) and not game.peek._faded.is_empty():
		to = game.ball.global_position
		# As wide as the window that scripts/peek.gd makes, and a bit.
		wide = from.distance_to(to) + 1.5
	for each in _hiders:
		var hides: bool = wide < 0.0 or (each.around as AABB).grow(wide).intersects_segment(from, to) == null
		if each.hider.visible != hides:
			each.hider.visible = hides


func _exit_tree() -> void:
	if not _hiders.is_empty():
		get_viewport().use_occlusion_culling = false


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


## Blotches with a step of one dot: 64 of them across, four dots each.
static func _noise() -> Texture2D:
	if _blotches == null:
		var picks := RandomNumberGenerator.new()
		picks.seed = 5
		var dots := Image.create_empty(64, 64, false, Image.FORMAT_L8)
		for y in 64:
			for x in 64:
				dots.set_pixel(x, y, Color.from_hsv(0, 0, picks.randf()))
		var made := Image.create_empty(256, 256, false, Image.FORMAT_L8)
		for y in 256:
			for x in 256:
				var i := Vector2i(x / 4, y / 4)
				var f := Vector2(smoothstep(0.0, 1.0, x % 4 / 4.0), smoothstep(0.0, 1.0, y % 4 / 4.0))
				var top := lerpf(dots.get_pixel(i.x, i.y).r, dots.get_pixel((i.x + 1) % 64, i.y).r, f.x)
				var low := lerpf(dots.get_pixel(i.x, (i.y + 1) % 64).r, dots.get_pixel((i.x + 1) % 64, (i.y + 1) % 64).r, f.x)
				made.set_pixel(x, y, Color.from_hsv(0, 0, lerpf(top, low, f.y)))
		made.generate_mipmaps()
		_blotches = ImageTexture.create_from_image(made)
	return _blotches


## 128 by 128 dots of four chance numbers each.
static func _dice() -> Texture2D:
	if _rolls == null:
		var picks := RandomNumberGenerator.new()
		picks.seed = 11
		var dots := PackedByteArray()
		dots.resize(128 * 128 * 4)
		for i in dots.size():
			dots[i] = picks.randi() % 256
		_rolls = ImageTexture.create_from_image(Image.create_from_data(128, 128, false, Image.FORMAT_RGBA8, dots))
	return _rolls


## Small shapes that share a material and a stretch of street are drawn as one, see _show_gathered.
func _gather(mesh: Mesh, at: Transform3D, look: Material) -> void:
	var key := [look, Vector2i((Vector2(at.origin.x, at.origin.z) / BLOCK).floor())]
	if not _gathered.has(key):
		_gathered[key] = SurfaceTool.new()
	_gathered[key].append_from(mesh, 0, at)


func _show_gathered() -> void:
	for key: Array in _gathered:
		var shown := MeshInstance3D.new()
		shown.mesh = _gathered[key].commit()
		shown.set_meta("house", true)
		shown.material_override = key[0]
		add_child(shown)
	_gathered.clear()


func _shader(code: String) -> ShaderMaterial:
	if not _looks.has(code):
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = code.replace("\nMIRROR\n", MIRROR)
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
	# One green in line with the squares, or several that may be turned, as [x, y, z, half as wide, degrees].
	var turned: Array[Transform2D] = []
	if green and green[0] is Array:
		for each: Array in green:
			turned.append(Transform2D(-deg_to_rad(each[4]), Vector2(each[0], each[2])).affine_inverse().scaled(Vector2.ONE / (float(each[3]) - 0.1)))
	elif green:
		hole = Rect2(green[0] - green[3], green[2] - green[3], green[3] * 2.0, green[3] * 2.0)
	for j in rows.size() - 1:
		var wanted: String = from.blocks[j / block]
		for i in columns - 1:
			if wanted[i / block] == "0" or hole.has_point(corner + Vector2(i + 0.5, j + 0.5) * step):
				continue
			if turned and _under(turned, corner + Vector2(i, j) * step, step):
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
	Build.mesh(self, sheet, Vector3.ZERO, look).set_meta("ground", true)
	if green:
		var body := StaticBody3D.new()
		add_child(body)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(sheet.get_faces())
		Build.collision(body, shape)


## Whether a square of ground lies wholly under one of the greens.
static func _under(greens: Array[Transform2D], at: Vector2, step: float) -> bool:
	for green in greens:
		var all := true
		for each: Vector2 in [Vector2.ZERO, Vector2(step, 0), Vector2(0, step), Vector2(step, step)]:
			var there := green * (at + each)
			all = all and absf(there.x) < 1.0 and absf(there.y) < 1.0
		if all:
			return true
	return false


## Every building is a solid block, as far as the ball can tell.
func _walls(solid: Array) -> void:
	for each: Dictionary in solid:
		var outline := PackedVector2Array()
		for at: Array in each.outline:
			outline.append(Vector2(at[0], at[1]) * _scale)
		var body := StaticBody3D.new()
		body.name = str(each.name)
		add_child(body)
		var parts := _parts(outline)
		for part in parts:
			var corners := PackedVector3Array()
			for at in part:
				corners.append(Vector3(at.x, each.y[0] * _scale, at.y))
				corners.append(Vector3(at.x, each.y[1] * _scale, at.y))
			var shape := ConvexPolygonShape3D.new()
			shape.points = corners
			Build.collision(body, shape)


## An outline cut into pieces without hollows. Godot gives up on a few of them, and those go in as triangles.
func _parts(outline: PackedVector2Array) -> Array[PackedVector2Array]:
	var parts: Array[PackedVector2Array] = []
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var cut := Geometry2D.triangulate_polygon(outline)
	for i in range(0, cut.size(), 3):
		parts.append(PackedVector2Array([outline[cut[i]], outline[cut[i + 1]], outline[cut[i + 2]]]))
	return parts


## Garden walls of brick, and railings across the ends of other streets. The solid part goes
## down into the ground, so nothing slips under, and each piece leans with the hill.
func _fence(pieces: Array) -> void:
	var brick := _shader(BRICK)
	var coping := _shader(COPING)
	var iron := Build.material(BLACK_PAINT)
	for from: Dictionary in pieces:
		var long := float(from.long) * _scale
		var body := StaticBody3D.new()
		body.position = Vector3(from.at[0], from.at[1], from.at[2]) * _scale
		body.rotation.y = deg_to_rad(from.turn)
		add_child(body)
		var lean := body.transform * Transform3D(Basis(Vector3.BACK, deg_to_rad(from.tilt)), Vector3.ZERO)
		var is_wall: bool = from.kind == "wall"
		var high := (1.75 if is_wall else 1.15) * _scale
		var thick := (0.4 if is_wall else 0.3) * _scale
		var solid := Build.collision(body, Build.box_shape(Vector3(long + 0.12, high * 2.0, thick)))
		solid.rotation.z = deg_to_rad(from.tilt)
		# Only what's outside the houses is drawn.
		if from.has("shows"):
			long = (float(from.shows[1]) - float(from.shows[0])) * _scale
			if long < 0.1:
				continue
			lean = lean * Transform3D(Basis.IDENTITY, Vector3((float(from.shows[0]) + float(from.shows[1])) / 2.0 * _scale, 0, 0))
		if is_wall:
			_gather(Build.box_mesh(Vector3(long + 0.06, high * 1.6, thick - 0.06)), lean * Transform3D(Basis.IDENTITY, Vector3(0, high * 0.2 - 0.06, 0)), brick)
			_gather(Build.box_mesh(Vector3(long + 0.1, 0.12, thick + 0.1)), lean * Transform3D(Basis.IDENTITY, Vector3(0, high - 0.06, 0)), coping)
			continue
		# A low kerb with iron railings on it.
		_gather(Build.box_mesh(Vector3(long + 0.06, 0.9, thick)), lean * Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0)), coping)
		for each: float in [0.24, 0.93]:
			_gather(Build.box_mesh(Vector3(long + 0.06, 0.05, 0.07)), lean * Transform3D(Basis.IDENTITY, Vector3(0, high * each, 0)), iron)
		var bar := Build.box_mesh(Vector3(0.035, high * 0.88, 0.035))
		var count := maxi(1, roundi(long / 0.21))
		for i in count:
			_gather(bar, lean * Transform3D(Basis.IDENTITY, Vector3(((i + 0.5) / count - 0.5) * long, high * 0.6, 0)), iron)


## Everything that stands in the street, one model for each kind.
func _furnish(path: String, things: Array) -> void:
	if things.is_empty() or not _read(path):
		if not things.is_empty():
			_course.problem.emit("The street furniture for Lincoln is missing")
		return
	var shapes := {}
	for part: Array in _scenes[path]:
		shapes[part[2]] = part[0]
	var places := {}
	var rail := Build.material(BLACK_PAINT)
	for i in things.size():
		var thing: Dictionary = things[i]
		var at := Vector3(thing.at[0], thing.at[1], thing.at[2]) * _scale
		var turn := Basis(Vector3.UP, deg_to_rad(float(thing.get("turn", 0.0)))).scaled(Vector3.ONE * _scale)
		var kinds := PackedStringArray([thing.kind])
		match str(thing.kind):
			"rail":
				kinds = ["post"]
				var to := Vector3(thing.to[0], thing.to[1], thing.to[2]) * _scale
				_gather(Build.cylinder_mesh(0.03 * _scale, at.distance_to(to)), Transform3D(Basis(Quaternion(Vector3.UP, (to - at).normalized())), (at + to) / 2.0 + Vector3(0, 0.95 * _scale, 0)), rail)
				_solid(at, Vector3(0.14, 2.2, 0.14), turn)
			"post":
				_solid(at, Vector3(0.14, 2.2, 0.14), turn)
			"lamp":
				_solid(at, Vector3(0.3, 6.0, 0.3), turn)
			"bench":
				_solid(at + turn * Vector3(0, 0, 0.27), Vector3(1.75, 1.6, 0.62), turn)
			"bin":
				_solid(at + turn * Vector3(0, 0, 0.26), Vector3(0.6, 2.4, 0.56), turn)
			"board":
				_solid(at, Vector3(0.6, 1.9, 0.48), turn)
			"tree":
				var which := "tree3" if thing.get("far", false) else "tree" if i % 3 else "tree2"
				kinds = [which + "-wood", which + "-leaves"]
				turn = Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * _scale * float(thing.tall) / 11.0)
		for kind in kinds:
			var key := [kind, Vector2i((Vector2(at.x, at.z) / BLOCK / 1.5).floor())]
			if not places.has(key):
				places[key] = []
			places[key].append(Transform3D(turn, at))
	for key: Array in places:
		var kind: String = key[0]
		var mesh: Mesh = shapes.get(kind)
		if mesh == null:
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = places[key].size()
		for i in many.instance_count:
			many.set_instance_transform(i, places[key][i])
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		add_child(shown)
		if not kind.begins_with("tree"):
			continue
		shown.material_override = _leaves(mesh) if kind.ends_with("leaves") else null
		if kind.begins_with("tree3"):
			continue
		# Leaves are slow to draw, so further off each tree is a simpler one.
		shown.visibility_range_end = SIMPLER
		var simple: Mesh = shapes.get("tree3-" + kind.get_slice("-", 1))
		var others := many.duplicate() as MultiMesh
		others.mesh = simple
		var far := MultiMeshInstance3D.new()
		far.multimesh = others
		far.material_override = _leaves(simple) if kind.ends_with("leaves") else null
		far.visibility_range_begin = SIMPLER
		add_child(far)
		# And the shadow of a tree doesn't show which kind it was.
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := far.duplicate() as MultiMeshInstance3D
		shade.visibility_range_begin = 0.0
		shade.visibility_range_end = SIMPLER
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(shade)


func _leaves(mesh: Mesh) -> ShaderMaterial:
	var look := _shader(LEAVES)
	var plain := mesh.surface_get_material(0)
	if plain is ShaderMaterial:
		look.set_shader_parameter("picture", plain.get_shader_parameter("picture"))
	return look


func _solid(at: Vector3, size: Vector3, turn: Basis) -> void:
	var body := StaticBody3D.new()
	body.transform = Transform3D(turn.orthonormalized(), at)
	add_child(body)
	Build.collision(body, Build.box_shape(size * _scale))


func _add_buildings(path: String, lift: Dictionary) -> bool:
	if not _read(path):
		return false
	for part: Array in _scenes[path]:
		var shown := MeshInstance3D.new()
		shown.mesh = part[0]
		var place: Transform3D = part[1]
		place.origin.y += float(lift.get(part[2], 0.0))
		shown.transform = Transform3D(Basis.from_scale(Vector3.ONE * _scale), Vector3.ZERO) * place
		shown.set_meta("house", true)
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shown)
		# Not a plain mesh, which would be taken for a wall in front of the ball.
		var shade := MultiMeshInstance3D.new()
		shade.multimesh = part[3]
		shade.transform = shown.transform
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(shade)
	return true


## The same shape in one plain piece, or two if parts of it are drawn from both sides. A house
## has a dozen materials, and its shadow would be drawn once for each of them.
static func _shade(from: Mesh) -> MultiMesh:
	var dots := [PackedVector3Array(), PackedVector3Array()]
	var corners := [PackedInt32Array(), PackedInt32Array()]
	for i in from.get_surface_count():
		var look := from.surface_get_material(i) as ShaderMaterial
		var both := int(look != null and look.shader.code.contains("render_mode cull_disabled"))
		var arrays := from.surface_get_arrays(i)
		var first: int = dots[both].size()
		dots[both].append_array(arrays[Mesh.ARRAY_VERTEX])
		if arrays[Mesh.ARRAY_INDEX]:
			for at: int in arrays[Mesh.ARRAY_INDEX]:
				corners[both].append(first + at)
		else:
			for at in dots[both].size() - first:
				corners[both].append(first + at)
	var mesh := ArrayMesh.new()
	for both in 2:
		if corners[both].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = dots[both]
		arrays[Mesh.ARRAY_INDEX] = corners[both]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var plain := StandardMaterial3D.new()
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED if both else BaseMaterial3D.CULL_BACK
		mesh.surface_set_material(mesh.get_surface_count() - 1, plain)
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.mesh = mesh
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	return one


## Takes a model file apart: every mesh with our own material, its place, and its name.
func _read(path: String) -> bool:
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
			parts.append([each.mesh, place, called if called else str(each.name), _shade(each.mesh)])
		made.free()
		_scenes[path] = parts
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
	var called := plain.resource_name.to_lower()
	if called == "rooms":
		made.shader = _shader(ROOMS).shader
		made.set_shader_parameter("noise", _noise())
		made.set_shader_parameter("shops", _shops)
		return made
	var tone: Array = TONES.get(called, TONES.get(called.get_slice("_", 0), [1.0, Color.WHITE, 0.0]))
	made.set_shader_parameter("strong", tone[0])
	made.set_shader_parameter("tint", plain.albedo_color * tone[1])
	var panes: int = GLASS.get(called, 0)
	made.set_shader_parameter("glass", panes)
	made.set_shader_parameter("bumps", 0.0 if panes else tone[2])
	made.set_shader_parameter("noise", _noise())
	return made
