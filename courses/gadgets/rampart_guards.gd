extends Node3D
## The night watch. Each guard stands beside the walk and turns slowly round with a lantern. A
## ball that the light touches gets fetched with a very long ball retriever, looked at, and
## chucked back to the dark stretch before that guard. It costs no stroke, only the ground.
## There is no light behind the barrels of rampart_barrels.gd, and none beyond `reach`. The
## lantern can't shine down past the ledge either, so there is a dark strip along the edge of
## the walk right under a guard's nose, just wide enough to squeeze a ball through.
##
## When something blows up nearby, a guard swings the light round to look at it for a moment, so
## the town side of the walk is dark. One that is too close gets knocked flat, light and all,
## unless he has a ball to throw back.
##
## Each guard passes the light slowly over the walk, then looks away over the lawn for a moment,
## which is when to putt. They are timed so that a hard putt that gets past the first one
## reaches the second while he is watching.
##
## `guards` is a list of {"along", "reach", "every": seconds for a round, negative to turn the
## other way, "watch": how much of the round is spent on the walk, "away": the second on the
## clock at which the guard starts to look away, "back": how far along the walk a ball
## is thrown back to, "town": whether he stands on the battlements}. Where the light is comes from the course's clock and the last bang.

## Half the angle of the light. What counts as seen is a touch narrower than what is drawn.
const WIDE := 0.15
const KIND := 0.02
const OUT := 1.5
## The same for one on the battlements, and how much higher that is.
const TOWN_OUT := 2.4
const TOWN_UP := 1.75
## How far from the middle of the walk the dark strip starts.
const UNDER := 3.2
## How big they are, and how high the lantern and the top of the hat are.
const SIZE := 0.68
const HIGH := 2.4
const TALL := 3.15
## How much longer a barrel's shadow is than the way to the barrel.
const SHADE := 2.0
## Seconds to swing round to a bang, to stare at it and to go back to the round.
const SWING := 0.35
const STARE := 3.2
const BACK := 1.1
## How far to either side of straight across the walk the light goes slowly, in radians.
const SWEEP := 1.2
## How near a bang makes a guard look, how near it knocks a guard over, and for how long.
const HEARS := 28.0
const FLAT := 6.5
const DOWN := 6.0
const FETCH := 0.22
const PULL := 0.38
const LOOK := 0.75
const THROW := 1.35
const LOB := 7.0
const RED := Color("a8392f")
const SKIN := Color("d9a37e")
const STEEL := Color("8b9098")
const LINES := ["Halt. Who goes there.", "Found another one.", "Is this yours?", "Back you go.", "Not tonight.", "We're closed.", "Third one this evening.", "Mind the wall."]
const FELL := ["I'm fine.", "Nobody saw that.", "Not again.", "Still on duty."]

var _course: Course
var _walk: GDScript
var _all: Array[Dictionary] = []
## Each ball that has been caught: {"guard", "since", "from", "to"}.
var _caught := {}
var _said := 0


func setup(piece: Piece) -> void:
	_course = piece.course
	_walk = _course.gadget("rampart_walk.gd")
	for each: Dictionary in piece.data.get("guards", []):
		_all.append(_guard(each))
	_course.boom.connect(_hear)
	_turn()


