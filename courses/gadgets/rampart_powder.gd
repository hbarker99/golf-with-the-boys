extends Node3D
## What the barrels on the castle wall look like, and what they look like going off: gunpowder barrels from
## models/lincoln-walls.glb, a flash, a ball of fire, sparks, white powder smoke that hangs about in the moonlight,
## smoking staves and a scorched patch that stays. How they throw a ball is still up to rampart_barrels.gd and the
## game's own Crate. It has to come after rampart_night.gd in the hole.

const POOL := 9
const MOST_STAVES := 200
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
## How a barrel turns to show its name to somebody on the tee.
const FACES := 0.0
const FIRE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
uniform float age = 9.0;
uniform float seed = 0.0;
varying vec2 at;
SPECKLED
void vertex() {
	at = UV * 2.0 - 1.0;
	float big = 1.2 + 5.2 * (1.0 - exp(-age * 11.0));
	vec3 middle = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz + vec3(0.0, age * 2.2, 0.0);
	// It always faces you, and comes forward a little so that the road doesn't cut it.
	vec3 eye = (VIEW_MATRIX * vec4(middle, 1.0)).xyz;
	eye += normalize(-eye) * 1.4;
	POSITION = PROJECTION_MATRIX * vec4(eye + vec3(VERTEX.xy * big, 0.0), 1.0);
}
void fragment() {
	float r = length(at);
	float turn = atan(at.y, at.x);
	float lumps = smoothly(at * 3.0 + seed) * 0.6 + smoothly(at * 7.0 - vec2(0.0, age * 5.0) + seed) * 0.4;
	float hot = 1.0 - smoothstep(0.0, 0.42, age);
	float edge = 0.55 + 0.5 * lumps;
	float fire = (1.0 - smoothstep(edge * 0.55, edge * 0.9, r)) * smoothstep(0.35 + age * 1.6 - 0.5, 0.35 + age * 1.6, lumps + hot * 0.55);
	vec3 color = mix(vec3(1.0, 0.20, 0.03), vec3(1.0, 0.75, 0.32), clamp(hot * 1.3 - r, 0.0, 1.0)) * fire * (0.3 + 1.5 * hot);
	// The very first moment is all white, with spikes.
	float flash = exp(-age * 26.0);
	float spikes = pow(0.5 + 0.5 * sin(turn * 9.0 + seed), 4.0) * 0.5 + 0.5;
	color += vec3(1.0, 0.88, 0.62) * flash * 2.0 * max(1.0 - r / (0.45 + 0.5 * spikes), 0.0);
	ALBEDO = color;
}
"""
const SMOKE := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
varying float seed;
float some(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5); }
SPECKLED
void vertex() {
	seed = float(INSTANCE_ID) * 7.31;
	float big = length(MODEL_MATRIX[0].xyz);
	float turn = seed + TIME * 0.12 * (mod(float(INSTANCE_ID), 2.0) - 0.5);
	vec2 at = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * big;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0) + vec4(at, 0.0, 0.0));
}
void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float thick = 1.0 - length(at) + 0.55 * (smoothly(at * 2.2 + seed) * 0.65 + smoothly(at * 5.0 - seed) * 0.35) - 0.3;
	float soft = smoothstep(0.0, 0.65, thick) * (1.0 - smoothstep(0.75, 1.0, length(at)));
	ALBEDO = COLOR.rgb * (0.75 + 0.35 * smoothly(at * 3.0 + seed + 9.0));
	ALPHA = clamp(COLOR.a * soft, 0.0, 1.0);
}
"""
## Oak with the writing on it, and iron where the colour's alpha says so.
const BARREL := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	bool iron = COLOR.a > 0.5;
	ALBEDO = iron ? vec3(dot(COLOR.rgb, vec3(0.33))) * vec3(0.24, 0.25, 0.28) : COLOR.rgb * texture(picture, UV).rgb;
	ROUGHNESS = iron ? 0.42 : 0.65;
	EMISSION = ALBEDO * vec3(0.05, 0.07, 0.11);
}
"""
const MARK := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
varying float seed;
varying float kind;
float some(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5); }
SPECKLED
void vertex() {
	seed = INSTANCE_CUSTOM.x * 50.0;
	kind = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float turn = atan(at.y, at.x);
	float rays = smoothly(vec2(turn * 5.0 + seed, 1.0)) * 0.5 + smoothly(vec2(turn * 13.0, seed)) * 0.3;
	float burnt = 1.0 - smoothstep(0.18, 0.45 + rays * 0.65, r);
	// Spilt powder is a scatter of grains.
	float grains = step(0.55 + r * 0.42, some(at * 34.0 + seed)) * (1.0 - smoothstep(0.55, 1.0, r)) + (1.0 - smoothstep(0.05, 0.42, r + 0.25 * smoothly(at * 5.0 + seed)));
	ALBEDO = vec3(0.012, 0.011, 0.013);
	ALPHA = kind > 0.5 ? burnt * 0.82 : clamp(grains, 0.0, 1.0) * 0.72;
}
"""

