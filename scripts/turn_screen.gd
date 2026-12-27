class_name TurnScreen
extends Control
## What goes with one player's go: their flag on the ball while the controller changes
## hands, a hint for aiming, everyone's shots, and the news when a ball goes in.

const S := preload("res://scripts/menu/style.gd")
const BOTH := HORIZONTAL_ALIGNMENT_CENTER
## How long the flag takes to unfurl.
const UNFURL := 0.45
const POLE := 340.0
## The news slides in, stays and slides out.
const SLIDE := 0.32
const NEWS := 2.9
const LEAN := 0.18
## What else there is, for anyone who knows the basics.
const MORE_PAD: Array[String] = ["D-pad  look around", "LT/RT  zoom", "LB  slow, careful aim"]
const MORE_KEYS: Array[String] = ["Right mouse, wheel  look around", "Shift  slow, careful aim"]

## Whether to draw a pad or keys.
var pad := true
## Or neither. A phone has its own buttons, on top of this.
var touch := false
## Where the ball is on the screen, and the far end of the line that shows the aim.
var ball_at := Vector2.ZERO
var aim_at := Vector2.ZERO
var rows: Array[Dictionary] = []
## Where the player is, if that is somewhere else.
var away := ""

var _who := ""
var _color := Color.WHITE
var _lesson := false
var _open := 0.0
var _hint := 0.0
var _hinting := false
var _news := {}
var _news_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The controller is going to `who`. With `lesson` it shows what does what as well.
func hand_over(who: String, color: Color, lesson: bool) -> void:
	if who != _who:
		_open = 0.0
	_who = who
	_color = color
	_lesson = lesson


func taken() -> void:
	_who = ""


## Points out how to aim, for as long as nobody has.
func hint_aim(on: bool) -> void:
	_hinting = on


## `news` has the name, their color, a headline, something to say, and who is next.
func tell(news: Dictionary) -> void:
	_news = news
	_news_time = 0.0


func hush() -> void:
	_news = {}


func telling() -> bool:
	return not _news.is_empty()


func _process(delta: float) -> void:
	_open = minf(1.0, _open + delta / UNFURL)
	_hint = move_toward(_hint, 1.0 if _hinting else 0.0, delta * 5.0)
	if telling():
		_news_time += delta
		if _news_time > NEWS:
			hush()
	queue_redraw()


func _draw() -> void:
	_draw_rows()
	if not _who.is_empty():
		_draw_start()
	elif _hint > 0.0:
		_draw_hint()
	if telling():
		_draw_news()


# --- Everyone's shots ----------------------------------------------------

func _draw_rows() -> void:
	var y := 24.0
	for row in rows:
		var big: bool = row.now
		var size := 28 if big else 21
		var r := 19.0 if big else 13.0
		# Room for the whole name, within reason.
		var wide := Glyphs.width(row.name, size, S.font(700)) + r * 2 + (130.0 if row.done else 76.0)
		var rect := Rect2(28, y, clampf(wide, 250 if big else 214, 380), 58 if big else 38)
		if big:
			Glyphs.box(self, rect.grow(4), S.GOLD, 18)
		Glyphs.box(self, rect, S.INK)
		var middle := rect.get_center().y
		var quiet := S.QUIET if row.done and not big else S.PAPER
		draw_set_transform(Vector2(rect.position.x + 12, middle - r))
		S.draw_ball(self, row.look, r)
		if Color(row.look.color).get_luminance() < 0.2:
			# A black ball would get lost on the dark.
			draw_circle(Vector2(r, r), r, S.QUIET, false, 2.0, true)
		draw_set_transform(Vector2.ZERO)
		var right := rect.end.x - 16.0
		if row.done:
			var badge := "out" if row.slow else "in"
			wide = Glyphs.width(badge, 17, S.font(800)) + 16
			Glyphs.box(self, Rect2(right - wide, middle - 13, wide, 26), S.CORAL if row.slow else S.GOLD, 8)
			Glyphs.words(self, Vector2(right - wide / 2.0, middle + 6), badge, 17, S.PAPER if row.slow else S.INK, BOTH, S.font(800))
			right -= wide + 10.0
		var shots := str(int(row.shots))
		Glyphs.words(self, Vector2(right, middle + size * 0.36), shots, size, quiet, HORIZONTAL_ALIGNMENT_RIGHT, S.font(800))
		var left := rect.position.x + 24 + r * 2
		var room := right - Glyphs.width(shots, size, S.font(800)) - 10.0 - left
		Glyphs.words(self, Vector2(left, middle + size * 0.36), row.name, Glyphs.fit(row.name, size, room, S.font(700)), quiet, HORIZONTAL_ALIGNMENT_LEFT, S.font(700))
		y = rect.end.y + (12.0 if big else 8.0)


