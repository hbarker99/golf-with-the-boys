class_name Sandbox
extends Node3D
## Runs the sandbox: aiming, hitting, following the ball and moving it about.

enum State { AIMING, ROLLING, PLACING, HOLED }
enum Club { WEDGE, PUTTER }

const MIN_LOFT := 10.0
const MAX_LOFT := 80.0
## The loft at which the wedge gets exactly the backspin set in the sliders.
const BACKSPIN_LOFT := 45.0
const MAX_EXTRA_BALLS := 12
const EXTRA_COLORS: Array[Color] = [
	Color("f0b429"), Color("6fa3d6"), Color("ee6fa8"), Color("7cc48a"), Color("a98be0")]

var state := State.AIMING
var club := Club.WEDGE
## Where the power slider sits, from 0 to 1. It empties after every shot.
var slider := 0.0
var aim_yaw := 0.0
var loft := 45.0
var shots := 0
var ball: Ball
var world: World
var camera: ChaseCamera
var hud: Hud
var sounds: Sounds

var _arrow: Node3D
var _marker: Node3D
var _extras: Array[Ball] = []
var _before := {}
var _place_at := Vector3.ZERO
var _spot := -1
var _mouse_look := Vector2.ZERO
var _mouse_zoom := 0.0
var _using_pad := false
var _bounce_quiet := 0.0

# The shot in progress, for the numbers in the corner.
var _from := Vector3.ZERO
var _carry := -1.0
var _peak := 0.0
var _airborne := false
var _time := 0.0
var _last_numbers := ""


func _ready() -> void:
	Controls.setup()
	_using_pad = not Input.get_connected_joypads().is_empty()
	_light()
	sounds = Sounds.new()
	add_child(sounds)
	_build_world()
	ball = _new_ball(Color("fbfaf5"))
	ball.impacted.connect(_on_impact)
	_arrow = _build_arrow()
	_marker = Build.mesh(self, Build.cylinder_mesh(0.5, 0.05), Vector3.ZERO, Build.material(Color("f0b429"), 0.6))
	Build.mesh(_marker, Build.cylinder_mesh(0.03, 6.0), Vector3(0, 3, 0), Build.material(Color("f0b429"), 0.6))
	_marker.visible = false
	camera = ChaseCamera.new()
	add_child(camera)
	camera.make_current()
	hud = Hud.new()
	add_child(hud)
	Tuning.changed.connect(_apply_gravity)
	_apply_gravity()
	go_to_spot(0)
	camera.snap_to(ball.global_position)
	hud.toast("Sandbox. Go and break something.", 3.0)


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("c9d6de")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("dfe6ee")
	settings.ambient_light_energy = 0.38
	var holder := WorldEnvironment.new()
	holder.environment = settings
	add_child(holder)


func _build_world() -> void:
	if world:
		remove_child(world)
		world.queue_free()
	world = World.new()
	world.ball_holed.connect(_on_holed)
	world.boom.connect(func(at: Vector3, explosive: bool) -> void:
		sounds.play("boom" if explosive else "smash", _loudness(at), randf_range(0.85, 1.15))
		if explosive:
			_rumble(0.9, 0.35))
	world.cannon_fired.connect(func(at: Vector3) -> void:
		sounds.play("boom", _loudness(at), 1.5)
		_rumble(0.7, 0.25))
	add_child(world)


func _new_ball(color: Color) -> Ball:
	var made := Ball.new()
	made.color = color
	add_child(made)
	return made


func _build_arrow() -> Node3D:
	var arrow := Node3D.new()
	add_child(arrow)
	var look := Build.material(Color("f0b429"), 0.6)
	var shaft := Build.mesh(arrow, Build.box_mesh(Vector3(0.1, 0.03, 1.8)), Vector3(0, 0, -1.4), look)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := Build.mesh(arrow, Build.cylinder_mesh(0.22, 0.5, 0.0), Vector3(0, 0, -2.5), look)
	tip.rotation_degrees.x = -90
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return arrow


func _apply_gravity() -> void:
	PhysicsServer3D.area_set_param(
		get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, Tuning.value("gravity"))


# --- Shots ---------------------------------------------------------------

