extends Node
## Plays the lava dungeon with a lot of putts at once, to see how fair it is.
## Run: godot --headless --fixed-fps 120 res://tests/routes.tscn
##
## First come slightly wonky shots along the road: the slider is off by up to 5%
## and the aim by up to 5 degrees, either way. Then, with "-- hunt", every
## direction and power from every stop, to find shots that skip too much.

const COUNT := 150
const SECONDS := 22
## The middle of the road, to tell how far along a ball ended up.
const ROAD: Array[Vector3] = [
	Vector3(0, 6, 0), Vector3(6, 5, -20), Vector3(9, 4, -38), Vector3(0, 4, -55), Vector3(0, 4, -69),
	Vector3(1, 4, -93), Vector3(-29, 8, -92), Vector3(-36.5, 9.6, -100), Vector3(-38, 14, -114),
	Vector3(-38, 14, -132), Vector3(-36, 14, -161)]
## Name, from, to, and the slider if it should not be worked out.
const SHOTS := [
	["tee to first bend", [0, 0], [9, -38]],
	["first bend to axe", [9, -38], [0, -53]],
	["through the axe", [0, -53], [2, -76]],
	["past the axe to dragon turn", [2, -76], [4, -92]],
	["past the dragon", [2, -93], [-29, -92]],
	["up the causeway", [-31, -92], [-37.5, -111]],
	["over the drawbridge", [-37.7, -109], [-39, -140]],
	["in the castle", [-39, -138], [-36, -161]],
	["detour: jump the lake, 0.70", [-6, 2], [-9.4, -5.6], 0.70],
	["detour: jump the lake, 0.76", [-6, 2], [-9.4, -5.6], 0.76],
	["detour: jump the lake, 0.83", [-6, 2], [-9.4, -5.6], 0.83],
	["detour: ramp from the dragon", [1, -93], [-0.6, -130], 0.66],
	["detour: broken ramp", [0, -103], [-0.6, -130], 0.66],
	["detour: broken ramp, harder", [0, -103], [-0.6, -130], 0.8],
	["detour: to the flip pad", [3, -92], [17, -99]],
	["flat out from the tee", [0, 0], [6, -20], 1.0],
	["flat out before the axe", [0, -53], [0, -90], 1.0],
	["flat out past the dragon", [2, -93], [-29, -92], 1.0],
	["flat out over the drawbridge", [-37.7, -109], [-37.8, -161], 1.0],
	# The best that the hunt came up with.
	["found: tee, off the bend wall", [0, 0], [10.3, -28.2], 0.52],
	["found: first bend over the rock", [9, -40], [-12.2, -61.2], 0.76],
	["found: axe over the dragon", [0, -53], [-10.3, -81.2], 0.84],
	["found: past the axe, up the ramp", [2, -74], [7.2, -103.5], 0.84],
	["found: dragon, up the ramp", [1, -93], [-1.6, -122.9], 0.84],
	["found: straight up the causeway", [-31, -92], [-38.8, -121.0], 0.60],
]

var game: Sandbox
var burned := {}
var holed := {}


func _ready() -> void:
	seed(5)
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	game.files.current = "dungeon"
	for shot: Array in SHOTS:
		var only := OS.get_environment("ONLY")
		if only != "" and not only in shot[0]:
			continue
		await _try(shot)
	if "hunt" in OS.get_cmdline_user_args():
		await _hunt()
	get_tree().quit()


