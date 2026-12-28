extends Node3D
## Carries everyone from the volcano climb into the dragon's lair: the gold at the back of
## the cave stirs, a claw comes out of it, takes the balls and drags them inside. He
## collects shiny things.
##
## `to` is the course it goes to. `above` and `tee` are places in that course: the
## picture opens at `above`, looking at `tee`, and the game glides down from there. The
## claw comes out of the cave's wall, `back` metres behind the middle of the green. It
## needs a piece called `green`.

signal arrived

const STIR := 1.0
const OUT := 1.9
const POISE := 2.6
const GRAB := 3.15
const SHUT := 3.55
const PULL := 4.0
const DARK := 4.95
const EYES := 5.35
const OVER := 7.6

const GREEN := Color("2c8a62")
const BONE := Color("eadfc6")
const GOLD := Color("ffc23a")
const BIG := 1.15

var to := ""

var _course: Course
var _kit: RefCounted
var _bones: RefCounted
var _above := Vector3.ZERO
var _tee := Vector3.ZERO
var _back := 9.4
var _aboard: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _camera: Camera3D
var _time := 0.0
var _hole := Vector3.ZERO
var _green := Transform3D.IDENTITY
var _hand: Node3D
## The first and second joint of every finger, thumb last.
var _fingers: Array[Array] = []
var _coins: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _mine: Label3D
var _whooshes := [OUT, GRAB, PULL]


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("ride_kit.gd").new()
	_bones = _course.gadget("bones.gd").new()
	to = str(piece.data.get("to", ""))
	_above = Piece.to_vector(piece.data.get("above"), Vector3(0, 20, 0))
	_tee = Piece.to_vector(piece.data.get("tee"), Vector3.ZERO)
	_back = piece.number("back", 9.4)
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
	_green = green.global_transform
	_hole = _kit.cup(green)
	_balls = _kit.balls(self, _aboard)
	_build_hand()
	for i in 46:
		_coins.append(_bones.mesh(self, _bones.coin(0.4, 0.11), Transform3D(), GOLD if i % 3 else Color("e08a20"), "metal"))
		_coins[i].visible = false
	for i in 2:
		_eyes.append(_bones.ball(self, Vector3.ZERO, 0.5, Color("ffb020"), "glow", Vector3(1.0, 0.42, 0.2)))
		_eyes[i].visible = false
		_eyes[i].material_override = _over_the_dark(Color("ffb020"))
		_eyes[i].set_meta("ps1", "keep")
	_mine = Build.label(self, Vector3.ZERO, "mine.", 60)
	_mine.no_depth_test = true
	_mine.render_priority = 120
	_mine.outline_render_priority = 119
	_mine.visible = false
	set_process(true)
	_process(0.0)


## Shows through the veil.
func _over_the_dark(color: Color) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.albedo_color = color
	made.no_depth_test = true
	made.disable_fog = true
	made.render_priority = 110
	return made


## It points along -z, with its palm down.
func _build_hand() -> void:
	_hand = Node3D.new()
	_hand.scale = Vector3.ONE * BIG
	add_child(_hand)
	_bones.ball(_hand, Vector3(0, 0.2, 0.3), 2.0, GREEN, "scales", Vector3(1.15, 0.62, 1.1))
	_bones.rod(_hand, Vector3(0, 0.3, 1.0), Vector3(0, 1.4, 6.0), 1.25, GREEN, "scales", 1.7)
	_bones.rod(_hand, Vector3(0, 1.4, 6.0), Vector3(0, 1.8, 16.0), 1.7, GREEN, "scales", 2.2)
	for i in 4:
		_bones.rod(_hand, Vector3(0, 1.5 + 0.25 * i, 2.4 + 1.5 * i), Vector3(0, 2.9 + 0.25 * i, 3.2 + 1.5 * i), 0.42, Color("b02838"), "plain", 0.03)
	for k in 5:
		var thumb := k == 4
		var root := Node3D.new()
		root.position = Vector3(1.9, -0.1, 0.7) if thumb else Vector3(-1.65 + 1.1 * k, 0.1, -1.5 - 0.35 * sin((k + 0.5) / 4.0 * PI))
		root.rotation.y = -1.15 if thumb else 0.24 - 0.16 * k
		_hand.add_child(root)
		var first := Node3D.new()
		root.add_child(first)
		var long := 1.9 if thumb else 2.3
		_bones.ball(first, Vector3.ZERO, 0.72, GREEN, "scales")
		_bones.rod(first, Vector3.ZERO, Vector3(0, 0, -long), 0.62, GREEN, "scales", 0.52)
		var second := Node3D.new()
		second.position = Vector3(0, 0, -long)
		first.add_child(second)
		_bones.ball(second, Vector3.ZERO, 0.58, GREEN, "scales")
		_bones.rod(second, Vector3.ZERO, Vector3(0, 0, -1.6), 0.52, GREEN, "scales", 0.4)
		_bones.rod(second, Vector3(0, 0, -1.45), Vector3(0, -0.45, -3.0), 0.36, BONE, "bone", 0.02)
		_fingers.append([first, second])


