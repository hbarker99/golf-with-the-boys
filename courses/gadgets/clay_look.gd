extends Node3D
## Makes a course of planets look like a film set made of clay: thumbprints all
## over, clay stars and a painted sky. It only changes how things look, never how they play.
##
## `planets` says what each planet is made of, by its id: "moon", "giant", "ice" or "grass".
## `props` is a list of models standing on them: `on` is the planet, `model` the name after
## "clay-" in courses/models, `way` the direction from the planet's middle, `face` which way
## it looks, and `size`. A ball that runs into one squashes it, and isn't slowed down.
## `scatter` does the same for lots at once: `on`, `models`, `count`, `size` as [least, most],
## `clear`, directions with how far to stay away from each, and `lane`, how far from the
## middle line. `stars` is how many float around.
##
## A gadget can ask for one of the KINDS by setting the meta "clay_kind" on a mesh. "deck",
## "track", "hull" and "rock" are for things that follow a road, with metres along and
## across (or up) it as UV, and 1 in UV2.x where they stand upright.

const KINDS := ["plain", "moon", "giant", "ice", "grass", "panel", "golf", "deck", "track", "hull", "rock", "turf"]
## Clay models are filmed a dozen pictures a second.
const FRAME := 1.0 / 12.0
const BLUE := Color("2b3a86")

const SURFACE := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
uniform sampler2D clay : repeat_enable, filter_linear_mipmap_anisotropic;
// Metres before the thumbprints repeat, and how deep they are.
uniform float size = 2.0;
uniform float deep = 1.9;
uniform float radius = 1.0;
uniform float glow = 0.0;
uniform vec3 cup = vec3(0.0, 1.0, 0.0);
uniform vec4 marks[24];
varying vec3 place;
varying vec3 way;
varying vec2 road;
varying float upright;

void vertex() {
	road = UV;
	upright = UV2.x;
	place = VERTEX;
	way = NORMAL;
}

vec4 clay_at(vec3 p, vec3 w, out vec3 slope) {
	vec4 a = texture(clay, p.zy);
	vec4 b = texture(clay, p.xz);
	vec4 c = texture(clay, p.xy);
	slope = vec3(0.0, a.g - 0.5, a.r - 0.5) * w.x + vec3(b.r - 0.5, 0.0, b.g - 0.5) * w.y + vec3(c.r - 0.5, c.g - 0.5, 0.0) * w.z;
	return a * w.x + b * w.y + c * w.z;
}

float soft_step(float edge, float value) {
	float blur = fwidth(value);
	return smoothstep(edge - blur, edge + blur, value);
}

