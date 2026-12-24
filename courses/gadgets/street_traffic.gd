extends Node3D
## Taxis on a two-way street, and the lights that stop them. Lanes run along z: the one on
## the left goes up the course (towards -z), the one on the right comes back. All of them
## move and stop together, by the course's clock, so the lights never lie.
##
## `crossings` is where the lights are, a list of z. They have to be a whole number of
## `gap`s apart, `gap` being the distance from one taxi to the next, so that nobody stops
## on a crossing. `lane` is how far from the middle the taxis drive, `from` and `to` the
## tunnels at the two ends, `go` and `stop` how many seconds the traffic runs and waits.
##
## A taxi on the move sends a ball flying the way it is going. Land on the roof of one and
## it gives you a lift: TAXI puts you out by the kerb at `drop`, [x, z], and NOPE goes
## round the block and leaves you at `home`, [x, z]. BUSY bounces you off its sign.

const SIZE := Vector3(3.4, 1.5, 7.5)
const CAB := Vector3(3.0, 0.8, 4.2)
## How far the underside floats over the road.
const FLOAT := 0.3
const COLORS := {"TAXI": Color("ff8a2a"), "NOPE": Color("3a4cff"), "BUSY": Color("a83a8a")}

var _course: Course
var _road := -0.35
var _lane := 3.9
var _gap := 22.6667
var _from := 82.0
var _to := -98.0
var _go := 6.0
var _stop := 5.0
var _hops := 2
var _crossings: Array = []
var _drop := Vector2.ZERO
var _home := Vector2.ZERO
var _count := 0
var _taxis: Array[Dictionary] = []
var _lamps: Array[Dictionary] = []
var _flung := {}
## Whoever is getting a lift: the ball, its taxi and how long it has been on.
var _riders: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_road = piece.number("road", -0.35)
	_lane = piece.number("lane", 3.9)
	_gap = piece.number("gap", 22.6667)
	_from = piece.number("from", 82.0)
	_to = piece.number("to", -98.0)
	_go = piece.number("go", 6.0)
	_stop = piece.number("stop", 5.0)
	_hops = int(piece.number("hops", 2))
	_crossings = piece.data.get("crossings", [0])
	_drop = _flat(piece.data.get("drop", [0, 0]))
	_home = _flat(piece.data.get("home", [0, 0]))
	_count = roundi((_from - _to) / _gap)
	var signs := {-1: piece.data.get("up", ["TAXI"]), 1: piece.data.get("down", ["BUSY"])}
	for side: int in signs:
		for i in _count:
			_taxis.append(_make_taxi(side, i, str(signs[side][i % signs[side].size()])))
	for z: float in _crossings:
		_make_lights(z, piece.number("wide", 7.0), piece.number("kerb", 9.0))


func _flat(from: Array) -> Vector2:
	return Vector2(from[0], from[1])


func _make_taxi(side: int, i: int, kind: String) -> Dictionary:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	add_child(body)
	var paint := Build.material(COLORS.get(kind, COLORS.TAXI), 0.25)
	var low := FLOAT + SIZE.y / 2.0
	Build.collision(body, Build.box_shape(SIZE), Vector3(0, low, 0))
	Build.mesh(body, Build.box_mesh(SIZE), Vector3(0, low, 0), paint)
	var top := FLOAT + SIZE.y + CAB.y / 2.0
	Build.collision(body, Build.box_shape(CAB), Vector3(0, top, 0))
	Build.mesh(body, Build.box_mesh(CAB), Vector3(0, top, 0), Build.material(Color("20183c")))
	for each: float in [-1.0, 1.0]:
		Build.mesh(body, Build.box_mesh(Vector3(0.7, 0.35, 0.1)), Vector3(each * 1.15, low, -SIZE.z / 2.0), Build.material(Color("fff6d0"), 1.2))
		Build.mesh(body, Build.box_mesh(Vector3(0.7, 0.35, 0.1)), Vector3(each * 1.15, low, SIZE.z / 2.0), Build.material(Color("ff3b4a"), 0.9))
	Build.mesh(body, Build.box_mesh(Vector3(SIZE.x * 0.9, 0.08, SIZE.z * 0.9)), Vector3(0, FLOAT, 0), Build.material(Color("9feaff"), 0.9))
	Build.mesh(body, Build.box_mesh(Vector3(2.2, 0.8, 0.3)), Vector3(0, top + CAB.y / 2.0 + 0.45, CAB.z / 2.0 - 0.3), Build.material(Color("2a1c08")))
	for turn: float in [0.0, PI]:
		var word := Label3D.new()
		word.text = kind
		word.font_size = 90
		word.pixel_size = 0.008
		word.modulate = Color("ffe04a")
		word.position = Vector3(0, top + CAB.y / 2.0 + 0.45, CAB.z / 2.0 - 0.3 + (0.17 if turn == 0.0 else -0.17))
		word.rotation.y = turn
		body.add_child(word)
	# The front is its own -z.
	body.rotation.y = 0.0 if side < 0 else PI
	var made := {"body": body, "side": side, "i": i, "kind": kind}
	_put(made)
	return made


