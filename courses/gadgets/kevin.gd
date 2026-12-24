extends Node3D
## Kevin, asleep on the meeting table. He breathes in and drags balls towards his mouth,
## then snores out and blows them away. A ball that gets as far as his mouth is breathed
## in, and coughed up along `spit`.
##
## `at` is the table under his head, and he faces the piece's own negative z. `reach` is how
## far his breath goes, `spread` how many degrees to either side, and `blow` and `suck` how
## strong it is right by his mouth. A ball lying still only moves if it is fairly close to him.
## One breath takes `period` seconds. `spit` is [x, y, z] in the course, roughly where a
## swallowed ball lands. `arm` is [x, z] in the course, where one of his wrists lies if that
## arm is stretched out. In some games (`wakes`) he sits up once, agrees, and drops off again.

const SKIN := Color("e0ab86")
const HAIR := Color("5a3a22")
const SHIRT := Color("8aa6c9")
const DARK := Color("3a2415")
const HEAD := 2.8
const LIES := Vector3(0, 2.75, 0)
const ROLL := 62.0
## Where his mouth is on the upright head.
const MOUTH := Vector3(0, -1.55, -2.65)
## Shares of one breath: in, a pause, then out, and a rest.
const IN := 0.34
const TOP := 0.44
const OUT := 0.84
const GULP := 1.7
const UP_FOR := 5.5
const STREAKS := 26
## A ball lying still only feels this much of it, so that waiting well clear of him is safe.
const SLEEPY := 0.6

var _course: Course
var _reach := 22.0
var _spread := 60.0
var _blow := 11.0
var _suck := 9.0
var _period := 9.0
var _spit := Vector3.ZERO
var _arm_to := Vector3.INF
var _time := 0.0
var _wakes_at := -1.0
var _awake := 0.0
var _head := AnimatableBody3D.new()
var _lips: Node3D
var _back: Node3D
var _streaks: Array[MeshInstance3D] = []
var _says: Label3D
var _full: Array[Dictionary] = []
var _cough := 0.0
var _snore := AudioStreamPlayer3D.new()
var _whistle := AudioStreamPlayer3D.new()
var _part := ""


func setup(piece: Piece) -> void:
	_course = piece.course
	_reach = piece.number("reach", 22.0)
	_spread = piece.number("spread", 60.0)
	_blow = piece.number("blow", 11.0)
	_suck = piece.number("suck", 9.0)
	_period = maxf(4.0, piece.number("period", 9.0))
	_spit = Piece.to_vector(piece.data.get("spit"), piece.position + Vector3(0, 0, -16))
	if not _course.calm and _course.happens(piece.id + "-wakes", piece.number("wakes", 0.35)):
		_wakes_at = _course.dice.randf_range(40.0, 140.0)
	if piece.data.has("arm"):
		_arm_to = piece.transform.affine_inverse() * Vector3(piece.data.arm[0], piece.position.y + 1.15, piece.data.arm[1])
	_build_head()
	_build_body()
	for i in STREAKS:
		_streaks.append(Build.mesh(self, Build.box_mesh(Vector3(0.2, 0.2, 2.6)), Vector3.ZERO, Build.material(Color(1, 1, 1, 0.7))))
	_says = Build.label(self, Vector3(0, 14.6, 0), "I agree.", 190)
	_says.visible = false
	for each: AudioStreamPlayer3D in [_snore, _whistle]:
		each.unit_size = 14.0
		each.max_distance = 90.0
		each.position = LIES
		add_child(each)
	_snore.stream = _noise(_period * IN, 26.0, 0.9)
	_whistle.stream = _noise(_period * (OUT - TOP), 15.0, 0.35)


func _ball(parent: Node, at: Vector3, radius: float, color: Color, stretch := Vector3.ONE) -> MeshInstance3D:
	var made := Build.mesh(parent, Build.sphere_mesh(radius, 24), at, Build.material(color))
	made.scale = stretch
	return made


