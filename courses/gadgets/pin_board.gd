extends Node3D
## The lit board that stands up behind a pinball table. `at` is the middle of its foot.


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(46, 27, 1.5))
	Build.mesh(self, Build.box_mesh(size), Vector3.UP * size.y / 2.0, Build.material(Color("3a1266"), 0.3))
	Build.mesh(self, Build.cylinder_mesh(8.0, 0.2), Vector3(0, size.y * 0.42, size.z / 2.0), Build.material(Color("ffb02a"), 0.6)).rotation_degrees.x = 90.0
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.6, size.y, 0.6)), Vector3(side * size.x / 2.0, size.y / 2.0, size.z / 2.0), Build.material(Color("ffd21f"), 0.9))
	Build.mesh(self, Build.box_mesh(Vector3(size.x, 0.6, 0.6)), Vector3(0, size.y, size.z / 2.0), Build.material(Color("ffd21f"), 0.9))
	_words("BIG SHOT", size.y * 0.76, 500, Color("7fe8ff"), size.z)
	_words("BALL 1    00000040", size.y * 0.42, 190, Color("ffe9a0"), size.z)


func _words(text: String, high: float, font: int, color: Color, deep: float) -> void:
	var made := Label3D.new()
	made.text = text
	made.font_size = font
	made.pixel_size = 0.016
	made.outline_size = 40
	made.modulate = color
	made.outline_modulate = Color("14062a")
	made.position = Vector3(0, high, deep / 2.0 + 0.25)
	add_child(made)
