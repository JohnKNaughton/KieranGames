extends Node
## Screenshot tour for Photo Mode + Wren's house (photo agent tool). Windowed:
##   godot --audio-driver Dummy --path . res://scenes/photo_shots.tscn -- --photoshot=C:/some/dir

var main
var dir := "user://photo_shots"
var hud


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--photoshot="):
			dir = a.substr(12)
	Game.save_enabled = false
	Game.SAVE_PATH = "user://photo_shots_nosave.json"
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
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + n + ".png")
	print("shot ", n)


func _run() -> void:
	hud = Game.hud
	await frames(120)
	await wait(1.5)
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	main.on_game_start()
	await frames(10)
	while hud.dialog_active:
		hud.advanced.emit()
		await frames(3)
	var house = main.home.get_node("WrenHouse")
	var p = Game.player
	# trophies + a few catalogue things so the room shows off
	for f in ["sigil_galecrag", "sigil_thornwood", "sigil_embermaw", "if_castle_won", "shard_zoo", "dp_tower", "dp_rings", "dp_beat", "cos_visor", "cos_monkey_hat", "cos_cat_ears", "race_won", "naval_galleon_sunk", "decor_own_fern", "decor_own_armchair", "decor_own_globe", "decor_own_piano"]:
		Game.set_flag(f)
	Game.main.time_of_day = 11.0
	p.global_position = house.door_pos() + Vector3(0, 0.3, 2.5)
	Game.rig.yaw = 0.0
	Game.rig.snap()
	await wait(1.0)
	await shot("p01_house_door")
	house.enter()
	await wait(1.6)
	while hud.dialog_active:
		hud.advanced.emit()
		await frames(3)
	await wait(0.5)
	await shot("p02_interior_default")
	house.place("trophy_galecrag", 0, 6, 0)
	house.place("trophy_thornwood", 1, 6, 0)
	house.place("trophy_embermaw", 2, 6, 0)
	house.place("pearl_case", 0, 4, 1)
	house.place("hat_rack", 9, 6, 0)
	house.place("sandcastle_cup", 8, 7, 0)
	house.place("zoo_passport", 5, 0, 0)
	house.place("fern", 3, 0, 0)
	house.place("armchair", 6, 6, 3)
	house.place("globe", 7, 0, 0)
	house.place("piano", 7, 7, 0)
	house.place("ship_bottle", 4, 7, 0)
	house.place("race_ribbon", 3, 7, 0)
	await wait(0.4)
	await shot("p03_interior_decorated")
	house.decorate(true)
	await wait(0.6)
	await shot("p04_decorate_mode")
	house.action_ok()   # pick up whatever is under the cursor
	house.cursor = Vector2i(5, 5)
	house._refresh_cursor()
	await wait(0.3)
	await shot("p05_decorate_holding")
	house.decorate(false)
	await wait(0.5)
	# photo mode: outside on the village green
	p.global_position = house.door_pos() + Vector3(4, 0.3, 4)
	Game.rig.yaw = 0.4
	Game.rig.snap()
	await wait(1.2)
	var pm = load("res://scripts/photo_mode.gd").inst()
	pm.open()
	await frames(5)
	pm.cam_pos = p.global_position + Vector3(1.5, 1.4, 3.5)
	pm.orbit = true
	pm._clamp_cam()
	pm.face_cam = true
	for k in pm.POSES.size():
		pm.pose = k
		pm._pose_t = 0.3
		await wait(0.35)
		await shot("p1%d_pose_%s" % [k, str(pm.POSES[k]).to_lower().replace(" ", "_")])
	pm.pose = 1
	for k in pm.FILTERS.size():
		pm.filter = k
		pm.frame = k % pm.FRAMES.size()
		pm._apply_fx()
		pm._refresh_ui()
		await wait(0.3)
		await shot("p2%d_filter_%d" % [k, k])
	pm.filter = 0
	pm.frame = 1
	pm.dof = 2
	pm.tod = 18.5
	pm.change("time", 0)
	pm._apply_fx()
	await wait(0.4)
	await shot("p30_dof_sunset_polaroid")
	var path: String = await pm.take_photo()
	print("photo saved: ", path)
	await wait(0.2)
	await shot("p31_after_shutter")
	pm.close()
	await wait(0.4)
	hud._open_menu()
	hud._set_tab(hud.TABS.find("photos"))
	await wait(0.4)
	await shot("p40_photos_tab")
	hud._close_overlays()
	# the house photo frame
	house.place("photo_frame", 5, 6, 0)
	house.enter()
	await wait(1.6)
	await shot("p41_photo_frame")
	get_tree().quit()
