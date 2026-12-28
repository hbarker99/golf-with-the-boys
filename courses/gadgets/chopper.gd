extends Node3D
## The end of the pier: a helicopter that pulls everyone's ball out of the hole on a rope
## and flies them off over the holes they just played.
##
## It waits on its pad with the rotor ticking over. A round calls board() for every ball
## that is done, then leave() once everyone is in, and it emits `arrived` once it is away.
## Everything is in the course's own coordinates, so put the piece at 0, 0, 0. `pad` is
## where it stands, `flag` the hole it hovers over, and `route` where it flies from there:
## a list of [x, y, z]. `to` is the course it goes to, or "" to end the world.

signal arrived

const PAINT := Color("d9574a")
const TRIM := Color("f2ece0")
const GLASS := Color("7cc4dd")
const STEEL := Color("5c6470")
const HOVER := 8.0
const ROPE := 5.6
## Seconds to get over the hole, wait there, and fly away.
const LIFT := 3.0
const FLIGHT := 9.0
const PLUCK := 0.35
const HOP := 0.7

enum { WAITING, LIFTING, PLUCKING, FLYING, DONE }

var to := ""

var _pad := Vector3.ZERO
var _flag := Vector3.ZERO
var _way := Curve3D.new()
var _state := WAITING
var _time := 0.0
var _age := 0.0
var _body := Node3D.new()
var _rotor := Node3D.new()
var _tail := Node3D.new()
var _rope: MeshInstance3D
var _balls: Array[Node3D] = []
var _camera: Camera3D
var _first_view := Transform3D.IDENTITY
var _first_fov := 60.0
var _spin := 4.0
var _last := Vector3.ZERO
var _facing := 0.0
var _swing := Vector3.ZERO


func setup(piece: Piece) -> void:
	to = str(piece.data.get("to", ""))
	if not piece.data.get("scenery", false):
		add_to_group("ride")
	_pad = _point(piece.data.get("pad", [0, 0, 0]))
	_flag = _point(piece.data.get("flag", [0, 0, 6]))
	var points: Array[Vector3] = [_flag + Vector3.UP * HOVER]
	for each: Array in piece.data.get("route", [[0, 20, 40]]):
		points.append(_point(each))
	for i in points.size():
		var lean := (points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]) / 6.0
		_way.add_point(points[i], -lean, lean)
	_build()
	add_child(_body)
	_facing = _yaw(_flag - _pad)
	_body.position = _pad
	_body.rotation.y = _facing
	_last = _pad


func _point(from: Array) -> Vector3:
	return Vector3(from[0], from[1], from[2])


## The way to turn it so that its nose, at -z, points along `way`.
func _yaw(way: Vector3) -> float:
	return atan2(-way.x, -way.z)


