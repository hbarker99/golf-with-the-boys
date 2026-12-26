extends AnimatableBody3D
## A cage on a chain, swinging at a steady pace. `at` is where the chain hangs from, and
## it swings along its own x: `length` from there to the bottom of the cage, `swing` in
## degrees, `period` in seconds there and back, and `offset`, from 0 to 1, for where in
## the swing it starts. `radius` is the cage's.

const TALL := 4.6

var _swing := 13.0
var _period := 5.0
var _time := 0.0


func setup(piece: Piece) -> void:
	_swing = piece.number("swing", 13.0)
	_period = maxf(1.0, piece.number("period", 5.0))
	_time = piece.number("offset", 0.0) * _period
	var length := piece.number("length", 19.0)
	var radius := piece.number("radius", 1.6)
	var shape := CylinderShape3D.new()
	shape.radius = radius + 0.1
	shape.height = TALL
	Build.collision(self, shape, Vector3.DOWN * (length - TALL / 2.0))
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var top := Vector3.DOWN * (length - TALL)
	bones.chain(self, Vector3.ZERO, top + Vector3.UP * 0.8, 0.0, 0.2)
	var posts := []
	for i in 9:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0) * radius
		posts.append(Transform3D(Basis(), top + out + Vector3.DOWN * TALL / 2.0))
		bones.rod(self, top + Vector3.UP * 0.9, top + out, 0.11, bones.RUST, "metal")
	bones.many(self, Build.cylinder_mesh(0.12, TALL), posts, bones.RUST, "metal")
	var hoop := TorusMesh.new()
	hoop.inner_radius = radius - 0.12
	hoop.outer_radius = radius + 0.12
	hoop.rings = 12
	hoop.ring_segments = 5
	for down: float in [0.0, TALL * 0.45]:
		bones.mesh(self, hoop, Transform3D(Basis(), top + Vector3.DOWN * down), bones.RUST, "metal")
	bones.mesh(self, Build.cylinder_mesh(radius + 0.1, 0.7), Transform3D(Basis(), top + Vector3.DOWN * (TALL - 0.35)), bones.IRON, "metal")
	# Whoever was left in it.
	var seat := top + Vector3.DOWN * (TALL - 0.85)
	bones.torso(self, seat + Vector3(0, 0, 0.5), seat + Vector3(0, 1.6, 0.7), Vector3.RIGHT, 0.5)
	bones.skull(self, seat + Vector3(0, 2.15, 0.4), Vector3(0.2, -0.3, -1), 0.5)
	for side: float in [-1.0, 1.0]:
		bones.limb(self, seat + Vector3(0.3 * side, 0, 0.3), seat + Vector3(0.5 * side, 0.7, -0.7), 0.1)
		bones.limb(self, seat + Vector3(0.5 * side, 0.7, -0.7), seat + Vector3(0.5 * side, 0, -1.1), 0.1)
	_turn()


func _physics_process(delta: float) -> void:
	_time += delta
	_turn()


func _turn() -> void:
	rotation_degrees.z = _swing * sin(TAU * _time / _period)
