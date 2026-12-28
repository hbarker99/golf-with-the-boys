extends StaticBody3D
## A sink bowl that balls roll round and down into. The rim is level with the piece, and
## `size` is how wide, deep and long it is. At the bottom is a round gap of `gap` metres
## across for the green with the plughole in it, which stands at `drain`, [x, z] from the
## middle. The water swirls: it carries balls round at up to `swirl` metres a second,
## less and less, and slowly in.

const ROUND := 48
## How far from the rim (0) to the drain (1), how far down, and how square it is.
const RINGS := [[-0.05, 0.001, 30.0], [0.0, 0.001, 30.0], [0.03, 0.03, 8.0], [0.08, 0.2, 7.0], [0.14, 0.5, 6.0], [0.22, 0.74, 5.0], [0.32, 0.86, 4.0], [0.46, 0.925, 3.2], [0.64, 0.965, 2.6], [0.82, 0.988, 2.2], [1.0, 1.0, 2.0]]

var _course: Course
var _size := Vector3(12.8, 6.4, 19.8)
var _swirl := 3.0
var _drain := Vector3.ZERO
var _water := Node3D.new()
var _been := {}
var _drop: MeshInstance3D
var _tap := Vector3.ZERO


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_swirl = piece.number("swirl", _swirl)
	var gap := piece.number("gap", 2.6) / 2.0
	var at: Array = piece.data.get("drain", [0, 0])
	_drain = Vector3(at[0], -_size.y, at[1])
	var rings: Array[PackedVector3Array] = []
	for ring: Array in RINGS:
		var line := PackedVector3Array()
		for i in ROUND:
			var turn := TAU * i / ROUND
			var out := Vector2(signf(cos(turn)) * pow(absf(cos(turn)), 2.0 / float(ring[2])), signf(sin(turn)) * pow(absf(sin(turn)), 2.0 / float(ring[2])))
			var wide := lerpf(_size.x / 2.0, gap, ring[0])
			var long := lerpf(_size.z / 2.0, gap, ring[0])
			line.append(Vector3(out.x * wide + _drain.x * float(ring[0]), -_size.y * float(ring[1]), out.y * long + _drain.z * float(ring[0])))
		rings.append(line)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	var faces := PackedVector3Array()
	for j in rings.size() - 1:
		for i in ROUND:
			var k := (i + 1) % ROUND
			for corner: Vector3 in [rings[j][i], rings[j + 1][k], rings[j][k], rings[j][i], rings[j + 1][i], rings[j + 1][k]]:
				faces.append(corner)
	# Up is the side that shows.
	if (faces[2] - faces[0]).cross(faces[1] - faces[0]).y < 0.0:
		for i in range(0, faces.size(), 3):
			var swap := faces[i + 1]
			faces[i + 1] = faces[i + 2]
			faces[i + 2] = swap
	for corner in faces:
		tool.add_vertex(corner)
	tool.generate_normals()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	shape.backface_collision = true
	Build.collision(self, shape)
	Build.mesh(self, tool.commit(), Vector3.ZERO, Build.material(piece.color("c4c8cc")))
	_water.position = _drain + Vector3.UP * 0.05
	add_child(_water)
	var blue := Build.material(Color(0.62, 0.88, 0.96, 0.55))
	for arm in 3:
		for i in 14:
			var turn := TAU * arm / 3.0 + i * 0.3
			var far := gap * 0.55 + i * 0.27
			var bit := Build.mesh(_water, Build.sphere_mesh(0.3, 8), Vector3(cos(turn) * far, 0.02 + maxf(0.0, far - gap) * 0.1, sin(turn) * far), blue)
			bit.scale = Vector3(1.3, 0.12, 0.7)
			bit.rotation.y = -turn - PI / 2.0
			bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bit.add_to_group("lamp")
	var tap: Array = piece.data.get("tap", [0, 7, 0])
	_tap = Vector3(tap[0], tap[1], tap[2])
	_drop = Build.mesh(self, Build.sphere_mesh(0.28, 10), _tap, blue)
	_drop.add_to_group("lamp")


func _physics_process(delta: float) -> void:
	_water.rotate_y(-_swirl * 0.5 * delta)
	var fall := fposmod(_course.clock, 2.2)
	_drop.position = _tap + Vector3.DOWN * (maxf(0.0, fall - 1.0) ** 2 * 6.0)
	_drop.scale = Vector3.ONE * minf(1.0, fall)
	_drop.visible = _drop.position.y > -_size.y + 0.2
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		var id := ball.get_instance_id()
		if ball.held or ball.settled:
			_been.erase(id)
			continue
		if not ball.grounded:
			continue
		var at := to_local(ball.global_position)
		if at.y > -_size.y * 0.75 or at.y < -_size.y - 0.3 or absf(at.x) > _size.x / 2.0 or absf(at.z) > _size.z / 2.0:
			continue
		_been[id] = float(_been.get(id, 0.0)) + delta
		# Round and round, slower and slower, or it would never go down.
		var swirl := _swirl * exp(-float(_been[id]) / 3.5)
		var out := Vector3(at.x - _drain.x, 0, at.z - _drain.z)
		if out.length() < _size.x * 0.4:
			ball.linear_velocity -= global_basis * out.normalized() * 1.7 * delta
		var round_it := global_basis * Vector3.UP.cross(out.normalized()) * -1.0
		if ball.linear_velocity.dot(round_it) < swirl and out.length() > 0.6:
			ball.linear_velocity += round_it * 5.0 * delta
