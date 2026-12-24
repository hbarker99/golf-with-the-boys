extends Node3D
## A skeleton burglar who tiptoes over the road and back with a sack of gold. He freezes
## whenever the dragon stirs. Bump into him and he drops the lot and runs for it.
##
## `ends` has the two points [x, y, z] he goes between, `period` is how long there and
## back takes. `noise` is how much dropping it all adds to waking the piece called `dragon`.

const BUMP := 2.5
const AWAY := 14.0
const FLEE := 0.9

var _course: Course
var _bones: RefCounted
var _dragon := ""
var _noise := 0.2
var _period := 11.0
var _ends: Array[Vector3] = []
## His own clock, which stops while he stands still.
var _walk := 0.0
var _off := 0.0
var _feet: AnimatableBody3D
var _him: Node3D
var _sack: MeshInstance3D
var _rods: Array[MeshInstance3D] = []
var _dropped: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	_dragon = str(piece.data.get("dragon", ""))
	_noise = piece.number("noise", 0.2)
	_period = piece.number("period", 11.0)
	for each: Array in piece.data.get("ends", []):
		_ends.append(Vector3(each[0], each[1], each[2]))
	_feet = AnimatableBody3D.new()
	add_child(_feet)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.6
	shape.height = 3.0
	Build.collision(_feet, shape, Vector3.UP * 1.5)
	var sack := SphereShape3D.new()
	sack.radius = 0.95
	Build.collision(_feet, sack, Vector3(0, 1.0, 1.35))
	var near := SphereShape3D.new()
	near.radius = 1.9
	Build.area(_feet, Vector3(0, 0.6, 0.5), near).body_entered.connect(_on_near)
	_him = Node3D.new()
	_feet.add_child(_him)
	_bones.torso(_him, Vector3(0, 1.75, 0.15), Vector3(0, 2.8, -0.35), Vector3.RIGHT, 0.58)
	_bones.skull(_him, Vector3(0, 3.3, -0.65), Vector3(0.35, 0.05, -1), 0.6)
	_bones.mesh(_him, Build.cylinder_mesh(0.64, 0.24), Transform3D(Basis(), Vector3(0, 3.42, -0.62)), Color("241a30"), "cloth")
	for side: float in [-1.0, 1.0]:
		_bones.limb(_him, Vector3(0.7 * side, 2.72, -0.3), Vector3(0.85 * side, 2.3, -0.95 * side))
	_bones.limb(_him, Vector3(0.85, 2.3, -0.95), Vector3(0.62, 2.85, -1.4))
	_bones.limb(_him, Vector3(-0.85, 2.3, 0.95), Vector3(-0.2, 2.3, 1.3))
	_sack = _bones.ball(_him, Vector3(0, 1.35, 1.45), 1.0, Color("9a7a50"), "cloth", Vector3(1, 1.1, 1))
	for i in 4:
		var stick := Build.cylinder_mesh(1.0, 1.0)
		stick.radial_segments = 7
		_rods.append(_bones.mesh(_him, stick, Transform3D(), _bones.BONE, "bone"))
	_place()


func _calm() -> bool:
	var him: Piece = _course.pieces.get(_dragon)
	return him == null or him.get_child(0).call("asleep")


func _on_near(body: Node3D) -> void:
	if _off > 0.0 or not body is Ball or body.held:
		return
	if (body.linear_velocity - Vector3.ZERO).length() < BUMP:
		return
	_course.announce(self, "drop")
	var him: Piece = _course.pieces.get(_dragon)
	if him:
		him.get_child(0).call("hear", _noise)


## Off he goes, leaving the gold where it fell.
func drop() -> void:
	_off = AWAY
	_course.boom.emit(_feet.global_position, false)
	for shape in _feet.find_children("", "CollisionShape3D", false, false):
		(shape as CollisionShape3D).set_deferred("disabled", true)
	if _dropped:
		_dropped.queue_free()
	_dropped = Node3D.new()
	add_child(_dropped)
	var coins := []
	var chance := RandomNumberGenerator.new()
	chance.seed = int(_walk * 10.0)
	for i in 40:
		var turn := chance.randf() * TAU
		coins.append(Transform3D(Basis.from_euler(Vector3(chance.randfn(0.0, 0.1), 0, chance.randfn(0.0, 0.1))),
			_feet.position + Vector3(cos(turn), 0, sin(turn)) * chance.randf() * 2.4 + Vector3.UP * 0.06))
	_bones.many(_dropped, Build.cylinder_mesh(0.34, 0.09), coins, Color("ffcf50"), "metal")
	_sack.hide()


func _physics_process(delta: float) -> void:
	if _off > 0.0:
		var was := _off
		_off -= delta
		if _off <= 0.0:
			_sack.show()
			for shape in _feet.find_children("", "CollisionShape3D", false, false):
				(shape as CollisionShape3D).disabled = false
			# Back for more, from where he ran to.
			_walk = 0.0
		elif was > AWAY - FLEE:
			_feet.position = _feet.position.move_toward(_ends[0], 14.0 * delta)
			_legs(_off * 9.0, 0.9)
		_him.visible = _off > AWAY - FLEE or _off <= 0.0
		if _off > 0.0:
			return
	if _calm():
		_walk += delta
	_place()


func _place() -> void:
	var part := fposmod(_walk / _period, 1.0) * 2.0
	var there := part < 1.0
	var along := part if there else 2.0 - part
	_feet.position = _ends[0].lerp(_ends[1], along)
	var way := (_ends[1] - _ends[0]) * (1.0 if there else -1.0)
	way.y = 0.0
	_feet.basis = Basis.looking_at(way.normalized(), Vector3.UP)
	_him.position.y = 0.12 * absf(sin(_walk * 3.4))
	_legs(_walk * 3.4, 0.6)


## High knees, on his toes.
func _legs(step: float, stride: float) -> void:
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var turn := step + (PI if i else 0.0)
		var hip := Vector3(0.3 * side, 1.75, 0.15)
		var foot := Vector3(0.36 * side, 0.12 + 0.75 * maxf(0.0, cos(turn)) - _him.position.y, -sin(turn) * stride)
		var knee := (hip + foot) / 2.0 + Vector3(0, 0.1, -0.35 - 0.4 * maxf(0.0, cos(turn)))
		for part: Array in [[i * 2, hip, knee], [i * 2 + 1, knee, foot]]:
			var y: Vector3 = part[2] - part[1]
			var x := y.cross(Vector3(0.13, 0.2, 1)).normalized() * 0.14
			_rods[part[0]].transform = Transform3D(Basis(x, y, x.cross(y).normalized() * 0.14), (part[1] + part[2]) / 2.0)
