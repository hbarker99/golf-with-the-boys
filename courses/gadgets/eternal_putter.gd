extends Node3D
## A skeleton who has been trying to hole the same putt for 300 years. He lines it up,
## putts, just misses, walks round to his ball and tries again, for ever.
##
## `at` is the green at the cup. He stays within `room` metres of it, [x, z] either way.
## His feet, his putter and his ball are all solid, and they push other balls about. His
## ball can be knocked away, and he will trudge after it. If it ever goes in, because
## somebody knocked it in or by a miracle (`miracle` is the chance for each putt), he is
## free at last, and falls to bits.

enum Doing { WALKING, READY, BACK, THROUGH, WATCHING, SULKING, FREE, GONE }

const TALL := 1.25
const PACE := 2.3
const BALL_SIZE := 0.2
const CUP := 0.7
## How far from him his ball lies when he putts.
const REACH := 1.9
const SLOWING := 1.9
const COLOR := Color("d6cf9a")
const STEP := 0.75

var _course: Course
var _bones: RefCounted
var _room := Vector2(5.5, 5.0)
var _miracle := 0.003

var _doing := Doing.WATCHING
var _for := 0.0
var _where := Vector3(0, 0, 3)
var _facing := Vector3.FORWARD
var _line := Vector3.RIGHT
var _speed := 3.0
## His own putts can't go in, however close they get. Anyone else's hit on his ball can.
var _cursed := false
var _lucky := false
var _path: Array[Vector3] = []
var _walked := 0.0
var _heading := Vector3.FORWARD
## How far he still has to turn, in radians, to be side on to the putt.
var _turned := 0.0
var _posed := false

var _ball: RigidBody3D
var _feet: Array[AnimatableBody3D] = []
var _club: AnimatableBody3D
var _body: Node3D
var _head: Node3D
var _skull: Node3D
var _rods: Array[MeshInstance3D] = []
var _swing := 0.0
var _slump := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	var room: Array = piece.data.get("room", [5.5, 5.0])
	_room = Vector2(room[0], room[1])
	_miracle = piece.number("miracle", 0.003)
	for i in 2:
		var foot := AnimatableBody3D.new()
		add_child(foot)
		var shin := CapsuleShape3D.new()
		shin.radius = 0.32
		shin.height = 2.4
		Build.collision(foot, shin, Vector3.UP * 1.2)
		_bones.box(foot, Vector3(0, 0.1, -0.22), Vector3(0.38, 0.2, 0.95), _bones.BONE, "bone")
		_feet.append(foot)
	_club = AnimatableBody3D.new()
	add_child(_club)
	Build.collision(_club, Build.box_shape(Vector3(0.3, 0.5, 1.0)), Vector3.UP * 0.28)
	_bones.box(_club, Vector3.UP * 0.22, Vector3(0.26, 0.34, 0.95), Color("c9d0de"), "metal")
	_body = Node3D.new()
	_body.scale = Vector3.ONE * TALL
	add_child(_body)
	_bones.torso(_body, Vector3.ZERO, Vector3(0, 1.3, -0.9), Vector3.RIGHT)
	_head = Node3D.new()
	add_child(_head)
	_skull = _bones.skull(_head, Vector3.ZERO, Vector3.FORWARD, 0.62 * TALL)
	# His lucky cap.
	_bones.mesh(_skull, Build.cylinder_mesh(0.72, 0.34, 0.5), Transform3D(Basis(), Vector3(0, 0.68, 0.1)), Color("b03a4a"), "cloth")
	_bones.box(_skull, Vector3(0, 0.56, -0.75), Vector3(0.8, 0.08, 0.6), Color("b03a4a"), "cloth")
	# Thighs, shins, upper arms, forearms and the shaft of the putter.
	for i in 9:
		_rods.append(_bones.mesh(self, _stick(), Transform3D(), Color("c9d0de") if i == 8 else _bones.BONE, "metal" if i == 8 else "bone"))
	_new_ball(Vector3(1.6, 0, 2.4))
	_pose()


func _stick() -> CylinderMesh:
	var made := Build.cylinder_mesh(1.0, 1.0)
	made.radial_segments = 7
	return made


