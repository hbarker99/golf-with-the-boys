extends Node3D
## A skeleton who pushes his boulder up the road, loses it near the top, and trudges
## back down to start again, for ever. In front of it you get shoved uphill. When he
## loses it, it comes back down the road and bowls over whatever it meets.
##
## `road` has the points [x, y, z] he goes along. The boulder is `radius` big.

enum Doing { PUSHING, SLIPPING, ROLLING, TRUDGING }

const PACE := 2.5
const TRUDGE := 4.5
const STEP := 0.8

var _course: Course
var _bones: RefCounted
var _road: Array[Vector3] = []
var _radius := 2.1
var _doing := Doing.PUSHING
var _for := 0.0
## How far along his road the boulder and he are, in metres.
var _stone := 4.0
var _him := 0.0
var _speed := 0.0
var _rock: AnimatableBody3D
var _rock_look: Node3D
var _feet: AnimatableBody3D
var _body: Node3D
var _head: Node3D
var _rods: Array[MeshInstance3D] = []
var _walked := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	_radius = piece.number("radius", 2.1)
	for each: Array in piece.data.get("road", []):
		_road.append(Vector3(each[0], each[1], each[2]))
	_rock = AnimatableBody3D.new()
	add_child(_rock)
	var ball := SphereShape3D.new()
	ball.radius = _radius
	Build.collision(_rock, ball)
	_rock_look = Node3D.new()
	add_child(_rock_look)
	_bones.mesh(_rock_look, Build.sphere_mesh(_radius, 11), Transform3D(), Color("b0a0a8"), "rock")
	for i in 7:
		var way := Vector3(sin(i * 2.0), cos(i * 1.3), cos(i * 2.6)).normalized()
		_bones.ball(_rock_look, way * _radius * 0.8, _radius * 0.3, Color("8f7f8a"), "rock")
	_feet = AnimatableBody3D.new()
	add_child(_feet)
	var legs := CapsuleShape3D.new()
	legs.radius = 0.4
	legs.height = 2.4
	Build.collision(_feet, legs, Vector3.UP * 1.25)
	_body = Node3D.new()
	add_child(_body)
	_bones.torso(_body, Vector3.ZERO, Vector3(0, 1.35, 0), Vector3.RIGHT, 0.7)
	_head = Node3D.new()
	add_child(_head)
	var skull: Node3D = _bones.skull(_head, Vector3.ZERO, Vector3.FORWARD, 0.66)
	_bones.mesh(skull, Build.cylinder_mesh(0.69, 0.2), Transform3D(Basis(), Vector3(0, 0.36, 0.05)), Color("d8353a"), "cloth")
	for i in 8:
		var stick := Build.cylinder_mesh(1.0, 1.0)
		stick.radial_segments = 7
		_rods.append(_bones.mesh(self, stick, Transform3D(), _bones.BONE, "bone"))
	_him = _stone - _behind()
	_place()


func _behind() -> float:
	return _radius + 0.9


func _length() -> float:
	return _road.size() - 1.0


func _spot(along: float) -> Vector3:
	var i := clampi(int(along), 0, _road.size() - 2)
	return _road[i].lerp(_road[i + 1], clampf(along - i, 0.0, 1.0))


func _way(along: float) -> Vector3:
	return (_spot(along + 0.6) - _spot(along - 0.6)).normalized()


## The boulder wanders across the road a bit, more on its way down.
func _stone_at(along: float) -> Vector3:
	var way := _way(clampf(along, 1.0, _length() - 1.0))
	return _spot(along) + way.cross(Vector3.UP).normalized() * sin(along * 0.16) * 2.6 + Vector3.UP * _radius


func _physics_process(delta: float) -> void:
	_for += delta
	var was := _him
	match _doing:
		Doing.PUSHING:
			# He slows down as it gets harder, and strains.
			var tired := lerpf(1.0, 0.45, smoothstep(_length() * 0.7, _length(), _stone))
			_stone += PACE * tired * (1.0 + 0.35 * sin(_for * 5.0)) * delta
			_him = _stone - _behind()
			if _stone >= _length() - 1.0:
				_go(Doing.SLIPPING)
		Doing.SLIPPING:
			# Nearly. It rocks for a moment, and he knows.
			_stone += cos(_for * 9.0) * 0.5 * delta
			if _for > 1.3:
				_speed = 0.0
				_go(Doing.ROLLING)
		Doing.ROLLING:
			_speed = minf(_speed + 5.0 * delta, 13.0)
			_stone -= _speed * delta
			if _stone < _behind() + 6.0:
				_speed = maxf(1.0, _speed - 26.0 * delta)
			if _stone <= _behind() + 0.5:
				_go(Doing.TRUDGING)
		Doing.TRUDGING:
			_him = maxf(_stone - _behind(), _him - TRUDGE * delta)
			if _him <= _stone - _behind():
				_go(Doing.PUSHING)
	_walked += absf(_him - was)
	_place()


