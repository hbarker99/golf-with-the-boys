extends Node3D
## In `odds` of games the game glitches: on one shot, somewhere from the third to the
## seventh, gravity turns over and the ball rolls along the glass, `size` big, until it has
## nearly stopped or `most` seconds are up. Then it falls back down.

var _course: Course
var _size := Vector3(90, 1, 60)
var _most := 4.0
var _shot := -1
var _count := 0
var _counted := -9.0
var _still := {}
var _up := {}
var _glass: StaticBody3D
var _words: Label3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_most = piece.number("most", 4.0)
	if _course.happens(piece.id, piece.number("odds", 0.12)):
		_shot = _course.dice.randi_range(3, 7)
	_glass = StaticBody3D.new()
	_glass.collision_layer = 0
	add_child(_glass)
	Build.collision(_glass, Build.box_shape(_size), Vector3.UP * _size.y / 2.0)
	_words = Build.label(self, Vector3(0, -2, 0), "", 400)


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var id := ball.get_instance_id()
		if not ball.held and _still.get(id, false) and ball.linear_velocity.length() > 1.0 and _course.clock > _counted + 1.5:
			_counted = _course.clock
			_count += 1
			if _count == _shot:
				_up[id] = _course.clock
				ball.flip_gravity()
				_course.announce(self, &"glitch", [true])
		_still[id] = ball.settled
		if _up.has(id) and not ball.held:
			var been: float = _course.clock - float(_up[id])
			if been > _most or (been > 1.2 and ball.linear_velocity.length() < 1.5):
				_up.erase(id)
				ball.flip_gravity()
				_course.announce(self, &"glitch", [false])


func glitch(on: bool) -> void:
	_glass.collision_layer = Build.SOLID if on else 0
	_words.text = "SC0RE: ;!?,.;" if on else ""
