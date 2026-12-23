extends Area3D
## Sits over the end of a shortcut's ramp. Whoever takes the ramp and doesn't
## make it starts again from `back`, instead of from where they hit it.

var _course: Course
var _back := Vector3.ZERO


func setup(piece: Piece) -> void:
	_course = piece.course
	_back = Piece.to_vector(piece.data.get("back"), piece.position)
	collision_mask = Build.LOOSE
	Build.collision(self, Build.box_shape(piece.size(Vector3(4, 2, 1))))
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	var game := _course.get_parent() as Sandbox
	if game and body == game.ball and not game._before.is_empty():
		# The next shot writes this afresh, so it only counts for this one.
		game._before = game._before.duplicate()
		game._before.at = _back
		game._firm = game._before
