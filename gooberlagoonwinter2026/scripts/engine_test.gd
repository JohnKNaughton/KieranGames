extends Node
## Engine/controls test: lock-on, dodge, step-up, input buffer, save + continue.
## Run: godot --headless --path <project> res://scenes/engine_test.tscn

const Enemies = preload("res://scripts/enemies.gd")
const HorseScript = preload("res://scripts/horse.gd")

var main
var fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.SAVE_PATH = "user://engine_test_save.json"
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	if Game.has_meta("etest_stage"):
		_stage2()
	else:
		_stage1()


func check(step: String, cond: bool, detail: String = "") -> void:
	if not cond:
		fails += 1
	print("PASS  " if cond else "FAIL  ", step, ("   -- " + detail) if detail != "" and not cond else "")


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func press(action: String) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	Input.action_release(action)
	await phys(3)


func _stage1() -> void:
	await frames(3)
	_lint_inner_static_vars()
	_guard_quit_drain()
	var hud = Game.hud
	var p = Game.player
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	preload("res://scripts/minigame_ui.gd").allow_retry = false   # UX agent: no "Play again?" choice for the auto-answerer
	main.on_game_start()
	Game.give_item("sword", false)
	await phys(10)
	# settle first: standing, able to act, rested (a jump needs all three)
	for i in 240:
		if p.is_on_floor() and Game.can_act() and p.state == "normal":
			break
		await get_tree().physics_frame
	Game.stamina = 100.0
	# --- buffer: press + release inside a single frame is not lost
	Input.action_press("jump")
	Input.action_release("jump")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_SPACE
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev2 := ev.duplicate()
	ev2.pressed = false
	Input.parse_input_event(ev2)
	var live: bool = Game.peek("jump")
	# the parsed key events are flushed on the next frames: give it a few
	for i in 12:
		await get_tree().physics_frame
		if p.velocity.y > 2.0 or not p.is_on_floor():
			break
	check("buffer: same-frame tap jumps", p.velocity.y > 2.0 or not p.is_on_floor(), "vy %.2f live_after_tap=%s live_now=%s coyote=%.2f st=%.0f can=%s state=%s" % [p.velocity.y, live, Game.peek("jump"), p.coyote, Game.stamina, Game.can_act(), p.state])
	await phys(60)
	# --- lock-on
	var f: Vector3 = p._facing()
	var cf: Vector3 = -Game.rig.cam.global_basis.z
	cf.y = 0
	var crab = Enemies.crab(main, p.global_position + cf.normalized() * 6.0 + Vector3(0, 0.5, 0))
	crab.cd = 9999.0   # harmless: this section tests targeting, not damage
	await phys(5)
	await press("lock_on")
	check("lock-on: target acquired", p.lock_target == crab, str(p.lock_target))
	await frames(10)
	check("camera: lock mode", Game.rig.mode == "lock", Game.rig.mode)
	var to: Vector3 = crab.global_position - p.global_position
	await phys(20)
	to = crab.global_position - p.global_position
	var face: Vector3 = p._facing()
	check("lock-on: Wren faces target", face.dot(Vector3(to.x, 0, to.z).normalized()) > 0.8, "dot %.2f" % face.dot(Vector3(to.x, 0, to.z).normalized()))
	Game.stamina = 100.0
	await press("roll")
	check("lock-on: roll -> backflip dodge", p.state == "dodge" and p.dodge_kind == "backflip", p.state + "/" + p.dodge_kind)
	await phys(80)
	check("dodge ends", p.state == "normal", p.state)
	await press("lock_on")
	check("lock-on: released", p.lock_target == null)
	crab.queue_free()
	await phys(3)
	await press("lock_on")
	check("lock-on with no enemy recenters", p.lock_target == null and Game.rig.recenter_t > 0.0)
	# --- attack combo buffer
	await phys(30)
	await press("attack")
	check("attack: tap starts swing", p.state == "attack", p.state)
	await phys(40)
	# --- step-up: walk into a 0.4 m lip
	var y0: float = p.global_position.y
	var fwd: Vector3 = -Game.rig.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var lip := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(6, 0.4, 6)
	cs.shape = bx
	lip.add_child(cs)
	main.add_child(lip)
	lip.global_position = p.global_position + fwd * 4.0 + Vector3(0, 0.2, 0)
	lip.look_at(lip.global_position + fwd, Vector3.UP)
	await phys(2)
	Input.action_press("move_forward")
	await phys(60)
	Input.action_release("move_forward")
	await phys(5)
	check("step-up: climbed 0.4 m lip", p.global_position.y > y0 + 0.3, "y %.2f -> %.2f" % [y0, p.global_position.y])
	lip.queue_free()
	await _climb_tests(p)
	# --- triple jump: run, jump on each landing; hops get higher
	await phys(30)
	Input.action_press("move_forward")
	await phys(25)
	var peaks: Array = []
	var chains: Array = []
	for hop in 3:
		Game.stamina = 100.0
		var base_y: float = p.global_position.y
		Input.action_press("jump")
		await phys(2)
		Input.action_release("jump")
		var peak := base_y
		var ch := 0
		for i in 150:
			await get_tree().physics_frame
			peak = maxf(peak, p.global_position.y)
			ch = maxi(ch, p.jump_chain)
			if i > 5 and p.is_on_floor():
				break
		peaks.append(peak - base_y)
		chains.append(ch)
	Input.action_release("move_forward")
	var pk := "heights %.2f / %.2f / %.2f, chain %s" % [peaks[0], peaks[1], peaks[2], str(chains)]
	print("      triple jump ", pk)
	check("triple jump: hops chain 1-2-3", chains == [1, 2, 3], pk)
	check("triple jump: each hop higher", peaks[1] > peaks[0] + 0.5 and peaks[2] > peaks[1] + 0.8, pk)
	# --- backflip / side somersault / long jump / wall kick / ground pound / dive
	await preload("res://scripts/moves_test.gd").run(self, p)
	await phys(30)
	await _wind_tests(p)
	await phys(10)
	await _safety_tests(p)
	await _horse_tests(p)
	await preload("res://scripts/ui_test.gd").run(self, p)   # UI: item-slot cycling
	Game.glass = 0   # running around may have picked up a shard
	# --- save
	Game.started = true
	Game.add_glass(77)
	Game.set_flag("etest_flag")
	Game.max_gems = 7
	Game.health = 9
	Game.give_item("bow", false)
	Game.arrows = 13
	Game.bombs = 4
	Game.slot_item = "sword"
	Game.visited[Vector2i(3, 1)] = true
	Game.visited[Vector2i(1, -1)] = true
	Game.visited[Vector2i(0, 7)] = true   # a southern sea-grid square
	Game.set_meta("etest_visited", Game.visited.duplicate())
	Game.save_game()
	check("save: file written", FileAccess.file_exists(Game.SAVE_PATH))
	Game.set_meta("etest_stage", 2)
	Game.set_meta("etest_fails", fails)   # stage 2 runs in a reloaded scene: carry the count
	Game.set_meta("etest_pos", p.last_safe)
	Game.glass = 0
	Game.flags.clear()
	check("continue: starts", Game.continue_game())


