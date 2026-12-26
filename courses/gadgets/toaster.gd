extends StaticBody3D
## A toaster. A ball that drops into the slot on top is held for a moment and then popped,
## landing at `to`, [x, y, z] in the course, after `seconds` in the air. `size` is how wide,
## high and long it is, and `slot` is [z from, z to] of the opening, measured from the
## middle. Triggered, it pops at once, with or without a ball.

const WARM := 1.3

var _course: Course
var _size := Vector3(6, 6.4, 9.6)
var _to := Vector3.ZERO
var _seconds := 2.0
var _middle := 0.0
var _slot: Area3D
var _toast := Node3D.new()
var _lever := Node3D.new()
var _glow: MeshInstance3D
var _in := {}
var _pop := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_to = Piece.to_vector(piece.data.get("to"), Vector3.ZERO)
	_seconds = piece.number("seconds", _seconds)
	var slot: Array = piece.data.get("slot", [-2.5, 2.5])
	_middle = (float(slot[0]) + float(slot[1])) / 2.0
	Build.collision(self, Build.box_shape(_size), Vector3.UP * _size.y / 2.0)
	Build.mesh(self, Build.box_mesh(_size), Vector3.UP * _size.y / 2.0, Build.material(piece.color("c4c8cc")))
	var opening := Vector3(_size.x * 0.62, 0.04, float(slot[1]) - float(slot[0]))
	_glow = Build.mesh(self, Build.box_mesh(opening), Vector3(0, _size.y + 0.02, _middle), null)
	_glow.add_to_group("lamp")
	_slot = Build.area(self, Vector3(0, _size.y + 0.35, _middle), Build.box_shape(opening + Vector3.UP * 0.6))
	_toast.position = Vector3(0, _size.y - 1.4, _middle)
	add_child(_toast)
	Build.mesh(_toast, Build.box_mesh(Vector3(0.5, 3.6, opening.z * 0.8)), Vector3(_size.x * 0.2, 0, 0), Build.material(Color("d99a4e")))
	_lever.position = Vector3(0, _size.y * 0.72, _size.z / 2.0 + 0.3)
	add_child(_lever)
	Build.mesh(_lever, Build.box_mesh(Vector3(1.5, 0.5, 0.7)), Vector3.ZERO, Build.material(Color("24384f")))


func trigger() -> void:
	_course.announce(self, &"pop", [])
	_throw()


func _physics_process(delta: float) -> void:
	_pop = maxf(0.0, _pop - delta * 1.3)
	_toast.position.y = _size.y - 1.4 + sin(_pop * PI) * 3.0 - (0.8 if not _in.is_empty() else 0.0)
	_toast.rotation.x = sin(_pop * PI) * 0.35
	_lever.position.y = move_toward(_lever.position.y, _size.y * (0.3 if not _in.is_empty() else 0.72), delta * 14.0)
	_glow.material_override = Build.material(Color("ff7a3c") if not _in.is_empty() else Color("2a1712"), 1.0 if not _in.is_empty() else 0.0)
	for body in _slot.get_overlapping_bodies():
		var ball := body as Ball
		if ball and not ball.held and not _in.has(ball) and _pop <= 0.3:
			ball.hold()
			ball.global_position = to_global(Vector3(0, _size.y - 0.1, _middle))
			_in[ball] = WARM
	var ready_now := false
	for ball: Variant in _in.keys():
		if not is_instance_valid(ball) or not ball.held:
			_in.erase(ball)
			continue
		_in[ball] -= delta
		ready_now = ready_now or _in[ball] <= 0.0
	if ready_now:
		_course.announce(self, &"pop", [])
		_throw()


func _throw() -> void:
	var feed: Script = load(_course.gadget_folder.path_join("paper_feed.gd"))
	var i := 0
	for ball: Variant in _in.keys():
		if is_instance_valid(ball) and ball.held:
			ball.global_position = to_global(Vector3(0, _size.y + 0.6 + i * 0.4, _middle))
			ball.release(Vector3.UP)
			feed.toss(ball, _to, _seconds)
			i += 1
	_in.clear()


func pop() -> void:
	_pop = 1.0
	_course.whoosh.emit(global_position + Vector3.UP * _size.y)
