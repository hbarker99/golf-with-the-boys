extends Node3D
## Someone delivering noodles on a scooter, down the middle of the road. They don't stop for
## the lights: in a `rides` share of the waits they come past while everyone is crossing.
## They weave round whatever stands in the middle: `weave` is [z of the first one, metres to
## the next, how far they swing out], the first one standing on the right.
## `traffic` is the piece whose lights they ignore, `from` and `to` are the tunnels.
##
## In some games, a `parade` share of them, a paper dragon comes dancing down the middle
## instead, once, and takes every ball it meets along with it.

const FAST := 26.0
const DANCE := 7.5
const LINKS := 9

var _course: Course
var _traffic := ""
var _from := 80.0
var _to := -96.0
var _road := -0.35
var _chance := 0.35
var _salt := 0
var _weave: Array = [0, 7, 1.5]
var _parade_at := -1.0
var _rider: AnimatableBody3D
var _dragon: Array[AnimatableBody3D] = []
var _flung := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_traffic = str(piece.data.get("traffic", "traffic"))
	_from = piece.number("from", 80.0)
	_to = piece.number("to", -96.0)
	_road = piece.number("road", -0.35)
	_chance = piece.number("rides", 0.35)
	_weave = piece.data.get("weave", _weave)
	_salt = _course.dice.randi() % 10000
	if _course.happens(piece.id + "-parade", piece.number("parade", 0.12)):
		_parade_at = _course.dice.randf_range(25.0, 90.0)
	_rider = _body(Vector3(0.7, 0.9, 2.2), 0.75, Color("fff0d8"))
	Build.mesh(_rider, Build.box_mesh(Vector3(0.6, 1.0, 0.6)), Vector3(0, 1.6, 0.1), Build.material(Color("ff4fa0"), 0.2))
	Build.mesh(_rider, Build.sphere_mesh(0.4, 14), Vector3(0, 2.4, 0), Build.material(Color("ffd21f"), 0.3))
	Build.mesh(_rider, Build.box_mesh(Vector3(0.9, 0.9, 0.9)), Vector3(0, 1.6, 0.9), Build.material(Color("ff8a2a"), 0.3))
	Build.mesh(_rider, Build.sphere_mesh(0.2, 10), Vector3(0, 1.0, -1.1), Build.material(Color("fff6d0"), 1.4))
	if _parade_at < 0.0:
		return
	for i in LINKS:
		var link := _body(Vector3(1.3, 1.7, 1.9), 1.3, [Color("ff3b4a"), Color("ffd21f")][i % 2])
		_dragon.append(link)
		if i > 0:
			continue
		Build.mesh(link, Build.box_mesh(Vector3(1.7, 0.7, 1.4)), Vector3(0, 0.75, -1.4), Build.material(Color("ffd21f"), 0.3))
		for side: float in [-1.0, 1.0]:
			Build.mesh(link, Build.sphere_mesh(0.4, 12), Vector3(side * 0.45, 2.4, -0.8), Build.material(Color("ffffff"), 0.6))
			Build.mesh(link, Build.sphere_mesh(0.18, 10), Vector3(side * 0.45, 2.4, -1.15), Build.material(Color("10101c")))
			Build.mesh(link, Build.cylinder_mesh(0.18, 1.2, 0.02), Vector3(side * 0.5, 2.8, 0.3), Build.material(Color("5dff6a"), 0.4))


func _body(size: Vector3, high: float, color: Color) -> AnimatableBody3D:
	var made := AnimatableBody3D.new()
	made.sync_to_physics = false
	add_child(made)
	Build.collision(made, Build.box_shape(size), Vector3.UP * high)
	Build.mesh(made, Build.box_mesh(size), Vector3.UP * high, Build.material(color, 0.25))
	made.position = Vector3(0, -40, _from)
	return made


## Whether they ride in this round of the lights. It only depends on which round it is.
func _rides(round_: int) -> bool:
	return round_ > 0 and _parade_at < 0.0 and (hash(round_ * 7919 + _salt) % 1000) / 1000.0 < _chance


func _physics_process(_delta: float) -> void:
	var traffic: Node = _course.pieces[_traffic].get_child(0) if _course.pieces.has(_traffic) else null
	if traffic == null:
		return
	var long: float = traffic._go + traffic._stop
	# Sets off a little before the lights change, and is gone when the taxis start again.
	var since := fposmod(_course.clock - traffic._go + 1.0, long)
	var round_ := int(floorf((_course.clock - traffic._go + 1.0) / long))
	var z := _from - since * FAST
	if _rides(round_) and z > _to:
		_go(_rider, z, _swing(z), 0.0, FAST)
	else:
		_rider.position.y = -40.0
	for i in _dragon.size():
		var t := _course.clock - _parade_at - i * 2.3 / DANCE
		z = _from - t * DANCE
		if t > 0.0 and z > _to:
			_go(_dragon[i], z, _swing(z), absf(sin(_course.clock * 3.0 - i * 0.8)) * 0.3, DANCE)
		else:
			_dragon[i].position.y = -40.0


func _swing(z: float) -> float:
	return -cos(PI * (z - float(_weave[0])) / float(_weave[1])) * float(_weave[2])


func _go(body: AnimatableBody3D, z: float, x: float, hop: float, speed: float) -> void:
	body.position = Vector3(x, _road + hop, z)
	# It looks where it is going.
	body.rotation.y = atan2(_swing(z + 0.5) - x, 0.5)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := ball.global_position - body.position
		if ball.held or absf(at.x) > (0.7 if speed == FAST else 1.0) or absf(at.z) > 1.6 or at.y > 2.4 or at.y < -0.2:
			continue
		if Engine.get_physics_frames() < int(_flung.get(ball, 0)):
			continue
		_flung[ball] = Engine.get_physics_frames() + 30
		# The scooter clips you to one side. The dragon takes you with it.
		var side := signf(at.x) if at.x != 0.0 else 1.0
		var way := Vector3(side * (1.0 if speed == FAST else 0.25), 0, -1).normalized()
		ball.linear_velocity = way * (18.0 if speed == FAST else 15.0) + Vector3.UP * 2.0
		ball.angular_velocity = Vector3.UP.cross(way) * 14.0 / Ball.RADIUS
		ball.unsettle()
