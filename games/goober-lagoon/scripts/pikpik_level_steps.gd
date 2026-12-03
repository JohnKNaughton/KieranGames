extends RefCounted
## Checks for Pikpik Island's level (pikpik_island / tasks / foes.gd): the map's
## graph against the real nav grid in every state you can reach, gates and the
## right types, treasures, the whole island in order, save and load, rewards.
## Driven by side_steps.gd; alone: side_test.tscn -- --steps=pikpik_level. The
## real-squad playthrough (play) is in pikpik_test.tscn.

const TYPES := ["toasty", "soggy", "zippy"]
const POD_N := 10


## Game.flags with only these challenges done, and the island to match.
static func _state(isle, done: Array) -> void:
	for k in Game.flags.keys():
		if str(k).begins_with("pik_g_") or str(k).begins_with("pik_pod_"):
			Game.flags.erase(k)
	for id in done:
		if str(id).begins_with("seed_"):
			Game.flags["pik_pod_" + str(id).substr(5)] = true
		else:
			Game.flags["pik_g_" + str(id)] = true
	isle.apply_flags()
	isle._flush_reach()


static func _pods(done: Array) -> Array:
	return TYPES.filter(func(t): return t == "toasty" or ("seed_" + t) in done)


## What the PREREQ table says can be done next.
static func _table(isle, done: Array) -> Array:
	var out: Array = []
	for id in isle.PREREQ:
		var p: Array = isle.PREREQ[id]
		if id in done:
			continue
		var ok: bool = (p[0] as Array).all(func(g): return g in done)
		ok = ok and (p[2] as Array).all(func(t): return ("seed_" + str(t)) in done)
		if ok:
			out.append(id)
	out.sort()
	return out


static func _in(isle, type: String, p: Vector3) -> bool:
	var r: PackedByteArray = isle.reach.get(type, PackedByteArray())
	var k: int = isle._cell(p.x, p.z)
	return not r.is_empty() and k >= 0 and r[k] != 0


## Can the Pikpiks you are sure to have (10 a Pod) get `need` workers to it?
static func _can_work(isle, t, done: Array) -> bool:
	var got := 0
	for ty in _pods(done):
		if not t.types.is_empty() and not ty in t.types:
			continue
		var n := 0
		for q in t.pts:
			if _in(isle, ty, q):
				n += 1
		got += mini(POD_N, n)
	return got >= t.need and t.accepts(str(t.types[0]) if not t.types.is_empty() else "toasty")


static func _can_carry(isle, t, done: Array) -> bool:
	if not t.accepts(str(t.types[0]) if not t.types.is_empty() else "toasty"):
		return false
	var to: Vector3 = isle.to_local(t.carry_to())
	var got := 0
	for ty in _pods(done):
		if (t.types.is_empty() or ty in t.types) and _in(isle, ty, t.home) and _in(isle, ty, to):
			got += POD_N
	return got >= t.need


## What the ground, gates and floods say can be done next.
static func _ground(isle, done: Array) -> Array:
	var out: Array = []
	for id in isle.PREREQ:
		if id in done:
			continue
		var ok := false
		match id:
			"cage":
				ok = _can_carry(isle, isle.tasks["key"], done)
			"seed_soggy", "seed_zippy":
				ok = _can_carry(isle, isle.tasks[id], done)
			"taps":
				ok = _can_work(isle, isle.tasks["tap_hot"], done) and _can_work(isle, isle.tasks["tap_cold"], done)
			"jar":
				ok = _can_work(isle, isle.tasks["stove"], done) and _can_work(isle, isle.tasks["pump"], done) and _can_work(isle, isle.tasks["coil"], done)
			"boss":
				ok = _pods(done).any(func(ty): return _in(isle, ty, isle._boss().home))
			"ramp":   # up on the ledge: a Zippy has to be thrown there
				var t = isle.tasks["ramp"]
				var from: Vector3 = isle.to_global(Vector3(-46, isle.ground_y(-46, 27), 27))
				var n := 0
				for q in t.pts:
					if isle.throw_ok(from, isle.to_global(q), "zippy"):
						n += 1
				ok = "zippy" in _pods(done) and _in(isle, "", Vector3(-46, 0, 27)) and n >= t.need
			_:
				ok = _can_work(isle, isle.tasks[id], done)
		if ok:
			out.append(id)
	out.sort()
	return out


## Every state reachable by the table: key -> done list.
static func _all_states(isle) -> Dictionary:
	var states := {"": []}
	var todo: Array = [[]]
	while not todo.is_empty():
		var d: Array = todo.pop_back()
		for id in _table(isle, d):
			var n: Array = d.duplicate()
			n.append(id)
			n.sort()
			var key := ",".join(n)
			if not states.has(key):
				states[key] = n
				todo.append(n)
	return states


## How far a captain has to stand from a task.
static func _captain_gap(isle, p: Vector3) -> float:
	var k: int = isle._near_reached(isle.reach[""], p, 16)
	if k < 0:
		return 99.0
	var n: int = isle.N
	return Vector2(k % n - isle.HALF - p.x, k / n - isle.HALF - p.z).length()


static func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


