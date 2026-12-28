extends Node3D
## A claw machine you can roll into from its +z side. The claw picks the ball up. While the
## sign says GRAB, `good` seconds out of every `period`, it holds on and drops the ball at
## `to` ([x, y, z] on the course) rolling with `push`. Otherwise it lets go, and the ball rolls
## back out of the front. `size` is the cabinet.

const TRIP := 2.2

var _course: Course
var _size := Vector3(6, 6, 3)
var _to := Vector3.ZERO
var _push := Vector3.ZERO
var _good := 2.4
var _period := 6.0
var _sign: Label3D
var _claw: Node3D
var _lamp: StandardMaterial3D
var _held: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_to = Piece.to_vector(piece.data.get("to"), Vector3.ZERO)
	_push = Piece.to_vector(piece.data.get("push"), Vector3.ZERO)
	_good = piece.number("good", 2.4)
	_period = piece.number("period", 6.0)
	var red := piece.color("ff3b4a")
	# The back and sides are glass, up to where the claw hangs.
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.7, 0.85, 1.0, 0.14)
	var walls := StaticBody3D.new()
	walls.collision_layer = Build.SOLID
	add_child(walls)
	for wall: Array in [[Vector3(0, _size.y / 2.0, -_size.z / 2.0 + 0.1), Vector3(_size.x, _size.y, 0.2)],
			[Vector3(-_size.x / 2.0 + 0.1, _size.y / 2.0, 0), Vector3(0.2, _size.y, _size.z)],
			[Vector3(_size.x / 2.0 - 0.1, _size.y / 2.0, 0), Vector3(0.2, _size.y, _size.z)]]:
		Build.collision(walls, Build.box_shape(wall[1]), wall[0])
		Build.mesh(walls, Build.box_mesh(wall[1]), wall[0], glass)
	var frame := Build.material(red, 0.7)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Build.mesh(self, Build.box_mesh(Vector3(0.25, _size.y, 0.25)), Vector3(x * (_size.x / 2.0 - 0.12), _size.y / 2.0, z * (_size.z / 2.0 - 0.12)), frame)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x, 1.4, _size.z)), Vector3.UP * (_size.y + 0.7), Build.material(Color("5a1030"), 0.2))
	_lamp = Build.material(Color("5dff6a"), 0.6)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x - 0.6, 0.03, _size.z - 0.6)), Vector3.UP * 0.02, _lamp)
	_sign = Label3D.new()
	_sign.font_size = 160
	_sign.pixel_size = 0.0085
	_sign.outline_size = 24
	_sign.position = Vector3(0, _size.y + 0.7, _size.z / 2.0 + 0.05)
	add_child(_sign)
	_claw = Node3D.new()
	add_child(_claw)
	var steel := Build.material(Color("dfe6ff"))
	Build.mesh(_claw, Build.cylinder_mesh(0.06, 6.0), Vector3.UP * 3.6, steel)
	Build.mesh(_claw, Build.sphere_mesh(0.28, 12), Vector3.UP * 0.6, steel)
	for i in 3:
		var arm := Node3D.new()
		arm.rotation.y = i * TAU / 3.0
		_claw.add_child(arm)
		Build.mesh(arm, Build.box_mesh(Vector3(0.1, 0.8, 0.1)), Vector3(0.36, 0.25, 0), steel).rotation.z = -0.5
	_claw.position.y = _size.y - 1.8


func _grabs() -> bool:
	return fposmod(_course.clock, _period) < _good


func _physics_process(_delta: float) -> void:
	var on := _grabs()
	_sign.text = "GRAB!" if on else "ALMOST!"
	_sign.modulate = Color("5dff6a") if on else Color("ff3b4a")
	_lamp.albedo_color = _sign.modulate
	_lamp.emission = _sign.modulate
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or absf(at.x) > _size.x / 2.0 - 0.3 or at.z > 0.3 or at.z < -_size.z / 2.0 or at.y > 1.5 or at.y < 0.0:
			continue
		_held.append({"ball": ball, "from": at, "since": _course.clock, "good": on})
		ball.hold()
		_course.whoosh.emit(ball.global_position)
	var over := Vector3(0, _size.y - 1.8, 0)
	var still: Array[Dictionary] = []
	for each in _held:
		if not is_instance_valid(each.ball):
			continue
		var part: float = (_course.clock - float(each.since)) / TRIP
		var ball: Ball = each.ball
		if each.good:
			var down := to_local(_to)
			var up := Vector3(down.x, _size.y - 0.6, down.z)
			var where: Vector3 = each.from.lerp(over, smoothstep(0.0, 0.4, part)) if part < 0.4 else over.lerp(up, smoothstep(0.4, 0.8, part)).lerp(down, smoothstep(0.8, 1.0, part))
			ball.global_position = to_global(where)
			over = where
			if part >= 1.0:
				ball.place(_to)
				ball.release(_push)
				continue
		else:
			var where: Vector3 = each.from.lerp(over, smoothstep(0.0, 0.5, part))
			ball.global_position = to_global(where)
			over = where
			if part >= 0.55:
				# Dropped. It falls, and rolls back out of the front.
				ball.place(to_global(Vector3(where.x, 1.2, 0.6)))
				ball.release(global_basis.z * 7.0)
				continue
		still.append(each)
	_held = still
	_claw.position = _claw.position.lerp(over, 0.2)
