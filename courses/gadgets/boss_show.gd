extends Node3D
## The boss of the cathedral nave, in two stages. Once everyone has holed out in the nave, the
## lights go, the floor falls in, and four giant singers come up round a new course in the air.
## The holes from stage 1 don't count as finished until the flag in stage 2.
##
## The way in is cut to sounds/private-music-boss-2.ogg, which is kept out of the repository. Every
## time below is a second of that song, measured from the file. Without it the show runs by the
## clock, in silence but for its own noises. sounds/boss-hits.json has where its drums and bars land.
##
## boss_road.gd is the course and what pushes balls about, boss_giants.gd the singers, and
## boss_look.gd everything else you see. `skip_first` starts straight away with stage 2.

const MID := -103.1
## The first drums put the lamps out, one each.
const LAMPS := [0.36, 0.99, 1.80, 3.20]
const CRASH := 5.25
## Something hits the floor from below, and the cracks jump further every time.
const KNOCKS := [10.65, 14.06, 15.80, 17.51]
const UP := [22.64, 26.08, 29.50, 32.95]
## When each stretch of road comes up.
const ROADS := [39.88, 43.25, 46.6, 52.0]
## All four are out. What's left of the floor cracks from end to end, and then it goes.
const BREAK := 34.63
const FALL := 36.07
const HUSH := 50.0
const CHORD := 51.70
const TITLE := 55.13
const TOUR := 59.42
const PLAY := 66.94
## Seconds after the last ball drops before anything happens.
const CALM := 3.3
## The singers' round: who sings in each of its six phrases. In the last they turn the page.
const SINGS := [[0, 2], [1, 3], [2], [1, 3], [0, 1, 2, 3], []]
## Two bars. The song speeds up all the time, so this is only what they come to on average, and
## `round_time` runs a little slower or faster than the clock to stay with it.
const PHRASE := 3.295
## Where the song goes round while people play, where it goes round for the last leg, and how it ends.
const LOOP := [66.94, 131.21]
const LAST := [131.21, 156.77]
const END := 156.77
## The last two drums, counted from END.
const LAST_HITS := [1.66, 3.22]
const FADE := 0.08
## About as loud as the thunder, and louder than a putt.
const VOLUME := -4.5
## Everything but the music is this much quieter here: the ball, the crowd and the show's own noises.
const EFFECTS := -3.1
const FINALE := 21.0
## How far a mouth opens for each vowel.
const MOUTHS := {"ah": 1.0, "a": 1.0, "aw": 0.85, "oh": 0.75, "o": 0.75, "eh": 0.7, "e": 0.7, "ay": 0.6, "ee": 0.45, "i": 0.5, "oo": 0.4, "u": 0.4}
## The most lines the picture has during all this. There's a lot of fog to get through for each one.
const LINES := 1000.0
## The nave's pillars from the middle of the crossing: how far out, how far back, how thick.
const PILLARS := [[11.04, 15.7, 3.0], [10.8, 28.2, 1.7], [10.8, 40.7, 1.7], [10.8, 53.2, 1.7]]
const TEE := Vector3(0, 0.03, 26)

var course: Course
var game: Sandbox
var look: Node3D
var road: Node3D
var giants: Node3D

## Where it all is just now. `t` is seconds of the song until play starts, and then goes on.
var stage := 1
var t := 0.0
var playing := false
var won := 0.0
var round_time := 0.0
var leg_now := 0
var dark := 0.0
var house := 1.0
var foot := 0.0
## How bright the lava is, as the light under everything.
var lava := 0.0
var fire := 0.0
var back := 0.0
var flash := 0.0
var strike := 0.0
var pick := 0
## Lightning inside the room, and which of boss_look.gd's forks it is. And the side the storm is on.
var strike_in := 0.0
var inside := 6
var storm_side := 1.0
var thump := 0.0
var blast := 0.0
var high_now := 0.0
var organ_low := 0.0
var sung := 0.0
var hunt := 0.0
var back_to_day := 0.0
var swept := -99.0
var swapped := false
var fin := {"on": 0.0, "x": 0.0, "z": 0.0, "turn": 0.0}

var _holed := Callable()
## Who is through stage 1 and waiting: players in a round, or the ball when alone.
var _through: Array = []
var _calm_from := INF
var _started := INF
var _played := INF
var _won_at := INF
var _skip := false
var _once := {}
var _hits: Array = []
var _low: Array = []
var _high: Array = []
## Where every bar begins, from the first of them coming up.
var _bars_begin: Array = []
## What each part of the song does, from sounds/boss-voices.json: loudness 20 times a second, from
## 0 to 99, as "choir", "voices" (one for each singer) and "brass", and "words" as [from, to, the
## word, its vowel]. Whatever is missing goes by the whole song.
var _parts := {}
var _next_word := 0
## The beat just now: 1 when it lands, gone before the next. And how far through its bar it is.
var beat_now := 0.0
var bar_now := 0.0
var brass := 0.0
var _next_hit := 0
var _song: Array[AudioStreamPlayer] = []
var _on := -1
var _loop: Array = LOOP
var _last_leg := INF
var _last_bars := 0.0
var _ending := false
var _camera: Camera3D
var _bars: Letterbox
var _words: CanvasLayer
var _big: Label
var _under: Label
var _says: Label
var _views: Array = []
var _look_at := Vector3.ZERO
var _shake := 0.0
var _was: Dictionary = {}
var _nave_looks: Array = []
var _bridge: Transform3D
var _share := -1.0
## How much higher than usual the camera looks from, in degrees, and how far back it may go.
var _lift := 0.0
var _room := INF
## Where each ball last stopped on solid road.
var _good := {}
var _told := {}
var _fell_at := -9.0
var _next_storm := INF
var _storms := 0
var _storm_at := -9.0
var _crumbles := 0
var _last_beat := -1
var _rehearsal: Warmup


func setup(piece: Piece) -> void:
	course = piece.course
	position.z = MID
	road = course.gadget("boss_road.gd").new()
	giants = course.gadget("boss_giants.gd").new()
	look = course.gadget("boss_look.gd").new()
	look.setup(self)
	road.setup(self)
	giants.setup(self)
	road.turf = look.paint(look.ROCK, {"paint": Color("356b34"), "grass": 1.0})
	road.stone = look.paint(look.ROCK, {"paint": Color("8d7a5c")})
	road.kerb = look.paint(look.ROCK, {"paint": Color("d8c7a0")})
	road.ember = look.paint(look.EMBER)
	road.build()
	giants.build()
	for each: VisualInstance3D in giants.find_children("*", "VisualInstance3D", true, false):
		each.layers = look.GIANT_LAYER
	look.build()
	road.visible = false
	giants.visible = false
	look.visible = false
	_read_tune()
	_make_words()
	_set_views()
	var leg = road.legs[0]
	var s: float = (road.GAP[0] + road.GAP[1]) / 2.0
	var x: Vector3 = (leg.at(s + 0.5) - leg.at(s - 0.5)).normalized()
	var z: Vector3 = (Vector3.DOWN + x * x.y).normalized()
	_bridge = Transform3D(Basis(x, z.cross(x), z), leg.at(s, 0.0, -0.26))
	for each: Dictionary in course.ball_holed.get_connections():
		if (each.callable as Callable).get_object() is Sandbox:
			_holed = each.callable
	if _holed.is_valid():
		course.ball_holed.disconnect(_holed)
	course.ball_holed.connect(_on_holed)
	course.rewound.connect(func() -> void: _next_hit = 0)
	if piece.data.get("skip_first", false):
		_begin_at_play.call_deferred()