static func run(T) -> void:
	var isle = T.world.pikpik_isle if "pikpik_isle" in T.world else null
	T.check("pikpik: the island is at (0,5), on the chart and in the Journal", isle != null and Game.cell_of(isle.global_position) == Vector2i(0, 5) and Game.island_kinds.get(Vector2i(0, 5), "") == "pikpik" and load("res://scripts/activities.gd").of("Pikpik Island").size() >= 4)
	if isle == null:
		return
	var saved: Dictionary = Game.flags.duplicate(true)
	isle.guard = false
	for k in Game.flags.keys():
		if str(k).begins_with("pik_"):
			Game.flags.erase(k)
	_state(isle, [])
	T.check("pikpik: theme registered, terrain can't be climbed", Music._kind_theme.has("pikpik") and isle.has_meta("no_climb"))
	_placement(T, isle)
	_graph(T, isle)
	_rules(T, isle)
	await _gates(T, isle)
	await _saveload(T, isle)
	await _treasures(T, isle)
	await _arrival(T, isle)
	# as before
	T.boat.global_position = T.home.boat_point()
	T.tp(T.home.spawn_point())
	await T.frames(10)
	Game.flags = saved
	isle.apply_flags()
	isle._flush_reach()
	isle.guard = true
	await T.idle()


static func _placement(T, isle) -> void:
	var bad: Array = []
	_state(isle, isle.PREREQ.keys())
	for id in isle.tasks:
		var t = isle.tasks[id]
		if t.task_kind == "carry":
			if not isle.walkable(t.home.x, t.home.z, str(t.types[0]) if not t.types.is_empty() else "toasty"):
				bad.append(id + " start")
			continue
		var n := 0
		for q in t.pts:
			if isle.walkable(q.x, q.z, str(t.types[0]) if not t.types.is_empty() else "toasty"):
				n += 1
		if n < t.need or t.pts.size() < t.need:
			bad.append("%s %d/%d" % [id, n, t.need])
	for pl in isle.PELLETS:
		if not isle.walkable(pl[0], pl[1], "soggy"):
			bad.append("pellet " + str(pl))
	for f in isle.foes:
		if not isle.walkable(f.home.x, f.home.z, "soggy"):
			bad.append("foe " + f.id)
	T.check("pikpik: every task, treasure, pellet and foe stands on walkable ground", bad.is_empty(), str(bad))
	var few := true
	for tid in isle.TREASURES:
		few = few and int(isle.TREASURES[tid][3]) <= (30 if (isle.TREASURES[tid][4] as Array).is_empty() else POD_N)
	T.check("pikpik: 12 treasures, none needing more Pikpiks than you're sure to have", isle.TREASURES.size() == 12 and few)
	var lost: Array = []
	for tid in isle.TREASURES:
		if not _can_carry(isle, isle.treasures[tid], isle.PREREQ.keys()):
			lost.append(tid)
	T.check("pikpik: every treasure can be carried to a Pod", lost.is_empty(), str(lost))


## The table against the ground, in every state there is.
static func _graph(T, isle) -> void:
	var states := _all_states(isle)
	var bad: Array = []
	var dead: Array = []
	var gap_bad := {}
	for key in states:
		var d: Array = states[key]
		_state(isle, d)
		var a := _table(isle, d)
		var b := _ground(isle, d)
		if a != b and bad.size() < 4:
			bad.append("[%s] table %s ground %s" % [key, str(a), str(b)])
		if a.is_empty() and d.size() < isle.PREREQ.size():
			dead.append(key)
		for id in a:
			var ps: Array = []
			match id:
				"cage": ps = [isle.tasks["key"].home]
				"seed_soggy", "seed_zippy": ps = [isle.tasks[id].home]
				"taps": ps = [isle.tasks["tap_hot"].home, isle.tasks["tap_cold"].home]
				"jar": ps = [isle.tasks["stove"].home, isle.tasks["pump"].home, isle.tasks["coil"].home]
				"boss": ps = [isle._boss().home]
				_: ps = [isle.tasks[id].home]
			for p in ps:
				var g := _captain_gap(isle, p)
				if g > 9.0:
					gap_bad[id] = g
	print("      pikpik: %d reachable states" % states.size())
	T.check("pikpik: in every reachable state the ground agrees with the gate table", bad.is_empty(), str(bad))
	T.check("pikpik: no reachable state is a dead end", dead.is_empty() and states.has(",".join(_sorted(isle.PREREQ.keys()))), str(dead))
	T.check("pikpik: a captain can always stand within a throw of what can be done", gap_bad.is_empty(), str(gap_bad))
	# a captain alone over the canal, with only Toasties: nothing there opens
	_state(isle, ["wall"])
	var tide := Vector3(48, 0, -17)
	T.check("pikpik: Wren can wade the canal, Toasties can't, and nothing over there can be skipped", _in(isle, "", tide) and not _in(isle, "toasty", tide) and _ground(isle, ["wall"]) == ["bridge"], str(_ground(isle, ["wall"])))
	# the timid order too: every shortcut left shut still gets you to the end
	var must: Array = isle.PREREQ.keys().filter(func(k): return not k in ["bramble", "cork", "drawer", "sugar", "ramp"])
	_state(isle, must)
	T.check("pikpik: the Golden Teapot needs no shortcut", _can_carry(isle, isle.treasures["teapot"], must))


