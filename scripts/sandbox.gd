class_name Sandbox
extends Node3D
## Runs the sandbox: aiming, hitting, following the ball and moving it about.

## For the menus, coins and looks, which hang off the game without changing it. A
## record is what Round.record() makes.
signal hole_finished(record: Dictionary)
signal round_finished(record: Dictionary)
## Whose go it is now, and which device they are on. -1 is for nobody, such as while the
## scores are up. The controller here always works as well.
signal turn_changed(player: int, device: String)
## A player's ball is on the course, and can be dressed up as its `look` says.
signal ball_made(ball: Ball)
signal ball_holed(look: Dictionary, at: Vector3, up: Vector3)

## The last three are only for a round: passing the controller on, watching where
## everything ends up, and looking at the scores.
enum State { AIMING, ROLLING, PLACING, HOLED, PASSING, WATCHING, BOARD }
enum Club { WEDGE, PUTTER }

const MIN_LOFT := 10.0
const MAX_LOFT := 80.0
## The loft at which the wedge gets exactly the backspin set in the sliders.
const BACKSPIN_LOFT := 45.0
const MAX_EXTRA_BALLS := 12
const EXTRA_COLORS: Array[Color] = [
	Color("f0b429"), Color("6fa3d6"), Color("ee6fa8"), Color("7cc48a"), Color("a98be0")]
