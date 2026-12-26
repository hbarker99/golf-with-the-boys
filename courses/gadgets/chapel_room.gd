extends Node3D
## The prison chapel in Lincoln Castle: five curved rows of single stalls stepping down to
## the railed floor in front of the pulpit. The middle of the curves is the piece's own
## place, the rows are on its +z side, and the pulpit is behind it. The floors of the rows
## lean forward and their fronts are open under the rail, so a ball always tumbles on down.
##
## Everything here is fixed, and the numbers are the game's metres, about 3.2 times life
## size. chapel_people.gd asks it for heights and stalls.

const ROWS := 5
const FIRST := 16.0
const DEEP := 5.0
const RISE := 3.0
const LOW := 2.0
const LEAN := 0.24
const RIM := FIRST + ROWS * DEEP
const WALL := RIM + 6.5
const END := deg_to_rad(64.0)
## Half of the steps down the middle.
const STEPS := deg_to_rad(5.0)
const STALL := 3.1
const PEW := 2.5
const BACK := -6.0
const HIGH := 30.0
const PALE := Color("a5805f")
const WOOD := Color("7d4c2d")
const DARK := Color("55331f")
const PLASTER := Color("9fa3a6")

var _floor := PackedVector3Array()
var _body: StaticBody3D
var _tools := {}
var _hole := Rect2()


static func top() -> float:
	return LOW + (ROWS - 1) * RISE + DEEP * LEAN + RISE - 0.8


## The height of the floor `out` from the middle, at an angle from straight back.
static func height(out: float, angle: float) -> float:
	if out >= RIM:
		return top()
	if out < FIRST or absf(angle) > END:
		return 0.055 * maxf(0.0, out - 9.0)
	var row := int((out - FIRST) / DEEP)
	if absf(angle) < STEPS:
		var step := int((out - FIRST) / DEEP * 3.0)
		return LOW + step * RISE / 3.0 - RISE / 3.0 + (out - FIRST - step * DEEP / 3.0) * LEAN
	return LOW + row * RISE + (out - FIRST - row * DEEP) * LEAN


## The angles of the partitions of one row on one side, counted from the steps outwards.
static func partitions(row: int) -> Array[float]:
	var out := FIRST + row * DEEP
	var count := roundi((END - STEPS) * out / STALL)
	var found: Array[float] = []
	for i in count + 1:
		found.append(lerpf(STEPS, END, float(i) / count))
	return found


static func place(out: float, angle: float, up: float) -> Vector3:
	return Vector3(out * sin(angle), up, out * cos(angle))


func setup(piece: Piece) -> void:
	var hole: Array = piece.data.get("green", [0, 0, 0, 0])
	_hole = Rect2(hole[0], hole[1], hole[2], hole[3])
	_body = StaticBody3D.new()
	add_child(_body)
	# Old boards, with plenty of spring in them. Not the floor by the green.
	Surfaces.add_zone(piece.id, "rubber", piece.global_transform.translated_local(Vector3(0, 11, 22)), Vector3(100, 18, 60))
	_rows()
	_ground()
	_stalls()
	_walls()
	_pulpit()
	for tint: Color in _tools:
		_tools[tint].generate_normals()
		Build.mesh(self, _tools[tint].commit(), Vector3.ZERO, Build.material(tint))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_floor)
	Build.collision(_body, shape)


func _face(tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3, solid := false) -> void:
	if not _tools.has(tint):
		_tools[tint] = SurfaceTool.new()
		_tools[tint].begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[tint].set_smooth_group(-1)
	for corner: Vector3 in [a, b, c, a, c, d]:
		_tools[tint].add_vertex(corner)
		if solid:
			_floor.append(corner)


