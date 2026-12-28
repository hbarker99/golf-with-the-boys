extends Node3D
## A walled road along a line of points, about a metre apart.
##
## `road` has a line for every point: [x, y, z, half width, wall height], from the
## tee to the flag. `sections` paints it: [first, last, floor color, wall color].
## `gaps` leaves out a bit of wall: [first, last, side]. `nets` puts netting on top:
## [first, last, side, height]. Side 1 is right of the way you travel, -1 is left.

const WALL := 0.9
## Walls higher than this are netting from here up, so that you can see out.
const SOLID_UP_TO := 1.5

var _road: Array = []


func setup(piece: Piece) -> void:
	_road = piece.data.get("road", [])
	var faces := PackedVector3Array()
	for section: Array in piece.data.get("sections", []):
		_paint(faces, int(section[0]), int(section[1]), Color(section[2]), Color(section[3]), piece.data.get("gaps", []))
	for net: Array in piece.data.get("nets", []):
		_net(faces, int(net[0]), int(net[1]), float(net[2]), float(net[3]))
	var body := StaticBody3D.new()
	add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(body, shape)
	_fill(body, piece.data.get("gaps", []))


## Solid cardboard under the floor and inside the walls. A thin floor lets the hardest
## hits through, and the ball takes a hollow wall for a step and clings to it.
func _fill(body: StaticBody3D, gaps: Array) -> void:
	for i in range(0, _road.size() - 1, 2):
		var points := PackedVector3Array()
		for k: int in [i, mini(i + 2, _road.size() - 1)]:
			for up: float in [-0.03, -WALL]:
				points.append(_at(k, -float(_road[k][3]) - WALL, up))
				points.append(_at(k, float(_road[k][3]) + WALL, up))
		var block := ConvexPolygonShape3D.new()
		block.points = points
		Build.collision(body, block)
	for i in _road.size() - 1:
		for side: float in [-1.0, 1.0]:
			var high := minf(SOLID_UP_TO, float(_road[i][4]))
			var next_high := minf(SOLID_UP_TO, float(_road[i + 1][4]))
			if _in_gap(gaps, i, side) or minf(high, next_high) < 0.1:
				continue
			var points := PackedVector3Array()
			for end: Array in [[i, high], [i + 1, next_high]]:
				var wide := float(_road[end[0]][3])
				for up: float in [-0.1, float(end[1])]:
					points.append(_at(end[0], side * wide, up))
					points.append(_at(end[0], side * (wide + WALL), up))
			var block := ConvexPolygonShape3D.new()
			block.points = points
			Build.collision(body, block)


## A point `across` metres to the right of the middle and `up` metres above the floor.
func _at(i: int, across: float, up: float) -> Vector3:
	var before: Array = _road[maxi(0, i - 1)]
	var after: Array = _road[mini(_road.size() - 1, i + 1)]
	var right := Vector3(before[2] - after[2], 0, after[0] - before[0]).normalized()
	return Vector3(_road[i][0], _road[i][1], _road[i][2]) + right * across + Vector3.UP * up


func _paint(faces: PackedVector3Array, first: int, last: int, floor_color: Color, wall_color: Color, gaps: Array) -> void:
	var deck := PackedVector3Array()
	var walls := PackedVector3Array()
	for i in range(first, last):
		var wide := float(_road[i][3])
		var next_wide := float(_road[i + 1][3])
		_quad(deck, _at(i, -wide, 0), _at(i, wide, 0), _at(i + 1, -next_wide, 0), _at(i + 1, next_wide, 0))
		_quad(walls, _at(i, -wide - WALL, -WALL), _at(i, wide + WALL, -WALL),
			_at(i + 1, -next_wide - WALL, -WALL), _at(i + 1, next_wide + WALL, -WALL))
		for side: float in [-1.0, 1.0]:
			var high := minf(SOLID_UP_TO, float(_road[i][4]))
			var next_high := minf(SOLID_UP_TO, float(_road[i + 1][4]))
			if _in_gap(gaps, i, side):
				high = 0.0
				next_high = 0.0
			var near := [_at(i, side * wide, 0), _at(i, side * wide, high),
				_at(i, side * (wide + WALL), high), _at(i, side * (wide + WALL), -WALL)]
			var far := [_at(i + 1, side * next_wide, 0), _at(i + 1, side * next_wide, next_high),
				_at(i + 1, side * (next_wide + WALL), next_high), _at(i + 1, side * (next_wide + WALL), -WALL)]
			for k in 3:
				_quad(walls, near[k], near[k + 1], far[k], far[k + 1])
	_show(deck, Build.grid_material(floor_color))
	_show(walls, Build.grid_material(wall_color))
	faces.append_array(deck)
	faces.append_array(walls)


func _in_gap(gaps: Array, i: int, side: float) -> bool:
	for gap: Array in gaps:
		if i >= int(gap[0]) and i < int(gap[1]) and side == float(gap[2]):
			return true
	return false


func _net(faces: PackedVector3Array, first: int, last: int, side: float, height: float) -> void:
	var sheet := PackedVector3Array()
	var solid := PackedVector3Array()
	for i in range(first, last):
		var out := side * float(_road[i][3])
		var next_out := side * float(_road[i + 1][3])
		_quad(solid, _at(i, out, 0), _at(i, out, height), _at(i + 1, next_out, 0), _at(i + 1, next_out, height))
		_quad(sheet, _at(i, out, SOLID_UP_TO), _at(i, out, height), _at(i + 1, next_out, SOLID_UP_TO), _at(i + 1, next_out, height))
	_show(sheet, Build.material(Color(0.25, 0.6, 0.38, 0.35)))
	faces.append_array(solid)
	for i in range(first, last + 1, 5):
		var out := side * (float(_road[i][3]) + 0.4)
		Build.mesh(self, Build.box_mesh(Vector3(0.2, height, 0.2)), _at(i, out, height / 2.0), Build.material(Color("cfc8ba")))


func _show(faces: PackedVector3Array, look: Material) -> void:
	if faces.is_empty():
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	var made := Build.mesh(self, tool.commit(), Vector3.ZERO, look)
	# The other side too, without having to keep track of which way round each face is.
	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	back.set_smooth_group(-1)
	for i in range(0, faces.size(), 3):
		for k: int in [0, 2, 1]:
			back.add_vertex(faces[i + k])
	back.generate_normals()
	Build.mesh(made, back.commit(), Vector3.ZERO, look)


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])
