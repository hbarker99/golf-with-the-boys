extends Node3D
## The hole in the floor of a station where the submarine comes in, and it has never once
## parked properly. It comes up, fits the hole for a moment so that you can roll over it,
## bumps about and goes down again. With no submarine there, the hole is just a hole.
## `size` is [across, how deep it dives, along], `period` seconds for a whole try, and
## `parks` how much of that it is up for, from 0 to 1. Its lamp blinks before it goes.

const MOVES := 1.3

var _course: Course
var _size := Vector3(4, 6, 4)
var _period := 9.0
var _parks := 0.4
var _late := 0.0
var _sub: AnimatableBody3D
var _lamp: StandardMaterial3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(Vector3(4, 6, 4))
	_period = piece.number("period", 9.0)
	_parks = piece.number("parks", 0.4)
	_late = piece.number("late", 0.0)
	var trim := Build.material(Color("ffd23c"))
	for x: float in [-1.0, 1.0]:
		Build.mesh(self, Build.box_mesh(Vector3(0.18, 0.02, _size.z + 0.36)), Vector3(x * (_size.x / 2.0 + 0.09), 0.012, 0), trim)
		Build.mesh(self, Build.box_mesh(Vector3(_size.x, 0.02, 0.18)), Vector3(0, 0.012, x * (_size.z / 2.0 + 0.09)), trim)
	_sub = AnimatableBody3D.new()
	_sub.sync_to_physics = false
	add_child(_sub)
	var yellow := Build.material(Color("e8c234"))
	Build.collision(_sub, Build.box_shape(Vector3(_size.x - 0.06, 0.6, _size.z - 0.06)), Vector3.DOWN * 0.3)
	Build.mesh(_sub, Build.box_mesh(Vector3(_size.x - 0.1, 0.6, _size.z - 0.1)), Vector3.DOWN * 0.3, yellow)
	var hull := Build.mesh(_sub, Build.sphere_mesh(1.0), Vector3.DOWN * 1.5, yellow)
	hull.scale = Vector3(_size.x * 0.62, 1.5, _size.z * 0.9)
	Build.mesh(_sub, Build.cylinder_mesh(0.7, 0.012), Vector3.UP * 0.006, Build.material(Color("8a6d1c")))
	_lamp = Build.material(Color("7dff8a"), 1.5)
	for x: float in [-0.42, 0.42]:
		Build.mesh(_sub, Build.box_mesh(Vector3(0.3, 0.02, 0.3)), Vector3(x * _size.x, 0.004, _size.z * 0.42), _lamp)


## How long until it goes down again, or a number below 0 while it is away.
func _left() -> float:
	return _period * _parks - fposmod(_course.clock + _late, _period)


func _physics_process(_delta: float) -> void:
	var time := fposmod(_course.clock + _late, _period)
	var up := _period * _parks
	var down := smoothstep(up, up + MOVES, time) * (1.0 - smoothstep(_period - MOVES, _period, time))
	_sub.position = Vector3(sin(time * 2.0) * 0.3 * down, -_size.y * down, 0)
	_sub.rotation.y = sin(time * 1.3) * 0.25 * down
	var soon := up - time < 1.1 and int(time * 6.0) % 2 == 0
	_lamp.albedo_color = Color("ff4a3a") if soon or down > 0.0 else Color("7dff8a")
	_lamp.emission = _lamp.albedo_color
