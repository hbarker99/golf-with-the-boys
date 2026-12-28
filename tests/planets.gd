extends "res://tests/tests.gd"
## Checks gravity towards planets: rolling round one, resting on one that turns,
## orbits, the cup, and that the view and the aim go round with the ball.
## Run: godot --headless --fixed-fps 120 res://tests/planets.tscn -- --courses=/tmp/golf-planets/courses

const TOP := Vector3(0, 8.2, 0)


func _ready() -> void:
	var folder := ""
	for each in OS.get_cmdline_user_args():
		if each.begins_with("--courses="):
			folder = each.trim_prefix("--courses=")
	if folder.is_empty():
		print("Pass a scratch folder with -- --courses=/some/folder")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.make_dir_recursive_absolute(folder.path_join("../notes"))
	for old in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(old))
	_save(folder.path_join("planets.json"), JSON.stringify({
		"name": "Planets", "lost_below": -200, "clubs": ["putter"], "area": [-300, -300, 600, 600],
		"spots": [["Tee", [0, 8.2, 0], 0], ["Side", [108.2, 0, 0], 0], ["Underneath", [0, -108.2, 0], 0]],
		"pieces": [
			{"id": "still", "type": "planet", "at": [0, 0, 0], "radius": 8, "cup": [0, 0, 1]},
			{"id": "swaying", "type": "planet", "at": [100, 0, 0], "radius": 8, "sway": [0, 0, 1], "degrees": 90, "period": 20},
			{"id": "spinning", "type": "planet", "at": [0, -100, 0], "radius": 8, "spin": [0, 20, 0]},
			{"id": "airy", "type": "planet", "at": [-100, 0, 0], "radius": 10, "air": 0.3}]}))
	_save(folder.path_join("../notes/open.txt"), "planets")
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	await _ticks(60)
	await _resting()
	await _rolling_round()
	await _turning()
	await _orbits()
	await _in_the_cup()
	await _loose()
	await _going_back()
	await _tee_off()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _save(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _planet(id: String) -> Planet:
	return game.course.pieces[id].get_child(0)


func _above_ground(id: String) -> float:
	var planet := _planet(id)
	return game.ball.global_position.distance_to(planet.global_position) - planet.radius - Ball.RADIUS


func _resting() -> void:
	game.go_to_spot(0)
	await _ticks(200)
	_check("a ball rests on top", game.ball.settled and absf(_above_ground("still")) < 0.03, _above_ground("still"))
	for way: Vector3 in [Vector3.RIGHT, Vector3.DOWN, Vector3(1, -1, 1).normalized(), Vector3.FORWARD]:
		game.ball.place(way * 8.4)
		var at := game.ball.global_position
		await _ticks(200)
		_check("and at %s" % way.snappedf(0.1), game.ball.settled and absf(_above_ground("still")) < 0.03 and at.distance_to(game.ball.global_position) < 0.4, at.distance_to(game.ball.global_position))


func _rolling_round() -> void:
	game.go_to_spot(0)
	game.aim_yaw = 90.0
	await _ticks(120)
	# Under the speed at which it would take off.
	game.ball.launch(game.aim_direction() * 9.0, 9.0)
	game.state = Sandbox.State.ROLLING
	var highest := 0.0
	var turned := 0.0
	var before := game.ball.up
	var view := 1.0
	for i in 1200:
		await _ticks(1)
		highest = maxf(highest, _above_ground("still"))
		turned += before.angle_to(game.ball.up)
		before = game.ball.up
		if i == 120:
			view = game.camera.global_basis.y.dot(game.ball.up)
			var way := game.ball.linear_velocity.normalized()
			_check("the aim goes round with the ball", way.dot(game.aim_direction()) > 0.99, way.dot(game.aim_direction()))
			_check("and the camera is behind it", (-game.camera.global_basis.z).dot(way) > 0.6, (-game.camera.global_basis.z).dot(way))
		if game.ball.settled:
			break
	_check("a putt rolls on round the planet without leaving it", highest < 0.05 and turned > 1.5, [highest, turned])
	_check("the camera's up went with it", view > 0.8, view)
	_check("and it comes to rest", game.ball.settled)


func _turning() -> void:
	for each: Array in [[1, "swaying"], [2, "spinning"]]:
		game.go_to_spot(each[0])
		if each[1] == "spinning":
			game.ball.place(Vector3(0, -100, 0) + Vector3(1, 1, 0).normalized() * 8.2)
		await _ticks(240)
		var planet := _planet(each[1])
		var at := planet.to_local(game.ball.global_position)
		var aim := planet.global_basis.inverse() * game.aim_direction()
		var was := game.ball.global_position
		var rested := 0
		var ticks := 1500
		for i in ticks:
			await _ticks(1)
			rested += int(game.ball.settled)
		var slid := at.distance_to(planet.to_local(game.ball.global_position))
		_check("a resting ball is carried round on the %s one" % each[1], slid < 0.3 and was.distance_to(game.ball.global_position) > 2.0, slid)
		_check("and counts as settled", rested == ticks, rested)
		var turned := rad_to_deg(aim.angle_to(planet.global_basis.inverse() * game.aim_direction()))
		_check("and the aim turns with it", turned < 3.0, turned)
	game.slider = 0.5
	game.hit_ball()
	var speed := game.ball.linear_velocity.length()
	_check("a hit is as fast as the slider says", absf(speed - PowerCurve.speed(0.5, Tuning.value("putter_power"))) < 0.01, speed)


func _orbits() -> void:
	# Round orbit 4 m up, square to the other planets.
	game.ball.place(Vector3(0, 12, 0))
	await _ticks(1)
	game.ball.launch(Vector3(0, 0, -sqrt(12.0 * 64.0 / 12.0)))
	game.state = Sandbox.State.ROLLING
	game._time = 0.0
	var lowest := INF
	var highest := 0.0
	for i in 1200:
		await _ticks(1)
		lowest = minf(lowest, _above_ground("still"))
		highest = maxf(highest, _above_ground("still"))
	_check("a ball stays in orbit", lowest > 2.0 and highest < 6.0, [lowest, highest])
	game.course.data["lost_after"] = 11.0
	var shots := game.shots
	await _ticks(200)
	_check("but not for ever", game.state == Sandbox.State.AIMING and game.shots == shots + 1 and _above_ground("still") > -0.5, game.state)
	game.course.data.erase("lost_after")

	game.ball.place(Vector3(-100, 13, 0))
	await _ticks(1)
	game.ball.launch(Vector3(0, 0, -sqrt(12.0 * 100.0 / 13.0)))
	await _ticks(2400)
	_check("air brings it down", _above_ground("airy") < 0.05, _above_ground("airy"))


func _in_the_cup() -> void:
	for speed: float in [2.5, 9.0]:
		game.ball.place(Vector3(0, 8.0 * sin(0.25), 8.0 * cos(0.25)) * 1.022)
		await _ticks(150)
		game.state = Sandbox.State.AIMING
		var way := (Vector3(0, 0, 8) - game.ball.global_position).slide(game.ball.up).normalized()
		game.ball.launch(way * speed, speed)
		await _ticks(400)
		if speed < 5.0:
			_check("a gentle putt drops in the cup", game.state == Sandbox.State.HOLED, [game.state, game.ball.global_position])
		else:
			_check("a fast one runs over it", game.state != Sandbox.State.HOLED and absf(_above_ground("still")) < 0.05, [game.state, _above_ground("still")])


func _loose() -> void:
	var crate := game.course.add_piece({"id": "box", "type": "crate", "at": [12, 0, 0]})
	await _ticks(300)
	var body: Node3D = crate.find_children("*", "RigidBody3D", true, false)[0]
	_check("crates fall to it as well", body.global_position.length() < 9.5, body.global_position)
	game.course.remove_piece("box")


func _going_back() -> void:
	game.go_to_spot(0)
	game.ball.place(Vector3(8.2, 0, 0))
	game.state = Sandbox.State.AIMING
	game.aim_yaw = 40.0
	await _ticks(200)
	var aim := game.aim_direction()
	var at := game.ball.global_position
	game.slider = 1.0
	game.hit_ball()
	await _ticks(60)
	game._lost_ball(game.ball)
	await _ticks(100)
	_check("a lost ball goes back, facing the same way", at.distance_to(game.ball.global_position) < 0.2 and aim.dot(game.aim_direction()) > 0.999, aim.dot(game.aim_direction()))


func _tee_off() -> void:
	game.start_round({"names": ["A", "B", "C", "D"], "players": 4, "holes": ["planets"], "clock": false, "bump": true})
	await _ticks(300)
	var resting := 0
	for each in game.game_round.balls():
		resting += int(each.settled and absf(each.global_position.length() - 8.16) < 0.05)
	_check("four balls line up on the tee", resting == 4, resting)
