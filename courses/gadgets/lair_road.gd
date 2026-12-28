extends Node3D
## The road up through the dragon's lair, and the lava round it.
##
## `road` has a point [x, y, z] for the middle of the road about every metre. It is
## `half` metres wide to either side, with a low kerb that is missing in `left` and
## `right`: [first, last] points. `lava` is how high the lava is and `radius` how far
## it goes. `hall` is how far away the walls are, east and south. Where the dragon called `dragon` can breathe on the road it is scorched, so
## clean stone is a safe place to stop.

const FLOOR := Color("b3a3ad")
const BURNT := Color("5a4650")
const ROCK := Color("6a4a5c")
const KERB := 0.8
const THICK := 0.9
## How many metres of road go in one mesh.
const CHUNK := 6

var _course: Course
var _bones: RefCounted
var _road: Array[Vector3] = []
var _out: Array[Vector3] = []
var _half := 5.0
var _deep := -2.0
var _gaps := {-1: [], 1: []}
var _dragon := ""
var _body: StaticBody3D
var _floor: Node3D
var _wait := 4


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	_half = piece.number("half", 5.0)
	_dragon = str(piece.data.get("dragon", ""))
	_gaps[-1] = piece.data.get("left", [])
	_gaps[1] = piece.data.get("right", [])
	for each: Array in piece.data.get("road", []):
		_road.append(Vector3(each[0], each[1], each[2]))
	for i in _road.size():
		var way := _road[mini(i + 1, _road.size() - 1)] - _road[maxi(i - 1, 0)]
		_out.append(Vector3(-way.z, 0, way.x).normalized())
	_deep = piece.number("lava", -0.6) - 1.0
	_body = StaticBody3D.new()
	add_child(_body)
	var top := PackedVector3Array()
	for i in _road.size() - 1:
		_quad(top, _at(i, -_half - THICK, 0), _at(i, _half + THICK, 0), _at(i + 1, -_half - THICK, 0), _at(i + 1, _half + THICK, 0))
		# Solid underneath, so that nothing is hit right through it.
		var block := PackedVector3Array()
		for k: int in [i, i + 1]:
			for side: float in [-1.0, 1.0]:
				block.append(_at(k, side * (_half + THICK), -0.04))
				block.append(_at(k, side * (_half + THICK), -1.2))
		_solid(block)
	# The green isn't quite square to the road, so the floor goes on a little way under it.
	var last := _road.size() - 1
	_quad(top, _at(last, -_half - THICK, 0), _at(last, _half + THICK, 0), _past(-_half - THICK), _past(_half + THICK))
	var ledge := PackedVector3Array()
	for across: float in [-_half - THICK, _half + THICK]:
		for at: Vector3 in [_at(last, across, 0), _past(across)]:
			ledge.append(at + Vector3.DOWN * 0.04)
			ledge.append(at + Vector3.DOWN * 1.2)
	_solid(ledge)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(top)
	Build.collision(_body, shape)
	for side: int in [-1, 1]:
		_kerbs(side)
		for from in range(0, _road.size() - 1, CHUNK):
			var faces := PackedVector3Array()
			for i in range(from, mini(from + CHUNK, _road.size() - 1)):
				var edge := side * (_half + THICK)
				_quad(faces, _at(i, edge, 0), _low(i, edge), _at(i + 1, edge, 0), _low(i + 1, edge))
			_show(self, faces, ROCK, "stone")
	_floor = Node3D.new()
	add_child(_floor)
	_lay()
	_wall(piece.data.get("hall", []))
	_pour(piece.number("radius", 46.0), piece.number("lava", -0.6))


## The walls of the hall, which lair_dress.gd draws. They send a ball that has flown off
## back down into the lava, and stop the camera from going through.
func _wall(hall: Array) -> void:
	if hall.size() < 2:
		return
	const PANELS := 32
	var corner := func(i: int, up: float) -> Vector3:
		var close := 1.0 if up < 20.0 else 0.6
		return Vector3(cos(i * TAU / PANELS) * hall[0] * close, up, sin(i * TAU / PANELS) * hall[1] * close)
	for i in PANELS:
		for up: Array in [[-6.0, 16.0], [16.0, 40.0]]:
			var points := PackedVector3Array()
			for k: int in [i, i + 1]:
				for high: float in up:
					var at: Vector3 = corner.call(k, high)
					points.append(at)
					points.append(at + Vector3(at.x, 0, at.z).normalized() * 2.0)
			_solid(points)


## `across` is metres to the right of the middle.
func _at(i: int, across: float, up: float) -> Vector3:
	return _road[i] + _out[i] * across + Vector3.UP * up


## A place just past the end of the road.
func _past(across: float) -> Vector3:
	var last := _road.size() - 1
	return _at(last, across, 0.0) + (_road[last] - _road[last - 1]).normalized() * 1.1


func _low(i: int, across: float) -> Vector3:
	var at := _at(i, across, 0.0)
	return Vector3(at.x, _deep, at.z)


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])


