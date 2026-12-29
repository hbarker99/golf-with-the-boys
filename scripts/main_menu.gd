class_name MainMenu
extends CanvasLayer
## The front of the game: a toy island with every world on it. Each choice on the
## first page is a flag, and your ball putts itself in. The pages here only decide
## things and send a signal. The game does the rest.

signal course_picked(course_name: String)
signal closed
signal restart_pressed
signal quit_pressed
signal clock_switched(on: bool)
signal round_picked(options: Dictionary)
## Somebody's ball looks different now, or a setting has changed.
signal looks_changed
signal settings_changed
## The island is only made when it is first needed, and it is empty until the next frame.
signal isle_made(isle: Isle)

const S := preload("res://scripts/menu/style.gd")
## What players see. The name in project.godot stays as it was, because Windows keeps
## the coins, the results and the settings in a folder of that name.
const TITLE := "Golf with the Gang"
const FLAGS: Array[String] = ["Local", "Online", "Your ball", "Results", "Settings", "Quit"]
const PAGES: Array[String] = ["who", "online", "ball", "results", "settings", "quit"]
const ABOUT: Array[String] = [
	"Everyone on one sofa, passing one controller. Somebody will be blamed.",
	"Play with the gang from separate sofas, all blaming the same internet.",
	"Dress it up and spend your winnings. It won\u2019t play any better.",
	"Who won, who didn\u2019t, and how long ago you should have let it go.",
	"Sound and picture. Your golf can\u2019t be adjusted here.",
	"Leave them to it."]
const BACK := {"menu": "splash", "guest": "who", "who": "menu", "where": "who", "online": "menu", "results": "menu", "settings": "menu", "quit": "menu", "ball": "menu"}
## Pages next to each other on the island. The camera flies between them. Anywhere
## else, a circle closes over the picture, like dropping into a hole.
const NEAR := [["splash", "menu"], ["menu", "quit"], ["who", "where"], ["who", "guest"]]
## Which courses make up each world, by the start of their file names, in playing order.
const WORLDS := [
	["lava", "Lava", ["switchbacks", "dungeon", "castle-dungeon", "volcano"]],
	["pier", "Seaside pier", ["seaside-pier"]],
	["site", "Building site", ["building-site"]],
	["neon", "Neon", ["neon"]],
	["planets", "Mini planets", ["mini-planets"]],
	["office", "Office", ["office"]],
	["water", "Underwater", ["underwater"]],
	["lincoln", "Lincoln", ["lincoln_"]],
	["other", "Everything else", [""]]]
## Rounds with their own card: which picture it has, and exactly these holes in this
## order. They can have holes that are left out of the worlds. Picking one lets go of
## everything else. Without all of its holes there is no card.
const ROUNDS := [
	["lincoln-full", "Full Lincoln", "lincoln", ["lincoln_1b-steep-hill-pinball", "lincoln_2-castle-square",
		"lincoln_3-castle-yard", "lincoln_4-prison-chapel", "lincoln_5b-castle-dungeon-moonlight",
		"lincoln_6-castle-walls", "lincoln_7-cathedral-tower", "lincoln_6b-nave-boss"]]]
const ROWS := {"pattern": "Pattern", "trail": "Trail", "hat": "Hat", "sink": "When it goes in"}
const DETAIL: Array[String] = ["Low", "Medium", "High"]
const TOURS: Array[String] = ["Every hole", "Never"]
## Half of the circle's way, closing or opening.
const IRIS := 0.32
const LETTERS := Purse.LETTERS
## The green of a light that says all is well.
const GOOD := Color("7cc48a")
const HOLD := 0.38
const REPEAT := 0.12

var active := false
var purse := Purse.new()
## Everyone who joined from another device.
var guests := Guests.new(purse)
## Skips the putt and the circle, for tests and for anyone in a hurry.
var quick := false

var _page := ""
var _root: Control
var _picture: TextureRect
var _holder: Control
var _hints: HBoxContainer
var _circle: ColorRect
var _isle: Isle
var _playing := false
var _new_version := false
var _clock_on := false
var _pad := false
var _current := ""
var _courses: Array[Dictionary] = []
var _options := {}
## The worlds there are courses for: {"key", "title", "holes"}, each hole with its
## file, title, and whether it is only for testing.
var _worlds: Array[Dictionary] = []
var _world := 0
var _editing := 0
## The device somebody is being asked about.
var _asking := ""
var _from := "menu"
## The look being tried on, while some of it hasn't been paid for.
var _trying := {}
var _note := ""
var _going := -1.0
var _opening := -1.0
var _then := Callable()
var _putt_to := ""
var _held := Vector2.ZERO
var _held_for := 0.0
var _parts := {}


