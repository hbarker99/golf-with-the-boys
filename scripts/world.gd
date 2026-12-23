class_name World
extends Node3D
## Lays out the sandbox. Everything is plain shapes, so numbers are easy to change.

signal ball_holed(ball: Ball)
signal boom(at: Vector3, explosive: bool)
signal cannon_fired(at: Vector3)

## The floor, seen from above. Long enough for a full wedge to land and roll out.
const AREA := Rect2(-60, -270, 160, 330)
const RANGE_X := 80.0
const TEE := Vector3(0, 0.3, 45)
const CUP := Vector3(0, 1.2, -46)

const GREY := Color("8d9490")
const LIGHT := Color("b7bcc0")
const DARK := Color("6d747c")
const BLUE := Color("6fa3d6")
const PURPLE := Color("a98be0")

## Places you can jump straight to: name, ball position, direction to face (degrees).
const SPOTS := [
	["Tee", Vector3(0, 0.3, 45), 0.0],
	["Surfaces", Vector3(-38, 0.3, 50), 0.0],
	["Ramps", Vector3(34, 0.3, 50), 0.0],
	["Bank walls", Vector3(16, 0.3, 17), 0.0],
	["Crates", Vector3(0, 0.3, 14), 0.0],
	["Bumpers", Vector3(-14, 0.3, 17), 0.0],
	["Cannon", Vector3(-18, 0.3, -12), 0.0],
	["Moving platform", Vector3(42, 3.3, -10), 0.0],
	["Vanishing steps", Vector3(24, 2.4, -12), 0.0],
	["Gravity flip", Vector3(-42, 0.3, -22), 0.0],
	["Green", Vector3(0, 0.3, -26), 0.0],
	["Long range", Vector3(RANGE_X, 0.3, 50), 0.0],
]


func _ready() -> void:
	Surfaces.zones.clear()
	Crate.clear_pieces()
	_ground()
	_surfaces()
	_ramps()
	_bank_walls()
	_crates()
	_bumpers()
	_thrusters()
	_cannon()
	_moving_platform()
	_vanishing_steps()
	_gravity_room()
	_green()


func _ground() -> void:
	var middle := AREA.get_center()
	var size := AREA.size
	Build.box(self, Vector3(middle.x, -1, middle.y), Vector3(size.x, 2, size.y), GREY)
	for side in [-1, 1]:
		Build.box(self, Vector3(middle.x + side * (size.x / 2 - 0.25), 0.5, middle.y), Vector3(0.5, 1, size.y), DARK)
		Build.box(self, Vector3(middle.x, 0.5, middle.y + side * (size.y / 2 - 0.25)), Vector3(size.x - 1, 1, 0.5), DARK)
	Build.mesh(self, Build.cylinder_mesh(1.2, 0.02), Vector3(TEE.x, 0.01, TEE.z), Build.material(Color("f4f4f0")))
	for metres in range(10, 80, 10):
		var z := TEE.z - metres
		Build.label(self, Vector3(-5.5, 0.6, z), "%d m" % metres, 64)
		Build.mesh(self, Build.box_mesh(Vector3(10, 0.02, 0.12)), Vector3(0, 0.01, z), Build.material(Color("e9ecec")))

	# A clear lane down the side for hitting it as far as it goes.
	for metres in range(20, 320, 20):
		var z := 50.0 - metres
		Build.label(self, Vector3(RANGE_X - 8, 1.2, z), "%d m" % metres, 160)
		Build.mesh(self, Build.box_mesh(Vector3(14, 0.02, 0.2)), Vector3(RANGE_X, 0.01, z), Build.material(Color("e9ecec")))


func _surfaces() -> void:
	var z := 36.0
	for type in ["ice", "rubber", "sand", "stone"]:
		var rect := Rect2(-49, z - 7, 22, 14)
		Surfaces.add_zone(type, rect)
		var middle := rect.get_center()
		Build.mesh(self, Build.box_mesh(Vector3(22, 0.02, 14)), Vector3(middle.x, 0.012, middle.y),
			Build.grid_material(Surfaces.TYPES[type].color))
		Build.label(self, Vector3(-50, 1.6, middle.y), type.capitalize())
		z -= 15.0


func _ramps() -> void:
	Build.label(self, Vector3(34, 4.5, 34), "Ramps")
	Build.ramp(self, Vector3(27, 0, 38), 5, 8, 1.6, LIGHT)
	Build.ramp(self, Vector3(34, 0, 38), 5, 7, 3.0, LIGHT)
	Build.ramp(self, Vector3(42, 0, 38), 5, 5, 3.6, LIGHT)
	# Somewhere to land, across a gap.
	Build.box(self, Vector3(34, 1.0, 20), Vector3(20, 2, 7), LIGHT)


