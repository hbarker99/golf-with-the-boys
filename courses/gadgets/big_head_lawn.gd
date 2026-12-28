extends Node3D
## The look of the lawn in front of the giant head: mown stripes, a trodden path along `way`,
## a list of [x, z, x, z], and the `tongue`, [front z, back z, half width at each]. It's drawn
## instead of the `lawn` piece, which is what the ball rolls on.

const LAWN := """
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 stretches[6];
uniform vec4 tongue;
varying vec3 here;
float smoothly(vec2 p) {
	return texture(noise, p / 64.0).r;
}
void vertex() {
	here = VERTEX;
}
void fragment() {
	vec2 p = here.xz;
	float patches = smoothly(p * 0.7 + 9.0) * 0.6 + smoothly(p * 1.9) * 0.4;
	float far = 100.0;
	for (int i = 0; i < 6; i++) {
		vec2 along = stretches[i].zw - stretches[i].xy;
		float t = clamp(dot(p - stretches[i].xy, along) / max(dot(along, along), 0.01), 0.0, 1.0);
		far = min(far, length(p - stretches[i].xy - along * t));
	}
	float mown = smoothstep(0.44, 0.56, abs(fract((p.x + p.y) * 0.13) - 0.5) * 2.0);
	vec3 rough = vec3(0.155, 0.235, 0.07) * (0.7 + 0.6 * patches);
	vec3 fair = mix(vec3(0.17, 0.27, 0.065), vec3(0.235, 0.345, 0.095), mown) * (0.86 + 0.28 * patches);
	vec3 color = mix(fair, rough, smoothstep(7.2, 7.8, far + 0.4 * (patches - 0.5)));
	color *= 0.82 + 0.36 * smoothly(p * vec2(23.0, 15.0));
	// The tongue: darker down the middle, bumpy, and paler at its tip.
	float back = clamp((tongue.x - p.y) / (tongue.x - tongue.y), 0.0, 1.6) * step(-72.5, p.y);
	float wide = mix(tongue.z, tongue.w, min(back, 1.0)) * sqrt(clamp(back * 9.0, 0.0, 1.0)) + 0.35;
	float in_it = (1.0 - smoothstep(wide - 0.05, wide + 0.05, abs(p.x))) * step(0.001, back);
	float bumps = smoothstep(0.62, 0.80, smoothly(p * 14.0));
	vec3 pink = mix(vec3(0.46, 0.125, 0.13), vec3(0.30, 0.055, 0.07), exp(-p.x * p.x * 1.4) * 0.75);
	pink = mix(pink, vec3(0.60, 0.25, 0.24), bumps * 0.4) * (0.9 + 0.2 * patches);
	pink *= mix(1.0, 0.55, smoothstep(1.0, 1.35, back));
	ALBEDO = mix(color, pink, in_it);
	ROUGHNESS = mix(0.95, 0.38, in_it);
	SPECULAR = mix(0.15, 0.5, in_it);
}
"""

