extends Node3D
## Who is in the tower. A guard sweeps the bowl, round and round `out` metres from the hole
## in `lap` seconds, and a ball that meets the broom gets swept along with it: once for
## each shot, and never slower than it came. In the dungeon a hound on a
## chain runs to and fro in front of the green along `beat`, [x, z, x, z], in `round`
## seconds, and noses balls out of the way. tower_bowl.gd has to be in the same place.
##
## A ball that has been going round for more than `whirl` seconds gets drawn in to the hole,
## harder and harder, so that nobody has to wait for it.

const COAT := Color("a8392f")
const SKIN := Color("d9a37e")
const STRAW := Color("d8b65c")
const FUR := Color("6f5a48")
const TALL := 5.4
const BROOM := 3.4

var _course: Course
var _bowl: GDScript
var _out := 17.0
var _lap := 14.0
var _beat := [4.0, -4.6, 17.0, -4.6]
var _round := 6.0
var _guard: AnimatableBody3D
var _hound: AnimatableBody3D
var _legs: Array[Node3D] = []
var _whirl := 7.0
var _swept := {}
## When each ball set off round the bowl.
var _since := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_bowl = _course.gadget("tower_bowl.gd")
	_out = piece.number("out", 17.0)
	_lap = piece.number("lap", 14.0)
	_beat = piece.data.get("beat", _beat)
	_round = piece.number("round", 6.0)
	_whirl = piece.number("whirl", 7.0)
	_guard = _body(0.95, TALL)
	Build.mesh(_guard, Build.cylinder_mesh(1.0, 3.4, 0.65), Vector3.UP * 2.0, Build.material(COAT))
	Build.mesh(_guard, Build.sphere_mesh(0.75), Vector3.UP * 4.4, Build.material(SKIN))
	Build.mesh(_guard, Build.sphere_mesh(0.86), Vector3(0, 4.65, 0.15), Build.material(Color("7c8087")))
	# He faces the way he walks, which is -z, with the broom out in front.
	var stick := Build.mesh(_guard, Build.cylinder_mesh(0.12, 4.4), Vector3(0, 1.9, -1.9), Build.material(Color("7b5434")))
	stick.rotation.x = 0.85
	Build.mesh(_guard, Build.box_mesh(Vector3(BROOM, 0.9, 0.7)), Vector3(0, 0.45, -3.4), Build.material(STRAW))
	_hound = _body(0.9, 2.2)
	Build.mesh(_hound, Build.box_mesh(Vector3(0.9, 0.95, 2.6)), Vector3(0, 1.5, 0), Build.material(FUR))
	Build.mesh(_hound, Build.box_mesh(Vector3(0.7, 0.7, 1.2)), Vector3(0, 2.1, -1.7), Build.material(FUR.lightened(0.15)))
	for x: float in [-0.3, 0.3]:
		for z: float in [-1.0, 1.0]:
			var leg := Node3D.new()
			leg.position = Vector3(x, 1.2, z)
			_hound.add_child(leg)
			Build.mesh(leg, Build.box_mesh(Vector3(0.22, 1.2, 0.25)), Vector3.DOWN * 0.6, Build.material(FUR))
			_legs.append(leg)
	_move()


func _body(radius: float, tall: float) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	add_child(body)
	Build.collision(body, Build.cone_shape(radius, tall, radius * 0.8), Vector3.UP * tall / 2.0)
	return body


func _angle() -> float:
	return _course.clock / _lap * TAU


func _move() -> void:
	var angle := _angle()
	_guard.position = _bowl.place(_out, angle, _bowl.height(_out) + 0.1)
	_guard.rotation.y = angle - PI / 2.0
	var t := fposmod(_course.clock / _round, 1.0)
	var part := smoothstep(0.03, 0.47, t) - smoothstep(0.53, 0.97, t)
	var from := Vector2(_beat[0], _beat[1])
	var to := Vector2(_beat[2], _beat[3])
	var at := from.lerp(to, part)
	_hound.position = Vector3(at.x, _bowl.FLOOR, at.y)
	var way := (to - from).normalized()
	_hound.rotation.y = atan2(-way.x, -way.y) + PI * (smoothstep(0.46, 0.54, t) + smoothstep(0.96, 1.0, t) - smoothstep(0.0, 0.04, t) + 1.0)


func _physics_process(_delta: float) -> void:
	_move()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.settled:
			_swept.erase(ball)
			_since.erase(ball)
			continue
		_draw_in(ball)
		var by := _guard.global_transform.affine_inverse() * ball.global_position
		if absf(by.x) < BROOM / 2.0 + 0.2 and by.z < -2.6 and by.z > -4.3 and by.y < 1.6 and by.y > -1.5 and not _swept.has(ball):
			_swept[ball] = true
			var going := _guard.global_basis.inverse() * ball.linear_velocity
			var pace := maxf(14.0, going.length() * 1.05)
			# On along the way he is going, a little towards the edge.
			var side: float = _course.dice.randf_range(0.05, 0.3)
			ball.launch(_guard.global_basis * Vector3(side, 0.0, -1.0).normalized() * pace)
			_course.announce(self, &"sweep", [ball.global_position])


func _draw_in(ball: Ball) -> void:
	var at := to_local(ball.global_position)
	if at.y < -0.5:
		return
	if not _since.has(ball):
		_since[ball] = _course.clock
	var late: float = _course.clock - _since[ball] - _whirl
	var out := Vector2(at.x, at.z).length()
	if late > 0.0 and out > 1.0:
		var pull := minf(late, 6.0)
		ball.apply_central_force(global_basis * Vector3(-at.x, 0, -at.z) / out * pull * ball.mass)


func sweep(at: Vector3) -> void:
	_course.whoosh.emit(at)


func _process(_delta: float) -> void:
	for i in _legs.size():
		_legs[i].rotation.x = 0.6 * sin(_course.clock * 11.0 + (PI if i in [0, 3] else 0.0))
