extends Node
## Plays the sandbox by itself and checks that the physics behaves.
## Run: godot --headless --fixed-fps 120 res://tests/tests.tscn

var game: Sandbox
var failed := 0


func _ready() -> void:
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	await _ticks(120)
	await _power_curve()
	await _distances()
	await _backspin()
	await _spin_wears_off()
	await _surfaces()
	await _slope_rest()
	await _crates()
	await _explosion()
	await _falling_barrel()
	await _weights()
	await _bumper()
	await _cannon()
	await _platform()
	await _gravity()
	await _updraft()
	await _joins()
	await _hollow_wall()
	await _hole()
	await _lost()
	await _ball_to_ball()
	await _rebuild()
	await _in_step()
	await _pad()
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _check(what: String, passed: bool, detail: Variant = "") -> void:
	print("%s  %s  %s" % ["ok  " if passed else "FAIL", what, detail])
	if not passed:
		failed += 1


func _put(at: Vector3, yaw := 0.0) -> void:
	game._drop_ball(at)
	game.aim_yaw = yaw
	await _until(func() -> bool: return game.ball.settled, 4.0)


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 120):
		await get_tree().physics_frame
		if done.call():
			return true
	return false


func _shoot(club: int, step: int, loft := 45.0) -> bool:
	game.club = club
	game.slider = step / 40.0
	game.loft = loft
	game.hit_ball()
	return await _until(func() -> bool: return game.state != Sandbox.State.ROLLING, 45.0)


func _run() -> float:
	var flat := game.ball.global_position - game._from
	flat.y = 0
	return flat.length()


func _power_curve() -> void:
	var gains := []
	for section in 4:
		gains.append(PowerCurve.power((section + 1) / 4.0) - PowerCurve.power(section / 4.0))
	_check("each section adds more than the last", gains[0] < gains[1] and gains[1] < gains[2] and gains[2] < gains[3], gains)


func _distances() -> void:
	var last := 0.0
	var climbing := true
	for step in [5, 10, 20, 30, 40]:
		await _put(Vector3(80, 0.3, 50))
		var stopped := await _shoot(Sandbox.Club.WEDGE, step)
		var run := _run()
		print("      wedge %d/40: carry %.1f, total %.1f, high %.1f, %.1f s, stopped=%s" % [step, game._carry, run, game._peak, game._time, stopped])
		climbing = climbing and stopped and run > last
		last = run
	_check("wedge goes further with more power", climbing)
	_check("full wedge carries about twice the old 64 m", game._carry > 120 and game._carry < 138, game._carry)
	for step in [5, 10, 20, 30, 40]:
		await _put(Vector3(80, 0.3, 50))
		await _shoot(Sandbox.Club.PUTTER, step)
		print("      putter %d/40: %.1f m, high %.2f, %.1f s" % [step, _run(), game._peak, game._time])
	_check("putter stays on the floor", game._peak < 0.1, game._peak)
	await _put(Vector3(80, 0.3, 50))
	await _shoot(Sandbox.Club.WEDGE, 25)
	var first := game.ball.global_position
	game.retake()
	await _ticks(90)
	await _shoot(Sandbox.Club.WEDGE, 25)
	_check("the same shot lands in the same place", first.distance_to(game.ball.global_position) < 0.6, first.distance_to(game.ball.global_position))


func _backspin() -> void:
	game.club = Sandbox.Club.WEDGE
	var spins := []
	var rolls := []
	for loft in [15.0, 30.0, 45.0, 60.0, 75.0]:
		await _put(Vector3(80, 0.3, 50))
		game.club = Sandbox.Club.WEDGE
		game.slider = 0.75
		game.loft = loft
		game.hit_ball()
		spins.append(game.ball.angular_velocity.length() / loft)
		await _until(func() -> bool: return game.state != Sandbox.State.ROLLING, 45.0)
		rolls.append(_run() - game._carry)
		print("      %d° loft: carry %.1f, then %.1f" % [loft, game._carry, rolls[-1]])
	_check("the ball's real backspin grows in step with loft", spins.max() - spins.min() < 0.01, spins)
	_check("and steeper shots stop shorter", rolls[2] > rolls[3] and rolls[3] > rolls[4], rolls)


