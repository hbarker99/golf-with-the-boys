extends Node3D
## Carries everyone from Switchbacks to the next hole: the dragon asleep in the
## lava wakes up, snatches the balls out of the castle and flies off with them
## into the volcano's smoke. It uses what graveyard.gd has made, so it needs that.
##
## `to` is the course it goes to. `above` and `tee` are places in that course: the
## picture comes out of the smoke high up at `above`, looking at `tee`, and the
## game glides down from there.

signal arrived

const WAKE := 0.9
const BURST := 2.0
const CASTLE := 3.5
const CHASE := 5.35
const SMOKE := 9.7
const OVER := 10.3

## When it is where. It snatches the balls at SNATCH, over the hole.
const SNATCH := 4.7
const SMOKE_COLOR := Color("c0708c")

var to := ""

var _course: Course
var _above := Vector3(0, 60, 40)
var _tee := Vector3.ZERO
var _aboard: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _camera: Camera3D
var _time := 0.0
var _art: Node
var _sleeper: Node3D
var _asleep: Node3D
var _awake: Node3D
var _dragon: Node3D
var _wings: Array[Node3D] = []
var _splash: CPUParticles3D
var _fog: MeshInstance3D
var _route: Array = []
var _hole := Vector3.ZERO
var _whooshes := [BURST, SNATCH - 0.3, CHASE]


func setup(piece: Piece) -> void:
	_course = piece.course
	to = str(piece.data.get("to", ""))
	var above: Array = piece.data.get("above", [0, 60, 40])
	var tee: Array = piece.data.get("tee", [0, 0, 0])
	_above = Vector3(above[0], above[1], above[2])
	_tee = Vector3(tee[0], tee[1], tee[2])
	add_to_group("ride")
	set_process(false)


func board(color: Color, _from: Vector3) -> void:
	_aboard.append(color)


func leave(camera: Camera3D) -> void:
	_camera = camera
	_time = 0.0
	if not _get_ready():
		arrived.emit()
		return
	set_process(true)
	_process(0.0)


## False if something it needs is missing from the course.
func _get_ready() -> bool:
	var dressing: Piece = _course.pieces.get("graveyard")
	var green: Piece = _course.pieces.get("green")
	if dressing == null or green == null or dressing.get_child_count() == 0:
		return false
	_art = dressing.get_child(0)
	_sleeper = _art.find_child("Sleeper", true, false)
	_asleep = _art.find_child("SleeperHead", true, false)
	if _sleeper == null or _asleep == null:
		return false
	var cup: Array = green.data.get("cup", [0, 0])
	_hole = green.position + Vector3(cup[0], green.size(Vector3.ONE).y, cup[1])
	_awake = _model(_sleeper, "graveyard-dragon-head.glb", "painted")
	_dragon = Node3D.new()
	add_child(_dragon)
	var body := _model(_dragon, "graveyard-flyer.glb", "scales")
	var head := _model(_dragon, "graveyard-dragon-head.glb", "painted")
	if _awake == null or body == null or head == null:
		return false
	_awake.transform = _asleep.transform
	_awake.visible = false
	head.position = Vector3(0, 1.2, -14.4)
	for side: float in [1.0, -1.0]:
		var wing := _model(_dragon, "graveyard-wing.glb", "scales")
		if wing == null:
			return false
		wing.position = Vector3(side * 1.7, 1.0, -2.2)
		wing.scale.x = side
		_wings.append(wing)
	_dragon.scale = Vector3.ONE * 0.8
	_dragon.visible = false
	for i in _aboard.size():
		var ball := MeshInstance3D.new()
		ball.mesh = Build.sphere_mesh(0.62, 12)
		ball.material_override = Build.material(_aboard[i], 0.25)
		ball.set_meta("ps1", "keep")
		ball.visible = false
		add_child(ball)
		_balls.append(ball)
	_splash = CPUParticles3D.new()
	_splash.emitting = false
	_splash.one_shot = true
	_splash.explosiveness = 0.95
	_splash.amount = 90
	_splash.lifetime = 2.2
	_splash.direction = Vector3.UP
	_splash.spread = 38.0
	_splash.gravity = Vector3.DOWN * 26.0
	_splash.initial_velocity_min = 14.0
	_splash.initial_velocity_max = 34.0
	_splash.mesh = Build.box_mesh(Vector3.ONE * 1.1)
	_splash.material_override = Build.material(Color("ff9a2a"), 1.0)
	_splash.set_meta("ps1", "glow")
	_splash.position = Vector3(-33, 1, -30)
	add_child(_splash)
	_fog = MeshInstance3D.new()
	_fog.mesh = Build.sphere_mesh(2.0, 12)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.disable_fog = true
	haze.albedo_color = Color(SMOKE_COLOR, 0.0)
	_fog.material_override = haze
	_fog.set_meta("ps1", "keep")
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fog)
	# Out of the lava, round over the castle, down to the hole, out over the gate,
	# past the giant's skull and away into the smoke. Each is a time and a place.
	_route = [[BURST - 0.4, Vector3(-32, -10, -26)], [BURST, Vector3(-32, -1, -28)], [2.7, Vector3(-36, 20, -38)], [3.6, Vector3(-46, 40, -58)],
		[4.2, Vector3(-22, 36, _hole.z + 2.0)], [SNATCH, _hole + Vector3(0, 5.2, 1.5)], [5.2, Vector3(18, 34, -63)],
		[6.0, Vector3(38, 46, -80)], [7.0, Vector3(34, 54, -130)], [8.2, Vector3(-4, 80, -205)], [9.4, Vector3(-66, 124, -272)], [10.6, Vector3(-125, 165, -330)], [11.6, Vector3(-170, 190, -370)]]
	return true


