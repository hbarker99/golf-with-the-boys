class_name Guests
extends RefCounted
## Players who join from another device. This only keeps the list. How they get here,
## and how their buttons and picture travel, is up to whoever calls arrive().

## Somebody came, went or changed, or hosting started or stopped.
signal changed
## The host sent this device away.
signal kicked(device: String)
## "Host a game" was picked in the menu, or stopped again.
signal host_wanted(on: bool)

## Whether others can join right now, and what they need for it.
var hosting := false
var address := ""
var code := ""
## What is happening meanwhile, or what went wrong.
var news := ""

var _purse: Purse
## device: {"title", "players"}, in the order they came.
var _devices := {}


func _init(purse: Purse) -> void:
	_purse = purse


## Everyone on one device, each with a "name" and a "look". Call it again with all of
## them when anything changes. Gives back the ones there was room for, tidied up.
func arrive(device: String, title: String, players: Array) -> Array:
	if device.is_empty():
		return []
	var others := _purse.names.slice(0, _purse.count)
	var room := Purse.PLAYERS - _purse.count
	for each: String in _devices:
		if each != device:
			room -= _devices[each].players.size()
			others.append_array(_devices[each].players.map(func(one: Dictionary) -> String: return one.name))
	var kept: Array[Dictionary] = []
	for i in mini(players.size(), maxi(0, room)):
		var given: Dictionary = players[i] if players[i] is Dictionary else {}
		var called := _own_name(_tidy(given.get("name", "")), others)
		others.append(called)
		kept.append({"name": called, "look": _dress(given.get("look"), _purse.count + others.size() - 1)})
	if kept.is_empty():
		_devices.erase(device)
	else:
		var called := _tidy(title, 24)
		_devices[device] = {"title": called if called else "Another sofa", "players": kept}
	changed.emit()
	return kept.duplicate(true)


func leave(device: String) -> void:
	if _devices.erase(device):
		changed.emit()


func kick(device: String) -> void:
	kicked.emit(device)
	leave(device)


## Everyone from everywhere else: {"name", "look", "device", "title"}.
func players() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for device: String in _devices:
		for each: Dictionary in _devices[device].players:
			all.append(each.merged({"device": device, "title": _devices[device].title}))
	return all


func devices() -> Array:
	return _devices.keys()


## What the people on that device call it. Empty once they have gone.
func title(device: String) -> String:
	return _devices[device].title if _devices.has(device) else ""


## Everything a page needs to let somebody dress a ball, ready to send as JSON.
func catalogue() -> Dictionary:
	var stock := {}
	for kind: String in Looks.STOCK:
		stock[kind] = []
		for what: String in Looks.STOCK[kind]:
			stock[kind].append({"name": what, "price": Looks.price(kind, what), "owned": _purse.has(kind, what)})
	return {"colors": Looks.COLORS.duplicate(), "names": Looks.NAMES.duplicate(), "stock": stock, "letters": Purse.LETTERS, "most": Purse.PLAYERS}


# --- Hosting --------------------------------------------------------------

func open(where: String, secret: String) -> void:
	hosting = true
	address = where
	code = secret
	news = ""
	changed.emit()


func closed() -> void:
	hosting = false
	address = ""
	code = ""
	_devices.clear()
	changed.emit()


func status(text: String) -> void:
	news = text
	changed.emit()


# --- Tidying up -----------------------------------------------------------

## Names come from a web page, so anything could be in them.
func _tidy(given: Variant, most := Purse.LETTERS) -> String:
	return str(given).strip_escapes().strip_edges().left(most).strip_edges() if given is String else ""


func _own_name(given: String, others: Array) -> String:
	if given.is_empty():
		given = "Guest"
	var made := given
	var n := 2
	while made in others:
		made = "%s %d" % [given.left(Purse.LETTERS - 3), n]
		n += 1
	return made


## Guests can wear whatever is free, or has been bought here.
func _dress(given: Variant, index: int) -> Dictionary:
	var look := Looks.whole(given if given is Dictionary else {}, index)
	for kind in _purse.missing(look):
		look[kind] = Looks.STOCK[kind].keys()[0]
	return look
