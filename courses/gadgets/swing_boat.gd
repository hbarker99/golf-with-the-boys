extends AnimatableBody3D
## A fairground swing boat that sweeps across a lane at a steady pace, so a putt has to
## be timed. `at` is where it hangs from, and it swings along its own x: `length` from
## there to the bottom of the hull, `swing` in degrees, `period` in seconds there and
## back, `offset` from 0 to 1 for where in the swing it starts, and `size` of the hull.
## With `scenery` it still swings, but nothing touches it.

const TRIM := Color("f0c24b")
const ROPE := Color("f2ece0")

var _swing := 40.0
var _period := 5.0
var _time := 0.0


func setup(piece: Piece) -> void:
	_swing = piece.number("swing", 40.0)
	_period = maxf(1.0, piece.number("period", 5.0))
	_time = piece.number("offset", 0.0) * _period
	var length := piece.number("length", 8.0)
	var size := piece.size(Vector3(4, 1.2, 2.2))
	var middle := Vector3.DOWN * (length - size.y / 2.0)
	var color := piece.color("d9574a")
	# Flat along the keel, and curling up at both ends.
	var half := size.x / 2.0
	var outline := PackedVector2Array([
		Vector2(-half * 0.7, -size.y / 2.0), Vector2(half * 0.7, -size.y / 2.0),
		Vector2(half, 0.0), Vector2(half * 1.1, size.y / 2.0), Vector2(-half * 1.1, size.y / 2.0), Vector2(-half, 0.0)])
	var hull := Build.slab(outline, size.z)
	Build.mesh(self, hull.mesh, middle, Build.material(color))
	Build.mesh(self, Build.box_mesh(Vector3(size.x * 1.15, 0.2, size.z + 0.3)), middle + Vector3.UP * size.y / 2.0, Build.material(TRIM))
	if not piece.data.get("scenery", false):
		Build.collision(self, hull.shape, middle)
	var top := middle.y + size.y / 2.0
	for side: float in [-1.0, 1.0]:
		var foot := Vector3(side * half * 0.8, top, 0)
		var rope := Build.mesh(self, Build.box_mesh(Vector3(0.15, foot.length(), 0.15)), foot / 2.0, Build.material(ROPE))
		rope.rotation.z = atan2(foot.x, -foot.y)
	_turn()


func _physics_process(delta: float) -> void:
	_time += delta
	_turn()


func _turn() -> void:
	rotation_degrees.z = _swing * sin(TAU * _time / _period)
