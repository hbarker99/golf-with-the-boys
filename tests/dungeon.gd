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
	await _lava()
	await _platform_gone()
	await _drawbridge()
	await _axe()
	await _fire()
	await _whirlwind()
	await _portal()
	await _upside_down()
	await _cannon()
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
		_check("the ball stays at %s" % spot.name, moved < 3.0 and game.shots == 0, "%.1f m" % moved)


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
	_check("lava is only where you can see it", not game.course.in_lava(tee) and game.course.in_lava(Vector3(-15, 1, -29)))


func _platform_gone() -> void:
	# Hit from a platform that has vanished by the time the ball comes back.
	game.go_to_spot(0)
	await _until(func() -> bool: return game.ball.settled, 4.0)
	game._before = {"at": Vector3(-15, 12, -29), "up": Vector3.UP, "yaw": 0.0, "loft": 45.0, "slider": 0.5, "club": 0, "shots": 0}
	game.shots = 1
	game._lost_ball(game.ball)
	await _ticks(360)
	_check("coming back to thin air only costs one stroke", game.shots == 2 and game.ball.global_position.z > -5.0, [game.shots, game.ball.global_position])


func _drawbridge() -> void:
	var bridge: Hazards.Drawbridge = _piece("drawbridge").get_child(0)
	var lever := _piece("lever").position
	var before := bridge.angle
	_throw(lever + Vector3(0, 1.0, 5), Vector3(0, 1, -14))
	await _ticks(360)
	_check("hitting the lever drops the drawbridge", before == 35.0 and bridge.angle == 0.0, bridge.angle)
	game._drop_ball(Vector3(-38, 16, -118))
	await _ticks(200)
	_check("the ball can lie on the drawbridge", absf(game.ball.global_position.y - 14.46) < 0.5, game.ball.global_position)
	game.course.trigger("drawbridge")
	await _ticks(400)
	_check("lifting it tips the ball off", game.ball.global_position.distance_to(Vector3(-38, 14.5, -118)) > 5.0, game.ball.global_position)


func _axe() -> void:
	var hits := 0
	for i in 8:
		_throw(Vector3(8, 4.3, -56), Vector3(0, 0, -14))
		await _ticks(100 + i * 23)
		if absf(game.ball.global_position.x - 8.0) > 1.0 or game.ball.global_position.z > -61.0:
			hits += 1
	_check("the axe hits some balls and misses others", hits > 0 and hits < 8, "%d of 8" % hits)


func _fire() -> void:
	var furthest := 0.0
	game._drop_ball(Vector3(14, 6.5, -106.3))
	for i in 120 * 12:
		await get_tree().physics_frame
		furthest = maxf(furthest, game.ball.global_position.x - 14.0)
	_check("dragon fire pushes the ball across the low road", furthest > 3.0, "%.1f m" % furthest)


func _whirlwind() -> void:
	var up := 0
	var landed := 0
	var ends := []
	game.course.calm = false
	for i in 12:
		var base := _piece("whirlwind").position
		_throw(base + Vector3(9, 1, 2).rotated(Vector3.UP, i), Vector3(-9, 0, -2).rotated(Vector3.UP, i))
		var top := [0.0]
		await _until(func() -> bool:
			top[0] = maxf(top[0], game.ball.global_position.y)
			return game.ball.settled or game.shots > 0, 16.0)
		if top[0] > 34.0:
			up += 1
		if game.ball.global_position.y > 25.0:
			landed += 1
		ends.append(game.ball.global_position.round())
	game.course.calm = true
	_check("the whirlwind lifts the ball", up >= 9, "%d of 12" % up)
	_check("it sometimes reaches the first island", landed >= 3, "%d of 12  %s" % [landed, ends])


func _portal() -> void:
	var portal := _piece("portal-terrace")
	var way := -portal.global_basis.z
	_throw(portal.position + Vector3.UP * 1.0 + way * 5.0, way * -12.0)
	await _ticks(60)
	_check("the portal leads to the castle", game.ball.global_position.z < -140.0, game.ball.global_position)
	await _until(func() -> bool: return game.ball.settled, 15.0)
	_check("and leaves you in there", game.ball.global_position.z < -132.0 and game.shots == 0, game.ball.global_position)


func _upside_down() -> void:
	var pad := _piece("flip-up").position
	game._drop_ball(pad + Vector3.UP)
	await _until(func() -> bool: return game.ball.settled and game.ball.up.y < 0.0, 20.0)
	var at := game.ball.global_position
	_check("the flip pad puts you under the island", at.y > 40.0 and at.y < 47.0 and game.shots == 0, at)
	var back := _piece("flip-back").position
	var safe := 0
	var ends := []
	for i in 8:
		game._drop_ball(back + Vector3.UP * 5.0)
		game.ball.place(back + Vector3(-1 + i * 0.2, -0.7, 4), Vector3.DOWN)
		game.ball.launch(Vector3(0.2, 0, -4 - i))
		game.state = Sandbox.State.ROLLING
		await _until(func() -> bool: return game.shots > 0 or (game.ball.up.y > 0.0 and game.ball.settled), 20.0)
		if game.shots == 0 and game.ball.global_position.y < 20.0:
			safe += 1
		ends.append(game.ball.global_position.round() if game.shots == 0 else "lava")
	_check("the other pad drops you back down, usually on land", safe >= 4, "%d of 8  %s" % [safe, ends])


func _cannon() -> void:
	game._drop_ball(_piece("cannon").position + Vector3(0, 2.0, 0))
	await _until(func() -> bool: return game.ball.global_position.z < -50.0, 8.0)
	_check("the cannon fires down the course", game.ball.global_position.z < -50.0, game.ball.global_position)


func _crystal() -> void:
	game.course.add_piece(_piece("crystal-1").data)
	var crystal: Crate = _piece("crystal-1").get_child(0)
	_throw(crystal.global_position + Vector3(0, 0.2, 5), Vector3(0, 0, -20))
	await _ticks(60)
	_check("crystals smash", not is_instance_valid(crystal) or crystal._broken)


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
	var volcano: Hazards.Volcano = _piece("volcano-rocks").get_child(0)
	volcano.throw(Vector2(-30, -66))
	await _ticks(400)
	var rock: Hazards.Rock = volcano._rocks[0]
	_check("a rock lands and stays", rock.freeze and rock.global_position.distance_to(Vector3(-30, 9, -66)) < 6.0, rock.global_position)
	var rib: Hazards.Falling = _piece("falling-rib").get_child(0)
	rib.wait = 0.1
	game._drop_ball(Vector3(4, 7, -49))
	await _ticks(500)
	_check("the rib comes down", rib._down)
	_check("and never traps the ball", not game._blocked(game.ball.global_position), game.ball.global_position)
