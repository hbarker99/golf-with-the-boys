extends Node3D
## The walk along the top of the castle wall: the road, the battlements on the town side, the
## timber kerb on the lawn side and the platform for the trebuchet. `open` is a list of
## [from, to] in metres along the walk where the kerb is missing. rampart_barrels.gd fills in
## `covers`, the barrels that hide a ball from the guards in rampart_guards.gd.
## `posts` is a list of [along, side], the buttresses that stop a ball from sliding all the way
## along the edge, since the walk bends: the lawn side is 1 and the town side -1.
## A ball that goes over the side is lost. `green` is [x, z, width], a square left out of the
## floor for the piece with the cup in it.
##
## Everything here goes by how far it is along the middle of the walk and across it, with
## the lawn side positive: see `spot`. Other gadgets use the same functions.

## The middle of the walk in the game's metres, from Cobb Hall to the Observatory Tower. The
## line and the heights are the real wall's, 1.6 times life size.
const POINTS: Array[Vector3] = [
	Vector3(-103.2, 33.9, -250), Vector3(-101.6, 33.2, -232), Vector3(-100.6, 32.2, -214),
	Vector3(-100.4, 31.2, -192), Vector3(-101.2, 30.2, -170), Vector3(-102.4, 29.2, -148),
	Vector3(-103.6, 28.6, -132), Vector3(-107.6, 29.3, -118), Vector3(-114.0, 32.2, -103),
	Vector3(-120.4, 35.2, -89), Vector3(-124.4, 36.2, -78), Vector3(-125.4, 36.2, -72),
	Vector3(-125.4, 36.2, -65), Vector3(-125.4, 36.2, -58.5)]
const HALF := 4.8
## How wide it gets for the platform, and between which two places along the walk.
const PLATFORM := 8.4
const WIDENS := [168.0, 180.0]
const DEEP := 3.0
const PARAPET := 1.5
const THICK := 1.3
const MERLON := Vector2(1.9, 1.5)
const EVERY := 3.4
const KERB := 1.0
## How far a buttress sticks out, and how long it is.
const POST := Vector2(0.7, 0.9)
const CHUNK := 12
const STONE := Color("cfa765")
const PAVING := Color("bd9a63")
const TIMBER := Color("8a623c")
const MOST_COVERS := 40
const WHY := "Over the wall. One stroke penalty."

## The stone, the paving and the timber, with the guards' light worked out on it, exactly as
## rampart_guards.gd does when it decides who has been seen.
const PAINT := """
shader_type spatial;
uniform vec4 lamps[4];
uniform float reach[4];
// Which side each guard stands on, and how far from the middle the dark strip below him starts.
uniform float side[4];
uniform float under = 3.2;
uniform float wide = 0.15;
uniform vec3 covers[40];
uniform float shade = 2.0;
uniform int cover_count = 0;
uniform vec3 glow : source_color = vec3(1.0, 0.72, 0.30);
varying vec3 world;
varying vec3 way;
varying float across;
void vertex() {
	across = UV.x;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 at = world.xz;
	vec3 n = abs(way);
	vec2 p = n.y > 0.6 ? world.xz : (n.x > n.z ? world.zy : world.xy);
	float row = floor(p.y / 1.1);
	vec2 f = fract(vec2(p.x / 1.9 + 0.5 * mod(row, 2.0), p.y / 1.1));
	vec2 blur = fwidth(p / vec2(1.9, 1.1)) * 1.2;
	float fine = 1.0 - clamp(max(blur.x, blur.y) * 2.0, 0.0, 1.0);
	float joint = max(1.0 - smoothstep(0.02, 0.02 + blur.x, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.03, 0.03 + blur.y, min(f.y, 1.0 - f.y)));
	ALBEDO = COLOR.rgb * (1.0 - 0.28 * joint * fine);
	ROUGHNESS = 0.92;
	float seen = 0.0;
	for (int i = 0; i < 4; i++) {
		if (reach[i] <= 0.0 || across * side[i] > under) { continue; }
		vec2 off = at - lamps[i].xz;
		float far = length(off);
		if (far > reach[i]) { continue; }
		vec2 beam = vec2(cos(lamps[i].w), sin(lamps[i].w));
		float apart = acos(clamp(dot(off / max(far, 0.01), beam), -1.0, 1.0));
		float lit = 1.0 - smoothstep(wide - 0.012, wide, apart);
		lit *= 1.0 - smoothstep(reach[i] - 0.25, reach[i], far);
		if (lit <= 0.0) { continue; }
		for (int k = 0; k < cover_count; k++) {
			vec2 to = covers[k].xy - lamps[i].xz;
			float along = dot(to, off / max(far, 0.01));
			if (along > 0.0 && along < far - 0.2 && far < along * shade && length(to - off / max(far, 0.01) * along) < covers[k].z && world.y < lamps[i].y) { lit = 0.0; }
		}
		seen = max(seen, lit * (1.15 - 0.4 * far / reach[i]));
	}
	EMISSION = ALBEDO * glow * seen * 1.9 + glow * seen * 0.10;
}
"""

