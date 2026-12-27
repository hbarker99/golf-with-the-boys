extends "res://tests/tests.gd"
## Checks which sounds play when, not what they sound like.
## Run: godot --headless --fixed-fps 120 res://tests/sounds.tscn -- --courses=/tmp/golf-sounds/courses


func _ready() -> void:
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	Purse.file_path = "user://club-test.json"
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	game.tour.on = false
	await _ticks(30)
	var sounds := game.sounds
	_check("every file is there", Sounds.FILES.all(func(file: String) -> bool: return sounds._clips.has(file)) and sounds._roll.stream != null)
	_check("every echo is a kind that exists, for a course that does", sounds._echoes.size() > 0 and sounds._echoes.keys().all(func(course: String) -> bool:
		return Sounds.ROOMS.has(sounds._echoes[course]) and FileAccess.file_exists(game.files.folder.path_join(course + ".json"))))
	var room := AudioServer.get_bus_index("Room")
	game._open_course("lincoln_6-nave")
	_check("the cathedral echoes", AudioServer.is_bus_effect_enabled(room, 0) and sounds._echo.room_size > 0.9)
	game._open_course("lincoln_3-castle-yard")
	_check("the castle yard doesn't", not AudioServer.is_bus_effect_enabled(room, 0))

	game._open_course("lincoln_4-prison-chapel")
	game.course.calm = true
	await _until(func() -> bool: return game.ball.settled, 6.0)
	game.slider = 0.3
	game.hit_ball()
	var heard := [0.0]
	for i in 60:
		await _ticks(1)
		heard[0] = maxf(heard[0], sounds._rolling)
	_check("a moving ball can be heard rolling", heard[0] > 0.02, heard[0])
	game.ball.hold()
	game.state = Sandbox.State.AIMING
	await _ticks(120)
	_check("and a still one can't", not sounds._roll.playing)

	sounds._crowd.stop()
	sounds.cup(1)
	game.crowd.holed(1, true)
	_check("a hole in one always gets the big cheer", sounds._crowd.stream == sounds._clips["crowd-wild"])
	_check("and its own notes", _last_clip(sounds) == sounds._clips["golf-cup-ace"])
	var spoke := 0
	for i in 40:
		spoke += int(sounds.crowd("crowd-miss", 0.99))
	_check("then the crowd rests", spoke == 0)
	for i in Sounds.CROWD_REST + 1:
		sounds.shot()
	_check("for a shot or two", sounds.crowd("crowd-miss", 0.9999))
	sounds.cup(4)
	_check("an ordinary score gets the four notes", _last_clip(sounds) == sounds._clips["golf-cup"])
	sounds.cup(Sounds.MANY)
	_check("too many gets the glum ones", _last_clip(sounds) == sounds._clips["golf-cup-many"])
	var oofs := []
	for i in 12:
		sounds.crowd("crowd-oof")
		oofs.append(sounds._crowd.stream)
	_check("never the same oof twice running", range(1, 12).all(func(i: int) -> bool: return oofs[i] != oofs[i - 1]))
	game.sounds.enter("sandbox")
	_check("a new course is quiet", not sounds._crowd.playing and not sounds._roll.playing)
	await _timing()
	var bare := Sounds.new()
	add_child(bare)
	bare.setup("user://nothing-here")
	bare.putt(0.5)
	bare.cup(1)
	bare.roll(10.0, 0.1)
	_check("without the files it falls back on the old sounds", _last_clip(bare) == bare._clips["holed"] and not bare.crowd("crowd-wild"))
	await _music()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _last_clip(sounds: Sounds) -> AudioStream:
	return sounds._players[(sounds._next - 1 + sounds._players.size()) % sounds._players.size()].stream


