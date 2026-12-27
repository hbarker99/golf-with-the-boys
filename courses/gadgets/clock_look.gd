extends Node3D
## The finished look of the marble run down the cathedral tower: stone, oak and brass, the
## clockwork on the walls, the windows and everything that answers a ball going by. It goes
## with clock_run.gd, in the same place, and nothing in it can be hit.
##
## A ball wakes the tower up as it comes down. The lanterns flare one after another, and small
## bells hang low over the run on cords. One rings only if a ball hits it, and it swings out of
## the way, so it never costs anybody their line. The other clock_ gadgets get their surfaces
## from `surface` here.
##
## The lanterns aren't real lights, which would be too many for a laptop. Their light is worked
## out in the corners of each shape, from the same list for all surfaces.

const LAMPS := 40
const LAMP_EVERY := 7.4
const BELL_EVERY := 3.7
const BELL_WIDE := 0.34
const BELL_TALL := 0.56
## How far round the curl of the run each bell hangs, in turn, so that no line gets them all
## and every line gets some. 0 is the end of the flat boards and 1 the rail.
const BELL_ROUND: Array[float] = [0.3, 0.7, 0.05, 0.5]
## How far the middle of a bell is from the boards, and how slow a ball is too slow to ring it.
const BELL_OFF := 0.47
const NUDGE := 0.8
## How bright a lantern is when nothing has come by, and for how long it stays up after that.
const DIM := 0.62
const AWAKE := 9.0
const PITCH := 0.62
const NOTES: Array[float] = [2.0, 1.8877, 1.6818, 1.4983, 1.3348, 1.2599, 1.1225, 1.0]

