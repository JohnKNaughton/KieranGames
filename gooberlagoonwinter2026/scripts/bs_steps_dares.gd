extends RefCounted
## DARES tests: the catalog, the ACCEPT/SKIP vote (majority, ties skip, pad input), every
## checker kind (fail + win paths), the HUD tag, and META's payout (jars, stats, saved ids).

const Dares = preload("res://scripts/bs_dares.gd")
const Meta = preload("res://scripts/bs_meta.gd")
const TEST_PATH := "user://bioslop_meta_dares_test.json"


static func run(t) -> void:
	_catalog(t)
	await _vote(t)
	await _checks(t)
	await _coop(t)
	await _desert(t)
	await _meta(t)


static func _catalog(t) -> void:
	var ids := {}
	var dup := false
	for d in Dares.all_dares():
		if ids.has(str(d["id"])):
			dup = true
		ids[str(d["id"])] = true
		if not Dares.KINDS.has(str(d["kind"])):
			t.ok(false, "dare %s has a known kind (%s)" % [d["id"], d["kind"]])
		if str(d["name"]) == "" or str(d["desc"]) == "" or int(d.get("jars", 0)) <= 0:
			t.ok(false, "dare %s has a name, a description and a goo reward" % d["id"])
	t.ok(not dup, "dare ids are unique (%d dares)" % ids.size())
	var short := []
	var no_coop := []
	for m in range(1, 8):
		var ds: Array = Dares.MISSION.get(m, [])
		if ds.size() < 4:
			short.append(m)
		var nc := 0
		for d in ds:
			if bool(d.get("coop", false)):
				nc += 1
		if nc < 1 or nc > 2:
			no_coop.append(m)
	t.ok(short.is_empty(), "missions 1-7 have 4+ dares each %s" % str(short))
	t.ok(no_coop.is_empty(), "missions 1-7 each have 1-2 co-op dares %s" % str(no_coop))
	t.ok(Dares.GENERIC.size() >= 3, "the generic pool has %d dares" % Dares.GENERIC.size())


static func _vote(t) -> void:
	var main = t.main
	await t.start(3, "easy", 1)
	Dares.reset(main)
	var m = main.mission
	t.ok(Dares.pool(main, 1).size() >= 5, "M1 offers its own dares plus the generic pool")
	# 2 accept, 1 skip -> accepted
	var card = Dares.offer(main, {"dare": "g_no_bombs"})
	t.ok(card != null and bool(main.paused), "the dare card opens and freezes the world")
	await t.wait_phys(50)
	await t.shot("dares_card")
	card.vote(100, 0)
	card.vote(101, 0)
	card.vote(102, 1)
	var got: Array = []
	card.done.connect(func(a): got.append(a))
	await t.wait_until(func(): return got.size() > 0, 300)
	var trk = Dares.tracker(main)
	t.ok(got == [true] and trk.status == "live" and str(trk.dare["id"]) == "g_no_bombs", "2 of 3 votes ACCEPT: the dare goes live")
	t.ok(not bool(main.paused), "the world un-freezes after the vote")
	# a tie skips
	Dares.reset(main)
	card = Dares.offer(main, {"dare": "g_peas"})
	card.vote(100, 0)
	card.vote(101, 1)
	card.vote(102, 0, false)
	await t.wait_phys(5)
	card.vote(102, 1)
	got.clear()
	card.done.connect(func(a): got.append(a))
	await t.wait_until(func(): return got.size() > 0, 300)
	t.ok(got == [false] and Dares.tracker(main).status == "", "1 accept vs 2 skip: no dare")
	# pad input: ✕ on ACCEPT for everyone
	Dares.reset(main)
	card = Dares.offer(main, {"dare": "g_peas"})
	got.clear()
	card.done.connect(func(a): got.append(a))
	await t.wait_phys(45)
	for dv in [100, 101, 102]:
		card.pads.press(dv, "ok", 3)
		await t.wait_phys(6)
	await t.wait_until(func(): return got.size() > 0, 300)
	t.ok(got == [true], "pads: everyone presses ✕ on ACCEPT -> accepted")
	# an unplugged pad abstains: P1 (pad 0, unplugged) can't hold the vote; P2+P3 accept
	Dares.reset(main)
	card = Dares.offer(main, {"dare": "g_no_bombs"})
	card.pads.sim_connected = []
	card.voters[0]["device"] = 0
	var vs: Array = card.voters
	card.vote(101, 0)
	card.vote(102, 0)
	got.clear()
	card.done.connect(func(a): got.append(a))
	await t.wait_until(func(): return got.size() > 0, 400)
	t.ok(got == [true] and bool(vs[0].get("abstain", false)), "an unplugged voter abstains, the others' votes count")
	# nobody touches the card: it skips itself after 30 s
	Dares.reset(main)
	card = Dares.offer(main, {"dare": "g_no_bombs"})
	got.clear()
	card.done.connect(func(a): got.append(a))
	await t.wait_phys(50)
	card._st = 31.0
	await t.wait_until(func(): return got.size() > 0, 400)
	t.ok(got == [false] and not bool(main.paused), "an untouched card times out to SKIP and un-freezes the world")
	# one card per mission per run
	Dares.reset(main)
	var c1 = Dares.offer(main, {"seed": 1})
	var c2 = Dares.offer(main, {"seed": 2})
	t.ok(c1 != null and c2 == null, "only one dare card per mission per run (restarts don't re-ask)")
	if c1 != null:
		c1.vote(100, 1)
		c1.vote(101, 1)
		c1.vote(102, 1)
		await t.wait_until(func(): return not is_instance_valid(c1), 400)
	# the shell hook: bs_title.offer_dare() opens a card for the current mission
	Dares.reset(main)
	var sh = main.get("shell")
	if sh != null and sh.has_method("offer_dare"):
		main.set_meta("bs_dares_test", true)
		sh.offer_dare()
		main.remove_meta("bs_dares_test")
		await t.wait_phys(5)
		var found = null
		for n in main.get_children():
			if n is CanvasLayer and n.has_method("vote") and n.has_method("tally"):
				found = n
		t.ok(found != null and Dares.pool(main, 1).any(func(d): return str(d["id"]) == str(found.dare["id"])), "the shell's offer_dare() opens a fitting M1 dare card")
		if found != null:
			for dv in [100, 101, 102]:
				found.vote(dv, 1)
			await t.wait_until(func(): return not is_instance_valid(found), 400)
		t.ok(not bool(main.paused) and Dares.tracker(main).status == "", "skipping the shell's card un-freezes the world, no dare")
	else:
		t.ok(false, "the shell (bs_title) has offer_dare()")
	m = m


