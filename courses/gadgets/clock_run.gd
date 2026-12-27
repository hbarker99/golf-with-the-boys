extends Node3D
## The marble run down the inside of Lincoln Cathedral's central tower, and the tower round it.
## The run goes round and round the walls on a square with rounded corners. `s` is how far
## along it something is, in metres from the tee, and one lap is LAP. Everything about its
## shape is in the numbers below, and the other clock_ gadgets ask here where things are.
##
## The piece's own place is the middle of the floor at the bottom, which is the top of the
## vault. Nothing here moves.
##
## Four parts, from the top: down from the tee, past the great cog (slow balls tip onto it,
## quick ones keep to the outside and go straight by), on to a level landing, over a bridge
## under the pendulum, and down again to the little cog. Whatever falls off the inside lands
## on the great cog or in the hopper, and clock_works.gd lifts it back up from there.

## Half the size of the run's square, along its middle, and the radius of its corners.
const HALF := 9.2
const BEND := 5.0
const SIDE := (HALF - BEND) * 2.0
const LAP := SIDE * 4.0 + TAU * BEND
const ROOM := 12.6
const WIDE := 1.6
const CURL := 1.4
## Past upright at the bends, so that a quick ball is turned back in and not thrown out.
const SWEEP := deg_to_rad(112.0)
const RAIL := 0.45
const RAIL_WIDE := 0.3
const THICK := 0.4
const SUNK := 0.03
const FACETS := 6
const SLOPE := 0.31
const LANDING := 13.8
const TOP := LANDING + SLOPE * 128.0
const FOOT := 1.0
const ROOF := TOP + 13.0
## The parts of the run: from, to.
const FIRST := Vector2(-0.6, 139.0)
const LAST := Vector2(163.2, 217.4)
## Where the floor tips in over the great cog, and there is no rail.
const TIPS := Vector2(62.0, 72.0)
## Where the great cog's way out joins on.
const JOINS := Vector2(74.6, 80.0)
const BRIDGE_WIDE := 2.4
const COG_TOP := 31.0
const COG := 5.8
## The little cog, level with the floor at the bottom.
const LITTLE := Vector2(7.2, -7.2)
const LITTLE_WIDE := 4.0
var _id := ""
var _course: Course
var _look: GDScript
var _body: StaticBody3D
var _deck := PackedVector3Array()
## Where on the boards each corner of the deck is: across and along. See clock_look.gd.
var _boards := PackedVector2Array()
var _rails := PackedVector3Array()
var _walls := PackedVector3Array()
var _turrets := PackedVector3Array()
var _under := PackedVector3Array()


## The middle of the run seen from above, and the way it goes there.
static func along(s: float) -> Array[Vector2]:
	var left := fposmod(s, LAP)
	var turn := 0.0
	var straight := HALF - BEND
	while true:
		var way := Vector2.RIGHT.rotated(-turn)
		var out := Vector2.DOWN.rotated(-turn)
		if left < SIDE:
			return [out * HALF + way * (left - straight), way]
		left -= SIDE
		var arc := BEND * PI / 2.0
		if left < arc:
			var part := left / BEND
			return [out * straight + way * straight + out.rotated(-part) * BEND, way.rotated(-part)]
		left -= arc
		turn += PI / 2.0
	return []


static func height(s: float) -> float:
	if s < 150.0:
		# Eased at both ends, so that there is no edge for a ball to hop off.
		return TOP - SLOPE * (_eased(s - 1.0) - _eased(s - 129.0))
	var steep := (LANDING - FOOT) / (LAST.y - 1.2 - 170.5)
	return LANDING - steep * (_eased(s - 170.5) - _eased(s - (LAST.y - 1.2)))


static func _eased(x: float) -> float:
	const SOFT := 1.5
	if x < -SOFT:
		return 0.0
	return x if x > SOFT else (x + SOFT) * (x + SOFT) / (4.0 * SOFT)