static func _rules(T, isle) -> void:
	var W := func(x: float, z: float) -> Vector3: return isle.to_global(Vector3(x, isle.ground_y(x, z), z))
	_state(isle, [])
	T.check("pikpik: no throw over the crumb wall", not isle.throw_ok(W.call(0, -47), W.call(0, -38), "zippy") and isle.throw_ok(W.call(0, -50), W.call(2, -57), "toasty"))
	_state(isle, ["wall"])
	T.check("pikpik: throws pass an open gate", isle.throw_ok(W.call(0, -47), W.call(0, -38), "toasty"))
	T.check("pikpik: only Soggies fly out over a pool", not isle.throw_ok(W.call(21, -23), W.call(31, -24), "toasty") and isle.throw_ok(W.call(21, -23), W.call(31, -24), "soggy"))
	T.check("pikpik: only Toasties fly through the jets", not isle.throw_ok(W.call(-53, -39), W.call(-56, -48), "soggy") and isle.throw_ok(W.call(-53, -39), W.call(-56, -48), "toasty"))
	T.check("pikpik: only Zippies reach the ledge", isle.throw_ok(W.call(-46, 27), W.call(-54, 31.5), "zippy") and not isle.throw_ok(W.call(-46, 27), W.call(-54, 31.5), "toasty") and not isle.throw_ok(W.call(-46, 27), W.call(-54, 31.5), "soggy"))
	T.check("pikpik: no throw over a hedge bank or the gully", not isle.throw_ok(W.call(-12, -32), W.call(-1, -40), "zippy") and not isle.throw_ok(W.call(-20, -22), W.call(-31, -24), "zippy"))
	# bubbles: only for a Pikpik cut off from its own Pod
	_state(isle, ["wall", "bridge", "valve", "seed_soggy", "canal", "cage", "seed_zippy", "spark", "fence"])
	var rp: Vector3 = isle.rescue_point(W.call(-54, 32), "zippy", W.call(-45, 26))
	T.check("pikpik: a Zippy stuck on the ledge bubbles down beside its captain", rp.is_finite() and rp.distance_to(W.call(-45, 26)) < 4.0, str(rp))
	T.check("pikpik: nobody is bubbled over a pool or a fire to a captain", not isle.rescue_point(W.call(0, -24), "toasty", W.call(46, -24)).is_finite() and not isle.rescue_point(W.call(-60, -27), "soggy", W.call(-70, -27)).is_finite())
	_state(isle, ["wall"])
	rp = isle.rescue_point(W.call(34, -25), "toasty", W.call(34, -22))
	T.check("pikpik: a Toasty that lands over the canal bubbles back to its own side", rp.is_finite() and isle.to_local(rp).x < 24.0, str(rp))
	# hazards
	var hz := {"fire": W.call(-55, -43.5), "shock": W.call(-18, 22.5), "water": W.call(46, -30)}
	var hits := {}
	for h in T.main.get_tree().get_nodes_in_group("pik_hazard"):
		for k in hz:
			if h.hits(hz[k]) == k:
				hits[k] = true
	T.check("pikpik: fire, shock and deep water are hazards while live", hits.size() == 3, str(hits))
	_state(isle, ["wall", "bridge", "valve"])
	var off := true
	for h in T.main.get_tree().get_nodes_in_group("pik_hazard"):
		if h.hits(hz["fire"]) != "":
			off = false
	T.check("pikpik: the valve turns the jets off", off and isle.walkable(-55, -43.5, "soggy"))


## Each gate: refuses the wrong types, opens by work, stays open.
static func _gates(T, isle) -> void:
	_state(isle, isle.PREREQ.keys().filter(func(k): return str(k).begins_with("seed_")))
	var wrong: Array = []
	for id in isle.tasks:
		var t = isle.tasks[id]
		for ty in TYPES:
			var want: bool = t.types.is_empty() or ty in t.types
			if not want and t.accepts(ty):
				wrong.append("%s takes %s" % [id, ty])
			if want and not t.enabled.is_valid() and not t.done and not t.accepts(ty):
				wrong.append("%s refuses %s" % [id, ty])
	T.check("pikpik: every task takes its own types and refuses the others", wrong.is_empty(), str(wrong))
	var stuck: Array = []
	_state(isle, [])
	for id in isle.PREREQ:
		if not isle.tasks.has(id) or isle.tasks[id].hold or isle.tasks[id].task_kind != "work":
			continue
		var t = isle.tasks[id]
		var n0: int = isle.gate_ids.find(id)
		var shut: bool = n0 < 0 or not isle.gate_open[n0]
		for i in 400:
			if t.done:
				break
			t.work(0.05, t.need)
		await T.frames(1)
		if not (shut and t.done and isle.opened[id] and Game.flag("pik_g_" + id) and (n0 < 0 or isle.gate_open[n0])):
			stuck.append(id)
	T.check("pikpik: work opens each gate and saves it", stuck.is_empty(), str(stuck))
	# hold switches: one alone does nothing, all together open
	_state(isle, [])
	for i in 30:
		isle.clock += 0.2
		isle.tasks["tap_hot"].work(0.2, 4)
		isle._groups(0.2)
	var alone: bool = isle.opened["taps"]
	for i in 30:
		isle.clock += 0.2
		isle.tasks["tap_hot"].work(0.2, 4)
		isle.tasks["tap_cold"].work(0.2, 4)
		isle._groups(0.2)
	T.check("pikpik: one tap alone does nothing, hot and cold together open the door", not alone and isle.opened["taps"])
	for i in 40:
		isle.clock += 0.2
		isle.tasks["stove"].work(0.2, 6)
		isle.tasks["pump"].work(0.2, 6)
		isle._groups(0.2)
	alone = isle.opened["jar"]
	for i in 40:
		isle.clock += 0.2
		for s in ["stove", "pump", "coil"]:
			isle.tasks[s].work(0.2, 6)
		isle._groups(0.2)
	T.check("pikpik: the Great Jar needs all three types at once", not alone and isle.opened["jar"])
	await T.idle()


