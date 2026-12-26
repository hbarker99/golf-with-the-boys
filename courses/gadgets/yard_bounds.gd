extends Node3D
## The edge of the course. A ball that comes down outside `inside`, a list of [x, z] corners
## that already has a bit of slack in it, is lost, and `why` is what the game says about it.

var _course: Course
var _file := ""
var _ground: GDScript
var _edge := PackedVector2Array()
var _why := ""
var _gone := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_ground = _course.gadget("yard_ground.gd")
	_file = str(piece.data.get("lawn", ""))
	_why = str(piece.data.get("why", "Over the ropes. One stroke penalty."))
	for corner: Array in piece.data.inside:
		_edge.append(Vector2(corner[0], corner[1]))


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		if at.y > float(_ground.height(_course, _file, at.x, at.z)) + 0.6 or Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), _edge):
			continue
		if _course.clock - float(_gone.get(ball, -9.0)) < 1.0:
			continue
		_gone[ball] = _course.clock
		_course.lost.emit(ball, _why)
