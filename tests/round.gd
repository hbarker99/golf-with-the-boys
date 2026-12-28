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
	_clean_purse()
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.tour.on = false
	game.menu.quick = true
	# The plain table first. The proper score screen has its turn at the end.
	var proper := game.score_screen
	game.score_screen = null
	game.hole_finished.connect(func(record: Dictionary) -> void: records.append(record))
	game.round_finished.connect(func(record: Dictionary) -> void: finals.append(record))
	game.ball_made.connect(func(ball: Ball) -> void: dressed.append(ball))
	game.ball_holed.connect(func(look: Dictionary, _at: Vector3, _up: Vector3) -> void: cheers.append(look))
	await _ticks(60)
	seed(5)
	# ONLY=paid runs just the part with the coins and the score screen.
	if OS.get_environment("ONLY").is_empty():
		await _setting_up()
		await _turns()
		await _balls()
		await _clock()
		await _to_the_end()
		await _records()
		await _leaving()
		await _alone()
	game.score_screen = proper
	await _paid()
	await _crowd()
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _setting_up() -> void:
	game._open_course("sandbox")
	await _ticks(60)
	_check("a course opens for one player, with no clock", game.game_round == null and not game.has_clock() and game.state == Sandbox.State.AIMING)
	game.open_menu()
	_focus("Local")
	await _press(JOY_BUTTON_A)
	_check("the page for who is playing opens", _chosen() == "Choose holes", _chosen())
	await _press(JOY_BUTTON_B)
	_check("B goes back to the first page", game.menu.active and _has("Local"))
	_focus("Local")
	await _press(JOY_BUTTON_A)
	_focus("One fewer")
	await _press(JOY_BUTTON_A)
	_check("one fewer takes a player away", game.menu.purse.count == 3 and _has("Player 3") and not _has("Player 4"), game.menu.purse.count)
	_focus("Player 1")
	await _press(JOY_BUTTON_A)
	_check("a ball opens its own page", game.menu._page == "ball" and game.menu._editing == 0)
	game.menu._rename("Ann")
	await _press(JOY_BUTTON_B)
	_check("and back again", game.menu._page == "who" and _chosen() == "Ann", _chosen())
	_focus("Choose holes")
	await _press(JOY_BUTTON_A)
	await _picture("setup")
	_check("everything is picked the first time", _chosen() == "Tee off, 2 holes", _chosen())
	_check("courses for testing are left out", _has("First hole") and not _has("Sandbox"))
	_focus("First hole")
	await _press(JOY_BUTTON_A)
	_focus("Second hole")
	await _press(JOY_BUTTON_A)
	_check("a round needs a hole", _has("Pick a hole") and _find("Pick a hole").disabled)
	_focus("Second hole")
	await _press(JOY_BUTTON_A)
	_focus("Everything else")
	await _press(JOY_BUTTON_A)
	_check("a world picks all of its holes", _has("Tee off, 2 holes"))
	_focus("Tee off, 2 holes")
	await _press(JOY_BUTTON_A)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)


func _turns() -> void:
	var round_now := game.game_round
	_check("three players tee off, in menu order", round_now.players.size() == 3 and round_now.holes == ["first", "second"], round_now.holes)
	_check("with their names", round_now.players[1].name == "Player 2" and round_now.players[0].name == "Ann")
	await _ticks(120)
	var apart := INF
	for one in round_now.balls():
		for other in round_now.balls():
			if one != other:
				apart = minf(apart, one.global_position.distance_to(other.global_position))
	_check("the balls sit next to each other", apart > 0.5 and apart < 1.5, apart)
	_check("nothing runs while the controller changes hands", round_now.current().name == "Ann" and not game.thinking() and game.thought == 0.0)
	_check("their flag is up, with a picture of the controls, and no power yet", game.hud.turn._who == "Ann" and game.hud.turn._lesson and not game.hud.power_bar.visible)
	await _picture("passing")
	await _press(JOY_BUTTON_A)
	await _ticks(60)
	_check("A takes the controller and doesn't hit", game.state == Sandbox.State.AIMING and game.shots == 0 and game.thinking())
	_check("then the flag makes way for the power", game.hud.turn._who.is_empty() and game.hud.power_bar.visible)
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
	_check("which makes the news", game.hud.turn.telling() and game.hud.turn._news.name == "Ann" and game.hud.turn._news.next == "Player 3", game.hud.turn._news)
	_check("too slow means 15 more and out", round_now.players[0].scores == [16] and round_now.players[0].too_slow, round_now.players[0].scores)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 15.0)
	_check("the last one left plays on", round_now.current() == round_now.players[2])