## move the camera there and put hero(es) on that spot (only = one slot)
static func _at(t, pos: Vector3, only: int = -1) -> void:
	t.main.cam.reset(Vector3(pos.x, pos.y - 3.0, 0))
	for i in t.main.players.size():
		if only < 0 or i == only:
			var p = t.player(i)
			p.global_position = pos
			p.velocity = Vector3.ZERO


static func _begin(t, id: String):
	var main = t.main
	Dares.reset(main)
	var trk = Dares.tracker(main)
	trk.begin(Dares.get_dare(id))
	return trk


static func _checks(t) -> void:
	var main = t.main
	await t.start(2, "easy", 1)
	main.god = true
	var p0 = t.player(0)
	# peas
	var trk = _begin(t, "g_peas")
	await t.wait_phys(3)
	t.ok(trk.status == "live", "peas: still live with the Pea Shooter")
	p0.give_weapon("heavy")
	await t.wait_phys(2)
	p0.ammo -= 1   # one Heavy Slopper shot
	await t.wait_phys(2)
	t.ok(trk.status == "failed", "peas: firing the Heavy Slopper fails it (%s)" % trk.why)
	await t.wait_phys(10)
	await t.shot("dares_tag_failed")
	# no bombs
	trk = _begin(t, "g_no_bombs")
	await t.wait_phys(2)
	p0.bombs -= 1
	await t.wait_phys(2)
	t.ok(trk.status == "failed", "no bombs: throwing one fails it")
	trk = _begin(t, "g_no_bombs")
	p0.give_bombs(3)
	await t.wait_phys(2)
	t.ok(trk.status == "live", "no bombs: picking bombs up is fine")
	main.emit_hook("mission_clear", {"idx": 1, "stats": {}})
	t.ok(trk.status == "won", "no bombs: clearing the mission wins it")
	await t.wait_phys(5)
	await t.shot("dares_tag_won")
	# no deaths in a span (lead hero x)
	trk = _begin(t, "m1_wave")
	main.player_down.emit(p0)
	t.ok(trk.status == "live", "span dare: going down outside x 150-246 doesn't count")
	p0.global_position.x = 160.0
	t.player(1).global_position.x = 160.0
	main.player_down.emit(p0)
	t.ok(trk.status == "failed", "span dare: going down inside the tsunami span fails it")
	# the resolved chip shows its result for a few seconds, then fades away (QA2)
	var tg: Control = trk.get("_tag")
	await t.wait_phys(60)
	var shown: bool = tg != null and tg.visible and tg.modulate.a > 0.9
	await t.wait_phys(int(60 * (trk.CHIP_HOLD + 0.8)))
	t.ok(shown and tg != null and not tg.visible, "a failed dare's chip shows, then fades ~%.0f s later (shown %s, visible now %s)" % [trk.CHIP_HOLD, str(shown), str(tg.visible if tg != null else null)])
	# a boss bar is up: the live chip shrinks to its icon, clear of the bar's left end (QA3 C4)
	trk = _begin(t, "g_no_bombs")
	main.hud.boss_bar("TEST BOSS", 1.0)
	await t.wait_phys(30)
	var tg2: Control = trk.get("_tag")
	var vs2: Vector2 = tg2.get_viewport_rect().size
	var bar_l: float = vs2.x * 0.5 - minf(980.0, vs2.x - 200.0) * 0.5 - 16.0
	t.ok(bool(trk.compact) and float(trk.chip_rect.end.x) < bar_l, "boss bar up: the dare chip shrinks to its icon, left of the bar (chip to %.0f, bar from %.0f)" % [float(trk.chip_rect.end.x), bar_l])
	await t.shot("dares_chip_boss")
	main.hud.boss_bar("", 0.0)
	await t.wait_phys(5)
	t.ok(not bool(trk.compact), "boss bar gone: the full chip is back")
	p0.global_position.x = 6.0
	t.player(1).global_position.x = 6.0
	# boss time / boss safe
	trk = _begin(t, "m1_bathy")
	main.emit_hook("boss_start", {"id": "x"})
	await t.wait_phys(10)
	main.emit_hook("boss_kill", {})
	t.ok(trk.status == "won", "boss time: a quick pop wins it")
	trk = _begin(t, "m1_bathy")
	main.emit_hook("boss_start", {"id": "x"})
	trk._boss_t = 99.0
	main.emit_hook("boss_kill", {})
	t.ok(trk.status == "failed", "boss time: a slow pop fails it")
	trk = _begin(t, "g_boss_safe")
	main.player_down.emit(p0)
	t.ok(trk.status == "live", "boss safe: going down before the boss is fine")
	main.emit_hook("boss_start", {"id": "x"})
	main.player_down.emit(p0)
	t.ok(trk.status == "failed", "boss safe: going down during the boss fails it")
	# all captives
	var need := Dares.captive_count(main.mission)
	trk = _begin(t, "m1_interns")
	for i in need - 1:
		main.emit_hook("captive", {})
	main.emit_hook("mission_clear", {"idx": 1, "stats": {}})
	t.ok(need >= 3 and trk.status == "failed", "all captives: %d of %d freed fails it" % [need - 1, need])
	trk = _begin(t, "m1_interns")
	for i in need:
		main.emit_hook("captive", {})
	main.emit_hook("mission_clear", {"idx": 1, "stats": {}})
	t.ok(trk.status == "won", "all captives: freeing all %d wins it" % need)
	# kills
	trk = _begin(t, "g_kills")
	for i in 49:
		main.emit_hook("kill", {})
	t.ok(trk.status == "live", "kills: 49 of 50 isn't enough yet")
	main.emit_hook("kill", {})
	t.ok(trk.status == "won", "kills: the 50th pop wins it")
	# ride: passing x without riding fails
	trk = _begin(t, "m1_tank")
	await t.wait_phys(2)
	t.ok(trk.status == "live", "ride: live before the fortress gate")
	_at(t, Vector3(300.0, 2.0, 0.0))
	await t.wait_phys(2)
	t.ok(trk.status == "failed", "ride: reaching the gate on foot fails it")
	# ride: riding a tank there wins
	_at(t, Vector3(280.0, 2.0, 0.0))
	await t.wait_phys(2)
	trk = _begin(t, "m1_tank")
	var tank = main.spawn_vehicle("slop_tank", Vector3(282.0, 1.0, 0.0))
	await t.wait_phys(5)
	p0.in_vehicle = tank
	_at(t, Vector3(300.0, 2.0, 0.0), 1)
	await t.wait_phys(2)
	t.ok(trk.status == "won", "ride: someone in the Slop Tank at the gate wins it")
	p0.in_vehicle = null
	if is_instance_valid(tank):
		tank.queue_free()
	# no floor (M2 reef)
	await t.start(1, "easy", 2)
	main.god = true
	p0 = t.player(0)
	trk = _begin(t, "m2_reef")
	await t.wait_phys(3)
	t.ok(trk.status == "live", "no floor: fine outside the trench")
	var gy: float = main.mission.ground_y(200.0)
	_at(t, Vector3(200.0, gy + 0.05, 0.0))
	for i in 30:
		if trk.status != "live":
			break
		p0.global_position = Vector3(200.0, gy + 0.05, 0.0)
		await t.wait_phys(2)
	t.ok(trk.status == "failed", "no floor: standing on the trench floor fails it (%s)" % trk.why)
	# results + an unfinished dare
	trk = _begin(t, "m2_gulper")
	var r: Array = trk.results()
	t.ok(r.size() == 1 and not bool(r[0]["ok"]), "an unfinished dare reports as not done")
	Dares.reset(main)


