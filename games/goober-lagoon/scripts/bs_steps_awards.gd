extends RefCounted
## AWARDS tests (`-- --steps=awards`): award picking, stat tracking on a live run, the podium
## (1 and 4 players; shots awards_podium_1p / awards_podium_4p) and the SHELL end_run hookup.

const A = preload("res://scripts/bs_awards.gd")
const HEROES := ["brassie", "granny", "zip", "nines"]
const COLS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]


static func _p(slot: int, over: Dictionary = {}) -> Dictionary:
	var d := A.blank_stats(slot, HEROES[slot % 4], COLS[slot % 4])
	d.merge(over, true)
	return d


static func _ids(aw: Array) -> Array:
	var out: Array = []
	for a in aw:
		out.append(str(a["id"]))
	return out


static func run(t) -> void:
	await _picking(t)
	await _tracking(t)
	await _podiums(t)
	await _flow(t)


# ---------------------------------------------------------------- picking

static func _picking(t) -> void:
	var ps: Array = [
		_p(0, {"kills": 40, "deaths": 1, "shots": 300, "hits": 210, "score": 9000, "ride": {"slop_tank": 95.0}}),
		_p(1, {"kills": 12, "deaths": 9, "falls": 6, "shots": 200, "hits": 40, "score": 4000}),
		_p(2, {"kills": 3, "deaths": 2, "rescues": 5, "bombs": 14, "score": 3000, "shots": 40, "hits": 20}),
		_p(3, {"kills": 10, "deaths": 2, "shots": 60, "hits": 30, "score": 2500}),
	]
	var aw := A.pick(ps, "run")
	var ok_counts := true
	for a in aw:
		if (a as Array).size() < 1 or (a as Array).size() > 2:
			ok_counts = false
	t.ok(aw.size() == 4 and ok_counts, "awards: 4 players each get 1-2 trophies (%s)" % str(aw.map(func(x): return _ids(x))))
	var all_ids: Array = []
	for a in aw:
		all_ids.append_array(_ids(a))
	t.ok(_ids(aw[1]).has("napper") or _ids(aw[1]).has("butterfingers"), "awards: most naps / falls -> Professional Napper or Butterfingers")
	var hog := ""
	for a in aw[0]:
		if str(a["id"]) == "hogger":
			hog = str(a["name"])
	t.ok(hog == "Hogged the Tank" or _ids(aw[0]).has("shredder") or _ids(aw[0]).has("eagle"), "awards: the top splatter / tank hog gets a matching trophy (%s)" % str(_ids(aw[0])))
	t.ok(_ids(aw[2]).has("saviour") or _ids(aw[2]).has("goblin"), "awards: the rescuer / bomber gets Saved Everyone or Bomb Goblin (%s)" % str(_ids(aw[2])))
	# hogged the tank shows the ride's name
	var h2 := A.pick([_p(0, {"ride": {"slop_tank": 60.0}}), _p(1, {"ride": {"moon_buggy": 5.0}})], "run")
	var names: Array = []
	for a in h2[0]:
		names.append(str(a["name"]))
	t.ok(names.has("Hogged the Tank"), "awards: 'Hogged the Tank' names the ride (%s)" % str(names))
	# nobody is left out: all tied / all zero -> fallbacks
	var z := A.pick([_p(0), _p(1), _p(2), _p(3)], "run")
	var everyone := true
	for a in z:
		if (a as Array).is_empty():
			everyone = false
	t.ok(everyone, "awards: an all-zero squad still gets a trophy each (%s)" % str(z.map(func(x): return _ids(x))))
	var solo := A.pick([_p(0)], "run")
	t.ok(solo.size() == 1 and (solo[0] as Array).size() >= 1, "awards: a blank solo run still gets a trophy (%s)" % str(_ids(solo[0])))
	var solo2 := A.pick([_p(0, {"kills": 30, "deaths": 4, "falls": 2, "bombs": 9})], "run")
	t.ok((solo2[0] as Array).size() == 2, "awards: a busy solo run gets 2 trophies (%s)" % str(_ids(solo2[0])))
	# pacifist
	var pz := A.pick([_p(0, {"kills": 30}), _p(1, {"kills": 0}), _p(2, {"kills": 25})], "run")
	t.ok(_ids(pz[1]).has("pacifist"), "awards: zero splats -> Pacifist (%s)" % str(_ids(pz[1])))
	# brawl
	var b := A.pick([_p(0, {"bonks": 9, "kos": 2}), _p(1, {"bonks": 2, "kos": 8}), _p(2, {"bonks": 4, "kos": 4})], "brawl")
	t.ok(_ids(b[0]).has("pillow_champ") and _ids(b[1]).has("pincushion"), "awards: brawl -> Pillow Champ + Pillow Pincushion (%s)" % str(b.map(func(x): return _ids(x))))
	var no_run := true
	for a in b:
		for id in _ids(a):
			if id in ["napper", "saviour", "bully"]:
				no_run = false
	t.ok(no_run, "awards: brawl skips run-only trophies")
	var line := A.stat_line(ps[0], "acc")
	t.ok(line.contains("40 splats") and line.contains("70% aim"), "awards: stat line '%s'" % line)
	t.ok(A.CATALOG.size() >= 20, "awards: %d trophy types" % A.CATALOG.size())


