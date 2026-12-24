extends AnimatableBody3D
## A gate that drops across the road and winds itself back up. `at` is the road under
## its middle and it runs along its own x, `width` wide. It is down for `down` seconds of
## every `period`, starting `offset` seconds in. Lamps on both sides go from green to
## amber just before it drops, and red while it is down.

const RISE := 0.9
const DROP := 0.22
const WARN := 1.1
const TALL := 4.6
const LIFT := 4.9
const COLORS: Array[Color] = [Color("5dff86"), Color("ffc030"), Color("ff3a3a")]

var _period := 6.0
var _down := 2.4
var _time := 0.0
var _width := 7.6
var _lamps: Array[Node3D] = []
var _under: Area3D


func setup(piece: Piece) -> void:
	_period = maxf(3.0, piece.number("period", 6.0))
	_down = piece.number("down", 2.4)
	_time = -piece.number("offset", 0.0)
	_width = piece.number("width", 7.6)
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	Build.collision(self, Build.box_shape(Vector3(_width, TALL, 0.5)), Vector3.UP * (TALL / 2.0 + 0.1))
	var bars := []
	var tips := []
	# Close enough together to see that a ball does not fit through.
	var count := int(_width / 0.56)
	for i in count + 1:
		var x := _width * (float(i) / count - 0.5) * 0.96
		bars.append(Transform3D(Basis(), Vector3(x, TALL / 2.0 + 0.7, 0)))
		tips.append(Transform3D(Basis(Vector3.RIGHT, PI), Vector3(x, 0.4, 0)))
	bones.many(self, Build.cylinder_mesh(0.16, TALL - 0.2), bars, bones.IRON, "metal")
	bones.many(self, Build.cylinder_mesh(0.22, 0.7, 0.02), tips, bones.IRON, "metal")
	for high: float in [1.4, 2.9, 4.4]:
		bones.rod(self, Vector3(-_width / 2.0, high, 0), Vector3(_width / 2.0, high, 0), 0.14, bones.IRON, "metal")
	for k in 3:
		var pair := Node3D.new()
		piece.add_child(pair)
		for side: float in [-1.0, 1.0]:
			for face: float in [-1.0, 1.0]:
				bones.ball(pair, Vector3(side * (_width / 2.0 + 0.8), 4.4, face * 1.0), 0.42, COLORS[k], "glow")
		_lamps.append(pair)
	_under = Build.area(piece, Vector3.UP * 0.5, Build.box_shape(Vector3(_width, 1.0, 1.0)))
	position.y = LIFT


## For the finished look: puts the lamps this far to the sides, up, and in front.
func lamps_to(at: Vector3, size: float) -> void:
	for pair in _lamps:
		for lamp: Node3D in pair.get_children():
			lamp.position = Vector3(at.x * signf(lamp.position.x), at.y, at.z * signf(lamp.position.z))
			lamp.scale = Vector3.ONE * size


func _physics_process(delta: float) -> void:
	_time += delta
	var left := _period - fposmod(_time, _period)
	var shut := 0.0
	if left < _down:
		shut = clampf(minf((_down - left) / DROP, left / RISE), 0.0, 1.0)
	var want := LIFT * (1.0 - shut)
	if want < position.y and _nudge():
		# Never squash a ball. Wait just above it until it has been kicked clear.
		want = maxf(want, minf(position.y, 0.75))
	position.y = want
	var lamp := 2 if left < _down else (1 if left < _down + WARN else 0)
	for i in _lamps.size():
		_lamps[i].visible = i == lamp


## Kicks balls out from under it. Whether there were any.
func _nudge() -> bool:
	var found := false
	for body in _under.get_overlapping_bodies():
		if not body is RigidBody3D or (body is Ball and body.held):
			continue
		var side := signf((_under.global_transform.affine_inverse() * body.global_position).z)
		if absf(body.linear_velocity.dot(global_basis.z)) < 5.0:
			body.linear_velocity += global_basis.z * (side if side != 0.0 else 1.0) * 5.0
			if body is Ball:
				(body as Ball).unsettle()
		found = true
	return found
