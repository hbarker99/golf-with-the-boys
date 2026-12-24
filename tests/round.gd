extends "res://tests/menu.gd"
## Sets up a round on the menu, then has robots play it to the end.
## Run: godot --headless --fixed-fps 120 res://tests/round.tscn -- --courses=/tmp/golf-round/courses
## Without --headless, and with a folder in PICTURES, it also saves pictures.

const CUP := Vector3(0, 0, -14)

## Who had each go on the hole, by number.
var turns: Array[int] = []
## What the game told the menus, and what it asked the score screen to do.
var records: Array[Dictionary] = []
var finals: Array[Dictionary] = []
var dressed: Array[Ball] = []
var cheers: Array[Dictionary] = []


class Scores:
	extends Node
	var calls: Array[String] = []

	func show_hole(_record: Dictionary) -> void:
		calls.append("hole")

	func show_final(_record: Dictionary) -> void:
		calls.append("final")

	func close() -> void:
		calls.append("close")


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
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	for each: Array in [["first", "First hole"], ["second", "Second hole"]]:
		_save(folder.path_join(each[0] + ".json"), JSON.stringify({
			"name": each[1], "lost_below": -8, "clubs": ["putter"],
			"spots": [["Tee", [0, 0.3, 0], 0]],
			"pieces": [
				{"id": "floor", "type": "box", "at": [0, -1, 5], "size": [30, 2, 30], "color": "8d9490"},
				{"id": "green", "type": "green", "at": [0, -0.5, -14], "size": [30, 0.5, 8], "cup": [0, 0]},
				{"id": "crate", "type": "crate", "at": [6, 0.6, -4]}]}))
	_save(folder.path_join("sandbox.json"), FileAccess.get_file_as_string("res://courses/sandbox.json"))
	_save(folder.path_join("../notes/open.txt"), "sandbox")
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.tour.on = false
	game.hole_finished.connect(func(record: Dictionary) -> void: records.append(record))
	game.round_finished.connect(func(record: Dictionary) -> void: finals.append(record))
	game.ball_made.connect(func(ball: Ball) -> void: dressed.append(ball))
	game.ball_holed.connect(func(look: Dictionary, _at: Vector3, _up: Vector3) -> void: cheers.append(look))
	await _ticks(60)
	seed(5)
	await _setting_up()
	await _turns()
	await _balls()
	await _clock()
	await _to_the_end()
	await _records()
	await _leaving()
	await _alone()
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _setting_up() -> void:
	game._open_course("sandbox")
	await _ticks(60)
	_check("a course opens for one player, with no clock", game.game_round == null and not game.has_clock() and game.state == Sandbox.State.AIMING)
	game.open_menu()
	_focus("Play a round")
	await _press(JOY_BUTTON_A)
	_check("the setup page opens", _chosen() == "Tee off", _chosen())
	await _press(JOY_BUTTON_B)
	_check("B goes back to the first page", game.menu.active and _has("Play a round"))
	_focus("Play a round")
	await _press(JOY_BUTTON_A)
	await _picture("setup")
	_check("courses for testing are left out", _has("First hole: on") and not _has("Sandbox: on") and not _has("Sandbox: off"))
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_LEFT)
	_check("left takes a player away", _chosen().contains("3 players"), _chosen())
	for i in 6:
		await _press(JOY_BUTTON_DPAD_LEFT)
	_check("and wraps round between 2 and 8", _chosen().contains("4 players"), _chosen())
	await _press(JOY_BUTTON_DPAD_LEFT)
	_focus("First hole: on")
	await _press(JOY_BUTTON_A)
	_focus("Second hole: on")
	await _press(JOY_BUTTON_A)
	_focus("Tee off")
	await _press(JOY_BUTTON_A)
	_check("a round needs a hole", game.menu.active and not game.menu._note.text.is_empty(), game.menu._note.text)
	_focus("Second hole: off")
	await _press(JOY_BUTTON_A)
	_focus("First hole: off")
	await _press(JOY_BUTTON_A)
	game.menu._options.names[0] = "Ann"
	game.menu._options.names[1] = "  "
	_focus("Tee off")
	await _press(JOY_BUTTON_A)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)


func _turns() -> void:
	var round_now := game.game_round
	_check("three players tee off, in menu order", round_now.players.size() == 3 and round_now.holes == ["first", "second"], round_now.holes)
	_check("a name left empty gets one", round_now.players[1].name == "Player 2" and round_now.players[0].name == "Ann")
	await _ticks(120)
	var apart := INF
	for one in round_now.balls():
		for other in round_now.balls():
			if one != other:
				apart = minf(apart, one.global_position.distance_to(other.global_position))
	_check("the balls sit next to each other", apart > 0.5 and apart < 1.5, apart)
	_check("nothing runs while the controller changes hands", round_now.current().name == "Ann" and not game.thinking() and game.thought == 0.0)
	await _picture("passing")
	await _press(JOY_BUTTON_A)
	await _ticks(60)
	_check("A takes the controller and doesn't hit", game.state == Sandbox.State.AIMING and game.shots == 0 and game.thinking())
	await _picture("aiming")
	await _hit(4.0, 20.0)
	_check("then it's the next player", round_now.current() == round_now.players[1] and game.shots == 0 and round_now.players[0].shots == 1)
	_check("everyone has their own thinking time", round_now.players[0].thought > 0.4 and game.thought == 0.0, round_now.players[0].thought)
	await _go_ahead()
	await _press(JOY_BUTTON_X)
	_check("no taking shots again", game.state == Sandbox.State.AIMING)


