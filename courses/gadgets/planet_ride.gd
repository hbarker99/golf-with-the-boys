extends Node3D
## Takes everyone from one planets hole to the next. Something comes down to fetch the balls
## out of the cup, flies off into the stars, and comes out at the next hole, which is really
## there: its course is built in the background on the way, only to look at.
##
## `kind` is what comes: "rocket", "cannon", "comet", "crate" or "pod". `cup` is the top of
## the hole, `up` which way is up there and `ahead` which way it sets off. `away` is the way it
## flies through space, which is also how it comes in at the other end. `to` is the course
## it goes to, `tee` where the balls are put down there, and `tee_up` and `tee_ahead` the
## way up and the way on from it. All in the courses' own coordinates, so put it at 0, 0, 0,
## and last in the file.

signal arrived

const COME := 1.7
const HOP := 0.8
const BOARDING := 1.7
const FUSE := 0.8
const LEAVING := 2.8
const WARP := 1.5
const COMING_IN := 3.8
const LANDING := 1.7
## How far off it goes, and starts from at the other end.
const FAR := 130.0
const HOVER := 4.6
const ACROSS: Array[float] = [0.0, -1.0, 1.0, -2.0, 2.0]
## Where the game's own camera sits, so that the end of the ride runs into it.
const CAMERA_FAR := 8.0
const CAMERA_PITCH := 22.0
const CAMERA_VIEW := 65.0

enum { WAITING, COMES, BOARDS, LEAVES, WARPS, ARRIVES, LANDS, DONE }

var to := ""

var _course: Course
var _kind := "rocket"
var _cup := Vector3.ZERO
var _up := Vector3.UP
var _ahead := Vector3.FORWARD
var _away := Vector3.FORWARD
var _tee := Vector3.ZERO
var _tee_up := Vector3.UP
var _tee_ahead := Vector3.FORWARD
var _state := WAITING
var _time := 0.0
var _age := 0.0
var _balls: Array[Dictionary] = []
var _camera: Camera3D
var _first_view := Transform3D.IDENTITY
var _first_fov := 65.0
var _craft: Node3D
var _cannon: Node3D
var _streaks: Node3D
var _flames: Array[Node3D] = []
var _puffs: Array[Dictionary] = []
var _way := Curve3D.new()
## The next hole, and the pieces it still has to build.
var _stage: Course
var _to_build: Array = []
var _swapped := false


func setup(piece: Piece) -> void:
	_course = piece.course
	to = str(piece.data.get("to", ""))
	_kind = str(piece.data.get("kind", _kind))
	_cup = Piece.to_vector(piece.data.get("cup"), _cup)
	_up = Piece.to_vector(piece.data.get("up"), _up).normalized()
	_away = Piece.to_vector(piece.data.get("away"), _away).normalized()
	_ahead = Piece.to_vector(piece.data.get("ahead"), _away).slide(_up).normalized()
	_tee = Piece.to_vector(piece.data.get("tee"), _tee)
	_tee_up = Piece.to_vector(piece.data.get("tee_up"), _tee_up).normalized()
	_tee_ahead = Piece.to_vector(piece.data.get("tee_ahead"), _tee_ahead).slide(_tee_up).normalized()
	add_to_group("ride")


# --- What the round calls -------------------------------------------------

## A ball that is done waits at the bottom of the cup.
func board(color: Color, from: Vector3) -> void:
	var ball := Node3D.new()
	Build.mesh(ball, Build.sphere_mesh(Ball.RADIUS, 20), Vector3.ZERO, Build.material(color))
	add_child(ball)
	ball.global_position = from
	_balls.append({"node": ball, "from": from, "time": 0.0})


func leave(camera: Camera3D) -> void:
	_camera = camera
	_first_view = camera.global_transform
	_first_fov = camera.fov
	_build_craft()
	_build_streaks()
	_open_stage()
	_go(COMES)


func _go(state: int) -> void:
	_state = state
	_time = 0.0


# --- The next hole ----------------------------------------------------------

func _read_next() -> Dictionary:
	var path := _course.gadget_folder.path_join("../%s.json" % to).simplify_path()
	var parser := JSON.new()
	if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK or not parser.data is Dictionary:
		return {}
	return parser.data


