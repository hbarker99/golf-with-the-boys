extends Node3D
## The finished look of the jellyfish field: dusk under the sea, bumpers that glow, clams
## with pearls, and a lift made of bubbles. It only changes how things look, never how they
## play, and nothing it adds can be hit. For the plain blocks, set `"on": false` on this piece.
##
## It knows the pieces of the course by their ids. The models come from tools/models/jelly.py,
## the paint from sea_paint.gd, and the reef from sea_bed.gd.

## The field is painted in stretches this long, each lit by the jellyfish nearest to it.
const STRETCH := 10
const MOST := 7
## The field: pale sand that catches the light of the jellyfish, with grass at both ends.
const FIELD := """
shader_type spatial;
SUNLIGHT
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 jellies[7];
uniform vec3 colors[7];
uniform vec3 lift;
uniform float ripples = 0.0;
varying vec3 world;
varying vec3 facing;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = NORMAL;
}
void fragment() {
	vec2 at = world.xz;
	float pixel = length(fwidth(world));
	float fine = clamp(1.0 - pixel * 10.0, 0.0, 1.0);
	float big = texture(sea, at * 0.021).g;
	float ripple = 0.5 + 0.5 * sin(world.x * 1.3 + world.z * 2.6 + world.y * 2.0 + texture(sea, at * 0.03).g * 22.0);
	vec3 color = mix(vec3(0.58, 0.45, 0.80), vec3(0.88, 0.74, 0.96), smoothstep(0.3, 0.7, big)) * (0.86 + 0.18 * texture(sea, at * 0.31).b);
	color *= 0.93 + 0.09 * mix(0.5, ripple, fine);
	vec3 glow = vec3(0.0);
	vec2 cell = at * 1.3;
	vec2 off = fract(cell) - 0.5 - 0.5 * (vec2(hash(floor(cell)), hash(floor(cell) + 7.0)) - 0.5);
	glow += vec3(0.4, 1.0, 0.95) * smoothstep(0.05, 0.02, length(off)) * step(0.86, hash(floor(cell) + 3.0)) * fine;
	// Grass where you start, with a round end, and round the foot of the lift.
	float flat_ = smoothstep(0.80, 0.90, normalize(facing).y);
	float tee = smoothstep(0.06, -0.06, length(vec2(UV.x * 1.4, max(0.0, UV.y - 6.0))) - 9.5);
	float end = smoothstep(0.06, -0.06, length(at - lift.xz) - 6.5);
	float lawn = max(tee, end) * flat_ * step(abs(UV.x), 30.0);
	float blades = mix(0.5, texture(sea, at * 0.55).b, 0.75 * exp(-length(VERTEX) * 0.06));
	color = mix(color, mix(vec3(0.10, 0.36, 0.18), vec3(0.20, 0.58, 0.28), smoothstep(0.2, 0.8, blades)), lawn);
	for (int i = 0; i < 7; i++) {
		vec3 to = world - jellies[i].xyz;
		float near = dot(to, to);
		float size = jellies[i].w * jellies[i].w;
		glow += colors[i] * 0.95 * exp(-near / (size * 5.0));
		color *= 1.0 - 0.45 * exp(-dot(to.xz, to.xz) / (size * 0.8)) * step(abs(to.y), 3.0) * step(0.01, size);
	}
	vec3 out_ = world - lift;
	glow += vec3(0.25, 0.85, 1.0) * 0.55 * exp(-dot(out_, out_) / 14.0);
	ALBEDO = color;
	EMISSION = glow * (0.45 + 0.55 * color) + sunlight(sea, world, facing) * ripples;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"""
