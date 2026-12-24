extends Node3D
## Makes the deck of a course a ship at sea, weaving between giant rocks. The captain
## swerves round each one, and then everything loose on board rolls towards it. The ship
## itself never moves: the sea, the rocks and the sky do, and balls feel the lean as a push
## to the side. A ball that has come to rest stays where it is.
##
## `at` is the middle of the deck at the height of the sea, and the bow is towards -z.
## `every` is how many seconds between rocks, `lean` how far it tips in degrees, `speed` how
## fast it sails. `clips` is the chance that this is a game where it clips one, and then the
## boards of the piece called `boards`, a rotten_deck, fall out. Other gadgets can ask
## lean_now() for the push, in metres a second squared.

const AHEAD := 330.0
## When the swerve starts and ends, in seconds before the rock is alongside.
const STARTS := 6.6
const ENDS := 2.4
const DODGE := 31.0
const WAVES := """
shader_type spatial;
render_mode unshaded;
uniform float along = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 p = vec2(at.x, at.z - along);
	float wave = sin(p.y * 0.22 + sin(p.x * 0.07) * 2.0) + sin(p.x * 0.19 + p.y * 0.11 + sin(p.y * 0.05) * 3.0);
	float far = smoothstep(150.0, 480.0, length(at.xz));
	vec3 color = mix(vec3(0.09, 0.50, 0.66), vec3(0.16, 0.62, 0.76), smoothstep(-0.6, 1.4, wave));
	color = mix(color, vec3(0.80, 0.95, 0.97), smoothstep(1.72, 1.86, wave) * (1.0 - far));
	ALBEDO = mix(color, vec3(0.62, 0.84, 0.92), far);
}
"""

var _course: Course
var _every := 12.0
var _lean := 12.0
var _speed := 16.0
var _boards := ""
var _clips_at := INF
var _clipped := false
var _seed := 0
var _world: Node3D
var _far: Node3D
var _sea: ShaderMaterial
var _rocks: Array[Node3D] = []
var _air: Environment
var _sky_was := Vector3.ZERO


func setup(piece: Piece) -> void:
	_course = piece.course
	_every = piece.number("every", 12.0)
	_lean = piece.number("lean", 12.0)
	_speed = piece.number("speed", 16.0)
	_boards = str(piece.data.get("boards", ""))
	_seed = _course.dice.randi()
	if _course.happens(piece.id + "-clips", piece.number("clips", 0.0)):
		_clips_at = _every * _course.dice.randi_range(4, 9) - ENDS
	_world = Node3D.new()
	add_child(_world)
	var shader := Shader.new()
	shader.code = WAVES
	_sea = ShaderMaterial.new()
	_sea.shader = shader
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1400)
	var water := Build.mesh(_world, plane, Vector3.ZERO, _sea)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far = Node3D.new()
	_world.add_child(_far)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i in 16:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0 + dice.randf() * 0.2)
		var isle := Build.mesh(_far, Build.sphere_mesh(1.0, 10), way * dice.randf_range(430, 520), Build.material(Color("9fc3cf")))
		isle.scale = Vector3(dice.randf_range(20, 55), dice.randf_range(10, 34), 22)
	var stone := Build.material(Color("8d7f78"))
	var moss := Build.material(Color("6f8a5c"))
	for i in int(AHEAD / (_speed * _every)) + 3:
		var rock := Node3D.new()
		_world.add_child(rock)
		var wide := dice.randf_range(9.0, 12.0)
		var high := dice.randf_range(20.0, 34.0)
		Build.mesh(rock, Build.cylinder_mesh(wide, high, wide * 0.55), Vector3.UP * (high / 2.0 - 3.0), stone)
		Build.mesh(rock, Build.sphere_mesh(wide * 0.56, 10), Vector3.UP * (high - 3.0), moss)
		Build.mesh(rock, Build.cylinder_mesh(wide * 0.6, high * 0.5, wide * 0.3), Vector3(wide * 0.8, high * 0.2, wide * 0.3), stone)
		var foam := TorusMesh.new()
		foam.inner_radius = wide
		foam.outer_radius = wide + 2.2
		Build.mesh(rock, foam, Vector3.UP * 0.1, Build.material(Color("eafaff"))).scale.y = 0.3
		_rocks.append(rock)


func _enter_tree() -> void:
	add_to_group("ship")


func _ready() -> void:
	_air = get_world_3d().environment
	if _air:
		_sky_was = _air.sky_rotation


func _exit_tree() -> void:
	if _air:
		_air.sky_rotation = _sky_was


## Which side a rock goes by on: 1 is right, -1 is left.
func _side(rock: int) -> float:
	return 1.0 if hash([_seed, rock]) % 2 else -1.0


## How far into a swerve it is, from 0 to 1 and back. Never gives more than one rock's.
func _swerve(time: float) -> float:
	var rock := floori((time + STARTS) / _every)
	var left := rock * _every - time
	if rock < 1:
		return 0.0
	return _side(rock) * smoothstep(STARTS, STARTS - 0.9, left) * smoothstep(ENDS, ENDS + 0.9, left)


## The push on anything loose, in metres a second squared. Above 0 is to the right.
func lean_now() -> float:
	return sin(deg_to_rad(_lean) * _swerve(_course.clock)) * Tuning.value("gravity")


func _physics_process(_delta: float) -> void:
	var time := _course.clock
	var push := global_basis.x * lean_now()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if not ball.held:
			ball.apply_central_force(push * ball.mass)
	if time > _clips_at and not _clipped:
		_clipped = true
		_course.announce(self, &"clip")
	_show_world(time)


func clip() -> void:
	_course.cannon_fired.emit(global_position + Vector3(0, 6, -50))
	var piece: Piece = _course.pieces.get(_boards)
	if piece and piece.get_child_count() > 0:
		var boards := piece.get_child(0)
		for i in boards._boards.size():
			boards.give_way(i)


func _show_world(time: float) -> void:
	var swerve := _swerve(time)
	var roll := deg_to_rad(_lean) * swerve + deg_to_rad(1.2) * sin(time * 0.9)
	if _clipped:
		roll += sin(time * 40.0) * 0.03 * exp(-(time - _clips_at) * 2.0)
	# Tipping to the right is the same as the sea coming up on the right.
	_world.rotation.z = roll
	_far.rotation.y = -deg_to_rad(10.0) * swerve
	if _air:
		_air.sky_rotation = Vector3(0, 0, roll)
	_sea.set_shader_parameter("along", fposmod(time * _speed, 1000.0 * PI))
	var first := maxi(1, floori((time - 7.0) / _every))
	for i in _rocks.size():
		# Each rock is used again and again, always for the same places in the line.
		var rock := first + posmod(i - first, _rocks.size())
		var left := rock * _every - time
		var clear := smoothstep(STARTS + 0.4, ENDS - 0.4, left)
		_rocks[i].position = Vector3(_side(rock) * (3.0 + DODGE * clear), 0, -left * _speed)
		_rocks[i].visible = left * _speed < AHEAD
