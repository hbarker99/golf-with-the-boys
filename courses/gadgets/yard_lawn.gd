extends Node3D
## The look of the castle's lawn: mown stripes, worn patches and the gravel drive along
## `drive`, a list of [x, z, x, z, half width], with a round of gravel for each `rounds`,
## [x, z, radius]. It's drawn instead of the `lawn` piece, which is what the ball rolls on.

const LAWN := """
shader_type spatial;
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
uniform vec4 stretches[8];
uniform float halves[8];
uniform vec3 rounds[4];
varying vec3 here;
float smoothly(vec2 p) {
	return texture(noise, p / 64.0).r;
}
void vertex() {
	here = VERTEX;
}
void fragment() {
	vec2 p = here.xz;
	float clear = 1.0 - smoothstep(0.02, 0.12, length(fwidth(p)));
	float broad = smoothly(p * 0.11) * 0.6 + smoothly(p * 0.31 + 20.0) * 0.4;
	float patches = smoothly(p * 0.7 + 9.0) * 0.6 + smoothly(p * 1.9) * 0.4;
	float stripe = p.x * 0.27;
	float mown = smoothstep(0.44, 0.56, abs(fract(stripe) - 0.5) * 2.0);
	vec3 grass = mix(vec3(0.165, 0.225, 0.062), vec3(0.215, 0.285, 0.088), mown * 0.75);
	grass *= 0.84 + 0.32 * patches;
	// Dry in places, as it is by the end of summer.
	grass = mix(grass, vec3(0.31, 0.29, 0.13), smoothstep(0.52, 0.78, broad) * 0.55);
	grass *= mix(1.0, 0.78 + 0.44 * smoothly(p * vec2(23.0, 15.0)), clear * 0.8);
	// Daisies.
	vec2 cell = floor(p * 3.0);
	float pick = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	vec2 at = fract(p * 3.0) - 0.5 - 0.5 * (vec2(fract(pick * 57.0), fract(pick * 91.0)) - 0.5);
	grass = mix(grass, vec3(0.75, 0.74, 0.66), step(0.955, pick) * step(0.45, broad) * (1.0 - smoothstep(0.08, 0.13, length(at))) * clear);
	float far = 100.0;
	for (int i = 0; i < 8; i++) {
		vec2 a = stretches[i].xy;
		vec2 along = stretches[i].zw - a;
		float t = clamp(dot(p - a, along) / max(dot(along, along), 0.01), 0.0, 1.0);
		far = min(far, halves[i] > 0.0 ? length(p - a - along * t) - halves[i] : 100.0);
	}
	for (int i = 0; i < 4; i++) {
		far = min(far, rounds[i].z > 0.0 ? length(p - rounds[i].xy) - rounds[i].z : 100.0);
	}
	float ragged = far + 0.5 * (patches - 0.5);
	float stones = smoothly(p * 26.0);
	vec3 gravel = mix(vec3(0.36, 0.32, 0.26), vec3(0.45, 0.405, 0.335), broad) * (0.82 + 0.3 * patches);
	gravel *= mix(1.0, 0.92 + 0.16 * stones, clear);
	// Two paler lines where the wheels go.
	gravel *= 1.0 + 0.1 * smoothstep(0.7, 0.2, abs(-far - 2.4));
	float path = smoothstep(0.10, -0.06, ragged);
	grass = mix(grass, vec3(0.27, 0.225, 0.13), smoothstep(1.3, 0.0, ragged) * 0.6 * patches);
	ALBEDO = mix(grass, gravel, path);
	vec2 tip = vec2(smoothly(p * 9.0) - smoothly(p * 9.0 + vec2(1.5, 0.0)), smoothly(p * 9.0) - smoothly(p * 9.0 + vec2(0.0, 1.5)));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(tip.x, 0.0, tip.y, 0.0)).xyz * 0.55 * clear);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""


var _on: Course


func _ready() -> void:
	if _on:
		_hide_plain.call_deferred(_on)


func setup(piece: Piece) -> void:
	var course := piece.course
	var models: GDScript = course.gadget("yard_models.gd")
	var street: GDScript = course.gadget("lincoln_street.gd")
	var look: ShaderMaterial = models.look(LAWN)
	look.set_shader_parameter("noise", street._noise())
	var stretches := PackedVector4Array()
	var halves := PackedFloat32Array()
	for i in 8:
		var each: Array = piece.data.drive[i] if i < piece.data.drive.size() else [0, 0, 0, 0, 0]
		stretches.append(Vector4(each[0], each[1], each[2], each[3]))
		halves.append(each[4])
	look.set_shader_parameter("stretches", stretches)
	look.set_shader_parameter("halves", halves)
	var rounds := PackedVector3Array()
	for i in 4:
		var each: Array = piece.data.rounds[i] if i < piece.data.rounds.size() else [0, 0, 0]
		rounds.append(Vector3(each[0], each[1], each[2]))
	look.set_shader_parameter("rounds", rounds)
	Build.mesh(self, _sheet(course, str(piece.data.lawn)), Vector3.ZERO, look)
	_on = course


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
