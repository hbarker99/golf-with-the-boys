class_name NoteMode
extends CanvasLayer
## Freezes the picture so you can draw on it and drop pins. Saving a note keeps
## the picture, where the camera was, and what in the course you drew over.

const INK := Color("ff3b6b")
const PIN := Color("ffd23f")
const PACE := 1100.0

var game: Sandbox
var active := false

var _canvas: Canvas
var _help: Label
var _cursor := Vector2.ZERO
var _strokes: Array[PackedVector2Array] = []
var _pins: Array[Vector2] = []
## What was added, in order, so that undo knows what to take away.
var _order: Array[String] = []
var _drawing := false
var _saving := false
var _index := 0
var _mouse_before := Input.MOUSE_MODE_VISIBLE


class Canvas extends Control:
	var mode: NoteMode

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), NoteMode.INK, false, 6.0)
		for stroke in mode._strokes:
			if stroke.size() == 1:
				draw_circle(stroke[0], 4.0, NoteMode.INK)
			else:
				draw_polyline(stroke, NoteMode.INK, 6.0, true)
		for i in mode._pins.size():
			var at := mode._pins[i]
			draw_line(at, at + Vector2(0, -34), Hud.INK, 5.0)
			draw_circle(at + Vector2(0, -44), 17.0, Hud.INK)
			draw_circle(at + Vector2(0, -44), 14.0, NoteMode.PIN)
			draw_string(ThemeDB.fallback_font, at + Vector2(-20, -37), mode.pin_name(i),
				HORIZONTAL_ALIGNMENT_CENTER, 40, 18, Hud.INK)
		if not mode._saving:
			var at := mode._cursor
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(at + way * 5, at + way * 18, Hud.INK, 6.0)
				draw_line(at + way * 6, at + way * 17, Color.WHITE, 3.0)


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_canvas = Canvas.new()
	_canvas.mode = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_help = Label.new()
	_help.add_theme_font_size_override("font_size", 20)
	_help.add_theme_color_override("font_color", Hud.PAPER)
	_help.add_theme_color_override("font_outline_color", Hud.INK)
	_help.add_theme_constant_override("outline_size", 8)
	_help.position = Vector2(28, 22)
	add_child(_help)


## Pins are called after their note: 4, or 4a and 4b if there are several.
func pin_name(which: int) -> String:
	return str(_index) if _pins.size() < 2 else "%d%s" % [_index, char(97 + which % 26)]


func open() -> void:
	active = true
	visible = true
	_index = game.files.next_note()
	_strokes.clear()
	_pins.clear()
	_order.clear()
	_drawing = false
	_cursor = _canvas.get_viewport_rect().size / 2.0
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	game.hud.visible = false
	get_tree().paused = true
	_help.text = ("Note %d\nHold A  draw\nLeft stick  move\nX  pin\nB  undo, or leave\nY  save it" % _index) if game.using_pad() else (
		"Note %d\nHold left mouse  draw\nRight click  pin\nBackspace  undo\nEnter  save it\nEsc  leave" % _index)
	_canvas.queue_redraw()


func close() -> void:
	active = false
	visible = false
	Input.mouse_mode = _mouse_before
	game.hud.visible = true
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not active or _saving:
		return
	if event is InputEventMouseMotion:
		_cursor = event.position
		if _drawing:
			_extend()
	elif event is InputEventMouseButton:
		_cursor = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pen(event.pressed)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			drop_pin()
	elif event.is_action("hit") and not event.is_echo():
		_pen(event.is_pressed())
	elif event.is_action_pressed("swap_club"):
		drop_pin()
	elif event.is_action_pressed("move_ball") or event.is_action_pressed("save_note"):
		save()
	elif event.is_action_pressed("free_shot") or event.is_action_pressed("rebuild"):
		undo()
	elif event.is_action_pressed("note") or event.is_action_pressed("leave"):
		close()
	else:
		return
	_canvas.queue_redraw()
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not active or _saving:
		return
	var push := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if push == Vector2.ZERO:
		return
	var limit := _canvas.get_viewport_rect().size
	_cursor = (_cursor + push * push.length() * PACE * delta).clamp(Vector2.ZERO, limit)
	if _drawing:
		_extend()
	_canvas.queue_redraw()


func _pen(down: bool) -> void:
	if down and not _drawing:
		_strokes.append(PackedVector2Array([_cursor]))
		_order.append("stroke")
	_drawing = down


