class_name Hud
extends CanvasLayer
## Power slider, shot numbers, button help and the live tuning panel.

signal repeat_pressed

const INK := Color("22262d")
const PAPER := Color("f3f1ea")
const HEAT: Array[Color] = [Color("7cc48a"), Color("e8c14f"), Color("e8903f"), Color("dd4b3e")]

var power_bar: PowerBar
var panel: PanelContainer
var _shot: Label
var _numbers: Label
var _help: Label
var _toast: Label
var _toast_left := 0.0
var _sliders := {}
var _first: Control


class PowerBar extends Control:
	## Four even sections. They only differ in what each step is worth.
	var step := 10:
		set(value):
			step = value
			queue_redraw()

	func _draw() -> void:
		var gap := 8.0
		var section_width := (size.x - gap * 3) / 4.0
		var per := PowerCurve.STEPS_PER_SECTION
		var tick := section_width / per
		for section in 4:
			var left := section * (section_width + gap)
			draw_rect(Rect2(left - 3, -3, section_width + 6, size.y + 6), Color(Hud.INK, 0.8))
			for i in per:
				var lit := section * per + i < step
				var color := Hud.HEAT[section] if lit else Color(1, 1, 1, 0.14)
				draw_rect(Rect2(left + i * tick + 1, 0, tick - 2, size.y), color)


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	power_bar = PowerBar.new()
	root.add_child(power_bar)
	_anchor(power_bar, 0.5, 1.0, Rect2(-330, -62, 660, 30))
	_shot = _text(root, 30, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(_shot, 0.5, 1.0, Rect2(-500, -116, 1000, 42))
	_numbers = _text(root, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_anchor(_numbers, 0.0, 0.0, Rect2(28, 22, 520, 160))
	_help = _text(root, 18, HORIZONTAL_ALIGNMENT_LEFT)
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_anchor(_help, 0.0, 1.0, Rect2(28, -400, 430, 374))
	_toast = _text(root, 40, HORIZONTAL_ALIGNMENT_CENTER)
	_anchor(_toast, 0.5, 0.0, Rect2(-600, 120, 1200, 120))
	_build_panel(root)


func _process(delta: float) -> void:
	_toast_left -= delta
	_toast.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0)


func set_shot(text: String) -> void:
	_shot.text = text


func set_numbers(text: String) -> void:
	_numbers.text = text


func set_help(text: String) -> void:
	_help.text = text


func toast(text: String, seconds := 2.2) -> void:
	_toast.text = text
	_toast_left = seconds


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


func _build_panel(root: Control) -> void:
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK, 0.94)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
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
	caption.custom_minimum_size = Vector2(205, 38)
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


func _button(parent: Control, text: String, action: Callable) -> void:
	var made := Button.new()
	made.text = text
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.custom_minimum_size.y = 38
	made.pressed.connect(action)
	parent.add_child(made)
