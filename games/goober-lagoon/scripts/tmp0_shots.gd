extends Node
## Trivia Murder Party 0 screenshot tour (JohnBOX menu, lobby, letter wheel,
## character pick, a full lobby, the host's greeting). Run windowed, muted:
##   godot --audio-driver Dummy --path . res://scenes/tmp0_shots.tscn -- --uishot=C:/some/dir [--resolution 1280x720]

var main
var dir := "user://tmp0_shots"
var hud


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uishot="):
			dir = a.substr(9)
	Game.save_enabled = false
	Game.SAVE_PATH = "user://tmp0_shots_nosave.json"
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
	print("uishot ", n, " ", img.get_size())


func press(a: String) -> void:
	Input.action_press(a)
	await frames(2)
	Input.action_release(a)
	await frames(2)


func _run() -> void:
	hud = Game.hud
	await frames(200)
	await wait(2.0)
	if hud.title_state == "logo":
		await press("confirm")
		await wait(0.5)
	hud.title_idx = hud.title_entries.find("johnbox")
	await press("confirm")
	await wait(1.0)
	var jb = hud.johnbox
	await shot("t01_menu")
	jb.sel = 1
	await press("confirm")
	await wait(0.4)
	await shot("t01b_menu_poke")
	jb.sel = jb.FEATURED
	await press("confirm")
	await wait(2.5)
	var lb = jb.lobby
	await shot("t02_lobby_empty")
	for p in [["KAI", 0], ["MOM", 2], ["DAD", 4], ["ZOE", 7]]:
		lb.players.append({"nick": p[0], "cast_id": p[1]})
	lb.sel = lb.players.size()
	await press("confirm")
	for a in ["nav_up", "nav_up", "nav_up", "nav_right", "nav_down"]:
		await press(a)
	await wait(0.5)
	await shot("t03_letter_wheel")
	lb.letters = [6, 17, 0]
	lb.slot = lb.OK_SLOT
	await press("confirm")
	await wait(0.6)
	await shot("t04_pick")
	lb.pick = 2
	await press("confirm")
	await wait(0.3)
	await shot("t04b_pick_taken")
	lb.pick = 10
	await press("confirm")
	await wait(1.6)
	await shot("t05_lobby_5")
	var fill := [["ABE", 1], ["BOB", 3], ["CAT", 5], ["DOT", 6], ["EVA", 8], ["FIG", 9], ["GUS", 11]]
	for p in fill:
		lb.players.append({"nick": p[0], "cast_id": p[1]})
	lb._talk(lb.HOST.line("full"))
	lb.sel = lb.START
	await wait(3.0)
	await shot("t06_lobby_12")
	lb.sel = 3
	await press("confirm")
	await wait(0.5)
	await shot("t07_player_menu")
	await press("cancel")
	lb.sel = lb.BACK
	await press("confirm")
	await wait(0.8)
	await shot("t08_leave_prompt")
	await press("cancel")
	lb.sel = lb.START
	await press("confirm")
	await wait(2.4)
	await shot("t09_greet_intro")
	await press("confirm")
	await wait(1.6)
	await shot("t10_greet_player")
	while lb.mode == "greet" and int(lb._greet[lb.greet_i]["cast"]) != -2:
		await press("confirm")
		await wait(0.1)
	await press("confirm")
	await wait(0.2)
	await press("confirm")
	await wait(1.5)
	await shot("t11_greet_gag")
	while lb.mode == "greet" and int(lb._greet[lb.greet_i]["mood"]) != lb.HOST.SHEEPISH:
		await press("confirm")
		await wait(0.1)
	await wait(2.0)
	await shot("t12_greet_sheepish")
	get_tree().quit()
