extends Node3D
## The wrong flag. It glows, it is nearer than the right one, and it sways very slightly,
## because it is the lure of an anglerfish. A ball that gets near it is eaten, which costs
## a stroke, and then spat out further along. `places` are where it might be this time, one
## line each: [flag x, y, z, yaw in degrees it faces, spits to x, y, z]. It picks one
## for each game. `reach` is how near the flag is too near.

const BITES := 0.55
const CHEWS := 1.7

var _course: Course
var _lob: GDScript
var _reach := 2.6
var _to := Vector3.ZERO
var _fish: Node3D
var _jaw: Node3D
var _top: Node3D
var _flag: Node3D
var _rod: Array[MeshInstance3D] = []
var _time := -1.0
var _eaten: Array[Ball] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_lob = _course.gadget("lob.gd")
	_reach = piece.number("reach", 2.6)
	var places: Array = piece.data.get("places", [])
	var line: Array = places[_course.dice.randi() % places.size()]
	position = Vector3(line[0], line[1], line[2]) - piece.position
	rotation.y = deg_to_rad(line[3])
	_to = Vector3(line[4], line[5], line[6])
	_flag = Node3D.new()
	add_child(_flag)
	# The same flag as the real one, so that only the swaying gives it away.
	Build.mesh(_flag, Build.cylinder_mesh(0.05, 4.0), Vector3.UP * 1.6, Build.material(Color("f4f4f0"), 0.7))
	Build.mesh(_flag, Build.box_mesh(Vector3(1.3, 0.8, 0.05)), Vector3(0.7, 3.2, 0), Build.material(Color("ffb36b"), 1.6))
	Build.mesh(self, Build.cylinder_mesh(0.7, 0.02), Vector3.UP * 0.012, Build.material(Color("14121a")))
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc890")
	glow.light_energy = 1.6
	glow.omni_range = 9.0
	glow.position = Vector3(0, 3.0, 1.6)
	add_child(glow)
	_build_fish()


func _build_fish() -> void:
	var skin := Build.material(Color("5d3f86"))
	var red := Build.material(Color("7c1426"))
	var tooth := Build.material(Color("efe9d5"))
	_fish = Node3D.new()
	add_child(_fish)
	# It comes from behind the flag, mouth towards you, which is +z.
	_top = Node3D.new()
	_jaw = Node3D.new()
	for part: Node3D in [_top, _jaw]:
		part.position = Vector3(0, 0, -4.2)
		_fish.add_child(part)
	for half: Array in [[_top, 1.0], [_jaw, -1.0]]:
		var shell := SphereMesh.new()
		shell.radius = 3.6
		shell.height = 3.6
		shell.is_hemisphere = true
		var skull := Build.mesh(half[0], shell, Vector3(0, 0, 0.6), skin)
		skull.scale = Vector3(1, half[1] * 0.95, 1.25)
		if half[1] < 0.0:
			# Turned over rather than mirrored, so that it isn't inside out.
			skull.scale = Vector3(1, 0.95, 1.25)
			skull.rotation.z = PI
		var inside := Build.mesh(half[0], Build.cylinder_mesh(3.4, 0.05), Vector3(0, 0, 0.6), red)
		inside.scale.z = 1.25
		for i in 11:
			var angle := PI * (i + 0.5) / 11.0
			var fang := Build.mesh(half[0], Build.cylinder_mesh(0.02 if half[1] > 0 else 0.22, 0.8, 0.22 if half[1] > 0 else 0.02),
				Vector3(cos(angle) * 3.2, -0.35 * half[1], 0.6 + sin(angle) * 4.0), tooth)
			fang.scale.y = 0.8 + 0.5 * (i % 2)
	for side: float in [-1.0, 1.0]:
		Build.mesh(_top, Build.sphere_mesh(0.8), Vector3(side * 1.9, 2.7, 2.2), Build.material(Color("f5f0dc"), 0.25))
		Build.mesh(_top, Build.sphere_mesh(0.34), Vector3(side * 1.8, 2.9, 2.88), Build.material(Color("0c0a12")))
	var tail := Build.mesh(_top, Build.cylinder_mesh(1.4, 3.4, 0.1), Vector3(0, 0, -4.8), skin)
	tail.rotation.x = -PI / 2.0
	tail.scale.x = 0.4
	for i in 8:
		_rod.append(Build.mesh(self, Build.cylinder_mesh(0.09 - 0.006 * i, 1.0), Vector3.ZERO, skin))
	_fish.position = _hidden_place()
	_open(0.75)


