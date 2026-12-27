extends Node3D
## Not a gadget: everything you see round the road and the singers of the boss hole. The great
## crossing, the way down, fire, dry ice, lamps and lightning. boss_show.gd puts it up and tells
## it what the time is.
##
## It is nearly black in there. What you see is lit by a few real lamps, and by the fire below,
## the organ's flames, two coloured glows and the lightning, which every surface works out for
## itself from `boss_lights`. That way they cost next to nothing.

const HALF := 20.0
const FRONT := 15.0
const SCREEN := -28.0
## Where the middle of all this is on the course.
const MID := -103.1
const TILE := 2.15
const ROSE := Vector3(20.2, 23.8, -6.3)
## Tops of the organ pipes, and the top of the screen under them: [x, y, z, how high the flame, how wide].
const JETS := [[0.0, 35.4, -24.9, 13.0, 6.0], [7.3, 33.0, -24.9, 12.0, 5.2], [-7.3, 33.0, -24.9, 12.0, 5.2], [3.9, 29.3, -24.6, 11.0, 4.0], [-3.9, 29.3, -24.6, 11.0, 4.0],
	[12.6, 13.6, -24.4, 21.0, 6.4], [-12.6, 13.6, -24.4, 21.0, 6.4], [17.6, 13.6, -24.4, 17.0, 5.0], [-17.6, 13.6, -24.4, 17.0, 5.0]]

const GLOWS := """
// The fire below, the organ, the coloured glow, and lightning.
global uniform vec4 boss_lights;
// How much of the daylight is left, the thump of the drums, the time, and how loud the fire is.
global uniform vec4 boss_more;
// The ball being played, and how much light is on it.
global uniform vec4 boss_ball;
vec3 boss_glow(vec3 glow_at, vec3 n) {
	vec3 glow_w = glow_at - vec3(0.0, 0.0, -103.1);
	vec3 d = vec3(0.0, -11.0, -5.0) - glow_w;
	float l = length(d);
	vec3 sum = vec3(1.0, 0.24, 0.05) * boss_lights.x * max(dot(n, d / l) * 0.85 + 0.15, 0.0) / (1.0 + l * l * 0.0035);
	d = vec3(0.0, 27.0, -20.0) - glow_w;
	l = length(d);
	sum += vec3(1.0, 0.42, 0.12) * boss_lights.y * max(dot(n, d / l) * 0.8 + 0.2, 0.0) / (1.0 + l * l * 0.0022);
	d = vec3(-27.0, 13.0, -14.0) - glow_w;
	sum += vec3(0.10, 0.20, 1.0) * boss_lights.z * max(dot(n, normalize(d)), 0.0);
	d = vec3(27.0, 13.0, -14.0) - glow_w;
	sum += vec3(0.85, 0.08, 0.24) * boss_lights.z * max(dot(n, normalize(d)), 0.0);
	if (boss_lights.w > 0.004) {
		// Lightning comes in at the round windows and the great east one.
		vec3 white = vec3(0.70, 0.80, 1.0) * boss_lights.w;
		d = vec3(0.0, 30.0, -30.0) - glow_w;
		sum += white * max(dot(n, normalize(d)), 0.0) * 0.9;
		d = vec3(sign(glow_w.x + 0.01) * -19.0, 24.0, -6.3) - glow_w;
		sum += white * max(dot(n, normalize(d)), 0.0) * 0.55;
	}
	return sum;
}
"""
## Worked out beforehand (make_boss_mist.py), since nearly every point on the screen asks for it many
## times over: smooth lumps, the same three deep, and how far it is to the nearest crack.
const NOISE := """
uniform sampler2D mist_made : filter_linear, repeat_enable, hint_default_black;
float lumps(vec2 p) {
	return textureLod(mist_made, p / 64.0, 0.0).r;
}
float cloud(vec2 p) {
	return textureLod(mist_made, p / 32.0, 0.0).g;
}
float to_crack(vec2 p) {
	return textureLod(mist_made, p / 32.0, 0.0).b * 0.5;
}
"""
const WALLS := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float bright = 1.0;
varying vec3 here;
varying vec3 facing;
GLOWS
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 own = texture(picture, UV).rgb * tint * bright;
	vec3 n = normalize(facing) * (FRONT_FACING ? 1.0 : -1.0);
	ALBEDO = own;
	EMISSION = 1.0 - exp(-own * (boss_glow(here, n) + boss_more.x * 0.5));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
const GLASS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 here;
GLOWS
NOISE
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 own = texture(picture, UV).rgb;
	own = max(own - 0.02, 0.0);
	// Outside there's a storm going past.
	float sky = 0.35 + 0.65 * lumps(here.yz * 0.16 + here.x * 0.11 + vec2(boss_more.z * 0.35, 0.0));
	float light = 0.05 + boss_more.x + boss_more.y * 0.12 + boss_lights.w * 7.0 * sky;
	ALBEDO = 1.0 - exp(-own * light * 1.7);
}
"""
## The nave's own paint, with its daylight on a dimmer.
const NAVE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float shaded = 0.0;
varying vec3 here;
varying vec3 facing;
GLOWS
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 own = texture(picture, UV).rgb * tint.rgb;
	vec3 lit = texture(light, UV2).rgb;
	lit = lit * lit * 5.0;
	lit = mix(lit, vec3(dot(lit, vec3(0.3, 0.55, 0.15))), 0.38);
	vec3 day = 1.0 - exp(-own * lit * 1.9);
	day = mix(day, own * 1.6, glow) * boss_more.x;
	vec3 n = normalize(facing) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 night = own * boss_glow(here, n) * smoothstep(-20.0, -95.0, here.z) + own * glow * boss_lights.w * 5.0;
	ALBEDO = own * shaded;
	EMISSION = day * (1.0 - shaded * step(0.99, boss_more.x)) + 1.0 - exp(-night);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
const PLAIN := """
shader_type spatial;
uniform vec3 tint : source_color;
uniform float glow = 0.0;
varying vec3 here;
varying vec3 facing;
GLOWS
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	ALBEDO = tint;
	EMISSION = tint * (boss_glow(here, normalize(facing)) + glow + boss_more.x * 0.5);
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
"""
const ROCK := """
shader_type spatial;
uniform vec3 paint : source_color = vec3(0.62, 0.52, 0.38);
uniform float grass = 0.0;
varying vec3 here;
varying vec3 facing;
GLOWS
NOISE
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(facing);
	vec2 q = abs(n.y) > 0.6 ? here.xz : vec2(here.x + here.z, here.y);
	float blur = clamp(length(fwidth(q)) * 6.0, 0.0, 1.0);
	float fine = mix(lumps(q * 14.0), 0.5, blur);
	float worn = lumps(q * 1.3) * 0.6 + lumps(q * 4.0) * 0.4;
	vec3 own = paint * mix(0.62 + 0.4 * worn + 0.24 * fine, 0.72 + 0.35 * fine + 0.2 * worn, grass);
	if (grass > 0.5) {
		// Mown in stripes along the way you're going.
		own *= 0.93 + 0.14 * step(0.5, fract((here.x + here.z) * 0.22));
	}
	ALBEDO = own;
	EMISSION = own * (boss_glow(here, n) + boss_more.x * 0.5) + own * grass * vec3(0.10, 0.13, 0.12);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""
