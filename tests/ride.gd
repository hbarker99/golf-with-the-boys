extends "res://tests/menu.gd"
## Checks being carried from one hole to the next.
## Run: godot --headless --fixed-fps 120 res://tests/ride.tscn -- --courses=/tmp/golf-ride/courses

const BOAT := """extends Node3D
signal arrived
signal halfway
var to := ""
var ahead := false
var changes_over := false
var aboard: Array[Color] = []
var camera: Camera3D
var time := 0.0
func setup(piece: Piece) -> void:
	to = piece.data.to
	ahead = piece.data.get("ahead", false)
	changes_over = ahead
	add_to_group("ride")
func board(color: Color, _from: Vector3) -> void:
	aboard.append(color)
func leave(with: Camera3D) -> void:
	camera = with
func _process(delta: float) -> void:
	if camera:
		if ahead and time < 1.5 and time + delta >= 1.5:
			halfway.emit()
		time += delta
		camera.global_position = Vector3(0, 10 + time, 20)
		if time >= (3.0 if ahead else 1.0):
			camera = null
			arrived.emit()
"""


func _ready() -> void:
	var folder := ""
	for each in OS.get_cmdline_user_args():
		if each.begins_with("--courses="):
			folder = each.trim_prefix("--courses=")
	if folder.is_empty():
		print("Pass a scratch folder with -- --courses=/some/folder")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(folder.path_join("gadgets"))
	DirAccess.make_dir_recursive_absolute(folder.path_join("../notes"))
	for old in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(old))
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	_save(folder.path_join("gadgets/boat.gd"), BOAT)
	_course(folder, "one", "two")
	_course(folder, "two", "three", 60)
	_course(folder, "three", "")
	_save(folder.path_join("../notes/open.txt"), "one")
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	await _ticks(60)
	game.menu._hide()
	await _alone()
	await _in_a_round()
	await _change_over(folder)
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _course(folder: String, title: String, to: String, x := 0) -> void:
	_save(folder.path_join(title + ".json"), JSON.stringify({
		"name": "Hole " + title, "lost_below": -8, "clubs": ["putter"],
		"area": [x - 20, -30, 40, 60],
		"spots": [["Tee", [x, 0.3, 0], 0]],
		"pieces": [
			{"id": "floor", "type": "box", "at": [x, -1, 5], "size": [30, 2, 30], "color": "8d9490"},
			{"id": "green", "type": "green", "at": [x, -0.5, -14], "size": [30, 0.5, 8], "cup": [0, 0]},
			{"id": "boat", "type": "script", "at": [0, 0, 0], "file": "boat.gd", "to": to}]}))


func _boat() -> Node:
	return get_tree().get_nodes_in_group("ride").filter(func(each: Node) -> bool: return game.course.is_ancestor_of(each))[0]


func _alone() -> void:
	game._open_course("one")
	await _ticks(60)
	game._on_holed(game.ball)
	_check("your ball gets on", _boat().aboard.size() == 1 and not game.ball.visible)
	await _ticks(60)
	_check("it waits a moment", not game.ride.active)
	await _key(KEY_SPACE)
	await _ticks(5)
	_check("going again from the tee gets you off", game.state == Sandbox.State.AIMING and game.ball.visible and _boat().aboard.is_empty())
	await _ticks(700)
	_check("and it stays put", not game.ride.active and game.files.current == "one")
	game._on_holed(game.ball)
	await _until(func() -> bool: return game.ride.active, 6.0)
	_check("otherwise it leaves", game.ride.active and game.ride.current and not game.hud.visible)
	_check("with the next hole's name", game.ride._screen._title.text == "Hole two", game.ride._screen._title.text)
	await _until(func() -> bool: return not game.ride.active, 6.0)
	_check("the next hole opens without a tour", game.files.current == "two" and not game.tour.active and game.camera.current and game.hud.visible)
	_check("ready to play", game.state == Sandbox.State.AIMING and game.ball.visible and game.shots == 0)
	await _ticks(60)
	game._on_holed(game.ball)
	await _until(func() -> bool: return game.ride.active, 6.0)
	game.open_menu()
	_check("the menu ends a ride", not game.ride.active and game.camera.current)
	game.menu._hide()
	game._open_course("two")


