extends Node3D
## Carries everyone from one Lincoln hole to the next. The balls hop back out of the cup,
## and then it depends on `kind`:
##   flock    pigeons pick them up and fly along `route`, a list of [x, y, z], while nine red
##            jets go over at `pass`, [x, y, z, seconds, degrees]. It ends at the next tee, in the same place
##   knight   a knight rides out of `gate`, [x, z], spears them all on a lance and takes them in
##   sentence a judge comes out of `door`, [x, y, z, degrees], and sends them to chapel
##   hoover   a hoover comes down through the ceiling and gets the lot
##   hound    the dungeon's hound fetches them, and takes them upstairs past the guard
##   catapult the trebuchet throws them at `window`, [x, y, z], and in the next hole's own place
##            they come in at `way_in` and hit the bell at `bell`, both [x, y, z]
##   basket   a workmen's basket takes them down through the trapdoor, and then along `route` in
##            the next hole's own place, a list of [x, y, z]
## `cup` is the top of the hole and `to` the next course. `tee` is [x, y, z, degrees], where the
## picture comes out over there, looking the way a player does. Put the piece at 0, 0, 0.
##
## With `ahead`, the game puts the next hole together out of sight before the ride gets there.
##
## All of it is only to look at, and nothing is made until the ride leaves.

signal arrived
## Nobody can see much just now, so the next hole can take the place of this one.
signal halfway

## Smoke behind a jet, or the inside of a hose. UV.y runs from the front to the back.
const SMOKE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 paint : source_color = vec3(1.0);
uniform float whole = 1.0;
void fragment() {
	float edge = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0);
	float lumps = 0.78 + 0.22 * sin(UV.y * 90.0 + UV.x * 5.0) * sin(UV.y * 37.0);
	ALBEDO = paint * (0.82 + 0.25 * lumps);
	ALPHA = edge * lumps * smoothstep(0.0, 0.01, UV.y) * (1.0 - smoothstep(0.35, 1.0, UV.y)) * 0.9 * whole;
}
"""
const HOSE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float gone = 0.0;
void fragment() {
	float along = UV.y * 26.0 + gone;
	float rib = pow(0.5 + 0.5 * cos(along * 6.28318), 3.0);
	float wind = 0.5 + 0.5 * sin((UV.x * 3.0 + along * 0.21) * 6.28318);
	vec3 paint = mix(vec3(0.10, 0.09, 0.11), vec3(0.52, 0.16, 0.15), rib);
	paint += vec3(0.16, 0.14, 0.12) * pow(wind, 8.0);
	float far = length(VERTEX);
	ALBEDO = mix(paint, vec3(1.0, 0.98, 0.9), smoothstep(24.0, 48.0, far));
}
"""
const DARK := Color("050406")
## The pigeons: when they come, when they have hold of the balls, and how long the way is.
const LIFT := 2.1
const LAP := 9.6
const HORSE_FAR := 36.0
const HORSE_NEAR := 5.6

static var _smoke: Shader
static var _hose: Shader

var to := ""
var ahead := false
## The next hole takes over at `halfway`, instead of when the ride is over.
var changes_over := false

var _course: Course
var _kit: RefCounted
var _square: GDScript
var _models: GDScript
var _piece: Piece
var _kind := "flock"
var _cup := Vector3.ZERO
var _tee := Vector3.ZERO
var _yaw := 0.0
var _colors: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _camera: Camera3D
var _first := Transform3D.IDENTITY
var _time := 0.0
var _over := 10.0
## Things that happen once: [when, what to call].
var _cues: Array[Array] = []

var _route := Curve3D.new()
var _birds: Array[Dictionary] = []
var _jets: Array[Node3D] = []
var _pass := Vector3.ZERO
var _pass_at := 7.0
var _pass_way := Basis.IDENTITY

var _horse: Node3D
var _rider: Node3D
var _in := Vector3.FORWARD
var _shapes := {}

var _judge: Node3D
var _warder: Node3D
var _leaf: Node3D
var _hole: MeshInstance3D
var _door := Vector3.ZERO
var _out := Vector3.BACK

var _nozzle: Node3D
var _flag: Array[Node3D] = []
var _guard: Node3D
var _guard_home := Vector3.ZERO
var _inside: MeshInstance3D

var _folk: Node3D
var _hound: Node3D
var _snout: Node3D
var _tower: GDScript
var _hound_from := Vector3.ZERO
var _hound_turn := 0.0

var _engine: Node3D
var _pouch: MeshInstance3D
var _rest := Vector3.ZERO
var _loose := Vector3.ZERO
var _window := Vector3.ZERO
var _way_in := Vector3.ZERO
var _bell := Vector3.ZERO
var _glass: Array[MeshInstance3D] = []
var _next: Course
## Goes with them inside the tower, where nothing else lights the balls.
var _glow: OmniLight3D

var _basket: Node3D
var _rope: MeshInstance3D
var _trap: MeshInstance3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_piece = piece
	to = str(piece.data.get("to", ""))
	ahead = piece.data.get("ahead", false)
	_kind = str(piece.data.get("kind", _kind))
	changes_over = ahead and _kind in ["flock", "catapult", "basket"]
	_cup = _place(piece.data.get("cup", [0, 0, 0]))
	var tee: Array = piece.data.get("tee", [0, 0, 0, 0])
	_tee = _place(tee)
	_yaw = deg_to_rad(float(tee[3]))
	_square = _course.gadget("square_kit.gd")
	_models = _course.gadget("yard_models.gd")
	add_to_group("ride")
	set_process(false)
	# Read while the hole loads, so that nothing stops when the ride leaves. The next hole
	# needs both of these as well.
	if _kind == "knight":
		_shapes = _models.meshes(_course, "lincoln-joust.glb")
	elif _kind == "sentence":
		_shapes = _models.meshes(_course, "lincoln-chapel.glb")


func _place(at: Array) -> Vector3:
	return Vector3(at[0], at[1], at[2])


## The jets' smoke is a kind of paint of its own, which would hold the flight up the first time.
func looks_later() -> Array:
	return [_smoke_paint(Color.WHITE)] if _kind == "flock" else []


static func _smoke_paint(color: Color) -> ShaderMaterial:
	if _smoke == null:
		_smoke = Shader.new()
		_smoke.code = SMOKE
	var made := ShaderMaterial.new()
	made.shader = _smoke
	made.set_shader_parameter("paint", color)
	return made


func board(color: Color, _from: Vector3) -> void:
	_colors.append(color)


func leave(camera: Camera3D) -> void:
	_camera = camera
	_first = camera.global_transform
	_time = 0.0
	_kit = _course.gadget("ride_kit.gd").new()
	_kit.start(_course)
	if _colors.is_empty():
		_colors.append(Color.WHITE)
	_balls = _kit.balls(self, _colors)
	var green := _course.pieces.get("green") as Piece
	if green:
		# Some are hidden, because the hole put up a better flag.
		for each: Node3D in _kit.flag(green):
			if each.visible:
				_flag.append(each)
	match _kind:
		"flock":
			_begin_flock()
		"knight":
			_begin_knight()
		"sentence":
			_begin_sentence()
		"hoover":
			_begin_hoover()
		"hound":
			_begin_hound()
		"catapult":
			_begin_catapult()
		"basket":
			_begin_basket()
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera):
		return
	while not _cues.is_empty() and _time >= float(_cues[0][0]):
		(_cues.pop_front()[1] as Callable).call()
	match _kind:
		"flock":
			_fly()
		"knight":
			_joust()
		"sentence":
			_try()
		"hoover":
			_suck()
		"hound":
			_fetch()
		"catapult":
			_hurl()
		"basket":
			_lower()
	if _time >= _over:
		set_process(false)
		_camera.fov = 65.0
		_camera.global_transform = _behind_tee()
		arrived.emit()


## Where a player looks from at the next tee, near enough for the game to glide in from.
func _behind_tee() -> Transform3D:
	var way := Vector3.FORWARD.rotated(Vector3.UP, _yaw)
	# Those two end with a wall behind the tee.
	var room := _kind in ["catapult", "basket"]
	return Transform3D(Basis(), _tee - way * (4.4 if room else 8.0) + Vector3.UP * (2.6 if room else 3.6)).looking_at(_tee + way * 6.0, Vector3.UP)


