extends Node3D
## A strip of lights on the floor that shoves a ball the way its arrows run, its own -z.
## `size` is how big it is, `add` how much speed it gives and `power` the least a ball
## leaves with. `steer`, from 0 to 1, is how much of any sideways speed it takes off.
## It never slows a ball that is going its way.

var _add := 5.0
var _power := 0.0
var _steer := 0.5
var _area: Area3D
var _arrows: Array[StandardMaterial3D] = []
var _color := Color("ffd21f")
var _time := 0.0
var _flash := 0.0
var _done := {}


func setup(piece: Piece) -> void:
	_add = piece.number("add", 5.0)
	_power = piece.number("power", 0.0)
	_steer = piece.number("steer", 0.5)
	_color = piece.color("ffd21f")
	var size := piece.size(Vector3(3.0, 0.6, 5.0))
	_area = Build.area(self, Vector3.UP * 0.3, Build.box_shape(Vector3(size.x, 0.6, size.z)))
	Build.mesh(self, Build.box_mesh(Vector3(size.x, 0.02, size.z)), Vector3.UP * 0.005, Build.material(Color("120a33")))
	var count := maxi(2, roundi(size.z / 1.4))
	for i in count:
		var look := Build.material(_color, 0.3)
		_arrows.append(look)
		var middle := size.z * (0.5 - (i + 0.5) / count)
		for side: float in [-1.0, 1.0]:
			var bar := Build.mesh(self, Build.box_mesh(Vector3(size.x * 0.48, 0.02, 0.35)), Vector3(side * size.x * 0.2, 0.02, middle), look)
			bar.rotation.y = -side * 0.6


func _physics_process(delta: float) -> void:
	_time += delta
	_flash = move_toward(_flash, 0.0, delta * 2.0)
	for i in _arrows.size():
		var lit := fposmod(_time * 1.6 - float(i) / _arrows.size(), 1.0) < 0.35
		_arrows[i].emission_energy_multiplier = 0.3 + (0.9 if lit else 0.0) + _flash
	var here := _area.get_overlapping_bodies()
	for body in _done.keys():
		if not is_instance_valid(body) or not body in here:
			_done.erase(body)
	for body in here:
		if not body is Ball or body.held:
			continue
		# Once each time over it, but a ball that has come to a stop on it goes again.
		if _done.has(body) and body.linear_velocity.length() > 1.0:
			continue
		_done[body] = true
		_shove(body)


func _shove(ball: Ball) -> void:
	var way := -global_basis.z
	var up := global_basis.y
	var along := ball.linear_velocity.dot(way)
	var beside := ball.linear_velocity.slide(way)
	var speed := maxf(maxf(along, 0.0) + _add, _power)
	ball.linear_velocity = way * speed + beside.slide(up) * (1.0 - _steer) + up * beside.dot(up)
	ball.angular_velocity = up.cross(way) * speed / Ball.RADIUS
	ball.unsettle()
	_flash = 1.5
