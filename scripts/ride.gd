class_name Ride
extends Camera3D
## Takes everyone from one hole to the next, if the course has something to do it
## with, like the pier's boat. That is a gadget in the group "ride" with:
##   to: String                                 the course it goes to, or "" to go nowhere in particular
##   board(color: Color, from: Vector3)         a ball has gone in, and gets on
##   leave(camera: Camera3D)                    off it goes, moving the camera as it likes
##   signal arrived                             everyone is at the next tee

## After this many seconds it counts as arrived, whatever it is up to.
const TOO_LONG := 30.0
const GLIDE := 1.0

enum Part { NONE, RIDING, WAITING, LANDING }

## From leaving until the next hole is ready to play.
var active: bool:
	get: return _part != Part.NONE

## The next hole is there, and the picture is gliding to the ball.
var landing: bool:
	get: return _part == Part.LANDING

var _part := Part.NONE
var _time := 0.0
var _skipped := false
var _arrived := false
var _what: Node
var _then: Callable
var _behind: ChaseCamera
var _glide_from := Transform3D.IDENTITY
var _wide := 65.0
var _screen: Letterbox


func _ready() -> void:
	far = 900.0
	_screen = Letterbox.new()
	add_child(_screen)


## What goes from this course to that one, or null.
static func find(course: Course, to: String) -> Node:
	for each in _all(course):
		if str(each.get("to")) == to:
			return each
	return null


## For playing alone: whatever goes to one of these courses, or else nowhere in particular.
static func find_any(course: Course, courses: PackedStringArray) -> Node:
	for each in _all(course):
		if str(each.get("to")) in courses:
			return each
	return find(course, "")


static func _all(course: Course) -> Array[Node]:
	return course.get_tree().get_nodes_in_group("ride").filter(func(each: Node) -> bool:
		return course.is_ancestor_of(each) and not each.is_queued_for_deletion() \
			and each.has_method("board") and each.has_method("leave") and each.has_signal("arrived"))


## `then` is called once it is over, to open the next hole. The picture stays
## where the ride left it until `land` or `stop`.
func start(what: Node, title: String, small: String, then: Callable) -> void:
	_what = what
	_then = then
	_part = Part.RIDING
	_time = 0.0
	_skipped = false
	_arrived = false
	var now := get_viewport().get_camera_3d()
	global_transform = now.global_transform
	fov = now.fov
	make_current()
	_screen.open(title, small)
	what.connect("arrived", _on_arrived, CONNECT_ONE_SHOT)
	what.call("leave", self)


func _on_arrived() -> void:
	_arrived = true


## Whatever hides this place goes see-through. Null when there is no such place, which is
## up to the ride: it can have an `in_sight` for when it comes down behind a wall.
func in_sight() -> Variant:
	if active and not landing and is_instance_valid(_what):
		return _what.get("in_sight")
	return null


## Takes effect on the next frame, so that the same press can't take a shot as well.
func skip() -> void:
	_skipped = true


## Glides from wherever the ride ended to the camera behind the ball.
func land(behind: ChaseCamera) -> void:
	_behind = behind
	_glide_from = global_transform
	_wide = fov
	_part = Part.LANDING
	_time = GLIDE if _skipped else 0.0


## True on the frame that the next hole can start.
func run(delta: float, pad: bool) -> bool:
	_screen.set_pad(pad)
	_time += delta
	match _part:
		Part.RIDING:
			# It can vanish, when its file changes while it is out.
			if _skipped or _arrived or _time > TOO_LONG or not is_instance_valid(_what) or not _what.is_inside_tree():
				_part = Part.WAITING
				if is_instance_valid(_what) and _what.is_connected("arrived", _on_arrived):
					_what.disconnect("arrived", _on_arrived)
				_then.call()
		Part.LANDING:
			var part := 1.0 if _skipped else smoothstep(0.0, 1.0, _time / GLIDE)
			global_transform = _glide_from.interpolate_with(_behind.global_transform, part)
			fov = lerpf(_wide, _behind.fov, part)
			if part >= 1.0:
				stop(_behind)
				return true
	return false


func stop(back: Camera3D) -> void:
	if active:
		_part = Part.NONE
		_screen.visible = false
		back.make_current()
