extends Node3D
## The boss, practising. The head of the putter goes back, waits and comes through along
## the piece's own negative z. A ball in front of it when it comes through is putted at
## `power` metres a second towards `aim`, [x, z] in the course. At other times it is only
## in the way. `size` is the head, `reach` how far it swings each way and `period` how many
## seconds between putts.

## Parts of the period: back, a wait, and through.
const BACK := 0.22
const WAIT := 0.2
const THROUGH := 0.07
const REST := 0.12

var _course: Course
var _size := Vector3(4.2, 1.2, 1.5)
var _reach := 5.0
var _power := 15.0
var _period := 6.5
var _aim := Vector3.ZERO
var _club := AnimatableBody3D.new()
var _hit := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_reach = piece.number("reach", _reach)
	_power = piece.number("power", _power)
	_period = piece.number("period", _period)
	var to: Array = piece.data.get("aim", [0, 0])
	_aim = Vector3(to[0], 0, to[1])
	_club.sync_to_physics = false
	add_child(_club)
	var steel := Build.material(Color("dfe4ea"))
	Build.collision(_club, Build.box_shape(_size), Vector3.UP * (_size.y / 2.0 + 0.08))
	Build.mesh(_club, Build.box_mesh(_size), Vector3.UP * (_size.y / 2.0 + 0.08), steel)
	var shaft := Build.mesh(_club, Build.cylinder_mesh(0.22, 26.0), Vector3(-3.4, 13.4, 0.6), steel)
	shaft.rotation.z = deg_to_rad(15.0)


func _physics_process(_delta: float) -> void:
	var now := fposmod(_course.clock / _period, 1.0)
	var along := 0.0
	var through := false
	if now < BACK:
		along = -smoothstep(0.0, 1.0, now / BACK)
	elif now < BACK + WAIT:
		along = -1.0
	elif now < BACK + WAIT + THROUGH:
		var part := (now - BACK - WAIT) / THROUGH
		along = lerpf(-1.0, 1.0, part * part * (3.0 - 2.0 * part))
		through = part > 0.3
	elif now < BACK + WAIT + THROUGH + REST:
		along = 1.0
	else:
		along = 1.0 - smoothstep(0.0, 1.0, (now - BACK - WAIT - THROUGH - REST) / (1.0 - BACK - WAIT - THROUGH - REST))
	_club.position = Vector3(0, absf(along) * 0.35, -along * _reach)
	_club.rotation.x = along * 0.1
	if not through:
		_hit.clear()
		return
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held or _hit.has(ball.get_instance_id()):
			continue
		var at := to_local(ball.global_position)
		var front := _club.position.z - _size.z / 2.0
		if absf(at.x) < _size.x / 2.0 + 0.1 and at.y < _size.y + 0.4 and at.z < front + 1.2 and at.z > front - 1.3:
			_hit[ball.get_instance_id()] = true
			var way := (_aim - ball.global_position).slide(Vector3.UP).normalized()
			ball.linear_velocity = way * _power
			ball.angular_velocity = Vector3.UP.cross(way * _power) / Ball.RADIUS
			ball.unsettle()
			_course.announce(self, &"tock", [ball.global_position])


func tock(at: Vector3) -> void:
	_course.whoosh.emit(at)
