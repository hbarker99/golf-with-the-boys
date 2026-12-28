extends Node3D
## The finished look of the castle dungeon: the scratched cell, the horned skulls, the
## monster's arms, the skull gates and the crowd round the eternal putter. It touches
## nothing you can hit, and everything hangs clear of where balls roll. For the plain
## version, set `"on": false` on this piece.

const MOSS := Color("4f8a3c")
const PURPLE := Color("6a2fc0")
const GOLD := Color("e8b040")
const CHALK := Color("e6dcef")
const STONE := Color("6c6488")
const PLANK := Color("7a5236")
const POST := Color("6a4a32")
const SKIN := Color("4aa878")
const FUR := Color("6e5a66")
const PINK := Color("d890a0")
## Meshes are joined up in blocks this size, so that each is lit by the lamps near it.
const BLOCK := 10.0
const GATE_COLORS: Array[Color] = [Color("4dff80"), Color("ffb030"), Color("ff4a30")]

class Rat:
	var body: Node3D
	var home := Vector3.ZERO
	var way := Vector3.ZERO
	var along := 0.0
	var turn := 1.0

var _course: Course
var _bones: RefCounted
var _dice := RandomNumberGenerator.new()
## Whatever never moves is built in here, then joined into a few meshes.
var _still: Node3D
var _arms: Array[Node3D] = []
var _rats: Array[Rat] = []
var _gates: Array[Node3D] = []
var _gate_lights: Array[OmniLight3D] = []
var _time := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	if piece.data.get("on", true) == false:
		set_process(false)
		return
	_dice.seed = 7
	_bones = piece.course.gadget("bones.gd").new()
	_still = Node3D.new()
	add_child(_still)
	_walls()
	_cell()
	_hands()
	_pit()
	_vault()
	# The gates and the walls are pieces of their own, which may not be there yet.
	_finish.call_deferred()


func _finish() -> void:
	if not is_inside_tree():
		return
	for i in 3:
		_skull_gate("gate-%d" % (i + 1))
	_join(_still, self)
	for rat in _rats:
		_join(rat.body.get_child(0), rat.body, 100.0)
	for piece: Piece in _course.pieces.values():
		if piece.data.get("file") == "swinging_cage.gd":
			_join_cage(piece)
		if piece.data.get("type") == "box" or piece.data.get("file") == "cardboard_road.gd":
			for shown: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
				_split(shown)
	for light: OmniLight3D in _course.find_children("*", "OmniLight3D", true, false):
		light.distance_fade_enabled = true
		light.distance_fade_begin = 48.0
		light.distance_fade_length = 14.0


# ---- Things that move -------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	for i in _arms.size():
		_arms[i].rotation = Vector3(sin(_time * 0.7 + i * 2.1), 0, sin(_time * 0.53 + i * 1.3)) * 0.018
	for i in _gates.size():
		for state in 3:
			if _gates[i]._lamps[state].visible:
				_gate_lights[i].light_color = GATE_COLORS[state]
	for rat in _rats:
		_scurry(rat, delta)


## Rats keep out of the way of balls.
func _scurry(rat: Rat, delta: float) -> void:
	var from: Node3D = null
	for ball: Node3D in get_tree().get_nodes_in_group("balls"):
		if ball.visible and ball.global_position.distance_to(rat.body.global_position) < 3.5:
			from = ball
	var want := 0.0
	var pace := 1.2
	if from:
		var side := signf((rat.body.global_position - from.global_position).dot(rat.way))
		want = 5.0 * (side if side != 0.0 else 1.0)
		pace = 9.0
	elif fposmod(_time + rat.home.x, 7.0) > 2.0:
		want = rat.along
	var before := rat.along
	rat.along = move_toward(rat.along, want, pace * delta)
	if is_equal_approx(before, rat.along):
		return
	rat.turn = signf(rat.along - before)
	_place_rat(rat)
	rat.body.position.y += absf(sin(_time * 22.0)) * 0.06


func _place_rat(rat: Rat) -> void:
	var at := rat.home + rat.way * rat.along
	if absf(at.x) < 25.0 and at.z < 15.0 and at.y > 30.0:
		at.y = _road(0, 15.0 - at.z)
	rat.body.position = at
	rat.body.basis = Basis.looking_at(rat.way * rat.turn, Vector3.UP)


# ---- Helpers ----------------------------------------------------------------------

## The height of the road `along` metres down one of the sides, counted from 0.
static func _road(side: int, along: float) -> float:
	var t := clampf(along / 30.0, 0.0, 1.0)
	return 40.0 - 4.0 * side - 4.0 * (0.5 * t + 0.5 * (3.0 * t * t - 2.0 * t * t * t))


func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var made := OmniLight3D.new()
	made.position = at
	made.light_color = color
	made.light_energy = energy
	made.omni_range = reach
	add_child(made)
	return made


