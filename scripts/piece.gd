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
	if data.has("chance") and not course.happens(id, number("chance", 1.0)):
		return
	match str(data.get("type")):
		"box":
			if data.get("scenery", false):
				Build.mesh(self, Build.box_mesh(size(Vector3.ONE * 2)), Vector3.ZERO, _look())
			else:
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
			cannon.course = course
			cannon.power = number("power", 1.0)
			add_child(cannon)
		"shuttle":
			_shuttle()
		"blinker":
			_blinker()
		"gravity_pad":
			_gravity_pad()
		"green":
			_green()
		"ground":
			_ground()
		"sphere":
			_sphere()
		"planet":
			_planet()
		"rib":
			_rib()
		"mushroom":
			_mushroom()
		"lava":
			_lava()
		"axe":
			_axe()
		"dragon":
			_dragon()
		"drawbridge":
			_drawbridge()
		"lever":
			_lever()
		"whirlwind":
			_whirlwind()
		"portal":
			_portal()
		"geyser":
			_geyser()
		"volcano":
			_volcano()
		"falling":
			_falling()
		"sheep":
			var sheep := Hazards.Sheep.new()
			sheep.weight = number("weight", 0.0)
			add_child(sheep)
		"crystal":
			_crate()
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
	var radius := number("radius", 1.0)
	var height := number("height", 2.0)
	var top := number("top", radius)
	var tube := Build.cylinder_mesh(radius, height, top)
	if data.get("scenery", false):
		Build.mesh(self, tube, Vector3.ZERO, _look())
		return
	var body := StaticBody3D.new()
	add_child(body)
	if top == radius:
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		Build.collision(body, shape)
	else:
		Build.collision(body, Build.cone_shape(radius, height, top))
	Build.mesh(body, tube, Vector3.ZERO, Build.grid_material(color(LIGHT)))


## Plain paint for things too far away to need a grid.
func _look() -> Material:
	return Build.material(color(LIGHT), number("glow", 0.0))


func _sphere() -> void:
	var ball := Build.sphere_mesh(number("radius", 1.0), int(number("detail", 14)))
	if not data.get("scenery", false):
		var body := StaticBody3D.new()
		add_child(body)
		var shape := SphereShape3D.new()
		shape.radius = ball.radius
		Build.collision(body, shape)
	Build.mesh(self, ball, Vector3.ZERO, _look())


func _planet() -> void:
	var planet := Planet.new()
	planet.radius = number("radius", 8.0)
	planet.pull = number("pull", 12.0)
	planet.grab = number("grab", 0.0)
	planet.air = number("air", 0.0)
	planet.sway = to_vector(data.get("sway"), Vector3.ZERO)
	planet.degrees = number("degrees", 0.0)
	planet.period = maxf(0.1, number("period", 20.0))
	planet.spin = to_vector(data.get("spin"), Vector3.ZERO)
	planet.course = course
	planet.keep_time()
	add_child(planet)
	planet.shape_up(color(LIGHT), to_vector(data.get("cup"), Vector3.ZERO))


## A curved bone, to look at. It bends over the way it is turned.
func _rib() -> void:
	var radius := number("radius", 20.0)
	var thick := number("thick", 1.5)
	var sweep := deg_to_rad(number("sweep", 150.0))
	var parts := 10
	for i in parts:
		var angle := sweep * (i + 0.5) / parts
		var middle := Vector3(radius - cos(angle) * radius, sin(angle) * radius, 0)
		var part := Build.mesh(self, Build.cylinder_mesh(
			thick * (1.0 - 0.6 * i / parts), radius * sweep / parts * 1.12, thick * (1.0 - 0.6 * (i + 1) / parts)), middle, _look())
		part.rotation.z = -angle


func _ground() -> void:
	var file := course.ground(str(data.get("file", "")))
	if file.is_empty() or not Ground.build(self, file):
		course.problem.emit("The ground file for %s doesn't work" % id)