## A place on the run: `across` is towards the outside, in the run's own floor.
static func place(s: float, across := 0.0, up := 0.0) -> Vector3:
	var at := along(s)
	if s < 0.0:
		at = along(0.0)
		at[0] += at[1] * s
	var out := Vector2(-at[1].y, at[1].x)
	var tip := _tip(s)
	var flat := at[0] + out * (across * cos(tip) - up * sin(tip))
	return Vector3(flat.x, height(s) + (across + WIDE) * sin(tip) + up * cos(tip), flat.y)


static func _tip(s: float) -> float:
	return deg_to_rad(19.0) * smoothstep(TIPS.x - 5.0, TIPS.x + 1.0, s) * (1.0 - smoothstep(TIPS.y - 1.0, TIPS.y + 5.0, s))


func setup(piece: Piece) -> void:
	_id = piece.id
	_course = piece.course
	_course.buildings.append(_outside)
	_look = _course.gadget("clock_look.gd")
	_body = StaticBody3D.new()
	add_child(_body)
	_lane(FIRST)
	_lane(LAST)
	_tee()
	_skirt()
	_way_out()
	_hopper()
	_bridge()
	_corner()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_deck + _rails)
	Build.collision(_body, shape)
	_show(_deck, "boards")
	_show(_rails, "brass")
	_show(_under, "beam")
	_room(piece.data.get("green", [-11.4, -11.4, 8.0, 8.0]))


func _ready() -> void:
	_floors.call_deferred()


## Not in setup, because a ride can have this hole put together before it's in the game.
func _floors() -> void:
	if is_inside_tree():
		Surfaces.add_zone(_id, "stone", global_transform.translated_local(Vector3(0, 33.0, 0)), Vector3(ROOM * 2.0, 64, ROOM * 2.0))


## The camera stays inside with the ball.
func _outside(at: Vector3) -> bool:
	var here := to_local(at)
	return maxf(absf(here.x), absf(here.z)) > ROOM - 0.25


static func _bank(s: float) -> float:
	# Round the corners the floor curls up into the outside. Straight bits get half of it.
	if s < 3.0:
		return 0.55
	var at := fposmod(s, LAP / 4.0)
	var bend := smoothstep(SIDE - 2.5, SIDE + 1.0, at) + (1.0 - smoothstep(-1.0, 2.5, at))
	return lerpf(0.55, 1.0, clampf(bend, 0.0, 1.0))


func _open(s: float) -> bool:
	if s > TIPS.x and s < TIPS.y or s > JOINS.x and s < JOINS.y:
		return true
	var middle := SIDE / 2.0
	return absf(s - LAP * 2.0 - middle) < BRIDGE_WIDE / 2.0 or absf(s - LAP * 2.5 - middle) < BRIDGE_WIDE / 2.0


func _curl(s: float, k: int, behind := 0.0) -> Vector3:
	var turn := SWEEP * _bank(s) * k / FACETS
	return place(s, WIDE + sin(turn) * (CURL + behind), CURL - cos(turn) * (CURL + behind))


## The rail goes on the way the curl ends, or straight up where the curl is a low one.
func _rail_way(s: float) -> Vector3:
	var on := (_curl(s, FACETS) - _curl(s, FACETS - 1)).normalized()
	return Vector3.UP.slerp(on, smoothstep(0.55, 0.9, _bank(s))) * 0.5


func _wall(s: float, from: Vector3) -> Vector3:
	var at := place(s, ROOM - HALF + 0.05)
	return Vector3(at.x, from.y + 0.9, at.z)