## The game draws these before anyone plays. Otherwise the picture would freeze when the
## next hole appears, while the graphics card works out paint that this one doesn't have.
func looks_later() -> Array:
	var looks := []
	var met := {}
	for each: Dictionary in _read_next().get("pieces", []):
		var file := str(each.get("file", ""))
		if file == "" or met.has(file):
			continue
		met[file] = true
		var gadget := _course.gadget(file)
		if gadget and gadget.get_script_method_list().any(func(way: Dictionary) -> bool: return way.name == "looks_ahead"):
			looks.append_array(gadget.looks_ahead(_course))
	return looks


func _open_stage() -> void:
	var next := _read_next()
	if next.is_empty():
		return
	_stage = Course.new()
	_stage.gadget_folder = _course.gadget_folder
	_stage.visible = false
	add_child(_stage)
	_stage.data = next
	for each: Dictionary in _stage.data.get("pieces", []):
		if not str(each.get("file", "")) in ["planet_ride.gd", "black_hole_ride.gd"]:
			_to_build.append(each)


## One piece a frame, so that the picture keeps moving.
func _build_some() -> void:
	if _to_build.is_empty():
		return
	var piece := _stage.add_piece(_to_build.pop_front())
	# It is only there to look at. The hole everyone has just played is in the same place.
	for body: CollisionObject3D in piece.find_children("*", "CollisionObject3D", true, false):
		body.collision_layer = 0
		body.collision_mask = 0
		if body is RigidBody3D:
			body.freeze = true
		if body is Planet:
			body.remove_from_group(Planet.GROUP)


## In the middle of nowhere, one hole goes and the other one comes.
func _swap() -> void:
	_swapped = true
	if _stage == null:
		return
	while not _to_build.is_empty():
		_build_some()
	var mine := Piece.owner_of(self)
	for piece: Piece in _course.pieces.values():
		if piece != mine:
			piece.visible = false
	_stage.visible = true
	# So that everything is just where it starts from when the real one takes over.
	_stage.clock = -_time_left()
	var air := get_world_3d().environment
	if air:
		air.ambient_light_energy = float(_stage.data.get("sky", {}).get("ambient_energy", air.ambient_light_energy))


func _time_left() -> float:
	return WARP - _time + COMING_IN + LANDING


# --- What comes to fetch them ------------------------------------------------

## They all fly along -z, and the balls sit on top in two rows.
func _build_craft() -> void:
	_craft = Node3D.new()
	add_child(_craft)
	match _kind:
		"cannon":
			_build_cannon()
		"comet":
			_build_comet()
		"crate":
			_build_crate()
		"pod":
			_build_pod()
		_:
			_build_rocket()


func _part(shape: Mesh, at: Vector3, color: String, turn := Vector3.ZERO, glow := 0.0, on: Node3D = null) -> MeshInstance3D:
	var made := Build.mesh(on if on else _craft, shape, at, Build.material(Color(color), glow))
	made.rotation_degrees = turn
	return made


