extends Node3D
## The dragon, asleep on his gold, until there has been too much noise.
##
## Hard knocks, falling armour, the gong: everything loud calls `hear`, and it adds up.
## His eye shows how close he is. At half he opens it a crack, and at one he wakes: he
## takes a deep breath, and then breathes fire along the whole road, from the tee up. It
## costs a stroke, unless something solid is between you and him. Then he rolls over,
## which moves the gold, and goes back to sleep.
##
## `road` has the points [x, y, z] of the road, and he reaches the ones up to `reach`.
## `head` is where his head lies, `mouth` where it is when he breathes. `back` is a list
## of points [x, y, z] along his back that a ball can roll along, starting where his tail
## joins it, and `tip` the two ends of his tail tip, which thumps up and down every
## `period` seconds. `fling` is where a ball on his back lands when he wakes. Around
## `green` his breath pulls a rolling ball in and pushes it out. `hill` is the middle of
## his gold and `hill_size` how big it is.

signal rolled_over

enum Doing { ASLEEP, RISING, BURNING, ROLLING }

const GREEN := Color("2c8a62")
const GOLD := Color("f2ae30")
const HALF := 0.5
const BREATH_IN := 3.0
## How big his head is.
const SIZE := 1.25
const FIRE := 6.5
const TURN := 2.6
## How many bits his fire is made of in the air, and on the road.
const FLAMES := 64
const LICKS := 18
## Any softer than this and he doesn't hear it.
const QUIET := 6.5
const LOUD := 0.03
## How much of his tail tip's time it lies still, and how high it lifts.
const LIES := 0.5
const LIFT := 1.1
const WIDE := 1.35
## How high the edges of the way along his back are.
const GUARD := 0.95
const PUFF := 7.0
const PULL := 2.4
const TALK := ["zzz... fore...", "zzz... that's a gimme...", "zzz... mulligan...", "zzz... keep your head down...",
	"zzz... never up, never in...", "zzz... it's all in the hips...", "zzz... I had a five there..."]

