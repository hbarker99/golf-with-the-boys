extends Node3D
## Makes the whole of a planet out of something else: `on` is its id and `surface` is
## `ice`, `rubber`, `sand` or `stone`.

var _course: Course
var _id := ""
var _on := ""
var _surface := ""


func setup(piece: Piece) -> void:
	_course = piece.course
	_id = piece.id
	_on = str(piece.data.get("on", ""))
	_surface = str(piece.data.get("surface", "ice"))


func _ready() -> void:
	# The planet may still have to be built.
	_cover.call_deferred()


func _cover() -> void:
	var piece: Piece = _course.pieces.get(_on)
	if piece and is_inside_tree() and Surfaces.TYPES.has(_surface):
		var wide := piece.number("radius", 8.0) * 2.0
		Surfaces.add_zone(_id, _surface, Transform3D(Basis(), piece.global_position), Vector3.ONE * wide)


func _exit_tree() -> void:
	Surfaces.remove_zone(_id)