func _balls() -> void:
	var round_now := game.game_round
	var other := round_now.players[2]
	var mine := game.ball
	# Straight at somebody else's ball.
	mine.place(Vector3(-8, 0.2, 4))
	other.ball.place(Vector3(-8, 0.2, 0))
	other.rest = {"at": Vector3(-8, 0.2, 0), "up": Vector3.UP}
	await _until(func() -> bool: return game.thinking(), 3.0)
	await _hit(8.0, 0.0)
	var moved := other.ball.global_position.distance_to(Vector3(-8, 0.2, 0))
	_check("a ball can be knocked away", moved > 1.5, moved)
	_check("and that is explained on their go", round_now.current() == other and game.hud._toast.text.contains("moved"), game.hud._toast.text)
	await _picture("moved")
	_check("it costs nothing", other.shots == 0)

	round_now.players[0].ball.launch(Vector3(-30, 6, 0))
	await _until(func() -> bool: return round_now.players[0].ball.global_position.x < -16, 3.0)
	await _until(func() -> bool: return round_now.players[0].ball.global_position.x > -15.0, 6.0)
	await _until(func() -> bool: return round_now.players[0].ball.settled, 5.0)
	_check("losing a ball on somebody else's go is free", round_now.players[0].shots == 1 and round_now.current() == other
		and round_now.players[0].ball.global_position.distance_to(round_now.players[0].rest.at) < 1.0, game.hud._toast.text)

	await _go_ahead()
	game.ball.place(Vector3(-13, 0.2, 2))
	await _until(func() -> bool: return game.thinking(), 3.0)
	await _hit(30.0, 90.0)
	_check("losing it on your own go costs one and ends the go", other.shots == 2 and round_now.current() == round_now.players[0], other.shots)

	round_now.players[1].ball.place(CUP + Vector3.UP * 0.2)
	await _until(func() -> bool: return round_now.players[1].done, 3.0)
	_check("going in on somebody else's go counts", round_now.players[1].done and round_now.players[1].scores == [1] and round_now.current() == round_now.players[0], game.hud._toast.text)


func _clock() -> void:
	var round_now := game.game_round
	await _go_ahead()
	game.thought = Sandbox.THINKING_TIME
	game.panic = 0.2
	await _until(func() -> bool: return round_now.players[0].done, 3.0)
	_check("too slow means 15 more and out", round_now.players[0].scores == [16] and round_now.players[0].too_slow, round_now.players[0].scores)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 15.0)
	_check("the last one left plays on", round_now.current() == round_now.players[2])


func _to_the_end() -> void:
	var round_now := game.game_round
	await _play_hole()
	_check("then the scores come up", game.state == Sandbox.State.BOARD and game.hud._board.visible and not round_now._last_page)
	await _picture("board")
	await _press(JOY_BUTTON_A)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)
	_check("the next hole starts with the next player", round_now.hole == 1 and round_now.now == 1 and game.files.current == "second", round_now.now)
	_check("with everything fresh", round_now.balls().size() == 3 and game.shots == 0 and round_now.players[0].thought == 0.0)
	turns.clear()
	await _play_hole()
	var in_order := turns.slice(0, 3) == [1, 2, 0]
	_check("goes are taken in order", in_order, turns)
	_check("the final scores add up", round_now._last_page and round_now.players.all(func(each: Round.Player) -> bool: return each.scores.size() == 2 and each.total() == each.scores[0] + each.scores[1]))
	_check("best comes first", round_now.standings()[0].total() <= round_now.standings()[2].total())
	await _picture("results")
	await _press(JOY_BUTTON_A)
	await _ticks(10)
	_check("then back to the menu and to testing", game.menu.active and game.game_round == null and game.files.current == "sandbox", game.files.current)


func _records() -> void:
	_check("every hole is reported once, and the round once", records.size() == 2 and finals.size() == 1, [records.size(), finals.size()])
	var last: Dictionary = finals[0]
	var best: Dictionary = last.players[0]
	_check("with who won, on what", last.course == "second" and last.hole == 2 and last.holes == 2 and best.place == 1 and best.scores.size() == 2, last)
	_check("and it survives being saved", JSON.parse_string(JSON.stringify(last)).players[0].name == best.name)
	_check("somebody too slow is marked", records[0].players.any(func(each: Dictionary) -> bool: return each.too_slow and each.shots == 16))
	_check("a ball that times out gets no celebration", cheers.size() == 5, cheers.size())