func _model(parent: Node, file: String, kind: String) -> MeshInstance3D:
	return _art.call("_model", parent, file, kind)


## Where the dragon is, along a smooth line through its route.
func _at(time: float) -> Vector3:
	var i := 1
	while i < _route.size() - 3 and time > _route[i + 1][0]:
		i += 1
	var t0: float = _route[i][0]
	var t1: float = _route[i + 1][0]
	var before: float = t1 - float(_route[i - 1][0])
	var after: float = float(_route[i + 2][0]) - t0
	var a: Vector3 = _route[i][1]
	var b: Vector3 = _route[i + 1][1]
	var speed_a: Vector3 = (b - _route[i - 1][1]) / before
	var speed_b: Vector3 = (_route[i + 2][1] - a) / after
	var u := clampf((time - t0) / (t1 - t0), 0.0, 1.0)
	var long := t1 - t0
	return a * (2 * u * u * u - 3 * u * u + 1) + speed_a * long * (u * u * u - 2 * u * u + u) \
		+ b * (3 * u * u - 2 * u * u * u) + speed_b * long * (u * u * u - u * u)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera):
		return
	while not _whooshes.is_empty() and _time > _whooshes[0]:
		_whooshes.pop_front()
		_course.whoosh.emit(_camera.global_position)
	_wake()
	_fly()
	_carry()
	_film()
	if _time >= OVER:
		set_process(false)
		_camera.look_at_from_position(_above, _tee)
		_fog.global_position = _above
		arrived.emit()


func _wake() -> void:
	var up := _time >= WAKE
	_asleep.visible = not up
	_awake.visible = up
	if up:
		# A jolt, then a good look at who woke it.
		var rise := smoothstep(0.0, 0.25, _time - WAKE)
		_awake.position = _asleep.position + Vector3.UP * rise * 1.6
		_awake.rotation_degrees = _asleep.rotation_degrees + Vector3(rise * 8.0, 0, sin(minf(_time - WAKE, 1.0) * 14.0) * 7.0 * (1.0 - minf(_time - WAKE, 1.0)))
	if _time >= BURST and _sleeper.visible:
		_sleeper.visible = false
		var tail: Piece = _course.pieces.get("tail")
		if tail:
			tail.visible = false
		_dragon.visible = true
		_splash.emitting = true


