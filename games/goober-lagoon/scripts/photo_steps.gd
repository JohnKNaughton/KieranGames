extends RefCounted
## Photo Mode checks (photo agent). Driven by side_steps.gd:
##   await preload("res://scripts/photo_steps.gd").run(T)
## Open / options / radius / shutter / close-restores-state / Photos tab.
## Headless can't render a frame, so the shutter returns "" there; the PNG
## writer is then fed a generated image to test the save path itself.

const PM = preload("res://scripts/photo_mode.gd")


static func run(T) -> void:
	var pm = PM.inst()
	T.check("photo: PhotoMode node lives under the HUD", pm != null)
	if pm == null:
		return
	var p = Game.player
	var tree: SceneTree = p.get_tree()
	T.tp(Game.main.home.spawn_point())
	await T.frames(4)
	await T.idle()
	var was_paused: bool = tree.paused
	var pos0: Vector3 = p.global_position
	var tod0: float = float(Game.main.time_of_day)
	var arm0: Vector3 = p.arm_r.rotation
	var cam0: Camera3D = p.get_viewport().get_camera_3d()
	var ok: bool = pm.open()
	await T.frames(2)
	T.check("photo: opens (game frozen, photo camera current)", ok and pm.active and tree.paused and pm.cam != null and pm.cam.current, "%s %s %s" % [ok, pm.active, tree.paused])
	# a pause-menu press is swallowed while framing a shot
	var ev := InputEventAction.new()
	ev.action = "menu"
	ev.pressed = true
	Input.parse_input_event(ev)
	await T.frames(2)
	var ev2 := InputEventAction.new()
	ev2.action = "menu"
	ev2.pressed = false
	Input.parse_input_event(ev2)
	await T.frames(2)
	T.check("photo: pause menu stays shut in photo mode", not T.hud.menu_open and pm.active)
	pm.change("filter", 1)
	pm.change("frame", 1)
	pm.change("pose", 1)
	pm.change("dof", 1)
	pm.change("time", 1)
	await T.frames(3)
	T.check("photo: options cycle (filter, frame, pose, blur, time)", pm.filter == 1 and pm.frame == 1 and pm.POSES[pm.pose] == "Wave" and pm.dof == 1 and absf(float(Game.main.time_of_day) - fmod(tod0 + 1.0, 24.0)) < 0.01)
	var hand: Vector3 = -p.arm_r.global_basis.y.normalized()
	T.check("photo: Wave pose lifts Wren's arm", hand.y > 0.5, "hand %s rot %s state %s boat %s ride %s" % [hand, p.arm_r.rotation, p.state, p.in_boat, p.get("riding")])
	pm.cam_pos = p.global_position + Vector3(100, 5, 0)
	pm._clamp_cam()
	T.check("photo: free camera stays within its radius of Wren", pm.cam_pos.distance_to(p.global_position + Vector3(0, 1, 0)) <= PM.RADIUS + 0.01)
	var path: String = await pm.take_photo()
	var headless := DisplayServer.get_name() == "headless"
	if path == "" and headless:
		print("      (headless: no rendered frame; testing the PNG writer with a generated image)")
		var img := Image.create(64, 36, false, Image.FORMAT_RGB8)
		img.fill(Color("2aa198"))
		path = pm.save_image(img)
	T.check("photo: PNG written to user://photos with a timestamp", path.begins_with(PM.PHOTO_DIR + "/zaa_") and FileAccess.file_exists(path) and pm.list_photos().has(path), path)
	T.check("photo: gallery thumbnail loads", pm.thumb(path, 64) != null)
	pm.close()
	T.check("photo: closes and restores the game", not pm.active and tree.paused == was_paused and p.global_position.distance_to(pos0) < 0.05 and absf(float(Game.main.time_of_day) - tod0) < 0.01 and Basis.from_euler(p.arm_r.rotation).is_equal_approx(Basis.from_euler(arm0)) and not pm.cam.current and Game.hud.visible and p.get_viewport().get_camera_3d() == cam0,
		"active=%s paused=%s/%s moved=%.3f tod=%.2f/%.2f arm=%s/%s pmcam=%s hud=%s cam=%s/%s" % [pm.active, tree.paused, was_paused, p.global_position.distance_to(pos0), float(Game.main.time_of_day), tod0, p.arm_r.rotation, arm0, pm.cam.current, Game.hud.visible, p.get_viewport().get_camera_3d(), cam0])
	await T.frames(2)
	T.hud._open_menu()
	T.hud._set_tab(T.hud.TABS.find("photos"))
	await T.frames(2)
	T.check("photo: Photos tab shows the gallery", T.hud.TABS.has("photos") and T.hud.menu_content.get_child_count() >= 4)
	T.hud._close_overlays()
	await T.frames(2)
	# tidy up the test photo
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Game.flags.erase("photo_last")
	Game.flags.erase("photos_taken")
	tree.paused = was_paused
