extends Node3D
## The road up the inside of the volcano, and the rock around it.
##
## `road` has a point [x, y, z] for the middle of the road about every metre, from the
## tee up. The outside curls up like a bowl, and the inside has a low wall with `gaps`
## in it: [first, last] points. Where the road passes over itself, the rock leans in
## from the edge of the lower lap to the edge of the upper one, and above the last lap
## it goes up to `rim`.

const FLOOR := Color("a59bb0")
const ROCK := Color("74506a")
const INSIDE := -6.0
const THICK := 0.9
const LIP := 1.0
## Where the floor starts to curl up, how tightly, and how far round.
const CURL_FROM := 2.5
const CURL := 7.0
const CURL_TO := 75.0
const STEPS := 7
## How many metres of road go in one mesh.
const CHUNK := 6

var _road: Array[Vector3] = []
var _out: Array[Vector3] = []
var _gaps: Array = []
var _rim := 62.0
## The wall that closes the crater behind the tee, under the upper road, from there round
## to the start of the first lap: each has its points from the lava up.
var _behind: Array[PackedVector3Array] = []


func setup(piece: Piece) -> void:
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	_gaps = piece.data.get("gaps", [])
	_rim = piece.number("rim", 62.0)
	for each: Array in piece.data.get("road", []):
		_road.append(Vector3(each[0], each[1], each[2]))
	for i in _road.size():
		var way := _road[mini(i + 1, _road.size() - 1)] - _road[maxi(i - 1, 0)]
		_out.append(Vector3(way.z, 0, -way.x).normalized())
	var body := StaticBody3D.new()
	add_child(body)
	for from in range(0, _road.size() - 1, CHUNK):
		var to := mini(from + CHUNK, _road.size() - 1)
		_strip(bones, body, _rows(from, to, _deck), FLOOR, "stone")
		_strip(bones, body, _rows(from, to, _above), ROCK if from / CHUNK % 3 else ROCK.darkened(0.12), "rock")
		_strip(bones, body, _rows(from, to, _under), ROCK, "stone")
	_close(bones, body)
	_fill(body)
	_lips(bones, body)


## A point `across` metres out from the middle, and `up` metres above the road there.
func _at(i: int, across: float, up: float) -> Vector3:
	return _road[i] + _out[i] * across + Vector3.UP * up


func _curl(i: int, step: int) -> Vector3:
	var angle := deg_to_rad(CURL_TO * step / STEPS)
	return _at(i, CURL_FROM + CURL * sin(angle), CURL * (1.0 - cos(angle)))


func _rows(from: int, to: int, what: Callable) -> Array:
	var rows := []
	for i in range(from, to + 1):
		rows.append(what.call(i))
	return rows


func _deck(i: int) -> PackedVector3Array:
	var row := PackedVector3Array([_at(i, INSIDE - THICK, 0.0), _at(i, INSIDE, 0.0)])
	for step in STEPS + 1:
		row.append(_curl(i, step))
	return row


## The point of the next lap that is over this one, or -1.
func _over(i: int) -> int:
	var turned := 0.0
	for j in range(i + 1, _road.size()):
		turned += absf(Vector2(_road[j - 1].x, _road[j - 1].z).angle_to(Vector2(_road[j].x, _road[j].z)))
		if turned >= TAU:
			return j
	return -1


func _above(i: int) -> PackedVector3Array:
	var from := _curl(i, STEPS)
	var j := _over(i)
	var to := _at(j, CURL_FROM + CURL, 0.0) if j >= 0 else Vector3(from.x * 0.45, _rim, from.z * 0.45)
	var row := PackedVector3Array()
	var angle := atan2(from.z, from.x)
	for step in 7:
		var part := step / 6.0
		var bulge := (1.4 + sin(angle * 9.0 + step * 1.7) + 0.6 * sin(angle * 23.0 - step * 2.3)) * sin(part * PI)
		row.append(from.lerp(to, part) + _out[i] * bulge)
	return row


