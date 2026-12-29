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
const PALE := Color("c4a88c")
const WOOD := Color("b99776")
const DARK := Color("a98362")
const FLOOR := Color("7a5a41")
const PLASTER := Color("c3c6c6")
const WHITE := Color("ece9e1")

const NOISE := """
float some(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
}
float smoothly(vec2 p) {
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(some(p), some(p + vec2(1, 0)), f.x), mix(some(p + vec2(0, 1)), some(p + vec2(1, 1)), f.x), f.y);
}
"""
## UV is metres along a face and the part of the way up it, UV2 is (panels, how high it is).
## Painted wood: `panels` above 0 is how wide each sunk panel is, below 0 how wide the boards are.
const PAINTED := """
shader_type spatial;
void fragment() {
	float high = UV2.y;
	float up = UV.y * high;
	vec3 paint = COLOR.rgb * (0.95 + 0.08 * smoothly(vec2(UV.x * 0.8, up * 5.0)));
	if (UV2.x > 0.05) {
		float part = fract(UV.x / UV2.x);
		float side = min(part, 1.0 - part) * UV2.x - 0.24;
		float ends = min(up, high - up) - 0.24;
		float in_ = min(side, ends);
		float soft = fwidth(in_) + 0.012;
		float bevel = smoothstep(-soft, soft, in_) * (1.0 - smoothstep(0.10 - soft, 0.10 + soft, in_));
		float lit = ends < side ? (up > high * 0.5 ? 0.62 : 1.16) : (part < 0.5 ? 0.76 : 1.05);
		paint *= mix(1.0, lit, bevel) * mix(1.0, 0.93, smoothstep(0.10, 0.10 + soft, in_));
	} else if (UV2.x < -0.05) {
		float board = UV.x / -UV2.x;
		float edge = min(fract(board), 1.0 - fract(board)) * -UV2.x;
		paint *= 0.95 + 0.08 * some(vec2(floor(board), 2.0));
		paint *= mix(0.6, 1.0, smoothstep(0.015, 0.045 + fwidth(UV.x), edge));
	}
	ALBEDO = paint;
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
}
"""
## The same, on things that would only throw a shadow where there should be daylight.
const UNSHADED := PAINTED + "\n"
## Floorboards, along the face.
const BOARDS := """
shader_type spatial;
void fragment() {
	float line = UV.y * UV2.y / 0.62;
	float own = some(vec2(floor(line), 5.0));
	float along = UV.x / 7.0 + own;
	float board = some(vec2(floor(line), floor(along) + 9.0));
	vec3 wood = COLOR.rgb * (0.84 + 0.26 * board) * (0.86 + 0.24 * smoothly(vec2(UV.x * 0.7 + own * 30.0, line * 7.0)));
	float gap = min(min(fract(line), 1.0 - fract(line)) * 0.62, min(fract(along), 1.0 - fract(along)) * 7.0);
	wood *= mix(0.5, 1.0, smoothstep(0.01, 0.03 + fwidth(line) * 0.6, gap));
	ALBEDO = wood;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
"""
const LIMEWASH := """
shader_type spatial;
void fragment() {
	vec2 at = vec2(UV.x, UV.y * UV2.y);
	float worn = smoothly(at * 0.22) * 0.6 + smoothly(at * 0.9 + 7.0) * 0.4;
	ALBEDO = COLOR.rgb * (0.95 + 0.06 * worn) * mix(0.86, 1.0, smoothstep(0.0, 5.0, at.y));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""
const DAYLIGHT := """
shader_type spatial;
render_mode unshaded;
void fragment() {
	ALBEDO = mix(vec3(0.80, 0.88, 0.95), vec3(1.0, 0.98, 0.93), UV.y);
}
"""
## The light that falls in from a window: strongest at the glass.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float side = smoothstep(0.0, 0.35, UV.x) * smoothstep(1.0, 0.65, UV.x);
	ALBEDO = vec3(1.0, 0.93, 0.78) * side * UV.y * UV.y * 0.11;
}
"""

var _floor := PackedVector3Array()
var _course: Course
var _body: StaticBody3D
var _tools := {}
var _looks := {}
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
	_course = piece.course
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
	_roof()
	for code: String in _tools:
		_tools[code].generate_normals()
		var shown := Build.mesh(self, _tools[code].commit(), Vector3.ZERO, _look(code))
		# Daylight comes in all round, so the walls and the roof keep none of it out.
		if code in [LIMEWASH, DAYLIGHT, BEAM, UNSHADED]:
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turf()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_floor)
	Build.collision(_body, shape)


