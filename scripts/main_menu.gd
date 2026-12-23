class_name MainMenu
extends CanvasLayer
## The list of courses, drawn over whichever course is loaded.

signal course_picked(course_name: String)
signal closed
signal restart_pressed
signal quit_pressed
signal clock_switched(on: bool)
signal round_picked(options: Dictionary)

const HIGHLIGHT := Color("f0b429")
const WIDTH := 460.0

var active := false

var _list: VBoxContainer
var _hint: Label
var _note: Label
var _playing := false
## Draws the first page again, or null while it is the one showing.
var _back: Variant = null
var _courses: Array[Dictionary] = []
var _options := {}


func _ready() -> void:
	layer = 5
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(Hud.INK, 0.86)
	shade.anchor_bottom = 1.0
	shade.offset_right = WIDTH + 140.0
	root.add_child(shade)

	var column := VBoxContainer.new()
	column.anchor_bottom = 1.0
	column.offset_left = 70
	column.offset_right = 70 + WIDTH
	column.offset_top = 70
	column.offset_bottom = -40
	column.add_theme_constant_override("separation", 28)
	root.add_child(column)
	var title := Label.new()
	title.text = "Golf with\nthe boys"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_constant_override("line_spacing", -8)
	title.add_theme_color_override("font_color", Hud.PAPER)
	column.add_child(title)
	# Scrolls once there are more courses than fit.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_note = Label.new()
	_note.add_theme_color_override("font_color", HIGHLIGHT)
	column.add_child(_note)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(Hud.PAPER, 0.7))
	column.add_child(_hint)


## Each course is {"file", "title"}, with an empty title if its file is broken.
## `playing` offers a way back to the game you left.
func open(courses: Array[Dictionary], current: String, playing: bool, new_version: bool, clock_on: bool, round_options := {}) -> void:
	active = true
	visible = true
	_playing = playing
	_courses = courses
	_options = round_options.duplicate(true)
	_back = null
	_empty()
	var first: Button = null
	if new_version:
		_add("Restart into the new version", func() -> void: restart_pressed.emit())
	if playing:
		first = _add("Carry on", close)
	for each in courses:
		var file: String = each.file
		if each.title.is_empty():
			var broken := _add("%s (file has a mistake)" % file.capitalize(), Callable())
			broken.disabled = true
			broken.focus_mode = Control.FOCUS_NONE
			continue
		var made := _add(each.title, func() -> void:
			_hide()
			course_picked.emit(file))
		if first == null or (not playing and file == current):
			first = made
	var again := open.bind(courses, current, playing, new_version, clock_on, round_options)
	_add("Play a round", func() -> void: _set_up(again))
	_switch("Shot clock when testing", clock_on, func(on: bool) -> void:
		clock_on = on
		clock_switched.emit(on))
	var quit := _add("Quit", func() -> void: quit_pressed.emit())
	(first if first else quit).grab_focus()


func _empty() -> void:
	_note.text = ""
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()


## A button that says whether something is on.
func _switch(text: String, on: bool, changed: Callable) -> Button:
	var made := _add("%s: %s" % [text, "on" if on else "off"], Callable())
	made.set_meta("on", on)
	made.pressed.connect(func() -> void:
		var now: bool = not made.get_meta("on")
		made.set_meta("on", now)
		made.text = "%s: %s" % [text, "on" if now else "off"]
		changed.call(now))
	return made


