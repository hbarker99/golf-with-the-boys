extends AnimatableBody3D
## A prisoner reaching out through the bars and sweeping for your ball. `at` is where
## the arm comes through the wall, half a metre above the floor. It reaches `length`
## along its own +x and sweeps `sweep` degrees to either side.

const THICK := 0.42

var _sweep := 34.0
var _period := 5.0
var _time := 0.0
var _hand: Node3D


func setup(piece: Piece) -> void:
	_sweep = piece.number("sweep", 34.0)
	_period = maxf(1.0, piece.number("period", 5.0))
	_time = piece.number("offset", 0.0) * _period
	var length := piece.number("length", 5.0)
	# There is room to roll under his shoulder, so that nobody gets pinned against the wall.
	Build.collision(self, Build.box_shape(Vector3(length - 1.1, 0.9, THICK)), Vector3(length / 2.0 + 0.55, 0, 0))
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var elbow := Vector3(length * 0.48, 0.35, 0)
	var wrist := Vector3(length * 0.84, -0.1, 0)
	bones.limb(self, Vector3(-0.8, 0.5, 0), elbow, 0.17)
	bones.limb(self, elbow, wrist, 0.14)
	for i in 5:
		var way := Vector3(1, -0.1, 0.38 * (i - 2)).normalized()
		bones.rod(self, wrist, wrist + way * 0.5, 0.09)
		bones.rod(self, wrist + way * 0.5, wrist + way * 0.8 + Vector3.DOWN * 0.25, 0.075)
	# The rest of him stays behind the bars.
	bones.torso(piece, Vector3(-1.6, -0.2, -0.9), Vector3(-1.5, 1.7, -0.9), Vector3.BACK)
	bones.skull(piece, Vector3(-1.35, 2.4, -0.9), Vector3(1, -0.2, 0.3), 0.7)
	_turn()


func _physics_process(delta: float) -> void:
	_time += delta
	_turn()


func _turn() -> void:
	# A slow reach one way and a quick swipe back.
	var phase := fposmod(_time / _period, 1.0)
	var along := smoothstep(0.0, 0.62, phase) - smoothstep(0.7, 0.92, phase)
	rotation_degrees.y = lerpf(-_sweep, _sweep, along)
