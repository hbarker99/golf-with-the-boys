extends Node3D
## An arcade coin pusher. Shelves step down towards -x, and on each one a pusher slides
## out from under the shelf above and shoves whatever is there towards the front. There is
## a lip along the front with a chute at one end, and past that end is a drop into the sea.
## So putt along the shelf, stop by the chute, and the machine does the rest.
##
## `at` is the middle of the top shelf's back edge. `shelves` has a line for each, from the
## top: [how far down from the first, which end the gap is, -1 or 1 along z]. `depth` and
## `width` are the size of a shelf, `gap` how wide the way off it is, `reach` how far the
## pushers come out and `period` how long they take, in seconds. `door` is where the lane
## comes in at the end across from the first gap: [middle, half width], measured forwards
## from the back edge. `coins` is how many there are on each shelf. Coins that drop off the
## bottom come back at the top.
## With `scenery` it moves, but nothing touches it.

const LIP := 0.5
const EDGE := 0.35
## As wide as a rail in pier_lane.gd.
const LANE_RAIL := 0.35
const FLOOR := 0.36
## Low enough that a ball riding back on one meets the face under the chute, not its slope.
const PUSHER := 0.76
## The chute off a shelf: how far back it starts and how far it drops. Steep enough to
## beat the ball's rolling resistance, so a ball that gets this far always goes over.
const CHUTE := 2.8
const CHUTE_DROP := 0.62
## The end past the chute is closed for this much at the front, to bank off, and open
## the rest of the way.
const STOP := 1.9
## How far the pushers draw back under the shelf above, so a ball that came down the chute
## onto one is always wiped off onto the shelf.
const TUCK := 0.4
const COIN := 0.5
const COIN_THICK := 0.18
const GOLD := Color("f3cf57")
const FELT := Color("5b8f86")
const CASE := Color("3f8fc4")
const BRASS := Color("e0b23a")

var _course: Course
var _depth := 5.0
var _width := 12.0
var _reach := 3.6
var _period := 5.0
var _coins: Array[RigidBody3D] = []
var _pushers: Array[Node3D] = []
var _homes: Array[Vector3] = []
var _time := 0.0
var _bottom := 0.0
var _solid := true


func setup(piece: Piece) -> void:
	_course = piece.course
	_solid = not piece.data.get("scenery", false)
	_depth = piece.number("depth", 5.0)
	_width = piece.number("width", 12.0)
	_reach = piece.number("reach", 3.6)
	_period = maxf(1.5, piece.number("period", 5.0))
	var gap := piece.number("gap", 2.6)
	var door: Array = piece.data.get("door", [3.0, 1.7])
	var count := int(piece.number("coins", 8))
	var shelves: Array = piece.data.get("shelves", [[0, -1]])
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for k in shelves.size():
		var y := -float(shelves[k][0])
		var way := float(shelves[k][1])
		var back := -_depth * k
		var middle := back - _depth / 2.0
		var front := back - _depth
		_bottom = y
		_block(Vector3(middle + CHUTE / 2.0, y - FLOOR / 2.0, 0), Vector3(_depth - CHUTE, FLOOR, _width), FELT)
		# The lip, up to the gap. It sits on the shelf, so its foot can't catch a ball.
		var long := _width - gap
		_block(Vector3(front + CHUTE / 2.0, y - FLOOR / 2.0, -way * gap / 2.0), Vector3(CHUTE, FLOOR, long), FELT)
		# Under the front edge, down to the pusher's top, so nothing rides back in under it.
		if k + 1 < shelves.size():
			var under := float(shelves[k + 1][0]) - float(shelves[k][0]) - PUSHER - 0.04 - FLOOR
			_block(Vector3(front + 0.15, y - FLOOR - under / 2.0, -way * gap / 2.0), Vector3(0.3, under, long), FELT)
			var foot := under + FLOOR - CHUTE_DROP
			_block(Vector3(front + 0.15, y - CHUTE_DROP - 0.02 - foot / 2.0, way * long / 2.0), Vector3(0.3, foot, gap), BRASS)
		_chute(Vector3(front + CHUTE, y, way * long / 2.0), gap)
		_block(Vector3(front + EDGE / 2.0, y + LIP / 2.0, -way * gap / 2.0), Vector3(EDGE, LIP, long), BRASS)
		_block(Vector3(front + STOP / 2.0, y + 0.1 - CHUTE_DROP / 2.0, way * (_width / 2.0 + EDGE / 2.0)), Vector3(STOP, 0.8 + CHUTE_DROP, EDGE), CASE)
		# The near end is closed, apart from where the lane comes in at the top.
		var near := -way * (_width / 2.0 + EDGE / 2.0)
		if k == 0:
			# The lane's own rails come in here, so this starts behind them.
			var from := float(door[0]) - float(door[1]) - LANE_RAIL
			var to := float(door[0]) + float(door[1]) + LANE_RAIL
			_block(Vector3(back - from / 2.0, y + 0.1, near), Vector3(from, 0.8, EDGE), CASE)
			if _depth - to > 0.05:
				_block(Vector3(back - (_depth + to) / 2.0, y + 0.1, near), Vector3(_depth - to, 0.8, EDGE), CASE)
		else:
			_block(Vector3(middle, y + 0.1, near), Vector3(_depth, 0.8, EDGE), CASE)
		_pusher(Vector3(back, y, 0), k)
		for i in count:
			_homes.append(Vector3(front + EDGE + COIN + 0.05 + dice.randf() * 0.3, y + COIN_THICK * 0.6, lerpf(-_width / 2.0 + 0.9, _width / 2.0 - 0.9, (i + 0.5) / count)))
	for home in _homes:
		_coin(home)
	_move(0.0)