func _build_head() -> void:
	_head.sync_to_physics = false
	add_child(_head)
	var skull := SphereShape3D.new()
	skull.radius = HEAD
	Build.collision(_head, skull)
	_ball(_head, Vector3.ZERO, HEAD, SKIN, Vector3(0.94, 1.08, 1))
	_ball(_head, Vector3(0, 0.75, 0.55), HEAD, HAIR, Vector3(0.98, 0.98, 1.0))
	for x: float in [-1.0, 1.0]:
		_ball(_head, Vector3(x, 2.3, -1.7), 1.0, HAIR, Vector3(1.4, 0.7, 1))
		_ball(_head, Vector3(x * 2.65, 0, 0), 0.75, SKIN, Vector3(0.5, 1.2, 1))
		# Shut eyes, and eyebrows.
		_lid(Vector3(x * 1.1, 0.3, -2.72), DARK, 0.12)
		_lid(Vector3(x * 1.1, 1.05, -2.6), HAIR, 0.2)
	_ball(_head, Vector3(0, -0.35, -2.95), 0.6, SKIN, Vector3(1, 1, 1.1))
	_lips = Node3D.new()
	_lips.position = MOUTH
	_lips.rotation_degrees.x = 60.0
	_head.add_child(_lips)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.86
	Build.mesh(_lips, ring, Vector3.ZERO, Build.material(Color("c9756a")))
	Build.mesh(_lips, Build.cylinder_mesh(0.62, 0.12), Vector3.ZERO, Build.material(Color("4a1010")))
	_lay(0.0)


func _lid(at: Vector3, color: Color, thick: float) -> void:
	for side: float in [-1.0, 1.0]:
		var bar := Build.mesh(_head, Build.box_mesh(Vector3(0.62, thick, 0.2)), at + Vector3(side * 0.27, 0, 0), Build.material(color))
		bar.rotation_degrees.z = side * (18.0 if color == DARK else -14.0)


## His arms make a pocket round his head, and his back is off the side of the table.
func _build_body() -> void:
	_back = Node3D.new()
	_back.position = Vector3(0, 2.0, 12.5)
	add_child(_back)
	_ball(_back, Vector3.ZERO, 8.0, SHIRT, Vector3(1.25, 0.85, 1))
	var arms := StaticBody3D.new()
	add_child(arms)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * 8.0, 1.4, 9.0)
		var elbow := Vector3(side * 7.0, 1.3, 1.5)
		var wrist := Vector3(side * 5.2, 1.2, -4.5)
		# One of them can be stretched right out across the table.
		if side < 0.0 and _arm_to != Vector3.INF:
			wrist = _arm_to
			elbow = shoulder.lerp(wrist, 0.45) + Vector3(-0.8, 0, 0)
		_arm(arms, shoulder, elbow, 1.7, SHIRT)
		_arm(arms, elbow, wrist, 1.5, SHIRT)
		_ball(arms, wrist + Vector3(-side * 0.1, -0.1, -1.2), 1.15, SKIN, Vector3(0.9, 0.7, 1.4))
		var hand := SphereShape3D.new()
		hand.radius = 1.15
		Build.collision(arms, hand, wrist + Vector3(-side * 0.1, -0.1, -1.2))


