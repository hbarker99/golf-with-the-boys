extends Node3D
## Solid ground up to `high`, filling in behind walls, so that a ball that hops over one
## lands on top and can be putted off again. It fans out from the first of its `points`,
## each [x, z], to all the others.


func setup(piece: Piece) -> void:
	var points: Array = piece.data.get("points", [])
	var high := piece.number("high", 1.4)
	var look := Build.material(piece.color("3a2a86"), piece.number("glow", 0.1))
	var body := StaticBody3D.new()
	add_child(body)
	var flat := Basis(Vector3.RIGHT, -PI / 2.0)
	for i in range(1, points.size() - 1):
		var outline := PackedVector2Array()
		for each: Array in [points[0], points[i], points[i + 1]]:
			outline.append(Vector2(each[0], -float(each[1])))
		if (outline[1] - outline[0]).cross(outline[2] - outline[0]) < 0.0:
			outline.reverse()
		var made := Build.slab(outline, high)
		Build.collision(body, made.shape, Vector3.UP * high / 2.0).basis = flat
		Build.mesh(body, made.mesh, Vector3.UP * high / 2.0, look).basis = flat
