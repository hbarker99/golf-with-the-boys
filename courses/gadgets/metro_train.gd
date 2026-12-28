extends Node3D
## An underground train that stops at a station with the doors open on both sides, so that a
## ball can go straight through it. It runs along its own z and leaves towards -z, by the
## course's clock: `open` seconds with the doors open, `drive` seconds to leave, `away`
## seconds gone and `drive` seconds to come back. `cars` carriages of `long` metres stand
## with the middle of the first one at the piece, and every carriage has two doors, `doors`
## metres either side of its middle and `door` metres wide.
##
## Whoever is on board when the doors shut leaves with it, and is put out when it comes
## back: on the -x side in a `far` share of the times, on the +x side in the rest.
##
## In some games, a `ghost` share of them, one that doesn't stop comes through while the
## real one is away, now and then, and drags every ball on the platforms along behind it.

const HIGH := 3.6
const HALF := 4.35
const SILL := 4.49
const FAR := 105.0

var _course: Course
var _open := 6.5
var _drive := 3.5
var _away := 3.0
var _cars := 3
var _long := 16.0
var _doors := 4.0
var _door := 3.6
var _far := 0.6
var _ghostly := false
var _salt := 0
var _train: AnimatableBody3D
var _shut: Array[CollisionShape3D] = []
var _leaves: Array[Dictionary] = []
var _boards: Array[Label3D] = []
var _riders: Array[Dictionary] = []
var _was_open := false
var _ghost: Node3D
var _dragged := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_open = piece.number("open", 6.5)
	_drive = piece.number("drive", 3.5)
	_away = piece.number("away", 3.0)
	_cars = int(piece.number("cars", 3))
	_long = piece.number("long", 16.0)
	_doors = piece.number("doors", 4.0)
	_door = piece.number("door", 3.6)
	_far = piece.number("far", 0.6)
	_ghostly = _course.happens(piece.id + "-ghost", piece.number("ghost", 0.15))
	_salt = _course.dice.randi() % 1000
	_train = AnimatableBody3D.new()
	_train.sync_to_physics = false
	add_child(_train)
	for i in _cars:
		_make_car(-i * (_long + 1.0), piece.color("2fd8ff"))
	for each: Array in piece.data.get("boards", []):
		var board := Label3D.new()
		board.double_sided = false
		board.font_size = 120
		board.pixel_size = 0.011
		board.modulate = Color("ffd21f")
		board.outline_size = 20
		board.outline_modulate = Color("14062a")
		board.position = Vector3(each[0], each[1], each[2])
		board.rotation_degrees.y = each[3]
		add_child(board)
		_boards.append(board)
	if _ghostly:
		_ghost = Node3D.new()
		add_child(_ghost)
		for i in 3:
			Build.mesh(_ghost, Build.box_mesh(Vector3(HALF * 2.0, HIGH, _long)), Vector3(0, HIGH / 2.0, -i * (_long + 1.0)), Build.material(Color("0c0a16")))
			for side: float in [-1.0, 1.0]:
				Build.mesh(_ghost, Build.box_mesh(Vector3(0.05, 0.9, _long * 0.8)), Vector3(side * (HALF + 0.02), 2.2, -i * (_long + 1.0)), Build.material(Color("8affc0"), 0.25))
		_ghost.visible = false
	_place()


func _make_car(z: float, edge: Color) -> void:
	var paint := Build.material(Color("2c3a78"), 0.2)
	var trim := Build.material(edge, 0.9)
	# The floor reaches almost to the platforms, or balls would catch in the gap.
	_block(Vector3(0, -0.25, z), Vector3(SILL * 2.0, 0.5, _long), Build.material(Color("4a4488"), 0.1))
	# The roof only stops balls. It can be seen through, so that you can watch yours inside.
	Build.collision(_train, Build.box_shape(Vector3(HALF * 2.0, 0.3, _long)), Vector3(0, HIGH, z))
	for side: float in [-1.0, 1.0]:
		_look(Vector3(side * HALF, HIGH, z), Vector3(0.25, 0.25, _long), trim)
		_look(Vector3(0, HIGH, z + side * _long / 2.0), Vector3(HALF * 2.0, 0.25, 0.25), trim)
		_block(Vector3(0, HIGH / 2.0, z + side * (_long / 2.0 - 0.1)), Vector3(HALF * 2.0, HIGH, 0.2), paint)
		var x := side * (HALF - 0.1)
		# Three pieces of wall with the doors between them.
		var out := _long / 2.0 - _doors - _door / 2.0
		var mid := _doors * 2.0 - _door
		for wall: Array in [[0.0, mid], [_long / 2.0 - out / 2.0, out], [-_long / 2.0 + out / 2.0, out]]:
			_block(Vector3(x, HIGH / 2.0, z + wall[0]), Vector3(0.2, HIGH, wall[1]), paint)
			_look(Vector3(x + side * 0.06, 2.3, z + wall[0]), Vector3(0.14, 1.1, wall[1] * 0.75), Build.material(Color("ffe9a8"), 0.6))
		# A seat under the middle window.
		_block(Vector3(side * (HALF - 0.8), 0.35, z), Vector3(1.2, 0.7, mid - 0.6), Build.material(Color("ff4fa0"), 0.2))
		for end: float in [-1.0, 1.0]:
			var at := z + end * _doors
			_shut.append(Build.collision(_train, Build.box_shape(Vector3(0.2, HIGH, _door)), Vector3(x, HIGH / 2.0, at)))
			for half: float in [-1.0, 1.0]:
				var leaf := _look(Vector3(x, HIGH / 2.0, at + half * _door / 4.0), Vector3(0.12, HIGH, _door / 2.0), trim)
				_leaves.append({"node": leaf, "z": at, "half": half})
		# Poles to hold on to, just outside the way from door to door.
		for along: float in [-6.0, -2.0, 2.0, 6.0]:
			var pole := Vector3(side * 2.6, HIGH / 2.0, z + along)
			Build.collision(_train, Build.cone_shape(0.05, HIGH, 0.05), pole)
			Build.mesh(_train, Build.cylinder_mesh(0.05, HIGH), pole, Build.material(Color("ffd21f"), 0.6))
	for end: float in [-1.0, 1.0]:
		_look(Vector3(0, HIGH / 2.0, z + end * 1.1), Vector3(0.12, HIGH, 0.12), Build.material(Color("ffd21f"), 0.6))


