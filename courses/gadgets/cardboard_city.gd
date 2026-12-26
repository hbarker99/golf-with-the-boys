extends Node3D
## The cardboard city round the building site, the site's own clutter, the tower crane
## and the sky on strings. None of it is solid. It needs cardboard_look.gd on the
## same course to paint it.
## `prints` is [[words, [x, y, z], [pitch, yaw, roll], size]], printed flat on something.
## `tape` is [[[x, y, z], [wide, tall, deep]]], strips of packing tape stuck on things.
## `seed` shuffles the buildings. `signs` is [[words, [x, y, z], which way it faces in
## degrees, size, how long its legs are]], where the legs can be left out. `keep_clear` is [[x, z, radius]] where no clutter goes.

const STREET := -1.6
const YARD := -0.6
const KRAFT := "c99a62"
const YELLOW := "e9b12f"
const WALLS := ["cdb9a0", "8fa9bd", "d8cdb8", "93b8b0", "cf9c8c", "7f9fbd", "e2dccb", "a797ba", "c98a63"]
const SIGNS := ["HOTEL", "CASH 4 BOXES", "BINGO", "FISH", "TAPE!", "FLAT PACK LTD", "GLUE", "HOTEL-ISH", "THIS WAY UP", "NOT A BOX"]
## The look's place in the list in cardboard_look.gd.
const LOOKS := {"card": 0, "layers": 1, "ridged": 2, "fence": 3, "brick": 4, "windows": 5, "crate": 6,
	"roll": 8, "grass": 10, "ground": 11, "concrete": 12, "asphalt": 16, "flat": 17, "metal": 19, "plastic": 20, "wood": 21, "dirt": 22}
## Marks something made in Blender, which brings its own paint.
const MODEL := 99

var _dice := RandomNumberGenerator.new()
var _clear: Array = []
## Everything of one shape is drawn together: {"box near": [[transform, size, color, look]]}.
var _parts := {}


func setup(piece: Piece) -> void:
	_dice.seed = int(piece.number("seed", 7))
	_clear = piece.data.get("keep_clear", [])
	_ground()
	_streets()
	_buildings()
	_crane()
	_yard()
	for each: Array in piece.data.get("signs", []):
		_sign(Piece.to_vector(each[1], Vector3.ZERO), Vector3.BACK.rotated(Vector3.UP, deg_to_rad(each[2])), each[0], each[3], each[4] if each.size() > 4 else 0.0)
	for each: Array in piece.data.get("tape", []):
		_box(Piece.to_vector(each[0], Vector3.ZERO), Piece.to_vector(each[1], Vector3.ONE), "efe2c4", "card")
	for each: Array in piece.data.get("prints", []):
		_print(Piece.to_vector(each[1], Vector3.ZERO), Piece.to_vector(each[2], Vector3.ZERO), each[0], each[3])
	_sky()
	_finish()


func _ground() -> void:
	_box(Vector3(0, YARD - 0.6, 0), Vector3(169, 1.2, 141), "b9905c", "dirt")
	_box(Vector3(0, STREET - 1.0, 0), Vector3(760, 2, 760), "b08a5a", "ground", 0.0, "far")
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0, YARD + 1.6, side * 70.0), Vector3(168, 3.2, 0.5), "2f7a5c", "fence")
		_box(Vector3(side * 84.0, YARD + 1.6, 0), Vector3(0.5, 3.2, 140), "2f7a5c", "fence")
	for each: Array in [[-50, 14, 17, 11], [-20, -12, 15, 10], [36, 34, 13, 9], [-62, -34, 14, 12], [70, -44, 9, 12], [-52, 56, 18, 8], [16, 24, 9, 7]]:
		_patch(Vector3(each[0], YARD + 0.03, each[1]), each[2], each[3])


