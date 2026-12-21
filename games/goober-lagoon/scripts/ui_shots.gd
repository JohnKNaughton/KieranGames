extends Node
## UI screenshot tour (UI agent tool). Run windowed:
##   godot --path . res://scenes/ui_shots.tscn -- --uishot=C:/some/dir [--resolution 2560x1080]
## Saves PNGs of the title, HUD, dialog, menus and overlays.

var main
var dir := "user://ui_shots"
var hud


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uishot="):
			dir = a.substr(9)
	Game.save_enabled = false
	Game.SAVE_PATH = "user://ui_shots_nosave.json"
	DirAccess.make_dir_recursive_absolute(dir)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait(s: float) -> void:
	await get_tree().create_timer(s, true).timeout


func shot(n: String) -> void:
	await frames(3)
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + n + ".png")
	print("uishot ", n)


func press(a: String) -> void:
	Input.action_press(a)
	await frames(2)
	Input.action_release(a)
	await frames(2)


func _run() -> void:
	hud = Game.hud
	# startup hitches (music render, shader compiles): wait on real frames
	await frames(200)
	await wait(2.0)
	if "--launcher" in OS.get_cmdline_user_args():
		await _launcher_flow()
		return
	if "--newgame" in OS.get_cmdline_user_args():
		await _newgame_flow()
		return
	await shot("u01_title_logo")
	await press("confirm")
	await wait(0.5)
	await shot("u02_title_menu")
	hud.title_idx = hud.title_entries.find("settings")
	await press("confirm")
	await wait(0.3)
	await shot("u03_title_settings")
	await press("cancel")
	await press("nav_down")
	await press("confirm")
	await wait(1.5)
	await shot("u04_title_credits")
	await press("cancel")
	await wait(0.2)
	# into the game (like the tests do)
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	await frames(5)
	for it in ["sword", "bow", "telescope", "bombs", "grapple", "compass"]:
		Game.give_item(it, false)
	Game.slot_item = "grapple"
	Game.glass = 137
	Game.max_gems = 8
	Game.health = 11
	Game.stats_changed.emit()
	Game.set_objective("Find the three Wind Sigils")
	hud.set_prompt("Talk")
	hud.toast("Gloomgulls! " + Game.btn("aim") + " to aim, " + Game.btn("fire") + " to shoot", 8.0)
	await wait(1.5)
	await shot("u05_hud")
	Game.damage(2)
	await frames(4)
	await shot("u06_hud_hit")
	await press("item_next")
	await wait(0.35)
	await shot("u06b_item_wheel")
	hud.set_prompt("")
	hud.banner("Gullhaven")
	await wait(1.0)
	await shot("u07_title_card")
	Game.say([["Old Rudder", "Oi! Watch the paint. Some of us were varnished THIS century, thank you very much."]])
	await wait(0.6)
	await shot("u08_dialog_typing")
	await wait(2.5)
	await shot("u09_dialog_done")
	hud.advanced.emit()
	await wait(0.3)
	Game.ask("Felix the Bard", "Shall I sing you the ballad of the Grumpy Boat?", ["Yes please!", "Absolutely not", "Maybe later"])
	await wait(1.5)
	await shot("u10_choice")
	hud.chosen.emit(1)
	await wait(0.3)
	Game.give_item("icerod")
	await wait(1.0)
	await shot("u11_item_get")
	hud.advanced.emit()
	await wait(0.4)
	hud.boss_bar("Lord Sizzleshell", 0.6)
	Game.settings["tips_seen"] = ""
	Game.max_stamina = 150.0
	Game.stamina = 120.0
	hud.tip("demo", "Hold {aim} to aim, {fire} to shoot")
	await wait(3.2)
	await shot("u12_boss_tip")
	Game.max_stamina = 150.0
	Game.stamina = 110.0
	await frames(8)
	await shot("u12b_stamina")
	# everything at once: Spout meter + wind gauge + boss bar + item wheel + tip
	Game.give_item("spout", false)
	Game.slot_item = "spout"
	hud.boss_bar("Lord Sizzleshell", 0.6)
	hud.tip("demo2", "Hold {spout} Spray   {nozzle} Switch nozzle")
	await wait(0.6)
	hud.item_slot.show_wheel(0)
	await wait(0.4)
	await shot("u12c_all_on")
	Game.slot_item = "grapple"
	hud.boss_bar("")
	await press("menu")
	await wait(0.3)
	await shot("u13_pause_items")
	# mouse: hover the 3rd item row, expect it selected
	var row: Control = hud.menu_list.get_child(2)
	var mp := row.get_global_rect().get_center()
	var mm := InputEventMouseMotion.new()
	mm.position = mp
	mm.global_position = mp
	Input.parse_input_event(mm)
	await frames(4)
	print("UICHECK mouse hover selects row: ", hud.menu_idx == 2, " (idx ", hud.menu_idx, ")")
	for n in ["u14_pause_chart", "u15_pause_journal", "u16_pause_settings", "u17_pause_controls", "u18_pause_system"]:
		await press("tab_next")
		await wait(0.2)
		await shot(n)
	Game.settings["ui_scale"] = 1.1
	Game.apply_gfx()
	await wait(0.3)
	await shot("u18b_scale110")
	Game.settings["ui_scale"] = 1.0
	Game.apply_gfx()
	await press("menu")
	await wait(0.3)
	await press("map")
	await wait(0.3)
	await shot("u19_map")
	await press("map")
	await wait(0.3)
	Game.max_stamina = 100.0
	Game.stamina = 100.0
	Game.boat.unlocked = true
	Game.boat.global_position = Game.player.global_position + Vector3(0, 0, 0)
	Game.boat.global_position = main.home.boat_point()
	Game.boat.board()
	Game.set_flag("keeps_open")
	await wait(2.0)
	await shot("u20_sailing")
	Game.settings["glyphs"] = "ps5"
	hud.toast("Gloomgulls! " + Game.btn("aim") + " to aim, " + Game.btn("fire") + " to shoot", 8.0)
	await wait(0.5)
	await shot("u21_ps_glyphs")
	Game.settings["glyphs"] = "playstation"
	var gq: String = str(Game.settings.get("gfx", "high"))
	for q in ["low", "high"]:
		Game.settings["gfx"] = q
		Game.apply_gfx()
		await wait(0.6)
		await shot("u22_gfx_" + q)
	Game.settings["gfx"] = gq
	Game.apply_gfx()
	Game.give_item("spout", false)
	Game.slot_item = "spout"
	var pl = Game.player
	if pl.in_boat:
		Game.boat.occupied = false
		Game.boat.sail_up = false
		Game.boat.speed = 0.0
		pl.exit_boat(main.home.spawn_point())
	pl.global_position = main.home.spawn_point()
	Game.rig.snap()
	await wait(1.5)
	await shot("u23_spout_meter")
	get_tree().quit()