## The page for choosing who is playing and what.
func _set_up(back: Callable) -> void:
	_back = back
	_empty()
	var names: Array = _options.get("names", [])
	for i in range(names.size(), Round.MOST):
		names.append("Player %d" % (i + 1))
	_options.names = names
	_options.players = clampi(int(_options.get("players", 4)), 2, Round.MOST)
	var tee_off := _add("Tee off", _tee_off)
	var fields := GridContainer.new()
	var count := _add("", Callable())
	count.set_meta("sideways", func(step: int) -> void:
		_options.players = wrapi(int(_options.players) + step, 2, Round.MOST + 1)
		_show_players(count, fields))
	count.pressed.connect(func() -> void: count.get_meta("sideways").call(1))
	fields.columns = 2
	fields.add_theme_constant_override("h_separation", 10)
	fields.add_theme_constant_override("v_separation", 8)
	_list.add_child(fields)
	for i in Round.MOST:
		var field := LineEdit.new()
		field.text = names[i]
		field.max_length = 12
		field.select_all_on_focus = true
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		field.custom_minimum_size.y = 42
		field.add_theme_font_size_override("font_size", 22)
		for look: String in ["normal", "focus"]:
			var back_of := StyleBoxFlat.new()
			back_of.bg_color = Color(Hud.INK, 0.8)
			back_of.set_corner_radius_all(8)
			back_of.content_margin_left = 14
			back_of.border_color = HIGHLIGHT
			back_of.set_border_width_all(2 if look == "focus" else 0)
			field.add_theme_stylebox_override(look, back_of)
		field.add_theme_color_override("font_color", Round.COLORS[i])
		field.text_changed.connect(func(text: String) -> void: names[i] = text)
		fields.add_child(field)
	_show_players(count, fields)
	# Everything is picked the first time, apart from courses that are only for testing.
	var picked: Array = _options.get("holes", _courses.filter(
		func(each: Dictionary) -> bool: return not each.testing).map(func(each: Dictionary) -> String: return each.file))
	_options.holes = picked
	for each in _courses:
		if each.title.is_empty() or each.testing:
			continue
		_switch(each.title, each.file in picked, func(on: bool) -> void:
			if on:
				picked.append(each.file)
			else:
				picked.erase(each.file))
	_switch("Shot clock", _options.get_or_add("clock", true), func(on: bool) -> void: _options.clock = on)
	_switch("Balls hit each other", _options.get_or_add("bump", true), func(on: bool) -> void: _options.bump = on)
	_add("Back", back)
	tee_off.grab_focus()


func _show_players(count: Button, fields: GridContainer) -> void:
	count.text = "\u25c0  %d players  \u25b6" % _options.players
	for i in fields.get_child_count():
		(fields.get_child(i) as Control).visible = i < int(_options.players)


func _tee_off() -> void:
	# In the order of the menu, leaving out any that have gone since last time.
	var holes := []
	for each in _courses:
		if each.file in _options.holes and not each.title.is_empty():
			holes.append(each.file)
	if holes.is_empty():
		_note.text = "Pick at least one hole."
		return
	for i in Round.MOST:
		var typed: String = str(_options.names[i]).strip_edges()
		_options.names[i] = typed if not typed.is_empty() else "Player %d" % (i + 1)
	_options.holes = holes
	_hide()
	round_picked.emit(_options)


func close() -> void:
	_hide()
	closed.emit()


func set_pad(pad: bool) -> void:
	var back := ("    B  back" if pad else "    Esc  back") if _playing or _back != null else ""
	_hint.text = ("Stick or D-pad  choose    A  pick" if pad else "Arrows or mouse  choose    Enter  pick") + back


func _hide() -> void:
	active = false
	visible = false
	get_viewport().gui_release_focus()


func _input(event: InputEvent) -> void:
	if not active:
		return
	var chosen := get_viewport().gui_get_focus_owner()
	if event.is_action_pressed("ui_cancel") and (_back != null or _playing):
		get_viewport().set_input_as_handled()
		if _back != null:
			(_back as Callable).call()
		else:
			close()
	elif chosen and chosen.has_meta("sideways"):
		for step: Array in [["ui_left", -1], ["ui_right", 1]]:
			if event.is_action_pressed(step[0]):
				chosen.get_meta("sideways").call(step[1])
				get_viewport().set_input_as_handled()


func _add(text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.custom_minimum_size.y = 58
	made.add_theme_font_size_override("font_size", 28)
	for look: String in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(Hud.PAPER, 0.08)
		box.set_corner_radius_all(8)
		box.content_margin_left = 20
		made.add_theme_stylebox_override(look, box)
	# The usual focus box covers the words, so the button itself is painted instead.
	made.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	made.focus_entered.connect(_paint.bind(made, true))
	made.focus_exited.connect(_paint.bind(made, false))
	_paint(made, false)
	# One highlight, whether you use the stick or the mouse.
	made.mouse_entered.connect(func() -> void:
		if not made.disabled:
			made.grab_focus())
	if action.is_valid():
		made.pressed.connect(action)
	_list.add_child(made)
	return made


func _paint(button: Button, chosen: bool) -> void:
	for look: String in ["normal", "hover", "pressed"]:
		(button.get_theme_stylebox(look) as StyleBoxFlat).bg_color = HIGHLIGHT if chosen else Color(Hud.PAPER, 0.08)
	for shade: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(shade, Hud.INK if chosen else Hud.PAPER)
