extends Node3D
## The chaplain and the congregation. Prisoners weren't allowed to speak to each other, and
## a ball that reaches one gets passed on down the rows in a hurry. The chaplain reads for
## `reads` seconds and then looks up for `looks`. While they look up, a ball that flies within
## reach of the hymn book gets hit straight back with it, even if that takes a lunge over the edge of the pulpit.
## Anything further off flies on. A warder paces
## up and down in front of the flag, along `beat`, [x from, x to, z], in `round` seconds.
## The figures are in models/lincoln-chapel.glb, in life-size metres. If the `guests` piece
## lends an "officer", he does the warder's job instead.

const LINES := ["Pass it on.", "Not mine.", "Quick, take it.", "I never saw a thing.", "Shh.", "Is it raining golf?", "Amen."]
const CAUGHT := ["No ball games.", "I saw that.", "Silence.", "Who threw that?"]
const KINDS := 6
## How much bigger than life they are. The room itself is about 3.2 times.
const PRISONER := 1.68
const CHAPLAIN := 3.2
const WARDER := 2.7
## Where the chaplain's head and right arm turn, in life-size metres.
const NECK := Vector3(0, 1.557, 0)
const SHOULDER := Vector3(0.19, 1.454, 0)
## How far from the shoulder the hymn book gets, in the game's metres, and how far over the
## edge the chaplain leans for it.
const REACH := 5.2
const LUNGE := 0.95

var _course: Course
var _room: GDScript
var _models: GDScript
var _parts := {}
var _reads := 6.0
var _looks := 3.5
var _seats: Array[Dictionary] = []
var _met := {}
var _head: Node3D
var _arm: Node3D
var _swung := -9.0
## How the chaplain leans to hit something, and which way the book goes.
var _stand: Node3D
var _lean := Quaternion.IDENTITY
var _aim := Vector3.UP
var _speech: Label3D
var _warder: AnimatableBody3D
var _beat := [-6.5, 1.5, 1.2]
var _round := 9.0
var _spoken := -9.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_room = _course.gadget("chapel_room.gd")
	_models = _course.gadget("yard_models.gd")
	_parts = _models.meshes(_course, "lincoln-chapel.glb")
	_reads = piece.number("reads", 6.0)
	_looks = piece.number("looks", 3.5)
	var some := RandomNumberGenerator.new()
	some.seed = 8
	for row in _room.ROWS:
		var lines: Array[float] = _room.partitions(row)
		for side: float in [-1.0, 1.0]:
			for i in lines.size() - 1:
				if some.randf() < piece.number("full", 0.36):
					_prisoner(row, side * (lines[i] + lines[i + 1]) / 2.0, some)
	_chaplain()
	_beat = piece.data.get("beat", _beat)
	_round = piece.number("round", 9.0)
	_warder = AnimatableBody3D.new()
	_warder.sync_to_physics = false
	add_child(_warder)
	Build.collision(_warder, Build.cone_shape(0.85, 4.0, 0.7), Vector3.UP * 2.0)
	_figure(_warder, "warder", WARDER).rotation.y = PI
	_walk()
	# The guests may be put up after this piece.
	_relieve.call_deferred()
	_speech = Build.label(self, Vector3.ZERO, "", 88)
	_speech.visible = false
	_speech.no_depth_test = true


## The officer takes over from the warder, if there is one.
func _relieve() -> void:
	var guests := _course.pieces.get("guests") as Piece
	if guests == null or guests.get_child_count() == 0:
		return
	var lent: Variant = guests.get_child(0).get("lent")
	if not lent is Dictionary or not lent.has("officer"):
		return
	var shown := _warder.get_child(_warder.get_child_count() - 1) as MeshInstance3D
	shown.mesh = lent.officer
	shown.material_override = _course.gadget("lincoln_guests.gd")._cloth()


func _prisoner(row: int, angle: float, some: RandomNumberGenerator) -> void:
	var out: float = _room.FIRST + row * _room.DEEP + 1.55
	var at: Vector3 = _room.place(out, angle, _room.height(out, angle))
	var body := Node3D.new()
	body.position = at
	body.rotation.y = angle
	add_child(body)
	_figure(body, "prisoner_%d" % (some.randi() % KINDS), PRISONER).rotation.y = PI + some.randf_range(-0.2, 0.2)
	var solid := AnimatableBody3D.new()
	solid.sync_to_physics = false
	solid.position = at
	add_child(solid)
	Build.collision(solid, Build.cone_shape(0.6, 2.9, 0.42), Vector3.UP * 1.4)
	_seats.append({"body": body, "at": at, "angle": angle, "row": row, "hit": -9.0})


func _chaplain() -> void:
	var stand := Node3D.new()
	stand.position = Vector3(0, 13.2, _room.BACK - 1.4)
	add_child(stand)
	_stand = stand
	_figure(stand, "chaplain", CHAPLAIN)
	_head = Node3D.new()
	_head.position = NECK * CHAPLAIN
	stand.add_child(_head)
	_figure(_head, "chaplain_head", CHAPLAIN)
	_arm = Node3D.new()
	_arm.position = SHOULDER * CHAPLAIN
	stand.add_child(_arm)
	_figure(_arm, "chaplain_arm", CHAPLAIN)


