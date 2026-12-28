class_name Crowd
extends RefCounted
## Decides what the crowd makes of a shot, and when. Going by where the ball is about to go,
## it groans as the ball slides past the cup, not once it has stopped. `Sounds` plays the clips.

## How often it looks ahead, in physics steps, and how far, in seconds. On the ground it only
## looks when a cup is within reach.
const EVERY := 6
const AHEAD := 1.5
const REACH := 30.0
## A near miss passes the middle of the cup this close, and no faster than this.
const NEAR := 1.3
const NEAR_SPEED := 4.0
## So near and so slow that everybody has to say something.
const AGONY := 1.0
const AGONY_SPEED := 1.8
## Shorter putts than this get no reaction to a near miss.
const TAP_IN := 2.0
## The "ohh" starts this long before the ball goes by, or before it dies next to the cup.
const PASSING := 0.1
const DYING := 0.35
## On the very edge of the cup nobody can tell, so they wait until it is past.
const ON_THE_EDGE := 0.8
## From here on the plan is fixed, as nothing changes that quickly.
const COMMIT := 0.12
## A groan is for a putt from this close that runs on further than it started.
const SHORT_PUTT := 8.0
const LONG_PUTT := 25.0

var game: Sandbox
## Whether they are done with this shot, and what they are about to say.
var spoke := true
var plan := ""
var due := 0.0
var _from := INF
var _nearest := INF
var _steps := 0
var _sure := false
## One throw for the whole shot. Asking again at every look would make every chance a certainty.
var _luck := 1.0


func _init(sandbox: Sandbox) -> void:
	game = sandbox


## Nothing more until the next hit.
func forget() -> void:
	spoke = true
	plan = ""
	_from = INF
	_nearest = INF
	_luck = 1.0


func hit() -> void:
	forget()
	spoke = false
	_from = _to_cup()
	_nearest = _from
	_steps = 0
	_luck = randf()


## Every physics step while the ball is on its way.
func step(delta: float) -> void:
	var ball := game.ball
	if spoke or ball.held:
		return
	if ball.planet or ball.wet or ball.up.y < 0.9:
		_as_it_comes()
		return
	if plan:
		due -= delta
		if due <= 0.0:
			_say()
			return
		if due < COMMIT:
			return
	_steps += 1
	if _steps % EVERY == 0 and (ball.flying() or _to_cup() < REACH):
		_think(Foresight.look(ball, _cups(), AHEAD, _is_lost))


## The ball has gone, and nobody saw it coming, such as in the lava.
func lost() -> void:
	if not spoke and _luck < 0.4 and game.sounds.rested():
		game.sounds.crowd("crowd-oof")
	forget()


func holed(taken: int, mine: bool) -> void:
	var from := _from
	if mine:
		forget()
	if taken == 1:
		game.sounds.crowd("crowd-wild", 1.0, 0.25)
	elif taken >= Sounds.MANY:
		# After the last of the four glum notes.
		game.sounds.crowd("crowd-clap", 0.6, 2.4)
	elif mine and from > LONG_PUTT and from < INF:
		game.sounds.crowd("crowd-cheer", 0.6, 0.1)


func _think(seen: Dictionary) -> void:
	if seen.end == "falls" and game.ball.flying() and game.ball.linear_velocity.y < 0.0:
		_plan("crowd-oof", 0.0, 0.4)
		return
	# Already on its way out: what was planned as it went by still holds.
	if seen.near_at <= Foresight.STEP * 2.0:
		return
	plan = ""
	if seen.end == "in" or _from < TAP_IN or game.ball.flying():
		return
	var dying: bool = seen.near_speed < 0.6
	if seen.near < NEAR and seen.near_speed < NEAR_SPEED:
		var agony: bool = seen.near < AGONY and seen.near_speed < AGONY_SPEED
		var lead := DYING if dying else -0.12 if seen.near < ON_THE_EDGE else PASSING
		_plan("crowd-miss", seen.near_at - lead, 1.0 if agony else 0.35)
	elif not dying and _from < SHORT_PUTT and seen.near < 3.0 and seen.rests + seen.left > maxf(3.0, _from):
		_plan("crowd-groan", seen.near_at + 0.3, 0.35)


func _plan(what: String, wait: float, chance: float) -> void:
	_sure = chance >= 1.0
	if _luck < chance:
		plan = what
		due = wait


func _say() -> void:
	var what := plan
	plan = ""
	# It dropped after all.
	if what != "crowd-oof" and _in_the_hole():
		return
	spoke = true
	if _sure:
		# Even then, not two shots running.
		if game.sounds.rested(1):
			game.sounds.crowd(what)
	elif game.sounds.rested():
		game.sounds.crowd(what)


## On planets and under water there is no looking ahead, so go by what the ball has just done.
func _as_it_comes() -> void:
	var now := _to_cup()
	if now < _nearest:
		_nearest = now
	elif now > _nearest + 0.08 and _nearest < NEAR and _from > TAP_IN:
		var speed := game.ball.rest_speed
		if game.ball.grounded and speed < NEAR_SPEED:
			_plan("crowd-miss", 0.0, 1.0 if _nearest < AGONY and speed < AGONY_SPEED else 0.35)
			if plan:
				_say()
		_nearest = -INF


func _in_the_hole() -> bool:
	var ball := game.ball
	return _cups().any(func(cup: Vector3) -> bool:
		var off := ball.global_position - cup
		return off.slide(ball.up).length() < 0.7 and off.dot(ball.up) < Ball.RADIUS - 0.04)


func _is_lost(at: Vector3) -> bool:
	return game.is_out(at)


## The middle of every hole, level with its green. A gadget with a hole of its own says where
## with a function called `cups`. None on a course where nothing does.
func _cups() -> Array[Vector3]:
	var found: Array[Vector3] = []
	for piece: Variant in game.course.pieces.values():
		if not is_instance_valid(piece):
			continue
		if piece.data.get("type") == "green":
			var where: Array = piece.data.get("cup", [0, 0])
			found.append(piece.to_global(Vector3(where[0], piece.data.get("size", [0, 0, 0])[1], where[1])))
		for part: Node in piece.get_children():
			if part.has_method("cups"):
				found.append_array(part.call("cups"))
	return found


func _to_cup() -> float:
	var nearest := INF
	for cup in _cups():
		nearest = minf(nearest, game.ball.global_position.distance_to(cup))
	return nearest