func _arm(body: Node, from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = from.distance_to(to) + radius * 2.0
	var part := Build.collision(body, shape, (from + to) / 2.0)
	part.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	var look := CapsuleMesh.new()
	look.radius = radius
	look.height = shape.height
	var shown := Build.mesh(body, look, part.position, Build.material(color))
	shown.quaternion = part.quaternion


## 0 is flat out, 1 is sitting up.
func _lay(up: float) -> void:
	var share := smoothstep(0.0, 1.0, up)
	_head.transform = Transform3D(
		Basis.from_euler(Vector3(0, 0, deg_to_rad(ROLL * (1.0 - share)))),
		LIES.lerp(Vector3(0, 9.6, 6.5), share))


func _mouth() -> Vector3:
	return _head.to_global(MOUTH + Vector3(0, 0, -0.4))


func _physics_process(delta: float) -> void:
	_cough = move_toward(_cough, 0.0, delta * 2.5)
	_spit_out(delta)
	if _wake(delta):
		return
	_time += delta
	var share := fposmod(_time, _period) / _period
	var breath := 0.0
	var part := ""
	if share < IN:
		breath = -sin(PI * share / IN)
		part = "in"
	elif share > TOP and share < OUT:
		breath = sin(PI * (share - TOP) / (OUT - TOP))
		part = "out"
	if part != _part:
		_part = part
		if part == "in":
			_snore.play()
		elif part == "out":
			_whistle.play()
	# He fills up as he breathes in, and goes down again as it comes out.
	var air := smoothstep(0.0, IN, share) * (1.0 - smoothstep(TOP, OUT, share))
	_back.scale = Vector3.ONE * (1.0 + 0.09 * air)
	_lips.scale = Vector3.ONE * (1.0 + 0.35 * absf(breath) + 0.7 * _cough)
	_head.position = LIES + Vector3(0, 0.12 * air, -0.5 * _cough)
	_draw_breath(breath)
	if breath != 0.0:
		_push(breath, delta)


## Moves every ball his breath gets to.
func _push(breath: float, delta: float) -> void:
	var mouth := _mouth()
	var ahead := -global_basis.z
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or not ball.visible:
			continue
		var there := ball.global_position - mouth
		var flat := Vector3(there.x, 0, there.z)
		var far := flat.length()
		if far > _reach or absf(there.y) > 5.0:
			continue
		if breath < 0.0 and far < GULP:
			_swallow(ball)
			continue
		var off := rad_to_deg(ahead.angle_to(flat))
		var force := absf(breath) * (1.0 - far / _reach) * (1.0 - smoothstep(_spread * 0.7, _spread, off))
		force *= _suck if breath < 0.0 else _blow
		if force <= 0.0 or (ball.settled and force * SLEEPY < Ball.RESTING_GRIP):
			continue
		ball.linear_velocity += flat.normalized() * signf(breath) * force * delta
		if force * SLEEPY > Ball.RESTING_GRIP:
			ball.unsettle()


func _swallow(ball: Ball) -> void:
	ball.hold()
	ball.visible = false
	_full.append({"ball": ball, "wait": 1.3})


## Up it comes, over the arm and on along the table.
func _spit_out(delta: float) -> void:
	for each in _full.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_full.erase(each)
			continue
		each.wait -= delta
		if each.wait > 0.0:
			continue
		_full.erase(each)
		var ball: Ball = each.ball
		var from := _mouth() + Vector3(0, 1.0, 0) - global_basis.z * 0.8
		var way := _spit - from
		way.y = 0.0
		var seconds := 1.1
		var off := 0.0 if _course.calm else _course.dice.randf_range(-7.0, 7.0)
		ball.visible = true
		ball.place(from)
		ball.release(way.rotated(Vector3.UP, deg_to_rad(off)) / seconds
			+ Vector3.UP * (Tuning.value("gravity") * seconds / 2.0 - from.y / seconds + _spit.y / seconds))
		_cough = 1.0
		_course.whoosh.emit(from)


## True while he's up. He only does it once.
func _wake(delta: float) -> bool:
	if _wakes_at < 0.0 or _time < _wakes_at or not _full.is_empty():
		return false
	_awake += delta
	_part = ""
	_draw_breath(0.0)
	var up := smoothstep(0.0, 0.9, _awake) * (1.0 - smoothstep(UP_FOR - 0.5, UP_FOR, _awake))
	_lay(up)
	_says.visible = _awake > 1.4 and _awake < UP_FOR - 1.2
	if _awake < UP_FOR:
		return true
	_wakes_at = -1.0
	_lay(0.0)
	return false


## White streaks that go the way the air does.
func _draw_breath(breath: float) -> void:
	var mouth := to_local(_mouth())
	for i in STREAKS:
		var streak := _streaks[i]
		streak.visible = absf(breath) > 0.12
		if not streak.visible:
			continue
		var along := fposmod(_time * 0.9 * signf(breath) + i * 0.5698, 1.0)
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_spread * 0.75 * (2.0 * fposmod(i * 0.7549, 1.0) - 1.0)))
		var far := lerpf(1.2, _reach * 0.85, along)
		streak.position = Vector3(mouth.x, 0, mouth.z) + way * far + Vector3.UP * lerpf(mouth.y, 0.45, smoothstep(0.0, 0.3, along))
		streak.rotation.y = atan2(way.x, way.z)
		streak.scale = Vector3.ONE * absf(breath) * (1.0 - 0.6 * along)


## A rasp: noise that flutters `flutter` times a second.
func _noise(length: float, flutter: float, rasp: float) -> AudioStreamWAV:
	var rate := 11025
	var count := int(length * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	var soft := 0.0
	for i in count:
		var along := float(i) / count
		soft = lerpf(soft, randf_range(-1.0, 1.0), 0.12 + 0.2 * (1.0 - rasp))
		var beat := lerpf(1.0, pow(0.5 + 0.5 * sin(TAU * flutter * i / rate), 2.0), rasp)
		data.encode_s16(i * 2, int(soft * beat * sin(PI * along) * 24000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = rate
	made.data = data
	return made
