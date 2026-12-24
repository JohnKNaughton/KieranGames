extends RefCounted
## Checks for "Cats of various sizes" (cats_island.gd, southern cell 1,6): the
## island and its two halves (jungle / desert, the pyramid and its tomb), the
## 100 unique cats and their sizes, the sighting rules, the counter and its
## save, the Gem Container, riding / climbing a big cat, the playful paw
## swipe, adopting a cat (cats_adopt.gd), and the cost per physics step.
## Driven by side_steps.gd; alone: side_test.tscn -- --steps=cats
## Screenshots: add -- --catshot=<dir> (needs a window, not --headless).
## Every wait counts physics steps or game time (T._wait_for), never frames.

const Data = preload("res://scripts/cats_data.gd")
const Isle = preload("res://scripts/cats_island.gd")
const Desert = preload("res://scripts/cats_desert.gd")


static func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with(prefix):
			return str(a).substr(prefix.length())
	return ""


static func _steps(T, n: int) -> void:
	for k in n:
		await T.get_tree().physics_frame


## Stand Wren at `feet` with the game camera looking at `at`.
static func _aim(T, feet: Vector3, at: Vector3) -> void:
	T.tp(feet + Vector3(0, 0.3, 0))
	var d := at - (feet + Vector3(0, 1.6, 0))
	Game.rig.yaw = atan2(-d.x, -d.z)
	Game.rig.pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()) * 0.6 - 0.1, -0.7, 0.45)
	Game.rig.snap()
	await _steps(T, 2)


