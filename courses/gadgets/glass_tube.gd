extends Node3D
## A glass tube along a line of points, with one pane that breaks when it is hit
## hard enough. Then the sea comes in: everything past the pane floods at once, and
## the water backs up the tube until all of it is full.
##
## `road` has a line for every point, a metre apart: [x, y, z, half width of the flat
## floor, radius of the sides]. Both sides curve all the way over to meet on top.
## `pools` are holes in the floor with the sea in them: [first, last, left, right],
## in points along the tube and metres across. Right is positive.
## `doors` are flood doors stuck half shut: [point, side, opening, lean]. They reach
## from the wall on that side (1 is right, -1 left) to `opening` metres across, and
## `lean` metres further along the tube, so a ball glances off towards the gap.
## `pane` is [first, last, side], and `strength` is how much hitting it takes.
## `green` is [first, last]: points with no floor, where a green goes.
## `rate` is how many metres the water rises each second.
##
## The names of the meshes are for reef_look.gd, which gives them their finished look.

const FACETS := 18
## The solid blocks sit this far behind the glass, so a ball never feels their edges.
const SUNK := 0.06
const THICK := 0.9
const CHUNK := 16
## The pane goes from this facet to that one. Facet 0 is by the floor.
const PANE_LOW := 4
const PANE_HIGH := 11
const DOOR_HIGH := 2.7
const DOOR_THICK := 0.5
## Hits slower than this don't hurt the glass.
const GENTLE := 9.0
## How fast the flood runs down the tube, in metres a second.
const RUSH := 16.0
## How long the first rush of sea through the hole lasts.
const BURST := 7.0
## How hard that rush pushes back anything near the hole.
const INRUSH := 95.0

const FLOOR := Color("63c06f")
const FRAME := Color("eef3f5")
const DOOR := Color("f08a2c")
const RIM := Color("ffd23a")

var broken := false
var hurt := 0.0

var _road: Array = []
var _pools: Array = []
var _green := [-1, -1]
var _pane := [0, 0, 1.0]
var _strength := 70.0
var _rate := 0.25
var _course: Course
var _id := ""
var _points := PackedVector3Array()
var _rights := PackedVector3Array()
var _pane_body: StaticBody3D
var _pane_look: Node3D
var _cracks: Node3D
var _glass := {}
## Water reaches from the pane to here, and up to this height before the pane.
var _front := 0.0
var _level := -1000.0
var _broke_for := 0.0
var _sheet: MeshInstance3D
var _top: MeshInstance3D
var _foam: Array[MeshInstance3D] = []
var _spray: CPUParticles3D
var _hit_lately := {}
var _sinking := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_id = piece.id
	add_to_group("glass_tube")
	_road = piece.data.get("road", [])
	_pools = piece.data.get("pools", [])
	_green = piece.data.get("green", _green)
	_pane = piece.data.get("pane", _pane)
	_strength = piece.number("strength", 70.0)
	_rate = piece.number("rate", 0.25)
	for line: Array in _road:
		_points.append(Vector3(line[0], line[1], line[2]))
	for i in _road.size():
		var way := _points[mini(i + 1, _points.size() - 1)] - _points[maxi(i - 1, 0)]
		_rights.append(Vector3(-way.z, 0, way.x).normalized())
	_build_tube()
	_build_pane()
	for pool: Array in _pools:
		_build_pool(pool)
	for door: Array in piece.data.get("doors", []):
		_build_door(door)
	_build_water()


func _enter_tree() -> void:
	Water.add(_id, holds_water)


func _exit_tree() -> void:
	Water.remove(_id)


## `up` metres above the floor and `across` to the right of the middle.
func at(i: float, across := 0.0, up := 0.0) -> Vector3:
	var k := clampi(floori(i), 0, _points.size() - 2)
	var part := clampf(i - k, 0.0, 1.0)
	return _points[k].lerp(_points[k + 1], part) + _rights[k].lerp(_rights[k + 1], part).normalized() * across + Vector3.UP * up


