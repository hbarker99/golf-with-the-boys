extends StaticBody3D
## A bit of wall that any explosion within `reach` metres blows out, for the rest of the
## hole. `at` is the floor under its middle, and it runs along its own x with `size`.

const BITS := 9

var _course: Course
var _reach := 6.0
var _size := Vector3.ONE
var _color := Color.WHITE
var _gone := false


func setup(piece: Piece) -> void:
	_course = piece.course
	_reach = piece.number("reach", 6.0)
	_size = piece.size(Vector3(5, 1.5, 0.9))
	_color = piece.color("7d7594")
	Build.collision(self, Build.box_shape(_size), Vector3.UP * _size.y / 2.0)
	Build.mesh(self, Build.box_mesh(_size), Vector3.UP * _size.y / 2.0, Build.grid_material(_color)).set_meta("ps1", "stone")
	# Cracks, so that you can see it is worth a try.
	for i in 7:
		var crack := Build.mesh(self, Build.box_mesh(Vector3(0.1, 0.9, _size.z + 0.06)),
			Vector3(_size.x * (i / 6.0 - 0.5) * 0.85, _size.y * (0.35 + 0.3 * (i % 2)), 0), Build.material(Color("140d1c")))
		crack.rotation_degrees.z = 35.0 if i % 2 else -40.0
		crack.set_meta("ps1", "plain")


func _ready() -> void:
	_course.boom.connect(_on_boom)


func _on_boom(at: Vector3, explosive: bool) -> void:
	if _gone or not explosive or at.distance_to(global_position) > _reach:
		return
	_gone = true
	_fall.call_deferred(at)


func _fall(at: Vector3) -> void:
	var look := Build.material(_color)
	for i in BITS:
		var bit := RigidBody3D.new()
		bit.mass = 0.4
		bit.add_to_group("loose")
		bit.collision_layer = Build.LOOSE
		bit.collision_mask = Build.SOLID
		var size := Vector3(_size.x / BITS * 0.9, _size.y * randf_range(0.3, 0.6), _size.z * 0.7)
		Build.collision(bit, Build.box_shape(size))
		Build.mesh(bit, Build.box_mesh(size), Vector3.ZERO, look).set_meta("ps1", "rock")
		get_parent().add_child(bit)
		bit.global_position = global_transform * Vector3(_size.x * ((i + 0.5) / BITS - 0.5), 0.9, 0)
		# Outwards, over the pit, so that none of it is left lying in the way.
		var out := (global_position - at).slide(Vector3.UP)
		out = global_basis.z * (signf(out.dot(global_basis.z)) if absf(out.dot(global_basis.z)) > 0.1 else 1.0)
		bit.linear_velocity = out * randf_range(7.0, 12.0) + Vector3.UP * randf_range(2.0, 6.0)
		bit.angular_velocity = Vector3(randf(), randf(), randf()) * 8.0
		get_tree().create_timer(6.0).timeout.connect(bit.queue_free)
	_course.shifted.emit()
	queue_free()