func _guard(from: Dictionary) -> Dictionary:
	var along := float(from.along)
	var side := -1.0 if from.get("town", false) else 1.0
	var foot: Vector3 = _walk.spot(along, side * (_walk.half(along) + (OUT if side > 0.0 else TOWN_OUT)), 0.0 if side > 0.0 else TOWN_UP)
	var body := StaticBody3D.new()
	body.position = foot
	add_child(body)
	# A bracket of his own on the outside of the wall.
	Build.mesh(body, Build.box_mesh(Vector3(2.6, 0.4, 2.6)), Vector3.DOWN * 0.2, Build.material(Color("8a623c")))
	var turns := Node3D.new()
	turns.scale = Vector3.ONE * SIZE
	body.add_child(turns)
	Build.mesh(turns, Build.cylinder_mesh(0.95, 2.9, 0.6), Vector3.UP * 1.45, Build.material(RED))
	Build.mesh(turns, Build.sphere_mesh(0.68), Vector3.UP * 3.35, Build.material(SKIN))
	Build.mesh(turns, Build.sphere_mesh(0.2), Vector3(0, 3.3, -0.68), Build.material(Color("d07a5c")))
	Build.mesh(turns, Build.cylinder_mesh(1.0, 0.14), Vector3.UP * 3.75, Build.material(STEEL))
	Build.mesh(turns, Build.sphere_mesh(0.7), Vector3.UP * 3.8, Build.material(STEEL))
	var arm := Build.mesh(turns, Build.box_mesh(Vector3(0.28, 0.28, 1.5)), Vector3(0.45, 2.6, -0.95), Build.material(RED))
	arm.rotation.x = 0.1
	var lantern := Build.mesh(turns, Build.box_mesh(Vector3(0.5, 0.75, 0.5)), Vector3(0.45, 2.1, -1.7), Build.material(Color(1.0, 0.75, 0.32), 3.0))
	Build.mesh(turns, Build.box_mesh(Vector3(0.62, 0.12, 0.62)), Vector3(0.45, 2.55, -1.7), Build.material(Color("4b3a24")))
	var shape := CylinderShape3D.new()
	shape.radius = 0.95 * SIZE
	shape.height = TALL
	Build.collision(body, shape, Vector3.UP * TALL / 2.0)
	var beam := _beam(float(from.reach))
	body.add_child(beam)
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.72, 0.36)
	warm.light_energy = 2.0
	warm.omni_range = 7.0
	warm.position = lantern.position + Vector3.UP * 0.6
	turns.add_child(warm)
	warm.omni_range = 5.5
	# The retriever: a pole that slides out of itself, with a cup on the end.
	var pole := Node3D.new()
	pole.visible = false
	add_child(pole)
	Build.mesh(pole, Build.cylinder_mesh(0.07, 1.0), Vector3(0, 0, -0.5), Build.material(STEEL)).rotation.x = PI / 2.0
	var cup := Build.mesh(self, Build.cylinder_mesh(0.30, 0.22, 0.34), Vector3.ZERO, Build.material(Color("e0503f")))
	cup.visible = false
	var words := Label3D.new()
	words.font_size = 72
	words.outline_size = 18
	words.pixel_size = 0.0095
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3.UP * (TALL + 1.0)
	words.visible = false
	body.add_child(words)
	return {"along": along, "side": side, "foot": foot, "reach": float(from.reach), "every": float(from.every), "watch": float(from.watch), "away": float(from.away),
		"back": float(from.back), "turns": turns, "beam": beam, "warm": warm, "bang": -99.0, "was": 0.0, "to": 0.0, "fell": -99.0, "pole": pole, "cup": cup, "words": words, "until": -9.0}


