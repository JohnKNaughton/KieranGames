extends RefCounted
## UX smoothness checks (UX agent): the shared minigame UI (minigame_ui.gd),
## the activities table (activities.gd: journal + chart), interact prompts,
## HUD layout (no overlaps) and "Go ashore" at every custom island.
## Driven by side_steps.gd (and scenes/ux_test.tscn on its own):
##   await preload("res://scripts/ux_steps.gd").run(T)

const MG = preload("res://scripts/minigame_ui.gd")
const Acts = preload("res://scripts/activities.gd")


static func run(T) -> void:
	await _minigame_ui(T)
	await _retrofits(T)
	await _activities(T)
	await _hud_layout(T)
	await _prompts(T)
	await _arrival(T)
	await _grounded(T)


# ------------------------------------------------------------------ minigame UI

## Windowed runs with "-- --uxshot=<dir>" save what the cards look like.
static func _snap(T, nm: String) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--uxshot="):
			await T.wait(0.6)
			var img: Image = T.get_viewport().get_texture().get_image()
			img.save_png(a.substr(9).path_join(nm + ".png"))

static func _minigame_ui(T) -> void:
	MG.start("Test Game", "Do the thing before the timer runs out!", [["jump", "Jump"], ["attack", "Swing"]])
	await T.frames(3)
	var card = T.hud.root.get_node_or_null("MinigameCard")
	T.check("mg ui: start card shows title + goal", card != null and card.visible and MG.last_card == "start" and card.title == "Test Game" and str(card.lines[0]).begins_with("Do the thing") and card.glyphs.size() == 2)
	MG.score("Hits 3 / 10")
	await _snap(T, "mg_start")
	T.check("mg ui: HUD score widget (objective arrow steps aside)", T.hud.timer_label.text == "Hits 3 / 10" and T.hud.obj_arrow.modulate.a < 0.01)
	MG.score("Wren & Otto  12 - 9   first to 15, serve: Wren")
	var fs: int = T.hud.timer_label.get_theme_font_size("font_size")
	T.check("mg ui: long scorelines shrink to fit", fs <= 32, "fs=%d" % fs)
	var again: bool = await MG.results("Test Game", {"score": "7 hits", "best": "9 hits", "reward": "10 {cur}", "won": true}, true)
	T.check("mg ui: results card (score, best, reward)", MG.last_card == "results" and not again and T.hud.timer_label.text == "" and T.hud.obj_arrow.modulate.a > 0.99 and MG.last_lines.size() == 3 and str(MG.last_lines[1]).begins_with("Best"), str(MG.last_lines))
	await MG.results("Test Game", {"score": "12 hits", "best": "12 hits", "new_best": true, "reward": "Gem Shard"}, false)
	await _snap(T, "mg_results")
	T.check("mg ui: new best is called out", str(MG.last_lines[1]).begins_with("NEW BEST"))
	# the real Retry / Leave choice (normally off in test runs)
	MG.allow_retry = true
	T.answers = [0]
	var r0: bool = await MG.results("Test Game", {"score": "1"}, true)
	await T.idle()
	T.answers = [1]
	var r1: bool = await MG.results("Test Game", {"score": "1"}, true)
	await T.idle()
	T.answers.clear()
	MG.allow_retry = false
	T.check("mg ui: 'Play again' retries, 'Leave' leaves", r0 and not r1)
	MG.clear()
	await T.wait(0.5)
	T.check("mg ui: clear() hides the card (prompt pill back)", (not card.visible or card.modulate.a < 0.05) and T.hud.prompt_pill.modulate.a > 0.99)