## Lands the same steep shot on a surface: spin left after each bounce, and how
## far it ends up from where it landed.
func _steep_landing(type: String) -> Dictionary:
	Surfaces.add_zone("test", type, Transform3D(Basis.IDENTITY, Vector3(80, 0, -112)), Vector3(40, 0, 315))
	await _put(Vector3(80, 0.3, 50))
	game.club = Sandbox.Club.WEDGE
	game.loft = 75.0
	game.slider = 0.75
	game.hit_ball()
	var spins := []
	while game.state == Sandbox.State.ROLLING and game._time < 45.0:
		var before := game.ball.linear_velocity.y
		await get_tree().physics_frame
		if game.ball.linear_velocity.y - before > 1.0:
			spins.append(game.ball.angular_velocity.x * Ball.RADIUS)
	Surfaces.remove_zone("test")
	return {"spins": spins, "roll": 50.0 - game.ball.global_position.z - game._carry}


func _spin_wears_off() -> void:
	var seen := {}
	for type in ["grass", "stone", "sand", "ice"]:
		seen[type] = await _steep_landing(type)
		print("      %s: %s" % [type, seen[type]])
	var grass: Array = seen.grass.spins
	_check("grass takes the spin off over several bounces", grass[0] > 8.0 and grass[1] > 4.0 and grass[1] < grass[0] * 0.8, grass)
	_check("then a steep shot creeps back", seen.grass.roll < -0.5 and seen.grass.roll > -12.0, seen.grass.roll)
	_check("sand takes most of it at once and stops the ball", seen.sand.spins[0] < grass[0] / 2.0 and absf(seen.sand.roll) < 2.5, seen.sand)
	_check("stone and ice leave most of it", seen.stone.spins[0] > grass[0] and seen.ice.spins[0] > grass[0])
	_check("so the ball runs on over them", seen.stone.roll > 5.0 and seen.ice.roll > 5.0)


func _surfaces() -> void:
	var runs := {}
	for spot in [["grass", Vector3(-4, 0.3, 50)], ["ice", Vector3(-28.5, 0.3, 36)], ["sand", Vector3(-28.5, 0.3, 6)]]:
		await _put(spot[1], 90.0 if spot[0] != "grass" else 0.0)
		await _shoot(Sandbox.Club.PUTTER, 8)
		runs[spot[0]] = _run()
	_check("ice runs furthest and sand stops you", runs.ice > runs.grass and runs.grass > runs.sand, runs)
	var highs := {}
	for spot in [["grass", Vector3(-20, 6, 56)], ["rubber", Vector3(-38, 6, 21)], ["sand", Vector3(-38, 6, 6)]]:
		game._drop_ball(spot[1])
		await _until(func() -> bool: return game.ball.global_position.y < 0.5, 3.0)
		await _until(func() -> bool: return game.ball.linear_velocity.y > 0.1, 1.0)
		var high := 0.0
		for i in 200:
			await get_tree().physics_frame
			high = maxf(high, game.ball.global_position.y)
		highs[spot[0]] = high
	_check("rubber bounces highest and sand hardly at all", highs.rubber > highs.grass and highs.grass > highs.sand + 0.5, highs)


func _slope_rest() -> void:
	await _put(Vector3(34, 0.3, 50))
	await _shoot(Sandbox.Club.PUTTER, 40)
	print("      putted up the ramp: high %.1f, ended %s" % [game._peak, game.ball.global_position])
	_check("a hard putt takes off from the ramp", game._peak > 3.2, game._peak)