## `curl` is 0 with its fingers spread wide and 1 with its fist shut.
func _curl(curl: float) -> void:
	for k in _fingers.size():
		var late := clampf(curl * 1.25 - 0.06 * k, 0.0, 1.0)
		_fingers[k][0].rotation.x = lerpf(0.32, -1.05, late)
		_fingers[k][1].rotation.x = lerpf(-0.35, -1.45, late)


## A place on the green, from its middle, level with the grass.
func _at(x: float, up: float, z: float) -> Vector3:
	return _green * Vector3(x, up, z) + Vector3.UP * (_hole.y - _green.origin.y)


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera):
		return
	while not _whooshes.is_empty() and _time > _whooshes[0]:
		_whooshes.pop_front()
		_course.whoosh.emit(_hole)
	_reach()
	_spill()
	_film()
	if _time >= OVER:
		set_process(false)
		_camera.fov = 65.0
		_camera.look_at_from_position(_above, _tee)
		arrived.emit()


func _reach() -> void:
	var cup := _green.affine_inverse() * _hole
	var inside := _at(cup.x * 0.3, 3.6, -_back - 6.5)
	var poised := _at(cup.x, 4.0, cup.z - 1.2)
	var down := _at(cup.x, 1.45, cup.z - 0.9)
	var at := inside.lerp(poised, smoothstep(OUT, POISE, _time)).lerp(down, pow(clampf((_time - GRAB) / 0.2, 0.0, 1.0), 2.0))
	# A tug first, and then it goes in a hurry.
	var pull := 0.12 * smoothstep(PULL - 0.25, PULL - 0.05, _time) + 0.88 * pow(clampf((_time - PULL) / (DARK - PULL), 0.0, 1.0), 2.0)
	at = at.lerp(inside + Vector3.DOWN * 1.6, pull)
	if _time > POISE and _time < GRAB:
		at += Vector3.UP * 0.25 * sin((_time - POISE) * 9.0)
	var tip := lerpf(0.35, -0.12, smoothstep(OUT, POISE, _time)) * (1.0 - smoothstep(GRAB, GRAB + 0.2, _time))
	_hand.global_transform = Transform3D(_green.basis.orthonormalized() * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, tip) * Basis.from_scale(Vector3.ONE * BIG), at)
	_hand.visible = _time > OUT - 0.4
	_curl(lerpf(0.5, 0.0, smoothstep(OUT, POISE, _time)) + smoothstep(GRAB + 0.08, SHUT, _time))
	_kit.hop_out(_balls, _hole, _time, 1.0)
	var shut := smoothstep(GRAB + 0.1, SHUT, _time)
	if shut > 0.0:
		for i in _balls.size():
			var turn := TAU * i / _balls.size()
			var held := _hand.global_transform * Vector3(cos(turn) * 0.75, -1.35, -1.9 + sin(turn) * 0.75)
			_balls[i].global_position = _balls[i].global_position.lerp(held, shut)