## Remembers where you were while the game restarts into a new version.
const RESUME_PATH := "user://resume.json"
const OPTIONS_PATH := "user://options.json"
## Which holes this graphics card has already been through.
const DRAWN_PATH := "user://drawn.json"
## How long you get to think on one hole, in seconds, added up over all your shots.
const THINKING_TIME := 150.0
## The line that shows where you are aiming, in metres. A ball is 0.32 across.
const LINE_START := 0.25
const LINE_END := 3.85
const LINE_WIDTH := 0.3
const AIM_LINE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, MODES;
uniform float strength = 1.0;
void fragment() {
	// White, with a dark edge so that it shows up on ice as well.
	float side = abs(UV.x - 0.5) * 2.0;
	float soft = fwidth(side);
	ALBEDO = mix(vec3(1.0), vec3(0.05, 0.07, 0.1), smoothstep(0.76 - soft, 0.76 + soft, side));
	ALPHA = strength * smoothstep(0.0, 0.55, UV.y);
}
"""
## Seconds from your ball going in until your lift to the next hole leaves.
const LEAVES_AFTER := 4.0
## How long after the hole is over the next one gets put together, and the time between pieces.
const AHEAD_AFTER := 1.2
const AHEAD_GAP := 0.05
const HURRY := 10.0
## Once that is gone you get this long for each shot. Miss it, and the hole is over
## for you with some extra strokes.
const PANIC_TIME := 5.0
const TOO_SLOW := 15

var state := State.AIMING
var club := Club.WEDGE
## Where the power slider sits, from 0 to 1. It empties after every shot.
var slider := 0.0
var aim_yaw := 0.0
var loft := 45.0
var shots := 0
## Seconds spent deciding on shots since the tee.
var thought := 0.0
## Whether there is a limit on that while testing. A round has its own setting.
var clock_on := false
## How late whoever is up sees things, in seconds. Nothing for somebody sitting here.
var behind := 0.0
## The ball whose player's own screen decides the aim and the power, and shows them at once.
var _decided: Ball
## What they had on their screen lately: the aim and the power.
var _seen: Array[Dictionary] = []
## The game being played, or null while testing a course by yourself.
var game_round: Round
## The choices made for the last round, to start from next time.
var round_options := {}
## What is left of the few seconds for this shot, once the thinking time has gone.
var panic := PANIC_TIME
var timed_out := false
var ball: Ball
var course: Course
var files: CourseFiles
var editor: Editor
var notes: NoteMode
var tour: Tour
var ride: Ride
var peek: Peek
var cover: Cover
var _drawn := {}
var camera: ChaseCamera
var hud: Hud
var menu: MainMenu
var clubhouse: Clubhouse
var broadcast: Node
## Shows the scores in place of the plain table, once something is put here. Needs
## show_hole(record), show_final(record) and close(). The game still handles A.
var score_screen: Node
## How the ball looks when there is no round.
var practice_look := {}
## The game itself opens on the menu. Tests go straight to the course.
@export var start_in_menu := false
var sounds: Sounds

var _aim_line: Node3D
var _marker: Node3D
var _pins: Node3D
var _extras: Array[Ball] = []
var _before := {}
var _place_at := Vector3.ZERO
var _spot := -1
var _mouse_look := Vector2.ZERO
var _mouse_zoom := 0.0
var _using_pad := false
var _bounce_quiet := 0.0
var crowd := Crowd.new(self)
## The last place you hit from that is sure to still be there.
var _firm := {}
## Losing the ball again without hitting it costs nothing more.
var _lost_since_hit := false
var _sun: DirectionalLight3D
var _air: Environment

# The shot in progress, for the numbers in the corner.
var _from := Vector3.ZERO
var _carry := -1.0
var _peak := 0.0
var _airborne := false
## What carries you to the next hole when you play alone, and when it goes.
var _departure: Node
var _leaves_in := 0.0
## The next hole, while it is being put together: see _start_ahead.
var _ahead: Course
var _ahead_for := ""
var _ahead_left := []
var _ahead_wait := 0.0
## Whether it goes into the game before the ride is over, and whether it has taken over.
var _ahead_early := false
var _changed := false
var _gone: Array[Piece] = []
var _sat_out: Array[Node] = []
var _time := 0.0
var _last_numbers := ""
## Whether anybody has aimed since this go began, so they know how.
var _aimed := false


func _ready() -> void:
	get_window().title = MainMenu.TITLE
	Controls.setup()
	_using_pad = not Input.get_connected_joypads().is_empty()
	_light()
	sounds = Sounds.new()
	add_child(sounds)
	files = CourseFiles.new()
	add_child(files)
	files.setup()
	sounds.setup(files.folder.path_join("sounds"))
	_load_options()
	_build_world()
	_practice_ball()
	_aim_line = _build_aim_line()
	_marker = Build.mesh(self, Build.cylinder_mesh(0.5, 0.05), Vector3.ZERO, Build.material(Color("f0b429"), 0.6))
	Build.mesh(_marker, Build.cylinder_mesh(0.03, 6.0), Vector3(0, 3, 0), Build.material(Color("f0b429"), 0.6))
	_marker.visible = false
	camera = ChaseCamera.new()
	add_child(camera)
	camera.indoors = func(at: Vector3) -> bool: return course.in_building(at)
	camera.make_current()
	tour = Tour.new()
	add_child(tour)
	tour.finished.connect(_end_tour)
	peek = Peek.new()
	add_child(peek)
	var drawn: Variant = JSON.parse_string(FileAccess.get_file_as_string(DRAWN_PATH)) if FileAccess.file_exists(DRAWN_PATH) else null
	if drawn is Dictionary:
		_drawn = drawn
	cover = Cover.new()
	add_child(cover)
	cover.warm = func() -> void: cover.warmup.start(self, course, ball.global_position, peek, _sun, _is_drawn(files.current))
	cover.drawn.connect(_remember_drawn)
	ride = Ride.new()
	add_child(ride)
	hud = Hud.new()
	add_child(hud)
	editor = Editor.new()
	editor.game = self
	add_child(editor)
	notes = NoteMode.new()
	notes.game = self
	add_child(notes)
	_pins = Node3D.new()
	add_child(_pins)
	files.course_changed.connect(_on_course_changed)
	files.gadgets_changed.connect(_on_gadgets_changed)
	files.pins_changed.connect(_show_pins)
	files.problem.connect(_on_problem)
	files.new_version.connect(hud.offer_restart)
	hud.restart_pressed.connect(restart)
	hud.menu_pressed.connect(open_menu)
	menu = MainMenu.new()
	add_child(menu)
	menu.course_picked.connect(_pick_course)
	menu.isle_made.connect(func(isle: Isle) -> void: _draw_isle.call_deferred(isle))
	menu.closed.connect(_leave_menu)
	menu.clock_switched.connect(_switch_clock)
	menu.round_picked.connect(start_round)
	menu.restart_pressed.connect(restart)
	menu.quit_pressed.connect(func() -> void: get_tree().quit())
	clubhouse = Clubhouse.new()
	add_child(clubhouse)
	clubhouse.begin(self)
	# Lets other devices watch and play along. Not every version has it.
	if ResourceLoader.exists("res://scripts/stream/broadcast.gd"):
		broadcast = load("res://scripts/stream/broadcast.gd").new()
		broadcast.set("game", self)
		add_child(broadcast)
	Tuning.changed.connect(_apply_gravity)
	_apply_gravity()
	go_to_spot(0)
	camera.snap_to(ball.global_position)
	if not _resume():
		if start_in_menu:
			open_menu(false)
		else:
			_welcome()
	if not menu.active:
		# Straight onto the course, which this version may never have drawn before.
		cover.drop()
	files.write_log("Opened version %s" % ProjectSettings.get_setting("application/config/version"))


func _welcome() -> void:
	hud.toast("%s. Go and break something." % course.data.get("name", "Sandbox"), 3.0)


## `playing` is whether there is a game to go back to.
func open_menu(playing := true) -> void:
	tour.stop()
	ride.stop(camera)
	_change_done(true)
	if hud.panel_open():
		hud.toggle_panel()
	hud.visible = false
	menu.set_pad(_using_pad)
	menu.open(files.titles(), files.current, playing, hud.restart_waiting(), clock_on, round_options)


func _leave_menu() -> void:
	tour.stop()
	ride.stop(camera)
	_change_done(true)
	hud.visible = true


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	# How far out of view something can be and still keep the sun out. With the usual 20 m, the
	# shadows of walls and houses came and went as the camera turned.
	sun.directional_shadow_pancake_size = 400.0
	add_child(sun)
	_sun = sun
	_air = Environment.new()
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var holder := WorldEnvironment.new()
	holder.environment = _air
	add_child(holder)


## Plain daylight, unless the course asks for a sky of its own.
func _light_course() -> void:
	var sky: Dictionary = course.data.get("sky", {})
	var pick := func(key: String, plain: String) -> Color: return Color.from_string(str(sky.get(key, plain)), Color(plain))
	_air.background_mode = Environment.BG_COLOR if sky.is_empty() else Environment.BG_SKY
	_air.background_color = Color("c9d6de")
	_air.ambient_light_color = pick.call("ambient", "dfe6ee")
	_air.ambient_light_energy = float(sky.get("ambient_energy", 0.38))
	_sun.light_color = pick.call("sun", "ffffff")
	_sun.light_energy = float(sky.get("sun_energy", 0.72))
	_sun.rotation_degrees = Piece.to_vector(sky.get("sun_turn"), Vector3(-52, -38, 0))
	_sun.directional_shadow_max_distance = float(sky.get("shadows", 90.0))
	if sky.is_empty():
		return
	var paint := ProceduralSkyMaterial.new()
	paint.sky_top_color = pick.call("top", "4a7ab0")
	paint.sky_horizon_color = pick.call("horizon", "c9d6de")
	paint.sky_curve = 0.09
	paint.ground_horizon_color = paint.sky_horizon_color
	paint.ground_bottom_color = pick.call("bottom", "8a9aa8")
	paint.sun_angle_max = 6.0
	_air.sky = Sky.new()
	_air.sky.sky_material = paint


func _build_world() -> void:
	var data := files.read()
	var ready_made := _take_ahead(data)
	if course:
		peek.clear()
		remove_child(course)
		course.queue_free()
	var early := ready_made != null and ready_made.is_inside_tree()
	if ready_made:
		course = ready_made
		course.visible = true
		course.process_mode = Node.PROCESS_MODE_INHERIT
		if not early:
			add_child(course)
	else:
		_drop_ahead()
		course = _new_course()
		add_child(course)
		course.apply(data)
	sounds.enter(files.current)
	crowd.forget()
	_light_course()
	if early:
		for piece: Piece in course.pieces.values():
			for each in piece.get_children():
				if each.has_method("lit"):
					each.call("lit")
	_check_club()


func _new_course() -> Course:
	var made := Course.new()
	made.gadget_folder = files.folder.path_join("gadgets")
	made.ball_holed.connect(_on_holed)
	made.problem.connect(_on_problem)
	made.boom.connect(func(at: Vector3, explosive: bool) -> void:
		sounds.play("boom" if explosive else "smash", _loudness(at), randf_range(0.85, 1.15))
		if game_round:
			game_round.smashed()
		if explosive:
			_rumble(0.9, 0.35))
	made.cannon_fired.connect(func(at: Vector3) -> void:
		sounds.play("boom", _loudness(at), 1.5)
		_rumble(0.7, 0.25))
	made.burned.connect(_on_burned)
	made.lost.connect(_on_lost)
	made.whoosh.connect(func(at: Vector3) -> void: sounds.play("holed", _loudness(at) * 0.6, 1.6))
	made.shifted.connect(_keep_ball_safe.bind(false))
	made.dice.randomize()
	return made


## Puts the next hole together out of sight, one piece at a time, while everyone looks at
## the scores or is on their way. Only for a ride that asks for it with `ahead`: the pieces of
## the hole it goes to have to manage without being in the game yet.
func _start_ahead(what: Node) -> void:
	_drop_ahead()
	if what == null or not what.get("ahead"):
		return
	var data := files.data_of(str(what.get("to")))
	if data.is_empty():
		return
	_ahead = _new_course()
	_ahead.data = data
	_ahead_for = str(what.get("to"))
	_ahead_early = what.get("changes_over") == true
	_ahead_left = data.pieces.duplicate()
	_ahead_wait = AHEAD_AFTER


func _run_ahead(delta: float) -> void:
	if _ahead == null or _ahead_left.is_empty():
		return
	_ahead_wait -= delta
	if _ahead_wait <= 0.0:
		_ahead_wait = AHEAD_GAP
		_ahead.add_piece(_ahead_left.pop_front())
		if _ahead_left.is_empty() and _ahead_early:
			# In the game but out of sight and standing still, so that it can take over in a blink.
			_ahead.visible = false
			_ahead.process_mode = Node.PROCESS_MODE_DISABLED
			add_child(_ahead)


## Halfway through a ride: the hole they left goes, and the next one is there. The ride
## itself is part of the old one, which stays until it's over.
func _change_over() -> void:
	if _ahead == null or not _ahead.is_inside_tree() or _changed:
		return
	_changed = true
	# Nobody is playing, and the next hole shouldn't think so.
	for each in get_tree().get_nodes_in_group("balls"):
		each.remove_from_group("balls")
		_sat_out.append(each)
	var riding := Piece.owner_of(ride._what)
	for piece: Piece in course.pieces.values():
		if piece != riding and piece.visible:
			piece.visible = false
			piece.process_mode = Node.PROCESS_MODE_DISABLED
			_gone.append(piece)
	_ahead.visible = true
	_ahead.process_mode = Node.PROCESS_MODE_INHERIT


## The ride ended early, or it is over. `again` if everyone is still on the hole they left.
func _change_done(again: bool) -> void:
	if not _changed:
		return
	_changed = false
	for each: Variant in _sat_out:
		if is_instance_valid(each):
			each.add_to_group("balls")
	_sat_out.clear()
	if again:
		for each: Variant in _gone:
			if is_instance_valid(each):
				each.visible = true
				each.process_mode = Node.PROCESS_MODE_INHERIT
		_drop_ahead()
	_gone.clear()


## The hole that was put together, if it is the one that is wanted and nothing in it has changed.
func _take_ahead(data: Dictionary) -> Course:
	if _ahead == null or _ahead_for != files.current or _ahead.data != data:
		return null
	while not _ahead_left.is_empty():
		_ahead.add_piece(_ahead_left.pop_front())
	var made := _ahead
	_ahead = null
	_change_done(false)
	return made


func _drop_ahead() -> void:
	_change_done(true)
	if _ahead:
		_ahead.free()
	_ahead = null
	_ahead_left.clear()


## It isn't in the game, so nothing else would clear it away.
func _exit_tree() -> void:
	_drop_ahead()


func _practice_ball() -> void:
	ball = _new_ball(Color("fbfaf5"))
	ball.impacted.connect(_on_impact)


func _new_ball(color: Color) -> Ball:
	var made := Ball.new()
	made.color = color
	made.look = practice_look
	add_child(made)
	ball_made.emit(made)
	return made


## Shows which way you are aiming, and nothing else: it is always the same length
## and carries straight on through walls, where it is only faint.
func _build_aim_line() -> Node3D:
	var line := Node3D.new()
	add_child(line)
	for faint: bool in [false, true]:
		var strip := PlaneMesh.new()
		strip.size = Vector2(LINE_WIDTH, LINE_END - LINE_START)
		var look := ShaderMaterial.new()
		look.shader = Shader.new()
		look.shader.code = AIM_LINE.replace("MODES", "depth_test_disabled" if faint else "depth_draw_never")
		look.set_shader_parameter("strength", 0.3 if faint else 1.0)
		# After everything else that is see-through. A wall that fades can be one piece with the
		# floor, which would cover the line.
		look.render_priority = Material.RENDER_PRIORITY_MAX
		var shown := Build.mesh(line, strip, Vector3(0, 0, -(LINE_START + LINE_END) / 2.0), look)
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return line


func _apply_gravity() -> void:
	# Planets do their own pulling.
	PhysicsServer3D.area_set_param(
		get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY, 0.0 if course.has_planets() else Tuning.value("gravity"))


# --- Changes while you play ----------------------------------------------

func _on_course_changed(data: Dictionary) -> void:
	if game_round:
		# Not in the middle of a hole. The next one reads the files again anyway.
		return
	if editor.holding():
		# Don't pull the course out from under what is being carried. Putting it
		# down reads the file again.
		hud.toast("The course changed. You'll see it when you put that down.", 2.0)
		return
	var changed := show_course(data)
	if changed.is_empty():
		return
	hud.toast("Updated: %s" % ", ".join(changed) if changed.size() < 4
		else "Updated %d things." % changed.size(), 2.0)


## Puts a new version of the course in place around the ball.
func show_course(data: Dictionary) -> PackedStringArray:
	var changed := course.apply(data)
	_apply_gravity()
	_light_course()
	_check_club()
	if not changed.is_empty():
		_keep_ball_safe()
	return changed


## Puts away a club that this course does not have.
func _check_club() -> void:
	if not course.has_club("wedge"):
		club = Club.PUTTER
	elif not course.has_club("putter"):
		club = Club.WEDGE


## Reads the course again, for anything that was missed.
func catch_up() -> void:
	var data := files.read()
	if not data.is_empty():
		show_course(data)


func _on_gadgets_changed() -> void:
	_drop_ahead()
	if game_round:
		return
	course.refresh_gadgets()
	_keep_ball_safe()
	hud.toast("Gadgets updated.", 1.5)


func _on_problem(text: String) -> void:
	files.write_log("Problem: " + text)
	if hud:
		hud.toast(text, 4.0)


func _open_course(course_name: String) -> void:
	_leave_menu()
	_drop_round()
	_go_to_course(course_name)
	_welcome()


func _go_to_course(course_name: String) -> void:
	files.open_course(course_name)
	state = State.AIMING
	camera.orbit = 0.0
	_last_numbers = ""
	_departure = null
	rebuild_course()
	go_to_spot(0)
	camera.snap_to(ball.global_position)


## From the menu, a course shows itself off first.
func _pick_course(course_name: String) -> void:
	_leave_menu()
	_drop_round()
	# The rides that carry straight on into the next hole need that one drawn as well.
	await _draw_first(files.chain_from(course_name))
	_open_course(course_name)
	start_tour()


## Flies round the course before handing over. Nothing else happens until it ends.
## After a ride there is no need, since it ends at the tee.
func start_tour(small := "") -> void:
	if not tour.on and not ride.active:
		_end_tour()
		return
	_aim_line.visible = false
	_marker.visible = false
	hud.visible = false
	camera.yaw = aim_yaw
	camera.settle_behind(ball)
	camera.watch(ball, 1.0)
	if ride.active:
		ride.land(camera)
		_see_through(0.0, true)
		return
	tour.start(course, camera, small)


## Lets the course carry everyone off, and calls `then` when they are there.
func set_off(what: Node, title: String, small: String, then: Callable) -> void:
	_aim_line.visible = false
	hud.visible = false
	if what.get("changes_over") and not what.is_connected("halfway", _change_over):
		what.connect("halfway", _change_over, CONNECT_ONE_SHOT)
	ride.start(what, title, small, then)


## By yourself, it leaves shortly after your ball goes in.
func _run_departure(delta: float) -> void:
	if _departure == null:
		return
	if not is_instance_valid(_departure) or not _departure.is_inside_tree():
		_departure = null
		ball.visible = true
		return
	if state != State.HOLED:
		# You went for another go, so everyone gets off again.
		var piece := Piece.owner_of(_departure)
		_departure = null
		ball.visible = true
		if piece and piece.is_inside_tree():
			course.add_piece(piece.data)
		return
	if menu.active or editor.active or hud.panel_open() or ride.active:
		return
	_leaves_in -= delta
	if _leaves_in > 0.0:
		return
	var what := _departure
	var to := str(what.get("to"))
	_departure = null
	set_off(what, files.title(to), "Next hole" if to else "", _arrive_alone.bind(to))


func _arrive_alone(to: String) -> void:
	ball.visible = true
	if to.is_empty():
		ride.stop(camera)
		hud.visible = true
		go_to_spot(0)
		return
	_go_to_course(to)
	start_tour()


func _end_tour() -> void:
	hud.visible = true
	if not game_round:
		_welcome()


func rebuild_course() -> void:
	# A ride has just stopped at the new tee, and carries straight on from there. The
	# first time that would mean a long wait halfway, so then there is a cut after all.
	if not ride.active or not _is_drawn(files.current):
		cover.drop()
	_build_world()
	_apply_gravity()
	for each in _extras:
		if is_instance_valid(each):
			each.queue_free()
	_extras.clear()


# --- Playing a round -----------------------------------------------------

func start_round(options: Dictionary) -> void:
	_leave_menu()
	_drop_round()
	round_options = options
	_save_options()
	await _draw_first(options.holes)
	ball.queue_free()
	_marker.visible = false
	game_round = Round.new()
	add_child(game_round)
	var playing := options.duplicate()
	playing.names = (options.names as Array).slice(0, int(options.players))
	game_round.begin(self, playing)


## Gets every new hole of a round drawn once before it starts, so that nobody has to wait
## between holes, and the rides can carry straight on.
func _draw_first(holes: Array) -> void:
	if not cover.can_draw():
		return
	var fresh := holes.filter(func(hole: String) -> bool: return not _is_drawn(hole))
	# Only the first one is covered by opening it.
	if fresh.is_empty() or fresh == holes.slice(0, 1):
		return
	var before := files.current
	cover.keep = true
	for i in fresh.size():
		files.open_course(fresh[i], false)
		cover.say("Hole %d of %d" % [i + 1, fresh.size()])
		cover.drop()
		_build_world()
		go_to_spot(0)
		camera.snap_to(ball.global_position)
		await cover.drawn
	cover.keep = false
	files.open_course(before, false)


## A hole counts as new again when the game or any of its files change.
func _hole_key(hole: String) -> String:
	return "%s %s" % [files.print_of(hole), _build_and_card()]


func _build_and_card() -> String:
	return "%s %s %s" % [ProjectSettings.get_setting("application/config/version"),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()]


func _is_drawn(hole: String) -> bool:
	return not cover.can_draw() or _drawn.get(hole) == _hole_key(hole)


func _remember_drawn() -> void:
	_remember(files.current, _hole_key(files.current))


## The island behind the menus holds the game up the first time as well. Once it is made
## and filled, but before there is a picture of it.
func _draw_isle(isle: Isle) -> void:
	if not cover.can_draw():
		return
	var key := _build_and_card()
	isle.draw_first(_drawn.get("the island") == key)
	cover.wait_for(isle.warmup)
	await isle.warmup.finished
	_remember("the island", key)


func _remember(what: String, key: String) -> void:
	if _drawn.get(what) == key:
		return
	_drawn[what] = key
	var file := FileAccess.open(DRAWN_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(_drawn))


## Back to testing by yourself, without finishing.
func _drop_round() -> void:
	if game_round == null:
		return
	game_round.hide_board()
	hud.clear()
	hud.turn.rows = []
	game_round.clear()
	remove_child(game_round)
	game_round.queue_free()
	game_round = null
	_practice_ball()
	timed_out = false
	state = State.AIMING


func end_round() -> void:
	_drop_round()
	_open_course(files.current)
	open_menu(false)


## Leaves the ball alone unless the change buried it or took away the ground.
## `edited` is false when something fell as part of the game. Then it only matters
## if that landed on the ball: one in the air or in a cannon carries on.
func _keep_ball_safe(edited := true) -> void:
	# New pieces join the physics on the next step.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if game_round:
		for each in game_round.balls():
			if each != ball and not each.held and _blocked(each.global_position):
				each.place(_nearest_safe(each.global_position, each.up), each.up)
	if not edited and (ball.held or not _blocked(ball.global_position)):
		if not ball.held:
			ball.unsettle()
		return
	if ball.held and state != State.PLACING and state != State.HOLED:
		# Whatever was holding it, such as a cannon, has just been replaced.
		ball.release(Vector3.ZERO)
	if state == State.PLACING or state == State.HOLED:
		return
	var at := ball.global_position
	if not _blocked(at) and _ground_below(at, ball.up, 80.0):
		ball.unsettle()
		return
	var safe := _nearest_safe(at, ball.up)
	ball.place(safe, ball.up)
	if not game_round:
		state = State.AIMING
	camera.snap_to(safe)
	hud.toast("Moved your ball out of the way.", 2.0)


func _blocked(at: Vector3) -> bool:
	var probe := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = Ball.RADIUS * 0.7
	probe.shape = shape
	probe.transform.origin = at
	probe.collision_mask = Build.SOLID
	return not get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty()


func _ground_below(at: Vector3, up: Vector3, reach: float) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(at, at - up * reach, Build.SOLID)
	return get_world_3d().direct_space_state.intersect_ray(ray)


## The closest open ground to stand on, looking in wider and wider circles.
func _nearest_safe(at: Vector3, up: Vector3) -> Vector3:
	var best := Vector3.INF
	for ring: float in [0.0, 0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 9.0, 13.0, 18.0, 25.0, 35.0, 50.0]:
		if best.distance_to(at) <= ring:
			break
		for i in (1 if ring == 0.0 else 16):
			var beside := at + Vector3(ring, 0, 0).rotated(Vector3.UP, TAU * i / 16.0)
			if ball.planet:
				beside = at + Planet.facing(up) * (beside - at)
			for start: float in [0.0, 3.0, 12.0]:
				var ground := _ground_below(beside + up * start, up, start + 30.0)
				if ground.is_empty() or not _open_ground(ground.position, ground.normal, up):
					continue
				var stand: Vector3 = ground.position + up * (Ball.RADIUS + 0.02)
				if stand.distance_to(at) < best.distance_to(at):
					best = stand
	if best != Vector3.INF:
		return best
	return course.spot(0).at


## Flat, with room for the ball, and not just the top of a wall.
func _open_ground(at: Vector3, normal: Vector3, up: Vector3) -> bool:
	if normal.dot(up) < 0.95 or _blocked(at + up * (Ball.RADIUS + 0.02)):
		return false
	var across := Planet.facing(up) if ball.planet else Basis.IDENTITY
	for way: Vector3 in [across.x, -across.x, across.z, -across.z]:
		if _ground_below(at + way * 0.6 + up * 0.3, up, 0.6).is_empty():
			return false
	return true


func _show_pins(pins: Array) -> void:
	for old in _pins.get_children():
		old.queue_free()
	for pin: Variant in pins:
		if not pin is Dictionary or not pin.get("at") is Array:
			continue
		var at := Piece.to_vector(pin.at, Vector3.ZERO)
		Build.mesh(_pins, Build.cylinder_mesh(0.04, 2.0), at + Vector3(0, 1, 0), Build.material(NoteMode.PIN, 0.6))
		var words := "Pin %s" % pin.get("label", "")
		if pin.has("text"):
			words += "\n" + str(pin.text)
		var sign_text := Build.label(_pins, at + Vector3(0, 2.4, 0), words, 56)
		sign_text.modulate = NoteMode.PIN


## Starts the game again in its new version, and carries on from the same place.
func restart() -> void:
	if game_round:
		hud.toast("Finish the round first, or leave it from the menu.", 2.5)
		return
	var file := FileAccess.open(RESUME_PATH, FileAccess.WRITE)
	if file:
		var at := ball.global_position
		file.store_string(JSON.stringify({
			"course": files.current, "when": Time.get_unix_time_from_system(), "at": [at.x, at.y, at.z],
			"upside_down": ball.up.y < 0.0, "yaw": aim_yaw, "loft": loft, "club": club, "shots": shots, "thought": thought, "timed_out": timed_out}))
		file.close()
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	get_tree().quit()


func _resume() -> bool:
	if not FileAccess.file_exists(RESUME_PATH):
		return false
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(RESUME_PATH))
	DirAccess.remove_absolute(RESUME_PATH)
	if not saved is Dictionary or Time.get_unix_time_from_system() - float(saved.get("when", 0)) > 60.0:
		return false
	if saved.get("course", files.current) != files.current:
		return false
	aim_yaw = saved.yaw
	loft = saved.loft
	club = int(saved.club) as Club
	_check_club()
	ball.place(Piece.to_vector(saved.at, course.spot(0).at), Vector3.DOWN if saved.upside_down else Vector3.UP)
	shots = int(saved.shots)
	thought = float(saved.get("thought", 0.0))
	timed_out = saved.get("timed_out", false)
	if timed_out:
		state = State.HOLED
	camera.snap_to(ball.global_position)
	hud.toast("New version. Carry on.", 2.0)
	return true


# --- Shots ---------------------------------------------------------------

func aim_direction() -> Vector3:
	var forward := ball.ahead(aim_yaw)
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


## Somebody on another device sees everything a little late. Their shot counts as made when
## they saw it: with the aim and the power that they had on their screen, and with everything
## that runs on the course's clock where it was. Loose things stay where they are.
func _as_they_saw() -> void:
	if behind <= 0.0:
		return
	var then := Engine.get_physics_frames() - roundi(behind * Engine.physics_ticks_per_second)
	for i in range(-1 if _decided == ball else _seen.size() - 1, -1, -1):
		if _seen[i].at <= then:
			if _seen[i].slider > 0.0:
				slider = _seen[i].slider
				aim_yaw = _seen[i].yaw
				loft = _seen[i].loft
			break
	for each: Ball in get_tree().get_nodes_in_group("balls"):
		# What carries a ball can't jump back without it.
		if not each.held and _ground_below(each.global_position, each.up, 1.0).get("collider") is AnimatableBody3D:
			return
	course.rewind(behind)


## From a touch screen: so many degrees further to the right, and this much power. Less than
## nothing means that the power stays as it is.
func decide(right: float, power: float) -> void:
	if state != State.AIMING or menu.active or editor.active or hud.panel_open():
		return
	_decided = ball
	if right != 0.0:
		_aimed = true
		aim_yaw = wrapf(aim_yaw - right * _flipped(), -180.0, 180.0)
	if power >= 0.0:
		slider = clampf(power, 0.0, 1.0)


## Also from a touch screen: so many degrees further up, and this many times twice as close.
func look_about(up: float, closer: float) -> void:
	if menu.active or editor.active or hud.panel_open():
		return
	camera.look(Vector2(0.0, -up), pow(2.0, -clampf(closer, -4.0, 4.0)) - 1.0)


func _flipped() -> float:
	return -1.0 if ball.up.y < 0.0 and not ball.planet else 1.0


func hit_ball() -> void:
	if slider <= 0.0:
		hud.toast("Give it some power first. %s." % {"pad": "Left stick, to the right", "keys": "Hold D", "touch": "Slide the bar"}[playing_with()], 2.0)
		hud.power_bar.nudge()
		return
	_as_they_saw()
	_before = {
		"at": ball.global_position, "up": ball.up, "north": ball.north, "yaw": aim_yaw,
		"loft": loft, "slider": slider, "club": club, "shots": shots}
	_lost_since_hit = false
	panic = PANIC_TIME
	var under := _ground_below(ball.global_position, ball.up, 1.0)
	if not under.is_empty() and not under.collider is Contraptions.Blinker and (under.collider is Planet or not under.collider is AnimatableBody3D):
		_firm = _before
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
	_seen.clear()
	_decided = null
	slider = 0.0
	camera.orbit = 0.0
	sounds.putt(speed / full)
	sounds.shot()
	crowd.hit()
	_rumble(0.2 + 0.6 * speed / full, 0.12)
	if game_round:
		game_round.live = true


func retake() -> void:
	if _before.is_empty() or game_round:
		return
	aim_yaw = _before.yaw
	loft = _before.loft
	slider = 0.0
	club = _before.club
	shots = _before.shots
	panic = PANIC_TIME
	timed_out = false
	ball.place(_before.at, _before.up, _before.get("north", Vector3.ZERO))
	state = State.AIMING


func repeat_shot() -> void:
	if _before.is_empty() or game_round:
		return
	var same: float = _before.slider
	retake()
	slider = same
	hit_ball()


func _finish_shot() -> void:
	state = State.AIMING
	crowd.forget()
	var flat := ball.global_position - _from
	flat.y = 0.0
	_last_numbers = "Last shot: %.1f m in %.1f s" % [flat.length(), _time]
	if _carry >= 0.0:
		_last_numbers += "\nFirst bounce at %.1f m, %.1f m high" % [_carry, _peak]
	if game_round and game_round.live:
		game_round.shot_done()


func _lost_ball(which: Ball, why := "Gone. One stroke penalty.") -> void:
	if game_round and not (which == ball and game_round.live):
		game_round.lost_for_free(which)
		return
	if which != ball:
		_extras.erase(which)
		which.queue_free()
		return
	if state == State.HOLED and not timed_out:
		return
	sounds.play("lost", 0.8)
	if which == ball and state == State.ROLLING:
		crowd.lost()
	if state == State.PLACING:
		return
	# If the place you hit from has gone too, go back to one that is still there.
	var back := _firm if _lost_since_hit or _before.is_empty() else _before
	if timed_out:
		pass
	elif _lost_since_hit:
		hud.toast("Gone again. That one's free.")
	else:
		shots += 1
		hud.toast(why)
	_lost_since_hit = true
	if back.is_empty():
		ball.place(course.spot(0).at)
	else:
		ball.place(back.at, back.up, back.get("north", Vector3.ZERO))
		if ball.planet:
			aim_yaw = back.get("yaw", aim_yaw)
	if not timed_out:
		state = State.AIMING
	if game_round:
		game_round.shot_done()


func _on_burned(which: Ball) -> void:
	if is_instance_valid(which) and which.is_inside_tree():
		_lost_ball.call_deferred(which, "Straight in the lava. One stroke penalty.")


func _on_lost(which: Ball, why: String) -> void:
	if is_instance_valid(which) and which.is_inside_tree():
		_lost_ball.call_deferred(which, why)


func _on_holed(which: Ball) -> void:
	if game_round:
		game_round.holed(which)
		return
	if which != ball:
		hud.toast("That one's not yours, but well done.")
		return
	if state == State.HOLED or state == State.PLACING:
		return
	state = State.HOLED
	# End the ball's motion after the cup's physics callback has finished.
	which.hold.call_deferred()
	ball_holed.emit(which.look, which.global_position, which.up)
	sounds.cup(shots)
	crowd.holed(shots, true)
	_rumble(0.6, 0.5)
	var line := Verdicts.score(shots)
	var say := Verdicts.holed(shots, shots > 0)
	hud.turn.tell({"name": menu.purse.names[0], "color": ball.color, "headline": line, "line": say})
	_departure = Ride.find_any(course, files.names())
	if _departure:
		_leaves_in = LEAVES_AFTER
		_start_ahead(_departure)
		ball.visible = false
		_departure.call("board", ball.color, ball.global_position)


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
	var forward := ball.ahead(aim_yaw)
	extra.place(ball.global_position + forward * 2.5 + ball.up * 1.0, ball.up)
	_extras.append(extra)


# --- The shot clock ------------------------------------------------------

## Some courses, such as the sandbox, never have one.
func has_clock() -> bool:
	return (game_round.clock if game_round else clock_on) and course.data.get("clock", true)


## Only true while it is up to you: not while anything is still rolling, and not
## in the menu, the sliders or the editor. Drawing a note stops the whole game.
func thinking() -> bool:
	return (has_clock() and state == State.AIMING and ball.settled
		and not menu.active and not editor.active and not hud.panel_open() and not tour.active and not ride.active)


func time_left() -> float:
	return maxf(0.0, THINKING_TIME - thought)


func _run_clock(delta: float) -> void:
	if not thinking():
		return
	if time_left() <= 0.0:
		_run_panic(delta)
		return
	var before := ceili(time_left())
	thought += delta
	var now := ceili(time_left())
	if now != before and now <= HURRY:
		sounds.play("tick", 0.8, 0.7 if now > 0 else 0.4)
	if now == 0:
		_out_of_time()


func _out_of_time() -> void:
	panic = PANIC_TIME
	hud.toast("Out of time. %d seconds a shot from here." % int(PANIC_TIME), 3.0)


func _run_panic(delta: float) -> void:
	var before := ceili(panic)
	# Whoever sees it late gets that much longer.
	panic = maxf(-behind, panic - delta)
	if ceili(panic) != before:
		sounds.play("tick", 1.0, 1.0 + 0.15 * (PANIC_TIME - panic))
		_rumble(0.3, 0.08)
	if panic <= -behind:
		_too_slow()


func _too_slow() -> void:
	timed_out = true
	state = State.HOLED
	slider = 0.0
	shots += TOO_SLOW
	sounds.play("lost", 1.0)
	_rumble(0.8, 0.5)
	hud.toast("Too slow. Plus %d, and that's your hole over on %d." % [TOO_SLOW, shots], 6.0)
	if game_round:
		game_round.out_of_time()


func _switch_clock(on: bool) -> void:
	clock_on = on
	_save_options()


func _save_options() -> void:
	var file := FileAccess.open(OPTIONS_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"testing_clock": clock_on, "round": round_options}))


func _load_options() -> void:
	if not FileAccess.file_exists(OPTIONS_PATH):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(OPTIONS_PATH))
	if not saved is Dictionary:
		return
	if saved.get("testing_clock") is bool:
		clock_on = saved.testing_clock
	if saved.get("round") is Dictionary:
		round_options = saved.round


# --- Moving the ball -----------------------------------------------------

func go_to_spot(index: int) -> void:
	_spot = posmod(index, maxi(1, course.spot_count()))
	var spot := course.spot(_spot)
	aim_yaw = spot.yaw
	if state == State.PLACING:
		_place_at = spot.at
		hud.toast(spot.name, 1.2)
	else:
		_drop_ball(spot.at)


func start_from(at: Vector3, yaw: float) -> void:
	aim_yaw = yaw
	camera.orbit = 0.0
	_drop_ball(at)
	camera.snap_to(at)


func _start_placing() -> void:
	if ball.up.y < 0.0:
		ball.up = Vector3.UP
	_place_at = ball.global_position
	state = State.PLACING
	ball.hold()


func _drop_ball(at: Vector3) -> void:
	var up := course.up_at(at)
	ball.place(at + up * 0.1, up)
	if ball.planet:
		camera.settle_behind(ball)
	shots = 0
	thought = 0.0
	panic = PANIC_TIME
	timed_out = false
	slider = 0.0
	_before = {}
	_firm = {"at": at + up * 0.1, "up": up, "north": ball.north, "yaw": aim_yaw}
	_lost_since_hit = false
	state = State.AIMING


func _place_ball(delta: float, move: Vector2) -> void:
	var facing := deg_to_rad(aim_yaw + camera.orbit)
	var travel := Vector3(move.x, 0, move.y).rotated(Vector3.UP, facing)
	var pace := 6.0 if Input.is_action_pressed("fine") else 26.0
	_place_at += travel * pace * delta
	var inside := course.area().grow(-1.0)
	_place_at.x = clampf(_place_at.x, inside.position.x, inside.end.x)
	_place_at.z = clampf(_place_at.z, inside.position.y, inside.end.y)
	# Follow the ground from a little above, and if there is none look from the sky.
	for above: float in [_place_at.y + 6.0, 90.0]:
		var top := Vector3(_place_at.x, above, _place_at.z)
		var ray := PhysicsRayQueryParameters3D.create(top, Vector3(top.x, -12.0, top.z), Build.SOLID | Build.LOOSE)
		ray.exclude = [ball.get_rid()]
		ray.hit_from_inside = true
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.normal != Vector3.ZERO:
			_place_at.y = hit.position.y + Ball.RADIUS
			break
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
	if cover.down():
		return
	if broadcast and event.device == broadcast.PAD:
		# Somebody else's, from their own screen. Says nothing about what is in use here.
		pass
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		_using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_using_pad = false
	if event.is_action_pressed("restart") and not event.is_echo():
		restart()
	elif menu.active:
		return
	elif tour.active or ride.active:
		var pressed := (event is InputEventJoypadButton or event is InputEventKey or event is InputEventMouseButton) \
			and event.is_pressed() and not event.is_echo()
		if pressed and not (event is InputEventKey and event.physical_keycode == KEY_F11):
			if tour.active:
				tour.skip()
			else:
				ride.skip()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("note") and not hud.panel_open():
		notes.open()
		get_viewport().set_input_as_handled()
	elif game_round and (event.is_action_pressed("editor") or event.is_action_pressed("tuning")):
		# The pad's way to the menu goes through the sliders, which are only for testing.
		if event.is_action_pressed("tuning"):
			open_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("editor") and not hud.panel_open():
		toggle_editor()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("leave"):
		if editor.active:
			toggle_editor()
		elif hud.panel_open():
			hud.toggle_panel()
		else:
			open_menu()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tuning") and not editor.active:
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
	_run_clock(delta)
	_run_departure(delta)
	sounds.roll(ball.rest_speed if ball.grounded and state == State.ROLLING and not ball.held else 0.0, delta)
	if state == State.ROLLING:
		crowd.step(delta)
		_time += delta
		_peak = maxf(_peak, (ball.global_position - _from).dot(ball.up))
		if ball.settled and _time > 0.3:
			_finish_shot()
	elif state == State.AIMING:
		# Only what this player has had on the screen, in one go.
		if _seen and (_seen[-1].ball != ball or _seen[-1].at < Engine.get_physics_frames() - 1):
			_seen.clear()
		_seen.append({"ball": ball, "at": Engine.get_physics_frames(), "yaw": aim_yaw, "loft": loft, "slider": slider})
		if _seen.size() > Engine.physics_ticks_per_second / 2:
			_seen.pop_front()
		# The course can carry the ball off while you are still thinking.
		if ball.held or (not ball.settled and ball.rest_speed > 2.5):
			_from = ball.global_position
			_time = 0.0
			_carry = -1.0
			_airborne = false
			state = State.ROLLING
	var all: Array = game_round.balls() if game_round else [ball] + _extras.duplicate()
	for each: Variant in all:
		if is_instance_valid(each) and _is_lost(each):
			_lost_ball(each, "Still going round. Call that one lost." if each.adrift > course.lost_after() else "Gone. One stroke penalty.")


func _is_lost(which: Ball) -> bool:
	var at := which.global_position
	if which.adrift > course.lost_after() and not which.held:
		return true
	return is_out(at)


## Whether a ball there is off the course.
func is_out(at: Vector3) -> bool:
	return not course.area().grow(8.0).has_point(Vector2(at.x, at.z)) or at.y < course.lost_below() or at.y > course.lost_above()


func toggle_editor() -> void:
	if editor.active:
		editor.close()
	elif state == State.PLACING:
		hud.toast("Put the ball down first.", 1.2)
	else:
		slider = 0.0
		editor.open()


## Who is up, by number, or -1.
func turn_now() -> int:
	if game_round == null or game_round.hole < 0 or menu.active or tour.active or ride.active or state == State.BOARD:
		return -1
	return game_round.now


func turn_device() -> String:
	return game_round.current().device if turn_now() >= 0 else ""


func using_pad() -> bool:
	return _using_pad


## What whoever is up plays with, for the hints: "pad", "keys" or "touch".
func playing_with() -> String:
	if broadcast and turn_device() != "":
		return broadcast.plays_with(turn_device())
	return "pad" if _using_pad else "keys"


## Clears what hides the ball, also while a tour or a ride comes down to it.
func _see_through(delta: float, at_once := false) -> void:
	var eye: Camera3D = camera
	var at: Variant = ball.global_position
	if ride.active:
		eye = ride
		if not ride.landing:
			at = ride.in_sight()
	elif tour.active:
		eye = tour
		if not tour.landing:
			at = null
	var on := at != null and not menu.active and not editor.active
	peek.run(course, eye, at if on else ball.global_position, ball.up, on, delta, at_once)


func _process(delta: float) -> void:
	_see_through(delta)
	_run_ahead(delta)
	if menu.active:
		_show_off(delta)
		return
	if tour.active or ride.active:
		_mouse_look = Vector2.ZERO
		_mouse_zoom = 0.0
		camera.watch(ball, delta)
		if tour.active:
			# Not a second further on because the course took that long to build.
			tour.run(minf(delta, 0.05), _using_pad)
		elif ride.run(delta, _using_pad):
			_end_tour()
		return
	if editor.active:
		editor.run(delta)
	if editor.active:
		_aim_line.visible = false
		hud.power_bar.visible = false
		hud.set_help(editor.help_text(_using_pad))
		return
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
		aim_yaw = wrapf(aim_yaw - signf(aim.x) * aim.x * aim.x * 95.0 * pace * _flipped() * delta, -180.0, 180.0)
		if absf(aim.x) > 0.3:
			_aimed = true
			_decided = null
		if club == Club.WEDGE:
			loft = clampf(loft - signf(aim.y) * aim.y * aim.y * 50.0 * pace * delta, MIN_LOFT, MAX_LOFT)
		else:
			# With nothing to tilt, up and down looks over the course instead.
			camera.look(Vector2(0.0, aim.y * absf(aim.y) * 50.0 * delta), 0.0)

	camera.yaw = aim_yaw
	camera.watch(ball, delta, state == State.PLACING)
	if ball.planet:
		aim_yaw = wrapf(camera.yaw, -180.0, 180.0)
	_show()


## Behind the menu the course carries on, with the camera drifting to and fro.
func _show_off(delta: float) -> void:
	_aim_line.visible = false
	menu.set_pad(_using_pad)
	camera.yaw = aim_yaw + 20.0 * sin(Time.get_ticks_msec() * 0.00025)
	camera.watch(ball, delta)
	_mouse_look = Vector2.ZERO
	_mouse_zoom = 0.0


func _buttons() -> void:
	if game_round:
		if Input.is_action_just_pressed("hit"):
			if state == State.PASSING:
				game_round.ready_up()
			elif state == State.BOARD:
				game_round.carry_on()
			elif state == State.AIMING and ball.settled:
				hit_ball()
		return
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
		_check_club()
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
	_aim_line.visible = ready_to_hit
	_marker.visible = state == State.PLACING
	if ready_to_hit:
		var direction := aim_direction()
		_aim_line.global_position = ball.global_position
		var side := ball.up if absf(direction.dot(ball.up)) < 0.99 else Vector3.RIGHT
		_aim_line.look_at(ball.global_position + direction, side)
	hud.power_bar.fill = slider
	hud.power_bar.visible = state == State.AIMING and not hud.panel_open()
	var using := playing_with()
	hud.power_bar.pad = using == "pad"
	hud.power_bar.touch = using == "touch"
	var turn := hud.turn
	turn.pad = using == "pad"
	turn.touch = using == "touch"
	turn.ball_at = camera.unproject_position(ball.global_position)
	turn.aim_at = camera.unproject_position(ball.global_position + aim_direction() * LINE_END)
	if state in [State.AIMING, State.PASSING]:
		# Old news by now, and it would be in the way.
		turn.hush()
	turn.hint_aim(ready_to_hit and not _aimed and not hud.panel_open())
	if state == State.PASSING:
		var player := game_round.current()
		turn.away = menu.guests.title(player.device)
		turn.hand_over(player.name, player.color, player.goes < Round.LESSONS)
	else:
		turn.taken()

	match state:
		State.PLACING:
			hud.set_shot("Moving the ball")
		State.HOLED:
			hud.set_shot("" if game_round else "%s to go again from the tee" % _hit_button() + (", or wait for your lift" if _departure else ""))
		State.PASSING:
			hud.set_shot("")
		State.WATCHING:
			hud.set_shot("")
		State.BOARD:
			# The proper score screen says so itself.
			hud.set_shot("" if score_screen else "%s %s" % [_hit_button(), game_round.board_hint()])
		_:
			if club == Club.WEDGE:
				hud.set_shot("Wedge   %d° loft" % roundi(loft))
			else:
				hud.set_shot("")
	hud.set_numbers("" if game_round else "Shots: %d\n%s" % [shots, _last_numbers])
	if game_round:
		var rows: Array[Dictionary] = []
		if state != State.BOARD:
			rows = game_round.rows()
		turn.rows = rows
	hud.set_clock(time_left() if has_clock() and state != State.BOARD else -1.0, thinking(), state == State.PASSING)
	hud.set_panic(ceili(panic) if thinking() and time_left() <= 0.0 else 0)
	hud.set_help(_help_text())


func _hit_button() -> String:
	return "A" if _using_pad else "Space"


func _help_text() -> String:
	if game_round:
		# Their flag comes with everything they need.
		return ""
	if state == State.PLACING:
		if _using_pad:
			return "Left stick  move\nRight stick  turn\nD-pad left/right  jump between areas\nA  drop the ball here"
		return "WASD  move\nLeft/right arrows  turn\nQ/E  jump between areas\nSpace  drop the ball here"
	var both := course.has_club("wedge") and course.has_club("putter")
	var aiming := "aim and loft" if course.has_club("wedge") else "aim"
	if _using_pad:
		return "Left stick left/right  power\nRight stick  %s (hold LB for fine)\nA  hit\n%sB  retake the last shot\nY  move the ball\nRB  drop an extra ball\nLeft stick click  draw or pin\nRight stick click  editor\nD-pad  look around\nLT/RT  zoom\nMenu  main menu and sliders\nView  rebuild everything" % [aiming, "X  swap club\n" if both else ""]
	return "A/D  power\nArrow keys  %s (hold Shift for fine)\nSpace  hit\n%sR  retake the last shot\nF  move the ball\nB  drop an extra ball\nN  draw or pin\nV  editor\nRight mouse, wheel  look around\nTab  tuning sliders\nEsc  main menu\nBackspace  rebuild everything\nF11  full screen" % [aiming, "C  swap club\n" if both else ""]


func _loudness(at: Vector3) -> float:
	return clampf(1.2 - at.distance_to(ball.global_position) / 60.0, 0.1, 1.0)


func _rumble(strength: float, seconds: float) -> void:
	if _using_pad:
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, strength * 0.6, strength, seconds)
