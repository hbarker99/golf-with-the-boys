extends "res://tests/round.gd"
## Hosts a game for four devices with three players each, and lets them play it to the end.
## Build the two programs first, in tools/stream:
##   go build -o /tmp/golfstream . && go build -o /tmp/golfbot ./bot
## Run: GOLF_STREAM=/tmp/golfstream GOLF_BOT=/tmp/golfbot GOLF_STREAM_ARGS="-near -source test -encoder libx264" \
##   godot --headless res://tests/stream.tscn -- --courses=/tmp/golf-stream/courses
## In real time, because the devices are. With WAIT=1 it leaves room for one more, a real browser.

var _bots: Array[int] = []


func _ready() -> void:
	if not FileAccess.file_exists(OS.get_environment("GOLF_STREAM")) or not FileAccess.file_exists(OS.get_environment("GOLF_BOT")):
		print("Set GOLF_STREAM and GOLF_BOT to the two programs. See the top of this file.")
		get_tree().quit(1)
		return
	super()


func _exit_tree() -> void:
	for each in _bots:
		OS.kill(each)


func _bot(id: String, players: int, more: PackedStringArray = []) -> void:
	var link: PackedStringArray = game.menu.guests.address.split("/#c=")
	_bots.append(OS.create_process(OS.get_environment("GOLF_BOT"),
		PackedStringArray(["-url", link[0], "-code", link[1], "-id", id, "-players", str(players), "-for", "150s"]) + more))


func _setting_up() -> void:
	var guests := game.menu.guests
	var broadcast: Broadcast = game.broadcast
	var real := OS.has_environment("WAIT")
	game._open_course("sandbox")
	await _ticks(60)
	game.open_menu()
	guests.host_wanted.emit(true)
	_check("it says what it is doing", not guests.hosting and not guests.news.is_empty())
	await _until(func() -> bool: return guests.hosting, 10.0)
	_check("hosting gives a link and a code", guests.hosting and guests.address.begins_with("http") and guests.code.length() == 5, guests.address)
	print("LINK ", guests.address)
	# The helper has been a guest itself by then, and nobody saw it.
	await _until(func() -> bool: return guests.health.get("way") == "inside" and guests.health.sound == "ok" and guests.health.picture == "ok", 40.0)
	_check("it says that the picture and the sound arrive", guests.health.get("way") == "inside" and guests.health.sound == "ok", guests.health)
	_check("and that this link is only for here", guests.health.get("link") == "near" and guests.verdict().get("title") == "Only on this computer", guests.verdict())
	_check("without anybody joining", guests.devices().is_empty())
	_check_verdicts(guests)
	game.menu.purse.count = 0
	# PHONE=1 is one real browser on its own, for as long as it likes.
	if OS.has_environment("PHONE"):
		await _until(func() -> bool: return not guests.devices().is_empty(), 40.0)
		await _tee_off()
		await _until(func() -> bool: return guests.devices().is_empty(), 100.0)
		get_tree().quit()
		return
	for i in 3 if real else 4:
		_bot("device%d" % i, 3, ["-drop", "14s"] if i == 1 else [])
	await _until(func() -> bool: return guests.players().size() == (10 if real else 12) and guests.devices().size() == 4, 40.0)
	_check("four devices and their players are in", guests.devices().size() == 4, guests.players().size())
	if not real:
		_bot("latecomer", 1)
		await _ticks(240)
		_check("a thirteenth player isn't", guests.players().size() == 12 and not "latecomer" in guests.devices())
	await _picture("hosting")
	await _tee_off()
	await _until(func() -> bool: return game.state == Sandbox.State.PASSING, 10.0)
	_check("everybody tees off", game.game_round != null and game.game_round.players.size() == guests.players().size())
	_check("nobody here is needed", game.turn_device() != "", game.turn_device())
	# The wrong device can't do anything.
	broadcast._press("somebody", {"b": 1.0, "a": [1.0, 0.0, 0.0, 0.0, 0.0, 0.0]})
	_check("only whoever is up can press anything", not Input.is_action_pressed("hit") and Input.get_axis("power_down", "power_up") == 0.0)
	_check_hints()


