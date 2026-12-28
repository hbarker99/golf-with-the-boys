extends Node3D
## In `odds` of games the power goes on one shot, somewhere from the second to the fourth.
## The room goes dark, apart from the ball, until somebody hits the next one.

var _course: Course
var _shot := -1
var _count := 0
var _counted := -9.0
var _still := {}
var _off := false
var _lights: Array = []
var _glow: OmniLight3D
var _who: Ball


func setup(piece: Piece) -> void:
	_course = piece.course
	if _course.happens(piece.id, piece.number("odds", 0.15)):
		_shot = _course.dice.randi_range(2, 4)
	_glow = OmniLight3D.new()
	_glow.omni_range = 9.0
	_glow.light_energy = 2.5
	_glow.light_color = Color("cfe4ff")
	_glow.visible = false
	add_child(_glow)


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var id := ball.get_instance_id()
		if not ball.held and _still.get(id, false) and ball.linear_velocity.length() > 0.5 and _course.clock > _counted + 1.0:
			_counted = _course.clock
			_count += 1
			if _count == _shot or _off:
				_who = ball
				_course.announce(self, &"power", [_count != _shot])
		_still[id] = ball.settled
	if _off and is_instance_valid(_who):
		_glow.global_position = _who.global_position + Vector3.UP * 1.2


func power(on: bool) -> void:
	if on != _off:
		return
	_off = not on
	_glow.visible = _off
	for screen: Node3D in get_tree().get_nodes_in_group("arcade_screens"):
		screen.visible = on
	if on:
		for each: Array in _lights:
			if is_instance_valid(each[0]):
				each[0].set(each[1], each[2])
		_lights.clear()
		return
	var air := get_world_3d().environment
	if air == null:
		for each: WorldEnvironment in get_tree().root.find_children("*", "WorldEnvironment", true, false):
			air = each.environment
	if air:
		_lights.append([air, "ambient_light_energy", air.ambient_light_energy])
		air.ambient_light_energy *= 0.06
	for sun: DirectionalLight3D in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_lights.append([sun, "light_energy", sun.light_energy])
		sun.light_energy *= 0.03


func _exit_tree() -> void:
	# The next course must not start in the dark.
	for each: Array in _lights:
		if is_instance_valid(each[0]):
			each[0].set(each[1], each[2])
	_lights.clear()
