extends Node3D
## Not a gadget: the road in the air of the boss hole. boss_show.gd puts it up. Four legs join
## five round corners, from the nave floor to the flag. Each leg belongs to one singer:
##   0 Alto       a gap, and his hymn book is the bridge over it
##   1 Tenor      a ramp, and he sings down it
##   2 Bass       no edges in the middle, and the moon swings across
##   3 Baritone   no edges at all, and he sings you off it, until all four carry you to the flag
## Places here are metres from the middle of the crossing: x east of the aisle, z back down the nave.

const NODES := [[0.0, 26.0, 0.03, 2.3], [8.5, 5.0, 1.2, 2.8], [8.5, -14.5, 4.2, 2.8], [-8.5, -14.5, 5.2, 2.8], [0.0, -3.0, 6.6, 3.4]]
const WIDE := [2.1, 2.1, 2.3, 1.6]
const GAP := [13.3, 18.0]
const BARE := [4.6, 12.4]
const KERB := 0.38
const KERB_HIGH := 0.4
const CUP := 0.7
const CUP_DEEP := 1.1
## How thick the part you can't see is, so that nothing gets through.
const THICK := 1.3
## How far under the road a ball is when the choir has it.
const CAUGHT := 1.7
const MOON := 2.6
const MOON_SWING := 5.6
const MOON_ROPE := 26.0
const BRIDGE := 1.85

class Leg:
	var i := 0
	var a: Vector3
	var b: Vector3
	var from_r := 0.0
	var to_r := 0.0
	var wide := 0.0
	var long := 0.0
	var way: Vector3
	var side: Vector3

	## How high the road is `s` metres along it. Level in the corners, and it eases into the slope.
	func high(s: float) -> float:
		var u := clampf((s - from_r) / (long - from_r - to_r), 0.0, 1.0)
		const EASE := 0.22
		var top := 1.0 / (1.0 - EASE)
		if u < EASE:
			u = top * u * u / (2.0 * EASE)
		elif u > 1.0 - EASE:
			u = 1.0 - top * (1.0 - u) * (1.0 - u) / (2.0 * EASE)
		else:
			u = top * (u - EASE / 2.0)
		return lerpf(a.y, b.y, u)

	func at(s: float, d := 0.0, up := 0.0) -> Vector3:
		return Vector3(a.x + way.x * s + side.x * d, high(s) + up, a.z + way.z * s + side.z * d)

	## How far along and how far to the right of the middle a place is.
	func where(p: Vector3) -> Vector2:
		var off := Vector3(p.x - a.x, 0, p.z - a.z)
		return Vector2(off.dot(way), off.dot(side))

var show_: Node3D
var legs: Array[Leg] = []
var turf: ShaderMaterial
var stone: ShaderMaterial
var kerb: ShaderMaterial
var ember: ShaderMaterial
var moon: MeshInstance3D
var rope: MeshInstance3D
## Legs before this one have gone.
var gone := 0

## For each leg: {"shown", "late", "spin", "body": which one to switch off}
var _chunks: Array[Array] = []
var _corners: Array[Node3D] = []
var _bodies: Array[StaticBody3D] = []
var _node_bodies: Array[StaticBody3D] = []
var _gates: Array[Node3D] = []
var _gate_bodies: Array[StaticBody3D] = []
var _bridge: StaticBody3D
var _gone_at := [0.0, 0.0, 0.0, 0.0]
var _flag: Node3D
var _solid := false
var _caught := {}
var _thrown := {}
## How long each ball has been off the road.
var _out := {}


func setup(from: Node3D) -> void:
	show_ = from
	for i in 4:
		var leg := Leg.new()
		leg.i = i
		leg.a = Vector3(NODES[i][0], NODES[i][2], NODES[i][1])
		leg.b = Vector3(NODES[i + 1][0], NODES[i + 1][2], NODES[i + 1][1])
		leg.from_r = NODES[i][3]
		leg.to_r = NODES[i + 1][3]
		leg.wide = WIDE[i]
		var flat := Vector3(leg.b.x - leg.a.x, 0, leg.b.z - leg.a.z)
		leg.long = flat.length()
		leg.way = flat / leg.long
		leg.side = leg.way.cross(Vector3.UP)
		legs.append(leg)