static func _meta(t) -> void:
	var old_path: String = Meta.path
	Meta.path = TEST_PATH
	Meta.reset()
	var s := {"cleared": [1], "reached": 1, "difficulty": "easy",
		"dares": [{"id": "m1_tank", "name": "TANK TOUR", "mission": 1, "ok": true, "jars": 20},
			{"id": "g_peas", "name": "PEA SHOOTERS ONLY", "mission": 2, "ok": false, "jars": 0}]}
	var before := Meta.jars()
	var res: Dictionary = Meta.award_run(s)
	var line := false
	for l in res["lines"]:
		if str(l[0]) == "DARE: TANK TOUR" and int(l[1]) == 20:
			line = true
	t.ok(line, "META: a cleared dare pays a 'DARE: TANK TOUR' +20 line")
	var st: Dictionary = Meta.stats()
	t.ok(int(st.get("dares_tried", 0)) == 2 and int(st.get("dares_won", 0)) == 1, "META: stats count dares tried (2) and won (1)")
	Meta.reload_profile()
	t.ok((Meta.load_profile()["dares"] as Dictionary).has("m1_tank") and Meta.jars() > before, "META: the cleared dare id is saved and survives a reload")
	Meta.reset()
	Meta.path = old_path
	Meta.reload_profile()