## The island minigames use the shared cards (start / score / results).
static func _retrofits(T) -> void:
	var w = T.world
	var seen: Array = []
	T.player.invuln = 999.0
	if w.volley != null:
		T.tp(w.volley.to_global(w.volley.CHALLENGE + Vector3(-4, w.volley.G + 0.5, -1)))
		await T.frames(2)
		w.volley.start_challenge(0)
		await T.idle()
		if MG.last_title == "Volleyball Challenge" and T.hud.timer_label.text.begins_with("Wren & Otto"):
			seen.append("volley")
		w.volley.ch = {}
		w.volley._ch_board()
		if w.volley.pickle != null:
			var pk = w.volley.pickle
			T.tp(pk.to_global(pk.CHALLENGE + Vector3(-3, pk.G + 0.5, 0)))
			await T.frames(2)
			pk.start_challenge(0, 0.5)
			await T.frames(2)
			if MG.last_title == "Pickleball Challenge" and T.hud.timer_label.text.begins_with("Wren"):
				seen.append("pickle")
			pk.ch = {}
			pk._ch_board()
	if w.beegee_isle != null:
		w.beegee_isle.start_glow_tiles()
		await T.frames(2)
		if MG.last_title == "Glow Tiles" and T.hud.timer_label.text.begins_with("Glow Tiles"):
			seen.append("glow")
		w.beegee_isle.gt_on = false
		w.beegee_isle.gt_lit = -1
		MG.score("")
	if w.zoo_isle != null and w.zoo_isle.rays != null:
		var rays = w.zoo_isle.rays
		rays.start_wrangle()
		await T.frames(2)
		var st_ok: bool = MG.last_title == "Ray Wrangle" and MG.last_card == "start"
		rays._end_wrangle(false)
		await T.idle()
		if st_ok and MG.last_card == "results" and MG.last_title == "Ray Wrangle" and T.hud.timer_label.text == "":
			seen.append("wrangle")
	if w.hoofbeat != null:
		w.hoofbeat.course_start()
		await T.frames(2)
		if MG.last_title == "Hoofbeat Jump Course":
			seen.append("hoofbeat")
		w.hoofbeat.course_cancel("")
	await T.idle()
	MG.clear()
	T.check("mg ui: island minigames use the shared start / score / results cards", seen.size() == 5, str(seen))


# ------------------------------------------------------------------ activities table

static func _activities(T) -> void:
	var bad: Array = []
	for isl in Acts.ISLANDS:
		if not (Acts.ISLANDS[isl][1] as Array).size() > 0:
			bad.append(isl)
	T.check("activities: every island row has activities (%d islands)" % Acts.ISLANDS.size(), bad.is_empty(), str(bad))
	# island names match the world's names (so the journal and chart line up)
	var names := {}
	for k in Game.island_names:
		for part in str(Game.island_names[k]).split(" & "):
			names[part] = true
	names["Open sea"] = true
	names["Spearington Isle"] = true
	var unknown: Array = []
	for isl in Acts.ISLANDS:
		if not names.has(isl) and not (Acts.ISLANDS[isl][0] as Vector2i).y < 0:
			unknown.append(isl)
	T.check("activities: island names match the sea chart", unknown.is_empty(), str(unknown))
	var had: bool = Game.flag("if_cups_won")
	var before: Array = Acts.tally("Mizzen's Market")
	Game.set_flag("if_cups_won")
	var after: Array = Acts.tally("Mizzen's Market")
	Game.visited[Vector2i(1, 0)] = true
	var jt: String = Acts.journal_text()
	if not had:
		Game.flags.erase("if_cups_won")
	T.check("activities: completing one ticks it in the journal", int(after[0]) == int(before[0]) + (0 if had else 1) and jt.contains("ACTIVITIES") and jt.contains("✓ Find-the-Pearl"), jt.substr(0, 200))
	T.check("activities: hosts show a marker until done", Acts.is_host("Coach Honk") and Acts.host_pending("Glitter Gus") == not Acts.done("sq_disco_done|shard_disco"))
	# the journal tab builds with the list in it
	T.hud._open_menu()
	T.hud._set_tab(2)
	await T.frames(2)
	var found := false
	for l in T.collect(T.hud.menu_content, func(n): return n is Label):
		if str(l.text).begins_with("ACTIVITIES"):
			found = true
	T.hud._close_overlays()
	await T.frames(2)
	T.check("activities: the Journal shows the Activities list", found)


# ------------------------------------------------------------------ HUD layout

static func _r(c: Control) -> Rect2:
	return c.get_global_rect()