## Mid-way save: flags through JSON (as the save file does), everything as it was.
static func _saveload(T, isle) -> void:
	var done := ["wall", "bridge", "valve", "seed_soggy", "canal", "bramble"]
	_state(isle, done)
	Game.flags["pik_t_spoon"] = true
	var txt := JSON.stringify(Game.flags)
	_state(isle, [])
	Game.flags.erase("pik_t_spoon")
	isle.apply_flags()
	var blank: bool = not isle.opened["wall"] and not isle.unlocked["soggy"] and isle.treasures["spoon"].visible and isle.treasure_found == 0
	Game.flags = JSON.parse_string(txt)
	isle.apply_flags()
	await T.frames(3)
	isle._flush_reach()
	var ok: bool = isle.opened["wall"] and isle.opened["canal"] and not isle.opened["cage"] and isle.unlocked["soggy"] and not isle.unlocked["zippy"]
	ok = ok and not isle.treasures["spoon"].visible and isle.treasures["spoon"].is_done() and isle.treasure_found == 1 and isle.treasures["button"].visible
	ok = ok and not isle.tasks["seed_soggy"].visible and isle.tasks["key"].visible and _ground(isle, done) == _table(isle, done)
	T.check("pikpik: save and load mid-way keeps gates, Pods and treasures", blank and ok, "blank %s %s" % [blank, str(isle.opened)])
	var w := _hit(isle, Vector3(0, 4.0, -48), Vector3(0, 4.0, -38))
	T.check("pikpik: an opened gate's wall is gone after loading", w.is_empty(), str(w.get("collider", "")))
	_state(isle, [])
	await T.frames(3)
	T.check("pikpik: a closed gate is solid to Wren", not _hit(isle, Vector3(0, 4.0, -48), Vector3(0, 4.0, -38)).is_empty())


static func _hit(isle, a: Vector3, b: Vector3) -> Dictionary:
	return isle.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(isle.to_global(a), isle.to_global(b), 1))


static func _treasures(T, isle) -> void:
	_state(isle, isle.PREREQ.keys())
	for tid in isle.TREASURES:
		Game.flags.erase("pik_t_" + tid)
	Game.flags.erase("pik_done")
	Game.flags.erase("pik_all")
	isle.apply_flags()
	var g0: int = Game.glass
	var want: int = isle.DONE_RUBIES + isle.ALL_RUBIES
	for tid in isle.TREASURES:
		want += int(isle.TREASURES[tid][5])
		isle.treasures[tid].delivered()
	await T.frames(2)
	T.check("pikpik: delivering all twelve pays each once, plus the teapot and the full set", Game.glass - g0 == want and Game.flag("pik_done") and Game.flag("pik_all"), "%d want %d" % [Game.glass - g0, want])
	var g1: int = Game.glass
	for tid in isle.TREASURES:
		isle.treasures[tid].delivered()
		isle._got_treasure(tid)
	isle.apply_flags()
	for tid in isle.TREASURES:
		isle.treasures[tid].delivered()
	T.check("pikpik: no treasure pays twice, even after loading", Game.glass == g1, "%d" % (Game.glass - g1))
	await T.idle()


## The dock: a boat can land there and nowhere else; on_land starts past it.
static func _arrival(T, isle) -> void:
	var c: Vector3 = isle.global_position
	T.check("pikpik: the dock is not the island's land, the beach is", not isle.on_land(c + Vector3(0, 1, -92)) and isle.on_land(c + Vector3(0, 1.5, -78)) and not isle.on_land(c + Vector3(120, 1, 0)))
	T.check("pikpik: solid dock", absf(T._ray_y(c + Vector3(0, 0, -95)) - 1.0) < 0.1, "%.2f" % T._ray_y(c + Vector3(0, 0, -95)))
	if T.player.in_boat:
		T.tp(T.home.spawn_point())
	var sneaky: Array = []
	var docked := false
	for i in 48:
		var a := TAU * i / 48.0
		var dir := Vector3(sin(a), 0, cos(a))
		var r := 140.0
		while r > 30.0 and not T.boat._land_at(c + dir * (r - 4.6)):
			r -= 1.0
		T.boat.global_position = Vector3(c.x + dir.x * (r + 1.0), T.boat.global_position.y, c.z + dir.z * (r + 1.0))
		var sp = T.boat._find_shore()
		if sp != null:
			var lp: Vector3 = sp - c
			if absf(lp.x) < 9.0 and lp.z < -70.0:
				docked = true
			else:
				sneaky.append("%d: %s" % [i, str(lp.round())])
	T.check("pikpik: Old Rudder can put Wren ashore at the dock, and nowhere else", docked and sneaky.is_empty(), "dock %s, %s" % [docked, str(sneaky)])
	var clear := true
	for z in range(-141, -112, 3):
		for x in [-12.0, 0.0, 12.0]:
			clear = clear and not T.boat._land_at(c + Vector3(x, 0, z))
	T.check("pikpik: clear water off the dock", clear)
	T.boat.global_position = T.home.boat_point()
	_state(isle, [])
	T.tp(c + Vector3(0, isle.ground_y(0, -76) + 0.4, -76))
	await T._wait_for(func(): return T.player.is_on_floor(), 4.0)
	T.check("pikpik: Wren stands on the beach", absf(T.player.global_position.y - isle.ground_y(0, -76) - c.y) < 0.5, str(T.player.global_position - c))