func _new_ball(at: Vector3) -> void:
	if is_instance_valid(_ball):
		_ball.queue_free()
	_ball = RigidBody3D.new()
	_ball.add_to_group("loose")
	_ball.mass = 1.2
	_ball.collision_layer = Build.LOOSE
	_ball.collision_mask = Build.SOLID | Build.LOOSE
	_ball.can_sleep = false
	_ball.continuous_cd = true
	_ball.position = at + Vector3.UP * (BALL_SIZE + 0.02)
	_ball.contact_monitor = true
	_ball.max_contacts_reported = 4
	_ball.body_entered.connect(_on_touched)
	_cursed = true
	var shape := SphereShape3D.new()
	shape.radius = BALL_SIZE
	Build.collision(_ball, shape)
	_bones.ball(_ball, Vector3.ZERO, BALL_SIZE, COLOR, "plain")
	var skin := PhysicsMaterial.new()
	skin.bounce = 0.35
	skin.friction = 0.4
	_ball.physics_material_override = skin
	add_child(_ball)
	for part: PhysicsBody3D in [_feet[0], _feet[1], _club]:
		_ball.add_collision_exception_with(part)


func _on_touched(body: Node) -> void:
	if body is RigidBody3D:
		_cursed = false


func _flat(at: Vector3) -> Vector3:
	return Vector3(at.x, 0, at.z)


func _rolling() -> bool:
	return _ball.linear_velocity.length() > 0.3


func _go(what: Doing) -> void:
	_doing = what
	_for = 0.0


func _physics_process(delta: float) -> void:
	if _doing == Doing.GONE:
		return
	_for += delta
	if _doing != Doing.FREE:
		_roll(delta)
	match _doing:
		Doing.WALKING:
			_walk(delta)
		Doing.READY:
			# A couple of waggles first. There is no rush.
			_swing = 0.12 * sin(_for * 7.0) * smoothstep(0.0, 0.4, _for)
			if _rolling():
				_go(Doing.WATCHING)
			elif _for > 1.7:
				_go(Doing.BACK)
		Doing.BACK:
			_swing = lerpf(0.0, -0.85, smoothstep(0.0, 0.7, _for))
			if _rolling():
				_go(Doing.WATCHING)
			elif _for > 0.8:
				_go(Doing.THROUGH)
		Doing.THROUGH:
			var before := _swing
			_swing = lerpf(-0.85, 0.7, smoothstep(0.0, 0.3, _for))
			if before < 0.0 and _swing >= 0.0:
				_putt()
			if _for > 0.35:
				_go(Doing.WATCHING)
		Doing.WATCHING:
			_swing = move_toward(_swing, 0.35 if _for < 2.0 else 0.0, delta)
			if _for > 0.6 and (not _rolling() or _for > 9.0):
				_go(Doing.SULKING)
		Doing.SULKING:
			_slump = smoothstep(0.0, 0.5, _for)
			if _for > 1.3:
				_plan()
				_go(Doing.WALKING)
		Doing.FREE:
			_slump = 0.0
			if _for > 2.6:
				_collapse()
				return
	if _doing != Doing.SULKING:
		_slump = move_toward(_slump, 0.0, delta * 1.5)
	_pose()


func _roll(delta: float) -> void:
	var at := _ball.position
	if _flat(at).length() < CUP and at.y < -0.35:
		_ball.queue_free()
		_free()
		return
	var out := _flat(at)
	if _cursed and out.length() < CUP + 0.12 and out.length() > 0.05:
		# Round the lip and away.
		out = out.normalized()
		var inwards := _ball.linear_velocity.dot(out)
		if inwards < 0.0:
			_ball.linear_velocity -= out * inwards
		_ball.position += out * minf(0.02, CUP + 0.12 - _flat(at).length())
	if absf(at.x) > _room.x + 1.5 or absf(at.z) > _room.y + 1.5 or at.y < -0.5 or at.y > 12.0:
		# Lost it. He has plenty more.
		_new_ball(Vector3(randf_range(-0.6, 0.6) * _room.x, 0, signf(randf() - 0.5) * 0.7 * _room.y))
		return
	if at.y < BALL_SIZE + 0.1:
		var speed := _ball.linear_velocity.length()
		if speed > 0.01:
			_ball.linear_velocity *= maxf(0.0, speed - SLOWING * delta) / speed
			if speed < 0.15:
				_ball.linear_velocity = Vector3.ZERO
				_ball.angular_velocity = Vector3.ZERO


