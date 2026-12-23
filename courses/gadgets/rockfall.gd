extends Node3D
## A volcano that only throws rocks at `spots`, a list of [x, z], and each one once.
## The spots are picked so that there is still a way past when every rock is down.
## `wait` is [soonest, latest] in seconds between rocks.

const WOBBLE := 0.4

var _course: Course
var _volcano := Hazards.Volcano.new()
var _spots: Array = []
var _between := [15.0, 45.0]
var _wait := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_between = piece.data.get("wait", _between)
	_spots = piece.data.get("spots", []).duplicate()
	_volcano.course = _course
	add_child(_volcano)
	_wait = _next()


func _ready() -> void:
	# Godot turns this back on as the volcano gets ready, which is just before this.
	_volcano.set_physics_process(false)


func _next() -> float:
	return _course.dice.randf_range(_between[0], _between[1])


func _physics_process(delta: float) -> void:
	if _course.calm or _spots.is_empty():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = _next()
	var spot: Array = _spots.pop_at(_course.dice.randi() % _spots.size())
	_volcano.throw(Vector2(
		spot[0] + _course.dice.randf_range(-WOBBLE, WOBBLE),
		spot[1] + _course.dice.randf_range(-WOBBLE, WOBBLE)))
