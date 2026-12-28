extends "res://tests/tests.gd"
## Checks live updates, the editor and the drawing tool on a copy of the course.
## Run: godot --headless --fixed-fps 120 res://tests/tools.tscn -- --courses=/tmp/golf/courses
## Without --headless it also checks the saved picture.

const RAMP := Vector3(34, 0, 38)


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
	for old in DirAccess.get_files_at(folder.path_join("../notes")):
		DirAccess.remove_absolute(folder.path_join("../notes").path_join(old))
	_write(folder.path_join("sandbox.json"), FileAccess.get_file_as_string("res://courses/sandbox.json"))
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	await _ticks(120)
	await _live()
	await _ball_safety()
	await _mistakes()
	await _gadget()
	await _editor()
	await _both_at_once()
	await _drawing()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(game.files.path()))


func _in_file(id: String) -> Variant:
	for each: Dictionary in _file().pieces:
		if each.id == id:
			return each
	return null


## Changes the file from outside, the way it happens while designing together.
func _edit(id: String, changes: Variant) -> void:
	var data := _file()
	var found: Variant = null
	for each: Dictionary in data.pieces:
		if each.id == id:
			found = each
	if changes == null:
		data.pieces.erase(found)
	elif found == null:
		data.pieces.append((changes as Dictionary).merged({"id": id}))
	else:
		found.merge(changes, true)
	var text := CourseFiles.as_text(data)
	_write(game.files.path(), text)
	# Files are read on another thread, in real time, while the game here runs as fast as it can.
	await _until(func() -> bool: return game.files._text == text, 60.0)
	await _ticks(80)


func _live() -> void:
	await _put(Vector3(34, 0.3, 50))
	var at := game.ball.global_position
	var other: Piece = game.course.pieces["ramp-low"]
	game.course.pieces["crate-1"].get_child(0).shatter(Vector3(0, 0, 3))
	await _ticks(20)
	var crates := _crate_count()
	game.slider = 0.3
	await _edit("ramp-mid", {"size": [5, 4.5, 7]})
	_check("a change shows up while playing", game.course.pieces["ramp-mid"].bounds().size.y > 4.4)
	_check("everything else is left alone", game.course.pieces["ramp-low"] == other and _crate_count() == crates)
	_check("and you stay where you are, mid-shot", game.ball.global_position.distance_to(at) < 0.01 and game.slider == 0.3)
	await _edit("ramp-new", {"type": "ramp", "at": [50, 0, 38], "size": [4, 1, 4], "surface": "ice"})
	_check("new pieces appear", game.course.pieces.has("ramp-new"))
	_check("with their own surface", Surfaces.at(Vector3(50, 0.6, 36)).bite == 0.01)
	await _edit("ramp-new", null)
	_check("and go again", not game.course.pieces.has("ramp-new") and Surfaces.at(Vector3(50, 0.6, 36)).bite == 0.5)


func _ball_safety() -> void:
	await _put(Vector3(20, 0.3, 40))
	await _edit("block", {"type": "box", "at": [20, 1.5, 40], "size": [3, 3, 3]})
	await _ticks(60)
	var at := game.ball.global_position
	_check("a ball that gets buried is moved out", not game._blocked(at) and at.distance_to(Vector3(20, 0.2, 40)) < 4.0, at)
	await _put(Vector3(20, 3.3, 40))
	await _edit("block", null)
	await _ticks(120)
	at = game.ball.global_position
	_check("a ball that loses its perch just drops", absf(at.x - 20) < 1.0 and at.y < 0.3, at)
	await _put(Vector3(-20, 0.3, 50))
	await _edit("floor", {"at": [60, -1, -105], "size": [80, 2, 330]})
	await _ticks(60)
	at = game.ball.global_position
	_check("with no ground left, you go somewhere safe", at.y > 0.0 and at.x > 19.0, at)
	await _edit("floor", {"at": [20, -1, -105], "size": [160, 2, 330]})
	await _put(Vector3(-18, 0.3, -12))
	game.club = Sandbox.Club.PUTTER
	game.slider = 0.3
	game.hit_ball()
	await _until(func() -> bool: return game.ball.held, 5.0)
	await _edit("cannon", {"turn": [0, -30, 0]})
	_check("changing a loaded cannon lets the ball go", not game.ball.held)


