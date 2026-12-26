extends Node3D
## The finished look of the shipwreck: rotten planks, a coral reef on both sides of the
## crack, and an octopus who has done this a thousand times. It only changes how things
## look, never how they play, and nothing it adds can be hit. For the plain blocks, set
## `"on": false` on this piece.
##
## It knows the pieces of the course by their ids. The models come from tools/models/wreck.py,
## the paint from sea_paint.gd, and the reef from sea_bed.gd.

## An arm: a tube bent along nine joints. In each corner x is how far round it, and y how
## far along.
const ARM := """
shader_type spatial;
uniform vec3 joints[9];
uniform float thick = 0.62;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 at;
varying float under;
vec3 spot(float t) {
	float k = clamp(t, 0.0, 0.9999) * 8.0;
	int i = int(k);
	float f = k - float(i);
	vec3 a = joints[max(i - 1, 0)];
	vec3 b = joints[i];
	vec3 c = joints[i + 1];
	vec3 d = joints[min(i + 2, 8)];
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}
void vertex() {
	at = VERTEX.xy;
	vec3 middle = spot(at.y);
	vec3 way = normalize(spot(min(at.y + 0.02, 1.0)) - spot(max(at.y - 0.02, 0.0)));
	vec3 side = normalize(cross(way, vec3(0.02, 1.0, 0.05)));
	vec3 up = cross(side, way);
	float round_ = at.x * TAU;
	NORMAL = side * cos(round_) + up * sin(round_);
	under = -sin(round_);
	float wide = (thick * pow(1.0 - at.y, 0.8) + 0.085) * (1.0 - smoothstep(0.96, 1.0, at.y) * 0.7);
	VERTEX = middle + NORMAL * wide;
}
void fragment() {
	vec3 color = mix(vec3(0.88, 0.34, 0.24), vec3(0.94, 0.52, 0.34), texture(sea, vec2(at.x * 1.5, at.y * 2.0)).g);
	float spot_ = smoothstep(0.60, 0.76, texture(sea, vec2(at.x * 2.0, at.y * 6.0)).g);
	color = mix(color, color * vec3(0.72, 0.42, 0.55), spot_ * 0.7);
	// Two rows of suckers on the underside.
	float belly = smoothstep(0.45, 0.62, under);
	color = mix(color, vec3(0.97, 0.78, 0.62), belly * 0.75);
	vec2 cup = vec2((abs(at.x - 0.75) - 0.045) * 5.0, (fract(at.y * 34.0) - 0.5) * 0.62);
	float ring = length(cup);
	color = mix(color, vec3(1.0, 0.90, 0.78), smoothstep(0.24, 0.20, ring));
	color = mix(color, vec3(0.72, 0.40, 0.34), smoothstep(0.12, 0.08, ring));
	ALBEDO = color;
	ROUGHNESS = 0.32;
	SPECULAR = 0.4;
	EMISSION = vec3(0.6, 0.85, 0.95) * 0.16 * pow(1.0 - max(0.0, dot(NORMAL, VIEW)), 3.0);
}
"""
const HAZE := Color("0f5f8a")
const ABOVE := Color("4fb4cc")
## The crack in the sea bed, at the middle of the course.
const NEAR_EDGE := -94.5
const FAR_EDGE := -117.0

var _course: Course
var _settings := {}
var _paint: RefCounted
var _bed: RefCounted
var _octopus: Node
var _cannon: Node
var _carriage: Node3D
var _arms: Array[ShaderMaterial] = []
var _turtle: Array[Node3D] = []
var _shark: Array[Node3D] = []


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
	if _gadget("deck") == null or not _paint.start(_course, "wreck"):
		return
	var wet := _gadget("underwater")
	if wet:
		_paint.ripples = wet.leave_to_fog(0.2)
	_bed = _course.gadget("sea_bed.gd").new()
	_bed.start(self, _paint, _course.gadget("reef_look.gd"), 5)
	_grow_reef()
	_dress_ship()
	_dress_gadgets()
	_dress_octopus()
	set_process(true)


func _gadget(id: String) -> Node:
	var piece: Piece = _course.pieces.get(id)
	return piece.get_child(0) if piece and piece.get_child_count() else null


