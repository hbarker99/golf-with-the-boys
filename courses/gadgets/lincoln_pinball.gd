extends Node3D
## Pinball things for Steep Hill, all from the street itself. Places are [east, north] in
## real metres from the map's middle, as in square_kit.gd.
##
## `road` is the way up the hill, as [east, north] places.
## `doors` stand ajar. A ball that rolls past one gets the door in the back, and goes on up
## the road at least as fast as it came. Each is {"hinge", "edge": [east, north, height above
## the sea] of the door's foot, "high", "out": which way is outside, "color"}.
## `boards` are the shops' signs on the pavement, which spring a ball back into the road:
## [east, north, turn, words, color].
## `barrels` = {"from", "to": how far along the road, "every" so many seconds, "chance",
## "speed", "lane": metres to the right of the road's middle}. They roll down by the course's
## clock and burst at the bottom. They push a rolling ball aside, and hop over one that lies still.

const AJAR := 0.16
const WIDE := 1.75
const HOLD := 0.55
## Balls faster than this get past before the door has opened.
const FAST := 32.0
## The furthest up the road a door sends a ball that was hardly rolling, in real metres,
## and what the setts take off its speed.
const SENDS := 44.0
const DRAG := 3.6
const POP := 2.6
## Knocks one ball can get before it has to lie still again.
const MOST := 5
const BARREL := 0.48
const LINES := ["Mind the door, duck!", "Ooh, sorry!", "We're open!", "Come again!", "Was somebody there?", "It sticks a bit.", "Push, not pull.", "Thought I heard knocking."]
const SIGN := Vector2(0.62, 0.95)


## A sign on the pavement. The ball itself springs off anything in the group "bumpers".
class Board extends StaticBody3D:
	var course: Course
	var shown: Node3D
	var hit := -9.0

	func bump() -> void:
		if course.clock > hit + 0.1 or course.clock < hit:
			course.announce(self, &"wobble", [])

	func wobble() -> void:
		hit = course.clock
		course.boom.emit(global_position, false)

	func _process(_delta: float) -> void:
		var since := course.clock - hit
		shown.rotation.x = sin(since * 26.0) * 0.35 * exp(-since * 4.0) if since >= 0.0 and since < 1.5 else 0.0


var _course: Course
var _kit: GDScript
var _file := {}
var _scale := 1.6
var _road := Curve2D.new()
var _doors: Array[Dictionary] = []
var _knocks := {}
var _rules := {}
var _barrel: Node3D
var _staves: Array[MeshInstance3D] = []
var _seed := 0
var _burst := -9.0
var _bumped := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("square_kit.gd")
	_file = _course.ground(str(piece.data.get("shapes", "")))
	if _kit == null or _file.is_empty():
		return
	_scale = float(_file.scale)
	for at: Array in piece.data.get("road", []):
		_road.add_point(Vector2(at[0], at[1]))
	for each: Dictionary in piece.data.get("doors", []):
		_door(each)
	for each: Array in piece.data.get("boards", []):
		_board(each)
	_rules = piece.data.get("barrels", {})
	if not _rules.is_empty():
		_seed = _course.dice.randi()
		_build_barrel()


## East, north and a height above the sea, to a place in the game.
func _real(at: Array) -> Vector3:
	return Vector3(at[0] - 3.0, at[2] - 60.0, 150.0 - at[1]) * _scale