func aim_direction() -> Vector3:
	var forward := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(aim_yaw))
	if club == Club.PUTTER:
		var flat := forward.slide(ball.ground_normal)
		return flat.normalized() if flat.length() > 0.01 else forward
	var angle := deg_to_rad(loft)
	return forward * cos(angle) + ball.up * sin(angle)


## A putt starts out rolling. A wedge spins backwards, more so the higher its loft.
## The backspin setting is measured against how fast a 45 degree shot moves forward.
func launch_spin(speed: float) -> float:
	if club == Club.PUTTER:
		return speed
	return -Tuning.value("backspin") * speed * cos(deg_to_rad(BACKSPIN_LOFT)) * loft / BACKSPIN_LOFT


func hit_ball() -> void:
	if slider <= 0.0:
		hud.toast("Give it some power first.", 1.2)
		return
	_before = {
		"at": ball.global_position, "up": ball.up, "yaw": aim_yaw,
		"loft": loft, "slider": slider, "club": club, "shots": shots}
	shots += 1
	var full := Tuning.value("wedge_power" if club == Club.WEDGE else "putter_power")
	var speed := PowerCurve.speed(slider, full)
	_from = ball.global_position
	_carry = -1.0
	_peak = 0.0
	_airborne = club == Club.WEDGE
	_time = 0.0
	ball.launch(aim_direction() * speed, launch_spin(speed))
	state = State.ROLLING
	slider = 0.0
	camera.orbit = 0.0
	sounds.play("hit", 0.3 + 0.7 * speed / full, 0.9 + 0.4 * speed / full)
	_rumble(0.2 + 0.6 * speed / full, 0.12)


func retake() -> void:
	if _before.is_empty():
		return
	aim_yaw = _before.yaw
	loft = _before.loft
	slider = 0.0
	club = _before.club
	shots = _before.shots
	ball.place(_before.at, _before.up)
	state = State.AIMING


func repeat_shot() -> void:
	if _before.is_empty():
		return
	var same: float = _before.slider
	retake()
	slider = same
	hit_ball()


func _finish_shot() -> void:
	state = State.AIMING
	var flat := ball.global_position - _from
	flat.y = 0.0
	_last_numbers = "Last shot: %.1f m in %.1f s" % [flat.length(), _time]
	if _carry >= 0.0:
		_last_numbers += "\nFirst bounce at %.1f m, %.1f m high" % [_carry, _peak]


func _lost_ball(which: Ball) -> void:
	if which != ball:
		_extras.erase(which)
		which.queue_free()
		return
	sounds.play("lost", 0.8)
	if state == State.PLACING:
		return
	shots += 1
	hud.toast("Gone. One stroke penalty.")
	if _before.is_empty():
		ball.place(World.TEE)
	else:
		ball.place(_before.at, _before.up)
	state = State.AIMING


func _on_holed(which: Ball) -> void:
	if which != ball:
		hud.toast("That one's not yours, but well done.")
		return
	if state == State.HOLED or state == State.PLACING:
		return
	state = State.HOLED
	sounds.play("holed", 0.9)
	_rumble(0.6, 0.5)
	var line := "In, for %d." % shots
	if shots == 0:
		line = "A hole in 0. You weren't even involved."
	elif shots == 1:
		line = "Hole in one. Noted."
	hud.toast(line, 5.0)


func _on_impact(strength: float) -> void:
	if _airborne and _carry < 0.0 and _time > 0.1:
		var flat := ball.global_position - _from
		flat.y = 0.0
		_carry = flat.length()
		_airborne = false
	if _bounce_quiet <= 0.0:
		_bounce_quiet = 0.05
		sounds.play("bounce", strength / 22.0, randf_range(0.9, 1.1))
		if strength > 8.0:
			_rumble(strength / 60.0, 0.08)


func add_extra_ball() -> void:
	if _extras.size() >= MAX_EXTRA_BALLS:
		var oldest: Ball = _extras.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var extra := _new_ball(EXTRA_COLORS[_extras.size() % EXTRA_COLORS.size()])
	var forward := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(aim_yaw))
	extra.place(ball.global_position + forward * 2.5 + ball.up * 1.0, ball.up)
	_extras.append(extra)


# --- Moving the ball -----------------------------------------------------

func go_to_spot(index: int) -> void:
	_spot = posmod(index, World.SPOTS.size())
	var spot: Array = World.SPOTS[_spot]
	aim_yaw = spot[2]
	if state == State.PLACING:
		_place_at = spot[1]
		hud.toast(spot[0], 1.2)
	else:
		_drop_ball(spot[1])