func _flame(at: Vector3, wide: float, long: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	_craft.add_child(holder)
	_part(Build.cylinder_mesh(wide, long, 0.0), Vector3(0, 0, long / 2.0), "f08030", Vector3(90, 0, 0), 0.8, holder)
	_part(Build.cylinder_mesh(wide * 0.6, long * 0.6, 0.0), Vector3(0, 0.02, long * 0.3), "ffe08a", Vector3(90, 0, 0), 0.9, holder)
	_flames.append(holder)


func _build_rocket() -> void:
	_part(Build.cylinder_mesh(0.95, 3.6), Vector3.ZERO, "e6dfd0", Vector3(-90, 0, 0))
	_part(Build.cylinder_mesh(0.95, 1.7, 0.05), Vector3(0, 0, -2.65), "d8503f", Vector3(-90, 0, 0))
	_part(Build.cylinder_mesh(0.98, 0.4), Vector3(0, 0, 0.9), "d8503f", Vector3(-90, 0, 0))
	_part(Build.cylinder_mesh(0.75, 0.6, 0.55), Vector3(0, 0, 2.05), "4a5060", Vector3(-90, 0, 0))
	for i in 3:
		var fin := _part(Build.box_mesh(Vector3(0.16, 1.3, 1.3)), Vector3(0, -1.2, 1.5).rotated(Vector3.BACK, TAU * (i - 1) / 3.0), "3f6fd8")
		fin.rotation.z = TAU * (i - 1) / 3.0
	# A roof rack, since nobody planned for passengers.
	for side: float in [-1.0, 1.0]:
		_part(Build.box_mesh(Vector3(0.1, 0.1, 2.8)), Vector3(side * 0.62, 1.12, 0.1), "4a5060")
	for i in 4:
		_part(Build.box_mesh(Vector3(1.3, 0.08, 0.1)), Vector3(0, 1.02, -1.1 + 0.8 * i), "4a5060")
	for side: float in [-1.0, 1.0]:
		for i in 2:
			_part(Build.sphere_mesh(0.3, 16), Vector3(side * 0.78, 0.1, -0.9 + 1.1 * i), "7fd0e8", Vector3.ZERO, 0.3)
	_flame(Vector3(0, 0, 2.3), 0.6, 2.4)


## The cannon floats in on balloons and stays behind. What flies is the cannonball.
func _build_cannon() -> void:
	_part(Build.sphere_mesh(1.0, 28), Vector3(0, -0.1, 0), "343a48")
	_part(Build.cylinder_mesh(0.85, 0.3), Vector3(0, 0.72, 0), "d8503f")
	_part(Build.cylinder_mesh(0.12, 0.5), Vector3(0, 0.3, 1.0), "e6dfd0", Vector3(60, 0, 0))
	_flames.append(_part(Build.sphere_mesh(0.24, 10), Vector3(0, 0.45, 1.25), "ffc04a", Vector3.ZERO, 0.9))
	_cannon = Node3D.new()
	add_child(_cannon)
	var barrel := Node3D.new()
	_cannon.add_child(barrel)
	for i in 4:
		_part(Build.cylinder_mesh(1.35 - i * 0.05, 1.1), Vector3(0, 0, 3.6 - i * 1.1), ["d8503f", "e6dfd0", "d8503f", "e6dfd0"][i], Vector3(-90, 0, 0), 0.0, barrel)
	_part(Build.sphere_mesh(1.35, 24), Vector3(0, 0, 4.1), "d8503f", Vector3.ZERO, 0.0, barrel)
	for side: float in [-1.0, 1.0]:
		var color: String = "f0b040" if side < 0.0 else "4fa8a0"
		_part(Build.cylinder_mesh(0.05, 3.4), Vector3(side * 1.6, 2.2, 2.6), "e6dfd0", Vector3(0, 0, side * -10.0), 0.0, _cannon)
		_part(Build.sphere_mesh(1.4, 24), Vector3(side * 1.95, 4.9, 2.6), color, Vector3.ZERO, 0.0, _cannon)
		_part(Build.cylinder_mesh(0.8, 0.25), Vector3(side * 1.45, 0, 2.4), "8a5f3c", Vector3(0, 0, 90), 0.0, _cannon)


func _build_comet() -> void:
	_part(Build.sphere_mesh(1.15, 24), Vector3(0, -0.2, 0), "6fc8d8")
	for i in 7:
		var way := Vector3(sin(i * 2.4), cos(i * 1.7) * 0.7 - 0.5, -0.6 + 0.2 * i).normalized()
		_part(Build.sphere_mesh(0.45 + 0.08 * (i % 3), 12), way * 0.95 + Vector3.DOWN * 0.2, ["9fdde4", "4fa8c0"][i % 2])
	# A hollow to sit in.
	_part(Build.cylinder_mesh(0.95, 0.3), Vector3(0, 0.72, 0.1), "dff0ee")
	for i in 5:
		var tail := Node3D.new()
		tail.position = Vector3(cos(TAU * i / 5.0) * 0.45, -0.25 + sin(TAU * i / 5.0) * 0.45, 0.6)
		_craft.add_child(tail)
		var long := 4.5 + 1.4 * (i % 3)
		_part(Build.cylinder_mesh(0.42, long, 0.0), Vector3(0, 0, long / 2.0), ["bfe8f0", "7fd0e8", "e8f4f0"][i % 3], Vector3(90, 0, 0), 0.4, tail)
		_flames.append(tail)


## A crate of ore, with a robot from the mine pulling it. He is very pleased with himself.
func _build_crate() -> void:
	_part(Build.box_mesh(Vector3(2.0, 0.2, 2.8)), Vector3(0, -0.3, 0.4), "8a5f3c")
	for side: float in [-1.0, 1.0]:
		for i in 2:
			_part(Build.box_mesh(Vector3(0.16, 0.42, 2.8)), Vector3(side * 1.0, 0.0 + 0.5 * i, 0.4), "a8743f")
			_part(Build.box_mesh(Vector3(2.0, 0.42, 0.16)), Vector3(0, 0.5 * i, 0.4 + side * 1.4), "a8743f")
	for i in 11:
		_part(Build.sphere_mesh(0.34 + 0.06 * (i % 3), 10), Vector3(-0.62 + 0.62 * (i % 3), 0.3, -0.65 + 0.68 * (i / 3)), ["7a5fb0", "c8893a", "6d5a72"][i % 3])
	_part(Build.cylinder_mesh(0.05, 1.7), Vector3(0, 0.1, -1.8), "4a5060", Vector3(90, 0, 0))
	var robot := Node3D.new()
	robot.position = Vector3(0, -0.7, -3.2)
	robot.rotation_degrees = Vector3(-18, 180, 0)
	_craft.add_child(robot)
	_part(Build.box_mesh(Vector3(1.2, 1.1, 0.9)), Vector3(0, 1.15, 0), "e8b04a", Vector3.ZERO, 0.0, robot)
	_part(Build.box_mesh(Vector3(0.95, 0.6, 0.7)), Vector3(0, 2.1, 0), "e9e4d6", Vector3.ZERO, 0.0, robot)
	for side: float in [-1.0, 1.0]:
		_part(Build.sphere_mesh(0.16, 12), Vector3(side * 0.24, 2.15, 0.36), "4fd0e8", Vector3.ZERO, 0.8, robot)
		_part(Build.box_mesh(Vector3(0.4, 0.5, 1.2)), Vector3(side * 0.55, 0.35, 0), "343a48", Vector3.ZERO, 0.0, robot)
	_part(Build.box_mesh(Vector3(0.2, 1.0, 0.2)), Vector3(-0.8, 1.8, 0.1), "e8b04a", Vector3.ZERO, 0.0, robot)
	_part(Build.box_mesh(Vector3(0.32, 0.3, 0.3)), Vector3(-0.8, 2.4, 0.1), "e9e4d6", Vector3.ZERO, 0.0, robot)
	_part(Build.box_mesh(Vector3(0.12, 0.3, 0.12)), Vector3(-0.8, 2.65, 0.1), "e9e4d6", Vector3.ZERO, 0.0, robot)
	for side: float in [-1.0, 1.0]:
		_flame(Vector3(side * 0.55, -0.35, -2.7), 0.2, 1.0)


func _build_pod() -> void:
	_part(Build.cylinder_mesh(1.15, 1.9), Vector3(0, -0.3, 0.2), "dcd6c8", Vector3(-90, 0, 0))
	_part(Build.sphere_mesh(1.15, 28), Vector3(0, -0.3, -0.75), "dcd6c8")
	_part(Build.cylinder_mesh(1.2, 0.35), Vector3(0, -0.3, 0.2), "ee7f30", Vector3(-90, 0, 0))
	_part(Build.cylinder_mesh(1.0, 0.5, 0.7), Vector3(0, -0.3, 1.35), "4a5060", Vector3(-90, 0, 0))
	# The lid came off when they left in a hurry, and trails along behind.
	_part(Build.cylinder_mesh(0.85, 0.12), Vector3(0, 0.82, 0.1), "343a48")
	var lid := Node3D.new()
	lid.position = Vector3(1.2, 0.4, 1.9)
	_craft.add_child(lid)
	_part(Build.cylinder_mesh(0.9, 0.14), Vector3(0, 0, 0.9), "ee7f30", Vector3(70, 0, 20), 0.0, lid)
	_flames.append(lid)
	for side: float in [-1.0, 1.0]:
		_part(Build.sphere_mesh(0.4, 18), Vector3(side * 0.95, -0.1, -0.7), "7fd0e8", Vector3.ZERO, 0.3)
	_part(Build.sphere_mesh(0.2, 12), Vector3(0, 0.55, -1.55), "e0304a", Vector3.ZERO, 0.9)
	_flame(Vector3(0, -0.3, 1.6), 0.55, 1.6)


## Stars that rush past while it is going very fast.
func _build_streaks() -> void:
	_streaks = Node3D.new()
	_streaks.visible = false
	add_child(_streaks)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for i in 60:
		var out := Vector3(dice.randf_range(7.0, 24.0), 0, 0).rotated(Vector3.BACK, dice.randf() * TAU)
		var streak := Build.mesh(_streaks, Build.box_mesh(Vector3(0.14, 0.14, 7.0)), out + Vector3.FORWARD * dice.randf_range(0.0, 120.0),
			Build.material(Color(["f0d8b8", "e8a040", "bfe8f0"][i % 3]), 0.9))
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Flying -------------------------------------------------------------------

func _process(delta: float) -> void:
	_age += delta
	_time += delta
	if _state in [WAITING, DONE]:
		_carry(delta)
		return
	_build_some()
	_wobble()
	match _state:
		COMES:
			_hover(1.0 - smoothstep(0.0, 1.0, _time / COME))
			_watch_cup()
			if _time >= COME:
				_go(BOARDS)
				for each in _balls:
					each.from = each.node.global_position
		BOARDS:
			_hover(0.0)
			_watch_cup()
			if _time >= BOARDING + 0.12 * _balls.size() + (FUSE if _cannon else 0.0):
				_set_off()
		LEAVES:
			var share := clampf(_time / LEAVING, 0.0, 1.0)
			_fly(share * share * (1.6 - 0.6 * share), _up, _still(_away, _up))
			_chase(delta, smoothstep(0.0, 1.2, _time))
			if share >= 1.0:
				_go(WARPS)
		WARPS:
			_streaks.visible = true
			_craft.position += _away * 70.0 * delta
			_chase(delta, 1.0)
			_rush()
			if not _swapped and _time >= WARP / 2.0:
				_swap()
			if _time >= WARP:
				_streaks.visible = false
				_come_in()
		ARRIVES:
			var share := clampf(_time / COMING_IN, 0.0, 1.0)
			_fly(1.0 - pow(1.0 - share, 2.2), _still(_away, _up), _tee_up)
			_chase(delta, 1.0)
			if share >= 1.0:
				_land()
		LANDS:
			_go_home()
			var share := smoothstep(0.0, LANDING - 0.1, _time)
			_camera.global_transform = _first_view.interpolate_with(_last_view(), share)
			_camera.fov = lerpf(_first_fov, CAMERA_VIEW, share)
			if _time >= LANDING:
				_go(DONE)
				arrived.emit()
	_carry(delta)
	_puff(delta)


## The way up while it is flying through space.
func _still(way: Vector3, above: Vector3) -> Vector3:
	var level := Vector3.UP.slide(way)
	return level.normalized() if level.length() > 0.2 else above.slide(way).normalized()


func _dock() -> Transform3D:
	var turn := Basis.looking_at(_ahead, _up)
	if _cannon:
		turn = turn * Basis(Vector3.RIGHT, deg_to_rad(25.0))
	return Transform3D(turn, _cup + _up * HOVER)


## Comes down over the cup from `high`, and bobs there.
func _hover(high: float) -> void:
	var place := _dock()
	place.origin += _up * (high * 45.0 + 0.1 * sin(_age * 3.0)) - _ahead * high * 12.0
	if _cannon:
		_cannon.global_transform = place
		# It sinks in just before the bang.
		var sunk := 0.7 * smoothstep(0.0, FUSE, _time - BOARDING - 0.12 * _balls.size()) if _state == BOARDS else 0.0
		place = place.translated_local(Vector3(0, 0.35, -0.6 + sunk))
	_craft.global_transform = place


func _set_off() -> void:
	var from := _craft.global_transform
	_way.clear_points()
	var out := -from.basis.z
	_way.add_point(from.origin, Vector3.ZERO, out * 22.0 + _up * 8.0)
	_way.add_point(from.origin + _up * 26.0 + _away * FAR, -_away * 60.0)
	_course.whoosh.emit(from.origin)
	if _cannon:
		_course.cannon_fired.emit(from.origin)
	for i in 12:
		var way := Vector3(sin(i * 2.4), cos(i * 2.4), 0.3 * sin(i * 1.3))
		_smoke(from.origin, from.basis * (way * 3.0 + (Vector3.FORWARD * 5.0 if _cannon else Vector3.BACK * 6.0)), 0.9)
	_go(LEAVES)


## Carries straight on the same way, so that only the hole has changed.
func _come_in() -> void:
	var goal := _tee + _tee_up * 2.6 + _tee_ahead.cross(_tee_up) * 2.0
	var start := goal - _away * FAR + _still(_away, _up) * 14.0
	var view := _craft.global_transform.affine_inverse() * _camera.global_transform
	_craft.global_position = start
	_camera.global_transform = _craft.global_transform * view
	_way.clear_points()
	_way.add_point(start, Vector3.ZERO, _away * 55.0)
	_way.add_point(goal, -_tee_ahead * 24.0 + _tee_up * 7.0)
	_go(ARRIVES)


## `share` of the way along, turning from one way up to another.
func _fly(share: float, up_from: Vector3, up_to: Vector3) -> void:
	var long := _way.get_baked_length()
	var along := share * long
	var from := minf(along, long - 0.5)
	var ahead := (_way.sample_baked(from + 0.5) - _way.sample_baked(from)).normalized()
	var above := up_from.lerp(up_to, smoothstep(0.1, 0.95, share)) if up_from.dot(up_to) > -0.98 else (up_from if share < 0.5 else up_to)
	if absf(above.normalized().dot(ahead)) < 0.99:
		var want := Basis.looking_at(ahead, above)
		_craft.global_basis = Basis(_craft.global_basis.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), 0.12))
	_craft.global_position = _way.sample_baked(along)