## Where a leg comes out of its first corner and goes into its next, so that the two just overlap.
func ends(leg: Leg) -> Vector2:
	return Vector2(sqrt(leg.from_r ** 2 - leg.wide ** 2) - 0.12, leg.long - sqrt(leg.to_r ** 2 - leg.wide ** 2) + 0.12)


func corner(k: int) -> Vector3:
	return Vector3(NODES[k][0], NODES[k][2], NODES[k][1])


func build() -> void:
	for leg in legs:
		_make_leg(leg)
	for k in 5:
		_make_corner(k)
	_make_flag()
	moon = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 56
	ball.rings = 28
	moon.mesh = ball
	moon.material_override = show_.look.moon_paint()
	add_child(moon)
	rope = Build.mesh(self, Build.cylinder_mesh(0.06, 1.0), Vector3.ZERO, show_.look.stone_paint(Color("5a4a30")))
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_solid(false)


# Shapes ----------------------------------------------------------------------

## A box between two cross-sections of a leg, `from` and `to` metres along it and `left` to `right`
## across, from `low` to `high` above the road.
func _bar(tool: SurfaceTool, leg: Leg, from: float, to: float, left: float, right: float, low: float, high: float, top := true) -> void:
	var p: Array[Vector3] = []
	for s: float in [from, to]:
		for d: float in [left, right]:
			for up: float in [low, high]:
				p.append(leg.at(s, d, up))
	# p: near left low, near left high, near right low, near right high, then the far four.
	var faces := [[0, 1, 5, 4], [3, 2, 6, 7], [2, 0, 4, 6], [1, 0, 2, 3], [4, 5, 7, 6]]
	if top:
		faces.append([1, 3, 7, 5])
	for face: Array in faces:
		quad(tool, p[face[0]], p[face[3]], p[face[2]], p[face[1]])


static func quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	# Godot shows the side from which the corners go round clockwise.
	var normal := (c - a).cross(b - a).normalized()
	for corner_: Vector3 in [a, b, c, a, c, d]:
		tool.set_normal(normal)
		tool.add_vertex(corner_)


## The game makes a mesh see-through when it's in front of a ball, and then the lamps no longer
## light it. It leaves these alone.
func _whole(shape: Mesh) -> MultiMeshInstance3D:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.mesh = shape
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	var made := MultiMeshInstance3D.new()
	made.multimesh = one
	return made


