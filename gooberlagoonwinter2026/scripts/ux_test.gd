extends "res://scripts/side_test.gd"
## Quick run of just the UX checks (ux_steps.gd: shared minigame UI, activities,
## prompts, HUD layout, go-ashore at every custom island). UX agent.
## Run: godot --headless --audio-driver Dummy --path <project> res://scenes/ux_test.tscn


func _run() -> void:
	get_tree().create_timer(300.0, true).timeout.connect(func():
		print("==== UX TEST TIMEOUT ====")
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
	preload("res://scripts/minigame_ui.gd").allow_retry = false
	main.on_game_start()
	await frames(5)
	await idle()
	boat.unlocked = true
	await preload("res://scripts/ux_steps.gd").run(self)
	print("")
	print("==== UX TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
