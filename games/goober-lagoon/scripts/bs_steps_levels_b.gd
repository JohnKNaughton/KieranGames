extends RefCounted
## BIOSLOP LEVELS-B steps: Mission 3 (Launchpad Panic) + Mission 4 (Orbital Slop Station).
## For each mission: it builds from bs_m<idx>.gd, events are well-formed and sorted, every
## weapon shows up (crate or captive), the authored `route` is walkable (each foothold is
## supported, same-height walks are not walled off, jumps fit the hero's jump:
## rise <= 2.2 m, horizontal reach shrinking with the rise), then a god-mode traversal
## teleports a hero along the route (killing foes so locks release) until the boss
## spawns and the mission clears. With --bsshot it saves lb_m<idx>_NN.png along the way.

const BsInput = preload("res://scripts/bs_input.gd")
const WEAPONS := ["heavy", "flame", "laser", "rocket", "spread", "goo"]
const KNOWN := ["wave", "lock", "vehicle", "crate", "captive", "checkpoint", "medium", "cam", "boss", "say", "end", "call"]


static func run(t) -> void:
	var f0 := Engine.get_physics_frames()
	if OS.get_environment("LB_ONLY") == "kaboom":
		await _kaboom(t)
		return
	for idx in [3, 4]:
		await _mission(t, idx)
		print("    [frames] m%d traversal done at %d" % [idx, Engine.get_physics_frames() - f0])
		await _toys(t, idx)
		print("    [frames] m%d toys done at %d" % [idx, Engine.get_physics_frames() - f0])
	await _pockets(t)
	await _kaboom(t)
	await _coop(t)
	print("    [frames] co-op done at %d (runner budget 21600)" % (Engine.get_physics_frames() - f0))


static func _cam_at(t, pos: Vector3) -> void:
	t.main.cam.reset(Vector3(pos.x, maxf(pos.y - 3.0, -50.0), 0))


static func _put_p(t, pos: Vector3, vel: Vector3 = Vector3.ZERO) -> void:
	var p: Node = t.player(0)
	if p.get("held_by") != null:
		p.release(Vector3.ZERO)
	_cam_at(t, pos)
	p.global_position = pos
	p.velocity = vel
	if p.get("plat") != null:
		p.plat = null


static func _peak(t, p: Node3D, n: int) -> float:
	var hi := p.global_position.y
	for i in n:
		await t.wait_phys(1)
		hi = maxf(hi, p.global_position.y)
	return hi


