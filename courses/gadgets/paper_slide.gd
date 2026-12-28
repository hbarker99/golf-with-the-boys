extends StaticBody3D
## A long sheet of paper to slide down, curled up at both sides so that balls stay on.
## `path` is [x, y, z] points in the course, from the top down, which it goes through
## smoothly. `wide` is the flat part and `curl` how far the sides curl up.

const FINE := 8
const SIDE := 5


func setup(piece: Piece) -> void:
	var wide := piece.number("wide", 6.0)
	var curl := piece.number("curl", 1.4)
	var line := smooth(piece.data.get("path", []))
	var back := piece.transform.affine_inverse()
	var rows: Array[PackedVector3Array] = []
	for i in line.size():
		var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var across := way.cross(Vector3.UP).normalized()
		var up := across.cross(way)
		var row := PackedVector3Array()
		# It opens out flat at the two ends.
		var rise := curl * smoothstep(0.0, 0.12, float(i) / line.size()) * (1.0 - 0.75 * smoothstep(0.86, 1.0, float(i) / line.size()))
		for side: float in [-1.0, 1.0]:
			for k in SIDE + 1:
				var turn := PI / 2.0 * (float(k) if side > 0.0 else float(SIDE - k)) / SIDE
				row.append(back * (line[i] + across * side * (wide / 2.0 + sin(turn) * curl) + up * (1.0 - cos(turn)) * rise + Vector3.UP * 0.01))
		rows.append(row)
	var faces := PackedVector3Array()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i in rows.size() - 1:
		for k in rows[i].size() - 1:
			for corner: Vector3 in [rows[i][k], rows[i + 1][k], rows[i + 1][k + 1], rows[i][k], rows[i + 1][k + 1], rows[i][k + 1]]:
				faces.append(corner)
				tool.add_vertex(corner)
	tool.generate_normals()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	Build.collision(self, shape)
	var look := Build.material(piece.color("fff6e0")).duplicate() as StandardMaterial3D
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	Build.mesh(self, tool.commit(), Vector3.ZERO, look)


static func smooth(path: Array) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for each: Array in path:
		points.append(Vector3(each[0], each[1], each[2]))
	var made: Array[Vector3] = []
	for i in points.size() - 1:
		for k in FINE:
			made.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / FINE))
	made.append(points[-1])
	return made