func ahead(i: float) -> Vector3:
	var k := clampi(roundi(i), 0, _points.size() - 1)
	return Vector3(_rights[k].z, 0, -_rights[k].x)


## A point on the inside of the glass, or `behind` metres outside it.
func _side(i: int, side: float, k: int, behind := 0.0) -> Vector3:
	var turn := PI * k / FACETS
	var radius := float(_road[i][4])
	var reach := radius + behind
	return _points[i] + _rights[i] * side * (float(_road[i][3]) + sin(turn) * reach) + Vector3.UP * (radius - cos(turn) * reach)


## Where a point is in the tube: how far along, how far to the right, how high.
func whereabouts(point: Vector3) -> Vector3:
	var best := 0
	var nearest := INF
	for i in range(0, _points.size(), 6):
		var away := _points[i].distance_squared_to(point)
		if away < nearest:
			nearest = away
			best = i
	for i in range(maxi(0, best - 5), mini(_points.size(), best + 6)):
		var away := _points[i].distance_squared_to(point)
		if away < nearest:
			nearest = away
			best = i
	var from := point - _points[best]
	var along := clampf(best + from.dot(ahead(best)), 0.0, _points.size() - 1.0)
	return Vector3(along, from.dot(_rights[best]), point.y - at(along).y)


## How far inside the glass a place from whereabouts() is. Negative is outside.
func inside(place: Vector3) -> float:
	var line: Array = _road[roundi(place.x)]
	var radius := float(line[4])
	var out := maxf(0.0, absf(place.y) - float(line[3]))
	return radius - Vector2(out, place.z - radius).length()


func holds_water(point: Vector3) -> bool:
	if not broken and _sinking.is_empty():
		return false
	var place := whereabouts(point)
	# The sea is outside the glass, and in the pools.
	if place.z < -Ball.RADIUS or inside(place) < -0.5:
		return true
	if not broken:
		return false
	return place.x <= _front if place.x >= float(_pane[0]) else point.y < _level


## The metres of water above a camera, or less than nothing in the air. A camera that swings
## outside the glass counts as being level with it inside.
func eye_depth(point: Vector3) -> float:
	if not broken:
		return -100.0
	var along := whereabouts(point).x
	if along >= float(_pane[0]):
		return 100.0 if along <= _front else -100.0
	return _level - point.y


## How much of the tube is under water, from 0 to 1.
func flooded() -> float:
	if not broken:
		return 0.0
	var wet := 0
	for i in _points.size():
		if (i >= int(_pane[0]) and i <= _front) or (i < int(_pane[0]) and _points[i].y + 1.0 < _level):
			wet += 1
	return float(wet) / _points.size()


func _in_pane(i: int, side: float, k: int) -> bool:
	return side == float(_pane[2]) and i >= int(_pane[0]) and i < int(_pane[1]) and k >= PANE_LOW and k < PANE_HIGH


## The floor of one metre of tube, cut around the pools: a list of [left, right].
func _planks(i: int) -> Array:
	if i >= int(_green[0]) and i < int(_green[1]):
		return []
	var wide := minf(float(_road[i][3]), float(_road[i + 1][3]))
	for pool: Array in _pools:
		if i >= int(pool[0]) and i < int(pool[1]):
			var planks := []
			if float(pool[2]) > -wide + 0.05:
				planks.append([-1.0, float(pool[2])])
			if float(pool[3]) < wide - 0.05:
				planks.append([float(pool[3]), 1.0])
			return planks
	return [[-1.0, 1.0]]


## The edges of a plank are in metres, except that the walls are always at 1 and -1.
func _edge(i: int, where: float, right: bool, up := 0.0) -> Vector3:
	var wall := (right and where == 1.0) or (not right and where == -1.0)
	return _points[i] + _rights[i] * (where * float(_road[i][3]) if wall else where) + Vector3.UP * up


