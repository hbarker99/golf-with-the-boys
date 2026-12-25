extends Node3D
## Makes it plain that you are under water: the view goes blue and wavers, sunlight ripples
## over everything, specks drift past, balls trail bubbles and sounds are muffled. It only
## changes what you see and hear, and works wherever Water says there is water.
##
## `color` is the water far away, `clear` how many metres you can see before half of
## everything is lost in it, `ripples` how strong the sunlight is, `waver` how much the
## picture moves, `specks` how many drift about, and `rising` how many bubbles go up round you. All of it fades in as the camera goes
## under. A gadget named in `of` can have a waterline that crosses the picture: it needs
## eye_depth(point), the metres of water above a point, or less than nothing in the air.

const FAR := 100.0
## A line across the picture is only drawn this close to it.
const NEAR_LINE := 0.6

## Sits just in front of the camera, before anything see-through is drawn.
const WATER := """
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D depths : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D sea : repeat_enable, filter_linear_mipmap;
uniform vec3 color : source_color;
uniform float clear = 40.0;
uniform float ripples = 1.0;
uniform float amount = 0.0;
uniform float under = 100.0;
uniform vec3 above = vec3(0.0, 1.0, 0.0);
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() {
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, texture(depths, SCREEN_UV).r) * 2.0 - 1.0, 1.0);
	vec3 place = seen.xyz / seen.w;
	float away = min(length(place), 500.0);
	vec3 way = place / max(length(place), 0.001);
	float wet = amount * step(0.0, under - dot(way, above) * 0.3);
	vec3 world = (INV_VIEW_MATRIX * vec4(place, 1.0)).xyz;
	float lost = 1.0 - exp2(-away / clear);
	vec3 n = normalize(cross(dFdx(world), dFdy(world)));
	vec2 at = world.xz + world.y * vec2(0.4, 0.25);
	float net = min(texture(sea, at * 0.055 + TIME * vec2(0.013, 0.008)).r, texture(sea, at.yx * 0.044 - TIME * vec2(0.009, 0.014)).r);
	net = net * net * 2.6 * smoothstep(0.05, 0.6, abs(n.y)) * smoothstep(400.0, 200.0, away);
	ALBEDO = (color * lost + vec3(0.62, 0.95, 0.85) * net * ripples * (1.0 - lost)) * wet;
	ALPHA = lost * wet;
}
"""

