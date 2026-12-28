extends Node3D
## The powder barrels on the castle wall. They are the game's own exploding barrels: a ball that
## touches one sets it off, it sets off its neighbours, and what is gone stays gone until the
## next hole. `at` in each of `barrels` is [along, across] on the walk of rampart_walk.gd. They
## hide a ball from the guards for as long as they stand.
##
## A blast throws a rolling ball on the way it was already going, and one that lies still away
## from it. It goes mostly along the wall, because straight over the side is no fun at all.
## It never leaves a blast fast enough to run the whole wall.

const NEAR := 7.0
const RADIUS := 0.62
## How much of the throw is left sideways and upwards, and how much a rolling ball gains.
const ACROSS := 0.3
const MOST_ACROSS := 4.0
const MOST_UP := 6.5
const GAIN := 8.0
const MOST_ALONG := 25.0
## The castle lawn, where a barrel that has gone over the side goes off.
const LAWN := 13.0
const PUFFS := 14

var _course: Course
var _walk: GDScript
var _barrels: Array[Crate] = []
## How fast each ball went over the last few steps, the oldest first.
var _ran := {}
var _smoke: Array[CPUParticles3D] = []
var _next := 0


func setup(piece: Piece) -> void:
	_course = piece.course
	_walk = _course.gadget("rampart_walk.gd")
	for each: Array in piece.data.get("barrels", []):
		var barrel := Crate.new()
		barrel.explosive = true
		barrel.position = _walk.spot(each[0], each[1], Crate.SIZE / 2.0 + 0.03)
		barrel.broke.connect(func(where: Vector3, big: bool) -> void: _course.boom.emit(where, big))
		add_child(barrel)
		_barrels.append(barrel)
	for i in PUFFS:
		_smoke.append(_puff())
	_course.boom.connect(_bang)


func _puff() -> CPUParticles3D:
	var made := CPUParticles3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.8
	ball.height = 1.6
	ball.radial_segments = 8
	ball.rings = 4
	var grey := StandardMaterial3D.new()
	grey.vertex_color_use_as_albedo = true
	grey.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grey.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ball.material = grey
	made.mesh = ball
	made.amount = 9
	made.lifetime = 2.4
	made.one_shot = true
	made.explosiveness = 0.95
	made.emitting = false
	made.spread = 75.0
	made.direction = Vector3.UP
	made.gravity = Vector3(0.4, 0.7, 0)
	made.initial_velocity_min = 1.5
	made.initial_velocity_max = 5.0
	made.damping_min = 2.0
	made.damping_max = 3.0
	var grows := Curve.new()
	grows.max_value = 2.0
	grows.add_point(Vector2(0, 0.5))
	grows.add_point(Vector2(1, 1.9))
	made.scale_amount_curve = grows
	var fades := Gradient.new()
	fades.set_color(0, Color(1.0, 0.72, 0.30, 0.95))
	fades.add_point(0.12, Color(0.75, 0.42, 0.26, 0.85))
	fades.add_point(0.3, Color(0.36, 0.36, 0.42, 0.6))
	fades.set_color(fades.get_point_count() - 1, Color(0.42, 0.44, 0.52, 0.0))
	made.color_ramp = fades
	add_child(made)
	return made


func _physics_process(_delta: float) -> void:
	var covers: Array[Vector3] = []
	for i in range(_barrels.size() - 1, -1, -1):
		var barrel: Variant = _barrels[i]
		if not is_instance_valid(barrel) or barrel.is_queued_for_deletion():
			_barrels.remove_at(i)
			continue
		var at: Vector3 = barrel.global_position
		if at.y < LAWN:
			barrel.shatter(at)
		else:
			covers.append(Vector3(at.x, at.z, RADIUS))
	var piece: Piece = _course.pieces.get("walk")
	if piece:
		for part in piece.get_children():
			if part.has_method("cover"):
				part.cover(covers)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var last: Array = _ran.get_or_add(ball, [])
		last.append(ball.linear_velocity)
		if last.size() > 12:
			last.pop_front()
	for ball: Variant in _ran.keys():
		if not is_instance_valid(ball):
			_ran.erase(ball)


func _bang(at: Vector3, explosive: bool) -> void:
	if not explosive:
		return
	_course.announce(self, &"smoke", [at])
	# The barrel throws everything right after this.
	_steer.call_deferred(at)


func smoke(at: Vector3) -> void:
	if _smoke.is_empty():
		return
	var puff := _smoke[_next % _smoke.size()]
	_next += 1
	puff.global_position = at
	puff.restart()


func _steer(at: Vector3) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var near := 1.0 - ball.global_position.distance_to(at) / NEAR
		if near <= 0.0 or ball.held or not ball.visible:
			continue
		var place: Vector3 = _walk.where(ball.global_position)
		if place.z < -1.0:
			continue
		var way: Vector3 = _walk.ahead(place.x)
		var side := way.cross(Vector3.UP)
		var now := ball.linear_velocity
		var ran := 0.0
		for before: Vector3 in _ran.get(ball, []):
			if absf(before.dot(way)) > absf(ran):
				ran = before.dot(way)
		var along := now.dot(way)
		if absf(ran) > 3.0:
			along = signf(ran) * minf(maxf(absf(ran), absf(ran) * 0.9 + GAIN * near), MOST_ALONG)
		var across := clampf(now.dot(side) * ACROSS, -MOST_ACROSS, MOST_ACROSS)
		var flung := way * along + side * across + Vector3.UP * minf(now.y, MOST_UP)
		ball.linear_velocity = flung
		ball.angular_velocity = Vector3.UP.cross(way) * along / Ball.RADIUS
