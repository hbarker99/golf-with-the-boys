extends Node3D
## A giant squid with its arms round a corridor. It squeezes and twists, and the floor
## tips one way and then the other with it. `at` is where the corridor starts, and it goes
## towards -z for `length`, `width` across. `twist` is how far the middle tips in degrees,
## `period` seconds there and back. The rest of it is outside: `body` is where, [x, y, z],
## and its eye follows the ball. `dark` is the chance of a game in which the lights go out
## for a while, and when they are back it looks in from `other` instead.

const SLICE := 0.5
const THICK := 0.4
const DARK := 22.0

var _course: Course
var _length := 12.0
var _width := 4.6
var _twist := 10.0
var _period := 6.0
var _slices: Array[AnimatableBody3D] = []
var _arms: Array[Node3D] = []
var _body: Node3D
var _eye: Node3D
var _other := Vector3.ZERO
var _dark_at := INF
var _air: Environment
var _light := 1.0
var _sun: DirectionalLight3D
var _sunny := 1.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_length = piece.number("length", 12.0)
	_width = piece.number("width", 4.6)
	_twist = piece.number("twist", 10.0)
	_period = piece.number("period", 6.0)
	_other = Piece.to_vector(piece.data.get("other", [0, 0, 0]), Vector3.ZERO)
	if _course.happens(piece.id + "-dark", piece.number("dark", 0.0)):
		_dark_at = _course.dice.randf_range(40.0, 90.0)
	var skin := Build.material(Color("a83552"))
	var pale := Build.material(Color("e79aa6"))
	var floor_look := Build.material(piece.color("78b98a"))
	var floor_dark := Build.material(piece.color("78b98a").darkened(0.12))
	var glass := Build.material(Color(0.62, 0.9, 1.0, 0.16))
	for i in int(_length / SLICE):
		var slice := AnimatableBody3D.new()
		slice.sync_to_physics = false
		slice.position.z = -(i + 0.5) * SLICE
		add_child(slice)
		var size := Vector3(_width, THICK, SLICE)
		Build.collision(slice, Build.box_shape(size), Vector3.DOWN * THICK / 2.0)
		Build.mesh(slice, Build.box_mesh(size), Vector3.DOWN * THICK / 2.0, floor_look if i % 2 else floor_dark)
		for side: float in [-1.0, 1.0]:
			var wall := Vector3(0.3, 3.4, SLICE)
			var at := Vector3(side * (_width / 2.0 + 0.1), 1.3, 0)
			Build.collision(slice, Build.box_shape(wall), at)
			Build.mesh(slice, Build.box_mesh(wall), at, glass)
		_slices.append(slice)
	for i in 3:
		var arm := Node3D.new()
		arm.position = Vector3(0, 1.3, -_length * (i + 1) / 4.0)
		add_child(arm)
		var ring := TorusMesh.new()
		ring.inner_radius = 2.9
		ring.outer_radius = 4.1
		var coil := Build.mesh(arm, ring, Vector3.ZERO, skin)
		coil.rotation = Vector3(PI / 2.0 - 0.25, 0, 0)
		for k in 7:
			var angle := TAU * k / 7.0
			Build.mesh(arm, Build.sphere_mesh(0.28, 8), Vector3(cos(angle), sin(angle), 0) * 2.95 + Vector3.BACK * (0.25 * sin(angle) * 2.9 * 0.25), pale)
		_arms.append(arm)
	_body = Node3D.new()
	add_child(_body)
	var bulk := Build.mesh(_body, Build.sphere_mesh(1.0, 20), Vector3.ZERO, skin)
	bulk.scale = Vector3(8, 10, 8)
	_eye = Node3D.new()
	_body.add_child(_eye)
	Build.mesh(_eye, Build.sphere_mesh(3.0, 16), Vector3(0, 0, -6.4), Build.material(Color("f3ecd2"), 0.35))
	var pupil := Build.mesh(_eye, Build.sphere_mesh(1.0, 12), Vector3(0, 0, -9.05), Build.material(Color("14101c")))
	pupil.scale = Vector3(0.7, 1.7, 0.5)
	for i in 5:
		var away := Vector3(sin(i * 1.3) * 5.0, -7.0 - i * 0.5, cos(i * 1.3) * 5.0)
		var limb := Build.mesh(_body, Build.cylinder_mesh(1.1, 12.0, 0.7), away, skin)
		limb.rotation = Vector3(0.35 * cos(i * 1.3), 0, -0.35 * sin(i * 1.3))
	_body.position = Piece.to_vector(piece.data.get("body", [12, 4, -30]), Vector3.ZERO)


func _ready() -> void:
	_air = get_world_3d().environment
	if _air:
		_light = _air.ambient_light_energy
	for each in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		_sun = each
		_sunny = _sun.light_energy


func _exit_tree() -> void:
	_set_light(1.0)


func _set_light(part: float) -> void:
	if _air:
		_air.ambient_light_energy = _light * part
	if is_instance_valid(_sun):
		_sun.light_energy = _sunny * part


func _physics_process(_delta: float) -> void:
	# A squeeze, a rest, and then a squeeze the other way.
	var pull := sin(TAU * _course.clock / _period)
	pull = signf(pull) * smoothstep(0.15, 0.85, absf(pull))
	for i in _slices.size():
		var bend := sin(PI * (i + 0.5) / _slices.size())
		_slices[i].rotation.z = deg_to_rad(_twist) * pull * bend * bend
	for i in 3:
		_arms[i].rotation.z = pull * 0.6
		_arms[i].scale = Vector3.ONE * (1.06 - 0.08 * absf(pull))


func _process(delta: float) -> void:
	var ball: Ball = null
	for each: Ball in get_tree().get_nodes_in_group("balls"):
		if each.visible:
			ball = each
	if ball:
		var to := ball.global_position - _eye.global_position
		if to.length() > 1.0:
			var want := Basis.looking_at(to.normalized())
			_eye.global_basis = _eye.global_basis.orthonormalized().slerp(want, 1.0 - exp(-2.0 * delta))
	_body.rotation.z = sin(_course.clock * 0.7) * 0.05
	if _dark_at < INF:
		var into := _course.clock - _dark_at
		if into > DARK / 2.0:
			_body.position = _other
		var gone := smoothstep(0.0, 0.3, into) * (1.0 - smoothstep(DARK, DARK + 0.5, into))
		# It flickers on its way out and back.
		if gone > 0.0 and gone < 1.0 and int(_course.clock * 20.0) % 2:
			gone *= 0.4
		_set_light(1.0 - 0.9 * gone)
