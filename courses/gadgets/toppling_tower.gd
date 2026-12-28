extends AnimatableBody3D
## A tall cardboard chute that stands on end until something sets it off. Then it
## falls the way its own negative z points and stays down as a bridge with low sides.
## `at` is its hinge, `size` is [width, thickness, length] and `rest` is how many
## degrees uphill it comes to lie. `words` are printed on it, one to a line, to be
## read upwards while it stands and forwards once it's down.

const PULL := 1.5

var _course: Course
var _size := Vector3(6, 0.5, 24)
var _angle := 88.0
var _rest := 0.0
var _pace := 0.0
var _falling := false


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_rest = piece.number("rest", 0.0)
	rotation_degrees.x = _angle
	var look := Build.grid_material(piece.color("4f9fd0"))
	for part: Array in [
			[Vector3(0, -_size.y / 2.0, -_size.z / 2.0), Vector3(_size.x, _size.y, _size.z)],
			[Vector3(-_size.x / 2.0, 0.3, -_size.z / 2.0), Vector3(0.4, 1.4, _size.z)],
			[Vector3(_size.x / 2.0, 0.3, -_size.z / 2.0), Vector3(0.4, 1.4, _size.z)]]:
		Build.collision(self, Build.box_shape(part[1]), part[0])
		Build.mesh(self, Build.box_mesh(part[1]), part[0], look)
	var words := str(piece.data.get("words", ""))
	for i in 3 if words else 0:
		var print := Label3D.new()
		print.text = words
		print.font_size = 128
		print.line_spacing = -20
		print.pixel_size = 0.0085
		print.outline_size = 0
		print.shaded = true
		print.modulate = Color("f3ead6")
		print.rotation_degrees.x = -90.0
		print.position = Vector3(0, 0.02, -_size.z * (i * 0.3 + 0.17))
		add_child(print)


func trigger() -> void:
	_falling = true


func _physics_process(delta: float) -> void:
	if not _falling:
		return
	# It goes over slowly and then all at once, like a real one.
	_pace += PULL * cos(deg_to_rad(_angle)) * delta * 60.0 + 4.0 * delta
	_angle = maxf(_rest, _angle - _pace * delta)
	rotation_degrees.x = _angle
	if _angle > _rest:
		return
	_falling = false
	var end := global_transform * Vector3(0, 0, -_size.z)
	for thing in get_tree().get_nodes_in_group("crates"):
		if thing.global_position.distance_to(end) < 5.0:
			thing.shatter(end)
	_course.boom.emit(end, false)
