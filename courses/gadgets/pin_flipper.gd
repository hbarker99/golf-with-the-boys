extends Node3D
## A pinball flipper, worked by the kid. `at` is its pivot, and at rest it points along its
## own +x, or -x with `left` set to false. A ball on it gets batted up the table after a
## moment, unless the kid is `late`, a share of the time, and then it has usually rolled off.
## Where it sits decides where it goes: off the tip it goes straighter, near the pivot it
## crosses the table. `long` is its length, `power` the least speed it gives, `up` which way
## is up the table in degrees from its own -z, and `fan` how far each way it can send it.
## It lets a share of the steel balls go, `lets_go`, so that they fall down the drain and come
## back at the top.
## With `restless` it also flips by itself every that many seconds.

const HIGH := 1.3
const THICK := 1.2

var _left := true
var _long := 6.8
var _power := 24.0
var _late := 0.2
var _lets_go := 0.0
var _fan := 26.0
var _up := 0.0
var _restless := 0.0
var _turner: Node3D
var _area: Area3D
var _swing := 0.0
var _wait := -1.0
var _idle := 0.0
var _rest := 0.0
var _steel := {}


func setup(piece: Piece) -> void:
	_left = piece.data.get("left", true)
	_long = piece.number("long", 6.8)
	_power = piece.number("power", 24.0)
	_late = piece.number("late", 0.2)
	_lets_go = piece.number("lets_go", 0.0)
	_fan = piece.number("fan", 26.0)
	_up = piece.number("up", 0.0)
	_restless = piece.number("restless", 0.0)
	_idle = _restless
	var side := 1.0 if _left else -1.0
	var outline := PackedVector2Array()
	for i in 9:
		var turn := PI / 2.0 + PI * i / 8.0
		outline.append(Vector2(cos(turn), sin(turn)) * THICK / 2.0)
	for i in 9:
		var turn := -PI / 2.0 + PI * i / 8.0
		outline.append(Vector2(_long, 0) + Vector2(cos(turn), sin(turn)) * THICK / 3.0)
	var bat := Build.slab(outline, HIGH)
	var body := StaticBody3D.new()
	add_child(body)
	var lying := Basis(Vector3.RIGHT, -PI / 2.0)
	if not _left:
		lying = Basis(Vector3.UP, PI) * lying
	var shape := Build.collision(body, bat.shape, Vector3.UP * HIGH / 2.0)
	shape.basis = lying
	_turner = Node3D.new()
	add_child(_turner)
	Build.mesh(_turner, bat.mesh, Vector3.UP * HIGH / 2.0, Build.material(piece.color("f4ead0"))).basis = lying
	Build.mesh(self, Build.cylinder_mesh(THICK * 0.65, HIGH + 0.3), Vector3.UP * (HIGH + 0.3) / 2.0, Build.material(piece.color("ff3b4a"), 0.5))
	_area = Build.area(self, Vector3(side * _long / 2.0, 0.6, -THICK / 2.0 - 0.7), Build.box_shape(Vector3(_long, 2.4, 2.2)))


func _physics_process(delta: float) -> void:
	_swing = move_toward(_swing, 0.0, delta * 4.0)
	_turner.rotation.y = (1.0 if _left else -1.0) * deg_to_rad(55.0) * minf(1.0, _swing * 1.4)
	_rest = maxf(0.0, _rest - delta)
	if _wait >= 0.0:
		_wait -= delta
		if _wait < 0.0:
			_flip()
	elif _rest == 0.0 and _anything():
		# The kid sees it coming, or doesn't.
		_wait = randf_range(0.45, 0.8) if randf() < _late else randf_range(0.0, 0.04)
	if _restless > 0.0:
		_idle -= delta
		if _idle <= 0.0:
			_idle = _restless
			_swing = 1.0


func _anything() -> bool:
	for body in _area.get_overlapping_bodies():
		if not _bats(body):
			continue
		if body is Ball or _lets_go == 0.0:
			return true
		# Decided once each time a steel ball turns up.
		var now := Engine.get_physics_frames()
		var seen: Array = _steel.get(body, [0, false])
		if now - seen[0] > 60:
			seen = [now, randf() < _lets_go]
		seen[0] = now
		_steel[body] = seen
		if not seen[1]:
			return true
	return false


func _bats(body: Node3D) -> bool:
	return body is RigidBody3D and not (body is Ball and body.held)


func _flip() -> void:
	_swing = 1.0
	_rest = 0.25
	for body in _area.get_overlapping_bodies():
		if not _bats(body) or _steel.get(body, [0, false])[1]:
			continue
		var along := clampf(absf(to_local(body.global_position).x) / _long, 0.0, 1.0)
		# From the pivot it goes across the table, and from the tip back up its own side.
		var across := lerpf(-_fan, _fan * 0.6, along) * (1.0 if _left else -1.0)
		var way := (-global_basis.z).rotated(global_basis.y, deg_to_rad(_up + across + randf_range(-6.0, 6.0)))
		var speed := maxf(body.linear_velocity.length(), _power * randf_range(0.85, 1.15))
		if not body is Ball:
			# The giant pinball is heavy going, so it gets an extra wallop.
			speed = maxf(speed, _power * 1.6)
		body.global_position += way * 0.5
		body.linear_velocity = way * speed
		if body is Ball:
			body.angular_velocity = Vector3.UP.cross(way) * speed / Ball.RADIUS
			body.unsettle()
