extends Node3D
## Carries everyone down into the volcano: the green cracks right round, thinks about it
## for a moment, and then drops with everybody still on it. It takes the flag along, and
## the eternal putter as well if he is standing on it.
##
## `to` is the course it goes to. `above` and `tee` are places in that course: the
## picture comes out of the heat at `above`, looking at `tee`, and the game glides down
## from there. It needs a piece called `green`.

signal arrived

const CRACK := 1.3
const SLIP := 2.7
const FALL := 3.6
const THROAT := 4.75
const HEAT := 7.7
const OVER := 8.3

const WIDE := 5.4
const SIDES := 9
## The throat is far up in the sky, where nothing else is in the picture.
const THROAT_AT := Vector3(0, 700, 0)
const DEEP := 230.0
const ROCK := Color("78708c")
const HOT := Color("ff8a2a")

var to := ""

var _course: Course
var _kit: RefCounted
var _bones: RefCounted
var _above := Vector3.ZERO
var _tee := Vector3.ZERO
var _aboard: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _camera: Camera3D
var _time := 0.0
var _hole := Vector3.ZERO
var _slab: Node3D
var _slab_from := Transform3D.IDENTITY
## What goes down with the slab: each a node and where it started.
var _along: Array[Array] = []
var _cracks: Array[MeshInstance3D] = []
var _stones: Array[MeshInstance3D] = []
var _glow: OmniLight3D
## Lights the slab from above, or it would only be a dark shape.
var _lamp: OmniLight3D
var _cut := false
var _falling := false


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("ride_kit.gd").new()
	_bones = _course.gadget("bones.gd").new()
	to = str(piece.data.get("to", ""))
	_above = Piece.to_vector(piece.data.get("above"), Vector3(0, 20, 0))
	_tee = Piece.to_vector(piece.data.get("tee"), Vector3.ZERO)
	add_to_group("ride")
	set_process(false)


func board(color: Color, _from: Vector3) -> void:
	_aboard.append(color)


func leave(camera: Camera3D) -> void:
	_camera = camera
	_time = 0.0
	var green: Piece = _course.pieces.get("green")
	if green == null:
		arrived.emit()
		return
	_kit.start(_course)
	_hole = _kit.cup(green)
	_balls = _kit.balls(self, _aboard)
	_build_slab(green)
	_build_cracks()
	_build_throat()
	set_process(true)
	_process(0.0)


func _cylinder(bottom: float, top: float, tall: float) -> CylinderMesh:
	var made := Build.cylinder_mesh(bottom, tall, top)
	made.radial_segments = SIDES
	return made


func _build_slab(green: Piece) -> void:
	_slab = Node3D.new()
	add_child(_slab)
	_slab.global_position = _hole
	_slab_from = _slab.global_transform
	_slab.visible = false
	_bones.mesh(_slab, _cylinder(WIDE - 0.1, WIDE - 0.04, 0.5), Transform3D(Basis(), Vector3.DOWN * 0.24), green.color("6fae5a"), "mown")
	_bones.mesh(_slab, _cylinder(WIDE - 0.7, WIDE - 0.12, 1.3), Transform3D(Basis(), Vector3.DOWN * 1.14), Color("7d7594"), "stone")
	_bones.mesh(_slab, _cylinder(1.6, WIDE - 1.1, 2.4), Transform3D(Basis(), Vector3.DOWN * 2.9), Color("5d4152"), "rock")
	_bones.mesh(_slab, Build.cylinder_mesh(0.7, 0.02), Transform3D(Basis(), Vector3.UP * 0.025), Color("17131c"), "plain")
	for each: Node3D in _kit.flag(green):
		_along.append([each, each.global_transform])


## Orange light coming up through the grass, all the way round and in towards the hole.
func _build_cracks() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var rim: Array[Vector3] = []
	for i in SIDES + 1:
		rim.append(Vector3(sin(i * TAU / SIDES), 0, cos(i * TAU / SIDES)) * WIDE)
	for i in SIDES:
		var last := rim[i]
		for k in 3:
			var next := rim[i].lerp(rim[i + 1], (k + 1) / 3.0)
			if k < 2:
				next += next.normalized() * dice.randf_range(-0.25, 0.1)
			_cracks.append(_crack(last, next, 0.16))
			last = next
	for i in SIDES:
		var last := rim[i]
		for k in 2:
			var next := (rim[i] * (0.8 - 0.22 * k)).rotated(Vector3.UP, dice.randf_range(-0.14, 0.14))
			_cracks.append(_crack(last, next, 0.1 - 0.04 * k))
			last = next