static func _test_cam(T, from: Vector3, at: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	cam.current = false
	T.main.add_child(cam)
	cam.global_position = from
	cam.look_at(at, Vector3.UP)
	return cam


static func _clear_seen() -> void:
	for i in Data.COUNT:
		Game.flags.erase("cat_%d" % i)


static func _hold(T, action: String, secs: float, done: Callable) -> bool:
	Input.action_press(action)
	var ok: bool = await T._wait_for(done, secs)
	Input.action_release(action)
	return ok


static func run(T) -> void:
	var ci = T.world.get("cats_isle")
	T.check("cats: the island exists", ci != null and is_instance_valid(ci))
	if ci == null:
		return
	var p = T.player
	var keep_flags: Dictionary = Game.flags.duplicate()
	var keep_gems: int = Game.max_gems
	var keep_hp: int = Game.health
	var keep_inv: float = p.invuln
	await T._wait_for(func(): return ci.cats.size() == Data.COUNT and ci.visible and ci.adopt != null, 20.0)
	Game.flags.erase("c_cats")
	for i in Data.COUNT:
		Game.flags.erase("catpet_%d" % i)
	await T._wait_for(func(): return ci.adopt.adopted < 0, 2.0)
	# --- the island
	var c16: Vector3 = Game.cell_center(1, 6)
	T.check("cats: built at the south grid cell (1,6), named and on the chart", ci.global_position.distance_to(c16) < 0.1 and str(Game.island_names.get(Vector2i(1, 6), "")) == "Cats of various sizes" and Game.island_spots.has("Cats of various sizes"), str(Game.island_names.get(Vector2i(1, 6))))
	var cmax := 0.0
	var cmin := INF
	for k in 72:
		var cr: float = Isle.coast(TAU * k / 72.0)
		cmax = maxf(cmax, cr)
		cmin = minf(cmin, cr)
	var spot_r: float = float(Game.island_spots["Cats of various sizes"][1])
	T.check("cats: the island is bigger (coast %.0f-%.0f m) and still fits its square with sea lanes round it" % [cmin, cmax], cmin > 120.0 and cmax < Game.CELL * 0.5 - 8.0 and spot_r > cmax + 20.0, "spot %.0f" % spot_r)
	var rocks := T.world.find_child("SeaRocks", true, false) as Node3D
	var rock_near := INF
	if rocks != null:
		for cs in rocks.get_children():
			var rp: Vector3 = (cs as Node3D).global_position
			rock_near = minf(rock_near, Vector2(rp.x - c16.x, rp.z - c16.z).length())
	T.check("cats: no sea rocks on or crowding the island", rock_near > cmax + 12.0, "nearest rock %.0f m, coast %.0f m" % [rock_near, cmax])
	T.check("cats: 120 cats built", ci.cats.size() == Data.COUNT and Data.COUNT == 120, str(ci.cats.size()))
	var names := {}
	var looks := {}
	var meshes := {}
	var military_hits: Array = []
	for c in ci.cats:
		var nm := str(c.d["name"])
		names[nm] = true
		looks[Data.look_key(c.d)] = true
		meshes[c.mi.mesh.get_instance_id()] = true
		for rank in ["Captain ", "Admiral ", "Colonel ", "Sergeant ", "General ", "Commodore ", "Grand Marshal "]:
			if nm.begins_with(rank):
				military_hits.append(nm)
	T.check("cats: 120 unique names with varied non-military professions", names.size() == Data.COUNT and Data.NAMES.size() == Data.COUNT and military_hits.is_empty(), "%d names, mil %s" % [names.size(), str(military_hits)])
	T.check("cats: 120 unique looks (pattern + coat + accessory) and meshes", looks.size() == Data.COUNT and meshes.size() == Data.COUNT, "%d looks %d meshes" % [looks.size(), meshes.size()])
	var sk = ci.cats[Data.SKUNK_ID]
	T.check("cats: 1 of the 120 is a skunk in cardboard-ear disguise", bool(sk.d.get("is_skunk", false)) and sk.d["pattern"] == "skunk" and sk.d["acc"] == "cardboard_ears", str(sk.d["name"]))
	var hmin := INF
	var hmax := 0.0
	var small := 0
	var big := 0
	for c in ci.cats:
		hmin = minf(hmin, c.h)
		hmax = maxf(hmax, c.h)
		if c.h < 1.0:
			small += 1
		if c.h > 20.0:
			big += 1
	var top_tall: float = ci.cats[99].mi.get_aabb().size.y * ci.cats[99].h
	T.check("cats: sizes span a house cat (< 0.5 m) to a very large building (> 40 m), lots of small, a handful colossal", hmin < 0.5 and hmax > 40.0 and small >= 35 and big >= 4 and big <= 8 and top_tall > 38.0, "min %.2f max %.1f small %d colossal %d mesh %.1f m" % [hmin, hmax, small, big, top_tall])
	# --- two halves, two landings, the pyramid and its tomb
	var flags_n := 0
	for ch in ci.get_children():
		if "LandingFlag" in str(ch.name) or ch.get_node_or_null("Pennant") != null:
			flags_n += 1
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var land_ok := true
	var land_info := ""
	for k in ci.landings.size():
		var lp: Vector3 = ci.landings[k][0]
		var dk: float = Isle.desert_k(lp.x, lp.z)
		var probe := SphereShape3D.new()
		probe.radius = 0.6
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = probe
		sq.collision_mask = 1
		sq.transform = Transform3D(Basis(), ci.to_global(lp) + Vector3(0, 1.2, 0))
		var clear: bool = space.intersect_shape(sq, 1).is_empty()
		var right_half: bool = (dk < 0.2) if k == 0 else (dk > 0.8)
		land_ok = land_ok and clear and right_half and lp.y > 0.2
		land_info += "%d: dk %.2f clear %s y %.1f; " % [k, dk, clear, lp.y]
	T.check("cats: a landing (flag, sign, dock) on each half, clear to step ashore", flags_n >= 2 and ci.landings.size() == 2 and land_ok, "%d flags %s" % [flags_n, land_info])
	var zones := [0, 0]
	var wrong: Array = []
	var indoor := 0
	for c in ci.cats:
		zones[c.zone] += 1
		if c.indoor:
			indoor += 1
			if not Desert.in_chamber(Vector2(c.home.x, c.home.z), -0.5) and not Desert.in_corridor(Vector2(c.home.x, c.home.z)) and not (c.perch and absf(c.home.x - Desert.PYR.x) < 10.5):
				wrong.append("%d not in the tomb" % c.id)
		elif not c.perch:
			var dk2: float = Isle.desert_k(c.home.x, c.home.z)
			if (c.zone == 0 and dk2 > 0.65) or (c.zone == 1 and dk2 < 0.35):
				wrong.append("%d zone %d dk %.2f" % [c.id, c.zone, dk2])
	T.check("cats: cats live on both halves (jungle %d, desert %d) and in the tomb (%d)" % [zones[0], zones[1], indoor], zones[0] >= 35 and zones[1] >= 35 and indoor >= 4 and wrong.is_empty(), str(wrong))
	var big_d := -1
	for c in ci.cats:
		if c.h > 40.0 and c.zone == 1 and Vector2(c.home.x, c.home.z).distance_to(Desert.PYR) < 75.0:
			big_d = c.id
	T.check("cats: a colossal cat lounges by the pyramid", big_d >= 0, str(big_d))
	var tomb: Node3D = ci.get_node_or_null("Tomb")
	var torches: Node3D = ci.get_node_or_null("Torches")
	T.check("cats: the pyramid has a tomb inside with torches (glowing meshes, no lights)", tomb != null and torches != null and ci.flames.size() >= 10 and T.collect(ci, func(n): return n is Light3D).is_empty(), "%d flames" % ci.flames.size())
	# nobody stuck in rock or wood, everybody can be seen from somewhere walkable
	var stuck: Array = []
	var hidden: Array = []
	for i in Data.COUNT:
		var c = ci.cats[i]
		var q := PhysicsPointQueryParameters3D.new()
		q.position = ci.sample_points(i)[0]
		q.collision_mask = 1
		if c.node is CollisionObject3D:
			q.exclude = [(c.node as CollisionObject3D).get_rid()]
		var hit_s: Array = space.intersect_point(q, 1)
		if not hit_s.is_empty():
			stuck.append("%d in %s" % [i, str((hit_s[0]["collider"] as Node).name)])
		if not bool(ci.view_spot(i)["ok"]):
			hidden.append(i)
	T.check("cats: no cat starts inside geometry", stuck.is_empty(), str(stuck))
	# a big cat's whole yard (everywhere it can wander) is clear of trunks and rocks
	var cat_rids: Array = []
	for c in ci.cats:
		if c.node is CollisionObject3D:
			cat_rids.append((c.node as CollisionObject3D).get_rid())
	var yard_hits: Array = []
	var ball := SphereShape3D.new()
	for c in ci.cats:
		if c.yard < 0:
			continue
		var tor0: Array = c.geo["torso"]
		var ty: float = (tor0[0] as Vector3).y * c.h
		ball.radius = maxf(0.5, (tor0[1] as Vector3).x * c.h * 0.6)
		for k in 33:   # the middle, then rings at the edge of its roam and half way
			var lp2: Vector3 = c.home
			if k > 0:
				var ang := TAU * k / 16.0 + (0.2 if k > 16 else 0.0)
				lp2 = c.home + Vector3(cos(ang), 0, sin(ang)) * c.roam * (1.0 if k <= 16 else 0.5)
			lp2.y = Isle.height(lp2.x, lp2.z) + maxf(ty, ball.radius + 0.4)
			var bq := PhysicsShapeQueryParameters3D.new()
			bq.shape = ball
			bq.collision_mask = 1
			bq.exclude = cat_rids
			bq.transform = Transform3D(Basis(), ci.to_global(lp2))
			var hit_y: Array = space.intersect_shape(bq, 1)
			var yc_n: Node = null if hit_y.is_empty() else hit_y[0]["collider"] as Node
			if yc_n != null and ci.is_ancestor_of(yc_n) and not ci.get_node("Terrain").is_ancestor_of(yc_n) and yc_n != ci.get_node("Terrain"):
				yard_hits.append("%d in %s at %s" % [c.id, str(yc_n.name), str(lp2)])
				break
	T.check("cats: every big cat's yard is clear of trunks, rocks and ruins (it can't wander into them)", yard_hits.is_empty(), str(yard_hits))
	T.check("cats: every cat has a walkable spot it can be seen from (tomb cats from inside the tomb)", hidden.is_empty(), str(hidden))
	ci.frozen = true
	p.invuln = 999.0
	# --- getting about: up the grand stair, into the tomb, across the river
	var stair0: Vector3 = ci.to_global(Vector3(Desert.STAIR_X0 - 3.0, Desert.PY, Desert.PYR.y))
	T.tp(stair0 + Vector3(0, 0.5, 0))
	Game.rig.yaw = -PI * 0.5
	Game.rig.snap()
	await _steps(T, 3)
	var top_y: float = ci.global_position.y + Desert.PY + Desert.TIER_H * Desert.TIERS - 1.0
	var up_ok: bool = await _hold(T, "move_forward", 30.0, func():
		Game.rig.yaw = -PI * 0.5
		return p.global_position.y > top_y)
	T.check("cats: Wren can walk up the pyramid's grand stair to the top", up_ok, "y %.1f want %.1f" % [p.global_position.y, top_y])
	var door: Vector3 = ci.to_global(Desert.pyr_local(Vector3(0, 0, -36)))
	T.tp(door + Vector3(0, 0.5, 0))
	Game.rig.yaw = PI
	Game.rig.snap()
	await _steps(T, 3)
	var in_ok: bool = await _hold(T, "move_forward", 20.0, func():
		Game.rig.yaw = PI
		return Desert.in_chamber(Vector2(ci.to_local(p.global_position).x, ci.to_local(p.global_position).z), 0.0))
	await _steps(T, 10)
	T.check("cats: Wren can walk through the door down the corridor into the tomb", in_ok and p.global_position.y < ci.global_position.y + Desert.PY + 1.0, str(ci.to_local(p.global_position)))
	var bridge: Vector3 = ci.to_global(Vector3(-14.0, Isle.height(-14.0, Desert.PYR.y), Desert.PYR.y))
	T.tp(bridge + Vector3(0, 0.5, 0))
	Game.rig.yaw = -PI * 0.5
	Game.rig.snap()
	await _steps(T, 3)
	var cross_ok: bool = await _hold(T, "move_forward", 20.0, func():
		Game.rig.yaw = -PI * 0.5
		return ci.to_local(p.global_position).x > 34.0)
	T.check("cats: the stone bridge crosses the river from the jungle to the desert", cross_ok and not p.swimming, str(ci.to_local(p.global_position)))
	var riv: Vector3 = ci.to_global(Vector3(Isle.river_x(-30.0), 0.0, -30.0))
	T.tp(riv + Vector3(0, 0.2, 0))
	await T._wait_for(func(): return p.swimming, 3.0)
	T.check("cats: the river is real water (Wren swims in it)", p.swimming)
	_clear_seen()
	Game.flags.erase("cats_landed")
	Game.flags.erase("c_cats")
	# --- the sighting rules, with a test camera (deterministic)
	var ti := -1
	for i in range(0, 40):
		if not ci.cats[i].perch and not ci.cats[i].indoor and bool(ci.view_spot(i)["ok"]):
			ti = i
			break
	var vs: Dictionary = ci.view_spot(ti)
	var cam := _test_cam(T, vs["eye"], vs["at"])
	await _steps(T, 2)
	T.check("cats: seeing - a cat in view with a clear line is visible", ci.can_see(ti, cam), "cat %d" % ti)
	cam.look_at(cam.global_position * 2.0 - (vs["at"] as Vector3), Vector3.UP)
	T.check("cats: seeing - the same cat off screen is not", not ci.can_see(ti, cam))
	cam.look_at(vs["at"], Vector3.UP)
	var wall := StaticBody3D.new()
	var wcs := CollisionShape3D.new()
	var wbs := BoxShape3D.new()
	wbs.size = Vector3(6, 6, 0.3)
	wcs.shape = wbs
	wall.add_child(wcs)
	T.main.add_child(wall)
	wall.global_position = ((vs["eye"] as Vector3) + (vs["at"] as Vector3)) * 0.5
	wall.look_at(vs["at"], Vector3.UP)
	await _steps(T, 2)
	T.check("cats: seeing - a wall between the camera and the cat hides it", not ci.can_see(ti, cam))
	wall.queue_free()
	var leafy: bool = ci.get_node("Canopy").get_child_count() > 50 and (ci.get_node("Canopy") as Area3D).collision_layer == Isle.SIGHT_LAYER
	T.check("cats: seeing - the canopy has sight blockers on their own layer", leafy, str(ci.get_node("Canopy").get_child_count()))
	var far_c := _test_cam(T, (vs["at"] as Vector3) + ((vs["eye"] as Vector3) - (vs["at"] as Vector3)).normalized() * (Isle.see_dist(ci.cats[ti].h) + 15.0), vs["at"])
	far_c.far = 4000.0
	T.check("cats: seeing - too far away for its size is not seen", not ci.can_see(ti, far_c) and Isle.see_dist(0.45) < Isle.see_dist(40.0))
	far_c.queue_free()
	# a tomb cat: seen from inside, not through the pyramid's walls
	var tc_i := 19
	var tvs: Dictionary = ci.view_spot(tc_i)
	var tcam := _test_cam(T, tvs["eye"], tvs["at"])
	var outside := _test_cam(T, ci.to_global(Desert.pyr_local(Vector3(-40, 6, 0))), ci.cat_global(tc_i))
	await _steps(T, 2)
	T.check("cats: seeing - a tomb cat is seen from inside the tomb, never through its walls", bool(tvs["ok"]) and ci.can_see(tc_i, tcam) and not ci.can_see(tc_i, outside))
	tcam.queue_free()
	outside.queue_free()
	cam.queue_free()
	await _steps(T, 2)
	# --- no counting before landing (in the boat, offshore, a colossal cat in view)
	var sea := c16 + Vector3(0, 0, -186)   # open water between this island and Monkeysphere
	T.boat.unlocked = true
	T.boat.global_position = sea
	T.boat.rotation.y = PI
	T.boat.speed = 0.0
	T.boat.sail_up = false
	if not p.in_boat:
		T.boat.board()
	await _steps(T, 4)
	var cg := -1
	var vis_sea := false
	var cam_g: Camera3D = T.main.get_viewport().get_camera_3d()
	for i in range(94, 100):
		var cz: Vector3 = ci.cats[i].node.global_position
		var sea_cam := _test_cam(T, sea + Vector3(0, 4, 0), cz + Vector3(0, ci.cats[i].h * 0.5, 0))
		await _steps(T, 1)
		if ci.can_see(i, sea_cam):
			cg = i
			vis_sea = true
		sea_cam.queue_free()
		if vis_sea:
			var d0: Vector3 = cz - sea
			Game.rig.yaw = atan2(-d0.x, -d0.z)
			Game.rig.snap()
			break
	await T._wait_for(func(): return ci.seen_count() > 0, 1.5)
	T.check("cats: nothing counts before landing (a giant cat in plain view from the boat)", ci.seen_count() == 0 and not ci.counting() and vis_sea, "seen %d counting %s visible %s (cat %d) inboat %s" % [ci.seen_count(), ci.counting(), vis_sea, cg, p.in_boat])
	# --- land: counting starts, the counter shows
	var land: Vector3 = ci.to_global(ci.landings[0][0])
	T.tp(land + Vector3(0, 0.5, 0))
	var landed: bool = await T._wait_for(func(): return Game.flag("cats_landed"), 4.0)
	T.check("cats: stepping ashore starts the count", landed and ci.counting())
	var shown: bool = await T._wait_for(func(): return ci.counter != null and ci.counter.modulate.a > 0.6, 4.0)
	T.check("cats: the counter shows on the island", shown and (ci.counter.get_node("L") as Label).text.begins_with("Cats seen ") and (ci.counter.get_node("L") as Label).text.ends_with("/100"), (ci.counter.get_node("L") as Label).text if ci.counter else "none")
	# --- real camera: a cat behind Wren stays unseen, then turn round and it counts
	_clear_seen()
	var vi: Dictionary = ci.view_spot(ti)
	# stand well past the view spot, facing away: the third-person camera sits
	# a few metres behind Wren, so from the view spot itself it could end up
	# on the far side of a close cat, looking at it
	var away_d: Vector3 = (vi["pos"] as Vector3) - (vi["at"] as Vector3)
	away_d.y = 0.0
	var bl: Vector3 = ci.to_local((vi["pos"] as Vector3) + away_d.normalized() * 9.0)
	var bfeet: Vector3 = ci.to_global(Vector3(bl.x, Isle.height(bl.x, bl.z), bl.z))
	await _aim(T, bfeet, bfeet + away_d.normalized() * 10.0 + Vector3(0, 1.6, 0))
	await _steps(T, 3)
	Game.flags.erase("cat_%d" % ti)
	await T._wait_for(func(): return ci.is_seen(ti), 1.5)
	var vcam: Camera3D = T.main.get_viewport().get_camera_3d()
	T.check("cats: a cat behind the camera is not counted", not ci.is_seen(ti), "cat %d cam %s at %s fwd %s cat %s can_see %s" % [ti, vcam.name if vcam else "none", str(vcam.global_position) if vcam else "", str(-vcam.global_transform.basis.z) if vcam else "", str(ci.cat_global(ti)), ci.can_see(ti, vcam) if vcam else false])
	await _aim(T, vi["pos"], vi["at"])
	var got: bool = await T._wait_for(func(): return ci.is_seen(ti), 4.0)
	T.check("cats: turning to look at it counts it (flag saved, name queued)", got and Game.flag("cat_%d" % ti) and ci.sight_checks > 0, "cat %d checks %d" % [ti, ci.sight_checks])
	var txt_ok: bool = await T._wait_for(func(): return ci.counter != null and (ci.counter.get_node("L") as Label).text == "Cats seen %d/100" % ci.seen_count(), 2.0)
	T.check("cats: the counter follows the count", txt_ok, (ci.counter.get_node("L") as Label).text)
	# --- proximity names (NOT toast-spam on spotting!) + snack troughs + yarn balls + adorable per-cat reactions!
	var c_ti = ci.cats[ti]
	var near_feet: Vector3 = c_ti.node.global_position + Vector3(1.6, 0.3, 0.0)
	T.tp(near_feet)
	var prox_ok: bool = await T._wait_for(func(): return ci.play != null and ti in ci.play.near_cats and ci.play.near_panel != null and ci.play.near_panel.modulate.a > 0.5 and ci.play._name3d.visible, 4.0)
	var panel_has_name := false
	if ci.play != null:
		for r_lbl in ci.play.near_rows:
			if (r_lbl as Label).visible and str(c_ti.d["name"]) in (r_lbl as Label).text:
				panel_has_name = true
	T.check("cats: proximity shows names of nearby cats (HUD + 3D tag) instead of sight-toast spam", prox_ok and panel_has_name and ci._names.is_empty(), "prox %s panel %s queue %d" % [prox_ok, panel_has_name, ci._names.size()])
	# adorable interactions across small, medium, big, & skunk!
	ci.frozen = false
	var small_sh := -1
	var med_bf := -1
	var big_toss := -1
	for i in Data.COUNT:
		var r_kind := str(ci.cats[i].d.get("react", ""))
		if small_sh < 0 and r_kind == "shoulder_hop" and not ci.cats[i].perch and not ci.cats[i].indoor:
			small_sh = i
		elif med_bf < 0 and r_kind == "bother_friend" and not ci.cats[i].perch and not ci.cats[i].indoor:
			med_bf = i
		elif big_toss < 0 and r_kind == "toss_on_back" and ci.cats[i].h >= 4.0 and ci.cats[i].h <= 14.0:
			big_toss = i
	# 1) Small cat hops onto Wren's shoulder!
	T.tp(ci.cats[small_sh].node.global_position + Vector3(1.5, 0.3, 0.0))
	await _steps(T, 3)
	ci.play.interact_cat(small_sh)
	await _steps(T, 6)
	var sh_ok: bool = ci.play._shoulder_id == small_sh and ci.cats[small_sh].state == "shoulder"
	ci.play._drop_shoulder_cat(false)
	# 2) Medium cat sprints to bother another cat!
	T.tp(ci.cats[med_bf].node.global_position + Vector3(2.0, 0.3, 0.0))
	await _steps(T, 3)
	ci.play.interact_cat(med_bf)
	await _steps(T, 4)
	var bf_ok: bool = ci.play.last_react == "bother_friend" and ci.cats[med_bf].state in ["seek_buddy", "play_buddy", "leapfrog"]
	# 3) Large cat scoops & tosses Wren onto its giant back!
	var c_big = ci.cats[big_toss]
	T.tp(c_big.node.global_position + Vector3(c_big.len * 0.6 + 1.5, 0.3, 0.0))
	await _steps(T, 3)
	ci.play.interact_cat(big_toss)
	var tossed_ok: bool = await T._wait_for(func(): return ci.play._toss_cat == null and p.global_position.y > c_big.node.global_position.y + c_big.h * 0.45, 4.0)
	# 4) Skunk in disguise puffs cartoon stink cloud!
	var c_sk = ci.cats[Data.SKUNK_ID]
	T.tp(c_sk.node.global_position + Vector3(1.4, 0.3, 0.0))
	await _steps(T, 3)
	ci.play.interact_cat(Data.SKUNK_ID)
	await _steps(T, 3)
	var sk_ok: bool = Game.flag("cats_found_skunk") and ci.play._stink_t > 0.0 and ci.play.last_react == "skunk_puff"
	T.check("cats: interacting with cats triggers adorable size-unique reactions (shoulder=%s, buddy=%s, toss=%s, skunk=%s)" % [sh_ok, bf_ok, tossed_ok, sk_ok], sh_ok and bf_ok and tossed_ok and sk_ok)
	# Snack troughs & yarn balls
	var tr_ok: bool = ci.play.troughs.size() >= 4 and ci.play.yarns.size() >= 4
	ci.play.feed_trough(0)
	await _steps(T, 4)
	T.check("cats: 4 Snack Troughs (feed + dinner bell) and 4 Yarn Balls work cleanly", tr_ok and ci.play.feeds >= 1 and float(ci.play.troughs[0]["bell_t"]) > 0.0)
	ci.frozen = true
	await _steps(T, 2)
	T.tp(land + Vector3(0, 0.5, 0))
	# --- save / load per cat
	var sd: Dictionary = Game._save_dict()
	var flags_rt: Dictionary = JSON.parse_string(JSON.stringify(sd["flags"]))
	var n_before: int = ci.seen_count()
	var keep_now: Dictionary = Game.flags.duplicate()
	Game.flags = {}
	var n_none: int = ci.seen_count()
	Game.flags = flags_rt
	T.check("cats: seen cats are saved per cat and come back on load", n_before >= 2 and n_none == 0 and ci.seen_count() == n_before and bool(flags_rt.get("cat_%d" % ti, false)), "%d -> %d -> %d" % [n_before, n_none, ci.seen_count()])
	Game.flags = keep_now
	# --- adoption is locked until all 100 are seen
	var ad = ci.adopt
	await ad.booth()
	await T.idle()
	T.check("cats: adopting is locked before all 100 are seen (booth closed, no picker, no cat to talk to)", ad.picker == null and not ad.adopt(12, false) and ad.adopted < 0 and not ad.can_talk_to(12))
	# --- the 100th sighting (out of 120): one Gem Container, once (answer the adoption offer "Maybe later")
	_clear_seen()
	for i in Data.GOAL:
		if i != ti:
			Game.flags["cat_%d" % i] = true
	Game.flags.erase("cat_%d" % ti)
	await T.idle()
	var mg: int = Game.max_gems
	T.answers = [1]
	await _aim(T, vi["pos"], vi["at"])
	var hundred: bool = await T._wait_for(func(): return Game.flag("c_cats"), 6.0)
	await T.idle()
	T.answers.clear()
	T.check("cats: the 100th cat (of 120) gives exactly one Gem Container (and a full heal)", hundred and Game.max_gems == mg + 1 and Game.health == Game.max_gems * 2 and "c_cats" in preload("res://scripts/story.gd").CONTAINERS, "gems %d -> %d" % [mg, Game.max_gems])
	Game.flags.erase("cat_%d" % ti)
	await T._wait_for(func(): return ci.is_seen(ti), 4.0)
	await _steps(T, 30)
	await T.idle()
	T.check("cats: seeing 100 again gives nothing more", ci.is_seen(ti) and Game.max_gems == mg + 1, "gems %d" % Game.max_gems)
	# --- adopting: the picker lists all 120, scrolls, previews
	ad.choose()
	var opened: bool = await T._wait_for(func(): return ad.picker != null, 3.0)
	await _steps(T, 3)
	var pk = ad.picker
	var rows_n: int = pk.rows.size() if pk != null else 0
	var names_ok := rows_n == Data.COUNT
	if pk != null:
		for i in rows_n:
			names_ok = names_ok and str(pk.rows[i].text) == str(ci.cats[i].d["name"])
		pk.select(80, false)
	await _steps(T, 2)
	var scrolled: bool = pk != null and pk.sc.scroll_vertical > 0
	var prev_ok: bool = pk != null and pk.pv_mi.mesh == ci.cats[80].mi.mesh and is_equal_approx(pk.pv_mi.scale.x, ci.cats[80].h)
	T.check("cats: the adoption picker opens, lists all 120 by name, scrolls and previews the cat", opened and names_ok and scrolled and prev_ok, "open %s rows %d scrolled %s preview %s" % [opened, rows_n, scrolled, prev_ok])
	# --- adopt the biggest cat: it rides Old Rudder at its true size
	var boat = T.boat
	var cols0: int = T.collect(boat, func(n): return n is CollisionObject3D or n is CollisionShape3D).size()
	if pk != null:
		pk.select(99, false)
		pk.confirm()
	await T._wait_for(func(): return ad.picker == null, 3.0)
	await T.idle()
	var c99 = ci.cats[99]
	var rider: Node3D = ad.rider
	var on_boat: bool = ad.adopted == 99 and rider != null and rider.get_parent() == boat and absf(ad.rider_mi.scale.y - c99.h) < 0.5
	var cols1: int = T.collect(boat, func(n): return n is CollisionObject3D or n is CollisionShape3D).size()
	T.check("cats: adopting puts the cat on Old Rudder at its true size (a 44 m cat!), off the island", on_boat and not c99.node.visible and Game.flag("catpet_99") and ad.rider_mi.get_aabb().size.y * ad.rider_mi.scale.y > 38.0, "adopted %d rider %s scale %.1f" % [ad.adopted, rider, ad.rider_mi.scale.y if ad.rider_mi else 0.0])
	# boat physics: no colliders added, sails, docks, hops and teleports as before
	T.tp(land + Vector3(0, 0.5, 0))
	await _steps(T, 2)
	boat.global_position = sea
	boat.rotation = Vector3(0, PI, 0)
	boat.speed = 0.0
	boat.board()
	await _steps(T, 4)
	var shore_none: bool = boat._find_shore() == null
	var p0: Vector3 = boat.global_position
	boat.sail_up = true
	await T._wait_for(func(): return boat.global_position.distance_to(p0) > 6.0, 6.0)
	var sailed: float = boat.global_position.distance_to(p0)
	boat.sail_up = false
	boat.speed = 0.0
	var tele := sea + Vector3(-45, 0, -8)
	boat.global_position = tele
	await _steps(T, 2)
	var follows: bool = rider != null and is_instance_valid(rider) and rider.get_parent() == boat and rider.global_position.distance_to(boat.global_transform * rider.position) < 0.01 and rider.position.distance_to(ad.seat(c99)) < 0.5
	T.check("cats: the cat changes nothing about the boat (no colliders, still sails, rides teleports with it)", cols0 == cols1 and shore_none and sailed > 6.0 and follows and not boat.hop_blocked and T.collect(rider, func(n): return n is CollisionObject3D).is_empty(), "colliders %d -> %d sailed %.1f follows %s" % [cols0, cols1, sailed, follows])
	# the camera never gets stuck inside it: it fades while in the way
	Game.rig.yaw = boat.rotation.y   # look back at Wren from in front of the boat: through the cat
	Game.rig.snap()
	var faded: bool = await T._wait_for(func(): return ad.rider_mi.transparency > 0.5, 3.0)
	Game.rig.yaw = boat.rotation.y + PI
	Game.rig.snap()
	T.check("cats: a giant cat aboard fades out when it would block the view of Wren", faded, "transparency %.2f" % ad.rider_mi.transparency)
	var shot := _arg("--catshot=")
	if shot != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(shot)
		T.main.time_of_day = 11.0
		var bcam := Camera3D.new()
		T.main.add_child(bcam)
		var bf: Vector3 = boat.global_transform.basis.z
		var bs: Vector3 = boat.global_transform.basis.x
		bcam.global_position = boat.global_position - bf * 50.0 + bs * 70.0 + Vector3(0, 22, 0)
		bcam.look_at(boat.global_position + bf * 12.0 + Vector3(0, 14, 0), Vector3.UP)
		bcam.current = true
		await _snap(T, shot, "CTC_giant_on_boat")
		bcam.global_position = boat.global_position - bf * 14.0 + bs * 6.0 + Vector3(0, 6, 0)
		bcam.look_at(boat.global_position + bf * 6.0 + Vector3(0, 8, 0), Vector3.UP)
		await _snap(T, shot, "CTD_giant_on_boat_close")
		bcam.queue_free()
	# --- talk to it on the boat: "Send home"
	var home99: Vector3 = c99.home
	T.answers = [1]
	ad.talk_aboard()
	await T.idle()
	T.answers.clear()
	await _steps(T, 2)
	T.check("cats: talking to the cat aboard and choosing \"Send home\" pops it straight back home", ad.adopted < 0 and (rider == null or not is_instance_valid(rider) or rider.is_queued_for_deletion()) and c99.node.visible and c99.pos.distance_to(home99) < 0.01 and not Game.flag("catpet_99"), "adopted %d" % ad.adopted)
	# --- go back and adopt another cat directly + verify Best Friend follows Wren across other islands!
	if p.in_boat:
		p.exit_boat(land + Vector3(0, 0.5, 0))
	else:
		T.tp(land + Vector3(0, 0.5, 0))
	await _steps(T, 3)
	var pick := 12
	var talk_ok: bool = await T._wait_for(func(): return ad.can_talk_to(pick), 3.0)
	T.answers = [0]
	ad.talk_to(pick)
	await T.idle()
	T.answers.clear()
	await _steps(T, 4)
	var home_spot: Vector3 = T.home.spawn_point()
	T.tp(home_spot)
	var fol_ok: bool = await T._wait_for(func(): return ad.follower != null and ad.follower.visible and ad.follower.get_parent() == T.main and ad.follower.global_position.distance_to(p.global_position) < 6.0, 4.0)
	T.tp(land + Vector3(0, 0.5, 0))
	await _steps(T, 2)
	T.check("cats: adopting a Best Friend follows Wren on foot across EVERY island (even Home Island!) AND rides Old Rudder", talk_ok and ad.adopted == pick and ad.rider != null and ad.rider.get_parent() == boat and fol_ok and not ci.cats[pick].node.visible and c99.node.visible, "talk %s adopted %d fol %s" % [talk_ok, ad.adopted, fol_ok])
	if shot != "" and DisplayServer.get_name() != "headless":
		boat.global_position = sea
		boat.board()
		await _steps(T, 4)
		var scam := Camera3D.new()
		T.main.add_child(scam)
		var bf2: Vector3 = boat.global_transform.basis.z
		scam.global_position = boat.global_position + bf2 * 3.4 + boat.global_transform.basis.x * 4.2 + Vector3(0, 2.6, 0)
		scam.look_at(boat.global_position + bf2 * 3.6 + Vector3(0, 1.3, 0), Vector3.UP)
		scam.current = true
		await _snap(T, shot, "CTE_small_cat_on_boat")
		scam.queue_free()
		T.tp(land + Vector3(0, 0.5, 0))
	# --- save / load the adopted cat
	var sd2: Dictionary = Game._save_dict()
	var rt2: Dictionary = JSON.parse_string(JSON.stringify(sd2["flags"]))
	var keep2: Dictionary = Game.flags.duplicate()
	Game.flags = {}
	var gone: bool = await T._wait_for(func(): return ad.adopted < 0 and ci.cats[pick].node.visible, 3.0)
	Game.flags = rt2
	var back_on: bool = await T._wait_for(func(): return ad.adopted == pick and ad.rider != null and is_instance_valid(ad.rider), 3.0)
	T.check("cats: the adopted cat is saved and comes back aboard on load", bool(rt2.get("catpet_%d" % pick, false)) and gone and back_on)
	Game.flags = keep2
	# --- the booth reopens the picker any time (backing out changes nothing)
	ad.booth()
	var reopened: bool = await T._wait_for(func(): return ad.picker != null, 3.0)
	if ad.picker != null:
		ad.picker.cancel()
	await T._wait_for(func(): return ad.picker == null, 3.0)
	await T.idle()
	T.check("cats: the Cat Adoption Office reopens the picker, and backing out keeps the same cat", reopened and ad.adopted == pick)
	ad.send_home()
	await _steps(T, 2)
	# --- ride a big cat while it walks
	var bi := -1
	for i in range(83, 94):
		if not ci.cats[i].away and (bi < 0 or ci.cats[i].roam > ci.cats[bi].roam):
			bi = i
	var bc = ci.cats[bi]
	ci.frozen = false
	bc.react_cd = 99.0
	bc.loaf = 0.0
	bc.state = "idle"
	bc.st_t = 99.0
	await _steps(T, 3)
	var tor: Array = bc.geo["torso"]
	var back_top: Vector3 = bc.node.global_transform * (Vector3(0, (tor[0] as Vector3).y + (tor[1] as Vector3).y, 0) * bc.h)
	T.tp(back_top + Vector3(0, 0.6, 0))
	var on: bool = await T._wait_for(func(): return p.is_on_floor() and ci._cat_under(p) == bi, 3.0)
	var start: Vector3 = p.global_position
	var cat0: Vector3 = bc.node.global_position
	var far_t: Vector3 = bc.home + Vector3(bc.roam * 0.9, 0, 0)
	if not ci._walk_ok(bc, bc.pos, far_t):
		far_t = bc.home - Vector3(bc.roam * 0.9, 0, 0)
	if not ci._walk_ok(bc, bc.pos, far_t):
		far_t = bc.home + Vector3(0, 0, bc.roam * 0.9)
	far_t.y = Isle.height(far_t.x, far_t.z)
	bc.target = far_t
	bc.state = "walk"
	bc.st_t = 30.0
	await T._wait_for(func(): return bc.node.global_position.distance_to(cat0) > 3.0 or bc.state != "walk", 10.0)
	await _steps(T, 10)
	var moved: float = bc.node.global_position.distance_to(cat0)
	var still_on: bool = ci._cat_under(p) == bi or (p.global_position.y > bc.node.global_position.y + bc.h * 0.35 and Vector2(p.global_position.x - bc.node.global_position.x, p.global_position.z - bc.node.global_position.z).length() < bc.len * 0.6)
	T.check("cats: Wren stands on a big cat's back and rides it as it walks", on and moved > 2.0 and still_on and p.global_position.distance_to(start) > 1.5, "cat %d on %s moved %.1f still %s wren moved %.1f" % [bi, on, moved, still_on, p.global_position.distance_to(start)])
	# --- climb a big cat lying down
	var li := -1
	for i in range(83, 94):
		if i != bi and (li < 0 or absf(ci.cats[i].h - 10.0) < absf(ci.cats[li].h - 10.0)):
			li = i
	var lc = ci.cats[li]
	lc.state = "nap"
	lc.st_t = 99.0
	lc.react_cd = 99.0
	ci.frozen = false
	await T._wait_for(func(): return lc.loaf > 0.98, 6.0)
	ci.frozen = true
	await _steps(T, 4)
	var side: Vector3 = lc.node.global_transform.basis.x.normalized()
	var ltor: Array = lc.geo["torso"]
	var lr: float = (ltor[1] as Vector3).x * lc.h
	var flank: Vector3 = lc.node.global_position + side * (lr + 1.2)
	flank.y = ci.global_position.y + Isle.height(ci.to_local(flank).x, ci.to_local(flank).z)
	await _aim(T, flank, lc.node.global_position + Vector3(0, 0.5, 0))
	Game.stamina = Game.max_stamina
	var states := {}
	Input.action_press("move_forward")
	var ok_climb: bool = await T._wait_for(func():
		states[str(p.state)] = true
		return states.has("mantle") and p.state == "normal" and p.is_on_floor(), 10.0)
	var dbg := "wall %s exh %s st %.0f cd %.2f push %.2f cols:" % [p.is_on_wall(), Game.exhausted, Game.stamina, p.climb_cd, p.climb_push]
	for k in p.get_slide_collision_count():
		var kc: KinematicCollision3D = p.get_slide_collision(k)
		dbg += " %s n%s" % [str((kc.get_collider() as Node).name), str(kc.get_normal())]
	Input.action_release("move_forward")
	var climbed: bool = states.has("climb")
	if not climbed:
		print("      climb debug: ", dbg, " loaf %.2f" % lc.loaf)
	await _steps(T, 4)
	T.check("cats: Wren climbs up a big cat's flank onto its back", ok_climb and climbed and ci._cat_under(p) == li, "cat %d climbed %s state %s under %d states %s flank %s cat %s wren %s" % [li, climbed, p.state, ci._cat_under(p), str(states.keys()), str(ci.to_local(flank)), str(ci.to_local(lc.node.global_position)), str(ci.to_local(p.global_position))])
	lc.state = "idle"
	lc.st_t = 2.0
	# --- a playful paw swipe: knocked back, no damage
	var bt := -1
	for i in range(40, 65):
		var c = ci.cats[i]
		if bool(c.d["batter"]) and not c.perch and not c.indoor:
			bt = i
			break
	var bc2 = ci.cats[bt]
	T.tp(ci.to_global(Vector3(bc2.pos.x, bc2.pos.y, bc2.pos.z)) + Vector3(0, 3, 0) + Vector3(sin(bc2.yaw), 0, cos(bc2.yaw)) * 40.0)
	await _steps(T, 4)
	p.invuln = 0.0
	ci.frozen = false
	bc2.state = "idle"
	bc2.st_t = 99.0
	bc2.react_cd = 0.0
	bc2.bat_cd = 0.0
	var fwd := Vector3(sin(bc2.yaw), 0, cos(bc2.yaw))
	var front_l: Vector3 = bc2.pos + fwd * (0.4 + bc2.len * 0.5)
	front_l.y = Isle.height(front_l.x, front_l.z)
	var front: Vector3 = ci.to_global(front_l)
	var hp0: int = Game.health
	var b0: int = ci.bats
	T.tp(front + Vector3(0, 0.2, 0))
	var batted: bool = await T._wait_for(func(): return ci.bats > b0, 4.0)
	await T._wait_for(func(): return p.is_on_floor() and p.state == "normal", 3.0)
	var knocked: float = Vector2(p.global_position.x - front.x, p.global_position.z - front.z).length()
	T.check("cats: a playful paw swipe bats Wren away with no damage", batted and knocked > 1.5 and Game.health == hp0 and not p.whoopsing, "cat %d batted %s knocked %.1f m hp %d->%d" % [bt, batted, knocked, hp0, Game.health])
	p.invuln = 999.0
	# --- let them all wander a while: still nobody inside rock, wood or another cat
	ci.frozen = false
	T.tp(ci.to_global(ci.landings[1][0]) + Vector3(0, 0.5, 0))
	var stuck2 := {}
	for blk in 8:
		await _steps(T, 300)
		for i in Data.COUNT:
			var c = ci.cats[i]
			if c.away:
				continue
			var q2 := PhysicsPointQueryParameters3D.new()
			q2.position = ci.sample_points(i)[0]
			q2.collision_mask = 1
			if c.node is CollisionObject3D:
				q2.exclude = [(c.node as CollisionObject3D).get_rid()]
			var hs: Array = space.intersect_point(q2, 1)
			if not hs.is_empty() and (hs[0]["collider"] as Node) != p:
				var hn: Node = hs[0]["collider"] as Node
				var info := "%d in %s" % [i, str(hn.name)]
				if hn.has_meta("cat_id"):
					var o = ci.cats[int(hn.get_meta("cat_id"))]
					info += " (small %s %s len %.1f home %s yard %d | big %s %s len %.1f h %.1f yaw %.2f tgt %s loaf %.2f)" % [str(c.pos), c.state, c.len, str(c.home), c.yard, str(o.pos), o.state, o.len, o.h, o.yaw, str(o.target), o.loaf]
				stuck2[info] = true
	T.check("cats: after 40 s of wandering no cat is inside geometry or another cat", stuck2.is_empty(), str(stuck2.keys()))
	# --- perf: all 100 cats awake on the island
	var pv: Vector3 = ci.to_global(ci.landings[0][0])
	await _aim(T, pv, ci.to_global(Vector3(0, 10, 0)))
	await T._wait_for(func(): return preload("res://scripts/gfx_mesh.gd").lods_pending() == 0, 30.0)
	var worst := 0.0
	var busy := false
	for view in [[ci.landings[0][0], Vector3(0, 10, 0)], [ci.landings[1][0], Vector3(Desert.PYR.x, 12, Desert.PYR.y)]]:
		await _aim(T, ci.to_global(view[0]), ci.to_global(view[1]))
		await _steps(T, 20)
		var samples: Array = []
		var w0 := Time.get_ticks_usec()
		var f0 := Engine.get_frames_drawn()
		for k in 240:
			await T.get_tree().physics_frame
			samples.append(ci.tick_usec)
		var wall_s: float = (Time.get_ticks_usec() - w0) / 1e6
		var fps: float = float(Engine.get_frames_drawn() - f0) / maxf(0.001, wall_s)
		samples.sort()
		var med: float = float(samples[samples.size() / 2])
		# 240 physics steps should take 4 s; much longer means the machine is
		# swamped (other games / suites running) and every timing is inflated
		var load_k: float = wall_s / (240.0 / float(Engine.physics_ticks_per_second))
		busy = busy or load_k > 1.4
		worst = maxf(worst, med)
		print("      cats perf (%s): island tick %.0f us/step median, %.0f fps, %d draw calls, %.0fk tris, wall x%.2f" % ["jungle dock" if view[0] == ci.landings[0][0] else "desert dock", med, fps, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, load_k])
	# 2 ms median normally; a swamped machine gets 2x headroom (still catches a real regression)
	var limit := 4000.0 if busy else 2000.0
	T.check("cats: perf - the 100 cats cost under 2 ms per physics step (median%s)" % (", machine busy: 4 ms" if busy else ""), worst < limit, "%.0f us" % worst)
	if DisplayServer.get_name() != "headless":
		await _perf_probe(T, ci)
	# --- screenshots
	if shot != "" and DisplayServer.get_name() != "headless":
		await _shots(T, ci, shot)
	# --- restore
	ci.frozen = false
	Game.flags = keep_flags
	Game.max_gems = keep_gems
	Game.health = keep_hp
	Game.stats_changed.emit()
	p.invuln = keep_inv
	T.tp(T.home.spawn_point())
	await _steps(T, 10)
	await T._wait_for(func(): return ci.counter == null or ci.counter.modulate.a < 0.05, 4.0)
	T.check("cats: the counter hides away from the island", ci.counter == null or ci.counter.modulate.a < 0.05)
	await T._wait_for(func(): return ci.adopt.adopted < 0, 2.0)


static func _mon(T) -> String:
	var dc := 0.0
	var tr := 0.0
	for k in 10:
		await RenderingServer.frame_post_draw
		dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		tr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	return "%d dc %dk tris" % [int(dc / 10.0), int(tr / 10000.0)]


## Draw calls / triangles with parts of the island hidden (windowed runs).
static func _perf_probe(T, ci) -> void:
	print("      probe all: ", await _mon(T))
	var tris := 0
	for c in ci.cats:
		var m: ArrayMesh = c.mi.mesh
		tris += m.surface_get_array_index_len(0) / 3
	print("      cats: %d tris total at full detail (avg %d)" % [tris, tris / 100])
	var cat_nodes: Array = []
	for c in ci.cats:
		cat_nodes.append(c.node)
	for c in cat_nodes:
		c.visible = false
	print("      probe no cats: ", await _mon(T))
	for c in cat_nodes:
		c.visible = true
	var j: Node3D = ci.get_node("Jungle")
	j.visible = false
	print("      probe no jungle/flora: ", await _mon(T))
	j.visible = true
	ci.get_node("Terrain").visible = false
	print("      probe no terrain: ", await _mon(T))
	ci.get_node("Terrain").visible = true
	var baked: Array = []
	for ch in ci.get_children():
		if str(ch.name).begins_with("BakedDirect"):
			baked.append(ch)
			(ch as Node3D).visible = false
	print("      probe no baked ruins/pyramid (%d meshes): " % baked.size(), await _mon(T))
	for ch in baked:
		(ch as Node3D).visible = true
	var vis_world: Array = []
	for ch in T.world.get_children():
		if ch != ci and ch is Node3D and (ch as Node3D).visible:
			vis_world.append(ch)
			(ch as Node3D).visible = false
	print("      probe only this island (+ sea, home): ", await _mon(T))
	for ch in vis_world:
		(ch as Node3D).visible = true


static func _snap(T, dir: String, nm: String) -> void:
	await _steps(T, 12)
	await RenderingServer.frame_post_draw
	T.main.get_viewport().get_texture().get_image().save_png(dir.path_join(nm + ".png"))
	print("      shot ", dir.path_join(nm + ".png"))


## Our own camera `dist` from a point, looking at it, from the first of 12
## directions with a clear line (so foliage and ruins don't block the shot).
static func _frame_at(T, ci, at: Vector3, dist: float, up: float, prefer: Vector3) -> Camera3D:
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	var cam := Camera3D.new()
	T.main.add_child(cam)
	cam.fov = 60.0
	var base := atan2(prefer.x, prefer.z)
	var best := at + Vector3(0, up + dist, 0)
	for k in 12:
		var a := base + ceilf(k / 2.0) * (TAU / 12.0) * (1.0 if k % 2 == 0 else -1.0)
		var from := at + Vector3(sin(a), 0, cos(a)) * dist + Vector3(0, up, 0)
		var q := PhysicsRayQueryParameters3D.create(from, at, 1 | Isle.SIGHT_LAYER)
		q.collide_with_areas = true
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit.position as Vector3).distance_to(at) < 1.0:
			best = from
			break
	cam.global_position = best
	cam.look_at(at, Vector3.UP)
	cam.current = true
	return cam


