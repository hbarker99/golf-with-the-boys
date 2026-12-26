extends Node3D
## Archery practice, which is going badly. Every `every` seconds a volley of `volley` arrows
## comes down somewhere in `over`, [x, z, width, depth], and they stay in the ground for the
## rest of the hole, up to `most`. The lawn starts with `start` of them. They fly from
## `archers`, [x, y, z]. A ball going faster than `snaps` knocks an arrow flat, loses some
## speed and glances off a little to the side it hit. Slower ones bounce off and leave it
## wobbling. An arrow never lands on a ball or beside the flag.

const FLIGHT := 1.6
const TALL := 1.7
## A ball and an arrow, side by side.
const TOUCH := 0.3
## How much of a square hit comes back off an arrow that gives way, and what a ball
## keeps of its speed whatever way it hits.
const SPRING := 0.28
const KEEPS := 0.92
const WOBBLE := 1.2

var _course: Course
var _ground: GDScript
var _file := ""
var _over := Rect2()
var _archers := Vector3.ZERO
var _every := 11.0
var _volley := 5
var _most := 60
var _snaps := 11.0
var _shot := 0
var _arrows: Array[Dictionary] = []
var _drawn := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_ground = _course.gadget("yard_ground.gd")
	_file = str(piece.data.get("lawn", ""))
	var over: Array = piece.data.over
	_over = Rect2(over[0], over[1], over[2], over[3])
	_archers = Piece.to_vector(piece.data.get("archers"), Vector3.ZERO)
	_every = maxf(4.0, piece.number("every", 11.0))
	_volley = int(piece.number("volley", 5))
	_most = int(piece.number("most", 60))
	_snaps = piece.number("snaps", 11.0)
	add_to_group("yard_arrows")
	var fence: GDScript = _course.gadget("yard_fence.gd")
	var nowhere := []
	nowhere.resize(_most)
	nowhere.fill(Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3.DOWN * 50.0))
	_drawn.shaft = fence.many(self, Build.cylinder_mesh(0.07, TALL), nowhere, Build.material(Color("b98a4a")))
	_drawn.feather = fence.many(self, Build.box_mesh(Vector3(0.4, 0.5, 0.07)), nowhere, Build.material(Color("c22f2f")))
	_drawn.other = fence.many(self, Build.box_mesh(Vector3(0.07, 0.5, 0.4)), nowhere, Build.material(Color("f4efe2")))
	for i in int(piece.number("start", 8)):
		var at := _somewhere()
		stick(at.x, at.y, _course.dice.randf_range(-0.35, 0.35), -10.0)


func _somewhere() -> Vector2:
	return Vector2(_course.dice.randf_range(_over.position.x, _over.end.x), _course.dice.randf_range(_over.position.y, _over.end.y))


## An arrow that lands `FLIGHT` seconds after `when`.
func stick(x: float, z: float, lean: float, when: float) -> void:
	if _arrows.size() >= _most:
		return
	var body := StaticBody3D.new()
	body.position = Vector3(x, _ground.height(_course, _file, x, z), z)
	add_child(body)
	var shape := Build.collision(body, Build.cone_shape(0.09, TALL, 0.09), Vector3.UP * TALL * 0.4)
	shape.disabled = true
	_arrows.append({"body": body, "shape": shape, "lean": lean, "when": when, "fell": -1.0, "way": Vector3.FORWARD, "shook": -9.0, "done": false})


func flatten(which: int, way: Vector3) -> void:
	var arrow := _arrows[which]
	arrow.fell = _course.clock
	arrow.way = way
	arrow.done = false
	(arrow.shape as CollisionShape3D).set_deferred("disabled", true)


func wobble(which: int, way: Vector3) -> void:
	_arrows[which].shook = _course.clock
	_arrows[which].way = way
	_arrows[which].done = false


## When the latest volley came down.
func landed_at() -> float:
	return _shot * _every + FLIGHT


