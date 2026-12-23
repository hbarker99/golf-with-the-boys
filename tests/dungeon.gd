extends Node
## Checks that everything in the lava dungeon does its job.
## Run: godot --headless --fixed-fps 120 res://tests/dungeon.tscn

var game: Sandbox
var failed := 0


func _ready() -> void:
	seed(3)
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	game.files.current = "dungeon"
	game._build_world()
	game.course.calm = true
	game.course.dice.seed = 7
	await _ticks(20)
	await _spots()
	await _clubs()
	await _lava()
	await _platform_gone()
	await _landing_elsewhere()
	await _drawbridge()
	await _axe()
	await _fire()
	await _whirlwind()
	await _portal()
	await _upside_down()
	await _crystal()
	await _events()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 120):
		await get_tree().physics_frame
		if done.call():
			return true
	return false


func _check(what: String, passed: bool, detail: Variant = "") -> void:
	print("%s  %s  %s" % ["ok  " if passed else "FAIL", what, detail])
	if not passed:
		failed += 1


func _piece(id: String) -> Piece:
	return game.course.pieces[id]


func _throw(from: Vector3, velocity: Vector3) -> void:
	game._drop_ball(from)
	game.ball.launch(velocity)
	game.state = Sandbox.State.ROLLING


func _spots() -> void:
	for i in game.course.spot_count():
		game.go_to_spot(i)
		await _until(func() -> bool: return game.ball.settled, 5.0)
		await _ticks(120)
		var spot := game.course.spot(i)
		var moved := game.ball.global_position.distance_to(spot.at)
		_check("the ball stays at %s" % spot.name, moved < 3.0 or spot.name == "Upside down" and game.shots == 0, "%.1f m" % moved)


func _lava() -> void:
	game.go_to_spot(0)
	await _until(func() -> bool: return game.ball.settled, 4.0)
	var tee := game.ball.global_position
	game.aim_yaw = 90
	game.club = Sandbox.Club.WEDGE
	game.loft = 60
	game.slider = 0.5
	game.hit_ball()
	game.ball.global_position = Vector3(-15, 12, -29)
	game.ball.linear_velocity = Vector3.ZERO
	await _until(func() -> bool: return game.state == Sandbox.State.AIMING, 6.0)
	_check("lava costs a stroke and sends you back", game.shots == 2 and game.ball.global_position.distance_to(tee) < 1.0, game.shots)
	_check("lava is only where you can see it", not game.course.in_lava(tee) and game.course.in_lava(Vector3(-15, -0.5, -29)))


func _platform_gone() -> void:
	# Hit from a platform that has vanished by the time the ball comes back.
	game.go_to_spot(0)
	await _until(func() -> bool: return game.ball.settled, 4.0)
	game._before = {"at": Vector3(-15, 12, -29), "up": Vector3.UP, "yaw": 0.0, "loft": 45.0, "slider": 0.5, "club": 0, "shots": 0}
	game.shots = 1
	game._lost_ball(game.ball)
	await _ticks(360)
	_check("coming back to thin air only costs one stroke", game.shots == 2 and game.ball.global_position.z > -5.0, [game.shots, game.ball.global_position])


## Something landing far away must not rescue a ball that is on its way into the lava.
func _landing_elsewhere() -> void:
	game.go_to_spot(0)
	await _until(func() -> bool: return game.ball.settled, 4.0)
	game.shots = 1
	game.state = Sandbox.State.ROLLING
	game.ball.place(Vector3(-15, 14, -29))
	await _ticks(20)
	game.course.shifted.emit()
	await _ticks(20)
	var at := game.ball.global_position
	_check("rocks landing elsewhere leave a flying ball alone", Vector2(at.x + 15, at.z + 29).length() < 0.5 and game.state == Sandbox.State.ROLLING, at)
	await _until(func() -> bool: return game.state == Sandbox.State.AIMING, 6.0)


func _drawbridge() -> void:
	var bridge: Hazards.Drawbridge = _piece("drawbridge").get_child(0)
	var seen := {}
	for i in 120 * 20:
		await get_tree().physics_frame
		seen[roundi(bridge.angle)] = true
	_check("the drawbridge goes up and down", seen.has(0) and seen.has(60))
	await _until(func() -> bool: return bridge.angle > 50.0, 20.0)
	var lever := _piece("lever").position
	_throw(lever + Vector3(4, 1.2, -1), Vector3(-10, 1, 2.5))
	await _ticks(120 * 6)
	_check("the lever holds it down", bridge._held > 10.0 and bridge.angle == 0.0, [bridge._held, bridge.angle])
	var over := 0
	for i in 5:
		game._drop_ball(Vector3(-37.8, 14.6, -109))
		await _until(func() -> bool: return game.ball.settled, 2.0)
		bridge._held = 20.0
		game.club = Sandbox.Club.PUTTER
		game.aim_yaw = -1.0 + i * 0.5
		game.slider = 0.35
		game.hit_ball()
		await _until(func() -> bool: return game.state == Sandbox.State.AIMING, 12.0)
		over += int(game.ball.global_position.z < -130.0)
	_check("a putt rolls over it into the castle", over >= 4, "%d of 5" % over)


