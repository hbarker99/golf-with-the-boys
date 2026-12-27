class_name Hud
extends CanvasLayer
## Power, the clock, messages, and the live tuning panel. What goes with one player's
## go, such as their flag and everyone's shots, is in `turn`.

signal restart_pressed
signal menu_pressed

const INK := Color("22262d")
const PAPER := Color("f3f1ea")
const S := preload("res://scripts/menu/style.gd")
const HEAT: Array[Color] = [Color("7cc48a"), Color("e8c14f"), Color("e8903f"), Color("dd4b3e")]

var power_bar: PowerBar
var turn: TurnScreen
var panel: PanelContainer
var crosshair: Label
var _shot: Label
var _numbers: Label
var _help: Label
var _clock: Label
var _clock_box: PanelContainer
var _clock_note: Label
var _panic: Label
var _board: PanelContainer
var _toast: Label
var _toast_box: PanelContainer
var _toast_left := 0.0
var _news: Label
var _restart: Button
var _sliders := {}
var _first: Control


class PowerBar extends Control:
	## A smooth slider drawn as four even sections, with what to press on either side.
	const STICK := 24.0
	var pad := true:
		set(value):
			if value != pad:
				pad = value
				queue_redraw()
	## On a phone there is nothing to press but the bar itself.
	var touch := false:
		set(value):
			if value != touch:
				touch = value
				queue_redraw()
	var fill := 0.0:
		set(value):
			if value != fill:
				fill = value
				queue_redraw()
	var _shake := 0.0

	## For when there is no power yet: look here.
	func nudge() -> void:
		_shake = 1.0

	func _process(delta: float) -> void:
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta * 2.0)
			queue_redraw()

	func _draw() -> void:
		var off := sin(_shake * 28.0) * 14.0 * _shake
		draw_set_transform(Vector2(off, 0))
		var middle := size.y / 2.0
		Glyphs.box(self, Rect2(Vector2.ZERO, size), S.INK, 22)
		var stick := 0.0 if touch else Glyphs.stick_width(STICK, false, pad)
		if not touch:
			Glyphs.stick(self, Vector2(24 + stick / 2.0, middle), STICK, false, pad)
		var ready_to_go := 1.0 if fill > 0.0 else 0.35
		var word := Glyphs.width("Hit", 30, S.font(800))
		var button := 0.0 if touch else Glyphs.hit_width(29.0, pad)
		var right := size.x - 26.0
		draw_set_transform(Vector2(off, 0))
		Glyphs.words(self, Vector2(right, middle + 11), "Hit", 30, Color(S.PAPER, ready_to_go), HORIZONTAL_ALIGNMENT_RIGHT, S.font(800))
		right -= word + 14.0 + button
		if not touch:
			Glyphs.hit(self, Vector2(right + button / 2.0, middle), 29.0, pad)
		if fill <= 0.0 and not touch:
			# Not yet.
			Glyphs.box(self, Rect2(right - 2, middle - 31, button + 4, 62), Color(S.INK, 0.6), 0)
		var left := 24.0 + stick + (0.0 if touch else 24.0)
		var gap := 8.0
		var wide := (right - 24.0 - left - gap * (PowerCurve.SECTIONS - 1)) / PowerCurve.SECTIONS
		for section in PowerCurve.SECTIONS:
			var bar := Rect2(left + section * (wide + gap), middle - 20, wide, 40)
			var full := clampf(fill * PowerCurve.SECTIONS - section, 0.0, 1.0)
			draw_rect(bar, Color(1, 1, 1, 0.14))
			draw_rect(Rect2(bar.position, Vector2(wide * full, bar.size.y)), Hud.HEAT[section])


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	power_bar = PowerBar.new()
	root.add_child(power_bar)
	power_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(power_bar, 0.5, 1.0, Rect2(-540, -120, 1080, 92))
	_shot = _text(root, 30, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(_shot, 0.5, 1.0, Rect2(-500, -174, 1000, 42))
	_numbers = _text(root, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_anchor(_numbers, 0.0, 0.0, Rect2(28, 22, 520, 160))
	_help = _text(root, 18, HORIZONTAL_ALIGNMENT_LEFT)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_anchor(_help, 0.0, 1.0, Rect2(28, -560, 430, 400))
	_clock_box = S.panel(root, S.INK, 14, 20, 8)
	_clock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_anchor(_clock_box, 1.0, 0.0, Rect2(-28, 24, 0, 0))
	var clock_line := S.line(_clock_box, 12)
	clock_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock = S.text(clock_line, "", 38, 800)
	_clock_note = S.text(clock_line, "starts\nwhen you do", 18, 500, S.QUIET)
	_clock_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clock_note.add_theme_constant_override("line_spacing", -2)
	_panic = _text(root, 150, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(_panic, 0.5, 0.0, Rect2(-200, 190, 400, 200))
	_panic.modulate = HEAT[3]
	_panic.add_theme_font_override("font", S.title_font())
	_panic.add_theme_constant_override("outline_size", 24)
	_panic.visible = false
	turn = TurnScreen.new()
	root.add_child(turn)
	_toast_box = S.panel(root, S.INK, 14, 24, 10)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_anchor(_toast_box, 0.5, 0.0, Rect2(0, 92, 0, 0))
	_toast = S.text(_toast_box, "", 28, 700)
	crosshair = _text(root, 34, HORIZONTAL_ALIGNMENT_CENTER)
	crosshair.text = "+"
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_anchor(crosshair, 0.5, 0.5, Rect2(-40, -40, 80, 80))
	crosshair.visible = false
	_news = _text(root, 21, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(_news, 0.5, 0.0, Rect2(-500, 22, 1000, 32))
	_board = PanelContainer.new()
	_board.add_theme_stylebox_override("panel", _backing())
	var middle := CenterContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	middle.offset_bottom = -120
	middle.add_child(_board)
	_board.visible = false
	_build_panel(root)


func _process(delta: float) -> void:
	_toast_left -= delta
	_toast_box.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0)
	_toast_box.visible = _toast_left > 0.0 and not _toast.text.is_empty()


func set_shot(text: String) -> void:
	_shot.text = text


func set_numbers(text: String) -> void:
	_numbers.text = text


func set_help(text: String) -> void:
	_help.text = text


## Thinking time left, in seconds. Below zero hides it. It fades while it isn't running,
## and says so while it is `waiting` for somebody to take the controller.
func set_clock(left: float, running: bool, waiting := false) -> void:
	_clock_box.visible = left >= 0.0 and not panel.visible
	var seconds := ceili(left)
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	_clock.modulate = PAPER if seconds > 30 else (HEAT[1] if seconds > 10 else HEAT[3])
	_clock_note.visible = waiting
	_clock_box.modulate.a = 1.0 if running or waiting or seconds == 0 else 0.55
	# It only ever grows by itself.
	_clock_box.size = Vector2.ZERO


## The last few seconds for one shot, in the middle of the screen. 0 hides it.
func set_panic(seconds: int) -> void:
	_panic.visible = seconds > 0
	_panic.text = str(seconds)


## Takes away anything that belongs to the moment, such as when the scores come up.
func clear() -> void:
	toast("", 0.0)
	turn.hush()
	turn.taken()


## The scores, as rows of words with the headings first, and something to say below.
func show_board(title: String, table: Array, colors: Array[Color], words: String) -> void:
	hide_board()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	_board.add_child(column)
	_text(column, 44, HORIZONTAL_ALIGNMENT_CENTER).text = title
	var grid := GridContainer.new()
	grid.columns = (table[0] as Array).size()
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(grid)
	for i in table.size():
		for j in grid.columns:
			var cell := _text(grid, 20 if i == 0 else 28, HORIZONTAL_ALIGNMENT_LEFT if j == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
			cell.text = str(table[i][j])
			cell.size_flags_horizontal = Control.SIZE_FILL
			if i > 0 and j == 0:
				cell.add_theme_color_override("font_color", colors[i - 1])
	if not words.is_empty():
		var said := _text(column, 24, HORIZONTAL_ALIGNMENT_CENTER)
		said.text = words
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.custom_minimum_size.x = 760
	_board.visible = true


func hide_board() -> void:
	_board.visible = false
	for old in _board.get_children():
		_board.remove_child(old)
		old.queue_free()


func toast(text: String, seconds := 2.2) -> void:
	_toast.text = text
	_toast_left = seconds
	_toast_box.size = Vector2.ZERO


## A line that stays until something changes, such as a new version being ready.
func set_news(text: String) -> void:
	_news.text = text


func offer_restart() -> void:
	_restart.visible = true
	set_news("New version ready. Press F5, or pick \"Restart\" in the menu.")


func restart_waiting() -> bool:
	return _restart.visible


func panel_open() -> bool:
	return panel.visible


func toggle_panel() -> void:
	panel.visible = not panel.visible
	_help.visible = not panel.visible
	if panel.visible:
		_first.grab_focus()
	else:
		get_viewport().gui_release_focus()


func _anchor(control: Control, x: float, y: float, rect: Rect2) -> void:
	control.anchor_left = x
	control.anchor_right = x
	control.anchor_top = y
	control.anchor_bottom = y
	control.offset_left = rect.position.x
	control.offset_top = rect.position.y
	control.offset_right = rect.end.x
	control.offset_bottom = rect.end.y


func _text(parent: Node, font_size: int, align: HorizontalAlignment) -> Label:
	var made := Label.new()
	made.horizontal_alignment = align
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.add_theme_font_size_override("font_size", font_size)
	made.add_theme_color_override("font_color", PAPER)
	made.add_theme_color_override("font_outline_color", INK)
	made.add_theme_constant_override("outline_size", 8)
	parent.add_child(made)
	return made


func _backing() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK, 0.94)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	return style


func _build_panel(root: Control) -> void:
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _backing())
	root.add_child(panel)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -480
	panel.offset_right = -20
	panel.offset_top = 20
	panel.offset_bottom = -20
	panel.visible = false

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	var title := Label.new()
	title.text = "Tuning"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	var hint := Label.new()
	hint.text = "Up and down to choose, left and right to change.\nX or Enter hits the same shot again."
	hint.add_theme_color_override("font_color", Color(PAPER, 0.7))
	column.add_child(hint)
	_button(column, "Main menu", func() -> void: menu_pressed.emit())
	_restart = _button(column, "Restart into the new version", func() -> void: restart_pressed.emit())
	_restart.visible = false
	for spec in Tuning.SPECS:
		_add_slider(column, spec)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	column.add_child(buttons)
	_button(buttons, "Save and copy", func() -> void:
		DisplayServer.clipboard_set(Tuning.summary())
		toast("Saved and copied. Paste it into the chat." if Tuning.save() else "Copied, but saving failed."))
	_button(buttons, "Back to defaults", func() -> void:
		Tuning.reset()
		_refresh())


func _add_slider(column: Control, spec: Array) -> void:
	var row := HBoxContainer.new()
	var caption := Label.new()
	caption.text = spec[1]
	caption.custom_minimum_size = Vector2(205, 33)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	var number := Label.new()
	number.add_theme_color_override("font_color", HEAT[1])
	number.custom_minimum_size.x = 48
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(row)
	var slider := HSlider.new()
	slider.min_value = spec[2]
	slider.max_value = spec[3]
	slider.step = spec[4]
	slider.value = Tuning.value(spec[0])
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_FILL
	row.add_child(slider)
	row.add_child(number)
	number.text = String.num(slider.value, 2)
	slider.focus_entered.connect(func() -> void: caption.add_theme_color_override("font_color", HEAT[1]))
	slider.focus_exited.connect(func() -> void: caption.remove_theme_color_override("font_color"))
	slider.value_changed.connect(func(value: float) -> void:
		number.text = String.num(value, 2)
		Tuning.set_value(spec[0], value)
		power_bar.queue_redraw())
	_sliders[spec[0]] = slider
	if _first == null:
		_first = slider


func _refresh() -> void:
	for key in _sliders:
		_sliders[key].value = Tuning.value(key)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.custom_minimum_size.y = 38
	made.pressed.connect(action)
	parent.add_child(made)
	return made
