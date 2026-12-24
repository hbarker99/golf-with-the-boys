extends Node3D
## The glass of a photocopier, with the bright bar going up and down under it. On its way
## out, along the piece's own negative z, the light sweeps balls along with it. On its way
## back it leaves them alone. `size` is how wide, high and long the glass is. The sweep
## takes `out` seconds, the way back `back` seconds, and then it waits `rest` seconds.
##
## Every ball it sweeps up gets copied: `tray`, [x, y, z] in the course, is where the
## copies come out.

const MOST := 12

var _course: Course
var _size := Vector3(16, 0.05, 20)
var _out := 1.7
var _back := 3.0
var _rest := 1.2
var _bar := Node3D.new()
var _glow: MeshInstance3D
var _tray := Vector3.ZERO
var _swept := {}
var _copies: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_out = piece.number("out", _out)
	_back = piece.number("back", _back)
	_rest = piece.number("rest", _rest)
	_tray = piece.transform.affine_inverse() * Piece.to_vector(piece.data.get("tray"), Vector3.ZERO)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x, 0.02, _size.z)), Vector3.UP * 0.012, Build.material(Color("1d3a3c")))
	add_child(_bar)
	_glow = Build.mesh(_bar, Build.box_mesh(Vector3(_size.x * 0.97, 0.02, 1.4)), Vector3.UP * 0.03, Build.material(Color("a8ffc8"), 1.6))
	_glow.add_to_group("lamp")


## How far along the glass the light is, 0 to 1, and whether it is on its way out.
func _light() -> Array:
	var now := fposmod(_course.clock, _out + _back + _rest)
	if now < _out:
		return [now / _out, true]
	if now < _out + _back:
		return [1.0 - (now - _out) / _back, false]
	return [0.0, false]


func _physics_process(_delta: float) -> void:
	var light := _light()
	var z := _size.z * (0.5 - float(light[0]))
	_bar.position.z = z
	_glow.scale.z = 1.0 if light[1] else 0.35
	if not light[1]:
		_swept.clear()
		return
	var speed := _size.z / _out
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		if absf(at.x) > _size.x / 2.0 or at.y < -0.2 or at.y > 0.8 or at.z > z + 0.6 or at.z < z - 0.7:
			continue
		var going := global_basis.inverse() * ball.linear_velocity
		if -going.z < speed * 1.05:
			going.z = -speed * 1.05
			going.x *= 0.96
			ball.linear_velocity = global_basis * going
			ball.angular_velocity = Vector3.UP.cross(ball.linear_velocity) / Ball.RADIUS
			ball.unsettle()
		if not _swept.has(ball.get_instance_id()):
			_swept[ball.get_instance_id()] = true
			_course.announce(self, &"copy", [ball.look.get("color", Color.WHITE) if ball.look is Dictionary else ball.look])


## A sheet of paper with somebody's ball on it.
func copy(_look: Variant) -> void:
	_course.whoosh.emit(global_position)
	var sheet := Node3D.new()
	add_child(sheet)
	Build.mesh(sheet, Build.box_mesh(Vector3(4.6, 0.03, 6.4)), Vector3.ZERO, Build.material(Color("fbf6e8")))
	Build.mesh(sheet, Build.cylinder_mesh(1.5, 0.01), Vector3.UP * 0.02, Build.material(Color("5b5d60")))
	Build.mesh(sheet, Build.cylinder_mesh(1.1, 0.01), Vector3(0.1, 0.03, 0.1), Build.material(Color("9fa2a4")))
	Build.mesh(sheet, Build.cylinder_mesh(0.45, 0.01), Vector3(0.35, 0.04, 0.35), Build.material(Color("e6e6e2")))
	sheet.rotation.y = randf_range(-0.7, 0.7)
	var down := _tray + Vector3(randf_range(-1.5, 1.5), 0.02 + 0.03 * _copies.size(), randf_range(-1.5, 1.5))
	sheet.position = down + Vector3(0, 7.0, 4.0)
	sheet.rotation.x = 0.7
	var fall := create_tween().set_parallel()
	fall.tween_property(sheet, "position", down, 1.6).set_trans(Tween.TRANS_SINE)
	fall.tween_property(sheet, "rotation:x", 0.0, 1.6).set_trans(Tween.TRANS_BACK)
	_copies.append(sheet)
	if _copies.size() > MOST:
		_copies.pop_front().queue_free()
