extends Node3D
## A man who is fired out of his own cannon at a net, and misses. He lands on his head,
## gets up, and walks back to try again, right across the way of the ball. `on` is the
## planet's id, `from` and `net` are directions from its middle, and `high` is how far up he
## flies. Once in a while he does hit the net, which throws him straight back.

const WAIT := 3.0
const FLIGHT := 3.2
const STUCK := 2.6
const CLIMB := 1.0
## How far off he is, in degrees past the net and to its side.
const MISSES := [Vector2(17, 4), Vector2(-15, -6), Vector2(5, 17), Vector2(13, -12), Vector2(-9, 13)]
## One go in this many works.
const LUCKY := 8

var _course: Course
var _on := ""
var _from := Vector3.LEFT
var _net := Vector3.RIGHT
var _high := 14.0
var _pace := 2.4
var _man: AnimatableBody3D
var _shape: CollisionShape3D
var _figure: Node3D
var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _barrel: Node3D
var _sheet: Node3D
var _radius := 10.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_on = str(piece.data.get("on", ""))
	_from = Piece.to_vector(piece.data.get("from"), Vector3.LEFT).normalized()
	_net = Piece.to_vector(piece.data.get("net"), Vector3.RIGHT).normalized()
	_high = piece.number("high", 14.0)
	_pace = piece.number("pace", 2.4)


func _ready() -> void:
	var piece: Piece = _course.pieces.get(_on)
	if piece == null:
		return
	_radius = piece.number("radius", 10.0)
	global_transform = Transform3D(Basis(), piece.global_position)
	_build_cannon()
	_build_net()
	_build_man()
	_show_him()


func _stand(way: Vector3, toward: Vector3, up := 0.0) -> Transform3D:
	return Transform3D(Planet.facing(way, toward - way), way * (_radius + up))


func _build_cannon() -> void:
	var base := StaticBody3D.new()
	add_child(base)
	base.transform = _stand(_from, _net)
	var solid := CylinderShape3D.new()
	solid.radius = 1.5
	solid.height = 2.4
	Build.collision(base, solid, Vector3.UP * 0.9)
	Build.mesh(base, Build.cylinder_mesh(1.5, 0.9, 1.2), Vector3.UP * 0.3, Build.material(Color("2f62c9")))
	_barrel = Node3D.new()
	base.add_child(_barrel)
	_barrel.position = Vector3.UP * 1.0
	_barrel.rotation.x = -0.6
	var stripes := [Color("d8503f"), Color("f4ecd8"), Color("d8503f"), Color("f4ecd8")]
	for i in 4:
		Build.mesh(_barrel, Build.cylinder_mesh(1.0 - i * 0.05, 0.9), Vector3.UP * (0.1 + i * 0.9), Build.material(stripes[i]))


func _build_net() -> void:
	var base := StaticBody3D.new()
	add_child(base)
	base.transform = _stand(_net, _from)
	_sheet = Node3D.new()
	base.add_child(_sheet)
	_sheet.position = Vector3.UP * 1.9
	Build.collision(base, Build.box_shape(Vector3(4.2, 0.3, 4.2)), Vector3.UP * 1.9)
	var pale := Build.material(Color("f4ecd8"))
	var red := Build.material(Color("d8503f"))
	for i in 7:
		var off := -1.8 + i * 0.6
		Build.mesh(_sheet, Build.box_mesh(Vector3(0.09, 0.09, 4.0)), Vector3(off, 0, 0), pale)
		Build.mesh(_sheet, Build.box_mesh(Vector3(4.0, 0.09, 0.09)), Vector3(0, 0, off), pale)
	for side: float in [-1.0, 1.0]:
		Build.mesh(base, Build.box_mesh(Vector3(0.25, 0.25, 4.4)), Vector3(side * 2.1, 1.9, 0), red)
		Build.mesh(base, Build.box_mesh(Vector3(4.4, 0.25, 0.25)), Vector3(0, 1.9, side * 2.1), red)
		for end: float in [-1.0, 1.0]:
			var post := CylinderShape3D.new()
			post.radius = 0.16
			post.height = 3.0
			Build.collision(base, post, Vector3(side * 2.1, 0.5, end * 2.1))
			Build.mesh(base, Build.cylinder_mesh(0.16, 3.0), Vector3(side * 2.1, 0.5, end * 2.1), red)


