extends Node3D
## Two knights who charge past each other on either side of a barrier, stop, turn round and
## do it again, by the clock. The barrier runs along x = `barrier`, from z = `from` to `to`.
## The knights ride `side` metres to either side of it. A charge takes `charge` seconds and
## they wait `rest` at each end.
##
## A ball on the move that meets a horse going its way (towards -z) gets booted along to
## that lane's place in `aims`, [x, z] each. One that meets a horse coming the other way goes into the crowd. A ball
## lying still is left alone: these horses are very well trained.

const LONG := 2.7
const WIDE := 1.35
## A horse coming back has to meet a ball nearer the middle to count. The one going your
## way is more forgiving, since friends on a phone see it all a moment late.
const NARROW := 0.85
## Where the red and the green knight hold the lance, in life-size metres from the hooves.
const HAND := Vector3(0.35, 1.8, 0.12)

var _course: Course
var _file := ""
var _ground: GDScript
var _barrier := 12.0
var _from := -34.0
var _to := -116.0
var _side := 5.5
var _charge := 5.0
var _rest := 4.0
var _aims := [[4, -182], [16, -192]]
var _horses: Array[Node3D] = []
var _shapes: Array[CollisionShape3D] = []
var _legs := []
var _lances: Array[Node3D] = []
var _kicked := {}
var _models: GDScript
var _dust: Array[CPUParticles3D] = []
var _hooves: Array[AudioStreamPlayer3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_ground = _course.gadget("yard_ground.gd")
	_models = _course.gadget("yard_models.gd")
	_file = str(piece.data.get("lawn", ""))
	_barrier = piece.number("barrier", 12.0)
	_from = piece.number("from", -34.0)
	_to = piece.number("to", -116.0)
	_side = piece.number("side", 5.5)
	_charge = piece.number("charge", 5.0)
	_rest = piece.number("rest", 4.0)
	_aims = piece.data.get("aims", _aims)
	add_to_group("yard_joust")
	_tilt()
	for i in 2:
		_horses.append(_knight(["c22f2f", "2c56a5"][i], ["7a5236", "e9e4da"][i]))
	_pose()


## Planks up to the riders' knees, a rail along the top and a post at every join.
func _tilt() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var count := roundi(absf(_to - _from) / 4.0)
	var long := absf(_to - _from) / count
	var size := Vector3(0.24, 3.2, long)
	var fence: GDScript = _course.gadget("yard_fence.gd")
	var boards := []
	var rails := []
	var posts := []
	var feet := []
	var cloths := [[], []]
	for i in count + 1:
		var z := lerpf(_from, _to, float(i) / count)
		var up: float = _ground.height(_course, _file, _barrier, z)
		posts.append(Transform3D(Basis(), Vector3(_barrier, up + 0.75, z)))
		feet.append(Transform3D(Basis(), Vector3(_barrier, up + 0.1, z)))
		if i == count:
			break
		z = lerpf(_from, _to, (i + 0.5) / count)
		up = _ground.height(_course, _file, _barrier, z)
		Build.collision(body, Build.box_shape(Vector3(0.3, 3.2, long)), Vector3(_barrier, up + 0.6, z))
		boards.append(Transform3D(Basis(), Vector3(_barrier, up + 0.6, z)))
		rails.append(Transform3D(Basis(), Vector3(_barrier, up + 2.2, z)))
		cloths[i % 2].append(Transform3D(Basis(), Vector3(_barrier, up + 1.55, z)))
	fence.many(self, Build.box_mesh(size), boards, _models.planks(size))
	fence.many(self, Build.box_mesh(Vector3(0.42, 0.16, long)), rails, _models.planks(size, Color("8f6636"), 5.0))
	fence.many(self, Build.box_mesh(Vector3(0.36, 3.5, 0.36)), posts, _models.planks(size, Color("8f6636"), 5.0))
	fence.many(self, Build.box_mesh(Vector3(0.4, 1.0, 0.4)), feet, Build.material(Color("2b2a2c")))
	for i in 2:
		fence.many(self, Build.box_mesh(Vector3(0.3, 1.1, 1.3)), cloths[i], Build.material(Color(["9c2a2c", "c99a2e"][i])))


func _knight(tint: String, hide: String) -> Node3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	add_child(body)
	_shapes.append(Build.collision(body, Build.box_shape(Vector3(1.4, 4.0, 4.4)), Vector3.UP * 2.0))
	_raise_dust(body)
	var parts: Dictionary = _models.meshes(_course, "lincoln-joust.glb")
	if not parts.is_empty():
		_dress(body, parts, ["red", "green"][_horses.size()])
		return body
	var coat := Build.material(Color(hide))
	var cloth := Build.material(Color(tint))
	var steel := Build.material(Color("aab2b8"))
	Build.mesh(body, Build.sphere_mesh(0.85), Vector3(0, 2.1, 0), coat).scale = Vector3(0.8, 0.95, 2.1)
	Build.mesh(body, Build.box_mesh(Vector3(1.5, 1.5, 2.5)), Vector3(0, 2.1, 0.15), cloth)
	var neck := Build.mesh(body, Build.cylinder_mesh(0.48, 1.7, 0.3), Vector3(0, 3.0, -1.7), coat)
	neck.rotation.x = -0.65
	Build.mesh(body, Build.sphere_mesh(0.36), Vector3(0, 3.55, -2.45), coat).scale = Vector3(0.8, 0.9, 1.8)
	var tail := Build.mesh(body, Build.cylinder_mesh(0.2, 1.4, 0.06), Vector3(0, 1.9, 1.9), Build.material(Color("3a3230")))
	tail.rotation.x = -0.4
	Build.mesh(body, Build.cylinder_mesh(0.48, 1.5, 0.38), Vector3(0, 3.7, 0), steel)
	Build.mesh(body, Build.sphere_mesh(0.34), Vector3(0, 4.7, 0), steel)
	Build.mesh(body, Build.cylinder_mesh(0.18, 0.7, 0.05), Vector3(0, 5.2, 0), cloth)
	Build.mesh(body, Build.box_mesh(Vector3(0.15, 1.3, 0.95)), Vector3(-0.65, 3.6, -0.3), cloth)
	var legs := []
	for k in 4:
		var hip := Node3D.new()
		hip.position = Vector3(0.38 if k % 2 else -0.38, 1.7, -1.2 if k < 2 else 1.2)
		body.add_child(hip)
		Build.mesh(hip, Build.cylinder_mesh(0.13, 1.7, 0.18), Vector3.DOWN * 0.85, coat)
		legs.append(hip)
	_legs.append(legs)
	var arm := Node3D.new()
	arm.position = Vector3(0.6, 3.7, -0.2)
	body.add_child(arm)
	var lance := Build.mesh(arm, Build.cylinder_mesh(0.1, 6.0, 0.05), Vector3(0, 0, -2.0), Build.material(Color("f4efe2")))
	lance.rotation.x = -PI / 2.0
	_lances.append(arm)
	return body


## The real thing: a horse, its rider, a lance that comes down, and legs that bend.
func _dress(body: Node3D, parts: Dictionary, side: String) -> void:
	var whole := Node3D.new()
	whole.rotation.y = PI
	whole.scale = Vector3.ONE * _models.SCALE
	body.add_child(whole)
	_models.add(whole, parts, "horse_" + side)
	_models.add(whole, parts, "knight_" + side)
	var arm := Node3D.new()
	arm.position = HAND
	whole.add_child(arm)
	_models.add(arm, parts, "lance_" + side).rotation.y = 0.16
	_lances.append(arm)
	var legs := []
	for k in 4:
		var end := "front" if k < 2 else "back"
		var hip: Node3D = _models.add(whole, parts, "leg_%s_%s_up" % [side, end], Vector3(0.17 if k % 2 else -0.17, 1.06, 0.5 if k < 2 else -0.62))
		_models.add(hip, parts, "leg_%s_%s_low" % [side, end], Vector3(0, -0.47, 0.02 if k < 2 else -0.10))
		legs.append(hip)
	_legs.append(legs)


func _raise_dust(body: Node3D) -> void:
	var dust := CPUParticles3D.new()
	dust.amount = 26
	dust.lifetime = 1.1
	dust.emitting = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(0.6, 0.1, 1.6)
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 0.6
	dust.initial_velocity_max = 2.2
	dust.gravity = Vector3(0, -1.2, 0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1))
	dust.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.55, 0.42, 0.29, 0.5))
	fade.set_color(1, Color(0.62, 0.50, 0.37, 0.0))
	dust.color_ramp = fade
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	var look := StandardMaterial3D.new()
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.vertex_color_use_as_albedo = true
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.width = 32
	soft.height = 32
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	look.albedo_texture = soft
	puff.material = look
	dust.mesh = puff
	dust.position.y = 0.2
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(dust)
	_dust.append(dust)
	var path := _course.gadget_folder.path_join("../sounds/lincoln-hooves.ogg").simplify_path()
	if FileAccess.file_exists(path):
		var beat := AudioStreamPlayer3D.new()
		var stream := AudioStreamOggVorbis.load_from_file(path)
		stream.loop = true
		beat.stream = stream
		beat.unit_size = 14.0
		beat.max_distance = 90.0
		beat.volume_db = -4.0
		body.add_child(beat)
		_hooves.append(beat)