## Optional routes, toys, secrets and grottos (on a fresh build with the x-events skipped,
## so moving around doesn't fire waves or locks): every side route leaves from and lands
## back on the main path, every toy works with real physics, every secret ledge holds its
## prize, every grotto room is off the main path and a hero can stand in it.
static func _toys(t, idx: int) -> void:
	var tag := "m%d" % idx
	await t.start(1, "easy", idx)
	var main = t.main
	var m = main.mission
	m.ev_i = m.events.size()
	main.god = true
	var p: Node3D = t.player(0)
	var opts: Array = m.get("optional") if m.get("optional") is Array else []
	var secs: Array = m.get("secrets") if m.get("secrets") is Array else []
	var grs: Array = m.get("grottos") if m.get("grottos") is Array else []
	var route: Array = m.route
	t.ok(opts.size() >= 5, "%s: optional routes built (%d)" % [tag, opts.size()])
	# ---- rejoin: each side route starts and ends on a supported spot near the main path
	var bad: Array = []
	for o in opts:
		for key in ["from", "to"]:
			var v: Vector2 = o[key]
			var mid := String(o.get("mid", ""))
			var near: bool = mid == key or mid == "both" or _on_route(route, v)
			if not _supported(m, v) or not near:
				bad.append("%s %s %s (supported %s, near route %s)" % [o["name"], key, str(v), str(_supported(m, v)), str(near)])
	for b in bad:
		print("    optional: ", b)
	t.ok(bad.is_empty(), "%s: optional routes leave from and rejoin the main path (%d problems)" % [tag, bad.size()])
	# ---- toys, real physics
	var fails: Array = []
	var oi := 0
	for o in opts:
		var toy: Node3D = o["toy"]
		var kind := String(o["kind"])
		var res := ""
		if t.shooting:
			var fv: Vector2 = o["from"]
			_put_p(t, Vector3(fv.x, fv.y + 0.3, 0))
			await t.wait_phys(40)
			await t.shot("lb_%s_opt_%02d" % [tag, oi])
		oi += 1
		if toy == null or not is_instance_valid(toy):
			fails.append("%s: toy missing" % o["name"])
			continue
		match kind:
			"spring", "super":
				var tp: Vector3 = toy.global_position
				var top: float = float(toy.get("top")) if toy.get("top") != null else 0.8
				_put_p(t, Vector3(tp.x, tp.y + top + 0.6, 0))
				if kind == "super":
					t.hold(0, "jump", true)
				var hi: float = await _peak(t, p, 100)
				t.hold(0, "jump", false)
				if hi < float(o["goal"]) + 0.4:
					res = "peak %.2f < %.2f" % [hi, float(o["goal"]) + 0.4]
			"updraft":
				var rc: Rect2 = toy.get("rect")
				_put_p(t, Vector3(rc.get_center().x, rc.position.y + 0.1, 0))
				var hi2: float = await _peak(t, p, 160)
				if hi2 < float(o["goal"]) + 0.4:
					res = "peak %.2f < %.2f" % [hi2, float(o["goal"]) + 0.4]
			"chain":
				var cx: float = toy.global_position.x
				var yb: float = float(toy.get("y_bottom"))
				_put_p(t, Vector3(cx, yb + 1.2, 0), Vector3(0, 2, 0))
				await t.wait_phys(3)
				if p.get("held_by") != toy:
					res = "no grab"
				else:
					BsInput.stick(100, Vector2(0, 1))
					var topped: bool = await t.wait_until(func(): return int(toy.get("tops")) >= 1, 400)
					BsInput.stick(100, Vector2.ZERO)
					await t.wait_until(func(): return bool(p.get("on_ground")), 200)
					if not topped or p.global_position.y < (o["to"] as Vector2).y - 0.4:
						res = "climb ended at %s (topped %s)" % [str(p.global_position), str(topped)]
			"zip":
				var z0: Vector3 = toy.point(1.0)
				_put_p(t, z0 + Vector3(0, -1.9, 0), Vector3(3, 0, 0))
				await t.wait_phys(3)
				if p.get("held_by") != toy:
					res = "no grab"
				else:
					var ended: bool = await t.wait_until(func(): return p.get("held_by") == null, 600)
					await t.wait_until(func(): return bool(p.get("on_ground")), 300)
					var to: Vector2 = o["to"]
					if not ended or p.global_position.y < to.y - 0.4 or absf(p.global_position.x - to.x) > 8.0:
						res = "zip ended at %s" % str(p.global_position)
			"swing":
				var bp: Vector3 = toy.bar_pos()
				_put_p(t, bp + Vector3(-0.3, -1.9, 0), Vector3(5, 0, 0))
				await t.wait_phys(3)
				if p.get("held_by") != toy:
					res = "no grab"
				else:
					var to2: Vector2 = o["to"]
					BsInput.stick(100, Vector2(1, 0))
					var landed := false
					for f in 1500:
						await t.wait_phys(1)
						var hb = p.get("held_by")
						if hb != null and hb.get("theta") != null and float(hb.theta) > 0.35 and float(hb.omega) > 0.3:
							t.press(0, "jump", 2)
						if hb == null and bool(p.get("on_ground")) and f > 10:
							landed = true
							break
					BsInput.stick(100, Vector2.ZERO)
					if not landed or p.global_position.x < to2.x - 4.0 or p.global_position.y < to2.y - 0.4:
						res = "swing run ended at %s" % str(p.global_position)
		if res != "":
			fails.append("%s (%s): %s" % [o["name"], kind, res])
		await t.wait_phys(20)
	for f in fails:
		print("    toy: ", f)
	t.ok(fails.is_empty(), "%s: every side-route toy works with real physics (%d tried, %d failed)" % [tag, opts.size(), fails.size()])
	# ---- secrets
	var sbad: Array = []
	for sc in secs:
		var sp: Vector2 = sc["pos"]
		var crate := false
		for c in main.get_tree().get_nodes_in_group("bs_crate"):
			var cp: Vector3 = (c as Node3D).global_position
			if absf(cp.x - sp.x) < 1.5 and absf(cp.y - sp.y) < 0.6:
				crate = true
		if t.shooting:
			_put_p(t, Vector3(sp.x - 0.8, sp.y + 0.3, 0))
			await t.wait_phys(40)
			await t.shot("lb_%s_secret_%s" % [tag, String(sc["name"]).replace(" ", "_")])
		if not _supported(m, sp) or not crate:
			sbad.append("%s at %s (ledge %s, prize %s)" % [sc["name"], str(sp), str(_supported(m, sp)), str(crate)])
	for b in sbad:
		print("    secret: ", b)
	t.ok(secs.size() >= 2 and sbad.is_empty(), "%s: %d tough secret ledges, each with a prize (%d problems)" % [tag, secs.size(), sbad.size()])
	# ---- grottos
	var gbad: Array = []
	for g in grs:
		if g == null or not is_instance_valid(g):
			gbad.append("missing")
			continue
		var room: Rect2 = g.get("room")
		for r in route:
			var rp: Vector2 = r[0]
			if room.grow(0.2).has_point(rp + Vector2(0, 0.5)):
				gbad.append("%s: route point %s inside the room" % [g.get("id"), str(rp)])
		_put_p(t, Vector3(room.get_center().x, room.position.y + 0.4, 0))
		await t.wait_phys(45)
		var fp := p.global_position
		if not room.grow(0.3).has_point(Vector2(fp.x, fp.y + 0.2)):
			gbad.append("%s: a hero can't stand in the room (ended at %s, room %s)" % [g.get("id"), str(fp), str(room)])
		if t.shooting:
			await t.shot("lb_%s_grotto_%s" % [tag, str(g.get("id"))])
	for b in gbad:
		print("    grotto: ", b)
	var want := 3 if idx == 3 else 2
	t.ok(grs.size() == want and gbad.is_empty(), "%s: %d grottos placed, off the main path, standable (%d problems)" % [tag, grs.size(), gbad.size()])
	main.god = false