var _course: Course
var _walk: GDScript
var _watch: GDScript
var _parts := {}
var _fires: Array[Dictionary] = []
var _smoke: Array[CPUParticles3D] = []
var _sparks: Array[CPUParticles3D] = []
var _light: OmniLight3D
var _lit := -99.0
var _marks: MultiMesh
var _next := 0
var _scorched := 0
var _echo: AudioStreamPlayer
var _echoed := -99.0
var _staves := 0
## One for each kind of stave, with [the bit, how it is turned] for all that lie about, and how many were drawn last.
var _heaps: Array[MultiMesh] = []
var _lying := []
var _laid := [0, 0]


func setup(piece: Piece) -> void:
	_course = piece.course
	_walk = _course.gadget("rampart_walk.gd")
	_watch = _course.gadget("rampart_watch.gd")
	_parts = _watch.models(_course, "lincoln-walls.glb")
	for i in POOL:
		var paint: ShaderMaterial = _watch.look(FIRE)
		paint.set_shader_parameter("seed", i * 3.7)
		var quad := QuadMesh.new()
		quad.custom_aabb = AABB(Vector3.ONE * -7.0, Vector3.ONE * 14.0)
		var shown := Build.mesh(self, quad, Vector3.ZERO, paint)
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shown.visible = false
		_fires.append({"shown": shown, "since": -99.0})
		_smoke.append(_cloud())
		_sparks.append(_spray())
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.62, 0.28)
	# Until the first bang it reaches everything, so that the loading screen draws all of it in this light once.
	_light.omni_range = 130.0
	_light.position = _walk.spot(_walk.length() / 2.0, 0.0, 5.0)
	_light.visible = false
	add_child(_light)
	_echo = AudioStreamPlayer.new()
	var sound := _course.gadget_folder.path_join("../sounds/lincoln-powder.ogg").simplify_path()
	if FileAccess.file_exists(sound):
		_echo.stream = AudioStreamOggVorbis.load_from_file(sound)
	add_child(_echo)
	_course.boom.connect(func(at: Vector3, explosive: bool) -> void:
		if explosive:
			_course.announce(self, &"bang", [at]))


func _ready() -> void:
	_dress.call_deferred()


func _dress() -> void:
	if not is_inside_tree() or not _course.pieces.has("barrels"):
		return
	var barrels := []
	for part in (_course.pieces.barrels as Piece).get_children():
		# The plain puffs aren't needed any more.
		if part.get("_smoke") is Array:
			for puff: Node in part._smoke:
				puff.queue_free()
			part._smoke.clear()
		for each in part.get_children():
			if each is Crate:
				barrels.append(each)
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_custom_data = true
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * 2.0
	_marks.mesh = sheet
	_marks.instance_count = barrels.size() * 2
	_marks.visible_instance_count = barrels.size()
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = _marks
	shown.material_override = _watch.look(MARK)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.custom_aabb = AABB(Vector3(-150, 20, -262), Vector3(60, 30, 210))
	add_child(shown)
	var oak: ShaderMaterial
	var barrel_mesh: Mesh
	if _parts.has("powder_barrel"):
		oak = _watch.look(BARREL)
		for k in _parts.powder_barrel.get_surface_count():
			var own := _parts.powder_barrel.surface_get_material(k) as BaseMaterial3D
			if own and own.albedo_texture:
				oak.set_shader_parameter("picture", own.albedo_texture)
		barrel_mesh = _watch.melded(_parts.powder_barrel, {"blackpowder": 0.0, "forged": 1.0})
	var i := 0
	for barrel: Crate in barrels:
		var turn := fposmod(i * 2.399, TAU)
		_mark(i, barrel.global_position + Vector3(sin(turn), 0, cos(turn)) * 0.45, 1.25, i, 0.0)
		barrel.broke.connect(_splinter.bind(barrel.get_parent()))
		if oak:
			var first := true
			for shape in barrel.get_children():
				if shape is MeshInstance3D:
					shape.visible = first
					if first:
						shape.mesh = barrel_mesh
						shape.material_override = oak
						# The writing looks back towards the tee, more or less.
						shape.rotation.y = FACES + 0.55 * sin(i * 2.4)
						_watch.shade_for(shape, _shadow())
					first = false
		i += 1
	_scorched = barrels.size()
	for called: String in ["stave_a", "stave_b"]:
		if _parts.has(called):
			_heaps.append(_heap(_parts[called]))


