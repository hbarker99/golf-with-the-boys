extends Node3D
## The volcano climb's finished look: columns of rock all the way round, stone dragon
## heads that the lava pours out of, braziers, a giant that never made it out of the
## lava, gold that has slipped down from the dragon's lair, and the cave as his jaws.
##
## None of it can be hit, and it finds everything from the pieces that are there. Set
## `"on": false` to get the plain blocks back. ps1_look.gd gives it its textures.

const ROCK := Color("78708c")
const GREYS: Array[Color] = [Color("6a6480"), Color("78708c"), Color("585268"), Color("847a98")]
const STATUE := Color("d6bccb")
const BONE := Color("e8dcc6")
const IRON := Color("4a4658")
const GOLD := Color("ffc23a")
const DARK_GOLD := Color("e08a20")
## Every how many metres of road there is a brazier on the inner wall.
const BRAZIERS := 15
## How many metres of road go in one lot of columns, so that each gets its own lights.
const LOT := 14

const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color;
varying float high;
void vertex() { high = UV.y * 2.0; }
void fragment() {
	float edge = pow(abs(dot(NORMAL, VIEW)), 2.0);
	ALBEDO = tint.rgb * edge * tint.a * (1.0 - smoothstep(0.2, 0.9, high));
}
"""

var _course: Course
var _bones: RefCounted
var _crater: Node3D
var _on := true
var _dice := RandomNumberGenerator.new()
var _flames: Array[Node3D] = []
var _time := 0.0
var _lots := {}
var _basalt: RefCounted


func setup(piece: Piece) -> void:
	_course = piece.course
	_on = bool(piece.data.get("on", true))
	_bones = piece.course.gadget("bones.gd").new()
	_dice.seed = 5
	_basalt = piece.course.gadget("basalt.gd").new()
	_basalt.dice = _dice


func _ready() -> void:
	if _on:
		# It looks at where everything else is, so that has to be there first.
		_dress.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	for i in _flames.size():
		_flames[i].scale.y = 1.0 + 0.28 * sin(floor(_time * 10.0) * 2.1 + i * 1.3)


func _dress() -> void:
	var piece: Piece = _course.pieces.get("crater")
	if not is_inside_tree() or piece == null or piece.get_child_count() == 0:
		return
	_crater = piece.get_child(0)
	_columns()
	_eggs()
	_rim()
	_heads()
	_braziers()
	_giant()
	_coins()
	_cave()
	_sky()
	_basalt.finish(self, _bones, ROCK)
	for key: Array in _lots:
		_bones.many(self, key[1], _lots[key], key[2], key[3])


## Things that are drawn together: `where` keeps far apart ones in lots of their own.
func _add(where: Variant, shape: Mesh, at: Transform3D, color: Color, kind: String) -> void:
	var key := [where, shape, color, kind]
	if not _lots.has(key):
		_lots[key] = []
	_lots[key].append(at)


func _end() -> int:
	return _crater._road.size() - 1


func _at(s: float, across: float, up: float) -> Vector3:
	return _crater._at(clampi(roundi(s), 0, _end()), across, up)


## Up the road, but level.
func _way(s: float) -> Vector3:
	var i := clampi(roundi(s), 1, _end() - 1)
	var way: Vector3 = _crater._road[i + 1] - _crater._road[i - 1]
	return Vector3(way.x, 0, way.z).normalized()


## A place on the floor or the bank, `across` metres out, with its y pointing off it.
func _lying(s: float, across: float) -> Transform3D:
	var angle := asin(clampf((across - 2.5) / 7.0, 0.0, 1.0))
	var out: Vector3 = _crater._out[clampi(roundi(s), 0, _end())]
	var up := (Vector3.UP * cos(angle) - out * sin(angle)).normalized()
	var side := up.cross(_way(s)).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), _at(s, across, 7.0 * (1.0 - cos(angle))) + up * 0.05)


func _columns() -> void:
	var back := []
	for i in range(0, _end() + 1):
		var wall: PackedVector3Array = _crater._above(i)
		var out: Vector3 = _crater._out[i]
		var row := PackedVector3Array()
		for point in wall:
			row.append(point + out * 4.4)
		back.append(row)
	_crater_wall(false)
	_backing(back)
	var s := 0.0
	while s <= _end():
		var i := int(s)
		var wall: PackedVector3Array = _crater._above(i)
		var out: Vector3 = _crater._out[i]
		var foot := wall[0] + Vector3.DOWN * 0.6
		var full := wall[6] - foot
		var up := full.normalized()
		var tall := full.length()
		# Broken stumps in front, and taller ones behind them.
		for row in 3:
			var wave := 0.5 + 0.5 * sin(s * 0.19 + row) * sin(s * 0.071 + 2.0 * row)
			var low: float = [1.2, 6.0, tall + 1.0][row]
			var high: float = [5.5, 0.55 * tall, tall + 2.5][row]
			var long := lerpf(low, maxf(low, high), clampf(wave * 0.75 + _dice.randf_range(0.0, 0.35), 0.0, 1.0))
			var thick := 1.05 * (1.0 + 0.3 * row)
			var from: Vector3 = foot + out * [1.0, 2.2, 3.5][row] - up * 2.5
			var to: Vector3 = from + up * (long + 2.5)
			_basalt.column(i / LOT, from, to, thick)
		s += 1.7
	_behind_tee()


## Stumps on the low wall behind the tee, as high as it is, and the far wall behind them.
func _behind_tee() -> void:
	for id: String in ["tee-wall", "tee-wall-bank"]:
		var wall: Piece = _course.pieces.get(id)
		if wall == null:
			continue
		var size := wall.size(Vector3.ONE)
		for each: MeshInstance3D in wall.find_children("*", "MeshInstance3D", true, false):
			each.visible = false
		var many := ceili(size.x / 1.5)
		for i in many + 1:
			var place := wall.global_transform * Vector3((float(i) / many - 0.5) * (size.x - 1.0), size.y / 2.0, 0.4)
			_basalt.column(id, Vector3(place.x, 0, place.z), place + Vector3.UP * _dice.randf_range(0.02, 0.3), 1.0)
	var rows: Array = _crater._behind
	if rows.is_empty():
		return
	var back := []
	for i in rows.size():
		var row: PackedVector3Array = rows[i]
		var out := Vector3(row[0].x, 0, row[0].z).normalized()
		var moved := PackedVector3Array()
		for point in row:
			moved.append(point + out * 3.4)
		back.append(moved)
		for k in 3:
			# The outer ones are further apart, because the wall is round.
			var foot: Vector3 = row[0] + out * [0.6, 1.8, 3.0][k]
			var bend: Vector3 = row[1] + out * [0.6, 1.8, 3.0][k]
			if k == 0 and i % 2 == 0:
				_basalt.column(["behind", i / LOT], foot, foot + Vector3.UP * _dice.randf_range(4.0, 10.0), 1.05)
			elif k > 0:
				_basalt.column(["behind", i / LOT], foot, bend, 1.1)
				if k == 1:
					var middle := row[4] + out * 1.8
					_basalt.column(["behind", i / LOT], bend + Vector3.DOWN, middle + (middle - bend).normalized() * _dice.randf_range(-1.0, 1.0), 1.1)
				else:
					var middle := row[4] + out * 2.6
					_basalt.column(["behind", i / LOT], middle + (bend - middle) * 0.3, row[7] + out * 2.6 + Vector3.UP, 1.1)
	_backing(back)


## The plain rock above the road is only in the way of the columns.
func _crater_wall(shown: bool) -> void:
	for each in _crater.get_children():
		if each is MeshInstance3D and each.get_meta("ps1", "") == "rock":
			each.visible = shown


## Dark rock behind the columns, so that nothing shows through between them.
func _backing(rows: Array) -> void:
	for from in range(0, rows.size() - 1, LOT):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		for i in range(from, mini(from + LOT, rows.size() - 1)):
			var near: PackedVector3Array = rows[i]
			var far: PackedVector3Array = rows[i + 1]
			for k in near.size() - 1:
				for corner: Vector3 in [near[k], near[k + 1], far[k], far[k], near[k + 1], far[k + 1]]:
					tool.add_vertex(corner)
		tool.generate_normals()
		_bones.mesh(self, tool.commit(), Transform3D(), Color("2c2438"), "rock")


## The round lumps on the bank are eggs that have rolled down from the lair. They stay as
## round as the lumps, so what you see is what the ball hits.
func _eggs() -> void:
	var shells := [Color("4f9a72"), Color("b8485a"), Color("d8b070")]
	var count := 0
	for piece: Piece in _course.pieces.values():
		if not str(piece.data.get("id", "")).begins_with("lump-"):
			continue
		for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			each.visible = false
		var turn := Basis(Vector3.RIGHT.rotated(Vector3.UP, count * 2.1), 0.5 + 0.2 * (count % 3))
		_bones.mesh(self, _egg(), Transform3D(turn * Basis.from_scale(Vector3.ONE * piece.number("radius", 2.0)), piece.global_position), shells[count % 3], "painted")
		_bones.ball(self, piece.global_position, piece.number("radius", 2.0) * 0.95, shells[count % 3].darkened(0.6), "plain")
		count += 1


var _shell: ArrayMesh


## Rows of scales that overlap like roof tiles, one metre in radius.
func _egg() -> ArrayMesh:
	if _shell:
		return _shell
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	const ROWS := 9
	var on := func(down: float, round_: float, far: float) -> Vector3:
		return Vector3(sin(down) * cos(round_), cos(down), sin(down) * sin(round_)) * far
	for row in ROWS:
		var top := PI * row / ROWS
		var low := PI * (row + 1.5) / ROWS
		var many := maxi(5, roundi(15.0 * sin(PI * (row + 0.6) / ROWS)))
		for i in many:
			var middle := TAU * (i + 0.5 * (row % 2)) / many
			var wide := TAU / many * 0.54
			var tip: Vector3 = on.call(minf(low, PI), middle, 1.04)
			var ridge: Vector3 = on.call(lerpf(top, low, 0.45), middle, 1.04)
			var start: Vector3 = on.call(top, middle, 0.96)
			for side: float in [-1.0, 1.0]:
				var high: Vector3 = on.call(top, middle + side * wide, 0.95)
				var edge: Vector3 = on.call(minf(lerpf(top, low, 0.62), PI), middle + side * wide, 0.985)
				for face: Array in [[start, high, ridge], [high, edge, ridge], [edge, tip, ridge]]:
					if side < 0.0:
						face.reverse()
					for corner: Vector3 in face:
						# Dark where a scale comes out from under the one above it.
						tool.set_color(Color.WHITE * (0.45 if corner == start or corner == high else (0.8 if corner == edge else 1.25)))
						tool.add_vertex(corner)
	tool.generate_normals()
	_shell = tool.commit()
	return _shell


func _rim() -> void:
	for i in 40:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 40.0)
		var from := out * _dice.randf_range(19.0, 24.0) + Vector3.UP * 52.0
		var to := out * 20.0 + Vector3.UP * _dice.randf_range(63.0, 70.0)
		_basalt.column("rim", from, to, 2.4)


## Something made in Blender, from the models folder.
func _model(file: String, place: Transform3D, color := Color.WHITE, kind := "painted") -> MeshInstance3D:
	var path := _course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		_course.problem.emit("The model %s doesn't work" % file)
		return null
	var scene := document.generate_scene(state)
	var made: MeshInstance3D = null
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		made = _bones.mesh(self, each.mesh, place, color, kind)
	scene.free()
	return made


## `face` is the way it looks.
func _facing(at: Vector3, face: Vector3, size: float) -> Transform3D:
	return Transform3D(Basis.looking_at(face, Vector3.UP) * Basis.from_scale(Vector3.ONE * size), at)


## The lava falls run out of three big stone dragons, and the streams out of small ones.
func _heads() -> void:
	for piece: Piece in _course.pieces.values():
		var file := str(piece.data.get("file", ""))
		if not file in ["lava_fall.gd", "lava_stream.gd"] or piece.get_child_count() == 0:
			continue
		var down := piece.global_basis.z.normalized()
		var out := -piece.global_basis.x.normalized()
		for each in piece.get_child(0).get_children():
			if each is MeshInstance3D and each.get_meta("ps1", "") == "rock" and each.mesh.size.y > 1.0:
				each.visible = false
		if file == "lava_fall.gd":
			var high := piece.size(Vector3(12, 14, 1.4)).y
			_model("graveyard-dragon-head.glb", _facing(piece.global_position - down * 2.6 + out * 0.3 + Vector3.UP * (high - 2.2), down, 1.95), STATUE, "plain")
		else:
			_model("graveyard-dragon-head.glb", _facing(piece.global_position + out * 10.6 + Vector3.UP * 7.4, (-out + Vector3.DOWN * 0.5).normalized(), 0.45), STATUE, "plain")


func _brazier(at: Vector3) -> void:
	_add("iron", _tapered(0.16, 0.16, 1.3), Transform3D(Basis(), at + Vector3.UP * 0.65), IRON, "metal")
	_add("iron", _tapered(0.25, 0.62, 0.6), Transform3D(Basis(), at + Vector3.UP * 1.5), IRON, "metal")
	for i in 2:
		var flame: MeshInstance3D = _bones.mesh(self, Build.cylinder_mesh(0.42 - 0.14 * i, 1.4 - 0.3 * i, 0.02),
			Transform3D(Basis(), at + Vector3(0.14 * i, 2.3, 0.1 * i)), Color("ff6a18") if i == 0 else Color("ffc048"), "glow")
		_flames.append(flame)


var _shapes := {}


func _tapered(bottom: float, top: float, tall: float) -> CylinderMesh:
	var key := [bottom, top, tall]
	if not _shapes.has(key):
		var shape := Build.cylinder_mesh(bottom, tall, top)
		shape.radial_segments = 7
		_shapes[key] = shape
	return _shapes[key]


func _braziers() -> void:
	for s in range(10, _end() - 4, BRAZIERS):
		# Only where there is a wall to stand on.
		for try: int in [s, s + 4, s - 4]:
			if not (_crater._open(try) or _crater._open(try - 1) or _crater._open(try + 1)):
				_brazier(_at(try, -6.45, 1.0))
				break


## He never made it out. The lava goes over him as it rises.
func _giant() -> void:
	var lava: Piece = _course.pieces.get("lava")
	var level := lava.position.y if lava else 2.5
	_model("graveyard-skull.glb", _facing(Vector3(-1, level + 0.5, 3), Vector3(-0.75, 0.12, 0.65), 0.6))
	for i in 6:
		var spine := Vector3(11.0 + 3.2 * i, level - 2.0, -7.0 - 2.7 * i)
		for side: float in [-1.0, 1.0]:
			_model("graveyard-rib.glb", _facing(spine + Vector3(0.6, 0, 0.8) * 3.2 * side, Vector3(0.6, 0, 0.8) * side, 0.8 - 0.05 * i))
	for i in 12:
		var out := Vector3.RIGHT.rotated(Vector3.UP, _dice.randf() * TAU) * _dice.randf_range(8.0, 32.0)
		_bones.ball(self, out + Vector3.UP * level, _dice.randf_range(0.8, 2.4), Color("4a3a48"), "rock", Vector3(1, 0.35, 1))


## None at the bottom, and more and more on the way up. They lie flat, near the edges.
func _coins() -> void:
	for i in 520:
		var s := 120.0 + (_end() - 122.0) * pow(_dice.randf(), 0.5)
		var across := _dice.randf_range(-5.7, -4.2) if _dice.randf() < 0.45 else 3.0 + absf(_dice.randfn(0.0, 1.7))
		var place := _lying(s, minf(across, 8.5))
		place.basis = place.basis * Basis.from_euler(Vector3(_dice.randf_range(-0.12, 0.12), _dice.randf() * TAU, _dice.randf_range(-0.12, 0.12)))
		_add(["coin", int(s) / 40], _tapered(0.34, 0.34, 0.08), place, GOLD if i % 3 else DARK_GOLD, "metal")


## The way into the lair is a dragon's mouth.
func _cave() -> void:
	var top := _end()
	var on := _way(top)
	var out: Vector3 = _crater._out[top]
	var base: Vector3 = _crater._road[top]
	var place := func(ahead: float, across: float, up: float) -> Vector3: return base + on * ahead + out * across + Vector3.UP * up
	for id in ["cave-back", "cave-in", "cave-out", "cave-roof"]:
		var piece: Piece = _course.pieces.get(id)
		if piece:
			for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
				each.material_override = Build.material(Color("5a5068"))
				each.set_meta("ps1", "rock")
				each.visible = id == "cave-roof"
	# Columns for walls, with their fronts where the walls that the ball hits are.
	for side: float in [-1.0, 1.0]:
		var face := 1.35 + side * 8.25
		for i in 13:
			var ahead := 1.5 + 1.45 * i
			for row in 2:
				var foot: Vector3 = place.call(ahead + 0.7 * row, face + side * (0.98 + 1.2 * row), -2.0)
				var high := _dice.randf_range(3.2, 6.0) if row == 0 else _dice.randf_range(8.0, 10.5)
				_basalt.column(["cave", side], foot, foot + Vector3.UP * (high + 2.0), 1.0)
			# Gold that has slid down along the foot of them.
			for k in 5:
				var spot: Vector3 = place.call(ahead + _dice.randf() * 1.4, face - side * _dice.randf_range(0.1, 1.1) * (0.4 + 0.05 * i), 0.09)
				_add("spilt", _tapered(0.34, 0.34, 0.08), Transform3D(Basis.from_euler(Vector3(_dice.randf_range(-0.12, 0.12), _dice.randf() * TAU, _dice.randf_range(-0.12, 0.12))), spot), GOLD if k % 3 else DARK_GOLD, "metal")
	for i in 13:
		for row in 2:
			var foot: Vector3 = place.call(18.98 + 1.2 * row, -7.4 + 1.46 * i + 0.7 * row, -2.0)
			_basalt.column("cave", foot, foot + Vector3.UP * (2.0 + (_dice.randf_range(4.0, 8.0) if row == 0 else 12.0)), 1.0)
	for i in 15:
		var turn := PI * i / 14.0
		var across := 1.4 - cos(turn) * 11.4
		var up := sin(turn) * 12.6 - 0.5
		for row in 5:
			var stone: MeshInstance3D = _bones.ball(self, place.call(3.0 + 4.5 * row, across - cos(turn) * 0.8 * mini(row, 2), up), 3.0 + 0.4 * mini(row, 2), GREYS[(i + row) % 4], "rock", Vector3(1, 1.15, 1))
			stone.rotation = Vector3(i * 1.3, i * 0.7 + row, 0)
		if i > 2 and i < 12:
			var from: Vector3 = place.call(0.4, 1.4 + (across - 1.4) * 0.86, up - 1.6)
			var to: Vector3 = place.call(-0.3, 1.4 + (across - 1.4) * 0.72, maxf(3.6, up - 5.0 - 1.4 * (i % 2)))
			if from.y - to.y > 1.0:
				_bones.rod(self, from, to, 0.85, BONE, "bone", 0.04)
	# You can see the bottom of the green from the start of the climb.
	_bones.mesh(self, Build.box_mesh(Vector3(19, 3, 20)), Transform3D(Basis(out, Vector3.UP, on), place.call(8.6, 1.4, -2.75)), Color("5a5068"), "rock")
	# His gold has piled up against the back wall.
	var pile := Build.sphere_mesh(1.0, 9)
	pile.is_hemisphere = true
	pile.height = 1.0
	_bones.mesh(self, pile, Transform3D(Basis(out, Vector3.UP, on) * Basis.from_scale(Vector3(7.3, 6.0, 0.9)), place.call(18.0, 1.4, -0.1)), DARK_GOLD, "metal")
	for i in 260:
		var angle := _dice.randf() * PI
		var far := sqrt(_dice.randf())
		var spot: Vector3 = place.call(18.0 - sqrt(1.0 - far * far), 1.4 + cos(angle) * far * 7.5, -0.1 + sin(angle) * far * 6.0)
		_add("hoard", _tapered(0.4, 0.4, 0.1), Transform3D(Basis.from_euler(Vector3(_dice.randf() * 3.0, _dice.randf() * 3.0, _dice.randf() * 3.0)), spot), GOLD if i % 3 else DARK_GOLD, "metal")


func _sky() -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = 15.0
	shape.bottom_radius = 25.0
	shape.height = 62.0
	shape.radial_segments = 40
	shape.rings = 1
	shape.cap_top = false
	shape.cap_bottom = false
	var beam: MeshInstance3D = _bones.mesh(self, shape, Transform3D(Basis(), Vector3(0, 36, 0)), Color.WHITE, "keep")
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = BEAM
	look.set_shader_parameter("tint", Color(0.78, 0.47, 0.82, 0.05))
	beam.material_override = look
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sparks := CPUParticles3D.new()
	sparks.amount = 150
	sparks.lifetime = 9.0
	sparks.preprocess = 9.0
	sparks.position = Vector3(0, 3, 0)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(40, 1, 40)
	sparks.direction = Vector3.UP
	sparks.spread = 20.0
	sparks.gravity = Vector3(0, 0.5, 0)
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 3.5
	sparks.scale_amount_min = 0.5
	sparks.mesh = Build.box_mesh(Vector3.ONE * 0.2)
	sparks.material_override = Build.material(Color("ffa63a"), 1.0)
	sparks.set_meta("ps1", "glow")
	add_child(sparks)
