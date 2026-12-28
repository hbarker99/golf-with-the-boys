extends Node3D
## The castle walls built properly: worn stones on the battlements, turrets, buttresses, the timber walkway's posts and
## struts, torches, flags, ivy and trees. All of it only to look at and none of it can be hit: the walls a ball bounces
## off are still the ones in rampart_walk.gd, and whatever stands here is outside them or on top. It goes with
## rampart_night.gd and has to come after it in the hole.
##
## `turrets` is a list of [along, roof], where 1 has a roof and 0 is open. `torches` is a list of [along, side], the lawn
## side being 1. Torchlight never falls on the road, because light on the road is what the guards see by: only the
## platform at the end, where nobody is watching, is lit. `trees` is a list of [x, z, size].

const GROUND := 8.1
const TURRET := 2.7
## How far outside the parapet the middle of a turret is.
const OUT := 1.7
const MOST_TORCHES := 14
## How far torchlight gets, as in TORCHLIGHT.
const REACH := 10.5
## Added to the walk's own shader: a place can have its own way of being covered in stones, and torches.
const ROUND := """	vec2 p = vec2(dot(world, u_way), dot(world, v_way));
	if (UV2.x != 0.0) { p = UV2; }"""
## Old oak in place of the planks that rampart_night.gd paints on. A board made here has its own metres in the second UV
## with the grain along x, how far over it a place is in UV.y from -1 to 1, a tone of its own in the colour's green, and
## how high above the road it is in the blue, because the bottom is damp. Iron is anything redder than nothing at all.
const OAK := """if (timber) {
		vec2 grain = UV2;
		float edge = 1.0 - abs(UV.y);
		float tone = COLOR.g;
		float high = COLOR.b;
		if (UV2.x == 0.0) {
			vec2 along = flat_ ? p.yx : p;
			float plank = floor(along.y / 0.42);
			grain = vec2(along.x + plank * 1.7, along.y + plank * 0.31);
			edge = 1.0 - abs(fract(along.y / 0.42) * 2.0 - 1.0);
			tone = some(vec2(plank, 3.0));
			high = 1.0;
		}
		// The grain runs along the wall, up or down whichever way it looks.
		u_way = flat_ ? vec3(0.0, 0.0, 1.0) : u_way;
		v_way = flat_ ? vec3(1.0, 0.0, 0.0) : v_way;
		vec2 on = grain / vec2(2.3, 1.05);
		color = texture(oak, on).rgb;
		height = texture(oak_relief, on).r;
		rise = vec2(0.0, texture(oak_relief, on + vec2(0.0, dot_)).r - texture(oak_relief, on - vec2(0.0, dot_)).r) * 0.9;
		color = mix(color, vec3(dot(color, vec3(0.33))) * vec3(1.04, 1.0, 0.94), tone * 0.6) * mix(0.62, 1.12, fract(tone * 7.0)) * vec3(1.50, 1.30, 1.05);
		// Worn corners, and dark where the next board starts.
		color *= mix(0.42, 1.0, smoothstep(0.0, 0.13, edge));
		float patches = smoothly(world.xz * 1.3 + world.y) * 0.6 + smoothly(world.xz * 5.0 - world.y * 4.0) * 0.4;
		float damp = 1.0 - smoothstep(0.0, 0.42, high + (patches - 0.5) * 0.7);
		color = mix(color, color * vec3(0.42, 0.44, 0.36), damp * 0.85);
		float moss = smoothstep(0.45, 0.95, damp * (0.35 + patches)) + (flat_ ? smoothstep(0.66, 0.86, patches) * 0.55 : 0.0);
		color = mix(color, vec3(0.150, 0.190, 0.075) * (0.6 + 0.9 * height), clamp(moss, 0.0, 0.8));
		if (COLOR.r < 0.3) {
			float rust = smoothly(world.xz * 7.0 + world.y * 9.0);
			color = mix(vec3(0.105, 0.105, 0.115), vec3(0.26, 0.115, 0.05), rust * rust);
			rise = vec2(0.0);
			height = 0.6;
		}
	} else if (paved) {"""
