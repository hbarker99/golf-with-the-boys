extends Node3D
## A moving floor, flat on whatever is under it. It carries balls along its own +x at up to
## `speed`, or the other way if that's negative, gaining `push` metres a second every second.

var _course: Course
var _size := Vector3(20, 1, 4)
var _speed := 7.0
var _push := 14.0
var _arrows: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_speed = piece.number("speed", 7.0)
	_push = piece.number("push", 14.0)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x, 0.02, _size.z)), Vector3.UP * 0.015, Build.material(Color("120c30")))
	var look := Build.material(piece.color("ffd21f"), 0.8)
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(_size.x, 0.03, 0.12)), Vector3(0, 0.02, side * _size.z / 2.0), look)
	for i in int(_size.x / 3.0):
		var arrow := Node3D.new()
		add_child(arrow)
		for side: float in [-1.0, 1.0]:
			var bar := Build.mesh(arrow, Build.box_mesh(Vector3(0.3, 0.02, _size.z * 0.36)), Vector3(0, 0.035, side * _size.z * 0.14), look)
			bar.rotation.y = side * signf(_speed) * -0.7
		_arrows.append(arrow)


func _physics_process(delta: float) -> void:
	for i in _arrows.size():
		_arrows[i].position.x = (fposmod((i + 0.5) / _arrows.size() + _course.clock * _speed / _size.x, 1.0) - 0.5) * (_size.x - 1.5)
	var way := global_basis.x * signf(_speed)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or absf(at.x) > _size.x / 2.0 or absf(at.z) > _size.z / 2.0 or at.y < 0.0 or at.y > 0.5:
			continue
		if ball.linear_velocity.dot(way) < absf(_speed):
			ball.linear_velocity += way * _push * delta
		# Jammed against something, it may come to rest, or its turn would never end.
		if ball.linear_velocity.length() > 0.5:
			ball.unsettle()
