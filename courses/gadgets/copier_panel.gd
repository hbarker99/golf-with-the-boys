extends Node3D
## The buttons of a photocopier. The round ones kick balls off and put a number on the
## display. The green START button throws a ball to `to`, [x, y, z] in the course, in
## `seconds`. `buttons` is where they are, [x, z] from the piece, and `start` where the
## green one is. `radius` is how big they are. `display` is the middle
## of the screen, which faces the piece's own positive z, and its size: [x, y, z, width, height].

const HIGH := 0.55

class Key extends StaticBody3D:
	var pressed: Callable
	func bump() -> void:
		pressed.call()

var _course: Course
var _to := Vector3.ZERO
var _seconds := 1.9
var _radius := 0.85
var _keys: Array[MeshInstance3D] = []
var _down: Array[float] = []
var _start: Area3D
var _text: Label3D
var _typed := ""
var _wait := 0.0
var _busy := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_to = Piece.to_vector(piece.data.get("to"), Vector3.ZERO)
	_seconds = piece.number("seconds", _seconds)
	_radius = piece.number("radius", _radius)
	var places: Array = piece.data.get("buttons", [])
	for i in places.size():
		_key(Vector3(places[i][0], 0, places[i][1]), Color("fff6e0"), i)
	var start: Array = piece.data.get("start", [0, 0])
	var at := Vector3(start[0], 0, start[1])
	_keys.append(Build.mesh(self, Build.cylinder_mesh(_radius * 1.3, 0.16), at + Vector3.UP * 0.08, Build.material(Color("3fae5a"), 0.4)))
	_down.append(0.0)
	var circle := CylinderShape3D.new()
	circle.radius = _radius * 1.3
	circle.height = 0.8
	_start = Build.area(self, at + Vector3.UP * 0.4, circle)
	var show: Array = piece.data.get("display", [0, 1.5, 0, 6, 2])
	var screen := Node3D.new()
	screen.position = Vector3(show[0], show[1], show[2])
	add_child(screen)
	Build.mesh(screen, Build.box_mesh(Vector3(show[3], show[4], 0.06)), Vector3.ZERO, Build.material(Color("a8dba0"), 0.3)).add_to_group("lamp")
	_text = Label3D.new()
	_text.font_size = 96
	_text.pixel_size = 0.0084
	_text.outline_size = 0
	_text.modulate = Color("16321a")
	_text.position.z = 0.05
	_text.text = "PAPER JAM\nagain"
	screen.add_child(_text)


func _key(at: Vector3, color: Color, number: int) -> void:
	var key := Key.new()
	key.add_to_group("bumpers")
	key.position = at
	add_child(key)
	var shape := CylinderShape3D.new()
	shape.radius = _radius
	shape.height = HIGH
	Build.collision(key, shape, Vector3.UP * HIGH / 2.0)
	_keys.append(Build.mesh(key, Build.cylinder_mesh(_radius, HIGH), Vector3.UP * HIGH / 2.0, Build.material(color)))
	_down.append(0.0)
	key.pressed = func() -> void: _course.announce(self, &"press", [number])


func press(number: int) -> void:
	_down[number] = 1.0
	_typed = (_typed + str((number + 1) % 10)).right(8)
	_wait = 6.0
	_text.text = "COPIES:\n" + _typed


func go(at: Vector3) -> void:
	_down[-1] = 1.0
	_text.text = "COPYING\n" + (_typed if _typed != "" else "1") + (" balls" if _typed.length() > 1 or _typed not in ["", "1"] else " ball")
	_typed = ""
	_wait = 6.0
	_course.whoosh.emit(at)


func _physics_process(delta: float) -> void:
	_busy = maxf(0.0, _busy - delta)
	for i in _keys.size():
		_down[i] = move_toward(_down[i], 0.0, delta * 4.0)
		_keys[i].position.y = (HIGH / 2.0 if i < _keys.size() - 1 else 0.08) - _down[i] * 0.3 * (1.0 if i < _keys.size() - 1 else 0.3)
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_typed = ""
			_text.text = "PAPER JAM\nagain"
	for body in _start.get_overlapping_bodies():
		var ball := body as Ball
		if ball and not ball.held and _busy <= 0.0:
			_busy = 0.3
			var feed: Script = load(_course.gadget_folder.path_join("paper_feed.gd"))
			feed.toss(ball, _to, _seconds)
			_course.announce(self, &"go", [ball.global_position])
