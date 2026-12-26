extends Node3D
## Takes everyone from one underwater hole to the next, or ends the last one. `kind` is how:
##   rock     the captain hits a rock at last, and everybody sinks into the glass tube
##   torpedo  the cup is an airlock, and fires everyone out towards the wreck
##   manta    a manta ray scoops them off the green and dives off the edge of the shelf
##   taxi     a small yellow submarine picks them up with its claw, and drops one
##   pod      everyone gets in the escape pod. It goes down
##   whale    the whale wakes up, swims to the surface and sneezes them into a lifeboat
## `to` is the next course, "" for none, and `end` where the camera is when it gets there, as
## [x, y, z] in that course, looking at `tee`. Put the piece last and at 0, 0, 0: it knows the
## others by their ids. The models come from tools/models/rides.py, and the paint from
## sea_paint.gd.
##
## Everything it needs is made at the start and hidden, so that nothing has to be got ready
## in the middle of a ride. Each kind has a _make, a _begin and a _run.

signal arrived

const SEATS: Array[Vector3] = [Vector3(-0.35, 0, 0.3), Vector3(0.35, 0, 0.3), Vector3(-0.35, 0, -0.35), Vector3(0.35, 0, -0.35),
	Vector3(0, 0, 0.75), Vector3(0, 0, -0.8), Vector3(-0.8, 0, 0), Vector3(0.8, 0, 0),
	Vector3(-0.65, 0, 0.7), Vector3(0.65, 0, 0.7), Vector3(-0.65, 0, -0.75), Vector3(0.65, 0, -0.75)]
const LAMP_RED := Color("ff3b2c")
const LAMP_GREEN := Color("4dff74")

