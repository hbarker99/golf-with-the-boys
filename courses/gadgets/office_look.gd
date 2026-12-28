extends Node3D
## The finished look of an office hole: smooth, warm, chunky toys, like Kevin. It only
## changes how things look, never how they play, and nothing it adds can be hit. For the
## plain blocks, set `"on": false` on this piece.
##
## `model` is a file in courses/models, made by tools/models/office_*.py. Each mesh in it is
## named after the piece it belongs to, takes the place of that piece's plain blocks and
## moves with it. `desk--lid` belongs to a part of the piece's gadget, its `_lid`, and
## `desk--keys-12` to one in a list of them. `room` belongs to nobody.
## `paint` gives pieces that keep their own shape a new coat: {"id": ["paper", "fff6e0", 0.8]}.
## An id ending in * covers every piece that starts like that. `hide` lists plain scenery
## that has no model of its own. `window` is where the daylight comes in, for the shine on
## things: [x, lowest, highest, z of the first one, metres between them], or [] for none.

const KINDS := ["vinyl", "glow", "wood", "cloth", "paper", "check", "steel"]

## Colours are mixed as they are on screen. A model's colours are painted on its corners,
## with the soft shadows already in them, and how rough it is goes in the fourth number.
const LOOK := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
uniform vec4 base : source_color = vec4(1.0);
uniform int kind = 0;
uniform float rough = 1.0;
uniform vec4 window = vec4(0.0);
uniform float every = 42.0;
uniform float has_window = 0.0;
uniform vec3 above : source_color = vec3(0.60, 0.63, 0.66);
uniform vec3 below : source_color = vec3(0.52, 0.42, 0.36);
varying vec3 world;
varying vec3 facing;
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
// The row of tall windows, as something shiny would show it.
float panes(vec3 p, vec3 d, float blur) {
	if (has_window < 0.5 || d.x * (window.x - p.x) < 0.03 * abs(window.x - p.x)) { return 0.0; }
	vec3 q = p + d * (window.x - p.x) / d.x;
	float along = (q.z - window.w) / every;
	float in_one = abs(fract(along + 0.5) - 0.5) * every;
	float edge = 1.0 + blur * 34.0;
	float wide = 1.0 - smoothstep(14.0 - edge, 14.0 + edge, in_one);
	wide *= smoothstep(0.4, 1.4 + blur * 6.0, in_one);
	return wide * smoothstep(window.y - edge, window.y + edge, q.y) * (1.0 - smoothstep(window.z - edge, window.z + edge, q.y));
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - world);
	n = dot(n, eye) < 0.0 ? -n : n;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 color = base.rgb * COLOR.rgb;
	float dull = clamp(rough * COLOR.a, 0.05, 1.0);
	float skim = pow(1.0 - max(0.0, dot(n, eye)), 4.0);
	vec2 flat_at = abs(n.y) > 0.6 ? world.xz : vec2(world.x + world.z, world.y);
	float fine = clamp(1.0 - length(fwidth(world)) * 5.0, 0.0, 1.0);
	float coat = 0.10 + 0.55 * skim;
	if (kind == 1) {
		ALBEDO = vec3(0.0);
		EMISSION = color * COLOR.a * 10.0 * rough;
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
	} else {
		if (kind == 2) {
			// Golden oak: long soft streaks, and finer ones close up.
			float grain = noise(world.xz * vec2(0.10, 1.5)) * 0.6 + noise(world.xz * vec2(0.22, 5.0) + 9.0) * 0.4;
			grain += (noise(world.xz * vec2(0.9, 21.0)) - 0.5) * 0.35 * fine;
			color *= mix(vec3(0.93, 0.87, 0.80), vec3(1.05, 1.05, 1.04), smoothstep(0.2, 0.8, grain));
			coat = 0.07 + 0.32 * skim;
		} else if (kind == 3) {
			color *= 0.90 + 0.12 * noise(flat_at * 0.35) + 0.16 * (noise(flat_at * 4.0) - 0.5) * fine;
			coat = 0.0;
		} else if (kind == 4) {
			color *= 0.90 + 0.04 * (noise(flat_at * 9.0) - 0.5) * fine;
			coat *= 0.25;
		} else if (kind == 5) {
			// Greaseproof paper, in one-metre squares.
			vec2 square = floor(world.xz + 0.001);
			color = mix(color, vec3(1.0, 0.80, 0.85), mod(square.x + square.y, 2.0) * 0.8) * 0.92;
			coat *= 0.3;
		} else {
			// The least bit uneven, like something painted by hand.
			color *= 0.975 + 0.05 * noise(flat_at * 0.6);
		}
		// So that white things don't burn out in the sun.
		color *= 1.0 - 0.14 * smoothstep(0.6, 0.95, dot(color, vec3(0.3, 0.6, 0.1)));
		vec3 back = reflect(-eye, n);
		vec3 room = mix(below, above, smoothstep(-0.7, 0.8, n.y));
		vec3 seen = mix(vec3(0.42, 0.30, 0.20), vec3(0.50, 0.70, 0.70), smoothstep(-0.3, 0.5, back.y));
		float light = panes(world, back, dull);
		if (kind == 6) {
			ALBEDO = color * 0.25;
			EMISSION = color * (seen * 0.9 + vec3(1.0, 0.93, 0.76) * (light + 0.12));
			SPECULAR = 0.8;
		} else {
			ALBEDO = color;
			EMISSION = color * room + (seen * 0.35 + vec3(1.0, 0.92, 0.74) * light * 1.3) * coat * (1.0 - dull * 0.85);
			SPECULAR = 0.55 * (1.0 - dull * 0.8);
		}
		ROUGHNESS = max(dull, 0.18);
	}
}
"""

const GLASS := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.35 + vec3(0.4) * pow(edge, 3.0);
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	ALPHA = clamp(COLOR.a * 0.7 + 0.5 * pow(edge, 2.5), 0.0, 0.85);
}
"""

