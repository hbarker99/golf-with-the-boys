extends AnimatableBody3D
## A heavy ball on a cable that swings from side to side along its own x. `at` is
## where the cable hangs from: `length`, `radius`, `swing` in degrees and `period`.

var _swing := 30.0
var _period := 4.0
var _time := 0.0


func setup(piece: Piece) -> void:
	_swing = piece.number("swing", 30.0)
	_period = maxf(1.0, piece.number("period", 4.0))
	var length := piece.number("length", 12.0)
	var shape := SphereShape3D.new()
	shape.radius = piece.number("radius", 1.6)
	Build.collision(self, shape, Vector3.DOWN * length)
	Build.mesh(self, Build.sphere_mesh(shape.radius, 20), Vector3.DOWN * length, Build.material(piece.color("3a322c")))
	Build.mesh(self, Build.cylinder_mesh(0.08, length), Vector3.DOWN * length / 2.0, Build.material(Color("2b2f36")))


func _physics_process(delta: float) -> void:
	_time += delta
	rotation_degrees.z = _swing * sin(TAU * _time / _period)
