extends Node3D
## A pipe that sucks up a ball that rolls into it and blows it out somewhere else. The
## mouth is at `at` and opens towards +z. `path` is the places it goes through, [x, y, z]
## each, and it comes out of the last one at `speed`, still heading the same way.

var _course: Course
var _path := PackedVector3Array()
var _speed := 5.0
var _takes := 1.4
var _inside: Array[Dictionary] = []
var _mouth: Area3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_speed = piece.number("speed", 5.0)
	_takes = piece.number("takes", 1.4)
	for each: Array in piece.data.get("path", []):
		_path.append(Piece.to_vector(each, Vector3.ZERO))
	var brass := Build.material(Color("c8812c"))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.75
	ring.outer_radius = 1.1
	Build.mesh(self, ring, Vector3(0, 0.75, 0.1), brass).rotation.x = PI / 2.0
	Build.mesh(self, Build.cylinder_mesh(0.8, 0.05), Vector3(0, 0.75, -0.1), Build.material(Color("10161f"))).rotation.x = PI / 2.0
	_mouth = Build.area(self, Vector3(0, 0.6, 0.1), Build.box_shape(Vector3(1.2, 1.3, 0.8)))


func _ready() -> void:
	var brass := Build.material(Color("c8812c"))
	for i in _path.size() - 1:
		var from := to_local(_path[i])
		var to := to_local(_path[i + 1])
		var pipe := Build.mesh(self, Build.cylinder_mesh(0.55, from.distance_to(to)), (from + to) / 2.0, brass)
		pipe.basis = Basis(Quaternion(Vector3.UP, (to - from).normalized()))
		Build.mesh(self, Build.sphere_mesh(0.62), from, brass)


func _physics_process(delta: float) -> void:
	for body in _mouth.get_overlapping_bodies():
		if body is Ball and not body.held:
			body.hold()
			_inside.append({"ball": body, "left": _takes})
			_course.whoosh.emit(global_position)
	for each in _inside.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_inside.erase(each)
			continue
		each.left -= delta
		var along: float = (1.0 - each.left / _takes) * (_path.size() - 1)
		var k := clampi(int(along), 0, _path.size() - 2)
		each.ball.global_position = _path[k].lerp(_path[k + 1], clampf(along - k, 0.0, 1.0))
		if each.left <= 0.0:
			_inside.erase(each)
			each.ball.release((_path[-1] - _path[-2]).normalized() * _speed)
			_course.whoosh.emit(_path[-1])