static var _drum: CylinderMesh


static func _shadow() -> Mesh:
	if _drum == null:
		_drum = CylinderMesh.new()
		_drum.top_radius = 0.46
		_drum.bottom_radius = 0.46
		_drum.height = 1.16
		_drum.radial_segments = 12
		_drum.rings = 0
	return _drum


## All the staves of one kind that lie about are drawn in one go, however many there are.
func _heap(stave: Mesh) -> MultiMesh:
	var all := MultiMesh.new()
	all.transform_format = MultiMesh.TRANSFORM_3D
	all.mesh = stave
	all.instance_count = MOST_STAVES
	for i in MOST_STAVES:
		all.set_instance_transform(i, GONE)
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.custom_aabb = AABB(Vector3(-190, 5, -290), Vector3(140, 60, 260))
	add_child(shown)
	_lying.append([])
	return all


## Something flat on the road, which climbs and falls.
func _mark(index: int, at: Vector3, size: float, seed_: float, kind: float) -> void:
	var place: Vector3 = _walk.where(at)
	var along := clampf(place.x, 1.0, _walk.length() - 1.0)
	var way: Vector3 = (_walk.middle(along + 1.0) - _walk.middle(along - 1.0)).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var up := side.cross(way)
	# Never out over the edge.
	size = minf(size, maxf(_walk.half(along) - absf(place.y), 0.3) / 0.8)
	_marks.set_instance_transform(index, Transform3D(Basis(side, up, -way) * Basis(Vector3.UP, seed_ * 1.7).scaled(Vector3(size, 1.0, size)), _walk.spot(along, place.y, 0.0) + up * (0.012 + 0.0006 * index)))
	_marks.set_instance_custom_data(index, Color(fposmod(seed_ * 0.137, 1.0), kind, 0, 0))


func bang(at: Vector3) -> void:
	var i := _next % POOL
	_next += 1
	_fires[i].since = _course.clock
	_fires[i].shown.global_position = at
	_smoke[i].global_position = at
	_smoke[i].restart()
	_sparks[i].global_position = at
	_sparks[i].restart()
	_light.omni_range = 15.0
	_light.global_position = at + Vector3.UP * 1.2
	_lit = _course.clock
	var place: Vector3 = _walk.where(at)
	if _marks and _scorched < _marks.instance_count and absf(place.z) < 2.5 and absf(place.y) < _walk.half(place.x):
		_mark(_scorched, at, 2.3, _scorched, 1.0)
		_scorched += 1
		_marks.visible_instance_count = _scorched
	# One long rumble round the walls for a whole row of them.
	if _echo.stream and (_course.clock - _echoed > 1.4 or _course.clock < _echoed - 0.5):
		_echoed = _course.clock
		_echo.volume_db = -7.0 - 10.0 * _far(at)
		_echo.pitch_scale = 0.94 + 0.12 * fposmod(_next * 0.37, 1.0)
		_echo.play()


func _far(at: Vector3) -> float:
	var camera := get_viewport().get_camera_3d()
	return clampf(camera.global_position.distance_to(at) / 90.0, 0.0, 1.0) if camera else 0.5


