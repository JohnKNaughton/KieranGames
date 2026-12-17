extends RefCounted
## GROTTO tests (`-- --steps=grotto`). Uses a TEST save file (never the player's).
##   - every friend builds with every entrance (room, npc, plats, cover)
##   - a hero walks in: the cover fades; △ talks, the lines run, the gift comes ONCE per run
##     (friend_met fires once, one pickup, the save gains the friend; talking again = `again` line)
##   - the save survives a reload (cache dropped, read back from disk) and a new run re-gifts
##   - a cracked wall blocks the way, real Pea Shooter shots break it, then the way is open
##   - META hooks: Grotto.total(), Grotto.listen(cb)
## Shots (--bsshot): grotto_outside, grotto_talk, grotto_gift.

# one test save per process: parallel bs_test runs (snapshots share user://) never write the same file
static var TEST_SAVE := "user://bioslop_friends_TEST_%d.json" % OS.get_process_id()


static func run(t) -> void:
	var G = load("res://scripts/bs_grotto.gd")
	var old_path: String = G.save_path
	G.save_path = TEST_SAVE
	G.reset_save()
	t.ok(G.found_count() == 0 and G.total() == 20 and G.ids().size() == 20 and G.TOTAL == 20, "grotto: test save empty, 20 friends in the catalog")
	var per_m := {}
	for id in G.ids():
		var fr: Dictionary = G.FRIENDS[id]
		per_m[int(fr["mission"])] = int(per_m.get(int(fr["mission"]), 0)) + 1
		t.ok((fr["lines"] as Array).size() >= 2 and (fr["lines"] as Array).size() <= 4 and str(fr["again"]) != "", "grotto: %s has 2-4 lines + an again line" % id)
		t.ok(not G.plan_for(id).is_empty(), "grotto: %s has a PLAN spot" % id)
	var ok_m := true
	for i in range(1, 8):
		var hi := 4 if i == 7 else 3   # M7 (the true finale) has 3 + one extra-special secret
		if int(per_m.get(i, 0)) < 2 or int(per_m.get(i, 0)) > hi:
			ok_m = false
	t.ok(ok_m, "grotto: 2-3 friends per mission (M7: 4) %s" % str(per_m))
	t.ok(G.mission_friends(8) == ["dusty"] and str(G.FRIENDS["dusty"]["gift"]) == "heavy" and G.VOICES.has("dusty"), "grotto: D1 (id 8) has the Dune Buddy, Dusty, who gives the heavy blaster")

	await t.start(1, "easy", 0)
	var main: Node = t.main
	var m: Node3D = main.mission
	# ---------------------------------------------------------- every friend builds
	var ents := ["crack_wall", "curtain", "high_ledge", "shaft"]
	var k := 0
	for id in G.ids():
		var ent: String = ents[k % 4]
		var g: Node3D = G.place(m, id, 3000.0 + k * 40.0, 0.0, ent)
		var good: bool = g != null and g.npc != null and g.room.size.x > 6.0 and g.veil != null
		if ent == "crack_wall":
			good = good and g.crack != null
		if ent == "high_ledge" or ent == "shaft":
			good = good and g.plats.size() >= 3
		t.ok(good, "grotto: %s builds (%s)" % [id, ent])
		k += 1
	await t.wait_phys(3)
	for g in main.get_tree().get_nodes_in_group("bs_grotto"):
		g.queue_free()
	await t.wait_phys(2)

	# ---------------------------------------------------------- talk + gift once
	var met := [0]
	var heard := []
	var cb := func(fid, is_new): heard.append([fid, is_new])
	G.listen(cb)
	var p: Node3D = t.player(0)
	var gx := p.global_position.x + 8.0
	var gy: float = m.ground_y(gx)
	var g: Node3D = G.place(m, "purl", gx, gy, "curtain")
	g.friend_met.connect(func(_a, _b): met[0] += 1)
	await t.wait_phys(2)
	await t.shot("grotto_outside")
	t.ok(g.revealed < 0.05, "grotto: the cover hides the room while nobody is inside")
	var np: Vector3 = g.npc.global_position
	t.put(0, Vector3(np.x - 1.4, g.room.position.y + 0.05, 0))
	var rv: bool = await t.wait_until(func(): return g.revealed > 0.95, 120)
	t.ok(rv, "grotto: walking in fades the cover away")
	t.ok(g.cue.visible, "grotto: '△ TALK' shows next to the friend")
	t.press(0, "act", 2)
	var talking: bool = await t.wait_until(func(): return g.state == "talk", 30)
	t.ok(talking and g.bubble.visible, "grotto: △ starts the dialog (bubble shows)")
	await t.wait_phys(30)
	await t.shot("grotto_talk")
	var n := 0
	while g.state == "talk" and n < 12:
		t.press(0, "act", 2)
		await t.wait_phys(25)
		n += 1
	t.ok(g.state == "done", "grotto: the lines finish (skipped with △)")
	await t.wait_phys(20)
	await t.shot("grotto_gift")
	t.ok(met[0] == 1, "grotto: friend_met fired once (%d)" % met[0])
	t.ok(heard.size() == 1 and heard[0][0] == "purl" and heard[0][1] == true, "grotto: META listener heard the new friend %s" % str(heard))
	t.ok(G.is_found("purl") and G.found_count() == 1, "grotto: the save counts the friend (%d)" % G.found_count())
	t.ok(g.gifts == 1, "grotto: one gift pickup (%d)" % g.gifts)
	# talk again: the `again` line, no second gift
	await t.wait_phys(10)
	t.put(0, Vector3(np.x - 1.4, g.room.position.y + 0.05, 0))
	await t.wait_phys(5)
	t.press(0, "act", 2)
	await t.wait_until(func(): return g.state == "talk", 30)
	t.ok(g.lines.size() == 1 and str(g.lines[0]) == str(G.FRIENDS["purl"]["again"]), "grotto: talking again gives the 'again' line")
	n = 0
	while g.state == "talk" and n < 6:
		t.press(0, "act", 2)
		await t.wait_phys(25)
		n += 1
	await t.wait_phys(5)
	t.ok(met[0] == 1 and g.gifts == 1, "grotto: no second gift this run")
	G.unlisten(cb)

	# ---------------------------------------------------------- save survives a reload
	G.reload_save()
	t.ok(G.is_found("purl") and G.found_count() == 1, "grotto: the save survives a reload from disk")
	var f := FileAccess.open(TEST_SAVE, FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text()) if f != null else null
	if f != null:
		f.close()   # an open read handle blocks the next save's rename on Windows
	t.ok(j is Dictionary and (j["found"] as Dictionary).has("purl") and not FileAccess.file_exists(TEST_SAVE + ".tmp"), "grotto: the file is valid JSON, no temp left over")
	t.ok(G.summary(1).begins_with("FRIENDS FOUND 1/20"), "grotto: summary '%s'" % G.summary(1))
	await _kill_states(t, G, TEST_SAVE, func(): return G.is_found("purl") and G.found_count() == 1, "grotto save")

	# ---------------------------------------------------------- new run re-gifts (once per RUN)
	await t.start(1, "easy", 0)
	main = t.main
	m = main.mission
	p = t.player(0)
	gx = p.global_position.x + 8.0
	gy = m.ground_y(gx)
	var g2: Node3D = G.place(m, "purl", gx, gy, "crack_wall")
	t.ok(not g2.given_this_run(), "grotto: a new run can gift again")

	# ---------------------------------------------------------- cracked wall
	var cw: Node3D = g2.crack
	var r: Rect2 = cw.rect
	var ray := PhysicsRayQueryParameters3D.new()
	ray.from = Vector3(r.position.x - 1.0, r.position.y + 1.0, 0)
	ray.to = Vector3(r.end.x + 1.0, r.position.y + 1.0, 0)
	ray.collision_mask = 1
	var hit: Dictionary = m.get_world_3d().direct_space_state.intersect_ray(ray)
	t.ok(cw.alive and not hit.is_empty(), "grotto: the cracked wall blocks the doorway")
	t.put(0, Vector3(r.position.x - 1.0, r.position.y + 0.05, 0))
	await t.wait_phys(4)
	t.hold(0, "right", true)
	await t.wait_phys(3)
	t.hold(0, "right", false)
	t.hold(0, "fire", true)
	var broke: bool = await t.wait_until(func(): return not cw.alive, 240)
	t.hold(0, "fire", false)
	t.ok(broke, "grotto: Pea Shooter shots break the cracked wall")
	await t.wait_phys(3)
	hit = m.get_world_3d().direct_space_state.intersect_ray(ray)
	var open: bool = hit.is_empty() or float((hit["position"] as Vector3).x) > r.end.x + 0.5
	t.ok(open, "grotto: the way in is open after the wall breaks")
	t.hold(0, "right", true)
	var inside: bool = await t.wait_until(func(): return g2.revealed > 0.9, 180)
	t.hold(0, "right", false)
	t.ok(inside, "grotto: the hero walks in through the broken wall")

	# ---------------------------------------------------------- the climbs are doable (real physics)
	gx = p.global_position.x + 40.0
	gy = m.ground_y(gx)
	var gs: Node3D = G.place(m, "pip", gx, gy, "shaft")
	await t.wait_phys(2)
	var sx: float = gs.room.position.x + 1.0
	t.put(0, Vector3(sx, gy + 0.05, 0))
	main.cam.reset(Vector3(sx, gy, 0))
	await t.wait_phys(10)
	for i in 4:
		t.hold(0, "jump", true)
		await t.wait_phys(22)
		t.hold(0, "jump", false)
		await t.wait_until(func(): return bool(t.player(0).on_ground), 120)
		await t.wait_phys(4)
	t.ok(t.player(0).global_position.y > gs.room.position.y - 0.2, "grotto: the shaft climbs into the room (y %.1f, floor %.1f)" % [t.player(0).global_position.y, gs.room.position.y])
	var gh: Node3D = G.place(m, "lunelle", gx + 40.0, m.ground_y(gx + 40.0), "high_ledge")
	await t.wait_phys(2)
	var p3: Node3D = gh.plats[2]
	var top: Vector3 = p3.plat_top()
	t.put(0, Vector3(top.x + 0.3, top.z + 0.05, 0))
	main.cam.reset(Vector3(top.x, top.z, 0))
	await t.wait_phys(10)
	t.hold(0, "right", true)
	t.hold(0, "jump", true)
	await t.wait_phys(22)
	t.hold(0, "jump", false)
	await t.wait_phys(50)
	t.hold(0, "right", false)
	t.ok(t.player(0).global_position.y > gh.room.position.y - 0.2, "grotto: the last ledge jump reaches the porch (y %.1f, floor %.1f)" % [t.player(0).global_position.y, gh.room.position.y])
	# the TOUGH ledge (M7's secret): every hop, moving trays included, is a plain jump
	var tx0: float = gx + 90.0
	var gt: Node3D = G.place(m, "nana", tx0, m.ground_y(tx0), "high_ledge", {"tough": true})
	await t.wait_phys(2)
	var hops_ok := true
	var hop_log := []
	for i in gt.plats.size():
		var a: Vector3 = (gt.plats[i] as Node3D).plat_top()
		t.put(0, Vector3((a.x + a.y) * 0.5, a.z + 0.05, 0))
		main.cam.reset(Vector3(a.x, a.z, 0))
		await t.wait_phys(8)
		var want_y: float = gt.room.position.y
		# a moving tray: wait for its friendliest moment (close + low), like a player would
		if i + 1 < gt.plats.size() and (gt.plats[i + 1] as Node3D).has_meta("bs_mover"):
			var nx: Node3D = gt.plats[i + 1]
			var best := 999.0
			for _w in 170:
				best = minf(best, _hop_score(nx, t.player(0)))
				await t.wait_phys(1)
			for _w2 in 200:
				if _hop_score(nx, t.player(0)) <= best + 0.08:
					break
				await t.wait_phys(1)
		t.hold(0, "jump", true)
		var landed := false
		for fr in 120:
			var tgt_x: float = gt.room.position.x - 1.0
			if i + 1 < gt.plats.size():
				var b: Vector3 = (gt.plats[i + 1] as Node3D).plat_top()
				tgt_x = (b.x + b.y) * 0.5
				want_y = b.z
			# steer: keep running right until the air drift alone will carry us to the middle
			var px: float = t.player(0).global_position.x
			var vx: float = (t.player(0) as CharacterBody3D).velocity.x
			t.hold(0, "right", px + vx * absf(vx) / 90.0 < tgt_x)
			if fr == 26:
				t.hold(0, "jump", false)
			await t.wait_phys(1)
			if fr > 8 and bool(t.player(0).on_ground):
				landed = true
				break
		t.hold(0, "right", false)
		t.hold(0, "jump", false)
		var y_now: float = t.player(0).global_position.y
		hop_log.append("%d:%.1f/%.1f" % [i, y_now, want_y])
		if not landed or y_now < want_y - 0.3:
			hops_ok = false
	t.ok(hops_ok, "grotto: the tough ledge route is all plain hops %s" % str(hop_log))
	gt.queue_free()

	# ---------------------------------------------------------- every real grotto: in AND back out
	for idx in [1, 2, 3, 4, 5, 6, 7]:
		await t.start(1, "easy", idx)
		main = t.main
		m = main.mission
		main.god = true
		m.started = false
		var gl: Array = main.get_tree().get_nodes_in_group("bs_grotto")
		t.ok(gl.size() >= 2, "grotto: M%d has %d grottos in the real mission" % [idx, gl.size()])
		# CORE's occluder fade: outside bits tagged, the room itself never
		var tag_ok := true
		var tag_bad := []
		for gg in gl:
			for ch in (gg as Node).get_children():
				var tagged: bool = (ch as Node).is_in_group("bs_cam_fade")
				if str(ch.name) == "Static" and tagged:
					tag_ok = false
					tag_bad.append("%s room tagged" % gg.id)
				if ch.get("visual_only") != null and not tagged:
					tag_ok = false   # a Curtain that isn't tagged
					tag_bad.append("%s curtain untagged" % gg.id)
			var pls: Array = gg.plats
			for k2 in pls.size():
				var want: bool = not (gg.entrance == "shaft" and k2 == pls.size() - 1)
				if (pls[k2] as Node).is_in_group("bs_cam_fade") != want:
					tag_ok = false
					tag_bad.append("%s plat %d" % [gg.id, k2])
		t.ok(tag_ok, "grotto: M%d approach ledges + curtains fade-tagged, rooms untagged %s" % [idx, str(tag_bad)])
		for gg in gl:
			await _in_and_out(t, main, gg, idx)

	# ---------------------------------------------------------- D1: the Dune Buddy's hideout
	await _dune_buddy(t)

	# ---------------------------------------------------------- QA4 X3: the visit grace
	await _visit_grace(t)
	# ---------------------------------------------------------- QA4 X3: M7 arcade, P2 out, cloche hatch
	await _cloche_solo_exit(t)

	# clean up: the test save goes, the real path comes back
	G.erase_save()
	G.save_path = old_path
	G.reload_save()


