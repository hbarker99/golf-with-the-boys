extends Node3D
## The finished look of the marble run down the cathedral tower, over clock_look.gd: real stone and oak, brass that
## shows the room it's in, and lanterns whose light stops at what's in its way. Take the piece out to get the
## painted look back. It only changes what things are painted with; the lanterns and what they do stay clock_look.gd's.
##
## How the light falls is worked out ahead, in a box of little cells: see `lincoln-tower-light.webp`, whose slices lie
## side by side. Red is how much of the lanterns' light gets there, green what comes back off the walls and boards, blue
## the moon and the sky. If the run, the lanterns or the windows move it has to be made again.

const CELLS := Vector3i(63, 160, 63)
const ACROSS := 16

## What clock_look.gd's HEAD leaves out: which way the light comes from, and a picture of its shade.
const MORE := """
varying vec3 from;
uniform sampler3D shade : filter_linear, repeat_disable;
uniform sampler2D stones : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pine : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pine_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mirror : filter_linear_mipmap, repeat_enable;
const vec3 LOW = vec3(-14.175, -0.825, -14.175);
const vec3 BOX = vec3(28.35, 72.0, 28.35);
vec3 softly(vec3 light) {
	return 1.45 * (1.0 - exp(-light / 1.45));
}
// All the light on a place that faces `out_`.
vec3 light_on(vec3 out_, float tilt) {
	vec3 got = texture(shade, (here + facing * 0.42 - LOW) / BOX).rgb;
	vec3 all = lit * mix(0.20, 1.25, got.r) * tilt;
	all += vec3(1.0, 0.60, 0.30) * got.g * got.g * 2.5 * (0.85 + 0.15 * out_.y);
	all += vec3(0.42, 0.60, 1.05) * got.b * got.b * 1.6 * 1.5 * (0.7 + 0.3 * out_.y);
	for (int i = 0; i < 4; i++) {
		vec3 off = here - balls[i];
		all *= 1.0 - 0.72 * (1.0 - smoothstep(0.05, 0.34, length(off.xz))) * (1.0 - smoothstep(0.2, 1.6, -off.y)) * step(off.y, 0.1);
	}
	return all;
}
// The room as seen from the middle of the tower.
vec3 room(vec3 way, float blur) {
	vec3 r = normalize(way);
	return pow(textureLod(mirror, vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI), blur).rgb, vec3(1.25));
}
"""
const STONE := """
void fragment() {
	vec3 side = abs(facing);
	vec3 u = side.y > 0.75 ? vec3(1.0, 0.0, 0.0) : side.x > side.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 v = side.y > 0.75 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 p = vec2(dot(here, u), dot(here, v));
	vec2 on = p / vec2(9.6, 8.8) + vec2(0.13, 0.07);
	const float dot_ = 1.5 / 1024.0;
	vec3 stone = texture(stones, on).rgb;
	vec2 rise = vec2(texture(stones_relief, on + vec2(dot_, 0.0)).r - texture(stones_relief, on - vec2(dot_, 0.0)).r, texture(stones_relief, on + vec2(0.0, dot_)).r - texture(stones_relief, on - vec2(0.0, dot_)).r);
	// Damp, and smoke from all the lanterns there have been.
	stone *= mix(vec3(0.70, 0.72, 0.70), vec3(1.06, 1.02, 0.96), smoothly(vec2(p.x * 0.35, p.y * 0.12)));
	stone *= 0.86 + 0.22 * smoothly(p * 0.9);
	vec3 bent = normalize(facing - (u * rise.x + v * rise.y) * 2.2);
	vec3 to = normalize(from + facing * 0.02);
	float tilt = clamp(1.0 + 1.25 * (dot(bent, to) - dot(facing, to)), 0.25, 2.0);
	ALBEDO = stone * 0.30;
	EMISSION = stone * softly(light_on(bent, tilt)) * 1.12;
	ROUGHNESS = 1.0;
}
"""
const WOOD := """
uniform float laid = 0.0;
void fragment() {
	vec3 side = abs(facing);
	bool known = laid > 0.5 && UV.y > -900.0;
	vec2 at = known ? UV : (side.y > 0.7 ? here.zx : (side.x > side.z ? here.yz : here.yx));
	float board = at.x / 0.46;
	float row = floor(board);
	float end = at.y / 3.1 + 0.37 * row;
	float edge = min(fract(board), 1.0 - fract(board)) * 0.46;
	float butt = min(fract(end), 1.0 - fract(end)) * 3.1;
	float plank = some(vec2(row, floor(end)));
	vec2 on = vec2(at.y / 5.0 + plank * 0.73, at.x / 1.6 + plank * 0.413 + row * 0.27);
	vec3 grain = texture(pine, on).rgb / 0.657;
	float up = texture(pine_relief, on).r;
	vec3 wood = paint * pow(grain, vec3(1.9)) * (0.72 + 0.42 * plank);
	float blur = fwidth(board) * 0.46;
	float seam = smoothstep(0.004, 0.016 + blur, edge) * smoothstep(0.006, 0.02 + blur, butt);
	// The edges of the boards are worn round.
	float round_ = 1.0 - 0.30 * (1.0 - smoothstep(0.0, 0.05 + blur, min(edge, butt)));
	wood *= mix(0.36, 1.0, seam) * round_;
	float nail = length(vec2(abs(edge - 0.10), butt - 0.12));
	wood = mix(vec3(0.16, 0.14, 0.13), wood, smoothstep(0.016, 0.026 + blur, nail));
	float worn = known ? 1.0 - smoothstep(0.2, 1.5, abs(UV.x)) : 0.0;
	wood *= 1.0 + 0.30 * worn;
	vec3 light = light_on(facing, 1.0);
	// Years of golf balls have polished it.
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 out_ = normalize(facing * (dot(facing, look) < 0.0 ? -1.0 : 1.0) + (vec3(up) - 0.54) * 0.05);
	float edge_on = pow(1.0 - clamp(dot(look, out_), 0.0, 1.0), 4.0);
	vec3 back = room(reflect(-look, out_), 2.6 + 2.5 * (1.0 - up)) * (0.05 + 0.60 * edge_on) * (0.25 + 0.75 * worn) * seam * (known ? 1.0 : 0.35);
	ALBEDO = wood * 0.30;
	EMISSION = wood * softly(light) * 1.12 + back * (0.25 + 0.9 * min(light.r, 1.2));
	ROUGHNESS = 1.0;
}
"""
const METAL := """
uniform float gain = 1.0;
void fragment() {
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 out_ = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float marks = smoothly(here.xy * 2.1 + here.z) * 0.6 + smoothly(here.yz * 9.0 + here.x * 4.0) * 0.4;
	float fine = smoothly(here.xz * vec2(41.0, 23.0) + here.y * 31.0);
	// Rubbed bright on the open faces, dull and brown where nobody gets to.
	float dull = smoothstep(0.42, 0.95, marks) * 0.6;
	float edge_on = pow(1.0 - clamp(abs(dot(look, out_)), 0.0, 1.0), 4.0);
	vec3 light = light_on(out_, 1.0);
	// Brass under lantern light should still look like gold.
	light = mix(light, vec3(1.0, 0.95, 0.84) * dot(light, vec3(0.35, 0.45, 0.2)), 0.55);
	vec3 seen = room(reflect(-look, out_), 2.2 + 2.2 * dull + 0.8 * fine);
	seen = mix(seen, vec3(dot(seen, vec3(0.35, 0.45, 0.2))), 0.35);
	vec3 metal = mix(paint, vec3(dot(paint, vec3(0.33))) * vec3(1.0, 0.80, 0.52), dull * 0.45);
	float got = min(dot(light, vec3(0.45, 0.35, 0.2)), 1.3);
	ALBEDO = metal * 0.22;
	EMISSION = metal * softly(light) * mix(0.80, 0.70, dull) * (0.9 + 0.2 * fine);
	EMISSION += mix(metal, vec3(1.0), edge_on * 0.6) * seen * mix(1.35, 0.7, dull) * (0.25 + 1.0 * got);
	EMISSION *= gain;
	ROUGHNESS = 1.0;
}
"""
## What clock_look.gd puts in at the end of a cog's top, and what comes there instead.
const COG_END := "	vec3 light = lit;"
const COG := """
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 round_ = normalize(vec3(-sin(turn), 0.0, cos(turn)));
	// Turned on a lathe, so what it shows is smeared across the rings.
	float ring = smoothly(vec2(far * 90.0, 1.0)) - 0.5;
	vec3 out_ = normalize(facing + vec3(cos(turn), 0.0, sin(turn)) * ring * 0.10 * smoothstep(0.05, 0.01, fwidth(far)));
	vec3 light = light_on(facing, 1.0);
	vec3 grain = texture(pine, UV * vec2(0.2, 0.62)).rgb / 0.657;
	brass = mix(brass, vec3(0.30, 0.17, 0.09) * pow(grain, vec3(1.9)), inlay * 0.9 * (1.0 - dark));
	vec3 bounce = reflect(-look, out_);
	vec3 seen = (room(bounce, 2.4) + room(bounce + round_ * 0.25, 3.0) + room(bounce - round_ * 0.25, 3.0)) / 3.0;
	float edge_on = pow(1.0 - clamp(dot(look, facing), 0.0, 1.0), 4.0);
	float bright = mix(0.95, 0.10 + 0.5 * edge_on, inlay) * (1.0 - 0.8 * dark);
	ALBEDO = brass * 0.25;
	EMISSION = brass * softly(light) * mix(0.62 + 0.55 * fan, 1.0, inlay);
	EMISSION += mix(brass, vec3(1.0), 0.5 * edge_on) * seen * bright * (0.2 + min(light.r, 1.3));
	ROUGHNESS = 1.0;
}
"""
const TURF := """
uniform sampler2D turf : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec3 grass = texture(turf, here.xz / 2.6).rgb * (0.85 + 0.3 * smoothly(here.xz * 0.8));
	float stripe = step(0.5, fract(here.x / 2.0));
	ALBEDO = grass * 0.3;
	EMISSION = grass * mix(0.92, 1.10, stripe) * softly(light_on(facing, 1.0) * 1.5) * 1.55;
	ROUGHNESS = 1.0;
}
"""