const EMBER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
GLOWS
varying vec3 here;
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float go = 0.6 + 0.4 * sin(boss_more.z * 3.0 + (here.x + here.z) * 1.7);
	ALBEDO = vec3(1.0, 0.30, 0.05) * (0.55 + 0.35 * go + 0.5 * boss_more.y);
}
"""
const FLAG := """
shader_type spatial;
render_mode cull_disabled;
GLOWS
varying vec3 here;
void vertex() {
	float off = VERTEX.x;
	VERTEX.z += sin(off * 3.6 - boss_more.z * 5.0) * 0.12 * off;
	VERTEX.y -= off * off * 0.05;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.75, 0.01, 0.03);
	EMISSION = vec3(0.30, 0.004, 0.012) + vec3(0.5, 0.05, 0.05) * boss_lights.w;
	ROUGHNESS = 0.8;
}
"""
const MOON := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
GLOWS
varying vec3 here;
varying vec3 facing;
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 rock = texture(picture, UV).rgb;
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = rock * 0.4;
	EMISSION = rock * ((0.62 + 0.45 * edge) * (0.24 + 0.76 * boss_more.x + 0.15 * boss_more.y) * vec3(0.92, 0.96, 1.0) + boss_glow(here, normalize(facing)) * 0.6);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
const HELL := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float open = 0.0;
varying vec3 w;
varying float up;
GLOWS
NOISE
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - vec3(0.0, 0.0, -103.1);
	up = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}
void fragment() {
	float t = boss_more.z;
	float beat = boss_more.w;
	vec2 c = w.xz - vec2(0.0, -5.0);
	float d = length(c);
	float a = atan(c.y, c.x);
	float deep = clamp((-7.0 - w.y) / 34.0, 0.0, 1.0);
	vec3 o;
	if (w.y < -40.5) {
		float s = lumps(vec2(a * 1.91 + d * 0.55 - t * 0.9, d * 0.8 + t * 1.6)) * 0.6 + lumps(vec2(a * 5.09 - d * 0.9 + t * 1.3, d * 1.7 + t * 2.6)) * 0.4;
		o = mix(vec3(1.0, 0.22, 0.02), vec3(1.0, 0.93, 0.62), smoothstep(0.75, 0.1, d / 6.5 + s * 0.45 - 0.2)) * (0.9 + 0.5 * beat);
	} else {
		vec2 q = up > 0.5 ? c * 0.42 : vec2(a * max(d, 3.0) * 0.42, w.y * 0.42);
		float crack = smoothstep(0.13, 0.0, to_crack(q));
		float pulse = 0.55 + 0.45 * sin(t * 1.7 + lumps(q * 0.6) * 9.0);
		float fall = up > 0.5 ? 0.0 : smoothstep(0.80, 0.93, lumps(vec2(a * 11.0, 3.0))) * smoothstep(0.25, 0.8, lumps(vec2(a * 34.0, w.y * 0.8 + t * 3.5)));
		o = vec3(0.030, 0.008, 0.007) * (0.5 + lumps(q * 5.0)) * (1.0 + 3.0 * deep) + vec3(1.0, 0.13, 0.01) * deep * deep * 0.5 * (1.0 + beat);
		o += vec3(1.0, 0.15, 0.01) * crack * (0.30 + 0.9 * deep) * pulse * (1.0 + 1.2 * beat) + vec3(1.0, 0.24, 0.02) * fall * 1.1;
		o += vec3(0.05, 0.06, 0.08) * boss_lights.w;
	}
	ALBEDO = 1.0 - exp(-o * open * 1.3);
}
"""
const TILES := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 here;
varying vec3 facing;
varying vec2 on;
varying float own_shade;
GLOWS
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	on = (VERTEX.xz + INSTANCE_CUSTOM.xy) / 9.6;
	own_shade = INSTANCE_CUSTOM.z;
}
void fragment() {
	vec3 own = texture(picture, on).rgb * own_shade;
	ALBEDO = own;
	EMISSION = 1.0 - exp(-own * (boss_glow(here, normalize(facing)) + boss_more.x * 0.8));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
"""
## Cracks that spread from where the lightning lands, with the fire showing through.
const CRACKS := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform float reach = 0.0;
uniform float glow = 0.0;
uniform vec4 gone = vec4(0.0);
varying vec2 w;
NOISE
void vertex() {
	w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz - vec2(0.0, -103.1);
}
void fragment() {
	vec2 c = w - vec2(0.0, -3.0);
	vec2 q = vec2(atan(c.y, c.x) * 3.2, log(length(c) + 1.0) * 2.6);
	float d = length(c);
	float e = smoothstep(0.09, 0.0, to_crack(q)) * smoothstep(reach, reach * 0.75, d) * smoothstep(1.7, 2.4, d);
	float g = w.x > 0.0 ? (w.y > -3.0 ? gone.x : gone.y) : (w.y > -3.0 ? gone.w : gone.z);
	ALBEDO = vec3(1.0, 0.36, 0.07) * glow * 1.5;
	ALPHA = e * (1.0 - g);
}
"""
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float on = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
varying vec3 at;
NOISE
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float e = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.6);
	// Brightest by the lamp, and dust and mist going through it.
	float mist = 0.7 + 0.5 * lumps(vec2(at.x + at.z * 0.7, at.y * 0.45 - TIME * 0.5) * 0.45);
	float d = 1.0 - UV.y;
	ALBEDO = tint;
	ALPHA = clamp(on * e * (0.05 + 0.25 * d * d) * smoothstep(0.0, 0.25, d) * mist, 0.0, 1.0);
}
"""
## What the lightning throws in through a window: the colours of its glass, in the air.
const SHAFT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable;
uniform float strength = 1.0;
GLOWS
NOISE
void fragment() {
	float e = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.3);
	vec3 paint = textureLod(picture, vec2(UV.x * 1.0, 0.62), 3.0).rgb * 1.6 + vec3(0.02, 0.03, 0.08);
	float rays = 0.35 + 0.9 * lumps(vec2(UV.x * 46.0, 1.0)) * lumps(vec2(UV.x * 17.0, 4.0));
	ALBEDO = paint;
	ALPHA = clamp(boss_lights.w * strength * e * rays * smoothstep(1.0, 0.1, UV.y), 0.0, 1.0);
}
"""
## Dry ice. `kind` 0 lies on a floor, 1 hugs the road and pours off its edges, 2 boils in the pit.
## COLOR is how high the layer is, how near the edge, and where the sheet ends.
const ICE := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform int kind = 0;
uniform float dense = 0.0;
uniform float swept = -99.0;
uniform float lit = 0.0;
uniform vec4 gone = vec4(0.0);
// Up to four balls, and where each was a moment ago: it leaves a lane through the fog.
uniform vec3 balls[4];
uniform vec3 wakes[4];
uniform int many = 0;
varying vec3 at;
varying vec4 sheet;
GLOWS
NOISE
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sheet = COLOR;
}
void fragment() {
	float t = boss_more.z;
	vec3 w = at - vec3(0.0, 0.0, -103.1);
	float layer = sheet.r;
	vec2 drift = vec2(t * 0.10, -t * 0.06) * (kind == 2 ? 2.4 : 1.0 + 0.5 * layer);
	float f = cloud(w.xz * (kind == 1 ? 0.42 : 0.17) + drift * (kind == 1 ? 2.2 : 1.0) + layer * 0.7);
	vec3 c;
	float a;
	if (kind == 2) {
		c = vec3(0.95, 0.26, 0.07) * (0.35 + 0.8 * boss_more.w) + vec3(0.35, 0.18, 0.12) * layer;
		a = dense * smoothstep(0.3, 0.75, f) * 0.07;
	} else {
		// Cold and dark by itself, and bright where a lamp goes through it.
		vec2 off = at.xz - boss_ball.xz;
		float pool = boss_ball.w * exp(-dot(off, off) / 20.0);
		c = vec3(0.060, 0.080, 0.135) + vec3(0.80, 0.86, 1.0) * pool * (0.42 + 0.35 * layer) + vec3(1.0, 0.82, 0.60) * lit;
		c += vec3(0.95, 0.90, 0.80) * boss_more.x * 0.8 + vec3(0.55, 0.65, 0.95) * boss_lights.w * 0.55 + vec3(1.0, 0.40, 0.12) * boss_lights.y * 0.10;
		// The fire shows through it at the edges.
		c += vec3(1.0, 0.22, 0.04) * boss_lights.x * (kind == 1 ? 0.12 + 0.55 * (1.0 - sheet.g) : 0.05);
		a = dense * smoothstep(0.20 + layer * 0.40, 0.66 + layer * 0.30, f) * (kind == 1 ? 0.31 : 0.30) * sheet.b * smoothstep(0.0, 0.75, sheet.g);
		float clear = 0.0;
		for (int i = 0; i < many; i++) {
			vec3 to = wakes[i] - balls[i];
			vec3 p = at - balls[i];
			p.y *= 0.4;
			float k = clamp(dot(p, to) / max(dot(to, to), 0.001), 0.0, 1.0);
			clear = max(clear, (1.0 - 0.75 * k) * smoothstep(1.9, 0.55, length(p - to * k)));
		}
		a *= 1.0 - 0.94 * clear;
		if (kind == 0) {
			float g = w.z > 15.0 ? 0.0 : w.x > 0.0 ? (w.z > -3.0 ? gone.x : gone.y) : (w.z > -3.0 ? gone.w : gone.z);
			a *= 1.0 - g;
		}
		a *= smoothstep(swept - 1.4, swept + 1.4, w.x);
	}
	ALBEDO = 1.0 - exp(-c * 1.25);
	// Four sheets do the work of seven.
	ALPHA = 1.0 - pow(1.0 - clamp(a, 0.0, 1.0), 1.75);
}
"""
## INSTANCE_CUSTOM is how high it burns just now, its own number, and its size.
const FIRE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying vec2 q;
varying float k;
varying float own;
GLOWS
NOISE
void vertex() {
	q = vec2(VERTEX.x * 2.0, VERTEX.y);
	k = INSTANCE_CUSTOM.x;
	own = INSTANCE_CUSTOM.y;
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 to = foot + side * VERTEX.x * INSTANCE_CUSTOM.z * (0.45 + 0.55 * k) + vec3(0.0, VERTEX.y * INSTANCE_CUSTOM.w * k, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(to, 1.0);
}
void fragment() {
	float t = boss_more.z;
	float y = q.y;
	float a = lumps(vec2(q.x * 2.2 + own, y * 3.4 * (0.4 + k) - t * 5.0)) * 0.62 + lumps(vec2(q.x * 5.0 + own, y * 8.0 * (0.4 + k) - t * 9.0)) * 0.38;
	float x = abs(q.x + (a - 0.5) * 1.1 * y);
	float wide = mix(0.24, 0.72, smoothstep(0.0, 0.4, y)) * (1.0 - smoothstep(0.35, 1.0, y) * 0.85);
	float f = smoothstep(wide, wide * 0.15, x) * smoothstep(1.0, 0.55, y + (0.5 - a) * 0.8) * smoothstep(0.0, 0.03, y) * step(0.03, k);
	vec3 c = mix(vec3(0.9, 0.10, 0.01), vec3(1.0, 0.45, 0.05), smoothstep(0.15, 0.6, f));
	ALBEDO = mix(c, vec3(1.0, 0.90, 0.55), smoothstep(0.6, 1.0, f));
	ALPHA = f;
}
"""
## Sparks. Each finds its own way up from a number.
const SPARKS := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float on = 0.0;
varying vec2 q;
GLOWS
void vertex() {
	q = VERTEX.xy * 2.0;
	vec4 own = INSTANCE_CUSTOM;
	float t = boss_more.z;
	vec3 at = vec3(own.x + sin(t * 0.9 + own.w) * 1.3, mod(own.y + t * (3.0 + 5.0 * fract(own.w * 7.7)), 46.0) - 10.0, own.z + cos(t * 0.7 + own.w));
	vec3 mid = (VIEW_MATRIX * vec4(at + vec3(0.0, 0.0, -103.1), 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(mid + vec3(VERTEX.xy * 0.24, 0.0), 1.0);
}
void fragment() {
	ALBEDO = vec3(1.0, 0.42, 0.10);
	ALPHA = smoothstep(1.0, 0.1, length(q)) * on * (0.45 + 0.55 * boss_more.y);
}
"""
## The rest of the choir: arms that come up out of the fog and reach for the ball.
## INSTANCE_CUSTOM is the height of the road there, how low the hand hangs, and two numbers of its own.
const ARMS := """
shader_type spatial;
uniform float on = 0.0;
varying vec3 here;
varying vec3 facing;
varying vec3 paint;
GLOWS
void vertex() {
	paint = COLOR.rgb * COLOR.rgb;
	vec4 own = INSTANCE_CUSTOM;
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 to = boss_ball.xz - foot.xz;
	float near = smoothstep(9.0, 3.0, length(to)) * step(0.01, boss_ball.w);
	float wave = sin(boss_more.z * own.z + own.w);
	float size = length(MODEL_MATRIX[1].xyz);
	float pitch = 0.1 * wave + 0.42 * near;
	float roll = 0.16 * sin(boss_more.z * own.z * 0.7 + own.w * 2.0);
	float yaw = mix(own.w, atan(to.x, to.y), 0.3 + 0.7 * near);
	mat3 rx = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(pitch), sin(pitch)), vec3(0.0, -sin(pitch), cos(pitch)));
	mat3 rz = mat3(vec3(cos(roll), sin(roll), 0.0), vec3(-sin(roll), cos(roll), 0.0), vec3(0.0, 0.0, 1.0));
	mat3 ry = mat3(vec3(cos(yaw), 0.0, -sin(yaw)), vec3(0.0, 1.0, 0.0), vec3(sin(yaw), 0.0, cos(yaw)));
	mat3 turn = ry * rx * rz;
	vec3 at = vec3(foot.x, mix(own.x - own.y, own.x - 0.1, near) + 0.35 * wave - 9.0 * (1.0 - on), foot.z);
	here = at + turn * VERTEX * size;
	facing = turn * NORMAL;
	VERTEX = (VIEW_MATRIX * vec4(here, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(facing, 0.0)).xyz);
}
void fragment() {
	ALBEDO = paint;
	EMISSION = paint * boss_glow(here, normalize(facing)) * 1.3;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
}
"""
## What comes out of whoever is singing: notes, and puffs that show which way it blows.
## INSTANCE_CUSTOM is how fast it goes, and when it set off.
const BREATH := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
varying vec2 q;
varying float age;
varying float puff;
GLOWS
void vertex() {
	q = VERTEX.xy * 2.0;
	age = boss_more.z - INSTANCE_CUSTOM.w;
	puff = mod(float(INSTANCE_ID), 3.0) < 1.5 ? 1.0 : 0.0;
	float size = age < 0.0 || age > 2.4 ? 0.0 : mix(1.1 + age * 0.4, 1.5 + age * 2.4, puff);
	vec3 at = MODEL_MATRIX[3].xyz + INSTANCE_CUSTOM.xyz * age;
	vec3 mid = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(mid + vec3(VERTEX.xy * size, 0.0), 1.0);
}
void fragment() {
	float fade = smoothstep(0.0, 0.2, age) * smoothstep(2.4, 1.2, age);
	if (puff > 0.5) {
		ALBEDO = vec3(0.55, 0.63, 0.80);
		ALPHA = smoothstep(1.0, 0.0, length(q)) * fade * 0.24;
	} else {
		vec2 head = q - vec2(-0.22, -0.55);
		head = vec2(head.x * 0.94 + head.y * 0.34, head.y * 0.94 - head.x * 0.34);
		float a = step(length(head * vec2(1.0, 1.35)), 0.30);
		a = max(a, step(abs(q.x - 0.03), 0.05) * step(-0.5, q.y) * step(q.y, 0.8));
		a = max(a, step(abs(q.y - (0.62 - (q.x - 0.03) * 0.9)), 0.12) * step(0.0, q.x) * step(q.x, 0.42));
		ALBEDO = vec3(1.0, 0.80, 0.42);
		ALPHA = a * fade * 0.85;
	}
}
"""
const PAPER := """
shader_type spatial;
render_mode cull_disabled;
uniform float since = 0.0;
varying float gone_;
void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float y = own.y - since * (3.2 + 2.3 * fract(own.w * 3.3));
	float a = sin(since * (1.0 + 1.6 * fract(own.w * 5.1)) + own.w);
	float b = own.w + since;
	vec3 p = VERTEX;
	p.yz = vec2(p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a));
	p.xz = vec2(p.x * cos(b) + p.z * sin(b), p.z * cos(b) - p.x * sin(b));
	gone_ = y;
	VERTEX = p + vec3(own.x + a * 1.6, max(y, 0.06), own.z);
}
void fragment() {
	ALBEDO = vec3(0.95, 0.90, 0.78);
	EMISSION = ALBEDO * 0.35;
	ROUGHNESS = 0.9;
}
"""
const BOLT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform float on = 0.0;
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * on;
}
"""

static var _shaders := {}
static var _parts := {}
## The giants are drawn on their own layer, so that a lamp can shine past them.
const GIANT_LAYER := 1 << 6

static var _pictures := {}

var show_: Node3D
var room: Node3D
var road_ice: Array[MeshInstance3D] = []
var beams: Array[MeshInstance3D] = []
var spots: Array[SpotLight3D] = []
var hunter: SpotLight3D

var _nave: GDScript
var _tiles: MultiMesh
var _tile_at: Array[Dictionary] = []
var _tiled: MultiMeshInstance3D
var _pit: Node3D
var _hell: ShaderMaterial
var _cracks: MeshInstance3D
var _floor_ice: MeshInstance3D
var _pit_ice: MeshInstance3D
var _shafts: Node3D
var _sweeps: Array[MeshInstance3D] = []
var _flag_beam: MeshInstance3D
var _hunt_beam: MeshInstance3D
var _fires: MultiMesh
var _fired: MultiMeshInstance3D
var _fire_at: Array[Dictionary] = []
var _spark_look: ShaderMaterial
var _sparked: MultiMeshInstance3D
var _arms: MultiMeshInstance3D
var _breath: MultiMesh
var _breathed: MultiMeshInstance3D
var _next_breath := 0
var _paper: MultiMeshInstance3D
var _bolts: Array[MeshInstance3D] = []
var _hunted := Vector3(0, 0, 26)
var _wakes := {}


static func know_the_lights() -> void:
	# They belong to the engine and not to a course, and there's no quick way to ask it.
	for each: String in ["boss_lights", "boss_more", "boss_ball"]:
		if not Engine.has_meta(each):
			Engine.set_meta(each, true)
			RenderingServer.global_shader_parameter_add(each, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)


static func light(called: String, value: Vector4) -> void:
	RenderingServer.global_shader_parameter_set(called, value)


func setup(from: Node3D) -> void:
	show_ = from
	_nave = show_.course.gadget("nave_room.gd")
	know_the_lights()


func paint(code: String, settings := {}) -> ShaderMaterial:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code.replace("GLOWS", GLOWS).replace("NOISE", NOISE)
		if not code in [ROCK, MOON]:
			# Peek leaves alone what has its name in it. Only the road's stone and the moon ever hide
			# the ball, and every see-through look takes the graphics card seconds to learn.
			_shaders[code].code += "// peek_ball: always solid.\n"
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	if "NOISE" in code:
		made.set_shader_parameter("mist_made", picture("mist"))
	for each: String in settings:
		made.set_shader_parameter(each, settings[each])
	return made


func stone_paint(tint: Color, glow := 0.0) -> ShaderMaterial:
	return paint(PLAIN, {"tint": tint, "glow": glow})


func flag_paint() -> ShaderMaterial:
	return paint(FLAG)


func moon_paint() -> ShaderMaterial:
	return paint(MOON, {"picture": _nave.part("moon_picture")})


func picture(called: String) -> Texture2D:
	if not _pictures.has(called):
		var file: String = show_.course.gadget_folder.path_join("../models/lincoln-boss-%s.png" % called if called in ["mist", "hymn"] else "../models/lincoln-nave_%s.jpg" % called).simplify_path()
		var image := Image.new()
		if FileAccess.file_exists(file) and image.load(file) == OK:
			image.generate_mipmaps()
			_pictures[called] = ImageTexture.create_from_image(image)
		else:
			_pictures[called] = null
	return _pictures[called]


func _shown(shape: Mesh, look: Material, at := Vector3.ZERO, on: Node = self) -> MeshInstance3D:
	var made := Build.mesh(on, shape, at, look)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


func _many(shape: Mesh, look: Material, count: int) -> MultiMeshInstance3D:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = shape
	all.instance_count = count
	# Their shaders move them about, so the engine can't know where they are.
	all.custom_aabb = AABB(Vector3(-60, -60, -80), Vector3(120, 130, 160))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	shown.material_override = look
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	return shown


static func _square() -> QuadMesh:
	return QuadMesh.new()


func build() -> void:
	_make_room()
	_make_pit()
	_make_floor()
	_make_ice()
	_make_fire()
	_make_lamps()
	_make_arms()
	_make_bolts()
	var some := RandomNumberGenerator.new()
	some.seed = 12
	_spark_look = paint(SPARKS)
	_sparked = _many(_square(), _spark_look, 420)
	for i in 420:
		_sparked.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_sparked.multimesh.set_instance_custom_data(i, Color(some.randf_range(-20, 20), some.randf_range(0, 46), some.randf_range(-26, 14), some.randf_range(0, 6.3)))
	_breathed = _many(_square(), paint(BREATH), 120)
	_breath = _breathed.multimesh
	for i in 120:
		_breath.set_instance_custom_data(i, Color(0, 0, 0, -99))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(0.75, 1.0)
	_paper = _many(sheet, paint(PAPER), 120)
	for i in 120:
		_paper.multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		_paper.multimesh.set_instance_custom_data(i, Color(some.randf_range(-19, 19), some.randf_range(26, 52), some.randf_range(-24, 24), some.randf_range(0, 6.3)))
	for each in get_children():
		if each is Node3D:
			each.visible = false


# The place -------------------------------------------------------------------

func _make_room() -> void:
	if _parts.is_empty():
		var path: String = show_.course.gadget_folder.path_join("../models/lincoln-boss.glb").simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
			show_.course.problem.emit("The model lincoln-boss.glb doesn't work")
			return
		var made := document.generate_scene(state)
		for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			_parts[str(each.name)] = each.mesh
		made.free()
	room = Node3D.new()
	room.position.z = -MID
	room.basis = Basis(Vector3.UP, PI / 2.0).scaled(Vector3.ONE * float(_nave.SCALE))
	add_child(room)
	var looks := {"Stone": paint(WALLS, {"picture": picture("stone")}), "Dark": paint(WALLS, {"picture": picture("dark")}), "Vault": paint(WALLS, {"picture": picture("vault"), "bright": 0.6}),
		"StainedGlass": paint(GLASS, {"picture": picture("glass")}), "Gold": paint(WALLS, {"picture": picture("stone"), "tint": Color("e8a832"), "bright": 1.5}), "Oak": paint(WALLS, {"picture": picture("oak")})}
	for called: String in _parts:
		var shown := MeshInstance3D.new()
		shown.mesh = _parts[called]
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in shown.mesh.get_surface_count():
			shown.set_surface_override_material(i, looks[shown.mesh.surface_get_material(i).resource_name])
		room.add_child(shown)


## Rings of ledges going down, rock with fire showing through it, and a hole at the bottom that
## you shouldn't look into.
func _make_pit() -> void:
	_pit = Node3D.new()
	add_child(_pit)
	_hell = paint(HELL)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 72
	var road: GDScript = show_.road.get_script()
	for i in 9:
		var r := 19.2 - i * 1.75
		var y := -7.0 - i * 4.0
		var out := 20.95 if i == 1 else 34.0 if i == 0 else 19.2 - (i - 1) * 1.75
		var low := -41.0 if i == 8 else -7.0 - (i + 1) * 4.0
		for k in STEPS:
			var a := Vector3(cos(TAU * k / STEPS), 0, sin(TAU * k / STEPS))
			var b := Vector3(cos(TAU * (k + 1) / STEPS), 0, sin(TAU * (k + 1) / STEPS))
			var up := Vector3.UP * y
			road.quad(tool, a * r + up, a * out + up, b * out + up, b * r + up)
			road.quad(tool, a * r + up, b * r + up, b * r + Vector3.UP * low, a * r + Vector3.UP * low)
	for k in STEPS:
		var a := Vector3(cos(TAU * k / STEPS), 0, sin(TAU * k / STEPS)) * 6.0
		var b := Vector3(cos(TAU * (k + 1) / STEPS), 0, sin(TAU * (k + 1) / STEPS)) * 6.0
		road.quad(tool, Vector3.UP * -41.0, a + Vector3.UP * -41.0, b + Vector3.UP * -41.0, Vector3.UP * -41.0)
	# The sides, up to the floor.
	var x := HALF + 0.5
	var near := FRONT + 0.75 + 5.0
	var far := SCREEN + 5.0
	for side: Array in [[Vector3(-x, 0, far), Vector3(-x, 0, near)], [Vector3(x, 0, near), Vector3(x, 0, far)], [Vector3(-x, 0, near), Vector3(x, 0, near)], [Vector3(x, 0, far), Vector3(-x, 0, far)]]:
		for n in 6:
			var a: Vector3 = side[0].lerp(side[1], n / 6.0)
			var b: Vector3 = side[0].lerp(side[1], (n + 1) / 6.0)
			road.quad(tool, a, b, b + Vector3.DOWN * 7.1, a + Vector3.DOWN * 7.1)
	_shown(tool.commit(), _hell, Vector3(0, -0.02, -5), _pit)


## The crossing's floor, one slab at a time so that it can fall in.
func _make_floor() -> void:
	var some := RandomNumberGenerator.new()
	some.seed = 7
	var x := -HALF - 0.4
	while x < HALF + 1.0:
		var z := FRONT + 0.75 - TILE / 2.0
		while z > SCREEN - 0.5:
			if Vector2(x, z + 3.0).length() > 3.2:
				_tile_at.append({"x": x, "z": z, "spin": Vector3(some.randf_range(-1, 1), some.randf_range(-1, 1), some.randf_range(-1, 1)).normalized(), "late": some.randf() * 0.5})
			z -= TILE
		x += TILE
	_tiled = _many(Build.box_mesh(Vector3(TILE - 0.02, 0.5, TILE - 0.02)), paint(TILES, {"picture": picture("flags")}), _tile_at.size())
	_tiles = _tiled.multimesh
	for i in _tile_at.size():
		_tiles.set_instance_custom_data(i, Color(_tile_at[i].x + 40.0, _tile_at[i].z + 40.0, some.randf_range(0.82, 1.08), 0))
		_tiles.set_instance_transform(i, Transform3D(Basis(), Vector3(_tile_at[i].x, -0.25, _tile_at[i].z)))
	var plane := PlaneMesh.new()
	plane.size = Vector2(HALF * 2 + 1, FRONT - SCREEN)
	_cracks = _shown(plane, paint(CRACKS), Vector3(0, 0.08, (FRONT + SCREEN) / 2.0))


## A sheet of fog over a leg or round a corner, in layers. It pours down past the edges.
func _make_ice() -> void:
	const LAYERS := 4
	var road: Node3D = show_.road
	var strips := func(tool: SurfaceTool, rows: int, across: Array, where: Callable) -> void:
		for layer in LAYERS:
			for n in rows:
				for j in across.size() - 1:
					var corners := []
					for each: Array in [[n, j], [n + 1, j], [n + 1, j + 1], [n, j + 1]]:
						corners.append(where.call(each[0] / float(rows), across[each[1]], layer / float(LAYERS - 1)))
					for c: int in [0, 1, 2, 0, 2, 3]:
						tool.set_color(corners[c][1])
						tool.add_vertex(corners[c][0])
	for k in 5:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		if k < 4:
			var leg = road.legs[k]
			var w: float = leg.wide
			var end: Vector2 = road.ends(leg)
			strips.call(tool, 40, [-w - 2.6, -w - 1.7, -w - 0.9, -w - 0.35, -w * 0.4, w * 0.4, w + 0.35, w + 0.9, w + 1.7, w + 2.6], func(u: float, d: float, layer: float) -> Array:
				var s := lerpf(end.x - 0.6, end.y + 0.6, u)
				var past := maxf(0.0, absf(d) - w)
				var up := 0.07 + layer * 0.62 - past * past * (0.42 + 0.25 * layer)
				return [leg.at(s, d, up), Color(layer, 1.0 - past / 2.6, smoothstep(0.0, 0.05, u) * smoothstep(1.0, 0.95, u) * (smoothstep(0.1, 0.7, maxf(road.GAP[0] - s, s - road.GAP[1])) if k == 0 else 1.0), 1.0)])
		var n: Array = road.NODES[k]
		var r: float = n[3]
		strips.call(tool, 36, [0.0, r * 0.5, r, r + 0.35, r + 0.9, r + 1.7, r + 2.6], func(u: float, q: float, layer: float) -> Array:
			var past := maxf(0.0, q - r)
			var up := 0.07 + layer * 0.62 - past * past * (0.42 + 0.25 * layer)
			return [Vector3(n[0] + cos(u * TAU) * q, n[2] + up, n[1] + sin(u * TAU) * q), Color(layer, 1.0 - past / 2.6, 0.8, 1.0)])
		var look := paint(ICE, {"kind": 1})
		look.render_priority = 2
		road_ice.append(_shown(tool.commit(), look))
	var flat := SurfaceTool.new()
	flat.begin(Mesh.PRIMITIVE_TRIANGLES)
	strips.call(flat, 24, [-HALF, -HALF * 0.5, 0.0, HALF * 0.5, HALF], func(u: float, x: float, layer: float) -> Array:
		return [Vector3(x, 0.1 + layer * 1.25, lerpf(SCREEN, 58.0, u)), Color(layer, 1.0, smoothstep(1.0, 0.72, u), 1.0)])
	var look := paint(ICE, {"kind": 0})
	look.render_priority = 1
	_floor_ice = _shown(flat.commit(), look)
	var low := SurfaceTool.new()
	low.begin(Mesh.PRIMITIVE_TRIANGLES)
	strips.call(low, 4, [-HALF, 0.0, HALF], func(u: float, x: float, layer: float) -> Array:
		return [Vector3(x, -6.5 + layer * 4.0, lerpf(SCREEN, FRONT, u)), Color(layer, 1.0, 1.0, 1.0)])
	var boil := paint(ICE, {"kind": 2})
	boil.render_priority = -1
	_pit_ice = _shown(low.commit(), boil)


func _make_fire() -> void:
	for each: Array in JETS:
		_fire_at.append({"at": Vector3(each[0], each[1], each[2]), "high": each[3], "wide": each[4], "kind": 0})
	for each: Array in [[-19.0, 14.0], [19.0, 14.0], [-19.0, -26.0], [19.0, -26.0]]:
		_fire_at.append({"at": Vector3(each[0], -4.0, each[1]), "high": 34.0, "wide": 10.0, "kind": 1})
	for i in 14:
		var ring := i % 4
		var a := i * 2.4 + 0.4
		var r := 19.2 - ring * 1.75 + 0.5
		_fire_at.append({"at": Vector3(cos(a) * r, -7.0 - ring * 4.0, -5.0 + sin(a) * r), "high": 8.0, "wide": 3.4, "kind": 2})
	for g: Dictionary in show_.giants.all:
		for k in show_.giants.FLAMES:
			_fire_at.append({"at": Vector3.ZERO, "high": 0.0, "wide": 0.0, "kind": 3, "who": g, "k": k})
	var card := QuadMesh.new()
	card.center_offset = Vector3(0, 0.5, 0)
	var look := paint(FIRE)
	look.render_priority = 4
	_fired = _many(card, look, _fire_at.size())
	_fires = _fired.multimesh
	for i in _fire_at.size():
		_fires.set_instance_transform(i, Transform3D(Basis(), _fire_at[i].at))


func _cone(spread: float, long: float) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.top_radius = 0.25
	made.bottom_radius = long * spread
	made.height = long
	made.radial_segments = 40
	made.rings = 1
	made.cap_top = false
	made.cap_bottom = false
	return made


func _beam(from: Vector3, long: float, spread: float, tint: Color) -> MeshInstance3D:
	var look := paint(BEAM, {"tint": tint})
	look.render_priority = 3
	var made := _shown(_cone(spread, long), look, from)
	made.set_meta("long", long)
	return made


func point(beam: MeshInstance3D, from: Vector3, to: Vector3, on: float) -> void:
	beam.visible = on > 0.01
	if not beam.visible:
		return
	var way := (to - from).normalized()
	beam.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, way)), from + way * float(beam.get_meta("long")) / 2.0)
	(beam.material_override as ShaderMaterial).set_shader_parameter("on", on)


func _lamp(from: Vector3, angle: float, tint: Color, shadow: bool) -> SpotLight3D:
	var made := SpotLight3D.new()
	made.position = from
	made.light_color = tint
	made.spot_range = 70.0
	made.spot_angle = rad_to_deg(angle)
	made.spot_angle_attenuation = 0.5
	made.spot_attenuation = 0.0
	made.light_specular = 0.3
	made.shadow_enabled = shadow
	made.shadow_bias = 0.1
	made.shadow_normal_bias = 1.5
	made.light_energy = 0.0
	add_child(made)
	return made


func _make_lamps() -> void:
	for i in 4:
		var who: Dictionary = show_.giants.CAST[i]
		var home := Vector3(who.at[0], 0, who.at[1])
		var face: Vector3 = (show_.giants.MIDDLE - home).normalized()
		var from := Vector3(home.x * 0.5 + face.x * 5.0, 34.0, home.z + 11.0 + face.z * 3.0)
		spots.append(_lamp(from, 0.27, Color("ffe4bd"), true))
		beams.append(_beam(from, from.distance_to(Vector3(home.x, 10.6, home.z)) + 10.0, 0.26, Color("ffe6bd")))
	hunter = _lamp(Vector3(3, 40, 20), 0.105, Color("eef2ff"), true)
	# A giant leaning over the ball mustn't put it in the dark.
	hunter.shadow_caster_mask = ~GIANT_LAYER
	_hunt_beam = _beam(hunter.position, 62.0, 0.1, Color("dfe6ff"))
	_flag_beam = _beam(Vector3(0, 46, -3), 44.0, 0.1, Color("dfe8ff"))
	for each: Array in [[-15.0, "ff3a2a"], [-5.0, "3a62ff"], [5.0, "ffb52a"], [15.0, "8a3aff"]]:
		_sweeps.append(_beam(Vector3(each[0], 38, -22), 56.0, 0.07, Color(each[1])))
	_shafts = Node3D.new()
	add_child(_shafts)
	# From each round window and the great one at the end, down across the road.
	for each: Array in [[Vector3(ROSE.x, ROSE.y, ROSE.z), Vector3(-9, -4, ROSE.z + 3), 7.6, 1.0], [Vector3(-ROSE.x, ROSE.y, ROSE.z), Vector3(9, -4, ROSE.z + 3), 7.6, 1.0],
		[Vector3(0, 25, -33), Vector3(0, -2, 24), 9.0, 0.7]]:
		var off: Vector3 = each[1] - each[0]
		var tube := CylinderMesh.new()
		tube.top_radius = each[2]
		tube.bottom_radius = float(each[2]) * 1.25
		tube.height = off.length()
		tube.radial_segments = 48
		tube.rings = 1
		tube.cap_top = false
		tube.cap_bottom = false
		var look := paint(SHAFT, {"picture": picture("glass"), "strength": each[3]})
		look.render_priority = 3
		_shown(tube, look, (each[0] + each[1]) / 2.0, _shafts).basis = Basis(Quaternion(Vector3.DOWN, off.normalized()))


func _make_arms() -> void:
	var giants: GDScript = show_.giants.get_script()
	var red := Color("5f0b13")
	var white := Color("e4dccb")
	var flesh := Color("c08a72")
	var bone := func(r: float, long: float) -> Mesh:
		var made := CapsuleMesh.new()
		made.radius = r
		made.height = long + r * 2.0
		made.radial_segments = 6
		made.rings = 3
		return made
	var sleeve := func(low: float, high: float, tall: float) -> Mesh:
		var made := Build.cylinder_mesh(low, tall, high)
		made.radial_segments = 10
		made.rings = 1
		return made
	var bits: Array = [[sleeve.call(0.6, 0.34, 11.0), Transform3D(Basis(), Vector3(0, -6.6, 0)), red], [sleeve.call(0.37, 0.4, 0.55), Transform3D(Basis(), Vector3(0, -1.2, 0)), white], [sleeve.call(0.2, 0.17, 1.0), Transform3D(Basis(), Vector3(0, -0.6, 0)), flesh],
		[Build.sphere_mesh(0.34, 10), Transform3D(Basis.from_scale(Vector3(1, 1.15, 0.55)), Vector3.ZERO), flesh], [bone.call(0.085, 0.3), Transform3D(Basis(Vector3.BACK, 0.9), Vector3(-0.42, 0.1, 0.06)), flesh]]
	for x: float in [-0.27, -0.09, 0.09, 0.27]:
		bits.append([bone.call(0.08, 0.42), Transform3D(Basis(Vector3.BACK, -x * 1.3) * Basis(Vector3.RIGHT, 0.35), Vector3(x * 1.25, 0.56 - absf(x) * 0.3, 0.1)), flesh])
	var road: Node3D = show_.road
	var some := RandomNumberGenerator.new()
	some.seed = 21
	var found: Array[Array] = []
	for i in 1200:
		if found.size() >= 120:
			break
		var leg = road.legs[i % 4]
		var s := some.randf() * float(leg.long)
		var p: Vector3 = leg.at(s, (1.0 if some.randf() < 0.5 else -1.0) * (leg.wide + some.randf_range(1.1, 3.4)))
		if absf(p.x) > HALF - 1.0 or p.z > FRONT - 1.0 or p.z < SCREEN + 1.0 or road.nearest(p).in > -0.95:
			continue
		if show_.giants.CAST.any(func(who: Dictionary) -> bool: return Vector2(p.x - who.at[0], p.z - who.at[1]).length() < 5.6) \
				or found.any(func(other: Array) -> bool: return Vector2(p.x - other[0].x, p.z - other[0].z).length() < 1.1):
			continue
		found.append([p, Color(p.y, some.randf_range(1.9, 4.2), some.randf_range(1.4, 3.0), some.randf_range(0, 6.3)), some.randf_range(1.05, 1.5)])
	_arms = _many(giants._tinted(bits), paint(ARMS), found.size())
	for i in found.size():
		_arms.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * found[i][2]), found[i][0]))
		_arms.multimesh.set_instance_custom_data(i, found[i][1])


## A few ready-made forks. 0 and 1 hit the flag, the rest the corners.
func _make_bolts() -> void:
	var some := RandomNumberGenerator.new()
	some.seed = 9
	for each: Array in [[1, 0, 5, -3], [-3, 0, 5, -3], [-9, -19, 0, 13], [9, 19, 0, 13], [-6, -13, 18, -27], [6, 13, 18, -27]]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var fork := func(a: Vector3, b: Vector3, n: int, wide: float) -> Array:
			var p := [a]
			for i in range(1, n):
				p.append(a.lerp(b, i / float(n)) + Vector3(some.randf_range(-1.7, 1.7), some.randf_range(-0.6, 0.6), some.randf_range(-1, 1)))
			p.append(b)
			for i in n:
				for pass_: Array in [[wide, Color(1, 1, 1, 1)], [wide * 3.0, Color(0.5, 0.65, 1.0, 0.35)], [wide * 7.0, Color(0.35, 0.5, 1.0, 0.14)]]:
					var way: Vector3 = (p[i + 1] - p[i]).normalized()
					for turn in 3:
						var out: Vector3 = way.cross(Vector3.FORWARD).normalized().rotated(way, turn * PI / 3.0) * float(pass_[0])
						for corner: Vector3 in [p[i] - out, p[i + 1] - out, p[i + 1] + out, p[i] - out, p[i + 1] + out, p[i] + out]:
							tool.set_color(pass_[1])
							tool.add_vertex(corner)
			return p
		var main: Array = fork.call(Vector3(each[0], 44, each[3] + 1.0), Vector3(each[1], each[2], each[3]), 13, 0.13)
		for k: int in [4, 7, 9]:
			fork.call(main[k], main[k] + Vector3(some.randf_range(-9, 9), some.randf_range(-10, -5), some.randf_range(-3, 3)), 5, 0.06)
		var look := paint(BOLT)
		look.render_priority = 5
		_bolts.append(_shown(tool.commit(), look))


# What it does ----------------------------------------------------------------

func breathe(from: Vector3, way: Vector3) -> void:
	_breath.set_instance_transform(_next_breath, Transform3D(Basis(), to_local(from)))
	_breath.set_instance_custom_data(_next_breath, Color(way.x, way.y, way.z, show_.t))
	_next_breath = (_next_breath + 1) % _breath.instance_count


## Everything for one picture. The show has worked out what is going on already.
func draw(delta: float) -> void:
	var s := show_
	var t: float = s.t
	var up: Array = s.UP
	var dark: float = s.dark
	var swapped: bool = s.swapped
	var organ: float = s.organ_low
	light("boss_lights", Vector4(s.foot, s.fire, s.back, s.flash * 1.25))
	light("boss_more", Vector4(s.house, s.thump, fmod(t, 4096.0), minf(1.3, s.thump * 0.5 + s.blast * 0.5)))
	var ball: Vector3 = s.ball_at()
	if s.fin.on > 0.01:
		# The first lamp is after whatever swims under the floor.
		var fin := to_global(Vector3(s.fin.x, 0.5, s.fin.z))
		light("boss_ball", Vector4(fin.x, fin.y, fin.z, s.fin.on * 0.8))
	else:
		light("boss_ball", Vector4(ball.x, ball.y, ball.z, s.hunt))
	if room:
		room.visible = swapped
	_shafts.visible = s.flash > 0.02 and swapped
	# The floor, and what's under it.
	var open := smoothstep(up[0], up[0] + 1.5, t) * dark
	_hell.set_shader_parameter("open", open)
	_pit.visible = swapped and t >= up[0] and s.back_to_day < 1.0
	_tiled.visible = swapped and (t < up[3] + 5.0 or s.back_to_day > 0.0)
	if _tiled.visible:
		_draw_floor(t, up)
	var gone := Vector4(smoothstep(up[0] - 0.1, up[0] + 0.5, t), smoothstep(up[1] - 0.1, up[1] + 0.5, t), smoothstep(up[2] - 0.1, up[2] + 0.5, t), smoothstep(up[3] - 0.1, up[3] + 0.5, t))
	_cracks.visible = swapped and t > s.CRASH and t < up[3] + 2.0
	if _cracks.visible:
		var look: ShaderMaterial = _cracks.material_override
		look.set_shader_parameter("reach", _cracked(t))
		look.set_shader_parameter("glow", (0.55 + 0.8 * s.thump) * smoothstep(s.CRASH, s.CRASH + 0.3, t))
		look.set_shader_parameter("gone", gone)
	_draw_ice(delta, t, up, gone, ball)
	_draw_fire(t, open, organ)
	# Lamps.
	for i in 4:
		var g: Dictionary = s.giants.all[i]
		var lit: float = 0.0 if t < up[i] else (0.15 if t < up[i] + 0.5 and fmod((t - up[i]) * 14.0, 2.0) < 0.7 else 1.0) * (0.0 if s.playing and s.won <= 0.0 and not i in s.SINGS[s.phrase_now()] else 1.0) * (1.0 - s.back_to_day) * (1.0 - smoothstep(4.6, 7.4, s.won))
		g.shown += (lit - g.shown) * minf(1.0, delta * 16.0)
		var aim := Vector3(g.home.x, 10.6, g.home.z)
		if i == 0 and s.fin.on > 0.02 and t < up[0]:
			aim = Vector3(s.fin.x, 1.0, s.fin.z)
			g.shown = s.fin.on * 0.8
		spots[i].visible = g.shown > 0.01
		if spots[i].visible:
			# Five lots of shadows are too much for a laptop while there's a ball to follow as well.
			spots[i].shadow_enabled = not s.playing or s.won > 0.0
			spots[i].light_energy = 1.45 * g.shown
			spots[i].look_at_from_position(to_global(spots[i].position), to_global(aim), Vector3.RIGHT)
		point(beams[i], spots[i].position, aim, g.shown)
	_hunted = _hunted.lerp(to_local(ball), minf(1.0, delta * 7.0))
	hunter.visible = s.hunt > 0.01
	if hunter.visible:
		hunter.light_energy = 2.4 * s.hunt
		hunter.look_at_from_position(to_global(hunter.position), to_global(_hunted), Vector3.RIGHT)
	point(_hunt_beam, hunter.position, _hunted, s.hunt * 0.42)
	point(_flag_beam, Vector3(0, 46, -3), Vector3(0, 6, -3), smoothstep(s.CHORD, s.CHORD + 0.3, t) * dark * 1.5)
	for i in 4:
		var on := maxf(smoothstep(s.CHORD, s.CHORD + 0.5, t), smoothstep(up[i], up[i] + 0.5, t) * 0.55) * dark
		var from := Vector3(-15.0 + 10.0 * i, 38, -22)
		point(_sweeps[i], from, from + Vector3(sin((s.bar_now + i * 0.25) * TAU) * 0.55, -1.0, 0.35 + 0.3 * sin(t * 0.6 + i)), on * (0.55 + s.brass * 0.8 + s.beat_now * 0.7 + s.thump * 0.6))
	for i in _bolts.size():
		_bolts[i].visible = s.strike > 0.02 and (i == s.pick if s.pick < 2 else i > 1)
		if _bolts[i].visible:
			(_bolts[i].material_override as ShaderMaterial).set_shader_parameter("on", s.strike)
	var arms := smoothstep(s.TITLE, s.TOUR, t) * (1.0 - smoothstep(1.5, 4.5, s.won))
	_arms.visible = arms > 0.01
	(_arms.material_override as ShaderMaterial).set_shader_parameter("on", arms)
	_sparked.visible = swapped and open > 0.01 and s.back_to_day < 1.0
	_spark_look.set_shader_parameter("on", smoothstep(up[0], up[1], t) * (1.0 - s.back_to_day))
	_breathed.visible = t > up[0]
	_paper.visible = s.won > 0.4 and s.won < 24.0
	(_paper.material_override as ShaderMaterial).set_shader_parameter("since", s.won - 0.4)


## How far the cracks have got. They jump whenever something knocks from below.
func _cracked(t: float) -> float:
	var reach := 9.0 * smoothstep(show_.CRASH, show_.CRASH + 0.5, t)
	for at: float in show_.KNOCKS:
		reach += 6.3 * smoothstep(at, at + 0.35, t)
	return reach


## The floor goes in, quarter by quarter, and something swims about under it first.
func _draw_floor(t: float, up: Array) -> void:
	var s := show_
	var back: float = s.back_to_day
	for i in _tile_at.size():
		var each: Dictionary = _tile_at[i]
		var near: int = (0 if each.z > -3.0 else 1) if each.x > 0.0 else (3 if each.z > -3.0 else 2)
		var home: Vector3 = s.giants.all[near].home
		var off := Vector2(each.x - home.x, each.z - home.z)
		var u: float = maxf(0.0, t - up[near] - 0.15 - each.late - off.length() * 0.06)
		var drop := minf(60.0, 7.0 * u * u) * (1.0 - back)
		var lift := 0.0
		if u == 0.0:
			lift = s.fin.on * 1.15 * exp(-((each.x - s.fin.x) ** 2 + (each.z - s.fin.z) ** 2) / 5.0)
			lift += 0.9 * smoothstep(up[near] - 2.2, up[near] - 1.9, t) * exp(-off.length_squared() / 9.0)
			if t > s.CRASH:
				lift += 0.03 * sin(t * 38.0 + i)
			lift += s.thump * (0.06 + 0.16 * float(t > s.KNOCKS[0]) * float(i % 5 == 0))
		_tiles.set_instance_transform(i, Transform3D(Basis(each.spin, minf(u, 2.0) * 1.7 * (1.0 - back)), Vector3(each.x, -0.25 - drop + lift, each.z)))


func _draw_ice(delta: float, t: float, up: Array, gone: Vector4, ball: Vector3) -> void:
	var s := show_
	var at := PackedVector3Array()
	var was := PackedVector3Array()
	var all: Array = s.balls_near(ball)
	for each: Ball in all:
		var now := each.global_position
		var lag: Vector3 = _wakes.get(each, now)
		if lag.distance_to(now) > 12.0:
			lag = now
		lag = lag.lerp(now, 1.0 - exp(-1.5 * delta))
		_wakes[each] = lag
		at.append(now)
		was.append(lag)
	for each: Variant in _wakes.keys():
		if not is_instance_valid(each):
			_wakes.erase(each)
	var many := at.size()
	while at.size() < 4:
		at.append(Vector3(0, -999, 0))
		was.append(Vector3(0, -999, 0))
	var lit: float = s.sung * 0.12
	var thin: float = 1.0 - s.back_to_day * 0.25
	var floor_look: ShaderMaterial = _floor_ice.material_override
	var on := smoothstep(0.8, s.CRASH, t) * 0.55 + smoothstep(s.CRASH, up[2], t) * 0.45
	_floor_ice.visible = on > 0.01
	floor_look.set_shader_parameter("dense", on * thin)
	floor_look.set_shader_parameter("gone", gone * (1.0 - s.back_to_day))
	for look: ShaderMaterial in [floor_look] + road_ice.map(func(each: MeshInstance3D) -> Material: return each.material_override):
		look.set_shader_parameter("balls", at)
		look.set_shader_parameter("wakes", was)
		look.set_shader_parameter("many", many)
		look.set_shader_parameter("lit", lit)
		look.set_shader_parameter("swept", s.swept)
	for k in 5:
		var there := smoothstep(s.ROADS[k] + 1.0, s.ROADS[k] + 4.5, t) if k < 4 else smoothstep(s.CHORD + 1.5, s.CHORD + 5.0, t)
		if k < s.road.gone:
			there *= 1.0 - smoothstep(0.2, 1.4, s.course.clock - float(s.road._gone_at[k]))
		there *= 1.0 - smoothstep(5.0, 7.0, s.won)
		road_ice[k].visible = there > 0.01
		(road_ice[k].material_override as ShaderMaterial).set_shader_parameter("dense", there)
	_pit_ice.visible = _pit.visible
	(_pit_ice.material_override as ShaderMaterial).set_shader_parameter("dense", smoothstep(up[0] + 0.5, up[3] + 1.5, t) * (1.0 - s.back_to_day))


func _draw_fire(t: float, open: float, organ: float) -> void:
	var s := show_
	var blast: float = s.blast
	_fired.visible = s.swapped and (open > 0.0 or blast > 0.03)
	for i in _fire_at.size():
		var each: Dictionary = _fire_at[i]
		var k: float
		if each.kind == 3:
			# On their robes. Lower when the camera is right beside them.
			var g: Dictionary = each.who
			k = 0.0 if not g.root.visible or g.rise < 0.05 else clampf(g.heat * 1.15 * (0.75 + 0.25 * sin(t * 2.1 + i * 1.9)), 0.0, 1.2) * (1.0 - 0.6 * g.beside)
			if k > 0.04:
				var stands: Array = s.giants.flame(g, each.k)
				_fires.set_instance_transform(i, Transform3D(Basis(), to_local(stands[0])))
				each.wide = stands[1] * g.size
				each.high = stands[2] * g.size
		elif each.kind == 2:
			k = open * (0.34 + 0.22 * sin(t * 1.3 + i * 2.4) + 0.5 * minf(1.0, blast))
		else:
			var jet: float = clampf(blast * (1.05 if each.kind == 0 else 0.8) - (0.04 * (i % 3) if each.kind == 0 else 0.25), 0.0, 1.0) * (0.88 + 0.12 * sin(t * 27.0 + i * 9.0))
			k = maxf(organ * (0.8 + 0.3 * sin(t * 3.0 + i * 2.0)) if each.kind == 0 else 0.0, jet)
		_fires.set_instance_custom_data(i, Color(k if k > 0.04 else 0.0, i * 7.3, each.wide, each.high))