static func _ids(arr: Array) -> Array:
	var out: Array = []
	for d in arr:
		out.append(str(d["id"]))
	return out


static func _coop(t) -> void:
	var main = t.main
	# solo: no co-op dares on the card
	await t.start(1, "easy", 1)
	var solo := false
	for d in Dares.pool(main, 1):
		if bool(d.get("coop", false)):
			solo = true
	t.ok(not solo, "co-op dares stay off the card for a solo hero")
	await t.start(3, "easy", 1)
	main.god = true
	var p0 = t.player(0)
	var p1 = t.player(1)
	var p2 = t.player(2)
	var ids := _ids(Dares.pool(main, 1))
	t.ok(ids.has("m1_turns") and ids.has("g_no_sling"), "3 heroes: co-op dares join the pool")
	# together: hold hands (6 m) on the beach
	var trk = _begin(t, "m1_hands")
	_at(t, Vector3(50.0, 2.0, 0.0))
	await t.wait_phys(40)
	t.ok(trk.status == "live", "hold hands: side by side is fine")
	for i in 90:
		p2.global_position = Vector3(59.0, 2.0, 0.0)
		await t.wait_phys(1)
		if trk.status != "live":
			break
	t.ok(trk.status == "failed", "hold hands: drifting 9 m away for a second fails it (%s)" % trk.why)
	await t.wait_phys(6)
	await t.shot("dares_coop_failed")
	trk = _begin(t, "m1_hands")
	_at(t, Vector3(50.0, 2.0, 0.0))
	await t.wait_phys(2)
	p2.global_position = Vector3(59.0, 2.0, 0.0)
	await t.wait_phys(20)
	_at(t, Vector3(50.0, 2.0, 0.0))
	await t.wait_phys(40)
	t.ok(trk.status == "live", "hold hands: a quick stray (under a second) is forgiven")
	# follow the leader
	trk = _begin(t, "g_leader")
	_at(t, Vector3(50.0, 2.0, 0.0))
	p1.global_position = Vector3(53.0, 2.0, 0.0)
	await t.wait_phys(30)
	t.ok(trk.status == "live", "follow the leader: 3 m ahead of P1 is fine")
	for i in 90:
		p1.global_position = Vector3(56.0, 2.0, 0.0)
		await t.wait_phys(1)
		if trk.status != "live":
			break
	t.ok(trk.status == "failed" and trk.why.contains("P2"), "follow the leader: P2 running 6 m ahead fails it (%s)" % trk.why)
	# no one left behind
	trk = _begin(t, "g_no_sling")
	_at(t, Vector3(50.0, 2.0, 0.0))
	main.emit_hook("sling", {"player": p2, "to": p0})
	t.ok(trk.status == "failed" and trk.why.contains("P3"), "no one left behind: a slingshot fails it (%s)" % trk.why)
	# quartermaster
	trk = _begin(t, "g_quarter")
	main.emit_hook("pickup", {"player": p0, "kind": "heavy"})
	main.emit_hook("pickup", {"player": p1, "kind": "heart"})
	t.ok(trk.status == "live", "quartermaster: P1's weapons and anyone's hearts are fine")
	main.emit_hook("pickup", {"player": p1, "kind": "flame"})
	t.ok(trk.status == "failed" and trk.why.contains("P2"), "quartermaster: P2 grabbing a weapon fails it (%s)" % trk.why)
	# share the pops
	trk = _begin(t, "g_share")
	for pl in [p0, p1]:
		for i in 8:
			main.emit_hook("kill", {"by": pl})
	for i in 7:
		main.emit_hook("kill", {"by": p2})
	main.emit_hook("mission_clear", {"idx": 1, "stats": {}})
	t.ok(trk.status == "failed" and trk.why.contains("P3"), "share the pops: P3 one short fails it (%s)" % trk.why)
	trk = _begin(t, "g_share")
	for pl in [p0, p1, p2]:
		for i in 8:
			main.emit_hook("kill", {"by": pl})
	main.emit_hook("mission_clear", {"idx": 1, "stats": {}})
	t.ok(trk.status == "won", "share the pops: 8 each wins it")
	# take turns on the tank
	_at(t, Vector3(280.0, 2.0, 0.0))
	await t.wait_phys(2)
	var tank = main.spawn_vehicle("slop_tank", Vector3(282.0, 1.0, 0.0))
	await t.wait_phys(3)
	trk = _begin(t, "m1_turns")
	main.emit_hook("vehicle_in", {"player": p0, "vehicle": tank})
	main.emit_hook("vehicle_in", {"player": p1, "vehicle": tank})
	_at(t, Vector3(300.0, 2.0, 0.0))
	await t.wait_phys(2)
	t.ok(trk.status == "failed" and trk.why.contains("P3"), "take turns: P3 never driving fails it (%s)" % trk.why)
	_at(t, Vector3(280.0, 2.0, 0.0))
	await t.wait_phys(2)
	trk = _begin(t, "m1_turns")
	for pl in [p0, p1, p2]:
		main.emit_hook("vehicle_in", {"player": pl, "vehicle": tank})
	_at(t, Vector3(300.0, 2.0, 0.0))
	await t.wait_phys(2)
	t.ok(trk.status == "won", "take turns: everybody drove, so it wins")
	# everybody riding at x (carpool)
	_at(t, Vector3(580.0, 2.0, 0.0))
	await t.wait_phys(2)
	if is_instance_valid(tank):
		tank.queue_free()
	tank = main.spawn_vehicle("slop_tank", Vector3(600.0, 1.0, 0.0))
	await t.wait_phys(3)
	trk = _begin(t, "m5_carpool")
	p0.in_vehicle = tank
	p1.in_vehicle = tank
	_at(t, Vector3(605.0, 2.0, 0.0))
	await t.wait_phys(2)
	t.ok(trk.status == "failed" and trk.why.contains("P3"), "carpool: P3 walking fails it (%s)" % trk.why)
	_at(t, Vector3(580.0, 2.0, 0.0))
	await t.wait_phys(2)
	trk = _begin(t, "m5_carpool")
	p2.in_vehicle = tank
	_at(t, Vector3(605.0, 2.0, 0.0))
	await t.wait_phys(2)
	t.ok(trk.status == "won", "carpool: all three riding wins it")
	await t.wait_phys(4)
	await t.shot("dares_coop_won")
	for pl in [p0, p1, p2]:
		pl.in_vehicle = null
	if is_instance_valid(tank):
		tank.queue_free()
	Dares.reset(main)