# ---------------------------------------------------------------- tracking on a live run

static func _tracking(t) -> void:
	var main: Node = t.main
	await t.start(2, "easy", 0)
	var p0: Node = t.player(0)
	var p1: Node = t.player(1)
	var party: Array = []
	for p in [p0, p1]:
		party.append({"slot": int(p.slot), "hero": str(p.hero_id), "color": p.color, "device": -1})
	var trk: Node = A.begin(main, party)
	t.ok(trk != null and A.tracker(main) == trk, "awards: begin() makes the tracker under main")
	main.emit_hook("mission_start", {"idx": 0})
	main.emit_hook("kill", {"target": null, "by": p0, "kind": "pea", "pos": Vector3.ZERO})
	main.emit_hook("kill", {"target": null, "by": p0, "kind": "pea", "pos": Vector3.ZERO})
	main.emit_hook("shot", {"player": p0, "count": 3})
	main.emit_hook("bullet_hit", {"target": null, "by": p0, "kind": "pea", "dmg": 1.0, "pos": Vector3.ZERO})
	main.emit_hook("bomb", {"player": p1})
	main.emit_hook("pickup", {"player": p1, "kind": "heart"})
	main.emit_hook("captive", {"captive": null, "by": p1, "pos": Vector3.ZERO})
	var lk = p1.last_hit_kind
	p1.last_hit_kind = "fell"
	main.emit_hook("down", {"player": p1, "deaths": 1})
	p1.last_hit_kind = lk
	# a ride's blast counts for its driver; ride time and airtime are polled
	var Veh = load("res://scripts/bs_vehicles.gd")
	var v: Node3D = Veh.spawn("slop_tank", p0.global_position + Vector3(3, 1, 0))
	await t.wait_phys(10)
	v.board(p0)
	await t.wait_phys(40)
	main.emit_hook("kill", {"target": null, "by": v, "kind": "boom", "pos": Vector3.ZERO})
	v.unboard(p0)
	p1.velocity.y = 14.0
	await t.wait_phys(20)
	var r: Dictionary = trk.result()
	var ps: Array = r["players"]
	var a: Dictionary = ps[0] if int(ps[0]["slot"]) == 0 else ps[1]
	var b: Dictionary = ps[1] if int(ps[0]["slot"]) == 0 else ps[0]
	t.ok(int(r["started"]) == 1 and ps.size() == 2, "awards: result has both heroes + missions started")
	t.ok(int(a["kills"]) == 3 and int(a["ride_kills"]) == 1 and int(a["shots"]) >= 3 and int(a["hits"]) >= 1, "awards: P1 kills %d (ride %d), shots %d, hits %d" % [a["kills"], a["ride_kills"], a["shots"], a["hits"]])
	t.ok(float((a["ride"] as Dictionary).get("slop_tank", 0.0)) > 0.4, "awards: P1 tank time %.2f s" % float((a["ride"] as Dictionary).get("slop_tank", 0.0)))
	t.ok(int(b["bombs"]) == 1 and int(b["pickups"]) == 1 and int(b["rescues"]) == 1 and int(b["deaths"]) == 1 and int(b["falls"]) == 1, "awards: P2 bomb/pickup/rescue/nap/fall tracked (%s)" % str([b["bombs"], b["pickups"], b["rescues"], b["deaths"], b["falls"]]))
	t.ok(float(b["air"]) > 0.1, "awards: P2 airtime %.2f s" % float(b["air"]))
	t.ok(str(a["hero"]) == str(p0.hero_id), "awards: hero ids recorded")
	if is_instance_valid(v):
		v.queue_free()
	await t.wait_phys(3)


# ---------------------------------------------------------------- podiums