## Both parts of a jellyfish: the see-through bell, and what hangs from it. `crowd` is for
## the ones far away, which bring their own color and swim by themselves.
const START := """
uniform vec3 base : source_color = vec3(1.0);
uniform vec3 haze : source_color;
uniform float clear = 48.0;
uniform float crowd = 0.0;
varying vec3 tint;
varying vec3 model;
void vertex() {
	model = VERTEX;
	tint = mix(base, INSTANCE_CUSTOM.rgb, crowd);
	float own = INSTANCE_CUSTOM.a * 40.0 * crowd + MODEL_MATRIX[3].x * 0.15;
	float beat = sin(TIME * 1.3 + own) * crowd;
	VERTEX.xz *= 1.0 + 0.09 * beat * smoothstep(0.9, 0.0, VERTEX.y);
	VERTEX.y += crowd * (0.5 * sin(TIME * 0.4 + own) - 0.12 * beat);
"""
const BELL := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
""" + START + """
}
void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rib = pow(0.5 + 0.5 * cos(atan(model.z, model.x) * 12.0), 5.0) * smoothstep(1.0, 0.7, model.y);
	float spot = smoothstep(0.955, 0.985, dot(normalize(NORMAL), normalize(vec3(-0.25, 0.75, 0.6))));
	vec3 color = tint * (0.80 + 0.40 * rim) + vec3(0.30) * rib + vec3(0.9) * spot + vec3(0.18) * smoothstep(0.12, 0.0, model.y);
	float lost = 1.0 - exp2(-length(VERTEX) / clear);
	ALBEDO = mix(color, haze, lost);
	ALPHA = clamp(0.50 + 0.40 * rim * rim + 0.20 * rib + spot, 0.0, 0.95);
}
"""
const STRANDS := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
""" + START + """
	float down = max(0.0, 0.05 - VERTEX.y);
	float loose = COLOR.r * down * down * 0.16;
	VERTEX.x += loose * sin(TIME * 1.7 + VERTEX.y * 3.0 + VERTEX.z * 2.0 + own);
	VERTEX.z += loose * cos(TIME * 1.4 + VERTEX.y * 2.6 + VERTEX.x * 2.0 + own);
}
void fragment() {
	ALBEDO = mix(tint * 1.05, vec3(1.0), COLOR.g * 0.75);
}
"""
## Smoke that boils up out of a chimney. The model is a plain column, 1 high.
const PLUME := """
shader_type spatial;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
varying float up;
varying float lump;
void vertex() {
	up = VERTEX.y;
	float own = MODEL_MATRIX[3].x * 0.37;
	float round_ = atan(VERTEX.z, VERTEX.x) / 6.2832;
	lump = textureLod(sea, vec2(round_ * 1.0 + own, up * 0.9 - TIME * 0.035), 2.0).g * 0.65 + textureLod(sea, vec2(round_ * 2.0 - own, up * 2.1 - TIME * 0.07), 1.0).g * 0.35;
	VERTEX.xz *= 0.55 + 0.95 * lump;
	VERTEX.x += up * up * 0.35 + 0.05 * sin(TIME * 0.5 + up * 6.0 + own) * up;
}
void fragment() {
	vec3 up_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	ALBEDO = mix(vec3(0.26, 0.21, 0.45), vec3(0.62, 0.52, 0.86), smoothstep(0.3, 0.75, lump) * (0.75 + 0.25 * up_way.y));
	EMISSION = vec3(1.0, 0.38, 0.14) * exp(-up * 13.0) * 1.3;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
## The wobbling skin of the bubble lift.
const COLUMN := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float up;
void vertex() {
	up = VERTEX.y;
	VERTEX.xz *= 1.0 + 0.035 * sin(VERTEX.y * 1.9 - TIME * 3.0 + 2.0 * sin(atan(VERTEX.z, VERTEX.x))) + 0.02 * sin(VERTEX.y * 4.1 - TIME * 5.0);
}
void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(vec3(0.30, 0.80, 0.95), vec3(0.75, 1.0, 1.0), rim);
	ALPHA = (0.10 + 0.45 * pow(rim, 2.5) + 0.35 * exp(-(up + 4.65) * 0.9)) * smoothstep(4.65, 3.0, up);
}
"""
const HAZE := Color("1e2a86")
const ABOVE := Color("3a70d8")
const PINK := Color("ff4fc4")
const GLOWS: Array[Color] = [Color("ff5dc0"), Color("7a6bff"), Color("2ff0e0"), Color("ff9a4a"), Color("b56bff"), Color("35d6ff")]

