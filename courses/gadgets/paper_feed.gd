extends Node3D
## The rollers that pull paper in. A ball that gets between them is shot out of the other
## side and lands at `to`, [x, y, z] in the course, after `seconds` in the air. They always
## throw the same way, so getting in is the hard part. Balls go in along the piece's own
## negative z. `size` is how wide, high and long the opening is.

const SPIN := 14.0

var _course: Course
var _to := Vector3.ZERO
var _seconds := 1.8
var _area: Area3D
var _low := Node3D.new()
var _top := Node3D.new()
var _busy := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_to = Piece.to_vector(piece.data.get("to"), Vector3.ZERO)
	_seconds = piece.number("seconds", _seconds)
	var size := piece.size(Vector3(2.8, 1.6, 2.4))
	_area = Build.area(self, Vector3.UP * size.y / 2.0, Build.box_shape(size))
	var dark := Build.material(Color("24384f"))
	for side: float in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.position = Vector3(side * (size.x / 2.0 + 0.3), (size.y + 1.2) / 2.0, 0)
		add_child(body)
		var box := Vector3(0.6, size.y + 1.2, size.z)
		Build.collision(body, Build.box_shape(box))
		Build.mesh(body, Build.box_mesh(box), Vector3.ZERO, Build.material(piece.color("fff1d0")))
	for each: Array in [[_low, -0.3], [_top, size.y + 0.6]]:
		var roller: Node3D = each[0]
		roller.position.y = each[1]
		add_child(roller)
		var tube := Build.mesh(roller, Build.cylinder_mesh(0.55, size.x), Vector3.ZERO, dark)
		tube.rotation.z = PI / 2.0
		for i in 4:
			var turn := TAU * i / 4.0
			Build.mesh(roller, Build.box_mesh(Vector3(size.x, 0.12, 0.2)), Vector3(0, sin(turn), cos(turn)) * 0.54, Build.material(Color("e8744f")))


func _physics_process(delta: float) -> void:
	_low.rotate_x(-SPIN * delta)
	_top.rotate_x(SPIN * delta)
	for id: int in _busy.keys():
		_busy[id] -= delta
		if _busy[id] <= 0.0:
			_busy.erase(id)
	for body in _area.get_overlapping_bodies():
		var ball := body as Ball
		if ball and not ball.held and not _busy.has(ball.get_instance_id()):
			_busy[ball.get_instance_id()] = 0.5
			toss(ball, _to, _seconds)
			_course.announce(self, &"whirr", [ball.global_position])


func whirr(at: Vector3) -> void:
	_course.whoosh.emit(at)


## Throws a ball so that it comes down at `to` after `seconds`.
static func toss(ball: Ball, to: Vector3, seconds: float) -> void:
	var way := to - ball.global_position
	ball.linear_velocity = way / seconds + Vector3.UP * Tuning.value("gravity") * seconds / 2.0
	ball.angular_velocity = Vector3.ZERO
	ball.unsettle()
