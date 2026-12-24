extends Node3D
## The finished look of the neon pinball table: a printed playfield, chrome and neon, and
## the arcade it stands in. It only changes how things look, never how they play, and
## nothing it adds can be hit. For the plain blocks, set `"on": false` on this piece.
##
## It has to lie the way the table does, so that x runs across it, y straight up out of it
## and z down it. The neon follows the pieces when they are moved. What is printed on the
## table and the light on it don't: run tools/models/pinball_print.py again for those.

const PINK := Color("ff4fa0")
const CYAN := Color("2fd8ff")
const LIME := Color("5dff6a")
const VIOLET := Color("9a5cff")
const ORANGE := Color("ff8a2a")
const YELLOW := Color("ffd21f")
const LETTERS: Array[Color] = [PINK, ORANGE, YELLOW, LIME, CYAN]
const WOOD := Color("1c1236")
## How far the table reaches up and down the slope, and out to each side.
const TOP := -116.0
const FOOT := 46.0
const EDGE := 23.0
const CARPET := -92.0

enum {PAINT, NEON, CHROME, TURF, FIELD, SKIN, CLOTH, HAIR, GLOSS, BULB, SCREEN, CARPETED}

## What you'd see in something shiny: the printed table, the backglass, the neon on the
## ceiling and the other machines. Worked out from where they are, which costs next to nothing.
const ROOM := """
uniform sampler2D field : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D light : source_color, filter_linear_mipmap;
uniform sampler2D board : source_color, filter_linear_mipmap;
uniform mat4 on_table;
const vec3 PINK = vec3(1.0, 0.31, 0.63);
const vec3 CYAN = vec3(0.18, 0.85, 1.0);
const vec3 VIOLET = vec3(0.6, 0.36, 1.0);
vec2 table_uv(vec3 p) { return vec2(p.x / 40.0 + 0.5, (p.z + 116.0) / 162.0); }
vec3 room(vec3 p, vec3 d, float blur) {
	vec3 made = mix(vec3(0.030, 0.018, 0.075), vec3(0.085, 0.030, 0.140), 0.5 - 0.5 * d.y);
	// The machines down both sides.
	if (abs(d.x) > 0.05) {
		float far = (sign(d.x) * 108.0 - p.x) / d.x;
		vec3 q = p + d * far;
		float cell = (q.z + 21.0) / 62.0;
		float in_cell = abs(fract(cell) - 0.5) * 62.0;
		float pick = fract(floor(cell) * 0.37 + (d.x > 0.0 ? 0.5 : 0.0));
		vec3 own = mix(mix(PINK, CYAN, step(0.33, pick)), VIOLET, step(0.66, pick));
		float high = smoothstep(-92.0, -80.0 + blur * 40.0, q.y) * (1.0 - smoothstep(30.0 - blur * 30.0, 32.0 + blur * 50.0, q.y));
		float strip = 1.0 - smoothstep(1.0, 2.5 + blur * 30.0, abs(in_cell - 22.0));
		float screen = (1.0 - smoothstep(14.0, 17.0 + blur * 14.0, in_cell)) * smoothstep(-30.0 - blur * 20.0, -27.0, q.y) * (1.0 - smoothstep(3.0, 5.0 + blur * 20.0, q.y));
		float close = 1.0 - smoothstep(200.0, 420.0, abs(q.z));
		made += own * high * close * (strip * 0.9 / (1.0 + blur * 4.0) + 0.45 * screen);
	}
	if (d.y > 0.01) {
		// Zigzags of neon on the ceiling.
		vec2 q = p.xz + d.xz * (184.0 - p.y) / d.y;
		float zig = abs(q.x) < 90.0 ? abs(q.x) / 90.0 : 1.0 - min(1.0, (abs(q.x) - 90.0) / 160.0);
		float row = (240.0 - q.y - 26.0 * zig) / 78.0;
		float off = abs(fract(row + 0.5) - 0.5) * 78.0;
		int which = int(mod(floor(row + 0.5), 3.0));
		vec3 own = which == 0 ? PINK : (which == 1 ? CYAN : VIOLET);
		float wide = 2.6 + blur * 26.0;
		made += own * (1.0 - smoothstep(wide * 0.5, wide, off)) * (1.4 / (1.0 + blur * 5.0)) * (1.0 - smoothstep(230.0, 270.0, abs(q.x))) * (1.0 - smoothstep(420.0, 560.0, abs(q.y)));
	}
	if (d.z < -0.01) {
		vec2 at = (p + d * (-132.5 - p.z) / d.z).xy;
		vec2 uv = vec2(at.x / 44.8 + 0.5, (35.1 - at.y) / 26.2);
		vec2 inside = smoothstep(vec2(-0.02 - blur * 0.3), vec2(0.02), uv) * (1.0 - smoothstep(vec2(0.98), vec2(1.02 + blur * 0.3), uv));
		if (inside.x * inside.y > 0.0 && p.z > -132.0) { made = mix(made, textureLod(board, clamp(uv, 0.0, 1.0), 2.0 + blur * 9.0).rgb, inside.x * inside.y); }
	}
	// The table itself.
	vec3 a = (on_table * vec4(p, 1.0)).xyz;
	vec3 b = mat3(on_table) * d;
	if (b.y < -0.005 && a.y > 0.05) {
		vec3 hit = a - b * a.y / b.y;
		if (abs(hit.x) < 20.0 && hit.z > -116.0 && hit.z < 46.0) {
			vec4 glow = textureLod(light, table_uv(hit), blur * 5.0);
			made = textureLod(field, table_uv(hit), 1.5 + blur * 7.0).rgb * (0.5 + glow.rgb) * glow.a + glow.rgb * 0.15;
		}
	}
	return made;
}
"""

