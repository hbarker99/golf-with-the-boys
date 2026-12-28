extends Planet
## A road that holds balls down on it, wherever it goes: up walls, upside down, round a
## wheel. Everywhere near it, up is the way the closest bit of floor faces, also where the
## road twists and its edges slope. A ball near the floor is turned along with the road, so
## that it rolls through a twist or over a hump as if the road were flat, at any speed.
##
## `path` is a list of `[x, y, z, up x, up y, up z]` along the middle, under a metre or so
## apart. `width` is the floor and `wall` how high the sides are. `gaps` are openings in a
## side: `[from, to, side]`, in metres along, with side 1 for the right and -1 for the left.
## `lip` is how far the tops of the sides reach in over the road, to keep balls in.
## `closed` joins the end to the start. `cup` is `[along, across]` in metres. With `middle`,
## `[x, y, z]`, it is a spinning wheel round the x axis instead, that pulls everything
## outwards, and less the nearer it is to the middle. `holes` are `[from, to, left, right]`:
## no floor there. `floor_kind` and `side_kind` are what the clay look makes them of: "deck"
## or "track", and "hull" or "rock".

const THICK := 0.7
const FLOOR := 0.5
## Where the road twists, floor and sides are made of strips this wide. A wide twisted piece
## has a ridge from corner to corner, and a row of those throws balls into the air.
const PLANK := 0.25
## A ball lower than this over the floor turns with the road, and from there up to twice as
## high less and less. A ball that was really knocked into the air flies as usual.
const HOLD := 1.5
## A ball this close to the floor counts as rolling.
const SKIM := 0.1
## The part of its speed that a rolling ball loses every second, besides roll resistance. It
## is what the fading of its spin comes to on a flat course.
const FADE := 0.086
## The joins never change its speed by more than this in one step.
const PUSH := 1.0

var _path: Array[Transform3D] = []
var _along: Array[float] = []
var _closed := false
var _wide := 8.0
var _wall := 1.2
var _lip := 0.0
var _middle := Vector3.INF
var _ring := 1.0
var _cup_at := Transform3D()
var _has_cup := false
var _holes: Array = []
var _gaps: Array = []
var _floor_kind := ""
var _side_kind := ""
var _asked := Vector3.INF
var _found := Transform3D()
## How fast each ball was going when this road last let go of it.
var _sent := {}


func setup(piece: Piece) -> void:
	course = piece.course
	top_level = true
	pull = piece.number("pull", 12.0)
	_wide = piece.number("width", 8.0)
	_wall = piece.number("wall", 1.2)
	_lip = piece.number("lip", 0.0)
	_closed = bool(piece.data.get("closed", false))
	_gaps = piece.data.get("gaps", [])
	_holes = piece.data.get("holes", [])
	_floor_kind = str(piece.data.get("floor_kind", ""))
	_side_kind = str(piece.data.get("side_kind", ""))
	_read(piece.data.get("path", []))
	if piece.data.has("middle"):
		_middle = Piece.to_vector(piece.data.middle, Vector3.ZERO)
		_ring = _path[0].origin.distance_to(_middle)
	if _path.size() < 2:
		return
	var look := Build.grid_material(piece.color("b98f68"), true)
	var sides := Build.material(Color(str(piece.data.get("side_color", "6d5a72"))))
	_floor(look)
	for side: float in [-1.0, 1.0]:
		_side(side, sides)
	if piece.data.has("cup"):
		_dig(float(piece.data.cup[0]), float(piece.data.cup[1]))


func _read(points: Array) -> void:
	var places: Array[Vector3] = []
	for point: Array in points:
		places.append(Vector3(point[0], point[1], point[2]))
	var far := 0.0
	for i in places.size():
		var before := places[i - 1] if i > 0 or _closed else places[i]
		var after := places[(i + 1) % places.size()] if i < places.size() - 1 or _closed else places[i]
		var above := Vector3(points[i][3], points[i][4], points[i][5]).normalized()
		_path.append(Transform3D(Basis.looking_at(after - before, above), places[i]))
		if i > 0:
			far += places[i].distance_to(places[i - 1])
		_along.append(far)


# --- Building it ----------------------------------------------------------

func _count() -> int:
	return _path.size() if _closed else _path.size() - 1