func _look(code: String) -> ShaderMaterial:
	if not _looks.has(code):
		var made := ShaderMaterial.new()
		made.shader = Shader.new()
		made.shader.code = code.replace("void fragment()", NOISE + "void fragment()")
		_looks[code] = made
	return _looks[code]


## One flat face: a to b along the bottom, then c and d along the top. `panels` is for the
## painted wood, `along` is how far along a longer wall it starts, and `low` is how much
## darker the bottom is, for the corners light doesn't get into.
func _face(tint: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3, solid := false, look := PAINTED, panels := 0.0, along := 0.0, low := 1.0) -> void:
	if not _tools.has(look):
		_tools[look] = SurfaceTool.new()
		_tools[look].begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[look].set_smooth_group(-1)
	var long := a.distance_to(b)
	var high := (a + b).distance_to(c + d) / 2.0
	var corners := [[a, Vector2(along, 0)], [b, Vector2(along + long, 0)], [c, Vector2(along + long, 1)], [d, Vector2(along, 1)]]
	for i: int in [0, 1, 2, 0, 2, 3]:
		_tools[look].set_color(tint if i > 1 else tint * low)
		_tools[look].set_uv(corners[i][1])
		_tools[look].set_uv2(Vector2(panels, high))
		_tools[look].add_vertex(corners[i][0])
		if solid:
			_floor.append(corners[i][0])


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
			var round_ := (a + END) * near
			_face(FLOOR, place(near, a, low), place(near, b, low), place(far, b, high), place(far, a, high), false, BOARDS, 0.0, round_ + k * 3.0)
			_face(DARK, place(near, a, under), place(near, b, under), place(near, b, low), place(near, a, low), false, PAINTED, 0.0 if absf(middle) < STEPS else 1.9, round_, 0.62)
			# Solid right through, or a hard shot goes in under the rows.
			var lump := ConvexPolygonShape3D.new()
			lump.points = PackedVector3Array([place(near, a, low), place(near, b, low), place(far, b, high), place(far, a, high),
				place(near, a, -1.0), place(near, b, -1.0), place(far, b, -1.0), place(far, a, -1.0)])
			Build.collision(_body, lump)
		_face(DARK, place(RIM, a, height(RIM - 0.001, middle) - 0.1), place(RIM, b, height(RIM - 0.001, middle) - 0.1), place(RIM, b, top()), place(RIM, a, top()), false, PAINTED, 1.9, (a + END) * RIM, 0.62)
	# The walk along the back, a bit further than the rows on both sides.
	var wide := END + 0.2
	for i in 40:
		var a := lerpf(-wide, wide, i / 40.0)
		var b := lerpf(-wide, wide, (i + 1) / 40.0)
		_face(FLOOR, place(RIM, a, top()), place(RIM, b, top()), place(WALL + 1.5, b, top()), place(WALL + 1.5, a, top()), false, BOARDS, 0.0, (a + wide) * RIM)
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
			_ground_face(spot, x0, x1, z0, z1)


## Boards that run across the room, matched from one piece of floor to the next.
func _ground_face(spot: Callable, x0: float, x1: float, z0: float, z1: float) -> void:
	_face(FLOOR.darkened(0.12), spot.call(x0, z0), spot.call(x1, z0), spot.call(x1, z1), spot.call(x0, z1), true, BOARDS, 0.0, x0 + 40.0)
	# Solid underneath, or a ball that's knocked down hard goes through. Just below the boards,
	# so that a rolling ball only ever feels those.
	var lump := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for corner: Vector3 in [spot.call(x0, z0), spot.call(x1, z0), spot.call(x1, z1), spot.call(x0, z1)]:
		points.append(corner + Vector3.DOWN * 0.04)
		points.append(Vector3(corner.x, -3.0, corner.z))
	lump.points = points
	Build.collision(_body, lump)


## A box, standing at a turn. `panels` is for its long sides.
func _block(at: Vector3, size: Vector3, turn: float, tint: Color, solid := true, panels := 0.0, low := 1.0) -> void:
	var stand := Basis(Vector3.UP, turn)
	var p := func(x: float, y: float, z: float) -> Vector3: return at + stand * (Vector3(x, y, z) * size / 2.0)
	var wide := panels if size.x > size.z else 0.0
	var deep := panels if size.z >= size.x else 0.0
	_face(tint, p.call(1, -1, 1), p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), false, PAINTED, wide, 0.0, low)
	_face(tint, p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), false, PAINTED, wide, 0.0, low)
	_face(tint, p.call(1, -1, -1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), false, PAINTED, deep, 0.0, low)
	_face(tint, p.call(-1, -1, 1), p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), false, PAINTED, deep, 0.0, low)
	_face(tint, p.call(-1, 1, 1), p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1))
	if solid:
		_solid(at, size, turn)


