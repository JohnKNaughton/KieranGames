extends Node
## Screenshot tour of Wren's acrobatics and Spout (dev aid, not a test).
## Run (windowed): godot --path <proj> res://scenes/moves_shots.tscn -- --movetour=<dir>

var main
var dir := "user://moves_shots"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_enabled = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--movetour="):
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


func view(p, yaw: float, pitch: float = -0.2) -> void:
	Game.rig.yaw = yaw
	Game.rig.pitch = pitch
	Game.rig.snap()


func _run() -> void:
	await phys(5)
	var hud = Game.hud
	var p = Game.player
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	main.on_game_start()
	await phys(30)
	# the shed, from the village side
	var home: Node3D = null
	for n in get_tree().get_nodes_in_group("interactable"):
		if str(n.get("npc_name")) == "Pell":
			home = n
	if home:
		var shed: Node3D = home.get_parent()
		var front: Vector3 = shed.global_transform * Vector3(0, 0.5, 13)
		p.global_position = front
		await phys(20)
		var to: Vector3 = shed.global_position - p.global_position
		p.model.rotation.y = atan2(to.x, to.z)
		view(p, atan2(-to.x, -to.z), -0.15)
		await phys(10)
		await shot("m01_shed")
		p.global_position = shed.global_transform * Vector3(0, 0.5, 2.0)
		await phys(20)
		view(p, atan2(-to.x, -to.z), -0.3)
		await phys(5)
		await shot("m02_shed_inside")
	# Spout on her back
	Game.give_item("spout", false)
	Game.slot_item = "spout"
	await phys(10)
	var yaw: float = p.model.rotation.y
	view(p, yaw + PI * 0.85, -0.2)
	await phys(10)
	await shot("m03_spout_back")
	# hover with jets
	p.pack.nozzle = "hover"
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	await phys(16)
	Input.action_press("item")
	await phys(30)
	view(p, yaw + PI * 0.6, -0.1)
	await phys(3)
	await shot("m04_hover")
	Input.action_release("item")
	await phys(60)
	# spray
	p.pack.nozzle = "spray"
	Input.action_press("item")
	await phys(20)
	view(p, yaw + PI * 0.5, -0.15)
	await phys(3)
	await shot("m05_spray")
	Input.action_release("item")
	Game.slot_item = ""
	await phys(20)
	# open grass in front of the shed, facing the village
	if home:
		var shed: Node3D = home.get_parent()
		p.global_position = shed.global_transform * Vector3(0, 0.6, 14)
		var away: Vector3 = shed.global_transform.basis * Vector3(0, 0, 1)
		view(p, atan2(-away.x, -away.z), -0.2)
		p.model.rotation.y = atan2(away.x, away.z)
		await phys(30)
	yaw = p.model.rotation.y
	Game.slot_item = "spout"
	p.pack.water = 100.0
	p.pack.nozzle = "hover"
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	await phys(16)
	Input.action_press("item")
	await phys(30)
	view(p, yaw + PI * 0.6, -0.1)
	await phys(3)
	await shot("m04b_hover_out")
	Input.action_release("item")
	await phys(60)
	p.pack.nozzle = "spray"
	Input.action_press("item")
	await phys(20)
	view(p, yaw + PI * 0.5, -0.15)
	await phys(3)
	await shot("m05b_spray_out")
	Input.action_release("item")
	Game.slot_item = ""
	await phys(20)
	# crouch
	Input.action_press("crouch")
	await phys(15)
	view(p, yaw + PI * 0.5, -0.15)
	await phys(3)
	await shot("m06_crouch")
	view(p, yaw + PI, -0.2)
	# backflip mid-air
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await phys(16)
	await shot("m07_backflip")
	await phys(60)
	# long jump
	view(p, yaw + PI, -0.2)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await phys(30)
	Input.action_press("crouch")
	await phys(2)
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await phys(12)
	view(p, p.model.rotation.y + PI * 0.5, -0.1)
	await shot("m08_longjump")
	view(p, p.model.rotation.y + PI, -0.2)
	await phys(30)
	# dive -> slide
	view(p, p.model.rotation.y + PI, -0.2)
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	await phys(14)
	Input.action_press("attack")
	await phys(2)
	Input.action_release("attack")
	await phys(6)
	view(p, p.model.rotation.y + PI * 0.5, -0.1)
	await shot("m09_dive")
	for i in 60:
		await get_tree().physics_frame
		if p.state == "slide":
			break
	await phys(4)
	view(p, p.model.rotation.y + PI * 0.5, -0.1)
	await shot("m10_slide")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await phys(60)
	# ground pound hang + land
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	await phys(18)
	Input.action_press("crouch")
	await phys(2)
	Input.action_release("crouch")
	await phys(6)
	await shot("m11_pound_flip")
	for i in 60:
		await get_tree().physics_frame
		if p.state == "pound_land":
			break
	await shot("m12_pound_land")
	get_tree().quit()