## A box that follows the road, from `left` to `right` and `low` to `high`, for some of it.
func _strip(from: int, to: int, left: float, right: float, low: float, high: float, look: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var corners := [Vector2(left, high), Vector2(right, high), Vector2(right, low), Vector2(left, low)]
	for i in range(from, to):
		var here := _path[i % _path.size()]
		var next := _path[(i + 1) % _path.size()]
		for c in 4:
			var a: Vector2 = corners[c]
			var b: Vector2 = corners[(c + 1) % 4]
			var level := absf(a.y - b.y) < 0.001
			tool.set_uv2(Vector2(0.0 if level else 1.0, 0))
			var near := _length(i)
			var far := near + here.origin.distance_to(next.origin)
			var planks := 1
			if here.basis.x.angle_to(next.basis.x) > 0.01:
				planks = maxi(1, ceili(a.distance_to(b) / PLANK))
			for k in planks:
				var c1 := a.lerp(b, float(k) / planks)
				var c2 := a.lerp(b, float(k + 1) / planks)
				var one := here * Vector3(c1.x, c1.y, 0)
				var two := here * Vector3(c2.x, c2.y, 0)
				var three := next * Vector3(c2.x, c2.y, 0)
				var four := next * Vector3(c1.x, c1.y, 0)
				var from_to := Vector2(c1.x, c2.x) if level else Vector2(c1.y, c2.y)
				var marks := {one: Vector2(near, from_to.x), two: Vector2(near, from_to.y), three: Vector2(far, from_to.y), four: Vector2(far, from_to.x)}
				for corner: Vector3 in [one, four, three, one, three, two]:
					tool.set_uv(marks[corner])
					tool.add_vertex(corner)
	for end: int in [from, to]:
		var at := _path[end % _path.size()]
		var face: Array[Vector3] = []
		for corner: Vector2 in corners:
			face.append(at * Vector3(corner.x, corner.y, 0))
		var order := [0, 1, 2, 0, 2, 3] if end == from else [0, 2, 1, 0, 3, 2]
		tool.set_uv2(Vector2.ZERO)
		for n: int in order:
			tool.set_uv(Vector2(_length(end), corners[n].x))
			tool.add_vertex(face[n])
	tool.generate_normals()
	var mesh := tool.commit()
	if high <= 0.0:
		_show_floor(mesh, look)
	else:
		_mark(Build.mesh(self, mesh, Vector3.ZERO, look), _side_kind)
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	Build.collision(self, shape)


## The floor must never turn see-through, as what hides the ball from the camera does.
## Only ordinary meshes do that.
func _show_floor(mesh: Mesh, look: Material) -> void:
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.mesh = mesh
	one.instance_count = 1
	one.set_instance_transform(0, Transform3D.IDENTITY)
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = one
	shown.material_override = look
	_mark(shown, _floor_kind)
	add_child(shown)


func _mark(what: Node, kind: String) -> void:
	if not kind.is_empty():
		what.set_meta("clay_kind", kind)


func _floor(look: Material) -> void:
	var full := _wide / 2.0
	var start := 0
	# In lengths, so that the holes can be left out.
	var ends: Array[int] = []
	for hole: Array in _holes:
		ends.append(_index(hole[0]))
		ends.append(_index(hole[1]))
	ends.append(_count())
	ends.sort()
	for end in ends:
		if end <= start:
			continue
		var middle := (_length(start) + _length(end)) / 2.0
		var spans := [[-full, full]]
		for hole: Array in _holes:
			if middle > hole[0] and middle < hole[1]:
				var left: Array = []
				for span: Array in spans:
					if hole[2] > span[0]:
						left.append([span[0], minf(hole[2], span[1])])
					if hole[3] < span[1]:
						left.append([maxf(hole[3], span[0]), span[1]])
				spans = left
		for span: Array in spans:
			if span[1] - span[0] > 0.05:
				_strip(start, end, span[0], span[1], -FLOOR, 0.0, look)
		start = end


func _length(i: int) -> float:
	return _along[mini(i, _along.size() - 1)]


func _side(side: float, look: Material) -> void:
	var near := side * _wide / 2.0
	var start := 0
	var open: Array = _gaps.filter(func(gap: Array) -> bool: return float(gap[2]) == side)
	open.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	open.append([INF, INF, side])
	for gap: Array in open:
		var end := _index(gap[0])
		if end > start:
			var far := near + side * THICK
			_strip(start, end, minf(near, far), maxf(near, far), -FLOOR, _wall, look)
			if _lip > 0.0:
				var tip := near - side * _lip
				_strip(start, end, minf(far, tip), maxf(far, tip), _wall, _wall + 0.35, look)
		start = _index(gap[1])


func _index(along: float) -> int:
	for i in _along.size():
		if _along[i] >= along:
			return i
	return _count()


## The ground at a place on the road, with -z ahead and y up.
func place_at(along: float, across := 0.0) -> Transform3D:
	var i := clampi(_index(along), 1, _path.size() - 1)
	var part := clampf((along - _along[i - 1]) / maxf(0.001, _along[i] - _along[i - 1]), 0.0, 1.0)
	var here := _path[i - 1].interpolate_with(_path[i], part)
	return here.translated_local(Vector3(across, 0, 0))


## The ball stops touching the road over the cup, and falls into this.
func _dig(along: float, across: float) -> void:
	_has_cup = true
	_cup_at = place_at(along, across)
	var lining := AnimatableBody3D.new()
	lining.sync_to_physics = false
	add_child(lining)
	lining.transform = _cup_at
	for i in 24:
		var wall := Build.collision(lining, Build.box_shape(Vector3(0.2, CUP_DEPTH, 0.15)))
		wall.position = Vector3(0, -CUP_DEPTH / 2.0 - 0.02, CUP_RADIUS + 0.075).rotated(Vector3.UP, TAU * i / 24.0)
		wall.rotation.y = TAU * i / 24.0
	Build.collision(lining, Build.box_shape(Vector3(2, 0.4, 2)), Vector3(0, -CUP_DEPTH - 0.2, 0))
	var green := Build.mesh(lining, _patch(3.0), Vector3.UP * 0.025, Build.material(Color("63bb4c")))
	green.set_meta("clay_kind", "turf")
	green.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Build.mesh(lining, Build.cylinder_mesh(CUP_RADIUS, 0.02), Vector3.UP * 0.035, Build.material(Color("17181d")))
	Build.mesh(lining, Build.cylinder_mesh(0.05, 4.0), Vector3(0, 2.0, 0), Build.material(Color("f4f4f0")))
	Build.mesh(lining, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), Vector3(0.7, 3.6, 0), Build.material(Color("e0503f"), 0.3))
	var bottom := CylinderShape3D.new()
	bottom.radius = 0.6
	bottom.height = 0.3
	var area := Build.area(lining, Vector3(0, -0.95, 0), bottom)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Ball:
			course.ball_holed.emit(body))


