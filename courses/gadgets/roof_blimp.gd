extends Node3D
## A blimp that floats about over the city, only to look at. In some games, a `low` share of
## them, it comes down now and then until its back is level with the piece, for a third of
## every `period` seconds. Land on it then and it takes you to `to`, slowly.

var _course: Course
var _period := 60.0
var _low := false
var _to := Vector3.ZERO
var _ship: Node3D
var _riders: Array[Dictionary] = []
var _done := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 60.0)
	_low = _course.happens(piece.id + "-low", piece.number("low", 0.15))
	var to: Array = piece.data.get("to", [0, 0, 0])
	_to = Vector3(to[0], to[1], to[2])
	_ship = Node3D.new()
	add_child(_ship)
	var hull := Build.mesh(_ship, Build.sphere_mesh(3.6, 28), Vector3.DOWN * 3.6, Build.material(Color("7a3ad0"), 0.35))
	hull.scale = Vector3(1.3, 1, 2.2)
	Build.mesh(_ship, Build.box_mesh(Vector3(2, 1.2, 4)), Vector3.DOWN * 7.6, Build.material(Color("2fd8ff"), 0.4))
	for side: float in [-1.0, 1.0]:
		var word := Label3D.new()
		word.text = "YOU ARE HERE"
		word.font_size = 120
		word.pixel_size = 0.014
		word.modulate = Color("ffd21f")
		word.double_sided = false
		word.position = Vector3(side * 4.8, -3.4, 0)
		word.rotation.y = side * PI / 2.0
		_ship.add_child(word)
	_float()


func _float() -> void:
	var part := fposmod(_course.clock / _period, 1.0)
	# Away for a third, down for a third, and the rest coming and going.
	var near := smoothstep(0.35, 0.5, part) * (1.0 - smoothstep(0.85, 1.0, part)) if _low else 0.0
	_ship.position = Vector3(26, 20, -10).lerp(Vector3.ZERO, near) + Vector3(sin(_course.clock * 0.3), sin(_course.clock * 0.5) * 0.3, 0) * (1.0 - near * 0.9)


func _physics_process(_delta: float) -> void:
	_float()
	for rider in _riders.duplicate():
		if not is_instance_valid(rider.ball) or not rider.ball.held:
			_riders.erase(rider)
			continue
		var part := clampf((_course.clock - rider.since) / 7.0, 0.0, 1.0)
		var soft := smoothstep(0.0, 1.0, part)
		rider.ball.global_position = (rider.from as Vector3).lerp(_to, soft) + Vector3.UP * sin(PI * soft) * 6.0
		if part >= 1.0:
			_riders.erase(rider)
			rider.ball.place(_to)
			rider.ball.launch(Vector3.DOWN)
	if not _low:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := _ship.to_local(ball.global_position)
		if ball.held or absf(at.x) > 3.5 or absf(at.z) > 6.0 or at.y > 0.6 or at.y < -2.5:
			continue
		ball.hold()
		_riders.append({"ball": ball, "from": ball.global_position, "since": _course.clock})
