extends StaticBody3D
## A document that has curled up into a smooth hump. `size` is how wide, high and long it
## is, and balls roll over it along its own z. `at` is the table under the middle.

const PARTS := 28


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(14, 1.1, 10))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var edge := func(i: int, x: float, low: bool) -> Vector3:
		var along := float(i) / PARTS
		return Vector3(x * size.x / 2.0, -0.3 if low else 0.004 + size.y * pow(sin(PI * along), 2.0), (0.5 - along) * size.z)
	for i in PARTS:
		var corners := PackedVector3Array()
		for each: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			corners.append(edge.call(each[0], each[1], false))
		for each: Array in [[i, -1.0], [i, 1.0], [i + 1, 1.0], [i + 1, -1.0]]:
			corners.append(edge.call(each[0], each[1], true))
		var shape := ConvexPolygonShape3D.new()
		shape.points = corners
		Build.collision(self, shape)
		for k: int in [0, 2, 1, 0, 3, 2, 0, 4, 7, 0, 7, 3, 1, 2, 6, 1, 6, 5]:
			tool.add_vertex(corners[k])
	tool.generate_normals()
	Build.mesh(self, tool.commit(), Vector3.ZERO, Build.grid_material(piece.color("f4f1e8")))