func _to_the_end() -> void:
	var round_now := game.game_round
	await _play_hole()
	_check("the news is over by the time the scores come up", not game.hud.turn.telling())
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


## Twelve people, most of them on other devices.
func _crowd() -> void:
	var menu := game.menu
	var guests := menu.guests
	var wants: Array[bool] = []
	var sent: Array[String] = []
	var turns_told: Array[Array] = []
	guests.host_wanted.connect(func(on: bool) -> void: wants.append(on))
	guests.kicked.connect(func(device: String) -> void: sent.append(device))
	game.turn_changed.connect(func(player: int, device: String) -> void: turns_told.append([player, device]))
	menu.purse.count = 2
	menu._show_page("menu")
	_focus("Online")
	await _press(JOY_BUTTON_A)
	_focus("Host a game")
	await _press(JOY_BUTTON_A)
	_check("the menu asks to host", wants == [true])
	guests.open("https://golf.example/play", "PUTT")
	_check("and shows how to join", _has("Copy the link") and _chosen() == "Who\u2019s playing?", _chosen())
	_check("with a code to scan", menu._parts.has("scan") and menu._parts.scan.texture.get_width() == Qr.squares(guests.address).size() + 8)
	var got := guests.arrive("d1", "Nan's house", [
		{"name": "  Nan\n ", "look": {"color": "ff00zz", "hat": "Crown", "trail": "Smoke"}}, {"name": "Ann"}, 7, {}])
	_check("names are tidied up", got.map(func(each: Dictionary) -> String: return each.name) == ["Nan", "Ann" if menu.purse.names[0] != "Ann" else "Ann 2", "Guest", "Guest 2"], got)
	_check("guests only wear what is free or bought here", got[0].look.hat == "None" and got[0].look.trail == "Smoke" and got[0].look.color in Looks.COLORS.values(), got[0].look)
	guests.arrive("d2", "Upstairs", range(4).map(func(i: int) -> Dictionary: return {"name": "Up %d" % i}))
	got = guests.arrive("d3", "Pub", range(4).map(func(i: int) -> Dictionary: return {"name": "Pub %d" % i}))
	_check("twelve is the most", got.size() == 2 and menu._everyone().size() == 12, got.size())
	_check("sending the same list again changes nothing", guests.arrive("d1", "Nan's house", [{"name": "Nan"}, {"name": "Ann"}, {}, {}])[0].name == "Nan" and menu._everyone().size() == 12)
	_check("the page has what it needs", JSON.parse_string(JSON.stringify(guests.catalogue())).stock.hat.size() == Looks.STOCK.hat.size())
	await _press(JOY_BUTTON_A)
	await _ticks(5)
	await _picture("crowd")
	_check("nobody else fits", _find("One more").disabled)
	for i in 2:
		_focus("One fewer")
		await _press(JOY_BUTTON_A)
	_check("nobody has to play here", menu.purse.count == 0 and menu._everyone().size() == 10)
	_focus("One more")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_focus("Pub 1")
	await _press(JOY_BUTTON_A)
	_check("a guest can be asked to leave", _has("Send them home"))
	_focus("Send them home")
	await _press(JOY_BUTTON_A)
	_check("and goes", sent == ["d3"] and menu._page == "who" and menu._everyone().size() == 10, menu._page)
	guests.arrive("d3", "Pub", [{"name": "Pub 0"}, {"name": "Pub 1"}])
	_focus("Choose holes")
	await _press(JOY_BUTTON_A)
	for hole: String in ["First hole", "Second hole"]:
		if not _find(hole).get_meta("on"):
			_focus(hole)
			await _press(JOY_BUTTON_A)
	turns_told.clear()
	_focus("Tee off, 2 holes")
	await _press(JOY_BUTTON_A)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)
	await _ticks(5)
	var round_now := game.game_round
	_check("everybody is in", round_now.players.size() == 12 and round_now.players[2].device == "d1" and round_now.players[11].device == "d3")
	_check("it starts here", turns_told.back() == [0, ""] and game.turn_device() == "", turns_told)
	await _go_ahead()
	await _hit(3.0, 0.0)
	await _go_ahead()
	await _hit(3.0, 0.0)
	await _ticks(5)
	_check("then it's a go somewhere else", turns_told.back() == [2, "d1"] and game.turn_device() == "d1", turns_told.back())
	await _picture("away")
	guests.leave("d1")
	_check("losing them doesn't stop the game", game.turn_device() == "d1" and round_now.players.size() == 12 and game.hud._toast.text.contains("dropped out"), game.hud._toast.text)
	await _go_ahead()
	await _hit(3.0, 0.0)
	_check("the controller here plays for them", round_now.players[2].shots == 1 and round_now.now == 3)
	guests.arrive("d1", "Nan's house", [{"name": "Nan"}, {"name": "Ann"}, {}, {}])
	_check("and they can come back", game.hud._toast.text.contains("is back") and guests.title("d1") == "Nan's house")
	await _play_hole()
	_check("nobody is up while the scores show", game.turn_now() == -1 and game.turn_device() == "")
	await _ticks(90)
	await _picture("standings12")
	await _press(JOY_BUTTON_A)
	await _play_hole()
	_check("everyone has a score", (game.score_screen as ScoreScreen).paid == 120, game.score_screen.paid)
	await _ticks(330)
	await _picture("ending12")
	await _press(JOY_BUTTON_A)
	await _ticks(10)
	guests.closed()
	_check("closing sends everyone home", menu._everyone().size() == 2 and not guests.hosting)


