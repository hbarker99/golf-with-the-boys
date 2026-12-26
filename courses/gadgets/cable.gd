extends StaticBody3D
## A fat bundle of cables lying on the floor, which works as a bank. `path` is [x, z] points
## in the course that it runs through, smoothly, `radius` how fat it is and `color` the
## biggest cable. The sides that a ball hits are upright, so nothing hops over at speed.
##
## With `out`, 1 for the right of the path as it runs or -1 for the left, a ball that comes
## down on that side is lost, and `why` is what the player is told.

const FINE := 6

var _course: Course
var _line: Array[Vector3] = []
var _radius := 0.6
var _out := 0.0
var _why := "Out of bounds. One stroke penalty."

func setup(piece: Piece) -> void:
	_course = piece.course
	_out = piece.number("out", 0.0)
	_why = str(piece.data.get("why", _why))
	set_physics_process(_out != 0.0)
	_radius = piece.number("radius", _radius)
	var radius := _radius
	var line := smooth(piece.data.get("path", []))
	var back := piece.transform.affine_inverse()
	for i in line.size():
		line[i] = back * line[i]
		line[i].y = 0.0
	_line = line
	for i in line.size() - 1:
		var way := line[i + 1] - line[i]
		var part := Build.collision(self, Build.box_shape(Vector3(radius * 2.0, radius * 2.6, way.length())), (line[i] + line[i + 1]) / 2.0 + Vector3.UP * radius)
		part.rotation.y = atan2(-way.x, -way.z)
		var joint := CylinderShape3D.new()
		joint.radius = radius
		joint.height = radius * 2.6
		Build.collision(self, joint, line[i] + Vector3.UP * radius)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var sides := 10
	for i in line.size() - 1:
		for k in sides:
			var a := _ring(line, i, k, sides, radius)
			var b := _ring(line, i, k + 1, sides, radius)
			var c := _ring(line, i + 1, k, sides, radius)
			var d := _ring(line, i + 1, k + 1, sides, radius)
			for corner: Vector3 in [a, c, d, a, d, b]:
				tool.add_vertex(corner)
	tool.generate_normals()
	Build.mesh(self, tool.commit(), Vector3.ZERO, Build.material(piece.color("24384f")))


func _physics_process(_delta: float) -> void:
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held or not ball.grounded:
			continue
		var at := to_local(ball.global_position)
		if at.y > _radius:
			continue
		at.y = 0.0
		var near := INF
		var side := 0.0
		for i in _line.size() - 1:
			var close := Geometry3D.get_closest_point_to_segment(at, _line[i], _line[i + 1])
			var far := at.distance_to(close)
			if far < near:
				near = far
				side = (_line[i + 1] - _line[i]).cross(Vector3.UP).dot(at - close) * _out
		if side > 0.0 and near > _radius + Ball.RADIUS * 1.5:
			_course.lost.emit(ball, _why)


func _ring(line: Array[Vector3], i: int, k: int, sides: int, radius: float) -> Vector3:
	var way := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
	var across := way.cross(Vector3.UP)
	var turn := TAU * k / sides
	return line[i] + Vector3.UP * radius + (across * cos(turn) + Vector3.UP * sin(turn)) * radius


## A curve through all the points.
static func smooth(path: Array) -> Array[Vector3]:
	var points: Array[Vector3] = []
	for each: Array in path:
		points.append(Vector3(each[0], 0, each[1]))
	var made: Array[Vector3] = []
	for i in points.size() - 1:
		for k in FINE:
			made.append(points[i].cubic_interpolate(points[i + 1], points[maxi(i - 1, 0)], points[mini(i + 2, points.size() - 1)], float(k) / FINE))
	made.append(points[-1])
	return made