## The hints go with whatever the device that is up has, and leave the host's own alone.
func _check_hints() -> void:
	var broadcast := game.broadcast
	var up := game.turn_device()
	var before: Variant = broadcast._kinds.get(up)
	for kind: String in ["touch", "keys", "pad"]:
		broadcast._press(up, {"b": 0.0, "k": kind})
		_check("hints for %s" % kind, game.playing_with() == kind, game.playing_with())
	broadcast._press(up, {"b": 0.0, "k": "a banjo"})
	_check("nothing else counts", game.playing_with() == "pad", game.playing_with())
	# A finger turns the aim before they say they're ready. That doesn't start their go.
	var yaw := game.aim_yaw
	var old: Vector4 = broadcast._wanted.get(up, Vector4.ZERO)
	broadcast._press(up, {"b": 0.0, "k": "touch", "y": old.x + 15.0, "p": 0.6})
	_check("a phone can aim before ready", game.state == Sandbox.State.PASSING and absf(wrapf(yaw - 15.0 - game.aim_yaw, -180, 180)) < 0.01 and game.slider == 0.0, [yaw, game.aim_yaw, game.slider])
	broadcast._press(up, {"b": 0.0, "k": "touch", "y": old.x, "p": old.y})
	broadcast._kinds.erase(up)
	if before != null:
		broadcast._kinds[up] = before


func _check_verdicts(guests: Guests) -> void:
	var before := guests.health
	var well := {"link": "ok", "picture": "ok", "sound": "ok", "way": "ok"}
	for each: Array in [[{}, "ready"], [{"way": "wait"}, "wait"], [{"link": "wait"}, "wait"], [{"link": "slow", "way": "wait"}, "wait"], [{"way": "inside"}, "catch"], [{"way": "bad"}, "bad"],
			[{"link": "unsure"}, "catch"], [{"picture": "bad"}, "bad"], [{"link": "bad", "way": "wait"}, "bad"]]:
		guests.health = well.merged(each[0], true)
		_check("%s means %s" % [each[0], each[1]], guests.verdict().state == each[1], guests.verdict())
	guests.checked({"link": 5, "way": "a banjo"})
	_check("nonsense from the helper does no harm", not guests.verdict().is_empty())
	guests.health = {}
	_check("and nothing is said when nobody looked", guests.verdict().is_empty())
	guests.health = before


func _tee_off() -> void:
	game.menu._show_page("who")
	_focus("Choose holes")
	await _press(JOY_BUTTON_A)
	_focus("Second hole")
	await _press(JOY_BUTTON_A)
	_focus("Tee off, 1 hole")
	await _press(JOY_BUTTON_A)


func _turns() -> void:
	var round_now := game.game_round
	var seen := {}
	var away := [false, false]
	var end := Time.get_ticks_msec() + 100 * 1000
	var shown := 0
	while Time.get_ticks_msec() < end and game.game_round and not (seen.size() == round_now.players.size() and away[1]):
		await _ticks(10)
		for each in round_now.players:
			if each.goes > 0 or each.shots > 0:
				seen[each.name] = true
		var here := "device1" in game.menu.guests.devices()
		away[0] = away[0] or not here
		away[1] = away[1] or (away[0] and here)
		if seen.size() > shown and seen.size() % 4 == 0:
			shown = seen.size()
			await _picture("turn%d" % shown)
	_check("the device that dropped came back", away[1], away)
	_check("every player had a go from their own device", seen.size() == round_now.players.size(), "%d of %d" % [seen.size(), round_now.players.size()])
	game.menu.guests.kick("device0")
	await _ticks(60)
	_check("sent home", not "device0" in game.menu.guests.devices())
	game.menu.guests.host_wanted.emit(false)
	await _ticks(60)
	_check("then it all stops", not game.broadcast.running() and not game.menu.guests.hosting and game.menu.guests.devices().is_empty())
	_check("and nothing is left pressed", game.broadcast._held.is_empty() and game.broadcast._pushed.is_empty())


func _balls() -> void:
	pass


func _clock() -> void:
	pass


func _to_the_end() -> void:
	pass


func _records() -> void:
	pass


func _leaving() -> void:
	pass


func _alone() -> void:
	pass


func _paid() -> void:
	pass


func _crowd() -> void:
	pass
