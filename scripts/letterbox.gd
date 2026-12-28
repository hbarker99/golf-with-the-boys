class_name Letterbox
extends CanvasLayer
## Black bars along the top and bottom of the screen, with a title, for the parts
## you only watch.

## Height of a bar, as a share of the screen.
const BAR := 0.085

var _title: Label
var _small: Label
var _hint: Label


func _ready() -> void:
	visible = false
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0 - BAR
		bar.anchor_bottom = BAR if top else 1.0
	_title = _text(64, HORIZONTAL_ALIGNMENT_LEFT, -0.115 - BAR)
	_small = _text(28, HORIZONTAL_ALIGNMENT_LEFT, -0.16 - BAR)
	_hint = _text(20, HORIZONTAL_ALIGNMENT_RIGHT, -BAR * 0.72)


func _text(size: int, align: HorizontalAlignment, up: float) -> Label:
	var made := Label.new()
	made.horizontal_alignment = align
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", Hud.PAPER)
	made.add_theme_color_override("font_outline_color", Hud.INK)
	made.add_theme_constant_override("outline_size", size / 5)
	add_child(made)
	made.anchor_left = 0.04
	made.anchor_right = 0.96
	made.anchor_top = 1.0 + up
	made.anchor_bottom = made.anchor_top
	return made


## `small` is the line above the title.
func open(title: String, small: String) -> void:
	_title.text = title
	_small.text = small
	visible = true


func set_pad(pad: bool) -> void:
	_hint.text = "Any button to skip" if pad else "Any key to skip"
