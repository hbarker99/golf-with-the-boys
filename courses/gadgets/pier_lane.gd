extends Node3D
## A mini golf lane along a line of points, with a low rail down each side.
##
## `road` has a line for every point, about a metre apart: [x, y, z, half width, left
## bank, right bank]. A bank of 0 is just the rail. At 1 the floor curls up into it
## first, so a quick ball rides round the outside of a bend. In between it does
## both. `radius` is how wide the curl is, `sweep` how far round it goes in degrees
## (past 90 it leans in over the lane) and `rail` how high the rails are.
## `gaps` leaves out a bit of rail: [first, last, side]. Side 1 is right of the way you
## travel, -1 is left. `sections` paints it: [first, last, floor color, rail color]. With `scenery` it is only
## something to look at, for the lanes of the other holes on the pier.

const FACETS := 8
const RAIL_WIDE := 0.35
## The solid blocks sit this far behind the surface, so a ball never feels their edges.
const SUNK := 0.03

## The lanes already made, by what they were made from. Every hole on the pier shows all of
## them, so the rides between holes would stop for a moment if each one were made again.
static var _made := {}

var _road: Array = []
var _radius := 1.6
var _sweep := deg_to_rad(80.0)
var _rail := 0.5
var _thick := 0.35
var _gaps: Array = []


func setup(piece: Piece) -> void:
	_road = piece.data.get("road", [])
	_radius = piece.number("radius", 1.6)
	_sweep = deg_to_rad(piece.number("sweep", 80.0))
	_rail = piece.number("rail", 0.5)
	_thick = piece.number("thick", 0.35)
	_gaps = piece.data.get("gaps", [])
	var sections: Array = piece.data.get("sections", [])
	var key := hash([_road, _radius, _sweep, _rail, _thick, _gaps, sections])
	if not _made.has(key):
		_made[key] = _make(sections)
	for each: Array in _made[key].shown:
		Build.mesh(self, each[0], Vector3.ZERO, Build.grid_material(each[1]))
	if piece.data.get("scenery", false):
		return
	var body := StaticBody3D.new()
	add_child(body)
	for shape: Shape3D in _made[key].solid:
		Build.collision(body, shape)


## The meshes with their colors, and the shapes that a ball hits.
func _make(sections: Array) -> Dictionary:
	var shown := []
	var solid: Array[Shape3D] = []
	var faces := PackedVector3Array()
	for section: Array in sections:
		var deck := PackedVector3Array()
		var rails := PackedVector3Array()
		var boards := PackedVector3Array()
		for i in range(int(section[0]), int(section[1])):
			_quad(deck, _curl(i, -1, 0), _curl(i, 1, 0), _curl(i + 1, -1, 0), _curl(i + 1, 1, 0))
			_quad(boards, _curl(i, -1, 0, _thick), _curl(i, 1, 0, _thick), _curl(i + 1, -1, 0, _thick), _curl(i + 1, 1, 0, _thick))
			_block(solid, [_curl(i, -1, 0, SUNK), _curl(i, 1, 0, SUNK), _curl(i + 1, -1, 0, SUNK), _curl(i + 1, 1, 0, SUNK),
				_curl(i, -1, 0, _thick), _curl(i, 1, 0, _thick), _curl(i + 1, -1, 0, _thick), _curl(i + 1, 1, 0, _thick)])
			for side: int in [-1, 1]:
				if _bank(i, side) + _bank(i + 1, side) > 0.0:
					for k in FACETS:
						_quad(deck, _curl(i, side, k), _curl(i, side, k + 1), _curl(i + 1, side, k), _curl(i + 1, side, k + 1))
						_quad(boards, _curl(i, side, k, _thick), _curl(i, side, k + 1, _thick), _curl(i + 1, side, k, _thick), _curl(i + 1, side, k + 1, _thick))
						_block(solid, [_curl(i, side, k, SUNK), _curl(i, side, k + 1, SUNK), _curl(i + 1, side, k, SUNK), _curl(i + 1, side, k + 1, SUNK),
							_curl(i, side, k, _thick), _curl(i, side, k + 1, _thick), _curl(i + 1, side, k, _thick), _curl(i + 1, side, k + 1, _thick)])
				if _in_gap(i, side):
					continue
				var near := _rail_corners(i, side)
				var far := _rail_corners(i + 1, side)
				for k in 4:
					_quad(rails, near[k], near[(k + 1) % 4], far[k], far[(k + 1) % 4])
				_block(solid, near + far)
				# The very ends of the lane, so that you can't see into a rail.
				if i == 0 or _in_gap(i - 1, side):
					_quad(rails, near[0], near[1], near[3], near[2])
				if i == _road.size() - 2 or _in_gap(i + 1, side):
					_quad(rails, far[0], far[1], far[3], far[2])
		faces.append_array(deck)
		faces.append_array(rails)
		_show(shown, deck, Color(section[2]))
		_show(shown, rails, Color(section[3]))
		_show(shown, boards, Color(section[3]).darkened(0.25))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	solid.append(shape)
	return {"shown": shown, "solid": solid}


func _bank(i: int, side: int) -> float:
	var line: Array = _road[i]
	var at := 4 if side < 0 else 5
	return float(line[at]) if line.size() > at else 0.0


func _in_gap(i: int, side: int) -> bool:
	for gap: Array in _gaps:
		if i >= int(gap[0]) and i < int(gap[1]) and side == int(gap[2]):
			return true
	return false


func _place(i: int, across: float, up: float) -> Vector3:
	var before: Array = _road[maxi(0, i - 1)]
	var after: Array = _road[mini(_road.size() - 1, i + 1)]
	var right := Vector3(before[2] - after[2], 0, after[0] - before[0]).normalized()
	return Vector3(_road[i][0], _road[i][1], _road[i][2]) + right * across + Vector3.UP * up


## A point on the floor's edge, `k` facets up the curl and `behind` metres into the wood.
func _curl(i: int, side: int, k: int, behind := 0.0) -> Vector3:
	var turn := _sweep * _bank(i, side) * k / FACETS
	var reach := _radius + behind
	return _place(i, side * (float(_road[i][3]) + sin(turn) * reach), _radius - cos(turn) * reach)


## The four corners of a rail: inside foot, inside top, outside top, outside foot.
func _rail_corners(i: int, side: int) -> Array:
	var turn := _sweep * _bank(i, side)
	var across := float(_road[i][3]) + sin(turn) * _radius
	var up := _radius - cos(turn) * _radius
	# Straight up, or leaning in as far as the curl does.
	var lean := maxf(PI / 2.0, turn)
	var top := Vector2(cos(lean), sin(lean)) * _rail
	var out := Vector2(sin(lean), -cos(lean)) * RAIL_WIDE
	var corners := []
	for corner: Vector2 in [Vector2.ZERO, top, top + out, out + Vector2(0, -_thick if turn < 0.1 else 0.0)]:
		corners.append(_place(i, side * (across + corner.x), up + corner.y))
	return corners


func _block(solid: Array[Shape3D], corners: Array) -> void:
	var block := ConvexPolygonShape3D.new()
	block.points = PackedVector3Array(corners)
	solid.append(block)


func _show(shown: Array, faces: PackedVector3Array, color: Color) -> void:
	for flip: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for i in range(0, faces.size(), 3):
			for k: int in ([0, 2, 1] if flip else [0, 1, 2]):
				tool.add_vertex(faces[i + k])
		tool.generate_normals()
		shown.append([tool.commit(), color])


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])
