class_name ScoreScreen
extends CanvasLayer
## The scores. Between holes, who is ahead and by how much, over the hole that was
## just played. After the last one, everyone stands on the island on a column as tall
## as they deserve. The game itself waits for A.

const S := preload("res://scripts/menu/style.gd")
const NAMES := 330.0
const TOTAL := 110.0
const LANE := 640.0

var purse: Purse
var menu: MainMenu
## What the last hole paid into the pot, and the whole round.
var paid := 0
var paid_in_all := 0

var _root: Control
var _on_island := false


func _ready() -> void:
	layer = 4
	visible = false


func show_hole(record: Dictionary) -> void:
	_start()
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(middle)
	var plate := S.panel(middle, Color(S.INK, 0.95), 20, 40, 28)
	var column := S.column(plate, 12)
	var top := S.line(column)
	S.title(top, MainMenu.short(record.title), 44)
	S.gap(top)
	S.text(top, "Hole %d of %d" % [int(record.hole), int(record.holes)], 22, 600, S.QUIET)
	var players: Array = record.players
	var head := S.line(column, 0)
	_cell(head, "", NAMES)
	_cell(head, "Total", TOTAL)
	_cell(head, "Shots behind the lead" if players.size() > 1 else "", LANE)
	_cell(head, "This hole", 120.0)
	var lead := int(players[0].total)
	# Never so close together that one shot looks like nothing.
	var worst := maxi(4, int(players[-1].total) - lead)
	# A crowd has to stand closer together.
	var high := 52.0 if players.size() <= 8 else 40.0
	var lanes := S.column(column, 12 if players.size() <= 8 else 4)
	for player: Dictionary in players:
		var line := S.line(lanes, 0)
		line.custom_minimum_size.y = high
		var who := S.line(line, 14)
		who.custom_minimum_size.x = NAMES
		var tied := players.filter(func(each: Dictionary) -> bool: return int(each.place) == int(player.place)).size() > 1
		var place := S.text(who, "%s%d" % ["=" if tied else "", int(player.place)], 22, 700, S.GOLD)
		place.custom_minimum_size.x = 40
		S.text(who, player.name, 26, 700)
		var total := S.text(line, str(int(player.total)), 28, 800)
		total.custom_minimum_size.x = TOTAL
		var lane := Lane.new()
		lane.look = _look(player)
		lane.behind = int(player.total) - lead
		lane.worst = worst
		lane.alone = players.size() == 1
		lane.custom_minimum_size = Vector2(LANE, high)
		line.add_child(lane)
		S.text(line, "  %d%s" % [int(player.shots), ", too slow" if player.too_slow else ""], 22, 600, S.QUIET).custom_minimum_size.x = 120
	var foot := S.line(column, 14)
	S.coins(foot, "+%d" % paid, 22, S.SLATE)
	S.text(foot, "into the pot, %d for each of you" % Purse.PER_PLAYER if players.size() > 1 else "into the pot. Playing alone pays badly.", 20, 500, S.QUIET).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	S.gap(foot)
	_carry_on(foot, "next hole")
	# It slides in, so that you notice the hole is over.
	plate.modulate.a = 0.0
	create_tween().tween_property(plate, "modulate:a", 1.0, 0.25)


func show_final(record: Dictionary) -> void:
	_start()
	_on_island = true
	var isle := menu.isle()
	var players: Array = record.players
	var by_turn := players.duplicate()
	by_turn.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.player) < int(b.player))
	var looks: Array[Dictionary] = []
	var many := players.size() > 8
	var heights: Array[float] = []
	var least := int(players[0].total)
	var most := int(players[-1].total)
	for player: Dictionary in by_turn:
		looks.append(_look(player))
		heights.append(1.0 if most == least else 1.0 - float(int(player.total) - least) / (most - least))
	isle.looks = looks
	isle.wake(true)
	isle.look("splash")
	isle.look("finish")
	isle.heights = heights
	var picture := TextureRect.new()
	picture.texture = isle.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(picture)
	var plate := S.panel(_root, Color(S.INK, 0.97), 20, 34, 28)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	plate.grow_vertical = Control.GROW_DIRECTION_BOTH
	plate.offset_right = -44
	plate.custom_minimum_size.x = 600
	var column := S.column(plate, 10)
	var kick := S.text(column, "%s is over" % _course(record), 20, 700, S.GOLD)
	kick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var first := players.filter(func(each: Dictionary) -> bool: return int(each.place) == 1)
	var won := "%s wins" % first[0].name if first.size() == 1 else ("%s and %s draw" % [first[0].name, first[1].name] if first.size() == 2 else "A %d-way draw" % first.size())
	if players.size() == 1:
		won = "%s, alone" % first[0].name
	_wrapped(S.title(column, won, 42))
	_wrapped(S.text(column, _verdict(players, first.size()), 20, 500, S.QUIET))
	var list := S.column(column, 3 if many else 10)
	for player: Dictionary in players:
		var line := S.line(list, 14)
		S.chip(line, _look(player), 22 if many else 32)
		S.text(line, player.name, 19 if many else 24, 700)
		S.gap(line)
		S.text(line, str(int(player.total)), 20 if many else 26, 800)
	var last: Dictionary = players[-1]
	if players.size() > 1 and most > least and int(players[-2].total) < most:
		var paper := S.panel(column, S.PAPER, 6, 22, 14)
		var inside := S.column(paper, 2)
		S.text(inside, "Certificate of attendance", 17, 800, S.CORAL)
		_wrapped(S.text(inside, _pick(Verdicts.LAST) % last.name, 19, 500, S.INK))
	var wrecker := players[0] as Dictionary
	for player: Dictionary in players:
		if int(player.smashed) > int(wrecker.smashed):
			wrecker = player
	if int(wrecker.smashed) >= 3:
		_wrapped(S.text(column, Verdicts.WRECKER % [wrecker.name, int(wrecker.smashed)], 18, 500, S.QUIET))
	var money := S.line(column, 12)
	S.coins(money, "+%d" % paid_in_all, 20, S.SLATE)
	S.text(money, "earned. The pot is now", 19, 500, S.QUIET).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	S.coins(money, str(purse.coins), 20, S.SLATE)
	var foot := S.line(column)
	S.gap(foot)
	_carry_on(foot, "main menu")


