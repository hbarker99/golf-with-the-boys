extends Node3D
## A strip of black glass from one side of the crater to the other. Every ball that
## comes onto it faster than `hard` cracks it, and after `cracks` of those it falls to
## bits from the end it was hit at, for the rest of the hole. A fast ball can outrun it.
##
## `ends` is the two corners at the start and the two at the far end, left before right
## as you cross: [[x, y, z], [x, y, z], [x, y, z], [x, y, z]].

const PARTS := 16
const DEEP := 0.7
const PACE := 0.075

var _course: Course
var _hard := 20.0
var _limit := 3
var _cracks := 0
var _parts: Array[Dictionary] = []
var _breaking := -1.0
var _bones: RefCounted
var _seen := {}
var _middle := []


func setup(piece: Piece) -> void:
	_course = piece.course
	_hard = piece.number("hard", 20.0)
	_limit = int(piece.number("cracks", 3))
	_bones = piece.course.gadget("bones.gd").new()
	var ends: Array = piece.data.get("ends", [])
	var corner := func(k: int) -> Vector3: return Piece.to_vector(ends[k], Vector3.ZERO)
	for i in PARTS:
		var body := StaticBody3D.new()
		var a := float(i) / PARTS
		var b := float(i + 1) / PARTS
		var left: Vector3 = corner.call(0).lerp(corner.call(2), a)
		var right: Vector3 = corner.call(1).lerp(corner.call(3), a)
		var far_left: Vector3 = corner.call(0).lerp(corner.call(2), b)
		var far_right: Vector3 = corner.call(1).lerp(corner.call(3), b)
		var middle := (left + right + far_left + far_right) / 4.0
		body.position = middle
		add_child(body)
		var tops := [left - middle, right - middle, far_right - middle, far_left - middle]
		var points := PackedVector3Array()
		for each: Vector3 in tops:
			points.append(each)
			points.append(each + Vector3.DOWN * DEEP)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		Build.collision(body, shape)
		_look(body, tops, i)
		_parts.append({"body": body, "fall": 0.0, "speed": 0.0})
	var start: Vector3 = (corner.call(0) + corner.call(1)) / 2.0
	var finish: Vector3 = (corner.call(2) + corner.call(3)) / 2.0
	_middle = [start, finish]


func _look(body: Node3D, tops: Array, i: int) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var low := tops.map(func(at: Vector3) -> Vector3: return at + Vector3.DOWN * DEEP)
	for k in 4:
		var n := (k + 1) % 4
		for corner: Vector3 in [tops[k], low[k], tops[n], tops[n], low[k], low[n]]:
			tool.add_vertex(corner)
	for corner: Vector3 in [tops[0], tops[1], tops[2], tops[0], tops[2], tops[3], low[0], low[2], low[1], low[0], low[3], low[2]]:
		tool.add_vertex(corner)
	tool.generate_normals()
	_bones.mesh(body, tool.commit(), Transform3D(), Color("3a2c6a") if i % 2 else Color("2c2152"), "plain")
	var along: Vector3 = (tops[3] - tops[0]).normalized()
	var across: Vector3 = (tops[1] - tops[0]).normalized()
	_bones.mesh(body, Build.box_mesh(Vector3(2.6, 0.03, 0.22)), Transform3D(Basis(across, along.cross(across) * -1.0, along).orthonormalized() * Basis(Vector3.UP, 0.6), Vector3.UP * 0.02), Color("9a8ad8"), "plain")


func _physics_process(delta: float) -> void:
	if _breaking >= 0.0:
		_fall(delta)
		return
	var from: Vector3 = _middle[0]
	var to: Vector3 = _middle[1]
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var id := ball.get_instance_id()
		var on := Geometry3D.get_closest_point_to_segment(ball.global_position, from, to).distance_to(ball.global_position) < 2.2 \
			and ball.global_position.distance_to(from) > 1.0 and ball.global_position.distance_to(to) > 1.0
		if on and not _seen.get(id, false) and ball.linear_velocity.length() > _hard:
			_crack(ball.global_position.distance_to(from) > ball.global_position.distance_to(to))
		_seen[id] = on


func _crack(backwards: bool) -> void:
	_cracks += 1
	_course.boom.emit(global_position + _middle[0], false)
	for part in _parts:
		for i in 2:
			var at := Vector3(randf_range(-1.2, 1.2), 0.04, randf_range(-1.5, 1.5))
			var line: MeshInstance3D = _bones.box(part.body, at, Vector3(0.08, 0.05, randf_range(1.0, 2.4)), Color("ff8a40"), "glow")
			line.rotation.y = randf() * TAU
	if _cracks >= _limit:
		_breaking = 0.0
		if backwards:
			_parts.reverse()


func _fall(delta: float) -> void:
	_breaking += delta
	for i in _parts.size():
		var part := _parts[i]
		var gone := _breaking - 0.35 - i * PACE
		if gone < 0.0 or not is_instance_valid(part.body):
			continue
		if part.speed == 0.0:
			for each in part.body.get_children():
				if each is CollisionShape3D:
					each.disabled = true
			if i % 4 == 0:
				_course.boom.emit(part.body.global_position, false)
		part.speed += 14.0 * delta
		part.body.position.y -= part.speed * delta
		part.body.rotate(Vector3(sin(i * 3.0), 0, cos(i * 2.0)).normalized(), 0.8 * delta)
		if gone > 4.0:
			part.body.queue_free()
