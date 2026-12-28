extends Node3D
## Dresses the lava dungeons up as a dragon's graveyard: the dragon, the giant
## bones, the castle's trimmings, grass, embers and smoke. None of it can be hit.
## ps1_look.gd gives it all its textures, so the two belong together.
##
## Most of it finds its place from the ids of the pieces it dresses. The rest is
## in PLACES, and anything there can be given on the piece instead.

const STONE := Color("7d7594")
const WOOD := Color("8f7a60")
const IRON := Color("4a4658")
const GOLD := Color("ffc93a")
const LIT := Color("ffc24a")
const FLAG_RED := Color("d8353a")
const BANNER := Color("6a35b8")

## Where things go in the open dungeon. `turn` is always the way something faces.
const PLACES := {
	"skull": [40, 30, -164], "skull_turn": [10, -24, 0],
	# x, z and turn of small heaps. The ball goes through them, so keep them off the course.
	"bones": [],
	"dragon": [-15, 9.4, -105], "dragon_model": "graveyard-dragon.glb",
	# x, y, z and turn, on the face of a wall.
	"banners": [[-73.5, 25, -130.2, 0], [-66.5, 25, -130.2, 0], [-59.5, 25, -130.2, 0], [-19.6, 25, -130.2, 0]],
	"torches": [[-47.2, 20, -127.8, 20], [-28.8, 20, -127.8, -20],
		[-82.2, 20, -145, 90], [2.2, 20, -145, -90], [-82.2, 20, -160, 90], [2.2, 20, -160, -90], [-82.2, 20, -175, 90], [2.2, 20, -175, -90],
		[-58, 20, -188.2, 0], [-48, 20, -188.2, 0], [-25, 20, -188.2, 0], [-14, 20, -188.2, 0]],
	# x, y, z, turn and width.
	"portcullis": [-38, 25, -132, 0, 14],
	"smoke": [-150, 118, -400],
	"embers": [-15, 1, -80], "embers_size": [70, 1, 95],
}

const SWIRL := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 place;
void vertex() { place = VERTEX; }
void fragment() {
	vec2 p = floor(place.xz * 7.0) / 7.0;
	float far = length(p);
	float arm = fract(atan(p.x, p.y) / 6.2832 * 3.0 + far * 0.45 - TIME * 0.7);
	ALBEDO = arm < 0.35 ? vec3(1.0, 0.75, 0.95) : (arm < 0.65 ? vec3(0.85, 0.3, 0.85) : vec3(0.35, 0.08, 0.55));
}
"""

## Streaks of dust going round and up, with holes cut in them pixel by pixel instead
## of being see-through, as old consoles did.
const WIND := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float speed = 1.0;
uniform float thick = 0.5;
uniform vec4 pale : source_color = vec4(1.0);
float hash1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Noise that joins up with itself after `round_` cells sideways.
float noise(vec2 p, float round_) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(c.x, round_);
	float x1 = mod(c.x + 1.0, round_);
	return mix(mix(hash1(vec2(x0, c.y)), hash1(vec2(x1, c.y)), f.x),
		mix(hash1(vec2(x0, c.y + 1.0)), hash1(vec2(x1, c.y + 1.0)), f.x), f.y);
}
void vertex() {
	// It leans about, more towards the top.
	VERTEX.x += sin(TIME * 1.3 + UV.y * 5.0) * 0.5 * UV.y;
	VERTEX.z += cos(TIME * 1.1 + UV.y * 4.0) * 0.5 * UV.y;
}
void fragment() {
	vec2 at = vec2(floor(UV.x * 96.0) / 96.0, floor(UV.y * 110.0) / 110.0);
	float turn = at.x + at.y * 1.6 + TIME * speed * 0.8;
	float streak = noise(vec2(turn * 6.0, at.y * 26.0 - TIME * 1.5), 6.0);
	float wisp = noise(vec2(turn * 18.0, at.y * 60.0 - TIME * 3.0), 18.0);
	float dust = streak * 0.72 + wisp * 0.28;
	// Thin out towards the top and bottom edges.
	dust -= 0.35 * smoothstep(0.75, 1.0, at.y);
	ivec2 p = ivec2(FRAGCOORD.xy);
	float dither = float(((p.x & 1) * 2 + (p.y & 1) * 3) & 3) / 4.0;
	if (dust < 1.0 - thick + (dither - 0.4) * 0.16) { discard; }
	float bright = floor((dust - 0.4) * 8.0) / 8.0;
	ALBEDO = mix(vec3(0.5, 0.3, 0.36), pale.rgb, clamp(0.35 + at.y * 0.5 + bright, 0.0, 1.0));
}
"""

