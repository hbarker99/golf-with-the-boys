extends Node
## Every number that shapes how the game feels, adjustable while playing.

signal changed

const SAVE_PATH := "user://sandbox_tuning_v5.json"

## key, label, min, max, step, default
const SPECS := [
	["gravity", "Gravity", 2.0, 40.0, 0.5, 12.0],
	["bounce", "Ball bounce", 0.0, 0.95, 0.01, 0.35],
	["roll", "Roll resistance", 0.2, 15.0, 0.05, 1.9],
	["mass", "Ball weight", 0.2, 6.0, 0.1, 1.9],
	["drag", "Air drag", 0.0, 1.0, 0.01, 0.0],
	["wedge_power", "Wedge full power", 8.0, 80.0, 0.5, 39.5],
	["putter_power", "Putter full power", 8.0, 80.0, 0.5, 50.5],
	["slider_pace", "Power slider pace", 0.1, 2.0, 0.05, 0.6],
	["backspin", "Wedge backspin (at 45°)", 0.0, 3.0, 0.1, 1.5],
	["section_1", "Section 1 tops out at (%)", 2.0, 40.0, 1.0, 6.0],
	["section_2", "Section 2 tops out at (%)", 5.0, 70.0, 1.0, 16.0],
	["section_3", "Section 3 tops out at (%)", 10.0, 95.0, 1.0, 40.0],
	["crate_strength", "Crate toughness", 0.5, 30.0, 0.5, 3.5],
	["crate_weight", "Crate weight", 0.2, 12.0, 0.1, 1.2],
	["barrel_weight", "Barrel weight", 0.2, 12.0, 0.1, 3.0],
	["sheep_weight", "Sheep weight", 0.2, 12.0, 0.1, 4.0],
	["blast", "Explosion force", 2.0, 50.0, 1.0, 24.0],
	["cannon_power", "Cannon power", 8.0, 60.0, 1.0, 22.0],
	["bumper_kick", "Bumper kick", 2.0, 40.0, 1.0, 14.0],
	["water_pull", "Gravity in water (share)", 0.05, 1.0, 0.05, 0.35],
	["water_drag", "Water resistance", 0.0, 3.0, 0.05, 0.6],
]

var _values := {}


func _ready() -> void:
	reset()
	load_saved()


func value(key: String) -> float:
	return _values[key]


func set_value(key: String, new_value: float) -> void:
	_values[key] = new_value
	changed.emit()


func reset() -> void:
	for spec in SPECS:
		_values[spec[0]] = spec[5]
	changed.emit()


func summary() -> String:
	var lines := PackedStringArray(["Golf sandbox settings"])
	for spec in SPECS:
		lines.append("%s = %s" % [spec[1], String.num(_values[spec[0]], 2)])
	return "\n".join(lines)


func save() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(_values, "\t"))
	return true


func load_saved() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary:
		return
	for spec in SPECS:
		if data.get(spec[0]) is float:
			_values[spec[0]] = clampf(data[spec[0]], spec[2], spec[3])
	changed.emit()