func close() -> void:
	if not visible:
		return
	visible = false
	_root.queue_free()
	_root = null
	if _on_island:
		_on_island = false
		if not menu.active:
			menu.isle().wake(false)


func _start() -> void:
	close()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	visible = true


## The look somebody plays with, which isn't in the record: only its colour is.
func _look(player: Dictionary) -> Dictionary:
	var i := int(player.player)
	var look: Dictionary = purse.looks[i].duplicate() if i < purse.looks.size() else {}
	# Better to ask them: some may be playing from somewhere else.
	var game := get_parent().get("game") as Sandbox
	if game and game.game_round and i < game.game_round.players.size():
		look = game.game_round.players[i].look.duplicate()
	look.color = player.color
	return Looks.whole(look, i)


func _course(record: Dictionary) -> String:
	var mine := purse.holes_of(int(purse.holes[-1].round)) if not purse.holes.is_empty() else []
	if mine.size() < 2:
		return MainMenu.short(record.title)
	return MainMenu.world_of(mine.map(func(each: Dictionary) -> String: return str(each.course)))


func _verdict(players: Array, winners: int) -> String:
	if players.size() == 1:
		return "First out of one. Nobody can take that away, because nobody was there."
	return _pick(Verdicts.TIED if winners > 1 else Verdicts.WINNER)


func _pick(lines: Array) -> String:
	return lines.pick_random()


func _cell(parent: Node, words: String, wide: float) -> void:
	S.text(parent, words, 17, 600, S.QUIET).custom_minimum_size.x = wide


func _wrapped(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _carry_on(parent: Node, words: String) -> void:
	var game := get_parent().get("game") as Sandbox
	var pad: bool = game.using_pad() if game else true
	var plate := S.panel(parent, S.CORAL, 10, 22, 10)
	var line := S.line(plate, 10)
	S.text(line, "A" if pad else "Space", 21, 800, S.PAPER)
	S.text(line, words, 21, 700, S.PAPER)


## How far behind somebody is, as a ball on a track. The leader is on the left.
class Lane:
	extends Control
	const LEFT := 26.0
	var look := {}
	var behind := 0
	var worst := 4
	var alone := false
	var _out := 0.0

	func _process(delta: float) -> void:
		if _out < 1.0:
			_out = minf(1.0, _out + delta / 0.7)
			queue_redraw()

	func _draw() -> void:
		var y := size.y / 2.0
		var long := size.x - LEFT * 2.0
		draw_line(Vector2(LEFT, y), Vector2(LEFT + long, y), Color(S.PAPER, 0.12), 6.0, true)
		if alone:
			return
		var x := LEFT + long * smoothstep(0.0, 1.0, _out) * behind / worst
		if behind:
			draw_line(Vector2(LEFT, y), Vector2(x, y), S.CORAL, 6.0, true)
		var r := minf(17.0, y - 5.0)
		draw_circle(Vector2(x, y), r + 3.0, S.INK, true, -1.0, true)
		draw_set_transform(Vector2(x - r, y - r))
		S.draw_ball(self, look, r)
		draw_set_transform(Vector2.ZERO)
		var words := "%d behind" % behind if behind else "Leading"
		var wide := S.font(700).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var to := x + 30.0 if x < size.x * 0.6 else x - 30.0 - wide
		var back := Rect2(to - 6, y - 14, wide + 12, 28)
		draw_rect(back, S.INK)
		draw_string(S.font(700), Vector2(to, y + 7), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, S.PAPER)
