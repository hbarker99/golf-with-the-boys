class_name Ball
extends RigidBody3D
## A golf ball with its own gravity direction, so it can end up upside down.

signal impacted(strength: float)

const RADIUS := 0.16
## How quickly spin fades by itself, rolling and in the air. In the air it has
## to last, or a high shot would land with none left.
const ROLL_FADE := 0.3
const AIR_FADE := 0.05
const SETTLE_SPEED := 0.15
## A rolling ball runs over anything lower than this, such as the join between
## two floors or the far lip of the cup.
const LIP := 0.06
## Up to this it still gets over, but loses speed.
const HIGH_LIP := 0.115
## It rolls up slopes as steep as ROLL_ON without bouncing off the foot of them.
## From there the bounce comes in, and by BOUNCE_OFF it is all bounce.
const ROLL_ON := 38.0
const BOUNCE_OFF := 60.0
## How long after leaving the ground a ball still counts as rolling.
const SKIM_TIME := 0.13
## Topspin makes the ball climb a wall it hits. This is how much of that is left.
const WALL_CLIMB := 0.35
const SETTLE_TIME := 0.4
## A ball at rest resists at least this much, so that a moving platform carries it.
const RESTING_GRIP := 4.25
## After this many bumpers in one shot they stop working on the ball, or it could
## bounce between them forever.
const MOST_BUMPS := 30

var up := Vector3.UP
## Which way a yaw of 0 faces. On a planet the ball takes it along wherever it goes.
var north := Vector3.FORWARD
## The planet that pulls hardest, or null on a flat course.
var planet: Planet
## Seconds since it was hit without coming to rest.
var adrift := 0.0
var ground_normal := Vector3.UP
var grounded := false
var settled := false
## Speed relative to whatever the ball is resting on.
var rest_speed := 0.0
var held := false
var wet := false
var color := Color.WHITE
## What its owner picked for it: pattern, trail, hat and so on. Never changes how it plays.
var look := {}

var _still_for := 0.0
var _last_velocity := Vector3.ZERO
var _last_spin := Vector3.ZERO
var _last_place := Vector3.ZERO
var _off_ground := 1.0
var _rolled_on := false
var _bumps := 0
## The planet whose cup it is over, which it doesn't touch until it is out again.
var _in_cup: Planet
var _material := PhysicsMaterial.new()
var _visual: Node3D


func _ready() -> void:
	add_to_group("balls")
	collision_layer = Build.LOOSE
	collision_mask = Build.SOLID | Build.LOOSE
	gravity_scale = 0.0
	can_sleep = false
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = AIR_FADE
	physics_material_override = _material
	_material.bounce = 0.6

	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)

	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	_visual = MeshInstance3D.new()
	_visual.mesh = mesh
	_visual.material_override = Build.material(color)
	add_child(_visual)
	# A stripe, so you can see the ball spin.
	var stripe := MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = RADIUS * 1.01
	ring.bottom_radius = RADIUS * 1.01
	ring.height = RADIUS * 0.28
	stripe.mesh = ring
	stripe.material_override = Build.material(Color("2b2f36"))
	_visual.add_child(stripe)

	Tuning.changed.connect(_apply_tuning)
	_apply_tuning()


## The part you see, which turns with the ball. Hang anything that is only for looks on it.
func visual() -> Node3D:
	return _visual


func _apply_tuning() -> void:
	mass = Tuning.value("mass")


## `spin` is how fast the surface of the ball turns, in metres a second. Forward
## is positive, so a putt that starts out rolling has the same spin as speed.
func launch(velocity: Vector3, spin := 0.0) -> void:
	freeze = false
	linear_velocity = velocity
	angular_velocity = up.cross(velocity).normalized() / RADIUS * spin
	_last_velocity = velocity
	_last_spin = angular_velocity
	_last_place = global_position
	_bumps = 0
	adrift = 0.0
	unsettle()


