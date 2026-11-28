extends "res://scripts/side_test.gd"
## Quick run of just the Photo Mode + Wren's house checks (photo agent).
## Run: godot --headless --audio-driver Dummy --path <project> res://scenes/photo_test.tscn


func _run() -> void:
	get_tree().create_timer(240.0, true).timeout.connect(func():
		print("==== PHOTO TEST TIMEOUT ====")
		get_tree().quit(2))
	await frames(3)
	hud = Game.hud
	home = main.home
	world = main.world
	player = Game.player
	boat = Game.boat
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	main.on_game_start()
	await frames(5)
	await idle()
	await preload("res://scripts/photo_steps.gd").run(self)
	await preload("res://scripts/decor_steps.gd").run(self)
	print("")
	print("==== PHOTO TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
