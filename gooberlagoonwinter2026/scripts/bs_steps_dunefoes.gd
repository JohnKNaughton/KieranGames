extends RefCounted
## DUNEFOES test steps (scenes/bs_test.tscn -- --steps=dunefoes):
## every desert kind spawns, is hittable, dies and scores; the shield pings fast shots and
## lets slow hits through (+ the tip popup and the fizzle safety net); a pea-only solo hero
## beats a shield goon by bonking; trout swarms surface; flyers keep out of the HUD band;
## the worm sign warns, then chomps with NO damage, and a hop dodges it.
## Screenshots (drop --headless): -- --bsshot=<dir> --only=dune

const KINDS := ["shield_goon", "shield_trooper", "sand_trout", "spice_cultist", "harvester_drone", "thopter_goon"]


static func _host(main: Node) -> Node:
	var m = main.get("mission")
	return m if m is Node else main


static func _ground(main: Node, x: float, fb: float) -> float:
	var m = main.get("mission")
	if m != null and m.has_method("ground_y"):
		return float(m.ground_y(x))
	return fb


static func _clear(main: Node) -> void:
	for e in main.get_tree().get_nodes_in_group("bs_enemy"):
		if e.has_method("die"):
			e.die(null, true)


## Screenshot-only: a desert floor + a dune wall over the sandbox, to check contrast on sand.
static func _sand_stage(main: Node, x: float, gy: float) -> Node3D:
	var root := Node3D.new()
	root.name = "DuneShotStage"
	_host(main).add_child(root)
	for row in [[Vector3(x, gy - 0.24, -1.9), Vector3(120, 0.42, 3.7), Color("e9c47c")], [Vector3(x, gy + 2.0, -7), Vector3(140, 6.0, 1), Color("f2d08a")], [Vector3(x - 8, gy + 0.4, -3.5), Vector3(14, 1.6, 1), Color("d9a75c")]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = row[1]
		mi.mesh = bm
		var m := StandardMaterial3D.new()
		m.albedo_color = row[2]
		mi.material_override = m
		root.add_child(mi)
		mi.global_position = row[0]
	return root


static func _score(main: Node) -> int:
	var s := 0
	for p in main.get("players"):
		if is_instance_valid(p) and p.get("score") != null:
			s += int(p.score)
	return s


static func run(t) -> void:
	var main: Node = t.main
	var E = load("res://scripts/bs_enemies.gd")
	var D = load("res://scripts/bs_dune_foe.gd")
	var all: Dictionary = E.all_kinds()
	for k in KINDS:
		t.ok(all.has(k) and str(all[k]["biome"]) == "desert" and all[k].has("blurb"), "dune: %s is in the catalog (desert)" % k)
	t.ok(E.kinds_for("desert").size() >= 6, "dune: kinds_for(desert) has the roster")
	# the slow/fast rule
	for fk in ["pea", "laser", "spread", "pistol"]:
		t.ok(not D.is_slow(fk), "dune: %s is FAST (pings off shields)" % fk)
	for sk in ["slug", "heavy", "melee", "boom", "goo", "flame", "rocket", "crush", "peck", "chomp", "test"]:
		t.ok(D.is_slow(sk), "dune: %s is SLOW (gets through)" % sk)
	await t.start(1, "easy", 0)
	main.god = true
	await t.wait_phys(2)
	_clear(main)
	var sr: Rect2 = main.screen_rect()
	var hero: Node3D = t.player(0)
	var x0 := sr.get_center().x
	var gy := _ground(main, x0 + 4.0, sr.position.y + 2.0)
	var at := Vector3(x0 + 4.0, gy, 0)

	# --- screenshots: the lineup on the beach sand, then a live skirmish
	if t.shooting:
		var _sand := _sand_stage(main, x0, gy)
		await t.wait_phys(150)    # let the mission card clear
		var shown: Array = []
		for i in KINDS.size():
			var kk: String = KINDS[i]
			var px := sr.position.x + 5.0 + i * (sr.size.x - 8.0) / float(KINDS.size())
			var py := _ground(main, px, gy) + (4.0 if str(all[kk].get("anchor", "feet")) == "center" else 0.0)
			shown.append(E.spawn(kk, Vector3(px, py, 0), {"awake": true, "passive": true, "parent": _host(main), "swarm": 1}))
		await t.wait_phys(70)
		for e0 in shown:
			if is_instance_valid(e0) and str(e0.ai) == "trout":
				e0.state = "chase"     # up out of the sand for the picture
				e0.body.position.y = 0.0
				e0.hidden_box = false
		await t.wait_phys(4)
		await t.shot("dune_lineup")
		_clear(main)
		await t.wait_phys(14)
		var live: Array = []
		for i in KINDS.size():
			var kk2: String = KINDS[i]
			var px2 := sr.position.x + sr.size.x * (0.45 + 0.09 * i)
			var py2 := _ground(main, px2, gy) + (5.0 if str(all[kk2].get("anchor", "feet")) == "center" else 0.0)
			live.append(E.spawn(kk2, Vector3(px2, py2, 0), {"awake": true, "parent": _host(main), "hp": 999.0}))
		await t.wait_phys(100)
		await t.shot("dune_fight")
		for e1 in live:
			if is_instance_valid(e1):
				e1.die(null, true)
		await t.wait_phys(14)
		# a hero pinging a shield goon: the bubble flashes and the tip pops
		var sg: Node3D = E.spawn("shield_goon", Vector3(hero.global_position.x + 5.0, hero.global_position.y, 0), {"awake": true, "passive": true, "parent": _host(main)})
		await t.wait_phys(3)
		for i in 4:
			sg.bs_hit(1.0, sg.center() + Vector3(-1, 0, 0), "pea", hero)
			await t.wait_phys(4)
		await t.shot("dune_shield_ping")
		main.remove_meta("dune_shield_tip")
		_clear(main)
		await t.wait_phys(14)

	# --- every kind: spawn, hittable, dies (slow hits), scores, cleaned up
	for k in KINDS:
		var y := at.y + (3.0 if str(all[k].get("anchor", "feet")) == "center" else 0.0)
		var e: Node3D = E.spawn(k, Vector3(at.x, y, 0), {"awake": true, "passive": true, "parent": _host(main), "swarm": 1})
		await t.wait_phys(3)
		var ok_tree: bool = is_instance_valid(e) and e.is_inside_tree()
		t.ok(ok_tree and e.is_in_group("bs_hittable") and e.is_in_group("bs_enemy") and int(e.team) == 1, "dune: %s spawns hittable (team 1)" % k)
		if not ok_tree:
			continue
		if str(e.ai) == "trout":
			e.state = "chase"
			e.hidden_box = false
			e.body.position.y = 0.0
		t.ok(e.bs_box().size.x > 0.2, "dune: %s has a hit box" % k)
		var s0 := _score(main)
		var n := 0
		while is_instance_valid(e) and e.alive and n < 100:
			e.bs_hit(1.0, e.global_position + Vector3(-1, 0.5, 0), "melee", hero)
			n += 1
		t.ok(is_instance_valid(e) and not e.alive, "dune: %s dies" % k)
		t.ok(_score(main) > s0, "dune: %s scores" % k)
		await t.wait_phys(14)
		t.ok(not is_instance_valid(e), "dune: %s cleaned up" % k)
	main.remove_meta("dune_shield_tip")

	# --- the shield: fast pings off, slow gets through, the tip shows once
	var g: Node3D = E.spawn("shield_goon", at, {"awake": true, "passive": true, "parent": _host(main)})
	await t.wait_phys(3)
	t.ok(bool(g.shield_on), "shield: the goon's bubble is up")
	t.ok(float(g.touch_dmg) == 0.0, "shield: walking into the bubble never hurts")
	var hp0: float = g.hp
	for fk2 in ["pea", "laser", "spread", "pea"]:
		g.bs_hit(1.0, g.center() + Vector3(-1, 0, 0), fk2, hero)
	t.ok(float(g.hp) == hp0 and g.alive, "shield: pea/laser/spread bounce off (no damage)")
	var hs: float = g.hp
	g.bs_hit(1.0, g.center(), "slug", hero)
	t.ok(float(g.hp) < hs, "shield: Heavy Slopper slugs punch through")
	t.ok(int(g.deflects) == 4, "shield: 4 deflects counted (%d)" % int(g.deflects))
	t.ok(main.has_meta("dune_shield_tip"), "shield: the first hero hit shows THE SLOW SHOT GETS THROUGH!")
	g.bs_hit(4.0, g.center(), "melee", hero)
	t.ok(not g.alive, "shield: one bonk pops a shield goon")
	var tr: Node3D = E.spawn("shield_trooper", at, {"awake": true, "passive": true, "parent": _host(main)})
	await t.wait_phys(3)
	var h1: float = tr.hp
	tr.bs_hit(8.0 * 0.5, tr.center(), "boom", hero)
	t.ok(float(tr.hp) < h1, "shield: a goo blast gets through")
	var h2: float = tr.hp
	tr.bs_hit(1.0, tr.center(), "flame", hero)
	t.ok(float(tr.hp) < h2, "shield: flame (slow) gets through")
	var h3: float = tr.hp
	tr.bs_hit(1.0, tr.center(), "crush", null)
	t.ok(float(tr.hp) < h3, "shield: a ride ram gets through")
	# the safety net: enough pings and the bubble fizzles, then fast shots work
	var soak := int(all["shield_trooper"]["soak"])
	for i in soak:
		tr.bs_hit(1.0, tr.center() + Vector3(-1, 0, 0), "pea", hero)
	t.ok(not bool(tr.shield_on), "shield: %d pings fizzle the bubble (safety net)" % soak)
	var h4: float = tr.hp
	tr.bs_hit(1.0, tr.center(), "pea", hero)
	t.ok(float(tr.hp) < h4, "shield: with the bubble down, peas hurt")
	var back: bool = await t.wait_until(func(): return not is_instance_valid(tr) or bool(tr.shield_on), 400)
	t.ok(back, "shield: the bubble comes back after a few seconds")
	_clear(main)
	await t.wait_phys(14)

	# --- a solo pea-shooter hero beats a shield goon for real: walk up and bonk
	main.god = true
	var hx := hero.global_position.x
	var sg2: Node3D = E.spawn("shield_goon", Vector3(hx + 1.6, _ground(main, hx + 1.6, hero.global_position.y), 0), {"awake": true, "passive": true, "parent": _host(main), "speed_mul": 0.0})
	await t.wait_phys(10)
	t.ok(str(hero.weapon) == "pistol", "solo: the hero only has the pea shooter")
	t.hold(0, "right", true)
	var dead := false
	for i in 60:
		t.press(0, "fire", 2)
		await t.wait_phys(6)
		if not is_instance_valid(sg2) or not sg2.alive:
			dead = true
			break
	t.hold(0, "right", false)
	t.ok(dead, "solo: walking up and pressing fire bonks a shield goon flat")
	_clear(main)
	await t.wait_phys(14)

	# --- trout swarm: comes in a group, surfaces, nibbles, killable
	var before: int = main.get_tree().get_nodes_in_group("bs_enemy").size()
	E.spawn("sand_trout", Vector3(hero.global_position.x + 7.0, _ground(main, hero.global_position.x + 7.0, gy), 0), {"awake": true, "parent": _host(main), "swarm": 4})
	await t.wait_phys(3)
	var trouts: Array = []
	for e2 in main.get_tree().get_nodes_in_group("bs_enemy"):
		if str(e2.get("kind")) == "sand_trout":
			trouts.append(e2)
	t.ok(trouts.size() == 4 and main.get_tree().get_nodes_in_group("bs_enemy").size() == before + 4, "trout: swarm 4 spawns 4 (%d)" % trouts.size())
	var up: bool = await t.wait_until(func():
		for q in trouts:
			if is_instance_valid(q) and not q.hidden_box:
				return true
		return false, 360)
	t.ok(up, "trout: they pop out of the sand within ~6 s")
	for q in trouts:
		if is_instance_valid(q):
			q.hidden_box = false
			q.bs_hit(1.0, q.global_position, "pea", hero)
	await t.wait_phys(2)
	var left := 0
	for q in trouts:
		if is_instance_valid(q) and q.alive:
			left += 1
	t.ok(left == 0, "trout: one pea each pops them")
	await t.wait_phys(14)

	# --- trout bites are capped: one per surfacing, one anywhere per ~0.75 s
	var hp_t := hero.global_position
	var ta: Node3D = E.spawn("sand_trout", hp_t, {"awake": true, "passive": true, "parent": _host(main), "swarm": 1})
	var tb: Node3D = E.spawn("sand_trout", hp_t + Vector3(0.1, 0, 0), {"awake": true, "passive": true, "parent": _host(main), "swarm": 1})
	await t.wait_phys(2)
	for q2 in [ta, tb]:
		q2.state = "chase"
		q2.st = 0.0
		q2.hidden_box = false
		q2.contact = true
		q2.body.position.y = 0.0
		q2.global_position = hero.global_position
	hero.invuln = 0.0
	D._bite_f = -100000
	await t.wait_phys(3)
	t.ok(int(ta._bit) + int(tb._bit) == 1, "trout: two trout on one hero -> only one bite lands")
	_clear(main)
	await t.wait_phys(14)

	# --- flyers keep out of the top HUD band
	var top := sr.end.y - sr.size.y * 0.19
	var fl: Array = []
	for fk3 in ["harvester_drone", "thopter_goon"]:
		fl.append(E.spawn(fk3, Vector3(hero.global_position.x + 6.0, sr.end.y - 0.6, 0), {"awake": true, "passive": true, "parent": _host(main)}))
	await t.wait_phys(150)
	for f in fl:
		if is_instance_valid(f):
			var sr2: Rect2 = main.screen_rect()
			var top2 := sr2.end.y - sr2.size.y * 0.19
			t.ok(f.bs_box().end.y <= top2 + 0.6, "flyer: %s eases under the HUD band" % f.kind)
	# the drone scoops (dips) and comes back
	var hd: Node3D = fl[0]
	if is_instance_valid(hd):
		var dipped: bool = await t.wait_until(func(): return not is_instance_valid(hd) or str(hd.state) == "scoop", 500)
		t.ok(dipped, "harvester: it dips to scoop spice")
	_clear(main)
	await t.wait_phys(14)

	# --- harvester drone fairness: low hover, harmless scoop, a locked + marked aim, dodgeable
	main.god = false
	var hx2 := hero.global_position.x
	var gy2 := _ground(main, hx2, hero.global_position.y)
	var dr: Node3D = E.spawn("harvester_drone", Vector3(hx2 + 6.0, gy2 + 10.0, 0), {"awake": true, "parent": _host(main)})
	await t.wait_phys(3)
	t.ok(float(dr.home.y) <= gy2 + 6.7, "drone: hovers low enough to shoot back (home %.1f m over the sand)" % (float(dr.home.y) - gy2))
	t.ok(float(dr.touch_dmg) == 0.0, "drone: bumping it / its scoop never hurts")
	D._volley_f = -100000
	dr.cd = 0.0
	var aimed: bool = await t.wait_until(func(): return not is_instance_valid(dr) or str(dr.state) == "aim", 400)
	t.ok(aimed and is_instance_valid(dr), "drone: it takes aim before shooting")
	await t.wait_phys(2)
	t.ok(is_instance_valid(dr) and dr._aim_line != null and dr._aim_line.visible, "drone: the aim line marks where the shots go")
	var hp_d: int = int(hero.hp)
	t.hold(0, "left", true)       # a human sees the line and steps out of it
	var n_aim := 0
	while is_instance_valid(dr) and str(dr.state) == "aim" and n_aim < 200:
		await t.wait_phys(1)
		n_aim += 1
	t.ok(n_aim >= 40, "drone: the telegraph lasts >= 0.66 s (%d frames)" % n_aim)
	await t.wait_phys(25)
	t.hold(0, "left", false)
	await t.wait_phys(80)
	t.ok(int(hero.hp) == hp_d, "drone: stepping out of the marked line dodges the volley (hp %d -> %d)" % [hp_d, int(hero.hp)])
	t.ok(not is_instance_valid(dr) or not dr._aim_line.visible, "drone: the aim line goes away after the volley")
	# ...and it IS a threat: a hero who stands in the line gets hit
	if is_instance_valid(dr):
		hero.invuln = 0.0
		var hp_s: int = int(hero.hp)
		D._volley_f = -100000
		dr.cd = 0.0
		await t.wait_until(func(): return not is_instance_valid(dr) or str(dr.state) == "aim", 400)
		await t.wait_until(func(): return not is_instance_valid(dr) or str(dr.state) == "hover", 200)
		await t.wait_phys(90)
		t.ok(int(hero.hp) < hp_s, "drone: standing in the marked line gets you hit (hp %d -> %d)" % [hp_s, int(hero.hp)])
	main.god = true
	_clear(main)
	await t.wait_phys(14)

	# --- worm sign: warning, then a chomp that tosses but never hurts; a hop dodges
	main.god = false
	var WS = load("res://scripts/bs_worm_sign.gd")
	var ws: Node3D = WS.new()
	_host(main).add_child(ws)
	var px3 := hero.global_position.x
	ws.setup([Vector2(px3 - 200.0, px3 + 200.0)], {"fill": 0.8})
	var hp_before: int = int(hero.hp)
	var lives_before = hero.get("lives")
	t.hold(0, "right", true)
	var warned: bool = await t.wait_until(func(): return ws._m.has(hero) and float(ws._m[hero]["warn"]) >= 0.0, 400)
	t.hold(0, "right", false)
	t.ok(warned, "worm: walking on open sand raises WORM SIGN (warning first)")
	t.ok(ws.chomps == 0, "worm: no chomp during the warning")
	if t.shooting:
		await t.wait_phys(20)
		await t.shot("dune_worm_warn")
	var chomped: bool = await t.wait_until(func(): return ws.chomps > 0, 200)
	t.ok(chomped, "worm: standing on the sand after the warning gets you chomped")
	await t.wait_phys(4)
	t.ok(hero.alive and int(hero.hp) == hp_before and hero.get("lives") == lives_before, "worm: the chomp never hurts (hp %d -> %d)" % [hp_before, int(hero.hp)])
	t.ok(hero.velocity.y > 2.0 or not hero.on_ground, "worm: the chomp tosses the hero")
	if t.shooting:
		await t.shot("dune_worm_chomp")
	await t.wait_until(func(): return hero.on_ground, 300)
	await t.wait_phys(80)
	# dodge: walk till the warning, then hop
	t.hold(0, "right", true)
	await t.wait_until(func(): return ws._m.has(hero) and float(ws._m[hero]["warn"]) >= 0.0, 400)
	t.hold(0, "right", false)
	var c0: int = ws.chomps
	t.press(0, "jump", 10)
	await t.wait_phys(110)
	t.ok(ws.chomps == c0 and ws.dodges >= 1, "worm: hopping during the warning dodges the chomp")
	# reaching a rock during the warning (here: the sand range moves away) is safe too
	await t.wait_until(func(): return hero.on_ground, 300)
	t.hold(0, "right", true)
	await t.wait_until(func(): return ws._m.has(hero) and float(ws._m[hero]["warn"]) >= 0.0, 400)
	t.hold(0, "right", false)
	var d0: int = ws.dodges
	var keep: Array = ws.ranges
	ws.ranges = []
	await t.wait_phys(4)
	ws.ranges = keep
	await t.wait_phys(100)
	t.ok(ws.chomps == c0 and ws.dodges == d0 + 1, "worm: stepping onto rock during the warning is safe")
	# a hero who ignores it and just keeps running gets chomped (the ripple locks on)
	t.hold(0, "right", true)
	var ran: bool = await t.wait_until(func(): return ws.chomps > c0, 500)
	t.hold(0, "right", false)
	t.ok(ran, "worm: running without hopping does NOT escape: chomp")
	t.ok(hero.alive and int(hero.hp) == hp_before, "worm: still no damage")
	t.ok(ws.warnings > ws.chomps, "worm: every chomp came after a warning (%d warnings, %d chomps)" % [ws.warnings, ws.chomps])
	t.ok(hero.alive, "worm: hero still up after it all")
	ws.queue_free()
	_clear(main)
	await t.wait_phys(10)

	# --- QA6 F-1: one trout never downs a bunched squad (4 heroes, arcade = any hit downs)
	await t.start(4, "arcade", 0)
	main.god = false
	await t.wait_phys(2)
	_clear(main)
	var p0: Node3D = t.player(0)
	for i in 4:
		t.put(i, p0.global_position + Vector3(0.2 * i, 0, 0))
	await t.wait_phys(2)
	var up0: int = main.living_players().size()
	var tq: Node3D = E.spawn("sand_trout", p0.global_position + Vector3(0.3, 0, 0), {"awake": true, "passive": true, "parent": _host(main), "swarm": 1})
	await t.wait_phys(2)
	t.ok(float(tq.touch_dmg) == 0.0, "trout: touch_dmg 0 (heroes' own touch check can't bypass the limiter)")
	tq.state = "chase"
	tq.st = 0.0
	tq.hidden_box = false
	tq.contact = true
	tq.body.position.y = 0.0
	D._bite_f = -100000
	for i in 4:
		t.player(i).invuln = 0.0
	await t.wait_phys(30)
	var downs: int = up0 - main.living_players().size()
	t.ok(downs <= 1, "trout: one trout on 4 bunched heroes downs at most 1 (%d)" % downs)
	_clear(main)
	await t.wait_phys(10)
	# --- screenshots in the REAL desert biome (D1, mission id 8)
	if t.shooting and ResourceLoader.exists("res://scripts/bs_m8.gd"):
		await t.start(1, "easy", 8)
		main.god = true
		await t.wait_phys(160)
		_clear(main)
		var sr8: Rect2 = main.screen_rect()
		var gy8 := _ground(main, sr8.get_center().x, sr8.position.y + 2.0)
		var shown8: Array = []
		for i in KINDS.size():
			var k8: String = KINDS[i]
			var px8 := sr8.position.x + 5.0 + i * (sr8.size.x - 8.0) / float(KINDS.size())
			var py8 := _ground(main, px8, gy8) + (4.0 if str(all[k8].get("anchor", "feet")) == "center" else 0.0)
			shown8.append(E.spawn(k8, Vector3(px8, py8, 0), {"awake": true, "passive": true, "parent": _host(main), "swarm": 1}))
		await t.wait_phys(60)
		for e8 in shown8:
			if is_instance_valid(e8) and str(e8.ai) == "trout":
				e8.state = "chase"
				e8.body.position.y = 0.0
				e8.hidden_box = false
		await t.wait_phys(4)
		await t.shot("dune_d1_lineup")
		_clear(main)
		await t.wait_phys(14)
	load("res://scripts/bs_dune_models.gd").clear_cache()