func _mistakes() -> void:
	var count := game.course.pieces.size()
	var good := FileAccess.get_file_as_string(game.files.path())
	_write(game.files.path(), good.left(2000))
	await _ticks(150)
	_check("a broken file changes nothing", game.course.pieces.size() == count)
	_write(game.files.path(), good)
	await _ticks(80)
	_check("and it recovers", game.course.pieces.size() == count and not game.files.read().is_empty())
	await _edit("mystery", {"type": "wormhole", "at": [0, 0, 0]})
	_check("unknown types are logged", "wormhole" in FileAccess.get_file_as_string(game.files.notes.path_join("log.txt")))
	await _edit("mystery", null)


func _gadget() -> void:
	var path := game.files.folder.path_join("gadgets/spinner.gd")
	var code := "extends Node3D\nvar speed := %s\nfunc setup(piece: Piece) -> void:\n\tBuild.box(self, Vector3.UP, piece.size(Vector3(4, 1, 1)), Color.RED)\nfunc _physics_process(delta: float) -> void:\n\trotate_y(speed * delta)\n"
	_write(path, code % "1.0")
	await _edit("spinner", {"type": "script", "file": "spinner.gd", "at": [60, 0, 40], "size": [6, 1, 1]})
	var made: Node = game.course.pieces["spinner"].get_child(0)
	_check("new gadget code runs without a new version", made.speed == 1.0 and made.rotation.y > 0.0)
	_write(path, code % "2.0")
	await _ticks(150)
	_check("and updates live", game.course.pieces["spinner"].get_child(0).speed == 2.0)
	_write(path, "extends Node3D\nfunc nope(\n")
	await _ticks(150)
	_check("broken code doesn't stop the game", game.course.pieces.has("spinner"))
	await _edit("spinner", null)


func _look_from(at: Vector3, target: Vector3) -> void:
	game.camera.global_position = at
	game.camera.look_at(target)
	game.editor._yaw = game.camera.global_rotation_degrees.y
	game.editor._pitch = game.camera.global_rotation_degrees.x
	await _ticks(4)


func _editor() -> void:
	await _put(Vector3(34, 0.3, 50))
	await _press(JOY_BUTTON_RIGHT_STICK)
	_check("clicking the right stick opens the editor", game.editor.active)
	await _look_from(Vector3(34, 6, 48), RAMP + Vector3(0, 2, -4))
	_check("it knows what you point at", game.editor._looking_at == game.course.pieces["ramp-mid"], game.editor._looking_at)
	var before: Dictionary = _in_file("ramp-mid")
	await _press(JOY_BUTTON_A)
	_check("A picks it up", game.editor.holding())
	await _push_stick(JOY_AXIS_LEFT_X, 1.0, 60)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_A)
	var after: Dictionary = _in_file("ramp-mid")
	_check("putting it down saves the move", not game.editor.holding() and after.at[0] > before.at[0] + 5.0
		and is_equal_approx(after.at[1], 0.25) and after.at[2] == before.at[2], after)
	_check("and the turn", after.turn == [0.0, -15.0, 0.0], after.turn)
	_check("the piece is solid there", game.course.pieces["ramp-mid"].process_mode != Node.PROCESS_MODE_DISABLED
		and game.course.pieces["ramp-mid"].global_position.x > before.at[0] + 5.0)
	await _press(JOY_BUTTON_B)
	_check("B undoes it", _in_file("ramp-mid") == before)
	await _look_from(Vector3(34, 6, 48), RAMP + Vector3(0, 2, -4))
	await _press(JOY_BUTTON_X)
	await _push_stick(JOY_AXIS_LEFT_X, 1.0, 40)
	await _press(JOY_BUTTON_A)
	_check("X makes a copy", _in_file("ramp-mid-2") != null and _in_file("ramp-mid") == before)
	await _press(JOY_BUTTON_B)
	_check("which undo takes away", _in_file("ramp-mid-2") == null and not game.course.pieces.has("ramp-mid-2"))
	await _look_from(Vector3(34, 6, 48), RAMP + Vector3(0, 2, -4))
	await _press(JOY_BUTTON_Y)
	_check("Y takes it out", _in_file("ramp-mid") == null and not game.course.pieces.has("ramp-mid"))
	await _press(JOY_BUTTON_B)
	_check("and undo brings it back", _in_file("ramp-mid") == before and game.course.pieces.has("ramp-mid"))
	await _look_from(Vector3(16, 8, 20), Vector3(12, 1, 9))
	game.editor.grab(game.course.pieces["bank-left"], true)
	_check("a group moves together", game.editor._held.size() == 5, game.editor._held.size())
	await _press(JOY_BUTTON_B)
	_check("B puts it all back", not game.editor.holding() and game.course.pieces["bank-right"].position.x == 20.0)
	await _look_from(Vector3(-20, 3, 55), Vector3(-20, 0, 45))
	await _press(JOY_BUTTON_A)
	_check("the floor stays put", not game.editor.holding())
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	await _ticks(60)
	_check("RB plays from where you point", not game.editor.active and game.ball.global_position.distance_to(Vector3(-20, 0.16, 45)) < 0.5, game.ball.global_position)


