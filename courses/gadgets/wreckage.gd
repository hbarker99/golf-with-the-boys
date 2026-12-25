extends Node3D
## What is left of the holes before this one, going round and round. `rings` is a list of
## `{"radius": 20, "seconds": 40, "things": ["hedge", "cannon"], "from": 0}`. The things are
## spread evenly round, starting `from` degrees, and ride along the ground. Negative
## `seconds` go the other way. Things: hedge, cannon, snowman, moon, garden, satellite, rock.

var _course: Course
var _things: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	for ring: Dictionary in piece.data.get("rings", []):
		var names: Array = ring.get("things", ["rock"])
		for i in names.size():
			var body := AnimatableBody3D.new()
			body.sync_to_physics = false
			add_child(body)
			_make(body, str(names[i]))
			_things.append({"body": body, "radius": float(ring.get("radius", 20.0)), "seconds": float(ring.get("seconds", 40.0)),
				"from": deg_to_rad(float(ring.get("from", 0.0))) + TAU * i / names.size(), "tumble": i * 1.7})
	_go()


func _physics_process(_delta: float) -> void:
	_go()


func _go() -> void:
	for thing in _things:
		var round_way: float = thing.from + TAU * fposmod(_course.clock / float(thing.seconds), 1.0) * 1.0
		var body: AnimatableBody3D = thing.body
		body.transform = Transform3D(Basis(Vector3.UP, -round_way), Vector3(cos(round_way), 0, sin(round_way)) * float(thing.radius))


## Each is about as wide as it is long along its way, which is its z.
func _make(body: Node3D, what: String) -> void:
	var red := Color("c23b3b")
	match what:
		"hedge":
			Build.collision(body, Build.box_shape(Vector3(1.6, 3.0, 9.0)), Vector3.UP * 1.2)
			var earth := Build.mesh(body, Build.box_mesh(Vector3(2.6, 1.0, 9.6)), Vector3.UP * 0.4, Build.material(Color("8a5a3c")))
			earth.rotation.z = 0.06
			for i in 9:
				Build.mesh(body, Build.sphere_mesh(0.95, 12), Vector3(0.1 * (i % 3 - 1), 1.6 + 0.2 * (i % 2), -4.0 + i), Build.material(Color("4d9a45")))
		"cannon":
			Build.collision(body, Build.box_shape(Vector3(2.6, 2.6, 6.0)), Vector3.UP * 1.2)
			var tube := Build.mesh(body, Build.cylinder_mesh(1.2, 5.2, 0.9), Vector3.UP * 1.3, Build.material(red))
			tube.rotation = Vector3(PI / 2.0 - 0.15, 0, 0)
			for end: float in [-1.4, 0.9]:
				var band := Build.mesh(body, Build.cylinder_mesh(1.3, 0.4), Vector3(0, 1.3 + end * 0.15, end), Build.material(Color("e8b04a")))
				band.rotation.x = PI / 2.0 - 0.15
			var wheel := Build.mesh(body, Build.cylinder_mesh(1.4, 0.35), Vector3(1.4, 1.3, 1.0), Build.material(Color("343a48")))
			wheel.rotation.z = PI / 2.0 + 0.2
		"snowman":
			var tall := CapsuleShape3D.new()
			tall.radius = 1.3
			tall.height = 4.4
			Build.collision(body, tall, Vector3.UP * 1.6)
			var snow := Build.material(Color("eef2f6"))
			Build.mesh(body, Build.sphere_mesh(1.4, 24), Vector3.UP * 0.9, snow)
			Build.mesh(body, Build.sphere_mesh(1.0, 24), Vector3.UP * 2.6, snow)
			# His head has come off and goes along beside him.
			Build.mesh(body, Build.sphere_mesh(0.7, 24), Vector3(0.3, 0.6, 2.4), snow)
			Build.collision(body, _ball_shape(0.75), Vector3(0.3, 0.6, 2.4))
			Build.mesh(body, Build.cylinder_mesh(0.5, 0.9), Vector3(0.3, 1.5, 2.4), Build.material(Color("2b2f36")))
		"moon":
			Build.collision(body, _ball_shape(3.0), Vector3.UP * 1.4)
			Build.mesh(body, Build.sphere_mesh(3.0, 40), Vector3.UP * 1.4, Build.material(Color("c75a94")))
			Build.mesh(body, Build.cylinder_mesh(0.07, 2.6), Vector3(0.6, 5.2, 0), Build.material(Color("f4f4f0"))).rotation.z = -0.25
			Build.mesh(body, Build.box_mesh(Vector3(1.3, 0.8, 0.06)), Vector3(1.5, 5.8, 0), Build.material(Color("e0503f"))).rotation.z = -0.25
		"garden":
			Build.collision(body, _ball_shape(3.4), Vector3.UP * 0.6)
			Build.mesh(body, Build.sphere_mesh(3.4, 40), Vector3.UP * 0.6, Build.material(Color("63bb4c")))
			Build.mesh(body, Build.cylinder_mesh(0.3, 1.6), Vector3(0, 4.6, 0), Build.material(Color("8a5a3c")))
			Build.mesh(body, Build.sphere_mesh(1.1, 18), Vector3(0, 6.0, 0), Build.material(Color("3f9a3f")))
		"satellite":
			Build.collision(body, Build.box_shape(Vector3(1.2, 2.2, 8.0)), Vector3.UP)
			var model: Mesh = _course.gadget("clay_look.gd").model(_course, "satellite")
			if model:
				Build.mesh(body, model, Vector3.UP * 1.1, Build.material(Color.WHITE))
				return
			Build.mesh(body, Build.box_mesh(Vector3(0.4, 2.0, 7.6)), Vector3.UP * 1.1, Build.material(Color("3050c8")))
			Build.mesh(body, Build.cylinder_mesh(1.0, 2.4), Vector3.UP * 1.1, Build.material(Color("e8b04a")))
		_:
			Build.collision(body, _ball_shape(2.0), Vector3.UP * 0.8)
			Build.mesh(body, Build.sphere_mesh(2.0, 20), Vector3.UP * 0.8, Build.material(Color("9a7f78")))


func _ball_shape(radius: float) -> SphereShape3D:
	var made := SphereShape3D.new()
	made.radius = radius
	return made
