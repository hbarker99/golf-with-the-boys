extends Node3D
## A strip of lights on the floor that keeps pushing a ball the way its arrows run, its
## own -z, for as long as the ball is on it. `size` is how big it is and `push` how hard
## it pushes (gravity is 12). `steer` is how quickly it straightens out a ball crossing it.

var _push := 25.0
var _steer := 1.5
var _area: Area3D
var _arrows: Array[StandardMaterial3D] = []
var _time := 0.0
var _flash := 0.0


func setup(piece: Piece) -> void:
	_push = piece.number("push", 25.0)
	_steer = piece.number("steer", 1.5)
	var size := piece.size(Vector3(3.0, 0.6, 5.0))
	_area = Build.area(self, Vector3.UP * 0.3, Build.box_shape(Vector3(size.x, 0.6, size.z)))
	Build.mesh(self, Build.box_mesh(Vector3(size.x, 0.02, size.z)), Vector3.UP * 0.005, Build.material(Color("120a33")))
	var count := maxi(2, roundi(size.z / 1.4))
	for i in count:
		var look := Build.material(piece.color("ffd21f"), 0.3)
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
	var way := -global_basis.z
	for body in _area.get_overlapping_bodies():
		if not body is Ball or body.held:
			continue
		var beside: Vector3 = body.linear_velocity.slide(way).slide(global_basis.y)
		body.linear_velocity += way * _push * delta - beside * minf(1.0, _steer * delta)
		body.unsettle()
		_flash = 1.2