func _block(at: Vector3, size: Vector3, paint: Material) -> void:
	Build.collision(_train, Build.box_shape(size), at)
	_look(at, size, paint)


func _look(at: Vector3, size: Vector3, paint: Material) -> MeshInstance3D:
	return Build.mesh(_train, Build.box_mesh(size), at, paint)


func period() -> float:
	return _open + _drive * 2.0 + _away


## Seconds since the doors last opened.
func beat() -> float:
	return fposmod(_course.clock, period())


func _place() -> void:
	var now := beat()
	var z := 0.0
	if now > _open + _drive + _away:
		var left := 1.0 - (now - _open - _drive - _away) / _drive
		z = FAR * left * left
	elif now > _open:
		var part := minf((now - _open) / _drive, 1.0)
		z = -FAR * part * part
	_train.position.z = z
	_train.visible = absf(z) < FAR - 0.5
	# The leaves take a third of a second, and close before it sets off.
	var gap := clampf(minf(now / 0.35, (_open - now) / 0.35), 0.0, 1.0)
	for leaf in _leaves:
		leaf.node.position.z = leaf.z + leaf.half * _door * (0.25 + 0.5 * gap)
		leaf.node.scale.z = 1.0 - 0.6 * gap
	for board in _boards:
		if now < _open:
			board.text = "DOORS CLOSE %d" % ceili(_open - now)
		elif now < _open + 1.0:
			board.text = "TOO LATE"
		else:
			board.text = "NEXT TRAIN %d" % ceili(period() - now)


func _physics_process(_delta: float) -> void:
	_place()
	var open := beat() < _open - 0.1
	if open != _was_open:
		_was_open = open
		for shape in _shut:
			shape.disabled = open
		if open:
			for rider in _riders:
				_put_out(rider)
			_riders.clear()
		else:
			_shut_in()
	for rider in _riders:
		if is_instance_valid(rider.ball) and rider.ball.held:
			rider.ball.global_position = _train.global_transform * (rider.at as Vector3)
	if _ghostly:
		_haunt()


func _shut_in() -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := _train.to_local(ball.global_position)
		if ball.held or absf(at.x) > SILL or at.y < -0.2 or at.y > HIGH or at.z > _long / 2.0 or at.z < -_cars * (_long + 1.0) + _long / 2.0 + 1.0:
			continue
		ball.hold()
		_riders.append({"ball": ball, "at": Vector3(clampf(at.x, -2.6, 2.6), 0.2, at.z)})


func _put_out(rider: Dictionary) -> void:
	if not is_instance_valid(rider.ball) or not rider.ball.held:
		return
	var ball: Ball = rider.ball
	# Out of the nearest door.
	var best := 1000.0
	for leaf in _leaves:
		if absf(leaf.z - rider.at.z) < absf(best - rider.at.z):
			best = leaf.z
	var side := -1.0 if _course.dice.randf() < _far else 1.0
	ball.place(global_transform * Vector3(side * 2.0, 0.25, best))
	ball.launch(global_basis * Vector3(side * _course.dice.randf_range(6.0, 9.0), 1.5, _course.dice.randf_range(-1.0, 1.0)))


## It comes through in the middle of every other time the real one is away.
func _haunt() -> void:
	var lap := int(floorf(_course.clock / period()))
	var since := beat() - _open - _drive + 0.4
	var here := lap % 3 == (_salt % 3) and since > 0.0 and since < _away + 0.8 and lap > 0
	_ghost.visible = here
	if not here:
		return
	var z := FAR * 0.95 - since * 62.0
	_ghost.position.z = z
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or absf(at.x) < HALF or at.y > 4.0 or absf(at.z - z) > 4.0 or Engine.get_physics_frames() < int(_dragged.get(ball, 0)):
			continue
		_dragged[ball] = Engine.get_physics_frames() + 120
		# Along with it, and never down on to the rails.
		ball.launch(global_basis * Vector3(signf(at.x) * 1.0, 2.0, -_course.dice.randf_range(9.0, 14.0)))
