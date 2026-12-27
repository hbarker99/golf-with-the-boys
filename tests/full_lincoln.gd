extends "res://tests/menu.gd"
## Picks the full Lincoln round on the menu, and has four robots play all of it: two here and
## two on another device. Then does the same picking for the short one, which has to stay as it is.
## Run: godot --headless --fixed-fps 120 res://tests/full_lincoln.tscn
## With GOLF_STREAM, GOLF_BOT and GOLF_STREAM_ARGS as in tests/stream.gd, all four really join from
## the link, on two devices, which have to stay for the whole round. That takes a graphics card,
## and as long as the round does.
## It uses the real courses, and clears the coins and results, so give the copy its own name first.

const FULL: Array = ["lincoln_1b-steep-hill-pinball", "lincoln_2-castle-square", "lincoln_3-castle-yard", "lincoln_4-prison-chapel",
	"lincoln_5b-castle-dungeon-moonlight", "lincoln_6-castle-walls", "lincoln_7-cathedral-tower", "lincoln_6b-nave-boss"]
const SHORT: Array = ["lincoln_1b-steep-hill-pinball", "lincoln_2-castle-square", "lincoln_3-castle-yard", "lincoln_4-prison-chapel", "lincoln_10-big-head"]
const LONGEST := 1200.0

var _bots: Array[int] = []
var _linked := OS.has_environment("GOLF_STREAM")


func _ready() -> void:
	RenderingServer.render_loop_enabled = DisplayServer.get_name() != "headless"
	_clean_purse()
	DirAccess.remove_absolute(Sandbox.OPTIONS_PATH)
	Tuning.reset()
	seed(5)
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.menu.purse.settings.tour = "Never"
	game.tour.on = false
	game.menu.quick = true
	await _ticks(60)
	var menu := game.menu
	if _linked:
		await _join()
	else:
		menu.purse.count = 2
		menu.guests.arrive("phone", "The other sofa", [{"name": "Cat"}, {"name": "Dan"}])
	menu._show_page("where")
	await _ticks(5)
	_card_named("Full Lincoln").pressed.emit()
	_check("the whole round is picked", menu._options.holes == FULL and _has_words("All 8 picked"), menu._options.holes)
	var words := " ".join(menu._parts.holes.find_children("*", "Label", true, false).map(func(each: Label) -> String: return each.text)).to_lower()
	_check("its holes are listed, with nothing given away", words.contains("nave") and not words.contains("test") and not words.contains("boss"), words)
	await _picture("full")
	_card_named("Lincoln").pressed.emit()
	_check("the short one lets go of it", _sorted(menu._options.holes) == _sorted(SHORT) and not menu._options.has("whole"), menu._options.holes)
	await _picture("short")
	_card_named("Full Lincoln").pressed.emit()
	_card_named("Full Lincoln").pressed.emit()
	_check("a second press puts it back", menu._options.holes.is_empty() and menu._parts.tee.disabled)
	_card_named("Lincoln").pressed.emit()
	menu._tee_off()
	await _until(func() -> bool: return game.game_round != null and game.game_round.hole == 0, 400.0)
	_check("the short round is what it always was", game.game_round.holes == SHORT, game.game_round.holes)
	game.end_round()
	await _ticks(10)
	menu._show_page("where")
	await _ticks(5)
	_card_named("Full Lincoln").pressed.emit()
	menu._tee_off()
	await _until(func() -> bool: return game.game_round != null and game.game_round.hole == 0, 400.0)
	_check("the full round starts", game.game_round.holes == FULL and game.game_round.players.size() == 4, game.game_round.holes)
	_check("with the others on their own device", not game.game_round.players[3].device.is_empty())
	await _play()
	var purse := menu.purse
	var kept := purse.rounds()
	_check("the round is kept", kept.size() == 1 and purse.holes_of(int(kept[0].round)).size() == 8)
	_check("with all eight scores each", kept.size() == 1 and kept[0].players.all(func(each: Dictionary) -> bool: return each.scores.size() == 8), kept[0].players if kept else "")
	_check("under a name that says which", kept.size() == 1 and menu._round_title(kept[0]) == "Lincoln, 8 holes", menu._round_title(kept[0]) if kept else "")
	var again := Purse.new()
	_check("and is still there next time", again.rounds().size() == 1 and again.holes_of(int(again.rounds()[0].round)).size() == 8)
	game.round_options = {}
	game._load_options()
	menu.open(game.files.titles(), game.files.current, false, false, false, game.round_options)
	menu._show_page("where")
	await _ticks(5)
	_check("the full round is still picked next time", menu._options.holes == FULL and menu._options.get("whole") == "lincoln-full", menu._options.holes)
	menu._show_page("results")
	await _picture("results")
	print("FAILED: %d" % failed if failed else "ALL PASSED")
	get_tree().quit(1 if failed else 0)


