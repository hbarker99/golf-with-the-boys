extends Node3D
## A road with curved banks in place of walls. A wild ball rides up the side, comes
## back down and carries on along the road.
##
## `road` has a line for every point, about a metre apart: [x, y, z, half width of the
## flat part], and a fifth number for a `sweep` of its own. `radius` and `sweep` (in degrees) shape the banks; past 90 they lean in.
## `gaps` leaves out a bit of bank: [first, last, side]. Side 1 is right of the way
## you travel, -1 is left. `sections` paints it: [first, last, floor color, bank color,
## what it's made of], the last from the list in cardboard_look.gd.

const THICK := 0.8
const FACETS := 10
## The solid blocks sit this far behind the surface, so a ball never feels their edges.
const SUNK := 0.04
## Metres of road to a body. The physics can't take a whole hole's blocks in one.
const CHUNK := 16
## How thick the card looks where you can see its edge.
const CARD := 0.3

var _road: Array = []
var _radius := 3.5
var _sweep := 95.0
var _gaps: Array = []


func setup(piece: Piece) -> void:
	_road = piece.data.get("road", [])
	_radius = piece.number("radius", 3.5)
	_sweep = deg_to_rad(piece.number("sweep", 95.0))
	_gaps = piece.data.get("gaps", [])
	var bodies: Array[StaticBody3D] = []
	for i in ceili(float(_road.size()) / CHUNK) + 1:
		var part := StaticBody3D.new()
		add_child(part)
		bodies.append(part)
	var faces := PackedVector3Array()
	for section: Array in piece.data.get("sections", []):
		var deck := PackedVector3Array()
		var banks := PackedVector3Array()
		for i in range(int(section[0]), int(section[1])):
			var body := bodies[i / CHUNK]
			_quad(deck, _point(i, -1.0, 0, 0.0), _point(i, 1.0, 0, 0.0), _point(i + 1, -1.0, 0, 0.0), _point(i + 1, 1.0, 0, 0.0))
			_block(body, [[i, -1.0, 0], [i, 1.0, 0], [i + 1, -1.0, 0], [i + 1, 1.0, 0]])
			for side: float in [-1.0, 1.0]:
				if _in_gap(i, side) or _flat(i) or _flat(i + 1):
					continue
				for k in FACETS:
					_quad(banks, _point(i, side, k, 0.0), _point(i, side, k + 1, 0.0),
						_point(i + 1, side, k, 0.0), _point(i + 1, side, k + 1, 0.0))
					_block(body, [[i, side, k], [i, side, k + 1], [i + 1, side, k], [i + 1, side, k + 1]])
		faces.append_array(deck)
		faces.append_array(banks)
		_draw(int(section[0]), int(section[1]), Color(section[2]), Color(section[3]), str(section[4]) if section.size() > 4 else "")
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(bodies[-1], shape)


## A point on the inside of the road, `k` facets up the bank, or `behind` metres
## into the cardboard.
func _point(i: int, side: float, k: int, behind: float) -> Vector3:
	var before: Array = _road[maxi(0, i - 1)]
	var after: Array = _road[mini(_road.size() - 1, i + 1)]
	var right := Vector3(before[2] - after[2], 0, after[0] - before[0]).normalized()
	var line: Array = _road[i]
	var turn := (deg_to_rad(float(line[4])) if line.size() > 4 else _sweep) * k / FACETS
	var reach := _radius + behind
	var across := side * (float(_road[i][3]) + sin(turn) * reach)
	return Vector3(_road[i][0], _road[i][1], _road[i][2]) + right * across + Vector3.UP * (_radius - cos(turn) * reach)


func _block(body: StaticBody3D, corners: Array) -> void:
	var points := PackedVector3Array()
	for corner: Array in corners:
		points.append(_point(corner[0], corner[1], corner[2], SUNK))
		points.append(_point(corner[0], corner[1], corner[2], THICK))
	var block := ConvexPolygonShape3D.new()
	block.points = points
	Build.collision(body, block)