static var _line := PackedVector3Array()
static var _shader: Shader

var paint: ShaderMaterial
## Each [x, z, radius], for the shadows.
var covers: Array[Vector3] = []

var _course: Course
var _open := []
var _gone := {}


## The middle of the walk, a point every metre.
static func line() -> PackedVector3Array:
	if _line.is_empty():
		var curve := Curve3D.new()
		for i in POINTS.size():
			var before := POINTS[maxi(i - 1, 0)]
			var after := POINTS[mini(i + 1, POINTS.size() - 1)]
			var way := (after - before) / 6.0
			curve.add_point(POINTS[i], -way, way)
		curve.bake_interval = 0.25
		var long := curve.get_baked_length()
		for i in int(long) + 1:
			_line.append(curve.sample_baked(float(i), true))
	return _line


static func length() -> float:
	return line().size() - 1.0


static func middle(along: float) -> Vector3:
	var all := line()
	var at := clampf(along, 0.0, all.size() - 1.001)
	return all[int(at)].lerp(all[int(at) + 1], at - int(at))


## Which way the walk goes there, flat.
static func ahead(along: float) -> Vector3:
	var way := middle(along + 1.0) - middle(along - 1.0)
	return Vector3(way.x, 0, way.z).normalized()


static func half(along: float) -> float:
	return lerpf(HALF, PLATFORM, smoothstep(WIDENS[0], WIDENS[1], along))


## A place on the walk: how far along, how far across, how high above it.
static func spot(along: float, across := 0.0, up := 0.0) -> Vector3:
	return middle(along) + ahead(along).cross(Vector3.UP) * across + Vector3.UP * up


## The other way round: [along, across, height above the walk].
static func where(at: Vector3) -> Vector3:
	var all := line()
	var best := 0
	var near := INF
	for i in all.size():
		var off := Vector2(at.x - all[i].x, at.z - all[i].z).length_squared()
		if off < near:
			near = off
			best = i
	var way := ahead(best)
	var off := at - all[best]
	var along := clampf(best + off.dot(way), 0.0, length())
	return Vector3(along, off.dot(way.cross(Vector3.UP)), at.y - middle(along).y)


func setup(piece: Piece) -> void:
	_course = piece.course
	_open = piece.data.get("open", [])
	if _shader == null or _shader.code != PAINT:
		_shader = Shader.new()
		_shader.code = PAINT
	paint = ShaderMaterial.new()
	paint.shader = _shader
	var long := int(length())
	var s := 0
	while s < long:
		var to := mini(s + CHUNK, long)
		# The foot of the wall, only to look at.
		_strip(s, to, func(a: float) -> Array: return [-half(a) - THICK, half(a) - 1.6, -17.0, -DEEP], STONE, false)
		_strip(s, to, func(a: float) -> Array: return [-half(a) - THICK, -half(a), -DEEP, PARAPET], STONE)
		s = to
	_floor(piece.data.get("green", []), float(long))
	_kerbs(float(long))
	var at := 1.2
	while at < long - 1.0:
		var top := spot(at, -half(at) - THICK / 2.0, PARAPET + MERLON.y / 2.0)
		_block(top, Vector3(THICK, MERLON.y, MERLON.x), ahead(at), STONE, -half(at) - THICK / 2.0)
		at += EVERY
	for post: Array in piece.data.get("posts", []):
		var side := float(post[1])
		var high := KERB if side > 0.0 else PARAPET
		var across := side * (half(post[0]) - POST.x / 2.0)
		_block(spot(post[0], across, high / 2.0 - 0.1), Vector3(POST.x, high + 0.1, POST.y), ahead(post[0]), TIMBER if side > 0.0 else STONE, across)
	# Behind the tee, and the end of the platform.
	_block(spot(0, 0, -0.75), Vector3(HALF * 2.0 + 2.6, 4.5, 1.2), ahead(0), STONE)
	_block(spot(long, 0, 1.5), Vector3(PLATFORM * 2.0 + 1.0, 7.0, 1.0), ahead(long), TIMBER)
	cover([])


