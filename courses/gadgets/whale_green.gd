extends Node3D
## A sleeping whale with the green on its back. The cup is its blowhole, and the whole
## green rises, falls and rolls a little as it breathes. `at` is the middle of its back
## when it is halfway through a breath, and its head is towards -z. `size` is [across,
## how much it rounds off at the edges, long], `cup` is [x, z], `breath` metres up and
## down, `roll` in degrees and `period` in seconds. `snores` is the chance of a game in
## which it snores once and blows the first ball back out.

const RINGS := 12
const SPOKES := 36
const HOLE := 0.7
const DEEP := 1.15
const THICK := 0.5

var _course: Course
var _lob: GDScript
var _size := Vector3(13, 1.6, 26)
var _cup := Vector2.ZERO
var _breath := 0.5
var _roll := 3.0
var _period := 7.0
var _snores := false
var _blown := {}
var _back: AnimatableBody3D
var _spray: CPUParticles3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_lob = _course.gadget("lob.gd")
	_size = piece.size(Vector3(13, 1.6, 26))
	var hole: Array = piece.data.get("cup", [0, -6])
	_cup = Vector2(hole[0], hole[1])
	_breath = piece.number("breath", 0.5)
	_roll = piece.number("roll", 3.0)
	_period = piece.number("period", 7.0)
	_snores = _course.happens(piece.id + "-snores", piece.number("snores", 0.0))
	_back = AnimatableBody3D.new()
	_back.sync_to_physics = false
	add_child(_back)
	_build_back(piece.color("5fae86"))
	_build_whale()
	for spot: Array in piece.data.get("barnacles", []):
		var at := Vector3(spot[0], _height(Vector2(spot[0], spot[1])) - 0.1, spot[1])
		Build.collision(_back, Build.cone_shape(0.55, 0.8, 0.25), at + Vector3.UP * 0.4)
		Build.mesh(_back, Build.cylinder_mesh(0.55, 0.8, 0.25), at + Vector3.UP * 0.4, Build.material(Color("cfd6cf")))
	var sensor := CylinderShape3D.new()
	sensor.radius = 0.6
	sensor.height = 0.3
	var bottom := _height(_cup) - DEEP + 0.2
	Build.area(_back, Vector3(_cup.x, bottom, _cup.y), sensor).body_entered.connect(_on_in)
	var pole := Vector3(_cup.x, _height(_cup), _cup.y)
	Build.mesh(_back, Build.cylinder_mesh(0.05, 4.0), pole + Vector3.UP * 1.6, Build.material(Color("f4f4f0"), 0.7))
	Build.mesh(_back, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), pole + Vector3(0.7, 3.2, 0), Build.material(Color("ffb36b"), 1.6))
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc890")
	glow.light_energy = 1.8
	glow.omni_range = 13.0
	glow.position = pole + Vector3(0, 3.2, 0.4)
	_back.add_child(glow)
	_spray = CPUParticles3D.new()
	_spray.emitting = false
	_spray.one_shot = true
	_spray.amount = 50
	_spray.lifetime = 1.6
	_spray.explosiveness = 0.7
	_spray.direction = Vector3.UP
	_spray.spread = 14.0
	_spray.initial_velocity_min = 5.0
	_spray.initial_velocity_max = 11.0
	_spray.gravity = Vector3.UP * 0.5
	_spray.mesh = Build.sphere_mesh(0.13, 6)
	_spray.material_override = Build.material(Color("d8f6ff"), 0.6)
	_spray.position = pole
	_back.add_child(_spray)


## How high its back is at a place: a shallow dish round the blowhole, falling away at the edges.
func _height(at: Vector2) -> float:
	var out := pow(absf(at.x) / (_size.x / 2.0), 4.0) + pow(absf(at.y) / (_size.z / 2.0), 6.0) * 0.6
	return -_size.y * out + 0.012 * minf(at.distance_squared_to(_cup), 20.0)


## Rings that start round the hole and turn into the shape of its back on the way out.
func _place(ring: int, spoke: int) -> Vector3:
	var way := Vector2.from_angle(TAU * spoke / SPOKES)
	var part := float(ring) / RINGS
	var near := _cup + way * HOLE
	var rim := Vector2(way.x * _size.x / 2.0, way.y * _size.z / 2.0)
	var flat := near.lerp(rim, pow(part, 1.3))
	return Vector3(flat.x, _height(flat), flat.y)


