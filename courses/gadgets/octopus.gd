extends Node3D
## An octopus who plays the shell game with three pots. It drops a pearl into one, shuffles
## them, and waits. Putt into a pot: the one with the pearl throws you out next to the flag,
## and the others throw you out on the far edges of the green. Every so often it does it all
## again, always with the same pearl, so watch closely.
##
## `at` is the ground in the middle of the row, and you come from its +z. `flag` is the cup,
## [x, y, z], `far` a list of places for the wrong pots, `body` where the octopus sits, next
## to the row. `cycle` is how long a turn takes in seconds, `swaps` how many times it swaps
## two pots. `cheats` is the chance that this is a game where it keeps the first ball it gets
## for a while, and then hands it back even closer to the flag, looking guilty.

const WIDE := 2.8
const RADIUS := 1.3
const SHOW := 2.6
const SWAP := 1.0
const WAIT := 1.3
const FLIGHT := 2.2
const JOINTS := 9

var _course: Course
var _lob: GDScript
var _flag := Vector3.ZERO
var _far: Array[Vector3] = []
var _sits := Vector3(-8, 0, -2)
var _cycle := 20.0
var _swaps := 5
var _cheats := false
var _seed := 0
var _pots: Array[AnimatableBody3D] = []
var _doors: Array[Area3D] = []
var _pearl: MeshInstance3D
var _head: Node3D
var _eyes: Array[Node3D] = []
var _arms: Array = []
var _caught: Array[Dictionary] = []
var _leaving := {}
## Which pot stands in each place at the start of turn `_turn`, and what it swaps in it.
var _turn := -1
var _order := [0, 1, 2]
var _moves := []


func setup(piece: Piece) -> void:
	_course = piece.course
	_lob = _course.gadget("lob.gd")
	_flag = Piece.to_vector(piece.data.get("flag", [0, 0, 0]), Vector3.ZERO)
	for each: Array in piece.data.get("far", []):
		_far.append(Piece.to_vector(each, Vector3.ZERO))
	_sits = Piece.to_vector(piece.data.get("body", [-8, 0, -2]), Vector3.ZERO)
	_cycle = piece.number("cycle", 20.0)
	_swaps = int(piece.number("swaps", 5))
	_cheats = _course.happens(piece.id + "-cheats", piece.number("cheats", 0.0))
	_seed = _course.dice.randi()
	var clay := Build.material(Color("c07a45"))
	for i in 3:
		var pot := AnimatableBody3D.new()
		add_child(pot)
		var shape := CylinderShape3D.new()
		shape.radius = RADIUS
		shape.height = 2.4
		Build.collision(pot, shape, Vector3.UP * 1.2)
		Build.mesh(pot, Build.cylinder_mesh(RADIUS, 1.9), Vector3.UP * 0.95, clay)
		Build.mesh(pot, Build.cylinder_mesh(RADIUS, 0.4, 0.75), Vector3.UP * 2.1, clay)
		Build.mesh(pot, Build.cylinder_mesh(0.95, 0.2), Vector3.UP * 2.4, clay)
		Build.mesh(pot, Build.cylinder_mesh(RADIUS + 0.02, 0.16), Vector3.UP * 1.75, Build.material(Color("f2ead8")))
		# The way in, on your side of it.
		Build.mesh(pot, Build.cylinder_mesh(0.75, 0.1), Vector3(0, 0.76, RADIUS - 0.03), Build.material(Color("160c08"))).rotation.x = PI / 2.0
		_pots.append(pot)
		_doors.append(Build.area(pot, Vector3(0, 0.5, RADIUS), Build.box_shape(Vector3(1.6, 1.0, 0.75))))
	_pearl = Build.mesh(self, Build.sphere_mesh(0.42), Vector3.ZERO, Build.material(Color("ffd84a"), 0.7))
	_build_body()
	_move(0.0)


func _build_body() -> void:
	var skin := Build.material(Color("d8504a"))
	_head = Node3D.new()
	_head.position = _sits
	add_child(_head)
	Build.mesh(_head, Build.sphere_mesh(2.3, 20), Vector3(0, 4.6, 0), skin).scale = Vector3(1, 1.25, 1)
	Build.mesh(_head, Build.sphere_mesh(1.8, 20), Vector3(0, 2.1, 0), skin)
	var shape := SphereShape3D.new()
	shape.radius = 2.3
	var solid := StaticBody3D.new()
	_head.add_child(solid)
	Build.collision(solid, shape, Vector3(0, 2.2, 0))
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = Vector3(side * 0.95, 3.0, 1.6)
		_head.add_child(eye)
		Build.mesh(eye, Build.sphere_mesh(0.62), Vector3.ZERO, Build.material(Color.WHITE))
		Build.mesh(eye, Build.box_mesh(Vector3(0.62, 0.2, 0.2)), Vector3(0, 0, 0.53), Build.material(Color("101418")))
		var brow := Build.mesh(_head, Build.box_mesh(Vector3(1.2, 0.22, 0.3)), Vector3(side * 0.95, 3.7, 2.0), skin)
		brow.rotation.z = side * 0.25
		_eyes.append(eye)
	# Six to sit on, and two to play with.
	for i in 6:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / 6.0)
		_reach(_make_arm(skin), _sits + way * 1.4 + Vector3.UP * 1.2, _sits + way * 3.9 + Vector3.UP * 0.25, 0.9)
	for i in 2:
		_arms.append(_make_arm(skin))


