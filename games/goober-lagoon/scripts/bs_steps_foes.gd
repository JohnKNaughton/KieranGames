extends RefCounted
## FOES test steps for CORE's harness (scenes/bs_test.tscn -- --steps=foes):
##   static func run(t)  -> every kind spawns, is hittable, dies and scores;
##                          shooters shoot; every boss can be beaten and emits defeated.
## Also a standalone stage that needs no CORE main (a tiny stand-in main is built):
##   scenes/bs_foe_lineup.tscn -- --foeshot=<dir> [--only=lineup|boss|fight]
##   scenes/bs_foe_lineup.tscn -- --foetest      (the same run(t) against the stand-in,
##                                               plus a pistol-only boss fight sim)

const BOSSES := ["bathysphere", "angler", "gantry", "station_eye", "moon_worm", "slop_itself", "true"]


static func _E():
	return load("res://scripts/bs_enemies.gd")


static func _score(main: Node) -> int:
	var s := 0
	var pl = main.get("players")
	if pl is Array:
		for p in pl:
			if is_instance_valid(p) and p.get("score") != null:
				s += int(p.score)
	var st = main.get("score_total")
	if st != null:
		s += int(st)
	return s


static func _host(main: Node) -> Node:
	var m = main.get("mission")
	return m if m is Node else main


static func _spot(main: Node) -> Vector3:
	var r: Rect2 = main.screen_rect() if main.has_method("screen_rect") else Rect2(-15, -2, 30, 17)
	var gy := r.position.y + 2.0
	var m = main.get("mission")
	var x := r.get_center().x + 4.0
	if m != null and m.has_method("ground_y"):
		gy = float(m.ground_y(x))
	return Vector3(x, gy, 0)


static func _clear_foes(main: Node) -> void:
	for e in main.get_tree().get_nodes_in_group("bs_enemy"):
		if e.has_method("die"):
			e.die(null, true)
	for b in main.get_tree().get_nodes_in_group("bs_boss"):
		b.queue_free()