## A flat bit of turf, cut out by hand.
func _patch(radius: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	var rim: Array[Vector3] = []
	for i in 48:
		var angle := TAU * i / 48.0
		rim.append(Vector3(cos(angle), 0, sin(angle)) * (radius + 0.12 * sin(angle * 7.0) + 0.09 * sin(angle * 11.0 + 1.0)))
	for i in 48:
		for corner: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % 48]]:
			tool.add_vertex(corner)
	return tool.commit()


# --- Which way is down ----------------------------------------------------

func _physics_process(delta: float) -> void:
	if _middle != Vector3.INF or _path.size() < 2:
		return
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or ball.settled or ball.planet != self:
			_sent.erase(ball)
			continue
		_turn_along(ball, delta)
		_sent[ball] = ball.linear_velocity


## Turns the way a ball is going as much as the floor turns before the next step.
func _turn_along(ball: Ball, delta: float) -> void:
	var at := ball.global_position
	var ground := _ground(at)
	var from := ground.affine_inverse() * at
	if from.y < 0.0 or absf(from.x) > _wide / 2.0 + THICK:
		return
	_even_out(ball, ground.basis.y, from.y - Ball.RADIUS, delta)
	var hold := 1.0 - smoothstep(HOLD, HOLD * 2.0, from.y)
	var one := ground.basis.y
	var two := _ground(at + ball.linear_velocity * delta).basis.y
	if hold > 0.0 and not one.is_equal_approx(two):
		var turn := Quaternion.IDENTITY.slerp(Quaternion(one, two), hold)
		ball.linear_velocity = turn * ball.linear_velocity
		ball.angular_velocity = turn * ball.angular_velocity
	# The ball compares these with what the physics makes of it, to tell when it hit something.
	ball._last_velocity = ball.linear_velocity
	ball._last_spin = ball.angular_velocity


