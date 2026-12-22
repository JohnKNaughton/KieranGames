extends "res://scripts/side_test.gd"
## Pikpik Island on its own: the level's checks, then the whole island played
## through with the real squad (about ten minutes of game time, too long for the
## side suite). Run: side_test's way, with res://scenes/pikpik_test.tscn
## (-- --play skips the level checks).

func _run() -> void:
	get_tree().create_timer(1500.0, true, false, true).timeout.connect(func():
		print("==== PIKPIK TEST TIMEOUT ====")
		get_tree().quit(2))
	await frames(3)
	if main == null or main.get("world") == null or Game.player == null:
		print("==== PIKPIK TEST DONE: 0 passed, 1 failed (main scene did not build) ====")
		get_tree().quit(1)
		return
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
	player.invuln = 999.0
	var Steps = load("res://scripts/pikpik_level_steps.gd")
	if not "--play" in OS.get_cmdline_user_args():
		await Steps.run(self)
	await Steps.play(self)
	print("")
	print("==== PIKPIK TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
