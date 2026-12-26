extends Node3D
## A black hole in the middle of a flat disc, which is the cup. It pulls harder the closer a
## ball gets: `pull` metres a second squared at `edge` metres from the middle, and with the
## square of the distance from there. A ball that reaches the middle at less than `swallow`
## metres a second is in. A faster one is slung straight out again. `swirl` is how much it
## drags balls round with it, and `radius` how big the disc is.

const HOLE := 2.4
const MOST := 45.0
const LEAVE := 1.2

var _course: Course
var _radius := 45.0
var _pull := 6.0
var _edge := 12.0
var _swallow := 17.0
var _swirl := 0.25
var _look: ShaderMaterial
var _slung := {}

const DISC := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
const vec3 above = vec3(0.0, 1.0, 0.0);
uniform float radius = 45.0;
uniform float time = 0.0;
uniform sampler2D clay : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float far = length(at.xz);
	float round_way = atan(at.z, at.x);
	// Arms that wind up tighter towards the middle, and turn with it.
	float arm = sin(round_way * 3.0 + 9.0 * log(max(far, 1.0)) - time * 1.3);
	// Thumbprints that go round with everything else, slower further out.
	float turned = -time * 0.05;
	vec2 floor_at = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * at.xz;
	vec4 press = texture(clay, floor_at / 5.0);
	float cloud = texture(clay, floor_at / 31.0).a - 0.5;
	arm += cloud * 1.3;
	float band = smoothstep(-0.12, 0.12, arm);
	vec3 outer = mix(vec3(0.15, 0.06, 0.30), vec3(0.23, 0.09, 0.41), band);
	vec3 inner = mix(vec3(0.70, 0.13, 0.05), vec3(0.95, 0.36, 0.09), band);
	float heat = smoothstep(radius * 0.62, 5.0, far);
	vec3 color = mix(outer, inner, heat);
	// Rolled out in strips and pressed together, with a crease where they meet.
	float crease = 1.0 - smoothstep(0.0, 0.22, abs(arm));
	color *= 1.0 - 0.3 * crease;
	color *= (0.8 + 0.4 * press.b) * (0.9 + 0.45 * (press.a - 0.5));
	ALBEDO = color;
	EMISSION = color * heat * 0.3;
	ROUGHNESS = 0.7;
	vec2 slope = (press.rg - 0.5) * 1.5 * (1.0 - smoothstep(30.0, 90.0, length(VERTEX)));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(above - vec3(slope.x, 0.0, slope.y)), 0.0)).xyz);
}
"""


static var _shader: Shader
static var _clay: Texture2D


## Paint that the ride to this hole needs ready before it sets off.
static func looks_ahead(from: Course) -> Array:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = DISC
		_clay = _load_clay(from)
	var look := ShaderMaterial.new()
	look.shader = _shader
	look.set_shader_parameter("clay", _clay)
	return [look]


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", _radius)
	_pull = piece.number("pull", _pull)
	_edge = piece.number("edge", _edge)
	_swallow = piece.number("swallow", _swallow)
	_swirl = piece.number("swirl", _swirl)
	var floor_body := StaticBody3D.new()
	add_child(floor_body)
	var slab := CylinderShape3D.new()
	slab.radius = _radius
	slab.height = 2.0
	Build.collision(floor_body, slab, Vector3.DOWN)
	_look = looks_ahead(_course)[0]
	_look.set_shader_parameter("radius", _radius)
	var disc := Build.cylinder_mesh(_radius, 2.0)
	disc.radial_segments = 96
	Build.mesh(self, disc, Vector3.DOWN, _look)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color.BLACK
	var hole := Build.mesh(self, Build.sphere_mesh(HOLE, 40), Vector3.ZERO, dark)
	# So that the clay look leaves it black.
	hole.set_meta("clay_done", true)
	var ring := TorusMesh.new()
	ring.inner_radius = HOLE + 0.15
	ring.outer_radius = HOLE + 0.65
	ring.rings = 64
	Build.mesh(self, ring, Vector3.UP * 0.05, Build.material(Color("ffd9a0"), 1.2))


static func _load_clay(from: Course) -> Texture2D:
	var path := from.gadget_folder.path_join("../textures/clay.png").simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		picture = Image.create(4, 4, false, Image.FORMAT_RGBA8)
		picture.fill(Color(0.5, 0.5, 0.5, 0.5))
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _process(_delta: float) -> void:
	_look.set_shader_parameter("time", _course.clock)


func _physics_process(delta: float) -> void:
	for ball: Variant in _slung.keys():
		_slung[ball] -= delta
		if _slung[ball] <= 0.0:
			_slung.erase(ball)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		var out := ball.global_position - global_position
		var high := out.y
		out.y = 0.0
		var far := out.length()
		if far > _radius + 6.0 or high < -1.5 or high > 14.0 or _slung.has(ball):
			continue
		if far < HOLE + Ball.RADIUS and high < HOLE:
			_arrive(ball)
			continue
		var pull := minf(MOST, _pull * pow(_edge / maxf(far, 0.5), 2.0))
		if ball.settled and pull < Ball.RESTING_GRIP:
			continue
		var inward := -out / far
		ball.linear_velocity += (inward + inward.cross(Vector3.UP) * _swirl) * pull * delta


func _arrive(ball: Ball) -> void:
	var speed := ball.linear_velocity.length()
	if speed <= _swallow:
		_course.announce(self, &"swallow", [])
		_course.ball_holed.emit(ball)
		return
	_slung[ball] = LEAVE
	# Straight through and out of the other side, faster than it came.
	var way := ball.linear_velocity.slide(Vector3.UP).normalized()
	ball.global_position = global_position + way * (HOLE + 0.4) + Vector3.UP * (Ball.RADIUS + 0.3)
	ball.launch(way * speed * 1.25 + Vector3.UP * 5.0)
	_course.announce(self, &"sling", [])


func swallow() -> void:
	_course.whoosh.emit(global_position)


func sling() -> void:
	_course.whoosh.emit(global_position)