func _ready() -> void:
	layer = 5
	visible = false
	guests.changed.connect(_guests_changed)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_picture = TextureRect.new()
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_picture)
	_holder = Control.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_holder)
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", 10)
	_hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hints.offset_left = 44
	_hints.offset_bottom = -26
	_root.add_child(_hints)
	_circle = ColorRect.new()
	_circle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_circle.visible = false
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform vec2 middle = vec2(0.5);
uniform float wide = 1.7;
uniform float radius = 2.0;
void fragment() {
	float away = length((UV - middle) * vec2(wide, 1.0));
	COLOR = vec4(0.047, 0.082, 0.063, smoothstep(radius - 0.003, radius, away));
}
"""
	var paint := ShaderMaterial.new()
	paint.shader = shader
	_circle.material = paint
	_root.add_child(_circle)


## The island, made the first time somebody wants to see it.
func isle() -> Isle:
	if _isle == null:
		_isle = Isle.new()
		add_child(_isle)
		_isle.detail = purse.settings.detail
		_picture.texture = _isle.get_texture()
		_isle.looks = _playing_looks()
		isle_made.emit(_isle)
	return _isle


## Each course is {"file", "title", "testing"}, with an empty title if its file is
## broken. `playing` offers a way back to the game you left.
func open(courses: Array[Dictionary], current: String, playing: bool, new_version: bool, clock_on: bool, round_options := {}) -> void:
	active = true
	visible = true
	_playing = playing
	_new_version = new_version
	_clock_on = clock_on
	_courses = courses
	_current = current
	_options = round_options.duplicate(true)
	_sort_worlds()
	if purse.fresh:
		purse.fresh = false
		# Names typed in before there was an island.
		var old: Array = _options.get("names", [])
		for i in mini(old.size(), Purse.PLAYERS):
			purse.names[i] = str(old[i]).left(LETTERS)
	if not _whole().is_empty():
		_options.holes = _files(_whole())
	else:
		_options.erase("whole")
		_keep_playable()
	_options.get_or_add("clock", true)
	_options.get_or_add("bump", true)
	var first := _isle == null
	isle().wake(true)
	_isle.picked = 0
	_show_page("splash" if first and not playing else "menu")


## Lets go of holes that aren't there any more. With none left, it's a whole world.
func _keep_playable() -> void:
	var picked: Array = _options.get("holes", [])
	_options.holes = picked.filter(func(file: Variant) -> bool:
		return _courses.any(func(each: Dictionary) -> bool: return each.file == file and each.title and not each.testing))
	if _options.holes.is_empty():
		for each in _worlds:
			_options.holes = _playable(each)
			if not _options.holes.is_empty():
				break


func close() -> void:
	_hide()
	closed.emit()


func set_pad(pad: bool) -> void:
	if pad != _pad:
		_pad = pad
		_write_hints()


func _hide() -> void:
	active = false
	visible = false
	_stop_moving()
	if _isle:
		_isle.wake(false)
	get_viewport().gui_release_focus()


func _playing_looks() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for each in _everyone():
		all.append(each.look)
	return all


# --- Going from page to page ----------------------------------------------

func _go(to: String, focus := "") -> void:
	if _busy():
		return
	if quick or NEAR.any(func(pair: Array) -> bool: return _page in pair and to in pair):
		_show_page(to, focus, true)
		return
	var at := Vector2(0.5, 0.5)
	if _page == "menu":
		var flag := Isle.FLAGS[_isle.picked]
		at = _isle.on_screen(Vector3(flag.x, Isle.GREEN, flag.y))
	(_circle.material as ShaderMaterial).set_shader_parameter("middle", at)
	_then = _show_page.bind(to, focus)
	_going = 0.0


func _busy() -> bool:
	return _going >= 0.0 or not _putt_to.is_empty()


## Pressing again gets there at once.
func _hurry() -> void:
	if not _putt_to.is_empty():
		_putt_over()
	if _going >= 0.0:
		_arrive()
		_opening = -1.0
		_circle.visible = false


func _arrive() -> void:
	_going = -1.0
	_opening = 0.0
	var then := _then
	_then = Callable()
	then.call()


func _putt_over() -> void:
	var to := _putt_to
	_putt_to = ""
	_isle.end_putt()
	_go(to)


func _stop_moving() -> void:
	_going = -1.0
	_opening = -1.0
	_then = Callable()
	_putt_to = ""
	_circle.visible = false
	if _isle:
		_isle.end_putt()


func _pick_flag(i: int) -> void:
	if _busy():
		return
	_isle.picked = i
	_putt_to = PAGES[i]
	_isle.putt()
	if quick:
		_putt_over()


func _go_back() -> void:
	if _page == "splash":
		return
	if _page == "menu" and _playing:
		close()
	elif _page == "ball":
		_trying = {}
		_go(_from, "player%d" % _editing if _from == "who" else "")
	else:
		_go(BACK[_page])


func _show_page(to: String, focus := "", fly := false) -> void:
	if to == "ball" and _page != "ball":
		_from = "who" if _page == "who" else "menu"
		_editing = _editing if _page == "who" else 0
		_trying = {}
		_note = ""
	_page = to
	_isle.look({"quit": "menu", "guest": "who"}.get(to, to), fly)
	_draw_page(focus)


## Builds the page again from scratch. `focus` is the name of what to have picked.
func _draw_page(focus := "") -> void:
	var old := get_viewport().gui_get_focus_owner()
	if focus.is_empty() and old and _holder.is_ancestor_of(old) and old.has_meta("key"):
		focus = old.get_meta("key")
	for each in _holder.get_children():
		_holder.remove_child(each)
		each.queue_free()
	_parts = {}
	_isle.looks = _playing_looks()
	_isle.hopping = -1
	call("_page_" + _page)
	_write_hints()
	var target: Control = _parts.get(focus)
	if target == null or (target is Button and target.disabled):
		target = _parts.get("first")
	if target:
		target.grab_focus()
	_place_on_island()


## Remembers a button by name, so that it can be found and picked again.
func _name(made: Control, key: String) -> Control:
	made.set_meta("key", key)
	_parts[key] = made
	return made


func _write_hints() -> void:
	for old in _hints.get_children():
		_hints.remove_child(old)
		old.queue_free()
	if _page in ["splash", ""]:
		return
	var says := [["Stick" if _pad else "Arrows", "change" if _page in ["ball", "settings"] else "choose"], ["A" if _pad else "Enter", "pick"]]
	if _page != "menu" or _playing:
		says.append(["B" if _pad else "Esc", "back"])
	if _page == "menu" and not _playing and not _title_of(_current).is_empty():
		says.append(["X" if _pad else "P", "straight to %s" % _title_of(_current)])
	for each: Array in says:
		var back := S.panel(_hints, Color(S.INK, 0.88), 8, 10, 4)
		var line := S.line(back, 8)
		S.text(line, each[0], 16, 800, S.GOLD)
		S.text(line, each[1], 16, 500)


func _title_of(file: String) -> String:
	for each in _courses:
		if each.file == file:
			return short(each.title)
	return ""


# --- Every frame ----------------------------------------------------------

func _process(delta: float) -> void:
	if not active:
		return
	_repeat(delta)
	if not _putt_to.is_empty() and not _isle.putting():
		_putt_over()
	if _going >= 0.0:
		_going += minf(delta, 0.05) / IRIS
		if _going >= 1.0:
			_arrive()
	elif _opening >= 0.0:
		_opening += minf(delta, 0.05) / IRIS
		if _opening >= 1.0:
			_opening = -1.0
	_circle.visible = _going >= 0.0 or _opening >= 0.0
	var share := 1.0 - _going if _going >= 0.0 else _opening
	var paint := _circle.material as ShaderMaterial
	paint.set_shader_parameter("wide", _root.size.x / maxf(1.0, _root.size.y))
	paint.set_shader_parameter("radius", maxf(0.0, share) ** 2 * 2.1)
	_place_on_island()


## Buttons that belong to something on the island follow it about.
func _place_on_island() -> void:
	if _page == "menu":
		for i in FLAGS.size():
			var spot := _isle.flag_rect(i)
			var button: Control = _parts["flag%d" % i]
			button.position = spot.position * _root.size
			button.size = spot.size * _root.size
	elif _page == "who":
		var many := _isle.looks.size()
		for i in many:
			var tag: Control = _parts["player%d" % i]
			var at := _isle.on_screen(_isle.tee_spot(i, -0.1)) * _root.size
			tag.reset_size()
			# With a crowd, every other name sits lower so that they all fit.
			var lower := 48.0 * (i % 2) if many > 5 else 0.0
			if many > 8:
				lower = 34.0 * (i % 3) - 8.0
			tag.position = at + Vector2(-tag.size.x / 2.0, 14.0 + lower)


# --- Buttons --------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not active:
		return
	var press: bool = event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if _busy():
		if press:
			_hurry()
		if not event is InputEventMouseMotion:
			get_viewport().set_input_as_handled()
		return
	var typing := get_viewport().gui_get_focus_owner() is LineEdit and event is InputEventKey
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_go_back()
		return
	if typing:
		if event.is_action_pressed("ui_text_submit"):
			get_viewport().set_input_as_handled()
			_move(Vector2.DOWN)
		elif event.is_action("ui_up") or event.is_action("ui_down"):
			get_viewport().set_input_as_handled()
		return
	var fast: bool = (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X and event.pressed) \
		or (event is InputEventKey and event.physical_keycode == KEY_P and event.pressed and not event.echo)
	if fast and _page in ["splash", "menu"] and not _playing and not _title_of(_current).is_empty():
		get_viewport().set_input_as_handled()
		_practise(_current)
		return
	# Moving about is done here, once a frame, so that a held stick repeats too.
	for way: String in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		if event.is_action(way):
			get_viewport().set_input_as_handled()
			return


func _repeat(delta: float) -> void:
	var way := Vector2.ZERO
	for each: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if Input.is_action_pressed(each[0]):
			way = each[1]
	# On the name, the left and right keys move about in the letters.
	if way.x != 0.0 and not _pad and get_viewport().gui_get_focus_owner() is LineEdit:
		way = Vector2.ZERO
	if way != _held:
		_held = way
		_held_for = 0.0
	elif way != Vector2.ZERO:
		_held_for += delta
		if _held_for < HOLD:
			return
		_held_for -= REPEAT
	if way != Vector2.ZERO and not _busy():
		_move(way)


## Picks the nearest thing that way, or changes what is picked.
func _move(way: Vector2) -> void:
	var here := get_viewport().gui_get_focus_owner()
	if here == null or not _holder.is_ancestor_of(here):
		if _parts.has("first"):
			_parts.first.grab_focus()
		return
	if way.x != 0.0 and here.has_meta("sideways"):
		here.get_meta("sideways").call(int(way.x))
		return
	var from := here.get_global_rect()
	var best: Control = null
	var least := INF
	for each: Control in _holder.find_children("*", "Control", true, false):
		if each == here or each.focus_mode != Control.FOCUS_ALL or not each.is_visible_in_tree() or (each is Button and each.disabled):
			continue
		var to := each.get_global_rect()
		var apart := to.get_center() - from.get_center()
		var along := apart.dot(way)
		var off := absf(apart.y)
		if way.x == 0.0:
			off = maxf(0.0, maxf(to.position.x - from.end.x, from.position.x - to.end.x)) + absf(apart.x) * 0.12
		elif off > from.size.y * 0.7 and not _page in ["menu", "who"]:
			continue
		if along < 4.0:
			continue
		if along + off * 2.4 < least:
			least = along + off * 2.4
			best = each
	if best:
		best.grab_focus()


# --- The first two pages --------------------------------------------------

func _page_splash() -> void:
	var column := S.column(_holder, -28)
	column.position = Vector2(100, 60)
	for words: String in ["Golf with", "the Gang"]:
		var big := S.title(column, words, 112)
		big.custom_minimum_size.y = 112
		big.add_theme_color_override("font_outline_color", S.INK)
		big.add_theme_constant_override("outline_size", 22)
	S.gap(column).custom_minimum_size.y = 50
	var plate := S.panel(column, S.INK, 10, 18, 6)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	S.text(plate, "A friendly game, to begin with.", 22)
	var start := S.button(_holder, "Press %s to start" % ("A" if _pad else "Enter"), _go.bind("menu"), S.INK, S.PAPER, 26)
	_name(start, "first")
	start.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	start.grow_horizontal = Control.GROW_DIRECTION_BOTH
	start.offset_top = -150
	start.offset_bottom = -84
	if _new_version:
		var fresh := S.button(_holder, "Restart into the new version", func() -> void: restart_pressed.emit(), S.CORAL)
		fresh.position = Vector2(100, 440)


func _page_menu() -> void:
	var corner := S.column(_holder, 10)
	corner.position = Vector2(44, 34)
	var name_plate := S.panel(corner, S.INK, 14, 22, 8)
	name_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	S.title(name_plate, TITLE, 26)
	if _new_version:
		_name(S.button(corner, "Restart into the new version", func() -> void: restart_pressed.emit(), S.CORAL), "restart")
	if _playing:
		_name(S.button(corner, "Carry on", close), "carry on")
	_pot(_holder)
	for i in FLAGS.size():
		var made := Button.new()
		made.set_meta("says", FLAGS[i])
		for state: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			made.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_holder.add_child(made)
		_name(made, "flag%d" % i)
		made.pressed.connect(_pick_flag.bind(i))
		made.focus_entered.connect(func() -> void:
			_isle.picked = i
			_parts.about.text = ABOUT[i])
		made.mouse_entered.connect(made.grab_focus)
	var plate := S.panel(_holder, Color(S.INK, 0.92), 12, 22, 9)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_bottom = -78
	_parts.about = S.text(plate, "", 22)
	_parts.first = _parts["carry on"] if _playing else _parts["flag%d" % _isle.picked]
	if _playing:
		_parts.about.text = "Your game is waiting, exactly as bad as you left it."


## How many coins there are, in the corner.
func _pot(parent: Control) -> void:
	var made := S.coins(parent, str(purse.coins), 26)
	made.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	made.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	made.offset_right = -44
	made.offset_top = 34


func _header(words: String, small: String, color := S.PAPER) -> void:
	var plate := S.panel(_holder, S.INK, 16, 28, 14)
	plate.position = Vector2(44, 34)
	var column := S.column(plate, 0)
	S.title(column, words, 46).add_theme_color_override("font_color", color)
	S.text(column, small, 20, 500, S.QUIET)


## A row of buttons along the bottom right.
func _footer() -> HBoxContainer:
	var made := S.line(_holder, 14)
	made.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	made.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	made.grow_vertical = Control.GROW_DIRECTION_BEGIN
	made.offset_right = -44
	made.offset_bottom = -34
	return made


func _main(parent: Node, words: String, action: Callable) -> Button:
	return S.button(parent, words, action, S.CORAL, S.PAPER, 22)


func _page_quit() -> void:
	var two := _ask("Leaving already?", "The others will talk about you.")
	_name(_main(two, "Stay", _go.bind("menu")), "first")
	_name(S.button(two, "Leave", func() -> void: quit_pressed.emit(), S.SLATE, S.PAPER, 22), "leave")


## A question in the middle of the page. Gives back the line for its answers.
func _ask(words: String, small: String) -> HBoxContainer:
	var shade := ColorRect.new()
	shade.color = Color(S.INK, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.add_child(shade)
	var plate := S.panel(_holder, S.INK, 18, 44, 34)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := S.column(plate, 8)
	S.title(column, words, 42)
	S.text(column, small, 21, 500, S.QUIET)
	return S.line(column, 14)


# --- Other devices --------------------------------------------------------

func _page_online() -> void:
	var foot := _footer()
	if guests.host_wanted.get_connections().is_empty():
		_header("Online", "Nobody\u2019s up here yet. For now, the gang will have to come round.")
		_name(_main(foot, "Back to the ground", _go.bind("menu")), "first")
		return
	if not guests.hosting:
		if not guests.health.is_empty():
			var so_far := guests.verdict()
			if so_far.state == "bad" or guests.health.link == "slow":
				_header(so_far.title, so_far.words, S.CORAL if so_far.state == "bad" else S.GOLD)
			else:
				_header("Getting ready", "The link shows up here once it works. This takes a few seconds.", S.GOLD)
			var checks := S.column(S.panel(_holder, S.INK, 14, 24, 16), 12)
			checks.get_parent().position = Vector2(44, 180)
			if not guests.news.is_empty() and guests.health.link != "slow":
				var doing := S.text(checks, guests.news, 20, 600)
				doing.custom_minimum_size.x = 560
				doing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_checks(checks)
			_name(_main(foot, "Never mind", func() -> void:
				guests.news = ""
				guests.host_wanted.emit(false)), "first")
			return
		_header("Online", "This computer runs the game. Everyone else only needs a browser.")
		if not guests.news.is_empty():
			var plate := S.panel(_holder, S.INK, 14, 24, 16)
			plate.position = Vector2(44, 190)
			var said := S.text(plate, guests.news, 22, 600)
			said.custom_minimum_size.x = 520
			said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name(S.button(foot, "Back to the ground", _stop_waiting, S.INK, S.PAPER, 22), "back")
		_name(_main(foot, "Host a game", func() -> void: guests.host_wanted.emit(true)), "first")
		return
	var verdict := guests.verdict()
	if verdict.is_empty():
		_header("You\u2019re hosting", "Scan it, or send the link. It only works while the game is open.")
	else:
		_header(verdict.title, verdict.words, {"wait": S.GOLD, "ready": GOOD, "catch": S.GOLD, "bad": S.CORAL}[verdict.state])
	_scan_me()
	var column := S.column(_holder, 14)
	column.position = Vector2(44, 180)
	var ticket := S.column(S.panel(column, S.INK, 16, 28, 18), 4)
	S.text(ticket, "Or open this in a browser", 18, 600, S.QUIET)
	var link := S.text(ticket, guests.address, 23, 700)
	link.custom_minimum_size.x = 620
	link.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	if not guests.code.is_empty():
		S.text(ticket, "and type in this code", 18, 600, S.QUIET)
		S.title(ticket, guests.code, 64).add_theme_color_override("font_color", S.GOLD)
	if not guests.news.is_empty():
		S.text(ticket, guests.news, 18, 500, S.QUIET)
	if not guests.health.is_empty():
		_checks(ticket)
	# The game keeps the computer awake, but not against a closed lid.
	S.text(ticket, "Keep this computer on and awake. If it nods off, so does the game.", 18, 600)
	var there := S.column(S.panel(column, S.INK, 16, 28, 16), 6)
	S.text(there, "Who\u2019s here" if guests.devices() else "Nobody yet. They may still be looking for their glasses.", 20, 700)
	for device: String in guests.devices():
		# A full house takes more than one line, or it would run into the QR code.
		var line := HFlowContainer.new()
		line.custom_minimum_size.x = 680
		line.add_theme_constant_override("h_separation", 14)
		there.add_child(line)
		S.text(line, guests.title(device), 19, 700, S.GOLD)
		for each in guests.players():
			if each.device == device:
				var one := S.line(line, 8)
				S.chip(one, each.look, 24)
				S.text(one, each.name, 19)
	_name(S.button(foot, "Stop hosting", func() -> void: guests.host_wanted.emit(false), S.INK, S.PAPER, 22), "stop")
	var copy := S.button(foot, "Copy the link", Callable(), S.INK, S.PAPER, 22)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(guests.address)
		copy.text = "Copied")
	_name(copy, "copy")
	_name(_main(foot, "Who\u2019s playing?", _go.bind("who")), "first")


## What has been checked so far, each with a light in front.
func _checks(parent: Node) -> void:
	var all := S.line(parent, 24)
	for each: Array in [["link", "Link"], ["picture", "Picture"], ["sound", "Sound"], ["way", "Over the internet"]]:
		var how: String = guests.health[each[0]]
		var line := S.line(all, 8)
		var light := Panel.new()
		light.custom_minimum_size = Vector2(16, 16)
		light.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		light.add_theme_stylebox_override("panel", S.box({"ok": GOOD, "wait": S.SLATE.lightened(0.25), "slow": S.GOLD, "bad": S.CORAL}.get(how, S.GOLD), 8))
		line.add_child(light)
		S.text(line, each[1], 18, 600, S.QUIET if how == "wait" else S.PAPER)


## The link as a QR code, as big as there is room for, to scan from the sofa.
func _scan_me() -> void:
	var picture := Qr.picture(guests.address)
	if picture == null:
		return
	var plate := S.panel(_holder, Color.WHITE, 18, 8, 8)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	plate.offset_right = -44
	plate.offset_top = -46
	plate.offset_bottom = -46
	var shown := TextureRect.new()
	shown.texture = picture
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.custom_minimum_size = Vector2(690, 690)
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(shown)
	_parts.scan = shown


func _stop_waiting() -> void:
	guests.news = ""
	_go("menu")


## Somebody came, went or changed. Whoever is halfway through something keeps their place.
func _guests_changed() -> void:
	if guests.devices().is_empty() and purse.count == 0:
		purse.count = 1
	if not active or _isle == null:
		return
	if _page == "guest" and guests.title(_asking).is_empty():
		_show_page("who")
	elif _page in ["who", "online", "where"]:
		_draw_page()
	else:
		_isle.looks = _playing_looks()


## Picking somebody from another device.
func _page_guest() -> void:
	var names := PackedStringArray()
	for each in guests.players():
		if each.device == _asking:
			names.append(each.name)
	var two := _ask(guests.title(_asking), "%s. They dress their own balls over there." % ", ".join(names))
	_name(_main(two, "Let them stay", _go.bind("who")), "first")
	_name(S.button(two, "Send them home", func() -> void: guests.kick(_asking), S.SLATE, S.PAPER, 22), "kick")


# --- Playing here ---------------------------------------------------------

## By yourself, with nobody on another device either, it is only practice.
func _alone() -> bool:
	return purse.count == 1 and guests.devices().is_empty()


## Everyone: the ones here first, then the others.
func _everyone() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for i in purse.count:
		all.append({"name": purse.names[i], "look": purse.looks[i], "device": "", "title": ""})
	all.append_array(guests.players())
	return all.slice(0, Purse.PLAYERS)


func _page_who() -> void:
	var all := _everyone()
	_header("Who\u2019s playing?", "Just you, then. No scores, no witnesses." if _alone() else "%d of you. Pick a ball to change it." % all.size())
	if guests.hosting:
		var plate := S.panel(_holder, S.INK, 12, 22, 8)
		plate.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		plate.offset_right = -44
		plate.offset_top = 34
		var line := S.line(plate, 14)
		S.text(line, "Others can still join" if all.size() < Purse.PLAYERS else "That\u2019s everyone", 20, 600)
		if not guests.code.is_empty():
			S.text(line, guests.code, 22, 800, S.GOLD)
	for i in all.size():
		var guest: bool = not all[i].device.is_empty()
		var tag := S.button(_holder, all[i].name, func() -> void:
			if guest:
				_asking = all[i].device
				_go("guest")
			else:
				_editing = i
				_go("ball", "pattern"), S.SLATE if guest else S.INK, S.PAPER, 19 if all.size() <= 8 else 17)
		tag.custom_minimum_size.y = 46 if all.size() <= 8 else 32
		if all.size() > 8:
			for each: String in ["plain", "chosen"]:
				var at := 0 if each == "plain" else 1
				tag.get_meta("looks")[at] = S.box(S.GOLD if at else (S.SLATE if guest else S.INK), 10, 14, 4)
			S.paint(tag, false)
		_name(tag, "player%d" % i)
		tag.focus_entered.connect(func() -> void: _isle.hopping = i)
		tag.focus_exited.connect(func() -> void: _isle.hopping = -1)
	var foot := _footer()
	var fewer := S.button(foot, "One fewer", _count.bind(-1), S.INK, S.PAPER, 22)
	fewer.disabled = purse.count <= _least()
	_name(fewer, "fewer")
	var more := S.button(foot, "One more", _count.bind(1), S.INK, S.PAPER, 22)
	more.disabled = all.size() >= Purse.PLAYERS
	_name(more, "more")
	_name(_main(foot, "Practice" if _alone() else "Choose holes", _go.bind("where")), "first")


## Nobody has to play on this computer if there are others.
func _least() -> int:
	return 1 if guests.devices().is_empty() else 0


func _count(by: int) -> void:
	purse.count = clampi(purse.count + by, _least(), Purse.PLAYERS - guests.players().size())
	purse.save()
	_draw_page()


func _sort_worlds() -> void:
	_worlds.clear()
	for world: Array in WORLDS:
		_worlds.append({"key": world[0], "title": world[1], "holes": []})
	for each in _courses:
		var found := false
		for w in WORLDS.size():
			var starts: Array = WORLDS[w][2]
			for s in starts.size():
				if not found and each.file.begins_with(starts[s]) and (not each.testing or w == WORLDS.size() - 1):
					found = true
					_worlds[w].holes.append(each.merged({"order": s}))
	for world in _worlds:
		(world.holes as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.order < b.order if a.order != b.order else a.file.naturalnocasecmp_to(b.file) < 0)
	_worlds = _worlds.filter(func(each: Dictionary) -> bool: return not each.holes.is_empty())
	_world = 0
	for made: Array in ROUNDS:
		var holes := []
		for file: String in made[3]:
			holes.append_array(_courses.filter(func(each: Dictionary) -> bool: return each.file == file and each.title))
		if holes.size() == made[3].size():
			var beside := _worlds.find_custom(func(each: Dictionary) -> bool: return each.key == made[2])
			_worlds.insert(beside + 1 if beside >= 0 else _worlds.size(),
				{"key": made[0], "title": made[1], "picture": made[2], "holes": holes, "whole": true})
	for w in _worlds.size():
		if _worlds[w].has("whole"):
			continue
		if _worlds[w].holes.any(func(each: Dictionary) -> bool: return each.file == _current):
			_world = w


## The part of a course's name that says which hole it is.
static func short(title: String) -> String:
	var made := title.get_slice(": ", title.get_slice_count(": ") - 1)
	return made.left(1).to_upper() + made.substr(1)


func _files(world: Dictionary) -> Array:
	return world.holes.map(func(each: Dictionary) -> String: return each.file)


## The round with its own card that is picked, or nothing.
func _whole() -> Dictionary:
	for each in _worlds:
		if each.has("whole") and each.key == _options.get("whole", ""):
			return each
	return {}


## Holes picked one at a time or by the world don't go with a whole round.
func _drop_whole() -> void:
	if _options.erase("whole"):
		_options.holes = []


## How many of these are picked, of the ones that belong to this card.
func _picked_of(world: Dictionary) -> int:
	if world.has("whole"):
		return world.holes.size() if _whole() == world else 0
	if not _whole().is_empty():
		return 0
	return _playable(world).filter(func(file: String) -> bool: return file in _options.holes).size()


## The files of a world that can be part of a round.
func _playable(world: Dictionary) -> Array:
	if world.has("whole"):
		return _files(world)
	return world.holes.filter(func(each: Dictionary) -> bool: return not each.testing and each.title).map(
		func(each: Dictionary) -> String: return each.file)


func _page_where() -> void:
	var alone := _alone()
	_header("Where to?", "Pick a hole and it starts." if alone else "Pick whole worlds, or just the holes you like.")
	var shown := _worlds.filter(func(each: Dictionary) -> bool: return not each.has("whole") if alone else not _playable(each).is_empty())
	var plate := S.panel(_holder, Color(S.INK, 0.96), 18, 22, 20)
	plate.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_left = 44
	plate.offset_right = -44
	plate.offset_bottom = -78
	var column := S.column(plate, 16)
	var cards := S.line(column, 12)
	for each: Dictionary in shown:
		_card(cards, each, alone)
	var line := S.line(column, 0)
	line.custom_minimum_size.y = 104
	_parts.holes = HFlowContainer.new()
	_parts.holes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parts.holes.add_theme_constant_override("h_separation", 10)
	_parts.holes.add_theme_constant_override("v_separation", 10)
	line.add_child(_parts.holes)
	if not shown.has(_worlds[_world]):
		_world = _worlds.find(shown[0]) if not shown.is_empty() else 0
	var rules := S.line(column, 12)
	if alone:
		_name(S.toggle(rules, "Shot clock", _clock_on, func(on: bool) -> void:
			_clock_on = on
			clock_switched.emit(on)), "clock")
	else:
		_name(S.toggle(rules, "Shot clock", _options.clock, func(on: bool) -> void: _options.clock = on), "clock")
		_name(S.toggle(rules, "Balls hit each other", _options.bump, func(on: bool) -> void: _options.bump = on), "bump")
		S.gap(rules)
		_name(_main(rules, "", _tee_off), "tee")
	_show_holes()
	_parts.first = _parts.get("hole:" + _current, _parts.get("world%d" % _world)) if alone else _parts.tee
	if not alone and _parts.tee.disabled:
		_parts.first = _parts["world%d" % _world]


func _card(parent: Node, world: Dictionary, alone: bool) -> void:
	var at := _worlds.find(world)
	var made := S.button(parent, "", _pick_world.bind(at))
	made.set_meta("says", world.title)
	made.custom_minimum_size = Vector2(0, 206)
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.clip_contents = true
	S.dress(made, S.box(S.SLATE, 12), S.box(S.GOLD, 12))
	_name(made, "world%d" % at)
	var inside := S.column(made, 2)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := "res://menu/worlds/%s.jpg" % world.get("picture", world.key)
	if ResourceLoader.exists(path):
		picture.texture = load(path)
	inside.add_child(picture)
	S._follow(S.text(inside, world.title, 18, 700))
	var small := S.text(inside, "", 15)
	S._follow(small)
	for each: Label in [small, inside.get_child(1)]:
		each.size_flags_vertical = Control.SIZE_FILL
	made.set_meta("small", small)
	made.set_meta("picture", picture)
	S.paint(made, false)
	made.focus_entered.connect(func() -> void:
		if _world != at:
			_world = at
			_show_holes())


func _show_cards() -> void:
	var alone := _alone()
	for w in _worlds.size():
		var card: Button = _parts.get("world%d" % w)
		if card == null:
			continue
		var all := _playable(_worlds[w])
		var on := _picked_of(_worlds[w])
		var many := (_worlds[w].holes as Array).size() if alone else all.size()
		var words := "%d hole%s" % [many, "" if many == 1 else "s"]
		if not alone and on:
			words = "%d of %d picked" % [on, many] if on < many else ("Picked" if many == 1 else "All %d picked" % many)
		(card.get_meta("small") as Label).text = words
		(card.get_meta("picture") as Control).modulate = Color.WHITE if alone or on else Color(0.45, 0.47, 0.52)


## Fills in what changes when holes are picked, without building the page again.
func _show_holes() -> void:
	var alone := _alone()
	_show_cards()
	for old: Node in _parts.holes.get_children():
		_parts.erase(old.get_meta("key", ""))
		_parts.holes.remove_child(old)
		old.queue_free()
	if _worlds[_world].has("whole"):
		# These go together, so there is nothing to pick. Only what is coming.
		for each: Dictionary in _worlds[_world].holes:
			var plate := S.panel(_parts.holes, S.SLATE, 10, 14, 8)
			S.text(plate, short(each.title), 19)
		_count_holes(false)
		return
	for each: Dictionary in _worlds[_world].holes:
		var file: String = each.file
		if each.title.is_empty():
			if alone:
				var broken := S.button(_parts.holes, "%s (file has a mistake)" % file.capitalize(), Callable(), S.SLATE, S.PAPER, 19)
				broken.disabled = true
				broken.focus_mode = Control.FOCUS_NONE
			continue
		if alone:
			var made := S.button(_parts.holes, short(each.title), _practise.bind(file), S.SLATE, S.PAPER, 19)
			made.custom_minimum_size.y = 44
			_name(made, "hole:" + file)
		elif not each.testing:
			_name(S.toggle(_parts.holes, short(each.title), _whole().is_empty() and file in _options.holes, func(on: bool) -> void:
				var had := not _whole().is_empty()
				_drop_whole()
				if had:
					_show_cards()
				if on:
					_options.holes.append(file)
				else:
					_options.holes.erase(file)
				_count_holes()), "hole:" + file)
	_count_holes(false)


func _count_holes(cards := true) -> void:
	if cards:
		var card: Button = _parts.get("world%d" % _world)
		var all := _playable(_worlds[_world])
		var on := _picked_of(_worlds[_world])
		(card.get_meta("small") as Label).text = "%d of %d picked" % [on, all.size()]
		(card.get_meta("picture") as Control).modulate = Color.WHITE if on else Color(0.45, 0.47, 0.52)
	if _parts.has("tee"):
		var many: int = _options.holes.size()
		_parts.tee.disabled = many == 0
		_parts.tee.text = "Pick a hole" if many == 0 else "Tee off, %d hole%s" % [many, "" if many == 1 else "s"]


## The whole world, or none of it. By yourself, on to its holes.
func _pick_world(at: int) -> void:
	_world = at
	if _alone():
		_show_holes()
		for each: Node in _parts.holes.get_children():
			if each is Button and not each.disabled:
				each.grab_focus()
				return
		return
	if _worlds[at].has("whole"):
		var on := _whole() == _worlds[at]
		_options.erase("whole")
		_options.holes = [] if on else _files(_worlds[at])
		if not on:
			_options.whole = _worlds[at].key
		_show_holes()
		return
	_drop_whole()
	var all := _playable(_worlds[at])
	var had := all.all(func(file: String) -> bool: return file in _options.holes)
	for file: String in all:
		_options.holes.erase(file)
		if not had:
			_options.holes.append(file)
	_show_holes()


func _practise(file: String) -> void:
	_hide()
	course_picked.emit(file)


func _tee_off() -> void:
	# In the order of the worlds, whatever order they were picked in.
	var holes := []
	if not _whole().is_empty():
		holes = _files(_whole())
	for world in _worlds:
		if world.has("whole") or not _whole().is_empty():
			continue
		for file: String in _playable(world):
			if file in _options.holes:
				holes.append(file)
	if holes.is_empty():
		return
	_options.holes = holes
	var all := _everyone()
	_options.players = all.size()
	_options.names = all.map(func(each: Dictionary) -> String: return each.name)
	_options.looks = all.map(func(each: Dictionary) -> Dictionary: return each.look.duplicate())
	_options.devices = all.map(func(each: Dictionary) -> String: return each.device)
	_hide()
	round_picked.emit(_options)


# --- Your ball ------------------------------------------------------------

func _look() -> Dictionary:
	return _trying if not _trying.is_empty() else purse.looks[_editing]


## A panel down the right, beside whatever the island is showing.
func _side(words: String) -> VBoxContainer:
	var plate := S.panel(_holder, Color(S.INK, 0.97), 18, 26, 20)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	plate.offset_right = -44
	plate.custom_minimum_size.x = 640
	var column := S.column(plate, 8)
	var top := S.line(column)
	S.title(top, words, 40)
	S.gap(top)
	_parts.top = top
	return column


func _page_ball() -> void:
	var look := _look()
	var column := _side("Your ball")
	S.coins(_parts.top, str(purse.coins), 22, S.SLATE)
	if purse.count > 1:
		var small := purse.count > 8
		var tabs := S.line(column, 5 if small else 8)
		for i in purse.count:
			var tab := S.button(tabs, "", func() -> void:
				_editing = i
				_trying = {}
				_note = ""
				_draw_page())
			tab.set_meta("says", purse.names[i])
			tab.custom_minimum_size = Vector2(44 if small else 62, 56)
			S.dress(tab, S.box(Color("6b7482") if i == _editing else S.SLATE, 10), S.box(S.GOLD, 10))
			var middle := CenterContainer.new()
			middle.set_anchors_preset(Control.PRESET_FULL_RECT)
			middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tab.add_child(middle)
			S.chip(middle, purse.looks[i] if i != _editing else look, 28 if small else 36)
			_name(tab, "tab%d" % i)
	_name_row(column)
	for each: Array in [["color", "Colour"], ["second", "Second colour"]]:
		_swatches(column, each[0], each[1])
	for kind: String in ROWS:
		var made := S.row(column, ROWS[kind], _change_look.bind(kind))
		S.set_value(made, look[kind], 0 if purse.has(kind, look[kind]) else Looks.price(kind, look[kind]))
		_name(made, kind)
		made.focus_entered.connect(func() -> void: _isle.showing = kind)
		made.focus_exited.connect(func() -> void: _isle.showing = "")
	var cost := purse.cost(look)
	var says := _note
	if says.is_empty():
		says = "Trying it on. It isn\u2019t yours yet." if cost else "Try anything on for free."
	S.text(column, says, 19, 500, S.QUIET)
	var two := S.line(column, 14)
	if cost:
		_name(S.button(two, "Take it off", func() -> void:
			_trying = {}
			_note = ""
			_draw_page("hat"), S.SLATE, S.PAPER, 22), "off")
		var buy := _main(two, "Buy for %d" % cost, _buy)
		_name(buy, "buy")
	else:
		_name(_main(two, "Looks good", _go_back), "done")
	_parts.first = _parts.pattern
	_isle.tried = look


func _name_row(parent: Node) -> void:
	var back := S.panel(parent, S.SLATE, 10, 20, 0)
	back.custom_minimum_size.y = 50
	var line := S.line(back, 0)
	S.text(line, "Name").custom_minimum_size.x = 215
	S.text(line, "\u25c0", 15)
	var field := LineEdit.new()
	field.text = purse.names[_editing]
	field.max_length = LETTERS
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.select_all_on_focus = true
	field.context_menu_enabled = false
	field.add_theme_font_override("font", S.font(700))
	field.add_theme_font_size_override("font_size", 20)
	field.add_theme_color_override("font_color", S.PAPER)
	field.add_theme_color_override("caret_color", S.INK)
	field.add_theme_color_override("selection_color", Color(S.INK, 0.25))
	field.add_theme_color_override("font_selected_color", S.INK)
	field.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	field.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	line.add_child(field)
	S.text(line, "\u25b6", 15)
	_name(field, "name")
	field.set_meta("sideways", func(by: int) -> void:
		var at := Looks.NAMES.find(field.text)
		for i in Looks.NAMES.size():
			at = wrapi(at + by, 0, Looks.NAMES.size())
			if not Looks.NAMES[at] in purse.names:
				break
		field.text = Looks.NAMES[at]
		field.select_all()
		_rename(field.text))
	var light := func(on: bool) -> void:
		back.add_theme_stylebox_override("panel", S.box(S.GOLD if on else S.SLATE, 10, 20, 0))
		field.add_theme_color_override("font_color", S.INK if on else S.PAPER)
		for each in line.get_children():
			if each is Label:
				each.add_theme_color_override("font_color", S.INK if on else S.PAPER)
	field.focus_entered.connect(func() -> void:
		light.call(true)
		field.edit()
		field.select_all())
	field.focus_exited.connect(light.bind(false))
	field.text_changed.connect(_rename)


func _rename(to: String) -> void:
	purse.names[_editing] = to.strip_edges() if not to.strip_edges().is_empty() else "Player %d" % (_editing + 1)
	purse.save()


func _swatches(parent: Node, key: String, words: String) -> void:
	var back := S.panel(parent, S.SLATE, 10, 20, 4)
	var line := S.line(back, 2)
	S.text(line, words, 20, 700).custom_minimum_size.x = 170
	for title: String in Looks.COLORS:
		var code: String = Looks.COLORS[title]
		var made := S.Swatch.new()
		made.color = Color(code)
		made.on = _look()[key] == code
		made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		made.set_meta("says", title)
		line.add_child(made)
		_name(made, "%s:%s" % [key, code])
		made.pressed.connect(_paint_ball.bind(key, code))


## Colours cost nothing, so they are kept straight away.
func _paint_ball(key: String, code: String) -> void:
	for look: Dictionary in [purse.looks[_editing], _trying]:
		if look.is_empty():
			continue
		look[key] = code
		# A second colour doesn't show on a plain ball.
		if key == "second" and look.pattern == "Plain":
			look.pattern = "Band"
	_keep()
	_draw_page()


func _change_look(by: int, kind: String) -> void:
	var all: Array = Looks.STOCK[kind].keys()
	if _trying.is_empty():
		_trying = purse.looks[_editing].duplicate()
	_trying[kind] = all[wrapi(all.find(_trying[kind]) + by, 0, all.size())]
	_note = ""
	if purse.missing(_trying).is_empty():
		purse.looks[_editing] = _trying
		_trying = {}
		_keep()
	_isle.restart_show()
	_draw_page(kind)
	_isle.showing = kind


func _buy() -> void:
	var cost := purse.cost(_trying)
	if not purse.buy(_trying):
		_note = "You\u2019re %d short. Try playing more golf." % (cost - purse.coins)
		_draw_page()
		return
	purse.looks[_editing] = _trying
	_trying = {}
	_note = "Sold. No refunds."
	_keep()
	_draw_page("done")


func _keep() -> void:
	purse.save()
	looks_changed.emit()


# --- Settings -------------------------------------------------------------

func _page_settings() -> void:
	var column := _side("Settings")
	S.text(column, "Sound", 18, 700, S.QUIET)
	_setting(column, "volume", "Volume", "Mostly barrels.")
	S.text(column, "Picture", 18, 700, S.QUIET)
	_setting(column, "full", "Full screen", "Fill the screen, or sit in a window.")
	_setting(column, "detail", "Detail", "Turn it down if the building site makes the laptop wheeze.")
	_setting(column, "tour", "Show the course first", "The flight round each hole before the first shot.")
	_parts.says = S.text(column, " ", 19, 500, S.QUIET)
	_name(_main(column, "Done", _go_back), "done")
	_parts.first = _parts.volume


func _setting(parent: Node, key: String, words: String, about: String) -> void:
	var made := S.row(parent, words, _change_setting.bind(key))
	_name(made, key)
	S.set_value(made, _setting_now(key))
	made.focus_entered.connect(func() -> void: _parts.says.text = about)


func _setting_now(key: String) -> Variant:
	if key == "full":
		return "On" if DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN] else "Off"
	return purse.settings[key]


func _change_setting(by: int, key: String) -> void:
	match key:
		"volume":
			purse.settings.volume = clampi(purse.settings.volume + by, 0, 10)
		"detail":
			purse.settings.detail = DETAIL[wrapi(DETAIL.find(purse.settings.detail) + by, 0, DETAIL.size())]
			_isle.detail = purse.settings.detail
		"tour":
			purse.settings.tour = TOURS[wrapi(TOURS.find(purse.settings.tour) + by, 0, TOURS.size())]
		"full":
			var on: bool = _setting_now("full") == "On"
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if on else DisplayServer.WINDOW_MODE_FULLSCREEN)
	purse.save()
	settings_changed.emit()
	S.set_value(_parts[key], _setting_now(key))


# --- Results --------------------------------------------------------------

func _page_results() -> void:
	var rounds := purse.rounds()
	_header("Results", "All kept for ever, sorry." if rounds else "Nothing yet. Go and lose at something.")
	_name(_main(_footer(), "Back", _go.bind("menu")), "first")
	if rounds.is_empty():
		return
	var both := S.line(_holder, 20)
	both.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	both.offset_left = 44
	both.offset_right = -44
	both.offset_top = 170
	both.offset_bottom = -112
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	both.add_child(scroll)
	var list := S.column(scroll, 10)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in mini(rounds.size(), 40):
		_past(list, rounds[i], i)
	var plate := S.panel(both, Color(S.INK, 0.95), 16, 26, 18)
	plate.custom_minimum_size.x = 520
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_parts.side = S.column(plate, 10)
	_parts.first = _parts.round0


func _past(parent: Node, each: Dictionary, at: int) -> void:
	var made := S.button(parent, "")
	made.custom_minimum_size.y = 96
	S.dress(made, S.box(Color(S.INK, 0.93), 12), S.box(S.GOLD, 12))
	made.set_meta("says", _round_title(each))
	_name(made, "round%d" % at)
	var inside := S.column(made, 0)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	inside.offset_left = 22
	inside.offset_right = -22
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := S.line(inside, 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S._follow(S.text(top, _round_title(each), 21, 700))
	S.gap(top)
	S._follow(S.text(top, _day(each), 17))
	var words := PackedStringArray()
	for player: Dictionary in each.players:
		words.append("%s %d" % [player.name, int(player.total)])
	var scores := S.text(inside, "    ".join(words), 19)
	S._follow(scores)
	scores.clip_text = true
	scores.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	S.paint(made, false)
	made.focus_entered.connect(_show_past.bind(each))
	made.pressed.connect(_show_past.bind(each))


func _day(each: Dictionary) -> String:
	var bias := int(Time.get_time_zone_from_system().bias) * 60
	var when := Time.get_datetime_dict_from_unix_time(int(each.when) + bias)
	return "%s %d %s" % [
		["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][when.weekday], when.day,
		["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][when.month - 1]]


## What to call a round: its world, or its only hole.
func _round_title(each: Dictionary) -> String:
	var all := purse.holes_of(int(each.round))
	if all.size() < 2:
		return short(each.title)
	return "%s, %d holes" % [world_of(all.map(func(one: Dictionary) -> String: return str(one.course))), all.size()]


## The world that all of these courses belong to.
static func world_of(files: Array) -> String:
	var found := ""
	for file: String in files:
		for world: Array in WORLDS:
			if world[2].any(func(start: String) -> bool: return file.begins_with(start)):
				if found and found != world[1]:
					return "Pick and mix"
				found = world[1]
				break
	return found


func _show_past(each: Dictionary) -> void:
	var side: VBoxContainer = _parts.side
	for old in side.get_children():
		side.remove_child(old)
		old.queue_free()
	S.text(side, "Hole by hole", 24, 700)
	var grid := GridContainer.new()
	grid.columns = mini(each.players[0].scores.size(), 8) + 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	side.add_child(grid)
	for player: Dictionary in each.players:
		var called := S.text(grid, player.name, 18, 600)
		called.clip_text = true
		called.custom_minimum_size.x = 130
		called.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# With more holes than fit, the last ones, where it was decided.
		for score: Variant in (player.scores as Array).slice(-8):
			S.text(grid, str(int(score)), 18, 500, S.QUIET)
		S.text(grid, str(int(player.total)), 18, 800, S.GOLD)
	S.text(side, "Since records began", 24, 700)
	for line: Array in _records():
		var row := S.line(side)
		S.text(row, line[0], 18, 500, S.QUIET)
		S.gap(row)
		S.text(row, line[1], 18, 700)


## [what for, who] of the best and worst so far.
func _records() -> Array:
	var wins := {}
	var broken := {}
	var shots := {}
	var slow := {}
	var rounds := purse.rounds()
	for each in rounds:
		for player: Dictionary in each.players:
			if int(player.place) == 1 and each.players.size() > 1:
				wins[player.name] = wins.get(player.name, 0) + 1
			broken[player.name] = broken.get(player.name, 0) + int(player.get("smashed", 0))
	for each in purse.holes:
		for player: Dictionary in each.players:
			shots[player.name] = shots.get(player.name, 0) + int(player.shots)
			if player.get("too_slow", false):
				slow[player.name] = slow.get(player.name, 0) + 1
	var lines := [["Rounds finished", str(rounds.size())]]
	for each: Array in [["Most wins", wins], ["Most things destroyed", broken], ["Most shots taken", shots], ["Most times too slow", slow]]:
		var most := 0
		var who := PackedStringArray()
		for name: String in each[1]:
			if each[1][name] > most:
				most = each[1][name]
				who.clear()
			if each[1][name] == most:
				who.append(name)
		if most:
			lines.append([each[0], "%s, %d" % [who[0] if who.size() == 1 else "%d-way tie" % who.size(), most]])
	return lines