## Moves the camera to a place, from wherever it was when the ride left.
func _film(from: Vector3, look: Vector3, wide := 65.0) -> void:
	var there := Transform3D(Basis(), from).looking_at(look, Vector3.UP)
	_camera.global_transform = _first.interpolate_with(there, smoothstep(0.0, 0.9, _time))
	_camera.fov = wide


func _sound(file: String, volume := 0.0) -> void:
	var path := _course.gadget_folder.path_join("../sounds").path_join(file).simplify_path()
	if not FileAccess.file_exists(path):
		return
	var made := AudioStreamPlayer.new()
	made.stream = AudioStreamOggVorbis.load_from_file(path)
	made.volume_db = volume
	add_child(made)
	made.play()


# --- Pigeons and jets ----------------------------------------------------

func _begin_flock() -> void:
	var points: Array = [[_cup.x, _cup.y, _cup.z]]
	points.append_array(_piece.data.get("route", []))
	points.append([_tee.x, _tee.y, _tee.z])
	for i in points.size():
		var lean := (_place(points[mini(points.size() - 1, i + 1)]) - _place(points[maxi(0, i - 1)])) / 6.0
		_route.add_point(_place(points[i]), -lean, lean)
	var life := _course.pieces.get("life") as Piece
	var some: Array = life.get_child(0).get("_pigeons") if life and life.get_child_count() else []
	var body: Mesh = some[0].body.mesh if not some.is_empty() else null
	var wing: Mesh = some[0].wings[0].mesh if not some.is_empty() else null
	if body:
		# A few more than there are balls, or it's hardly a flock.
		for i in maxi(_balls.size() + 4, 9):
			_birds.append(_bird(body, wing, i))
	var where: Array = _piece.data.get("pass", [0, 80, 0, 7])
	_pass = _place(where)
	_pass_at = float(where[3])
	_pass_way = Basis(Vector3.UP, deg_to_rad(float(where[4]) if where.size() > 4 else 0.0))
	_build_jets()
	_over = LIFT + LAP + 0.2
	_cues = [[1.0, _sound.bind("lincoln-wings.ogg")], [LIFT, _sound.bind("lincoln-wings.ogg")], [_pass_at - 2.6, _sound.bind("lincoln-jets.ogg")], [_pass_at, halfway.emit]]


func _bird(body: Mesh, wing: Mesh, i: int) -> Dictionary:
	var bird := Node3D.new()
	# Big for a pigeon, so that they're easy to follow on a phone.
	bird.scale = Vector3.ONE * 3.4
	bird.visible = false
	add_child(bird)
	var shown := MeshInstance3D.new()
	shown.mesh = body
	shown.rotation.x = 0.35
	bird.add_child(shown)
	var wings: Array[Node3D] = []
	for side: float in [1.0, -1.0]:
		var one := MeshInstance3D.new()
		one.mesh = wing
		one.position = Vector3(0.03 * side, 0.165, -0.01)
		if side < 0.0:
			one.rotation.y = PI
			one.scale.z = -1.0
		shown.add_child(one)
		wings.append(one)
	return {"bird": bird, "wings": wings, "seed": i * 1.37,
		"spot": Vector3(sin(i * 2.4), 0.45 * cos(i * 1.7), cos(i * 2.4)) * (0.8 + 0.62 * sqrt(i))}


func _build_jets() -> void:
	var red := Build.material(Color("c8171e"))
	var white := Build.material(Color("f2f2f2"))
	var glass := Build.material(Color("20242c"))
	for i in 9:
		# A diamond, with the leader in front.
		var row: int = [0, 1, 1, 2, 2, 2, 3, 3, 4][i]
		var across: float = [0.0, -1.0, 1.0, -2.0, 0.0, 2.0, -1.0, 1.0, 0.0][i]
		var jet := Node3D.new()
		jet.set_meta("spot", Vector3(across * 11.0, -row * 1.2, row * 13.0))
		add_child(jet)
		var hull := Build.mesh(jet, Build.cylinder_mesh(1.05, 14.0, 0.5), Vector3.ZERO, red)
		hull.rotation.x = -PI / 2.0
		Build.mesh(jet, Build.sphere_mesh(0.55, 8), Vector3(0, 0, -7.0), red).scale = Vector3(1, 1, 3.2)
		Build.mesh(jet, Build.sphere_mesh(0.8, 8), Vector3(0, 0.75, -3.4), glass).scale = Vector3(0.8, 0.8, 2.6)
		var wings := SurfaceTool.new()
		wings.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side: float in [-1.0, 1.0]:
			_plate(wings, Vector3(0, -0.2, -2.2), Vector3(0, -0.2, 3.4), Vector3(side * 7.4, -0.1, 3.9), Vector3(side * 7.4, -0.1, 2.3))
			_plate(wings, Vector3(0, 0.3, 4.4), Vector3(0, 0.3, 7.0), Vector3(side * 3.2, 0.3, 7.4), Vector3(side * 3.2, 0.3, 6.3))
		_plate(wings, Vector3(0, 0.4, 3.6), Vector3(0, 0.4, 7.0), Vector3(0, 3.7, 7.8), Vector3(0, 3.7, 6.3))
		wings.generate_normals()
		var flat := red.duplicate() as StandardMaterial3D
		flat.cull_mode = BaseMaterial3D.CULL_DISABLED
		Build.mesh(jet, wings.commit(), Vector3.ZERO, flat)
		for side: float in [-1.0, 1.0]:
			Build.mesh(jet, Build.box_mesh(Vector3(5.0, 0.12, 0.5)), Vector3(side * 3.6, -0.32, 2.2), white).rotation.y = -side * 0.45
		var paint := _smoke_paint([Color("d8242b"), Color.WHITE, Color("2a5bd0")][0 if across < 0.0 else 1 if across == 0.0 else 2])
		var trail := SurfaceTool.new()
		trail.begin(Mesh.PRIMITIVE_TRIANGLES)
		for up: bool in [false, true]:
			_ribbon(trail, up)
		var shown := Build.mesh(jet, trail.commit(), Vector3.ZERO, paint)
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.visible = false
		_jets.append(jet)


