extends Node3D
## The moon that hangs in front of the flag. A ball that hits it brings it down. So does the
## organ, which plays when a ball goes in, and it gives up by itself once everyone has had
## `after` putts. It rolls the whole way down the nave
## to the verger, who isn't having it, and then all the way back, and stops a bit to one side.
## On the way down it throws balls aside, and on the way back it takes them along.

const R := 5.6
const HANGS := 0.15
## Real metres: where it hangs, where it's stopped, and where it ends up (east, north).
const HOME := Vector2(61.0, 0.0)
const STOP := 9.6
const REST := Vector2(58.6, 1.1)
## Seconds since it was hit: starts to roll, gets to the verger, sets off back, is home.
const OFF := 1.3
const THERE := 8.0
const BACK := 10.0
const DONE := 16.6
const FILMED := 17.8
const FOOT := 2.3

const MOON := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	vec3 rock = texture(picture, UV).rgb;
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = rock * 0.25;
	EMISSION = rock * (0.62 + 0.45 * edge) * vec3(1.0, 0.98, 0.93);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

var _course: Course
var _room: GDScript
var _kit: GDScript
var _after := 2
var _moon: Node3D
var _plain: MeshInstance3D
var _filmed: MultiMeshInstance3D
var _solid: AnimatableBody3D
var _shapes: Array[CollisionShape3D] = []
var _cable: Node3D
var _verger: Node3D
var _started := -1.0
## When the organ will have shaken it loose.
var _shaken := INF
var _pushed := {}
var _putts := {}
var _was_still := {}
var _said := 0
var _camera: Camera3D
var _before: Camera3D
var _passing := false


func setup(piece: Piece) -> void:
	_course = piece.course
	_room = _course.gadget("nave_room.gd")
	_kit = _course.gadget("square_kit.gd")
	_after = int(piece.number("after", 2.0))
	_moon = Node3D.new()
	add_child(_moon)
	var shape := SphereMesh.new()
	shape.radius = R
	shape.height = R * 2.0
	shape.radial_segments = 72
	shape.rings = 36
	var look: ShaderMaterial = _room.paint(MOON)
	look.set_shader_parameter("picture", _room.part("moon_picture"))
	_plain = Build.mesh(_moon, shape, Vector3.ZERO, look)
	_plain.rotation = Vector3(0.2, 0.3, 0)
	# The game makes a mesh see-through when it's in front of a ball, which is no good for the
	# star of the film. It leaves these alone.
	var one := MultiMesh.new()
	one.transform_format = MultiMesh.TRANSFORM_3D
	one.mesh = shape
	one.instance_count = 1
	one.set_instance_transform(0, _plain.transform)
	_filmed = MultiMeshInstance3D.new()
	_filmed.multimesh = one
	_filmed.material_override = look
	_filmed.visible = false
	_moon.add_child(_filmed)
	_solid = AnimatableBody3D.new()
	_solid.sync_to_physics = false
	add_child(_solid)
	var ball := SphereShape3D.new()
	ball.radius = R
	_shapes.append(Build.collision(_solid, ball, Vector3.UP * (R + HANGS)))
	# Round its foot, so that a ball bounces off and never gets wedged underneath.
	_shapes.append(Build.collision(_solid, Build.cone_shape(FOOT, 1.6, FOOT), Vector3.UP * 0.8))
	_cable = Node3D.new()
	add_child(_cable)
	var steel: ShaderMaterial = _room.paint(_room.CLOTH)
	steel.set_shader_parameter("tint", Color("4c4a48"))
	Build.mesh(_cable, Build.cylinder_mesh(0.05, 46.0), Vector3.UP * (R * 2.0 + HANGS + 23.0), steel)
	_cable.position = _room.spot(HOME.x, HOME.y)
	var light := OmniLight3D.new()
	light.light_color = Color("fff4df")
	light.light_energy = 1.2
	light.omni_range = 18.0
	_moon.add_child(light)
	_make_verger()
	_place(-1.0)
	_course.ball_holed.connect(_on_holed)


func _make_verger() -> void:
	_verger = Node3D.new()
	add_child(_verger)
	var models: GDScript = _course.gadget("yard_models.gd")
	var parts: Dictionary = models.meshes(_course, "lincoln-chapel.glb")
	models.add(_verger, parts, "warder").scale = Vector3.ONE * _room.SCALE
	_verger.rotation.y = PI


func rolling() -> bool:
	return _started >= 0.0 and _now() > OFF and _now() < DONE


func _now() -> float:
	return _course.clock - _started if _started >= 0.0 else -1.0


