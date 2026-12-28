class_name Hazards
## The parts of a course that are out to get you.


## A loose body that lava or water should deal with.
static func is_ball(body: Node) -> bool:
	return body is Ball and not (body as Ball).held


## Throws every ball near a point away from it.
static func shove_balls(from: Node3D, at: Vector3, reach: float, force: float) -> void:
	for ball: Ball in from.get_tree().get_nodes_in_group("balls"):
		var away := ball.global_position - at
		if ball.held or away.length() > reach:
			continue
		var near := 1.0 - away.length() / reach
		ball.linear_velocity += (away.normalized() + ball.up * 0.8) * force * (0.4 + 0.6 * near)
		ball.unsettle()


class Lava extends Area3D:
	## Swallows whatever falls in.
	static var _look: ShaderMaterial
	var course: Course
	## Round if it has a radius, and otherwise as big as the sheet.
	var radius := 0.0
	var sheet := Vector3.ZERO
	var deep := 6.0

	static func look() -> ShaderMaterial:
		if _look == null:
			var shader := Shader.new()
			shader.code = """
shader_type spatial;
render_mode unshaded;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 hash(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}
void fragment() {
	// Chunky pixels, like an old console.
	vec2 p = floor(world.xz * 5.0) / 5.0 / 6.0;
	vec2 cell = floor(p);
	float near = 9.0;
	float next = 9.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			vec2 c = cell + vec2(float(x), float(y));
			vec2 h = hash(c);
			float d = distance(p, c + 0.5 + 0.38 * sin(TIME * 0.35 + 6.283 * h));
			if (d < near) { next = near; near = d; } else if (d < next) { next = d; }
		}
	}
	float edge = next - near;
	vec3 hot = edge < 0.06 ? vec3(1.0, 0.92, 0.45) : (edge < 0.14 ? vec3(1.0, 0.68, 0.12)
		: (edge < 0.32 ? vec3(0.98, 0.42, 0.06) : vec3(0.82, 0.22, 0.04)));
	ALBEDO = hot;
}
"""
			_look = ShaderMaterial.new()
			_look.shader = shader
		return _look

	func _ready() -> void:
		add_to_group("lava")
		collision_mask = Build.LOOSE
		body_entered.connect(_on_body_entered)

	func covers(at: Vector3) -> bool:
		var inside := to_local(at)
		if inside.y > 0.1 or inside.y < -deep:
			return false
		if radius > 0.0:
			return Vector2(inside.x, inside.z).length() < radius
		return absf(inside.x) < sheet.x / 2.0 and absf(inside.z) < sheet.z / 2.0

	func _on_body_entered(body: Node3D) -> void:
		if Hazards.is_ball(body):
			course.burned.emit(body)
		elif body is Crate:
			(body as Crate).shatter.call_deferred(body.global_position)
		elif body is RigidBody3D and not body is Ball:
			body.queue_free()


class Axe extends AnimatableBody3D:
	## A blade on a long handle. The body turns around the top of the handle.
	var swing := 28.0
	var period := 3.6
	var course: Course

	func _physics_process(_delta: float) -> void:
		keep_time()

	func keep_time() -> void:
		rotation_degrees.z = swing * sin(TAU * course.clock / period)


class Dragon extends Node3D:
	## Breathes fire across the course in bursts, and shoves balls along with it.
	## Now and then it turns its head first.
	const BURN := 1.7
	const WARN := 0.7

	var course: Course
	var every := 5.5
	var push := 42.0
	var head: Node3D
	var fire: Area3D
	var flames: Node3D
	var spark: Node3D
	var _time := 0.0
	var _look := 0.0

	func _physics_process(delta: float) -> void:
		_time += delta
		var phase := fposmod(_time, every)
		if phase < delta:
			# Usually straight ahead, as if it weren't paying attention.
			_look = 0.0
			if not course.calm and course.dice.randf() < 0.35:
				_look = 25.0 if course.dice.randf() < 0.5 else -25.0
		head.rotation_degrees.y = lerpf(head.rotation_degrees.y, _look, 1.0 - exp(-3.0 * delta))
		var burning := phase > every - BURN
		spark.visible = phase > every - BURN - WARN
		flames.visible = burning
		if not burning:
			return
		flames.scale = Vector3.ONE * (1.0 + 0.06 * sin(_time * 40.0))
		var way := -fire.global_basis.z
		for body in fire.get_overlapping_bodies():
			if body is RigidBody3D and not (body is Ball and body.held):
				body.sleeping = false
				body.linear_velocity += way * push * delta
				if body is Ball:
					(body as Ball).unsettle()


