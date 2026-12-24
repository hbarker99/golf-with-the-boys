extends Node3D
## Somebody's hand, pushing a mouse to and fro. The mouse and the hand are solid; the arm
## comes in over the edge of the desk along the piece's own positive x, high enough that a
## ball can go under it. It moves `travel` metres along x and back every `period` seconds,
## starting `offset` (0 to 1) of the way through, with a little stop at each end.

const LONG := 4.0
const WIDE := 2.3
const HIGH := 1.25

var _course: Course
var _travel := 9.0
var _period := 6.0
var _offset := 0.0
var _body := AnimatableBody3D.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	_travel = piece.number("travel", _travel)
	_period = piece.number("period", _period)
	_offset = piece.number("offset", 0.0)
	_body.sync_to_physics = false
	add_child(_body)
	# The mouse points away from the arm. Its sides are upright, so that nothing rides up it.
	var points := PackedVector3Array()
	for i in 20:
		var a := TAU * i / 20.0
		var out := Vector3(signf(cos(a)) * pow(absf(cos(a)), 0.7) * LONG / 2.0, 0, signf(sin(a)) * pow(absf(sin(a)), 0.7) * WIDE / 2.0)
		points.append(out + Vector3.UP * 0.02)
		points.append(out + Vector3.UP * HIGH)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(_body, shape)
	var mouse := CylinderMesh.new()
	mouse.top_radius = 1.0
	mouse.bottom_radius = 1.0
	mouse.height = HIGH
	Build.mesh(_body, mouse, Vector3.UP * HIGH / 2.0, Build.material(Color("ffe9c4"))).scale = Vector3(LONG / 2.0, 1, WIDE / 2.0)
	var skin := Build.material(Color("ffae76"))
	Build.mesh(_body, Build.sphere_mesh(1.0, 16), Vector3(0.6, HIGH + 0.5, 0), skin).scale = Vector3(1.9, 0.75, 1.3)
	for i in 4:
		Build.mesh(_body, Build.sphere_mesh(1.0, 10), Vector3(-1.1, HIGH + 0.25, -0.9 + 0.6 * i), skin).scale = Vector3(1.0, 0.36, 0.3)
	var sleeve := Build.mesh(_body, Build.cylinder_mesh(1.35, 26.0, 1.0), Vector3(14.6, HIGH + 3.4, 0), Build.material(Color("93c3fa")))
	sleeve.rotation.z = deg_to_rad(90.0 + 11.0)


func _physics_process(_delta: float) -> void:
	var turn := sin(TAU * (_course.clock / _period + _offset))
	_body.position.x = clampf(turn * 1.15, -1.0, 1.0) * _travel / 2.0
	_body.position.z = sin(TAU * (_course.clock / _period + _offset) * 2.0) * 0.5
