extends Node3D
## The two gates of the Castle Hill square, the two greens and the Lincoln Imp.
##
## The flag starts in the archway of the cathedral's gate. When a ball comes for it the doors
## slam, and the harder they're hit the further back the ball goes. In a `slow` share of the
## games the doors are too late, so a first putt can go in. Once every ball has had its first
## putt and lies still, the Imp steals the flag and takes it to the castle's gate.
##
## In the ground file `green` holds both greens as [x, y, z, half as wide, degrees]: the
## castle's first, then the cathedral's.

## Real metres: half the archway, how high the doors are, and how far in they hang.
const HALF := 1.55
const HIGH := 4.75
const HUNG := 0.55
## How far in the archway is closed off.
const BARRIER := 7.4
const SHUTS := 0.32
## How far off the doors notice a ball, in seconds of its own speed and in metres.
const NOTICE := 0.4
const NEAR := 5.0
const KEEPS := 0.78
const TOP := 0.03
const OUT_AFTER := 9.6
## The Imp's way: seconds, east, north, how high above the ground, and how high it leaps on the way there.
const ROUTE := [
	[0.0, 50.6, 201.9, 0.0, 0.0], [1.5, 50.0, 202.1, 0.0, 0.0], [2.5, 42.0, 203.6, 0.0, 0.2], [3.2, 33.0, 197.0, -1.0, 4.0],
	[4.4, 14.5, 200.2, -1.0, 0.6], [5.1, 6.5, 205.0, 0.0, 1.0], [6.1, -11.0, 205.6, 2.85, 2.0], [6.7, -20.5, 208.6, 2.85, 1.6],
	[7.3, -30.0, 211.6, 2.85, 1.6], [8.6, -54.2, 223.3, 0.0, 0.8]]
const ROOF := 15.6
## Where the camera stands meanwhile: from when, east, north, above the ground.
const WATCH := [[0.0, 38.5, 205.6, 1.7], [2.9, 3.0, 212.5, 5.5], [5.7, -37.0, 208.0, 4.2]]

var _course: Course
var _kit: GDScript
var _life: GDScript
var _file := {}
var _scale := 1.6
## From the archway: z runs in through it, x across.
var _arch: Node3D
var _leaves: Array[Node3D] = []
var _wall: CollisionShape3D
var _part := 1.0
var _shut := false
var _slow := false
var _reopen := 0.0
var _went := {}
var _tee := {}
var _last := {}
var _flags: Array[Node3D] = []
var _imp: Node3D
var _imp_look: ShaderMaterial
var _banner: Node3D
var _taken := -1.0
var _said := 0
var _camera: Camera3D
var _before: Camera3D
## What the game was doing when the Imp turned up.
var _state := 0


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("square_kit.gd")
	_life = _course.gadget("lincoln_life.gd")
	_file = _course.ground(str(piece.data.get("shapes", "")))
	if _kit == null or _life == null or _file.is_empty():
		return
	_scale = float(_file.scale)
	_slow = _course.happens(piece.id + "-slow", piece.number("slow", 0.1))
	for each: Array in _file.green:
		_flags.append(_green(each))
	_flags[0].visible = false
	_flags[0].rotation.y = deg_to_rad(125.0)
	_build_doors(piece)
	_imp = Node3D.new()
	add_child(_imp)
	_imp_look = _kit.legs(1.25)
	_imp_look.set_shader_parameter("swing", 0.85)
	Build.mesh(_imp, _kit.mesh(_course, "imp"), Vector3.ZERO, _imp_look).scale = Vector3.ONE * _scale * 1.5
	_banner = Node3D.new()
	_banner.position = Vector3(0.45, 0.9, 0.1) * _scale
	_banner.rotation = Vector3(-0.5, 0, -0.25)
	_imp.add_child(_banner)
	_pole(_banner)
	_imp.visible = false


## Where the holes are, for the crowd.
func cups() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for flag in _flags:
		found.append((flag.get_parent() as Node3D).global_position)
	return found


