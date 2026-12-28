extends Node3D
## Everybody who is up on the castle walls at night. The three guards of rampart_guards.gd get proper bodies here, with
## a lantern that swings and an arm for the ball retriever. The rest is only to look at: watchmen who are asleep at
## their posts until something blows up, owls that follow the ball, pigeons that leave when there's a bang, bats, and a
## town that turns its lights on and complains. The figures are in models/lincoln-watch.glb. It has to come after
## rampart_night.gd in the hole.
##
## `asleep` is a list of [along, across, up, turn in degrees], `owls` of [along, side], `pigeons` of [along, side, how many].

## The flame in a guard's hand.
const LAMP := Vector3(0.45, 2.05, -1.6)
const HEARS := 26.0
const AWAKE := 4.5
const LEAVES := 17.0
const AWAY := 16.0
const RESTING := ["I was awake.", "Resting my eyes.", "All quiet.", "Was that the changing of the guard?", "Present.", "I saw nothing."]
const TOWN := ["Some of us have work in the morning.", "Is that the golf again?", "I'm writing to the council.", "Do you mind?", "It's a Tuesday.", "Four hundred years we've lived here.", "Is it the French?", "Turn that off."]
## The models are painted on their corners, and how shiny they are is in the colour's alpha.
const PAINTED := """
shader_type spatial;
uniform float glow = 0.0;
// Where the lantern is, next to this part, and how bright it is.
uniform vec3 lamp = vec3(0.0);
uniform float lamp_on = 0.0;
varying vec3 at;
varying vec3 out_;
void vertex() { at = VERTEX; out_ = NORMAL; }
float some(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void fragment() {
	float gloss = COLOR.a;
	vec3 own = COLOR.rgb;
	// Steel is grey, and brass isn't.
	own = gloss > 0.85 && own.b > own.r ? mix(vec3(dot(own, vec3(0.33))), own, 0.35) * 1.3 : own;
	float cloth = 1.0 - smoothstep(0.25, 0.4, gloss);
	float weave = mix(0.5, some(at * vec3(38.0, 38.0, 38.0)), clamp(1.0 - length(fwidth(at)) * 26.0, 0.0, 1.0));
	ALBEDO = own * (1.0 + cloth * 0.5 * (weave - 0.5));
	ROUGHNESS = 1.0 - gloss * 0.75;
	METALLIC = smoothstep(0.85, 0.92, gloss) * 0.15;
	// Moonlight round the edges.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = (own + 0.02) * vec3(0.24, 0.32, 0.52) * (0.34 + 0.9 * rim) + own * glow;
	vec3 to = lamp - at;
	EMISSION += own * vec3(1.0, 0.76, 0.50) * lamp_on * (0.18 + 0.82 * max(dot(normalize(to), normalize(out_)), 0.0)) * 3.2 / (1.0 + 0.6 * dot(to, to));
}
"""
## The light in the air, which is thickest in the middle and full of dust.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float some(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5); }
SPECKLED
void fragment() {
	float edge = 1.0 - pow(abs(UV.x * 2.0 - 1.0), 3.0);
	float haze = 0.6 + 0.6 * smoothly(world.xz * 0.9 + vec2(TIME * 0.35, TIME * 0.2));
	float fade = pow(1.0 - UV.y, 1.6);
	ALBEDO = vec3(1.0, 0.68, 0.28) * edge * haze * fade * COLOR.r;
}
"""
const BATS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	vec3 at = VERTEX;
	at.y += abs(at.x) * 0.9 * sin(TIME * (17.0 + 5.0 * seed) + seed * 40.0);
	float turn = TIME * (0.55 + 0.5 * INSTANCE_CUSTOM.y) * (seed > 0.5 ? 1.0 : -1.0) + seed * 6.283;
	float wide = (5.0 + 9.0 * INSTANCE_CUSTOM.z) * (1.0 + 0.35 * sin(TIME * 0.9 + seed * 17.0));
	vec2 way = vec2(cos(turn), sin(turn));
	float face = seed > 0.5 ? 1.0 : -1.0;
	vec3 place = vec3(way.x * wide, 1.6 * sin(TIME * 1.3 + seed * 23.0) + 0.7 * sin(TIME * 3.7 + seed * 9.0), way.y * wide);
	VERTEX = place + vec3(way.x * at.x, at.y, way.y * at.x) + vec3(-way.y, 0.0, way.x) * at.z * face;
}
void fragment() { ALBEDO = vec3(0.006, 0.007, 0.014); }
"""
const WINGS := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	float beat = sin(TIME * 34.0 + float(INSTANCE_ID) * 1.7);
	VERTEX.y += abs(VERTEX.x) * beat * 1.1;
}
void fragment() { ALBEDO = vec3(0.10, 0.12, 0.18); }
"""

## In place of working out four numbers for each dot of a cloud, a stain or a stone: one look at a picture of noise.
const SPECKLED := """uniform sampler2D speckle : filter_linear, repeat_enable;
float smoothly(vec2 p) {
	vec2 c = floor(p);
	return texture(speckle, (c + smoothstep(0.0, 1.0, p - c) + 0.5) / 64.0).r;
}"""

static var _speckle: ImageTexture
static var _read := {}
static var _coarse := {}
static var _melded := {}
static var _shaders := {}
static var _awake_town: Shader

var _course: Course
var _walk: GDScript
var _data := {}
var _parts := {}
var _guards: Node
var _bodies := []
var _asleep := []
var _owls := []
var _flocks := []
var _houses: Array[ShaderMaterial] = []
var _bangs: Array[Vector4] = []
## Whether the town still has lights on because of a bang.
var _glowing := false
var _voice: Label3D
var _voiced := -99.0
var _said := 0


## The meshes of a model file by their names, or nothing at all if it isn't there.
static func models(course: Course, file: String) -> Dictionary:
	var path := course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	if not _read.has(path):
		var found := {}
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var made := document.generate_scene(state)
			for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
				found[str(each.name)] = each.mesh
			made.free()
		_read[path] = found
	return _read[path]


## One surface out of all the materials that `alphas` names, with that number in the colour's alpha, since each surface
## of each thing is another job for the graphics card. Whatever else there is, such as glass, stays as it was.
static func melded(from: Mesh, alphas: Dictionary) -> Mesh:
	if from == null:
		return null
	if _melded.has(from):
		return _melded[from]
	var made := ArrayMesh.new()
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	all[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	all[Mesh.ARRAY_COLOR] = PackedColorArray()
	all[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	all[Mesh.ARRAY_INDEX] = PackedInt32Array()
	var others := []
	for i in from.get_surface_count():
		var lists := from.surface_get_arrays(i)
		var paint := from.surface_get_material(i)
		if paint == null or not alphas.has(paint.resource_name):
			others.append([lists, paint])
			continue
		var first: int = all[Mesh.ARRAY_VERTEX].size()
		var count: int = lists[Mesh.ARRAY_VERTEX].size()
		all[Mesh.ARRAY_VERTEX].append_array(lists[Mesh.ARRAY_VERTEX])
		all[Mesh.ARRAY_NORMAL].append_array(lists[Mesh.ARRAY_NORMAL])
		var places := PackedVector2Array()
		places.resize(count)
		all[Mesh.ARRAY_TEX_UV].append_array(lists[Mesh.ARRAY_TEX_UV] if lists[Mesh.ARRAY_TEX_UV] else places)
		for k in count:
			all[Mesh.ARRAY_COLOR].append(Color(lists[Mesh.ARRAY_COLOR][k] if lists[Mesh.ARRAY_COLOR] else Color.WHITE, alphas[paint.resource_name]))
		for corner: int in lists[Mesh.ARRAY_INDEX] if lists[Mesh.ARRAY_INDEX] else PackedInt32Array(range(count)):
			all[Mesh.ARRAY_INDEX].append(first + corner)
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	for each: Array in others:
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, each[0])
		made.surface_set_material(made.get_surface_count() - 1, each[1])
	_melded[from] = lighter(made)
	return _melded[from]


static func speckle() -> ImageTexture:
	if _speckle == null:
		var dice := RandomNumberGenerator.new()
		dice.seed = 1068
		var dots := PackedByteArray()
		for i in 64 * 64:
			dots.append(dice.randi() % 256)
		_speckle = ImageTexture.create_from_image(Image.create_from_data(64, 64, false, Image.FORMAT_R8, dots))
	return _speckle


## The same mesh, but with simpler versions of itself for when it is far away.
static func lighter(from: Mesh) -> Mesh:
	var made := ImporterMesh.new()
	for i in from.get_surface_count():
		var lists := from.surface_get_arrays(i)
		if lists[Mesh.ARRAY_INDEX] == null:
			return from
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, lists, [], {}, from.surface_get_material(i))
	made.generate_lods(60.0, 25.0, [])
	return made.get_mesh()


## A plain stand-in with about `most` triangles or fewer, for its shadow.
static func coarse(from: Mesh, most: int) -> Mesh:
	if not _coarse.has(from):
		var all := ImporterMesh.new()
		for i in from.get_surface_count():
			all.add_surface(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(i))
		all.generate_lods(60.0, 25.0, [])
		var made := ArrayMesh.new()
		for i in all.get_surface_count():
			var lists := all.get_surface_arrays(i)
			for k in all.get_surface_lod_count(i):
				if lists[Mesh.ARRAY_INDEX].size() > most * 3:
					lists[Mesh.ARRAY_INDEX] = all.get_surface_lod_indices(i, k)
			var bare := []
			bare.resize(Mesh.ARRAY_MAX)
			for each: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
				bare[each] = lists[each]
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bare)
		_coarse[from] = made
	return _coarse[from]


static var _shade: StandardMaterial3D


## Lets the stand-in throw the shadow in place of the thing itself.
static func shade_for(shown: MeshInstance3D, stand_in: Mesh) -> void:
	if _shade == null:
		_shade = StandardMaterial3D.new()
		# A bit smaller than what is seen, so that it doesn't darken it.
		_shade.grow = true
		_shade.grow_amount = -0.04
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var made := MeshInstance3D.new()
	made.mesh = stand_in
	made.material_override = _shade
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shown.add_child(made)


static func look(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code.replace("SPECKLED", SPECKLED)
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	if code.contains("SPECKLED"):
		made.set_shader_parameter("speckle", speckle())
	return made


func setup(piece: Piece) -> void:
	_course = piece.course
	_data = piece.data
	_walk = _course.gadget("rampart_walk.gd")
	_parts = models(_course, "lincoln-watch.glb")
	_course.boom.connect(func(at: Vector3, explosive: bool) -> void:
		if explosive:
			_said += 1
			_course.announce(self, &"wake", [at, _said]))


func _ready() -> void:
	_dress.call_deferred()


func _dress() -> void:
	if not is_inside_tree():
		return
	if not _parts.has("body"):
		_course.problem.emit("models/lincoln-watch.glb is missing, so the guards stay plain")
		return
	if _course.pieces.has("guards"):
		_guards = (_course.pieces.guards as Piece).get_child(0)
		for guard: Dictionary in _guards.get("_all"):
			_guard(guard)
	for each: Array in _data.get("asleep", []):
		_sleeper(each)
	for each: Array in _data.get("owls", []):
		_owl(float(each[0]), float(each[1]))
	for each: Array in _data.get("pigeons", []):
		_flock(float(each[0]), float(each[1]), int(each[2]))
	for each: Array in _data.get("bats", []):
		_bats(Vector3(each[0], each[1], each[2]), int(each[3]))
	_houses_too()
	_voice = Label3D.new()
	_voice.font_size = 64
	_voice.outline_size = 16
	_voice.pixel_size = 0.014
	_voice.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_voice.modulate = Color("ffd9a0")
	_voice.visible = false
	add_child(_voice)
	# Letters take a moment to draw the first time, and that would be in the middle of a bang.
	for size: Vector2i in [Vector2i(64, 16), Vector2i(72, 18)]:
		var words := Label3D.new()
		words.font_size = size.x
		words.outline_size = size.y
		words.text = "".join(TOWN if size.x == 64 else RESTING)
		words.pixel_size = 0.0001
		words.position = _walk.spot(0.0, 0.0, -40.0)
		add_child(words)
		get_tree().create_timer(2.0).timeout.connect(words.queue_free)


func _part(on: Node3D, called: String, at := Vector3.ZERO) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = melded(_parts.get(called), {"wool": 0.22, "burnished": 0.93})
	shown.position = at
	for i in shown.mesh.get_surface_count() if shown.mesh else 0:
		shown.set_surface_override_material(i, _glass() if shown.mesh.surface_get_material(i) else look(PAINTED))
	on.add_child(shown)
	if called in ["owl", "owl_head", "lantern"]:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif shown.mesh:
		shade_for(shown, coarse(shown.mesh, 260))
	return shown


func _guard(guard: Dictionary) -> void:
	var turns: Node3D = guard.turns
	for shape in turns.get_children():
		if shape is MeshInstance3D:
			shape.visible = false
	var body := _part(turns, "body")
	var arm := _part(turns, "lantern_arm")
	var head := _part(turns, "head")
	var free := _part(turns, "free_arm", Vector3(-0.8, 2.45, 0))
	var lit: Array[ShaderMaterial] = []
	for each: MeshInstance3D in [body, arm, head, free]:
		for i in each.get_surface_override_material_count():
			var paint := each.get_surface_override_material(i) as ShaderMaterial
			if paint:
				paint.set_shader_parameter("lamp", LAMP - each.position)
				lit.append(paint)
	var lantern := _lantern(turns, Vector3(0.45, 2.75, -1.6))
	# The plank he stands on becomes a little wooden stage, on struts.
	var foot := turns.get_parent()
	for shape in foot.get_children():
		if shape is MeshInstance3D and shape.mesh is BoxMesh:
			shape.visible = false
	_stage(foot, guard)
	_beam(guard.beam, float(guard.reach))
	_bodies.append({"guard": guard, "head": head, "free": free, "lantern": lantern, "lit": lit, "on": -1.0, "seed": float(guard.along)})


func _lantern(on: Node3D, at: Vector3) -> Node3D:
	var hung := Node3D.new()
	hung.position = at
	on.add_child(hung)
	_part(hung, "lantern")
	return hung


static var _pane: StandardMaterial3D


static func _glass() -> StandardMaterial3D:
	if _pane == null:
		_pane = Build.material(Color(1.0, 0.66, 0.26), 2.6)
	return _pane


func _stage(foot: Node3D, guard: Dictionary) -> void:
	var works := _course.gadget("rampart_works.gd")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(_walk.TIMBER)
	tool.set_uv(Vector2(guard.side * 7.0, 0))
	tool.set_uv2(Vector2.ZERO)
	var way: Vector3 = _walk.ahead(guard.along)
	var frame := Basis(way.cross(Vector3.UP) * guard.side, Vector3.UP, -way * guard.side)
	for i in 6:
		works._box(tool, Transform3D(frame, frame * Vector3(-1.08 + i * 0.43, -0.09, 0)), Vector3(0.40, 0.18, 2.7), 0.03, 0.0, null, [guard.side * 7.0, 0.8, 1.0 + i])
	for z: float in [-1.0, 1.0]:
		works._box(tool, Transform3D(frame, frame * Vector3(0, -0.32, z)), Vector3(2.5, 0.28, 0.28), 0.03, 0.0, null, [guard.side * 7.0, 0.8, 2.0])
		works._box(tool, Transform3D(frame * Basis(Vector3.BACK, -0.75), frame * Vector3(0.15, -1.35, z)), Vector3(0.22, 2.7, 0.22), 0.03, 0.0, null, [guard.side * 7.0, 0.8, 3.0])
		works._box(tool, Transform3D(frame, frame * Vector3(1.2, 0.5, z * 1.25)), Vector3(0.18, 1.1, 0.18), 0.03, 0.0, null, [guard.side * 7.0, 0.8, 4.0])
	works._box(tool, Transform3D(frame, frame * Vector3(1.2, 1.02, 0)), Vector3(0.14, 0.14, 2.9), 0.03, 0.0, null, [guard.side * 7.0, 0.8, 5.0])
	works._grain = {}
	tool.generate_normals()
	for part in (_course.pieces.walk as Piece).get_children() if _course.pieces.has("walk") else []:
		if part.get("paint") is ShaderMaterial:
			Build.mesh(foot, tool.commit(), Vector3.ZERO, part.paint)


## Three sheets, one above the other, so that there is light to see from any side.
func _beam(beam: MeshInstance3D, reach: float) -> void:
	var wide: float = _course.gadget("rampart_guards.gd").WIDE
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := Vector3(0.30, 1.45, -1.05)
	for sheet: Array in [[1.35, 0.30], [0.85, 0.24], [0.35, 0.20]]:
		tool.set_color(Color(sheet[1], 0, 0))
		var steps := 8
		var rows := 5
		var corner := func(i: int, k: int) -> void:
			var a := lerpf(-wide, wide, float(i) / steps)
			var part := float(k) / rows
			tool.set_uv(Vector2(float(i) / steps, part))
			tool.add_vertex(from.lerp(Vector3(sin(a) * reach, sheet[0], -cos(a) * reach), part))
		for i in steps:
			for k in rows:
				for each: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					corner.call(i + each[0], k + each[1])
	beam.mesh = tool.commit()
	beam.material_override = look(BEAM)


func _sleeper(from: Array) -> void:
	var along := float(from[0])
	var on := Node3D.new()
	on.position = _walk.spot(along, from[1], from[2])
	var way: Vector3 = _walk.ahead(along)
	on.rotation.y = atan2(-way.x, -way.z) + deg_to_rad(from[3])
	on.scale = Vector3.ONE * float(_guards.SIZE if _guards else 0.68)
	add_child(on)
	_part(on, "body")
	_part(on, "sleeper_arms")
	var words := Label3D.new()
	words.font_size = 72
	words.outline_size = 18
	words.pixel_size = 0.0095
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = on.position + Vector3.UP * 4.1
	words.visible = false
	add_child(words)
	var snore := Label3D.new()
	snore.text = "z"
	snore.font_size = 60
	snore.outline_size = 12
	snore.pixel_size = 0.008
	snore.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(snore)
	_asleep.append({"on": on, "awake": _part(on, "head"), "nods": _part(on, "head_asleep"), "words": words, "snore": snore, "woke": -99.0, "seed": along})


func _owl(along: float, side: float) -> void:
	var up: float = _walk.PARAPET + _walk.MERLON.y + 0.06 if side < 0.0 else 1.4
	# On the top of the nearest merlon, or of the nearest post.
	along = 1.2 + roundf((along - 1.2) / _walk.EVERY) * _walk.EVERY if side < 0.0 else 1.3 + roundf((along - 1.3) / 2.6) * 2.6
	var on := Node3D.new()
	on.position = _walk.spot(along, side * (_walk.half(along) + 0.66), up)
	on.scale = Vector3.ONE * 1.15
	add_child(on)
	var way: Vector3 = _walk.ahead(along)
	var body := _part(on, "owl")
	body.rotation.y = atan2(-way.x, -way.z) + side * PI * 0.35
	_owls.append({"head": _part(on, "owl_head", Vector3.UP * 0.41), "seed": along})


func _flock(along: float, side: float, count: int) -> void:
	var birds := MultiMesh.new()
	birds.transform_format = MultiMesh.TRANSFORM_3D
	birds.mesh = melded(_parts.get("pigeon"), {"wool": 0.25})
	birds.instance_count = count
	var wings := MultiMesh.new()
	wings.transform_format = MultiMesh.TRANSFORM_3D
	wings.mesh = _wing(0.42, 0.24)
	wings.instance_count = count
	var homes := []
	for i in count:
		var a: float = 1.2 + roundf((along - 1.2) / _walk.EVERY) * _walk.EVERY + (i - (count - 1) / 2.0) * 0.42
		var place: Vector3 = _walk.spot(a, side * (_walk.half(a) + (0.62 if side < 0.0 else 0.24)), _walk.PARAPET + _walk.MERLON.y + 0.05 if side < 0.0 else _walk.KERB)
		homes.append([place, i * 2.3 + along])
	var middle: Vector3 = homes[0][0]
	var shown: Array[MultiMeshInstance3D] = []
	for each: Array in [[birds, look(PAINTED)], [wings, look(WINGS)]]:
		var made := MultiMeshInstance3D.new()
		made.multimesh = each[0]
		made.material_override = each[1]
		made.custom_aabb = AABB(middle - Vector3.ONE * 45.0, Vector3.ONE * 90.0)
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(made)
		shown.append(made)
	shown[1].visible = false
	var flock := {"birds": birds, "wings": wings, "shown": shown, "homes": homes, "middle": middle, "left": -99.0, "flying": true}
	_flocks.append(flock)
	_fly(flock)


static func _wing(wide: float, deep: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for corner: Vector3 in [Vector3(0, 0.0, -deep * 0.4), Vector3(side * wide * 0.5, 0.0, -deep * 0.7), Vector3(0, 0.0, deep * 0.5), Vector3(side * wide * 0.5, 0, -deep * 0.7), Vector3(side * wide, 0.0, deep * 0.1), Vector3(0, 0.0, deep * 0.5)]:
			tool.add_vertex(corner)
	return tool.commit()


func _bats(at: Vector3, count: int) -> void:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.use_custom_data = true
	all.mesh = _wing(0.55, 0.4)
	all.instance_count = count
	for i in count:
		all.set_instance_transform(i, Transform3D())
		all.set_instance_custom_data(i, Color(fposmod(i * 0.618, 1.0), fposmod(i * 0.371, 1.0), fposmod(i * 0.77, 1.0), 0))
	var made := MultiMeshInstance3D.new()
	made.multimesh = all
	made.material_override = look(BATS)
	made.position = at
	made.custom_aabb = AABB(Vector3.ONE * -22.0, Vector3.ONE * 44.0)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)


## More of the town's windows light up round a bang, and go out again after a while.
func _houses_too() -> void:
	for view in (_course.pieces.view as Piece).get_children() if _course.pieces.has("view") else []:
		for shape: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
			for i in shape.get_surface_override_material_count():
				var paint := shape.get_surface_override_material(i) as ShaderMaterial
				if paint == null or not paint.shader.code.contains("who > 0.62"):
					continue
				if _awake_town == null:
					_awake_town = Shader.new()
					_awake_town.code = paint.shader.code.replace("who > 0.62", "who > 0.62 - woken(world.xz)").replace("void vertex() {", """uniform vec4 bangs[4];