func _lane(part: Vector2) -> void:
	var count := ceili((part.y - part.x) / 0.8)
	# Where a gap in the rail begins or ends there has to be a joint.
	var stops := PackedFloat32Array()
	for i in count + 1:
		stops.append(lerpf(part.x, part.y, float(i) / count))
	for middle: float in [LAP * 2.0 + SIDE / 2.0, LAP * 2.5 + SIDE / 2.0]:
		for way: float in [-0.5, 0.5]:
			if middle > part.x and middle < part.y:
				stops.append(middle + BRIDGE_WIDE * way)
	stops.sort()
	for i in stops.size() - 1:
		var a := stops[i]
		var b := stops[i + 1]
		if b - a < 0.02:
			continue
		_quad(_deck, place(a, -WIDE), place(a, WIDE), place(b, -WIDE), place(b, WIDE))
		_board(a, b, -WIDE, WIDE)
		_quad(_under, place(a, -WIDE, -THICK), place(a, WIDE, -THICK), place(b, -WIDE, -THICK), place(b, WIDE, -THICK))
		_quad(_under, place(a, -WIDE), place(a, -WIDE, -THICK), place(b, -WIDE), place(b, -WIDE, -THICK))
		_lump([place(a, -WIDE, -SUNK), place(a, WIDE, -SUNK), place(b, -WIDE, -SUNK), place(b, WIDE, -SUNK),
			place(a, -WIDE, -THICK), place(a, WIDE, -THICK), place(b, -WIDE, -THICK), place(b, WIDE, -THICK)])
		for k in FACETS:
			_quad(_deck, _curl(a, k), _curl(a, k + 1), _curl(b, k), _curl(b, k + 1))
			var round_it := CURL * SWEEP / FACETS
			_board(a, b, WIDE + round_it * k, WIDE + round_it * (k + 1))
			_quad(_under, _curl(a, k, THICK), _curl(a, k + 1, THICK), _curl(b, k, THICK), _curl(b, k + 1, THICK))
			_lump([_curl(a, k, SUNK), _curl(a, k + 1, SUNK), _curl(b, k, SUNK), _curl(b, k + 1, SUNK),
				_curl(a, k, THICK), _curl(a, k + 1, THICK), _curl(b, k, THICK), _curl(b, k + 1, THICK)])
		# A rail along the top of the curl, straight up.
		var top_a := _curl(a, FACETS)
		var top_b := _curl(b, FACETS)
		var up_a := _rail_way(a)
		var up_b := _rail_way(b)
		_quad(_rails, top_a, top_a + up_a, top_b, top_b + up_b)
		# From there a steep board up to the wall, so that nothing can lie on top of the rail.
		var wall_a := _wall(a, top_a + up_a)
		var wall_b := _wall(b, top_b + up_b)
		_quad(_rails, top_a + up_a, wall_a, top_b + up_b, wall_b)
		var under := Vector3.DOWN * 0.3
		_lump([top_a + up_a + Vector3.DOWN * SUNK, wall_a + Vector3.DOWN * SUNK, top_b + up_b + Vector3.DOWN * SUNK, wall_b + Vector3.DOWN * SUNK, top_a + up_a + under, wall_a + under, top_b + up_b + under, wall_b + under])
		if _open((a + b) / 2.0):
			continue
		var near: Array[Vector3] = []
		var far: Array[Vector3] = []
		for corner: Vector2 in [Vector2(-WIDE, -THICK), Vector2(-WIDE, RAIL), Vector2(-WIDE - RAIL_WIDE, RAIL), Vector2(-WIDE - RAIL_WIDE, -THICK)]:
			near.append(place(a, corner.x, corner.y))
			far.append(place(b, corner.x, corner.y))
		for k in 4:
			_quad(_rails, near[k], near[(k + 1) % 4], far[k], far[(k + 1) % 4])
		_lump(near + far)


