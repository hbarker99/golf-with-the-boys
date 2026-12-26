extends Node3D
## An escalator that comes down while you want to go up. It lies on a slope with the same
## `size`: how wide, how high and how long it is, climbing towards its own -z like a ramp.
## Every second it takes `drag` metres a second off a ball that is on it, and nothing can
## rest there. It also puts a handrail along both sides.

var _size := Vector3.ONE
var _drag := 9.0
var _steps: Array[MeshInstance3D] = []
var _course: Course


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(Vector3(5, 10, 26))
	_drag = piece.number("drag", 9.0)
	var tilt := atan2(_size.y, _size.z)
	var along := Vector2(_size.y, _size.z).length()
	for side: float in [-1.0, 1.0]:
		var rail := StaticBody3D.new()
		rail.position = Vector3(side * (_size.x / 2.0 + 0.2), _size.y / 2.0 + 0.7, -_size.z / 2.0)
		rail.rotation.x = tilt
		add_child(rail)
		var size := Vector3(0.4, 1.7, along + 0.6)
		# Upright at both ends, so that nothing sticks out in front of what you see.
		var solid := ConvexPolygonShape3D.new()
		var corners := PackedVector3Array()
		for x: float in [-0.2, 0.2]:
			for end: Vector2 in [Vector2(0.0, 0.0), Vector2(-_size.z, _size.y)]:
				for high: float in [-0.3, 1.6]:
					corners.append(Vector3(side * (_size.x / 2.0 + 0.2) + x, end.y + high, end.x))
		solid.points = corners
		var wall := StaticBody3D.new()
		add_child(wall)
		Build.collision(wall, solid)
		Build.mesh(rail, Build.box_mesh(size), Vector3.ZERO, Build.material(Color("4c4590"), 0.15))
		Build.mesh(rail, Build.box_mesh(Vector3(0.6, 0.25, along + 0.6)), Vector3.UP * 0.9, Build.material(piece.color("5dff6a"), 0.8))
	for i in 14:
		var step := Build.mesh(self, Build.box_mesh(Vector3(_size.x * 0.96, 0.03, 0.35)), Vector3.ZERO, Build.material(Color("ff3b4a") if i % 4 == 0 else Color("9a90e0"), 0.4))
		step.rotation.x = tilt
		_steps.append(step)


func _physics_process(delta: float) -> void:
	for i in _steps.size():
		var up := 1.0 - fposmod(float(i) / _steps.size() + _course.clock * 0.09, 1.0)
		_steps[i].position = Vector3(0, up * _size.y + 0.03, -up * _size.z)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		var part := -at.z / _size.z
		if absf(at.x) > _size.x / 2.0 or part < 0.0 or part > 1.0 or at.y > part * _size.y + 0.8 or at.y < part * _size.y - 0.5:
			continue
		var down := global_basis * Vector3(0, -_size.y, _size.z).normalized()
		var speed := ball.linear_velocity.dot(down)
		if speed < 7.0:
			ball.linear_velocity += down * _drag * delta
			ball.unsettle()
