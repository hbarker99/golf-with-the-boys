extends Node3D
## Lava that runs down the bank on the outside of the crater road, stops, and comes
## again. It drips for a second first. A normal putt rolls past under the end of it, but
## one that is going fast enough to ride up the bank has to get there at the right time.
##
## `at` is the middle of the road and its own negative z is up the road. `wide` is how
## much of the road it covers, and `low` how far round the bank it comes down, in degrees.
## `period` is how long the whole thing takes, `gone` how much of that it is away for,
## and `offset` is where in it the stream starts, all in seconds.
##
## The bank is the one in crater.gd.

const FROM := 2.5
const CURL := 7.0
const HIGH := 78.0
const STEPS := 9
const WARN := 1.0
const RUN := 0.5

var _course: Course
var _wide := 3.0
var _low := 26.0
var _period := 6.0
var _gone := 2.4
var _time := 0.0
var _parts: Array[Node3D] = []
var _drips: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_wide = piece.number("wide", 3.0)
	_low = piece.number("low", 26.0)
	_period = piece.number("period", 6.0)
	_gone = piece.number("gone", 2.4)
	_time = piece.number("offset", 0.0)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	var long := deg_to_rad(HIGH - _low) / STEPS * CURL * 1.12
	for i in STEPS:
		var angle := _angle(i)
		# The scorch mark stays, so you can always see where it comes down.
		bones.mesh(self, Build.box_mesh(Vector3(long, 0.04, _wide)), _on_bank(angle, 0.09), Color("2a141c"), "rock")
		var part: MeshInstance3D = bones.mesh(self, Build.box_mesh(Vector3(long, 0.3, _wide * (0.9 if i % 2 else 1.0))), _on_bank(angle, 0.14), Color.WHITE, "streaks")
		_parts.append(part)
	bones.mesh(self, Build.box_mesh(Vector3(0.5, 0.1, _wide + 0.4)), _on_bank(deg_to_rad(_low - 3.0), 0.03), Color("ff9a30"), "glow")
	bones.mesh(self, Build.box_mesh(Vector3(1.4, 1.6, _wide + 1.2)), _on_bank(deg_to_rad(HIGH + 5.0), -0.2), Color("5d4152"), "rock")
	for i in 5:
		_drips.append(bones.ball(self, Vector3.ZERO, 0.2, Color("ffb040"), "glow"))


func _angle(step: int) -> float:
	return deg_to_rad(lerpf(HIGH, _low, (step + 0.5) / STEPS))


## A place on the bank, `up` metres off it, lying flat against it.
func _on_bank(angle: float, up: float) -> Transform3D:
	var middle := Vector3(-FROM, CURL, 0)
	var out := Vector3(-sin(angle), -cos(angle), 0)
	return Transform3D(Basis(Vector3.BACK, -angle), middle + out * (CURL - up))


func _physics_process(delta: float) -> void:
	_time += delta
	var part := fposmod(_time, _period)
	# Away first, then running down, and at the end the top of it stops first.
	var front := clampf((part - _gone) / RUN, 0.0, 1.0)
	var back := clampf((part - _period + RUN) / RUN, 0.0, 1.0)
	for i in STEPS:
		_parts[i].visible = (i + 0.5) / STEPS < front and (i + 0.5) / STEPS >= back
	for i in _drips.size():
		_drips[i].visible = part < _gone and part > _gone - WARN
		var along := fposmod(part * 1.3 + i * 0.37, 1.0)
		_drips[i].position = _on_bank(deg_to_rad(lerpf(HIGH, _low, along)), 0.1).origin + Vector3.BACK * (i - 2) * _wide * 0.2
	if front <= 0.0:
		return
	var here := global_transform.affine_inverse()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := here * ball.global_position
		if ball.held or absf(at.z) > _wide / 2.0:
			continue
		var off := Vector2(-FROM - at.x, CURL - at.y)
		var angle := rad_to_deg(atan2(off.x, off.y))
		var down := (HIGH - angle) / (HIGH - _low)
		if off.length() > CURL - Ball.RADIUS - 0.5 and off.length() < CURL + 1.0 and down > back and down < front:
			_course.burned.emit(ball)