func _make_arm(skin: Material) -> Array:
	var arm := []
	for i in JOINTS:
		arm.append(Build.mesh(self, Build.sphere_mesh(0.52 - 0.032 * i, 10), Vector3.ZERO, skin))
	return arm


func _reach(arm: Array, from: Vector3, to: Vector3, bow: float) -> void:
	for i in arm.size():
		var part := float(i) / (arm.size() - 1)
		arm[i].position = from.lerp(to, part) + Vector3.UP * sin(part * PI) * bow
		arm[i].scale = Vector3.ONE * maxf(1.0, from.distance_to(to) / 7.0)


## Works out who stands where at the start of a turn. The swaps come from the seed, so
## every screen shows the same ones.
func _catch_up(turn: int) -> void:
	if turn < _turn:
		_turn = -1
		_order = [0, 1, 2]
	while _turn < turn:
		for move: Array in _moves if _turn >= 0 else []:
			_swap(_order, move)
		_turn += 1
		var dice := RandomNumberGenerator.new()
		dice.seed = hash([_seed, _turn])
		_moves = []
		for i in _swaps:
			var out := dice.randi_range(0, 2)
			_moves.append([0 if out != 0 else 1, 2 if out != 2 else 1, dice.randf() < 0.5])


func _swap(order: Array, move: Array) -> void:
	var first: int = order[move[0]]
	order[move[0]] = order[move[1]]
	order[move[1]] = first


func _physics_process(delta: float) -> void:
	_move(_course.clock)
	for ball: Variant in _leaving.keys():
		if not is_instance_valid(ball) or _leaving[ball] < _course.clock:
			_leaving.erase(ball)
	for i in 3:
		for body in _doors[i].get_overlapping_bodies():
			if body is Ball and not body.held and not _leaving.has(body):
				_catch(body, i)
	for each in _caught.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_caught.erase(each)
			continue
		var pot := _pots[each.pot]
		each.ball.global_position = pot.global_position + Vector3.UP * 1.0
		each.wait -= delta
		pot.rotation.z = sin(each.wait * 30.0) * 0.06
		if each.wait <= 0.0:
			pot.rotation.z = 0.0
			_caught.erase(each)
			_throw(each)


## Puts everything where it is at a moment on the course's clock.
func _move(time: float) -> void:
	var turn := int(time / _cycle)
	var since := time - turn * _cycle
	_catch_up(turn)
	var order := _order.duplicate()
	var busy := []
	var step := (since - SHOW) / SWAP
	for i in _moves.size():
		if step >= i + 1.0:
			_swap(order, _moves[i])
	for place in 3:
		_pots[order[place]].position = Vector3((place - 1) * WIDE, 0, 0)
	if step > 0.0 and step < _moves.size():
		var move: Array = _moves[int(step)]
		var part := smoothstep(0.0, 1.0, step - int(step))
		busy = [_pots[order[move[0]]], _pots[order[move[1]]]]
		var from := (int(move[0]) - 1) * WIDE
		var to := (int(move[1]) - 1) * WIDE
		var round := (to - from) * 0.5 * (1.0 if move[2] else -1.0)
		busy[0].position = Vector3(lerpf(from, to, part), 0, sin(part * PI) * round)
		busy[1].position = Vector3(lerpf(to, from, part), 0, -sin(part * PI) * round)
	var shoulder := _sits + Vector3(0, 2.0, 0) + Vector3(signf(-_sits.x) * 1.5, 0, 0)
	var rest := _sits + Vector3(signf(-_sits.x) * 3.2, 0.3, 3.0)
	var hands := [rest, rest + Vector3(0, 0, -2.6)]
	_pearl.visible = since < SHOW
	if since < SHOW:
		# The pearl comes over, hangs above its pot, and drops in.
		var over := _pots[0].position + Vector3.UP * 4.2
		var high := smoothstep(0.75, 1.0, since / SHOW)
		_pearl.position = rest.lerp(over, smoothstep(0.0, 0.45, since / SHOW)) + Vector3.DOWN * high * 2.4
		hands[0] = _pearl.position + Vector3.UP * 0.6 if high == 0.0 else over + Vector3.UP * 0.6
	elif busy:
		hands = [busy[0].position + Vector3.UP * 2.7, busy[1].position + Vector3.UP * 2.7]
	for i in 2:
		_reach(_arms[i], shoulder, hands[i], 2.2)
	_head.position.y = _sits.y + sin(time * 1.3) * 0.12
	var guilty := not _caught.is_empty() and bool(_caught[0].cheat)
	for eye in _eyes:
		eye.rotation.y = (-signf(_sits.x) * 0.9 if not guilty else signf(_sits.x) * 1.2) + sin(time * 0.8) * 0.15


func _catch(ball: Ball, pot: int) -> void:
	ball.hold()
	_caught.append({"ball": ball, "pot": pot, "wait": WAIT * (3.5 if _cheats else 1.0), "cheat": _cheats})
	_cheats = false


func _throw(each: Dictionary) -> void:
	var to: Vector3 = _flag
	var way := Vector3.RIGHT.rotated(Vector3.UP, _course.dice.randf() * TAU)
	if each.cheat:
		to += way * 0.7
	elif each.pot == 0:
		to += way * _course.dice.randf_range(0.8, 1.8)
	elif not _far.is_empty():
		to = _far[_course.dice.randi_range(0, _far.size() - 1)] + way
	var ball: Ball = each.ball
	var from := _pots[each.pot].global_position + Vector3.UP * 2.8
	_leaving[ball] = _course.clock + 1.0
	ball.place(from)
	ball.release(_lob.through_water(from, to, FLIGHT))