func _build_tube() -> void:
	# A hoop the camera flies through fades, or it fills the screen for a moment.
	var look: StandardMaterial3D = _both_sides(Build.material(FRAME))
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	look.distance_fade_min_distance = 2.0
	look.distance_fade_max_distance = 7.0
	var last := _road.size() - 1
	var bodies: Array[StaticBody3D] = []
	for i in ceili(float(last) / CHUNK):
		var part := StaticBody3D.new()
		add_child(part)
		bodies.append(part)
	var deck := PackedVector3Array()
	var wall := PackedVector3Array()
	for i in last:
		var body := bodies[i / CHUNK]
		for plank: Array in _planks(i):
			var corners := [_edge(i, plank[0], false), _edge(i, plank[1], true), _edge(i + 1, plank[0], false), _edge(i + 1, plank[1], true)]
			_quad(deck, corners[0], corners[1], corners[2], corners[3])
			var points := PackedVector3Array()
			for corner: Vector3 in corners:
				points.append(corner + Vector3.DOWN * SUNK)
				points.append(corner + Vector3.DOWN * THICK)
			_block(body, points)
		var wide := [float(_road[i][3]), float(_road[i + 1][3])]
		for side: float in [-1.0, 1.0]:
			for k in FACETS:
				if not _in_pane(i, side, k):
					_quad(wall, _side(i, side, k), _side(i, side, k + 1), _side(i + 1, side, k), _side(i + 1, side, k + 1))
		# The flat strip along the top.
		_quad(wall, _side(i, -1, FACETS), _side(i, 1, FACETS), _side(i + 1, -1, FACETS), _side(i + 1, 1, FACETS))
		for side: float in [-1.0, 1.0]:
			for k in range(0, FACETS, 2):
				# Next to the pane, one facet at a time.
				var step := 1 if _in_pane(i, side, k) != _in_pane(i, side, k + 1) else 2
				for from in range(k, k + 2, step):
					if _in_pane(i, side, from):
						continue
					_wall_block(body, i, side, from, from + step)
	# A solid plate at each end.
	for i: int in [0, last]:
		for k in FACETS:
			_quad(wall, _side(i, -1, k), _side(i, 1, k), _side(i, -1, k + 1), _side(i, 1, k + 1))
		var plate := PackedVector3Array()
		for side: float in [-1.0, 1.0]:
			for k in FACETS + 1:
				for out: float in [0.03, 1.0]:
					plate.append(_side(i, side, k) + ahead(i) * (out if i else -out))
		_block(bodies[0 if i == 0 else -1], plate)
	var faces := deck.duplicate()
	faces.append_array(wall)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(bodies[0], shape)
	_show(self, deck, _both_sides(Build.grid_material(FLOOR))).name = "Floor"
	_show(self, wall, _glass_material(0.13)).name = "Glass"
	for i in range(0, last + 1, 5):
		var hoop := PackedVector3Array()
		var edges := []
		for side: float in [-1.0, 1.0]:
			for step in FACETS + 1:
				var k := step if side > 0.0 else FACETS - step
				edges.append([i, side, k])
		# Round the right side going up, over, and down the left.
		edges = edges.slice(FACETS + 1) + edges.slice(0, FACETS + 1)
		for j in edges.size():
			var a: Array = edges[j]
			var b: Array = edges[(j + 1) % edges.size()]
			if _in_pane(clampi(i, int(_pane[0]) + 1, int(_pane[1]) - 1), a[1], mini(a[2], b[2])) and i > int(_pane[0]) and i < int(_pane[1]):
				continue
			var way := ahead(i) * 0.12
			var a_in := _side(a[0], a[1], a[2], 0.04)
			var a_out := _side(a[0], a[1], a[2], 0.26)
			var b_in := _side(b[0], b[1], b[2], 0.04)
			var b_out := _side(b[0], b[1], b[2], 0.26)
			_quad(hoop, a_in - way, a_in + way, b_in - way, b_in + way)
			_quad(hoop, a_out - way, a_out + way, b_out - way, b_out + way)
			for off: Vector3 in [way, -way]:
				_quad(hoop, a_in + off, a_out + off, b_in + off, b_out + off)
		_show(self, hoop, look).name = "Hoop%d" % i