func _solid(points: PackedVector3Array) -> void:
	var block := ConvexPolygonShape3D.new()
	block.points = points
	Build.collision(_body, block)


func _show(parent: Node, faces: PackedVector3Array, color: Color, kind: String) -> void:
	if faces.is_empty():
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	_bones.mesh(parent, tool.commit(), Transform3D(), color, kind)


func _open(side: int, i: int) -> bool:
	return _gaps[side].any(func(gap: Array) -> bool: return i >= int(gap[0]) and i < int(gap[1]))


func _kerbs(side: int) -> void:
	var faces := PackedVector3Array()
	for i in _road.size() - 1:
		if not _open(side, i):
			var points := PackedVector3Array()
			for k: int in [i, i + 1]:
				for up: float in [-0.1, KERB]:
					points.append(_at(k, side * _half, up))
					points.append(_at(k, side * (_half + THICK), up))
			_solid(points)
			_quad(faces, _at(i, side * _half, 0), _at(i, side * _half, KERB), _at(i + 1, side * _half, 0), _at(i + 1, side * _half, KERB))
			_quad(faces, _at(i, side * _half, KERB), _at(i, side * (_half + THICK), KERB), _at(i + 1, side * _half, KERB), _at(i + 1, side * (_half + THICK), KERB))
			_quad(faces, _at(i, side * (_half + THICK), KERB), _at(i, side * (_half + THICK), 0), _at(i + 1, side * (_half + THICK), KERB), _at(i + 1, side * (_half + THICK), 0))
			for end: int in [i, i + 1]:
				if end == 0 or end == _road.size() - 1 or _open(side, i - 1 if end == i else i + 1):
					_quad(faces, _at(end, side * _half, 0), _at(end, side * _half, KERB), _at(end, side * (_half + THICK), 0), _at(end, side * (_half + THICK), KERB))
		if i % CHUNK == CHUNK - 1 or i == _road.size() - 2:
			_show(self, faces, FLOOR.darkened(0.18), "stone")
			faces = PackedVector3Array()


## The floor, in squares of about a metre: clean, or scorched where he can see it.
func _lay() -> void:
	for old in _floor.get_children():
		old.queue_free()
	var him: Node = _course.pieces[_dragon].get_child(0) if _course.pieces.has(_dragon) and _wait <= 0 else null
	var cells := int(_half * 2.0)
	var green: Piece = _course.pieces.get("green")
	for from in range(0, _road.size() - 1, CHUNK):
		var clean := PackedVector3Array()
		var burnt := PackedVector3Array()
		for i in range(from, mini(from + CHUNK, _road.size() - 1)):
			for k in cells:
				var left := -_half + k
				var middle := _at(i, left + 0.5, 0.35).lerp(_at(i + 1, left + 0.5, 0.35), 0.5)
				var seen: bool = him != null and him.call("reaches", i) and him.call("sees", middle)
				_quad(burnt if seen else clean, _sunk(green, _at(i, left, 0)), _sunk(green, _at(i, left + 1, 0)), _sunk(green, _at(i + 1, left, 0)), _sunk(green, _at(i + 1, left + 1, 0)))
			for side: int in [-1, 1]:
				_quad(clean, _at(i, side * _half, 0), _at(i, side * (_half + THICK), 0), _at(i + 1, side * _half, 0), _at(i + 1, side * (_half + THICK), 0))
		_show(_floor, clean, FLOOR, "stone")
		_show(_floor, burnt, BURNT, "stone")
	var end := PackedVector3Array()
	var last := _road.size() - 1
	for k in cells + 2:
		var from := clampf(-_half - 1.0 + k, -_half - THICK, _half)
		var to := clampf(-_half + k, -_half, _half + THICK)
		_quad(end, _sunk(green, _at(last, from, 0)), _sunk(green, _at(last, to, 0)), _sunk(green, _past(from)), _sunk(green, _past(to)))
	_show(_floor, end, FLOOR, "stone")


## The floor there, but just out of sight where the green lies over the end of the road.
func _sunk(green: Piece, at: Vector3) -> Vector3:
	if green:
		var on := green.global_transform.affine_inverse() * at
		var size := green.size(Vector3.ONE)
		if absf(on.x) < size.x / 2.0 and absf(on.z) < size.z / 2.0:
			at.y -= 0.08
	return at


## Things have moved, so see again what is safe. It waits a moment for them to be there.
func look_again() -> void:
	_wait = 4


func _physics_process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			_lay()


func _pour(radius: float, high: float) -> void:
	var lava := Hazards.Lava.new()
	lava.course = _course
	lava.deep = 8.0
	lava.radius = radius
	lava.position.y = high
	add_child(lava)
	var round_ := CylinderShape3D.new()
	round_.radius = radius
	round_.height = lava.deep
	Build.collision(lava, round_, Vector3.DOWN * lava.deep / 2.0)
	Build.mesh(lava, Build.cylinder_mesh(radius, 0.02), Vector3.ZERO, Hazards.Lava.look())
