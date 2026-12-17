extends RefCounted
## ARENA tests: PILLOW BRAWL (bs_brawl.gd + bs_arena.gd + CORE's brawl friendly fire).
## Run: bs_test.tscn -- --steps=arena   (add --bsshot=<dir> for screenshots)

const Brawl = preload("res://scripts/bs_brawl.gd")


static func _party(main, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append({"slot": i, "device": 100 + i, "hero": "", "color": main.SLOT_COLORS[i]})
	return out


static func _wait_round(t, b) -> bool:
	return await t.wait_until(func(): return is_instance_valid(b) and (b.state == "intro" or b.state == "play"), 1200)


static func _release_all(t) -> void:
	for k in 4:
		for key in ["left", "right", "fire", "jump", "up", "down"]:
			t.hold(k, key, false)


static func run(t) -> void:
	var main = t.main
	var sh = main.get("shell")
	if sh != null and sh.has_method("menu"):
		var ids: Array = []
		for row in sh.menu():
			ids.append(str(row[0]))
		t.ok(ids.has("brawl"), "title: has a Pillow Brawl row")
		# one player can't brawl alone: back to the lobby with a note, no brawl starts
		sh._open_lobby(0)
		sh.brawl_lobby = true
		sh._on_lobby_done(_party(main, 1), "easy")
		await t.wait_phys(2)
		t.ok(main.get_tree().get_nodes_in_group("bs_brawl").is_empty() and str(sh.state) == "lobby", "brawl lobby: 1 player stays in the lobby")
		sh._on_lobby_back()
		# 2 players from the lobby start a brawl through the title
		sh._open_lobby(0)
		sh.brawl_lobby = true
		sh._on_lobby_done(_party(main, 2), "easy")
		var b0 = main.get_tree().get_first_node_in_group("bs_brawl")
		t.ok(b0 != null, "brawl lobby: 2 players start PILLOW BRAWL")
		if b0 != null:
			await _wait_round(t, b0)
			t.ok(str(sh.state) == "run" and main.players.size() == 2, "title flow: brawl running with 2 heroes (state %s)" % str(sh.state))
			b0._shutdown()
			await t.wait_phys(2)

	# ---------------------------------------------------------------- 4 heroes, rules
	var b = Brawl.start(main, _party(main, 4), 0)
	t.ok(await _wait_round(t, b), "brawl: arena 0 builds and the round starts")
	t.ok(bool(main.brawl) and main.players.size() == 4, "brawl: friendly-fire mode on, 4 heroes")
	t.ok(int(main.players[0].max_hp) == 3, "brawl: 3 hearts each (%d)" % int(main.players[0].max_hp))
	await t.wait_until(func(): return b.state == "play", 300)
	await t.wait_phys(30)
	await t.shot("arena_a_start")
	var p1 = main.players[0]
	var p2 = main.players[1]
	var p3 = main.players[2]
	for q in main.players:
		q.invuln = 0.0
	# P1 shoots P2 on the floor
	p1.global_position = Vector3(8, 0.3, 0)
	p2.global_position = Vector3(13, 0.3, 0)
	p3.global_position = Vector3(26, 0.3, 0)
	main.players[3].global_position = Vector3(2, 0.3, 0)
	p1.facing = 1
	await t.wait_phys(10)
	p2.invuln = 0.0
	var hp0: int = p2.hp
	t.hold(0, "fire", true)
	var tinted := false
	for f in 40:
		await t.wait_phys(1)
		for d in main.bullets.b:
			if d["shooter"] == p1 and (d["col"] as Color).is_equal_approx(p1.color.lightened(0.25)):
				tinted = true
		if p2.hp < hp0:
			break
	await t.shot("arena_b_shots")
	t.hold(0, "fire", false)
	t.ok(p2.hp < hp0, "brawl: P1's shots hurt P2 (%d -> %d)" % [hp0, p2.hp])
	t.ok(tinted, "brawl: P1's shots wear P1's colour")
	t.ok(p1.hp == p1.max_hp, "brawl: your own shots never hit you")
	# KO: last hit gives the bonk
	await t.wait_until(func(): return p2.invuln <= 0.0, 200)
	p2.hp = 1
	p1.global_position = Vector3(8, 0.3, 0)
	p2.global_position = Vector3(12, 0.3, 0)
	p1.facing = 1
	t.hold(0, "fire", true)
	await t.wait_until(func(): return not p2.alive, 90)
	t.hold(0, "fire", false)
	t.ok(not p2.alive and int(b.bonks.get(0, 0)) == 1 and int(b.kos.get(1, 0)) == 1, "brawl: a KO gives the hitter +1 BONK (bonks %s kos %s)" % [str(b.bonks), str(b.kos)])
	t.ok(int(p1.score) == 1, "brawl: the HUD score shows bonks")
	t.ok(int(main.total_deaths) == 0, "brawl: KOs don't count as deaths (total_deaths %d)" % int(main.total_deaths))
	if sh != null and sh.has_method("total_deaths"):
		t.ok(int(sh.deaths) == 0, "brawl: the shell's run death count stays 0")
	await t.wait_phys(8)
	await t.shot("arena_c_poof")
	var back: bool = await t.wait_until(func(): return p2.alive, 200)
	t.ok(back and p2.invuln > 0.5, "brawl: KO'd hero pops back ~2 s later with invuln")
	var pads: Array = main.mission.pads
	var on_pad := false
	for pd in pads:
		if absf((pd as Vector3).x - p2.global_position.x) < 1.5:
			on_pad = true
	t.ok(on_pad, "brawl: respawn on a spawn pad (x %.1f)" % p2.global_position.x)
	# booms: hit others, never the bomber
	for q in main.players:
		q.invuln = 0.0
	var h3: int = p3.hp
	var h1: int = p1.hp
	main.explode(p3.global_position + Vector3(0, 1, 0), 2.0, 5.0, 0, "s", p1)
	main.explode(p1.global_position + Vector3(0, 1, 0), 2.0, 5.0, 0, "s", p1)
	t.ok(p3.hp < h3 and p1.hp == h1, "brawl: a hero's boom hits others, not the bomber")
	# crates + rides
	b._crate_t = 0.0
	await t.wait_phys(2)
	t.ok(int(b.crates_dropped) >= 1, "brawl: a weapon crate drops in")
	await t.wait_phys(30)
	await t.shot("arena_d_crate")
	var popped: bool = await t.wait_until(func(): return not main.get_tree().get_nodes_in_group("bs_pickup").is_empty(), 600)
	t.ok(popped, "brawl: the crate lands and pops a pickup")
	b._ride_t = 0.0
	await t.wait_phys(2)
	t.ok(int(b.rides_dropped) == 1, "brawl: a ride drops in")
	await t.wait_phys(60)
	var ride_ok := false
	for v in main.get_tree().get_nodes_in_group("bs_vehicle"):
		if (v as Node3D).global_position.y < 12.0 and (v as Node3D).global_position.y > -3.0:
			ride_ok = true
	t.ok(ride_ok, "brawl: the ride lands in the arena")

	# ---------------------------------------------------------------- 4 bots play a round
	b.choose("again")
	await t.wait_phys(2)
	t.ok(b.state == "intro" and int(b.bonks.get(0, 0)) == 0, "brawl: AGAIN resets the round in place")
	await t.wait_until(func(): return b.state == "play", 300)
	var frames := 0
	var stuck := 0
	var lastx := {}
	var shot_mid := false
	while b.state == "play" and frames < 60 * 100:
		_bots(t, main, frames)
		await t.wait_phys(1)
		frames += 1
		if frames % 120 == 0:
			for q in main.players:
				var k := int(q.slot)
				if q.alive and lastx.has(k) and absf(float(lastx[k]) - q.global_position.x) < 0.05 and absf(q.global_position.y) > 30.0:
					stuck += 1
				lastx[k] = q.global_position.x
		if not shot_mid and frames == 60 * 20:
			shot_mid = true
			await t.shot("arena_e_bots")
	_release_all(t)
	var total := 0
	for k in b.bonks:
		total += int(b.bonks[k])
	t.ok(b.state == "over" or b.state == "awards", "bots: a 4-bot round ends (%.0f s, bonks %s, kos %s, crates %d, rides %d)" % [frames / 60.0, str(b.bonks), str(b.kos), b.crates_dropped, b.rides_dropped])
	t.ok(total > 0, "bots: somebody bonked somebody (%d)" % total)
	t.ok(stuck == 0, "bots: nobody fell out of the arena")
	var in_arena := true
	for q in main.players:
		if q.alive and (q.global_position.x < -1.5 or q.global_position.x > 31.5 or q.global_position.y < -6.0):
			in_arena = false
	t.ok(in_arena, "bots: everyone is still inside the arena")
	var A_ok := ResourceLoader.exists("res://scripts/bs_awards.gd")
	if A_ok:
		t.ok(b.state == "awards" and b.podium != null, "round over: AWARDS' brawl podium comes first")
		await t.wait_phys(150)
		await t.shot("arena_f0_awards")
		for f3 in 80:
			if b.state == "over":
				break
			b.pads.press(100, "ok")
			await t.wait_phys(8)
		t.ok(b.state == "over" and b.podium == null, "podium: ✕ brings up the scoreboard")
	await t.wait_phys(70)
	await t.shot("arena_f_scoreboard")
	t.ok(bool(main.paused) and b.winners.size() >= 1, "round over: arena frozen, winner(s) %s" % str(b.winners))
	# the scoreboard menu takes pad input: ↓ then ✕ = NEW ARENA
	b.pads.press(101, "down")
	await t.wait_phys(3)
	b.pads.press(101, "ok")
	await t.wait_phys(3)
	t.ok(b.arena == 1, "scoreboard: ↓ ✕ picks NEW ARENA")
	t.ok(await _wait_round(t, b), "brawl: arena 1 builds")
	await t.wait_until(func(): return b.state == "play", 300)
	await t.wait_phys(40)
	await t.shot("arena_g_rooftops")
	b.end_round()
	b.choose("new")
	t.ok(await _wait_round(t, b), "brawl: arena 2 builds")
	await t.wait_until(func(): return b.state == "play", 300)
	await t.wait_phys(40)
	await t.shot("arena_h_moon")
	# a short bot scrap on each of the other arenas: nobody leaves them
	for ai in [2, 0]:
		if ai == 0:
			b.end_round()
			b.choose("new")
			await _wait_round(t, b)
			await t.wait_until(func(): return b.state == "play", 300)
		for f2 in 60 * 15:
			_bots(t, main, f2)
			await t.wait_phys(1)
		_release_all(t)
		var ok2 := true
		var where := ""
		for q in main.players:
			where += " (%.1f,%.1f)" % [q.global_position.x, q.global_position.y]
			if q.alive and (q.global_position.x < -1.5 or q.global_position.x > 31.5 or q.global_position.y < -6.0):
				ok2 = false
		t.ok(ok2 and b.state != "build", "bots: 15 s on arena %d, everyone inside (%s;%s)" % [b.arena, b.state, where])
	# BACK: campaign rules again
	b.end_round()
	b.choose("back")
	await t.wait_phys(5)
	t.ok(not bool(main.brawl) and main.get_tree().get_nodes_in_group("bs_brawl").is_empty(), "BACK: brawl mode off, manager gone")
	t.ok(main.mods.is_empty() and not bool(main.paused), "BACK: mods cleared, not paused")
	if sh != null:
		t.ok(str(sh.state) == "title", "BACK: on the title (%s)" % str(sh.state))
	# campaign untouched: heroes' shots pass through each other
	await t.start(2, "easy", 0)
	var c1 = t.player(0)
	var c2 = t.player(1)
	c1.global_position = Vector3(8, 0.5, 0)
	c2.global_position = Vector3(11, 0.5, 0)
	c1.facing = 1
	await t.wait_phys(20)
	c2.invuln = 0.0
	var ch: int = c2.hp
	t.hold(0, "fire", true)
	await t.wait_phys(30)
	t.hold(0, "fire", false)
	t.ok(c2.hp == ch, "campaign: heroes' shots don't hurt each other")


## A tiny brawl bot for every hero: chase the nearest other hero, keep firing, hop now and then.
static func _bots(t, main, f: int) -> void:
	for q in main.players:
		var k := int(q.slot)
		if not q.alive:
			continue
		var best = null
		var bd := 1e9
		for o in main.players:
			if o == q or not o.alive:
				continue
			var dd: float = (o as Node3D).global_position.distance_to((q as Node3D).global_position)
			if dd < bd:
				bd = dd
				best = o
		if best == null:
			continue
		var dx: float = best.global_position.x - q.global_position.x
		var dy: float = best.global_position.y - q.global_position.y
		var want := 1 if dx > 0.0 else -1
		var go: bool = absf(dx) > 4.0 or q.facing != want
		t.hold(k, "right", go and want > 0)
		t.hold(k, "left", go and want < 0)
		t.hold(k, "fire", true)
		if (f + k * 17) % 50 == 0 or (dy > 1.5 and (f + k * 7) % 20 == 0):
			t.press(k, "jump", 14)