# ------------------------------------------------------------------ played with the real squad

## Four game seconds a second, in the same 1/60 s ticks.
static func _fast(on: bool) -> void:
	Engine.physics_ticks_per_second = 240 if on else 60
	Engine.time_scale = 4.0 if on else 1.0
	Engine.max_physics_steps_per_frame = 32 if on else 8


## Where a captain stands to throw this type at a local point: ground both can
## get to, with a clear throw. INF if there is none.
static func _stand(isle, type: String, from: Vector3) -> Vector3:
	isle._flush_reach()
	var cap: PackedByteArray = isle.reach[""]
	var ty: PackedByteArray = isle.reach.get(type, PackedByteArray())
	if ty.is_empty():
		return Vector3.INF
	var n: int = isle.N
	var half: int = isle.HALF
	var best := Vector3.INF
	var bd := 1e9
	var c := roundi(from.x) + half
	var r := roundi(from.z) + half
	for j in range(maxi(1, r - 8), mini(n - 1, r + 9)):
		for i in range(maxi(1, c - 8), mini(n - 1, c + 9)):
			var k := j * n + i
			if cap[k] == 0 or ty[k] == 0:
				continue
			var p := Vector3(i - half, 0, j - half)
			p.y = isle.ground_y(p.x, p.z)
			var d := Vector2(p.x - from.x, p.z - from.z).length()
			if d > 8.5:
				continue
			var off := absf(d - 4.0)
			if off < bd and isle.throw_ok(isle.to_global(p), isle.to_global(from), type):
				bd = off
				best = p
	return best


## Wren steps to a local point; the followers of this type come after her.
static func _walk_to(T, isle, at: Vector3, type: String) -> bool:
	T.tp(isle.to_global(Vector3(at.x, isle.ground_y(at.x, at.z) + 0.25, at.z)))
	await T._wait_for(func(): return isle.mode.active, 4.0)
	var sq = isle.mode.squad
	return await T._wait_for(func():
		var far := 0
		for u in sq.units:
			if u.state == "follow" and u.type == type and u.pos.distance_to(T.player.global_position) > 8.0:
				far += 1
		return far == 0, 60.0)


## Everybody out, whatever they are doing, falls in behind Wren.
static func _whistle(T, isle) -> void:
	await T._wait_for(func(): return not isle.mode.squad.units.any(func(u): return u.state in ["thrown", "knocked"]), 6.0)
	isle.mode.squad.call_in(isle.mode.p1, isle.mode.p1.node.global_position, 400.0)


## Walk there, throw `n` of a type at the task. Returns how many flew.
static func _send(T, isle, t, type: String, n: int) -> int:
	var sq = isle.mode.squad
	var aim: Vector3 = isle.to_local(t.global_position)
	if t.task_kind == "work" and (t.id == "ramp" or not _in(isle, type, aim)):
		aim = t.pts[0]
		for q in t.pts:
			if _in(isle, type, q):
				aim = q
				break
	var at := _stand(isle, type, aim)
	if at == Vector3.INF or not await _walk_to(T, isle, at, type):
		var far: Array = []
		for u in sq.units:
			if u.state == "follow" and u.type == type and u.pos.distance_to(T.player.global_position) > 8.0:
				far.append("%s raw %s open %s noway %.1f lost %s direct %s path %d/%d next %s settled %s" % [str(isle.to_local(u.pos)), sq.nav.raw(u.pos, type), sq.nav.open(u.pos, type), u.noway, u.lost, u.direct, u.path_i, u.path.size(), str(isle.to_local(u.path[u.path_i]) if u.path_i < u.path.size() else Vector3.ZERO), u.settled])
		print("      (no stand for %s %s at %s: %s, left behind %s)" % [type, t.id, str(aim.round()), str(at.round()), str(far)])
		return 0
	var sent := 0
	var cap = isle.mode.p1
	if cap == null:
		return 0
	for i in n:
		cap.type = type
		var tries := 0
		while sq.throw(cap, isle.to_global(aim), t) == null and tries < 40:
			tries += 1
			await T.frames(3)
		if tries < 40:
			sent += 1
		await T.wait(0.08)
	return sent


## Do one task with these [type, n] crews; true once it is done.
static func _do(T, isle, t, crews: Array, secs := 60.0) -> bool:
	await _whistle(T, isle)
	await T.frames(4)
	for c in crews:
		await _send(T, isle, t, c[0], c[1])
	return await T._wait_for(func(): return bool(t.is_done()), secs)


static func _pluck_all(T, isle) -> void:
	var sq = isle.mode.squad
	for u in sq.units.duplicate():
		if u.state == "sprout":
			sq.pluck(u, isle.mode.p1)
	await T._wait_for(func(): return not sq.units.any(func(u): return u.state in ["seed", "thrown", "sprout"]), 10.0)


static func _foes_on(isle, on: bool) -> void:
	for f in isle.foes:
		f.set_physics_process(on)


## Off the island by the dock, as walking out, the boat or Reset island do it.
static func _leave(T, isle) -> bool:
	T.tp(isle.to_global(Vector3(0, 1.4, -100)))
	return await T._wait_for(func(): return not isle.mode.active, 5.0)


