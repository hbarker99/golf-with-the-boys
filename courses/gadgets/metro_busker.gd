extends Node3D
## A busker with an amplifier that is far too loud. On every beat, `beat` seconds apart,
## it blows any ball within `reach` metres in front of it along its own -z, with `power`.

var _course: Course
var _beat := 1.4
var _reach := 6.0
var _power := 12.0
var _last := -1
var _ring: MeshInstance3D
var _player: Node3D
var _amp: MeshInstance3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_beat = piece.number("beat", 1.4)
	_reach = piece.number("reach", 6.0)
	_power = piece.number("power", 12.0)
	var amp := Build.box(self, Vector3(0, 1.3, 0), Vector3(3.0, 2.6, 1.2), Color("2a1a4a"))
	_amp = Build.mesh(amp, Build.cylinder_mesh(1.0, 0.1), Vector3(0, 0, -0.62), Build.material(Color("ff8a2a"), 0.8))
	_amp.rotation_degrees.x = 90.0
	_ring = Build.mesh(self, Build.box_mesh(Vector3(3.2, 0.03, 0.4)), Vector3(0, 0.03, -1), Build.material(Color("ff8a2a"), 1.0))
	# The busker sits on top of it.
	_player = Node3D.new()
	_player.position.y = 2.6
	add_child(_player)
	Build.mesh(_player, Build.cylinder_mesh(0.7, 1.5, 0.5), Vector3.UP * 0.75, Build.material(Color("5a3a90"), 0.2))
	Build.mesh(_player, Build.sphere_mesh(0.6, 14), Vector3.UP * 1.95, Build.material(Color("ffb0d8"), 0.2))
	var guitar := Build.mesh(_player, Build.box_mesh(Vector3(2.4, 0.25, 0.2)), Vector3(0.4, 1.0, -0.75), Build.material(Color("ff8a2a"), 0.3))
	guitar.rotation_degrees.z = 20.0
	Build.mesh(_player, Build.sphere_mesh(0.5, 12), Vector3(-0.3, 0.8, -0.7), Build.material(Color("ff8a2a"), 0.4))


func _physics_process(_delta: float) -> void:
	var part := fposmod(_course.clock / _beat, 1.0)
	_player.rotation.z = sin(_course.clock * PI / _beat) * 0.18
	_amp.scale = Vector3.ONE * (1.25 - 0.25 * minf(part * 4.0, 1.0))
	_ring.position.z = -0.8 - minf(part * 2.0, 1.0) * _reach
	_ring.visible = part < 0.5
	var now := int(floorf(_course.clock / _beat))
	# The clock can go back a moment, and that is no new beat.
	if now <= _last:
		return
	_last = now
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or absf(at.x) > 1.9 or at.z > -0.5 or at.z < -_reach or at.y > 2.6 or at.y < -0.5:
			continue
		var way := -global_basis.z
		ball.linear_velocity = way * maxf(_power, ball.linear_velocity.dot(way) + _power * 0.5) + Vector3.UP
		ball.unsettle()
