class_name Isle
extends SubViewport
## The toy island behind the menus, with every world on it. It is a picture of its own,
## apart from the course, so nothing here can touch a ball that is being played.
## The models come from tools/menu.

const GREEN := 2.5
const TEE := Vector3(0, 2.92, 21.3)
const FLAGS: Array[Vector2] = [
	Vector2(-12, 15.8), Vector2(-7.4, 13.5), Vector2(-2.6, 12.5), Vector2(2.2, 12.7), Vector2(6.9, 13.9), Vector2(11.4, 17.3)]
const QUIT := 5
const STAND := Vector3(21, 2.5, 13.5)
const FIRST := Vector3(-8.5, 2.45, 4.2)
const VOLCANO := Vector3(-14, 16, -15)
const GOLD := Color("f0b429")
const CORAL := Color("e4513b")
const NIGHT := Color("38255c")
const PUTT := 0.5
const PUFFS := 45.0
## Where the camera stands and looks, how wide it sees, and how far the picture slides
## left to leave room for a panel on the right.
const VIEWS := {
	"splash": [Vector3(0, 20, 66), Vector3(-9, 11.5, -6), 38.0, 0.0],
	"menu": [Vector3(0.4, 8.6, 39), Vector3(0.4, 5.6, 13), 40.0, 0.0],
	"who": [Vector3(-8.5, 6.6, 20), Vector3(-9, 5.6, 0), 44.0, 0.0],
	"where": [Vector3(-8.5, 7.4, 20), Vector3(-10, 8.6, 0), 44.0, 0.0],
	"finish": [Vector3(-5, 6.4, 19.5), Vector3(-8.5, 7.4, 2), 44.0, 0.17],
	"results": [Vector3(34, 9, 27), Vector3(44, 7.5, 2), 42.0, 0.0],
	"online": [Vector3(4, 26, 6), Vector3(4, 34.5, -26), 42.0, 0.0],
	"ball": [Vector3(17.6, 5.4, 22.4), Vector3(21, 3.7, 13.5), 40.0, 0.21],
	"settings": [Vector3(-19.4, 10.8, 18.6), Vector3(-24.2, 8.3, 5), 42.0, 0.21],
}
const SKY := """
shader_type sky;
uniform float night = 0.0;
float dice(vec3 q) { return fract(sin(dot(q, vec3(12.9, 78.2, 37.7))) * 43758.5); }
void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 day = mix(vec3(1.0, 0.86, 0.66), vec3(0.42, 0.78, 0.86), smoothstep(0.0, 0.22, y));
	day = mix(day, vec3(0.13, 0.47, 0.72), smoothstep(0.15, 0.8, y));
	vec3 q = EYEDIR * 110.0;
	float star = step(0.9965, dice(floor(q))) * smoothstep(0.75, 0.0, length(fract(q) - 0.5));
	vec3 dark = mix(vec3(0.20, 0.11, 0.33), vec3(0.05, 0.06, 0.17), smoothstep(-0.2, 0.6, EYEDIR.y)) + star * 1.3;
	COLOR = mix(day, dark, night);
}
"""
const SEA := """
shader_type spatial;
void vertex() {
	float a = VERTEX.x * 0.35 + TIME;
	float b = VERTEX.z * 0.28 + TIME * 0.8 + VERTEX.x * 0.1;
	VERTEX.y += (sin(a) + sin(b)) * 0.13;
	NORMAL = normalize(vec3(-(cos(a) * 0.35 + cos(b) * 0.1) * 0.5, 1.0, -cos(b) * 0.28 * 0.5));
}
void fragment() {
	ALBEDO = vec3(0.014, 0.32, 0.5);
	ROUGHNESS = 0.45;
}
"""
const CLOTH := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D words : filter_linear_mipmap_anisotropic;
uniform vec4 back : source_color;
uniform vec4 ink : source_color;
uniform float wave = 1.0;
uniform float shift = 0.0;
void vertex() {
	float x = VERTEX.x + 1.85;
	VERTEX.z += sin(x * 1.5 - TIME * 3.6 + shift) * 0.05 * x * wave;
}
void fragment() {
	ALBEDO = mix(back.rgb, ink.rgb, texture(words, UV).r);
	ROUGHNESS = 0.9;
}
"""
const AIM := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = 0.92 * smoothstep(0.0, 0.65, UV.y);
}
"""

