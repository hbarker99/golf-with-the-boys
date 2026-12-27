extends Node3D
## Not a gadget: the four singers of the boss hole, each some 16 m tall. boss_show.gd puts them
## up. Their heads come from models/private-boss-henry.glb, which is kept out of the repository.
## Without it they get plain heads, and everything still works.

const CAST := [
	{"name": "Alto", "line": "Came up for air.", "at": [15.6, 8.8], "size": 2.95, "words": "Abide with me, it's still my go", "job": "The Alto needs his hymn book to sing. Cross while it's down."},
	{"name": "Tenor", "line": "Has asked for the lights to be brighter.", "at": [16.0, -20.0], "size": 3.1, "words": "Nearer, my flag, to thee", "job": "The Tenor sings down the ramp at you. Go while he breathes."},
	{"name": "Bass", "line": "That's on loan.", "at": [-16.0, -20.0], "size": 3.35, "words": "Lead us not into the bunker", "job": "Mind the moon. There are no edges in the middle."},
	{"name": "Baritone", "line": "Was told this was a rehearsal.", "at": [-15.6, 8.8], "size": 3.0, "words": "O putt, all ye faithful", "job": "No edges at all. When all four sing, it carries you to the flag."}]
const MIDDLE := Vector3(0, 0, -3)
## Colours in the models are the square root of what they are in the light.
const SKIN := """
shader_type spatial;
uniform float mouth = 0.1;
uniform float face = 0.0;
uniform float glare = 0.0;
uniform float bright = 1.0;
varying vec3 here;
varying vec3 facing;
GLOWS
void vertex() {
	if (face > 0.5) {
		// The jaw drops, and what's below it goes along.
		vec3 p = VERTEX;
		float k = mix(0.42, 1.0, mouth);
		if (p.y < -0.4) {
			VERTEX.y = p.y > -1.24 ? -0.4 + (p.y + 0.4) * k : mix(-0.4 - 0.84 * k, -2.12, (-1.24 - p.y) / 0.88);
		}
		if (p.y < -0.98 && COLOR.r < 0.45) {
			VERTEX.xz *= 0.5;
		}
	}
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 own = COLOR.rgb * COLOR.rgb * bright;
	ALBEDO = own;
	EMISSION = own * boss_glow(here, normalize(facing)) + own * vec3(1.0, 0.56, 0.2) * glare;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
}
"""

static var _heads := {}

var show_: Node3D
var all: Array[Dictionary] = []
var small: Node3D
var _linen: Color = Color("f0ebdf")
var _red: Color = Color("8c0f1a")
var _flesh: Color = Color("cf9a80")


func setup(from: Node3D) -> void:
	show_ = from


func build() -> void:
	if _heads.is_empty():
		_read()
	var torso := _torso()
	var hand := _hand()
	var ball := _tinted([[_ball(0.46, 14), Transform3D.IDENTITY, _linen]])
	var bits := [_tinted([[_tube(0.44, 0.44), Transform3D.IDENTITY, _linen]]), _tinted([[_tube(0.52, 0.44), Transform3D.IDENTITY, _linen]]), _tinted([[_tube(0.2, 0.17), Transform3D.IDENTITY, _red]])]
	var leaf := [_leaf(-1.0), _leaf(1.0)]
	for i in 4:
		all.append(_make(i, torso, hand, ball, bits, leaf))
	small = Node3D.new()
	small.scale = Vector3.ONE * 2.0
	small.visible = false
	add_child(small)
	if _heads.has("tyke"):
		_put(small, _heads.tyke, _paint())
		(small.get_child(0) as MeshInstance3D).material_override.set_shader_parameter("bright", 1.6)


