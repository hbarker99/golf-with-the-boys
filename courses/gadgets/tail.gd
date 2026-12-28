extends AnimatableBody3D
## A dragon's tail that sweeps low across the road and back. `at` is where it
## joins the dragon. It reaches along +x, `sweep` degrees to either side.

var _sweep := 30.0
var _period := 5.0
var _time := 0.0


func setup(piece: Piece) -> void:
	_sweep = piece.number("sweep", 30.0)
	_period = maxf(1.0, piece.number("period", 5.0))
	var length := piece.number("length", 11.0)
	var skin := Build.material(Color("4e9a86"))
	const PARTS := 5
	for i in PARTS:
		var part := length / PARTS
		var thick := lerpf(1.15, 0.45, float(i) / PARTS)
		var thin := lerpf(1.15, 0.45, float(i + 1) / PARTS)
		# Lowered as it gets thinner, so that a ball can't slip under the tip.
		var middle := Vector3((i + 0.5) * part, -(1.15 - thick) * 0.45, 0)
		var bit := Build.collision(self, Build.cone_shape(thick, part * 1.1, thin), middle)
		bit.rotation_degrees.z = -90.0
		var look := Build.mesh(self, Build.cylinder_mesh(thick, part * 1.1, thin), middle, skin)
		look.rotation_degrees.z = -90.0
		var spike := Build.mesh(self, Build.cylinder_mesh(0.3, 0.9, 0.0), middle + Vector3.UP * (thick + 0.25), Build.material(Color("c85a5a")))
		spike.name = "Spike%d" % i


func _physics_process(delta: float) -> void:
	_time += delta
	rotation_degrees.y = _sweep * sin(TAU * _time / _period)
