extends AnimatableBody3D
## The ticket inspector. Walks up and down `travel` metres of its own z, there and back in
## `period` seconds. Any ball within reach that has stopped, or nearly, gets checked for a
## ticket. It hasn't got one, so it is flicked away, towards -z.

const REACH := 3.0

var _course: Course
var _travel := 24.0
var _period := 20.0
var _flicked := {}
var _arm: Node3D
var _hat: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_travel = piece.number("travel", 24.0)
	_period = piece.number("period", 20.0)
	sync_to_physics = false
	var coat := Build.material(piece.color("2a3a8a"), 0.2)
	Build.collision(self, Build.cone_shape(1.2, 3.4, 0.9), Vector3.UP * 1.7)
	Build.mesh(self, Build.cylinder_mesh(1.2, 3.4, 0.9), Vector3.UP * 1.7, coat)
	Build.mesh(self, Build.cylinder_mesh(1.1, 0.12), Vector3.UP * 2.2, Build.material(Color("ffd21f"), 0.7))
	Build.mesh(self, Build.sphere_mesh(1.0, 18), Vector3.UP * 4.1, Build.material(Color("e8e4ff"), 0.15))
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.sphere_mesh(0.18, 10), Vector3(side * 0.38, 4.15, -0.92), Build.material(Color("ff3b4a"), 1.3))
	_hat = Node3D.new()
	_hat.position.y = 4.75
	add_child(_hat)
	Build.mesh(_hat, Build.cylinder_mesh(1.35, 0.12), Vector3.ZERO, Build.material(Color("10101c")))
	Build.mesh(_hat, Build.cylinder_mesh(0.95, 0.7, 1.1), Vector3.UP * 0.35, coat)
	_arm = Node3D.new()
	_arm.position = Vector3(1.0, 2.7, 0)
	add_child(_arm)
	Build.mesh(_arm, Build.box_mesh(Vector3(0.35, 0.35, 1.8)), Vector3(0.1, -0.3, -0.8), coat)
	Build.mesh(_arm, Build.box_mesh(Vector3(0.9, 1.1, 0.12)), Vector3(0.1, -0.3, -1.8), Build.material(Color("ffffff"), 0.5))
	_walk()


func _walk() -> void:
	var turn := TAU * _course.clock / _period
	position.z = cos(turn) * _travel / 2.0
	# It turns round at each end.
	rotation.y = (1.0 - smoothstep(-0.25, 0.25, sin(turn))) * PI
	position.y = absf(sin(_course.clock * 5.0)) * 0.08


func _physics_process(_delta: float) -> void:
	_walk()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var away := ball.global_position - global_position
		if ball.held or absf(away.y) > 1.5 or Vector2(away.x, away.z).length() > REACH or ball.linear_velocity.length() > 1.5:
			continue
		if Engine.get_physics_frames() < int(_flicked.get(ball, 0)):
			continue
		_flicked[ball] = Engine.get_physics_frames() + 60
		var piece := get_parent() as Node3D
		var aim := _course.dice.randf_range(-0.6, 0.6)
		_course.announce(self, &"flick", [away])
		ball.launch(piece.global_basis * Vector3(sin(aim), 0.45, -cos(aim)) * _course.dice.randf_range(9.0, 13.0))


## The hat jumps with the effort.
func flick(_away: Vector3) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_arm, "rotation:x", 1.4, 0.07)
	tween.tween_property(_hat, "position:y", 5.5, 0.1)
	tween.chain().tween_property(_arm, "rotation:x", 0.0, 0.3)
	tween.tween_property(_hat, "position:y", 4.75, 0.25)