static var _pictures := {}
static var _shaders := {}
static var _box: Texture3D

var _course: Course
var _look: Node3D
## clock_look.gd's surface, and the one that goes in its place.
var _twins := {}


func setup(piece: Piece) -> void:
	_course = piece.course


func _ready() -> void:
	# The rest of the tower is still being built.
	_dress.call_deferred()


func _picture(called: String) -> Texture2D:
	if not _pictures.has(called):
		var made := _image(called)
		if made:
			made.generate_mipmaps()
		_pictures[called] = ImageTexture.create_from_image(made) if made else null
	return _pictures[called]


func _image(called: String) -> Image:
	var path := _course.gadget_folder.path_join("../textures/lincoln-%s.webp" % called).simplify_path()
	return Image.load_from_file(path) if FileAccess.file_exists(path) else null


## The slices put on top of each other.
func _shade() -> Texture3D:
	if _box == null:
		var sheet := _image("tower-light")
		if sheet == null:
			return null
		sheet.convert(Image.FORMAT_RGB8)
		var slices: Array[Image] = []
		# A picture is a slice across the tower, so the box is stood on end: see `xzy` in _new.
		for i in CELLS.y:
			slices.append(sheet.get_region(Rect2i(i % ACROSS * CELLS.x, i / ACROSS * CELLS.z, CELLS.x, CELLS.z)))
		var made := ImageTexture3D.new()
		if made.create(Image.FORMAT_RGB8, CELLS.x, CELLS.z, CELLS.y, false, slices) != OK:
			return null
		_box = made
	return _box