## The gold it comes out of. First a trickle, and then everywhere.
func _spill() -> void:
	for i in _coins.size():
		var begun := STIR + 0.9 * i / 14.0 if i < 14 else OUT + 0.12 + 0.01 * (i % 9)
		var gone := _time - begun
		_coins[i].visible = gone > 0.0 and _time < DARK
		if gone <= 0.0:
			continue
		var from := _at(-6.0 + 12.0 * fposmod(i * 0.618, 1.0), 1.5 + 3.8 * fposmod(i * 0.37, 1.0), -_back + 0.9)
		var speed := Vector3(sin(i * 3.1) * 2.5, 1.5, 2.0 + 1.5 * absf(sin(i * 1.3)))
		if i >= 14:
			from = _at(-2.4 + 4.8 * fposmod(i * 0.618, 1.0), 2.4 + 2.6 * fposmod(i * 0.37, 1.0), -_back + 0.6)
			speed = Vector3(sin(i * 3.1) * 7.0, 4.0 + 4.0 * absf(sin(i * 2.3)), 4.0 + 7.0 * absf(sin(i * 1.3)))
		var floor_at := _hole.y + 0.06
		var up := from.y + speed.y * gone - 12.0 * gone * gone
		var landed := (speed.y + sqrt(speed.y * speed.y + 48.0 * (from.y - floor_at))) / 24.0
		var slid := minf(gone, landed) + 0.12 * smoothstep(landed, landed + 0.4, gone)
		var at := from + _green.basis.orthonormalized() * Vector3(speed.x, 0, speed.z) * slid
		at.y = maxf(up, floor_at)
		var spin := minf(gone, landed)
		var flat := gone >= landed
		_coins[i].global_transform = Transform3D(Basis(Vector3.UP, i * 1.0) if flat else Basis.from_euler(Vector3(spin * 9.0, i, spin * 5.0)), at)


func _film() -> void:
	var cup := _green.affine_inverse() * _hole
	var from := _at(7.2, 4.0, cup.z + 7.0).lerp(_at(6.8, 3.0, cup.z + 4.4), smoothstep(0.0, GRAB, _time))
	var look := _hole + Vector3.UP * 1.5 + _green.basis.z.normalized() * 1.1
	look = look.lerp(_at(0, 3.2, -_back + 1.5), smoothstep(STIR, STIR + 0.4, _time) * (1.0 - smoothstep(POISE - 0.5, POISE - 0.1, _time)))
	var chase := pow(clampf((_time - PULL - 0.15) / (DARK - PULL - 0.15), 0.0, 1.0), 2.0)
	from = from.lerp(_at(cup.x * 0.5, 2.6, -_back + 2.2), chase)
	look = look.lerp(_at(cup.x * 0.3, 2.6, -_back - 4.0), smoothstep(PULL, PULL + 0.4, _time))
	var shake := 0.07 * smoothstep(STIR, OUT, _time) * (1.0 - smoothstep(OUT + 0.3, OUT + 0.6, _time)) \
		+ 0.3 * smoothstep(0.25, 0.0, absf(_time - OUT - 0.1)) + 0.4 * smoothstep(0.25, 0.0, absf(_time - GRAB - 0.22))
	_camera.fov = 65.0
	_camera.look_at_from_position(from + _kit.shake(_time, shake), look)
	_kit.veil(self, _camera, Color("060309"), smoothstep(DARK - 0.35, DARK - 0.05, _time))
	# Two eyes in the dark. They open, look at what he has got, and shut again.
	var open := smoothstep(EYES, EYES + 0.25, _time) * (1.0 - smoothstep(OVER - 0.45, OVER - 0.2, _time))
	open *= 1.0 - smoothstep(0.09, 0.0, absf(_time - EYES - 0.75))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		_eyes[i].visible = _time > EYES and open > 0.03
		_eyes[i].global_transform = _camera.global_transform * Transform3D(Basis(Vector3.BACK, -0.28 * side) * Basis.from_scale(Vector3(1.0, 0.42 * open, 0.2)), Vector3(1.05 * side, 0.35, -6.0))
	_mine.visible = _time > EYES + 1.0 and _time < OVER - 0.3
	_mine.global_transform = _camera.global_transform * Transform3D(Basis(), Vector3(0, -1.0, -6.0))