float woken(vec2 at) {
	float most = 0.0;
	for (int i = 0; i < 4; i++) {
		most = max(most, bangs[i].z * (1.0 - smoothstep(15.0, 75.0, distance(floor(at / 3.4) * 3.4, bangs[i].xy))));
	}
	return most * 0.5;
}
void vertex() {""")
				paint.shader = _awake_town
				_houses.append(paint)
	_gather_town()


## The town and the cathedral are a hundred things with several surfaces each, all of them a long way off. What is
## painted with the same picture becomes one thing. It's a MultiMesh of one, because those are never looked through.
func _gather_town() -> void:
	var groups := {}
	for view in (_course.pieces.view as Piece).get_children() if _course.pieces.has("view") else []:
		for shape: MeshInstance3D in view.find_children("*", "MeshInstance3D", true, false):
			var count := shape.get_surface_override_material_count()
			if shape.material_override or shape.mesh == null or count == 0 or not shape.visible:
				continue
			var mine := []
			for i in count:
				var paint := shape.get_surface_override_material(i) as ShaderMaterial
				if paint and paint.shader.code.contains("uniform sampler2D picture"):
					mine.append([paint.shader, paint.get_shader_parameter("picture"), paint.get_shader_parameter("kind"), paint.get_shader_parameter("tint")])
			if mine.size() < count:
				continue
			shape.visible = false
			for i in count:
				var key: Array = mine[i]
				if not groups.has(key):
					groups[key] = [shape.get_surface_override_material(i), []]
				groups[key][1].append([shape.mesh.surface_get_arrays(i), shape.global_transform])
	_houses.clear()
	for group: Array in groups.values():
		var all := []
		all.resize(Mesh.ARRAY_MAX)
		var places := PackedVector3Array()
		var ways := PackedVector3Array()
		var colors := PackedColorArray()
		var spots := PackedVector2Array()
		var corners := PackedInt32Array()
		for each: Array in group[1]:
			var lists: Array = each[0]
			var at: Transform3D = each[1]
			var first := places.size()
			var count: int = lists[Mesh.ARRAY_VERTEX].size()
			places.append_array(at * (lists[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			ways.append_array(Transform3D(at.basis.orthonormalized()) * (lists[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			if lists[Mesh.ARRAY_COLOR]:
				colors.append_array(lists[Mesh.ARRAY_COLOR])
			else:
				var white := PackedColorArray()
				white.resize(count)
				white.fill(Color.WHITE)
				colors.append_array(white)
			var uv := PackedVector2Array()
			uv.resize(count)
			spots.append_array(lists[Mesh.ARRAY_TEX_UV] if lists[Mesh.ARRAY_TEX_UV] else uv)
			var order: PackedInt32Array = lists[Mesh.ARRAY_INDEX] if lists[Mesh.ARRAY_INDEX] else PackedInt32Array(range(count))
			for k in order.size():
				order[k] += first
			corners.append_array(order)
		all[Mesh.ARRAY_VERTEX] = places
		all[Mesh.ARRAY_NORMAL] = ways
		all[Mesh.ARRAY_COLOR] = colors
		all[Mesh.ARRAY_TEX_UV] = spots
		all[Mesh.ARRAY_INDEX] = corners
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.mesh = made
		one.instance_count = 1
		one.set_instance_transform(0, Transform3D())
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = one
		shown.material_override = group[0]
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shown)
		if group[0].shader == _awake_town:
			_houses.append(group[0])


func wake(at: Vector3, turn: int) -> void:
	var now: float = _course.clock
	_bangs.push_front(Vector4(at.x, at.z, now, 0))
	if _bangs.size() > 4:
		_bangs.pop_back()
	for i in _asleep.size():
		var sleeper: Dictionary = _asleep[i]
		if sleeper.on.position.distance_to(at) < HEARS and now - sleeper.woke > 1.5:
			if now - sleeper.woke > AWAKE:
				sleeper.words.text = RESTING[(turn + i) % RESTING.size()]
			sleeper.woke = now
	for flock: Dictionary in _flocks:
		if flock.middle.distance_to(at) < LEAVES and now - flock.left > AWAY:
			flock.left = now
	# Somebody in the street nearest to it has something to say, but not every time.
	if _voice and now - _voiced > 9.0:
		_voiced = now
		var place: Vector3 = _walk.where(at)
		_voice.text = TOWN[turn % TOWN.size()]
		_voice.position = _walk.spot(minf(place.x + 9.0, _walk.length()), -_walk.half(place.x) - 15.0, 1.2)


func _process(_delta: float) -> void:
	var now: float = _course.clock
	for each: Dictionary in _bodies:
		var guard: Dictionary = each.guard
		var seed_: float = each.seed
		each.lantern.rotation = Vector3(0.10 * sin(now * 2.1 + seed_), 0, 0.13 * sin(now * 1.7 + seed_ * 2.0))
		var on := 1.0 if guard.warm.visible else 0.0
		if on != each.on:
			each.on = on
			for paint: ShaderMaterial in each.lit:
				paint.set_shader_parameter("lamp_on", on)
		each.head.position.y = 0.025 * sin(now * 1.6 + seed_)
		# Up when he has the retriever out, and on his belt when he hasn't.
		var up := 1.0 if guard.pole.visible else 0.0
		each.free.rotation.x = lerpf(each.free.rotation.x, up * 2.3, 0.25)
	for each: Dictionary in _asleep:
		var since: float = now - each.woke
		var up: bool = since > -0.5 and since < AWAKE
		each.awake.visible = up
		each.nods.visible = not up
		each.words.visible = up and since > 0.35
		each.snore.visible = not up
		# He jumps, looks both ways, and nods off again.
		each.awake.position.y = 0.45 * maxf(0.0, sin(minf(since * 9.0, PI))) if up else 0.0
		each.awake.rotation.y = 0.5 * sin(since * 2.6) if up else 0.0
		var breath := fposmod(now * 0.35 + each.seed * 0.37, 1.0)
		each.nods.position = Vector3(0, 0.05 * sin(breath * TAU), 0)
		each.snore.position = each.on.position + Vector3(0.35 * sin(breath * 5.0), 3.2 + breath * 1.5, 0)
		# In steps, because a label is made again each time its colour changes.
		each.snore.modulate.a = snappedf(sin(breath * PI), 0.2)
		each.snore.outline_modulate.a = each.snore.modulate.a
		each.snore.scale = Vector3.ONE * (0.6 + breath)
	_watch_the_ball(now)
	for flock: Dictionary in _flocks:
		_fly(flock)
	if _houses and _bangs and (absf(now - _bangs[0].z) < 41.0 or _glowing):
		_glowing = absf(now - _bangs[0].z) < 41.0
		var shown := PackedVector4Array()
		for bang in _bangs:
			var since := now - bang.z
			shown.append(Vector4(bang.x, bang.y, smoothstep(0.4, 2.2, since) * (1.0 - smoothstep(22.0, 40.0, since)) if since > 0.0 else 0.0, 0))
		shown.resize(4)
		for paint in _houses:
			paint.set_shader_parameter("bangs", shown)
	if _voice:
		_voice.visible = now - _voiced > 1.2 and now - _voiced < 5.0


func _watch_the_ball(now: float) -> void:
	if _owls.is_empty():
		return
	var ball: Node3D
	for each: Ball in get_tree().get_nodes_in_group("balls"):
		if each.visible and (ball == null or not each.sleeping):
			ball = each
	for owl: Dictionary in _owls:
		var head: Node3D = owl.head
		if ball and head.global_position.distance_to(ball.global_position) < 45.0 and head.global_position.distance_to(ball.global_position) > 0.5:
			var off := ball.global_position - head.global_position
			# In jerks, as they do.
			var want := snappedf(atan2(-off.x, -off.z), 0.3)
			head.rotation.y = lerp_angle(head.rotation.y, want, 0.3)
		else:
			head.rotation.y = lerp_angle(head.rotation.y, snappedf(sin(now * 0.3 + owl.seed) * 2.4, 0.8), 0.15)


## Up, once round over the roofs, and home again.
func _fly(flock: Dictionary) -> void:
	var since: float = _course.clock - flock.left
	var up := since > 0.0 and since < AWAY
	if not up and not flock.flying:
		return
	flock.flying = up
	flock.shown[1].visible = up
	for i in flock.homes.size():
		var home: Vector3 = flock.homes[i][0]
		var seed_: float = flock.homes[i][1]
		var at := home
		var way := Vector3(sin(seed_), 0, cos(seed_))
		if up:
			at = _path(home, seed_, since)
			way = _path(home, seed_, since + 0.1) - at
			way.y *= 0.3
		var turned := Basis.looking_at(way.normalized() if way.length() > 0.001 else Vector3.FORWARD)
		flock.birds.set_instance_transform(i, Transform3D(turned.scaled_local(Vector3.ONE * 1.25), at))
		flock.wings.set_instance_transform(i, Transform3D(turned.scaled_local(Vector3.ONE * 1.25), at + Vector3.UP * 0.24))


static func _path(home: Vector3, seed_: float, since: float) -> Vector3:
	var part := clampf((since - 0.12 * fposmod(seed_, 3.0)) / (AWAY - 0.5), 0.0, 1.0)
	var out := sin(part * PI)
	var turn := part * TAU + seed_ * 0.15
	return home + Vector3(12.0 + 13.0 * cos(turn + PI), 0, 15.0 * sin(turn)) * smoothstep(0.0, 1.0, out) + Vector3.UP * (9.0 * out + 1.1 * sin(since * 2.3 + seed_) * out)
