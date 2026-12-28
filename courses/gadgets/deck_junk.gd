extends Node3D
## Things that aren't tied down on a ship and slide about whenever it leans: a grand piano
## that plays a chord when it is hit, or a deck chair. They stay wherever they end up.
## `what` is "piano" or "chair", and `weight` how heavy it is next to the ball's 1.9.

var _course: Course
var _body: RigidBody3D
var _chord: AudioStreamPlayer3D
var _quiet := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	var piano := str(piece.data.get("what", "chair")) == "piano"
	_body = RigidBody3D.new()
	_body.add_to_group("loose")
	_body.collision_layer = Build.LOOSE
	_body.collision_mask = Build.SOLID | Build.LOOSE
	_body.mass = piece.number("weight", 9.0 if piano else 1.4)
	_body.gravity_scale = Tuning.value("gravity") / 9.8
	_body.axis_lock_angular_x = true
	_body.axis_lock_angular_z = true
	_body.linear_damp = 0.5
	_body.angular_damp = 1.5
	_body.can_sleep = false
	var slippery := PhysicsMaterial.new()
	slippery.friction = 0.08
	slippery.bounce = 0.25
	_body.physics_material_override = slippery
	add_child(_body)
	if piano:
		_build_piano()
	else:
		_build_chair(Color(piece.data.get("color", "ff8b5a")))


func _build_piano() -> void:
	var black := Build.material(Color("1a1417"))
	var size := Vector3(2.6, 1.6, 2.4)
	Build.collision(_body, Build.box_shape(size), Vector3.UP * 0.8)
	Build.mesh(_body, Build.box_mesh(Vector3(2.6, 0.6, 1.4)), Vector3(0, 1.3, 0.5), black)
	Build.mesh(_body, Build.cylinder_mesh(1.15, 0.6), Vector3(-0.15, 1.3, -0.05), black)
	Build.mesh(_body, Build.box_mesh(Vector3(2.3, 0.1, 0.4)), Vector3(0, 1.3, 1.3), Build.material(Color.WHITE))
	var lid := Build.mesh(_body, Build.box_mesh(Vector3(2.3, 0.08, 2.0)), Vector3(-0.35, 2.25, -0.2), black)
	lid.rotation.z = 0.6
	for at: Vector3 in [Vector3(-1.0, 0.5, 0.8), Vector3(1.0, 0.5, 0.8), Vector3(0, 0.5, -0.9)]:
		Build.mesh(_body, Build.cylinder_mesh(0.12, 1.0), at, black)
	_chord = AudioStreamPlayer3D.new()
	_chord.stream = _make_chord()
	_chord.unit_size = 14.0
	_body.add_child(_chord)
	_body.contact_monitor = true
	_body.max_contacts_reported = 6
	_body.body_entered.connect(_on_hit)


func _build_chair(color: Color) -> void:
	Build.collision(_body, Build.box_shape(Vector3(0.95, 0.8, 1.9)), Vector3.UP * 0.4)
	var cloth := Build.material(color)
	var wood := Build.material(Color("a87545"))
	Build.mesh(_body, Build.box_mesh(Vector3(0.9, 0.12, 1.2)), Vector3(0, 0.5, 0.35), cloth)
	Build.mesh(_body, Build.box_mesh(Vector3(0.9, 0.12, 0.95)), Vector3(0, 0.78, -0.6), cloth).rotation.x = 0.7
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.35, 0.85]:
			Build.mesh(_body, Build.box_mesh(Vector3(0.1, 0.5, 0.1)), Vector3(x, 0.25, z), wood)


## A minor chord, a bit out of tune, dying away.
func _make_chord() -> AudioStreamWAV:
	var rate := 22050
	var bytes := PackedByteArray()
	bytes.resize(rate * 4)
	for i in rate * 2:
		var time := float(i) / rate
		var sum := 0.0
		for note: float in [130.8, 196.0, 261.6, 312.5, 392.9]:
			sum += (sin(TAU * note * time) + 0.4 * sin(TAU * note * 2.0 * time) * exp(-time * 3.0)) * exp(-time * 2.2)
		bytes.encode_s16(i * 2, int(clampf(sum * 0.13, -1.0, 1.0) * 32000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = rate
	made.data = bytes
	return made


func _on_hit(other: Node) -> void:
	if other is Ball and other.linear_velocity.length() > 2.0 and _quiet <= 0.0:
		_course.announce(self, &"play")


func play() -> void:
	_quiet = 0.4
	_chord.pitch_scale = [1.0, 0.89, 1.19, 1.33][randi() % 4]
	_chord.play()


func _physics_process(delta: float) -> void:
	_quiet -= delta
	for ship in get_tree().get_nodes_in_group("ship"):
		_body.apply_central_force(ship.global_basis.x * ship.lean_now() * 1.25 * _body.mass)
	if _body.global_position.y < _course.lost_below():
		_body.queue_free()
		set_physics_process(false)
