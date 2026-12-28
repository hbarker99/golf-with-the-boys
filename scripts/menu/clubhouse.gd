class_name Clubhouse
extends Node
## Joins the menus to the game: pays coins, keeps the scores, dresses the balls and
## throws the parties. Everything here only looks and listens. Nothing it does can
## change where a ball goes.

## A party is made for a ball one metre big. The one being played with is smaller.
const PARTY := 0.4
## The course is drawn at most this many lines high, and stretched if the window has more.
## On a sharp laptop screen that saves a quarter of the time and hardly shows. Words and
## menus stay as sharp as the screen.
const LINES := 1350.0

var game: Sandbox
var purse: Purse
var scores := ScoreScreen.new()

var _bits := Bits.new()
var _round := 0
var _turn := [-1, ""]
var _here: Array = []


## Call once the menu is there, before it opens.
func begin(on: Sandbox) -> void:
	game = on
	purse = game.menu.purse
	add_child(_bits)
	scores.purse = purse
	scores.menu = game.menu
	add_child(scores)
	game.score_screen = scores
	game.ball_made.connect(_dress)
	game.ball_holed.connect(func(look: Dictionary, at: Vector3, up: Vector3) -> void:
		Looks.party(_bits, _whole(look), at, up, PARTY))
	game.hole_finished.connect(_pay)
	game.menu.looks_changed.connect(_change_clothes)
	game.menu.settings_changed.connect(_settle)
	game.menu.guests.changed.connect(_count_devices)
	_change_clothes()
	get_tree().root.size_changed.connect(_fit)
	_settle()


func _process(_delta: float) -> void:
	var turn := [game.turn_now(), game.turn_device()]
	if turn != _turn:
		_turn = turn
		game.turn_changed.emit(turn[0], turn[1])


## Nobody's game stops because somebody's internet did.
func _count_devices() -> void:
	var now := game.menu.guests.devices()
	if game.game_round:
		for player in game.game_round.players:
			if player.device in _here and not player.device in now:
				game.hud.toast("%s dropped out. Play for them here until they're back." % player.name, 5.0)
				break
			if player.device in now and not player.device in _here:
				game.hud.toast("%s is back." % player.name, 3.0)
				break
	_here = now


func _whole(look: Dictionary) -> Dictionary:
	return Looks.whole(look if not look.is_empty() else purse.looks[0])


func _dress(ball: Ball) -> void:
	Costume.put_on(ball, _whole(ball.look), _bits)


## Alone, your ball changes as you change it. In a round it waits for the next one.
func _change_clothes() -> void:
	game.practice_look = purse.looks[0]
	if game.game_round == null and is_instance_valid(game.ball):
		game.ball.look = game.practice_look
		_dress(game.ball)


func _pay(record: Dictionary) -> void:
	if int(record.hole) == 1 or _round == 0:
		_round = int(Time.get_unix_time_from_system())
		# Two short rounds could end in the same second.
		if not purse.holes.is_empty():
			_round = maxi(_round, int(purse.holes[-1].round) + 1)
		scores.paid_in_all = 0
	scores.paid = purse.finish_hole(record, _round)
	scores.paid_in_all += scores.paid


func _settle() -> void:
	var volume: int = purse.settings.volume
	AudioServer.set_bus_mute(0, volume == 0)
	AudioServer.set_bus_volume_db(0, linear_to_db((volume / 10.0) ** 1.5) if volume else -80.0)
	game.tour.on = purse.settings.tour != "Never"
	var root := get_tree().root
	root.msaa_3d = {"Low": Viewport.MSAA_DISABLED, "Medium": Viewport.MSAA_2X, "High": Viewport.MSAA_4X}[purse.settings.detail]
	_fit()


func _fit() -> void:
	var root := get_tree().root
	var share := minf(1.0, LINES / maxf(1.0, root.size.y))
	root.scaling_3d_scale = share * (0.7 if purse.settings.detail == "Low" else 1.0)
