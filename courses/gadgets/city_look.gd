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

enum {PLAIN, NEON, METAL, GLOSS, WALL, ADVERT, PAINT, TURF}

const KINDS := {"plain": PLAIN, "neon": NEON, "metal": METAL, "gloss": GLOSS, "ad": ADVERT}
const MOST_BALLS := 8
const DROPS := 1100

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
	float much = (1.0 - exp(-max(0.0, far - 18.0) / 120.0)) * 0.85;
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
	}
	ALBEDO = far_off(seen, world, CAMERA_POSITION_WORLD);
}
"""

## Wet ground. It has flat pictures of both sides of the street to look at, so that every
## sign and window is in the right puddle.
const WET := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D sides : source_color, filter_linear_mipmap;
uniform sampler2D dots : repeat_enable, filter_linear;
uniform vec4 balls[8];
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
		float near = 1.0 - smoothstep(12.0, 40.0, away);
		float road = COLOR.a;
		float big = noise(world.xz * 0.23) * 0.6 + noise(world.xz * 0.61 + 7.0) * 0.4;
		float pool = smoothstep(0.42, 0.62, big);
		float joint = 0.0;
		if (road < 0.5) {
			// Slabs, every other row half a slab along.
			vec2 p = world.xz / 1.5;
			p.x += 0.5 * mod(floor(p.y), 2.0);
			vec2 edge = abs(fract(p) - 0.5);
			vec2 soft = fwidth(world.xz / 1.5) + 0.012;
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
		float ring = sin((length(to) - beat * 0.45) * 42.0) * (1.0 - smoothstep(0.0, 0.09, abs(length(to) - beat * 0.45))) * (1.0 - beat) * near;
		vec2 rough = (vec2(noise(world.xz * 7.0), noise(world.xz * 7.0 + 31.0)) - 0.5) * mix(0.05, 0.008, pool);
		vec3 up = normalize(n + vec3(rough.x, 0.0, rough.y) + vec3(to.x, 0.0, to.y) * ring * 0.25);
		float skim = pow(1.0 - max(0.0, dot(up, eye)), 3.0);
		float shine = mix(0.13, 0.42, pool) + mix(0.35, 0.5, pool) * skim;
		vec3 back = street(world, reflect(-eye, up), mix(0.55, 0.05, pool));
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
	at += across * VERTEX.x * 0.011 + normalize(vec3(0.1, 1.0, 0.0)) * VERTEX.y * (0.55 + 0.5 * INSTANCE_CUSTOM.w);
	much = smoothstep(3.0, 6.0, length(to)) * (1.0 - smoothstep(9.0, 13.0, length(to)));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.45, 0.6, 1.0) * 0.30 * much;
}
"""

static var _shaders := {}

var _course: Course
var _settings := {}
var _air: Environment
var _before := {}
var _glow_before: Array[float] = []
var _pictures := {}
var _looks := {}
var _models := {}
var _wet: Array[ShaderMaterial] = []
var _name := "street"
var _hover: Array[Dictionary] = []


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
	for file: String in ["neon-ads.jpg", _name + "-sides.jpg", "neon-wall0.png", "neon-wall1.png", "neon-wall2.png", "neon-wall3.png"]:
		if not _load_picture(file):
			_course.problem.emit("The texture %s is missing, so the city stays plain" % file)
			return
	if _model(_name).is_empty() or _model(_name + "-parts").is_empty():
		return
	var dots := Image.create(128, 128, false, Image.FORMAT_L8)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i in 128 * 128:
		dots.set_pixel(i % 128, i / 128, Color.from_hsv(0, 0, dice.randf()))
	_pictures.dots = ImageTexture.create_from_image(dots)
	_dim_the_lights()
	var keep: Array = _settings.get("keep", [])
	for id: String in _course.pieces:
		_dress_piece(id, _course.pieces[id], id in keep)
	for part: String in _model(_name):
		_add_part(self, _name, part)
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
	var path := _course.gadget_folder.path_join("../textures/" + file).simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		return false
	picture.generate_mipmaps()
	_pictures[file] = ImageTexture.create_from_image(picture)
	return true


func _made_of(code: String, settings: Dictionary) -> ShaderMaterial:
	var key := [code.length(), settings]
	if _looks.has(key):
		return _looks[key]
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code.replace("COMMON\n", COMMON)
		_shaders[code] = shader
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	for each: String in settings:
		made.set_shader_parameter(each, settings[each])
	_looks[key] = made
	return made


func _look(kind: int, color := Color.WHITE, power := 1.0) -> ShaderMaterial:
	return _made_of(SOLID, {"kind": kind, "base": color, "power": power})


## The paint for a material in one of the models.
func _named(kind: String) -> ShaderMaterial:
	if kind == "wet":
		var look := _made_of(WET, {"sides": _pictures[_name + "-sides.jpg"], "dots": _pictures.dots})
		if not look in _wet:
			_wet.append(look)
		return look
	if kind == "holo":
		return _made_of(LIGHT, {"art": _pictures["neon-ads.jpg"], "power": 1.0})
	if kind.begins_with("wall"):
		return _made_of(SOLID, {"kind": WALL, "art": _pictures["neon-%s.png" % kind]})
	if kind == "ad":
		return _made_of(SOLID, {"kind": ADVERT, "art": _pictures["neon-ads.jpg"], "power": 0.95})
	return _look(KINDS.get(kind, PLAIN))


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
		_:
			if keep:
				_repaint(piece)
			else:
				_hide_all(piece)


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
	# Taxis that have given up on roads: up one side and down the other.
	for i in 6:
		var node := _add_part(self, _name + "-parts", "flyer%d" % (1 + i % 2))
		var side := -1.0 if i % 2 == 0 else 1.0
		var high := 12.0 + (i * 5 % 7) * 1.7
		var pace := 9.0 + i % 3 * 2.0
		_hover.append({"node": node})
		if side < 0.0:
			# Up the course is towards -z.
			_hover[-1].move = func(it: Node3D, t: float) -> void:
				var z := 115.0 - fposmod(t * pace + i * 47.0, 230.0)
				it.position = Vector3(-(4.5 + i % 3) + sin(t * 0.4 + i) * 0.8, high + sin(t * 0.9 + i * 2.0) * 0.4, z)
				it.rotation = Vector3(0, 0, sin(t * 0.4 + i) * 0.06)
		else:
			_hover[-1].move = func(it: Node3D, t: float) -> void:
				var z := fposmod(t * pace + i * 47.0, 230.0) - 115.0
				it.position = Vector3(4.5 + i % 3 + sin(t * 0.4 + i) * 0.8, high + sin(t * 0.9 + i * 2.0) * 0.4, z)
				it.rotation = Vector3(0, PI, sin(t * 0.4 + i) * 0.06)
	for i in 2:
		var node := _add_part(self, _name + "-parts", "drone%d" % (i + 1))
		var home: Vector3 = [Vector3(-3, 6.4, 14), Vector3(-6, 5.8, -30)][i]
		_hover.append({"node": node, "move": func(it: Node3D, t: float) -> void:
			it.position = home + Vector3(sin(t * 0.31 + i) * 3.0, sin(t * 1.3 + i) * 0.35, cos(t * 0.23 + i) * 6.0)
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
	shown.material_override = _made_of(RAIN, {})
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.custom_aabb = AABB(Vector3.ONE * -300.0, Vector3.ONE * 600.0)
	add_child(shown)
