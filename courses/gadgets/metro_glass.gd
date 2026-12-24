extends StaticBody3D
## Sheets of glass that stop a ball. `panes` is a list of [x, y, z, wide, high, deep], each
## with the middle of the pane first.


func setup(piece: Piece) -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(piece.color("6ad8ff"), 0.13)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	for each: Array in piece.data.get("panes", []):
		var at := Vector3(each[0], each[1], each[2])
		var size := Vector3(each[3], each[4], each[5])
		Build.collision(self, Build.box_shape(size), at)
		Build.mesh(self, Build.box_mesh(size), at, glass)