func _ready() -> void:
	game = course.get_parent() as Sandbox
	if game and game.cover and game.cover.can_draw():
		game.cover.warmup.finished.connect(_rehearse)
	else:
		_bring()


## Stage 2 stays out of the game until it is rehearsed or begins. The course is drawn once before
## that, in daylight, and this would be drawn in ways that nobody will ever see.
func _bring() -> void:
	for each: Node3D in [road, giants, look]:
		if each.get_parent() == null:
			add_child(each)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for each: Variant in [road, giants, look]:
			if is_instance_valid(each) and each.get_parent() == null:
				each.free()


## The course has been drawn once behind the black cover. Now the show, before anyone sees it.
func _rehearse() -> void:
	if stage != 1 or _rehearsal or not game.cover.down() or not is_inside_tree():
		return
	_bring()
	_rehearsal = course.gadget("boss_rehearsal.gd").new()
	_rehearsal.show_ = self
	_rehearsal.finished.connect(_rehearsed)
	add_child(_rehearsal)
	_rehearsal.rehearse()
	game.cover.wait_for(_rehearsal)


func _rehearsed() -> void:
	if is_instance_valid(game) and game.cover._other == _rehearsal:
		game.cover._other = null
		game.cover._words.visible = false


func cups() -> Array[Vector3]:
	return road.cups()


func looks_later() -> Array:
	return []


func _read_tune() -> void:
	var folder := course.gadget_folder.path_join("../sounds").simplify_path()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("boss-hits.json"))) if FileAccess.file_exists(folder.path_join("boss-hits.json")) else null
	if data is Dictionary:
		_hits = data.hits
		_low = data.low
		_high = data.high
		_bars_begin = data.get("bars", [])
	var parts: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("boss-voices.json"))) if FileAccess.file_exists(folder.path_join("boss-voices.json")) else null
	if parts is Dictionary:
		_parts = parts
	var song := folder.path_join("private-music-boss-2.ogg")
	if FileAccess.file_exists(song):
		var stream := AudioStreamOggVorbis.load_from_file(song)
		for i in 2 if stream else 0:
			var made := AudioStreamPlayer.new()
			made.stream = stream
			add_child(made)
			_song.append(made)


# Stage 1 ---------------------------------------------------------------------

func _on_holed(ball: Ball) -> void:
	if stage != 1:
		if _holed.is_valid():
			_holed.call(ball)
		if stage == 2:
			_check_won.call_deferred()
		return
	if game == null:
		return
	if game.game_round:
		_in_round(ball)
	elif ball != game.ball:
		_holed.call(ball)
	elif game.state != Sandbox.State.HOLED and game.state != Sandbox.State.PLACING and not _through.has(ball):
		_through.append(ball)
		game.state = Sandbox.State.WATCHING
		ball.hold.call_deferred()
		game.ball_holed.emit(ball.look, ball.global_position, ball.up)
		game.sounds.cup(game.shots)
		game.crowd.holed(game.shots, true)
		game.hud.turn.tell({"name": game.menu.purse.names[0], "color": ball.color, "headline": Verdicts.score(game.shots), "line": Verdicts.holed(game.shots, true)})
		_calm_from = course.clock


## Just as if it were over, except that nothing is written on the card yet.
func _in_round(ball: Ball) -> void:
	var round_ := game.game_round
	var player := round_._owner(ball)
	if player == null or player.done:
		return
	var mine := player == round_.current()
	if mine:
		player.shots = game.shots
	game.ball_holed.emit(player.look, ball.global_position, ball.up)
	player.done = true
	_through.append(player)
	ball.leave_play()
	player.tag.visible = false
	game.sounds.cup(player.shots)
	game.crowd.holed(player.shots, mine)
	if game.state in [Sandbox.State.AIMING, Sandbox.State.PASSING] and not mine:
		game.hud.toast("%s is in, for %d. It wasn't even their go." % [player.name, player.shots], 4.0)
	else:
		round_._tell(player, Verdicts.score(player.shots), Verdicts.holed(player.shots, mine and round_.live))
	if mine:
		round_._end_mine()


## Nobody is left to play stage 1, whether they're in the hole or out of time.
func _all_through() -> bool:
	if _through.is_empty() or game == null:
		return false
	if game.game_round:
		return game.state in [Sandbox.State.HOLED, Sandbox.State.WATCHING] and game.game_round.players.all(func(each: Round.Player) -> bool: return each.done)
	return game.state == Sandbox.State.WATCHING


func _moon_piece() -> Node:
	for piece: Piece in course.pieces.values():
		for each in piece.get_children():
			if each.has_method("rolling"):
				return each
	return null


func _wait_for_all() -> void:
	if not _all_through():
		_calm_from = INF
		return
	if game.game_round:
		# The round would go straight to the scores.
		game.game_round._linger = INF
	if _calm_from == INF:
		_calm_from = course.clock
	var moon := _moon_piece()
	if moon and (moon.rolling() or moon.get("_camera") != null):
		_calm_from = maxf(_calm_from, course.clock - CALM + 1.2)
	if course.clock > _calm_from + CALM:
		course.announce(self, &"begin", [])


# The way in ------------------------------------------------------------------

func begin() -> void:
	_bring()
	stage = 0
	_started = course.clock
	_was = {"orbit": game.camera.orbit, "distance": game.camera.distance, "pitch": game.camera.pitch}
	road.visible = true
	giants.visible = true
	look.visible = true
	game.hud.turn.hush()
	game.hud.toast("", 0.0)
	game.hud.visible = false
	game.sounds.hush()
	# The game goes on looking at its ball, so that has to be out of everyone's way.
	game.ball.global_position = to_global(TEE + Vector3.UP * 0.4)
	game.aim_yaw = 0.0
	_dress_nave()
	_camera = Camera3D.new()
	_camera.fov = 56
	_camera.far = 400.0
	add_child(_camera)
	_camera.make_current()
	_bars.open("", "")
	_sing(0.0)
	_next_hit = 0


## For trying out stage 2 by itself.
func _begin_at_play() -> void:
	await get_tree().physics_frame
	if game == null or not is_inside_tree():
		return
	_through = game.game_round.players.duplicate() if game.game_round else [game.ball]
	for each: Variant in _through:
		if each is Round.Player:
			each.done = true
	begin()
	_skip = true


func _sing(from: float) -> void:
	if _song.is_empty():
		return
	var old := _on
	_on = 1 - maxi(_on, 0)
	_song[_on].volume_db = VOLUME if old < 0 else -60.0
	_song[_on].play(from)


## Where the song has got to, or -1.
func _song_at() -> float:
	if _on < 0 or not _song[_on].playing:
		return -1.0
	return _song[_on].get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()


## Keeps the song going round, and fades one time into the next.
func _run_song(delta: float) -> void:
	if _on < 0:
		return
	var level := db_to_linear(VOLUME)
	for i in 2:
		var now := db_to_linear(_song[i].volume_db)
		now = move_toward(now, level if i == _on else 0.0, delta / (0.35 if _ending else FADE) * level)
		_song[i].volume_db = linear_to_db(maxf(now, 0.0001))
		if i != _on and _song[i].playing and now <= 0.0002:
			_song[i].stop()
	if not playing or _ending:
		return
	if course.clock >= _last_leg and _loop == LOOP:
		_loop = LAST
		_sing(LAST[0] + course.clock - _last_leg)
		return
	var at := _song_at()
	if at > _loop[1] - 0.02:
		_sing(_loop[0] + at - _loop[1])