## A slab of turf with a cup in it, level, and just proud of the setts round it.
func _green(from: Array) -> Node3D:
	var half := float(from[3]) * _scale
	var spot := Node3D.new()
	spot.position = Vector3(from[0], from[1], from[2]) * _scale + Vector3.UP * TOP
	spot.rotation.y = deg_to_rad(from[4])
	add_child(spot)
	var shape := CSGCombiner3D.new()
	shape.use_collision = true
	spot.add_child(shape)
	var slab := CSGBox3D.new()
	slab.size = Vector3(half * 2.0, 1.4, half * 2.0)
	slab.position.y = -0.7
	slab.material = _life._shader(_life.TURF)
	shape.add_child(slab)
	var cup := CSGCylinder3D.new()
	cup.operation = CSGShape3D.OPERATION_SUBTRACTION
	cup.radius = 0.7
	cup.height = 1.1
	cup.sides = 24
	cup.position.y = -0.5
	cup.material = Build.material(Color("2b2f36"))
	shape.add_child(cup)
	var sensor := CylinderShape3D.new()
	sensor.radius = 0.6
	sensor.height = 0.3
	Build.area(spot, Vector3(0, -0.95, 0), sensor).body_entered.connect(func(body: Node3D) -> void:
		if body is Ball and not body.held:
			_went[body] = true
			_course.ball_holed.emit(body))
	var flag := Node3D.new()
	# Its cloth blows across the archway, so that it shows from the square.
	flag.rotation.y = PI / 2.0
	flag.scale = Vector3.ONE * 1.35
	spot.add_child(flag)
	_pole(flag)
	return flag


func _pole(on: Node3D) -> void:
	Build.mesh(on, Build.cylinder_mesh(0.05, 4.0), Vector3(0, 0.9, 0), Build.material(Color("f4f4f0")))
	_life._hoist(on, Vector3(0.05, 2.86, 0), 1.15, 0)


func _build_doors(piece: Piece) -> void:
	var at: Array = piece.data.get("arch", [46.71, 202.91, -14.64])
	_arch = Node3D.new()
	_arch.position = _kit.place(_file, at[0], at[1])
	# Its z goes in through the arch, which is east.
	_arch.rotation.y = deg_to_rad(90.0 + float(at[2]))
	add_child(_arch)
	var oak := Build.material(Color("35210f"))
	var iron := Build.material(Color("1d1c1c"))
	for side: float in [-1.0, 1.0]:
		var leaf := Node3D.new()
		leaf.position = Vector3(side * HALF, 0, HUNG) * _scale
		_arch.add_child(leaf)
		var tool := SurfaceTool.new()
		var bands := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		bands.begin(Mesh.PRIMITIVE_TRIANGLES)
		var planks := 6
		for i in planks:
			var wide := HALF / planks
			var out := (i + 0.5) * wide
			# As high as the pointed arch over it.
			var tall := HIGH - 0.75 * pow(1.0 - out / HALF, 1.7)
			_box(tool, Vector3(-side * out, tall / 2.0 - 0.1, 0) * _scale, Vector3(wide - 0.012, tall + 0.2, 0.09) * _scale)
		for up: float in [0.75, 2.1, 3.3]:
			_box(bands, Vector3(-side * HALF * 0.47, up, 0) * _scale, Vector3(HALF * 0.9, 0.09, 0.13) * _scale)
			for i in 5:
				_box(bands, Vector3(-side * (0.18 + i * 0.27), up, 0) * _scale, Vector3(0.05, 0.05, 0.17) * _scale)
		Build.mesh(leaf, tool.commit(), Vector3.ZERO, oak)
		Build.mesh(leaf, bands.commit(), Vector3.ZERO, iron)
		_leaves.append(leaf)
		# The small arches either side are always shut.
		var small := SurfaceTool.new()
		small.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 7:
			_box(small, Vector3((-5.95 if side < 0.0 else 5.75) + (i - 3) * 0.31, 1.7, 0.35) * _scale, Vector3(0.298, 3.9, 0.1) * _scale)
		Build.mesh(_arch, small.commit(), Vector3.ZERO, oak)
	var body := StaticBody3D.new()
	_arch.add_child(body)
	_wall = Build.collision(body, Build.box_shape(Vector3(HALF * 2.0 + 0.3, 6.0, 0.4) * _scale), Vector3(0, 2.4, HUNG + 0.15) * _scale)
	_wall.disabled = true
	_build_barrier(body)
	_swing()