const HEAD := """
shader_type spatial;
render_mode specular_disabled, MODES;
const int LAMPS = 40;
uniform vec3 base;
uniform vec3 lamps[40];
uniform float shine[40];
uniform vec3 balls[4];
uniform vec3 paint : source_color = vec3(0.7);
varying vec3 here;
varying vec3 facing;
varying vec3 lit;
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	mat4 place = MODEL_MATRIX;
	here = (place * vec4(VERTEX, 1.0)).xyz - base;
	facing = normalize(mat3(place) * NORMAL);
	lit = vec3(0.0);
	for (int i = 0; i < LAMPS; i++) {
		vec3 to = lamps[i] - here;
		float far = dot(to, to);
		float near = max(0.0, 1.0 - far / 230.0);
		lit += vec3(1.0, 0.62, 0.28) * shine[i] * near * near * (0.3 + 0.7 * max(0.0, dot(facing, to * inversesqrt(far + 0.01)))) / (0.6 + far * 0.036);
	}
	lit += vec3(0.155, 0.108, 0.072);
	// The night comes in from above.
	lit += vec3(0.10, 0.15, 0.30) * (0.45 + 0.55 * facing.y) * (0.5 + 0.8 * smoothstep(20.0, 62.0, here.y));
	lit = 1.35 * (1.0 - exp(-lit / 1.35));
}
"""
const STONE := """
void fragment() {
	vec3 side = abs(facing);
	vec3 stone;
	if (side.y > 0.75) {
		vec2 at = here.xz / 1.5;
		at.x += 0.5 * mod(floor(at.y), 2.0);
		vec2 edge = min(fract(at), 1.0 - fract(at)) * 1.5;
		stone = paint * (0.75 + 0.3 * some(at)) * (0.8 + 0.3 * smoothly(here.xz * 3.0));
		stone *= mix(0.45, 1.0, smoothstep(0.01, 0.05, min(edge.x, edge.y)));
	} else {
		float across = side.x > side.z ? here.z : here.x;
		vec2 at = vec2(across / 1.5, here.y / 0.62);
		at.x += 0.5 * mod(floor(at.y), 2.0) + 0.2 * some(vec2(floor(at.y), 5.0));
		vec2 edge = min(fract(at), 1.0 - fract(at)) * vec2(1.5, 0.62);
		float joint = smoothstep(0.004, 0.018 + fwidth(here.y), min(edge.x, edge.y));
		stone = paint * (0.84 + 0.20 * some(at)) * (0.75 + 0.35 * smoothly(vec2(across, here.y) * 2.3) + 0.12 * smoothly(vec2(across, here.y) * 11.0));
		stone *= mix(0.62, 1.0, joint);
		// Damp and candle smoke.
		stone *= 0.78 + 0.3 * smoothly(vec2(across * 0.35, here.y * 0.12));
	}
	ALBEDO = stone * 0.35;
	EMISSION = stone * lit;
	ROUGHNESS = 1.0;
}
"""
## With `laid`, UV says how far across and along the run a board is, wherever it's known.
const WOOD := """
uniform float laid = 0.0;
void fragment() {
	vec3 side = abs(facing);
	vec2 at = laid > 0.5 && UV.y > -900.0 ? UV : (side.y > 0.7 ? here.zx : (side.x > side.z ? here.yz : here.yx));
	float board = at.x / 0.46;
	float row = floor(board);
	float end = at.y / 3.1 + 0.37 * row;
	float edge = min(fract(board), 1.0 - fract(board)) * 0.46;
	float butt = min(fract(end), 1.0 - fract(end)) * 3.1;
	float grain = smoothly(vec2(at.x * 19.0, at.y * 0.9 + row * 7.0)) * 0.6 + smoothly(vec2(at.x * 60.0, at.y * 2.2)) * 0.4;
	vec3 wood = paint * (0.74 + 0.36 * some(vec2(row, floor(end)))) * (0.70 + 0.55 * grain);
	float blur = fwidth(board) * 0.46;
	wood *= mix(0.32, 1.0, smoothstep(0.006, 0.02 + blur, edge)) * mix(0.4, 1.0, smoothstep(0.01, 0.03 + blur, butt));
	// Two nails at the end of every board.
	float nail = length(vec2(abs(edge - 0.10), butt - 0.12));
	wood *= mix(0.4, 1.0, smoothstep(0.02, 0.035 + blur, nail));
	vec3 light = lit;
	for (int i = 0; i < 4; i++) {
		vec3 off = here - balls[i];
		light *= 1.0 - 0.72 * (1.0 - smoothstep(0.05, 0.34, length(off.xz))) * (1.0 - smoothstep(0.2, 1.6, -off.y)) * step(off.y, 0.1);
	}
	float worn = laid > 0.5 && UV.y > -900.0 ? 1.0 - smoothstep(0.2, 1.5, abs(UV.x)) : 0.0;
	wood *= 1.0 + 0.35 * worn;
	// The lanterns lie on the polish in long streaks.
	float gloss = pow(1.0 - abs(dot(normalize(VIEW), NORMAL)), 3.0) * (0.35 + 0.65 * worn);
	ALBEDO = wood * 0.35;
	EMISSION = wood * light + light * gloss * 0.30;
	ROUGHNESS = 1.0;
}
"""
const METAL := """
void fragment() {
	vec3 way = NORMAL;
	float sky = 0.5 + 0.5 * way.y;
	float band = smoothstep(0.45, 0.62, sky) * 0.55 + smoothstep(0.80, 0.95, sky) * 0.7 + 0.42;
	float rim = pow(1.0 - abs(dot(normalize(VIEW), way)), 3.0);
	float worn = 0.78 + 0.32 * smoothly(here.xy * 2.1 + here.z) + 0.10 * smoothly(here.yz * 17.0);
	vec3 metal = paint * band * worn;
	vec3 light = lit;
	for (int i = 0; i < 4; i++) {
		vec3 off = here - balls[i];
		light *= 1.0 - 0.6 * (1.0 - smoothstep(0.05, 0.34, length(off.xz))) * (1.0 - smoothstep(0.2, 1.6, -off.y)) * step(off.y, 0.1);
	}
	ALBEDO = metal * 0.3;
	EMISSION = metal * (light * 1.25 + 0.05) + light * rim * paint * 0.7;
	ROUGHNESS = 1.0;
}
"""
## The top of a cog: turned rings, and spokes let into it. UV is metres from the middle.
const COG := """
uniform float radius = 5.0;
void fragment() {
	float far = length(UV);
	float turn = atan(UV.y, UV.x);
	float rings = 0.88 + 0.12 * sin(far * 34.0) * smoothstep(0.09, 0.03, fwidth(far));
	vec3 brass = paint * rings * (0.85 + 0.25 * smoothly(UV * 1.7));
	// The turned brass catches the light in two fans, as a record does.
	float fan = pow(abs(cos(turn * 1.0 + 0.6)), 10.0);
	float part = abs(fract(turn * 6.0 / TAU) - 0.5) * TAU / 6.0 * far;
	float inside = smoothstep(1.25, 1.30, far) * (1.0 - smoothstep(radius - 1.30, radius - 1.25, far));
	float dark = inside * (1.0 - smoothstep(0.0, 0.05, abs(part - 0.42) - 0.05));
	dark = max(dark, 1.0 - smoothstep(0.0, 0.05, abs(far - radius + 1.25) - 0.05));
	dark = max(dark, 1.0 - smoothstep(0.0, 0.05, abs(far - 1.25) - 0.05));
	float inlay = inside * step(0.42, part);
	brass = mix(brass, vec3(0.20, 0.12, 0.07) * (0.8 + 0.4 * smoothly(UV * vec2(3.0, 23.0))), inlay * 0.85);
	brass = mix(brass, vec3(0.05, 0.04, 0.03), dark * 0.8);
	float notch = 1.0 - smoothstep(0.0, 0.03, abs(fract(turn * 60.0 / TAU) - 0.5) * TAU / 60.0 * far - 0.02);
	brass = mix(brass, vec3(0.06, 0.05, 0.03), notch * smoothstep(radius - 0.75, radius - 0.72, far) * (1.0 - smoothstep(radius - 0.42, radius - 0.38, far)));
	vec3 light = lit;
	for (int i = 0; i < 4; i++) {
		vec3 off = here - balls[i];
		light *= 1.0 - 0.7 * (1.0 - smoothstep(0.05, 0.34, length(off.xz))) * (1.0 - smoothstep(0.2, 1.6, -off.y)) * step(off.y, 0.1);
	}
	ALBEDO = brass * 0.35;
	EMISSION = brass * light * (0.95 + 1.1 * fan * (1.0 - inlay));
	ROUGHNESS = 1.0;
}
"""
## A pair of pointed lights under a rose, in a stone frame, with Lincoln at night outside.
const WINDOW := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform vec2 size = vec2(5.0, 9.0);
uniform float slats = 0.0;
varying vec3 way;
varying vec3 at_world;
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
// Below 0 is inside a pointed arch, `wide` to each side, that starts to close at `spring`.
float arch(vec2 p, float wide, float spring) {
	p.x = abs(p.x);
	return p.y < spring ? p.x - wide : length(p - vec2(-wide, spring)) - 2.0 * wide;
}
vec3 night(vec3 v) {
	float up = v.y / length(v.xz);
	float turn = atan(v.x, v.z);
	vec3 sky = mix(vec3(0.10, 0.17, 0.36), vec3(0.015, 0.03, 0.10), clamp(up * 1.6, 0.0, 1.0));
	sky += step(0.9975, some(vec2(turn, up) * 260.0)) * 0.5 * step(0.05, up);
	vec3 moon = normalize(vec3(-0.75, 0.42, 0.55));
	float near = dot(normalize(v), moon);
	sky += vec3(0.75, 0.85, 1.0) * (smoothstep(0.9975, 0.9980, near) + 0.35 * pow(max(near, 0.0), 60.0));
	float hill = -0.03 + 0.012 * sin(turn * 5.0) + 0.006 * sin(turn * 17.0);
	// The castle, out to the west.
	float off = turn - 0.05;
	float castle = -0.005 + 0.02 * step(abs(off), 0.16) + 0.03 * step(abs(off - 0.07), 0.022) + 0.006 * step(0.5, fract(off * 60.0));
	if (up < max(hill, abs(off) < 0.16 ? castle : -1.0)) {
		vec3 land = vec3(0.012, 0.022, 0.045);
		if (abs(off) < 0.16 && up > hill) {
			return vec3(0.42, 0.27, 0.12) * (0.6 + 6.0 * (up - hill));
		}
		float deep = 1.0 / max(0.03, -up);
		vec2 street = vec2(turn * 60.0, deep * 6.0);
		float roof = some(street);
		land += vec3(0.02, 0.03, 0.06) * roof;
		vec2 pane = fract(street) - 0.5;
		land += vec3(1.0, 0.58, 0.20) * step(0.80, some(street + 40.0)) * step(abs(pane.x), 0.16) * step(abs(pane.y), 0.14) * smoothstep(-0.9, -0.08, up);
		return land;
	}
	return sky;
}
void vertex() {
	at_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = (vec2(UV.x, 1.0 - UV.y) - vec2(0.5, 0.0)) * size;
	float wide = size.x * 0.5 - 0.12;
	float spring = size.y - 0.25 - wide * 1.74;
	float outer = arch(p - vec2(0.0, 0.25), wide, spring);
	if (outer > 0.0 || p.y < 0.12) {
		discard;
	}
	float light = wide * 0.5 - 0.24;
	vec2 half_at = vec2(abs(p.x) - wide * 0.5 + 0.09, p.y - 0.45);
	float glass = arch(half_at, light, spring - 0.9);
	glass = max(glass, -half_at.y);
	vec2 rose = p - vec2(0.0, spring + wide * 0.62);
	vec2 petal = abs(rose);
	float leaf = min(length(petal - vec2(0.42, 0.0) * wide * 0.5), length(petal - vec2(0.0, 0.42) * wide * 0.5)) - 0.27 * wide * 0.5 - 0.1;
	glass = min(glass, leaf);
	vec3 v = at_world - CAMERA_POSITION_WORLD;
	if (glass < 0.0) {
		vec3 out_there = night(v);
		vec2 lead = fract(vec2(p.x + p.y * 0.7, p.x - p.y * 0.7) / 0.55);
		float bar = min(min(lead.x, 1.0 - lead.x), min(lead.y, 1.0 - lead.y));
		out_there *= mix(0.35, 1.0, smoothstep(0.02, 0.05 + fwidth(p.x), bar));
		if (slats > 0.5 && half_at.y < spring - 1.2) {
			float slat = fract(p.y / 0.62);
			out_there = mix(vec3(0.035, 0.05, 0.09) * (0.5 + slat), out_there, smoothstep(0.58, 0.62, slat));
			out_there += vec3(0.10, 0.14, 0.24) * smoothstep(0.50, 0.56, slat) * (1.0 - smoothstep(0.58, 0.60, slat));
		}
		ALBEDO = out_there * 1.5;
	} else {
		// The stone, bright where its edge catches the moon.
		float bevel = smoothstep(0.0, 0.16, glass);
		vec3 stone = mix(vec3(0.36, 0.42, 0.56), vec3(0.17, 0.145, 0.12), bevel);
		stone *= 0.8 + 0.3 * some(vec2(p.x * 2.0, p.y * 1.7));
		stone *= mix(0.45, 1.0, smoothstep(0.0, 0.10, -outer));
		ALBEDO = stone;
	}
}
"""
## Moonlight in the dust, and the glow on the wall behind a lantern. Both only add light.
const SHAFT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
varying vec3 seen;
void vertex() {
	seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float side = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	float dust = 0.75 + 0.25 * sin(UV.x * 23.0 + UV.y * 3.0 + TIME * 0.35) * sin(UV.x * 9.0 - TIME * 0.2);
	ALBEDO = vec3(0.30, 0.45, 0.85) * side * dust * (1.0 - UV.y) * smoothstep(0.0, 0.06, UV.y) * 0.24 * smoothstep(1.5, 6.0, length(seen));
}
"""
const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never, fog_disabled;
void fragment() {
	float far = length(UV - 0.5) * 2.0;
	float soft = max(0.0, 1.0 - far);
	ALBEDO = vec3(1.0, 0.55, 0.20) * (soft * soft * 0.55 + pow(soft, 7.0) * 0.6) * COLOR.r;
}
"""
const FLAME := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	ALBEDO = mix(vec3(1.0, 0.45, 0.10), vec3(1.0, 0.93, 0.70), clamp(COLOR.r * 0.8 + 0.1, 0.0, 1.0)) * (0.55 + 0.5 * COLOR.r);
}
"""
## The clock from behind: the dial is glass, with a light somewhere.
const DIAL := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D face : filter_linear_mipmap;
void fragment() {
	float far = length(UV - 0.5) * 2.0;
	if (far > 0.995) {
		discard;
	}
	float ink = texture(face, vec2(1.0 - UV.x, UV.y)).r;
	float turn = atan(UV.y - 0.5, UV.x - 0.5);
	float glass = 0.92 - 0.35 * far * far;
	vec3 milk = vec3(1.0, 0.80, 0.48) * glass;
	float lead = min(abs(sin(turn * 6.0)) * far, abs(far - 0.55) * 6.0);
	milk *= mix(0.55, 1.0, smoothstep(0.02, 0.05, lead));
	ALBEDO = mix(vec3(0.03, 0.02, 0.015), milk, ink) * 0.95;
	ALBEDO *= mix(0.12, 1.0, smoothstep(0.0, 0.02, 0.97 - far));
}
"""
const PAINTS := {
	"stone": [STONE, Color("c9b48c")], "floor": [STONE, Color("b9a684")],
	"oak": [WOOD, Color("a8713f")], "boards": [WOOD, Color("a8713f")], "beam": [WOOD, Color("6f4a2b")],
	"brass": [METAL, Color("e0a83e")], "bronze": [METAL, Color("7f8a62")], "iron": [METAL, Color("6a6258")],
	"copper": [METAL, Color("c9713f")], "steel": [METAL, Color("a9b0ba")],
}

static var _made := {}
static var _shaders := {}

var _course: Course
var _run: GDScript
var _cog: GDScript
var _trains: Array = []
var _lamps := PackedVector3Array()
var _shine := PackedFloat32Array()
var _woken := PackedFloat32Array()
var _halos: MultiMesh
var _flames: MultiMesh
var _bells: MultiMesh
var _cords: MultiMesh
## Where each one hangs from, how long its cord is, and which way it was knocked and how far.
var _bell_at: Array[Transform3D] = []
var _cord := PackedFloat32Array()
var _knock: Array[Vector3] = []
## Where each ball was the last time.
var _were := {}
var _rung := PackedFloat32Array()
var _voices: Array[AudioStreamPlayer3D] = []
var _voice := 0
var _hands: Array[Node3D] = []
var _weights: Array[Node3D] = []
var _light: OmniLight3D


## One of PAINTS. `both` is for thin things seen from either side.
static func surface(kind: String, both := false) -> ShaderMaterial:
	var key := kind + ("+" if both else "")
	if not _made.has(key):
		_made[key] = _new(PAINTS[kind][0], both)
		_made[key].set_shader_parameter("paint", PAINTS[kind][1])
		if kind == "boards":
			_made[key].set_shader_parameter("laid", 1.0)
	return _made[key]


## The top of a cog this big.
static func cog_top(radius: float) -> ShaderMaterial:
	var key := "cog%.2f" % radius
	if not _made.has(key):
		_made[key] = _new(COG, false)
		_made[key].set_shader_parameter("paint", Color("e0a83e"))
		_made[key].set_shader_parameter("radius", radius)
	return _made[key]


static func _new(code: String, both: bool) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _shader(HEAD.replace("MODES", "cull_disabled" if both else "cull_back") + code)
	return made


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var made := Shader.new()
		made.code = code
		_shaders[code] = made
	return _shaders[code]


static func _plain(code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _shader(code)
	return made


## A cog standing in its own x and y, facing z, with real spokes and teeth PITCH apart.
static func cog_mesh(radius: float, thick: float, spokes: int) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var teeth := roundi(TAU * radius / PITCH)
	var half := thick / 2.0
	var outline: Array[Vector2] = []
	for i in teeth:
		for corner: Vector2 in [Vector2(-0.30, -0.14), Vector2(-0.14, 0.16), Vector2(0.14, 0.16), Vector2(0.30, -0.14)]:
			outline.append(Vector2.from_angle(TAU * (i + corner.x) / teeth) * (radius + corner.y))
	var bore := maxf(radius * 0.74, radius - 0.75)
	var count := outline.size()
	for i in count:
		var a := outline[i]
		var b := outline[(i + 1) % count]
		var in_a := a.normalized() * bore
		var in_b := b.normalized() * bore
		_face(tool, [_at(in_a, half), _at(a, half), _at(b, half), _at(in_b, half)])
		_face(tool, [_at(a, half), _at(a, -half), _at(b, -half), _at(b, half)])
		_face(tool, [_at(in_b, half), _at(in_b, -half), _at(in_a, -half), _at(in_a, half)])
	var hub := maxf(0.28, radius * (0.2 if spokes else 0.06))
	for i in spokes:
		var way := Vector2.from_angle(TAU * i / spokes)
		var side := way.orthogonal()
		var wide := maxf(0.10, radius * 0.055)
		var low := half * 0.6
		var p := [way * hub * 0.8 - side * wide * 1.5, way * bore * 1.02 - side * wide, way * bore * 1.02 + side * wide, way * hub * 0.8 + side * wide * 1.5]
		_face(tool, [_at(p[3], low), _at(p[2], low), _at(p[1], low), _at(p[0], low)] if side.cross(way) > 0.0 else [_at(p[0], low), _at(p[1], low), _at(p[2], low), _at(p[3], low)])
		_face(tool, [_at(p[0], low), _at(p[0], -low), _at(p[1], -low), _at(p[1], low)])
		_face(tool, [_at(p[2], low), _at(p[2], -low), _at(p[3], -low), _at(p[3], low)])
	for i in 20:
		var a := Vector2.from_angle(TAU * i / 20.0) * hub
		var b := Vector2.from_angle(TAU * (i + 1) / 20.0) * hub
		var high := half * 1.5
		_face(tool, [Vector3(0, 0, high * 1.25), _at(a, high), _at(b, high), Vector3(0, 0, high * 1.25)])
		_face(tool, [_at(a, high), _at(a, -half), _at(b, -half), _at(b, high)])
	tool.generate_normals()
	return tool.commit()


static func _at(flat: Vector2, deep: float) -> Vector3:
	return Vector3(flat.x, flat.y, deep)


## Four corners, anticlockwise from outside.
static func _face(tool: SurfaceTool, p: Array) -> void:
	for k: int in [0, 2, 1, 0, 3, 2]:
		tool.set_uv(Vector2(0, -999))
		tool.add_vertex(p[k])


## Something turned on a lathe: [distance from the middle, height] from the top down.
static func turned(outline: Array, sides := 40) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outline.size() - 1:
		tool.set_smooth_group(0)
		for k in sides:
			var a := Vector2.from_angle(TAU * k / sides)
			var b := Vector2.from_angle(TAU * (k + 1) / sides)
			var top: Array = outline[i]
			var low: Array = outline[i + 1]
			_face(tool, [Vector3(a.x * top[0], top[1], a.y * top[0]), Vector3(b.x * top[0], top[1], b.y * top[0]),
				Vector3(b.x * low[0], low[1], b.y * low[0]), Vector3(a.x * low[0], low[1], a.y * low[0])])
	tool.generate_normals()
	return tool.commit()


## A bell this wide at the mouth and this tall, hanging from 0.
static func bell_mesh(wide: float, tall: float, sides := 40) -> ArrayMesh:
	var line: Array = []
	for p: Vector2 in [Vector2(0.0, 0.0), Vector2(0.34, 0.01), Vector2(0.50, 0.06), Vector2(0.55, 0.14), Vector2(0.58, 0.24), Vector2(0.60, 0.25), Vector2(0.60, 0.28), Vector2(0.58, 0.29),
			Vector2(0.61, 0.45), Vector2(0.67, 0.62), Vector2(0.77, 0.78), Vector2(0.81, 0.82), Vector2(0.82, 0.85), Vector2(0.93, 0.94), Vector2(1.0, 1.0), Vector2(0.93, 1.0), Vector2(0.72, 0.75), Vector2(0.5, 0.2)]:
		line.append([p.x * wide, -p.y * tall])
	return turned(line, sides)


func setup(piece: Piece) -> void:
	_course = piece.course
	_run = _course.gadget("clock_run.gd")
	_cog = _course.gadget("clock_cog.gd")
	_hang_lamps()
	_hang_bells()
	_windows()
	_clockwork()
	_dial()
	_timber()
	_light = OmniLight3D.new()
	_light.omni_range = 7.0
	_light.light_color = Color("ffd09a")
	_light.light_energy = 1.3
	add_child(_light)
	_turn()
	_glow(1.0)


## On the wall over the run, `up` above the top of the boards there, facing in.
func _by_wall(s: float, up: float, off := 0.0) -> Transform3D:
	var way: Array[Vector2] = _run.along(s)
	var out := Vector3(-way[1].y, 0, way[1].x)
	var bend: bool = fposmod(s, _run.LAP / 4.0) > _run.SIDE
	var middle: Vector3 = _run.place(s)
	var reach: float = (_run.WIDE + _run.CURL + 0.06) if bend else _run.ROOM - _run.HALF
	var basis := Basis(Vector3(way[1].x, 0, way[1].y), Vector3.UP, -out)
	if basis.determinant() < 0.0:
		basis.x = -basis.x
	return Transform3D(basis, Vector3(middle.x, _run.height(s) + (3.2 if bend else 2.6) + up, middle.z) + out * (reach - off))


func _stretches() -> PackedFloat32Array:
	return PackedFloat32Array([_run.FIRST.x + 2.0, _run.FIRST.y - 1.0, _run.LAST.x + 2.0, _run.LAST.y - 1.0])


func _hang_lamps() -> void:
	var places: Array[Transform3D] = []
	var ends := _stretches()
	for part in 2:
		var s := ends[part * 2]
		while s < ends[part * 2 + 1]:
			places.append(_by_wall(s, 1.5, 0.55))
			s += LAMP_EVERY
	# Over the green, by the little cog, by the tee and up among the bells.
	for spare: Vector3 in [Vector3(-9.0, 5.0, -12.0), Vector3(-12.0, 5.0, -4.0), Vector3(-4.0, 4.6, 12.0), Vector3(2.6, 4.4, -12.0), Vector3(9.0, 4.4, -12.0), Vector3(12.0, 5.2, -5.0), Vector3(-10.5, _run.TOP + 4.2, 12.0), Vector3(-12.0, _run.TOP + 4.5, -3.0), Vector3(12.0, _run.TOP + 4.5, 0.0), Vector3(0.0, _run.TOP + 5.0, -12.0)]:
		var inwards := -Vector3(signf(spare.x), 0, 0) if absf(spare.x) > absf(spare.z) else -Vector3(0, 0, signf(spare.z))
		places.append(Transform3D(Basis(Vector3.UP.cross(inwards), Vector3.UP, inwards), spare))
	places.resize(mini(places.size(), LAMPS - 4))
	var cage := SurfaceTool.new()
	var bars: Array[Transform3D] = []
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.2, 0.2]:
			bars.append(Transform3D(Basis.from_scale(Vector3(0.05, 0.7, 0.05)), Vector3(x, 0, z)))
	bars.append(Transform3D(Basis.from_scale(Vector3(0.52, 0.07, 0.52)), Vector3(0, -0.38, 0)))
	bars.append(Transform3D(Basis.from_scale(Vector3(0.56, 0.08, 0.56)), Vector3(0, 0.36, 0)))
	bars.append(Transform3D(Basis.from_scale(Vector3(0.28, 0.2, 0.28)), Vector3(0, 0.5, 0)))
	bars.append(Transform3D(Basis.from_scale(Vector3(0.07, 0.07, 0.75)), Vector3(0, 0.72, -0.28)))
	bars.append(Transform3D(Basis.from_scale(Vector3(0.05, 0.25, 0.05)), Vector3(0, 0.62, 0)))
	for bar in bars:
		cage.append_from(Build.box_mesh(Vector3.ONE), 0, bar)
	_many(cage.commit(), places, surface("iron"))
	var fire: Array[Transform3D] = []
	var glow: Array[Transform3D] = []
	for place in places:
		_lamps.append(place.origin + place.basis.z * 0.3)
		fire.append(place * Transform3D(Basis.from_scale(Vector3(0.3, 0.52, 0.3)), Vector3(0, -0.04, 0)))
		glow.append(place * Transform3D(Basis.IDENTITY, Vector3(0, -0.1, -0.32)))
	_flames = _many(Build.sphere_mesh(0.5, 8), fire, _plain(FLAME), true)
	var spot := QuadMesh.new()
	spot.size = Vector2(5.6, 5.6)
	_halos = _many(spot, glow, _plain(HALO), true)
	_shine.resize(LAMPS)
	_woken.resize(LAMPS)
	_woken.fill(-100.0)
	_shine.fill(0.85)
	# Light without a lantern: from the dial, over the great cog, by the bridge and by the little cog.
	for at: Vector3 in [_on_wall(1, 0.0, 38.4, 2.2).origin, Vector3(0, _run.COG_TOP + 6.0, 0), Vector3(0, 21.0, 0), Vector3(2.0, 2.6, -3.0)]:
		if _lamps.size() < LAMPS:
			_lamps.append(at)
	while _lamps.size() < LAMPS:
		_lamps.append(Vector3(0, -900, 0))


func _hang_bells() -> void:
	var ends := _stretches()
	var arms: Array[Transform3D] = []
	for part in 2:
		var s := ends[part * 2] + BELL_EVERY / 2.0
		while s < ends[part * 2 + 1]:
			var turn: float = _run.SWEEP * _run._bank(s) * BELL_ROUND[_bell_at.size() % BELL_ROUND.size()]
			var off: float = _run.CURL - BELL_OFF
			var bell: Vector3 = _run.place(s, _run.WIDE + sin(turn) * off, _run.CURL - cos(turn) * off) + Vector3.UP * BELL_TALL / 2.0
			var wall := _by_wall(s, 0.5)
			var from := Vector3(bell.x, wall.origin.y, bell.z)
			_bell_at.append(Transform3D(wall.basis, from))
			_cord.append(from.y - bell.y)
			_knock.append(Vector3.ZERO)
			var out := maxf(0.3, (from - wall.origin).dot(wall.basis.z))
			arms.append(Transform3D(wall.basis * Basis.from_scale(Vector3(1, 1, out)), from))
			s += BELL_EVERY
	_rung.resize(_bell_at.size())
	_rung.fill(-100.0)
	_bells = _many(bell_mesh(BELL_WIDE, BELL_TALL, 12), _bell_at, surface("brass", true))
	_cords = _many(Build.box_mesh(Vector3(0.035, 1.0, 0.035)), _bell_at, surface("iron"))
	for i in _bell_at.size():
		_swing(i, 0.0)
	var arm := SurfaceTool.new()
	arm.append_from(Build.box_mesh(Vector3.ONE), 0, Transform3D(Basis.from_scale(Vector3(0.06, 0.06, 1.0)), Vector3(0, 0.0, -0.5)))
	arm.append_from(Build.box_mesh(Vector3.ONE), 0, Transform3D(Basis.from_scale(Vector3(0.22, 0.4, 0.06)), Vector3(0, 0.0, -0.97)))
	_many(arm.commit(), arms, surface("iron"))
	var file := _course.gadget_folder.path_join("../sounds/lincoln-handbell.ogg").simplify_path()
	if FileAccess.file_exists(file):
		var sound := AudioStreamOggVorbis.load_from_file(file)
		for i in 5:
			var voice := AudioStreamPlayer3D.new()
			voice.stream = sound
			voice.unit_size = 9.0
			voice.max_db = -14.0
			add_child(voice)
			_voices.append(voice)


## Many of one thing. Not in the way of the camera either: see peek.gd.
func _many(shape: Mesh, places: Array[Transform3D], look: Material, colored := false) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = colored
	many.mesh = shape
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = look
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	return many


## On the inside of wall `side`, which is +z, +x, -z, -x: `x` to the right, `up` from the vault.
func _on_wall(side: int, x: float, up: float, off: float) -> Transform3D:
	var way := Basis(Vector3.UP, side * PI / 2.0)
	return Transform3D(way * Basis(Vector3.UP, PI), way * Vector3(-x, up, _run.ROOM - off))


func _windows() -> void:
	var small: Array[Transform3D] = []
	for each: Array in [[0, 0.0, 43.4], [2, 0.0, 50.2], [3, 0.0, 28.2], [1, 0.0, 21.6], [2, 0.0, 19.2]]:
		small.append(_on_wall(each[0], each[1], each[2], 0.04))
	var pane := QuadMesh.new()
	pane.size = Vector2(5.0, 9.0)
	_many(pane, small, _plain(WINDOW))
	var tall: Array[Transform3D] = []
	var shafts: Array[Transform3D] = []
	for side in 4:
		for x: float in [-4.6, 4.6]:
			tall.append(_on_wall(side, x, _run.TOP + 6.5, 0.04))
	var high := QuadMesh.new()
	high.size = Vector2(4.6, 10.4)
	var louvred := _plain(WINDOW)
	louvred.set_shader_parameter("slats", 1.0)
	louvred.set_shader_parameter("size", Vector2(4.6, 10.4))
	_many(high, tall, louvred)
	# The moon is out to the west, so its light comes in there and lies towards the east.
	for from: Array in [[0, -4.6, _run.TOP + 7.0], [0, 4.6, _run.TOP + 7.0], [3, -4.6, _run.TOP + 7.0], [3, 4.6, _run.TOP + 7.0], [0, 0.0, 44.0], [3, 0.0, 28.6]]:
		var start := _on_wall(from[0], from[1], from[2], 0.3).origin
		var way := (Vector3(0.75, -0.62, -0.55) if from[0] == 3 else Vector3(0.35, -0.62, -0.85)).normalized()
		var side := way.cross(Vector3.UP).normalized()
		for turn: float in [0.0, 60.0, 120.0]:
			var flat := side.rotated(way, deg_to_rad(turn))
			shafts.append(Transform3D(Basis(flat * 3.4, -way * 17.0, flat.cross(-way)), start + way * 8.5))
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	_many(sheet, shafts, _plain(SHAFT))


## Trains of cogs on the walls, each driven by the one before it, so their teeth always meet.
## The first is [side, x, up, radius, speed], the rest [radius, the way it lies in degrees].
func _clockwork() -> void:
	for train: Array in [
		[[3, 2.2, 46.4, 3.7, 0.16], [1.5, 200.0], [2.5, 140.0], [0.9, 60.0], [1.3, 20.0]],
		[[2, -2.0, 33.6, 4.0, -0.14], [1.2, 35.0], [2.3, 75.0], [1.0, 330.0], [1.7, 300.0]],
		[[0, 2.6, 22.4, 3.4, 0.18], [1.0, 165.0], [2.6, 190.0], [1.3, 80.0], [0.8, 20.0]],
		[[1, -5.0, 33.6, 1.3, 0.5], [0.8, 60.0]],
		[[3, 1.0, 4.6, 1.9, 0.3], [1.0, 10.0], [1.5, 340.0]],
		[[2, 5.6, 7.8, 2.4, -0.24], [1.0, 185.0], [1.8, 160.0], [0.8, 230.0]],
		[[0, -6.4, 38.6, 1.6, 0.4], [1.0, 95.0], [1.5, 80.0]],
		[[2, 5.6, 47.6, 1.7, -0.36], [1.1, 100.0], [1.6, 85.0]]]:
		var first: Array = train[0]
		var made: Array = []
		var at := Vector2(first[1], first[2])
		for i in train.size():
			var want: float = first[3] if i == 0 else train[i][0]
			var radius := roundi(TAU * want / PITCH) * PITCH / TAU
			var lies := 0.0
			if i > 0:
				lies = deg_to_rad(train[i][1])
				at += Vector2.from_angle(lies) * (radius + made[-1].radius)
			var node := MeshInstance3D.new()
			node.mesh = cog_mesh(radius, 0.42 if radius > 2.0 else 0.32, 6 if radius > 2.0 else (5 if radius > 1.2 else 4))
			node.material_override = surface(["brass", "steel", "copper"][i % 3])
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.transform = _on_wall(first[0], at.x, at.y, 0.55)
			add_child(node)
			made.append({"node": node, "radius": radius, "lies": lies, "still": node.basis})
		_trains.append({"speed": first[4], "cogs": made})
	# Weights on chains, one going down while the other comes up.
	for x: float in [-6.2, -5.0]:
		var weight := Node3D.new()
		weight.transform = _on_wall(0, x, 26.0, 0.8)
		add_child(weight)
		Build.mesh(weight, turned([[0.0, 0.0], [0.16, 0.0], [0.2, -0.3], [0.42, -0.42], [0.42, -2.0], [0.34, -2.1], [0.0, -2.1]], 16), Vector3.ZERO, surface("iron"))
		Build.mesh(weight, Build.box_mesh(Vector3(0.07, 12.0, 0.07)), Vector3.UP * 6.0, surface("steel"))
		_weights.append(weight)


func _dial() -> void:
	var file := _course.gadget_folder.path_join("../textures/lincoln-clock-dial.webp").simplify_path()
	if not FileAccess.file_exists(file):
		return
	var picture := Image.load_from_file(file)
	picture.generate_mipmaps()
	var look := _plain(DIAL)
	look.set_shader_parameter("face", ImageTexture.create_from_image(picture))
	var pane := QuadMesh.new()
	pane.size = Vector2.ONE * 9.6
	var here: Array[Transform3D] = [_on_wall(1, 0.0, 38.4, 0.05)]
	_many(pane, here, look)
	var ring := cog_mesh(4.95, 0.4, 0)
	var rim := MeshInstance3D.new()
	rim.mesh = ring
	rim.material_override = surface("brass")
	rim.transform = _on_wall(1, 0.0, 38.4, 0.25)
	add_child(rim)
	for hand: Array in [[2.4, 0.34], [3.9, 0.22]]:
		var turning := Node3D.new()
		turning.transform = _on_wall(1, 0.0, 38.4, 0.4)
		add_child(turning)
		var arrow := SurfaceTool.new()
		arrow.append_from(Build.box_mesh(Vector3.ONE), 0, Transform3D(Basis.from_scale(Vector3(hand[1], hand[0] + 0.7, 0.08)), Vector3(0, hand[0] / 2.0 - 0.35, 0)))
		arrow.append_from(Build.box_mesh(Vector3.ONE), 0, Transform3D(Basis(Vector3.BACK, PI / 4.0) * Basis.from_scale(Vector3(0.6, 0.6, 0.08)), Vector3(0, hand[0] * 0.72, 0)))
		Build.mesh(turning, arrow.commit(), Vector3.ZERO, surface("iron"))
		_hands.append(turning)


## What holds it all up.
func _timber() -> void:
	var props: Array[Transform3D] = []
	var ends := PackedFloat32Array([_run.FIRST.x + 3.0, _run.FIRST.y - 1.0, _run.LAST.x + 1.0, _run.LAST.y - 12.0])
	for part in 2:
		var s := ends[part * 2]
		while s < ends[part * 2 + 1]:
			var way: Array[Vector2] = _run.along(s)
			var out := Vector3(-way[1].y, 0, way[1].x)
			var from: Vector3 = _run.place(s, -1.3, -0.45)
			props.append(Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)), from))
			s += 4.06
	var prop := SurfaceTool.new()
	prop.append_from(Build.box_mesh(Vector3.ONE), 0, Transform3D(Basis.from_scale(Vector3(4.2, 0.36, 0.36)), Vector3(2.1, -0.18, 0)))
	prop.append_from(Build.box_mesh(Vector3.ONE), 0, Transform3D(Basis(Vector3.BACK, deg_to_rad(-42.0)) * Basis.from_scale(Vector3(4.8, 0.3, 0.3)), Vector3(2.3, -1.9, 0)))
	_many(prop.commit(), props, surface("beam"))
	var beams: Array[Transform3D] = []
	for x: float in [-9.0, -3.0, 3.0, 9.0]:
		beams.append(Transform3D(Basis.from_scale(Vector3(0.7, 0.9, _run.ROOM * 2.0)), Vector3(x, _run.ROOF - 0.45, 0)))
	for z: float in [-7.5, 7.5]:
		beams.append(Transform3D(Basis.from_scale(Vector3(_run.ROOM * 2.0, 0.8, 0.8)), Vector3(0, _run.ROOF - 1.3, z)))
	_many(Build.box_mesh(Vector3.ONE), beams, surface("beam"))


func _turn() -> void:
	var clock := _course.clock
	var whirled: float = _cog.whirls(clock)
	for train: Dictionary in _trains:
		var angle: float = clock * train.speed + whirled * TAU * signf(train.speed) * 0.5
		var before: Dictionary = {}
		for cog: Dictionary in train.cogs:
			if before:
				angle = cog.lies + PI - ((angle - cog.lies) * before.radius + PITCH / 2.0) / cog.radius
			cog.node.basis = cog.still * Basis(Vector3.BACK, angle)
			before = cog
	for i in _weights.size():
		_weights[i].position.y = 26.0 + (1.0 if i else -1.0) * 3.6 * sin(clock * 0.11)
	if _hands:
		# The right time, from the wrong side.
		var now := Time.get_time_dict_from_system()
		var minutes: float = now.minute + now.second / 60.0
		for i in 2:
			var part: float = (fmod(now.hour, 12.0) + minutes / 60.0) / 12.0 if i == 0 else minutes / 60.0
			_hands[i].basis = _on_wall(1, 0, 0, 0).basis * Basis(Vector3.BACK, TAU * part)


func _glow(delta: float) -> void:
	var clock := _course.clock
	for i in _flames.instance_count:
		var since := clock - _woken[i]
		var flicker := 0.05 * sin(clock * 9.0 + i * 2.4) * sin(clock * 5.3 + i)
		var want := DIM + flicker
		if since >= 0.0 and since < AWAKE + 4.0:
			want += (1.15 + 0.9 * exp(-since * 2.2)) * (1.0 - smoothstep(AWAKE, AWAKE + 4.0, since))
		_shine[i] = move_toward(_shine[i], want, delta * 9.0)
		var shown := Color(_shine[i], 0, 0)
		_flames.set_instance_color(i, shown)
		_halos.set_instance_color(i, shown)
	var close := PackedVector3Array()
	for ball: Ball in get_tree().get_nodes_in_group("balls") if is_inside_tree() else []:
		if close.size() < 4:
			close.append(to_local(ball.global_position))
	while close.size() < 4:
		close.append(Vector3(0, -900, 0))
	for each: ShaderMaterial in _made.values():
		each.set_shader_parameter("base", global_position if is_inside_tree() else position)
		each.set_shader_parameter("lamps", _lamps)
		each.set_shader_parameter("shine", _shine)
		each.set_shader_parameter("balls", close)


func _process(delta: float) -> void:
	_turn()
	var clock := _course.clock
	var nearest: Ball = null
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var speed := ball.linear_velocity.length()
		if nearest == null or speed > nearest.linear_velocity.length():
			nearest = ball
		if speed < 1.0:
			continue
		var at := to_local(ball.global_position)
		for i in _flames.instance_count:
			if _lamps[i].distance_squared_to(at) < 42.0:
				if clock - _woken[i] > 1.5 and clock - _woken[i] < AWAKE:
					_woken[i] = clock - 1.5
				elif clock - _woken[i] >= AWAKE or _woken[i] > clock:
					_woken[i] = clock
	for i in _bell_at.size():
		var since := clock - _rung[i]
		if since >= 0.0 and since < 4.0:
			_swing(i, sin(since * 6.0) * exp(-since * 1.2) * smoothstep(4.0, 3.0, since))
	if nearest:
		_light.global_position = nearest.global_position + Vector3.UP * 2.6
	_glow(delta)


func _physics_process(_delta: float) -> void:
	var now := {}
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		now[ball] = at
		var was: Vector3 = _were.get(ball, at)
		# Any further than this in one step and it has been put somewhere else.
		if ball.linear_velocity.length() > NUDGE and was.distance_to(at) < 1.0:
			for i in _bell_at.size():
				if (_course.clock - _rung[i] > 1.0 or _rung[i] > _course.clock) and _touches(i, was, at):
					_rung[i] = _course.clock
					_knock[i] = (ball.linear_velocity * Vector3(1, 0, 1)).limit_length(12.0) * 0.045
					_ding(i, ball.linear_velocity.length())
	_were = now


## Whether a ball going from `was` to `at` hits this bell on the way.
func _touches(i: int, was: Vector3, at: Vector3) -> bool:
	var top := _bell_at[i].origin + Vector3.DOWN * _cord[i]
	if absf(at.y - top.y) > 2.0 or absf(at.x - top.x) > 2.0 or absf(at.z - top.z) > 2.0:
		return false
	for part: float in [0.25, 0.5, 0.75, 1.0]:
		var off := was.lerp(at, part) - top
		var down := clampf(-off.y, 0.0, BELL_TALL)
		var wide := BELL_WIDE * lerpf(0.55, 1.0, down / BELL_TALL)
		var over := absf(-off.y - down)
		if over < Ball.RADIUS and Vector2(off.x, off.z).length() < wide + sqrt(Ball.RADIUS * Ball.RADIUS - over * over):
			return true
	return false


## The bell and its cord, this much of the whole swing over.
func _swing(i: int, part: float) -> void:
	var lean := Basis.IDENTITY
	var far := _knock[i].length() * part
	if absf(far) > 0.001:
		lean = Basis(Vector3.DOWN.cross(_knock[i]).normalized(), far)
	var from := _bell_at[i].origin
	_cords.set_instance_transform(i, Transform3D(lean * Basis.from_scale(Vector3(1, _cord[i], 1)), from + lean * Vector3.DOWN * _cord[i] / 2.0))
	_bells.set_instance_transform(i, Transform3D(lean * _bell_at[i].basis, from + lean * Vector3.DOWN * _cord[i]))


## Down the scale, as bell ringers do it, over and over.
func _ding(i: int, speed: float) -> void:
	if _voices.is_empty():
		return
	var voice := _voices[_voice]
	_voice = (_voice + 1) % _voices.size()
	voice.position = _bell_at[i].origin + Vector3.DOWN * _cord[i]
	voice.pitch_scale = NOTES[i % NOTES.size()]
	voice.volume_db = -20.0 + 5.0 * clampf(speed / 14.0, 0.0, 1.0)
	voice.play()
