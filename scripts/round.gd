class_name Round
extends Node
## A proper game for 1 to 12 players: one shot each in turn, on one or more holes.
## The sandbox still does the hitting. This decides whose ball it is, keeps the
## scores, and passes the controller on.

const COLORS: Array[Color] = [
	Color("fbfaf5"), Color("f0b429"), Color("5aa2e8"), Color("ee6fa8"),
	Color("62c274"), Color("a98be0"), Color("ef7d3c"), Color("4fd0c5"),
	Color("dd4b3e"), Color("b8d430"), Color("7b3f8f"), Color("2f4fa8")]
const MOST := 12
## How many of your goes start with a picture of the controls.
const LESSONS := 2
## How long to look at the ball once it has stopped, and at one that went in.
const LINGER := 1.0
const LINGER_IN := 3.0
## Something may never stop moving, so don't wait for the other balls forever.
const PATIENCE := 10.0
## Names are left off balls this close to the one being played, where they'd overlap.
const NAME_GAP := 1.6
## Balls on the tee are this far apart.
const TEE_GAP := 0.7


class Player:
	var name := ""
	var color := Color.WHITE
	## What the ball wears. Only for looks. See Ball.look.
	var look := {}
	## Where they are playing from. Empty is right here. See Guests.
	var device := ""
	var ball: Ball
	var tag: Label3D
	var shots := 0
	## How many times they have taken the controller this round.
	var goes := 0
	var thought := 0.0
	var panic := Sandbox.PANIC_TIME
	var yaw := 0.0
	var loft := 45.0
	## Where the ball last came to rest after a shot, and the last place that is
	## sure to still be there.
	var rest := {}
	var firm := {}
	## Whether it was put back at `rest` since then. If it goes again, that place is no good.
	var dumped := false
	var done := false
	var too_slow := false
	## One score for every hole finished.
	var scores: Array[int] = []
	## How many things they have smashed.
	var smashed := 0

	func total() -> int:
		var sum := 0
		for each in scores:
			sum += each
		return sum


var game: Sandbox
var players: Array[Player] = []
var holes: Array[String] = []
var hole := -1
var clock := true
var bump := true
## Whether the ball has been hit this turn.
var live := false
var now := 0

var _linger := 0.0
var _patience := 0.0
var _before := ""
var _last_page := false


## `options` has the names, one per player, the holes as course files, and whether
## there is a clock and balls bump into each other. `looks` can have one dictionary
## per player, for how the ball looks. Its "color" is used for the name as well.
## `devices` says where each of them is playing from.
func begin(on: Sandbox, options: Dictionary) -> void:
	game = on
	clock = options.get("clock", true)
	bump = options.get("bump", true)
	holes.assign(options.holes)
	_before = game.files.current
	for i in (options.names as Array).size():
		var player := Player.new()
		player.name = options.names[i]
		var looks: Array = options.get("looks", [])
		if i < looks.size():
			player.look = looks[i]
		var devices: Array = options.get("devices", [])
		if i < devices.size():
			player.device = str(devices[i])
		player.color = Color(player.look.get("color", COLORS[i]))
		players.append(player)
	next_hole()


## Puts everything back the way it was for testing.
func clear() -> void:
	for player in players:
		_remove(player)
	game.files.open_course(_before)


func _remove(player: Player) -> void:
	for node: Node in [player.ball, player.tag]:
		if is_instance_valid(node):
			node.queue_free()


# --- Holes ---------------------------------------------------------------

func next_hole() -> void:
	hole += 1
	if hole >= holes.size():
		_results()
		return
	hide_board()
	game.files.open_course(holes[hole], false)
	game.rebuild_course()
	live = false
	# Whoever starts changes every hole.
	now = hole % players.size()
	for player in players:
		_remove(player)
		player.shots = 0
		player.thought = 0.0
		player.panic = Sandbox.PANIC_TIME
		player.done = false
		player.too_slow = false
		_new_ball(player)
	game.ball = players[now].ball
	game.state = Sandbox.State.WATCHING
	_linger = INF
	# New pieces join the physics on the next step.
	for i in 2:
		await get_tree().physics_frame
		# Somebody left in the meantime.
		if not is_inside_tree():
			return
	_tee_off()
	_give_turn(now, false)
	game.start_tour("Hole %d of %d" % [hole + 1, holes.size()])


