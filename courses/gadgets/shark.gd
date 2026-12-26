extends Node3D
## Swims along outside the glass tube, keeping up with whichever ball is moving.
## In some games (`butts`, a chance) it has a go at the pane as well.
## `tube` is the id of the glass tube.

const AWAY := 9.0

var _course: Course
var _tube_id := ""
var _tube: Node
var _body: Node3D
var _tail: Node3D
var _along := 10.0
var _time := 0.0
var _butts_at := INF


func setup(piece: Piece) -> void:
	_course = piece.course
	_tube_id = str(piece.data.get("tube", "tube"))
	if _course.happens(piece.id + "-butts", piece.number("butts", 0.0)):
		_butts_at = randf_range(40.0, 120.0)
	_body = Node3D.new()
	add_child(_body)
	var skin := Build.material(Color("6f8ba0"))
	var trunk := Build.mesh(_body, Build.sphere_mesh(1.0, 20), Vector3.ZERO, skin)
	trunk.scale = Vector3(1.0, 1.15, 4.4)
	var belly := Build.mesh(_body, Build.sphere_mesh(0.97, 20), Vector3(0, -0.17, -0.1), Build.material(Color("e6eef0")))
	belly.scale = Vector3(0.93, 1.05, 4.1)
	_fin(_body, Vector3(0, 1.0, 0.2), Vector3(0, 0, 0), 1.7, skin)
	_fin(_body, Vector3(0.8, -0.4, -0.8), Vector3(0, 0, -115), 1.9, skin)
	_fin(_body, Vector3(-0.8, -0.4, -0.8), Vector3(0, 0, 115), 1.9, skin)
	_tail = Node3D.new()
	_tail.position.z = 4.0
	_body.add_child(_tail)
	_fin(_tail, Vector3(0, 0.1, 0), Vector3(-25, 0, 0), 2.2, skin)
	_fin(_tail, Vector3(0, -0.1, 0), Vector3(205, 0, 0), 1.5, skin)
	for side: float in [-1.0, 1.0]:
		Build.mesh(_body, Build.sphere_mesh(0.14), Vector3(side * 0.62, 0.3, -3.1), Build.material(Color("0a0f14")))


func _fin(parent: Node, at: Vector3, turn: Vector3, tall: float, skin: Material) -> void:
	var made := Build.mesh(parent, Build.cylinder_mesh(0.75, tall, 0.12), Vector3.ZERO, skin)
	made.scale = Vector3(0.16, 1, 1)
	made.rotation_degrees = turn
	made.position = at + made.basis.y.normalized() * tall * 0.4


func _physics_process(delta: float) -> void:
	if _tube == null:
		var piece: Piece = _course.pieces.get(_tube_id)
		if piece == null or piece.get_child_count() == 0:
			return
		_tube = piece.get_child(0)
	_time += delta
	_tail.rotation.y = sin(_time * 5.0) * 0.4
	var wanted := _along
	var fastest := 1.0
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not ball.held and ball.linear_velocity.length() > fastest:
			fastest = ball.linear_velocity.length()
			wanted = _tube.whereabouts(ball.global_position).x + 4.0
	var butting: bool = _time > _butts_at and not _tube.broken
	var side := float(_tube._pane[2])
	if butting:
		wanted = (float(_tube._pane[0]) + float(_tube._pane[1])) / 2.0
	var step := clampf(wanted - _along, -22.0 * delta, 22.0 * delta)
	_along = clampf(_along + step, 2.0, _tube._points.size() - 3.0)
	var away := AWAY + sin(_time * 0.7) * 1.2
	if butting and absf(wanted - _along) < 1.0:
		var part := fmod(_time, 3.0)
		away = lerpf(AWAY + 3.0, 7.6, smoothstep(1.6, 2.1, part))
		if part > 2.1 and part - delta <= 2.1:
			_tube.hit_pane(30.0, Vector3(_along, side * 4.6, 2.4))
			if _tube.hurt > 60.0:
				_butts_at = INF
	var to: Vector3 = _tube.at(_along, side * away, 3.0 + sin(_time * 0.9) * 0.6)
	var way: Vector3 = _tube.ahead(_along)
	if butting:
		way = -_tube._rights[roundi(_along)] * side
	elif step < -0.01:
		way = -way
	var turn := Basis.looking_at(way, Vector3.UP)
	_body.global_position = _body.global_position.lerp(to, 1.0 - exp(-4.0 * delta)) if _time > 0.1 else to
	_body.global_basis = Basis(_body.global_basis.get_rotation_quaternion().slerp(turn.get_rotation_quaternion(), 1.0 - exp(-3.0 * delta)))