## A torn piece of green paper.
func _patch(at: Vector3, wide: float, deep: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := PackedVector3Array()
	for i in 34:
		var turn := TAU * i / 34.0
		var tear := 1.0 + 0.10 * sin(turn * 5.0 + at.x) + _dice.randf_range(-0.05, 0.05)
		rim.append(Vector3(cos(turn) * wide * tear, 0, sin(turn) * deep * tear))
	for i in 34:
		for corner: Vector3 in [Vector3.ZERO, rim[i], rim[(i + 1) % 34]]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(corner)
	var made := Build.mesh(self, tool.commit(), at, Build.material(Color("8fb850")))
	made.set_meta("look", "grass")
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _streets() -> void:
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0, STREET, side * 86.0), Vector3(700, 0.12, 16), "4a4540", "asphalt", 0.0, "far")
		_box(Vector3(side * 100.0, STREET + 0.02, 0), Vector3(16, 0.12, 700), "4a4540", "asphalt", 0.0, "far")
		for i in range(-20, 21):
			_box(Vector3(i * 9.0, STREET + 0.08, side * 86.0), Vector3(4, 0.06, 0.5), "f1e8d2", "card", 0.0, "far")
			_box(Vector3(side * 100.0, STREET + 0.1, i * 9.0), Vector3(0.5, 0.06, 4), "f1e8d2", "card", 0.0, "far")
		for i in 9:
			_car(Vector3(_dice.randf_range(-90, 90), STREET, side * (82.5 if i % 2 else 89.5)), 0.0)
			_car(Vector3(side * (96.5 if i % 2 else 103.5), STREET, _dice.randf_range(-75, 75)), PI / 2.0)
		for i in 26:
			_tree(Vector3(-82.0 + i * 6.6, STREET, side * 74.5), _dice.randf_range(0.8, 1.35))
			if i < 21:
				_tree(Vector3(side * 89.0, STREET, -66.0 + i * 6.6), _dice.randf_range(0.8, 1.35))


func _car(at: Vector3, yaw: float) -> void:
	var paint: String = ["d6452f", "2f7fb0", "e0a52f", "79a844", "efe6d6", "7a4fa8"][_dice.randi() % 6]
	var turn := Basis(Vector3.UP, yaw)
	_box(at + Vector3(0, 1.0, 0), Vector3(4.6, 1.1, 2.1), paint, "card", yaw, "far")
	_box(at + Vector3(0, 1.95, 0), Vector3(2.5, 0.9, 1.9), "bfd8e0", "card", yaw, "far")
	for x: float in [-1.4, 1.4]:
		for z: float in [-1.0, 1.0]:
			_round(at + turn * Vector3(x, 0.55, z), 0.5, 0.3, "2b2420", "card", turn * Basis(Vector3.RIGHT, PI / 2.0), "far")


## Two flat trees slotted together, like the ones off a model shop's cutting mat.
func _tree(at: Vector3, tall: float) -> void:
	var green: String = ["2f7d46", "3c8f4e", "276b45"][_dice.randi() % 3]
	var spin := _dice.randf() * PI
	for i in 2:
		var turn := Basis(Vector3.UP, spin + i * PI / 2.0)
		for layer in 3:
			_put("wedge far", Transform3D(turn, at + Vector3.UP * (2.4 + layer * 1.7) * tall),
				Vector3(4.4 - layer * 1.0, 3.2, 0.16) * tall, green, "card")
	_box(at + Vector3.UP * 0.5 * tall, Vector3(0.5, 1.2, 0.5) * tall, "8a5c30", "card", spin, "far")


func _buildings() -> void:
	var shown := 0
	for row in 3:
		var out := 112.0 + row * 38.0
		for i in range(-6, 7):
			for side: float in [-1.0, 1.0]:
				for way in 2:
					# Rows along the long sides, then the same along the short ones.
					var along := i * 30.0 + _dice.randf_range(-4, 4)
					if way == 1 and absf(along) > 100.0 + row * 38.0 - 14.0:
						continue
					var at := Vector3(along, STREET, side * out) if way == 0 else Vector3(side * (out + 14.0), STREET, along)
					var tall := _dice.randf_range(16, 34) + row * 16.0 + (30.0 if _dice.randf() > 0.85 else 0.0)
					var size := Vector3(_dice.randf_range(20, 27), tall, _dice.randf_range(20, 27))
					_building(at, size)
					if row == 0 and absf(along) < 95.0 and _dice.randf() < 0.5:
						var face := Vector3(0, 0, -side) if way == 0 else Vector3(-side, 0, 0)
						var half := size.z / 2.0 if way == 0 else size.x / 2.0
						_sign(at + Vector3.UP * (tall + 3.4) + face * (half - 1.0), face, SIGNS[shown % SIGNS.size()], 1.6)
						shown += 1