## The bell ringers' floor, where everybody starts, with the run going off to the right. The
## kicker points at Great Tom.
func _tee() -> void:
	_box(Vector3(-8.4, TOP - 0.5, 9.5), Vector3(8.4, 1.0, 6.2), "oak")
	var low := TOP + RAIL / 2.0
	_box(Vector3(-4.35, low, 6.85), Vector3(0.3, RAIL, 0.9), "brass")
	_box(Vector3(-10.0, low, 6.55), Vector3(5.0, RAIL, 0.3), "brass")
	_box(Vector3(-4.8, low, 6.55), Vector3(1.0, RAIL, 0.3), "brass")
	_paint(Build.ramp(self, Vector3(-7.4, TOP, 8.1), 2.2, 2.6, 1.5, Color.WHITE, -42.0), "oak")
	# The two ends of the landings.
	for end: float in [FIRST.y, LAST.x]:
		var way := along(end)
		_box(place(end, 0.5, 1.9), Vector3(5.2 if absf(way[1].x) < 0.5 else 0.4, 4.6, 0.4 if absf(way[1].x) < 0.5 else 5.2), "brass")


## From where the run tips in, down to the edge of the great cog.
func _skirt() -> void:
	var steps := 24
	for i in steps:
		var corners: Array[Vector3] = []
		for k in 2:
			var s := lerpf(TIPS.x - 0.4, TIPS.y + 0.4, (i + k) / float(steps))
			var edge := place(s, -WIDE)
			var flat := Vector2(edge.x, edge.z).normalized() * (COG + 0.06)
			corners.append(edge)
			corners.append(Vector3(flat.x, COG_TOP + 0.08, flat.y))
		_quad(_deck, corners[0], corners[1], corners[2], corners[3])
		var solid: Array[Vector3] = []
		for corner in corners:
			solid.append(corner + Vector3.DOWN * SUNK)
			solid.append(corner + Vector3.DOWN * 0.35)
		_lump(solid)


## Off the great cog and back onto the run.
func _way_out() -> void:
	var steps := 6
	for i in steps:
		var corners: Array[Vector3] = []
		for k in 2:
			var part := (i + k) / float(steps)
			var edge := place(lerpf(JOINS.x, JOINS.y, part), -WIDE, 0.02)
			var flat := Vector2(edge.x, edge.z).normalized() * (COG + 0.06)
			corners.append(Vector3(flat.x, COG_TOP - 0.03, flat.y))
			corners.append(edge)
		_quad(_deck, corners[0], corners[1], corners[2], corners[3])
		var solid: Array[Vector3] = []
		for corner in corners:
			solid.append(corner + Vector3.DOWN * SUNK)
			solid.append(corner + Vector3.DOWN * 0.35)
		_lump(solid)
		for end: int in [0, steps - 1]:
			if i == end:
				var at := 0 if end == 0 else 2
				var up := Vector3.UP * 0.6
				_quad(_rails, corners[at], corners[at + 1], corners[at] + up, corners[at + 1] + up)


func _hopper() -> void:
	var steps := 48
	for i in steps:
		var rim: Array[Vector3] = []
		var spout: Array[Vector3] = []
		for k in 2:
			var at := along(LAP * (i + k) / steps)
			var flat := at[0] - Vector2(-at[1].y, at[1].x) * (WIDE + 0.45)
			rim.append(Vector3(flat.x, 6.3, flat.y))
			var low := flat.normalized() * 0.8
			spout.append(Vector3(low.x, 3.2, low.y))
		_quad(_deck, rim[0], spout[0], rim[1], spout[1])
		_quad(_under, rim[0] + Vector3.DOWN * 0.25, spout[0] + Vector3.DOWN * 0.25, rim[1] + Vector3.DOWN * 0.25, spout[1] + Vector3.DOWN * 0.25)
		_quad(_rails, rim[0], rim[1], rim[0] + Vector3.UP * 0.9, rim[1] + Vector3.UP * 0.9)
		var solid: Array[Vector3] = []
		for corner: Vector3 in rim + spout:
			solid.append(corner + Vector3.DOWN * SUNK)
			solid.append(corner + Vector3.DOWN * 0.25)
		_lump(solid)
	# What it stands on.
	_box(Vector3(0, 1.4, 0), Vector3(1.7, 2.8, 1.7), "stone")


