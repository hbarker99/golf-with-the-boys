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
const SETTLE_TIME := 0.4

var up := Vector3.UP
var ground_normal := Vector3.UP
var grounded := false
var settled := false
## Speed relative to whatever the ball is resting on.
var rest_speed := 0.0
var held := false
var color := Color.WHITE

var _still_for := 0.0
var _last_velocity := Vector3.ZERO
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


func _apply_tuning() -> void:
	mass = Tuning.value("mass")


## `spin` is how fast the surface of the ball turns, in metres a second. Forward
## is positive, so a putt that starts out rolling has the same spin as speed.
func launch(velocity: Vector3, spin := 0.0) -> void:
	freeze = false
	linear_velocity = velocity
	angular_velocity = up.cross(velocity).normalized() / RADIUS * spin
	_last_velocity = velocity
	unsettle()


func place(point: Vector3, new_up := Vector3.UP) -> void:
	up = new_up
	ground_normal = new_up
	held = false
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	global_position = point
	PhysicsServer3D.body_set_state(
		get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	reset_physics_interpolation()
	unsettle()


## Freeze the ball while something else, such as a cannon, carries it.
func hold() -> void:
	held = true
	freeze = true
	unsettle()


func release(velocity: Vector3) -> void:
	held = false
	launch(velocity)


func flip_gravity() -> void:
	up = -up
	grounded = false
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


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var dt := state.step
	var velocity := state.linear_velocity
	var surface := Surfaces.at(state.transform.origin - up * RADIUS)
	_material.bounce = clampf(Tuning.value("bounce") * surface.bounce, 0.0, 0.98)
	_material.friction = _grip(state, surface)

	var before := _last_velocity
	var change := (velocity - before).length()
	if change > 1.2:
		impacted.emit(change)

	velocity -= up * Tuning.value("gravity") * dt
	velocity *= exp(-Tuning.value("drag") * dt)

	grounded = false
	var ground_velocity := Vector3.ZERO
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		var collider := state.get_contact_collider_object(i)
		if collider is Node and collider.is_in_group("bumpers"):
			var missing := Tuning.value("bumper_kick") - velocity.dot(normal)
			if missing > 0.0:
				velocity += normal * missing
				collider.call("bump")
		elif collider is Crate and collider.take_hit(
				state.get_contact_collider_position(i), before, -before.dot(normal) * mass):
			# Smash through instead of bouncing off, but lose some speed.
			velocity = before * 0.6
		elif normal.dot(up) > 0.5 and not grounded:
			grounded = true
			ground_normal = normal
			ground_velocity = state.get_contact_collider_velocity_at_position(i)

	# A sphere never stops rolling by friction alone, so slow it down by hand.
	if grounded:
		var relative := velocity - ground_velocity
		var along := relative - ground_normal * relative.dot(ground_normal)
		var speed := along.length()
		if speed > 0.0001:
			var slowed := maxf(0.0, speed - Tuning.value("roll") * surface.roll * dt)
			velocity += along * (slowed / speed - 1.0)
			# Spin that the ball isn't rolling with is left for the ground to use up.
			if _slip(state.angular_velocity, along).length() < maxf(0.4, speed * 0.2):
				state.angular_velocity *= slowed / speed
	angular_damp = ROLL_FADE if grounded else AIR_FADE
	rest_speed = (velocity - ground_velocity).length()

	if rest_speed < SETTLE_SPEED + Tuning.value("gravity") * dt:
		_still_for += dt
	else:
		_still_for = 0.0
	settled = _still_for > SETTLE_TIME

	state.linear_velocity = velocity
	_last_velocity = velocity
