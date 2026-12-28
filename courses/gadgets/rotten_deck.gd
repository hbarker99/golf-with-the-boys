extends Node3D
## A patch of rotten boards in a deck. Balls that roll over it hard, land on it or blow up
## beside it crack the boards, and in the end they drop out and leave a hole for the rest
## of the game. `at` is the middle of the patch, level with the deck, `size` how wide and
## long it is, and `boards` how many there are, one behind the other. A ball does harm from
## `gentle` metres a second, and `strength` is how much a board can take.

const THICK := 0.35

var _course: Course
var _size := Vector3.ONE
var _gentle := 12.0
var _strength := 16.0
var _boards: Array[StaticBody3D] = []
var _hurt: Array[float] = []
var _falling: Array[Node3D] = []
## Which board each ball was on, so that it only counts once on the way over.
var _on := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(Vector3(4, THICK, 9))
	_gentle = piece.number("gentle", 12.0)
	_strength = piece.number("strength", 16.0)
	var count := int(piece.number("boards", 7))
	for i in count:
		var long := _size.z / count
		var board := StaticBody3D.new()
		board.position = Vector3(0, -THICK / 2.0, _size.z / 2.0 - (i + 0.5) * long)
		add_child(board)
		Build.collision(board, Build.box_shape(Vector3(_size.x, THICK, long)))
		Build.mesh(board, Build.box_mesh(Vector3(_size.x - 0.08, THICK, long - 0.1)), Vector3.ZERO,
			Build.material(Color("8c7a4e") if i % 2 else Color("7a6a45")))
		_boards.append(board)
		_hurt.append(0.0)


func _ready() -> void:
	_course.boom.connect(_on_boom)


func _physics_process(delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		var over := -1
		if absf(at.x) < _size.x / 2.0 and absf(at.z) < _size.z / 2.0 and at.y > 0.0 and at.y < Ball.RADIUS + 0.12:
			over = clampi(int((_size.z / 2.0 - at.z) / _size.z * _boards.size()), 0, _boards.size() - 1)
		if over >= 0 and _on.get(ball, -1) != over:
			_harm(over, ball.linear_velocity.length() - _gentle)
		_on[ball] = over
	for board: Node3D in _falling.duplicate():
		board.position.y -= 2.4 * delta
		board.rotation.x += 0.5 * delta
		if board.position.y < -4.0:
			_falling.erase(board)
			board.queue_free()


func _on_boom(at: Vector3, explosive: bool) -> void:
	if not explosive:
		return
	for i in _boards.size():
		if _boards[i] and _boards[i].global_position.distance_to(at) < 4.0:
			_harm(i, _strength)


func _harm(i: int, much: float) -> void:
	if much <= 0.0 or _boards[i] == null:
		return
	_hurt[i] += much
	if _hurt[i] >= _strength:
		_course.announce(self, &"give_way", [i])
	else:
		_course.announce(self, &"crack", [i])


func crack(i: int) -> void:
	if _boards[i] == null:
		return
	var line := Build.mesh(_boards[i], Build.box_mesh(Vector3(_size.x * 0.4, 0.02, 0.07)),
		Vector3(_size.x * 0.23 * sin(_hurt[i] * 9.0), THICK / 2.0 + 0.01, 0), Build.material(Color("1c150e")))
	line.rotation.y = sin(_hurt[i] * 5.0) * 0.5


func give_way(i: int) -> void:
	var board := _boards[i]
	if board == null:
		return
	_boards[i] = null
	board.collision_layer = 0
	_falling.append(board)
	_course.shifted.emit()