func _dress() -> void:
	if not is_inside_tree() or not _course.pieces.has("look"):
		return
	for part: Node in _course.pieces.look.get_children():
		if part.get("_made") is Dictionary and part.get("_lamps") != null:
			_look = part
	if _look == null:
		return
	if _shade() == null or _picture("new-dungeon-wall") == null or _picture("new-wood") == null or _picture("tower-mirror") == null:
		_course.problem.emit("The finished tower's pictures are missing, so it keeps the painted look")
		return
	for shape: GeometryInstance3D in _course.find_children("*", "GeometryInstance3D", true, false):
		var old := shape.material_override as ShaderMaterial
		if old and _look._made.values().has(old):
			shape.material_override = _twin(old)
	if _course.pieces.has("green"):
		var turf := _new(_look.HEAD.replace("MODES", "cull_back"), TURF)
		turf.set_shader_parameter("turf", _picture("new-grass"))
		_twins["green"] = turf
		for slab: CSGBox3D in _course.pieces.green.find_children("*", "CSGBox3D", true, false):
			slab.material = turf
	_feed()


func _twin(old: ShaderMaterial) -> ShaderMaterial:
	if not _twins.has(old):
		var code := old.shader.code
		var cut := code.find("void vertex() {")
		var body := code.substr(code.find("void fragment()"))
		var head := code.substr(0, cut) + code.substr(cut, code.find("void fragment()") - cut)
		var made: ShaderMaterial
		if "uniform float radius" in code:
			var top := code.substr(code.find("uniform float radius"))
			made = _new(code.substr(0, code.find("uniform float radius")), top.substr(0, top.find(COG_END)) + COG)
		elif "uniform float laid" in code:
			made = _new(code.substr(0, code.find("uniform float laid")), WOOD)
		else:
			made = _new(head, STONE if "vec3 stone" in body else METAL)
		for each: String in ["paint", "laid", "radius"]:
			if old.get_shader_parameter(each) != null:
				made.set_shader_parameter(each, old.get_shader_parameter(each))
		if old == _look._made.get("iron"):
			made.set_shader_parameter("gain", 0.42)   # black iron, not bright
		_twins[old] = made
	return _twins[old]


