extends Node3D
## An old ship's cannon that swings from side to side with the current. Putt into its
## mouth and it turns round, and always fires you to `to`, [x, y, z], give or take
## `spread` metres. The hard part is getting in. `at` is the deck under it, and it faces
## its own +z, back at you: `swing` in degrees to each side, `period` in seconds there and
## back, `time` how many seconds the ball is on its way.

const LONG := 3.4
const FUSE := 1.5

var _course: Course
var _lob: GDScript
var _to := Vector3.ZERO
var _spread := 1.5
var _swing := 35.0
var _period := 7.0
var _flight := 5.0
var _barrel: AnimatableBody3D
var _mouth: Area3D
var _loaded: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_lob = _course.gadget("lob.gd")
	_to = Piece.to_vector(piece.data.get("to", [0, 0, 0]), Vector3.ZERO)
	_spread = piece.number("spread", 1.5)
	_swing = piece.number("swing", 35.0)
	_period = piece.number("period", 7.0)
	_flight = piece.number("time", 5.0)
	var iron := Build.material(piece.color("35424c"))
	_barrel = AnimatableBody3D.new()
	_barrel.position.y = 0.85
	add_child(_barrel)
	var tube := CylinderShape3D.new()
	tube.radius = 0.8
	tube.height = LONG
	Build.collision(_barrel, tube, Vector3(0, 0, LONG / 2.0 - 0.4)).rotation.x = PI / 2.0
	Build.mesh(_barrel, Build.cylinder_mesh(0.8, LONG, 0.95), Vector3(0, 0, LONG / 2.0 - 0.4), iron).rotation.x = -PI / 2.0
	Build.mesh(_barrel, Build.cylinder_mesh(0.72, 0.06), Vector3(0, 0, LONG - 0.38), Build.material(Color("05080a"))).rotation.x = PI / 2.0
	Build.mesh(_barrel, Build.sphere_mesh(0.8), Vector3(0, 0, -0.4), iron)
	Build.mesh(self, Build.cylinder_mesh(1.0, 0.1), Vector3(0, 0.05, 0), Build.material(Color("7a4a2a")))
	var hole := SphereShape3D.new()
	hole.radius = 1.0
	_mouth = Build.area(_barrel, Vector3(0, -0.2, LONG - 0.1), hole)


func _physics_process(delta: float) -> void:
	var swing := deg_to_rad(_swing) * sin(TAU * _course.clock / _period)
	if _loaded.is_empty():
		var turn := Basis(Vector3.UP, swing)
		_barrel.basis = Basis(_barrel.basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), 1.0 - exp(-4.0 * delta)))
	for body in _mouth.get_overlapping_bodies():
		if body is Ball and not body.held:
			body.hold()
			var off := Vector3(_course.dice.randf_range(-1, 1), 0, _course.dice.randf_range(-1, 1)) * _spread
			var velocity: Vector3 = _lob.through_water(_barrel.global_position, _to + off, _flight)
			_loaded.append({"ball": body, "wait": FUSE, "velocity": velocity})
	for shot in _loaded.duplicate():
		if not is_instance_valid(shot.ball) or not shot.ball.held:
			_loaded.erase(shot)
			continue
		var way: Vector3 = global_basis.inverse() * shot.velocity
		shot.wait -= delta
		_barrel.basis = Basis(_barrel.basis.get_rotation_quaternion().slerp(
			Basis.looking_at(-way.normalized(), Vector3.UP).get_rotation_quaternion(), 1.0 - exp(-5.0 * delta)))
		shot.ball.global_position = _barrel.global_position
		if shot.wait <= 0.0:
			_loaded.erase(shot)
			_fire(shot.ball, shot.velocity)


func _fire(ball: Ball, velocity: Vector3) -> void:
	# It passes through its own barrel on the way out.
	ball.add_collision_exception_with(_barrel)
	ball.release(velocity)
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if is_instance_valid(ball) and is_instance_valid(_barrel):
			ball.remove_collision_exception_with(_barrel))
	_course.announce(self, &"boom")


func boom() -> void:
	_course.cannon_fired.emit(_barrel.global_position)
	var smoke := CPUParticles3D.new()
	smoke.mesh = Build.sphere_mesh(0.3, 8)
	smoke.material_override = Build.material(Color("dff4fa"))
	smoke.amount = 40
	smoke.lifetime = 1.6
	smoke.one_shot = true
	smoke.explosiveness = 0.9
	smoke.direction = _barrel.global_basis.z
	smoke.spread = 25.0
	smoke.gravity = Vector3.UP * 1.5
	smoke.initial_velocity_min = 3.0
	smoke.initial_velocity_max = 10.0
	add_child(smoke)
	smoke.global_position = _barrel.global_position + _barrel.global_basis.z * LONG
	smoke.emitting = true
	get_tree().create_timer(3.0).timeout.connect(smoke.queue_free)