## Co-op smoke: 4 heroes get 4 jet pods at the M4 hatch; 2 heroes on M3 both get
## scooped onto the rocket deck for the ride, which clears the mission.
static func _coop(t) -> void:
	await t.start(4, "easy", 4)
	var m = t.main.mission
	if m.has_method("_spawn_pods"):
		m._spawn_pods()
		await t.wait_phys(3)
		var pods := 0
		for v in t.main.get_tree().get_nodes_in_group("bs_vehicle"):
			if str(v.get("kind")) == "jet_pod" or str(v.get_script().resource_path).ends_with("bs_veh_jet_pod.gd"):
				pods += 1
		t.ok(pods >= 4, "co-op: 4 players get 4 jet pods (%d)" % pods)
	await t.start(2, "easy", 3)
	m = t.main.mission
	t.main.god = true
	if m.has_method("_start_ride"):
		# stand both heroes in the boss arena first (as if the crane just went down);
		# skip the mission's x-events so the jump doesn't fire every wave and lock at once
		m.ev_i = m.events.size()
		t.main.cam.cx = 588.0
		t.main.cam.cy = 42.5 + 3.2
		t.main.cam._apply(0.0)
		t.put(0, Vector3(586.0, 43.0, 0))
		t.put(1, Vector3(580.0, 43.0, 0))
		await t.wait_phys(20)
		m._start_ride()
		await t.wait_phys(60 * 4)
		var on_deck := 0
		print("    co-op ride: players at %s, cam %s" % [str(t.main.players.map(func(q): return (q as Node3D).global_position)), str(t.main.screen_rect())])
		for p in t.main.players:
			if (p as Node3D).global_position.y >= m.TOP - 0.6 and (p as Node3D).global_position.x >= m.DECK_X0 - 0.5:
				on_deck += 1
		t.ok(on_deck == 2, "co-op: both heroes scooped onto the rocket deck (%d)" % on_deck)
		await t.wait_until(func(): return float(m.ride_t) > 9.0, 60 * 20)   # (after liftoff at 6.6)
		t.ok(float(m.get("_fall_v")) > 0.0, "co-op: the rocket lifts off")
		m.ride_t = maxf(float(m.ride_t), 35.0)
		var cleared: bool = await t.wait_until(func(): return t.main.state != "playing", 60 * 20)
		t.ok(cleared, "co-op: the rocket ride ends the mission")
	t.main.god = false


