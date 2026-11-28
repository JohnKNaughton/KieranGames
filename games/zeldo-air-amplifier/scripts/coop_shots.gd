extends Node
## Screenshot tour of couch co-op (dev aid, not a test; coop agent).
## Run (windowed): godot --path <proj> --audio-driver Dummy res://scenes/coop_shots.tscn -- --coopshot=<dir>

const Coop = preload("res://scripts/coop.gd")

var main
var dir := "user://coop_shots"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_enabled = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--coopshot="):
			dir = a.substr(11)
	DirAccess.make_dir_recursive_absolute(dir)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func shot(n: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + n + ".png")
	print("shot ", n)


func _run() -> void:
	await phys(5)
	var hud = Game.hud
	var p = Game.player
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	main.on_game_start()
	await phys(40)
	for id in ["sword", "bow"]:
		if not Game.has(id):
			Game.items.append(id)
	hud._open_menu()
	hud._set_tab(hud.TABS.find("coop"))
	await get_tree().process_frame
	var co = Coop.inst
	await shot("c01_tab_empty")
	co.begin_claim()
	await get_tree().process_frame
	await shot("c02_claiming")
	for i in 7:
		var h = co.claim(20 + i)
		h.sim_on = true
		if i == 0:
			await get_tree().process_frame
			await get_tree().process_frame
			await shot("c03_pick")
		co.pick_confirm(h)
	hud._build_tab()
	await get_tree().process_frame
	await shot("c04_tab_full")
	hud._close_overlays()
	await phys(20)
	var yaw: float = Game.rig.yaw
	for h in co.helpers:
		h.place_near_p1()
	await phys(60)
	await shot("c05_group")
	Game.rig.yaw = p.model.rotation.y + PI
	Game.rig.snap()
	for h in co.helpers:
		h.place_near_p1()
	await phys(40)
	await shot("c06_group_front")
	# the boat
	Game.boat.global_position = main.home.boat_point()
	Game.boat.board()
	await phys(60)
	await shot("c07_boat")
	Game.rig.yaw += PI * 0.5
	await phys(20)
	await shot("c08_boat_side")
	get_tree().quit()