## CORE: the desert dares (D1 = mission 8, D2 = mission 9 only).
static func _desert(t) -> void:
	var main = t.main
	await t.start(1, "easy", 1)
	var ids1 := _ids(Dares.pool(main, 1))
	var ids8_off := _ids(Dares.pool(main, 8))   # M1 is loaded: no worm sign here
	t.ok(not ids1.has("d1_rhythm") and not ids1.has("d1_food") and not ids1.has("d2_slow"), "desert dares: never offered in Mission 1")
	t.ok(not ids8_off.has("d1_rhythm") and not ids8_off.has("d1_food"), "desert dares: the worm ones need a worm sign in the mission")
	await t.start(1, "easy", 8)
	var ws = main.mission.get("ws")
	t.ok(ws != null and is_instance_valid(ws), "D1 has the shared worm sign (mission.ws)")
	if ws == null:
		return
	var ids8 := _ids(Dares.pool(main, 8))
	t.ok(ids8.has("d1_rhythm") and ids8.has("d1_food") and not ids8.has("d2_slow"), "D1 offers WALK WITHOUT RHYTHM + WORM FOOD (%s)" % str(ids8))
	t.ok(_ids(Dares.pool(main, 9)).has("d2_slow"), "D2 offers SLOW AND STEADY")
	# WALK WITHOUT RHYTHM
	var trk = _begin(t, "d1_rhythm")
	await t.wait_phys(3)
	t.ok(trk.status == "live", "walk without rhythm: live while nobody has stirred the sand")
	ws.warnings += 1
	await t.wait_phys(3)
	t.ok(trk.status == "failed", "walk without rhythm: a WORM SIGN warning fails it (%s)" % trk.why)
	trk = _begin(t, "d1_rhythm")
	await t.wait_phys(3)
	main.emit_hook("mission_clear", {})
	t.ok(trk.status == "won", "walk without rhythm: no warning to the end of the chapter wins it")
	# WORM FOOD
	trk = _begin(t, "d1_food")
	await t.wait_phys(3)
	ws.chomps += 2
	await t.wait_phys(3)
	t.ok(trk.status == "live", "worm food: 2 chomps isn't enough yet")
	ws.chomps += 1
	await t.wait_phys(3)
	t.ok(trk.status == "won", "worm food: the 3rd chomp wins it")
	trk = _begin(t, "d1_food")
	await t.wait_phys(3)
	ws.chomps += 1
	await t.wait_phys(2)
	main.emit_hook("mission_clear", {})
	t.ok(trk.status == "failed" and trk.why.contains("1 of 3"), "worm food: clearing with 1 chomp fails it (%s)" % trk.why)
	# SLOW AND STEADY: kills of shielded foes count, other kills don't
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar shielded := true\n"
	gs.reload()
	var sh_foe: Node = gs.new()
	var plain := Node.new()
	main.add_child(sh_foe)
	main.add_child(plain)
	var p0 = t.player(0)
	trk = _begin(t, "d2_slow")
	for i in 4:
		main.emit_hook("kill", {"target": sh_foe, "by": p0, "kind": "heavy", "pos": Vector3.ZERO})
	main.emit_hook("kill", {"target": plain, "by": p0, "kind": "pea", "pos": Vector3.ZERO})
	t.ok(trk.status == "live", "slow and steady: 4 shield goons + a plain one isn't 5 shields yet")
	main.emit_hook("kill", {"target": sh_foe, "by": p0, "kind": "heavy", "pos": Vector3.ZERO})
	t.ok(trk.status == "won", "slow and steady: the 5th shield goon wins it")
	trk = _begin(t, "d2_slow")
	main.emit_hook("kill", {"target": sh_foe, "by": p0, "kind": "heavy", "pos": Vector3.ZERO})
	main.emit_hook("mission_clear", {})
	t.ok(trk.status == "failed" and trk.why.contains("1 of 5"), "slow and steady: clearing with 1 shield fails it (%s)" % trk.why)
	await t.wait_phys(4)
	await t.shot("dares_desert")
	sh_foe.queue_free()
	plain.queue_free()
	Dares.reset(main)
