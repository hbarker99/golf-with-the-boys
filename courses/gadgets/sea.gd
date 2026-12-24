extends Node3D
## Water everywhere below `at`'s height, so balls sink gently and slow down sooner.

var _id := ""


func setup(piece: Piece) -> void:
	_id = piece.id


func _enter_tree() -> void:
	Water.add(_id, holds_water)


func _exit_tree() -> void:
	Water.remove(_id)


func holds_water(point: Vector3) -> bool:
	return point.y < global_position.y
