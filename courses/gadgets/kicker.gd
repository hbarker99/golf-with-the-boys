extends StaticBody3D
## A launch ramp that gets steeper as it goes, so the ball rolls on smoothly and
## leaves steeply. `at` is the middle of its low edge and it climbs towards its own
## negative z. `size` is [width, height, length].

const PARTS := 14


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(6, 3, 6))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var edges: Array = []
	for i in PARTS + 1:
		var along := float(i) / PARTS
		var up := size.y * pow(along, 1.6)
		edges.append([Vector3(-size.x / 2, up, -size.z * along), Vector3(size.x / 2, up, -size.z * along),
			Vector3(size.x / 2, -0.9, -size.z * along), Vector3(-size.x / 2, -0.9, -size.z * along)])
	for i in PARTS:
		for k in 4:
			var a: Vector3 = edges[i][k]
			var b: Vector3 = edges[i][(k + 1) % 4]
			var c: Vector3 = edges[i + 1][k]
			var d: Vector3 = edges[i + 1][(k + 1) % 4]
			for corner: Vector3 in [a, c, d, a, d, b]:
				tool.add_vertex(corner)
	var last: Array = edges[PARTS]
	for corner: Vector3 in [last[0], last[2], last[1], last[0], last[3], last[2]]:
		tool.add_vertex(corner)
	tool.generate_normals()
	var skin := tool.commit()
	Build.mesh(self, skin, Vector3.ZERO, Build.grid_material(piece.color("d6452f")))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(skin.get_faces())
	Build.collision(self, shape)
