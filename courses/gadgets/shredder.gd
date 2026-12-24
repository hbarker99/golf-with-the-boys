extends StaticBody3D
## A shredder. It pulls in whatever comes near its mouth, which is in the piece's own
## negative z face, and what goes in is lost. `size` is the whole machine, `mouth` how wide
## the opening is, `reach` how far in front of it the pull starts and `pull` how hard it is.
## It runs for `on` seconds and rests for `off`.

const MOST := 60

var _course: Course
var _size := Vector3(8, 6, 6)
var _mouth := 6.0
var _reach := 3.4
var _pull := 14.0
var _on := 3.6
var _off := 2.4
var _teeth := Node3D.new()
var _lamp: MeshInstance3D
var _bits: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_mouth = piece.number("mouth", _mouth)
	_reach = piece.number("reach", _reach)
	_pull = piece.number("pull", _pull)
	_on = piece.number("on", _on)
	_off = piece.number("off", _off)
	Build.collision(self, Build.box_shape(_size), Vector3.UP * _size.y / 2.0)
	Build.mesh(self, Build.box_mesh(_size), Vector3.UP * _size.y / 2.0, Build.material(piece.color("24384f")))
	Build.mesh(self, Build.box_mesh(Vector3(_mouth, 1.4, 0.06)), Vector3(0, 0.75, -_size.z / 2.0 - 0.01), Build.material(Color("0b0c0e")))
	_teeth.position = Vector3(0, 0.75, -_size.z / 2.0 - 0.02)
	add_child(_teeth)
	for i in int(_mouth / 0.5):
		var tooth := Build.mesh(_teeth, Build.box_mesh(Vector3(0.12, 0.9, 0.9)), Vector3(-_mouth / 2.0 + 0.25 + i * 0.5, 0, 0.1), Build.material(Color("c4c8cc")))
		tooth.rotation.x = i * 0.7
	_lamp = Build.mesh(self, Build.sphere_mesh(0.35), Vector3(_mouth * 0.36, _size.y * 0.62, -_size.z / 2.0), null)
	_lamp.add_to_group("lamp")


func running() -> bool:
	return fposmod(_course.clock, _on + _off) < _on


func _physics_process(delta: float) -> void:
	var on := running()
	_lamp.material_override = Build.material(Color("ff4a2e") if on else Color("5bff8a"), 1.4)
	if on:
		_teeth.position.x = sin(_course.clock * 40.0) * 0.02
		for tooth: Node3D in _teeth.get_children():
			tooth.rotate_x(delta * 11.0)
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		var far := -at.z - _size.z / 2.0
		if absf(at.x) > _mouth / 2.0 or at.y > 1.6 or at.y < 0.0 or far < 0.0 or far > _reach:
			continue
		if on:
			ball.unsettle()
			ball.linear_velocity += global_basis.z * _pull * (1.0 - 0.6 * far / _reach) * delta
			if far < Ball.RADIUS + 0.12:
				_course.lost.emit(ball, "Shredded. One stroke penalty.")
				_course.announce(self, &"shred", [])


func shred() -> void:
	_course.whoosh.emit(global_position)
	for i in 14:
		var bit := Build.mesh(self, Build.box_mesh(Vector3(0.09, 0.02, randf_range(0.8, 1.8))), Vector3.ZERO, Build.material(Color("fbf6e8") if i % 4 else Color("e2412f")))
		bit.add_to_group("lamp")
		var from := Vector3(randf_range(-0.5, 0.5) * _mouth, _size.y * 0.5, _size.z / 2.0)
		bit.position = from
		bit.rotation = Vector3(0, randf_range(-1.5, 1.5), 0)
		create_tween().tween_property(bit, "position", Vector3(from.x + randf_range(-1.0, 1.0), 0.05 + randf() * 0.5, _size.z / 2.0 + randf_range(0.5, 2.5)), 0.8).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_bits.append(bit)
	while _bits.size() > MOST:
		_bits.pop_front().queue_free()
