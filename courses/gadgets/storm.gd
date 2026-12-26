extends Area3D
## A storm on a big planet. It swallows a ball that rolls or lands in it, spins it
## round for a moment, then throws it off with `throw`, `[x, y, z]` in metres a second,
## up to `wobble` degrees off. `at` is the ground under its middle, and `radius` its size.

const SPINNING := 1.1

var _course: Course
var _throw := Vector3.ZERO
var _wobble := 4.0
var _radius := 5.0
var _swirl: Node3D
var _inside := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", 5.0)
	_throw = Piece.to_vector(piece.data.get("throw"), Vector3.UP * 15.0)
	_wobble = piece.number("wobble", 4.0)
	collision_mask = Build.LOOSE
	var shape := SphereShape3D.new()
	shape.radius = _radius
	Build.collision(self, shape)
	_swirl = Node3D.new()
	add_child(_swirl)
	var paint := Build.material(piece.color("d8503f"), 0.3)
	for i in 3:
		var ring := TorusMesh.new()
		ring.outer_radius = _radius * (1.0 - i * 0.28)
		ring.inner_radius = ring.outer_radius - 0.5
		Build.mesh(_swirl, ring, Vector3.UP * (0.1 + i * 0.5), paint)
	for i in 12:
		var out := Vector3(_radius * (0.35 + 0.05 * i), 0.4 + 0.08 * i, 0).rotated(Vector3.UP, i * 0.9)
		var puff := Build.mesh(_swirl, Build.box_mesh(Vector3(0.4, 0.3, 1.8)), out, paint)
		puff.rotation.y = i * 0.9
	body_entered.connect(_swallow)


func _swallow(body: Node3D) -> void:
	if body is Ball and not body.held and not _inside.has(body):
		body.hold()
		_inside[body] = {"time": 0.0, "from": to_local(body.global_position)}
		_course.whoosh.emit(global_position)


func _physics_process(delta: float) -> void:
	_swirl.rotate_y(delta * 2.5)
	for ball: Variant in _inside.keys():
		if not is_instance_valid(ball):
			_inside.erase(ball)
			continue
		var now: Dictionary = _inside[ball]
		now.time += delta
		var part := clampf(now.time / SPINNING, 0.0, 1.0)
		var from: Vector3 = now.from
		var flat := Vector3(from.x, 0, from.z) * (1.0 - part)
		var up := lerpf(from.y, 2.5, part)
		ball.global_position = to_global(flat.rotated(Vector3.UP, part * TAU * 1.5) + Vector3.UP * up)
		if part >= 1.0:
			_inside.erase(ball)
			var off := deg_to_rad(_wobble)
			var way := _throw.rotated(Vector3.RIGHT, _course.dice.randf_range(-off, off))
			ball.release(way.rotated(Vector3.UP, _course.dice.randf_range(-off, off)))
			_course.whoosh.emit(global_position)
