extends Node3D
## Takes everyone from one neon hole to the next, or ends the last one. `kind` is how:
##   slot     into the pinball machine with the coins
##   jackpot  up off the pinball table and out through the arcade window
##   drain    down the drain in the street and out of the pipe in the station
##   lift     a glass lift up the outside of a tower, to the rooftops
##   beam     turned into a signal by the dish, and put together again inside the game
##   scores   the high scores, a teddy for the winner, and a ticket for coming last
## `cup` is the top of the hole, `to` the next course, `tee` its tee and `tee_turn` the way it
## faces, in degrees. All in the courses' own coordinates, so put it at 0, 0, 0 and last.
## The next hole is built on the way, only to look at, so that the ride can end in it.

signal arrived

## Coin chutes and drains are far below everything, where nothing else is in the picture.
const BELOW := Vector3(0, -500, 0)
const PAINTS := ["ff4fa0", "2fd8ff", "ffd21f", "5dff6a", "9a5cff", "ff8a2a"]
const ACROSS: Array[float] = [0.0, -1.0, 1.0, -2.0, 2.0]
## Where the game's own camera sits, so that the end of the ride runs into it.
const CAMERA_FAR := 8.0
const CAMERA_PITCH := 22.0
## How long each kind takes, and when it changes over to the next hole.
const LENGTHS := {"slot": 6.2, "jackpot": 7.0, "drain": 7.4, "lift": 11.5, "beam": 8.6, "scores": 11.0}
const SWAPS := {"jackpot": 2.9, "drain": 4.5, "lift": 3.9, "beam": 4.2}

var to := ""

var _course: Course
var _kind := "slot"
var _cup := Vector3.ZERO
## Where the balls went in, when they come back out somewhere else.
var _from := Vector3.INF
var _tee := Vector3.ZERO
var _ahead := Vector3.FORWARD
var _colors: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _camera: Camera3D
var _time := 0.0
var _going := false
var _swapped := false
var _scores: Array = []
## Each shot is a list of [time, eye, look, how wide], gone through smoothly. With the name of
## a prop at the end, the places are measured from that.
var _shots: Array = []
var _stage: Course
var _to_build: Array = []
## What is only there during a ride.
var _made: Array[Node] = []
var _props := {}
var _veil: MeshInstance3D
var _veil_paint: StandardMaterial3D
var _said := {}
var _air_was := -1.0


func setup(piece: Piece) -> void:
	_course = piece.course
	to = str(piece.data.get("to", ""))
	_kind = str(piece.data.get("kind", _kind))
	_cup = Piece.to_vector(piece.data.get("cup"), Vector3.ZERO)
	_from = Piece.to_vector(piece.data.get("from"), Vector3.INF)
	_tee = Piece.to_vector(piece.data.get("tee"), Vector3.ZERO)
	_ahead = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(piece.number("tee_turn", 0.0)))
	add_to_group("ride")


func _ready() -> void:
	set_process(false)
	var game := _course.get_parent() as Sandbox
	if game:
		# The round tells everyone how it went just before this leaves.
		game.hole_finished.connect(func(record: Dictionary) -> void: _scores = record.get("players", []))


func board(color: Color, _from: Vector3) -> void:
	_colors.append(color)


func leave(camera: Camera3D) -> void:
	var aboard := _colors.duplicate()
	_clear_up()
	_colors = aboard
	_camera = camera
	_time = 0.0
	_going = true
	for color: Color in _colors:
		var ball := _add(Build.sphere_mesh(Ball.RADIUS, 20), _cup + Vector3.DOWN * 3.0, color, 0.3)
		_balls.append(ball)
	_veil_paint = StandardMaterial3D.new()
	_veil_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_veil_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_veil_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_veil_paint.no_depth_test = true
	_veil_paint.render_priority = 100
	_veil = Build.mesh(self, Build.sphere_mesh(1.0, 12), Vector3.ZERO, _veil_paint)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_made.append(_veil)
	if SWAPS.has(_kind):
		_open_stage()
	call("_build_" + _kind)
	set_process(true)
	_process(0.0)


## Most rides end in the city, and its surfaces have to be ready before it comes into view.
func looks_later() -> Array[Material]:
	return _course.gadget("city_look.gd").every_look()


func _process(delta: float) -> void:
	_time += delta
	# Skipped, or over: it is ready to go again, for when someone plays by themselves.
	if not _going or not is_instance_valid(_camera) or (_time > 0.1 and not _camera.current):
		_clear_up()
		return
	for i in 2:
		_build_some()
	if SWAPS.has(_kind) and not _swapped and _time >= SWAPS[_kind]:
		_swap()
	_shade(Color.BLACK, 0.0)
	call("_run_" + _kind, _time)
	_film()
	if _time >= float(LENGTHS[_kind]) and not _said.has("arrived"):
		_said["arrived"] = true
		arrived.emit()