var _course: Course
var _data := {}
var _boxes := {}
var _smoke: Array[Node3D] = []
var _flames: Array[Node3D] = []
var _smoke_at := Vector3.ZERO
var _time := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_data = piece.data


func _ready() -> void:
	# Everything else has to be there first, because this looks at where it all is.
	_dress.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	for i in _smoke.size():
		var up := fmod(_time * 0.02 + float(i) / _smoke.size(), 1.0)
		_smoke[i].position = _smoke_at + Vector3(up * 50.0 + sin(i * 2.4) * 9.0, up * 95.0, cos(i * 1.7) * 9.0)
		_smoke[i].scale = Vector3.ONE * (0.5 + 1.5 * up) * minf(1.0, (1.0 - up) * 5.0)
	for i in _flames.size():
		_flames[i].scale.y = 1.0 + 0.3 * sin(floor(_time * 10.0) * 2.1 + i * 1.3)


func _dress() -> void:
	if not is_inside_tree():
		return
	_smoke_at = _spot(_place("smoke"))
	_bones()
	_ribs()
	_road_skulls()
	_face()
	_dragon()
	_sleeper()
	_teeth()
	_castle()
	_gates()
	_cyclone()
	_portals()
	_flock()
	_grass()
	_embers()
	for i in 9:
		var puff := _mesh(self, Build.sphere_mesh(17.0, 7), Vector3.ZERO, Color("c0708c"), "plain")
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_smoke.append(puff)
	_finish_boxes()


## The piece's node, or nothing if it has been taken out of the course.
func _find(id: String) -> Piece:
	return _course.pieces.get(id)


func _place(what: String) -> Variant:
	return _data.get(what, PLACES[what])


func _spot(from: Array) -> Vector3:
	return Vector3(from[0], from[1], from[2])


func _mesh(parent: Node, shape: Mesh, at: Vector3, color: Color, kind: String) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = shape
	made.position = at
	made.material_override = Build.material(color)
	made.set_meta("ps1", kind)
	parent.add_child(made)
	return made


## Boxes that never move are drawn together, one lot for every colour and texture.
func _box(at: Transform3D, size: Vector3, color: Color, kind: String) -> void:
	var key := [color, kind]
	if not _boxes.has(key):
		_boxes[key] = []
	_boxes[key].append(at * Transform3D(Basis.from_scale(size), Vector3.ZERO))


func _finish_boxes() -> void:
	for key: Array in _boxes:
		_many(Build.box_mesh(Vector3.ONE), _boxes[key], key[0], key[1])


func _many(shape: Mesh, places: Array, color: Color, kind: String) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = shape
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
	var made := MultiMeshInstance3D.new()
	made.multimesh = many
	made.material_override = Build.material(color)
	made.set_meta("ps1", kind)
	add_child(made)
	return made


## Something made in Blender, from the models folder next to the course.
func _model(parent: Node, file: String, kind: String) -> MeshInstance3D:
	var path := _course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		_course.problem.emit("The model %s doesn't work" % file)
		return null
	var scene := document.generate_scene(state)
	var shape: Mesh = null
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		shape = each.mesh
	scene.free()
	return _mesh(parent, shape, Vector3.ZERO, Color.WHITE, kind) if shape else null