## Which flag is picked, and whether there is a ball waiting in front of them.
var picked := 0
## Who is playing: a look for each, for the balls on the first tee.
var looks: Array[Dictionary] = []
## Which ball on the first tee hops, or -1.
var hopping := -1
## What is on the stand, and which part of it is being shown off: "trail" or "sink".
var tried := {}
var showing := "":
	set(value):
		showing = value
		_show_time = 0.0
		_cheered = false
var bits := Bits.new()
## Where a ball on the first tee ends up at the end of a course: 1 for the winner's
## column, 0 for last. Empty when there are no columns.
var heights: Array[float] = []
var finish_time := 0.0

var view := ""
## "Low", "Medium" or "High", from the settings.
var detail := "High":
	set(value):
		detail = value
		msaa_3d = Viewport.MSAA_DISABLED if value == "Low" else (Viewport.MSAA_2X if value == "Medium" else Viewport.MSAA_4X)
		if is_inside_tree():
			_fit()
## Draws everything here once, bit by bit, the first time.
var warmup := Warmup.new()
var _sun: DirectionalLight3D
var _camera := Camera3D.new()
var _air := Environment.new()
var _sky := ShaderMaterial.new()
var _parts := {}
var _cloths: Array[ShaderMaterial] = []
var _hero: ShowBall
var _shown: ShowBall
var _line: Array[ShowBall] = []
var _columns: Array[MeshInstance3D] = []
var _aim: MeshInstance3D
var _hole: MeshInstance3D
var _smoke: Array[MeshInstance3D] = []
var _strollers: Array[Dictionary] = []
var _time := 0.0
var _show_time := 0.0
var _trail_owed := 0.0
var _cheered := false
var _won := false
var _drop := 0.0
var _flight := 1.0
var _from: Array = []
var _now: Array = []
var _putt := -1.0


func _init() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	get_tree().root.size_changed.connect(_fit)
	_light()
	var land: Node = preload("res://menu/isle.glb").instantiate()
	Looks.paint(land)
	add_child(land)
	for part: String in ["still", "arm", "hang", "whale", "tail", "planets", "cloud0", "cloud1", "cloud2", "cloud3", "cloud4", "flag0", "flag1", "flag2", "flag3", "flag4", "flag5"]:
		_parts[part] = land.find_child(part, true, false)
	_add_sea()
	_add_flags()
	add_child(bits)
	_hero = ShowBall.create(self, 0.42)
	_shown = ShowBall.create(self, 1.1)
	for i in Purse.PLAYERS:
		_line.append(ShowBall.create(self, 0.62))
		var column := Build.mesh(self, Build.cylinder_mesh(0.95, 1.0, 0.8), Vector3.ZERO, Build.material(Color("6b4a7c")))
		(column.mesh as CylinderMesh).radial_segments = 9
		var top := Build.mesh(column, Build.cylinder_mesh(0.82, 0.16), Vector3(0, 0.5, 0), Build.material(Color("ff7a1c"), 0.6))
		(top.mesh as CylinderMesh).radial_segments = 9
		_columns.append(column)
	_hole = Build.mesh(self, Build.cylinder_mesh(1.35, 0.02), STAND + Vector3(0, 0.02, 0), Build.material(Color("0c1510")))
	for i in 5:
		var puff := Build.sphere_mesh(1.5, 8)
		var look := StandardMaterial3D.new()
		look.albedo_color = Color("8d7698")
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke.append(Build.mesh(self, puff, VOLCANO, look))
	for i in 5:
		var tint: Color = [Color("f0b429"), Color("5aa2e8"), Color("ee6fa8"), Color("fbfaf5"), Color("ef7d3c")][i]
		_strollers.append({"ball": Build.mesh(self, Build.sphere_mesh(0.36), Vector3.ZERO, Build.material(tint)), "along": i / 5.0, "fly": -1.0})
	add_child(_camera)
	_camera.far = 400.0
	add_child(warmup)


