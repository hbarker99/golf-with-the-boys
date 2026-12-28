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
	_clean_purse()
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.tour.on = false
	game.menu.purse.settings.tour = "Never"
	await _ticks(120)
	await _picture("start")

	_check("the window has the game's name", get_window().title == "Golf with the Gang", get_window().title)
	_check("the game opens on the menu", game.menu.active and not game.hud.visible)
	_check("on the title screen", game.menu._page == "splash" and _chosen() == "Press A to start" or _chosen() == "Press Enter to start", _chosen())
	await _press(JOY_BUTTON_B)
	_check("there is no game to go back to yet", game.menu.active)
	await _press(JOY_BUTTON_Y)
	await _press(JOY_BUTTON_START)
	await _press(JOY_BUTTON_LEFT_STICK)
	await _press(JOY_BUTTON_RIGHT_STICK)
	_check("game buttons do nothing in the menu", game.state != Sandbox.State.PLACING
		and not game.hud.panel_open() and not game.notes.active and not game.editor.active)
	await _press(JOY_BUTTON_A)
	_check("A starts, on the first flag", game.menu._page == "menu" and _chosen() == "Local", _chosen())
	_check("the course isn't drawn behind the island", get_tree().root.disable_3d)
	await _pages()
	_focus("Local")
	await _press(JOY_BUTTON_A)
	_check("the ball putts itself", game.menu._page == "menu" and game.menu._busy())
	await _until(func() -> bool: return game.menu._page == "who", 3.0)
	_check("and always gets there", game.menu._page == "who" and _chosen() == "Choose holes", _chosen())
	game.menu.quick = true
	while game.menu.purse.count > 1:
		_focus("One fewer")
		await _press(JOY_BUTTON_A)
	_focus("Practice")
	await _press(JOY_BUTTON_A)
	_check("the last course is picked already", _chosen() == "Lava dungeon", _chosen())
	_focus("Everything else")
	_check("a broken course can't be picked", _find("Broken (file has a mistake)").disabled)
	await _press(JOY_BUTTON_A)
	_check("a world leads to its holes", _chosen() == "Sandbox", _chosen())
	await _press(JOY_BUTTON_A)
	_check("A opens the course", _playing("sandbox"), game.files.current)
	_check("and it is drawn again", not get_tree().root.disable_3d)
	await _ticks(60)
	_check("picking it doesn't take a shot", game.shots == 0 and game.state == Sandbox.State.AIMING)

	game.shots = 3
	await _ticks(60)
	await _press(JOY_BUTTON_START)
	game.hud.menu_pressed.emit()
	await _ticks(5)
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
	_focus("Local")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_focus("Lava")
	await _key(KEY_DOWN)
	_check("the arrow keys move about", _chosen() == "Lava dungeon", _chosen())
	await _key(KEY_ENTER)
	await _until(func() -> bool: return game.ball.settled and game.state == Sandbox.State.AIMING, 4.0)
	var tee: Vector3 = game.course.spot(0).at
	_check("a new course starts at its tee, even while moving the ball", _playing("dungeon")
		and game.state == Sandbox.State.AIMING and game.ball.global_position.distance_to(tee) < 3.0 and game.shots == 0)
	_check("the dungeon still only has a putter", game.club == Sandbox.Club.PUTTER)
	await _shortcut()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


## Every page, in and out, with the pad.
func _pages() -> void:
	var menu := game.menu
	for each: Array in [["Your ball", "ball"], ["Online", "online"], ["Results", "results"], ["Settings", "settings"], ["Quit", "quit"]]:
		_focus(each[0])
		await _press(JOY_BUTTON_A)
		await _press(JOY_BUTTON_A)
		_check("pressing again skips the putt to " + each[1], menu._page == each[1] and not menu._busy(), menu._page)
		await _until(func() -> bool: return menu._opening < 0.0, 2.0)
		if each[1] == "ball":
			await _shop()
		elif each[1] == "settings":
			await _press(JOY_BUTTON_DPAD_LEFT)
			_check("left turns it down", menu.purse.settings.volume == 9 and AudioServer.get_bus_volume_db(0) < -0.5, menu.purse.settings.volume)
			await _press(JOY_BUTTON_DPAD_RIGHT)
		await _picture(each[1])
		await _press(JOY_BUTTON_B)
		await _until(func() -> bool: return menu._page == "menu" and menu._opening < 0.0, 3.0)
		_check("B goes back to its flag", menu._page == "menu" and _chosen() == each[0], _chosen())


func _shop() -> void:
	var menu := game.menu
	var purse := menu.purse
	_check("it opens on the pattern", _chosen() == "Pattern", _chosen())
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check("anything can be tried on", menu._look().pattern == "Spots" and purse.looks[0].pattern == "Band" and _chosen() == "Pattern")
	_focus("Buy for 40")
	await _press(JOY_BUTTON_A)
	_check("and bought", purse.coins == 60 and purse.looks[0].pattern == "Spots" and purse.has("pattern", "Spots"), purse.coins)
	_check("your own ball changes at once", game.ball.look.pattern == "Spots" and game.practice_look.pattern == "Spots")
	_focus("Hat")
	for i in 6:
		await _press(JOY_BUTTON_DPAD_LEFT)
	_check("the choices go round", menu._look().hat == "Traffic cone", menu._look().hat)
	_focus("Buy for 80")
	await _press(JOY_BUTTON_A)
	_check("no money, no hat", purse.coins == 60 and purse.looks[0].hat == "None" and menu._note.contains("20 short"), menu._note)
	_focus("Take it off")
	await _press(JOY_BUTTON_A)
	_check("taking it off costs nothing", menu._look().hat == "None" and purse.coins == 60)
	menu._parts.name.grab_focus()
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check("the pad picks a name", purse.names[0] in Looks.NAMES, purse.names[0])
	await _press(JOY_BUTTON_DPAD_DOWN)
	_check("and moves on", not get_viewport().gui_get_focus_owner() is LineEdit)
	menu._parts.name.grab_focus()
	await get_tree().process_frame
	for letter in "Ed":
		var event := InputEventKey.new()
		event.keycode = OS.find_keycode_from_string(letter.to_upper())
		event.unicode = letter.unicode_at(0)
		event.pressed = true
		Input.parse_input_event(event)
		await _ticks(4)
	_check("or you type one", purse.names[0] == "Ed", purse.names[0])
	var again := Purse.new()
	_check("it is all remembered", again.coins == 60 and again.names[0] == "Ed" and again.looks[0].pattern == "Spots")


## X, or P, goes straight back to the last course.
func _shortcut() -> void:
	game.open_menu(false)
	await _press(JOY_BUTTON_X)
	_check("X goes straight to the last course", _playing("dungeon"), game.files.current)


## A purse that nobody minds losing.
func _clean_purse() -> void:
	Purse.file_path = "user://club-test.json"
	for end: String in ["", ".old", ".new"]:
		DirAccess.remove_absolute(Purse.file_path + end)


func _focus(text: String) -> void:
	var button := _find(text)
	if button:
		button.grab_focus()
	else:
		_check("there is a button for " + text, false)


func _playing(course_name: String) -> bool:
	return not game.menu.active and game.hud.visible and game.files.current == course_name


func _chosen() -> String:
	var button := get_viewport().gui_get_focus_owner() as Button
	return _says(button) if button else ""


func _says(button: Button) -> String:
	return button.text if button.text else str(button.get_meta("says", ""))


func _find(text: String) -> Button:
	for each: Button in game.menu._holder.find_children("*", "Button", true, false):
		if _says(each) == text:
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