var _course: Course
var _settings := {}
var _paint: RefCounted
var _bed: RefCounted
## Each stretch of the field: [where its middle is, its paint].
var _field: Array[Array] = []
var _jellies: Node
var _parts: Array = []
var _reds := -1.0
var _low := 0.0
var _turtle: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	set_process(false)
	if bool(_settings.get("on", true)):
		# The rest of the course is still being built.
		_dress.call_deferred()


func _exit_tree() -> void:
	if _bed:
		_bed.finish()


func _dress() -> void:
	if not is_inside_tree():
		return
	_paint = _course.gadget("sea_paint.gd").new()
	if _gadget("field") == null or not _paint.start(_course, "jelly"):
		return
	var wet := _gadget("underwater")
	if wet:
		_paint.ripples = wet.leave_to_fog(0.2)
	_bed = _course.gadget("sea_bed.gd").new()
	_bed.start(self, _paint, _course.gadget("reef_look.gd"), 8)
	_grow_reef()
	_dress_field()
	_dress_jellies()
	_dress_gadgets()
	set_process(true)


func _gadget(id: String) -> Node:
	var piece: Piece = _course.pieces.get(id)
	return piece.get_child(0) if piece and piece.get_child_count() else null


func _process(_delta: float) -> void:
	var time := _course.clock
	if is_instance_valid(_jellies):
		var places := PackedVector4Array()
		var colors := PackedVector3Array()
		for i in _jellies._jellies.size():
			var jelly: Node3D = _jellies._jellies[i]
			var color: Color = jelly.paint.albedo_color
			places.append(Vector4(jelly.position.x, jelly.position.y, jelly.position.z, float(_jellies._lines[i][5])))
			colors.append(Vector3(color.r, color.g, color.b))
			for part: ShaderMaterial in _parts[i]:
				part.set_shader_parameter("base", _bright(color))
		for stretch in _field:
			_light_up(stretch[0], stretch[1], places, colors)
	if _turtle:
		var turn := time * 0.07
		var out := Vector3(cos(turn), 0, sin(turn))
		_turtle[0].position = Vector3(-14, 25.0 + sin(time * 0.23) * 1.5, -128) + out * 22.0
		_turtle[0].basis = Basis.looking_at(Vector3(-out.z, cos(time * 0.23) * 0.1, out.x), Vector3.UP).scaled(Vector3.ONE * 1.5)
		for i in 2:
			_turtle[i + 1].rotation.z = (1.0 if i else -1.0) * (0.35 + 0.45 * sin(time * 1.7))


## Gives a stretch of the field the jellyfish nearest to it.
func _light_up(middle: Vector3, paint: ShaderMaterial, places: PackedVector4Array, colors: PackedVector3Array) -> void:
	var order := range(places.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		return Vector3(places[a].x, places[a].y, places[a].z).distance_squared_to(middle) < Vector3(places[b].x, places[b].y, places[b].z).distance_squared_to(middle))
	var near := PackedVector4Array()
	var tints := PackedVector3Array()
	for i in MOST:
		near.append(places[order[i]] if i < order.size() else Vector4(0, -999, 0, 0.001))
		tints.append(colors[order[i]] if i < order.size() else Vector3.ZERO)
	paint.set_shader_parameter("jellies", near)
	paint.set_shader_parameter("colors", tints)


## The colours of the plain ones, but stronger.
func _bright(color: Color) -> Color:
	return Color.from_hsv(color.h, minf(1.0, color.s * 1.35), 1.0)


# --- Round the field ------------------------------------------------------------

func _ground(x: float, z: float) -> float:
	return _low - 0.6 + 1.1 * sin(x * 0.061 + 0.7) * cos(z * 0.053) + 0.4 * sin(x * 0.17 + z * 0.13)


func _room(x: float, z: float) -> float:
	var near := INF
	var road: Array = _gadget("field")._road
	for i in range(0, road.size(), 4):
		near = minf(near, Vector2(road[i][0] - x, road[i][2] - z).length() - 11.0)
	return minf(near, Vector2(-7.4 - x, -147.5 - z).length() - 12.0)