static func _ashore(T, isle) -> bool:
	T.tp(isle.to_global(Vector3(0, isle.ground_y(0, -72) + 0.3, -72)))
	return await T._wait_for(func(): return isle.mode.active, 5.0)


static func _step(T, isle, bad: Array, id: String, t, crews: Array) -> void:
	if not await _do(T, isle, t, crews):
		var st := {}
		for u in isle.mode.squad.units:
			var key: String = u.type + " " + u.state
			st[key] = int(st.get(key, 0)) + 1
		bad.append("%s (%d on it, at %s)" % [id, t.workers_now, str(isle.to_local(t.global_position).round())])
		var j = isle.mode.squad.job_of(t)
		if j != null and t.task_kind == "carry":
			var to: Vector3 = t.carry_to()
			print("      (carry: n %d blocked %s path %d to %s open %s)" % [j.n, j.blocked, j.path.size(), str(isle.to_local(to)), isle.mode.squad.nav.open(to, "toasty")])
		var pos: Array = []
		for u in isle.mode.squad.units:
			if u.type == crews[-1][0]:
				pos.append("%s %s" % [u.state, str(isle.to_local(u.pos).snapped(Vector3.ONE * 0.1))])
		print("      (accepts %s slots %s units %s)" % [t.accepts(crews[-1][0]), str(t.slots().map(func(q): return isle.to_local(q).snapped(Vector3.ONE * 0.1))), str(pos)])
		print("      (stuck: %s; Wren %s; %s)" % [bad[-1], str(isle.to_local(T.player.global_position).round()), str(st)])


## Hold a direction (camera-relative: the camera is turned to face along z).
static func _walk(T, south: bool, cond: Callable, secs: float) -> bool:
	Game.rig.yaw = PI
	var act := "move_forward" if south else "move_back"
	Input.action_press(act)
	var ok: bool = await T._wait_for(func():
		Game.rig.yaw = PI
		return cond.call(), secs)
	Input.action_release(act)
	await T.frames(2)
	return ok


## By boat to the dock, on foot to the beach and back, aboard again; and a horse.
static func _arrive(T, isle) -> bool:
	var c: Vector3 = isle.global_position
	var boat = T.boat
	var p = T.player
	if not p.in_boat:
		boat.occupied = true
		p.enter_boat(boat)
	boat.global_position = Vector3(c.x + 5.5, boat.global_position.y, c.z - 98.0)
	boat.speed = 0.0
	boat.sail_up = false
	var found: bool = await T._wait_for(func(): return boat.shore_point != null, 6.0)
	T.check("pikpik play: Old Rudder by the dock offers to put Wren ashore", found)
	if found:
		boat.disembark()
	var on_dock: bool = await T._wait_for(func(): return p.is_on_floor(), 4.0)
	T.check("pikpik play: on the dock it is still the normal game", on_dock and not p.in_boat and not isle.mode.active and p.pik == null, str(isle.to_local(p.global_position)))
	T.tp(c + Vector3(0, 1.4, -96))
	await T._wait_for(func(): return p.is_on_floor(), 4.0)
	T.check("pikpik play: walking down the dock on to the beach starts it", await _walk(T, true, func(): return isle.mode.active, 12.0) and p.pik == isle.mode and Game.rig.pik == isle.mode, str(isle.to_local(p.global_position)))
	T.check("pikpik play: walking back on to the dock ends it", await _walk(T, false, func(): return not isle.mode.active, 12.0) and p.pik == null and not p.in_boat, str(isle.to_local(p.global_position)))
	var horse = preload("res://scripts/horse.gd").spawn(T.main, c + Vector3(0, 1.5, -94), preload("res://scripts/horse.gd").preset("chestnut"), "PikTestHorse")
	await T.frames(3)
	horse.mount(p)
	await T.frames(6)
	var up: bool = p.riding == horse
	horse.global_position = c + Vector3(0, isle.ground_y(0, -74) + 0.4, -74)
	var down: bool = await T._wait_for(func(): return p.riding == null and isle.mode.active, 10.0)
	T.check("pikpik play: a horse is left by the dock: she hops off and it starts on foot", up and down and horse.rider == null and not p.shape.disabled, "up %s riding %s active %s" % [up, str(p.riding), isle.mode.active])
	horse.queue_free()
	if not isle.mode.active:
		return await _ashore(T, isle)
	return true


## On the copse floor beside the ribbon ramp: it walks round and up by itself.
static func _ramp_jam(T, isle) -> void:
	var sq = isle.mode.squad
	await _whistle(T, isle)
	var u = null
	for x in sq.units:
		if x.type == "zippy" and x.state == "follow":
			u = x
			break
	if u == null or not isle.opened["ramp"]:
		T.check("pikpik play: a Pikpik under the ribbon ramp walks up to its captain", false, "no Zippy, or no ramp")
		return
	T.tp(isle.to_global(Vector3(-56, isle.ground_y(-56, 29) + 0.25, 29)))
	await T.frames(3)
	u.pos = isle.to_global(Vector3(-46.43, isle.ground_y(-46.43, 28.76), 28.76))
	sq.follow(u, isle.mode.p1)
	var bubbled := [false]
	var got: bool = await T._wait_for(func():
		if u.bub:
			bubbled[0] = true
		return u.pos.distance_to(T.player.global_position) < 8.0 and u.pos.y > isle.to_global(Vector3(0, isle.LEDGE_H - 0.6, 0)).y, 25.0)
	T.check("pikpik play: a Pikpik under the ribbon ramp walks up to its captain, no bubble needed", got and not bubbled[0], "got %s bubble %s at %s" % [got, bubbled[0], str(isle.to_local(u.pos))])