func _bank_walls() -> void:
	Build.label(self, Vector3(16, 3, 4), "Bank walls")
	Build.box(self, Vector3(12, 0.6, 9), Vector3(0.5, 1.2, 10), DARK)
	Build.box(self, Vector3(20, 0.6, 9), Vector3(0.5, 1.2, 10), DARK)
	Build.box(self, Vector3(14.5, 0.6, 9), Vector3(5, 1.2, 0.5), DARK, 45)
	Build.box(self, Vector3(18.5, 0.6, 5), Vector3(4, 1.2, 0.5), DARK, -45)


func _crates() -> void:
	Build.label(self, Vector3(0, 6.5, 2), "Smash these")
	var size := Crate.SIZE + 0.02
	for level in 4:
		for i in 4 - level:
			_crate(Vector3((i - (3 - level) / 2.0) * size, size * (level + 0.5), 2), false)
	for spot in [Vector3(-5, 0.62, 0), Vector3(-6.3, 0.62, 0), Vector3(-5.6, 1.86, 0), Vector3(5, 0.62, 0), Vector3(6.3, 0.62, 0)]:
		_crate(spot, false)
	_crate(Vector3(-4.6, 0.62, -1.6), true)
	_crate(Vector3(5.6, 1.86, 0), true)
	_crate(Vector3(7.0, 0.62, -1.7), true)


func _crate(at: Vector3, explosive: bool) -> void:
	var crate := Crate.new()
	crate.explosive = explosive
	crate.position = at
	crate.broke.connect(func(where: Vector3, big: bool) -> void: boom.emit(where, big))
	add_child(crate)


func _bumpers() -> void:
	Build.label(self, Vector3(-14, 3, 2), "Bumpers")
	for spot in [Vector2(-14, 9), Vector2(-17, 6), Vector2(-11, 6), Vector2(-14, 3.5), Vector2(-18, 1.5), Vector2(-10, 1.5)]:
		var bumper := Contraptions.Bumper.new()
		bumper.add_to_group("bumpers")
		bumper.position = Vector3(spot.x, 0.6, spot.y)
		add_child(bumper)
		var shape := CylinderShape3D.new()
		shape.radius = 0.8
		shape.height = 1.2
		Build.collision(bumper, shape)
		bumper.visual = Build.mesh(bumper, Build.cylinder_mesh(0.8, 1.2), Vector3.ZERO, Build.material(Color("ee6fa8"), 0.25))


func _thrusters() -> void:
	Build.label(self, Vector3(10, 8.5, 27), "Updraft")
	_thruster(Vector3(10, 3, 27), Vector3(3.5, 6, 3.5), Vector3(0, 34, 0))
	Build.label(self, Vector3(-14, 4.5, 32), "Thruster")
	_thruster(Vector3(-14, 1.5, 32), Vector3(4, 3, 10), Vector3(0, 0, -30))


func _thruster(at: Vector3, size: Vector3, push: Vector3) -> void:
	var fan := Contraptions.Thruster.new()
	fan.position = at
	fan.push = push
	fan.collision_mask = Build.LOOSE
	add_child(fan)
	Build.collision(fan, Build.box_shape(size))
	Build.mesh(fan, Build.box_mesh(size), Vector3.ZERO, Build.material(Color(0.35, 0.85, 0.95, 0.13)))
	fan.travel = absf(size.dot(push.normalized()))
	for i in 4:
		var arrow := Build.mesh(fan, Build.cylinder_mesh(0.45, 0.7, 0.0), Vector3.ZERO, Build.material(Color("49c9de"), 0.4))
		if absf(push.y) < 0.1:
			arrow.rotation_degrees.x = -90
		fan.arrows.append(arrow)


func _cannon() -> void:
	Build.label(self, Vector3(-18, 5.5, -22), "Cannon")
	var cannon := Contraptions.Cannon.new()
	cannon.position = Vector3(-18, 0, -22)
	cannon.facing = -38.0
	cannon.fired.connect(func(at: Vector3) -> void: cannon_fired.emit(at))
	add_child(cannon)


func _moving_platform() -> void:
	Build.label(self, Vector3(42, 7, -24), "Moving platform")
	Build.ramp(self, Vector3(42, 0, 6), 7, 12, 3, LIGHT)
	Build.box(self, Vector3(42, 1.5, -10), Vector3(7, 3, 8), LIGHT)
	Build.box(self, Vector3(42, 1.5, -40), Vector3(7, 3, 8), LIGHT)
	var shuttle := Contraptions.Shuttle.new()
	shuttle.from = Vector3(42, 2.8, -17.1)
	shuttle.to = Vector3(42, 2.8, -32.9)
	shuttle.position = shuttle.from
	shuttle.add_to_group("shuttles")
	add_child(shuttle)
	var size := Vector3(6, 0.4, 6)
	Build.collision(shuttle, Build.box_shape(size))
	Build.mesh(shuttle, Build.box_mesh(size), Vector3.ZERO, Build.material(BLUE))