## The far end of the archway is closed, so that a hard putt can't run on into the cathedral.
func _build_barrier(body: StaticBody3D) -> void:
	var wood := Build.material(Color("e9dfc6"))
	var dark := Build.material(Color("4a3320"))
	var at := Vector3(0, 0, BARRIER) * _scale
	Build.collision(body, Build.box_shape(Vector3(HALF * 2.0 + 1.2, 6.0, 0.4) * _scale), at + Vector3(0, 2.4, 0.2) * _scale)
	Build.mesh(_arch, Build.box_mesh(Vector3(HALF * 2.0, 0.62, 0.06) * _scale), at + Vector3(0, 0.62, 0) * _scale, wood)
	for side: float in [-1.0, 1.0]:
		Build.mesh(_arch, Build.box_mesh(Vector3(0.12, 1.3, 0.12) * _scale), at + Vector3(side * (HALF - 0.12), 0.5, 0.06) * _scale, dark)
	var words := Label3D.new()
	words.text = "NO GOLF IN\nTHE CATHEDRAL"
	words.font_size = 48
	words.pixel_size = 0.0085
	words.outline_size = 0
	words.line_spacing = -10
	words.modulate = Color("2c2018")
	words.double_sided = false
	words.position = at + Vector3(0, 0.62, -0.04) * _scale
	words.rotation.y = PI
	words.visibility_range_end = 90.0
	_arch.add_child(words)


static func _box(tool: SurfaceTool, at: Vector3, size: Vector3) -> void:
	tool.append_from(Build.box_mesh(size), 0, Transform3D(Basis.IDENTITY, at))


func _swing() -> void:
	var open := smoothstep(0.0, 1.0, _part)
	for i in _leaves.size():
		var side := -1.0 if i == 0 else 1.0
		_leaves[i].rotation.y = side * open * deg_to_rad(86.0)


func _physics_process(delta: float) -> void:
	if _arch == null:
		return
	var balls: Array[Ball] = []
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		balls.append(ball)
	var inside := false
	var wants := _taken >= 0.0 and _course.clock > _taken + 2.6
	for ball in balls:
		var there := _arch.to_local(ball.global_position)
		var going := _arch.global_basis.inverse() * ball.linear_velocity
		# Moved by hand, such as to another spot, isn't a putt.
		var jumped: bool = _last.has(ball) and ball.global_position.distance_to(_last[ball]) > 1.0 + ball.linear_velocity.length() * delta * 2.0
		_last[ball] = ball.global_position
		if (jumped or not _tee.has(ball)) and not ball.held:
			_tee[ball] = ball.global_position
		if not _went.has(ball) and _tee.has(ball) and not ball.held and ball.global_position.distance_to(_tee[ball]) > 2.0:
			_went[ball] = true
		if ball.held:
			continue
		var door := HUNG * _scale
		if absf(there.x) < HALF * _scale and there.z > door - 0.6 and there.z < 8.0 * _scale:
			inside = true
		elif absf(there.x) < 9.0 and going.z > 0.5 and there.z > door - NEAR - going.z * NOTICE and there.z < door:
			if not _slow:
				wants = true
				_reopen = _course.clock + 1.6
		# Straight back down the square, from whichever part of the door it hit.
		if _shut and absf(there.x) < (HALF + 0.1) * _scale and going.z > 1.0 and there.z + going.z * delta > door - 0.32 and there.z < door + 0.3 and there.y < 6.0 * _scale:
			_course.announce(self, &"thud", [there, going.z])
			var back := _arch.global_basis * Vector3(going.x + going.z * 0.18, 0.0, -going.z)
			back = back.normalized() * ball.linear_velocity.length() * KEEPS
			ball.linear_velocity = back + Vector3.UP * minf(1.5, going.z * 0.05)
			ball.angular_velocity = Vector3.UP.cross(back) / ball.RADIUS
	if not wants and _course.clock < _reopen:
		wants = true
	if inside:
		wants = false
	var was := _part
	_part = move_toward(_part, 0.0 if wants else 1.0, delta / (SHUTS if wants else 1.1))
	if was > 0.0 and _part == 0.0:
		_course.whoosh.emit(_arch.global_position)
	_shut = _part < 0.45
	if _wall.disabled == _shut:
		_wall.disabled = not _shut
	if _part != was:
		_swing()
	if _taken < 0.0 and _ready_for_imp(balls):
		_taken = _course.clock
		_course.announce(self, &"steal", [])


## Everyone has had their first putt, and it's over.
func _ready_for_imp(balls: Array[Ball]) -> bool:
	if balls.is_empty():
		return false
	var game := _course.get_parent() as Sandbox
	if game and game.game_round:
		# A ball that was only knocked off the tee hasn't had its go.
		for player in game.game_round.players:
			if player.done:
				continue
			if player.shots == 0 or not is_instance_valid(player.ball) or not player.ball.settled:
				return false
			if player == game.game_round.current() and game.state == Sandbox.State.ROLLING:
				return false
		return true
	for ball in balls:
		if not _went.has(ball):
			return false
		if not ball.held and not ball.settled:
			return false
	return true