func _land() -> void:
	_first_view = _camera.global_transform
	_first_fov = _camera.fov
	for each in _balls:
		each.from = each.node.global_position
	_go(LANDS)


## Straight up and away, except for the cannonball, which bounces off over the horizon.
func _go_home() -> void:
	if _cannon:
		var bounce := absf(cos(_time * 4.0)) * 2.6 * exp(-_time)
		_craft.global_position = _way.sample_baked(_way.get_baked_length()) + _tee_ahead * 9.0 * _time * (1.0 + _time) - _tee_up * (2.6 - bounce + 2.0 * _time * _time)
		_craft.rotate_object_local(Vector3.RIGHT, -0.12)
		return
	_craft.global_position = _way.sample_baked(_way.get_baked_length()) + (_tee_up - _tee_ahead * 0.4) * 32.0 * _time * _time


func _wobble() -> void:
	for i in _flames.size():
		_flames[i].scale = Vector3.ONE * (1.0 + 0.14 * sin(_age * 31.0 + i * 2.0))
	if _state in [LEAVES, WARPS, ARRIVES] and _kind != "pod" and int(_age * 14.0) != int((_age - get_process_delta_time()) * 14.0):
		_smoke(_craft.global_position + _craft.global_basis.z * 3.2, Vector3.ZERO, 0.36)


