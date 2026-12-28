extends Node3D
## A round robot hoover on its rounds. It swallows any ball that meets its front, carries it
## along, and empties itself at the first point of its `path`, out of its back. Its sides are
## only solid. `path` is [x, z] points in the course that it goes round for ever, `speed` in
## metres a second, `radius` and `high` its size.

var _course: Course
var _speed := 3.2
var _radius := 3.0
var _high := 1.9
var _path: Array[Vector3] = []
var _far: Array[float] = []
var _length := 0.0
var _body := AnimatableBody3D.new()
var _brush := Node3D.new()
var _lamp: MeshInstance3D
var _full: Array[Ball] = []
var _lap := 0


func setup(piece: Piece) -> void:
	_course = piece.course
	_speed = piece.number("speed", _speed)
	_radius = piece.number("radius", _radius)
	_high = piece.number("high", _high)
	var back := piece.transform.affine_inverse()
	for each: Array in piece.data.get("path", []):
		var at := back * Vector3(each[0], 0, each[1])
		_path.append(Vector3(at.x, 0, at.z))
	for i in _path.size():
		_far.append(_length)
		_length += _path[i].distance_to(_path[(i + 1) % _path.size()])
	_body.sync_to_physics = false
	add_child(_body)
	var shape := CylinderShape3D.new()
	shape.radius = _radius
	shape.height = _high
	Build.collision(_body, shape, Vector3.UP * (_high / 2.0 + 0.1))
	Build.mesh(_body, Build.cylinder_mesh(_radius, _high - 0.2), Vector3.UP * (_high / 2.0 + 0.1), Build.material(piece.color("fff1d0")))
	Build.mesh(_body, Build.cylinder_mesh(_radius * 0.6, 0.12), Vector3.UP * (_high + 0.05), Build.material(Color("24384f")))
	Build.mesh(_body, Build.box_mesh(Vector3(_radius * 1.3, 0.5, 0.5)), Vector3(0, 0.35, -_radius * 0.86), Build.material(Color("15181c")))
	_lamp = Build.mesh(_body, Build.sphere_mesh(0.3), Vector3(0, _high + 0.1, -_radius * 0.75), null)
	_lamp.add_to_group("lamp")
	_brush.position = Vector3(_radius * 0.72, 0.12, -_radius * 0.72)
	_body.add_child(_brush)
	for i in 3:
		Build.mesh(_brush, Build.box_mesh(Vector3(0.12, 0.08, 1.5)), Vector3.ZERO, Build.material(Color("ffb958"))).rotation.y = PI * i / 3.0
	var label := Label3D.new()
	label.text = "KEVIN JR."
	label.font_size = 96
	label.pixel_size = 0.0075
	label.outline_size = 0
	label.position = Vector3(0, _high + 0.13, _radius * 0.1)
	label.rotation.x = -PI / 2.0
	_body.add_child(label)


func _physics_process(delta: float) -> void:
	_brush.rotate_y(delta * 9.0)
	var gone := _course.clock * _speed
	var here := at(gone)
	var ahead := at(gone + 1.6)
	_body.position = here
	_body.rotation.y = lerp_angle(_body.rotation.y, atan2(-(ahead - here).x, -(ahead - here).z), 1.0 - exp(-6.0 * delta))
	for i in range(_full.size() - 1, -1, -1):
		if not is_instance_valid(_full[i]) or not _full[i].held:
			_full.remove_at(i)
		else:
			_full[i].global_position = _body.global_position + Vector3.UP * _high * 0.5
	_lamp.material_override = Build.material(Color("5bff8a") if _full.is_empty() else Color("ff5a3c"), 1.2)
	var lap := floori(gone / _length)
	if lap > _lap and not _full.is_empty():
		_empty()
	_lap = maxi(_lap, lap)
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held or ball.global_position.y - global_position.y > _high:
			continue
		var from := _body.to_local(ball.global_position)
		from.y = 0.0
		if from.length() < _radius + Ball.RADIUS + 0.12 and -from.normalized().z > 0.55:
			ball.hold()
			ball.visible = false
			_full.append(ball)
			_course.announce(self, &"gulp", [])


## Round again. Out of the back with whatever it found.
func _empty() -> void:
	for i in _full.size():
		var way := _body.global_basis.z.rotated(Vector3.UP, (i - (_full.size() - 1) / 2.0) * 0.25)
		_full[i].visible = true
		_full[i].place(_body.global_position + way * (_radius + 0.5) + Vector3.UP * 0.6)
		_full[i].release(way * 6.0 + Vector3.UP * 2.5)
	_full.clear()
	_course.announce(self, &"gulp", [])


func gulp() -> void:
	_course.whoosh.emit(_body.global_position)


func at(far: float) -> Vector3:
	far = fposmod(far, _length)
	var i := _far.size() - 1
	while i > 0 and _far[i] > far:
		i -= 1
	return _path[i].move_toward(_path[(i + 1) % _path.size()], far - _far[i])
