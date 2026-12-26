extends AnimatableBody3D
## A coin-operated rocket ride that has got loose. It wobbles to and fro over `travel` metres
## of its own z, there and back in `period` seconds.

var _course: Course
var _travel := 8.0
var _period := 5.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_travel = piece.number("travel", 8.0)
	_period = piece.number("period", 5.0)
	sync_to_physics = false
	collision_layer = Build.SOLID
	var red := Build.material(piece.color("ff3b4a"), 0.35)
	var white := Build.material(Color("f0ecff"), 0.15)
	Build.collision(self, Build.box_shape(Vector3(2.0, 2.4, 3.6)), Vector3.UP * 1.2)
	Build.mesh(self, Build.box_mesh(Vector3(2.0, 0.6, 3.0)), Vector3.UP * 0.3, Build.material(Color("ffd21f"), 0.3))
	Build.mesh(self, Build.cylinder_mesh(0.8, 2.8), Vector3.UP * 1.5, white).rotation.x = PI / 2.0
	Build.mesh(self, Build.cylinder_mesh(0.8, 1.2, 0.05), Vector3(0, 1.5, -2.0), red).rotation.x = -PI / 2.0
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.9, 0.12, 1.0)), Vector3(side * 0.9, 1.5, 1.1), red)
	Build.mesh(self, Build.box_mesh(Vector3(0.12, 1.0, 1.0)), Vector3(0, 2.5, 1.1), red)
	_move()


func _move() -> void:
	position.z = sin(TAU * _course.clock / _period) * _travel / 2.0
	rotation.z = sin(_course.clock * 7.0) * 0.06


func _physics_process(_delta: float) -> void:
	_move()