## Where a knight is at a time: how far along, 0 to 1, how fast that changes each second,
## and which way it faces, 1 for towards the court.
func _ride(which: int, clock: float) -> Dictionary:
	var whole := 2.0 * (_charge + _rest)
	var t := fposmod(clock + _rest * 0.5 + (whole / 2.0 if which else 0.0), whole)
	var back := t >= whole / 2.0
	t = fposmod(t, whole / 2.0)
	# Off gently, flat out in the middle, and up short at the far end.
	var part := clampf((t - _rest) / _charge, 0.0, 1.0)
	var along := smoothstep(0.0, 1.0, part)
	var pace := 6.0 * part * (1.0 - part) / _charge
	return {"along": 1.0 - along if back else along, "pace": pace, "way": -1.0 if back else 1.0,
		"turned": smoothstep(0.1, 0.6, clampf(t / _rest, 0.0, 1.0)), "ready": smoothstep(0.65, 1.0, clampf(t / _rest, 0.0, 1.0))}


func _pose() -> void:
	for i in 2:
		var now := _ride(i, _course.clock)
		var x := _barrier + (_side if i else -_side)
		var z := lerpf(_from, _to, now.along)
		var gallop: float = clampf(now.pace * 5.0, 0.0, 1.0)
		var beat := _course.clock * 13.0
		var horse := _horses[i]
		horse.position = Vector3(x, float(_ground.height(_course, _file, x, z)) + 0.28 * gallop * absf(sin(beat)), z)
		horse.rotation = Vector3(0.05 * gallop * sin(beat * 2.0), (0.0 if now.way > 0.0 else PI) + PI * (1.0 - now.turned), 0)
		_shapes[i].disabled = now.pace > 0.02 or (_shapes[i].disabled and _over_ball(horse))
		var jointed: bool = (_legs[i][0] as Node3D).get_child_count() > 0 and _legs[i][0] is MeshInstance3D
		for k in 4:
			var step := beat * 0.5 + (0.0 if k < 2 else 2.4) + (k % 2) * 0.7
			var hip := _legs[i][k] as Node3D
			hip.rotation.x = (-1.0 if jointed else 1.0) * 0.75 * gallop * sin(step)
			if jointed:
				# Folded on the way forward, straight on the way back.
				var fold := gallop * (0.35 + 1.0 * maxf(0.0, cos(step)))
				(hip.get_child(0) as Node3D).rotation.x = fold if k < 2 else fold * 0.8
		# Down it comes a moment before the charge, so you can see it coming.
		_lances[i].rotation.x = lerpf(-1.25 if jointed else 1.35, 0.0, maxf(now.ready, gallop))
		_dust[i].emitting = gallop > 0.5
		if i < _hooves.size() and _hooves[i].playing != (gallop > 0.2):
			_hooves[i].playing = gallop > 0.2