## Seconds of play turned into how far on the singers' round is. By the clock alone, since the
## round pushes balls.
func _round_at(seconds: float) -> float:
	return _bars_by(seconds) * PHRASE / 2.0


func _bars_by(seconds: float) -> float:
	var last := _last_leg - _played
	return _last_bars + _going_round(LAST, seconds - last) if seconds >= last else _going_round(LOOP, seconds)


## How many bars go by in that time, in a stretch of song that starts again when it ends.
func _going_round(stretch: Array, seconds: float) -> float:
	var long: float = stretch[1] - stretch[0]
	var first := _bar_at(stretch[0])
	return floorf(seconds / long) * roundf(_bar_at(stretch[1]) - first) + _bar_at(stretch[0] + fposmod(seconds, long)) - first


func _bar_at(at: float) -> float:
	if _bars_begin.size() < 2:
		return (at - PLAY) / PHRASE * 2.0
	var i := clampi(_bars_begin.bsearch(at, false) - 1, 0, _bars_begin.size() - 2)
	return i + (at - _bars_begin[i]) / (_bars_begin[i + 1] - _bars_begin[i])


func phrase_now() -> int:
	return posmod(floori(round_time / PHRASE), 6) if playing and won <= 0.0 else -1


## How loud singer `i` is, from 0 to 1. By the clock alone, since it pushes balls.
func singing(i: int) -> float:
	var phase := phrase_now()
	if phase < 0 or not i in SINGS[phase]:
		return 0.0
	var q := fposmod(round_time, PHRASE)
	return smoothstep(0.0, 0.35, q) * smoothstep(0.0, 0.25, PHRASE - q)


## How far down the Alto's book is. He has to have it back in time to sing.
func book_down(at: float) -> float:
	var phase := posmod(floori(at / PHRASE), 6)
	if 0 in SINGS[phase]:
		return 0.0
	var q := fposmod(at, PHRASE)
	var down := 1.0
	if 0 in SINGS[posmod(phase - 1, 6)]:
		down = smoothstep(0.0, 0.32, q)
	if 0 in SINGS[posmod(phase + 1, 6)]:
		down *= smoothstep(0.0, 0.22, PHRASE - q)
	return down


func facing(i: int) -> Vector3:
	return giants.all[i].face_way


func gasping() -> bool:
	return course.clock - _fell_at < 1.3


func ball_at() -> Vector3:
	if playing and game and is_instance_valid(game.ball) and won <= 0.0:
		return game.ball.global_position
	return to_global(road.corner(4) if won > 0.0 else TEE)


## Up to four balls for the fog to make way for, the one being played first.
func balls_near(at: Vector3) -> Array:
	var all: Array = []
	if stage == 2:
		for each: Ball in get_tree().get_nodes_in_group("balls"):
			if each.visible and not each.held:
				all.append(each)
	all.sort_custom(func(a: Ball, b: Ball) -> bool: return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return all.slice(0, 4)


# Changing the place ----------------------------------------------------------

## The nave gets paint that can go dark. Its own goes back when the course does.
func _dress_nave() -> void:
	for piece: Piece in course.pieces.values():
		for each in piece.get_children():
			if not each.has_method("chair_at"):
				continue
			for shown: MeshInstance3D in each.find_children("*", "MeshInstance3D", true, false):
				for i in shown.mesh.get_surface_count():
					var paint := shown.mesh.surface_get_material(i) as ShaderMaterial
					if paint and paint.get_shader_parameter("light"):
						var dim: ShaderMaterial = look.paint(look.NAVE)
						for called: String in ["picture", "light", "tint", "glow", "shaded"]:
							dim.set_shader_parameter(called, paint.get_shader_parameter(called))
						shown.set_surface_override_material(i, dim)


## The crossing gives way to one twice as big. The lightning hides how.
func _swap() -> void:
	if swapped:
		return
	swapped = true
	for piece: Piece in course.pieces.values():
		if piece.data.type == "green":
			piece.visible = false
			for each: CollisionObject3D in piece.find_children("*", "CollisionObject3D", true, false):
				each.collision_layer = 0
				each.collision_mask = 0
			for each: CSGShape3D in piece.find_children("*", "CSGShape3D", true, false):
				if each.is_root_shape():
					each.use_collision = false
			continue
		for each in piece.get_children():
			if each.has_method("rolling"):
				each.visible = false
				each.process_mode = Node.PROCESS_MODE_DISABLED
				for body: CollisionObject3D in each.find_children("*", "CollisionObject3D", true, false):
					body.collision_layer = 0
					body.collision_mask = 0
			elif each.has_method("chair_at"):
				_open_nave(each)


## Takes the far end off the nave: what you see and what you bump into.
func _open_nave(nave: Node3D) -> void:
	var gone: Array = []
	for called: String in ["cathedral_crossing", "choir_screen", "organ", "cathedral_floor"]:
		gone.append(nave.part(called))
	for shown: MeshInstance3D in nave.find_children("*", "MeshInstance3D", true, false):
		if shown.mesh in gone or shown.get_parent() == nave and shown.position.z < -87.3:
			shown.visible = false
	var edge := MID + 15.75
	for body in nave.get_children():
		if not body is StaticBody3D:
			continue
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			var box := shape.shape as BoxShape3D
			var near := shape.position.z + (box.size.z / 2.0 if box else 0.0)
			var far := shape.position.z - (box.size.z / 2.0 if box else 0.0)
			if far > edge - 1.0:
				continue
			if near < edge + 1.0:
				shape.disabled = true
			elif box:
				# Cut off where the floor ends.
				var short := BoxShape3D.new()
				short.size = Vector3(box.size.x, box.size.y, near - edge)
				shape.shape = short
				shape.position.z = (near + edge) / 2.0
	# The last few rows of chairs are where the road goes.
	for i in nave._stood.size():
		if nave._stood[i].origin.z < -69.0:
			nave._down[i] = 2
			nave._falling = nave._falling.filter(func(each: Dictionary) -> bool: return each.i != i)
			nave._chairs[0].set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -30, 0)))


# Stage 2 ---------------------------------------------------------------------

func _start_play() -> void:
	stage = 2
	playing = true
	_played = course.clock
	_swap()
	road.set_solid(true)
	leg_now = 0
	_next_storm = course.clock + 8.0
	var tee := to_global(TEE)
	var places: Array[Vector3] = []
	for row in 3:
		for across: float in [0.0, -1.0, 1.0, -2.0, 2.0]:
			if absf(across) * 0.62 + row * 0.2 < 1.7:
				places.append(tee + Vector3(across * 0.62, Ball.RADIUS + 0.02, row * 0.62))
	var yaw := rad_to_deg(atan2(-road.legs[0].way.x, -road.legs[0].way.z))
	if game.game_round:
		var round_ := game.game_round
		for i in _through.size():
			var player: Round.Player = _through[i]
			var ball := player.ball
			player.done = false
			player.thought = 0.0
			player.panic = Sandbox.PANIC_TIME
			_back_in(ball, places[i % places.size()] + Vector3.UP * 0.4 * (i / places.size()))
			player.yaw = yaw
			player.rest = {"at": ball.global_position, "up": ball.up, "north": ball.north, "yaw": yaw}
			player.firm = player.rest
			player.dumped = false
			player.tag.visible = true
		round_._linger = 0.0
		round_._give_turn(round_.players.find(_through[0]), false)
	else:
		_back_in(game.ball, places[0])
		game.aim_yaw = yaw
		game.thought = 0.0
		game.panic = Sandbox.PANIC_TIME
		game.slider = 0.0
		game._before = {}
		game._firm = {"at": game.ball.global_position, "up": Vector3.UP, "north": game.ball.north, "yaw": yaw}
		game._lost_since_hit = false
		game.state = Sandbox.State.AIMING
	game.camera.orbit = 0.0
	game.camera.distance = 10.0
	game.camera.pitch = 27.0
	game.camera.snap_to(game.ball.global_position)
	_stop_filming()


