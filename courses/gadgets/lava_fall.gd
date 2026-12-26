extends Node3D
## A curtain of lava that comes down across the road, stops, and comes down again.
## Drips fall for a second before it starts. `at` is the floor in the middle of it, and
## it hangs across its own x. `size` is how wide, high and thick it is, `period` how long
## the whole thing takes, `gone` how much of that it is away for, and `offset` is where
## in it the fall starts, all in seconds.

const WARN := 1.0

var _course: Course
var _period := 7.0
var _gone := 3.0
var _time := 0.0
var _area: Area3D
var _sheet: Node3D
var _drips: Array[Node3D] = []
var _high := 14.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 7.0)
	_gone = piece.number("gone", 3.0)
	_time = piece.number("offset", 0.0)
	var size := piece.size(Vector3(12, 14, 1.4))
	_high = size.y
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	# The ledge it runs off, and the crack it runs into.
	bones.box(self, Vector3(0, size.y + 0.6, 0), Vector3(size.x + 1.5, 1.2, size.z + 1.6), Color("5d4152"), "rock")
	bones.box(self, Vector3(0, 0.015, 0), Vector3(size.x, 0.03, size.z), Color("ff9a30"), "glow")
	_sheet = Node3D.new()
	_sheet.position.y = size.y
	add_child(_sheet)
	bones.box(_sheet, Vector3(0, -size.y / 2.0, 0), Vector3(size.x, size.y, size.z * 0.6), Color.WHITE, "streaks")
	for i in 9:
		var drip: Node3D = bones.ball(self, Vector3.ZERO, 0.22, Color("ffb040"), "glow", Vector3(1, 1.8, 1))
		drip.position.x = (i - 4) * size.x / 9.5
		_drips.append(drip)
	_area = Build.area(self, Vector3(0, size.y / 2.0, 0), Build.box_shape(Vector3(size.x, size.y, size.z * 0.6)))


## From 0 to 1, how far down it is.
func _physics_process(delta: float) -> void:
	_time += delta
	var part := fposmod(_time, _period)
	# Away first, then coming down.
	var on := part >= _gone
	var falls := clampf((part - _gone) / 0.35, 0.0, 1.0)
	var ends := clampf((_period - part) / 0.35, 0.0, 1.0)
	_sheet.visible = on
	_sheet.scale.y = maxf(0.01, falls)
	# Its top end runs down last.
	_sheet.position.y = _high * ends if part > _period - 0.35 else _high
	if part > _period - 0.35:
		_sheet.scale.y = maxf(0.01, ends)
	for i in _drips.size():
		_drips[i].visible = not on and part > _gone - WARN
		_drips[i].position.y = _high * (1.0 - fposmod(part * 1.6 + i * 0.37, 1.0))
	# A ball that is lying there gets washed on up the road before it starts.
	if not on and part > _gone - WARN:
		for body in _area.get_overlapping_bodies():
			if Hazards.is_ball(body) and body is Ball and not body.held and body.linear_velocity.length() < 0.5:
				body.unsettle()
				body.launch(-global_basis.z * 5.5)
	if falls < 1.0 or ends < 1.0:
		return
	for body in _area.get_overlapping_bodies():
		if Hazards.is_ball(body):
			_course.burned.emit(body)