static func _mission(t, idx: int) -> void:
	var tag := "m%d" % idx
	await t.start(1, "easy", idx)
	var main = t.main
	var m = main.mission
	var path := String((m.get_script() as Script).resource_path) if m != null and m.get_script() != null else ""
	t.ok(path.ends_with("bs_m%d.gd" % idx), "%s: mission script loads (%s)" % [tag, path])
	if not path.ends_with("bs_m%d.gd" % idx):
		return
	t.ok(main.state == "playing", "%s: playing after build" % tag)
	# ---------------------------------------------------------------- events
	var evs: Array = m.events
	var sorted := true
	var known := true
	var has_boss := false
	var items := {}
	for i in evs.size():
		var e: Dictionary = evs[i]
		if i > 0 and float(e.get("x", 0.0)) < float((evs[i - 1] as Dictionary).get("x", 0.0)):
			sorted = false
		if not KNOWN.has(String(e.get("type", ""))):
			known = false
			print("    unknown event ", e)
		if String(e.get("type", "")) == "boss":
			has_boss = true
		if String(e.get("type", "")) in ["crate", "captive"]:
			items[String(e.get("item", ""))] = true
	var yev = m.get("yevents")
	if yev is Array:
		for ye in yev:
			var ev: Dictionary = (ye as Dictionary)["ev"]
			if String(ev.get("type", "")) in ["crate", "captive"]:
				items[String(ev.get("item", ""))] = true
			if String(ev.get("type", "")) == "boss":
				has_boss = true
	for c in main.get_tree().get_nodes_in_group("bs_crate"):
		var it = c.get("item")
		if it != null:
			items[String(it)] = true
	t.ok(sorted, "%s: events sorted by x after begin" % tag)
	t.ok(known, "%s: all event types known" % tag)
	t.ok(has_boss, "%s: has a boss event" % tag)
	var missing: Array = []
	for w in WEAPONS:
		if not items.has(w):
			missing.append(w)
	t.ok(missing.is_empty(), "%s: every weapon appears (missing %s)" % [tag, str(missing)])
	# ---------------------------------------------------------------- route
	var route: Array = m.get("route") if m.get("route") is Array else []
	t.ok(route.size() > 10, "%s: route authored (%d footholds)" % [tag, route.size()])
	var bad: Array = []
	for i in route.size():
		var r: Array = route[i]
		var p: Vector2 = r[0]
		var flag := String(r[1])
		if flag == "" and not _supported(m, p):
			bad.append("unsupported %s" % str(p))
		if i == 0:
			continue
		var q: Vector2 = (route[i - 1] as Array)[0]
		if flag in ["lift", "space", "free"] or String((route[i - 1] as Array)[1]) in ["space", "free"]:
			continue
		var dy := p.y - q.y
		var dx := absf(p.x - q.x)
		if flag == "slope":
			continue
		if absf(dy) < 0.05:
			var why := _walk(m, q, p)
			if why.begins_with("wall") or (why != "" and dx > 4.4):
				bad.append("%s -> %s: %s" % [str(q), str(p), why])
		else:
			var max_dx2 := 4.4 - dy * 0.45 if dy > 0.0 else 4.4 + (-dy) * 0.6
			if dy > 2.2:
				bad.append("%s -> %s: rise %.2f too high" % [str(q), str(p), dy])
			elif dx > max_dx2:
				bad.append("%s -> %s: jump %.2f too far" % [str(q), str(p), dx])
	for b in bad:
		print("    route: ", b)
	t.ok(bad.is_empty(), "%s: route walkable/jumpable (%d problems)" % [tag, bad.size()])
	var max_x := -1e9
	var max_y := -1e9
	for r in route:
		max_x = maxf(max_x, (r[0] as Vector2).x)
		max_y = maxf(max_y, (r[0] as Vector2).y)
	var unreach := 0
	for e in evs:
		if float((e as Dictionary).get("x", 0.0)) > max_x + 18.0:
			unreach += 1
			print("    unreachable event ", e)
	t.ok(unreach == 0, "%s: all events within reach of the route" % tag)
	# ---------------------------------------------------------------- traversal
	main.god = true
	var boss_seen := false
	var boss_kind := "fallback or none"
	var shot_n := 0
	var next_shot := 0.0
	var steps := 0
	var p0 = t.player(0)
	var hops := 0
	var hop_fail: Array = []
	for i in route.size():
		if main.state != "playing":
			break
		var a: Vector2 = (route[maxi(0, i - 1)] as Array)[0]
		var b: Vector2 = (route[i] as Array)[0]
		var fl := String((route[i] as Array)[1])
		var fla := String((route[maxi(0, i - 1)] as Array)[1])
		var space_gap: bool = fl == "space" and fla == "space" and absf(b.x - a.x) > 3.0 and _walk(m, a, b) != ""
		if i > 0 and ((b.y - a.y > 0.9 and fl == "" and fla != "lift") or space_gap) and a.x >= m.spawn.x and not main.cam.locked:
			hops += 1
			_kill_all(main, m)
			if not await _hop(t, main, a, b, space_gap):
				hop_fail.append("%s -> %s ended at %s" % [str(a), str(b), str(p0.global_position)])
		var n := maxi(1, int(ceil(a.distance_to(b) / 1.6)))
		for k in n:
			var f := float(k + 1) / float(n)
			var pos := a.lerp(b, f)
			if pos.x < m.spawn.x - 1.0:
				continue
			if pos.y < main.cam.bottom_edge() + 1.5 or pos.y > main.cam.top_edge() - 2.0:
				main.cam.cy = pos.y + 3.2   # test-only: keep the camera with the teleports
			var catch_up := 0
			while pos.x > main.cam.right_edge() - 1.0 and catch_up < 900 and main.state == "playing":
				if p0.get("held_by") != null:
					p0.release(Vector3.ZERO)
				t.put(0, Vector3(main.cam.right_edge() - 1.0, pos.y + 0.4, 0))
				await t.wait_phys(2)
				catch_up += 2
				if main.cam.locked:
					break
			if p0.get("held_by") != null:
				p0.release(Vector3.ZERO)   # teleports can land in a chain / zip: let go
			if p0.get("in_vehicle") == null:
				t.put(0, Vector3(minf(pos.x, main.cam.right_edge() - 0.6), pos.y + 0.4, 0))
			await t.wait_phys(3)
			steps += 1
			if steps % 100 == 0:
				print("    dbg step %d put %s -> %s vel %s inveh %s" % [steps, str(pos), str(p0.global_position), str(p0.velocity), str(p0.get("in_vehicle"))])
			if t.shooting and pos.x >= next_shot:
				next_shot = pos.x + (48.0 if idx == 3 else 45.0)
				await t.wait_phys(50)
				await t.shot("lb_%s_%02d" % [tag, shot_n])
				shot_n += 1
			_kill_all(main, m)
			var guard := 0
			while main.cam.locked and main.state == "playing" and guard < 2400:
				if m.boss != null and is_instance_valid(m.boss):
					boss_seen = true
					boss_kind = str(m.boss.get("boss_name"))
					if t.shooting and guard == 120:
						await t.shot("lb_%s_boss" % tag)
					if guard > 150 and m.boss.has_signal("defeated") and not m.boss_done:
						m.boss.emit_signal("defeated")
				elif m.get("boss_started") == true or _has_big(main):
					boss_seen = true
				_kill_all(main, m, guard < 150 and m.boss != null)
				await t.wait_phys(4)
				guard += 4
				if m.get("ride") == true:
					break
			if m.get("ride") == true:
				break
		if m.get("ride") == true:
			break
	for hf in hop_fail:
		print("    real jump failed: ", hf)
	t.ok(hop_fail.is_empty(), "%s: real-physics jumps up each step (%d tried, %d failed)" % [tag, hops, hop_fail.size()])
	print("    end of route: player %s cam %s ev_i %d/%d locked %s" % [str(p0.global_position), str(main.screen_rect()), m.ev_i, m.events.size(), str(main.cam.locked)])
	if m.get("boss_started") != null:
		boss_seen = boss_seen or bool(m.get("boss_started"))
	t.ok(boss_seen, "%s: boss spawned (%s)" % [tag, boss_kind])
	# M3 finale ride (or any timed outro): wait for the clear, snapping a few shots
	var waited := 0
	while main.state == "playing" and waited < 60 * 70:
		_kill_all(main, m)
		await t.wait_phys(10)
		waited += 10
		# (no pictures wanted: skip the middle of the rocket ride once it has lifted off;
		# keeps the whole step file inside the runner's 6-minute budget)
		if not t.shooting and m.get("ride") == true and float(m.ride_t) > 9.0 and float(m.ride_t) < 35.0:
			m.ride_t = 35.0
		if t.shooting and waited % 600 == 0 and waited <= 2400:
			await t.shot("lb_%s_ride_%02d" % [tag, waited / 600])
	t.ok(main.state == "clear" or bool(m.cleared), "%s: mission clears (state %s, %d steps)" % [tag, main.state, steps])
	main.god = false


