extends Node3D
## The two rooms of Cobb Hall, the north-east tower of Lincoln Castle, about four times life
## size. Upstairs is a round stone bowl with six vaulted cells round its edge, and in the
## middle of it the hole where the ladder goes down to the dungeon. Everything on the bowl
## rolls towards the hole. The dungeon is one room of four cells round a heap of stone right
## under the hole, which throws whatever lands on it out into one of them. The piece's own
## place is the middle of the hole, level with the floor there. The cell at +z is the tee's.
##
## Nothing here moves. tower_folk.gd asks it how high the bowl is.

const HOLE := 3.6
const LIP := 28.0
const EDGE := 30.0
const SHELF := 34.0
const BACK := 40.0
const HIGH := 24.0
## Half of the wall between two cells, at its inner end.
const PIER := deg_to_rad(6.5)
const FLOOR := -17.0
const CEILING := -1.8
const ROOM := 22.0
## The heap of stone under the hole.
const HEAP := 5.2
const HEAP_HIGH := 2.6
## Where the walls between the four cells start and end, from the middle, with a doorway after them.
const WALL_FROM := 8.5
const WALL_TO := 15.5
## The ladder leans on the back of the hole's edge, where it stops balls from rolling in: how far
## back it is there, and how much further for every metre up. The rungs are `RUNG` apart, with
## `EXTRA` ones between them at the height of a ball.
const LADDER := -3.62
const LEAN := -0.15
const LADDER_TOP := 4.6
const RUNG := 1.27
const RUNG_FROM := -15.4
const EXTRA := [0.28, 0.66]
const STONE := Color("a8966f")
const DARKER := Color("8c7855")
const PALE := Color("b8a47d")
const WOOD := Color("7b5434")
const SKY := Color("dfeaf4")

var _solid := PackedVector3Array()
var _tool: SurfaceTool
var _id := ""
var _body: StaticBody3D


## How high the floor is, `out` from the middle. `flat` is the tee's cell.
static func height(out: float, flat := false) -> float:
	var on := clampf(out - HOLE, 0.0, LIP - HOLE)
	var high := 0.43 * on
	if out > LIP:
		high += 0.62 * (minf(out, EDGE) - LIP)
	if out > EDGE:
		# The tee stands on a level strip.
		high += 0.36 * maxf(0.0, out - (SHELF if flat else EDGE))
	return high


## Where the ladder is, in z, at a height.
static func ladder_back(up: float) -> float:
	return LADDER + up * LEAN


static func rungs() -> Array[float]:
	var found: Array[float] = []
	var up := RUNG_FROM
	while up < LADDER_TOP - 0.5:
		found.append(up)
		up += RUNG
	for each: float in EXTRA:
		found.append(each)
	return found


static func place(out: float, angle: float, up := 0.0) -> Vector3:
	return Vector3(out * sin(angle), up, out * cos(angle))


func setup(piece: Piece) -> void:
	_id = piece.id
	_body = StaticBody3D.new()
	add_child(_body)
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bowl()
	_cells()
	_tool.generate_normals()
	var look := Build.material(Color.WHITE).duplicate() as StandardMaterial3D
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	Build.mesh(self, _tool.commit(), Vector3.ZERO, look)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_solid)
	Build.collision(_body, shape)
	_ladder()
	_dungeon(piece.data.get("green", [6, -17, 11, 11]))
	# Nothing leaves by the roof, which isn't drawn.
	Build.collision(_body, Build.box_shape(Vector3(100, 6, 100)), Vector3(0, HIGH + 3.0, 0))


func _ready() -> void:
	_floors.call_deferred()


## Not in setup, because the ride can have this hole put together before it's in the game, and
## not straight away either, because a course forgets all its floors when it gets there.
func _floors() -> void:
	if not is_inside_tree():
		return
	Surfaces.add_zone(_id, "stone", global_transform.translated_local(Vector3(0, 12, 0)), Vector3(BACK * 2.0 + 4.0, 28, BACK * 2.0 + 4.0))
	Surfaces.add_zone(_id + " below", "grass", global_transform.translated_local(Vector3(0, FLOOR + 6.0, 0)), Vector3(ROOM * 2.0, 14, ROOM * 2.0))


func _face(color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3, smooth := false) -> void:
	_tool.set_smooth_group(0 if smooth else -1)
	_tool.set_color(color)
	for at: Vector3 in [a, b, c, a, c, d]:
		_tool.add_vertex(at)
		_solid.append(at)


## A solid lump from one ring to another, so that nothing is ever behind a thin sheet.
func _lump(corners: Array[Vector3]) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(corners)
	Build.collision(_body, shape)