func _process(_delta: float) -> void:
	var time := _course.clock
	if is_instance_valid(_octopus):
		for i in 2:
			var joints := PackedVector3Array()
			for part: Node3D in _octopus._arms[i]:
				joints.append(part.position)
			_arms[i].set_shader_parameter("joints", joints)
	if _carriage and is_instance_valid(_cannon):
		var way: Vector3 = _cannon._barrel.basis.z
		_carriage.rotation.y = atan2(way.x, way.z)
	if _turtle:
		var turn := time * 0.06
		var out := Vector3(cos(turn), 0, sin(turn))
		_turtle[0].position = Vector3(-6, 17.0 + sin(time * 0.23) * 1.5, -105) + out * 24.0
		_turtle[0].basis = Basis.looking_at(Vector3(-out.z, cos(time * 0.23) * 0.1, out.x), Vector3.UP).scaled(Vector3.ONE * 1.5)
		for i in 2:
			_turtle[i + 1].rotation.z = (1.0 if i else -1.0) * (0.35 + 0.45 * sin(time * 1.7))
	if _shark:
		# Up and down the crack, under the mast.
		var turn := time * 0.13
		var at := Vector3(-19.0 + 36.0 * sin(turn), -5.5 + sin(time * 0.31), -106.0 + 6.0 * cos(turn))
		var ahead := Vector3(36.0 * cos(turn), 0, -6.0 * sin(turn)).normalized()
		_shark[0].transform = Transform3D(Basis.looking_at(ahead, Vector3.UP).scaled(Vector3.ONE * 1.3), at)
		_shark[1].rotation.y = sin(time * 2.6) * 0.35


# --- Round the wreck ------------------------------------------------------------

func _edge(x: float, off: float) -> float:
	return 2.2 * sin(x * 0.07 + off) + 1.1 * sin(x * 0.23 + off * 3.0)


func _ground(x: float, z: float) -> float:
	var sand := -3.6 + 0.55 * sin(x * 0.071 + 1.3) * cos(z * 0.063) + 0.25 * sin(x * 0.17 + z * 0.13)
	var into := minf(NEAR_EDGE + _edge(x, 0.0) - z, z - FAR_EDGE - _edge(x, 2.0))
	return sand - 34.0 * smoothstep(-0.8, 3.0, into)


func _room(x: float, z: float) -> float:
	var near := INF
	var road: Array = _gadget("deck")._road
	for i in range(0, road.size(), 4):
		near = minf(near, Vector2(road[i][0] - x, road[i][2] - z).length() - 5.0)
	near = minf(near, Vector2(27.0 - x, -143.5 - z).length() - 10.0)
	# Nothing on the edge of the crack, or in it.
	if z < NEAR_EDGE + 5.0 and z > FAR_EDGE - 5.0:
		return -1.0
	return near


func _grow_reef() -> void:
	for id: String in _course.pieces:
		for start: String in ["rock-", "coral-", "weed-", "sand-", "deep"]:
			if id.begins_with(start):
				_course.pieces[id].visible = false
	_bed.ground = _ground
	_bed.room = _room
	_bed.middle = Vector3(-6, 0, -76)
	_bed.light(HAZE, ABOVE)
	_bed.shadows(65.0)
	_bed.shafts(16, 85.0, 6.0)
	# Close together where it drops away.
	var zs := PackedFloat32Array()
	var z := -400.0
	while z < 260.0:
		zs.append(z)
		z += 0.7 if (z > -124.0 and z < -109.0) or (z > -101.0 and z < -88.0) else 4.0 if absf(z + 80.0) < 100.0 else 16.0
	_bed.bed(_bed.steps(-6.0, 2.6, 60.0, 300.0), zs)
	_bed.heads(90, Vector2(75, 100), 1.05)
	for kind in 6:
		_bed.sprinkle("coral-%d" % kind, 22, Vector2(70, 95), 1.5, 0.8, 1.7)
	for kind in 3:
		_bed.sprinkle("rock-%d" % kind, 16, Vector2(70, 95), 1.5, 0.4, 1.5)
		_bed.sprinkle("kelp-%d" % kind, 26, Vector2(75, 95), 6.0, 0.8, 1.3)
	_bed.school(0, 40, Vector3(-4, 6.5, -101), Vector2(7, 4), 0.2)
	_bed.school(3, 60, Vector3(-32, 15, -92), Vector2(11, 6), -0.16, 0.9)
	_bed.school(4, 12, Vector3(-9, 10.5, -62), Vector2(4, 5), 0.2)
	_bed.school(1, 10, Vector3(-31, 9, -52), Vector2(3.5, 5), -0.2, 0.9)
	_bed.school(2, 24, Vector3(12, 7, -128), Vector2(7, 4), 0.18, 0.85)
	_bed.school(0, 26, Vector3(34, 6, -156), Vector2(7, 5), -0.18)
	_bed.school(3, 40, Vector3(8, 9, -30), Vector2(8, 6), 0.15, 0.9)
	for at: Vector3 in [Vector3(-21.8, 2, -60), Vector3(-8, -18, -106), Vector3(-34, -18, -106), Vector3(13, -3, -152), Vector3(9, -3, -20)]:
		_bed.bubbles(self, at, 24, 0.2, 9.0)
	_turtle = _bed.animal("turtle")
	_shark = _bed.animal("shark")


