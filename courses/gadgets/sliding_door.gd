extends Node3D
## A pair of doors across a corridor that open and shut in their own time. The lamps over
## them are green while there is time to get through. They never shut on a ball.
## `size` is [across, up, thick], `period` in seconds, `open` how much of it they are open
## for, `late` moves it along so that no two doors keep the same time.

const MOVES := 0.5

var _course: Course
var _size := Vector3(4.6, 3, 0.4)
var _period := 7.0
var _open := 0.55
var _late := 0.0
var _part := 1.0
var _leaves: Array[AnimatableBody3D] = []
var _way: Area3D
var _lamp: StandardMaterial3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(Vector3(4.6, 3, 0.4))
	_period = piece.number("period", 7.0)
	_open = piece.number("open", 0.55)
	_late = piece.number("late", 0.0)
	for side: float in [-1.0, 1.0]:
		var leaf := AnimatableBody3D.new()
		leaf.sync_to_physics = false
		add_child(leaf)
		var size := Vector3(_size.x / 2.0, _size.y, _size.z)
		Build.collision(leaf, Build.box_shape(size), Vector3.UP * _size.y / 2.0)
		Build.mesh(leaf, Build.box_mesh(size), Vector3.UP * _size.y / 2.0, Build.material(piece.color("d8553f")))
		for i in 3:
			Build.mesh(leaf, Build.box_mesh(Vector3(size.x * 0.8, 0.16, size.z + 0.04)), Vector3(0, 0.5 + i * 0.35, 0), Build.material(Color("ffe08a")))
		Build.mesh(leaf, Build.cylinder_mesh(0.4, size.z + 0.06), Vector3(0, 2.1, 0), Build.material(Color("24364d"))).rotation.x = PI / 2.0
		_leaves.append(leaf)
	_lamp = Build.material(Color("7dff8a"), 1.5)
	Build.mesh(self, Build.box_mesh(Vector3(_size.x + 0.8, 0.5, 0.8)), Vector3.UP * (_size.y + 0.25), Build.material(Color("c9d3da")))
	Build.mesh(self, Build.box_mesh(Vector3(1.4, 0.24, 0.9)), Vector3.UP * (_size.y + 0.25), _lamp)
	_way = Build.area(self, Vector3.UP * _size.y / 2.0, Build.box_shape(Vector3(_size.x, _size.y, _size.z + 0.7)))


func _physics_process(delta: float) -> void:
	var left := _period * _open - fposmod(_course.clock + _late, _period)
	var wants := 1.0 if left > 0.0 else 0.0
	if wants < _part:
		for body in _way.get_overlapping_bodies():
			if body is Ball:
				wants = 1.0
	_part = move_toward(_part, wants, delta / MOVES)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_leaves[i].position.x = side * _size.x * (0.25 + 0.5 * smoothstep(0.0, 1.0, _part))
	_lamp.albedo_color = Color("ff4a3a") if left <= 0.0 else Color("ffd23c") if left < 1.0 else Color("7dff8a")
	_lamp.emission = _lamp.albedo_color
