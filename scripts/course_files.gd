class_name CourseFiles
extends Node
## Keeps the game and the folder it lives in up to date with each other.
##
## courses/ holds one file per course. Edits there show up in the game, and moves
## made in the game are written back. notes/ is where drawings, pins and a log go.

signal course_changed(data: Dictionary)
signal gadgets_changed
signal pins_changed(pins: Array)
signal new_version
signal problem(text: String)

const LOOK_EVERY := 0.4
## File times are in whole seconds, so a file that has only just changed can change
## again without showing it. Until it is this old, it is read every time.
const FRESH := 3.0

var folder := ""
var notes := ""
var current := "sandbox"

var _text := ""
var _bad_text := ""
var _pins_text := ""
var _gadgets_held := {}
var _gadgets_seen := {}
var _pack := ""
var _pack_time := 0
var _pack_waiting := 0
## There is a newer version of the game. Changes in the folder are meant for that one now.
var _outdated := false
var _wait := 0.0
## Looking happens on another thread, or the game would stutter each time.
var _looking := -1
var _found := {}
## What each file held when it was last read. Only the look in progress touches this.
var _known := {}
## Goes up whenever the game itself reads or writes, which makes a look that was
## already on its way out of date.
var _turn := 0


func setup() -> void:
	folder = _find_folder()
	notes = folder.path_join("../notes").simplify_path()
	DirAccess.make_dir_recursive_absolute(notes)
	# Stops the Godot editor from importing every drawing.
	if not FileAccess.file_exists(notes.path_join(".gdignore")):
		_write(notes.path_join(".gdignore"), "")
	var open := FileAccess.get_file_as_string(notes.path_join("open.txt")).strip_edges()
	if open in names():
		current = open
	_gadgets_held = _gadgets_in(folder)
	_pack = OwnCopy.path()
	if not _pack.is_empty():
		_pack_time = FileAccess.get_modified_time(_pack)


func _find_folder() -> String:
	for each in OS.get_cmdline_user_args():
		if each.begins_with("--courses="):
			return each.trim_prefix("--courses=")
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://courses")
	var here := OS.get_executable_path().get_base_dir()
	for each in [here.path_join("../courses").simplify_path(), here.path_join("courses")]:
		if DirAccess.dir_exists_absolute(each):
			return each
	# On its own, away from the project: unpack the built-in courses next to the game.
	var fresh := here.path_join("courses")
	DirAccess.make_dir_recursive_absolute(fresh)
	for file in DirAccess.get_files_at("res://courses"):
		if file.ends_with(".json") or file.ends_with(".ground"):
			_write(fresh.path_join(file), FileAccess.get_file_as_string("res://courses".path_join(file)))
	return fresh


func names() -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".json"):
			found.append(file.get_basename())
	return found


## What each course calls itself, for the menu. Empty if its file is broken.
func titles() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for file in names():
		var data := _understand(FileAccess.get_file_as_string(folder.path_join(file + ".json")))
		found.append({"file": file, "title": "" if data.is_empty() else str(data.get("name", file.capitalize())),
			"testing": data.get("testing", false)})
	return found


## What one course calls itself. Empty if there is no such course.
func title(course_name: String) -> String:
	for each in titles():
		if each.file == course_name:
			return each.title
	return ""


func path() -> String:
	return folder.path_join(current + ".json")


## `remember` makes it the course that the game opens with next time.
func open_course(course_name: String, remember := true) -> void:
	_turn += 1
	current = course_name
	if remember:
		_write(notes.path_join("open.txt"), course_name)
	_text = ""


## Something that changes whenever the course file or any gadget does.
func print_of(course_name: String) -> String:
	var text := FileAccess.get_file_as_string(folder.path_join(course_name + ".json"))
	return "%x-%x" % [text.hash(), _used_by(text).hash()]