func _building(at: Vector3, size: Vector3) -> void:
	_box(at + Vector3.UP * size.y / 2.0, size, WALLS[_dice.randi() % WALLS.size()], "windows", 0.0, "far")
	var roof := at + Vector3.UP * size.y
	if _dice.randf() < 0.4:
		# It's a box, and somebody left it open.
		for i in 4:
			var turn := Basis(Vector3.UP, i * PI / 2.0)
			var reach := size.z if i % 2 == 0 else size.x
			var wide := size.x if i % 2 == 0 else size.z
			var lean := Basis(Vector3.RIGHT, _dice.randf_range(-1.1, 0.5))
			var long := reach * 0.42
			_put("box far", Transform3D(turn * lean, roof + turn * Vector3(0, 0, reach / 2.0) + turn * lean * Vector3(0, long / 2.0, 0)),
				Vector3(wide, long, 0.9), KRAFT, "card")
	else:
		_box(roof + Vector3.UP * 0.4, Vector3(size.x + 1.6, 1.3, size.z + 1.6), KRAFT, "layers", 0.0, "far")
		if _dice.randf() < 0.5:
			_round(roof + Vector3(3, 4.2, -2), 2.0, 4.0, "a8683a", "card", Basis.IDENTITY, "far")
			_put("cone far", Transform3D(Basis.IDENTITY, roof + Vector3(3, 7.0, -2)), Vector3(4.6, 1.8, 4.6), "8a5c30", "card")


## The mast, and a jib out over the road that hangs below it.
func _crane() -> void:
	var foot := Vector3(-24, YARD, -64)
	var top := 44.0
	_box(foot + Vector3.UP * 0.8, Vector3(8, 1.6, 8), "b4b2aa", "concrete")
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.6, 1.6]:
			_beam(foot + Vector3(x, 1, z), foot + Vector3(x, top, z), 0.5, YELLOW)
	for i in 13:
		var low := 1.6 + i * 3.25
		var lean := 1.6 if i % 2 else -1.6
		for side: float in [-1.6, 1.6]:
			_beam(foot + Vector3(-lean, low, side), foot + Vector3(lean, low + 3.25, side), 0.28, YELLOW)
			_beam(foot + Vector3(side, low, lean), foot + Vector3(side, low + 3.25, -lean), 0.28, YELLOW)
	var head := foot + Vector3.UP * top
	_box(head + Vector3(0, 1.4, 0), Vector3(4.6, 2.8, 4.6), YELLOW, "metal")
	_box(head + Vector3(3.6, 0.6, 1), Vector3(2.8, 3.2, 3.2), "7fb0c2", "plastic")
	_beam(head, head + Vector3.UP * 9.0, 0.7, YELLOW)
	for side: float in [-1.2, 1.2]:
		_beam(head + Vector3(side, 1, -16), head + Vector3(side, 1, 74), 0.45, YELLOW)
	_beam(head + Vector3(0, 3.6, 2), head + Vector3(0, 3.2, 72), 0.4, YELLOW)
	for i in 23:
		for side: float in [-1.2, 1.2]:
			_beam(head + Vector3(side, 1, 2.0 + i * 3.1), head + Vector3(0, 3.5, 3.5 + i * 3.1), 0.22, YELLOW)
			_beam(head + Vector3(0, 3.5, 3.5 + i * 3.1), head + Vector3(side, 1, 5.1 + i * 3.1), 0.22, YELLOW)
	_beam(head + Vector3.UP * 9.0, head + Vector3(0, 3.4, 50), 0.14, "3a322c")
	_beam(head + Vector3.UP * 9.0, head + Vector3(0, 1.4, -15), 0.14, "3a322c")
	_box(head + Vector3(0, -1, -14), Vector3(3.4, 4, 4), "a8a69e", "concrete")
	for side: float in [-1.0, 1.0]:
		_sign(head + Vector3(side * 1.5, 2.2, 30), Vector3(side, 0, 0), "NO REFUNDS", 1.2)