static func _podiums(t) -> void:
	var main: Node = t.main
	var lone := {"mode": "run", "players": [_p(0, {"kills": 31, "deaths": 3, "falls": 2, "shots": 150, "hits": 90, "score": 5200})], "started": 2}
	var calls: Array = [0]
	var pod: Control = A.show(main, lone, null, func() -> void: calls[0] += 1)
	t.ok(pod != null and pod.is_inside_tree() and pod.players.size() == 1, "awards: 1-player podium opens")
	await t.wait_until(func(): return pod.can_close(), 300)
	await t.wait_phys(20)
	await t.shot("awards_podium_1p")
	t.ok(pod.heroes[0] != null, "awards: the hero stands on the podium")
	pod.pads.press(-1, "ok", 1)
	await t.wait_until(func(): return calls[0] > 0, 120)
	t.ok(calls[0] == 1 and not is_instance_valid(pod) or (is_instance_valid(pod) and pod.closed), "awards: ✕ closes the podium and calls back once")
	await t.wait_phys(5)
	var four := {"mode": "run", "players": [
		_p(0, {"kills": 40, "deaths": 1, "shots": 300, "hits": 210, "score": 9000, "ride": {"slop_tank": 95.0}}),
		_p(1, {"kills": 12, "deaths": 9, "falls": 6, "shots": 200, "hits": 40, "score": 4000}),
		_p(2, {"kills": 3, "deaths": 2, "rescues": 5, "bombs": 14, "score": 3000, "shots": 40, "hits": 20}),
		_p(3, {"kills": 10, "deaths": 2, "shots": 60, "hits": 30, "score": 2500, "air": 40.0}),
	], "started": 3}
	calls[0] = 0
	var pod4: Control = A.show(main, four, null, func() -> void: calls[0] += 1)
	t.ok(pod4.order[0] == 0 and pod4.order.size() == 4, "awards: 4-player podium ranks by score (%s)" % str(pod4.order))
	pod4.pads.press(-1, "ok", 1)
	await t.wait_phys(4)
	t.ok(calls[0] == 0, "awards: ✕ is ignored until the trophies are out")
	await t.wait_until(func(): return pod4.can_close(), 400)
	await t.wait_phys(30)
	await t.shot("awards_podium_4p")
	var heroes_ok := true
	for h in pod4.heroes:
		if h == null:
			heroes_ok = false
	t.ok(heroes_ok, "awards: all 4 heroes pose on the podium")
	pod4.pads.press(-1, "ok", 1)
	await t.wait_until(func(): return calls[0] > 0, 120)
	t.ok(calls[0] == 1, "awards: 4-player podium closes on ✕")
	# brawl variant
	calls[0] = 0
	var podb: Control = A.show(main, {"mode": "brawl", "players": [_p(0, {"bonks": 7, "kos": 1}), _p(1, {"bonks": 2, "kos": 6})]}, null, func() -> void: calls[0] += 1)
	t.ok(podb.mode == "brawl" and podb.order[0] == 0, "awards: brawl podium ranks by bonks")
	await t.wait_until(func(): return podb.can_close(), 300)
	await t.wait_phys(10)
	await t.shot("awards_podium_brawl")
	podb.pads.press(-1, "ok", 1)
	await t.wait_until(func(): return calls[0] > 0, 120)
	await t.wait_phys(3)


# ---------------------------------------------------------------- SHELL hookup

static func _flow(t) -> void:
	var main: Node = t.main
	var fl = main.get("shell")
	if fl == null or not fl.has_method("end_run") or not fl.has_method("_awards_open"):
		t.ok(true, "awards: (no SHELL hookup in this build: skipped)")
		return
	await t.start(2, "easy", 0)
	var party: Array = []
	for p in main.players:
		party.append({"slot": int(p.slot), "hero": str(p.hero_id), "color": p.color, "device": -1})
	var trk: Node = A.begin(main, party)
	main.emit_hook("mission_start", {"idx": 0})
	var keep_rs = fl.get("rs")
	fl.set("rs", null)          # skip JARS EARNED (META's own tests cover it): end_run calls `then` straight away
	var keep_live: bool = fl.run_live
	var keep_draft = fl.get("_pending_draft")
	fl.run_live = true
	var done: Array = [0]
	fl.end_run(func() -> void: done[0] += 1)
	var pod = fl.get("awards_pod")
	if pod != null and is_instance_valid(pod):
		pod.set("auto_close", -1.0)   # wait for the ✕ like a real player
	t.ok(pod != null and is_instance_valid(pod) and done[0] == 0, "awards: SHELL end_run opens the podium first")
	fl.end_run(func() -> void: done[0] += 10)
	t.ok(done[0] == 0, "awards: a second end_run while the podium is up is ignored")
	if pod != null and is_instance_valid(pod):
		await t.wait_until(func(): return pod.can_close(), 300)
		pod.pads.press(-1, "ok", 1)
	await t.wait_until(func(): return done[0] > 0, 120)
	t.ok(done[0] == 1 and fl.get("awards_pod") == null and not bool(fl.get("_awards_busy")), "awards: ✕ carries on with end_run once (%d)" % done[0])
	# a pause quit before any mission is cleared skips the podium; after a clear it shows
	A.begin(main, party)
	main.emit_hook("mission_start", {"idx": 0})
	t.ok(not bool(fl._awards_open(func() -> void: pass, true)), "awards: quitting before any clear skips the podium")
	main.emit_hook("mission_clear", {"idx": 0, "stats": {}})
	var opened: bool = fl._awards_open(func() -> void: pass, true)
	t.ok(opened and fl.get("awards_pod") != null, "awards: quitting after a clear shows the podium")
	t.ok(float(fl.get("awards_pod").get("auto_close")) >= 0.0, "awards: harness runs auto-close the podium (SHELL's flow tests don't stall)")
	var pod2 = fl.get("awards_pod")
	if pod2 != null and is_instance_valid(pod2):
		pod2.set("done_cb", Callable())
		pod2.close()
	fl.set("awards_pod", null)
	fl.set("_awards_busy", false)
	fl.set("rs", keep_rs)
	fl.run_live = keep_live
	fl.set("_pending_draft", keep_draft)
	if trk != null and is_instance_valid(trk):
		trk.queue_free()
	var old: Node = main.get_node_or_null("BsAwards")
	if old != null:
		old.queue_free()
	await t.wait_phys(3)
