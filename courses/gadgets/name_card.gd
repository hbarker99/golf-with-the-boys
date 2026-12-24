extends StaticBody3D
## A folded name card. `text` is on both sides, and `size` is how wide, tall and deep it is.


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(5.4, 1.9, 2.0))
	var made := Build.slab(PackedVector2Array([Vector2(-size.z / 2.0, 0), Vector2(size.z / 2.0, 0), Vector2(0.06, size.y), Vector2(-0.06, size.y)]), size.x)
	var turned := Build.collision(self, made.shape)
	turned.rotation.y = PI / 2.0
	Build.mesh(self, made.mesh, Vector3.ZERO, Build.material(Color("f7f5ee"))).rotation.y = PI / 2.0
	var lean := atan2(size.z / 2.0, size.y)
	for side: float in [-1.0, 1.0]:
		var name := Label3D.new()
		name.text = str(piece.data.get("text", ""))
		name.font_size = 120
		name.outline_size = 0
		name.modulate = Color("1c1d20")
		name.pixel_size = minf(0.0105, size.x * 0.0155 / maxf(4.0, name.text.length()))
		name.double_sided = false
		name.position = Vector3(0, size.y * 0.48, side * (size.z * 0.26 + 0.03))
		name.rotation = Vector3(-lean, 0 if side > 0.0 else PI, 0)
		if side < 0.0:
			name.rotation = Vector3(0, PI, 0)
			name.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -lean)
		add_child(name)
