extends RefCounted
## Checks for the veggie rescue (veggie_rescue*.gd): ten groups on valid
## spots, a new layout per adventure that save / load keeps, talking and
## "Lead them home", followers keeping up and waiting outside dungeons, the
## sidecar (appears with veggies, rides a triple hop's front flip and a
## teleport, vanishes when empty), the drop-off at Veggie Survival Island,
## Granny Allium's chart marks (at most 3) and clues, the finale once and the
## keepsake once, and save / load at every stage.
## Alone: side_test.tscn -- --steps=veggie_rescue
##   add -- --vrshots=<dir> (windowed) for screenshots, --vrperf for perf.

const VR = preload("res://scripts/veggie_rescue.gd")
const Data = preload("res://scripts/veggie_rescue_data.gd")
const Sidecar = preload("res://scripts/veggie_rescue_sidecar.gd")
const BJS = preload("res://scripts/boat_jump_steps.gd")
const Cine = preload("res://scripts/cine.gd")
const Story = preload("res://scripts/story.gd")

static var shots := ""
static var perf := false


static func _phys(T, n: int) -> void:
	for i in n:
		await T.get_tree().physics_frame


static func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with(name + "="):
			return str(a).substr(name.length() + 1)
		if str(a) == name:
			return "1"
	return ""


static func _shot(T, nm: String, pos: Vector3, look: Vector3, fov: float = 55.0, own_cine: bool = true) -> void:
	if shots == "":
		return
	if own_cine:
		Cine.begin(T)
		Cine.shot(pos, look, fov)
	for i in 6:
		await RenderingServer.frame_post_draw
	var img: Image = T.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots)
	img.save_png(shots.path_join(nm + ".png"))
	print("SHOT ", shots.path_join(nm + ".png"))
	if own_cine:
		Cine.end()
		await _phys(T, 2)


## Talk to Granny Allium about the veggies (her seeds quest may ask the topic first).
static func _elder(T, vr, el, then: Array = []) -> void:
	T.answers = ([1] if vr.elder_menu() else []) + then
	el.interact()


## Save to a test file and read it back (the run's real save is untouched).
static func _save_read(T) -> Dictionary:
	var sp: String = Game.SAVE_PATH
	var se: bool = Game.save_enabled
	var st: bool = Game.started
	Game.SAVE_PATH = "user://vr_test_save.json"
	Game.save_enabled = true
	Game.started = true
	Game.save_game()
	var d: Dictionary = Game._read_save()
	Game.delete_save()
	Game.SAVE_PATH = sp
	Game.save_enabled = se
	Game.started = st
	return d


## Save, then load the flags back and rebuild the quest from them (what a
## Continue does). Returns "" when every group came back the same.
static func _roundtrip(T, vr) -> String:
	var before: Array = vr.groups.duplicate(true)
	var d := await _save_read(T)
	if d.is_empty():
		return "no save"
	Game.flags = Game._sv_dict(d, "flags")
	vr._clear_world()
	await _phys(T, 2)
	vr.groups = vr.load_groups()
	vr._build_world()
	await _phys(T, 3)
	if vr.groups.size() != before.size():
		return "count %d" % vr.groups.size()
	var want_b := 0
	for i in before.size():
		var a: Dictionary = before[i]
		var b: Dictionary = vr.groups[i]
		if Data.pos_of(a).distance_to(Data.pos_of(b)) > 0.05 or int(a["st"]) != int(b["st"]) or str(a["kind"]) != str(b["kind"]) or str(a["veg"]) != str(b["veg"]):
			return "group %d differs" % i
		if int(b["st"]) == 1:
			want_b += (b["veg"] as Array).size()
	var camps := 0
	for id in vr.camps:
		if is_instance_valid(vr.camps[id]):
			camps += 1
	if camps != vr.count_state(0):
		return "camps %d vs %d" % [camps, vr.count_state(0)]
	if vr.buddies.size() != want_b:
		return "followers %d vs %d" % [vr.buddies.size(), want_b]
	if vr.village != null and vr.village.homes.size() != vr.count_state(2):
		return "homes %d vs %d" % [vr.village.homes.size(), vr.count_state(2)]
	return ""


