extends Node3D
## The chaplain and the congregation. Prisoners weren't allowed to speak to each other, and
## a ball that reaches one gets passed on down the rows in a hurry. The chaplain reads for
## `reads` seconds and then looks up for `looks`. While they look up, nothing flies past the
## pulpit: a ball in the air there comes straight back, with the hymn book. A warder paces
## up and down in front of the flag, along `beat`, [x from, x to, z], in `round` seconds.

const LINES := ["Pass it on.", "Not mine.", "Quick, take it.", "I never saw a thing.", "Shh.", "Is it raining golf?", "Amen."]
const CAUGHT := ["No ball games.", "I saw that.", "Silence.", "Who threw that?"]
const SKIN := [Color("e0b08c"), Color("c68d66"), Color("8d5a3b"), Color("eec3a2")]
const GREY := Color("4a4f57")

var _course: Course
var _room: GDScript
var _reads := 6.0
var _looks := 3.5
var _seats: Array[Dictionary] = []
var _met := {}
var _head: Node3D
var _arm: Node3D
var _swung := -9.0
var _speech: Label3D
var _warder: AnimatableBody3D
var _beat := [-6.5, 1.5, 1.2]
var _round := 9.0
var _spoken := -9.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_room = _course.gadget("chapel_room.gd")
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
	var blue := Build.material(Color("27324a"))
	Build.mesh(_warder, Build.cylinder_mesh(0.8, 3.6, 0.6), Vector3.UP * 1.9, blue)
	Build.mesh(_warder, Build.sphere_mesh(0.55), Vector3.UP * 4.2, Build.material(SKIN[0]))
	Build.mesh(_warder, Build.cylinder_mesh(0.62, 0.55, 0.66), Vector3.UP * 4.75, blue)
	Build.mesh(_warder, Build.box_mesh(Vector3(0.9, 0.1, 0.5)), Vector3(0, 4.52, -0.6), Build.material(Color("111114")))
	Build.mesh(_warder, Build.box_mesh(Vector3(0.7, 0.18, 0.2)), Vector3(0, 3.75, -0.5), Build.material(Color("4a3a28")))
	_walk()
	_speech = Build.label(self, Vector3.ZERO, "", 88)
	_speech.visible = false
	_speech.no_depth_test = true


func _prisoner(row: int, angle: float, some: RandomNumberGenerator) -> void:
	var out: float = _room.FIRST + row * _room.DEEP + 1.55
	var at: Vector3 = _room.place(out, angle, _room.height(out, angle))
	var body := Node3D.new()
	body.position = at
	body.rotation.y = angle
	add_child(body)
	Build.mesh(body, Build.cylinder_mesh(0.62, 2.0, 0.42), Vector3.UP * 0.95, Build.material(GREY))
	Build.mesh(body, Build.sphere_mesh(0.42), Vector3.UP * 2.35, Build.material(SKIN[some.randi() % SKIN.size()]))
	Build.mesh(body, Build.cylinder_mesh(0.44, 0.32, 0.4), Vector3.UP * 2.68, Build.material(GREY.darkened(0.3)))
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
	var black := Build.material(Color("17171b"))
	var white := Build.material(Color("ece9e0"))
	Build.mesh(stand, Build.cylinder_mesh(1.7, 4.2, 0.85), Vector3.UP * 2.1, black)
	Build.mesh(stand, Build.box_mesh(Vector3(0.5, 0.8, 0.1)), Vector3(0, 3.7, 0.95), white)
	_head = Node3D.new()
	_head.position.y = 4.3
	stand.add_child(_head)
	Build.mesh(_head, Build.sphere_mesh(0.75), Vector3.UP * 0.7, Build.material(SKIN[0]))
	Build.mesh(_head, Build.sphere_mesh(0.8), Vector3(0, 0.95, -0.2), white).scale = Vector3(1.0, 0.8, 0.95)
	Build.mesh(_head, Build.sphere_mesh(0.16), Vector3(0, 0.65, 0.78), Build.material(SKIN[1]))
	for side: float in [-1.0, 1.0]:
		Build.mesh(_head, Build.sphere_mesh(0.09), Vector3(side * 0.27, 0.82, 0.7), black)
		Build.mesh(_head, Build.box_mesh(Vector3(0.34, 0.09, 0.1)), Vector3(side * 0.27, 1.0, 0.72), white)
	_arm = Node3D.new()
	_arm.position = Vector3(1.0, 3.5, 0.2)
	stand.add_child(_arm)
	Build.mesh(_arm, Build.cylinder_mesh(0.34, 2.4, 0.26), Vector3.UP * 1.2, black)
	Build.mesh(_arm, Build.box_mesh(Vector3(2.0, 2.6, 0.5)), Vector3.UP * 3.4, Build.material(Color("7a2224")))
	Build.mesh(_arm, Build.box_mesh(Vector3(1.85, 2.45, 0.36)), Vector3(0.12, 3.4, 0), white)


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
		if watching() > 0.95 and at.y > 3.0 and Vector2(at.x, at.z).length() < 12.0 and going.z < -6.0:
			_met[ball] = _course.clock
			# Back up into the rows, a different one each time.
			var out: float = _room.FIRST + _room.DEEP * _course.dice.randf_range(1.2, 4.6)
			var angle: float = _course.dice.randf_range(0.2, 0.85) * (1.0 if _course.dice.randf() < 0.5 else -1.0)
			var to: Vector3 = _room.place(out, angle, _room.height(out, angle) + 1.0)
			var time := 1.7
			var way := (to - at) / time
			way.y = (to.y - at.y) / time + 6.0 * time
			ball.launch(global_basis * way)
			_course.announce(self, &"swat", [_course.dice.randi() % CAUGHT.size()])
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


func swat(line: int) -> void:
	_swung = _course.clock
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
	_arm.rotation = Vector3(lerpf(1.5, -0.1, up) + 1.4 * swing, 0, lerpf(0.5, -0.35, up))
	for seat in _seats:
		var part: float = clampf((_course.clock - seat.hit) / 0.6, 0.0, 1.0)
		var body: Node3D = seat.body
		body.position = seat.at + Vector3.UP * 0.7 * sin(part * PI)
		body.rotation.x = 0.25 * sin(part * PI)