## How far the camera can go from `from` along `way` before it's in a singer, a pillar or a wall.
func _clear(from: Vector3, way: Vector3, most: float) -> float:
	var gone := 0.0
	# A ball can lie right under somebody's sleeve, so it may start too near. It just can't get nearer.
	var before := _space_at(from)
	while gone < most:
		var step := clampf(before, 0.25, 1.2)
		var now := _space_at(from + way * (gone + step))
		if now <= 0.0 and now <= before:
			return gone
		gone += step
		before = now
	return most


## How much air there is round a place, less what the camera needs.
func _space_at(p: Vector3) -> float:
	const NEED := 0.8
	var least := INF
	if p.z < 15.5:
		least = minf(19.6 - absf(p.x), p.z + 23.6)
	else:
		least = 17.9 - absf(p.x)
	for each: Array in PILLARS:
		least = minf(least, Vector2(absf(p.x) - each[0], p.z - each[1]).length() - each[2])
	for g: Dictionary in giants.all:
		if Vector2(p.x - g.home.x, p.z - g.home.z).length() < 18.0:
			least = minf(least, giants.space_round(g, to_global(p)))
	return least - NEED


## The singers, the pillars and the walls are solid to the camera. It stops in front of them, and
## where that would leave it on top of the ball it looks over from higher up instead.
func _keep_out(delta: float) -> void:
	var eye: ChaseCamera = game.camera
	if stage != 2 or not eye.is_current() or game.state == Sandbox.State.PLACING:
		_lift = 0.0
		_room = INF
		return
	var from := to_local(eye._focus) + Vector3.UP * 0.8
	var off := to_local(eye.global_position) - from
	var long := off.length()
	if long < 0.5:
		return
	var enough := minf(long, 5.0)
	var side := off.cross(Vector3.UP).normalized()
	var steep := rad_to_deg(asin(clampf(off.y / long, -1.0, 1.0)))
	var best := 0.0
	var most := -1.0
	for turn: float in [0.0, 12.0, 24.0, 36.0, 48.0, 60.0]:
		if turn > 0.0 and steep + turn > 82.0:
			break
		var there := _clear(from, off.rotated(side, deg_to_rad(turn)) / long, long)
		if there > most + 0.3:
			most = there
			best = turn
		if there >= enough:
			break
	_lift = lerpf(_lift, best, 1.0 - exp(-12.0 * delta))
	if _lift < 0.05 and most >= long - 0.01 and _room >= long:
		_room = long
		return
	var way := off.rotated(side, deg_to_rad(_lift)) / long
	var there := _clear(from, way, long)
	# In at once, and out again gently.
	_room = there if there < _room else minf(there, _room + delta * 9.0)
	eye.global_position = to_global(from + way * maxf(_room, 0.6))
	eye.look_at(to_global(from + (off * Vector3(-1, 0, -1)).normalized() * 1.5 * (1.0 - _lift / 90.0)))


func _back_in(ball: Ball, at: Vector3) -> void:
	ball.collision_layer = Build.LOOSE
	ball.collision_mask = Build.SOLID | Build.LOOSE
	ball.visible = true
	ball.place(at)


## A ball fell off, and the choir below has it.
func caught(ball: Ball, _at: Vector3) -> void:
	_off_the_book(ball)
	course.announce(self, &"gasp", [ball.global_position])
	course.lost.emit(ball, "The choir has it. One stroke.")


## A ball can stop on the book, but it can't be put back there once he's picked it up.
func _off_the_book(ball: Ball) -> void:
	if not _good.has(ball):
		return
	var fix := func(place: Dictionary) -> void:
		if place.has("at") and road.on_book(to_local(place.at)):
			for each: String in _good[ball]:
				place[each] = _good[ball][each]
	if ball == game.ball:
		fix.call(game._before)
		fix.call(game._firm)
	if game.game_round:
		var player := game.game_round._owner(ball)
		if player:
			fix.call(player.rest)
			fix.call(player.firm)


## Out of bounds: over the kerb and onto the cathedral's own floor, or stuck on something.
func strayed(ball: Ball) -> void:
	_off_the_book(ball)
	course.lost.emit(ball, "Off the road. One stroke.")


func gasp(_at: Vector3) -> void:
	_fell_at = course.clock
	blast = maxf(blast, 0.9)
	play("lincoln-jets.ogg", -8.0)


func bonk(at: Vector3) -> void:
	course.boom.emit(at, false)
	thump = 1.0


## A ball has stopped somewhere. Aims its owner at the next bit of road.
func rested(ball: Ball, on: Dictionary) -> void:
	if not road.on_book(to_local(ball.global_position)):
		_good[ball] = {"at": ball.global_position, "up": ball.up, "north": ball.north}
	var where: int = on.leg
	if _told.get(ball, -1) == where or won > 0.0:
		return
	_told[ball] = where
	var from := to_local(ball.global_position)
	var leg = road.legs[where]
	var off: Vector2 = leg.where(from)
	# From the side of a corner the road's own kerbs are in the way, so the way out comes first.
	var past: bool = off.x < leg.from_r and absf(off.y) * (1.0 - leg.from_r / leg.long) > leg.wide * 0.6
	var to: Vector3 = (leg.at(leg.from_r - 0.6) if past else road.corner(where + 1)) - from
	var yaw := rad_to_deg(atan2(-to.x, -to.z))
	if ball == game.ball:
		game.aim_yaw = yaw
	if game.game_round:
		var player := game.game_round._owner(ball)
		if player:
			player.yaw = yaw
	if where == 3 and _last_leg == INF:
		# On to the biggest part of the song, at the end of these four bars.
		var now := course.clock - _played
		var bars := ceilf(_bars_by(now) / 4.0 + 0.05) * 4.0
		var wait := 0.0
		while _bars_by(now + wait) < bars:
			wait += 0.01
		_last_bars = bars
		_last_leg = course.clock + wait


## The road behind has gone, so nobody can be put back there.
func crumbled(before: int) -> void:
	play("lincoln-crumble.ogg", -5.0)
	var fix := func(place: Dictionary, now: Dictionary) -> void:
		if place.is_empty() or not place.has("at"):
			return
		var on: Dictionary = road.nearest(to_local(place.at))
		if (int(on.node) if on.node >= 0 else int(on.leg)) < before:
			place.at = now.at
			place.up = now.up
			place.north = now.north
	if game.game_round:
		for player in game.game_round.players:
			if not player.done:
				var now := {"at": player.ball.global_position, "up": player.ball.up, "north": player.ball.north}
				fix.call(player.rest, now)
				fix.call(player.firm, now)
				if player.ball == game.ball:
					fix.call(game._before, now)
					fix.call(game._firm, now)
	else:
		var now := {"at": game.ball.global_position, "up": game.ball.up, "north": game.ball.north}
		fix.call(game._before, now)
		fix.call(game._firm, now)


