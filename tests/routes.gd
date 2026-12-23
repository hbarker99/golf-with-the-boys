extends Node
## Hits a lot of slightly wonky shots along each route of the lava dungeon and
## counts how many end in the lava. The slider is off by up to 5% and the aim by
## up to 5 degrees, either way.
## Run: godot --headless --fixed-fps 120 res://tests/routes.tscn
## Add "-- alive" to leave the axe, the fire and the random events in.

const COUNT := 150
const SECONDS := 22
## Name, from, to, loft, and the slider if it should not be worked out.
const SHOTS := [
	["tee to mushrooms", [0, 0], [6, -42], 60],
	["mushrooms to dragon", [7, -43], [10, -80], 60],
	["dragon to sheep", [9, -79], [12, -122], 60],
	["sheep up the ramp, putt", [2, -104], [-0.5, -133], 0, 0.55],
	["tee to middle rock", [0, 0], [-30, -66], 60],
	["middle rock to gate, putt", [-31, -68], [-37, -120], 0],
	["middle rock to gate, wedge", [-31, -68], [-38, -113], 60],
	["platforms spot to castle, wedge", [-31, -79], [-38, -150], 60],
	["island 1 to 2", [-66, -52], [-74, -84], 60],
	["island 2 to 3", [-74, -84], [-78, -114], 60],
	["island 3 to green", [-78, -114], [-40, -158], 60],
	["tee to whirlwind", [0, 0], [-59, -24], 60, 0.86],
	["hard putt from the tee", [0, 0], [9, -58], 0],
	["full wedge at drawbridge, 45", [0, 0], [-34, -118], 45, 1.0],
	["full wedge at drawbridge, 52", [0, 0], [-34, -115], 52, 1.0],
	["full wedge at drawbridge, 60", [0, 0], [-33, -112], 60, 1.0],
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
	game._build_world()
	var alive := "alive" in OS.get_cmdline_user_args()
	game.course.calm = not alive
	if not alive:
		var plain := game.files.read()
		plain.pieces = plain.pieces.filter(func(each: Dictionary) -> bool:
			return not each.get("type") in ["axe", "dragon", "geyser", "volcano", "falling", "sheep"] and not each.has("chance"))
		game.course.apply(plain)
	game.course.burned.connect(func(ball: Ball) -> void: burned[ball.get_instance_id()] = ball.global_position)
	game.course.ball_holed.connect(func(ball: Ball) -> void: holed[ball.get_instance_id()] = true)
	await _ticks(10)
	for shot: Array in SHOTS:
		var only := OS.get_environment("ONLY")
		if only != "" and not only in shot[0]:
			continue
		await _try(shot)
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


func _slider_for(share: float) -> float:
	for i in 400:
		if PowerCurve.power(i / 400.0) >= share:
			return i / 400.0
	return 1.0


func _try(shot: Array) -> void:
	var from := _ground(shot[1])
	var to := _ground(shot[2])
	var way := to - from
	var flat := Vector2(way.x, way.z).length()
	var putt: bool = shot[3] == 0
	var slider: float = shot[4] if shot.size() > 4 else _slider_for((flat + 1.4 * maxf(0.0, way.y)) / 148.0)
	var balls := {}
	for i in COUNT:
		var ball := game._new_ball(Color.WHITE)
		ball.collision_layer = 1 << 5
		ball.collision_mask = Build.SOLID | Build.LOOSE
		# Areas and gadgets look for loose things, but the balls must miss each other.
		ball.collision_layer |= Build.LOOSE
		ball.place(from + Vector3.UP * 0.25)
		balls[ball.get_instance_id()] = ball
	var all: Array = balls.values()
	for i in all.size():
		for j in i:
			all[i].add_collision_exception_with(all[j])
		all[i].add_collision_exception_with(game.ball)
	for ball: Ball in all:
		var speed := PowerCurve.speed(clampf(slider + randf_range(-0.05, 0.05), 0.02, 1.0),
			Tuning.value("putter_power" if putt else "wedge_power"))
		var loft: float = deg_to_rad(0.0 if putt else shot[3] + randf_range(-2, 2))
		var aim := Vector3(way.x, 0, way.z).normalized().rotated(Vector3.UP, deg_to_rad(randf_range(-5, 5)))
		ball.launch(aim * cos(loft) * speed + Vector3.UP * sin(loft) * speed,
			speed if putt else -Tuning.value("backspin") * speed * cos(PI / 4) * shot[3] / 45.0)
	burned.clear()
	holed.clear()
	var last := {}
	for tick in 120 * SECONDS:
		await get_tree().physics_frame
		for id: int in balls:
			if is_instance_valid(balls[id]):
				last[id] = balls[id].global_position
	var lava := 0
	var gone := 0
	var near := 0
	var castle := 0
	var miss := 0.0
	var resting := {"low": 0, "middle": 0, "high": 0, "islands": 0}
	for id: int in balls:
		if burned.has(id):
			lava += 1
			continue
		if not is_instance_valid(balls[id]):
			gone += 1
			continue
		var at: Vector3 = last[id]
		if Vector2(at.x - to.x, at.z - to.z).length() < 15.0:
			near += 1
		if at.z < -130.0:
			castle += 1
		resting["islands" if at.y > 24 else ("high" if at.y > 13.5 else ("middle" if at.y > 6.8 else "low"))] += 1
		balls[id].queue_free()
	print("%-33s slider %.2f  lava %2d%%  lost %d%%  near target %2d%%  in castle %2d%%  holed %d  %s" % [
		shot[0], slider, 100 * lava / COUNT, 100 * gone / COUNT, 100 * near / COUNT, 100 * castle / COUNT, holed.size(), resting])
	if "where" in OS.get_cmdline_user_args():
		_say_where(burned.values())
	await _ticks(3)


## Which 6 m squares the balls burned in, with the most first.
func _say_where(points: Array) -> void:
	var counts := {}
	for at: Vector3 in points:
		var key := "(%d, %d)" % [roundi(at.x / 6.0) * 6, roundi(at.z / 6.0) * 6]
		counts[key] = int(counts.get(key, 0)) + 1
	var keys := counts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return counts[a] > counts[b])
	var words := PackedStringArray()
	for key: String in keys.slice(0, 9):
		words.append("%s x%d" % [key, counts[key]])
	print("      burned at ", ", ".join(words))
