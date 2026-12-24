class_name Contraptions
## The moving parts of the sandbox. They all keep running between shots.


class Shuttle extends AnimatableBody3D:
	## A platform that glides back and forth, carrying whatever is on it.
	var from := Vector3.ZERO
	var to: Vector3
	var period := 14.0
	var course: Course

	func _physics_process(_delta: float) -> void:
		keep_time()

	func keep_time() -> void:
		var wave := 0.5 - 0.5 * cos(TAU * course.clock / period)
		position = from.lerp(to, smoothstep(0.1, 0.9, wave))


class Blinker extends StaticBody3D:
	## A platform that vanishes and comes back.
	var shape: CollisionShape3D
	var visual: MeshInstance3D
	var offset := 0.0
	var period := 5.0
	## How long it is gone for, out of every period.
	var gone := 1.8
	var course: Course

	func _physics_process(_delta: float) -> void:
		var phase := fposmod(course.clock + offset, period)
		var solid := phase < period - gone
		shape.disabled = not solid
		var warning := phase > period - gone - 1.0 and fposmod(phase, 0.3) < 0.15
		visual.visible = solid and not warning


class Bumper extends StaticBody3D:
	## Kicks the ball away. The ball does the kicking; this just wobbles.
	var visual: Node3D

	func bump() -> void:
		var tween := create_tween()
		visual.scale = Vector3(1.3, 0.9, 1.3)
		tween.tween_property(visual, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


class Thruster extends Area3D:
	## Pushes everything inside it. `push` is an acceleration, and turns with the thruster.
	var push := Vector3.ZERO
	var arrows: Array[Node3D] = []
	var travel := 4.0
	var _time := 0.0

	func _physics_process(delta: float) -> void:
		_time += delta
		var force := global_basis * push
		for body in get_overlapping_bodies():
			if body is Ball and body.held:
				continue
			if body is RigidBody3D:
				body.sleeping = false
				body.apply_central_force(force * body.mass)
		var direction := push.normalized()
		for i in arrows.size():
			var along := fposmod(_time * 0.7 + float(i) / arrows.size(), 1.0)
			arrows[i].position = direction * (along - 0.5) * travel


class GravityPad extends Area3D:
	## Flips which way is down for any ball that touches it.
	var _cooling := {}
	var _time := 0.0

	func _ready() -> void:
		body_entered.connect(_on_body_entered)

	func _physics_process(delta: float) -> void:
		_time += delta

	func _on_body_entered(body: Node3D) -> void:
		if not body is Ball:
			return
		if _time - float(_cooling.get(body.get_instance_id(), -10.0)) < 0.7:
			return
		_cooling[body.get_instance_id()] = _time
		(body as Ball).flip_gravity()


class Cannon extends Node3D:
	## Swallows a ball, waits a moment, then fires it wherever it points.
	signal fired(at: Vector3)

	const PITCH := 38.0
	const SWEEP := 16.0
	var barrel: Node3D
	## How hard it fires, compared to the setting in the sliders.
	var power := 1.0
	var course: Course
	var _loaded: Array[Dictionary] = []

	func _ready() -> void:
		barrel = Node3D.new()
		barrel.position = Vector3(0, 1.3, 0)
		add_child(barrel)
		var tube := Build.mesh(barrel, Build.cylinder_mesh(0.75, 3.2, 0.6), Vector3(0, 0, -1.0), Build.material(Color("3c4350")))
		tube.rotation_degrees.x = -90
		Build.mesh(self, Build.cylinder_mesh(1.7, 0.25), Vector3(0, 0.1, 0), Build.material(Color("f0b429"), 0.3))
		var shape := CylinderShape3D.new()
		shape.radius = 1.8
		shape.height = 2.4
		var mouth := Build.area(self, Vector3(0, 1.2, 0), shape)
		mouth.body_entered.connect(_on_body_entered)

	func _on_body_entered(body: Node3D) -> void:
		if body is Ball and not body.held:
			for shot in _loaded:
				if shot.ball == body:
					return
			_loaded.append({"ball": body, "wait": 1.2})
			(body as Ball).hold.call_deferred()

	func _physics_process(delta: float) -> void:
		barrel.rotation_degrees = Vector3(PITCH, sin(course.clock * 0.9) * SWEEP, 0)
		var direction := -barrel.global_basis.z
		for shot in _loaded.duplicate():
			var ball: Variant = shot.ball
			if not is_instance_valid(ball) or (shot.wait < 1.1 and not ball.held):
				_loaded.erase(shot)
				continue
			shot.wait -= delta
			ball.global_position = ball.global_position.lerp(barrel.global_position, 0.12)
			if shot.wait <= 0.0:
				_loaded.erase(shot)
				ball.place(barrel.global_position + direction * 3.0)
				ball.release(direction * Tuning.value("cannon_power") * power)
				fired.emit(barrel.global_position)