## On a planet, up depends on the place. `new_north` is for going back to a place
## where the ball was before, so that the same yaw still means the same direction.
func place(point: Vector3, new_up := Vector3.UP, new_north := Vector3.ZERO) -> void:
	planet = Planet.strongest(self, point)
	up = planet.up_from(point) if planet else new_up
	north = -Planet.facing(up, new_north if new_north else Vector3.FORWARD).z if planet else Vector3.FORWARD
	_touch_again()
	adrift = 0.0
	ground_normal = up
	held = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	global_position = point
	_last_place = point
	_off_ground = 1.0
	_bumps = 0
	PhysicsServer3D.body_set_state(
		get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	reset_physics_interpolation()
	unsettle()


## Freeze the ball while something else, such as a cannon, carries it.
func hold() -> void:
	held = true
	freeze = true
	unsettle()


## Out of the way for good, such as once it is in the hole.
func leave_play() -> void:
	hold()
	visible = false
	collision_layer = 0
	collision_mask = 0


func release(velocity: Vector3) -> void:
	held = false
	var so_far := adrift
	launch(velocity)
	adrift = so_far


## The direction of a yaw, along the ground.
func ahead(yaw: float) -> Vector3:
	if planet:
		return north.rotated(up, deg_to_rad(yaw))
	return Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw))


## The yaw that faces along `way`.
func yaw_of(way: Vector3) -> float:
	return rad_to_deg(north.signed_angle_to(way.slide(up), up))


func flying() -> bool:
	return _off_ground > 0.3


## Turns `up` and `north` to suit the place. A planet that turns takes them round with it.
func _find_up(at: Vector3, dt: float) -> void:
	planet = Planet.strongest(self, at)
	if planet == null:
		return
	var before := up
	up = planet.up_from(at)
	if before.dot(up) > -0.999:
		north = Quaternion(before, up) * north
	if grounded:
		north = north.rotated(up, planet.turning.dot(up) * dt)
	north = north.slide(up).normalized() if north.slide(up).length() > 0.01 else -Planet.facing(up).z
	var over := planet if planet.over_cup(at) else null
	if over != _in_cup:
		_touch_again()
		if over:
			_in_cup = over
			add_collision_exception_with(over)


func _touch_again() -> void:
	if is_instance_valid(_in_cup):
		remove_collision_exception_with(_in_cup)
	_in_cup = null


## Gravity here. On the ground only the planet underneath counts, or the ball would
## creep towards a big one nearby and never stop.
func _pull(at: Vector3) -> Vector3:
	if planet == null:
		return -up * Tuning.value("gravity")
	if grounded:
		return planet.pull_at(at)
	var sum := Vector3.ZERO
	for each: Planet in Planet.all(self):
		sum += each.pull_at(at)
	return sum


func flip_gravity() -> void:
	up = -up
	grounded = false
	_off_ground = 1.0
	unsettle()


func unsettle() -> void:
	settled = false
	_still_for = 0.0


## How fast the bottom of the ball rubs along whatever it is touching.
func _slip(spin: Vector3, along: Vector3) -> Vector3:
	return along + spin.cross(-up * RADIUS).slide(up)


## Friction to use for the next contact. On its own, one hard landing would grab
## all of the spin, so this picks the friction that uses up only the surface's
## share of it. That lets the ball hop on, check, and then creep back.
func _grip(state: PhysicsDirectBodyState3D, surface: Dictionary) -> float:
	var falling := -state.linear_velocity.dot(up)
	if grounded or falling < 1.0:
		return surface.friction
	var rubbing := _slip(state.angular_velocity, state.linear_velocity.slide(up)).length()
	# For a solid ball, 2/7 of its mass is what resists at the point of contact.
	var needed: float = surface.bite * rubbing * 2.0 / 7.0
	return clampf(needed / ((1.0 + _material.bounce) * falling), 0.0, 1.0)