func _read() -> void:
	var path: String = show_.course.gadget_folder.path_join("../models/private-boss-henry.glb").simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
		var made := document.generate_scene(state)
		for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			_heads[str(each.name)] = each.mesh
		made.free()
	if _heads.has("face"):
		return
	# Somebody to stand in for them.
	var skin := Color("dba98f")
	_heads.face = _tinted([[_ball(0.86, 28), Transform3D(Basis.from_scale(Vector3(0.86, 1.15, 0.9)), Vector3(0, 0.1, 0)), skin], [_tube(0.42, 0.42), Transform3D(Basis(), Vector3(0, -1.4, 0)), skin],
		[_ball(0.2, 14), Transform3D(Basis.from_scale(Vector3(1.2, 0.7, 0.5)), Vector3(0, -0.55, 0.62)), Color("1c0808")], [_ball(0.88, 20), Transform3D(Basis.from_scale(Vector3(0.88, 0.7, 0.9)), Vector3(0, 0.62, -0.1)), Color("3b2517")]])
	for side: float in [-1.0, 1.0]:
		_heads["eye_a" if side < 0.0 else "eye_b"] = _tinted([[_ball(0.17, 14), Transform3D(Basis(), Vector3(side * 0.27, 0.12, 0.52)), Color.WHITE], [_ball(0.08, 10), Transform3D(Basis(), Vector3(side * 0.27, 0.12, 0.66)), Color("11151c")]])


func _paint() -> ShaderMaterial:
	return show_.look.paint(SKIN)


func _put(on: Node3D, shape: Mesh, look: Material, at := Vector3.ZERO) -> MeshInstance3D:
	return Build.mesh(on, shape, at, look)


static func _ball(r: float, detail: int) -> Mesh:
	return Build.sphere_mesh(r, detail)


static func _tube(low: float, high: float) -> Mesh:
	var made := Build.cylinder_mesh(low, 1.0, high)
	made.radial_segments = 18
	made.rings = 1
	return made


## Several shapes in one, each in its own colour: [the mesh, where, its colour].
static func _tinted(parts: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Array in parts:
		var arrays: Array = part[0].surface_get_arrays(0) if part[0] is Mesh else part[0]
		var at: Transform3D = part[1]
		var turn := at.basis.inverse().transposed()
		var tint: Color = part[2].srgb_to_linear()
		tint = Color(sqrt(tint.r), sqrt(tint.g), sqrt(tint.b))
		var start := points.size()
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			points.append(at * p)
			colors.append(tint)
		for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
			normals.append((turn * n).normalized())
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			indices.append(start + i)
	var all_: Array = []
	all_.resize(Mesh.ARRAY_MAX)
	all_[Mesh.ARRAY_VERTEX] = points
	all_[Mesh.ARRAY_NORMAL] = normals
	all_[Mesh.ARRAY_COLOR] = colors
	all_[Mesh.ARRAY_INDEX] = indices
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all_)
	return made


## A sheet of points, `across` by `down`, as arrays with its normals worked out.
static func _sheet(across: int, down: int, where: Callable) -> Array:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in down + 1:
		for i in across + 1:
			tool.set_smooth_group(0)
			tool.add_vertex(where.call(float(i) / across, float(j) / down))
	for j in down:
		for i in across:
			var a := j * (across + 1) + i
			var b := a + across + 1
			for k: int in [a, a + 1, b, a + 1, b + 1, b]:
				tool.add_index(k)
	tool.generate_normals()
	return tool.commit_to_arrays()


## The surplice, the red collar and two ruffs.
func _torso() -> ArrayMesh:
	var robe := [[1.62, -9.0], [1.62, -4.4], [1.56, -3.4], [1.48, -2.5], [1.3, -2.05], [0.95, -1.78], [0.5, -1.55], [0.3, -1.4]]
	var collar := [[0.72, -1.85], [0.62, -1.5], [0.56, -1.25]]
	var lathe := func(outline: Array, folds: float, deep: float) -> Array:
		return _sheet(96, outline.size() - 1, func(u: float, v: float) -> Vector3:
			var at: Array = outline[roundi(v * (outline.size() - 1))]
			var a := u * TAU
			var k: float = 1.0 + deep * sin(a * folds + at[1]) * smoothstep(1.9, 3.4, -at[1])
			return Vector3(cos(a) * at[0] * k, at[1], sin(a) * at[0] * k * 0.72))
	var ruff := _sheet(260, 5, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := lerpf(0.52, 1.14, v)
		return Vector3(cos(a) * r, -1.38 + sin(a * 26.0) * 0.13 * v + 0.05 * v, sin(a) * r * 0.92))
	var parts: Array = [[lathe.call(robe, 17.0, 0.035), Transform3D.IDENTITY, _linen], [lathe.call(collar, 1.0, 0.0), Transform3D.IDENTITY, _red],
		[ruff, Transform3D(Basis(), Vector3(0, 0.03, 0)), _linen], [ruff, Transform3D(Basis(Vector3.UP, 0.12), Vector3(0, -0.12, 0)), _linen]]
	for s: float in [-1.0, 1.0]:
		parts.append([_ball(0.42, 16), Transform3D(Basis(), Vector3(s * 1.22, -2.12, 0)), _linen])
	return _tinted(parts)