## Too little bank to be worth building.
func _flat(i: int) -> bool:
	var line: Array = _road[i]
	return line.size() > 4 and float(line[4]) < 10.0


func _in_gap(i: int, side: float) -> bool:
	for gap: Array in _gaps:
		if i >= int(gap[0]) and i < int(gap[1]) and side == float(gap[2]):
			return true
	return false


## What you see of a stretch of road: the floor, the banks inside and out, and the
## cut edge of the card wherever it ends.
func _draw(first: int, last: int, floor_color: Color, bank_color: Color, look := "") -> void:
	var deck := _sheet()
	var banks := _sheet()
	var edges := _sheet()
	for i in range(first, last):
		for under: float in [0.0, CARD]:
			_strip(deck, [_point(i, -1.0, 0, under), _point(i, 1.0, 0, under), _point(i + 1, -1.0, 0, under), _point(i + 1, 1.0, 0, under)],
				[Vector2(-_wide(i), i), Vector2(_wide(i), i), Vector2(-_wide(i + 1), i + 1), Vector2(_wide(i + 1), i + 1)], under == 0.0)
		for side: float in [-1.0, 1.0]:
			var top := 0 if _bare(i, side) else FACETS
			for k in top:
				for under: float in [0.0, CARD]:
					var up := _climb(i, k)
					var on := _climb(i, k + 1)
					_strip(banks, [_point(i, side, k, under), _point(i, side, k + 1, under), _point(i + 1, side, k, under), _point(i + 1, side, k + 1, under)],
						[Vector2(up, i), Vector2(on, i), Vector2(up, i + 1), Vector2(on, i + 1)], (under == 0.0) == (side > 0.0))
			_strip(edges, [_point(i, side, top, 0.0), _point(i, side, top, CARD), _point(i + 1, side, top, 0.0), _point(i + 1, side, top, CARD)],
				[Vector2(i, 1), Vector2(i, 0), Vector2(i + 1, 1), Vector2(i + 1, 0)], side > 0.0)
			# The ends of a gap.
			for end: Array in [[i, i - 1], [i + 1, i + 1]]:
				if _bare(i, side) or not (int(end[1]) < 0 or int(end[1]) >= _road.size() - 1 or _bare(end[1], side)):
					continue
				for k in FACETS:
					_strip(edges, [_point(end[0], side, k, 0.0), _point(end[0], side, k, CARD), _point(end[0], side, k + 1, 0.0), _point(end[0], side, k + 1, CARD)],
						[Vector2(_climb(i, k), 1), Vector2(_climb(i, k), 0), Vector2(_climb(i, k + 1), 1), Vector2(_climb(i, k + 1), 0)], true)
	_show(deck, floor_color, look if look else "road")
	_show(banks, bank_color, look if look else "bank")
	_show(edges, bank_color, "metal" if look and look != "wood_bank" else "edge")


## Whether the road has no bank on that side after point `i`.
func _bare(i: int, side: float) -> bool:
	return _in_gap(i, side) or _flat(i) or _flat(i + 1)


func _wide(i: int) -> float:
	return float(_road[i][3])


## Metres up the curve of the bank.
func _climb(i: int, k: int) -> float:
	var line: Array = _road[i]
	return (deg_to_rad(float(line[4])) if line.size() > 4 else _sweep) * k / FACETS * _radius


func _sheet() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	return tool


## Four corners, near pair then far pair, and where each is on the card in metres.
func _strip(tool: SurfaceTool, corners: Array, places: Array, facing: bool) -> void:
	for k: int in ([0, 2, 1, 1, 2, 3] if facing else [0, 1, 2, 1, 3, 2]):
		tool.set_uv(places[k])
		tool.add_vertex(corners[k])


func _show(tool: SurfaceTool, color: Color, look: String) -> void:
	tool.generate_normals()
	var made := Build.mesh(self, tool.commit(), Vector3.ZERO, Build.grid_material(color))
	made.set_meta("look", look)


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])
