extends "res://scripts/side_test.gd"
## Quick run of just the couch co-op checks (coop_steps.gd).
## Run: godot --path <project> res://scenes/coop_test.tscn --headless --audio-driver Dummy


func _run() -> void:
	get_tree().create_timer(240.0, true).timeout.connect(func():
		print("==== COOP TEST TIMEOUT ====")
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
	boat.unlocked = true
	for id in ["sword", "bow"]:
		if not Game.has(id):
			Game.items.append(id)
	await preload("res://scripts/coop_steps.gd").run(self)
	print("")
	print("==== COOP TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