## Round the little cog, on the side of the walls, so that nothing gets stuck behind it.
func _corner() -> void:
	var steps := 24
	for i in steps:
		var near: Array[Vector3] = []
		var far: Array[Vector3] = []
		for k in 2:
			var way := Vector2.from_angle(deg_to_rad(lerpf(185.0, 410.0, float(i + k) / steps)))
			var edge := LITTLE + way * (LITTLE_WIDE + 0.07)
			var reach := 99.0
			if absf(way.x) > 0.001:
				reach = minf(reach, (ROOM * signf(way.x) - LITTLE.x) / way.x)
			if absf(way.y) > 0.001:
				reach = minf(reach, (ROOM * signf(way.y) - LITTLE.y) / way.y)
			var wall := LITTLE + way * minf(reach, LITTLE_WIDE + 4.0)
			near.append(Vector3(edge.x, 0.6, edge.y))
			far.append(Vector3(wall.x, 1.7, wall.y))
		_quad(_deck, near[0], far[0], near[1], far[1])
		_quad(_rails, near[0], near[1], near[0] + Vector3.DOWN * 0.6, near[1] + Vector3.DOWN * 0.6)
		var solid: Array[Vector3] = []
		for corner: Vector3 in near + far:
			solid.append(corner + Vector3.DOWN * SUNK)
			solid.append(Vector3(corner.x, 0.0, corner.z))
		_lump(solid)
		for end: int in [0, 1]:
			if i == (steps - 1) * end:
				_quad(_rails, near[end], far[end], near[end] + Vector3.DOWN * 0.6, far[end] + Vector3.DOWN * 1.7)


## Bare planks, with nothing to stop anyone going over the side.
func _bridge() -> void:
	var long := (HALF - WIDE) * 2.0
	_box(Vector3(0, LANDING - 0.2, 0), Vector3(BRIDGE_WIDE, 0.4, long), "oak")


func _room(green: Array) -> void:
	var hole := Rect2(green[0], green[1], green[2], green[3])
	var whole := ROOM + 3.0
	for part: Rect2 in [Rect2(-whole, -whole, whole * 2.0, hole.position.y + whole), Rect2(-whole, hole.end.y, whole * 2.0, whole - hole.end.y),
			Rect2(-whole, hole.position.y, hole.position.x + whole, hole.size.y), Rect2(hole.end.x, hole.position.y, whole - hole.end.x, hole.size.y)]:
		var at := part.get_center()
		_box(Vector3(at.x, -1.5, at.y), Vector3(part.size.x, 3.0, part.size.y), "floor")
	_box(Vector3(hole.get_center().x, -3.0, hole.get_center().y), Vector3(hole.size.x, 3.0, hole.size.y), "floor")
	for turn in 4:
		var angle := turn * PI / 2.0
		var way := Basis(Vector3.UP, angle)
		var wall := StaticBody3D.new()
		wall.position = way * Vector3(0, ROOF / 2.0, ROOM + 1.5)
		wall.rotation.y = angle
		add_child(wall)
		Build.collision(wall, Build.box_shape(Vector3(ROOM * 2.0 + 6.0, ROOF, 3.0)))
		# In small pieces, because the lanterns light the corners of them.
		for x in 14:
			for y in 44:
				var from := Vector2(x / 14.0 * 2.0 - 1.0, y / 44.0) * Vector2(ROOM, ROOF)
				var to := Vector2((x + 1) / 14.0 * 2.0 - 1.0, (y + 1) / 44.0) * Vector2(ROOM, ROOF)
				_quad(_walls, way * Vector3(from.x, from.y, ROOM), way * Vector3(to.x, from.y, ROOM), way * Vector3(from.x, to.y, ROOM), way * Vector3(to.x, to.y, ROOM))
		# The stair turret in this corner. Nothing falls down behind the run.
		# Above the green it only comes down as far as the run does, and it stops under the tee.
		var low := LANDING - 1.0 if turn == 2 else 0.0
		var high := TOP - 1.0 if turn == 3 else ROOF
		for i in 6:
			var solid: Array[Vector3] = []
			var face: Array[Vector3] = []
			for k in 2:
				var round_way := Vector2.from_angle(PI / 2.0 * (i + k) / 6.0)
				var near := round_way * (BEND + WIDE + CURL + 0.12) + Vector2.ONE * (HALF - BEND)
				near = Vector2(minf(near.x, ROOM), minf(near.y, ROOM))
				for up: float in [low, high]:
					face.append(way * Vector3(near.x, up, near.y))
			var edge := way * Vector3(ROOM + 0.5, 0, ROOM + 0.5)
			solid.append_array(face)
			solid.append(edge + Vector3.UP * low)
			solid.append(edge + Vector3.UP * high)
			_lump(solid)
			var parts := ceili((high - low) / 1.5)
			for part in parts:
				var a := float(part) / parts
				var b := float(part + 1) / parts
				_quad(_turrets, face[0].lerp(face[1], a), face[0].lerp(face[1], b), face[2].lerp(face[3], a), face[2].lerp(face[3], b))
			_quad(_turrets, face[0], face[2], edge + Vector3.UP * low, edge + Vector3.UP * low)
	_show_inside(_turrets, "stone")
	_show_inside(_walls, "stone")
	Build.collision(_body, Build.box_shape(Vector3(ROOM * 2.0 + 6.0, 2.0, ROOM * 2.0 + 6.0)), Vector3(0, ROOF + 1.0, 0))
	var lid := PlaneMesh.new()
	lid.size = Vector2.ONE * ROOM * 2.0
	lid.flip_faces = true
	Build.mesh(self, lid, Vector3(0, ROOF, 0), _look.surface("beam"))