func _axe() -> void:
	var hits := 0
	for i in 12:
		_throw(Vector3(0, 4.3, -56), Vector3(0, 0, -14))
		await _ticks(90 + i * 23)
		if absf(game.ball.global_position.x) > 1.0 or game.ball.global_position.z > -61.0:
			hits += 1
	_check("the axe hits some balls and misses others", hits > 1 and hits < 11, "%d of 12" % hits)


func _fire() -> void:
	var furthest := 0.0
	game._drop_ball(Vector3(-15, 7.4, -92))
	for i in 120 * 14:
		await get_tree().physics_frame
		furthest = maxf(furthest, game.ball.global_position.distance_to(Vector3(-15, 7, -92)))
	_check("dragon fire shoves the ball off the road", furthest > 3.0, "%.1f m" % furthest)


func _whirlwind() -> void:
	game.course.calm = false
	var data: Dictionary = _piece("whirlwind").data.duplicate()
	data["chance"] = 1.0
	game.course.add_piece(data)
	var up := 0
	var castle := 0
	for i in 12:
		_throw(_piece("whirlwind").position + Vector3(-6, 0.6, 1), Vector3(9, 0, -1))
		var top := [0.0]
		await _until(func() -> bool:
			top[0] = maxf(top[0], game.ball.global_position.y)
			return game.ball.settled or game.shots > 0, 16.0)
		up += int(top[0] > 28.0)
		castle += int(game.shots == 0 and game.ball.global_position.z < -132.0 and game.ball.global_position.y > 13.0)
	game.course.calm = true
	_check("the whirlwind lifts the ball", up >= 8, "%d of 12" % up)
	_check("and only sometimes drops it in the castle", castle >= 1 and castle <= 11, "%d of 12" % castle)


func _portal() -> void:
	_throw(Vector3(-36.5, 14.4, -178), Vector3(0, 0, -20))
	await _until(func() -> bool: return game.ball.global_position.z > -10.0, 3.0)
	await _until(func() -> bool: return game.ball.settled, 15.0)
	_check("overshooting the hole can send you back to the tee", game.ball.global_position.z > -8.0 and game.shots == 0, game.ball.global_position)


func _upside_down() -> void:
	# No course has a gravity pad at the moment, so put one down for the test.
	game.course.add_piece({"id": "test-pad", "type": "gravity_pad", "at": [17, 5.4, -99], "radius": 2.4})
	game._drop_ball(_piece("test-pad").position + Vector3.UP)
	await _until(func() -> bool: return game.ball.up.y < 0.0, 3.0)
	await _ticks(150)
	_check("a flip pad makes the ball fall upwards", game.ball.up.y < 0.0 and game.ball.global_position.y > 8.0, game.ball.global_position)
	game.course.remove_piece("test-pad")


func _clubs() -> void:
	game.go_to_spot(0)
	await _until(func() -> bool: return game.ball.settled, 4.0)
	_check("there is only the putter", game.club == Sandbox.Club.PUTTER and not game.course.has_club("wedge"))


func _crystal() -> void:
	game.course.add_piece({"id": "test-crystal", "type": "crystal", "at": [2, 5.8, -80]})
	var crystal: Crate = _piece("test-crystal").get_child(0)
	_throw(crystal.global_position + Vector3(0, 0.2, 5), Vector3(0, 0, -20))
	await _ticks(60)
	_check("crystals smash", not is_instance_valid(crystal) or crystal._broken)
	game.course.remove_piece("test-crystal")


func _events() -> void:
	game.course.calm = false
	game.course.dice.seed = 4
	for id in ["geyser-1", "falling-rib", "bank-block-1", "volcano-rocks"]:
		var data: Dictionary = _piece(id).data.duplicate()
		data["chance"] = 1.0
		game.course.add_piece(data)
	var geyser: Hazards.Geyser = _piece("geyser-1").get_child(0)
	geyser._wait = 0.2
	game._drop_ball(geyser.global_position + Vector3(2, 8, 0))
	var flung := game.ball
	var peak := 0.0
	for i in 400:
		await get_tree().physics_frame
		if is_instance_valid(flung):
			peak = maxf(peak, flung.global_position.y)
	_check("a geyser throws a ball up", peak > 14.0, peak)
	var rockfall := _piece("volcano-rocks").get_child(0)
	rockfall._wait = 0.0
	await _ticks(400)
	var rock: Hazards.Rock = rockfall._volcano._rocks[0]
	var off := INF
	for spot: Array in _piece("volcano-rocks").data.spots:
		off = minf(off, Vector2(rock.global_position.x, rock.global_position.z).distance_to(Vector2(spot[0], spot[1])))
	_check("a rock lands on one of its spots and stays", rock.freeze and off < 2.5, off)
	var rib: Hazards.Falling = _piece("falling-rib").get_child(0)
	rib.wait = 0.1
	game._drop_ball(Vector3(-3, 7, -76))
	await _ticks(500)
	_check("the rib comes down", rib._down)
	_check("and never traps the ball", not game._blocked(game.ball.global_position), game.ball.global_position)
