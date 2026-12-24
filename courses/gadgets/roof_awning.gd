extends Node3D
## A shop awning far below a gap. Land on it and, in a `chance_up` share of the times, it
## throws you back up to `to`, a point in the course. Otherwise you slide off it. `size` is
## how wide and how deep it is.

var _course: Course
var _to := Vector3.ZERO
var _up := 0.6
var _cloth: Node3D
var _hit := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_up = piece.number("chance_up", 0.6)
	var to: Array = piece.data.get("to", [0, 0, 0])
	_to = Vector3(to[0], to[1], to[2])
	var size := piece.size(Vector3(8, 0.3, 6))
	_cloth = Node3D.new()
	add_child(_cloth)
	for i in 6:
		var wide := size.x / 6.0
		Build.mesh(_cloth, Build.box_mesh(Vector3(wide, 0.25, size.z)), Vector3((i - 2.5) * wide, 0, 0), Build.material(piece.color("ff4fa0") if i % 2 else Color("f2eaff"), 0.35))
	var area := Build.area(self, Vector3.UP * 0.2, Build.box_shape(Vector3(size.x, 1.2, size.z)))
	area.body_entered.connect(_on_land)


func _on_land(body: Node3D) -> void:
	if not body is Ball or body.held or Engine.get_physics_frames() < int(_hit.get(body, 0)):
		return
	_hit[body] = Engine.get_physics_frames() + 60
	_course.announce(self, &"sag", [])
	var ball: Ball = body
	if _course.dice.randf() < _up:
		var time := 2.2
		ball.launch((_to - ball.global_position) / time + Vector3.UP * Tuning.value("gravity") * time / 2.0)
	else:
		ball.launch(Vector3(_course.dice.randf_range(-4.0, 4.0), 5.0, _course.dice.randf_range(-4.0, 4.0)))


func sag() -> void:
	var tween := create_tween()
	tween.tween_property(_cloth, "position:y", -0.9, 0.08)
	tween.tween_property(_cloth, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