func _light() -> void:
	_sky.shader = Shader.new()
	_sky.shader.code = SKY
	_air.background_mode = Environment.BG_SKY
	_air.sky = Sky.new()
	_air.sky.sky_material = _sky
	_air.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.ambient_light_color = Color("cfe4e4")
	_air.ambient_light_energy = 0.5
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_air.fog_enabled = true
	_air.fog_mode = Environment.FOG_MODE_DEPTH
	_air.fog_light_color = Color("bfe0dc")
	_air.fog_depth_begin = 70.0
	_air.fog_depth_end = 190.0
	_air.fog_depth_curve = 1.0
	_air.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = _air
	add_child(holder)
	var sun := DirectionalLight3D.new()
	_sun = sun
	add_child(sun)
	sun.look_at_from_position(Vector3(34, 46, 38), Vector3.ZERO)
	sun.light_color = Color("ffe9c4")
	sun.light_energy = 0.8
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 125.0


func _add_sea() -> void:
	var water := PlaneMesh.new()
	water.size = Vector2(380, 380)
	water.subdivide_width = 90
	water.subdivide_depth = 90
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = SEA
	Build.mesh(self, water, Vector3.ZERO, look).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_flags() -> void:
	var shader := Shader.new()
	shader.code = CLOTH
	for i in FLAGS.size():
		var look := ShaderMaterial.new()
		look.shader = shader
		look.set_shader_parameter("words", load("res://menu/flag%d.png" % i))
		look.set_shader_parameter("shift", float(i))
		look.set_shader_parameter("wave", 0.0 if i == QUIT else 1.0)
		var cloth := PlaneMesh.new()
		cloth.orientation = PlaneMesh.FACE_Z
		cloth.size = Vector2(1.9, 0.98) if i == QUIT else Vector2(3.7, 1.45)
		cloth.subdivide_width = 20
		Build.mesh(_parts["flag%d" % i], cloth, Vector3(0, 1.75, 0.16) if i == QUIT else Vector3(1.9, 3.6, 0), look)
		_cloths.append(look)
	var strip := PlaneMesh.new()
	strip.size = Vector2(0.62, 1.0)
	strip.center_offset = Vector3(0, 0, -0.5)
	var line := ShaderMaterial.new()
	line.shader = Shader.new()
	line.shader.code = AIM
	_aim = Build.mesh(self, strip, Vector3(TEE.x, GREEN + 0.04, TEE.z), line)


# --- Being shown ----------------------------------------------------------

## While the island shows, nothing of the course can be seen, so it isn't drawn.
func wake(on: bool) -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	set_process(on)
	get_tree().root.disable_3d = on
	if on:
		_fit()


## `known` is whether this graphics card has drawn the island before.
func draw_first(known: bool) -> void:
	warmup.start(self, null, Vector3.ZERO, null, _sun, known)


## As sharp as the window, not as the page, which is stretched to fit.
func _fit() -> void:
	size = Vector2i(Vector2(get_tree().root.size) * (0.6 if detail == "Low" else 1.0)).max(Vector2i(320, 180))


## Goes back to the start of what the ball on the stand is showing off.
func restart_show() -> void:
	_show_time = 0.0
	_cheered = false


## Moves the camera to a view, straight away or in a gentle flight.
func look(to: String, fly := false) -> void:
	if view == to:
		return
	_from = _now
	view = to
	_flight = 0.0 if fly and not _from.is_empty() else 1.0
	finish_time = 0.0
	_won = false
	if to != "finish":
		heights.clear()
	bits.clear()
	_process(0.0)


## Rolls the ball to the picked flag. It always goes in.
func putt() -> void:
	_putt = 0.0


func putting() -> bool:
	return _putt >= 0.0 and _putt < PUTT + 0.1


func end_putt() -> void:
	_putt = -1.0
	_drop = 3.0


## A place in the island, as a share of the picture from the top left.
func on_screen(at: Vector3) -> Vector2:
	return _camera.unproject_position(at) / Vector2(size)