static var _shaders := {}

var _course: Course
var _data := {}
## The meshes for each piece, by its id: pairs of the part's name and the mesh.
var _models := {}
var _looks := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_data = piece.data


func _ready() -> void:
	if not _data.get("on", true):
		return
	_load()
	# Pieces are built again when somebody moves them.
	_course.child_entered_tree.connect(func(node: Node) -> void: _dress.call_deferred(node))
	_dress_all.call_deferred()


func _dress_all() -> void:
	for each in _course.get_children():
		_dress(each)


func _load() -> void:
	var path := _course.gadget_folder.path_join("../models/%s.glb" % _data.get("model", "")).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		_course.problem.emit("The model %s doesn't work" % path.get_file())
		return
	var scene := document.generate_scene(state)
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var name_parts := str(each.name).split("--")
		var part := name_parts[1] if name_parts.size() > 1 else ""
		for i in each.mesh.get_surface_count():
			each.mesh.surface_set_material(i, look(each.mesh.surface_get_material(i).resource_name.trim_prefix("=")))
		if name_parts[0] == "room":
			var shown := _show(self, each.mesh)
			if part != "":
				shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			_models.get_or_add(name_parts[0], []).append([part, each.mesh])
	scene.free()


func _show(on: Node3D, mesh: Mesh) -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = mesh
	made.set_meta("office", true)
	on.add_child(made)
	return made


## A coat of paint, shared by everything that has the same one.
func look(kind: String, color := Color.WHITE, rough := 1.0) -> ShaderMaterial:
	var key := [kind, color, rough]
	if not _looks.has(key):
		var made := ShaderMaterial.new()
		var code := GLASS if kind == "glass" else LOOK
		if not _shaders.has(code):
			_shaders[code] = Shader.new()
			_shaders[code].code = code
		made.shader = _shaders[code]
		if kind != "glass":
			made.set_shader_parameter("base", color)
			made.set_shader_parameter("kind", maxi(0, KINDS.find(kind)))
			made.set_shader_parameter("rough", rough)
			var window: Array = _data.get("window", [])
			if window.size() == 5:
				made.set_shader_parameter("has_window", 1.0)
				made.set_shader_parameter("window", Vector4(window[0], window[1], window[2], window[3]))
				made.set_shader_parameter("every", window[4])
		_looks[key] = made
	return _looks[key]


func _dress(what: Variant) -> void:
	if not is_instance_valid(what) or not what is Piece or not is_inside_tree() or what.is_ancestor_of(self):
		return
	var piece: Piece = what
	for id: String in _data.get("hide", []):
		if _covers(id, piece.id):
			piece.visible = false
			return
	var coat: Array = []
	for id: String in _data.get("paint", {}):
		if _covers(id, piece.id):
			coat = _data.paint[id]
	var gadget := piece.get_child(0) as Node3D if piece.get_child_count() > 0 else null
	var file := str(piece.data.get("file", ""))
	var shapes := piece.find_children("*", "GeometryInstance3D", true, false)
	if file == "kevin.gd":
		_repaint(shapes)
	elif _models.has(piece.id) or not coat.is_empty():
		for shape: GeometryInstance3D in shapes:
			if shape.has_meta("office") or shape.is_in_group("lamp"):
				continue
			if shape is Label3D and shape.get_parent().get_class() == "Node3D":
				# What is written on a screen.
				continue
			# Of these, only the slab with the sloping sides stays.
			var stays := true
			if file in ["laptop.gd", "keyboard.gd"]:
				stays = shape is MeshInstance3D and shape.mesh is ArrayMesh and shape.get_parent().get_class() == "StaticBody3D"
			if not coat.is_empty() and stays and not shape is Label3D:
				var paint := look(str(coat[0]), Color(str(coat[1])), float(coat[2]) if coat.size() > 2 else 0.6)
				if shape is CSGPrimitive3D:
					# The cup in a green stays dark.
					if not shape is CSGCylinder3D:
						shape.set("material", paint)
				elif piece.data.get("type") == "green":
					_repaint([shape])
				else:
					shape.material_override = paint
			elif shape is MeshInstance3D:
				# Not hidden, because a model may be about to hang on it.
				shape.mesh = null
			else:
				shape.visible = false
	for each: Array in _models.get(piece.id, []):
		var on: Node3D = piece if each[0] == "" else _part(gadget, each[0])
		if on and not on.get_children().any(func(old: Node) -> bool: return old.has_meta("office")):
			_show(on, each[1])


func _part(gadget: Node3D, part: String) -> Node3D:
	if gadget == null:
		return null
	var words := part.split("-")
	var found: Variant = gadget.get("_" + words[0])
	if words.size() > 1:
		return found[int(words[1])] if found is Array and int(words[1]) < found.size() else null
	return found


func _covers(id: String, other: String) -> bool:
	return other.begins_with(id.trim_suffix("*")) if id.ends_with("*") else id == other


## Gives something that already looks right the same light as everything else.
func _repaint(shapes: Array) -> void:
	for shape: GeometryInstance3D in shapes:
		if not shape is MeshInstance3D or shape.mesh == null:
			continue
		var over := shape.material_override as StandardMaterial3D
		if over:
			if over.albedo_color.a >= 1.0:
				shape.material_override = look("vinyl", over.albedo_color, over.roughness * 0.8)
			continue
		for i in (shape.mesh as Mesh).get_surface_count():
			var old := (shape.mesh as Mesh).surface_get_material(i) as StandardMaterial3D
			if old:
				shape.set_surface_override_material(i, look("vinyl", old.albedo_color, clampf(old.roughness, 0.25, 0.9)))