func _crate_count() -> int:
	return get_tree().get_nodes_in_group("crates").size()


func _crates() -> void:
	await _ticks(60)
	var before := _crate_count()
	_check("crates sit still until something hits them", before == 18, before)
	await _put(Vector3(0, 0.3, 14))
	await _shoot(Sandbox.Club.PUTTER, 2)
	_check("a gentle tap breaks nothing", _crate_count() == before, _crate_count())
	await _put(Vector3(0, 0.3, 14))
	await _shoot(Sandbox.Club.PUTTER, 34)
	_check("a hard putt smashes crates", _crate_count() < before, "%d left, ball %s after %.1f m, %.1f s" % [_crate_count(), game.ball.global_position, _run(), game._time])


func _explosion() -> void:
	game._build_world()
	await _ticks(60)
	var before := _crate_count()
	await _put(Vector3(-4.6, 0.3, -9), 180.0)
	await _shoot(Sandbox.Club.PUTTER, 34)
	_check("a red one takes others with it", _crate_count() <= before - 3, "%d of %d left" % [_crate_count(), before])
	var thrown := game.ball.global_position.distance_to(Vector3(-4.6, 0.6, -1.6))
	_check("the blast throws the ball", thrown > 5.0, "%.1f m from the barrel" % thrown)


func _barrel(at: Vector3) -> Crate:
	var barrel := Crate.new()
	barrel.explosive = true
	barrel.position = at
	game.course.add_child(barrel)
	return barrel


## Barrels tipped off a crate in different ways should all go off.
func _falling_barrel() -> void:
	game._drop_ball(Vector3(80, 0.3, 50))
	var duds := []
	for push in [0.8, 1.2, 1.6, 2.0, 3.0]:
		for turn in [0.0, 25.0, 45.0]:
			var under := Crate.new()
			under.position = Vector3(80, 0.62, 0)
			game.course.add_child(under)
			var barrel := _barrel(Vector3(80, 1.85, 0))
			await _ticks(60)
			if not is_instance_valid(barrel):
				duds.append("went off early")
				continue
			# Lean on it until it drops off the side.
			var away := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(turn))
			for i in 400:
				if not is_instance_valid(barrel) or barrel.global_position.y < 1.6:
					break
				barrel.sleeping = false
				barrel.linear_velocity = Vector3(away.x * push, barrel.linear_velocity.y, away.z * push)
				await get_tree().physics_frame
			await _ticks(240)
			if is_instance_valid(barrel):
				duds.append([push, turn, barrel.global_position])
				barrel.queue_free()
			if is_instance_valid(under):
				under.queue_free()
			await _ticks(5)
	_check("a barrel that falls off a crate goes off", duds.is_empty(), duds)
	# Knocked over where it stands, it should not.
	var still := _barrel(Vector3(80, 0.62, 0))
	await _ticks(60)
	still.sleeping = false
	still.angular_velocity = Vector3(0, 0, -4)
	still.linear_velocity = Vector3(1.5, 0, 0)
	await _ticks(300)
	var survived := is_instance_valid(still)
	_check("a barrel tipped over on the floor does not", survived)
	if survived:
		still.queue_free()


## The same blast and the same putt should shift a light one further.
func _weights() -> void:
	var speeds := []
	var broken := []
	for weight: float in [0.6, 1.2, 10.0]:
		var crate := Crate.new()
		crate.weight = weight
		crate.position = Vector3(80, 0.62, 0)
		game.course.add_child(crate)
		var barrel := _barrel(Vector3(80, 0.62, 5.5))
		await _ticks(60)
		barrel.shatter(barrel.global_position)
		await _ticks(3)
		speeds.append(crate.linear_velocity.length())
		crate.queue_free()
		var target := Crate.new()
		target.weight = weight
		target.position = Vector3(80, 0.62, 30)
		game.course.add_child(target)
		await _put(Vector3(80, 0.3, 36))
		game.ball.launch(Vector3(0, 0, -12), 12.0)
		await _ticks(90)
		broken.append(not is_instance_valid(target))
		if is_instance_valid(target):
			target.queue_free()
		await _ticks(5)
	_check("blasts throw heavy crates less far", speeds[0] >= speeds[1] * 0.9 and speeds[2] < speeds[1] * 0.6 and speeds[2] > 0.5, speeds)
	_check("and heavy ones are harder to smash", broken == [true, true, false], broken)


