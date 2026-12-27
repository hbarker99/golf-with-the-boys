extends Node3D
## The brass band on its stage in the square. They play along with the hole's music, on the
## beat if there is a `.beats` file beside the song: a list of seconds. When nothing is
## playing they stand and wait. A ball bounces off the lot of them, and the conductor
## has something to say about it.
## `where` is [east, north, degrees] in real metres, like the rest of the square, with its
## back up against a wall.

## Who stands where: [model, how many poses, x, z, turn]. The front is +z.
const PLAYERS := [
	["tuba", 1, -2.0, -0.95, 14], ["bass", 2, 0.1, -1.05, 0], ["euphonium", 1, 2.0, -0.95, -14],
	["cornet_1", 1, -2.35, 0.3, 38], ["cornet_2", 1, -1.15, 0.0, 18], ["trombone", 1, 1.0, -0.1, -14], ["snare", 2, 2.3, 0.35, -36],
	["conductor", 3, -0.1, 1.1, 172],
]
const HIGH := 0.42
const FOOT := [[-3.1, -1.7], [-3.1, 0.5], [-1.7, 1.7], [1.7, 1.7], [3.1, 0.5], [3.1, -1.7]]
const BEHIND := 2.5
const LINES := ["We're in the middle of something.", "From the top, then.", "That wasn't in the score.", "Mind the tuba.",
		"We don't do requests.", "Everyone's a percussionist.", "Bar forty-two. Again."]
const PAINT := """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	float brass = 1.0 - COLOR.a;
	ALBEDO = COLOR.rgb;
	METALLIC = 0.85 * brass;
	ROUGHNESS = mix(0.85, 0.28, brass);
	SPECULAR = 0.4;
}
"""

static var _shapes := {}
static var _paint: ShaderMaterial
## Song to its beats.
static var _beats := {}

var _course: Course
var _kit: GDScript
var _scale := 1.6
var _all: Array[Dictionary] = []
var _folder := ""
var _still := false
var _spoke := -99.0
var _line := 0
var _cross_with := Vector3.ZERO


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("square_kit.gd")
	var file: Dictionary = _course.ground(str(piece.data.get("shapes", "")))
	_read(_course.gadget_folder.path_join("../models/lincoln-band.glb").simplify_path())
	if file.is_empty() or _shapes.is_empty():
		return
	_folder = _course.gadget_folder.path_join("../sounds").simplify_path()
	_scale = float(file.scale)
	var where: Array = piece.data.get("where", [0, 0, 0])
	# Level with the highest ground under it, so that the stones don't come through the boards.
	var turn := Basis(Vector3.UP, deg_to_rad(float(where[2])))
	var middle: Vector3 = _kit.place(file, where[0], where[1])
	var top := -INF
	for corner: Array in FOOT:
		var out := turn * Vector3(corner[0], 0, corner[1])
		top = maxf(top, _kit.place(file, where[0] + out.x, where[1] - out.z).y)
	var stage := StaticBody3D.new()
	stage.collision_layer = Build.SOLID
	stage.transform = Transform3D(turn, Vector3(middle.x, top - 0.12 * _scale, middle.z))
	add_child(stage)
	_show(stage, "stage")
	# One solid lump with a pointed top, so that no ball ends up on the stage. It goes into
	# the wall behind, or balls get stuck in the gap.
	var points := PackedVector3Array([Vector3(0, 2.9, 0) * _scale])
	for corner: Array in FOOT:
		for up: float in [-0.6, 2.0]:
			points.append(Vector3(corner[0], up, corner[1] if corner[1] > -1.0 else -BEHIND) * _scale)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(stage, shape)
	for each: Array in PLAYERS:
		var who := Node3D.new()
		who.position = Vector3(each[2], HIGH, each[3]) * _scale
		who.rotation.y = deg_to_rad(each[4])
		stage.add_child(who)
		var poses: Array[Node3D] = []
		for i: int in each[1]:
			poses.append(_show(who, each[0] if each[1] == 1 else "%s_%d" % [each[0], i]))
			poses[i].visible = i == 0
		_all.append({"node": who, "name": each[0], "poses": poses, "turn": who.rotation.y, "seed": _all.size() * 2.4})
	_board(stage)


func _show(on: Node3D, part: String) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = _shapes.get(part)
	shown.material_override = _paint
	shown.scale = Vector3.ONE * _scale
	on.add_child(shown)
	return shown