var _course: Course
var _bones: RefCounted
var _road: Array[Vector3] = []
var _reach := 150
var _head_at := Vector3.ZERO
var _mouth := Vector3.ZERO
var _back: Array[Vector3] = []
var _fling := Vector3.ZERO
var _green := Vector3.ZERO
var _hill := Vector3.ZERO
var _period := 6.0
var _doing := Doing.ASLEEP
var _for := 0.0
var _noise := 0.0
var _hush := 0.0
var _caught: Array[Ball] = []
var _known: Array[Ball] = []
var _ride: StaticBody3D
var _tip: AnimatableBody3D
var _tip_way := Vector3.FORWARD
var _head: Node3D
var _sleeping: Node3D
var _waking: Node3D
var _slits: Array[MeshInstance3D] = []
var _neck: Array[MeshInstance3D] = []
var _flames: Array[MeshInstance3D] = []
var _glow: OmniLight3D
var _says: Label3D
var _wisps: Array[MeshInstance3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	_road = _points(piece.data.get("road", []))
	_reach = int(piece.number("reach", _road.size()))
	_back = _points(piece.data.get("back", []))
	_head_at = Piece.to_vector(piece.data.get("head"), Vector3.ZERO)
	_mouth = Piece.to_vector(piece.data.get("mouth"), Vector3.ZERO)
	_fling = Piece.to_vector(piece.data.get("fling"), Vector3.ZERO)
	_green = Piece.to_vector(piece.data.get("green"), Vector3.ZERO)
	_hill = Piece.to_vector(piece.data.get("hill"), Vector3.ZERO)
	_period = piece.number("period", 6.0)
	_gold(Piece.to_vector(piece.data.get("hill_size"), Vector3(14, 10, 12)))
	_build_back()
	_build_tip(_points(piece.data.get("tip", [])))
	_build_head()
	_show_state()


static func _points(from: Array) -> Array[Vector3]:
	var made: Array[Vector3] = []
	for each: Array in from:
		made.append(Vector3(each[0], each[1], each[2]))
	return made


# What he hears

func asleep() -> bool:
	return _doing == Doing.ASLEEP and _hush <= 0.0


## Something made a noise. One is enough to wake him from nothing.
func hear(how_loud: float) -> void:
	if _doing != Doing.ASLEEP or _course.calm:
		return
	_hush = 5.0
	var was := _noise
	_noise = minf(_noise + how_loud, 1.0)
	if _noise >= 1.0:
		_course.announce(self, "wake")
	elif was < HALF and _noise >= HALF:
		_course.announce(self, "stir")


func stir() -> void:
	_show_state()
	_say("hm?")
	_tell("The dragon stirs. One more racket and he's up.")


func wake() -> void:
	_go(Doing.RISING)
	_caught.clear()
	_say("")
	_course.whoosh.emit(_head_at)
	_tell("You've woken him! Anyone he can see is toast.")


func _on_knock(strength: float, ball: Ball) -> void:
	if strength > QUIET and not ball.held:
		hear((strength - QUIET) * LOUD)


func _tell(text: String) -> void:
	var game := _course.get_parent() as Sandbox
	if game:
		game.hud.toast(text, 3.5)


func _go(what: Doing) -> void:
	_doing = what
	_for = 0.0
	_show_state()


func _balls() -> Array[Ball]:
	var found: Array[Ball] = []
	for each in get_tree().get_nodes_in_group("balls"):
		if each is Ball and not each.held and not each.is_queued_for_deletion():
			found.append(each)
			if not each in _known:
				_known.append(each)
				each.impacted.connect(_on_knock.bind(each))
	return found


# What he does

func _physics_process(delta: float) -> void:
	_for += delta
	_hush = maxf(0.0, _hush - delta)
	_known = _known.filter(func(each: Variant) -> bool: return is_instance_valid(each))
	var balls := _balls()
	_thump()
	match _doing:
		Doing.ASLEEP:
			_puff(balls)
		Doing.RISING:
			if _for > 0.35:
				_throw_off(balls)
			if _for >= BREATH_IN:
				_go(Doing.BURNING)
		Doing.BURNING:
			_burn(balls, _for / FIRE * _reach)
			if _for >= FIRE:
				_go(Doing.ROLLING)
				for piece: Piece in _course.pieces.values():
					if piece.get_child_count() and piece.get_child(0).has_method("shift"):
						piece.get_child(0).call("shift")
				rolled_over.emit()
		Doing.ROLLING:
			if _for >= TURN:
				_noise = 0.0
				_go(Doing.ASLEEP)
				for piece: Piece in _course.pieces.values():
					if piece.get_child_count() and piece.get_child(0).has_method("look_again"):
						piece.get_child(0).call("look_again")
	_pose()


func reaches(point: int) -> bool:
	return point <= _reach


## Whether there is nothing solid between his mouth and a place.
func sees(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(_mouth, at, Build.SOLID)
	ray.exclude = [_ride.get_rid(), _tip.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or (hit.position as Vector3).distance_to(at) < 0.3


## How far up the road a place is, or -1 if it isn't on it.
func _along(at: Vector3) -> int:
	var best := -1
	var near := 7.0
	for i in _road.size():
		var away := _road[i].distance_to(at)
		if away < near:
			near = away
			best = i
	return best


func _burn(balls: Array[Ball], upto: float) -> void:
	for ball in balls:
		if ball in _caught:
			continue
		var where := _along(ball.global_position)
		if where >= 0 and absf(where - upto) < 3.0 and sees(ball.global_position):
			_caught.append(ball)
			_course.announce(self, "toast", [ball])


## One stroke, and your ball stays black for a bit.
func toast(ball: Ball) -> void:
	_course.whoosh.emit(ball.global_position)
	var smoke := _bones.ball(ball.visual(), Vector3.ZERO, Ball.RADIUS * 1.04, Color("241c20"), "rock") as Node3D
	get_tree().create_timer(9.0).timeout.connect(func() -> void:
		if is_instance_valid(smoke):
			smoke.queue_free())
	var game := _course.get_parent() as Sandbox
	if game == null:
		return
	var who := "You"
	if game.game_round:
		for player in game.game_round.players:
			if player.ball == ball:
				if player.done:
					return
				who = player.name
				if player != game.game_round.current():
					player.shots += 1
	if ball == game.ball:
		game.shots += 1
	game.hud.toast("%s got toasted. One stroke." % who, 3.0)


## Whoever is on his back when he gets up is thrown off, up the road.
func _throw_off(balls: Array[Ball]) -> void:
	for ball in balls:
		for i in range(0, _back.size(), 2):
			if ball.global_position.distance_to(_back[i]) < 2.2:
				var time := 2.4
				var way := _fling - ball.global_position
				ball.launch(way / time + Vector3.UP * 0.5 * Tuning.value("gravity") * time)
				break


## Breathing in his sleep: in for a while, a pause, out for a while.
func _breath() -> float:
	return clampf(sin(_course.clock / PUFF * TAU) * 1.6, -1.0, 1.0)


func _puff(balls: Array[Ball]) -> void:
	var nose := _head_at
	for ball in balls:
		var away := ball.global_position - _green
		if absf(away.y) > 2.0 or away.slide(Vector3.UP).length() > 9.0 or ball.settled:
			continue
		var way := (nose - ball.global_position).slide(Vector3.UP).normalized()
		ball.apply_central_force(way * _breath() * PULL * ball.mass)


## His tail tip lies still for a while, and then lifts and thumps down again.
func _thump() -> void:
	var part := fposmod(_course.clock / _period, 1.0)
	var up := 0.0
	if part > LIES:
		up = smoothstep(0.0, 0.12, part - LIES) * (1.0 - smoothstep(0.9, 1.0, part))
	if _doing != Doing.ASLEEP:
		up = 1.0
	_tip.basis = Basis(_tip_way.cross(Vector3.UP).normalized(), -up * asin(LIFT / _tip.get_meta("long")))


# What he is made of

func _gold(size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = _hill
	add_child(body)
	var points := PackedVector3Array()
	for ring in 6:
		var up := sin(ring / 5.0 * PI / 2.0)
		for i in 20:
			points.append(Vector3(cos(i * TAU / 20.0) * size.x * cos(ring / 5.0 * PI / 2.0), up * size.y, sin(i * TAU / 20.0) * size.z * cos(ring / 5.0 * PI / 2.0)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(body, shape)
	_bones.mesh(body, Build.sphere_mesh(1.0, 24), Transform3D(Basis.from_scale(size), Vector3.ZERO), GOLD.darkened(0.2), "rock")
	var bigger := ConvexPolygonShape3D.new()
	var grown := PackedVector3Array()
	for point in points:
		grown.append(point * Vector3(1, 1.03, 1) + Vector3(point.x, 0, point.z).normalized() * 0.3)
	bigger.points = grown
	Build.area(body, Vector3.ZERO, bigger).body_entered.connect(func(ball: Node3D) -> void:
		if Hazards.is_ball(ball):
			_course.lost.emit(ball, "Swallowed by the gold. One stroke penalty."))
	var chance := RandomNumberGenerator.new()
	chance.seed = 6
	var coins := [[], []]
	for i in 1100:
		var turn := chance.randf() * TAU
		var tall := asin(chance.randf() * 0.98)
		var at := Vector3(cos(turn) * cos(tall), sin(tall), sin(turn) * cos(tall))
		var out := (at / size).normalized()
		var tilt := Basis(Quaternion(Vector3.UP, (out + Vector3(chance.randfn(0, 0.2), 0, chance.randfn(0, 0.2))).normalized()))
		coins[0 if i % 3 else 1].append(Transform3D(tilt, at * size + out * 0.05))
	_bones.many(body, _bones.coin(0.45, 0.13), coins[0], Color("ffcf50"), "metal")
	_bones.many(body, _bones.coin(0.45, 0.13), coins[1], Color("d8842a"), "metal")


## How far across and up each edge of the groove along his back is. It starts out flat.
func _groove(part: float) -> PackedVector2Array:
	var deep := 0.15 * smoothstep(0.0, 0.15, part)
	var row := PackedVector2Array([Vector2(-WIDE - 0.5, GUARD)])
	for k in 7:
		var x := lerpf(-WIDE, WIDE, k / 6.0)
		row.append(Vector2(x, x * x * deep))
	row.append(Vector2(WIDE + 0.5, GUARD))
	return row


func _build_back() -> void:
	_ride = StaticBody3D.new()
	add_child(_ride)
	var faces := PackedVector3Array()
	var hull := PackedVector3Array()
	var rows := []
	var hulls := []
	var last := _back.size() - 1
	for i in _back.size():
		var way := (_back[mini(i + 1, last)] - _back[maxi(i - 1, 0)]).slide(Vector3.UP).normalized()
		var side := way.cross(Vector3.UP)
		var row := PackedVector3Array()
		for each in _groove(float(i) / last):
			row.append(_back[i] + side * each.x + Vector3.UP * each.y)
		rows.append(row)
		var part := float(i) / last
		var thick := lerpf(1.3, 3.4, sin(clampf(part * 1.25, 0.0, 1.0) * PI * 0.62)) if part < 0.8 else lerpf(3.0, 0.9, (part - 0.8) / 0.2)
		var under := PackedVector3Array([row[0]])
		for k in 7:
			var turn := PI * (k + 1) / 8.0
			under.append(_back[i] + side * -cos(turn) * maxf(thick, WIDE + 0.6) + Vector3.UP * (0.4 - sin(turn) * thick * 1.2))
		under.append(row[-1])
		hulls.append(under)
		if i % 4 == 2:
			for edge: float in [-1.0, 1.0]:
				var foot := _back[i] + side * edge * (WIDE + 0.45) + Vector3.UP * 0.9
				_bones.rod(self, foot, foot + Vector3.UP * (0.7 + thick * 0.25) - way * 0.4 + side * edge * 0.3, 0.34, Color("b02838"), "plain", 0.02)
	for set: Array in [[rows, faces], [hulls, hull]]:
		for i in last:
			var a: PackedVector3Array = set[0][i]
			var b: PackedVector3Array = set[0][i + 1]
			for k in a.size() - 1:
				(set[1] as PackedVector3Array).append_array([a[k], a[k + 1], b[k], b[k], a[k + 1], b[k + 1]])
	var tops := PackedVector3Array()
	for i in last:
		for k in rows[i].size() - 1:
			tops.append_array([rows[i][k], rows[i][k + 1], rows[i + 1][k], rows[i + 1][k], rows[i][k + 1], rows[i + 1][k + 1]])
	var bottoms := PackedVector3Array()
	for i in last:
		for k in hulls[i].size() - 1:
			bottoms.append_array([hulls[i][k], hulls[i][k + 1], hulls[i + 1][k], hulls[i + 1][k], hulls[i][k + 1], hulls[i + 1][k + 1]])
	_skin(tops, GREEN.lightened(0.12))
	_skin(bottoms, GREEN)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	tops.append_array(bottoms)
	shape.set_faces(tops)
	Build.collision(_ride, shape)


func _skin(faces: PackedVector3Array, color: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	_bones.mesh(self, tool.commit(), Transform3D(), color, "scales")


## A solid wedge that turns about its far end, so that its foot lifts off the road.
func _build_tip(ends: Array[Vector3]) -> void:
	_tip = AnimatableBody3D.new()
	add_child(_tip)
	_tip.position = ends[1]
	var run := ends[0] - ends[1]
	_tip.set_meta("long", run.length())
	_tip_way = -run.slide(Vector3.UP).normalized()
	var side := _tip_way.cross(Vector3.UP)
	# Its foot goes into the road a little, so that there is no edge to catch on.
	var points := PackedVector3Array()
	for along: Vector3 in [run + run.normalized() * 0.3, Vector3.ZERO]:
		for edge: float in [-WIDE, WIDE]:
			points.append(along + side * edge)
			points.append(along + side * edge * 0.9 + Vector3.DOWN * 1.3)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(_tip, shape)
	var faces := PackedVector3Array()
	for four: Array in [[0, 2, 4, 6], [1, 3, 5, 7], [0, 1, 4, 5], [2, 3, 6, 7], [0, 1, 2, 3]]:
		faces.append_array([points[four[0]], points[four[1]], points[four[2]], points[four[2]], points[four[1]], points[four[3]]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	_bones.mesh(_tip, tool.commit(), Transform3D(), GREEN.lightened(0.12), "scales")
	# Guards along both sides, so that what gets on stays on.
	for edge: float in [-1.0, 1.0]:
		var guard := PackedVector3Array()
		for along: Vector3 in [run * 0.86, Vector3.ZERO]:
			for out: float in [WIDE, WIDE + 0.5]:
				guard.append(along + side * edge * out + Vector3.DOWN * 0.5)
				guard.append(along + side * edge * out + Vector3.UP * (0.45 if along != Vector3.ZERO else GUARD))
		var wall := ConvexPolygonShape3D.new()
		wall.points = guard
		Build.collision(_tip, wall)
		for i in 4:
			var foot: Vector3 = run * (0.8 - i * 0.24) + side * edge * (WIDE + 0.25)
			_bones.rod(_tip, foot + Vector3.DOWN * 0.5, foot + Vector3.UP * (0.8 + i * 0.12), 0.42, Color("b02838"), "plain", 0.05)


func _model(parent: Node, file: String, kind: String) -> MeshInstance3D:
	var path := _course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		_course.problem.emit("The model %s doesn't work" % file)
		return null
	var scene := document.generate_scene(state)
	var shape: Mesh = null
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		shape = each.mesh
	scene.free()
	return _bones.mesh(parent, shape, Transform3D(), Color.WHITE, kind) if shape else null


func _build_head() -> void:
	_head = Node3D.new()
	add_child(_head)
	_sleeping = _model(_head, "graveyard-dragon-asleep-head.glb", "painted")
	_waking = _model(_head, "graveyard-dragon-head.glb", "painted")
	# What shows of his eyes when he opens them a crack.
	for side: float in [-1.0, 1.0]:
		_slits.append(_bones.box(_head, Vector3(2.0 * side, 1.65, 2.5), Vector3(0.5, 0.26, 0.95), Color("ffb020"), "glow"))
	for i in 11:
		_neck.append(_bones.ball(self, Vector3.ZERO, lerpf(2.6, 1.9, i / 10.0), GREEN, "scales"))
	for i in FLAMES + LICKS:
		var color: Color = [Color("ffd860"), Color("ff9a28"), Color("ff5a18"), Color("e83a10")][i % 4]
		_flames.append(_bones.ball(self, Vector3.ZERO, 1.0, color, "glow") if i < FLAMES
			else _bones.mesh(self, Build.cylinder_mesh(0.8, 3.0, 0.02), Transform3D(), color, "glow"))
	for i in 14:
		_wisps.append(_bones.ball(self, Vector3.ZERO, 0.11, Color("ffe6c0"), "glow"))
	_glow = OmniLight3D.new()
	_glow.omni_range = 26.0
	_glow.light_color = Color("ffa040")
	add_child(_glow)
	_says = Build.label(self, _head_at + Vector3.UP * 7.0, "Zzz", 130)
	_says.billboard = BaseMaterial3D.BILLBOARD_ENABLED


func _say(text: String) -> void:
	_says.text = text


func _show_state() -> void:
	if _sleeping == null or _waking == null:
		return
	var up := _doing == Doing.RISING or _doing == Doing.BURNING
	_sleeping.visible = not up
	_waking.visible = up
	for slit in _slits:
		slit.visible = not up and _noise >= HALF


## Everything about how he looks follows from what he is doing and for how long.
func _pose() -> void:
	var up := 0.0
	match _doing:
		Doing.RISING: up = smoothstep(0.0, 1.0, _for / 1.4)
		Doing.BURNING: up = 1.0
		Doing.ROLLING: up = 1.0 - smoothstep(0.0, 1.0, _for / 1.6)
	var breath := _breath()
	var low := _head_at + Vector3.UP * 0.12 * breath
	var at := low.lerp(_mouth, up)
	if _doing == Doing.RISING:
		at += Vector3(4, 1.5, -2).normalized() * 1.6 * smoothstep(1.2, BREATH_IN, _for)
	var target := _road[clampi(int(_for / FIRE * _reach), 0, _road.size() - 1)] if _doing == Doing.BURNING else _road[0]
	var facing := (_green - low).slide(Vector3.UP).normalized() + Vector3.DOWN * 0.06
	facing = facing.lerp((target - at).normalized(), up).normalized()
	_head.transform = Transform3D(Basis.looking_at(facing, Vector3.UP) * Basis.from_scale(Vector3.ONE * SIZE), at)
	var from := _hill + Vector3(2, 9.0, 1)
	var nape := at - facing * 4.0 * SIZE + Vector3.UP * 0.3
	var over := from.lerp(nape, 0.5) + Vector3.UP * lerpf(1.5, 5.0, up)
	for i in _neck.size():
		var t := (i + 0.5) / _neck.size()
		_neck[i].position = from.lerp(over, t).lerp(over.lerp(nape, t), t)
	var fire := _doing == Doing.BURNING
	var mouth := at + facing * 1.5
	var across := (_road[clampi(int(_for / FIRE * _reach) + 1, 1, _road.size() - 1)] - _road[clampi(int(_for / FIRE * _reach), 0, _road.size() - 2)]).cross(Vector3.UP).normalized()
	for i in _flames.size():
		_flames[i].visible = fire
		if not fire:
			continue
		var wild := Vector3(sin(i * 5.1 + _for * 9.0), sin(i * 3.3 + _for * 7.0), sin(i * 8.7 + _for * 8.0))
		if i < FLAMES:
			# A jet that starts thin and yellow, and gets fatter on its way down.
			var t := fposmod(_for * 2.4 + i / float(FLAMES), 1.0)
			_flames[i].position = mouth.lerp(target + Vector3.UP * 0.8, t) + wild * t * 2.0
			_flames[i].scale = Vector3.ONE * (0.45 + 1.5 * t) * (1.0 + 0.25 * wild.x)
		else:
			# Flames right across the road where it lands.
			var k := i - FLAMES
			var side := lerpf(-4.8, 4.8, (k % 9) / 8.0)
			var tall := 0.6 + 0.5 * absf(wild.y)
			_flames[i].position = target + across * side + across.cross(Vector3.UP) * (k / 9 - 0.5) * 1.8 + Vector3.UP * 1.4 * tall
			_flames[i].scale = Vector3(1, tall, 1)
	_glow.position = mouth.lerp(target + Vector3.UP * 3.0, 0.7) if fire else at + facing * 3.0
	_glow.light_energy = 14.0 if fire else (6.0 * absf(sin(_for * 9.0)) if _doing == Doing.RISING else (2.0 if _noise >= HALF else 0.0))
	_says.visible = _doing == Doing.ASLEEP
	_says.position = at + Vector3.UP * (6.5 + 0.3 * breath)
	if _doing == Doing.ASLEEP and _hush <= 0.0:
		var slot := int(_course.clock / 5.0)
		_say(TALK[slot / 7 % TALK.size()] if slot % 7 == 5 else ("hm?" if _noise >= HALF else "Zzz"))
	# Sparks going in and out of his nose show which way his breath pulls.
	var nose := at + facing * 2.2 + Vector3.UP * 0.4
	for i in _wisps.size():
		var t := fposmod(-_course.clock * 0.55 * signf(breath) + i * 0.618, 1.0)
		var far := _green - facing.slide(Vector3.UP) * 5.0 + facing.cross(Vector3.UP) * (fposmod(i * 0.37, 1.0) - 0.5) * 11.0 + Vector3.UP * 0.5
		_wisps[i].visible = _doing == Doing.ASLEEP and absf(breath) > 0.35
		_wisps[i].position = nose.lerp(far, t)
