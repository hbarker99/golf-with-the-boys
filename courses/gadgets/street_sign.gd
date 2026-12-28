extends Node3D
## A neon sign, only to look at: `text` and `color`, with letters `high` metres tall. It
## faces its own +z.


func setup(piece: Piece) -> void:
	var word := Label3D.new()
	word.text = str(piece.data.get("text", ""))
	word.font_size = 160
	word.pixel_size = piece.number("high", 2.4) / 120.0
	word.modulate = piece.color("ff4fa0")
	word.outline_size = 24
	word.outline_modulate = Color("14062a")
	word.double_sided = false
	add_child(word)
