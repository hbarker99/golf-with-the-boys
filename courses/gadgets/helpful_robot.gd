extends AnimatableBody3D
## A robot that means well. It trundles from side to side, and whenever a ball comes within
## reach it takes a swing and sends it on ahead, only never quite straight. `at` is the
## middle of its beat and `turn` faces it along the road. `travel` is how far it goes to
## either side, `seconds` there and back, `speed` how hard it hits and `wild` how many
## degrees off it can be.

const REACH := 2.6
const REST := 1.4

var _course: Course
var _travel := 2.6
var _seconds := 8.0
var _speed := 17.0
var _wild := 20.0
var _start: Transform3D
var _arm: Node3D
var _swing := 1.0
var _busy := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	sync_to_physics = false
	_travel = piece.number("travel", _travel)
	_seconds = maxf(1.0, piece.number("seconds", _seconds))
	_speed = piece.number("speed", _speed)
	_wild = piece.number("wild", _wild)
	var yellow := Build.material(Color("e8b04a"))
	var dark := Build.material(Color("343a48"))
	var pale := Build.material(Color("e9e4d6"))
	Build.collision(self, Build.box_shape(Vector3(1.4, 2.2, 1.2)), Vector3.UP * 1.1)
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.45, 0.6, 1.6)), Vector3(side * 0.6, 0.3, 0), dark)
	Build.mesh(self, Build.box_mesh(Vector3(1.2, 1.1, 0.9)), Vector3.UP * 1.15, yellow)
	Build.mesh(self, Build.cylinder_mesh(0.12, 0.4), Vector3.UP * 1.85, dark)
	Build.mesh(self, Build.box_mesh(Vector3(0.95, 0.6, 0.7)), Vector3.UP * 2.3, pale)
	for side: float in [-1.0, 1.0]:
		Build.mesh(self, Build.sphere_mesh(0.16, 12), Vector3(side * 0.24, 2.35, 0.36), Build.material(Color("4fd0e8"), 1.0))
	# A thumbs up, which he keeps up whatever happens.
	Build.mesh(self, Build.box_mesh(Vector3(0.2, 0.9, 0.2)), Vector3(-0.8, 1.7, 0.2), yellow)
	Build.mesh(self, Build.box_mesh(Vector3(0.32, 0.3, 0.3)), Vector3(-0.8, 2.2, 0.2), pale)
	Build.mesh(self, Build.box_mesh(Vector3(0.12, 0.3, 0.12)), Vector3(-0.8, 2.45, 0.2), pale)
	_arm = Node3D.new()
	_arm.position = Vector3(0.85, 1.45, 0)
	add_child(_arm)
	Build.mesh(_arm, Build.cylinder_mesh(0.07, 1.5), Vector3.DOWN * 0.65, pale)
	Build.mesh(_arm, Build.box_mesh(Vector3(0.25, 0.25, 0.7)), Vector3.DOWN * 1.3, Build.material(Color("d8503f")))


func _ready() -> void:
	_start = global_transform


func _physics_process(delta: float) -> void:
	global_transform = _start.translated_local(Vector3(sin(TAU * _course.clock / _seconds) * _travel, 0, 0))
	_swing = minf(1.0, _swing + delta * 2.2)
	_arm.rotation.x = -0.5 * sin(_course.clock * 2.0) * 0.3 if _swing >= 1.0 else lerpf(-2.2, 1.6, _swing) * (1.0 - _swing * 0.6)
	for ball: Variant in _busy.keys():
		_busy[ball] -= delta
		if _busy[ball] <= 0.0:
			_busy.erase(ball)
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or _busy.has(ball):
			continue
		var from := global_transform.affine_inverse() * ball.global_position
		if Vector2(from.x, from.z).length() < REACH and absf(from.y) < 1.2:
			_help(ball)


func _help(ball: Ball) -> void:
	_busy[ball] = REST
	var ahead := -global_basis.z.normalized().rotated(global_basis.y.normalized(), deg_to_rad(_course.dice.randf_range(-_wild, _wild)))
	# Past him first, or he would hit himself.
	var from := global_transform.affine_inverse() * ball.global_position
	from.z = minf(from.z, -1.0)
	ball.global_position = global_transform * from
	ball.launch(ahead * _speed + global_basis.y.normalized() * 1.5, _speed)
	_course.announce(self, &"whack", [ball.global_position])


func whack(at: Vector3) -> void:
	_swing = 0.0
	_course.whoosh.emit(at)
