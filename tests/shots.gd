extends Node
## Takes pictures of the sandbox for checking how it looks. Pass a folder after --.

var game: Sandbox


func _ready() -> void:
	game = Sandbox.new()
	add_child(game)
	await _wait(100)
	await _snap("1-tee")
	for name_and_pitch in [["Surfaces", 35.0], ["Bank walls", 40.0]]:
		for i in game.course.spot_count():
			if game.course.spot(i).name == name_and_pitch[0]:
				game.go_to_spot(i)
		game.camera.pitch = name_and_pitch[1]
		await _wait(140)
		await _snap("2-" + name_and_pitch[0])
	game.go_to_spot(4)
	game.club = Sandbox.Club.PUTTER
	game.slider = 0.9
	await _wait(140)
	game.hit_ball()
	await _wait(110)
	await _snap("3-smash")
	game.go_to_spot(9)
	game.slider = 0.4
	await _wait(140)
	game.hit_ball()
	await _wait(900)
	await _snap("4-upside-down")
	game.hud.toggle_panel()
	await _wait(5)
	await _snap("5-tuning")
	game.hud.toggle_panel()
	game.go_to_spot(0)
	game._start_placing()
	await _wait(30)
	await _snap("6-moving-ball")
	game._drop_ball(game._place_at)
	game.go_to_spot(11)
	game.camera.pitch = 18.0
	await _wait(140)
	await _snap("7-range")
	game.go_to_spot(4)
	await _wait(60)
	game.toggle_editor()
	game.camera.global_position += Vector3(4, 2, 0)
	await _wait(30)
	game.editor.grab(game.course.pieces["barrel-1"])
	await _wait(10)
	await _snap("8-editor")
	get_tree().quit()


func _wait(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _snap(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(OS.get_cmdline_user_args()[0].path_join(title + ".jpg"))