func _new_ball(player: Player) -> void:
	var made := Ball.new()
	made.color = player.color
	made.look = player.look
	game.add_child(made)
	# Not in the middle of the world, which can be off the course.
	made.global_position = game.course.spot(0).at
	made.hold()
	made.impacted.connect(func(strength: float) -> void:
		if game.ball == made:
			game._on_impact(strength))
	if not bump:
		for other in players:
			if other != player and is_instance_valid(other.ball) and not other.ball.is_queued_for_deletion():
				made.add_collision_exception_with(other.ball)
	player.ball = made
	player.tag = Build.label(game, Vector3.ZERO, player.name, 40)
	player.tag.modulate = player.color
	player.tag.font = MenuStyle.font(700)
	# The same size however far away the ball is.
	player.tag.fixed_size = true
	player.tag.pixel_size = 0.0007
	game.ball_made.emit(made)


## Lines the balls up around the tee, with whoever goes first at the front.
func _tee_off() -> void:
	var tee := game.course.spot(0)
	var turn := deg_to_rad(float(tee.yaw))
	var up := game.course.up_at(tee.at)
	var level := Planet.facing(up)
	var places: Array[Vector3] = []
	for row in 4:
		for across: float in [0.0, -1.0, 1.0, -2.0, 2.0]:
			var at: Vector3 = tee.at + level * Vector3(across, 0, row).rotated(Vector3.UP, turn) * TEE_GAP
			var ground := game._ground_below(at + up * 0.5, up, 1.5)
			if not ground.is_empty() and ground.normal.dot(up) > 0.95 and not game._blocked(at + up * 0.1):
				places.append(ground.position + ground.normal * (Ball.RADIUS + 0.02))
	for i in players.size():
		var player := players[(now + i) % players.size()]
		# With no room left, drop the rest in on top.
		var at: Vector3 = places[i] if i < places.size() else tee.at + up * 0.4 * (i + 1)
		player.ball.place(at, up)
		player.yaw = tee.yaw
		player.loft = 45.0
		player.rest = {"at": at, "up": player.ball.up, "north": player.ball.north, "yaw": player.yaw}
		player.firm = player.rest
		player.dumped = false


# --- Turns ---------------------------------------------------------------

func current() -> Player:
	return players[now]


## `again` is for when nobody else is left, so there is no controller to pass on.
func _give_turn(index: int, again: bool) -> void:
	now = index
	live = false
	var player := players[now]
	game.ball = player.ball
	game.shots = player.shots
	game.thought = player.thought
	game.panic = player.panic
	game.timed_out = false
	game.aim_yaw = player.yaw
	game.loft = player.loft
	game.slider = 0.0
	game._before = {}
	game._firm = player.firm
	game._lost_since_hit = true
	game._last_numbers = ""
	game._aimed = false
	game.camera.orbit = 0.0
	game.camera.snap_to(player.ball.global_position)
	if player.ball.planet:
		game.camera.settle_behind(player.ball)
	game.state = Sandbox.State.AIMING if again else Sandbox.State.PASSING
	var moved := player.ball.global_position.distance_to(player.rest.at)
	# On a planet that turns it always has.
	if moved > 1.0 and not again and not player.ball.planet:
		game.hud.toast("Your ball moved %d m while you waited. No charge." % maxi(1, roundi(moved)), 3.5)


## The player has the controller and is ready to go.
func ready_up() -> void:
	current().goes += 1
	game.state = Sandbox.State.AIMING


## The ball has stopped, or gone back after being lost.
func shot_done() -> void:
	live = false
	game.state = Sandbox.State.WATCHING
	_linger = LINGER
	_patience = PATIENCE