const HEDGE := """
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 here;
varying vec3 out_;
void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}
void fragment() {
	vec2 at = abs(out_.y) > 0.5 ? here.xz : vec2(here.x + here.z, here.y);
	float leaves = texture(noise, at / 3.0).r * 0.6 + texture(noise, at / 1.1 + 0.3).r * 0.4;
	ALBEDO = mix(vec3(0.045, 0.10, 0.025), vec3(0.17, 0.28, 0.065), smoothstep(0.25, 0.75, leaves)) * mix(0.65, 1.0, smoothstep(0.0, 1.6, here.y));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""


func setup(piece: Piece) -> void:
	var course := piece.course
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = LAWN
	look.set_shader_parameter("noise", _noise())
	var stretches := PackedVector4Array()
	for i in 6:
		var each: Array = piece.data.way[mini(i, piece.data.way.size() - 1)]
		stretches.append(Vector4(each[0], each[1], each[2], each[3]))
	look.set_shader_parameter("stretches", stretches)
	var t: Array = piece.data.tongue
	look.set_shader_parameter("tongue", Vector4(t[0], t[1], t[2], t[3]))
	Build.mesh(self, _sheet(course, str(piece.data.lawn)), Vector3.ZERO, look)
	_hide_plain.call_deferred(course)
	_surroundings(piece)
	if piece.data.has("hedge"):
		_hedge(piece.data.hedge)


## A clipped hedge along a line of points. It's solid, so a ball can be played off it.
func _hedge(from: Dictionary) -> void:
	var high := float(from.high)
	var thick := float(from.thick)
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = HEDGE
	paint.set_shader_parameter("noise", _noise())
	var body := StaticBody3D.new()
	body.collision_layer = Build.SOLID
	add_child(body)
	for i in from.line.size() - 1:
		var a := Vector3(from.line[i][0], 0, from.line[i][1])
		var b := Vector3(from.line[i + 1][0], 0, from.line[i + 1][1])
		var turn := Vector3(0, atan2(b.x - a.x, b.z - a.z), 0)
		var box := Vector3(thick, high + 1.0, a.distance_to(b) + 0.35)
		Build.mesh(self, Build.box_mesh(box), (a + b) / 2.0 + Vector3.UP * (high - 1.0) / 2.0, paint).rotation = turn
		var shape := Build.collision(body, Build.box_shape(box), (a + b) / 2.0 + Vector3.UP * (high - 1.0) / 2.0)
		shape.rotation = turn


## Lincoln's sky, trees all round the lawn, and the cathedral on its hill behind them.
func _surroundings(piece: Piece) -> void:
	var course := piece.course
	var sky: GDScript = course.gadget("lincoln_view.gd")
	if sky:
		var weather: Node3D = sky.new()
		weather._course = course
		add_child(weather)
	var field := StandardMaterial3D.new()
	field.albedo_color = Color(0.36, 0.45, 0.24)
	field.roughness = 1.0
	Build.mesh(self, Build.cylinder_mesh(620.0, 0.5), Vector3(0, -1.5, 0), field)
	var hill: Array = piece.data.get("hill", [])
	if hill.size() == 5:
		var top := Vector3(hill[0], hill[1], hill[2])
		var mound := Build.mesh(self, Build.sphere_mesh(1.0), Vector3(top.x, -2.0, top.z), field)
		mound.scale = Vector3(210, top.y + 5.0, 150)
		_cathedral(course, top, float(hill[3]), float(hill[4]))
	if sky:
		_trees(course, sky, hill)


func _cathedral(course: Course, at: Vector3, turn: float, size: float) -> void:
	var code: GDScript = course.gadget("lincoln_street.gd")
	var path := course.gadget_folder.path_join("../models/lincoln-cathedral.glb").simplify_path()
	if code == null or not FileAccess.file_exists(path):
		return
	var street: Node3D = code.new()
	street._course = course
	add_child(street)
	street.set_physics_process(false)
	if not street._read(path):
		return
	var middle := Vector3.ZERO
	for part: Array in street._scenes[path]:
		var box: AABB = (part[0] as Mesh).get_aabb()
		middle = Vector3(box.get_center().x, box.position.y, box.get_center().z)
		break
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = turn
	holder.scale = Vector3.ONE * size
	add_child(holder)
	for part: Array in street._scenes[path]:
		var shown := MeshInstance3D.new()
		shown.mesh = part[0]
		shown.position = -middle
		shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(shown)


func _trees(course: Course, sky: GDScript, hill: Array) -> void:
	var area := course.area()
	var dice := RandomNumberGenerator.new()
	dice.seed = 12
	var places := []
	for row in 3:
		var edge := area.grow(1.0 + row * 9.0)
		var around := 2.0 * (edge.size.x + edge.size.y)
		var gone := 0.0
		while gone < around:
			var x := clampf(gone, 0, edge.size.x) - clampf(gone - edge.size.x - edge.size.y, 0, edge.size.x)
			var z := clampf(gone - edge.size.x, 0, edge.size.y) - clampf(gone - 2.0 * edge.size.x - edge.size.y, 0, edge.size.y)
			var tall := dice.randf_range(3.5, 6.0) + row * 2.2
			places.append([Vector3(edge.position.x + x + dice.randf_range(-1.5, 1.5), 1.0, edge.position.y + z + dice.randf_range(-1.5, 1.5)), tall])
			gone += tall * 0.95
	if hill.size() == 5:
		for i in 150:
			var turn := TAU * i / 150.0 + dice.randf_range(-0.05, 0.05)
			var out := dice.randf_range(0.42, 0.95)
			var high := sqrt(1.0 - out * out) * (float(hill[1]) + 5.0) - 2.0
			places.append([Vector3(float(hill[0]) + cos(turn) * out * 210.0, high, float(hill[2]) + sin(turn) * out * 150.0), dice.randf_range(8.0, 14.0)])
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = sky._crown([9, 7])
	many.instance_count = places.size()
	for i in places.size():
		var tall: float = places[i][1]
		var wide := tall * dice.randf_range(0.55, 0.75)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(wide, tall * 0.62, wide)), places[i][0] + Vector3.UP * tall * 0.45))
		var green := Color(0.17, 0.27, 0.09).lerp(Color(0.30, 0.36, 0.12), dice.randf())
		many.set_instance_color(i, green * dice.randf_range(0.8, 1.15))
	var shown := MultiMeshInstance3D.new()
	shown.multimesh = many
	shown.material_override = paint
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shown)


static func _noise() -> Texture2D:
	var picks := RandomNumberGenerator.new()
	picks.seed = 5
	var dots := Image.create_empty(64, 64, false, Image.FORMAT_L8)
	for y in 64:
		for x in 64:
			dots.set_pixel(x, y, Color.from_hsv(0, 0, picks.randf()))
	dots.resize(256, 256, Image.INTERPOLATE_CUBIC)
	dots.generate_mipmaps()
	return ImageTexture.create_from_image(dots)


## The same shape as the piece the ball rolls on, but smooth.
func _sheet(course: Course, file: String) -> Mesh:
	var from := course.ground(file)
	var rows: Array[PackedFloat32Array] = Ground._smooth(from.heights)
	var fine := float(from.step) / Ground.CUTS
	var wide := rows[0].size()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var order := PackedInt32Array()
	for j in rows.size():
		for i in wide:
			points.append(Vector3(float(from.corner[0]) + i * fine, rows[j][i], float(from.corner[1]) + j * fine))
			var x := rows[j][maxi(i - 1, 0)] - rows[j][mini(i + 1, wide - 1)]
			var z := rows[maxi(j - 1, 0)][i] - rows[mini(j + 1, rows.size() - 1)][i]
			normals.append(Vector3(x, 2.0 * fine, z).normalized())
			if i and j:
				var k := j * wide + i
				order.append_array([k - wide - 1, k - wide, k, k - wide - 1, k, k - 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = order
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


func _hide_plain(course: Course) -> void:
	if not is_inside_tree() or not course.pieces.has("lawn"):
		return
	for each: MeshInstance3D in course.pieces.lawn.find_children("*", "MeshInstance3D", true, false):
		each.visible = false
	# The green is part of the tongue, so no squares on it.
	if course.pieces.has("green"):
		var pink := StandardMaterial3D.new()
		pink.albedo_color = Color(0.78, 0.36, 0.38)
		pink.roughness = 0.5
		for slab: CSGBox3D in course.pieces.green.find_children("*", "CSGBox3D", true, false):
			slab.material = pink
