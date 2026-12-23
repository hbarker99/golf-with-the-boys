extends AnimatableBody3D
## A portaloo on a crane cable, swinging across the road at the same steady pace,
## so a hard putt has to be timed. `at` is where the cable hangs from, and it swings
## along its own x: `length`, `swing` in degrees, `period` in seconds there and back,
## and `offset`, from 0 to 1, for where in the swing it starts.

const SIZE := Vector3(3.4, 4.6, 2.6)

var _swing := 40.0
var _period := 5.0
var _time := 0.0


func setup(piece: Piece) -> void:
	_swing = piece.number("swing", 40.0)
	_period = maxf(1.0, piece.number("period", 5.0))
	_time = piece.number("offset", 0.0) * _period
	var length := piece.number("length", 16.0)
	var middle := Vector3.DOWN * (length - SIZE.y / 2.0)
	Build.collision(self, Build.box_shape(SIZE), middle)
	Build.mesh(self, Build.box_mesh(SIZE), middle, Build.material(piece.color("2f8fa8")))
	Build.mesh(self, Build.box_mesh(Vector3(SIZE.x + 0.4, 0.4, SIZE.z + 0.4)), middle + Vector3.UP * SIZE.y / 2.0, Build.material(Color("efe6d6")))
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(1.8, 3.6, 0.1)), middle + Vector3(0, -0.2, side * SIZE.z / 2.0), Build.material(Color("efe6d6")))
	var cable := length - SIZE.y
	Build.mesh(self, Build.cylinder_mesh(0.08, cable), Vector3.DOWN * cable / 2.0, Build.material(Color("2b2f36")))
	_turn()


func _physics_process(delta: float) -> void:
	_time += delta
	_turn()


func _turn() -> void:
	rotation_degrees.z = _swing * sin(TAU * _time / _period)