func _wall_block(body: Node, i: int, side: float, low: int, high: int) -> void:
	var points := PackedVector3Array()
	for end: int in [i, i + 1]:
		for k: int in range(low, high + 1):
			points.append(_side(end, side, k, SUNK))
			points.append(_side(end, side, k, THICK))
	_block(body, points)


## The glass that breaks, in a frame that stays.
func _build_pane() -> void:
	var side := float(_pane[2])
	_pane_body = StaticBody3D.new()
	add_child(_pane_body)
	var faces := PackedVector3Array()
	for i in range(int(_pane[0]), int(_pane[1])):
		for k in range(PANE_LOW, PANE_HIGH):
			_quad(faces, _side(i, side, k), _side(i, side, k + 1), _side(i + 1, side, k), _side(i + 1, side, k + 1))
			_wall_block(_pane_body, i, side, k, k + 1)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	Build.collision(_pane_body, shape)
	_pane_look = _show(self, faces, _glass_material(0.32))
	_pane_look.name = "Pane"
	_cracks = Node3D.new()
	add_child(_cracks)
	var look := _both_sides(Build.material(DOOR))
	var trim := PackedVector3Array()
	for i in range(int(_pane[0]), int(_pane[1])):
		for k: int in [PANE_LOW, PANE_HIGH]:
			_bar(trim, _side(i, side, k, 0.14), _side(i + 1, side, k, 0.14), 0.13)
	for i: int in [int(_pane[0]), int(_pane[1])]:
		for k in range(PANE_LOW, PANE_HIGH):
			_bar(trim, _side(i, side, k, 0.14), _side(i, side, k + 1, 0.14), 0.13)
	_show(self, trim, look).name = "Trim"


func _build_pool(pool: Array) -> void:
	var sea := PackedVector3Array()
	var rim := PackedVector3Array()
	for i in range(int(pool[0]), int(pool[1])):
		var low := Vector3.DOWN * 0.22
		_quad(sea, at(i, pool[2]) + low, at(i, pool[3]) + low, at(i + 1, pool[2]) + low, at(i + 1, pool[3]) + low)
		for edge: float in [pool[2], pool[3]]:
			_quad(rim, at(i, edge, 0.02), at(i, edge, -0.5), at(i + 1, edge, 0.02), at(i + 1, edge, -0.5))
			if absf(edge) < float(_road[i][3]) - 0.1:
				var lip := edge + signf(edge - (float(pool[2]) + float(pool[3])) / 2.0) * 0.25
				_quad(rim, at(i, edge, 0.015), at(i, lip, 0.015), at(i + 1, edge, 0.015), at(i + 1, lip, 0.015))
	for i: int in [int(pool[0]), int(pool[1])]:
		_quad(rim, at(i, pool[2], 0.0), at(i, pool[3], 0.0), at(i, pool[2], -0.5), at(i, pool[3], -0.5))
		var out := -0.25 if i == int(pool[0]) else 0.25
		_quad(rim, at(i, pool[2], 0.015), at(i, pool[3], 0.015), at(i + out, pool[2], 0.015), at(i + out, pool[3], 0.015))
	_show(self, sea, _both_sides(Build.material(Color(0.02, 0.2, 0.42, 0.88)))).name = "Pool%d" % int(pool[0])
	_show(self, rim, _both_sides(Build.material(RIM))).name = "Lip%d" % int(pool[0])