## A real jump with the hero's physics: stand at a, hold toward b (if it's sideways) and
## hold jump; it passes when the hero lands at b's height.
static func _hop(t, main, a: Vector2, b: Vector2, space: bool = false) -> bool:
	var pl = t.player(0)
	if pl.get("held_by") != null:
		pl.release(Vector3.ZERO)
	if a.y < main.cam.bottom_edge() + 1.5 or a.y > main.cam.top_edge() - 4.0:
		main.cam.cy = a.y + 3.2
	t.put(0, Vector3(a.x, a.y + 0.15, 0))
	await t.wait_phys(12)
	var dir := ""
	if b.x > a.x + 0.3:
		dir = "right"
	elif b.x < a.x - 0.3:
		dir = "left"
	t.hold(0, "jump", true)
	if dir != "":
		t.hold(0, dir, true)
	var ok := false
	for f in (240 if space else 100):
		await t.wait_phys(1)
		if space and f == 14:
			t.hold(0, "jump", false)   # zero-g: a short jet puff, then drift across
		if space and absf(pl.global_position.x - b.x) < 2.5 and pl.global_position.y > b.y - 0.5:
			ok = true   # made it across (it may still be drifting down onto the chunk)
			break
		if f > 6 and bool(pl.get("on_ground")):
			ok = absf(pl.global_position.y - b.y) < 0.35
			break
		if dir != "" and absf(pl.global_position.x - b.x) < (2.5 if space else 0.6):
			t.hold(0, dir, false)
	t.hold(0, "jump", false)
	if dir != "":
		t.hold(0, dir, false)
	await t.wait_phys(2)
	return ok