## Leaves a piece in place for the ball, and stops drawing it.
func _hide(id: String) -> void:
	var piece := _find(id)
	if piece:
		for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			each.visible = false


func _bones() -> void:
	for i in range(1, 13):
		var old := _find("bone-spine-%d" % i)
		if old == null:
			continue
		var joint := _model(self, "graveyard-vertebra.glb", "painted")
		if joint:
			_hide(old.id)
			joint.position = old.position + _neck(i)
			joint.rotation_degrees.y = maxf(0.0, i - 8.0) * 8.0
			joint.scale = Vector3(1.15, 1.15, 1.3)
	var skull := _model(self, "graveyard-skull.glb", "painted")
	if skull:
		for id in ["bone-skull", "bone-snout", "bone-eye--1", "bone-eye-1", "bone-horn--1", "bone-horn-1"]:
			_hide(id)
		# Turned round to look back along the course.
		skull.position = _spot(_place("skull"))
		skull.rotation_degrees = _spot(_place("skull_turn"))
		skull.scale = Vector3.ONE * 1.25
		for side: float in [-1.0, 1.0]:
			_mesh(skull, Build.sphere_mesh(1.3, 8), Vector3(side * 6.0, 2.0, 12.6), Color("ff9a2a"), "glow")
	for spot: Array in _place("bones"):
		var heap := _model(self, "graveyard-bones.glb", "painted")
		var under := _under(spot[0], spot[1])
		if heap and under > 0.0:
			heap.position = Vector3(spot[0], under - 0.1, spot[1])
			heap.rotation_degrees.y = spot[2]


## The ribs that stand in the road: a solid post each, and a part above it that leans.
func _ribs() -> void:
	for post: Piece in _course.pieces.values():
		var above := _find(post.id + "-top")
		if not post.id.begins_with("rib-") or above == null:
			continue
		var rib := _model(self, "graveyard-rib.glb", "painted")
		if rib:
			_hide(post.id)
			_hide(above.id)
			rib.position = post.position
			rib.rotation_degrees.y = 0.0 if above.position.z > post.position.z else 180.0


## Skulls to go round. Their solid parts are a ball and a box for the snout.
func _road_skulls() -> void:
	for ball: Piece in _course.pieces.values():
		var snout := _find(ball.id + "-snout")
		if not ball.id.begins_with("skull-") or snout == null:
			continue
		var skull := _model(self, "graveyard-road-skull.glb", "painted")
		if skull:
			for part in ["", "-snout", "-eye-l", "-eye-r", "-horn-l", "-horn-r"]:
				_hide(ball.id + part)
			skull.position = ball.position
			skull.rotation_degrees.y = snout.rotation_degrees.y
			skull.scale = Vector3.ONE * ball.number("radius", 2.0)


## The great skull that the road bends round.
func _face() -> void:
	var block := _find("great-skull")
	if block == null:
		return
	var face := _model(self, "graveyard-face.glb", "painted")
	if face == null:
		return
	for piece: Piece in _course.pieces.values():
		if piece.id.begins_with("great-skull"):
			_hide(piece.id)
	face.position = block.position
	for side: float in [-1.0, 1.0]:
		_mesh(face, Build.sphere_mesh(0.85, 7), Vector3(side * 5.0, 6.2, 2.7), Color("ff9a2a"), "glow")


## The second dragon is asleep in the lava, and its tail sweeps the road as it dreams.
func _sleeper() -> void:
	var piece := _find("tail")
	var rump := _find("tail-rump")
	if piece == null or rump == null or piece.get_child_count() == 0:
		return
	var body := _model(self, "graveyard-sleeper.glb", "scales")
	if body:
		_hide(rump.id)
		# dragon_ride.gd looks for these by name, to wake it up.
		body.name = "Sleeper"
		body.position = Vector3(rump.position.x, piece.position.y, rump.position.z)
		var head := _model(body, "graveyard-dragon-asleep-head.glb", "painted")
		if head:
			head.name = "SleeperHead"
			head.position = Vector3(-9.6, -4.3, -28.8)
			head.rotation_degrees.y = -62.0
	var moving := piece.get_child(0)
	var plain := moving.find_children("*", "MeshInstance3D", true, false)
	if _model(moving, "graveyard-tail.glb", "scales"):
		for each: MeshInstance3D in plain:
			each.visible = false