func _holder(at: Vector3, turn := 0.0, lean := 0.0) -> Node3D:
	var made := Node3D.new()
	made.position = at
	made.rotation_degrees = Vector3(0, turn, lean)
	_still.add_child(made)
	return made


func _sign(at: Vector3, turn: float, words: String, size: Vector2, lean := 0.0, letters := 160) -> void:
	var board := _holder(at, turn, lean)
	_bones.box(board, Vector3.ZERO, Vector3(size.x, size.y, 0.16), PLANK, "wood")
	for side: float in [-1.0, 1.0]:
		_bones.box(board, Vector3(side * (size.x / 2.0 - 0.18), 0, 0.02), Vector3(0.2, size.y + 0.3, 0.2), POST, "wood")
	var text := Label3D.new()
	text.text = words
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.1
	text.font = font
	text.font_size = letters
	text.pixel_size = 0.0045
	text.outline_size = 40
	text.outline_modulate = Color("2a1a18")
	text.modulate = Color("fff2d0")
	text.line_spacing = -30
	text.transform = board.transform * Transform3D(Basis(), Vector3(0, 0, 0.12))
	add_child(text)


func _web(at: Vector3, a: Vector3, b: Vector3, size: float) -> void:
	var ends: Array[Vector3] = []
	for i in 6:
		ends.append(a.slerp(b, i / 5.0) * size * _dice.randf_range(0.8, 1.1))
		_bones.rod(_still, at, at + ends[i], 0.022, CHALK, "plain")
	for ring in 4:
		for i in 5:
			_bones.rod(_still, at + ends[i] * (0.3 + 0.2 * ring), at + ends[i + 1] * (0.3 + 0.2 * ring), 0.018, CHALK, "plain")


## Scratches in fives on a wall. `right` runs along it and `out` points off it.
func _tallies(at: Vector3, right: Vector3, out: Vector3, columns: int, rows: int, color := CHALK) -> void:
	var places := []
	var face := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	for row in rows:
		for column in columns:
			if _dice.randf() < 0.1:
				continue
			var middle := at + out * 0.02 + right * (column * 1.25 + _dice.randf_range(-0.08, 0.08)) \
				+ Vector3.DOWN * (row * 0.95 + _dice.randf_range(-0.07, 0.07))
			for k in 4:
				places.append(Transform3D(face * Basis(Vector3.BACK, _dice.randf_range(-0.12, 0.12)), middle + right * 0.19 * k))
			places.append(Transform3D(face * Basis(Vector3.BACK, 1.15).scaled(Vector3(1, 1.25, 1)), middle + right * 0.29 + out * 0.01))
	_bones.many(_still, Build.box_mesh(Vector3(0.07, 0.62, 0.05)), places, color, "plain")


func _moss(at: Vector3, way: Vector3, side: int, count: int) -> void:
	for i in count:
		var along := _dice.randf_range(0.0, 1.0)
		var spot := at + way * along
		if side >= 0:
			spot.y = _road(side, along * way.length())
		_bones.ball(_still, spot, _dice.randf_range(0.35, 0.8), MOSS.darkened(0.12 * _dice.randi_range(0, 2)), "rock", Vector3(1.0, 0.07, 1.0))


func _rat(home: Vector3, way: Vector3, size := 1.0) -> void:
	var rat := Rat.new()
	rat.home = home
	rat.way = way
	rat.body = Node3D.new()
	add_child(rat.body)
	var body := Node3D.new()
	body.scale = Vector3.ONE * size
	rat.body.add_child(body)
	_bones.ball(body, Vector3(0, 0.26, 0.1), 0.3, FUR, "wool", Vector3(0.8, 0.8, 1.35))
	_bones.ball(body, Vector3(0, 0.3, -0.38), 0.2, FUR, "wool", Vector3(0.85, 0.85, 1.3))
	_bones.ball(body, Vector3(0, 0.27, -0.64), 0.05, PINK, "plain")
	for side: float in [-1.0, 1.0]:
		_bones.ball(body, Vector3(side * 0.15, 0.48, -0.28), 0.11, PINK, "plain", Vector3(1, 1, 0.4))
		_bones.ball(body, Vector3(side * 0.11, 0.36, -0.55), 0.04, Color("ff4040"), "glow")
	var last := Vector3(0, 0.2, 0.48)
	for i in 5:
		var next := last + Vector3(sin(i * 1.1) * 0.12, 0.03 * i - 0.05, 0.2)
		_bones.rod(body, last, next, 0.045 - 0.006 * i, PINK, "plain")
		last = next
	_place_rat(rat)
	_rats.append(rat)


# ---- The places -------------------------------------------------------------------