func _clear_up() -> void:
	set_process(false)
	_going = false
	for each in _made:
		if is_instance_valid(each):
			each.queue_free()
	_made.clear()
	_balls.clear()
	_colors.clear()
	_props.clear()
	_shots.clear()
	_said.clear()
	_to_build.clear()
	if is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	if _swapped:
		for piece: Piece in _course.pieces.values():
			piece.visible = true
	_swapped = false
	if _air_was >= 0.0 and is_inside_tree() and get_world_3d().environment:
		get_world_3d().environment.ambient_light_energy = _air_was
	_air_was = -1.0


# --- The next hole ----------------------------------------------------------

func _open_stage() -> void:
	var path := _course.gadget_folder.path_join("../%s.json" % to).simplify_path()
	var parser := JSON.new()
	if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return
	_stage = Course.new()
	_stage.gadget_folder = _course.gadget_folder
	_stage.calm = true
	_stage.visible = false
	add_child(_stage)
	_stage.data = parser.data
	for each: Dictionary in _stage.data.get("pieces", []):
		if str(each.get("file", "")) != "neon_ride.gd":
			_to_build.append(each)


func _build_some() -> void:
	if _to_build.is_empty() or not is_instance_valid(_stage):
		return
	var piece := _stage.add_piece(_to_build.pop_front())
	# It is only there to look at. The hole everyone has just played is in the same place.
	for body: CollisionObject3D in piece.find_children("*", "CollisionObject3D", true, false):
		body.collision_layer = 0
		body.collision_mask = 0
		if body is RigidBody3D:
			body.freeze = true


func _swap() -> void:
	_swapped = true
	while not _to_build.is_empty() and is_instance_valid(_stage):
		_build_some()
	var mine := Piece.owner_of(self)
	for piece: Piece in _course.pieces.values():
		if piece != mine:
			piece.visible = false
	if not is_instance_valid(_stage):
		return
	_stage.visible = true
	# So that everything is just where it starts from when the real one takes over.
	_stage.clock = _time - float(LENGTHS[_kind])
	var air := get_world_3d().environment
	if air:
		_air_was = air.ambient_light_energy
		air.ambient_light_energy = float(_stage.data.get("sky", {}).get("ambient_energy", _air_was))


# --- Bits they share ----------------------------------------------------------

func _add(shape: Mesh, at: Vector3, color: Color, glow := 0.0, on: Node3D = null) -> MeshInstance3D:
	var made := Build.mesh(on if on else self, shape, at, Build.material(color, glow))
	if on == null:
		_made.append(made)
	return made


func _holder(at: Vector3) -> Node3D:
	var made := Node3D.new()
	add_child(made)
	made.global_position = at
	_made.append(made)
	return made


func _word(text: String, at: Vector3, high: float, color: String, on: Node3D = null) -> Label3D:
	var word := Label3D.new()
	word.text = text
	word.font_size = 160
	word.pixel_size = high / 120.0
	word.modulate = Color(color)
	word.outline_size = 24
	word.outline_modulate = Color("14062a")
	word.position = at
	(on if on else self).add_child(word)
	if on == null:
		_made.append(word)
	return word


## Something that happens once, the first time it is asked for.
func _once(what: String) -> bool:
	if _said.has(what):
		return false
	_said[what] = true
	return true


func _shade(color: Color, much: float) -> void:
	if much <= 0.0 and _veil_paint.albedo_color.a > 0.0 and color != Color.BLACK:
		return
	_veil_paint.albedo_color = Color(color, clampf(much, 0.0, 1.0))
	_veil.visible = much > 0.0


## Up to 1 at `middle` and gone again `half` seconds either side.
func _blink(t: float, middle: float, half: float) -> float:
	return smoothstep(half, half * 0.3, absf(t - middle))


func _spot(i: int) -> Vector3:
	return _tee + Basis.looking_at(_ahead) * Vector3(ACROSS[i % ACROSS.size()], 0, float(i / ACROSS.size())) * Round.TEE_GAP + Vector3.DOWN * 0.14


## The first key: wherever the camera is now.
func _here() -> Array:
	return [0.0, _camera.global_position, _camera.global_position - _camera.global_basis.z * 8.0, _camera.fov]


## The last key: right where the game's camera will be.
func _behind_tee(when: float) -> Array:
	var focus := _tee + Vector3.UP * 0.8
	var pitch := deg_to_rad(CAMERA_PITCH)
	return [when, focus + (-_ahead * cos(pitch) + Vector3.UP * sin(pitch)) * CAMERA_FAR, focus + _ahead * 1.5, 65.0]