func _ticks(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _ground(at: Array) -> Vector3:
	for start: float in [60.0, 22.0]:
		var hit := game._ground_below(Vector3(at[0], start, at[1]), Vector3.UP, 70.0)
		if hit and (start < 60.0 or hit.position.y < 47.0):
			return hit.position
	return Vector3(at[0], 1, at[1])


## The slider that rolls about this far on the flat, and a bit more for the climb.
func _slider_for(way: Vector3) -> float:
	var far := (Vector2(way.x, way.z).length() + 2.4 * way.y) / 354.0
	for i in 400:
		if PowerCurve.power(i / 400.0) >= far:
			return i / 400.0
	return 1.0


## Metres along the road, or 0 if the ball is nowhere near it.
func _along(at: Vector3) -> float:
	if at.z < -132.0 and at.x < 4.0 and at.x > -84.0 and at.y > 13.0:
		return 188.0
	var best := 9.0
	var found := 0.0
	var sum := 0.0
	for i in ROAD.size() - 1:
		var near := Geometry3D.get_closest_point_to_segment(at, ROAD[i], ROAD[i + 1])
		if near.distance_to(at) < best:
			best = near.distance_to(at)
			found = sum + ROAD[i].distance_to(near)
		sum += ROAD[i].distance_to(ROAD[i + 1])
	return found


## Hits all of them at once: [direction, speed] each. Returns where each one
## ended up, or null for the ones that were lost.
func _hit_all(from: Vector3, putts: Array) -> Array:
	var balls: Array[Ball] = []
	for putt: Array in putts:
		var ball := game._new_ball(Color.WHITE)
		# Things on the course should notice them, but they must miss each other.
		ball.collision_mask = Build.SOLID | Build.LOOSE
		for other in balls:
			ball.add_collision_exception_with(other)
		ball.add_collision_exception_with(game.ball)
		ball.place(from + Vector3.UP * 0.18)
		balls.append(ball)
	await _ticks(2)
	burned.clear()
	holed.clear()
	# Not all at the same moment, because the axe and the bridge keep moving.
	var order := range(putts.size())
	order.shuffle()
	for i: int in order:
		await _ticks(5)
		if is_instance_valid(balls[i]):
			balls[i].launch(putts[i][0] * putts[i][1], putts[i][1])
	await _ticks(120 * SECONDS)
	var ends := []
	for ball in balls:
		if not is_instance_valid(ball) or ball.is_queued_for_deletion():
			ends.append(null)
		else:
			ends.append(ball.global_position)
			ball.queue_free()
	await _ticks(3)
	return ends


func _try(shot: Array) -> void:
	game._build_world()
	_listen()
	await _ticks(5 + randi() % 600)
	var from := _ground(shot[1])
	var way := _ground(shot[2]) - from
	var slider: float = shot[3] if shot.size() > 3 else _slider_for(way)
	var aim := Vector3(way.x, 0, way.z).normalized()
	var putts := []
	for i in COUNT:
		putts.append([aim.rotated(Vector3.UP, deg_to_rad(randf_range(-5, 5))),
			PowerCurve.speed(clampf(slider + randf_range(-0.05, 0.05), 0.02, 1.0), Tuning.value("putter_power"))])
	var ends: Array = await _hit_all(from, putts)
	var gained := PackedFloat32Array()
	var lost := 0
	var near := 0
	var castle := 0
	for end: Variant in ends:
		if end == null:
			lost += 1
			continue
		gained.append(_along(end) - _along(from))
		near += int(Vector2(end.x - from.x - way.x, end.z - from.z - way.z).length() < 9.0)
		castle += int(_along(end) == 188.0)
	gained.sort()
	print("%-32s slider %.2f  lost %2d%%  near target %2d%%  in castle %2d%%  holed %d  moved on %.0f / %.0f / %.0f m" % [
		shot[0], slider, 100 * lost / COUNT, 100 * near / COUNT, 100 * castle / COUNT, holed.size(),
		gained[gained.size() / 10], gained[gained.size() / 2], gained[gained.size() * 9 / 10]] if gained.size() else "%s: all lost" % shot[0])
	if "where" in OS.get_cmdline_user_args():
		_say_where("burned", burned.values())
		_say_where("stopped", ends.filter(func(end: Variant) -> bool: return end != null))


func _listen() -> void:
	game.course.burned.connect(func(ball: Ball) -> void: burned[ball.get_instance_id()] = ball.global_position)
	game.course.ball_holed.connect(func(ball: Ball) -> void: holed[ball.get_instance_id()] = true)


## Looks for shots that get a long way however roughly you hit them. A shot that
## only works by a hair is luck, so it takes the average of its neighbours too.
func _hunt() -> void:
	await _ticks(10)
	const TURNS := 36
	const POWERS := 7
	for stop: Array in [["tee", 0, 0], ["first bend", 9, -40], ["before the axe", 0, -53], ["past the axe", 2, -74], ["dragon", 1, -93], ["causeway", -31, -92]]:
		var from := _ground([stop[1], stop[2]])
		var start := _along(from)
		var found := []
		for p in POWERS:
			game._build_world()
			_listen()
			await _ticks(5 + randi() % 600)
			var slider := 0.44 + 0.08 * p
			var putts := []
			for turn in TURNS:
				for k in 4:
					putts.append([Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(90.0 - turn * 5.0 + randf_range(-3, 3))),
						PowerCurve.speed(clampf(slider + randf_range(-0.04, 0.04), 0, 1), Tuning.value("putter_power"))])
			var ends: Array = await _hit_all(from, putts)
			for turn in TURNS:
				var total := 0.0
				var lost := 0
				var castle := 0
				for k in 4:
					var end: Variant = ends[turn * 4 + k]
					if end == null:
						lost += 1
						continue
					total += _along(end) - start
					castle += int(_along(end) == 188.0)
				found.append([total / 4.0, 90 - turn * 5, slider, lost, castle])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("best from %s:" % stop[0])
		for best: Array in found.slice(0, 5):
			print("    %4.0f m on average, turned %d, slider %.2f, %d of 4 lost, %d in the castle" % best)


## Which 6 m squares the balls ended up in, with the most first.
func _say_where(what: String, points: Array) -> void:
	var counts := {}
	for at: Vector3 in points:
		var key := "(%d, %d)" % [roundi(at.x / 6.0) * 6, roundi(at.z / 6.0) * 6]
		counts[key] = int(counts.get(key, 0)) + 1
	var keys := counts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	var words := PackedStringArray()
	for key: String in keys.slice(0, 9):
		words.append("%s x%d" % [key, counts[key]])
	print("      %s at " % what, ", ".join(words))
