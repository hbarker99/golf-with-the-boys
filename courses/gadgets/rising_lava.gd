extends Node3D
## The lava at the bottom of the volcano. It comes up a notch every time everyone has
## had a shot. A ball it reaches costs a stroke, and is coughed up onto the road just
## above the lava, so nobody is ever left behind. It stays below whoever is furthest up.
##
## `at` is the middle of the lava at the start. It rises `notch` metres at a time after
## the first `grace` shots, and stops at `top`. `road` has the points [x, y, z] of the
## road, `radius` is how wide the lava is at the bottom, and `narrows` how many metres
## less for every metre up.

const PACE := 1.2
## How far under the leader's ball it stays.
const MERCY := 3.0
## How far above the lava it coughs you up.
const DRY := 1.0
const FLIGHT := 1.1

var _course: Course
var _road: Array[Vector3] = []
var _bottom := 0.0
var _notch := 1.4
var _grace := 2
var _top := 30.0
var _radius := 60.0
var _narrows := 0.7
var _lava: Hazards.Lava
var _round: CylinderShape3D
var _sheet: MeshInstance3D
var _flying: Array[Dictionary] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_bottom = piece.position.y
	_notch = piece.number("notch", 1.4)
	_grace = int(piece.number("grace", 2))
	_top = piece.number("top", 30.0)
	_radius = piece.number("radius", 60.0)
	_narrows = piece.number("narrows", 0.7)
	for each: Array in piece.data.get("road", []):
		_road.append(Vector3(each[0], each[1], each[2]))
	_lava = Hazards.Lava.new()
	_lava.course = _course
	_lava.deep = 40.0
	add_child(_lava)
	_round = CylinderShape3D.new()
	_round.height = _lava.deep
	Build.collision(_lava, _round, Vector3.DOWN * _lava.deep / 2.0)
	_sheet = Build.mesh(_lava, Build.cylinder_mesh(1.0, 0.02), Vector3.ZERO, Hazards.Lava.look())
	_fit()


func level() -> float:
	return _bottom + _lava.position.y


func _fit() -> void:
	var wide := _radius - _narrows * _lava.position.y
	_lava.radius = wide
	_round.radius = wide
	_sheet.scale = Vector3(wide, 1, wide)


func _game() -> Sandbox:
	return _course.get_parent() as Sandbox


## How many shots everyone who is still playing has had.
func _turns(game: Sandbox) -> int:
	if game.game_round == null:
		return game.shots
	var fewest := 1000
	for player in game.game_round.players:
		if not player.done:
			fewest = mini(fewest, player.shots)
	return fewest


func _wanted(game: Sandbox) -> float:
	var turns := _turns(game)
	if turns >= 1000:
		return level()
	var want := minf(_top, _bottom + _notch * maxi(0, turns - _grace))
	if game.game_round:
		var leader := -INF
		for player in game.game_round.players:
			if not player.done and is_instance_valid(player.ball):
				leader = maxf(leader, player.ball.global_position.y)
		want = minf(want, leader - MERCY)
		# Never back down while a game is on.
		want = maxf(want, level())
	return maxf(want, _bottom)


func _physics_process(delta: float) -> void:
	_fly(delta)
	var game := _game()
	if game == null or not game.state in [Sandbox.State.AIMING, Sandbox.State.PASSING]:
		return
	var want := _wanted(game)
	if is_equal_approx(want, level()):
		return
	var next := move_toward(level(), want, PACE * delta * (12.0 if want < level() else 1.0))
	if want > level():
		_catch(game, next, want)
	_lava.position.y = next - _bottom
	_fit()


## The road just above the lava: a place to put a ball.
func _dry_spot(above: float) -> Vector3:
	for at in _road:
		if at.y > above + DRY:
			return at + Vector3.UP * (Ball.RADIUS + 0.05)
	return _road[-1] + Vector3.UP * (Ball.RADIUS + 0.05)


func _catch(game: Sandbox, next: float, want: float) -> void:
	var balls: Array = game.game_round.balls() if game.game_round else [game.ball]
	for ball: Ball in balls:
		if ball.held or ball.global_position.y - Ball.RADIUS - 0.1 > next:
			continue
		_cough_up(game, ball, want)
	# Nowhere that has gone under is any good to go back to either.
	var spot := {"at": _dry_spot(want), "up": Vector3.UP}
	if not game._firm.is_empty() and game._firm.at.y < want + 0.3:
		game._firm = game._firm.merged(spot, true)
	if game.game_round:
		for player in game.game_round.players:
			if not player.firm.is_empty() and player.firm.at.y < want + 0.3:
				player.firm = spot


func _cough_up(game: Sandbox, ball: Ball, want: float) -> void:
	var to := _dry_spot(want)
	# Side by side, if it gets several at once.
	var side := Vector3(to.x, 0, to.z).normalized()
	to += side * 0.8 * (_flying.size() - 1.0)
	_flying.append({"ball": ball, "from": ball.global_position, "to": to, "time": 0.0})
	ball.hold()
	var who := ""
	if game.game_round:
		for player in game.game_round.players:
			if player.ball == ball:
				who = player.name
				player.rest = {"at": to, "up": Vector3.UP}
				player.dumped = false
				if player != game.game_round.current():
					player.shots += 1
	if ball == game.ball:
		game.shots += 1
	game.hud.toast("The lava caught %s. One stroke, and it coughs you up." % (who if who else "you"), 4.0)
	_course.whoosh.emit(ball.global_position)


func _fly(delta: float) -> void:
	for each in _flying.duplicate():
		var ball: Variant = each.ball
		if not is_instance_valid(ball) or not ball.held:
			_flying.erase(each)
			continue
		each.time += delta
		var part: float = minf(each.time / FLIGHT, 1.0)
		ball.global_position = (each.from as Vector3).lerp(each.to, part) + Vector3.UP * sin(part * PI) * 5.0
		if part >= 1.0:
			_flying.erase(each)
			ball.place(each.to)