func _make_lights(z: float, wide: float, kerb: float) -> void:
	for side: float in [-1.0, 1.0]:
		# For players, at the far left of the crossing on each side, facing across the road.
		var post := Build.box(self, Vector3(side * (kerb + 0.6), 2.2, z - side * (wide + 0.6)), Vector3(0.3, 4.4, 0.3), Color("4a3a8a"))
		Build.mesh(post, Build.box_mesh(Vector3(0.4, 3.0, 1.8)), Vector3(0, 3.6, 0), Build.material(Color("15102a")))
		for face: float in [-1.0, 1.0]:
			var out := face * 0.24
			var wait := Build.mesh(post, Build.cylinder_mesh(0.5, 0.06), Vector3(out, 4.35, 0), Build.material(Color("ff3b4a"), 1.0))
			wait.rotation_degrees.z = 90.0
			var flag := Node3D.new()
			flag.position = Vector3(out, 2.95, 0)
			post.add_child(flag)
			var green := Build.material(Color("4dff6a"), 1.0)
			Build.mesh(flag, Build.box_mesh(Vector3(0.06, 1.2, 0.1)), Vector3(0, 0, 0.3), green)
			Build.mesh(flag, Build.box_mesh(Vector3(0.06, 0.5, 0.7)), Vector3(0, 0.35, -0.05), green)
			Build.mesh(flag, Build.box_mesh(Vector3(0.06, 0.08, 1.2)), Vector3(0, -0.6, 0), green)
			_lamps.append({"wait": wait, "go": flag})
		# For the taxis, facing whoever is coming.
		var near := z - side * (wide + 1.6)
		var traffic := Build.box(self, Vector3(side * (kerb + 0.6), 2.0, near), Vector3(0.25, 4.0, 0.25), Color("4a3a8a"))
		Build.mesh(traffic, Build.box_mesh(Vector3(0.9, 2.0, 0.4)), Vector3(0, 2.8, 0), Build.material(Color("15102a")))
		var red := Build.mesh(traffic, Build.cylinder_mesh(0.3, 0.06), Vector3(0, 3.3, -side * 0.24), Build.material(Color("ff3b4a"), 1.0))
		var green_ := Build.mesh(traffic, Build.cylinder_mesh(0.3, 0.06), Vector3(0, 2.4, -side * 0.24), Build.material(Color("4dff6a"), 1.0))
		red.rotation_degrees.x = 90.0
		green_.rotation_degrees.x = 90.0
		_lamps.append({"wait": green_, "go": red})


## Seconds into this round of the lights. The traffic goes first and then waits.
func beat() -> float:
	return fposmod(_course.clock, _go + _stop)


## Whether it is safe to cross.
func safe() -> bool:
	return beat() > _go


## How far every taxi has driven by now, and how fast they are going.
func _driven() -> Vector2:
	var round_ := floorf(_course.clock / (_go + _stop))
	var part := minf(beat() / _go, 1.0)
	var far := _gap * _hops
	return Vector2((round_ + part * part * (3.0 - 2.0 * part)) * far, 6.0 * part * (1.0 - part) * far / _go)


