extends Node3D
## The finished look of the glass tube: brass hoops, thick glass, a coral reef and the
## sea all round. It only changes how things look, never how they play, and nothing it
## adds can be hit. For the plain blocks, set `"on": false` on this piece.
##
## `tube`, `cleaner` and `shark` are the ids of those pieces, and `hides` the starts of
## the ids of the plain scenery it takes the place of. `bed` is how high the sea bed is,
## `seed` changes where the coral grows, `fog` is how thick the water looks.

const LOOK := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec4 base : source_color = vec4(1.0);
// 0 painted corners, 1 turf, 2 sand, 3 brass, 4 painted metal, 5 brass that fades near the camera
uniform int kind = 0;
uniform float sway = 0.0;
uniform float rays = 1.0;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 facing;
void vertex() {
	if (sway > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float high = VERTEX.y * VERTEX.y * 0.012 * sway;
		VERTEX.x += sin(TIME * 0.8 + root.x + VERTEX.y * 0.35) * high;
		VERTEX.z += cos(TIME * 0.63 + root.z + VERTEX.y * 0.3) * high;
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(facing);
	// The game's own meshes are drawn from both sides.
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	n = dot(n, eye) < 0.0 && kind != 2 ? -n : n;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec2 flat_at = abs(n.y) > 0.6 ? world.xz : vec2(world.x + world.z, world.y);
	vec3 color = base.rgb;
	float rough = 0.8;
	float shine = 0.35;
	if (kind == 0) {
		color *= COLOR.rgb * (0.82 + 0.36 * texture(sea, flat_at * 0.23).g);
		rough = clamp(COLOR.a, 0.08, 1.0);
		shine = 0.5 - 0.42 * rough;
	} else if (kind == 1) {
		// Softer further off, or the blades turn into speckle.
		float blades = mix(0.5, texture(sea, world.xz * 0.55).b, 0.75 * exp(-length(VERTEX) * 0.07));
		float big = texture(sea, world.xz * 0.05).g;
		color = mix(vec3(0.115, 0.400, 0.130), vec3(0.215, 0.620, 0.200), smoothstep(0.2, 0.8, blades));
		color = mix(color, color * vec3(1.7, 1.2, 0.8), smoothstep(0.35, 0.7, big) * 0.5);
		rough = 0.95;
		shine = 0.1;
	} else if (kind == 2) {
		float big = texture(sea, world.xz * 0.013).g;
		float grain = texture(sea, world.xz * 0.31).b;
		float ripple = sin(world.x * 1.1 + world.z * 2.0 + texture(sea, world.xz * 0.02).g * 26.0);
		color = mix(vec3(0.62, 0.51, 0.29), vec3(0.86, 0.74, 0.50), smoothstep(0.3, 0.7, big)) * (0.86 + 0.2 * grain) * (0.94 + 0.09 * ripple);
		rough = 1.0;
		shine = 0.0;
	} else if (kind == 3 || kind == 5) {
		float wear = texture(sea, flat_at * 0.17).g;
		float fine = texture(sea, flat_at * 0.7).g;
		float green = smoothstep(0.58, 0.70, wear);
		color = mix(mix(vec3(0.40, 0.215, 0.050), vec3(0.88, 0.56, 0.17), fine), vec3(0.085, 0.33, 0.25), green * 0.75);
		rough = mix(0.32, 0.8, green);
		shine = 0.75;
	} else {
		float wear = texture(sea, flat_at * 0.21 + 0.3).g;
		float chip = smoothstep(0.78, 0.795, wear);
		color = mix(color * (0.8 + 0.3 * texture(sea, flat_at * 0.09).g), vec3(0.24, 0.095, 0.04), chip);
		rough = mix(0.42, 0.9, chip);
		shine = 0.5;
	}
	// Sunlight through the waves, dancing over whatever faces up.
	vec2 up_at = world.xz + world.y * vec2(0.35, 0.2);
	float net = min(texture(sea, up_at * 0.052 + TIME * vec2(0.011, 0.007)).r, texture(sea, up_at.yx * 0.043 - TIME * vec2(0.008, 0.012)).r);
	float lit = smoothstep(-0.2, 0.7, n.y) * rays;
	net *= 0.35 + 0.65 * exp(-length(VERTEX) * 0.018);
	color *= 1.0 + (net * (kind == 1 ? 1.1 : 2.0) - 0.12) * lit;
	// Red goes first in deep water.
	color *= exp(-length(VERTEX) * vec3(0.008, 0.0012, 0.001));
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = shine;
	//FADE
}
"""

const GLASS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
uniform float thick = 0.045;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// A touch nearer than it is, so it never flickers where a door meets it.
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(seen * 0.9985, 1.0);
}
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float smear = texture(sea, vec2(world.x + world.z, world.y * 0.5) * 0.11).g;
	// A band of sky in it, stronger where you see it side on.
	float streak = smoothstep(0.52, 0.72, texture(sea, vec2((world.x - world.z) * 0.02, world.y * 0.16)).g);
	ALBEDO = mix(vec3(0.42, 0.82, 0.86), vec3(0.90, 1.0, 1.0), clamp(edge * edge + streak * 0.5, 0.0, 1.0));
	ALPHA = clamp(thick + 0.34 * pow(edge, 3.0) + 0.05 * streak + 0.035 * smear, 0.0, 0.6);
}
"""

const FLOOD := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
uniform float level = -1000.0;
uniform float front = 0.0;
uniform float pane = 0.0;
uniform bool top = false;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (!top && (UV.x >= pane ? UV.x > front : world.y > level)) discard;
	vec2 at = top ? world.xz : vec2(world.x + world.z, world.y);
	float net = min(texture(sea, at * 0.09 + TIME * 0.02).r, texture(sea, at.yx * 0.07 - TIME * 0.017).r);
	float line = top ? 0.0 : 1.0 - smoothstep(0.0, 0.22, UV.x >= pane ? front - UV.x : level - world.y);
	ALBEDO = mix(vec3(0.02, 0.33, 0.50), vec3(0.45, 0.88, 0.95), clamp(net * 1.6 + line + (top ? 0.45 : 0.0), 0.0, 1.0));
	ALPHA = (top ? 0.5 : 0.2) + 0.3 * net + 0.4 * line;
}
"""

const BUBBLE := """
shader_type spatial;
render_mode unshaded, depth_draw_never;
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 n = normalize(NORMAL);
	float spot = smoothstep(0.90, 0.97, dot(n, normalize(vec3(-0.4, 0.6, 0.7))));
	ALBEDO = vec3(0.9, 1.0, 1.0);
	ALPHA = clamp(0.06 + 0.75 * pow(edge, 2.2) + spot, 0.0, 0.95);
}
"""

const GLOW := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled;
uniform vec4 base : source_color = vec4(1.0, 0.72, 0.36, 1.0);
void vertex() {
	mat4 at = MODEL_MATRIX;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], at[3]);
}
void fragment() {
	float far = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = base.rgb;
	ALPHA = far * far * far * 0.6 * exp(-length(VERTEX) * 0.02);
}
"""