func _plate(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for at: Vector3 in [a, b, c, a, c, d]:
		tool.add_vertex(at)


## 420 m of smoke that gets wider.
func _ribbon(tool: SurfaceTool, up: bool) -> void:
	for corner: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
		var wide: float = (corner[0] - 0.5) * (1.1 if corner[1] == 0 else 9.0)
		tool.set_uv(Vector2(corner[0], corner[1]))
		tool.add_vertex(Vector3(0.0 if up else wide, wide if up else 0.0, 7.6 + 420.0 * corner[1]))


func _fly() -> void:
	var long := _route.get_baked_length()
	var part := clampf((_time - LIFT) / LAP, 0.0, 1.0)
	# Up gently, and down gently.
	var gone := long * lerpf(part, smoothstep(0.0, 1.0, part), 0.75)
	var middle := _route.sample_baked(gone, true)
	var way := _route.sample_baked(minf(long, gone + 5.0), true) - _route.sample_baked(maxf(0.0, gone - 5.0), true)
	var turn := atan2(way.x, way.z) if Vector2(way.x, way.z).length() > 0.5 else _yaw + PI
	# Close together at both ends, and blown about when the jets go over.
	var loose := smoothstep(0.0, 0.12, part) * (1.0 - smoothstep(0.86, 1.0, part))
	var blown := smoothstep(_pass_at - 0.1, _pass_at + 0.25, _time) * (1.0 - smoothstep(_pass_at + 0.4, _pass_at + 1.7, _time))
	_kit.hop_out(_balls, _cup, _time)
	for i in _birds.size():
		var each := _birds[i]
		var bird: Node3D = each.bird
		var spot: Vector3 = each.spot
		var down := i < _balls.size()
		var beside: Vector3 = _kit.place(i, _balls.size(), _cup) if down else _cup + spot * 1.6 + Vector3.UP * 1.6
		var wobble := Vector3(sin(_time * 1.9 + each.seed), sin(_time * 2.7 + each.seed * 2.0), cos(_time * 2.2 + each.seed)) * 0.35
		var here := middle + (spot * (1.0 + 1.6 * blown)).rotated(Vector3.UP, turn) + wobble * loose + Vector3.UP * (0.5 + 2.0 * blown * sin(each.seed * 9.0))
		var ending := middle + Vector3(spot.x, 0, spot.z) * 0.55 + Vector3.UP * (0.0 if down else 1.4)
		here = here.lerp(ending, smoothstep(0.86, 0.99, part))
		# The balls are on their feet, so their place is where the ball is.
		here = beside.lerp(here, smoothstep(0.0, 0.07, part))
		var come := smoothstep(0.75 + 0.05 * i, LIFT - 0.3, _time)
		var high := Vector3(sin(each.seed * 3.0) * 7.0 - 6.0, 13.0, cos(each.seed * 5.0) * 7.0) * (1.0 - come)
		bird.visible = _time > 0.7
		bird.global_position = here + high + Vector3.UP * 0.14
		var bank := 0.9 * blown * sin(each.seed * 7.0 + _time * 7.0)
		var pitch := 0.0
		bird.rotation = Vector3(pitch, lerp_angle(_yaw + PI + each.seed, turn, smoothstep(0.0, 0.05, part)), bank)
		var beat := sin(_time * 34.0 + each.seed) * 0.95 + 0.2
		each.wings[0].rotation.z = beat
		each.wings[1].rotation.z = beat if each.wings[1].scale.z > 0.0 else -beat
		if down and _time >= LIFT:
			_balls[i].global_position = here
	for jet in _jets:
		var late := _time - _pass_at
		jet.visible = late > -3.2
		jet.global_transform = Transform3D(_pass_way, _pass + _pass_way * (Vector3(0, 0, -115.0 * late) + jet.get_meta("spot")))
	# From behind them, a bit to one side, and down to where the player will be standing.
	var back := maxf(0.0, gone - 11.0)
	var from := _route.sample_baked(back, true) + Vector3.UP * 3.2
	var look := _route.sample_baked(minf(long, gone + 7.0), true)
	var start := _cup + Vector3(-9.0, 3.8, 3.5)
	from = start.lerp(from, smoothstep(0.02, 0.2, part))
	look = (_cup + Vector3.UP * 1.2).lerp(middle, smoothstep(0.0, 0.06, part)).lerp(look, smoothstep(0.04, 0.2, part))
	look.y += 4.5 * smoothstep(_pass_at - 2.6, _pass_at - 1.3, _time) * (1.0 - smoothstep(_pass_at - 0.1, _pass_at + 1.0, _time))
	var shake: Vector3 = _kit.shake(_time, 0.28 * smoothstep(0.7, 0.0, absf(_time - _pass_at)))
	_film(from + shake, look, 65.0 + 6.0 * loose)
	var end := smoothstep(0.80, 0.98, part)
	if end > 0.0:
		_camera.global_transform = _camera.global_transform.interpolate_with(_behind_tee(), end)


# --- The knight ----------------------------------------------------------

func _begin_knight() -> void:
	var gate: Array = _piece.data.get("gate", [0, 0])
	_in = (Vector3(gate[0], 0, gate[1]) - Vector3(_cup.x, 0, _cup.z)).normalized()
	_horse = Node3D.new()
	add_child(_horse)
	_rider = _course.gadget("yard_joust.gd").new()
	_rider._course = _course
	_rider._models = _models
	_rider._raise_dust(_horse)
	if not _shapes.is_empty():
		_rider._dress(_horse, _shapes, "red")
	for beat: AudioStreamPlayer3D in _rider._hooves:
		beat.volume_db = 2.0
	_over = 8.6
	_cues = [[3.0, _say.bind(_horse, "You're late for the joust.", 5.6)], [4.5, _course.whoosh.emit.bind(_cup)]]


func _exit_tree() -> void:
	if is_instance_valid(_rider) and not _rider.is_inside_tree():
		_rider.queue_free()


## In front of everything, since doors and lances get in the way.
func _say(who: Node3D, text: String, high: float) -> void:
	var words := Label3D.new()
	words.text = text
	words.font_size = 64
	words.outline_size = 18
	words.pixel_size = 0.0085
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.no_depth_test = true
	words.outline_render_priority = 89
	words.render_priority = 90
	words.position = Vector3(0, high, 0)
	who.add_child(words)
	var gone := words.create_tween()
	gone.tween_interval(1.7)
	gone.tween_property(words, "modulate:a", 0.0, 0.3)
	gone.parallel().tween_property(words, "outline_modulate:a", 0.0, 0.3)
	gone.tween_callback(words.queue_free)


## Down into the cup, so that it isn't in the picture.
func _lower_flag() -> void:
	for each in _flag:
		each.position.y -= 6.0 * get_process_delta_time() / 0.6
		each.visible = _time < 0.6


## The ground of the square. In the gateway the file only knows the setts either side of it.
func _ground(at: Vector3) -> float:
	var shapes := _course.ground(str(_piece.data.get("shapes", "")))
	return _square.height(shapes, at.x / 1.6, at.z / 1.6) * 1.6 if not shapes.is_empty() else _cup.y


func _joust() -> void:
	_kit.hop_out(_balls, _cup, _time, 0.9)
	var side := _in.cross(Vector3.UP).normalized()
	# How far up the gateway the horse is, from the cup.
	var out := HORSE_FAR
	var pace := 0.0
	if _time < 5.6:
		var part := clampf((_time - 0.7) / 2.1, 0.0, 1.0)
		out = lerpf(HORSE_FAR, HORSE_NEAR, 1.0 - pow(1.0 - part, 1.8))
		pace = 1.0 - smoothstep(0.75, 1.0, part) if part > 0.0 else 0.0
	else:
		var gone := _time - 6.1
		out = HORSE_NEAR + 5.0 * maxf(0.0, gone) + 5.5 * pow(maxf(0.0, gone), 2.0) * 0.5
		pace = smoothstep(0.0, 0.5, gone)
	# Forward a step to spear them, and back again.
	var stab := smoothstep(4.25, 4.55, _time) * (1.0 - smoothstep(4.9, 5.4, _time))
	out -= 1.1 * stab
	var at := _cup + _in * out
	at.y = _ground(at)
	var beat := _time * 13.0
	_horse.global_position = at + Vector3.UP * 0.28 * pace * absf(sin(beat))
	var round_ := smoothstep(5.3, 6.2, _time)
	_horse.rotation = Vector3(0.05 * pace * sin(beat * 2.0) + 0.22 * sin(round_ * PI), atan2(_in.x, _in.z) + PI * round_, 0)
	_horse.visible = _time > 0.6
	for legs: Array in _rider._legs:
		for k in 4:
			var step := beat * 0.5 + (0.0 if k < 2 else 2.4) + (k % 2) * 0.7
			var hip := legs[k] as Node3D
			hip.rotation.x = -0.75 * pace * sin(step) - (0.5 * sin(round_ * PI) if k < 2 else 0.0)
			(hip.get_child(0) as Node3D).rotation.x = pace * (0.35 + 1.0 * maxf(0.0, cos(step))) * (1.0 if k < 2 else 0.8)
	_rider._dust[0].emitting = pace > 0.5
	for hoof: AudioStreamPlayer3D in _rider._hooves:
		if hoof.playing != (pace > 0.2):
			hoof.playing = pace > 0.2
	if not _rider._lances.is_empty():
		var arm: Node3D = _rider._lances[0]
		# Up while riding, down into the balls, and up again with the lot of them on it.
		var low := smoothstep(3.4, 4.2, _time) * (1.0 - smoothstep(4.9, 5.5, _time))
		arm.rotation = Vector3(lerpf(-0.95 if _time < 4.6 else -0.62, 0.42, low), -0.16 - 0.17 * low, 0)
		for i in _balls.size():
			# One after another onto the lance, like a kebab.
			var on := clampf((_time - 4.45 - 0.35 * i / _balls.size()) / 0.22, 0.0, 1.0)
			var held: Vector3 = arm.global_transform * (Vector3(0, 0, 2.62 - 0.225 * i).rotated(Vector3.UP, 0.16))
			_balls[i].global_position = _balls[i].global_position.lerp(held, on)
	var from := _cup - _in * 6.2 + side * 5.4 + Vector3.UP * 3.0
	var look := _cup + _in * 6.0 + Vector3.UP * 1.9
	var chase := smoothstep(5.7, 7.4, _time)
	var follow := _cup + _in * maxf(-5.5, out - 9.5)
	follow.y = _ground(follow) + 3.3
	from = from.lerp(follow, chase)
	look = look.lerp(_horse.global_position + Vector3.UP * 3.0, smoothstep(5.6, 6.6, _time))
	_film(from + _kit.shake(_time, 0.05 * pace * chase), look)
	_kit.veil(self, _camera, DARK, smoothstep(_over - 0.85, _over - 0.15, _time))


# --- The judge -----------------------------------------------------------

func _begin_sentence() -> void:
	var door: Array = _piece.data.get("door", [0, 0, 0, 0])
	_door = _place(door)
	var turn := deg_to_rad(float(door[3]))
	_out = Vector3.BACK.rotated(Vector3.UP, turn)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color("0c0907")
	_hole = Build.mesh(self, Build.box_mesh(Vector3(2.24, 4.4, 0.06)), Vector3.ZERO, black)
	_hole.global_transform = Transform3D(Basis(Vector3.UP, turn), _door + Vector3.UP * 2.2 + _out * 0.3)
	_leaf = Node3D.new()
	add_child(_leaf)
	_leaf.global_transform = Transform3D(Basis(Vector3.UP, turn), _door - _out.cross(Vector3.UP) * -1.12 + _out * 0.42)
	var oak := Build.material(Color("10131f"))
	var frame := Build.material(Color("0a0c14"))
	Build.mesh(_leaf, Build.box_mesh(Vector3(2.24, 4.4, 0.14)), Vector3(1.12, 2.2, 0), oak)
	for row in 3:
		for side: float in [-1.0, 1.0]:
			Build.mesh(_leaf, Build.box_mesh(Vector3(0.82, 1.12, 0.05)), Vector3(1.12 + side * 0.52, 0.85 + row * 1.38, 0.08), frame)
	Build.mesh(_leaf, Build.sphere_mesh(0.1, 8), Vector3(2.02, 2.1, 0.16), Build.material(Color("c98a2b")))
	# The judge from the yard, if that model is here. If not, the warder does the talking.
	var guests := _course.pieces.get("guests") as Piece
	if guests and guests.get_child_count():
		for each: Dictionary in guests.get_child(0).get("_all"):
			if each.who == "judge":
				_judge = Node3D.new()
				add_child(_judge)
				Build.mesh(_judge, (each.shown as MeshInstance3D).mesh, Vector3.ZERO, each.look).scale = Vector3.ONE * 1.7
	_warder = Node3D.new()
	add_child(_warder)
	var lent: Dictionary = guests.get_child(0).get("lent") if guests and guests.get_child_count() else {}
	if lent.has("officer"):
		Build.mesh(_warder, lent.officer, Vector3.ZERO, _course.gadget("lincoln_guests.gd")._cloth()).scale = Vector3.ONE * 1.8
	elif _shapes.has("warder"):
		_models.add(_warder, _shapes, "warder").scale = Vector3.ONE * 1.8
	var speaker := _judge if _judge else _warder
	var last := 5.0 + 0.16 * _balls.size()
	_over = last + 3.7
	_cues = [[0.5, _sound.bind("lincoln-bolt.ogg")], [1.9, _say.bind(speaker, "Guilty.", 4.0)], [3.7, _say.bind(speaker, "Slow play. Off to chapel.", 4.0)],
		[last + 0.2, _say.bind(_warder, "And you.", 4.0)], [last + 2.65, _slam]]


func _slam() -> void:
	_sound("lincoln-slam.ogg")
	_course.whoosh.emit(_door)


func _try() -> void:
	_lower_flag()
	_kit.hop_out(_balls, _cup, _time)
	var side := _out.cross(Vector3.UP).normalized()
	var last := 5.0 + 0.16 * _balls.size()
	var shut := last + 2.3
	var open := smoothstep(0.7, 1.3, _time) - pow(clampf((_time - shut) / 0.38, 0.0, 1.0), 2.0)
	_leaf.rotation.y = atan2(_out.x, _out.z) - 2.75 * open
	_leaf.visible = _time > 0.4
	_hole.visible = _time > 0.6
	if _judge:
		_walk_out(_judge, 1.0, 1.8, _out * 1.9, side * 2.4 + _out * 2.7, last + 0.75)
	_walk_out(_warder, 2.6, 3.5, _out * 1.4, side * -2.0 + _out * 1.6, last + 1.5)
	for i in _balls.size():
		# The last one hangs back until it's told.
		var begun := 5.0 + 0.16 * i + (0.75 if i == _balls.size() - 1 else 0.0)
		var part := clampf((_time - begun) / 1.0, 0.0, 1.0)
		if part <= 0.0:
			continue
		var from: Vector3 = _kit.place(i, _balls.size(), _cup)
		var step := _door + _out * 3.4 + Vector3.UP * Ball.RADIUS
		var inside := _door - _out * 0.6 + Vector3.UP * Ball.RADIUS
		var at := from.lerp(step, clampf(part / 0.6, 0.0, 1.0)) if part < 0.6 else step.lerp(inside, (part - 0.6) / 0.4)
		at.y = lerpf(from.y, step.y, smoothstep(0.0, 0.6, part)) + 0.7 * absf(sin(part * PI * 3.0)) * (1.0 - part)
		_balls[i].global_position = at
		_balls[i].visible = part < 0.95
	var from := _cup + _out * 6.2 + side * 3.6 + Vector3.UP * 3.0
	var near := _door + _out * 6.4 + Vector3.UP * 2.6
	from = from.lerp(near, smoothstep(1.2, 4.0, _time) * 0.55 + smoothstep(last, shut, _time) * 0.45)
	var look := (_cup + Vector3.UP * 1.6).lerp(_door + Vector3.UP * 2.0, smoothstep(0.5, 1.8, _time) * 0.8 + smoothstep(last, shut, _time) * 0.2)
	_film(from + _kit.shake(_time, 0.16 * smoothstep(0.35, 0.0, absf(_time - shut - 0.42))), look)
	_kit.veil(self, _camera, DARK, smoothstep(shut + 0.55, shut + 1.05, _time))


## Out of the door, off to one side, and back in at `back`.
func _walk_out(who: Node3D, from: float, until: float, step: Vector3, stand: Vector3, back: float) -> void:
	var part := clampf((_time - from) / (until - from), 0.0, 1.0) - clampf((_time - back) / 0.8, 0.0, 1.0)
	who.visible = part > 0.0
	var first := _door - _out * 0.7
	var at := first.lerp(_door + step, minf(1.0, part * 2.0)) if part < 0.5 else (_door + step).lerp(_door + stand, part * 2.0 - 1.0)
	var walking := part > 0.0 and part < 1.0
	who.global_position = at + Vector3.UP * (0.12 * absf(sin(_time * 11.0)) if walking else 0.0)
	var face := atan2(_out.x, _out.z)
	who.rotation = Vector3(0, face + (PI if _time > back and walking and who == _warder else 0.0), 0.05 * sin(_time * 11.0) if walking else 0.0)


# --- The hoover ----------------------------------------------------------

func _begin_hoover() -> void:
	_nozzle = Node3D.new()
	add_child(_nozzle)
	var red := Build.material(Color("c4252b"))
	var dark := Build.material(Color("22222a"))
	var steel := Build.material(Color("c9ced6"))
	steel.metallic = 0.7
	steel.roughness = 0.3
	Build.mesh(_nozzle, Build.box_mesh(Vector3(5.6, 1.0, 2.0)), Vector3(0, 0.75, 0), red)
	var hood := Build.mesh(_nozzle, Build.cylinder_mesh(1.5, 1.6, 0.62), Vector3(0, 1.9, 0), red)
	hood.scale = Vector3(1.35, 1, 0.66)
	Build.mesh(_nozzle, Build.box_mesh(Vector3(5.75, 0.3, 2.15)), Vector3(0, 0.2, 0), dark)
	Build.mesh(_nozzle, Build.box_mesh(Vector3(5.2, 0.1, 1.5)), Vector3(0, 0.03, 0), Build.material(Color("050507")))
	for x in 13:
		Build.mesh(_nozzle, Build.box_mesh(Vector3(0.12, 0.34, 0.16)), Vector3(-2.7 + x * 0.45, -0.08, 1.0), Build.material(Color("d9cda8")))
	Build.mesh(_nozzle, Build.box_mesh(Vector3(2.4, 0.3, 0.06)), Vector3(0, 0.85, 1.02), Build.material(Color("f3efe4")))
	Build.mesh(_nozzle, Build.cylinder_mesh(0.62, 9.0), Vector3(0, 7.0, 0), steel)
	Build.mesh(_nozzle, Build.cylinder_mesh(0.8, 0.7), Vector3(0, 11.6, 0), dark)
	for i in 34:
		Build.mesh(_nozzle, Build.cylinder_mesh(0.78 if i % 2 else 0.66, 0.62), Vector3(0, 12.2 + i * 0.6, 0), dark)
	if _hose == null:
		_hose = Shader.new()
		_hose.code = HOSE
	var paint := ShaderMaterial.new()
	paint.shader = _hose
	# The way up it, out of sight above the roof.
	var tube := CylinderMesh.new()
	tube.top_radius = 2.4
	tube.bottom_radius = 2.4
	tube.height = 60.0
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 28
	tube.rings = 1
	_inside = Build.mesh(self, tube, _cup + Vector3.UP * 160.0, paint)
	_inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inside.visible = false
	# The warder has a word with it.
	var people := _course.pieces.get("people") as Piece
	if people and people.get_child_count():
		_guard = people.get_child(0).get("_warder")
	if _guard:
		people.get_child(0).set_physics_process(false)
		_guard_home = _guard.global_position
	_over = 8.7
	_cues = [[0.8, _sound.bind("lincoln-hoover.ogg", -6.0)], [2.0, _course.whoosh.emit.bind(_cup)], [4.35, _course.whoosh.emit.bind(_cup)], [6.2, _course.whoosh.emit.bind(_cup)]]
	if _guard:
		_cues.insert(2, [2.5, _say.bind(_guard, "Oi. That's evidence.", 5.8)])


func _suck() -> void:
	const DOWN := 2.3
	const TAKE := 3.0
	const DIVE := 5.4
	const UP := 6.2
	_kit.hop_out(_balls, _cup, _time)
	var low := smoothstep(0.7, DOWN, _time)
	var hum := smoothstep(DOWN - 0.4, DOWN, _time)
	var at := _cup + Vector3(0.7 * sin(maxf(0.0, _time - DOWN) * 2.6) * hum, lerpf(33.0, 2.5, low), 0)
	_nozzle.global_position = at + _kit.shake(_time, 0.035 * hum)
	_nozzle.rotation = Vector3(0, 0.45 + 0.25 * sin(_time * 1.8), 0.05 * sin(_time * 2.6))
	var many := _balls.size()
	for i in many:
		var begun := TAKE + 0.8 * i / many
		var home: Vector3 = _kit.place(i, many, _cup)
		if _time < DOWN - 0.2:
			continue
		if _time < begun:
			# Trying to stay where they are.
			var worry := smoothstep(DOWN - 0.2, begun, _time)
			_balls[i].global_position = home + _kit.shake(_time + i, 0.09 * worry) + Vector3.UP * (0.09 + 0.25 * worry * absf(sin(_time * 21.0 + i)))
			continue
		var part := clampf((_time - begun) / 0.42, 0.0, 1.0)
		var swirl := (home - _cup).rotated(Vector3.UP, part * 5.0) * (1.0 - part)
		_balls[i].global_position = _cup.lerp(_nozzle.global_position + Vector3.UP * 0.2, part * part) + swirl
		_balls[i].visible = part < 1.0
	# The flag goes after them, and then the warder, boots last.
	for each in _flag:
		each.global_position.y += maxf(0.0, _time - 3.9) * 40.0 * get_process_delta_time()
		each.visible = _time < 4.3
	if _guard:
		var spot := _cup + Vector3(-3.5, 0, 1.6)
		var there := smoothstep(0.3, 1.9, _time)
		var part := clampf((_time - 4.35) / 0.75, 0.0, 1.0)
		var up := part * part
		_guard.global_position = _guard_home.lerp(spot, there).lerp(_nozzle.global_position + Vector3.DOWN * 0.8, up)
		if part <= 0.0:
			_guard.global_position += Vector3.UP * 0.1 * absf(sin(_time * 11.0)) * float(there < 1.0) + _kit.shake(_time, 0.05 * smoothstep(3.4, 4.3, _time))
		# The model faces -z, and goes in head first with its boots trailing.
		var face := Basis(Vector3.UP, atan2(-(_cup.x - spot.x), -2.2))
		_guard.global_basis = Basis(Vector3.BACK, -1.25 * sin(part * PI)) * face * Basis.from_scale(Vector3.ONE * (1.0 - 0.72 * up))
		_guard.visible = part < 1.0
	var from := _cup + Vector3(6.0, 3.3, 7.4)
	var look := _cup + Vector3.UP * lerpf(1.0, 2.0, low)
	look.y += 6.0 * smoothstep(0.7, 1.2, _time) * (1.0 - smoothstep(1.4, DOWN, _time))
	# And then it notices whoever is watching.
	var dive := pow(clampf((_time - DIVE) / (UP - DIVE), 0.0, 1.0), 2.4)
	from = from.lerp(_nozzle.global_position + Vector3(0, -0.6, 0.3), dive)
	look = look.lerp(_nozzle.global_position + Vector3.UP * 1.2, smoothstep(DIVE - 0.3, DIVE + 0.2, _time))
	if _time < UP:
		_film(from + _kit.shake(_time, 0.05 * hum + 0.3 * dive), look, 65.0 + 22.0 * dive)
		_kit.veil(self, _camera, DARK, smoothstep(UP - 0.18, UP - 0.02, _time))
		return
	var gone := _time - UP
	_inside.visible = true
	(_inside.material_override as ShaderMaterial).set_shader_parameter("gone", gone * 9.0)
	var middle := _cup + Vector3.UP * 160.0
	for i in many:
		var turn := i * 2.4 + gone * (4.0 + i % 3)
		_balls[i].visible = true
		_balls[i].scale = Vector3.ONE * 2.2
		_balls[i].global_position = middle + Vector3(cos(turn) * 1.1, -9.0 + 0.8 * i + 2.0 * sin(gone * 3.0 + i), sin(turn) * 1.1)
	_camera.fov = 88.0
	var eye := middle + Vector3(0.4 * sin(gone * 5.0), -18.0, 0.4 * cos(gone * 4.0))
	_camera.global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.BACK, gone * 1.4), eye)
	_kit.veil(self, _camera, DARK if gone < 0.8 else Color("fffbe9"), maxf(1.0 - smoothstep(0.02, 0.25, gone), smoothstep(_over - 0.75, _over - 0.1, _time)))