## The bits that the game throws about become staves.
func _splinter(_at: Vector3, _explosive: bool, among: Node) -> void:
	if _heaps.is_empty():
		return
	for shard in among.get_children():
		if not shard is RigidBody3D or shard is Crate or shard.has_meta("stave"):
			continue
		shard.set_meta("stave", true)
		var shape := shard.get_child(1) as MeshInstance3D if shard.get_child_count() > 1 else null
		if shape:
			shape.visible = false
			_staves += 1
			var lying: Array = _lying[_staves % _heaps.size()]
			lying.append([shard, Basis.from_euler(Vector3(_staves * 1.3, _staves * 2.1, 0))])
			if lying.size() > MOST_STAVES:
				lying.pop_front()


## Puts each stave where its bit is. Only what still moves, unless one has gone and the rest move up a place.
func _lay_staves() -> void:
	for k in _heaps.size():
		var lying: Array = _lying[k]
		var kept := lying.filter(func(each: Array) -> bool: return is_instance_valid(each[0]) and not each[0].is_queued_for_deletion())
		var all: bool = kept.size() != lying.size() or kept.size() != _laid[k]
		for i in kept.size():
			var shard: RigidBody3D = kept[i][0]
			if all or not shard.sleeping:
				_heaps[k].set_instance_transform(i, shard.global_transform * Transform3D(kept[i][1]))
		if all and kept.is_empty():
			_heaps[k].set_instance_transform(0, GONE)
		# Never none at all, so that they have been drawn once before the first bang.
		_heaps[k].visible_instance_count = maxi(1, kept.size())
		_lying[k] = kept
		_laid[k] = kept.size()


func _process(_delta: float) -> void:
	_lay_staves()
	for fire in _fires:
		var age: float = _course.clock - fire.since
		fire.shown.visible = age > -0.5 and age < 0.62
		if fire.shown.visible:
			fire.shown.material_override.set_shader_parameter("age", maxf(age, 0.0))
	var gone := maxf(_course.clock - _lit, 0.0)
	_light.visible = _course.clock - _lit > -0.5 and gone < 0.6
	_light.light_energy = 9.0 * exp(-gone * 7.0)


func _cloud() -> CPUParticles3D:
	var made := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.6
	quad.material = _watch.look(SMOKE)
	made.mesh = quad
	made.amount = 7
	made.lifetime = 5.5
	made.one_shot = true
	made.explosiveness = 0.9
	made.emitting = false
	made.direction = Vector3.UP
	made.spread = 80.0
	# Off over the town with the wind, and out of the way of the next putt.
	made.gravity = Vector3(0.75, 0.55, 0)
	made.initial_velocity_min = 1.0
	made.initial_velocity_max = 3.6
	made.damping_min = 1.6
	made.damping_max = 2.4
	var grows := Curve.new()
	grows.max_value = 3.0
	grows.add_point(Vector2(0, 0.5))
	grows.add_point(Vector2(0.25, 1.4))
	grows.add_point(Vector2(1, 2.6))
	made.scale_amount_curve = grows
	var fades := Gradient.new()
	fades.offsets = PackedFloat32Array([0.0, 0.07, 0.25, 1.0])
	fades.colors = PackedColorArray([Color(1.0, 0.75, 0.45, 0.35), Color(0.62, 0.50, 0.46, 0.38), Color(0.46, 0.51, 0.63, 0.30), Color(0.36, 0.42, 0.56, 0.0)])
	made.color_ramp = fades
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made


func _spray() -> CPUParticles3D:
	var made := CPUParticles3D.new()
	var bit := BoxMesh.new()
	bit.size = Vector3(0.05, 0.05, 0.05)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.vertex_color_use_as_albedo = true
	bit.material = hot
	made.mesh = bit
	made.amount = 34
	made.lifetime = 1.5
	made.one_shot = true
	made.explosiveness = 1.0
	made.emitting = false
	made.direction = Vector3.UP
	made.spread = 85.0
	made.gravity = Vector3(0.5, -9.0, 0)
	made.initial_velocity_min = 5.0
	made.initial_velocity_max = 15.0
	made.damping_min = 1.0
	made.damping_max = 3.0
	made.scale_amount_min = 0.5
	made.scale_amount_max = 1.6
	var cools := Gradient.new()
	cools.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	cools.colors = PackedColorArray([Color(1.0, 0.92, 0.6), Color(1.0, 0.5, 0.12), Color(0.25, 0.04, 0.01)])
	made.color_ramp = cools
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made