func _fly() -> void:
	if not _dragon.visible:
		return
	var here := _at(_time)
	var way := _at(_time + 0.06) - _at(_time - 0.06)
	var turn := _at(_time + 0.3) + _at(_time - 0.3) - here * 2.0
	_dragon.position = here
	if way.length() > 0.01:
		# Never quite straight up or down, and it leans into its turns.
		way.y = clampf(way.y, -1.2 * Vector2(way.x, way.z).length(), 1.2 * Vector2(way.x, way.z).length())
		var lean := clampf(turn.dot(way.cross(Vector3.UP).normalized()) * 0.09, -0.75, 0.75)
		_dragon.basis = (Basis.looking_at(way) * Basis(Vector3.BACK, -lean)).scaled_local(Vector3.ONE * 0.8)
	# Wings folded high for the dive into the castle, or they would go through the walls.
	var dive := smoothstep(0.55, 0.25, absf(_time - SNATCH))
	var flap := sin(_time * 7.5) * 0.55 + 0.12
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_wings[i].rotation.z = side * lerpf(flap, 1.15, dive)


## Each ball pops out of the hole and into a foot.
func _carry() -> void:
	const FEET := [Vector3(-1.5, -3.75, -2.6), Vector3(1.5, -3.75, -2.6), Vector3(-1.9, -4.05, 2.6), Vector3(1.9, -4.05, 2.6)]
	for i in _balls.size():
		var start := SNATCH - 0.55 + i * 0.05
		_balls[i].visible = _time >= start
		var foot: Vector3 = _dragon.global_transform * (FEET[i % 4] + Vector3.DOWN * 0.9 * (i / 4))
		var part := clampf((_time - start) / 0.6, 0.0, 1.0)
		_balls[i].global_position = _hole.lerp(foot, part * part) + Vector3.UP * sin(part * PI) * 1.5
		_balls[i].scale = Vector3.ONE * lerpf(0.3, 1.0, part)


func _film() -> void:
	var from := Vector3.ZERO
	var at := Vector3.ZERO
	var shake := 0.0
	if _time < BURST:
		var nose := _asleep.global_position
		var way := -_asleep.global_basis.z.normalized()
		var side := way.cross(Vector3.UP)
		from = nose + way * lerpf(9.5, 7.5, _time / BURST) + side * 4.0 + Vector3.UP * 3.0
		at = nose - way * 1.5 + Vector3.UP * (0.8 + smoothstep(0.0, 0.3, _time - WAKE))
		shake = 0.25 * smoothstep(0.3, 0.0, absf(_time - WAKE - 0.1)) + 0.15 * smoothstep(BURST - 0.4, BURST, _time)
	elif _time < CASTLE:
		from = Vector3(-9, 14, -9)
		at = Vector3(-32, 8, -29).lerp(_dragon.position, smoothstep(0.0, 0.6, _time - BURST))
		shake = 0.5 * smoothstep(0.8, 0.0, _time - BURST)
	elif _time < CHASE:
		from = _hole + Vector3(12.5, 2.6, 9.5)
		at = (_hole + Vector3(-4, 7, 0)).lerp(_dragon.position, smoothstep(0.3, 0.8, _time - CASTLE))
		shake = 0.35 * smoothstep(0.5, 0.0, absf(_time - SNATCH))
	else:
		# Low and behind, so that the balls hang in the picture.
		var ago := _at(_time - 0.33)
		var way := (_dragon.position - ago).normalized()
		var side := way.cross(Vector3.UP).normalized()
		var round := lerpf(1.0, -0.6, smoothstep(CHASE, SMOKE, _time))
		from = _dragon.position - way * 15.0 + side * 9.0 * round + Vector3.DOWN * 2.5
		at = _dragon.position + way * 5.0 + Vector3.DOWN * 0.5
	if shake > 0.0:
		from += Vector3(sin(_time * 61.0), sin(_time * 53.0), sin(_time * 47.0)) * shake
	_camera.fov = 65.0
	_camera.look_at_from_position(from, at)
	_fog.global_position = from
	var haze: StandardMaterial3D = _fog.material_override
	haze.albedo_color.a = smoothstep(SMOKE - 0.5, OVER - 0.25, _time)
	_fog.visible = haze.albedo_color.a > 0.0
