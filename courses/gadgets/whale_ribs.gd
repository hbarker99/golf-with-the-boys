extends Node3D
## The ribs of a whale, standing in a row on both sides of a road like a tunnel. Bank off
## them. A hard enough hit knocks one out, and then the others sag towards the middle, a
## bit more each time. `ribs` has a line for each: [x, y, z, yaw in degrees, side], where
## side is -1 for left of the road and 1 for right. `strength` is how fast a ball has to
## be to knock one out, `half` how far the middle of the road is.

const PARTS := 5
const SAG := 5.0
const MOST := 20.0

var _course: Course
var _strength := 17.0
var _half := 3.2
var _high := 4.6
var _sag := 0.0
var _broken := 0
var _ribs: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_strength = piece.number("strength", 17.0)
	_half = piece.number("half", 3.2)
	_high = piece.number("high", 4.6)
	var bone := Build.material(piece.color("d9dcc8"))
	for line: Array in piece.data.get("ribs", []):
		var stand := Node3D.new()
		stand.position = Vector3(line[0], line[1], line[2])
		stand.rotation.y = deg_to_rad(line[3])
		add_child(stand)
		var side := float(line[4])
		var rib := AnimatableBody3D.new()
		rib.sync_to_physics = false
		stand.add_child(rib)
		var last := _along(0, side)
		for i in range(1, PARTS + 1):
			var next := _along(i, side)
			var shape := CapsuleShape3D.new()
			shape.radius = 0.3 - 0.03 * i
			shape.height = last.distance_to(next) + shape.radius * 2.0
			var place := Transform3D(Basis(Quaternion(Vector3.UP, (next - last).normalized())), (last + next) / 2.0)
			Build.collision(rib, shape).transform = place
			Build.mesh(rib, Build.cylinder_mesh(shape.radius, last.distance_to(next)), Vector3.ZERO, bone).transform = place
			Build.mesh(rib, Build.sphere_mesh(shape.radius, 8), next, bone)
			last = next
		var near := Build.area(rib, Vector3.UP * 0.9, Build.box_shape(Vector3(1.3, 2.4, 1.3)))
		var index := _ribs.size()
		near.body_entered.connect(func(body: Node3D) -> void: _on_near(index, body))
		_ribs.append({"rib": rib, "side": side, "gone": false, "time": 0.0})


## A rib from its foot, up and over to the middle.
func _along(i: int, side: float) -> Vector3:
	var angle := PI / 2.0 * i / PARTS
	return Vector3(-side * _half * (1.0 - cos(angle)) + side * 0.5 * sin(angle * 2.0), -0.4 + _high * sin(angle), 0)


func _on_near(index: int, body: Node3D) -> void:
	if body is Ball and not _ribs[index].gone and body.linear_velocity.length() > _strength:
		_course.announce(self, &"knock_out", [index])


func knock_out(index: int) -> void:
	if _ribs[index].gone:
		return
	_ribs[index].gone = true
	_broken += 1
	_course.boom.emit(_ribs[index].rib.global_position, false)
	_course.shifted.emit()


func _physics_process(delta: float) -> void:
	_sag = lerpf(_sag, minf(_broken * SAG, MOST), 1.0 - exp(-2.0 * delta))
	for each in _ribs:
		var rib: AnimatableBody3D = each.rib
		if each.gone:
			each.time += delta
			# It still stops the ball that did it, and then falls away outwards.
			if each.time > 0.12:
				rib.collision_layer = 0
			rib.rotation.z = -each.side * minf(each.time * each.time * 0.5, 2.6)
			rib.position.y = -maxf(0.0, each.time - 1.2) * 2.0
			rib.visible = each.time < 5.0
		else:
			rib.rotation.z = each.side * deg_to_rad(_sag)
