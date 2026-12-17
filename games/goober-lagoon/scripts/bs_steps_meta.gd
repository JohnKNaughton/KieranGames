extends RefCounted
## META tests (`-- --steps=meta`). Uses TEST save files (never the player's profile).
##   profile save/load/.bak/corruption, catalog sanity, earning math, buying + prerequisites,
##   gifts, feats from fake hooks + summaries, milestones at 1 and 3 clears, the M7 gate,
##   mutators + SLOP+ + loadouts applying to main.mods and clearing back out, draft perks,
##   the Lab (browse + buy animation), the JARS EARNED screen and the mutator picker.
## Shots (--bsshot): meta_lab, meta_lab_buy, meta_lab_feats, meta_lab_stats, meta_lab_late,
##   meta_summary, meta_summary_milestone, meta_picker.

const TEST_PATH := "user://bioslop_meta_TEST.json"


static func _write(p: String, text: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## One deterministic pad tap on a META screen: press for one of the screen's own
## (idle) frames, wait until its Pads has played the press out, then one more frame.
## (Screens poll in _process; fixed physics waits raced it under CPU load.)
static func _tap(scr: Node, key: String) -> void:
	var pads = scr.get("pads")
	if pads == null:
		return
	var tree := scr.get_tree()
	var n := 0
	while n < 30 and not bool(pads.get("_primed")):   # its first poll eats presses
		await tree.process_frame
		n += 1
	pads.press(-1, key, 1)
	n = 0
	while n < 60 and ((pads.fake.get(-1, {}) as Dictionary).has(key)):
		await tree.process_frame
		n += 1
	await tree.process_frame
	await tree.process_frame


static func run(t) -> void:
	var Meta = load("res://scripts/bs_meta.gd")
	var U = load("res://scripts/bs_unlocks.gd")
	var F = load("res://scripts/bs_feats.gd")
	var M = load("res://scripts/bs_mutators.gd")
	var G = load("res://scripts/bs_grotto.gd") if ResourceLoader.exists("res://scripts/bs_grotto.gd") else null
	var old_path: String = Meta.path
	var g_old := ""
	if G != null:
		g_old = G.save_path
		G.save_path = "user://bioslop_friends_METATEST.json"
		G.reset_save()
	Meta.path = TEST_PATH
	Meta.reset()

	# ---------------------------------------------------------- catalog sanity
	var ids: Array = U.ids()
	t.ok(ids.size() >= 40 and ids.size() <= 60, "meta: catalog has %d unlocks (40-60)" % ids.size())
	var bad := []
	for it in U.ITEMS:
		for r in it.get("req", []):
			if U.get_item(str(r)).is_empty():
				bad.append("%s->%s" % [it["id"], r])
		var nd: Dictionary = it.get("need", {})
		if nd.has("feat") and F.get_feat(str(nd["feat"])).is_empty():
			bad.append("%s needs feat %s" % [it["id"], nd["feat"]])
		if str(it["cat"]) == "mutator" and not M.MUTATORS.has(str(it["data"]["mut"])):
			bad.append("mutator %s" % it["id"])
	t.ok(bad.is_empty(), "meta: every req / need / mutator id exists %s" % str(bad))
	t.ok(F.FEATS.size() >= 25, "meta: %d feats (>= 25)" % F.FEATS.size())
	var gifts_ok := true
	for f in F.FEATS:
		if str(f.get("gift", "")) != "" and U.get_item(str(f["gift"])).is_empty():
			gifts_ok = false
	t.ok(gifts_ok, "meta: feat gifts point at real unlocks")
	var cheapest := 9999
	var total_cost := 0
	for it in U.ITEMS:
		total_cost += int(it["cost"])
		if (it.get("req", []) as Array).is_empty() and (it.get("need", {}) as Dictionary).is_empty():
			cheapest = mini(cheapest, int(it["cost"]))
	print("  info catalog total cost %d jars, cheapest root %d" % [total_cost, cheapest])

	# ---------------------------------------------------------- profile file
	t.ok(Meta.jars() == 0 and Meta.clears() == 0 and Meta.unlocked_ids().is_empty(), "meta: fresh profile is empty")
	Meta.add_jars(500)
	t.ok(Meta.buy("snacks_pantry"), "meta: buy a root unlock")
	t.ok(Meta.jars() == 460 and Meta.is_unlocked("snacks_pantry"), "meta: buying spends the cost (460 left)")
	t.ok(Meta.save_profile(), "meta: save")
	Meta.reload_profile()
	t.ok(Meta.jars() == 460 and Meta.is_unlocked("snacks_pantry") and int(Meta.stats()["bought"]) == 1, "meta: reload reads it back")
	Meta.save_profile()   # second save: the first file becomes the .bak
	t.ok(FileAccess.file_exists(TEST_PATH + ".bak"), "meta: a .bak of the last good file exists")
	_write(TEST_PATH, "{ this is not json at all ]]]")
	Meta.reload_profile()
	t.ok(Meta.jars() == 460 and Meta.is_unlocked("snacks_pantry"), "meta: corrupt file -> falls back to the .bak")
	_write(TEST_PATH, "garbage")
	_write(TEST_PATH + ".bak", "")
	Meta.reload_profile()
	t.ok(Meta.jars() == 0 and Meta.unlocked_ids().is_empty(), "meta: corrupt file AND .bak -> a fresh profile, no crash")
	_write(TEST_PATH, JSON.stringify({"version": 1, "jars": "lots", "stats": {"runs": "x", "clears": 2}, "unlocked": ["oops"], "feats": {"first_splat": true}, "cfg": 7}))
	Meta.reload_profile()
	t.ok(Meta.jars() == 0 and Meta.clears() == 2 and int(Meta.stats()["runs"]) == 0 and Meta.is_feat_done("first_splat") and Meta.run_cfg()["mutators"] is Array, "meta: junk fields are cleaned field by field")
	Meta.reset()

	# ---------------------------------------------------------- buying + prerequisites
	Meta.add_jars(100)
	t.ok(Meta.state("snacks_bouncy") == "locked" and not Meta.buy("snacks_bouncy"), "meta: a child unlock is locked before its parent")
	t.ok(Meta.state("snacks_sloppy2") == "locked", "meta: SLOPPY packs locked")
	Meta.buy("snacks_pantry")
	t.ok(Meta.state("snacks_bouncy") == "buyable", "meta: parent owned -> child buyable")
	t.ok(Meta.state("snacks_forbidden") == "locked", "meta: a clears-gated unlock stays locked")
	Meta.reset()
	Meta.add_jars(10)
	t.ok(Meta.state("mut_bighead") == "poor" and not Meta.buy("mut_bighead"), "meta: not enough jars -> 'poor', no buy")

	# ---------------------------------------------------------- earning math
	Meta.reset()
	var first := {"start": 1, "reached": 2, "cleared": [1], "progress": 0.45, "bosses": 1, "rescues": 6, "kills": 140,
		"deaths": 9, "friends_new": 1, "friends_met": 1, "players": 2, "difficulty": "easy", "mutators": [],
		"m_deaths": {1: 4}, "m_times": {1: 480.0}}
	var r1: Dictionary = Meta.award_run(first)
	print("  info first run (dies in M2): %d jars  %s" % [int(r1["total"]), str(r1["lines"])])
	t.ok(int(r1["total"]) >= cheapest and int(r1["total"]) >= 60 and int(r1["total"]) <= 150, "meta: a first run dying in M2 earns 60-150 jars (%d)" % int(r1["total"]))
	t.ok(Meta.jars() == int(r1["total"]) and int(r1["jars_after"]) == Meta.jars(), "meta: award adds the total")
	t.ok((r1["new_feats"] as Array).has("first_splat"), "meta: First Splat fires from the summary")
	t.ok(not (r1["affordable"] as Array).is_empty(), "meta: something became affordable (%d)" % (r1["affordable"] as Array).size())
	t.ok(int(Meta.stats()["runs"]) == 1 and int(Meta.stats()["kills"]) == 140 and int(Meta.stats()["m1_clears"]) == 1, "meta: lifetime stats add up")
	var r1b: Dictionary = Meta.award_run(first)
	t.ok(not (r1b["new_feats"] as Array).has("first_splat"), "meta: a feat pays only once")
	var m3 := first.duplicate(true)
	m3["cleared"] = [1, 2]
	m3["reached"] = 3
	m3["bosses"] = 2
	var r3: Dictionary = Meta.award_run(m3)
	print("  info run dying in M3: %d jars" % int(r3["total"]))
	var arc := first.duplicate(true)
	arc["difficulty"] = "arcade"
	arc["mutators"] = ["turbo", "rain"]
	var ra: Dictionary = Meta.award_run(arc)
	t.ok(int(ra["total"]) > int(r1b["total"]), "meta: ARCADE + mutators pay a bonus (%d > %d)" % [int(ra["total"]), int(r1b["total"])])

	# ---------------------------------------------------------- milestones 1 and 3 clears
	Meta.reset()
	t.ok(not Meta.slop_plus_unlocked() and not Meta.true_finale_unlocked() and Meta.next_mission_after(6) == 0, "meta: no milestones on a fresh profile")
	var clear := {"start": 1, "reached": 6, "cleared": [1, 2, 3, 4, 5, 6], "bosses": 6, "rescues": 30, "kills": 900, "deaths": 20,
		"friends_new": 4, "friends_met": 5, "players": 2, "difficulty": "easy", "mutators": [], "cleared_game": true,
		"m_deaths": {1: 3, 6: 0}, "m_times": {1: 300.0}}
	var c1: Dictionary = Meta.award_run(clear)
	print("  info first full clear: %d jars" % int(c1["total"]))
	t.ok((c1["milestones"] as Array).has("slop_plus") and Meta.slop_plus_unlocked(), "meta: 1st clear -> SLOP+ milestone")
	t.ok((c1["new_feats"] as Array).has("slop_stopper") and (c1["new_feats"] as Array).has("flawless_finale") and (c1["new_feats"] as Array).has("speed_slurper"), "meta: clear feats fire (Slop Stopper, Flawless Finale, Speed Slurper)")
	t.ok(not Meta.true_finale_unlocked(), "meta: true finale still locked at 1 clear")
	var c2: Dictionary = Meta.award_run(clear)
	t.ok((c2["milestones"] as Array).is_empty() and Meta.clears() == 2, "meta: 2nd clear, no milestone")
	var c3: Dictionary = Meta.award_run(clear)
	t.ok((c3["milestones"] as Array).has("true_finale") and Meta.true_finale_unlocked() and (c3["new_feats"] as Array).has("hat_trick"), "meta: 3rd clear -> TRUE FINALE milestone + Hat Trick")
	t.ok(Meta.next_mission_after(6) == (7 if ResourceLoader.exists("res://scripts/bs_m7.gd") else 0) and Meta.next_mission_after(3) == 0, "meta: M7 gate follows bs_m7.gd (%d)" % Meta.next_mission_after(6))
	var not_from_1 := clear.duplicate(true)
	not_from_1["cleared_game"] = false   # what the tracker reports for a Mission Select run
	Meta.award_run(not_from_1)
	t.ok(Meta.clears() == 3, "meta: a run that didn't start at M1 isn't a clear")
	var tc := clear.duplicate(true)
	tc["true_clear"] = true
	tc["cleared"] = [1, 2, 3, 4, 5, 6, 7]
	var c4: Dictionary = Meta.award_run(tc)
	t.ok((c4["gifts"] as Array).has("hero_slopling") and Meta.hero_visible("slopling"), "meta: TRUE clear gifts the Slopling")

	# ---------------------------------------------------------- gifts + heroes + perks
	Meta.reset()
	t.ok(not Meta.hero_visible("rudder") and Meta.hero_visible("brassie"), "meta: secret heroes hidden, normal heroes visible")
	var pb := {"cleared": [], "reached": 1, "feats": ["pea_brain", "intern_affairs"], "kills": 5}
	var g1: Dictionary = Meta.award_run(pb)
	t.ok((g1["gifts"] as Array).has("mut_pea") and (g1["gifts"] as Array).has("hero_intern") and Meta.hero_visible("golden_intern"), "meta: feat gifts unlock Pea Purist + the Golden Intern")
	t.ok(Meta.mutators_owned().has("pea"), "meta: gifted mutator is owned")
	Meta.add_jars(1000)
	Meta.buy("draft_reroll")
	Meta.buy("draft_4th")
	Meta.buy("draft_start")
	var dp: Dictionary = Meta.draft_perks()
	t.ok(int(dp["cards"]) == 4 and int(dp["rerolls"]) == 1 and str(dp["start"]) == "common", "meta: draft perks add up %s" % str(dp))
	var dopt: Dictionary = Meta.draft_opts()
	t.ok(dopt.has("unlocked_snacks") and int(dopt["cards"]) == 4 and dopt["start_snacks"] is Array, "meta: draft_opts() for UPGRADES")

	# ---------------------------------------------------------- tracker + fake hooks
	var main: Node = t.main
	Meta.reset()
	Meta.begin_run(main, {"mutators": [], "loadouts": [], "slop_plus": false})
	var trk: Node = Meta.tracker(main)
	t.ok(trk != null, "meta: begin_run adds the feat tracker")
	if trk != null:
		var veh := Node3D.new()
		veh.add_to_group("bs_vehicle")
		main.add_child(veh)
		trk._on_started(1)
		trk._on_hook("kill", {"target": null, "kind": "slop_blimp", "by": veh, "pos": Vector3.ZERO})
		trk._on_all_out()
		trk._on_cleared(1, {"deaths": 0, "time": 200.0})
		var s: Dictionary = trk.summary()
		t.ok((s["feats"] as Array).has("kamikaze_kid"), "meta: Kamikaze Kid from a fake kill hook (airship + ride)")
		t.ok((s["feats"] as Array).has("stubborn") and (s["cleared"] as Array).has(1) and int(s["continues"]) == 1, "meta: continue + clear -> Stubborn Slop, mission logged")
		veh.queue_free()
		var res: Dictionary = Meta.end_run(main)
		t.ok((res["new_feats"] as Array).has("clean_plate") and (res["new_feats"] as Array).has("kamikaze_kid") and Meta.tracker(main) == null, "meta: end_run awards (Clean Plate + Kamikaze Kid) and removes the tracker")

	# ---------------------------------------------------------- mutators + SLOP+ + loadouts on a real run
	Meta.reset()
	main.reset_mods()
	main.mods["dmg"] = 2.0   # someone else's (UPGRADES') share must survive
	var mcfg := {"mutators": ["turbo", "moon", "bighead", "explode", "confetti", "bonk", "rain", "balloon", "pinata"], "loadouts": ["load_heavy", "load_bombs", "load_camel"], "slop_plus": true}
	Meta.begin_run(main, mcfg)
	await t.start(2, "easy", 0)
	t.ok(is_equal_approx(float(main.mod("game_speed", 1.0)), 1.3) and is_equal_approx(float(main.mod("gravity", 1.0)), 0.4) and is_equal_approx(float(main.mod("head_scale", 1.0)), 1.8), "meta: turbo / moon / big head write mods")
	t.ok(is_equal_approx(float(main.mod("enemy_hp", 1.0)), 1.5) and is_equal_approx(float(main.mod("elite_chance", 0.0)), 0.25), "meta: SLOP+ writes enemy_hp + elite_chance")
	t.ok(int(main.mod("bombs", 0)) == 5 and is_equal_approx(float(main.mod("dmg", 1.0)), 2.0), "meta: Pocket Goo adds bombs; other mods untouched")
	var p0: Node = t.player(0)
	t.ok(p0 != null and str(p0.weapon) == "heavy", "meta: Heavy Breakfast loadout -> starts with H (%s)" % (str(p0.weapon) if p0 != null else "?"))
	var camel := false
	for v in main.get_tree().get_nodes_in_group("bs_vehicle"):
		if str(v.get("kind")) == "slop_camel":
			camel = true
	t.ok(camel, "meta: Camel Call-In parks a camel at the start")
	var e: Node = main.spawn_enemy("goon_grunt", p0.global_position + Vector3(6, 0, 0), {"awake": true})
	await t.wait_phys(20)
	var ballooned := e != null and is_instance_valid(e) and e.get_node_or_null("MetaBalloon") != null
	t.ok(ballooned, "meta: Balloon World ties a balloon to a walker")
	var foes0: int = main.get_tree().get_nodes_in_group("bs_enemy").size()
	if e != null and is_instance_valid(e):
		e.bs_hit(999.0, e.global_position, "pea", p0)
		main.after_hit(e, true, p0, "pea", 999.0, e.global_position, true)
	await t.wait_phys(4)
	t.ok(main.fx != null, "meta: everything-explodes / confetti ran on a kill without errors")
	# bonk: drop P1 onto P2's head
	var p1: Node = t.player(1)
	t.put(1, p0.global_position + Vector3(4, 0, 0))
	await t.wait_phys(10)
	t.put(0, p1.global_position + Vector3(0, 1.75, 0))
	p0.velocity = Vector3(0, -3, 0)
	await t.wait_phys(3)
	t.ok(p0.velocity.y > 5.0 or p0.global_position.y > p1.global_position.y + 2.5, "meta: Friendly Bonk launches a hero off a buddy's head")
	var mu: Node = main.get_node_or_null("BsMutators")
	if mu != null:
		mu._rain_t = 0.0
	await t.wait_phys(3)
	t.ok(main.get_tree().get_nodes_in_group("bs_enemy").size() >= foes0 - 1, "meta: Slop Rain drops blobs")
	if t.shooting:
		var fl0 = main.get_tree().get_first_node_in_group("bs_flow")
		if fl0 != null and fl0.get("cards") != null:
			fl0.cards.visible = false
		await t.wait_phys(30)
		await t.shot("meta_mutators_ingame")
	var mres: Dictionary = Meta.end_run(main)
	t.ok(int(mres["summary"].get("kills", 0)) >= 1 and int(mres["total"]) >= 5, "meta: a real run's pops reach the summary (kills %d, %d jars)" % [int(mres["summary"].get("kills", 0)), int(mres["total"])])
	t.ok(not main.mods.has("game_speed") and not main.mods.has("gravity") and not main.mods.has("enemy_hp") and not main.mods.has("bombs") and is_equal_approx(float(main.mod("dmg", 1.0)), 2.0), "meta: end_run takes every mutator mod back out %s" % str(main.mods))
	# secret hero models (same rig as bs_heroes)
	var MH = load("res://scripts/bs_meta_heroes.gd")
	var hx: float = p0.global_position.x + 3.0
	var hero_ok := true
	var models: Array = []
	for i in MH.ROSTER.size():
		var hid := str(MH.ROSTER[i]["id"])
		var mdl: Node3D = MH.build(hid, main.SLOT_COLORS[i % 4])
		main.world.add_child(mdl)
		mdl.global_position = Vector3(hx + i * 2.2, main.mission.ground_y(hx + i * 2.2), 0.6)
		mdl.rotation.y = 0.35
		models.append(mdl)
		for stt in ["idle", "run", "shoot", "jump", "die", "ride", "win"]:
			mdl.pose(stt, 0.3, Vector2(1, 0.5))
		mdl.pose("win" if i % 2 == 0 else "shoot", 0.4, Vector2(1, 0.3))
		if not (mdl.has_method("muzzle") and mdl.muzzle() is Vector3) or U.unlock_for_hero(hid) == "" or MH.portrait(hid, Color.RED).is_empty():
			hero_ok = false
	t.ok(hero_ok, "meta: 4 secret heroes build, pose, have a muzzle + an unlock id + a portrait")
	if t.shooting:
		for p in main.players:
			p.visible = false
		var hud = main.get("hud")
		if hud != null:
			hud.visible = false
		var fl = main.get_tree().get_first_node_in_group("bs_flow")
		if fl != null and fl.get("cards") != null:
			fl.cards.visible = false
		main.cam.global_position = Vector3(hx + 3.3, models[0].global_position.y + 1.3, 9.5)
		main.cam.set_physics_process(false)
		main.cam.set_process(false)
		await t.wait_phys(2)
		await t.shot("meta_secret_heroes")
		main.cam.set_physics_process(true)
		main.cam.set_process(true)
		if hud != null:
			hud.visible = true
	for mdl in models:
		mdl.queue_free()
	main.reset_mods()
	main.quit_to_bioslop_title()
	Engine.time_scale = 1.0
	await t.wait_phys(3)

	# ---------------------------------------------------------- the screens
	Meta.reset()
	Meta.add_jars(420)
	for id in ["snacks_pantry", "snacks_bouncy", "draft_reroll", "load_bombs", "load_heavy", "mut_bighead", "mut_confetti", "mut_turbo", "hero_rudder"]:
		Meta.load_profile()["unlocked"][id] = true
	Meta.load_profile()["stats"]["clears"] = 1
	Meta.load_profile()["stats"]["runs"] = 4
	Meta.load_profile()["stats"]["kills"] = 812
	Meta.load_profile()["feats"]["first_splat"] = true
	Meta.load_profile()["feats"]["clean_plate"] = true
	Meta.save_profile()
	var layer := CanvasLayer.new()
	layer.layer = 50
	main.add_child(layer)
	var Lab = load("res://scripts/bs_lab.gd")
	var lab: Control = Lab.new()
	layer.add_child(lab)
	lab.open()
	await t.wait_phys(2)
	t.ok(lab.visible and lab.current_id() == "snacks_pantry", "meta: Lab opens on the first snack pack")
	await _tap(lab, "right")
	t.ok(lab.col == 1, "meta: ▶ moves to the next column")
	lab.select("snacks_spicy")
	await t.wait_phys(2)
	t.ok(lab.current_id() == "snacks_spicy" and Meta.state("snacks_spicy") == "buyable", "meta: cursor on a buyable item")
	if t.shooting:
		await t.wait_phys(20)
		await t.shot("meta_lab")
	var j0: int = Meta.jars()
	await _tap(lab, "ok")
	t.ok(not lab.anim.is_empty(), "meta: ✕ starts the goo-pour animation")
	if t.shooting:
		await t.wait_until(func(): return lab.anim.is_empty() or float(lab.anim["t"]) > 0.75, 200)
		await t.shot("meta_lab_pour")
		await t.wait_until(func(): return lab.anim.is_empty() or float(lab.anim["t"]) > 1.3, 200)
		await t.shot("meta_lab_buy")
	await t.wait_until(func(): return lab.anim.is_empty(), 400)
	t.ok(Meta.is_unlocked("snacks_spicy") and Meta.jars() == j0 - 70, "meta: the Lab bought it (jars %d -> %d)" % [j0, Meta.jars()])
	lab.select("snacks_forbidden")
	await _tap(lab, "ok")
	t.ok(lab.anim.is_empty() and not Meta.is_unlocked("snacks_forbidden"), "meta: ✕ on a locked item just shakes")
	lab.select("snacks_pantry")
	await _tap(lab, "up")
	await _tap(lab, "right")
	t.ok(lab.page == 1, "meta: ▲ to the tabs, ▶ flips to FEATS")
	if t.shooting:
		await t.wait_phys(6)
		await t.shot("meta_lab_feats")
	await _tap(lab, "right")
	if t.shooting:
		await t.wait_phys(6)
		await t.shot("meta_lab_stats")
	await _tap(lab, "back")
	t.ok(not lab.visible, "meta: ○ closes the Lab")
	# late game Lab (true finale open)
	Meta.load_profile()["stats"]["clears"] = 3
	Meta.add_jars(1500)
	for it in U.ITEMS:
		if randi() % 2 == 0:
			Meta.load_profile()["unlocked"][str(it["id"])] = true
	Meta.save_profile()
	lab.open()
	lab.select("mut_rain")
	if t.shooting:
		await t.wait_phys(20)
		await t.shot("meta_lab_late")
	lab.close()

	# JARS EARNED
	Meta.reset()
	Meta.add_jars(30)
	var RS = load("res://scripts/bs_run_summary.gd")
	var rs: Control = RS.new()
	layer.add_child(rs)
	var got := []
	rs.finished.connect(func(k, r): got.append([k, r]))
	var sres: Dictionary = Meta.award_run(first)
	rs.show_summary(sres)
	await t.wait_until(func(): return rs.phase != "tally", 600)
	t.ok(rs.phase in ["moments", "done"] and rs.shown_total() == int(sres["total"]), "meta: the tally counts every line")
	if t.shooting:
		await t.wait_phys(10)
		await t.shot("meta_summary")
	while rs.visible:
		rs.pads.press(-1, "ok", 2)
		await t.wait_phys(45)
	t.ok(got.size() == 1 and str(got[0][0]) == "summary", "meta: ✕ finishes the summary")
	# milestone moment
	Meta.reset()
	var mres2: Dictionary = Meta.award_run(clear)
	rs.show_summary(mres2)
	rs.pads.press(-1, "ok", 2)
	await t.wait_until(func(): return rs.phase == "moments", 600)
	t.ok(rs.phase == "moments", "meta: the first clear shows a milestone moment")
	if t.shooting:
		await t.wait_phys(40)
		await t.shot("meta_summary_milestone")
	while rs.visible:
		rs.pads.press(-1, "ok", 2)
		await t.wait_phys(45)

	# MUTATOR PICKER
	Meta.reset()
	Meta.load_profile()["stats"]["clears"] = 1
	for id in ["mut_bighead", "mut_confetti", "mut_turbo", "mut_moon", "mut_rain", "mut_explode", "load_heavy", "load_spread", "load_bombs", "load_camel"]:
		Meta.load_profile()["unlocked"][id] = true
	t.ok(Meta.picker_needed(), "meta: picker needed once anything is owned")
	got.clear()
	rs.show_picker([-1])
	await t.wait_phys(2)
	t.ok(rs.rows_of(0).size() == 5 and rs.rows_of(1).size() == 6, "meta: picker lists SLOP+ + 4 kits | 6 mutators")
	await _tap(rs, "ok")           # SLOP+ on
	await _tap(rs, "down")
	await _tap(rs, "ok")           # Pocket Goo? (catalog order: bombs, heavy, spread, camel)
	await _tap(rs, "right")
	await _tap(rs, "ok")           # a mutator
	await _tap(rs, "down")
	await _tap(rs, "ok")
	rs.toggle({"kind": "loadout", "id": "load_heavy"})
	rs.toggle({"kind": "loadout", "id": "load_spread"})
	t.ok(not (rs.cfg["loadouts"] as Array).has("load_heavy") and (rs.cfg["loadouts"] as Array).has("load_spread"), "meta: weapon kits are exclusive")
	t.ok(bool(rs.cfg["slop_plus"]) and (rs.cfg["mutators"] as Array).size() == 2 and rs.jar_mul() > 1.4, "meta: toggles work (SLOP+, 2 mutators, bonus x%.2f)" % rs.jar_mul())
	if t.shooting:
		await t.wait_phys(10)
		await t.shot("meta_picker")
	for i in 8:
		await _tap(rs, "down")
	await _tap(rs, "ok")
	t.ok(got.size() == 1 and got[0][1] is Dictionary and bool(got[0][1]["slop_plus"]), "meta: START returns the cfg")
	t.ok(bool(Meta.run_cfg()["slop_plus"]), "meta: picks are remembered for next time")
	layer.queue_free()

	Meta.reset()
	Meta.path = old_path
	Meta.reload_profile()
	if G != null:
		G.reset_save()
		G.save_path = g_old