func _hand() -> ArrayMesh:
	var parts: Array = [[_ball(0.2, 14), Transform3D(Basis(), Vector3(0, 0, 0.1)), _flesh]]
	for k in 4:
		var finger := CapsuleMesh.new()
		finger.radius = 0.058
		finger.height = 0.36
		finger.radial_segments = 8
		finger.rings = 3
		parts.append([finger, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(-0.1, 0.17 - k * 0.115, 0.28)), _flesh])
	return _tinted(parts)


## Half of an open hymn book: the cover on the outside and the pages in front.
func _leaf(s: float) -> ArrayMesh:
	return _tinted([[Build.box_mesh(Vector3(0.74, 1.02, 0.05)), Transform3D(Basis(), Vector3(s * 0.37, 0, 0.02)), Color("6c0f1b")],
		[Build.box_mesh(Vector3(0.7, 0.96, 0.07)), Transform3D(Basis(), Vector3(s * 0.36, 0, -0.04)), Color("f3ead2")],
		[Build.box_mesh(Vector3(0.6, 0.03, 0.01)), Transform3D(Basis(), Vector3(s * 0.37, 0.44, 0.05)), Color("d9b04a")], [Build.box_mesh(Vector3(0.6, 0.03, 0.01)), Transform3D(Basis(), Vector3(s * 0.37, -0.44, 0.05)), Color("d9b04a")]])


func _make(i: int, torso: Mesh, hand: Mesh, ball: Mesh, bits: Array, leaf: Array) -> Dictionary:
	var plain := _paint()
	var home := Vector3(CAST[i].at[0], 0, CAST[i].at[1])
	var root := Node3D.new()
	root.scale = Vector3.ONE * CAST[i].size
	root.visible = false
	add_child(root)
	var chest := Node3D.new()
	chest.position.y = 4.15
	root.add_child(chest)
	_put(chest, torso, plain)
	var book := Node3D.new()
	chest.add_child(book)
	# Lying in the gap it has to show up in the dark, as it's the way across.
	var lit_page: ShaderMaterial = plain.duplicate()
	var arms: Array = []
	for side in 2:
		var s := side * 2.0 - 1.0
		var arm := {"s": s, "elbow": _put(chest, ball, plain), "bits": [], "hand": _put(chest, hand, plain), "leaf": _put(book, leaf[side], lit_page)}
		for bit: Mesh in bits:
			arm.bits.append(_put(chest, bit, plain))
		if s > 0.0:
			var title := Label3D.new()
			title.text = "HYMNS\n\nLoud"
			title.font_size = 64
			title.pixel_size = 0.0022
			title.outline_size = 0
			title.modulate = Color("caa24a")
			title.shaded = true
			title.position = Vector3(0.37, 0.05, 0.047)
			arm.leaf.add_child(title)
		arms.append(arm)
	var head := Node3D.new()
	chest.add_child(head)
	var face := _paint()
	face.set_shader_parameter("face", 1.0 if _heads.has("tache") else 0.0)
	_put(head, _heads.face, face)
	var stare := _paint()
	var eyes: Array = []
	for called: String in ["eye_a", "eye_b"]:
		var box: AABB = _heads[called].get_aabb()
		var middle := Vector3(box.get_center().x, box.get_center().y, box.position.z + 0.17)
		var turns := Node3D.new()
		turns.position = middle
		head.add_child(turns)
		_put(turns, _heads[called], stare, -middle)
		eyes.append(turns)
	var made := {"i": i, "home": home, "face_way": (MIDDLE - home).normalized(), "size": float(CAST[i].size), "root": root, "chest": chest, "book": book, "arms": arms, "head": head,
		"look": face, "page": lit_page, "stare": stare, "eyes": eyes, "brows": null, "tache": null,
		"amp": 0.0, "wide": 0.0, "down": 0.0, "beside": 0.0, "yaw": 0.0, "breath": 0.0, "loom": 0.0, "reach": 0.0, "shown": 0.0, "rise": 0.0}
	for called: String in ["brows", "tache"]:
		if _heads.has(called):
			made[called] = _put(head, _heads[called], plain)
	return made


