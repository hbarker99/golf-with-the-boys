class_name Editor
extends Node3D
## Fly around, pick pieces up and put them down somewhere else. Everything you
## do is saved to the course file straight away.

const STEP := 0.25
const FINE_STEP := 0.05
const TURN := 15.0
const FINE_TURN := 1.0
const PACE := 20.0

var game: Sandbox
var active := false

var _yaw := 0.0
var _pitch := 0.0
var _outline: MeshInstance3D
var _looking_at: Piece
var _crosshair := {}
var _held: Array[Dictionary] = []
var _reach := Vector3.ZERO
var _pivot := Vector3.ZERO
var _lift := 0.0
var _spin := 0.0
var _undo: Array[Dictionary] = []
var _repeat := 0.0
var _mouse := Vector2.ZERO


func _ready() -> void:
	_outline = MeshInstance3D.new()
	_outline.mesh = _wire_box()
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline.visible = false
	add_child(_outline)


func _wire_box() -> ImmediateMesh:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.albedo_color = Color("ffd23f")
	look.no_depth_test = true
	var made := ImmediateMesh.new()
	made.surface_begin(Mesh.PRIMITIVE_LINES, look)
	for a in 8:
		for axis in 3:
			if a & (1 << axis) == 0:
				for corner in [a, a | (1 << axis)]:
					made.surface_add_vertex(Vector3(corner & 1, (corner >> 1) & 1, (corner >> 2) & 1))
	made.surface_end()
	return made


func open() -> void:
	active = true
	var facing := game.camera.global_rotation_degrees
	_yaw = facing.y
	_pitch = clampf(facing.x, -80.0, 80.0)
	if not game.using_pad():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	game.hud.crosshair.visible = true
	game.hud.toast("Editor. Point at something and pick it up.", 2.5)


func close() -> void:
	if not _held.is_empty():
		cancel()
	active = false
	_outline.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.hud.crosshair.visible = false
	game.camera.snap_to(game.ball.global_position)


