extends RefCounted
## What the gadgets of the Castle Hill square share: its models, its people's clothes and
## legs, and how high the ground is. Places are in real metres, as in the ground file:
## x east, z south, and `scale` makes them the game's.

## Legs, arms and a kick for somebody who stands up straight in their model.
const WALK := """
shader_type spatial;
uniform float tall = 1.7;
uniform float stride = 0.0;
uniform float swing = 0.45;
uniform float kick = 0.0;
varying vec3 paint;
vec2 turned(vec2 at, float by) {
	return vec2(at.x * cos(by) - at.y * sin(by), at.x * sin(by) + at.y * cos(by));
}
void vertex() {
	paint = COLOR.rgb;
	vec3 at = VERTEX / tall;
	vec3 way = NORMAL;
	float side = smoothstep(-0.02, 0.02, at.x) * 2.0 - 1.0;
	float arm = smoothstep(0.112, 0.135, abs(at.x)) * smoothstep(0.86, 0.80, at.y);
	float leg = smoothstep(0.54, 0.46, at.y) * (1.0 - arm);
	float step_now = sin(stride) * side;
	// Below the knee first, then all of it from the hip.
	float knee = smoothstep(0.31, 0.25, at.y) * leg * swing * 1.7 * max(0.0, cos(stride) * side) * (1.0 - kick);
	at.yz = turned(at.yz - vec2(0.285, 0.0), knee) + vec2(0.285, 0.0);
	float hip = leg * (-step_now * swing * (1.0 - kick) - kick * max(side, 0.0) * 1.25);
	at.yz = turned(at.yz - vec2(0.53, 0.0), hip) + vec2(0.53, 0.0);
	float shoulder = arm * step_now * swing * 0.8;
	at.yz = turned(at.yz - vec2(0.80, 0.0), shoulder) + vec2(0.80, 0.0);
	way.yz = turned(way.yz, knee + hip + shoulder);
	at.y += 0.012 * abs(cos(stride)) * min(1.0, swing * 3.0);
	VERTEX = at * tall;
	NORMAL = way;
}
void fragment() {
	ALBEDO = paint;
	ROUGHNESS = 0.85;
}
"""

static var _meshes := {}
static var _walk: Shader
static var _cloth: StandardMaterial3D


static func mesh(course: Course, name: String) -> Mesh:
	if _meshes.is_empty():
		var path := course.gadget_folder.path_join("../models/lincoln-square.glb").simplify_path()
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
			course.problem.emit("The model lincoln-square.glb doesn't work")
			return null
		var made := document.generate_scene(state)
		for each: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			_meshes[str(each.name)] = each.mesh
		made.queue_free()
	return _meshes.get(name)


## Paint for things that carry their colours in their corners.
static func cloth() -> StandardMaterial3D:
	if _cloth == null:
		_cloth = StandardMaterial3D.new()
		_cloth.vertex_color_use_as_albedo = true
		_cloth.roughness = 0.85
	return _cloth


static func legs(tall: float) -> ShaderMaterial:
	if _walk == null:
		_walk = Shader.new()
		_walk.code = WALK
	var made := ShaderMaterial.new()
	made.shader = _walk
	made.set_shader_parameter("tall", tall)
	return made


## The height of the ground at a real place.
static func height(file: Dictionary, x: float, z: float) -> float:
	var near: Dictionary = file.near
	var at := (Vector2(x, z) - Vector2(near.at[0], near.at[1])) / float(near.step)
	var rows: Array = near.heights
	var i := clampi(int(at.x), 0, rows[0].size() - 2)
	var j := clampi(int(at.y), 0, rows.size() - 2)
	var u := clampf(at.x - i, 0.0, 1.0)
	var v := clampf(at.y - j, 0.0, 1.0)
	return lerpf(lerpf(rows[j][i], rows[j][i + 1], u), lerpf(rows[j + 1][i], rows[j + 1][i + 1], u), v)


## East and north of the map's middle, and how far above the ground, to a place in the game.
static func place(file: Dictionary, east: float, north: float, up := 0.0) -> Vector3:
	var x := east - 3.0
	var z := 150.0 - north
	return Vector3(x, height(file, x, z) + up, z) * float(file.scale)


static func say(who: Node3D, text: String, high: float) -> void:
	var words := Label3D.new()
	words.text = text
	words.font_size = 64
	words.outline_size = 18
	words.pixel_size = 0.0075
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3(0, high, 0)
	who.add_child(words)
	var gone := words.create_tween()
	gone.tween_interval(1.8)
	gone.tween_property(words, "modulate:a", 0.0, 0.4)
	gone.parallel().tween_property(words, "outline_modulate:a", 0.0, 0.4)
	gone.tween_callback(words.queue_free)
