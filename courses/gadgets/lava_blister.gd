extends Node3D
## A bubble of lava under a thin crust. It throws off any ball that touches it, at least
## as fast as it came, and then it is flat for `flat` seconds until it swells up again.
## Whatever is lying on it by then gets tipped off, always uphill. `at` is the floor
## under its middle, and `radius` how big it gets.

const SWELL := 1.2

var _course: Course
var _radius := 1.6
var _flat := 10.0
var _lump: Lump
var _look: Node3D
var _wait := 0.0
var _shape: CollisionShape3D


class Lump extends StaticBody3D:
	var bumped := false
	func bump() -> void:
		bumped = true


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", 1.6)
	_flat = piece.number("flat", 10.0)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	_lump = Lump.new()
	_lump.add_to_group("bumpers")
	add_child(_lump)
	var ball := SphereShape3D.new()
	ball.radius = _radius
	_shape = Build.collision(_lump, ball)
	bones.mesh(self, Build.cylinder_mesh(_radius * 1.15, 0.04), Transform3D(Basis(), Vector3.UP * 0.02), Color("3a2230"), "rock")
	_look = Node3D.new()
	add_child(_look)
	bones.ball(_look, Vector3.ZERO, _radius, Color("ff7a28"), "glow")
	for i in 10:
		var way := Vector3.UP.rotated(Vector3.RIGHT, 0.2 + 0.4 * (i % 4)).rotated(Vector3.UP, i * 2.4)
		bones.ball(_look, way * _radius * 0.88, _radius * 0.26, Color("3a2230"), "rock")


func _physics_process(delta: float) -> void:
	if _lump.bumped:
		_lump.bumped = false
		_wait = _flat + SWELL
		_shape.set_deferred("disabled", true)
		_course.whoosh.emit(global_position)
		_burst_onwards()
	if _wait <= 0.0:
		var pulse := 1.0 + 0.03 * sin(Time.get_ticks_msec() * 0.004 + position.x)
		_look.scale = Vector3(pulse, 2.0 - pulse, pulse)
		return
	_wait -= delta
	var size := smoothstep(SWELL, 0.0, _wait)
	if _wait > _flat:
		size = maxf(0.0, (_wait - _flat - SWELL + 0.25) / 0.25)
	_look.scale = Vector3(lerpf(1.0, 1.05, size), maxf(0.02, size), lerpf(1.0, 1.05, size))
	if _wait <= 0.0:
		_shape.disabled = false
		_tip_off()


## It never costs anybody ground: whatever it was about to throw down the road goes up it.
func _burst_onwards() -> void:
	var onwards := -global_basis.z
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.global_position.distance_to(global_position) > _radius + 1.0:
			continue
		var back := ball.linear_velocity.dot(onwards)
		if back < 0.0:
			ball.linear_velocity -= onwards * back * 1.7


func _tip_off() -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var away := ball.global_position - global_position
		if ball.held or away.length() > _radius + Ball.RADIUS:
			continue
		var side := global_basis.x * signf(away.dot(global_basis.x)) * 0.35
		var way := (-global_basis.z + side).normalized()
		ball.place(global_position + way * (_radius + 0.4) + Vector3.UP * 0.5)
		ball.launch(way * 7.0 + Vector3.UP * 3.0)