class Drawbridge extends AnimatableBody3D:
	## Goes up and down by itself. Knocking its lever brings it down for a while.
	const UP := 60.0
	const PACE := 28.0
	const HOLD := 25.0
	var angle := 35.0
	## Seconds it stays down and up for. With 0 it only moves for the lever.
	var down_for := 0.0
	var up_for := 0.0
	var _target := 35.0
	var _time := 0.0
	var _held := 0.0

	func _ready() -> void:
		_target = angle
		rotation_degrees.x = -angle

	func trigger() -> void:
		if down_for > 0.0:
			_held = HOLD
			_time = 0.0
		else:
			_target = UP if _target == 0.0 else 0.0

	func _physics_process(delta: float) -> void:
		if down_for > 0.0:
			_held -= delta
			if _held <= 0.0:
				_time += delta
			_target = 0.0 if fposmod(_time, down_for + up_for) < down_for else UP
		angle = move_toward(angle, _target, PACE * delta)
		rotation_degrees.x = -angle


class Lever extends Area3D:
	## Knock it with a ball to work something else on the course.
	var course: Course
	var target := ""
	var stick: Node3D
	var _over := false
	var _rest := 0.0

	func _ready() -> void:
		collision_mask = Build.LOOSE
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_rest -= delta
		stick.rotation_degrees.z = lerpf(stick.rotation_degrees.z, -35.0 if _over else 35.0, 1.0 - exp(-10.0 * delta))

	func _on_body_entered(body: Node3D) -> void:
		if body is Ball and _rest <= 0.0:
			_rest = 1.5
			_over = not _over
			course.trigger(target)


class Whirlwind extends Area3D:
	## Carries a ball round and up, then throws it roughly at its target.
	const LOB := 10.0
	var height := 25.0
	var target := Vector3.ZERO
	## How far off the throw can be, either way, in degrees.
	var wobble := 22.0
	var course: Course
	var swirl: Node3D
	var _resting := {}
	var _time := 0.0

	func _physics_process(delta: float) -> void:
		_time += delta
		swirl.rotation.y -= delta * 5.0
		for body in get_overlapping_bodies():
			if not Hazards.is_ball(body) or _time < float(_resting.get(body.get_instance_id(), 0.0)):
				continue
			var ball: Ball = body
			var from := ball.global_position - global_position
			var climbed := clampf(from.y / height, 0.0, 1.0)
			from.y = 0.0
			var out := from.normalized() if from.length() > 0.2 else Vector3.RIGHT
			var round := out.cross(Vector3.DOWN)
			var there := target - ball.global_position
			var flat := Vector3(there.x, 0, there.z)
			if climbed > 0.85 and round.dot(flat.normalized()) > 0.9:
				# Lob it so that it comes down a bit short, because it will bounce on.
				var pull := Tuning.value("gravity")
				var seconds := (LOB + sqrt(maxf(0.0, LOB * LOB - 2.0 * pull * there.y))) / pull
				var off := 0.0 if course.calm else deg_to_rad(course.dice.randf_range(-wobble, wobble))
				ball.linear_velocity = flat.rotated(Vector3.UP, off) * 0.75 / seconds + Vector3.UP * LOB
				# Spinning backwards, so that it has a chance of staying up there.
				ball.angular_velocity = -ball.up.cross(flat).normalized() * 14.0 / Ball.RADIUS
				_resting[ball.get_instance_id()] = _time + 3.0
				continue
			var reach := 1.5 + climbed * climbed * 4.0
			var want := round * 13.0 + out * (reach - from.length()) * 4.0 + Vector3.UP * (12.0 if climbed < 0.9 else 0.0)
			ball.linear_velocity = ball.linear_velocity.lerp(want, 1.0 - exp(-7.0 * delta))
			ball.unsettle()


