extends Node3D
## A wooden road through a ship, along a line of points, with the hull curling up on
## both sides of it. What you see is what the ball rolls on, all in one piece.
##
## `road` has a line for every point, about a metre apart: [x, y, z, left, right, left
## wall, right wall]. `left` and `right` are how far the flat floor goes to each side.
## A wall is how high the hull stands there: 0 is an open edge, a low one is a plain
## rail, and from about a metre the floor curls up into it first. A wall below 0 rounds
## the edge off instead, as on a mast lying on its side, and -1 is as round as it gets.
## `holes` leaves out some floor: [first, last, from, to], the last two in metres to the
## right of the line. `sections` paints it: [first, last, floor color, hull color].

const FACETS := 8
const CURL := 1.8
const THICK := 0.35
## The solid blocks sit this far behind the surface, so a ball never feels their edges.
const SUNK := 0.03
## How far round the edge of a mast goes before it is left to the air, in degrees.
const SHOULDER := 75.0

var _road: Array = []
var _holes: Array = []
## Every deck made so far, by its settings: its shapes, and its meshes with their colors.
## It takes a while to work out, so coming back to a hole uses the same ones again.
static var _made := {}
static var _lock := Mutex.new()


func setup(piece: Piece) -> void:
	var made := work_out(piece.data)
	var body := StaticBody3D.new()
	add_child(body)
	for shape: Shape3D in made.shapes:
		Build.collision(body, shape)
	for shown: Array in made.meshes:
		Build.mesh(self, shown[0], Vector3.ZERO, Build.grid_material(shown[1]))


## Everything about the deck in these settings. A ride does this in the background for the
## hole it goes to.
func work_out(data: Dictionary) -> Dictionary:
	_road = data.get("road", [])
	_holes = data.get("holes", [])
	var key := hash([_road, _holes, data.get("sections", [])])
	_lock.lock()
	var made: Dictionary = _made.get(key, {})
	_lock.unlock()
	if made.is_empty():
		made = _work_out(data.get("sections", []))
		_lock.lock()
		_made[key] = made
		_lock.unlock()
	return made


func _work_out(sections: Array) -> Dictionary:
	var shapes: Array[Shape3D] = []
	var meshes := []
	var solid := PackedVector3Array()
	for section: Array in sections:
		var deck := PackedVector3Array()
		var hull := PackedVector3Array()
		for i in range(int(section[0]), int(section[1])):
			for strip: Array in _strips(i):
				var near := _across(i, strip[0], strip[1])
				var far := _across(i + 1, strip[0], strip[1])
				_plank(shapes, deck, hull, [near[0], near[1], far[0], far[1]], [Vector3.UP, Vector3.UP])
			for side: int in [-1, 1]:
				var here := _side(i, side)
				var next := _side(i + 1, side)
				if here.is_empty() or next.is_empty():
					continue
				for k in here.size() - 1:
					var into: PackedVector3Array = deck if k < FACETS else hull
					_plank(shapes, into, hull, [here[k][0], here[k + 1][0], next[k][0], next[k + 1][0]],
						[here[k][1], here[k + 1][1]])
		solid.append_array(deck)
		solid.append_array(hull)
		_show(meshes, deck, Color(section[2]))
		_show(meshes, hull, Color(section[3]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	shapes.append(shape)
	return {"shapes": shapes, "meshes": meshes}


## A bit of road between two points: what you roll on, its back, and something solid between.
func _plank(shapes: Array[Shape3D], top: PackedVector3Array, back: PackedVector3Array, corners: Array, ups: Array) -> void:
	var under := []
	var sunk := []
	for k in 4:
		var up: Vector3 = ups[k % 2]
		under.append(corners[k] - up * THICK)
		sunk.append(corners[k] - up * SUNK)
	_quad(top, corners[0], corners[1], corners[2], corners[3])
	_quad(back, under[0], under[1], under[2], under[3])
	# The edges, so that you never see into it.
	_quad(back, corners[0], under[0], corners[2], under[2])
	_quad(back, corners[1], under[1], corners[3], under[3])
	_quad(back, corners[0], corners[1], under[0], under[1])
	_quad(back, corners[2], corners[3], under[2], under[3])
	var block := ConvexPolygonShape3D.new()
	block.points = PackedVector3Array(sunk + under)
	shapes.append(block)


## The bits of floor at a point, as parts of the way across, from 0 to 1 or in metres.
func _strips(i: int) -> Array:
	for hole: Array in _holes:
		if i >= int(hole[0]) and i < int(hole[1]):
			return [[null, float(hole[2])], [float(hole[3]), null]]
	return [[null, null]]


func _across(i: int, from: Variant, to: Variant) -> Array:
	return [_place(i, -float(_road[i][3]) if from == null else from, 0.0),
		_place(i, float(_road[i][4]) if to == null else to, 0.0)]


func _place(i: int, across: float, up: float) -> Vector3:
	return Vector3(_road[i][0], _road[i][1], _road[i][2]) + _right(i) * across + Vector3.UP * up


func _right(i: int) -> Vector3:
	var before: Array = _road[maxi(0, i - 1)]
	var after: Array = _road[mini(_road.size() - 1, i + 1)]
	return Vector3(before[2] - after[2], 0, after[0] - before[0]).normalized()


## From the edge of the floor outwards: places, and which way is off the wood there.
func _side(i: int, side: int) -> Array:
	var high := float(_road[i][5 if side < 0 else 6])
	if absf(high) < 0.01:
		return []
	var edge := float(_road[i][3 if side < 0 else 4])
	var out := _right(i) * side
	var found := []
	if high < 0.0:
		var round := deg_to_rad(SHOULDER) * minf(1.0, -high)
		for k in FACETS + 1:
			var turn := round * k / FACETS
			found.append([_place(i, side * (edge + sin(turn) * CURL * 0.5), (cos(turn) - 1.0) * CURL * 0.5),
				out * sin(turn) + Vector3.UP * cos(turn)])
		return found
	var bend := deg_to_rad(84.0) * clampf((high - 0.5) / 1.2, 0.0, 1.0)
	# A tall hull leans in over the deck, like the sides of an old ship.
	bend += deg_to_rad(24.0) * clampf((high - 3.0) / 2.0, 0.0, 1.0)
	for k in FACETS + 1:
		var turn := bend * k / FACETS
		found.append([_place(i, side * (edge + sin(turn) * CURL), (1.0 - cos(turn)) * CURL), Vector3.UP * cos(turn) - out * sin(turn)])
	# Straight on from there, or straight up from a floor with no curl.
	var foot: Vector3 = found[-1][0]
	var off: Vector3 = found[-1][1]
	var way := out * cos(bend) + Vector3.UP * sin(bend)
	if bend < deg_to_rad(80.0):
		off = -out
		way = Vector3.UP
	found.append([foot, off])
	found.append([foot + way * maxf(0.1, high - (1.0 - cos(bend)) * CURL), off])
	return found


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])


func _show(meshes: Array, faces: PackedVector3Array, color: Color) -> void:
	for flip: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for i in range(0, faces.size(), 3):
			for k: int in ([0, 2, 1] if flip else [0, 1, 2]):
				tool.add_vertex(faces[i + k])
		tool.generate_normals()
		meshes.append([tool.commit(), color])