func _door(from: Dictionary) -> void:
	var out := Vector3(from.out[0], 0, -from.out[1]).normalized()
	var hinge := _real(from.hinge)
	var along := _real(from.edge) - hinge
	along.y = 0.0
	var wide := along.length()
	var high := float(from.high) * _scale
	var frame := Node3D.new()
	# Its x runs from the hinge to the handle, and its z out into the street or into the shop.
	frame.basis = Basis(along / wide, Vector3.UP, (along / wide).cross(Vector3.UP))
	frame.position = hinge
	add_child(frame)
	var side := signf(frame.basis.z.dot(out))
	# What shows behind it once it's open.
	var hall := Build.mesh(frame, Build.box_mesh(Vector3(wide, high, 0.03)), Vector3(wide / 2.0, high / 2.0, side * 0.08), Build.material(Color("2b1c10")))
	_plain(hall, 80.0)
	var leaf := Node3D.new()
	leaf.position.z = side * 0.24
	frame.add_child(leaf)
	var paint := Build.material(Color(str(from.color)))
	var parts := SurfaceTool.new()
	parts.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(parts, Vector3(wide / 2.0, high / 2.0, 0), Vector3(wide, high, 0.07))
	for x: float in [0.28, 0.72]:
		_box(parts, Vector3(wide * x, high * 0.24, 0), Vector3(wide * 0.32, high * 0.3, 0.11))
	Build.mesh(leaf, parts.commit(), Vector3.ZERO, paint).visibility_range_end = 110.0
	var glass := Build.mesh(leaf, Build.box_mesh(Vector3(wide * 0.72, high * 0.42, 0.09)), Vector3(wide / 2.0, high * 0.69, 0), Build.material(Color("f3d9a0"), 0.35))
	_plain(glass, 110.0)
	var knob := Build.mesh(leaf, Build.sphere_mesh(0.07, 8), Vector3(wide * 0.92, high * 0.47, side * 0.09), Build.material(Color("c9a03c")))
	_plain(knob, 30.0)
	# A mat in front, so that the doors that open can be told from the rest.
	var middle := hinge + along / 2.0 + out * 0.95
	var mat := Build.mesh(self, Build.box_mesh(Vector3(wide * 1.15, 0.05, 1.0)), Vector3.ZERO, Build.material(Color("8c2a24")))
	mat.basis = _lying(middle, along / wide)
	mat.position = _on_ground(middle) + mat.basis.y * 0.03
	_plain(mat, 110.0)
	var here := _course_place(hinge + along / 2.0)
	_doors.append({"frame": frame, "leaf": leaf, "side": side, "wide": wide, "out": out, "along": along / wide,
		"middle": hinge + along / 2.0, "opened": -9.0, "far": _road.get_closest_offset(here)})


func _course_place(at: Vector3) -> Vector2:
	return Vector2(at.x / _scale + 3.0, 150.0 - at.z / _scale)


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, float(_kit.height(_file, at.x / _scale, at.z / _scale)) * _scale, at.z)


## Flat on the ground, which slopes.
func _lying(at: Vector3, along: Vector3) -> Basis:
	var out := along.cross(Vector3.UP)
	var x := (_on_ground(at + along * 0.5) - _on_ground(at - along * 0.5)).normalized()
	var z := (_on_ground(at + out * 0.5) - _on_ground(at - out * 0.5)).normalized()
	var up := z.cross(x).normalized()
	return Basis(x, up, x.cross(up))


func _board(from: Array) -> void:
	var board := Board.new()
	board.course = _course
	board.position = _kit.place(_file, from[0], from[1])
	board.rotation.y = deg_to_rad(from[2])
	board.add_to_group("bumpers")
	board.collision_layer = Build.SOLID
	add_child(board)
	var size := SIGN * _scale
	Build.collision(board, Build.box_shape(Vector3(size.x, size.y + 0.8, 0.62)), Vector3(0, size.y / 2.0 - 0.4, 0))
	board.shown = Node3D.new()
	board.add_child(board.shown)
	var frame := SurfaceTool.new()
	var face := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [1.0, -1.0]:
		var half := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, -0.2), Vector3(0, size.y, 0))
		frame.append_from(Build.box_mesh(Vector3(size.x, size.y * 1.1, 0.05)), 0, half * Transform3D(Basis.IDENTITY, Vector3(0, -size.y * 0.5, 0)))
		face.append_from(Build.box_mesh(Vector3(size.x * 0.86, size.y * 0.8, 0.02)), 0, half * Transform3D(Basis.IDENTITY, Vector3(0, -size.y * 0.46, 0.03)))
	Build.mesh(board.shown, frame.commit(), Vector3.ZERO, Build.material(Color("3a2416"))).visibility_range_end = 110.0
	_plain(Build.mesh(board.shown, face.commit(), Vector3.ZERO, Build.material(Color(str(from[4])))), 110.0)
	for side: float in [1.0, -1.0]:
		var words := Label3D.new()
		words.text = str(from[3])
		words.font_size = 56
		words.pixel_size = 0.0042
		words.line_spacing = -8
		words.outline_size = 0
		words.modulate = Color("f6efdc")
		words.double_sided = false
		words.basis = Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, -0.2)
		words.position = Vector3(0, size.y * 0.55, side * (size.y * 0.45 * 0.2 + 0.055))
		words.visibility_range_end = 45.0
		board.shown.add_child(words)


## Drawn without a shadow, and not at all from far off.
static func _plain(what: GeometryInstance3D, seen: float) -> void:
	what.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	what.visibility_range_end = seen


static func _box(tool: SurfaceTool, at: Vector3, size: Vector3) -> void:
	tool.append_from(Build.box_mesh(size), 0, Transform3D(Basis.IDENTITY, at))