func _yard() -> void:
	for each: Array in [[-73, 14], [-70, 50], [-38, 44], [-8, 12], [14, -14], [26, 14], [70, 12], [70, -24], [-40, -20], [-6, -34], [40, 62], [-58, -8]]:
		_prop("cone", Vector3(each[0], YARD, each[1]), each[0])
	# Pipes nobody ordered.
	for i in 3:
		_pipe(Vector3(-46.0 + i * 3.5, YARD + 1.7, 5.0))
	for i in 2:
		_pipe(Vector3(-44.2 + i * 3.5, YARD + 4.7, 5.0))
	_prop("cabin", Vector3(-70, YARD, 8))
	_sign(Vector3(-65.8, YARD + 5.8, 8), Vector3.RIGHT, "SITE OFFICE", 1.3)
	_prop("digger", Vector3(-52, YARD, -30), 0.5)
	_prop("digger", Vector3(22, YARD, 46), 2.0)
	for each: Array in [[-62, 14, 0.4], [16, -40, 2.0], [66, 20, 4.0]]:
		_prop("mixer", Vector3(each[0], YARD, each[1]), each[2], 1.2)
	for each: Array in [[-57, 0, 0.3], [-53, 1.5, 0.9], [18, -30, 0.1], [22, -31, 1.4], [71, 52, 0.5], [-33, 43.5, 1.0]]:
		_prop("pallet", Vector3(each[0], YARD, each[1]), each[2], 1.2)
	for each: Array in [[-72, 40, -2.2], [-14, 6, 0.8], [72, -4, 1.6], [-44, -46, 3.6], [24, 58, 0.3]]:
		_prop("lamp", Vector3(each[0], YARD, each[1]), each[2], 1.3)
	_scaffold(Vector3(70, YARD, -30), 18.0, 14.0)
	_scaffold(Vector3(-42, YARD, -60), 18.0, 14.0)
	for each: Array in [[-60, 22, 1.2, "1f7bff"], [-57, 22.4, 1.6, "e02f8a"], [-54.5, 21.8, 1.9, "39a845"], [-30, 20, 0.4, "ff8a2a"], [28, 8, 2.8, "ff8a2a"], [70, 44, 4.4, "ff8a2a"], [68, 38, 4.9, "1f7bff"]]:
		_worker(Vector3(each[0], YARD, each[1]), each[2], each[3])


func _pipe(at: Vector3) -> void:
	_round(at, 1.65, 12.0, "b9b6ac", "concrete", Basis(Vector3.RIGHT, PI / 2.0))
	for end: float in [-6.0, 6.0]:
		_round(at + Vector3(0, 0, end), 1.3, 0.06, "2a2622", "concrete", Basis(Vector3.RIGHT, PI / 2.0))


## One of the props in courses/models.
func _prop(file: String, at: Vector3, yaw := 0.0, scale_by := 1.0) -> void:
	var where := Transform3D(Basis(Vector3.UP, yaw), at)
	_put("%s near" % file, where, Vector3.ONE * scale_by, "ffffff", "")


func _scaffold(at: Vector3, long: float, tall: float) -> void:
	var steps := int(long / 4.5)
	for i in steps + 1:
		for side: float in [-1.4, 1.4]:
			_beam(at + Vector3(side, 0, i * 4.5 - long / 2.0), at + Vector3(side, tall, i * 4.5 - long / 2.0), 0.3, "cfc8ba")
	for level in int(tall / 4.4):
		var y := 4.2 + level * 4.4
		_box(at + Vector3(0, y, 0), Vector3(3, 0.35, long), "c79a64", "wood")
		for i in steps:
			var low := at + Vector3(-1.4, y - 4.0, i * 4.5 - long / 2.0)
			_beam(low, low + Vector3(0, 4.0, 4.5), 0.2, "cfc8ba")


## A flat paper man in a hard hat, held up by a stand.
func _worker(at: Vector3, yaw: float, shirt: String) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for side: float in [-0.26, 0.26]:
		_box(at + turn * Vector3(side, 0.6, 0), Vector3(0.36, 1.2, 0.14), "3b4a66", "card", yaw)
	_box(at + turn * Vector3(0, 1.75, 0), Vector3(1.0, 1.2, 0.16), shirt, "card", yaw)
	_put("box near", Transform3D(turn * Basis(Vector3.BACK, 0.9), at + turn * Vector3(0.75, 2.3, 0)), Vector3(0.9, 0.28, 0.13), shirt, "card")
	_round(at + turn * Vector3(0, 2.75, 0), 0.42, 0.15, "e9bd92", "card", turn * Basis(Vector3.RIGHT, PI / 2.0))
	_box(at + turn * Vector3(0, 3.05, 0), Vector3(0.9, 0.34, 0.2), "ffd21f", "card", yaw)


