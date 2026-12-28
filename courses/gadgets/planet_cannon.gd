extends Area3D
## A big cannon on a planet that takes any ball which reaches it and fires it off.
## `aims` is a list of `{"throw": [x, y, z], "seconds": 3, "color": "ff5a4e"}`. The barrel
## goes through them for ever, following the course's clock, and really does point along
## each throw. A ball is fired the way the barrel pointed when it rolled in, so the moment
## matters but the shot itself never goes wrong. `at` is the ground under it, and `wobble`
## is how many degrees off it can be.

const FUSE := 1.0
const CATCH := 2.4
const LENGTH := 4.6
const PIVOT := 1.6
## How long it takes to turn to the next one.
const TURN := 0.35
## It leaves a ball it has just fired alone for this long.
const LEAVE := 1.5

var _course: Course
var _aims: Array[Dictionary] = []
var _wobble := 0.6
var _round_trip := 0.0
var _barrel: Node3D
var _mouth: StandardMaterial3D
var _inside := {}
var _fired := {}
var _kick := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_wobble = piece.number("wobble", 0.6)
	for each: Dictionary in piece.data.get("aims", [{}]):
		_aims.append({
			"throw": Piece.to_vector(each.get("throw"), Vector3.UP * 20.0),
			"color": Color(str(each.get("color", "ffd23f"))),
			"seconds": maxf(TURN, float(each.get("seconds", 3.0)))})
		_round_trip += _aims[-1].seconds
	collision_mask = Build.LOOSE
	var shape := SphereShape3D.new()
	shape.radius = CATCH
	Build.collision(self, shape, Vector3.UP * 0.4)
	_build(piece.color("c23b3b"))
	body_entered.connect(_load)


func _build(paint: Color) -> void:
	var iron := Build.material(paint)
	var dark := Build.material(Color("343a48"))
	var brass := Build.material(Color("e8b04a"))
	_mouth = Build.material(_aims[0].color, 0.6)
	Build.mesh(self, Build.cylinder_mesh(1.7, 0.5), Vector3.UP * 0.1, dark)
	for side: float in [-1.0, 1.0]:
		var wheel := Build.mesh(self, Build.cylinder_mesh(1.35, 0.35), Vector3(side * 1.45, 1.35, 0), dark)
		wheel.rotation.z = PI / 2.0
		var hub := Build.mesh(self, Build.cylinder_mesh(0.45, 0.5), Vector3(side * 1.45, 1.35, 0), brass)
		hub.rotation.z = PI / 2.0
	_barrel = Node3D.new()
	_barrel.position = Vector3.UP * PIVOT
	add_child(_barrel)
	var tube := CylinderMesh.new()
	tube.bottom_radius = 1.15
	tube.top_radius = 0.9
	tube.height = LENGTH
	Build.mesh(_barrel, tube, Vector3.UP * (LENGTH / 2.0 - 0.8), iron)
	Build.mesh(_barrel, Build.sphere_mesh(1.15), Vector3.DOWN * 0.8, iron)
	for part: float in [0.1, 1.7]:
		Build.mesh(_barrel, _ring(1.27 - part * 0.06, 0.28), Vector3.UP * part, brass)
	Build.mesh(_barrel, _ring(1.2, 0.42), Vector3.UP * (LENGTH - 0.8), _mouth)
	Build.mesh(_barrel, Build.cylinder_mesh(0.72, 0.06), Vector3.UP * (LENGTH - 0.78), Build.material(Color("17181d")))


func _ring(outer: float, thick: float) -> TorusMesh:
	var ring := TorusMesh.new()
	ring.outer_radius = outer
	ring.inner_radius = outer - thick
	return ring


## Which aim it is on, and for how long it has been, from the clock alone.
func _turn_now() -> Dictionary:
	var into := fposmod(_course.clock, _round_trip)
	for i in _aims.size():
		if into < _aims[i].seconds:
			return {"aim": i, "since": into}
		into -= _aims[i].seconds
	return {"aim": 0, "since": 0.0}


## The barrel points along its own up.
func _facing(aim: int) -> Quaternion:
	return Quaternion(Vector3.UP, (_aims[aim].throw as Vector3).normalized())


func _load(body: Node3D) -> void:
	if body is Ball and not body.held and not _inside.has(body) and not _fired.has(body):
		body.hold()
		_inside[body] = {"time": 0.0, "from": body.global_position, "aim": _turn_now().aim}
		_course.whoosh.emit(global_position)


func _physics_process(delta: float) -> void:
	for ball: Variant in _fired.keys():
		_fired[ball] -= delta
		if _fired[ball] <= 0.0:
			_fired.erase(ball)
	var now := _turn_now()
	var aim: int = now.aim
	var facing := _facing(aim)
	if _inside.is_empty():
		var before := _facing(posmod(aim - 1, _aims.size()))
		facing = before.slerp(facing, smoothstep(0.0, TURN, now.since))
	else:
		# It holds still for the ball that got in last, whatever the clock says.
		aim = _inside.values()[-1].aim
		facing = _facing(aim)
	_kick = maxf(0.0, _kick - delta * 2.5)
	_barrel.global_basis = Basis(facing)
	_barrel.position = Vector3.UP * PIVOT - _barrel.basis.y * _kick * 0.7
	_mouth.albedo_color = _aims[aim].color
	_mouth.emission = _aims[aim].color
	for ball: Variant in _inside.keys():
		if is_instance_valid(ball):
			_carry(ball, delta)
		else:
			_inside.erase(ball)


func _carry(ball: Ball, delta: float) -> void:
	var now: Dictionary = _inside[ball]
	now.time += delta
	var way := (_aims[now.aim].throw as Vector3).normalized()
	var mouth := global_position + global_basis.y.normalized() * PIVOT
	ball.global_position = (now.from as Vector3).lerp(mouth, clampf(now.time / 0.35, 0.0, 1.0))
	if now.time < FUSE:
		return
	_inside.erase(ball)
	_fired[ball] = LEAVE
	var throw: Vector3 = _aims[now.aim].throw
	var side := way.cross(Vector3.RIGHT if absf(way.x) < 0.9 else Vector3.UP).normalized()
	var off := deg_to_rad(_wobble)
	ball.global_position = mouth + way * LENGTH
	ball.release(throw.rotated(side, _course.dice.randf_range(-off, off))
		.rotated(side.cross(way).normalized(), _course.dice.randf_range(-off, off)))
	_course.announce(self, &"bang", [mouth + way * LENGTH, way])


func bang(at: Vector3, way: Vector3) -> void:
	_kick = 1.0
	_course.cannon_fired.emit(at)
	var smoke := CPUParticles3D.new()
	smoke.one_shot = true
	smoke.amount = 26
	smoke.lifetime = 1.3
	smoke.explosiveness = 0.95
	smoke.mesh = Build.sphere_mesh(0.45, 10)
	smoke.material_override = Build.material(Color("ece6da"))
	smoke.direction = way
	smoke.spread = 28.0
	smoke.gravity = Vector3.ZERO
	smoke.initial_velocity_min = 3.0
	smoke.initial_velocity_max = 10.0
	smoke.damping_min = 5.0
	smoke.damping_max = 8.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	smoke.scale_amount_curve = shrink
	add_child(smoke)
	smoke.global_position = at
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)