## A ball went in, whoever's go it is.
func holed(which: Ball) -> void:
	var player := _owner(which)
	if player == null or player.done:
		return
	var mine := player == current()
	if mine:
		player.shots = game.shots
	game.ball_holed.emit(player.look, which.global_position, which.up)
	_finish(player)
	game.sounds.cup(player.shots)
	game.crowd.holed(player.shots, mine)
	game._rumble(0.6, 0.5)
	if game.state in [Sandbox.State.AIMING, Sandbox.State.PASSING] and not mine:
		# Somebody is busy, so don't cover up their power.
		game.hud.toast("%s is in, for %d. It wasn't even their go." % [player.name, player.shots], 4.0)
	else:
		_tell(player, Verdicts.score(player.shots), Verdicts.holed(player.shots, mine and live))
	if mine:
		_end_mine()


## The current player ran out of time altogether. The strokes are already added.
func out_of_time() -> void:
	var player := current()
	player.shots = game.shots
	player.too_slow = true
	_finish(player)
	_tell(player, "Out on %d" % player.shots, "Too slow. That's %d extra, for thinking." % Sandbox.TOO_SLOW)
	_end_mine()


func _tell(player: Player, headline: String, line: String) -> void:
	var next := ""
	for i in range(1, players.size() + 1):
		var after := players[(now + i) % players.size()]
		if not after.done:
			next = after.name
			break
	game.hud.toast("", 0.0)
	game.hud.turn.tell({"name": player.name, "color": player.color, "headline": headline, "line": line, "next": next})


func _finish(player: Player) -> void:
	player.done = true
	player.scores.append(player.shots)
	var from := player.ball.global_position
	player.ball.leave_play()
	var ride := _ride()
	if ride:
		ride.call("board", player.color, from)
	player.tag.visible = false


func _end_mine() -> void:
	live = false
	game.state = Sandbox.State.HOLED
	_linger = LINGER_IN
	_patience = PATIENCE


## A ball was lost without its owner having just hit it, so it costs nothing.
func lost_for_free(which: Ball) -> void:
	var player := _owner(which)
	if player == null or player.done:
		return
	var back := player.rest
	if player.dumped or game._ground_below(back.at, back.up, 3.0).is_empty():
		back = player.firm
	player.dumped = true
	which.place(back.at, back.up, back.get("north", Vector3.ZERO))
	if which.planet:
		player.yaw = back.get("yaw", player.yaw)
	game.hud.toast("%s got dumped off the course. That one's free." % player.name, 3.0)
	if player == current() and game.state == Sandbox.State.ROLLING:
		game.state = Sandbox.State.AIMING


func _owner(which: Ball) -> Player:
	for player in players:
		if player.ball == which:
			return player
	return null


## Every ball still being played.
func balls() -> Array[Ball]:
	var all: Array[Ball] = []
	for player in players:
		if not player.done and is_instance_valid(player.ball):
			all.append(player.ball)
	return all


func smashed() -> void:
	if live or game.state == Sandbox.State.WATCHING:
		current().smashed += 1


func _physics_process(delta: float) -> void:
	if game.menu.active or not game.state in [Sandbox.State.WATCHING, Sandbox.State.HOLED]:
		return
	_linger -= delta
	_patience -= delta
	if _linger > 0.0:
		return
	if _patience > 0.0:
		for ball in balls():
			if not ball.settled:
				return
	_next_turn()


func _next_turn() -> void:
	var player := current()
	if not player.done:
		player.shots = game.shots
		player.thought = game.thought
		player.panic = game.panic
		player.firm = game._firm
		player.rest = {"at": player.ball.global_position, "up": player.ball.up, "north": player.ball.north, "yaw": game.aim_yaw}
		player.dumped = false
	player.yaw = game.aim_yaw
	player.loft = game.loft
	for i in range(1, players.size() + 1):
		var index := (now + i) % players.size()
		if not players[index].done:
			_give_turn(index, index == now)
			return
	_scoreboard()