func _check_won() -> void:
	blast = maxf(blast, 1.4)
	if game.game_round and not game.game_round.players.all(func(each: Round.Player) -> bool: return each.done):
		return
	if not game.game_round and game.state != Sandbox.State.HOLED:
		return
	course.announce(self, &"finish", [])


func finish() -> void:
	stage = 3
	_won_at = course.clock
	if game.game_round:
		game.game_round._linger = FINALE
	_ending = true
	if _on >= 0:
		_sing(END)
	else:
		play("lincoln-organ.ogg", -4.0)


func _physics_process(delta: float) -> void:
	if game == null:
		return
	if game.course == course:
		_hush(EFFECTS)
	if stage == 1:
		_wait_for_all()
	elif stage == 0:
		if t >= PLAY or _skip:
			t = maxf(t, PLAY)
			if _skip and _on >= 0:
				_sing(PLAY)
			_start_play()
	elif stage == 2:
		round_time = _round_at(course.clock - _played)
		var loud: Array[float] = []
		for i in 4:
			loud.append(singing(i))
		road.push_balls(delta, loud, loud[0] if phrase_now() == 4 else 0.0, round_time, PHRASE)
		if _on < 0 or not _song[_on].playing:
			_beat_without()
		if _all_out():
			# The last of them ran out of time.
			stage = 3
	elif game.state == Sandbox.State.AIMING and not game.game_round:
		_afresh.call_deferred()


func _all_out() -> bool:
	return game.game_round != null and won <= 0.0 and _won_at == INF and game.game_round.players.all(func(each: Round.Player) -> bool: return each.done)


## Another go, from the west door.
func _afresh() -> void:
	if not is_inside_tree() or game.course != course:
		return
	game.rebuild_course()
	game.go_to_spot(0)
	game.camera.snap_to(game.ball.global_position)


## With no song there still has to be a pulse, or nobody could time a shot.
func _beat_without() -> void:
	var beat := floori(round_time / PHRASE * 8.0)
	if beat == _last_beat:
		return
	_last_beat = beat
	thump = maxf(thump, 0.8 if beat % 4 == 0 else 0.4)
	if beat % 4 == 0 and phrase_now() == 4:
		blast = maxf(blast, 1.2)


# What it looks like ----------------------------------------------------------

func _process(delta: float) -> void:
	if stage == 1 or game == null:
		return
	delta = minf(delta, 0.1)
	_run_song(delta)
	var before := t
	if stage == 0:
		var song := _song_at()
		t = maxf(t, song if song >= 0.0 else course.clock - _started)
		if Input.is_action_just_pressed("hit") and t > 2.0 and not game.menu.active:
			_skip = true
	elif _played < INF:
		t = PLAY + course.clock - _played
	won = course.clock - _won_at if _won_at < INF else 0.0
	back_to_day = smoothstep(7.2, 10.0, won)
	_listen()
	_events(before)
	_levels(delta)
	if won <= 0.0 and playing and is_instance_valid(game.ball) and not game.ball.held:
		var on: Dictionary = road.nearest(to_local(game.ball.global_position))
		if on["in"] > -0.5:
			leg_now = on.leg
	var down := smoothstep(6.0, 8.6, won)
	_draw_moon(down)
	road.draw(t, ROADS, CHORD, down)
	giants.draw(delta, global_transform * _bridge, _watched())
	_keep_out(delta)
	giants.small.visible = won > 10.0 and won < 19.0
	swept = -99.0
	if won > 10.0:
		var x := lerpf(-20.0, 22.0, clampf((won - 10.0) / 8.0, 0.0, 1.0))
		giants.small.position = Vector3(x, 0.05 + 0.05 * absf(sin(won * 6.0)), 9.0)
		giants.small.rotation.y = 0.12 * sin(won * 3.0)
		swept = x + 1.8
	_puff()
	look.draw(delta)
	_film(delta)
	_say_words()


func _watched() -> Vector3:
	var eye := get_viewport().get_camera_3d()
	if stage == 0 and t < TOUR or won > 0.0:
		return eye.global_position if eye else ball_at()
	return ball_at()


## Which second of the song everyone is on, whether it can be heard or not.
func song_time() -> float:
	var at := _song_at()
	if at >= 0.0:
		return at
	if stage == 0 or _played == INF:
		return t
	if won > 0.0:
		return END + won
	var seconds := course.clock - _played
	var last := _last_leg - _played
	var stretch: Array = LAST if seconds >= last else LOOP
	return stretch[0] + fposmod(seconds - (last if seconds >= last else 0.0), stretch[1] - stretch[0])


## How loud singer `i` is in the song, from 0 to 1.
func voice(i: int) -> float:
	var at := song_time()
	var voices: Array = _parts.get("voices", [])
	var loud := _curve(voices[i % voices.size()] if voices else _parts.get("choir", _high), at)
	var words: Array = _parts.get("words", [])
	if words.is_empty():
		return smoothstep(0.15, 0.9, loud)
	# The mouth shuts between the words.
	while _next_word > 0 and float(words[_next_word][0]) > at:
		_next_word -= 1
	while _next_word < words.size() - 1 and float(words[_next_word + 1][0]) <= at:
		_next_word += 1
	var word: Array = words[_next_word]
	var says := smoothstep(float(word[0]) - 0.04, float(word[0]) + 0.05, at) * (1.0 - smoothstep(float(word[1]) - 0.06, float(word[1]) + 0.03, at))
	return says * float(MOUTHS.get(str(word[3]) if word.size() > 3 else "ah", 0.85)) * (0.55 + 0.45 * loud)


## Every measured drum lands as a thump, and the big ones feed the fire.
func _listen() -> void:
	var at := song_time()
	high_now = smoothstep(0.35, 1.0, _curve(_high, at))
	brass = smoothstep(0.25, 0.95, _curve(_parts.get("brass", _high), at))
	var bar := _bar_at(at)
	bar_now = fposmod(bar, 1.0)
	beat_now = exp(-fposmod(bar * 4.0, 1.0) * 3.5) * smoothstep(-0.1, 0.0, bar)
	if stage != 0 and won <= 0.0 and _on < 0:
		return
	if _next_hit > 0 and _next_hit <= _hits.size() and float(_hits[_next_hit - 1][0]) > at + 0.3:
		# It went round.
		_next_hit = 0
	while _next_hit < _hits.size() and float(_hits[_next_hit][0]) <= at:
		var hit: Array = _hits[_next_hit]
		_next_hit += 1
		if at - float(hit[0]) < 0.12:
			thump = maxf(thump, hit[1])
			if t > UP[0]:
				blast = maxf(blast, (float(hit[1]) - 0.4) * (1.5 if stage == 0 else 1.15))


func _curve(all: Array, at: float) -> float:
	var i := at * 20.0
	if i < 0.0 or int(i) >= all.size() - 1:
		return 0.0
	return lerpf(all[int(i)], all[int(i) + 1], fmod(i, 1.0)) / 99.0