func _sky() -> void:
	for i in 13:
		var turn := TAU * i / 13.0 + _dice.randf_range(-0.15, 0.15)
		var at := Vector3(cos(turn), 0, sin(turn)) * _dice.randf_range(170, 270) + Vector3.UP * _dice.randf_range(72, 125)
		var face := Basis(Vector3.UP, -turn - PI / 2.0)
		var big := _dice.randf_range(0.8, 1.5)
		for puff: Array in [[0, 0, 12], [-13, -3, 8], [13, -3, 9], [-6, 4, 8], [7, 3, 8]]:
			_round(at + face * Vector3(puff[0], puff[1], 0) * big, puff[2] * big, 0.8, "f7f1e2", "flat", face * Basis(Vector3.RIGHT, PI / 2.0), "far")
		for side: float in [-9.0, 9.0]:
			_beam(at + face * Vector3(side, 8, 0) * big, at + face * Vector3(side, 0, 0) * big + Vector3.UP * 160.0, 0.18, "8d8678", "far")
	var sun := Vector3(150, 92, -205)
	var facing := Basis.looking_at(sun.normalized())
	_round(sun, 15, 1.0, "ffc22e", "flat", facing * Basis(Vector3.RIGHT, PI / 2.0), "far")
	for i in 14:
		var spin := facing * Basis(Vector3.BACK, TAU * i / 14.0)
		_put("wedge far", Transform3D(spin, sun + spin * Vector3(0, 19, 0.5)), Vector3(6, 7, 0.8), "ffae1c", "flat")


## A card with words on, and struts down to whatever it stands on, `legs` long.
func _sign(at: Vector3, face: Vector3, words: String, scale_by: float, legs := 0.0) -> void:
	var wide := (words.length() * 0.78 + 1.4) * scale_by
	var turn := Basis.looking_at(-face)
	_put("box near", Transform3D(turn, at), Vector3(wide, 2.2 * scale_by, 0.35), "f3ead6", "card")
	var label := Label3D.new()
	label.text = words
	label.font_size = 96
	label.pixel_size = 0.0135 * scale_by
	label.outline_size = 0
	label.modulate = Color("a8321f")
	label.shaded = true
	label.transform = Transform3D(turn, at + face * 0.24)
	add_child(label)
	for side: float in [-0.35, 0.35]:
		_beam(at + turn * Vector3(side * wide, -1.0 * scale_by, -0.4), at + turn * Vector3(side * wide, minf(-2.4 * scale_by, -legs), -0.4), 0.3, "8a5c30")


## Words in the same red ink as the arrows on the road.
func _print(at: Vector3, turn: Vector3, words: String, scale_by: float) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 128
	label.pixel_size = 0.01 * scale_by
	label.outline_size = 0
	label.line_spacing = -24
	label.modulate = Color("a8321f")
	label.shaded = true
	label.double_sided = false
	label.position = at
	label.rotation_degrees = turn
	add_child(label)


func _box(at: Vector3, size: Vector3, color: String, look: String, yaw := 0.0, group := "near") -> void:
	_put("box " + group, Transform3D(Basis(Vector3.UP, yaw), at), size, color, look)


func _round(at: Vector3, radius: float, tall: float, color: String, look: String, turn := Basis.IDENTITY, group := "near") -> void:
	_put("round " + group, Transform3D(turn, at), Vector3(radius * 2.0, tall, radius * 2.0), color, look)


func _beam(from: Vector3, to: Vector3, thick: float, color: String, group := "near") -> void:
	var way := (to - from).normalized()
	var turn := Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.95 else Vector3.UP)
	_put("box " + group, Transform3D(turn, (from + to) / 2.0), Vector3(thick, thick, from.distance_to(to)), color, "metal")


func _put(shape: String, where: Transform3D, size: Vector3, color: String, look: String) -> void:
	for each: Array in _clear:
		if shape.ends_with("near") and Vector2(where.origin.x - each[0], where.origin.z - each[1]).length() < each[2]:
			return
	if not _parts.has(shape):
		_parts[shape] = []
	_parts[shape].append([where.scaled_local(size), size, Color(color), LOOKS.get(look, MODEL)])


func _finish() -> void:
	for shape: String in _parts:
		var list: Array = _parts[shape]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_colors = true
		many.use_custom_data = true
		var kind := shape.get_slice(" ", 0)
		many.mesh = _shape(kind)
		many.instance_count = list.size()
		for i in list.size():
			var size: Vector3 = list[i][1]
			many.set_instance_transform(i, list[i][0])
			many.set_instance_color(i, list[i][2])
			many.set_instance_custom_data(i, Color(size.x, size.y, size.z, list[i][3] + 1))
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		if list[0][3] == MODEL:
			shown.set_meta("model", kind)
		if shape.ends_with("far"):
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shown)


func _shape(kind: String) -> Mesh:
	match kind:
		"round", "cone":
			var tube := Build.cylinder_mesh(0.5, 1.0, 0.06 if kind == "cone" else 0.5)
			tube.radial_segments = 20
			tube.rings = 1
			return tube
		"wedge":
			var made := PrismMesh.new()
			made.size = Vector3.ONE
			return made
	return Build.box_mesh(Vector3.ONE)
