extends Node3D
## A dance machine's floor: 3 by 3 pads, `pad` metres each, level with the carpet. Every
## `beat` seconds the music moves on and the next ones light up. A ball on a lit pad is kicked
## the way its arrow points, at `kick` metres a second. `arrows` are degrees, left is plus,
## row by row starting at the far left.

const LIT := [[1, 3, 8], [0, 4, 5], [2, 1, 6], [4, 7, 3], [1, 5, 0], [2, 4, 7]]

var _course: Course
var _pad := 3.6
var _beat := 0.8
var _kick := 15.0
var _arrows: Array = []
var _looks: Array[StandardMaterial3D] = []
var _kicked := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_pad = piece.number("pad", 3.6)
	_beat = piece.number("beat", 0.8)
	_kick = piece.number("kick", 15.0)
	_arrows = piece.data.get("arrows", [-20, 0, 20, -45, 0, 45, -60, 0, 60])
	var paints := ["ff4fa0", "2fd8ff", "ffd21f"]
	for i in 9:
		var at := Vector3((i % 3 - 1) * _pad, 0.02, (i / 3 - 1) * _pad)
		var look := Build.material(Color(paints[(i + i / 3) % 3]), 0.1)
		_looks.append(look)
		Build.mesh(self, Build.box_mesh(Vector3(_pad - 0.15, 0.03, _pad - 0.15)), at, look)
		var arrow := Node3D.new()
		arrow.position = at + Vector3.UP * 0.025
		arrow.rotation_degrees.y = _arrows[i]
		add_child(arrow)
		var white := Build.material(Color.WHITE, 0.4)
		Build.mesh(arrow, Build.box_mesh(Vector3(0.35, 0.02, 1.8)), Vector3(0, 0, 0.1), white)
		for side: float in [-1.0, 1.0]:
			Build.mesh(arrow, Build.box_mesh(Vector3(0.35, 0.02, 1.2)), Vector3(side * 0.36, 0, -0.5), white).rotation.y = side * 0.7


func _lit() -> Array:
	return LIT[posmod(floori(_course.clock / _beat), LIT.size())]


func _physics_process(_delta: float) -> void:
	var lit := _lit()
	for i in 9:
		_looks[i].emission_enabled = true
		_looks[i].emission_energy_multiplier = 1.3 if i in lit else 0.05
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or at.y < 0.0 or at.y > 0.5 or absf(at.x) > _pad * 1.5 or absf(at.z) > _pad * 1.5:
			continue
		var i := clampi(roundi(at.x / _pad), -1, 1) + 1 + 3 * (clampi(roundi(at.z / _pad), -1, 1) + 1)
		# A ball at rest is left alone, or nobody could ever take aim from here.
		if not i in lit or ball.settled or _course.clock < float(_kicked.get(ball.get_instance_id(), 0.0)):
			continue
		_kicked[ball.get_instance_id()] = _course.clock + 1.5
		var way := (global_basis * Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(_arrows[i]))).normalized()
		var speed := maxf(_kick, ball.linear_velocity.length() * 0.8)
		_course.announce(self, &"stomp", [ball.global_position])
		ball.launch(way * speed, speed)


func stomp(at: Vector3) -> void:
	_course.whoosh.emit(at)