func _bumper() -> void:
	await _put(Vector3(-14, 0.3, 17))
	game.club = Sandbox.Club.PUTTER
	game.slider = 0.5
	game.hit_ball()
	var fastest := 0.0
	for i in 240:
		await get_tree().physics_frame
		fastest = maxf(fastest, game.ball.linear_velocity.z)
	_check("bumpers kick the ball back", fastest > 11.0, fastest)
	await _until(func() -> bool: return game.state != Sandbox.State.ROLLING, 45.0)
	await _no_speed_lost()
	# One raised so that its bottom rim is just above the middle of the ball, over a thin floor.
	game.course.add_piece({"id": "deck", "type": "box", "size": [12, 0.1, 30], "at": [80, 3, -100]})
	var lowest := 9.0
	var down := 0.0
	for gap: float in [0.18, 0.22, 0.26, 0.3]:
		game.course.add_piece({"id": "high", "type": "bumper", "at": [80, 3.05 + gap + 0.6, -105]})
		await _ticks(5)
		for speed: float in [15.0, 30.0, 50.0]:
			game.ball.place(Vector3(80.1, 3.05 + Ball.RADIUS + 0.01, -95))
			await _ticks(30)
			game.ball.launch(Vector3(0, 0, -speed), speed)
			for i in 100:
				await get_tree().physics_frame
				if absf(game.ball.global_position.x - 80) < 5.5 and absf(game.ball.global_position.z + 100) < 14.0:
					lowest = minf(lowest, game.ball.global_position.y)
					down = minf(down, game.ball.linear_velocity.y)
	game.course.remove_piece("high")
	game.course.remove_piece("deck")
	_check("a bumper's bottom rim doesn't fire the ball into the floor", lowest > 3.1 and down > -9.0, [lowest, down])


## Whatever the angle and speed, the ball leaves a bumper as fast as it came.
func _no_speed_lost() -> void:
	var worst := 9.0
	for type: String in ["bumper", "mushroom"]:
		game.course.add_piece({"id": "kick", "type": type, "at": [80, 0.6 if type == "bumper" else 0.5, -105]})
		await _ticks(5)
		for speed: float in [5.0, 10.0, 25.0, 50.0]:
			for off: float in [0.0, 0.3, 0.6, 0.85]:
				game.ball.place(Vector3(80 + off, Ball.RADIUS + 0.01, -101))
				await _ticks(30)
				game.ball.launch(Vector3(0, 0, -speed), speed)
				var came := speed
				for i in 300:
					await get_tree().physics_frame
					if game.ball._bumps > 0:
						break
					came = game.ball.linear_velocity.length()
				await _ticks(24)
				# A little goes on rolling, or on climbing off a mushroom.
				var lost := 1.9 * 0.2 + (12.0 * 0.2 if type == "mushroom" else 0.0)
				var left := (game.ball.linear_velocity.length() + lost) / came
				if left < worst or game.ball._bumps == 0:
					worst = minf(worst, left if game.ball._bumps > 0 else 0.0)
					print("      %s at %.0f, %.2f off the middle: came at %.1f, left at %.1f" % [type, speed, off, came, game.ball.linear_velocity.length()])
		game.course.remove_piece("kick")
	_check("bumpers never slow the ball down", worst > 0.97, worst)
	# Boxed in by four of them, too tall to be thrown over, it still has to come to rest.
	for each: Array in [["n", 80, -108], ["s", 80, -102], ["e", 83, -105], ["w", 77, -105]]:
		game.course.add_piece({"id": "trap-" + each[0], "type": "bumper", "radius": 2.0, "height": 90.0, "at": [each[1], 45.0, each[2]]})
	game.ball.place(Vector3(80, 0.2, -105))
	await _ticks(30)
	game.ball.launch(Vector3(3, 0, -30), 30.0)
	var rested := await _until(func() -> bool: return game.ball.settled, 40.0)
	_check("and a ball trapped between them stops in the end", rested and game.ball._bumps > 10, game.ball._bumps)
	for each: String in ["n", "s", "e", "w"]:
		game.course.remove_piece("trap-" + each)


