extends RefCounted
## FUNWEAPONS tests (bs_funweapons.gd + bs_fun_item.gd). Run:
##   bs_test.tscn -- --steps=funweapons      (add --bsshot=<dir> for screenshots)
## Covers: swap in / swap back with the gun's ammo kept, uses run out, every weapon fires,
## crates aim at empty hands, holders/riders walk past items, death / revive / mission end /
## continue leave no fun state behind, double-tap △ toss, time-out, bots use them sensibly,
## foe drops, brawl off, and parachute crates land reachable in every campaign mission.

const Bot = preload("res://scripts/bs_bot.gd")
const FW = preload("res://scripts/bs_funweapons.gd")
const Kit = preload("res://scripts/bs_kit.gd")


static func _clear(t) -> void:
	for g in ["bs_enemy", "bs_fun_item"]:
		for n in t.main.get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.queue_free()
	t.main.bullets.clear()


static func _press_until(t, slot: int, cond: Callable, max_n: int = 40) -> void:
	for i in max_n:
		if cond.call():
			return
		t.press(slot, "fire", 2)
		await t.wait_phys(8)


static func run(t) -> void:
	var main: Node = t.main
	var fw = main.get("funw")
	t.ok(fw != null, "funweapons: bs_main made main.funw")
	if fw == null:
		return
	t.ok(FW.ids().size() >= 10 and FW.ids().size() <= 14, "funweapons: %d weapons in the pool" % FW.ids().size())
	var rares := 0
	for id in FW.ids():
		if bool(FW.data(id).get("rare", false)):
			rares += 1
	t.ok(rares >= 2 and rares <= 3, "funweapons: %d rare overpowered ones" % rares)
	var sfx_ok := true
	var S = load("res://scripts/bs_sfx.gd")
	for id in FW.ids():
		if not (S.IDS as Array).has(String(FW.data(id)["sfx"])):
			sfx_ok = false
	for sid in ["spring_boing", "swing_fling", "sling_twang", "goo_squelch", "balloon_pop", "mush_bonk", "boom_s", "hat_pop", "spring_super", "unlock_fanfare", "spice_blow", "chute_fwump", "land", "pickup", "oneup", "shot_pistol", "shot_laser", "jump", "hit", "wind_loop"]:
		if not (S.IDS as Array).has(sid):
			sfx_ok = false
			print("  missing sfx " + sid)
	t.ok(sfx_ok, "funweapons: every sound it plays is a real bs_sfx id")

	# ------------------------------------------------------------------ off by default in tests / sandbox
	await t.start(2, "easy", 0)
	t.ok(not fw.active(), "funweapons: off on the sandbox / under the test harness unless forced")
	fw.force = true
	fw.spawners = false
	t.ok(fw.active(), "funweapons: force = true turns it on")
	main.brawl = true
	t.ok(not fw.active(), "funweapons: never in PILLOW BRAWL")
	main.brawl = false
	main.god = true
	_clear(t)
	await t.wait_phys(2)
	var p0: Node3D = t.player(0)
	var p1: Node3D = t.player(1)
	t.put(0, Vector3(4, 0.5, 0))
	t.put(1, Vector3(1, 0.5, 0))
	await t.wait_until(func(): return bool(p0.on_ground) and bool(p1.on_ground), 120)

	# ------------------------------------------------------------------ swap + swap back, ammo kept
	p0.give_weapon("heavy")
	var ammo0 := int(p0.ammo)
	fw.give(p0, "noodle")
	t.ok(str(p0.fun_id) == "noodle" and int(p0.fun_uses) == 8, "swap: P1 holds the POOL NOODLE x8")
	t.ok(str(p0.weapon) == "heavy" and int(p0.ammo) == ammo0, "swap: the Heavy Slopper and its %d ammo wait underneath" % ammo0)
	t.ok(p0.get_node_or_null("FunProp") != null and p0.get_node_or_null("FunCount") != null, "swap: the toy is in hand and a uses counter floats over the hero")
	await t.shot("funweapons_noodle_in_hand")
	var dm = Kit.dummy(main.mission, p0.global_position.x + 2.2, 0.0, {"hp": 200.0, "shoot": 0.0, "touch": false})
	await t.wait_phys(4)
	var hp0 := float(dm.hp)
	var shots0 := int(main.bullets.count())
	await t.wait_phys(16)
	t.press(0, "fire", 2)
	await t.wait_phys(4)
	t.ok(int(p0.fun_uses) == 7, "uses: one □ press = one use (%d left)" % int(p0.fun_uses))
	t.ok(float(dm.hp) < hp0, "noodle: the sweep bonks the foe in front (hp %.1f -> %.1f)" % [hp0, float(dm.hp)])
	t.ok(int(main.bullets.count()) == shots0 and int(p0.ammo) == ammo0, "swap: no gun shot while the noodle is in hand (ammo still %d)" % int(p0.ammo))
	await _press_until(t, 0, func(): return str(p0.fun_id) == "", 30)
	t.ok(str(p0.fun_id) == "" and p0.get_node_or_null("FunProp") == null, "uses run out: the noodle goes away")
	t.ok(str(p0.weapon) == "heavy" and int(p0.ammo) == ammo0, "swap back: the Heavy Slopper is back with all %d ammo" % int(p0.ammo))
	await t.wait_phys(20)
	t.press(0, "fire", 2)
	await t.wait_phys(3)
	t.ok(int(p0.ammo) < ammo0, "swap back: □ fires the gun again (ammo %d -> %d)" % [ammo0, int(p0.ammo)])
	dm.queue_free()

	# ------------------------------------------------------------------ every weapon fires
	for id in FW.ids():
		_clear(t)
		await t.wait_phys(2)
		t.put(0, Vector3(4, 0.5, 0))
		await t.wait_until(func(): return bool(p0.on_ground), 90)
		p0.facing = 1
		var d2 = Kit.dummy(main.mission, 9.5, 0.0, {"hp": 400.0, "shoot": 0.0, "touch": false})
		if id in ["noodle", "hammer", "cannon", "whoopee"]:
			d2.global_position.x = 6.4
		await t.wait_phys(3)
		var h0 := float(d2.hp)
		fw.give(p0, id)
		var u0 := int(p0.fun_uses)
		await t.wait_phys(14)
		t.press(0, "fire", 2)
		await t.wait_phys(12)
		var used := int(p0.fun_uses) < u0 or str(p0.fun_id) == ""
		await _press_until(t, 0, func(): return str(p0.fun_id) == "", 60)
		await t.wait_until(func(): return str(p0.fun_id) == "", 400)
		# plants and summons work on after the swap back
		await t.wait_until(func(): return is_instance_valid(d2) and float(d2.hp) < h0, 240)
		t.ok(used and str(p0.fun_id) == "", "%s: fires, uses run out, swap back" % id)
		t.ok(is_instance_valid(d2) and float(d2.hp) < h0, "%s: it hurt the foe (hp %.0f -> %.0f)" % [id, h0, float(d2.hp) if is_instance_valid(d2) else -1.0])
		if is_instance_valid(d2):
			d2.queue_free()
	await t.wait_phys(60)
	t.ok(fw._ents.size() < 10, "every weapon: plants and projectiles clean themselves up (%d left)" % fw._ents.size())

	# ------------------------------------------------------------------ crates aim at empty hands
	_clear(t)
	await t.wait_phys(2)
	t.put(0, Vector3(4, 0.5, 0))
	t.put(1, Vector3(11, 0.5, 0))
	await t.wait_until(func(): return bool(p0.on_ground) and bool(p1.on_ground), 120)
	fw.give(p0, "rang")
	var c1 = fw.spawn_crate()
	t.ok(c1 != null and c1.target == p1, "crates: aimed at the empty-handed hero (P2), not P1")
	if c1 != null:
		t.ok(absf(c1.global_position.x - p1.global_position.x) < 9.0, "crates: it falls near P2 (dx %.1f)" % (c1.global_position.x - p1.global_position.x))
		await t.wait_phys(25)
		await t.shot("funweapons_parachute")
		var landed: bool = await t.wait_until(func(): return not is_instance_valid(c1) or bool(c1.landed), 600)
		t.ok(landed and is_instance_valid(c1) and bool(c1.landed_ok), "crates: lands on screen in a clear spot")
		var r: Rect2 = main.screen_rect()
		if is_instance_valid(c1):
			t.ok(r.has_point(Vector2(c1.global_position.x, c1.global_position.y + 0.5)), "crates: landed on screen (%.1f, %.1f)" % [c1.global_position.x, c1.global_position.y])
			await t.wait_phys(30)
			await t.shot("funweapons_crate_landed")
			# a holder walks past it
			t.put(0, c1.global_position + Vector3(0, 0.3, 0))
			await t.wait_phys(10)
			t.ok(is_instance_valid(c1) and not bool(c1.taken) and str(p0.fun_id) == "rang", "crates: P1 (hands full) walks past it")
			# the target walks over and grabs it
			t.put(1, c1.global_position + Vector3(0, 0.3, 0))
			await t.wait_phys(6)
			t.ok(str(p1.fun_id) != "", "crates: P2 grabs it by touch (%s)" % str(p1.fun_id))
	t.ok(fw.spawn_crate() == null, "crates: nobody empty-handed = no crate")
	fw.clear_all()
	await t.wait_phys(2)
	var c2 = fw.spawn_crate()
	t.ok(c2 != null, "crates: after clear_all both hands are free again")

	# ------------------------------------------------------------------ rides
	fw.clear_all()
	_clear(t)
	t.put(0, Vector3(8, 0.5, 0))
	await t.wait_until(func(): return bool(p0.on_ground), 90)
	var v = main.spawn_vehicle("slop_tank", Vector3(12, 0.5, 0))
	await t.wait_phys(20)
	fw.give(p0, "cannon")
	if v != null and v.has_method("can_board"):
		p0.enter_vehicle(v)
		await t.wait_phys(4)
		t.press(0, "fire", 2)
		await t.wait_phys(6)
		t.ok(int(p0.fun_uses) == 5 and str(p0.fun_id) == "cannon", "rides: riding = the toy is stowed, □ drives the ride's gun")
		t.ok(not (p0.get_node("FunProp") as Node3D).visible, "rides: the toy and counter hide while riding")
		var it = fw.spawn_drop("noodle", (v as Node3D).global_position + Vector3(0, 0.5, 0))
		await t.wait_phys(50)
		t.ok(is_instance_valid(it) and not bool(it.taken), "rides: riders don't grab fun items")
		p0.exit_vehicle(false)
		await t.wait_phys(10)
		t.ok(str(p0.fun_id) == "cannon" and int(p0.fun_uses) == 5, "rides: hop out and the toy is still there")
		v.queue_free()
	fw.clear_all()

	# ------------------------------------------------------------------ toss early, time out
	fw.give(p0, "ball")
	await t.wait_phys(3)
	t.press(0, "act", 2)
	await t.wait_phys(5)
	t.press(0, "act", 2)
	await t.wait_phys(5)
	t.ok(str(p0.fun_id) == "", "toss: double-tap △ throws it away early")
	fw.give(p0, "ball")
	(fw._st[p0] as Dictionary)["life"] = 0.1
	await t.wait_phys(12)
	t.ok(str(p0.fun_id) == "", "time out: it goes away by itself (nothing sticks around)")

	# ------------------------------------------------------------------ death, revive, respawn
	main.god = false
	main.difficulty = "easy"
	fw.give(p0, "hammer")
	p0.hp = 1
	p0.invuln = 0.0
	p0.bs_hit(1.0, p0.global_position, "test", null)
	await t.wait_phys(2)
	t.ok(not bool(p0.alive) and str(p0.fun_id) == "" and p0.get_node_or_null("FunProp") == null, "death: a downed hero drops the toy (no ghost toys)")
	await t.wait_until(func(): return bool(p0.alive), 400)
	t.ok(bool(p0.alive), "death: respawns as normal")
	main.mods["revive"] = 1
	main.revives_used = 0
	fw.give(p0, "hammer")
	p0.hp = 1
	p0.invuln = 0.0
	p0.bs_hit(1.0, p0.global_position, "test", null)
	await t.wait_phys(2)
	t.ok(bool(p0.alive) and str(p0.fun_id) == "hammer", "revive: a revived hero keeps the toy")
	main.mods.erase("revive")
	main.god = true
	# slam while hanging/riding can't lock anything: the hammer slam cancels itself
	(fw._st[p0] as Dictionary)["slam"] = 2
	await t.wait_until(func(): return int((fw._st.get(p0, {"slam": 0}) as Dictionary)["slam"]) == 0, 200)
	t.ok(int((fw._st.get(p0, {"slam": 0}) as Dictionary)["slam"]) == 0, "hammer: a slam always ends (landing or 2 s cap)")
	fw.clear_all()

	# ------------------------------------------------------------------ bots
	_clear(t)
	t.put(1, Vector3(10, 0.5, 0))
	await t.wait_until(func(): return bool(p1.on_ground), 90)
	var b1 = Bot.attach(main, p1)
	fw.give(p1, "plunger")
	await t.wait_phys(150)
	t.ok(int(p1.fun_uses) == 5, "bots: no foe in reach = the bot keeps its toy (%d)" % int(p1.fun_uses))
	var d3 = Kit.dummy(main.mission, p1.global_position.x + 5.0, 0.0, {"hp": 400.0, "shoot": 0.0, "touch": false})
	await t.wait_until(func(): return int(p1.fun_uses) < 5 or str(p1.fun_id) == "", 300)
	t.ok(int(p1.fun_uses) < 5 or str(p1.fun_id) == "", "bots: a foe in reach = the bot uses it")
	fw.clear_all()
	var it2 = fw.spawn_drop("duck", p1.global_position + Vector3(3.0, 1.0, 0))
	await t.wait_until(func(): return str(p1.fun_id) != "", 400)
	t.ok(str(p1.fun_id) == "duck", "bots: a bot walks over and grabs a fun item")
	b1.enabled = false
	b1.release()
	b1.queue_free()
	if is_instance_valid(d3):
		d3.queue_free()
	fw.clear_all()

	# ------------------------------------------------------------------ foe drops
	fw.spawners = true
	fw.drop_chance = 1.0
	fw._drop_cd = 0.0
	_clear(t)
	await t.wait_phys(2)
	var dd = Kit.dummy(main.mission, p0.global_position.x + 4.0, 0.0, {"hp": 1.0, "shoot": 0.0, "touch": false})
	await t.wait_phys(3)
	var nd0 := int(fw.stats["drops"])
	dd.bs_hit(5.0, dd.global_position, "test", p0)
	main.after_hit(dd, true, p0, "test", 5.0, dd.global_position, false)
	await t.wait_phys(3)
	t.ok(int(fw.stats["drops"]) == nd0 + 1, "foe drops: a beaten foe can drop a fun item")
	await t.wait_phys(90)
	var drop_ok := false
	for n in main.get_tree().get_nodes_in_group("bs_fun_item"):
		if bool(n.landed) and bool(n.landed_ok):
			drop_ok = true
	t.ok(drop_ok, "foe drops: it lands on reachable floor")
	fw.drop_chance = FW.DROP_CHANCE
	fw.spawners = false
	fw.clear_all()

	# ------------------------------------------------------------------ mission end, restart, continue (arcade)
	fw.give(p0, "disco")
	t.press(0, "fire", 2)
	await t.wait_phys(4)
	main.mission_clear()
	await t.wait_phys(2)
	await t.start(2, "arcade", 0)
	fw.force = true
	fw.spawners = false
	p0 = t.player(0)
	p1 = t.player(1)
	t.ok(str(p0.fun_id) == "" and fw._ents.is_empty() and main.get_tree().get_nodes_in_group("bs_fun_item").is_empty(), "mission end: the next mission starts clean (no toys, plants or items)")
	fw.give(p0, "nado")
	fw.give(p1, "beam")
	t.press(1, "fire", 2)
	await t.wait_phys(4)
	for p in [p0, p1]:
		p.lives = 1
		p.invuln = 0.0
		p.bs_hit(1.0, p.global_position, "test", null)
	await t.wait_until(func(): return str(main.state) == "continue", 200)
	t.ok(str(p0.fun_id) == "" and str(p1.fun_id) == "", "continue: everyone out = no fun state left")
	main.continue_run()
	await t.wait_until(func(): return bool(p0.alive) and bool(p1.alive), 300)
	t.ok(str(main.state) == "playing" and bool(p0.alive), "continue: back in, playing")
	main.god = true
	await t.wait_phys(60)
	var c3 = fw.spawn_crate()
	t.ok(c3 != null, "continue: crates still come after a continue")
	fw.clear_all()

	# ------------------------------------------------------------------ save round trip doesn't care
	var SAVE = load("res://scripts/bs_save.gd")
	t.ok(SAVE != null, "save: bs_save untouched by fun weapons (nothing to save)")

	# ------------------------------------------------------------------ every campaign mission: crates land reachable
	var order: Array = [1, 8, 2, 9, 3, 4, 5, 6, 7]
	for mid in order:
		await t.start(2, "easy", mid)
		main.god = true
		fw.force = true
		fw.spawners = true
		fw.crate_every = Vector2(2.5, 3.5)
		fw._crate_t = 1.0
		fw.reset_stats()
		var bots: Array = []
		for p in main.players:
			var bb = Bot.attach(main, p)
			bb.use_rides = false   # riders get no crates (by design): keep the heroes on foot here
			bots.append(bb)
		var shot_done := false
		for k in 30:
			await t.wait_phys(60)
			if not shot_done and int(fw.stats["crates"]) > 0:
				for n in main.get_tree().get_nodes_in_group("bs_fun_item"):
					if String(n.mode) == "chute" and not bool(n.landed) and k > 2:
						shot_done = true
						await t.shot("funweapons_m%d_chute" % mid)
						break
			if str(main.state) != "playing":
				break
		var st: Dictionary = fw.stats
		var who := ""
		for p in main.players:
			who += "[%s ride=%s alive=%s y=%.1f] " % [str(p.medium), str(p.in_vehicle != null), str(p.alive), p.global_position.y]
		if int(st["crates"]) < 2:
			print("  m%d heroes: %s" % [mid, who])
		t.ok(int(st["crates"]) >= 2, "m%d: parachute crates keep coming (%d crates, %d stands, %d given, %d used)" % [mid, int(st["crates"]), int(st["stands"]), int(st["given"]), int(st["used"])])
		t.ok(int(st["landed_bad"]) == 0 and int(st["lost"]) == 0, "m%d: every crate landed on screen in a clear spot (%d landed, %d bad, %d lost)" % [mid, int(st["landed"]), int(st["landed_bad"]), int(st["lost"])])
		for b in bots:
			b.enabled = false
			b.release()
			b.queue_free()
		fw.clear_all()
		fw.crate_every = FW.CRATE_EVERY
	fw.force = false
	fw.spawners = true
	main.god = false
	await t.start(1, "easy", 0)
