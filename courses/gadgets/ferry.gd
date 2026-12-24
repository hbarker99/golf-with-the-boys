extends Node3D
## The little boat that takes everyone's ball from one hole of a world to the next.
##
## It waits by the flag, and a round calls board() for every ball that is done, then
## leave() once everyone is in. It emits `arrived` when the balls are down on the next tee.
##
## All places are in the course's own coordinates, so put the piece at 0, 0, 0. `route`
## is where it sails, from the flag to the next tee: [x, z], with a 1 after it where the
## camera has to duck under something. `come` is how it gets to the flag at the start,
## from the tee. `water` is how high the sea is. `to` is the course file it goes to, `tee`
## where the balls are put down there and `yaw` the way they face. Without `to` it only
## sails to the flag and waits.

signal arrived

const HULL := Color("f2ece0")
const TRIM := Color("d9574a")
const WOOD := Color("b78d5f")
const LENGTH := 6.0
const WIDE := 2.4
## Balls sit this far above the water.
const SEAT := 1.02
const HOP := 0.9
## The order the round lines balls up in on the tee.
const ACROSS: Array[float] = [0.0, -1.0, 1.0, -2.0, 2.0]
const SETTLE := 1.7
## Where the game's own camera sits, so that the end of the ride runs into it.
const CAMERA_FAR := 8.0
const CAMERA_PITCH := 22.0
const CAMERA_VIEW := 65.0

enum { COMING, WAITING, SAILING, LANDING, DONE }

var to := ""

var _water := -3.5
var _way := Curve3D.new()
var _ducks: Array[float] = []
var _come := Curve3D.new()
var _tee := Vector3.ZERO
var _yaw := 0.0
var _state := WAITING
var _time := 0.0
var _age := 0.0
var _boat := Node3D.new()
var _balls: Array[Dictionary] = []
var _camera: Camera3D
var _first_view := Transform3D.IDENTITY
var _first_fov := 60.0
var _last_view := Transform3D.IDENTITY


func setup(piece: Piece) -> void:
	_water = piece.number("water", -3.5)
	to = str(piece.data.get("to", ""))
	if piece.data.has("to"):
		add_to_group("ride")
	var tee: Array = piece.data.get("tee", [0, 0, 0])
	_tee = Vector3(tee[0], tee[1], tee[2])
	_yaw = deg_to_rad(piece.number("yaw", 0.0))
	_way = _curve(piece.data.get("route", [[0, 0], [0, -6]]))
	for each: Array in piece.data.get("route", []):
		if each.size() > 2 and float(each[2]) > 0.0:
			_ducks.append(_way.get_closest_offset(Vector3(each[0], 0, each[1])))
	if piece.data.has("come"):
		_come = _curve(piece.data.come)
		_state = COMING
	_build()
	add_child(_boat)
	_put(_come if _state == COMING else _way, 0.0)


## A smooth line through the points.
func _curve(points: Array) -> Curve3D:
	var made := Curve3D.new()
	for i in points.size():
		var back: Array = points[maxi(0, i - 1)]
		var on: Array = points[mini(points.size() - 1, i + 1)]
		var lean := Vector3(on[0] - back[0], 0, on[1] - back[1]) / 6.0
		made.add_point(Vector3(points[i][0], 0, points[i][1]), -lean, lean)
	return made


func _build() -> void:
	var half := LENGTH / 2.0
	var side := PackedVector2Array([
		Vector2(-half * 0.8, -0.35), Vector2(half * 0.7, -0.35), Vector2(half * 1.12, 0.85), Vector2(-half, 0.7)])
	Build.mesh(_boat, Build.slab(side, WIDE).mesh, Vector3.ZERO, Build.material(HULL))
	Build.mesh(_boat, Build.box_mesh(Vector3(LENGTH * 0.98, 0.16, WIDE + 0.16)), Vector3(0, 0.62, 0), Build.material(TRIM))
	Build.mesh(_boat, Build.box_mesh(Vector3(LENGTH * 0.86, 0.04, WIDE - 0.4)), Vector3(-0.1, 0.84, 0), Build.material(WOOD))
	# Shade at the front only, so you can see who's sitting at the back.
	for x: float in [0.5, 2.3]:
		for z: float in [-0.95, 0.95]:
			Build.mesh(_boat, Build.cylinder_mesh(0.05, 1.4), Vector3(x, 1.5, z), Build.material(HULL))
	for i in 4:
		Build.mesh(_boat, Build.box_mesh(Vector3(0.6, 0.1, WIDE)), Vector3(0.5 + 0.6 * i, 2.2, 0), Build.material(TRIM if i % 2 == 0 else HULL))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.2
	ring.outer_radius = 0.38
	for z: float in [-1.0, 1.0]:
		var buoy := Build.mesh(_boat, ring, Vector3(1.9, 0.25, z * (WIDE / 2.0 + 0.06)), Build.material(TRIM))
		buoy.rotation.x = PI / 2.0


