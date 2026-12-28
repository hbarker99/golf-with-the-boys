extends AnimatableBody3D
## A portaloo on a crane cable, swinging across the road at the same steady pace,
## so a hard putt has to be timed. `at` is where the cable hangs from, and it swings
## along its own x: `length`, `swing` in degrees, `period` in seconds there and back,
## and `offset`, from 0 to 1, for where in the swing it starts.
## If something sets it off, the cable snaps and it's gone for the rest of the hole.

const SIZE := Vector3(3.4, 4.6, 2.6)

var _swing := 40.0
var _period := 5.0
var _time := 0.0
var _length := 16.0
var _course: Course
var _snapped := false
var _drop := Vector3.ZERO


func setup(piece: Piece) -> void:
	_course = piece.course
	_swing = piece.number("swing", 40.0)
	_period = maxf(1.0, piece.number("period", 5.0))
	_time = piece.number("offset", 0.0) * _period
	_length = piece.number("length", 16.0)
	var length := _length
	var middle := Vector3.DOWN * (length - SIZE.y / 2.0)
	Build.collision(self, Build.box_shape(SIZE), middle)
	var cabin := Build.mesh(self, Build.box_mesh(SIZE), middle, Build.material(piece.color("2f8fa8")))
	cabin.set_meta("model", "portaloo")
	var cable := length - SIZE.y - 1.2
	Build.mesh(self, Build.cylinder_mesh(0.08, cable), Vector3.DOWN * cable / 2.0, Build.material(Color("2b2f36")))
	_turn()


func trigger() -> void:
	if _snapped:
		return
	_snapped = true
	# Off to whichever side it's on, so it clears the road on its way down.
	_drop = basis.x * (9.0 if rotation_degrees.z >= 0.0 else -9.0)
	for shape: CollisionShape3D in find_children("*", "CollisionShape3D", true, false):
		shape.set_deferred("disabled", true)


func _physics_process(delta: float) -> void:
	if not _snapped:
		_time += delta
		_turn()
		return
	_drop += Vector3.DOWN * 14.0 * delta
	position += _drop * delta
	if global_position.y < _length:
		_course.boom.emit(global_position + Vector3.DOWN * _length, false)
		queue_free()


func _turn() -> void:
	rotation_degrees.z = _swing * sin(TAU * _time / _period)