# --- Taking the controller -----------------------------------------------

func _draw_start() -> void:
	# Somewhere on the screen, even if the ball isn't.
	var foot := ball_at.clamp(Vector2(320, POLE + 90), size - Vector2(480, 250))
	_draw_flag(foot - Vector2(0, 8))
	var middle := Vector2(size.x / 2.0, size.y - 172.0)
	var beat := Time.get_ticks_msec() / 1000.0
	var wave := fposmod(beat, 1.3) / 1.3
	if pad and not touch:
		draw_circle(middle, 74.0 + 44.0 * wave, Color(Glyphs.GO, 0.8 * (1.0 - wave)), false, 9.0, true)
	if not touch:
		Glyphs.hit(self, middle, 66.0 + 4.0 * sin(beat * TAU / 1.3), pad, 7.0)
	var words := "when you've got it, %s" % _who if pad else "when you're ready, %s" % _who
	if not away.is_empty():
		words = "%s is up, at %s" % [_who, away]
	Glyphs.words(self, Vector2(size.x / 2.0, size.y - 42.0), words, Glyphs.fit(words, 46, 800.0), S.PAPER, BOTH, null, 16)
	if touch:
		pass
	elif _lesson:
		if pad:
			Glyphs.controller(self, size - Vector2(420, 262), 300.0)
		else:
			Glyphs.keyboard(self, size - Vector2(330, 240))
	else:
		var more := MORE_PAD if pad else MORE_KEYS
		for i in more.size():
			Glyphs.words(self, Vector2(28, size.y - 28.0 - (more.size() - 1 - i) * 30.0), more[i], 21, S.PAPER, HORIZONTAL_ALIGNMENT_LEFT, S.font(600), 8)


func _draw_flag(foot: Vector2) -> void:
	var up := 1.0 - pow(1.0 - _open, 3.0)
	var top := foot - Vector2(0, POLE * minf(1.0, up * 1.6))
	draw_line(foot, top, S.INK, 16.0, true)
	draw_circle(top, 11.0, S.INK, true, -1.0, true)
	draw_line(foot, top, S.PAPER, 8.0, true)
	draw_circle(top, 6.0, S.PAPER, true, -1.0, true)
	var letters := Glyphs.fit(_who, 100, 400.0)
	var high := maxf(110.0, letters * 1.6)
	var wide := (Glyphs.width(_who, letters) + 90.0) * up
	if wide < 40.0:
		return
	var beat := Time.get_ticks_msec() / 1000.0
	var ripple := func(part: float) -> float: return sin(part * 6.0 - beat * 4.0) * 11.0 * part
	var cloth := PackedVector2Array()
	var parts := 16
	for i in parts + 1:
		var part := float(i) / parts
		cloth.append(top + Vector2(4 + part * wide, 8 + ripple.call(part)))
	cloth.append(top + Vector2(4 + wide - 26, 8 + high / 2.0 + ripple.call(1.0)))
	for i in parts + 1:
		var part := 1.0 - float(i) / parts
		cloth.append(top + Vector2(4 + part * wide, 8 + high + ripple.call(part)))
	draw_colored_polygon(cloth, _color)
	cloth.append(cloth[0])
	draw_polyline(cloth, S.INK if _color.get_luminance() > 0.2 else S.PAPER, 7.0, true)
	if up > 0.85:
		var at := top + Vector2((wide - 20) / 2.0, 8 + high / 2.0 + letters * 0.36 + ripple.call(0.5))
		Glyphs.words(self, at, _who, letters, Color(Glyphs.ink_on(_color), (up - 0.85) / 0.15), BOTH)