## Real fangs in place of the cones, on every row of teeth.
func _teeth() -> void:
	for piece: Piece in _course.pieces.values():
		if piece.data.get("file") != "teeth.gd":
			continue
		for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if not each.mesh is CylinderMesh:
				continue
			var cone: CylinderMesh = each.mesh
			var fang := _model(each.get_parent(), "graveyard-fang.glb", "painted")
			if fang:
				fang.position = each.position + Vector3.DOWN * cone.height / 2.0
				fang.scale = Vector3(cone.bottom_radius * 2.0, cone.height, cone.bottom_radius * 2.0)
				each.visible = false


## The giant's neck bends in towards the castle.
func _neck(joint: int) -> Vector3:
	var past := maxf(0.0, joint - 7.0)
	return Vector3(-0.42 * past * past, 0.25 * past * past, 0)


func _under(x: float, z: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -10, z), Build.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return -100.0 if hit.is_empty() else (hit.position as Vector3).y


func _dragon() -> void:
	var body := _model(self, _place("dragon_model"), "scales")
	if body:
		for id in ["dragon-body", "dragon-belly", "dragon-neck", "dragon-leg-l", "dragon-leg-r", "dragon-wing-l", "dragon-wing-r"]:
			_hide(id)
		body.position = _spot(_place("dragon"))
	var fire := _find("dragon-fire")
	if fire == null or fire.get_child_count() == 0:
		return
	var dragon: Hazards.Dragon = fire.get_child(0)
	var head := _model(dragon.head, "graveyard-dragon-head.glb", "painted")
	if head:
		for each in dragon.head.get_children():
			if each is MeshInstance3D and each != dragon.spark and each != head:
				each.visible = false


func _castle() -> void:
	for wall: Piece in _course.pieces.values():
		if wall.id.begins_with("castle-wall") or wall.id == "gate-top":
			_battlements(wall.position, wall.size(Vector3.ONE))
	var keep := _find("keep")
	if keep:
		var size := keep.size(Vector3.ONE)
		var top := keep.position + Vector3.UP * size.y / 2.0
		for side: float in [-1.0, 1.0]:
			_battlements(keep.position + Vector3(0, 0, side * (size.z / 2.0 - 0.9)), Vector3(size.x, size.y, 1.8))
			_battlements(keep.position + Vector3(side * (size.x / 2.0 - 0.9), 0, 0), Vector3(1.8, size.y, size.z))
		_flag(top, 7.0)
		for row in 3:
			for column in 3:
				_window(keep.position + Vector3(-5.0 + 5.0 * column, -4.0 + 6.5 * row, size.z / 2.0), 0.0)
				_window(keep.position + Vector3(size.x / 2.0, -4.0 + 6.5 * row, -6.0 + 6.0 * column), 90.0)
	for tower: Piece in _course.pieces.values():
		if not tower.id.begins_with("tower-"):
			continue
		var letter := tower.id.trim_prefix("tower-")
		var roof := _find("roof-" + letter)
		if roof == null:
			roof = _find("tower-roof-" + letter)
		if roof == null:
			continue
		var radius := tower.number("radius", 5.0)
		var top := tower.position.y + tower.number("height", 40.0) / 2.0
		_flag(Vector3(roof.position.x, roof.position.y + roof.number("height", 10.0) / 2.0 - 0.4, roof.position.z), 3.5)
		# Stone blocks holding up the roof.
		var blocks := int(radius * 3.0)
		for i in blocks:
			var turn := Basis(Vector3.UP, TAU * i / blocks)
			_box(Transform3D(turn, tower.position * Vector3(1, 0, 1) + Vector3.UP * (top - 0.9) + turn.z * (radius + 0.2)), Vector3(0.9, 1.6, 0.9), STONE, "stone")
		for i in 6:
			# The small ones by the gate are too short for windows lower down.
			if radius < 3.0 and i % 3 > 0:
				continue
			var angle := 25.0 + i * 62.0
			var high := top - 5.0 - 6.5 * (i % 3)
			_window(tower.position * Vector3(1, 0, 1) + Vector3.UP * high + Basis(Vector3.UP, deg_to_rad(angle)).z * (radius - 0.02), angle)