func _both_at_once() -> void:
	game.toggle_editor()
	await _look_from(Vector3(34, 6, 48), RAMP + Vector3(0, 2, -4))
	await _press(JOY_BUTTON_A)
	await _edit("ramp-low", {"size": [5, 2.5, 8]})
	_check("an outside change waits while you carry something", game.editor.holding())
	await _push_stick(JOY_AXIS_LEFT_X, 1.0, 40)
	await _press(JOY_BUTTON_A)
	_check("then both changes are kept", _in_file("ramp-low").size[1] == 2.5 and _in_file("ramp-mid").at[0] > 36.0
		and game.course.pieces["ramp-low"].bounds().size.y > 2.4)
	game.toggle_editor()


func _drawing() -> void:
	await _put(Vector3(34, 0.3, 50))
	await _ticks(120)
	await _press(JOY_BUTTON_LEFT_STICK)
	_check("clicking the left stick freezes the picture", game.notes.active and get_tree().paused)
	# Pin the steep ramp, then circle it.
	var target := game.camera.unproject_position(Vector3(42, 1.5, 35.5))
	var move := InputEventMouseMotion.new()
	var to_window := get_viewport().get_screen_transform()
	move.position = to_window * target
	Input.parse_input_event(move)
	await get_tree().process_frame
	await get_tree().process_frame
	await _press(JOY_BUTTON_X)
	for i in 25:
		var event: InputEventMouse = InputEventMouseButton.new() if i in [0, 24] else InputEventMouseMotion.new()
		event.position = to_window * (target + Vector2(150, 0).rotated(TAU * i / 24.0))
		if event is InputEventMouseButton:
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = i == 0
		Input.parse_input_event(event)
		await get_tree().process_frame
	await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		var details := game.notes.describe()
		_note(details)
		game.notes.close()
		return
	await _press(JOY_BUTTON_Y)
	await _until(func() -> bool: return not game.notes.active, 3.0)
	_check("Y saves and carries on", not get_tree().paused)
	_note(JSON.parse_string(FileAccess.get_file_as_string(game.files.notes.path_join("note-001.json"))))
	_check("the picture is saved", FileAccess.file_exists(game.files.notes.path_join("note-001.jpg")))
	await _ticks(80)
	_check("the pin stands in the course", game._pins.get_child_count() == 2)
	_write(game.files.notes.path_join("pins.json"), "[]")
	await _ticks(80)
	_check("until it is dealt with", game._pins.get_child_count() == 0)


func _note(details: Dictionary) -> void:
	_check("a pin says what it is on", details.pins[0].on == "ramp-steep", details.pins)
	_check("a circle says what is inside it", "ramp-steep" in details.strokes[0].around, details.strokes[0].around)
	_check("with the camera's place and direction", details.camera.at.size() == 3 and details.camera.turn.size() == 3)