func _stretch(shown: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var off := b - a
	var long := maxf(off.length(), 0.001)
	shown.transform = Transform3D(Basis(Quaternion(Vector3.UP, off / long)) * Basis.from_scale(Vector3(1, long, 1)), (a + b) / 2.0)


## Moves everyone. `bridge` is where the Alto's book lies when it's down, `watch` what they look at.
func draw(delta: float, bridge: Transform3D, watch: Vector3) -> void:
	var t: float = show_.t
	var won: float = show_.won
	var play: bool = show_.playing
	var phase: int = show_.phrase_now()
	var hush: bool = t > show_.HUSH and t < show_.CHORD
	var chord: bool = t > show_.CHORD and t < show_.TOUR - 0.6
	for g in all:
		var i: int = g.i
		var u: float = t - show_.UP[i]
		var sink := smoothstep(4.6, 7.4, won)
		g.rise = (0.0 if u < 0.0 else 1.0 if u > 6.0 else 1.0 - exp(-u * 1.9) * cos(u * 3.2)) * (1.0 - sink)
		var sings: bool = not hush and won <= 0.0 and (u > 0.1 and u < 1.9 or chord or phase >= 0 and i in show_.SINGS[phase])
		if won > 0.0 and won < 3.0:
			sings = true
		g.amp += (float(sings) - g.amp) * minf(1.0, delta * 7.0)
		var flung: bool = u > 0.3 and u < 1.7 or chord or phase == 4 or won > 0.0 and won < 3.0
		# His hands and his book would be in your way, so he keeps them up while you're beside him.
		var hands: Vector3 = to_global(g.home + g.face_way * 5.5 + Vector3.UP * 4.0)
		var lens := get_viewport().get_camera_3d()
		var beside := playing_near(hands, watch, lens.global_position if lens else watch) if play and won <= 0.0 else 0.0
		g.beside += (beside - g.beside) * minf(1.0, delta * 3.0)
		g.wide += (float(flung) - g.wide) * minf(1.0, delta * 5.0)
		if i == 0:
			g.down = show_.book_down(show_.round_time) if play and won <= 0.0 else 0.0
		g.loom += (float(play and won <= 0.0 and show_.leg_now == i) - g.loom) * minf(1.0, delta * 1.6)
		g.breath += (float(hush) - g.breath) * minf(1.0, delta * 12.0)
		g.reach = smoothstep(-2.1, -1.8, u) * (1.0 - smoothstep(0.1, 0.5, u))
		var bow := smoothstep(3.2, 4.2, won)
		var sway := sin(t * 1.6 + i * 1.7)
		var wobble := 0.5 + 0.5 * sin(t * 9.0 + i * 2.0)
		# For as long as the crash lights the place, they're already there.
		var ghost: bool = t >= show_.CRASH and t < show_.CRASH + 0.45
		var fin: float = show_.fin.on if i == 0 else 0.0
		var up: float = 1.0 if ghost else maxf(maxf(g.rise, g.reach * (0.085 + 0.015 * sin(t * 5.0))), 0.29 * fin)
		var swims := fin > 0.01 and not ghost
		var root: Node3D = g.root
		root.visible = up > 0.01
		var at: Vector3 = g.home + g.face_way * 0.7 * g.loom
		if swims:
			at = Vector3(show_.fin.x, 0, show_.fin.z)
		at.y = (up - 1.0) * g.size * 5.9
		root.position = at
		root.rotation = Vector3(0, show_.fin.turn if swims else atan2(g.face_way.x, g.face_way.z), 0)
		g.shown_up = up
		if not root.visible:
			continue
		var chest: Node3D = g.chest
		chest.rotation = Vector3(bow * 0.42 - 0.05 * g.amp + 0.16 * g.down + 0.2 * g.loom, 0, sway * 0.025)
		chest.scale = Vector3.ONE * (1.0 + 0.012 * g.amp * wobble + 0.05 * g.breath)
		var gasp: float = 0.35 + 0.55 * absf(sin(t * 13.0 + i)) if show_.gasping() else 0.0
		(g.look as ShaderMaterial).set_shader_parameter("mouth", maxf(maxf(0.06, g.amp * (0.55 + 0.45 * wobble)), maxf(gasp, g.breath * 0.4)))
		if g.brows:
			g.brows.position = Vector3(0, 0.05 * g.amp - 0.02, 0)
		if g.tache:
			g.tache.rotation.z = sin(t * 17.0) * 0.025 * g.amp
			g.tache.position.z = 0.02 * g.amp
		# In the dark their eyes are all you see.
		(g.stare as ShaderMaterial).set_shader_parameter("glare", show_.dark * float(u > 0.0 or g.reach > 0.0) * lerpf(2.4, 0.3, g.shown))
		_pose(g, bridge)
		var see: Vector3 = chest.global_transform.affine_inverse() * watch
		g.yaw += (clampf(atan2(see.x, maxf(0.3, see.z)), -0.75, 0.75) - g.yaw) * minf(1.0, delta * 4.0)
		(g.head as Node3D).rotation = Vector3(0.12 - 0.25 * g.amp, g.yaw * 0.85, sway * 0.06)
		var from_head: Vector3 = (g.head as Node3D).global_transform.affine_inverse() * watch
		for eye: Node3D in g.eyes:
			var way := (from_head - eye.position).normalized()
			eye.rotation = Vector3(clampf(-way.y, -0.3, 0.2), clampf(atan2(way.x, maxf(way.z, 0.2)), -0.5, 0.5), 0)


static func playing_near(hands: Vector3, ball: Vector3, eye: Vector3) -> float:
	return 1.0 if minf(hands.distance_to(ball), hands.distance_to(eye)) < 8.5 else 0.0


## Arms and book: reading, arms flung wide, or laying the book down.
func _pose(g: Dictionary, bridge: Transform3D) -> void:
	var t: float = show_.t
	var chest: Node3D = g.chest
	var book: Node3D = g.book
	var inside := chest.global_transform.affine_inverse()
	var wrists: Array[Vector3] = []
	for s: float in [-1.0, 1.0]:
		wrists.append(Vector3(s * 0.72, -2.92, 1.64).lerp(Vector3(s * 2.95, -1.25 + 0.12 * sin(t * 7.0 + s) + 0.5 * show_.thump, 0.7), g.wide).lerp(Vector3(s * 1.25, 1.55, 0.5), g.reach).lerp(Vector3(s * 1.7, 1.3, -0.3), g.beside))
	book.visible = g.reach <= 0.3
	(g.page as ShaderMaterial).set_shader_parameter("glare", 0.5 * float(g.down))
	var at := Vector3(0, -2.72, 1.75).lerp(wrists[1] + Vector3(0.25, 0.45, 0.25), maxf(g.wide, g.beside))
	var turn := Quaternion(Vector3.RIGHT, 0.5)
	var down: float = g.down
	if down > 0.001:
		at = at.lerp(inside * bridge.origin, down) + Vector3.UP * sin(down * PI) * 0.5
		turn = turn.slerp((inside.basis.orthonormalized() * bridge.basis).get_rotation_quaternion(), down)
		var hold := inside * (bridge.origin + Vector3(2.6, 0.5, -0.6))
		for k in 2:
			wrists[k] = wrists[k].lerp(hold + Vector3((k * 2 - 1) * 0.45, 0, 0), down)
	book.transform = Transform3D(Basis(turn).scaled(Vector3.ONE * (1.0 + 0.24 * down)), at)
	for k in 2:
		var arm: Dictionary = g.arms[k]
		var shoulder := Vector3(arm.s * 1.22, -2.12, 0)
		var wrist := wrists[k]
		var elbow := shoulder.lerp(wrist, 0.48) + Vector3(arm.s * 0.6, -0.62, 0.1) * (1.0 - 0.75 * maxf(down, g.wide * 0.6))
		arm.elbow.position = elbow
		_stretch(arm.bits[0], shoulder, elbow)
		_stretch(arm.bits[1], elbow, wrist.lerp(elbow, 0.16))
		_stretch(arm.bits[2], elbow, wrist)
		arm.hand.position = wrist
		arm.hand.scale.x = arm.s
		arm.leaf.rotation.y = -arm.s * 0.34 * (1.0 - down)


## Where a singer's breath comes from.
func mouth_of(i: int) -> Vector3:
	return (all[i].head as Node3D).global_transform * Vector3(0, -0.6, 1.2)