## --newgame: title -> New Game through real input; checks the hand-off.
func _newgame_flow() -> void:
	await press("confirm")
	await wait(0.4)
	hud.title_idx = 0
	hud._draw_title()
	await press("confirm")
	await wait(3.0)
	var p = Game.player
	print("UICHECK newgame: title closed ", not hud.title_open)
	print("UICHECK newgame: player active ", p.process_mode != Node.PROCESS_MODE_DISABLED)
	print("UICHECK newgame: gameplay camera ", Game.rig.cam.current)
	print("UICHECK newgame: faded in ", hud.fade_rect.color.a < 0.05)
	await shot("n01_newgame")
	await wait(3.0)
	print("UICHECK newgame: objective arrow target ", hud.objective_target(), " on foot ", hud.obj_on_foot)
	await shot("n02_first_tip")
	get_tree().quit()


## --launcher: capture the top-level "GOOBER LAGOON (and more!)" Game Launcher
## across every game hover + the Goober Lagoon sub-menu.
func _launcher_flow() -> void:
	await wait(0.6)
	await shot("l01_goober")
	hud.title_idx = hud.title_entries.find("johnbox")
	hud._draw_title()
	await wait(0.25)
	await shot("l02_trivia")
	hud.title_idx = hud.title_entries.find("bioslop")
	hud._draw_title()
	await wait(0.25)
	await shot("l03_bioslop")
	hud.title_idx = hud.title_entries.find("shard")
	hud._draw_title()
	await wait(0.25)
	await shot("l04_shard")
	hud.title_idx = hud.title_entries.find("quit")
	hud._draw_title()
	await wait(0.25)
	await shot("l05_quit")
	hud.title_idx = hud.title_entries.find("goober")
	hud._draw_title()
	await press("confirm")
	await wait(0.4)
	await shot("l06_goober_sub")
	get_tree().quit()
