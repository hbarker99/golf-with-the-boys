class_name MenuStyle
## How everything in the menus is drawn: letters, buttons, rows and coins.

const INK := Color("22262d")
const PAPER := Color("f3f1ea")
const GOLD := Color("f0b429")
const CORAL := Color("e4513b")
const SLATE := Color("343a44")
const QUIET := Color("c9ccd2")

static var _fonts := {}


static func title_font() -> Font:
	return preload("res://menu/title.ttf")


static func font(weight := 500) -> Font:
	if not _fonts.has(weight):
		var made := FontVariation.new()
		made.base_font = preload("res://menu/text.ttf")
		made.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = made
	return _fonts[weight]


static func box(color: Color, radius := 10, across := 0, down := 0) -> StyleBoxFlat:
	var made := StyleBoxFlat.new()
	made.bg_color = color
	made.set_corner_radius_all(radius)
	made.content_margin_left = across
	made.content_margin_right = across
	made.content_margin_top = down
	made.content_margin_bottom = down
	made.anti_aliasing_size = 0.6
	return made


static func panel(parent: Node, color := INK, radius := 16, across := 26, down := 18) -> PanelContainer:
	var made := PanelContainer.new()
	made.add_theme_stylebox_override("panel", box(color, radius, across, down))
	parent.add_child(made)
	return made


static func text(parent: Node, words: String, size := 20, weight := 500, color := PAPER) -> Label:
	var made := Label.new()
	made.text = words
	made.add_theme_font_override("font", font(weight))
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made


static func title(parent: Node, words: String, size := 50) -> Label:
	var made := text(parent, words, size)
	made.add_theme_font_override("font", title_font())
	made.add_theme_constant_override("line_spacing", -8)
	return made


static func column(parent: Node, gap := 8) -> VBoxContainer:
	var made := VBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	parent.add_child(made)
	return made


static func line(parent: Node, gap := 12) -> HBoxContainer:
	var made := HBoxContainer.new()
	made.add_theme_constant_override("separation", gap)
	parent.add_child(made)
	return made


static func gap(parent: Node) -> Control:
	var made := Control.new()
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.size_flags_vertical = Control.SIZE_EXPAND_FILL
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made