func _new(head: String, body: String) -> ShaderMaterial:
	# The corners also work out where most of the light comes from.
	head = head.replace("varying vec3 lit;", "varying vec3 lit;\n" + MORE.get_slice("uniform", 0))
	head = head.replace("	lit = vec3(0.0);", "	lit = vec3(0.0);\n	from = vec3(0.0);")
	head = head.replace("		float near = max(0.0, 1.0 - far / 230.0);", "		float near = max(0.0, 1.0 - far / 230.0);\n		from += to * inversesqrt(far + 0.01) * shine[i] * near * near / (0.6 + far * 0.036);")
	# These two stood for the light that's now worked out properly.
	head = head.replace("	lit += vec3(0.155, 0.108, 0.072);", "").replace("	lit += vec3(0.10, 0.15, 0.30) * (0.45 + 0.55 * facing.y) * (0.5 + 0.8 * smoothstep(20.0, 62.0, here.y));", "")
	head = head.replace("	lit = 1.35 * (1.0 - exp(-lit / 1.35));", "")
	var rest := MORE.substr(MORE.find("uniform")).replace("(here + facing * 0.42 - LOW) / BOX", "((here + facing * 0.42 - LOW) / BOX).xzy")
	var code := head + rest + body
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	made.set_shader_parameter("shade", _shade())
	made.set_shader_parameter("mirror", _picture("tower-mirror"))
	for each: Array in [["stones", "new-dungeon-wall"], ["pine", "new-wood"]]:
		made.set_shader_parameter(each[0], _picture(each[1]))
		made.set_shader_parameter(each[0] + "_relief", _picture(each[1] + "-height"))
	return made


## The lanterns and the balls, as clock_look.gd has them now.
func _feed() -> void:
	var close := PackedVector3Array()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if close.size() < 4:
			close.append(_look.to_local(ball.global_position))
	while close.size() < 4:
		close.append(Vector3(0, -900, 0))
	for each: ShaderMaterial in _twins.values():
		each.set_shader_parameter("base", _look.global_position)
		each.set_shader_parameter("lamps", _look._lamps)
		each.set_shader_parameter("shine", _look._shine)
		each.set_shader_parameter("balls", close)


func _process(_delta: float) -> void:
	if not _twins.is_empty() and is_instance_valid(_look):
		_feed()