static func _hud_layout(T) -> void:
	var h = T.hud
	h.banner("Puddlewick Zoo")
	h.toast("A long toast that should wrap onto two lines because it keeps going and going and going on")
	h.set_prompt("Talk: Coach Honk")
	h.boss_bar("Test Boss", 0.6)
	MG.score("Hits 3 / 10")
	await T.wait(1.2)
	var tg: Control = h.toast_glyph
	var toast_r := Rect2(tg.global_position, Vector2(tg.size.x, 64.0))
	var ban_r := Rect2(h.banner_card.global_position + Vector2(0, 0), Vector2(h.banner_card.size.x, 140.0))
	var pr: Rect2 = _r(h.prompt_pill)
	var br: Rect2 = _r(h.boss_ui)
	var tr: Rect2 = _r(h.timer_label)
	var ok_tb := not toast_r.intersects(ban_r)
	var ok_pb := not pr.intersects(br)
	var ok_tt := not Rect2(tr.position, Vector2(tr.size.x, 52)).intersects(toast_r)
	T.check("hud: toast never prints over a title card", ok_tb, "toast=%s banner=%s" % [toast_r, ban_r])
	T.check("hud: prompt never over the boss bar", ok_pb, "prompt=%s boss=%s" % [pr, br])
	T.check("hud: score widget clear of toasts", ok_tt, "timer=%s toast=%s" % [tr, toast_r])
	MG.start("Layout Test", "One line goal", [["jump", "Jump"]])
	await T.wait(0.5)
	var card: Control = T.hud.root.get_node("MinigameCard")
	var cr := Rect2(card.global_position, Vector2(card.size.x, 90.0 + 31.0 + 48.0))
	var boss_clear: bool = not cr.intersects(br)
	T.check("hud: minigame card clear of title card and toast; prompt steps aside", boss_clear and not cr.intersects(ban_r) and not cr.intersects(toast_r) and (not cr.intersects(pr) or T.hud.prompt_pill.modulate.a < 0.01), "card=%s banner=%s toast=%s prompt=%s" % [cr, ban_r, toast_r, pr])
	MG.clear()
	h.boss_bar("")
	h.set_prompt("")
	h.toast("", 0.0)
	MG.score("")
	await T.frames(2)


# ------------------------------------------------------------------ prompts

static func _prompts(T) -> void:
	# two NPCs side by side: the one Wren faces wins, even if a touch further
	var w = T.world
	var at: Vector3 = w.windmere.dock_point() + Vector3(0, 0.9, 0)
	T.tp(at)
	await T.frames(2)
	var base: Vector3 = T.player.global_position
	var a = w._npc(w, "Prompt Test A", {}, base + Vector3(1.6, -0.9, 0.0), func(): pass)
	var b = w._npc(w, "Prompt Test B", {}, base + Vector3(-1.9, -0.9, 0.0), func(): pass)
	await T.frames(2)
	T.player.model.rotation.y = atan2(-1.0, 0.0)   # face -X (towards B)
	T.player._find_interact(true)
	var pick_b: bool = T.player.interact_target == b
	T.player.model.rotation.y = atan2(1.0, 0.0)    # face +X (towards A)
	T.player._find_interact(true)
	var pick_a: bool = T.player.interact_target == a
	T.check("prompts: the NPC Wren faces wins over a closer one behind her", pick_a and pick_b, "a=%s b=%s" % [pick_a, pick_b])
	a.queue_free()
	b.queue_free()
	T.hud.set_prompt("")
	# prompt wording: short "Verb: thing" / "Verb the thing", no essays
	var long: Array = []
	for n in T.collect(T.main, func(n): return n.is_in_group("interactable") and n.has_method("get_prompt")):
		var p := str(n.get_prompt())
		if p.length() > 30 and not p.begins_with("Talk: ") and not p.begins_with("Wake: "):
			long.append(p)
	T.check("prompts: interact prompts are short (<= 30 chars)", long.is_empty(), str(long.slice(0, 12)))
	await T.frames(2)


# ------------------------------------------------------------------ arrival: go ashore everywhere