static func _hop_score(nx: Node3D, p: Node3D) -> float:
	var c: Vector3 = nx.plat_top()
	return absf((c.x + c.y) * 0.5 - p.global_position.x) + 2.0 * maxf(0.0, c.z - p.global_position.y)


static func _drop_to(t, main: Node, at: Vector3) -> void:
	main.cam.reset(at)
	t.put(0, at)
	await t.wait_phys(8)


static func _in_and_out(t, main: Node, g: Node3D, idx: int) -> void:
	var r: Rect2 = g.room
	var tag := "M%d %s (%s)" % [idx, g.id, g.entrance]
	var floor_y := r.position.y
	# 1. the trapdoor: walk right into the back wall and you drop out
	await _drop_to(t, main, Vector3(r.get_center().x, floor_y + 0.05, 0))
	var focus_ok: bool = g.focus_id >= 0 or not main.cam.has_method("add_focus")
	t.hold(0, "right", true)
	var out1: bool = await t.wait_until(func(): return t.player(0).global_position.y < floor_y - 1.0, 300)
	t.hold(0, "right", false)
	t.ok(out1, "grotto: %s walking right drops you out through the trapdoor" % tag)
	t.ok(focus_ok, "grotto: %s the camera focuses the room while inside" % tag)
	await t.wait_phys(30)
	# 2. the way you came in
	if g.entrance == "shaft":
		await _drop_to(t, main, Vector3(r.position.x + 1.0, floor_y + 0.05, 0))
		var n := 0
		while t.player(0).global_position.y > g.base_y + 1.0 and n < 8:
			t.hold(0, "down", true)
			await t.wait_phys(2)
			t.press(0, "jump", 3)
			await t.wait_phys(6)
			t.hold(0, "down", false)
			await t.wait_phys(45)
			n += 1
		t.ok(t.player(0).global_position.y < g.base_y + 1.0, "grotto: %s down+jump drops back down the shaft" % tag)
	else:
		if g.crack != null and is_instance_valid(g.crack) and g.crack.alive:
			g.crack._break(null)
			await t.wait_phys(2)
		await _drop_to(t, main, Vector3(r.position.x + 1.2, floor_y + 0.05, 0))
		t.hold(0, "left", true)
		var out2: bool = await t.wait_until(func(): return t.player(0).global_position.y < floor_y - 1.0, 360)
		t.hold(0, "left", false)
		t.ok(out2, "grotto: %s walking left out the door gets you down" % tag)
	await t.wait_phys(20)
	t.ok(g.focus_id < 0 or not main.cam.has_method("add_focus"), "grotto: %s camera focus released after leaving" % tag)