## A sign along the front of the stage, over the bunting.
func _board(stage: Node3D) -> void:
	var at := Vector3(0, 0.13, 1.74) * _scale
	Build.mesh(stage, Build.box_mesh(Vector3(3.2, 0.36, 0.05) * _scale), at, Build.material(Color("16321f")))
	for each: Array in [["STEEP HILL BRASS BAND", 0.06, 100], ["Tuba player finally found", -0.1, 52]]:
		var words := Build.label(stage, at + Vector3(0, each[1], 0.032) * _scale, each[0], each[2])
		words.pixel_size = 0.003
		words.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		words.double_sided = false
		words.outline_size = 0
		words.modulate = Color("f0dca0")
		words.visibility_range_end = 90.0


static func _read(path: String) -> void:
	if not _shapes.is_empty():
		return
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return
	var made := document.generate_scene(state)
	for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		_shapes[str(each.name)] = each.mesh
	made.free()
	_paint = ShaderMaterial.new()
	_paint.shader = Shader.new()
	_paint.shader.code = PAINT


## Which beat it is, with how far on to the next, or -1 when nobody is playing.
func _beat() -> float:
	for band in get_tree().get_nodes_in_group("hole_music"):
		var player: AudioStreamPlayer = band.get("player")
		if player == null or not player.playing or band.get("leaving"):
			continue
		var song := str(band.call("song")) if band.has_method("song") else ""
		if not _beats.has(song):
			var path := _folder.path_join(song.get_basename() + ".beats")
			var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if song and FileAccess.file_exists(path) else null
			_beats[song] = PackedFloat32Array(found) if found is Array else PackedFloat32Array()
		var beats: PackedFloat32Array = _beats[song]
		var now := player.get_playback_position()
		if beats.size() < 2:
			return now * 112.0 / 60.0
		var next := beats.bsearch(now, false)
		if next == 0 or next >= beats.size():
			return -1.0
		return next - 1 + (now - beats[next - 1]) / maxf(0.05, beats[next] - beats[next - 1])
	# The songs aren't in every copy of the game. There they mime.
	return _course.clock * 112.0 / 60.0 if get_tree().get_nodes_in_group("hole_music").is_empty() else -1.0


func _process(_delta: float) -> void:
	if _all.is_empty():
		return
	var beat := _beat()
	var cross := _course.clock - _spoke < 2.2 and _course.clock >= _spoke
	_still = beat < 0.0
	var whole := maxi(0, floori(beat))
	for each in _all:
		var node: Node3D = each.node
		var pose := 0
		var sway := 0.0
		if not _still:
			sway = sin((beat + sin(each.seed) * 0.12) * PI) * 0.045
		match each.name:
			"bass":
				pose = whole % 2
			"snare":
				pose = floori(maxf(0.0, beat) * 2.0) % 2
				sway *= 0.6
			"conductor":
				# Down, in, out and up.
				pose = 1 if _still or cross else [1, 0, 2, 0][whole % 4]
				var turn: float = each.turn
				if cross:
					var way := (node.get_parent() as Node3D).to_local(_cross_with) - node.position
					turn = atan2(way.x, way.z)
				node.rotation.y = lerp_angle(node.rotation.y, turn, 0.18)
		node.rotation.z = sway
		node.position.y = (HIGH + 0.018 * absf(sin(beat * PI)) * float(not _still)) * _scale
		for i: int in each.poses.size():
			if each.poses[i].visible != (i == pose):
				each.poses[i].visible = i == pose


func _physics_process(_delta: float) -> void:
	if _all.is_empty() or (_course.clock - _spoke < 7.0 and _course.clock >= _spoke):
		return
	var stage := (_all[0].node as Node3D).get_parent() as Node3D
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or not ball.visible or ball.linear_velocity.length() < 2.0:
			continue
		var at := stage.to_local(ball.global_position) / _scale
		if absf(at.x) < 3.6 and absf(at.z) < 2.2 and at.y < 3.4:
			_course.announce(self, &"tut", [ball.global_position, _course.dice.randi() % LINES.size()])
			return


func tut(from: Vector3, line: int) -> void:
	_spoke = _course.clock
	_cross_with = from
	_kit.say(_all[-1].node, LINES[line], 2.35 * _scale)
