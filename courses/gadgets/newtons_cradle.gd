extends Node3D
## A Newton's cradle, going click, click for ever. The balls hang in a row along the
## piece's own x, and the one at each end swings out and back in turn. The balls are solid,
## so whoever is in the way gets knocked sideways. `radius` is one ball, `count` how many,
## `high` how high they hang from, `swing` how far out in degrees and `period` seconds for
## both ends to have had a go.

var _course: Course
var _radius := 0.85
var _count := 5
var _high := 6.6
var _swing := 48.0
var _period := 2.6
var _balls: Array[AnimatableBody3D] = []
var _side := 0


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", _radius)
	_count = int(piece.number("count", _count))
	_high = piece.number("high", _high)
	_swing = piece.number("swing", _swing)
	_period = piece.number("period", _period)
	var chrome := Build.material(Color("dfe4ea"))
	for i in _count:
		var ball := AnimatableBody3D.new()
		ball.sync_to_physics = false
		ball.position = Vector3((i - (_count - 1) / 2.0) * _radius * 2.0, _high, 0)
		add_child(ball)
		var shape := SphereShape3D.new()
		shape.radius = _radius
		Build.collision(ball, shape, Vector3.DOWN * (_high - _radius - 0.06))
		Build.mesh(ball, Build.sphere_mesh(_radius, 20), Vector3.DOWN * (_high - _radius - 0.06), chrome)
		for side: float in [-1.0, 1.0]:
			var string := Build.mesh(ball, Build.cylinder_mesh(0.025, _high - _radius * 2.0), Vector3(0, -(_high - _radius * 2.0) / 2.0, side * 1.0), chrome)
			string.rotation.x = side * atan2(2.0, _high - _radius * 2.0)
		_balls.append(ball)
	var long := _radius * _count * 2.0 + 2.4
	for z: float in [-2.1, 2.1]:
		var bar := Build.mesh(self, Build.cylinder_mesh(0.14, long), Vector3(0, _high, z), chrome)
		bar.rotation.z = PI / 2.0
	for x: float in [-long / 2.0, long / 2.0]:
		for z: float in [-2.1, 2.1]:
			var post := StaticBody3D.new()
			post.position = Vector3(x, _high / 2.0, z)
			add_child(post)
			var shape := CylinderShape3D.new()
			shape.radius = 0.2
			shape.height = _high
			Build.collision(post, shape)
			Build.mesh(post, Build.cylinder_mesh(0.16, _high), Vector3.ZERO, chrome)


func _physics_process(_delta: float) -> void:
	var now := sin(TAU * _course.clock / _period)
	_balls[0].rotation.z = -deg_to_rad(_swing) * maxf(0.0, now)
	_balls[-1].rotation.z = deg_to_rad(_swing) * maxf(0.0, -now)
	var side := 1 if now > 0.0 else -1
	if side != _side:
		_side = side
		if _near():
			_course.whoosh.emit(global_position + Vector3.UP * _radius)


## Only heard by somebody close to it.
func _near() -> bool:
	return get_tree().get_nodes_in_group("balls").any(func(ball: Node3D) -> bool: return ball.global_position.distance_to(global_position) < 14.0)
