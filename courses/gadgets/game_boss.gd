extends Node3D
## The boss, facing +z. It throws blocks across the lane, `reach` metres in front of it, in
## the columns `throws` (its own x), one after the other, each every `period` seconds. Every
## hit harder than `need` knocks a piece off it, and after some of those it has one arm
## fewer to throw with. After `lives` hits it is gone, and so are the blocks.

const LOOKS := ["...##......##...", "....##....##....", "...##########...", "..############..", ".###WW####WW###.", ".###WK####KW###.", "################", "##.##########.##", "##.#..RRRR..#.##", "...##RRRRRR##...", "..###......###..", ".##..........##."]
const CELL := 0.85
const SLIDE := 1.1
const DEEP := 1.7

var _course: Course
var _reach := 8.0
var _period := 2.7
var _need := 6.0
var _lives := 6
var _left := 6
var _throws: Array = []
var _body: StaticBody3D
var _cells: Array[MeshInstance3D] = []
var _blocks: Array[AnimatableBody3D] = []
var _bar: Array[MeshInstance3D] = []
var _hurt := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_reach = piece.number("reach", 8.0)
	_period = piece.number("period", 2.7)
	_need = piece.number("need", 6.0)
	_lives = int(piece.number("lives", 6))
	_left = _lives
	_throws = piece.data.get("throws", [-5, 0, 5])
	_body = StaticBody3D.new()
	_body.collision_layer = Build.SOLID
	add_child(_body)
	Build.collision(_body, Build.box_shape(Vector3(CELL * 16, 8, DEEP * 2.0)), Vector3.UP * 4.0)
	var paints := {"#": "ff2a3c", "W": "ffffff", "K": "101010", "R": "5a0010"}
	for row in LOOKS.size():
		for col in 16:
			var c: String = LOOKS[row][col]
			if c != ".":
				_cells.append(Build.mesh(_body, Build.box_mesh(Vector3(CELL * 0.96, CELL * 0.96, DEEP * 2.0)), Vector3((col - 7.5) * CELL, (11.5 - row) * CELL, 0), Build.material(Color(paints[c]), 0.45)))
	for i in _lives:
		_bar.append(Build.mesh(self, Build.box_mesh(Vector3(1.3, 0.7, 0.3)), Vector3((i - (_lives - 1) / 2.0) * 1.6, 12.4, 0), Build.material(Color("5dff6a"), 0.9)))
	for i in _throws.size():
		var block := AnimatableBody3D.new()
		block.sync_to_physics = false
		block.collision_layer = Build.SOLID
		add_child(block)
		Build.collision(block, Build.box_shape(Vector3(2, 2, 2)))
		Build.mesh(block, Build.box_mesh(Vector3(1.9, 1.9, 1.9)), Vector3.ZERO, Build.material(Color("ff8a2a"), 0.7))
		_blocks.append(block)
	_throw()


func _throw() -> void:
	for i in _blocks.size():
		var now := fposmod(_course.clock - i * _period / _blocks.size(), _period)
		var along := now / SLIDE
		if along > 1.35 or _left <= i * _lives / _blocks.size():
			_blocks[i].position = Vector3(_throws[i], 1.05, -0.5)
			_blocks[i].visible = false
		else:
			# Along the floor, then down into the trench on the far side.
			_blocks[i].position = Vector3(_throws[i], 1.05 - maxf(0.0, along - 0.95) ** 2 * 60.0, along * (_reach + DEEP))
			_blocks[i].visible = true


func _physics_process(delta: float) -> void:
	_throw()
	if _left <= 0:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.linear_velocity.length() < _need or _course.clock < float(_hurt.get(ball.get_instance_id(), 0.0)):
			continue
		var next := to_local(ball.global_position + ball.linear_velocity * delta * 2.0)
		if absf(next.x) < CELL * 8 + Ball.RADIUS and absf(next.z) < DEEP + Ball.RADIUS and next.y < 8.0:
			_hurt[ball.get_instance_id()] = _course.clock + 1.0
			_course.announce(self, &"ouch", [_left - 1])


func ouch(left: int) -> void:
	_left = left
	_course.boom.emit(global_position + Vector3.UP * 3.0, false)
	for i in _bar.size():
		_bar[i].visible = i < left
	# The same bits go every time, spread out all over it.
	for i in _cells.size():
		if left <= 0 or (i * 7) % (_lives + 2) >= left + 2:
			_drop(_cells[i], i)
	if left <= 0:
		_body.collision_layer = 0
		_course.shifted.emit()
	else:
		var tween := create_tween()
		tween.tween_property(_body, "position:x", 0.4, 0.05)
		tween.tween_property(_body, "position:x", 0.0, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _drop(cell: MeshInstance3D, i: int) -> void:
	if cell.has_meta("gone"):
		return
	cell.set_meta("gone", true)
	var tween := cell.create_tween().set_parallel()
	tween.tween_property(cell, "position", cell.position + Vector3(sin(i * 2.4) * 3.0, -3.0, 2.0 + i % 4), 0.6)
	tween.tween_property(cell, "scale", Vector3.ONE * 0.01, 0.6)