func _build_back(color: Color) -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pit := SurfaceTool.new()
	pit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var solid := PackedVector3Array()
	var floor_at := _height(_cup) - DEEP
	for k in SPOKES:
		for i in RINGS:
			var corners := [_place(i, k), _place(i, k + 1), _place(i + 1, k), _place(i + 1, k + 1)]
			for corner: int in [0, 2, 1, 1, 2, 3]:
				top.add_vertex(corners[corner])
				solid.append(corners[corner])
			var points := PackedVector3Array()
			for corner: Vector3 in corners:
				points.append(corner + Vector3.DOWN * 0.03)
				points.append(corner + Vector3.DOWN * THICK)
			var block := ConvexPolygonShape3D.new()
			block.points = points
			Build.collision(_back, block)
		var one := _place(0, k)
		var two := _place(0, k + 1)
		var under_one := Vector3(one.x, floor_at, one.z)
		var under_two := Vector3(two.x, floor_at, two.z)
		var middle := Vector3(_cup.x, floor_at, _cup.y)
		for corner: Vector3 in [one, under_one, two, two, under_one, under_two, under_one, middle, under_two]:
			pit.add_vertex(corner)
			solid.append(corner)
	top.index()
	top.generate_normals()
	pit.generate_normals()
	Build.mesh(_back, top.commit(), Vector3.ZERO, Build.grid_material(color, true)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dark := Build.material(Color("20242c"))
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	Build.mesh(_back, pit.commit(), Vector3.ZERO, dark)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	Build.collision(_back, shape)


## The rest of it, which nobody can stand on.
func _build_whale() -> void:
	var skin := Build.material(Color("2f56a8"))
	var pale := Build.material(Color("9fb4d8"))
	var dark := Build.material(Color("101528"))
	var wide := _size.x / 2.0
	var long := _size.z / 2.0
	var bulk := Build.mesh(_back, Build.sphere_mesh(1.0, 24), Vector3(0, -_size.y - 5.6, 0), skin)
	bulk.scale = Vector3(wide * 1.26, 4.6, long * 1.27)
	# Its sides, from the edge of the green down to the rest of it.
	var sides := SurfaceTool.new()
	sides.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in SPOKES:
		for i in 6:
			for corner: Array in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]:
				var angle := PI / 2.0 * float(corner[0]) / 6.0
				var rim := _place(RINGS, corner[1])
				sides.add_vertex(Vector3(rim.x * (1.0 + 0.27 * sin(angle)), rim.y - 0.02 - 5.6 * (1.0 - cos(angle)), rim.z * (1.0 + 0.27 * sin(angle))))
	sides.index()
	sides.generate_normals()
	Build.mesh(_back, sides.commit(), Vector3.ZERO, skin)
	var chin := Build.mesh(_back, Build.sphere_mesh(1.0, 20), Vector3(0, -_size.y - 7.2, -4), pale)
	chin.scale = Vector3(wide * 1.15, 4.6, long * 1.2)
	var tail := Build.mesh(_back, Build.cylinder_mesh(3.2, 12.0, 0.8), Vector3(0, -_size.y - 6.0, long * 1.3 + 3.0), skin)
	tail.rotation.x = PI / 2.0 + 0.1
	for side: float in [-1.0, 1.0]:
		var fluke := Build.mesh(_back, Build.box_mesh(Vector3(5.5, 0.5, 2.6)), Vector3(side * 2.8, -_size.y - 6.5, long * 1.3 + 9.4), skin)
		fluke.rotation.y = -side * 0.5
		var fin := Build.mesh(_back, Build.box_mesh(Vector3(7.0, 0.5, 2.6)), Vector3(side * (wide * 1.25 + 2.6), -_size.y - 8.0, -3.5), skin)
		fin.rotation = Vector3(0, side * 0.4, -side * 0.45)
		# Shut eyes and a sleepy smile.
		for i in 5:
			var lid := Build.mesh(_back, Build.box_mesh(Vector3(0.2, 0.16, 0.5)), Vector3(side * wide * 1.02, -_size.y - 4.0 - 0.22 * sin(PI * (i + 0.5) / 5.0), -long * 0.72 + i * 0.4), dark)
			lid.rotation.y = -side * 0.3


func _physics_process(_delta: float) -> void:
	var breath := sin(TAU * _course.clock / _period)
	_back.position.y = _breath * breath
	_back.rotation.z = deg_to_rad(_roll) * sin(TAU * _course.clock / _period / 1.5)
	for ball: Variant in _blown.keys():
		if not is_instance_valid(ball):
			_blown.erase(ball)
			continue
		_blown[ball] -= _delta
		if _blown[ball] <= 0.0:
			_blown.erase(ball)
			var from := _back.to_global(Vector3(_cup.x, _height(_cup) + 0.4, _cup.y))
			ball.global_position = from
			ball.release(_lob.through_water(from, _back.to_global(Vector3(_cup.x * 0.5, 0.4, _cup.y + 5.5)), 2.2))
			_spray.restart()
			_course.whoosh.emit(from)


func _on_in(body: Node3D) -> void:
	if not body is Ball or body.held:
		return
	if _snores:
		_snores = false
		body.hold()
		_blown[body] = 1.6
		return
	_spray.restart()
	_course.ball_holed.emit(body)