func _crack(a: Vector3, b: Vector3, thick: float) -> MeshInstance3D:
	var made: MeshInstance3D = _bones.box(self, Vector3.ZERO, Vector3(thick, 0.03, a.distance_to(b) + thick * 0.5), HOT, "glow")
	made.global_transform = Transform3D(Basis.looking_at(b - a, Vector3.UP), _hole + (a + b) / 2.0 + Vector3.UP * 0.02)
	made.visible = false
	return made


## The way down: columns of rock, and lava at the bottom of it.
func _build_throat() -> void:
	var basalt: RefCounted = _course.gadget("basalt.gd").new()
	basalt.dice.seed = 8
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for i in 26:
		var turn := TAU * i / 26.0
		var out := Vector3(cos(turn), 0, sin(turn))
		var down := 20.0
		while down > -DEEP:
			var long := dice.randf_range(9.0, 26.0)
			var far := out * dice.randf_range(12.0, 14.6)
			basalt.column(int((20.0 - down) / 40.0), THROAT_AT + far + Vector3.UP * (down - long - 1.0), THROAT_AT + far + Vector3.UP * down, 1.9)
			down -= long
	basalt.finish(self, _bones, ROCK)
	for i in 7:
		# Lava leaking down between the columns.
		var turn := i * 2.4
		var at := THROAT_AT + Vector3(cos(turn), 0, sin(turn)) * 11.8 + Vector3.DOWN * (20.0 + i * 28.0)
		_bones.mesh(self, Build.cylinder_mesh(0.7, 26.0), Transform3D(Basis(), at), HOT, "streaks")
	_bones.mesh(self, Build.cylinder_mesh(16.0, 0.2), Transform3D(Basis(), THROAT_AT + Vector3.DOWN * (DEEP - 4.0)), Color("ff7a1c"), "glow")
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff9040")
	_glow.omni_range = 34.0
	add_child(_glow)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("ffc8a0")
	_lamp.omni_range = 26.0
	add_child(_lamp)
	_lamp.visible = false
	for i in 16:
		_stones.append(_bones.ball(self, Vector3.ZERO, 0.35 + 0.05 * (i % 7), Color("5d4152"), "rock", Vector3(1, 0.8, 1.2)))
		_stones[i].visible = false


## A piece goes missing from the green, and the slab takes its place.
func _cut_out() -> void:
	_cut = true
	_course.boom.emit(_hole, false)
	var green: Piece = _course.pieces["green"]
	for each in green.get_children():
		if each is CSGCombiner3D:
			var cut := CSGCylinder3D.new()
			cut.operation = CSGShape3D.OPERATION_SUBTRACTION
			cut.radius = WIDE
			cut.height = 8.0
			cut.sides = SIDES
			cut.material = Build.material(Color("5d4152"))
			each.add_child(cut)
			# Its first corner points along x, and the slab's along z.
			cut.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2.0), _hole)
	_bones.mesh(self, _cylinder(WIDE + 0.15, WIDE + 0.15, 0.1), Transform3D(Basis(), to_local(_hole + Vector3.DOWN * 26.0)), Color("ff7a1c"), "glow")
	var tube := _cylinder(WIDE + 0.1, WIDE + 0.1, 25.0)
	tube.cap_top = false
	tube.cap_bottom = false
	_bones.mesh(self, tube, Transform3D(Basis(), to_local(_hole + Vector3.DOWN * 13.6)), Color("5d4152"), "rock")
	_slab.visible = true
	for piece: Piece in _course.pieces.values():
		if piece.data.get("file") == "eternal_putter.gd" and piece.get_child_count() and _on_slab(piece.get_child(0)):
			# He comes too. He hasn't noticed yet.
			piece.process_mode = Node.PROCESS_MODE_DISABLED
			_along.append([piece, piece.global_transform])


