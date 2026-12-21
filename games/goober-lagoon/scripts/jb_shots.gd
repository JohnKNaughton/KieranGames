extends Node
## JohnBOX toy-page screenshot tour (the four placeholder games' pages).
## Run windowed, muted:
##   godot --audio-driver Dummy --path . res://scenes/jb_shots.tscn -- --uishot=C:/some/dir [--resolution 1280x720]

var main
var dir := "user://jb_shots"
var hud


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uishot="):
			dir = a.substr(9)
	Game.save_enabled = false
	Game.SAVE_PATH = "user://jb_shots_nosave.json"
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


func _open(jb, i: int) -> Control:
	jb.sel = i
	await press("confirm")
	await wait(1.4)
	return jb.page


func _tap(pg, id: String) -> void:
	pg.sel = pg.index_of(id)
	await press("confirm")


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
	# Is It Soup?
	var pg = await _open(jb, 0)
	await shot("j01_soup_open")
	await _tap(pg, "jelly")
	await wait(1.2)
	await _tap(pg, "cereal")
	await wait(1.4)
	await shot("j02_soup_ruling")
	await _tap(pg, "appeal")
	await wait(0.6)
	await shot("j03_soup_appeal")
	await press("cancel")
	await wait(0.4)
	# Draw a Horse
	pg = await _open(jb, 1)
	await shot("j04_horse_open")
	var c: Vector2 = pg.CANVAS.get_center()
	var pts := [c + Vector2(-200, 20), c + Vector2(-80, -40), c + Vector2(80, -40), c + Vector2(200, 10), c + Vector2(240, -90)]
	for k in pts.size():
		pg._add_point(pts[k], k == 0)
	for x in [-160.0, -110.0, 90.0, 150.0, 190.0]:
		pg._add_point(c + Vector2(x, 0), true)
		pg._add_point(c + Vector2(x - 6, 150), false)
	await _tap(pg, "canvas")
	await wait(0.4)
	await shot("j05_horse_drawing")
	await press("cancel")
	await _tap(pg, "judge")
	await wait(1.0)
	await shot("j06_horse_judged")
	await press("cancel")
	await wait(0.4)
	# The Potato Knows
	pg = await _open(jb, 2)
	await shot("j07_potato_open")
	for k in 6:
		await _tap(pg, "spud")
		await wait(0.1)
	await _tap(pg, "no")
	await wait(0.6)
	await shot("j08_potato_liar")
	await _tap(pg, "butter")
	await wait(0.6)
	await shot("j09_potato_butter")
	await press("cancel")
	await wait(0.4)
	# Grandma's Group Chat
	pg = await _open(jb, 3)
	await shot("j10_chat_open")
	await _tap(pg, "way")
	await wait(1.0)
	await shot("j11_chat_autocorrect")
	await wait(3.0)
	await _tap(pg, "thumbs")
	await wait(2.2)
	await shot("j12_chat_thumbs")
	await wait(1.5)
	await _tap(pg, "call")
	await wait(2.0)
	await shot("j13_chat_call")
	get_tree().quit()
