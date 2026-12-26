extends Node3D
## What is in the middle of The Wheel: the solid hub, the spokes on either side of the road, and an astronaut who has been locked out and knocks to be let in.

var _course: Course
var _man: Node3D
var _arm: Node3D
var _radius := 30.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", 30.0)
	var wide := piece.number("width", 9.0)
	var pale := Build.material(Color("d9dde2"))
	var looks := _course.gadget("clay_look.gd")
	var hub_model: Mesh = looks.model(_course, "hub")
	var spoke_model: Mesh = looks.model(_course, "spoke")
	if hub_model:
		Build.mesh(self, hub_model, Vector3.ZERO, Build.material(Color.WHITE))
	else:
		var hub := Build.mesh(self, Build.cylinder_mesh(3.4, wide + 6.0), Vector3.ZERO, pale)
		hub.rotation.z = PI / 2.0
	var solid := StaticBody3D.new()
	add_child(solid)
	var core := CylinderShape3D.new()
	core.radius = 3.4
	core.height = wide + 6.0
	Build.collision(solid, core).rotation.z = PI / 2.0
	for side: float in [-1.0, 1.0]:
		if hub_model == null:
			var cap := Build.mesh(self, Build.sphere_mesh(2.6, 24), Vector3(side * (wide / 2.0 + 3.0), 0, 0), Build.material(Color("ef8f48")))
			cap.scale.x = 0.5
		for i in 4:
			var way := Vector3.UP.rotated(Vector3.RIGHT, 0.6 + PI / 2.0 * i)
			var spoke := Build.mesh(self, Build.cylinder_mesh(0.55, _radius), way * _radius / 2.0 + Vector3(side * (wide / 2.0 + 1.3), 0, 0), pale)
			if spoke_model:
				# Made 30 long, from the middle out.
				spoke.mesh = spoke_model
				spoke.position -= way * _radius / 2.0
				spoke.material_override = Build.material(Color.WHITE)
			spoke.quaternion = Quaternion(Vector3.UP, way)
		var rim := TorusMesh.new()
		rim.inner_radius = _radius - 0.6
		rim.outer_radius = _radius + 0.8
		rim.rings = 96
		var ring := Build.mesh(self, rim, Vector3(side * (wide / 2.0 + 1.2), 0, 0), Build.material(Color("ef8f48")))
		ring.rotation.z = PI / 2.0
	_man = Node3D.new()
	add_child(_man)
	var suit := Build.material(Color("eeeae0"))
	var gold := Build.material(Color("f0a030"))
	Build.mesh(_man, Build.sphere_mesh(0.75, 24), Vector3.UP * 2.6, suit)
	Build.mesh(_man, Build.sphere_mesh(0.58, 20), Vector3(0, 2.62, -0.28), gold)
	Build.mesh(_man, Build.cylinder_mesh(0.62, 1.3, 0.55), Vector3.UP * 1.4, suit)
	Build.mesh(_man, Build.box_mesh(Vector3(1.0, 1.2, 0.5)), Vector3(0, 1.6, 0.65), Build.material(Color("c9c4d6")))
	for side: float in [-1.0, 1.0]:
		Build.mesh(_man, Build.cylinder_mesh(0.27, 1.0), Vector3(side * 0.32, 0.35, 0.1), suit)
	Build.mesh(_man, Build.cylinder_mesh(0.22, 1.1), Vector3(-0.8, 1.5, 0), suit)
	_arm = Node3D.new()
	_arm.position = Vector3(0.7, 2.0, 0)
	_man.add_child(_arm)
	Build.mesh(_arm, Build.cylinder_mesh(0.22, 1.2), Vector3.DOWN * 0.6, suit)
	Build.mesh(_arm, Build.sphere_mesh(0.3, 14), Vector3.DOWN * 1.25, Build.material(Color("d8503f")))


## He floats beside the road and drifts along it, knocking.
func _process(_delta: float) -> void:
	var time := _course.clock
	var along := 1.0 + 0.8 * sin(time * 0.05)
	var out := Vector3(0, -cos(along), -sin(along))
	_man.position = out * (_radius - 3.6 + 0.3 * sin(time * 0.9)) + Vector3.RIGHT * 7.6
	_man.basis = Basis.looking_at(Vector3.LEFT, -out) * Basis(Vector3.BACK, 0.12 * sin(time * 0.6))
	var knocking := fposmod(time, 4.0) < 1.5
	_arm.rotation.x = 1.75 + (0.3 * absf(sin(time * 12.0)) if knocking else 0.0)
