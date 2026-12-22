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
	if "--hstunts" in OS.get_cmdline_user_args():
		await _stunts(dir, p, top)
		get_tree().quit()
		return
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
	# aboard Old Rudder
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


## Horse stunt tour (--hstunts): mid-air frames of every horse move.
func _stunts(dir: String, p, top: Vector3) -> void:
	var h = HorseScript.spawn(main, top + Vector3(0, 0.2, -30), HorseScript.preset("chestnut"), "Testy")
	await _phys(20)
	h.heading = 0.0
	h.mount(p)
	await _phys(10)
	var start := top + Vector3(0, 0.3, -30)
	var side := PI * 0.5
	# triple jump: hop 2 spin, hop 3 flip
	await _go(h, start)
	Input.action_press("move_forward")
	await _phys(60)
	for hop in 3:
		Input.action_press("jump")
		await _phys(2)
		Input.action_release("jump")
		if hop == 1:
			await _phys(20)
			await _cam(h, h.heading + side)
			await _shot(dir + "/s01_hop2_spin.png")
		if hop == 2:
			await _phys(26)
			await _cam(h, h.heading + side)
			await _shot(dir + "/s02_hop3_flip.png")
		for i in 150:
			await get_tree().physics_frame
			if i > 5 and h.is_on_floor():
				break
	Input.action_release("move_forward")
	await _phys(4)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s03_cheer.png")
	# backflip
	await _go(h, start)
	Input.action_press("crouch")
	await _phys(12)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s04_crouch.png")
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await _phys(36)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s05_backflip.png")
	await _phys(80)
	# long jump
	await _go(h, start)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _phys(50)
	Input.action_press("crouch")
	await _phys(2)
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await _phys(18)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s06_longjump.png")
	Input.action_release("sprint")
	Input.action_release("move_forward")
	await _phys(80)
	# side flip
	await _go(h, start)
	Input.action_press("move_forward")
	await _phys(60)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await _phys(3)
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	await _phys(28)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s07_sideflip.png")
	Input.action_release("move_back")
	await _phys(80)
	# ground pound
	await _go(h, start)
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	await _phys(22)
	Input.action_press("crouch")
	await _phys(2)
	Input.action_release("crouch")
	await _phys(9)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s08_pound_hang.png")
	for i in 90:
		await get_tree().physics_frame
		if h.stunt == "splat":
			break
	await _phys(9)
	await _shot(dir + "/s09_pound_splat.png")
	await _phys(80)
	# dive + slide
	await _go(h, start)
	Input.action_press("move_forward")
	await _phys(60)
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	await _phys(12)
	Input.action_press("attack")
	await _phys(2)
	Input.action_release("attack")
	Input.action_release("move_forward")
	await _phys(8)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s10_dive.png")
	for i in 90:
		await get_tree().physics_frame
		if h.stunt == "slide":
			break
	await _phys(6)
	await _shot(dir + "/s11_slide.png")
	await _phys(80)
	# botched flip: shoved down mid-backflip -> stagger
	await _go(h, start)
	Input.action_press("crouch")
	await _phys(4)
	Input.action_press("jump")
	await _phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await _phys(8)
	h.velocity.y = -25.0
	for i in 60:
		await get_tree().physics_frame
		if h.stunt == "stagger":
			break
	await _phys(10)
	await _cam(h, h.heading + side)
	await _shot(dir + "/s12_stagger.png")


func _go(h, at: Vector3) -> void:
	for a in ["move_forward", "move_back", "sprint", "crouch", "jump", "attack"]:
		Input.action_release(a)
	h.global_position = at
	h.velocity = Vector3.ZERO
	h.speed = 0.0
	h.heading = 0.0
	h.spurs = 4.0
	h._set_stunt("")
	Game.rig.yaw = PI
	Game.rig.snap()
	await _phys(30)


func _cam(h, yaw: float) -> void:
	Game.rig.yaw = yaw
	Game.rig.pitch = -0.12
	Game.rig.snap()
	await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("shot ", path)
