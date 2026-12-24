extends Node3D
## The back of a putting machine. A ball that gets as far as this was hit too hard: it is
## swallowed, there is a clunk, and it comes back out along the piece's own positive z at
## `spit` metres a second. `size` is how wide, high and deep the opening is. `words` go on
## the board above it.

var _course: Course
var _size := Vector3(9.6, 1.6, 1.2)
var _spit := 10.5
var _area: Area3D
var _in: Array[Dictionary] = []
var _lamp: MeshInstance3D
var _sign: Label3D
var _words := "AUTO RETURN 3000"
var _said := 0.0
var _count := 0


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_spit = piece.number("spit", _spit)
	_words = str(piece.data.get("words", _words))
	var wall := StaticBody3D.new()
	wall.position = Vector3(0, _size.y, -_size.z)
	add_child(wall)
	var board := Vector3(_size.x + 1.2, _size.y * 2.0 + 3.0, 0.8)
	Build.collision(wall, Build.box_shape(board), Vector3.UP * 1.5)
	Build.mesh(wall, Build.box_mesh(board), Vector3.UP * 1.5, Build.material(piece.color("24384f")))
	Build.mesh(self, Build.box_mesh(Vector3(_size.x, _size.y, 0.1)), Vector3(0, _size.y / 2.0, -_size.z + 0.36), Build.material(Color("0b0c0e")))
	_area = Build.area(self, Vector3(0, _size.y / 2.0, -_size.z / 2.0 + 0.2), Build.box_shape(Vector3(_size.x, _size.y, 0.8)))
	_lamp = Build.mesh(self, Build.sphere_mesh(0.35), Vector3(_size.x * 0.42, _size.y + 2.4, -_size.z + 0.4), null)
	_lamp.add_to_group("lamp")
	var screen := Node3D.new()
	screen.position = Vector3(0, _size.y + 1.5, -_size.z + 0.46)
	add_child(screen)
	_sign = Label3D.new()
	_sign.font_size = 96
	_sign.pixel_size = 0.0088
	_sign.outline_size = 0
	_sign.modulate = Color("ffd84a")
	_sign.text = _words
	screen.add_child(_sign)


func _physics_process(delta: float) -> void:
	if _said > 0.0:
		_said -= delta
		if _said <= 0.0:
			_sign.text = _words
	_lamp.material_override = Build.material(Color("5bff8a") if _in.is_empty() else Color("ff4a2e"), 1.4)
	for body in _area.get_overlapping_bodies():
		var ball := body as Ball
		if ball and not ball.held and ball.linear_velocity.dot(global_basis.z) < 1.0:
			ball.hold()
			ball.visible = false
			_in.append({"ball": ball, "wait": 0.9})
			_course.announce(self, &"clunk", [])
	for each in _in.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_in.erase(each)
			continue
		each.wait -= delta
		if each.wait > 0.0:
			continue
		_in.erase(each)
		var ball: Ball = each.ball
		var x := clampf(to_local(ball.global_position).x, -_size.x * 0.4, _size.x * 0.4)
		ball.visible = true
		ball.place(to_global(Vector3(x, 0.3, 0.55)))
		ball.release(global_basis.z * _spit)
		_course.whoosh.emit(ball.global_position)


func clunk() -> void:
	_count += 1
	_said = 2.6
	_sign.text = ["TOO HARD", "STILL TOO HARD", "SOFTER", "HAVE YOU TRIED TENNIS?"][mini(_count - 1, 3)]