static func _grotto_by_id(main: Node, gid: String) -> Node3D:
	for gg in main.get_tree().get_nodes_in_group("bs_grotto"):
		if str(gg.id) == gid:
			return gg
	return null


## QA4 X3: a visitor holds the shared camera for the waiting squad only for the grace (longer
## mid-chat), then the slingshot brings them back; the friend's gift is still reachable.
static func _visit_grace(t) -> void:
	await t.start(2, "easy", 7)
	var main: Node = t.main
	var m: Node3D = main.mission
	main.god = true
	m.started = false
	var g: Node3D = _grotto_by_id(main, "cloche")
	var r: Rect2 = g.room
	# 1. P1 visits, P2 runs on: P1 stays put for the grace, then gets flung to P2
	main.cam.reset(Vector3(r.get_center().x, r.position.y, 0))
	t.put(0, Vector3(r.position.x + 3.0, r.position.y + 0.05, 0))
	t.put(1, Vector3(r.end.x + 3.0, m.ground_y(r.end.x + 3.0) + 0.1, 0))
	await t.wait_phys(10)
	t.hold(1, "right", true)
	await t.wait_phys(int(60 * (g.GRACE - 2.0)))
	var p0: Node3D = t.player(0)
	var held: bool = int(p0.get("slings")) == 0 and r.grow(0.8).has_point(Vector2(p0.global_position.x, p0.global_position.y + 0.8))
	var cam_moved: bool = float(main.cam.cx) > r.end.x + 4.0 or t.player(1).global_position.x > r.end.x + 14.0
	t.ok(held, "grotto grace: the visitor gets %.0f s with the friend while P2 runs on" % (g.GRACE - 2.0))
	t.ok(cam_moved, "grotto grace: the squad isn't frozen meanwhile (cam x %.1f, P2 x %.1f)" % [float(main.cam.cx), t.player(1).global_position.x])
	var flung: bool = await t.wait_until(func(): return int(t.player(0).get("slings")) > 0, 60 * 6)
	t.ok(flung and g.focus_id < 0, "grotto grace: then the camera lets go and the slingshot brings the visitor back")
	t.hold(1, "right", false)
	# 2. mid-chat at the end of the grace: the hold lasts until the chat (and the gift) are done
	await t.start(2, "easy", 7)
	main = t.main
	m = main.mission
	main.god = true
	m.started = false
	g = _grotto_by_id(main, "cloche")
	r = g.room
	main.cam.reset(Vector3(r.get_center().x, r.position.y, 0))
	t.put(0, Vector3(g.npc.global_position.x - 1.2, r.position.y + 0.05, 0))
	t.put(1, Vector3(r.end.x + 3.0, m.ground_y(r.end.x + 3.0) + 0.1, 0))
	await t.wait_phys(10)
	t.hold(1, "right", true)
	await t.wait_phys(int(60 * (g.GRACE - 1.0)))
	g.start_talk(t.player(0))
	await t.wait_phys(int(60 * 3.0))
	t.ok(int(t.player(0).get("slings")) == 0 and str(g.state) == "talk", "grotto grace: a chat past the grace isn't cut off (visit %.1f s)" % float(g.visit_t))
	var done: bool = await t.wait_until(func(): return str(g.state) != "talk", 60 * 25)
	t.ok(done and g.gifts >= 1, "grotto grace: the chat finishes and the gift comes")
	var flung2: bool = await t.wait_until(func(): return int(t.player(0).get("slings")) > 0, 60 * 6)
	t.ok(flung2, "grotto grace: after the chat the visitor is flung back to the squad")
	t.hold(1, "right", false)
	# 3. solo: no clock at all
	await t.start(1, "easy", 7)
	main = t.main
	m = main.mission
	main.god = true
	m.started = false
	g = _grotto_by_id(main, "cloche")
	r = g.room
	main.cam.reset(Vector3(r.get_center().x, r.position.y, 0))
	t.put(0, Vector3(r.position.x + 3.0, r.position.y + 0.05, 0))
	await t.wait_phys(int(60 * (g.GRACE + 3.0)))
	t.ok(g.focus_id >= 0 and r.grow(0.8).has_point(Vector2(t.player(0).global_position.x, t.player(0).global_position.y + 0.8)), "grotto grace: solo, the visit has no clock")