func _cannon() -> void:
	await _put(Vector3(-18, 0.3, -12))
	game.club = Sandbox.Club.PUTTER
	game.slider = 0.4
	game.hit_ball()
	var caught := await _until(func() -> bool: return game.ball.held, 5.0)
	_check("the cannon swallows the ball", caught)
	var shot := await _until(func() -> bool: return game.ball.linear_velocity.length() > 18.0, 4.0)
	_check("and fires it", shot, game.ball.linear_velocity)
	await _until(func() -> bool: return game.state != Sandbox.State.ROLLING, 45.0)
	print("      came down at %s" % game.ball.global_position)


func _platform() -> void:
	# Only just arrived, so that there is time for the ball to land before it leaves.
	await _until(func() -> bool: return get_tree().get_nodes_in_group("shuttles")[0].global_position.z < -20.0, 16.0)
	await _until(func() -> bool: return get_tree().get_nodes_in_group("shuttles")[0].global_position.z > -17.3, 16.0)
	game._drop_ball(Vector3(42, 3.3, -17.1))
	await _ticks(840)
	var at := game.ball.global_position
	_check("the platform carries a resting ball across", at.z < -29.0 and at.y > 2.8, at)
	_check("and you can hit from it", game.ball.settled, game.ball.rest_speed)


func _gravity() -> void:
	await _put(Vector3(-42, 0.3, -24))
	await _shoot(Sandbox.Club.PUTTER, 5)
	var ball := game.ball
	_check("the pad drops you on the ceiling", ball.up.y < 0 and ball.global_position.y > 9.0, ball.global_position)
	_check("you come to rest up there", ball.settled)
	game.aim_yaw = 90.0
	var from := ball.global_position
	await _shoot(Sandbox.Club.WEDGE, 6)
	_check("a wedge upside down goes down, then back to the ceiling", game._peak > 0.3 and ball.global_position.y > 8.5, "%.2f %s" % [game._peak, ball.global_position - from])
	ball.place(Vector3(-42, 9.7, -52.4), Vector3.DOWN)
	game.aim_yaw = 180.0
	await _until(func() -> bool: return ball.settled, 4.0)
	# Only watch the first drop: the floor pad further on can send it back up.
	game.club = Sandbox.Club.PUTTER
	game.slider = 0.15
	game.hit_ball()
	var dropped := await _until(func() -> bool: return ball.up.y > 0 and ball.global_position.y < 1.0, 6.0)
	_check("the ceiling pad brings you back", dropped, ball.global_position)
	await _until(func() -> bool: return game.state != Sandbox.State.ROLLING, 45.0)


func _updraft() -> void:
	game._drop_ball(Vector3(10, 0.4, 27))
	var up := await _until(func() -> bool: return game.ball.global_position.y > 7.0, 3.0)
	_check("the updraft lifts the ball", up, game.ball.global_position)
	await _until(func() -> bool: return game.ball.settled, 20.0)


func _hole() -> void:
	await _put(Vector3(0, 1.5, -41))
	await _shoot(Sandbox.Club.PUTTER, 4)
	_check("a decent putt drops in the hole", game.state == Sandbox.State.HOLED, game.ball.global_position)
	game.go_to_spot(0)
	_check("and you can start again", game.state == Sandbox.State.AIMING and game.shots == 0)


