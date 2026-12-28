extends Node3D
## Carries everyone from the castle's hole down into the dungeon under it: the
## balls hop back out of the cup, the green opens under them and down they go.
## It uses what graveyard.gd has made, so it needs that.
##
## `to` is the course it goes to. `above` is a place in that course over the
## opening in its roof, and the game glides down from there to its `tee`.

signal arrived

const OPEN := 1.9
const FALL := 2.65
const SHAFT := 3.35
const DARK := 6.7
const OVER := 7.2

## The shaft is far up in the sky, where nothing else is in the picture.
const DEEP := 150.0
const WIDE := 5.0
const SHAFT_AT := Vector3(-36, 520, -161)
const STONE := Color("7d7594")

var to := ""

var _course: Course
var _above := Vector3.ZERO
var _tee := Vector3.ZERO
var _aboard: Array[Color] = []
var _balls: Array[MeshInstance3D] = []
var _rest: Array[Vector3] = []
var _camera: Camera3D
var _time := 0.0
var _art: Node
var _hole := Vector3.ZERO
var _doors: Array[Node3D] = []
var _pole: Array[Node3D] = []
var _opened := false
var _flames: Array[Node3D] = []
var _night: MeshInstance3D


func setup(piece: Piece) -> void:
	_course = piece.course
	to = str(piece.data.get("to", ""))
	var above: Array = piece.data.get("above", [0, 20, 0])
	var tee: Array = piece.data.get("tee", [0, 0, 0])
	_above = Vector3(above[0], above[1], above[2])
	_tee = Vector3(tee[0], tee[1], tee[2])
	add_to_group("ride")
	set_process(false)


func board(color: Color, _from: Vector3) -> void:
	_aboard.append(color)


func leave(camera: Camera3D) -> void:
	_camera = camera
	_time = 0.0
	if not _get_ready():
		arrived.emit()
		return
	set_process(true)
	_process(0.0)


## False if something it needs is missing from the course.
func _get_ready() -> bool:
	var dressing: Piece = _course.pieces.get("graveyard")
	var green: Piece = _course.pieces.get("green")
	if dressing == null or green == null or dressing.get_child_count() == 0:
		return false
	_art = dressing.get_child(0)
	var cup: Array = green.data.get("cup", [0, 0])
	_hole = green.position + Vector3(cup[0], green.size(Vector3.ONE).y, cup[1])
	for each in green.get_children():
		if each is MeshInstance3D and Vector2(each.position.x - cup[0], each.position.z - cup[1]).length() < 2.0:
			_pole.append(each)
	for i in _aboard.size():
		var ball := MeshInstance3D.new()
		ball.mesh = Build.sphere_mesh(0.3, 12)
		ball.material_override = Build.material(_aboard[i], 0.2)
		ball.set_meta("ps1", "keep")
		ball.visible = false
		add_child(ball)
		_balls.append(ball)
		_rest.append(_hole + Vector3(1.25, 0.3, 0).rotated(Vector3.UP, TAU * i / _aboard.size() + 0.7))
	var beam: Piece = _course.pieces.get("flag-beam")
	if beam:
		beam.hide()
	_night = MeshInstance3D.new()
	_night.mesh = Build.sphere_mesh(1.0, 12)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.cull_mode = BaseMaterial3D.CULL_DISABLED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.disable_fog = true
	dark.no_depth_test = true
	dark.render_priority = 100
	dark.albedo_color = Color(0.02, 0.01, 0.04, 0.0)
	_night.material_override = dark
	_night.set_meta("ps1", "keep")
	_night.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_night)
	_build_shaft()
	return true


func _mesh(parent: Node, shape: Mesh, at: Vector3, color: Color, kind: String) -> MeshInstance3D:
	return _art.call("_mesh", parent, shape, at, color, kind)