## The floor of every row and step, and the drop in front of it.
func _rows() -> void:
	var turns: Array[float] = []
	var count := 26
	for side: float in [-1.0, 1.0]:
		for i in count + 1:
			turns.append(side * lerpf(STEPS, END + 0.07, float(i) / count))
	for i in 5:
		turns.append(lerpf(-STEPS, STEPS, (i + 1) / 6.0))
	turns.sort()
	for i in turns.size() - 1:
		var a := turns[i]
		var b := turns[i + 1]
		var middle := clampf((a + b) / 2.0, -END, END)
		var cuts := ROWS * (3 if absf(middle) < STEPS else 1)
		for k in cuts:
			var near := FIRST + k * (RIM - FIRST) / cuts
			var far := FIRST + (k + 1) * (RIM - FIRST) / cuts
			var low := height(near + 0.001, middle)
			var high := height(far - 0.001, middle)
			var under := height(near - 0.001, middle) - 0.1
			_face(WOOD if k % 2 else WOOD.lightened(0.07), place(near, a, low), place(near, b, low), place(far, b, high), place(far, a, high))
			_face(DARK, place(near, a, under), place(near, b, under), place(near, b, low), place(near, a, low))
			# Solid right through, or a hard shot goes in under the rows.
			var lump := ConvexPolygonShape3D.new()
			lump.points = PackedVector3Array([place(near, a, low), place(near, b, low), place(far, b, high), place(far, a, high),
				place(near, a, -1.0), place(near, b, -1.0), place(far, b, -1.0), place(far, a, -1.0)])
			Build.collision(_body, lump)
		_face(DARK, place(RIM, a, height(RIM - 0.001, middle) - 0.1), place(RIM, b, height(RIM - 0.001, middle) - 0.1), place(RIM, b, top()), place(RIM, a, top()))
	# The walk along the back, a bit further than the rows on both sides.
	var wide := END + 0.2
	for i in 40:
		var a := lerpf(-wide, wide, i / 40.0)
		var b := lerpf(-wide, wide, (i + 1) / 40.0)
		_face(WOOD, place(RIM, a, top()), place(RIM, b, top()), place(WALL + 0.5, b, top()), place(WALL + 0.5, a, top()))
		var lump := ConvexPolygonShape3D.new()
		lump.points = PackedVector3Array([place(RIM, a, top()), place(RIM, b, top()), place(WALL + 2.0, b, top()), place(WALL + 2.0, a, top()),
			place(RIM, a, 0.0), place(RIM, b, 0.0), place(WALL + 2.0, b, 0.0), place(WALL + 2.0, a, 0.0)])
		Build.collision(_body, lump)


## The floor of the room, a shallow dish round the green, which has its own piece.
func _ground() -> void:
	var across: Array[float] = [_hole.position.x, _hole.end.x]
	var along: Array[float] = [_hole.position.y, _hole.end.y]
	for i in 20:
		across.append(-19.0 + 2.0 * i)
	for i in 14:
		along.append(BACK - 1.0 + 2.0 * i)
	across.sort()
	along.sort()
	var spot := func(x: float, z: float) -> Vector3: return Vector3(x, 0.055 * maxf(0.0, Vector2(x, z).length() - 9.0), z)
	for i in across.size() - 1:
		for j in along.size() - 1:
			var x0 := across[i]
			var x1 := across[i + 1]
			var z0 := along[j]
			var z1 := along[j + 1]
			if x1 - x0 < 0.001 or z1 - z0 < 0.001 or _hole.has_point(Vector2((x0 + x1) / 2.0, (z0 + z1) / 2.0)):
				continue
			_face(DARK.lightened(0.12), spot.call(x0, z0), spot.call(x1, z0), spot.call(x1, z1), spot.call(x0, z1), true)


func _block(at: Vector3, size: Vector3, turn: float, tint: Color, solid := true) -> void:
	var stand := Basis(Vector3.UP, turn)
	var p := func(x: float, y: float, z: float) -> Vector3: return at + stand * (Vector3(x, y, z) * size / 2.0)
	_face(tint, p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1))
	_face(tint, p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, -1, -1))
	_face(tint, p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), p.call(1, -1, -1))
	_face(tint, p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1))
	_face(tint, p.call(-1, 1, 1), p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1))
	if solid:
		Build.collision(_body, Build.box_shape(size), at).basis = stand


## Partitions between the seats, and the rail along the front, which a ball rolls under.
func _stalls() -> void:
	for row in ROWS:
		var out := FIRST + row * DEEP
		var low := LOW + row * RISE
		var lines := partitions(row)
		for side: float in [-1.0, 1.0]:
			for i in lines.size():
				var angle := lines[i] * side
				# The ones along the steps and at the ends go all the way back.
				var edge := i == 0 or i == lines.size() - 1
				var deep := DEEP if edge else PEW
				_block(place(out + deep / 2.0, angle, low + 1.1), Vector3(0.16, 2.8 if not edge else 3.4, deep), angle, PALE)
				if i:
					var before := lines[i - 1] * side
					var middle := (angle + before) / 2.0
					var long := 2.0 * (out + 0.1) * sin(absf(angle - before) / 2.0) + 0.1
					_block(place(out + 0.05, middle, low + 2.35), Vector3(long, 0.55, 0.3), middle, PALE)