func _battlements(middle: Vector3, size: Vector3) -> void:
	var along_x := size.x >= size.z
	var length := maxf(size.x, size.z)
	var thick := minf(size.x, size.z)
	var way := Vector3.RIGHT if along_x else Vector3.BACK
	var across := Vector3.BACK if along_x else Vector3.RIGHT
	var top := middle + Vector3.UP * (size.y / 2.0 + 0.7)
	var count := int(length / 3.0)
	for i in count:
		var at := top + way * ((i + 0.5) / count - 0.5) * length
		for side: float in ([0.0] if thick < 2.5 else [-1.0, 1.0]):
			_box(Transform3D(Basis.IDENTITY, at + across * side * (thick / 2.0 - 0.4)),
				Vector3(1.6, 1.4, 0.8) if along_x else Vector3(0.8, 1.4, 1.6), STONE, "stone")


## `at` is on the wall, and `turn` is the way the wall faces.
func _window(at: Vector3, turn: float) -> void:
	var face := Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at)
	_box(face * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.05)), Vector3(1.3, 2.3, 0.3), LIT, "glow")
	_box(face * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.12)), Vector3(0.16, 2.3, 0.3), IRON, "plain")
	_box(face * Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0.12)), Vector3(1.3, 0.16, 0.3), IRON, "plain")
	_box(face * Transform3D(Basis.IDENTITY, Vector3(0, -1.3, 0.15)), Vector3(1.9, 0.35, 0.7), STONE, "stone")
	_box(face * Transform3D(Basis.IDENTITY, Vector3(0, 1.35, 0.15)), Vector3(1.9, 0.45, 0.6), STONE, "stone")


func _flag(at: Vector3, high: float) -> void:
	_mesh(self, Build.cylinder_mesh(0.14, high), at + Vector3.UP * high / 2.0, WOOD, "wood")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts := 4
	for i in parts:
		var a := 3.2 * i / parts
		var b := 3.2 * (i + 1) / parts
		var high_a := 0.9 * (1.0 - a / 3.4)
		var high_b := 0.9 * (1.0 - b / 3.4)
		for corner: Vector3 in [Vector3(a, high_a, 0), Vector3(b, high_b, 0), Vector3(b, -high_b, 0),
				Vector3(a, high_a, 0), Vector3(b, -high_b, 0), Vector3(a, -high_a, 0)]:
			tool.add_vertex(corner)
	tool.generate_normals()
	_mesh(self, tool.commit(), at + Vector3.UP * (high - 1.0), FLAG_RED, "cloth")


func _torch(at: Vector3, turn: float) -> void:
	var out := Basis(Vector3.UP, deg_to_rad(turn))
	_box(Transform3D(out, at + out.z * 0.35), Vector3(0.2, 0.2, 0.8), IRON, "plain")
	_box(Transform3D(out, at + out.z * 0.7 + Vector3.UP * 0.3), Vector3(0.35, 1.1, 0.35), WOOD, "wood")
	_box(Transform3D(out, at + out.z * 0.7 + Vector3.UP * 0.85), Vector3(0.55, 0.25, 0.55), IRON, "plain")
	var flame := Node3D.new()
	flame.position = at + out.z * 0.7 + Vector3.UP * 0.95
	add_child(flame)
	_mesh(flame, Build.cylinder_mesh(0.34, 1.3, 0.0), Vector3.UP * 0.65, Color("ff7a1a"), "glow")
	_mesh(flame, Build.cylinder_mesh(0.2, 0.8, 0.0), Vector3(0, 0.45, 0.12), Color("ffe26a"), "glow")
	_flames.append(flame)