# --- The ship -------------------------------------------------------------------

func _dress_ship() -> void:
	var deck := _gadget("deck")
	for stretch: Array in [[0, 48, "fairway"], [48, 152, "hull"], [152, deck._road.size() - 1, "fairway"]]:
		Build.mesh(self, _paint.skin_deck(deck, stretch[0], stretch[1]), Vector3.ZERO, _paint.look(stretch[2], Color("bd8450")))
	_paint.put(self, "hull")
	_paint.put(self, "mast")
	for id: String in _course.pieces:
		for start: String in ["post-", "yard", "hold", "edge-", "rotten", "shelf-"]:
			if id.begins_with(start):
				_paint.paint(_course.pieces[id], _paint.look("oldwood", Color("96683f") if start != "rotten" else Color("4a3522")))
	# The blocks beside the pots are crates, with a frame round every side.
	for id: String in ["shelf-a", "shelf-b"]:
		if _course.pieces.has(id):
			_crate(_course.pieces[id])
	if _course.pieces.has("green"):
		for each: CSGBox3D in _course.pieces["green"].find_children("*", "CSGBox3D", true, false):
			each.material = _paint.look("turf")
	# Lanterns: on the frame the anchor hangs from, and along the wall.
	for at: Vector3 in [Vector3(-25.4, 18.6, -73.5), Vector3(-14.6, 18.6, -73.5)]:
		_lantern(at, 4.0)
	for spot: Array in [[56, -1], [64, 1], [128, -1], [136, 1], [164, -1], [178, 1]]:
		var wall: Array = deck._side(spot[0], spot[1])
		var top: Vector3 = wall[-1][0] - wall[-1][1] * 0.45
		_lantern(top + Vector3.UP * 1.3, 1.5)
	# Coral has moved in along the tops of the walls.
	var dice := RandomNumberGenerator.new()
	dice.seed = 6
	var places := [[], [], [], [], [], []]
	for i in 46:
		var wall: Array = deck._side(dice.randi_range(14, 186), 1 if i % 2 else -1)
		if wall.size() > 9:
			var foot: Vector3 = wall[-1][0] - wall[-1][1] * 0.42 + Vector3.DOWN * 0.12
			places[dice.randi_range(0, 5)].append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * dice.randf_range(0.45, 0.95)), foot))
	# And all over their insides.
	var grown: Array = _paint.up_the_walls(deck, 40, 186, 70, 4, dice)
	for kind in 4:
		places[kind].append_array(grown[kind])
	for kind in 6:
		var there: Array[Transform3D] = []
		there.assign(places[kind])
		_paint.many(self, _paint.model("coral-%d" % kind, Color.WHITE, "reef"), there, null, false)


func _crate(piece: Piece) -> void:
	var size: Vector3 = piece.size(Vector3.ONE)
	var beams: Array[Transform3D] = []
	for axis in 3:
		var one := (axis + 1) % 3
		var two := (axis + 2) % 3
		for k in 4:
			var at := Vector3.ZERO
			at[one] = (size[one] / 2.0 - 0.07) * (1 if k & 1 else -1)
			at[two] = (size[two] / 2.0 - 0.07) * (1 if k & 2 else -1)
			var long := Vector3.ONE * 0.2
			long[axis] = size[axis] + 0.06
			beams.append(Transform3D(Basis.IDENTITY.scaled(long), at))
	for side: float in [-1.0, 1.0]:
		var flat := Vector2(size.x - 0.2, size.y - 0.2)
		beams.append(Transform3D(Basis(Vector3.BACK, atan2(flat.y, flat.x)) * Basis.IDENTITY.scaled(Vector3(flat.length() - 0.1, 0.17, 0.08)), Vector3(0, 0, side * size.z / 2.0)))
	_paint.many(piece, Build.box_mesh(Vector3.ONE), beams, _paint.look("oldwood", Color("6e4a2c")), false)