## Where it is `t` seconds after it was hit: east and north.
func _where(t: float) -> Vector2:
	if t <= OFF:
		return HOME
	if t < THERE:
		# Gathers speed, and pulls up short.
		var p := (t - OFF) / (THERE - OFF)
		return Vector2(lerpf(HOME.x, STOP, p * p * (2.6 - 1.6 * p)), 0.0)
	if t < BACK:
		return Vector2(STOP - 0.12 * sin((t - THERE) * 5.0) * (BACK - t) / (BACK - THERE), 0.0)
	var p := clampf((t - BACK) / (DONE - BACK), 0.0, 1.0)
	return Vector2(lerpf(STOP, REST.x, p * p * (2.6 - 1.6 * p)), REST.y * smoothstep(0.72, 1.0, p))


func _place(t: float) -> void:
	var at := _where(t)
	var up := HANGS
	if t >= 0.0:
		up = HANGS * (1.0 - smoothstep(0.0, 0.25, t))
	_moon.position = _room.spot(at.x, at.y, 0.0) + Vector3.UP * (R + up)
	var far: float = (HOME.x - at.x) * _room.SCALE / R
	if t > 0.0 and t < OFF:
		far += 0.05 * sin(t * 9.0) * (1.0 - t / OFF)
	_moon.rotation = Vector3(far, 0, 0)
	_solid.position = _room.spot(at.x, at.y, 0.0)


func _physics_process(delta: float) -> void:
	var t := _now()
	_place(t)
	var asleep := rolling()
	for each in _shapes:
		if each.disabled != asleep:
			each.disabled = asleep
	var balls: Array[Ball] = []
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not ball.held:
			balls.append(ball)
	if _started < 0.0:
		_count(balls)
		for ball in balls:
			var away := to_local(ball.global_position) - _solid.position
			var close := Vector2(away.x, away.z).length() < FOOT + 0.3 + ball.linear_velocity.length() * delta * 1.5 if away.y < 1.7 else away.distance_to(Vector3.UP * (R + HANGS)) < R + 0.4 + ball.linear_velocity.length() * delta
			if close and ball.linear_velocity.length() > 1.2:
				_go()
				return
		if _tired(balls) or _course.clock > _shaken:
			_go()
		return
	if asleep:
		_sweep(balls, t)


## Counts putts: a ball that lay still and now moves fast enough.
func _count(balls: Array[Ball]) -> void:
	for ball in balls:
		if ball.settled:
			_was_still[ball] = true
		elif _was_still.get(ball, false) and ball.linear_velocity.length() > 0.8:
			_was_still[ball] = false
			_putts[ball] = int(_putts.get(ball, 0)) + 1


## Everyone has had their putts, and lies still.
func _tired(balls: Array[Ball]) -> bool:
	if balls.is_empty():
		return false
	var game := _course.get_parent() as Sandbox
	if game and game.game_round:
		var anyone := false
		for player in game.game_round.players:
			if player.done:
				continue
			anyone = true
			if player.shots < _after or not is_instance_valid(player.ball) or not player.ball.settled:
				return false
			if player == game.game_round.current() and game.state == Sandbox.State.ROLLING:
				return false
		return anyone
	return balls.all(func(ball: Ball) -> bool: return ball.settled and int(_putts.get(ball, 0)) >= _after)


func _on_holed(ball: Ball) -> void:
	_course.announce(self, &"play", ["lincoln-organ.ogg", -4.0])
	if _started >= 0.0 or _shaken < INF:
		return
	# Not when that was the last one, or there would be nobody left to see it.
	var game := _course.get_parent() as Sandbox
	var left := false
	if game and game.game_round:
		for player in game.game_round.players:
			left = left or (not player.done and player.ball != ball)
	else:
		for other: Ball in get_tree().get_nodes_in_group("balls"):
			left = left or (other != ball and not other.held)
	if left:
		_shaken = _course.clock + 2.2


func play(file: String, volume: float) -> void:
	var path := _course.gadget_folder.path_join("../sounds").path_join(file).simplify_path()
	if not FileAccess.file_exists(path):
		return
	var made := AudioStreamPlayer.new()
	made.stream = AudioStreamOggVorbis.load_from_file(path)
	made.volume_db = volume
	add_child(made)
	made.play()
	made.finished.connect(made.queue_free)


func _go() -> void:
	_started = _course.clock
	_course.announce(self, &"let_go", [])


