extends Node3D
## A column of bubbles that floats balls up to its top, wobbling, and nudges them off
## towards `out`, [x, z]. Come in too fast and you go straight through and out of the other
## side. `at` is the middle of its foot: `radius`, `height`.

const RISE := 5.0

var _course: Course
var _radius := 2.6
var _height := 9.0
var _out := Vector3.RIGHT


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", 2.6)
	_height = piece.number("height", 9.0)
	var out: Array = piece.data.get("out", [1, 0])
	_out = Vector3(out[0], 0, out[1]).normalized()
	Build.mesh(self, Build.cylinder_mesh(_radius, _height), Vector3.UP * _height / 2.0, Build.material(Color(0.6, 0.95, 1.0, 0.16)))
	var foam := CPUParticles3D.new()
	foam.mesh = Build.sphere_mesh(1.0, 8)
	foam.material_override = Build.material(Color(0.88, 1.0, 1.0, 0.6))
	foam.amount = 90
	foam.lifetime = _height / RISE
	foam.preprocess = 3.0
	foam.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	foam.emission_ring_axis = Vector3.UP
	foam.emission_ring_height = 0.2
	foam.emission_ring_radius = _radius * 0.9
	foam.direction = Vector3.UP
	foam.spread = 4.0
	foam.gravity = Vector3.ZERO
	foam.initial_velocity_min = RISE * 0.9
	foam.initial_velocity_max = RISE * 1.1
	foam.scale_amount_min = 0.08
	foam.scale_amount_max = 0.28
	add_child(foam)


func _physics_process(_delta: float) -> void:
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		var off := Vector3(at.x, 0, at.z)
		if ball.held or off.length() > _radius or at.y < -1.0 or at.y > _height + 2.5:
			continue
		var speed := ball.linear_velocity
		var along := Vector3(speed.x, 0, speed.z)
		var push := Vector3.UP * Tuning.value("gravity") * Tuning.value("water_pull")
		if at.y > _height:
			push += Vector3.UP * (1.0 - speed.y) * 3.0 + (_out * 5.0 - along) * 3.0
		else:
			push += Vector3.UP * (RISE - speed.y) * 2.5
			# It can only hold on to a ball that isn't in a hurry.
			var hold := 1.0 - smoothstep(6.0, 11.0, along.length())
			var time := _course.clock
			push += (-off * 2.5 - along * 1.6 + Vector3(sin(time * 2.3), 0, cos(time * 1.9)) * 2.2) * hold
		ball.unsettle()
		ball.apply_central_force(push * ball.mass)