## Tidies up what the physics made of the last step. It bounces a rolling ball off
## the foot of a ramp and off joins it should run straight over, and sends it far
## up walls. `velocity` is after all that, and this gives back what it should be.
func _smooth(state: PhysicsDirectBodyState3D, velocity: Vector3) -> Vector3:
	var before := _last_velocity
	var rolling := _off_ground < SKIM_TIME and absf(before.dot(ground_normal)) < 3.0
	for i in state.get_contact_count():
		var thing := state.get_contact_collider_object(i) as Node
		if not thing or thing is RigidBody3D or thing.is_in_group("bumpers"):
			continue
		var normal := state.get_contact_local_normal(i)
		if before.dot(normal) > -0.2 or state.get_contact_collider_velocity_at_position(i).length() > 1.0:
			continue
		if rolling and rad_to_deg(normal.angle_to(ground_normal)) > 1.0:
			var ahead := _look_ahead(state, state.get_contact_collider_position(i), before)
			if not ahead.is_empty():
				return _roll_onto(state, ahead, before, velocity)
		if normal.dot(up) < 0.5:
			var wall_up := up.slide(normal).normalized()
			var climb := (velocity - before).slide(normal).dot(wall_up)
			if climb > 0.0:
				velocity -= wall_up * climb * (1.0 - WALL_CLIMB)
			# The physics leaves out the gentlest bounces, and then the ball hugs the wall.
			var back := -before.dot(normal) * _material.bounce - velocity.dot(normal)
			if back > 0.0:
				velocity += normal * back
	return velocity


## The ground just past where the ball touched something. Empty if that is a wall.
## Lips and slopes only ever touch the ball low down, and what is past them is at
## least as high. Walls can be hollow, so seeing floor beyond is not enough.
func _look_ahead(state: PhysicsDirectBodyState3D, touched: Vector3, before: Vector3) -> Dictionary:
	var way := before.slide(ground_normal).normalized()
	var bottom := _last_place - ground_normal * RADIUS
	var height := (touched - bottom).dot(ground_normal)
	if height > HIGH_LIP + 0.01:
		return {}
	var past := touched + way * 0.03
	var high := past + ground_normal * (0.12 - (past - bottom).dot(ground_normal))
	var ray := PhysicsRayQueryParameters3D.create(high, high - ground_normal * 0.3, Build.SOLID)
	ray.hit_from_inside = true
	var hit := state.get_space_state().intersect_ray(ray)
	if hit.is_empty() or hit.normal == Vector3.ZERO or (hit.position - bottom).dot(ground_normal) > HIGH_LIP:
		return {}
	if (hit.position - bottom).dot(ground_normal) < height - 0.02:
		return {}
	var steep := rad_to_deg(ground_normal.angle_to(hit.normal))
	if steep > BOUNCE_OFF:
		return {}
	hit.steep = steep
	hit.keeps = 1.0 if steep > 5.0 else remap(clampf((hit.position - bottom).dot(ground_normal), LIP, HIGH_LIP), LIP, HIGH_LIP, 1.0, 0.6)
	return hit


func _roll_onto(state: PhysicsDirectBodyState3D, ahead: Dictionary, before: Vector3, bounced: Vector3) -> Vector3:
	var normal: Vector3 = ahead.normal
	var along := before.slide(normal).normalized() * before.length() * float(ahead.keeps)
	var bounce := smoothstep(ROLL_ON, BOUNCE_OFF, ahead.steep)
	if bounce == 0.0:
		var gap := (state.transform.origin - (ahead.position as Vector3)).dot(normal) - RADIUS
		if absf(gap) < 0.25:
			state.transform.origin -= normal * gap
		state.angular_velocity = _last_spin
		_rolled_on = true
		ground_normal = normal
	return along.lerp(bounced, bounce)