## Whether this moment has just come. Only the first time.
func _now(called: String, at: float, since := -1.0) -> bool:
	var clock := t if since < 0.0 else won
	if clock < at or _once.has(called):
		return false
	_once[called] = true
	return clock < at + 0.5


func _boom(size: float) -> void:
	blast = maxf(blast, size)
	thump = 1.0


## Lightning in here with everyone. A fork from 6 on, see boss_look.gd.
func _inside(which: int, how := 1.0) -> void:
	inside = which
	strike_in = how


func _events(_before: float) -> void:
	for i in 4:
		if _now("lamp%d" % i, LAMPS[i]):
			play("lincoln-slam.ogg", -14.0 - i, 1.0 - 0.05 * i)
	for each: Array in [[2.3, 0.26], [4.1, 0.4]]:
		if _now("far%s" % each[0], each[0]):
			flash = each[1]
			thump = maxf(thump, each[1] * 2.0)
			play("lincoln-thunder.ogg", -17.0 if each[1] < 0.3 else -11.0, 0.7)
	if _now("crash", CRASH):
		flash = 1.0
		strike = 1.0
		thump = 1.0
		pick = 0
		play("lincoln-thunder.ogg", -4.0)
		game._rumble(1.0, 0.6)
	if t >= CRASH and not swapped:
		_swap()
	if _now("again", CRASH + 0.36):
		flash = maxf(flash, 0.75)
		strike = 1.0
		pick = 1
		storm_side = -1.0
	for i in KNOCKS.size():
		if _now("knock%d" % i, KNOCKS[i]):
			thump = 1.0
			storm_side = -storm_side
			flash = maxf(flash, 0.35 + 0.1 * i)
			_inside([11, 10, 12, 11][i], 0.7)
			play("lincoln-crumble.ogg", -8.0 + i, 0.75 - 0.05 * i)
			game._rumble(0.5 + 0.12 * i, 0.35)
	for i in 4:
		if _now("hand%d" % i, UP[i] - 2.0):
			thump = 1.0
			play("lincoln-crumble.ogg", -9.0, 1.2)
		if _now("up%d" % i, UP[i]):
			_boom(1.0 + i * 0.15)
			storm_side = -1.0 if i in [0, 1] else 1.0
			flash = 0.6
			_inside(6 + i)
			play("lincoln-crumble.ogg", -3.0, 0.8)
			game._rumble(0.8, 0.5)
		if _now("road%d" % i, ROADS[i] + 0.05):
			play("lincoln-crumble.ogg", -10.0, 1.4)
	if _now("break", BREAK):
		thump = 1.0
		flash = 0.5
		_inside(10, 0.8)
		play("lincoln-crumble.ogg", -3.0, 0.7)
		play("lincoln-slam.ogg", -8.0, 0.6)
		game._rumble(0.8, 0.6)
	if _now("sag", BREAK + 0.95):
		thump = 1.0
		play("lincoln-crumble.ogg", -5.0, 0.9)
	if _now("fall", FALL):
		_boom(2.0)
		flash = 0.7
		storm_side = -storm_side
		_inside(12)
		play("lincoln-thunder.ogg", -9.0, 0.8)
		play("lincoln-crumble.ogg", -4.0, 0.55)
		game._rumble(1.0, 1.0)
	if _now("falling", FALL + 0.7):
		play("lincoln-crumble.ogg", -7.0, 0.75)
	if _now("chord", CHORD):
		_inside(11)
		_boom(2.2)
		flash = 1.0
		strike = 1.0
		pick = 2
		play("lincoln-thunder.ogg", -5.0)
		play("lincoln-jets.ogg", -6.0)
		game._rumble(1.0, 0.7)
	if playing and won <= 0.0:
		var phase := phrase_now()
		var turn := floori(round_time / PHRASE)
		if phase == 4 and not _once.has("all%d" % turn):
			_once["all%d" % turn] = true
			_boom(1.3 + leg_now * 0.2)
			flash = 0.75
			strike = 1.0
			pick = 2
			_inside(10)
			play("lincoln-thunder.ogg", -11.0)
		if course.clock > _next_storm:
			# The storm outside, whenever it feels like it: the windows blaze, twice over.
			_storms += 1
			_storm_at = course.clock
			var gap := fposmod(sin(_storms * 12.9898) * 43758.5, 1.0)
			_next_storm = course.clock + 9.0 + 11.0 * gap
			storm_side = 1.0 if _storms % 2 else -1.0
			flash = maxf(flash, 0.65 + 0.35 * gap)
			_inside(6 + (_storms * 3 + 4) % 7)
			play("lincoln-thunder.ogg", -13.0 + 4.0 * gap, 0.75 + 0.2 * gap)
		if _storm_at > 0.0 and course.clock > _storm_at + 0.34:
			_storm_at = -9.0
			flash = maxf(flash, 0.7)
			strike_in = 0.8
	if won > 0.0:
		if _now("hurrah", 0.05, 0):
			_boom(2.2)
			flash = 1.0
			strike = 1.0
			pick = 2
		for at: float in LAST_HITS:
			if _now("last%s" % at, at, 0):
				_boom(1.7)
				flash = 0.5
				strike = 1.0
				pick = 2 if at > 2.0 else 0
				_inside(12 if at > 2.0 else 11, 0.6)
				game._rumble(1.0, 0.5)
		if _now("down", 4.7, 0):
			play("lincoln-crumble.ogg", -4.0, 0.7)
		if _now("hoover", 10.0, 0):
			play("lincoln-hoover.ogg", -14.0)
			# The last line of the song. Kept out of the repository, like the rest of the music.
			play("private-hoover-henry.ogg", -4.0 - EFFECTS)


func _levels(delta: float) -> void:
	blast *= exp(-delta * 1.15)
	thump *= exp(-delta * 6.0)
	flash *= exp(-delta * 4.2)
	strike *= exp(-delta * 9.0)
	strike_in *= exp(-delta * 4.5)
	var out := 0
	for i in 4:
		out += int(t > LAMPS[i])
	house = maxf(1.0 - out / 4.0 * 0.985, back_to_day * 0.85)
	dark = 1.0 - house
	sung = 0.0
	for g in giants.all:
		sung += g.shown / 4.0
	back = smoothstep(CRASH + 0.5, UP[0] + 2.0, t) * dark * (0.05 + thump * 0.22 + blast * 0.12)
	foot = smoothstep(UP[0], UP[1], t) * dark * (0.30 + 0.20 * thump + 0.25 * minf(blast, 1.2))
	# Once the floor has gone the lava lights the place, and everything else makes room for it.
	lava = smoothstep(FALL, FALL + 2.0, t) * dark * (0.85 + 0.35 * thump + 0.3 * minf(blast, 1.2))
	back *= 1.0 - 0.45 * minf(lava, 1.0)
	organ_low = smoothstep(CHORD, CHORD + 1.0, t) * dark * (1.0 - smoothstep(3.0, 7.0, won)) * (0.24 + 0.08 * high_now)
	fire = (blast * 0.9 + organ_low * 0.5) * (0.85 + 0.15 * sin(t * 31.0))
	hunt = smoothstep(PLAY - 4.0, PLAY - 2.0, t) * dark * (1.0 - smoothstep(2.0, 5.0, won))
	# Something goes round under the floor like a shark, hair first, and ends up where the first
	# of them comes out.
	var g: Dictionary = giants.all[0]
	var from := CRASH + 2.2
	var to: float = UP[0] - 2.4
	fin.on = 0.0
	if t > from and t < to + 0.6:
		var k := clampf((t - from) / (to - from), 0.0, 1.0)
		var a := atan2(g.home.z + 3.0, g.home.x) - PI * 5.0 * (1.0 - pow(k, 1.2))
		var q := lerpf(13.0, Vector2(g.home.x, g.home.z + 3.0).length(), k * k * k)
		fin.on = smoothstep(from, from + 0.5, t) * (1.0 - smoothstep(to, to + 0.5, t))
		fin.x = cos(a) * q
		fin.z = -3.0 + sin(a) * q
		fin.turn = atan2(-sin(a), cos(a))
	# The game's own daylight.
	# Afterwards as well, everything here makes its own daylight. A sun would be one more way to draw
	# it all, which takes the graphics card seconds the first time.
	game._sun.visible = house > 0.02 and not swapped
	# The lamps hang so high that their shadows come out in stripes without the finer kind.
	var root := game.get_viewport()
	root.positional_shadow_atlas_16_bits = false
	if _share < 0.0:
		_share = root.scaling_3d_scale
		root.scaling_3d_scale = minf(_share, LINES / maxf(1.0, get_window().size.y))
	game._sun.light_energy = float(course.data.get("sky", {}).get("sun_energy", 0.72)) * house
	game._air.ambient_light_energy = maxf(0.012, float(course.data.get("sky", {}).get("ambient_energy", 0.38)) * house)
	game._air.background_energy_multiplier = maxf(0.01, house)


