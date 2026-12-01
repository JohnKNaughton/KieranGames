extends RefCounted
## Checks for Windmere's spiral city (windmere.gd + windmere_city.gd +
## windmere_fun.gd). Driven by side_steps.gd (T = the test node):
##   await preload("res://scripts/windmere_steps.gd").run(T)

const City = preload("res://scripts/windmere_city.gd")


static func _ray(T, at: Vector3, from_h: float = 60.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, from_h, 0), at - Vector3(0, 2.0, 0), 1)
	q.exclude = [T.player.get_rid()]
	return T.player.get_world_3d().direct_space_state.intersect_ray(q)


static func _y(T, at: Vector3, from_h: float = 60.0) -> float:
	var hit := _ray(T, at, from_h)
	return float(hit.position.y) if hit else -99.0


static func _npc(T, root: Node, n: String):
	var all: Array = T.collect(root, func(x): return "npc_name" in x and x.npc_name == n)
	return all[0] if not all.is_empty() else null


static func _use(T, n, delay: float = 0.6) -> bool:
	n.interact()
	await T.wait(delay)
	return await T.idle()


static func run(T) -> void:
	var wm = T.world.windmere
	T.check("windmere city: built", wm != null and wm.city != null and wm.fun != null)
	if wm == null or wm.city == null:
		return
	var city = wm.city
	var fun = wm.fun
	T.player.invuln = 999.0
	T.main.time_of_day = 11.0
	# --- the cathedral: hollow nave with a roof, an organ, a rose window, a bell tower
	var K: Vector3 = wm.to_global(City.pol(0, 0, City.top_y(3)))
	var floor_y := _y(T, K + Vector3(-2, 0, 0), 6.0)
	var roof_y := _y(T, K + Vector3(-2, 0, 0), 60.0)
	T.check("cathedral: walkable nave floor at the summit", absf(floor_y - K.y) < 0.35, "%.2f vs %.2f" % [floor_y, K.y])
	T.check("cathedral: roofed (ceiling over the nave)", roof_y > K.y + 10.0, "%.2f" % roof_y)
	T.check("cathedral: stained glass + windows meshes", wm.get_node_or_null("StainedGlass") != null and wm.get_node_or_null("CityWindows") != null)
	var belfry: Vector3 = wm.to_global(city.spots["belfry"])
	T.check("cathedral: bell tower with a belfry floor (20 m+ up)", absf(_y(T, belfry + Vector3(0.5, 0, 0.5), 4.0) - (belfry.y - 0.25)) < 0.5 and belfry.y > K.y + 20.0, "%.2f" % _y(T, belfry, 4.0))
	T.check("cathedral: three bells", fun.bell_parts.size() == 3)
	T.check("cathedral: ambience rings the hours at the bell tower", wm.bell_pos().distance_to(belfry) < 8.0)
	# --- tiers + the spiral road, sampled by raycast all the way up
	var rr: Vector3 = city.spots["road_r"]
	var ok_ring := true
	var bad := ""
	for a in range(0, 360, 15):
		var p: Vector3 = wm.to_global(City.pol(rr.x, float(a)))
		var y := _y(T, p, City.top_y(0) + 3.0)   # from just above the road (sky bridges cross over it)
		if absf(y - (wm.global_position.y + City.top_y(0))) > 0.3:
			ok_ring = false
			bad += " T1@%d:%.2f" % [a, y]
	T.check("spiral road: the Market Ward ring road is clear all round", ok_ring, bad)
	var ok_up := true
	bad = ""
	for k in range(1, 4):
		var s: Vector3 = wm.to_global(city.spots["ramp%d_bottom" % k])
		var e: Vector3 = wm.to_global(city.spots["ramp%d_top" % k])
		var last := -99.0
		for i in 9:
			var f := (i + 0.5) / 9.0
			var y := _y(T, s.lerp(e, f), 3.5)
			var want := lerpf(s.y, e.y, f)
			if absf(y - want) > 0.45 or y < last - 0.05:
				ok_up = false
				bad += " ramp%d@%.2f:%.2f/%.2f" % [k, f, y, want]
			last = y
		# through the gate: landing -> tier top
		var gin: Vector3 = wm.to_global(City.pol(City.rim(k) - 5.0, City.GATE_A[k]))
		var yg := _y(T, gin, 30.0)
		if absf(yg - (wm.global_position.y + City.top_y(k))) > 0.3:
			ok_up = false
			bad += " gate%d:%.2f" % [k, yg]
		# the road on the tier between this gate and the next ramp
		if k < 3:
			var a0: float = City.GATE_A[k]
			var a1: float = City.GATE_A[k + 1] - rad_to_deg(atan(City.RAMP_L[k + 1] / City.ramp_re(k + 1)))
			while a1 < a0:
				a1 += 360.0
			var r_k: float = rr.y if k == 1 else rr.z
			var a := a0 + 6.0
			while a < a1 - 2.0:
				var yr := _y(T, wm.to_global(City.pol(r_k, a)), City.top_y(k) + 3.0)
				if absf(yr - (wm.global_position.y + City.top_y(k))) > 0.3:
					ok_up = false
					bad += " T%d@%.0f:%.2f" % [k + 1, a, yr]
				a += 8.0
	T.check("spiral road: ramps climb tier to tier and every gate is open", ok_up, bad)
	T.check("spiral road: the summit is the highest walkable point", absf(_y(T, wm.to_global(wm.LOOKOUT)) - (wm.global_position.y + wm.LOOKOUT_TOP)) < 0.3)
	# --- key NPCs + shops: standing on open ground (nothing on top of them)
	var who := ["Mama Kettle", "Felix the Bard", "Madame Zola", "Toby", "Harbormaster Dulcie", "Clementine", "Farmer Oats", "Bea the Beekeeper", "Pip the Shepherd", "Curator Quill", "Henrietta", "Mr. Fumble", "Juggling Jules", "Pie Marshal Crumble"]
	var lost := ""
	for n in who:
		var npc = _npc(T, wm, n)
		if npc == null:
			lost += " " + n + "(missing)"
			continue
		var gy := _y(T, npc.global_position + Vector3(0, 0.1, 0), 40.0)
		if absf(gy - npc.global_position.y) > 0.6:
			lost += " %s(%.1f vs %.1f)" % [n, gy, npc.global_position.y]
	T.check("windmere: key NPCs stand on open, reachable ground", lost == "", lost)
	# shops: Kettle's door + night bell, the Salty Gull porch, Gull Square well
	var kb: Vector3 = wm.to_global(city.spots["kettle_bell"])
	T.check("windmere: Kettle's night bell is on open ground", absf(_y(T, kb + Vector3(0, 0.1, 0), 20.0) - kb.y) < 0.3)
	var bells: Array = T.collect(wm, func(x): return "on_use" in x and x.get("prompt") == "Ring the night bell")
	T.main.time_of_day = 22.5
	await T.frames(2)
	T.check("windmere: Kettle's night bell works at night", bells.size() == 1 and bells[0].can_interact() and bells[0].global_position.distance_to(kb) < 0.5)
	T.main.time_of_day = 11.0
	await T.frames(2)
	var tp: Vector3 = wm.to_global(city.spots["tavern_porch"])
	T.check("windmere: the Salty Gull porch is on open ground", absf(_y(T, tp + Vector3(0.9, 0.1, 0.9), 20.0) - (wm.global_position.y + City.top_y(0))) < 0.5)
	# --- the stables, paddock and riding loop sit outside the walls
	var cc: Vector3 = wm.CC
	var out_ok := Vector2(wm.STABLE.x - cc.x, wm.STABLE.z - cc.z).length() > City.R_WALL + 8.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pc: Vector3 = wm.PADDOCK + Vector3(sx * wm.PADDOCK_SIZE.x * 0.5, 0, sz * wm.PADDOCK_SIZE.y * 0.5)
			if Vector2(pc.x - cc.x, pc.z - cc.z).length() < City.R_WALL + 5.0:
				out_ok = false
	for h in wm.horses:
		var hl: Vector3 = wm.to_local(h.global_position)
		if Vector2(hl.x - cc.x, hl.z - cc.z).length() < City.R_WALL + 5.0:
			out_ok = false
	T.check("stables: stable, paddock + horses are outside the walls", out_ok)
	var loop_ok: bool = wm.loop_pts.size() >= 20
	for lp in wm.loop_pts:
		var v: Vector3 = lp
		if Vector2(v.x - cc.x, v.z - cc.z).length() < City.R_WALL + 3.5 or Vector2(v.x, v.z).length() > wm.R - 6.0:
			loop_ok = false
	T.check("stables: riding loop runs between the walls and the beach", loop_ok)
	var mg: Vector3 = wm.to_global(city.spots["meadow_gate"])
	var mgy := _y(T, mg, 4.0)
	var gate_y := _y(T, wm.to_global(City.pol(City.R_WALL, City.MEADOW_A)), 4.0)
	T.check("stables: road from the Meadow Gate (gate is open)", absf(mgy - wm.global_position.y - City.G) < 0.6 and absf(gate_y - wm.global_position.y - City.top_y(0)) < 0.3, "%.2f %.2f" % [mgy, gate_y])
	# --- exhibits
	# bell-rope lift up the bell tower, and back down
	T.tp(wm.to_global(city.spots["lift_bottom"]) + Vector3(0, 0.4, 0))
	await T.frames(2)
	fun.lift_up.interact()
	var rode: bool = await T._wait_for(func(): return not fun.is_riding(), 8.0)
	await T.frames(3)
	T.check("bell tower: the lift carries Wren up to the belfry", rode and T.player.global_position.y > belfry.y - 1.0, "%.2f" % T.player.global_position.y)
	fun.ring_spot.interact()
	await T.idle()
	T.check("bell tower: ring the bells (they swing)", fun.bell_swing > 0.0 and Game.flag("wm_rang_bells"))
	# zip line: the cable is clear all the way, and it lands on the quay
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	var zq := PhysicsRayQueryParameters3D.create(fun.zip_a - Vector3(0, 2.2, 0), fun.zip_b - Vector3(0, 2.2, 0) + (fun.zip_a - fun.zip_b).normalized() * 1.5, 1)
	zq.exclude = [T.player.get_rid()]
	var zhit := space.intersect_ray(zq)
	T.check("zip line: nothing in the way of a dangling Wren", zhit.is_empty(), str(zhit.get("position", "")) + " " + str(zhit.get("collider", "")))
	fun.zip_spot.interact()
	var zipped: bool = await T._wait_for(func(): return not fun.is_riding(), 15.0)
	await T.wait(1.2)
	var landed: Vector3 = wm.to_local(T.player.global_position)
	T.check("zip line: belfry -> the harbour quay (outside the walls)", zipped and Game.flag("wm_zipped") and Vector2(landed.x - cc.x, landed.z - cc.z).length() > City.R_WALL + 4.0 and T.player.global_position.y < wm.global_position.y + 8.0 and T.player.state == "normal", str(landed))
	# the human cannon: from the Lantern Ward into the harbour
	T.tp(fun.cannon_spot.global_position + Vector3(0, 0.4, 0))
	await T.frames(2)
	fun.cannon_spot.interact()
	var flew: bool = await T._wait_for(func(): return not fun.is_riding(), 8.0)
	await T.wait(1.0)
	T.check("cannon: launches Wren over the walls into the harbour", flew and Game.flag("wm_cannon") and (T.player.swimming or T.player.global_position.y < 1.0) and Vector2(T.player.global_position.x - fun.cannon_to.x, T.player.global_position.z - fun.cannon_to.z).length() < 6.0, str(T.player.global_position))
	# organ + choir
	T.tp(fun.organ_spot.global_position + Vector3(-1.0, 0.4, 0))
	await T.frames(2)
	fun.organ_spot.interact()
	await T.wait(0.3)
	var singing: bool = fun.choir_t > 0.0
	await T.idle()
	T.check("cathedral: play the organ, the choir sings", singing and Game.flag("wm_organ"))
	# museum: a trophy appears for each boss beaten
	var had := Game.flag("galecrag_done")
	Game.set_flag("galecrag_done", false)
	fun.refresh_trophies()
	var before: int = fun.trophies_shown()
	Game.set_flag("galecrag_done", true)
	fun.refresh_trophies()
	T.check("museum: trophies follow the story flags", fun.trophies_shown() == before + 1)
	Game.set_flag("galecrag_done", had)
	fun.refresh_trophies()
	T.near(fun.curator)
	await T.frames(2)
	T.check("museum: Curator Quill talks", await T.talk(fun.curator))
	# Gull Square: wishing well, juggler, pie contest
	Game.add_glass(10)
	T.tp(fun.well_spot.global_position + Vector3(0, 0.4, 3.0))
	await T.frames(2)
	var g0 := Game.glass
	fun.well_spot.interact()
	await T.idle()
	T.check("wishing well: toss a coin", Game.glass == g0 - 1 and Game.flag("wm_wished"))
	T.near(fun.jules)
	await T.frames(2)
	T.check("juggler: tip Juggling Jules", await T.talk(fun.jules, [1]) and Game.flag("wm_jules_tip"))
	T.near(fun.crumble)
	await T.frames(2)
	g0 = Game.glass
	T.check("pie contest: Gobble, Gobble, Steady beats Big Barnaby", await T.talk(fun.crumble, [0, 0, 0, 1]) and Game.flag("wm_pie_champ") and Game.glass == g0 + 25)
	# hen run: catch all five
	T.near(fun.henrietta)
	await T.frames(2)
	T.check("hens: Henrietta asks for help", await T.talk(fun.henrietta) and Game.flag("wm_hens_asked"))
	for hh in fun.hens:
		var hn: Node3D = hh[0]
		T.tp(hn.global_position + Vector3(0.6, 0.3, 0))
		await T._wait_for(func(): return bool(hh[2]), 2.0)
	T.check("hens: all five caught", fun.hens_caught() == 5, str(fun.hens_caught()))
	T.near(fun.henrietta)
	await T.frames(2)
	T.check("hens: Henrietta's reward", await T.talk(fun.henrietta) and Game.flag("wm_hens_done"))
	# lost & found: three things round the city
	T.near(fun.fumble)
	await T.frames(2)
	T.check("lost & found: Mr. Fumble explains", await T.talk(fun.fumble))
	for ls in fun.lost_spots:
		T.tp(ls.global_position + Vector3(0, 0.4, 0.8))
		await T.frames(2)
		await _use(T, ls, 0.3)
	T.check("lost & found: sock, teddy + spectacles found", fun.lost_found_count() == 3)
	T.near(fun.fumble)
	await T.frames(2)
	g0 = Game.glass
	T.check("lost & found: reward", await T.talk(fun.fumble) and Game.flag("wm_lf_done") and Game.glass == g0 + 40)
	# secrets: back alley, the rooftop run (planks up to the wall walk), Kick Alley
	var planks_ok := true
	for i in 4:
		var a2: Vector3 = wm.to_global(City.pol(78.5, 205.0 + i * 5.0 + 2.5, 0.0))
		if _y(T, a2, 30.0) < wm.global_position.y + 3.0:
			planks_ok = false
	T.check("rooftop run: plank bridges between the roofs", planks_ok)
	var chests := [["wm_alley_chest", 25], ["wm_roof_chest", 30], ["wm_kick_chest", 20]]
	for ch in chests:
		var c = T.collect(wm, func(x): return "on_open" in x and x.get("id") == ch[0])
		if c.is_empty():
			T.check("secret: " + str(ch[0]), false, "missing")
			continue
		var node = c[0]
		var gy := _y(T, node.global_position + Vector3(0, 0.2, 0) + node.global_basis.z * 1.0, 3.0)
		T.tp(node.global_position + node.global_basis.z * 1.2 + Vector3(0, 0.5, 0))
		await T.frames(2)
		g0 = Game.glass
		T.check("secret: %s (+%d) on solid ground" % [ch[0], ch[1]], await _use(T, node) and Game.glass == g0 + int(ch[1]) and gy > -50.0)
	# the parkour town: roofs, bridges, bounces, rooftop folk + secrets
	await preload("res://scripts/windmere_parkour_steps.gd").run(T)
	T.player.invuln = 0.0
	T.main.time_of_day = 11.0
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(3)