## The corners of a flag and its cup, as a share of the picture.
func flag_rect(i: int) -> Rect2:
	var foot := Vector3(FLAGS[i].x, GREEN, FLAGS[i].y)
	var quit := i == QUIT
	var top := on_screen(foot + (Vector3(-1.1, 2.4, 0) if quit else Vector3(-0.2, 4.6, 0)))
	var low := on_screen(foot + (Vector3(1.1, 0, 0.7) if quit else Vector3(4.0, 0, 0.7)))
	return Rect2(top, low - top)


func tee_spot(i: int, up := 0.0) -> Vector3:
	return Vector3(FIRST.x + (i - (looks.size() - 1) / 2.0) * 1.8 * _crowd(), FIRST.y + up, FIRST.z)


## How much smaller everyone has to be to fit. Eight fit as they are.
func _crowd() -> float:
	return minf(1.0, 8.6 / maxi(1, looks.size()))


# --- Every frame ----------------------------------------------------------

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time += delta
	if view.is_empty():
		return
	_move_camera(delta)
	_tick_over(delta)
	_run_green(delta)
	_run_tee(delta)
	_run_stand(delta)


func _move_camera(delta: float) -> void:
	var spot: Array = VIEWS[view]
	var at: Vector3 = spot[0]
	if view == "splash":
		var turn := sin(_time * 0.11) * 0.42
		at = Vector3(sin(turn) * at.z, at.y + sin(_time * 0.17) * 2.0, cos(turn) * at.z)
	else:
		at += Vector3(sin(_time * 0.3) * 0.18, sin(_time * 0.23) * 0.1, 0)
	# Further back for a crowd, or the panel covers the last of them.
	if view == "finish":
		at += Vector3(0.6, 0.3, 2.4) * clampi(looks.size() - 5, 0, 3)
	_now = [at, spot[1], spot[2], spot[3]]
	if _flight < 1.0:
		_flight = minf(1.0, _flight + delta / 1.1)
		var share := smoothstep(0.0, 1.0, _flight)
		for i in 4:
			_now[i] = lerp(_from[i], _now[i], share)
	_camera.look_at_from_position(_now[0], _now[1])
	var wide := float(size.x) / maxf(1.0, size.y)
	var near := 0.3
	var tall := 2.0 * near * tan(deg_to_rad(_now[2]) / 2.0) * maxf(1.0, 1.6 / wide)
	_camera.set_frustum(tall, Vector2(tall * wide * _now[3], 0), near, 400.0)
	var night := view == "online"
	_sky.set_shader_parameter("night", 1.0 if night else 0.0)
	_air.fog_enabled = not night
	for i in 5:
		_parts["cloud%d" % i].visible = not night
		_smoke[i].visible = not night


func _tick_over(delta: float) -> void:
	_parts.arm.rotation.y = sin(_time * 0.25) * 0.8 + 0.5
	_parts.hang.rotation.z = sin(_time * 1.3) * 0.1
	_parts.whale.position.y = 0.1 + sin(_time * 0.7) * 0.25
	_parts.whale.rotation.z = sin(_time * 0.7 + 1.0) * 0.03
	_parts.tail.rotation.z = sin(_time * 1.4) * 0.16
	_parts.planets.rotation.y = _time * 0.04
	for i in 5:
		var cloud: Node3D = _parts["cloud%d" % i]
		cloud.position.x = wrapf(cloud.position.x + delta * 0.25, -80.0, 80.0)
		var age := fposmod(_time * 0.16 + i / 5.0, 1.0)
		_smoke[i].position = VOLCANO + Vector3(age * 4.0, age * 14.0, 0)
		_smoke[i].scale = Vector3.ONE * (0.5 + age * 1.5)
		(_smoke[i].material_override as StandardMaterial3D).albedo_color.a = 0.75 * (1.0 - age)
	for each in _strollers:
		_stroll(each, delta)