## Four walls with torches, and a few who came down here before.
func _build_shaft() -> void:
	var half := WIDE / 2.0
	for turn in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
		var size := Vector3(1, DEEP + 40.0, WIDE + 2.0) if turn % 2 == 0 else Vector3(WIDE + 2.0, DEEP + 40.0, 1)
		_mesh(self, Build.box_mesh(size), SHAFT_AT + out * (half + 0.5) + Vector3.DOWN * (DEEP / 2.0 + 20.0), STONE, "stone")
	var bottom := _mesh(self, Build.box_mesh(Vector3(WIDE, 1, WIDE)), SHAFT_AT + Vector3.DOWN * (DEEP + 35.0), Color.BLACK, "plain")
	bottom.set_meta("ps1", "keep")
	for i in 11:
		var turn := Basis(Vector3.UP, i * PI / 2.0 + (PI if i % 3 == 0 else 0.0))
		var at := SHAFT_AT + Vector3.DOWN * (6.0 + i * 14.0) - turn.z * half
		var stick := _mesh(self, Build.box_mesh(Vector3(0.22, 0.8, 0.22)), at + turn.z * 0.35, Color("8f7a60"), "wood")
		stick.basis = turn * Basis(Vector3.RIGHT, 0.4)
		var flame := _mesh(self, Build.cylinder_mesh(0.26, 0.9, 0.0), at + turn.z * 0.5 + Vector3.UP * 0.8, Color("ff8a2a"), "glow")
		_flames.append(flame)
		var light := OmniLight3D.new()
		light.light_color = Color("ff9a4a")
		light.light_energy = 2.6
		light.omni_range = 11.0
		light.position = at + turn.z * 1.0 + Vector3.UP * 0.8
		add_child(light)
	# Skulls on ledges, watching you go by.
	for i in 6:
		var turn := Basis(Vector3.UP, i * PI / 2.0 + 0.8 * (i % 2))
		turn = Basis(Vector3.UP, roundf(turn.get_euler().y / (PI / 2.0)) * PI / 2.0)
		var at := SHAFT_AT + Vector3.DOWN * (24.0 + i * 21.0) - turn.z * half
		_mesh(self, Build.box_mesh(Vector3(2.0, 0.3, 1.0)), at + turn.z * 0.5, STONE, "stone").basis = turn
		var skull: MeshInstance3D = _art.call("_model", self, "graveyard-road-skull.glb", "painted")
		if skull:
			# They look up at whoever is coming.
			skull.transform = Transform3D(turn * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.7) * Basis.from_scale(Vector3.ONE * 0.5), at + turn.z * 0.6 + Vector3.UP * 0.65)


## Cuts a square out of the green and hangs two doors in it.
func _open_green() -> void:
	_opened = true
	_course.whoosh.emit(_hole)
	var green: Piece = _course.pieces["green"]
	for each in green.get_children():
		if each is CSGCombiner3D:
			var cut := CSGBox3D.new()
			cut.operation = CSGShape3D.OPERATION_SUBTRACTION
			cut.size = Vector3(4, 6, 4)
			cut.position = _hole - green.position
			each.add_child(cut)
	for side: float in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = _hole + Vector3(side * 2.0, 0, 0)
		add_child(hinge)
		_mesh(hinge, Build.box_mesh(Vector3(1.98, 0.12, 3.96)), Vector3(-side, -0.06, 0), green.color("6fc25a"), "mown")
		_mesh(hinge, Build.box_mesh(Vector3(1.98, 0.3, 3.96)), Vector3(-side, -0.28, 0), Color("8f7a60"), "wood")
		_doors.append(hinge)
	# The top of the shaft, with nothing to see at the bottom of it.
	for turn in 4:
		var out := Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 2.0)
		var size := Vector3(0.4, 11, 4.8) if turn % 2 == 0 else Vector3(4.8, 11, 0.4)
		_mesh(self, Build.box_mesh(size), _hole + out * 2.2 + Vector3.DOWN * 5.6, STONE, "stone")
	var black := Build.mesh(self, Build.box_mesh(Vector3(4.4, 0.1, 4.4)), _hole + Vector3.DOWN * 8.0, Build.material(Color.BLACK))
	var pitch := StandardMaterial3D.new()
	pitch.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pitch.albedo_color = Color(0.02, 0.01, 0.04)
	black.material_override = pitch
	black.set_meta("ps1", "keep")