func _bowl() -> void:
	var outs: Array[float] = [HOLE]
	while outs[-1] < LIP - 0.1:
		outs.append(minf(LIP, outs[-1] + 1.15))
	outs.append(EDGE)
	var turns := 72
	for i in turns:
		var a := TAU * i / turns
		var b := TAU * (i + 1) / turns
		for k in outs.size() - 1:
			var near := outs[k]
			var far := outs[k + 1]
			# Two rings of darker stone make the slope easier to read.
			var color := DARKER if absf(near - 10.0) < 0.6 or absf(near - 20.0) < 0.6 else STONE
			_face(color, place(near, a, height(near)), place(near, b, height(near)), place(far, b, height(far)), place(far, a, height(far)), true)
		_face(DARKER, place(HOLE, a, CEILING), place(HOLE, b, CEILING), place(HOLE, b, 0), place(HOLE, a, 0))
	for i in 24:
		var a := TAU * i / 24
		var b := TAU * (i + 1) / 24
		var rings: Array[float] = [HOLE + 0.1, 7.0, 13.0, 19.0, 24.0, EDGE]
		for k in rings.size() - 1:
			var corners: Array[Vector3] = []
			for turn: float in [a, b]:
				for out: float in [rings[k], rings[k + 1]]:
					corners.append(place(out, turn, CEILING))
					# Well under the drawn floor.
					corners.append(place(out, turn, maxf(CEILING + 0.3, height(out) - 0.45)))
			_lump(corners)


func _cells() -> void:
	for cell in 6:
		var middle := cell * PI / 3.0
		var flat := cell == 0
		var parts := 8
		for i in parts:
			var a := lerpf(middle - PI / 6.0, middle + PI / 6.0, float(i) / parts)
			var b := lerpf(middle - PI / 6.0, middle + PI / 6.0, float(i + 1) / parts)
			_face(PALE, place(EDGE, a, height(EDGE)), place(EDGE, b, height(EDGE)), place(SHELF, b, height(SHELF, flat)), place(SHELF, a, height(SHELF, flat)))
			_face(PALE, place(SHELF, a, height(SHELF, flat)), place(SHELF, b, height(SHELF, flat)), place(BACK, b, height(BACK, flat)), place(BACK, a, height(BACK, flat)))
			var under: Array[Vector3] = []
			var behind: Array[Vector3] = []
			for turn: float in [a, b]:
				for out: float in [EDGE, BACK + 4.0]:
					under.append(place(out, turn, 0.0))
					under.append(place(out, turn, height(EDGE) - 0.1 if flat else height(minf(out, BACK)) - 0.1))
				for out: float in [BACK, BACK + 4.0]:
					behind.append(place(out, turn, 0.0))
					behind.append(place(out, turn, HIGH + 1.0))
			_lump(under)
			_lump(behind)
			_wall(STONE, place(BACK, a), place(BACK, b), height(BACK, flat), HIGH)
		# The wall between this cell and the next, wider at the back.
		var pier := middle + PI / 6.0
		var ends: Array[Vector3] = [place(EDGE, pier - PIER), place(EDGE, pier + PIER), place(BACK + 1.0, pier + PIER), place(BACK + 1.0, pier - PIER)]
		var solid: Array[Vector3] = []
		for i in 4:
			_wall(DARKER, ends[i], ends[(i + 1) % 4], height(EDGE) - 0.5, HIGH)
			solid.append(ends[i] + Vector3.UP * (height(EDGE) - 2.0))
			solid.append(ends[i] + Vector3.UP * HIGH)
		_lump(solid)
		# An arrow slit in the back wall.
		var slit := Build.mesh(self, Build.box_mesh(Vector3(0.9, 6.0, 0.2)), place(BACK - 0.6, middle, 18.0), Build.material(SKY, 1.0))
		slit.rotation.y = middle


func _wall(color: Color, a: Vector3, b: Vector3, low: float, high: float) -> void:
	_face(color, Vector3(a.x, low, a.z), Vector3(b.x, low, b.z), Vector3(b.x, high, b.z), Vector3(a.x, high, a.z))