static func _valid_spot(T, vr, g: Dictionary) -> String:
	var p := Data.pos_of(g)
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	if Game.in_dungeon(p):
		return "in a dungeon"
	if str(g["kind"]) == "beach":
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p - Vector3(0, 5, 0), 1))
		if hit.is_empty() or absf(float(hit.position.y) - p.y) > 0.8:
			return "not on the ground"
		if p.y < 0.4:
			return "below the waterline (%.2f)" % p.y
		var kind := str(Game.island_kinds.get(Game.cell_of(p), ""))
		if not kind in Data.BEACH_KINDS or str(g["near"]) in Data.NO_BEACH:
			return "special island %s (%s)" % [g["near"], kind]
		# nothing solid in the camp's footprint (props, trees, walls)
		if not Data._shape_clear(space, p + Vector3(0, 2.3, 0), 3.0, 2.8):
			return "inside props"
		# open water next to it, for the boat
		var c: Vector3 = Game.island_spots[g["near"]][0]
		var out := Vector3(p.x - c.x, 0, p.z - c.z).normalized()
		var wet := false
		for d in [10.0, 15.0, 20.0, 25.0]:
			if Data.water_at(space, p + out * d):
				wet = true
		if not wet:
			return "no sea beside it"
	else:
		if not Data.sea_ok(space, p, Vector3.INF):
			return "sea spot: " + Data.sea_why(space, p, Vector3.INF)
	return ""


## The journal's Stranded Veggies row text ("" if it isn't listed).
static func _qtext() -> String:
	for q in Story.side_quests():
		if str(q["id"]) == "vrescue":
			return str(q["text"])
	return ""


## A veggie-progress toast that is up, or waiting and still due to show ("" = none).
static func _vr_toast(hud) -> String:
	var es: Array = [hud._msg_cur] + hud._msg_queue
	for e in es:
		var tx := str((e as Dictionary).get("text", ""))
		if (tx.begins_with("Veggies found") or tx.contains("veggie groups home")) and hud._msg_keep(e):
			return tx
	return ""