# --- The hound -----------------------------------------------------------

## When it has them all, when the picture goes upstairs, and when it's off again.
const GOT := 4.0
const UPSTAIRS := 4.9
const OFF := 8.9

func _begin_hound() -> void:
	_tower = _course.gadget("tower_bowl.gd")
	var folk := _course.pieces.get("folk") as Piece
	if folk:
		for each: Node in folk.get_children():
			if "_hound" in each:
				_folk = each
	var look := _course.pieces.get("look") as Piece
	if look and look.get_child_count():
		_snout = look.get_child(0).get("_snout")
	if _folk:
		_folk.set_physics_process(false)
		_folk.set_process(false)
		_hound = _folk._hound
		_guard = _folk._guard
		_hound_from = _hound.global_position
		_hound_turn = _hound.rotation.y
	_over = OFF + 1.0
	_cues = [[2.5, _course.whoosh.emit.bind(_cup)], [UPSTAIRS + 0.5, _course.whoosh.emit.bind(Vector3(0, 4, 0))]]
	if _guard:
		_cues.append_array([[UPSTAIRS + 1.0, _say.bind(_guard, "Drop it.", 5.8)], [UPSTAIRS + 3.05, _say.bind(_guard, "He never drops it.", 5.8)]])
	_cues.append([OFF + 0.7, _course.whoosh.emit.bind(_by_the_hole())])


