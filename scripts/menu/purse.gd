class_name Purse
## What this computer remembers: the coins and everything bought with them, who plays
## and what their balls wear, the menu's settings, and every hole ever finished.
## Things that are bought belong to the computer, so anyone playing here can use them.

const PER_PLAYER := 10
const WELCOME := 100
const PLAYERS := 12
const LETTERS := 14

## Tests point this somewhere else, to leave the real one alone.
static var file_path := "user://club.json"

var path := ""
## Nothing was ever saved here.
var fresh := false
var coins := WELCOME
var owned: Array[String] = []
var names: Array[String] = []
var looks: Array[Dictionary] = []
var count := 4
## Newest last. One for each hole: the record from Round.record(), and which round,
## when, and what it paid.
var holes: Array[Dictionary] = []
var settings := {"volume": 10, "detail": "High", "tour": "Every hole"}


func _init(where := file_path) -> void:
	path = where
	_load()


func has(kind: String, what: String) -> bool:
	return Looks.price(kind, what) == 0 or "%s:%s" % [kind, what] in owned


## What a look would still cost, and which parts of it.
func missing(look: Dictionary) -> Array[String]:
	var all: Array[String] = []
	for kind: String in Looks.STOCK:
		if not has(kind, look[kind]):
			all.append(kind)
	return all


func cost(look: Dictionary) -> int:
	var sum := 0
	for kind in missing(look):
		sum += Looks.price(kind, look[kind])
	return sum


func buy(look: Dictionary) -> bool:
	if cost(look) > coins:
		return false
	coins -= cost(look)
	for kind in missing(look):
		owned.append("%s:%s" % [kind, look[kind]])
	save()
	return true


## Puts a finished hole on file and pays for it. Gives back the coins it earned.
func finish_hole(record: Dictionary, round_id: int) -> int:
	var paid := (record.players as Array).size() * PER_PLAYER
	var kept := record.duplicate(true)
	kept.merge({"round": round_id, "when": int(Time.get_unix_time_from_system()), "coins": paid})
	holes.append(kept)
	coins += paid
	save()
	return paid


## The last hole of every round, newest first. That one has the final totals. A round
## that nobody finished isn't there.
func rounds() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for each in holes:
		if int(each.hole) == int(each.holes):
			found.push_front(each)
	return found


## Every hole of one round, in order.
func holes_of(round_id: int) -> Array[Dictionary]:
	return holes.filter(func(each: Dictionary) -> bool: return int(each.round) == round_id)


# --- The file -------------------------------------------------------------

func save() -> void:
	var text := JSON.stringify({
		"coins": coins, "owned": owned, "names": names, "looks": looks, "count": count, "settings": settings, "holes": holes}, "\t")
	# Written beside the old one first, so that a crash halfway never costs the scores.
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	var fine := file.get_error() == OK
	file.close()
	if not fine:
		return
	if _read(path).size() > 0:
		DirAccess.rename_absolute(path, path + ".old")
	DirAccess.rename_absolute(path + ".new", path)


func _read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var reader := JSON.new()
	if reader.parse(FileAccess.get_file_as_string(from)) != OK or not reader.data is Dictionary:
		return {}
	return reader.data


func _load() -> void:
	var saved := _read(path)
	if saved.is_empty():
		if FileAccess.file_exists(path):
			# Never thrown away: somebody may be able to mend it.
			DirAccess.rename_absolute(path, "%s.damaged-%d" % [path, int(Time.get_unix_time_from_system())])
		saved = _read(path + ".old")
		fresh = saved.is_empty()
	if saved.get("coins") is float:
		coins = maxi(0, int(saved.coins))
	for each: Variant in _list(saved, "owned"):
		if each is String:
			owned.append(each)
	for each: Variant in _list(saved, "holes"):
		if each is Dictionary and each.has_all(["round", "hole", "holes", "players", "title", "when"]):
			holes.append(each)
	if saved.get("settings") is Dictionary:
		for key: String in settings:
			if typeof(saved.settings.get(key)) == TYPE_STRING and settings[key] is String:
				settings[key] = saved.settings[key]
			elif saved.settings.get(key) is float and settings[key] is int:
				settings[key] = int(saved.settings[key])
	if saved.get("count") is float:
		count = clampi(int(saved.count), 1, PLAYERS)
	var old_names := _list(saved, "names")
	var old_looks := _list(saved, "looks")
	for i in PLAYERS:
		names.append(str(old_names[i]) if i < old_names.size() else "Player %d" % (i + 1))
		looks.append(Looks.whole(old_looks[i] if i < old_looks.size() and old_looks[i] is Dictionary else {}, i))


func _list(from: Dictionary, key: String) -> Array:
	return from[key] if from.get(key) is Array else []
