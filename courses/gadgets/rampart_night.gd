extends Node3D
## The finished look of the castle walls by night: real stone, planks and turf, a town with its lights on, and the
## cathedral lit up from below. It only changes what things are painted with, and swaps nothing you can hit: take the
## piece out of the hole to get the plain blocks back. The moon, the stars and the air are the look "night" in
## lincoln_feel.gd, which goes with it. `moon` has to be where that puts the sun.
## The guards' light is still worked out by rampart_walk.gd's own code, so what looks lit is what is seen.

const SCALE := 1.6
const MOONLIGHT := """
uniform vec3 moon = vec3(0.38, 0.44, 0.81);
// What a place gets from the night sky, and from the moon if nothing's in the way.
vec3 night_on(vec3 out_way) {
	return vec3(0.075, 0.105, 0.20) * (0.72 + 0.40 * out_way.y) + vec3(0.40, 0.50, 0.74) * max(dot(out_way, moon), 0.0);
}
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
"""
const PICTURES := """
uniform sampler2D block : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D block_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D slab_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pine : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pine_relief : filter_linear_mipmap_anisotropic, repeat_enable;
"""
## In place of the drawn joints in rampart_walk.gd.
const STONES := """	vec2 at = world.xz;
	vec3 n = abs(way);
	bool flat_ = n.y > 0.6;
	bool timber = COLOR.r < 0.62;
	bool paved = !timber && COLOR.r < 0.78;
	vec3 u_way = flat_ ? vec3(1.0, 0.0, 0.0) : n.x > n.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	vec3 v_way = flat_ ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 p = vec2(dot(world, u_way), dot(world, v_way));
	vec3 color;
	vec2 rise;
	float height;
	const float dot_ = 1.5 / 1024.0;
	if (timber) {
		// Planks along the wall, a bit under half a metre high.
		vec2 along = flat_ ? p.yx : p;
		float plank = floor(along.y / 0.42);
		vec2 on = vec2(along.x / 5.0 + plank * 0.37, along.y / 1.6 + plank * 0.413);
		float gap = min(fract(along.y / 0.42), 1.0 - fract(along.y / 0.42)) * 0.42;
		height = texture(pine_relief, on).r;
		color = vec3(0.40, 0.29, 0.19) * pow(texture(pine, on).rgb / 0.392 * 0.6, vec3(1.3)) * 1.7 * (0.82 + 0.3 * some(vec2(plank, 3.0)));
		color *= mix(0.35, 1.0, smoothstep(0.008, 0.035 + fwidth(along.y), gap));
		rise = vec2(0.0);
	} else if (paved) {
		vec2 on = p / vec2(9.2, 7.4) + vec2(0.21, 0.0);
		color = texture(slab, on).rgb;
		height = texture(slab_relief, on).r;
		rise = vec2(texture(slab_relief, on + vec2(dot_, 0.0)).r - texture(slab_relief, on - vec2(dot_, 0.0)).r, texture(slab_relief, on + vec2(0.0, dot_)).r - texture(slab_relief, on - vec2(0.0, dot_)).r) * 1.3;
		// Worn pale down the middle, dirt and moss along the edges.
		float edge = smoothstep(2.4, 4.8, abs(across)) * (0.5 + smoothly(world.xz * 0.6));
		color = mix(color * 1.08, color * vec3(0.62, 0.70, 0.52), clamp(edge * 0.8, 0.0, 0.85));
	} else {
		vec2 on = p / vec2(9.6, 8.8);
		color = texture(block, on).rgb;
		height = texture(block_relief, on).r;
		rise = vec2(texture(block_relief, on + vec2(dot_, 0.0)).r - texture(block_relief, on - vec2(dot_, 0.0)).r, texture(block_relief, on + vec2(0.0, dot_)).r - texture(block_relief, on - vec2(0.0, dot_)).r) * 1.8;
		float grime = smoothly(world.xz * 0.35 + world.y * 0.2);
		color *= flat_ ? mix(vec3(0.72, 0.80, 0.62), vec3(1.05), grime) : vec3(mix(0.55, 1.0, smoothstep(9.0, 30.0, world.y))) * mix(0.82, 1.05, grime);
	}
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(u_way * rise.x + v_way * rise.y, 0.0)).xyz);
	ALBEDO = color;
	// Dew on it, so the moon glints along the walk.
	ROUGHNESS = timber ? 0.7 : mix(0.78, 0.44, smoothstep(0.45, 0.72, height));
	SPECULAR = 0.45;
"""
## The town, straight from the pictures its models have. A pane is known by its colour.
const TOWN := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 tint = vec3(1.0);
varying vec3 world;
varying vec3 way;
varying vec3 color;
MOONLIGHT
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	color = COLOR.rgb;
}
void fragment() {
	vec3 out_ = normalize(way);
	vec3 own = pow(texture(picture, UV).rgb, vec3(0.4545)) * color * tint;
	bool pane = color.b > color.r * 1.45 && color.b < 0.3;
	float low = exp(-max(world.y - 8.0, 0.0) / 7.0);
	vec3 all = own * (night_on(out_) + vec3(0.42, 0.24, 0.10) * low * (0.35 + 0.65 * smoothly(world.xz * 0.05)));
	if (pane) {
		vec2 house = floor(world.xz / 3.4);
		float level = floor(world.y / 4.4);
		float who = some(house + level * 17.0);
		vec3 lamp = mix(vec3(1.0, 0.55, 0.20), vec3(1.0, 0.80, 0.50), some(house + 7.0));
		all = who > 0.62 ? lamp * (0.45 + 0.75 * some(house + 31.0)) : vec3(0.05, 0.07, 0.12) + 0.10 * night_on(out_);
	}
	ALBEDO = all;
}
"""
## Floodlights stand on the grass all round and point up, so what faces down is brightest and the tops fade into the night.
const FLOODLIT := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D block : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float kind = 0.0;
varying vec3 world;
varying vec3 way;
varying vec3 color;
MOONLIGHT
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	color = COLOR.rgb;
}
void fragment() {
	vec3 out_ = normalize(way);
	vec3 own = pow(texture(picture, UV).rgb, vec3(0.4545)) * color;
	float up = clamp((world.y - 12.0) / 130.0, 0.0, 1.0);
	vec3 flat_way = normalize(vec3(out_.x, 0.0, out_.z) + 0.0001);
	// One row in front of the west end and one along the side you see.
	float front = max(dot(out_, normalize(vec3(-0.80, -0.42, 0.10))), 0.0);
	float beside = max(dot(out_, normalize(vec3(0.10, -0.42, 0.85))), 0.0) + max(dot(out_, normalize(vec3(0.10, -0.42, -0.85))), 0.0);
	float spots = 0.72 + 0.42 * smoothly(vec2(world.x + world.z, 1.0) * 0.085) - 0.2 * smoothly(vec2(world.x + world.z, 9.0) * 0.3);
	float fall = mix(1.35, 0.42, pow(up, 0.75)) * mix(spots, 1.0, up);
	vec3 lit = vec3(1.0, 0.66, 0.32) * front * fall * 1.25 + vec3(1.0, 0.58, 0.26) * beside * fall * 0.75;
	vec3 all = own * (lit + night_on(out_) * 0.8 + vec3(0.10, 0.06, 0.03));
	if (kind > 1.5) {
		all = own * night_on(out_) * 0.9;
	} else if (kind > 0.5) {
		// Somebody has left the lights on inside.
		all = vec3(0.95, 0.52, 0.20) * (0.30 + 0.25 * smoothly(world.xy * 0.4 + world.z * 0.4)) + 0.2 * all;
	}
	ALBEDO = all;
}
"""
const LAWN := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D turf : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
MOONLIGHT
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 grass = texture(turf, world.xz / 5.0).rgb;
	float broad = smoothly(world.xz * 0.045) * 0.6 + smoothly(world.xz * 0.16) * 0.4;
	bool inside = world.x < -106.0 && world.x > -380.0 && world.z > -330.0 && world.z < -50.0;
	float stripe = inside ? 0.90 + 0.2 * smoothstep(0.4, 0.6, abs(fract((world.x * 0.6 + world.z) / 9.0) - 0.5) * 2.0) : 0.85;
	vec3 all = grass * (0.7 + 0.6 * broad) * stripe * night_on(vec3(0.0, 1.0, 0.0)) * 1.15;
	all += inside ? vec3(0.0) : vec3(0.05, 0.028, 0.012) * broad;
	// A bit of mist lies on it, thicker further off.
	float mist = smoothstep(20.0, 260.0, distance(world, CAMERA_POSITION_WORLD)) * (0.25 + 0.55 * smoothly(world.xz * 0.018 + 5.0));
	ALBEDO = mix(all, vec3(0.115, 0.155, 0.27), mist);
}
"""
## Beams and boxes made of wood, with the grain along their longest side.
const BEAM := """
shader_type spatial;
uniform sampler2D pine : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pine_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 size = vec3(1.0);
uniform vec3 paint = vec3(0.42, 0.29, 0.18);
varying vec3 at;
varying vec3 out_;
void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}
void fragment() {
	vec3 n = abs(out_);
	vec3 side = n.x > 0.5 ? vec3(0.0, 1.0, 1.0) : n.y > 0.5 ? vec3(1.0, 0.0, 1.0) : vec3(1.0, 1.0, 0.0);
	vec3 s = size * side;
	vec3 long = s.x >= s.y && s.x >= s.z ? vec3(1.0, 0.0, 0.0) : s.y >= s.z ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 other = side - long;
	vec2 q = vec2(dot(at, long), dot(at, other));
	float wide = dot(size, other);
	// Anything wide is made of planks.
	float plank = wide > 1.0 ? floor(q.y / 0.45) : 0.0;
	vec2 on = vec2(q.x / 5.0 + plank * 0.37 + n.y * 0.3, q.y / 1.6 + plank * 0.413 + n.x * 0.5);
	vec3 grain = texture(pine, on).rgb / 0.392 * 0.6;
	ALBEDO = paint * pow(grain, vec3(1.3)) * 1.75;
	if (wide > 1.0) {
		float gap = min(fract(q.y / 0.45), 1.0 - fract(q.y / 0.45)) * 0.45;
		ALBEDO *= mix(0.35, 1.0, smoothstep(0.008, 0.03 + fwidth(q.y), gap));
	}
	float edge = min(dot(size, long) * 0.5 - abs(q.x), wide * 0.5 - abs(q.y));
	ALBEDO *= 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.05, edge));
	ROUGHNESS = 0.62 + 0.2 * (1.0 - texture(pine_relief, on).r);
	SPECULAR = 0.4;
}
"""
## A powder barrel: painted staves, iron hoops and the pale band that says it goes bang.
const BARREL := """
shader_type spatial;
uniform sampler2D pine : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
void vertex() {
	at = VERTEX;
}
void fragment() {
	float up = at.y / 1.2 + 0.5;
	float round_ = atan(at.x, at.z) / TAU * 16.0;
	bool lid = length(at.xz) < 0.385 && (up > 0.93 || up < 0.07);
	float stave = floor(lid ? at.x / 0.13 : round_);
	float side = lid ? fract(at.x / 0.13) : fract(round_);
	vec2 on = lid ? vec2(at.z / 3.0, at.x / 1.6) : vec2(at.y / 3.0 + stave * 0.31, side * 0.1 + stave * 0.413);
	float grain = texture(pine, on).g / 0.392 * 0.6;
	float gap = min(side, 1.0 - side);
	float band = step(abs(up - 0.5), 0.10);
	vec3 paint = mix(vec3(0.66, 0.13, 0.10), vec3(0.88, 0.78, 0.56), lid ? 0.0 : band);
	// Paint that has worn off along the edges of the staves.
	float worn = smoothstep(0.86, 0.60, grain) * 0.6 + smoothstep(0.10, 0.03, gap) * 0.35;
	ALBEDO = mix(paint * (0.72 + 0.42 * grain), vec3(0.34, 0.23, 0.14) * grain * 1.4, clamp(worn, 0.0, 0.8));
	ALBEDO *= mix(0.45, 1.0, smoothstep(0.01, 0.05 + fwidth(round_) * 0.5, gap));
	float hoop = lid ? 0.0 : max(step(abs(up - 0.085), 0.035), max(step(abs(up - 0.915), 0.035), max(step(abs(up - 0.29), 0.028), step(abs(up - 0.71), 0.028))));
	ALBEDO = mix(ALBEDO, vec3(0.13, 0.13, 0.15) * (0.7 + 0.6 * grain), hoop);
	ROUGHNESS = mix(0.55, 0.38, hoop);
	METALLIC = hoop * 0.5;
	SPECULAR = 0.5;
}
"""

static var _pictures := {}
static var _shaders := {}
static var _barrel: ArrayMesh

var _course: Course
var _moon := Vector3(0.38, 0.44, 0.81)
var _fires := []


func setup(piece: Piece) -> void:
	_course = piece.course
	var turn: Array = piece.data.get("moon", [-26, 25])
	_moon = Basis.from_euler(Vector3(deg_to_rad(turn[0]), deg_to_rad(turn[1]), 0.0)).z
	_fires = piece.data.get("fires", [])


func _ready() -> void:
	# The rest of the course is still being built.
	_dress.call_deferred()


func _picture(called: String) -> Texture2D:
	if not _pictures.has(called):
		var path := _course.gadget_folder.path_join("../textures/lincoln-new-%s.webp" % called).simplify_path()
		var made := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if made:
			made.generate_mipmaps()
		_pictures[called] = ImageTexture.create_from_image(made) if made else null
	return _pictures[called]


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code.replace("\nMOONLIGHT\n", MOONLIGHT)
	return _shaders[code]


func _look(code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _shader(code)
	_fill(made)
	return made


func _fill(made: ShaderMaterial) -> void:
	for each: Array in [["block", "dungeon-wall"], ["slab", "dungeon-flag"], ["pine", "wood"]]:
		made.set_shader_parameter(each[0], _picture(each[1]))
		made.set_shader_parameter(each[0] + "_relief", _picture(each[1] + "-height"))
	made.set_shader_parameter("turf", _picture("grass"))
	made.set_shader_parameter("moon", _moon)


func _dress() -> void:
	if not is_inside_tree():
		return
	if _picture("dungeon-wall") == null or _picture("wood") == null:
		_course.problem.emit("The finished walls' pictures are missing, so they stay plain")
		return
	for part: Node in _parts("walk"):
		if part.get("paint") is ShaderMaterial and part.get("covers") != null:
			_pave(part)
	for part: Node in _parts("view"):
		_light_town(part)
	for part: Node in _parts("trebuchet"):
		for shape: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			_beam(shape)
	for part: Node in _parts("barrels"):
		for barrel: Node in part.get_children():
			if barrel is Crate:
				_stave(barrel)
	if _course.pieces.has("bastion"):
		for shape: MeshInstance3D in _course.pieces.bastion.find_children("*", "MeshInstance3D", true, false):
			var stone := _look(_walls(_course.gadget("rampart_walk.gd").PAINT).replace("bool timber = COLOR.r < 0.62;", "bool timber = false;").replace("!timber && COLOR.r < 0.78", "flat_"))
			shape.material_override = stone
	if _course.pieces.has("green"):
		for slab: CSGBox3D in _course.pieces.green.find_children("*", "CSGBox3D", true, false):
			var deck := _look(BEAM)
			deck.set_shader_parameter("size", slab.size)
			slab.material = deck
	for each: Array in _fires:
		_brazier(Vector3(each[0], each[1], each[2]))


func _parts(called: String) -> Array:
	var piece: Piece = _course.pieces.get(called)
	return piece.get_children() if piece else []


static func _walls(code: String) -> String:
	var from := code.find("	vec2 at = world.xz;")
	var to := code.find("	float seen = 0.0;")
	if from < 0 or to < 0:
		return code
	code = code.substr(0, from) + STONES + code.substr(to)
	return code.replace("varying vec3 world;", PICTURES + MOONLIGHT + "varying vec3 world;")


## The walk's own material stays, as the guards keep telling it where their lamps are.
func _pave(walk: Node) -> void:
	var paint: ShaderMaterial = walk.paint
	paint.shader = _shader(_walls(paint.shader.code))
	_fill(paint)


func _light_town(view: Node) -> void:
	for shape: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
		if shape.mesh is SphereMesh:
			shape.visible = false   # the moon is in the sky
			continue
		if shape.mesh is CylinderMesh:
			shape.material_override = _look(LAWN)
			continue
		var old := shape.material_override as ShaderMaterial
		if old == null or old.get_shader_parameter("bright") == null:
			continue
		var bright: float = old.get_shader_parameter("bright")
		shape.material_override = null
		for i in shape.mesh.get_surface_count():
			var plain := shape.mesh.surface_get_material(i) as StandardMaterial3D
			var made := _look(FLOODLIT if bright > 0.5 else TOWN)
			if plain and plain.albedo_texture:
				made.set_shader_parameter("picture", plain.albedo_texture)
			var called := plain.resource_name if plain else ""
			made.set_shader_parameter("kind", 1.0 if "glass" in called else 2.0 if "lead" in called else 0.0)
			shape.set_surface_override_material(i, made)


func _beam(shape: MeshInstance3D) -> void:
	var box := shape.mesh as BoxMesh
	var plain := shape.material_override as StandardMaterial3D
	if plain == null and shape.mesh:
		plain = shape.mesh.surface_get_material(0) as StandardMaterial3D
	if box == null or plain == null or plain.albedo_color.b > 0.25:
		return
	var made := _look(BEAM)
	made.set_shader_parameter("size", box.size)
	shape.material_override = made


func _stave(barrel: Node) -> void:
	var first := true
	for shape: Node in barrel.get_children():
		if not shape is MeshInstance3D:
			continue
		if first:
			shape.mesh = _barrel_mesh()
			shape.material_override = _shared(BARREL)
			first = false
		else:
			shape.visible = false


var _one := {}


func _shared(code: String) -> ShaderMaterial:
	if not _one.has(code):
		_one[code] = _look(code)
	return _one[code]


## Fatter in the middle, and never wider than what a ball hits.
static func _barrel_mesh() -> ArrayMesh:
	if _barrel:
		return _barrel
	var line := [Vector2(0.0, 0.56), Vector2(0.385, 0.56), Vector2(0.39, 0.6), Vector2(0.425, 0.6), Vector2(0.46, 0.40), Vector2(0.49, 0.18), Vector2(0.50, 0.0),
		Vector2(0.49, -0.18), Vector2(0.46, -0.40), Vector2(0.425, -0.6), Vector2(0.0, -0.6)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in line.size() - 1:
		tool.set_smooth_group(1 if i in range(3, 9) else i + 10)
		for k in 24:
			var a := TAU * k / 24.0
			var b := TAU * (k + 1) / 24.0
			var p := func(at: Vector2, turn: float) -> Vector3: return Vector3(at.x * sin(turn), at.y, at.x * cos(turn))
			for corner: Vector3 in [p.call(line[i], a), p.call(line[i], b), p.call(line[i + 1], b), p.call(line[i], a), p.call(line[i + 1], b), p.call(line[i + 1], a)]:
				tool.add_vertex(corner)
	tool.generate_normals()
	_barrel = tool.commit()
	return _barrel


## An iron basket on three legs, with a fire in it.
func _brazier(at: Vector3) -> void:
	var iron := Build.material(Color("22201f"))
	Build.mesh(self, Build.cylinder_mesh(0.32, 0.6, 0.5), at + Vector3.UP * 1.3, iron)
	for i in 3:
		var leg := Build.mesh(self, Build.cylinder_mesh(0.06, 1.3), at + Vector3(sin(i * TAU / 3), 0, cos(i * TAU / 3)) * 0.35 + Vector3.UP * 0.65, iron)
		leg.rotation = Vector3(cos(i * TAU / 3), 0, -sin(i * TAU / 3)) * -0.2
	for each: Vector3 in [Vector3(0, 1.55, 0), Vector3(0.18, 1.5, 0.1), Vector3(-0.17, 1.5, -0.08), Vector3(0.05, 1.5, -0.18)]:
		_course.gadget("tower_look.gd").flame(self, at + each, 1.6 if each.x == 0.0 else 1.1)
	var warm := OmniLight3D.new()
	warm.position = at + Vector3.UP * 2.2
	warm.light_color = Color("ff9a4a")
	warm.light_energy = 3.2
	warm.omni_range = 11.0
	warm.omni_attenuation = 1.2
	add_child(warm)
