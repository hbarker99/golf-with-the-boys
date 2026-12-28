extends Node3D
## The coin slot, which is the hole. It faces its own +z, `size` big, at the bottom of a wall
## that has a gap for it. Like any coin slot it's fussy: a ball that comes in faster than
## `most` metres a second is rejected, and rolls back out.

var _course: Course
var _size := Vector3(1.8, 1.5, 1.2)
var _lamp: StandardMaterial3D
var _credits: Label3D
var _count := 0
var _most := 20.0
var _speeds := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_most = piece.number("most", 20.0)
	_lamp = Build.material(Color("ffd21f"), 1.0)
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.2, _size.y + 0.2, 0.2)), Vector3(side * (_size.x / 2.0 + 0.1), _size.y / 2.0, 0.05), _lamp)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x + 0.4, 0.2, 0.2)), Vector3(0, _size.y + 0.1, 0.05), _lamp)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x, _size.y, 0.1)), Vector3(0, _size.y / 2.0, -_size.z), Build.material(Color("050308")))
	# A flag, so that everyone knows what it is.
	Build.mesh(self, Build.cylinder_mesh(0.05, 2.6), Vector3(0, _size.y + 1.5, 0.15), Build.material(Color("f4f4f0")))
	Build.mesh(self, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), Vector3(0.7, _size.y + 2.4, 0.1), Build.material(Color("e0503f"), 0.3))
	_credits = Label3D.new()
	_credits.text = "INSERT BALL"
	_credits.font_size = 120
	_credits.pixel_size = 0.0045
	_credits.modulate = Color("ffd21f")
	_credits.position = Vector3(-1.6 - _size.x / 2.0, _size.y + 0.4, 0.1)
	add_child(_credits)
	var area := Build.area(self, Vector3(0, _size.y / 2.0, -_size.z * 0.6), Build.box_shape(Vector3(_size.x, _size.y, _size.z * 0.6)))
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Ball and not body.held:
			# By now it may have hit the back, so go by how fast it was just before.
			if maxf(body.linear_velocity.length(), float(_speeds.get(body.get_instance_id(), 0.0))) > _most:
				_reject.call_deferred(body)
				return
			_course.announce(self, &"credit", [_count + 1])
			_course.ball_holed.emit(body))


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if to_local(ball.global_position).z > 0.0:
			_speeds[ball.get_instance_id()] = ball.linear_velocity.length()
	_lamp.emission_energy_multiplier = 1.4 if fposmod(_course.clock, 1.0) < 0.5 else 0.4


func credit(count: int) -> void:
	_count = count
	_credits.text = "%d CREDIT%s" % [count, "" if count == 1 else "S"]


func _reject(ball: Ball) -> void:
	ball.place(to_global(Vector3(0, 0.3, 0.3)))
	ball.launch(global_basis.z * 5.0, 5.0)
	_course.announce(self, &"refuse")


func refuse() -> void:
	_credits.text = "REJECTED"
	_course.whoosh.emit(global_position)