func _film() -> void:
	var shot: Array = _shots[0]
	for each: Array in _shots:
		if _time >= float(each[0][0]):
			shot = each
	var k := 0
	while k < shot.size() - 2 and _time > float(shot[k + 1][0]):
		k += 1
	var a: Array = shot[k]
	var b: Array = shot[mini(k + 1, shot.size() - 1)]
	var part := 1.0 if a == b else clampf((_time - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	# Gentle at the ends of a shot, and steady through the keys in between.
	var first := k == 0
	var last := k >= shot.size() - 2
	if first and last:
		part = smoothstep(0.0, 1.0, part)
	elif first:
		part = part * part * (2.0 - part)
	elif last:
		part = 1.0 - (1.0 - part) * (1.0 - part) * (1.0 + part)
	var before: Array = shot[maxi(0, k - 1)]
	var after: Array = shot[mini(shot.size() - 1, k + 2)]
	var eye: Vector3 = (a[1] as Vector3).cubic_interpolate(b[1], before[1], after[1], part)
	var look: Vector3 = (a[2] as Vector3).cubic_interpolate(b[2], before[2], after[2], part)
	if a.size() > 4:
		eye += (_props[a[4]] as Node3D).global_position
		look += (_props[a[4]] as Node3D).global_position
	var way := (look - eye).normalized()
	_camera.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.FORWARD), eye)
	_camera.fov = lerpf(a[3], b[3], part)
	_veil.global_position = eye


## Out of the hole one after another, onto a ring round it.
func _hop_out(i: int, t: float, begun := 0.2, ring := 1.2) -> void:
	var part := clampf((t - begun - 0.12 * i) / 0.5, 0.0, 1.0)
	_balls[i].visible = part > 0.0
	_balls[i].global_position = (_cup + Vector3.DOWN * 0.3).lerp(_round_cup(i, ring), part) + Vector3.UP * sin(part * PI) * 1.4


## Burped back out from far away, one after another, to land in the ring.
func _spit(i: int, t: float) -> void:
	var part := clampf((t - 0.4 - 0.2 * i) / 1.1, 0.0, 1.0)
	_balls[i].visible = part > 0.0
	_balls[i].global_position = _from.lerp(_round_cup(i, 1.3), part) + Vector3.UP * sin(part * PI) * 7.0
	if part > 0.0 and _once("spit %d" % i):
		_course.cannon_fired.emit(_from)


func _round_cup(i: int, ring := 1.2) -> Vector3:
	return _cup + Vector3(ring, Ball.RADIUS, 0).rotated(Vector3.UP, TAU * i / _balls.size() + 0.7)


# --- Into the machine ----------------------------------------------------------

func _build_slot() -> void:
	# The slot faces -x.
	var front := _cup + Vector3(-9, 2.2, 1.5)
	_shots = [[_here(), [1.2, front, _cup + Vector3(0, 1.4, 0), 60.0], [1.9, _cup + Vector3(-2.5, 0.8, 0), _cup + Vector3(3, 0.75, 0), 70.0], [2.3, _cup + Vector3(0.6, 0.75, 0), _cup + Vector3(4, 0.75, 0), 95.0]],
		[[2.3, BELOW + Vector3(0, 6, 0), BELOW, 85.0], [6.05, BELOW + Vector3(0, 6, 0.01), BELOW, 95.0]],
		# In the dark it goes on ahead, so that the next hole starts from close by.
		[[6.05, _tee + Vector3(0, 7, 14), _tee, 65.0], [6.2, _tee + Vector3(0, 7, 13.9), _tee, 65.0]]]
	var n := _balls.size()
	var word := _word("%d CREDIT%s" % [n, "" if n == 1 else "S"], _cup + Vector3(-0.5, 2.8, 0), 0.7, "5dff6a")
	word.rotation.y = -PI / 2.0
	var chute := _holder(BELOW)
	_props.chute = chute
	for i in 16:
		var ring := Node3D.new()
		ring.set_meta("i", i)
		chute.add_child(ring)
		for side in 4:
			var bar := _add(Build.box_mesh(Vector3(7.4, 0.25, 0.25)), Vector3(0, 0, 3.6).rotated(Vector3.UP, side * PI / 2.0), Color(PAINTS[i % 6]), 1.2, ring)
			bar.rotation.y = side * PI / 2.0
	for i in 26:
		var coin := _add(Build.cylinder_mesh(0.5, 0.1), Vector3.ZERO, Color("ffc23a"), 0.35, chute)
		coin.set_meta("coin", i)