func _solid(at: Vector3, size: Vector3, turn: float) -> void:
	Build.collision(_body, Build.box_shape(size), at).basis = Basis(Vector3.UP, turn)


## A partition, seen from the side: straight at the back, rounded off at the front.
func _wing(at: Vector3, angle: float, high: float, deep: float, thick: float) -> void:
	var stand := Basis(Vector3.UP, angle)
	var side: Array[Vector2] = [Vector2(deep, 0), Vector2(0, 0)]
	for i in 6:
		var part := PI / 2.0 * i / 5.0
		side.append(Vector2(0.75 * (1.0 - cos(part)), high - 0.75 * (1.0 - sin(part))))
	side.append(Vector2(deep, high))
	for face: float in [-1.0, 1.0]:
		var there := func(spot: Vector2) -> Vector3: return at + stand * Vector3(face * thick / 2.0, spot.y, spot.x)
		for i in range(1, side.size() - 1):
			var one: Vector3 = there.call(side[0])
			var two: Vector3 = there.call(side[i])
			var three: Vector3 = there.call(side[i + 1])
			if face < 0.0:
				_face(PALE, one, two, three, three)
			else:
				_face(PALE, one, three, two, two)
	for i in range(1, side.size() - 1):
		var from := side[i]
		var to := side[i + 1]
		_face(PALE.lightened(0.18), at + stand * Vector3(-thick / 2.0, from.y, from.x), at + stand * Vector3(thick / 2.0, from.y, from.x),
			at + stand * Vector3(thick / 2.0, to.y, to.x), at + stand * Vector3(-thick / 2.0, to.y, to.x))
	# The back edge, seen from the tee.
	_face(PALE.lightened(0.10), at + stand * Vector3(thick / 2.0, 0, deep), at + stand * Vector3(-thick / 2.0, 0, deep),
		at + stand * Vector3(-thick / 2.0, high, deep), at + stand * Vector3(thick / 2.0, high, deep))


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
				var high := 3.4 if edge else 2.8
				_solid(place(out + deep / 2.0, angle, low + 1.1), Vector3(0.16, high, deep), angle)
				_wing(place(out, angle, low + 1.1 - high / 2.0), angle, high, deep, 0.2)
				if i:
					var before := lines[i - 1] * side
					var middle := (angle + before) / 2.0
					var long := 2.0 * (out + 0.1) * sin(absf(angle - before) / 2.0) + 0.1
					_solid(place(out + 0.05, middle, low + 2.35), Vector3(long, 0.55, 0.3), middle)
			_rail(out + 0.05, lines[0] * side, lines[-1] * side, low + 2.35)


## The curved front rail of one half of a row, with a cap along the top.
func _rail(out: float, from: float, to: float, up: float) -> void:
	var count := 30
	for part: Array in [[0.15, -0.275, 0.2, PALE], [0.24, 0.2, 0.31, PALE.lightened(0.18)]]:
		for i in count:
			var a := lerpf(minf(from, to), maxf(from, to), float(i) / count)
			var b := lerpf(minf(from, to), maxf(from, to), (i + 1.0) / count)
			var near: float = out - part[0]
			var far: float = out + part[0]
			var low: float = up + part[1]
			var high: float = up + part[2]
			_face(part[3], place(near, a, low), place(near, b, low), place(near, b, high), place(near, a, high))
			_face(part[3], place(far, b, low), place(far, a, low), place(far, a, high), place(far, b, high))
			_face(part[3], place(near, a, high), place(near, b, high), place(far, b, high), place(far, a, high))
			_face(part[3].darkened(0.3), place(far, a, low), place(far, b, low), place(near, b, low), place(near, a, low))
			# The rail is hollow, so both its ends need closing.
			if i == 0:
				_face(part[3], place(far, a, low), place(near, a, low), place(near, a, high), place(far, a, high))
			if i == count - 1:
				_face(part[3], place(near, b, low), place(far, b, low), place(far, b, high), place(near, b, high))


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
			# Not past the corner that sticks into the room.
			_wall(a, b, i < 3, 0.0 if i == 4 else 1.5, 0.0 if i == 3 else 1.5)
	_wall(line[0] * Vector3(-1, 1, 1), line[0], true)
	_wall(line[-1], line[-1] * Vector3(-1, 1, 1), false)
	for side: float in [-1.0, 1.0]:
		var angle := side * (END + 0.022)
		# As thick as the gap to the wall, or a hard shot goes through into it.
		var outwards := Vector3(cos(angle), 0, -sin(angle)) * side * 2.0
		_block(place((FIRST + RIM) / 2.0, angle, 6.5) + outwards, Vector3(4.4, 17.0, RIM - FIRST + 3.0), angle, WOOD, true, -0.95, 0.75)
		Build.collision(_body, Build.box_shape(Vector3(45, 4, 80)), Vector3(side * 41.0, -2, 20))


