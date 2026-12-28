extends Node3D
## Somebody's shoe, with the leg going up out of sight. The heel stands at the piece's own
## place and the toes point along its negative z. `size` is how wide, high and long it is.
##
## `does` is "still", "tap" or "kick". A tapping foot lifts its toes for a while, taps twice
## and rests: go under while they are up. It squirts out whatever it lands on. A kicking foot
## swings along its own negative z every so often, and sends a ball `kick` metres a second
## towards `aim`, [x, z] in the course, rising at `lift`. `period` is in seconds and `offset`,
## 0 to 1, how far through it starts.

const UP := deg_to_rad(21.0)
## Parts of the tapping foot's period: toes up, then two taps, then flat.
const LIFTED := 0.46
const TAPS := 0.2
const SWING := 0.09

var _course: Course
var _size := Vector3(3.3, 3.6, 9.6)
var _does := "still"
var _period := 3.4
var _offset := 0.0
var _kick := 16.0
var _lift := 3.0
var _aim := Vector3.ZERO
var _foot := AnimatableBody3D.new()
var _under: Area3D
var _was := 0.0
var _squashed := -1.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_course.rewound.connect(func() -> void: _was = 0.0)
	_size = piece.size(_size)
	_does = str(piece.data.get("does", "still"))
	_period = piece.number("period", _period)
	_offset = piece.number("offset", 0.0)
	_kick = piece.number("kick", _kick)
	_lift = piece.number("lift", _lift)
	var to: Array = piece.data.get("aim", [0, 0])
	_aim = Vector3(to[0], 0, to[1])
	_foot.sync_to_physics = false
	add_child(_foot)
	# Upright sides all the way round, so that nothing rides up on to it.
	var points := PackedVector3Array()
	for each: Vector3 in [Vector3(0.36, 0.0, 0), Vector3(0.44, -0.09, 0), Vector3(0.44, -0.3, 0), Vector3(0.5, -0.65, 0), Vector3(0.46, -0.86, 0), Vector3(0.28, -0.98, 0)]:
		for side: float in [-1.0, 1.0]:
			points.append(Vector3(each.x * side * _size.x, 0.02, each.y * _size.z))
			points.append(Vector3(each.x * side * _size.x, _size.y * (1.0 if each.y > -0.4 else 0.62), each.y * _size.z))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(_foot, shape)
	var leather := Build.material(piece.color("7a3d22"))
	Build.mesh(_foot, Build.box_mesh(Vector3(_size.x * 0.88, _size.y, _size.z * 0.42)), Vector3(0, _size.y / 2.0, -_size.z * 0.21), leather)
	Build.mesh(_foot, Build.box_mesh(Vector3(_size.x * 0.94, _size.y * 0.62, _size.z * 0.54)), Vector3(0, _size.y * 0.31, -_size.z * 0.69), leather)
	Build.mesh(_foot, Build.box_mesh(Vector3(_size.x * 1.04, 0.36, _size.z * 1.02)), Vector3(0, 0.2, -_size.z * 0.49), Build.material(Color("24272d")))
	var leg := Build.cylinder_mesh(1.7, 17.0, 2.3)
	Build.mesh(self if _does == "tap" else _foot, leg, Vector3(0, _size.y + 9.6, -_size.z * 0.2), Build.material(Color(str(piece.data.get("trousers", "3a5f8f")))))
	Build.mesh(_foot, Build.cylinder_mesh(1.25, 2.4), Vector3(0, _size.y + 0.9, -_size.z * 0.2), Build.material(Color(str(piece.data.get("sock", "e2412f")))))
	_under = Build.area(self, Vector3(0, 0.5, -_size.z * 0.62), Build.box_shape(Vector3(_size.x * 0.9, 1.0, _size.z * 0.7)))


func _physics_process(_delta: float) -> void:
	if _does == "tap":
		_tap()
	elif _does == "kick":
		_swing()


func _tap() -> void:
	var now := fposmod(_course.clock / _period + _offset, 1.0)
	var high := 0.0
	if now < LIFTED:
		high = smoothstep(0.0, 0.07, now)
	elif now < LIFTED + TAPS:
		high = 0.42 * absf(cos((now - LIFTED) / TAPS * PI * 1.5)) if now > LIFTED + 0.02 else 1.0 - (now - LIFTED) / 0.02 * 0.6
	_foot.rotation.x = UP * high
	# Not twice for the same tap, when the clock has gone back a moment.
	if high < 0.4 and _was >= 0.4 and _course.clock > _squashed + 0.1:
		_squashed = _course.clock
		_squash()
	_was = high


## Down it comes. Whatever is under the toes shoots out in front of them.
func _squash() -> void:
	for body in _under.get_overlapping_bodies():
		var ball := body as Ball
		if ball and not ball.held:
			var way := (-global_basis.z + global_basis.x * signf(to_local(ball.global_position).x) * 0.5).normalized()
			ball.global_position += way * 0.4
			_send(ball, way * 9.0 + Vector3.UP * 1.5)


func _swing() -> void:
	var now := fposmod(_course.clock / _period + _offset, 1.0)
	# Back slowly, then through.
	var before := now - (1.0 - SWING * 2.0)
	var along := 0.0
	if before >= 0.0 and before < SWING:
		along = lerpf(-0.35, 1.0, before / SWING)
	elif before >= SWING:
		along = lerpf(1.0, 0.0, smoothstep(0.0, 1.0, (before - SWING) / SWING))
	elif before > -0.3:
		along = -0.35 * smoothstep(0.0, 0.25, before + 0.3)
	_foot.position = Vector3(0, 0.5 * maxf(0.0, along) + 0.5 * maxf(0.0, -along), -along * _size.z * 0.42)
	_foot.rotation.x = 0.4 * along
	if before < 0.0 or before >= SWING:
		return
	for body in _under.get_overlapping_bodies() + _course.get_tree().get_nodes_in_group("balls"):
		var ball := body as Ball
		if ball == null or ball.held or ball.global_position.y > _size.y:
			continue
		var at := _foot.to_local(ball.global_position)
		if absf(at.x) < _size.x * 0.75 and at.z < -_size.z * 0.5 and at.z > -_size.z * 1.12:
			var way := (_aim - ball.global_position).slide(Vector3.UP).normalized()
			_send(ball, way * _kick + Vector3.UP * _lift)


func _send(ball: Ball, speed: Vector3) -> void:
	ball.linear_velocity = speed
	ball.angular_velocity = Vector3.UP.cross(speed.slide(Vector3.UP)) / Ball.RADIUS
	ball.unsettle()
	_course.announce(self, &"thump", [ball.global_position])


func thump(at: Vector3) -> void:
	_course.whoosh.emit(at)