func _run_slot(t: float) -> void:
	_shade(Color("05020f"), maxf(_blink(t, 2.3, 0.3), smoothstep(5.6, 6.0, t)))
	if _once("clunk"):
		_course.cannon_fired.emit(_cup)
	var fall := t - 2.3
	for each: Node3D in _props.chute.get_children():
		if each.has_meta("coin"):
			var i: int = each.get_meta("coin")
			# They fall a little faster or slower than everyone else.
			var y := fposmod(i * 3.1 + fall * (3.0 + i % 5) * (1 if i % 2 else -1), 44.0) - 36.0
			each.position = Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * (1.4 + i % 3 * 0.8) + Vector3.UP * minf(y, 3.0)
			each.rotation = Vector3(fall * 4.0 + i, i, fall * 3.0)
		else:
			var i: int = each.get_meta("i")
			each.position.y = fposmod(i * 4.0 + fall * 26.0, 64.0) - 56.0
			each.rotation.y = each.position.y * 0.02
	for i in _balls.size():
		var angle := TAU * i / _balls.size() + fall * 1.8
		_balls[i].visible = fall > 0.0
		_balls[i].global_position = BELOW + Vector3(cos(angle) * 0.6, 3.7 + 0.3 * sin(fall * 3.0 + i * 2.0), sin(angle) * 0.6)


# --- Jackpot ----------------------------------------------------------------------

func _build_jackpot() -> void:
	var window := _tee + Vector3(0, 3.7, 8.7)
	_shots = [[_here(), [1.1, _cup + Vector3(2.5, 2.4, 9), _cup + Vector3(0, 2.0, 0), 62.0], [2.0, _cup + Vector3(2.0, 3.0, 8.5), _cup + Vector3(0, 9, 0), 66.0], [2.9, _cup + Vector3(1.0, 12, 7), _cup + Vector3(0, 32, 0), 80.0]],
		[[2.9, _tee + Vector3(-2.6, 2.0, -9), window, 60.0], [3.7, _tee + Vector3(-3.0, 2.2, -8.5), window + Vector3(0, 0, -2), 62.0], [4.9, _tee + Vector3(-4.8, 3.0, -2.5), _tee, 62.0], [6.0, _tee + Vector3(-3.6, 3.8, 5), _tee + Vector3(0, 0.4, -1), 64.0], _behind_tee(7.0)]]
	_word("JACKPOT!", _cup + Vector3(0, 5.4, -3), 2.4, "ffd21f").set_meta("flash", true)
	_props.word = _made[-1]
	_props.coins = []
	for i in 40:
		_props.coins.append(_add(Build.cylinder_mesh(0.3, 0.07), _cup + Vector3.DOWN * 4.0, Color("ffc23a"), 0.4))
	# The window, until they come through it.
	_props.window = window
	_props.glass = []
	for x in 6:
		for y in 4:
			var bit := _add(Build.box_mesh(Vector3(1.05, 0.85, 0.06)), window + Vector3((x - 2.5) * 1.05, (y - 1.5) * 0.85, 0), Color("9fdcff"), 0.5)
			bit.visible = false
			bit.set_meta("home", bit.position)
			_props.glass.append(bit)


func _run_jackpot(t: float) -> void:
	_shade(Color("ffe9a0"), _blink(t, 2.9, 0.28))
	_props.word.visible = t < 2.9 and fposmod(t, 0.3) < 0.2
	for i in _props.coins.size():
		var coin: Node3D = _props.coins[i]
		var age: float = t - 0.5 - 0.04 * i
		coin.visible = age > 0.0 and t < 2.9
		coin.position = _cup + Vector3(cos(i * 2.4) * age * (2.0 + i % 4), 7.5 * age - 6.0 * age * age, sin(i * 2.4) * age * (2.0 + i % 3))
		coin.rotation = Vector3(age * 9.0, i, age * 5.0)
	if t > 1.5 and _once("bang"):
		_course.cannon_fired.emit(_cup)
	if t > 3.35 and _once("smash"):
		_course.boom.emit(_props.window, true)
	for i in _balls.size():
		if t < 2.9:
			_hop_out(i, t, 0.25)
			var up := maxf(0.0, t - 1.5 - 0.07 * i)
			_balls[i].global_position += Vector3.UP * up * up * 34.0
			continue
		var part := clampf((t - 3.3 - 0.12 * i) / 1.5, 0.0, 1.0)
		var from: Vector3 = _props.window + Vector3((i % 4 - 1.5) * 0.9, 0, 0.6)
		_balls[i].visible = part > 0.0
		_balls[i].global_position = _bounce(from, _spot(i), part, 2.6)
	for i in _props.glass.size():
		var bit: Node3D = _props.glass[i]
		var home: Vector3 = bit.get_meta("home")
		var age: float = maxf(0.0, t - 3.35 - 0.02 * (i % 5))
		bit.visible = _swapped
		bit.position = home + Vector3((home.x - _tee.x) * age * 1.6, 2.5 * age * (i % 3) - 6.0 * age * age, -(6.0 + i % 4 * 2.0) * age)
		if bit.position.y < 0.06:
			# It stays about on the pavement, and shrinks away.
			bit.position.y = 0.06
			bit.scale = Vector3.ONE * maxf(0.01, 1.0 - (age - 1.0) * 0.8)
		bit.rotation = Vector3(age * (3.0 + i % 4), age * 2.0, 0) if bit.position.y > 0.07 else Vector3(PI / 2.0, 0, i)