## true when v lies on the main path: between two route footholds at the same height
## (or within 1 m of one)
static func _on_route(route: Array, v: Vector2) -> bool:
	for i in route.size():
		var a: Vector2 = (route[i] as Array)[0]
		if absf(a.y - v.y) < 0.3 and absf(a.x - v.x) < 1.0:
			return true
		if i == 0:
			continue
		var b: Vector2 = (route[i - 1] as Array)[0]
		if absf(a.y - v.y) < 0.3 and absf(b.y - v.y) < 0.3 and v.x >= minf(a.x, b.x) - 1.0 and v.x <= maxf(a.x, b.x) + 1.0:
			return true
	return false


static func _has_big(main) -> bool:
	for e in main.get_tree().get_nodes_in_group("bs_enemy"):
		if e.get("big") == true:
			return true
	return false


static func _kill_all(main, m, spare_boss: bool = false) -> void:
	for e in main.get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e) or e == m.boss:
			continue
		var al = e.get("alive")
		if al != null and not bool(al):
			continue
		if e.has_method("bs_hit"):
			e.bs_hit(999.0, (e as Node3D).global_position, "boom", null)
	if not spare_boss and m.boss != null and is_instance_valid(m.boss) and m.boss.has_signal("defeated") and not m.boss_done:
		pass


static func _supported(m, p: Vector2) -> bool:
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, p.y + 0.4, 0), Vector3(p.x, p.y - 0.45, 0), 1)
	if not space.intersect_ray(q).is_empty():
		return true
	for pl in m.get_tree().get_nodes_in_group("bs_platform"):
		var tp: Vector3 = pl.plat_top()
		if p.x >= tp.x - 0.3 and p.x <= tp.y + 0.3 and absf(tp.z - p.y) < 0.15:
			return true
	return false