func _grow_reef() -> void:
	for id: String in _course.pieces:
		for start: String in ["rock-", "coral-", "smoker-", "far-jelly-", "stem-", "bed"]:
			if id.begins_with(start):
				_course.pieces[id].visible = false
	var bed: Piece = _course.pieces["bed"]
	_low = bed.position.y + 1.0
	var middle := Vector3(-12, _low, -74)
	_bed.ground = _ground
	_bed.room = _room
	_bed.middle = middle
	_bed.light(HAZE, ABOVE, 0.45)
	_bed.shadows(65.0)
	_bed.shafts(9, 80.0, 26.0)
	_bed.bed(_bed.steps(-12.0, 5.0, 70.0, 300.0), _bed.steps(-74.0, 5.0, 100.0, 300.0)).material_override = _paint.look("dusk", Color("a79ade"))
	var lit: Material = _paint.look("lit", Color.WHITE, true)
	_bed.heads(70, Vector2(65, 105), 1.1, 1.0, lit)
	for kind in 6:
		_bed.sprinkle("coral-%d" % kind, 20, Vector2(60, 100), 0.5, 1.0, 2.0, _paint.look("lit", GLOWS[kind], true))
	for kind in 3:
		_bed.sprinkle("kelp-%d" % kind, 14, Vector2(60, 100), 4.0, 0.8, 1.3)
	# Columns of rock with a reef on top, and chimneys that smoke.
	var dice: RandomNumberGenerator = _bed.dice
	var road: Array = _gadget("field")._road
	var taken: Array[Vector3] = []
	var columns := [[], []]
	var smoke: Array[Transform3D] = []
	for i in 60:
		var s := dice.randi_range(0, road.size() - 1)
		var far := dice.randf_range(20.0, 46.0) * (1.0 if i % 2 else -1.0)
		var at: Vector3 = Vector3(road[s][0], road[s][1], road[s][2]) + _gadget("field")._right(s) * far
		if _room(at.x, at.z) < 5.0 or taken.any(func(other: Vector3) -> bool: return Vector2(other.x - at.x, other.z - at.z).length() < 11.0):
			continue
		taken.append(at)
		var foot := _ground(at.x, at.z) - 0.5
		if taken.size() % 2:
			var tall := maxf(6.0, at.y - foot + dice.randf_range(-3.0, 4.0))
			_column("butte", Vector3(at.x, foot, at.z), Vector3(dice.randf_range(9, 13), tall, dice.randf_range(9, 13)))
			for k in 7:
				var out := Vector2.from_angle(dice.randf() * TAU) * dice.randf_range(0.2, 3.0)
				columns[0].append([dice.randi_range(0, 5), Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.9, 1.7)), Vector3(at.x + out.x, foot + tall * 0.985, at.z + out.y))])
		else:
			var tall := maxf(9.0, at.y - foot + dice.randf_range(3.0, 11.0))
			var wide := dice.randf_range(9.0, 14.0)
			_column("chimney-%d" % (taken.size() / 2 % 2), Vector3(at.x, foot, at.z), Vector3(wide, tall, wide))
			smoke.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(wide * 0.95, 26.0, wide * 0.95)), Vector3(at.x, foot + tall * 0.98, at.z)))
	_plant(columns[0])
	var plumes: MultiMeshInstance3D = _paint.many(self, _paint.model("plume"), smoke, _paint.special(PLUME), false)
	if plumes:
		plumes.custom_aabb = AABB(Vector3(-90, -10, -210), Vector3(160, 110, 260))
	_crowd()
	_bed.school(3, 60, Vector3(-16, 29, -42), Vector2(12, 6), 0.15)
	_bed.school(1, 9, Vector3(3, 23.4, -14), Vector2(3, 5), 0.2, 0.8)
	_bed.school(3, 50, Vector3(-32, 24, -128), Vector2(10, 7), -0.16)
	_bed.school(4, 12, Vector3(2, 19, -112), Vector2(5, 4), 0.2)
	_turtle = _bed.animal("turtle")


