extends Node3D
## A swimming pool let into a deck, shallow enough to putt out of: it slopes down at both
## ends. In the water a ball floats down and slows. `at` is the middle, level with the
## deck, and `size` is [across, how deep, along its own z].

const THICK := 0.4

var _id := ""
var _size := Vector3.ONE


func setup(piece: Piece) -> void:
	_id = piece.id
	_size = piece.size(Vector3(7, 0.8, 11))
	var body := StaticBody3D.new()
	add_child(body)
	var tile := Build.material(piece.color("a8e6f0"))
	var slope := _size.z * 0.36
	var ends := [_size.z / 2.0, _size.z / 2.0 - slope, -_size.z / 2.0 + slope, -_size.z / 2.0]
	var highs := [0.0, -_size.y, -_size.y, 0.0]
	for i in 3:
		var points := PackedVector3Array()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 2:
			for x: float in [-_size.x / 2.0, _size.x / 2.0]:
				points.append(Vector3(x, highs[i + k], ends[i + k]))
		for corner: int in [0, 2, 1, 1, 2, 3]:
			tool.add_vertex(points[corner])
		tool.generate_normals()
		Build.mesh(body, tool.commit(), Vector3.ZERO, tile)
		for k in 4:
			points.append(points[k] + Vector3.DOWN * THICK)
		var block := ConvexPolygonShape3D.new()
		block.points = points
		Build.collision(body, block)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (_size.x / 2.0 + 0.1), -_size.y / 2.0 - 0.02, 0)
		Build.collision(body, Build.box_shape(Vector3(0.2, _size.y, _size.z)), at)
		Build.mesh(body, Build.box_mesh(Vector3(0.2, _size.y, _size.z)), at, tile)
	var plane := PlaneMesh.new()
	plane.size = Vector2(_size.x, _size.z * 0.94)
	Build.mesh(self, plane, Vector3.DOWN * 0.06, Build.material(Color(0.2, 0.72, 0.92, 0.5)))


func _enter_tree() -> void:
	Water.add(_id, holds_water)


func _exit_tree() -> void:
	Water.remove(_id)


func holds_water(point: Vector3) -> bool:
	var at := to_local(point)
	return absf(at.x) < _size.x / 2.0 and absf(at.z) < _size.z / 2.0 and at.y < 0.0 and at.y > -_size.y - 0.5