func _stage2() -> void:
	await frames(6)
	await phys(5)
	var p = Game.player
	check("continue: title skipped", not Game.hud.title_open and not get_tree().paused)
	check("continue: glass restored", Game.glass == 77, str(Game.glass))
	check("continue: flag restored", Game.flag("etest_flag"))
	check("continue: has sword", Game.has("sword"))
	check("continue: Health Gems + health restored", Game.max_gems == 7 and Game.health == 9, "%d / %d" % [Game.max_gems, Game.health])
	check("continue: ammo, items, slot, map restored", Game.arrows == 13 and Game.bombs == 4 and Game.has("bow") and Game.slot_item == "sword" and Game.visited.has(Vector2i(3, 1)), "arrows %d bombs %d slot %s" % [Game.arrows, Game.bombs, Game.slot_item])
	var vis: Dictionary = Game.get_meta("etest_visited")
	check("continue: visited squares unchanged (old grid, secret row, southern grid)", Game.visited == vis, "%s vs %s" % [str(Game.visited.keys()), str(vis.keys())])
	var want: Vector3 = Game.get_meta("etest_pos")
	check("continue: position restored", p.global_position.distance_to(want) < 2.0, str(p.global_position) + " vs " + str(want))
	# --- horse: WORLD would spawn the stable horses; the saved one comes back ridden
	var hwant: Vector3 = Game.get_meta("etest_horse_pos", Vector3.ZERO)
	var horse = HorseScript.spawn(main, hwant + Vector3(9, 0, 0), HorseScript.preset("chestnut"), "Testy")
	await phys(12)
	check("horse save: position restored", horse.global_position.distance_to(hwant) < 1.5, str(horse.global_position) + " vs " + str(hwant))
	check("horse save: still ridden after continue", p.riding == horse and Game.horse_with == "Testy", str(p.riding) + " / " + Game.horse_with)
	Game.delete_save()   # main + .bak + .tmp
	fails += int(Game.get_meta("etest_fails", 0))
	print("==== ENGINE TEST DONE: %d failed ====" % fails)
	get_tree().quit(1 if fails > 0 else 0)