## A flat sheet of lava, `at` its surface. Whatever the ground pokes through is dry.
func _lava() -> void:
	var lava := Hazards.Lava.new()
	lava.course = course
	lava.deep = number("deep", 6.0)
	add_child(lava)
	if data.has("radius"):
		lava.radius = number("radius", 4.0)
		var round := CylinderShape3D.new()
		round.radius = lava.radius
		round.height = lava.deep
		Build.collision(lava, round, Vector3.DOWN * lava.deep / 2.0)
		Build.mesh(lava, Build.cylinder_mesh(lava.radius, 0.02), Vector3.ZERO, Hazards.Lava.look())
	else:
		lava.sheet = size(Vector3(10, 0, 10))
		Build.collision(lava, Build.box_shape(Vector3(lava.sheet.x, lava.deep, lava.sheet.z)), Vector3.DOWN * lava.deep / 2.0)
		var flat := PlaneMesh.new()
		flat.size = Vector2(lava.sheet.x, lava.sheet.z)
		Build.mesh(lava, flat, Vector3.ZERO, Hazards.Lava.look())


func _bump_with(shape: Shape3D, look: Mesh, paint: Color) -> Contraptions.Bumper:
	var bumper := Contraptions.Bumper.new()
	bumper.add_to_group("bumpers")
	add_child(bumper)
	Build.collision(bumper, shape)
	bumper.visual = Build.mesh(bumper, look, Vector3.ZERO, Build.material(paint, 0.25))
	return bumper


## A round bumper, so that it kicks sideways as well as up. `at` is the middle of the ball.
func _mushroom() -> void:
	var shape := SphereShape3D.new()
	shape.radius = number("radius", 2.0)
	var bumper := _bump_with(shape, Build.sphere_mesh(shape.radius), color("e0304a"))
	var spots := Build.material(Color("fff4e4"))
	for i in 9:
		var way := Vector3.UP.rotated(Vector3.RIGHT, 0.0 if i == 0 else (0.7 if i < 4 else 1.25))
		way = way.rotated(Vector3.UP, i * 2.1)
		Build.mesh(bumper.visual, Build.sphere_mesh(shape.radius * 0.2, 8), way * shape.radius * 0.86, spots)


## `at` is the pivot. Swings from side to side.
func _axe() -> void:
	var axe := Hazards.Axe.new()
	axe.swing = number("swing", 28.0)
	axe.period = maxf(0.5, number("period", 3.6))
	axe.course = course
	axe.keep_time()
	add_child(axe)
	var length := number("length", 20.0)
	var width := number("width", 10.0)
	# The edge follows the swing, so it stays just as far off the ground all the way.
	var outline := PackedVector2Array()
	var spread := width / 2.0 / length
	for i in 9:
		var angle := lerpf(-spread, spread, i / 8.0)
		outline.append(Vector2(sin(angle), -cos(angle)) * length)
	outline.append(Vector2(width * 0.2, -length + 6.0))
	outline.append(Vector2(-width * 0.2, -length + 6.0))
	var blade := Build.slab(outline, 0.8)
	Build.collision(axe, blade.shape)
	Build.mesh(axe, blade.mesh, Vector3.ZERO, Build.material(color("c9d0de"), 0.1))
	var rod := length - 5.0
	Build.collision(axe, Build.box_shape(Vector3(0.7, rod, 0.7)), Vector3.DOWN * rod / 2.0)
	Build.mesh(axe, Build.box_mesh(Vector3(0.7, rod, 0.7)), Vector3.DOWN * rod / 2.0, Build.material(Color("8f7a60")))