func _draw_hint() -> void:
	var r := 19.0
	var words := "Drag to aim" if touch else "Aim"
	var stick := 0.0 if touch else Glyphs.stick_width(r, true, pad)
	var wide := stick + Glyphs.width(words, 25, S.font(700)) + (32.0 if touch else 44.0)
	var rect := Rect2(aim_at + Vector2(52, -46), Vector2(wide, 54))
	rect.position = rect.position.clamp(Vector2(300, 100), size - Vector2(wide + 30, 240))
	draw_set_transform(Vector2(0, 14.0 * (1.0 - _hint)))
	Glyphs.box(self, rect, Color(S.INK, _hint))
	if not touch:
		Glyphs.stick(self, rect.position + Vector2(14 + stick / 2.0, 27), r, true, pad)
	Glyphs.words(self, rect.position + Vector2(wide - 16, 36), words, 25, S.PAPER, HORIZONTAL_ALIGNMENT_RIGHT, S.font(700))
	draw_set_transform(Vector2.ZERO)


# --- The news ------------------------------------------------------------

func _draw_news() -> void:
	var enter := 1.0 - pow(1.0 - clampf(_news_time / SLIDE, 0.0, 1.0), 3.0)
	var leave := pow(clampf((_news_time - NEWS + SLIDE) / SLIDE, 0.0, 1.0), 2.0)
	var off := size.x * 1.25 * (enter - 1.0 + leave)
	var top := size.y * 0.66
	var high := 184.0
	var color: Color = _news.color
	# Each stripe a little behind the last.
	_band(off * 1.12, top - 16, 18, S.INK)
	_band(off * 1.2, top + high - 2, 18, S.CORAL)
	_band(off, top, high, color)
	var ink := Glyphs.ink_on(color)
	var x := 90.0 + off + 60.0 * (1.0 - enter)
	var letters := Glyphs.fit(_news.name, 128, size.x * 0.4)
	Glyphs.words(self, Vector2(x, top + high / 2.0 + letters * 0.37), _news.name, letters, ink)
	x += Glyphs.width(_news.name, letters) + 64.0
	var room := size.x - 80.0 - (x - off)
	Glyphs.words(self, Vector2(x, top + 88), _news.headline, Glyphs.fit(_news.headline, 62, room), ink)
	Glyphs.words(self, Vector2(x, top + 136), _news.line, Glyphs.fit(_news.line, 30, room, S.font(700)), ink, HORIZONTAL_ALIGNMENT_LEFT, S.font(700))
	if _news.get("next", "") != "":
		var words := "Next: %s" % _news.next
		var wide := Glyphs.width(words, 26, S.font(700)) + 40.0
		var part := clampf((_news_time - 0.6) / 0.2, 0.0, 1.0) * (1.0 - leave)
		var rect := Rect2(size.x - 60 - wide, top + high + 30 + 12 * (1.0 - part), wide, 48)
		Glyphs.box(self, rect, Color(S.INK, part))
		Glyphs.words(self, rect.position + Vector2(20, 33), words, 26, Color(S.PAPER, part), HORIZONTAL_ALIGNMENT_LEFT, S.font(700))


## Right across the screen, with slanted ends for when it comes and goes.
func _band(off: float, top: float, high: float, color: Color) -> void:
	var slant := high * LEAN
	draw_colored_polygon(PackedVector2Array([
		Vector2(off - 60 + slant, top), Vector2(off + size.x + 60 + slant, top),
		Vector2(off + size.x + 60, top + high), Vector2(off - 60, top + high)]), color)
