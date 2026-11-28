extends Node
## Horse screenshot tour (HORSE agent). Needs a window (not headless):
##   godot --path <dev> --resolution 1600x900 res://scenes/horse_shots.tscn -- --hshot=<dir>

const HorseScript = preload("res://scripts/horse.gd")

var main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var dir := "user://horse_shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hshot="):
			dir = a.substr(8)
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.hud.title_open = false
	Game.hud.title.visible = false
	get_tree().paused = false
	var p = Game.player
	var base: Vector3 = p.global_position
	# open-sea field so the lineup is clear of houses
	var c0: Vector3 = Game.cell_center(2, 3) + Vector3(0, 0, -150)
	var field := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(80, 2, 80)
	cs.shape = bx
	field.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bx.size
	mi.mesh = bm
	mi.material_override = preload("res://scripts/toon.gd").mat(Color("7cc456"), false)
	field.add_child(mi)
	main.add_child(field)
	field.global_position = c0 + Vector3(0, 1.0, 0)
	var top := c0 + Vector3(0, 2.0, 0)
	var horses: Array = []
	var names := HorseScript.preset_names()
	for i in names.size():
		var h = HorseScript.spawn(main, top + Vector3((i - 3) * 3.2, 0.2, 0), HorseScript.preset(names[i]), names[i].capitalize())
		h.heading = PI * 0.5
		h.rotation.y = PI * 0.5
		horses.append(h)
	p.global_position = top + Vector3(0, 0.3, -14)
	Game.rig.yaw = PI
	Game.rig.pitch = -0.15
	Game.rig.snap()
	await _wait(40)
	await _shot(dir + "/h01_lineup.png")
	# close up of two
	p.global_position = top + Vector3(-5, 0.3, -5)
	Game.rig.yaw = PI * 1.1
	Game.rig.pitch = -0.1
	Game.rig.snap()
	await _wait(30)
	await _shot(dir + "/h02_closeup.png")
	# riding
	for h in horses:
		if h != horses[0]:
			h.queue_free()
	var rh = horses[0]
	rh.global_position = top + Vector3(0, 0.2, -20)
	rh.heading = 0.0
	await _wait(10)
	rh.mount(p)
	Game.rig.yaw = PI * 0.6
	Game.rig.pitch = -0.2
	await _wait(30)
	await _shot(dir + "/h03_mounted.png")
	Input.action_press("move_forward")
	await _wait(50)
	Input.action_press("sprint")
	await _wait(30)
	await _shot(dir + "/h04_gallop.png")
	Input.action_release("sprint")
	Input.action_press("jump")
	await _wait(14)
	Input.action_release("jump")
	await _shot(dir + "/h05_jump.png")
	Input.action_release("move_forward")
	await _wait(90)
	# aboard Crankshaw
	var boat = Game.boat
	boat.unlocked = true
	boat.rotation.y = 0.0
	boat.global_position = Vector3(c0.x + 44.5, 0.0, c0.z)
	rh.global_position = top + Vector3(37.5, 0.2, 0)
	await _wait(10)
	boat.board_horse(rh, true)
	Game.rig.yaw = PI * 0.7
	Game.rig.pitch = -0.2
	await _wait(40)
	await _shot(dir + "/h06_aboard.png")
	get_tree().quit()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("shot ", path)
