class_name Broadcast
extends Node
## Lets people on other devices play along in a web browser.
##
## The game runs only here. A helper next to it (tools/stream) films the game's window,
## sends the picture to every device and sends back what they press. While it is a
## device's go, its buttons work like a controller plugged in here. The host's own
## controller always works too, so a lost connection never stops the game.

## What a guest may press: hit, slow aiming and looking about. Not the menu.
const BUTTONS: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
## In the order the page sends them.
const AXES: Array[JoyAxis] = [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y,
	JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
## A controller number that no real one gets.
const PAD := 90
## The page repeats what is held five times a second. After this long without a word,
## the line has gone and everything is let go.
const SILENCE := 1.0
## From the game drawing a picture to that picture leaving, in seconds. The device adds the rest.
const FILMING := 0.05
## However bad somebody's line is, a shot goes back no further than this.
const MOST_BEHIND := 0.35
## No letters or numbers that look like each other.
const LETTERS := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"
const PROBLEMS := {
	"picture": "The picture isn't getting out. It'll keep trying.",
	"sound": "No sound for the others. Read it out to them.",
	"link": "The link has closed. Stop hosting and start again for a new one.",
}

var game: Sandbox
var guests: Guests
## Where the helper is, and anything extra to tell it. Tests change these.
var helper := OS.get_executable_path().get_base_dir().path_join("stream/golfstream.exe")
var extra: PackedStringArray = []

var _server: TCPServer
var _line: StreamPeerTCP
var _pid := -1
var _token := ""
var _code := ""
var _inbox := PackedByteArray()
var _trusted := false
var _ears: AudioEffectCapture
var _told := {}
var _stage := {}
## How the game keeps up, for the log: since when, how many pictures, the longest one.
var _paced := 0
var _pictures := 0
var _longest := 0
var _picture_at := 0
## Pictures are sent from another thread.
var _mail := Mutex.new()

var _small: SubViewport
var _film_every := 0
var _filmed := 0
var _sending := -1
## Which frame the small copy was last drawn in, until it is sent.
var _drawn := -1

var _held := {}
var _pushed := {}
var _quiet := 0.0
## Buttons still down from before their go, or from the go before.
var _stale := 0
## What each device has down, also while it is somebody else's go.
var _down := {}
## How late every device gets to see things and to say so, in seconds.
var _late := {}
## How far every touch screen has turned the aim in all, its power, how far it has looked up
## and zoomed in. Only what changes counts.
var _wanted := {}
## What every device plays with: "touch", "keys" or "pad".
var _kinds := {}


func _ready() -> void:
	process_priority = -10
	if OS.has_environment("GOLF_STREAM"):
		helper = OS.get_environment("GOLF_STREAM")
		extra = OS.get_environment("GOLF_STREAM_ARGS").split(" ", false)
	guests = game.menu.guests
	# Without the helper the menu keeps its door closed.
	if not FileAccess.file_exists(helper):
		return
	guests.host_wanted.connect(func(on: bool) -> void:
		if on:
			start()
		else:
			stop())
	guests.kicked.connect(func(device: String) -> void: _say({"t": "kick", "to": device}))
	game.turn_changed.connect(_change_turn)


func _exit_tree() -> void:
	stop()


func running() -> bool:
	return _server != null


func start() -> void:
	if running():
		return
	_server = TCPServer.new()
	if _server.listen(0, "127.0.0.1") != OK:
		_server = null
		guests.status("Couldn't get the door open. Try again.")
		return
	var crypto := Crypto.new()
	_token = crypto.generate_random_bytes(24).hex_encode()
	_code = ""
	for each in crypto.generate_random_bytes(5):
		_code += LETTERS[each % LETTERS.length()]
	var folder := helper.get_base_dir()
	var words: PackedStringArray = ["-game", "127.0.0.1:%d" % _server.get_local_port(), "-code", _code,
		"-rate", str(int(AudioServer.get_mix_rate())), "-target", OS.get_executable_path().get_file(),
		"-log", ProjectSettings.globalize_path("user://stream.txt")]
	if FileAccess.file_exists(folder.path_join("cloudflared.exe")):
		words.append_array(["-tunnel", folder.path_join("cloudflared.exe")])
	if FileAccess.file_exists(folder.path_join("ffmpeg.exe")):
		words.append_array(["-ffmpeg", folder.path_join("ffmpeg.exe")])
	if FileAccess.file_exists(folder.path_join("ice.json")):
		words.append_array(["-ice", folder.path_join("ice.json")])
	words.append_array(extra)
	# Other programs can read a program's arguments, but not this.
	OS.set_environment("GOLF_TOKEN", _token)
	_pid = OS.create_process(helper, words)
	OS.unset_environment("GOLF_TOKEN")
	if _pid < 0:
		stop()
		guests.status("Couldn't start the bit that does the streaming.")
		return
	guests.status("Getting you a link. This takes a few seconds. If Windows asks about golfstream, allow it.")


func stop() -> void:
	if not running():
		return
	_let_go()
	_stop_filming()
	_server.stop()
	_server = null
	if _line:
		# The helper goes when its line does, and tidies up after itself.
		_line.disconnect_from_host()
		_line = null
	elif _pid > 0:
		OS.kill(_pid)
	_pid = -1
	_trusted = false
	_inbox.clear()
	_told.clear()
	_stage.clear()
	_paced = 0
	_picture_at = 0
	_down.clear()
	_late.clear()
	_wanted.clear()
	_kinds.clear()
	game.behind = 0.0
	_listen(false)
	guests.closed()


func _process(delta: float) -> void:
	if not running():
		return
	if _line == null:
		if _server.is_connection_available():
			_line = _server.take_connection()
			_line.set_no_delay(true)
		elif not OS.is_process_running(_pid):
			_give_up()
		return
	_line.poll()
	if _line.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		_give_up()
		return
	_read()
	if not running():
		return
	_send_sound()
	_tell_stage()
	_tell_pace()
	game.behind = minf(MOST_BEHIND, _late[game.turn_device()] + FILMING) if _late.has(game.turn_device()) else 0.0
	if not (_held.is_empty() and _pushed.is_empty()):
		_quiet += delta
		if _quiet > SILENCE:
			_let_go()


func _give_up() -> void:
	stop()
	guests.status("The streaming stopped. Start hosting again for a new link.")


# --- Talking to the helper --------------------------------------------------

func _read() -> void:
	var size := _line.get_available_bytes()
	if size > 0:
		_inbox.append_array(_line.get_data(size)[1])
	var at := 0
	while _inbox.size() - at >= 5:
		var length := _inbox.decode_u32(at + 1)
		if length > 1 << 20:
			_give_up()
			return
		if _inbox.size() - at < 5 + length:
			break
		var said: Variant = JSON.parse_string(_inbox.slice(at + 5, at + 5 + length).get_string_from_utf8())
		at += 5 + length
		if said is Dictionary:
			_hear(said)
		if not running():
			return
	if at > 0:
		_inbox = _inbox.slice(at)


func _send(letter: String, body: PackedByteArray) -> void:
	_mail.lock()
	if _line == null or not _trusted:
		_mail.unlock()
		return
	var head := PackedByteArray([letter.unicode_at(0), 0, 0, 0, 0])
	head.encode_u32(1, body.size())
	_line.put_data(head + body)
	_mail.unlock()


func _say(message: Dictionary) -> void:
	_send("J", JSON.stringify(message).to_utf8_buffer())


func _hear(said: Dictionary) -> void:
	if not _trusted:
		# Any program here could have connected. Only ours knows the token.
		if said.get("t") != "hello" or said.get("token") != _token:
			_give_up()
			return
		_trusted = true
		_listen(true)
		_change_turn(game.turn_now(), game.turn_device())
		_tell_stock()
		return
	var device := str(said.get("device", ""))
	match said.get("t"):
		"ready":
			if not said.get("tunnel", false):
				guests.open("%s/#c=%s" % [said.local, _code], _code)
		"open":
			guests.open("%s/#c=%s" % [said.address, _code], _code)
		"problem":
			push_warning("Streaming: %s" % said.get("text", ""))
			guests.status(PROBLEMS.get(said.get("what"), "The streaming isn't happy. It'll keep trying."))
		"film":
			_film(int(said.width), int(said.height), int(said.fps))
		"health":
			guests.checked(said)
		"fine":
			guests.status("")
		"arrive":
			_tell_stock()
			var given: Variant = said.get("players")
			var asked: Array = given if given is Array else []
			var kept := guests.arrive(device, str(said.get("title", "")), asked)
			if kept.is_empty():
				_say({"t": "no", "why": "full", "to": device})
			else:
				_say({"t": "you", "to": device, "names": kept.map(func(each: Dictionary) -> String: return each.name), "asked": asked.size()})
		"leave":
			guests.leave(device)
			_down.erase(device)
			_late.erase(device)
			_wanted.erase(device)
			_kinds.erase(device)
			if device == game.turn_device():
				_let_go()
		"pad":
			if said.get("pad") is Dictionary:
				_press(device, said.pad)


## Latest news goes to everybody, and the helper repeats it to whoever comes later.
func _change_turn(player: int, device: String) -> void:
	_stale = _down.get(device, 0)
	_let_go()
	var called := ""
	if player >= 0:
		called = game.game_round.players[player].name
	_say({"t": "turn", "player": player, "device": device, "name": called})


## So that a phone shows the right buttons, and none while there is nothing to press.
func _tell_stage() -> void:
	var now := "wait"
	if game.turn_now() >= 0 and not game.cover.down():
		match game.state:
			Sandbox.State.PASSING:
				now = "ready"
			Sandbox.State.AIMING:
				now = "aim"
			_:
				now = "roll"
	# Phones put theirs on top of the game's power bar.
	var all := game.hud.power_bar.get_viewport_rect().size
	var at := game.hud.power_bar.get_global_rect()
	var stage := {"t": "stage", "now": now, "bar": [snappedf(at.position.x / all.x, 0.0001), snappedf(at.position.y / all.y, 0.0001),
		snappedf(at.end.x / all.x, 0.0001), snappedf(at.end.y / all.y, 0.0001)]}
	if stage != _stage:
		_stage = stage
		_say(stage)


func _tell_pace() -> void:
	var now := Time.get_ticks_usec()
	_pictures += 1
	_longest = maxi(_longest, now - _picture_at) if _picture_at else 0
	_picture_at = now
	if now - _paced < 5000000:
		return
	if _trusted and _paced:
		_say({"t": "pace", "fps": snappedf(_pictures * 1e6 / (now - _paced), 0.1), "worst": roundi(_longest / 1000.0),
			"doing": "%s, %s" % [_stage.get("now", ""), "menu" if game.menu.active else game.files.current]})
	_paced = now
	_pictures = 0
	_longest = 0


func _tell_stock() -> void:
	var now := guests.catalogue()
	if now.hash() != _told.hash():
		_told = now
		_say({"t": "catalogue", "list": now})


# --- Buttons ----------------------------------------------------------------

func plays_with(device: String) -> String:
	return _kinds.get(device, "pad")

func _press(device: String, pad: Dictionary) -> void:
	var given: Variant = pad.get("b")
	var bits := int(given) if given is float else 0
	_down[device] = bits
	if pad.get("k") in ["touch", "keys", "pad"]:
		_kinds[device] = pad.k
	var late: Variant = pad.get("l")
	if not device.is_empty() and late is float and is_finite(late):
		_late[device] = clampf(late / 1000.0, 0.0, 1.0)
	var before: Vector4 = _wanted.get(device, Vector4.ZERO)
	var now := Vector4(_number(pad.get("y"), before.x), _number(pad.get("p"), before.y),
		_number(pad.get("v"), before.z), _number(pad.get("z"), before.w))
	_wanted[device] = now
	if device.is_empty() or device != game.turn_device():
		return
	_quiet = 0.0
	# Before the buttons, so that a hit has them.
	if now.x != before.x or now.y != before.y:
		game.decide(now.x - before.x, now.y if now.y != before.y else -1.0)
	if now.z != before.z or now.w != before.w:
		game.look_about(now.z - before.z, now.w - before.w)
	# Whatever was down when their go began has to come up first.
	_stale &= bits
	bits &= ~_stale
	for button in BUTTONS:
		var down := bits & (1 << button) != 0
		if down != _held.has(button):
			_button(button, down)
	var sticks: Variant = pad.get("a")
	if sticks is Array and sticks.size() == AXES.size():
		for i in AXES.size():
			var value: float = clampf(sticks[i], -1.0, 1.0) if sticks[i] is float and is_finite(sticks[i]) else 0.0
			if value != _pushed.get(AXES[i], 0.0):
				_push(AXES[i], value)


func _number(given: Variant, or_else: float) -> float:
	return clampf(given, -1e6, 1e6) if given is float and is_finite(given) else or_else


func _button(button: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = PAD
	event.button_index = button
	event.pressed = down
	event.pressure = 1.0 if down else 0.0
	Input.parse_input_event(event)
	if down:
		_held[button] = true
	else:
		_held.erase(button)


func _push(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = PAD
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	if value == 0.0:
		_pushed.erase(axis)
	else:
		_pushed[axis] = value


func _let_go() -> void:
	for button: JoyButton in _held.keys():
		_button(button, false)
	for axis: JoyAxis in _pushed.keys():
		_push(axis, 0.0)
	_quiet = 0.0


# --- Pictures -----------------------------------------------------------------

## The helper films the window itself, which costs the game next to nothing. When it
## can't, it asks for pictures, and the game draws a small copy of itself to send.
func _film(width: int, height: int, fps: int) -> void:
	_stop_filming()
	_small = SubViewport.new()
	_small.size = Vector2i(width, height)
	_small.disable_3d = true
	_small.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var view := TextureRect.new()
	view.texture = get_tree().root.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.size = _small.size
	_small.add_child(view)
	add_child(_small)
	_film_every = 1000000 / fps
	_drawn = -1
	RenderingServer.frame_pre_draw.connect(_snap)


func _stop_filming() -> void:
	if _small == null:
		return
	RenderingServer.frame_pre_draw.disconnect(_snap)
	if _sending >= 0:
		WorkerThreadPool.wait_for_task_completion(_sending)
		_sending = -1
	_small.queue_free()
	_small = null


## Asking for a picture that is still being drawn makes the whole game wait for it. So
## the copy is drawn in one frame and fetched two frames later.
func _snap() -> void:
	var frame := Engine.get_frames_drawn()
	if _drawn >= 0:
		if frame - _drawn < 2:
			return
		_drawn = -1
		_fetch()
	var now := Time.get_ticks_usec()
	# A little early is fine, or every other picture would just miss its turn.
	if now - _filmed < _film_every - 4000:
		return
	_filmed = now
	_drawn = frame
	_small.render_target_update_mode = SubViewport.UPDATE_ONCE


func _fetch() -> void:
	if _sending >= 0:
		# The last one still hasn't gone, so this one is skipped.
		if not WorkerThreadPool.is_task_completed(_sending):
			return
		WorkerThreadPool.wait_for_task_completion(_sending)
		_sending = -1
	var image := _small.get_texture().get_image()
	if image == null or image.is_empty():
		return
	_sending = WorkerThreadPool.add_task(func() -> void:
		if image.get_format() != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		_send("V", image.get_data()))


# --- Sound --------------------------------------------------------------------

func _listen(on: bool) -> void:
	if on and _ears == null:
		_ears = AudioEffectCapture.new()
		_ears.buffer_length = 0.5
		AudioServer.add_bus_effect(0, _ears)
	elif not on and _ears:
		for i in AudioServer.get_bus_effect_count(0):
			if AudioServer.get_bus_effect(0, i) == _ears:
				AudioServer.remove_bus_effect(0, i)
				break
		_ears = null


func _send_sound() -> void:
	var ready := _ears.get_frames_available() if _ears else 0
	if ready == 0:
		return
	# As decimals, just as they are. The helper turns them into what it needs.
	_send("A", _ears.get_buffer(ready).to_byte_array())