## Balls that never stop playing: up the road, into the volcano, and out of it again.
func _stroll(each: Dictionary, delta: float) -> void:
	var shown: MeshInstance3D = each.ball
	if each.fly >= 0.0:
		each.fly += delta / 2.6
		var share := minf(1.0, each.fly)
		shown.position = VOLCANO.lerp(Vector3(3, 2.7, 10.2), share) + Vector3.UP * sin(share * PI) * 13.0
		if share >= 1.0:
			each.fly = -1.0
			each.along = 0.0
		return
	each.along += delta * 0.022
	if each.along >= 1.0:
		each.fly = 0.0
		for i in 26:
			bits.add({"at": VOLCANO, "go": Vector3(randf_range(-5, 5), randf_range(8, 16), randf_range(-5, 5)), "fall": Vector3.DOWN * 12.0,
				"size": 0.8, "life": 2.0, "color": [Color("ff4d14"), Color("ff8a1c"), Color("ffd23c")].pick_random()})
		return
	var place: float = each.along * (ROAD.size() / 3 - 1)
	var i := int(place) * 3
	var a := Vector3(ROAD[i], ROAD[i + 1], ROAD[i + 2])
	var b := Vector3(ROAD[i + 3], ROAD[i + 4], ROAD[i + 5])
	shown.position = a.lerp(b, fposmod(place, 1.0)) + Vector3(0, 0.36, 0)


func _run_green(delta: float) -> void:
	var here := view == "menu"
	for i in FLAGS.size():
		var on := here and i == picked
		var flag: Node3D = _parts["flag%d" % i]
		flag.visible = view in ["menu", "splash", "results", "settings"]
		flag.scale = Vector3.ONE * lerpf(flag.scale.x, 1.13 if on else 1.0, minf(1.0, delta * 12.0))
		_cloths[i].set_shader_parameter("back", GOLD if on else (Color("a97842") if i == QUIT else CORAL))
		_cloths[i].set_shader_parameter("ink", Color("22262d") if on else Color("fff8ec"))
	var to := Vector3(FLAGS[picked].x, TEE.y, FLAGS[picked].y) - TEE
	_aim.visible = here and _putt < 0.0
	_aim.rotation.y = lerp_angle(_aim.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 14.0))
	_aim.scale.z = to.length() * 0.92
	_hero.visible = here or view == "splash"
	if not looks.is_empty():
		_hero.wear(looks[0])
	if _putt < 0.0:
		_drop = maxf(0.0, _drop - delta * 9.0)
		_hero.position = TEE + Vector3.UP * _drop
		return
	_putt += delta
	var share := minf(1.0, _putt / PUTT)
	var before := _hero.position
	_hero.position = TEE + to * (1.0 - (1.0 - share) * (1.0 - share))
	_hero.roll(Vector3(_hero.position.x - before.x, 0, _hero.position.z - before.z))
	if picked != QUIT:
		_hero.position.y -= clampf((_putt - PUTT) * 8.0, 0.0, 1.0)


func _run_tee(delta: float) -> void:
	var ending := view == "finish"
	if ending:
		finish_time += delta
	for i in _line.size():
		var here := i < looks.size() and view in ["who", "menu", "splash", "finish"]
		_line[i].visible = here
		_columns[i].visible = here and ending and i < heights.size()
		if not here:
			continue
		_line[i].wear(looks[i])
		var crowd := _crowd()
		_line[i].scale = Vector3.ONE * 0.62 * crowd
		var up := 0.62 * crowd
		if _columns[i].visible:
			var tall := lerpf(0.1, lerpf(0.7, 5.6, heights[i]), smoothstep(0.4, 2.2, finish_time))
			_columns[i].scale = Vector3(crowd, tall, crowd)
			(_columns[i].get_child(0) as Node3D).scale.y = 1.0 / tall
			_columns[i].position = tee_spot(i, tall / 2.0)
			up += tall
			if heights[i] >= 1.0 and finish_time > 2.3:
				up += absf(sin(_time * 6.0)) * 0.7
		if view == "who" and i == hopping:
			up += absf(sin(_time * 5.0)) * 0.45
		_line[i].position = tee_spot(i, up)
		_line[i].body.rotation = Vector3(0, sin(_time * 0.6 + i) * 0.35, 0)
	if ending and not _won and finish_time > 2.3:
		_won = true
		for i in heights.size():
			if heights[i] >= 1.0:
				Looks.party(bits, looks[i], _line[i].position, Vector3.UP, 1.0)


