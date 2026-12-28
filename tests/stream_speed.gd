extends Node
## How much the streaming costs: the same view without it, with four devices watching, and
## without it again. Needs a real graphics card. The two programs are those of tests/stream.gd.
## Without --disable-vsync --max-fps 60 a hidden screen may hold everything back.
## Run: GOLF_STREAM=… GOLF_BOT=… GOLF_STREAM_ARGS="-near -source game" COURSE=seaside-pier_6-carousel \
##   godot res://tests/stream_speed.tscn

const LONG := 15.0

var game: Sandbox
var _bots: Array[int] = []


func _ready() -> void:
	Purse.file_path = "user://test-stream-club.json"
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.tour.on = false
	game._open_course(OS.get_environment("COURSE") if OS.has_environment("COURSE") else "sandbox")
	await get_tree().create_timer(1.0).timeout
	while game.cover.down():
		await get_tree().process_frame
	await get_tree().create_timer(4.0).timeout
	print("%s at %s on %s" % [game.files.current, get_window().size, RenderingServer.get_video_adapter_name()])
	await _measure("alone")
	var guests := game.menu.guests
	guests.host_wanted.emit(true)
	while not guests.hosting:
		await get_tree().process_frame
	var link := guests.address.split("/#c=")
	for i in 4:
		DirAccess.remove_absolute(_log(i))
		_bots.append(OS.create_process(OS.get_environment("GOLF_BOT"), ["-url", link[0], "-code", link[1],
			"-id", "watch%d" % i, "-players", "2", "-lazy", "-log", _log(i), "-for", "%ds" % int(LONG + 6)]))
	await get_tree().create_timer(5.0).timeout
	print("devices: %d, sending its own pictures: %s" % [guests.devices().size(), game.broadcast._small != null])
	await _measure("streaming to four")
	# Long enough for the pretend devices to say what they got.
	await get_tree().create_timer(4.0).timeout
	for i in 4:
		print(FileAccess.get_file_as_string(_log(i)).strip_edges())
	guests.host_wanted.emit(false)
	await get_tree().create_timer(2.0).timeout
	await _measure("alone again")
	print("DONE")
	get_tree().quit()


func _log(i: int) -> String:
	return ProjectSettings.globalize_path("user://watch%d.txt" % i)


func _exit_tree() -> void:
	for each in _bots:
		if OS.is_process_running(each):
			OS.kill(each)


func _measure(what: String) -> void:
	var took: Array[float] = []
	var began := Time.get_ticks_usec()
	var last := began
	while last - began < LONG * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		took.append((now - last) / 1000.0)
		last = now
	took.sort()
	print("%s: %.1f fps, middle %.1f ms, slowest 1%% %.1f ms, longest %.1f ms, over 20 ms %d of %d" % [what,
		took.size() * 1e6 / (last - began), took[took.size() / 2], took[int(took.size() * 0.99)], took[-1],
		took.filter(func(ms: float) -> bool: return ms > 20.0).size(), took.size()])