## Works out the next putt from where his ball lies, and how to get round to it.
func _plan() -> void:
	var from := _flat(_ball.position)
	var to_cup := -from
	if to_cup.length() < 0.3:
		to_cup = Vector3.RIGHT
	var far := to_cup.length()
	_lucky = randf() < _miracle
	if _lucky:
		_line = to_cup.normalized()
		_speed = sqrt(2.0 * SLOWING * (far + 0.3))
	else:
		# Past the edge of the cup by a whisker, on one side or the other.
		var miss := randf_range(CUP + 0.1, CUP + 0.28) * (1.0 if randf() < 0.5 else -1.0)
		# From right beside the hole, the only way to miss is to putt away from it. So he does.
		var off := asin(miss / far) if far > absf(miss) + 0.05 else signf(miss) * PI * 0.6
		_line = to_cup.normalized().rotated(Vector3.UP, off)
		var past := randf_range(1.6, 3.6)
		if far > 2.0 and randf() < 0.2:
			# Or an inch short.
			past = -CUP - 0.15
			_line = to_cup.normalized()
		var roll := maxf(0.8, far + past)
		# Never so hard that it leaves the green.
		while roll > 1.0 and not _inside(from + _line * roll):
			roll -= 0.25
		_speed = sqrt(2.0 * SLOWING * roll)
	# He stands side on, on whichever side has room for him.
	_facing = _line.rotated(Vector3.UP, PI / 2.0)
	var stand := from - _facing * REACH
	_path = _round_the_cup(_where, stand)


func _inside(at: Vector3) -> bool:
	return absf(at.x) < _room.x and absf(at.z) < _room.y


## He never treads on the hole. That would be rude.
func _round_the_cup(from: Vector3, to: Vector3) -> Array[Vector3]:
	var way: Array[Vector3] = []
	var near := Geometry3D.get_closest_point_to_segment(Vector3.ZERO, from, to)
	if near.length() < 1.5 and from.distance_to(to) > 0.5:
		var out := near.normalized() if near.length() > 0.05 else (to - from).normalized().rotated(Vector3.UP, PI / 2.0)
		way.append(out * 2.3)
	way.append(to)
	return way


func _walk(delta: float) -> void:
	_swing = move_toward(_swing, 0.0, delta)
	if _path.is_empty():
		_turned = move_toward(_turned, 0.0, delta * 4.0)
		if _turned == 0.0:
			_go(Doing.READY)
		return
	var gap := _path[0] - _where
	var stride := PACE * delta
	if gap.length() <= stride:
		_where = _path.pop_front()
		if _path.is_empty():
			_turned = _heading.signed_angle_to(_facing, Vector3.UP)
		return
	_where += gap.normalized() * stride
	_walked += stride
	_heading = _heading.slerp(gap.normalized(), 1.0 - exp(-7.0 * delta)).normalized() if _heading.dot(gap.normalized()) > -0.98 else gap.normalized()


## Which way he is facing right now.
func _look_way() -> Vector3:
	if _doing == Doing.WALKING:
		return _heading if not _path.is_empty() else _facing.rotated(Vector3.UP, -_turned)
	return _facing


func _putt() -> void:
	# Somebody may have nudged it since he lined it up.
	if _flat(_ball.position).distance_to(_where + _facing * REACH) > 0.8:
		return
	_cursed = not _lucky
	_ball.linear_velocity = _line * _speed
	_ball.angular_velocity = Vector3.UP.cross(_line) * _speed / BALL_SIZE


func _free() -> void:
	_go(Doing.FREE)
	_swing = 0.0
	_course.whoosh.emit(global_position)


## Three hundred years, and it is over. Whatever he was holding himself up with goes.
func _collapse() -> void:
	_go(Doing.GONE)
	var middle := _body.global_position
	for part: Node3D in [_feet[0], _feet[1], _club, _body, _head] + _rods:
		part.queue_free()
	for i in 13:
		var bone := RigidBody3D.new()
		bone.mass = 0.25
		bone.add_to_group("loose")
		bone.collision_layer = Build.LOOSE
		bone.collision_mask = Build.SOLID | Build.LOOSE
		add_child(bone)
		bone.global_position = middle + Vector3(randf_range(-0.6, 0.6), randf_range(-1.6, 1.4), randf_range(-0.6, 0.6))
		bone.rotation = Vector3(randf(), randf(), randf()) * TAU
		bone.linear_velocity = Vector3(randf_range(-2, 2), randf_range(0, 3), randf_range(-2, 2))
		if i == 0:
			var round := SphereShape3D.new()
			round.radius = 0.7
			Build.collision(bone, round)
			_bones.skull(bone, Vector3.ZERO, Vector3.FORWARD, 0.62 * TALL)
		else:
			Build.collision(bone, Build.box_shape(Vector3(0.3, 1.1, 0.3)))
			_bones.limb(bone, Vector3.DOWN * 0.5, Vector3.UP * 0.5, 0.13)
	_course.boom.emit(middle, false)


