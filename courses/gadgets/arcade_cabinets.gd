extends StaticBody3D
## A row of `count` arcade machines side by side along its x, all facing +z. `size` is one of
## them. `names` are lit up on top, and used again when they run out.

func setup(piece: Piece) -> void:
	var one := piece.size(Vector3(3.5, 3.8, 3))
	var count := int(piece.number("count", 6))
	var names: Array = piece.data.get("names", ["ZAP", "LUCK", "FORE!", "BONK", "WHY", "PUTT"])
	var paints := ["ff4fa0", "2fd8ff", "ffd21f", "5dff6a", "9a5cff", "ff8a2a"]
	collision_layer = Build.SOLID
	Build.collision(self, Build.box_shape(Vector3(one.x * count, one.y, one.z)), Vector3.UP * one.y / 2.0)
	for i in count:
		var x := (i + 0.5 - count / 2.0) * one.x
		var paint := Color(paints[i % paints.size()])
		Build.mesh(self, Build.box_mesh(Vector3(one.x - 0.12, one.y, one.z)), Vector3(x, one.y / 2.0, 0), Build.material(Color("241a5c").lerp(paint, 0.12)))
		Build.mesh(self, Build.box_mesh(Vector3(one.x - 0.1, 0.12, one.z + 0.04)), Vector3(x, one.y - 0.06, 0), Build.material(paint, 0.9))
		var screen := Build.mesh(self, Build.box_mesh(Vector3(one.x * 0.7, one.y * 0.32, 0.06)), Vector3(x, one.y * 0.56, one.z / 2.0 + 0.02), Build.material(paint.darkened(0.35), 0.8))
		screen.add_to_group("arcade_screens")
		var word := Label3D.new()
		word.text = str(names[i % names.size()])
		word.font_size = 120
		word.pixel_size = 0.0062
		word.modulate = paint.lightened(0.4)
		word.outline_modulate = Color("14062a")
		word.outline_size = 20
		word.position = Vector3(x, one.y * 0.86, one.z / 2.0 + 0.05)
		add_child(word)
		word.add_to_group("arcade_screens")