## The whole island, in order, with real Pikpiks: thrown, walking, working and
## carrying by the core's own rules.
## (pikpik_test.tscn runs this; it is too long for the side suite.)
static func play(T) -> void:
	var isle = T.world.pikpik_isle
	var saved: Dictionary = Game.flags.duplicate(true)
	isle.guard = false
	await _play(T, isle)
	_fast(false)
	T.boat.global_position = T.home.boat_point()
	T.tp(T.home.spawn_point())
	Game.flags = saved
	isle.apply_flags()
	isle.guard = true
	await T.idle()


static func _play(T, isle) -> void:
	var sq = isle.mode.squad
	if not sq.has_method("throw"):
		T.check("pikpik play: the core is there", false)
		return
	for k in Game.flags.keys():
		if str(k).begins_with("pik_"):
			Game.flags.erase(k)
	sq.units.clear()
	sq.jobs.clear()
	isle.apply_flags()
	isle._flush_reach()
	sq.nav.finish()
	if not await _arrive(T, isle):
		return
	T.check("pikpik play: ten Toasty sprouts wait on the first visit", sq.population("toasty") == 10 and sq.units.size() == 10, "%d" % sq.units.size())
	await _pluck_all(T, isle)
	await _whistle(T, isle)
	_fast(true)
	_foes_on(isle, false)   # the gates first; the foes get their own turn below
	var bad: Array = []
	var tr: Dictionary = isle.treasures
	var ts: Dictionary = isle.tasks
	await _send(T, isle, tr["button"], "toasty", 2)
	await T.wait(4.0)
	T.check("pikpik play: two can't lift the button that needs three", not tr["button"].done and tr["button"].global_position.distance_to(isle.to_global(tr["button"].home)) < 1.0)
	await _step(T, isle, bad, "button", tr["button"], [["toasty", 4]])
	await _step(T, isle, bad, "wall", ts["wall"], [["toasty", 8]])
	T.check("pikpik play: the crumb wall comes down", isle.opened["wall"], str(bad))
	await _step(T, isle, bad, "spoon", tr["spoon"], [["toasty", 6]])
	await _step(T, isle, bad, "bridge", ts["bridge"], [["toasty", 8]])
	# off the island in the middle of a carry
	await _whistle(T, isle)
	await _send(T, isle, tr["rack"], "toasty", 8)
	await T._wait_for(func(): return tr["rack"].global_position.distance_to(isle.to_global(tr["rack"].home)) > 4.0, 20.0)
	var off: bool = await _leave(T, isle)
	await T.wait(2.0)
	var on: bool = await _ashore(T, isle)
	T.check("pikpik play: leaving mid-carry and coming back breaks nothing", off and on and isle.opened["bridge"] and (tr["rack"].done or _in(isle, "toasty", isle.to_local(tr["rack"].global_position))))
	if not tr["rack"].done:
		await _step(T, isle, bad, "rack", tr["rack"], [["toasty", 8]])
	await _step(T, isle, bad, "valve", ts["valve"], [["toasty", 8]])
	await _step(T, isle, bad, "bramble", ts["bramble"], [["toasty", 8]])
	await _step(T, isle, bad, "clock", tr["clock"], [["toasty", 7]])
	await _step(T, isle, bad, "slipper", tr["slipper"], [["toasty", 9]])
	await _step(T, isle, bad, "seed_soggy", ts["seed_soggy"], [["toasty", 8]])
	T.check("pikpik play: the Ember Patch done, and ten Soggies sprout", isle.unlocked["soggy"] and sq.population("soggy") == 10, str(bad))
	await _pluck_all(T, isle)
	# every Toasty comes to grief: they sprout again by their Pod
	for u in sq.units.duplicate():
		if u.type == "toasty":
			sq.lose(u)
	await T._wait_for(func(): return not sq.units.any(func(u): return u.state == "seed"), 10.0)
	var back: int = sq.units.filter(func(u): return u.state == "sprout" and u.type == "toasty").size()
	T.check("pikpik play: every Toasty lost, every one sprouts again", back == sq.population("toasty") and back >= 10, "%d of %d" % [back, sq.population("toasty")])
	await _pluck_all(T, isle)
	# Toasties can't cross the canal; they wait on their side
	await _whistle(T, isle)
	T.tp(isle.to_global(Vector3(36, isle.ground_y(36, -24) + 0.3, -24)))
	await T.wait(9.0)
	var over := 0
	for u in sq.units:
		if u.type == "toasty" and isle.to_local(u.pos).x > 27.0:
			over += 1
	T.check("pikpik play: Toasties wait on their side of the canal", over == 0, str(over))
	await _step(T, isle, bad, "canal", ts["canal"], [["soggy", 8]])
	await _step(T, isle, bad, "duck", tr["duck"], [["soggy", 7]])
	await _step(T, isle, bad, "soap", tr["soap"], [["soggy", 6]])
	await _step(T, isle, bad, "thimble", tr["thimble"], [["toasty", 8]])
	await _step(T, isle, bad, "cage", ts["key"], [["toasty", 6]])
	await _step(T, isle, bad, "seed_zippy", ts["seed_zippy"], [["toasty", 10]])
	T.check("pikpik play: the Tides done, and ten Zippies sprout", isle.unlocked["zippy"] and sq.population("zippy") == 10, str(bad))
	await _pluck_all(T, isle)
	await _step(T, isle, bad, "spark", ts["spark"], [["zippy", 6]])
	await _step(T, isle, bad, "fence", ts["fence"], [["zippy", 7]])
	await _step(T, isle, bad, "bulb", tr["bulb"], [["toasty", 8]])
	await _step(T, isle, bad, "ramp", ts["ramp"], [["zippy", 6]])
	await _ramp_jam(T, isle)
	await _step(T, isle, bad, "remote", tr["remote"], [["toasty", 10]])
	await _step(T, isle, bad, "cork", ts["cork"], [["zippy", 8]])
	T.check("pikpik play: the Copse done", isle.opened["cork"] and tr["remote"].done, str(bad))
	# twenty on the scale: the whole crowd
	await _whistle(T, isle)
	for ty in TYPES:
		await _send(T, isle, ts["scale"], ty, 10)
	T.check("pikpik play: twenty on the scale lower the forks", await T._wait_for(func(): return bool(isle.opened["scale"]), 25.0), "%d on it" % isle.scale_count)
	await _step(T, isle, bad, "drawer", ts["drawer"], [["zippy", 8]])
	# the twin taps, a troop each
	await _whistle(T, isle)
	await _send(T, isle, ts["tap_hot"], "toasty", 6)
	await _send(T, isle, ts["tap_cold"], "soggy", 6)
	T.check("pikpik play: hot and cold taps at once", await T._wait_for(func(): return bool(isle.opened["taps"]), 25.0), "hot %d cold %d" % [ts["tap_hot"].workers_now, ts["tap_cold"].workers_now])
	# Old Lintwick, with the foes awake
	_foes_on(isle, true)
	var boss = isle._boss()
	await _whistle(T, isle)
	await _send(T, isle, boss, "toasty", 9)
	await T._wait_for(func(): return boss.hp < boss.hp_max, 5.0)
	var hurt: bool = boss.hp < boss.hp_max
	await _leave(T, isle)
	T.check("pikpik play: leaving a boss fight leaves him asleep and whole", hurt and boss.state == "nap" and boss.hp == boss.hp_max and not isle.opened["boss"], "%s hurt %s" % [boss.state, hurt])
	await _ashore(T, isle)
	var rounds := 0
	while not boss.down and rounds < 14:
		rounds += 1
		await _pluck_all(T, isle)
		await _whistle(T, isle)
		for ty in TYPES:
			await _send(T, isle, boss, ty, 8)
		await T._wait_for(func(): return boss.down, 8.0)
	T.check("pikpik play: Old Lintwick beaten, the way opens", boss.down and isle.opened["boss"], "rounds %d, hp %.0f, moves %d" % [rounds, boss.hp, boss.moves])
	print("      pikpik: Old Lintwick took %d rounds, %d moves" % [rounds, boss.moves])
	_foes_on(isle, false)
	await _step(T, isle, bad, "knight", tr["knight"], [["toasty", 6], ["soggy", 6]])
	await _step(T, isle, bad, "sugar", ts["sugar"], [["zippy", 9]])
	# the Great Jar: three troops, three machines, at once
	await _whistle(T, isle)
	await _send(T, isle, ts["stove"], "toasty", 8)
	await _send(T, isle, ts["pump"], "soggy", 8)
	await _send(T, isle, ts["coil"], "zippy", 8)
	T.check("pikpik play: three troops at once open the Great Jar", await T._wait_for(func(): return bool(isle.opened["jar"]), 30.0), "stove %d pump %d coil %d" % [ts["stove"].workers_now, ts["pump"].workers_now, ts["coil"].workers_now])
	await _step(T, isle, bad, "teapot", tr["teapot"], [["toasty", 10], ["soggy", 10], ["zippy", 4]])
	T.check("pikpik play: every gate and all twelve treasures, done with real Pikpiks", bad.is_empty() and isle.treasure_found == 12 and Game.flag("pik_done") and Game.flag("pik_all"), "%d treasures, stuck: %s" % [isle.treasure_found, str(bad)])
	# every other foe, with whoever can get at it
	_foes_on(isle, true)
	var unbeaten: Array = []
	for f in isle.foes:
		if f.kind == "boss":
			continue
		var ty := "toasty" if _in(isle, "toasty", f.home) else "soggy"
		f.revive()
		var r := 0
		while not f.down and r < 10:
			r += 1
			await _pluck_all(T, isle)
			await _whistle(T, isle)
			await _send(T, isle, f, ty, 8)
			await T._wait_for(func(): return f.down, 8.0)
		if not f.down:
			unbeaten.append(f.id)
	T.check("pikpik play: every foe can be beaten", unbeaten.is_empty(), str(unbeaten))
	# nobody is ever gone for good
	_fast(false)
	var gone: Array = []
	for ty in TYPES:
		var out: int = sq.units.filter(func(u): return u.type == ty).size()
		if out + sq.resting(ty) != sq.population(ty) or sq.population(ty) < POD_N:
			gone.append("%s: %d out, %d resting, %d in all" % [ty, out, sq.resting(ty), sq.population(ty)])
	T.check("pikpik play: not one Pikpik missing at the end", gone.is_empty(), str(gone))
	await _leave(T, isle)
	sq.units.clear()
	sq.jobs.clear()
	await T.idle()
