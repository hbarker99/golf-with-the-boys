class_name Sounds
extends Node
## Small placeholder sounds, made in code so there are no files to manage.

const RATE := 22050

var _clips := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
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