func _hull(body: Node3D, points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(body, shape)


func _body() -> StaticBody3D:
	var made := StaticBody3D.new()
	add_child(made)
	return made


func _has_kerb(leg: Leg, s: float) -> bool:
	if leg.i == 0:
		return s < GAP[0] or s > GAP[1]
	if leg.i == 2:
		return s < BARE[0] or s > BARE[1]
	return leg.i == 1


func _make_leg(leg: Leg) -> void:
	var body := _body()
	_bodies.append(body)
	var all: Array = []
	var end := ends(leg)
	var spans := [[end.x, end.y]]
	if leg.i == 0:
		spans = [[end.x, GAP[0]], [GAP[1], end.y]]
		_bridge = _body()
		_skin(_bridge, leg, GAP[0] - 0.3, GAP[1] + 0.3, BRIDGE, 0.0)
	var dice := RandomNumberGenerator.new()
	dice.seed = 40 + leg.i
	for span: Array in spans:
		_skin(body, leg, span[0], span[1], leg.wide, 0.0)
		var cuts: Array[float] = [span[0]]
		for each: float in BARE if leg.i == 2 else []:
			cuts.append(each)
		cuts.append(span[1])
		for c in cuts.size() - 1:
			var many := maxi(1, roundi((cuts[c + 1] - cuts[c]) / 2.1))
			for n in many:
				var from := lerpf(cuts[c], cuts[c + 1], n / float(many))
				var to := lerpf(cuts[c], cuts[c + 1], (n + 1) / float(many))
				var middle := leg.at((from + to) / 2.0)
				var shape := _chunk(leg, from, to, middle)
				var shown := _whole(shape)
				shown.position = middle
				add_child(shown)
				all.append({"shown": shown, "home": middle, "late": (from + to) / 2.0 / leg.long, "spin": dice.randf_range(-1.0, 1.0)})
		_kerbs(body, leg, span[0], span[1])
	_chunks.append(all)


## One length of road to look at, about its own middle: grass, stone underneath, and kerbs in pieces.
func _chunk(leg: Leg, from: float, to: float, middle: Vector3) -> ArrayMesh:
	var grass := SurfaceTool.new()
	var rock := SurfaceTool.new()
	var edge := SurfaceTool.new()
	var hot := SurfaceTool.new()
	for tool: SurfaceTool in [grass, rock, edge, hot]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := leg.wide
	var parts := 3
	for n in parts:
		var a := lerpf(from, to, n / float(parts))
		var b := lerpf(from, to, (n + 1) / float(parts))
		quad(grass, leg.at(a, -w), leg.at(b, -w), leg.at(b, w), leg.at(a, w))
		_bar(rock, leg, a, b, -w - KERB * 0.9, w + KERB * 0.9, -0.85, -0.02)
		_bar(rock, leg, a, b, -w * 0.62, w * 0.62, -1.35, -0.85)
		if not _has_kerb(leg, (a + b) / 2.0):
			# With nothing to stop you, the edge at least shows where it is.
			for side: float in [-1.0, 1.0]:
				_bar(hot, leg, a, b, side * w - 0.05, side * w + 0.05, -0.12, 0.012)
	if leg.i == 0:
		# And so do the ends that the book has to reach.
		for each: float in GAP:
			if absf(each - from) < 0.01 or absf(each - to) < 0.01:
				_bar(hot, leg, each - 0.06, each + 0.06, -w, w, -0.12, 0.012)
	var stones := maxi(1, roundi((to - from) / 1.05))
	for n in stones:
		var a := lerpf(from, to, n / float(stones)) + 0.02
		var b := lerpf(from, to, (n + 1) / float(stones)) - 0.02
		if not _has_kerb(leg, (a + b) / 2.0):
			continue
		for side: float in [-1.0, 1.0]:
			if _crossed(leg, (a + b) / 2.0, side):
				continue
			var inner := side * w
			var outer := side * (w + KERB)
			_bar(edge, leg, a, b, minf(inner, outer), maxf(inner, outer), -0.1, KERB_HIGH)
	var made := ArrayMesh.new()
	for pair: Array in [[grass, turf], [rock, stone], [edge, kerb], [hot, ember]]:
		var arrays: Array = pair[0].commit_to_arrays()
		if arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_VERTEX].is_empty():
			continue
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			points[i] -= middle
		arrays[Mesh.ARRAY_VERTEX] = points
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(made.get_surface_count() - 1, pair[1])
	return made


## What the ball rolls on: a smooth sheet, and thick slabs just under it.
func _skin(body: Node3D, leg: Leg, from: float, to: float, wide: float, up: float) -> void:
	var faces := PackedVector3Array()
	var many := maxi(1, ceili((to - from) / 0.6))
	for n in many:
		var a := lerpf(from, to, n / float(many))
		var b := lerpf(from, to, (n + 1) / float(many))
		var p := [leg.at(a, -wide, up), leg.at(b, -wide, up), leg.at(b, wide, up), leg.at(a, wide, up)]
		faces.append_array([p[0], p[1], p[2], p[0], p[2], p[3]])
		_hull(body, [p[0] + Vector3.DOWN * 0.03, p[1] + Vector3.DOWN * 0.03, p[2] + Vector3.DOWN * 0.03, p[3] + Vector3.DOWN * 0.03,
			p[0] + Vector3.DOWN * THICK, p[1] + Vector3.DOWN * THICK, p[2] + Vector3.DOWN * THICK, p[3] + Vector3.DOWN * THICK])
	_sheet(body, faces)


func _sheet(body: Node3D, faces: PackedVector3Array) -> void:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	Build.collision(body, shape)


func _kerbs(body: Node3D, leg: Leg, from: float, to: float) -> void:
	var many := maxi(1, ceili((to - from) / 0.6))
	for n in many:
		var a := lerpf(from, to, n / float(many))
		var b := lerpf(from, to, (n + 1) / float(many))
		if not _has_kerb(leg, (a + b) / 2.0):
			continue
		for side: float in [-1.0, 1.0]:
			if _crossed(leg, (a + b) / 2.0, side):
				continue
			var points := PackedVector3Array()
			for s: float in [a, b]:
				for d: float in [side * leg.wide, side * (leg.wide + KERB + 0.25)]:
					points.append(leg.at(s, d, -0.6))
					points.append(leg.at(s, d, KERB_HIGH))
			_hull(body, points)


