extends Area3D
## A hatch in the floor of a space station that opens and shuts. A ball that is on it while
## it is open gets blown out into space, goes round the outside, and comes back in through
## the hatch at `to`, `[x, y, z]`, rolling at `out`, `[x, y, z]` metres a second. It is open
## for `open` of every `seconds`, `late` seconds behind the clock. `round` is the middle of
## the station, which the ball goes round.

const WIDE := 1.5
const DEEP := 1.9

var _course: Course
var _to := Vector3.ZERO
var _out := Vector3.ZERO
var _round := Vector3.ZERO
var _open := 1.8
var _seconds := 5.0
var _late := 0.0
var _doors: Array[Node3D] = []
var _lamp: StandardMaterial3D
var _outside := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_to = Piece.to_vector(piece.data.get("to"), piece.global_position)
	_out = Piece.to_vector(piece.data.get("out"), Vector3.ZERO)
	_round = Piece.to_vector(piece.data.get("round"), Vector3.ZERO)
	_open = piece.number("open", _open)
	_seconds = piece.number("seconds", _seconds)
	_late = piece.number("late", 0.0)
	collision_mask = Build.LOOSE
	Build.collision(self, Build.box_shape(Vector3(WIDE * 2.0, 0.5, DEEP * 2.0)), Vector3.UP * 0.25)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color("05060c")
	Build.mesh(self, Build.box_mesh(Vector3(WIDE * 2.0, 0.02, DEEP * 2.0)), Vector3.UP * 0.012, black).set_meta("clay_done", true)
	_lamp = Build.material(Color("63d06a"), 1.0)
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.22, 0.05, DEEP * 2.0 + 0.4)), Vector3(side * (WIDE + 0.1), 0.02, 0), Build.material(Color("e8b04a")))
		Build.mesh(self, Build.box_mesh(Vector3(WIDE * 2.0, 0.05, 0.22)), Vector3(0, 0.02, side * (DEEP + 0.1)), Build.material(Color("e8b04a")))
		Build.mesh(self, Build.sphere_mesh(0.2, 12), Vector3(side * (WIDE + 0.1), 0.08, DEEP + 0.1), _lamp).set_meta("clay_done", true)
		var door := Build.mesh(self, Build.box_mesh(Vector3(WIDE, 0.03, DEEP * 2.0)), Vector3.ZERO, Build.material(Color("9aa6b4")))
		door.set_meta("side", side)
		_doors.append(door)


func _how_open() -> float:
	var part := fposmod(_course.clock - _late, _seconds)
	return smoothstep(0.0, 0.25, part) * (1.0 - smoothstep(_open - 0.25, _open, part))


func _physics_process(delta: float) -> void:
	var open := _how_open()
	for door in _doors:
		var side: float = door.get_meta("side")
		door.scale.x = maxf(0.02, 1.0 - open)
		door.position = Vector3(side * WIDE * (1.0 - door.scale.x * 0.5), 0.03, 0)
	var color := Color("63d06a") if open > 0.5 else Color("e0503f")
	_lamp.albedo_color = color
	_lamp.emission = color
	if open > 0.5:
		for body in get_overlapping_bodies():
			if body is Ball and not body.held and not _outside.has(body):
				body.hold()
				_outside[body] = {"time": 0.0, "from": body.global_position}
				_course.announce(self, &"gust", [body.global_position])
	for ball: Variant in _outside.keys():
		if is_instance_valid(ball):
			_carry(ball, delta)
		else:
			_outside.erase(ball)


func gust(at: Vector3) -> void:
	_course.whoosh.emit(at)


## Round the outside, further out in the middle of the way.
func _carry(ball: Ball, delta: float) -> void:
	var trip: Dictionary = _outside[ball]
	trip.time += delta
	var from: Vector3 = trip.from
	var part := clampf(trip.time / 2.6, 0.0, 1.0)
	var one := from - _round
	var two := _to - _round
	var middle := Vector3(lerpf(one.x, two.x, part), 0, 0)
	one.x = 0.0
	two.x = 0.0
	var way := one.normalized().slerp(two.normalized(), part)
	ball.global_position = _round + middle + way * (lerpf(one.length(), two.length(), part) + 9.0 * sin(PI * part))
	if part >= 1.0:
		_outside.erase(ball)
		ball.global_position = _to
		ball.release(_out)
		gust(_to)