## Where the picture is upstairs: a little way up the bowl, on the tee's side.
func _by_the_hole() -> Vector3:
	return _tower.place(23.5, 0.0, _tower.height(23.5) + 3.0)


func _run_hound(at: Vector3, turn: float, lean: float, pace: float) -> void:
	var beat := _time * 13.0
	_hound.global_position = at + Vector3.UP * 0.22 * pace * absf(sin(beat))
	_hound.rotation = Vector3(lean + 0.07 * pace * sin(beat * 2.0), turn, 0)
	for i in _folk._legs.size():
		_folk._legs[i].rotation.x = 0.75 * pace * sin(beat + (PI if i in [0, 3] else 0.0))


## Where a ball sits in its mouth: the first in front, and then out at the sides.
func _mouthful(i: int) -> Vector3:
	var row := i / 3
	var spot := Vector3([0.0, 0.42, -0.42][i % 3], -0.28 + 0.3 * (row % 2), -0.95 - (0.35 if i % 3 == 0 else 0.0) + 0.34 * (row / 2))
	var on: Node3D = _snout if _snout else _hound
	return on.global_transform * (spot if _snout else spot + Vector3(0, 2.2, -1.6))


func _fetch() -> void:
	_kit.hop_out(_balls, _cup, _time)
	if _hound == null:
		_film(_cup + Vector3(-5.0, 2.8, -3.0), _cup)
		_kit.veil(self, _camera, DARK, smoothstep(2.0, 3.0, _time))
		if _time > 3.0:
			_time = maxf(_time, _over)
		return
	if _time < UPSTAIRS:
		_downstairs()
	else:
		_upstairs(_time - UPSTAIRS)
	var many := _balls.size()
	for i in many:
		# One after another, and then they go wherever it goes.
		var part := clampf((_time - 2.5 - 1.2 * i / many) / 0.16, 0.0, 1.0)
		if part > 0.0:
			_balls[i].global_position = (_kit.place(i, many, _cup) as Vector3).lerp(_mouthful(i), part)
	_kit.veil(self, _camera, DARK, maxf(smoothstep(0.22, 0.04, absf(_time - UPSTAIRS)), smoothstep(_over - 0.45, _over - 0.1, _time)))


