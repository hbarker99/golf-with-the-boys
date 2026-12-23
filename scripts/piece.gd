class_name Piece
extends Node3D
## One part of a course, built from its line in the course file.
## courses/README.md lists every type and what it understands.

const LIGHT := "b7bcc0"

var id := ""
var data := {}
var course: Course


static func make(from: Dictionary, on: Course) -> Piece:
	var piece := Piece.new()
	piece.id = from.id
	piece.data = from
	piece.course = on
	piece.position = to_vector(from.get("at"), Vector3.ZERO)
	piece.rotation_degrees = to_vector(from.get("turn"), Vector3.ZERO)
	return piece


static func to_vector(from: Variant, fallback: Vector3) -> Vector3:
	if from is Array and from.size() == 3:
		return Vector3(from[0], from[1], from[2])
	return fallback


## Which piece a body, area or mesh belongs to, if any.
static func owner_of(node: Variant) -> Piece:
	while node is Node:
		if node is Piece:
			return node
		node = node.get_parent()
	return null


func number(key: String, fallback: float) -> float:
	return float(data.get(key, fallback))


func size(fallback: Vector3) -> Vector3:
	return to_vector(data.get("size"), fallback)


func color(fallback: String) -> Color:
	return Color.from_string(str(data.get("color", fallback)), Color.MAGENTA)


func locked() -> bool:
	return data.get("locked", false)


## The space this takes up, seen from the piece itself.
func bounds() -> AABB:
	var total := AABB()
	var first := true
	for node: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		if node is Light3D or not node.is_visible_in_tree():
			continue
		var box := (global_transform.affine_inverse() * node.global_transform) * node.get_aabb()
		total = box if first else total.merge(box)
		first = false
	return AABB(-Vector3.ONE * 0.5, Vector3.ONE) if first else total


func build() -> void:
	match str(data.get("type")):
		"box":
			Build.box(self, Vector3.ZERO, size(Vector3.ONE * 2), color(LIGHT))
		"ramp":
			var ramp := size(Vector3(5, 2, 7))
			Build.ramp(self, Vector3.ZERO, ramp.x, ramp.z, ramp.y, color(LIGHT))
		"cylinder":
			_cylinder()
		"disc":
			Build.mesh(self, Build.cylinder_mesh(number("radius", 1.0), 0.02), Vector3.ZERO, Build.material(color("f4f4f0")))
		"marker":
			_marker()
		"label":
			Build.label(self, Vector3.ZERO, str(data.get("text", "?")), int(number("font", 96)))
		"light":
			_light()
		"surface":
			var sheet := size(Vector3(10, 0, 10))
			var look: Color = Surfaces.TYPES[data.get("surface", "ice")].color
			Build.mesh(self, Build.box_mesh(Vector3(sheet.x, 0.02, sheet.z)), Vector3.ZERO, Build.grid_material(look))
		"crate", "barrel":
			_crate()
		"bumper":
			_bumper()
		"thruster":
			_thruster()
		"cannon":
			var cannon := Contraptions.Cannon.new()
			cannon.fired.connect(func(at: Vector3) -> void: course.cannon_fired.emit(at))
			add_child(cannon)
		"shuttle":
			_shuttle()
		"blinker":
			_blinker()
		"gravity_pad":
			_gravity_pad()
		"green":
			_green()
		"script":
			_script()
		_:
			course.problem.emit("%s has a type I don't know: %s" % [id, data.get("type")])
	if data.has("surface"):
		if Surfaces.TYPES.has(data.surface):
			_surface()
		else:
			course.problem.emit("%s has a surface I don't know: %s" % [id, data.surface])


func _surface() -> void:
	var patch := size(Vector3(10, 0, 10))
	var middle := Vector3.ZERO
	if data.type == "ramp":
		middle = Vector3(0, patch.y / 2.0, -patch.z / 2.0)
	Surfaces.add_zone(id, data.surface, global_transform.translated_local(middle), patch)


func _cylinder() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = number("radius", 1.0)
	shape.height = number("height", 2.0)
	Build.collision(body, shape)
	Build.mesh(body, Build.cylinder_mesh(shape.radius, shape.height), Vector3.ZERO, Build.grid_material(color(LIGHT)))


func _marker() -> void:
	var width := number("width", 10.0)
	var font := number("font", 64.0)
	Build.mesh(self, Build.box_mesh(Vector3(width, 0.02, 0.12 * width / 10.0)), Vector3.ZERO, Build.material(color("e9ecec")))
	Build.label(self, Vector3(-width / 2.0 - 0.5, font * 0.0085, 0), str(data.get("text", "")), int(font))


func _light() -> void:
	var lamp := OmniLight3D.new()
	lamp.omni_range = number("range", 15.0)
	lamp.light_energy = number("energy", 1.0)
	lamp.light_color = color("ffffff")
	add_child(lamp)


func _crate() -> void:
	var crate := Crate.new()
	crate.explosive = data.type == "barrel"
	crate.broke.connect(func(where: Vector3, big: bool) -> void: course.boom.emit(where, big))
	add_child(crate)


