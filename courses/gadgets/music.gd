extends Node
## Music for a hole. `songs` lists files in `courses/sounds`. When one ends the next follows,
## and each new start begins with the other one. `volume` is in decibels. It should sit well
## under the putter.
##
## If the next hole has the same `songs`, the music plays straight on, through the ride and all.
## Otherwise it fades out.
##
## Songs start with `private-`, which git ignores, because this repo is public. A missing
## song is skipped, and with none at all the hole is simply quiet.

const GROUP := "hole_music"

## Which song starts the next time, by the first song's name. The very first is a surprise.
static var _turns := {}
static var _kept := {}

var band: Band
var _names: Array = []
var _songs: Array[AudioStream] = []
var _volume := -11.0


func setup(piece: Piece) -> void:
	var folder := piece.course.gadget_folder.path_join("../sounds").simplify_path()
	_names = piece.data.get("songs", [])
	for file: Variant in _names:
		var song := _load(folder.path_join(str(file)))
		if song:
			_songs.append(song)
	_volume = piece.number("volume", _volume)


static func _load(path: String) -> AudioStream:
	if not _kept.has(path):
		if not FileAccess.file_exists(path):
			return null
		_kept[path] = AudioStreamOggVorbis.load_from_file(path)
	return _kept[path]


func _ready() -> void:
	# The band stands outside the course, and nothing can go there until the course is in.
	_strike_up.call_deferred()


func _strike_up() -> void:
	if _songs.is_empty() or not is_inside_tree():
		return
	for each in get_tree().get_nodes_in_group(GROUP):
		if each.names == _names and not each.leaving:
			band = each
	if band == null:
		band = Band.new()
		band.names = _names
		band.songs = _songs
		band.now = int(_turns.get(str(_names[0]), randi())) % _songs.size()
		_turns[str(_names[0])] = band.now + 1
		band.add_to_group(GROUP)
		get_tree().root.add_child(band)
	band.play_for(self, _volume)


## Whoever is playing. It outlives the course, so that the next hole can keep it on.
class Band extends Node:
	const FADE_IN := 1.5
	const FADE_OUT := 2.0
	const GAP := 2.0
	## This many pictures without a hole that wants it, and it packs up.
	const PATIENCE := 5

	var names: Array = []
	var songs: Array[AudioStream] = []
	var now := 0
	var leaving := false
	var player := AudioStreamPlayer.new()
	var _hole: Node
	var _alone := 0
	var _gap := 0.0
	var _fade: Tween


	func _ready() -> void:
		add_child(player)
		player.volume_db = -50.0
		player.stream = songs[now]
		player.finished.connect(func() -> void: _gap = GAP)
		player.play()


	func play_for(hole: Node, volume: float) -> void:
		_hole = hole
		_alone = 0
		_turn_to(volume, FADE_IN)


	func _turn_to(volume: float, time: float) -> void:
		if _fade:
			_fade.kill()
		_fade = create_tween()
		_fade.tween_property(player, "volume_db", volume, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN if leaving else Tween.EASE_OUT)


	func _process(delta: float) -> void:
		if _gap > 0.0 and not leaving:
			_gap -= delta
			if _gap <= 0.0:
				now = (now + 1) % songs.size()
				player.stream = songs[now]
				player.play()
		if leaving or (is_instance_valid(_hole) and _hole.is_inside_tree()):
			_alone = 0
			return
		_alone += 1
		if _alone > PATIENCE:
			leaving = true
			_turn_to(-50.0, FADE_OUT)
			_fade.tween_callback(queue_free)