static func run(T) -> void:
	shots = _arg("--vrshots")
	perf = _arg("--vrperf") != ""
	var vr = VR.inst
	if vr == null:
		vr = VR.new()
		T.main.add_child(vr)
	var had_rook: bool = Game.flag("rook_taken")
	Game.flags["rook_taken"] = true    # no opening cutscene when the boat leaves Gullhaven
	T.main.time_of_day = 11.0
	var ok_setup: bool = await T._wait_for(func(): return vr.is_setup, 20.0)
	T.check("veggie rescue: quest sets itself up once the world is built", ok_setup and VR.inst == vr)
	if not ok_setup:
		return
	var home: Vector3 = T.home.spawn_point()
	# ------------------------------------------------------------ placement
	var bad: Array = []
	var total := 0
	var nbeach := 0
	var nsea := 0
	var nsouth := 0
	for g in vr.groups:
		var why := _valid_spot(T, vr, g)
		if why != "":
			bad.append("%d %s %s: %s" % [g["id"], g["kind"], str(g["pos"]), why])
		var n: int = (g["veg"] as Array).size()
		total += n
		if n < 2 or n > 4:
			bad.append("%d has %d veggies" % [g["id"], n])
		if str(g["kind"]) == "beach":
			nbeach += 1
		else:
			nsea += 1
		if Data.pos_of(g).z > Game.CELL * 2.5:
			nsouth += 1
	T.check("veggie rescue: 10 groups of 2-4 veggies (%d in all)" % total, vr.groups.size() == 10 and total >= 20 and total <= 40)
	T.check("veggie rescue: every group is on a valid beach / open-sea spot", bad.is_empty(), str(bad))
	T.check("veggie rescue: a mix of beach camps and sea buoys, north and south grids (%d beach, %d sea, %d south)" % [nbeach, nsea, nsouth], nbeach >= 3 and nsea >= 3 and nsouth >= 1 and nsouth < 10)
	var gap := 1e9
	for i in vr.groups.size():
		for j in range(i + 1, vr.groups.size()):
			var a := Data.pos_of(vr.groups[i])
			var b := Data.pos_of(vr.groups[j])
			gap = minf(gap, Vector2(a.x - b.x, a.z - b.z).length())
	T.check("veggie rescue: groups are spread out (closest pair %.0f m)" % gap, gap >= 100.0)
	var camps_ok := true
	for g in vr.groups:
		var c = vr.camps.get(int(g["id"]))
		if c == null or not is_instance_valid(c) or c.buddies.size() != (g["veg"] as Array).size() or c.global_position.distance_to(Data.pos_of(g)) > 1.0:
			camps_ok = false
	T.check("veggie rescue: a camp / buoy scene with its veggies at every spot", camps_ok and vr.camps.size() == 10)
	T.check("veggie rescue: the village is built (its script loaded off the main thread)", vr.village != null and is_instance_valid(vr.village) and not vr._party_req)
	# ------------------------------------------------------------ staged setup (no hitch), same seed = same spots
	var s1: Array = vr.generate(4242)
	var s2: Array = vr.generate(4242)
	var same_seed: bool = s1.size() == 10 and s2.size() == 10
	for i in mini(s1.size(), s2.size()):
		if Data.pos_of(s1[i]).distance_to(Data.pos_of(s2[i])) > 0.01 or str(s1[i]["veg"]) != str(s2[i]["veg"]):
			same_seed = false
	T.check("veggie rescue: the same adventure seed always picks the same ten spots", same_seed)
	Game.flags.erase("vr_groups")   # a brand-new adventure, set up the way a real one is
	vr._clear_world()
	await _phys(T, 2)
	vr.next_seed = 4242
	vr._stage = 0
	vr._wait = 0
	vr.is_setup = false
	var f0 := Engine.get_process_frames()
	var staged: bool = await T._wait_for(func(): return vr.is_setup, 20.0)
	var nframes: int = Engine.get_process_frames() - f0
	var same_staged: bool = staged and vr.groups.size() == 10 and (Game.flags.get("vr_groups", []) as Array).size() == 10 and vr.camps.size() == 10
	for i in mini(vr.groups.size(), s1.size()):
		if Data.pos_of(vr.groups[i]).distance_to(Data.pos_of(s1[i])) > 0.01:
			same_staged = false
	T.check("veggie rescue: a new adventure's setup is spread over frames (%d frames: spots, then a camp a frame), same seed = same spots, saved" % nframes, same_staged and nframes >= 12, "staged %s frames %d camps %d" % [staged, nframes, vr.camps.size()])
	# ------------------------------------------------------------ new adventure vs. load
	var first: Array = vr.groups.duplicate(true)
	var a1: Array = vr.generate(-1)
	var a2: Array = vr.generate(-1)
	var same12 := true
	for i in mini(a1.size(), a2.size()):
		if Data.pos_of(a1[i]).distance_to(Data.pos_of(a2[i])) > 1.0:
			same12 = false
	T.check("veggie rescue: two new adventures get different layouts", not same12 and a1.size() == 10 and a2.size() == 10)
	Game.flags.erase("vr_groups")   # = a brand-new adventure's flags
	vr.regenerate(-1)
	var moved := 0
	for i in 10:
		if Data.pos_of(first[i]).distance_to(Data.pos_of(vr.groups[i])) > 1.0:
			moved += 1
	T.check("veggie rescue: a new adventure re-rolls the spots (%d of 10 moved)" % moved, moved >= 5 and (Game.flags.get("vr_groups", []) as Array).size() == 10)
	var why0: String = await _roundtrip(T, vr)
	T.check("veggie rescue: save / load keeps the same ten spots (all stranded)", why0 == "", why0)
	# ------------------------------------------------------------ screenshots of a camp and a buoy
	var beach_g: Dictionary = {}
	var sea_gs: Array = []
	for g in vr.groups:
		if str(g["kind"]) == "beach" and beach_g.is_empty():
			beach_g = g
		elif str(g["kind"]) == "sea":
			sea_gs.append(g)
	if shots != "" and not beach_g.is_empty():
		var c = vr.camps[int(beach_g["id"])]
		var fwd := Vector3(sin(c.rotation.y), 0, cos(c.rotation.y))
		T.tp(c.global_position + fwd * 3.0 + Vector3(0, 0.5, 0))
		await _phys(T, 10)
		await _shot(T, "vr_camp", c.global_position + fwd * 9.0 + Vector3(0, 3.2, 0) + fwd.cross(Vector3.UP) * 3.0, c.global_position + Vector3(0, 1.0, 0))
		await _shot(T, "vr_camp_far", c.global_position + fwd * 70.0 + Vector3(0, 6.0, 0), c.global_position + Vector3(0, 4.0, 0))
		var s0 = vr.camps[int(sea_gs[0]["id"])]
		await _shot(T, "vr_buoy", s0.global_position + Vector3(8, 3.5, 9), s0.global_position + Vector3(0, 0.6, 2.5))
		await _shot(T, "vr_buoy_far", s0.global_position + Vector3(60, 5, 50), s0.global_position + Vector3(0, 3.5, 0))
	# ------------------------------------------------------------ talking: "Not yet", then "Lead them home"
	var bc = vr.camps[int(beach_g["id"])]
	var bfwd := Vector3(sin(bc.rotation.y), 0, cos(bc.rotation.y))
	T.tp(bc.global_position + bfwd * 2.5 + Vector3(0, 0.6, 0))
	await _phys(T, 8)
	var cued: bool = await T._wait_for(func(): return T.player.interact_target == bc, 3.0)
	T.check("veggie rescue: a camp is an interact target with the shared cue (npc_name)", cued and "npc_name" in bc and str(bc.get_prompt()).begins_with("Talk: "), str(T.player.interact_target))
	await T.talk(bc, [1])
	T.check("veggie rescue: 'Not yet' leaves them waiting", int(beach_g["st"]) == 0 and is_instance_valid(bc) and vr.buddies.is_empty())
	await T.talk(bc, [0])
	await _phys(T, 3)
	var nveg: int = (beach_g["veg"] as Array).size()
	T.check("veggie rescue: 'Lead them home' recruits the group (camp gone, %d followers)" % nveg, int(vr.groups[int(beach_g["id"])]["st"]) == 1 and vr.buddies.size() == nveg and not vr.camps.has(int(beach_g["id"])))
	T.check("veggie rescue: finding a group starts the journal row 'Stranded veggies: 0/10 home'", Story.quest_state("vrescue") == "active" and _qtext().contains("Stranded veggies: 0/10 home"), _qtext())
	var why1: String = await _roundtrip(T, vr)
	T.check("veggie rescue: save / load with a group in tow (respawns as followers)", why1 == "" and vr.buddies.size() == nveg, why1)
	# ------------------------------------------------------------ following on land
	T.tp(home + Vector3(0, 0.5, 0))
	await _phys(T, 20)
	var near_ok: bool = await T._wait_for(func():
		for b in vr.buddies:
			if b.global_position.distance_to(T.player.global_position) > 7.0:
				return false
		return true, 4.0)
	T.check("veggie rescue: followers catch up after a long jump (pop to Wren's trail)", near_ok and vr.teleports > 0, "teleports %d" % vr.teleports)
	Input.action_press("move_forward")
	await _phys(T, 90)
	Input.action_release("move_forward")
	await _phys(T, 30)
	var far := 0.0
	var ys := 0.0
	for b in vr.buddies:
		far = maxf(far, b.global_position.distance_to(T.player.global_position))
		ys = maxf(ys, absf(b.global_position.y - T.player.global_position.y))
	T.check("veggie rescue: followers keep up while Wren runs (farthest %.1f m, height off %.1f m)" % [far, ys], far < 7.5 and ys < 2.5 and vr.buddies[0].mode == "follow")
	var collide := false
	for b in vr.buddies:
		for c in b.get_children():
			if c is CollisionObject3D:
				collide = true
	T.check("veggie rescue: followers have no collision (never block a door, Wren or a helper)", not collide)
	if shots != "":
		var pp: Vector3 = T.player.global_position
		var f2 := Vector3(sin(T.player.model.rotation.y), 0, cos(T.player.model.rotation.y))
		await _shot(T, "vr_followers", pp + f2 * 6.0 + Vector3(0, 2.5, 0) + f2.cross(Vector3.UP) * 3.0, pp - f2 * 2.5 + Vector3(0, 0.6, 0))
	# into a dungeon: they wait outside, then rejoin
	var held_at: Array = []
	for b in vr.buddies:
		held_at.append(b.global_position)
	var keep = T.world.thornwood
	var inside: Vector3 = keep.to_global(Vector3(0, 4, -20))
	T.player.global_position = inside
	T.player.velocity = Vector3.ZERO
	await _phys(T, 20)
	var held := Game.in_dungeon(T.player.global_position)
	var stayed := true
	for i in vr.buddies.size():
		if vr.buddies[i].mode != "hold" or vr.buddies[i].global_position.distance_to(held_at[i]) > 0.5:
			stayed = false
	T.check("veggie rescue: followers wait outside a dungeon (no following in)", held and stayed and vr.holds > 0)
	T.tp(home + Vector3(2, 0.5, 2))
	await _phys(T, 30)
	var back_ok: bool = await T._wait_for(func():
		for b in vr.buddies:
			if b.mode != "follow" or b.global_position.distance_to(T.player.global_position) > 7.0:
				return false
		return true, 4.0)
	T.check("veggie rescue: ...and rejoin Wren when she comes out", back_ok)
	var stub := Node3D.new()
	T.main.add_child(stub)
	var forb := []
	for cell in [Vector2i(0, 5), Vector2i(1, 5), Vector2i(0, 6)]:
		stub.global_position = Game.cell_center(cell.x, cell.y) + Vector3(5, 2, 5)
		forb.append(vr.forbidden(stub))
	stub.global_position = home
	var free_home: bool = not vr.forbidden(stub)
	stub.global_position = Vector3(-13, 129, 25) + T.home.global_position
	forb.append(vr.forbidden(stub))
	stub.queue_free()
	T.check("veggie rescue: they also wait on Pikpik / Monkeysphere / Fall Dudes and indoors, not at home", not false in forb and free_home, str(forb))
	# ------------------------------------------------------------ the sidecar
	var b0 = T.boat
	var hop = b0.hop
	var sc = vr.sidecar
	T.check("veggie rescue: the sidecar is lashed to Old Rudder and hidden while empty", sc != null and sc.get_parent() == b0 and not sc.visible)
	var spot: Vector3 = BJS._open_sea(T, b0)
	b0.unlocked = true
	b0.rotation = Vector3.ZERO
	b0.global_position = spot
	b0.board()
	await _phys(T, 10)
	var all_seated: bool = await T._wait_for(func(): return vr.seated_count() == vr.buddies.size() and sc.visible, 3.0)
	T.check("veggie rescue: at the helm the veggies hop into a visible sidecar (%d seated)" % vr.seated_count(), all_seated)
	var land0 := 0
	for i in 40:
		await T.get_tree().physics_frame
		if b0._land_at(b0.global_position):
			land0 += 1
	var no_body := true
	for n in sc.find_children("*", "CollisionObject3D", true, false):
		no_body = false
	T.check("veggie rescue: the sidecar has no collision (boat probes, docking, harpoon untouched)", no_body and land0 == 0)
	# recruit a sea group from the boat
	var sg: Dictionary = sea_gs[0]
	var scamp = vr.camps[int(sg["id"])]
	b0.speed = 0.0
	b0.sail_up = false
	b0.global_position = scamp.global_position + Vector3(7, 0, 0)
	await _phys(T, 10)
	var boat_cue: bool = await T._wait_for(func(): return T.player._boat_talk_target() == scamp, 3.0)
	T.check("veggie rescue: a buoy group can be talked to from Old Rudder", boat_cue)
	await T.talk(scamp, [0])
	await _phys(T, 6)
	var want: int = nveg + (sg["veg"] as Array).size()
	T.check("veggie rescue: the buoy group climbs straight into the sidecar (%d seated)" % vr.seated_count(), int(vr.groups[int(sg["id"])]["st"]) == 1 and vr.seated_count() == want, "st %d seated %d want %d" % [int(vr.groups[int(sg["id"])]["st"]), vr.seated_count(), want])
	# triple hop with the front flip
	b0.global_position = spot
	Game.set_meta("wind_lock", true)
	Game.wind_dir = Vector2(0, 1)
	await T.idle()
	b0.sail_up = true
	b0.speed = 14.0
	Game.unlock_time = 0.0
	await _phys(T, 20)
	sc.seated_peak = 0.0
	if shots != "":
		await _shot(T, "vr_sidecar", b0.global_position + Vector3(9, 4.5, 6), b0.global_position + Vector3(2, 0.8, 0), 50.0)
	Game.unlock_time = 0.0
	await T._wait_for(func(): return hop.can_hop(), 3.0)
	var watch := {}
	var res: Array = await BJS._triple(T, hop, watch)   # (no cutscene camera here: hops are blocked in cutscenes)
	var in_car := true
	for b in vr.buddies:
		if b.get_parent() != sc.seats or b.mode != "seat":
			in_car = false
	T.check("veggie rescue: a triple hop with the front flip keeps every veggie in the sidecar (flip %.1f rad, farthest %.2f m)" % [float(watch.get("flip", 0.0)), sc.seated_peak],
		res[0] == [1, 2, 3] and float(watch.get("flip", 0.0)) > 5.0 and in_car and sc.seated_peak < 2.6 and sc.get_parent() == b0, "%s %s" % [str(res), str(watch)])
	T.check("veggie rescue: the hops still work as before with the sidecar (no land contact, Wren seated)", int(watch.get("over_land", 0)) == 0 and float(watch.get("seat", 9.0)) < 1.0, str(watch))
	if shots != "":
		# mid-hop: a triple hop on the gameplay camera, grabbed mid front flip
		await BJS._phys(T, 30)
		await BJS._tap(T)
		await BJS._ride(T, hop, true, {})
		await BJS._ride(T, hop, true, {})
		await T._wait_for(func(): return hop.chain == 3 and absf(hop.flip) > 2.2, 3.0)
		await RenderingServer.frame_post_draw
		var img: Image = T.get_viewport().get_texture().get_image()
		img.save_png(shots.path_join("vr_sidecar_flip.png"))
		await T._wait_for(func(): return hop.chain == 3 and hop.airborne and hop.air_vy < 3.0 and absf(hop.flip) < 0.5, 1.0)
		await T._wait_for(func(): return not hop.airborne, 3.0)
		await _phys(T, 40)
		await BJS._tap(T)
		await T._wait_for(func(): return hop.airborne and hop.air_vy < 1.0, 2.0)
		await RenderingServer.frame_post_draw
		img = T.get_viewport().get_texture().get_image()
		img.save_png(shots.path_join("vr_sidecar_hop.png"))
		print("SHOT vr_sidecar_flip / vr_sidecar_hop")
		await T._wait_for(func(): return not hop.airborne and hop.chain == 0, 3.0)
	# a teleport
	b0.global_position = spot + Vector3(120, 0, 0)
	await _phys(T, 6)
	var tele_ok: bool = sc.get_parent() == b0 and vr.seated_count() == want
	for b in vr.buddies:
		if b.global_position.distance_to(sc.global_position) > 2.6:
			tele_ok = false
	T.check("veggie rescue: the sidecar and its veggies come along through a teleport", tele_ok)
	Game.remove_meta("wind_lock")
	b0.speed = 0.0
	b0.sail_up = false
	var why2: String = await _roundtrip(T, vr)
	await _phys(T, 6)
	T.check("veggie rescue: save / load at the helm puts the veggies back in the sidecar", why2 == "" and vr.seated_count() == want, why2 + " seated %d" % vr.seated_count())
	# ------------------------------------------------------------ the elder: clues and marks
	var el = vr.elder()
	T.check("veggie rescue: Granny Allium (Root Tribe village) runs the homecoming", el != null and el.on_talk.is_valid())
	# ashore at the village: the followers hop out of the sidecar
	var village = vr.village
	var drop: Vector3 = village.drop_spot()
	T.tp(drop + Vector3(0, 0.6, 2.5))
	await _phys(T, 10)
	var out_ok: bool = await T._wait_for(func(): return vr.seated_count() == 0 and not sc.visible and vr.buddies.size() == want, 3.0)
	T.check("veggie rescue: ashore, they leave the sidecar (it vanishes) and follow on foot", out_ok)
	var post_cue := false
	for n in village.post.get_children():
		if n.is_in_group("interactable") and n.can_interact():
			post_cue = true
	T.check("veggie rescue: the Homecoming Post offers the drop-off while veggies are in tow", post_cue)
	T.near(el)
	await _phys(T, 4)
	_elder(T, vr, el)
	var drop_ok: bool = await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
	T.check("veggie rescue: drop-off at the village: both groups move in", drop_ok and vr.home_count() == 2 and vr.carried_count() == 0 and vr.buddies.is_empty() and village.homes.size() == 2, "home %d carried %d" % [vr.home_count(), vr.carried_count()])
	var res_n := 0
	for id in village.homes:
		for f in village.homes[id]["folk"]:
			if is_instance_valid(f) and f.is_in_group("interactable"):
				res_n += 1
	T.check("veggie rescue: the rescued veggies live in the village (talkable, %d)" % res_n, res_n == want)
	T.check("veggie rescue: the journal row counts them home (2/10)", Story.quest_state("vrescue") == "active" and _qtext().contains("Stranded veggies: 2/10 home"), _qtext())
	if shots != "":
		var ctr: Vector3 = vr._veggie_isle().to_global(Vector3(-58, 0, 20))
		ctr.y = drop.y
		await _shot(T, "vr_village", drop + (drop - ctr).normalized() * 9.0 + Vector3(0, 5, 0), ctr + Vector3(0, 0.5, -6))
		await _shot(T, "vr_village_tents", ctr + Vector3(0, 14, 10), ctr + Vector3(0, 0, -14), 60.0)
	var why3: String = await _roundtrip(T, vr)
	T.check("veggie rescue: save / load after a drop-off (homes rebuilt)", why3 == "", why3)
	# clues: up to 3 unfound groups on the chart
	el = vr.elder()
	# Granny's own heirloom-seeds quest still works (a topic menu while it's unfinished)
	T.near(el)
	await _phys(T, 4)
	var seeds_ok := true
	if vr.elder_menu():
		T.answers = [0]
		el.interact()
		await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
		seeds_ok = Story.quest_state("seeds") == "active"
	T.check("veggie rescue: Granny's heirloom-seeds talk is still there (topic menu)", seeds_ok and el.on_talk == Callable(vr, "talk_elder") and vr.prev_talk.is_valid())
	Game.flags.erase("vr_marked")
	T.near(el)
	await _phys(T, 4)
	_elder(T, vr, el)
	await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
	var m1: Array = vr.marked()
	var cm: Array = vr.chart_markers()
	var labels_ok := true
	for mk in cm:
		if str(mk.get("label", "")) != "Stranded veggies!" or not (mk.get("draw") as Callable).is_valid():
			labels_ok = false
	T.check("veggie rescue: Granny marks 3 unfound groups on the chart", m1.size() == 3 and cm.size() == 3 and labels_ok and Game.flag("vr_intro"), str(m1))
	var clues_ok := true
	for id in m1:
		var cl := Data.clue(vr.groups[id])
		if cl.length() < 30 or not Data.chart_code(Data.pos_of(vr.groups[id])) in cl or int(vr.groups[id]["st"]) != 0:
			clues_ok = false
		if str(vr.groups[id]["kind"]) == "beach" and not str(vr.groups[id]["near"]) in cl:
			clues_ok = false
	T.check("veggie rescue: each clue names the real island / nearest island and the chart square", clues_ok, Data.clue(vr.groups[m1[0]]) if not m1.is_empty() else "")
	# the chart sees them (MapView MARKER HOOK)
	var W = load("res://scripts/ui_widgets.gd")
	if "MapView" in W:
		var mv = W.MapView.new()
		T.hud.add_child(mv)
		await _phys(T, 2)
		var seen := 0
		var hover := false
		for mk in mv.chart_markers():
			if str(mk.get("label", "")) == "Stranded veggies!":
				seen += 1
		if mv.has_method("cell_info"):
			var ci: Dictionary = mv.cell_info(Game.cell_of(Data.pos_of(vr.groups[m1[0]])))
			hover = "Stranded veggies!" in Array(ci.get("marks", PackedStringArray()))
		mv.queue_free()
		T.check("veggie rescue: the sea chart draws the marks and hovering says 'Stranded veggies!'", seen == 3 and hover, "seen %d hover %s" % [seen, hover])
	# find one marked group: the next talk marks the next one
	vr.recruit(int(m1[0]))
	T.check("veggie rescue: a found group leaves the chart (2 marks left)", vr.chart_markers().size() == 2)
	T.near(el)
	await _phys(T, 2)
	_elder(T, vr, el)
	await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
	await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
	T.check("veggie rescue: drop-off first, then a re-visit marks the next unfound ones", vr.carried_count() == 0 and vr.home_count() == 3)
	_elder(T, vr, el)
	await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
	var m2: Array = vr.marked()
	var fresh := false
	for id in m2:
		if not id in m1:
			fresh = true
	T.check("veggie rescue: re-visit marks the next unfound group (never more than 3)", m2.size() == 3 and fresh and not int(m1[0]) in m2, str(m2))
	# ------------------------------------------------------------ the finale: all ten home
	for g in vr.groups:
		if int(g["st"]) == 0:
			vr.recruit(int(g["id"]))
	await _phys(T, 4)
	T.check("veggie rescue: all ten found, no marks left on the chart", vr.found_count() == 10 and vr.chart_markers().is_empty())
	var why4: String = await _roundtrip(T, vr)
	T.check("veggie rescue: save / load with every remaining group in tow", why4 == "", why4)
	if perf:
		await _perf_sail(T, vr)
	T.tp(drop + Vector3(0, 0.6, 2.5))
	await _phys(T, 20)
	el = vr.elder()
	T.near(el)
	await _phys(T, 4)
	if shots != "":
		T.main.time_of_day = 18.4
	var village2 = vr.village
	_elder(T, vr, el)
	var mid_toast := "(party never started)"
	if await T._wait_for(func(): return village2.party_on, 30.0):
		await _phys(T, 20)
		mid_toast = _vr_toast(T.hud)
	T.check("veggie rescue: the 'veggie groups home' / 'Veggies found' toasts don't linger into the finale", mid_toast == "", mid_toast)
	if shots != "":
		await T._wait_for(func(): return village2.party_on and village2.arrive_t > 4.0, 40.0)
		await _shot(T, "vr_finale_arrive", Vector3.ZERO, Vector3.ZERO, 55.0, false)
		await T._wait_for(func(): return village2.fireworks >= 3, 40.0)
		await _shot(T, "vr_finale_fireworks", Vector3.ZERO, Vector3.ZERO, 55.0, false)
		await T._wait_for(func(): return village2.fireworks >= 10 or not village2.party_on, 60.0)
		await _shot(T, "vr_finale_dance", Vector3.ZERO, Vector3.ZERO, 55.0, false)
	var fin_ok: bool = await T._wait_for(func(): return not vr.talk_busy and not vr.party_running and Game.lock_count == 0 and not T.hud.dialog_active and Game.flag("vr_keepsake"), 90.0)
	T.check("veggie rescue: all ten home -> the party runs once and the keepsake is given once", fin_ok and vr.home_count() == 10 and village2.parties == 1 and vr.keepsakes == 1 and Game.flag("vr_party_done"), "parties %d keepsakes %d" % [village2.parties, vr.keepsakes])
	T.check("veggie rescue: the party has a big crowd from round the islands, the band and fireworks (%d dancers at the after-party, %d fireworks)" % [village2.dancers.size(), village2.fireworks],
		village2.fireworks > 0 and village2.band.size() == 3 and village2.dancers.size() >= 12 and village2.crowd_parts.size() > 10 and T.player.state == "normal")
	T.check("veggie rescue: ...nor show after it, and the journal row is done (10/10 home)", _vr_toast(T.hud) == "" and Story.quest_state("vrescue") == "done" and _qtext().contains("10/10 home"), "%s / %s" % [_vr_toast(T.hud), _qtext()])
	var D = load("res://scripts/house_decor.gd")
	if D.DECOR.has("vr_totem"):
		var wh = T.home.find_child("WrenHouse", true, false)
		T.check("veggie rescue: the keepsake is a house decoration (Homecoming Totem)", wh != null and wh.owned("vr_totem"))
	# talk again: no second party / keepsake unless asked
	_elder(T, vr, el, [1])
	await T._wait_for(func(): return not vr.talk_busy and Game.lock_count == 0 and not T.hud.dialog_active, 20.0)
	await _phys(T, 4)
	T.check("veggie rescue: talking to Granny afterwards doesn't re-run the finale", village2.parties == 1 and vr.keepsakes == 1)
	var why5: String = await _roundtrip(T, vr)
	T.check("veggie rescue: save / load after the party (party flags kept, gentle party still on)", why5 == "" and Game.flag("vr_party_done") and Game.flag("vr_keepsake") and village2.lanterns != null and village2.crowd != null, why5)
	el = vr.elder()
	_elder(T, vr, el, [0])
	await T._wait_for(func(): return village2.parties == 2, 20.0)
	await T._wait_for(func(): return not vr.party_running and Game.lock_count == 0 and not T.hud.dialog_active, 90.0)
	T.check("veggie rescue: Granny can throw the party again (no second keepsake)", village2.parties == 2 and vr.keepsakes == 1 and Game.lock_count == 0)
	# after the finale the party tune plays softly as the village's music
	T.tp(drop + Vector3(0, 0.6, 2.5))
	await _phys(T, 10)
	var soft_ok: bool = await T._wait_for(func(): return village2.soft_on and Music.force_track == village2.SOFT, 120.0)
	if Music.is_ready(village2.SOFT) or soft_ok:
		T.check("veggie rescue: after the finale 'Sprouts Come Home' plays softly in the village", soft_ok, "force '%s'" % Music.force_track)
	else:
		T.check("veggie rescue: the village's soft party tune is registered (still rendering, so not forced yet)", village2._soft_reg and Music.force_track != village2.SOFT)
	T.tp(home + Vector3(0, 0.5, 0))
	var soft_off: bool = await T._wait_for(func(): return not village2.soft_on and Music.force_track != village2.SOFT, 6.0)
	T.check("veggie rescue: ...and lets go of the music away from the village", soft_off, "force '%s'" % Music.force_track)
	if perf:
		await _perf_party(T, vr)
	T.main.time_of_day = 11.0
	Game.flags["rook_taken"] = had_rook
	T.tp(home + Vector3(0, 0.5, 0))
	await _phys(T, 5)


