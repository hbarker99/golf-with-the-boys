extends Node3D
## A sprung cardboard flap that faces its own negative z and throws the ball `skew`
## degrees to the left of that, or to the right if it is below zero. `size` is how
## wide and tall the flap is, `power` the least speed it gives, `lift` how many degrees
## up it throws, and `wobble` how many degrees off it can be to either side.

## The fastest it throws a ball upwards, in metres a second.
const MOST_RISE := 2.4

var _power := 24.0
var _lift := 8.0
var _wobble := 8.0
var _skew := 0.0
var _flap: Node3D
var _kick := 0.0


func setup(piece: Piece) -> void:
	var size := piece.size(Vector3(4, 1.6, 0.5))
	_power = piece.number("power", 24.0)
	_lift = piece.number("lift", 8.0)
	_wobble = piece.number("wobble", 8.0)
	_skew = piece.number("skew", 0.0)
	_flap = Node3D.new()
	add_child(_flap)
	var board := Build.mesh(_flap, Build.box_mesh(size), Vector3(0, size.y / 2.0, 0), Build.grid_material(piece.color("ffcf3f")))
	board.set_meta("model", "barrier")
	board.set_meta("model_scale", Vector3(size.x / 4.0, size.y / 1.6, 1.0))
	board.set_meta("model_shift", Vector3(0, -size.y / 2.0, -size.z / 2.0 + 0.19))
	# An arrow on its face: up for straight ahead, sideways for a throw to that side.
	var arrow := Node3D.new()
	arrow.position = Vector3(0, size.y / 2.0, -size.z / 2.0 - 0.03)
	arrow.rotation_degrees.z = 0.0 if absf(_skew) < 15.0 else signf(_skew) * -90.0
	_flap.add_child(arrow)
	for side: float in [-1.0, 1.0]:
		var stripe := Build.mesh(arrow, Build.box_mesh(Vector3(0.22, 1.1, 0.05)), Vector3(side * 0.33, 0, 0), Build.material(Color("f6f3ea"), 0.4))
		stripe.rotation_degrees.z = side * 40.0
	var body := StaticBody3D.new()
	add_child(body)
	Build.collision(body, Build.box_shape(size), Vector3(0, size.y / 2.0, 0))
	var area := Area3D.new()
	area.collision_mask = Build.LOOSE
	add_child(area)
	Build.collision(area, Build.box_shape(size + Vector3(0.3, 0.4, 0.9)), Vector3(0, size.y / 2.0, 0))
	area.body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_kick = move_toward(_kick, 0.0, delta * 3.0)
	_flap.position.z = -0.8 * _kick


func _on_body_entered(body: Node3D) -> void:
	if not body is Ball or body.held:
		return
	var way := -global_basis.z.rotated(Vector3.UP, deg_to_rad(_skew + randf_range(-_wobble, _wobble)))
	# It never slows a ball down. A fast one is thrown flatter, or it would clear the road.
	var speed := maxf(body.linear_velocity.length(), _power)
	var lift := minf(deg_to_rad(_lift), asin(minf(1.0, MOST_RISE / speed)))
	way = way.rotated(way.cross(Vector3.UP).normalized(), lift)
	body.global_position += way * 0.6
	body.linear_velocity = way * speed
	# Rolling the new way, or the spin it came in with drags it off to the side.
	body.angular_velocity = Vector3.UP.cross(way) * speed / Ball.RADIUS
	body.unsettle()
	_kick = 1.0