## Ribs up the walls of the shaft, with arches between them, banners and horned skulls.
func _walls() -> void:
	var sides := [[Vector3(-25, 0, 0), Vector3.FORWARD, Vector3.RIGHT], [Vector3(0, 0, -25), Vector3.RIGHT, Vector3.BACK],
		[Vector3(25, 0, 0), Vector3.BACK, Vector3.LEFT], [Vector3(0, 0, 25), Vector3.LEFT, Vector3.FORWARD]]
	for i in 4:
		var wall: Vector3 = sides[i][0]
		var right: Vector3 = sides[i][1]
		var out: Vector3 = sides[i][2]
		var thick := func(wide: float, tall: float, deep: float) -> Vector3: return right.abs() * wide + out.abs() * deep + Vector3.UP * tall
		for along: float in [-10.0, 0.0, 10.0]:
			var foot := _road(i, along + 15.0) + 7.4
			var at := wall + right * along
			_bones.box(_still, at + Vector3.UP * (foot + 53.0) / 2.0 + out * 0.3, thick.call(1.5, 53.0 - foot, 1.0), STONE, "stone")
			_bones.box(_still, at + Vector3.UP * (foot - 0.35) + out * 0.45, thick.call(2.1, 0.8, 1.4), STONE.lightened(0.15), "stone")
			var head: Node3D = _bones.skull(_still, at + Vector3.UP * (foot + 0.6) + out * 1.1, (out + Vector3.DOWN * 0.45).normalized(), 0.75)
			for side: float in [-1.0, 1.0]:
				_bones.rod(head, Vector3(0.45 * side, 0.4, 0.1), Vector3(1.05 * side, 0.95, 0.1), 0.2, _bones.BONE, "bone", 0.12)
				_bones.rod(head, Vector3(1.05 * side, 0.95, 0.1), Vector3(1.0 * side, 1.6, -0.1), 0.12, _bones.BONE, "bone", 0.02)
		for along: float in [-15.0, -5.0, 5.0, 15.0]:
			_arch(wall + right * along + Vector3.UP * 53.0, right, out, 4.5)
		for along: float in [-5.0, 5.0]:
			_banner(wall + right * along + Vector3.UP * (_road(i, along + 15.0) + 16.5), rad_to_deg(atan2(out.x, out.z)), 7.0)


func _arch(middle: Vector3, right: Vector3, out: Vector3, radius: float) -> void:
	for i in 9:
		var turn := PI * (i + 0.5) / 9.0
		var up := right * -cos(turn) + Vector3.UP * sin(turn)
		var across := up.cross(out).normalized()
		_bones.mesh(_still, Build.box_mesh(Vector3(PI * radius / 9.0 * 1.12, 1.1, 1.0)),
			Transform3D(Basis(across, up, across.cross(up)), middle + up * radius + out * (0.35 if i % 2 else 0.31)), STONE.lightened(0.12 if i == 4 else 0.0), "stone")


func _banner(at: Vector3, turn: float, tall: float) -> void:
	var cloth := _holder(at, turn)
	_bones.rod(cloth, Vector3(-1.6, 0, 0.25), Vector3(1.6, 0, 0.25), 0.12, GOLD, "metal")
	_bones.box(cloth, Vector3(0, -tall / 2.0, 0.22), Vector3(2.6, tall, 0.08), PURPLE)
	for side: float in [-1.0, 1.0]:
		_bones.box(cloth, Vector3(side * 1.15, -tall / 2.0, 0.27), Vector3(0.16, tall, 0.06), GOLD)
		var point := PrismMesh.new()
		point.size = Vector3(1.3, 1.1, 0.08)
		_bones.mesh(cloth, point, Transform3D(Basis(Vector3.BACK, PI), Vector3(side * 0.65, -tall - 0.55, 0.22)), PURPLE)
		_bones.ball(cloth, Vector3(side * 0.24, -tall * 0.42, 0.42), 0.17, PURPLE, "plain", Vector3(1, 1, 0.2))
	_bones.ball(cloth, Vector3(0, -tall * 0.42, 0.3), 0.62, GOLD, "plain", Vector3(1, 0.95, 0.15))
	_bones.box(cloth, Vector3(0, -tall * 0.42 - 0.62, 0.32), Vector3(0.62, 0.42, 0.1), GOLD)