## From one place to another in an arc, with a little bounce at the end.
func _bounce(from: Vector3, goal: Vector3, part: float, high: float) -> Vector3:
	var along := clampf(part / 0.7, 0.0, 1.0)
	var after := clampf((part - 0.7) / 0.3, 0.0, 1.0)
	var flat := from.lerp(goal, 0.88 * along + 0.12 * after)
	flat.y = lerpf(from.y, goal.y, along * along) + sin(along * PI) * high * 0.4 + sin(after * PI) * 0.7
	return flat


# --- Down the drain ------------------------------------------------------------------

func _build_drain() -> void:
	# The bottom of the pipe in the station, just behind the tee.
	_props.mouth = _tee + Vector3(0, 4.6, 2.5)
	_shots = [[_here(), [1.2, _cup + Vector3(1.6, 4.0, 3.2), _cup, 62.0], [1.75, _cup + Vector3(0.1, 0.8, 0.2), _cup + Vector3.DOWN * 2.0, 85.0]],
		[[1.75, BELOW, BELOW + Vector3.FORWARD * 5.0, 92.0], [4.5, BELOW + Vector3(0, 0, 0.01), BELOW + Vector3.FORWARD * 5.0, 92.0]],
		[[4.5, _tee + Vector3(4.5, 1.2, -5.5), _props.mouth, 60.0], [5.5, _tee + Vector3(4.2, 1.6, -3.5), _tee + Vector3(0, 1.0, 1), 62.0], [6.4, _tee + Vector3(4.0, 3.2, 4.0), _tee, 64.0], _behind_tee(7.4)]]
	_props.rings = []
	for i in 30:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 1.95
		hoop.outer_radius = 2.35 if i % 5 else 2.6
		var ring := _add(hoop, BELOW, Color("0f5a5a") if i % 5 else Color(PAINTS[(i / 5) % 6]), 0.25 if i % 5 else 1.2)
		ring.rotation.x = PI / 2.0
		_props.rings.append(ring)


## Where the drain runs, `far` metres ahead, `t` seconds in.
func _pipe(far: float, t: float) -> Vector3:
	var on := far + t * 24.0
	return Vector3(sin(on * 0.09) * 4.0 - sin(t * 24.0 * 0.09) * 4.0, sin(on * 0.06) * 3.0 - sin(t * 24.0 * 0.06) * 3.0, 0) * clampf(far / 14.0, 0.0, 1.0) + Vector3.FORWARD * far


func _run_drain(t: float) -> void:
	_shade(Color("020a0c"), maxf(_blink(t, 1.75, 0.25), _blink(t, 4.5, 0.3)))
	if t > 1.3 and _once("gurgle"):
		_course.whoosh.emit(_cup)
	var ride := t - 1.75
	for i in _props.rings.size():
		var far := 45.0 - fposmod(i * 1.5 + ride * 24.0, 45.0)
		_props.rings[i].global_position = BELOW + _pipe(far, ride)
	for i in _balls.size():
		if t < 1.75:
			_balls[i].visible = false
		elif t < 4.5:
			_balls[i].visible = true
			var roll := sin(ride * 3.0 + i * 1.7) * 0.9 + sin(ride * 0.09 * 24.0) * 0.5
			_balls[i].global_position = BELOW + _pipe(3.4 + i * 0.6, ride) + Vector3(sin(roll), -cos(roll), 0) * 1.55
		else:
			var part := clampf((t - 4.7 - 0.2 * i) / 1.1, 0.0, 1.0)
			_balls[i].visible = part > 0.0
			_balls[i].global_position = _bounce(_props.mouth, _spot(i), part, 0.2)
			if part > 0.65 and _once("plop%d" % i):
				_course.whoosh.emit(_tee)


# --- The glass lift --------------------------------------------------------------------

