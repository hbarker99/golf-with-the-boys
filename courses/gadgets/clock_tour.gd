extends Node3D
## The tower tour, plodding up the marble run in ear defenders. Nobody gets out of the way,
## but a slow ball gets a toe that sends it on down.
## They come out at `from` along the run and go in again at `to`, both in the metres of
## clock_run.gd, at `speed`. `party` is how many there are, the guide first.

const TALL := 2.7
## How fast a ball leaves that one of them has nudged out of the way.
const TOE := 7.0
const ROOMY := 0.45
const WHO: Array[String] = ["tourist_map", "man_climbing", "woman_shopping", "student", "shopkeeper"]
const YELLOW := Color("f5cf1b")

var _course: Course
var _run: GDScript
var _from := 58.0
var _to := 7.0
var _speed := 1.3
var _party: Array[AnimatableBody3D] = []
var _legs: Array[ShaderMaterial] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_run = _course.gadget("clock_run.gd")
	_from = piece.number("from", 58.0)
	_to = piece.number("to", 7.0)
	_speed = piece.number("speed", 1.3)
	for i in int(piece.number("party", 5)):
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		add_child(body)
		Build.collision(body, Build.cone_shape(ROOMY, TALL, ROOMY * 0.8), Vector3.UP * TALL / 2.0)
		_dress(body, WHO[i % WHO.size()])
		_party.append(body)
	_move()


## One of Lincoln's own people, from models/lincoln-people.glb, in ear defenders.
func _dress(body: Node3D, who: String) -> void:
	var folk: Dictionary = _course.gadget("yard_models.gd").meshes(_course, "lincoln-people.glb")
	var look := ShaderMaterial.new()
	look.shader = Shader.new()
	look.shader.code = _course.gadget("lincoln_guests.gd").WALK
	_legs.append(look)
	if not folk.has(who):
		Build.mesh(body, Build.cylinder_mesh(0.45, 1.9, 0.38), Vector3.UP * 0.95, Build.material(Color("1f8a86")))
		Build.mesh(body, Build.sphere_mesh(0.36), Vector3.UP * 2.25, Build.material(Color("d9a37e")))
		return
	var shape: Mesh = folk[who]
	var tall := shape.get_aabb().end.y
	look.set_shader_parameter("tall", tall)
	var shown := Build.mesh(body, shape, Vector3.ZERO, look)
	shown.scale = Vector3.ONE * TALL / tall
	for x: float in [-0.21, 0.21]:
		Build.mesh(body, Build.sphere_mesh(0.13, 10), Vector3(x, TALL * 0.925, 0.03), Build.material(YELLOW))
	var band := TorusMesh.new()
	band.inner_radius = 0.215
	band.outer_radius = 0.265
	band.rings = 20
	band.ring_segments = 6
	Build.mesh(body, band, Vector3(0, TALL * 0.93, 0.03), Build.material(YELLOW)).rotation.x = PI / 2.0


func _move() -> void:
	var walk := absf(_from - _to)
	var round_trip := walk / _speed + _party.size() * 2.4 + 4.0
	for i in _party.size():
		var body := _party[i]
		var gone := (fposmod(_course.clock + 12.0, round_trip) - i * 2.4) * _speed
		var there := gone > 0.0 and gone < walk
		body.visible = there
		body.process_mode = Node.PROCESS_MODE_INHERIT if there else Node.PROCESS_MODE_DISABLED
		if not there:
			body.position = Vector3(0, -40, 0)
			continue
		var s := _from - gone
		# Two abreast, more or less, and always room to get by.
		var side := 0.85 if i % 2 else -0.85
		body.position = _run.place(s, side + 0.15 * sin(gone * 0.9 + i))
		var way: Vector2 = _run.along(s)[1]
		body.rotation = Vector3(0, atan2(way.x, way.y), 0)
		_legs[i].set_shader_parameter("stride", gone * 2.6 + i)


func _physics_process(_delta: float) -> void:
	_move()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held:
			continue
		for body in _party:
			if not body.visible:
				continue
			var by := to_local(ball.global_position) - body.position
			if absf(by.y) > 1.5 or Vector2(by.x, by.z).length() > ROOMY + 0.35:
				continue
			# Slow balls would be shoved back up in front of them. They get a toe instead.
			var down := body.basis.z
			if ball.linear_velocity.dot(global_basis * down) < 3.0:
				var side := body.basis.x * (0.35 if by.dot(body.basis.x) >= 0.0 else -0.35)
				ball.launch(global_basis * (down + side).normalized() * TOE)
				_course.announce(self, &"kick", [ball.global_position])


func kick(at: Vector3) -> void:
	_course.whoosh.emit(at)