func _process(_delta: float) -> void:
	for player in players:
		if is_instance_valid(player.tag) and is_instance_valid(player.ball):
			# Not while the controller changes hands either: that is about one name only.
			player.tag.visible = not player.done and not game.state in [Sandbox.State.BOARD, Sandbox.State.PASSING] \
				and player.ball.global_position.distance_to(game.ball.global_position) > NAME_GAP
			player.tag.global_position = player.ball.global_position + player.ball.up * 0.9


# --- Scores --------------------------------------------------------------

## What the corner of the screen shows: name, color, shots here, total, whose go.
func rows() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	for player in players:
		var here := game.shots if player == current() and not player.done else player.shots
		all.append({
			"name": player.name, "color": player.color, "shots": here,
			"total": player.total() + (0 if player.done else here),
			"look": _look(player), "now": player == current(), "done": player.done, "slow": player.too_slow})
	return all


func _look(player: Player) -> Dictionary:
	var look := Looks.whole(player.look, players.find(player))
	look.color = player.color
	return look


## Best first. Players on the same total keep the order they were entered in.
func standings() -> Array[Player]:
	var order: Array[Player] = []
	for player in players:
		var at := order.size()
		while at > 0 and order[at - 1].total() > player.total():
			at -= 1
		order.insert(at, player)
	return order


func _table() -> Array:
	var head := [""]
	for i in hole + 1:
		if i < holes.size():
			head.append("Hole %d" % (i + 1))
	head.append("Total")
	var table := [head]
	for player in standings():
		var line := [player.name]
		for score in player.scores:
			line.append(str(score))
		line.append(str(player.total()))
		table.append(line)
	return table


func _board_colors() -> Array[Color]:
	var colors: Array[Color] = []
	for player in standings():
		colors.append(player.color)
	return colors


## The hole that was just played, as plain data to save, send or show. Best first.
## `place` is shared by everyone on the same total, and counts from 1.
func record() -> Dictionary:
	var order := standings()
	var all: Array[Dictionary] = []
	for player in order:
		var place := 1
		for other in order:
			if other.total() < player.total():
				place += 1
		all.append({
			"player": players.find(player), "name": player.name, "color": player.color.to_html(false),
			"shots": player.scores[-1], "too_slow": player.too_slow, "scores": player.scores.duplicate(),
			"total": player.total(), "smashed": player.smashed, "place": place})
	return {
		"course": holes[hole], "title": game.files.title(holes[hole]),
		"hole": hole + 1, "holes": holes.size(), "players": all}


func hide_board() -> void:
	game.hud.hide_board()
	if game.score_screen:
		game.score_screen.close()


func _scoreboard() -> void:
	game.hud.clear()
	game.state = Sandbox.State.BOARD
	_last_page = false
	var record_now := record()
	game.hole_finished.emit(record_now)
	game._start_ahead(_ride())
	if hole == holes.size() - 1:
		var ride := _ride()
		if ride:
			game.set_off(ride, "", "", _off_home)
		else:
			_results()
		return
	if game.score_screen:
		game.score_screen.show_hole(record_now)
		return
	game.hud.show_board("Hole %d of %d" % [hole + 1, holes.size()], _table(), _board_colors(), "")


## What takes everyone on from here, if the course has anything that goes there.
func _ride() -> Node:
	return Ride.find(game.course, holes[hole + 1] if hole + 1 < holes.size() else "")


func _off_home() -> void:
	game.ride.stop(game.camera)
	game.hud.visible = true
	_results()


func _results() -> void:
	game.state = Sandbox.State.BOARD
	_last_page = true
	var record_now := record()
	game.round_finished.emit(record_now)
	if game.score_screen:
		game.score_screen.show_final(record_now)
		return
	game.hud.show_board("Final scores", _table(), _board_colors(), Verdicts.write(standings()))


## The button that moves the scoreboard on.
func carry_on() -> void:
	if _last_page:
		game.end_round()
		return
	var ride := _ride()
	if ride:
		hide_board()
		var next := "Hole %d of %d" % [hole + 2, holes.size()]
		game.set_off(ride, game.files.title(holes[hole + 1]), next, next_hole)
	else:
		next_hole()


func board_hint() -> String:
	return "for the main menu" if _last_page else "for the next hole"