func _run_stand(delta: float) -> void:
	_shown.visible = view == "ball" and not tried.is_empty()
	_hole.visible = _shown.visible and showing == "sink"
	if not _shown.visible:
		return
	_shown.wear(tried)
	_show_time += delta
	var rest := STAND + Vector3(0, _shown.radius, 0)
	var at := rest
	var before := _shown.position
	var sway := -0.35 + sin(_time * 0.7) * 0.7
	if showing == "trail" and tried.trail != "None":
		var turn := _time * 2.3
		at += Vector3(cos(turn), 0, sin(turn)) * 2.0
		_shown.position = at
		var by := Vector3(at.x - before.x, 0, at.z - before.z)
		_shown.roll(by)
		_trail_owed += delta * PUFFS
		while _trail_owed > 1.0:
			_trail_owed -= 1.0
			Looks.trail(bits, tried, at, Vector3.UP, Vector3(-sin(turn), 0, cos(turn)), _shown.radius)
		return
	if showing == "sink":
		var t := fposmod(_show_time, 4.4)
		if t < 0.7:
			at.y += sin(t / 0.7 * PI) * 1.8
			_cheered = false
		elif t < 3.0:
			at.y -= minf(3.6, (t - 0.7) ** 2 * 26.0)
		else:
			at.y -= lerpf(3.6, 0.0, smoothstep(3.0, 3.5, t))
		if t > 1.05 and t < 3.0 and not _cheered:
			_cheered = true
			Looks.party(bits, tried, STAND + Vector3(0, 0.2, 0), Vector3.UP, 1.0)
	_shown.position = at
	_shown.visible = at.y > STAND.y - 2.4
	_shown.body.basis = _shown.body.basis.orthonormalized().slerp(Basis(Vector3.UP, sway), minf(1.0, delta * 8.0))
	_shown.hat_holder.rotation.y = sway