func _banner(on: Transform3D) -> void:
	_box(on * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.15)), Vector3(3.0, 7.0, 0.16), BANNER, "plain")
	_box(on * Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0.25)), Vector3(3.6, 0.35, 0.4), GOLD, "plain")
	_box(on * Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 0.2, 0.22)), Vector3(1.3, 1.3, 0.16), GOLD, "plain")
	for side: float in [-1.0, 1.0]:
		_box(on * Transform3D(Basis(Vector3.BACK, side * 0.6), Vector3(side * 0.72, -3.7, 0.15)), Vector3(1.5, 1.3, 0.14), BANNER, "plain")


func _gates() -> void:
	# The castle's front: banners, torches and a portcullis that is stuck open.
	for spot: Array in _place("banners"):
		_banner(Transform3D(Basis(Vector3.UP, deg_to_rad(spot[3])), _spot(spot)))
	for spot: Array in _place("torches"):
		_torch(_spot(spot), spot[3])
	var gate: Array = _place("portcullis")
	var way := Transform3D(Basis(Vector3.UP, deg_to_rad(gate[3])), _spot(gate))
	var wide: float = gate[4]
	for i in int(wide / 2.0):
		var x := (i + 0.5) * 2.0 - int(wide / 2.0)
		_box(way * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), Vector3(0.35, 3.4, 0.35), IRON, "metal")
		_box(way * Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(x, -1.7, 0)), Vector3(0.42, 0.42, 0.42), IRON, "metal")
	_box(way * Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), Vector3(wide, 0.35, 0.3), IRON, "metal")
	# The two axe frames get caps on their pillars and iron round their beams.
	for id: String in ["axe-pillar-l", "axe-pillar-r", "ramp-pillar-l", "ramp-pillar-r"]:
		var pillar := _find(id)
		if pillar == null:
			continue
		var size := pillar.size(Vector3.ONE)
		_box(Transform3D(Basis.IDENTITY, pillar.position + Vector3.UP * (size.y / 2.0 + 0.3)), Vector3(size.x + 0.9, 0.7, size.z + 0.9), STONE, "stone")
		_box(Transform3D(Basis.IDENTITY, pillar.position + Vector3.UP * (size.y / 2.0 + 0.95)), Vector3(size.x + 0.2, 0.7, size.z + 0.2), STONE, "stone")
		if id.begins_with("axe"):
			_torch(pillar.position + Vector3(0, 1.0, size.z / 2.0), 0.0)
	for id: String in ["axe-beam", "ramp-beam"]:
		var beam := _find(id)
		if beam:
			var size := beam.size(Vector3.ONE)
			for i in 5:
				_box(Transform3D(Basis.IDENTITY, beam.position + Vector3.RIGHT * size.x * (i / 4.0 - 0.5) * 0.8), Vector3(0.45, size.y + 0.16, size.z + 0.16), IRON, "plain")
	var plinth := _find("dragon-plinth")
	if plinth:
		var size := plinth.size(Vector3.ONE)
		_box(Transform3D(Basis.IDENTITY, plinth.position + Vector3.UP * (size.y / 2.0 - 0.45)), Vector3(size.x + 0.7, 0.8, size.z + 0.7), STONE, "stone")
	var bridge := _find("drawbridge")
	if bridge and bridge.get_child_count() > 0:
		var deck := bridge.size(Vector3.ONE)
		for z: float in [0.12, 0.5, 0.88]:
			_mesh(bridge.get_child(0), Build.box_mesh(Vector3(deck.x + 0.1, deck.y * 0.96, 0.5)), Vector3(0, 0, deck.z * z), IRON, "plain")


