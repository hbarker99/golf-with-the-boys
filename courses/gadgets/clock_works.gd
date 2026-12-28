extends Node3D
## The clock in the tower: the pendulum over the bridge, the bells, and the lift that brings
## back whatever falls in the hopper. It goes with clock_run.gd, in the same place.
##
## The pendulum swings across the bridge in `period` seconds there and back. A ball it
## catches goes over the side. The lift drops everything on the great cog, which is where it
## would have been anyway. Before the clock strikes the four small bells ring one by one.

const PIVOT := 30.2
const LONG := 14.8
const BOB := 1.5
const LIFT := 4.5
## How much the polish of the run gives back, up to what speed.
const POLISH := 2.4
const BRISK := 12.0
## Great Tom is a very loud recording, so he comes down to about the sound of a full putt, however near
## he is. Striking on his own he's quieter still, since he does that all the time.
const HIT_DB := -9.0
const STRIKE_DB := -16.0

var _course: Course
var _run: GDScript
var _cog: GDScript
var _look: GDScript
var _period := 4.8
var _swing := deg_to_rad(21.0)
var _pendulum: AnimatableBody3D
var _tom: Node3D
var _struck := -100.0
var _small: Array[Node3D] = []
var _spout: Area3D
var _riding: Array[Dictionary] = []
var _voice: AudioStreamPlayer3D
var _last := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_run = _course.gadget("clock_run.gd")
	_cog = _course.gadget("clock_cog.gd")
	_look = _course.gadget("clock_look.gd")
	_period = piece.number("period", 4.8)
	_swing = deg_to_rad(piece.number("swing", 21.0))
	_pendulum = AnimatableBody3D.new()
	_pendulum.position = Vector3(0, PIVOT, 0)
	add_child(_pendulum)
	Build.mesh(_pendulum, Build.box_mesh(Vector3(0.22, LONG, 0.22)), Vector3.DOWN * LONG / 2.0, _look.surface("iron"))
	var bob := Build.mesh(_pendulum, _look.turned([[0.0, 0.52], [0.35, 0.5], [0.4, 0.4], [BOB * 0.8, 0.38], [BOB * 0.95, 0.25], [BOB, 0.0], [BOB * 0.95, -0.25], [BOB * 0.8, -0.38], [0.4, -0.4], [0.35, -0.5], [0.0, -0.52]], 48), Vector3.DOWN * LONG, _look.surface("brass"))
	bob.rotation.x = PI / 2.0
	var disc := CylinderShape3D.new()
	disc.radius = BOB
	disc.height = 0.9
	Build.collision(_pendulum, disc, Vector3.DOWN * LONG).rotation.x = PI / 2.0
	_bells()
	_spout = Build.area(self, Vector3(0, 3.1, 0), Build.box_shape(Vector3(1.6, 0.9, 1.6)))
	# The lift: a chain of buckets, up past the edge of the great cog.
	Build.mesh(self, Build.box_mesh(Vector3(0.25, 30.5, 0.6)), Vector3(-6.75, 17.8, 0), _look.surface("iron"))
	_voice = AudioStreamPlayer3D.new()
	_voice.position = Vector3(0, _run.TOP + 4.0, 0)
	_voice.unit_size = 30.0
	var file := _course.gadget_folder.path_join("../sounds/lincoln-bells.ogg").simplify_path()
	if FileAccess.file_exists(file):
		_voice.stream = AudioStreamOggVorbis.load_from_file(file)
	add_child(_voice)
	_last = _course.clock
	_move()


func _bells() -> void:
	var beam: Material = _look.surface("beam")
	Build.mesh(self, Build.box_mesh(Vector3(25.0, 0.9, 0.9)), Vector3(0, _run.TOP + 8.6, 0), beam)
	_tom = _bell(Vector3(0, _run.TOP + 8.2, 0), 2.1, 4.2)
	var body := StaticBody3D.new()
	body.position = Vector3(0, _run.TOP + 5.6, 0)
	add_child(body)
	Build.collision(body, Build.cone_shape(2.1, 4.2, 1.1))
	var near := Build.area(self, body.position, Build.cone_shape(2.4, 4.6, 1.4))
	near.body_entered.connect(_on_tom_hit)
	for x: float in [-9.0, -6.0, 6.0, 9.0]:
		_small.append(_bell(Vector3(x, _run.TOP + 8.2, 0), 0.8, 1.5))


