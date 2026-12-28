class_name Glyphs
## Buttons, sticks, keys and a whole controller, drawn on whatever asks. Each colour
## means the same thing everywhere: gold is power, blue is aim, green is A.

const S := preload("res://scripts/menu/style.gd")
const POWER := Color("f0b429")
const AIM := Color("7fbcf5")
const GO := Color("3fae52")
const GO_WORDS := Color("74d886")

## The outline of the controller, as curves on a picture 360 wide and 245 high.
const BODY: Array[Vector2] = [
	Vector2(92, 28), Vector2(70, 26), Vector2(48, 38), Vector2(38, 66),
	Vector2(22, 110), Vector2(8, 170), Vector2(14, 206),
	Vector2(18, 236), Vector2(46, 240), Vector2(66, 218),
	Vector2(84, 198), Vector2(98, 180), Vector2(122, 178),
	Vector2(160, 178), Vector2(200, 178), Vector2(238, 178),
	Vector2(262, 180), Vector2(276, 198), Vector2(294, 218),
	Vector2(314, 240), Vector2(342, 236), Vector2(346, 206),
	Vector2(352, 170), Vector2(338, 110), Vector2(322, 66),
	Vector2(312, 38), Vector2(290, 26), Vector2(268, 28),
	Vector2(250, 30), Vector2(244, 36), Vector2(230, 36),
	Vector2(200, 36), Vector2(160, 36), Vector2(130, 36),
	Vector2(116, 36), Vector2(110, 30), Vector2(92, 28)]

static var _body := PackedVector2Array()