func _lost() -> void:
	await _put(Vector3(0, 0.3, 45), 180.0)
	var from := game.ball.global_position
	await _shoot(Sandbox.Club.WEDGE, 40)
	await _ticks(60)
	_check("off the edge costs a stroke and brings you back", game.shots == 2 and game.ball.global_position.distance_to(from) < 0.6, game.shots)


func _ball_to_ball() -> void:
	await _put(Vector3(0, 0.3, 30))
	game.add_extra_ball()
	await _ticks(200)
	var other: Ball = game._extras[0]
	var from := other.global_position
	await _shoot(Sandbox.Club.PUTTER, 25)
	_check("balls knock each other about", other.global_position.distance_to(from) > 3.0, other.global_position.distance_to(from))


## Rolls the ball and gives back how high it got and its hardest knock upwards.
func _roll(at: Vector3, yaw: float, speed: float, seconds: float, up := Vector3.UP) -> Dictionary:
	game.ball.place(at + up * (Ball.RADIUS + 0.01), up)
	await _ticks(40)
	var from := game.ball.global_position
	game.ball.launch(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw)) * speed, speed)
	game.state = Sandbox.State.ROLLING
	var top := 0.0
	var knock := 0.0
	var before := 0.0
	for i in int(seconds * 120):
		await get_tree().physics_frame
		top = maxf(top, (game.ball.global_position - from).dot(up))
		var rising := game.ball.linear_velocity.dot(up)
		knock = maxf(knock, rising - maxf(before, 0.0))
		before = rising
	return {"top": top, "knock": knock}


## Rolling should be smooth wherever two pieces of a course meet.
func _joins() -> void:
	for i in 24:
		game.course.add_piece({"id": "tile-%d" % i, "type": "box", "size": [6, 1, 6], "at": [70 + 6 * (i % 4), 0.5, -100 - 6 * (i / 4)]})
	await _ticks(5)
	var worst := 0.0
	for yaw: float in [0.0, 12.0, 30.0, -21.0]:
		for speed: float in [5.0, 12.0, 25.0, 50.0]:
			worst = maxf(worst, (await _roll(Vector3(78, 1, -98), yaw, speed, minf(1.5, 20.0 / speed))).top)
	_check("flush floors roll like one floor", worst < 0.05, worst)
	for i in 24:
		game.course.remove_piece("tile-%d" % i)
	var lines := []
	var clean := true
	for speed: float in [8.0, 20.0, 35.0, 50.0]:
		var got := await _roll(Vector3(34, 0, 42), 0.0, speed, 0.4)
		# At full speed the 23 degree slope takes 0.39 of it upwards, and no more than that.
		clean = clean and got.knock < speed * 0.12
		lines.append(got.knock)
	_check("the ball curves up a ramp instead of bouncing off it", clean, lines)
	game.course.add_piece({"id": "bank", "type": "box", "size": [8, 1, 12], "at": [80, 0, -104], "turn": [32, 0, 0]})
	await _ticks(5)
	var bare := await _roll(Vector3(80, 0, -88), 0.0, 25.0, 1.6)
	_check("a tilted box can be rolled up too", bare.top > 2.0 and bare.top < 14.0, bare)
	game.course.remove_piece("bank")
	var wall := await _roll(Vector3(80, 0, -240), 0.0, 50.0, 2.0)
	_check("a flat out hit on a wall hops a little", wall.top > 0.3 and wall.top < 1.3, wall.top)
	# Hills from a file: flat, then a climb, with a corner in the heights where they meet.
	var rows := []
	for j in 20:
		var row := []
		row.resize(8)
		row.fill(clampf((12 - j) * 0.6, 0.0, 3.0) + 2.0)
		rows.append(row)
	var hills := Node3D.new()
	hills.position = Vector3(75, 0, -130)
	game.add_child(hills)
	Ground.build(hills, {"step": 1.5, "heights": rows})
	await _ticks(5)
	lines.clear()
	clean = true
	for speed: float in [15.0, 30.0, 50.0]:
		var got := await _roll(Vector3(80, 2, -103), 0.0, speed, 8.0 / speed)
		clean = clean and got.knock < speed * 0.12
		lines.append(got.knock)
	_check("and it curves up hills", clean, lines)
	hills.queue_free()
	await _ticks(5)