## Puts every bone where it should be, working up from his feet.
func _pose() -> void:
	var facing := _look_way()
	var right := facing.cross(Vector3.UP).normalized()
	var turn := Basis.looking_at(facing, Vector3.UP)
	var walking := _doing == Doing.WALKING and not _path.is_empty()
	var joy := _doing == Doing.FREE
	var hop := absf(sin(_for * 7.0)) * 0.7 if joy else 0.0
	var ankles: Array[Vector3] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var at := _where + right * side * 0.52 + Vector3.UP * hop
		if walking:
			var phase := _walked / STEP * PI / 2.0 + i * PI
			at += facing * sin(phase) * STEP * 0.8 + Vector3.UP * maxf(0.0, cos(phase)) * 0.35
		_feet[i].transform = Transform3D(turn, at)
		ankles.append(at + Vector3.UP * 0.2)
	var bob := absf(sin(_walked / STEP * PI / 2.0)) * 0.12 if walking else 0.0
	var hip := _where - facing * 0.35 + Vector3.UP * (2.45 - 0.25 * _slump + bob + hop)
	# Bent over his putt, upright to walk, and very upright when it finally drops.
	var lean := 0.0 if _doing in [Doing.READY, Doing.BACK, Doing.THROUGH, Doing.WATCHING] else (0.62 if joy else 0.42)
	_body.transform = Transform3D(turn * Basis(Vector3.RIGHT, lean - 0.35 * _slump).scaled(Vector3.ONE * TALL), hip)
	var neck := _body.transform * Vector3(0, 1.3, -0.9)
	var skull_at := neck + Vector3.UP * (0.62 - 0.3 * _slump) + facing * 0.3
	var gaze := (_ball.position if is_instance_valid(_ball) and not joy else skull_at + facing * 3.0 + Vector3.UP) - skull_at
	if _doing == Doing.SULKING:
		# Shakes his head at it.
		gaze = (facing + Vector3.DOWN * 0.9).rotated(Vector3.UP, sin(_for * 9.0) * 0.45)
	if absf(gaze.normalized().y) > 0.97:
		gaze += facing
	_head.transform = Transform3D(Basis.looking_at(gaze.normalized(), Vector3.UP), skull_at)

	# The putter hangs from his hands and swings along the line of the putt.
	var grip := _where + facing * 1.25 + Vector3.UP * (2.35 + hop)
	var head_at := _where + facing * REACH + right * sin(_swing) * 2.1 + Vector3.UP * (1.0 - cos(_swing)) * 2.1
	if walking or _doing == Doing.SULKING or (_doing == Doing.WALKING and _path.is_empty()):
		# Dragged along beside him.
		grip = _where + right * 0.95 + facing * 0.35 + Vector3.UP * 2.2
		head_at = _where + right * 1.15 + facing * 0.9 + Vector3.UP * 0.12
	elif joy:
		grip = neck + right * 0.8 + Vector3.UP * 1.3
		head_at = grip + Vector3.UP * 2.0 + right * 0.6
	else:
		# Just behind the ball, not on top of it.
		head_at -= right * (BALL_SIZE + 0.2)
	_club.transform = Transform3D(turn, _club.position.lerp(head_at, 0.35 if _doing in [Doing.WALKING, Doing.SULKING] else 1.0) if _posed else head_at)
	_posed = true
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var top := hip + right * side * 0.45
		_bend(_rods[i], _rods[i + 2], top, ankles[i], facing, 1.28, 0.15)
		var shoulder := neck + right * side * 0.85
		var hand := grip + Vector3.DOWN * 0.12 * i
		if i == 0 and (walking or _doing == Doing.SULKING):
			hand = shoulder + Vector3.DOWN * 1.9 + facing * (0.4 * sin(_walked / STEP * PI / 2.0) + 0.2)
		elif i == 0 and joy:
			hand = shoulder + Vector3.UP * 1.7 - right * 0.5
		_bend(_rods[i + 4], _rods[i + 6], shoulder, hand, -facing + right * side * 0.6, 1.02, 0.12)
	_join(_rods[8], grip, _club.position + Vector3.UP * 0.3, 0.07)


## Two bones from `a` to `b` with a joint that sticks out towards `out`.
func _bend(upper: MeshInstance3D, lower: MeshInstance3D, a: Vector3, b: Vector3, out: Vector3, bone: float, thick: float) -> void:
	var half := a.distance_to(b) / 2.0
	var poke := sqrt(maxf(0.0, bone * bone - half * half))
	var line := (b - a).normalized()
	var knee := (a + b) / 2.0 + out.slide(line).normalized() * poke
	_join(upper, a, knee, thick)
	_join(lower, knee, b, thick)


func _join(rod: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var place: Transform3D = _bones.between(a, b)
	place.basis = place.basis * Basis.from_scale(Vector3(thick, a.distance_to(b), thick))
	rod.transform = place
