extends "res://scripts/side_test.gd"
## Quick run of just the Spout water-pack checks (spout_steps.gd).
## Run: godot --path <project> res://scenes/spout_test.tscn --headless --audio-driver Dummy
## Perf A/B (windowed, muted): ... res://scenes/spout_test.tscn --audio-driver Dummy -- --spoutperf
##   prints frame / cpu / gpu ms at Gullhaven: idle, spraying, hovering.


func _run() -> void:
	get_tree().create_timer(300.0, true).timeout.connect(func():
		print("==== SPOUT TEST TIMEOUT ====")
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
	if "--spoutperf" in OS.get_cmdline_user_args():
		await _perf()
		get_tree().quit(0)
		return
	await preload("res://scripts/spout_steps.gd").run(self)
	print("")
	print("==== SPOUT TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var GM = load("res://scripts/gfx_mesh.gd")
	while GM.lods_pending() > 0:
		await get_tree().process_frame
	if not Game.has("spout"):
		Game.items.append("spout")
	Game.slot_item = "spout"
	var at: Vector3 = home.spawn_point()
	for mode in ["idle", "spray", "hover", "idle2", "spray2", "hover2"]:
		tp(at)
		Game.rig.yaw = PI
		Game.rig.pitch = -0.25
		Game.rig.snap()
		await frames(60)
		var pk = player.pack
		var m := str(mode).trim_suffix("2")
		pk.nozzle = "hover" if m == "hover" else "spray"
		var vrid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vrid, true)
		var gpu := 0.0
		var cpu := 0.0
		var phy := 0.0
		var dc := 0.0
		var t0 := 0
		var c0 := 0
		for i in 360:
			if i == 60:
				t0 = Time.get_ticks_usec()
				c0 = _spout_cost(pk)
			pk.water = 100.0
			if "hover_fuel" in pk:
				pk.hover_fuel = 1.0
			if m == "spray":
				Input.action_press("spout")
			elif m == "hover":
				if player.global_position.y < at.y + 3.0:
					player.global_position.y = at.y + 4.0
					player.velocity = Vector3.ZERO
				Input.action_press("spout")
			await get_tree().process_frame
			if i >= 60:
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
				cpu += Performance.get_monitor(Performance.TIME_PROCESS)
				phy += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
				dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		Input.action_release("spout")
		var ms := (Time.get_ticks_usec() - t0) / 300000.0
		var own := (_spout_cost(pk) - c0) / 300000.0
		print("SPOUTPERF %-6s %.2f ms/frame (%.0f fps)  gpu %.2f ms  process %.2f ms  physics %.2f ms  %.0f draws  %d nodes  spout code %.3f ms/frame" % [mode, ms, 1000.0 / ms, gpu / 300.0, cpu / 300.0 * 1000.0, phy / 300.0 * 1000.0, dc / 300.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), own])


## usec spent in Spout's own code so far (0 on builds without the counters)
func _spout_cost(pk) -> int:
	var c := 0
	if pk != null and "cost_us" in pk:
		c += int(pk.cost_us)
		if "fx" in pk and pk.fx != null and "cost_us" in pk.fx:
			c += int(pk.fx.cost_us)
	return c
