class_name Cover
extends CanvasLayer
## Cuts to black while a course is being built, which stops the game for a moment,
## and then fades the new one in.

## The first pictures of a new course are slow as well, so they stay hidden.
const HIDDEN_FRAMES := 3
const FADE := 0.35

var _sheet: ColorRect
var _hidden := 0


func _ready() -> void:
	layer = 20
	_sheet = ColorRect.new()
	_sheet.color = Color.BLACK
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	# See-through rather than hidden, so that it is ready to show at once.
	_sheet.modulate.a = 0.0
	add_child(_sheet)


## Goes black straight away, before anything after this call has run.
func drop() -> void:
	_sheet.modulate.a = 1.0
	_hidden = HIDDEN_FRAMES
	RenderingServer.force_draw()


func _process(delta: float) -> void:
	if _hidden > 0:
		_hidden -= 1
	elif _sheet.modulate.a > 0.0:
		_sheet.modulate.a = move_toward(_sheet.modulate.a, 0.0, minf(delta, 0.05) / FADE)
