class_name Planet
extends AnimatableBody3D
## A round world with its own gravity. Every planet pulls on a ball at once, more
## weakly the further away it is, and "up" is away from the one that pulls hardest.
## A course without planets has the usual flat gravity.

const GROUP := "planets"
const CUP_RADIUS := 0.7
const CUP_DEPTH := 1.1
## The air ends this many radii above the ground.
const SKY := 0.6

var radius := 8.0
## Gravity at the surface.
var pull := 12.0
## More pull at the surface that fades out quickly further up, so a ball is caught when it
## comes close but planets don't tug much harder at each other's balls.
var grab := 0.0
## How much the air slows a ball down, near the ground.
var air := 0.0
## Which way it turns to and fro, by how many degrees in all, and how long there and back takes.
var sway := Vector3.ZERO
var degrees := 0.0
var period := 20.0
## Turning for ever, in degrees a second around each axis.
var spin := Vector3.ZERO
## How fast it is turning right now, in radians a second.
var turning := Vector3.ZERO

var _cup := Vector3.ZERO
var course: Course


func _init() -> void:
	add_to_group(GROUP)
	sync_to_physics = false


## `toward` is the direction of the cup from the middle, or zero for none.
func shape_up(color: Color, toward: Vector3) -> void:
	var solid := SphereShape3D.new()
	solid.radius = radius
	Build.collision(self, solid)
	_pull_loose_things()
	var look := Build.grid_material(color, true)
	var ball := Build.sphere_mesh(radius, clampi(roundi(radius * 5.0), 48, 128))
	if toward == Vector3.ZERO:
		Build.mesh(self, ball, Vector3.ZERO, look)
		return
	_cup = toward.normalized()
	_dig_cup(ball, look)


## Crates and rubble use the engine's own gravity, so that has to come from here too.
func _pull_loose_things() -> void:
	var field := Area3D.new()
	field.collision_layer = 0
	field.collision_mask = Build.LOOSE
	field.gravity_space_override = Area3D.SPACE_OVERRIDE_COMBINE
	field.gravity_point = true
	field.gravity_point_unit_distance = radius
	field.gravity = pull
	var reach := SphereShape3D.new()
	reach.radius = radius * 8.0
	Build.collision(field, reach)
	add_child(field)


## The solid ball stays whole. Over the cup a golf ball simply stops touching it (see
## `over_cup`), and falls into this lining instead.
func _dig_cup(ball: SphereMesh, look: Material) -> void:
	var place := Transform3D(facing(_cup), _cup * radius)
	var whole := CSGCombiner3D.new()
	add_child(whole)
	var ground := CSGMesh3D.new()
	ground.mesh = ball
	ground.material = look
	whole.add_child(ground)
	var hole := CSGCylinder3D.new()
	hole.operation = CSGShape3D.OPERATION_SUBTRACTION
	hole.radius = CUP_RADIUS
	hole.height = CUP_DEPTH * 2.0
	hole.sides = 32
	hole.material = Build.material(Color("2b2f36"))
	hole.transform = place
	whole.add_child(hole)

	var lining := AnimatableBody3D.new()
	lining.sync_to_physics = false
	add_child(lining)
	lining.transform = place
	# The ground curves away, so the walls stop where it is lowest and don't stick out.
	var rim := -(radius - sqrt(radius * radius - pow(CUP_RADIUS + 0.15, 2.0)))
	for i in 24:
		var wall := Build.collision(lining, Build.box_shape(Vector3(0.2, CUP_DEPTH + rim, 0.15)))
		wall.position = Vector3(0, (rim - CUP_DEPTH) / 2.0, CUP_RADIUS + 0.075).rotated(Vector3.UP, TAU * i / 24.0)
		wall.rotation.y = TAU * i / 24.0
	Build.collision(lining, Build.box_shape(Vector3(2, 0.4, 2)), Vector3(0, -CUP_DEPTH - 0.2, 0))

	var dressing := Node3D.new()
	add_child(dressing)
	dressing.transform = place
	Build.mesh(dressing, Build.cylinder_mesh(0.05, 4.0), Vector3(0, 0.9, 0), Build.material(Color("f4f4f0")))
	Build.mesh(dressing, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), Vector3(0.7, 2.5, 0), Build.material(Color("e0503f"), 0.3))
	var bottom := CylinderShape3D.new()
	bottom.radius = 0.6
	bottom.height = 0.3
	var area := Build.area(dressing, Vector3(0, -0.95, 0), bottom)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Ball:
			course.ball_holed.emit(body))


func _physics_process(delta: float) -> void:
	if degrees == 0.0 and spin == Vector3.ZERO:
		return
	var before := basis
	keep_time()
	var step := (basis * before.inverse()).get_rotation_quaternion()
	# For a turn this small, half the angle and its sine are the same.
	turning = Vector3(step.x, step.y, step.z) * signf(step.w) * 2.0 / delta


func keep_time() -> void:
	var turned := Basis()
	if degrees != 0.0 and sway != Vector3.ZERO:
		turned = Basis(sway.normalized(), deg_to_rad(degrees) / 2.0 * _to_and_fro(course.clock / period))
	if spin != Vector3.ZERO:
		turned = turned * Basis(spin.normalized(), fposmod(deg_to_rad(spin.length()) * course.clock, TAU))
	basis = turned


## From -1 to 1 and back at a steady speed, slowing down only at the ends.
static func _to_and_fro(part: float) -> float:
	return asin(0.97 * sin(TAU * part)) / asin(0.97)


func pull_at(at: Vector3) -> Vector3:
	var way := global_position - at
	var near := pow(radius / maxf(way.length(), radius), 2.0)
	return way.normalized() * (pull * near + grab * near * near * near)


func up_from(at: Vector3) -> Vector3:
	var way := at - global_position
	return way.normalized() if way != Vector3.ZERO else Vector3.UP


func air_at(at: Vector3) -> float:
	return air * clampf(1.0 - (at.distance_to(global_position) - radius) / (radius * SKY), 0.0, 1.0)


## Where its cup is, for the crowd.
func cups() -> Array[Vector3]:
	return [] if _cup == Vector3.ZERO else [to_global(_cup * radius)]


func over_cup(at: Vector3) -> bool:
	if _cup == Vector3.ZERO:
		return false
	var from := to_local(at)
	return from.dot(_cup) > radius - CUP_DEPTH - 0.5 and from.dot(_cup) < radius + 2.0 and from.slide(_cup).length() < CUP_RADIUS


# --- For everything that has to know which way is up ----------------------

static func all(from: Node) -> Array[Node]:
	return from.get_tree().get_nodes_in_group(GROUP)


## The one that pulls hardest at a place, or null on a flat course.
static func strongest(from: Node, at: Vector3) -> Planet:
	var best: Planet = null
	var most := -1.0
	for each: Planet in all(from):
		var here := each.pull_at(at).length()
		if here > most:
			most = here
			best = each
	return best


## Up is `up`, and forward is as near to the usual forward as that allows.
static func facing(up: Vector3, forward := Vector3.FORWARD) -> Basis:
	if up == Vector3.UP and forward == Vector3.FORWARD:
		return Basis.IDENTITY
	var ahead := forward.slide(up)
	if ahead.length() < 0.01:
		ahead = Vector3.UP.slide(up)
	if ahead.length() < 0.01:
		ahead = Vector3.RIGHT.slide(up)
	return Basis.looking_at(ahead, up)