## Where you land: years of scratches, a bed on chains, and a window onto the dusk.
func _cell() -> void:
	_tallies(Vector3(-27, 46.6, 40.6), Vector3.FORWARD, Vector3.RIGHT, 9, 4)
	_tallies(Vector3(-13, 45.4, 35.0), Vector3.BACK, Vector3.LEFT, 5, 3)
	var window := Vector3(-13.0, 48.4, 31.6)
	_bones.box(_still, window, Vector3(0.1, 2.8, 2.6), Color("ff8a70"), "glow")
	_bones.box(_still, window + Vector3(-0.06, -1.0, 0), Vector3(0.1, 0.8, 2.6), Color("8a3a8a"), "glow")
	for i in 4:
		var z := window.z - 0.95 + i * 0.63
		_bones.rod(_still, Vector3(-13.25, 46.9, z), Vector3(-13.25, 49.9, z), 0.1, _bones.IRON, "metal")
	for y: float in [46.75, 49.95]:
		_bones.box(_still, Vector3(-13.15, y, window.z), Vector3(0.5, 0.4, 3.4), STONE.lightened(0.2), "stone")
	_lamp(Vector3(-15.0, 48.2, window.z), Color("ff7a70"), 3.0, 11.0)
	# High enough to roll under.
	_bones.box(_still, Vector3(-14.0, 42.4, 31.6), Vector3(1.96, 0.22, 4.4), PLANK, "wood")
	_bones.box(_still, Vector3(-14.0, 42.6, 31.7), Vector3(1.6, 0.2, 3.8), Color("8a7a5a"), "wool")
	for z: float in [29.6, 33.6]:
		_bones.chain(_still, Vector3(-14.9, 42.5, z), Vector3(-13.1, 44.8, z), 0.0, 0.07)
	for z: float in [36.5, 39.0]:
		_bones.chain(_still, Vector3(-26.9, 45.0, z), Vector3(-26.5, 42.6, z), 0.0, 0.1)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.26
		ring.outer_radius = 0.42
		ring.rings = 10
		ring.ring_segments = 5
		_bones.mesh(_still, ring, Transform3D(Basis(Vector3.RIGHT, 1.2), Vector3(-26.5, 42.3, z)), _bones.IRON, "metal")
	_web(Vector3(-26.95, 51.9, 28.05), Vector3.DOWN, Vector3.BACK, 4.2)
	_web(Vector3(-13.05, 51.9, 28.05), Vector3.DOWN, Vector3.LEFT, 3.8)
	_moss(Vector3(-26.3, 40, 33), Vector3(0, 0, 8.5), -1, 9)
	_moss(Vector3(-13.7, 40, 29), Vector3(0, 0, 12), -1, 8)
	_rat(Vector3(-26.4, 40, 36), Vector3.FORWARD, 1.1)
	_rat(Vector3(-13.7, 40, 35), Vector3.FORWARD)


func _hands() -> void:
	_sign(Vector3(-21.6, 43.9, 7.2), 8, "NO BALL\nGAMES", Vector2(4.8, 2.5), -3, 170)
	_bones.rod(_still, Vector3(-25, 45.9, 7.7), Vector3(-19.2, 45.9, 6.9), 0.13, _bones.IRON, "metal")
	for x: float in [-23.2, -20.0]:
		_bones.chain(_still, Vector3(x, 45.9, 7.3), Vector3(x, 45.0, 7.3), 0.0, 0.07)
	_moss(Vector3(-24.5, 0, 14), Vector3(0, 0, -28), 0, 14)
	_moss(Vector3(24.5, 0, -15), Vector3(0, 0, 30), 2, 12)
	_moss(Vector3(-24.5, 0, 15), Vector3(0, 0, -30), 4, 12)
	_web(Vector3(-24.95, 46.5, 14.9), Vector3.DOWN, Vector3.FORWARD, 3.0)
	_rat(Vector3(-15.55, 39, 10), Vector3.FORWARD, 1.1)
	_rat(Vector3(-24.4, 37, -13), Vector3.FORWARD)
	_lamp(Vector3(-31, 40, 0.5), Color("7affb0"), 5.0, 14.0)
	_sign(Vector3(21.8, 36.2, -13.4), 176, "MIND\nTHE GAP", Vector2(4.0, 2.3), 4)
	_bones.rod(_still, Vector3(25, 38.2, -13.4), Vector3(19.6, 38.2, -13.4), 0.13, _bones.IRON, "metal")
	for x: float in [20.6, 23.0]:
		_bones.chain(_still, Vector3(x, 38.2, -13.4), Vector3(x, 37.3, -13.4), 0.0, 0.07)