func _go(what: Doing) -> void:
	_doing = what
	_for = 0.0


func _place() -> void:
	var at := _stone_at(_stone)
	var moved := at - _rock.position
	_rock.position = at
	_rock_look.position = at
	if moved.length() > 0.0001 and moved.length() < 2.0:
		_rock_look.basis = (Basis(Vector3.UP.cross(moved).normalized(), moved.length() / _radius) * _rock_look.basis).orthonormalized()
	_pose()


## Thighs, shins, upper arms and forearms, from where he is and what he is up to.
func _pose() -> void:
	var pushing := _doing == Doing.PUSHING or _doing == Doing.SLIPPING
	var way := _way(clampf(_him, 1.0, _length() - 1.0))
	way.y = 0.0
	way = way.normalized()
	var here := _spot(_him)
	if pushing:
		here = _rock.position - Vector3.UP * _radius - way * _behind()
		here.y = _spot(_him).y
	else:
		# He steps out of the way of it, and walks down beside its line.
		here += way.cross(Vector3.UP) * sin(_him * 0.16) * 2.6
	_feet.position = here
	# Lying down on the job lets it go over him.
	_feet.process_mode = Node.PROCESS_MODE_INHERIT
	for shape: CollisionShape3D in _feet.get_children():
		shape.disabled = _doing == Doing.ROLLING
	var ducks := smoothstep(0.0, 0.4, _for) if _doing == Doing.ROLLING else 0.0
	var ahead := way if pushing or _doing == Doing.ROLLING else -way
	var side := ahead.cross(Vector3.UP)
	var lean := 0.75 if pushing else 0.3
	var hip := here + Vector3.UP * lerpf(1.7, 0.45, ducks) - ahead * (0.5 if pushing else 0.0)
	var up := (Vector3.UP * cos(lean) + ahead * sin(lean)).normalized().lerp(ahead, ducks).normalized()
	_body.transform = Transform3D(Basis(side, up, side.cross(up)), hip)
	var neck := hip + up * 1.35
	var look := ahead + (Vector3.DOWN * 0.7 if _doing == Doing.TRUDGING else Vector3.ZERO)
	_head.transform = Transform3D(Basis.looking_at(look, Vector3.UP), neck + up * 0.45 + Vector3.UP * 0.2)
	for i in 2:
		var hand := -1.0 if i == 0 else 1.0
		var stride := sin(_walked / STEP * PI * 0.5 + (0.0 if i == 0 else PI))
		var foot := here + side * 0.45 * hand + ahead * (stride * 0.7 - (0.9 if pushing else 0.0)) + Vector3.UP * (0.12 + 0.3 * maxf(0.0, cos(_walked / STEP * PI * 0.5 + (0.0 if i == 0 else PI))) * (1.0 - ducks))
		_bend(i * 2, hip + side * 0.35 * hand, foot, ahead, 0.95)
		var shoulder := neck + side * 0.8 * hand
		var grip := shoulder + ahead * 1.1 + Vector3.DOWN * 0.25 if pushing else shoulder + Vector3.DOWN * 1.5 + ahead * 0.35 * -stride
		_bend(4 + i * 2, shoulder, grip.lerp(shoulder + ahead * 1.3, ducks), -ahead + Vector3.DOWN, 0.8)


func _bend(first: int, a: Vector3, b: Vector3, out: Vector3, bone: float) -> void:
	var half := a.distance_to(b) / 2.0
	var rise := sqrt(maxf(0.0, bone * bone - half * half))
	var straight := (b - a).normalized()
	var knee := (a + b) / 2.0 + out.slide(straight).normalized() * rise
	for part: Array in [[first, a, knee], [first + 1, knee, b]]:
		var y: Vector3 = part[2] - part[1]
		var x := y.cross(Vector3(0.13, 0.2, 1)).normalized() * 0.14
		_rods[part[0]].transform = Transform3D(Basis(x, y, x.cross(y).normalized() * 0.14), (part[1] + part[2]) / 2.0)