## What the gadgets and ground files that a text names held when they were last looked at,
## and the ones that those name in turn.
func _used_by(text: String) -> Dictionary:
	var name := RegEx.create_from_string("[\\w-]+\\.(?:gd|ground)\\b")
	var used := {}
	var left := PackedStringArray([text])
	while not left.is_empty():
		var from := left[-1]
		left.remove_at(left.size() - 1)
		for found in name.search_all(from):
			var file := found.get_string()
			if used.has(file) or not _gadgets_held.has(file):
				continue
			used[file] = _gadgets_held[file]
			if file.ends_with(".gd"):
				left.append(FileAccess.get_file_as_string(folder.path_join("gadgets").path_join(file)))
	return used


## The course after this one, and the one after that, for as long as each ride has the next
## hole put together `ahead`. Starts with the course itself.
func chain_from(course_name: String) -> Array[String]:
	var found: Array[String] = []
	var next := course_name
	while next and not next in found and FileAccess.file_exists(folder.path_join(next + ".json")):
		found.append(next)
		var from := next
		next = ""
		for each: Dictionary in data_of(from).get("pieces", []):
			if each.get("ahead", false):
				next = str(each.get("to", ""))
	return found


## What is in one course's file. Empty if it can't be used.
func data_of(course_name: String) -> Dictionary:
	return _understand(FileAccess.get_file_as_string(folder.path_join(course_name + ".json")))


## Reads the course again. Empty if it can't be used.
func read() -> Dictionary:
	_turn += 1
	var text := FileAccess.get_file_as_string(path())
	var data := _understand(text)
	if not data.is_empty():
		_text = text
	return data


func _understand(text: String) -> Dictionary:
	var parser := JSON.new()
	if text.is_empty() or parser.parse(text) != OK or not parser.data is Dictionary:
		return {}
	var seen := {}
	if not parser.data.get("pieces") is Array:
		return {}
	for each: Variant in parser.data.pieces:
		if not each is Dictionary or not each.get("id") is String or seen.has(each.id):
			return {}
		seen[each.id] = true
	return parser.data


## Changes pieces in the file: id to new contents, or null to remove one.
## Reads the file first, so that it never undoes an edit made a moment ago.
func save_pieces(changes: Dictionary) -> Dictionary:
	var data := read()
	if data.is_empty():
		problem.emit("Couldn't save that. The course file has a mistake in it.")
		return {}
	var left := changes.duplicate()
	var kept := []
	for each: Dictionary in data.pieces:
		if not left.has(each.id):
			kept.append(each)
			continue
		if left[each.id] != null:
			kept.append(left[each.id])
		left.erase(each.id)
	for id: String in left:
		if left[id] != null:
			kept.append(left[id])
	data.pieces = kept
	var text := as_text(data)
	if not _write(path(), text):
		problem.emit("Couldn't save that. Is the course file open somewhere?")
		return {}
	_text = text
	return data


## One piece per line, so that changes are easy to read.
static func as_text(data: Dictionary) -> String:
	var lines := PackedStringArray(["{"])
	for key: String in data:
		if key != "pieces":
			lines.append("\t%s: %s," % [JSON.stringify(key), JSON.stringify(data[key], "", false)])
	lines.append("\t\"pieces\": [")
	var rows := PackedStringArray()
	for each: Dictionary in data.pieces:
		rows.append("\t\t" + JSON.stringify(each, "", false))
	lines.append(",\n".join(rows))
	lines.append_array(["\t]", "}", ""])
	return "\n".join(lines)