## The moon from stage 1 rolls into the corner. The Bass comes up under it, wears it for a bit,
## and then it swings.
func _draw_moon(down: float) -> void:
	var moon: MeshInstance3D = road.moon
	var g: Dictionary = giants.all[2]
	moon.visible = swapped
	if not swapped:
		return
	var k := smoothstep(ROADS[2] - 0.4, ROADS[2] + 1.5, t) * (1.0 - down)
	var at: Vector4 = road.moon_at(round_time if playing else t - PLAY, PHRASE)
	var z := -14.5 + (at.z + 14.5) * smoothstep(CHORD, CHORD + 3.0, t)
	var hat := maxf(4.2, (float(g.get("shown_up", 0.0)) - 1.0) * g.size * 5.9 + g.size * 5.35 + 4.0)
	if won > 6.0:
		hat = 4.2
	moon.scale = Vector3.ONE * lerpf(4.2, road.MOON, k)
	moon.position = Vector3(lerpf(g.home.x, 0.0, k), sin(k * PI) * 7.0 + lerpf(hat, at.y, k), lerpf(g.home.z, z, k))
	moon.rotation = Vector3(k * 9.0, -0.6 + t * 0.02, 0)


## Notes and gusts, so that you can see who is blowing and which way.
func _puff() -> void:
	for g in giants.all:
		var i: int = g.i
		var beat := floori(t * 9.0 + i * 0.25)
		if g.amp < 0.5 or g.rise < 0.5 or beat == int(g.get("beat", -1)):
			continue
		g.beat = beat
		var from: Vector3 = giants.mouth_of(i)
		var here := to_local(from)
		var to: Vector3 = here + g.face_way * 12.0
		if playing and won <= 0.0:
			to = Vector3(8.5, 2.2, randf_range(-6.0, 4.0)) if i == 1 else road.legs[3].at(8.0, randf_range(-3, 3), 1.0) if i == 3 and phrase_now() != 4 else Vector3(0, 7.0, -3.0)
		look.breathe(from, (to - here).normalized() * 9.0 + Vector3(randf_range(-1.3, 1.3), randf_range(-0.6, 1.2), randf_range(-1.3, 1.3)))


## When, where the camera is, and what it looks at. Two at nearly the same time make a cut.
func _set_views() -> void:
	var a: float = UP[0]
	var b: float = UP[1]
	var c: float = UP[2]
	var d: float = UP[3]
	var v := func(when: float, x: float, y: float, z: float, lx: float, ly: float, lz: float) -> void:
		_views.append([when, Vector3(x, y, z), Vector3(lx, ly, lz)])
	# A shot that watches one of them come up: from in front, low, pulling back.
	var close := func(i: int, at: float, far: float, up: float, side := 0.0, lead := 0.9) -> void:
		var home: Vector3 = giants.all[i].home
		var way: Vector3 = giants.all[i].face_way
		var beside := Vector3(-way.z, 0, way.x)
		var from := func(k: float, y: float, q := 0.0) -> Vector3: return home + way * k + beside * (side + q) + Vector3.UP * y
		var bass := i == 2
		_views.append([at - lead, from.call(18.0 if bass else 9.0, 3.6 if bass else 2.4), home + Vector3.UP * 0.8])
		_views.append([at - 0.1, from.call(16.0 if bass else 8.0, 2.0), home + Vector3.UP * 2.0])
		_views.append([at + 0.55, from.call(far * 0.8, up * 0.7), home + Vector3.UP * 12.5])
		_views.append([at + 2.5, from.call(far, up, 2.5), home + Vector3.UP * 11.5])
	v.call(0.0, 0.8, 3.0, 22, 0, 6.5, -8)
	v.call(CRASH - 0.5, 0, 3.2, 31, 0, 8, -5)
	v.call(CRASH + 2.4, 0, 3.6, 33, 0, 9.5, -5)
	v.call(CRASH + 2.45, 0, 10, 24, 0, 0, -2)
	v.call(KNOCKS[0] - 0.05, 2, 8, 20, 0, 0, -3)
	v.call(KNOCKS[0], -8.5, 1.6, 13, 2, 0.4, -4)
	v.call(KNOCKS[1] - 0.05, -6.0, 1.3, 11.5, 3, 0.4, -4)
	v.call(KNOCKS[1], 1, 25, 4, 0, 0, -4)
	v.call(KNOCKS[3] - 0.05, 0.5, 20, 3, 0, 0, -4)
	v.call(KNOCKS[3], -3, 5, 18, 4, 0, -1)
	v.call(a - 2.4, -4, 3.6, 15.5, 5, 0.3, 0)
	close.call(0, a, 15.0, 4.0, 0.0, 2.35)
	close.call(1, b, 16.0, 4.5, 2.0)
	close.call(2, c, 20.0, 6.0, -2.0)
	close.call(3, d, 12.5, 9.5)
	# Out and up, to see all of what's left of the floor go.
	_views[-1][0] = BREAK - 0.1
	v.call(BREAK + 1.0, 0, 27.0, 15.5, 0, 0, -6)
	v.call(FALL + 0.2, 0, 25.5, 14.5, 0, 0, -6)
	v.call(ROADS[0] - 0.6, 0, 31.0, 19.0, 0, -2, -6)
	# Then the road, a stretch at a time, among all four of them.
	v.call(ROADS[0] - 0.55, -7, 6, 30, 5, 5, -3)
	v.call(ROADS[1] - 0.6, -4, 5, 27, 6, 6, -8)
	v.call(ROADS[1] - 0.55, 0, 14, 27, 5, 3, -8)
	v.call(ROADS[2] - 0.6, -2, 10, 24, 0, 4, -14)
	v.call(ROADS[2] - 0.55, 4, 6, 14, -5, 13, -16)
	v.call(ROADS[2] + 2.35, 3, 7, 17, -4, 10, -16)
	v.call(ROADS[2] + 2.4, 0.5, 27, -3.5, 0, 0, -5)
	v.call(HUSH, 0.5, 21, -3.8, 0, 0, -5)
	v.call(CHORD - 0.07, 0.5, 18.5, -3.8, 0, 0, -5)
	v.call(CHORD - 0.02, 0, 4.4, 27, 0, 10, -5)
	v.call(CHORD + 0.5, 0, 6, 33.5, 0, 9.5, -5)
	v.call(TITLE, 0, 7.4, 37, 0, 9.5, -5)
	v.call(TOUR - 0.05, 0, 6, 34, 0, 10, -5)
	v.call(TOUR, 3.5, 10, 6, 0, 7.5, -4)
	v.call(TOUR + 2.0, 1, 13, 1, -7, 5, -14)
	v.call(TOUR + 4.0, -1, 14, 4, 7, 3.5, -11)
	v.call(PLAY - 1.8, 2, 11, 19, 7, 1.5, 5)
	v.call(PLAY - 0.2, -3.4, 6.2, 37.5, 2.6, 2.4, 14)


