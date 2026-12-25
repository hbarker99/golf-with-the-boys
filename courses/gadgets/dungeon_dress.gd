extends Node3D
## Everything in the castle dungeon that is only to look at: torches, the light from the
## castle above, straw, chains, candles, and whatever lives in the pit. The one thing it
## does: now and then, that throws a lost ball back up (`mercy`, the chance).
##
## `torches` are [x, y, z, direction it sticks out], `candles` and `chains` are places.

var _course: Course
var _bones: RefCounted
var _flames: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _time := 0.0
var _mercy := 0.1
var _throw_to: Array = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	_mercy = piece.number("mercy", 0.1)
	_throw_to = piece.data.get("throw_to", [])
	for each: Array in piece.data.get("torches", []):
		_torch(Vector3(each[0], each[1], each[2]), Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(each[3])))
	for each: Array in piece.data.get("candles", []):
		_candles(Vector3(each[0], each[1], each[2]))
	for each: Array in piece.data.get("chains", []):
		_bones.chain(self, Vector3(each[0], each[1], each[2]), Vector3(each[3], each[4], each[5]), float(each[6]), 0.2)
	if piece.data.has("light"):
		_light_from_above(Piece.to_vector(piece.data.light, Vector3.ZERO), piece.number("light_height", 12.0))
	if piece.data.has("prisoner"):
		_prisoner(Piece.to_vector(piece.data.prisoner, Vector3.ZERO))
	if piece.data.has("pit"):
		_monster(Piece.to_vector(piece.data.pit, Vector3.ZERO))


func _process(delta: float) -> void:
	_time += delta
	for i in _flames.size():
		_flames[i].scale.y = 1.0 + 0.28 * sin(floor(_time * 10.0) * 2.1 + i * 1.3)
	for i in _arms.size():
		_arms[i].rotation.y = 0.5 * sin(_time * 0.6 + i * 1.7)
		_arms[i].position.y = 0.8 * sin(_time * 0.8 + i * 2.3)


func _physics_process(_delta: float) -> void:
	# The eyes follow the nearest ball.
	if _eyes.is_empty():
		return
	var best: Node3D = null
	for ball: Node3D in get_tree().get_nodes_in_group("balls"):
		if ball.visible and (best == null or ball.global_position.distance_to(_eyes[0].global_position) < best.global_position.distance_to(_eyes[0].global_position)):
			best = ball
	if best == null:
		return
	for eye in _eyes:
		var way := (best.global_position - eye.global_position).normalized()
		if absf(way.y) < 0.99:
			eye.global_basis = eye.global_basis.slerp(Basis.looking_at(way, Vector3.UP), 0.05).orthonormalized()