## A course can bring walls of its own that are only a thin skin. The ball has to
## bounce off those like any other, at every angle.
func _hollow_wall() -> void:
	var wall := StaticBody3D.new()
	game.add_child(wall)
	var faces := PackedVector3Array()
	for corners: Array in [
			[Vector3(84, 0, -80), Vector3(84, 1.5, -80), Vector3(84, 0, -200), Vector3(84, 1.5, -200)],
			[Vector3(84, 1.5, -80), Vector3(85, 1.5, -80), Vector3(84, 1.5, -200), Vector3(85, 1.5, -200)]]:
		faces.append_array([corners[0], corners[1], corners[2], corners[2], corners[1], corners[3]])
	var skin := ConcavePolygonShape3D.new()
	skin.backface_collision = true
	skin.set_faces(faces)
	Build.collision(wall, skin)
	var worst := 1.0
	for degrees: float in [4.0, 10.0, 25.0, 50.0, 90.0]:
		for speed: float in [5.0, 15.0, 40.0]:
			game.ball.place(Vector3(83.4, Ball.RADIUS + 0.01, -100))
			await _ticks(50)
			var into := speed * sin(deg_to_rad(degrees))
			if into < 1.0:
				continue
			game.ball.launch(Vector3(into, 0, -speed * cos(deg_to_rad(degrees))), speed)
			var off := 0.0
			for i in 120:
				await get_tree().physics_frame
				off = maxf(off, -game.ball.linear_velocity.x)
			worst = minf(worst, off / into)
	_check("the ball comes off a hollow wall at every angle", worst > 0.2, worst)
	wall.queue_free()
	await _ticks(2)


func _rebuild() -> void:
	game._build_world()
	await _ticks(10)
	_check("rebuilding brings the crates back", _crate_count() == 18, _crate_count())


## Whatever moves by the clock alone is where the clock says, also after being rebuilt.
func _in_step() -> void:
	var kinds := {
		"shuttle": {"travel": [0, 0, -9], "period": 7},
		"blinker": {"period": 3, "gone": 1.2, "offset": 0.4},
		"axe": {"period": 2.6, "length": 6},
		"cannon": {},
		"planet": {"radius": 2, "sway": [1, 0, 0], "degrees": 80, "period": 6, "spin": [0, 50, 0]}}
	for kind: String in kinds:
		var from: Dictionary = kinds[kind]
		from.merge({"id": "one", "type": kind, "at": [0, 400, 0]})
		var other := from.duplicate()
		other.id = "two"
		other.at = [30, 400, 0]
		game.course.add_piece(from)
		await _ticks(200)
		# Two seconds later than the first.
		game.course.add_piece(other)
		await _ticks(2)
		_check("a second %s keeps time with the first" % kind, _same_pose("one", "two"))
		await _ticks(150)
		game.course.add_piece(from)
		await _ticks(2)
		_check("and so does a rebuilt one", _same_pose("one", "two"))
		game.course.remove_piece("one")
		game.course.remove_piece("two")
		await _ticks(2)
	var before := game.course.clock
	await _ticks(120)
	_check("the clock counts seconds", absf(game.course.clock - before - 1.0) < 0.02, game.course.clock - before)
	var told := Node3D.new()
	game.course.announce(told, &"set_position", [Vector3(1, 2, 3)])
	_check("announcing something does it", told.position == Vector3(1, 2, 3))
	told.free()