func _join() -> void:
	var guests := game.menu.guests
	guests.host_wanted.emit(true)
	await _until(func() -> bool: return guests.hosting, 20.0)
	var link: PackedStringArray = guests.address.split("/#c=")
	game.menu.purse.count = 0
	for i in 2:
		_bots.append(OS.create_process(OS.get_environment("GOLF_BOT"), PackedStringArray(["-url", link[0], "-code", link[1],
			"-id", "device%d" % i, "-players", "2", "-for", "%ds" % LONGEST, "-lazy",
			"-log", ProjectSettings.globalize_path("user://watch%d.txt" % i)])))
	await _until(func() -> bool: return guests.players().size() == 4, 40.0)
	_check("two devices joined from the link", guests.devices().size() == 2 and guests.players().size() == 4, guests.devices())


func _exit_tree() -> void:
	for each in _bots:
		OS.kill(each)


## Two putts each on every hole, and then it's in. The rides and the scores run their whole length.
func _play() -> void:
	var now := game.game_round
	var hole := -1
	var riding := false
	var since := 0.0
	var clock := 0.0
	var problems := []
	while clock < LONGEST and game.game_round == now:
		await get_tree().physics_frame
		clock += 1.0 / 120.0
		if now.hole != hole:
			hole = now.hole
			game.course.problem.connect(func(text: String) -> void: problems.append(text))
			print("  %6.1f s  hole %d of %d, %s" % [clock, hole + 1, now.holes.size(), game.files.title(game.files.current)])
			_check("everybody is there", now.balls().size() == 4 and game.files.current == FULL[hole]
				and game.menu.guests.devices().size() == (2 if _linked else 1), game.menu.guests.devices())
		if game.ride.active != riding:
			riding = game.ride.active
			if riding:
				since = clock
			else:
				print("  %6.1f s  a ride of %.1f s" % [clock, clock - since])
				_check("it got there by itself", clock - since < Ride.TOO_LONG, clock - since)
		if game.ride.active and not game.ride.landing:
			continue
		if game.state == Sandbox.State.PASSING:
			now.ready_up()
		elif game.state == Sandbox.State.AIMING:
			for i in 10:
				await get_tree().physics_frame
			clock += 10.0 / 120.0
			if game.shots >= 2:
				# The way the cup says it, because the last hole listens for that.
				game.course.ball_holed.emit(game.ball)
			else:
				game.slider = 0.4
				game.hit_ball()
		elif game.state == Sandbox.State.BOARD:
			for i in 60:
				await get_tree().physics_frame
			clock += 0.5
			await _picture("board%d" % hole)
			now.carry_on()
	_check("it went all the way", hole == 7 and game.game_round == null, "%.0f s" % clock)
	_check("nothing went wrong on the way", problems.is_empty(), problems)


func _card_named(title: String) -> Button:
	for w in game.menu._worlds.size():
		if game.menu._worlds[w].title == title:
			return game.menu._parts["world%d" % w]
	return null


func _has_words(text: String) -> bool:
	return game.menu._holder.find_children("*", "Label", true, false).any(func(each: Label) -> bool: return each.text == text)


func _sorted(all: Array) -> Array:
	var made := all.duplicate()
	made.sort()
	return made
