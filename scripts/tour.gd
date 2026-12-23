class_name Tour
extends Camera3D
## Shows a course off before you play it: a few moving shots, and then down to the
## ball. A course can bring its own shots in `tour`. Without them it makes some up.
##
## A shot is {"path", "look", "seconds"}: the places the camera passes through and
## the places it looks at on the way, as lists of [x, y, z].

signal finished

const LANDING_TIME := 2.4
## How far up and back the last shot starts.
const LANDING_FROM := Vector2(16.0, 13.0)
## Height of the bars along the top and bottom, as a share of the screen.
const BAR := 0.085

var active := false
## The tests that are about something else turn it off.
var on := true

var _shots: Array[Dictionary] = []
var _now := 0
var _time := 0.0
var _behind: ChaseCamera
var _landing := Transform3D.IDENTITY
var _skipped := false
var _screen: CanvasLayer
var _title: Label
var _small: Label
var _hint: Label


func _ready() -> void:
	fov = 60.0
	far = 900.0
	_screen = CanvasLayer.new()
	_screen.visible = false
	add_child(_screen)
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screen.add_child(bar)
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR
		bar.anchor_bottom = BAR if top else 1.0
	_title = _text(64, HORIZONTAL_ALIGNMENT_LEFT, -0.115 - BAR)
	_small = _text(28, HORIZONTAL_ALIGNMENT_LEFT, -0.16 - BAR)
	_hint = _text(20, HORIZONTAL_ALIGNMENT_RIGHT, -BAR * 0.72)


func _text(size: int, align: HorizontalAlignment, up: float) -> Label:
	var made := Label.new()
	made.horizontal_alignment = align
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", Hud.PAPER)
	made.add_theme_color_override("font_outline_color", Hud.INK)
	made.add_theme_constant_override("outline_size", size / 5)
	_screen.add_child(made)
	made.anchor_left = 0.04
	made.anchor_right = 0.96
	made.anchor_top = 1.0 + up
	made.anchor_bottom = made.anchor_top
	return made


## `behind` is the camera behind the ball, where it ends up.
func start(course: Course, behind: ChaseCamera, small: String) -> void:
	_shots = _own_shots(course)
	if _shots.is_empty():
		_shots = _made_up_shots(course)
	_behind = behind
	_now = 0
	_time = 0.0
	_skipped = false
	_landing = Transform3D.IDENTITY
	active = true
	_title.text = str(course.data.get("name", ""))
	_small.text = small
	_screen.visible = true
	make_current()
	_move()


## Takes effect on the next frame, so that the same press can't take a shot as well.
func skip() -> void:
	_skipped = true


func run(delta: float, pad: bool) -> void:
	_hint.text = "Any button to skip" if pad else "Any key to skip"
	_time += delta
	if _now < _shots.size() and _time >= _shots[_now].seconds:
		_time -= _shots[_now].seconds
		_now += 1
	if _skipped or (_now == _shots.size() and _time >= LANDING_TIME):
		stop()
		finished.emit()
		return
	_move()


## Drops everything at once, for when something else takes over.
func stop() -> void:
	if active:
		active = false
		_screen.visible = false
		_behind.make_current()


## How long the whole thing takes, in seconds.
func length() -> float:
	var sum := LANDING_TIME
	for shot in _shots:
		sum += shot.seconds
	return sum


func _move() -> void:
	if _now == _shots.size():
		_land()
		return
	var shot := _shots[_now]
	var part: float = _time / shot.seconds
	# Mostly steady, but gently off and gently to a stop.
	part = lerpf(part, smoothstep(0.0, 1.0, part), 0.5)
	_look(_along(shot.path, part), _along(shot.look, part))


