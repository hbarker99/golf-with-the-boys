extends Node3D
## The bottom of an office chair, rolling to and fro with somebody on it. Balls go under the
## legs, but not through the wheels. It rolls `travel` metres along the piece's own x and
## back every `period` seconds, turning `degrees` as it goes. `radius` is from the middle to
## a wheel and `wheel` how big the wheels are.

const LEGS := 5

var _course: Course
var _travel := 6.0
var _period := 8.0
var _degrees := 150.0
var _body := AnimatableBody3D.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	_travel = piece.number("travel", _travel)
	_period = piece.number("period", _period)
	_degrees = piece.number("degrees", _degrees)
	var radius := piece.number("radius", 7.0)
	var wheel := piece.number("wheel", 1.0)
	_body.sync_to_physics = false
	add_child(_body)
	var dark := Build.material(Color("24384f"))
	for i in LEGS:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / LEGS)
		var shape := CylinderShape3D.new()
		shape.radius = wheel
		shape.height = wheel * 2.2
		Build.collision(_body, shape, out * radius + Vector3.UP * wheel * 1.1)
		Build.mesh(_body, Build.cylinder_mesh(wheel, wheel * 2.0), out * radius + Vector3.UP * wheel, dark)
		var leg := Build.mesh(_body, Build.box_mesh(Vector3(0.9, 0.7, radius)), out * radius / 2.0 + Vector3.UP * (wheel * 2.0 + 0.5), dark)
		leg.rotation.y = TAU * i / LEGS
	Build.mesh(_body, Build.cylinder_mesh(1.3, 3.0), Vector3.UP * (wheel * 2.0 + 1.6), dark)
	Build.mesh(_body, Build.cylinder_mesh(0.7, 9.0), Vector3.UP * (wheel * 2.0 + 6.5), Build.material(Color("c4c8cc")))
	Build.mesh(_body, Build.box_mesh(Vector3(14.5, 2.6, 14.5)), Vector3.UP * (wheel * 2.0 + 12.0), Build.material(piece.color("e8744f")))


func _physics_process(_delta: float) -> void:
	var turn := sin(TAU * _course.clock / _period)
	_body.position.x = clampf(turn * 1.2, -1.0, 1.0) * _travel / 2.0
	_body.rotation.y = deg_to_rad(_degrees) * 0.5 * turn