static func run(t) -> void:
	var main: Node = t.main
	var E = _E()
	var kinds: Array = E.KINDS.keys()
	t.ok(kinds.size() >= 20, "foes: %d enemy kinds (>= 20)" % kinds.size())
	for b in ["beach", "city", "trench", "launch", "station", "moon", "core"]:
		t.ok(E.kinds_for(b).size() >= 3, "foes: biome %s has >= 3 kinds" % b)
	for k in kinds:
		var row: Dictionary = E.KINDS[k]
		t.ok(row.has("biome") and row.has("hp") and row.has("score") and row.has("blurb") and row.has("size"), "foes: %s row complete" % k)
	if t.has_method("start"):
		await t.start(1, "easy", 0)
	if main.get("god") != null:
		main.god = true
	await t.wait_phys(2)
	_clear_foes(main)
	# --- a lineup screenshot of a few kinds in the real game view
	if t.get("shooting") == true:
		var E2 = _E()
		var sr: Rect2 = main.screen_rect()
		var sel := ["slop_crab", "goon_grunt", "goon_bazooka", "slop_tank", "slophead", "deco_bot", "waiter_bot", "slop_gull"]
		var x0 := sr.position.x + 6.0
		var spot0 := _spot(main)
		var shown: Array = []
		for i in sel.size():
			var kk: String = sel[i]
			var px := x0 + i * (sr.size.x - 8.0) / float(sel.size())
			var py := spot0.y
			if str(E2.KINDS[kk].get("anchor", "feet")) == "center":
				py += 4.0
			shown.append(E2.spawn(kk, Vector3(px, py, 0), {"awake": true, "passive": true, "parent": _host(main)}))
		await t.wait_phys(40)
		await t.shot("foes_lineup_beach_city")
		for e0 in shown:
			if is_instance_valid(e0):
				e0.queue_free()
		await t.wait_phys(2)
		# a live skirmish: they move and shoot (god mode keeps the hero up)
		var mix := ["goon_grunt", "slop_crab", "deco_bot", "jet_goon", "slop_gull", "turret_nest"]
		var live: Array = []
		for i in mix.size():
			var kk2: String = mix[i]
			var py2 := spot0.y + (5.0 if str(E2.KINDS[kk2].get("anchor", "feet")) == "center" else 0.0)
			live.append(E2.spawn(kk2, Vector3(sr.position.x + sr.size.x * (0.45 + 0.09 * i), py2, 0), {"awake": true, "parent": _host(main), "hp": 999.0}))
		await t.wait_phys(150)
		await t.shot("foes_fight")
		for e1 in live:
			if is_instance_valid(e1):
				e1.die(null, true)
		await t.wait_phys(20)
	# --- every kind: spawn, hittable, dies, scores
	var at := _spot(main)
	for k in kinds:
		var e: Node3D = E.spawn(k, at + Vector3(0, 1.5 if str(E.KINDS[k].get("anchor", "feet")) == "center" else 0.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
		await t.wait_phys(3)
		var ok_tree: bool = is_instance_valid(e) and e.is_inside_tree()
		t.ok(ok_tree and e.is_in_group("bs_hittable") and e.is_in_group("bs_enemy") and int(e.team) == 1, "foes: %s spawns hittable (team 1)" % k)
		if not ok_tree:
			continue
		if str(e.ai) == "worm":
			e.state = "up"
			e.hidden_box = false
			e.body.position.y = 0.0
		var r: Rect2 = e.bs_box()
		t.ok(r.size.x > 0.2 and r.size.y > 0.2, "foes: %s has a hit box" % k)
		var s0 := _score(main)
		var hp0: float = e.hp
		e.bs_hit(1.0, e.global_position + Vector3(-1, 0.5, 0), "pea", null)
		t.ok(float(e.hp) < hp0 and e.alive, "foes: %s takes a hit" % k)
		var n := 0
		while is_instance_valid(e) and e.alive and n < 200:
			e.bs_hit(1.0, e.global_position + Vector3(-1, 0.5, 0), "pea", null)
			n += 1
		t.ok(is_instance_valid(e) and not e.alive, "foes: %s dies" % k)
		t.ok(_score(main) > s0, "foes: %s scores" % k)
		await t.wait_phys(12)
		t.ok(not is_instance_valid(e), "foes: %s cleaned up after the pop" % k)
	# splits
	for e2 in main.get_tree().get_nodes_in_group("bs_enemy"):
		if e2.get("kind") == "slop_blob":
			e2.die(null, true)
	await t.wait_phys(12)
	# --- walkers spread apart instead of stacking in one spot
	var pile: Array = []
	for i in 6:
		pile.append(E.spawn("goon_grunt", at + Vector3(0.01 * i, 0.5, 0), {"awake": true, "passive": true, "speed_mul": 0.0, "hp": 999.0, "parent": _host(main)}))
	await t.wait_phys(90)
	var xs: Array = []
	for e5 in pile:
		if is_instance_valid(e5):
			xs.append(float(e5.global_position.x))
	xs.sort()
	var gap := 99.0
	for i in range(1, xs.size()):
		gap = minf(gap, float(xs[i]) - float(xs[i - 1]))
	t.ok(xs.size() == 6 and gap > 0.45, "foes: a pile of 6 walkers spreads out (min gap %.2f m)" % gap)
	for e5 in pile:
		if is_instance_valid(e5):
			e5.die(null, true)
	await t.wait_phys(12)
	# --- shooters shoot (bullets appear), a lobber lobs, a mine blows up
	var bl = main.get("bullets")
	for k2 in ["goon_grunt", "deco_bot", "turret_nest", "waiter_bot", "laser_drone"]:
		var tgt: Node3D = main.nearest_player(at) if main.has_method("nearest_player") else null
		var p := (tgt.global_position if tgt else at) + Vector3(6.0, 0, 0)
		var anc := str(E.KINDS[k2].get("anchor", "feet"))
		if anc == "center":
			p.y += 2.0
		var sh: Node3D = E.spawn(k2, p, {"awake": true, "parent": _host(main), "hp": 999.0})
		var c0: int = bl.hits_total if bl != null else 0
		var fired := false
		var shots := [0]
		if bl != null:
			fired = await t.wait_until(func(): return is_instance_valid(sh) and bl.count() > 0, 600)
		t.ok(fired, "foes: %s shoots" % k2)
		if is_instance_valid(sh):
			sh.die(null, true)
		await t.wait_phys(30)
		if bl != null and bl.has_method("clear"):
			bl.clear()
	await _air(t, main)
	await _elites(t, main)
	# --- bosses
	for id in BOSSES:
		var path := "res://scripts/bs_boss_%s.gd" % id
		if not ResourceLoader.exists(path):
			continue
		var r2: Rect2 = main.screen_rect() if main.has_method("screen_rect") else Rect2(-15, -2, 30, 17)
		var gy := r2.position.y + 1.0
		var m = main.get("mission")
		if m != null and m.has_method("ground_y"):
			gy = float(m.ground_y(r2.get_center().x))
		var arena := Rect2(r2.position.x, gy, r2.size.x, r2.size.y)
		var boss: Node3D = load(path).new()
		var got := [false]
		boss.defeated.connect(func(): got[0] = true)
		# prebuild (CORE builds bosses behind the MISSION card): hidden, asleep, unhittable
		boss.prebuild(arena)
		await t.wait_phys(3)
		var sleeping: bool = boss.is_inside_tree() and not boss.visible and not boss.is_in_group("bs_boss") and boss.state == "intro"
		for pp in boss.parts:
			sleeping = sleeping and not pp.is_in_group("bs_hittable")
		t.ok(sleeping and not boss.parts.is_empty(), "foes: boss %s prebuilds hidden + unhittable" % id)
		boss.setup(arena)
		t.ok(boss.is_inside_tree() and boss.visible and boss.is_in_group("bs_boss") and boss.parts[0].is_in_group("bs_hittable"), "foes: boss %s set up (wakes from prebuild)" % id)
		await t.wait_until(func(): return boss.state != "intro", 600)
		# contact: plain touching is a harmless bump; only telegraphed attack states hurt
		await t.wait_phys(2)
		var plain_ok := true
		for pp in boss.parts:
			if is_instance_valid(pp) and pp.touch and boss.state in ["fight", "walk", "track", "drift", "swim", "lurk", "rear"]:
				plain_ok = plain_ok and float(pp.touch_dmg) == 0.0
		t.ok(plain_ok, "foes: boss %s plain contact does no damage (state %s)" % [id, boss.state])
		var harm_ok := true
		var s_keep: String = boss.state
		var st_keep: float = boss.st
		boss.st = 5.0   # past any wind-up (QA4: the Bathysphere's legs only hurt once the stomp is airborne)
		for key in boss.harm_states:
			var hs = boss.harm_states[key]
			for pp in boss.parts:
				if is_instance_valid(pp) and str(pp.part_id).rstrip("0123456789") == key:
					if hs is Array:
						boss.state = str(hs[0])
					harm_ok = harm_ok and boss.is_harmful(pp)
		boss.state = s_keep
		boss.st = st_keep
		t.ok(harm_ok, "foes: boss %s attack parts hurt during their telegraphed attacks" % id)
		# bump on a stand-in body (the real hero's own physics may be mid-anything)
		var probe := CharacterBody3D.new()
		probe.collision_layer = 0
		probe.collision_mask = 0
		probe.set_physics_process(false)
		_host(main).add_child(probe)
		probe.global_position = Vector3(arena.position.x + 2.0, arena.position.y, 0)
		boss.bump(probe, Rect2(probe.global_position.x + 0.5, probe.global_position.y, 2.0, 2.0))
		var hv: Vector3 = probe.velocity
		t.ok(hv.x < -1.0 and hv.y > 1.0, "foes: boss %s bump shoves the hero away (v %s)" % [id, str(hv)])
		probe.queue_free()
		t.ok(boss.max_hp > 50.0 and not boss.parts.is_empty(), "foes: boss %s has hp and hit parts" % id)
		await t.wait_phys(120)
		await t.shot("foes_boss_%s_p0" % id)
		var hp0b: float = boss.hp
		boss.damage(boss.max_hp * 0.4)
		t.ok(boss.hp < hp0b and boss.phase >= 1, "foes: boss %s takes damage and changes phase" % id)
		await t.wait_phys(150)
		await t.shot("foes_boss_%s_p1" % id)
		# the killing blow lands on a breakable part (regression: it used to heal to 1 hp)
		var brk: Node3D = null
		for pp in boss.parts:
			if is_instance_valid(pp) and pp.alive and float(pp.hp) > 0.0:
				brk = pp
		if brk != null:
			boss.hp = 0.5
			brk.bs_hit(float(brk.hp) + 1.0, brk.global_position, "pea", null)
		else:
			boss.damage(boss.max_hp)
		var done: bool = await t.wait_until(func(): return got[0], 900)
		t.ok(done, "foes: boss %s defeated -> emits defeated" % id)
		await t.wait_phys(60)
		for e3 in main.get_tree().get_nodes_in_group("bs_enemy"):
			if e3.has_method("die"):
				e3.die(null, true)
		if bl != null and bl.has_method("clear"):
			bl.clear()
		await t.wait_phys(20)
	_clear_foes(main)
	if main.get("god") != null:
		main.god = false
	load("res://scripts/bs_foe_models.gd").clear_cache()


static func _pickups(main: Node) -> int:
	return main.get_tree().get_nodes_in_group("bs_pickup").size()


static func _hero(main: Node) -> Node:
	var pl = main.get("players")
	if pl is Array and not (pl as Array).is_empty():
		return pl[0]
	return null


## SLOP+ elites + CORE enemy mods.
static func _elites(t, main: Node) -> void:
	var E = _E()
	var at := _spot(main)
	var sr: Rect2 = main.screen_rect() if main.has_method("screen_rect") else Rect2(at.x - 12, at.y - 1, 24, 14)
	var plain: Node3D = E.spawn("goon_grunt", at, {"awake": true, "passive": true, "parent": _host(main)})
	var gold: Node3D = E.spawn("goon_grunt", at + Vector3(2, 0, 0), {"awake": true, "passive": true, "parent": _host(main), "elite": true})
	await t.wait_phys(3)
	t.ok(bool(gold.elite) and not bool(plain.elite), "foes: elite opt makes an elite")
	t.ok(float(gold.max_hp) >= float(plain.max_hp) * 1.9 and float(gold.speed) > float(plain.speed) * 1.2, "foes: elite is tougher (%.0f vs %.0f hp) and faster" % [gold.max_hp, plain.max_hp])
	t.ok(int(gold.score) == int(plain.score) * 2, "foes: elite scores double")
	var crown: Node = gold.model.find_child("Crown", true, false)
	var shiny := false
	for mi in gold._meshes:
		if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay != null:
			shiny = true
	t.ok(crown != null and shiny, "foes: elite wears gold goo + a crown")
	t.ok(str(gold.elite_trick) == "burst", "foes: elite gunner gets the burst trick")
	var crab: Node3D = E.spawn("slop_crab", at + Vector3(-2, 0, 0), {"awake": true, "passive": true, "parent": _host(main), "elite": true})
	await t.wait_phys(2)
	t.ok(str(crab.elite_trick) == "hop", "foes: elite walker gets the hop trick")
	crab.die(null, true)
	var s0 := _score(main)
	gold.die(null)
	t.ok(_score(main) - s0 >= int(plain.score) * 2, "foes: elite kill pays double")
	plain.die(null, true)
	# the ring trick: an elite roller pops into a ring of slow goo balls
	var bl = main.get("bullets")
	if bl != null and bl.has_method("count"):
		bl.clear()
		var roll: Node3D = E.spawn("barrel_roller", at + Vector3(3, 0, 0), {"awake": true, "passive": true, "parent": _host(main), "elite": true})
		await t.wait_phys(2)
		t.ok(str(roll.elite_trick) == "ring", "foes: elite roller gets the ring trick")
		roll.die(null)
		t.ok(bl.count() >= 4, "foes: elite ring fires on pop (%d bullets)" % bl.count())
		bl.clear()
	# elite squadrons (the whole flight) and airships
	var sq: Array = E.squadron("swoop_jet", "sine", Vector3(sr.get_center().x, sr.get_center().y + 2.0, 0), 3, {"passive": true, "elite": true})
	var all_gold := sq.size() == 3
	for m in sq:
		all_gold = all_gold and bool(m.elite)
	t.ok(all_gold, "foes: elite squadron is all gold")
	var ship: Node3D = E.spawn("slop_blimp", Vector3(sr.get_center().x, sr.get_center().y + 3.0, 0), {"passive": true, "elite": true, "parent": _host(main)})
	await t.wait_phys(3)
	t.ok(bool(ship.elite) and float(ship.max_hp) > float(E.all_kinds()["slop_blimp"]["hp"]) * 1.4, "foes: elite airship is tougher")
	t.ok(float(ship.touch_dmg) == 0.0 and float(ship.gondola_part.touch_dmg) == 0.0, "foes: airship hull is harmless to touch")
	if t.get("shooting") == true:
		var row := ["slop_crab", "goon_bazooka", "slophead", "deco_bot", "moon_hopper"]
		for i in row.size():
			E.spawn(row[i], Vector3(sr.position.x + 4.0 + i * 2.6, at.y, 0), {"awake": true, "passive": true, "parent": _host(main), "elite": true})
		await t.wait_phys(30)
		await t.shot("foes_elites")
	_clear_foes(main)
	for m in sq:
		if is_instance_valid(m):
			m.die(null, true)
	if is_instance_valid(ship):
		ship.die(null, true)
	await t.wait_phys(20)
	# CORE mods: enemy_hp / enemy_speed / elite_chance (only where bs_main has mod())
	if main.has_method("mod") and main.get("mods") is Dictionary:
		var mods: Dictionary = main.mods
		var keep := mods.duplicate()
		mods["enemy_hp"] = 2.0
		mods["enemy_speed"] = 1.5
		var c: Node3D = E.spawn("slop_crab", at, {"awake": true, "passive": true, "parent": _host(main)})
		var row2: Dictionary = E.KINDS["slop_crab"]
		t.ok(is_equal_approx(float(c.max_hp), float(row2["hp"]) * 2.0) and is_equal_approx(float(c.speed), float(row2.get("speed", 2.0)) * 1.5), "foes: mod enemy_hp / enemy_speed honoured")
		c.die(null, true)
		mods.erase("enemy_hp")
		mods.erase("enemy_speed")
		mods["elite_chance"] = 1.0
		var c2: Node3D = E.spawn("slop_crab", at, {"awake": true, "passive": true, "parent": _host(main)})
		var c3: Node3D = E.spawn("slop_crab", at, {"awake": true, "passive": true, "parent": _host(main), "elite": false})
		t.ok(bool(c2.elite) and not bool(c3.elite), "foes: mod elite_chance rolls elites (opt elite=false wins)")
		c2.die(null, true)
		c3.die(null, true)
		main.mods = keep
		await t.wait_phys(15)
	_clear_foes(main)


## Aerial foes: every air kind, squadron patterns + wipe bonus, goons aloft, airships.
static func _air(t, main: Node) -> void:
	var E = _E()
	var all: Dictionary = E.all_kinds()
	var air: Dictionary = E.AIR_KINDS
	t.ok(E.has_method("squadron"), "air: Enemies script answers has_method(\"squadron\") (CORE's wave hook)")
	t.ok(air.size() >= 13, "air: %d aerial kinds" % air.size())
	for b in ["beach", "city", "trench", "launch", "station", "moon"]:
		var n := 0
		for k in air:
			if str(air[k]["biome"]) == b:
				n += 1
		t.ok(n >= 1 or b == "station", "air: biome %s has aerial kinds (%d)" % [b, n])
	var sr: Rect2 = main.screen_rect()
	var hero: Node = _hero(main)
	var mid := Vector3(sr.get_center().x, sr.position.y + sr.size.y * 0.6, 0)
	# --- every air kind spawns, takes hits, dies, scores
	for k in air:
		if str(air[k].get("ai", "")) == "airship":
			continue
		var e: Node3D = E.spawn(k, mid + Vector3(3, 0, 0), {"awake": true, "passive": true, "parent": _host(main)})
		await t.wait_phys(20)
		var ok_tree: bool = e != null and is_instance_valid(e) and e.is_inside_tree()
		t.ok(ok_tree and e.is_in_group("bs_hittable"), "air: %s spawns hittable" % k)
		if not ok_tree:
			continue
		var s0 := _score(main)
		var guard := 0
		while is_instance_valid(e) and e.alive and guard < 100:
			e.bs_hit(1.0, e.global_position, "pea", hero)
			guard += 1
		t.ok(is_instance_valid(e) and not e.alive and _score(main) > s0, "air: %s dies and scores" % k)
		await t.wait_phys(10)
	_clear_foes(main)
	await t.wait_phys(10)
	# --- every pattern flies in, stays on screen a while, and leaves (no stuck flyers)
	for pat in ["sine", "loop", "v", "dive", "circle"]:
		var sq: Array = E.squadron("swoop_jet", pat, mid, 4, {"passive": true})
		t.ok(sq.size() == 4, "air: squadron %s has 4 members" % pat)
		var seen := [false]
		var done: bool = await t.wait_until(func():
			for m in sq:
				if is_instance_valid(m) and main.screen_rect().has_point(Vector2(m.global_position.x, m.global_position.y)):
					seen[0] = true
			return sq.all(func(m): return not is_instance_valid(m)), 60 * 30)
		t.ok(seen[0], "air: squadron %s flies on screen" % pat)
		t.ok(done, "air: squadron %s finishes its pattern and leaves" % pat)
	# --- squadron wipe bonus (+1000 SQUADRON! and a letter drop)
	var sq2: Array = E.squadron("gull_rider", "loop", mid, 5, {"passive": true})
	await t.wait_phys(90)
	var s1 := _score(main)
	var pk0 := _pickups(main)
	for m2 in sq2:
		if is_instance_valid(m2):
			while is_instance_valid(m2) and m2.alive:
				m2.bs_hit(1.0, m2.global_position, "pea", hero)
	await t.wait_phys(5)
	t.ok(_score(main) - s1 >= 1000 + 5 * 100, "air: wiping a squadron gives the +1000 bonus (%d)" % (_score(main) - s1))
	t.ok(_pickups(main) > pk0, "air: wiping a squadron drops a letter gun")
	if t.get("shooting") == true:
		E.squadron("swoop_jet", "v", mid + Vector3(0, 1.5, 0), 5, {"passive": true})
		E.squadron("chandelier_bat", "loop", mid + Vector3(0, -2.0, 0), 5, {"passive": true})
		await t.wait_phys(170)
		await t.shot("foes_air_squadrons")
		_clear_foes(main)
		await t.wait_phys(10)
	# --- goons aloft: pop the balloon -> falls; para trooper lands and fights
	var gy := _spot(main).y
	var bg: Node3D = E.spawn("balloon_goon", Vector3(mid.x + 2, gy + 6.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
	await t.wait_phys(30)
	var lp: Node = bg.lift_part
	t.ok(lp != null and lp.is_in_group("bs_hittable"), "air: balloon is its own hit target")
	if lp:
		lp.bs_hit(5.0, lp.global_position, "pea", hero)
	t.ok(bg.state == "fall" and not bg.lift_node.visible, "air: popping the balloon drops the goon")
	var landed: bool = await t.wait_until(func(): return not is_instance_valid(bg) or not bg.alive or (bg.on_floor and bg.ai == "keep"), 600)
	t.ok(landed, "air: the balloon goon splats or lands and fights")
	var pt: Node3D = E.spawn("para_trooper", Vector3(mid.x + 4, sr.end.y - 1.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
	var opened: bool = await t.wait_until(func(): return is_instance_valid(pt) and pt.chute, 200)
	t.ok(opened, "air: the paratrooper's chute opens")
	var down: bool = await t.wait_until(func(): return is_instance_valid(pt) and pt.ai == "keep" and pt.on_floor, 900)
	t.ok(down, "air: the paratrooper lands and fights on foot")
	if t.get("shooting") == true:
		_clear_foes(main)
		var sp0 := _spot(main)
		E.spawn("balloon_goon", Vector3(sr.position.x + sr.size.x * 0.45, sp0.y + 5.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
		E.spawn("prop_goon", Vector3(sr.position.x + sr.size.x * 0.6, sp0.y + 6.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
		E.spawn("umbrella_goon", Vector3(sr.position.x + sr.size.x * 0.75, sp0.y + 9.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
		E.spawn("para_trooper", Vector3(sr.position.x + sr.size.x * 0.88, sr.end.y, 0), {"awake": true, "passive": true, "parent": _host(main)})
		E.spawn("jet_goon", Vector3(sr.position.x + sr.size.x * 0.3, sp0.y + 7.0, 0), {"awake": true, "passive": true, "parent": _host(main)})
		await t.wait_phys(80)
		await t.shot("foes_air_goons")
	_clear_foes(main)
	await t.wait_phys(10)
	# --- airships: cross the screen, drop stuff, lose engines, crash
	for ak in ["slop_blimp", "goon_carrier", "moon_mothership"]:
		var a: Node3D = E.spawn(ak, Vector3(sr.end.x, sr.position.y + sr.size.y * 0.72, 0), {"awake": true, "parent": _host(main)})
		var entered: bool = await t.wait_until(func(): return is_instance_valid(a) and main.screen_rect().has_point(Vector2(a.global_position.x, a.global_position.y)), 900)
		t.ok(entered, "air: %s crosses onto the screen" % ak)
		await t.wait_phys(200)
		if t.get("shooting") == true:
			await t.shot("foes_air_%s" % ak)
		if not is_instance_valid(a):
			t.ok(false, "air: %s still alive mid-screen" % ak)
			continue
		var ep: Node = a.eng_parts[0]
		ep.bs_hit(float(ep.hp) + 0.5, ep.global_position, "pea", hero)
		t.ok(int(a.engines_lost) == 1, "air: %s loses an engine" % ak)
		var s2 := _score(main)
		var got := [false]
		a.died.connect(func(_x): got[0] = true)
		var guard2 := 0
		while is_instance_valid(a) and a.alive and guard2 < 400:
			a.bs_hit(2.0, a.global_position, "pea", hero)
			guard2 += 1
		var gone: bool = await t.wait_until(func(): return not is_instance_valid(a), 300)
		t.ok(got[0] and gone and _score(main) > s2, "air: %s crashes and scores" % ak)
		_clear_foes(main)
		var bl = main.get("bullets")
		if bl != null and bl.has_method("clear"):
			bl.clear()
		await t.wait_phys(20)


# ======================================================================= standalone stage

class Dummy extends Node3D:
	## a stand-in hero: hittable team 0; optionally plinks pistol shots at a boss
	var team := 0
	var alive := true
	var slot := 0
	var score := 0
	var invuln := 0.0
	var hits := 0
	var main: Node
	var shoot_at: Node3D = null
	var cd := 0.0
	var dodge := true
	var vy := 0.0

	func bs_box() -> Rect2:
		return Rect2(global_position.x - 0.4, global_position.y, 0.8, 1.7)

	func bs_hit(_d: float, _at: Vector3, _k: String, _f: Node) -> void:
		if invuln > 0.0:
			return
		hits += 1
		invuln = 1.0

	func _physics_process(dt: float) -> void:
		invuln = maxf(0.0, invuln - dt)
		# hop now and then (jumps shockwaves sometimes, like a real kid would)
		if dodge:
			if global_position.y <= 0.001 and randf() < 0.02:
				vy = 9.0
			vy -= 26.0 * dt
			global_position.y = maxf(0.0, global_position.y + vy * dt)
		if shoot_at == null or not is_instance_valid(shoot_at) or main == null:
			return
		cd -= dt
		if cd <= 0.0:
			cd = 0.15   # Pea Shooter rate
			var parts: Array = shoot_at.get("parts")
			var tgt := shoot_at.global_position + Vector3(0, 2, 0)
			# aim at the weak point half the time, wherever otherwise (a so-so aimer)
			if parts and randf() < 0.5:
				var p: Node3D = parts[randi() % parts.size()]
				if is_instance_valid(p):
					var bx: Rect2 = p.bs_box()
					if bx.size.x > 0.0:
						tgt = Vector3(bx.get_center().x, bx.get_center().y, 0)
			var from := global_position + Vector3(0.5, 1.2, 0)
			var d := (tgt - from).normalized().rotated(Vector3.BACK, randf_range(-0.08, 0.08))
			main.bullets.spawn(from, d * 30.0, "pea", 0, self)


class Stage extends Node3D:
	## a minimal bs_main stand-in (group "bs_main") so FOES can run without CORE's main
	var players: Array = []
	var party: Array = []
	var difficulty := "easy"
	var mission: Node3D
	var fx: Node3D
	var bullets: Node3D
	var hud = null
	var sfx = null
	var music = null
	var announcer = null
	var cam: Camera3D
	var paused := false
	var score_total := 0
	var shakes := 0
	var view := Rect2(-15, -1.5, 30, 17)

	func _init() -> void:
		add_to_group("bs_main")

	func screen_rect() -> Rect2:
		return view

	func nearest_player(pos: Vector3) -> Node3D:
		var best: Node3D = null
		var bd := 1e9
		for p in players:
			if is_instance_valid(p) and p.alive and p.global_position.distance_to(pos) < bd:
				bd = p.global_position.distance_to(pos)
				best = p
		return best

	func living_players() -> Array:
		return players.filter(func(p): return is_instance_valid(p) and p.alive)

	func fire(from: Vector3, dir: Vector3, kind: String, team: int, shooter: Node) -> void:
		bullets.spawn(from, dir.normalized() * 9.0, kind, team, shooter)

	func explode(at: Vector3, radius: float, dmg: float, team: int, _size: String = "m", _by: Node = null) -> void:
		fx.explosion(at, radius)
		if dmg <= 0.0:
			return
		for n in get_tree().get_nodes_in_group("bs_hittable"):
			if is_instance_valid(n) and n.get("team") != null and int(n.team) != team and n.get("alive"):
				var r: Rect2 = n.bs_box()
				if r.grow(radius).has_point(Vector2(at.x, at.y)):
					n.bs_hit(dmg, at, "boom", null)

	func add_score(_slot: int, pts: int, at = null) -> void:
		score_total += pts
		if at is Vector3:
			fx.text(at, "+%d" % pts, Color("ffd23f"))

	func shake(_a: float) -> void:
		shakes += 1

	func spawn_pickup(_kind: String, at: Vector3) -> Node3D:
		var n := Node3D.new()
		n.add_to_group("bs_pickup")
		mission.add_child(n)
		n.global_position = at
		return n

	func hitstop(_s: float) -> void:
		pass


class FakeT extends RefCounted:
	## the harness API (ok / wait_phys / wait_until / main) for standalone runs
	var main: Node
	var pass_n := 0
	var fail_n := 0

	func ok(c: bool, label: String) -> void:
		if c:
			pass_n += 1
		else:
			fail_n += 1
			print("FAIL: ", label)

	func shot(_name: String) -> void:
		pass

	func wait_phys(n: int) -> void:
		for i in n:
			await main.get_tree().physics_frame

	func wait_until(c: Callable, max_steps: int) -> bool:
		for i in max_steps:
			if c.call():
				return true
			await main.get_tree().physics_frame
		return bool(c.call())


static func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return ""


static func _has_arg(a: String) -> bool:
	return a in OS.get_cmdline_user_args()


static func build_stage(root: Node3D) -> Node3D:
	var st: Node3D = Stage.new()
	st.name = "FoeStage"
	root.add_child(st)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("7fc4d8")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.78, 0.85)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	st.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	st.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 35.0
	st.add_child(cam)
	cam.look_at_from_position(Vector3(0, 6.5, 48.0), Vector3(0, 6.0, 0))
	cam.current = true
	st.cam = cam
	var m := Node3D.new()
	m.name = "Mission"
	st.add_child(m)
	st.mission = m
	# ground (layer 1)
	var g := StaticBody3D.new()
	g.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(400, 2, 6)
	cs.shape = bx
	g.add_child(cs)
	g.position = Vector3(0, -1, 0)
	var gm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(400, 2, 6)
	gm.mesh = bm
	gm.material_override = load("res://scripts/toon.gd").mat(Color("e8d39a"))
	g.add_child(gm)
	m.add_child(g)
	st.fx = load("res://scripts/bs_fx.gd").new()
	st.fx.set("main", st)
	st.add_child(st.fx)
	st.bullets = load("res://scripts/bs_bullets.gd").new()
	st.bullets.set("main", st)
	st.add_child(st.bullets)
	return st


static func lineup_main(root: Node3D) -> void:
	var st: Node3D = build_stage(root)
	var dir := _arg("--foeshot=")
	var only := _arg("--only=")
	await root.get_tree().physics_frame
	if _has_arg("--foetest"):
		await _standalone_tests(st)
		load("res://scripts/bs_foe_models.gd").clear_cache()
		root.get_tree().quit()
		return
	if only == "" or only.begins_with("lineup"):
		await _lineup(st, dir)
	if only == "" or only.begins_with("boss"):
		for id in BOSSES:
			if ResourceLoader.exists("res://scripts/bs_boss_%s.gd" % id) and (only == "" or only == "boss" or only == "boss_" + id):
				await _boss_shot(st, id, dir)
	load("res://scripts/bs_foe_models.gd").clear_cache()
	root.get_tree().quit()


static func _snap(st: Node3D, dir: String, nm: String) -> void:
	if dir == "":
		return
	DirAccess.make_dir_recursive_absolute(dir)
	for b in st.get_tree().get_nodes_in_group("bs_boss"):
		print("  boss at ", b.global_position, " state ", b.state)
	await RenderingServer.frame_post_draw
	var img := st.get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(nm + ".png"))
	print("shot ", nm)


static func _lineup(st: Node3D, dir: String) -> void:
	var E = _E()
	var kinds: Array = E.KINDS.keys()
	var per := 9
	var foes: Array = []
	for i in kinds.size():
		var k: String = kinds[i]
		var row := i / per
		var col := i % per
		var x := -13.0 + col * 3.3
		var y := 0.0 + (2 - row) * 4.6
		var anc := str(E.KINDS[k].get("anchor", "feet"))
		var p := Vector3(x, y, 0)
		if anc == "center":
			p.y += 1.0
		var o := {"awake": true, "passive": true, "parent": st.mission, "facing": -1}
		if anc == "hang":
			o["ceil_y"] = y + 2.2
		var e: Node3D = E.spawn(k, p, o)
		foes.append(e)
		var l := Label3D.new()
		l.text = k
		l.font_size = 40
		l.pixel_size = 0.01
		l.outline_size = 10
		l.position = Vector3(x, y - 0.45, 1.5)
		st.mission.add_child(l)
	st.cam.position = Vector3(0, 6.5, 44.0)
	st.cam.look_at(Vector3(0, 6.0, 0))
	await st.get_tree().physics_frame
	await st.get_tree().physics_frame
	for e in foes:
		if is_instance_valid(e):
			if str(e.ai) == "worm":
				e.body.position.y = 0.0
			e._animate(0.016)
			e.set_physics_process(false)
	await st.get_tree().process_frame
	await st.get_tree().process_frame
	await _snap(st, dir, "foes_lineup")
	# close-ups (3 rows) for readability
	for r in 3:
		st.cam.position = Vector3(0, 7.0 - r * 4.6 + 1.0, 30.0)
		st.cam.look_at(Vector3(0, (2 - r) * 4.6 + 1.0, 0))
		await st.get_tree().process_frame
		await _snap(st, dir, "foes_row%d" % r)
	for e in foes:
		if is_instance_valid(e):
			e.queue_free()
	for c in st.mission.get_children():
		if c is Label3D:
			c.queue_free()
	await st.get_tree().process_frame


static func _boss_shot(st: Node3D, id: String, dir: String) -> void:
	var dummy: Node3D = Dummy.new()
	dummy.main = st
	dummy.dodge = false
	st.mission.add_child(dummy)
	dummy.global_position = Vector3(-10, 0, 0)
	st.players = [dummy]
	st.cam.position = Vector3(0, 7.5, 28.0)
	st.cam.look_at(Vector3(0, 7.0, 0))
	var boss: Node3D = load("res://scripts/bs_boss_%s.gd" % id).new()
	st.mission.add_child(boss)
	boss.setup(Rect2(-15, 0, 30, 17))
	for i in 260:
		await st.get_tree().physics_frame
	await _snap(st, dir, "boss_%s_p0" % id)
	boss.damage(boss.max_hp * 0.45)
	for i in 150:
		await st.get_tree().physics_frame
	await _snap(st, dir, "boss_%s_p1" % id)
	boss.damage(boss.max_hp * 0.3)
	for i in 200:
		await st.get_tree().physics_frame
	await _snap(st, dir, "boss_%s_p2" % id)
	if id == "true":
		# the big set pieces, posed: sniff window, the big spoon, the glove sweep, the stir
		dummy.global_position = Vector3(-4, 0, 0)
		for pose in [["sniff", 70], ["spoon", 95], ["crumble", 110], ["stir", 130], ["eyescream", 75], ["slam", 66]]:
			boss.go(str(pose[0]))
			for i in int(pose[1]):
				await st.get_tree().physics_frame
			await _snap(st, dir, "boss_true_%s" % str(pose[0]))
			st.bullets.clear()
		dummy.global_position = Vector3(-10, 0, 0)
	boss.damage(boss.max_hp)
	for i in 160:
		await st.get_tree().physics_frame
	await _snap(st, dir, "boss_%s_boom" % id)
	await st.get_tree().create_timer(0.2).timeout
	for i in 60:
		await st.get_tree().physics_frame
	if is_instance_valid(boss):
		boss.queue_free()
	dummy.queue_free()
	st.players = []
	st.bullets.clear()
	await st.get_tree().physics_frame


static func _standalone_tests(st: Node3D) -> void:
	var t := FakeT.new()
	t.main = st
	var dummy: Node3D = Dummy.new()
	dummy.main = st
	dummy.dodge = false
	st.mission.add_child(dummy)
	dummy.global_position = Vector3(-8, 0, 0)
	st.players = [dummy]
	await run(t)
	# perf: 40 mixed foes awake on screen, shooting
	var E = _E()
	var ks: Array = E.KINDS.keys()
	var crowd: Array = []
	for i in 40:
		var k: String = ks[i % ks.size()]
		var y := 0.0 if str(E.KINDS[k].get("anchor", "feet")) == "feet" else 4.0
		crowd.append(E.spawn(k, Vector3(-12.0 + (i % 20) * 1.3, y + (i / 20) * 5.0, 0), {"awake": true, "hp": 9999.0, "parent": st.mission}))
	await t.wait_phys(30)
	var t0 := Time.get_ticks_usec()
	await t.wait_phys(120)
	var us := float(Time.get_ticks_usec() - t0) / 120.0
	print("perf: 40 foes, %.2f ms per physics frame (headless, all scripts)" % (us / 1000.0))
	t.ok(us < 8000.0, "foes: 40 foes under 8 ms per frame headless (%.2f ms)" % (us / 1000.0))
	for e in crowd:
		if is_instance_valid(e):
			e.die(null, true)
	st.bullets.clear()
	await t.wait_phys(20)
	# prebuilt bosses that never wake free cleanly (mission quit before the boss)
	for id in BOSSES:
		var pb: Node3D = load("res://scripts/bs_boss_%s.gd" % id).new()
		pb.prebuild(Rect2(-15, 0, 30, 17), st.mission)
		await t.wait_phys(2)
		pb.queue_free()
		await t.wait_phys(2)
		t.ok(not is_instance_valid(pb) and st.get_tree().get_nodes_in_group("bs_boss_part").is_empty(), "foes: prebuilt boss %s frees cleanly" % id)
	# pistol-only boss fight sim: one so-so aimer, easy mode, game-time clock
	for id in BOSSES:
		var path := "res://scripts/bs_boss_%s.gd" % id
		if not ResourceLoader.exists(path):
			continue
		dummy.hits = 0
		dummy.dodge = true
		var boss: Node3D = load(path).new()
		st.mission.add_child(boss)
		boss.setup(Rect2(-15, 0, 30, 17))
		dummy.shoot_at = boss
		var got := [false]
		boss.defeated.connect(func(): got[0] = true)
		var steps := 0
		while not got[0] and steps < 60 * 420:
			await st.get_tree().physics_frame
			steps += 1
			# the dummy stays left of the boss, like a hero would
			if is_instance_valid(boss):
				dummy.global_position.x = clampf(boss.global_position.x - 9.0, -14.0, 12.0)
		var secs := steps / 60.0
		print("boss %s: pistol sim %.1f s" % [id, secs])
		var lo := 40.0 if id != "true" else 120.0
		var hi := 200.0 if id != "true" else 330.0
		t.ok(got[0] and secs < hi and secs > lo, "foes: boss %s beatable by one pistol in %.0f-%.0f s (%.0f s)" % [id, lo, hi, secs])
		dummy.shoot_at = null
		for e in st.get_tree().get_nodes_in_group("bs_enemy"):
			if e.has_method("die"):
				e.die(null, true)
		st.bullets.clear()
		await t.wait_phys(30)
	print("==== FOES STANDALONE DONE ==== pass %d fail %d" % [t.pass_n, t.fail_n])
