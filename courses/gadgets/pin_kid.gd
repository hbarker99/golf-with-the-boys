extends Node3D
## The kid who is playing the table. Only to look at: a big face over the near end and a
## hand on each side, whose fingers press whenever a flipper named in `left` or `right`
## goes. `wide` is how far apart the hands are.
##
## In some games, a `tilt` share of them, the kid loses patience and shoves the table once:
## every ball on it slides sideways.

const SKIN := Color("e79aa8")
const PULL := 9.0

var _course: Course
var _hands: Array[Node3D] = []
var _flippers := ["", ""]
var _head: Node3D
var _time := 0.0
var _tilt_at := -1.0
var _way := 1.0
var _sign: Label3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_flippers = [str(piece.data.get("left", "")), str(piece.data.get("right", ""))]
	var wide := piece.number("wide", 46.0)
	if _course.happens(piece.id + "-tilt", piece.number("tilt", 0.12)):
		_tilt_at = _course.dice.randf_range(30.0, 150.0)
		_way = 1.0 if _course.dice.randf() < 0.5 else -1.0
	var back := piece.number("back", 0.0)
	var skin := Build.material(SKIN)
	var sleeve := Build.material(Color("3a6cff"))
	for side: float in [-1.0, 1.0]:
		var hand := Node3D.new()
		hand.position = Vector3(side * wide / 2.0, 0, 0)
		add_child(hand)
		var palm := Build.mesh(hand, Build.sphere_mesh(4.0, 20), Vector3(side * 3.6, -1.6, 0), skin)
		palm.scale = Vector3(0.8, 0.7, 1.15)
		var arm := Build.mesh(hand, Build.cylinder_mesh(2.6, 26.0 + back), Vector3(side * 5.0, -5.0 - back * 0.15, 16.0 + back / 2.0), sleeve)
		arm.rotation_degrees = Vector3(72, side * 6.0, 0)
		var fingers := Node3D.new()
		hand.add_child(fingers)
		for i in 4:
			var finger := CapsuleMesh.new()
			finger.radius = 0.95
			finger.height = 6.4
			var made := Build.mesh(fingers, finger, Vector3(side * 1.0, 1.0, -3.4 + i * 2.1), skin)
			made.rotation_degrees.z = side * -62.0
		_hands.append(fingers)
	_head = Node3D.new()
	_head.position = Vector3(0, 15, 40 + back)
	add_child(_head)
	Build.mesh(_head, Build.sphere_mesh(9.0, 28), Vector3.ZERO, skin)
	var hair := Build.mesh(_head, Build.sphere_mesh(9.3, 28), Vector3(0, 1.6, 1.6), Build.material(Color("5a2f1c")))
	hair.scale = Vector3(1.0, 0.95, 0.95)
	var chest := Build.mesh(self, Build.sphere_mesh(17.0, 24), Vector3(0, -8, 46 + back), sleeve)
	chest.scale = Vector3(1.1, 0.9, 0.6)
	for side: float in [-1.0, 1.0]:
		Build.mesh(_head, Build.sphere_mesh(1.7, 16), Vector3(side * 3.2, 0.2, -7.9), Build.material(Color.WHITE))
		Build.mesh(_head, Build.sphere_mesh(0.85, 12), Vector3(side * 3.0, -0.4, -9.3), Build.material(Color("20202c")))
		Build.mesh(_head, Build.sphere_mesh(1.5, 14), Vector3(side * 9.0, 0, 0), skin)
	Build.mesh(_head, Build.sphere_mesh(1.0, 14), Vector3(0, -1.6, -9.2), skin)
	# Tongue out, for concentration.
	Build.mesh(_head, Build.box_mesh(Vector3(3.6, 0.5, 0.5)), Vector3(0, -4.2, -8.0), Build.material(Color("7a2436")))
	Build.mesh(_head, Build.box_mesh(Vector3(1.3, 1.3, 0.5)), Vector3(1.0, -4.8, -8.2), Build.material(Color("ff6a8a")))
	_sign = Build.label(self, Vector3(0, 9, -60), "TILT", 500)
	_sign.modulate = Color("ff3b4a")
	_sign.visible = false


func _physics_process(delta: float) -> void:
	_time += delta
	_head.position.x = sin(_time * 0.7) * 1.6
	_head.rotation.z = sin(_time * 0.9) * 0.06
	for i in 2:
		var pressed := 0.0
		if _course.pieces.has(_flippers[i]):
			for part in _course.pieces[_flippers[i]].get_children():
				if "_swing" in part:
					pressed = maxf(pressed, float(part._swing))
		_hands[i].position.x = (1.0 if i == 0 else -1.0) * 0.7 * pressed
	if _tilt_at < 0.0:
		return
	var since := _time - _tilt_at
	_sign.visible = since > 0.0 and since < 3.0 and fmod(since, 0.5) < 0.35
	if since > 0.0 and since < 0.9:
		for ball: Ball in get_tree().get_nodes_in_group("balls"):
			if not ball.held:
				ball.unsettle()
				ball.linear_velocity += Vector3(_way, 0, 0) * PULL * delta * (1.0 + Tuning.value("roll") / PULL)