## QA4 X3: M7 ARCADE, P2 is OUT, the camera sits at x240: P1 can still leave the cloche room
## through its trapdoor (no loop, no rescue pop).
static func _cloche_solo_exit(t) -> void:
	await t.start(2, "arcade", 7)
	var main: Node = t.main
	var m: Node3D = main.mission
	m.started = false
	var g: Node3D = _grotto_by_id(main, "cloche")
	var r: Rect2 = g.room
	var p1: Node3D = t.player(1)
	p1.set("lives", 1)
	p1.call("_down")
	await t.wait_phys(30)
	t.ok(bool(p1.get("out")), "grotto cloche: P2 is OUT on arcade")
	main.god = true
	var p0: Node3D = t.player(0)
	# 1. the real way in: P1 alone climbs the shaft with plain jumps
	var sx: float = r.position.x + 1.0
	var gy: float = m.ground_y(sx)
	main.cam.reset(Vector3(sx + 4.0, gy, 0))
	t.put(0, Vector3(sx, gy + 0.05, 0))
	await t.wait_phys(10)
	for i in 5:
		if p0.global_position.y > r.position.y - 0.2:
			break
		t.hold(0, "jump", true)
		await t.wait_phys(22)
		t.hold(0, "jump", false)
		await t.wait_until(func(): return bool(t.player(0).on_ground), 120)
		await t.wait_phys(4)
	var y_in: float = p0.global_position.y
	t.ok(y_in > r.position.y - 0.2, "grotto cloche: P1 (P2 out) climbs the shaft into the room (y %.1f, floor %.1f)" % [y_in, r.position.y])
	# 2. ... and out through the trapdoor, landing on the floor in view (no rescue pop)
	t.hold(0, "right", true)
	var out1: bool = await t.wait_until(func(): return t.player(0).global_position.y < r.position.y - 1.0, 300)
	t.hold(0, "right", false)
	await t.wait_until(func(): return bool(t.player(0).get("on_ground")), 180)
	await t.wait_phys(10)
	var pe: Vector3 = p0.global_position
	t.ok(out1 and pe.y < r.position.y - 3.0 and pe.x > r.end.x - 2.5 and pe.x < r.end.x + 4.0 and bool(p0.get("alive")), "grotto cloche: walking right drops P1 out through the trapdoor onto the floor (%.1f, %.1f)" % [pe.x, pe.y])
	t.ok(g.hatch_opens >= 1, "grotto cloche: the trapdoor opened")
	# 3. the QA case: the view already sits at x240 (the room is behind it): a hero left in the
	#    room is popped forward onto the floor, alive, once (no loop)
	main.cam.reset(Vector3(240.0, 0.0, 0))
	await t.wait_phys(5)
	t.put(0, Vector3(r.position.x + 3.0, r.position.y + 0.05, 0))
	await t.wait_phys(90)
	var pr: Vector3 = p0.global_position
	var left: float = float(main.cam.left_edge())
	t.ok(bool(p0.get("alive")) and pr.x > left and pr.y < r.position.y - 3.0 and bool(p0.get("on_ground")), "grotto cloche: with the view at x240 P1 is popped onto the floor in view (%.1f, %.1f; left %.1f)" % [pr.x, pr.y, left])
	var x0: float = pr.x
	t.hold(0, "right", true)
	await t.wait_phys(90)
	t.hold(0, "right", false)
	t.ok(p0.global_position.x > x0 + 4.0, "grotto cloche: and walks on (x %.1f -> %.1f)" % [x0, p0.global_position.x])
	# 4. the real QA loop: a hero up on the room's roof / wall top (no god). The roof is looks-only
	#    and the wall tops slide you in, so they end up in the room or out on the floor, never
	#    standing 12 m up (that spot became their respawn: walk off, fall out of view, lose a life).
	main.god = false
	var lv: int = int(p0.get("lives"))
	for spot in [Vector3(r.get_center().x, r.end.y + 1.0, 0), Vector3(r.end.x + 0.2, r.end.y + 0.3, 0), Vector3(r.position.x - 0.2, r.end.y + 0.3, 0)]:
		t.put(0, spot)   # put first, then move the view (a view jump past a hero on the floor counts as a fall)
		main.cam.reset(Vector3(r.get_center().x, r.position.y, 0))
		await t.wait_phys(150)
		var ps: Vector3 = p0.global_position
		t.ok(bool(p0.get("alive")) and ps.y < r.end.y - 1.0, "grotto cloche: from the roof spot (%.1f, %.1f) P1 ends up off the roof (%.1f, %.1f)" % [spot.x, spot.y, ps.x, ps.y])
		t.hold(0, "right", true)
		await t.wait_until(func(): return t.player(0).global_position.y < r.position.y - 1.0, 300)
		t.hold(0, "right", false)
		await t.wait_phys(60)
	t.ok(int(p0.get("lives")) == lv and bool(p0.get("alive")), "grotto cloche: no lives lost on arcade after the roof spots (%d -> %d)" % [lv, int(p0.get("lives"))])