func _lump(corners: Array[Vector3]) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(corners)
	Build.collision(_body, shape)


## The places on the boards of the last four corners put in the deck. Anything without them has
## its boards laid by clock_look.gd, whichever way it faces.
func _board(a: float, b: float, from: float, to: float) -> void:
	while _boards.size() < _deck.size() - 6:
		_boards.append(Vector2(0, -999))
	_boards.append_array([Vector2(from, a), Vector2(to, a), Vector2(from, b), Vector2(from, b), Vector2(to, a), Vector2(to, b)])


func _box(at: Vector3, size: Vector3, kind: String) -> void:
	_paint(Build.box(self, at, size, Color.WHITE), kind)
	# A big slab gets more corners, for the lanterns to light.
	if kind == "floor":
		var shown := get_child(-1).find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var fine := shown.mesh.duplicate() as BoxMesh
		fine.subdivide_width = int(size.x)
		fine.subdivide_depth = int(size.z)
		shown.mesh = fine


func _paint(body: Node, kind: String) -> void:
	for shown: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		shown.material_override = _look.surface(kind)


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])


func _show(faces: PackedVector3Array, kind: String) -> void:
	for flip: bool in [false, true]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for i in range(0, faces.size(), 3):
			for k: int in ([0, 2, 1] if flip else [0, 1, 2]):
				var known := kind == "boards" and i + k < _boards.size()
				tool.set_uv(_boards[i + k] if known else Vector2(0, -999))
				tool.add_vertex(faces[i + k])
		tool.generate_normals()
		Build.mesh(self, tool.commit(), Vector3.ZERO, _look.surface(kind))


## Walls that only show from inside. The ball goes right round the tower, and the camera often
## ends up beyond a wall, so from out there you look in as if the near side was cut away.
func _show_inside(faces: PackedVector3Array, kind: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var inwards := -Vector3(a.x + b.x + c.x, 0, a.z + b.z + c.z)
		var right_way := (b - a).cross(c - a).dot(inwards) < 0.0
		for at: Vector3 in ([a, b, c] if right_way else [a, c, b]):
			tool.add_vertex(at)
	tool.generate_normals()
	# In a MultiMesh, because the game makes anything else see-through its own way, and draws
	# the back of it as well.
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = tool.commit()
	many.instance_count = 1
	many.set_instance_transform(0, Transform3D.IDENTITY)
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = _look.surface(kind)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(shown)
