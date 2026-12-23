extends "res://tests/tests.gd"
## Uses the main menu with a pad and a keyboard, on a copy of the courses.
## Run: godot --headless --fixed-fps 120 res://tests/menu.tscn -- --courses=/tmp/golf/courses
## Without --headless, and with a folder in PICTURES, it also saves pictures.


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
	for file in ["sandbox.json", "dungeon.json", "dungeon.ground"]:
		_save(folder.path_join(file), FileAccess.get_file_as_string("res://courses/" + file))
	_save(folder.path_join("broken.json"), "{ \"name\": ")
	_save(folder.path_join("../notes/open.txt"), "dungeon")
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.tour.on = false
	await _ticks(120)
	await _picture("start")

	_check("the game opens on the menu", game.menu.active and not game.hud.visible)
	_check("the last course is picked already", _chosen() == "Lava dungeon", _chosen())
	_check("a broken course can't be picked", _button("Broken (file has a mistake)").disabled)
	await _press(JOY_BUTTON_B)
	_check("there is no game to go back to yet", game.menu.active)
	await _press(JOY_BUTTON_Y)
	await _press(JOY_BUTTON_START)
	await _press(JOY_BUTTON_LEFT_STICK)
	await _press(JOY_BUTTON_RIGHT_STICK)
	_check("game buttons do nothing in the menu", game.state != Sandbox.State.PLACING
		and not game.hud.panel_open() and not game.notes.active and not game.editor.active)
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check("the D-pad moves down the list", _chosen() == "Sandbox", _chosen())
	await _press(JOY_BUTTON_A)
	_check("A opens the course", _playing("sandbox"), game.files.current)
	await _ticks(60)
	_check("picking it doesn't take a shot", game.shots == 0 and game.state == Sandbox.State.AIMING)

	game.shots = 3
	await _ticks(60)
	await _press(JOY_BUTTON_START)
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_A)
	_check("the pad gets back to the menu", game.menu.active and not game.hud.panel_open(), _chosen())
	await _picture("playing")
	await _press(JOY_BUTTON_B)
	_check("B carries on where you were", _playing("sandbox") and game.shots == 3)

	await _key(KEY_ESCAPE)
	_check("Esc opens the menu", game.menu.active and _chosen() == "Carry on", _chosen())
	await _key(KEY_ESCAPE)
	_check("Esc closes it again", _playing("sandbox") and game.shots == 3)
	await _key(KEY_V)
	await _key(KEY_ESCAPE)
	_check("Esc in the editor only leaves the editor", not game.editor.active and not game.menu.active)
	await _key(KEY_N)
	await _key(KEY_ESCAPE)
	_check("Esc in a note only leaves the note", not game.notes.active and not game.menu.active)

	game._start_placing()
	await _ticks(5)
	await _key(KEY_ESCAPE)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _until(func() -> bool: return game.ball.settled and game.state == Sandbox.State.AIMING, 4.0)
	var tee: Vector3 = game.course.spot(0).at
	_check("a new course starts at its tee, even while moving the ball", _playing("dungeon")
		and game.state == Sandbox.State.AIMING and game.ball.global_position.distance_to(tee) < 3.0 and game.shots == 0)
	_check("the dungeon still only has a putter", game.club == Sandbox.Club.PUTTER)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _playing(course_name: String) -> bool:
	return not game.menu.active and game.hud.visible and game.files.current == course_name


func _chosen() -> String:
	var button := get_viewport().gui_get_focus_owner() as Button
	return button.text if button else ""


func _button(text: String) -> Button:
	for each: Button in game.menu._list.get_children().filter(func(node: Node) -> bool: return node is Button):
		if each.text == text:
			return each
	return null


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _save(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _picture(title: String) -> void:
	var folder := OS.get_environment("PICTURES")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(folder.path_join("%s.jpg" % title))