func thud(at: Vector3, hard: float) -> void:
	if hard > 6.0:
		_course.boom.emit(_arch.to_global(at), false)


func steal() -> void:
	_imp.visible = true
	_banner.visible = false
	_said = 0
	var game := _course.get_parent() as Sandbox
	if game:
		_state = game.state
	_before = get_viewport().get_camera_3d()
	_camera = Camera3D.new()
	_camera.fov = 58
	_camera.far = _before.far if _before else 900.0
	add_child(_camera)
	_camera.make_current()


func _process(_delta: float) -> void:
	if _taken < 0.0 or not _imp.visible:
		return
	var now := _course.clock - _taken
	_put_imp(now)
	if _camera:
		_film(now)
		var played := false
		for ball: Ball in get_tree().get_nodes_in_group("balls"):
			played = played or (not ball.held and ball.linear_velocity.length() > 1.5 and now > 0.5)
		# Whoever's next can take the controller, or set their power, to skip it.
		var game := _course.get_parent() as Sandbox
		if game:
			game.hud.visible = false
			played = played or game.state != _state or game.slider > 0.0
		if now > OUT_AFTER or played:
			_stop_filming()
	if now > 1.4 and _said == 0:
		_said = 1
		_banner.visible = true
		_flags[1].visible = false
		_kit.say(_imp, "Stop me if you can!", 4.3)
	if now > float(ROUTE[-1][0]) and _said == 1:
		_said = 2
		_banner.visible = false
		_flags[0].visible = true
	if now > OUT_AFTER + 1.5:
		_imp.visible = false


func _stop_filming() -> void:
	if is_instance_valid(_before) and _camera.is_current():
		_before.make_current()
	var game := _course.get_parent() as Sandbox
	if game and not game.menu.visible:
		game.hud.visible = true
	_camera.queue_free()
	_camera = null


func _exit_tree() -> void:
	if _camera:
		_stop_filming()


func _spot(row: Array) -> Vector3:
	var at: Vector3 = _kit.place(_file, row[1], row[2], maxf(0.0, row[3]))
	if row[3] < 0.0:
		at.y = ROOF * _scale
	return at


func _put_imp(now: float) -> void:
	var last: Array = ROUTE[-1]
	if now >= float(last[0]):
		# Pleased with itself, behind the flag, then gone into the castle.
		var off := now - float(last[0])
		var end := _spot(last) + Vector3(-2.2, 0, -0.6)
		_imp.position = end + Vector3(-1.0, 0, -0.5) * maxf(0.0, off - 1.4) * 7.0 + Vector3.UP * absf(sin(off * 9.0)) * 0.7 * float(off < 1.3)
		_imp.rotation.y = lerp_angle(1.3, -1.9, clampf((off - 1.2) * 4.0, 0.0, 1.0))
		_imp_look.set_shader_parameter("stride", off * 14.0 if off > 1.4 else 0.0)
		return
	for i in ROUTE.size() - 1:
		var to: Array = ROUTE[i + 1]
		if now < float(to[0]):
			var from: Array = ROUTE[i]
			var part := (now - float(from[0])) / (float(to[0]) - float(from[0]))
			var a := _spot(from)
			var b := _spot(to)
			_imp.position = a.lerp(b, part) + Vector3.UP * float(to[4]) * _scale * sin(part * PI)
			var way := b - a
			var turn := atan2(way.x, way.z)
			if i == 0:
				# Grabs it, facing whoever has just been shut out.
				turn = -PI / 2.0
			_imp.rotation.y = lerp_angle(_imp.rotation.y, turn, 0.25)
			_imp_look.set_shader_parameter("stride", 0.0 if i == 0 else now * 17.0)
			return


func _film(now: float) -> void:
	var shot: Array = WATCH[0]
	for each: Array in WATCH:
		if now >= float(each[0]):
			shot = each
	_camera.position = _kit.place(_file, shot[1], shot[2], shot[3])
	var aim := _imp.position + Vector3.UP * 1.3 * _scale
	var way := (aim - _camera.position).normalized()
	_camera.look_at_from_position(_camera.position, _camera.position + way)