func _physics_process(_delta: float) -> void:
	var due := int(_course.clock / _every)
	if due > _shot:
		_shot = due
		if not _course.calm:
			for i in _volley:
				var at := _somewhere()
				if not _near_ball(at):
					_course.announce(self, &"stick", [at.x, at.y, _course.dice.randf_range(-0.35, 0.35), _course.clock + 0.08 * i])
	var balls: Array[Ball] = []
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not ball.held:
			balls.append(ball)
	for i in _arrows.size():
		var arrow := _arrows[i]
		if arrow.fell >= 0.0:
			continue
		var landed: bool = _course.clock > arrow.when + FLIGHT
		if landed and arrow.shape.disabled and not _near_ball(Vector2(arrow.body.position.x, arrow.body.position.z)):
			arrow.shape.disabled = false
		if not landed:
			continue
		for ball in balls:
			var speed := ball.linear_velocity.length()
			var by := to_local(ball.global_position) - (arrow.body as Node3D).position
			# Fast enough to get there before the next step.
			if speed < 1.0 or by.y > TALL or Vector2(by.x, by.z).length() > 0.4 + speed * 0.02:
				continue
			var way := (global_basis.inverse() * ball.linear_velocity).slide(Vector3.UP).normalized()
			var beside := Vector3(by.x, 0, by.z).slide(way)
			if by.dot(way) > 0.0 or beside.length() > TOUCH:
				continue
			if speed < _snaps:
				if _course.clock - float(arrow.shook) > 0.4:
					_course.announce(self, &"wobble", [i, way])
				continue
			var square := sqrt(1.0 - (beside / TOUCH).length_squared())
			var off := beside / TOUCH - way * square
			var going := (global_basis.inverse() * ball.linear_velocity + off * speed * square * SPRING) * KEEPS
			ball.linear_velocity = global_basis * going
			ball.angular_velocity = ball.up.cross(ball.linear_velocity) / Ball.RADIUS
			ball._last_velocity = ball.linear_velocity
			ball._last_spin = ball.angular_velocity
			_course.announce(self, &"flatten", [i, way])
			break


func _near_ball(at: Vector2) -> bool:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var by := to_local(ball.global_position)
		if Vector2(by.x, by.z).distance_to(at) < 0.9:
			return true
	return false


func _process(_delta: float) -> void:
	for i in _arrows.size():
		var arrow := _arrows[i]
		if arrow.done:
			continue
		var home: Vector3 = arrow.body.position
		var stuck := Basis(Vector3.BACK, arrow.lean) * Basis(Vector3.RIGHT, 0.3)
		var place := Transform3D(stuck, home + stuck.y * TALL * 0.42)
		var flown: float = (_course.clock - arrow.when) / FLIGHT
		if flown < 0.0:
			continue
		if arrow.fell >= 0.0:
			var part: float = clampf((_course.clock - arrow.fell) / 0.25, 0.0, 1.0)
			var axis := Vector3.UP.cross(arrow.way).normalized()
			var down := Basis(axis, part * 1.45) if axis.is_normalized() else Basis()
			place = Transform3D(down, home + down.y * TALL * 0.5 + Vector3.UP * 0.05)
			arrow.done = part >= 1.0
		elif flown < 1.0:
			var top := _archers.distance_to(home) * 0.3
			var spot := func(t: float) -> Vector3: return _archers.lerp(home, t) + Vector3.UP * top * 4.0 * t * (1.0 - t)
			var here: Vector3 = spot.call(flown)
			var back: Vector3 = (spot.call(flown - 0.02) - here).normalized()
			place = Transform3D(Basis(Quaternion(Vector3.UP, back)), here + back * TALL * 0.5)
		else:
			var since: float = (_course.clock - arrow.shook) / WOBBLE
			if since < 1.0:
				var shake := 0.3 * (1.0 - since) * sin(since * 34.0)
				var bent := Basis(Vector3.UP.cross(arrow.way).normalized(), shake) * stuck
				place = Transform3D(bent, home + bent.y * TALL * 0.42)
			else:
				arrow.done = true
		_drawn.shaft.multimesh.set_instance_transform(i, place)
		for tail: String in ["feather", "other"]:
			_drawn[tail].multimesh.set_instance_transform(i, place * Transform3D(Basis(), Vector3.UP * TALL * 0.42))