func _process(delta: float) -> void:
	_time += delta
	if not is_instance_valid(_camera):
		return
	if _time >= OPEN and not _opened:
		_open_green()
	for i in _flames.size():
		_flames[i].scale.y = 1.0 + 0.3 * sin(floor(_time * 10.0) * 2.1 + i * 1.3)
	var swing := clampf((_time - OPEN) / 0.45, 0.0, 1.0)
	for i in _doors.size():
		var rattle := 0.12 * sin((_time - OPEN) * 22.0) * maxf(0.0, 1.0 - (_time - OPEN - 0.45)) if swing >= 1.0 else 0.0
		_doors[i].rotation.z = (-1.0 if i == 1 else 1.0) * -(swing * swing * 1.5 + rattle)
	if _time < SHAFT:
		_by_the_hole()
	else:
		_down_the_shaft()
	_night.global_position = _camera.global_position
	var dark: StandardMaterial3D = _night.material_override
	# A blink of black hides the jump into the shaft, and the end of it.
	dark.albedo_color.a = maxf(smoothstep(0.22, 0.05, absf(_time - SHAFT)), smoothstep(DARK - 0.3, OVER - 0.15, _time))
	_night.visible = dark.albedo_color.a > 0.0
	if _time >= OVER:
		set_process(false)
		_camera.look_at_from_position(_above, _tee, Vector3.FORWARD)
		_night.global_position = _above
		arrived.emit()


func _by_the_hole() -> void:
	for i in _balls.size():
		var start := 0.35 + i * 0.13
		var hop := clampf((_time - start) / 0.5, 0.0, 1.0)
		_balls[i].visible = _time >= start
		var at := (_hole + Vector3.DOWN * 0.3).lerp(_rest[i], hop) + Vector3.UP * sin(hop * PI) * 1.6
		# They hang there for a moment after the floor has gone.
		var fallen := maxf(0.0, _time - FALL - i * 0.03)
		_balls[i].global_position = at + Vector3.DOWN * 17.0 * fallen * fallen
		if _time > OPEN + 0.35 and fallen == 0.0:
			_balls[i].global_position.x += 0.05 * sin(_time * 70.0 + i)
	for each in _pole:
		if _opened:
			var fallen := maxf(0.0, _time - OPEN - 0.15)
			each.position.y -= 34.0 * fallen * get_process_delta_time()
			each.rotation.z += 1.2 * get_process_delta_time() * minf(1.0, fallen * 4.0)
	var lean := smoothstep(OPEN, FALL + 0.3, _time)
	var tip := smoothstep(FALL + 0.1, SHAFT, _time)
	var from := _hole + Vector3(4.4, 3.4, 5.6).lerp(Vector3(1.6, 5.6, 2.4), lean).lerp(Vector3(0.3, 2.0, 0.6), tip * tip)
	from += Vector3(sin(_time * 61.0), sin(_time * 53.0), sin(_time * 47.0)) * 0.12 * smoothstep(0.35, 0.0, absf(_time - OPEN - 0.3))
	_camera.fov = 65.0
	_camera.look_at_from_position(from, _hole + Vector3.UP * 0.4 * (1.0 - lean) + Vector3.DOWN * 3.0 * tip)


func _down_the_shaft() -> void:
	var gone := _time - SHAFT
	var depth := 14.0 * gone + 5.0 * gone * gone
	var middle := SHAFT_AT + Vector3.DOWN * (depth + 8.0)
	for i in _balls.size():
		var turn := TAU * i / _balls.size() + gone * 1.6
		_balls[i].visible = true
		_balls[i].global_position = middle + Vector3(cos(turn) * 1.1, sin(gone * 3.0 + i * 1.9) * 0.7, sin(turn) * 1.1)
	# Falling after them, turning slowly, and looking up at the walls a little.
	var spin := gone * 0.55
	var from := middle + Vector3(cos(spin) * 0.8, 4.6, sin(spin) * 0.8)
	_camera.fov = lerpf(70.0, 88.0, smoothstep(0.0, 3.0, gone))
	_camera.look_at_from_position(from, middle + Vector3.DOWN * 3.0, Vector3(cos(spin), 0, sin(spin)))
