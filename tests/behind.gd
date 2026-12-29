extends "res://tests/tests.gd"
## Checks that a shot from another device counts as made when they saw it.
## Run: godot --headless --fixed-fps 120 res://tests/behind.tscn -- --courses=/tmp/golf-behind/courses


func _ready() -> void:
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	Purse.file_path = "user://club-test.json"
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	game.tour.on = false
	await _ticks(30)
	game._open_course("sandbox")
	await _again()

	# Somebody sitting here: nothing changes.
	game.slider = 0.2
	var clock := game.course.clock
	game.hit_ball()
	_check("at home the clock just runs on", game.course.clock == clock)
	await _again()
	_check("ready for the next one", game.state == Sandbox.State.AIMING, game.state)

	# The power and the aim are still moving when they press.
	game.behind = 0.2
	var tick := Engine.physics_ticks_per_second
	var then := int(0.2 * tick)
	var yaws: Array[float] = []
	for i in 60:
		game.slider = 0.1 + i * 0.002
		game.aim_yaw = i * 0.5
		await get_tree().physics_frame
		yaws.append(game.aim_yaw)
	clock = game.course.clock
	game.hit_ball()
	_check("things go back as far as they were behind", absf(clock - game.course.clock - 0.2) < 0.001, clock - game.course.clock)
	_check("with the aim they saw", absf(game._before.yaw - yaws[-1 - then]) <= 1.01, [game._before.yaw, yaws[-1 - then]])
	_check("and the power", absf(game._before.slider - (0.1 + (59 - then) * 0.002)) <= 0.005, game._before.slider)
	_check("the clock never goes below nothing", _rewound() == 0.0)

	# A finger on a phone: up and down looks about, and two zoom.
	await _again()
	var kept_yaw := game.aim_yaw
	var pitch := game.camera.pitch
	var distance := game.camera.distance
	game.look_about(10.0, 1.0)
	_check("a finger going up looks up", absf(pitch - game.camera.pitch - 10.0) < 0.01, game.camera.pitch)
	_check("fingers twice as far apart are twice as close", absf(distance / game.camera.distance - 2.0) < 0.01, game.camera.distance)
	game.look_about(-10.0, -1.0)
	_check("and back, with the aim where it was", absf(distance - game.camera.distance) < 0.01 and game.aim_yaw == kept_yaw, game.camera.distance)

	# Something that jumps back next to a ball would fire it off.
	await _again()
	var bar := Bar.new()
	bar.course = game.course
	bar.add_child(_box(Vector3(1, 1, 4)))
	bar.sync_to_physics = true
	bar.collision_layer = Build.SOLID
	bar.at = game.ball.global_position + Vector3(Ball.RADIUS + 0.51, 0.4, 0)
	bar.began = game.course.clock
	game.course.add_child(bar)
	await _ticks(24)
	var layer := bar.collision_layer
	var fastest := 0.0
	game.course.rewind(0.2)
	for i in 4:
		await get_tree().physics_frame
		fastest = maxf(fastest, game.ball.linear_velocity.length())
	_check("nothing next to it gets fired off", fastest < 1.0, fastest)
	_check("and then it is solid again", bar.collision_layer == layer and layer != 0)
	bar.queue_free()

	# A touch screen decides, however late it is.
	await _again()
	var yaw := game.aim_yaw
	game.decide(12.5, 0.3)
	game.decide(-2.5, -1.0)
	game.hit_ball()
	_check("what a touch screen says is exact", absf(wrapf(yaw - 10.0 - game._before.yaw, -180, 180)) < 0.001 and game._before.slider == 0.3, [yaw, game._before.yaw, game._before.slider])

	# While the ball rolls, a finger turns the view and leaves the shot alone.
	game.behind = 0.0
	await _put(game.course.spot(0).at)
	await _until(func() -> bool: return game.state == Sandbox.State.AIMING and game.ball.settled, 6.0)
	game.slider = 0.6
	game.hit_ball()
	await _ticks(20)
	var going := game.ball.linear_velocity
	var tried := game.slider
	yaw = game.aim_yaw
	_check("the ball is on its way", game.state == Sandbox.State.ROLLING and going.length() > 1.0, going)
	game.decide(40.0, 0.7)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("a finger turns the view while it rolls", absf(wrapf(yaw - 40.0 - game.camera.yaw, -180, 180)) < 0.01, [yaw, game.camera.yaw])
	_check("but not the ball or the power", game.ball.linear_velocity.angle_to(going) < 0.02 and game.slider == tried, [going, game.ball.linear_velocity, game.slider])

	# A ball that stands on something that moves would lose it.
	await _again()
	var lift := AnimatableBody3D.new()
	lift.add_child(_box(Vector3(4, 0.4, 4)))
	lift.sync_to_physics = false
	lift.collision_layer = Build.SOLID
	game.course.add_child(lift)
	lift.global_position = game.ball.global_position + Vector3.UP * 3.0
	await _ticks(4)
	await _put(lift.global_position + Vector3.UP * 0.6)
	await _ticks(30)
	game.slider = 0.2
	clock = game.course.clock
	game.hit_ball()
	_check("nothing jumps out from under a ball", game.course.clock == clock, game.ball.global_position)
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _again() -> void:
	await _put(Vector3(80, 0.3, 50))
	await _until(func() -> bool: return game.state == Sandbox.State.AIMING and game.ball.settled, 6.0)
	await _ticks(60)


func _box(size: Vector3) -> CollisionShape3D:
	var made := CollisionShape3D.new()
	made.shape = BoxShape3D.new()
	made.shape.size = size
	return made


func _rewound() -> float:
	var kept := game.course.clock
	game.course.clock = 0.1
	game.course.rewind(0.25)
	var got := game.course.clock
	game.course.clock = kept
	return got


## Moves away from the ball at 4 m/s, by the clock.
class Bar extends AnimatableBody3D:
	var course: Course
	var at: Vector3
	var began: float

	func _physics_process(_delta: float) -> void:
		global_position = at + Vector3(4.0 * (course.clock - began), 0, 0)
