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
	await _round3(co, p)
	get_tree().quit()


func _ashore(p, at: Vector3) -> void:
	var b = Game.boat
	if p.in_boat:
		b.occupied = false
		b.sail_up = false
		b.speed = 0.0
		p.exit_boat(at)
	else:
		p.global_position = at
	p.velocity = Vector3.ZERO
	Game.rig.snap()


func _cam_fwd() -> Vector3:
	var cf: Vector3 = -Game.rig.cam.global_transform.basis.z
	cf.y = 0.0
	return cf.normalized()


## Round 3: riding the horse tower, a somersault, gliding in a V, climbing.
func _round3(co, p) -> void:
	var spawn: Vector3 = main.home.spawn_point()
	_ashore(p, spawn + Vector3(0, 0.3, 0))
	await phys(40)
	for h in co.helpers:
		h.place_near_p1()
	await phys(30)
	# horse
	var HorseS = load("res://scripts/horse.gd")
	var cf := _cam_fwd()
	var hz = HorseS.spawn(main, p.global_position + cf * 2.5 + Vector3(0, 0.3, 0), HorseS.preset("chestnut"), "ShotHorse")
	await phys(3)
	hz.mount(p)
	await phys(70)
	Game.rig.yaw = hz.rotation.y + PI * 0.6
	Game.rig.snap()
	await phys(10)
	await shot("c09_horse")
	var riders: Array = co.horse_riders()
	for i in mini(2, riders.size()):
		riders[i].sim = {"jump": true}
	await phys(2)
	for r in riders:
		r.sim = {}
	await phys(14)
	await shot("c10_horse_hop")
	hz.dismount()
	await phys(40)
	hz.queue_free()
	# glider: P1 takes off high up, everyone launches with her and flies in a V
	cf = _cam_fwd()
	p.global_position = spawn + Vector3(0, 70, 0)
	p.velocity = Vector3.ZERO
	for h in co.helpers:
		h.global_position = p.global_position - cf * 3.0 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
		h.velocity = Vector3.ZERO
	Game.rig.snap()
	await phys(1)
	var gl = load("res://scripts/glider.gd").attach(p)
	gl.launch(cf, 13.0)
	await phys(200)
	await shot("c11_glide")
	Game.rig.yaw += PI * 0.35
	await phys(30)
	await shot("c12_glide_side")
	gl.stow("")
	# climbing: a tall block in front of P1, three helpers on it
	_ashore(p, spawn + Vector3(0, 0.3, 0))
	await phys(30)
	for h in co.helpers:
		h.start_toss()
	await phys(70)
	cf = _cam_fwd()
	var side := Vector3(-cf.z, 0, cf.x)
	var gy: float = p.global_position.y
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(9, 12, 1)
	cs.shape = bx
	wall.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = bx.size
	mi.mesh = bm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color("9c8a72")
	mi.material_override = mm
	wall.add_child(mi)
	main.add_child(wall)
	var wc: Vector3 = p.global_position + cf * 7.0
	wall.global_position = Vector3(wc.x, gy + 5.5, wc.z)
	wall.look_at(wall.global_position + cf, Vector3.UP)
	await phys(2)
	var climbers: Array = co.helpers.slice(0, 3)
	for i in climbers.size():
		var h = climbers[i]
		h.global_position = p.global_position + cf * 5.9 + side * (float(i) - 1.0) * 2.2 + Vector3(0, 0.3, 0)
		h.velocity = Vector3.ZERO
		h.sim = {"move": Vector2(0, -1)}
	await phys(90)
	for h in climbers:
		h.sim = {}
	await phys(5)
	await shot("c13_climb")
	wall.queue_free()
	# a player restored from the save whose pad isn't plugged in yet
	var last = co.helpers.back()
	var wn: int = last.num
	var wc2: int = last.char_i
	co.remove(last)
	co.pending.append({"num": wn, "char": wc2})
	var hud = Game.hud
	hud._open_menu()
	hud._set_tab(hud.TABS.find("coop"))
	co.menu_idx = co._rows().size() - 2
	hud._build_tab()
	await get_tree().process_frame
	await shot("c14_tab_waiting")
	hud._close_overlays()