func _block(at: Vector3, size: Vector3, color: Color) -> void:
	if _solid:
		Build.box(self, at, size, color)
	else:
		Build.mesh(self, Build.box_mesh(size), at, Build.grid_material(color))


## `top` is the middle of its high edge.
func _chute(top: Vector3, wide: float) -> void:
	var made := Build.slab(PackedVector2Array([
		Vector2(-CHUTE, -CHUTE_DROP), Vector2.ZERO, Vector2(0, -CHUTE_DROP - 0.06), Vector2(-CHUTE, -CHUTE_DROP - 0.06)]), wide)
	Build.mesh(self, made.mesh, top, Build.grid_material(BRASS))
	if _solid:
		var body := StaticBody3D.new()
		body.position = top
		add_child(body)
		Build.collision(body, made.shape)


func _pusher(back: Vector3, k: int) -> void:
	var body: Node3D = AnimatableBody3D.new() if _solid else Node3D.new()
	var size := Vector3(_depth - 0.2, PUSHER, _width - 0.1)
	if _solid:
		Build.collision(body, Build.box_shape(size))
	Build.mesh(body, Build.box_mesh(size), Vector3.ZERO, Build.material(BRASS if k % 2 == 0 else BRASS.lightened(0.15)))
	for i in 5:
		Build.mesh(body, Build.box_mesh(Vector3(0.05, 0.3, 1.1)), Vector3(-size.x / 2.0 - 0.01, 0, (i - 2) * _width / 5.0), Build.material(Color("d9574a")))
	body.position = back + Vector3(size.x / 2.0 + TUCK, PUSHER / 2.0 + 0.01, 0)
	body.set_meta("home", body.position)
	add_child(body)
	_pushers.append(body)


func _coin(at: Vector3) -> void:
	var look := Build.cylinder_mesh(COIN, COIN_THICK)
	if not _solid:
		Build.mesh(self, look, at, Build.material(GOLD))
		return
	var coin := RigidBody3D.new()
	coin.collision_layer = Build.LOOSE
	coin.collision_mask = Build.SOLID | Build.LOOSE
	coin.mass = 0.8
	coin.gravity_scale = 1.2
	coin.angular_damp = 1.5
	coin.linear_damp = 0.4
	var slippery := PhysicsMaterial.new()
	slippery.friction = 0.2
	coin.physics_material_override = slippery
	var shape := CylinderShape3D.new()
	shape.radius = COIN
	shape.height = COIN_THICK
	Build.collision(coin, shape)
	Build.mesh(coin, look, Vector3.ZERO, Build.material(GOLD))
	Build.mesh(coin, Build.cylinder_mesh(COIN * 0.72, COIN_THICK + 0.02), Vector3.ZERO, Build.material(BRASS))
	coin.position = at
	add_child(coin)
	_coins.append(coin)


func _physics_process(delta: float) -> void:
	_time += delta
	_move(_time)
	for coin in _coins:
		# Paid out. The house puts it straight back in at the top.
		if coin.position.y < _bottom - 0.5:
			coin.linear_velocity = Vector3.ZERO
			coin.angular_velocity = Vector3.ZERO
			coin.transform = Transform3D(Basis.IDENTITY, Vector3(
				-_depth + 1.0, 2.0, _course.dice.randf_range(-0.35, 0.35) * _width))
			coin.reset_physics_interpolation()


## Every other pusher goes the other way, so there is always one coming.
func _move(time: float) -> void:
	for k in _pushers.size():
		var out := 0.5 - 0.5 * cos(TAU * (time / _period + 0.5 * (k % 2)))
		_pushers[k].position = (_pushers[k].get_meta("home") as Vector3) + Vector3.LEFT * (_reach + TUCK) * out