func _build_barrel() -> void:
	_barrel = Node3D.new()
	add_child(_barrel)
	var wood := Build.material(Color("7a4a22"))
	var iron := Build.material(Color("2c2c2e"))
	var radius := BARREL * _scale
	for side: float in [1.0, -1.0]:
		var half := Build.mesh(_barrel, Build.cylinder_mesh(radius, radius * 1.25, radius * 0.8), Vector3(side * radius * 0.62, 0, 0), wood)
		half.rotation.z = -side * PI / 2.0
		for hoop: float in [0.18, 0.95]:
			var band := Build.mesh(_barrel, Build.cylinder_mesh(radius * (1.035 - hoop * 0.14), 0.12), Vector3(side * radius * hoop, 0, 0), iron)
			band.rotation.z = PI / 2.0
	# One light stave across each end, so that it can be seen to turn.
	Build.mesh(_barrel, Build.box_mesh(Vector3(radius * 2.52, radius * 1.3, 0.16)), Vector3.ZERO, Build.material(Color("d9b27a")))
	_barrel.visible = false
	for i in 10:
		var stave := Build.mesh(self, Build.box_mesh(Vector3(0.2, radius * 2.2, 0.06)), Vector3.ZERO, wood)
		stave.visible = false
		_staves.append(stave)


## Whether a barrel comes down in this turn, and which side of the lane it keeps to.
## Worked out from the turn's number alone, so that the clock can be wound back.
func _turn(number: int) -> float:
	return float(hash(_seed + number * 7919) % 1000) / 1000.0


## How far along the road the barrel is, or below nought if there's none.
func _rolled() -> float:
	var every := float(_rules.every)
	var number := floori(_course.clock / every)
	if _turn(number) > float(_rules.chance):
		return -1.0
	var gone := fposmod(_course.clock, every) * float(_rules.speed)
	return gone if gone < float(_rules.from) - float(_rules.to) else -1.0


func _barrel_at(gone: float) -> Vector3:
	var number := floori(_course.clock / float(_rules.every))
	var far := float(_rules.from) - gone
	var here := _road.sample_baked(far)
	var way := (_road.sample_baked(far + 1.0) - _road.sample_baked(far - 1.0)).normalized()
	# It comes out from the side at first, and weaves.
	var lane := float(_rules.lane) + sin(gone * 0.13 + _turn(number + 1) * TAU) * 0.55
	here += Vector2(way.y, -way.x) * lerpf(float(_rules.get("start", lane)), lane, smoothstep(0.0, 9.0, gone))
	var at: Vector3 = _kit.place(_file, here.x, here.y)
	return at + Vector3.UP * (BARREL * _scale + absf(sin(gone * 0.42)) * 0.35)


func _physics_process(delta: float) -> void:
	if _file.is_empty():
		return
	var balls: Array[Ball] = []
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or not ball.visible:
			continue
		if ball.settled or ball.linear_velocity.length() < 0.15:
			_knocks.erase(ball)
			continue
		balls.append(ball)
	for each in _doors:
		_watch(each, balls)
	if not _rules.is_empty():
		_roll(balls, delta)


func _watch(door: Dictionary, balls: Array[Ball]) -> void:
	var since: float = _course.clock - door.opened
	if since >= 0.0 and since < 1.5:
		return
	for ball in balls:
		var apart: Vector3 = ball.global_position - door.middle
		var out := apart.dot(door.out)
		var speed := ball.linear_velocity.length()
		if absf(apart.dot(door.along)) > door.wide * 1.1 or out < -0.2 or out > WIDE or apart.y > 1.6 or apart.y < -1.6:
			continue
		if speed > FAST or int(_knocks.get(ball, 0)) >= MOST:
			continue
		_knocks[ball] = int(_knocks.get(ball, 0)) + 1
		# On up the road, to the furthest place it can see from here.
		var end := _furthest(ball.global_position, door)
		var way := end - ball.global_position
		way.y = 0.0
		var far := way.length()
		way = (way / far).rotated(Vector3.UP, deg_to_rad(_course.dice.randf_range(-2.0, 2.0)))
		var rise := maxf(0.0, end.y - ball.global_position.y)
		var hard := maxf(speed, sqrt(2.0 * (DRAG * far + Tuning.value("gravity") * rise)) * _course.dice.randf_range(0.98, 1.08))
		ball.unsettle()
		ball.linear_velocity = way * hard + Vector3.UP * (POP + hard * clampf(rise / far, 0.0, 0.4))
		ball.angular_velocity = Vector3.UP.cross(way) * hard / ball.RADIUS
		_course.announce(self, &"open", [_doors.find(door), _course.dice.randi() % (LINES.size() * 2)])
		return