// Distance to the nearest crack between plates of ice.
float cracks(vec3 p) {
	vec3 cell = floor(p);
	float near = 9.0;
	float next = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 c = cell + vec3(float(x), float(y), float(z));
		vec3 h = fract(sin(vec3(dot(c, vec3(127.1, 311.7, 74.7)), dot(c, vec3(269.5, 183.3, 246.1)), dot(c, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
		float d = distance(p, c + 0.1 + 0.8 * h);
		if (d < near) { next = near; near = d; } else if (d < next) { next = d; }
	}
	return next - near;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// 1 on a line every `apart` metres, `wide` to either side of it.
float line_at(float value, float apart, float wide) {
	float off = abs(fract(value / apart + 0.5) - 0.5) * apart;
	return 1.0 - smoothstep(wide, wide + fwidth(value) + 0.02, off);
}

void fragment() {
	float lit = 0.0;
	vec3 n = normalize(way);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 slope;
	vec4 press = clay_at(place / size, w, slope);
	vec3 unused;
	float cloud = clay_at(place / (radius * 2.6), w, unused).a - 0.5;
	vec3 color = base.rgb * COLOR.rgb;
	vec3 out_way = normalize(place);
	if (kind == 1) {
		color = mix(vec3(0.366, 0.337, 0.479), vec3(0.552, 0.503, 0.597), smoothstep(-0.28, 0.2, cloud));
		// Craters, pushed in with something round.
		for (int i = 0; i < 24; i++) {
			vec3 away = out_way - marks[i].xyz;
			float far = length(away) / max(marks[i].w, 0.001);
			if (marks[i].w > 0.0 && far < 1.3) {
				float side = smoothstep(0.25, 0.8, far) * (1.0 - smoothstep(0.85, 1.05, far));
				float rim = smoothstep(0.95, 1.08, far) * (1.0 - smoothstep(1.1, 1.3, far));
				slope += normalize(away) * (0.62 * side - 0.4 * rim);
				color *= 1.0 - 0.2 * (1.0 - smoothstep(0.7, 1.0, far));
			}
		}
		// Tyre tracks and footprints round the middle.
		float along = atan(place.y, -place.z) * radius;
		float left = min(abs(place.x + 1.65 + 0.2 * sin(along * 0.6)), abs(place.x + 1.0 + 0.2 * sin(along * 0.6)));
		float track = 1.0 - smoothstep(0.14, 0.19, left);
		float tread = smoothstep(0.2, 0.45, abs(fract(along * 2.6) - 0.5));
		color *= 1.0 - 0.2 * track * (0.35 + 0.65 * tread);
		float pace = along * 0.8;
		vec2 foot = vec2(place.x - 1.5 - 0.15 * sin(along * 0.4) - (mod(floor(pace), 2.0) < 0.5 ? 0.2 : -0.2), (fract(pace) - 0.5) / 0.8);
		color *= 1.0 - 0.22 * (1.0 - smoothstep(0.75, 1.0, length(foot / vec2(0.15, 0.27))));
	} else if (kind == 2) {
		// Stripes of different clay, pressed together.
		float band = fract((place.y + 0.18 * place.x + cloud * radius * 0.2 + (press.a - 0.5) * 1.0) / (radius * 2.0) + 0.52) * 9.0;
		int which = int(floor(band));
		vec3 colors[9] = {vec3(0.552, 0.087, 0.045), vec3(0.871, 0.323, 0.068), vec3(0.930, 0.631, 0.254), vec3(0.761, 0.171, 0.050),
			vec3(0.965, 0.768, 0.456), vec3(0.863, 0.275, 0.065), vec3(0.672, 0.114, 0.047), vec3(0.922, 0.565, 0.202), vec3(0.745, 0.195, 0.054)};
		vec3 from = colors[which];
		vec3 to = colors[(which + 1) % 9];
		float seam = fract(band);
		float blur = fwidth(band) + 0.01;
		color = mix(from, to, smoothstep(1.0 - min(blur, 0.5), 1.0, seam));
		color *= 1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.1, min(seam, 1.0 - seam)));
	} else if (kind == 3) {
		float gap = cracks(place * 0.33 + 7.0);
		float line = 1.0 - soft_step(0.07, gap);
		color = mix(mix(vec3(0.047, 0.521, 0.479), vec3(0.275, 0.791, 0.687), smoothstep(-0.12, 0.1, cloud)), vec3(0.42, 0.78, 0.76), line);
	} else if (kind == 4) {
		float mown = sin((place.x + place.z * 0.35) * 1.9);
		color = mix(vec3(0.050, 0.323, 0.050), vec3(0.125, 0.497, 0.072), soft_step(0.0, mown));
		float green = distance(out_way, cup) * radius + cloud * 1.4;
		color = mix(vec3(0.376, 0.745, 0.162), color, soft_step(4.0, green));
	} else if (kind == 5) {
		vec2 cell = abs(fract(place.xy / 1.3) - 0.5);
		float line = soft_step(0.44, max(cell.x, cell.y)) * max(w.z, 0.0);
		color = mix(vec3(0.044, 0.091, 0.527), vec3(0.716, 0.716, 0.855), line);
	} else if (kind == 6) {
		// Dimples, evenly round from top to bottom.
		float up = acos(clamp(out_way.y, -1.0, 1.0)) / 0.29;
		float row = floor(up);
		float many = max(1.0, floor(TAU * sin((row + 0.5) * 0.29) / 0.29));
		vec2 at = vec2(fract((atan(out_way.z, out_way.x) / TAU + 0.5) * many + row * 0.5), fract(up)) - 0.5;
		float far = length(at) / 0.42;
		color *= 1.0 - 0.17 * (1.0 - smoothstep(0.55, 1.0, far));
	} else if (kind == 7) {
		// Metal plates with a rivet in every corner, and a stripe road both edges.
		float row = floor(road.y / 1.8 + 0.5);
		vec2 at = vec2(road.x + mod(row, 2.0) * 1.5, road.y + 0.9);
		vec2 plate = floor(at / vec2(3.0, 1.8));
		color *= 0.92 + 0.14 * hash(plate);
		vec2 corner = abs(fract(at / vec2(3.0, 1.8)) - 0.5) * vec2(3.0, 1.8);
		float rivet = 1.0 - smoothstep(0.05, 0.08, distance(corner, vec2(1.3, 0.7)));
		color = mix(color, vec3(0.62, 0.64, 0.7), rivet * 0.7);
		color *= 1.0 - 0.42 * max(line_at(at.x, 3.0, 0.02), line_at(at.y, 1.8, 0.02));
		float edge = smoothstep(3.98, 4.02, abs(road.y)) * (1.0 - smoothstep(4.2, 4.24, abs(road.y)));
		color = mix(color, vec3(0.86, 0.36, 0.08), edge * 0.85);
	} else if (kind == 8) {
		// Sleepers and rails pressed flat into the ground, so that a ball rolls straight over.
		float across = abs(road.y + 0.05 * sin(road.x * 1.7));
		float one = floor(road.x / 1.4);
		float sleeper = line_at(road.x + 0.7 + 0.14 * (hash(vec2(one, 3.0)) - 0.5), 1.4, 0.17) * (1.0 - smoothstep(1.5, 1.56, across + 0.12 * hash(vec2(one, 1.0))));
		float bed = 1.0 - smoothstep(1.5, 2.1, across + cloud * 0.8);
		color *= 1.0 - 0.26 * bed;
		color = mix(color, vec3(0.20, 0.10, 0.055) * (0.8 + 0.5 * hash(vec2(one, 7.0))), sleeper * 0.85);
		float rail = 1.0 - smoothstep(0.07, 0.1, abs(abs(road.y) - 0.92));
		float shade = 1.0 - smoothstep(0.1, 0.17, abs(abs(road.y) - 0.92));
		color = mix(color * (1.0 - 0.35 * shade), vec3(0.36, 0.38, 0.45), rail);
	} else if (kind == 9) {
		if (upright > 0.5) {
			color *= 1.0 - 0.4 * line_at(road.x, 3.0, 0.025);
			color = mix(color, vec3(0.86, 0.36, 0.08), smoothstep(1.4, 1.43, road.y) * 0.9);
			vec2 pane = vec2((fract(road.x / 6.0) - 0.5) * 6.0, road.y - 0.72);
			float far = length(max(abs(pane) - vec2(0.62, 0.14), 0.0));
			color = mix(color, vec3(0.09, 0.11, 0.18), 1.0 - smoothstep(0.24, 0.27, far));
			lit = 1.0 - smoothstep(0.15, 0.18, far);
			color = mix(color, vec3(1.0, 0.68, 0.24), lit);
			// Bars across the glass.
			color *= 1.0 - 0.5 * lit * (1.0 - smoothstep(0.025, 0.05, abs(pane.x)));
		}
	} else if (kind == 10) {
		float layer = sin(road.y * 5.0 + cloud * 7.0 + sin(road.x * 0.35) * 1.4);
		color *= 0.9 + 0.2 * smoothstep(-0.2, 0.2, layer);
		// Bits of ore that nobody has dug out yet.
		vec2 cell = floor(road / 0.9);
		vec2 spot = (cell + 0.25 + 0.5 * vec2(hash(cell), hash(cell + 9.0))) * 0.9;
		float gem = (1.0 - smoothstep(0.09, 0.13, distance(road, spot) * (0.8 + 0.5 * hash(cell + 4.0)))) * step(0.72, hash(cell + 2.0)) * upright;
		float which = hash(cell + 5.0);
		color = mix(color, which < 0.4 ? vec3(0.08, 0.68, 0.62) : (which < 0.75 ? vec3(0.86, 0.48, 0.07) : vec3(0.6, 0.16, 0.7)), gem);
		lit = gem * 0.35;
		float post = line_at(road.x + 2.0, 4.0, 0.2) * upright;
		color = mix(color, vec3(0.27, 0.125, 0.06) * (0.85 + 0.3 * press.a), post);
	} else if (kind == 11) {
		float mown = sin((place.x + place.z * 0.35) * 4.2);
		color = mix(vec3(0.13, 0.42, 0.07), vec3(0.22, 0.56, 0.10), soft_step(0.0, mown));
		color = mix(color, vec3(0.08, 0.30, 0.05), smoothstep(2.55, 2.8, length(place.xz)));
	}
	color *= 0.86 + 0.28 * press.b;
	color *= 0.94 + 0.24 * (press.a - 0.5);
	color = mix(color, vec3(dot(color, vec3(0.3, 0.6, 0.1))), 0.1) + 0.012;
	ALBEDO = color;
	EMISSION = color * max(glow, lit * 0.8);
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	vec3 bent = normalize(n - deep * (slope - n * dot(slope, n)));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * bent), 0.0)).xyz);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
"""

const SKY := """
shader_type sky;
uniform sampler2D clay : repeat_enable, filter_linear;
uniform vec4 base : source_color;
void sky() {
	vec3 w = pow(abs(EYEDIR), vec3(4.0));
	w /= w.x + w.y + w.z;
	float cloud = texture(clay, EYEDIR.zy * 0.7).a * w.x + texture(clay, EYEDIR.xz * 0.7).a * w.y + texture(clay, EYEDIR.xy * 0.7).a * w.z;
	vec3 made = base.rgb * (0.86 + 0.28 * cloud);
	// Dabs of white paint.
	vec3 p = EYEDIR * 17.0;
	vec3 cell = floor(p);
	vec3 h = fract(sin(vec3(dot(cell, vec3(127.1, 311.7, 74.7)), dot(cell, vec3(269.5, 183.3, 246.1)), dot(cell, vec3(113.5, 271.9, 124.6)))) * 43758.5453);
	float far = distance(p, cell + 0.25 + 0.5 * h);
	if (h.x > 0.45) {
		made = mix(vec3(0.93, 0.88, 0.76), made, smoothstep(0.05 + 0.05 * h.y, 0.07 + 0.055 * h.y, far));
	}
	COLOR = made;
}
"""

static var _shaders := {}
static var _models := {}

var _course: Course
var _settings := {}
var _clay: Texture2D
var _looks := {}
var _air: Environment
var _sky_before: Sky
## One for each planet with things on it, which goes wherever the planet goes.
var _holders := {}
var _props: Array[Dictionary] = []
var _golfers: Array[Dictionary] = []
var _frame := 0.0
var _time := 0.0
var _dice := RandomNumberGenerator.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	_dice.seed = 4
	_load_clay()
	get_tree().node_added.connect(_on_added)
	# The rest of the course is still being built.
	_dress_all.call_deferred()


func _exit_tree() -> void:
	if _air:
		_air.sky = _sky_before


func _load_clay() -> void:
	var path := _course.gadget_folder.path_join("../textures/clay.png").simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		_course.problem.emit("The texture clay.png is missing")
		picture = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		picture.fill(Color(0.5, 0.5, 0.5, 0.5))
	picture.generate_mipmaps()
	_clay = ImageTexture.create_from_image(picture)


func _dress_all() -> void:
	if not is_inside_tree():
		return
	_backdrop()
	for each in _course.find_children("*", "GeometryInstance3D", true, false):
		_paint(each)
	for prop: Dictionary in _settings.get("props", []):
		_stand(prop)
	for many: Dictionary in _settings.get("scatter", []):
		_scatter(many)
	_add_stars(int(_settings.get("stars", 70)))


func _on_added(node: Node) -> void:
	if node is GeometryInstance3D and _course.is_ancestor_of(node) and not is_ancestor_of(node):
		_paint.call_deferred(node)


# --- Materials -----------------------------------------------------------

func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	return _shaders[code]


func _look(kind: String, color: Color, size: float, radius := 1.0, glow := 0.0) -> ShaderMaterial:
	var key := [kind, color, size, radius, glow]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		made.shader = _shader(SURFACE)
		made.set_shader_parameter("clay", _clay)
		made.set_shader_parameter("kind", KINDS.find(kind))
		made.set_shader_parameter("base", color)
		made.set_shader_parameter("size", size)
		made.set_shader_parameter("radius", radius)
		made.set_shader_parameter("glow", glow)
		_looks[key] = made
	return _looks[key]


func _paint(what: Variant) -> void:
	if not is_instance_valid(what) or not what.is_inside_tree() or what.has_meta("clay_done") or is_ancestor_of(what):
		return
	if not (what is MeshInstance3D or what is CSGPrimitive3D or what is MultiMeshInstance3D):
		return
	var shape: GeometryInstance3D = what
	var piece := Piece.owner_of(shape)
	# A ride builds the next course inside this one, and that has a clay look of its own.
	if piece == null or piece.course != _course:
		return
	var old: Material = shape.get("material") if shape is CSGPrimitive3D else shape.material_override
	var color := Color.WHITE
	var glow := 0.0
	if old is StandardMaterial3D:
		color = old.albedo_color
		glow = old.emission_energy_multiplier if old.emission_enabled else 0.0
	elif old is ShaderMaterial and old.get_shader_parameter("base") != null:
		color = old.get_shader_parameter("base")
	else:
		return
	if color.a < 1.0:
		return
	shape.set_meta("clay_done", true)
	var look := _made_of(piece, shape, color, glow)
	if shape is CSGPrimitive3D:
		shape.set("material", look)
	else:
		shape.material_override = look


func _made_of(piece: Piece, shape: GeometryInstance3D, color: Color, glow: float) -> ShaderMaterial:
	var mesh: Mesh = shape.get("mesh")
	if shape.has_meta("clay_kind"):
		return _look(str(shape.get_meta("clay_kind")), color, 5.0)
	var type := str(piece.data.get("type", ""))
	match str(piece.data.get("file", type)):
		"planet":
			var radius := piece.number("radius", 8.0)
			if mesh is SphereMesh and is_equal_approx(mesh.radius, radius):
				var kind := str(_settings.get("planets", {}).get(piece.id, "plain"))
				var look := _look(kind, color, 6.0 + radius * 0.75, radius)
				look.set_shader_parameter("deep", 2.4)
				look.set_shader_parameter("cup", Piece.to_vector(piece.data.get("cup"), Vector3.UP).normalized())
				if kind == "moon":
					look.set_shader_parameter("marks", _craters(radius))
				return look
			return _look("plain", color, 3.0)
		"kerb.gd":
			return _look("plain", Color("ee7f30"), 4.0)
		"satellite.gd":
			if color.is_equal_approx(piece.color("3f6fd8")):
				return _look("panel", color, 5.0)
			return _look("plain", color, 3.0, 1.0, minf(glow, 0.9))
		"storm.gd":
			var stripes := [Color("8e2f28"), Color("f6d3a0"), Color("d8503f")]
			return _look("plain", stripes[shape.get_index() % 3], 4.0)
		"asteroid_belt.gd":
			# Two of the rocks are really very big lost golf balls.
			var rock := shape.get_parent()
			if rock.get_index() in [4, 11]:
				shape.visible = shape.get_index() == 1
				return _look("golf", Color("dcd6c8"), 5.0)
			var shades := [Color("9a7f78"), Color("83707c"), Color("b09482")]
			return _look("plain", shades[rock.get_index() % 3], 4.5)
	return _look("plain", color, 2.5, 1.0, minf(glow, 0.9))


func _craters(radius: float) -> PackedVector4Array:
	var made := PackedVector4Array()
	while made.size() < 24:
		var way := Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()).normalized()
		var wide: float = [0.1, 0.14, 0.2, 0.3][_dice.randi() % 4]
		# Not in the lane, where they would look as if they could stop a ball.
		if absf(way.x) * radius - wide * radius * 1.3 < 3.4:
			continue
		var crowded := false
		for other in made:
			crowded = crowded or way.distance_to(Vector3(other.x, other.y, other.z)) < (wide + other.w) * 1.05
		if not crowded or _dice.randf() < 0.02:
			made.append(Vector4(way.x, way.y, way.z, wide))
	return made


# --- The set ---------------------------------------------------------------

func _backdrop() -> void:
	_air = get_world_3d().environment
	if _air:
		_sky_before = _air.sky
		var paint := ShaderMaterial.new()
		paint.shader = _shader(SKY)
		paint.set_shader_parameter("clay", _clay)
		paint.set_shader_parameter("base", Color(str(_settings.get("backdrop", BLUE.to_html()))))
		_air.sky = Sky.new()
		_air.sky.sky_material = paint
	for far: Dictionary in _settings.get("far", []):
		var at := Piece.to_vector(far.get("at"), Vector3.ZERO)
		var radius := float(far.get("radius", 20.0))
		var ball := Build.mesh(self, Build.sphere_mesh(radius, 48), at, _look("plain", Color(str(far.get("color", "8f8be0"))), radius * 0.9))
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if far.has("ring"):
			var hoop := TorusMesh.new()
			hoop.inner_radius = radius * 1.35
			hoop.outer_radius = radius * 2.0
			hoop.rings = 72
			var ring := Build.mesh(self, hoop, at, _look("plain", Color(str(far.ring)), radius * 0.9))
			ring.rotation_degrees = Vector3(18, 0, -14)
			ring.scale.y = 0.12
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_stars(count: int) -> void:
	var star := _model("star")
	if star == null or count <= 0:
		return
	var middle := Piece.to_vector(_settings.get("middle"), Vector3.ZERO)
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.mesh = star
	stars.instance_count = count
	for i in count:
		var round_way := TAU * (i + _dice.randf_range(-0.4, 0.4)) / count * 7.0
		var at := middle + Vector3(sin(round_way), 0, cos(round_way)) * _dice.randf_range(170.0, 290.0)
		at.y += _dice.randf_range(-130.0, 150.0)
		var big := _dice.randf_range(2.2, 4.6)
		var turn := Basis(Vector3.UP, round_way + _dice.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, _dice.randf_range(-0.25, 0.25))
		stars.set_instance_transform(i, Transform3D(turn.scaled(Vector3.ONE * big), at))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = stars
	shown.material_override = _look("plain", Color.WHITE, 1.2, 1.0, 0.55)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


# --- Things standing on planets ---------------------------------------------

func _planet(id: String) -> Planet:
	var piece: Piece = _course.pieces.get(id)
	if piece:
		for each in piece.get_children():
			if each is Planet:
				return each
	return null


func _holder(id: String) -> Node3D:
	if not _holders.has(id):
		var holder := Node3D.new()
		add_child(holder)
		_holders[id] = holder
		if _planet(id):
			holder.global_transform = _planet(id).global_transform
	return _holders[id]


func _model(file: String) -> Mesh:
	return model(_course, file)


## The mesh in courses/models/clay-`file`.glb, or null. It has its own colours, so give it a
## white material. Other gadgets get at this with course.gadget("clay_look.gd").
static func model(course: Course, file: String) -> Mesh:
	if not _models.has(file):
		_models[file] = null
		var path := course.gadget_folder.path_join("../models/clay-%s.glb" % file).simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var scene := document.generate_scene(state)
			for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[file] = each.mesh
			scene.free()
		else:
			course.problem.emit("The model clay-%s.glb doesn't work" % file)
	return _models[file]


func _stand(prop: Dictionary) -> void:
	var on := str(prop.get("on", ""))
	var planet := _planet(on)
	var file := str(prop.get("model", ""))
	var mesh := _model(file)
	if planet == null or mesh == null:
		return
	var up := Piece.to_vector(prop.get("way"), Vector3.UP).normalized()
	var ahead := Piece.to_vector(prop.get("face"), Vector3.FORWARD)
	var size := float(prop.get("size", 1.0))
	var foot := Node3D.new()
	_holder(on).add_child(foot)
	foot.transform = Transform3D(Planet.facing(up, ahead).scaled(Vector3.ONE * size), up * (planet.radius - 0.06 * size))
	var look := _look("plain", Color.WHITE, 2.2)
	Build.mesh(foot, mesh, Vector3.ZERO, look)
	_props.append({"node": foot, "basis": foot.basis, "size": size, "wide": _width(mesh) * size, "flat": 0.0})
	if file == "astronaut":
		var arms := Build.mesh(foot, _model("astronaut-arms"), Vector3.UP * 1.42, look)
		_golfers.append({"foot": foot, "arms": arms, "late": _dice.randf() * 5.0})


func _width(mesh: Mesh) -> float:
	var box := mesh.get_aabb()
	return maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z)) * 0.8


func _scatter(many: Dictionary) -> void:
	var models: Array = many.get("models", ["pine"])
	var size: Array = many.get("size", [0.7, 1.3])
	var planet := _planet(str(many.get("on", "")))
	if planet == null:
		return
	var placed: Array[Vector3] = []
	for i in int(many.get("count", 20)):
		for attempt in 40:
			var way := Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()).normalized()
			var fits := absf(way.x) * planet.radius > float(many.get("lane", 0.0))
			for spot: Array in many.get("clear", []):
				fits = fits and way.distance_to(Piece.to_vector(spot.slice(0, 3), Vector3.UP).normalized()) > float(spot[3])
			for other in placed:
				fits = fits and way.distance_to(other) * planet.radius > 1.7
			if fits:
				placed.append(way)
				_stand({"on": many.on, "model": models[_dice.randi() % models.size()], "way": [way.x, way.y, way.z],
					"face": [_dice.randfn(), _dice.randfn(), _dice.randfn()], "size": _dice.randf_range(size[0], size[1])})
				break


# --- Moving -----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	for id: String in _holders:
		var planet := _planet(id)
		if planet:
			_holders[id].global_transform = planet.global_transform
	_time += delta
	_frame += delta
	if _frame < FRAME:
		return
	_frame = fmod(_frame, FRAME)
	_squash()
	for golfer in _golfers:
		_swing(golfer)


## A ball leaves a clay model flat, and it slowly gets back up.
func _squash() -> void:
	var balls := get_tree().get_nodes_in_group("balls")
	for prop in _props:
		var foot: Node3D = prop.node
		var hit := false
		for ball: Node3D in balls:
			if ball.visible and foot.global_position.distance_squared_to(ball.global_position) < 36.0:
				var at := foot.global_transform.affine_inverse() * ball.global_position * float(prop.size)
				hit = hit or (Vector2(at.x, at.z).length() < float(prop.wide) + 0.2 and at.y < 2.5 * float(prop.size) and at.y > -1.0)
		var flat: float = 1.0 if hit else maxf(0.0, float(prop.flat) - 0.045)
		if flat == prop.flat:
			continue
		prop.flat = flat
		var low := lerpf(1.0, 0.14, smoothstep(0.0, 1.0, flat))
		var wide := lerpf(1.0, 1.35, smoothstep(0.0, 1.0, flat))
		foot.basis = (prop.basis as Basis) * Basis.from_scale(Vector3(wide, low, wide))


## Takes ages lining it up, swings, and holds the pose.
func _swing(golfer: Dictionary) -> void:
	var now := fmod(_time + float(golfer.late), 7.0)
	var turn := 0.0
	if now < 2.6:
		turn = 5.0 * sin(now * 5.0)
	elif now < 3.9:
		turn = -75.0 * smoothstep(2.6, 3.7, now)
	elif now < 4.2:
		turn = lerpf(-75.0, 105.0, (now - 3.9) / 0.3)
	elif now < 5.8:
		turn = 105.0
	else:
		turn = 105.0 * (1.0 - smoothstep(5.8, 6.8, now))
	golfer.arms.rotation_degrees.x = turn
