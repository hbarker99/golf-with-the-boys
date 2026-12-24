extends Node3D
## A fairground roundabout. A ball that stops on it is carried round, so putt on gently,
## ride until the way off comes past, and putt off again.
##
## `at` is the middle of the floor. `radius` is the size of the floor and `period` how many
## seconds a turn takes, negative to go the other way. `horses` is how many there are.
## `fences` are the parts of the edge with a rail, which stands still: [from, to] in
## degrees, where 0 is +x and 90 is +z. Anywhere else a ball can roll off.
## There is no pillar in the middle, because the camera would end up behind it.
## With `scenery` it still turns, but nothing touches it.

const THICK := 0.5
const DRUM := 1.3
const DRUM_HIGH := 0.9
const ROOF := 5.4
const ROD := 0.09
const FENCE_HIGH := 0.5
const FENCE_WIDE := 0.3
const CREAM := Color("f7e6b8")
const PINK := Color("f2a7bb")
const GOLD := Color("e0b23a")
const WHITE := Color("f2ece0")
const COATS: Array[Color] = [Color("f2ece0"), Color("3f8fc4"), Color("d9574a"), Color("6db58a")]

var _radius := 6.0
var _period := 12.0
var _time := 0.0
var _solid := true
var _floor: Node3D
var _horses: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_radius = piece.number("radius", 6.0)
	_period = piece.number("period", 12.0)
	_solid = not piece.data.get("scenery", false)
	_floor = AnimatableBody3D.new() if _solid else Node3D.new()
	add_child(_floor)
	_disc(_radius, THICK, -THICK / 2.0, GOLD)
	Build.mesh(_floor, Build.cylinder_mesh(_radius - 0.35, 0.02), Vector3.UP * 0.005, Build.material(CREAM))
	# Stripes, so that you can see how fast it turns.
	for i in 8:
		var stripe := Build.mesh(_floor, Build.box_mesh(Vector3(_radius - DRUM - 0.5, 0.02, 0.22)), Vector3.ZERO, Build.material(PINK))
		var turn := TAU * (i + 0.5) / 8.0
		stripe.position = Vector3(cos(turn), 0, sin(turn)) * (_radius + DRUM - 0.3) / 2.0 + Vector3.UP * 0.018
		stripe.rotation.y = -turn
	_disc(DRUM, DRUM_HIGH, DRUM_HIGH / 2.0, Color("d9574a"))
	Build.mesh(_floor, Build.cylinder_mesh(DRUM + 0.1, 0.12), Vector3.UP * DRUM_HIGH, Build.material(GOLD))
	var count := int(piece.number("horses", 6))
	for i in count:
		_horse(TAU * i / count, COATS[i % COATS.size()])
	_roof()
	for fence: Array in piece.data.get("fences", []):
		_fence(deg_to_rad(float(fence[0])), deg_to_rad(float(fence[1])))
	_turn()


func _disc(radius: float, high: float, up: float, color: Color) -> void:
	Build.mesh(_floor, Build.cylinder_mesh(radius, high), Vector3.UP * up, Build.material(color))
	if _solid:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = high
		Build.collision(_floor, shape, Vector3.UP * up)