## Bubbles that rise up the picture until there is nothing else. The next hole is built
## behind them.
const VEIL := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 tone : source_color = vec3(0.2, 0.6, 0.7);
uniform float much = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	float up = 1.0 - SCREEN_UV.y;
	vec2 p = vec2((SCREEN_UV.x - 0.5) * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, -up);
	vec3 color = tone * (0.72 + 0.5 * up);
	float solid = smoothstep(0.55, 0.95, much);
	for (int k = 0; k < 6; k++) {
		float size = 9.0 - 1.25 * float(k);
		vec2 q = p * size + vec2(float(k) * 0.37, TIME * (0.35 + 0.10 * float(k)));
		vec2 cell = floor(q);
		float own = hash(cell + float(k) * 17.0);
		float grown = clamp((much * 2.1 - up - own * 0.55) * 2.2, 0.0, 1.0);
		float wide = grown * (0.24 + 0.26 * hash(cell + 5.0));
		vec2 off = fract(q) - 0.5 - (vec2(hash(cell + 1.0), hash(cell + 2.0)) - 0.5) * (1.0 - 2.0 * wide);
		float d = length(off) / max(wide, 0.001);
		float inside = 1.0 - smoothstep(0.94, 1.0, d);
		float rim = smoothstep(0.55, 0.97, d);
		float spot = smoothstep(0.24, 0.16, length(off / max(wide, 0.001) - vec2(-0.38, -0.42)));
		vec3 bubble = mix(tone * (0.95 + 0.5 * up), mix(tone, vec3(1.0), 0.65), max(rim * 0.55, spot * 0.8));
		float thick = inside * clamp(0.25 + 0.6 * rim + spot + 0.3 * much, 0.0, 1.0);
		color = mix(color, bubble, thick);
		solid = max(solid, thick);
	}
	ALBEDO = color;
	ALPHA = solid;
}
"""
## Its wings go up and down by how much of COLOR.a a place has.
const MANTA := """
shader_type spatial;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
uniform float beat = 0.0;
varying vec3 place;
void vertex() {
	place = VERTEX;
	VERTEX.y += COLOR.a * 2.1 * sin(beat - abs(VERTEX.x) * 0.24);
	VERTEX.x *= 1.0 - 0.07 * COLOR.a * abs(sin(beat));
}
void fragment() {
	ALBEDO = COLOR.rgb * (0.82 + 0.32 * texture(sea, place.xz * 0.13).g);
	ROUGHNESS = 0.4;
}
"""
const DAY := """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
varying vec3 way;
void vertex() { way = VERTEX; }
void fragment() {
	vec3 to = normalize(way);
	float up = max(0.0, to.y);
	vec3 low = vec3(0.72, 0.89, 0.95);
	vec3 top = vec3(0.16, 0.50, 0.80);
	vec3 made = mix(low, mix(low, top, 0.62), smoothstep(0.0, 0.26, up));
	made = mix(made, top, smoothstep(0.2, 0.9, up));
	ALBEDO = made + vec3(1.0, 0.93, 0.74) * pow(max(0.0, dot(to, normalize(vec3(0.45, 0.79, 0.42)))), 12.0) * 0.2;
}
"""

## What the names of the models start with that the next hole and its ride are made of.
const NEEDS := {"rock": ["reef", "ride"], "torpedo": ["reef", "wreck", "ride"], "manta": ["reef", "jelly", "ride"],
	"taxi": ["reef", "station", "ride"], "pod": ["reef", "trench", "jelly", "ship", "ride"]}
## Where the look of the next hole cuts its deck: the wreck's hull, the jellyfish field's stretches.
const CUTS := {"torpedo": [48, 152], "manta": [10, 20, 30, 40, 50, 60, 70, 80, 90, 100, 110, 120, 130, 140, 150, 160]}

var to := ""

var _course: Course
var _kind := "rock"
var _end := Vector3.ZERO
var _tee := Vector3.ZERO
var _paint: RefCounted
var _kit: RefCounted
var _cup := Vector3.ZERO
## The way on past the flag, and what is to its right.
var _on := Vector3.FORWARD
var _side := Vector3.RIGHT
var _colors: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _trails: Array[CPUParticles3D] = []
var _camera: Camera3D
var _first := Transform3D.IDENTITY
var _first_fov := 65.0
var _time := 0.0
var _length := 9.0
var _going := false
var _over := false
## Things made at the start, by name.
var _props := {}
var _flag: Array[Node3D] = []
var _veil: MeshInstance3D
var _veil_paint: ShaderMaterial
var _shake := 0.0
var _said := {}
var _scores: Array = []
var _air: Environment
var _sun: DirectionalLight3D
## How things were before the ride: [what, the name of it, its value].
var _before: Array[Array] = []
var _water_was := []
## The background reading: its number, and something in here when it has to stop.
var _reading := -1
var _enough := []


func setup(piece: Piece) -> void:
	_course = piece.course
	to = str(piece.data.get("to", ""))
	_kind = str(piece.data.get("kind", _kind))
	_tee = Piece.to_vector(piece.data.get("tee"), Vector3.ZERO)
	_end = Piece.to_vector(piece.data.get("end"), _tee + Vector3(0, 10, 9))
	add_to_group("ride")


func _ready() -> void:
	set_process(false)
	# After the ship and its look, which move the sea.
	process_priority = 20
	var game := _course.get_parent() as Sandbox
	if game:
		# The round tells everyone how it went just before this leaves.
		game.hole_finished.connect(func(record: Dictionary) -> void: _scores = record.get("players", []))
	# The rest of the course is still being built.
	_prepare.call_deferred()


func _exit_tree() -> void:
	_put_back()
	if _reading >= 0:
		_enough.append(true)
		WorkerThreadPool.wait_for_task_completion(_reading)
		_reading = -1


## Gets the next hole ready while this one is played, in the background, so that nobody
## waits for it when they arrive: its gadgets, its decks and its models.
func _read_ahead() -> void:
	if to == "" or _reading >= 0:
		return
	var gadgets := _course.gadget_folder
	var models := gadgets.path_join("../models").simplify_path()
	var next := gadgets.path_join("../%s.json" % to).simplify_path()
	var paths := PackedStringArray()
	for file in DirAccess.get_files_at(models):
		if file.ends_with(".glb") and file.get_slice("-", 0) in NEEDS.get(_kind, []):
			paths.append(models.path_join(file))
	var store := _course.gadget("sea_paint.gd")
	var decks := _course.gadget("ship_deck.gd")
	var kept := Course._kept
	var known := kept.keys()
	var cuts: Array = CUTS.get(_kind, [])
	var enough := _enough
	_reading = WorkerThreadPool.add_task(func() -> void:
		for path in paths:
			if enough:
				return
			store.read_model(path)
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(next))
		if not data is Dictionary:
			return
		var seen := {}
		for piece: Dictionary in data.get("pieces", []):
			var file := str(piece.get("file", ""))
			var path := gadgets.path_join(file)
			if enough:
				return
			if file == "ship_deck.gd":
				var deck: Node3D = decks.new()
				deck.work_out(piece)
				var last: int = deck._road.size() - 1
				var from := 0
				for cut: int in cuts.filter(func(at: int) -> bool: return at < last) + [last]:
					if not enough:
						store.deck_skin(deck, from, cut)
					from = cut
				deck.free()
			elif file.is_valid_filename() and not path in known and not seen.has(path) and FileAccess.file_exists(path):
				seen[path] = true
				var made := GDScript.new()
				made.source_code = FileAccess.get_file_as_string(path)
				if made.reload() == OK:
					# Handed over between two frames. Whoever was first wins.
					(func() -> void:
						if not kept.has(path):
							kept[path] = [made.source_code, made]).call_deferred())


func _prepare() -> void:
	if not is_inside_tree():
		return
	_kit = _course.gadget("ride_kit.gd").new()
	_paint = _course.gadget("sea_paint.gd").new()
	if not _paint.start(_course, "ride"):
		_paint = null
		return
	if _kind == "torpedo":
		_paint.ripples = 0.0
	_read_ahead()
	_air = get_world_3d().environment
	for each: DirectionalLight3D in _course.get_parent().find_children("*", "DirectionalLight3D", true, false):
		_sun = each
	var green: Piece = _course.pieces.get("green")
	if green:
		_cup = _kit.cup(green)
		_on = -green.global_basis.z.normalized()
		_flag = _kit.flag(green)
	_side = _on.cross(Vector3.UP).normalized()
	_veil_paint = _paint.special(VEIL)
	_veil_paint.render_priority = 127
	_veil = _sheet(_veil_paint)
	# Twelve at most, and each with bubbles of its own.
	for i in SEATS.size():
		_trails.append(_spray(self, Vector3.ZERO, 46, {"life": 1.5, "size": 0.13, "speed": 0.7, "wide": Ball.RADIUS, "pull": 1.6, "world": true}))
	call("_make_" + _kind)
	for each: Variant in _props.values():
		if each is Node3D:
			each.visible = false


func board(color: Color, _from: Vector3) -> void:
	_colors.append(color)


func leave(camera: Camera3D) -> void:
	var aboard := _colors.duplicate()
	_clear_up()
	if _paint == null:
		arrived.emit()
		return
	_colors = aboard
	_camera = camera
	_first = camera.global_transform
	_first_fov = camera.fov
	_time = 0.0
	_shake = 0.0
	_over = false
	_going = true
	for color: Color in _colors:
		var ball := Build.mesh(self, Build.sphere_mesh(Ball.RADIUS, 20), _cup, Build.material(color, 0.2))
		ball.visible = false
		_balls.append(ball)
	call("_begin_" + _kind)
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_time += delta
	# Skipped, or over: it is ready to go again, for when someone plays by themselves.
	if not _going or not is_instance_valid(_camera) or (_time > 0.1 and not _camera.current):
		_clear_up()
		return
	if _over:
		return
	_shake = move_toward(_shake, 0.0, delta * 0.55)
	call("_run_" + _kind, _time)
	if _time < 1.1:
		var part := smoothstep(0.0, 1.0, _time / 1.1)
		_camera.global_transform = _first.interpolate_with(_camera.global_transform, part)
		_camera.fov = lerpf(_first_fov, _camera.fov, part)
	if _time >= _length:
		_over = true
		if to != "":
			# Nothing can be seen any more, and this is where the next hole takes over.
			_put_back()
			_camera.look_at_from_position(_end, _tee)
			_camera.fov = 65.0
		arrived.emit()


func _clear_up() -> void:
	set_process(false)
	_going = false
	_put_back()
	for ball in _balls:
		ball.queue_free()
	_balls.clear()
	_colors.clear()
	_said.clear()
	for trail in _trails:
		trail.emitting = false
	for each: Variant in _props.values():
		if each is Node3D:
			each.visible = false
	if _veil:
		_veil.visible = false


## Changes something for as long as the ride takes.
func _paint_set(what: Object, name_: String, value: Variant) -> void:
	if what == null:
		return
	if not _before.any(func(each: Array) -> bool: return each[0] == what and each[1] == name_):
		_before.append([what, name_, what.get(name_)])
	what.set(name_, value)


func _put_back() -> void:
	for each in _before:
		if is_instance_valid(each[0]):
			each[0].set(each[1], each[2])
	_before.clear()
	if _water_was:
		var wet := _gadget("underwater")
		if wet:
			wet.recolor(_water_was[0], _water_was[1])
		_water_was = []
	Water.remove("ride")


## True once, from a moment on.
func _once(what: String, now: bool) -> bool:
	if not now or _said.has(what):
		return false
	_said[what] = true
	return true


func _gadget(id: String) -> Node:
	var piece: Piece = _course.pieces.get(id)
	return piece.get_child(0) if piece and piece.get_child_count() else null


# --- The camera -------------------------------------------------------------------

func _see(eye: Vector3, at: Vector3, fov := 60.0, up := Vector3.UP) -> void:
	var off := Vector3(sin(_time * 61.0), sin(_time * 53.0), sin(_time * 47.0)) * _shake
	_camera.look_at_from_position(eye + off, at + off * 0.6, up)
	_camera.fov = fov


## Goes smoothly through a list of [time, eye, look, fov].
func _pan(time: float, keys: Array) -> void:
	var k := 0
	while k < keys.size() - 2 and time > keys[k + 1][0]:
		k += 1
	var from: Array = keys[k]
	var next: Array = keys[mini(k + 1, keys.size() - 1)]
	var part := clampf((time - from[0]) / maxf(0.01, next[0] - from[0]), 0.0, 1.0)
	part = lerpf(part, smoothstep(0.0, 1.0, part), 0.8)
	_see(from[1].lerp(next[1], part), from[2].lerp(next[2], part), lerpf(from[3], next[3], part))


## Bubbles over the picture, from none at `from` to nothing else at `done`.
func _cover(from: float, done: float, tone: Color) -> void:
	var much := clampf((_time - from) / (done - from), 0.0, 1.0)
	_veil.visible = much > 0.0
	_veil_paint.set_shader_parameter("much", much)
	_veil_paint.set_shader_parameter("tone", tone)


## A quick curtain of them to hide a jump from one place to another.
func _blink(at: float, tone: Color, half := 0.45) -> void:
	var much := clampf(1.0 - (absf(_time - at) - 0.06) / half, 0.0, 1.0)
	if much > 0.0:
		_veil.visible = true
		_veil_paint.set_shader_parameter("much", much)
		_veil_paint.set_shader_parameter("tone", tone)


# --- Parts that they share ----------------------------------------------------------

## A sheet right in front of the camera, wherever that is.
func _sheet(paint: Material) -> MeshInstance3D:
	var made := Build.mesh(self, QuadMesh.new(), Vector3.ZERO, paint)
	made.custom_aabb = AABB(-Vector3.ONE * 4000, Vector3.ONE * 8000)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.visible = false
	return made


func _holder(key: String, under: Node3D = self) -> Node3D:
	var made := Node3D.new()
	under.add_child(made)
	_props[key] = made
	return made


## Bubbles, unless `mesh` and `paint` say something else. It starts with restart().
func _spray(under: Node3D, at: Vector3, count: int, how: Dictionary) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.emitting = false
	made.amount = count
	made.position = at
	made.lifetime = how.get("life", 1.5)
	made.one_shot = how.has("burst")
	made.explosiveness = how.get("burst", 0.0)
	made.local_coords = not how.get("world", false)
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	made.emission_sphere_radius = how.get("wide", 0.3)
	made.direction = how.get("way", Vector3.UP)
	made.spread = how.get("spread", 40.0)
	made.gravity = Vector3.UP * float(how.get("pull", 1.5))
	made.damping_min = how.get("drag", 0.5)
	made.damping_max = made.damping_min * 1.6
	made.initial_velocity_max = how.get("speed", 1.0)
	made.initial_velocity_min = made.initial_velocity_max * 0.35
	made.scale_amount_max = how.get("size", 0.15)
	made.scale_amount_min = made.scale_amount_max * 0.3
	if how.has("mesh"):
		made.mesh = how.mesh
		made.angular_velocity_max = 400.0
		made.particle_flag_rotate_y = true
		made.material_override = how.get("paint")
	else:
		made.mesh = Build.sphere_mesh(1.0, 8)
		made.material_override = how.get("paint", _paint.special(_course.gadget("reef_look.gd").BUBBLE))
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(made)
	return made


func _line(points: Array) -> Curve3D:
	var made := Curve3D.new()
	made.bake_interval = 0.5
	for i in points.size():
		var lean: Vector3 = (points[mini(points.size() - 1, i + 1)] - points[maxi(0, i - 1)]) / 6.0
		made.add_point(points[i], -lean, lean)
	return made


## Where something is on its way along a line, with its nose ahead. It leans into bends.
func _on_line(line: Curve3D, part: float, lean := 1.6) -> Transform3D:
	var long := line.get_baked_length()
	var along := clampf(part, 0.0, 1.0) * long
	var near := minf(along, long - 0.6)
	var ahead := (line.sample_baked(near + 0.6) - line.sample_baked(near)).normalized()
	var later := minf(near + 5.0, long - 0.6)
	var next := (line.sample_baked(later + 0.6) - line.sample_baked(later)).normalized()
	var turn := Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.97 else Vector3.BACK)
	return Transform3D(turn * Basis(Vector3.FORWARD, clampf(next.dot(turn.x) * lean, -0.8, 0.8)), line.sample_baked(along))


## The balls hop out of the cup and wait round it.
func _hop_out(begin := 0.3) -> void:
	for i in _balls.size():
		var part := clampf((_time - begin - 0.10 * i) / 0.5, 0.0, 1.0)
		var spot := _cup + Vector3(0.95, Ball.RADIUS, 0).rotated(Vector3.UP, TAU * i / _balls.size() + 0.6)
		_balls[i].visible = part > 0.0
		_balls[i].global_position = (_cup + Vector3.DOWN * 0.3).lerp(spot, part) + Vector3.UP * sin(part * PI) * 1.3


## The flag goes up out of the way.
func _lift_flag() -> void:
	for each in _flag:
		_paint_set(each, "position", each.position)
		for was in _before:
			if was[0] == each and was[1] == "position":
				each.position = was[2] + Vector3.UP * 14.0 * pow(clampf((_time - 0.1) / 0.8, 0.0, 1.0), 2.0)


func _trail(i: int, on: bool) -> void:
	_trails[i].global_position = _balls[i].global_position
	_trails[i].emitting = on


## The colour of the water, and how many metres you can see in it.
func _tint(color: Color, clear: float) -> void:
	var wet := _gadget("underwater")
	if wet == null or wet._water == null:
		return
	if _water_was.is_empty():
		_water_was = [wet._color, wet._clear]
	wet.recolor(color, clear)


# --- 1: the captain hits a rock -------------------------------------------------------

const HIT := 4.0
const POUR := 4.8
const UNDER := 6.3
const SPEED := 17.0
## In the frame of the sea, which tips round the ship.
const ROCK := Vector3(7.5, -7.5, -136.0)
const MOUTH := Vector3(17, -46, -121)

var _ship: Node
var _hole := Transform3D.IDENTITY


func _make_rock() -> void:
	_ship = _gadget("sea")
	var look := _gadget("look")
	if _ship == null or look == null:
		return
	var world: Node3D = _ship._world
	var rock := _holder("rock", world)
	for each: Array in [[Vector3.ZERO, 12.0, 31.0, 0.0], [Vector3(15, 0, -9), 5.0, 9.0, 0.0], [Vector3(0, 0.5, 0), 12.5, 60.0, PI]]:
		# The last one hangs down: the rest of it, under water.
		var shown: MeshInstance3D = _paint.put(rock, "rock-0" if each[3] == 0.0 else "rock-1", each[0], 0.0, Color.WHITE, "ship")
		if shown:
			shown.rotation = Vector3(each[3], 1.2, 0)
			shown.scale = Vector3(each[1], each[2], each[1])
			if each[3] == 0.0 and look.get("SURF"):
				var ring := Build.mesh(rock, look._surf_ring(), each[0] + Vector3.UP * 0.5, _paint.special(look.SURF))
				ring.scale = Vector3(each[1], 1, each[1])
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# On the side of the bow, however the hull runs there.
	var hull: Mesh = _paint.model("hull", Color.WHITE, "ship")
	_hole = Transform3D(Basis.IDENTITY, Vector3(5, -4.8, -112))
	if hull:
		var met := hull.generate_triangle_mesh().intersect_ray(Vector3(30, -5.0, -112), Vector3.LEFT)
		if met:
			_hole = Transform3D(Basis.looking_at(-met.normal * signf(met.normal.x), Vector3.UP), met.position)
	var gash := _holder("gash")
	_paint.put(gash, "gash")
	gash.global_transform = _hole
	_props["splinters"] = _spray(self, _hole.origin, 34, {"life": 2.4, "burst": 0.95, "speed": 19.0, "size": 1.2, "pull": -13.0, "spread": 60.0,
		"way": (_hole.basis.z + Vector3.UP * 0.8).normalized(), "mesh": _paint.model("plank"), "drag": 0.2})
	_props["surf"] = _spray(self, Vector3(4, -6.5, -122), 90, {"life": 1.8, "burst": 0.8, "speed": 21.0, "size": 0.6, "pull": -14.0, "spread": 38.0, "wide": 5.0, "paint": _paint.look("cloud")})
	_props["gush"] = _spray(self, _hole.origin, 70, {"life": 0.9, "speed": 6.5, "size": 0.32, "pull": -11.0, "spread": 16.0, "wide": 0.9, "way": _hole.basis.z, "paint": _paint.look("cloud")})
	# What is down there.
	var deep := _holder("deep", world)
	deep.position = world.to_local(MOUTH)
	_paint.put(deep, "mouth")
	Build.mesh(deep, Build.cylinder_mesh(2.98, 24.0), Vector3.DOWN * 12.9, Build.material(Color(0.75, 0.97, 1.0, 0.18))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sand := PlaneMesh.new()
	sand.size = Vector2(300, 300)
	Build.mesh(deep, sand, Vector3.DOWN * 17.0, _paint.look("sand", Color.WHITE)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 12:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0 + 0.3 * sin(i * 2.0)) * (9.0 + 4.0 * (i * 7 % 5))
		var head: MeshInstance3D = _paint.put(deep, "head-%d" % (i % 6), way + Vector3.DOWN * 17.2, i * 1.3, Color.WHITE, "reef")
		if head:
			head.scale = Vector3.ONE * (1.1 + 0.25 * (i % 3))
	var things := _holder("things", world)
	for file: String in ["piano", "chair", "chair", "lifeboat"]:
		_paint.put(things, file, Vector3.ZERO, 0.0, Color("e2412f"), "ship")
	var bed: RefCounted = _course.gadget("sea_bed.gd").new()
	bed.start(deep, _paint, _course.gadget("reef_look.gd"), 5)
	bed.school(0, 26, Vector3(2, 12, 2), Vector2(9, 9), 0.25, 1.4)
	bed.school(2, 20, Vector3(-3, 3, -2), Vector2(13, 11), -0.2, 1.4)


func _begin_rock() -> void:
	_length = 11.6 if _ship else 0.0
	if _ship == null:
		return
	_paint_set(_ship, "process_mode", Node.PROCESS_MODE_DISABLED)
	for rock: Node3D in _ship._rocks:
		_paint_set(rock, "visible", false)
	_paint_set(_ship._world, "rotation", _ship._world.rotation)
	_paint_set(_air, "sky_rotation", _air.sky_rotation)
	_props.rock.visible = true
	var world: Node3D = _ship._world
	Water.add("ride", func(point: Vector3) -> bool: return is_instance_valid(world) and world.to_local(point).y < 0.0)


func _run_rock(time: float) -> void:
	# How far she still has to go. She stops very suddenly.
	var left := maxf(0.0, HIT - time) * SPEED
	var since := time - HIT
	var world: Node3D = _ship._world
	var roll: float = 0.03 * sin(time * 0.9) * smoothstep(HIT, HIT - 1.0, time)
	var tip := 0.0
	if since > 0.0:
		tip = deg_to_rad(-3.5) * sin(minf(since * 5.0, PI)) + deg_to_rad(5.5) * smoothstep(0.3, 5.0, since)
		roll += deg_to_rad(4.0) * smoothstep(0.0, 3.0, since) + 0.02 * sin(since * 30.0) * exp(-since * 3.0)
	world.rotation = Vector3(tip, 0, roll)
	_air.sky_rotation = world.rotation
	var look := _gadget("look")
	if look and look.get("_water"):
		look._water.set_shader_parameter("run", fposmod((HIT - time if since < 0.0 else 0.0) * -SPEED + 600.0, 1024.0))
	_ship._sea.set_shader_parameter("along", (HIT - time if since < 0.0 else 0.0) * -SPEED + 600.0)
	# From the frame of the sea to that of the ship.
	var sea := world.global_transform * Transform3D(Basis.IDENTITY, world.global_position).affine_inverse()
	_props.rock.position = ROCK - world.global_position + Vector3(0, 0, -left)
	if _once("crash", since > 0.0):
		_shake = 0.55
		_course.cannon_fired.emit(_camera.global_position + Vector3(0, 0, -12))
		for each: String in ["gash", "splinters", "surf", "gush"]:
			_props[each].visible = true
		_props.splinters.restart()
		_props.surf.restart()
	_props.gush.emitting = time > POUR - 0.3 and time < UNDER + 1.0
	if since < 0.0 or time < UNDER:
		if time < 2.3:
			_pan(time, [[0.0, Vector3(-1.2, 4.6, -95), Vector3(1.0, 0.6, -122), 66.0], [2.3, Vector3(-0.8, 3.6, -98), Vector3(2.5, 2.5, -124), 60.0]])
		else:
			var move := smoothstep(2.3, UNDER, time)
			var eye := Vector3(31, 1.5, -93).lerp(Vector3(21, -3.4, -97), move)
			_see(sea * eye, sea * Vector3(6, -0.5, -118).lerp(Vector3(7, -5.5, -113), move), 58.0, sea.basis.y)
	var middle := Vector3.ZERO
	var counted := 0
	for i in _balls.size():
		var out := (time - POUR - 0.13 * i) / 1.0
		var fell := _hole.origin + _hole.basis.z * 5.5 + _hole.basis.x * (0.5 * sin(i * 2.4))
		fell = sea * Vector3((sea.affine_inverse() * fell).x, -7.5, (sea.affine_inverse() * fell).z)
		var down := (time - POUR - 0.13 * i - 1.0) / 4.0
		_balls[i].scale = Vector3.ONE * 1.6
		_balls[i].visible = out > 0.0 and down < 1.02
		if down <= 0.0:
			_balls[i].global_position = _hole.origin.lerp(fell, maxf(0.0, out)) + Vector3.UP * (1.6 * sin(clampf(out, 0.0, 1.0) * PI))
		else:
			var part := minf(1.0, 0.75 * down + 0.25 * down * down)
			var start := sea.affine_inverse() * fell
			var at := start.lerp(MOUTH + Vector3.DOWN, part)
			var spread := sin(part * PI)
			at += Vector3(cos(i * 2.4 + down * 3.0), 0, sin(i * 2.4 + down * 3.0)) * spread * 1.6
			_balls[i].global_position = sea * at
			if _once("plop%d" % i, true):
				_course.whoosh.emit(_camera.global_position + Vector3(0, -8, 0))
		_trail(i, down > 0.0 and down < 1.0)
		if i < 4:
			middle += sea.affine_inverse() * _balls[i].global_position
			counted += 1
	if time < UNDER:
		return
	for each: String in ["deep", "things"]:
		_props[each].visible = true
	_tint(Color("1d86ac").lerp(Color("0f5f8e"), smoothstep(UNDER, _length, time)), 42.0)
	var gone := time - UNDER
	middle = middle / maxf(1.0, counted) if counted else Vector3(12, -10, -112).lerp(MOUTH, minf(1.0, gone / 4.0))
	# Up at the hull first, and then over them to look where they are going.
	var over := smoothstep(0.5, 3.4, gone)
	var eye := middle + Vector3(6.4, -3.0, 5.2).lerp(Vector3(2.8, 5.8, 4.8), over)
	eye.y = minf(eye.y, -9.0)
	_see(sea * eye, sea * middle.lerp(MOUTH, over * 0.35), 62.0, sea.basis.y)
	var sunk := [[Vector3(3, -11, -122), Vector3(0.5, 0.2, 0.3), 3.6], [Vector3(20, -9, -118), Vector3(0.9, 0.6, 0.2), 2.6], [Vector3(6, -8, -108), Vector3(-0.7, 0.9, 0.4), 2.9], [Vector3(-3, -8, -126), Vector3(0.3, 0.1, 0.5), 2.2]]
	for i in _props.things.get_child_count():
		var thing: Node3D = _props.things.get_child(i)
		thing.position = sunk[i][0] - world.global_position + Vector3.DOWN * float(sunk[i][2]) * (time - HIT - 1.2)
		thing.rotation = sunk[i][1] * (time * 0.8 + i)
	_cover(_length - 1.35, _length - 0.25, Color("2b93b0"))


# --- 2: the airlock ---------------------------------------------------------------------

const FIRE := 3.2

var _muzzle := Vector3.ZERO
var _lane: Curve3D


func _make_torpedo() -> void:
	var lid := _holder("lid")
	lid.global_position = _cup
	_paint.put(lid, "lid")
	var wheel: MeshInstance3D = _paint.put(lid, "wheel")
	if wheel:
		_props["wheel"] = wheel
	var post := _holder("post")
	post.global_position = _cup - _side * 1.5 + _on * 0.7
	_paint.put(post, "post")
	for lamp: Array in [["red", 1.97, LAMP_RED], ["green", 1.55, LAMP_GREEN]]:
		var made := Build.mesh(post, Build.sphere_mesh(0.165, 16), Vector3(0, lamp[1], 0.17), Build.material(lamp[2], 1.4))
		made.scale.z = 0.5
		_props[lamp[0]] = made
		Build.mesh(post, Build.sphere_mesh(0.16, 16), Vector3(0, lamp[1], 0.16), Build.material(Color(lamp[2]).darkened(0.75))).scale.z = 0.5
	_muzzle = _cup + _on * 13.0 + _side * 1.0 + Vector3.DOWN * 3.2
	var nozzle := _holder("nozzle")
	_paint.put(nozzle, "nozzle")
	nozzle.look_at_from_position(_muzzle, _muzzle + _on)
	_props["blast"] = _spray(nozzle, Vector3(0, 0, -0.3), 110, {"life": 1.6, "burst": 0.75, "speed": 13.0, "size": 0.34, "spread": 20.0, "way": Vector3.FORWARD, "drag": 7.0, "world": true, "wide": 0.45})
	# Something to fly over on the way.
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var reef := _holder("reef")
	reef.global_position = Vector3(_muzzle.x, _sand_under(_muzzle), _muzzle.z)
	for i in 30:
		var out := 30.0 + 2.4 * i
		var across := (1.0 if i % 2 else -1.0) * dice.randf_range(3.5, 24.0) + 16.0
		var head: MeshInstance3D = _paint.put(reef, "head-%d" % dice.randi_range(0, 5), _on * out + _side * across, dice.randf() * TAU, Color.WHITE, "reef")
		if head:
			head.scale = Vector3.ONE * dice.randf_range(0.7, 1.5)
			head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane = _line([_muzzle, _muzzle + _on * 9.0 + Vector3.UP * 0.6, _muzzle + _on * 20.0 + _side * 6.0 + Vector3.UP * 4.0, _muzzle + _on * 34.0 + _side * 15.0 + Vector3.UP * 5.5, _muzzle + _on * 52.0 + _side * 17.0 + Vector3.UP * 4.0])


## How high the sand is there.
func _sand_under(at: Vector3) -> float:
	var look := _gadget("look")
	return float(look._settings.get("bed", at.y - 5.0)) if look else at.y - 5.0


func _begin_torpedo() -> void:
	_length = 8.6
	for each: String in ["lid", "post", "wheel"]:
		if _props.has(each):
			_props[each].visible = true


func _run_torpedo(time: float) -> void:
	_lift_flag()
	var shut := smoothstep(0.75, 1.35, time)
	_props.lid.global_position = _cup + _side * 1.9 * (1.0 - shut) + Vector3.UP * (0.05 + 0.25 * sin(shut * PI))
	if _props.has("wheel"):
		_props.wheel.rotation.y = 9.0 * smoothstep(1.35, 2.3, time)
	_props.post.scale.y = maxf(0.02, smoothstep(0.1, 0.55, time))
	_props.red.visible = time < 2.35 and fposmod(time, 0.4) < 0.26
	_props.green.visible = time >= 2.35
	if _once("shut", shut >= 1.0):
		_shake = 0.05
		_course.whoosh.emit(_cup)
	if time < FIRE - 0.35:
		_pan(time, [[0.0, _cup - _on * 4.6 + _side * 2.6 + Vector3.UP * 2.9, _cup + Vector3.UP * 0.7, 58.0], [FIRE - 0.35, _cup - _on * 3.4 + _side * 1.2 + Vector3.UP * 2.1, _cup + Vector3.UP * 0.75 - _side * 0.4, 52.0]])
		return
	_props.nozzle.visible = true
	_props.blast.visible = true
	_props.reef.visible = true
	var middle := 0.0
	for i in _balls.size():
		var gone := time - FIRE - 0.26 * i
		var part := clampf(gone / 4.6, 0.0, 1.0)
		# Out like a shot, and then the water takes hold of it.
		part = 1.0 - pow(1.0 - part, 1.7)
		var at := _on_line(_lane, part)
		var wind := gone * 5.0 + i * 1.7
		_balls[i].visible = gone > 0.0
		_balls[i].global_position = at * (Vector3(cos(wind), sin(wind), 0) * 0.55 * smoothstep(0.1, 0.8, gone))
		_trail(i, gone > 0.0)
		if i < 3:
			middle = maxf(middle, 0.0) + part / mini(3, _balls.size())
		if _once("bang%d" % i, gone > 0.0):
			_shake = 0.22
			_props.blast.restart()
			_course.cannon_fired.emit(_camera.global_position - _camera.global_basis.z * 14.0)
	if _balls.is_empty():
		middle = 1.0 - pow(1.0 - clampf((time - FIRE) / 4.6, 0.0, 1.0), 1.7)
	var chase := smoothstep(FIRE + 0.5, FIRE + 1.9, time)
	var here := _on_line(_lane, middle)
	var side_on := _muzzle + _on * 5.5 + _side * 7.5 + Vector3.UP * 1.4
	var behind := here.origin - here.basis * Vector3(1.6, -1.7, -6.5)
	_see(side_on.lerp(behind, chase), (_muzzle + _on * 1.5).lerp(here * Vector3(0, 0.2, -5), chase), lerpf(56.0, 70.0, chase))
	_blink(FIRE - 0.35, Color("3aa2bd"), 0.3)
	if time > _length - 1.5:
		_cover(_length - 1.35, _length - 0.25, Color("2b9cb8"))


# --- 3: the manta ray ---------------------------------------------------------------------

const SCOOP := 2.5

var _flight: Curve3D
var _beat: ShaderMaterial


func _make_manta() -> void:
	_beat = _paint.special(MANTA)
	var ray := _holder("manta")
	var shown: MeshInstance3D = _paint.put(ray, "manta")
	if shown:
		shown.material_override = _beat
		shown.extra_cull_margin = 3.0
	# In over the camera, across the green and off the edge of the shelf.
	_flight = _line([_cup + Vector3(-30, 14, -30), _cup + Vector3(-14, 6.0, -15), _cup + Vector3(0, 0.75, 0), _cup + Vector3(9, 3.2, 12), _cup + Vector3(8, 4.5, 27),
		_cup + Vector3(-6, 0, 44), _cup + Vector3(-20, -14, 52), _cup + Vector3(-34, -30, 56)])
	_props["dust"] = _spray(self, _cup + Vector3.UP * 0.3, 60, {"life": 1.8, "burst": 0.85, "speed": 5.0, "size": 0.2, "spread": 80.0, "wide": 1.4, "drag": 2.5})


func _begin_manta() -> void:
	_length = 9.4
	_props.manta.visible = true


func _run_manta(time: float) -> void:
	_lift_flag()
	_hop_out()
	var over := _flight.get_closest_offset(_cup + Vector3.UP * 0.75) / _flight.get_baked_length()
	var part := over * clampf(time / SCOOP, 0.0, 1.0)
	if time > SCOOP:
		var gone := (time - SCOOP) / (_length - SCOOP)
		part = over + (1.0 - over) * (0.75 * gone + 0.25 * gone * gone)
	var ray := _on_line(_flight, part, 1.3)
	_props.manta.global_transform = ray
	_beat.set_shader_parameter("beat", time * 3.4)
	if _once("scoop", time > SCOOP - 0.1):
		_props.dust.visible = true
		_props.dust.restart()
		_course.whoosh.emit(_cup)
	for i in _balls.size():
		var on := smoothstep(SCOOP - 0.25 + 0.02 * i, SCOOP + 0.25 + 0.02 * i, time)
		var seat: Vector3 = ray * (SEATS[i] * 1.15 + Vector3(0, 0.62 + Ball.RADIUS, -0.35))
		_balls[i].global_position = _balls[i].global_position.lerp(seat, on) + Vector3.UP * sin(on * PI) * 0.9
		_trail(i, time > SCOOP)
	var wait := _cup + Vector3(3.6, 1.7, 6.2)
	if time < SCOOP + 0.25:
		var keys := [[0.0, wait, _cup + Vector3.UP * 1.3, 66.0], [SCOOP, wait + Vector3(0.8, 0.2, 0.4), _cup + Vector3(-0.5, 1.7, 0), 68.0]]
		_pan(time, keys)
		_look_too(ray.origin, 0.45 * smoothstep(0.4, 1.2, time) * smoothstep(SCOOP, SCOOP - 0.6, time))
		return
	var chase := smoothstep(SCOOP + 0.25, SCOOP + 1.7, time)
	var level := Basis.looking_at((-ray.basis.z).slide(Vector3.UP).normalized())
	var behind := ray.origin + level * Vector3(3.4, 4.6, 9.6)
	_see(wait.lerp(behind, chase), (ray.origin).lerp(ray * Vector3(0, 0, -4), chase), lerpf(68.0, 62.0, chase))
	_tint(Color("0f5f8a").lerp(Color("1e2a86"), smoothstep(SCOOP + 2.4, _length - 0.6, time)), lerpf(44.0, 30.0, smoothstep(SCOOP + 2.4, _length, time)))
	_cover(_length - 1.4, _length - 0.25, Color("4a55c4"))


## Turns the camera some of the way towards something else.
func _look_too(at: Vector3, much: float) -> void:
	_camera.global_basis = _camera.global_basis.slerp(Basis.looking_at(at - _camera.global_position), much)


# --- 4: the taxi --------------------------------------------------------------------------

const COME := 1.9
const HIGH := 5.6

var _each := 1.2
var _route: Curve3D


func _make_taxi() -> void:
	var taxi := _holder("taxi")
	_paint.put(taxi, "taxi")
	var fan: MeshInstance3D = _paint.put(taxi, "propeller", Vector3(0, 0, 2.95))
	if fan:
		_props["fan"] = fan
	_props["cable"] = Build.mesh(self, Build.cylinder_mesh(0.035, 1.0), Vector3.ZERO, _paint.look("plain", Color("30363e")))
	var claw := _holder("claw")
	_paint.put(claw, "claw")
	for k in 3:
		var joint := Node3D.new()
		joint.rotation.y = TAU * k / 3.0
		claw.add_child(joint)
		_paint.put(joint, "finger", Vector3(0.32, -0.42, 0))
	_props["wash"] = _spray(taxi, Vector3(0, 0, 3.4), 60, {"life": 1.6, "speed": 3.0, "size": 0.17, "spread": 14.0, "way": Vector3.BACK, "world": true, "wide": 0.35})
	_route = _line([_cup + Vector3.UP * HIGH, _cup + Vector3(5, HIGH + 0.4, -6), _cup + Vector3(17, HIGH - 1.5, -10), _cup + Vector3(33, -2.0, -8), _cup + Vector3(52, -9.0, -2)])


func _begin_taxi() -> void:
	# Nobody drifts in front of the picture.
	var field := _gadget("jellies")
	if field:
		for jelly: Node3D in field._jellies:
			if jelly.global_position.distance_to(_cup) < 14.0:
				_paint_set(jelly, "visible", false)
	_each = clampf(5.6 / maxf(1.0, _balls.size()), 0.72, 1.7)
	_length = COME + _each * _balls.size() + 2.3 + 4.2
	for each: String in ["taxi", "fan", "cable", "claw", "wash"]:
		if _props.has(each):
			_props[each].visible = true


func _run_taxi(time: float) -> void:
	_lift_flag()
	var hover := _cup + Vector3.UP * (HIGH + 0.12 * sin(time * 2.0))
	var come := 1.0 - pow(1.0 - clampf(time / COME, 0.0, 1.0), 3.0)
	var body := Transform3D(Basis(Vector3.UP, lerpf(0.9, 0.35, come)), (_cup + Vector3(-19, 13, 16)).lerp(hover, come))
	var last := _balls.size() - 1
	# When it goes for the last one, when that slips out, and when it is off.
	var slips := COME + _each * maxf(0.0, last) + _each * 0.72
	var again := slips + 0.95
	var off := again + 1.6
	var where := _cup
	var fallen := _cup + (Vector3(1.0, 0, 0.55)) * 1.25 + Vector3.UP * Ball.RADIUS
	var reach := 0.0
	var open := 0.9
	var held := -1
	if time > COME and time < slips and last >= 0:
		var i := mini(last, int((time - COME) / _each))
		var part := (time - COME) / _each - i
		reach = smoothstep(0.0, 0.42, part) * smoothstep(1.0, 0.55, part)
		open = 0.9 * smoothstep(0.52, 0.42, part)
		if part > 0.47:
			held = i
			open = 0.12
		if _once("grab%d" % i, part > 0.47):
			_course.whoosh.emit(_cup)
	elif time >= slips and time < off:
		var part := (time - again) / 1.5
		reach = smoothstep(0.0, 0.4, part) * smoothstep(1.0, 0.55, part) if part > 0.0 else smoothstep(slips + 0.7, slips, time) * 0.5
		open = 0.9 if part < 0.42 else 0.12
		if part > 0.45:
			held = last
		where = _cup.lerp(fallen, smoothstep(slips + 0.2, again, time))
		# It has a good look at what it has done.
		body.basis = body.basis * Basis(Vector3.RIGHT, -0.35 * smoothstep(slips + 0.15, slips + 0.5, time) * smoothstep(again + 0.5, again, time))
	body.origin += where - _cup
	if time >= off:
		var gone := (time - off) / (_length - off)
		var along := _on_line(_route, 0.12 * gone + 0.88 * gone * gone, 1.0)
		var turned := smoothstep(0.0, 0.28, gone)
		body = Transform3D(body.basis.slerp(along.basis, turned), along.origin + (fallen - _cup).slide(Vector3.UP) * (1.0 - turned))
	_props.taxi.global_transform = body
	if _props.has("fan"):
		_props.fan.rotation.z = time * 9.0
	_props.wash.emitting = time < COME or time > off
	var top := body * Vector3(0, -1.5, 0.1)
	var low := where + Vector3.UP * (0.72 if where != _cup or time > slips else 0.35)
	var hand := top.lerp(low, reach) + Vector3.DOWN * 0.05
	_props.claw.global_position = hand
	_props.claw.rotation.y = 0.3 * sin(time * 1.4)
	for k in range(1, _props.claw.get_child_count()):
		_props.claw.get_child(k).get_child(0).rotation.z = open * 0.75
	var rope := top - hand
	_props.cable.global_position = (top + hand) / 2.0
	_props.cable.scale = Vector3(1, maxf(0.05, rope.length()), 1)
	for i in _balls.size():
		var got := COME + _each * (i + 1)
		_balls[i].visible = i == held or (i == last and time > slips and time < again + 1.45)
		if i == held:
			_balls[i].global_position = hand + Vector3.DOWN * 0.86
			_balls[i].visible = time < (got if i < last else again + 1.45)
		elif i == last and time > slips:
			var fell := time - slips
			var from := top.lerp(_cup + Vector3.UP * 0.35, 0.5) + Vector3.DOWN * 0.86
			# Down like anything in water, with two small bounces.
			var high := maxf(0.0, from.y - fallen.y - 4.2 * fell * fell)
			if fell > 0.62:
				high = absf(sin((fell - 0.62) * 9.0)) * 0.5 * exp(-(fell - 0.62) * 5.0)
			_balls[i].global_position = Vector3(lerpf(from.x, fallen.x, minf(1.0, fell / 0.95)), fallen.y + high, lerpf(from.z, fallen.z, minf(1.0, fell / 0.95)))
			if _once("oops", fell > 0.62):
				_course.whoosh.emit(fallen)
		_trail(i, i == last and time > slips and time < again)
	var wait := _cup + Vector3(-5.6, 2.6, 7.4)
	if time < off:
		_pan(time, [[0.0, wait, _cup + Vector3.UP * 2.6, 64.0], [slips, wait + Vector3(1.2, -0.4, -0.6), _cup + Vector3.UP * 2.4, 62.0], [off, wait + Vector3(1.8, -0.4, -1.0), _cup + Vector3.UP * 2.7, 62.0]])
		return
	var gone := time - off
	var chase := smoothstep(0.4, 2.0, gone)
	var last_eye := wait + Vector3(1.8, -0.4, -1.0)
	_see(last_eye.lerp(body.origin + Vector3(-9.0, 2.6, 3.2), chase), (_cup + Vector3.UP * 2.7).lerp(body.origin, smoothstep(0.0, 1.0, gone)), 62.0)
	_tint(Color("1e2a86").lerp(Color("155a8c"), smoothstep(1.2, 3.6, gone)), lerpf(44.0, 38.0, smoothstep(1.2, 3.6, gone)))
	_cover(_length - 1.4, _length - 0.25, Color("2a6fa8"))


# --- 5: the escape pod -----------------------------------------------------------------------

const LAND := 1.7
const SHUT := 3.3
const DROP := 3.7
const SINK := 4.8
## Far below everything, where it is dark.
const PIT := Vector3(0, -420, 0)

var _glass: MeshInstance3D


func _make_pod() -> void:
	var pod := _holder("pod")
	_paint.put(pod, "pod")
	var dome := SphereMesh.new()
	dome.radius = 1.38
	dome.height = 1.52
	dome.is_hemisphere = true
	_glass = Build.mesh(pod, dome, Vector3.UP * 1.1, Build.material(Color(0.8, 0.97, 1.0, 0.16)))
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lamp: Array in [["red", LAMP_RED], ["green", LAMP_GREEN]]:
		_props[lamp[0]] = Build.mesh(pod, Build.sphere_mesh(0.2, 14), Vector3.UP * 2.95, Build.material(lamp[1], 1.6))
	var light := OmniLight3D.new()
	light.light_color = Color("ffe2a8")
	light.light_energy = 2.2
	light.omni_range = 9.0
	light.position = Vector3(0, 2.0, 0)
	pod.add_child(light)
	_props["light"] = light
	_props["chain"] = Build.mesh(self, Build.cylinder_mesh(0.05, 1.0), Vector3.ZERO, _paint.look("plain", Color("30363e")))
	var ring := _holder("ring")
	ring.global_position = _cup
	_paint.put(ring, "ring")
	_props["pit"] = Build.mesh(ring, Build.cylinder_mesh(1.55, 0.02), Vector3.UP * 0.025, _paint.special("shader_type spatial;\nrender_mode unshaded, fog_disabled;\nvoid fragment() { ALBEDO = vec3(0.005, 0.02, 0.04); }"))
	_props["fizz"] = _spray(pod, Vector3.UP * 0.2, 90, {"life": 2.2, "speed": 2.4, "size": 0.24, "wide": 1.2, "world": true, "spread": 25.0, "pull": 2.5})
	# The side of the trench that it goes down, and what grows there.
	var deep := _holder("deep")
	deep.global_position = PIT
	var trench: GDScript = _course.gadget("trench_look.gd")
	var rock: ShaderMaterial = _paint.special(trench.CLIFF, {"bottom": PIT.y - 400.0, "base": Color(1.1, 1.2, 1.35)})
	for i in 3:
		var wall: MeshInstance3D = _paint.put(deep, "cliff-face", Vector3(0, -34.0 * i + 6.0, 0))
		if wall:
			wall.material_override = rock
			wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for kind in 4:
		var places: Array[Transform3D] = []
		for i in 9:
			var turn := sin(i * 5.3 + kind * 2.1)
			places.append(Transform3D(Basis(Vector3.RIGHT, 0.9).scaled(Vector3.ONE * (1.0 + 0.5 * absf(turn))), Vector3(turn * 11.0, -7.0 - 7.6 * i - 1.9 * kind, -7.6 - 0.9 * absf(sin(i * 3.0 + kind)))))
		_paint.many(deep, _paint.model("plant-%d" % kind, Color.WHITE, "trench"), places, _paint.special(trench.PLANT, {"base": trench.GLOWS[kind]}), false)
	# Somebody else's flag, a long way off.
	var lure := _holder("lure", deep)
	_paint.put(lure, "flag", Vector3.ZERO, 0.0, Color.WHITE, "trench")


func _begin_pod() -> void:
	_length = 10.6
	for each: String in ["pod", "red", "chain", "ring"]:
		_props[each].visible = true
	Water.add("ride", func(point: Vector3) -> bool: return point.y < PIT.y + 60.0)


func _run_pod(time: float) -> void:
	_lift_flag()
	var pod: Node3D = _props.pod
	var down := smoothstep(0.2, LAND, time)
	var low := _cup + Vector3.UP * 0.42
	pod.global_position = low + Vector3.UP * 8.0 * (1.0 - down)
	pod.rotation = Vector3(0, 0.5 - 0.5 * down, 0.05 * sin(time * 3.0) * (1.0 - down))
	_props.ring.scale = Vector3.ONE * maxf(0.01, smoothstep(0.1, 0.8, time))
	_props.red.visible = time < SHUT
	_props.green.visible = time >= SHUT
	_props.chain.visible = time < SHUT
	_props.chain.global_position = pod.global_position + Vector3.UP * 8.1
	_props.chain.scale.y = 10.0
	if _once("thud", time > LAND):
		_shake = 0.12
		_course.cannon_fired.emit(_cup + Vector3.DOWN * 25.0)
	_props.pit.visible = time > SHUT
	var hole := smoothstep(SHUT, DROP, time)
	_props.pit.scale = Vector3(hole, 1, hole)
	if time > DROP and time < SINK:
		pod.global_position = low + Vector3.DOWN * 9.0 * pow(time - DROP, 2.0)
	if _once("off", time > DROP):
		_course.whoosh.emit(_cup)
	if time >= SINK:
		# Down past the rock, slower and slower, and then the lights go.
		var part := (time - SINK) / (_length - SINK)
		pod.global_position = PIT + Vector3(0, 2.0 - 62.0 * (0.7 * part + 0.3 * part * part), 0)
		pod.rotation = Vector3(0.07 * sin(time * 1.3), 0.5 * part, 0.08 * sin(time * 1.7 + 1.0))
		_props.deep.visible = true
		_props.light.visible = true
		_props.fizz.visible = true
		_props.fizz.emitting = true
		_props.lure.visible = true
		_props.lure.position = Vector3(-9.0 + 2.0 * part, -46.0 + 0.6 * sin(time), -1.0)
		_paint_set(_air, "ambient_light_energy", lerpf(0.5, 0.16, part))
		_paint_set(_sun, "light_energy", lerpf(0.35, 0.05, part))
		_tint(Color("0d4a78").lerp(Color("030a1c"), smoothstep(0.0, 0.7, part)), 34.0)
		var eye := pod.global_position + Vector3(3.2, 3.6, 8.6).lerp(Vector3(1.2, 6.0, 8.0), part)
		_see(eye, pod.global_position + Vector3(0, 1.0 - 1.6 * part, 0), 58.0)
	else:
		_pan(time, [[0.0, _cup + Vector3(-1.0, 3.0, 7.0), _cup + Vector3.UP * 2.6, 66.0], [LAND, _cup + Vector3(-1.4, 2.6, 5.6), _cup + Vector3.UP * 1.7, 58.0], [SINK, _cup + Vector3(-1.0, 3.2, 4.6), _cup + Vector3.UP * 0.6, 56.0]])
	for i in _balls.size():
		var part := clampf((time - LAND - 0.15 - 0.1 * i) / 0.55, 0.0, 1.0)
		var seat := SEATS[i] * 0.95 + Vector3.UP * (0.34 + Ball.RADIUS + 0.30 * smoothstep(0.35, 0.8, SEATS[i].length() * 0.95 - 0.1))
		_balls[i].visible = part > 0.0
		_balls[i].global_position = pod.global_transform * (Vector3(0, 0.2, 0).lerp(seat, part) + Vector3.UP * (sin(part * PI) * 0.8 + 0.03 * absf(sin(time * 6.0 + i)) * float(time > DROP)))
	_blink(SINK, Color("0d4a78"), 0.4)
	if time > SINK + 1.0:
		_cover(_length - 1.5, _length - 0.25, Color("04091a"))


# --- 6: the whale ------------------------------------------------------------------------------

const WAKE := 1.0
const RISE := 2.4
const SURFACE := 7.0
const SNEEZE := 9.7
## Up in the sun, where the hole isn't in the picture.
const SKY := Vector3(0, 700, 0)
const BOAT := Vector3(-12.2, 0.8, 3.8)

var _back: Node3D
var _nose := Vector3.ZERO
var _order: Array[int] = []


func _make_whale() -> void:
	var whale := _gadget("whale")
	if whale == null:
		return
	_back = whale._back
	_nose = Vector3(whale._cup.x, whale._height(whale._cup), whale._cup.y)
	var skin: ShaderMaterial = _paint.special(_course.gadget("trench_look.gd").SKIN, {"own": Vector3(0.30, 0.32, 0.36)})
	for side: Array in [["left", -6.18], ["right", 6.18]]:
		var eye: MeshInstance3D = _paint.put(_back, "whale-eye-" + side[0], Vector3(side[1], -4.8, -17.5), 0.0, Color.WHITE, "trench")
		if eye:
			eye.material_override = skin
			_props["eye-" + side[0]] = eye
	_props["wake"] = _spray(_back, Vector3(0, -7, 4), 120, {"life": 3.0, "speed": 3.0, "size": 0.5, "wide": 9.0, "world": true, "spread": 60.0, "pull": 3.0})
	_props["sneeze"] = _spray(_back, _nose + Vector3.UP * 0.3, 170, {"life": 1.9, "burst": 0.6, "speed": 24.0, "size": 0.42, "pull": -13.0, "spread": 15.0, "wide": 0.4, "paint": _paint.look("cloud"), "world": true})
	var sky := _holder("sky")
	sky.global_position = SKY
	var dome := Build.mesh(sky, Build.sphere_mesh(850.0, 32), Vector3.ZERO, _paint.special(DAY))
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look: Node = _course.gadget("ship_look.gd").new()
	# The same sea, but without the foam round a hull that isn't there.
	var sea := Build.mesh(sky, look._round_sheet(), Vector3.ZERO, _paint.special(look.SEA.replace("- 55.0", "+ 5000.0").replace("* 1.3;", "* 0.45;"), {"sun_way": Vector3(0.45, 0.79, 0.42)}))
	sea.custom_aabb = AABB(Vector3(-900, -3, -900), Vector3(1800, 6, 1800))
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surf: ArrayMesh = look._surf_ring()
	var foam: ShaderMaterial = _paint.special(look.SURF)
	look.free()
	# What is left of the ship, with her stern in the air.
	var ship := _holder("ship", sky)
	for file: String in ["house-1", "house-1-top", "house-2", "bridge", "hull"]:
		_paint.put(ship, file, Vector3.ZERO, 0.0, Color.WHITE, "ship")
	_paint.put(ship, "deck")
	for z: float in [-25.5, -37.5]:
		_paint.put(ship, "funnel", Vector3(3.75, 11.0, z), 0.0, Color.WHITE, "ship")
	ship.rotation = Vector3(deg_to_rad(-27.0), deg_to_rad(38.0), 0)
	ship.rotation_order = EULER_ORDER_YXZ
	ship.position = Vector3(20, 12, -58)
	for ring: Array in [[Vector3(-4, 0.5, -4.5), Vector3(6.4, 1, 17)]]:
		var shown := Build.mesh(sky, surf, ring[0], foam)
		shown.rotation.y = deg_to_rad(68.0)
		shown.scale = ring[1]
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_props["surf"] = shown
	var boat := _holder("boat", sky)
	_paint.put(boat, "lifeboat", Vector3.ZERO, 0.0, Color.WHITE, "ship")
	boat.scale = Vector3.ONE * 1.25
	var paper := _holder("paper", sky)
	_paint.put(paper, "paper")
	for i in 5:
		var junk: MeshInstance3D = _paint.put(sky, "plank", Vector3(-20.0 + 9.0 * i, 0.35, 5.0 - 7.0 * absf(sin(i * 2.0))), i * 1.3)
		if junk:
			junk.scale = Vector3.ONE * 1.8


func _begin_whale() -> void:
	_length = 17.5 if _back else 0.0
	if _back == null:
		return
	_paint_set(_gadget("whale"), "process_mode", Node.PROCESS_MODE_DISABLED)
	_paint_set(_back, "transform", _back.transform)
	for each: String in ["eye-left", "eye-right", "wake"]:
		if _props.has(each):
			_props[each].visible = true
	# Fewest shots lands first, and last place gets something to remember it by.
	_order.assign(range(_balls.size()))
	if _scores.size() == _balls.size():
		var places := _scores.map(func(each: Dictionary) -> int: return int(each.get("place", 1)))
		_order.sort_custom(func(a: int, b: int) -> bool: return places[a] < places[b] or (places[a] == places[b] and a < b))
	_props["home"] = _back.global_transform


func _run_whale(time: float) -> void:
	var home: Transform3D = _props.home
	var open := 0.7 * smoothstep(WAKE, WAKE + 0.25, time) - 0.6 * smoothstep(WAKE + 0.5, WAKE + 0.6, time) + 0.9 * smoothstep(WAKE + 0.7, WAKE + 0.95, time)
	for each: String in ["eye-left", "eye-right"]:
		if _props.has(each):
			_props[each].scale = Vector3(1, maxf(0.02, open), 1)
			_props[each].visible = open > 0.03
	if time < SURFACE:
		var gone := maxf(0.0, time - RISE)
		var up := 0.9 * gone * gone + 1.4 * gone
		var nose_up := deg_to_rad(24.0) * smoothstep(0.0, 1.6, gone)
		_back.global_transform = Transform3D(home.basis * Basis(Vector3.RIGHT, nose_up), home.origin - home.basis.z * up * 0.9 + Vector3.UP * up)
		_props.wake.emitting = gone > 0.0
		if _once("wakes", time > RISE - 0.1):
			_shake = 0.18
			_course.cannon_fired.emit(home.origin + Vector3.DOWN * 25.0)
		var light := smoothstep(0.8, 4.4, gone)
		_tint(Color("030a1c").lerp(Color("0f5c94"), smoothstep(0.0, 0.5, light)).lerp(Color("49c4d8"), smoothstep(0.5, 1.0, light)), 38.0)
		_paint_set(_air, "ambient_light_energy", lerpf(0.14, 0.6, light))
		_paint_set(_sun, "light_energy", lerpf(0.12, 0.8, light))
		_paint_set(_sun, "light_color", Color("6f95d8").lerp(Color("fff3d8"), light))
		var eye_at := home * Vector3(-6.2, -4.8, -17.5)
		if time < RISE:
			_pan(time, [[0.0, home * Vector3(-17, -1.5, -24.0), home * Vector3(-4, -3.5, -14.0), 60.0], [RISE, home * Vector3(-13.0, -3.6, -22.5), eye_at, 50.0]])
		else:
			var chase := smoothstep(0.0, 1.8, gone)
			var eye := (home * Vector3(-13.0, -3.6, -22.5)).lerp(_back.global_position + home.basis * Vector3(-29, 3, 5), chase)
			_see(eye, eye_at.lerp(_back.global_transform * Vector3(0, -3, -9), chase), lerpf(50.0, 62.0, chase))
	else:
		_run_surface(time, home)
	_blink(SURFACE, Color("8fe0ea"), 0.7)


func _run_surface(time: float, _home: Transform3D) -> void:
	for each: String in ["sky", "ship", "boat", "surf"]:
		_props[each].visible = true
	_paint_set(_air, "ambient_light_energy", 0.45)
	_paint_set(_air, "ambient_light_color", Color("e9f7ff"))
	_paint_set(_sun, "light_energy", 0.85)
	_paint_set(_sun, "light_color", Color("fff3d8"))
	_paint_set(_sun, "rotation_degrees", Vector3(-52, 47, 0))
	_props.wake.emitting = false
	_props.sneeze.visible = true
	# It comes up, breathes in further and further, and can't hold it any longer.
	var came := smoothstep(SURFACE - 0.2, SURFACE + 1.4, time)
	var breath := smoothstep(SNEEZE - 1.5, SNEEZE - 0.15, time) * smoothstep(SNEEZE + 0.05, SNEEZE - 0.05, time)
	var jolt := smoothstep(SNEEZE - 0.05, SNEEZE + 0.05, time) * exp(-maxf(0.0, time - SNEEZE) * 2.2)
	var pitch := deg_to_rad(5.0 + 9.0 * breath + 2.0 * breath * sin(time * 22.0) - 13.0 * jolt)
	var middle := Vector3(-3, -9.0 + 10.2 * came + 0.8 * breath - 1.5 * jolt + 0.25 * sin(time * 1.1), -4)
	_back.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(68.0)) * Basis(Vector3.RIGHT, pitch), SKY + middle)
	if _once("sneeze", time > SNEEZE):
		_shake = 0.5
		_props.sneeze.restart()
		_course.cannon_fired.emit(_camera.global_position - _camera.global_basis.z * 8.0)
	var boat: Node3D = _props.boat
	var knock := 0.0
	var landed := 0.0
	var spout := _back.global_transform * (_nose + Vector3.UP * 0.2)
	for i in _order.size():
		var leaves := SNEEZE + 0.04 * i
		var lands := SNEEZE + 1.7 + 0.34 * i
		if time > lands:
			knock += exp(-(time - lands) * 3.0) * sin((time - lands) * 11.0)
			if _once("land%d" % i, true):
				_course.whoosh.emit(boat.global_position)
		landed = maxf(landed, lands)
		var ball := _balls[_order[i]]
		var part := clampf((time - leaves) / (lands - leaves), 0.0, 1.0)
		ball.visible = part > 0.0
		if part >= 1.0:
			ball.global_position = boat.global_transform * _bench(i)
		elif part > 0.0:
			if not _said.has("from%d" % i):
				_said["from%d" % i] = spout
			var from: Vector3 = _said["from%d" % i]
			ball.global_position = from.lerp(boat.global_transform * _bench(i), part) + Vector3.UP * sin(part * PI) * (11.0 + 1.6 * i)
		_balls[_order[i]].scale = Vector3.ONE * 1.6
		_trail(_order[i], false)
	boat.position = BOAT + Vector3.UP * (0.18 * sin(time * 1.4) - 0.14 * knock)
	boat.rotation = Vector3(0.05 * sin(time * 1.1), 0.75, 0.07 * sin(time * 1.6) + 0.12 * knock)
	# Whoever was last, for turning up.
	var paper: Node3D = _props.paper
	if _order.size() > 1:
		landed += 0.5
		var drift := clampf((time - landed) / 2.2, 0.0, 1.0)
		paper.visible = drift > 0.0
		var lands_at := boat.global_transform * (_bench(_order.size() - 1) + Vector3(0, 0.62, 0))
		paper.global_position = lands_at + Vector3(sin(drift * 9.0) * 1.3 * (1.0 - drift), 7.0 * (1.0 - drift), 0)
		paper.global_basis = Basis.looking_at(-(_camera.global_position - paper.global_position).slide(Vector3.UP), Vector3.UP) * Basis(Vector3.BACK, 0.5 * sin(drift * 9.0) * (1.0 - drift)) * Basis(Vector3.RIGHT, -0.2)
	var at := SKY
	if time < SNEEZE + 0.7:
		_pan(time, [[SURFACE, at + Vector3(-24, 3.2, 19), at + Vector3(-7, 2.5, -4), 58.0], [SNEEZE, at + Vector3(-23, 3.6, 16), at + Vector3(-9, 3.0, -3), 54.0], [SNEEZE + 0.7, at + Vector3(-23, 3.8, 16), at + Vector3(-10, 6.0, -2), 60.0]])
	else:
		_pan(time, [[SNEEZE + 0.7, at + Vector3(-23, 3.8, 16), at + Vector3(-10, 6.0, -2), 60.0], [SNEEZE + 2.2, at + Vector3(-18.9, 3.6, 11.0), at + BOAT + Vector3.UP * 0.6, 50.0], [_length - 2.2, at + Vector3(-18.0, 3.3, 10.2), at + BOAT + Vector3.UP * 0.8, 48.0], [_length, at + Vector3(-25, 5.0, 17.0), at + Vector3(-6, 5.0, -6), 58.0]])


## Where the balls sit in the lifeboat, which is on the way in or already there.
func _bench(i: int) -> Vector3:
	return Vector3((-0.45 if i % 2 == 0 else 0.45) * (1.0 if i < 6 else 0.6), -0.14, -1.5 + 1.0 * (i / 2))
