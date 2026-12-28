extends Node3D
## A lifeboat hanging over the side of a ship, swinging to and fro. Smash your ball into it
## and it swings right round the outside with you in it, and throws you to `to`, [x, y, z],
## give or take `spread` metres. Miss, and there is only sea. `at` is where it hangs,
## level with the top of its side, and it swings along its own z: `swing` in metres,
## `period` in seconds there and back. `round` is how far out and along it takes you, [x, z].

const ROPE := 3.6
const CARRIES := 2.0

var _course: Course
var _lob: GDScript
var _to := Vector3.ZERO
var _spread := 2.0
var _swing := 3.0
var _period := 4.0
var _round := Vector3(-5, 0, -14)
var _boat: AnimatableBody3D
var _inside: Area3D
var _ropes: Array[MeshInstance3D] = []
var _aboard: Array[Dictionary] = []
## Seconds until it can pick anyone up again, so that it doesn't catch what it throws.
var _rest := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_lob = _course.gadget("lob.gd")
	_to = Piece.to_vector(piece.data.get("to", [0, 0, 0]), Vector3.ZERO)
	_spread = piece.number("spread", 2.0)
	_swing = piece.number("swing", 3.0)
	_period = piece.number("period", 4.0)
	var out: Array = piece.data.get("round", [-5, -14])
	_round = Vector3(out[0], 0, out[1])
	_boat = AnimatableBody3D.new()
	_boat.sync_to_physics = false
	add_child(_boat)
	var paint := Build.material(piece.color("ff8f2e"))
	var white := Build.material(Color.WHITE)
	Build.mesh(_boat, Build.box_mesh(Vector3(2.4, 0.2, 5.0)), Vector3(0, -1.3, 0), paint)
	for side: float in [-1.0, 1.0]:
		Build.mesh(_boat, Build.box_mesh(Vector3(0.18, 1.3, 5.0)), Vector3(side * 1.25, -0.7, 0), paint).rotation.z = -side * 0.12
		Build.mesh(_boat, Build.box_mesh(Vector3(0.26, 0.2, 5.1)), Vector3(side * 1.33, -0.05, 0), white)
	# The far end stops you, and the near one is low enough to get in over.
	Build.mesh(_boat, Build.box_mesh(Vector3(2.5, 1.9, 0.2)), Vector3(0, -0.45, -2.5), paint)
	Build.collision(_boat, Build.box_shape(Vector3(2.5, 1.9, 0.2)), Vector3(0, -0.45, -2.5))
	Build.collision(_boat, Build.box_shape(Vector3(2.5, 0.2, 5.0)), Vector3(0, -1.35, 0))
	for z: float in [-1.6, 0.6]:
		Build.mesh(_boat, Build.box_mesh(Vector3(2.3, 0.12, 0.5)), Vector3(0, -0.45, z), white)
	for z: float in [-2.2, 2.2]:
		_ropes.append(Build.mesh(self, Build.cylinder_mesh(0.05, 1.0), Vector3.ZERO, white))
		# The arms it hangs from, reaching out from the deck.
		Build.mesh(self, Build.cylinder_mesh(0.12, ROPE + 3.0), Vector3(3.0, ROPE / 2.0 - 1.4, z), white)
		Build.mesh(self, Build.box_mesh(Vector3(3.2, 0.24, 0.24)), Vector3(1.5, ROPE, z), white)
	# A bit bigger than the boat, so that a ball that hits any part of it gets in.
	_inside = Build.area(_boat, Vector3(0, -0.4, 0.4), Build.box_shape(Vector3(3.2, 2.8, 6.0)))


func _physics_process(delta: float) -> void:
	var hang := Vector3(0, 0, sin(TAU * _course.clock / _period) * _swing)
	_rest -= delta
	_boat.collision_layer = Build.SOLID if _rest <= 0.0 and _aboard.is_empty() else 0
	for body in _inside.get_overlapping_bodies():
		if body is Ball and not body.held and _rest <= 0.0:
			body.hold()
			var off := Vector3(_course.dice.randf_range(-1, 1), 0, _course.dice.randf_range(-1, 1)) * _spread
			_aboard.append({"ball": body, "left": CARRIES, "off": off})
			_course.announce(self, &"creak")
	var part := 0.0
	if not _aboard.is_empty():
		part = 1.0 - maxf(0.0, _aboard[0].left) / CARRIES
	# Out over the sea and forwards, then back by itself once it is empty.
	var target := hang.lerp(_round, smoothstep(0.0, 1.0, part)) + Vector3.RIGHT * _round.x * sin(part * PI) + Vector3.UP * part * 1.5
	_boat.position = target if part > 0.0 else _boat.position.lerp(hang, 1.0 - exp(-3.0 * delta)) if _boat.position.distance_to(hang) > 0.6 else hang
	_boat.rotation.x = -_boat.position.z * 0.05
	for i in 2:
		var hook := Vector3(0, ROPE, [-2.2, 2.2][i])
		var end: Vector3 = _boat.transform * Vector3(0, 0, [-2.2, 2.2][i])
		_ropes[i].position = (hook + end) / 2.0
		_ropes[i].basis = Basis(Quaternion(Vector3.UP, (hook - end).normalized())).scaled_local(Vector3(1, hook.distance_to(end), 1))
	for each in _aboard.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_aboard.erase(each)
			continue
		each.left -= delta
		each.ball.global_position = _boat.global_transform * Vector3(0, -0.6, 0)
		if each.left <= 0.0:
			_aboard.erase(each)
			_rest = 1.5
			_boat.collision_layer = 0
			var from: Vector3 = _boat.global_transform * Vector3(0, 1.4, 0)
			each.ball.global_position = from
			each.ball.release(_lob.through_air(from, _to + each.off, 1.9))
			_course.announce(self, &"creak")


func creak() -> void:
	_course.whoosh.emit(_boat.global_position)