func _lamp(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.1
	add_child(lamp)


func _torch(at: Vector3, out: Vector3) -> void:
	var tip := at + out * 0.75 + Vector3.UP * 1.1
	_bones.rod(self, at, tip, 0.13, _bones.WOOD, "wood")
	var flame: Node3D = _bones.mesh(self, Build.cylinder_mesh(0.42, 1.6, 0.02), Transform3D(Basis(), tip + Vector3.UP * 0.6), _bones.FIRE, "glow")
	_flames.append(flame)
	_lamp(tip + out * 0.9 + Vector3.UP * 0.4, Color("ff8a30"), 7.0, 19.0)


func _candles(at: Vector3) -> void:
	for i in 5:
		var foot := at + Vector3(sin(i * 2.2), 0, cos(i * 2.2)) * 0.75
		var tall := 0.5 + 0.35 * (i % 3)
		_bones.rod(self, foot, foot + Vector3.UP * tall, 0.17, Color("efe6d0"), "plain")
		_flames.append(_bones.mesh(self, Build.cylinder_mesh(0.12, 0.42, 0.01), Transform3D(Basis(), foot + Vector3.UP * (tall + 0.24)), _bones.FIRE, "glow"))
	_lamp(at + Vector3.UP * 2.6, Color("ffa050"), 3.0, 14.0)


## What comes down through the hole in the castle, and the straw you land on.
func _light_from_above(at: Vector3, tall: float) -> void:
	for beam: Array in [[2.8, 1.7, 0.06], [1.7, 1.1, 0.07]]:
		var shine := MeshInstance3D.new()
		shine.mesh = Build.cylinder_mesh(beam[0], tall, beam[1])
		shine.position = at + Vector3.UP * tall / 2.0
		var look := StandardMaterial3D.new()
		look.albedo_color = Color(1.0, 0.55, 0.8, beam[2])
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		look.cull_mode = BaseMaterial3D.CULL_DISABLED
		shine.material_override = look
		shine.set_meta("ps1", "keep")
		add_child(shine)
	_lamp(at + Vector3.UP * 7.0, Color("ff86c4"), 5.0, 17.0)
	_straw(at)


## Trodden flat where the ball starts and on the way out, and heaped up round the sides
## and the back. The balls go straight through it.
func _straw(at: Vector3) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var heaps := []
	for heap: Array in [[-2.5, 0.2, 1.0, 0.42], [-2.0, 1.9, 1.15, 0.55], [-0.3, 2.9, 1.2, 0.4], [1.7, 2.2, 1.1, 0.5], [2.6, 0.5, 0.95, 0.36]]:
		heaps.append(heap)
		_bones.ball(self, at + Vector3(heap[0], 0, heap[1]), heap[2], Color("a87c30"), "plain", Vector3(1, heap[3] / heap[2], 1))
	var colors: Array[Color] = [Color("f0d070"), Color("d8ac48"), Color("b88a34")]
	var straws := [[], [], []]
	for i in 900:
		var spot := Vector3.ZERO
		if i % 3 == 0:
			spot = Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * 3.4 * sqrt(dice.randf())
		else:
			var heap: Array = heaps[i % 5]
			var turn := dice.randf_range(0, TAU)
			spot = Vector3(heap[0], 0, heap[1]) + Vector3(sin(turn), 0, cos(turn)) * heap[2] * 1.15 * sqrt(dice.randf())
		var high := 0.02
		for heap: Array in heaps:
			var far := Vector2(spot.x - heap[0], spot.z - heap[1]).length() / float(heap[2])
			high = maxf(high, heap[3] * sqrt(maxf(0.0, 1.0 - far * far)))
		var lean := dice.randf_range(-0.35, 0.35) if high > 0.1 else dice.randf_range(-0.04, 0.04)
		var way := Basis(Vector3.UP, dice.randf_range(0, TAU)) * Basis(Vector3.RIGHT, lean)
		straws[i % 3].append(Transform3D(way.scaled_local(Vector3(1, 1, dice.randf_range(0.6, 1.3))), at + spot + Vector3.UP * (high + dice.randf_range(0.0, 0.03))))
	var stalk := Build.box_mesh(Vector3(0.05, 0.035, 0.8))
	for i in 3:
		_bones.many(self, stalk, straws[i], colors[i], "plain")


func _prisoner(at: Vector3) -> void:
	var him := Node3D.new()
	him.position = at
	him.rotation_degrees.y = -70.0
	add_child(him)
	_bones.torso(him, Vector3(0, 0.35, 0), Vector3(0, 2.0, 0.35), Vector3.RIGHT)
	_bones.skull(him, Vector3(0.1, 2.55, 0.1), Vector3(0.4, -0.35, -1))
	for side: float in [-1.0, 1.0]:
		_bones.limb(him, Vector3(0.35 * side, 0.35, 0), Vector3(0.5 * side, 1.1, -1.0))
		_bones.limb(him, Vector3(0.5 * side, 1.1, -1.0), Vector3(0.6 * side, 0.12, -1.5))
		_bones.limb(him, Vector3(0.75 * side, 1.95, 0.3), Vector3(1.0 * side, 0.9, 0))
		_bones.limb(him, Vector3(1.0 * side, 0.9, 0), Vector3(0.7 * side, 0.2, -0.8))


func _monster(at: Vector3) -> void:
	var skin := Color("4aa878")
	_bones.ball(self, at + Vector3.DOWN * 2.4, 5.0, skin, "scales", Vector3(1.3, 0.62, 1.3))
	for side: float in [-1.0, 1.0]:
		var eye := Node3D.new()
		eye.position = at + Vector3(2.6 * side, 0, 2.4 * side)
		add_child(eye)
		_bones.ball(eye, Vector3.ZERO, 2.1, Color("ffe860"), "glow")
		_bones.ball(eye, Vector3(0, 0, -1.5), 0.85, _bones.BLACK, "plain")
		_eyes.append(eye)
	for k in 6:
		var arm := Node3D.new()
		arm.position = Vector3.ZERO
		add_child(arm)
		var holder := Node3D.new()
		arm.add_child(holder)
		arm.position = Vector3(at.x, 0, at.z)
		var turn := TAU * k / 6.0 + 0.5
		var root := Vector3(cos(turn) * 9.0, at.y - 3.0, sin(turn) * 9.0)
		var tall := 6.0 + 1.5 * (k % 3)
		var before := root
		for i in 9:
			var t := (i + 1) / 9.0
			var next := root + Vector3(cos(turn + t * 2.4) * 3.4 * t, tall * t, sin(turn + t * 2.4) * 3.4 * t)
			_bones.rod(holder, before, next, 1.05 * (1.08 - t), skin, "scales", 1.05 * (1.0 - t))
			before = next
		_arms.append(arm)
	_lamp(at + Vector3.UP * 3.0, Color("3affa0"), 6.0, 24.0)
	if _throw_to.is_empty():
		return
	var mouth := Build.area(self, at + Vector3.UP * 1.0, Build.box_shape(Vector3(48, 2.0, 48)))
	mouth.body_entered.connect(_on_fallen_in)


## Usually it keeps them.
func _on_fallen_in(body: Node3D) -> void:
	if not Hazards.is_ball(body) or _course.calm or _course.dice.randf() > _mercy:
		return
	var ball: Ball = body
	var aim: Array = _throw_to[_course.dice.randi_range(0, _throw_to.size() - 1)]
	var there := Vector3(aim[0], aim[1], aim[2]) - ball.global_position
	var pull := Tuning.value("gravity")
	var lob := sqrt(2.0 * pull * (maxf(0.0, there.y) + 5.0))
	var seconds := (lob + sqrt(maxf(0.0, lob * lob - 2.0 * pull * there.y))) / pull
	ball.launch.call_deferred(Vector3(there.x, 0, there.z) / seconds + Vector3.UP * lob)
	_course.whoosh.emit(ball.global_position)