## Exit-crash guard: a `static var` inside an inner class leaks its whole script
## graph at exit in Godot 4.6 ("N resources still in use", then a segfault).
## Keep static caches on the outer script.
func _lint_inner_static_vars() -> void:
	var bad: Array = []
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd"):
			continue
		var src := FileAccess.get_file_as_string("res://scripts/" + f)
		var ln := 0
		for line in src.split("
"):
			ln += 1
			if line.begins_with("	") and line.strip_edges().begins_with("static var "):
				bad.append("%s:%d" % [f, ln])
	check("exit safety: no static var inside inner classes", bad.is_empty(), str(bad))


## Exit-crash guard: quitting while LOD jobs ran on worker threads freed their
## ImporterMesh mid-job ("FATAL: Index p_index = 0 is out of bounds"; first
## launches hit it most, as the sound renders keep the workers busy longer).
func _guard_quit_drain() -> void:
	var GM = load("res://scripts/gfx_mesh.gd")
	var arr: Array = GM.arrays(preload("res://scripts/toon.gd").sphere_mesh(1.0, 2.0, 48, 24))
	GM._lod_queue(ArrayMesh.new(), arr)
	var queued: int = GM.lods_pending()
	GM.wait_lods()
	var src := FileAccess.get_file_as_string("res://scripts/eng_safety.gd")
	check("exit safety: LOD jobs drain before the static caches are freed", queued > 0 and GM.lods_pending() == 0 and src.contains("wait_lods()"), "queued %d, left %d" % [queued, GM.lods_pending()])


func _wall(p, dist: float, hgt: float) -> StaticBody3D:
	var fwd: Vector3 = -Game.rig.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var w := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(8, hgt, 3)
	cs.shape = bx
	w.add_child(cs)
	main.add_child(w)
	w.global_position = p.global_position + fwd * (dist + 1.5) + Vector3(0, hgt * 0.5 - 0.3, 0)
	w.look_at(w.global_position + fwd, Vector3.UP)
	return w


func _climb_tests(p) -> void:
	await phys(20)
	var y0: float = p.global_position.y
	var w := _wall(p, 2.0, 5.0)
	await phys(2)
	Game.stamina = 100.0
	Input.action_press("move_forward")
	var grabbed := false
	var top := false
	var peak_st := 100.0
	for i in 420:
		await get_tree().physics_frame
		if p.state == "climb":
			grabbed = true
		peak_st = minf(peak_st, Game.stamina)
		if grabbed and p.state == "normal" and p.is_on_floor() and p.global_position.y > y0 + 4.0:
			top = true
			break
	Input.action_release("move_forward")
	check("climb: pushing into a wall grabs it", grabbed)
	check("climb: climbs up and mantles onto the top", top, "y %.2f -> %.2f state %s" % [y0, p.global_position.y, p.state])
	check("climb: drains stamina", peak_st < 95.0, "min stamina %.1f" % peak_st)
	w.queue_free()
	await phys(2)
	p.global_position = Vector3(p.global_position.x, y0 + 0.2, p.global_position.z)
	p.velocity = Vector3.ZERO
	await phys(40)
	# --- tall wall: climbing until the stamina runs out, then she lets go
	var y1: float = p.global_position.y
	var tall := _wall(p, 2.0, 60.0)
	await phys(2)
	Game.stamina = 30.0
	Input.action_press("move_forward")
	var fell := false
	var was := false
	for i in 600:
		await get_tree().physics_frame
		if p.state == "climb":
			was = true
		elif was and not p.is_climbing:
			fell = true
			break
	Input.action_release("move_forward")
	check("climb: out of stamina -> lets go", was and fell and Game.exhausted, "was %s fell %s st %.1f" % [was, fell, Game.stamina])
	await phys(90)
	check("climb: landed safely after slipping", p.is_on_floor() and absf(p.global_position.y - y1) < 1.0, "y %.2f vs %.2f" % [p.global_position.y, y1])
	# --- climb-jump lunge
	Game.stamina = 100.0
	Game.exhausted = false
	await phys(60)
	Game.stamina = 100.0
	var tw_to: Vector3 = tall.global_position - p.global_position
	Game.rig.yaw = atan2(-tw_to.x, -tw_to.z)   # the camera swung round during the climb
	await phys(2)
	Input.action_press("move_forward")
	for i in 150:
		await get_tree().physics_frame
		if p.state == "climb":
			break
	Input.action_release("move_forward")
	var cy: float = p.global_position.y
	var st0: float = Game.stamina
	await press("jump")
	await phys(20)
	check("climb: jump lunges up the wall", p.state == "climb" and p.global_position.y > cy + 1.2 and Game.stamina < st0 - 15.0, "dy %.2f st %.1f" % [p.global_position.y - cy, Game.stamina])
	await press("roll")
	await phys(60)
	check("climb: roll lets go", not p.is_climbing and p.is_on_floor(), p.state)
	tall.queue_free()
	Game.stamina = 100.0
	Game.exhausted = false
	await phys(30)
	# --- pillar: shimmy sideways round its outside corner without falling off
	var y3: float = p.global_position.y
	var pil := StaticBody3D.new()
	var pcs := CollisionShape3D.new()
	var pbx := BoxShape3D.new()
	pbx.size = Vector3(2.4, 14, 2.4)
	pcs.shape = pbx
	pil.add_child(pcs)
	main.add_child(pil)
	var pf: Vector3 = -Game.rig.global_basis.z
	pf.y = 0
	pf = pf.normalized()
	pil.global_position = p.global_position + pf * 2.6 + Vector3(0, 6.7, 0)
	pil.look_at(pil.global_position + pf, Vector3.UP)
	var pto: Vector3 = pil.global_position - p.global_position
	Game.rig.yaw = atan2(-pto.x, -pto.z)
	await phys(2)
	Game.stamina = 100.0
	Input.action_press("move_forward")
	for i in 120:
		await get_tree().physics_frame
		if p.state == "climb":
			break
	Input.action_release("move_forward")
	var n0: Vector3 = p.climb_n
	Input.action_press("move_right")
	var turned := false
	for i in 240:
		await get_tree().physics_frame
		if p.state != "climb":
			break
		if p.climb_n.dot(n0) < 0.3:
			turned = true
			break
	Input.action_release("move_right")
	check("climb: wraps round a pillar corner", turned and p.state == "climb", "turned %s state %s" % [turned, p.state])
	await press("roll")
	await phys(60)
	pil.queue_free()
	p.global_position.y = y3 + 0.3
	await phys(20)
	Game.stamina = 100.0
	# --- low wall (1 m): she vaults onto it instead of clinging
	var y2: float = p.global_position.y
	var low := _wall(p, 1.5, 1.3)
	var lw_to: Vector3 = low.global_position - p.global_position
	Game.rig.yaw = atan2(-lw_to.x, -lw_to.z)
	await phys(2)
	Input.action_press("move_forward")
	var vaulted := false
	var clung := false
	for i in 200:
		await get_tree().physics_frame
		if p.state == "climb":
			clung = true
		if p.state == "mantle":
			vaulted = true
		if vaulted and p.state == "normal" and p.is_on_floor():
			break
	Input.action_release("move_forward")
	check("climb: vaults a low wall", vaulted and not clung and p.global_position.y > y2 + 0.8, "vault %s clung %s dy %.2f" % [vaulted, clung, p.global_position.y - y2])
	low.queue_free()
	await phys(10)
	p.global_position.y = y2 + 0.3
	await phys(30)


## Soft-lock guards: out of arrows inside a keep -> a refill drops; falling
## out of the world -> back on solid ground.
func _safety_tests(p) -> void:
	var back: Vector3 = p.global_position
	var plat := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(12, 1, 12)
	cs.shape = bx
	plat.add_child(cs)
	main.add_child(plat)
	plat.global_position = Vector3(back.x, 99.5, back.z)
	p.global_position = Vector3(back.x, 100.2, back.z)
	p.velocity = Vector3.ZERO
	await phys(10)
	Game.give_item("bow", false)
	Game.arrows = 0
	var got := false
	for i in 600:
		await get_tree().physics_frame
		if Game.arrows > 0:
			got = true
			break
	check("safety: out of arrows in a keep -> a refill drops", got, "arrows %d" % Game.arrows)
	# fall out of the world
	p.last_safe = Vector3(back.x, 100.2, back.z)
	p.global_position = Vector3(back.x + 40.0, -40.0, back.z)
	var hp_fall: int = Game.health
	await phys(5)
	# overworld: the gentle "Whoops!" poof (a short fade) puts her back, no damage
	for i in 120:
		if not p.whoopsing and p.global_position.y > 99.0:
			break
		await get_tree().physics_frame
	check("safety: fell out of the world -> back on solid ground", p.global_position.y > 99.0, str(p.global_position))
	check("safety: the overworld fall costs no health (Whoops!)", Game.health == hp_fall and Game.lock_count == 0, "%d -> %d" % [hp_fall, Game.health])
	plat.queue_free()
	p.global_position = back
	p.last_safe = back
	p.velocity = Vector3.ZERO
	await phys(20)


## Sail top speed vs the wind: x1.30 with it, x1.15 crosswind, x1.00 into it.
## The boat is held in place each frame so only its speed evolves.
func _wind_tests(p) -> void:
	var boat = Game.boat
	var back: Vector3 = p.global_position
	Game.set_meta("wind_lock", true)
	Game.wind_strength = 0.5
	var spot: Vector3 = Game.cell_center(2, 2) + Vector3(150, 0, 150)   # open sea
	boat.unlocked = true
	boat.global_position = spot
	boat.rotation.y = 0.0
	boat.board()
	await phys(10)
	var tops := {}
	for k in [["against", Vector2(0, -1)], ["with", Vector2(0, 1)], ["cross", Vector2(1, 0)]]:
		Game.wind_dir = k[1]
		boat.speed = 0.0
		boat.straight_t = 0.0
		boat.sail_up = true
		var top := 0.0
		var calm := 0
		for i in 1800:
			await get_tree().physics_frame
			boat.global_position = Vector3(spot.x, boat.global_position.y, spot.z)
			boat.rotation.y = 0.0
			if boat.speed > top + 0.01:
				top = boat.speed
				calm = 0
			else:
				calm += 1
				if calm > 300:   # past the straight-course boost ramp
					break
		tops[k[0]] = top
		tops[k[0] + "_sail"] = boat.sail_node.rotation
		boat.sail_up = false
		boat.speed = 0.0
		await phys(5)
	var a: float = maxf(tops["against"], 0.01)
	var info := "against %.2f with %.2f cross %.2f" % [tops["against"], tops["with"], tops["cross"]]
	print("      wind ", info)
	check("wind: sailing with the wind ~1.30x into it", absf(tops["with"] / a - 1.30) < 0.03, info)
	check("wind: crosswind ~1.15x into it", absf(tops["cross"] / a - 1.15) < 0.03, info)
	var sw: Vector3 = tops["with_sail"]
	var sc: Vector3 = tops["cross_sail"]
	var sa: Vector3 = tops["against_sail"]
	var sinfo := "with %s cross %s against %s" % [str(sw), str(sc), str(sa)]
	print("      sail ", sinfo)
	check("wind: running downwind the sail squares up and bellies forward", absf(sw.y) < 0.15 and sw.x < -0.1, sinfo)
	check("wind: crosswind swings the yard round", absf(sc.y) > 0.6, sinfo)
	check("wind: head-on the sail goes slack", sa.x > 0.0, sinfo)
	boat.occupied = false
	boat.sail_up = false
	p.exit_boat(back)
	p.global_position = back
	p.velocity = Vector3.ZERO
	Game.rig.snap()
	Game.remove_meta("wind_lock")
	# --- calling the wind (late-game item): swings round in ~1.5 s and holds
	var heard := [false]
	var cb := func(_d): heard[0] = true
	Game.wind_called.connect(cb)
	Game.call_wind(Vector2(-1, 0))
	await get_tree().create_timer(2.0).timeout
	var wd: Vector2 = Game.wind_dir
	check("wind: call_wind swings the wind round", wd.dot(Vector2(-1, 0)) > 0.95 and heard[0] and absf(Game.wind_strength - 0.5) < 0.1, "%s strength %.2f" % [str(wd), Game.wind_strength])
	Game.wind_called.disconnect(cb)
	await phys(20)


func _hs(h) -> float:
	return Vector2(h.velocity.x, h.velocity.z).length()


func _horse_tests(p) -> void:
	var home_pos: Vector3 = p.global_position
	# a big flat test field out at sea: land in the middle, deep water all round
	var c0: Vector3 = Game.cell_center(2, 3) + Vector3(0, 0, -150)
	var field := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(80, 2, 80)
	cs.shape = bx
	field.add_child(cs)
	main.add_child(field)
	field.global_position = c0 + Vector3(0, 1.0, 0)
	var top := c0 + Vector3(0, 2.0, 0)
	p.global_position = top + Vector3(-6, 0.3, -30)
	p.velocity = Vector3.ZERO
	p.last_safe = top
	Game.rig.yaw = PI      # camera looks toward +Z
	Game.rig.snap()
	var horse = HorseScript.spawn(main, top + Vector3(-6, 0.2, -27), HorseScript.preset("chestnut"), "Testy")
	await phys(30)
	check("horse: spawned and standing", horse.is_on_floor() and absf(horse.global_position.y - top.y) < 0.4, str(horse.global_position))
	check("horse: interact prompt", horse.is_in_group("interactable") and horse.get_prompt() == "Ride Testy", horse.get_prompt())
	horse.heading = 0.0
	horse.interact()
	await phys(3)
	await frames(3)
	check("horse: mount", p.riding == horse and p.global_position.y > horse.global_position.y + 1.0, "riding %s, dy %.2f" % [str(p.riding), p.global_position.y - horse.global_position.y])
	check("camera: horse mode", Game.rig.mode == "horse", Game.rig.mode)
	await press("attack")
	check("horse: sword swing from the saddle", p.state == "attack", p.state)
	await phys(30)
	# --- walk -> trot -> gallop
	Input.action_press("move_forward")
	await phys(70)
	var trot: float = _hs(horse)
	Input.action_press("sprint")
	var top_spd := 0.0
	for i in 45:
		await get_tree().physics_frame
		top_spd = maxf(top_spd, _hs(horse))
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var sp_txt := "trot %.1f gallop %.1f spurs %.2f" % [trot, top_spd, horse.spurs]
	print("      horse ", sp_txt)
	check("horse: trots ~11 holding a direction", trot > 9.0 and trot < 12.5, sp_txt)
	check("horse: gallops ~18 on a spur", top_spd > 16.0 and top_spd < 19.5, sp_txt)
	check("horse: gallop spends a spur", horse.spurs < 3.5, sp_txt)
	horse.gallop_t = 0.0
	await phys(60)
	# --- big jump
	horse.global_position = top + Vector3(0, 0.2, 0)
	await phys(20)
	var base_y: float = horse.global_position.y
	var peak := base_y
	Input.action_press("jump")
	await phys(2)
	Input.action_release("jump")
	var landed := false
	for i in 120:
		await get_tree().physics_frame
		peak = maxf(peak, horse.global_position.y)
		if i > 10 and horse.is_on_floor():
			landed = true
			break
	check("horse: jump ~2.5 m high", peak - base_y > 2.1 and peak - base_y < 3.3, "%.2f m" % (peak - base_y))
	check("horse: lands after the jump", landed)
	# --- horse triple jump: trot, then jump again on each landing; hops climb.
	# The horse is put back at the field centre on each landing so it never
	# reaches the shoreline (it stays on the floor, so the chain window holds).
	horse.global_position = top + Vector3(0, 0.2, 0)
	await phys(10)
	Input.action_press("move_forward")
	await phys(80)
	var hpeaks: Array = []
	var hchains: Array = []
	for hop in 3:
		horse.global_position = top + Vector3(0, 0.2, 0)
		await phys(1)
		var hb: float = horse.global_position.y
		var hp := hb
		var hc := 0
		Input.action_press("jump")
		await phys(2)
		Input.action_release("jump")
		for i in 150:
			await get_tree().physics_frame
			hp = maxf(hp, horse.global_position.y)
			hc = maxi(hc, horse.jump_chain)
			if i > 5 and horse.is_on_floor():
				break
		hpeaks.append(hp - hb)
		hchains.append(hc)
	Input.action_release("move_forward")
	var htxt := "heights %.2f / %.2f / %.2f, chain %s" % [hpeaks[0], hpeaks[1], hpeaks[2], str(hchains)]
	print("      horse triple jump ", htxt)
	check("horse: triple jump chains 1-2-3", hchains == [1, 2, 3], htxt)
	check("horse: triple jump hops climb", hpeaks[1] > hpeaks[0] + 0.6 and hpeaks[2] > hpeaks[1] + 0.9, htxt)
	await phys(40)
	# --- horse stunts: spin/flip triple jump, backflip, side flip, long jump, pound, dive
	await preload("res://scripts/horse_moves_test.gd").run(self, p, horse)
	horse.global_position = top + Vector3(0, 0.2, 0)
	await phys(20)
	# --- refuses deep water: trot at the edge for a long time
	Input.action_press("move_forward")
	await phys(300)
	Input.action_release("move_forward")
	await phys(10)
	check("horse: stops at the shoreline", horse.global_position.y > top.y - 0.4 and horse.global_position.z < c0.z + 40.5, str(horse.global_position - c0))
	# --- dropped in the sea: hops back to dry land
	horse.global_position = top + Vector3(0, 0.5, 52)
	await phys(90)
	check("horse: rescued from the sea", horse.global_position.y > top.y - 0.4 and p.riding == horse, str(horse.global_position - c0))
	# --- dismount
	await phys(10)
	await press("interact")
	await phys(20)
	check("horse: dismount", p.riding == null and not p.shape.disabled and p.global_position.distance_to(horse.global_position) < 3.5, str(p.riding))
	check("horse: Wren on her feet", p.is_on_floor() and p.global_position.y > top.y - 0.3, str(p.global_position - c0))
	# --- ride aboard Old Rudder
	var boat = Game.boat
	var boat_was: Vector3 = boat.global_position
	var unl: bool = boat.unlocked
	boat.unlocked = true
	boat.rotation.y = 0.0
	boat.global_position = Vector3(c0.x + 44.5, 0.0, c0.z)
	horse.global_position = top + Vector3(37.5, 0.2, 0)
	horse.heading = PI * 0.5
	await phys(15)
	horse.interact()
	await phys(5)
	check("horse: boat prompt becomes Ride aboard", horse.ride_prompt() == "Ride aboard", horse.ride_prompt())
	await press("interact")
	for i in 30:
		if Game.hud.dialog_active:
			await press("confirm")
		await phys(6)
	check("horse: ride aboard", p.in_boat and boat.horse == horse and horse.aboard == boat and p.riding == null, "in_boat %s horse %s" % [p.in_boat, str(boat.horse)])
	await phys(10)
	var local: Vector3 = boat.to_local(horse.global_position)
	check("horse: stands on the deck", absf(local.x) < 0.2 and local.y > 0.3 and local.y < 0.7 and absf(local.z) < 2.0, str(local))
	check("horse: Wren sits on the horse at sea", p.global_position.y > boat.global_position.y + 1.4, "%.2f" % (p.global_position.y - boat.global_position.y))
	# sail: ~15 % slower with a horse aboard (wind dead ahead: no wind bonus)
	Game.set_meta("wind_lock", true)
	Game.wind_dir = -Vector2(sin(boat.rotation.y), cos(boat.rotation.y))
	await press("roll")      # Circle / Ctrl: sail up (✕ hops at the helm)
	var bmax := 0.0
	for i in 200:
		await get_tree().physics_frame
		bmax = maxf(bmax, boat.speed)
	await press("roll")      # sail down
	check("boat: ~15% slower carrying a horse", bmax > 12.0 and bmax < 14.0, "max %.2f" % bmax)
	boat.sail_up = false
	boat.speed = 0.0
	boat.global_position = Vector3(c0.x + 44.5, 0.0, c0.z)
	await phys(40)
	check("boat: shore found next to the field", boat.shore_point != null)
	await press("interact")
	await phys(20)
	check("horse: go ashore still mounted", not p.in_boat and p.riding == horse and horse.aboard == null and boat.horse == null, "in_boat %s riding %s" % [p.in_boat, str(p.riding)])
	check("horse: ashore on dry land", horse.global_position.y > top.y - 0.4 and horse.is_on_floor(), str(horse.global_position - c0))
	# --- back home, mounted, for the save/continue check
	boat.global_position = boat_was
	boat.unlocked = unl
	horse.global_position = home_pos + Vector3(0, 0.3, 0)
	horse.velocity = Vector3.ZERO
	field.queue_free()
	await phys(60)
	Game.rig.snap()
	Game.set_meta("etest_horse_pos", horse.global_position)
	check("horse: safe spot tracked", horse.last_safe.distance_to(horse.global_position) < 1.0, str(horse.last_safe) + " vs " + str(horse.global_position))
