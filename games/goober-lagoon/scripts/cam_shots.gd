extends Node
## Camera tour (camera agent). Drives Wren hands-off-the-camera through the
## places a newcomer goes and saves what the auto camera shows, plus a
## steadiness report (largest per-frame swing). Needs a window:
##   godot --audio-driver Dummy --path <proj> --resolution 1280x720 res://scenes/cam_shots.tscn -- --camshot=<dir> [--camonly=a,b]

const HorseScript = preload("res://scripts/horse.gd")
const Glider = preload("res://scripts/glider.gd")

var main
var dir := "user://cam_shots"
var only: PackedStringArray = []
var max_turn := 0.0      # rad per frame, worst seen in the current leg
var max_jump := 0.0      # m per frame the camera moved beyond the focus's own motion


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_enabled = false
	get_tree().create_timer(240.0, true, false, true).timeout.connect(get_tree().quit)   # watchdog
	main =load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--camshot="):
			dir = a.substr(10)
		elif a.begins_with("--camonly="):
			only = a.substr(10).split(",")
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame
	await get_tree().process_frame
	Game.hud.title_open = false
	Game.hud.title.visible = false
	get_tree().paused = false
	var w = main.world
	var p = Game.player
	if _want("home"):
		# home town: the camera starts side-on; she runs a curve, hands off the camera
		_place(main.home.spawn_point(), PI * 0.5)
		await _wait(0.5)
		await _shot("home_0_start")
		Input.action_press("move_forward")
		Input.action_press("move_right", 0.5)
		await _wait(2.5)
		await _shot("home_1_run")
		await _wait(3.0)
		await _shot("home_2_run")
		_release()
		await _wait(1.0)
		await _shot("home_3_stop")
		print("CAMSTAT home turn %.4f jump %.3f len %.2f open %.2f" % [max_turn, max_jump, Game.rig.cur_len, Game.rig.get("openness")])
	if _want("windmere"):
		_place(Game.cell_center(2, 2) + Vector3(-84, 2.9, 4), -1.33 + 0.9)
		await _wait(0.5)
		Input.action_press("move_forward")
		await _wait(2.0)
		Input.action_press("move_left", 0.4)
		await _wait(3.5)
		await _shot("windmere_1_streets")
		Input.action_release("move_left")
		await _wait(2.5)
		await _shot("windmere_2_streets")
		_release()
		print("CAMSTAT windmere turn %.4f jump %.3f len %.2f open %.2f" % [max_turn, max_jump, Game.rig.cur_len, Game.rig.get("openness")])
	if _want("sea"):
		var boat = Game.boat
		boat.unlocked = true
		boat.global_position = main.home.to_global(Vector3(150, 0, 30))
		boat.rotation.y = 0.3
		if not p.in_boat:
			boat.board()
		Game.rig.yaw = 0.3 + PI + 1.4
		Game.rig.pitch = -0.35
		Game.rig.snap()
		await _wait(0.5)
		boat.sail_up = true
		await _wait(4.0)
		await _shot("sea_1_sailing")
		Input.action_press("move_left", 0.5)
		await _wait(2.5)
		await _shot("sea_2_turning")
		Input.action_release("move_left")
		await _wait(3.0)
		await _shot("sea_3_open")
		boat.sail_up = false
		print("CAMSTAT sea turn %.4f jump %.3f len %.2f open %.2f" % [max_turn, max_jump, Game.rig.cur_len, Game.rig.get("openness")])
	if _want("monkey"):
		# Monkeyshine: sail north through the START gate toward the dock
		var mk = w.monkey_isle
		var boat = Game.boat
		boat.unlocked = true
		boat.sail_up = false
		boat.speed = 0.0
		boat.global_position = mk.to_global(Vector3(0, 0, 128))
		boat.rotation.y = PI
		if not p.in_boat:
			boat.board()
		Game.rig.yaw = 0.0
		Game.rig.pitch = -0.3
		Game.rig.snap()
		await _wait(0.5)
		boat.sail_up = true
		await _wait(1.5)
		for i in 6:
			await _wait(0.45)
			await _shot("monkey_%d_gate" % i)
		boat.sail_up = false
		boat.speed = 0.0
		await _wait(1.0)
		# and on foot at the end of the dock, by Admiral Nanners
		boat.occupied = false
		p.exit_boat(mk.to_global(Vector3(0, 1.4, 74)))
		await _wait(0.3)
		_place(mk.to_global(Vector3(0, 1.4, 74)), 0.0)   # camera north of her, looking out to sea
		await _wait(1.0)
		await _shot("monkey_7_dock_seaward")
		_place(mk.to_global(Vector3(0, 1.4, 74)), PI)
		await _wait(1.0)
		Input.action_press("move_forward")
		await _wait(1.6)
		_release()
		await _wait(0.6)
		await _shot("monkey_8_swim_gate")
		print("CAMSTAT monkey turn %.4f jump %.3f len %.2f open %.2f" % [max_turn, max_jump, Game.rig.cur_len, Game.rig.get("openness")])
	if _want("glide"):
		var vi = w.veggie_isle
		var pyr = vi.pyramids
		if p.in_boat:
			Game.boat.occupied = false
			p.exit_boat(pyr.rack.global_position + Vector3(0, 0.3, 0.8))
		p.global_position = pyr.rack.global_position + Vector3(0, 0.3, 0.8)
		await _wait(0.2)
		Game.unlock_time = 0.0
		pyr.rack.interact()
		await _wait(1.2)
		await _shot("glide_1_launch")
		await _wait(2.5)
		await _shot("glide_2_flight")
		# straight at the volcano smoke, hands off
		var g = p.glider
		var volc: Vector3 = vi.to_global(Vector3(vi.VC.x, 0, vi.VC.y))
		var sm: Vector3 = vi.smoke.global_position
		var from: Vector3 = Vector3(sm.x, sm.y + 14.0, sm.z) + Vector3(-30, 0, -8)
		var to_dir: Vector3 = (Vector3(sm.x, from.y, sm.z) - from).normalized()
		if g.worn:
			g.stow("")
		p.global_position = from
		await _wait(0.05)
		p.global_position = from
		g.launch(to_dir, 13.0)
		Game.rig.yaw = atan2(to_dir.x, to_dir.z) + PI
		Game.rig.pitch = -0.2
		Game.rig.snap()
		for i in 5:
			await _wait(0.6)
			await _shot("glide_%d_smoke" % (3 + i))
		print("CAMSTAT glide turn %.4f jump %.3f len %.2f open %.2f volc %s" % [max_turn, max_jump, Game.rig.cur_len, Game.rig.get("openness"), str(volc)])
		if g.worn:
			g.stow("")
	if _want("horse"):
		var at: Vector3 = main.home.spawn_point()
		_place(at, 0.0)
		var h = HorseScript.spawn(main, at + Vector3(2, 0.2, 2), HorseScript.preset(HorseScript.preset_names()[0]), "Testy")
		await _wait(0.3)
		h.mount(p)
		Game.rig.yaw = 1.2
		Game.rig.snap()
		await _wait(0.5)
		Input.action_press("move_forward")
		Input.action_press("move_left", 0.4)
		await _wait(4.0)
		await _shot("horse_1_ride")
		_release()
		print("CAMSTAT horse turn %.4f jump %.3f len %.2f open %.2f" % [max_turn, max_jump, Game.rig.cur_len, Game.rig.get("openness")])
	get_tree().quit()


func _want(n: String) -> bool:
	max_turn = 0.0
	max_jump = 0.0
	return only.is_empty() or only.has(n)


func _place(at: Vector3, yaw: float) -> void:
	var p = Game.player
	p.global_position = at
	p.velocity = Vector3.ZERO
	Game.rig.yaw = yaw
	Game.rig.pitch = -0.3
	Game.rig.snap()


func _release() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		Input.action_release(a)


## Wait `s` seconds of game time, tracking the camera's steadiness.
func _wait(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	var cam: Camera3D = Game.rig.cam
	var prev: Transform3D = cam.global_transform
	var prev_f: Vector3 = Game.rig.global_position
	var skip := 3   # placements and snaps are deliberate jumps
	while Time.get_ticks_msec() - t0 < int(s * 1000.0):
		await get_tree().process_frame
		var now: Transform3D = cam.global_transform
		var f: Vector3 = Game.rig.global_position
		if skip > 0:
			skip -= 1
		elif cam.current:
			max_turn = maxf(max_turn, prev.basis.z.angle_to(now.basis.z))
			max_jump = maxf(max_jump, absf((now.origin - prev.origin).length() - (f - prev_f).length()))
		prev = now
		prev_f = f


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + n + ".png")
