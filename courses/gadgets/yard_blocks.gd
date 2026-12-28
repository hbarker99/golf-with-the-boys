extends Node3D
## Plain buildings from their outlines on the map. `blocks` is a list of
## {"outline": [[x, z], ...], "from", "to", "color", "solid"}: the outline seen from the
## piece itself, the heights it goes from and to, and whether a ball can hit it. One with a
## `model` isn't drawn once that file is there, and is then only what a ball hits.


func setup(piece: Piece) -> void:
	var tools := {}
	var masonry: GDScript = piece.course.gadget("yard_models.gd")
	for each: Dictionary in piece.data.get("blocks", []):
		var outline := PackedVector2Array()
		for corner: Array in each.outline:
			outline.append(Vector2(corner[0], corner[1]))
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		if each.get("solid", false):
			_solid(outline, float(each.from), float(each.to))
		var models := piece.course.gadget_folder.path_join("../models/").simplify_path()
		if each.has("model") and FileAccess.file_exists(models.path_join(str(each.model))):
			continue
		var tint := str(each.get("color", "d8c08a"))
		if not tools.has(tint):
			tools[tint] = SurfaceTool.new()
			tools[tint].begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[tint].set_smooth_group(-1)
		_wall(tools[tint], outline, float(each.from), float(each.to))
	for tint: String in tools:
		tools[tint].generate_normals()
		Build.mesh(self, tools[tint].commit(), Vector3.ZERO, masonry.masonry(Color(tint), Color(tint).s > 0.5 and Color(tint).h < 0.07))


func _wall(tool: SurfaceTool, outline: PackedVector2Array, low: float, high: float) -> void:
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for corner: Vector3 in [
				Vector3(a.x, low, a.y), Vector3(b.x, low, b.y), Vector3(b.x, high, b.y),
				Vector3(a.x, low, a.y), Vector3(b.x, high, b.y), Vector3(a.x, high, a.y)]:
			tool.add_vertex(corner)
	var parts := Geometry2D.triangulate_polygon(outline)
	for i in range(0, parts.size(), 3):
		var three := [outline[parts[i]], outline[parts[i + 1]], outline[parts[i + 2]]]
		if (three[1] - three[0]).cross(three[2] - three[0]) < 0.0:
			three.reverse()
		for corner: Vector2 in three:
			tool.add_vertex(Vector3(corner.x, high, corner.y))


## Cut into convex parts that are solid right through, so that nothing gets stuck in a wall.
func _solid(outline: PackedVector2Array, low: float, high: float) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for part in Geometry2D.decompose_polygon_in_convex(outline):
		var points := PackedVector3Array()
		for corner in part:
			points.append(Vector3(corner.x, low, corner.y))
			points.append(Vector3(corner.x, high, corner.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		Build.collision(body, shape)