func _same_pose(one: String, two: String) -> bool:
	var a: Node3D = game.course.pieces[one].get_child(0)
	var b: Node3D = game.course.pieces[two].get_child(0)
	if a is Contraptions.Blinker:
		return a.shape.disabled == b.shape.disabled and a.visual.visible == b.visual.visible
	if a is Contraptions.Cannon:
		return a.barrel.basis.is_equal_approx(b.barrel.basis)
	return a.transform.is_equal_approx(b.transform)


func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await get_tree().process_frame
		await get_tree().process_frame


func _push_stick(axis: JoyAxis, amount: float, ticks: int) -> void:
	for value in [amount, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = value
		Input.parse_input_event(event)
		await _ticks(ticks if value != 0.0 else 2)


func _pad() -> void:
	await _put(Vector3(54, 0.3, 40))
	game.club = Sandbox.Club.WEDGE
	game.slider = 0.0
	await _push_stick(JOY_AXIS_LEFT_Y, -1.0, 20)
	_check("left stick up does nothing", game.slider == 0.0)
	await _push_stick(JOY_AXIS_LEFT_X, 1.0, 60)
	var full_push := game.slider
	_check("left stick right slides the power up", full_push > 0.2 and full_push < 0.4, full_push)
	await _push_stick(JOY_AXIS_LEFT_X, 0.5, 60)
	_check("a gentle push slides it slowly", game.slider - full_push < full_push * 0.5 and game.slider > full_push, game.slider - full_push)
	var charged := game.slider
	await _press(JOY_BUTTON_DPAD_UP)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check("the D-pad leaves the power alone", game.slider == charged)
	var yaw := game.aim_yaw
	await _push_stick(JOY_AXIS_RIGHT_X, 1.0, 30)
	_check("right stick right turns right", game.aim_yaw < yaw - 5.0, game.aim_yaw)
	var loft := game.loft
	await _push_stick(JOY_AXIS_RIGHT_Y, -1.0, 30)
	_check("right stick up adds loft", game.loft > loft + 3.0, game.loft)
	_check("aiming leaves the power alone", game.slider == charged)
	await _press(JOY_BUTTON_X)
	_check("X swaps club", game.club == Sandbox.Club.PUTTER)
	await _press(JOY_BUTTON_A)
	_check("A hits", game.state == Sandbox.State.ROLLING and game.shots == 1 and game.slider == 0.0)
	await _press(JOY_BUTTON_B)
	_check("B takes it back", game.state == Sandbox.State.AIMING and game.shots == 0)
	await _press(JOY_BUTTON_START)
	_check("Menu opens the sliders", game.hud.panel_open())
	var gravity := Tuning.value("gravity")
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check("D-pad changes a tuning slider, not the power", Tuning.value("gravity") > gravity and game.slider == 0.0, Tuning.value("gravity"))
	await _press(JOY_BUTTON_X)
	_check("X repeats the shot from the sliders", game.state == Sandbox.State.ROLLING and game.club == Sandbox.Club.PUTTER)
	await _press(JOY_BUTTON_B)
	_check("B closes the sliders", not game.hud.panel_open())
	Tuning.reset()
	await _until(func() -> bool: return game.state == Sandbox.State.AIMING and game.ball.settled, 20.0)
	await _press(JOY_BUTTON_Y)
	var from := game._place_at
	await _push_stick(JOY_AXIS_LEFT_Y, -1.0, 30)
	_check("Y picks the ball up and the stick moves it", game.state == Sandbox.State.PLACING and game._place_at.distance_to(from) > 2.0)
	await _press(JOY_BUTTON_A)
	_check("A puts it down", game.state == Sandbox.State.AIMING and not game.ball.held)
	var extras := game._extras.size()
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check("RB drops an extra ball", game._extras.size() == extras + 1)