func _bumper() -> void:
	var bumper := Contraptions.Bumper.new()
	bumper.add_to_group("bumpers")
	add_child(bumper)
	var shape := CylinderShape3D.new()
	shape.radius = number("radius", 0.8)
	shape.height = number("height", 1.2)
	Build.collision(bumper, shape)
	bumper.visual = Build.mesh(bumper, Build.cylinder_mesh(shape.radius, shape.height), Vector3.ZERO, Build.material(color("ee6fa8"), 0.25))


func _thruster() -> void:
	var reach := size(Vector3(4, 4, 4))
	var fan := Contraptions.Thruster.new()
	fan.push = to_vector(data.get("push"), Vector3(0, 30, 0))
	fan.collision_mask = Build.LOOSE
	add_child(fan)
	Build.collision(fan, Build.box_shape(reach))
	Build.mesh(fan, Build.box_mesh(reach), Vector3.ZERO, Build.material(Color(color("59d9f2"), 0.13)))
	var way := fan.push.normalized()
	fan.travel = absf(reach.dot(way.abs()))
	for i in 4:
		var arrow := Build.mesh(fan, Build.cylinder_mesh(0.45, 0.7, 0.0), Vector3.ZERO, Build.material(Color("49c9de"), 0.4))
		arrow.quaternion = Quaternion(Vector3.UP, way) if way.y > -0.99 else Quaternion(Vector3.RIGHT, PI)
		fan.arrows.append(arrow)


func _shuttle() -> void:
	var shuttle := Contraptions.Shuttle.new()
	shuttle.to = to_vector(data.get("travel"), Vector3(0, 0, -10))
	shuttle.period = maxf(1.0, number("period", 14.0))
	shuttle.add_to_group("shuttles")
	add_child(shuttle)
	var deck := size(Vector3(6, 0.4, 6))
	Build.collision(shuttle, Build.box_shape(deck))
	Build.mesh(shuttle, Build.box_mesh(deck), Vector3.ZERO, Build.material(color("6fa3d6")))


func _blinker() -> void:
	var step := Contraptions.Blinker.new()
	step.offset = number("offset", 0.0)
	add_child(step)
	var deck := size(Vector3(4.5, 0.4, 4.5))
	step.shape = Build.collision(step, Build.box_shape(deck))
	step.visual = Build.mesh(step, Build.box_mesh(deck), Vector3.ZERO, Build.material(color("a98be0")))


func _gravity_pad() -> void:
	var pad := Contraptions.GravityPad.new()
	pad.collision_mask = Build.LOOSE
	add_child(pad)
	var shape := CylinderShape3D.new()
	shape.radius = number("radius", 2.0)
	shape.height = 0.5
	Build.collision(pad, shape, Vector3(0, 0.25, 0))
	Build.mesh(pad, Build.cylinder_mesh(shape.radius, 0.06), Vector3(0, 0.03, 0), Build.material(color("a98be0"), 0.5))
	Build.mesh(pad, Build.cylinder_mesh(0.7, 0.9, 0.0), Vector3(0, 1.2, 0), Build.material(Color(0.66, 0.55, 0.88, 0.5)))


## A raised slab with a hole cut in it. `at` is the middle of its underside.
func _green() -> void:
	var slab_size := size(Vector3(18, 1.2, 16))
	var where: Array = data.get("cup", [0, 0])
	var cup_at := Vector3(where[0], slab_size.y, where[1])
	var shape := CSGCombiner3D.new()
	shape.use_collision = true
	add_child(shape)
	var slab := CSGBox3D.new()
	slab.size = slab_size
	slab.position.y = slab_size.y / 2.0
	slab.material = Build.grid_material(color("9dbb9a"))
	shape.add_child(slab)
	var cup := CSGCylinder3D.new()
	cup.operation = CSGShape3D.OPERATION_SUBTRACTION
	cup.radius = 0.7
	cup.height = 1.1
	cup.sides = 24
	cup.position = cup_at + Vector3(0, -0.5, 0)
	cup.material = Build.material(Color("2b2f36"))
	shape.add_child(cup)
	Build.mesh(self, Build.cylinder_mesh(0.05, 4.0), cup_at + Vector3(0, 0.9, 0), Build.material(Color("f4f4f0")))
	Build.mesh(self, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), cup_at + Vector3(0.7, 2.5, 0), Build.material(Color("e0503f"), 0.3))
	var sensor := CylinderShape3D.new()
	sensor.radius = 0.6
	sensor.height = 0.3
	var area := Build.area(self, cup_at + Vector3(0, -0.95, 0), sensor)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Ball:
			course.ball_holed.emit(body))


## A one-off gadget whose code sits next to the course file, so that new ideas
## can appear in the game without rebuilding it. The script gets setup(piece).
func _script() -> void:
	var made := course.gadget(str(data.get("file", "")))
	if made == null or not made.can_instantiate():
		course.problem.emit("The code for %s doesn't work yet" % id)
		return
	var gadget: Variant = made.new()
	if not gadget is Node:
		course.problem.emit("The code for %s has to be a node" % id)
		return
	if gadget.has_method("setup"):
		gadget.setup(self)
	add_child(gadget)
