extends AnimatableBody3D
## An anchor on its chain, swinging across the deck with the current. `at` is where the
## chain hangs from, and it swings along its own x: `length`, `swing` in degrees, `period`
## in seconds there and back.

var _course: Course
var _swing := 30.0
var _period := 6.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_swing = piece.number("swing", 30.0)
	_period = piece.number("period", 6.0)
	var length := piece.number("length", 12.0)
	var iron := Build.material(piece.color("4b5a63"))
	_part(Vector3(0.45, 3.6, 0.45), Vector3(0, -length + 2.0, 0), 0.0, iron)
	_part(Vector3(1.8, 0.35, 0.35), Vector3(0, -length + 3.5, 0), 0.0, iron)
	for side: float in [-1.0, 1.0]:
		_part(Vector3(1.75, 0.5, 0.5), Vector3(side * 0.75, -length + 0.62, 0), side * 28.0, iron)
	var chain := length - 3.8
	Build.mesh(self, Build.cylinder_mesh(0.1, chain), Vector3.DOWN * chain / 2.0, iron)
	_turn()


func _part(size: Vector3, at: Vector3, lean: float, look: Material) -> void:
	Build.collision(self, Build.box_shape(size), at).rotation.z = deg_to_rad(lean)
	Build.mesh(self, Build.box_mesh(size), at, look).rotation.z = deg_to_rad(lean)


func _physics_process(_delta: float) -> void:
	_turn()


func _turn() -> void:
	rotation_degrees.z = _swing * sin(TAU * _course.clock / _period)