## The real songs aren't in the repo, so two other sounds stand in for them.
func _music() -> void:
	for each in get_tree().get_nodes_in_group("hole_music"):
		each.free()
	var line := {"id": "music", "type": "script", "songs": ["lincoln-bells.ogg", "private-nothing-here.ogg", "lincoln-moon.ogg"]}
	var starts := []
	for i in 3:
		var music := _gadget(line)
		await _ticks(5)
		starts.append(music.band.player.stream)
		_check("music plays, go %d" % (i + 1), music.band.player.playing and music.band.songs.size() == 2)
		music.free()
		await _ticks(20)
		_check("and fades out by itself", _bands().size() == 1 and _bands()[0].leaving)
		await _ticks(300)
		_check("until it is gone", _bands().is_empty())
	_check("each go starts with the other song", starts[0] != starts[1] and starts[0] == starts[2])
	var here := _gadget(line)
	await _ticks(5)
	var band: Node = here.band
	var at: AudioStream = band.player.stream
	here.free()
	var there := _gadget(line)
	await _ticks(30)
	_check("the next hole with the same songs keeps the band", there.band == band and not band.leaving and band.player.playing and band.player.stream == at and _bands().size() == 1)
	band.player.finished.emit()
	await _ticks(300)
	_check("the other song follows when one ends", band.player.stream != at and band.player.playing)
	there.free()
	await _ticks(300)
	var silent := _gadget({"id": "music", "type": "script", "songs": ["private-nothing-here.ogg"]})
	await _ticks(5)
	_check("without its songs a hole is just quiet", silent.band == null and _bands().is_empty())
	silent.free()


func _bands() -> Array[Node]:
	return get_tree().get_nodes_in_group("hole_music")


func _gadget(line: Dictionary) -> Node:
	var made: Node = load(game.course.gadget_folder.path_join("music.gd")).new()
	var piece := Piece.make(line, game.course)
	made.setup(piece)
	piece.free()
	add_child(made)
	return made


## Putts on the sandbox's flat green, and one off the end of the world.
func _timing() -> void:
	game._open_course("sandbox")
	await _ticks(30)
	var cup: Vector3 = game.crowd._cups()[0]
	var slow := await _putt(cup + Vector3(-0.85, 0, 6), cup + Vector3(-0.85, 0, 0), 5.1)
	_check("a slow near miss gets its ohh as the ball goes by", slow.said == "crowd-miss" and absf(slow.said_at - slow.near_at) < 0.2, slow)
	var short := await _putt(cup + Vector3(0, 0, 6), cup, 4.75)
	_check("one that dies at the lip gets it just before it stops", short.said == "crowd-miss" and short.near_at - short.said_at > 0.1 and short.near_at - short.said_at < 0.7, short)
	var fast := await _putt(cup + Vector3(-1.0, 0, 6), cup + Vector3(-1.0, 0, 0), 9.0)
	_check("a fast one doesn't", fast.said != "crowd-miss", fast)
	var good := 0
	for i in 8:
		var one := await _putt(cup + Vector3(i * 0.5 - 2.0, 0, 6), cup + Vector3(i * 0.1 - 0.35, 0, 0), 5.5 + i * 0.2)
		good += int(one.holed and one.said == "")
	_check("nobody groans at a putt that drops", good == 8, good)
	var off := await _putt(Vector3(0, 0.1, 47), Vector3(0, 0.1, 60), 20.0, 8.0)
	_check("off the edge gets its oof while the ball is still falling", off.said.begins_with("crowd-oof") and off.lost_at > off.said_at + 0.1, off)


## What was said about a putt, and when the ball was nearest to the cup.
func _putt(from: Vector3, to: Vector3, speed: float, lift := 0.0) -> Dictionary:
	var ball := game.ball
	var cup: Vector3 = game.crowd._cups()[0]
	# A holed ball is only put away once the step is over.
	await _ticks(2)
	game._drop_ball(from + Vector3.UP * (Ball.RADIUS + 0.02))
	await _until(func() -> bool: return ball.settled, 3.0)
	game.sounds._quiet_for = 0
	game.sounds._crowd.stop()
	game.sounds._crowd.stream = null
	game.slider = 0.1
	# Not a hole in one, which always gets a cheer.
	game.shots = 3
	game.hit_ball()
	game.crowd._luck = 0.0 if from.z > 40.0 else 0.9
	ball.launch((to - from).slide(Vector3.UP).normalized() * speed + Vector3.UP * lift, speed)
	var out := {"said": "", "said_at": INF, "near_at": 0.0, "lost_at": INF, "holed": false}
	var near := INF
	for i in 600:
		await _ticks(1)
		if out.said == "" and game.sounds._crowd.stream:
			out.said = game.sounds._clips.find_key(game.sounds._crowd.stream)
			out.said_at = i / 120.0
		if game.state != Sandbox.State.ROLLING:
			out.holed = game.state == Sandbox.State.HOLED
			out.lost_at = i / 120.0
			break
		if ball.global_position.distance_to(cup) < near - 0.001:
			near = ball.global_position.distance_to(cup)
			out.near_at = i / 120.0
	return out