func _column(file: String, at: Vector3, size: Vector3) -> void:
	var shown: MeshInstance3D = _paint.put(self, file, at, _bed.dice.randf() * TAU)
	if shown:
		shown.scale = size
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Glowing coral, as [kind, place].
func _plant(all: Array) -> void:
	for kind in 6:
		for shade in 2:
			var there: Array[Transform3D] = []
			for i in all.size():
				if all[i][0] == kind and i % 2 == shade:
					there.append(all[i][1])
			_paint.many(self, _paint.model("coral-%d" % kind, Color.WHITE, "reef"), there, _paint.look("lit", GLOWS[(kind + shade * 3) % 6], true), false)


## The ones that only drift past, high up.
func _crowd() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _paint.model("jelly-far")
	if many.mesh == null:
		return
	var dice: RandomNumberGenerator = _bed.dice
	many.instance_count = 38
	for i in many.instance_count:
		var size := dice.randf_range(0.9, 2.4)
		var lean := Basis.from_euler(Vector3(dice.randf_range(-0.4, 0.4), dice.randf() * TAU, dice.randf_range(-0.4, 0.4)))
		var side := dice.randf_range(14.0, 48.0) * (1.0 if i % 2 else -1.0)
		var way := dice.randf_range(-200.0, 15.0)
		var tall := lerpf(31.0, 22.0, clampf(-way / 150.0, 0.0, 1.0)) + dice.randf_range(-3.0, 14.0)
		if i % 4 == 0:
			side *= 0.35
			tall += 8.0
		many.set_instance_transform(i, Transform3D(lean.scaled(Vector3(size, size * 1.5, size)), Vector3(-12.0 + side, tall, way)))
		var color := GLOWS[[0, 0, 2, 3, 4, 0][dice.randi_range(0, 5)]]
		many.set_instance_custom_data(i, Color(color.r, color.g, color.b, dice.randf()))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
	# Both of its materials bring the colors along.
	var mesh: Mesh = many.mesh.duplicate()
	mesh.surface_set_material(0, _jelly_paint(BELL, PINK, 1.0))
	mesh.surface_set_material(1, _jelly_paint(STRANDS, PINK, 1.0))
	many.mesh = mesh


func _jelly_paint(code: String, color: Color, crowd := 0.0) -> ShaderMaterial:
	return _paint.special(code, {"base": color, "haze": HAZE, "crowd": crowd})


# --- The field ------------------------------------------------------------------

func _dress_field() -> void:
	var deck := _gadget("field")
	var lift: Piece = _course.pieces["lift"]
	var last: int = deck._road.size() - 1
	for from in range(0, last, STRETCH):
		var until := mini(last, from + STRETCH)
		var middle: Array = deck._road[(from + until) / 2]
		var paint: ShaderMaterial = _paint.special(FIELD.replace("SUNLIGHT", _paint.SUNLIGHT), {"lift": lift.position, "ripples": _paint.ripples})
		Build.mesh(self, _paint.skin_deck(deck, from, until), Vector3.ZERO, paint)
		_field.append([Vector3(middle[0], middle[1], middle[2]), paint])
	_paint.put(self, "ridge")
	_paint.put(self, "island")
	var rock: Material = _paint.look("dusk", Color("7468b8"))
	for id: String in ["tee-back", "rim-far", "rim-near", "rim-side", "rim-in-a", "rim-in-b"]:
		if _course.pieces.has(id):
			_paint.paint(_course.pieces[id], rock)
	_course.pieces["rock"].visible = false
	_paint.paint(_course.pieces["landing"], _paint.look("turf"))
	for each: CSGBox3D in _course.pieces["green"].find_children("*", "CSGBox3D", true, false):
		each.material = _paint.look("turf")
	# Coral along the top of the banks, on the outside.
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var all := []
	for i in 230:
		var s := dice.randi_range(3, deck._road.size() - 4)
		var side := 1 if i % 2 else -1
		var wall: Array = deck._side(s, side)
		if wall.size() < 10:
			continue
		var out: Vector3 = deck._right(s) * side
		var foot: Vector3 = wall[-1][0] + out * dice.randf_range(0.5, 1.15) + Vector3.DOWN * 0.45
		all.append([dice.randi_range(0, 5), Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.6, 1.15)), foot)])
	# And round the green, below its rim.
	var green: Piece = _course.pieces["green"]
	for i in 44:
		var turn := TAU * i / 44.0
		var way := Vector3(cos(turn), 0, sin(turn))
		var reach := 1.0 / maxf(absf(way.x) / 7.45, absf(way.z) / 6.95)
		if way.x < -0.55 and absf(way.z) < 0.75:
			continue
		all.append([dice.randi_range(0, 3), Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.6, 1.1)), green.position + way * (reach + 0.8) + Vector3.UP * 0.75)])
	var grown: Array = _paint.up_the_walls(deck, 3, deck._road.size() - 4, 80, 4, dice)
	for kind in 4:
		for place: Transform3D in grown[kind]:
			all.append([kind, place])
	_plant(all)
	var tufts := [[], [], []]
	for i in 26:
		var s := dice.randi_range(4, deck._road.size() - 14)
		var side := 1 if i % 2 else -1
		var wall: Array = deck._side(s, side)
		if wall.size() == 10 or wall.size() == 11:
			tufts[i % 3].append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * dice.randf_range(0.8, 1.25)), wall[-1][0] + deck._right(s) * side * 0.75 + Vector3.DOWN * 0.3))
	for shade in 3:
		var there: Array[Transform3D] = []
		there.assign(tufts[shade])
		_tufts(there, GLOWS[[0, 2, 4][shade]])