func _build_lift() -> void:
	# It climbs the outside of the first tower, on the left of the tee.
	_props.top = _tee + Vector3(-9.2, -0.3, -1)
	var top: Vector3 = _props.top
	# In the lift, the camera goes by the lift.
	_shots = [[_here(), [1.3, _cup + Vector3(-3.2, 2.6, -8.0), _cup + Vector3(0, 1.6, 0), 64.0], [2.6, _cup + Vector3(-2.8, 2.2, -7.5), _cup + Vector3(0, 1.9, 0), 62.0], [3.9, _cup + Vector3(-2.6, 3.0, -7.0), _cup + Vector3(0, 13, 0), 70.0]],
		[[3.9, Vector3(0.6, 2.4, 2.2), Vector3(-9, 5.0, -14), 78.0, "lift"], [6.4, Vector3(0.6, 2.4, 2.2), Vector3(-5, 3.0, -18), 78.0, "lift"], [9.4, Vector3(-0.6, 2.4, 2.2), Vector3(9, 3.4, -18), 74.0, "lift"]],
		[[9.4, top + Vector3(-0.6, 2.4, 2.2), top + Vector3(9, 3.4, -18), 74.0], [10.5, _tee + Vector3(-1.5, 7.6, 3.5), _tee + Vector3(2, 1.0, -9), 70.0], _behind_tee(11.5)]]
	var lift := _holder(_cup)
	_props.lift = lift
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(0.6, 0.92, 1.0, 0.07)
	_add(Build.box_mesh(Vector3(5, 0.2, 5)), Vector3.DOWN * 0.1, Color("1c4a6a"), 0.2, lift)
	_add(Build.box_mesh(Vector3(5, 0.2, 5)), Vector3.UP * 4.4, Color("1c4a6a"), 0.2, lift)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_add(Build.box_mesh(Vector3(0.14, 4.4, 0.14)), Vector3(x * 2.45, 2.2, z * 2.45), Color("2fd8ff"), 1.0, lift)
	for side: float in [-1.0, 1.0]:
		Build.mesh(lift, Build.box_mesh(Vector3(0.04, 4.2, 4.8)), Vector3(side * 2.45, 2.2, 0), glass)
		Build.mesh(lift, Build.box_mesh(Vector3(4.8, 4.2, 0.04)), Vector3(0, 2.2, side * 2.45), glass)
	_word("GOING UP", Vector3(0, 3.9, -2.3), 0.5, "5dff6a", lift)


func _run_lift(t: float) -> void:
	_shade(Color("04020f"), _blink(t, 3.9, 0.4))
	var lift: Node3D = _props.lift
	var top: Vector3 = _props.top
	lift.rotation.y = PI if t < 3.9 else 0.0
	if t < 3.9:
		# Down through the glass roof, wait for everyone, and up again.
		lift.global_position = _cup + Vector3.UP * (14.0 * (1.0 - smoothstep(0.1, 1.2, t)) + 16.0 * pow(maxf(0.0, (t - 2.7) / 1.2), 2.0))
	else:
		lift.global_position = top + Vector3.DOWN * 42.0 * (1.0 - smoothstep(-0.35, 1.0, (t - 3.9) / 5.5))
	if t > 2.7 and _once("up"):
		_course.whoosh.emit(_cup)
	if t > 9.4 and _once("ding"):
		_course.whoosh.emit(top)
	for i in _balls.size():
		var seat := lift.global_position + Vector3((i % 4 - 1.5) * 0.75, Ball.RADIUS, -1.2 - 0.5 * (i / 4))
		var part := clampf((t - 1.3 - 0.12 * i) / 0.6, 0.0, 1.0)
		_balls[i].visible = part > 0.0
		if t < 3.9:
			_balls[i].global_position = (_cup + Vector3.DOWN * 0.3).lerp(seat, part) + Vector3.UP * sin(part * PI) * 1.3
		else:
			var off := clampf((t - 9.6 - 0.1 * i) / 0.9, 0.0, 1.0)
			_balls[i].global_position = seat if off <= 0.0 else _bounce(seat, _spot(i), off, 5.0)


# --- Beamed up ---------------------------------------------------------------------------

func _build_beam() -> void:
	# The red ball on top of the dish.
	_props.tip = _cup + Vector3.UP * 11.0
	var tip: Vector3 = _props.tip
	_shots = [[_here(), [1.2, _cup + Vector3(9, 8, 15), _cup + Vector3(0, 3, 0), 62.0], [2.8, _cup + Vector3(13, 9, 22), _cup + Vector3(0, 8, 0), 64.0], [4.2, _cup + Vector3(17, 7, 15), tip + Vector3(0, 9, 0), 74.0]],
		[[4.2, Vector3(0, 60, 48), Vector3(0, 0, 4), 58.0], [5.6, Vector3(-8, 40, 44), Vector3(-10, 0, 10), 60.0], [7.0, _tee + Vector3(-2, 9, 14), _tee + Vector3(2, 0, 0), 64.0], _behind_tee(8.6)]]
	_props.waves = []
	for i in 6:
		var hoop := TorusMesh.new()
		hoop.inner_radius = 0.93
		hoop.outer_radius = 1.0
		_props.waves.append(_add(hoop, tip, Color(PAINTS[i]), 1.4))
	_props.bits = []
	for b in _balls.size():
		for i in 14:
			var bit := _add(Build.box_mesh(Vector3.ONE * 0.2), tip, _colors[b], 0.8)
			bit.set_meta("ball", b)
			bit.set_meta("i", i)
			_props.bits.append(bit)
	var ready := _word("PLAYER%s READY" % ("" if _balls.size() == 1 else "S"), _tee + _ahead * 6.0 + Vector3.UP * 3.4, 1.3, "5dff6a")
	ready.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_props.ready = ready


