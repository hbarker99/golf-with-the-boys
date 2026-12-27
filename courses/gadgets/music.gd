extends Node
## Music for a hole. `songs` lists files in `courses/sounds`, and each new go at the hole
## starts with the next one. When a song ends the other one follows.
## `volume` is in decibels. It should sit well under the putter.
##
## Songs start with `private-`, which git ignores, because this repo is public. A missing
## song is skipped, and with none at all the hole is simply quiet.

const FADE_IN := 1.5
const FADE_OUT := 2.0
const GAP := 2.0

## Which song starts the next go, by the first song's name. The very first is a surprise.
static var _turns := {}
static var _kept := {}

var _songs: Array[AudioStream] = []
var _now := 0
var _player := AudioStreamPlayer.new()
var _volume := -11.0


func setup(piece: Piece) -> void:
	var folder := piece.course.gadget_folder.path_join("../sounds").simplify_path()
	var names: Array = piece.data.get("songs", [])
	for file: Variant in names:
		var song := _load(folder.path_join(str(file)))
		if song:
			_songs.append(song)
	if _songs.is_empty():
		return
	_volume = piece.number("volume", _volume)
	var which := str(names[0])
	_now = int(_turns.get(which, randi())) % _songs.size()
	_turns[which] = _now + 1


static func _load(path: String) -> AudioStream:
	if not _kept.has(path):
		if not FileAccess.file_exists(path):
			return null
		_kept[path] = AudioStreamOggVorbis.load_from_file(path)
	return _kept[path]


func _ready() -> void:
	add_child(_player)
	_player.tree_exiting.connect(_leave)
	if _songs.is_empty():
		return
	_player.finished.connect(_follow)
	_player.stream = _songs[_now]
	_player.volume_db = -50.0
	_player.play()
	create_tween().tween_property(_player, "volume_db", _volume, FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _follow() -> void:
	await get_tree().create_timer(GAP).timeout
	if not is_inside_tree():
		return
	_now = (_now + 1) % _songs.size()
	_player.stream = _songs[_now]
	_player.volume_db = _volume
	_player.play()


## The hole is being cleared away: the song fades out by itself instead of stopping dead.
## By the time this node leaves the tree the player has already stopped, so it goes by the player's leaving.
func _leave() -> void:
	if not _player.playing or get_tree().root.is_queued_for_deletion():
		return
	var at := _player.get_playback_position()
	var last := AudioStreamPlayer.new()
	last.stream = _player.stream
	last.volume_db = _player.volume_db
	last.add_to_group("music_fading")
	_fade.call_deferred(get_tree().root, last, at)


static func _fade(root: Window, last: AudioStreamPlayer, at: float) -> void:
	root.add_child(last)
	last.play(at)
	var tween := last.create_tween()
	tween.tween_property(last, "volume_db", -50.0, FADE_OUT)
	tween.tween_callback(last.queue_free)
