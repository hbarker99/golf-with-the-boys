extends Node3D
## Somebody's tower of mugs. Hit it hard and it comes down, and it stays down. The bottom
## row goes across the way, along the piece's own x. `rows` is how many mugs are in each,
## from the bottom up, `radius` and `high` the size of one and `weight` how heavy.

const COLORS := ["e2412f", "3a7fd0", "ffb958", "4fb286", "fff6e0", "e8744f", "ff9dbb", "8fd0cf"]
const KNOCK := 0.8

var _course: Course
var _mugs: Array[RigidBody3D] = []
var _homes: Array[Transform3D] = []
var _touched := false


func setup(piece: Piece) -> void:
	_course = piece.course
	var radius := piece.number("radius", 1.4)
	var high := piece.number("high", 2.7)
	var rows: Array = piece.data.get("rows", [3, 2, 1])
	for row in rows.size():
		for i in int(rows[row]):
			var mug := RigidBody3D.new()
			mug.add_to_group("loose")
			mug.collision_layer = Build.LOOSE
			mug.collision_mask = Build.SOLID | Build.LOOSE
			mug.mass = piece.number("weight", 3.0)
			mug.angular_damp = 1.2
			mug.physics_material_override = PhysicsMaterial.new()
			mug.physics_material_override.friction = 0.7
			mug.position = Vector3((i - (int(rows[row]) - 1) / 2.0) * (radius * 2.0 + 0.1), high / 2.0 + row * (high + 0.01) + 0.01, 0)
			mug.rotation.y = i * 2.1 + row * 1.3
			var shape := CylinderShape3D.new()
			shape.radius = radius
			shape.height = high
			Build.collision(mug, shape)
			var color := Color(COLORS[_mugs.size() % COLORS.size()])
			Build.mesh(mug, Build.cylinder_mesh(radius, high), Vector3.ZERO, Build.material(color))
			Build.mesh(mug, Build.box_mesh(Vector3(0.9, high * 0.6, 0.35)), Vector3(radius + 0.3, 0, 0), Build.material(color))
			mug.sleeping = true
			add_child(mug)
			_mugs.append(mug)
			_homes.append(mug.transform)


## They stand still until something hits one properly, so that they can't creep over.
func _physics_process(_delta: float) -> void:
	if _touched:
		return
	for i in _mugs.size():
		if _mugs[i].linear_velocity.length() > KNOCK or _mugs[i].transform.origin.distance_to(_homes[i].origin) > 0.25:
			_touched = true
			return
	for i in _mugs.size():
		if not _mugs[i].sleeping:
			_mugs[i].transform = _homes[i]
			_mugs[i].linear_velocity = Vector3.ZERO
			_mugs[i].angular_velocity = Vector3.ZERO