## Over the whole picture, but under the writing on the screen.
const VIEW := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D picture : hint_screen_texture, filter_linear, repeat_disable;
uniform vec3 color : source_color;
uniform float waver = 1.0;
uniform float amount = 0.0;
// 1 just after going under or coming up, and then back to 0
uniform float splash = 0.0;
uniform float under = 100.0;
uniform vec3 above = vec3(0.0, 1.0, 0.0);
uniform vec2 wide = vec2(1.0, 0.6);
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 mid = uv - 0.5;
	vec3 way = normalize(vec3(mid.x * wide.x * 2.0, -mid.y * wide.y * 2.0, -1.0));
	float line = under - dot(way, above) * 0.3 + 0.008 * sin(mid.x * 21.0 + TIME * 2.3) + 0.005 * sin(mid.x * 47.0 - TIME * 3.1);
	float wet = amount * smoothstep(-0.002, 0.002, line);
	float edge = smoothstep(0.12, 0.75, length(mid * vec2(1.0, 0.8)));
	// Calm where the ball is, so that it never gets in the way of aiming.
	float much = wet * (0.0011 + 0.0050 * edge) * waver + 0.012 * splash;
	vec2 to = vec2(sin(uv.y * 17.0 + TIME * 1.5) + 0.6 * sin(uv.y * 31.0 - TIME * 2.1), 0.7 * cos(uv.x * 14.0 + TIME * 1.2) + 0.4 * sin(uv.x * 27.0 + TIME * 1.9));
	vec2 from = clamp(uv + to * much, vec2(0.001), vec2(0.999));
	vec2 fringe = mid * 0.007 * edge * wet;
	vec3 got = texture(picture, from).rgb;
	if (edge * wet > 0.02) got.rb = vec2(texture(picture, from + fringe).r, texture(picture, from - fringe).b);
	vec3 tinted = got * mix(vec3(1.0), vec3(0.82, 1.0, 1.03), wet);
	tinted = mix(tinted, color * 0.55, wet * 0.62 * edge * edge);
	float rim = under < 5.0 ? exp(-abs(line) * 90.0) : 0.0;
	COLOR = vec4(tinted + vec3(0.55, 0.75, 0.75) * rim * amount, 1.0);
}
"""

const BUBBLE := """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float spot = smoothstep(0.90, 0.97, dot(normalize(NORMAL), normalize(vec3(-0.4, 0.6, 0.7))));
	ALBEDO = vec3(0.88, 1.0, 1.0);
	ALPHA = clamp(0.10 + 0.75 * pow(edge, 2.0) + spot, 0.0, 0.95) * COLOR.a;
}
"""

const MUFFLED := 750.0
const OPEN := 20500.0

var _course: Course
var _data := {}
var _of: Node
var _water: ShaderMaterial
var _view: ShaderMaterial
var _sheet: MultiMeshInstance3D
var _layer: CanvasLayer
var _drift: CPUParticles3D
var _rising: CPUParticles3D
var _bubble: ShaderMaterial
var _bead: SphereMesh
var _trails := {}
## How much of the haze and the sunlight this still draws, from 0 to 1. That costs a lot of
## work for every point of the picture, so a look with fog of its own can take it over.
var share := 1.0
var _clear := 40.0
var _ripples := 1.0
var _amount := 0.0
var _splash := 0.0
var _filter: AudioEffectLowPassFilter
var _color := Color.WHITE
var _air: Environment
var _air_was := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_data = piece.data


func _ready() -> void:
	if not bool(_data.get("on", true)):
		set_process(false)
		return
	var sea := _picture()
	var color := Color(str(_data.get("color", "1f8fb0")))
	_color = color
	_water = _made(WATER)
	_water.set_shader_parameter("sea", sea)
	_water.set_shader_parameter("color", color)
	_clear = float(_data.get("clear", 40.0))
	_ripples = float(_data.get("ripples", 1.0)) if sea else 0.0
	_water.set_shader_parameter("clear", _clear)
	_water.set_shader_parameter("ripples", _ripples)
	_water.render_priority = -100
	var quad := QuadMesh.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = 1
	_sheet = MultiMeshInstance3D.new()
	_sheet.multimesh = many
	_sheet.material_override = _water
	_sheet.custom_aabb = AABB(-Vector3.ONE * 4000, Vector3.ONE * 8000)
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)

	_view = ShaderMaterial.new()
	_view.shader = Shader.new()
	_view.shader.code = VIEW
	_view.set_shader_parameter("color", color)
	_view.set_shader_parameter("waver", float(_data.get("waver", 1.0)))
	_layer = CanvasLayer.new()
	_layer.layer = -1
	add_child(_layer)
	var all := ColorRect.new()
	all.material = _view
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	all.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(all)

	_bubble = _made(BUBBLE)
	_bead = Build.sphere_mesh(1.0, 10)
	_bead.material = _bubble
	_drift = _particles(int(_data.get("specks", 90)), 9.0)
	_drift.mesh = Build.sphere_mesh(1.0, 4)
	_drift.mesh.material = Build.material(Color(0.85, 1.0, 1.0, 0.45), 0.3)
	_drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drift.emission_box_extents = Vector3(11, 6, 11)
	_drift.direction = Vector3(1, 0.3, 0.4)
	_drift.initial_velocity_max = 0.35
	_drift.scale_amount_min = 0.008
	_drift.scale_amount_max = 0.026
	_drift.preprocess = 9.0
	_rising = _particles(int(_data.get("rising", 24)), 5.0)
	_rising.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rising.emission_box_extents = Vector3(7, 1.5, 7)
	_rising.direction = Vector3.UP
	_rising.spread = 12.0
	_rising.initial_velocity_min = 0.7
	_rising.initial_velocity_max = 1.7
	_rising.scale_amount_min = 0.02
	_rising.scale_amount_max = 0.10
	_rising.preprocess = 5.0
	_listen()
	_show(0.0)


## For looks that paint the sunlight on the bottom themselves, see sea_paint.gd. The game's own
## fog then does the haze just as this did, without going over every point of the picture
## once more. Gives how strong the sunlight should be. Only where there is water everywhere.
func leave_to_fog() -> float:
	_air = get_world_3d().environment
	if _air == null or not bool(_data.get("on", true)):
		return 0.0
	for key: String in ["fog_enabled", "fog_mode", "fog_light_color", "fog_light_energy", "fog_sun_scatter", "fog_density", "fog_sky_affect"]:
		_air_was[key] = _air.get(key)
	_air.fog_enabled = true
	_air.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_air.fog_light_energy = 1.0
	_air.fog_sun_scatter = 0.0
	_air.fog_sky_affect = 1.0
	share = 0.0
	recolor(_color, _clear)
	return _ripples


## The colour of the water far away, and how many metres you can see.
func recolor(color: Color, clear: float) -> void:
	_color = color
	_clear = clear
	if _water:
		_water.set_shader_parameter("color", color)
		_view.set_shader_parameter("color", color)
	if _air:
		_air.fog_light_color = color
		_air.fog_density = log(2.0) / clear


func _exit_tree() -> void:
	if _air:
		for key: String in _air_was:
			_air.set(key, _air_was[key])
	if _filter:
		for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
			if AudioServer.get_bus_effect(0, i) == _filter:
				AudioServer.remove_bus_effect(0, i)
		_filter = null


## What the bubbles look like, so the game can get it ready before play.
func looks_later() -> Array[Material]:
	return [_bubble] as Array[Material] if _bubble else [] as Array[Material]


func _made(code: String) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = code
	return look


func _picture() -> Texture2D:
	var path := _course.gadget_folder.path_join("../textures/sea.png").simplify_path()
	var picture := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if picture == null:
		return null
	picture.generate_mipmaps()
	return ImageTexture.create_from_image(picture)


func _particles(count: int, life: float) -> CPUParticles3D:
	var made := CPUParticles3D.new()
	made.amount = maxi(1, count)
	made.lifetime = life
	made.local_coords = false
	made.gravity = Vector3.ZERO
	made.spread = 180.0
	made.mesh = _bead
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made


## Everything you hear goes through this, wide open until you are under.
func _listen() -> void:
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = OPEN
	AudioServer.add_bus_effect(0, _filter)


## How far below the surface a point is.
func _depth(point: Vector3) -> float:
	if _of == null and _data.has("of"):
		var piece: Piece = _course.pieces.get(str(_data.of))
		_of = piece.get_child(0) if piece and piece.get_child_count() else null
	if _of and _of.has_method("eye_depth"):
		return _of.eye_depth(point)
	return FAR if Water.at(point) else -FAR


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var depth := _depth(camera.global_position)
	var by_line := absf(depth) < NEAR_LINE
	var before := _amount
	# With a waterline to cross there is nothing to fade.
	_amount = 1.0 if by_line else move_toward(_amount, 1.0 if depth > 0.0 else 0.0, delta * 3.0)
	if not by_line and (before == 0.0) != (_amount == 0.0):
		_splash = 1.0
	_splash = move_toward(_splash, 0.0, delta * 1.4)
	_show(_amount)
	if _air:
		_air.fog_enabled = _amount > 0.0
	if _amount > 0.0:
		var above := camera.global_basis.inverse() * Vector3.UP
		var tall := tan(deg_to_rad(camera.fov) / 2.0)
		var size := get_viewport().get_visible_rect().size
		for look: ShaderMaterial in [_water, _view]:
			look.set_shader_parameter("amount", _amount)
			look.set_shader_parameter("under", depth if by_line else FAR)
			look.set_shader_parameter("above", above)
		if share > 0.0:
			_water.set_shader_parameter("clear", _clear / share)
			_water.set_shader_parameter("ripples", _ripples * share)
		_view.set_shader_parameter("splash", _splash * _splash)
		_view.set_shader_parameter("wide", Vector2(tall * size.x / maxf(1.0, size.y), tall))
		_drift.global_position = camera.global_position - camera.global_basis.z * 9.0
		_rising.global_position = camera.global_position - camera.global_basis.z.slide(Vector3.UP).normalized() * 9.0 + Vector3.DOWN * 3.5
	if _filter:
		# By ear, half way down is much further down than half the number.
		var want := MUFFLED if depth > 0.0 else OPEN
		_filter.cutoff_hz = exp(lerpf(log(_filter.cutoff_hz), log(want), 1.0 - exp(-7.0 * delta)))
	_trail(delta)


func _show(amount: float) -> void:
	_sheet.visible = amount > 0.0 and share > 0.0
	_layer.visible = amount > 0.0
	_drift.visible = amount > 0.0
	_rising.visible = amount > 0.0


## Bubbles come off a ball that moves through water, more of them the faster it goes.
func _trail(delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not _trails.has(ball):
			var made := _particles(40, 1.5)
			made.emitting = false
			made.direction = Vector3.UP
			made.spread = 35.0
			made.gravity = Vector3(0, 1.5, 0)
			made.damping_min = 0.6
			made.damping_max = 1.2
			made.initial_velocity_max = 0.7
			made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
			made.emission_sphere_radius = Ball.RADIUS
			made.scale_amount_min = 0.025
			made.scale_amount_max = 0.11
			var puff := _particles(34, 1.3)
			puff.emitting = false
			puff.one_shot = true
			puff.explosiveness = 0.95
			puff.gravity = Vector3(0, 2.2, 0)
			puff.damping_min = 2.0
			puff.damping_max = 4.0
			puff.initial_velocity_min = 0.8
			puff.initial_velocity_max = 3.6
			puff.scale_amount_min = 0.03
			puff.scale_amount_max = 0.13
			_trails[ball] = {"trail": made, "puff": puff, "wet": ball.wet, "rest": 0.0}
			ball.impacted.connect(_knock.bind(ball))
	for ball: Variant in _trails.keys():
		var its: Dictionary = _trails[ball]
		if not is_instance_valid(ball) or not ball.is_inside_tree():
			its.trail.queue_free()
			its.puff.queue_free()
			_trails.erase(ball)
			continue
		var speed: float = ball.linear_velocity.length()
		its.trail.global_position = ball.global_position
		its.trail.emitting = ball.wet and ball.visible and not ball.held and speed > 1.0
		its.trail.speed_scale = clampf(speed / 7.0, 0.7, 1.6)
		its.rest = maxf(0.0, its.rest - delta)
		if ball.wet != its.wet:
			its.wet = ball.wet
			if speed > 1.0:
				_puff(its, ball.global_position)


func _knock(strength: float, ball: Ball) -> void:
	if ball.wet and strength > 4.0 and _trails.has(ball):
		_puff(_trails[ball], ball.global_position)


func _puff(its: Dictionary, at: Vector3) -> void:
	if its.rest > 0.0:
		return
	its.rest = 0.25
	its.puff.global_position = at
	its.puff.restart()