const LOOK := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
uniform float power = 1.0;
uniform float rough = 0.25;
uniform sampler2D art : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
ROOM
varying vec3 world;
varying vec3 facing;
varying float turn;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
	turn = 0.0;
	if (kind == 9) { turn = INSTANCE_CUSTOM.x; }
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	n = dot(n, eye) < 0.0 ? -n : n;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float facing_you = max(0.0, dot(n, eye));
	float skim = pow(1.0 - facing_you, 4.0);
	vec3 color = base.rgb * COLOR.rgb;
	vec3 glow = vec3(0.0);
	// The room is pink from the left and blue from the right.
	vec3 air = mix(PINK, CYAN, 0.5 + 0.5 * n.x) * 0.22 + vec3(0.05, 0.03, 0.10);
	ROUGHNESS = 0.6;
	SPECULAR = 0.3;
	if (kind == 0 || kind == 8) {
		glow = color * air + room(world, reflect(-eye, n), rough) * (0.06 + 0.6 * skim) + color * (power - 1.0);
		ROUGHNESS = rough;
	} else if (kind == 1 || kind == 9) {
		// A tube: white hot in the middle, its own colour at the edges.
		float on = power;
		if (kind == 9) { on *= fract(TIME * 0.9 - turn) < 0.4 ? 1.0 : 0.35; }
		glow = mix(color, vec3(1.0), 1.8 * rough * pow(facing_you, 3.0) * min(on, 1.0)) * on;
		color *= 0.1;
	} else if (kind == 2) {
		vec3 back = reflect(-eye, n);
		vec3 seen;
		if (rough > 0.5) {
			// Thin rods would sparkle, so they only get the gist of it.
			seen = mix(vec3(0.10, 0.07, 0.20), vec3(0.62, 0.60, 0.80), smoothstep(-0.3, 0.8, back.y));
			seen += mix(PINK, CYAN, smoothstep(-0.6, 0.6, back.x)) * 0.35 * (1.0 - smoothstep(0.0, 0.5, abs(back.y)));
		} else {
			// Far off, all those lights would sparkle.
			seen = room(world, back, rough + clamp(length(fwidth(back)) * 1.5, 0.0, 0.45)) * 1.35 + vec3(0.30, 0.28, 0.42) * smoothstep(-0.2, 0.9, back.y) * 0.9;
		}
		glow = seen * (0.95 + 0.4 * skim) * mix(vec3(1.0), color, 0.6) + 0.015;
		color *= 0.08;
		ROUGHNESS = 0.12;
		SPECULAR = 0.8;
	} else if (kind == 3) {
		float big = texture(art, world.xz * 0.09).g;
		float blades = fract(sin(dot(floor(world.xz * 26.0), vec2(12.9898, 78.233))) * 43758.5453);
		float near = 1.0 - smoothstep(8.0, 26.0, length(VERTEX));
		float mown = smoothstep(-0.1, 0.1, sin(world.z * 2.1));
		color = mix(vec3(0.05, 0.34, 0.13), vec3(0.10, 0.50, 0.19), 0.35 + 0.35 * mown + 0.3 * near * (blades - 0.5)) + big * 0.0;
		glow = color * (air + 0.42);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else if (kind == 4) {
		vec3 at = (on_table * vec4(world, 1.0)).xyz;
		if (at.y > -0.02) {
			vec4 print = texture(field, table_uv(at));
			vec4 lit = texture(light, table_uv(at));
			color = print.rgb * lit.a;
			float lamp = max(0.0, (print.a - 0.1) / 0.9);
			float beat = 0.55 + 0.45 * sin(TIME * 3.2 + at.z * 0.55);
			// White print would dazzle.
			color *= 1.0 - 0.45 * dot(print.rgb, vec3(0.3, 0.5, 0.2));
			glow = color * (lit.rgb * 1.2 + air * 0.5) + lit.rgb * 0.10 + print.rgb * lamp * beat * 1.1;
			glow += room(world, reflect(-eye, n), 0.7) * (0.05 + 0.55 * skim) * lit.a;
		} else {
			color = vec3(0.06, 0.04, 0.12);
		}
		ROUGHNESS = 0.3;
	} else if (kind == 5) {
		glow = color * (air + 0.12) + vec3(0.25, 0.05, 0.04) * (1.0 - facing_you) * 0.5 + mix(PINK, CYAN, step(0.0, n.x)) * skim * 0.35;
	} else if (kind == 6 || kind == 7) {
		glow = color * air + mix(PINK, CYAN, step(0.0, n.x)) * skim * 0.25;
		ROUGHNESS = 0.95;
		SPECULAR = 0.1;
	} else if (kind == 10) {
		float line = 0.88 + 0.12 * sin(UV.y * 700.0);
		glow = texture(art, UV).rgb * line * power;
		color = vec3(0.01);
	} else if (kind == 11) {
		float away = length(world.xz - vec2(0.0, -40.0));
		color = texture(art, UV).rgb * 0.5;
		glow = color * (0.35 + air) * (1.0 - smoothstep(120.0, 420.0, away) * 0.7);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	}
	ALBEDO = color;
	EMISSION = glow;
}
"""

## Coloured plastic lit from its edges, and glass. Both are see-through already, so the
## ball never hides behind them.
const CLEAR := """
shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never, shadows_disabled;
uniform vec4 base : source_color = vec4(1.0);
uniform float thick = 0.5;
ROOM
varying vec3 world;
varying vec3 facing;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	n = dot(n, eye) < 0.0 ? -n : n;
	float edge = pow(1.0 - max(0.0, dot(n, eye)), 2.0);
	ALBEDO = base.rgb * (0.55 + 0.5 * edge) + room(world, reflect(-eye, n), 0.1) * (0.12 + 0.5 * edge);
	ALPHA = clamp(thick * (0.7 + 0.8 * edge), 0.0, 0.95);
}
"""

static var _shaders := {}

var _course: Course
var _settings := {}
var _air: Environment
var _before := {}
var _glow_before: Array[float] = []
var _pictures := {}
var _looks := {}
var _models := {}
## What gets built up while going over the table, for each kind.
var _tools := {}
var _bumpers: Array[Dictionary] = []
var _letters: Array[Dictionary] = []
var _word: Node


func setup(piece: Piece) -> void:
	_course = piece.course
	_settings = piece.data


func _ready() -> void:
	set_process(false)
	if bool(_settings.get("on", true)):
		# The rest of the course is still being built.
		_dress.call_deferred()


func _exit_tree() -> void:
	if _air:
		for key: String in _before:
			_air.set(key, _before[key])
		for i in _glow_before.size():
			_air.set_glow_level(i, _glow_before[i])


func _dress() -> void:
	if not is_inside_tree():
		return
	for file: String in ["field", "light", "backglass", "screens", "carpet"]:
		if not _load_picture(file):
			_course.problem.emit("The texture pin-%s.png is missing, so the table stays plain" % file)
			return
	_dim_the_lights()
	for id: String in _course.pieces:
		_dress_piece(id, _course.pieces[id])
	_build_cabinet()
	_build_backglass()
	_finish_tools(self)
	_fill_arcade()
	_warm_up()
	set_process(true)


## What hides the ball turns see-through, which needs its own copy of these shaders. Making
## one takes over a second on a real graphics card, so it is done here, while the screen is
## still black, and not halfway through somebody's first shot.
func _warm_up() -> void:
	var specks: Array[MeshInstance3D] = []
	for look: ShaderMaterial in [_look(PAINT), _wall(PINK, 1.0)]:
		var clear := Peek._see_through(look)
		if clear == null:
			continue
		clear.set_shader_parameter("peek_amount", 1.0)
		var speck := Build.mesh(self, Build.box_mesh(Vector3.ONE * 0.01), Vector3.DOWN * 0.5, clear)
		# Drawn wherever the camera looks.
		speck.extra_cull_margin = 16384.0
		specks.append(speck)
	for i in 4:
		await get_tree().process_frame
	for speck in specks:
		speck.queue_free()


func _process(delta: float) -> void:
	for it in _bumpers:
		if is_instance_valid(it.shown):
			var hit := absf(it.shown.scale.x - 1.0) * 6.0
			it.lit = maxf(move_toward(it.lit, 0.0, delta * 3.0), minf(hit, 1.0))
			it.look.set_shader_parameter("power", 0.95 + 0.8 * it.lit)
	if is_instance_valid(_word):
		for i in _letters.size():
			var lit: bool = _word._spinners[i].lit
			for look: ShaderMaterial in _letters[i].looks:
				look.set_shader_parameter("power", 1.1 if lit else 0.24)


# --- Materials -----------------------------------------------------------------

func _load_picture(file: String) -> bool:
	var path := _course.gadget_folder.path_join("../textures/pin-%s.png" % file).simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		return false
	picture.generate_mipmaps()
	_pictures[file] = ImageTexture.create_from_image(picture)
	return true


func _made_of(code: String, settings: Dictionary) -> ShaderMaterial:
	var key := [code.length(), settings]
	if _looks.has(key):
		return _looks[key]
	if not _shaders.has(code):
		var shader := Shader.new()
		shader.code = code.replace("ROOM\n", ROOM)
		_shaders[code] = shader
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	made.set_shader_parameter("field", _pictures.field)
	made.set_shader_parameter("light", _pictures.light)
	made.set_shader_parameter("board", _pictures.backglass)
	made.set_shader_parameter("on_table", Projection(global_transform.affine_inverse()))
	for each: String in settings:
		made.set_shader_parameter(each, settings[each])
	_looks[key] = made
	return made


func _look(kind: int, color := Color.WHITE, power := 1.0, rough := 0.25) -> ShaderMaterial:
	var art: Texture2D = {SCREEN: _pictures.screens, CARPETED: _pictures.carpet}.get(kind)
	return _made_of(LOOK, {"kind": kind, "base": color, "power": power, "rough": rough, "art": art})


## The same, but shared with nothing else, so that it can change on its own.
func _own_look(kind: int, color: Color, power := 1.0) -> ShaderMaterial:
	return _look(kind, color, power, 0.05).duplicate()


## Glossy paint that no shadows fall on. The sun only skims the walls, which makes them speckled.
func _wall(color: Color, power: float) -> ShaderMaterial:
	return _made_of(LOOK.replace("cull_disabled,", "cull_disabled, shadows_disabled,"), {"kind": PAINT, "base": color, "power": power, "rough": 0.08})


func _clear(color: Color, thick: float) -> ShaderMaterial:
	return _made_of(CLEAR, {"base": color, "thick": thick})


func _dim_the_lights() -> void:
	_air = get_world_3d().environment
	if _air == null:
		return
	for key: String in ["background_mode", "background_color", "ambient_light_energy", "glow_enabled", "glow_intensity", "glow_strength", "glow_bloom", "glow_blend_mode", "glow_hdr_threshold"]:
		_before[key] = _air.get(key)
	for i in 7:
		_glow_before.append(_air.get_glow_level(i))
	_air.background_mode = Environment.BG_COLOR
	_air.background_color = Color("0a0618")
	_air.ambient_light_energy = float(_settings.get("ambient", 0.3))
	_air.glow_enabled = bool(_settings.get("glow", true))
	_air.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	_air.glow_intensity = 2.2
	_air.glow_strength = 1.1
	for i in 7:
		_air.set_glow_level(i, 1.0 if i in [1, 3, 4] else 0.0)
	_air.glow_bloom = 0.0
	_air.glow_hdr_threshold = 0.42


# --- Shapes --------------------------------------------------------------------

func _tool(tools: Dictionary, kind: int) -> SurfaceTool:
	if not tools.has(kind):
		tools[kind] = SurfaceTool.new()
		tools[kind].begin(Mesh.PRIMITIVE_TRIANGLES)
	return tools[kind]


## One mesh for each kind that something was built from.
func _finish_tools(parent: Node3D, tools := _tools) -> void:
	for kind: int in tools:
		var shown := Build.mesh(parent, tools[kind].commit(), Vector3.ZERO, _look(kind, Color.WHITE, 1.0, 0.6 if kind == CHROME else 0.25))
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tools.clear()


## A smooth round pipe through points. It joins up with itself if they end where they start.
func _pipe(tool: SurfaceTool, points: PackedVector3Array, radius: float, color: Color, sides := 6) -> void:
	var count := points.size()
	var round_ := count > 2 and points[0].is_equal_approx(points[-1])
	var rings := []
	var side := Vector3.ZERO
	for i in count:
		var before := points[i - 1] if i > 0 else (points[-2] if round_ else points[0])
		var after := points[i + 1] if i < count - 1 else (points[1] if round_ else points[-1])
		var way := (after - before).normalized()
		side = way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() if side == Vector3.ZERO else side.slide(way).normalized()
		var up := way.cross(side)
		var ring := []
		for k in sides:
			var out := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			ring.append([points[i] + out * radius, out])
		rings.append(ring)
	tool.set_color(color)
	for i in count - 1:
		for k in sides:
			var next := (k + 1) % sides
			for corner: Array in [rings[i][k], rings[i + 1][k], rings[i][next], rings[i][next], rings[i + 1][k], rings[i + 1][next]]:
				tool.set_normal(corner[1])
				tool.add_vertex(corner[0])


## Something turned on a lathe: `profile` is [from the middle, up] from the bottom to the top.
func _turned(tool: SurfaceTool, at: Vector3, profile: Array, color: Color, sides := 28) -> void:
	tool.set_color(color)
	for i in profile.size() - 1:
		var a := Vector2(profile[i][0], profile[i][1])
		var b := Vector2(profile[i + 1][0], profile[i + 1][1])
		var lean := Vector2(b.y - a.y, a.x - b.x).normalized()
		for k in sides:
			var one := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / sides)
			var two := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / sides)
			for corner: Array in [[one, a], [one, b], [two, a], [two, a], [one, b], [two, b]]:
				tool.set_normal(corner[0] * lean.x + Vector3.UP * lean.y)
				tool.add_vertex(at + corner[0] * corner[1].x + Vector3.UP * corner[1].y)


func _hoop(tool: SurfaceTool, at: Vector3, radius: float, thick: float, color: Color, sides := 32) -> void:
	var points := PackedVector3Array()
	for i in sides + 1:
		points.append(at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / sides) * radius)
	_pipe(tool, points, thick, color)


func _box(tool: SurfaceTool, from: Vector3, to: Vector3, color: Color) -> void:
	tool.set_color(color)
	for axis in 3:
		for end: Vector3 in [from, to]:
			var out := Vector3.ZERO
			out[axis] = signf(end[axis] - (from[axis] + to[axis]) / 2.0)
			var corners := []
			for pick: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var corner := end
				corner[(axis + 1) % 3] = lerpf(from[(axis + 1) % 3], to[(axis + 1) % 3], pick.x)
				corner[(axis + 2) % 3] = lerpf(from[(axis + 2) % 3], to[(axis + 2) % 3], pick.y)
				corners.append(corner)
			tool.set_normal(out)
			for k: int in [0, 1, 2, 0, 2, 3]:
				tool.add_vertex(corners[k])


## The meshes in a model by name.
func _model(file: String) -> Dictionary:
	if not _models.has(file):
		_models[file] = {}
		var path := _course.gadget_folder.path_join("../models/pin-%s.glb" % file).simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if FileAccess.file_exists(path) and document.append_from_file(path, state) == OK:
			var scene := document.generate_scene(state)
			for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
				_models[file][str(each.name)] = each.mesh
			scene.free()
		else:
			_course.problem.emit("The model pin-%s.glb doesn't work" % file)
	return _models[file]


## Shows part of a model, painted by the names of its materials.
func _add_model(parent: Node3D, file: String, part: String) -> MeshInstance3D:
	var mesh: Mesh = _model(file).get(part)
	if mesh == null:
		return null
	var shown := MeshInstance3D.new()
	shown.mesh = mesh
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var kinds := {"plain": PAINT, "neon": NEON, "chrome": CHROME, "skin": SKIN, "cloth": CLOTH, "hair": HAIR, "gloss": GLOSS, "screen": SCREEN, "carpet": CARPETED}
	for i in mesh.get_surface_count():
		var called := mesh.surface_get_material(i).resource_name if mesh.surface_get_material(i) else ""
		shown.set_surface_override_material(i, _look(kinds.get(called, PAINT)))
	parent.add_child(shown)
	return shown


func _meshes(from: Node) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	found.assign(from.find_children("*", "MeshInstance3D", true, false))
	return found


func _hide_meshes(from: Node) -> void:
	for each in _meshes(from):
		each.visible = false


# --- The table -----------------------------------------------------------------

func _dress_piece(id: String, piece: Piece) -> void:
	var gadget: Node = piece.get_child(0) if piece.get_child_count() else null
	match str(piece.data.get("type", "")):
		"box":
			for each in _meshes(piece):
				each.material_override = _look(FIELD) if id == "table" else _look(PAINT, WOOD.lightened(0.05))
		"bumper":
			_dress_bumper(piece)
		"cylinder":
			_dress_post(id, piece)
		"green":
			_dress_green(piece)
	match str(piece.data.get("file", "")):
		"pier_lane.gd":
			_dress_lane(id, piece)
		"pin_rail.gd":
			_dress_rail(id, piece, gadget)
		"pin_island.gd":
			for each in _meshes(piece):
				each.material_override = _look(PAINT, Color("3a1a86"), 1.05)
		"pin_booster.gd":
			_meshes(piece)[0].material_override = _look(PAINT, Color("0d0a22"), 1.0, 0.1)
		"pin_flipper.gd":
			_dress_flipper(piece, gadget)
		"pin_saucer.gd":
			_dress_saucer(piece)
		"pin_letters.gd":
			_dress_letters(piece, gadget)
		"steel_ball.gd":
			var parts := _meshes(piece)
			parts[0].material_override = _look(CHROME, Color.WHITE, 1.0, 0.0)
			parts[1].material_override = _look(CHROME, Color("8088a8"), 1.0, 0.35)
		"pin_board.gd":
			piece.visible = false
		"pin_kid.gd":
			_dress_kid(piece, gadget)


func _dress_bumper(piece: Piece) -> void:
	var shown: MeshInstance3D = piece.get_child(0).visual
	var r := piece.number("radius", 1.2)
	var half := piece.number("height", 1.6) / 2.0
	var color := piece.color("ff4fa0")
	var tools := {}
	_turned(_tool(tools, PAINT), Vector3.DOWN * half, [[r, 0.0], [r, 0.3], [r * 0.7, 0.42]], Color("c9c2d6"))
	_turned(_tool(tools, NEON), Vector3.DOWN * half, [[r * 0.68, 0.4], [r * 0.68, half * 2.0 - 0.3]], color)
	_turned(_tool(tools, NEON), Vector3.UP * half, [[r * 0.68, -0.3], [r * 0.98, -0.24], [r * 0.98, 0.0], [r * 0.8, 0.16], [r * 0.5, 0.27], [0.0, 0.32]], color.darkened(0.12))
	_hoop(_tool(tools, CHROME), Vector3.UP * (half - 0.12), r, 0.09, Color.WHITE)
	_hoop(_tool(tools, CHROME), Vector3.UP * (0.3 - half), r, 0.07, Color.WHITE)
	# A star on the cap, just clear of it.
	var star := _tool(tools, PAINT)
	star.set_color(Color("fff6e0"))
	star.set_normal(Vector3.UP)
	for i in 10:
		for k: int in [i, i + 1]:
			var far := r * (0.6 if k % 2 == 0 else 0.27)
			star.add_vertex(Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 10.0) * far + Vector3.UP * (half + 0.36))
		star.add_vertex(Vector3.UP * (half + 0.36))
	var look := _own_look(NEON, Color.WHITE)
	var made := ArrayMesh.new()
	for kind: int in tools:
		tools[kind].commit(made)
		made.surface_set_material(made.get_surface_count() - 1, look if kind == NEON else _look(kind, Color.WHITE, 1.1 if kind == PAINT else 1.0, 0.6 if kind == CHROME else 0.05))
	shown.mesh = made
	shown.material_override = null
	_bumpers.append({"shown": shown, "look": look, "lit": 0.0})


func _dress_post(id: String, piece: Piece) -> void:
	var r := piece.number("radius", 0.3)
	var half := piece.number("height", 1.6) / 2.0
	for each in _meshes(piece):
		each.material_override = _look(CHROME, Color.WHITE, 1.0, 0.05)
	var at := global_transform.affine_inverse() * piece.global_transform
	var bulb := []
	for i in 7:
		bulb.append([cos(PI * i / 12.0) * r * 1.02, sin(PI * i / 12.0) * r])
	_turned(_tool(_tools, NEON), at * Vector3(0, half, 0), bulb, PINK if id.begins_with("post") else YELLOW, 14)
	_hoop(_tool(_tools, NEON), at * Vector3(0, 0.1, 0), r, 0.06, Color.WHITE, 16)


func _dress_saucer(piece: Piece) -> void:
	var at := global_transform.affine_inverse() * piece.global_transform
	_hoop(_tool(_tools, CHROME), at * Vector3(0, 0.03, 0), 1.36, 0.06, Color.WHITE)
	_hoop(_tool(_tools, NEON), at * Vector3(0, 0.02, 0), 1.62, 0.05, piece.color("ff8a2a"))


func _dress_flipper(piece: Piece, gadget: Node) -> void:
	var color := Color("d8d2e2") if not piece.data.has("color") else piece.color("fff6e4")
	var bat := _meshes(gadget._turner)[0]
	bat.material_override = _look(PAINT, color, 1.1, 0.05)
	# A rubber round it.
	var side := 1.0 if gadget._left else -1.0
	var points := PackedVector3Array()
	for i in 19:
		var tip := i > 8 and i < 18
		var turn := PI / 2.0 + PI * (i % 9) / 8.0 + (PI if tip else 0.0)
		points.append(Vector3(side * ((gadget._long if tip else 0.0) + cos(turn) * (0.41 if tip else 0.61)), 0.75, sin(turn) * (0.41 if tip else 0.61)))
	points[18] = points[0]
	var tools := {}
	_pipe(_tool(tools, NEON), points, 0.09, Color("ff3b4a"))
	_finish_tools(gadget._turner, tools)


func _dress_lane(id: String, piece: Piece) -> void:
	var parts := _meshes(piece)
	parts = parts.filter(func(each: MeshInstance3D) -> bool: return each.get_parent() is not StaticBody3D)
	var color := Color(piece.data.sections[0][3])
	for i in parts.size():
		# Every part is there twice, once for each side.
		parts[i].visible = i % 2 == 0
		match i / 2:
			0:
				parts[i].material_override = _look(TURF) if id == "tee-ledge" else _look(PAINT, Color("241748"), 1.15, 0.08)
			1:
				parts[i].material_override = _clear(color, 0.42)
				parts[i].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			2:
				parts[i].material_override = _look(PAINT, Color("2a1a50"))
	# Chrome along the tops, neon along the foot and wire legs.
	var road: Array = piece.data.road
	var rail := piece.number("rail", 0.5)
	for side: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for i in road.size():
			var a: Array = road[maxi(0, i - 1)]
			var b: Array = road[mini(road.size() - 1, i + 1)]
			var across := Vector3(-(b[2] - a[2]), 0, b[0] - a[0]).normalized() * side
			line.append(Vector3(road[i][0], road[i][1], road[i][2]) + across * (float(road[i][3]) + 0.17))
		var top := PackedVector3Array()
		var foot := PackedVector3Array()
		for i in line.size():
			top.append(line[i] + Vector3.UP * (rail + 0.05))
			foot.append(line[i] + Vector3.DOWN * 0.02)
			if id != "tee-ledge" and i % 9 == 8 and i < line.size() - 6 and road[i][1] > 1.6:
				_pipe(_tool(_tools, CHROME), PackedVector3Array([line[i], Vector3(line[i].x, 0, line[i].z)]), 0.08, Color.WHITE)
		_pipe(_tool(_tools, CHROME), top, 0.08, Color.WHITE)
		_pipe(_tool(_tools, NEON), foot, 0.07, color)


func _dress_rail(id: String, piece: Piece, gadget: Node) -> void:
	if piece.data.get("clear", false):
		return
	var color := piece.color("d0509a")
	if id == "ramp-skirt":
		color = VIOLET.darkened(0.3)
	for each in _meshes(gadget):
		var body := each.get_parent()
		if body.is_in_group("steel_goes_through"):
			each.material_override = _clear(color, 0.07)
			each.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif body == gadget._body:
			each.material_override = _wall(color, 1.18)
		else:
			each.material_override = _wall(color.darkened(0.35), 1.1)
	if id == "ramp-skirt" or id.ends_with("-in") or id.ends_with("-out"):
		return
	# A lit rubber along the top and a chrome post at each end. On the wall's own body, so
	# that they sink with a gate.
	var high := piece.number("high", 1.6)
	var tools := {}
	var line := PackedVector3Array()
	for point: Array in piece.data.points:
		line.append(Vector3(point[0], (float(point[2]) if point.size() > 2 else high) + 0.04, point[1]))
	_pipe(_tool(tools, NEON), line, 0.11, color)
	var pane := piece.number("pane", 0.0)
	if pane > 0.0:
		var top := PackedVector3Array()
		for point in line:
			top.append(Vector3(point.x, pane, point.z))
		_pipe(_tool(tools, CHROME), top, 0.05, Color.WHITE)
	for point: Vector3 in [line[0], line[-1]]:
		_turned(_tool(tools, CHROME), Vector3(point.x, 0, point.z), [[0.24, 0.0], [0.24, point.y + 0.16], [0.0, point.y + 0.26]], Color.WHITE, 14)
	_finish_tools(gadget._body, tools)


func _dress_letters(piece: Piece, gadget: Node) -> void:
	_word = gadget
	gadget._row.visible = false
	var word := str(piece.data.get("word", "LUCKY"))
	var row: Array = piece.data.row
	var sign := Node3D.new()
	add_child(sign)
	sign.position = Vector3(row[0], 5.15, row[1])
	sign.rotation_degrees.y = row[2]
	for i in gadget._spinners.size():
		var plate: Node3D = gadget._spinners[i].plate
		var looks := [_own_look(NEON, LETTERS[i % 5], 0.24)]
		for each in plate.get_children():
			if each is Label3D:
				each.visible = false
				var letter := _add_model(plate, "letters", word[i])
				if letter:
					letter.transform = each.transform
					letter.position.z *= 1.5
					letter.material_override = looks[0]
			elif each is MeshInstance3D:
				each.material_override = _look(PAINT, Color("241748"), 1.2, 0.08)
		for each in _meshes(plate.get_parent()):
			if each.mesh is CylinderMesh:
				each.material_override = _look(CHROME, Color.WHITE, 1.0, 0.05)
		var lamp := _add_model(sign, "letters", word[i])
		if lamp:
			lamp.position = Vector3((i - (word.length() - 1) / 2.0) * 2.45, 0, 0.12)
			lamp.scale = Vector3(2.4, 2.4, 1.0)
			lamp.material_override = looks[0]
		_letters.append({"looks": looks})
	# The board they are on, over the gap.
	var tools := {}
	_box(_tool(tools, PAINT), Vector3(-6.4, -1.8, -0.15), Vector3(6.4, 1.8, 0.0), Color("0c051e"))
	for high: float in [-1.8, 1.8]:
		_pipe(_tool(tools, CHROME), PackedVector3Array([Vector3(-6.5, high, -0.07), Vector3(6.5, high, -0.07)]), 0.14, Color.WHITE)
	for side: float in [-6.5, 6.5]:
		_pipe(_tool(tools, CHROME), PackedVector3Array([Vector3(side, 2.0, -0.07), Vector3(side, -5.1, -0.07)]), 0.15, Color.WHITE, 10)
	_finish_tools(sign, tools)


func _dress_green(piece: Piece) -> void:
	for each in piece.find_children("*", "CSGBox3D", true, false):
		each.material = _look(TURF)
	_hide_meshes(piece)
	# A flag you can see from the far end.
	var cup: Array = piece.data.get("cup", [0, 0])
	var foot := Vector3(cup[0], piece.size(Vector3(18, 1.2, 16)).y, cup[1])
	var tools := {}
	_pipe(_tool(tools, NEON), PackedVector3Array([foot + Vector3.DOWN * 0.9, foot + Vector3.UP * 9.0]), 0.09, Color.WHITE, 8)
	_finish_tools(piece, tools)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	cloth.set_normal(Vector3.BACK)
	for corner: Vector3 in [Vector3(0, 9, 0), Vector3(4.6, 7.5, 0), Vector3(0, 6, 0)]:
		cloth.add_vertex(foot + corner)
	Build.mesh(piece, cloth.commit(), Vector3.ZERO, _look(NEON, Color("20ff50"), 1.0, 0.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- What it is built into -----------------------------------------------------

func _build_cabinet() -> void:
	var paint := _tool(_tools, PAINT)
	var chrome := _tool(_tools, CHROME)
	var neon := _tool(_tools, NEON)
	_box(paint, Vector3(-EDGE, -14, TOP + 0.5), Vector3(EDGE, -1.3, FOOT + 0.3), WOOD)
	_box(paint, Vector3(-EDGE, -1.3, FOOT + 0.02), Vector3(EDGE, -0.05, FOOT + 0.3), WOOD)
	var bulbs: Array[Transform3D] = []
	for side: float in [-1.0, 1.0]:
		var one := PINK if side < 0.0 else CYAN
		var two := CYAN if side < 0.0 else PINK
		_box(paint, Vector3(minf(side * 21.42, side * EDGE), -1.3, TOP), Vector3(maxf(side * 21.42, side * EDGE), 2.4, FOOT + 0.3), WOOD)
		_box(chrome, Vector3(minf(side * 19.95, side * 23.1), 2.42, TOP), Vector3(maxf(side * 19.95, side * 23.1), 2.62, FOOT + 0.4), Color.WHITE)
		_pipe(neon, PackedVector3Array([Vector3(side * 19.9, 1.95, FOOT), Vector3(side * 19.9, 1.95, TOP + 1.0)]), 0.1, one)
		_pipe(neon, PackedVector3Array([Vector3(side * 19.94, 0.3, FOOT), Vector3(side * 19.94, 0.3, TOP + 1.0)]), 0.06, two)
		for i in 41:
			bulbs.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.42), Vector3(side * 23.1, -3.2, FOOT - 3.0 - i * 3.9)))
		var name_ := _add_model(self, "letters", "side")
		if name_:
			name_.position = Vector3(side * 23.15, -8.2, -38)
			name_.rotation.y = side * PI / 2.0
			name_.material_override = _look(NEON, one)
		for far: float in [FOOT - 4.0, TOP + 4.0]:
			var top := Vector3(side * 19.0, -14, far)
			var foot := to_local(Vector3(side * 21.0, CARPET, to_global(top).z))
			_pipe(chrome, PackedVector3Array([top, foot]), 1.6, Color("b8bccc"), 12)
	_pipe(neon, PackedVector3Array([Vector3(-20, -0.35, FOOT + 0.36), Vector3(20, -0.35, FOOT + 0.36)]), 0.12, YELLOW)
	_add_bulbs(bulbs)
	# Level ground round the green, up to the backglass.
	var green: Piece = _course.pieces.get("green")
	if green == null:
		return
	var level := {}
	var holder := Node3D.new()
	holder.top_level = true
	add_child(holder)
	var high := green.position.y + 1.2
	var back := green.position.z - 9.0
	for side: float in [-1.0, 1.0]:
		_box(_tool(level, PAINT), Vector3(minf(side * 11.62, side * EDGE), high - 26.0, back), Vector3(maxf(side * 11.62, side * EDGE), high + 0.5, green.position.z + 7.0), WOOD)
		_pipe(_tool(level, NEON), PackedVector3Array([Vector3(side * 11.1, high + 1.86, green.position.z + 7.6), Vector3(side * 11.1, high + 1.86, back + 1.6)]), 0.13, LIME)
	_box(_tool(level, PAINT), Vector3(-11.62, high - 26.0, back), Vector3(11.62, high - 1.25, green.position.z + 7.0), WOOD)
	_pipe(_tool(level, NEON), PackedVector3Array([Vector3(-11.1, high + 3.08, back + 1.1), Vector3(11.1, high + 3.08, back + 1.1)]), 0.13, LIME)
	_finish_tools(holder, level)


## Bulbs that light up in turn, a third of the way round from one to the next.
func _add_bulbs(places: Array[Transform3D], level := false) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = Build.sphere_mesh(1.0, 8)
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		many.set_instance_color(i, [YELLOW, Color("fff6e0"), PINK][i % 3])
		many.set_instance_custom_data(i, Color(i / 3.0, 0, 0))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = _look(BULB)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shown.top_level = level
	add_child(shown)


func _build_backglass() -> void:
	var piece: Piece = _course.pieces.get("backglass")
	if piece == null:
		return
	var holder := Node3D.new()
	holder.top_level = true
	add_child(holder)
	var foot := piece.global_position
	var front := foot.z + 0.95
	var quad := QuadMesh.new()
	quad.size = Vector2(44.8, 26.2)
	var glass := Build.mesh(holder, quad, Vector3(foot.x, foot.y + 13.9, front), _made_of(LOOK, {"kind": SCREEN, "base": Color.WHITE, "power": 0.92, "rough": 0.1, "art": _pictures.backglass}))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tools := {}
	_box(_tool(tools, PAINT), foot + Vector3(-24, -24, -8), foot + Vector3(24, 28.6, 0.8), WOOD)
	var corners := PackedVector3Array()
	for corner: Vector2 in [Vector2(-22.6, 0.6), Vector2(-22.6, 27.2), Vector2(22.6, 27.2), Vector2(22.6, 0.6), Vector2(-22.6, 0.6)]:
		corners.append(Vector3(foot.x + corner.x, foot.y + corner.y, front + 0.1))
	for i in 4:
		_pipe(_tool(tools, CHROME), PackedVector3Array([corners[i], corners[i + 1]]), 0.3, Color.WHITE, 8)
	_finish_tools(holder, tools)
	var bulbs: Array[Transform3D] = []
	var edge := [Vector2(-23.4, 0), Vector2(-23.4, 28), Vector2(23.4, 28), Vector2(23.4, 0)]
	for i in 3:
		var count := int(edge[i].distance_to(edge[i + 1]) / 1.5)
		for k in count:
			var at: Vector2 = edge[i].lerp(edge[i + 1], float(k) / count)
			bulbs.append(Transform3D(Basis.from_scale(Vector3.ONE * 0.36), Vector3(foot.x + at.x, foot.y + at.y, front)))
	_add_bulbs(bulbs, true)


func _fill_arcade() -> void:
	var shown := _add_model(self, "arcade", "arcade")
	if shown:
		shown.top_level = true


# --- The kid -------------------------------------------------------------------

func _dress_kid(piece: Piece, gadget: Node) -> void:
	if _model("kid").is_empty():
		return
	var big := 1.6
	_hide_meshes(gadget)
	var head := _add_model(gadget._head, "kid", "head")
	head.scale = Vector3.ONE * big
	var body := _add_model(gadget, "kid", "body")
	body.position = gadget._head.position
	body.scale = Vector3.ONE * big
	var sleeves := SurfaceTool.new()
	sleeves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var hand := _add_model(gadget._hands[i], "kid", "hand")
		hand.position = Vector3(side * 5.5, -2.3, -2.5)
		# The model is a left hand.
		hand.scale.x = -side
		var curve := Curve3D.new()
		for each: Array in [[Vector3(side * 17, -8, 72), Vector3(side * 8, -5, 0)], [Vector3(side * 37, -17, 46), Vector3(side * 1, 1, -12)], [Vector3(side * 28.6, -5, 5.5), Vector3(side * -2, 2, -5)]]:
			curve.add_point(each[0], -each[1], each[1])
		_pipe(sleeves, curve.tessellate_even_length(4, 3.0), 3.9, Color("2f6cff"), 16)
	var arms := Build.mesh(gadget, sleeves.commit(), Vector3.ZERO, _look(CLOTH))
	arms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
