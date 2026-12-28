extends StaticBody3D
## A vending machine. Knock into it and a can drops out of the front, its own +z, and rolls
## about for the rest of the hole. It has `cans` of them. `size` is the machine.

var _course: Course
var _left := 3
var _size := Vector3.ONE
var _next := 0.0
var _flap: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_left = int(piece.number("cans", 3))
	_size = piece.size(Vector3(3.6, 5.5, 2.4))
	Build.collision(self, Build.box_shape(_size), Vector3.UP * _size.y / 2.0)
	Build.mesh(self, Build.box_mesh(_size), Vector3.UP * _size.y / 2.0, Build.material(piece.color("2f8cff"), 0.35))
	Build.mesh(self, Build.box_mesh(Vector3(_size.x * 0.7, _size.y * 0.5, 0.1)), Vector3(0, _size.y * 0.64, _size.z / 2.0), Build.material(Color("fff0d0"), 0.7))
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	for i in 12:
		var at := Vector3((i % 4 - 1.5) * _size.x * 0.16, _size.y * (0.5 + 0.13 * (i / 4)), _size.z / 2.0 + 0.1)
		Build.mesh(self, Build.sphere_mesh(0.2, 10), at, Build.material([Color("ff4fa0"), Color("5dff6a"), Color("ff8a2a"), Color("9a5cff")][dice.randi() % 4], 0.5))
	_flap = Build.mesh(self, Build.box_mesh(Vector3(1.8, 0.9, 0.12)), Vector3(0, 0.75, _size.z / 2.0), Build.material(Color("15102a")))
	# Just bigger than the machine, so that it feels a knock on any side.
	var area := Build.area(self, Vector3.UP * 1.0, Build.box_shape(Vector3(_size.x + 0.6, 2.0, _size.z + 0.6)))
	area.body_entered.connect(_on_knock)


func _on_knock(body: Node3D) -> void:
	if not body is Ball or _left <= 0 or _course.clock < _next or body.linear_velocity.length() < 2.0:
		return
	_left -= 1
	_next = _course.clock + 1.0
	var way := global_basis * Vector3(_course.dice.randf_range(-0.5, 0.5), 0.0, 1.0).normalized()
	_course.announce(self, &"drop", [way * _course.dice.randf_range(4.0, 7.0), _left])


func drop(push: Vector3, which: int) -> void:
	var can := RigidBody3D.new()
	can.mass = 1.6
	can.collision_layer = Build.LOOSE
	can.collision_mask = Build.SOLID | Build.LOOSE
	can.top_level = true
	can.angular_damp = 0.6
	add_child(can)
	can.global_position = global_transform * Vector3(0, 0.75, _size.z / 2.0 + 0.7)
	can.global_basis = global_basis * Basis(Vector3.BACK, PI / 2.0)
	Build.collision(can, Build.cone_shape(0.5, 1.4, 0.5))
	Build.mesh(can, Build.cylinder_mesh(0.5, 1.4), Vector3.ZERO, Build.material([Color("ff4fa0"), Color("5dff6a"), Color("ffd21f")][which % 3], 0.4))
	Build.mesh(can, Build.cylinder_mesh(0.51, 0.3), Vector3.ZERO, Build.material(Color.WHITE))
	can.linear_velocity = push
	var tween := create_tween()
	tween.tween_property(_flap, "rotation:x", -0.9, 0.08)
	tween.tween_property(_flap, "rotation:x", 0.0, 0.4)