## Off a bumper the ball gets a kick, and always leaves at least as fast as it came.
func _bump(state: PhysicsDirectBodyState3D, velocity: Vector3, before: Vector3, normal: Vector3, bumper: Node) -> Vector3:
	var way := normal
	# Catching the underside of one must not fire the ball into the floor.
	if normal.dot(up) < 0.0:
		way = normal.slide(up).normalized()
		velocity -= up * minf(0.0, velocity.dot(up))
	if way == Vector3.ZERO or _bumps >= MOST_BUMPS or before.dot(normal) > -0.01:
		return velocity
	_bumps += 1
	bumper.call("bump")
	var beside := velocity.slide(way)
	var out := maxf(Tuning.value("bumper_kick"), sqrt(maxf(0.0, before.length_squared() - beside.length_squared())))
	velocity = beside + way * maxf(out, velocity.dot(way))
	# Its old spin would drag it back as soon as it touched the ground.
	state.angular_velocity = up.cross(velocity) / RADIUS
	return velocity


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var velocity := state.linear_velocity
	var at := state.transform.origin
	_find_up(at, dt)
	wet = Water.at(at)
	var pull := _pull(at) * (Tuning.value("water_pull") if wet else 1.0)
	var surface := Surfaces.at(state.transform.origin - up * RADIUS)
	_material.bounce = clampf(Tuning.value("bounce") * surface.bounce, 0.0, 0.98)
	_material.friction = _grip(state, surface)

	var before := _last_velocity
	_rolled_on = false
	velocity = _smooth(state, velocity)
	var change := (velocity - before).length()
	if change > 1.2:
		impacted.emit(change)

	velocity += pull * dt
	velocity *= exp(-(Tuning.value("drag") + (planet.air_at(at) if planet else 0.0)) * dt)

	grounded = _rolled_on
	var ground_velocity := Vector3.ZERO
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		var collider := state.get_contact_collider_object(i)
		if collider is Node and collider.is_in_group("bumpers"):
			velocity = _bump(state, velocity, before, normal, collider)
		elif collider is Crate and collider.take_hit(
				state.get_contact_collider_position(i), before, -before.dot(normal) * mass):
			# Smash through instead of bouncing off, but lose some speed.
			velocity = before * 0.6
		elif normal.dot(up) > 0.5 and not grounded:
			grounded = true
			ground_normal = normal
			ground_velocity = state.get_contact_collider_velocity_at_position(i)

	if wet:
		# Still water, except that a moving floor takes the ball with it.
		var past := velocity - ground_velocity
		var slower := exp(-Tuning.value("water_drag") * dt)
		velocity = ground_velocity + past * slower
		state.angular_velocity *= slower

	# A sphere never stops rolling by friction alone, so slow it down by hand.
	if grounded:
		var relative := velocity - ground_velocity
		var along := relative - ground_normal * relative.dot(ground_normal)
		var speed := along.length()
		if speed > 0.0001:
			var resist := Tuning.value("roll")
			if settled:
				resist = maxf(resist, RESTING_GRIP)
			var slowed := maxf(0.0, speed - resist * surface.roll * dt)
			velocity += along * (slowed / speed - 1.0)
			# Spin that the ball isn't rolling with is left for the ground to use up.
			if _slip(state.angular_velocity, along).length() < maxf(0.4, speed * 0.2):
				state.angular_velocity *= slowed / speed
	angular_damp = ROLL_FADE if grounded else AIR_FADE
	rest_speed = (velocity - ground_velocity).length()

	if rest_speed < SETTLE_SPEED + pull.length() * dt:
		_still_for += dt
	else:
		_still_for = 0.0
	settled = _still_for > SETTLE_TIME
	adrift = 0.0 if settled else adrift + dt

	if settled and grounded and planet and planet.turning != Vector3.ZERO:
		# Carried round exactly, or it would creep away during a long wait.
		var middle := planet.global_position
		var turn := Quaternion(planet.turning.normalized(), planet.turning.length() * dt)
		velocity = (middle + turn * (at - middle) - at) / dt
		state.angular_velocity = planet.turning

	_off_ground = 0.0 if grounded else _off_ground + dt
	state.linear_velocity = velocity
	_last_velocity = velocity
	_last_spin = state.angular_velocity
	_last_place = state.transform.origin
