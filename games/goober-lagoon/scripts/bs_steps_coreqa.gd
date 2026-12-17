extends RefCounted
## CORE QA fixes: hero shot colours, P-tag fan-out, rider tag rows, find-my-hero rings,
## arenas never fade their platforms.   Run: bs_test.tscn -- --steps=coreqa [--bsshot=<dir>]


static func run(t) -> void:
	var main = t.main
	await t.start(4, "easy", 0)
	var ps: Array = []
	for i in 4:
		ps.append(t.player(i))
	# ---- invuln blink: never fully invisible (40% / 100%)
	for i in 4:
		ps[i].invuln = 2.0
	var always := true
	var faded := false
	for f in 40:
		await t.wait_phys(1)
		for i in 4:
			if not ps[i].model.visible:
				always = false
			if bool(ps[i]._blink_faded):
				faded = true
	t.ok(always and faded, "blink: heroes fade to 40%% on the off beat, never vanish (visible %s, faded %s)" % [str(always), str(faded)])
	await t.wait_until(func(): return ps[0].invuln <= 0.0, 300)
	await t.wait_phys(2)
	var clear := true
	for g in ps[0].model.find_children("*", "GeometryInstance3D", true, false):
		if (g as GeometryInstance3D).transparency > 0.0:
			clear = false
	t.ok(clear, "blink: fully solid again after invuln")
	# ---- hero shots: the shooter's slot colour, never the enemy orange/pink family
	for i in 4:
		(ps[i] as Node3D).global_position = Vector3(8.0 + i * 2.5, 1.0 + i * 1.4, 0)
		ps[i].facing = 1
	await t.wait_phys(20)
	for i in 4:
		t.hold(i, "fire", true)
	await t.wait_phys(12)
	var mine := {}
	var bad := 0
	for d in main.bullets.b:
		if int(d["team"]) != 0:
			continue
		var sh = d["shooter"]
		if sh != null and is_instance_valid(sh) and sh.get("color") is Color:
			if (d["col"] as Color).is_equal_approx((sh.color as Color).lightened(0.25)):
				mine[int(sh.slot)] = true
			else:
				bad += 1
	for i in 4:
		t.hold(i, "fire", false)
	t.ok(mine.size() == 4 and bad == 0, "shots: every hero's shots wear their slot colour (%d heroes, %d off)" % [mine.size(), bad])
	await t.shot("coreqa_a_shots")
	var B = main.bullets
	main.bullets.spawn(Vector3(9, 2, 0), Vector3(20, 0, 0), "rocket", 0, ps[0])
	main.bullets.spawn(Vector3(9, 3, 0), Vector3(20, 0, 0), "flame", 0, ps[1])
	var last: Dictionary = main.bullets.b[main.bullets.b.size() - 1]
	t.ok((last["col"] as Color).is_equal_approx((ps[1].color as Color).lightened(0.25)), "shots: flame takes the slot colour too (not orange)")
	main.bullets.spawn(Vector3(9, 4, 0), Vector3(20, 0, 0), "pea", 0, null)
	last = main.bullets.b[main.bullets.b.size() - 1]
	t.ok((last["col"] as Color).is_equal_approx(B.HERO_NEUTRAL), "shots: a hero-side shot with no hero is the neutral pale cyan")
	main.bullets.spawn(Vector3(20, 4, 0), Vector3(-5, 0, 0), "enemy", 1, null)
	last = main.bullets.b[main.bullets.b.size() - 1]
	t.ok((last["col"] as Color).is_equal_approx(B.KINDS["enemy"]["col"]), "shots: enemy shots keep their orange")
	main.bullets.clear()

	# ---- P-tags fan out when heroes overlap
	for i in 4:
		(ps[i] as Node3D).global_position = Vector3(12.0 + i * 0.15, 0.5, 0)
		ps[i].velocity = Vector3.ZERO
		ps[i].invuln = 0.0
	await t.wait_phys(20)
	var xs: Array = []
	for i in 4:
		xs.append((ps[i].tag as Label3D).global_position.x)
	var spread := true
	for i in 3:
		if float(xs[i + 1]) - float(xs[i]) < 0.55:   # "P1" is ~0.58 m wide, laid out with a 0.16 m gap
			spread = false
	t.ok(spread and int(main.tags.fanned) == 4, "tags: 4 overlapping heroes fan their tags out in order (%s)" % str(xs))
	await t.shot("coreqa_b_tags")
	(ps[3] as Node3D).global_position = Vector3(24, 0.5, 0)
	await t.wait_phys(10)
	t.ok(absf((ps[3].tag as Label3D).global_position.x - 24.0) < 0.05, "tags: a hero on their own keeps the tag right overhead")

	# ---- find-my-hero rings
	var ring_ok := true
	for i in 4:
		var r: MeshInstance3D = ps[i].ring
		if r == null or not r.visible or absf(r.global_position.x - (ps[i] as Node3D).global_position.x) > 0.05:
			ring_ok = false
	t.ok(ring_ok, "rings: every hero has a slot-coloured ring under them")
	(ps[0] as Node3D).global_position = Vector3(6, 4.0, 0)
	await t.wait_phys(2)
	var r0: MeshInstance3D = ps[0].ring
	t.ok(r0.visible and r0.global_position.y < 1.0, "rings: in the air the ring stays on the ground (y %.2f)" % r0.global_position.y)

	# ---- rider tag row over a shared ride
	var v = main.spawn_vehicle("slop_tank", Vector3(16, 1.0, 0))
	await t.wait_phys(5)
	if v != null:
		for i in [0, 2]:
			(ps[i] as Node3D).global_position = Vector3(16, 1.0, 0)
			ps[i].enter_vehicle(v)
		await t.wait_phys(20)
		var n_in := 0
		for i in [0, 2]:
			if ps[i].in_vehicle == v:
				n_in += 1
		t.ok(n_in == 2 and int(main.tags.ride_tags) == 2, "rides: 2 riders, a row of 2 rider tags over the ride (%d in, %d tags)" % [n_in, int(main.tags.ride_tags)])
		t.ok(not ps[0].ring.visible, "rings: hidden while riding")
		await t.shot("coreqa_c_ridetags")
		for i in [0, 2]:
			if ps[i].in_vehicle != null:
				ps[i].exit_vehicle(false)
		await t.wait_phys(10)
		t.ok(int(main.tags.ride_tags) == 0, "rides: empty ride, no rider tags")
	# 4 heroes in 4 overlapping subs, then 4 in one Mega Mech, then 2 in a tank + 2 standing on it
	var subs: Array = []
	for i in 4:
		var sb = main.spawn_vehicle("bubble_sub", Vector3(30.0 + i * 0.6, 3.0, 0))
		subs.append(sb)
	await t.wait_phys(3)
	for i in 4:
		(ps[i] as Node3D).global_position = (subs[i] as Node3D).global_position
		ps[i].enter_vehicle(subs[i])
	await t.wait_phys(20)
	t.ok(int(main.tags.ride_tags) == 4 and _tags_clear(main), "tags: 4 heroes in 4 overlapping subs, 4 rider tags, none overlap (%s)" % _tag_xs(main))
	await t.shot("coreqa_c2_subs")
	# stacked: each sub 0.8 m above the last (the M2 "PP3 PP4" smear). RIDES' ride-to-ride
	# separation slides overlapping rides apart (and empty subs sink), so the subs are frozen
	# for this staged picture: the tags are what's under test here.
	for sb in subs:
		(sb as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for i in 4:
		(subs[i] as Node3D).global_position = Vector3(30.0 + i * 0.3, 3.0 + i * 0.8, 0)
	await t.wait_phys(3)
	t.ok(_tags_clear(main), "tags: 4 subs stacked 0.8 m apart, still no smear (%s)" % _tag_xs(main))
	# that high, with a bark up: the row goes under the subs, clear of the HUD band
	main.hud.barks.clear()   # show it now (say() queues behind whatever bark is up)
	main.hud.bark = {"text": "Glub glub! Testing the radio over a stack of subs.", "who": "HQ", "t": 0.0}
	await t.wait_phys(2)
	var band0: float = main.tags._band_y()
	var sbs = subs[0].get("box_size")
	var sh_: float = float((sbs as Vector2).y) if sbs is Vector2 else 2.0
	var bx: float = (main.screen_rect() as Rect2).get_center().x   # the bark box is top centre
	for i in 4:   # the top sub pokes 0.4 m into the HUD band, right under the bark box
		(subs[i] as Node3D).global_position = Vector3(bx - 0.45 + i * 0.3, band0 + 0.4 - sh_ - float(3 - i) * 0.8, 0)
	await t.wait_phys(3)
	var band: float = main.tags._band_y()
	var clear_band := true
	for l in _all_tags(main):
		if (l as Label3D).global_position.y + 0.5 > band + 0.01:
			clear_band = false
	var low_sub: float = (subs[0] as Node3D).global_position.y
	var over_feet := true
	for l in _all_tags(main):
		if (l as Label3D).global_position.y < low_sub:
			over_feet = false
	t.ok(clear_band and int(main.tags.flipped) == 0 and over_feet, "tags: high up, the rider row clamps just under the HUD band, never under the rides (band y %.1f, %s)" % [band, _tag_xs(main)])
	t.ok(str((main.tags.get_child(0) as Label3D).text).begins_with("P"), "tags: clamped rider tags still point down at their ride")
	var blocked: bool = main.hud.bark_blocked()
	t.ok(blocked, "bark: the radio box fades over the ride bodies / tags under it (bark up %s, screen %s, top sub %s)" % [str(not main.hud.bark.is_empty()), str(main.screen_rect()), str((subs[3] as Node3D).global_position)])
	await t.wait_phys(30)
	await t.shot("coreqa_c2b_stacked")
	main.hud.bark = {}
	for i in 4:
		(subs[i] as Node3D).global_position = Vector3(30.0 + i * 0.6, 3.0, 0)
	await t.wait_phys(3)
	for sb in subs:
		(sb as Node).process_mode = Node.PROCESS_MODE_INHERIT
	t.ok(int(main.tags.flipped) == 0 and str((main.tags.get_child(0) as Label3D).text).begins_with("P"), "tags: back down low, the row is over the subs again")
	for i in 4:
		ps[i].exit_vehicle(false)
	await t.wait_phys(5)
	for sb in subs:
		if is_instance_valid(sb):
			sb.queue_free()
	var mech = main.spawn_vehicle("mega_mech", Vector3(40, 1.0, 0))
	await t.wait_phys(3)
	if mech != null:
		for i in 4:
			(ps[i] as Node3D).global_position = (mech as Node3D).global_position
			ps[i].enter_vehicle(mech)
		await t.wait_phys(20)
		t.ok(int(main.tags.ride_tags) == 4 and _tags_clear(main), "tags: 4 in one Mega Mech, a clear row of 4 (%s)" % _tag_xs(main))
		var mfeet: float = (mech as Node3D).global_position.y
		var mb = mech.get("box_size")
		var mtop: float = mfeet + (float((mb as Vector2).y) if mb is Vector2 else 3.0)
		var mband: float = main.tags._band_y()
		var mrow_ok := true
		for l in _all_tags(main):
			var ly: float = (l as Label3D).global_position.y
			if ly < mfeet + 1.0 or ly + 0.5 > mband + 0.01 or (ly < mtop and mtop + 1.2 < mband):
				mrow_ok = false
		t.ok(mrow_ok, "tags: the Mega Mech's rider row sits over the mech (or just under the HUD band), never at its feet (feet %.1f, top %.1f, band %.1f, %s)" % [mfeet, mtop, mband, _tag_xs(main)])
		await t.shot("coreqa_c3_mech")
		for i in 4:
			if ps[i].in_vehicle != null:
				ps[i].exit_vehicle(false)
		await t.wait_phys(5)
		mech.queue_free()
	# a long 4-seat ride (Old Mouthy): each rider's tag sits over that rider's own seat
	var worm = main.spawn_vehicle("old_mouthy", Vector3(40, 1.0, 0)) if ResourceLoader.exists("res://scripts/bs_veh_old_mouthy.gd") else null
	await t.wait_phys(3)
	if worm != null:
		for i in 4:
			(ps[i] as Node3D).global_position = (worm as Node3D).global_position
			ps[i].enter_vehicle(worm)
		await t.wait_phys(20)
		var over_seat := 0
		var info: Array = []
		for i in 4:
			var si := int(worm.seat_of(ps[i]))
			if si < 0:
				continue
			var sx: float = (worm.seat_world(si) as Vector3).x
			for c in main.tags.get_children():
				if c is Label3D and (c as Label3D).visible and str((c as Label3D).text).begins_with("P%d" % (i + 1)):
					info.append("P%d tag %.1f seat %.1f" % [i + 1, (c as Label3D).global_position.x, sx])
					if absf((c as Label3D).global_position.x - sx) < 0.35:
						over_seat += 1
		t.ok(int(main.tags.ride_tags) == 4 and over_seat == 4, "tags: on Old Mouthy each rider's tag sits over its own seat (%s)" % ", ".join(info))
		await t.shot("coreqa_c3_mouthy")
		for i in 4:
			if ps[i].in_vehicle != null:
				ps[i].exit_vehicle(false)
		await t.wait_phys(5)
		worm.queue_free()
	var tank2 = main.spawn_vehicle("slop_tank", Vector3(50, 1.0, 0))
	await t.wait_phys(3)
	for i in 2:
		(ps[i] as Node3D).global_position = (tank2 as Node3D).global_position
		ps[i].enter_vehicle(tank2)
	await t.wait_phys(5)
	var tb = tank2.get("box_size")
	var roof: float = (tank2 as Node3D).global_position.y + (float((tb as Vector2).y) if tb is Vector2 else 2.0)
	for i in [2, 3]:
		(ps[i] as Node3D).global_position = Vector3(50.0 + (i - 2.5) * 0.5, roof - 1.6, 0)
		ps[i].velocity = Vector3.ZERO
	await t.wait_phys(2)
	t.ok(_tags_clear(main), "tags: 2 in a tank + 2 heroes beside its roof, none overlap (%s)" % _tag_xs(main))
	await t.shot("coreqa_c4_tank")
	for i in 2:
		if ps[i].in_vehicle != null:
			ps[i].exit_vehicle(false)
	await t.wait_phys(5)
	# score pops (QA3 C1): the whole rise stays in the HUD-safe band, off the panels and edges
	var hud = main.hud
	var hvs: Vector2 = hud.root.size
	var pops_ok := true
	var pop_bad := ""
	for p0 in [Vector2(4, 4), Vector2(hvs.x - 4, 30), Vector2(hvs.x * 0.5, hvs.y - 2), Vector2(120, 90), Vector2(hvs.x - 200, 100)]:
		var sp: Vector2 = hud.pop_spot(p0, "+250", hvs)
		var box := Rect2(sp.x - 50, sp.y - 70.0 - 30.0, 100, 100)   # the text over its whole rise
		var hit := box.position.x < 40.0 or box.end.x > hvs.x - 40.0 or box.position.y < float(hud.top_band(hvs)) or sp.y > hvs.y - 30.0
		for sl in 4:
			if box.intersects(hud.panel_rect(sl, hvs)):
				hit = true
		if hit:
			pops_ok = false
			pop_bad += "%s->%s " % [str(p0), str(sp)]
	t.ok(pops_ok, "pops: score pops start inside the HUD-safe band, clear of panels and edges (%s)" % pop_bad)
	hud.pop_score(Vector2(hvs.x - 6, 20), 250, Color("9ad7f5"))
	hud.pop_score(Vector2(6, hvs.y * 0.5), 150, Color("fff3a0"))
	await t.wait_phys(8)
	await t.shot("coreqa_f_pops")
	# heroes alone (no ride) high under the HUD band: their row flips under their feet
	var band_h: float = main.tags._band_y()
	var cx: float = (main.screen_rect() as Rect2).get_center().x
	for i in 4:
		(ps[i] as Node3D).global_position = Vector3(cx - 1.5 + i * 1.0, band_h - 2.3, 0)
		ps[i].velocity = Vector3.ZERO
	await t.wait_phys(2)   # (bs_tags lays out in _process, after this physics frame)
	var all_up := true
	for i in 4:
		var tl: Label3D = ps[i].tag
		if not str(tl.text).begins_with("▲") or tl.global_position.y > (ps[i] as Node3D).global_position.y:
			all_up = false
	t.ok(int(main.tags.flipped) == 4 and all_up and _tags_clear(main), "tags: heroes up under the HUD band flip their tags under their feet, pointing up (%s)" % _tag_xs(main))
	# solo: no tag, but the ring
	await t.start(1, "easy", 0)
	await t.wait_phys(20)
	var s1 = t.player(0)
	t.ok(not s1.tag.visible and s1.ring.visible, "solo: no P-tag, the ring still shows")
	await t.shot("coreqa_d_solo")

	# ---- QA4 X2: the GO arrow points the way on (up on climbs, down M2's Drop, else right)
	var hd = main.hud
	var gcam = main.cam
	await t.wait_phys(2)
	t.ok(hd.go_dir == Vector2.RIGHT, "go: on a normal stretch the GO arrow points right (%s)" % str(hd.go_dir))
	gcam.set_mode("y_up")
	await t.wait_phys(2)
	t.ok(hd.go_dir == Vector2.UP and hd.go_way(gcam.cx) == Vector2.UP, "go: on a climb (camera y_up) it points up (%s)" % str(hd.go_dir))
	hd.go_t = 5.0
	gcam.cy += 1.5   # the view climbs: that's progress
	await t.wait_phys(1)
	t.ok(float(hd.go_t) < 1.0, "go: climbing counts as progress on a climb (go_t %.2f)" % float(hd.go_t))
	await t.wait_phys(240)   # (the mission card clears)
	hd.go_arrow()
	await t.wait_phys(6)
	await t.shot("coreqa_g_go_up")
	gcam.set_mode("auto_y", 0.0)
	await t.wait_phys(1)
	t.ok(hd.go_way(gcam.cx) == Vector2.UP, "go: auto_y climbs point up too")
	gcam.set_mode("x")
	await t.wait_phys(2)
	t.ok(hd.go_dir == Vector2.RIGHT, "go: back to right when the climb ends (%s)" % str(hd.go_dir))
	await t.start(1, "easy", 2)   # M2 (bs_m2.gd): the Drop
	await t.wait_phys(10)
	var gd = main.mission.get("go_dirs")
	t.ok(gd is Array and main.hud.go_way(520.0) == Vector2.DOWN and main.hud.go_way(100.0) == Vector2.RIGHT, "go: M2's Drop points down, the rest of M2 right (%s)" % str(gd))
	var keep: Array = (gd as Array).duplicate() if gd is Array else []
	main.mission.set("go_dirs", [[-100.0, 100.0, "down"]])   # (staged picture: the drawn down arrow at the start)
	await t.wait_phys(2)
	t.ok(main.hud.go_dir == Vector2.DOWN, "go: a down stretch turns the arrow down (%s)" % str(main.hud.go_dir))
	await t.wait_phys(240)
	main.hud.go_arrow()
	await t.wait_phys(6)
	await t.shot("coreqa_g_go_down")
	main.mission.set("go_dirs", keep)

	# ---- arenas: nothing fades in the one-screen arenas
	if ResourceLoader.exists("res://scripts/bs_brawl.gd"):
		var party: Array = []
		for i in 2:
			party.append({"slot": i, "device": 100 + i, "hero": "", "color": main.SLOT_COLORS[i]})
		var b = load("res://scripts/bs_brawl.gd").start(main, party, 2)
		await t.wait_until(func(): return b.state == "play", 1200)
		var tagged := 0
		for n in main.get_tree().get_nodes_in_group("bs_cam_fade"):
			if main.mission.is_ancestor_of(n):
				tagged += 1
		(main.players[0] as Node3D).global_position = Vector3(5, 0.3, 0)   # under the left seesaw
		await t.wait_phys(60)
		t.ok(tagged == 0 and int(main.cam.faded_count) == 0, "arena: MOON BOUNCE's seesaws stay solid (%d tagged, %d faded)" % [tagged, int(main.cam.faded_count)])
		await t.shot("coreqa_e_moon")
		b._shutdown()
		await t.wait_phys(2)


static func _all_tags(main) -> Array:
	var out: Array = []
	for p in main.players:
		var tg = p.get("tag")
		if tg is Label3D and (tg as Label3D).is_visible_in_tree():
			out.append(tg)
	for c in main.tags.get_children():
		if c is Label3D and (c as Label3D).visible:
			out.append(c)
	return out


static func _tags_clear(main) -> bool:
	var tg: Array = _all_tags(main)
	for i in tg.size():
		for j in range(i + 1, tg.size()):
			var a: Vector3 = (tg[i] as Label3D).global_position
			var b: Vector3 = (tg[j] as Label3D).global_position
			var wab: float = (float(main.tags._w(tg[i])) + float(main.tags._w(tg[j]))) * 0.5
			if absf(a.x - b.x) < wab - 0.02 and absf(a.y - b.y) < 0.9:   # a 2-line tag is ~0.9 m tall
				return false
	return true


static func _tag_xs(main) -> String:
	var s := ""
	for l in _all_tags(main):
		s += "%s@(%.1f,%.1f) " % [str((l as Label3D).text).left(2), (l as Label3D).global_position.x, (l as Label3D).global_position.y]
	return s