func _in_a_round() -> void:
	var names: Array[String] = ["Ann", "Bob"]
	game.start_round({"players": 2, "names": names, "holes": ["one", "two", "three", "one"], "clock": true, "bump": true})
	await _until(func() -> bool: return game.tour.active, 3.0)
	_check("the first hole has a tour", game.tour.active)
	game.tour.skip()
	await _ticks(5)
	await _all_in()
	_check("everyone gets on", _boat().aboard.size() == 2)
	_check("the scores come first", game.state == Sandbox.State.BOARD and not game.ride.active)
	await _key(KEY_SPACE)
	_check("then it leaves", game.ride.active and game.game_round.hole == 0)
	await _until(func() -> bool: return not game.ride.active, 6.0)
	_check("to the next hole, without a tour", game.game_round.hole == 1 and game.state == Sandbox.State.PASSING and not game.tour.active and game.hud.visible)
	_check("nobody is told they fell off", not "dumped" in game.hud._toast.text, game.hud._toast.text)
	await _all_in()
	await _key(KEY_SPACE)
	_check("leaving again", game.ride.active)
	await _key(KEY_SPACE)
	await _until(func() -> bool: return not game.ride.active, 1.0)
	_check("a button skips it", game.game_round.hole == 2 and game.state == Sandbox.State.PASSING and not game.tour.active)
	await _all_in()
	_check("nobody gets on what goes elsewhere", _boat().aboard.is_empty())
	await _key(KEY_SPACE)
	await _until(func() -> bool: return game.tour.active, 3.0)
	_check("without a ride there is a tour", game.tour.active and game.game_round.hole == 3)
	game.tour.skip()
	await _ticks(5)
	game._leave_menu()
	game.start_round({"players": 2, "names": names, "holes": ["three"], "clock": true, "bump": true})
	await _until(func() -> bool: return game.tour.active, 3.0)
	game.tour.skip()
	await _ticks(5)
	await _until(func() -> bool: return game.ride.active, 0.1)
	for player in game.game_round.players:
		game.game_round._finish(player)
	game.game_round._scoreboard()
	_check("the last one leaves before the final scores", game.ride.active and not game.game_round._last_page)
	await _until(func() -> bool: return not game.ride.active, 6.0)
	_check("and then come the scores", game.game_round._last_page and game.hud.visible and game.camera.current)


func _all_in() -> void:
	for player in game.game_round.players:
		game.game_round._finish(player)
	game.game_round._scoreboard()
	await _ticks(2)


## The next hole takes the place of this one halfway there, not on landing.
func _change_over(folder: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("one.json")))
	data.pieces[-1].ahead = true
	_save(folder.path_join("one.json"), JSON.stringify(data))
	for early: bool in [false, true]:
		game._open_course("one")
		await _ticks(60)
		var old := game.course
		game._on_holed(game.ball)
		await _until(func() -> bool: return game._changed, 12.0)
		var next: Course = game._ahead
		_check("the next hole is there halfway", game.ride.active and game.course == old and next != null and next.is_visible_in_tree() and next.can_process())
		_check("and the old one isn't, but for the ride", not old.pieces.floor.visible and old.pieces.boat.visible and _boat().camera != null)
		if early:
			game.open_menu()
			await _ticks(5)
			_check("the menu puts the old hole back", game.course == old and old.pieces.floor.visible and old.pieces.floor.can_process() and game._ahead == null)
		else:
			await _until(func() -> bool: return game.course != old, 5.0)
			_check("landing keeps the very same one", game.course == next and game.files.current == "two" and next.can_process())
			await _ticks(200)
		_check("and the ball is back in the game", game.ball.is_in_group("balls") and get_tree().get_nodes_in_group("balls").size() == 1)
	game.menu._hide()
