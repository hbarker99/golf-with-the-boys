class_name Sounds
extends Node
## The ball, the cup and the crowd come from `courses/sounds`, next to the courses.
## Everything else is still a small placeholder, made in code. So is any file that is missing.

const RATE := 22050
## The echo of each sort of place: size, damping, how much of it you hear, and the wait before it, in ms.
const ROOMS := {
	"chapel": [0.55, 0.5, 0.16, 20.0],
	"dungeon": [0.78, 0.8, 0.24, 30.0],
	"cathedral": [0.96, 0.4, 0.26, 70.0],
	"tunnel": [0.7, 0.2, 0.2, 25.0],
}
const FILES := ["golf-putt-soft", "golf-putt-medium", "golf-putt-full", "golf-cup", "golf-cup-ace", "golf-cup-many",
	"crowd-wild", "crowd-cheer", "crowd-miss", "crowd-groan", "crowd-clap",
	"crowd-oof-1", "crowd-oof-2", "crowd-oof-3", "crowd-oof-4"]
## This many shots or more gets the glum notes.
const MANY := 8
## Rolling sits far under the knock of the putter. It was much too loud once.
const ROLL_DB := -20.0
## From this speed on, rolling gets no louder.
const ROLL_FAST := 20.0
## The crowd keeps quiet for this many shots after it has said something.
const CROWD_REST := 2

var _clips := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _roll := AudioStreamPlayer.new()
var _rolling := 0.0
var _crowd := AudioStreamPlayer.new()
var _quiet_for := 0
var _last_oof := ""
var _echo: AudioEffectReverb
var _echoes := {}


## `folder` is where the sound files are.
func setup(folder: String) -> void:
	for file: String in FILES + ["golf-roll"]:
		var path := folder.path_join(file + ".ogg")
		if FileAccess.file_exists(path):
			var clip := AudioStreamOggVorbis.load_from_file(path)
			if clip:
				_clips[file] = clip
	if _clips.has("golf-roll"):
		_clips["golf-roll"].loop = true
		_roll.stream = _clips["golf-roll"]
	var places: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("echoes.json"))) if FileAccess.file_exists(folder.path_join("echoes.json")) else null
	if places is Dictionary:
		_echoes = places


## The echo that goes with a course.
func enter(course: String) -> void:
	var room: Variant = ROOMS.get(_echoes.get(course, ""))
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index("Room"), 0, room != null)
	if room:
		_echo.room_size = room[0]
		_echo.damping = room[1]
		_echo.wet = room[2]
		_echo.predelay_msec = room[3]
	hush()
	_quiet_for = 0


## No more rolling and no more crowd, such as when the course changes.
func hush() -> void:
	_rolling = 0.0
	_roll.stop()
	_crowd.stop()


## `power` is the share of full speed, from 0 to 1.
func putt(power: float) -> void:
	var clip := "golf-putt-soft" if power < 0.3 else "golf-putt-medium" if power < 0.7 else "golf-putt-full"
	if _clips.has(clip):
		play(clip, 0.3 + 0.7 * power, randf_range(0.97, 1.03))
	else:
		play("hit", 0.3 + 0.7 * power, 0.9 + 0.4 * power)


## Call it every step with the speed of the ball along the ground, or 0 in the air.
func roll(speed: float, delta: float) -> void:
	if _roll.stream == null:
		return
	var wanted := pow(clampf(speed / ROLL_FAST, 0.0, 1.0), 0.8) if speed > 0.15 else 0.0
	_rolling = lerpf(_rolling, wanted, 1.0 - exp(-14.0 * delta))
	if _rolling < 0.004:
		if _roll.playing:
			_roll.stop()
		return
	_roll.volume_db = ROLL_DB + linear_to_db(_rolling)
	_roll.pitch_scale = 0.8 + 0.4 * _rolling
	if not _roll.playing:
		_roll.play(randf_range(0.0, 3.0))


## A ball dropped in the cup after this many shots.
func cup(shots: int) -> void:
	var clip := "golf-cup-ace" if shots == 1 else "golf-cup-many" if shots >= MANY else "golf-cup"
	if _clips.has(clip):
		play(clip)
	else:
		play("holed", 0.9)


## The crowd says something, but not often. `chance` is how likely it is when it is not resting.
## Returns whether it did.
func crowd(what: String, chance := 1.0, wait := 0.0) -> bool:
	if chance < 1.0 and (_quiet_for > 0 or randf() >= chance):
		return false
	var clip := what
	if what == "crowd-oof":
		var all := FILES.filter(func(file: String) -> bool: return file.begins_with(what) and file != _last_oof and _clips.has(file))
		if all.is_empty():
			return false
		clip = all.pick_random()
		_last_oof = clip
	if not _clips.has(clip):
		return false
	_quiet_for = CROWD_REST + 1
	_crowd.stop()
	_crowd.stream = _clips[clip]
	if wait > 0.0:
		get_tree().create_timer(wait).timeout.connect(func() -> void:
			if _crowd.stream == _clips[clip] and not _crowd.playing:
				_crowd.play())
	else:
		_crowd.play()
	return true


## Whether the crowd has been quiet for long enough. `shots_left` lets it speak that much sooner.
func rested(shots_left := 0) -> bool:
	return _quiet_for <= shots_left


## A shot has been hit, so the crowd has rested a little.
func shot() -> void:
	_quiet_for = maxi(0, _quiet_for - 1)


func _ready() -> void:
	var bus := AudioServer.get_bus_index("Room")
	if bus < 0:
		AudioServer.add_bus()
		bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, "Room")
		AudioServer.set_bus_send(bus, "Master")
		AudioServer.add_bus_effect(bus, AudioEffectReverb.new())
		AudioServer.set_bus_effect_enabled(bus, 0, false)
	_echo = AudioServer.get_bus_effect(bus, 0)
	_echo.dry = 1.0
	_echo.hipass = 0.1
	for each: AudioStreamPlayer in [_roll, _crowd]:
		each.bus = "Room"
		add_child(each)
	_crowd.volume_db = -8.0
	_clips = {
		"hit": _clip(0.12, 420.0, 180.0, 0.35),
		"bounce": _clip(0.09, 260.0, 150.0, 0.2),
		"smash": _clip(0.3, 180.0, 70.0, 0.85),
		"boom": _clip(0.9, 90.0, 28.0, 0.7),
		"bumper": _clip(0.18, 620.0, 980.0, 0.0),
		"flip": _clip(0.45, 260.0, 760.0, 0.0),
		"lost": _clip(0.55, 330.0, 110.0, 0.0),
		"holed": _clip(0.7, 520.0, 1040.0, 0.0),
		"tick": _clip(0.025, 900.0, 800.0, 0.1),
	}
	for i in 10:
		var player := AudioStreamPlayer.new()
		player.bus = "Room"
		add_child(player)
		_players.append(player)


func play(clip: String, volume := 1.0, pitch := 1.0) -> void:
	var player := _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _clips[clip]
	player.volume_db = linear_to_db(clampf(volume, 0.02, 1.0)) - 8.0
	player.pitch_scale = pitch
	player.play()


func _clip(length: float, from_hz: float, to_hz: float, noise: float) -> AudioStreamWAV:
	var count := int(length * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	var soft := 0.0
	for i in count:
		var along := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, along) / RATE
		soft = lerpf(soft, randf_range(-1.0, 1.0), 0.35)
		var fade := pow(1.0 - along, 2.5) * minf(1.0, i / 40.0)
		data.encode_s16(i * 2, int(lerpf(sin(phase), soft * 1.6, noise) * fade * 26000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = RATE
	made.data = data
	return made