func _cyclone() -> void:
	var piece := _find("whirlwind")
	if piece == null or piece.get_child_count() == 0:
		return
	var wind: Hazards.Whirlwind = piece.get_child(0)
	for each in wind.swirl.get_children():
		if each is MeshInstance3D:
			each.queue_free()
	_funnel(wind, piece.number("radius", 3.5))
	# It has picked a few things up on its way.
	for i in 16:
		var up := (i + 0.5) / 16.0
		var out := Vector3(1.8 + up * piece.number("radius", 3.5) * 1.5, 0, 0).rotated(Vector3.UP, i * 2.3)
		var bit := _mesh(wind.swirl, Build.box_mesh(Vector3(0.3, 0.3, 1.2) if i % 3 else Vector3(0.7, 0.7, 0.7)),
			out + Vector3.UP * up * wind.height, [Color("e8dcc6"), WOOD, Color("4f9a45")][i % 3], ["bone", "wood", "plain"][i % 3])
		bit.rotation = Vector3(i * 1.3, i * 0.7, i)
	var sheep := Node3D.new()
	sheep.position = Vector3(5.0, wind.height * 0.7, 0)
	sheep.rotation_degrees = Vector3(30, 20, 60)
	wind.swirl.add_child(sheep)
	_sheep(sheep, true)


## The wind itself: one funnel inside another, and dust kicked up where it touches down.
func _funnel(wind: Node3D, radius: float) -> void:
	var height: float = wind.get("height")
	var shader := Shader.new()
	shader.code = WIND
	for each: Array in [[0.62, 1.0, 1.5, 0.55, "f0d6d8"], [1.0, 1.04, 1.0, 0.4, "c99aa8"], [1.3, 0.16, 0.7, 0.55, "a87a72"]]:
		var look := ShaderMaterial.new()
		look.shader = shader
		look.set_shader_parameter("speed", each[2])
		look.set_shader_parameter("thick", each[3])
		look.set_shader_parameter("pale", Color(str(each[4])))
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		var skirt: bool = each[1] < 0.5
		for row in 14:
			for side in 20:
				for corner: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
					var up := (row + corner.y) / 14.0
					var out := (1.1 + pow(up, 1.5) * radius * 1.5 + 0.9 * pow(1.0 - up, 8.0)) * float(each[0])
					if skirt:
						out = 1.4 + 2.6 * (1.0 - up) * (1.0 - up)
					var turn := (side + corner.x) / 20.0
					made.set_uv(Vector2(turn, up))
					made.add_vertex(Vector3(out, up * height * float(each[1]), 0).rotated(Vector3.UP, turn * TAU))
		var funnel := MeshInstance3D.new()
		funnel.mesh = made.commit()
		funnel.material_override = look
		funnel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		funnel.set_meta("ps1", "keep")
		wind.add_child(funnel)


func _flock() -> void:
	for piece: Piece in _course.pieces.values():
		if piece.data.get("type") == "sheep" and piece.get_child_count() > 0:
			_sheep(piece.get_child(0), false)


## Wool, ears and a face for a plain sheep, or for a whole new one.
func _sheep(on: Node3D, whole: bool) -> void:
	var wool := Color("fff4ea")
	var dark := Color("3a2f3c")
	for each: Array in [[0, 0.45, 0.2, 0.95], [0.35, 0.3, 0.9, 0.7], [-0.35, 0.3, 0.9, 0.7], [0.4, 0.4, -0.5, 0.7], [-0.4, 0.4, -0.5, 0.7], [0, 0.95, -0.85, 0.5]]:
		_mesh(on, Build.sphere_mesh(each[3], 7), Vector3(each[0], each[1], each[2]), wool, "wool")
	for side: float in [-1.0, 1.0]:
		var ear := _mesh(on, Build.box_mesh(Vector3(0.5, 0.16, 0.26)), Vector3(side * 0.6, 0.75, -1.2), dark, "plain")
		ear.rotation.z = side * -0.4
		_mesh(on, Build.box_mesh(Vector3(0.2, 0.24, 0.06)), Vector3(side * 0.22, 0.72, -1.72), Color.WHITE, "plain")
		_mesh(on, Build.box_mesh(Vector3(0.09, 0.12, 0.06)), Vector3(side * 0.18, 0.7, -1.76), Color.BLACK, "plain")
	if whole:
		_mesh(on, Build.box_mesh(Vector3(0.8, 0.8, 0.8)), Vector3(0, 0.6, -1.3), dark, "plain")
		for x: float in [-0.5, 0.5]:
			for z: float in [-0.7, 0.8]:
				_mesh(on, Build.box_mesh(Vector3(0.25, 0.7, 0.25)), Vector3(x, -0.6, z), dark, "plain")