## Whether some other leg's road runs here, so that a kerb would be across it.
func _crossed(leg: Leg, s: float, side: float) -> bool:
	var p := leg.at(s, side * (leg.wide + KERB / 2.0))
	for other in legs:
		var on := other.where(p)
		if other != leg and on.x > 0.0 and on.x < other.long and absf(on.y) < other.wide + KERB / 2.0:
			return true
	return false


## The leg that meets corner `k` at this angle, or -1. Where two do, it's the one that goes on.
func _way_out(k: int, angle: float) -> int:
	var n: Array = NODES[k]
	var p := Vector3(n[0] + cos(angle) * (n[3] + 0.1), 0, n[1] + sin(angle) * (n[3] + 0.1))
	for i: int in [k, k - 1]:
		if i < 0 or i > 3:
			continue
		var leg := legs[i]
		var on := leg.where(p)
		if on.x > 0.0 and on.x < leg.long and absf(on.y) < leg.wide + 0.02:
			return leg.i
	return -1


func _make_corner(k: int) -> void:
	var n: Array = NODES[k]
	var r: float = n[3]
	var last := k == 4
	var body := _body()
	_node_bodies.append(body)
	var home := Node3D.new()
	home.position = corner(k)
	add_child(home)
	_corners.append(home)
	const STEPS := 72
	var grass := SurfaceTool.new()
	var rock := SurfaceTool.new()
	var edge := SurfaceTool.new()
	var gate := SurfaceTool.new()
	for tool: SurfaceTool in [grass, rock, edge, gate]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var inner := CUP if last else 0.0
	var gate_body: StaticBody3D = null
	if k > 0 and not last:
		gate_body = _body()
	# The kerbs stop exactly where a road's own begin, so that no corner sticks out for a ball to catch.
	var angles: Array[float] = []
	for i in STEPS + 1:
		angles.append(TAU * i / STEPS)
	for leg in legs:
		if leg.i == k or leg.i == k - 1:
			var way := leg.way if leg.i == k else -leg.way
			for side: float in [-1.0, 1.0]:
				angles.append(fposmod(atan2(way.z, way.x) + side * asin(leg.wide / r), TAU))
	angles.sort()
	for i in angles.size() - 1:
		var a := angles[i]
		var b := angles[i + 1]
		if b - a < 0.0005:
			continue
		var ring := func(q: float, up: float, angle: float) -> Vector3: return Vector3(cos(angle) * q, up, sin(angle) * q)
		quad(grass, ring.call(inner, 0.004, a), ring.call(r, 0.004, a), ring.call(r, 0.004, b), ring.call(inner, 0.004, b))
		var top := [ring.call(inner, 0.0, a), ring.call(r, 0.0, a), ring.call(r, 0.0, b), ring.call(inner, 0.0, b)]
		for p: Vector3 in [top[0], top[1], top[2], top[0], top[2], top[3]]:
			faces.append(p + home.position)
		quad(rock, ring.call(r + KERB, -0.03, a), ring.call(r + KERB, -0.7, a), ring.call(r + KERB, -0.7, b), ring.call(r + KERB, -0.03, b))
		quad(rock, ring.call(r + KERB, -0.7, a), ring.call(r * 0.62, -2.0, a), ring.call(r * 0.62, -2.0, b), ring.call(r + KERB, -0.7, b))
		quad(rock, ring.call(inner, -0.03, a), ring.call(r + KERB, -0.03, a), ring.call(r + KERB, -0.03, b), ring.call(inner, -0.03, b))
		if k > 0:
			# The pillar it stands on, down into the fire.
			quad(rock, ring.call(r * 0.42, -2.0, a), ring.call(r * 0.42, -34.0, a), ring.call(r * 0.42, -34.0, b), ring.call(r * 0.42, -2.0, b))
			quad(rock, ring.call(r * 0.62, -2.0, a), ring.call(r * 0.42, -3.2, a), ring.call(r * 0.42, -3.2, b), ring.call(r * 0.62, -2.0, b))
		if last:
			quad(rock, ring.call(CUP, 0.0, b), ring.call(CUP, -CUP_DEEP, b), ring.call(CUP, -CUP_DEEP, a), ring.call(CUP, 0.0, a))
		# Kerbs, but not where a road comes in or goes out.
		var out := _way_out(k, (a + b) / 2.0)
		var tool := edge
		var holder: StaticBody3D = body
		if out >= 0:
			if out == k or gate_body == null:
				continue
			# It shuts behind you once the road you came by has gone.
			tool = gate
			holder = gate_body
		var gap := 0.012 if i % 3 == 0 else 0.0
		var p: Array[Vector3] = [ring.call(r, -0.1, a + gap), ring.call(r, KERB_HIGH, a + gap), ring.call(r + KERB, -0.1, a + gap), ring.call(r + KERB, KERB_HIGH, a + gap),
			ring.call(r, -0.1, b), ring.call(r, KERB_HIGH, b), ring.call(r + KERB, -0.1, b), ring.call(r + KERB, KERB_HIGH, b)]
		quad(tool, p[1], p[3], p[7], p[5])
		quad(tool, p[0], p[1], p[5], p[4])
		quad(tool, p[3], p[2], p[6], p[7])
		quad(tool, p[1], p[0], p[2], p[3])
		quad(tool, p[4], p[5], p[7], p[6])
		var points := PackedVector3Array()
		for each: float in [a, b]:
			for q: float in [r, r + KERB + 0.25]:
				points.append(ring.call(q, -0.6, each) + home.position)
				points.append(ring.call(q, KERB_HIGH, each) + home.position)
		_hull(holder, points)
	_sheet(body, faces)
	if last:
		for i in 18:
			var points := PackedVector3Array()
			for each: float in [TAU * i / 18.0, TAU * (i + 1) / 18.0]:
				for q: float in [CUP + 0.01, r]:
					for up: float in [-0.03, -THICK]:
						points.append(Vector3(cos(each) * q, up, sin(each) * q) + home.position)
			_hull(body, points)
		Build.collision(body, Build.cone_shape(CUP + 0.2, 0.5, CUP + 0.2), home.position + Vector3.DOWN * (CUP_DEEP + 0.25))
		var sensor := CylinderShape3D.new()
		sensor.radius = CUP - 0.1
		sensor.height = 0.3
		var area := Build.area(self, home.position + Vector3(0, -0.95, 0), sensor)
		area.body_entered.connect(func(what: Node3D) -> void:
			if what is Ball and _solid:
				show_.course.ball_holed.emit(what))
	else:
		Build.collision(body, Build.cone_shape(r, THICK, r), home.position + Vector3.DOWN * (THICK / 2.0 + 0.03))
	var made := ArrayMesh.new()
	for pair: Array in [[grass, turf], [rock, stone], [edge, kerb]]:
		pair[0].commit(made)
		made.surface_set_material(made.get_surface_count() - 1, pair[1])
	home.add_child(_whole(made))
	if gate_body:
		var bar := _whole(gate.commit())
		bar.material_override = kerb
		home.add_child(bar)
		_gates.append(bar)
		_gate_bodies.append(gate_body)


