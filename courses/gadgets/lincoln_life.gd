extends Node3D
## What makes Steep Hill feel lived in: smoke from the chimneys, little flags across the top of
## the street, pigeons that take off when a ball comes close, birds round the cathedral's
## towers, and the sound of it all. Only the people touch a ball. Places are under "life" in the
## .ground file next to the course.
## People stand about too, and they are solid. The stag do on the steep part doesn't end well if a
## ball gets the one doing the carrying.

const SOUNDS := "../sounds/"
## Birds that circle by themselves: the shader does all the moving.
const CIRCLING := """
shader_type spatial;
render_mode cull_disabled, unshaded;
void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float beat = sin(TIME * (9.0 + 3.0 * seed) + seed * 40.0) * smoothstep(-0.3, 0.4, sin(TIME * 0.7 + seed * 31.0));
	vec3 at = VERTEX;
	at.y += abs(at.x) * (0.25 + 0.8 * beat);
	float turn = TIME * (0.16 + 0.14 * INSTANCE_CUSTOM.y) + seed * 6.283;
	float wide = (12.0 + 26.0 * INSTANCE_CUSTOM.z) * (1.0 + 0.25 * sin(TIME * 0.21 + seed * 17.0));
	float lean = 0.45;
	at.xy = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * at.xy;
	vec2 way = vec2(cos(turn), sin(turn));
	vec3 place = vec3(way.x * wide, sin(TIME * 0.33 + seed * 23.0) * 5.0 + INSTANCE_CUSTOM.w * 22.0 - 8.0, way.y * wide);
	VERTEX = place + vec3(-way.x * at.x - way.y * at.z, at.y, -way.y * at.x + way.x * at.z);
}
void fragment() {
	ALBEDO = vec3(0.03, 0.035, 0.045);
}
"""
const FLAGS := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.xz += (1.0 - UV.y) * 0.16 * vec2(sin(TIME * 3.1 + at.x * 1.7 + at.z), cos(TIME * 2.6 + at.z * 2.1));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	BACKLIGHT = COLOR.rgb * 0.5;
	ROUGHNESS = 0.9;
}
"""
## The county flag on the pin, St George's over the castle gate and the Union flag on its tower, flying from their left edge.
const BIG_FLAG := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform int kind = 0;
float petal(vec2 p, float wide, float tall) {
	return length(vec2(p.x / wide, p.y / tall)) + 0.55 * abs(p.x) / wide - 1.0;
}
void vertex() {
	float t = TIME * 4.2 - UV.x * 7.0;
	VERTEX.z += UV.x * (0.13 * sin(t) + 0.05 * sin(t * 1.7 + UV.y * 3.0)) * 1.6;
	VERTEX.y -= UV.x * UV.x * 0.16;
	NORMAL = normalize(vec3(-UV.x * 0.75 * cos(t), 0.0, 1.0));
}
void fragment() {
	vec2 p = (UV - 0.5) * vec2(5.0, -3.0);
	float cross_ = min(abs(p.x), abs(p.y));
	vec3 color = vec3(0.86, 0.85, 0.8);
	vec3 red = vec3(0.62, 0.02, 0.03);
	vec3 gold = vec3(0.9, 0.62, 0.04);
	if (kind == 0) {
		color = p.x * p.y < 0.0 ? vec3(0.0, 0.3, 0.09) : vec3(0.005, 0.05, 0.3);
		color = mix(gold, color, step(0.44, cross_));
		color = mix(red, color, step(0.32, cross_));
		vec2 q = vec2(abs(p.x), p.y);
		float lily = petal(q - vec2(0.0, 0.32), 0.2, 0.62);
		vec2 o = q - vec2(0.36, 0.22);
		lily = min(lily, max(abs(length(o * vec2(1.0, 0.8)) - 0.2) / 0.09 - 1.0, -o.y - 0.12 + step(0.0, -o.x) * -1.0));
		lily = min(lily, max(q.x / 0.34, abs(p.y + 0.12) / 0.07) - 1.0);
		lily = min(lily, petal(q - vec2(0.0, -0.36), 0.13, 0.36));
		lily = min(lily, petal(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * (q - vec2(0.2, -0.34)), 0.1, 0.26));
		color = mix(gold, color, step(0.0, lily));
	} else if (kind == 1) {
		color = mix(red, color, step(0.3, cross_));
	} else {
		// How far off the two diagonals, and to which side.
		float a = (p.x * 3.0 - p.y * 5.0) / 5.83;
		float b = (p.x * 3.0 + p.y * 5.0) / 5.83;
		float turn_a = a * sign(p.x);
		float turn_b = -b * sign(p.x);
		vec3 blue = vec3(0.005, 0.03, 0.2);
		color = mix(color, blue, step(0.3, min(abs(a), abs(b))));
		color = mix(color, red, max(step(0.0, turn_a) * step(turn_a, 0.2), step(0.0, turn_b) * step(turn_b, 0.2)));
		color = mix(vec3(0.86, 0.85, 0.8), color, step(0.5, cross_));
		color = mix(red, color, step(0.3, cross_));
	}
	ALBEDO = color;
	BACKLIGHT = color * 0.4;
	ROUGHNESS = 0.9;
}
"""
## Short grass, mown one way and then the other.
const TURF := """
shader_type spatial;
varying vec3 world;
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = world.xz;
	float clear = 1.0 - smoothstep(0.02, 0.09, length(fwidth(p)));
	float mown = smoothstep(0.47, 0.53, abs(fract(p.x * 0.5) - 0.5) * 2.0);
	vec3 grass = mix(vec3(0.1, 0.165, 0.05), vec3(0.15, 0.225, 0.075), mown);
	grass *= 0.86 + 0.28 * smoothly(p * 1.3);
	grass *= mix(1.0, 0.62 + 0.76 * smoothly(p * vec2(34.0, 21.0)), clear);
	ALBEDO = grass;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""
const FLAG_COLORS := [Color("a8242b"), Color("e8e2d2"), Color("24457f"), Color("c9992f"), Color("2f6b47")]
## How close a rolling ball may come to a pigeon, and how long the pigeon stays away.
const SHY := 5.0
const AWAY := 22.0

var _scale := 1.0
var _course: Course
var _pigeons: Array[Dictionary] = []
var _bells: AudioStreamPlayer
var _bells_in := 9.0
var _wings: AudioStreamPlayer3D
var _clock := 0.0
## Only there with a private model: across the road from the two on the stag do.
const BRIDE := {"kind": "stag_bride", "at": [19.375, -19.06, 113.44], "turn": 167.0}
## The two on the stag do: how long since they went over, and their friends.
var _pair: Node3D
var _friends: Node3D
var _over := -1.0
var _said := 0
var _people: Array[Node3D] = []
## Dress the green once every piece is there.
var dresses := false


func _ready() -> void:
	if dresses:
		_dress_green.call_deferred()


func setup(piece: Piece) -> void:
	_course = piece.course
	var file := _course.ground(str(piece.data.get("shapes", "")))
	if file.is_empty() or not file.has("life"):
		return
	_scale = float(file.scale)
	var life: Dictionary = file.life
	for at: Array in life.smoke:
		_smoke(_place(at))
	for ends: Array in life.flags:
		_string_flags(_place(ends[0]), _place(ends[1]))
	for i in life.cathedral.size():
		_circle(_place(life.cathedral[i]), 16 if i == 0 else 9)
	_flock(_course.gadget_folder.path_join("../models/" + str(piece.data.get("things", ""))).simplify_path(), life.pigeons)
	_crowd(_course.gadget_folder.path_join("../models/" + str(piece.data.get("people", ""))).simplify_path(), life.get("people", []))
	if life.has("castle"):
		_hoist(self, _place(life.castle), 1.5 * _scale, 1)
		_hoist(self, _place(life.tower), 1.7 * _scale, 2)
	dresses = true
	quietly(-13.0)
	var wings := _sound("lincoln-wings.ogg", false)
	if wings:
		_wings = AudioStreamPlayer3D.new()
		_wings.stream = wings
		_wings.unit_size = 12.0
		_wings.volume_db = -4.0
		add_child(_wings)


## The bells and the wind in the street. All of it at once is too much, so there are no bells
## over a band, and no wind either unless the band is a long way off.
func quietly(wind: float) -> void:
	var bands: Array = _course.data.get("pieces", []).filter(func(each: Dictionary) -> bool: return each.get("file") == "music.gd")
	if bands.is_empty():
		_bells = _player("lincoln-bells.ogg", -15.0, false)
	if bands.all(func(each: Dictionary) -> bool: return each.get("far", false)):
		_player("lincoln-street.ogg", wind, true)


## Real turf under the cup and a county flag on the pin, once every piece is there.
func _dress_green() -> void:
	for piece: Piece in _course.pieces.values():
		if str(piece.data.type) != "green":
			continue
		for slab: CSGBox3D in piece.find_children("*", "CSGBox3D", true, false):
			slab.material = _shader(TURF)
		for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if each.mesh is BoxMesh:
				each.visible = false
		var cup: Array = piece.data.cup
		_hoist(piece, Vector3(cup[0] + 0.05, piece.size(Vector3.ONE).y + 2.86, cup[1]), 1.15, 0)


static func _hoist(on: Node3D, top: Vector3, tall: float, kind: int) -> void:
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(tall * 5.0 / 3.0, tall)
	cloth.subdivide_width = 14
	cloth.center_offset = Vector3(tall * 5.0 / 6.0, -tall / 2.0, 0)
	var look := _shader(BIG_FLAG)
	look.set_shader_parameter("kind", kind)
	Build.mesh(on, cloth, top, look)


static func _shader(code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = Shader.new()
	made.shader.code = code
	return made


func _place(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2]) * _scale


func _sound(file: String, again: bool) -> AudioStream:
	var path := _course.gadget_folder.path_join(SOUNDS + file).simplify_path()
	if not FileAccess.file_exists(path):
		return null
	var made := AudioStreamOggVorbis.load_from_file(path)
	if made:
		made.loop = again
	return made


func _player(file: String, volume: float, again: bool) -> AudioStreamPlayer:
	var stream := _sound(file, again)
	if stream == null:
		return null
	var made := AudioStreamPlayer.new()
	made.stream = stream
	made.volume_db = volume
	made.autoplay = again
	add_child(made)
	return made


## A thin, slow plume that leans with the wind.
func _smoke(at: Vector3) -> void:
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.width = 64
	puff.height = 64
	puff.gradient = Gradient.new()
	puff.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	puff.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	var look := StandardMaterial3D.new()
	look.albedo_texture = puff
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.vertex_color_use_as_albedo = true
	var square := QuadMesh.new()
	square.size = Vector2.ONE * 1.5
	square.material = look
	var plume := CPUParticles3D.new()
	plume.mesh = square
	plume.amount = 22
	plume.lifetime = 8.0
	plume.preprocess = 8.0
	plume.randomness = 0.4
	plume.direction = Vector3(0.35, 1, -0.15)
	plume.spread = 7.0
	plume.initial_velocity_min = 0.9
	plume.initial_velocity_max = 1.4
	plume.gravity = Vector3(0.13, 0.03, -0.05)
	plume.angle_max = 360.0
	plume.scale_amount_min = 0.7
	plume.scale_amount_max = 1.1
	var grow := Curve.new()
	grow.max_value = 3.0
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 2.7))
	plume.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.08, 1.0])
	fade.colors = PackedColorArray([Color(0.78, 0.78, 0.80, 0.0), Color(0.80, 0.80, 0.82, 0.26), Color(0.90, 0.91, 0.94, 0.0)])
	plume.color_ramp = fade
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plume.position = at
	add_child(plume)


func _string_flags(from: Vector3, to: Vector3) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := maxi(6, roundi(from.distance_to(to) / 0.62))
	var along := (to - from).normalized()
	var points := PackedVector3Array()
	for i in count + 1:
		var t := float(i) / count
		points.append(from.lerp(to, t) - Vector3(0, sin(t * PI) * 0.9, 0))
	for i in count:
		var a := points[i]
		var b := points[i + 1]
		made.set_normal(along.cross(Vector3.UP))
		made.set_color(Color("d8d2c4"))
		made.set_uv(Vector2(0, 1))
		for each: Vector3 in [a, b, b + Vector3(0, 0.025, 0), a, b + Vector3(0, 0.025, 0), a + Vector3(0, 0.025, 0)]:
			made.add_vertex(each)
		made.set_color(FLAG_COLORS[i % FLAG_COLORS.size()])
		made.add_vertex(a.lerp(b, 0.1))
		made.add_vertex(a.lerp(b, 0.9))
		made.set_uv(Vector2(0, 0))
		made.add_vertex(a.lerp(b, 0.5) - Vector3(0, 0.52, 0))
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = FLAGS
	Build.mesh(self, made.commit(), Vector3.ZERO, look)


## Jackdaws round a tower.
func _circle(at: Vector3, count: int) -> void:
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for each: Vector3 in [Vector3(0, 0, -0.35), Vector3(0.75, 0, 0.1), Vector3(0, 0, 0.2), Vector3(0, 0, -0.35), Vector3(-0.75, 0, 0.1), Vector3(0, 0, 0.2), Vector3(0, 0, 0.1), Vector3(0.13, 0, 0.5), Vector3(-0.13, 0, 0.5)]:
		made.add_vertex(each * 1.25)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = made.commit()
	many.instance_count = count
	for i in count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), fposmod(i * 0.37, 1.0), fposmod(i * 0.73, 1.0), fposmod(i * 0.29, 1.0)))
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = CIRCLING
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = look
	shown.position = at
	shown.custom_aabb = AABB(Vector3(-55, -25, -55), Vector3(110, 60, 110))
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


func _flock(path: String, places: Array) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if places.is_empty() or not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return
	var made := document.generate_scene(state)
	var shapes := {}
	for each: MeshInstance3D in made.find_children("pigeon*", "MeshInstance3D", true, false):
		shapes[str(each.name)] = each.mesh
	made.queue_free()
	if not shapes.has("pigeon") or not shapes.has("pigeon_wing"):
		return
	for i in places.size():
		var bird := Node3D.new()
		bird.position = _place(places[i])
		bird.rotation.y = i * 2.4
		bird.scale = Vector3.ONE * _scale * 1.15
		add_child(bird)
		var body := MeshInstance3D.new()
		body.mesh = shapes.pigeon
		bird.add_child(body)
		var wings: Array[Node3D] = []
		for side: float in [1.0, -1.0]:
			var wing := MeshInstance3D.new()
			wing.mesh = shapes.pigeon_wing
			wing.position = Vector3(0.03 * side, 0.165, -0.01)
			if side < 0.0:
				wing.rotation.y = PI
				wing.scale.z = -1.0
			wing.visible = false
			body.add_child(wing)
			wings.append(wing)
		_pigeons.append({"bird": bird, "body": body, "wings": wings, "home": bird.position, "seed": i * 1.37, "gone": -1.0, "way": Vector3.ZERO, "seen": 0.0})


## Everyone in the street. Each is one mesh that carries its own colours.
func _crowd(path: String, people: Array) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if people.is_empty() or not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return
	var made := document.generate_scene(state)
	var own := _private(path.get_base_dir().path_join("private-lincoln-people.glb"))
	if own and own.find_child("stag_bride", true, false) and people.any(func(who: Dictionary) -> bool: return who.kind == "stag_pair"):
		people = people + [BRIDE]
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.roughness = 0.85
	for i in people.size():
		var who: Dictionary = people[i]
		var model := made.find_child(who.kind, true, false) as MeshInstance3D
		if own and own.find_child(who.kind, true, false) is MeshInstance3D:
			model = own.find_child(who.kind, true, false)
		if model == null:
			continue
		var stood := StaticBody3D.new()
		stood.position = _place(who.at)
		stood.rotation.y = deg_to_rad(float(who.turn))
		add_child(stood)
		var shown := MeshInstance3D.new()
		shown.mesh = _recoated(model.mesh, who.coat) if who.has("coat") else model.mesh
		shown.visibility_range_end = 150.0
		shown.material_override = cloth
		shown.scale = Vector3.ONE * _scale
		stood.add_child(shown)
		var size := model.mesh.get_aabb()
		var wide := Vector3(maxf(0.36, size.size.x - 0.35), size.size.y, 0.36)
		Build.collision(stood, Build.box_shape(wide * _scale), Vector3(size.get_center().x, size.size.y / 2.0, 0.0) * _scale)
		match str(who.kind):
			"stag_pair":
				_pair = shown
			"stag_friends", "stag_bride":
				_friends = shown
			_:
				_people.append(shown)
	made.queue_free()
	if own:
		own.queue_free()


## People that only this computer has. Without the file, everyone is as usual.
static func _private(path: String) -> Node:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return null
	return document.generate_scene(state)


## The same person with their red coat in another colour, so nobody meets themselves up the street.
static func _recoated(mesh: Mesh, coat: Array) -> Mesh:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var was := colors[i]
		if was.r > 0.12 and was.r > 3.2 * was.g and was.r > 3.2 * was.b:
			colors[i] = Color(coat[0], coat[1], coat[2]) * (was.r / 0.55)
	arrays[Mesh.ARRAY_COLOR] = colors
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## They go over sideways, and lie there for a while.
func _stag(delta: float, balls: Array) -> void:
	if _pair == null:
		return
	if _over < 0.0:
		for ball: Node in balls:
			var it := ball as Ball
			if it and it.linear_velocity.length() > 2.0 and it.global_position.distance_to(_pair.global_position + Vector3.UP * 0.8) < 2.0:
				_over = 0.0
				_said = 0
		return
	_over += delta
	var fall := clampf(_over / 0.75, 0.0, 1.0)
	var back := smoothstep(13.0, 14.5, _over)
	_pair.rotation.z = 1.42 * (fall * fall + 0.06 * sin(clampf(_over - 0.75, 0.0, 0.5) * TAU) * float(fall >= 1.0)) * (1.0 - back)
	_pair.position.y = 0.28 * _scale * fall * (1.0 - back)
	for line: Array in [[1.3, "I think that's my leg.", _pair, 1.5], [4.0, "Man up.", _friends, 3.3]]:
		if _over > line[0] and _said < (1 if line[2] == _pair else 2):
			_said += 1
			if line[2]:
				_say(line[2].get_parent(), line[1], line[3])
	if _over > 15.0:
		_over = -1.0
		_pair.rotation.z = 0.0
		_pair.position.y = 0.0


func _say(who: Node3D, text: String, high: float) -> void:
	var words := Label3D.new()
	words.text = text
	words.font_size = 64
	words.outline_size = 18
	words.pixel_size = 0.0075
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3(0, high, 0)
	who.add_child(words)
	var gone := words.create_tween()
	gone.tween_interval(2.6)
	gone.tween_property(words, "modulate:a", 0.0, 0.4)
	gone.parallel().tween_property(words, "outline_modulate:a", 0.0, 0.4)
	gone.tween_callback(words.queue_free)


func _process(delta: float) -> void:
	_clock += delta
	for i in _people.size():
		# Nobody stands quite still.
		_people[i].rotation = Vector3(sin(_clock * 0.9 + i * 2.1) * 0.012, sin(_clock * 0.37 + i * 1.3) * 0.03, sin(_clock * 0.6 + i * 4.7) * 0.012)
	_bells_in -= delta
	if _bells and _bells_in < 0.0:
		_bells_in = randf_range(150.0, 260.0)
		_bells.play()
	var balls := get_tree().get_nodes_in_group("balls")
	_stag(delta, balls)
	for each in _pigeons:
		if each.gone < 0.0:
			_peck(each, delta, balls)
		else:
			_fly(each, delta)


## Little walks and a lot of pecking.
func _peck(each: Dictionary, delta: float, balls: Array) -> void:
	var bird: Node3D = each.bird
	var t: float = _clock + each.seed
	var step := fposmod(t, 5.0 + fposmod(each.seed, 2.0))
	var body: Node3D = each.body
	if step < 1.3:
		bird.rotation.y += sin(floorf(t / 5.0) * 7.3 + each.seed) * delta * 0.9
		var next := bird.position + bird.global_basis.z.normalized() * delta * 0.45
		if next.distance_to(each.home) < 1.6:
			bird.position.x = next.x
			bird.position.z = next.z
		body.rotation.x = 0.06 * sin(t * 16.0)
	else:
		body.rotation.x = 0.75 * maxf(0.0, sin(t * 7.0)) * float(sin(t * 1.3 + each.seed) > 0.1)
	for ball: Node in balls:
		var it := ball as Ball
		if it and it.linear_velocity.length() > 1.0 and it.global_position.distance_to(bird.global_position) < SHY:
			_startle(each, it.global_position)
			return


func _startle(from: Dictionary, ball: Vector3) -> void:
	for each in _pigeons:
		if each.gone < 0.0 and each.bird.position.distance_to(from.bird.position) < 6.0:
			var way: Vector3 = each.bird.global_position - ball
			way.y = 0.0
			each.way = (way.normalized() + Vector3(sin(each.seed * 5.0), 0, cos(each.seed * 3.0)) * 0.5).normalized()
			each.gone = 0.0
			each.body.rotation.x = -0.35
			for wing: Node3D in each.wings:
				wing.visible = true
	if _wings and not _wings.playing:
		_wings.global_position = from.bird.global_position
		_wings.play()


func _fly(each: Dictionary, delta: float) -> void:
	each.gone += delta
	var bird: Node3D = each.bird
	var gone: float = each.gone
	if gone < 7.0:
		var fast := minf(gone * 7.0, 11.0)
		bird.position += (each.way * fast + Vector3.UP * lerpf(5.5, 2.0, minf(gone / 4.0, 1.0))) * delta
		bird.rotation.y = lerp_angle(bird.rotation.y, atan2(each.way.x, each.way.z), minf(1.0, delta * 6.0))
		var beat := sin(gone * 48.0 + each.seed) * 0.95 + 0.2
		each.wings[0].rotation.z = beat
		each.wings[1].rotation.z = beat if each.wings[1].scale.z > 0.0 else -beat
	elif gone < AWAY:
		bird.visible = false
	else:
		bird.position = each.home
		bird.visible = true
		each.gone = -1.0
		each.body.rotation.x = 0.0
		for wing: Node3D in each.wings:
			wing.visible = false