## Where the barrels are now: each [x, z, radius].
func cover(all: Array[Vector3]) -> void:
	covers = all.slice(0, MOST_COVERS)
	var shown := PackedVector3Array(covers)
	shown.resize(MOST_COVERS)
	paint.set_shader_parameter("cover_count", covers.size())
	paint.set_shader_parameter("covers", shown)


func _floor(green: Array, long: float) -> void:
	var cuts := [0.0, long]
	var out := 0.0
	if green:
		out = float(green[2]) / 2.0
		cuts = [0.0, where(Vector3(green[0], 0, green[1] - out)).x, where(Vector3(green[0], 0, green[1] + out)).x, long]
	for i in cuts.size() - 1:
		var s: float = cuts[i]
		while s < cuts[i + 1] - 0.01:
			var to := minf(s + CHUNK, cuts[i + 1])
			if i == 1:
				_strip(s, to, func(a: float) -> Array: return [-half(a), -out, -DEEP, 0.0], PAVING)
				_strip(s, to, func(a: float) -> Array: return [out, half(a), -DEEP, 0.0], PAVING)
			else:
				_strip(s, to, func(a: float) -> Array: return [-half(a), half(a), -DEEP, 0.0], PAVING)
			s = to


func _kerbs(long: float) -> void:
	var from := 0.0
	var gaps := _open.duplicate()
	gaps.append([long, long])
	for gap: Array in gaps:
		while from < float(gap[0]) - 0.01:
			var to := minf(from + CHUNK, float(gap[0]))
			_strip(from, to, func(a: float) -> Array: return [half(a), half(a) + 0.5, -DEEP, KERB], TIMBER)
			from = to
		from = maxf(from, float(gap[1]))


## A length of wall or road with the same shape all the way. `shape` gives its left, right,
## bottom and top at a place along the walk.
func _strip(from: float, to: float, shape: Callable, color: Color, solid := true) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(color)
	tool.set_smooth_group(-1)
	var steps := maxi(1, ceili(to - from))
	var rings := []
	var sides := []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		var box: Array = shape.call(a)
		sides.append([box[0], box[1], box[1], box[0]])
		rings.append([spot(a, box[0], box[3]), spot(a, box[1], box[3]), spot(a, box[1], box[2]), spot(a, box[0], box[2])])
	var faces := PackedVector3Array()
	# How far across the walk each corner is, for the shader.
	var places := PackedFloat32Array()
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, across: Array) -> void:
		for k: int in [0, 1, 2, 0, 2, 3]:
			faces.append([a, b, c, d][k])
			places.append(across[k])
	for i in steps:
		for k in 4:
			var n := (k + 1) % 4
			quad.call(rings[i][k], rings[i + 1][k], rings[i + 1][n], rings[i][n],
				[sides[i][k], sides[i + 1][k], sides[i + 1][n], sides[i][n]])
	quad.call(rings[0][0], rings[0][1], rings[0][2], rings[0][3], sides[0])
	quad.call(rings[-1][3], rings[-1][2], rings[-1][1], rings[-1][0], [sides[-1][3], sides[-1][2], sides[-1][1], sides[-1][0]])
	for i in faces.size():
		tool.set_uv(Vector2(places[i], 0))
		tool.add_vertex(faces[i])
	tool.generate_normals()
	var body := StaticBody3D.new()
	add_child(body)
	Build.mesh(body, tool.commit(), Vector3.ZERO, paint)
	if solid:
		var hull := ConcavePolygonShape3D.new()
		hull.backface_collision = true
		hull.set_faces(faces)
		Build.collision(body, hull)


func _block(at: Vector3, size: Vector3, way: Vector3, color: Color, across := 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.y = atan2(way.x, way.z)
	add_child(body)
	Build.mesh(body, _painted(Build.box_mesh(size), color, across), Vector3.ZERO, paint)
	Build.collision(body, Build.box_shape(size))


## The same shape with a colour and a place across the walk, as the shader reads them off the mesh.
static func _painted(shape: PrimitiveMesh, color: Color, across: float) -> ArrayMesh:
	var parts := shape.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize(parts[Mesh.ARRAY_VERTEX].size())
	colors.fill(color)
	parts[Mesh.ARRAY_COLOR] = colors
	var places := PackedVector2Array()
	places.resize(colors.size())
	places.fill(Vector2(across, 0))
	parts[Mesh.ARRAY_TEX_UV] = places
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return made


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or not ball.visible:
			continue
		if ball.global_position.y > 34.0 or _course.clock - float(_gone.get(ball, -9.0)) < 1.0:
			continue
		if where(ball.global_position).z < -DEEP - 1.0:
			_gone[ball] = _course.clock
			_course.lost.emit(ball, WHY)