## How far along the yard each knight is, for those who are charging.
func charging() -> Array[float]:
	var found: Array[float] = []
	for i in 2:
		if _ride(i, _course.clock).pace > 0.02:
			found.append(_horses[i].position.z)
	return found


## Whether a ball lies where a horse has pulled up. Then the horse stands over it, and only
## gets in the way again once the ball has gone.
func _over_ball(horse: Node3D) -> bool:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var by := to_local(ball.global_position) - horse.position
		if absf(by.x) < 1.0 and absf(by.z) < 2.6 and by.y < 4.2:
			return true
	return false


func _physics_process(_delta: float) -> void:
	_pose()
	for i in 2:
		var now := _ride(i, _course.clock)
		var horse := _horses[i]
		if now.pace <= 0.02:
			_keep_low(horse)
			continue
		for ball: Ball in get_tree().get_nodes_in_group("balls"):
			if ball.held or ball.settled or ball.rest_speed < 0.4 or _course.clock - float(_kicked.get(ball, -9.0)) < 1.5:
				continue
			var at := to_local(ball.global_position)
			var by := at - horse.position
			if absf(by.x) < (WIDE if now.way > 0.0 else NARROW) and absf(by.z) < LONG and by.y < 3.0:
				_kicked[ball] = _course.clock
				if now.way > 0.0:
					# Up a little, then a long roll. It loses a bit when it lands.
					var way := Vector3(float(_aims[i][0]) - at.x, 0, float(_aims[i][1]) - at.z)
					var pace := sqrt(2.0 * 3.4 * way.length()) * _course.dice.randf_range(0.97, 1.05)
					way = way.normalized().rotated(Vector3.UP, _course.dice.randf_range(-0.012, 0.012))
					ball.launch(global_basis * (way * pace + Vector3.UP * 3.0))
				else:
					var over := _barrier + 13.5 + _course.dice.randf_range(0.0, 2.0) - at.x
					ball.launch(global_basis * Vector3(over / 1.7, 10.2, _course.dice.randf_range(-3.0, 3.0)))
				_course.announce(self, &"thump", [ball.global_position])


## A hard putt into a horse that is waiting would climb it and sail over the audience to
## the flag, and that one could be done on purpose from the gate.
func _keep_low(horse: Node3D) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var by := to_local(ball.global_position) - horse.position
		if not ball.held and absf(by.x) < 2.0 and absf(by.z) < 4.0 and by.y < 4.5 and ball.linear_velocity.y > 3.0:
			ball.linear_velocity.y = 3.0
			ball._last_velocity = ball.linear_velocity


func thump(at: Vector3) -> void:
	_course.whoosh.emit(at)