func _rush() -> void:
	_streaks.global_transform = _craft.global_transform
	for streak: Node3D in _streaks.get_children():
		streak.position.z += 190.0 * get_process_delta_time()
		if streak.position.z > 20.0:
			streak.position.z -= 130.0


func _smoke(at: Vector3, push: Vector3, big: float) -> void:
	var puff := Build.mesh(self, Build.sphere_mesh(1.0, 10), Vector3.ZERO, Build.material(Color("cfc8d8")))
	puff.global_position = at
	puff.scale = Vector3.ONE * 0.1
	_puffs.append({"node": puff, "push": push, "age": 0.0, "big": big})


## Clay smoke is little balls that swell up and shrink away again.
func _puff(delta: float) -> void:
	for each in _puffs.duplicate():
		each.age += delta
		var node: Node3D = each.node
		node.global_position += (each.push as Vector3) * delta * exp(-2.0 * float(each.age))
		node.scale = Vector3.ONE * maxf(0.01, sin(PI * minf(1.0, sqrt(each.age / 1.1))) * float(each.big))
		if each.age > 1.1:
			node.queue_free()
			_puffs.erase(each)


# --- The camera -----------------------------------------------------------------

func _watch_cup() -> void:
	var side := _ahead.cross(_up)
	var eye := _cup + _up * 5.4 - _ahead * 9.5 + side * 6.0
	var view := Transform3D(Basis.IDENTITY, eye).looking_at(_cup + _up * 3.3, _up)
	var share := smoothstep(0.0, COME * 0.9, _time) if _state == COMES else 1.0
	_camera.global_transform = _first_view.interpolate_with(view, share)
	_camera.fov = lerpf(_first_fov, 60.0, share)


