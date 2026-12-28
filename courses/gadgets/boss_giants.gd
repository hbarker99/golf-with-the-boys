extends Node3D
## Not a gadget: the four singers of the boss hole, each some 16 m tall. boss_show.gd puts them
## up. Their heads come from models/private-boss-henry.glb, which is kept out of the repository.
## Without it they get plain heads, and everything still works. Their robes, hands and hymn books
## are in models/lincoln-boss-robes.glb, in the singer's own space: x across, y up, z the way he
## faces. The robes are on fire, from the hem up. boss_look.gd has the flames.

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
// How hard the robe burns. It lights him from below, and the fire is inside him as well.
uniform float heat = 0.0;
// 1 for eyes with fire behind them.
uniform float ember = 0.0;
varying vec3 here;
varying vec3 facing;
varying vec3 plain;
GLOWS
void vertex() {
	plain = VERTEX;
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
	vec3 n = normalize(facing);
	float below = clamp(0.45 - n.y * 0.75, 0.0, 1.0) * smoothstep(0.9, -2.2, plain.y);
	EMISSION = own * boss_glow(here, n) + own * vec3(1.0, 0.56, 0.2) * glare + own * vec3(1.0, 0.30, 0.05) * heat * below * 1.6;
	// Down his throat.
	float inside = face * smoothstep(0.30, 0.12, COLOR.g) * smoothstep(-0.30, -0.46, plain.y) * smoothstep(-1.30, -1.12, plain.y) * smoothstep(0.52, 0.38, abs(plain.x)) * smoothstep(0.0, 0.3, plain.z);
	EMISSION += vec3(1.0, 0.24, 0.03) * inside * mouth * (0.5 + heat) * 1.8;
	ALBEDO *= 1.0 - ember;
	EMISSION = mix(EMISSION, mix(vec3(1.0, 0.30, 0.03), vec3(1.0, 0.80, 0.48), smoothstep(0.55, 0.98, dot(NORMAL, VIEW))) * min(1.0, 0.55 + heat), ember);
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
}
"""

## Cloth, hands and books: burnt away from the bottom, with an edge that glows. A sleeve is made
## straight and one long, and bent here.
const ROBE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth : source_color = vec3(0.95, 0.90, 0.80);
uniform vec3 under : source_color = vec3(0.24, 0.02, 0.03);
uniform float heat = 0.0;
// Where the fire has got to: all burnt, and untouched.
uniform float low = -4.75;
uniform float high = -2.2;
uniform float bend = 0.0;
uniform vec3 from;
uniform vec3 by;
uniform vec3 to;
varying vec3 here;
varying vec3 facing;
varying vec3 plain;
varying float outer;
// A cuff burns as well, however high he lifts it.
varying float cuff;
GLOWS
NOISE
void vertex() {
	outer = COLOR.r;
	cuff = bend * smoothstep(0.35, 1.0, VERTEX.y);
	if (bend > 0.5) {
		float u = VERTEX.y;
		vec3 at = mix(mix(from, by, u), mix(by, to, u), u);
		vec3 along = normalize(mix(by - from, to - by, clamp(u, 0.02, 0.98)));
		vec3 across = normalize(cross(along, vec3(0.0, 1.0, 0.02)));
		vec3 over = cross(across, along);
		NORMAL = normalize(across * NORMAL.x + along * NORMAL.y + over * NORMAL.z);
		VERTEX = at + across * VERTEX.x + over * VERTEX.z;
	}
	plain = VERTEX;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(facing) * (FRONT_FACING ? 1.0 : -1.0);
	float t = boss_more.z;
	vec2 p = vec2(plain.x + plain.z * 0.8, plain.y);
	float a = cloud(p * 2.3) * 0.65 + lumps(p * 5.0 + vec2(0.0, -t * 0.6)) * 0.35;
	float q = (plain.y - low) / (high - low) + (a - 0.5) * 1.4 - heat * 0.16;
	q = min(q, 1.25 - cuff * 1.0 + (a - 0.5) * 1.4 - heat * 0.16);
	vec3 own = mix(under, cloth, outer);
	own = mix(vec3(0.008, 0.006, 0.006), mix(own * 0.30, own, smoothstep(0.62, 0.95, q)), smoothstep(0.27, 0.60, q));
	float edge = smoothstep(0.22, 0.31, q) * smoothstep(0.47, 0.33, q);
	float vein = smoothstep(0.07, 0.0, to_crack(p * 1.6 + a * 2.0)) * smoothstep(-0.7, 0.2, q) * smoothstep(0.34, 0.15, q);
	float hot = (edge + vein * 0.4) * (0.55 + 0.45 * lumps(p * 3.0 + vec2(1.7, -t * 2.2))) * (0.35 + 1.1 * heat);
	ALBEDO = own;
	float below = clamp(0.5 - n.y * 0.6, 0.0, 1.0) * smoothstep(1.1, 0.35, q);
	EMISSION = own * boss_glow(here, n) + own * vec3(1.0, 0.30, 0.05) * heat * below * 1.5
		+ mix(vec3(0.95, 0.13, 0.01), vec3(1.0, 0.62, 0.20), smoothstep(0.35, 1.0, hot)) * hot * 2.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.15;
}
"""
const BOOK := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D music : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float glare = 0.0;
uniform float heat = 0.0;
// 1 presses the pages flat, for when it lies across the gap.
uniform float flat_ = 0.0;
varying vec3 here;
varying vec3 facing;
varying float paper;
varying vec2 place;
GLOWS
NOISE
void vertex() {
	paper = COLOR.r;
	if (VERTEX.z < -0.08) {
		VERTEX.z = mix(VERTEX.z, -0.08, flat_);
	}
	place = VERTEX.xy;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 n = normalize(facing) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 own = vec3(0.34, 0.016, 0.026);
	vec2 rim = abs(vec2(abs(place.x) - 0.37, place.y)) - vec2(0.31, 0.45);
	float gold = smoothstep(0.016, 0.006, abs(max(rim.x, rim.y)));
	own = mix(own, vec3(0.70, 0.42, 0.10), gold);
	if (paper > 0.4) {
		own = vec3(0.86, 0.78, 0.60) * (paper > 0.9 ? texture(music, UV).rgb : vec3(0.8));
	}
	// Its corners have caught.
	float q = length(max(abs(vec2(abs(place.x) - 0.37, place.y)) - vec2(0.27, 0.41), 0.0)) * 5.5 + (lumps(place * 9.0) - 0.5) * 1.0;
	own = mix(own, vec3(0.012, 0.008, 0.006), smoothstep(0.55, 0.95, q));
	float edge = smoothstep(0.55, 0.72, q) * smoothstep(1.02, 0.80, q) * (0.4 + 0.6 * lumps(place * 9.0 - vec2(0.0, boss_more.z * 1.8)));
	ALBEDO = own;
	EMISSION = own * boss_glow(here, n) + own * vec3(1.0, 0.56, 0.2) * glare + vec3(1.0, 0.32, 0.05) * edge * (0.4 + 1.4 * heat);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
"""
## Where flames stand on each of them, in his own space, with how wide and how high: round the
## hem, and two on each sleeve that go along with it.
const FLAMES := 12

static var _heads := {}
static var _robes := {}

var show_: Node3D
var all: Array[Dictionary] = []
var small: Node3D


func setup(from: Node3D) -> void:
	show_ = from


func build() -> void:
	if _heads.is_empty():
		_read()
	for i in 4:
		all.append(_make(i))
	small = Node3D.new()
	small.scale = Vector3.ONE * 2.0
	small.visible = false
	add_child(small)
	if _heads.has("tyke"):
		_put(small, _heads.tyke, _paint())
		(small.get_child(0) as MeshInstance3D).material_override.set_shader_parameter("bright", 1.6)


func _open(file: String, into: Dictionary) -> void:
	var path: String = show_.course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
		var made := document.generate_scene(state)
		for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			into[str(each.name)] = each.mesh
		made.free()


func _read() -> void:
	_open("lincoln-boss-robes.glb", _robes)
	_open("private-boss-henry.glb", _heads)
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


func _robe(settings := {}) -> ShaderMaterial:
	return show_.look.paint(ROBE, settings)


func _make(i: int) -> Dictionary:
	var plain := _paint()
	var home := Vector3(CAST[i].at[0], 0, CAST[i].at[1])
	var root := Node3D.new()
	root.scale = Vector3.ONE * CAST[i].size
	root.visible = false
	add_child(root)
	var chest := Node3D.new()
	chest.position.y = 4.15
	root.add_child(chest)
	var cloth := _robe()
	_put(chest, _robes.robe, cloth)
	_put(chest, _robes.ruff, cloth)
	var skin := _robe({"cloth": Color("cf9a80"), "low": -9.0, "high": -7.0})
	var book := Node3D.new()
	chest.add_child(book)
	# Lying in the gap it has to show up in the dark, as it's the way across.
	var lit_page: ShaderMaterial = show_.look.paint(BOOK, {"music": show_.look.picture("hymn")})
	var arms: Array = []
	for side in 2:
		var s := side * 2.0 - 1.0
		var sleeve := _robe({"bend": 1.0})
		var arm := {"s": s, "sleeve": _put(chest, _robes.sleeve, sleeve), "look": sleeve, "hand": _put(chest, _robes.hand, skin), "leaf": _put(book, _robes.leaf_l if side == 0 else _robes.leaf_r, lit_page), "wrist": Vector3.ZERO, "elbow": Vector3.ZERO}
		# It is bent in its shader, so the engine can't know where it is.
		(arm.sleeve as MeshInstance3D).custom_aabb = AABB(Vector3(-5, -6, -3), Vector3(10, 10, 8))
		if s > 0.0:
			var title := Label3D.new()
			title.text = "HYMNS\n\nLoud"
			title.font_size = 64
			title.pixel_size = 0.0022
			title.outline_size = 0
			title.modulate = Color("caa24a")
			title.shaded = true
			title.position = Vector3(0.37, 0.05, 0.056)
			arm.leaf.add_child(title)
		arms.append(arm)
	var head := Node3D.new()
	chest.add_child(head)
	var face := _paint()
	face.set_shader_parameter("face", 1.0 if _heads.has("tache") else 0.0)
	_put(head, _heads.face, face)
	var stare := _paint()
	stare.set_shader_parameter("ember", 1.0)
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
		"look": face, "cloth": cloth, "plain": plain, "page": lit_page, "heat": 0.0, "stare": stare, "eyes": eyes, "brows": null, "tache": null,
		"amp": 0.0, "loud": 0.0, "wide": 0.0, "down": 0.0, "beside": 0.0, "yaw": 0.0, "breath": 0.0, "loom": 0.0, "reach": 0.0, "shown": 0.0, "rise": 0.0}
	for called: String in ["brows", "tache"]:
		if _heads.has(called):
			made[called] = _put(head, _heads[called], plain)
	return made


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
		# Singing, he goes by his own part of the song. A little of the old wobble keeps long notes alive.
		var loud: float = show_.voice(i)
		if sings and (play or chord or u < 1.9):
			# Whoever is pushing balls about has to look like it, also where the song has no choir.
			loud = maxf(loud, 0.45 + 0.35 * show_.brass)
		var wobble := clampf(loud * 0.88 + 0.12 * sin(t * 19.0 + i * 2.0), 0.0, 1.0)
		g.loud += (loud - g.loud) * minf(1.0, delta * 18.0)
		# They sway with the bars, and nod to the beat.
		var bar: float = show_.bar_now
		sway = sin((bar + (0.5 if i % 2 else 0.0)) * TAU) * (0.4 + 0.6 * g.amp)
		var nod: float = show_.beat_now * (0.35 + 0.65 * g.amp)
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
		chest.rotation = Vector3(0.03 * nod + bow * 0.42 - 0.05 * g.amp + 0.16 * g.down + 0.2 * g.loom, 0, sway * 0.025)
		chest.scale = Vector3.ONE * (1.0 + 0.012 * g.amp * wobble + 0.05 * g.breath)
		var gasp: float = 0.35 + 0.55 * absf(sin(t * 13.0 + i)) if show_.gasping() else 0.0
		(g.look as ShaderMaterial).set_shader_parameter("mouth", maxf(maxf(0.06, g.amp * (0.18 + 0.82 * wobble)), maxf(gasp, g.breath * 0.4)))
		if g.brows:
			g.brows.position = Vector3(0, 0.02 + 0.07 * g.amp * g.loud - 0.02, 0)
		if g.tache:
			g.tache.rotation.z = sin(t * 17.0) * 0.025 * g.amp
			g.tache.position.z = 0.02 * g.amp
		# In the dark their eyes and their hems are all you see.
		var burns: float = show_.dark * (0.45 + 0.45 * g.amp * (0.5 + 0.5 * wobble) + 0.30 * show_.thump + 0.25 * show_.brass + 0.2 * minf(show_.blast, 1.5))
		g.heat += (burns - g.heat) * minf(1.0, delta * 14.0)
		for look: ShaderMaterial in [g.look, g.cloth, g.plain, g.stare, g.page, g.arms[0].look, g.arms[1].look]:
			look.set_shader_parameter("heat", g.heat)
		_pose(g, bridge)
		var see: Vector3 = chest.global_transform.affine_inverse() * watch
		g.yaw += (clampf(atan2(see.x, maxf(0.3, see.z)), -0.75, 0.75) - g.yaw) * minf(1.0, delta * 4.0)
		(g.head as Node3D).rotation = Vector3(0.12 + 0.07 * nod - (0.10 + 0.22 * g.loud) * g.amp, g.yaw * 0.85, sway * 0.06)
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
		wrists.append(Vector3(s * 0.72, -2.92, 1.64).lerp(Vector3(s * 2.95, -1.25 + 0.35 * show_.brass + 0.4 * show_.thump, 0.7), g.wide).lerp(Vector3(s * 1.25, 1.55, 0.5), g.reach).lerp(Vector3(s * 1.7, 1.3, -0.3), g.beside))
	book.visible = g.reach <= 0.3
	(g.page as ShaderMaterial).set_shader_parameter("glare", 0.5 * float(g.down))
	(g.page as ShaderMaterial).set_shader_parameter("flat_", float(g.down))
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
		# A sleeve hangs a long way down, so he holds it behind him while you're there.
		elbow = elbow.lerp(shoulder + Vector3(arm.s * 0.35, 0.75, -1.0), g.beside)
		wrist = wrist.lerp(Vector3(arm.s * 1.35, 0.9, -1.1), g.beside * (0.0 if k == 1 else 1.0))
		arm.wrist = wrist
		arm.elbow = elbow
		var look: ShaderMaterial = arm.look
		look.set_shader_parameter("from", shoulder + Vector3(-arm.s * 0.22, 0.05, 0))
		look.set_shader_parameter("by", elbow * 1.5 - (shoulder + wrist) * 0.25)
		look.set_shader_parameter("to", wrist)
		# Palms to the book, or to you when there's nothing in them.
		var free: float = maxf(g.reach, g.wide if k == 0 else 0.0)
		arm.hand.transform = Transform3D(Basis(Vector3.UP, PI * free * arm.s) * Basis(Vector3.RIGHT, 0.45 * (1.0 - free)) * Basis.from_scale(Vector3(arm.s, 1, 1)), wrist)
		arm.leaf.rotation.y = -arm.s * 0.34 * (1.0 - down)


## Where flame `k` stands on a singer: [the place, how wide, how high].
func flame(g: Dictionary, k: int) -> Array:
	var chest: Transform3D = (g.chest as Node3D).global_transform
	if k < 4:
		var arm: Dictionary = g.arms[k % 2]
		var at: Vector3 = (arm.wrist as Vector3).lerp(arm.elbow, 0.12 if k < 2 else 0.75) + Vector3(0, -0.75, 0)
		return [chest * at, 1.5, 2.3]
	var a := (k - 4 + 0.5 * (int(g.i) % 2)) / (FLAMES - 4.0) * TAU
	return [chest * Vector3(cos(a) * 1.85, -4.3 + 0.25 * sin(k * 2.3), sin(a) * 1.4), 2.0, 3.0]


## How far a place is from the nearest of a singer's robe, head, arms and book, however he holds them.
func space_round(g: Dictionary, at: Vector3) -> float:
	if not (g.root as Node3D).visible:
		return INF
	var p: Vector3 = (g.chest as Node3D).global_transform.affine_inverse() * at
	# The robe is a bell, wider than it is deep.
	var u := clampf((-1.5 - p.y) / 7.5, 0.0, 1.0)
	var wide := lerpf(1.6, 2.5, sqrt(u))
	var deep := lerpf(1.15, 2.05, sqrt(u))
	var least := (Vector2(p.x / wide, p.z / deep).length() - 1.0) * deep
	if p.y > -1.5:
		least = Vector2(maxf(least, 0.0), p.y + 1.5).length()
	least = minf(least, _off_line(p, Vector3(0, -1.6, 0), Vector3(0, 0.35, 0)) - 1.05)
	for arm: Dictionary in g.arms:
		var shoulder := Vector3(arm.s * 1.22, -2.12, 0)
		# The cuff hangs down from the wrist.
		least = minf(least, _off_line(p, shoulder, arm.elbow) - 0.8)
		least = minf(least, _off_line(p, arm.elbow, arm.wrist) - 0.95)
		least = minf(least, _off_line(p, arm.wrist, arm.wrist + Vector3(0, -0.75, 0)) - 1.0)
		least = minf(least, p.distance_to(arm.wrist + Vector3(0, 0.35, 0)) - 0.75)
	if (g.book as Node3D).visible and g.down < 0.5:
		least = minf(least, p.distance_to((g.book as Node3D).position) - 0.95)
	return least * g.size


static func _off_line(p: Vector3, a: Vector3, b: Vector3) -> float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b))


## Where a singer's breath comes from.
func mouth_of(i: int) -> Vector3:
	return (all[i].head as Node3D).global_transform * Vector3(0, -0.6, 1.2)