func _build_man() -> void:
	_man = AnimatableBody3D.new()
	_man.sync_to_physics = false
	add_child(_man)
	var body := CapsuleShape3D.new()
	body.radius = 0.6
	body.height = 2.4
	_shape = Build.collision(_man, body, Vector3.UP * 1.2)
	_figure = Node3D.new()
	_man.add_child(_figure)
	var suit := Build.material(Color("d8503f"))
	var skin := Build.material(Color("e8b48c"))
	var gold := Build.material(Color("f0b040"))
	Build.mesh(_figure, Build.cylinder_mesh(0.42, 0.9, 0.5), Vector3.UP * 1.25, suit)
	Build.mesh(_figure, Build.cylinder_mesh(0.46, 0.14), Vector3.UP * 0.85, gold)
	Build.mesh(_figure, Build.sphere_mesh(0.38, 20), Vector3.UP * 2.05, skin)
	Build.mesh(_figure, Build.sphere_mesh(0.41, 20), Vector3(0, 2.14, 0.05), gold)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.22, 0.85, 0)
		_figure.add_child(leg)
		Build.mesh(leg, Build.cylinder_mesh(0.17, 0.85), Vector3.DOWN * 0.42, suit)
		_legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.55, 1.6, 0)
		_figure.add_child(arm)
		Build.mesh(arm, Build.cylinder_mesh(0.13, 0.8), Vector3.DOWN * 0.4, suit)
		Build.mesh(arm, Build.sphere_mesh(0.17, 12), Vector3.DOWN * 0.85, skin)
		_arms.append(arm)


func _physics_process(_delta: float) -> void:
	if _man:
		_show_him()


## The longest walk back sets how long each go takes, so that it all follows the clock.
func _walk_time() -> float:
	return (_from.angle_to(_net) + deg_to_rad(18.0)) * _radius / _pace


func _landing(go: int) -> Vector3:
	var over := _from.cross(_net).normalized()
	var miss: Vector2 = MISSES[posmod(go, MISSES.size())]
	return _net.rotated(over, deg_to_rad(miss.x)).rotated(_net, 0.0).rotated(over.cross(_net).normalized(), deg_to_rad(miss.y))


func _show_him() -> void:
	var whole := WAIT + FLIGHT + STUCK + _walk_time() + CLIMB
	var go := floori(_course.clock / whole)
	var time := fposmod(_course.clock, whole)
	var lucky := posmod(go, LUCKY) == LUCKY - 1
	var land := _net if lucky else _landing(go)
	_figure.transform = Transform3D.IDENTITY
	for i in 2:
		_legs[i].rotation = Vector3.ZERO
		_arms[i].rotation = Vector3(0, 0, -0.2 if i == 0 else 0.2)
	_sheet.position.y = 1.9
	_shape.disabled = false
	if time < WAIT:
		_in_the_barrel(time)
		return
	time -= WAIT
	_barrel.position.y = 1.0 - 0.5 * maxf(0.0, 1.0 - time * 3.0)
	if time < FLIGHT:
		_fly(_from, land, time / FLIGHT, 2.4 if lucky else 0.4)
		return
	time -= FLIGHT
	if lucky:
		_sheet.position.y = 1.9 - 1.1 * exp(-time * 3.0) * cos(time * 14.0)
		if time < FLIGHT:
			_fly(_net, _from, time / FLIGHT, 2.4)
		else:
			_in_the_barrel(0.0)
		return
	if time < STUCK:
		# Head first, with his legs going.
		_man.transform = _stand(land, _from)
		_figure.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.UP * 1.75)
		for i in 2:
			_legs[i].rotation.x = 0.7 * sin(time * 11.0 + PI * i)
			_arms[i].rotation.z = (-1.3 if i == 0 else 1.3)
		return
	time -= STUCK
	var walk := _walk_time() * land.angle_to(_from) / (_from.angle_to(_net) + deg_to_rad(18.0))
	if time < walk:
		_man.transform = _stand(land.slerp(_from, time / walk), _from)
		_figure.rotation.x = -0.12
		for i in 2:
			_legs[i].rotation.x = 0.5 * sin(time * 7.0 + PI * i)
			_arms[i].rotation.x = -0.4 * sin(time * 7.0 + PI * i)
		return
	_in_the_barrel(0.0)


## Only his head sticks out.
func _in_the_barrel(time: float) -> void:
	_shape.disabled = true
	var shake := 0.05 * sin(time * 50.0) * smoothstep(WAIT - 1.2, WAIT, time)
	var place := _stand(_from, _net) * Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3.UP * 1.0)
	_man.transform = place * Transform3D(Basis(), Vector3(shake, 1.7, 0))


func _fly(from: Vector3, to: Vector3, part: float, end_up: float) -> void:
	var way := from.slerp(to, part)
	var up := lerpf(4.0 if end_up < 3.0 else end_up, end_up, part) + _high * 4.0 * part * (1.0 - part)
	var next := minf(part + 0.02, 1.0)
	var here := way * (_radius + up)
	var there := from.slerp(to, next) * (_radius + lerpf(4.0, end_up, next) + _high * 4.0 * next * (1.0 - next))
	var ahead := there - here if part < 0.98 else -way
	_man.transform = Transform3D(Planet.facing(ahead.normalized(), way), here) * Transform3D(Basis(Vector3.UP, part * 9.0), Vector3.DOWN * 1.2)
	for i in 2:
		_arms[i].rotation.z = (-2.9 if i == 0 else 2.9)
