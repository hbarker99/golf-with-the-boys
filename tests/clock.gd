extends "res://tests/tests.gd"
## Checks that the shot clock only runs while you are deciding on a shot.
## Run: godot --headless --fixed-fps 120 res://tests/clock.tscn -- --courses=/tmp/golf-clock/courses

const COURSE := "dungeon"


func _ready() -> void:
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	Purse.file_path = "user://club-test.json"
	Tuning.reset()
	game = Sandbox.new()
	add_child(game)
	game.tour.on = false
	await _ticks(30)
	game._open_course("sandbox")
	_check("the clock is off for testing", not game.clock_on)
	game.clock_on = true
	_check("the sandbox has no clock", not game.has_clock())
	game._open_course(COURSE)
	game.course.calm = true
	_check("a real course does", game.has_clock() and game.time_left() == 150.0)
	await _until(func() -> bool: return game.thinking(), 4.0)
	_check("it runs while you think", absf(await _counted(120) - 1.0) < 0.05)

	game.slider = 0.2
	game.hit_ball()
	await _ticks(2)
	_check("it stops while the ball rolls", game.state == Sandbox.State.ROLLING and await _counted(30) == 0.0)
	await _until(func() -> bool: return game.thinking(), 20.0)
	var spent := game.thought
	_check("the next shot carries on from the same total", spent > 1.0 and await _counted(120) > 0.9 and game.thought > spent)
	game.retake()
	_check("taking a shot again doesn't give time back", game.thought > spent)
	await _until(func() -> bool: return game.thinking(), 4.0)

	game.open_menu()
	_check("not in the menu", await _counted(60) == 0.0)
	game.menu.close()
	game.toggle_editor()
	_check("not in the editor", game.editor.active and await _counted(60) == 0.0)
	game.toggle_editor()
	game.hud.toggle_panel()
	_check("not in the sliders", await _counted(60) == 0.0)
	game.hud.toggle_panel()
	game.notes.open()
	_check("not while drawing", await _counted(60) == 0.0)
	game.notes.close()
	game._start_placing()
	_check("not while moving the ball", await _counted(60) == 0.0)
	game._drop_ball(game.course.spot(0).at)
	_check("starting again gives it all back", game.time_left() == 150.0)

	await _until(func() -> bool: return game.thinking(), 4.0)
	game.thought = 149.5
	await _ticks(120)
	_check("when it runs out, you get a few seconds", game.time_left() == 0.0 and game.panic > 4.0 and game.panic < 5.0, game.panic)
	_check("with a big countdown", game.hud._panic.visible and game.hud._clock.text == "0:00", game.hud._toast.text)
	game.slider = 0.2
	game.hit_ball()
	await _ticks(2)
	_check("hitting in time is fine", game.state == Sandbox.State.ROLLING and not game.hud._panic.visible and game.shots == 1)
	await _until(func() -> bool: return game.thinking(), 20.0)
	await _ticks(5)
	_check("and the next shot gets its own five seconds", game.panic > 4.8, game.panic)
	game.open_menu()
	await _ticks(700)
	_check("which wait for you in the menu", game.panic > 4.8 and not game.timed_out)
	game.menu.close()
	var stop := game.shots
	# The dungeon may knock the ball about, which stops the clock for a while.
	await _until(func() -> bool: return game.timed_out, 20.0)
	_check("too slow ends the hole with 15 more", game.timed_out and game.state == Sandbox.State.HOLED and game.shots == stop + 15, game.shots)
	game.slider = 0.5
	game._lost_ball(game.ball)
	await _ticks(60)
	_check("and nothing more is added after that", game.state == Sandbox.State.HOLED and game.shots == stop + 15, game.hud._toast.text)
	await _press(JOY_BUTTON_A)
	_check("A starts again from the tee", game.shots == 0 and not game.timed_out and game.time_left() > 149.0)
	await _until(func() -> bool: return game.thinking(), 4.0)

	game.open_menu()
	game.menu.purse.count = 1
	game.menu._show_page("where")
	(game.menu._parts.clock as Button).pressed.emit()
	_check("the menu switches it off", not game.has_clock() and not game.menu._parts.clock.get_meta("on"))
	game.clock_on = true
	game._load_options()
	_check("and that is remembered", not game.clock_on)
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


## How many seconds the clock counts over so many steps.
func _counted(ticks: int) -> float:
	await _ticks(2)
	var before := game.thought
	await _ticks(ticks)
	return game.thought - before