func _write(where: String, text: String) -> bool:
	_turn += 1
	var file := FileAccess.open(where, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	return true


func write_log(line: String) -> void:
	var where := notes.path_join("log.txt")
	var file := FileAccess.open(where, FileAccess.READ_WRITE if FileAccess.file_exists(where) else FileAccess.WRITE)
	if file == null:
		return
	file.seek_end()
	file.store_line("%s  %s: %s" % [Time.get_datetime_string_from_system(false, true), current, line])


func next_note() -> int:
	var highest := 0
	for file in DirAccess.get_files_at(notes):
		if file.begins_with("note-"):
			highest = maxi(highest, file.trim_prefix("note-").to_int())
	return highest + 1


func save_note(index: int, picture: Image, details: Dictionary) -> bool:
	var stem := notes.path_join("note-%03d" % index)
	var saved := picture.save_jpg(stem + ".jpg", 0.88) == OK
	var lines := PackedStringArray()
	for key: String in details:
		lines.append("\t%s: %s" % [JSON.stringify(key), JSON.stringify(details[key], "", false)])
	return _write(stem + ".json", "{\n%s\n}\n" % ",\n".join(lines)) and saved


## Pins stay in the world until they are dealt with and taken out of this file.
func add_pins(new_pins: Array) -> void:
	var all := read_pins()
	all.append_array(new_pins)
	_write(notes.path_join("pins.json"), JSON.stringify(all, "\t", false))


func read_pins() -> Array:
	var text := FileAccess.get_file_as_string(notes.path_join("pins.json"))
	if text.is_empty():
		return []
	var parser := JSON.new()
	return parser.data if parser.parse(text) == OK and parser.data is Array else []


func _process(delta: float) -> void:
	_wait -= delta
	if folder.is_empty():
		return
	if _looking >= 0:
		if not WorkerThreadPool.is_task_completed(_looking):
			return
		WorkerThreadPool.wait_for_task_completion(_looking)
		_looking = -1
		if _found.turn == _turn:
			_compare(_found)
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		_looking = WorkerThreadPool.add_task(_look.bind(_turn, path(), notes.path_join("pins.json"), folder, _pack))


func _exit_tree() -> void:
	if _looking >= 0:
		WorkerThreadPool.wait_for_task_completion(_looking)
		_looking = -1


## Runs on another thread, so it only reads files and leaves the rest to _compare().
func _look(turn: int, course_file: String, pins_file: String, where: String, pack: String) -> void:
	_found = {
		"turn": turn, "course": _text_of(course_file), "pins": _text_of(pins_file),
		"gadgets": _gadgets_in(where), "pack": 0 if pack.is_empty() else FileAccess.get_modified_time(pack)}


## Reads a file only if it has changed since the last time.
func _text_of(file: String) -> String:
	var time := FileAccess.get_modified_time(file) if FileAccess.file_exists(file) else 0
	var known: Dictionary = _known.get(file, {})
	if known.get("time") != time or Time.get_unix_time_from_system() - time < FRESH:
		known = {"time": time, "text": FileAccess.get_file_as_string(file) if time else ""}
		_known[file] = known
	return known.text


func _compare(found: Dictionary) -> void:
	if _outdated:
		_look_at_pins(found.pins)
		return
	_look_at_course(found.course)
	if found.turn != _turn:
		# Showing the course changed the files again. The next look has the rest.
		return
	_look_at_pins(found.pins)
	var held: Dictionary = found.gadgets
	# Wait until they look the same twice, so that none are still being copied.
	if held != _gadgets_held and held == _gadgets_seen:
		_gadgets_held = held
		gadgets_changed.emit()
	_gadgets_seen = held
	if not _pack.is_empty():
		_look_at_pack(found.pack)


func _look_at_course(text: String) -> void:
	if text.is_empty() or text == _text:
		_bad_text = ""
		return
	var data := _understand(text)
	if not data.is_empty():
		_text = text
		_bad_text = ""
		course_changed.emit(data)
	elif text == _bad_text:
		# Still broken on a second look, so it isn't just half written.
		_text = text
		problem.emit("The course file has a mistake in it, so nothing changed.")
	else:
		_bad_text = text


func _look_at_pins(text: String) -> void:
	if text != _pins_text:
		_pins_text = text
		pins_changed.emit(read_pins())


func _gadgets_in(where: String) -> Dictionary:
	var held := {}
	var gadgets := where.path_join("gadgets")
	if DirAccess.dir_exists_absolute(gadgets):
		for file in DirAccess.get_files_at(gadgets):
			if file.ends_with(".gd"):
				held[file] = _text_of(gadgets.path_join(file)).hash()
	for file in DirAccess.get_files_at(where):
		if file.ends_with(".ground"):
			held[file] = _text_of(where.path_join(file)).hash()
	return held


func _look_at_pack(time: int) -> void:
	if time == 0 or time == _pack_time:
		return
	# Give it a moment to finish copying.
	if time == _pack_waiting:
		_pack_time = time
		_outdated = true
		new_version.emit()
	_pack_waiting = time