## The pole is solid. The horse is high enough for a ball to roll underneath.
func _horse(turn: float, coat: Color) -> void:
	var out := _radius * 0.68
	var foot := Vector3(cos(turn), 0, sin(turn)) * out
	Build.mesh(_floor, Build.cylinder_mesh(ROD, ROOF), foot + Vector3.UP * ROOF / 2.0, Build.material(GOLD))
	if _solid:
		var pole := CylinderShape3D.new()
		pole.radius = ROD
		pole.height = ROOF
		Build.collision(_floor, pole, foot + Vector3.UP * ROOF / 2.0)
	var horse := Node3D.new()
	horse.position = foot
	# Nose first, whichever way round it goes.
	horse.rotation.y = -turn + (PI if _period > 0.0 else 0.0)
	var skin := Build.material(coat)
	var mane := Build.material(coat.darkened(0.35))
	Build.mesh(horse, Build.box_mesh(Vector3(0.5, 0.55, 1.3)), Vector3.ZERO, skin)
	var neck := Build.mesh(horse, Build.box_mesh(Vector3(0.32, 0.85, 0.4)), Vector3(0, 0.45, -0.65), skin)
	neck.rotation.x = -0.45
	Build.mesh(horse, Build.box_mesh(Vector3(0.3, 0.32, 0.65)), Vector3(0, 0.85, -1.0), skin)
	var hair := Build.mesh(horse, Build.box_mesh(Vector3(0.12, 0.9, 0.2)), Vector3(0, 0.6, -0.45), mane)
	hair.rotation.x = -0.45
	var tail := Build.mesh(horse, Build.box_mesh(Vector3(0.14, 0.6, 0.16)), Vector3(0, 0.0, 0.75), mane)
	tail.rotation.x = -0.4
	Build.mesh(horse, Build.box_mesh(Vector3(0.56, 0.12, 0.5)), Vector3(0, 0.3, 0.05), Build.material(GOLD))
	for x: float in [-0.17, 0.17]:
		for z: float in [-0.5, 0.5]:
			var leg := Build.mesh(horse, Build.box_mesh(Vector3(0.13, 0.55, 0.15)), Vector3(x, -0.45, z), skin)
			leg.rotation.x = 0.5 if z < 0.0 else -0.4
	_floor.add_child(horse)
	_horses.append(horse)


func _roof() -> void:
	var parts := 16
	for i in parts:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		var a := TAU * i / parts
		var b := TAU * (i + 1) / parts
		var wide := _radius + 0.5
		var top := Vector3(0, ROOF + 2.0, 0)
		var left := Vector3(cos(a) * wide, ROOF, sin(a) * wide)
		var right := Vector3(cos(b) * wide, ROOF, sin(b) * wide)
		for corner: Vector3 in [top, left, right, top, right, left]:
			tool.add_vertex(corner)
		tool.generate_normals()
		Build.mesh(_floor, tool.commit(), Vector3.ZERO, Build.material(PINK if i % 2 else WHITE))
	var edge := TorusMesh.new()
	edge.inner_radius = _radius + 0.35
	edge.outer_radius = _radius + 0.65
	Build.mesh(_floor, edge, Vector3.UP * ROOF, Build.material(GOLD))
	Build.mesh(_floor, Build.sphere_mesh(0.35), Vector3.UP * (ROOF + 2.1), Build.material(GOLD))


func _fence(from: float, to: float) -> void:
	var body: Node3D = StaticBody3D.new() if _solid else Node3D.new()
	add_child(body)
	var steps := maxi(1, ceili((to - from) / deg_to_rad(6.0)))
	for i in steps:
		var points := PackedVector2Array()
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		for corner: Vector2 in [Vector2(a, 0), Vector2(b, 0), Vector2(b, FENCE_WIDE), Vector2(a, FENCE_WIDE)]:
			points.append(Vector2(cos(corner.x), sin(corner.x)) * (_radius - 0.02 + corner.y))
		var middle := (points[0] + points[1] + points[2] + points[3]) / 4.0
		var turn := (a + b) / 2.0
		var long := (points[3] - points[2]).length()
		# Stops just short of the bottom of the floor, or the two flicker from below.
		var size := Vector3(FENCE_WIDE, FENCE_HIGH + THICK - 0.03, long)
		var at := Vector3(middle.x, (FENCE_HIGH - THICK + 0.03) / 2.0, middle.y)
		var rail := Build.mesh(body, Build.box_mesh(size), at, Build.material(PINK))
		rail.rotation.y = -turn
		if _solid:
			var shape := ConvexPolygonShape3D.new()
			var corners := PackedVector3Array()
			for point in points:
				corners.append(Vector3(point.x, 0.02, point.y))
				corners.append(Vector3(point.x, FENCE_HIGH, point.y))
			shape.points = corners
			Build.collision(body, shape)


func _physics_process(delta: float) -> void:
	_time += delta
	_turn()


func _turn() -> void:
	_floor.rotation.y = -TAU * fposmod(_time / _period, 1.0)
	for i in _horses.size():
		_horses[i].position.y = 1.55 + 0.3 * sin(TAU * _time / 3.2 + i * PI * 0.8)