## The moat of the castle leaks, and what lives in the pit comes up to see who is there.
## Its arms keep out of the way of the rack's throw and of the jump after the gunpowder.
func _pit() -> void:
	var fall := Vector3(-11, 0, -11)
	for k in 4:
		var off := Vector3(cos(k * 1.7), 0, sin(k * 1.7)) * mini(k, 1)
		var radius := 1.35 if k == 0 else 0.77
		_bones.mesh(self, Build.cylinder_mesh(radius, 57.0, radius * 0.7), Transform3D(Basis(), fall + off + Vector3.UP * 31.5), Color("ff7020"), "flow")
	_bones.box(_still, fall + Vector3.UP * 59.4, Vector3(5.4, 1.6, 5.4), STONE, "stone")
	_bones.mesh(_still, Build.cylinder_mesh(3.5, 0.5), Transform3D(Basis(), fall + Vector3.UP * 3.8), Color("ffb040"), "glow")
	for y: float in [44.0, 17.0]:
		_lamp(fall + Vector3(2.5, y, 2.5), Color("ff6a20"), 7.0, 24.0)
	_lamp(Vector3(1, 17, 0), Color("3affa0"), 8.0, 28.0)
	_lamp(Vector3(11, 33, -7), Color("5affa8"), 5.0, 15.0)
	_arm([Vector3(5, 3, -3), Vector3(4.6, 14, -5.5), Vector3(5.4, 26, -6), Vector3(8, 35.5, -5), Vector3(13, 40.4, -4),
		Vector3(17.6, 40.6, -4), Vector3(20.6, 38.4, -4), Vector3(20.8, 36.2, -4), Vector3(19.2, 35.6, -4), Vector3(18.4, 36.8, -4)], 1.9)
	_arm([Vector3(-7, 3, 4), Vector3(-9, 14, 8), Vector3(-10.6, 25, 7), Vector3(-9.4, 31.5, 5), Vector3(-7.4, 33, 7), Vector3(-7.6, 30.6, 8.4)], 1.6)
	_arm([Vector3(2, 3, -4), Vector3(-3, 11, -7), Vector3(-4, 18, -5), Vector3(-1, 22, -3), Vector3(1.6, 20.6, -4.4), Vector3(0.8, 18.6, -5.4)], 1.4)
	_arm([Vector3(7, 3, 6), Vector3(10.6, 9, 8), Vector3(9, 14.4, 10), Vector3(6, 14.8, 9), Vector3(6.4, 12.6, 8)], 1.2)
	# A grin.
	for i in 15:
		var turn := 2.35 + 0.17 * i
		var root := Vector3(-1, 6.2 - 0.9 * sin(i / 14.0 * PI), 0) + Vector3(cos(turn), 0, sin(turn)) * 6.1
		_bones.rod(_still, root, root + Vector3.UP * 1.1, 0.42, _bones.BONE, "bone", 0.05)


## One arm, through these places, thinner towards the end.
func _arm(places: Array, thick: float) -> void:
	var curve := Curve3D.new()
	for i in places.size():
		var pull: Vector3 = (places[mini(places.size() - 1, i + 1)] - places[maxi(0, i - 1)]) / 6.0
		curve.add_point(places[i] - places[0], -pull, pull)
	var arm := Node3D.new()
	arm.position = places[0]
	add_child(arm)
	var tool := SurfaceTool.new()
	var cups := SurfaceTool.new()
	var cup := Build.sphere_mesh(1.0, 6)
	const STEPS := 40
	var length := curve.get_baked_length()
	var last := curve.sample_baked(0.0)
	for i in STEPS:
		var next := curve.sample_baked(length * (i + 1.0) / STEPS)
		var radius := thick * (1.06 - 0.98 * (i + 1.0) / STEPS)
		var part := Build.cylinder_mesh(radius + thick * 0.025, last.distance_to(next) * 1.12, radius)
		part.radial_segments = 9
		part.rings = 1
		tool.append_from(part, 0, _bones.between(last, next))
		if i > 5:
			var way := (next - last).normalized()
			var under := way.cross(Vector3(0.3, 0.1, 1)).normalized().rotated(way, 0.9)
			for side: float in [-0.42, 0.42]:
				cups.append_from(cup, 0, Transform3D(Basis.from_scale(Vector3.ONE * radius * 0.3), next + under.rotated(way, side) * radius * 0.95))
		last = next
	_bones.mesh(arm, tool.commit(), Transform3D(), SKIN, "scales")
	_bones.mesh(arm, cups.commit(), Transform3D(), Color("f0a8b8"))
	_arms.append(arm)


## Each gate is a mouth, and the lamps that say when it drops are its eyes.
func _skull_gate(id: String) -> void:
	var piece: Piece = _course.pieces.get(id)
	if piece == null:
		return
	for gate: Node in piece.get_children():
		if gate.has_method("lamps_to"):
			gate.lamps_to(Vector3(1.95, 7.6, 2.75), 1.75)
			_gates.append(gate)
			_gate_lights.append(_lamp(piece.position + Vector3(0, 6.6, 4.4), GATE_COLORS[0], 6.0, 13.0))
	for face: float in [1.0, -1.0]:
		var head := _holder(piece.position + Vector3(0, 0, 0.6 * face), 0.0 if face > 0.0 else 180.0)
		_bones.ball(head, Vector3(0, 9.0, 0), 5.0, _bones.BONE, "bone", Vector3(0.97, 0.78, 0.36))
		for side: float in [-1.0, 1.0]:
			_bones.ball(head, Vector3(1.95 * side, 7.7, 1.55), 1.45, _bones.BLACK, "plain", Vector3(1.05, 1.0, 0.42))
			_bones.rod(head, Vector3(0.5 * side, 9.0, 1.9), Vector3(3.7 * side, 9.9, 1.1), 0.42, _bones.BONE, "bone", 0.3)
			# Only a skin on the posts, since those are what the balls hit.
			_bones.box(head, Vector3(4.4 * side, 2.7, 0.3), Vector3(1.24, 6.6, 0.08), _bones.BONE, "bone")
			_bones.ball(head, Vector3(3.6 * side, 6.0, 0.7), 1.15, _bones.BONE, "bone", Vector3(1.1, 0.7, 0.8))
			_bones.box(head, Vector3(0.3 * side, 6.3, 1.75), Vector3(0.34, 0.9, 0.3), _bones.BLACK)
			var from := Vector3(3.4 * side, 11.0, 0.4)
			for k in 4:
				var to := from + Vector3(cos(0.6 + k * 0.35) * side * 0.8, sin(0.6 + k * 0.35), 0.0) * 0.95
				_bones.rod(head, from, to, 0.7 - 0.16 * k, Color("8a7466"), "bone", maxf(0.04, 0.54 - 0.16 * k))
				from = to
		for k in 9:
			var x := -3.4 + 0.85 * k
			_bones.rod(head, Vector3(x, 5.6, 0.55), Vector3(x, 4.4 - 0.25 * (k % 2), 0.6), 0.36, _bones.BONE, "bone", 0.12)