func _start_placing() -> void:
	if ball.up.y < 0.0:
		ball.up = Vector3.UP
	_place_at = ball.global_position
	state = State.PLACING
	ball.hold()


func _drop_ball(at: Vector3) -> void:
	ball.place(at + Vector3.UP * 0.1)
	shots = 0
	slider = 0.0
	_before = {}
	state = State.AIMING


func _place_ball(delta: float, move: Vector2) -> void:
	var facing := deg_to_rad(aim_yaw + camera.orbit)
	var travel := Vector3(move.x, 0, move.y).rotated(Vector3.UP, facing)
	var pace := 6.0 if Input.is_action_pressed("fine") else 26.0
	_place_at += travel * pace * delta
	var inside := World.AREA.grow(-1.0)
	_place_at.x = clampf(_place_at.x, inside.position.x, inside.end.x)
	_place_at.z = clampf(_place_at.z, inside.position.y, inside.end.y)
	var top := Vector3(_place_at.x, 9.0, _place_at.z)
	var ray := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 12.0, Build.SOLID | Build.LOOSE)
	ray.exclude = [ball.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	_place_at.y = (hit.position.y if hit else 0.0) + Ball.RADIUS
	ball.global_position = _place_at + Vector3.UP * 0.4
	_marker.global_position = _place_at - Vector3.UP * (Ball.RADIUS - 0.03)


# --- Every frame ---------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_mouse_look += event.relative * 0.25
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_mouse_zoom -= 0.12
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_mouse_zoom += 0.12
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_using_pad = false
	if event.is_action_pressed("tuning"):
		hud.toggle_panel()
		get_viewport().set_input_as_handled()
	elif hud.panel_open():
		var again: bool = event.is_action_pressed("swap_club") or (
			event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ENTER)
		if again and not _on_button():
			repeat_shot()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("free_shot"):
			hud.toggle_panel()
			get_viewport().set_input_as_handled()


func _on_button() -> bool:
	return get_viewport().gui_get_focus_owner() is Button


func _physics_process(delta: float) -> void:
	_bounce_quiet -= delta
	if state == State.ROLLING:
		_time += delta
		_peak = maxf(_peak, (ball.global_position - _from).dot(ball.up))
		if ball.settled and _time > 0.3:
			_finish_shot()
	elif state == State.AIMING:
		# The course can carry the ball off while you are still thinking.
		if ball.held or (not ball.settled and ball.rest_speed > 2.5):
			_from = ball.global_position
			_time = 0.0
			_carry = -1.0
			_airborne = false
			state = State.ROLLING
	for each in [ball] + _extras.duplicate():
		if is_instance_valid(each) and _is_lost(each):
			_lost_ball(each)


func _is_lost(which: Ball) -> bool:
	var at := which.global_position
	return not World.AREA.grow(8.0).has_point(Vector2(at.x, at.z)) or at.y < -8.0 or at.y > 300.0


func _process(delta: float) -> void:
	var busy := hud.panel_open()
	var move := Vector2.ZERO
	var aim := Vector2.ZERO
	var turn := Vector2.ZERO
	var fine := Input.is_action_pressed("fine")
	if not busy:
		move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		aim = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		turn.y = Input.get_axis("tilt_down", "tilt_up")
		if state != State.PLACING:
			turn.x = Input.get_axis("orbit_left", "orbit_right")
		_buttons()
	var zoom := Input.get_axis("zoom_in", "zoom_out") * delta * 1.5 + _mouse_zoom
	camera.look(Vector2(-turn.x * 130.0, turn.y * 80.0) * delta + Vector2(-_mouse_look.x, _mouse_look.y), zoom)
	_mouse_look = Vector2.ZERO
	_mouse_zoom = 0.0

	if state == State.PLACING:
		aim_yaw = wrapf(aim_yaw - aim.x * 95.0 * delta, -180.0, 180.0)
		_place_ball(delta, move)
	elif not busy:
		_slide_power(Input.get_axis("power_down", "power_up"), delta)
		var pace := 0.15 if fine else 1.0
		# Ease in, so small nudges of the stick make small changes.
		var flipped := -1.0 if ball.up.y < 0.0 else 1.0
		aim_yaw = wrapf(aim_yaw - signf(aim.x) * aim.x * aim.x * 95.0 * pace * flipped * delta, -180.0, 180.0)
		if club == Club.WEDGE:
			loft = clampf(loft - signf(aim.y) * aim.y * aim.y * 50.0 * pace * delta, MIN_LOFT, MAX_LOFT)

	camera.yaw = aim_yaw
	camera.follow(ball.global_position, ball.up, delta)
	_show()


func _buttons() -> void:
	if Input.is_action_just_pressed("rebuild"):
		_build_world()
		_apply_gravity()
		hud.toast("Everything's back where it was.", 1.4)
	if Input.is_action_just_pressed("move_ball"):
		if state == State.PLACING:
			_drop_ball(_place_at)
		else:
			_start_placing()
		return
	if state == State.PLACING:
		if Input.is_action_just_pressed("orbit_right"):
			go_to_spot(_spot + 1)
		elif Input.is_action_just_pressed("orbit_left"):
			go_to_spot(_spot - 1)
		elif Input.is_action_just_pressed("hit"):
			_drop_ball(_place_at)
		return
	if Input.is_action_just_pressed("extra_ball"):
		add_extra_ball()
	if Input.is_action_just_pressed("swap_club"):
		club = Club.PUTTER if club == Club.WEDGE else Club.WEDGE
	if Input.is_action_just_pressed("free_shot"):
		retake()
	if Input.is_action_just_pressed("hit"):
		if state == State.AIMING and ball.settled:
			hit_ball()
		elif state == State.HOLED:
			go_to_spot(0)


## The further you push the stick, the faster the slider moves. There are no
## steps to land on, so hitting the same power twice should be a fluke.
func _slide_power(push: float, delta: float) -> void:
	if state != State.AIMING or push == 0.0:
		return
	var before := slider
	slider = clampf(slider + signf(push) * push * push * Tuning.value("slider_pace") * delta, 0.0, 1.0)
	if floori(slider * 40.0) != floori(before * 40.0):
		sounds.play("tick", 0.3, 0.8 + 0.6 * slider)


func _show() -> void:
	var ready_to_hit := state == State.AIMING and ball.settled
	_arrow.visible = ready_to_hit
	_marker.visible = state == State.PLACING
	if ready_to_hit:
		var direction := aim_direction()
		_arrow.global_position = ball.global_position
		var side := ball.up if absf(direction.dot(ball.up)) < 0.99 else Vector3.RIGHT
		_arrow.look_at(ball.global_position + direction, side)
	hud.power_bar.fill = slider
	hud.power_bar.visible = state != State.PLACING

	match state:
		State.PLACING:
			hud.set_shot("Moving the ball")
		State.HOLED:
			hud.set_shot("%s to go again from the tee" % ("A" if _using_pad else "Space"))
		_:
			if club == Club.WEDGE:
				hud.set_shot("Wedge   %d° loft" % roundi(loft))
			else:
				hud.set_shot("Putter   flat")
	hud.set_numbers("Shots: %d\n%s" % [shots, _last_numbers])
	hud.set_help(_help_text())


func _help_text() -> String:
	if state == State.PLACING:
		if _using_pad:
			return "Left stick  move\nRight stick  turn\nD-pad left/right  jump between areas\nA  drop the ball here"
		return "WASD  move\nLeft/right arrows  turn\nQ/E  jump between areas\nSpace  drop the ball here"
	if _using_pad:
		return "Left stick left/right  power\nRight stick  aim and loft (hold LB for fine)\nA  hit\nX  swap club\nB  retake the last shot\nY  move the ball\nRB  drop an extra ball\nD-pad  look around\nLT/RT  zoom\nMenu  tuning sliders\nView  rebuild everything"
	return "A/D  power\nArrow keys  aim and loft (hold Shift for fine)\nSpace  hit\nC  swap club\nR  retake the last shot\nF  move the ball\nB  drop an extra ball\nRight mouse, wheel  look around\nTab  tuning sliders\nBackspace  rebuild everything\nF11  full screen"


func _loudness(at: Vector3) -> float:
	return clampf(1.2 - at.distance_to(ball.global_position) / 60.0, 0.1, 1.0)


func _rumble(strength: float, seconds: float) -> void:
	if _using_pad:
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, strength * 0.6, strength, seconds)
