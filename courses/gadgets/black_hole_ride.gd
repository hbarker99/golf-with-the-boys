extends Node3D
## The end of the planets world. The camera follows everyone down the black hole, where all
## the holes so far go tumbling past, and then it spits the lot of them out again, to go
## round it like little moons. Put it in the middle of the black hole.

signal arrived

const DIVE := 2.6
const INSIDE := 4.2
const OUT := 4.6
## The dark is far below everything, where nothing else is in the picture.
const DARK_AT := Vector3(0, -700, 0)
const HOLE := 2.4

enum { WAITING, DIVES, TUMBLES, BURPS, DONE }

## Nowhere in particular, so this comes after the last hole.
var to := ""

var _course: Course
var _state := WAITING
var _time := 0.0
var _age := 0.0
var _balls: Array[Dictionary] = []
var _camera: Camera3D
var _first_view := Transform3D.IDENTITY
var _first_fov := 65.0
var _dark: Node3D
var _tumbling: Array[Node3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	add_to_group("ride")


func board(color: Color, from: Vector3) -> void:
	var ball := Node3D.new()
	Build.mesh(ball, Build.sphere_mesh(Ball.RADIUS, 20), Vector3.ZERO, Build.material(color))
	add_child(ball)
	ball.global_position = from
	_balls.append({"node": ball, "from": ball.position, "time": 0.0})


func leave(camera: Camera3D) -> void:
	_camera = camera
	_first_view = camera.global_transform
	_first_fov = camera.fov
	_build_dark()
	_go(DIVES)
	_course.whoosh.emit(global_position)


func _go(state: int) -> void:
	_state = state
	_time = 0.0


func _build_dark() -> void:
	_dark = Node3D.new()
	add_child(_dark)
	_dark.global_position = DARK_AT
	var night := SphereMesh.new()
	night.radius = 120.0
	night.height = 240.0
	night.flip_faces = true
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color("07040f")
	var shell := Build.mesh(_dark, night, Vector3.ZERO, black)
	shell.set_meta("clay_done", true)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tumbling.clear()
	for kind in ["garden", "cannon", "giant", "mine", "wheel", "ice"]:
		var holder := Node3D.new()
		_dark.add_child(holder)
		_tumbling.append(holder)
		match kind:
			"garden":
				_part(holder, Build.sphere_mesh(1.5, 28), "3f9a3a")
				_part(holder, _hoop(1.35, 1.75), "2c7a34")
				_part(holder, Build.cylinder_mesh(0.05, 1.2), "f4f4f0", Vector3(0, 1.9, 0))
				_part(holder, Build.box_mesh(Vector3(0.6, 0.4, 0.05)), "e0503f", Vector3(0.3, 2.3, 0))
			"cannon":
				_part(holder, Build.sphere_mesh(1.3, 28), "c75a94")
				_part(holder, Build.cylinder_mesh(0.4, 1.4), "d8503f", Vector3(0, 1.6, 0))
				_part(holder, Build.cylinder_mesh(0.42, 0.3), "e6dfd0", Vector3(0, 1.9, 0))
			"giant":
				_part(holder, Build.sphere_mesh(2.0, 32), "e8894a")
				var ring := _part(holder, _hoop(2.6, 3.6), "f0d8b8")
				ring.scale.y = 0.12
			"mine":
				for i in 5:
					_part(holder, Build.sphere_mesh(0.7 - 0.07 * i, 9), ["9a7f78", "7a5fb0"][i % 2], Vector3(sin(i * 2.2), cos(i * 1.4), sin(i * 1.1)) * 0.9)
			"wheel":
				_part(holder, _hoop(1.4, 1.9), "ee7f30")
				for i in 2:
					var spoke := _part(holder, Build.cylinder_mesh(0.09, 3.0), "c9ced6")
					spoke.rotation = Vector3(PI / 2.0, PI / 2.0 * i, 0)
			"ice":
				_part(holder, Build.sphere_mesh(1.1, 28), "4fc0b8")
				_part(holder, Build.sphere_mesh(0.45, 16), "f0ece4", Vector3(0, 1.4, 0))
				_part(holder, Build.sphere_mesh(0.32, 16), "f0ece4", Vector3(0, 2.05, 0))
	for i in 70:
		var speck := Build.mesh(_dark, Build.box_mesh(Vector3(0.12, 0.12, 5.0)), Vector3.ZERO, Build.material(Color(["f08030", "ffd9a0", "7a3fc0"][i % 3]), 0.9))
		speck.set_meta("speck", i)


func _hoop(least: float, most: float) -> TorusMesh:
	var made := TorusMesh.new()
	made.inner_radius = least
	made.outer_radius = most
	made.rings = 48
	return made


func _part(on: Node3D, shape: Mesh, color: String, at := Vector3.ZERO) -> MeshInstance3D:
	return Build.mesh(on, shape, at, Build.material(Color(color), 0.35))


func _process(delta: float) -> void:
	_age += delta
	_time += delta
	# Skipped, or over: it is ready to go again, for when someone plays by themselves.
	if _state != WAITING and (not is_instance_valid(_camera) or not _camera.current):
		_clear_up()
	match _state:
		WAITING:
			_go_under(delta)
		DIVES:
			_go_under(delta)
			_dive()
			if _time >= DIVE:
				_go(TUMBLES)
		TUMBLES:
			_tumble()
			if _time >= INSIDE:
				_dark.visible = false
				_go(BURPS)
				_course.cannon_fired.emit(global_position)
		BURPS, DONE:
			_burp()
			if _state == BURPS and _time >= OUT:
				_state = DONE
				arrived.emit()


func _clear_up() -> void:
	for each in _balls:
		each.node.queue_free()
	_balls.clear()
	if is_instance_valid(_dark):
		_dark.queue_free()
	_state = WAITING


## Balls that are in go round once more on the way down.
func _go_under(delta: float) -> void:
	for each in _balls:
		each.time += delta
		var share := clampf(each.time / 0.9, 0.0, 1.0)
		var from: Vector3 = each.from
		each.node.position = from.rotated(Vector3.UP, -4.0 * share * share) * (1.0 - share)
		each.node.visible = share < 1.0


## Round and round and down.
func _dive() -> void:
	var share := clampf(_time / DIVE, 0.0, 1.0)
	var from := _first_view.origin - global_position
	var round_way := atan2(from.x, from.z) - 3.6 * share * share
	var far := lerpf(Vector2(from.x, from.z).length(), HOLE * 0.9, 1.0 - pow(1.0 - share, 1.6))
	var high := lerpf(from.y, 1.0, smoothstep(0.0, 1.0, share))
	var eye := global_position + Vector3(sin(round_way) * far, high, cos(round_way) * far)
	var lean := Vector3.UP.rotated(Vector3(sin(round_way), 0, cos(round_way)), 0.7 * share)
	var view := Transform3D(Basis.IDENTITY, eye).looking_at(global_position, lean)
	_camera.global_transform = _first_view.interpolate_with(view, smoothstep(0.0, 0.35, share))
	_camera.fov = lerpf(_first_fov, 100.0, share * share)


func _tumble() -> void:
	_camera.global_transform = Transform3D(Basis(Vector3.BACK, 0.5 * _time), DARK_AT)
	_camera.fov = 75.0
	for i in _tumbling.size():
		var late := _time - 0.15 - 0.5 * i
		var node := _tumbling[i]
		# From far ahead to behind the camera.
		node.position = Vector3(cos(i * 2.4 + _time * 0.5), sin(i * 2.4 + _time * 0.5), 0) * 4.6 + Vector3.FORWARD * (60.0 - 38.0 * late)
		node.visible = late > 0.0
		node.rotation = Vector3(_time * 1.3 + i, _time * 1.7, i)
	for speck in _dark.get_children():
		if speck.has_meta("speck"):
			var i: int = speck.get_meta("speck")
			var angle := i * 2.4 + _time * 0.8
			speck.position = Vector3(cos(angle), sin(angle), 0) * (6.0 + i % 9) + Vector3.FORWARD * (90.0 - fposmod(i * 7.7 + _time * 75.0, 100.0))
	for i in _balls.size():
		var ball: Node3D = _balls[i].node
		ball.visible = true
		var angle := TAU * i / _balls.size() + _time * 2.2
		ball.global_position = DARK_AT + Vector3(cos(angle) * 0.55, sin(angle) * 0.55, -3.6 - 0.3 * sin(_time * 2.0 + i))


## Up out of the middle, and into orbit.
func _burp() -> void:
	for i in _balls.size():
		var share := smoothstep(0.0, 2.2, _time - 0.12 * i)
		var angle := _age * 0.9 + TAU * i / _balls.size()
		var far := 7.0 * share
		var high := 1.0 + 4.0 * share + 9.0 * sin(PI * share)
		_balls[i].node.visible = true
		_balls[i].node.scale = Vector3.ONE * lerpf(1.0, 3.0, share)
		_balls[i].node.position = Vector3(cos(angle) * far, high + 0.8 * sin(angle) * share, sin(angle) * far)
	if not is_instance_valid(_camera) or _state == DONE:
		return
	var back := 1.0 - pow(1.0 - clampf(_time / OUT, 0.0, 1.0), 2.5)
	var eye := global_position + Vector3(4.0 * back, lerpf(4.0, 17.0, back), lerpf(3.0, 27.0, back))
	_camera.global_transform = Transform3D(Basis.IDENTITY, eye).looking_at(global_position + Vector3.UP * lerpf(1.0, 4.0, back))
	_camera.fov = 65.0