## The eternal putter's vault. Every miss is on the walls, and the crowd never left.
func _vault() -> void:
	var gold := Color("efe2c8")
	_tallies(Vector3(29.0, 27.6, -33), Vector3.RIGHT, Vector3.BACK, 19, 9, gold)
	_tallies(Vector3(53, 27.6, -32.0), Vector3.BACK, Vector3.LEFT, 21, 9, gold)
	_tallies(Vector3(51.6, 28.0, -5), Vector3.LEFT, Vector3.FORWARD, 18, 4, gold)
	# Candles along a ledge, over the balls' heads.
	_bones.box(_still, Vector3(41.0, 18.3, -32.7), Vector3(23.6, 0.35, 0.7), STONE.lightened(0.15), "stone")
	_bones.box(_still, Vector3(52.7, 18.3, -20.0), Vector3(0.7, 0.35, 24.0), STONE.lightened(0.15), "stone")
	var wax := []
	var fire := []
	for i in 74:
		var at := Vector3(_dice.randf_range(29.6, 52.2), 18.47, -32.6) if i % 2 else Vector3(52.6, 18.47, _dice.randf_range(-32.0, -8.6))
		var tall := _dice.randf_range(0.3, 1.0)
		wax.append(Transform3D(Basis.from_scale(Vector3(1, tall, 1)), at + Vector3.UP * tall / 2.0))
		fire.append(Transform3D(Basis(), at + Vector3.UP * (tall + 0.17)))
	_bones.many(_still, Build.cylinder_mesh(0.14, 1.0), wax, Color("f2e8d2"), "plain")
	_bones.many(_still, Build.cylinder_mesh(0.1, 0.36, 0.01), fire, _bones.FIRE, "glow")
	_lamp(Vector3(40, 20.4, -30), Color("ffa84a"), 4.5, 15.0)
	_lamp(Vector3(50, 20.4, -18), Color("ffa84a"), 4.5, 15.0)
	_lamp(Vector3(43.5, 21, -12), Color("ffc070"), 4.0, 11.0)
	_balcony()
	_ball_cage(Vector3(49.6, 29, -29.6))
	# Skulls in a ring for a chandelier.
	var middle := Vector3(41.5, 24.6, -18)
	var ring := TorusMesh.new()
	ring.inner_radius = 2.6
	ring.outer_radius = 2.9
	ring.rings = 14
	ring.ring_segments = 5
	_bones.mesh(_still, ring, Transform3D(Basis(), middle), _bones.IRON, "metal")
	for i in 10:
		var out := Vector3(cos(TAU * i / 10.0), 0, sin(TAU * i / 10.0)) * 2.75
		_bones.skull(_still, middle + out + Vector3.UP * 0.1, out.normalized(), 0.3)
		_bones.mesh(_still, Build.cylinder_mesh(0.14, 0.5, 0.01), Transform3D(Basis(), middle + out + Vector3.UP * 0.65), _bones.FIRE, "glow")
		if i % 2 == 0:
			_bones.rod(_still, middle + out, middle + Vector3.UP * 4.4, 0.05, _bones.IRON, "metal")
	_web(Vector3(52.95, 28.9, -32.95), Vector3.DOWN, Vector3.LEFT, 5.0)
	_web(Vector3(28.05, 28.9, -32.95), Vector3.DOWN, Vector3.RIGHT, 5.0)
	_rat(Vector3(38, 16, -32.4), Vector3.RIGHT, 1.1)