## Makes a rolling ball slow down evenly. The floor and the sides are really lots of flat
## pieces, and at every join the physics takes some speed or lets the ball slip, and gives it
## back later on. So whatever only the road itself did along the floor in the last step is
## undone, except that a side still stops and bounces what went straight into it.
func _even_out(ball: Ball, up: Vector3, height: float, delta: float) -> void:
	if height > SKIM or not _sent.has(ball) or over_cup(ball.global_position):
		return
	var state := PhysicsServer3D.body_get_direct_state(ball.get_rid())
	var side := Vector3.ZERO
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) != self:
			return
		var normal := state.get_contact_local_normal(i)
		if absf(normal.dot(up)) < 0.5:
			side = normal.slide(up).normalized()
		elif normal.dot(up) < 0.9:
			return
	var now := ball.linear_velocity
	var along := (_sent[ball] as Vector3).slide(up)
	var into := Vector3.ZERO
	if side != Vector3.ZERO:
		along = along.slide(side)
		into = side * now.dot(side)
	elif (now.slide(up) - along).length() > PUSH:
		# Something else moved it, such as the putter.
		return
	along = along.move_toward(Vector3.ZERO, (Tuning.value("roll") + FADE * along.length()) * delta)
	ball.linear_velocity = along + into + up * now.dot(up)
	ball.angular_velocity = up.cross(along + into) / Ball.RADIUS


## The middle of the road next to a place, facing as the floor does straight under it: where
## the road twists, that is not how it faces in the middle.
func _ground(at: Vector3) -> Transform3D:
	if at == _asked:
		return _found
	var best := 0
	var least := INF
	for i in _path.size():
		var far := at.distance_squared_to(_path[i].origin)
		if far < least:
			least = far
			best = i
	var here := _path[best]
	var ahead := (at - here.origin).dot(-here.basis.z)
	var other := best + (1 if ahead > 0.0 else -1)
	if _closed:
		other = posmod(other, _path.size())
	var up := _floor_up(best, at)
	if other >= 0 and other < _path.size():
		var step := here.origin.distance_to(_path[other].origin)
		var part := clampf(absf(ahead) / maxf(step, 0.01), 0.0, 1.0)
		here = here.interpolate_with(_path[other], part)
		up = up.slerp(_floor_up(other, at), part)
	_asked = at
	_found = Transform3D(Basis.looking_at(-here.basis.z, up), here.origin)
	return _found


## Which way the floor faces at one of the points of the path, as far across as `at` is.
func _floor_up(i: int, at: Vector3) -> Vector3:
	var here := _path[i]
	var across := clampf((at - here.origin).dot(here.basis.x), -_wide / 2.0, _wide / 2.0)
	var before := i - 1
	var after := i + 1
	if _closed:
		before = posmod(before, _path.size())
		after = after % _path.size()
	var edge := Vector3(across, 0, 0)
	var along := _path[mini(after, _path.size() - 1)] * edge - _path[maxi(before, 0)] * edge
	return here.basis.x.cross(along).normalized()


func up_from(at: Vector3) -> Vector3:
	if _middle != Vector3.INF:
		var inward := _middle - at
		inward.x = 0.0
		return inward.normalized() if inward.length() > 0.01 else Vector3.UP
	return _ground(at).basis.y


func pull_at(at: Vector3) -> Vector3:
	if _middle != Vector3.INF:
		var out := at - _middle
		out.x = 0.0
		return out / _ring * pull
	return -up_from(at) * pull


func air_at(_at: Vector3) -> float:
	return air


func over_cup(at: Vector3) -> bool:
	if not _has_cup:
		return false
	var from := _cup_at.affine_inverse() * at
	return from.y > -CUP_DEPTH - 0.5 and from.y < 2.0 and Vector2(from.x, from.z).length() < CUP_RADIUS
