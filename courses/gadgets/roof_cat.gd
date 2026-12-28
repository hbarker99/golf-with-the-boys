extends Node3D
## A giant lucky cat that never stops waving. The paw comes down to the ground at `paw`,
## [x, z] from the cat, once every `period` seconds. A ball that is under it on its way up
## is batted through the air to `to`, a point in the course. One that is still rolling when
## the paw comes down gets swatted off to the cat's own -x.

const LOW := 1.1
## On its way up it still catches a ball from this high.
const SCOOP := 2.0
const WIDE := 2.0

var _course: Course
var _paw := Vector2(-6, 6)
var _period := 3.2
var _to := Vector3.ZERO
var _arm: Node3D
var _hand: MeshInstance3D
var _mark: MeshInstance3D
var _hit := {}
var _head: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	var paw: Array = piece.data.get("paw", [-6, 6])
	_paw = Vector2(paw[0], paw[1])
	var to: Array = piece.data.get("to", [0, 0, 0])
	_to = Vector3(to[0], to[1], to[2])
	_period = piece.number("period", 3.2)
	var fur := Build.material(Color("ffe9d8"), 0.25)
	var pink := Build.material(Color("ff4fa0"), 0.5)
	var red := Build.material(Color("ff3b4a"), 0.5)
	var dark := Build.material(Color("20102a"))
	var body := StaticBody3D.new()
	add_child(body)
	Build.collision(body, Build.cone_shape(4.2, 7.0, 3.0), Vector3.UP * 3.5)
	var belly := Build.mesh(self, Build.sphere_mesh(4.3, 28), Vector3.UP * 3.6, fur)
	belly.scale = Vector3(1, 1.05, 0.95)
	for side: float in [-1.0, 1.0]:
		Build.collision(body, Build.cone_shape(1.5, 1.8, 1.1), Vector3(side * 2.4, 0.9, 3.6))
		Build.mesh(self, Build.sphere_mesh(1.5, 18), Vector3(side * 2.4, 0.9, 3.6), fur)
	Build.mesh(self, Build.cylinder_mesh(2.6, 0.5), Vector3.UP * 7.7, red)
	Build.mesh(self, Build.sphere_mesh(0.6, 14), Vector3(0, 7.2, 2.6), Build.material(Color("ffd21f"), 0.7))
	_head = Node3D.new()
	_head.position.y = 10.2
	add_child(_head)
	Build.mesh(_head, Build.sphere_mesh(3.1, 26), Vector3.ZERO, fur)
	for side: float in [-1.0, 1.0]:
		var ear := Build.mesh(_head, Build.cylinder_mesh(1.0, 1.8, 0.05), Vector3(side * 1.8, 2.8, 0), fur)
		ear.rotation.z = -side * 0.35
		var inside := Build.mesh(_head, Build.cylinder_mesh(0.6, 1.2, 0.05), Vector3(side * 1.75, 2.75, 0.45), pink)
		inside.rotation.z = -side * 0.35
		for bit: float in [-1.0, 1.0]:
			var lid := Build.mesh(_head, Build.box_mesh(Vector3(0.75, 0.2, 0.15)), Vector3(side * 1.15 + bit * 0.3, 0.5, 2.85), dark)
			lid.rotation.z = -bit * 0.6
		for k in 3:
			var whisker := Build.mesh(_head, Build.box_mesh(Vector3(1.9, 0.07, 0.07)), Vector3(side * 2.6, -0.5 + k * 0.35, 2.1), Build.material(Color.WHITE, 0.5))
			whisker.rotation.z = side * (k - 1) * 0.2
	Build.mesh(_head, Build.sphere_mesh(0.28, 10), Vector3(0, -0.1, 3.05), pink)
	# The arm, from the shoulder to the paw.
	_arm = Node3D.new()
	_arm.position = Vector3(signf(_paw.x) * 3.0, 5.8, 1.0)
	add_child(_arm)
	var forearm := Build.mesh(_arm, Build.cylinder_mesh(1.0, 1.0, 1.3), Vector3(0, 0, -0.5), fur)
	forearm.rotation.x = PI / 2.0
	_hand = Build.mesh(self, Build.sphere_mesh(1.7, 20), Vector3.ZERO, fur)
	Build.mesh(_hand, Build.cylinder_mesh(1.0, 0.2), Vector3(0, -1.55, 0), pink)
	_mark = Build.mesh(self, Build.cylinder_mesh(WIDE, 0.02), Vector3(_paw.x, 0.015, _paw.y), Build.material(Color("ff4fa0"), 0.4))


## How high the paw is, and which way it is going.
func _height() -> Vector2:
	var turn := TAU * _course.clock / _period
	return Vector2(3.0 + 3.0 * cos(turn), -sin(turn))


func _wave() -> void:
	var high := _height().x
	_hand.position = Vector3(_paw.x, high + 1.7, _paw.y)
	var way := _hand.position - _arm.position
	_arm.look_at_from_position(global_transform * _arm.position, global_transform * _hand.position, Vector3.UP)
	_arm.scale.z = way.length()
	_head.rotation.z = sin(TAU * _course.clock / _period) * 0.06


func _physics_process(_delta: float) -> void:
	_wave()
	var paw := _height()
	if paw.x > (SCOOP if paw.y > 0.0 else LOW):
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or at.y > 2.5 or at.y < -0.5 or Vector2(at.x, at.z).distance_to(_paw) > WIDE or Engine.get_physics_frames() < int(_hit.get(ball, 0)):
			continue
		if paw.y <= 0.0 and ball.linear_velocity.length() < 1.2:
			continue
		_hit[ball] = Engine.get_physics_frames() + 90
		if paw.y > 0.0:
			var time := 3.4
			var aim := _to + Vector3(_course.dice.randf_range(-1.5, 1.5), 0, _course.dice.randf_range(-1.5, 1.5))
			ball.launch((aim - ball.global_position) / time + Vector3.UP * Tuning.value("gravity") * time / 2.0)
		else:
			ball.launch(global_basis * Vector3(-13.0, 3.5, _course.dice.randf_range(-2.0, 2.0)))
