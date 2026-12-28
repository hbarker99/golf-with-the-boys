extends Node3D
## The finished look of the trench: a ledge on a black cliff, a whale's ribs, plants that
## glow, a fish with a flag, and a green on something asleep. It only changes how things
## look, never how they play, and nothing it adds can be hit. For the plain blocks, set
## `"on": false` on this piece.
##
## It knows the pieces of the course by their ids. The models come from tools/models/trench.py,
## the paint from sea_paint.gd, and the fish and jellyfish far away from the other looks.

const ROCK := """
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 facing;
varying vec3 place;
void vertex() {
	place = VERTEX;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
// There is hardly any light down here, so what there is comes with the paint.
vec3 dim(vec3 n) {
	return 0.14 * (vec3(0.16, 0.30, 0.72) * max(0.0, dot(n, normalize(vec3(-0.75, 0.55, 0.35)))) + vec3(0.20, 0.10, 0.42) * max(0.0, dot(n, normalize(vec3(-0.1, -0.5, 0.8)))) + vec3(0.02, 0.04, 0.10));
}
vec3 rock(vec3 n, float fine) {
	vec2 p = abs(n.y) > 0.6 ? world.xz : (abs(n.x) > abs(n.z) ? world.zy : world.xy);
	float layer = texture(sea, vec2((world.x + world.z) * 0.012, world.y * 0.075 + texture(sea, p * 0.02).g * 0.5)).g;
	float mid = texture(sea, p * 0.11).g;
	vec3 color = mix(vec3(0.15, 0.20, 0.29), vec3(0.43, 0.50, 0.62), smoothstep(0.28, 0.75, layer * 0.55 + mid * 0.45));
	color *= 0.80 + 0.35 * mix(0.5, texture(sea, p * 0.6).b, fine);
	// Weed, wherever it is flat enough.
	return mix(color, vec3(0.13, 0.33, 0.27), smoothstep(0.45, 0.85, n.y + 0.5 * (mid - 0.5)) * 0.7);
}
"""
const CLIFF := """
shader_type spatial;
""" + ROCK + """
uniform vec4 base = vec4(1.0);
// Where it is lost in the dark.
uniform float bottom = -30.0;
void fragment() {
	vec3 n = normalize(facing);
	vec3 color = rock(n, clamp(1.0 - length(fwidth(world)) * 10.0, 0.0, 1.0)) * base.rgb;
	float deep = smoothstep(bottom, bottom + 23.0, world.y);
	// The balls shine warm, and that would turn blue rock grey.
	ALBEDO = color * vec3(0.45, 0.80, 1.45) * deep;
	EMISSION = color * dim(n) * deep;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""
## The rocks behind the tee: which one, where, how big and which way round.
const ROCKS := [[0, Vector3(-9, -5, 14), Vector3(8, 10, 6), 0.4], [1, Vector3(1, -7, 18), Vector3(9, 12, 6), 2.0], [2, Vector3(11, -4, 15), Vector3(8, 14, 7), 4.0], [0, Vector3(-19, -8, 19), Vector3(9, 16, 7), 3.0], [1, Vector3(5, -3.2, 10.5), Vector3(3, 3.4, 2.4), 1.0], [2, Vector3(-4.5, -4, 11), Vector3(3.6, 4, 3), 5.0]]
## The road: grass where it is flat, and rock where it turns up. The green is made of the
## same grass, so this has that too: `whale` puts it on the back of something blue.
const ROAD := """
shader_type spatial;
""" + ROCK + """
uniform float whale = 0.0;
uniform vec3 hide : source_color;
uniform vec2 oval = vec2(7.0, 13.0);
void fragment() {
	vec3 n = normalize(facing);
	float pixel = length(fwidth(world));
	float fine = clamp(1.0 - pixel * 10.0, 0.0, 1.0);
	vec2 at = whale > 0.5 ? place.xz : world.xz;
	float mid = texture(sea, at * 0.13).g;
	float blades = mix(0.5, texture(sea, at * 0.55).b, 0.75 * exp(-length(VERTEX) * 0.06));
	vec3 grass = mix(vec3(0.12, 0.42, 0.13), vec3(0.27, 0.72, 0.24), smoothstep(0.2, 0.8, blades)) * (0.80 + 0.35 * texture(sea, at * 0.04).g);
	vec3 bare;
	float lawn;
	if (whale > 0.5) {
		float turn = atan(at.y / oval.y, at.x / oval.x);
		float far = length(at / oval) + 0.035 * sin(turn * 9.0) + 0.025 * sin(turn * 17.0 + 1.0);
		lawn = smoothstep(0.90, 0.89, far);
		bare = hide * (0.80 + 0.35 * mid) * mix(1.0, 0.55, smoothstep(0.93, 0.89, far));
	} else {
		lawn = smoothstep(0.58, 0.80, n.y + 0.35 * (mid - 0.5)) * step(abs(UV.x), 70.0);
		bare = rock(n, fine);
	}
	vec3 color = mix(bare, grass, lawn);
	ALBEDO = whale > 0.5 ? color : mix(bare * vec3(0.45, 0.80, 1.45), grass, lawn);
	EMISSION = color * dim(n) * mix(0.9, 0.5 + 0.5 * whale, lawn) + color * vec3(0.13, 0.11, 0.06) * whale * lawn;
	if (whale < 0.5) EMISSION += bare * (1.0 - lawn) * vec3(0.01, 0.025, 0.06) * (0.4 + max(0.0, n.x));
	if (whale > 0.5) EMISSION = mix(bare * 0.3 * (vec3(0.15, 0.23, 0.35) * (1.0 + 2.2 * max(0.0, dot(n, normalize(vec3(-0.6, 0.7, 0.3)))))), EMISSION, lawn);
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
}
"""
## Skin and old bone. `own` is the light that it gives by itself.
const SKIN := """
shader_type spatial;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 own = vec3(0.15, 0.23, 0.35);
// Little spots that glow.
uniform vec3 spots : source_color = vec3(0.0);
varying vec3 place;
varying vec3 facing;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	place = VERTEX;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 n = normalize(facing);
	vec2 p = abs(n.y) > 0.7 ? place.xz : place.zy;
	float mid = texture(sea, p * 0.13).g;
	vec3 color = COLOR.rgb * (0.80 + 0.35 * mid);
	// Old scratches.
	color *= 1.0 + 0.25 * smoothstep(0.72, 0.80, texture(sea, vec2(p.x * 0.03 + p.y * 0.1, p.y * 0.4)).g);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
	float rim = pow(1.0 - abs(dot(eye, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz))), 3.0);
	vec2 cell = p * 1.7;
	vec2 off = fract(cell) - 0.5 - 0.5 * (vec2(hash(floor(cell)), hash(floor(cell) + 7.0)) - 0.5);
	vec3 spot = spots * smoothstep(0.13, 0.08, length(off) / (0.6 + 0.8 * hash(floor(cell) + 5.0))) * step(0.55, hash(floor(cell) + 3.0));
	ALBEDO = color;
	EMISSION = spot + 0.28 * color * (own + own * 2.2 * max(0.0, dot(n, normalize(vec3(-0.6, 0.7, 0.3))))) + vec3(0.03, 0.10, 0.26) * rim;
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
}
"""
const PLANT := """
shader_type spatial;
render_mode shadows_disabled, fog_disabled;
uniform vec3 base : source_color;
void fragment() {
	// You see a light itself from much further away than it can light anything.
	float left = exp2(-length(VERTEX) / 24.0);
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = base * 0.5 * left;
	EMISSION = left * mix(base * COLOR.a, mix(vec3(1.0), base, 0.35 + 0.6 * rim), step(0.9, COLOR.a));
	ROUGHNESS = 0.6;
}
"""
## The light round something small that glows: a haze in the water, and light on whatever is
## near it. Hundreds of real lights would be far too slow. It is drawn after everything solid,
## and looks up how far from its middle each thing behind it is.
const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, shadows_disabled, cull_disabled, fog_disabled;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform float clear = 34.0;
varying vec3 middle;
varying vec3 there;
varying vec4 tint;
varying float wide;
void vertex() {
	middle = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	wide = length(MODEL_MATRIX[0].xyz);
	tint = COLOR;
	// Always turned to the camera.
	there = middle + vec3(VERTEX.xy * 2.0 * wide, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(there, 1.0);
}
void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depths, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	vec3 behind = seen.xyz / seen.w;
	vec3 off = behind - middle;
	float lit = exp(-dot(off, off) / (wide * wide) * 4.0);
	float open = smoothstep(-0.25, 0.1, middle.z - behind.z);
	float mist = pow(max(0.0, 1.0 - length(there - middle) / wide), 2.6) * open;
	float left = exp2(-length(middle) / clear);
	ALBEDO = tint.rgb * (lit * 0.42 + mist * 0.34) * tint.a * left * smoothstep(1.0, 0.8, length(there - middle) / wide);
}
"""
const SPARK := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying float shine;
void vertex() {
	float own = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z;
	shine = 0.45 + 0.55 * sin(TIME * 0.7 + own);
	VERTEX += vec3(sin(TIME * 0.11 + own), sin(TIME * 0.17 + own * 2.0), cos(TIME * 0.13 + own)) * 6.0;
}
void fragment() { ALBEDO = COLOR.rgb * max(0.0, shine); }
"""
const GLOWS: Array[Color] = [Color("49f2e0"), Color("ff7ad0"), Color("9a7bff"), Color("6dffb0")]
const HIDE := Color("4078c2")
const BEAD := Color("6fe6ff")
const DARK := Color("030a1c")
## How long a bone of the back hangs on after both of its ribs have gone.
const HANGS := 0.4

var _course: Course
var _settings := {}
var _paint: RefCounted
var _bed: RefCounted
var _ribs: Node
var _spine: Array[MeshInstance3D] = []
var _halo: ShaderMaterial
var _bone: ShaderMaterial
var _lamps := {}
var _rock_faces: TriangleMesh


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
	if _gadget("ledge") == null or not _paint.start(_course, "trench"):
		return
	# No sunlight gets down this far, whatever the last hole set.
	_paint.ripples = 0.0
	var wet := _gadget("underwater")
	if wet:
		wet.leave_to_fog()
		# Just far enough to see the ground round your ball from behind it.
		if wet._air:
			wet._air.fog_depth_begin = 6.0
	_bed = _course.gadget("sea_bed.gd").new()
	_bed.start(self, _paint, _course.gadget("reef_look.gd"), 11)
	_halo = _paint.special(HALO)
	_halo.render_priority = 5
	_bone = _paint.special(SKIN, {"own": Vector3(0.22, 0.20, 0.17)})
	_bed.shadows(45.0)
	_dress_ledge()
	_plant()
	_line_the_edges()
	_dress_ribs()
	_dress_fish()
	_dress_whale()
	_fill_the_dark()
	set_process(true)


func _gadget(id: String) -> Node:
	var piece: Piece = _course.pieces.get(id)
	return piece.get_child(0) if piece and piece.get_child_count() else null


func _process(delta: float) -> void:
	_hold_spine(delta)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not _lamps.has(ball):
			_lamps[ball] = _glow_round(self, [[Vector3.ZERO, 0.85, Color("fff0c8")]])
	for ball: Variant in _lamps.keys():
		var lamp: Node3D = _lamps[ball]
		if not is_instance_valid(ball) or not ball.is_inside_tree():
			lamp.queue_free()
			_lamps.erase(ball)
			continue
		lamp.global_position = ball.global_position
		lamp.visible = ball.visible


# --- The ledge --------------------------------------------------------------------

func _dress_ledge() -> void:
	for id: String in _course.pieces:
		if id.begins_with("cliff-") or id.begins_with("under-"):
			_course.pieces[id].visible = false
	var road: ShaderMaterial = _paint.special(ROAD)
	var rock: ShaderMaterial = _paint.special(CLIFF)
	for id: String in ["ledge", "spur-1", "spur-2"]:
		var deck := _gadget(id)
		if deck:
			Build.mesh(self, _paint.skin_deck(deck, 0, deck._road.size() - 1), Vector3.ZERO, road)
	for id: String in ["spur-end-1", "spur-end-2"]:
		if _course.pieces.has(id):
			_paint.paint(_course.pieces[id], rock)
	for file: String in ["cliff", "spurs"]:
		var shown: MeshInstance3D = _paint.put(self, file)
		if shown:
			shown.material_override = rock
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


	# Behind the tee, or that would be a hole in the dark.
	var back: ShaderMaterial = _paint.special(CLIFF, {"base": Color(1.25, 1.4, 1.7)})
	var glows := []
	for i in 22:
		# Things that glow on the side that you see from the tee.
		var on: Array = ROCKS[i % ROCKS.size()]
		var turn := -0.9 + 1.8 * fposmod(i * 0.618, 1.0)
		var high := 0.35 + 0.35 * fposmod(i * 0.377, 1.0)
		var way := Vector3(sin(turn) * cos(high * 1.4), sin(high * 1.4), -cos(turn) * cos(high * 1.4))
		var spot: Vector3 = on[1] + way * on[2] * 0.92
		var color: Color = GLOWS[i % GLOWS.size()]
		var plant: MeshInstance3D = _paint.put(self, "plant-%d" % (i % 4), spot, i * 1.7)
		if plant:
			plant.scale = Vector3.ONE * (0.8 + 0.5 * fposmod(i * 0.29, 1.0))
			plant.material_override = _paint.special(PLANT, {"base": color})
			plant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glows.append([spot + Vector3(0, 0.8, -0.3), 4.5, color])
	_glow_round(self, glows)
	for each: Array in ROCKS:
		var lump: MeshInstance3D = _paint.put(self, "rock-%d" % each[0], each[1], each[3], Color.WHITE, "reef")
		if lump:
			lump.scale = each[2]
			lump.material_override = back
			lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var far: MeshInstance3D = _paint.put(self, "far")
	if far:
		far.material_override = _paint.special(CLIFF, {"base": Color(0.8, 1.0, 1.3) * 0.7, "bottom": -45.0})
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Light round things that glow, as [place, how far it reaches, color] for each.
func _glow_round(under: Node3D, all: Array) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = QuadMesh.new()
	many.instance_count = all.size()
	for i in all.size():
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(all[i][1])), all[i][0]))
		many.set_instance_color(i, all[i][2])
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = _halo
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(shown)
	return shown


func _plant() -> void:
	var dark := _gadget("dark")
	if dark == null:
		return
	var dice: RandomNumberGenerator = _bed.dice
	var paints := GLOWS.map(func(color: Color) -> ShaderMaterial: return _paint.special(PLANT, {"base": color}))
	var halos := []
	for i in dark._weeds.size():
		var weed: Node3D = dark._weeds[i]
		_paint.hide(weed)
		if _on_floor(weed.position):
			continue
		var kind := dice.randi_range(0, 3)
		var size := dice.randf_range(0.6, 0.95)
		var shown: MeshInstance3D = _paint.put(weed, "plant-%d" % dice.randi_range(0, 3), Vector3.ZERO, dice.randf() * TAU)
		if shown:
			shown.scale = Vector3.ONE * size
			shown.material_override = paints[kind]
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			halos.append([weed.position + Vector3.UP * size * 0.8, 1.9 * size, GLOWS[kind]])
	# More of them on the rock, where nobody plays.
	var road: Array = _gadget("ledge")._road
	var places := [[], [], [], []]
	for i in 90:
		var s := dice.randi_range(2, road.size() - 8)
		var up := dice.randf_range(0.1, 1.0)
		var right: Vector3 = _gadget("ledge")._right(s)
		var base := Vector3(road[s][0], road[s][1], road[s][2])
		var from := base + right * (float(road[s][4]) + 1.0) + Vector3.UP * (3.0 + 15.0 * up * up)
		var at: Variant = _on_cliff(from, right)
		if at == null:
			continue
		var kind := i % 4
		var size := dice.randf_range(0.7, 1.5)
		places[kind].append(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP - right * 0.8).normalized())).scaled(Vector3.ONE * size), at))
		halos.append([at + (Vector3.UP - right * 0.8) * size * 0.6, 2.4 * size, GLOWS[kind] * 0.65])
	for kind in 4:
		var there: Array[Transform3D] = []
		there.assign(places[kind])
		_paint.many(self, _paint.model("plant-%d" % kind), there, paints[kind], false)
	_glow_round(self, halos)


## A string of tiny lights along both edges, because nothing shines far enough down here to
## show where the course goes. They are too small to need a lamp each: see HALO.
func _line_the_edges() -> void:
	var halos := []
	var beads: Array[Transform3D] = []
	for id: String in ["ledge", "spur-1", "spur-2"]:
		var deck := _gadget(id)
		if deck == null:
			continue
		# A spur starts on the ledge itself, which has lights of its own there.
		for i in range(1 if id == "ledge" else 14, deck._road.size() - 1, 2):
			for side: int in [-1, 1]:
				var edge: Array = deck._side(i, side)
				var at: Vector3 = deck._across(i, null, null)[0 if side < 0 else 1]
				if edge:
					# Up on a low lip, or where a wall starts to curl up.
					at = edge[mini(edge.size() - 1, 5 if absf(float(deck._road[i][5 if side < 0 else 6])) > 1.0 else 99)][0]
				at += deck._right(i) * side * 0.06 + Vector3.UP * 0.05
				if _on_floor(at):
					continue
				beads.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.075), at))
				halos.append([at, 1.5, BEAD])
	_paint.many(self, Build.sphere_mesh(1.0, 6), beads, _paint.special(PLANT, {"base": BEAD}), false)
	_glow_round(self, halos)


## Whether a place is well inside one of the roads, where a spur leaves the ledge.
func _on_floor(at: Vector3) -> bool:
	for id: String in ["ledge", "spur-1", "spur-2"]:
		var deck := _gadget(id)
		if deck == null:
			continue
		for i in deck._road.size():
			var off := at - Vector3(deck._road[i][0], deck._road[i][1], deck._road[i][2])
			var right: Vector3 = deck._right(i)
			var across := off.dot(right)
			if absf(off.dot(right.cross(Vector3.UP))) < 0.6 and absf(off.y) < 1.2 and across > 0.3 - float(deck._road[i][3]) and across < float(deck._road[i][4]) - 0.3:
				return true
	return false


## Where a line going right from a place meets the cliff, or null.
func _on_cliff(from: Vector3, way: Vector3) -> Variant:
	if _rock_faces == null:
		var mesh: Mesh = _paint.model("cliff")
		if mesh == null:
			return null
		_rock_faces = mesh.generate_triangle_mesh()
	var hit := _rock_faces.intersect_ray(from, way)
	return hit.position if hit else null


# --- The ribs ---------------------------------------------------------------------

func _dress_ribs() -> void:
	_ribs = _gadget("ribs")
	if _ribs == null:
		return
	for i in _ribs._ribs.size():
		var each: Dictionary = _ribs._ribs[i]
		_paint.hide(each.rib)
		var shown: MeshInstance3D = _paint.put(each.rib, "rib")
		if shown:
			shown.scale.x = each.side
			shown.material_override = _bone
		if i % 2:
			var bone: MeshInstance3D = _paint.put(self, "spine", Vector3.ZERO, each.rib.get_parent().rotation.y)
			if bone:
				bone.material_override = _bone
			_spine.append(bone)
	_hold_spine(0.0)


## Each bone of the back rests on the ribs that are left under it.
func _hold_spine(delta: float) -> void:
	if not is_instance_valid(_ribs):
		return
	for i in _spine.size():
		var bone := _spine[i]
		if bone == null:
			continue
		var held := []
		var middle := Vector3.ZERO
		for each: Dictionary in [_ribs._ribs[i * 2], _ribs._ribs[i * 2 + 1]]:
			var stand: Node3D = each.rib.get_parent()
			var top := stand.to_global(each.rib.transform * Vector3(-each.side * _ribs._half, _ribs._high - 0.4, 0))
			middle += stand.global_position / 2.0
			if not each.gone:
				held.append(top.y)
		if held.is_empty():
			bone.set_meta("fell", float(bone.get_meta("fell", 0.0)) + delta)
			var time := maxf(0.0, float(bone.get_meta("fell")) - HANGS)
			bone.position.y -= time * delta * 5.0
			bone.rotation.x += time * delta * 1.5
			bone.visible = time < 2.5
		else:
			bone.position = Vector3(middle.x, held.max() + 0.12, middle.z)


# --- The fish and the whale ---------------------------------------------------------

func _dress_flag(pole: Node3D, at := Vector3.ZERO) -> void:
	var shown: MeshInstance3D = _paint.put(pole, "flag", at)
	if shown:
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A light on top, that you see before the flag itself.
	var top := at + Vector3.UP * 3.75
	_paint.many(pole, Build.sphere_mesh(1.0, 6), [Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.13), top)] as Array[Transform3D], _paint.special(PLANT, {"base": Color("ffc25a")}), false)
	_glow_round(pole, [[at + Vector3(0.4, 3.3, 0), 2.6, Color("ffc25a")], [at + Vector3.UP * 0.3, 2.2, Color("ffc25a")]])


func _dress_fish() -> void:
	var fish := _gadget("fish")
	if fish == null:
		return
	var skin: ShaderMaterial = _paint.special(SKIN, {"own": Vector3(0.24, 0.20, 0.42), "spots": Color("ff8ad8")})
	for half: Array in [[fish._top, "angler-top"], [fish._jaw, "angler-jaw"]]:
		_paint.hide(half[0])
		_on_fish(_paint.put(half[0], half[1]), skin)
	_on_fish(_paint.put(fish._top, "angler-throat"), skin)
	for part: MeshInstance3D in fish._rod:
		part.material_override = _paint.look("skin", Color("8a55b8"))
	_paint.hide(fish._flag)
	_dress_flag(fish._flag)
	_paint.put(fish, "hole")
	# A little light on its face, so that you can just see who is there.
	var glow := OmniLight3D.new()
	glow.light_color = Color("8a6bff")
	glow.light_energy = 1.1
	glow.omni_range = 8.0
	glow.position = Vector3(0, 5.5, 5.0)
	fish._fish.add_child(glow)


## Its skin is always the last part of a model.
func _on_fish(shown: MeshInstance3D, skin: Material) -> void:
	if shown:
		shown.set_surface_override_material(shown.mesh.get_surface_count() - 1, skin)


func _dress_whale() -> void:
	var whale := _gadget("whale")
	if whale == null:
		return
	var back: Node3D = whale._back
	var seen := back.find_children("*", "MeshInstance3D", false, false)
	for each: MeshInstance3D in seen.slice(2):
		each.visible = false
	# The first is its back, and the second the inside of the hole.
	var oval := Vector2(whale._size.x, whale._size.z) / 2.0
	seen[0].material_override = _paint.special(ROAD, {"whale": 1.0, "hide": HIDE, "oval": oval})
	var shown: MeshInstance3D = _paint.put(back, "whale")
	if shown:
		shown.set_surface_override_material(0, _bone)
		shown.set_surface_override_material(1, _paint.special(SKIN))
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var piece: Piece = _course.pieces["whale"]
	for spot: Array in piece.data.get("barnacles", []):
		var lump: MeshInstance3D = _paint.put(back, "barnacle", Vector3(spot[0], whale._height(Vector2(spot[0], spot[1])) - 0.1, spot[1]))
		if lump:
			lump.material_override = _bone
	var hole := Vector3(whale._cup.x, whale._height(whale._cup), whale._cup.y)
	_dress_flag(back, hole)
	_paint.put(back, "hole", hole)
	# The same lights as along the edges, round the green.
	var beads: Array[Transform3D] = []
	var halos := []
	for i in 22:
		var turn := TAU * i / 22.0
		var spot := Vector2(cos(turn) * oval.x, sin(turn) * oval.y) * 0.95
		var at := Vector3(spot.x, whale._height(spot) + 0.05, spot.y)
		beads.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.075), at))
		halos.append([at, 1.8, BEAD])
	_paint.many(back, Build.sphere_mesh(1.0, 6), beads, _paint.special(PLANT, {"base": BEAD}), false)
	_glow_round(back, halos)
	# It snores.
	_bed.bubbles(back, Vector3(0, -2.4, -19.5), 40, 0.3, 9.0, 0.25)


# --- What is out there ----------------------------------------------------------------

func _fill_the_dark() -> void:
	var dice: RandomNumberGenerator = _bed.dice
	var road: Array = _gadget("ledge")._road
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = Build.sphere_mesh(1.0, 6)
	many.instance_count = 110
	for i in many.instance_count:
		var s := dice.randi_range(0, road.size() - 1)
		var at := Vector3(road[s][0] - dice.randf_range(16.0, 75.0), road[s][1] + dice.randf_range(-16.0, 24.0), road[s][2] - dice.randf_range(-10.0, 50.0))
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * dice.randf_range(0.08, 0.2)), at))
		many.set_instance_color(i, GLOWS[i % 4])
	var sparks := MultiMeshInstance3D.new()
	sparks.multimesh = many
	sparks.material_override = _paint.special(SPARK)
	add_child(sparks)
	# A few of the jellyfish got lost.
	var jelly: Mesh = _paint.model("jelly", Color.WHITE, "jelly")
	var looks: GDScript = _course.gadget("jelly_look.gd")
	if jelly == null or looks == null:
		return
	var lost := MultiMesh.new()
	lost.transform_format = MultiMesh.TRANSFORM_3D
	lost.use_custom_data = true
	lost.mesh = jelly.duplicate()
	for part in 2:
		lost.mesh.surface_set_material(part, _paint.special([looks.BELL, looks.STRANDS][part], {"haze": DARK, "clear": 26.0, "crowd": 1.0}))
	lost.instance_count = 16
	for i in lost.instance_count:
		var s := dice.randi_range(0, road.size() - 1)
		var size := dice.randf_range(0.8, 1.9)
		lost.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(dice.randf_range(-0.4, 0.4), dice.randf() * TAU, 0)).scaled(Vector3(size, size * 1.4, size)),
			Vector3(road[s][0] - dice.randf_range(20.0, 50.0), road[s][1] + dice.randf_range(-8.0, 13.0), road[s][2] - dice.randf_range(-5.0, 30.0))))
		var color := GLOWS[i % 3]
		lost.set_instance_custom_data(i, Color(color.r, color.g, color.b, dice.randf()))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = lost
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)