## A ball that is done with this hole hops aboard. `from` is where it is now.
func board(color: Color, from: Vector3) -> void:
	var ball := Node3D.new()
	Build.mesh(ball, Build.sphere_mesh(Ball.RADIUS, 20), Vector3.ZERO, Build.material(color))
	add_child(ball)
	ball.global_position = from
	_balls.append({"node": ball, "from": from, "time": 0.0})


func leave(camera: Camera3D) -> void:
	_camera = camera
	_first_view = camera.global_transform
	_first_fov = camera.fov
	_time = 0.0
	_state = SAILING
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	var focus := _tee + Vector3.UP * 0.8
	var pitch := deg_to_rad(CAMERA_PITCH)
	var eye := focus + (-ahead * cos(pitch) + Vector3.UP * sin(pitch)) * CAMERA_FAR
	_last_view = Transform3D(Basis.IDENTITY, eye).looking_at(focus + ahead * 1.5)


func _process(delta: float) -> void:
	_age += delta
	_time += delta
	match _state:
		COMING:
			var share := clampf(_time / _long(_come), 0.0, 1.0)
			_put(_come, _ease(share) * _come.get_baked_length())
			if share >= 1.0:
				_state = WAITING
		WAITING:
			_put(_way, 0.0, _come)
		SAILING:
			var share := clampf(_time / _long(_way), 0.0, 1.0)
			_put(_way, _ease(share) * _way.get_baked_length(), _come)
			_film(_ease(share) * _way.get_baked_length())
			if share >= 1.0:
				_state = LANDING
				_time = 0.0
				_first_view = _camera.global_transform
				for each in _balls:
					each.from = each.node.global_position
					each.time = 0.0
		LANDING:
			_put(_way, _way.get_baked_length())
			_camera.global_transform = _first_view.interpolate_with(_last_view, smoothstep(0.0, SETTLE, _time))
			_camera.fov = lerpf(60.0, CAMERA_VIEW, smoothstep(0.0, SETTLE, _time))
			if _time >= SETTLE + 0.1:
				_state = DONE
				arrived.emit()
	_carry(delta)


## How many seconds a trip takes.
func _long(way: Curve3D) -> float:
	return clampf(way.get_baked_length() / 9.0, 4.0, 8.5)


## Gentle at both ends, and steady in between.
func _ease(share: float) -> float:
	return lerpf(share, smoothstep(0.0, 1.0, share), 0.75)


## Floats the boat `along` metres down a line. A boat that has just come in stays the
## way it was facing until it has got going again.
func _put(way: Curve3D, along: float, came := Curve3D.new()) -> void:
	if way.get_baked_length() < 0.1:
		return
	var ahead := _heading(way, along)
	if came.point_count > 1:
		var before := _heading(came, came.get_baked_length())
		ahead = before.slerp(ahead, smoothstep(0.0, 6.0, along)) if before.dot(ahead) > -0.99 else ahead
	var bob := 0.07 * sin(_age * 2.1)
	_boat.position = way.sample_baked(along) + Vector3.UP * (_water + bob)
	_boat.rotation = Vector3(0.03 * sin(_age * 1.7), atan2(-ahead.z, ahead.x), 0.03 * sin(_age * 1.3))


func _heading(way: Curve3D, along: float) -> Vector3:
	var long := way.get_baked_length()
	var from := minf(along, long - 0.6)
	return (way.sample_baked(from + 0.6) - way.sample_baked(from)).normalized()


## Follows behind the boat, dropping down to the water to get under the pier.
func _film(along: float) -> void:
	var low := 0.0
	for each in _ducks:
		# The camera gets there after the boat does.
		low = maxf(low, 1.0 - smoothstep(5.0, 10.0, absf(along - 5.0 - each)))
	var ahead := _heading(_way, along)
	var behind := _way.sample_baked(maxf(0.0, along - 9.0)) - ahead * maxf(0.0, 9.0 - along)
	var eye := behind + Vector3.UP * (_water + lerpf(5.0, 1.5, low))
	var look := _boat.position + ahead * 3.0 + Vector3.UP * 1.0
	var view := Transform3D(Basis.IDENTITY, eye).looking_at(look)
	var share := smoothstep(0.0, 1.4, _time)
	_camera.global_transform = _first_view.interpolate_with(view, share)
	_camera.fov = lerpf(_first_fov, 60.0, share)


## Keeps the balls in their seats, or in the air on the way there or off again.
func _carry(delta: float) -> void:
	for i in _balls.size():
		var each := _balls[i]
		each.time += delta
		var goal := _boat.transform * Vector3(-0.1 - 0.7 * (i / 2), SEAT, -0.45 + 0.9 * (i % 2))
		var late := 0.0
		if _state in [LANDING, DONE]:
			goal = _tee + Vector3(ACROSS[i % ACROSS.size()], 0, i / ACROSS.size()).rotated(Vector3.UP, _yaw) * Round.TEE_GAP
			late = 0.1 * i
		var share := clampf((each.time - late) / HOP, 0.0, 1.0)
		var top := 1.5 + absf(goal.y - each.from.y) * 0.25
		each.node.position = (each.from as Vector3).lerp(goal, share) + Vector3.UP * top * 4.0 * share * (1.0 - share)
