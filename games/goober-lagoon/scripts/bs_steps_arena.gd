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


static func _inside(q) -> bool:
	var g: Vector3 = (q as Node3D).global_position
	return g.x > -1.5 and g.x < 31.5 and g.y > -6.0 and g.y < 40.0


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
		# 1 player: the setup screen fills the free slots with 3 BOTs
		sh._open_lobby(0)
		sh.brawl_lobby = true
		sh._on_lobby_done(_party(main, 1), "easy")
		await t.wait_phys(2)
		var bs = main.get_tree().get_first_node_in_group("bs_brawl")
		t.ok(bs != null and bs.state == "setup" and int(bs.bots) == 3, "brawl lobby: 1 player opens the setup screen with 3 BOTs")
		if bs != null:
			await t.wait_phys(30)
			await t.shot("arena_0_setup")
			# pads: ↓↓↓ to START, ✕
			for k3 in 3:
				bs.pads.press(100, "down")
				await t.wait_phys(4)
			t.ok(bs.setup_sel == 3, "setup: ↓↓↓ reaches START (%d)" % bs.setup_sel)
			bs.pads.press(100, "ok")
			t.ok(await _wait_round(t, bs), "setup: ✕ on START builds the round")
			var nb := 0
			var tags := true
			for q in main.players:
				if q.get_node_or_null("Bot") != null:
					nb += 1
					tags = tags and str((q.get("tag") as Label3D).text).begins_with("BOT %d" % (int(q.slot) + 1))
			t.ok(main.players.size() == 4 and nb == 3 and tags, "1 player + 3 BOTs, tagged BOT 2 / BOT 3 / BOT 4 by slot (%d heroes, %d bots)" % [main.players.size(), nb])
			t.ok(str(bs._tag(1)) == "BOT 2", "scoreboard names a BOT by slot (%s)" % str(bs._tag(1)))
			t.ok(int(bs.win_target()) == 10, "brawl: 4 heroes play to 10 (%d)" % int(bs.win_target()))
			t.ok(main.players[0].get_node_or_null("Bot") == null and str((main.players[0].get("tag") as Label3D).text).begins_with("P1"), "the human keeps the P1 tag, no bot on them")
			await t.wait_until(func(): return bs.state == "play", 300)
			await t.wait_phys(90)
			await t.shot("arena_0b_bots_tags")
			bs._shutdown()
			await t.wait_phys(2)
			var left := 0
			for q in main.players:
				if is_instance_valid(q) and q.get_node_or_null("Bot") != null:
					left += 1
			t.ok(left == 0 and not bool(main.brawl), "leaving the brawl frees the bots (%d left)" % left)
		# 2 players: setup with no bots by default
		sh._open_lobby(0)
		sh.brawl_lobby = true
		sh._on_lobby_done(_party(main, 2), "easy")
		var b0 = main.get_tree().get_first_node_in_group("bs_brawl")
		t.ok(b0 != null and b0.state == "setup" and int(b0.bots) == 0, "brawl lobby: 2 players open the setup screen, 0 bots")
		if b0 != null:
			b0.setup_change("bots", 1)
			t.ok(int(b0.bots) == 1, "setup: + BOT adds one (%d)" % int(b0.bots))
			b0.setup_change("bots", 1)
			b0.setup_change("bots", 1)
			t.ok(int(b0.bots) == 0, "setup: bots wrap 0..2 for 2 players (%d)" % int(b0.bots))
			b0.setup_change("mode", 1)
			t.ok(b0.mode == "potato", "setup: mode steps to HOT POTATO")
			b0.setup_change("mode", -1)
			b0.begin()
			await _wait_round(t, b0)
			t.ok(str(sh.state) == "run" and main.players.size() == 2, "title flow: brawl running with 2 heroes (state %s)" % str(sh.state))
			t.ok(b0.mode == "brawl" and int(b0.win_target()) == 6, "brawl: 2 heroes play to 6 bonks (%d)" % int(b0.win_target()))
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
	# P1 shoots P2 on the floor (between PILLOW FORT's two steps)
	p1.global_position = Vector3(11.5, 0.3, 0)
	p2.global_position = Vector3(16.5, 0.3, 0)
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
	p1.global_position = Vector3(11.5, 0.3, 0)
	p2.global_position = Vector3(15.5, 0.3, 0)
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

	# ---------------------------------------------------------------- AGAIN
	b.choose("again")
	await t.wait_phys(2)
	t.ok(b.state == "intro" and int(b.bonks.get(0, 0)) == 0, "brawl: AGAIN resets the round in place")
	b._shutdown()
	await t.wait_phys(2)

	# ---------------------------------------------------------------- HOT POTATO (2 heroes)
	b = Brawl.start(main, _party(main, 2), 0, false, "potato")
	t.ok(await _wait_round(t, b), "potato: round builds")
	t.ok(float(main.brawl_dmg) == 0.0, "potato: shots don't hurt (brawl_dmg 0)")
	t.ok(int(b.win_target()) == 3, "potato: 2 heroes play to 3 points (%d)" % int(b.win_target()))
	await t.wait_until(func(): return b.state == "play", 300)
	var got: bool = await t.wait_until(func(): return b.holder != null, 200)
	t.ok(got and b.fuse > 8.0 and b.fuse <= 14.0, "potato: someone gets the goo bomb (fuse %.1f)" % b.fuse)
	var h0 = b.holder
	var other = main.players[0] if h0 == main.players[1] else main.players[1]
	h0.global_position = Vector3(10, 0.3, 0)
	other.global_position = Vector3(20, 0.3, 0)
	await t.wait_phys(70)
	await t.shot("arena_p_potato")
	var bomb = b.get("_bomb")
	t.ok(bomb != null and (bomb as Node3D).visible and absf((bomb as Node3D).global_position.x - h0.global_position.x) < 0.8, "potato: the bomb rides on the holder")
	var htxt := str((h0.tag as Label3D).text)
	var otxt := str((other.tag as Label3D).text)
	t.ok(htxt.contains("●") and not otxt.contains("●"), "potato: the holder's tag carries the fuse (%s / %s)" % [htxt.replace("\n", " "), otxt.replace("\n", " ")])
	var hot: Node3D = (bomb as Node).get_node_or_null("HotRing")
	t.ok(hot != null and hot.is_visible_in_tree() and absf(hot.global_position.x - h0.global_position.x) < 0.3 and hot.global_position.y < h0.global_position.y + 0.3, "potato: a hot ring flashes on the floor under the holder")
	# shots shove, never hurt
	other.invuln = 0.0
	h0.invuln = 0.0
	var hp_o: int = other.hp
	h0.global_position = Vector3(14, 0.3, 0)
	h0.facing = 1
	t.hold(int(h0.slot), "fire", true)
	await t.wait_phys(40)
	t.hold(int(h0.slot), "fire", false)
	t.ok(other.hp == hp_o and other.alive, "potato: shots don't hurt (%d -> %d)" % [hp_o, other.hp])
	# touch passes it
	b.fuse = 20.0
	other.global_position = h0.global_position + Vector3(0.4, 0, 0)
	var passed: bool = await t.wait_until(func(): return b.holder == other, 120)
	t.ok(passed, "potato: touching someone passes the bomb")
	# the fuse runs out: the holder pops, the other scores
	other.global_position = Vector3(6, 0.3, 0)
	h0.global_position = Vector3(24, 0.3, 0)
	await t.wait_phys(5)
	var sc0 := int(b.bonks.get(int(h0.slot), 0))
	b.fuse = 0.05
	await t.wait_phys(8)
	t.ok(not other.alive and int(b.bonks.get(int(h0.slot), 0)) == sc0 + 1 and b.pops == 1, "potato: at 0 the holder pops and the others score (%s)" % str(b.bonks))
	await t.wait_phys(4)
	await t.shot("arena_q_splat")
	var re: bool = await t.wait_until(func(): return other.alive and b.holder != null, 400)
	t.ok(re, "potato: the popped hero comes back and a new bomb is handed out")
	b._shutdown()
	await t.wait_phys(2)

	# ---------------------------------------------------------------- KING OF THE SLOP HILL (2 heroes)
	b = Brawl.start(main, _party(main, 2), 0, false, "hill")
	t.ok(await _wait_round(t, b), "hill: round builds")
	await t.wait_until(func(): return b.state == "play", 300)
	var hr: Rect2 = b.hill_rect()
	var k1 = main.players[0]
	var k2 = main.players[1]
	k1.global_position = Vector3(hr.get_center().x, hr.position.y + 0.3, 0)
	k2.global_position = Vector3(hr.get_center().x + 9.0 if hr.get_center().x < 15.0 else hr.get_center().x - 9.0, 0.3, 0)
	await t.wait_phys(60 * 3 + 20)
	t.ok(int(b.bonks.get(0, 0)) >= 2 and int(b.bonks.get(1, 0)) == 0, "hill: alone in the zone scores ~1/s (%s)" % str(b.bonks))
	var hcol: Color = b._hill_mat.get_shader_parameter("col")
	t.ok(hcol.is_equal_approx(Color(k1.color.r, k1.color.g, k1.color.b)), "hill: the glowing pad takes the holder's colour (%s vs %s)" % [str(hcol), str(k1.color)])
	var hl: Label3D = b._hill.get_node("Label")
	t.ok(hl.global_position.y < hr.position.y, "hill: the HILL word sits on the pad's front edge, under every hero's feet and tag (word %.1f, floor %.1f)" % [hl.global_position.y, hr.position.y])
	# QA3 C5: the round timer fades while a hero is behind it
	var cam3d: Camera3D = main.get_viewport().get_camera_3d()
	var ksp: Vector2 = cam3d.unproject_position(k1.global_position + Vector3(0, 0.8, 0))
	var vs3: Vector2 = main.get_viewport().get_visible_rect().size
	t.ok(b.timer_blocked(Rect2(ksp - Vector2(30, 30), Vector2(60, 60)), vs3) and not b.timer_blocked(Rect2(4, vs3.y - 8, 6, 6), vs3), "timer: a hero behind the timer box fades it, an empty corner doesn't")
	t.ok(int(b.win_target()) == 15, "hill: first to 15 (%d)" % int(b.win_target()))
	await t.shot("arena_r_hill")
	var before := int(b.bonks.get(0, 0))
	k2.global_position = k1.global_position + Vector3(1.0, 0, 0)
	await t.wait_phys(60 * 2)
	t.ok(int(b.bonks.get(0, 0)) <= before + 1 and int(b.bonks.get(1, 0)) == 0 and b._hill_owner == -2, "hill: contested scores nothing (%s)" % str(b.bonks))
	await t.shot("arena_s_contested")
	b._hill_t = 0.01
	await t.wait_phys(3)
	t.ok(b.hill_rect() != hr, "hill: the hill moves every 20 s")
	b._shutdown()
	await t.wait_phys(2)

	# ---------------------------------------------------------------- 4 BOTs play real rounds
	for spec in [["brawl", 0], ["potato", 1], ["hill", 3]]:
		var md: String = spec[0]
		b = Brawl.start(main, [], int(spec[1]), false, md, 4)
		t.ok(await _wait_round(t, b), "bots: %s round on arena %d builds" % [md, int(spec[1])])
		var nb2 := 0
		for q in main.players:
			if q.get_node_or_null("Bot") != null:
				nb2 += 1
		t.ok(main.players.size() == 4 and nb2 == 4, "bots: 4 BOTs (%d heroes)" % main.players.size())
		var frames := 0
		var outside := 0
		var maxtop := 0
		while b.state != "over" and b.state != "awards" and frames < 60 * 130:   # 90 s + hitstop (wall-clock: ~15-20 frames a hit headless)
			await t.wait_phys(1)
			frames += 1
			if frames % 60 == 0 and b.state == "play":
				for q in main.players:
					if q.alive and not _inside(q):
						outside += 1
			if frames == 60 * 25:
				await t.shot("arena_t_bots_" + md)
		var total := 0
		for k in b.bonks:
			total += int(b.bonks[k])
		t.ok(b.state == "over" or b.state == "awards", "bots: the %s round ends (%.0f s, score %s, kos %s, pops %d)" % [md, frames / 60.0, str(b.bonks), str(b.kos), b.pops])
		t.ok(total > 0, "bots: somebody scores in %s (%d)" % [md, total])
		t.ok(outside == 0, "bots: everyone stays in the arena (%d outside samples)" % outside)
		if md == "potato":
			t.ok(b.pops >= 1, "bots: the potato pops at least once (%d)" % b.pops)
		if md != "hill":
			b._shutdown()
			await t.wait_phys(2)
	var A_ok := ResourceLoader.exists("res://scripts/bs_awards.gd")
	if A_ok:
		t.ok(b.state == "awards" and b.podium != null, "round over: AWARDS' brawl podium comes first")
		await t.wait_phys(150)
		await t.shot("arena_f0_awards")
		for f3 in 80:
			if b.state == "over":
				break
			b.pads.press(-1, "ok")
			await t.wait_phys(8)
		t.ok(b.state == "over" and b.podium == null, "podium: ✕ brings up the scoreboard (BOTs only: keyboard)")
	await t.wait_phys(70)
	await t.shot("arena_f_scoreboard")
	t.ok(bool(main.paused) and b.winners.size() >= 1, "round over: arena frozen, winner(s) %s" % str(b.winners))
	# scoreboard: ↓ ✕ = NEW ARENA
	b.pads.press(-1, "down")
	await t.wait_phys(3)
	b.pads.press(-1, "ok")
	await t.wait_phys(3)
	t.ok(b.arena == 4, "scoreboard: ↓ ✕ picks NEW ARENA (%d)" % b.arena)
	# SUNKEN BALLROOM: the flood rises and drains; bots keep playing
	t.ok(await _wait_round(t, b), "brawl: arena 4 builds")
	var lo := 99.0
	var hi := -99.0
	var outside2 := 0
	var shot_hi := false
	var wet := false
	for f4 in 60 * 25:
		await t.wait_phys(1)
		var fy: float = float(main.mission.get("flood_y"))
		lo = minf(lo, fy)
		hi = maxf(hi, fy)
		if fy > 1.0 and main.medium_at(Vector3(15, fy - 0.6, 0)) == "water" and main.medium_at(Vector3(15, fy + 0.6, 0)) == "air":
			wet = true
		if not shot_hi and fy > 4.0:
			shot_hi = true
			await t.shot("arena_k_flood")
		if f4 % 60 == 0 and b.state == "play":
			for q in main.players:
				if q.alive and not _inside(q):
					outside2 += 1
	t.ok(lo < 0.0 and hi > 3.0, "ballroom: the flood rises and drains (%.1f .. %.1f)" % [lo, hi])
	t.ok(wet, "ballroom: the flood is swimmable water")
	t.ok(outside2 == 0, "ballroom: bots stay in (%d outside samples)" % outside2)
	# ↓↓ MODE: back to the setup screen
	b.end_round()
	b._close_podium()
	b.state = "over"
	b._over_t = 2.0
	b.menu_sel = 0
	b.pads.press(-1, "down")
	await t.wait_phys(3)
	b.pads.press(-1, "down")
	await t.wait_phys(3)
	b.pads.press(-1, "ok")
	await t.wait_phys(3)
	t.ok(b.state == "setup", "scoreboard: MODE opens the setup screen (%s)" % b.state)
	b.setup_change("arena", -1)
	t.ok(b.arena == 3, "setup: arena steps back to RING STATION")
	b.begin()
	t.ok(await _wait_round(t, b), "brawl: arena 3 builds from setup")
	t.ok(main.medium_at(Vector3(15, 8, 0)) == "space" and main.medium_at(Vector3(15, 1, 0)) == "air", "station: zero-g band up top, air on the deck")
	await t.wait_until(func(): return b.state == "play", 300)
	await t.wait_phys(60 * 8)
	await t.shot("arena_j_station")
	var out3 := 0
	var top3 := -99.0
	for f5 in 60 * 12:
		await t.wait_phys(1)
		for q in main.players:
			if q.alive:
				top3 = maxf(top3, (q as Node3D).global_position.y)
		if f5 % 60 == 0:
			for q in main.players:
				if q.alive and not _inside(q):
					out3 += 1
	t.ok(out3 == 0 and b.state != "build", "station: 20 s of bots, everyone inside (%d)" % out3)
	t.ok(top3 < 12.6, "station: the roof keeps zero-g heroes on screen (top y %.1f)" % top3)
	# the other arenas build and get a look
	for ai in [1, 2]:
		b.end_round()
		b._close_podium()
		b.arena = ai - 1
		b.choose("new")
		var built: bool = await _wait_round(t, b)
		t.ok(built and b.arena == ai, "brawl: arena %d builds" % ai)
		await t.wait_until(func(): return b.state == "play", 300)
		await t.wait_phys(60 * 4)
		await t.shot("arena_g_arena%d" % ai)
		if ai == 1:
			# QA3 C5: a hero down in BUBBLE ROOFTOPS' alley, right behind the timer box: it fades
			var ah = main.players[0]
			await t.wait_until(func(): return ah.alive, 300)
			ah.invuln = 6.0   # (the BOTs are bonking away meanwhile)
			var amin := 1.0
			for f2 in 24:   # held there (the goo net bounces; the camera drifts with the other heroes)
				ah.global_position = Vector3(15.0, -2.6, 0)
				ah.velocity = Vector3.ZERO
				await t.wait_phys(1)
				amin = minf(amin, float(b.timer_a))
			# (headless runs use a square 1600x1600 root with a 16:9 camera, so the alley isn't
			# behind the bottom strip there: the pixel check only means something in a window)
			var headless := DisplayServer.get_name() == "headless"
			t.ok(headless or amin < 0.5, "timer: fades while a hero is down in the Rooftops alley behind it (lowest a %.2f, hero alive %s at %s)" % [amin, str(ah.alive), str(ah.global_position)])
			await t.shot("arena_g1b_alley_timer")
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