func _figure(on: Node3D, part: String, size: float) -> Node3D:
	var shown: Node3D = _models.add(on, _parts, part)
	shown.scale = Vector3.ONE * size
	return shown


## 0 while the chaplain reads, 1 while they look up, and in between as the head comes up.
func watching() -> float:
	var t := fposmod(_course.clock, _reads + _looks)
	return smoothstep(_reads - 0.7, _reads, t) * (1.0 - smoothstep(_reads + _looks - 0.4, _reads + _looks, t))


func _walk() -> void:
	var t := fposmod(_course.clock / _round, 1.0)
	var part := smoothstep(0.04, 0.46, t) - smoothstep(0.54, 0.96, t)
	_warder.position = Vector3(lerpf(_beat[0], _beat[1], part), 0.08 * absf(sin(_course.clock * 5.0)), _beat[2])
	# About turn at each end.
	_warder.rotation.y = -PI / 2.0 + PI * (smoothstep(0.46, 0.54, t) + smoothstep(0.96, 1.0, t))


func _physics_process(_delta: float) -> void:
	_walk()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or _course.clock - float(_met.get(ball, -9.0)) < 0.5:
			continue
		var at := to_local(ball.global_position)
		var going := global_basis.inverse() * ball.linear_velocity
		if watching() > 0.95 and going.z < -6.0 and at.y > 7.0 and _within_reach(at, LUNGE):
			_met[ball] = _course.clock
			# Back up into the rows, a different one each time.
			var out: float = _room.FIRST + _room.DEEP * _course.dice.randf_range(1.2, 4.6)
			var angle: float = _course.dice.randf_range(0.2, 0.85) * (1.0 if _course.dice.randf() < 0.5 else -1.0)
			var to: Vector3 = _room.place(out, angle, _room.height(out, angle) + 1.0)
			var time := 1.7
			var way := (to - at) / time
			way.y = (to.y - at.y) / time + 6.0 * time
			ball.launch(global_basis * way)
			_course.announce(self, &"swat", [_course.dice.randi() % CAUGHT.size(), at])
			continue
		for i in _seats.size():
			var seat := _seats[i]
			var by: Vector3 = at - seat.at
			if by.y < 3.2 and by.y > -0.4 and Vector2(by.x, by.z).length() < 0.95:
				_met[ball] = _course.clock
				var angle: float = seat.angle + _course.dice.randf_range(-0.55, 0.55)
				var pace: float = _course.dice.randf_range(6.0, 11.0)
				# Over the rail in front, or it only comes back.
				ball.global_position = to_global(seat.at + Vector3.UP * 3.3)
				ball.launch(global_basis * Vector3(-sin(angle) * pace, 4.0, -cos(angle) * pace))
				_course.announce(self, &"pass_on", [i, _course.dice.randi() % LINES.size()])
				break


func pass_on(which: int, line: int) -> void:
	_seats[which].hit = _course.clock
	_course.whoosh.emit(to_global(_seats[which].at))
	if _course.clock - _spoken > 2.5:
		_say(_seats[which].at + Vector3.UP * 4.6, LINES[line])


## Whether the book gets to a place when the chaplain leans that far towards it.
func _within_reach(at: Vector3, lean: float) -> bool:
	return at.distance_to(_stand.position + _leaning(at, lean) * _arm.position) < REACH


func _leaning(at: Vector3, lean: float) -> Quaternion:
	var way := (at - _stand.position) * Vector3(1, 0, 1)
	return Quaternion(Vector3.UP.cross(way).normalized(), lean) if way.length() > 0.1 else Quaternion.IDENTITY


func swat(line: int, at: Vector3) -> void:
	# The book is nearly there when it hits.
	_swung = _course.clock - 0.2
	var lean := 0.0
	while lean < LUNGE and not _within_reach(at, lean):
		lean += 0.05
	_lean = _leaning(at, lean)
	_aim = (_lean.inverse() * (at - _stand.position) - _arm.position).normalized()
	_say(Vector3(0, 21.0, _room.BACK), CAUGHT[line])
	_course.whoosh.emit(to_global(Vector3(0, 15.0, _room.BACK)))


func _say(at: Vector3, text: String) -> void:
	_spoken = _course.clock
	_speech.position = at
	_speech.text = text


func _process(_delta: float) -> void:
	_speech.visible = _course.clock - _spoken < 2.2
	var up := watching()
	_head.rotation = Vector3(lerpf(0.55, 0.12, up), up * 0.6 * sin(_course.clock * 1.6), 0)
	var since: float = _course.clock - _swung
	var swing := sin(clampf(since / 0.5, 0.0, 1.0) * PI) if since < 0.5 else 0.0
	var rest := Quaternion.from_euler(Vector3(lerpf(1.5, -0.1, up), 0, lerpf(0.5, -0.35, up)))
	_arm.quaternion = rest.slerp(Quaternion(Vector3.UP, _aim), swing)
	_stand.quaternion = Quaternion.IDENTITY.slerp(_lean, swing)
	for seat in _seats:
		var part: float = clampf((_course.clock - seat.hit) / 0.6, 0.0, 1.0)
		var body: Node3D = seat.body
		body.position = seat.at + Vector3.UP * 0.7 * sin(part * PI)
		body.rotation.x = 0.25 * sin(part * PI)