func _portals() -> void:
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = SWIRL
	for piece: Piece in _course.pieces.values():
		if piece.data.get("type") != "portal":
			continue
		for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if each.mesh is CylinderMesh:
				each.material_override = look


## Tufts of grass, kept well off the road because the ball is tiny.
func _grass() -> void:
	var piece := _find("ground")
	if piece == null:
		return
	var file := _course.ground(str(piece.data.get("file", "")))
	if file.is_empty():
		return
	var heights: Array = file.heights
	var paint: Array = file.paint
	var step := float(file.step)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	var places := []
	for j in range(2, heights.size() - 2):
		for i in range(2, heights[j].size() - 2):
			var high: float = heights[j][i]
			if high < 3.5 or dice.randf() > 0.3:
				continue
			var clear := true
			for dj in range(-2, 3):
				for di in range(-2, 3):
					if j + dj < paint.size() and i + di < paint[j + dj].length() and paint[j + dj][i + di] != "g":
						clear = false
			var tilt := maxf(absf(heights[j][i + 1] - heights[j][i - 1]), absf(heights[j + 1][i] - heights[j - 1][i]))
			if not clear or tilt > 2.2:
				continue
			var at := piece.position + Vector3(i * step, high - 0.12, j * step)
			var size := dice.randf_range(0.6, 1.3)
			places.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(size, size * dice.randf_range(0.7, 1.3), size)), at))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade: Array in [[-0.35, 0.0, 0.7, -0.5], [0.0, 0.1, 1.0, 0.1], [0.35, -0.05, 0.75, 0.55], [0.1, 0.3, 0.6, 0.2], [-0.12, -0.3, 0.65, -0.25]]:
		tool.add_vertex(Vector3(blade[0] - 0.13, 0, blade[1]))
		tool.add_vertex(Vector3(blade[3], blade[2], blade[1] * 1.5))
		tool.add_vertex(Vector3(blade[0] + 0.13, 0, blade[1]))
	# Lit from above like the ground they stand on.
	tool.index()
	var arrays := tool.commit_to_arrays()
	var up := PackedVector3Array()
	up.resize(arrays[Mesh.ARRAY_VERTEX].size())
	up.fill(Vector3.UP)
	arrays[Mesh.ARRAY_NORMAL] = up
	var tuft := ArrayMesh.new()
	tuft.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_many(tuft, places, Color("3f9436"), "tuft").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _embers() -> void:
	var sparks := CPUParticles3D.new()
	sparks.amount = 160
	sparks.lifetime = 7.0
	sparks.preprocess = 7.0
	sparks.position = _spot(_place("embers"))
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = _spot(_place("embers_size"))
	sparks.direction = Vector3.UP
	sparks.spread = 25.0
	sparks.gravity = Vector3(0.3, 0.5, 0)
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 3.0
	sparks.scale_amount_min = 0.5
	sparks.mesh = Build.box_mesh(Vector3.ONE * 0.22)
	sparks.material_override = Build.material(Color("ffa63a"), 1.0)
	sparks.set_meta("ps1", "glow")
	add_child(sparks)