func _lantern(at: Vector3, chain: float) -> void:
	var line := Build.mesh(self, Build.cylinder_mesh(0.025, chain), at + Vector3.DOWN * chain / 2.0, _paint.look("iron", Color("5d666c")))
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.put(self, "lantern", at + Vector3.DOWN * chain)


func _dress_gadgets() -> void:
	var anchor := _gadget("anchor")
	if anchor:
		_paint.hide(anchor)
		_paint.put(anchor, "anchor")
	var capstan := _gadget("capstan")
	if capstan:
		_paint.hide(capstan)
		_paint.put(capstan, "capstan")
	_cannon = _gadget("cannon")
	if _cannon:
		_paint.hide(_cannon)
		_paint.put(_cannon._barrel, "cannon")
		_carriage = _paint.put(_cannon, "carriage")
	for id: String in ["powder-1", "powder-2"]:
		var barrel := _gadget(id)
		if barrel:
			_paint.hide(barrel)
			var shown: MeshInstance3D = _paint.put(barrel, "barrel")
			if shown:
				shown.scale = Vector3.ONE * barrel.SIZE


# --- The octopus ----------------------------------------------------------------

func _dress_octopus() -> void:
	_octopus = _gadget("octopus")
	if _octopus == null:
		return
	_paint.hide(_octopus)
	for pot: Node3D in _octopus._pots:
		_paint.put(pot, "pot")
	_octopus._pearl.mesh = Build.sphere_mesh(0.42, 20)
	_octopus._pearl.material_override = Build.material(Color("fff4e6"), 0.45)
	_paint.put(_octopus._head, "octopus")
	for i in 2:
		var eye: Node3D = _octopus._eyes[i]
		eye.position = Vector3((-1.0 if i == 0 else 1.0) * 1.27, 2.66, 1.95)
		var ball := Build.mesh(eye, Build.sphere_mesh(1.0, 20), Vector3.ZERO, _paint.look("gloss", Color("fff6d8")))
		ball.scale = Vector3(0.76, 0.78, 0.66)
		var pupil := Build.mesh(eye, Build.sphere_mesh(1.0, 14), Vector3(0, -0.03, 0.56), _paint.look("gloss", Color("0b0f13")))
		pupil.scale = Vector3(0.33, 0.17, 0.16)
	for i in 2:
		_arms.append(_arm([]))
	# Six to sit on, which curl up at the ends.
	var sits: Vector3 = _octopus._sits
	for i in 6:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5) / 6.0)
		var side := way.cross(Vector3.UP) * (1.0 if i % 2 else -1.0)
		var long := 3.6 if way.x > 0.3 else 5.6
		var line := []
		for k in 9:
			var part := k / 8.0
			var bend := part * part * 2.4
			line.append(sits + way * (0.9 + long * sin(minf(bend * 0.62 + part * 0.5, 1.9)) / 1.0 * part) + side * (1.9 * part * part)
				+ Vector3.UP * (1.5 * (1.0 - part) ** 2 + 0.35 + 0.25 * sin(part * 9.0 + i) + 1.1 * maxf(0.0, part - 0.75) * 4.0 * (0.5 + 0.5 * sin(i * 2.0))))
		_arm(line)
	_octopus._head.position.y = sits.y
	_paint.put(_octopus, "chest", sits + Vector3(-0.5, -2.1, 7.4), 0.4)


func _arm(joints: Array) -> ShaderMaterial:
	var look: ShaderMaterial = _paint.special(ARM)
	if joints:
		look.set_shader_parameter("joints", PackedVector3Array(joints))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := 54
	var round := 14
	for i in long + 1:
		for k in round + 1:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(float(k) / round, float(i) / long, 0))
	for i in long:
		for k in round:
			var a := i * (round + 1) + k
			for corner: int in [a, a + 1, a + round + 1, a + 1, a + round + 2, a + round + 1]:
				tool.add_index(corner)
	var shown := Build.mesh(_octopus, tool.commit(), Vector3.ZERO, look)
	shown.custom_aabb = AABB(Vector3(-20, -4, -14), Vector3(34, 18, 28))
	return look
