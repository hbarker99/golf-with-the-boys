extends Node3D
## A giant clam that opens and shuts. Roll in while it is open and it swallows you, thinks
## about it, and always spits you out to `to`, [x, y, z], give or take `spread` metres.
## Shut, it is just a hard shell. `at` is the ground under its middle and it faces its own
## +z. `period` is how long it takes to open and shut, `open` the share of that it is open,
## `offset`, from 0 to 1, where in it it starts, and `time` how long the ball is in the water.

const RADIUS := 2.2
const THINKS := 1.4

var _course: Course
var _lob: GDScript
var _to := Vector3.ZERO
var _spread := 1.5
var _period := 6.0
var _open := 0.5
var _offset := 0.0
var _flight := 4.0
var _lid: AnimatableBody3D
var _mouth: Area3D
var _shut := CollisionShape3D.new()
var _eaten: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_lob = _course.gadget("lob.gd")
	_to = Piece.to_vector(piece.data.get("to", [0, 0, 0]), Vector3.ZERO)
	_spread = piece.number("spread", 1.5)
	_period = piece.number("period", 6.0)
	_open = piece.number("open", 0.5)
	_offset = piece.number("offset", 0.0)
	_flight = piece.number("time", 4.0)
	var shell := Build.material(piece.color("cdb8e0"))
	var flesh := Build.material(Color("ff7eb6"), 0.35)
	# The bottom half is almost level with the ground, so that a ball rolls on in.
	Build.mesh(self, Build.cylinder_mesh(RADIUS, 0.1), Vector3.UP * 0.0, shell)
	Build.mesh(self, Build.cylinder_mesh(RADIUS * 0.8, 0.1), Vector3(0, 0.02, 0), flesh)
	_lid = AnimatableBody3D.new()
	_lid.sync_to_physics = false
	_lid.position = Vector3(0, 0.05, -RADIUS)
	add_child(_lid)
	var cap := SphereMesh.new()
	cap.radius = RADIUS
	cap.height = RADIUS
	cap.is_hemisphere = true
	var top := Build.mesh(_lid, cap, Vector3(0, 0, RADIUS), shell)
	top.scale.y = 0.75
	Build.mesh(_lid, Build.cylinder_mesh(RADIUS * 0.96, 0.06), Vector3(0, 0.0, RADIUS), flesh)
	for i in 7:
		# Ridges, fanning out from the hinge.
		var way := Vector3.BACK.rotated(Vector3.UP, (i - 3) * 0.36)
		Build.mesh(_lid, Build.sphere_mesh(0.3, 8), Vector3(0, 0.12, RADIUS) + way * RADIUS * 0.98, shell)
	var hull := CylinderShape3D.new()
	hull.radius = RADIUS
	hull.height = 1.5
	_shut.shape = hull
	_shut.position = Vector3(0, 0.75, RADIUS)
	_lid.add_child(_shut)
	_mouth = Build.area(self, Vector3.UP * 0.5, Build.cone_shape(RADIUS * 0.8, 1.0, RADIUS * 0.8))


func _physics_process(delta: float) -> void:
	var part := fposmod(_course.clock / _period + _offset, 1.0)
	# Opens slowly, stays open, and snaps shut.
	var open := smoothstep(0.0, 0.12, part) * (1.0 - smoothstep(_open, _open + 0.05, part))
	if not _eaten.is_empty():
		open = 1.0 if _eaten[0].wait < 0.15 else 0.0
	_lid.rotation.x = -deg_to_rad(4.0 + 62.0 * open)
	_shut.disabled = open > 0.02 or not _eaten.is_empty()
	for body in _mouth.get_overlapping_bodies():
		if body is Ball and not body.held and open > 0.5 and _eaten.is_empty() and body.linear_velocity.y < 2.0:
			body.hold()
			_eaten.append({"ball": body, "wait": THINKS})
	for each in _eaten.duplicate():
		if not is_instance_valid(each.ball) or not each.ball.held:
			_eaten.erase(each)
			continue
		each.wait -= delta
		each.ball.global_position = global_position + Vector3.UP * 0.6
		if each.wait <= 0.0:
			_eaten.erase(each)
			var off := Vector3(_course.dice.randf_range(-1, 1), 0, _course.dice.randf_range(-1, 1)) * _spread
			each.ball.release(_lob.through_water(each.ball.global_position, _to + off, _flight))
			_course.announce(self, &"spit")


func spit() -> void:
	_course.whoosh.emit(global_position)