func _downstairs() -> void:
	_lower_flag()
	var stand := _cup + Vector3(-0.6, 0, 3.7)
	var way := stand - _hound_from
	var there := smoothstep(0.7, 2.2, _time)
	var gone := maxf(0.0, _time - GOT - 0.2)
	var facing := atan2(-way.x, -way.z)
	var turn := lerp_angle(_hound_turn, facing, smoothstep(0.6, 0.9, _time))
	turn = lerp_angle(turn, 0.0, smoothstep(1.7, 2.3, _time))
	# Back the way it came, towards the ladder.
	var home := Vector3(-stand.x, 0, -stand.z).normalized()
	turn = lerp_angle(turn, atan2(-home.x, -home.z), smoothstep(0.0, 0.3, gone))
	var at := _hound_from.lerp(stand, there) + home * 16.0 * gone * gone
	# A nod for every ball.
	var eating := smoothstep(2.3, 2.5, _time) * (1.0 - smoothstep(3.7, 3.95, _time))
	var pace := (1.0 if there > 0.0 and there < 1.0 else 0.0) + smoothstep(0.0, 0.2, gone)
	_run_hound(at, turn, -eating * (0.26 + 0.10 * sin(_time * 24.0)), pace)
	_film(_cup + Vector3(-6.0, 2.9, -2.8), _cup + Vector3(0, 1.1, 1.8 + 3.0 * smoothstep(0.0, 0.7, gone)))


func _upstairs(now: float) -> void:
	var angle := 0.28
	var out := 12.5
	var floor_: float = _tower.height(out)
	var stop: Vector3 = _tower.place(out, angle, floor_)
	var slope := 0.40
	if now < 1.2:
		# Up out of the hole and over the rail.
		var part := clampf((now - 0.25) / 0.85, 0.0, 1.0)
		var at := Vector3(0, -7.0, 0).lerp(stop, part) + Vector3.UP * 7.5 * sin(part * PI)
		_run_hound(at, angle + PI, lerpf(1.1, slope, part), 1.0)
	else:
		# It has a think, looks at the guard, and doesn't.
		var gone := clampf((now - (OFF - UPSTAIRS)) / 1.15, 0.0, 1.0)
		var far := lerpf(out, 36.0, gone * gone)
		var pace := smoothstep(0.0, 0.1, gone)
		var glance := smoothstep(1.5, 1.8, now) * (1.0 - smoothstep(3.6, 3.9, now))
		_run_hound(_tower.place(far, lerpf(angle, 0.20, gone), _tower.height(far, true) if far > 30.0 else _tower.height(far)), angle + PI - 0.75 * glance, slope * (1.0 - 0.6 * glance), pace)
	# The guard stops what he's doing.
	_guard.global_position = _tower.place(13.5, -0.42, _tower.height(13.5) + 0.1)
	var to := _hound.global_position - _guard.global_position
	_guard.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	var eye := _by_the_hole()
	var look := Vector3(-1.4, 5.0, 8.0).lerp(_hound.global_position + Vector3.UP * 2.0, 0.35 * smoothstep(0.6, 1.4, now) + 0.3 * smoothstep(4.1, 4.6, now))
	_film(eye + _kit.shake(_time, 0.08 * smoothstep(4.4, 4.8, now)), look, 58.0)


# --- In the next hole's own place ----------------------------------------

## Changes the holes over, with the next one's light. Without a next hole, because it wasn't
## ready, the picture just goes dark and that's the end of the ride.
func _swap() -> void:
	halfway.emit()
	var game := _course.get_parent() as Sandbox
	if game and game._changed and game._ahead:
		_next = game._ahead
		game.course = _next
		game._light_course()
		game.course = _course


func _light_up() -> void:
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ffd09a")
	_glow.light_energy = 1.6
	_glow.omni_range = 9.0
	_glow.visible = false
	add_child(_glow)


# --- The trebuchet -------------------------------------------------------

## When the arm goes, when it lets them loose, and when they're at the window.
const PULLED := 4.4
const LOOSE := 5.2
const WINDOW := 10.2
const TO_BELL := 0.4
const LEAN := 1.55

func _begin_catapult() -> void:
	_window = _place(_piece.data.get("window", [0, 0, 0]))
	_way_in = _place(_piece.data.get("way_in", [0, 0, 0]))
	_bell = _place(_piece.data.get("bell", [0, 0, 0]))
	var engine := _course.pieces.get("trebuchet") as Piece
	if engine and engine.get_child_count():
		_engine = engine.get_child(0)
		_rest = _engine.leather.position
	var hide_ := Color("7a4630")
	_pouch = Build.mesh(self, Build.cylinder_mesh(1.0, 1.0, 0.8), Vector3.ZERO, Build.material(hide_))
	_pouch.scale = Vector3(1.9, 0.22, 3.2)
	_pouch.visible = false
	_loose = _cup + Vector3.UP * 20.0
	if _engine:
		_loose = _sling(1.0)
		_sling(0.0)
	# The last guard on the wall works it.
	var watch := _course.pieces.get("guards") as Piece
	if watch and watch.get_child_count():
		var all: Array = watch.get_child(0).get("_all")
		watch.get_child(0).set_physics_process(false)
		if all and not all.is_empty():
			var guard: Dictionary = all[-1]
			_guard = guard.turns.get_parent()
			# On his feet, even if a barrel has just knocked him flat.
			guard.turns.rotation = Vector3.ZERO
			if guard.has("warm"):
				guard.warm.visible = true
			guard.words.visible = false
			if guard.has("beam"):
				guard.beam.visible = false
	_light_up()
	for i in 16:
		var pane := Build.mesh(self, Build.box_mesh(Vector3(0.5 + 0.06 * (i % 5), 0.7 - 0.07 * (i % 4), 0.04)), Vector3.ZERO, Build.material(Color("9db7e6"), 0.8))
		pane.visible = false
		_glass.append(pane)
	_over = WINDOW + TO_BELL + 2.0 + 0.06 * _balls.size()
	_cues = [[PULLED, _course.whoosh.emit.bind(_cup)], [LOOSE, _sound.bind("lincoln-slam.ogg")], [WINDOW, _swap], [WINDOW + 0.02, _course.boom.emit.bind(_way_in, false)], [WINDOW + TO_BELL, _ring]]
	if _guard:
		_cues.push_front([3.4, _say.bind(_guard, "Mind the bell.", 4.6)])
		_cues.push_front([1.3, _say.bind(_guard, "Single to the cathedral?", 4.6)])