## The real score screen, and what goes in the pot.
func _paid() -> void:
	var purse := game.menu.purse
	var before := purse.coins
	var had := purse.rounds().size()
	game.menu._hide()
	game.start_round({"names": ["Ann", "Bob"], "players": 2, "holes": ["first", "second"], "looks": purse.looks.slice(0, 2), "clock": false})
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)
	var clothes := game.ball.get_children().filter(func(each: Node) -> bool: return each is Costume)
	_check("a ball wears one set of clothes", clothes.size() == 1, clothes.size())
	await _play_hole()
	_check("a hole for two pays 20 into the pot", purse.coins == before + 20 and game.score_screen.visible, purse.coins - before)
	await _ticks(90)
	await _picture("standings")
	await _press(JOY_BUTTON_A)
	_check("the scores go away", not game.score_screen.visible)
	await _play_hole()
	_check("the end screen is on the island", game.score_screen.visible and get_tree().root.disable_3d and purse.coins == before + 40)
	await _ticks(330)
	await _picture("ending")
	_check("the round is kept", purse.rounds().size() == had + 1 and purse.holes_of(int(purse.rounds()[0].round)).size() == 2)
	await _press(JOY_BUTTON_A)
	await _ticks(10)
	_check("and then it's the menu again", game.menu.active and game.menu._page == "menu" and not game.score_screen.visible and get_tree().root.disable_3d)
	_focus("Results")
	await _press(JOY_BUTTON_A)
	_check("with the round in the results", _chosen() == "Everything else, 2 holes", _chosen())
	await _picture("kept")
	var file := FileAccess.open(Purse.file_path, FileAccess.WRITE)
	file.store_string("{ \"coins\": 9")
	file.close()
	var again := Purse.new()
	_check("a damaged file costs one hole at most", again.coins >= before + 20 and again.rounds().size() >= had, again.coins)
	for left in DirAccess.get_files_at("user://"):
		if left.begins_with("club-test"):
			DirAccess.remove_absolute("user://" + left)


func _leaving() -> void:
	game._load_options()
	_check("names and choices are remembered", game.round_options.names[0] == "Ann" and int(game.round_options.players) == 3)
	var options := game.round_options.duplicate(true)
	options.players = 12
	options.looks = []
	options.names = range(12).map(func(i: int) -> String: return "P%d" % i)
	options.bump = false
	options.clock = false
	game.menu._hide()
	game.start_round(options)
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 3.0)
	var round_now := game.game_round
	await _ticks(120)
	var near := round_now.balls().filter(func(each: Ball) -> bool: return each.settled and each.global_position.length() < 4.0)
	_check("twelve players fit on the tee", near.size() == 12, near.size())
	await _picture("twelve")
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