## Swoops down from above and behind, to exactly where the usual camera is.
func _land() -> void:
	var home := _behind.global_transform
	if _landing == Transform3D.IDENTITY:
		var back := (home.basis.z * Vector3(1, 0, 1)).normalized()
		var way := back * LANDING_FROM.x + Vector3.UP * LANDING_FROM.y
		var ray := PhysicsRayQueryParameters3D.create(home.origin, home.origin + way, Build.SOLID)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			way *= maxf(0.0, (hit.position - home.origin).length() / way.length() - 0.1)
		_landing = home.translated(way)
		_landing = _landing.looking_at(home.origin - home.basis.z * 6.0)
	var part := smoothstep(0.0, 1.0, _time / LANDING_TIME)
	global_transform = _landing.interpolate_with(home, part)
	fov = lerpf(60.0, _behind.fov, part)


func _look(from: Vector3, at: Vector3) -> void:
	global_position = from
	fov = 60.0
	var way := (at - from).normalized()
	if way != Vector3.ZERO and absf(way.y) < 0.999:
		look_at(at)


## A smooth line through the points, from 0 to 1.
static func _along(points: PackedVector3Array, part: float) -> Vector3:
	if points.size() == 1:
		return points[0]
	var place := clampf(part, 0.0, 1.0) * (points.size() - 1)
	var i := mini(floori(place), points.size() - 2)
	return points[i].cubic_interpolate(points[i + 1], points[maxi(0, i - 1)], points[mini(points.size() - 1, i + 2)], place - i)


func _own_shots(course: Course) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	var given: Variant = course.data.get("tour", [])
	if not given is Array:
		return found
	for each: Variant in given:
		if not each is Dictionary:
			continue
		var path := _points(each.get("path"))
		var look := _points(each.get("look"))
		if path.is_empty() or look.is_empty():
			course.problem.emit("A shot in the tour needs a path and somewhere to look")
			continue
		found.append({"path": path, "look": look, "seconds": clampf(float(each.get("seconds", 4.0)), 0.5, 30.0)})
	return found


## Takes a list of places, or just the one.
static func _points(from: Variant) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not from is Array or from.is_empty():
		return points
	for each: Variant in (from if from[0] is Array else [from]):
		points.append(Piece.to_vector(each, Vector3.ZERO))
	return points


## Round the whole course, then along it from tee to flag.
func _made_up_shots(course: Course) -> Array[Dictionary]:
	var route := PackedVector3Array()
	for i in maxi(1, course.spot_count()):
		route.append(course.spot(i).at)
	for id: String in course.pieces:
		var piece: Piece = course.pieces[id]
		if piece.data.type == "green":
			var cup: Array = piece.data.get("cup", [0, 0])
			route.append(piece.to_global(Vector3(cup[0], 0.5, cup[1])))
			break
	var box := AABB(route[0], Vector3.ZERO)
	for point in route:
		box = box.expand(point)
	var middle := box.get_center()
	var reach := clampf(box.size.length() * 0.75, 16.0, 120.0)
	var round_it := PackedVector3Array()
	var start_at := deg_to_rad(float(course.spot(0).yaw) + 60.0)
	for i in 5:
		round_it.append(middle + Vector3(0, reach * 0.5, reach).rotated(Vector3.UP, start_at - i * 0.32))
	var shots: Array[Dictionary] = [{"path": round_it, "look": PackedVector3Array([middle]), "seconds": 5.0}]
	if route.size() > 1:
		var over := PackedVector3Array()
		var ahead := PackedVector3Array()
		var far := 0.0
		for i in route.size() - 1:
			var way := (route[i + 1] - route[i]) * Vector3(1, 0, 1)
			over.append(route[i] + Vector3.UP * 7.0 - way.normalized() * 6.0)
			ahead.append(route[i + 1])
			far += way.length()
		var last := route[-1]
		var home := (route[-2] - last) * Vector3(1, 0, 1)
		over.append(last + home.normalized() * 8.0 + Vector3.UP * 4.0)
		ahead.append(last + Vector3.UP)
		shots.append({"path": over, "look": ahead, "seconds": clampf(far / 28.0, 3.5, 9.0)})
	return shots