func _build_door(door: Array) -> void:
	var i := int(door[0])
	var side := float(door[1])
	var opening := float(door[2]) * side
	var lean := float(door[3])
	var line: Array = _road[i]
	var half := float(line[3])
	var radius := float(line[4])
	var wall := half + radius
	# The outline seen along the tube: up the curve of the glass, then across.
	var outline: Array[Vector2] = [Vector2(opening, -0.05), Vector2(half, -0.05)]
	for k in range(1, FACETS):
		var turn := PI * k / FACETS
		var high := radius - cos(turn) * radius
		if high < DOOR_HIGH:
			outline.append(Vector2(half + sin(turn) * radius, high))
	outline.append(Vector2(half + sqrt(maxf(0.0, radius * radius - (DOOR_HIGH - radius) ** 2)), DOOR_HIGH))
	outline.append(Vector2(opening, DOOR_HIGH))
	var near := PackedVector3Array()
	var far := PackedVector3Array()
	for corner in outline:
		var along := lean * (wall - corner.x) / (wall - opening)
		var place := _points[i] + _rights[i] * corner.x * side + Vector3.UP * (corner.y + at(i + along).y - _points[i].y)
		near.append(place + ahead(i) * along)
		far.append(place + ahead(i) * (lean + DOOR_THICK))
	var points := near.duplicate()
	points.append_array(far)
	var body := StaticBody3D.new()
	add_child(body)
	_block(body, points)
	var faces := PackedVector3Array()
	for k in range(1, outline.size() - 1):
		faces.append_array([near[0], near[k], near[k + 1], far[0], far[k], far[k + 1]])
	for k in outline.size():
		var next := (k + 1) % outline.size()
		_quad(faces, near[k], near[next], far[k], far[next])
	_show(body, faces, _both_sides(Build.grid_material(DOOR))).name = "Door"


func _build_water() -> void:
	var look := ShaderMaterial.new()
	var code := Shader.new()
	code.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float level = -1000.0;