func _ring() -> void:
	var works := _next.pieces.get("works") as Piece if _next else null
	if works and works.get_child_count() and works.get_child(0).has_method("bong"):
		works.get_child(0).call("bong")


## Leans the arm for `part` of the throw, and more than 1 is after it. Where the leather is, in the world.
func _sling(part: float) -> Vector3:
	var ready_: float = _engine.READY
	var long: float = _engine.LONG
	var lean := lerpf(ready_, LEAN, pow(minf(part, 1.0), 1.9))
	var after := maxf(0.0, part - 1.0) * (LOOSE - PULLED)
	lean += 0.5 * sin(after * 5.0) * exp(-after * 1.3)
	var axle: Vector3 = _engine.arm.position
	var tip0 := axle + Vector3(-long, 0, 0).rotated(Vector3.BACK, -ready_)
	var tip := axle + Vector3(-long, 0, 0).rotated(Vector3.BACK, -lean)
	var rope := _rest - tip0
	var angle := fposmod(atan2(rope.y, rope.x), TAU)
	# It drags behind the arm first, and then whips round over the top.
	var now := angle + 0.55 * sin(PI * minf(part, 1.0))
	now = lerpf(now, 1.75, smoothstep(0.3, 1.0, part))
	now = lerpf(now, -PI / 2.0, smoothstep(0.0, 1.3, after))
	var at := tip + Vector3(cos(now), sin(now), 0) * rope.length()
	at.y = maxf(at.y, _rest.y)
	_engine.leather.position = at
	_engine.aim(lean)
	return _engine.to_global(at)


## Where they are on the way over, from 0 to 1.
func _throw(part: float) -> Vector3:
	return _loose.lerp(_window, part) + Vector3.UP * 180.0 * part * (1.0 - part)


func _hurl() -> void:
	if _time < WINDOW:
		_over_the_roofs()
	elif _next:
		_into_the_tower(_time - WINDOW)
	else:
		_time = maxf(_time, _over)
	_kit.veil(self, _camera, DARK, smoothstep(0.16, 0.03, absf(_time - WINDOW)) if _time < WINDOW or _next else 1.0)


func _over_the_roofs() -> void:
	_lower_flag()
	_kit.hop_out(_balls, _cup, _time)
	var part := (_time - PULLED) / (LOOSE - PULLED)
	var gone := clampf((_time - LOOSE) / (WINDOW - LOOSE), 0.0, 1.0)
	if part > 0.0 and _engine:
		var at := _sling(part)
		_pouch.visible = true
		_pouch.global_position = at
		for i in _balls.size():
			_balls[i].global_position = at + (_kit.place(i, _balls.size(), Vector3.ZERO) as Vector3) + Vector3.UP * 0.1
	if gone > 0.0:
		for i in _balls.size():
			var beside: Vector3 = _kit.place(i, _balls.size(), Vector3.ZERO)
			var spot := Vector3(-0.4 * i, 0.9 * cos(i * 1.7), sin(i * 2.4) * (0.5 + 0.35 * sqrt(i)))
			spot += Vector3(0, sin(_time * 2.7 + i * 2.0), cos(_time * 2.1 + i)) * 0.3
			_balls[i].global_position = _throw(gone) + beside.lerp(spot, smoothstep(0.0, 0.25, gone)) * (1.0 - 0.4 * smoothstep(0.85, 1.0, gone))
	if _guard:
		_guard.global_position = _cup + Vector3(3.6, 0.0, -5.0)
		_guard.rotation.y = PI * 0.92
	# Next to it, then from behind to see where it's going, and then after them.
	var near := _cup + Vector3(-9.0, 4.2, 4.5)
	var behind := _cup + Vector3(-19.0, 7.5, 9.0)
	var back := smoothstep(3.7, 4.7, _time)
	var from := near.lerp(behind, back)
	var look := (_cup + Vector3(1.6, 2.2, -1.5)).lerp(_cup + Vector3(14.0, 10.0, -1.0), back)
	var chase := smoothstep(LOOSE - 0.35, LOOSE + 0.65, _time)
	var follow := _throw(maxf(0.0, gone - 0.021)) + Vector3(0, 2.2, 0)
	if gone <= 0.0:
		follow = _loose + Vector3(-8.0, -1.0, 0)
	from = from.lerp(follow, chase)
	look = look.lerp(_throw(gone).lerp(_window, 0.12 + 0.25 * gone), smoothstep(LOOSE - 0.25, LOOSE + 0.4, _time))
	_film(from + _kit.shake(_time, 0.10 * smoothstep(0.25, 0.0, absf(_time - LOOSE))), look, 65.0 + 8.0 * chase)


func _into_the_tower(now: float) -> void:
	if _guard:
		_guard.visible = false
	_pouch.visible = false
	var off := Vector3(_way_in.x - _bell.x, 0, _way_in.z - _bell.z).normalized()
	var clang := _bell + off * 1.9
	for i in _balls.size():
		var late := now - 0.06 * i
		var ball := _balls[i]
		ball.visible = late > 0.0
		var home: Vector3 = _kit.place(i, _balls.size(), _tee, 0.95 if _balls.size() > 1 else 0.0)
		var struck := clang + Vector3(0.35 * sin(i * 2.4), 0.45 * cos(i * 1.7), 0)
		if late < TO_BELL:
			ball.global_position = (_way_in + Vector3(0.5 * sin(i * 2.4), 0.8 * cos(i * 1.7), 0)).lerp(struck, clampf(late / TO_BELL, 0.0, 1.0))
			continue
		var part := clampf((late - TO_BELL) / 0.8, 0.0, 1.0)
		var again := clampf((late - TO_BELL - 0.8) / 0.4, 0.0, 1.0)
		ball.global_position = struck.lerp(home, part) + Vector3.UP * (2.6 * 4.0 * part * (1.0 - part) + 0.5 * 4.0 * again * (1.0 - again))
	_glow.visible = true
	_glow.global_position = _balls[0].global_position + Vector3(-0.8, 2.4, 0)
	for i in _glass.size():
		var pane := _glass[i]
		pane.visible = now < 1.5
		var way := Vector3(sin(i * 2.4) * 2.2, 1.5 + 2.0 * cos(i * 1.7), -3.0 - (i % 4) * 1.6)
		pane.global_position = _way_in + Vector3(sin(i * 5.1) * 1.4, cos(i * 3.7) * 2.6, -0.2) + way * now + Vector3.DOWN * 7.0 * now * now
		pane.rotation = Vector3(i + now * 7.0, i * 2.0 + now * 5.0, now * 4.0)
	var from := _tee + Vector3(-4.3, 4.6, -1.6)
	var look := Vector3(_bell.x, _tee.y + 3.9, lerpf(_tee.z, _bell.z, 0.42))
	_camera.global_transform = Transform3D(Basis(), from + _kit.shake(_time, 0.35 * exp(-3.0 * maxf(0.0, now - TO_BELL)) * float(now > TO_BELL))).looking_at(look, Vector3.UP)
	var end := smoothstep(_over - WINDOW - 1.25, _over - WINDOW - 0.05, now)
	_camera.fov = lerpf(76.0, 65.0, end)
	_camera.global_transform = _camera.global_transform.interpolate_with(_behind_tee(), end)


