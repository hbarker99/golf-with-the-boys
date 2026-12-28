extends Node3D
## Two air hockey paddles, `apart` metres from each other along its x, sliding to and fro over
## `swing` metres of its z, busy playing each other. The puck is only to look at.

var _course: Course
var _apart := 10.0
var _swing := 4.6
var _period := 3.4
var _paddles: Array[AnimatableBody3D] = []
var _puck: MeshInstance3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_apart = piece.number("apart", 10.0)
	_swing = piece.number("swing", 4.6)
	_period = piece.number("period", 3.4)
	for i in 2:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = Build.SOLID
		add_child(body)
		var look := Build.material(Color("ff3b4a") if i else Color("5dff6a"), 0.6)
		Build.collision(body, Build.cone_shape(1.1, 0.9, 1.0), Vector3.UP * 0.45)
		Build.mesh(body, Build.cylinder_mesh(1.1, 0.5, 1.0), Vector3.UP * 0.25, look)
		Build.mesh(body, Build.cylinder_mesh(0.4, 0.8), Vector3.UP * 0.7, look)
		_paddles.append(body)
	_puck = Build.mesh(self, Build.cylinder_mesh(0.5, 0.12), Vector3.ZERO, Build.material(Color("ffd21f"), 0.9))
	_move()


func _spot(i: int, clock: float) -> Vector3:
	return Vector3((i * 2 - 1) * _apart / 2.0, 0, sin(TAU * (clock / _period + i * 0.35)) * _swing / 2.0)


func _move() -> void:
	for i in 2:
		_paddles[i].position = _spot(i, _course.clock)
	# It reaches a paddle twice each period.
	var part := fposmod(_course.clock / _period * 2.0, 2.0)
	var from := 0 if part < 1.0 else 1
	var begun := _course.clock - fposmod(part, 1.0) * _period / 2.0
	_puck.position = _spot(from, begun).lerp(_spot(1 - from, begun + _period / 2.0), fposmod(part, 1.0)) * Vector3(0.78, 1, 1) + Vector3.UP * 0.1


func _physics_process(_delta: float) -> void:
	_move()