## Shafts of sunlight, which always turn to face you.
const SHAFT := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
varying float late;
void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 to = normalize(vec3(CAMERA_POSITION_WORLD.x - mid.x, 0.0, CAMERA_POSITION_WORLD.z - mid.z));
	vec3 side = vec3(to.z, 0.0, -to.x);
	late = mid.x * 1.7 + mid.z;
	vec3 at = mid + side * VERTEX.x + vec3(0.32, 1.0, 0.18) * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}
void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float along = smoothstep(1.0, 0.35, UV.y) * smoothstep(0.0, 0.12, UV.y);
	float far = length(VERTEX);
	ALBEDO = vec3(0.65, 0.95, 0.90);
	ALPHA = 0.085 * across * across * along * (0.65 + 0.35 * sin(TIME * 0.35 + late)) * smoothstep(9.0, 26.0, far) * smoothstep(130.0, 60.0, far);
}
"""

## Fish go round in rings. The four numbers of each one are where on the ring it starts,
## how wide its ring is, how high it swims, and how fast.
const FISH := """
shader_type spatial;
render_mode cull_disabled;
uniform vec2 ring = vec2(6.0, 4.0);
uniform float size = 1.0;
varying vec3 paint;
void vertex() {
	float turn = INSTANCE_CUSTOM.x + TIME * INSTANCE_CUSTOM.w;
	vec2 wide = ring * INSTANCE_CUSTOM.y;
	vec3 at = vec3(cos(turn) * wide.x, INSTANCE_CUSTOM.z + sin(turn * 2.0 + INSTANCE_CUSTOM.x * 5.0) * 0.5, sin(turn) * wide.y);
	vec3 way = normalize(vec3(-sin(turn) * wide.x, 0.0, cos(turn) * wide.y) * sign(INSTANCE_CUSTOM.w));
	vec3 body = VERTEX * size;
	body.x += sin(TIME * 9.0 + INSTANCE_CUSTOM.x * 40.0 + VERTEX.z * 5.0) * 0.1 * size * smoothstep(-0.35, 0.65, VERTEX.z);
	vec3 side = vec3(-way.z, 0.0, way.x);
	VERTEX = at + side * body.x + vec3(0.0, body.y, 0.0) - way * body.z;
	NORMAL = side * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - way * NORMAL.z;
	paint = COLOR.rgb;
}
void fragment() {
	ALBEDO = paint * exp(-length(VERTEX) * vec3(0.012, 0.002, 0.002));
	ROUGHNESS = 0.4;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""

const SKY := """
shader_type sky;
uniform vec3 haze : source_color;
void sky() {
	float up = EYEDIR.y;
	vec3 color = mix(haze, vec3(0.10, 0.52, 0.68), smoothstep(0.02, 0.35, up));
	color = mix(color, vec3(0.42, 0.88, 0.94), smoothstep(0.3, 0.95, up));
	color = mix(color, haze * vec3(0.35, 0.72, 0.8), smoothstep(-0.02, -0.5, up));
	float sun = max(0.0, dot(EYEDIR, normalize(LIGHT0_DIRECTION)));
	color += vec3(0.6, 0.75, 0.6) * (pow(sun, 10.0) * 0.45 + pow(sun, 90.0) * 0.6) * step(0.08, up);
	COLOR = color;
}
"""

## The waves seen from below, on a dome round the camera. They are not in the sky itself,
## because a sky that moves makes the game work out its light again in every frame.
const WAVES := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
varying vec3 way;
void vertex() {
	way = VERTEX;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + VERTEX * 480.0, 1.0);
}
void fragment() {
	vec3 to = normalize(way);
	vec2 at = to.xz / max(to.y, 0.08);
	float net = min(texture(sea, at * 0.21 + TIME * 0.006).r, texture(sea, at.yx * 0.17 - TIME * 0.005).r);
	ALBEDO = vec3(0.75, 0.95, 0.9) * net * smoothstep(0.16, 0.6, to.y) * 0.9;
}
"""

const HAZE := Color("2ea6c8")
const DEEP := Color("1a86a6")
const ROUND := 24
## Hoops nearer than this fade out when the camera gets close to them.
const NEAR := 15.0

static var _shaders := {}

var _course: Course
var _settings := {}
var _tube: Node
var _sea: Texture2D
var _looks := {}
var _models := {}
var _dice := RandomNumberGenerator.new()
var _air: Environment
var _before := {}
var _sun_was := {}
var _under := 0.0
## The gadget that makes the water, its color, and how much of its haze we do.
var _wet: Node
var _murk := DEEP
var _taken := 0.0
var _unseen: Array[GeometryInstance3D] = []
## Lumps of coral, as [the fine one, the simple one].
var _heads: Array[Array] = []
var _turtle: Node3D
var _flippers: Array[Node3D] = []
var _time := 0.0
var _broken := false
var _inside: Array[CPUParticles3D] = []
var _suds: CPUParticles3D
var _foam: CPUParticles3D
var _shards: CPUParticles3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	if not bool(_settings.get("on", true)):
		set_process(false)
		return
	_dice.seed = int(_settings.get("seed", 11))
	# The rest of the course is still being built.
	_dress.call_deferred()


func _exit_tree() -> void:
	if _sun_was:
		_course.gadget("sea_bed.gd").unshade(_sun_was)
	if _air:
		for key: String in _before:
			_air.set(key, _before[key])


func _dress() -> void:
	if not is_inside_tree():
		return
	_tube = _gadget("tube")
	_load_sea()
	if _tube == null or _sea == null:
		set_process(false)
		return
	_fill_sea()
	_hide_plain()
	_dress_tube()
	_dress_doors()
	_hang_sign()
	_grow_reef()
	_add_fish()
	_add_animals()
	_add_bubbles()
	_prepare_break()
	_add_wreck()
	_wet = _gadget("underwater")
	if _wet:
		_murk = Color(str(_course.pieces["underwater"].data.get("color", "1f8fb0")))


func _process(delta: float) -> void:
	if _tube == null or not is_instance_valid(_tube):
		return
	_time += delta
	if _turtle:
		var turn := _time * 0.07
		var out := Vector3(cos(turn), 0, sin(turn))
		var middle := _middle()
		_turtle.position = Vector3(middle.x, _bed() + 14.0 + sin(_time * 0.23) * 1.6, middle.z) + out * 17.0
		_turtle.basis = Basis.looking_at(Vector3(-out.z, cos(_time * 0.23) * 0.12, out.x), Vector3.UP).scaled(Vector3.ONE * 1.4)
		for i in 2:
			_flippers[i].rotation.z = (1.0 if i else -1.0) * (0.35 + 0.45 * sin(_time * 1.7))
	if _tube.broken and not _broken:
		_broken = true
		_shatter()
	if _broken:
		var last: float = _tube._points.size() - 1.0
		var front := minf(_tube._front, last)
		_foam.global_transform = Transform3D(Basis.looking_at(_tube.ahead(front), Vector3.UP), _tube.at(maxf(front - 1.0, 0.0), 0.0, 1.7))
		_foam.emission_box_extents = Vector3(float(_tube._road[int(front)][3]) + 1.6, 1.6, 1.2)
		_foam.emitting = front < last
	for each in _inside:
		each.emitting = _tube.broken and _tube.holds_water(each.global_position + Vector3.UP * 0.5)
	# Looking through water rather than air makes everything bluer and closer.
	var camera := get_viewport().get_camera_3d()
	if _air and camera:
		_hand_over(camera, delta)
		var wet: bool = _tube.broken and _tube.inside(_tube.whereabouts(camera.global_position)) > 0.0 and _tube.holds_water(camera.global_position)
		_under = move_toward(_under, 1.0 if wet else 0.0, delta * 1.5)
		var thick := _thick() * lerpf(1.0, 2.6, _under)
		var more := _taken * log(2.0) / float(_wet._clear if _wet else 20.0)
		_air.fog_density = thick + more
		_air.fog_light_color = HAZE.lerp(DEEP, _under * 0.7).lerp(_murk, more / (thick + more))
		_air.fog_sky_affect = _taken


## Under water, the haze goes over from underwater.gd to the game's own fog, which costs
## next to nothing. Once that is done, whatever can't be seen any more is left out.
func _hand_over(camera: Camera3D, delta: float) -> void:
	if _wet == null or not _tube.broken:
		return
	var deep: bool = _under >= 1.0 and _tube.eye_depth(camera.global_position) > 1.5
	var before := _taken
	_taken = move_toward(_taken, 1.0 if deep else 0.0, delta * (1.0 if deep else 4.0))
	if _taken == before:
		return
	_wet.share = 1.0 - _taken
	for look: ShaderMaterial in _looks.values():
		look.set_shader_parameter("rays", 1.0 + _taken)
	if (_taken == 1.0) != (before == 1.0):
		for each in _unseen:
			if is_instance_valid(each):
				each.visible = _taken < 1.0
		for pair: Array in _heads:
			var close := 28.0 if _taken < 1.0 else 16.0
			_until(pair[0], close)
			_until(pair[1], 0.0 if _taken < 1.0 else 60.0, close)


# --- Bits and pieces -----------------------------------------------------------

func _gadget(key: String) -> Node:
	var piece: Piece = _course.pieces.get(str(_settings.get(key, key)))
	return piece.get_child(0) if piece and piece.get_child_count() else null


func _bed() -> float:
	return float(_settings.get("bed", 6.4))


func _thick() -> float:
	return float(_settings.get("fog", 0.0095))


## The middle of the bend, which is open sea.
func _middle() -> Vector3:
	var box := AABB(_tube._points[0], Vector3.ZERO)
	for point: Vector3 in _tube._points:
		box = box.expand(point)
	return box.get_center()


func _load_sea() -> void:
	var path := _course.gadget_folder.path_join("../textures/sea.png").simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		_course.problem.emit("The texture sea.png is missing, so the tube stays plain")
		return
	picture.generate_mipmaps()
	_sea = ImageTexture.create_from_image(picture)


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var made := Shader.new()
		made.code = code
		_shaders[code] = made
	return _shaders[code]


func _look(kind: int, color := Color.WHITE, sway := 0.0) -> ShaderMaterial:
	var key := [kind, color, sway]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		var code := LOOK
		if kind == 5:
			code = code.replace("cull_disabled,", "cull_disabled, depth_draw_always,").replace("//FADE", "ALPHA = smoothstep(2.0, 7.0, length(VERTEX));")
		made.shader = _shader(code)
		made.set_shader_parameter("base", color)
		made.set_shader_parameter("kind", kind)
		made.set_shader_parameter("sway", sway)
		made.set_shader_parameter("sea", _sea)
		_looks[key] = made
	return _looks[key]


func _special(code: String, settings := {}) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = _shader(code)
	made.set_shader_parameter("sea", _sea)
	for key: String in settings:
		made.set_shader_parameter(key, settings[key])
	return made


func _model(file: String) -> Mesh:
	if not _models.has(file):
		_models[file] = null
		var path := _course.gadget_folder.path_join("../models/reef-%s.glb" % file).simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var scene := document.generate_scene(state)
			for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[file] = each.mesh
			scene.free()
		else:
			_course.problem.emit("The model reef-%s.glb doesn't work" % file)
	return _models[file]


## Many of the same mesh. These never fade when they are in front of the ball, so
## they are for things that never are.
func _many(mesh: Mesh, places: Array[Transform3D], look: Material, shadows := true) -> MultiMeshInstance3D:
	if mesh == null or places.is_empty():
		return null
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = look
	if not shadows:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	return shown


func _place(at: Vector3, size := Vector3.ONE, turn := Basis.IDENTITY) -> Transform3D:
	return Transform3D(turn * Basis.from_scale(size), at)


## A smooth round pipe through points.
func _pipe(tool: SurfaceTool, points: PackedVector3Array, radius: float, sides := 6) -> void:
	var rings := []
	var side := Vector3.ZERO
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() if side == Vector3.ZERO else side.slide(way).normalized()
		var up := way.cross(side)
		var ring := []
		for k in sides:
			var out := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append([points[i] + out * radius, out])
		rings.append(ring)
	for i in rings.size() - 1:
		for k in sides:
			var next := (k + 1) % sides
			for corner: Array in [rings[i][k], rings[i + 1][k], rings[i][next], rings[i][next], rings[i + 1][k], rings[i + 1][next]]:
				tool.set_normal(corner[1])
				tool.add_vertex(corner[0])


func _begin() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


# --- The sea --------------------------------------------------------------------

func _fill_sea() -> void:
	_air = get_world_3d().environment
	if _air == null:
		return
	for key in ["fog_enabled", "fog_light_color", "fog_density", "fog_sky_affect", "fog_light_energy", "fog_sun_scatter", "sky"]:
		_before[key] = _air.get(key)
	_air.fog_enabled = true
	_air.fog_light_color = HAZE
	_air.fog_light_energy = 1.0
	_air.fog_sun_scatter = 0.0
	_air.fog_density = _thick()
	_air.fog_sky_affect = 0.0
	_air.sky = Sky.new()
	_air.sky.sky_material = _special(SKY, {"haze": HAZE})
	_air.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_sun_was = _course.gadget("sea_bed.gd").shade(self, 80.0)
	var dome := SphereMesh.new()
	dome.is_hemisphere = true
	dome.height = 1.0
	dome.radius = 1.0
	dome.radial_segments = 32
	dome.rings = 12
	var waves := Build.mesh(self, dome, Vector3.ZERO, _special(WAVES))
	waves.material_override.render_priority = -20
	waves.custom_aabb = AABB(-Vector3.ONE * 2000, Vector3.ONE * 4000)
	waves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shafts: Array[Transform3D] = []
	var middle := _middle()
	for i in 16:
		shafts.append(_place(middle + Vector3(_dice.randf_range(-80, 80), 0, _dice.randf_range(-85, 85))))
	var wide := QuadMesh.new()
	wide.size = Vector2(7.0, 46.0)
	wide.center_offset = Vector3(0, 6, 0)
	var shown := _many(wide, shafts, _special(SHAFT), false)
	shown.custom_aabb = AABB(middle - Vector3.ONE * 150, Vector3.ONE * 300)
	_unseen.append(shown)


func _hide_plain() -> void:
	for id: String in _course.pieces:
		for start: String in _settings.get("hides", ["rock-", "coral-", "weed-", "leg-", "seabed"]):
			if id.begins_with(start):
				_course.pieces[id].visible = false


# --- The tube -------------------------------------------------------------------

func _dress_tube() -> void:
	var glass := _special(GLASS)
	for each: MeshInstance3D in _tube.find_children("*", "MeshInstance3D", true, false):
		var called := str(each.name)
		if called == "Floor":
			each.material_override = _look(1)
			# On itself, this turned into stripes.
			each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif called == "Glass":
			each.material_override = glass
			_unseen.append(each)
			each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif called == "Pane":
			each.material_override = _special(GLASS, {"thick": 0.13})
		elif called.begins_with("Hoop"):
			each.visible = false
		elif called == "Trim" or called.begins_with("Lip"):
			each.material_override = _look(4, Color("f0b429"))
		elif called.begins_with("Pool"):
			each.material_override = _special(FLOOD, {"top": true})
		elif called == "Door":
			each.material_override = _look(4, Color("ff5f42"))
	var flood := _special(FLOOD.replace("cull_disabled", "cull_front"), {"pane": float(_tube._pane[0])})
	_tube._sheet.material_override = flood
	_tube._top.material_override = _special(FLOOD, {"top": true})
	var green: Piece = _course.pieces.get(str(_settings.get("green", "green")))
	if green:
		for each: GeometryInstance3D in green.find_children("*", "GeometryInstance3D", true, false):
			if each is CSGShape3D or (each is MeshInstance3D and each.get_aabb().get_longest_axis_size() > 4.0):
				each.material_override = _look(1)
	_add_hoops()
	_add_floor_edges()
	_add_legs()
	_add_lamps()


func _ring(i: int, behind: float) -> PackedVector3Array:
	var found := PackedVector3Array()
	var radius := float(_tube._road[i][4])
	var half := float(_tube._road[i][3])
	for side: float in [1.0, -1.0]:
		for step in ROUND + 1:
			var turn := PI * (step if side > 0.0 else ROUND - step) / ROUND
			var reach := radius + behind
			found.append(_tube._points[i] + _tube._rights[i] * side * (half + sin(turn) * reach) + Vector3.UP * (radius - cos(turn) * reach))
	return found


## Shows something only between two distances from the camera.
func _until(what: GeometryInstance3D, end: float, begin := 0.0) -> void:
	what.visibility_range_end = end
	what.visibility_range_begin = begin


func _add_hoops() -> void:
	var stud := Build.sphere_mesh(1.0, 5)
	stud.rings = 3
	var last: int = _tube._points.size() - 1
	var pane: Array = _tube._pane
	for i in range(0, last + 1, 5):
		var tool := _begin()
		var rivets: Array[Transform3D] = []
		# Slimmer where it sits inside the pane's frame, so the two don't flicker.
		var way: Vector3 = _tube.ahead(i) * (0.11 if i == int(pane[0]) or i == int(pane[1]) else 0.13)
		var close := _ring(i, 0.03)
		var out := _ring(i, 0.26)
		var count := close.size()
		var cut := i > int(pane[0]) and i < int(pane[1])
		for j in count:
			var next := (j + 1) % count
			# Facets 4 to 11 of 18 are the pane.
			if cut and j >= 5 and j < 15:
				continue
			for face: Array in [[close, close, -1.0, 1.0], [out, out, 1.0, -1.0], [close, out, 1.0, 1.0], [out, close, -1.0, -1.0]]:
				var a: Vector3 = face[0][j] + way * face[2]
				var b: Vector3 = face[1][j] + way * face[3]
				var c: Vector3 = face[0][next] + way * face[2]
				var d: Vector3 = face[1][next] + way * face[3]
				var normal := (b - a).cross(c - a).normalized()
				if face[2] != face[3]:
					var mid := (out[j] - close[j]).normalized() * (-1.0 if face[0] == close else 1.0)
					var after := (out[next] - close[next]).normalized() * (-1.0 if face[0] == close else 1.0)
					for corner: Array in [[a, mid], [b, mid], [c, after], [c, after], [b, mid], [d, after]]:
						tool.set_normal(corner[1])
						tool.add_vertex(corner[0])
				else:
					for corner: Vector3 in [a, b, c, c, b, d]:
						tool.set_normal(normal)
						tool.add_vertex(corner)
			if j % 2 == 0:
				for side: float in [-1.0, 1.0]:
					rivets.append(_place(close[j].lerp(out[j], 0.5) + way * side, Vector3.ONE * 0.05))
		# Only the ones near the camera have to fade. Further off they are plain solid
		# brass, which is a lot less work to draw, and nobody can see the rivets.
		var made := tool.commit()
		var middle := made.get_aabb().get_center()
		for near: bool in [true, false]:
			var hoop := Build.mesh(self, made, Vector3.ZERO, _look(5 if near else 3))
			hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_until(hoop, NEAR if near else 0.0, 0.0 if near else NEAR)
		for place in rivets.size():
			rivets[place].origin -= middle
		var studs := _many(stud, rivets, _look(5), false)
		studs.position = middle
		_until(studs, 45.0)


func _add_floor_edges() -> void:
	var edges := _begin()
	var under := _begin()
	var last: int = _tube._points.size() - 1
	for side: float in [-1.0, 1.0]:
		var low := PackedVector3Array()
		var high := PackedVector3Array()
		for i in last + 1:
			var half := float(_tube._road[i][3])
			low.append(_tube.at(i, side * (half + 0.05), -0.05))
			high.append(_tube.at(i, side * half, float(_tube._road[i][4]) * 2.0 + 0.1))
		_pipe(edges, low, 0.08)
		_pipe(edges, high, 0.06)
	for i in last:
		for plank: Array in _tube._planks(i) if i < int(_tube._green[0]) or i >= int(_tube._green[1]) else [[-1.0, 1.0]]:
			var corners := []
			for end: int in [i, i + 1]:
				for k in 2:
					corners.append(_tube._edge(end, plank[k], k == 1, -0.2))
			for corner: int in [0, 2, 1, 1, 2, 3]:
				under.set_normal(Vector3.DOWN)
				under.add_vertex(corners[corner])
	Build.mesh(self, edges.commit(), Vector3.ZERO, _look(3))
	Build.mesh(self, under.commit(), Vector3.ZERO, _look(4, Color("3f6470")))


func _add_legs() -> void:
	var tool := _begin()
	var points: PackedVector3Array = _tube._points
	for i in range(6, points.size() - 1, 14):
		var blocked := false
		for other in points:
			if other.y < points[i].y - 3.0 and Vector2(other.x - points[i].x, other.z - points[i].z).length() < 6.0:
				blocked = true
		if blocked:
			continue
		var feet := []
		for side: float in [-1.0, 1.0]:
			var foot: Vector3 = _tube.at(i, side * 3.2)
			foot.y = _ground(foot.x, foot.z) - 0.5
			_pipe(tool, PackedVector3Array([_tube.at(i, side * 1.5, -0.25), foot]), 0.2, 8)
			feet.append(_tube.at(i, side * 1.5, -0.25).lerp(foot, 0.5))
		_pipe(tool, PackedVector3Array(feet), 0.1)
	Build.mesh(self, tool.commit(), Vector3.ZERO, _look(4, Color("3f6470")))


func _add_lamps() -> void:
	var cages: Array[Transform3D] = []
	var bulbs: Array[Transform3D] = []
	var glows: Array[Transform3D] = []
	for i in range(3, _tube._points.size() - 1, 10):
		var at: Vector3 = _tube.at(i, 0.0, float(_tube._road[i][4]) * 2.0)
		cages.append(_place(at))
		bulbs.append(_place(at + Vector3.DOWN * 0.38, Vector3(0.13, 0.19, 0.13)))
		glows.append(_place(at + Vector3.DOWN * 0.38))
	_many(_model("lamp"), cages, _look(0), false)
	_many(Build.sphere_mesh(1.0, 10), bulbs, Build.material(Color("ffe3b0"), 1.6), false)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.4
	_many(quad, glows, _special(GLOW), false)


func _dress_doors() -> void:
	var trim := _begin()
	var wheels: Array[Transform3D] = []
	var rivets: Array[Transform3D] = []
	var piece: Piece = _course.pieces.get(str(_settings.get("tube", "tube")))
	for door: Array in piece.data.get("doors", []):
		var i := int(door[0])
		var side := float(door[1])
		var opening := float(door[2]) * side
		var lean := float(door[3])
		var half := float(_tube._road[i][3])
		var radius := float(_tube._road[i][4])
		var high: float = _tube.DOOR_HIGH
		var wall := half + radius
		var line := PackedVector2Array([Vector2(opening, 0.02), Vector2(half, 0.02)])
		for k in range(1, 40):
			var turn := PI * k / 40.0
			if radius - cos(turn) * radius < high:
				line.append(Vector2(half + sin(turn) * radius, radius - cos(turn) * radius))
		line.append(Vector2(half + sqrt(maxf(0.0, radius * radius - (high - radius) ** 2)), high))
		line.append(Vector2(opening, high))
		line.append(Vector2(opening, 0.02))
		for front: bool in [true, false]:
			var edge := PackedVector3Array()
			for spot in line:
				var along: float = lean * (wall - spot.x) / (wall - opening) if front else lean + _tube.DOOR_THICK
				var place: Vector3 = _tube._points[i] + _tube._rights[i] * spot.x * side + _tube.ahead(i) * along
				place.y = _tube.at(i + along).y + spot.y
				edge.append(place)
			_pipe(trim, edge, 0.05)
			var foot := edge[0]
			var across := (edge[1] - edge[0]).normalized()
			var face := across.cross(Vector3.UP).normalized()
			if (face.dot(_tube.ahead(i)) > 0.0) == front:
				face = -face
			var turned := Basis(Vector3.UP.cross(face).normalized(), Vector3.UP, face)
			var long := edge[-3].distance_to(edge[-2])
			wheels.append(Transform3D(turned * Basis(Vector3.RIGHT, PI / 2.0), foot + across * long * 0.42 + Vector3.UP * 1.12 + face * 0.05))
			for k in int((long - 0.3) / 0.5):
				rivets.append(_place(foot + across * (0.25 + k * 0.5) + Vector3.UP * (high - 0.2), Vector3.ONE * 0.05))
			for k in 5:
				rivets.append(_place(foot + across * 0.2 + Vector3.UP * (0.3 + k * 0.42), Vector3.ONE * 0.05))
			_write("KEEP CLOSED", Transform3D(turned, foot + across * long * 0.45 + Vector3.UP * 2.1 + face * 0.03), 0.42, Color("f7ecd2"))
	Build.mesh(self, trim.commit(), Vector3.ZERO, _look(4, Color("f0b429")))
	_many(_model("wheel"), wheels, _look(0), false)
	_many(Build.sphere_mesh(1.0, 8), rivets, _look(3), false)


func _write(words: String, at: Transform3D, high: float, color: Color) -> void:
	var made := Label3D.new()
	made.text = words
	made.font_size = 96
	made.pixel_size = high / 96.0
	made.outline_size = 0
	made.modulate = color
	made.double_sided = false
	made.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	made.transform = at
	add_child(made)


## On the outside of the glass, just before the pane.
func _hang_sign() -> void:
	var side := float(_tube._pane[2])
	var i := int(_tube._pane[0]) - 2
	var reach := float(_tube._road[i][3]) + float(_tube._road[i][4])
	var at: Vector3 = _tube.at(i, side * (reach + 1.25), 2.5)
	var face: Vector3 = (-_tube.ahead(i) - _tube._rights[i] * side * 0.35).normalized()
	var turned := Basis(Vector3.UP.cross(face).normalized(), Vector3.UP, face)
	Build.mesh(self, Build.box_mesh(Vector3(2.0, 1.15, 0.07)), at, _look(0, Color("f4ead0"))).basis = turned
	_write("PLEASE DO NOT\nTAP THE GLASS", Transform3D(turned, at + face * 0.05), 0.235, Color("9b2a20"))
	var arm := _begin()
	for high: float in [-0.35, 0.35]:
		_pipe(arm, PackedVector3Array([at + Vector3.UP * high - face * 0.06, _tube.at(i - 3, side * (reach + 0.15), 2.5 + high)]), 0.045)
	Build.mesh(self, arm.commit(), Vector3.ZERO, _look(3))


# --- The reef --------------------------------------------------------------------

func _ground(x: float, z: float) -> float:
	return _bed() + sin(x * 0.071 + 1.3) * cos(z * 0.063) * 0.9 + sin(x * 0.17 + z * 0.13) * 0.35 + cos(z * 0.21 - x * 0.09) * 0.25


func _gap(x: float, z: float) -> float:
	var near := INF
	for i in range(0, _tube._points.size(), 3):
		near = minf(near, Vector2(_tube._points[i].x - x, _tube._points[i].z - z).length())
	return near


func _grow_reef() -> void:
	var middle := _middle()
	var tool := _begin()
	var cells := 90
	var spots := []
	for a in cells + 1:
		for b in cells + 1:
			# Finer in the middle, and on past where you can see.
			var u := 2.0 * a / cells - 1.0
			var v := 2.0 * b / cells - 1.0
			var x := middle.x + 330.0 * u * (0.3 + 0.7 * absf(u))
			var z := middle.z + 330.0 * v * (0.3 + 0.7 * absf(v))
			spots.append(Vector3(x, _ground(x, z), z))
	for spot: Vector3 in spots:
		tool.set_normal(Vector3(_ground(spot.x - 0.5, spot.z) - _ground(spot.x + 0.5, spot.z), 1.0, _ground(spot.x, spot.z - 0.5) - _ground(spot.x, spot.z + 0.5)).normalized())
		tool.add_vertex(spot)
	for a in cells:
		for b in cells:
			var k := a * (cells + 1) + b
			for corner: int in [k, k + cells + 1, k + 1, k + 1, k + cells + 1, k + cells + 2]:
				tool.add_index(corner)
	var bed := Build.mesh(self, tool.commit(), Vector3.ZERO, _look(2))
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wide := [2.7, 3.6, 4.8, 5.1, 6.9, 4.2]
	var heads := []
	for i in 100 + 26:
		var kind := _dice.randi_range(0, 5)
		var size := _dice.randf_range(0.7, 1.15)
		var x := middle.x + _dice.randf_range(-85, 85)
		var z := middle.z + _dice.randf_range(-82, 82)
		if i >= 100:
			# A row of them right beside the tube, where you see them best.
			var by: Vector3 = _tube.at((i - 100) * 9.0 + 5.0, (1.0 if i % 2 else -1.0) * _dice.randf_range(7.5, 12.0))
			x = by.x
			z = by.z
			kind = [0, 1, 5][_dice.randi_range(0, 2)]
		var room := float(wide[kind]) * size
		if _gap(x, z) < room + 3.4 or heads.any(func(other: Vector3) -> bool: return Vector2(other.x - x, other.z - z).length() < room + other.y):
			continue
		heads.append(Vector3(x, room * 0.7, z))
		var place: Array[Transform3D] = [_place(Vector3(x, _ground(x, z), z), Vector3.ONE * size, Basis(Vector3.UP, _dice.randf() * TAU))]
		var near := _many(_model("head-%d" % kind), place, _look(0), false)
		var far := _many(_model("head-%d-far" % kind), place, _look(0), false)
		# The simple one is good enough for the shadow, and much less work.
		var shade := _many(_model("head-%d-far" % kind), place, _look(0))
		if near and far and shade:
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			_until(shade, 28.0)
			_until(near, 28.0)
			_until(far, 0.0, 28.0)
			_heads.append([near, far])
			_unseen.append(shade)
	for kind in 6:
		_sprinkle("coral-%d" % kind, 16, 4.6, 0.7, 1.5, 0.0)
	for kind in 3:
		_sprinkle("rock-%d" % kind, 14, 4.6, 0.3, 1.1, 0.0)
		_sprinkle("kelp-%d" % kind, 20, 7.0, 0.7, 1.05, 1.0)


func _sprinkle(file: String, count: int, clear: float, least: float, most: float, sway: float) -> void:
	var middle := _middle()
	var places: Array[Transform3D] = []
	for i in count:
		var x := middle.x + _dice.randf_range(-80, 80)
		var z := middle.z + _dice.randf_range(-76, 76)
		if _gap(x, z) > clear:
			places.append(_place(Vector3(x, _ground(x, z) - 0.05, z), Vector3.ONE * _dice.randf_range(least, most), Basis(Vector3.UP, _dice.randf() * TAU)))
	_many(_model(file), places, _look(0, Color.WHITE, sway), false)


func _add_wreck() -> void:
	var last: int = _tube._points.size() - 1
	var at: Vector3 = _tube.at(last, 3.0) + _tube.ahead(last) * 29.0
	var way: Vector3 = (_tube._rights[last] + _tube.ahead(last) * 0.35).normalized()
	var turn := Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, deg_to_rad(14.0))
	_many(_model("wreck"), [_place(Vector3(at.x, _ground(at.x, at.z) - 1.2, at.z), Vector3.ONE * 1.75, turn)] as Array[Transform3D], _look(0))


# --- Things that swim --------------------------------------------------------------

func _add_fish() -> void:
	var middle := _middle()
	var schools := 0
	var counts := [34, 9, 22, 46, 10]
	for attempt in 400:
		if schools >= 15:
			break
		var kind := schools % 5
		var ring := Vector2(_dice.randf_range(4.0, 8.0), _dice.randf_range(3.0, 6.0))
		var at := middle + Vector3(_dice.randf_range(-60, 60), 0, _dice.randf_range(-65, 65))
		at.y = _bed() + _dice.randf_range(9.0, 21.0)
		var near := INF
		for i in range(0, _tube._points.size(), 3):
			near = minf(near, at.distance_to(_tube.at(i, 0.0, 3.0)))
		# Close enough to see, but never through the glass.
		if near < maxf(ring.x, ring.y) * 1.3 + 7.5 or near > 24.0:
			continue
		schools += 1
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.use_colors = true
		many.mesh = _model("fish-%d" % kind)
		if many.mesh == null:
			return
		many.instance_count = counts[kind]
		var start := _dice.randf() * TAU
		var pace := _dice.randf_range(0.13, 0.24) * (1.0 if _dice.randf() < 0.5 else -1.0)
		for i in many.instance_count:
			many.set_instance_transform(i, Transform3D.IDENTITY)
			many.set_instance_color(i, Color.WHITE)
			many.set_instance_custom_data(i, Color(start + _dice.randfn(0.0, 0.38), _dice.randf_range(0.75, 1.25), _dice.randfn(0.0, 0.7), pace))
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = _special(FISH, {"ring": ring, "size": [1.0, 0.9, 0.85, 0.9, 1.0][kind]})
		shown.custom_aabb = AABB(Vector3(-11, -4, -11), Vector3(22, 8, 22))
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.position = at
		add_child(shown)


func _clear_meshes(from: Node) -> void:
	for each: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
		each.visible = false


func _add_animals() -> void:
	var cleaner := _gadget("cleaner")
	if cleaner and _model("splash") and _model("splash-brush"):
		_clear_meshes(cleaner)
		Build.mesh(cleaner._body, _model("splash"), Vector3.ZERO, _look(0)).rotation.y = PI
		Build.mesh(cleaner._brush, _model("splash-brush"), Vector3.ZERO, _look(0))
		Build.mesh(cleaner._body, Build.sphere_mesh(0.1), Vector3(0, 1.98, -0.12), Build.material(Color("ff3b30"), 1.4))
		_suds = _bubbles(cleaner._body, Vector3.UP * 0.2, 26, 0.09, 1.3, 1.1, 0.5)
		_suds.direction = Vector3.UP
	var shark := _gadget("shark")
	if shark and _model("shark") and _model("shark-tail"):
		_clear_meshes(shark)
		Build.mesh(shark._body, _model("shark"), Vector3.ZERO, _look(0))
		Build.mesh(shark._tail, _model("shark-tail"), Vector3(0, 0.2, 0), _look(0))
	if _model("turtle") and _model("turtle-flipper"):
		_turtle = Node3D.new()
		add_child(_turtle)
		Build.mesh(_turtle, _model("turtle"), Vector3.ZERO, _look(0))
		for side: float in [1.0, -1.0]:
			var joint := Node3D.new()
			joint.position = Vector3(side * 0.62, 0, -0.5)
			_turtle.add_child(joint)
			var shown := Build.mesh(joint, _model("turtle-flipper"), Vector3.ZERO, _look(0))
			shown.scale.x = side
			_flippers.append(joint)


# --- Bubbles, and the glass going -------------------------------------------------------

func _bubbles(parent: Node, at: Vector3, count: int, size: float, life: float, speed: float, wide: float) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.mesh = Build.sphere_mesh(1.0, 10)
	made.material_override = _special(BUBBLE)
	made.amount = count
	made.lifetime = life
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	made.emission_sphere_radius = wide
	made.direction = Vector3.UP
	made.spread = 9.0
	made.gravity = Vector3.UP * 0.4
	made.initial_velocity_min = speed * 0.7
	made.initial_velocity_max = speed * 1.3
	made.scale_amount_min = size * 0.3
	made.scale_amount_max = size
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.position = at
	parent.add_child(made)
	return made


func _add_bubbles() -> void:
	var middle := _middle()
	for i in 7:
		var x := middle.x + _dice.randf_range(-55, 55)
		var z := middle.z + _dice.randf_range(-60, 60)
		if _gap(x, z) > 6.0:
			_bubbles(self, Vector3(x, _ground(x, z), z), 22, 0.2, 9.0, 1.4, 0.3).preprocess = 9.0
	# These only start once the tube is full.
	for i in range(8, _tube._points.size() - 6, 13):
		var made := _bubbles(self, _tube.at(i, _dice.randf_range(-1.4, 1.4), 0.1), 16, 0.085, 3.6, 1.0, 0.12)
		made.emitting = false
		_inside.append(made)


func _shatter() -> void:
	var middle := (float(_tube._pane[0]) + float(_tube._pane[1])) / 2.0
	var inward: Vector3 = -_tube._rights[int(middle)] * float(_tube._pane[2])
	var foam := _special(BUBBLE)
	if _tube._spray:
		_tube._spray.material_override = foam
		_tube._spray.scale_amount_min = 0.25
		_tube._spray.scale_amount_max = 1.1
	for puff: MeshInstance3D in _tube._foam:
		puff.scale = Vector3.ONE * 0.001
	for each: CPUParticles3D in [_shards, _foam]:
		each.visible = true
	_shards.restart()
	_bubbles(self, _hole() - inward * 0.4, 60, 0.3, 7.0, 2.0, 1.6)


## Made before it is needed: the first time the graphics card sees something new, it stops
## to think, and that shouldn't be just when the sea comes in.
func _prepare_break() -> void:
	var middle := (float(_tube._pane[0]) + float(_tube._pane[1])) / 2.0
	var inward: Vector3 = -_tube._rights[int(middle)] * float(_tube._pane[2])
	var splinter := PrismMesh.new()
	splinter.size = Vector3(0.4, 0.55, 0.03)
	_shards = _bubbles(self, _hole(), 70, 1.0, 2.6, 7.0, 2.0)
	_shards.mesh = splinter
	_shards.material_override = Build.material(Color(0.8, 1.0, 0.97, 0.55))
	_shards.one_shot = true
	_shards.explosiveness = 0.95
	_shards.direction = inward + _tube.ahead(middle) * 0.4
	_shards.spread = 40.0
	_shards.gravity = Vector3.DOWN * 5.0
	_shards.particle_flag_rotate_y = false
	_shards.angle_min = -180.0
	_shards.angle_max = 180.0
	_shards.scale_amount_min = 0.3
	# White water running down the tube behind the front.
	_foam = _bubbles(self, _hole(), 620, 0.42, 1.0, 3.0, 2.0)
	_foam.mesh = Build.sphere_mesh(1.0, 8)
	# Gone by the time it would fill the picture.
	var froth: StandardMaterial3D = Build.material(Color("f2fdff")).duplicate()
	froth.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	froth.distance_fade_min_distance = 1.5
	froth.distance_fade_max_distance = 6.0
	_foam.material_override = froth
	_foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_foam.gravity = Vector3.DOWN * 5.0
	_foam.spread = 70.0
	_foam.initial_velocity_max = 5.5
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.5))
	fade.add_point(Vector2(0.25, 1))
	fade.add_point(Vector2(1, 0))
	_foam.scale_amount_curve = fade
	for each: CPUParticles3D in [_shards, _foam]:
		each.emitting = false
		each.visible = false


## The middle of the pane.
func _hole() -> Vector3:
	var middle := (float(_tube._pane[0]) + float(_tube._pane[1])) / 2.0
	var line: Array = _tube._road[int(middle)]
	return _tube.at(middle, float(_tube._pane[2]) * (float(line[3]) + float(line[4])), float(line[4]))