func _sweep(balls: Array[Ball], t: float) -> void:
	var here := _solid.position
	var speed: float = absf(_where(t + 0.02).x - _where(t - 0.02).x) / 0.04 * _room.SCALE
	var homeward := t > BACK
	var chairs := _chairs()
	if chairs:
		for side: float in [-1.0, 1.0]:
			for seat in chairs.SEATS:
				for ahead: float in [-0.8, 0.0, 0.8]:
					var x: float = side * (chairs.AISLE_SEAT + seat * chairs.SEAT) * _room.SCALE
					var i: int = chairs.chair_at(Vector3(x, 0, here.z + ahead + (-1.0 if homeward else 1.0) * 1.2))
					if i < 0:
						continue
					# It's round: near the middle it takes them with it, further out it only tips them over.
					if absf(x) < 4.6:
						chairs.fling(i, -1.0 if homeward else 1.0)
					elif not chairs._down[i]:
						chairs.topple(i, Vector3(side, 0, 0.3), 0)
	for ball in balls:
		var off := to_local(ball.global_position) - here
		if off.y > 9.0 or Vector2(off.x, off.z).length() > (5.0 if homeward else 2.6 + clampf(off.y, 0.0, 4.0) * 0.8) or _course.clock - float(_pushed.get(ball, -9.0)) < 0.45:
			continue
		_pushed[ball] = _course.clock
		var side := signf(off.x) if absf(off.x) > 0.05 else (1.0 if _course.dice.randf() < 0.5 else -1.0)
		var way: Vector3
		if homeward:
			# Ahead of it, and more or less down the middle.
			way = Vector3(-off.x * 0.8 + _course.dice.randf_range(-1.2, 1.2), 2.2, -(speed * 1.18 + 2.0))
		else:
			# Up and just out of its way, so that it can pick them up on the way back.
			way = Vector3(side * _course.dice.randf_range(1.6, 2.6), 3.5, _course.dice.randf_range(-3.0, 2.0))
		ball.unsettle()
		ball.linear_velocity = way
		ball.angular_velocity = Vector3.UP.cross(way) / ball.RADIUS


func _chairs() -> Node:
	for piece: Piece in _course.pieces.values():
		for each in piece.get_children():
			if each.has_method("chair_at"):
				return each
	return null


# What it looks like ----------------------------------------------------------

func let_go() -> void:
	_said = 0
	play("lincoln-moon.ogg", -2.0)
	_course.boom.emit(_moon.global_position, true)
	_before = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = 64
	_camera.far = _before.far if _before else 900.0
	add_child(_camera)
	_camera.make_current()
	_plain.visible = false
	_filmed.visible = true
	_film(0.0)


func _process(delta: float) -> void:
	var t := _now()
	_cable.visible = t < 0.0 or t < 0.9
	if t >= 0.0 and t < 0.9:
		_cable.position.y = -26.0 * t * t
	# The verger waits at the side, and steps out when it's on its way.
	var out := smoothstep(4.6, 6.4, t) * (1.0 - smoothstep(12.0, 14.0, t))
	var stand: Vector3 = _room.spot(5.6, lerpf(-6.6, 0.0, out))
	var moved := stand.distance_to(_verger.position)
	_verger.position = stand
	_verger.position.y = 0.07 * absf(sin(_course.clock * 9.0)) if moved > 0.01 else 0.0
	if t < 0.0:
		return
	if t > THERE - 0.2 and _said == 0:
		_said = 1
		_kit.say(_verger, "That's on loan.", 4.0)
		(_verger.get_child(-1) as Label3D).no_depth_test = true
	if t > DONE and _said == 1:
		_said = 2
		_course.boom.emit(_moon.global_position, false)
	if _camera:
		_film(t)
		var game := _course.get_parent() as Sandbox
		var skipped := false
		if game:
			game.hud.visible = false
			# Whoever's next can take the controller, or set their power, to skip it.
			skipped = _passing and game.state == Sandbox.State.AIMING or game.slider > 0.0 and t > 1.0 and game.state != Sandbox.State.ROLLING
			_passing = game.state == Sandbox.State.PASSING
		if t > FILMED or skipped:
			_stop_filming()


func _film(t: float) -> void:
	var moon := _moon.position
	var at: Vector3
	var aim := moon
	if t < 3.6:
		at = _room.spot(47.0, -1.0, 1.1)
		at.z = maxf(at.z, moon.z + 15.0)
		aim = moon + Vector3.DOWN * 0.5
	elif t < THERE - 1.3:
		# Low down at the west end, with it coming straight at you.
		at = _room.spot(7.0, -0.25, 0.75)
		aim = moon + Vector3.DOWN
	elif t < BACK + 0.9:
		at = _room.spot(5.2, -5.4, 1.5)
		aim = _room.spot(8.2, 0.4, 2.0)
	else:
		at = Vector3(1.5, 5.0, moon.z + 17.0)
		aim = moon + Vector3(0, -1.0, -3.0)
	_camera.look_at_from_position(global_transform * at, global_transform * aim)


func _stop_filming() -> void:
	if is_instance_valid(_before) and _camera.is_current():
		_before.make_current()
	var game := _course.get_parent() as Sandbox
	if game and not game.menu.visible:
		game.hud.visible = true
	_camera.queue_free()
	_camera = null
	_plain.visible = true
	_filmed.visible = false


func _exit_tree() -> void:
	if _camera:
		_stop_filming()
