extends Node3D
## A round robot that scrubs the glass, up one side, across the floor and up the
## other, for ever. Solid, so a ball that meets it bounces off to the side.
##
## `tube` is the id of the glass tube, `point` how far along it works, `period` the
## seconds there and back, and `climb` how far up the sides it goes, in degrees.

const RADIUS := 1.15
const TALL := 0.75

var _tube: Node
var _tube_id := ""
var _course: Course
var _point := 40.0
var _period := 6.0
var _climb := 80.0
var _time := 0.0
var _body: AnimatableBody3D
var _brush: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_tube_id = str(piece.data.get("tube", "tube"))
	_point = piece.number("point", 40.0)
	_period = piece.number("period", 6.0)
	_climb = deg_to_rad(piece.number("climb", 80.0))
	_body = AnimatableBody3D.new()
	_body.sync_to_physics = false
	add_child(_body)
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = TALL
	Build.collision(_body, shape, Vector3.UP * (TALL / 2.0 + 0.05))
	Build.mesh(_body, Build.cylinder_mesh(RADIUS, TALL * 0.7, RADIUS * 0.85), Vector3.UP * 0.5, Build.material(Color("ffcf33")))
	_brush = Node3D.new()
	_body.add_child(_brush)
	Build.mesh(_brush, Build.cylinder_mesh(RADIUS * 1.02, 0.2), Vector3.UP * 0.12, Build.material(Color("2b7fff")))
	for i in 8:
		var bristle := Build.mesh(_brush, Build.box_mesh(Vector3(0.12, 0.16, 0.3)), Vector3(0, 0.12, RADIUS).rotated(Vector3.UP, TAU * i / 8.0), Build.material(Color.WHITE))
		bristle.rotation.y = TAU * i / 8.0
	Build.mesh(_body, Build.sphere_mesh(0.34), Vector3(0, 0.95, 0), Build.material(Color.WHITE))
	Build.mesh(_body, Build.sphere_mesh(0.16), Vector3(0, 1.05, 0.26), Build.material(Color("15181c")))
	Build.mesh(_body, Build.cylinder_mesh(0.03, 0.9), Vector3(0, 1.5, 0), Build.material(Color("33383f")))
	Build.mesh(_body, Build.sphere_mesh(0.12), Vector3(0, 1.95, 0), Build.material(Color("ff3b30"), 1.0))


func _physics_process(delta: float) -> void:
	if _tube == null:
		var piece: Piece = _course.pieces.get(_tube_id)
		if piece == null or piece.get_child_count() == 0:
			return
		_tube = piece.get_child(0)
	_time += delta
	_brush.rotate_y(delta * 6.0)
	var line: Array = _tube._road[int(_point)]
	var half := float(line[3])
	var radius := float(line[4])
	var reach := half + radius * _climb
	# How far it is from the middle, measured along the glass.
	var along := sin(TAU * _time / _period) * reach
	var side := signf(along)
	var turn := maxf(0.0, absf(along) - half) / radius
	var across := side * (minf(absf(along), half) + sin(turn) * radius)
	var here: Vector3 = _tube.at(_point, across, radius - cos(turn) * radius)
	var way: Vector3 = _tube.ahead(_point)
	var up := Vector3.UP.rotated(way, -side * turn)
	_body.global_transform = Transform3D(Basis(up.cross(-way), up, -way), here)
