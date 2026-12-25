extends "res://tests/tests.gd"
## times what a rebuild does, per hole, and what gets drawn first in the last ride
func _ready() -> void:
	Tuning.reset()
	game = load("res://scenes/sandbox.tscn").instantiate()
	add_child(game)
	game.tour.on = false
	game.menu._hide()
	for i in 10: await get_tree().process_frame
	for name in OS.get_environment("HOLES").split(","):
		game.files.open_course(name, false)
		for turn in 2:
			var t := Time.get_ticks_usec()
			var data: Dictionary = game.files.read() if game.files.has_method("read") else {}
			var t1 := Time.get_ticks_usec()
			game._build_world()
			var t2 := Time.get_ticks_usec()
			var per := {}
			await get_tree().process_frame
			var t3 := Time.get_ticks_usec()
			await get_tree().process_frame
			var t4 := Time.get_ticks_usec()
			print("Z %s turn %d build %d ms, next frame %d, next %d" % [name, turn, (t2 - t1) / 1000, (t3 - t2) / 1000, (t4 - t3) / 1000])
			for i in 6: await get_tree().physics_frame
		var each := []
		for p: Piece in game.course.pieces.values():
			var t := Time.get_ticks_usec()
			game.course.add_piece(p.data)
			each.append([(Time.get_ticks_usec() - t) / 1000.0, p.id, p.data.get("file", p.data.type)])
		each.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("Z   ", each.slice(0, 6))
	get_tree().quit()
