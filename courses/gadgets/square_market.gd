extends Node3D
## The market on the Castle Hill square. `stalls` is a list of [kind, east, north, turn, sign]
## and `crates` of [east, north, turn, how many across, how many high], in real metres.
## The counters are solid all the way down, so a ball can be banked off them. The crates are
## light: a hard putt goes straight through, and they stay where they end up.

const COUNTER := Vector3(3.5, 0.95, 1.56)
const CRATE := Vector3(0.6, 0.34, 0.42)

var _course: Course
var _quiet := 0.0


func setup(piece: Piece) -> void:
	_course = piece.course
	var kit: GDScript = _course.gadget("square_kit.gd")
	var file := _course.ground(str(piece.data.get("shapes", "")))
	if kit == null or file.is_empty():
		return
	var scale_by := float(file.scale)
	for each: Array in piece.data.get("stalls", []):
		var stall := StaticBody3D.new()
		stall.position = kit.place(file, each[1], each[2])
		stall.rotation.y = deg_to_rad(each[3])
		add_child(stall)
		# Its foot goes down into the ground, which slopes.
		Build.collision(stall, Build.box_shape((COUNTER + Vector3(0, 0.6, 0)) * scale_by), Vector3(0, COUNTER.y / 2.0 - 0.3, 0) * scale_by)
		var shown := Build.mesh(stall, kit.mesh(_course, "stall_" + str(each[0])), Vector3.ZERO, kit.cloth())
		shown.scale = Vector3.ONE * scale_by
		shown.visibility_range_end = 220.0
		for side: float in [1.0, -1.0]:
			var board := Label3D.new()
			board.text = str(each[4])
			board.font_size = 48
			board.pixel_size = 0.0062
			board.outline_size = 0
			board.modulate = Color("2c2018")
			board.double_sided = false
			board.shaded = true
			board.position = Vector3(0, 0.55, side * (COUNTER.z / 2.0 + 0.045)) * scale_by
			board.rotation.y = 0.0 if side > 0.0 else PI
			var plank := Build.mesh(stall, Build.box_mesh(Vector3(2.5, 0.36, 0.03) * scale_by), Vector3(0, 0.55, side * (COUNTER.z / 2.0 + 0.02)) * scale_by, Build.material(Color("e9dfc6")))
			plank.visibility_range_end = 120.0
			board.visibility_range_end = 90.0
			stall.add_child(board)
	for each: Array in piece.data.get("crates", []):
		var middle: Vector3 = kit.place(file, each[0], each[1])
		var turn := Basis(Vector3.UP, deg_to_rad(each[2]))
		for up in int(each[4]):
			for i in int(each[3]) - up % 2:
				var along := (i - (int(each[3]) - up % 2 - 1) / 2.0) * (CRATE.x + 0.03)
				var way := turn * Vector3(along, 0, 0) * scale_by
				var under := float(kit.height(file, (middle.x + way.x) / scale_by, (middle.z + way.z) / scale_by)) * scale_by
				_crate(kit, Vector3(middle.x + way.x, under + ((up + 0.5) * CRATE.y + 0.02 * (up + 1)) * scale_by, middle.z + way.z), turn, scale_by)


func _crate(kit: GDScript, at: Vector3, turn: Basis, scale_by: float) -> void:
	var crate := RigidBody3D.new()
	crate.collision_layer = Build.LOOSE
	crate.collision_mask = Build.SOLID | Build.LOOSE
	crate.mass = 0.35
	crate.position = at
	crate.basis = turn
	crate.angular_damp = 0.6
	crate.linear_damp = 0.3
	crate.contact_monitor = true
	crate.max_contacts_reported = 2
	crate.add_to_group("loose")
	add_child(crate)
	Build.collision(crate, Build.box_shape(CRATE * scale_by))
	var shown := Build.mesh(crate, kit.mesh(_course, "crate"), Vector3.ZERO, kit.cloth())
	shown.scale = Vector3.ONE * scale_by
	shown.visibility_range_end = 120.0
	crate.body_entered.connect(_on_knock.bind(crate))
	crate.sleeping = true


func _on_knock(by: Node, crate: RigidBody3D) -> void:
	if by is Ball and by.linear_velocity.length() > 7.0 and _course.clock > _quiet:
		_quiet = _course.clock + 0.4
		_course.boom.emit(crate.global_position, false)
