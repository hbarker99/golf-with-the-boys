extends Node3D
## Tall cardboard boxes in a row. Knock one and the rest go over, and when the last
## one has gone it sets off the piece called `target`. `path` is [x, z] points measured
## from `at`, first to last. `size` is one box, thin along the row.

## Seconds between one box going and the next, and how hard each is pushed.
const BEAT := 0.13
const SHOVE := 1.0

var _course: Course
var _target := ""
var _boxes: Array[RigidBody3D] = []
var _next := 0
var _wait := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_target = str(piece.data.get("target", ""))
	var size := piece.size(Vector3(1.8, 3.2, 0.5))
	var path: Array = piece.data.get("path", [])
	for i in path.size():
		var here := Vector3(path[i][0], 0, path[i][1])
		var near: Array = path[maxi(0, i - 1)]
		var far: Array = path[mini(path.size() - 1, i + 1)]
		var box := RigidBody3D.new()
		box.add_to_group("loose")
		box.collision_layer = Build.LOOSE
		box.collision_mask = Build.SOLID | Build.LOOSE
		box.mass = 0.3
		box.physics_material_override = PhysicsMaterial.new()
		box.physics_material_override.friction = 0.35
		box.position = here + Vector3.UP * (size.y / 2.0 + 0.01)
		box.rotation.y = atan2(float(far[0]) - float(near[0]), float(far[1]) - float(near[1]))
		Build.collision(box, Build.box_shape(size))
		Build.mesh(box, Build.box_mesh(size), Vector3.ZERO,
			Build.material(Color("e8622a") if i == path.size() - 1 else Color("d3b07c")))
		Build.mesh(box, Build.box_mesh(Vector3(size.x * 1.01, 0.25, size.z * 1.04)), Vector3.ZERO, Build.material(Color("f1e3c0")))
		box.sleeping = true
		add_child(box)
		_boxes.append(box)


func _physics_process(delta: float) -> void:
	if _next == 0:
		for i in _boxes.size():
			if _boxes[i].global_basis.y.y < 0.95:
				_next = i + 1
				break
		if _next == 0:
			return
	_wait += delta
	if _wait < BEAT:
		return
	_wait = 0.0
	if _next < _boxes.size():
		_tip(_next)
	elif _next == _boxes.size() + 2:
		_course.trigger(_target)
		set_physics_process(false)
	_next += 1


## Real boxes lean on each other and jam, so each one gets a shove as its turn comes.
func _tip(i: int) -> void:
	var way := (_boxes[i].position - _boxes[i - 1].position).slide(Vector3.UP).normalized()
	_boxes[i].sleeping = false
	_boxes[i].apply_impulse(way * SHOVE, _boxes[i].global_basis.y * 1.3)
