extends Node3D
## A pinball flipper made of old stone, worked by steam. Every `period` seconds it snaps
## up the road and throws whatever is in front of it on. It never throws anything back:
## on its way down nothing can touch it. `at` is the pin it turns on, its own negative z
## is up the road, and `side` is 1 if it reaches out to the right and -1 to the left.

const SNAP := 0.16
const HOLD := 0.35
const RETURN := 0.8
const REST := 16.0
const KICKED := 62.0

var _course: Course
var _period := 3.0
var _time := 0.0
var _side := 1.0
var _long := 4.4
var _arm: AnimatableBody3D
var _shape: CollisionShape3D
var _puff: CPUParticles3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 3.0)
	_time = piece.number("offset", 0.0)
	_side = piece.number("side", 1.0)
	_long = piece.number("length", 4.4)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var post := StaticBody3D.new()
	add_child(post)
	var round := CylinderShape3D.new()
	round.radius = 0.95
	round.height = 1.8
	Build.collision(post, round, Vector3.UP * 0.6)
	bones.mesh(post, Build.cylinder_mesh(0.95, 1.8), Transform3D(Basis(), Vector3.UP * 0.6), Color("a04a30"), "metal")
	_arm = AnimatableBody3D.new()
	add_child(_arm)
	_shape = Build.collision(_arm, Build.box_shape(Vector3(_long, 1.3, 0.9)), Vector3(_side * _long / 2.0, 0.6, 0))
	bones.box(_arm, Vector3(_side * _long / 2.0, 0.6, 0), Vector3(_long, 1.2, 0.9), Color("c8b8a0"), "stone")
	bones.ball(_arm, Vector3(_side * _long, 0.6, 0), 0.62, Color("c8b8a0"), "stone")
	_puff = CPUParticles3D.new()
	_puff.emitting = false
	_puff.one_shot = true
	_puff.explosiveness = 0.8
	_puff.amount = 14
	_puff.lifetime = 0.9
	_puff.direction = Vector3.BACK
	_puff.spread = 30.0
	_puff.gravity = Vector3.UP * 3.0
	_puff.initial_velocity_min = 3.0
	_puff.initial_velocity_max = 6.0
	_puff.mesh = Build.sphere_mesh(0.3, 6)
	_puff.material_override = Build.material(Color("e8dcf0"))
	_puff.set_meta("ps1", "plain")
	_puff.position = Vector3(0, 0.6, 0.9)
	add_child(_puff)
	_turn(REST)


func _turn(degrees: float) -> void:
	_arm.rotation_degrees.y = degrees * _side


func _physics_process(delta: float) -> void:
	var was := fposmod(_time, _period)
	_time += delta
	var part := fposmod(_time, _period)
	if part < was:
		_puff.restart()
		_throw()
	var back := part > SNAP + HOLD and part < SNAP + HOLD + RETURN
	_shape.disabled = back
	if part < SNAP:
		_turn(lerpf(REST, KICKED, part / SNAP))
	elif part < SNAP + HOLD:
		_turn(KICKED)
	else:
		_turn(lerpf(KICKED, REST, smoothstep(0.0, 1.0, minf((part - SNAP - HOLD) / RETURN, 1.0))))


## Throws the balls in its way itself. Leaving that to the physics squeezed some of
## them through the stone.
func _throw() -> void:
	var hit := false
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := global_transform.affine_inverse() * ball.global_position
		var out := Vector2(at.x * _side, -at.z)
		var angle := rad_to_deg(atan2(out.y, out.x))
		if at.y < -0.5 or at.y > 1.6 or out.length() > _long + 0.7 or angle < REST - 40.0 or angle > KICKED + 6.0:
			continue
		hit = true
		var part := clampf(out.length() / _long, 0.35, 1.0)
		var way := (-global_basis.z + global_basis.x * _side * 0.22).normalized()
		# Up in front of the stone, or it would be hit a second time.
		ball.place(ball.global_position + way * 0.3 + Vector3.UP * 0.25)
		ball.launch(way * lerpf(10.0, 16.0, part) + Vector3.UP * 2.5)
		_arm.add_collision_exception_with(ball)
		get_tree().create_timer(0.7).timeout.connect(_forget.bind(ball.get_instance_id()))
	if hit:
		_course.cannon_fired.emit(global_position)


func _forget(id: int) -> void:
	var ball := instance_from_id(id) as Ball
	if ball and is_instance_valid(_arm):
		_arm.remove_collision_exception_with(ball)