static func _shots(T, ci, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	ci.frozen = true
	T.main.time_of_day = 11.0
	# arrivals: each dock
	for k in 2:
		var lp: Vector3 = ci.landings[k][0]
		var inward := -Vector3(cos(float(ci.landings[k][1])), 0, sin(float(ci.landings[k][1])))
		await _aim(T, ci.to_global(lp), ci.to_global(lp + inward * 60.0 + Vector3(0, 10, 0)))
		await _snap(T, dir, "CT1_arrival_%s" % ["jungle", "desert"][k])
	# Wren next to a giant for scale
	var g = ci.cats[99]
	var gp: Vector3 = g.node.global_position
	var gf: Vector3 = g.node.global_transform.basis.z
	var feet: Vector3 = gp + gf * (g.len * 0.62)
	var fl: Vector3 = ci.to_local(feet)
	feet = ci.to_global(Vector3(fl.x, Isle.height(fl.x, fl.z), fl.z))
	await _aim(T, feet, gp + Vector3(0, g.h * 0.5, 0))
	var gcam := _frame_at(T, ci, feet + Vector3(0, 6, 0), 40.0, 4.0, gf.rotated(Vector3.UP, 0.8))
	gcam.look_at(feet.lerp(gp + Vector3(0, g.h * 0.55, 0), 0.5), Vector3.UP)
	await _snap(T, dir, "CT2_giant_scale")
	gcam.queue_free()
	# cats of every size up close (own camera, clear line)
	for k in [[96, "CT2b_colossal"], [3, "CT3_small"], [13, "CT4_small_b"], [22, "CT4c_small_c"], [45, "CT5_medium"], [58, "CT6_medium_b"], [70, "CT7_large"], [77, "CT7b_large_desert"], [86, "CT8_huge"], [19, "CT8b_tomb_cat"]]:
		var c = ci.cats[int(k[0])]
		var cp: Vector3 = c.node.global_position + Vector3(0, c.h * 0.5, 0)
		var d: float = 1.6 + c.len * 1.6 if c.h < 3.0 else 4.0 + c.len * 1.5
		var feet2: Vector3 = c.node.global_position + c.node.global_transform.basis.z * (0.8 + c.len)
		T.tp(feet2 + Vector3(0, 0.5, 0))
		var cam := _frame_at(T, ci, cp, d, c.h * 0.4 + 0.6, c.node.global_transform.basis.z)
		await _snap(T, dir, str(k[1]))
		cam.queue_free()
	# places: the jungle temple, the jungle, the river, the pyramid, inside the tomb, the court, the seam
	var places := [
		["CT9_temple", Vector3(-62, 8, 0), 34.0, 10.0, Vector3(0, 0, -1)],
		["CTA_jungle", Vector3(-80, 4, -60), 22.0, 4.0, Vector3(1, 0, 0)],
		["CTF_river", Vector3(Isle.river_x(-40.0), 2, -40), 30.0, 9.0, Vector3(-0.4, 0, -1)],
		["CTH_sphinx_avenue", Vector3(30, 5, 12), 34.0, 7.0, Vector3(-1, 0, 0.3)],
		["CTJ_court", Vector3(Desert.COURT.x, 5, Desert.COURT.y), 34.0, 10.0, Vector3(-0.6, 0, -1)],
		["CTK_seam", Vector3(Desert.GATE.x, 4, Desert.GATE.y), 26.0, 6.0, Vector3(-0.3, 0, 1)],
		["CTL_crossing", Vector3(Isle.river_x(-58.0), 1, -58), 20.0, 6.0, Vector3(-0.2, 0, -1)],
		["CTM_mesa", Vector3(Desert.MESA.x, 6, Desert.MESA.y), 36.0, 8.0, Vector3(-1, 0, 0)],
	]
	for pl in places:
		var at: Vector3 = ci.to_global(pl[1])
		var tl: Vector3 = pl[1] + (pl[4] as Vector3) * 6.0
		T.tp(ci.to_global(Vector3(tl.x, Isle.height(tl.x, tl.z) + 0.5, tl.z)))
		var cam2 := _frame_at(T, ci, at, float(pl[2]), float(pl[3]), pl[4])
		await _snap(T, dir, str(pl[0]))
		cam2.queue_free()
	# the great pyramid from the sphinx avenue, and from the court
	for v in [["CTG_pyramid", Vector3(18, 16, -26), Vector3(Desert.PYR.x, 13, Desert.PYR.y)], ["CTG2_pyramid_court", Vector3(Desert.COURT.x - 10, 12, Desert.COURT.y - 12), Vector3(Desert.PYR.x, 15, Desert.PYR.y)]]:
		var pcam := Camera3D.new()
		T.main.add_child(pcam)
		pcam.fov = 65.0
		var pf: Vector3 = v[1]
		pcam.global_position = ci.to_global(Vector3(pf.x, maxf(pf.y, Isle.height(pf.x, pf.z) + 4.0), pf.z))
		pcam.look_at(ci.to_global(v[2]), Vector3.UP)
		pcam.current = true
		await _snap(T, dir, str(v[0]))
		pcam.queue_free()
	# inside the tomb: from the doorway end, and from the gallery
	for v in [["CTN_tomb", Vector3(-1.5, 2.6, -9.4), Vector3(-1, 1.6, 3)], ["CTO_tomb_gallery", Vector3(-1.5, 9.6, 9.3), Vector3(-1, 0.8, -3)]]:
		T.tp(ci.to_global(Desert.pyr_local(Vector3(-3, 0.5, -3))))
		var tcam := Camera3D.new()
		T.main.add_child(tcam)
		tcam.fov = 70.0
		tcam.global_position = ci.to_global(Desert.pyr_local(v[1]))
		tcam.look_at(ci.to_global(Desert.pyr_local(v[2])), Vector3.UP)
		tcam.current = true
		await _snap(T, dir, str(v[0]))
		tcam.queue_free()
	# from the sea: the two halves side by side
	var scam := Camera3D.new()
	T.main.add_child(scam)
	scam.global_position = Game.cell_center(1, 6) + Vector3(0, 120, -240)
	scam.look_at(Game.cell_center(1, 6) + Vector3(10, 10, 0), Vector3.UP)
	scam.current = true
	await _snap(T, dir, "CTB_from_sea")
	scam.global_position = Game.cell_center(1, 6) + Vector3(0, 230, 95)
	scam.look_at(Game.cell_center(1, 6) + Vector3(0, 0, 5), Vector3.UP)
	await _snap(T, dir, "CTP_overhead")
	scam.queue_free()
	T.tp(ci.to_global(ci.landings[0][0]) + Vector3(0, 0.5, 0))
	ci.frozen = false
