extends Node3D
## An open laptop that snaps shut now and then, and squirts whatever is on it out of the
## front. The light on its edge goes amber just before. Once it has shut, the lid is a slope.
##
## `at` is the table under the middle of it. The hinge is along the piece's own positive z,
## and it throws towards negative z. `size` is how wide and deep the keyboard is, with the
## height of the lid in the middle. `throw` is how fast balls leave and `lift` how fast they
## go up. It snaps every `period` seconds, starting `offset` (0 to 1) of the way through.

const HIGH := 0.4
const FLARE := 1.6
const THICK := 0.3
const OPEN := 104.0
const SHUT := 9.0
const WARN := 1.3
const SNAP := 0.14
const STAYS := 1.3
const OPENS := 1.1

var _throw := 8.0
var _lift := 1.0
var _period := 7.0
var _time := 0.0
var _size := Vector3(11, 7.4, 7.6)
var _lid := AnimatableBody3D.new()
var _lid_shape: CollisionShape3D
var _deck: Area3D
var _lamp: MeshInstance3D
var _thrown := false
var _course: Course


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_throw = piece.number("throw", 8.0)
	_lift = piece.number("lift", 1.0)
	_period = maxf(WARN + SNAP + STAYS + OPENS + 0.5, piece.number("period", 7.0))
	_time = piece.number("offset", 0.0) * _period
	var case := piece.color("30343c")
	# A low slab with sloping sides, so that balls can roll on from anywhere but the back.
	var half := Vector2(_size.x / 2.0, _size.z / 2.0)
	var foot := [Vector3(-half.x - FLARE, -0.02, half.y + 0.4), Vector3(half.x + FLARE, -0.02, half.y + 0.4),
		Vector3(half.x + FLARE, -0.02, -half.y - FLARE), Vector3(-half.x - FLARE, -0.02, -half.y - FLARE)]
	var top := [Vector3(-half.x, HIGH, half.y + 0.4), Vector3(half.x, HIGH, half.y + 0.4),
		Vector3(half.x, HIGH, -half.y), Vector3(-half.x, HIGH, -half.y)]
	var body := StaticBody3D.new()
	add_child(body)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array(foot + top)
	Build.collision(body, shape)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i: int in [0, 1, 2, 0, 2, 3]:
		tool.add_vertex(top[i])
	for i in 4:
		var next := (i + 1) % 4
		for corner: Vector3 in [foot[i], foot[next], top[next], foot[i], top[next], top[i]]:
			tool.add_vertex(corner)
	tool.generate_normals()
	var skin := Build.material(case).duplicate() as StandardMaterial3D
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	Build.mesh(body, tool.commit(), Vector3.ZERO, skin)
	for row in 4:
		Build.mesh(self, Build.box_mesh(Vector3(_size.x * 0.86, 0.03, _size.z * 0.1)), Vector3(0, HIGH, _size.z * (0.36 - 0.145 * row)), Build.material(case.darkened(0.45)))
	Build.mesh(self, Build.box_mesh(Vector3(_size.x * 0.3, 0.03, _size.z * 0.2)), Vector3(0, HIGH, -_size.z * 0.33), Build.material(case.lightened(0.15)))
	_lid.sync_to_physics = false
	_lid.position = Vector3(0, HIGH + 0.05, half.y + 0.2)
	add_child(_lid)
	var slab := Vector3(_size.x, THICK, _size.y)
	var middle := Vector3(0, THICK / 2.0, -_size.y / 2.0)
	_lid_shape = Build.collision(_lid, Build.box_shape(slab), middle)
	Build.mesh(_lid, Build.box_mesh(slab), middle, Build.material(case))
	Build.mesh(_lid, Build.box_mesh(Vector3(_size.x * 0.9, 0.04, _size.y * 0.84)), middle + Vector3.DOWN * THICK / 2.0, Build.material(piece.color("3f7fd8") if not piece.data.has("screen") else Color(str(piece.data.screen)), 0.7))
	_deck = Build.area(self, Vector3(0, HIGH + 0.6, 0), Build.box_shape(Vector3(_size.x + 0.6, 1.5, _size.z + 0.6)))
	for x: float in [-1.0, 1.0]:
		_lamp = Build.mesh(self, Build.box_mesh(Vector3(1.0, 0.2, 0.2)), Vector3(x * (half.x - 0.8), HIGH, -half.y + 0.1), null)
		_lamp.add_to_group("lamp")
	_lid.rotation_degrees.x = OPEN
	_light(false)


func _light(warn: bool) -> void:
	for each in get_children():
		if each.is_in_group("lamp"):
			each.material_override = Build.material(Color("ffb02e") if warn else Color("4be36b"), 2.0 if warn else 0.6)


func _physics_process(delta: float) -> void:
	_time += delta
	var now := fposmod(_time, _period) - (_period - WARN - SNAP - STAYS - OPENS)
	var angle := OPEN
	if now >= 0.0 and now < WARN:
		angle = OPEN - 3.0 * absf(sin(now * 14.0))
	elif now >= WARN and now < WARN + SNAP:
		angle = lerpf(OPEN, SHUT, (now - WARN) / SNAP)
	elif now >= WARN + SNAP and now < WARN + SNAP + STAYS:
		angle = SHUT
	elif now >= WARN + SNAP + STAYS:
		angle = lerpf(SHUT, OPEN, smoothstep(0.0, 1.0, (now - WARN - SNAP - STAYS) / OPENS))
	_light(now >= 0.0 and now < WARN + SNAP)
	var snapping := now >= WARN and now < WARN + SNAP + STAYS
	if snapping:
		_squirt(now < WARN + SNAP + 0.25)
	# It only gets solid again once nothing is caught under it.
	_lid_shape.disabled = snapping and (now < WARN + SNAP or _anyone())
	if snapping and not _thrown:
		_thrown = true
		_course.whoosh.emit(global_position)
	elif not snapping:
		_thrown = false
	_lid.rotation_degrees.x = angle


func _anyone() -> bool:
	return _deck.get_overlapping_bodies().any(func(body: Node3D) -> bool: return body is Ball and to_local(body.global_position).y < HIGH + 0.5)


## Out of the front they go, all at the same speed.
func _squirt(hard: bool) -> void:
	for body in _deck.get_overlapping_bodies():
		var ball := body as Ball
		if ball and not ball.held and to_local(ball.global_position).y < HIGH + 0.9:
			var ahead := -global_basis.z
			var speed := ball.linear_velocity.dot(ahead)
			if speed < _throw * 0.6 or (hard and speed < _throw):
				var sideways := ball.linear_velocity.slide(ahead) * 0.25
				ball.linear_velocity = ahead * _throw + Vector3(sideways.x, _lift, sideways.z)
				ball.angular_velocity = Vector3.UP.cross(ahead) * _throw / Ball.RADIUS
				ball.unsettle()
