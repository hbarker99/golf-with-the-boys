class_name Cover
extends CanvasLayer
## Cuts to black while a course is being built, which stops the game for a moment, gets
## everything on it drawn once, and then fades the new one in.

## The first pictures of a new course are slow as well, and its pieces still sort
## themselves out, so they stay hidden. In pictures, and in steps of the physics.
const HIDDEN_FRAMES := 3
const HIDDEN_STEPS := 4
const FADE := 0.35
## The real view gets a few pictures behind the sheet as well, because some graphics cards
## put off part of the work until then.
const SETTLING_FRAMES := 3
## The words only come up if you have to wait this long, in seconds.
const WORDS_AFTER := 0.5
## Something is wrong if it gets no further for this many pictures. Then play on.
const STUCK_AFTER := 200

## Everything on the course has been drawn once.
signal drawn

enum {CLEAR, OWED, HIDDEN, WARMING, SETTLING, KEPT, FADING}

## Draws everything once. Set by the sandbox: the course has to be known by then.
var warm := Callable()
var warmup := Warmup.new()

## Stays black after that, because there is more to come.
var keep := false

var _state := CLEAR
## Something other than the course that is being drawn for the first time.
var _other: Warmup
var _sheet: ColorRect
var _words: VBoxContainer
var _bar: ProgressBar
var _small: Label
var _frames := 0
var _step := 0
var _waited := 0.0
var _stuck := 0


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_sheet = ColorRect.new()
	_sheet.color = Color.BLACK
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	# See-through rather than hidden, so that it is ready to show at once.
	_sheet.modulate.a = 0.0
	add_child(_sheet)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.add_child(middle)
	_words = VBoxContainer.new()
	_words.add_theme_constant_override("separation", 14)
	_words.visible = false
	middle.add_child(_words)
	var title := Label.new()
	title.text = "Mowing the greens"
	title.add_theme_font_size_override("font_size", 34)
	_small = Label.new()
	_small.add_theme_color_override("font_color", Color("b9bdc4"))
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.custom_minimum_size = Vector2(420, 10)
	for each: Control in [title, _bar, _small]:
		_words.add_child(each)
	for each: Label in [title, _small]:
		each.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	say("")
	add_child(warmup)
	warmup.finished.connect(func() -> void:
		if _state == WARMING:
			_state = SETTLING
			_frames = SETTLING_FRAMES)


## Goes black straight away, before anything after this call has run.
func drop() -> void:
	owe()
	if not _behind_menu():
		_hide()
		RenderingServer.force_draw()


## There is a new course. It gets drawn as soon as the menu is out of the way.
func owe() -> void:
	_state = OWED
	_blind(false)
	warmup.stop()


## Stays black, with the bar, until `other` has drawn whatever it was started on. The course
## carries on where it was after that.
func wait_for(other: Warmup) -> void:
	_other = other
	_sheet.modulate.a = 1.0
	_waited = 0.0
	_bar.value = 0.0
	_stuck = 0
	_small.text = "Only the first game takes this long."


## Whether nothing can be seen yet.
func down() -> bool:
	return _other != null or _state in [HIDDEN, WARMING, SETTLING, KEPT]


## Without a screen there is nothing to draw on.
func can_draw() -> bool:
	return DisplayServer.get_name() != "headless"


## The small words under the bar.
func say(words: String) -> void:
	_small.text = words if words else "Only the first game on a hole takes this long."


func _hide() -> void:
	_state = HIDDEN
	_blind(true)
	_sheet.modulate.a = 1.0
	# Still there if this comes right after another one.
	_words.visible = keep and _words.visible
	_frames = HIDDEN_FRAMES
	_step = Engine.get_physics_frames() + HIDDEN_STEPS
	_waited = 0.0
	_bar.value = 0.0
	_stuck = 0


## Nothing of the course is drawn until the warm-up does it bit by bit. Black sheet or not,
## the first picture with all of it would hold the game up for many seconds.
func _blind(on: bool) -> void:
	var root := get_tree().root
	RenderingServer.viewport_set_disable_3d(root.get_viewport_rid(), on or root.disable_3d)


func _behind_menu() -> bool:
	return get_tree().root.disable_3d


## The words and the bar while something is drawn for the first time.
func _follow(what: Warmup, delta: float) -> void:
	_waited += delta
	_words.visible = _words.visible or _waited > WORDS_AFTER
	_stuck = 0 if what.part != _bar.value else _stuck + 1
	_bar.value = what.part
	if _stuck > STUCK_AFTER:
		what.stop()


func _process(delta: float) -> void:
	if _other:
		if _other.active:
			_follow(_other, delta)
			return
		_other = null
		_words.visible = false
		say("")
		if _state == CLEAR:
			_state = FADING
	if down() and _behind_menu() and not keep:
		# The menu came up, so the course can wait until it goes away again.
		owe()
		_sheet.modulate.a = 0.0
	match _state:
		OWED:
			if not _behind_menu():
				_hide()
			elif _sheet.modulate.a > 0.0:
				_fade(delta)
		HIDDEN:
			_frames -= 1
			if _frames <= 0 and Engine.get_physics_frames() >= _step:
				_blind(false)
				if warm.is_valid() and can_draw():
					_state = WARMING
					warm.call()
				else:
					_state = FADING
		WARMING:
			_follow(warmup, delta)
		SETTLING:
			_frames -= 1
			if _frames <= 0:
				_state = KEPT if keep else FADING
				say("")
				drawn.emit()
		FADING:
			_words.visible = false
			_fade(delta)
			if _sheet.modulate.a == 0.0:
				_state = CLEAR


func _fade(delta: float) -> void:
	_sheet.modulate.a = move_toward(_sheet.modulate.a, 0.0, minf(delta, 0.05) / FADE)
