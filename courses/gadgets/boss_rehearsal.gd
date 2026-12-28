extends Warmup
## Not a gadget: goes through the whole boss show once behind the black cover, right after the
## course itself has been drawn there. In the show the sun goes out, lamps come on and the floor
## opens, so nearly everything is drawn in ways that the graphics card hasn't met. The first time
## each of those can take seconds, and that would be in the middle of the music.
##
## Nothing is heard and nothing on the course moves. The show gets back everything that was changed.

## How many stretches of road have dropped away, so that the gates across them show.
const GONE := 3
## Nobody waits longer than this for it, in ms. What it learned is kept for the next time.
const PATIENCE := 90000

var show_: Node3D

var _moments: Array[Dictionary] = []
var _next_moment := 0
var _met := {}
var _whole := false
var _began := 0
## What it was all like before: [the thing, which of its settings, the value].
var _before: Array[Array] = []
var _singers: Array[Dictionary] = []
var _painted: Array[Array] = []
var _hidden: Array[Node3D] = []
var _moved: Array[GeometryInstance3D] = []


func _process(_delta: float) -> void:
	if not active:
		return
	var took := Time.get_ticks_msec() - _drawn_at
	_drawn_at = Time.get_ticks_msec()
	if took < SHORT:
		_at_once = mini(_at_once * 2, 64)
	elif took > LONG:
		_at_once = 1
	_undress()
	if _drawn_at - _began > PATIENCE:
		stop()
		return
	if _done < _jobs.size():
		_draw_some()
	elif not _whole:
		_whole = true
		for i in _all.size():
			_show(i, _shown[i])
	elif _next_moment < _moments.size():
		_set_scene(_moments[_next_moment])
		_next_moment += 1
	else:
		stop()
		return
	part = (_next_moment - 1.0 + (float(_done) / _jobs.size() if _jobs else 1.0)) / _moments.size()


## Starts from the state the course is in before anyone has played.
func rehearse() -> void:
	active = true
	_began = Time.get_ticks_msec()
	part = 0.0
	_at_once = 1
	var game: Sandbox = show_.game
	var root := game.get_viewport()
	for each: Object in [show_, show_.road, show_.giants, show_.look]:
		for about: Dictionary in each.get_property_list():
			if about.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not about.type in [TYPE_OBJECT, TYPE_CALLABLE]:
				_keep(each, about.name)
		_keep(each, "visible")
	for g: Dictionary in show_.giants.all:
		_singers.append(g.duplicate())
	for called: String in ["visible", "light_energy"]:
		_keep(game._sun, called)
	_keep(game.ball, "global_transform")
	for called: String in ["ambient_light_energy", "background_energy_multiplier"]:
		_keep(game._air, called)
	for called: String in ["positional_shadow_atlas_16_bits", "scaling_3d_scale"]:
		_keep(root, called)
	_dress()
	_plan()
	get_tree().paused = true
	_camera_before = root.get_camera_3d()
	_camera.fov = 75.0
	_camera.far = 600.0
	_camera.look_at_from_position(show_.to_global(Vector3(20, 60, 120)), show_.to_global(Vector3(0, 0, 10)))
	_camera.make_current()


func stop() -> void:
	if not active:
		return
	active = false
	_undress()
	for each in _hidden:
		if is_instance_valid(each):
			each.visible = true
	for each in _painted:
		if is_instance_valid(each[0]):
			each[0].set_surface_override_material(each[1], each[2])
	for each in _before:
		if is_instance_valid(each[0]):
			each[0].set(each[1], each[2])
	if is_instance_valid(show_.giants):
		for i in _singers.size():
			var g: Dictionary = show_.giants.all[i]
			g.clear()
			g.merge(_singers[i])
	for each in _all:
		if is_instance_valid(each) and each.is_inside_tree():
			RenderingServer.instance_set_visible(each.get_instance(), each.is_visible_in_tree())
	_all.clear()
	_jobs.clear()
	if is_instance_valid(_camera_before) and _camera_before.is_inside_tree():
		_camera_before.make_current()
	if is_inside_tree():
		get_tree().paused = false
	finished.emit()


func _exit_tree() -> void:
	stop()


func _keep(what: Object, called: String) -> void:
	var value: Variant = what.get(called)
	_before.append([what, called, value.duplicate() if value is Dictionary or value is Array else value])


## The nave as the show has it: paint that goes dark, and the far end away.
func _dress() -> void:
	var nave: Node3D = null
	for piece: Piece in show_.course.pieces.values():
		if piece.data.type == "green":
			_hidden.append(piece)
		for each in piece.get_children():
			if each.has_method("rolling"):
				_hidden.append(each)
			elif each.has_method("chair_at"):
				nave = each
	if nave:
		for shown: MeshInstance3D in nave.find_children("*", "MeshInstance3D", true, false):
			for i in shown.mesh.get_surface_count():
				_painted.append([shown, i, shown.get_surface_override_material(i)])
	show_._dress_nave()
	_hidden = _hidden.filter(func(each: Node3D) -> bool: return each.visible)