## From one corner to the next, going on a little past each of them.
func _wall(a: Vector3, b: Vector3, window: bool, past_a := 1.5, past_b := 1.5) -> void:
	var along := (b - a).normalized()
	var out := along.cross(Vector3.UP)
	if out.dot((a + b) / 2.0 - Vector3(0, 0, 8)) < 0.0:
		out = -out
	var turn := atan2(out.x, out.z)
	var long := a.distance_to(b) + past_a + past_b
	var middle := (a + b) / 2.0 + along * (past_b - past_a) / 2.0
	_solid(middle + out * 2.0 + Vector3.UP * (HIGH / 2.0 - 2.0), Vector3(long, HIGH + 4.0, 4.0), turn)
	var left := a if along.cross(Vector3.UP).dot(out) > 0.0 else b
	var right := b if left == a else a
	_face(PLASTER, left, right, right + Vector3.UP * HIGH, left + Vector3.UP * HIGH, false, LIMEWASH, 0.0, left.x * 1.7 + 90.0)
	if window:
		_window((a + b) / 2.0 + Vector3.UP * 20.6, Basis(Vector3.UP, turn))


## An arched window with iron bars. `stand` has the wall behind it on its +z side.
func _window(sill: Vector3, stand: Basis) -> void:
	var glass: Array[Vector2] = [Vector2(-1.9, 0), Vector2(1.9, 0)]
	var frame: Array[Vector2] = [Vector2(-2.4, -0.4), Vector2(2.4, -0.4)]
	for i in 7:
		var part := lerpf(0.0, PI, i / 6.0)
		glass.append(Vector2(1.9 * cos(part), 5.0 + 0.75 * sin(part)))
		frame.append(Vector2(2.4 * cos(part), 5.1 + 1.1 * sin(part)))
	var at := func(spot: Vector2, front: float) -> Vector3: return sill + stand * Vector3(-spot.x, spot.y, -front)
	for i in range(1, glass.size() - 1):
		_face(WHITE, at.call(glass[i + 1], 0.06), at.call(glass[i], 0.06), at.call(glass[0], 0.06), at.call(glass[0], 0.06), false, DAYLIGHT)
	for i in glass.size():
		var next := (i + 1) % glass.size()
		_face(WHITE, at.call(frame[next], 0.3), at.call(frame[i], 0.3), at.call(glass[i], 0.3), at.call(glass[next], 0.3), false, UNSHADED)
		_face(WHITE.darkened(0.2), at.call(glass[next], 0.3), at.call(glass[i], 0.3), at.call(glass[i], 0.06), at.call(glass[next], 0.06), false, UNSHADED)
		_face(WHITE.darkened(0.1), at.call(frame[next], 0.0), at.call(frame[i], 0.0), at.call(frame[i], 0.3), at.call(frame[next], 0.3), false, UNSHADED)
	var iron := Color("3a3d42")
	for x: float in [-1.14, -0.38, 0.38, 1.14]:
		_bar(at.call(Vector2(x, 2.75), 0.16), Vector3(0.1, 5.6, 0.08), stand, iron)
	for y: float in [1.1, 2.2, 3.3, 4.4]:
		_bar(at.call(Vector2(0, y), 0.13), Vector3(3.8, 0.09, 0.08), stand, iron)
	_bar(at.call(Vector2(0, 2.75), 0.2), Vector3(0.24, 5.7, 0.16), stand, WHITE)
	# Falls towards the middle of the floor.
	var down := (Vector3(0, 1.0, 0) - sill).normalized() * 34.0
	for slice: float in [-0.6, 0.6]:
		var top_ := sill + stand * Vector3(slice, 4.4, -0.4)
		var low := sill + stand * Vector3(slice, 0.6, -0.4)
		var across := stand.x * 1.7
		_face(WHITE, low + down - across * 1.5, low + down + across * 1.5, top_ + across, top_ - across, false, BEAM)


func _bar(at: Vector3, size: Vector3, stand: Basis, tint: Color) -> void:
	var p := func(x: float, y: float) -> Vector3: return at + stand * (Vector3(-x, y, -1) * size / 2.0)
	_face(tint, p.call(1, -1), p.call(-1, -1), p.call(-1, 1), p.call(1, 1), false, UNSHADED)