func _run_beam(t: float) -> void:
	_shade(Color("5dff6a").lerp(Color("04020f"), 0.5 + 0.5 * sin(t * 90.0)), _blink(t, 4.2, 0.35))
	var tip: Vector3 = _props.tip
	if t > 2.6 and _once("zap"):
		_course.cannon_fired.emit(tip)
	for i in _props.waves.size():
		var age: float = t - 1.9 - 0.35 * i
		var wave: MeshInstance3D = _props.waves[i]
		wave.visible = age > 0.0 and t < 4.2
		wave.global_position = tip + Vector3.UP * age * age * 7.0
		wave.scale = Vector3.ONE * (0.6 + maxf(age, 0.0) * 3.4)
	for i in _balls.size():
		var node := _balls[i]
		if t < 4.2:
			# Round and round and up to the tip.
			var up := smoothstep(0.7, 2.5, t - 0.08 * i)
			_hop_out(i, t, 0.15, 1.0)
			if up > 0.0:
				var angle := TAU * i / _balls.size() + 0.7 + up * up * 14.0
				node.global_position = _cup + Vector3(cos(angle), 0, -sin(angle)) * (1.0 + sin(up * PI) * 1.6) * (1.0 - up * 0.9) + Vector3.UP * lerpf(Ball.RADIUS, 11.0, up)
			node.visible = node.visible and up < 1.0
		else:
			node.visible = t > 7.0 + 0.1 * i
			node.global_position = _spot(i)
	for bit: MeshInstance3D in _props.bits:
		var i: int = bit.get_meta("i")
		var b: int = bit.get_meta("ball")
		if t < 4.2:
			var age: float = t - 2.6 - 0.05 * i - 0.08 * b
			bit.visible = age > 0.0
			bit.global_position = tip + Vector3(sin(i * 2.4 + age * 6.0) * 0.5, age * age * 16.0, cos(i * 2.4 + age * 6.0) * 0.5)
			bit.scale = Vector3.ONE * 1.6
		else:
			# Dropping into place a square at a time.
			var part := clampf((t - 5.3 - 0.09 * i - 0.1 * b) / 0.5, 0.0, 1.0)
			bit.visible = t > 5.3 and t < 7.0 + 0.1 * b
			var home: Vector3 = _spot(b) + Vector3(sin(i * 2.4), cos(i * 1.7), cos(i * 2.4)) * 0.13
			bit.global_position = home + Vector3.UP * roundf((1.0 - part) * 22.0) * 0.6
			bit.scale = Vector3.ONE * 0.75
	_props.ready.visible = t > 6.4 and t < 8.2 and fposmod(t, 0.4) < 0.28


# --- The high scores ------------------------------------------------------------------------

func _build_scores() -> void:
	# The board comes up behind the flag, facing down the course (+z).
	var foot := _cup + Vector3(0, 0, -7.5)
	var rows := _scores.size()
	var wide := 22.0
	var board := _holder(foot + Vector3.DOWN * 16.0)
	_props.board = board
	_props.foot = foot
	_add(Build.box_mesh(Vector3(wide, 13.5, 0.6)), Vector3.UP * 7.4, Color("0c0630"), 0.1, board)
	for side: float in [-1.0, 1.0]:
		_add(Build.box_mesh(Vector3(0.4, 13.9, 0.8)), Vector3(side * wide / 2.0, 7.4, 0), Color("ff4fa0"), 1.1, board)
		_add(Build.box_mesh(Vector3(wide, 0.4, 0.8)), Vector3(0, 7.4 + side * 6.85, 0), Color("ff4fa0"), 1.1, board)
	_word("HIGH SCORES" if rows > 1 else "GAME OVER", Vector3(0, 12.4, 0.4), 1.7, "ffd21f", board)
	_props.lines = []
	if rows > 1:
		# More than six don't fit, so the ones in the middle go without.
		var shown := range(rows) if rows <= 6 else [0, 1, 2, 3, rows - 2, rows - 1]
		for k in shown.size():
			var who: Dictionary = _scores[shown[k]]
			var name_ := str(who.get("name", "?")).to_upper().left(12)
			var line := _holder(Vector3.ZERO)
			line.reparent(board, false)
			line.position = Vector3(0, 10.2 - 1.55 * k, 0.4)
			var paint := str(who.get("color", "ffffff"))
			for bit: Array in [["%d" % int(who.get("place", k + 1)), -9.0], [name_, -7.2], [str(int(who.get("total", 0))), 9.4]]:
				var word := _word(bit[0], Vector3(bit[1], 0, 0), 1.05, paint, line)
				word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if float(bit[1]) > 0.0 else HORIZONTAL_ALIGNMENT_LEFT
			_props.lines.append(line)
	else:
		_word("CONTINUE? NO COINS LEFT", Vector3(0, 7.6, 0.4), 1.0, "2fd8ff", board)
	_props.teddy = _teddy()
	var ticket := _holder(foot)
	_props.ticket = ticket
	_add(Build.box_mesh(Vector3(4.6, 1.9, 0.06)), Vector3.ZERO, Color("ffb84a"), 0.35, ticket)
	_word("1 TICKET", Vector3(0, 0.3, 0.06), 0.7, "7a1030", ticket).outline_size = 0
	_word("CERTIFICATE OF ATTENDANCE", Vector3(0, -0.5, 0.06), 0.22, "7a1030", ticket).outline_size = 0
	var middle := foot + Vector3(0, 7.0, 0)
	_shots = [[_here(), [1.6, _cup + Vector3(1, 6.0, 15), middle + Vector3.DOWN * 2.0, 62.0], [6.0, _cup + Vector3(0, 6.6, 17), middle + Vector3.DOWN * 0.8, 62.0], [11.0, _cup + Vector3(-1.5, 6.2, 18.5), middle + Vector3.DOWN * 1.2, 60.0]]]
	if _from != Vector3.INF:
		# Out the way everybody went in, and only then round to the board.
		_shots[0].insert(1, [0.5, _from + Vector3(-1.5, 1.0, 0), _cup + Vector3(0, 3, 0), 75.0])


