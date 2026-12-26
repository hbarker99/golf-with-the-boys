extends Node3D
## A practice dummy for jousting: a shield on one end of an arm and a sandbag on the other,
## turning round and round. The bag sweeps just over the ground, `reach` metres out, once
## every `period` seconds, and takes balls with it. `at` is the ground at its post.

var _course: Course
var _period := 5.0
var _arm: AnimatableBody3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_period = piece.number("period", 5.0)
	var reach := piece.number("reach", 4.2)
	var wood := Build.material(Color("8f6a3a"))
	var post := StaticBody3D.new()
	add_child(post)
	Build.collision(post, Build.cone_shape(0.35, 4.0, 0.3), Vector3.UP * 1.5)
	Build.mesh(post, Build.cylinder_mesh(0.35, 4.6, 0.25), Vector3.UP * 1.8, wood)
	_arm = AnimatableBody3D.new()
	_arm.sync_to_physics = false
	add_child(_arm)
	Build.mesh(_arm, Build.box_mesh(Vector3(reach * 2.0, 0.3, 0.3)), Vector3.UP * 4.0, wood)
	Build.mesh(_arm, Build.box_mesh(Vector3(0.25, 1.9, 1.6)), Vector3(-reach, 3.6, 0), Build.material(Color("c22f2f")))
	Build.mesh(_arm, Build.box_mesh(Vector3(0.28, 1.9, 0.35)), Vector3(-reach, 3.6, 0), Build.material(Color("f4efe2")))
	Build.mesh(_arm, Build.cylinder_mesh(0.06, 2.4), Vector3(reach, 2.8, 0), Build.material(Color("f4efe2")))
	Build.collision(_arm, Build.cone_shape(0.8, 1.7, 0.7), Vector3(reach, 0.95, 0))
	Build.mesh(_arm, Build.cylinder_mesh(0.8, 1.7, 0.6), Vector3(reach, 0.95, 0), Build.material(Color("8a5a32")))


func _physics_process(_delta: float) -> void:
	_arm.rotation.y = TAU * _course.clock / _period