func _on_slab(putter: Node) -> bool:
	for each in putter.get_children():
		if each is AnimatableBody3D and (each.global_position - _hole).slide(Vector3.UP).length() > WIDE - 0.3:
			return false
	return true


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera):
		return
	if _time >= SLIP and not _cut:
		_cut_out()
	if _time >= FALL and not _falling:
		_falling = true
		_course.whoosh.emit(_hole)
	for i in _cracks.size():
		_cracks[i].visible = _time >= CRACK + 1.1 * i / _cracks.size() and _time < SLIP + 0.1
	if _time < THROAT:
		_on_the_green()
	else:
		_down_the_throat()
	var move := _slab.global_transform * _slab_from.affine_inverse()
	for each in _along:
		if is_instance_valid(each[0]):
			(each[0] as Node3D).global_transform = move * (each[1] as Transform3D)
	var dark := smoothstep(0.25, 0.05, absf(_time - THROAT))
	var heat := smoothstep(HEAT - 0.5, OVER - 0.1, _time)
	_kit.veil(self, _camera, Color("ffb060") if heat > 0.0 else Color("1a0c14"), maxf(dark, heat))
	if _time >= OVER:
		set_process(false)
		_camera.fov = 65.0
		_camera.look_at_from_position(_above, _tee)
		arrived.emit()


func _on_the_green() -> void:
	if _time < SLIP:
		_kit.hop_out(_balls, _hole, _time)
	# It slips a bit, stops, and hangs there for just long enough to look at each other.
	var slip := smoothstep(0.0, 0.16, _time - SLIP)
	var gone := maxf(0.0, _time - FALL)
	var tilt := 0.07 * slip * (1.0 + 0.25 * sin((_time - SLIP) * 30.0) * maxf(0.0, 1.0 - (_time - SLIP) * 2.5))
	_slab.global_transform = Transform3D(Basis(Vector3(0.8, 0, 0.6).normalized(), tilt + gone * 0.12), _hole + Vector3.DOWN * (0.55 * slip + 15.0 * gone * gone))
	if _time >= SLIP:
		_ride_along(0.0)
	var shake := 0.1 * smoothstep(CRACK, SLIP, _time) * (1.0 - slip) + 0.3 * smoothstep(0.3, 0.0, absf(_time - SLIP - 0.1))
	var over := smoothstep(FALL - 0.1, THROAT, _time)
	var from := _hole + Vector3(-7.2, 5.0, -5.4).lerp(Vector3(-0.8, 8.0, -1.4), smoothstep(SLIP + 0.2, FALL + 0.3, _time)) + Vector3.DOWN * 9.0 * over * over
	_camera.fov = 65.0
	_camera.look_at_from_position(from + _kit.shake(_time, shake), _hole + Vector3.DOWN * (0.5 + 8.0 * over), Vector3.UP if over < 0.01 else Vector3(0.55, 1, 0.7))


## The balls float a little way off the grass while it falls.
func _ride_along(lift: float) -> void:
	for i in _balls.size():
		var rest: Vector3 = _kit.place(i, _balls.size(), _hole) - _hole
		_balls[i].visible = true
		_balls[i].global_position = _slab.global_transform * (rest + Vector3.UP * lift * (1.0 + 0.7 * sin(_time * 3.1 + i * 1.9)))


func _down_the_throat() -> void:
	var gone := _time - THROAT
	var middle := THROAT_AT + Vector3.DOWN * (16.0 * gone + 8.0 * gone * gone)
	var rock := Basis(Vector3(sin(gone * 1.1), 0, cos(gone * 0.8)).normalized(), 0.2 * sin(gone * 2.6)) * Basis(Vector3.UP, gone * 0.7)
	_slab.global_transform = Transform3D(rock, middle)
	_ride_along(0.45)
	_glow.global_position = middle + Vector3.DOWN * 9.0
	_lamp.visible = true
	_lamp.global_position = middle + Vector3(3, 9, 3)
	_lamp.light_energy = 5.0
	_glow.light_energy = lerpf(3.0, 12.0, smoothstep(0.0, 3.0, gone))
	for i in _stones.size():
		var turn := i * 2.4
		_stones[i].visible = true
		_stones[i].global_position = middle + Vector3(cos(turn) * (6.3 + i % 3), -4.0 + 3.0 * sin(i * 1.7) + 1.5 * sin(gone * 1.3 + i), sin(turn) * (6.3 + i % 3))
		_stones[i].rotation = Vector3(gone * (1.0 + i % 3), gone * 1.4, i)
	var spin := 2.2 + gone * 0.4
	_camera.fov = lerpf(66.0, 84.0, smoothstep(0.0, 3.0, gone))
	_camera.look_at_from_position(middle + Vector3(cos(spin) * 9.6, 6.6 - 0.7 * gone, sin(spin) * 9.6) + _kit.shake(_time, 0.05), middle + Vector3.UP * 0.9)
