extends Node3D
## A diver who has been mopping up the same leak for years. The mop sweeps to and fro in
## front and takes balls with it. It sweeps round `at`, towards -z: `reach` metres out,
## `sweep` degrees to each side, `period` seconds there and back.

var _course: Course
var _reach := 3.0
var _sweep := 70.0
var _period := 3.4
var _mop: AnimatableBody3D
var _diver: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_reach = piece.number("reach", 3.0)
	_sweep = piece.number("sweep", 70.0)
	_period = piece.number("period", 3.4)
	var suit := Build.material(Color("d9cba8"))
	var brass := Build.material(Color("d98a2b"))
	var boot := Build.material(Color("4a3f45"))
	var puddle := Build.mesh(self, Build.cylinder_mesh(_reach * 0.8, 0.02), Vector3(0, 0.012, -_reach * 0.5), Build.material(Color(0.4, 0.8, 1.0, 0.6)))
	puddle.scale.z = 0.8
	var body := StaticBody3D.new()
	add_child(body)
	Build.collision(body, Build.cone_shape(0.62, 2.6, 0.62), Vector3.UP * 1.3)
	_diver = Node3D.new()
	add_child(_diver)
	for side: float in [-0.3, 0.3]:
		Build.mesh(_diver, Build.box_mesh(Vector3(0.42, 0.3, 0.7)), Vector3(side, 0.15, -0.08), boot)
		Build.mesh(_diver, Build.cylinder_mesh(0.2, 0.9), Vector3(side, 0.7, 0), suit)
		var arm := Build.mesh(_diver, Build.cylinder_mesh(0.13, 0.9), Vector3(side * 1.6, 1.6, -0.4), suit)
		arm.rotation = Vector3(-1.2, side * 1.4, 0)
	Build.mesh(_diver, Build.sphere_mesh(0.62), Vector3.UP * 1.5, suit)
	Build.mesh(_diver, Build.cylinder_mesh(0.45, 0.2), Vector3.UP * 2.05, brass)
	Build.mesh(_diver, Build.sphere_mesh(0.5), Vector3.UP * 2.5, brass)
	Build.mesh(_diver, Build.cylinder_mesh(0.24, 0.12), Vector3(0, 2.5, -0.47), Build.material(Color("fdf3d0"), 0.6)).rotation.x = PI / 2.0
	_mop = AnimatableBody3D.new()
	_mop.sync_to_physics = false
	add_child(_mop)
	var head := Vector3(0.5, 0.45, 1.5)
	Build.collision(_mop, Build.box_shape(head), Vector3(0, 0.25, -_reach + head.z / 2.0))
	for i in 7:
		var strand := Build.mesh(_mop, Build.cylinder_mesh(0.09, 1.5), Vector3((i - 3) * 0.08, 0.14 + 0.06 * (i % 2), -_reach + 0.75), Build.material(Color("f4efe2")))
		strand.rotation = Vector3(PI / 2.0, 0, (i - 3) * 0.05)
	var from := Vector3(0, 1.6, -0.7)
	var to := Vector3(0, 0.3, -_reach + 1.3)
	var pole := Build.mesh(_mop, Build.cylinder_mesh(0.05, from.distance_to(to) + 0.6), (from + to) / 2.0, Build.material(Color("a5652f")))
	pole.basis = Basis(Quaternion(Vector3.UP, (from - to).normalized()))


func _physics_process(_delta: float) -> void:
	var part := sin(TAU * _course.clock / _period)
	_mop.rotation.y = deg_to_rad(_sweep) * part
	_diver.rotation.y = _mop.rotation.y * 0.6
	_diver.rotation.z = 0.05 * sin(TAU * 2.0 * _course.clock / _period)