func _film(delta: float) -> void:
	if won > 0.9 and _camera == null and stage == 3 and game.state != Sandbox.State.AIMING and (game.game_round == null or game.state == Sandbox.State.HOLED):
		_camera = Camera3D.new()
		_camera.fov = 56
		_camera.far = 400.0
		add_child(_camera)
		var eye := get_viewport().get_camera_3d()
		if eye:
			_camera.global_transform = eye.global_transform
		_look_at = _camera.position - _camera.basis.z * 14.0
		_camera.make_current()
		game.hud.visible = false
		_bars.open("", "")
	if _camera == null:
		return
	_bars.set_pad(game.using_pad())
	var from := _camera.position
	if stage == 0:
		var a: Array = _views[0]
		var b: Array = _views[0]
		for each: Array in _views:
			b = each
			if each[0] > t:
				break
			a = each
		var k := 0.0 if a[0] >= b[0] else smoothstep(a[0], b[0], t)
		from = (a[1] as Vector3).lerp(b[1], k)
		_look_at = (a[2] as Vector3).lerp(b[2], k)
	else:
		var q := minf(1.0, delta * 2.2)
		var far := won > 2.4
		from = from.lerp(Vector3(0, lerpf(12.0, 4.6, back_to_day), lerpf(33.0, 27.0, back_to_day)) if far else Vector3(4, 12.5, 10), q)
		_look_at = _look_at.lerp(Vector3(0, lerpf(9.0, 3.4, back_to_day), -3.0) if far else Vector3(0, 10, -14), q)
		if _skipped_end() or won > FINALE + 2.0:
			_stop_filming()
			return
	var shake: float = flash * 0.10 * float(t > CRASH) + fin.on * 0.03 + maxf(0.0, blast - 1.0) * 0.05
	if stage == 0:
		shake += smoothstep(3.0, HUSH, t) * thump * 0.06
		for at: float in KNOCKS:
			if t > at and t < at + 0.7:
				shake += 0.10 * (1.0 - (t - at) / 0.7)
		for at: float in UP:
			if t > at - 0.8 and t < at + 1.6:
				shake += 0.07 * (1.0 - absf(t - at - 0.3) / 1.4)
	_camera.position = from
	_camera.look_at_from_position(to_global(from), to_global(_look_at))
	_camera.position = from + Vector3(sin(t * 47.0), sin(t * 53.0), 0) * shake
	_shake = shake


func _skipped_end() -> bool:
	if won < 2.0 or game.menu.active:
		return false
	if game.game_round:
		if Input.is_action_just_pressed("hit"):
			game.game_round._linger = 0.0
			return true
		return game.state != Sandbox.State.HOLED
	return game.state != Sandbox.State.HOLED


func _stop_filming() -> void:
	if _camera == null:
		return
	if _camera.is_current() and is_instance_valid(game) and is_instance_valid(game.camera):
		game.camera.make_current()
	_camera.queue_free()
	_camera = null
	_bars.visible = false
	if is_instance_valid(game) and not game.menu.visible and game.state != Sandbox.State.BOARD:
		game.hud.visible = true


# Words -----------------------------------------------------------------------

func _label(size: int, top: float, tint: Color, weight: int) -> Label:
	var made := Label.new()
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	made.add_theme_font_override("font", MenuStyle.font(weight))
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", tint)
	made.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.03))
	made.add_theme_constant_override("outline_size", size / 5)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(made)
	made.anchor_right = 1.0
	made.anchor_top = top
	made.anchor_bottom = top
	return made


func _make_words() -> void:
	_words = CanvasLayer.new()
	add_child(_words)
	_big = _label(76, 0.66, Color("ffe9bd"), 800)
	_under = _label(34, 0.79, Color("f3f1ea"), 600)
	_says = _label(30, 0.165, Color("ffdf9c"), 600)
	_bars = Letterbox.new()
	add_child(_bars)


func _say_words() -> void:
	var big := ""
	var under := ""
	if stage == 0:
		for i in 4:
			if t > UP[i] + 0.55 and t < minf(UP[i] + 2.45, BREAK):
				big = "The %s" % giants.CAST[i].name
				under = giants.CAST[i].line
		if t > TITLE and t < TOUR - 0.3:
			big = "The Rising of the Henrys"
			under = "Stage 2"
	elif won > 11.4 and won < 17.5 and _camera:
		under = "“Lift your feet.”"
	_big.text = big
	_under.text = under
	var says := ""
	if stage == 2 and won <= 0.0 and game.state != Sandbox.State.BOARD and not game.menu.active and game.hud.visible:
		var who: Dictionary = giants.CAST[leg_now]
		var phase := phrase_now()
		if phase == 4:
			says = "All four, at once"
		elif phase == 5:
			says = "(they turn the page)"
		elif phase >= 0 and leg_now in SINGS[phase]:
			says = "%s: “%s”" % [who.name, who.words]
		if game.state == Sandbox.State.AIMING and not _once.has("job%d" % leg_now) and game.ball.settled:
			_once["job%d" % leg_now] = true
			game.hud.toast(who.job, 6.0)
	_says.text = says


func play(file: String, volume: float, pitch := 1.0) -> void:
	var path := course.gadget_folder.path_join("../sounds").path_join(file).simplify_path()
	if not FileAccess.file_exists(path):
		return
	var made := AudioStreamPlayer.new()
	made.stream = AudioStreamOggVorbis.load_from_file(path)
	made.volume_db = volume
	made.pitch_scale = pitch
	made.bus = "Room"
	add_child(made)
	made.play()
	made.finished.connect(made.queue_free)


func _hush(level: float) -> void:
	var bus := AudioServer.get_bus_index("Room")
	if bus >= 0 and AudioServer.get_bus_volume_db(bus) != level:
		AudioServer.set_bus_volume_db(bus, level)


func _exit_tree() -> void:
	_hush(0.0)
	if stage == 1 or not is_instance_valid(game):
		return
	_stop_filming()
	game._sun.visible = true
	game.get_viewport().positional_shadow_atlas_16_bits = true
	if _share > 0.0:
		game.get_viewport().scaling_3d_scale = _share
		_share = -1.0
	game._air.background_energy_multiplier = 1.0
	if not _was.is_empty():
		game.camera.distance = _was.distance
		game.camera.pitch = _was.pitch
