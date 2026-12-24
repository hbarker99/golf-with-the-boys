extends AnimatableBody3D
## A robot that keeps the pavement tidy. It trundles to and fro along its own x, `travel`
## metres in all and `period` seconds there and back, and sweeps any ball it meets off to
## its own -x with `power`. `size` is how wide its broom is.

var _course: Course
var _start := Transform3D.IDENTITY
var _travel := 8.0
var _period := 8.0
var _power := 9.0
var _wide := 4.0
var _head: Node3D
var _swept := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_travel = piece.number("travel", 8.0)
	_period = maxf(2.0, piece.number("period", 8.0))
	_power = piece.number("power", 9.0)
	_wide = piece.number("wide", 4.0)
	sync_to_physics = false
	var paint := piece.color("ff9a3a")
	Build.collision(self, Build.cone_shape(1.2, 1.9, 1.0), Vector3.UP * 0.95)
	Build.mesh(self, Build.cylinder_mesh(1.2, 1.7, 1.0), Vector3.UP * 1.05, Build.material(paint, 0.2))
	_head = Node3D.new()
	_head.position.y = 1.9
	add_child(_head)
	Build.mesh(_head, Build.sphere_mesh(1.0, 20), Vector3.ZERO, Build.material(Color("c9a8ff"), 0.15))
	for side: float in [-1.0, 1.0]:
		Build.mesh(_head, Build.sphere_mesh(0.2, 10), Vector3(-0.88, 0.25, side * 0.35), Build.material(Color("9feaff"), 1.2))
	# The broom, low and wide, always on the side of the road.
	Build.collision(self, Build.box_shape(Vector3(0.7, 0.6, _wide)), Vector3(-1.5, 0.32, 0))
	Build.mesh(self, Build.box_mesh(Vector3(0.7, 0.6, _wide)), Vector3(-1.5, 0.32, 0), Build.material(Color("ff4fa0"), 0.35))
	_move()


func _move() -> void:
	position.x = cos(TAU * _course.clock / _period) * _travel / 2.0


func _physics_process(_delta: float) -> void:
	_move()
	_head.rotation.y = sin(_course.clock * 1.3) * 0.5
	# Only on its way to the road.
	var going := sin(TAU * _course.clock / _period) > 0.0
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or absf(at.z) > _wide / 2.0 + 0.2 or at.y > 1.0 or at.x > -1.2 or at.x < -2.2:
			continue
		if not going or Engine.get_physics_frames() < int(_swept.get(ball, 0)):
			continue
		_swept[ball] = Engine.get_physics_frames() + 40
		var way := -global_basis.x
		ball.linear_velocity = way * _power + ball.linear_velocity.slide(way) * 0.3 + Vector3.UP * 0.6
		ball.angular_velocity = Vector3.UP.cross(way) * _power / Ball.RADIUS
		ball.unsettle()