# ---------------------------------------------------------------- perf (--vrperf)

static func _measure(T, label: String, secs: float) -> void:
	var n := 0
	var t0 := Time.get_ticks_usec()
	var worst := 0
	var last := t0
	var calls := 0.0
	while Time.get_ticks_usec() - t0 < int(secs * 1e6):
		await T.get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
		n += 1
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var avg := (Time.get_ticks_usec() - t0) / 1000.0 / maxf(1.0, n)
	print("VRPERF %-28s %6.2f ms/frame avg  (%5.1f fps)  worst %5.1f ms  draw calls %.0f" % [label, avg, 1000.0 / avg, worst / 1000.0, calls / maxf(1.0, n)])


static func _perf_sail(T, vr) -> void:
	var b0 = T.boat
	b0.global_position = BJS._open_sea(T, b0)
	if not T.player.in_boat:
		b0.board()
	await _phys(T, 20)
	b0.sail_up = true
	b0.speed = 14.0
	Game.rig.snap()
	var extra: Array = []
	var g0: Dictionary = vr.groups[0]
	while vr.seated_count() < 30:
		var e = vr._new_buddy(g0, g0["veg"][0])
		vr.add_child(e)
		vr._seat(e)
		extra.append(e)
	await _phys(T, 10)
	await _measure(T, "sailing, %d in the sidecar" % vr.seated_count(), 4.0)
	for e in extra:
		e.queue_free()
	await _phys(T, 3)
	vr.sidecar.visible = false
	for b in vr.buddies:
		b.visible = false
	await _measure(T, "sailing, sidecar hidden", 4.0)
	vr.sidecar.visible = true
	for b in vr.buddies:
		b.visible = true
	b0.speed = 0.0
	b0.sail_up = false


static func _perf_party(T, vr) -> void:
	var village = vr.village
	village._build_party(true)
	village.arrive_t = 999.0
	village.party_on = true
	T.tp(village.drop_spot() + Vector3(0, 0.6, 3))
	await _phys(T, 20)
	await _measure(T, "party crowd (%d dancers)" % village.dancers.size(), 4.0)
	village.crowd.visible = false
	await _measure(T, "party crowd hidden", 4.0)
	village.crowd.visible = true
	village.party_on = false
	village._after_party(true)