## `at` is the mouth, and `turn` points the fire.
func _dragon() -> void:
	var reach := number("reach", 30.0)
	var wide := number("wide", 4.0)
	var dragon := Hazards.Dragon.new()
	dragon.course = course
	dragon.every = maxf(3.5, number("every", 5.5))
	dragon.push = number("push", 42.0)
	var skin := Build.material(color("4e9a86"))
	dragon.head = Node3D.new()
	dragon.add_child(dragon.head)
	Build.mesh(dragon.head, Build.box_mesh(Vector3(3.4, 2.4, 3.4)), Vector3(0, 0.6, 3.6), skin)
	Build.mesh(dragon.head, Build.box_mesh(Vector3(2.4, 0.9, 3.2)), Vector3(0, 0.9, 0.6), skin)
	var jaw := Build.mesh(dragon.head, Build.box_mesh(Vector3(2.1, 0.5, 3.0)), Vector3(0, -0.8, 0.8), skin)
	jaw.rotation_degrees.x = -18.0
	for side: float in [-1.0, 1.0]:
		Build.mesh(dragon.head, Build.sphere_mesh(0.5, 8), Vector3(side * 1.5, 1.7, 2.6), Build.material(Color("ffe23a"), 1.0))
		var horn := Build.mesh(dragon.head, Build.cylinder_mesh(0.5, 3.0, 0.0), Vector3(side * 1.1, 2.6, 5.0), Build.material(Color("f0e0c0")))
		horn.rotation_degrees.x = 50.0
	dragon.spark = Build.mesh(dragon.head, Build.sphere_mesh(0.9, 8), Vector3(0, 0, -0.6), Build.material(Color("ffb13a"), 1.0))
	dragon.flames = Node3D.new()
	dragon.head.add_child(dragon.flames)
	for i in 10:
		var along := i / 9.0
		for layer: Array in [[1.0, Color(1.0, 0.31, 0.05, 0.4)], [0.6, Color(1.0, 0.75, 0.2, 0.6)]]:
			Build.mesh(dragon.flames, Build.sphere_mesh(lerpf(0.7, wide, along) * float(layer[0]), 7),
				Vector3(sin(i * 5.0) * 0.4, cos(i * 3.0) * 0.4, -along * reach), Build.material(layer[1]))
	dragon.fire = Area3D.new()
	dragon.fire.collision_mask = Build.LOOSE
	dragon.head.add_child(dragon.fire)
	var cone := Build.collision(dragon.fire, Build.cone_shape(0.8, reach, wide), Vector3(0, 0, -reach / 2.0))
	cone.rotation_degrees.x = -90.0
	add_child(dragon)


## `at` is the hinge. When it is down it reaches along its own +z.
func _drawbridge() -> void:
	var deck := size(Vector3(10, 0.9, 16))
	var bridge := Hazards.Drawbridge.new()
	bridge.angle = number("angle", 35.0)
	bridge.down_for = number("down", 0.0)
	bridge.up_for = number("up", 0.0)
	add_child(bridge)
	var middle := Vector3(0, 0, deck.z / 2.0)
	Build.collision(bridge, Build.box_shape(deck), middle)
	Build.mesh(bridge, Build.box_mesh(deck), middle, Build.grid_material(color("9a6a42")))


func _lever() -> void:
	var lever := Hazards.Lever.new()
	lever.course = course
	lever.target = str(data.get("target", ""))
	Build.collision(lever, Build.box_shape(Vector3(2.6, 3.0, 1.6)), Vector3(0, 1.5, 0))
	Build.box(self, Vector3(0, 0.15, 0), Vector3(2.4, 0.3, 1.2), Color("6d747c"))
	lever.stick = Node3D.new()
	lever.add_child(lever.stick)
	Build.mesh(lever.stick, Build.box_mesh(Vector3(0.25, 2.6, 0.25)), Vector3(0, 1.3, 0), Build.material(Color("8f7a60")))
	Build.mesh(lever.stick, Build.sphere_mesh(0.45, 10), Vector3(0, 2.7, 0), Build.material(Color("e0304a"), 0.4))
	add_child(lever)


## `at` is the ground in its middle, and `target` is where it tries to throw you.
func _whirlwind() -> void:
	var wind := Hazards.Whirlwind.new()
	wind.course = course
	wind.height = number("height", 25.0)
	wind.collision_mask = Build.LOOSE
	wind.wobble = number("wobble", 22.0)
	var radius := number("radius", 4.6)
	add_child(wind)
	wind.target = to_vector(data.get("target"), global_position + Vector3.FORWARD * 20.0)
	Build.collision(wind, Build.cone_shape(radius, wind.height + 4.0, radius + 5.0), Vector3.UP * (wind.height + 4.0) / 2.0)
	wind.swirl = Node3D.new()
	wind.add_child(wind.swirl)
	var look := Build.material(Color(0.75, 0.9, 1.0, 0.35))
	for i in 60:
		var up := i / 60.0
		var out := Vector3(1.5 + up * radius * 1.3, 0, 0).rotated(Vector3.UP, i * 0.62)
		var puff := Build.mesh(wind.swirl, Build.box_mesh(Vector3(0.5, 0.35, 2.4 + up * 2.0)), out + Vector3.UP * up * wind.height, look)
		puff.rotation.y = i * 0.62