func _put(it: Dictionary) -> void:
	var long := _count * _gap
	# Halfway between two crossings when they stop.
	var start := float(_crossings[0]) + _gap / 2.0
	var z: float = start + it.i * _gap + it.side * _driven().x
	it.body.position = Vector3(it.side * _lane, _road, _to + fposmod(z - _to, long))


func _physics_process(_delta: float) -> void:
	var speed := _driven().y
	for it in _taxis:
		_put(it)
	# The last second of green flashes.
	var show_go := safe() and (beat() < _go + _stop - 1.2 or fmod(_course.clock, 0.3) < 0.18)
	for lamp in _lamps:
		lamp.go.visible = show_go
		lamp.wait.visible = not safe()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not ball.held and Engine.get_physics_frames() > int(_flung.get(ball, 0)):
			_meet(ball, speed)
	for rider in _riders.duplicate():
		_carry(rider)


func _meet(ball: Ball, speed: float) -> void:
	for it in _taxis:
		var at: Vector3 = it.body.to_local(ball.global_position)
		if absf(at.x) > SIZE.x / 2.0 + 0.35 or absf(at.z) > SIZE.z / 2.0 + 0.6:
			continue
		if at.y > FLOAT + SIZE.y:
			if at.y < FLOAT + SIZE.y + CAB.y + 0.7 and absf(at.x) < SIZE.x / 2.0:
				_land(ball, it)
		elif speed > 2.0:
			_flung[ball] = Engine.get_physics_frames() + 30
			# Off the front it goes on ahead, off a corner it goes to the side.
			var out := clampf(at.x / (SIZE.x / 2.0), -1.0, 1.0)
			var way: Vector3 = (it.body.basis * Vector3(out * 0.8, 0, -1)).normalized()
			_course.announce(self, &"honk", [it.i, it.side])
			ball.linear_velocity = way * maxf(ball.linear_velocity.length() * 0.6, speed * 1.5 + 4.0) + Vector3.UP * 3.0
			ball.angular_velocity = Vector3.UP.cross(way) * speed / Ball.RADIUS
			ball.unsettle()
		return


## It rears up a bit when it hits something.
func honk(i: int, side: int) -> void:
	for it in _taxis:
		if it.i == i and it.side == side:
			var tween := create_tween()
			tween.tween_property(it.body, "rotation:x", 0.08, 0.08)
			tween.tween_property(it.body, "rotation:x", 0.0, 0.3)


func _land(ball: Ball, it: Dictionary) -> void:
	if it.kind == "BUSY":
		var out := signf(ball.global_position.x - it.body.global_position.x)
		if ball.linear_velocity.y < 1.0:
			ball.linear_velocity = Vector3(out * 5.0, 6.0, ball.linear_velocity.z * 0.6)
			ball.unsettle()
		return
	ball.hold()
	_riders.append({"ball": ball, "taxi": it, "out": false})


func _carry(rider: Dictionary) -> void:
	if not is_instance_valid(rider.ball) or not rider.ball.held:
		_riders.erase(rider)
		return
	var ball: Ball = rider.ball
	var body: Node3D = rider.taxi.body
	ball.global_position = body.global_position + body.basis * Vector3(0, FLOAT + SIZE.y + CAB.y + 0.2, -0.6)
	if rider.taxi.kind == "TAXI" and body.position.z < _drop.y + 6.0 and body.position.z > _drop.y - 16.0:
		_riders.erase(rider)
		_put_out(ball, _drop)
	elif body.position.z < _to + 9.0:
		# Round the block, which is on nobody's map.
		_riders.erase(rider)
		ball.global_position = Vector3(_lane, _road + 3.0, _home.y)
		_put_out(ball, _home)


## The driver throws you out.
func _put_out(ball: Ball, to: Vector2) -> void:
	var from := ball.global_position
	var aim := Vector3(to.x + _course.dice.randf_range(-1.5, 1.5), 0.2, to.y + _course.dice.randf_range(-2.0, 2.0))
	var time := 1.1
	var gravity := Tuning.value("gravity")
	var way := (aim - from) / time + Vector3.UP * gravity * time / 2.0
	_flung[ball] = Engine.get_physics_frames() + 60
	ball.place(from)
	ball.launch(way)