func _make_flag() -> void:
	_flag = Node3D.new()
	_corners[4].add_child(_flag)
	Build.mesh(_flag, Build.cylinder_mesh(CUP - 0.01, 0.02), Vector3.DOWN * (CUP_DEEP - 0.02), show_.look.stone_paint(Color("0c0a0c")))
	Build.mesh(_flag, Build.cylinder_mesh(0.045, 5.2), Vector3(0, 1.6, 0), show_.look.stone_paint(Color("f4f1e6"), 0.35)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloth := PlaneMesh.new()
	cloth.orientation = PlaneMesh.FACE_Z
	cloth.size = Vector2(2.0, 1.2)
	cloth.subdivide_width = 14
	cloth.center_offset = Vector3(1.03, 3.55, 0)
	Build.mesh(_flag, cloth, Vector3.ZERO, show_.look.flag_paint())


# What it does ----------------------------------------------------------------

func set_solid(on: bool) -> void:
	_solid = on
	gone = 0
	_caught.clear()
	_thrown.clear()
	for body: StaticBody3D in _bodies + _node_bodies:
		_switch(body, on)
	_switch(_bridge, false)
	for body in _gate_bodies:
		_switch(body, false)


## Off means that nothing touches it. The shapes stay, so it costs nothing to switch.
func _switch(body: StaticBody3D, on: bool) -> void:
	body.collision_layer = Build.SOLID if on else 0
	body.collision_mask = Build.SOLID if on else 0


func cups() -> Array[Vector3]:
	var all: Array[Vector3] = []
	if _solid:
		all.append(to_global(corner(4)))
	return all


## The part of the road that's nearest to a place: which leg, and how far inside its edge that is.
func nearest(p: Vector3) -> Dictionary:
	var best := {"in": -INF, "high": 0.0, "leg": 0, "node": -1, "s": 0.0}
	for k in 5:
		var n: Array = NODES[k]
		var inside: float = n[3] - Vector2(p.x - n[0], p.z - n[1]).length()
		if inside > best.in:
			best = {"in": inside, "high": n[2], "leg": mini(k, 3), "node": k, "s": 0.0}
	for leg in legs:
		var on := leg.where(p)
		# From where the road itself begins. A corner is round, so beside the middle it ends sooner.
		var end := ends(leg)
		if on.x < end.x or on.x > end.y:
			continue
		var inside := leg.wide - absf(on.y)
		if inside > best.in:
			best = {"in": inside, "high": leg.high(on.x), "leg": leg.i, "node": -1, "s": on.x}
	return best


func on_book(p: Vector3) -> bool:
	var on := legs[0].where(p)
	return on.x > GAP[0] - 0.1 and on.x < GAP[1] + 0.1 and absf(on.y) < legs[0].wide + KERB


func bridge_down() -> bool:
	return _bridge.collision_layer != 0


## Where the moon is at a moment of the singers' round, and how fast it's going.
func moon_at(round_: float, phrase: float) -> Vector4:
	var a := round_ * PI / phrase
	var z := MOON_SWING * sin(a)
	return Vector4(0, 4.72 + MOON + 0.1 + MOON_ROPE - sqrt(MOON_ROPE * MOON_ROPE - z * z), -14.5 + z, MOON_SWING * cos(a) * PI / phrase)


## Once a step while people are playing. `singing` says how loud each of them is, from 0 to 1.
func push_balls(delta: float, singing: Array[float], all_four: float, round_: float, phrase: float) -> void:
	var down: bool = show_.book_down(round_) > 0.8 and gone == 0
	if down != bridge_down():
		_switch(_bridge, down)
	var moon_now := moon_at(round_, phrase)
	var reached := 9
	var anyone := false
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.collision_layer == 0:
			continue
		var p := to_local(ball.global_position)
		var on := nearest(p)
		if p.z < 15.7 and p.y < float(on.high) - CAUGHT:
			anyone = true
			reached = mini(reached, gone)
			if show_.course.clock - float(_caught.get(ball, -9.0)) > 0.5:
				_caught[ball] = show_.course.clock
				show_.caught(ball, p)
			continue
		anyone = true
		var out: bool = on.in < 0.0 if ball.settled else on.in < -KERB - 0.1
		if out:
			# Over the edge counts for nothing, wherever it is. It has a moment to drop or bounce back first.
			reached = mini(reached, gone)
			_out[ball] = float(_out.get(ball, 0.0)) + delta * (3.0 if ball.settled or ball.grounded else 0.3)
			if _out[ball] > 1.0:
				_out.erase(ball)
				show_.strayed(ball)
			continue
		_out.erase(ball)
		if ball.settled:
			show_.rested(ball, on)
			reached = mini(reached, int(on.node) if on.node >= 0 else int(on.leg))
		else:
			reached = mini(reached, gone)
		if on.in < -0.3 or p.y > float(on.high) + 1.2:
			continue
		var push := Vector3.ZERO
		if on.node < 0 and on.leg == 1 and on.s > 3.2:
			push = -legs[1].way * 9.0 * singing[1]
		if on.node == 4 or on.node < 0 and on.leg == 3:
			var home := corner(4) - p
			home.y = 0.0
			if all_four > 0.0 and home.length() > 0.4:
				push = home.normalized() * 6.5 * all_four
			elif on.node < 0 and on.s > 2.8 and not ball.settled:
				push = show_.facing(3) * 4.0 * singing[3]
		if push != Vector3.ZERO and (not ball.settled or push.length() > ball.RESTING_GRIP):
			ball.linear_velocity += push * delta
		var off := p - Vector3(moon_now.x, moon_now.y, moon_now.z)
		if off.length() < MOON + ball.RADIUS + 0.08 and show_.course.clock - float(_thrown.get(ball, -9.0)) > 0.5:
			_thrown[ball] = show_.course.clock
			off.y = 0.0
			ball.unsettle()
			ball.linear_velocity = off.normalized() * (8.0 + absf(moon_now.w) * 0.6) + Vector3.UP
			show_.course.announce(show_, &"bonk", [ball.global_position])
	if anyone and mini(reached, 3) > gone:
		show_.course.announce(self, &"crumble", [mini(reached, 3)])
	elif reached < gone:
		# Someone was put back further than that after all, so they need it.
		show_.course.announce(self, &"mend", [reached])


## Everyone is past these legs, so they drop into the fire.
func crumble(before: int) -> void:
	while gone < before:
		_gone_at[gone] = show_.course.clock
		_switch(_bodies[gone], false)
		_switch(_gate_bodies[gone], true)
		gone += 1
	_switch(_bridge, false)
	show_.crumbled(before)


func mend(to: int) -> void:
	while gone > to:
		gone -= 1
		_gone_at[gone] = 0.0
		_switch(_bodies[gone], true)
		_switch(_gate_bodies[gone], false)


## Puts every stone where it is `t` seconds into the show. `down` is how much of it has sunk at the end.
func draw(t: float, roads: Array, all_up: float, down: float) -> void:
	for k in 4:
		var starts: float = roads[k]
		var u := t - starts
		var falling: float = show_.course.clock - _gone_at[k] - 0.35 if k < gone else -1.0
		for each: Dictionary in _chunks[k]:
			var shown: Node3D = each.shown
			var v: float = u - each.late * 2.3
			var there := 0.0 if v < 0.0 else 1.0 if v > 3.0 else 1.0 - exp(-v * 3.4) * cos(v * 4.4)
			there *= 1.0 - smoothstep(each.late * 0.4, 0.6 + each.late * 0.4, down)
			var drop: float = (1.0 - there) * 19.0
			var turn: float = (1.0 - there) * each.spin * 1.2
			if falling > 0.0:
				var w := maxf(0.0, falling - each.late * 1.5)
				drop += 9.0 * w * w + (0.0 if w > 0.0 else 0.05 * sin(t * 50.0 + each.late * 30.0))
				turn += each.spin * w * 1.6
				there *= float(w < 1.9)
			shown.visible = there > 0.02
			shown.position = each.home + Vector3.DOWN * drop
			shown.rotation.z = turn
	for k in 5:
		var starts: float = all_up + 0.2 if k == 4 else roads[maxi(0, k - 1)] + (-0.4 if k == 0 else 2.0)
		if k == 3:
			starts = all_up - 0.4
		var u := t - starts
		var there := 0.0 if u < 0.0 else 1.0 if u > 4.0 else 1.0 - exp(-u * 1.8) * cos(u * 2.6)
		there *= 1.0 - down
		var home := corner(k)
		if k == 4:
			# The flag's own bit of floor stays where it was, until it goes up.
			_corners[k].visible = true
			home.y = lerpf(0.02, home.y, there)
		elif k == 0:
			_corners[k].visible = there > 0.02
			home.y -= (1.0 - there) * 0.6
		else:
			_corners[k].visible = there > 0.02
			home.y -= (1.0 - there) * 24.0
		_corners[k].position = home
	for k in 3:
		var u: float = show_.course.clock - _gone_at[k] - 0.35 if k < gone else -1.0
		_gates[k].visible = u > 0.0
		_gates[k].position.y = -0.6 * (1.0 - smoothstep(0.0, 0.5, u))
	rope.visible = moon.visible and moon.scale.x < 2.7
	if rope.visible:
		var top := Vector3(0, 4.72 + MOON + MOON_ROPE, -14.5)
		var off := top - moon.position
		rope.transform = Transform3D(Basis(Quaternion(Vector3.UP, off.normalized())).scaled_local(Vector3(1, off.length(), 1)), moon.position + off / 2.0)
