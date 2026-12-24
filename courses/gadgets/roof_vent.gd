extends Node3D
## A vent that puffs steam sideways, along its own -z, for `puff` seconds out of every
## `period`, starting `offset` seconds in. It pushes balls within `reach` metres, harder the
## nearer they are, by up to `power` metres a second every second.

var _course: Course
var _period := 4.0
var _puff := 1.6
var _offset := 0.0
var _reach := 9.0
var _power := 26.0
var _clouds: Array[MeshInstance3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 4.0)
	_puff = piece.number("puff", 1.6)
	_offset = piece.number("offset", 0.0)
	_reach = piece.number("reach", 9.0)
	_power = piece.number("power", 26.0)
	Build.box(self, Vector3(0, 1.0, 0.7), Vector3(2.8, 2.0, 1.4), Color("4a4490"))
	Build.mesh(self, Build.box_mesh(Vector3(2.4, 1.4, 0.1)), Vector3(0, 1.0, -0.02), Build.material(Color("2fd8ff"), 0.7))
	var steam := StandardMaterial3D.new()
	steam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam.albedo_color = Color(0.8, 0.78, 1.0, 0.22)
	for i in 6:
		_clouds.append(Build.mesh(self, Build.sphere_mesh(1.0, 12), Vector3.ZERO, steam))


func _physics_process(delta: float) -> void:
	var now := fposmod(_course.clock - _offset, _period)
	var on := now < _puff
	for i in _clouds.size():
		var part := fposmod(now * 1.1 + float(i) / _clouds.size(), 1.0)
		_clouds[i].visible = on
		_clouds[i].position = Vector3(sin(i * 2.4) * part, 0.9 + part * 0.5, -part * _reach)
		_clouds[i].scale = Vector3.ONE * (0.4 + part * 1.1)
	if not on:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or absf(at.x) > 1.8 or at.z > 0.0 or at.z < -_reach or at.y > 2.4 or at.y < -0.4:
			continue
		ball.linear_velocity += -global_basis.z * _power * (1.0 + at.z / _reach * 0.7) * delta
		ball.unsettle()