## White plaster between dark beams. Only seen from below, so it never hides the ball from
## a camera that's higher.
func _roof() -> void:
	var up := HIGH - 2.05
	_face(PLASTER.lightened(0.2), Vector3(-60, up, 60), Vector3(60, up, 60), Vector3(60, up, -14), Vector3(-60, up, -14), false, LIMEWASH)
	var oak := Color("8d6a4a")
	for i in 7:
		var z := -6.0 + 9.0 * i
		_face(oak.darkened(0.25), Vector3(-60, up - 1.0, z + 0.45), Vector3(60, up - 1.0, z + 0.45), Vector3(60, up - 1.0, z - 0.45), Vector3(-60, up - 1.0, z - 0.45), false, UNSHADED)
		_face(oak, Vector3(60, up - 1.0, z - 0.45), Vector3(-60, up - 1.0, z - 0.45), Vector3(-60, up, z - 0.45), Vector3(60, up, z - 0.45), false, UNSHADED)
		_face(oak, Vector3(-60, up - 1.0, z + 0.45), Vector3(60, up - 1.0, z + 0.45), Vector3(60, up, z + 0.45), Vector3(-60, up, z + 0.45), false, UNSHADED)


## The same turf and flag as the other Lincoln holes.
func _turf() -> void:
	var life: Node3D = _course.gadget("lincoln_life.gd").new()
	life._course = _course
	life._scale = 1.6
	add_child(life)
	life._dress_green.call_deferred()


## The desk along the front wall with the pulpit sticking out of it, and the rail round the floor.
func _pulpit() -> void:
	_block(Vector3(0, 3.8, BACK - 1.6), Vector3(32, 7.8, 3.2), 0.0, PALE, true, 1.6, 0.7)
	_block(Vector3(0, 7.7, BACK - 1.6), Vector3(32.4, 0.4, 3.8), 0.0, PALE.lightened(0.18))
	for part: Array in [[3.1, 13.0, 6.4], [3.6, 0.5, 13.0]]:
		Build.collision(_body, Build.cone_shape(part[0], part[1], part[0]), Vector3(0, part[2], BACK - 1.0))
	# Eight sides, with sunk panels, a moulding under the desk and a red cushion on it.
	for band: Array in [[3.1, 3.1, 0.0, 6.6, 1.0], [3.35, 3.35, 6.6, 7.1, 0.0], [3.1, 3.1, 7.1, 12.3, 1.0], [3.1, 3.6, 12.3, 12.8, 0.0], [3.6, 3.6, 12.8, 13.25, 0.0]]:
		for i in 8:
			var a := PI / 8.0 + PI / 4.0 * i
			var b := a + PI / 4.0
			var c := Vector3(0, 0, BACK - 1.0)
			var long: float = 2.0 * band[0] * sin(PI / 8.0)
			_face(PALE if band[4] > 0.0 else PALE.lightened(0.18), c + place(band[0], b, band[2]), c + place(band[0], a, band[2]), c + place(band[1], a, band[3]), c + place(band[1], b, band[3]),
				false, PAINTED, long * band[4], 0.0, 0.72 if band[2] == 0.0 else 1.0)
			if band[3] > 13.0:
				_face(PALE.lightened(0.18), c + place(3.6, b, 13.25), c + place(3.6, a, 13.25), c + Vector3(0, 13.25, 0), c + Vector3(0, 13.25, 0))
	_block(Vector3(0, 13.5, BACK + 1.3), Vector3(2.6, 0.5, 1.3), 0.0, Color("7c2a2c"), false)
	# The rail round the floor stands on a kerb, with three ways in.
	for i in 28:
		var angle := deg_to_rad(-91.0 + 6.5 * (i + 0.5))
		if absf(angle) < 0.2 or absf(absf(angle) - 1.15) < 0.17:
			continue
		_block(place(8.6, angle, 0.15), Vector3(1.05, 0.9, 0.5), angle, PALE, true, 0.0, 0.7)
		_block(place(8.6, angle, 2.7), Vector3(1.05, 0.25, 0.4), angle, PALE.lightened(0.18))
		# The posts stand too close together for a ball, so it's one wall from the kerb to the top.
		_solid(place(8.6, angle, 1.45), Vector3(1.05, 2.7, 0.36), angle)
		for part: float in [-0.028, 0.028]:
			_block(place(8.6, angle + part, 1.6), Vector3(0.14, 2.0, 0.14), angle, PALE, false)