func _tufts(there: Array[Transform3D], color: Color) -> void:
	var mesh: Mesh = _paint.model("anemone")
	if mesh == null:
		return
	mesh = mesh.duplicate()
	mesh.surface_set_material(1, _paint.look("lit", color, true))
	_paint.many(self, mesh, there, null, false)


# --- What moves -------------------------------------------------------------------

func _dress_jellies() -> void:
	_jellies = _gadget("jellies")
	if _jellies == null:
		return
	for i in _jellies._jellies.size():
		var jelly: Node3D = _jellies._jellies[i]
		_paint.hide(jelly)
		var shown: MeshInstance3D = _paint.put(jelly.bell, "jelly")
		var parts := []
		if shown:
			var wide := float(_jellies._lines[i][5])
			shown.scale = Vector3.ONE * wide
			shown.rotation.y = i * 1.3
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for code: String in [BELL, STRANDS]:
				var paint := _jelly_paint(code, PINK)
				shown.set_surface_override_material(parts.size(), paint)
				parts.append(paint)
		_parts.append(parts)
	for i in _jellies._vents.size():
		var vent: Array = _jellies._vents[i]
		var body: Node3D = _jellies._smoke[i].get_parent()
		# Its two glowing holes stay: they warn you.
		for each in body.get_children():
			if each is MeshInstance3D and each.material_override != _jellies._mouths[i]:
				each.visible = false
		_paint.put(body, "vent", Vector3.ZERO, i * 1.7)
		_jellies._smoke[i].material_override = _paint.look("plain", Color("8d82c8"))
		var plume: Array[Transform3D] = [Transform3D(Basis.IDENTITY.scaled(Vector3(4.6, 13, 4.6)), Vector3(0, 5.9, 0))]
		var puff: MultiMeshInstance3D = _paint.many(body, _paint.model("plume"), plume, _paint.special(PLUME), false)
		if puff:
			puff.custom_aabb = AABB(Vector3(-6, 5, -6), Vector3(16, 16, 12))


func _dress_gadgets() -> void:
	for id: String in ["clam-1", "clam-2", "clam-3"]:
		var clam := _gadget(id)
		if clam:
			_paint.hide(clam)
			_paint.put(clam, "clam")
			_paint.put(clam._lid, "clam-lid")
	var lift := _gadget("lift")
	if lift == null:
		return
	for each in lift.get_children():
		if each is CPUParticles3D:
			each.material_override = _paint.special(_course.gadget("reef_look.gd").BUBBLE)
			each.mesh = Build.sphere_mesh(1.0, 14)
			each.amount = 260
			each.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			each.emission_sphere_radius = 2.2
			each.scale_amount_max = 0.34
		elif each is MeshInstance3D:
			each.material_override = _paint.special(COLUMN)
	_paint.put(lift, "nozzles")
	Build.mesh(lift, Build.cylinder_mesh(1.7, 0.06), Vector3.UP * 0.05, _paint.look("glow", Color("48dff0")))
