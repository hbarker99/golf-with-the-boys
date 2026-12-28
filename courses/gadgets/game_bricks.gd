extends Node3D
## A wall of bricks, `count` along its x and `layers` deep, from its middle. A ball that
## comes at one faster than `need` metres a second goes straight through it, keeping `keep`
## of its speed, and the gap stays for the rest of the hole. `gold` lists stretches, as
## [from, to] in its own x, that never break.

var _course: Course
var _brick := Vector3(2, 1.6, 1)
var _count := 10
var _layers := 2
var _need := 9.0
var _keep := 0.3
var _bricks := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_brick = piece.size(_brick)
	_count = int(piece.number("count", 10))
	_layers = int(piece.number("layers", 2))
	_need = piece.number("need", 9.0)
	_keep = piece.number("keep", 0.3)
	var paints: Array = piece.data.get("colors", ["ff2d8a", "ff7a1a"])
	var looks: Array[Material] = []
	for paint: String in paints:
		looks.append(Build.material(Color(paint), 0.35))
	var gold := Build.material(Color("8a86a8"), 0.05)
	for i in _count:
		var x := (i + 0.5 - _count / 2.0) * _brick.x
		var hard := false
		for each: Array in piece.data.get("gold", []):
			hard = hard or (x > each[0] and x < each[1])
		for k in _layers:
			var body := StaticBody3D.new()
			body.collision_layer = Build.SOLID
			body.position = Vector3(x, _brick.y / 2.0, (k + 0.5 - _layers / 2.0) * _brick.z)
			add_child(body)
			# The solid part has no gaps, or the ball would catch on the edges.
			Build.collision(body, Build.box_shape(_brick))
			Build.mesh(body, Build.box_mesh(_brick - Vector3(0.12, 0.0, 0.1)), Vector3.ZERO, gold if hard else looks[(i + k) % looks.size()])
			if not hard:
				_bricks[Vector2i(i, k)] = body


func _physics_process(delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var at := to_local(ball.global_position)
		var speed := global_basis.inverse() * ball.linear_velocity
		var side := signf(speed.z)
		if absf(speed.z) < _need or at.y > _brick.y + Ball.RADIUS or at.y < 0.0:
			continue
		# Whatever it is about to reach in the next two steps.
		var ahead := at + speed * delta * 2.0 + Vector3(0, 0, side * Ball.RADIUS)
		var near := floori((at.z - side * Ball.RADIUS) / _brick.z + _layers / 2.0)
		var far := floori(ahead.z / _brick.z + _layers / 2.0)
		# On a join it takes both, or it would catch on the corner of the next one.
		var first := floori((ahead.x - Ball.RADIUS * 1.2) / _brick.x + _count / 2.0)
		var last := floori((ahead.x + Ball.RADIUS * 1.2) / _brick.x + _count / 2.0)
		for k in range(near, far + int(side), int(side)):
			var hit := false
			for i in range(first, last + 1):
				if not _bricks.has(Vector2i(i, k)):
					continue
				hit = true
				_course.announce(self, &"smash", [i, k, ball.linear_velocity])
			if hit:
				# Straight on, so it doesn't clip the bricks either side.
				ball.linear_velocity = global_basis * Vector3(speed.x * _keep * 0.6, 0.0, speed.z * _keep)
				break


func smash(i: int, k: int, way: Vector3) -> void:
	var body: StaticBody3D = _bricks.get(Vector2i(i, k))
	if body == null:
		return
	_bricks.erase(Vector2i(i, k))
	body.collision_layer = 0
	_course.boom.emit(body.global_position, false)
	var look: Material = (body.get_child(1) as MeshInstance3D).material_override
	(body.get_child(1) as Node3D).visible = false
	for n in 8:
		var bit := Build.mesh(body, Build.box_mesh(Vector3.ONE * 0.5), Vector3((n % 4 - 1.5) * 0.45, (n / 4 - 0.5) * 0.7, 0), look)
		var out := bit.position + way.normalized() * (1.5 + n % 3) + Vector3(sin(n * 2.4), 1.5, cos(n * 1.7)) * 1.4
		var tween := bit.create_tween().set_parallel()
		tween.tween_property(bit, "position", out, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(bit, "scale", Vector3.ONE * 0.01, 0.55)
	body.create_tween().tween_callback(body.queue_free).set_delay(0.7)