func _bell(at: Vector3, wide: float, tall: float) -> Node3D:
	var bell := Node3D.new()
	bell.position = at
	add_child(bell)
	Build.mesh(bell, _look.bell_mesh(wide, tall), Vector3.DOWN * 0.5, _look.surface("bronze", true))
	Build.mesh(bell, Build.box_mesh(Vector3(wide * 0.9, 0.7, 0.5)), Vector3.DOWN * 0.2, _look.surface("beam"))
	Build.mesh(bell, _look.turned([[0.0, 0.0], [0.07 * wide, 0.0], [0.07 * wide, -tall * 0.8], [0.16 * wide, -tall * 0.86], [0.17 * wide, -tall * 0.95], [0.0, -tall * 1.08]], 16), Vector3.DOWN * 0.5, _look.surface("iron"))
	return bell


func _on_tom_hit(ball: Node3D) -> void:
	if ball is Ball and not ball.held and _course.clock - _struck > 0.5:
		_course.announce(self, &"bong", [])


func bong() -> void:
	_ring(HIT_DB)


func strike() -> void:
	_ring(STRIKE_DB)


func _ring(loud: float) -> void:
	_struck = _course.clock
	if _voice.is_inside_tree() and _voice.stream:
		_voice.volume_db = loud
		_voice.max_db = loud
		_voice.pitch_scale = 0.55
		_voice.play()


func _move() -> void:
	_pendulum.rotation.z = _swing * sin(TAU * _course.clock / _period)
	var since := _course.clock - _struck
	_tom.rotation.z = 0.35 * sin(since * 3.0) * exp(-since * 0.35) if since >= 0.0 and since < 14.0 else 0.0
	var into: float = fposmod(_course.clock, _cog.STRIKE) - (_cog.STRIKE - _cog.WHIRL - _cog.WARNING)
	for i in _small.size():
		var rung := into - i
		_small[i].rotation.z = 0.6 * sin(rung * 7.0) * exp(-rung * 1.2) if rung > 0.0 and rung < 4.0 else 0.0


func _physics_process(_delta: float) -> void:
	_move()
	var strikes: float = _cog.STRIKE
	var hour: float = strikes - _cog.WHIRL
	if floorf((_course.clock - hour) / strikes) > floorf((_last - hour) / strikes) and _course.clock > _last:
		_course.announce(self, &"strike", [])
	_last = _course.clock
	# The hopper is canvas, and takes the speed out of whatever lands in it.
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		# The run is polished: a ball rolling down it hardly loses anything until it is quick.
		# Not by the great cog, though, where the slow ones tip off.
		if ball.grounded and ball.linear_velocity.y < -0.2 and absf(at.y - _run.COG_TOP - 4.0) > 4.0 and maxf(absf(at.x), absf(at.z)) > 7.4 and ball.linear_velocity.length() < BRISK:
			ball.apply_central_force(ball.linear_velocity.normalized() * POLISH * ball.mass)
		if not ball.held and at.y > 3.0 and at.y < 7.6 and maxf(absf(at.x), absf(at.z)) < 7.2:
			var over := maxf(0.0, ball.linear_velocity.length() - 4.0)
			ball.apply_central_force(-ball.linear_velocity.normalized() * over * 3.0 * ball.mass)
	for body in _spout.get_overlapping_bodies():
		if body is Ball and not body.held:
			body.hold()
			_riding.append({"ball": body, "since": _course.clock})
	for each in _riding.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_riding.erase(each)
			continue
		var part: float = clampf((_course.clock - each.since) / LIFT, 0.0, 1.0)
		each.ball.global_position = to_global(_lifted(part))
		if part >= 1.0:
			_riding.erase(each)
			each.ball.release(global_basis * Vector3(1.6, 0, 0))


func _lifted(part: float) -> Vector3:
	var ways: Array[Vector3] = [Vector3(0, 2.6, 0), Vector3(-6.75, 2.6, 0), Vector3(-6.75, _run.COG_TOP + 2.0, 0), Vector3(-4.6, _run.COG_TOP + 0.8, 0)]
	var ends: Array[float] = [0.0, 0.18, 0.9, 1.0]
	for i in 3:
		if part <= ends[i + 1]:
			return ways[i].lerp(ways[i + 1], (part - ends[i]) / (ends[i + 1] - ends[i]))
	return ways[3]
