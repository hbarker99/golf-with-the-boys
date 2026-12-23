extends AnimatableBody3D
## A tall cardboard chute that stands on end until something sets it off. Then it
## falls the way its own negative z points and stays down as a bridge with low sides.
## `at` is its hinge, `size` is [width, thickness, length] and `rest` is how many
## degrees uphill it comes to lie.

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