func _part(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	return Build.mesh(parent, mesh, at, Build.material(color))


## It stands on y 0, nose towards -z.
func _build() -> void:
	var cabin := _part(_body, Build.sphere_mesh(1.35, 20), Vector3(0, 1.75, 0), PAINT)
	cabin.scale = Vector3(0.92, 0.95, 1.4)
	var glass := _part(_body, Build.sphere_mesh(1.2, 20), Vector3(0, 1.85, -0.72), GLASS)
	glass.scale = Vector3(0.92, 0.9, 1.15)
	var stripe := _part(_body, Build.cylinder_mesh(1.31, 0.16), Vector3(0, 1.6, 0), TRIM)
	stripe.scale = Vector3(0.96, 1, 1.44)
	_part(_body, Build.box_mesh(Vector3(0.4, 0.4, 3.6)), Vector3(0, 2.1, 3.2), PAINT)
	_part(_body, Build.box_mesh(Vector3(0.12, 1.3, 0.7)), Vector3(0, 2.6, 4.9), TRIM)
	_part(_body, Build.box_mesh(Vector3(0.3, 0.6, 0.3)), Vector3(0, 3.15, 0), STEEL)
	for x: float in [-0.95, 0.95]:
		_part(_body, Build.box_mesh(Vector3(0.12, 0.12, 3.4)), Vector3(x, 0.08, 0), STEEL)
		for z: float in [-0.8, 0.8]:
			_part(_body, Build.box_mesh(Vector3(0.1, 0.8, 0.1)), Vector3(x, 0.45, z), STEEL)
	_rotor.position = Vector3(0, 3.5, 0)
	_tail.position = Vector3(0.22, 2.7, 4.95)
	_body.add_child(_rotor)
	_body.add_child(_tail)
	for i in 2:
		_part(_rotor, Build.box_mesh(Vector3(8.4, 0.06, 0.34)), Vector3.ZERO, STEEL).rotation.y = PI / 2.0 * i
		_part(_tail, Build.box_mesh(Vector3(0.05, 1.5, 0.16)), Vector3.ZERO, STEEL).rotation.x = PI / 2.0 * i
	_rope = _part(_body, Build.cylinder_mesh(0.035, 1.0), Vector3.ZERO, TRIM)
	_rope.visible = false


## A ball that is done waits in the hole for its lift.
func board(color: Color, _from: Vector3) -> void:
	var ball := Node3D.new()
	Build.mesh(ball, Build.sphere_mesh(Ball.RADIUS, 20), Vector3.ZERO, Build.material(color))
	add_child(ball)
	ball.position = _flag + Vector3.DOWN * 0.4
	_balls.append(ball)


func leave(camera: Camera3D) -> void:
	_camera = camera
	_first_view = camera.global_transform
	_first_fov = camera.fov
	_next(LIFTING)


func _next(state: int) -> void:
	_state = state
	_time = 0.0


func _process(delta: float) -> void:
	_age += delta
	_time += delta
	var over := _flag + Vector3.UP * HOVER
	var at := _body.position
	var bob := Vector3(0.12 * sin(_age * 1.3), 0.1 * sin(_age * 2.0), 0.12 * cos(_age * 1.1))
	match _state:
		LIFTING:
			var share := smoothstep(0.0, 1.0, _time / LIFT)
			at = _pad.lerp(over, share) + Vector3.UP * 5.0 * share * (1.0 - share) + bob * share
			if _time >= LIFT:
				_next(PLUCKING)
		PLUCKING:
			at = over + bob
			if _time >= HOP + 0.4 + PLUCK * _balls.size():
				_next(FLYING)
		FLYING:
			var part := clampf(_time / FLIGHT, 0.0, 1.0)
			# Off slowly, then steady.
			at = _way.sample_baked(_way.get_baked_length() * part * part * (2.0 - part)) + bob
			if part >= 1.0:
				_next(DONE)
				arrived.emit()
		DONE:
			at = _last
	_spin = move_toward(_spin, 4.0 if _state == WAITING else 26.0, delta * 14.0)
	_rotor.rotation.y += _spin * delta
	_tail.rotation.x += _spin * delta
	_lean(at, delta)
	_hang(delta)
	if _state in [LIFTING, PLUCKING, FLYING]:
		_film()


## Turns to face the way it is going, nose down when it hurries.
func _lean(at: Vector3, delta: float) -> void:
	var speed := (at - _last) / maxf(delta, 0.001)
	_last = at
	_body.position = at
	var flat := speed * Vector3(1, 0, 1)
	if flat.length() > 1.5:
		_facing = lerp_angle(_facing, _yaw(flat), 1.0 - exp(-2.0 * delta))
	var pitch := -minf(0.3, flat.length() * 0.018)
	_body.rotation = Vector3(lerp_angle(_body.rotation.x, pitch, 1.0 - exp(-3.0 * delta)), _facing, 0)
	_swing = _swing.lerp(-flat * 0.07, 1.0 - exp(-1.6 * delta))


## The rope, and the balls strung along it.
func _hang(delta: float) -> void:
	var out := 0.0
	if _state == LIFTING:
		out = smoothstep(LIFT * 0.6, LIFT, _time)
	elif _state in [PLUCKING, FLYING, DONE]:
		out = 1.0
	_rope.visible = out > 0.01
	if out <= 0.01:
		return
	var top := _body.position + Vector3.UP * 0.5
	var down := (Vector3.DOWN * ROPE + _swing.limit_length(ROPE)).normalized()
	var turn := Basis(Quaternion(Vector3.DOWN, down))
	_rope.global_transform = global_transform * Transform3D(turn.scaled_local(Vector3(1, ROPE * out, 1)), top + down * ROPE * out / 2.0)
	for i in _balls.size():
		var seat := top + down * (ROPE - 0.42 * i)
		if _state == PLUCKING:
			var share := clampf((_time - PLUCK * i) / HOP, 0.0, 1.0)
			var start := _flag + Vector3.DOWN * 0.4
			_balls[i].position = start.lerp(seat, smoothstep(0.0, 1.0, share)) + Vector3.UP * 1.2 * sin(PI * share) * (1.0 - share)
		elif _state in [FLYING, DONE]:
			_balls[i].position = _balls[i].position.lerp(seat, 1.0 - exp(-20.0 * delta))


## Watches it pull the balls out from beside the green, then goes along behind.
func _film() -> void:
	var side := (_flag - _pad).normalized().rotated(Vector3.UP, deg_to_rad(50.0))
	var eye := _flag + side * 11.0 + Vector3.UP * 5.0
	var view := Transform3D(Basis.IDENTITY, eye).looking_at(_flag + Vector3.UP * 3.6)
	if _state == FLYING:
		var back := Vector3(sin(_facing), 0, cos(_facing))
		var chase := Transform3D(Basis.IDENTITY, _body.position + back * 15.0 + Vector3.UP * 2.5).looking_at(_body.position + Vector3.DOWN * 3.0)
		view = view.interpolate_with(chase, smoothstep(0.3, 3.0, _time))
	var share := smoothstep(0.0, 1.5, _time) if _state == LIFTING else 1.0
	_camera.global_transform = _first_view.interpolate_with(view, share)
	_camera.fov = lerpf(_first_fov, 60.0, share)
