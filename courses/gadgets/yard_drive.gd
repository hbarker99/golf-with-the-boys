extends Node3D
## The drive: a strip of gravel lying on the lawn along `path`, [x, z] each, `width` metres
## wide. It is only paint, so the ball rolls on the lawn underneath.


func setup(piece: Piece) -> void:
	var ground: GDScript = piece.course.gadget("yard_ground.gd")
	var file := str(piece.data.get("lawn", ""))
	var half := piece.number("width", 8.0) / 2.0
	var path: Array = piece.data.path
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size() - 1:
		var from := Vector2(path[i][0], path[i][1])
		var to := Vector2(path[i + 1][0], path[i + 1][1])
		var out := (to - from).normalized().orthogonal() * half
		var count := maxi(1, ceili(from.distance_to(to) / 1.5))
		for k in count:
			for lane in 6:
				var corners: Array[Vector3] = []
				for each: Array in [[k, lane], [k + 1, lane], [k + 1, lane + 1], [k, lane + 1]]:
					var at := from.lerp(to, float(each[0]) / count) + out * (float(each[1]) / 3.0 - 1.0)
					corners.append(Vector3(at.x, float(ground.height(piece.course, file, at.x, at.y)) + 0.03, at.y))
				for c: int in [0, 1, 2, 0, 2, 3]:
					tool.set_normal(Vector3.UP)
					tool.add_vertex(corners[c])
	var gravel := StandardMaterial3D.new()
	gravel.albedo_color = piece.color("a08d6c")
	gravel.roughness = 0.95
	gravel.cull_mode = BaseMaterial3D.CULL_DISABLED
	Build.mesh(self, tool.commit(), Vector3.ZERO, gravel)