class Portal extends Area3D:
	## Sends balls out of another portal, still moving. Without `to` it is an exit.
	var course: Course
	var to := ""

	func _ready() -> void:
		collision_mask = Build.LOOSE
		body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if to != "" and Hazards.is_ball(body) and course.pieces.has(to):
			_send.call_deferred(body)

	func _send(ball: Ball) -> void:
		var out: Piece = course.pieces[to]
		var way := -out.global_basis.z
		var fast := out.number("speed", clampf(ball.linear_velocity.length(), 6.0, 18.0))
		ball.place(out.global_position + way * 2.0 + Vector3.UP * 2.0)
		ball.launch(way * fast)
		course.whoosh.emit(out.global_position)


class Geyser extends Area3D:
	## Bubbles, then goes off and throws anything near it. Not in every game.
	const WARN := 1.4
	const BLOW := 1.8
	var course: Course
	var force := 60.0
	var bubbles: Node3D
	var plume: Node3D
	var _wait := 0.0

	func _ready() -> void:
		collision_mask = Build.LOOSE
		_wait = course.dice.randf_range(8.0, 35.0)

	func _physics_process(delta: float) -> void:
		_wait -= delta
		bubbles.visible = _wait < WARN
		bubbles.position.y = 0.4 * sin(_wait * 18.0)
		plume.visible = _wait < 0.0
		if _wait >= 0.0:
			return
		plume.scale.y = clampf(minf(-_wait * 5.0, (BLOW + _wait) * 4.0), 0.05, 1.0)
		for body in get_overlapping_bodies():
			if body is RigidBody3D and not (body is Ball and body.held):
				var away: Vector3 = body.global_position - global_position
				away.y = 0.0
				body.sleeping = false
				body.linear_velocity += (Vector3.UP + away.normalized() * 0.35) * force * delta
				if body is Ball:
					(body as Ball).unsettle()
		if _wait < -BLOW:
			_wait = course.dice.randf_range(20.0, 50.0)


class Volcano extends Node3D:
	## Now and then lobs a rock on to the course, which stays where it lands.
	const FLIGHT := 1.7
	const MOST := 6
	var course: Course
	var over := Rect2()
	var _wait := 0.0
	var _rocks: Array[Node] = []

	func _ready() -> void:
		_wait = course.dice.randf_range(12.0, 40.0)

	func _physics_process(delta: float) -> void:
		_wait -= delta
		if _wait > 0.0:
			return
		_wait = course.dice.randf_range(15.0, 45.0)
		throw(Vector2(
			course.dice.randf_range(over.position.x, over.end.x),
			course.dice.randf_range(over.position.y, over.end.y)))

	func throw(target: Vector2) -> void:
		var ray := PhysicsRayQueryParameters3D.create(
			Vector3(target.x, 80, target.y), Vector3(target.x, -10, target.y), Build.SOLID)
		var ground := get_world_3d().direct_space_state.intersect_ray(ray)
		if ground.is_empty() or course.in_lava(ground.position):
			return
		var rock := Rock.new()
		rock.course = course
		course.add_child(rock)
		var pull := Vector3.DOWN * Tuning.value("gravity")
		# Where its middle ends up, so that it lands on the spot and not short of it.
		var end: Vector3 = ground.position + ground.normal * Rock.SIZE
		var from := _clear_way(end, pull)
		rock.gravity_scale = 1.0
		rock.global_position = from
		rock.target = end
		rock.linear_velocity = _throw_speed(from, end, pull)
		rock.warn(ground.position)
		_rocks.append(rock)
		if _rocks.size() > MOST:
			var oldest: Variant = _rocks.pop_front()
			if is_instance_valid(oldest):
				oldest.queue_free()

	func _throw_speed(from: Vector3, end: Vector3, pull: Vector3) -> Vector3:
		return (end - from - pull * FLIGHT * FLIGHT * 0.5) / FLIGHT

	## Somewhere in the sky to throw from with nothing in between, trying the
	## volcano's side first and coming down steeper if it has to.
	func _clear_way(end: Vector3, pull: Vector3) -> Vector3:
		var space := get_world_3d().direct_space_state
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = SphereShape3D.new()
		query.shape.radius = Rock.SIZE
		query.collision_mask = Build.SOLID
		for reach: float in [1.0, 0.4, 0.1]:
			for turn: float in [0.0, 35.0, -35.0, 70.0, -70.0, 180.0]:
				var from := end + Vector3(-15 * reach, 50, -60 * reach).rotated(Vector3.UP, deg_to_rad(turn))
				var speed := _throw_speed(from, end, pull)
				var clear := true
				for i in 24:
					var time := FLIGHT * i / 25.0
					query.transform.origin = from + speed * time + pull * time * time * 0.5
					if query.transform.origin.distance_to(end) > Rock.NEAR and not space.intersect_shape(query, 1).is_empty():
						clear = false
						break
				if clear:
					return from
		return end + Vector3(0, 50, 0)