## `at` is the middle of the words, or their left or right end, on the baseline.
static func words(on: CanvasItem, at: Vector2, text: String, size: int, color: Color, side := HORIZONTAL_ALIGNMENT_LEFT, font: Font = null, edge := 0) -> void:
	var with := font if font else S.title_font()
	var wide := width(text, size, with)
	if side == HORIZONTAL_ALIGNMENT_CENTER:
		at.x -= wide / 2.0
	elif side == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x -= wide
	if edge > 0:
		# A little lower as well, so that it looks solid.
		on.draw_string_outline(with, at + Vector2(0, edge * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, S.INK)
		on.draw_string_outline(with, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, S.INK)
	on.draw_string(with, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


static func width(text: String, size: int, font: Font = null) -> float:
	return (font if font else S.title_font()).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## The biggest size up to `size` at which the words fit.
static func fit(text: String, size: int, room: float, font: Font = null) -> int:
	return mini(size, floori(size * room / maxf(1.0, width(text, size, font))))


## Dark letters on a light colour, and light ones on a dark colour.
static func ink_on(color: Color) -> Color:
	return S.INK if color.get_luminance() > 0.24 else S.PAPER


static func box(on: CanvasItem, rect: Rect2, color := S.INK, radius := 14) -> void:
	on.draw_style_box(S.box(color, radius), rect)


## A, or the key that does the same.
static func hit(on: CanvasItem, at: Vector2, r: float, pad: bool, edge := 0.0) -> void:
	if pad:
		if edge > 0.0:
			on.draw_circle(at, r + edge, S.INK, true, -1.0, true)
		on.draw_circle(at, r, GO, true, -1.0, true)
		words(on, at + Vector2(0, r * 0.42), "A", roundi(r * 1.2), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		return
	key(on, at, "Space", r * 1.5, GO, edge)


static func hit_width(r: float, pad: bool) -> float:
	return r * 2.0 if pad else _key_width("Space", r * 1.5)


static func _key_width(text: String, high: float) -> float:
	return maxf(high, width(text, roundi(high * 0.5), S.font(800)) + high * 0.55)


static func key(on: CanvasItem, at: Vector2, text: String, high: float, color: Color, edge := 0.0) -> void:
	var size := Vector2(_key_width(text, high), high)
	var rect := Rect2(at - size / 2.0, size)
	if edge > 0.0:
		box(on, rect.grow(edge), S.INK, roundi(high * 0.24 + edge))
	box(on, rect, color, roundi(high * 0.24))
	words(on, at + Vector2(0, high * 0.18), text, roundi(high * 0.5), ink_on(color), HORIZONTAL_ALIGNMENT_CENTER, S.font(800))


## A stick from above, with an arrow on either side. Two keys without a pad.
static func stick(on: CanvasItem, at: Vector2, r: float, right: bool, pad: bool, edge := false) -> void:
	var color := AIM if right else POWER
	if not pad:
		for side: float in [-1.0, 1.0]:
			var middle := at + Vector2(side * r * 0.95, 0)
			if right:
				key(on, middle, " ", r * 1.6, color)
				_arrow(on, middle + Vector2(side * r * 0.3, 0), side, r * 0.62, S.INK)
			else:
				key(on, middle, "A" if side < 0.0 else "D", r * 1.6, color)
		return
	if edge:
		on.draw_circle(at, r * 1.2, S.INK, true, -1.0, true)
	on.draw_circle(at, r * 0.92, color, false, r * 0.17, true)
	on.draw_circle(at, r * 0.62, color, true, -1.0, true)
	words(on, at + Vector2(0, r * 0.27), "R" if right else "L", roundi(r * 0.76), S.INK, HORIZONTAL_ALIGNMENT_CENTER, S.font(800))
	for side: float in [-1.0, 1.0]:
		if edge:
			_arrow(on, at + Vector2(side * r * 2.02, 0), side, r * 1.0, S.INK)
		_arrow(on, at + Vector2(side * r * 1.85, 0), side, r * 0.55, color)


## A triangle whose point is at `tip`.
static func _arrow(on: CanvasItem, tip: Vector2, side: float, size: float, color: Color) -> void:
	on.draw_colored_polygon(PackedVector2Array([
		tip, tip + Vector2(-side * size, -size), tip + Vector2(-side * size, size)]), color)


static func stick_width(r: float, right: bool, pad: bool) -> float:
	return r * (3.8 if pad else 3.5)


## A controller with only the three things that matter picked out and named.
static func controller(on: CanvasItem, at: Vector2, wide: float) -> void:
	var zoom := wide / 360.0
	on.draw_set_transform(at, 0.0, Vector2.ONE * zoom)
	if _body.is_empty():
		for i in range(0, BODY.size() - 1, 3):
			for step in 10:
				_body.append(BODY[i].bezier_interpolate(BODY[i + 1], BODY[i + 2], BODY[i + 3], step / 10.0))
	var around := _body.duplicate()
	around.append(_body[0])
	on.draw_set_transform(at + Vector2(0, 6), 0.0, Vector2.ONE * zoom)
	on.draw_polyline(around, S.INK, 14.0, true)
	on.draw_set_transform(at, 0.0, Vector2.ONE * zoom)
	on.draw_colored_polygon(_body, S.PAPER)
	on.draw_polyline(around, S.INK, 8.0, true)
	var faint := Color("a9a8a4")
	for spot: Vector2 in [Vector2(180, 62), Vector2(266, 56), Vector2(242, 80), Vector2(290, 80)]:
		on.draw_circle(spot, 11.0, faint, false, 4.0, true)
	on.draw_line(Vector2(108, 140), Vector2(146, 140), faint, 13.0)
	on.draw_line(Vector2(127, 121), Vector2(127, 159), faint, 13.0)
	for right: bool in [false, true]:
		var middle := Vector2(218, 136) if right else Vector2(96, 82)
		on.draw_circle(middle, 32.0, S.INK, true, -1.0, true)
		on.draw_circle(middle, 26.0, AIM if right else POWER, true, -1.0, true)
		on.draw_circle(middle, 17.0, S.INK, false, 5.0, true)
		for side: float in [-1.0, 1.0]:
			_arrow(on, middle + Vector2(side * 50, 0), side, 14.0, S.INK)
			_arrow(on, middle + Vector2(side * 46.5, 0), side, 8.5, AIM if right else POWER)
	on.draw_circle(Vector2(266, 106), 18.0, S.INK, true, -1.0, true)
	on.draw_circle(Vector2(266, 106), 14.5, GO, true, -1.0, true)
	words(on, Vector2(266, 113), "A", 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	on.draw_set_transform(Vector2.ZERO)
	words(on, at + Vector2(66, -4) * zoom, "Power", 30, POWER, HORIZONTAL_ALIGNMENT_CENTER, null, 12)
	words(on, at + Vector2(212, 246) * zoom, "Aim", 30, AIM, HORIZONTAL_ALIGNMENT_CENTER, null, 12)
	words(on, at + Vector2(352, 70) * zoom, "Hit", 30, GO_WORDS, HORIZONTAL_ALIGNMENT_LEFT, null, 12)


## The same lesson for the keyboard.
static func keyboard(on: CanvasItem, at: Vector2) -> void:
	for i in 3:
		var y := at.y + 34.0 + i * 66.0
		if i == 2:
			hit(on, Vector2(at.x + 60, y), 30.0, false, 5.0)
		else:
			stick(on, Vector2(at.x + 60, y), 28.0, i == 1, false)
		words(on, Vector2(at.x + 150, y + 11), ["Power", "Aim", "Hit"][i], 30, [POWER, AIM, GO_WORDS][i], HORIZONTAL_ALIGNMENT_LEFT, null, 12)
