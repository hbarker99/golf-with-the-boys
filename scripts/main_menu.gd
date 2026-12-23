class_name MainMenu
extends CanvasLayer
## The list of courses, drawn over whichever course is loaded.

signal course_picked(course_name: String)
signal closed
signal restart_pressed
signal quit_pressed
signal clock_switched(on: bool)

const HIGHLIGHT := Color("f0b429")
const WIDTH := 460.0

var active := false

var _list: VBoxContainer
var _hint: Label
var _playing := false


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
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 18)
	_hint.add_theme_color_override("font_color", Color(Hud.PAPER, 0.7))
	column.add_child(_hint)


## Each course is {"file", "title"}, with an empty title if its file is broken.
## `playing` offers a way back to the game you left.
func open(courses: Array[Dictionary], current: String, playing: bool, new_version: bool, clock_on: bool) -> void:
	active = true
	visible = true
	_playing = playing
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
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
	var clock := _add(_clock_text(clock_on), Callable())
	clock.pressed.connect(func() -> void:
		var on := clock.text != _clock_text(true)
		clock.text = _clock_text(on)
		clock_switched.emit(on))
	var quit := _add("Quit", func() -> void: quit_pressed.emit())
	(first if first else quit).grab_focus()


func _clock_text(on: bool) -> String:
	return "Shot clock when testing: %s" % ("on" if on else "off")


func close() -> void:
	_hide()
	closed.emit()


func set_pad(pad: bool) -> void:
	var back := ("    B  back" if pad else "    Esc  back") if _playing else ""
	_hint.text = ("Stick or D-pad  choose    A  pick" if pad else "Arrows or mouse  choose    Enter  pick") + back


func _hide() -> void:
	active = false
	visible = false
	get_viewport().gui_release_focus()


func _input(event: InputEvent) -> void:
	if active and _playing and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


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
