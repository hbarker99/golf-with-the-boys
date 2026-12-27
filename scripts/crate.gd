class_name Crate
extends RigidBody3D
## Shatters away from wherever it was hit. Red ones explode as well.

signal broke(at: Vector3, explosive: bool)

const SIZE := 1.2
const MAX_PIECES := 320
const BLAST_RADIUS := 7.0
## How fast an explosive one can land without going off. Falling off a crate is about 5.
const SAFE_LANDING := 3.0
## Blasts throw anything heavier than this less far.
const NORMAL_WEIGHT := 1.2

static var _pieces: Array[RigidBody3D] = []

var explosive := false
## A crystal stays put until something breaks it, and has its own color.
var crystal := false
var tint := Color.WHITE
## Its own weight, or 0 to go by the sliders. The ball is 1.9.
var weight := 0.0
var _broken := false
var _last_velocity := Vector3.ZERO


func _ready() -> void:
	add_to_group("loose")
	add_to_group("crates")
	collision_layer = Build.LOOSE
	collision_mask = Build.SOLID | Build.LOOSE
	_weigh()
	Tuning.changed.connect(_weigh)
	contact_monitor = true
	max_contacts_reported = 6
	var color := _color()
	if crystal:
		freeze = true
		var spike := CylinderShape3D.new()
		spike.radius = SIZE * 0.45
		spike.height = SIZE * 2.0
		Build.collision(self, spike)
		for part: Array in [[0.0, 0.0, 2.4], [0.4, 0.2, 1.5], [-0.35, 0.3, 1.7], [0.1, -0.4, 1.4]]:
			Build.mesh(self, Build.cylinder_mesh(0.3, part[2], 0.0),
				Vector3(part[0], part[2] / 2.0 - SIZE, part[1]), Build.material(color, 0.6))
	elif explosive:
		var shape := CylinderShape3D.new()
		shape.radius = SIZE * 0.42
		shape.height = SIZE
		Build.collision(self, shape)
		Build.mesh(self, Build.cylinder_mesh(SIZE * 0.42, SIZE), Vector3.ZERO, Build.material(color))
		Build.mesh(self, Build.cylinder_mesh(SIZE * 0.43, SIZE * 0.2), Vector3.ZERO, Build.material(Color("f1d9a0")))
	else:
		Build.collision(self, Build.box_shape(Vector3.ONE * SIZE))
		Build.mesh(self, Build.box_mesh(Vector3.ONE * SIZE), Vector3.ZERO, Build.material(color))
		for x in [-1, 1]:
			for z in [-1, 1]:
				Build.mesh(self, Build.box_mesh(Vector3(0.14, SIZE * 1.02, 0.14)),
					Vector3(x, 0, z) * SIZE * 0.45, Build.material(Color("8f7a60")))


func _weigh() -> void:
	mass = weight if weight > 0.0 else _usual_weight()


func _usual_weight() -> float:
	return Tuning.value("barrel_weight" if explosive else "crate_weight")


## One that is heavier than its kind is that much harder to break.
func _toughness() -> float:
	return Tuning.value("crate_strength") * mass / _usual_weight()


func _color() -> Color:
	if crystal:
		return tint
	return Color("c4483c") if explosive else Color("b9a184")


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _broken:
		return
	var before := _last_velocity
	_last_velocity = state.linear_velocity
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i)
		if other is Ball:
			continue
		if state.get_contact_impulse(i).length() > Tuning.value("crate_strength") * mass / NORMAL_WEIGHT * 1.5:
			shatter.call_deferred(state.get_contact_collider_position(i))
			return
		# Go by speed, because a tumbling landing spreads its force over several points.
		if explosive:
			var closing := state.get_contact_collider_velocity_at_position(i) - before
			if closing.dot(state.get_contact_local_normal(i)) > SAFE_LANDING:
				shatter.call_deferred(state.get_contact_collider_position(i))
				return


## The ball reports its own hits, because a sleeping crate misses quick ones.
## Returns true if the ball should smash on through. Red ones blow it back.
func take_hit(at: Vector3, velocity: Vector3, strength: float) -> bool:
	if _broken or strength < _toughness():
		return false
	shatter.call_deferred(at, velocity * 0.5)
	return not explosive


func shatter(at: Vector3, push := Vector3.ZERO) -> void:
	if _broken or not is_inside_tree():
		return
	_broken = true
	var parts := 3
	var piece := SIZE / parts
	var look := Build.material(_color(), 0.5 if crystal else 0.0)
	for x in parts:
		for y in parts:
			for z in parts:
				# Leave gaps so it looks splintered, and the laptop has less to do.
				if (x + y + z) % 2 == 1:
					continue
				var offset := (Vector3(x, y, z) - Vector3.ONE) * piece
				var size := Vector3(piece, piece * randf_range(0.5, 0.95), piece) * 0.95
				var shard := RigidBody3D.new()
				shard.mass = 0.08
				shard.add_to_group("loose")
				shard.collision_layer = Build.LOOSE
				shard.collision_mask = Build.SOLID | Build.LOOSE
				Build.collision(shard, Build.box_shape(size))
				Build.mesh(shard, Build.box_mesh(size), Vector3.ZERO, look)
				get_parent().add_child(shard)
				shard.global_transform = global_transform.translated_local(offset)
				var away := shard.global_position - at
				var close := clampf(1.6 - away.length(), 0.3, 1.6)
				shard.linear_velocity = linear_velocity + push * randf_range(0.4, 1.0) \
					+ away.normalized() * close * randf_range(2.5, 5.0)
				shard.angular_velocity = Vector3(randf(), randf(), randf()) * 12.0 - Vector3.ONE * 6.0
				_pieces.append(shard)
	while _pieces.size() > MAX_PIECES:
		var oldest: Variant = _pieces.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	broke.emit(global_position, explosive)
	if explosive:
		_explode()
	queue_free()


func _explode() -> void:
	var here := global_position
	var force := Tuning.value("blast")
	for body in get_tree().get_nodes_in_group("loose") + get_tree().get_nodes_in_group("balls"):
		if body == self or not body is RigidBody3D or body.is_queued_for_deletion():
			continue
		var away: Vector3 = body.global_position - here
		var near := 1.0 - away.length() / BLAST_RADIUS
		if near <= 0.0:
			continue
		if body is Ball and body.held:
			continue
		body.sleeping = false
		var lift := (body as Ball).up if body is Ball else Vector3.UP
		var throw := 1.0 if body is Ball else minf(1.0, sqrt(NORMAL_WEIGHT / body.mass))
		body.linear_velocity += (away.normalized() + lift * 0.6) * force * near * throw
		if body is Ball:
			(body as Ball).unsettle()
		elif body is Crate and near > 0.35:
			# By its number, since it may be gone by then.
			var other := body.get_instance_id()
			get_tree().create_timer(randf_range(0.08, 0.2)).timeout.connect(
				func() -> void:
					var crate := instance_from_id(other) as Crate
					if crate:
						crate.shatter(here))


static func clear_pieces() -> void:
	_pieces.clear()