## The light in the air, fading out as it goes.
func _beam(reach: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var from := Vector3(0, 1.5, 0)
	var steps := 6
	for i in steps:
		var a := lerpf(-WIDE, WIDE, float(i) / steps)
		var b := lerpf(-WIDE, WIDE, float(i + 1) / steps)
		tool.set_color(Color(1.0, 0.76, 0.36, 0.42))
		tool.add_vertex(from)
		tool.set_color(Color(1.0, 0.76, 0.36, 0.0))
		tool.add_vertex(Vector3(sin(a), 0, -cos(a)) * reach + Vector3.UP * 1.2)
		tool.add_vertex(Vector3(sin(b), 0, -cos(b)) * reach + Vector3.UP * 1.2)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.vertex_color_use_as_albedo = true
	var made := MeshInstance3D.new()
	made.mesh = tool.commit()
	made.material_override = look
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return made


## The direction of a guard's light, as an angle from +x towards +z.
func _facing(guard: Dictionary, later := 0.0) -> float:
	var now: float = _course.clock + later
	var way: Vector3 = _walk.ahead(guard.along)
	var over: Vector3 = way.cross(Vector3.DOWN) * guard.side
	# Slowly over the walk, then round over the lawn in a hurry.
	var round := fposmod((now - guard.away) / absf(guard.every), 1.0)
	var glance: float = 1.0 - guard.watch
	var swept := SWEEP
	if round < glance:
		swept = lerpf(swept, TAU - swept, round / glance)
	else:
		swept = lerpf(-swept, swept, (round - glance) / guard.watch)
	var usual := atan2(over.z, over.x) + swept * signf(guard.every)
	# The clock can step back a little.
	var since: float = now - guard.bang
	if since > -0.5:
		since = maxf(since, 0.0)
	if since < 0.0 or since > STARE + BACK:
		return usual
	if since < SWING:
		return lerp_angle(guard.was, guard.to, smoothstep(0.0, SWING, since))
	return lerp_angle(guard.to, usual, smoothstep(STARE, STARE + BACK, since))


## Whether a guard is lying down, and so not looking at anything.
func _flat(guard: Dictionary, later := 0.0) -> bool:
	var since: float = _course.clock + later - guard.fell
	return since > -0.5 and since < DOWN


func _hear(at: Vector3, explosive: bool) -> void:
	if not explosive:
		return
	for i in _all.size():
		var guard := _all[i]
		var off: Vector3 = at - guard.foot
		if off.length() > HEARS:
			continue
		guard.was = _facing(guard)
		guard.to = atan2(off.z, off.x)
		guard.bang = _course.clock
		var busy := _caught.values().any(func(held: Dictionary) -> bool: return held.guard == i)
		if off.length() < FLAT and not busy and not _flat(guard):
			guard.fell = _course.clock
			_said += 1
			_course.announce(self, &"topple", [i, _said])


func topple(index: int, turn: int) -> void:
	_say(_all[index], FELL[turn % FELL.size()], DOWN)


func _say(guard: Dictionary, words: String, seconds: float) -> void:
	guard.words.text = words
	guard.words.visible = true
	guard.until = _course.clock + seconds


func _turn() -> void:
	var lamps := PackedVector4Array()
	var reach := PackedFloat32Array()
	var side := PackedFloat32Array()
	for guard in _all:
		var angle := _facing(guard)
		guard.beam.rotation.y = -angle - PI / 2.0
		# Over backwards like a plank, and up again the same way.
		var down: float = _course.clock - guard.fell
		var lean := smoothstep(0.0, 0.3, down) - smoothstep(DOWN - 0.6, DOWN, down) if down > -0.5 and down < DOWN else 0.0
		guard.turns.basis = (Basis(Vector3.UP, -angle - PI / 2.0) * Basis(Vector3.RIGHT, lean * PI * 0.47)).scaled(Vector3.ONE * SIZE)
		var out := _flat(guard)
		guard.beam.visible = not out
		guard.warm.visible = not out
		lamps.append(Vector4(guard.foot.x, guard.foot.y + HIGH, guard.foot.z, wrapf(angle, -PI, PI)))
		reach.append(0.0 if out else guard.reach)
		side.append(guard.side)
	while lamps.size() < 4:
		lamps.append(Vector4.ZERO)
		reach.append(0.0)
		side.append(0.0)
	var piece: Piece = _course.pieces.get("walk")
	if piece == null:
		return
	for part in piece.get_children():
		if part.get("paint") is ShaderMaterial:
			part.paint.set_shader_parameter("lamps", lamps)
			part.paint.set_shader_parameter("reach", reach)
			part.paint.set_shader_parameter("side", side)
			part.paint.set_shader_parameter("under", UNDER)
			part.paint.set_shader_parameter("wide", WIDE)
			part.paint.set_shader_parameter("shade", SHADE)
			_covers = part.covers


var _covers: Array = []


## Whether a guard's light is on that place. The shader in rampart_walk.gd draws the same.
func sees(guard: Dictionary, at: Vector3, later := 0.0) -> bool:
	if _flat(guard, later):
		return false
	if at.y > guard.foot.y + HIGH + 2.0 or at.y < guard.foot.y - 8.0:
		return false
	var off := Vector2(at.x - guard.foot.x, at.z - guard.foot.z)
	var far := off.length()
	if far > float(guard.reach) - 0.2 or absf(angle_difference(off.angle(), _facing(guard, later))) > WIDE - KIND:
		return false
	var way := off / maxf(far, 0.01)
	for cover: Vector3 in _covers:
		var to := Vector2(cover.x - guard.foot.x, cover.y - guard.foot.z)
		var along := to.dot(way)
		if along > 0.0 and along < far - 0.2 and far < along * SHADE and (to - way * along).length() < cover.z:
			return false
	return _walk.where(at).y * guard.side < UNDER


func _physics_process(_delta: float) -> void:
	_turn()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if _caught.has(ball) or ball.held or not ball.visible:
			continue
		for i in _all.size():
			if sees(_all[i], ball.global_position):
				_catch(ball, i)
				break
	for ball: Variant in _caught.keys():
		if not is_instance_valid(ball) or not ball.held or not ball.visible:
			_caught.erase(ball)
		else:
			_carry(ball, _caught[ball])


func _catch(ball: Ball, index: int) -> void:
	var guard := _all[index]
	ball.hold()
	var back := float(guard.back) + _course.dice.randf_range(-2.0, 2.0)
	_caught[ball] = {"guard": index, "since": _course.clock, "from": ball.global_position,
		"to": _walk.spot(back, _course.dice.randf_range(-2.6, 2.6), Ball.RADIUS + 0.05)}
	_said += 1
	_course.announce(self, &"halt", [index, _said])


func halt(index: int, turn: int) -> void:
	var guard := _all[index]
	_say(guard, LINES[turn % LINES.size()], 3.0)
	_course.whoosh.emit(guard.foot)


func _hand(guard: Dictionary) -> Vector3:
	return guard.foot + Vector3.UP * 2.5 + guard.turns.global_basis * Vector3(-0.9, 0, -0.9)


func _carry(ball: Ball, now: Dictionary) -> void:
	var guard := _all[now.guard]
	var gone: float = _course.clock - now.since
	var hand := _hand(guard)
	var at: Vector3 = now.from
	if gone > FETCH + PULL + LOOK + THROW:
		_caught.erase(ball)
		ball.place(now.to)
		return
	if gone > FETCH + PULL + LOOK:
		var part := (gone - FETCH - PULL - LOOK) / THROW
		at = hand.lerp(now.to, part) + Vector3.UP * LOB * 4.0 * part * (1.0 - part)
	elif gone > FETCH + PULL:
		at = hand
	elif gone > FETCH:
		at = (now.from as Vector3).lerp(hand, smoothstep(0.0, 1.0, (gone - FETCH) / PULL))
	ball.global_position = at


func _process(_delta: float) -> void:
	for guard in _all:
		guard.pole.visible = false
		guard.cup.visible = false
		if guard.words.visible and _course.clock > guard.until:
			guard.words.visible = false
	for ball: Variant in _caught:
		if not is_instance_valid(ball):
			continue
		var now: Dictionary = _caught[ball]
		var guard := _all[now.guard]
		var gone: float = _course.clock - now.since
		if gone > FETCH + PULL + LOOK:
			continue
		var hand := _hand(guard)
		var tip: Vector3 = hand.lerp(now.from, gone / FETCH) if gone < FETCH else ball.global_position
		var long := hand.distance_to(tip)
		if long < 0.3:
			tip = hand + Vector3.UP * 0.3
			long = 0.3
		guard.pole.visible = true
		guard.pole.look_at_from_position(hand, tip, Vector3.UP if absf((tip - hand).normalized().y) < 0.99 else Vector3.RIGHT)
		guard.pole.scale = Vector3(1, 1, long)
		guard.cup.visible = true
		guard.cup.global_position = tip + Vector3.DOWN * 0.1
