extends Node3D
## A tent you can roll into. Whoever is in there is getting changed, and sends the ball out
## of the other door. `at` is the middle of its floor. The way in faces its own +z, the way
## out its own -x, and balls leave at `speed`. `size` is [across, height, along].

const THINKS := 1.1
const DOOR := 3.4

var _course: Course
var _size := Vector3(9, 5, 10)
var _speed := 14.0
var _inside: Array[Dictionary] = []
var _cloth: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_speed = piece.number("speed", 14.0)
	var body := StaticBody3D.new()
	add_child(body)
	var half := _size / 2.0
	# All solid but the way in, which has a doorway you can roll through.
	var side := (_size.x - DOOR) / 2.0
	Build.collision(body, Build.box_shape(Vector3(_size.x, _size.y, _size.z - 2.0)), Vector3(0, half.y, -1.0))
	for way: float in [-1.0, 1.0]:
		Build.collision(body, Build.box_shape(Vector3(side, _size.y, 2.0)), Vector3(way * (half.x - side / 2.0), half.y, half.z - 1.0))
	var models: GDScript = _course.gadget("yard_models.gd")
	_cloth = Node3D.new()
	add_child(_cloth)
	var outline := PackedVector2Array([Vector2(-half.x, 0), Vector2(half.x, 0), Vector2(half.x, _size.y * 0.45), Vector2(0, _size.y), Vector2(-half.x, _size.y * 0.45)])
	Build.mesh(_cloth, Build.slab(outline, _size.z).mesh, Vector3.ZERO, models.look(models.CANVAS))
	var dark := Build.material(Color("2b2622"))
	Build.mesh(_cloth, Build.box_mesh(Vector3(DOOR, 2.2, 0.1)), Vector3(0, 1.1, half.z + 0.01), dark)
	Build.mesh(_cloth, Build.box_mesh(Vector3(0.1, 2.2, DOOR)), Vector3(-half.x - 0.01, 1.1, 0), dark)
	for z: float in [-half.z, half.z]:
		Build.mesh(self, Build.cylinder_mesh(0.07, _size.y + 2.0), Vector3(0, half.y + 1.0, z), Build.material(Color("5a4632")))
		Build.mesh(self, Build.box_mesh(Vector3(0.05, 0.6, 1.2)), Vector3(0, _size.y + 1.6, z - 0.6), Build.material(Color("c22f2f")))


func _physics_process(delta: float) -> void:
	var half := _size / 2.0
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		if absf(at.x) < DOOR / 2.0 and at.z < half.z - 0.2 and at.z > half.z - 2.2 and at.y < 2.4 and at.y > -1.0:
			ball.hold()
			ball.visible = false
			_inside.append({"ball": ball, "left": THINKS})
			_course.announce(self, &"rustle")
	for each in _inside.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_inside.erase(each)
			continue
		each.left -= delta
		var part: float = 1.0 - each.left / THINKS
		each.ball.global_position = to_global(Vector3(0, 0.6, half.z - 1.0).lerp(Vector3(-half.x - 0.5, 0.6, 0), clampf(part, 0.0, 1.0)))
		if each.left <= 0.0:
			_inside.erase(each)
			each.ball.visible = true
			each.ball.release(global_basis * Vector3(-_speed, 0, _course.dice.randf_range(-0.8, 0.8)))
			_course.announce(self, &"rustle")
	# Something is going on in there.
	var busy := 0.0 if _inside.is_empty() else 1.0
	_cloth.scale = Vector3(1.0 + 0.05 * busy * sin(_course.clock * 23.0), 1.0 + 0.04 * busy * sin(_course.clock * 31.0), 1.0)


func rustle() -> void:
	_course.whoosh.emit(global_position)
