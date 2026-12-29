extends Node3D
## The finished look of the castle dungeon: moonlight upstairs, candles, water and centuries of
## lost golf balls below. It hides the plain blocks of `tower` and `folk` and draws the same
## shapes properly. It touches nothing you can hit: set "on": false to get the plain blocks back.
##
## models/lincoln-dungeon.glb has both rooms in it. Their light is in textures/, worked out by
## Blender, so after moving anything make them again: see
## hole-ideas/lincoln-castle/dungeon/look/ in the project folder.

const FLOOR := -17.0
## The lights are saved as square roots, with this as the brightest.
const BRIGHTEST := 6.0
## How many metres one picture of each stone covers.
const STONES := {"wall": Vector2(9.6, 8.8), "ring": Vector2(9.2, 6.2), "ringd": Vector2(9.2, 6.2), "flag": Vector2(13.6, 10.4), "rib": Vector2(4, 4)}
const TINTS := {"wood": Color("8a5f38"), "iron": Color("2c2c30"), "wax": Color("f0d7a2")}
const MIRRORED := ["side0", "side1", "side2", "side3", "half0", "half1", "half2", "half3", "vault", "well", "ladder", "flames"]
const DOWN := ["side0", "side1", "side2", "side3", "half0", "half1", "half2", "half3", "vault", "well", "ladder", "dry"]
## The green's block goes far below the water. Whatever of it would be seen through the water
## instead of through the hole isn't drawn, or it hangs there upside down in the reflections.
const DRY := """
	if (world.y < level) {
		vec3 eye = CAMERA_POSITION_WORLD;
		vec3 through = eye + (world - eye) * (level - eye.y) / (world.y - eye.y);
		if (through.x < edges.x || through.z < edges.y || through.x > edges.z || through.z > edges.w) {
			discard;
		}
	}
"""
const CUP := """
shader_type spatial;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = vec3(0.024, 0.028, 0.037);
	ROUGHNESS = 0.9;
}
"""
const HEAP := 5.2
const HEAP_HIGH := 2.6
const HEAP_TOP := 0.3
const LINES := ["I've just done that bit.", "Every day, this.", "Mind the hole.", "Is that yours?", "Another one.", "They said it was a guarding job."]

