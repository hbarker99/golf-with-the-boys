extends Node3D
## A polished floor for the nave: the arches and the windows show in it, more the flatter you look along it. Only
## the floor's paint changes, over nave_room.gd's own, and only for as long as it's day. When the show starts,
## boss_show.gd puts its own paint on the floor and nothing here gets in its way. Take the piece out for the dull floor.
##
## What it shows was photographed ahead from PLACES along the middle, without the chairs, the moon or anybody in it:
## `lincoln-nave-mirror.webp`, one strip for each place.

const POLISH := """uniform sampler2D mirror : filter_linear, repeat_disable;
uniform float many = 6.0;
uniform float first = -4.0;
uniform float apart = -17.0;
// The room is taken for a box, up to the pillars and the vault, so that things show where they stand.
vec3 one_way(vec3 at, vec3 way, float place) {
	vec3 low = vec3(-11.0, -30.0, -112.0);
	vec3 high = vec3(11.0, 33.0, 9.0);
	vec3 far = max((low - at) / way, (high - at) / way);
	vec3 to = normalize(at + way * min(far.x, min(far.y, far.z)) - vec3(0.0, 3.0, first + apart * place));
	float down = clamp(acos(clamp(to.y, -1.0, 1.0)) / PI * 2.0, 0.004, 0.996);
	return texture(mirror, vec2(clamp(atan(to.x, -to.z) / TAU + 0.5, 0.001, 0.999), (place + down) / many)).rgb;
}
vec3 shown(vec3 at, vec3 way) {
	way += vec3(equal(way, vec3(0.0))) * 0.0001;
	float along = clamp((at.z - first) / apart, 0.0, many - 1.0);
	float place = min(floor(along), many - 2.0);
	return mix(one_way(at, way, place), one_way(at, way, place + 1.0), smoothstep(0.25, 0.75, along - place));
}
void fragment() {"""
const LAST := "	ROUGHNESS = 1.0;"
const SHINE := """	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float edge_on = 1.0 - clamp(look.y, 0.0, 1.0);
	// Every stone was laid a little differently, and the joints don't shine.
	float dark = dot(own, vec3(0.33));
	vec2 stone = floor(on_floor.xz / vec2(1.6, 1.6));
	vec2 lean = fract(sin(vec2(dot(stone, vec2(12.99, 78.23)), dot(stone, vec2(39.3, 11.1)))) * 43758.5) - 0.5;
	vec3 out_ = normalize(vec3(lean.x * 0.012, 1.0, lean.y * 0.012));
	vec3 way = reflect(-look, out_);
	way.y = abs(way.y);
	vec3 side = normalize(vec3(-way.z, 0.0, way.x));
	vec3 seen = shown(on_floor, way) * 0.4 + 0.2 * (shown(on_floor, way + vec3(0.0, 0.05, 0.0)) + shown(on_floor, way + side * 0.012) + shown(on_floor, way - side * 0.012));
	float gloss = (0.05 + 0.62 * pow(edge_on, 3.5)) * smoothstep(0.10, 0.45, dark);
	EMISSION = mix(EMISSION, EMISSION * 0.55 + seen * seen * 0.95, gloss);
	ALBEDO *= 1.0 - gloss;
	ROUGHNESS = 1.0;"""

static var _mirror: Texture2D

var _course: Course


func setup(piece: Piece) -> void:
	_course = piece.course


func _ready() -> void:
	_lay.call_deferred()


func _lay() -> void:
	if not is_inside_tree() or not _course.pieces.has("nave"):
		return
	if _mirror == null:
		var path := _course.gadget_folder.path_join("../textures/lincoln-nave-mirror.webp").simplify_path()
		var made := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		if made == null:
			_course.problem.emit("The nave's reflections are missing, so its floor stays dull")
			return
		_mirror = ImageTexture.create_from_image(made)
	for shown: MeshInstance3D in _course.pieces.nave.find_children("*", "MeshInstance3D", true, false):
		var dull := shown.mesh.surface_get_material(0) as ShaderMaterial if shown.mesh else null
		if dull and "varying vec3 on_floor;" in dull.shader.code and shown.get_surface_override_material(0) == null:
			var bright: ShaderMaterial = _course.gadget("nave_room.gd").paint(dull.shader.code.replace("void fragment() {", POLISH).replace(LAST, SHINE))
			for called: String in ["picture", "light", "tint", "glow", "shaded", "cup"]:
				var own: Variant = dull.get_shader_parameter(called)
				if own != null:
					bright.set_shader_parameter(called, own)
			bright.set_shader_parameter("mirror", _mirror)
			shown.set_surface_override_material(0, bright)