## The furthest place up the road that a ball can fly to without meeting a wall, a railing or
## somebody out shopping.
func _furthest(from: Vector3, door: Dictionary) -> Vector3:
	var space := get_world_3d().direct_space_state
	var round_it := SphereShape3D.new()
	round_it.radius = 0.5
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = round_it
	ask.collision_mask = Build.SOLID
	ask.transform.origin = from + door.out * 0.6 + Vector3.UP * 0.9
	var best := Vector3.ZERO
	var most := 0.0
	for side: float in [0.0, 1.2, -1.2, 2.2, -2.2]:
		var further := SENDS
		while further > maxf(8.0, most + 2.0):
			var far := float(door.far) + further
			var there := _road.sample_baked(far)
			var way := (_road.sample_baked(far + 1.0) - _road.sample_baked(far - 1.0)).normalized()
			there += Vector2(way.y, -way.x) * side
			var at: Vector3 = _kit.place(_file, there.x, there.y)
			ask.motion = at + Vector3.UP * 0.9 - ask.transform.origin
			if space.cast_motion(ask)[0] >= 1.0:
				most = further
				best = at
			further -= 3.0
	if most > 0.0:
		return best
	var near := _road.sample_baked(float(door.far) + 9.0)
	return _kit.place(_file, near.x, near.y)


func open(index: int, line: int) -> void:
	var door := _doors[index]
	door.opened = _course.clock
	_course.boom.emit(door.middle, false)
	if line < LINES.size():
		_kit.say(door.frame, LINES[line], 4.1)


func _roll(balls: Array[Ball], _delta: float) -> void:
	var gone := _rolled()
	if gone < 0.0:
		_bumped.clear()
		return
	var at := _barrel_at(gone)
	var way := (_barrel_at(gone + 0.5) - at).normalized()
	way.y = 0.0
	for ball in balls:
		var apart := ball.global_position - at
		if apart.length() > BARREL * _scale + 0.75 or _bumped.has(ball):
			continue
		_bumped[ball] = true
		# Off to the side it's on already, and into the air. It keeps the speed it had up the hill.
		var beside := way.cross(Vector3.UP).normalized()
		if apart.dot(beside) < 0.0:
			beside = -beside
		ball.unsettle()
		ball.linear_velocity += beside * 5.5 + Vector3.UP * 4.5
		_course.announce(self, &"clonk", [at])


func clonk(at: Vector3) -> void:
	_course.boom.emit(at, false)


func burst(at: Vector3) -> void:
	_burst = _course.clock
	for i in _staves.size():
		_staves[i].set_meta("from", at)
	_course.boom.emit(at, false)


func _process(_delta: float) -> void:
	for door in _doors:
		var since: float = _course.clock - door.opened
		var part := 0.0
		if since >= 0.0:
			part = clampf(since / 0.07, 0.0, 1.0) * (1.0 - smoothstep(HOLD, HOLD + 0.7, since))
		door.leaf.rotation.y = -door.side * lerpf(AJAR, 1.75, part)
	if _barrel == null:
		return
	var gone := _rolled()
	if gone >= 0.0:
		var at := _barrel_at(gone)
		var way := _barrel_at(gone + 0.5) - at
		_barrel.position = at + Vector3.UP * _hop(at)
		_barrel.basis = Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.RIGHT, gone * _scale / (BARREL * _scale))
	elif _barrel.visible and _course.clock > _burst + 3.0:
		var last := _barrel_at(float(_rules.from) - float(_rules.to))
		if last.distance_to(_barrel.position) < 6.0:
			burst(last)
	_barrel.visible = gone >= 0.0
	var since := _course.clock - _burst
	for i in _staves.size():
		var stave := _staves[i]
		stave.visible = since >= 0.0 and since < 1.6 and _burst >= 0.0
		if stave.visible:
			var out := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / _staves.size() + 0.3)
			var from: Vector3 = stave.get_meta("from")
			stave.position = from + out * (3.0 + i % 3) * since + Vector3.UP * ((5.0 + i % 4) * since - 6.0 * since * since)
			stave.basis = Basis(out.cross(Vector3.UP).normalized(), since * (7.0 + i % 3)) * Basis(Vector3.UP, i)


## Up and over a ball that is lying still.
func _hop(at: Vector3) -> float:
	var most := 0.0
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.visible and not ball.held and ball.linear_velocity.length() < 0.15:
			var apart := ball.global_position - at
			apart.y = 0.0
			most = maxf(most, cos(clampf(apart.length() / 3.2, 0.0, 1.0) * PI / 2.0))
	return most * 1.3