func _chase(delta: float, firm: float) -> void:
	var turn := _craft.global_basis.orthonormalized()
	var eye := _craft.global_position + turn * Vector3(1.6, 3.4, 9.5)
	var view := Transform3D(Basis.IDENTITY, eye).looking_at(_craft.global_position - turn.z * 5.0, turn.y)
	# Tighter the longer it has been going, so that it is left behind a little at first.
	var part := 1.0 - exp(-delta * lerpf(1.5, 11.0, firm))
	_camera.global_transform = _camera.global_transform.interpolate_with(view, part)
	_camera.fov = lerpf(_camera.fov, 82.0 if _state == WARPS else 65.0, 1.0 - exp(-3.0 * delta))


func _last_view() -> Transform3D:
	var focus := _tee + _tee_up * 0.8
	var pitch := deg_to_rad(CAMERA_PITCH)
	var eye := focus + (-_tee_ahead * cos(pitch) + _tee_up * sin(pitch)) * CAMERA_FAR
	return Transform3D(Basis.IDENTITY, eye).looking_at(focus + _tee_ahead * 1.5, _tee_up)


# --- The balls --------------------------------------------------------------------

func _in_cup(i: int) -> Vector3:
	var out := Vector3.ZERO if i == 0 else Vector3(0.4, 0, 0).rotated(Vector3.UP, TAU * i / 7.0)
	return _cup + Planet.facing(_up) * (out + Vector3.DOWN * 0.8)