func _portal() -> void:
	var portal := Hazards.Portal.new()
	portal.course = course
	portal.to = str(data.get("to", ""))
	var radius := number("radius", 2.0)
	Build.collision(portal, Build.box_shape(Vector3(radius * 1.8, radius * 2.0, 0.8)), Vector3.UP * radius)
	var ring := TorusMesh.new()
	ring.inner_radius = radius
	ring.outer_radius = radius + 0.45
	var frame := Build.mesh(portal, ring, Vector3.UP * radius, Build.material(color("6fe8ff"), 0.8))
	frame.rotation_degrees.x = 90.0
	var glow := Build.mesh(portal, Build.cylinder_mesh(radius, 0.1), Vector3.UP * radius, Build.material(Color(color("6fe8ff"), 0.35)))
	glow.rotation_degrees.x = 90.0
	add_child(portal)


func _geyser() -> void:
	var geyser := Hazards.Geyser.new()
	geyser.course = course
	geyser.force = number("force", 60.0)
	var radius := number("radius", 5.0)
	var height := number("height", 16.0)
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	Build.collision(geyser, shape, Vector3.UP * height / 2.0)
	geyser.bubbles = Node3D.new()
	geyser.add_child(geyser.bubbles)
	for i in 7:
		Build.mesh(geyser.bubbles, Build.sphere_mesh(0.5 + 0.12 * i, 8), Vector3(radius * 0.1 * i, 0, 0).rotated(Vector3.UP, i * 2.4), Hazards.Lava.look())
	geyser.plume = Node3D.new()
	geyser.add_child(geyser.plume)
	Build.mesh(geyser.plume, Build.cylinder_mesh(radius * 0.35, height, radius * 0.75), Vector3.UP * height / 2.0, Build.material(Color(1.0, 0.45, 0.08, 0.75)))
	add_child(geyser)


func _volcano() -> void:
	var volcano := Hazards.Volcano.new()
	volcano.course = course
	var over: Array = data.get("over", [-10, -10, 20, 20])
	volcano.over = Rect2(over[0], over[1], over[2], over[3])
	if not course.calm:
		add_child(volcano)


## Something long that comes down some time into the game, and stays there.
func _falling() -> void:
	var falling := Hazards.Falling.new()
	falling.course = course
	var wait: Array = data.get("wait", [30, 120])
	falling.wait = course.dice.randf_range(wait[0], wait[1])
	var bar := size(Vector3(3, 1, 20))
	Build.collision(falling, Build.box_shape(bar))
	Build.mesh(falling, Build.box_mesh(bar), Vector3.ZERO, Build.grid_material(color("e8dcc6")))
	add_child(falling)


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
	crate.crystal = data.type == "crystal"
	crate.tint = color("6fe8ff")
	crate.weight = number("weight", 0.0)
	crate.broke.connect(func(where: Vector3, big: bool) -> void: course.boom.emit(where, big))
	add_child(crate)


func _bumper() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = number("radius", 0.8)
	shape.height = number("height", 1.2)
	_bump_with(shape, Build.cylinder_mesh(shape.radius, shape.height), color("ee6fa8"))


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
	shuttle.course = course
	shuttle.keep_time()
	add_child(shuttle)
	var deck := size(Vector3(6, 0.4, 6))
	Build.collision(shuttle, Build.box_shape(deck))
	Build.mesh(shuttle, Build.box_mesh(deck), Vector3.ZERO, Build.material(color("6fa3d6")))


func _blinker() -> void:
	var step := Contraptions.Blinker.new()
	step.offset = number("offset", 0.0)
	step.period = maxf(2.0, number("period", 5.0))
	step.gone = number("gone", 1.8)
	step.course = course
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