func _extend() -> void:
	var stroke := _strokes[-1]
	if stroke[-1].distance_to(_cursor) > 5.0:
		stroke.append(_cursor)
		_strokes[-1] = stroke


func drop_pin() -> void:
	_pins.append(_cursor)
	_order.append("pin")


func undo() -> void:
	_drawing = false
	if _order.is_empty():
		close()
	elif _order.pop_back() == "pin":
		_pins.pop_back()
	else:
		_strokes.pop_back()


func save() -> void:
	if _order.is_empty():
		# Nothing drawn: the picture itself, with a pin in the middle, is still useful.
		drop_pin()
	_drawing = false
	_saving = true
	_help.visible = false
	_canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	if picture.get_width() > 1600:
		picture.resize(1600, picture.get_height() * 1600 / picture.get_width(), Image.INTERPOLATE_BILINEAR)
	var details := describe()
	var saved := game.files.save_note(_index, picture, details)
	game.files.add_pins(details.pins)
	game.files.write_log("Saved note %d" % _index)
	_help.visible = true
	_saving = false
	close()
	game.hud.toast("Note %d saved. Mention it in the chat and I'll look." % _index if saved
		else "Couldn't save that note.", 3.5)


## Everything needed to work out what the drawing is about.
func describe() -> Dictionary:
	var camera := game.camera
	var ball := game.ball
	var pins := []
	for i in _pins.size():
		var pin := _spot(_pins[i])
		pin["label"] = pin_name(i)
		pins.append(pin)
	var strokes := []
	for stroke in _strokes:
		var along := []
		var every := maxi(1, stroke.size() / 12)
		for i in range(0, stroke.size(), every):
			along.append(_spot(stroke[i]))
		strokes.append({"along": along, "around": _inside(stroke)})
	return {
		"note": _index,
		"course": game.files.current,
		"when": Time.get_datetime_string_from_system(false, true),
		"version": ProjectSettings.get_setting("application/config/version"),
		"screen": _list2(_canvas.get_viewport_rect().size),
		"camera": {
			"at": _list(camera.global_position), "turn": _list(camera.global_rotation_degrees),
			"facing": _list(-camera.global_basis.z), "fov": camera.fov,
			"middle": _spot(_canvas.get_viewport_rect().size / 2.0)},
		"ball": {
			"at": _list(ball.global_position), "upside_down": ball.up.y < 0.0,
			"aim": snappedf(game.aim_yaw, 0.1), "loft": snappedf(game.loft, 0.1),
			"club": "wedge" if game.club == Sandbox.Club.WEDGE else "putter"},
		"pins": pins,
		"strokes": strokes,
		"in_view": _in_view(),
	}


func _spot(screen: Vector2) -> Dictionary:
	var camera := game.camera
	var found := {"screen": _list2(screen)}
	var hit := game.course.pick(camera.project_ray_origin(screen), camera.project_ray_normal(screen), 400.0)
	if hit.is_empty():
		found["on"] = null
	else:
		found["on"] = hit.piece.id
		found["at"] = _list(hit.at)
		found["normal"] = _list(hit.normal)
	return found


func _on_screen(piece: Piece) -> Variant:
	var middle := piece.global_transform * piece.bounds().get_center()
	if game.camera.is_position_behind(middle):
		return null
	var at := game.camera.unproject_position(middle)
	return at if _canvas.get_viewport_rect().has_point(at) else null


func _inside(stroke: PackedVector2Array) -> Array:
	var found := []
	if stroke.size() < 8:
		return found
	for piece: Piece in game.course.pieces.values():
		var at: Variant = _on_screen(piece)
		if at != null and not piece.locked() and Geometry2D.is_point_in_polygon(at, stroke):
			found.append(piece.id)
	return found


func _in_view() -> Dictionary:
	var seen := []
	for piece: Piece in game.course.pieces.values():
		var at: Variant = _on_screen(piece)
		if at != null and not piece.locked():
			seen.append([game.camera.global_position.distance_to(piece.global_position), piece.id, at])
	seen.sort()
	var found := {}
	for each: Array in seen.slice(0, 40):
		found[each[1]] = {"screen": _list2(each[2]), "metres": snappedf(each[0], 0.1)}
	return found


func _list(from: Vector3) -> Array:
	return [snappedf(from.x, 0.01), snappedf(from.y, 0.01), snappedf(from.z, 0.01)]


func _list2(from: Vector2) -> Array:
	return [roundi(from.x), roundi(from.y)]