func _plan() -> void:
	var up: Array = show_.UP
	var add := func(t: float, more := {}) -> void:
		var one := {"t": t}
		one.merge(more)
		_moments.append(one)
	add.call(0.6, {"flash": 0.3})
	add.call(2.5)
	add.call(3.0, {"flash": 0.4})
	for i in 2:
		add.call(show_.CRASH + 0.1, {"flash": 1.0, "strike": 1.0, "pick": i})
	add.call(show_.CRASH + 3.5)
	for i in 4:
		add.call(up[i] - 1.0)
		add.call(up[i] + 1.0, {"flash": 0.35, "blast": 1.0})
		add.call(show_.ROADS[i] + 1.5)
	add.call(show_.FALL + 0.6, {"flash": 0.4, "blast": 1.0})
	add.call(show_.CHORD + 0.3, {"flash": 1.0, "strike": 1.0, "pick": 2, "blast": 2.0})
	add.call(show_.TOUR + 2.0, {"blast": 1.0})
	for i in 6:
		add.call(show_.PLAY + 4.0, {"stage": 2, "playing": true, "round_time": show_.PHRASE * (i + 0.5), "ball": i % 5, "clear": true})
	add.call(show_.PLAY + 4.0, {"stage": 2, "playing": true, "round_time": 0.0, "ball": 4, "gone": GONE, "clear": true})
	for won: float in [0.6, 3.0, 5.5, 8.0, 12.0]:
		add.call(show_.PLAY + 40.0, {"stage": 3, "playing": true, "won": won, "flash": 1.0 if won < 1.0 else 0.0, "strike": 1.0 if won < 1.0 else 0.0, "pick": 2, "blast": 1.5 if won < 1.0 else 0.2})


## Puts the show where it is at that moment, and finds what is new in it.
func _set_scene(moment: Dictionary) -> void:
	for each in _all:
		if is_instance_valid(each):
			RenderingServer.instance_set_visible(each.get_instance(), each.is_visible_in_tree())
	show_.stage = moment.get("stage", 0)
	show_.t = moment.t
	for called: String in ["playing", "round_time", "won", "flash", "strike", "pick", "blast"]:
		show_.set(called, moment.get(called, false if called == "playing" else 0))
	show_.back_to_day = smoothstep(7.2, 10.0, show_.won)
	show_.swapped = moment.t >= show_.CRASH
	for each in _hidden:
		each.visible = not show_.swapped
	show_.road.visible = true
	show_.giants.visible = true
	show_.look.visible = true
	show_.road.gone = moment.get("gone", 0)
	for k in show_.road.gone:
		show_.road._gone_at[k] = show_.course.clock - 1.0
	if moment.has("ball"):
		# The lamp that follows it lights whatever is there.
		show_.game.ball.global_position = show_.to_global(show_.road.corner(moment.ball) + Vector3.UP * 0.2)
	var down := smoothstep(6.0, 8.6, show_.won as float)
	show_._levels(0.0)
	show_._draw_moon(down)
	show_.road.draw(show_.t, show_.ROADS, show_.CHORD, down)
	show_.giants.draw(1.0, show_.global_transform * show_._bridge, show_.ball_at())
	show_.giants.small.visible = show_.won > 10.0
	show_.look.draw(1.0)
	_find_new(moment.get("clear", false))
	_whole = false
	for i in _all.size():
		_show(i, false)


func _find_new(clear: bool) -> void:
	_jobs.clear()
	_done = 0
	_all.assign(show_.game.find_children("*", "VisualInstance3D", true, false))
	_shown.clear()
	_is_light.clear()
	for each in _all:
		_shown.append(each.is_visible_in_tree())
		_is_light.append(each is Light3D)
	_find_lights(false)
	var sun: bool = show_.game._sun.visible
	for i in _all.size():
		var shape := _all[i] as GeometryInstance3D
		if shape == null:
			continue
		if clear and not show_.course.is_ancestor_of(shape):
			# What comes along with a ball, such as the line you aim by, seen or not. Under its lamp.
			if not shape is CPUParticles3D and _is_new(_met, shape, _looks(shape), ["by the ball"]):
				_jobs.append([shape, null, true])
			continue
		if not _shown[i]:
			continue
		var lights := _lights_on(shape)
		lights.append(sun)
		var looks := _looks(shape)
		if _is_new(_met, shape, looks, lights):
			_jobs.append([shape, null, false])
		if clear and shape is MeshInstance3D and show_.course.is_ancestor_of(shape):
			for look in looks:
				var window := Peek._see_through(look) if look else null
				if window and _is_new(_met, shape, [window] as Array[Material], lights):
					_jobs.append([shape, window, false])


## Only the lamps and a few new kinds of surface.
func _draw_some() -> void:
	for i in _all.size():
		_show(i, _is_light[i] and _shown[i])
	for i in mini(_at_once, _jobs.size() - _done):
		var job := _jobs[_done]
		_done += 1
		if not is_instance_valid(job[0]):
			continue
		RenderingServer.instance_set_visible(job[0].get_instance(), true)
		if job[1]:
			RenderingServer.instance_geometry_set_material_override(job[0].get_instance(), job[1].get_rid())
			_now.append(job)
		if job[2]:
			RenderingServer.instance_set_transform(job[0].get_instance(), Transform3D(Basis(), show_.game.ball.global_position))
			_moved.append(job[0])


func _undress() -> void:
	super()
	for each in _moved:
		if is_instance_valid(each):
			RenderingServer.instance_set_transform(each.get_instance(), each.global_transform)
	_moved.clear()