## The top of the ladder, and the rail on the side of the hole that the tee looks at.
func _ladder() -> void:
	var wood := Build.material(WOOD)
	# Everything on it is round, so that no ball comes to rest on a rung.
	var long := Vector3(0, LADDER_TOP - FLOOR, (LADDER_TOP - FLOOR) * LEAN)
	for side: float in [-1.0, 1.0]:
		var middle := Vector3(side * 0.8, (FLOOR + LADDER_TOP) / 2.0, ladder_back((FLOOR + LADDER_TOP) / 2.0))
		var turn := Basis(Quaternion(Vector3.UP, long.normalized()))
		var pole := CapsuleShape3D.new()
		pole.radius = 0.15
		pole.height = long.length()
		Build.collision(_body, pole, middle).basis = turn
		Build.mesh(self, Build.box_mesh(Vector3(0.3, long.length(), 0.3)), middle, wood).basis = turn
	for up in rungs():
		var rung := CapsuleShape3D.new()
		rung.radius = 0.1
		rung.height = 1.8
		Build.collision(_body, rung, Vector3(0, up, ladder_back(up))).rotation.z = PI / 2.0
		Build.mesh(self, Build.box_mesh(Vector3(1.6, 0.2, 0.2)), Vector3(0, up, ladder_back(up)), wood)
	# The rail is pointed, so that a ball which rolls against it slides off to one side.
	var corners: Array[Vector3] = [Vector3(-1.6, 0, 3.9), Vector3(0, 0, 7.4), Vector3(1.6, 0, 3.9)]
	for i in corners.size():
		corners[i].y = height(Vector2(corners[i].x, corners[i].z).length())
		Build.mesh(self, Build.box_mesh(Vector3(0.4, 2.0, 0.4)), corners[i] + Vector3.UP * 0.8, wood)
	for i in corners.size() - 1:
		var from := corners[i]
		var to := corners[i + 1]
		var bar := StaticBody3D.new()
		add_child(bar)
		bar.transform = Transform3D(Basis.looking_at(to - from), (from + to) / 2.0 + Vector3.UP * 0.75)
		var size := Vector3(0.45, 1.4, from.distance_to(to) + 0.2)
		Build.collision(bar, Build.box_shape(size))
		Build.mesh(bar, Build.box_mesh(size), Vector3.ZERO, wood)

func _dungeon(green: Array) -> void:
	var hole := Rect2(green[0], green[1], green[2], green[3])
	# The floor, in four parts round the green.
	var whole := ROOM + 4.0
	for part: Rect2 in [Rect2(-whole, -whole, whole * 2.0, hole.position.y + whole), Rect2(-whole, hole.end.y, whole * 2.0, whole - hole.end.y),
			Rect2(-whole, hole.position.y, hole.position.x + whole, hole.size.y), Rect2(hole.end.x, hole.position.y, whole - hole.end.x, hole.size.y)]:
		var at := part.get_center()
		Build.box(self, Vector3(at.x, FLOOR - 1.5, at.y), Vector3(part.size.x, 3.0, part.size.y), STONE)
	Build.box(self, Vector3(hole.get_center().x, FLOOR - 3.0, hole.get_center().y), Vector3(hole.size.x, 3.0, hole.size.y), STONE)
	var tall := CEILING - FLOOR
	for turn in 4:
		var angle := turn * PI / 2.0
		var way := Basis(Vector3.UP, angle)
		Build.box(self, way * Vector3(0, FLOOR + tall / 2.0, ROOM + 2.0), Vector3(ROOM * 2.0 + 8.0, tall, 4.0), DARKER, rad_to_deg(angle))
		Build.box(self, way * Vector3(0, FLOOR + 3.5, (WALL_FROM + WALL_TO) / 2.0), Vector3(2.0, 7.0, WALL_TO - WALL_FROM), DARKER, rad_to_deg(angle))
	# The ceiling, left open round the hole. The bowl is above it.
	for part: Array in [[Vector3(0, 0, 13), Vector3(ROOM * 2.0, 1, 18)], [Vector3(0, 0, -13), Vector3(ROOM * 2.0, 1, 18)],
			[Vector3(13, 0, 0), Vector3(18, 1, 8)], [Vector3(-13, 0, 0), Vector3(18, 1, 8)]]:
		Build.box(self, part[0] + Vector3.UP * (CEILING - 0.45), part[1], DARKER)
	var heap := StaticBody3D.new()
	heap.position = Vector3(0, FLOOR, 0)
	add_child(heap)
	Build.collision(heap, Build.cone_shape(HEAP, HEAP_HIGH, 0.3), Vector3.UP * HEAP_HIGH / 2.0)
	Build.mesh(heap, Build.cylinder_mesh(HEAP, HEAP_HIGH, 0.3), Vector3.UP * HEAP_HIGH / 2.0, Build.material(PALE))
	for x: float in [-11.0, 11.0]:
		for z: float in [-11.0, 11.0]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x, FLOOR + 10.0, z)
			lamp.omni_range = 26.0
			lamp.light_energy = 2.2
			lamp.light_color = Color("ffc98a")
			add_child(lamp)