## The middle of the road up the volcano: x, y and z of each point.
const ROAD: PackedFloat32Array = [
	3, 2.35, 10.2, 3.67, 2.35, 9.844, 4.338, 2.35, 9.491, 5.007, 2.35, 9.138, 5.675, 2.35, 8.786, 6.345, 2.35, 8.432, 7.011, 2.35, 8.078, 7.68, 2.35, 7.72,
	8.342, 2.35, 7.361, 8.993, 2.35, 7.004, 9.661, 2.35, 6.649, 10.353, 2.35, 6.304, 11.031, 2.35, 5.976, 11.719, 2.35, 5.646, 12.401, 2.35, 5.313, 13.074, 2.35, 4.97,
	13.748, 2.35, 4.606, 14.394, 2.35, 4.223, 15.033, 2.35, 3.799, 15.625, 2.35, 3.34, 16.182, 2.35, 2.82, 16.698, 2.35, 2.284, 17.201, 2.35, 1.722, 17.689, 2.35, 1.13,
	18.141, 2.35, 0.518, 18.552, 2.35, -0.135, 18.871, 2.35, -0.797, 19.051, 2.35, -1.551, 18.883, 2.35, -2.25, 18.372, 2.35, -2.789, 17.709, 2.35, -3.214, 17.037, 2.35, -3.535,
	16.313, 2.35, -3.815, 15.592, 2.35, -4.047, 14.849, 2.35, -4.248, 14.104, 2.35, -4.416, 13.364, 2.35, -4.548, 12.622, 2.35, -4.634, 11.873, 2.35, -4.632, 11.114, 2.35, -4.556,
	10.371, 2.35, -4.429, 9.625, 2.35, -4.268, 8.889, 2.35, -4.09, 8.154, 2.35, -3.909, 7.411, 2.35, -3.737, 6.665, 2.35, -3.592, 5.901, 2.35, -3.49, 5.169, 2.35, -3.428,
	4.415, 2.35, -3.384, 3.657, 2.35, -3.352, 2.901, 2.35, -3.329, 2.145, 2.35, -3.308, 1.387, 2.35, -3.283, 0.628, 2.35, -3.245, -0.129, 2.35, -3.189, -0.878, 2.35, -3.128,
	-1.631, 2.35, -3.065, -2.383, 2.35, -2.995, -3.135, 2.35, -2.911, -3.884, 2.35, -2.807, -4.626, 2.35, -2.677, -5.364, 2.347, -2.507, -6.081, 2.327, -2.254, -6.774, 2.298, -1.956,
	-7.467, 2.271, -1.644, -8.167, 2.257, -1.355, -8.887, 2.265, -1.126, -9.632, 2.311, -1.005, -10.363, 2.402, -1.033, -11.107, 2.548, -1.198, -11.794, 2.716, -1.435, -12.48, 2.904, -1.732,
	-13.136, 3.097, -2.054, -13.788, 3.292, -2.399, -14.438, 3.484, -2.755, -15.089, 3.665, -3.108, -15.747, 3.823, -3.441, -16.439, 3.945, -3.739, -17.123, 4.025, -4.001, -17.826, 4.079, -4.269,
	-18.514, 4.127, -4.574, -19.17, 4.191, -4.949, -19.793, 4.262, -5.374, -20.386, 4.333, -5.839, -20.947, 4.405, -6.342, -21.472, 4.479, -6.882, -21.957, 4.554, -7.457, -22.402, 4.63, -8.065,
	-22.805, 4.707, -8.701, -23.161, 4.785, -9.363, -23.47, 4.864, -10.05, -23.729, 4.944, -10.756, -23.939, 5.026, -11.478, -24.096, 5.109, -12.213, -24.198, 5.193, -12.959, -24.247, 5.277, -13.709,
	-24.241, 5.364, -14.462, -24.18, 5.452, -15.21, -24.062, 5.54, -15.952, -23.89, 5.63, -16.684, -23.665, 5.721, -17.401, -23.385, 5.814, -18.096, -23.052, 5.908, -18.77, -22.669, 6.003, -19.416,
	-22.239, 6.1, -20.03, -21.76, 6.198, -20.607, -21.237, 6.297, -21.147, -20.675, 6.398, -21.643, -20.075, 6.501, -22.09, -19.439, 6.604, -22.489, -18.774, 6.709, -22.835, -18.084, 6.817, -23.125,
	-17.372, 6.925, -23.355, -16.643, 7.035, -23.527, -15.903, 7.147, -23.637, -15.156, 7.26, -23.681, -14.408, 7.375, -23.663, -13.664, 7.493, -23.58, -12.934, 7.611, -23.432, -12.217, 7.731, -23.219,
	-11.521, 7.855, -22.945, -10.857, 7.979, -22.609, -10.225, 8.105, -22.213, -9.63, 8.234, -21.761, -9.084, 8.365, -21.256, -8.586, 8.497, -20.701, -8.143, 8.633, -20.104, -7.761, 8.77, -19.465,
	-7.443, 8.91, -18.793, -7.193, 9.053, -18.094, -7.015, 9.197, -17.373, -6.91, 9.345, -16.638, -6.882, 9.496, -15.898, -6.931, 9.648, -15.158, -7.057, 9.804, -14.428, -7.261, 9.964, -13.718,
	-7.541, 10.125, -13.034, -7.893, 10.292, -12.386, -8.317, 10.46, -11.782, -8.806, 10.633, -11.229, -9.353, 10.81, -10.74, -9.955, 10.989, -10.318, -10.601, 11.175, -9.972, -11.285, 11.363, -9.709,
	-11.994, 11.557, -9.531, -12.719, 11.754, -9.447, -13.447, 11.958, -9.455, -14.167, 12.166, -9.562, -14.864, 12.38, -9.763, -15.524, 12.6, -10.059, -16.135, 12.827, -10.443, -16.681, 13.06, -10.912,
	-17.15, 13.301, -11.454, -17.528, 13.548, -12.06, -17.805, 13.806, -12.714, -17.97, 14.071, -13.404, -18.016, 14.347, -14.105, -17.941, 14.634, -14.802, -17.741, 14.931, -15.466, -17.416, 15.245, -16.071,
	-16.995, 15.568, -16.61,
]