uniform float front = 0.0;
uniform float pane = 0.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (UV.x >= pane ? UV.x > front : world.y > level) discard;
	float wave = sin(UV.x * 1.7 + TIME * 1.3) * sin(world.y * 2.1 - TIME) * 0.5 + 0.5;
	ALBEDO = mix(vec3(0.03, 0.36, 0.72), vec3(0.1, 0.55, 0.85), wave);
	ALPHA = 0.34;
}
"""
	look.shader = code
	look.set_shader_parameter("pane", float(_pane[0]))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in _road.size() - 1:
		for side: float in [-1.0, 1.0]:
			for k in range(0, FACETS, 2):
				var ring := [_side(i, side, k, -0.05), _side(i, side, k + 2, -0.05), _side(i + 1, side, k, -0.05), _side(i + 1, side, k + 2, -0.05)]
				# All facing the same way, so that a look can draw them from one side only.
				for corner: int in ([0, 1, 2, 2, 1, 3] if side > 0.0 else [0, 2, 1, 1, 2, 3]):
					tool.set_uv(Vector2(i + corner / 2, 0))
					tool.add_vertex(ring[corner])
	_sheet = MeshInstance3D.new()
	_sheet.mesh = tool.commit()
	_sheet.material_override = look
	_sheet.visible = false
	add_child(_sheet)
	_top = MeshInstance3D.new()
	_top.mesh = ImmediateMesh.new()
	_top.material_override = _both_sides(Build.material(Color(0.75, 0.95, 1.0, 0.45)))
	add_child(_top)


func _physics_process(delta: float) -> void:
	for id: int in _hit_lately.keys():
		_hit_lately[id] -= delta
		if _hit_lately[id] <= 0.0:
			_hit_lately.erase(id)
	for each: Ball in get_tree().get_nodes_in_group("balls"):
		if not each.held:
			_mind(each, delta)
	if broken:
		_flood(delta)


func _mind(ball: Ball, delta: float) -> void:
	var id := ball.get_instance_id()
	var place := whereabouts(ball.global_position)
	var depth := inside(place)
	if place.z < -0.5 or depth < -0.6:
		# Out in the sea. You get to watch it go.
		_sinking[id] = float(_sinking.get(id, 0.0)) + delta
		if _sinking[id] > 1.6:
			_sinking.erase(id)
			_course.lost.emit(ball, "Lost at sea. One stroke penalty.")
		return
	_sinking.erase(id)
	var by_pane := place.x > float(_pane[0]) - 0.5 and place.x < float(_pane[1]) + 0.5 \
		and place.y * float(_pane[2]) > float(_road[int(_pane[0])][3]) + 0.4
	if broken:
		if by_pane and _broke_for < BURST:
			# The first rush of sea keeps everyone in. After that it is an open hole.
			var push := ahead(place.x) * 20.0 - _rights[roundi(place.x)] * float(_pane[2]) * INRUSH
			ball.apply_central_impulse(push * ball.mass * delta)
		elif place.x > _front - 7.0 and place.x < _front + 1.0 and _front < _points.size() - 14.0:
			var short := RUSH * 0.7 - ball.linear_velocity.dot(ahead(place.x))
			if short > 0.0:
				ball.apply_central_impulse(ahead(place.x) * minf(short, 30.0 * delta) * ball.mass)
		return
	var speed := ball.linear_velocity.length()
	if by_pane and depth < Ball.RADIUS + 0.12 and speed > GENTLE and not _hit_lately.has(id):
		_hit_lately[id] = 1.5
		hit_pane(speed, place, ball)


## `speed` is how fast it was hit, and `place` where, as from whereabouts().
func hit_pane(speed: float, place: Vector3, ball: Ball = null) -> void:
	if broken:
		return
	hurt += speed
	if hurt < _strength:
		_course.boom.emit(at(place.x, place.y, place.z), false)
		_crack(place, clampf(speed / 40.0, 0.4, 1.3))
		return
	_break(ball)


## White lines spreading from where it was hit.
func _crack(place: Vector3, size: float) -> void:
	var side := float(_pane[2])
	var line: Array = _road[int(_pane[0])]
	var radius := float(line[4])
	var turn := atan2(place.y * side - float(line[3]), radius - place.z)
	var lines := PackedVector3Array()
	var spot := func(along: float, up: float) -> Vector3:
		var i := clampf(along, float(_pane[0]), float(_pane[1]))
		var angle := clampf(up, PI * PANE_LOW / FACETS, PI * PANE_HIGH / FACETS)
		return at(i, side * (float(line[3]) + sin(angle) * (radius - 0.03)), radius - cos(angle) * (radius - 0.03))
	for i in 11:
		var way := TAU * i / 11.0 + randf_range(-0.2, 0.2)
		var from := Vector2(place.x, turn)
		for step in 4:
			way += randf_range(-0.5, 0.5)
			var to := from + Vector2(cos(way), sin(way) / radius) * randf_range(0.4, 1.0) * size
			_bar(lines, spot.call(from.x, from.y), spot.call(to.x, to.y), 0.03)
			from = to
	_show(_cracks, lines, _both_sides(Build.material(Color.WHITE, 0.6)))


func _break(ball: Ball) -> void:
	broken = true
	_front = float(_pane[0])
	_level = at(_pane[0]).y - 0.5
	_pane_body.queue_free()
	_pane_look.queue_free()
	_cracks.queue_free()
	var side := float(_pane[2])
	var middle := (float(_pane[0]) + float(_pane[1])) / 2.0
	var line: Array = _road[int(middle)]
	var hole := at(middle, side * (float(line[3]) + float(line[4])), float(line[4]))
	_course.boom.emit(hole, true)
	_course.whoosh.emit(hole)
	if ball:
		# Whoever broke it gets washed back in.
		var way := ahead(middle)
		ball.linear_velocity = way * minf(18.0, ball.linear_velocity.length()) - _rights[int(middle)] * side * 9.0
	_sheet.visible = true
	_spray = CPUParticles3D.new()
	_spray.mesh = Build.sphere_mesh(0.22, 6)
	_spray.material_override = Build.material(Color(0.9, 0.98, 1.0, 0.7))
	_spray.amount = 220
	_spray.lifetime = 0.9
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_spray.emission_sphere_radius = 1.6
	_spray.position = hole
	_spray.direction = -_rights[int(middle)] * side + ahead(middle) * 0.5
	_spray.spread = 24.0
	_spray.initial_velocity_min = 9.0
	_spray.initial_velocity_max = 16.0
	_spray.gravity = Vector3.DOWN * 9.0
	add_child(_spray)
	for i in 26:
		var puff := Build.mesh(self, Build.sphere_mesh(randf_range(0.4, 0.9), 8), hole, Build.material(Color(0.92, 0.99, 1.0, 0.6)))
		puff.set_meta("spot", Vector3(randf_range(-2.2, 1.0), randf_range(-1.0, 1.0), randf_range(0.0, 1.0)))
		_foam.append(puff)


func _flood(delta: float) -> void:
	_broke_for += delta
	if _spray and _broke_for > BURST:
		_spray.emitting = false
	var end := _points.size() - 1.0
	_front = minf(end + 1.0, _front + RUSH * delta)
	if _front > end:
		var full := _points[0].y + float(_road[0][4]) * 2.0 + 0.5
		_level = minf(full, _level + _rate * delta)
	var look: ShaderMaterial = _sheet.material_override
	look.set_shader_parameter("front", _front)
	look.set_shader_parameter("level", _level)
	for puff in _foam:
		puff.visible = _front < end
		if puff.visible:
			var spot: Vector3 = puff.get_meta("spot")
			var i := clampf(_front + spot.x, 0.0, end)
			var line: Array = _road[int(i)]
			puff.position = at(i, spot.y * (float(line[3]) + float(line[4]) * 0.7), spot.z * float(line[4]) * 1.7 + 0.2) \
				+ Vector3.UP * sin(_broke_for * 14.0 + spot.y * 9.0) * 0.2
	_draw_top()


## The surface of the water, wherever it meets the tube before the pane.
func _draw_top() -> void:
	var mesh: ImmediateMesh = _top.mesh
	mesh.clear_surfaces()
	var strip := PackedVector3Array()
	var before := PackedVector3Array()
	for i in int(_pane[0]) + 1:
		var line: Array = _road[i]
		var up := _level - _points[i].y
		var radius := float(line[4])
		if up <= 0.0 or up >= radius * 2.0:
			before.clear()
			continue
		var half := float(line[3]) + sqrt(maxf(0.0, radius * radius - (up - radius) ** 2)) - 0.05
		var now := PackedVector3Array([at(i, -half, up), at(i, half, up)])
		if not before.is_empty():
			_quad(strip, before[0], before[1], now[0], now[1])
		before = now
	if strip.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner in strip:
		mesh.surface_add_vertex(corner)
	mesh.surface_end()


func _glass_material(alpha: float) -> StandardMaterial3D:
	if not _glass.has(alpha):
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(0.72, 0.93, 1.0, alpha)
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glass[alpha] = made
	return _glass[alpha]


func _both_sides(from: Material) -> Material:
	var made := from.duplicate()
	if made is StandardMaterial3D:
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif made is ShaderMaterial:
		var code := Shader.new()
		code.code = (made.shader.code as String).replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
		made.shader = code
	return made


func _block(body: Node, points: PackedVector3Array) -> void:
	var block := ConvexPolygonShape3D.new()
	block.points = points
	Build.collision(body, block)


## A thin square bar from one point to another.
func _bar(faces: PackedVector3Array, from: Vector3, to: Vector3, thick: float) -> void:
	var way := (to - from).normalized()
	if way == Vector3.ZERO:
		return
	var one := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * thick
	var two := way.cross(one).normalized() * thick
	var ring := [one + two, one - two, -one - two, -one + two]
	for k in 4:
		_quad(faces, from + ring[k], from + ring[(k + 1) % 4], to + ring[k], to + ring[(k + 1) % 4])


func _quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	faces.append_array([a, b, c, c, b, d])


func _show(parent: Node, faces: PackedVector3Array, look: Material) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	return Build.mesh(parent, tool.commit(), Vector3.ZERO, look)
