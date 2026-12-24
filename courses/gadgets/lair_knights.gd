extends Node3D
## Empty suits of armour, standing in the road. Roll between them and nobody is any the
## wiser. Knock one with any speed and they all go over like dominoes, which clears the
## road and makes a terrible noise.
##
## `stand` has a place [x, y, z, turn] for each, in the order they go over. `noise` is
## how much each one adds to waking the piece called `dragon`.

const KNOCK := 4.0
const BEAT := 0.14
const FALL := 0.45
const TALL := 3.4
const STEEL := Color("a8b0c4")
const DARK := Color("6a7088")

var _course: Course
var _bones: RefCounted
var _dragon := ""
var _noise := 0.08
var _knights: Array[Node3D] = []
var _bodies: Array[StaticBody3D] = []
## When each one goes, in seconds from the knock. Empty until then.
var _goes: Array[float] = []
var _time := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_bones = piece.course.gadget("bones.gd").new()
	_dragon = str(piece.data.get("dragon", ""))
	_noise = piece.number("noise", 0.08)
	for each: Array in piece.data.get("stand", []):
		var at := Vector3(each[0], each[1], each[2])
		var body := StaticBody3D.new()
		body.position = at
		add_child(body)
		var shape := CylinderShape3D.new()
		shape.radius = 0.62
		shape.height = TALL
		Build.collision(body, shape, Vector3.UP * TALL / 2.0)
		_bodies.append(body)
		var near := CylinderShape3D.new()
		near.radius = 1.15
		near.height = 1.2
		var i := _knights.size()
		Build.area(body, Vector3.UP * 0.6, near).body_entered.connect(_on_near.bind(i))
		var knight := Node3D.new()
		knight.position = at
		knight.rotation.y = deg_to_rad(each[3])
		add_child(knight)
		_knights.append(knight)
		_dress(knight)


func _dress(knight: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_bones.rod(knight, Vector3(0.3 * side, 0, 0), Vector3(0.28 * side, 1.4, 0), 0.24, STEEL, "metal", 0.29)
		_bones.box(knight, Vector3(0.3 * side, 0.11, -0.15), Vector3(0.44, 0.22, 0.74), DARK, "metal")
		_bones.ball(knight, Vector3(0.68 * side, 2.5, 0), 0.36, DARK, "metal")
		_bones.rod(knight, Vector3(0.7 * side, 2.45, 0), Vector3(0.74 * side, 1.6, -0.25), 0.19, STEEL, "metal")
	_bones.rod(knight, Vector3(0, 1.3, 0), Vector3(0, 2.62, 0), 0.45, STEEL, "metal", 0.6)
	_bones.rod(knight, Vector3(0, 2.72, 0), Vector3(0, 3.42, 0), 0.38, STEEL, "metal", 0.3)
	_bones.box(knight, Vector3(0, 3.12, -0.31), Vector3(0.5, 0.1, 0.16), Color("100810"))
	_bones.rod(knight, Vector3(0, 3.4, 0.05), Vector3(0, 4.1, 0.4), 0.2, Color("d8353a"), "cloth", 0.02)


func _on_near(body: Node3D, i: int) -> void:
	if not _goes.is_empty() or not body is Ball or body.held:
		return
	var way: Vector3 = _bodies[i].global_position - body.global_position
	way.y = 0.0
	if body.linear_velocity.dot(way.normalized()) < KNOCK:
		return
	# It goes straight through him, but not for nothing.
	body.launch(body.linear_velocity * 0.7)
	var goes: Array[float] = []
	for k in _knights.size():
		goes.append(absi(k - i) * BEAT)
	_course.announce(self, "fall", [goes])


## They all go over. `goes` is when, in seconds from now.
func fall(goes: Array[float]) -> void:
	_goes = goes
	_time = 0.0
	for body in _bodies:
		body.queue_free()


func _physics_process(delta: float) -> void:
	if _goes.is_empty() or _time > 4.0:
		return
	var was := _time
	_time += delta
	for i in _knights.size():
		var part := clampf((_time - _goes[i]) / FALL, 0.0, 1.0)
		_knights[i].rotation.x = -PI / 2.0 * part * part
		var down := _goes[i] + FALL
		if was < down and _time >= down:
			_course.boom.emit(_knights[i].global_position, false)
			_scatter(_knights[i])
			var him: Piece = _course.pieces.get(_dragon)
			if him:
				him.get_child(0).call("hear", _noise)


## Bits of armour that have rolled out of the way, to the sides of the road.
func _scatter(knight: Node3D) -> void:
	for bit: Node3D in knight.get_children():
		bit.set_meta("ps1", "metal")
	var gone := create_tween()
	gone.tween_property(knight, "scale", Vector3.ONE * 0.01, 0.5).set_delay(0.25)
	gone.tween_callback(knight.hide)
