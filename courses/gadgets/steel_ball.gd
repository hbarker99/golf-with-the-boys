extends Node3D
## The table's own pinball: a big steel one that never stops. It rolls down the slope,
## gets batted back up by the flippers, and a ball it hits is flung off the way it was hit. If it ever gets
## stuck, or leaves the table, it sorts itself out. `radius` and `weight` are its own.
## `floor_y` is the height under which it has fallen off and starts again.

## Its own gravity, a good deal more than the other balls get, so it charges down the slope.
const PULL := 45.0
## And this much more down the slope, on top. The table has to stay flat enough for golf.
const RUSH := 6.0
## Any faster and it would be a cannonball.
const FASTEST := 42.0
## Two of these always part at this speed or more.
const CLACK := 12.0
## The most it may ever move upwards, so that it runs up a slope but never takes off.
const HOP := 4.0
## The least speed a ball it hits is flung off with.
const FLING := 15.0
const HARDEST_FLING := 34.0

## If it hasn't got anywhere for this many seconds, it is jammed and starts again.
const JAMMED := 5.0

var _ball: Roller


class Roller extends RigidBody3D:
	var start := Vector3.ZERO
	var slow := 0.0
	var floor_y := -9.0
	var radius := 1.0
	var course: Course
	var flung := {}
	var downhill := Vector3.ZERO
	var stayed := 0.0
	var last := Vector3.ZERO

	func bump_away(from: Vector3, speed: float) -> void:
		var way := (global_position - from).slide(Vector3.UP).normalized()
		linear_velocity = way * maxf(speed, linear_velocity.length())

	## Straight away from its middle, with its own speed on top if it was rolling at the ball.
	func _fling(ball: Ball) -> void:
		if not is_instance_valid(ball) or ball.held or flung.get(ball, 0) > Engine.get_physics_frames():
			return
		flung[ball] = Engine.get_physics_frames() + 20
		var way := (ball.global_position - global_position).slide(Vector3.UP).normalized()
		if way == Vector3.ZERO:
			return
		var speed := maxf(ball.linear_velocity.length(), minf(HARDEST_FLING, FLING + maxf(0.0, linear_velocity.dot(way))))
		ball.linear_velocity = way * speed + Vector3.UP * 1.5
		ball.angular_velocity = Vector3.UP.cross(way) * speed / Ball.RADIUS
		ball.unsettle()

	func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
		var velocity := state.linear_velocity + Vector3.DOWN * PULL * state.step
		velocity += downhill * RUSH * state.step
		for i in state.get_contact_count():
			var thing := state.get_contact_collider_object(i) as Node
			var normal := state.get_contact_local_normal(i)
			if thing is Ball:
				_fling.call_deferred(thing)
			elif thing is Roller:
				var away := normal.slide(Vector3.UP).normalized()
				velocity += away * maxf(0.0, CLACK - velocity.dot(away))
			if thing and thing.is_in_group("bumpers") and thing.has_method("bump"):
				thing.call("bump")
				var kick := normal.slide(Vector3.UP).normalized()
				# Not straight back up the slope, or it would dance above a wall for ever.
				if kick.dot(downhill) > -0.8:
					velocity += kick * 6.0
		var flat := velocity.slide(Vector3.UP).limit_length(FASTEST)
		velocity = Vector3(flat.x, clampf(velocity.y, -20.0, HOP), flat.z)
		slow = slow + state.step if velocity.length() < 1.2 else 0.0
		if slow > 1.0:
			slow = 0.0
			velocity += Vector3.RIGHT.rotated(Vector3.UP, course.dice.randf() * TAU) * 9.0
		stayed += state.step
		if state.transform.origin.distance_to(last) > 2.0:
			last = state.transform.origin
			stayed = 0.0
		if state.transform.origin.y < floor_y or stayed > JAMMED:
			stayed = 0.0
			state.transform.origin = start
			velocity = Vector3.ZERO
		state.linear_velocity = velocity
		state.angular_velocity = Vector3.UP.cross(velocity) / radius


func _ready() -> void:
	# Once everything else is on the table too.
	await get_tree().physics_frame
	for body in get_tree().get_nodes_in_group("steel_goes_through"):
		_ball.add_collision_exception_with(body)


func setup(piece: Piece) -> void:
	var radius := piece.number("radius", 2.2)
	_ball = Roller.new()
	_ball.course = piece.course
	_ball.radius = radius
	_ball.mass = piece.number("weight", 60.0)
	_ball.floor_y = piece.number("floor_y", -9.0)
	_ball.downhill = Vector3.DOWN.slide(piece.global_basis.y).normalized()
	_ball.gravity_scale = 0.0
	_ball.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_ball.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	_ball.can_sleep = false
	_ball.contact_monitor = true
	_ball.max_contacts_reported = 6
	_ball.continuous_cd = true
	_ball.collision_layer = Build.LOOSE
	_ball.collision_mask = Build.SOLID | Build.LOOSE
	_ball.top_level = true
	var feel := PhysicsMaterial.new()
	feel.bounce = 0.55
	# No grip, or it climbs to a halt along a wall. Its spin is only for show.
	feel.friction = 0.0
	_ball.physics_material_override = feel
	add_child(_ball)
	_ball.position = piece.global_transform * Vector3(0, radius + 0.05, 0)
	_ball.start = _ball.position
	var shape := SphereShape3D.new()
	shape.radius = radius
	Build.collision(_ball, shape)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("aeb6cc")
	steel.metallic = 0.6
	steel.roughness = 0.25
	Build.mesh(_ball, Build.sphere_mesh(radius, 32), Vector3.ZERO, steel)
	# A band, so you can see it roll.
	Build.mesh(_ball, Build.cylinder_mesh(radius * 1.004, radius * 0.14), Vector3.ZERO, Build.material(Color("5a6488")))
