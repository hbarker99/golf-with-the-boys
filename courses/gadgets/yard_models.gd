extends RefCounted
## Not a gadget: the castle yard's gadgets get their models and surfaces from here. Models
## are in life-size metres, facing +z, with their colours in the corners, and alpha 0 where
## they are polished steel. hole-ideas/lincoln-castle/models/ in the project folder makes them.

const SCALE := 1.6
const NOISE := """
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
"""
const CLOTH := """
shader_type spatial;
void fragment() {
	float steel = 1.0 - COLOR.a;
	ALBEDO = mix(COLOR.rgb, vec3(0.70, 0.71, 0.74) * (0.35 + 1.3 * COLOR.r), steel);
	METALLIC = 0.9 * steel;
	ROUGHNESS = mix(0.85, 0.3, steel);
	SPECULAR = 0.35;
}
"""
## Upright planks, with a gap between them every `wide` metres. `along` is how long the box is.
const PLANKS := """
shader_type spatial;
uniform vec3 size = vec3(1.0);
uniform float wide = 0.34;
uniform vec3 paint : source_color = vec3(0.62, 0.43, 0.22);
varying vec3 here;
varying vec3 facing;
NOISE
void vertex() {
	here = VERTEX * size;
	facing = abs(NORMAL);
	here.xz += (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz * 0.37 * step(2.0, size.z);
}
void fragment() {
	float along = (facing.x > 0.5 ? here.z : here.x) / wide;
	float board = floor(along);
	float edge = min(fract(along), 1.0 - fract(along)) * wide;
	float grain = smoothly(vec2(along * 9.0, here.y * 1.7 + board * 7.0)) * 0.6 + smoothly(vec2(along * 31.0, here.y * 4.0 + board * 3.0)) * 0.4;
	vec3 wood = paint * (0.72 + 0.35 * some(vec2(board, 3.0))) * (0.72 + 0.5 * grain);
	float blur = fwidth(along) * wide;
	wood *= mix(0.3, 1.0, smoothstep(0.008, 0.02 + blur, edge));
	ALBEDO = wood;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
"""
## Rows of stones or bricks on upright walls, each a little different, and plain on top.
const MASONRY := """
shader_type spatial;
uniform vec3 paint : source_color = vec3(0.66, 0.56, 0.36);
uniform vec2 block = vec2(0.95, 0.48);
varying vec3 here;
varying vec3 facing;
NOISE
void vertex() {
	here = VERTEX;
	facing = NORMAL;
}
void fragment() {
	vec3 normal = normalize(facing);
	float along = dot(here.xz, vec2(-normal.z, normal.x));
	float row = floor(here.y / block.y);
	vec2 at = vec2(along / block.x + 0.5 * mod(row, 2.0) + 0.23 * some(vec2(row, 3.0)), here.y / block.y);
	vec2 blur = fwidth(at);
	float clear = 1.0 - smoothstep(0.25, 0.7, max(blur.x, blur.y));
	vec2 gap = min(fract(at), 1.0 - fract(at)) * block;
	float joint = 1.0 - smoothstep(0.012, 0.035, min(gap.x, gap.y));
	float own = some(floor(at) + 0.5);
	float worn = smoothly(vec2(along * 0.3, here.y * 0.5)) * 0.6 + smoothly(vec2(along * 1.3, here.y * 0.6)) * 0.4;
	vec3 stone = paint * mix(1.0, 0.86 + 0.28 * own, clear) * (0.86 + 0.28 * worn);
	stone = mix(stone, paint * 0.62, joint * clear * 0.6);
	ALBEDO = abs(normal.y) > 0.5 ? paint * 0.6 : stone;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
"""
## Willow hurdles: rods woven in and out of upright stakes.
const WATTLE := """
shader_type spatial;
uniform vec3 size = vec3(0.3, 1.5, 3.0);
varying vec3 here;
varying vec3 facing;
varying float own;
NOISE
void vertex() {
	here = VERTEX * size;
	facing = abs(NORMAL);
	own = float(INSTANCE_ID);
}
void fragment() {
	float along = facing.x > 0.5 ? here.z : here.x;
	const float ROD = 0.075;
	const float STAKE = 0.42;
	float row = here.y / ROD + 0.35 * sin(along * 1.1 + own);
	float line = floor(row);
	float weave = cos(along / STAKE * 3.14159 + line * 3.14159);
	float round_ = 1.0 - pow(abs(fract(row) - 0.5) * 2.0, 2.0);
	float clear = 1.0 - smoothstep(0.3, 1.0, fwidth(row));
	vec3 rod = mix(vec3(0.30, 0.20, 0.105), vec3(0.54, 0.39, 0.215), some(vec2(line, own + 3.0 + floor(along / 1.3 + some(vec2(line, own))))));
	float lit = (0.30 + 0.70 * round_) * (0.68 + 0.32 * weave);
	rod *= mix(0.62, lit, clear) * (0.8 + 0.4 * smoothly(vec2(along * 14.0, line)));
	float stake = abs(fract(along / STAKE + 0.5) - 0.5) * STAKE;
	float shown = (1.0 - smoothstep(0.024, 0.034, stake)) * step(weave * sign(sin(line * 3.14159 + 1.57)), 0.0) * clear;
	rod = mix(rod, vec3(0.15, 0.095, 0.05), shown * 0.8);
	ALBEDO = facing.y > 0.5 ? vec3(0.30, 0.20, 0.10) * (0.6 + 0.6 * smoothly(here.xz * 12.0)) : rod;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
"""
const STRAW := """
shader_type spatial;
varying vec3 here;
varying vec3 facing;
NOISE
void vertex() {
	here = VERTEX;
	facing = abs(NORMAL);
}
void fragment() {
	vec2 p = facing.x > 0.5 ? here.zy : facing.y > 0.5 ? here.xz : here.xy;
	float stalks = smoothly(vec2(p.x * 7.0 + p.y * 2.0, p.y * 46.0)) * 0.5 + smoothly(vec2(p.x * 19.0 - p.y * 9.0, p.y * 70.0 + p.x * 11.0)) * 0.5;
	vec3 straw = mix(vec3(0.24, 0.15, 0.045), vec3(0.66, 0.48, 0.19), stalks);
	straw *= 0.8 + 0.35 * smoothly(p * 2.3);
	float twine = facing.z > 0.5 || facing.y > 0.5 ? abs(abs(here.x) - 0.55) : 1.0;
	ALBEDO = mix(vec3(0.10, 0.22, 0.32), straw, smoothstep(0.015, 0.03, twine));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""
const CANVAS := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
varying vec3 here;
varying vec3 facing;
NOISE
void vertex() {
	here = VERTEX;
	facing = NORMAL;
}
void fragment() {
	vec3 cloth = vec3(0.68, 0.645, 0.56) * (0.88 + 0.2 * smoothly(here.zy * vec2(0.8, 1.6)));
	float seam = abs(fract(here.z / 1.65) - 0.5) * 1.65;
	cloth *= mix(0.78, 1.0, smoothstep(0.012, 0.04, seam));
	// Damp at the bottom, where the grass is.
	cloth = mix(cloth, vec3(0.33, 0.33, 0.22), (1.0 - smoothstep(0.0, 0.5, here.y)) * 0.5);
	vec3 crease = vec3(smoothly(here.zy * 1.1 + 3.0) - 0.5, smoothly(here.zy * 0.9 + 9.0) - 0.5, smoothly(here.xy * 1.3) - 0.5) * 0.35;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(crease, 0.0)).xyz);
	ALBEDO = cloth;
	BACKLIGHT = cloth * 0.25;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""

## Kept between holes, since reading a model takes a moment.
static var _read := {}
static var _looks := {}


## The meshes in a model file by name. Empty if the file is missing.
static func meshes(course: Course, file: String) -> Dictionary:
	var path := course.gadget_folder.path_join("../models/" + file).simplify_path()
	if _read.has(path):
		return _read[path]
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return {}
	var made := document.generate_scene(state)
	var found := {}
	for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		found[str(each.name)] = each.mesh
	made.free()
	_read[path] = found
	return found


static func look(code: String) -> ShaderMaterial:
	if not _looks.has(code):
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = code.replace("\nNOISE\n", NOISE)
		_looks[code] = made
	return _looks[code]


static func planks(size: Vector3, paint := Color("a87844"), wide := 0.34) -> ShaderMaterial:
	var made := look(PLANKS).duplicate() as ShaderMaterial
	made.set_shader_parameter("size", Vector3.ONE)
	made.set_shader_parameter("paint", paint)
	made.set_shader_parameter("wide", wide)
	return made


static func masonry(paint: Color, brick := false) -> ShaderMaterial:
	var made := look(MASONRY).duplicate() as ShaderMaterial
	made.set_shader_parameter("paint", paint.darkened(0.0 if brick else 0.1))
	made.set_shader_parameter("block", Vector2(0.36, 0.12) if brick else Vector2(0.95, 0.48))
	return made


## One part of a model, at a place measured in life-size metres on something already scaled.
static func add(on: Node3D, from: Dictionary, part: String, at := Vector3.ZERO) -> Node3D:
	var shown := MeshInstance3D.new()
	shown.mesh = from.get(part)
	shown.material_override = look(CLOTH)
	shown.position = at
	on.add_child(shown)
	return shown