## One player, dressed up, with another screen for the scores.
func _alone() -> void:
	records.clear()
	dressed.clear()
	cheers.clear()
	var screen := Scores.new()
	add_child(screen)
	game.score_screen = screen
	var look := {"color": "ff0000", "hat": "cone"}
	game.start_round({"names": ["Solo"], "players": 1, "holes": ["first", "second"], "looks": [look], "clock": false})
	await _until(func() -> bool: return game.state in [Sandbox.State.PASSING, Sandbox.State.AIMING], 3.0)
	var mine := game.game_round.players[0]
	_check("a ball comes with its look", mine.ball in dressed and mine.ball.look == look and mine.color == Color.RED and mine.ball.visual() != null)
	await _play_hole()
	_check("the other screen shows the scores", screen.calls.back() == "hole" and not game.hud._board.visible, screen.calls)
	_check("and the look comes along when it goes in", cheers == [look], cheers)
	await _press(JOY_BUTTON_A)
	_check("A still moves on", screen.calls.back() == "close" and game.game_round.hole == 1, screen.calls)
	await _play_hole()
	_check("to the last page", screen.calls.back() == "final", screen.calls)
	await _press(JOY_BUTTON_A)
	await _ticks(10)
	_check("which closes too", screen.calls.back() == "close" and game.menu.active, screen.calls)
	game.score_screen = null


func _leaving() -> void:
	game._load_options()
	_check("names and choices are remembered", game.round_options.names[0] == "Ann" and int(game.round_options.players) == 3)
	var options := game.round_options.duplicate(true)
	options.players = 8
	options.bump = false
	options.clock = false
	game.menu._hide()
	game.start_round(options)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)
	var round_now := game.game_round
	await _ticks(120)
	var near := round_now.balls().filter(func(each: Ball) -> bool: return each.settled and each.global_position.length() < 4.0)
	_check("eight players fit on the tee", near.size() == 8, near.size())
	await _picture("eight")
	await _go_ahead()
	_check("the clock can be off", not game.has_clock())
	var other := round_now.players[1].ball
	game.ball.place(Vector3(-8, 0.2, 4))
	other.place(Vector3(-8, 0.2, 0))
	await _until(func() -> bool: return game.thinking(), 3.0)
	await _hit(8.0, 0.0)
	_check("balls can pass through each other", other.global_position.distance_to(Vector3(-8, 0.2, 0)) < 0.3, other.global_position)
	game.open_menu()
	game.menu._hide()
	game.menu.course_picked.emit("first")
	await _until(func() -> bool: return game.ball.settled, 3.0)
	_check("opening a course leaves the round", game.game_round == null and game.state == Sandbox.State.AIMING and game.files.current == "first" and not game.has_clock())
	game.slider = 0.2
	game.hit_ball()
	await _ticks(5)
	_check("and testing works as before", game.state == Sandbox.State.ROLLING and game.shots == 1)
	game.start_round(options)
	game._open_course("second")
	await _ticks(10)
	_check("leaving straight away is fine", game.game_round == null and game.files.current == "second")


## Robots play until everyone is in.
func _play_hole() -> void:
	for i in 120:
		await _until(func() -> bool: return game.state in [Sandbox.State.PASSING, Sandbox.State.AIMING, Sandbox.State.BOARD], 20.0)
		if game.state == Sandbox.State.BOARD:
			return
		turns.append(game.game_round.now)
		await _go_ahead()
		var to := CUP - game.ball.global_position
		var speed := sqrt(2.0 * Tuning.value("roll") * Vector2(to.x, to.z).length()) * randf_range(0.95, 1.3)
		await _hit(speed, rad_to_deg(atan2(-to.x, -to.z)) + randf_range(-3, 3))
	_check("everybody got in", false)


func _go_ahead() -> void:
	if game.state == Sandbox.State.PASSING:
		await _press(JOY_BUTTON_A)
	await _until(func() -> bool: return game.state == Sandbox.State.AIMING and game.ball.settled, 5.0)


## One shot, and then everything up to the next go.
func _hit(speed: float, yaw: float) -> void:
	game.aim_yaw = yaw
	var slider := 0.02
	while slider < 1.0 and PowerCurve.speed(slider, Tuning.value("putter_power")) < speed:
		slider += 0.01
	game.slider = slider
	game.hit_ball()
	await _until(func() -> bool: return _go_over(), 40.0)


func _go_over() -> bool:
	return game.state in [Sandbox.State.PASSING, Sandbox.State.BOARD] or (game.state == Sandbox.State.AIMING and not game.game_round.live)


func _has(text: String) -> bool:
	return _find(text) != null


func _find(text: String) -> Button:
	for each in game.menu._list.get_children():
		if each is Button and each.text == text:
			return each
	return null


func _focus(text: String) -> void:
	var button := _find(text)
	if button:
		button.grab_focus()
	else:
		_check("there is a button for " + text, false)