const LIT := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec2 covers = vec2(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float shaded = 0.0;
uniform float glow = 0.0;
void fragment() {
	vec3 own = texture(picture, UV / covers).rgb * tint.rgb;
	vec3 lit = texture(light, UV2).rgb;
	lit = lit * lit * 6.0;
	vec3 all = 1.0 - exp(-own * (lit * 1.25 + vec3(0.030, 0.034, 0.045)) * 2.0);
	all += own * glow;
	// The floors keep a little for the lamps, so that balls and people throw a shadow.
	ALBEDO = all * shaded;
	EMISSION = all * (1.0 - shaded);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
## The same light on real stone: `relief` is how high it stands. The light in the picture has no way it comes from, so that
## is taken from where on the stone it gets brighter. Damp stone shines a little when you look along it.
const WORN := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D light : filter_linear, repeat_disable;
uniform vec2 covers = vec2(1.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform float shaded = 0.0;
uniform float deep = 0.13;
uniform float damp = 1.0;
const vec3 GREY = vec3(0.3, 0.59, 0.11);
vec3 lit_at(vec2 on) {
	vec3 lit = texture(light, on).rgb;
	return lit * lit * 6.0;
}
void fragment() {
	vec2 on = UV / covers;
	vec3 to_right = dFdx(VERTEX);
	vec3 to_below = dFdy(VERTEX);
	vec2 across = dFdx(UV);
	vec2 down = dFdy(UV);
	vec3 r1 = cross(to_below, NORMAL);
	vec3 r2 = cross(NORMAL, to_right);
	float size = dot(to_right, r1);
	size = abs(size) < 0.00000001 ? 0.00000001 : size;
	vec3 along_u = (r1 * across.x + r2 * down.x) / size;
	vec3 along_v = (r1 * across.y + r2 * down.y) / size;
	float lod = max(log2(max(max(length(across / covers), length(down / covers)) * 1024.0, 0.001)), 0.0);
	float near = 1.0 - smoothstep(1.5, 4.0, lod);
	vec2 e = vec2(1.2 * exp2(lod)) / 1024.0;
	vec2 rise = vec2(textureLod(relief, on + vec2(e.x, 0.0), lod).r - textureLod(relief, on - vec2(e.x, 0.0), lod).r,
			textureLod(relief, on + vec2(0.0, e.y), lod).r - textureLod(relief, on - vec2(0.0, e.y), lod).r) / (2.0 * e * covers);
	vec3 lean = (along_u * rise.x + along_v * rise.y) * deep * near;
	vec3 out_ = normalize(NORMAL - lean);
	// A step of 0.7 metres both ways over the stone, on the picture of the light.
	vec2 right_ = dFdx(UV2) / max(length(to_right), 0.00001) * 0.7;
	vec2 below_ = dFdy(UV2) / max(length(to_below), 0.00001) * 0.7;
	vec3 lit = lit_at(UV2);
	float here = dot(lit, GREY) + 0.02;
	float to_r = clamp((dot(lit_at(UV2 + right_), GREY) - dot(lit_at(UV2 - right_), GREY)) / here, -1.0, 1.0);
	float to_b = clamp((dot(lit_at(UV2 + below_), GREY) - dot(lit_at(UV2 - below_), GREY)) / here, -1.0, 1.0);
	vec3 from = to_right / max(length(to_right), 0.00001) * to_r + to_below / max(length(to_below), 0.00001) * to_b;
	// A bit from above as well, so that nothing is quite flat.
	from += (VIEW_MATRIX * vec4(0.0, 0.35, 0.0, 0.0)).xyz;
	from -= NORMAL * dot(from, NORMAL);
	vec3 way = normalize(NORMAL * 0.9 + from);
	lit *= clamp(dot(out_, way) / max(dot(NORMAL, way), 0.2), 0.15, 1.9);
	vec3 own = texture(picture, on).rgb * tint.rgb;
	float height = mix(0.55, texture(relief, on).r, near);
	own *= mix(0.80, 1.06, smoothstep(0.1, 0.62, height));
	vec3 all = own * (lit * 1.25 + vec3(0.030, 0.034, 0.045)) * 2.35;
	float edge = pow(1.0 - clamp(dot(out_, VIEW), 0.0, 1.0), 4.0);
	float spot = pow(max(dot(out_, normalize(way + VIEW)), 0.0), 40.0);
	all += lit * damp * smoothstep(0.35, 0.7, height) * (edge * 0.35 + spot * 0.10);
	all = 1.0 - exp(-all);
	ALBEDO = all * shaded;
	EMISSION = all * (1.0 - shaded);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""
## A flame is a square with all its corners in one place. This opens it out towards the camera.
const FLAME := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float upside = 1.0;
varying float own;
void vertex() {
	own = UV2.y * 40.0;
	vec4 middle = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, upside, 0.0, 0.0)).xyz);
	vec3 side = normalize(cross(up, middle.xyz));
	middle.xyz += (side * (UV.x - 0.5) * 2.6 + up * ((1.0 - UV.y) * 2.6 - 0.85)) * UV2.x;
	POSITION = PROJECTION_MATRIX * middle;
}
void fragment() {
	vec2 at = vec2((UV.x - 0.5) * 2.6, (1.0 - UV.y) * 2.6 - 0.85);
	float wave = sin(TIME * 7.0 + own) * 0.5 + sin(TIME * 12.7 + own * 1.7) * 0.5;
	at.x += wave * 0.045 * max(0.0, at.y + 0.1);
	float tall = 0.92 + 0.07 * wave;
	float up = clamp(at.y / tall, 0.0, 1.0);
	float wide = 0.21 * sqrt(max(0.0, up * 1.6 + 0.05)) * pow(max(0.0, 1.0 - up), 0.75) * 1.75;
	float body = smoothstep(wide + 0.035, wide - 0.05, abs(at.x)) * step(0.0, at.y) * step(at.y, tall);
	float core = smoothstep(0.32, 0.0, length((at - vec2(0.0, 0.24)) * vec2(2.4, 1.0)));
	float halo = pow(max(0.0, 1.0 - length(at - vec2(0.0, 0.32)) / 1.12), 2.6) * (0.30 + 0.04 * wave);
	ALBEDO = vec3(1.0, 0.60, 0.20) * body + vec3(1.0, 0.9, 0.7) * core * 0.6 + vec3(1.0, 0.50, 0.17) * halo;
}
"""
## Light that hangs in the air: `UV.x` across it, `UV.y` from the far end to the window.
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float strong = 0.16;
void fragment() {
	float side = smoothstep(0.0, 0.42, UV.x) * smoothstep(1.0, 0.58, UV.x);
	ALBEDO = vec3(0.52, 0.70, 1.0) * side * UV.y * strong;
}
"""
const SHAFT := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = vec3(0.50, 0.68, 1.0) * face * face * (0.25 + 0.75 * (1.0 - UV.y)) * 0.17;
}
"""
## The lost balls: moonlight from right above, and candles all round.
const BALLS := """
shader_type spatial;
render_mode unshaded;
varying vec3 paint;
varying vec3 way;
varying float out_;
void vertex() {
	paint = INSTANCE_CUSTOM.rgb;
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	out_ = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz);
}
void fragment() {
	vec3 up = normalize(way);
	float moon = max(0.0, up.y) * smoothstep(5.4, 2.6, out_);
	float side = 0.55 + 0.45 * up.y;
	vec3 lit = vec3(0.60, 0.74, 1.0) * moon * 1.05 + vec3(1.0, 0.60, 0.28) * (0.20 + 0.34 * side) + vec3(0.05);
	float shine = pow(max(0.0, dot(normalize(VIEW), NORMAL)), 6.0) * 0.06;
	ALBEDO = 1.0 - exp(-paint * lit * 1.5) + shine;
}
"""
const PAINTED := """
shader_type spatial;
uniform float glow = 0.0;
void fragment() {
	vec3 own = pow(COLOR.rgb, vec3(0.62));
	ALBEDO = own;
	EMISSION = own * glow;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
"""

## Both rooms, for each kind of stone.
static var _both := {}
static var _folk := {}
static var _pictures := {}
static var _shaders := {}
static var _flame_mesh: ArrayMesh

var _course: Course
var _on := true
## "worn" is real stone with joints you can see into. Otherwise it's painted.
var _stone := ""
var _rooms := {}
var _deep := 0.05
var _people: Node3D
var _speech: Label3D
var _spoken := -9.0
var _said := 0
var _known := 0
var _hidden: Array[MeshInstance3D] = []
var _head: Node3D
var _snout: Node3D


static func paint(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	var made := ShaderMaterial.new()
	made.shader = _shaders[code]
	return made


## A single flame, for something that moves. `under` is for its reflection.
static func flame(on: Node3D, at: Vector3, size: float, under := false) -> MeshInstance3D:
	if _flame_mesh == null:
		_flame_mesh = ArrayMesh.new()
		var lists := []
		lists.resize(Mesh.ARRAY_MAX)
		lists[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		lists[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
		lists[Mesh.ARRAY_TEX_UV2] = PackedVector2Array([Vector2(0.55, 0.3), Vector2(0.55, 0.3), Vector2(0.55, 0.3), Vector2(0.55, 0.3)])
		lists[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
		_flame_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lists)
		_flame_mesh.custom_aabb = AABB(Vector3(-1, -1, -1) * 0.8, Vector3.ONE * 1.6)
	var look := paint(FLAME)
	look.set_shader_parameter("upside", -1.0 if under else 1.0)
	look.render_priority = -2 if under else 1
	var shown := Build.mesh(on, _flame_mesh, at, look)
	shown.scale = Vector3.ONE * size
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shown


func setup(piece: Piece) -> void:
	_course = piece.course
	_on = bool(piece.data.get("on", true))
	_stone = str(piece.data.get("stone", ""))


func _ready() -> void:
	set_process(false)
	if _on:
		# The rest of the course is still being built.
		_dress.call_deferred()


func _dress() -> void:
	if not is_inside_tree():
		return
	var tower := _course.pieces.get("tower") as Piece
	_people = null
	var folk := _course.pieces.get("folk") as Piece
	if tower == null or not _read():
		_course.problem.emit("The finished dungeon's files are missing, so it stays plain")
		return
	if _course.pieces.has("lake"):
		_deep = _course.pieces.lake.number("deep", 0.05)
	_hide(tower)
	_put_up()
	_beams()
	_heap()
	if folk and folk.get_child_count() > 0:
		_people = folk.get_child(folk.get_child_count() - 1) as Node3D
		for each: Node in folk.get_children():
			if "_guard" in each:
				_people = each
		_dress_folk()
	_turf()


func _hide(piece: Piece) -> void:
	for each: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		each.visible = false


static func _model(path: String) -> Dictionary:
	var found := {}
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return found
	var made := document.generate_scene(state)
	for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		found[str(each.name)] = each.mesh
	made.free()
	return found


static func _picture(path: String) -> ImageTexture:
	if not _pictures.has(path):
		var read := Image.new()
		if not FileAccess.file_exists(path) or read.load(path) != OK:
			return null
		read.generate_mipmaps()
		_pictures[path] = ImageTexture.create_from_image(read)
	return _pictures[path]


func _read() -> bool:
	var models := _course.gadget_folder.path_join("../models").simplify_path()
	var textures := _course.gadget_folder.path_join("../textures").simplify_path()
	if _folk.is_empty():
		_folk = _model(models.path_join("lincoln-dungeon-folk.glb"))
	_rooms = _both.get(_stone, {})
	if not _rooms.is_empty():
		return not _folk.is_empty()
	var rooms := _model(models.path_join("lincoln-dungeon.glb"))
	if rooms.is_empty():
		return false
	if rooms.has("ladder"):
		rooms.ladder = _lean(rooms.ladder)
	for called: String in rooms:
		var shape: Mesh = rooms[called]
		if called == "flames":
			continue
		var light := _picture(textures.path_join("lincoln-dungeon-light-%s.webp" % ("down" if called in DOWN else "up")))
		if light == null:
			return false
		for i in shape.get_surface_count():
			var stone := str(shape.surface_get_material(i).resource_name)
			var look := paint(LIT)
			look.set_shader_parameter("light", light)
			if _stone == "worn" and (STONES.has(stone) or stone == "wood"):
				look = paint(WORN)
				look.set_shader_parameter("light", light)
			if _stone == "worn" and stone == "wood":
				look.set_shader_parameter("picture", _picture(textures.path_join("lincoln-new-wood.webp")))
				look.set_shader_parameter("relief", _picture(textures.path_join("lincoln-new-wood-height.webp")))
				look.set_shader_parameter("covers", Vector2(5.0, 1.6))
				look.set_shader_parameter("deep", 0.05)
				look.set_shader_parameter("damp", 0.3)
			if STONES.has(stone):
				var kind := "ring" if stone == "ringd" else stone
				var picture := _picture(textures.path_join(("lincoln-new-dungeon-%s.webp" if _stone == "worn" and stone != "rib" else "lincoln-dungeon-%s.webp") % kind))
				if _stone == "worn" and stone == "rib":
					picture = _picture(textures.path_join("lincoln-new-limestone-dressed.webp"))
					look.set_shader_parameter("relief", _picture(textures.path_join("lincoln-new-render-height.webp")))
					look.set_shader_parameter("tint", Color("c8b594"))
				elif _stone == "worn":
					look.set_shader_parameter("relief", _picture(textures.path_join("lincoln-new-dungeon-%s-height.webp" % kind)))
					look.set_shader_parameter("deep", 0.13 if kind == "wall" else 0.09)
				if picture == null:
					return false
				look.set_shader_parameter("picture", picture)
				look.set_shader_parameter("covers", STONES[stone])
			if stone == "ringd":
				look.set_shader_parameter("tint", Color("9c948c"))
			elif stone == "moon":
				look = paint(LIT)
				look.set_shader_parameter("tint", Color("b9d2ff"))
				look.set_shader_parameter("glow", 1.0)
			elif TINTS.has(stone):
				look.set_shader_parameter("tint", TINTS[stone])
				look.set_shader_parameter("glow", 0.35 if stone == "wax" else 0.0)
			if stone in ["ring", "ringd", "flag"]:
				look.set_shader_parameter("shaded", 0.4)
			shape.surface_set_material(i, look)
	_rooms = rooms
	_both[_stone] = rooms
	return not _folk.is_empty()


func _put_up() -> void:
	for called: String in _rooms:
		var shown := MeshInstance3D.new()
		shown.name = called
		shown.mesh = _rooms[called]
		# The light is in the paint, and nothing here keeps it off the balls.
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if called == "flames":
			shown.material_override = paint(FLAME)
			shown.material_override.render_priority = 1
			shown.custom_aabb = AABB(Vector3(-41, -18, -41), Vector3(82, 45, 82))
		add_child(shown)
	# The water is a sheet you look through, at everything again upside down.
	var under := Node3D.new()
	under.name = "Under"
	under.scale.y = -1.0
	under.position.y = 2.0 * (FLOOR + _deep * 0.6)
	add_child(under)
	for called: String in MIRRORED:
		var shown := MeshInstance3D.new()
		shown.mesh = _rooms[called]
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if called == "flames":
			shown.material_override = paint(FLAME)
			shown.material_override.set_shader_parameter("upside", -1.0)
			shown.material_override.render_priority = -2
			shown.custom_aabb = AABB(Vector3(-41, -18, -41), Vector3(82, 45, 82))
		under.add_child(shown)


func _strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tool: SurfaceTool) -> void:
	for corner: Array in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [c, Vector2(1, 1)], [a, Vector2(0, 0)], [c, Vector2(1, 1)], [d, Vector2(0, 1)]]:
		tool.set_uv(corner[1])
		tool.add_vertex(corner[0])


## Moonlight in at the arrow slits, and down the ladder hole.
func _beams() -> void:
	var bowl := _course.gadget("tower_bowl.gd")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in range(1, 6):
		var angle := cell * PI / 3.0
		var out: Vector3 = bowl.place(1.0, angle)
		var side := Vector3(cos(angle), 0, -sin(angle))
		var high := out * 39.7 + Vector3.UP * 21.0
		var low := out * 39.7 + Vector3.UP * 15.0
		var far: Vector3 = out * 12.0 + Vector3.UP * (bowl.height(12.0) + 0.1)
		var near: Vector3 = out * 20.5 + Vector3.UP * (bowl.height(20.5) + 0.1)
		for i in 5:
			var part := i / 4.0
			_strip(near.lerp(far, part) - side * 2.3, near.lerp(far, part) + side * 2.3, low.lerp(high, part) + side * 0.5, low.lerp(high, part) - side * 0.5, tool)
		for i in 3:
			var across := (i - 1.0)
			_strip(near + side * across * 1.3, far + side * across * 1.3, high + side * across * 0.3, low + side * across * 0.3, tool)
	Build.mesh(self, tool.commit(), Vector3.ZERO, paint(BEAM)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for size: Vector2 in [Vector2(3.4, 4.9), Vector2(2.0, 3.0)]:
		var shaft := CylinderMesh.new()
		shaft.top_radius = size.x
		shaft.bottom_radius = size.y
		shaft.height = 16.6
		shaft.radial_segments = 40
		shaft.rings = 1
		shaft.cap_top = false
		shaft.cap_bottom = false
		Build.mesh(self, shaft, Vector3.UP * (FLOOR + 8.4), paint(SHAFT)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Every ball ever lost. Together they fill out exactly the cone that balls bounce off.
func _heap() -> void:
	var some := RandomNumberGenerator.new()
	some.seed = 5
	var paints := [Color(0.93, 0.92, 0.88), Color(0.88, 0.83, 0.70), Color(0.74, 0.64, 0.44), Color(0.45, 0.29, 0.17), Color(0.80, 0.22, 0.17), Color(0.90, 0.72, 0.20), Color(0.24, 0.42, 0.68), Color(0.86, 0.50, 0.58)]
	var often := PackedFloat32Array([10, 8, 5, 2, 0.8, 1.0, 0.8, 0.4])
	var lean := atan2(HEAP_HIGH, HEAP - HEAP_TOP)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var shape := SphereMesh.new()
	shape.radius = Ball.RADIUS
	shape.height = Ball.RADIUS * 2.0
	shape.radial_segments = 10
	shape.rings = 5
	many.mesh = shape
	var places: Array[Vector3] = []
	var gap := Ball.RADIUS * 1.72
	var slope := Vector2(HEAP - HEAP_TOP, HEAP_HIGH).length()
	var rows := int(slope / (gap * 0.9))
	for row in rows + 1:
		var part := float(row) / rows
		var out := lerpf(HEAP, 0.12, part)
		var up := HEAP_HIGH * minf(1.0, part * 1.03)
		var count := maxi(1, int(TAU * out / gap))
		for i in count:
			var angle := TAU * (i + some.randf_range(-0.42, 0.42) + row * 0.5) / count
			# Its outside just reaches the cone.
			var sunk := Ball.RADIUS * some.randf_range(0.6, 1.25)
			places.append(Vector3(sin(angle), 0, cos(angle)) * (out - sin(lean) * sunk) + Vector3.UP * (up - cos(lean) * sunk))
	# Strays sunk round the foot, only just showing, so that the heap looks spilt and not cut out.
	for i in 150:
		var angle := some.randf() * TAU
		var out := HEAP + 1.5 * pow(some.randf(), 1.8)
		places.append(Vector3(sin(angle) * out, _deep + 0.05 - Ball.RADIUS, cos(angle) * out))
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(some.randf(), some.randf(), 0) * TAU), places[i]))
		var own: Color = paints[some.rand_weighted(often)]
		many.set_instance_custom_data(i, own.srgb_to_linear() * some.randf_range(0.8, 1.05))
	var core := paint(BALLS)
	for down: bool in [false, true]:
		var stand := Node3D.new()
		(get_node("Under") if down else self as Node3D).add_child(stand)
		stand.position.y = FLOOR
		var shown := MultiMeshInstance3D.new()
		shown.multimesh = many
		shown.material_override = core
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand.add_child(shown)
	Build.mesh(self, Build.cylinder_mesh(HEAP - 0.25, HEAP_HIGH - 0.2, 0.12), Vector3.UP * (FLOOR + HEAP_HIGH / 2.0 - 0.1), Build.material(Color("3a2c1e")))


func _skin(on: Node3D, called: String, at := Vector3.ZERO, glow := 0.0) -> MeshInstance3D:
	var look := paint(PAINTED)
	look.set_shader_parameter("glow", glow)
	return Build.mesh(on, _folk[called], at, look)


func _dress_folk() -> void:
	_hide(_people.get_parent() as Piece)
	_skin(_people._guard, "guard")
	_head = Node3D.new()
	_head.position = Vector3(0, 3.6, 0)
	_people._guard.add_child(_head)
	_skin(_head, "head")
	var lantern := Vector3(-1.05, 2.45, 0.15)
	_skin(_people._guard, "lantern", lantern)
	_skin(_people._guard, "lit", lantern, 2.0)
	flame(_people._guard, lantern + Vector3.DOWN * 0.75, 0.9)
	var lamp := OmniLight3D.new()
	lamp.position = lantern + Vector3(-0.5, -0.3, -0.5)
	lamp.omni_range = 9.0
	lamp.light_energy = 2.4
	lamp.light_color = Color("ffb566")
	_people._guard.add_child(lamp)
	# The hound walks on the dry path, which is a little above the bed.
	var hound := Node3D.new()
	hound.position.y = _deep
	_people._hound.add_child(hound)
	_skin(hound, "hound")
	_snout = Node3D.new()
	_snout.position = Vector3(0, 2.2, -1.45)
	hound.add_child(_snout)
	_skin(_snout, "snout")
	for leg: Node3D in _people._legs:
		leg.position.y = 1.25 + _deep
		_skin(leg, "leg")
	_speech = Build.label(self, Vector3.ZERO, "", 88)
	_speech.visible = false
	_speech.no_depth_test = true
	set_process(true)


func _turf() -> void:
	var life: Node3D = _course.gadget("lincoln_life.gd").new()
	life._course = _course
	add_child(life)
	life._dress_green.call_deferred()
	_dry_green.call_deferred()


func _dry_green() -> void:
	var green := _course.pieces.get("green") as Piece
	if green == null:
		return
	var size := green.size(Vector3(18, 1.2, 16))
	var at := green.global_position
	for each: CSGPrimitive3D in green.find_children("*", "CSGPrimitive3D", true, false):
		var cup := each is CSGCylinder3D
		if not cup and not each is CSGBox3D:
			continue
		var code: String = CUP if cup else (each.material as ShaderMaterial).shader.code
		var look := ShaderMaterial.new()
		look.shader = Shader.new()
		look.shader.code = code.replace("varying vec3 world;", "uniform float level;\nuniform vec4 edges;\nvarying vec3 world;").replace("void fragment() {", "void fragment() {" + DRY)
		look.set_shader_parameter("level", to_global(Vector3.UP * (FLOOR + _deep * 0.6)).y)
		look.set_shader_parameter("edges", Vector4(at.x - size.x / 2.0, at.z - size.z / 2.0, at.x + size.x / 2.0, at.z + size.z / 2.0))
		each.material = look


## The model's ladder stands straight. This leans it on the edge of the hole, where
## tower_bowl.gd has it, and gives it the extra rungs, copied from the one above them.
func _lean(shape: Mesh) -> Mesh:
	var bowl := _course.gadget("tower_bowl.gd")
	var above: float = bowl.RUNG_FROM + bowl.RUNG * 13.0
	var made := ArrayMesh.new()
	for i in shape.get_surface_count():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var data := MeshDataTool.new()
		data.create_from_surface(shape, i)
		for copy in 1 + bowl.EXTRA.size():
			for face in data.get_face_count():
				var rung := true
				for corner in 3:
					var at := data.get_vertex(data.get_face_vertex(face, corner))
					rung = rung and absf(at.y - above) < 0.2
				if copy > 0 and not rung:
					continue
				for corner in 3:
					var which := data.get_face_vertex(face, corner)
					var at := data.get_vertex(which)
					if copy > 0:
						at.y += bowl.EXTRA[copy - 1] - above
					at.z += bowl.ladder_back(at.y) + 2.8
					tool.set_normal(data.get_vertex_normal(which))
					tool.set_uv(data.get_vertex_uv(which))
					tool.set_uv2(data.get_vertex_uv2(which))
					tool.set_color(data.get_vertex_color(which))
					tool.add_vertex(at)
		tool.index()
		tool.commit(made)
		made.surface_set_material(i, shape.surface_get_material(i))
	return made


func _process(_delta: float) -> void:
	if not is_instance_valid(_people):
		return
	var t: float = _course.clock
	# He looks at his broom, and only now and then up.
	var up := smoothstep(0.80, 0.86, fposmod(t / 9.0, 1.0)) * smoothstep(1.0, 0.94, fposmod(t / 9.0, 1.0))
	_head.rotation = Vector3(lerpf(-0.30, 0.10, up), 0.5 * up * sin(t), 0.03 * sin(t * 2.2))
	_snout.rotation = Vector3(-0.12 + 0.08 * sin(t * 5.5), 0.18 * sin(t * 1.3), 0)
	var swept: int = _people._swept.size()
	if swept > _known and t - _spoken > 6.0:
		_spoken = t
		_speech.text = LINES[_said % LINES.size()]
		_said += 1
	_known = swept
	_speech.visible = t - _spoken < 2.4 and t >= _spoken
	_speech.position = to_local(_people._guard.global_position) + Vector3.UP * 6.6