class Rock extends RigidBody3D:
	const SIZE := 1.3
	## It only hits things this close to where it is going, or it could get stuck on
	## something that swung into its way.
	const NEAR := 4.0
	var target := Vector3.ZERO
	var course: Course
	var _shadow: MeshInstance3D
	var _landed := false

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 0
		linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		mass = 40.0
		contact_monitor = true
		max_contacts_reported = 2
		continuous_cd = true
		var ball := SphereShape3D.new()
		ball.radius = SIZE
		Build.collision(self, ball)
		var lump := Build.sphere_mesh(SIZE * 1.1, 7)
		Build.mesh(self, lump, Vector3.ZERO, Build.material(Color("5d4152")))
		var glow := Build.mesh(self, Build.sphere_mesh(SIZE * 1.35, 7), Vector3.ZERO, Build.material(Color(1.0, 0.45, 0.1, 0.45)))
		glow.name = "Glow"
		body_entered.connect(_on_body_entered)

	func _physics_process(_delta: float) -> void:
		if global_position.distance_to(target) < NEAR or global_position.y < target.y:
			collision_layer = Build.SOLID
			collision_mask = Build.SOLID | Build.LOOSE
			set_physics_process(false)

	func warn(at: Vector3) -> void:
		_shadow = Build.mesh(course, Build.cylinder_mesh(1.8, 0.05), at + Vector3.UP * 0.08, Build.material(Color(0.9, 0.2, 0.05, 0.55)))

	func _exit_tree() -> void:
		if is_instance_valid(_shadow):
			_shadow.queue_free()

	func _on_body_entered(_body: Node) -> void:
		if _landed:
			return
		_landed = true
		course.boom.emit(global_position, true)
		Hazards.shove_balls(self, global_position, 6.0, 13.0)
		get_node("Glow").queue_free()
		# Stuck where it landed, and in everyone's way.
		set_deferred("freeze", true)
		course.shifted.emit()


class Falling extends AnimatableBody3D:
	## Hangs out of sight until it comes down across the course, and then it stays.
	const DROP := 45.0
	var course: Course
	var wait := 60.0
	var _height := DROP
	var _speed := 0.0
	var _down := false

	func _ready() -> void:
		position.y = _height
		visible = false

	func _physics_process(delta: float) -> void:
		wait -= delta
		if wait > 0.0 or _down:
			return
		visible = true
		_speed += 30.0 * delta
		_height = maxf(0.0, _height - _speed * delta)
		position.y = _height
		if _height == 0.0:
			_down = true
			course.boom.emit(global_position, true)
			Hazards.shove_balls(self, global_position, 9.0, 12.0)
			course.shifted.emit()


class Sheep extends RigidBody3D:
	## In the way, and not bothered.
	var weight := 0.0

	func _ready() -> void:
		add_to_group("loose")
		collision_layer = Build.LOOSE
		collision_mask = Build.SOLID | Build.LOOSE
		_weigh()
		Tuning.changed.connect(_weigh)
		angular_damp = 2.0
		linear_damp = 0.4
		Build.collision(self, Build.box_shape(Vector3(1.6, 1.9, 2.6)))
		var wool := Build.material(Color("fffaf0"))
		var dark := Build.material(Color("3a2f3c"))
		Build.mesh(self, Build.box_mesh(Vector3(1.6, 1.2, 2.2)), Vector3(0, 0.3, 0.1), wool)
		Build.mesh(self, Build.box_mesh(Vector3(0.8, 0.8, 0.8)), Vector3(0, 0.6, -1.3), dark)
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.7, 0.8]:
				Build.mesh(self, Build.box_mesh(Vector3(0.25, 0.7, 0.25)), Vector3(x, -0.6, z), dark)

	func _weigh() -> void:
		mass = weight if weight > 0.0 else Tuning.value("sheep_weight")