func _hidden_place() -> Vector3:
	return Vector3(0, -4.6, -2.2)


func _open(part: float) -> void:
	_top.rotation.x = -part * 0.75
	_jaw.rotation.x = part * 0.55


func _physics_process(delta: float) -> void:
	if _time < 0.0:
		for ball: Ball in get_tree().get_nodes_in_group("balls"):
			var at := to_local(ball.global_position)
			if not ball.held and Vector2(at.x, at.z).length() < _reach and absf(at.y) < 2.5:
				_course.announce(self, &"eat")
				break
	else:
		_time += delta
	var sway := sin(_course.clock * 1.1) * 0.045 + sin(_course.clock * 1.73) * 0.02
	_flag.rotation.z = sway
	_flag.rotation.x = sway * 0.6
	var up := 0.0
	var gape := 0.75 + 0.08 * sin(_course.clock * 0.8)
	if _time >= 0.0:
		up = smoothstep(0.0, BITES, _time) * (1.0 - smoothstep(CHEWS + 0.5, CHEWS + 2.2, _time))
		gape = lerpf(1.25, 0.12, smoothstep(BITES * 0.55, BITES, _time))
		if _time > BITES and _time < CHEWS - 0.3:
			gape += 0.14 * absf(sin(_time * 11.0))
		if _time > CHEWS - 0.3:
			gape = lerpf(gape, 1.1, smoothstep(CHEWS - 0.3, CHEWS, _time) * (1.0 - smoothstep(CHEWS + 0.4, CHEWS + 1.0, _time)))
		if _time > BITES * 0.6 and _eaten.is_empty() and _time < CHEWS:
			_swallow()
		if _time > CHEWS and not _eaten.is_empty():
			_spit()
		if _time > CHEWS + 2.4:
			_time = -1.0
	_fish.position = _hidden_place().lerp(Vector3(0, 0.5, 0.6), up)
	_open(gape)
	_flag.visible = up < 0.8
	_bend_rod()


## The rod goes from the top of its head, up and over to the top of the flag.
func _bend_rod() -> void:
	var from: Vector3 = _fish.position + Vector3(0, 3.2, -3.8)
	var to := _flag.transform * Vector3(0, 3.6, 0)
	var over := (from + to) / 2.0 + Vector3(0, 5.0, -1.5)
	var last := from
	for i in _rod.size():
		var part := (i + 1.0) / _rod.size()
		var next := from.lerp(over, part).lerp(over.lerp(to, part), part)
		_rod[i].position = (last + next) / 2.0
		_rod[i].basis = Basis(Quaternion(Vector3.UP, (next - last).normalized())).scaled_local(Vector3(1, last.distance_to(next), 1))
		last = next


func eat() -> void:
	_time = 0.0
	_course.whoosh.emit(global_position)


func _swallow() -> void:
	var game := _game()
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var at := to_local(ball.global_position)
		if ball.held or Vector2(at.x, at.z).length() > _reach + 1.4 or absf(at.y) > 3.0:
			continue
		ball.hold()
		ball.visible = false
		_eaten.append(ball)
		if game:
			_charge(game, ball)
	_course.boom.emit(global_position, false)


func _game() -> Sandbox:
	return _course.get_parent() as Sandbox


func _charge(game: Sandbox, ball: Ball) -> void:
	var who := "you"
	if game.game_round:
		for player in game.game_round.players:
			if player.ball == ball:
				who = player.name
				if player != game.game_round.current():
					player.shots += 1
	if ball == game.ball:
		game.shots += 1
	game.hud.toast("That was not the flag. It ate %s. One stroke." % who, 4.0)


func _spit() -> void:
	var from := to_global(Vector3(0, 2.0, 1.0))
	for i in _eaten.size():
		var ball := _eaten[i]
		if is_instance_valid(ball) and ball.held:
			ball.visible = true
			ball.global_position = from
			ball.release(_lob.through_water(from, _to + Vector3(i % 2, 0, i / 2) * 0.5, 2.0))
	_eaten.clear()
	_course.cannon_fired.emit(from)