## QA5 N-1: the states a hard kill mid-save can leave. Each must still load the last save.
## `check` is a Callable that returns true when the reloaded save still has the data.
static func _kill_states(t, S, pth: String, check: Callable, tag: String) -> void:
	var gp := ProjectSettings.globalize_path(pth)
	S.call("_save")   # file + .bak of the previous one
	t.ok(FileAccess.file_exists(pth) and FileAccess.file_exists(pth + ".bak") and not FileAccess.file_exists(pth + ".tmp"), "%s: a save leaves the file + a .bak, no temp" % tag)
	# killed after the old file moved to .bak, before the temp moved in: only .tmp + .bak
	DirAccess.copy_absolute(gp, gp + ".tmp")
	DirAccess.remove_absolute(gp)
	S.call("reload_save")
	t.ok(check.call(), "%s: kill between the renames (only .tmp + .bak) still loads" % tag)
	# only the temp (the old remove-then-rename gap)
	DirAccess.remove_absolute(gp + ".bak")
	S.call("reload_save")
	t.ok(check.call(), "%s: only a .tmp left still loads" % tag)
	# only the backup
	DirAccess.rename_absolute(gp + ".tmp", gp + ".bak")
	S.call("reload_save")
	t.ok(check.call(), "%s: only a .bak left still loads" % tag)
	# a half-written file falls back to the backup
	var w := FileAccess.open(pth, FileAccess.WRITE)
	w.store_string("{ \"half")
	w.close()
	S.call("reload_save")
	t.ok(check.call(), "%s: a half-written file falls back to the .bak" % tag)
	S.call("_save")
	S.call("reload_save")
	t.ok(check.call() and not FileAccess.file_exists(pth + ".tmp"), "%s: the next save heals it" % tag)


## D1 (id 8): Dusty's hideout is in the real chapter and in/out works. Until LEVELS-A places it
## in bs_m8, only the catalog + the "every friend builds" pass check it.
static func _dune_buddy(t) -> void:
	if not ResourceLoader.exists("res://scripts/bs_m8.gd"):
		t.ok(true, "grotto: dusty (D1): bs_m8.gd not in yet, in-mission check skipped")
		return
	await t.start(1, "easy", 8)
	var main: Node = t.main
	var m: Node3D = main.mission
	main.god = true
	m.started = false
	var g: Node3D = _grotto_by_id(main, "dusty")
	if g == null:
		t.ok(true, "grotto: dusty (D1): bs_m8 doesn't place it yet, in-mission check skipped")
		return
	t.ok(g.room.size.x > 6.0 and g.npc != null, "grotto: D1 places Dusty's hideout (%s at x %.0f)" % [g.entrance, g.room.position.x])
	await _in_and_out(t, main, g, 8)