static func coins(parent: Node, words: String, size := 20, back := INK) -> PanelContainer:
	var made := panel(parent, back, 99, 0, 3)
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inside := made.get_theme_stylebox("panel") as StyleBoxFlat
	inside.content_margin_left = 6
	inside.content_margin_right = 14
	var row := line(made, 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot := Coin.new()
	dot.custom_minimum_size = Vector2.ONE * size * 1.2
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(dot)
	text(row, words, size, 700)
	return made


## A little flat picture of somebody's ball.
static func chip(parent: Node, look: Dictionary, size := 34.0) -> Chip:
	var made := Chip.new()
	made.look = look
	made.custom_minimum_size = Vector2.ONE * size
	made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made


## The flat picture itself, drawn on whatever asks.
static func draw_ball(on: CanvasItem, look: Dictionary, r: float) -> void:
	var middle := Vector2(r, r)
	on.draw_circle(middle, r, Color(look.color), true, -1.0, true)
	if look.pattern == "Plain":
		return
	var band := PackedVector2Array()
	for side: float in [0.0, PI]:
		for i in 13:
			band.append(middle + Vector2.from_angle(side + lerpf(-0.32, 0.32, i / 12.0)) * r)
	on.draw_colored_polygon(band, Color(look.second))


## Only one highlight, whether you use the stick or the mouse. `says` is what the
## button is called where it has no words of its own.
static func button(parent: Node, words: String, action := Callable(), back := INK, ink := PAPER, size := 20) -> Button:
	var made := Button.new()
	made.text = words
	made.set_meta("says", words)
	made.add_theme_font_override("font", font(700))
	made.add_theme_font_size_override("font_size", size)
	made.custom_minimum_size.y = size * 2.5
	parent.add_child(made)
	dress(made, box(back, 10, 24, 8), box(GOLD, 10, 24, 8), ink, INK)
	if action.is_valid():
		made.pressed.connect(action)
	return made


static func dress(made: Button, plain: StyleBox, chosen: StyleBox, ink := PAPER, chosen_ink := INK) -> void:
	made.set_meta("looks", [plain, chosen, ink, chosen_ink])
	made.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if not made.has_meta("wired"):
		made.set_meta("wired", true)
		made.focus_entered.connect(func() -> void: paint(made, true))
		made.focus_exited.connect(func() -> void: paint(made, false))
		made.mouse_entered.connect(func() -> void:
			if not made.disabled and made.focus_mode != Control.FOCUS_NONE:
				made.grab_focus())
	paint(made, made.has_focus())


static func paint(made: Button, chosen: bool) -> void:
	var looks: Array = made.get_meta("looks")
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		made.add_theme_stylebox_override(state, looks[1] if chosen else looks[0])
	for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		made.add_theme_color_override(state, looks[3] if chosen else looks[2])
	made.add_theme_color_override("font_disabled_color", Color(looks[2], 0.35))
	for part in made.find_children("*", "Label", true, false):
		if part.has_meta("follows"):
			(part as Label).add_theme_color_override("font_color", looks[3] if chosen else looks[2])
	for part in made.find_children("*", "Control", true, false):
		if part is Bar:
			part.color = looks[3] if chosen else looks[2]
			part.queue_redraw()


## Something you can switch on, with a dot that fills in.
static func toggle(parent: Node, words: String, on: bool, changed: Callable) -> Button:
	var made := button(parent, words, Callable(), SLATE, PAPER, 19)
	made.custom_minimum_size.y = 44
	for each: String in ["plain", "chosen"]:
		var back := box(SLATE if each == "plain" else GOLD, 22, 20, 6)
		back.content_margin_left = 44
		made.get_meta("looks")[0 if each == "plain" else 1] = back
	paint(made, false)
	made.set_meta("on", on)
	made.draw.connect(func() -> void:
		var at := Vector2(25, made.size.y / 2.0)
		var ink: Color = INK if made.has_focus() else PAPER
		if made.get_meta("on"):
			made.draw_circle(at, 7.5, INK if made.has_focus() else GOLD, true, -1.0, true)
		made.draw_circle(at, 7.5, ink, false, 2.0, true))
	made.pressed.connect(func() -> void:
		made.set_meta("on", not made.get_meta("on"))
		made.queue_redraw()
		changed.call(made.get_meta("on")))
	return made


## A setting: its name, and a value to change with left and right.
static func row(parent: Node, name: String, step: Callable) -> Button:
	var made := button(parent, "", Callable(), SLATE)
	made.set_meta("says", name)
	made.set_meta("sideways", step)
	made.custom_minimum_size.y = 50
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.pressed.connect(func() -> void:
		var side := -1 if made.get_local_mouse_position().x < made.size.x * 0.6 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 1
		step.call(side))
	made.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	var inside := line(made, 0)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.offset_left = 20
	inside.offset_right = -16
	var called := text(inside, name)
	called.custom_minimum_size.x = 235
	_follow(called)
	_follow(text(inside, "\u25c0", 15))
	var value := line(inside, 10)
	value.name = "Value"
	value.alignment = BoxContainer.ALIGNMENT_CENTER
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_follow(text(inside, "\u25b6", 15))
	paint(made, false)
	return made


## `value` is words, or a number out of 10 to draw as a bar. A price shows as coins.
static func set_value(made: Button, value: Variant, price := 0) -> void:
	var holder := made.find_child("Value", true, false)
	for old in holder.get_children():
		holder.remove_child(old)
		old.queue_free()
	if value is String:
		_follow(text(holder, value, 20, 700))
	else:
		var bar := Bar.new()
		bar.value = value
		bar.custom_minimum_size = Vector2(164, 22)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(bar)
	if price > 0:
		coins(holder, str(price), 17)
	made.set_meta("value", value)
	paint(made, made.has_focus())


static func _follow(label: Label) -> void:
	label.set_meta("follows", true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL


class Coin:
	extends Control

	func _draw() -> void:
		var r := size.x / 2.0
		draw_circle(size / 2.0, r, Color("f6be35"), true, -1.0, true)
		draw_circle(size / 2.0, r * 0.68, Color("c98a12"), true, -1.0, true)
		draw_circle(size / 2.0, r * 0.52, Color("ffdf7c"), true, -1.0, true)


class Chip:
	extends Control
	var look := {}

	func _draw() -> void:
		MenuStyle.draw_ball(self, look, size.x / 2.0)


class Bar:
	extends Control
	var value := 0
	var color := Color.WHITE

	func _draw() -> void:
		for i in 10:
			draw_rect(Rect2(i * 16.6, 0, 13, size.y), Color(color, 1.0 if i < value else 0.22))


## A round button in one colour.
class Swatch:
	extends Button
	var color := Color.WHITE
	var on := false

	func _init() -> void:
		custom_minimum_size = Vector2.ONE * 38
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)

	func _draw() -> void:
		var middle := size / 2.0
		if has_focus():
			draw_circle(middle, 21, GOLD, true, -1.0, true)
			draw_circle(middle, 17, SLATE, true, -1.0, true)
		if on:
			draw_circle(middle, 17, PAPER, true, -1.0, true)
		draw_circle(middle, 14, color, true, -1.0, true)
		draw_circle(middle, 14, Color(1, 1, 1, 0.18), false, 1.0, true)