## "" when you can walk from a to b (same height): ground under every half metre and no
## wall at chest height (crates don't count: you shoot them).
static func _walk(m, a: Vector2, b: Vector2) -> String:
	var n := int(absf(b.x - a.x) / 0.5)
	for i in n + 1:
		var x := lerpf(a.x, b.x, float(i) / maxf(1.0, float(n)))
		if not _supported(m, Vector2(x, a.y)):
			return "gap at x=%.1f" % x
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for k in 8:
		var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, a.y + 0.9, 0), Vector3(b.x, a.y + 0.9, 0), 1, ex)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return ""
		var col = hit["collider"]
		var par = col.get_parent() if col != null else null
		if par != null and (par.is_in_group("bs_crate") or par.is_in_group("bs_hittable")):
			ex.append(hit["rid"])
			continue
		return "wall at %s" % str(hit["position"])
	return ""


## Escape pockets (LEVELS-A, from BOTS' ideal-input probe): every spot a hero can end up
## on has a next foothold within a plain jump (2.4 m up). Rays hit solids + jump-throughs.
static func _top_at(m: Node3D, x: float, y_hi: float, y_lo: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y_hi, 0), Vector3(x, y_lo, 0), 1 | 2)
	var h := m.get_world_3d().direct_space_state.intersect_ray(q)
	return (h["position"] as Vector3).y if not h.is_empty() else -999.0


static func _pockets(t) -> void:
	await t.start(1, "easy", 4)
	await t.wait_phys(3)
	var m: Node3D = t.main.mission
	var c0 := _top_at(m, 287.0, 10.9, 9.5)            # the breach exit ceiling's top
	var s1 := _top_at(m, 289.2, c0 + 2.4, c0 + 0.3)   # the escape step
	var r2 := _top_at(m, 291.0, s1 + 2.4, s1 + 0.3)   # the garden roof (roof guard drops you in)
	t.ok(c0 > 9.0 and s1 > c0 + 0.3 and r2 > s1 + 0.3, "M4: the breach exit-ceiling pocket (x 289) is escapable: %.1f -> %.1f -> %.1f" % [c0, s1, r2])
	await t.start(1, "easy", 3)
	await t.wait_phys(3)
	m = t.main.mission
	var g0 := _top_at(m, 536.0, 41.3, 40.0)           # last gantry scaffold
	var g1 := _top_at(m, 540.2, g0 + 2.4, g0 + 0.3)   # the half-step
	var g2 := _top_at(m, 542.0, g1 + 2.4, g1 + 0.3)   # the launch deck
	t.ok(g0 > 40.0 and g1 > g0 + 0.3 and g2 > g1 + 0.3, "M3: gantry top has a half-step to the deck: %.1f -> %.1f -> %.1f" % [g0, g1, g2])


## the Fuel Farm KA-BOOM: real fireballs (core + ring + debris, then smoke), every tank goes
static func _kaboom(t) -> void:
	await t.start(1, "easy", 3)
	var m: Node3D = t.main.mission
	_put_p(t, Vector3(296.0, 2.0, 0.0))
	await t.wait_phys(220)   # let the MISSION START banner go
	m.call("_chain_start")
	var shots := [62, 75, 95, 130, 200]
	var f := 0
	var most := 0
	for at in shots:
		while f < int(at):
			await t.wait_phys(1)
			f += 1
			# walk the hero along without resetting the camera (real framing in the shots)
			var hp: Node3D = t.player(0)
			hp.global_position.x = 296.0 + f * 0.1
			most = maxi(most, _fireballs(m))
		await t.shot("lb_m3_kaboom_%03d" % int(at))
	t.ok(most >= 2, "M3: the KA-BOOM spawns its own fireballs (peak %d at once)" % most)
	await t.wait_phys(260)
	var hidden := 0
	for tk in m.get("_tanks"):
		if not (tk as Node3D).visible:
			hidden += 1
	t.ok(hidden >= 6, "M3: the chain reaction pops the tank farm (%d tanks)" % hidden)
	t.ok(_fireballs(m) == 0, "M3: the fireballs clean up after themselves (%d left)" % _fireballs(m))


static func _fireballs(m: Node) -> int:
	var n := 0
	for c in m.get_children():
		if c.has_meta("fireball"):
			n += 1
	return n
