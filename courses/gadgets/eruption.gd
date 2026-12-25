extends Node3D
## How the lava world ends. The last ball drops into his goblet, the dragon opens both
## eyes and roars, and the volcano goes off. Everyone comes out of the top on a jet of
## lava of their own, and the jets are the podium: fewest shots goes highest. The eternal
## putter has come up on what is left of his green, to give last place a certificate.
##
## It comes after the last hole of a round, before the final scores. Playing alone there
## are no scores, and it is only a volcano going off. It needs the pieces `green`,
## `dragon` and `road` of the lair.

signal arrived

const EYES := 0.9
const RISE := 1.9
const ROAR := 2.9
const FLOOD := 4.3
const FLASH := 6.2
## From here on it is outside, and these count from FLASH.
const BLOW := 0.9
const SORT := 3.0
const EACH := 0.55
const OVER := 8.6

## Outside is far up in the sky, where the lair isn't in the picture.
const PEAK := Vector3(0, 760, 0)
const MOUTH := 9.0
const HIGH := 25.0
const LOW := 8.5
const HOT := Color("ff8a2a")
const ROCK := Color("5d4152")
const GOLD := Color("ffc23a")

const SKY := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying vec3 way;
float hash1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { way = normalize(VERTEX); }
void fragment() {
	vec3 to = normalize(way);
	float t = clamp(to.y * 1.5 + 0.12, 0.0, 1.0);
	vec3 low = vec3(0.93, 0.36, 0.2);
	vec3 middle = vec3(0.45, 0.12, 0.34);
	vec3 top = vec3(0.1, 0.04, 0.22);
	vec3 made = t < 0.4 ? mix(low, middle, t / 0.4) : mix(middle, top, (t - 0.4) / 0.6);
	vec2 p = vec2(atan(to.x, to.z) * 60.0, to.y * 75.0);
	vec2 f = abs(fract(p) - 0.5);
	if (to.y > 0.18 && hash1(floor(p)) > 0.98 && max(f.x, f.y) < 0.16) { made += vec3(0.5); }
	ALBEDO = made;
}
"""

var to := ""

var _course: Course
var _kit: RefCounted
var _bones: RefCounted
var _aboard: Array[Color] = []
## From the round, if there is one. Best first.
var _scores: Array = []
var _camera: Camera3D
var _time := 0.0
var _hole := Vector3.ZERO
var _him: Node3D
## Where he usually holds his head up.
var _mouth := Vector3.ZERO
var _lava: MeshInstance3D
var _spouts: Array[MeshInstance3D] = []
## One for everyone: what they ride on, how high they end up, and when they stop.
var _jets: Array[Dictionary] = []
var _set: Node3D
var _flyer: Node3D
var _wings: Array[Node3D] = []
var _bits: CPUParticles3D
var _plume: CPUParticles3D
var _ledge: Node3D
var _hands: Array[Node3D] = []
var _roared := false
var _blown := false
var _crowned := false
var _done := false


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("ride_kit.gd").new()
	_bones = _course.gadget("bones.gd").new()
	add_to_group("ride")
	set_process(false)


func _ready() -> void:
	var game := _course.get_parent() as Sandbox
	if game:
		# The round tells everyone how it went just before this leaves.
		game.hole_finished.connect(func(record: Dictionary) -> void: _scores = record.get("players", []))


func board(color: Color, _from: Vector3) -> void:
	_aboard.append(color)


## The sky outside, which only turns up in this ride. Kept, so that it is the same one.
func looks_later() -> Array[Material]:
	return [_outside_paint()] as Array[Material]


static var _outside: ShaderMaterial


static func _outside_paint() -> ShaderMaterial:
	if _outside == null:
		_outside = ShaderMaterial.new()
		_outside.shader = Shader.new()
		_outside.shader.code = SKY
	return _outside


func leave(camera: Camera3D) -> void:
	_camera = camera
	_time = 0.0
	var green: Piece = _course.pieces.get("green")
	var dragon: Piece = _course.pieces.get("dragon")
	if green == null or dragon == null or dragon.get_child_count() == 0:
		arrived.emit()
		return
	_kit.start(_course)
	_hole = _kit.cup(green)
	_him = dragon.get_child(0)
	_mouth = _him._mouth
	var way := (_him._head_at - _hole as Vector3).slide(Vector3.UP).normalized()
	_him._mouth = _hole + way * 7.0 + Vector3.UP * 5.2
	# He is only acting now. He mustn't burn anybody after the last putt.
	_him.process_mode = Node.PROCESS_MODE_DISABLED
	_roared = false
	_blown = false
	_crowned = false
	_done = false
	_build_flood()
	_build_outside()
	set_process(true)
	_process(0.0)


## Skipped, or over: it all goes back, so that it can go off again for someone on their own.
func _clear_up() -> void:
	set_process(false)
	_aboard.clear()
	_scores = []
	_jets.clear()
	_spouts.clear()
	_wings.clear()
	_hands.clear()
	_kit = _course.gadget("ride_kit.gd").new()
	for each in get_children():
		each.queue_free()
	if is_instance_valid(_him):
		_him._mouth = _mouth
		_him._go(_him.Doing.ASLEEP)
		_him.process_mode = Node.PROCESS_MODE_INHERIT


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera) or not _camera.current:
		_clear_up()
		return
	if _time < FLASH:
		_wake()
		_flood()
		_film_inside()
	else:
		var now := _time - FLASH
		_blow(now)
		_fly_past(now)
		_present(now)
		_film_outside(now)
		if now >= OVER and not _done:
			_done = true
			arrived.emit()
	var white := smoothstep(FLASH - 0.45, FLASH - 0.05, _time) * (1.0 - smoothstep(FLASH + 0.05, FLASH + 0.6, _time))
	_kit.veil(self, _camera, Color("ffd890"), white)


# Inside

func _wake() -> void:
	var doing: int = _him.Doing.ASLEEP
	var since := 0.0
	if _time >= RISE:
		doing = _him.Doing.RISING
		since = minf(_time - RISE, 1.4)
	_him._doing = doing
	_him._for = since
	_him._noise = 0.6 if _time >= EYES else 0.0
	_him._hush = 1.0
	_him._show_state()
	_him._pose()
	_him._say("clink" if _time < EYES else ("..." if _time < ROAR else "FORE!"))
	_him._says.visible = _time < RISE or _time > ROAR
	if _time >= ROAR and not _roared:
		_roared = true
		_course.boom.emit(_him._head.global_position, true)
	if _time > ROAR:
		# A roar right in your face.
		var much := smoothstep(ROAR, ROAR + 0.2, _time)
		var head: Node3D = _him._head
		var nape: Vector3 = _him._neck[-1].global_position
		var way := (_camera.global_position - nape).normalized()
		var size: float = _him.SIZE * (1.0 + 0.15 * much)
		head.global_transform = Transform3D(Basis.looking_at(way + _kit.shake(_time, 0.02), Vector3.UP) * Basis.from_scale(Vector3.ONE * size), nape + way * (4.0 * size + 1.2 * much))
		_him._says.position = head.position + Vector3.UP * 7.6 + _kit.shake(_time, 0.12)


func _build_flood() -> void:
	_lava = Build.mesh(self, Build.cylinder_mesh(53.0, 0.02), Vector3.DOWN * 5.0, Hazards.Lava.look())
	_lava.visible = false
	for i in 9:
		var pipe := Build.cylinder_mesh(1.6, 34.0, 1.1)
		# Upside down, so that it runs up instead of down.
		_spouts.append(_bones.mesh(self, pipe, Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO), HOT, "flow"))
		_spouts[i].visible = false


func _flood() -> void:
	var up := clampf((_time - FLOOD + 0.4) / (FLASH - FLOOD + 0.4), 0.0, 1.0)
	_lava.visible = up > 0.0
	_lava.position.y = lerpf(-0.6, 15.0, up * up)
	for i in _spouts.size():
		var tall := smoothstep(0.0, 0.5, _time - FLOOD - 0.12 * i)
		_spouts[i].visible = tall > 0.0
		_spouts[i].position = Vector3(cos(i * 2.4) * (12.0 + 3.6 * i), -17.0 + 36.0 * tall + sin(_time * 6.0 + i), sin(i * 2.4) * (12.0 + 3.0 * i))


func _film_inside() -> void:
	var nose: Vector3 = _him._head_at
	var side := (_hole - nose).slide(Vector3.UP).normalized()
	var from: Vector3
	var look: Vector3
	var shake := 0.0
	if _time < FLOOD:
		# Over the goblet, looking up at him.
		var back := smoothstep(RISE, ROAR, _time)
		from = _hole + side * lerpf(2.4, 5.0, back) + Vector3.UP * lerpf(1.7, 2.4, back) + side.cross(Vector3.UP) * 1.6
		look = (nose + Vector3.UP * 1.0).lerp(_him._head.global_position + Vector3.UP * 1.0, back)
		shake = 0.05 * smoothstep(RISE, RISE + 0.3, _time) + 0.35 * smoothstep(ROAR, ROAR + 0.15, _time)
	else:
		# High up in the hall, and away through the hole in the roof.
		var up := smoothstep(FLOOD, FLASH + 0.3, _time)
		from = Vector3(-26, 19, 22).lerp(Vector3(4, 41, -2), up * up)
		look = Vector3(8, 6, -8)
		shake = 0.3 + 0.4 * up
	_camera.fov = lerpf(65.0, 72.0, smoothstep(ROAR, ROAR + 0.3, _time))
	_camera.look_at_from_position(from + _kit.shake(_time, shake), look, Vector3.UP if absf((look - from).normalized().y) < 0.97 else Vector3.FORWARD)


# Outside

func _build_outside() -> void:
	_set = Node3D.new()
	add_child(_set)
	_set.global_position = PEAK
	var dome := Build.sphere_mesh(420.0, 24)
	var sky := Build.mesh(_set, dome, Vector3.ZERO, _outside_paint())
	sky.set_meta("ps1", "keep")
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sun := OmniLight3D.new()
	sun.position = Vector3(-10, 26, 48)
	sun.omni_range = 110.0
	sun.light_energy = 5.0
	sun.light_color = Color("ffc0a0")
	_set.add_child(sun)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 5, 9)
	fire.omni_range = 34.0
	fire.light_energy = 5.0
	fire.light_color = Color("ff8030")
	_set.add_child(fire)
	_cone(Vector3.DOWN * 45.0, 62.0, MOUTH + 1.2, 90.0, ROCK)
	_bones.mesh(_set, Build.cylinder_mesh(MOUTH + 0.3, 0.3), Transform3D(Basis(), Vector3.UP * 0.02), HOT, "glow")
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var basalt: RefCounted = _course.gadget("basalt.gd").new()
	basalt.dice.seed = 12
	for i in 34:
		var out := Vector3(cos(i * TAU / 34.0), 0, sin(i * TAU / 34.0))
		# Lower at the front, so that you can see where they come from.
		var tall := dice.randf_range(0.4, 2.4) if out.z > 0.2 else dice.randf_range(1.6, 5.0)
		basalt.column("rim", out * (MOUTH + 2.4) + Vector3.DOWN * 7.0, out * (MOUTH + 0.9) + Vector3.UP * tall, 1.15)
	basalt.finish(_set, _bones, Color("8a7484"))
	for i in 5:
		# Lava running down the outside.
		var turn := 0.35 + i * 0.62
		var out := Vector3(cos(turn), 0, sin(turn))
		_bones.rod(_set, out * (MOUTH + 1.7) + Vector3.UP * 0.6, out * 62.0 + Vector3.DOWN * 89.0, 1.0, HOT, "flow", 2.6)
	for i in 15:
		var turn := PI * 1.06 + i * PI * 0.88 / 14.0
		var tall := dice.randf_range(70.0, 130.0)
		_cone(Vector3(cos(turn), 0, sin(turn)) * dice.randf_range(170.0, 280.0) + Vector3.DOWN * (75.0 - tall / 2.0 + 14.0), tall * 0.75, 3.0, tall, Color("4a2c50"))
	_build_jets()
	_build_flyer()
	if _jets.size() > 1 and _jets.any(func(each: Dictionary) -> bool: return each.place > 1):
		_build_ledge()
	_plume = _spray(170, 2.6, 17.0, 34.0, Build.box_mesh(Vector3.ONE * 0.55), HOT, "glow")
	_plume.emission_sphere_radius = MOUTH * 0.7
	_bits = _spray(90, 3.4, 20.0, 36.0, _bones.coin(0.6, 0.16), GOLD, "metal")


func _cone(at: Vector3, bottom: float, top: float, tall: float, color: Color) -> void:
	var shape := Build.cylinder_mesh(bottom, tall, top)
	shape.radial_segments = 11
	var made: MeshInstance3D = _bones.mesh(_set, shape, Transform3D(Basis(Vector3.UP, at.x), at), color, "rock")
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _spray(count: int, life: float, least: float, most: float, shape: Mesh, color: Color, kind: String) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.emitting = false
	made.amount = count
	made.lifetime = life
	made.explosiveness = 0.25
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	made.emission_sphere_radius = 4.0
	made.direction = Vector3.UP
	made.spread = 24.0
	made.gravity = Vector3.DOWN * 14.0
	made.initial_velocity_min = least
	made.initial_velocity_max = most
	made.particle_flag_rotate_y = true
	made.angular_velocity_min = -300.0
	made.angular_velocity_max = 300.0
	made.mesh = shape
	made.material_override = Build.material(color, 1.0 if kind == "glow" else 0.0)
	made.set_meta("ps1", kind)
	_set.add_child(made)
	return made


## Everyone who is in the picture, best first: from the scores, or only by the colour of
## their balls when there aren't any.
func _riders() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for each: Dictionary in _scores:
		all.append({"color": Color(str(each.color)), "name": str(each.name), "total": int(each.total), "place": int(each.place)})
	if all.is_empty():
		for color in _aboard:
			all.append({"color": color, "name": "", "total": 0, "place": 1})
	return all


func _build_jets() -> void:
	_jets = _riders()
	var count := _jets.size()
	var best := 0
	var worst := 0
	if count:
		best = _jets[0].total
		worst = _jets[-1].total
	# The winner in the middle, and the rest to the left and right of them in turn. Last
	# place is always at the left, next to the certificate.
	var order: Array[int] = []
	for i in range(count - 1, -1, -1):
		if (count - 1 - i) % 2 == 0:
			order.insert(order.size() / 2, i)
		else:
			order.insert((order.size() + 1) / 2, i)
	order.erase(count - 1)
	order.push_front(count - 1)
	var gap := minf(7.0, 40.0 / maxf(1.0, count))
	for i in count:
		var jet := _jets[i]
		var x := (order.find(i) - (count - 1) / 2.0)
		jet.foot = Vector3(x * minf(2.6, 13.0 / count), 0, 0)
		jet.lean = Vector3(x * (gap - minf(2.6, 13.0 / count)) / HIGH, 1, 0).normalized()
		var behind := float(jet.total - best) / maxf(1.0, worst - best)
		jet.high = lerpf(HIGH, LOW, behind) if worst > best else HIGH
		var node := Node3D.new()
		_set.add_child(node)
		jet.node = node
		var wide := minf(1.45, 9.0 / count)
		# Upside down, so that the lava runs up it.
		_bones.mesh(node, Build.cylinder_mesh(wide * 0.8, 40.0, wide * 1.15), Transform3D(Basis(Vector3.RIGHT, PI), Vector3.DOWN * 20.0), HOT, "flow")
		jet.froth = []
		for k in 7:
			jet.froth.append(_bones.ball(node, Vector3.ZERO, wide * 0.62, [Color("ffd860"), HOT, Color("ff5a18")][k % 3], "glow"))
		var size := wide * 1.15
		jet.size = size
		jet.ball = Build.mesh(node, Build.sphere_mesh(size, 18), Vector3.UP * size, Build.material(jet.color, 0.25))
		jet.ball.set_meta("ps1", "keep")
		if jet.name:
			jet.says = Build.label(node, Vector3(0, size, size + 0.4), str(jet.total), 190)
			jet.says.modulate.a = 0.0
			jet.called = Build.label(node, Vector3(0, -2.2 * size, size + 1.2), str(jet.name), 110)
			for each: Label3D in [jet.says, jet.called]:
				each.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				each.visible = false
				each.no_depth_test = true
		if jet.place == 1 and count > 1:
			jet.crown = Node3D.new()
			node.add_child(jet.crown)
			_bones.mesh(jet.crown, Build.cylinder_mesh(size * 0.62, size * 0.4, size * 0.7), Transform3D(), GOLD, "metal")
			for k in 6:
				var out := Vector3(cos(k * TAU / 6.0), 0, sin(k * TAU / 6.0)) * size * 0.62
				_bones.rod(jet.crown, out + Vector3.UP * size * 0.1, out * 1.12 + Vector3.UP * size * 0.75, size * 0.17, GOLD, "metal", 0.02)
			jet.crown.visible = false


## When someone's jet has settled at its own height. The worst go first.
func _settles(i: int) -> float:
	var step := minf(EACH, 2.4 / maxf(1.0, _jets.size()))
	return SORT + step * (_jets.size() - 1 - i)


func _blow(now: float) -> void:
	if now >= BLOW and not _blown:
		_blown = true
		_course.boom.emit(PEAK, true)
		_plume.emitting = true
		_bits.emitting = true
	for i in _jets.size():
		var jet := _jets[i]
		# All together first, and then the jets run out of puff one after another.
		var up := clampf((now - BLOW) / 0.85, 0.0, 1.0)
		var together := HIGH * 0.72
		var high := lerpf(-6.0, together, 1.0 - pow(1.0 - up, 3.0))
		var share := smoothstep(0.0, 0.7, now - _settles(i))
		high = lerpf(high, jet.high, share)
		var wobble := 0.35 * sin(now * 5.0 + i * 2.1) * up
		var node: Node3D = jet.node
		node.position = jet.foot + jet.lean * (high + wobble)
		node.basis = Basis(Quaternion(Vector3.UP, jet.lean))
		node.visible = now >= BLOW - 0.1
		for k in 7:
			var turn := k * TAU / 7.0 + now * 3.0
			jet.froth[k].position = Vector3(cos(turn) * jet.size, 0.35 * sin(now * 11.0 + k * 2.0) - 0.1, sin(turn) * jet.size)
		var hop := 0.0
		if jet.place == 1 and now > _settles(0) + 0.7:
			hop = absf(sin((now - _settles(0)) * 6.0)) * 1.1
		jet.ball.position.y = jet.size + hop
		jet.ball.rotation = Vector3(now * 2.0, now, 0)
		if jet.has("says"):
			jet.called.visible = up >= 1.0
			jet.says.visible = share > 0.0
			jet.says.modulate.a = share
			jet.says.position.y = jet.size + hop
		if jet.has("crown"):
			var on := smoothstep(0.0, 0.5, now - _settles(0) - 0.55)
			jet.crown.visible = on > 0.0
			jet.crown.position.y = jet.size * 1.95 + hop + 7.0 * (1.0 - on) * (1.0 - on)
	if _jets.size() > 1 and not _crowned and now > _settles(0) + 1.0:
		_crowned = true
		_course.whoosh.emit(PEAK)


func _build_flyer() -> void:
	_flyer = Node3D.new()
	_set.add_child(_flyer)
	var body: MeshInstance3D = _kit.model(_flyer, "graveyard-flyer.glb", "scales")
	var head: MeshInstance3D = _kit.model(_flyer, "graveyard-dragon-head.glb", "painted")
	if body == null or head == null:
		return
	head.position = Vector3(0, 1.2, -14.4)
	for side: float in [1.0, -1.0]:
		var wing: MeshInstance3D = _kit.model(_flyer, "graveyard-wing.glb", "scales")
		if wing:
			wing.position = Vector3(side * 1.7, 1.0, -2.2)
			wing.scale.x = side
			_wings.append(wing)


## Out of the volcano behind them, and right across the picture.
func _fly_past(now: float) -> void:
	var t := now - 1.5
	_flyer.visible = t > 0.0
	var turn := 2.9 - t * 0.62
	var place := func(angle: float, when: float) -> Vector3:
		return Vector3(cos(angle) * 42.0, lerpf(2.0, 21.0, smoothstep(0.0, 2.6, when)) + 2.0 * sin(when * 1.4), -30.0 - 17.0 * sin(angle))
	var here: Vector3 = place.call(turn, t)
	var next: Vector3 = place.call(turn - 0.031, t + 0.05)
	_flyer.transform = Transform3D(Basis.looking_at(next - here, Vector3.UP) * Basis(Vector3.BACK, 0.25) * Basis.from_scale(Vector3.ONE), here)
	for i in _wings.size():
		_wings[i].rotation.z = (1.0 if i == 0 else -1.0) * (sin(now * 6.5) * 0.5 + 0.15)


## The eternal putter, on the bit of green that fell in, with something for last place.
func _build_ledge() -> void:
	_ledge = Node3D.new()
	_set.add_child(_ledge)
	var top := Build.cylinder_mesh(3.5, 0.5)
	top.radial_segments = 9
	_bones.mesh(_ledge, top, Transform3D(Basis(), Vector3.DOWN * 0.25), Color("6fae5a"), "mown")
	var under := Build.cylinder_mesh(1.2, 2.6, 3.3)
	under.radial_segments = 9
	_bones.mesh(_ledge, under, Transform3D(Basis(), Vector3.DOWN * 1.8), Color("7d7594"), "stone")
	for side: float in [-1.0, 1.0]:
		_bones.limb(_ledge, Vector3(0.55 * side, 0.1, 0.1), Vector3(0.5 * side, 1.4, 0.25), 0.17)
		_bones.limb(_ledge, Vector3(0.5 * side, 1.4, 0.25), Vector3(0.4 * side, 2.7, 0.0), 0.17)
		_bones.box(_ledge, Vector3(0.55 * side, 0.1, 0.35), Vector3(0.42, 0.2, 1.0), _bones.BONE, "bone")
	_bones.torso(_ledge, Vector3(0, 2.7, 0), Vector3(0, 4.5, 0), Vector3.RIGHT, 0.8)
	var skull: Node3D = _bones.skull(_ledge, Vector3(0, 5.35, 0.1), Vector3.BACK, 0.85)
	_bones.mesh(skull, Build.cylinder_mesh(0.95, 0.42, 0.68), Transform3D(Basis(), Vector3(0, 0.82, 0.1)), Color("b03a4a"), "cloth")
	_bones.box(skull, Vector3(0, 0.68, -0.95), Vector3(1.05, 0.1, 0.75), Color("b03a4a"), "cloth")
	var held := Node3D.new()
	_ledge.add_child(held)
	_hands.append(held)
	_bones.box(held, Vector3.ZERO, Vector3(4.6, 3.0, 0.08), Color("f4ead0"), "plain")
	_bones.box(held, Vector3(0, 0, -0.03), Vector3(4.9, 3.3, 0.06), GOLD.darkened(0.2), "metal")
	_bones.mesh(held, Build.cylinder_mesh(0.34, 0.08), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(1.7, -1.05, 0.07)), Color("c02838"), "cloth")
	var last := _jets.filter(func(each: Dictionary) -> bool: return each.place == _jets[-1].place)
	var names: String = str(last[0].name) if last.size() == 1 else "%s and %s" % [", ".join(last.slice(0, -1).map(func(each: Dictionary) -> String: return each.name)), last[-1].name]
	for line: Array in [["Certificate of attendance", 0.85, 46], [names, 0.05, 74 if names.length() < 12 else 44], ["was there.", -0.75, 40]]:
		var says := Build.label(held, Vector3(0, line[1], 0.07), line[0], line[2])
		says.modulate = Color("3a2430")
		says.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		says.outline_size = 0
		says.pixel_size = 0.008
	for side: float in [-1.0, 1.0]:
		var elbow := Vector3(2.0 * side, 3.1, 0.7)
		_bones.limb(_ledge, Vector3(0.95 * side, 4.3, 0), elbow, 0.14)
		_bones.limb(_ledge, elbow, Vector3(2.35 * side, 2.55, 1.35), 0.14)
	held.position = Vector3(0, 2.5, 1.5)
	held.rotation.x = -0.12


## He comes up beside last place, once that is settled.
func _present(now: float) -> void:
	if _ledge == null or not is_instance_valid(_ledge):
		return
	var jet := _jets[-1]
	var up := smoothstep(0.0, 1.1, now - _settles(_jets.size() - 1) - 0.4)
	var beside: Vector3 = jet.foot + jet.lean * jet.high + Vector3(-6.2, -2.2, 6.0)
	_ledge.visible = up > 0.0
	_ledge.position = beside + Vector3(-1.0, -1.0, 0) + Vector3.DOWN * 26.0 * (1.0 - up) + Vector3.UP * 0.25 * sin(now * 2.2)
	_ledge.rotation = Vector3(0, 0.22, 0.03 * sin(now * 1.7))
	_ledge.scale = Vector3.ONE * 1.25


func _film_outside(now: float) -> void:
	var out := smoothstep(0.0, SORT, now)
	var side := 0.0 if _ledge == null else -2.5
	var from := PEAK + Vector3(2.0 + side, 9.0, 27.0).lerp(Vector3(side - 1.0 + 2.0 * sin(now * 0.25), 11.0, 32.0), out)
	var look := PEAK + Vector3(side * out, lerpf(3.0, 14.5, smoothstep(BLOW, BLOW + 1.4, now)), 0)
	var shake := 0.12 * smoothstep(0.1, BLOW, now) + 0.6 * smoothstep(0.5, 0.0, absf(now - BLOW - 0.15))
	shake *= 1.0 - smoothstep(BLOW + 0.8, BLOW + 1.6, now)
	_camera.fov = 65.0
	_camera.look_at_from_position(from + _kit.shake(_time, shake), look)