func _vanishing_steps() -> void:
	Build.label(self, Vector3(24, 6, -24), "Vanishing steps")
	Build.box(self, Vector3(24, 1, -12), Vector3(6, 2, 6), LIGHT)
	Build.box(self, Vector3(24, 1, -39), Vector3(6, 2, 6), LIGHT)
	for i in 3:
		var step := Contraptions.Blinker.new()
		step.position = Vector3(24, 1.8, -18.5 - i * 7.0)
		step.offset = i * 1.6
		add_child(step)
		var size := Vector3(4.5, 0.4, 4.5)
		step.shape = Build.collision(step, Build.box_shape(size))
		step.visual = Build.mesh(step, Build.box_mesh(size), Vector3.ZERO, Build.material(PURPLE))


func _gravity_room() -> void:
	var middle := Vector3(-42, 0, -40)
	Build.label(self, middle + Vector3(0, 13, 0), "Gravity flip")
	# A ceiling with a rim, so the ball has something to land on upside down.
	Build.box(self, middle + Vector3(0, 10.5, 0), Vector3(26, 1, 28), LIGHT)
	for side in [-1, 1]:
		Build.box(self, middle + Vector3(side * 12.75, 9.5, 0), Vector3(0.5, 1, 28), DARK)
		Build.box(self, middle + Vector3(0, 9.5, side * 13.75), Vector3(25, 1, 0.5), DARK)
		for end in [-1, 1]:
			Build.box(self, middle + Vector3(side * 12, 4.5, end * 13), Vector3(1, 9, 1), DARK)
	Build.box(self, middle + Vector3(-4, 9.4, -2), Vector3(6, 1.2, 0.5), DARK, 30)
	Build.box(self, middle + Vector3(5, 9.4, 3), Vector3(5, 1.2, 0.5), DARK, -25)
	var lamp := OmniLight3D.new()
	lamp.position = middle + Vector3(0, 4.5, 0)
	lamp.omni_range = 20.0
	lamp.light_energy = 1.2
	add_child(lamp)
	_gravity_pad(middle + Vector3(0, 0, 6), 0.0)
	_gravity_pad(middle + Vector3(0, 10, -9), 180.0)


func _gravity_pad(at: Vector3, tilt: float) -> void:
	var pad := Contraptions.GravityPad.new()
	pad.position = at
	pad.collision_mask = Build.LOOSE
	pad.rotation_degrees.x = tilt
	add_child(pad)
	var shape := CylinderShape3D.new()
	shape.radius = 2.0
	shape.height = 0.5
	Build.collision(pad, shape, Vector3(0, 0.25, 0))
	Build.mesh(pad, Build.cylinder_mesh(2.0, 0.06), Vector3(0, 0.03, 0), Build.material(PURPLE, 0.5))
	Build.mesh(pad, Build.cylinder_mesh(0.7, 0.9, 0.0), Vector3(0, 1.2, 0), Build.material(Color(0.66, 0.55, 0.88, 0.5)))


func _green() -> void:
	Build.label(self, Vector3(0, 6.5, CUP.z), "Hole")
	Build.ramp(self, Vector3(0, 0, -30), 8, 8, 1.2, LIGHT)
	var shape := CSGCombiner3D.new()
	shape.use_collision = true
	shape.position = Vector3(CUP.x, 0, CUP.z)
	add_child(shape)
	var slab := CSGBox3D.new()
	slab.size = Vector3(18, 1.2, 16)
	slab.position.y = 0.6
	slab.material = Build.grid_material(Color("9dbb9a"))
	shape.add_child(slab)
	var cup := CSGCylinder3D.new()
	cup.operation = CSGShape3D.OPERATION_SUBTRACTION
	cup.radius = 0.7
	cup.height = 1.1
	cup.sides = 24
	cup.position.y = 0.7
	cup.material = Build.material(Color("2b2f36"))
	shape.add_child(cup)

	Build.mesh(self, Build.cylinder_mesh(0.05, 4.0), CUP + Vector3(0, 0.9, 0), Build.material(Color("f4f4f0")))
	Build.mesh(self, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), CUP + Vector3(0.7, 2.5, 0), Build.material(Color("e0503f"), 0.3))
	var sensor := CylinderShape3D.new()
	sensor.radius = 0.6
	sensor.height = 0.3
	var area := Build.area(self, CUP + Vector3(0, -0.95, 0), sensor)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body is Ball:
			ball_holed.emit(body))