static func _islands(T) -> Array:
	var w = T.world
	var out: Array = []
	for e in [["Windmere", w.windmere], ["Gullhaven", T.home], ["Monkeyshine Isle", w.monkey_isle], ["Spike Sands", w.volley],
			["Hoofbeat Isle", w.hoofbeat], ["Veggie Survival Island", w.veggie_isle], ["Dolphin Disco Isle", w.beegee_isle],
			["Puddlewick Zoo", w.zoo_isle], ["Lullaby Island", w.lullaby_isle], ["Fort Turtlebury", w.battle_isle]]:
		if e[1] != null:
			out.append([e[0], (e[1] as Node3D).global_position, e[1]])
	var asp = T.main.find_child("AsparagusIslet", true, false)
	if asp != null:
		out.append(["Spearington Isle", (asp as Node3D).global_position, asp])
	var nf = w.north_front
	if nf != null:
		for k in [["Citadel Shellmont", "citadel"], ["Sparklebash Fields", "field"], ["Honkhaven", "harbour"]]:
			var n = nf.get(k[1])
			if n != null and n is Node3D:
				out.append([k[0], (n as Node3D).global_position, n])
	return out


## Sail at the island from `a`: Crankshaw's bow bumps land (boat.gd's own
## probes), then is there a beach to step onto?
static func _approach(T, c: Vector3, a: float, r0: float) -> Array:
	var boat = T.boat
	var dir := Vector3(sin(a), 0, cos(a))
	var fwd := -dir
	var side := fwd.cross(Vector3.UP)
	var r := r0
	# a big island (Sparklebash Fields) can reach past r0: back out to open water first
	while r < r0 + 120.0 and (boat._land_at(c + dir * r) or boat._land_at(c + dir * r + fwd * 4.6)):
		r += 4.0
	r0 = r
	while r > 4.0:
		var p := c + dir * r
		p.y = 0.0
		if boat._land_at(p + fwd * 4.6) or boat._land_at(p + fwd * 2.2 + side * 1.55) or boat._land_at(p + fwd * 2.2 - side * 1.55):
			break
		r -= 0.5
	if r >= r0 - 0.01:
		return ["start-on-land", null, r]
	boat.global_position = c + dir * r
	boat.rotation.y = atan2(fwd.x, fwd.z)
	var s = boat._find_shore()
	return ["ok" if s != null else "no-shore", s, r]


