extends "res://tests/tests.gd"
## Checks that walls fade when they hide the ball. This needs a real picture, so
## leave out --headless.
## Run: godot --fixed-fps 120 res://tests/see_through.tscn


## A ride that stays where the camera is.
class Bus extends Node:
	signal arrived
	var in_sight: Variant = null

	func leave(_camera: Camera3D) -> void:
		if in_sight:
			arrived.emit()


func _ready() -> void:
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	await _ticks(60)
	await _see_through()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


## A wall behind the ball fades, and the camera stays where you put it.
func _see_through() -> void:
	game.go_to_spot(0)
	await _put(Vector3(80, 0.3, 40))
	game.camera.orbit = 0.0
	game.camera.pitch = 22.0
	game.camera.distance = 8.0
	await _ticks(60)
	var away := game.camera.global_position.distance_to(game.ball.global_position)
	_check("nothing fades in the open", game.peek._faded.is_empty())
	var wall := game.course.add_piece({"id": "screen", "type": "box", "at": [80, 2.5, 44], "size": [8, 5, 0.4], "color": "8d9490"})
	var shown: MeshInstance3D = wall.find_children("*", "MeshInstance3D", true, false)[0]
	var before := shown.material_override
	await _ticks(60)
	_check("a wall in front of the camera fades", game.peek._faded.has(shown) and game.peek._faded[shown].amount == 1.0 and shown.material_override != before)
	_check("the floor doesn't", game.peek._faded.size() == 1, game.peek._faded.size())
	_check("the camera stays back", absf(game.camera.global_position.distance_to(game.ball.global_position) - away) < 0.1)
	game.aim_yaw = 90.0
	await _ticks(90)
	_check("it is solid again once you look past it", game.peek._faded.is_empty() and shown.material_override == before)
	game.camera.pitch = -5.0
	await _ticks(60)
	_check("the camera stays above the ground", game.camera.global_position.y > 0.0, game.camera.global_position.y)
	var line := game._aim_line.global_transform
	game.slider = 1.0
	await _ticks(5)
	_check("power doesn't change the line", game._aim_line.global_transform.is_equal_approx(line))
	game.slider = 0.0
	game.camera.pitch = 22.0
	game.aim_yaw = 0.0
	game.start_tour()
	await _ticks(30)
	_check("nothing fades while a tour looks elsewhere", game.peek._faded.is_empty())
	game.tour._now = game.tour._shots.size()
	game.tour._time = 0.0
	await _ticks(int(Tour.LANDING_TIME * 100))
	_check("the wall fades as a tour comes down to the ball", game.tour.active and game.peek._faded.has(shown))
	await _ticks(60)
	_check("and stays that way", not game.tour.active and game.peek._faded.has(shown))
	var bus := Bus.new()
	game.course.add_child(bus)
	game.set_off(bus, "", "", func() -> void: pass)
	await _ticks(60)
	_check("nothing fades during a ride", game.peek._faded.is_empty())
	bus.in_sight = game.ball.global_position
	await _ticks(60)
	_check("until it says what has to be in sight", game.peek._faded.has(shown))
	game.ride.stop(game.camera)
	bus.free()
	game.aim_yaw = 0.0
	await _ticks(60)
	_check("no earth where there are no rooms", game.peek._earthed == 0.0)
	game.course.data["rooms"] = [[70, -1, 30, 20, 8, 13.8]]
	await _ticks(60)
	_check("there is earth behind the wall of a room", game.peek._earthed == 1.0 and game.peek._earth.visible)
	game.aim_yaw = 180.0
	await _ticks(90)
	_check("and none when the camera is in the room", game.peek._earthed == 0.0 and not game.peek._earth.visible)
	game.aim_yaw = 0.0
	game.course.data.erase("rooms")
	game.course.remove_piece("screen")
	var line_of_houses := func(at: Vector3) -> bool: return at.z > 44.5 and at.y < 9.0
	game.course.buildings.append(line_of_houses)
	await _ticks(120)
	var eye := game.camera.global_position
	_check("the camera comes closer rather than go into a house", not line_of_houses.call(eye) and eye.distance_to(game.ball.global_position) > 2.5, eye)
	game.course.buildings.clear()
	game.course.buildings.append(func(at: Vector3) -> bool: return at.z > 41.5 and at.y < 9.0)
	await _ticks(120)
	_check("but not on top of the ball", absf(game.camera.global_position.distance_to(game.ball.global_position) - away) < 0.3, game.camera.global_position)
	game.course.buildings.clear()