## One wall all the way round, thick enough that nothing gets through it at full speed, with
## boards along the ends of the rows.
func _walls() -> void:
	# There's a ceiling too, only not one that gets in the way of the camera.
	Build.collision(_body, Build.box_shape(Vector3(130, 4, 90)), Vector3(0, HIGH, 22))
	var line: Array[Vector3] = []
	for degrees: float in [10.5, 31.5, 52.5]:
		line.append(place(WALL + 1.0, deg_to_rad(degrees), 0.0))
	line.append(place(WALL + 1.0, END + 0.13, 0.0))
	line.append(place(FIRST - 1.5, END + 0.10, 0.0))
	line.append(Vector3(15.8, 0, BACK - 3.2))
	for side: float in [-1.0, 1.0]:
		for i in line.size() - 1:
			var a := line[i] * Vector3(side, 1, 1)
			var b := line[i + 1] * Vector3(side, 1, 1)
			_wall(a if side > 0.0 else b, b if side > 0.0 else a, i < 3)
	_wall(line[0] * Vector3(-1, 1, 1), line[0], true)
	_wall(line[-1], line[-1] * Vector3(-1, 1, 1), false)
	for side: float in [-1.0, 1.0]:
		var angle := side * (END + 0.022)
		# As thick as the gap to the wall, or a hard shot goes through into it.
		var outwards := Vector3(cos(angle), 0, -sin(angle)) * side * 2.0
		_block(place((FIRST + RIM) / 2.0, angle, 6.5) + outwards, Vector3(4.4, 17.0, RIM - FIRST + 3.0), angle, WOOD)
		Build.collision(_body, Build.box_shape(Vector3(45, 4, 80)), Vector3(side * 41.0, -2, 20))


## From one corner to the next, with the room on the right hand side.
func _wall(a: Vector3, b: Vector3, window: bool) -> void:
	var along := (b - a).normalized()
	var out := along.cross(Vector3.UP)
	if out.dot((a + b) / 2.0 - Vector3(0, 0, 8)) < 0.0:
		out = -out
	var turn := atan2(out.x, out.z)
	var middle := (a + b) / 2.0
	_block(middle + out * 2.0 + Vector3.UP * (HIGH / 2.0 - 2.0), Vector3(a.distance_to(b) + 3.0, HIGH + 4.0, 4.0), turn, PLASTER)
	if window:
		_block(middle + Vector3.UP * 24.0, Vector3(4.6, 6.4, 0.2), turn, Color("dfeaf4"), false)


## The desk along the front wall with the pulpit sticking out of it, and the rail round the floor.
func _pulpit() -> void:
	_block(Vector3(0, 3.8, BACK - 1.6), Vector3(32, 7.8, 3.2), 0.0, PALE)
	_block(Vector3(0, 7.7, BACK - 1.6), Vector3(32.4, 0.4, 3.8), 0.0, WOOD)
	for part: Array in [[3.1, 13.0, 6.4, PALE], [3.6, 0.5, 13.0, WOOD]]:
		var drum := Build.cylinder_mesh(part[0], part[1])
		drum.radial_segments = 8
		Build.mesh(self, drum, Vector3(0, part[2], BACK - 1.0), Build.material(part[3])).rotation.y = PI / 8.0
		Build.collision(_body, Build.cone_shape(part[0], part[1], part[0]), Vector3(0, part[2], BACK - 1.0))
	# The rail round the floor stands on a kerb, with three ways in.
	for i in 28:
		var angle := deg_to_rad(-91.0 + 6.5 * (i + 0.5))
		if absf(angle) < 0.2 or absf(absf(angle) - 1.15) < 0.17:
			continue
		_block(place(8.6, angle, 0.15), Vector3(1.05, 0.9, 0.5), angle, PALE)
		_block(place(8.6, angle, 2.7), Vector3(1.05, 0.25, 0.4), angle, PALE)
		_block(place(8.6, angle, 1.6), Vector3(0.2, 2.0, 0.2), angle, PALE)