## Out of reach of the balls, on the long wall by the cup.
func _balcony() -> void:
	_bones.box(_still, Vector3(43.5, 19.5, -6.4), Vector3(17.0, 0.35, 2.8), PLANK, "wood")
	_bones.box(_still, Vector3(43.5, 20.1, -5.6), Vector3(16.4, 0.9, 1.1), POST, "wood")
	for i in 5:
		var x := 35.8 + i * 3.85
		_bones.rod(_still, Vector3(x, 18.0, -5.0), Vector3(x, 19.4, -7.4), 0.16, POST, "wood")
	for i in 18:
		var x := 35.2 + i * 0.976
		_bones.rod(_still, Vector3(x, 19.6, -7.7), Vector3(x, 20.6, -7.7), 0.05, POST, "wood")
	_bones.rod(_still, Vector3(35.0, 20.6, -7.7), Vector3(52.0, 20.6, -7.7), 0.09, POST, "wood")
	_sign(Vector3(42.6, 19.25, -7.95), 180, "PUTTS SO FAR:  4,718,206", Vector2(11.0, 1.05), 0, 130)
	var hats: Array[Color] = [Color("d84a3a"), Color("4a7ad8"), GOLD]
	var leans := [0.0, 0.9, 0.0, -0.8, 0.15, 0.0, 1.0, -0.2]
	for row in 2:
		for i in 7:
			var seat := Vector3(37.0 + i * 1.95 + row * 0.8, 20.1 + row * 0.9, -6.9 + row * 1.2)
			var pick := i * 3 + row * 4
			_spectator(seat, leans[pick % 8], hats[(pick / 2) % 3] if pick % 3 == 0 else Color.TRANSPARENT)
	# The marshal, who has never once put his arm down.
	var marshal := _holder(Vector3(50.9, 19.7, -6.7), 25)
	_bones.torso(marshal, Vector3(0, 1.7, 0), Vector3(0, 3.3, 0), Vector3.RIGHT)
	_bones.skull(marshal, Vector3(0, 3.9, 0), Vector3(0, -0.2, -1), 0.6)
	for side: float in [-1.0, 1.0]:
		_bones.limb(marshal, Vector3(0.35 * side, 1.7, 0), Vector3(0.4 * side, 0.85, -0.15), 0.12)
		_bones.limb(marshal, Vector3(0.4 * side, 0.85, -0.15), Vector3(0.4 * side, 0.05, 0), 0.12)
	_bones.limb(marshal, Vector3(-0.75, 3.25, 0), Vector3(-1.2, 2.5, -0.2), 0.1)
	_bones.limb(marshal, Vector3(-1.2, 2.5, -0.2), Vector3(-0.8, 1.8, -0.3), 0.1)
	_bones.limb(marshal, Vector3(0.75, 3.25, 0), Vector3(1.2, 3.7, -0.3), 0.1)
	_bones.limb(marshal, Vector3(1.2, 3.7, -0.3), Vector3(1.0, 4.6, -0.5), 0.1)
	_bones.rod(marshal, Vector3(1.0, 4.2, -0.5), Vector3(1.0, 5.4, -0.5), 0.08, _bones.WOOD, "wood")
	_sign(marshal.transform * Vector3(1.0, 6.2, -0.5), 205, "QUIET\nPLEASE", Vector2(3.3, 1.9), 4, 135)


func _spectator(at: Vector3, lean: float, hat: Color) -> void:
	var body := _holder(at)
	var neck := Vector3(0.25 * lean, 1.6, 0.1 + 0.2 * absf(lean))
	_bones.torso(body, Vector3.ZERO, neck, Vector3.RIGHT, 0.5)
	var head := neck + Vector3(0.25 * lean, 0.5, -0.12)
	_bones.skull(body, head, Vector3(0.35 * lean, -0.3 - 0.4 * absf(lean), -1), 0.5)
	for side: float in [-1.0, 1.0]:
		_bones.limb(body, Vector3(0.3 * side, 0, 0), Vector3(0.4 * side, 0.1, -0.7), 0.1)
		_bones.limb(body, neck + Vector3(0.6 * side, -0.05, 0), Vector3(0.65 * side, 0.75, -0.3), 0.08)
		_bones.limb(body, Vector3(0.65 * side, 0.75, -0.3), Vector3(0.35 * side, 0.25, -0.65), 0.08)
	if hat.a > 0.0:
		_bones.mesh(body, Build.cylinder_mesh(0.52, 0.35, 0.42), Transform3D(Basis(), head + Vector3.UP * 0.5), hat)
		_bones.box(body, head + Vector3(0, 0.36, -0.6), Vector3(0.7, 0.07, 0.6), hat)


## Every ball he has worn out, hung up in a cage.
func _ball_cage(top: Vector3) -> void:
	const RADIUS := 2.0
	var floor_at := top + Vector3.DOWN * 8.6
	_bones.chain(_still, top, floor_at + Vector3.UP * 4.6, 0.0, 0.2)
	_bones.mesh(_still, Build.cylinder_mesh(RADIUS + 0.1, 0.4), Transform3D(Basis(), floor_at), _bones.IRON, "metal")
	for i in 14:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 14.0) * RADIUS
		_bones.rod(_still, floor_at + out, floor_at + out + Vector3.UP * 3.4, 0.09, _bones.RUST, "metal")
		_bones.rod(_still, floor_at + out + Vector3.UP * 3.4, floor_at + Vector3.UP * 4.6, 0.09, _bones.RUST, "metal")
	var balls := []
	for i in 260:
		var turn := _dice.randf() * TAU
		var out := (RADIUS - 0.25) * sqrt(_dice.randf())
		var high := (1.2 + (RADIUS - out) * 0.75) * (1.0 - 0.35 * pow(_dice.randf(), 2.0))
		balls.append(Transform3D(Basis(), floor_at + Vector3(cos(turn) * out, 0.2 + high, sin(turn) * out)))
	_bones.many(_still, Build.sphere_mesh(0.2, 6), balls, Color("e2d8ae"), "plain")