func holding() -> bool:
	return not _held.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_mouse += event.relative
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			grab_or_drop()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_raise(1.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_raise(-1.0)


func _notification(what: int) -> void:
	# Hand the mouse back when switching to the chat.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func run(delta: float) -> void:
	_fly(delta)
	_look()
	_buttons(delta)
	if not active:
		return
	# Look again, as the piece may just have been moved, replaced or taken out.
	_look()
	if holding():
		_carry()
	_show()


func _fly(delta: float) -> void:
	var fine := Input.is_action_pressed("fine")
	var look := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
	look = look * look.length() * (40.0 if fine else 130.0) * delta + _mouse * 0.12
	_mouse = Vector2.ZERO
	_yaw = wrapf(_yaw - look.x, -180.0, 180.0)
	_pitch = clampf(_pitch - look.y, -89.0, 89.0)
	var move := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var climb := Input.get_axis("sink", "climb")
	var travel := Vector3(move.x, climb, move.y).rotated(Vector3.UP, deg_to_rad(_yaw))
	game.camera.global_position += travel * (PACE * 0.2 if fine else PACE) * delta
	game.camera.global_rotation_degrees = Vector3(_pitch, _yaw, 0)


func _look() -> void:
	var camera := game.camera
	_crosshair = game.course.pick(camera.global_position, -camera.global_basis.z)
	_looking_at = _crosshair.get("piece")


func _buttons(delta: float) -> void:
	if Input.is_action_just_pressed("hit"):
		grab_or_drop()
	elif Input.is_action_just_pressed("free_shot"):
		if holding():
			cancel()
		else:
			undo()
	elif Input.is_action_just_pressed("swap_club") and not holding():
		copy()
	elif Input.is_action_just_pressed("move_ball") and not holding():
		remove()
	elif Input.is_action_just_pressed("extra_ball"):
		if holding():
			_lower_to_ground()
		else:
			play_from_here()
			return
	var turn := int(Input.is_action_pressed("orbit_left")) - int(Input.is_action_pressed("orbit_right"))
	var lift := int(Input.is_action_pressed("tilt_up")) - int(Input.is_action_pressed("tilt_down"))
	if turn == 0 and lift == 0:
		_repeat = 0.0
		return
	# Once when pressed, then steadily while held down.
	var first := _repeat == 0.0
	_repeat += delta
	if first or _repeat > 0.4:
		if not first:
			_repeat -= 0.08
		_raise(lift)
		_spin += turn * (FINE_TURN if Input.is_action_pressed("fine") else TURN)


func _raise(steps: float) -> void:
	_lift += steps * (FINE_STEP if Input.is_action_pressed("fine") else STEP)


func grab_or_drop() -> void:
	if holding():
		drop()
	elif _looking_at == null:
		game.hud.toast("Nothing to pick up there.", 1.0)
	elif _looking_at.locked():
		game.hud.toast("The %s is fixed in place. Ask me to change it." % _looking_at.id, 1.8)
	else:
		grab(_looking_at, Input.is_action_pressed("fine"))


## Picks up one piece, or everything it is grouped with.
func grab(piece: Piece, with_group := false) -> void:
	var group: Variant = piece.data.get("group")
	var chosen: Array[Piece] = [piece]
	if with_group and group != null:
		for each: Piece in game.course.pieces.values():
			if each != piece and each.data.get("group") == group:
				chosen.append(each)
	var at := _place_of(piece)
	for each in chosen:
		_hold(each.data, each.data, _place_of(each) - at)
	_start_carrying(at)


## Crates may have been knocked away from where the file puts them.
func _place_of(piece: Piece) -> Vector3:
	if piece.data.type in ["crate", "barrel"] and piece.get_child_count() > 0 and piece.get_child(0) is Crate:
		return (piece.get_child(0) as Crate).global_position
	return piece.global_position


func _hold(data: Dictionary, before: Variant, offset: Vector3) -> void:
	var piece := game.course.add_piece(data)
	# Out of the physics while it is being carried.
	piece.process_mode = Node.PROCESS_MODE_DISABLED
	_held.append({"piece": piece, "before": before, "offset": offset, "basis": piece.global_basis})


func _start_carrying(at: Vector3) -> void:
	_pivot = at
	_lift = 0.0
	_spin = 0.0
	_reach = (at - game.camera.global_position).rotated(Vector3.UP, -deg_to_rad(_yaw))
	_carry()


func _carry() -> void:
	var at := game.camera.global_position + _reach.rotated(Vector3.UP, deg_to_rad(_yaw))
	var step := FINE_STEP if Input.is_action_pressed("fine") else STEP
	var moved := (at - _pivot).snappedf(step) + Vector3(0, _lift, 0)
	var turned := Basis(Vector3.UP, deg_to_rad(_spin))
	for each in _held:
		var piece: Piece = each.piece
		piece.global_position = _pivot + moved + turned * (each.offset as Vector3)
		piece.global_basis = turned * (each.basis as Basis)


func _lower_to_ground() -> void:
	var bottom := INF
	for each in _held:
		var piece: Piece = each.piece
		if piece.data.type != "label":
			bottom = minf(bottom, (piece.global_transform * piece.bounds()).position.y)
	var from: Vector3 = _held[0].piece.global_position + Vector3.UP * 0.5
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 100.0, Build.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and bottom < INF:
		_lift += hit.position.y - bottom


func drop() -> void:
	var changes := {}
	var undoing := {}
	var names := PackedStringArray()
	for each in _held:
		var piece: Piece = each.piece
		var now: Dictionary = piece.data.duplicate(true)
		var at := piece.global_position
		now.at = [snappedf(at.x, 0.001), snappedf(at.y, 0.001), snappedf(at.z, 0.001)]
		if _spin != 0.0:
			var turn := Piece.to_vector(now.get("turn"), Vector3.ZERO)
			now.turn = [turn.x, snappedf(wrapf(turn.y + _spin, -180.0, 180.0), 0.01), turn.z]
		changes[piece.id] = now
		undoing[piece.id] = each.before
		names.append("%s to %s" % [piece.id, now.at])
	_held.clear()
	_save(changes, undoing)
	game.files.write_log("Moved " + ", ".join(names))


func cancel() -> void:
	for each in _held:
		if each.before == null:
			game.course.remove_piece(each.piece.id)
		else:
			game.course.add_piece(each.before)
	_held.clear()
	game.catch_up()


func copy() -> void:
	if _looking_at == null or _looking_at.locked():
		return
	var data := _looking_at.data.duplicate(true)
	data.id = _new_id(data.id)
	var at := _place_of(_looking_at)
	_hold(data, null, Vector3.ZERO)
	_start_carrying(at)


func _new_id(like: String) -> String:
	var stem := like.rstrip("0123456789").trim_suffix("-")
	var index := 2
	while game.course.pieces.has("%s-%d" % [stem, index]):
		index += 1
	return "%s-%d" % [stem, index]


func remove() -> void:
	if _looking_at == null or _looking_at.locked():
		return
	var id := _looking_at.id
	_save({id: null}, {id: _looking_at.data})
	game.files.write_log("Took out %s" % id)
	game.hud.toast("Took out %s." % id, 1.5)


func undo() -> void:
	if _undo.is_empty():
		game.hud.toast("Nothing left to undo.", 1.0)
		return
	var back: Dictionary = _undo.pop_back()
	var saved := game.files.save_pieces(back)
	if not saved.is_empty():
		game.show_course(saved)
	game.files.write_log("Undid the last change to %s" % ", ".join(PackedStringArray(back.keys())))
	game.hud.toast("Undone.", 1.0)


func _save(changes: Dictionary, undoing: Dictionary) -> void:
	for id: String in changes:
		if changes[id] != null:
			game.course.add_piece(changes[id])
	var saved := game.files.save_pieces(changes)
	if saved.is_empty():
		game.catch_up()
		return
	_undo.append(undoing)
	game.show_course(saved)


func play_from_here() -> void:
	if _crosshair.is_empty() or (_crosshair.normal as Vector3).y < 0.5:
		game.hud.toast("Point at some ground to play from.", 1.2)
		return
	var at: Vector3 = _crosshair.at
	var yaw := _yaw
	close()
	game.start_from(at + Vector3.UP * (Ball.RADIUS + 0.1), yaw)


func _show() -> void:
	var piece: Piece = _held[0].piece if holding() else _looking_at
	_outline.visible = piece != null and (holding() or not piece.locked())
	if _outline.visible:
		var box := piece.bounds()
		_outline.global_transform = piece.global_transform * Transform3D(Basis.from_scale(box.size), box.position)
	if piece == null:
		game.hud.set_shot("")
	elif holding() and _held.size() > 1:
		game.hud.set_shot("Holding the whole %s" % piece.data.group)
	else:
		game.hud.set_shot(("Holding %s" if holding() else "%s") % piece.id)


func help_text(pad: bool) -> String:
	if holding():
		if pad:
			return "Fly and look  carry it\nA  put it down\nB  put it back\nD-pad left/right  turn it\nD-pad up/down  raise and lower\nRB  rest it on the ground\nHold LB  tiny steps"
		return "Fly and look  carry it\nClick or Space  put it down\nR  put it back\nQ/E  turn it\nWheel or T/G  raise and lower\nB  rest it on the ground\nHold Shift  tiny steps"
	if pad:
		return "Left stick  fly\nRight stick  look\nRT/LT  up and down\nA  pick up (hold LB for its whole group)\nX  copy\nY  take out\nB  undo\nRB  play from here\nLeft stick click  draw or pin\nRight stick click  back to the game"
	return "WASD  fly\nMouse  look\nPage up/down  up and down\nClick or Space  pick up (hold Shift for its whole group)\nC  copy\nF  take out\nR  undo\nB  play from here\nN  draw or pin\nV  back to the game"
