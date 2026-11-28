extends Node
## Cutscene screenshot tour (cine agent). Needs a window (not headless):
##   godot --path <dev> --resolution 1280x720 res://scenes/cine_shots.tscn -- --cshot=<dir> --scene=<name>
## Scenes: abduct, sailaway, gk_boss, sigil, citadel3, rise, gloam, skip
## Plays the cutscene for real, auto-advancing each line after ~1.4 s, and
## saves a frame every `--every=` seconds (default 0.8).

const HomeScript = preload("res://scripts/home_island.gd")
const Story = preload("res://scripts/story.gd")

var main
var dir := "user://cine_shots"
var scene := "abduct"
var every := 0.8
var line_t := 0.0
var last_line := ""
var auto_adv := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cshot="):
			dir = a.substr(8)
		elif a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--every="):
			every = float(a.substr(8))
	DirAccess.make_dir_recursive_absolute(dir)
	await _frames(3)
	Game.hud.title_open = false
	Game.hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	main.on_game_start()
	await _frames(20)
	var p = Game.player
	p.invuln = 999.0 if scene == "gloam" else 0.0
	var home = main.home
	var world = main.world
	match scene:
		"abduct", "skip":
			for it in ["telescope", "sword", "bow"]:
				Game.give_item(it, false)
			p.global_position = home.to_global(Vector3(6, 11.9, -38))
			Game.rig.snap()
			await _frames(30)
			home.targets_hit = 2
			home._on_target()
			if scene == "skip":
				_skip_after(3.0)
		"sailaway":
			Game.boat.unlocked = true
			Game.boat.global_position = home.boat_point()
			Game.boat.board()
			await _frames(10)
			Game.boat.global_position = home.to_global(Vector3(0, 0, 0)) + Vector3(HomeScript.SAIL_AWAY_R + 30.0, 0, 0)
		"gk_boss":
			var gk = world.galecrag
			Game.set_flag("keeps_open")
			Game.set_flag("galecrag_open")
			gk.warp(true)
			await _frames(60)
			await _idle()
			p.global_position = gk.to_global(Vector3(0, 0.5, -164))
		"sigil":
			p.global_position = world.galecrag.outside_point()
			Game.rig.snap()
			await _frames(30)
			Story.keep_cleared("galecrag")
		"citadel3":
			Game.set_flag("sigil_galecrag")
			Game.set_flag("sigil_thornwood")
			p.global_position = world.embermaw.outside_point()
			Game.rig.snap()
			await _frames(30)
			Story.keep_cleared("embermaw")
		"rise", "gloam":
			var cit = world.get_node("Citadel")
			for k in ["galecrag", "thornwood", "embermaw"]:
				Game.set_flag("sigil_" + k)
			Game.set_flag("citadel_risen")
			Game.set_flag("squall_joined")
			for it in ["bow", "sword", "grapple", "bombs"]:
				Game.give_item(it, false)
			Game.boat.unlocked = true
			p.global_position = cit.CENTER + Vector3(-100, 0, -100)
			Game.boat.global_position = cit.CENTER + Vector3(-100, 0, -100)
			Game.boat.board()
			if scene == "gloam":
				auto_adv = true
				while not Game.flag("citadel_up"):
					await _frames(5)
				await _idle()
				Game.boat.global_position = cit.dock_point()
				Game.boat.occupied = false
				p.exit_boat(cit.arena_point())
				p.global_position = cit.arena_point() + Vector3(0, 0, 4)
				Game.rig.snap()
				await _frames(20)
				_shoot_loop()
				cit.start_boss()
				await _frames(10)
				await _idle(60.0)
				var b = cit.boss
				b.debug_clear_phase()
				await _frames(10)
				await _idle(60.0)
				b.debug_clear_phase()
				await _frames(10)
				await _idle(60.0)
				b.debug_clear_phase()
				await _frames(10)
				await _idle(60.0)
				await _frames(150)
				for x in _all(cit):
					if x.has_method("get_prompt") and str(x.get_prompt()) == "Free Rook!":
						x.interact()
				await _frames(10)
				await _idle(240.0)
				get_tree().quit()
				return
	_shoot_loop()
	await _frames(30)
	await _idle(120.0)
	await _frames(20)
	await _shot(dir + "/zz_after.png")
	print("CINE_SHOTS done: lock=", Game.lock_count, " cine=", Game.rig.cine_cam.current, " ts=", Engine.time_scale, " state=", p.state)
	get_tree().quit()


var _n := 0
var _shooting := false


func _shoot_loop() -> void:
	if _shooting:
		return
	_shooting = true
	while true:
		await get_tree().create_timer(every, true, false, true).timeout
		_n += 1
		await _shot("%s/%s_%03d.png" % [dir, scene, _n])


func _skip_after(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
	Input.action_press("cancel")
	await get_tree().create_timer(1.3, true, false, true).timeout
	Input.action_release("cancel")


func _all(root: Node, out: Array = []) -> Array:
	for c in root.get_children():
		out.append(c)
		_all(c, out)
	return out


func _process(delta: float) -> void:
	var h = Game.hud
	if h == null or not h.dialog_active or not auto_adv:
		line_t = 0.0
		return
	var txt := str(h.text_label.text)
	if txt != last_line:
		last_line = txt
		line_t = 0.0
	line_t += delta / maxf(Engine.time_scale, 0.01)
	if line_t > 1.6:
		line_t = 0.0
		last_line = ""
		if h.choosing:
			h.chosen.emit(0)
		else:
			h.advanced.emit()


func _idle(timeout: float = 30.0) -> void:
	var t0 := Time.get_ticks_msec()
	var calm := 0
	while Time.get_ticks_msec() - t0 < int(timeout * 1000.0):
		await get_tree().process_frame
		if not Game.hud.dialog_active and Game.lock_count == 0:
			calm += 1
			if calm > 30:
				return
		else:
			calm = 0


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