# ---- Fewer, better lit meshes -----------------------------------------------------

## Joins everything under a node by what it is made of and where it is, since thousands
## of little meshes would be slow to draw. Smooth things of any colour go together, with
## the colour painted on.
func _join(from: Node3D, to: Node3D, block := BLOCK) -> void:
	var tools := {}
	var painted := {}
	for shown: GeometryInstance3D in from.find_children("*", "GeometryInstance3D", true, false):
		var place := to.global_transform.affine_inverse() * shown.global_transform
		var many := shown as MultiMeshInstance3D
		var mesh: Mesh = many.multimesh.mesh if many else shown.mesh
		var color: Color = shown.material_override.albedo_color if shown.material_override is StandardMaterial3D \
			else shown.material_override.get_shader_parameter("base")
		var kind := str(shown.get_meta("ps1"))
		if kind in ["plain", "metal", "wool"]:
			var paint := [mesh, color]
			if not painted.has(paint):
				painted[paint] = _painted(mesh, color)
			mesh = painted[paint]
			kind = "painted"
			color = Color.WHITE
		for i in (many.multimesh.instance_count if many else 1):
			var shape := place * many.multimesh.get_instance_transform(i) if many else place
			var key := [kind, color, Vector3i((shape.origin / block).floor())]
			if not tools.has(key):
				tools[key] = SurfaceTool.new()
			tools[key].append_from(mesh, 0, shape)
	from.queue_free()
	for key: Array in tools:
		_bones.mesh(to, tools[key].commit(), Transform3D(), key[1], key[0])


## The swinging cages are forty little meshes each.
func _join_cage(piece: Piece) -> void:
	for body: Node3D in piece.find_children("*", "AnimatableBody3D", true, false):
		var parts := Node3D.new()
		body.add_child(parts)
		for shown: GeometryInstance3D in body.find_children("*", "GeometryInstance3D", true, false):
			shown.reparent(parts)
		_join(parts, body, 100.0)


func _painted(mesh: Mesh, color: Color) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var paint := PackedColorArray()
	paint.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	paint.fill(color)
	arrays[Mesh.ARRAY_COLOR] = paint
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


## A mesh is lit by eight lamps at most, which is too few for a whole wall. So big ones
## are drawn in blocks. What the balls hit stays as it was.
func _split(shown: MeshInstance3D) -> void:
	var size := shown.mesh.get_aabb().size
	if not shown.visible or maxf(size.x, maxf(size.y, size.z)) < BLOCK * 1.3:
		return
	var parts: Array[Dictionary] = []
	if shown.mesh is BoxMesh:
		var count := Vector3i((size / BLOCK).ceil())
		var part := Vector3(size.x / count.x, size.y / count.y, size.z / count.z)
		var mesh := Build.box_mesh(part)
		for x in count.x:
			for y in count.y:
				for z in count.z:
					parts.append({"mesh": mesh, "at": (Vector3(x, y, z) + Vector3.ONE * 0.5) * part - size / 2.0})
	else:
		for surface in shown.mesh.get_surface_count():
			for mesh in _cut(shown.mesh.surface_get_arrays(surface)):
				mesh.surface_set_material(0, shown.mesh.surface_get_material(surface))
				parts.append({"mesh": mesh, "at": Vector3.ZERO})
	for part in parts:
		var made := MeshInstance3D.new()
		made.mesh = part.mesh
		made.transform = shown.transform.translated_local(part.at)
		made.material_override = shown.material_override
		if shown.has_meta("ps1"):
			made.set_meta("ps1", shown.get_meta("ps1"))
		shown.get_parent().add_child(made)
	shown.visible = false


func _cut(arrays: Array) -> Array[ArrayMesh]:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
	var blocks := {}
	for i in range(0, order.size(), 3):
		var middle := (points[order[i]] + points[order[i + 1]] + points[order[i + 2]]) / 3.0
		var key := Vector3i((middle / BLOCK).floor())
		if not blocks.has(key):
			blocks[key] = PackedInt32Array()
		blocks[key].append_array(order.slice(i, i + 3))
	var made: Array[ArrayMesh] = []
	for key: Vector3i in blocks:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in blocks[key]:
			if arrays[Mesh.ARRAY_COLOR]:
				tool.set_color(arrays[Mesh.ARRAY_COLOR][k])
			tool.set_normal(arrays[Mesh.ARRAY_NORMAL][k])
			tool.add_vertex(points[k])
		made.append(tool.commit())
	return made
