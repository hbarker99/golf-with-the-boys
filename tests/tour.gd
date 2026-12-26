extends "res://tests/menu.gd"
## Checks the look round a course before you play it.
## Run: godot --headless --fixed-fps 120 res://tests/tour.tscn -- --courses=/tmp/golf-tour/courses
## To see the real courses instead, name them in SHOW and give a folder in PICTURES.
## It saves nine stills of each tour: SHOW=dungeon,switchbacks, without --headless.


func _ready() -> void:
	var folder := ""
	for each in OS.get_cmdline_user_args():
		if each.begins_with("--courses="):
			folder = each.trim_prefix("--courses=")
	if folder.is_empty():
		print("Pass a scratch folder with -- --courses=/some/folder")
		get_tree().quit(1)
		return
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	if OS.has_environment("SHOW"):
		add_child(game)
		await _ticks(10)
		game.menu._hide()
		for course_name in OS.get_environment("SHOW").split(","):
			await _stills(course_name)
		get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute(folder)
	DirAccess.make_dir_recursive_absolute(folder.path_join("../notes"))
	for old in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(old))
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	_course(folder, "plain", null)
	_course(folder, "own", [
		{"path": [[0, 9, 9], [5, 9, 9], [9, 9, 0]], "look": [0, 0, 0], "seconds": 1},
		{"path": [[3, 4, 5]], "look": [[0, 0, 0], [0, 0, -14]], "seconds": 0.5}])
	_course(folder, "broken", ["nonsense", {"path": [], "look": [0, 0, 0]}])
	_save(folder.path_join("../notes/open.txt"), "plain")
	add_child(game)
	await _ticks(60)
	await _picking()
	await _whole_tour()
	await _in_a_round()
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _course(folder: String, title: String, shots: Variant) -> void:
	var data := {
		"name": title, "lost_below": -8, "clubs": ["putter"],
		"spots": [["Tee", [0, 0.3, 0], 0]],
		"pieces": [
			{"id": "floor", "type": "box", "at": [0, -1, 5], "size": [30, 2, 30], "color": "8d9490"},
			{"id": "green", "type": "green", "at": [0, -0.5, -14], "size": [30, 0.5, 8], "cup": [0, 0]}]}
	if shots:
		data.tour = shots
	_save(folder.path_join(title + ".json"), JSON.stringify(data))


func _picking() -> void:
	_check("nothing plays behind the menu", game.menu.active and not game.tour.active)
	game.menu._hide()
	game.menu.course_picked.emit("plain")
	await _ticks(60)
	_check("picking a course starts the tour", game.tour.active and game.tour.current)
	_check("the usual screen is out of the way", not game.hud.visible)
	_check("a course without shots still gets some", game.tour._shots.size() == 2)
	game.slider = 0.5
	await _key(KEY_SPACE)
	await _ticks(5)
	_check("a button skips it", not game.tour.active and game.camera.current and game.hud.visible)
	_check("skipping doesn't hit the ball", game.state == Sandbox.State.AIMING and game.shots == 0)
	await _ticks(120)
	game.slider = 0.5
	await _key(KEY_SPACE)
	_check("the next press does", game.shots == 1, "%d, settled %s" % [game.shots, game.ball.settled])
	game._open_course("broken")
	game.start_tour()
	_check("shots that make no sense are passed over", game.tour.active and game.tour._shots.size() == 2)
	game.open_menu()
	_check("the menu ends it", not game.tour.active and game.camera.current)
	game.menu._hide()


func _whole_tour() -> void:
	game._pick_course("own")
	await _ticks(10)
	_check("a course can bring its own shots", game.tour._shots.size() == 2 and is_equal_approx(game.tour.length(), 1.5 + Tour.LANDING_TIME))
	var ticks := 10
	var last := game.tour.global_position
	while game.tour.active and ticks < 2000:
		last = game.tour.global_position
		await _ticks(1)
		ticks += 1
	_check("it ends by itself, on time", absf(ticks / 120.0 - game.tour.length()) < 0.2, str(ticks / 120.0))
	_check("it ends right where the usual camera is", last.distance_to(game.camera.global_position) < 0.1, str(last.distance_to(game.camera.global_position)))


func _in_a_round() -> void:
	var names: Array[String] = ["Ann", "Bob"]
	game.start_round({"players": 2, "names": names, "holes": ["plain", "own"], "clock": true, "bump": true})
	await _ticks(60)
	_check("it plays before the first hole", game.tour.active and game.state == Sandbox.State.PASSING)
	_check("and says which hole it is", game.tour._screen._small.text == "Hole 1 of 2", game.tour._screen._small.text)
	_check("with the clock stopped", not game.thinking() and game.time_left() == Sandbox.THINKING_TIME)
	await _key(KEY_SPACE)
	_check("skipping leaves the first player to say they're ready", not game.tour.active and game.state == Sandbox.State.PASSING)
	await _key(KEY_SPACE)
	_check("who then gets their go", game.state == Sandbox.State.AIMING)
	game.slider = 0.1
	await _ticks(60)
	await _key(KEY_SPACE)
	var ticks := 0
	while game.state != Sandbox.State.PASSING and ticks < 3000:
		await _ticks(1)
		ticks += 1
	_check("the second player doesn't get it again", game.state == Sandbox.State.PASSING and not game.tour.active)
	game.game_round.next_hole()
	await _ticks(60)
	_check("the next hole has its own", game.tour.active and game.tour._screen._small.text == "Hole 2 of 2")


func _stills(course_name: String) -> void:
	var tour := game.tour
	game._pick_course(course_name)
	await _ticks(20)
	print("%s: %.1f seconds, %d shots" % [course_name, tour.length(), tour._shots.size() + 1])
	for i in 9:
		var left := tour.length() * (i + 0.5) / 9.0
		tour._now = 0
		while tour._now < tour._shots.size() and left >= tour._shots[tour._now].seconds:
			left -= tour._shots[tour._now].seconds
			tour._now += 1
		tour._time = left
		tour._move()
		await _picture("tour-%s-%d" % [course_name, i + 1])
	tour.stop()
