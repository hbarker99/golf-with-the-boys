extends Node3D
## Knee-high painted boards with posts and bunting, along `path`, [x, z] each. `height` is
## the boards'. They are solid down to the ground, so nothing rolls underneath.

const FLAGS := ["c22f2f", "e8b93a", "2c56a5", "f4efe2"]


func setup(piece: Piece) -> void:
	var ground: GDScript = piece.course.gadget("yard_ground.gd")
	var file := str(piece.data.get("lawn", ""))
	var tall := piece.number("height", 1.1)
	var body := StaticBody3D.new()
	add_child(body)
	var boards := {"f4efe2": [], "c22f2f": []}
	var posts: Array[Transform3D] = []
	var flags := [[], [], [], []]
	var path: Array = piece.data.path
	for i in path.size() - 1:
		var from := Vector2(path[i][0], path[i][1])
		var to := Vector2(path[i + 1][0], path[i + 1][1])
		var count := maxi(1, roundi(from.distance_to(to) / 3.0))
		for k in count:
			var a := from.lerp(to, float(k) / count)
			var b := from.lerp(to, float(k + 1) / count)
			var start := Vector3(a.x, ground.height(piece.course, file, a.x, a.y), a.y)
			var end := Vector3(b.x, ground.height(piece.course, file, b.x, b.y), b.y)
			var long := start.distance_to(end)
			var turn := Basis.looking_at(end - start)
			var middle := (start + end) / 2.0
			# Deep in the ground, where the lawn curves between the posts.
			var shape := Build.collision(body, Build.box_shape(Vector3(0.36, tall + 1.0, long + 0.1)), middle + Vector3.UP * (tall - 1.0) / 2.0)
			shape.basis = turn
			boards["f4efe2" if k % 2 else "c22f2f"].append(Transform3D(turn.scaled_local(Vector3(0.3, tall + 0.4, long)), middle + Vector3.UP * (tall - 0.4) / 2.0))
			posts.append(Transform3D(Basis(), start + Vector3.UP * 1.1))
			for f in 5:
				var hang := start.lerp(end, (f + 0.5) / 5.0) + Vector3.UP * (2.0 - 0.25 * sin(PI * (f + 0.5) / 5.0))
				flags[(f + k) % 4].append(Transform3D(turn, hang))
		var last := path[i + 1] as Array
		posts.append(Transform3D(Basis(), Vector3(last[0], ground.height(piece.course, file, last[0], last[1]) + 1.1, last[1])))
	for tint: String in boards:
		many(self, Build.box_mesh(Vector3.ONE), boards[tint], Build.material(Color(tint)))
	many(self, Build.cylinder_mesh(0.09, 2.2), posts, Build.material(Color("5a4632")))
	var flag := PrismMesh.new()
	flag.size = Vector3(0.36, 0.5, 0.04)
	for i in 4:
		var turned := []
		for each: Transform3D in flags[i]:
			turned.append(each * Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI), Vector3.ZERO))
		many(self, flag, turned, Build.material(Color(FLAGS[i])))


static func many(parent: Node, shape: Mesh, places: Array, look: Material) -> MultiMeshInstance3D:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = shape
	crowd.instance_count = places.size()
	for i in places.size():
		crowd.set_instance_transform(i, places[i])
	var made := MultiMeshInstance3D.new()
	made.multimesh = crowd
	made.material_override = look
	parent.add_child(made)
	return made