## Before the road comes round above its own start there is no lap under it to lean on, so
## here the wall comes up out of the lava, and stands well back to leave room for the camera.
func _close(bones: RefCounted, body: StaticBody3D) -> void:
	var last := _over(0)
	if last < 0:
		return
	var from := last
	while from > 0 and _road[from].y - _road[0].y > 15.5:
		from -= 1
	var start := _curl(0, STEPS)
	for j in range(from, last + 1):
		var part := float(j - from) / (last - from)
		var top := _at(j, CURL_FROM + CURL, 0.0)
		var out := Vector3(top.x, 0, top.z)
		var far := lerpf(out.length() + 0.5, Vector2(start.x, start.z).length(), smoothstep(0.0, 0.5, part))
		out = out.normalized()
		var bend := out * far + Vector3.UP * start.y
		var row := PackedVector3Array([out * far])
		for step in 7:
			var up := step / 6.0
			row.append(bend.lerp(top, up) + out * (3.0 * smoothstep(0.0, 0.4, part) * (1.0 - part) + 1.4) * sin(up * PI))
		_behind.append(row)
	for k in range(0, _behind.size() - 1, CHUNK):
		_strip(bones, body, _behind.slice(k, k + CHUNK + 1), ROCK, "rock")


func _under(i: int) -> PackedVector3Array:
	# The first lap goes straight down into the lava, and the rock runs out just before
	# the road comes round above its own start.
	var deep := lerpf(_road[i].y + 3.0, 3.5, smoothstep(16.0, 21.5, _road[i].y - _road[0].y))
	return PackedVector3Array([_at(i, INSIDE - THICK, 0.0), _at(i, INSIDE - THICK, -deep), _at(i, CURL_FROM + CURL, -deep - 3.0)])


func _strip(bones: RefCounted, body: StaticBody3D, rows: Array, color: Color, kind: String) -> void:
	var faces := PackedVector3Array()
	for i in rows.size() - 1:
		var near: PackedVector3Array = rows[i]
		var far: PackedVector3Array = rows[i + 1]
		for k in near.size() - 1:
			faces.append_array([near[k], near[k + 1], far[k], far[k], near[k + 1], far[k + 1]])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	bones.mesh(self, tool.commit(), Transform3D(), color, kind)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(body, shape)


func _block(body: StaticBody3D, points: PackedVector3Array) -> void:
	var block := ConvexPolygonShape3D.new()
	block.points = points
	Build.collision(body, block)


## Solid rock behind the floor and the curl, so that nothing is hit right through them.
func _fill(body: StaticBody3D) -> void:
	for i in range(0, _road.size() - 1, 2):
		var ends: Array[int] = [i, mini(i + 2, _road.size() - 1)]
		var floor_ := PackedVector3Array()
		for k in ends:
			for up: float in [-0.04, -1.2]:
				floor_.append(_at(k, INSIDE - THICK, up))
				floor_.append(_at(k, CURL_FROM, up))
		_block(body, floor_)
		for step in STEPS:
			var points := PackedVector3Array()
			for k in ends:
				var a := _curl(k, step)
				var b := _curl(k, step + 1)
				var side := (b - a).cross(_road[ends[1]] - _road[ends[0]]).normalized()
				if side.y > 0.0 or side.dot(_out[k]) < 0.0:
					side = -side if side.dot(_out[k]) - side.y < 0.0 else side
				for point in [a, b]:
					points.append(point + side * 0.04)
					points.append(point + side * 1.2)
			_block(body, points)


func _open(i: int) -> bool:
	for gap: Array in _gaps:
		if i >= int(gap[0]) and i < int(gap[1]):
			return true
	return false


func _lips(bones: RefCounted, body: StaticBody3D) -> void:
	var from := -1
	for i in _road.size():
		var solid := i < _road.size() - 1 and not _open(i)
		if solid and from < 0:
			from = i
		if from >= 0 and (not solid or i - from >= CHUNK):
			var faces := []
			for k in range(from, i + 1):
				faces.append(PackedVector3Array([_at(k, INSIDE, 0), _at(k, INSIDE, LIP), _at(k, INSIDE - THICK, LIP), _at(k, INSIDE - THICK, 0)]))
			_strip(bones, body, faces, FLOOR.darkened(0.15), "stone")
			for k: int in [from, i]:
				_cap(bones, k)
			from = i if solid else -1
	for i in _road.size() - 1:
		if _open(i):
			continue
		var points := PackedVector3Array()
		for k: int in [i, i + 1]:
			for up: float in [-0.1, LIP]:
				points.append(_at(k, INSIDE, up))
				points.append(_at(k, INSIDE - THICK, up))
		_block(body, points)


## The end of a bit of wall.
func _cap(bones: RefCounted, k: int) -> void:
	var middle := _at(k, INSIDE - THICK / 2.0, LIP / 2.0)
	var way := _out[k].cross(Vector3.UP)
	bones.mesh(self, Build.box_mesh(Vector3(THICK, LIP, 0.06)), Transform3D(Basis(_out[k], Vector3.UP, way), middle), FLOOR.darkened(0.15), "stone")