const TORCHLIGHT := """
	// The shade in the corners of a model.
	ALBEDO *= COLOR.a;
	if (!paved || abs(across) > 5.2) {
		vec3 warm = vec3(0.0);
		// Only the few that are near enough, which torch_places has for each stretch of the wall.
		int stretch = int((world.z - torch_from) / 4.0);
		for (int i = 0; i < torch_count && stretch >= 0 && stretch < 64; i++) {
			vec4 torch = texelFetch(torch_places, ivec2(stretch, i), 0);
			if (torch.w <= 0.0) { break; }
			vec3 to = torch.xyz - world;
			float far2 = dot(to, to);
			if (far2 > 110.0) { continue; }
			float dance = 0.88 + 0.12 * sin(TIME * 9.0 + torch.z) * sin(TIME * 5.3 + torch.z * 0.4);
			warm += vec3(1.0, 0.47, 0.15) * (0.25 + 0.75 * max(dot(normalize(to), normalize(way)), 0.0)) * dance * torch.w / (1.0 + far2 * 0.55) * (1.0 - far2 / 110.0);
		}
		EMISSION += ALBEDO * warm;
	}
}
"""
const LEAF := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec3 dark = vec3(0.020, 0.036, 0.040);
uniform vec3 light = vec3(0.105, 0.165, 0.165);
varying vec3 tone;
varying float where_;
void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.1 + at.x * 0.35 + at.z * 0.2) * 0.05;
	VERTEX.x += sway * VERTEX.y;
	// How open to the sky it is, how much moon it gets, and one of its own.
	tone = mix(dark, light, INSTANCE_CUSTOM.x * INSTANCE_CUSTOM.y) * (0.75 + 0.5 * INSTANCE_CUSTOM.z);
}
void fragment() {
	// How far it is from the middle of its leaf.
	ALBEDO = tone * (0.7 + 0.6 * max(1.0 - length((UV - 0.5) * 2.0), 0.0));
}
"""
## The arms of the city: a red cross on white, with a gold fleur-de-lis.
const FLAG := """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float hang = 0.0;
varying float fold;
void vertex() {
	float free = hang > 0.5 ? UV.y : UV.x;
	float turn = (hang > 0.5 ? UV.y * 3.0 + UV.x * 5.0 : UV.x * 9.0 + UV.y * 1.5) - TIME * (hang > 0.5 ? 1.3 : 5.0) + NODE_POSITION_WORLD.z;
	fold = cos(turn) * free;
	VERTEX.z += sin(turn) * free * (hang > 0.5 ? 0.10 : 0.22);
	VERTEX.y -= hang > 0.5 ? 0.0 : free * free * 0.25;
}
float oval(vec2 p, vec2 r) { return length(p / r) - 1.0; }
void fragment() {
	vec2 at = hang > 0.5 ? vec2(UV.x - 0.5, (UV.y - 0.34) * 2.6) : vec2((UV.x - 0.42) * 1.6, UV.y - 0.5);
	vec3 color = min(abs(at.x), abs(at.y)) < 0.13 ? vec3(0.62, 0.05, 0.05) : vec3(0.84, 0.80, 0.70);
	vec2 q = vec2(abs(at.x), at.y) / 0.9;
	float lily = min(oval(q - vec2(0.0, -0.05), vec2(0.055, 0.17)), min(max(oval(q - vec2(0.10, -0.03), vec2(0.075, 0.12)), -oval(q - vec2(0.125, 0.03), vec2(0.045, 0.085))), oval(q - vec2(0.0, 0.05), vec2(0.13, 0.024))));
	lily = min(lily, oval(q - vec2(0.0, 0.12), vec2(0.035, 0.07)));
	color = lily < 0.0 ? vec3(0.90, 0.62, 0.14) : color;
	if (hang > 0.5 && UV.y > 0.86 + 0.14 * abs(fract(UV.x * 2.0) * 2.0 - 1.0)) { discard; }
	float weave = 0.93 + 0.07 * sin(UV.x * 400.0) * sin(UV.y * 400.0);
	ALBEDO = color * weave * (0.82 + 0.25 * fold);
	EMISSION = ALBEDO * vec3(0.05, 0.06, 0.09);
	ROUGHNESS = 0.95;
}
"""
const STONE_BALL := """
shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	// Stone shot, cut by somebody who also played.
	vec3 n = normalize(at);
	float turn = atan(n.x, n.z) / 6.2832;
	float row = floor((asin(clamp(n.y, -1.0, 1.0)) / 3.1416 + 0.5) * 11.0);
	float round_ = max(3.0, floor(cos((row + 0.5) / 11.0 * 3.1416 - 1.5708) * 20.0));
	vec2 f = vec2(fract(turn * round_ + 0.5 * mod(row, 2.0)), fract((asin(clamp(n.y, -1.0, 1.0)) / 3.1416 + 0.5) * 11.0)) - 0.5;
	float dimple = 1.0 - smoothstep(0.22, 0.38, length(f));
	ALBEDO = vec3(0.50, 0.48, 0.43) * (1.0 - 0.45 * dimple) * (0.85 + 0.3 * fract(sin(row * 7.0 + round_) * 91.0));
	ROUGHNESS = 0.9;
}
"""

static var _shaders := {}
static var _pictures := {}

var _course: Course
var _walk: GDScript
var _data := {}
## The models by their names, see _model. Whatever isn't there is made of plainer blocks.
var _parts := {}
var _plank := 0
## A set of numbers of its own, so it's the same castle every time.
var _dice := RandomNumberGenerator.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	_data = piece.data
	_walk = _course.gadget("rampart_walk.gd")
	_dice.seed = 1068


func _ready() -> void:
	# The walk is only stone once rampart_night.gd has been.
	_build.call_deferred()


static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		_shaders[code] = Shader.new()
		_shaders[code].code = code
	return _shaders[code]


static func look(code: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader(code)
	return made


func _build() -> void:
	if not is_inside_tree():
		return
	var walk: Node3D
	for part in (_course.pieces.walk as Piece).get_children() if _course.pieces.has("walk") else []:
		if part.get("paint") is ShaderMaterial:
			walk = part
	if walk == null:
		return
	_parts = _course.gadget("rampart_watch.gd").models(_course, "lincoln-walls.glb")
	_light(walk.paint)
	_merlons(walk)
	_oak_blocks(walk)
	_match_the_rest()
	_town_side(walk.paint)
	_lawn_side(walk.paint)
	for each: Array in _data.get("turrets", []):
		_turret(float(each[0]), int(each[1]) == 1, walk.paint)
	_platform(walk.paint)
	_plants()
	_shadows(walk)


## The carving and the boards don't show in a shadow, but the graphics card would draw all of it up to four more times.
## So plain blocks and the plain kerb throw it, gathered in a few lengths of wall.
func _shadows(walk: Node3D) -> void:
	var watch := _course.gadget("rampart_watch.gd")
	for shown in find_children("*", "MeshInstance3D", true, false):
		if shown.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or shown.mesh is PlaneMesh:
			continue
		if shown.has_meta("solid"):
			watch.shade_for(shown, watch.coarse(shown.mesh, 700))
		else:
			shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lengths := {}
	for body in walk.get_children():
		var shape := body.get_child(0) as MeshInstance3D if body is StaticBody3D else null
		if shape == null or shape.mesh == null:
			continue
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var box := (body.get_child(1) as CollisionShape3D).shape as BoxShape3D if body.get_child_count() > 1 else null
		var faces := shape.mesh.get_faces() if box == null else PackedVector3Array()
		if box:
			var plain := BoxMesh.new()
			plain.size = box.size - Vector3.ONE * 0.1
			faces = body.transform * plain.get_faces()
		elif not shape.visible:
			# The kerb. The boards that are seen now are just outside it.
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var from: float = _walk.where((faces[0])).x
			var to := from
			for at in faces:
				var along: float = _walk.where(at).x
				from = minf(from, along)
				to = maxf(to, along)
			_run(tool, from, to, func(a: float) -> Array: return [_walk.half(a) + 0.08, _walk.half(a) + 0.42, -3.0, 0.94])
			faces = tool.commit().get_faces()
		var part := floori(faces[0].z / 40.0)
		if not lengths.has(part):
			lengths[part] = PackedVector3Array()
		lengths[part].append_array(faces)
	var paint := StandardMaterial3D.new()
	for faces: PackedVector3Array in lengths.values():
		var lists := []
		lists.resize(Mesh.ARRAY_MAX)
		lists[Mesh.ARRAY_VERTEX] = faces
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lists)
		Build.mesh(self, made, Vector3.ZERO, paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _light(paint: ShaderMaterial) -> void:
	var code := paint.shader.code
	if not code.contains("torch_count"):
		code = code.replace("	vec2 p = vec2(dot(world, u_way), dot(world, v_way));", ROUND)
		var from := code.find("if (timber) {")
		var to := code.find("} else if (paved) {")
		if from > 0 and to > from:
			code = code.substr(0, from) + OAK + code.substr(to + 19)
		code = code.replace("varying float across;", "uniform sampler2D oak : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D oak_relief : filter_linear_mipmap_anisotropic, repeat_enable;\nuniform sampler2D torch_places : filter_nearest;\nuniform float torch_from = 0.0;\nuniform int torch_count = 0;\nvarying float across;")
		var watch := _course.gadget("rampart_watch.gd")
		from = code.find("float smoothly(vec2 p) {")
		to = code.find("}", from)
		if from > 0:
			code = code.substr(0, from) + watch.SPECKLED + code.substr(to + 1)
		# A lantern doesn't shine down the outside of the wall.
		code = code.replace("|| across * side[i] > under)", "|| across * side[i] > under || world.y < lamps[i].y - 9.0)")
		var end := code.rfind("}")
		code = code.substr(0, end) + TORCHLIGHT.substr(1)
		paint.shader = shader(code)
	for each: Array in [["oak", "lincoln-new-oak.webp"], ["oak_relief", "lincoln-new-oak-height.webp"]]:
		var path := _course.gadget_folder.path_join("../textures").path_join(each[1]).simplify_path()
		if not _pictures.has(path):
			var read := Image.load_from_file(path) if FileAccess.file_exists(path) else null
			if read:
				read.generate_mipmaps()
			_pictures[path] = ImageTexture.create_from_image(read) if read else null
		paint.set_shader_parameter(each[0], _pictures[path])
	var all := PackedVector4Array()
	for each: Array in _data.get("torches", []):
		var at := _torch(float(each[0]), float(each[1]))
		all.append(Vector4(at.x, at.y, at.z, 6.0))
	for each: Array in _data.get("fires", []):
		all.append(Vector4(each[0], float(each[1]) + 1.9, each[2], 7.0))
	paint.set_shader_parameter("speckle", _course.gadget("rampart_watch.gd").speckle())
	# Which of them can reach each four metres of the wall.
	var from: float = _walk.POINTS[0].z - 12.0
	var places := Image.create_empty(64, MOST_TORCHES, false, Image.FORMAT_RGBAF)
	var most := 0
	for i in 64:
		var near := 0
		for each in all:
			if each.z > from + i * 4.0 - REACH and each.z < from + (i + 1) * 4.0 + REACH and near < MOST_TORCHES:
				places.set_pixel(i, near, Color(each.x, each.y, each.z, each.w))
				near += 1
		most = maxi(most, near)
	paint.set_shader_parameter("torch_places", ImageTexture.create_from_image(places))
	paint.set_shader_parameter("torch_from", from)
	paint.set_shader_parameter("torch_count", most)


## An iron basket on a pole outside the wall, leaning out a little. Gives where its fire is.
func _torch(along: float, side: float) -> Vector3:
	var iron := Build.material(Color("1d1c1e"))
	var foot: Vector3 = _walk.spot(along, side * (_walk.half(along) + (0.85 if side > 0.0 else 1.5)), 0.2)
	var top := foot + Vector3.UP * (3.4 if side < 0.0 else 2.9)
	var basket := Build.mesh(self, _basket(), top, iron)
	basket.rotation.y = along
	basket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for each: Vector3 in [Vector3(0, 0.45, 0), Vector3(0.10, 0.34, 0.07)]:
		_course.gadget("tower_look.gd").flame(self, top + each, 1.25 if each.x == 0.0 else 0.85)
	return top + Vector3.UP * 0.5


static var _basket_mesh: ArrayMesh


static func _basket() -> ArrayMesh:
	if _basket_mesh == null:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_box(tool, Transform3D(Basis(), Vector3.DOWN * 1.6), Vector3(0.1, 3.3, 0.1), 0.02)
		for i in 8:
			var way := Vector3(sin(TAU * i / 8.0), 0, cos(TAU * i / 8.0))
			var lean := Quaternion(Vector3.UP, (way * 0.16 + Vector3.UP * 0.42).normalized())
			_box(tool, Transform3D(Basis(lean), way * 0.17 + Vector3.UP * 0.2), Vector3(0.035, 0.46, 0.035), 0.0)
		for ring: Vector2 in [Vector2(0.02, 0.10), Vector2(0.22, 0.18), Vector2(0.40, 0.255)]:
			for i in 8:
				var turn := TAU * (i + 0.5) / 8.0
				_box(tool, Transform3D(Basis(Vector3.UP, turn), Vector3(sin(turn), 0, cos(turn)) * ring.y + Vector3.UP * ring.x), Vector3(ring.y * 0.86, 0.045, 0.03), 0.0)
		tool.generate_normals()
		_basket_mesh = tool.commit()
	return _basket_mesh


## The walk's own way round at a place: x goes out over the lawn, and -z goes on along the walk.
func _frame(along: float) -> Basis:
	var way: Vector3 = _walk.ahead(along)
	return Basis(way.cross(Vector3.UP), Vector3.UP, -way)


## What _face needs to know about the piece of wood it's part of, if it is one.
static var _grain := {}


## A block with its edges worn off, `worn` metres of them. `rough` moves its corners about. A piece of `wood` is
## [how far across the walk, how high above the road, a number of its own, and anything at all if it's iron], and its grain goes the long way.
static func _box(tool: SurfaceTool, at: Transform3D, size: Vector3, worn: float, rough := 0.0, dice: RandomNumberGenerator = null, wood := []) -> void:
	var h := size / 2.0
	_grain = {}
	if wood:
		var long := size.max_axis_index()
		_grain = {"long": long, "half": h, "across": wood[0], "off": Vector2(40.0 + wood[2] * 13.7, wood[2] * 5.3)}
		tool.set_color(Color(0.2 if wood.size() > 3 else 0.54, fposmod(wood[2] * 0.618, 1.0), wood[1]))
	if worn <= 0.0:
		for axis in 3:
			for sign_: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[axis] = sign_
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var v := n.cross(u)
				_face(tool, at, [(n - u - v) * h, (n + u - v) * h, (n + u + v) * h, (n - u + v) * h], n)
		return
	# Three corners where each corner was.
	var points := {}
	for i in 8:
		var way := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var off := Vector3(dice.randf_range(-rough, rough), dice.randf_range(-rough, rough), dice.randf_range(-rough, rough)) if dice else Vector3.ZERO
		var bite := worn * (dice.randf_range(0.7, 1.5) if dice else 1.0)
		for axis in 3:
			var p := way * h
			for other in 3:
				if other != axis:
					p[other] -= way[other] * bite
			points[Vector2i(i, axis)] = p + off
	for axis in 3:
		var b := 1 << ((axis + 1) % 3)
		var c := 1 << ((axis + 2) % 3)
		for side in 2:
			var a := side << axis
			var n := Vector3.ZERO
			n[axis] = side * 2.0 - 1.0
			_face(tool, at, [points[Vector2i(a, axis)], points[Vector2i(a | b, axis)], points[Vector2i(a | b | c, axis)], points[Vector2i(a | c, axis)]], n)
			# The edge between this side and the next one.
			for next in 2:
				var d := next << ((axis + 1) % 3)
				var m := n
				m[(axis + 1) % 3] = next * 2.0 - 1.0
				_face(tool, at, [points[Vector2i(a | d, axis)], points[Vector2i(a | d | c, axis)], points[Vector2i(a | d | c, (axis + 1) % 3)], points[Vector2i(a | d, (axis + 1) % 3)]], m)
	for i in 8:
		_face(tool, at, [points[Vector2i(i, 0)], points[Vector2i(i, 1)], points[Vector2i(i, 2)]], Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))


## A flat side with three or four corners, turned to look along `out`.
static func _face(tool: SurfaceTool, at: Transform3D, corners: Array, out: Vector3) -> void:
	var n: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
	if n.dot(out) > 0.0:
		corners.reverse()
	for i in corners.size() - 2:
		for corner: Vector3 in [corners[0], corners[i + 1], corners[i + 2]]:
			tool.set_smooth_group(-1)
			if _grain:
				var long: int = _grain.long
				var side := out.abs().max_axis_index()
				var other := 3 - long - side if side != long else (long + 1) % 3
				tool.set_uv(Vector2(_grain.across, clampf(corner[other] / _grain.half[other], -1.0, 1.0)))
				tool.set_uv2(Vector2(corner[long], corner[other]) + _grain.off)
			tool.add_vertex(at * corner)


func _begin(color: Color, across: float) -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(color)
	tool.set_uv(Vector2(across, 0))
	tool.set_uv2(Vector2.ZERO)
	return tool


func _put(tool: SurfaceTool, paint: Material) -> MeshInstance3D:
	tool.generate_normals()
	return Build.mesh(self, tool.commit(), Vector3.ZERO, paint)


## One of the models in models/lincoln-walls.glb with its stone and timber made ready for the walk's own paint: how far
## across the walk it is goes in the first UV, its own metres in the second, and its shade in the colour's alpha.
func _model(called: String, across: float) -> ArrayMesh:
	var from: Mesh = _parts[called]
	var made := ArrayMesh.new()
	for i in from.get_surface_count():
		var lists := from.surface_get_arrays(i)
		var named := from.surface_get_material(i).resource_name if from.surface_get_material(i) else ""
		var flat_ := PackedColorArray()
		var places := PackedVector2Array()
		var count: int = lists[Mesh.ARRAY_VERTEX].size()
		if named.begins_with("stone") or named.begins_with("timber"):
			var color: Color = _walk.STONE if named.begins_with("stone") else Color(_walk.TIMBER.r, 0.4, 0.8)
			for k in count:
				var shade: float = lists[Mesh.ARRAY_COLOR][k].get_luminance() if lists[Mesh.ARRAY_COLOR] else 1.0
				flat_.append(Color(color, clampf(shade, 0.3, 1.0)))
			places.resize(count)
			places.fill(Vector2(across, 0))
			if lists[Mesh.ARRAY_TEX_UV]:
				var own: PackedVector2Array = lists[Mesh.ARRAY_TEX_UV]
				for k in count:
					own[k] += Vector2(40.0, 0.0)
				lists[Mesh.ARRAY_TEX_UV2] = own
			lists[Mesh.ARRAY_TEX_UV] = places
			lists[Mesh.ARRAY_COLOR] = flat_
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lists)
		made.surface_set_material(i, from.surface_get_material(i))
	return _course.gadget("rampart_watch.gd").lighter(made)


## Puts a model up. Each of its materials gets the look that goes with its name.
func _stand(called: String, at: Transform3D, across: float, paint: Material) -> MeshInstance3D:
	var shown := MeshInstance3D.new()
	shown.mesh = _model(called, across)
	for i in shown.mesh.get_surface_count():
		_paint(shown, i, paint)
	shown.transform = at
	shown.set_meta("solid", true)
	add_child(shown)
	return shown


static func _paint(shown: MeshInstance3D, i: int, paint: Material) -> void:
	var own := shown.mesh.surface_get_material(i)
	var named := own.resource_name if own else ""
	if named.begins_with("stone") or named.begins_with("timber"):
		shown.set_surface_override_material(i, paint)
	elif named.begins_with("glow"):
		shown.set_surface_override_material(i, Build.material(Color(1.0, 0.58, 0.20), 1.5))
	elif named.begins_with("slate"):
		var wet := own.duplicate() as StandardMaterial3D
		wet.albedo_color = Color(0.62, 0.58, 0.55)
		wet.metallic = 0.0
		wet.roughness = 0.75
		shown.set_surface_override_material(i, wet)


## Four kinds of merlon in place of the plain blocks. What a ball hits stays as it was.
func _merlons(walk: Node3D) -> void:
	var kinds: Array[Mesh] = []
	var size: Vector2 = _walk.MERLON
	var thick: float = _walk.THICK
	for i in 5:
		var tool := _begin(_walk.STONE, -_walk.HALF - thick / 2.0)
		if i == 4:
			# One that has lost its corner to somebody's trebuchet.
			_box(tool, Transform3D(Basis(), Vector3(0, -size.y * 0.22, 0)), Vector3(thick, size.y * 0.56, size.x), 0.07, 0.05, _dice)
			_box(tool, Transform3D(Basis(Vector3.RIGHT, 0.03), Vector3(0, size.y * 0.27, size.x * 0.17)), Vector3(thick * 0.97, size.y * 0.45, size.x * 0.62), 0.12, 0.06, _dice)
		else:
			_box(tool, Transform3D(Basis(), Vector3(0, -0.12, 0)), Vector3(thick, size.y - 0.22, size.x), 0.06, 0.025, _dice)
			_box(tool, Transform3D(Basis(Vector3.RIGHT, _dice.randf_range(-0.015, 0.015)), Vector3(0, size.y / 2.0 - 0.1, 0)), Vector3(thick + 0.24, 0.24, size.x + 0.2), 0.07, 0.025, _dice)
		tool.generate_normals()
		kinds.append(tool.commit())
	var carved := _parts.has("merlon_a")
	if carved:
		kinds.clear()
		for called: String in ["merlon_a", "merlon_b", "merlon_c", "merlon_a", "merlon_d"]:
			kinds.append(_model(called, -_walk.HALF - thick / 2.0))
	var slits := _begin(Color.BLACK, 0.0)
	var i := 0
	var at := 1.2
	while at < _walk.length() - 1.0 and not carved:
		var spot: Vector3 = _walk.spot(at, -_walk.half(at) - thick / 2.0, _walk.PARAPET + size.y / 2.0)
		if i % 3 == 1:
			for side: float in [-1.0, 1.0]:
				var frame := Transform3D(_frame(at), spot + _frame(at) * Vector3(side * (thick / 2.0 + 0.004), -0.08, 0))
				_box(slits, frame, Vector3(0.02, 0.86, 0.11), 0.0)
				_box(slits, frame.translated_local(Vector3(0, 0.1, 0)), Vector3(0.02, 0.11, 0.4), 0.0)
		i += 1
		at += _walk.EVERY
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("05060a")
	if not carved:
		_put(slits, dark).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i = 0
	for body in walk.get_children():
		if not body is StaticBody3D or body.get_child_count() < 2 or not body.get_child(1) is CollisionShape3D:
			continue
		var box := (body.get_child(1) as CollisionShape3D).shape as BoxShape3D
		if box and box.size.is_equal_approx(Vector3(thick, size.y, size.x)):
			var shape := body.get_child(0) as MeshInstance3D
			shape.mesh = kinds[4 if i % 13 == 8 else (1 if i % 3 == 1 else i % 4 / 2 * 2)] if carved else kinds[4 if i % 13 == 8 and i % 3 != 1 else (i * 7 + i / 5) % 4]
			if carved:
				# Its own way round, so that no two next to each other are the same.
				shape.rotation.y = PI * (i / 2 % 2)
				if shape.mesh.get_surface_count() > 1:
					shape.material_override = null
					for k in shape.mesh.get_surface_count():
						_paint(shape, k, walk.paint)
			i += 1


## A band of stone or wood along the walk, from one place across it to another.
func _run(tool: SurfaceTool, from: float, to: float, box: Callable) -> void:
	_grain = {}
	tool.set_uv2(Vector2.ZERO)
	var steps := maxi(1, ceili((to - from) / 1.5))
	var last := []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		var b: Array = box.call(a)
		var ring := [_walk.spot(a, b[0], b[3]), _walk.spot(a, b[1], b[3]), _walk.spot(a, b[1], b[2]), _walk.spot(a, b[0], b[2])]
		var middle: Vector3 = (ring[0] + ring[2]) / 2.0
		if last:
			for k in 4:
				var n := (k + 1) % 4
				_face(tool, Transform3D(), [last[k], ring[k], ring[n], last[n]], (ring[k] + ring[n]) / 2.0 - middle)
		if i == 0 or i == steps:
			_face(tool, Transform3D(), ring.duplicate(), _walk.ahead(a) * (-1.0 if i == 0 else 1.0))
		last = ring


func _town_side(paint: Material) -> void:
	var long: float = _walk.length()
	var s := 0.0
	while s < long:
		var to := minf(s + 24.0, long)
		var tool := _begin(_walk.STONE, -_walk.HALF - 2.0)
		# A ledge under the battlements, on small stone brackets, and a sloping foot.
		_run(tool, s, to, func(a: float) -> Array: return [-_walk.half(a) - 1.62, -_walk.half(a) - 1.2, 0.0, 0.3])
		_run(tool, s, to, func(a: float) -> Array: return [-_walk.half(a) - 1.9, -_walk.half(a) - 1.2, -17.0, -12.5])
		var a := s + 0.6
		while a < to:
			_box(tool, Transform3D(_frame(a), _walk.spot(a, -_walk.half(a) - 1.42, -0.3)), Vector3(0.5, 0.62, 0.5), 0.12, 0.02, _dice)
			_box(tool, Transform3D(_frame(a), _walk.spot(a, -_walk.half(a) - 1.32, -0.8)), Vector3(0.34, 0.5, 0.42), 0.12, 0.02, _dice)
			a += 1.25
		# A buttress now and then.
		a = s + 9.0
		_box(tool, Transform3D(_frame(a), _walk.spot(a, -_walk.half(a) - 1.7, -10.0)), Vector3(1.6, 15.0, 2.2), 0.12)
		_box(tool, Transform3D(_frame(a) * Basis(Vector3.BACK, 0.7), _walk.spot(a, -_walk.half(a) - 1.75, -2.6)), Vector3(1.7, 1.3, 2.3), 0.1)
		_put(tool, paint)
		s = to


## One board that bends with the walk: how far outside the edge of the road it starts and ends, and how high.
func _board(tool: SurfaceTool, from: float, to: float, near: float, far: float, low: float, high: float) -> void:
	_plank += 1
	var tone := fposmod(_plank * 0.618, 1.0)
	var off := Vector2(40.0 + _plank * 3.37, _plank * 0.417)
	var steps := maxi(1, ceili((to - from) / 1.4))
	var sag := _dice.randf_range(-0.008, 0.008)
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		var ring := [Vector2(near, high), Vector2(far, high), Vector2(far, low), Vector2(near, low)]
		for k in 4:
			var u: Vector2 = ring[k]
			var v: Vector2 = ring[(k + 1) % 4]
			for corner: Array in [[a, u, -1.0], [b, u, -1.0], [b, v, 1.0], [a, u, -1.0], [b, v, 1.0], [a, v, 1.0]]:
				var place: Vector2 = corner[1]
				tool.set_smooth_group(-1)
				tool.set_color(Color(0.54, tone, clampf(place.y, 0.0, 1.0) if place.y > -0.05 else 0.55))
				tool.set_uv(Vector2(_walk.HALF + 0.3, corner[2]))
				tool.set_uv2(off + Vector2(corner[0], (0.0 if corner[2] < 0.0 else u.distance_to(v)) + k * 0.13))
				tool.add_vertex(_walk.spot(corner[0], _walk.half(corner[0]) + place.x, place.y + sag))
	for end: float in [from, to]:
		_grain = {}
		tool.set_uv(Vector2(_walk.HALF + 0.3, 0.6))
		tool.set_uv2(off)
		var e: float = _walk.half(end)
		_face(tool, Transform3D(), [_walk.spot(end, e + near, high), _walk.spot(end, e + far, high), _walk.spot(end, e + far, low), _walk.spot(end, e + near, low)], _walk.ahead(end) * (-1.0 if end == from else 1.0))


## A flat iron, or the head of a nail.
func _iron(tool: SurfaceTool, at: Transform3D, size: Vector3) -> void:
	_box(tool, at, size, 0.0, 0.0, null, [_walk.HALF + 0.3, 1.0, 1.0, true])
	_grain = {}


## The kerb as somebody would have built it: oak boards nailed to posts, three high on the road side and going down the
## wall on the other, with a rail along the top and an iron strap over each join. Its faces are where a ball bounces off
## the plain kerb, which is still there but isn't shown any more.
func _lawn_side(paint: Material) -> void:
	var long: float = _walk.length()
	var gaps: Array = []
	if _course.pieces.has("walk"):
		gaps = _course.pieces.walk.data.get("open", [])
		for part in (_course.pieces.walk as Piece).get_children():
			for body in part.get_children():
				if not body is StaticBody3D or body.get_child_count() < 2 or not (body.get_child(1) as CollisionShape3D).shape is ConcavePolygonShape3D:
					continue
				var shape := body.get_child(0) as MeshInstance3D
				var colors: Variant = shape.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
				if colors and absf(colors[0].r - _walk.TIMBER.r) < 0.02:
					shape.visible = false
	var stretches := []
	var start := 0.0
	for gap: Array in gaps:
		stretches.append([start, float(gap[0])])
		start = float(gap[1])
	stretches.append([start, long])
	for stretch: Array in stretches:
		# In lengths of about 24 m, each a mesh of its own, cut where there's a post.
		var s: float = stretch[0]
		while s < stretch[1] - 0.01:
			var to: float = 1.3 + 2.6 * (floorf((s - 1.3) / 2.6) + 9.0)
			if to > stretch[1] - 3.0:
				to = stretch[1]
			_boards(s, to, paint)
			s = to
	var s := 0.0
	while s < long:
		var to := minf(s + 24.0, long)
		var stone := _begin(_walk.STONE, _walk.HALF + 0.8)
		var wood := _begin(_walk.TIMBER, _walk.HALF + 0.8)
		var a := 1.3 + 2.6 * ceilf((s - 1.3) / 2.6)
		while a < to:
			var frame := _frame(a)
			var edge: float = _walk.half(a)
			var open := gaps.any(func(gap: Array) -> bool: return a > float(gap[0]) - 0.3 and a < float(gap[1]) + 0.3)
			# The posts that hold up the kerb, with a strut down to the wall under each.
			var high := -0.35 if open else 1.24
			var across: float = edge + 0.7
			var post := frame * Basis(Vector3.RIGHT, _dice.randf_range(-0.025, 0.025))
			_box(wood, Transform3D(post, _walk.spot(a, edge + 0.68, (high - 3.4) / 2.0)), Vector3(0.32, high + 3.4, 0.34), 0.035, 0.012, _dice, [across, 0.7, a])
			if not open:
				# Cut to a point, so that the rain runs off.
				for lean: float in [-0.55, 0.55]:
					_box(wood, Transform3D(frame * Basis(Vector3.RIGHT, lean), _walk.spot(a, edge + 0.68, high + 0.05) + frame.z * lean * 0.17), Vector3(0.42, 0.07, 0.30), 0.015, 0.0, _dice, [across, 0.7, a + 0.4])
			_box(wood, Transform3D(frame * Basis(Vector3.BACK, 0.62), _walk.spot(a, edge - 0.35, -4.6)), Vector3(0.28, 3.4, 0.28), 0.03, 0.0, _dice, [across, 0.7, a + 0.7])
			wood.set_color(_walk.TIMBER)
			_box(stone, Transform3D(frame, _walk.spot(a, edge - 1.35, -6.2)), Vector3(0.7, 0.6, 0.7), 0.12, 0.03, _dice)
			a += 2.6
		# Loose stones along the edge where the kerb is gone.
		for gap: Array in gaps:
			var b := float(gap[0]) + 0.3
			while b < float(gap[1]):
				if b >= s and b < to:
					_box(stone, Transform3D(_frame(b) * Basis(Vector3.UP, _dice.randf_range(-0.25, 0.25)), _walk.spot(b, _walk.half(b) + _dice.randf_range(-0.1, 0.22), -0.42 - _dice.randf() * 0.2)),
						Vector3(_dice.randf_range(0.5, 0.9), 0.62, _dice.randf_range(0.6, 1.0)), 0.12, 0.05, _dice)
				b += 0.85
		_put(wood, paint)
		_put(stone, paint)
		s = to


func _boards(from: float, to: float, paint: Material) -> void:
	var wood := _begin(_walk.TIMBER, _walk.HALF + 0.3)
	# Dark inside, for the cracks between them.
	_run(wood, from, to, func(a: float) -> Array: return [_walk.half(a) + 0.06, _walk.half(a) + 0.44, -3.0, 0.90])
	var rows := []
	for each: Array in [[0.0, 0.325], [0.337, 0.632], [0.644, 0.90]]:
		rows.append([0.0, 0.07, each[0], each[1]])
	rows.append([-0.015, 0.54, 0.912, 1.008])
	for i in 9:
		rows.append([0.43, 0.5, 0.9 - (i + 1) * 0.433 + 0.012, 0.9 - i * 0.433])
	for i in rows.size():
		var row: Array = rows[i]
		# Two bays to a board, and no two rows with a join in the same place.
		var a := from
		while a < to - 0.01:
			var bay := floori((a - 1.3) / 2.6 + 0.01) + 1
			var b := minf(1.3 + 2.6 * (bay + (1 if (bay + i) % 2 else 0)), to)
			if b < a + 0.3:
				b = minf(b + 2.6, to)
			var sunk := _dice.randf_range(0.0, 0.012)
			_board(wood, a + 0.006, b - 0.006, row[0] + (sunk if row[0] == 0.0 else 0.0), row[1] - (sunk if row[0] > 0.1 else 0.0), row[2], row[3])
			a = b
	var iron := _begin(Color(0.2, 0.2, 0.2), _walk.HALF + 0.3)
	var at := 1.3 + 2.6 * ceilf((from - 1.3) / 2.6)
	while at < to + 0.01:
		var on := clampf(at, from + 0.06, to - 0.06)
		var frame := _frame(on)
		var edge: float = _walk.half(on)
		_iron(iron, Transform3D(frame, _walk.spot(on, edge - 0.004, 0.47)), Vector3(0.018, 0.86, 0.10))
		_iron(iron, Transform3D(frame, _walk.spot(on, edge + 0.262, 1.012)), Vector3(0.575, 0.016, 0.10))
		for up: float in [0.09, 0.27, 0.40, 0.57, 0.71, 0.84]:
			_iron(iron, Transform3D(frame, _walk.spot(on, edge - 0.018, up)), Vector3(0.03, 0.045, 0.045))
		at += 2.6
	_put(wood, paint)
	_put(iron, paint)


## The blocks that stick out into the road, and the end of the platform, in the same oak. The same size as what they hide.
func _oak_blocks(walk: Node3D) -> void:
	var made := {}
	for body in walk.get_children():
		if not body is StaticBody3D or body.get_child_count() < 2 or not body.get_child(1) is CollisionShape3D:
			continue
		var box := (body.get_child(1) as CollisionShape3D).shape as BoxShape3D
		var shape := body.get_child(0) as MeshInstance3D
		if box == null or absf((shape.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray)[0].r - _walk.TIMBER.r) > 0.02:
			continue
		var size := box.size
		if not made.has(size):
			var tool := _begin(_walk.TIMBER, _walk.HALF - 0.35)
			if size.x > 5.0:
				var rows := 15
				for i in rows:
					var x := -size.x / 2.0
					var k := 0
					while x < size.x / 2.0 - 0.01:
						var wide := minf(4.0 if i % 2 == 0 or k > 0 else 2.0, size.x / 2.0 - x)
						_box(tool, Transform3D(Basis(), Vector3(x + wide / 2.0, (i + 0.5) * size.y / rows - size.y / 2.0, 0)), Vector3(wide - 0.012, size.y / rows - 0.014, size.z - _dice.randf() * 0.03), 0.0, 0.0, null, [9.0, clampf((i - 5) * 0.35, 0.0, 1.0), i * 7.0 + k])
						x += wide
						k += 1
			else:
				# Two uprights side by side, banded with iron.
				for i in 2:
					_box(tool, Transform3D(Basis(), Vector3(0, -0.01, (i - 0.5) * size.z / 2.0)), Vector3(size.x, size.y - 0.02, size.z / 2.0 - 0.012), 0.03, 0.006, _dice, [_walk.HALF - 0.35, 0.55, i * 3.0 + 2.0])
				tool.set_color(Color(0.2, 0.2, 0.2))
				for up: float in [-0.28, 0.30]:
					_iron_band(tool, up, size)
			tool.generate_normals()
			made[size] = tool.commit()
		shape.mesh = made[size]


## The trebuchet and the boards round the cup, which rampart_night.gd has painted as planks, get the same grain.
func _match_the_rest() -> void:
	var oak: Texture2D
	for path: String in _pictures:
		if path.ends_with("oak.webp"):
			oak = _pictures[path]
	if oak == null:
		return
	for called: String in ["trebuchet", "green"]:
		var piece: Node = _course.pieces.get(called)
		for shape in piece.find_children("*", "GeometryInstance3D", true, false) if piece else []:
			var paint: ShaderMaterial = shape.get("material") as ShaderMaterial if shape is CSGBox3D else shape.material_override as ShaderMaterial
			if paint and paint.shader.code.contains("uniform vec3 paint"):
				paint.set_shader_parameter("pine", oak)
				paint.set_shader_parameter("paint", Vector3(0.66, 0.54, 0.41) if called == "green" else Vector3(0.50, 0.40, 0.30))


func _iron_band(tool: SurfaceTool, up: float, size: Vector3) -> void:
	for each: Array in [[Vector3(size.x / 2.0, up, 0), Vector3(0.02, 0.09, size.z + 0.02)], [Vector3(-size.x / 2.0, up, 0), Vector3(0.02, 0.09, size.z + 0.02)],
			[Vector3(0, up, size.z / 2.0), Vector3(size.x + 0.02, 0.09, 0.02)], [Vector3(0, up, -size.z / 2.0), Vector3(size.x + 0.02, 0.09, 0.02)]]:
		_iron(tool, Transform3D(Basis(), each[0]), each[1])


## A round turret hung on the outside of the wall, with a lit window and a flag.
func _turret(along: float, roofed: bool, paint: Material) -> void:
	var middle: Vector3 = _walk.spot(along, -_walk.half(along) - _walk.THICK - OUT)
	var tool := _begin(_walk.STONE, -9.0)
	var top := 5.4 if roofed else 2.1
	if _parts.has("turret_open") and _parts.has("turret_roofed"):
		_stand("turret_roofed" if roofed else "turret_open", Transform3D(_frame(along), middle), -9.0, paint).remove_meta("solid")
		_turret_shade(middle, roofed)
		_flag(middle + (Vector3.UP * 11.0 if roofed else _frame(along) * Vector3(-TURRET + 0.3, top, -1.2)), 2.6 if roofed else 4.6)
		return
	# [radius, height] from the bottom of the bracket to the top of the wall.
	_lathe(tool, middle, [[0.25, -8.6], [0.7, -7.4], [1.2, -6.6], [1.25, -6.2], [1.75, -5.2], [1.8, -4.8], [2.35, -3.6], [2.4, -3.2], [TURRET, -2.2], [TURRET, 0.0], [TURRET + 0.14, 0.05],
		[TURRET + 0.14, 0.3], [TURRET, 0.36], [TURRET, top - 0.35], [TURRET + 0.16, top - 0.2], [TURRET + 0.16, top], [TURRET - 0.55, top], [TURRET - 0.55, 1.0], [0.0, 1.0]])
	if not roofed:
		for i in 9:
			var turn := TAU * i / 9.0 + 0.3
			var way := Vector3(sin(turn), 0, cos(turn))
			# Nothing between the walk and whoever is in there.
			if way.dot(_walk.ahead(along).cross(Vector3.UP)) > 0.55:
				continue
			_box(tool, Transform3D(Basis(Vector3.UP, turn), middle + way * (TURRET - 0.2) + Vector3.UP * (top + 0.55)), Vector3(1.05, 1.1, 0.68), 0.08, 0.03, _dice)
	var panes := _begin(Color.WHITE, 0.0)
	for turn: float in [-1.15, 0.0, 1.15, PI] if roofed else [-1.0, 0.0, 1.0]:
		var face := _frame(along) * Basis(Vector3.UP, turn - PI / 2.0)
		var at := middle + face * Vector3(0, 3.3 if roofed else -1.0, TURRET - 0.02)
		_box(panes, Transform3D(face, at), Vector3(0.5, 1.2, 0.1), 0.0)
		for side: float in [-1.0, 1.0]:
			_box(tool, Transform3D(face, at + face * Vector3(side * 0.36, 0, 0.06)), Vector3(0.22, 1.5, 0.22), 0.04)
		for up: float in [-0.75, 0.75]:
			_box(tool, Transform3D(face, at + face * Vector3(0, up, 0.08)), Vector3(1.05, 0.24, 0.28), 0.05)
	_put(panes, Build.material(Color(1.0, 0.58, 0.20), 1.5)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(tool, paint)
	var tip := middle + Vector3.UP * (top + 0.4)
	if roofed:
		var lead := _begin(Color.WHITE, -9.0)
		_lathe(lead, middle, [[TURRET + 0.45, top - 0.1], [TURRET + 0.42, top + 0.05], [1.75, top + 1.7], [0.9, top + 3.6], [0.12, top + 5.6], [0.0, top + 5.7]], 12, true)
		var slate := StandardMaterial3D.new()
		slate.albedo_color = Color("3b465e")
		slate.roughness = 0.55
		_put(lead, slate)
		tip = middle + Vector3.UP * (top + 5.6)
	else:
		tip += _frame(along) * Vector3(-TURRET + 0.3, -0.4, -1.2)
	_flag(tip, 3.2 if roofed else 4.6)


## What throws a turret's shadow: the same outline without the carving.
func _turret_shade(middle: Vector3, roofed: bool) -> void:
	var tool := _begin(Color.WHITE, 0.0)
	var wide := TURRET - 0.06
	if roofed:
		_lathe(tool, middle, [[0.2, -8.4], [wide, -2.2], [wide, 5.3], [TURRET + 0.3, 5.4], [1.7, 7.0], [0.05, 11.0]], 12)
	else:
		_lathe(tool, middle, [[0.2, -8.4], [wide, -2.2], [wide, 2.0], [0.0, 2.0]], 12)
		for i in 9:
			var turn := TAU * i / 9.0 + 0.3
			_box(tool, Transform3D(Basis(Vector3.UP, turn), middle + Vector3(sin(turn), 0, cos(turn)) * (TURRET - 0.2) + Vector3.UP * 2.6), Vector3(0.95, 1.1, 0.55), 0.0)
	_put(tool, null).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func _lathe(tool: SurfaceTool, middle: Vector3, outline: Array, round_ := 20, flat_ := false) -> void:
	var paths := 0.0
	for i in outline.size() - 1:
		var a := Vector2(outline[i][0], outline[i][1])
		var b := Vector2(outline[i + 1][0], outline[i + 1][1])
		for k in round_:
			var corners := []
			for each: Array in [[a, k], [a, k + 1], [b, k + 1], [b, k]]:
				var turn: float = TAU * each[1] / round_
				corners.append([middle + Vector3(sin(turn) * each[0].x, each[0].y, cos(turn) * each[0].x), Vector2(20.0 + turn * TURRET, middle.y + paths + (each[0] - a).length())])
			for n: int in [0, 2, 1, 0, 3, 2]:
				tool.set_smooth_group(k + i * round_ if flat_ else i)
				tool.set_uv2(corners[n][1])
				tool.add_vertex(corners[n][0])
		paths += a.distance_to(b)
	tool.set_uv2(Vector2.ZERO)


func _flag(at: Vector3, high: float) -> void:
	Build.mesh(self, Build.cylinder_mesh(0.07, high, 0.04), at + Vector3.UP * high / 2.0, Build.material(Color("57524d"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Build.mesh(self, Build.sphere_mesh(0.12, 8), at + Vector3.UP * high, Build.material(Color("c79a3c"))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cloth := PlaneMesh.new()
	cloth.size = Vector2(2.5, 1.6)
	cloth.subdivide_width = 14
	cloth.subdivide_depth = 3
	cloth.orientation = PlaneMesh.FACE_Z
	var shown := Build.mesh(self, cloth, Vector3.ZERO, look(FLAG))
	shown.rotation.y = -0.5
	shown.position = at + Vector3.UP * (high - 0.95) + shown.basis.x * 1.28


## Round the trebuchet and the cup: wheels for winding it, stone shot, and banners on the boards.
func _platform(paint: Material) -> void:
	var long: float = _walk.length()
	var frame := _frame(long)
	var boards: Vector3 = _walk.spot(long, 0, 0)
	var wood := _begin(_walk.TIMBER, 9.0)
	for x: float in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		_box(wood, Transform3D(frame, boards + frame * Vector3(x, 1.6, 0.52)), Vector3(0.5, 6.9, 0.16), 0.03, 0.01, _dice, [9.0, 0.6, x + 20.0])
	_box(wood, Transform3D(frame, boards + frame * Vector3(0, 5.1, 0.15)), Vector3(17.9, 0.32, 1.5), 0.05, 0.0, null, [9.0, 1.0, 5.0])
	_put(wood, paint)
	for x: float in [-6.0, -2.0, 2.0, 6.0]:
		var cloth := PlaneMesh.new()
		cloth.size = Vector2(1.7, 3.6)
		cloth.subdivide_width = 5
		cloth.subdivide_depth = 9
		cloth.orientation = PlaneMesh.FACE_Z
		var hung := look(FLAG)
		hung.set_shader_parameter("hang", 1.0)
		var shown := Build.mesh(self, cloth, boards + frame * Vector3(x, 2.9, 0.80), hung)
		shown.basis = frame
	if not _course.pieces.has("trebuchet"):
		return
	var engine: Vector3 = _course.pieces.trebuchet.position
	var oak := _begin(_walk.TIMBER, 9.0)
	for z: float in [-2.9, 2.9]:
		for i in 14:
			var turn := TAU * i / 14.0
			var way := Vector3(sin(turn), cos(turn), 0)
			var tilt := Basis(Vector3.BACK, -turn)
			_box(oak, Transform3D(tilt, engine + Vector3(-1.9, 2.55, z) + way * 2.0), Vector3(1.02, 0.2, 0.75), 0.02)
			if i % 2 == 0:
				_box(oak, Transform3D(tilt, engine + Vector3(-1.9, 2.55, z) + way * 1.0), Vector3(0.16, 2.0, 0.16), 0.02)
	_box(oak, Transform3D(Basis(), engine + Vector3(-1.9, 2.55, 0)), Vector3(0.36, 0.36, 6.4), 0.08)
	if _parts.has("treadwheel"):
		for z: float in [-2.9, 2.9]:
			_stand("treadwheel", Transform3D(Basis(), engine + Vector3(-1.9, 2.55, z)), 9.0, paint)
	else:
		_put(oak, paint)
	var shot := Build.sphere_mesh(0.62, 20)
	var heap := MultiMesh.new()
	heap.transform_format = MultiMesh.TRANSFORM_3D
	heap.mesh = shot
	var places: Array[Vector3] = []
	for up in 3:
		for a in 3 - up:
			for b in 3 - up:
				places.append(engine + Vector3(3.4 + (a + up * 0.5) * 1.22, 0.62 + up * 0.88, 3.4 + (b + up * 0.5) * 1.22 - 1.0))
	heap.instance_count = places.size()
	for i in places.size():
		heap.set_instance_transform(i, Transform3D(Basis(Vector3(_dice.randf(), 1, _dice.randf()).normalized(), _dice.randf() * TAU), places[i]))
	_many(heap, look(STONE_BALL))


func _many(all: MultiMesh, paint: Material) -> MultiMeshInstance3D:
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = all
	shown.material_override = paint
	add_child(shown)
	return shown


func _plants() -> void:
	var trunks := _begin(Color.WHITE, 0.0)
	var leaves := []
	for each: Array in _data.get("trees", []):
		var size := float(each[2])
		var foot := Vector3(each[0], GROUND, each[1])
		_lathe(trunks, foot, [[0.8 * size, 0.0], [0.5 * size, 1.5 * size], [0.4 * size, 6.0 * size], [0.15 * size, 10.0 * size]], 7)
		var lumps := [[foot + Vector3.UP * 9.0 * size, 4.6 * size]]
		for i in 6:
			var turn := TAU * i / 6.0 + _dice.randf()
			lumps.append([foot + Vector3(sin(turn) * 3.2, 6.6 + _dice.randf() * 3.4, cos(turn) * 3.2) * size, _dice.randf_range(2.3, 3.2) * size])
		for lump: Array in lumps:
			for i in int(26 * lump[1] / size):
				var way := Vector3(_dice.randfn(), _dice.randfn() * 0.9 + 0.15, _dice.randfn()).normalized()
				leaves.append([lump[0] + way * lump[1] * _dice.randf_range(0.8, 1.05) * Vector3(1, 0.8, 1), way, 1.5 * size * _dice.randf_range(0.7, 1.2)])
	var bark := StandardMaterial3D.new()
	bark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bark.albedo_color = Color("191c26")
	if leaves:
		_put(trunks, bark)
		_sprigs(leaves)
	# Ivy: it starts below and has spilled over the top in places.
	for patch: Array in _data.get("ivy", []):
		var ivy := []
		var side := float(patch[1])
		for i in int(patch[2]) * 3:
			var a := float(patch[0]) + _dice.randfn() * 1.5
			var over := absf(_dice.randfn()) * 0.55
			if side > 0.0:
				# Up the outside of the kerb, and a little over it.
				var up := 1.02 - absf(_dice.randfn()) * 1.3
				ivy.append([_walk.spot(a, _walk.half(a) + 0.60 + _dice.randf() * 0.12, up) if up < 0.95 else _walk.spot(a, _walk.half(a) + _dice.randf() * 0.5, 1.05), _frame(a) * Vector3(0.8, 0.6, 0), _dice.randf_range(0.16, 0.30)])
			elif i % 2:
				ivy.append([_walk.spot(a, -_walk.half(a) - 1.36 - _dice.randf() * 0.15, 1.5 - absf(_dice.randfn()) * 2.6), _frame(a) * Vector3(-1, 0.3, 0), _dice.randf_range(0.22, 0.42)])
			else:
				ivy.append([_walk.spot(a, -_walk.half(a) - 0.03 - _dice.randf() * 0.1, 1.55 - over * 1.1), _frame(a) * Vector3(1, 0.4, 0), _dice.randf_range(0.16, 0.30)])
		_sprigs(ivy, Vector3(0.028, 0.055, 0.035), Vector3(0.13, 0.21, 0.13), true)


static var _leaves := {}


## Five leaves in a circle, cut to shape, so that the graphics card has no holes to work out.
static func _sprig(near: bool) -> ArrayMesh:
	if not _leaves.has(near):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var outline := [Vector2(-1, 0), Vector2(-0.35, 0.94), Vector2(0.45, 0.89), Vector2(1, 0), Vector2(0.45, -0.89), Vector2(-0.35, -0.94)]
		if not near:
			outline = [Vector2(-1, 0), Vector2(0.1, 1.2), Vector2(1.05, 0), Vector2(0.1, -1.2)]
		for i in 5:
			var turn := i * 1.2566 + 0.3
			var way := Vector2(cos(turn), sin(turn))
			for k in outline.size() - 2:
				for corner: Vector2 in [outline[0], outline[k + 1], outline[k + 2]]:
					var at := way * (0.52 + corner.x * 0.46) + way.orthogonal() * corner.y * 0.27
					tool.set_uv(corner * 0.5 + Vector2.ONE * 0.5)
					tool.add_vertex(Vector3(at.x, at.y, 0.0) * 0.5)
		tool.index()
		_leaves[near] = tool.commit()
	return _leaves[near]


## Each [place, the way it looks, how big].
func _sprigs(all: Array, dark := Vector3(0.016, 0.028, 0.034), light := Vector3(0.085, 0.135, 0.145), near := false) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.mesh = _sprig(near)
	many.instance_count = all.size()
	var moon := Vector3(0.38, 0.44, 0.81)
	for i in all.size():
		var way: Vector3 = (all[i][1] as Vector3).normalized()
		var tilt := (way + Vector3(_dice.randfn(), _dice.randfn(), _dice.randfn()) * 0.28).normalized()
		var turned := Basis(Quaternion(Vector3.BACK, tilt)) * Basis(Vector3.BACK, _dice.randf() * TAU)
		many.set_instance_transform(i, Transform3D(turned.scaled_local(Vector3.ONE * all[i][2]), all[i][0]))
		many.set_instance_custom_data(i, Color(0.25 + 0.75 * maxf(way.dot(moon), 0.0), 0.55 + 0.45 * way.y, _dice.randf(), 0))
	var paint := look(LEAF)
	paint.set_shader_parameter("dark", dark)
	paint.set_shader_parameter("light", light)
	_many(many, paint).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