func _seat(i: int) -> Vector3:
	return _craft.global_transform * Vector3(-0.3 + 0.6 * (i % 2), 1.24 if _kind == "rocket" else 1.05, -0.45 + 0.5 * (i / 2))


## Keeps the balls in the cup, then in their seats, or in the air on the way between.
func _carry(delta: float) -> void:
	for i in _balls.size():
		var each := _balls[i]
		var node: Node3D = each.node
		var share := 1.0
		var goal := Vector3.ZERO
		var above := _up
		match _state:
			WAITING, COMES:
				each.time += delta
				node.global_position = (each.from as Vector3).lerp(_in_cup(i), clampf(each.time / 0.4, 0.0, 1.0))
				continue
			BOARDS:
				share = clampf((_time - 0.25 - 0.12 * i) / HOP, 0.0, 1.0)
				goal = _seat(i)
			LANDS, DONE:
				share = clampf((_time - 0.1 * i) / HOP, 0.0, 1.0) if _state == LANDS else 1.0
				goal = _tee + Basis.looking_at(_tee_ahead, _tee_up) * Vector3(ACROSS[i % ACROSS.size()], 0, i / ACROSS.size()) * Round.TEE_GAP
				above = _tee_up
			_:
				node.global_position = _seat(i)
				continue
		var high := 1.6 * 4.0 * share * (1.0 - share)
		node.global_position = (each.from as Vector3).lerp(goal, share) + above * high