func _teddy() -> Node3D:
	var made := _holder(_cup)
	var fur := Color("c98a4a")
	for part: Array in [[Vector3(0, 1.5, 0), 1.5], [Vector3(0, 3.6, 0), 1.15], [Vector3(-0.9, 4.5, 0), 0.45], [Vector3(0.9, 4.5, 0), 0.45], [Vector3(-1.5, 2.0, 0.5), 0.55], [Vector3(1.5, 2.0, 0.5), 0.55], [Vector3(-0.9, 0.5, 1.2), 0.65], [Vector3(0.9, 0.5, 1.2), 0.65]]:
		_add(Build.sphere_mesh(part[1], 18), part[0], fur, 0.12, made)
	_add(Build.sphere_mesh(0.5, 14), Vector3(0, 3.35, 0.9), Color("f0d8a8"), 0.12, made)
	_add(Build.sphere_mesh(0.16, 10), Vector3(0, 3.55, 1.38), Color("20141c"), 0.0, made)
	for side: float in [-1.0, 1.0]:
		_add(Build.sphere_mesh(0.13, 10), Vector3(side * 0.42, 3.95, 1.0), Color("20141c"), 0.0, made)
	return made


func _run_scores(t: float) -> void:
	var foot: Vector3 = _props.foot
	var up := 1.0 - pow(1.0 - clampf((t - 0.5) / 1.1, 0.0, 1.0), 3.0)
	_props.board.global_position = foot + Vector3.DOWN * 16.0 * (1.0 - up)
	if t > 0.5 and _once("rise"):
		_course.whoosh.emit(foot)
	# From last place up to the winner.
	var count: int = _props.lines.size()
	for k in count:
		_props.lines[k].visible = t > 1.8 + 0.45 * (count - 1 - k)
	var prizes := 2.2 + 0.45 * count
	var teddy: Node3D = _props.teddy
	var drop := clampf((t - prizes) / 0.5, 0.0, 1.0)
	teddy.visible = drop > 0.0 and count > 1
	teddy.global_position = _cup + Vector3(5.6, 14.0 * (1.0 - drop * drop), 1.0)
	var squash := 1.0 + 0.25 * sin((t - prizes - 0.5) * 16.0) * exp(-4.0 * maxf(0.0, t - prizes - 0.5)) if drop >= 1.0 else 1.0
	teddy.scale = Vector3(2.0 - squash, squash, 2.0 - squash)
	teddy.rotation.y = -0.3
	if drop >= 1.0 and count > 1 and _once("thud"):
		_course.boom.emit(teddy.global_position, false)
	# The ticket takes its time, and is not in the way of anything.
	var ticket: Node3D = _props.ticket
	var float_ := clampf((t - prizes - 1.2) / 2.2, 0.0, 1.0)
	ticket.visible = float_ > 0.0 and count > 1
	ticket.global_position = _cup + Vector3(-3.2 + sin(float_ * 9.0) * (1.0 - float_) * 1.5, lerpf(10.0, 2.7, float_), 2.0)
	ticket.rotation = Vector3(-0.1, 0.15, sin(float_ * 9.0) * (1.0 - float_) * 0.5)
	for i in _balls.size():
		if _from == Vector3.INF:
			_hop_out(i, t, 0.3, 1.3)
		else:
			_spit(i, t)