# --- The basket ----------------------------------------------------------

## When it swings out over the hole, when it's through, and when it's down at the other end.
const SWING_OUT := 3.4
const THROUGH := 5.6
const DOWN_THERE := 18.6
const FLOOR_ := 0.32

func _begin_basket() -> void:
	var points: Array = _piece.data.get("route", [])
	for i in points.size():
		var lean := (_place(points[mini(points.size() - 1, i + 1)]) - _place(points[maxi(0, i - 1)])) / 6.0
		_route.add_point(_place(points[i]), -lean, lean)
	_basket = Node3D.new()
	add_child(_basket)
	var wicker := Build.material(Color("a9793f"))
	var dark := Build.material(Color("6f4b26"))
	Build.mesh(_basket, Build.box_mesh(Vector3(3.2, 0.2, 2.6)), Vector3.UP * 0.1, dark)
	for side: float in [-1.0, 1.0]:
		for row in 4:
			var paint := wicker if row % 2 else Build.material(Color("bd8d50"))
			Build.mesh(_basket, Build.box_mesh(Vector3(3.3, 0.27, 0.14)), Vector3(0, 0.33 + row * 0.27, side * 1.3), paint)
			Build.mesh(_basket, Build.box_mesh(Vector3(0.14, 0.27, 2.6)), Vector3(side * 1.6, 0.33 + row * 0.27, 0), paint)
		Build.mesh(_basket, Build.box_mesh(Vector3(3.5, 0.14, 0.24)), Vector3(0, 1.36, side * 1.3), dark)
		Build.mesh(_basket, Build.box_mesh(Vector3(0.24, 0.14, 2.8)), Vector3(side * 1.6, 1.36, 0), dark)
	var hemp := Build.material(Color("d8c08a"))
	for x: float in [-1.55, 1.55]:
		for z: float in [-1.25, 1.25]:
			var way := Vector3(0, 4.6, 0) - Vector3(x, 1.4, z)
			var line := Build.mesh(_basket, Build.cylinder_mesh(0.045, way.length()), Vector3(x, 1.4, z) + way / 2.0, hemp)
			line.basis = Basis(Quaternion(Vector3.UP, way.normalized()))
	Build.mesh(_basket, Build.sphere_mesh(0.2, 8), Vector3.UP * 4.6, Build.material(Color("4b4d52")))
	_rope = Build.mesh(_basket, Build.cylinder_mesh(0.06, 1.0), Vector3.ZERO, hemp)
	Build.mesh(_basket, Build.box_mesh(Vector3(2.5, 0.62, 0.05)), Vector3(0, 0.78, 1.42), Build.material(Color("efe9d8")))
	var words := Label3D.new()
	words.text = "NOT FOR\nPASSENGERS"
	words.font_size = 48
	words.outline_size = 0
	words.pixel_size = 0.0052
	words.line_spacing = -10.0
	words.modulate = Color("8c1c1c")
	words.position = Vector3(0, 0.78, 1.46)
	_basket.add_child(words)
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color("060504")
	_trap = Build.mesh(self, Build.box_mesh(Vector3(4.2, 0.04, 3.6)), _cup + Vector3.UP * 0.03, black)
	_trap.visible = false
	_light_up()
	_over = DOWN_THERE + 2.0
	_cues = [[SWING_OUT - 0.2, _sound.bind("lincoln-bolt.ogg", -4.0)], [THROUGH, _swap]]


## Where a ball sits in it: three rows, and then on top.
func _seat(i: int) -> Vector3:
	return _basket.global_transform * Vector3((i % 4 - 1.5) * 0.7, FLOOR_ + 0.25 + 0.42 * (i / 8), ((i / 4) % 2 - 0.5) * 0.9)


func _lower() -> void:
	if _time < THROUGH:
		_through_the_floor()
	elif _next and _route.point_count > 1:
		_down_the_nave(_time - THROUGH)
	else:
		_time = maxf(_time, _over)
	_kit.veil(self, _camera, DARK, maxf(smoothstep(THROUGH - 0.7, THROUGH - 0.1, _time) * (1.0 - smoothstep(THROUGH + 0.05, THROUGH + 0.9, _time)), 0.0) if _time < THROUGH or _next else 1.0)


func _hang(at: Vector3, high: float, sway: float) -> void:
	_basket.global_position = at
	_basket.rotation = Vector3(sway * sin(_time * 1.5), 0.10 * sin(_time * 0.6), sway * cos(_time * 1.2))
	var long := maxf(0.5, high - at.y - 4.6)
	_rope.position = Vector3.UP * (4.6 + long / 2.0)
	_rope.scale.y = long


func _through_the_floor() -> void:
	_lower_flag()
	_kit.hop_out(_balls, _cup, _time)
	var beside := _cup + Vector3(3.6, 0.05, -0.8)
	var come := smoothstep(0.6, 1.9, _time)
	var out := smoothstep(SWING_OUT, SWING_OUT + 0.8, _time)
	var sink := pow(clampf((_time - SWING_OUT - 0.9) / 1.3, 0.0, 1.0), 1.6)
	var at := beside.lerp(_cup, out) + Vector3.UP * (11.0 * (1.0 - come) + 1.0 * sin(out * PI) + 0.35 * out - 5.5 * sink)
	_basket.visible = _time > 0.5
	_hang(at, _cup.y + 40.0, 0.03 * come)
	_glow.visible = true
	_glow.global_position = _cup + Vector3(1.4 * (1.0 - out), 3.2, 3.2)
	_trap.visible = _time > SWING_OUT
	_trap.scale = Vector3(1, 1, smoothstep(SWING_OUT, SWING_OUT + 0.35, _time) + 0.01)
	for i in _balls.size():
		var part := clampf((_time - 2.1 - 0.7 * i / _balls.size()) / 0.45, 0.0, 1.0)
		if part > 0.0:
			_balls[i].global_position = (_kit.place(i, _balls.size(), _cup) as Vector3).lerp(_seat(i), part) + Vector3.UP * 1.7 * sin(part * PI)
			_balls[i].visible = at.y > _cup.y - 1.6
	var from := _cup + Vector3(-0.4, 3.7, 8.6)
	var look := _cup + Vector3(1.4, 1.4, 0)
	_film(from, look.lerp(_cup, out))


func _down_the_nave(now: float) -> void:
	_trap.visible = false
	_glow.visible = false
	var long := _route.get_baked_length()
	var part := clampf(now / (DOWN_THERE - THROUGH), 0.0, 1.0)
	var at := _route.sample_baked(long * lerpf(part, smoothstep(0.0, 1.0, part), 0.8), true)
	var out := _time - DOWN_THERE
	# Empty, it goes back up the way it came.
	var up := smoothstep(0.75, 2.0, out)
	_hang(at + Vector3.UP * 16.0 * up * up, at.y + 60.0, 0.035)
	for i in _balls.size():
		var hop := clampf((out - 0.4 * i / _balls.size()) / 0.45, 0.0, 1.0)
		var home: Vector3 = _kit.place(i, _balls.size(), _tee, 2.3 if _balls.size() > 1 else 0.0)
		_balls[i].visible = true
		_balls[i].global_position = _seat(i) if hop <= 0.0 else _balls[i].global_position.lerp(home, hop) + Vector3.UP * 0.5 * sin(hop * PI)
	# Looking down on it first, and it's a long way. Then in front of it, looking back.
	var round_ := smoothstep(1.6, 5.0, now)
	var eye := at + Vector3(2.4, 8.5, 1.6).lerp(Vector3(0.6, 3.4, 9.5), round_)
	# There's a wall behind the tee.
	eye.z = minf(eye.z, _tee.z + 4.4)
	var look := at + Vector3(0, 0, -0.4).lerp(Vector3(0, 1.6, -4.0), round_)
	_camera.global_transform = Transform3D(Basis(), eye).looking_at(look, Vector3.UP)
	_camera.fov = 65.0
	_camera.global_transform = _camera.global_transform.interpolate_with(_behind_tee(), smoothstep(DOWN_THERE - THROUGH - 1.6, DOWN_THERE - THROUGH + 1.2, now))