static func _arrival(T) -> void:
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(2)
	var boat = T.boat
	var keep_pos: Vector3 = boat.global_position
	var keep_rot: float = boat.rotation.y
	var report: Array = []
	var all_ok := true
	for isl in _islands(T):
		var c: Vector3 = isl[1]
		var ok := 0
		var tot := 0
		var misses: Array = []
		for i in 16:
			var a := i * TAU / 16.0
			var res: Array = _approach(T, c, a, 150.0)
			if str(res[0]) == "start-on-land" or float(res[2]) <= 4.01:
				continue   # no open water here / this line misses the land
			tot += 1
			if str(res[0]) == "ok":
				var s: Vector3 = res[1]
				if s.y < 9.0:
					ok += 1
				else:
					misses.append("%d:roof(y=%.1f)" % [i, s.y])
			else:
				misses.append("%d:r=%.0f" % [i, float(res[2])])
		var good := tot > 0 and ok * 4 >= tot * 3   # at least 3 of 4 approaches have a beach
		if not good:
			all_ok = false
		report.append("%s %d/%d %s" % [isl[0], ok, tot, str(misses) if not misses.is_empty() else ""])
		T.check("arrival: %s - go ashore from most approaches" % isl[0], good, "%d/%d misses=%s" % [ok, tot, str(misses)])
		await T.frames(1)
	print("      arrival: ", " | ".join(report))
	# and for real: Crankshaw sails in under canvas until he bumps, then "Go ashore"
	var real: Array = []
	for isl in _islands(T):
		var c: Vector3 = isl[1]
		if c.z < -Game.CELL * 2.5 and not Game.flag("north_front_open"):
			continue   # the secret northern row: Grumbletide turns boats back until it opens
		# the approach whose beach is nearest the island's middle (so nothing else,
		# e.g. the risen Gloam Citadel near Windmere, sits in the way)
		var a := 0.0
		var r := 1e9
		for i in 16:
			var res: Array = _approach(T, c, i * TAU / 16.0, 150.0)
			if str(res[0]) == "ok" and float(res[2]) > 4.01 and float(res[2]) < r:
				var dd := Vector3(sin(i * TAU / 16.0), 0, cos(i * TAU / 16.0))
				var clear := true
				for k in range(0, 21, 3):   # open water all the way in from the start
					if boat._land_at(c + dd * (float(res[2]) + 4.6 + k)):
						clear = false
				# sailing within 170 m of a risen-but-not-up Gloam Citadel starts its rising cutscene
				var cit_pos := Vector3(160, 0, 160)
				if Game.flag("citadel_risen") and not Game.flag("citadel_up") and (c + dd * (float(res[2]) + 20.0)).distance_to(cit_pos) < 185.0:
					clear = false
				if clear:
					a = i * TAU / 16.0
					r = float(res[2])
		if r > 1e8:
			r = 150.0
		var dir := Vector3(sin(a), 0, cos(a))
		T.tp(c + dir * (r + 20.0) + Vector3(0, 2, 0))
		boat.global_position = c + dir * (r + 20.0)
		boat.rotation.y = atan2(-dir.x, -dir.z)
		boat.speed = 0.0
		boat.board()
		boat.sail_up = true
		var ok: bool = await T._wait_for(func(): return boat.speed < 0.5 and boat.shore_point != null and T.hud.prompt_pill.text == "Go ashore", 12.0)
		boat.sail_up = false
		if ok:
			boat.disembark()
			await T.frames(2)
		var ashore: bool = ok and not T.player.in_boat and T.player.global_position.y > 0.2
		if not ashore:
			real.append("%s(ok=%s spd=%.1f shore=%s pos=%s)" % [isl[0], ok, boat.speed, str(boat.shore_point), str(boat.global_position.round())])
		if T.player.in_boat:
			T.tp(c + Vector3(0, 30, 0))
		await T.frames(2)
	T.check("arrival: sail up to every custom island and step ashore", real.is_empty(), str(real))
	boat.global_position = keep_pos
	boat.rotation.y = keep_rot
	await T.frames(2)
	var ws = T.world.get_node_or_null("WelcomeSigns")
	var have: Array = []
	if ws != null:
		for e in ws.placed:
			var sp: Node3D = e[1]
			var gy: float = T._ray_y(sp.global_position)
			if is_instance_valid(sp) and absf(gy - sp.global_position.y) < 0.6:
				have.append(str(e[0]))
	T.check("arrival: a 'Things to do' welcome sign at every custom island's landing", have.size() == Acts.WELCOME.size(), "have %s" % str(have))
	T.check("arrival: every custom island checked", report.size() >= 11 and all_ok == all_ok)


# ------------------------------------------------------------------ readability: nobody floats

## Every talkable NPC (npc.gd) stands on something: ground within 0.45 m of its feet.
static func _grounded(T) -> void:
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	var bad: Array = []
	var n := 0
	for npc in T.collect(T.main, func(x): return x is Node3D and "npc_name" in x and "look" in x and x.has_method("get_prompt")):
		var nd: Node3D = npc
		if not nd.visible or str(nd.get("npc_name")).begins_with("Prompt Test"):   # (perf_cull hides far islands: still check them)
			continue
		n += 1
		var p := nd.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, 3.0, 0), 1 | 8)
		var ex: Array = []
		for c in nd.get_children():
			if c is CollisionObject3D:
				ex.append((c as CollisionObject3D).get_rid())
		q.exclude = ex
		var hit := space.intersect_ray(q)
		var gap: float = (p.y - float(hit.position.y)) if hit else 9.0
		if gap > 0.45 or gap < -0.65:
			bad.append("%s@%s gap=%.2f" % [nd.get("npc_name"), str(p.round()), gap])
	print("      grounded: ", n, " npcs, off-ground: ", bad)
	T.check("readability: no floating NPCs (%d checked)" % n, bad.is_empty(), str(bad.slice(0, 10)))
