extends RefCounted
## Checks for the Pikpik Island CORE (pikpik_mode.gd / pikpik_squad.gd) in a
## small scratch arena of its own, out at sea. Run alone with
##   side_test.tscn -- --steps=pikpik_core
## or from side_steps.gd:  await preload("res://scripts/pikpik_core_steps.gd").run(T)

const Mode = preload("res://scripts/pikpik_mode.gd")
const Models = preload("res://scripts/pikpik_models.gd")
const Toon = preload("res://scripts/toon.gd")
const TYPES := ["toasty", "soggy", "zippy"]


## The island side of the contract, in miniature. Local xz:
##   land |x| < 30, |z| < 30; the dock is z > 22 (not on_land)
##   wall  a U round (-14, -10), open to the north (so the way in is round it)
##   gate  x 8..22, z -6..-4: the way into a walled yard (x 8..22, z -20..-4)
##   pool  x -24..-12, z 4..14 (Soggies only)
##   ledge x 12..20, z 6..14, 2.6 m up
##   vent  x -4..0, z -20..-16: fire while `vent_on` (walkable for Toasties only)
class Arena extends Node3D:
	signal nav_changed
	var G := 2.0
	var NAV_R := 40
	var pods := {}
	var unlocked := {"toasty": true, "soggy": true, "zippy": true}
	var foes: Array = []
	var gate_open := false
	var vent_on := false
	var mode
	var gate_body: StaticBody3D

	func _ready() -> void:
		Toon.solid_box(self, Vector3(62, 4, 62), Color("8fd16a"), Vector3(0, 0, 0))
		for w in [[-18, -10, 1, 9], [-10, -10, 1, 9], [-14, -14, 9, 1]]:
			Toon.solid_box(self, Vector3(w[2], 3.4, w[3]), Color("9a8c7a"), Vector3(w[0], G + 1.7, w[1]))
		for w in [[7.5, -12, 1, 17], [22.5, -12, 1, 17], [15, -20.5, 16, 1]]:
			Toon.solid_box(self, Vector3(w[2], 3.4, w[3]), Color("9a8c7a"), Vector3(w[0], G + 1.7, w[1]))
		gate_body = Toon.solid_box(self, Vector3(14, 3.4, 2), Color("b5854a"), Vector3(15, G + 1.7, -5))
		Toon.solid_box(self, Vector3(8, 2.6, 8), Color("c9b183"), Vector3(16, G + 1.3, 10))
		Toon.box(self, Vector3(12, 0.1, 10), Color("3fa7d6"), Vector3(-18, G + 0.02, 9), Vector3.ZERO, false)
		pods["toasty"] = Models.pod(self, "toasty", Vector3(-6, G, 12))
		pods["soggy"] = Models.pod(self, "soggy", Vector3(0, G, 15))
		pods["zippy"] = Models.pod(self, "zippy", Vector3(6, G, 12))

	func ledge(x: float, z: float) -> bool:
		return x > 12 and x < 20 and z > 6 and z < 14

	func ground_y(x: float, z: float) -> float:
		return G + 2.6 if ledge(x, z) else (G if absf(x) < 31 and absf(z) < 31 else -4.0)

	func wall(x: float, z: float) -> bool:
		if (absf(x + 18) < 1.0 or absf(x + 10) < 1.0) and absf(z + 10) < 5.0:
			return true
		if absf(x + 14) < 5.0 and absf(z + 14) < 1.0:
			return true
		if (absf(x - 7.5) < 1.0 or absf(x - 22.5) < 1.0) and absf(z + 12) < 9.0:
			return true
		if absf(x - 15) < 8.5 and absf(z + 20.5) < 1.0:
			return true
		if not gate_open and absf(x - 15) < 8.0 and absf(z + 5) < 1.5:
			return true
		for p in pods.values():
			if Vector2(x - p.position.x, z - p.position.z).length() < 1.5:
				return true
		return false

	func pool(x: float, z: float) -> bool:
		return x > -24 and x < -12 and z > 4 and z < 14

	func walkable(x: float, z: float, type: String) -> bool:
		if absf(x) > 29.0 or absf(z) > 29.0 or wall(x, z):
			return false
		if pool(x, z) and type != "soggy" and type != "":
			return false
		if vent_on and x > -4 and x < 0 and z > -20 and z < -16 and type != "toasty" and type != "":
			return false
		if not ledge(x, z) and x > 11 and x < 21 and z > 5 and z < 15:
			return false                     # the cliff ring
		return true

	func on_land(p: Vector3) -> bool:
		var l := p - global_position
		return absf(l.x) < 30.0 and l.z > -30.0 and l.z < 22.0

	func throw_ok(from: Vector3, to: Vector3, type: String) -> bool:
		var a := from - global_position
		var b := to - global_position
		var n := int(ceil(a.distance_to(b) / 0.5)) + 1
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			if wall(p.x, p.z):
				return false
			if type != "zippy" and ledge(p.x, p.z) and not ledge(a.x, a.z):
				return false
		return true

	## Cut off from the Pods: on the ledge, or shut in the yard.
	func rescue_point(from: Vector3, _type: String, _toward: Vector3) -> Vector3:
		var l := from - global_position
		if ledge(l.x, l.z) or (not gate_open and l.x > 8 and l.x < 22 and l.z > -20 and l.z < -6):
			return to_global(Vector3(0, G, 8))
		return Vector3.INF

	func set_gate(open: bool) -> void:
		gate_open = open
		gate_body.position.y = G + (-6.0 if open else 1.7)
		nav_changed.emit()


class Job extends Node3D:
	var task_kind := "work"
	var need := 3
	var max_workers := 6
	var types: Array = []
	var workers_now := 0
	var done := false
	var worked := 0.0
	var effort := 1.0
	var n_seen := 0
	var dest := Vector3.ZERO
	var deliveries := 0
	var r := 1.0

	func _ready() -> void:
		add_to_group("pik_task")
		if task_kind != "work":
			Toon.ball(self, 0.7, Color("ffd23f"), Vector3(0, 0.6, 0))

	func accepts(type: String) -> bool:
		return not done and (types.is_empty() or type in types)

	func slots() -> Array[Vector3]:
		var out: Array[Vector3] = []
		for i in max_workers:
			var a := TAU * i / max_workers
			out.append(global_position + Vector3(cos(a), 0, sin(a)) * r)
		return out

	func is_done() -> bool:
		return done

	func work(delta: float, n: int) -> void:
		n_seen = maxi(n_seen, n)
		worked += delta
		if worked >= effort:
			done = true

	func carry_to() -> Vector3:
		return dest

	func delivered() -> void:
		deliveries += 1
		done = true


class Hazard extends Node3D:
	var kind := "fire"
	var r := 2.5

	func _ready() -> void:
		add_to_group("pik_hazard")

	func hits(p: Vector3) -> String:
		return kind if Vector2(p.x - global_position.x, p.z - global_position.z).length() < r else ""


static func make_arena(T, at: Vector3) -> Arena:
	var a := Arena.new()
	a.position = at
	T.main.add_child(a)
	a.mode = Mode.attach(a)
	return a


static func _job(a: Arena, kind: String, at: Vector3, need: int, most: int) -> Job:
	var j := Job.new()
	j.task_kind = kind
	j.need = need
	j.max_workers = most
	j.position = Vector3(at.x, a.ground_y(at.x, at.z), at.z)
	a.add_child(j)
	a.mode.squad._scan = 0.0
	return j


## Stand Wren somewhere (local xz), the squad wherever it was.
static func _put(T, a: Arena, x: float, z: float) -> void:
	T.tp(a.to_global(Vector3(x, a.ground_y(x, z) + 0.1, z)))


static func _clear(a: Arena) -> void:
	a.mode.squad.units.clear()
	a.mode.squad.jobs.clear()
	for ty in TYPES:
		Game.flags["pik_pop_" + ty] = 0
	a.mode.squad._recount()


## Every unit on ground it may stand on.
static func _bad(a: Arena) -> String:
	for u in a.mode.squad.units:
		if u.state in ["seed", "thrown", "knocked", "panic", "work", "carry", "go"]:
			continue
		var l: Vector3 = u.pos - a.global_position
		if not a.walkable(floorf(l.x + 0.5), floorf(l.z + 0.5), u.type):
			return "%s %s at %.1f,%.1f" % [u.type, u.state, l.x, l.z]
	return ""


static func _followers(a: Arena) -> int:
	var n := 0
	for u in a.mode.squad.units:
		if u.state == "follow":
			n += 1
	return n


static func _near_all(a: Arena, p: Vector3, r: float) -> bool:
	for u in a.mode.squad.units:
		if Vector2(u.pos.x - p.x, u.pos.z - p.z).length() > r:
			return false
	return true


## Press for n-1 (or n) physics steps exactly: T.frames(n) can hold it for up to
## 4n steps when frames come slowly (max_physics_steps_per_frame), and a held
## {attack} throws again every THROW_EVERY.
static func _tap(T, act: String, n: int = 3) -> void:
	Input.action_press(act)
	for i in n:
		await T.get_tree().physics_frame
	Input.action_release(act)
	await T.frames(2)


## T._wait_for, but run out by game time alone. _wait_for also gives up after
## 4x the timeout in wall time, so one long hitch of a busy machine ends a wait
## after a handful of physics steps (a 13 s stall right after the throw failed
## "it lands at the cursor" with the Pikpik still in the air). The wall limit
## here only stops a dead game from hanging the suite.
static func _until(T, cond: Callable, timeout: float = 8.0) -> bool:
	var t0: float = T.game_t()
	var w0 := Time.get_ticks_msec()
	var wall := int(maxf(60.0, timeout * 20.0) * 1000.0)
	while T.game_t() - t0 < timeout and Time.get_ticks_msec() - w0 < wall:
		if cond.call():
			return true
		await T.get_tree().process_frame
	return bool(cond.call())


static func _squad(T, a: Arena, n: Dictionary) -> void:
	_clear(a)
	for ty in n:
		a.mode.squad.spawn(ty, int(n[ty]), T.player.global_position)
	await _until(T, func(): return _followers(a) == a.mode.squad.units.size(), 6.0)


static func run(T) -> void:
	var p = T.player
	var rig = Game.rig
	p.invuln = 999.0
	var pops := {}
	for ty in TYPES:
		pops[ty] = Game.flags.get("pik_pop_" + ty, null)
		Game.flags.erase("pik_pop_" + ty)
	var items0: Array = Game.items.duplicate()
	var slot0: String = Game.slot_item
	for it in ["sword", "bow", "bombs", "telescope"]:
		if not it in Game.items:
			Game.items.append(it)
	Game.bombs = maxi(Game.bombs, 5)
	var back: Vector3 = p.global_position
	var a := make_arena(T, Game.cell_center(2, 8))
	var mode = a.mode
	var sq = mode.squad
	T.tp(a.to_global(Vector3(0, a.G + 0.2, 27)))       # the dock
	await T.frames(10)
	sq.nav.finish()
	T.check("pik: the map samples the whole arena", sq.nav.built and sq.nav.raw(a.to_global(Vector3(0, 2, 0)), "toasty") and not sq.nav.raw(a.to_global(Vector3(-18, 2, 9)), "toasty") and sq.nav.raw(a.to_global(Vector3(-18, 2, 9)), "soggy"))
	T.check("pik: on the dock it's still the normal game", not mode.active and p.pik == null and rig.pik == null)

	# ---------------------------------------------------------------- enter
	var pitch0: float = rig.pitch
	sq.sprout("toasty", 10, a.to_global(Vector3(0, a.G, 14)))
	Game.slot_item = "telescope"
	p.toggle_telescope()
	T.check("pik: (telescope up)", p.telescope)
	_put(T, a, 0, 16)
	var inn: bool = await _until(T, func(): return mode.active, 3.0)
	T.check("pik: stepping ashore starts the mode", inn and p.pik == mode and rig.pik == mode)
	T.check("pik: whatever she held is put away", not p.telescope and not p.aiming and p.lock_target == null and Game.slot_item == "telescope")
	T.check("pik: the camera rises to an overhead view", await _until(T, func(): return mode.cam_k >= 1.0, 4.0) and rig.cam.global_position.y > p.global_position.y + 11.0 and rig.cam.fov < 60.0, "cam %.1f above" % (rig.cam.global_position.y - p.global_position.y))
	T.check("pik: squad HUD up, hints say Throw / Whistle, item slot away", mode._hud.visible and str(T.hud.hint_row.items[0][1]) == "Throw" and T.hud.item_slot.modulate.a < 0.5)
	T.check("pik: the throw cursor lies ahead of Wren", Vector2(mode.p1.target.x - p.global_position.x, mode.p1.target.z - p.global_position.z).length() > 3.0)

	# ---------------------------------------------------------------- sprouts
	T.check("pik: sprouts count as population, not as troops", sq.population("toasty") == 10 and sq.count("toasty") == 0)
	var sp = null
	for u in sq.units:
		if u.state == "sprout":
			sp = u
	T.tp(sp.pos + Vector3(0.4, 0.2, 0.4))
	await T.frames(5)
	await _until(T, func(): return p.interact_target == mode._cue, 2.0)
	await _tap(T, "interact")
	T.check("pik: {interact} plucks the sprouts near her; they follow", await _until(T, func(): return _followers(a) >= 3, 4.0), "%d following" % _followers(a))
	for k in 12:
		var s2 = sq.sprout_near(p.global_position, 40.0)
		if s2 == null:
			break
		T.tp(s2.pos + Vector3(0.3, 0.2, 0.3))
		await T.frames(4)
		mode._cue.interact()
	T.check("pik: all ten plucked", await _until(T, func(): return _followers(a) == 10, 6.0) and sq.count("toasty") == 10, "%d" % _followers(a))

	# ---------------------------------------------------------------- follow
	_put(T, a, 0, 0)
	T.check("pik: the crowd comes to her", await _until(T, func(): return _near_all(a, p.global_position, 5.5), 8.0))
	Input.action_press("move_right")
	await T.wait(1.6)
	Input.action_release("move_right")
	T.check("pik: she walks, no jumping or sword", Vector2(p.global_position.x - a.global_position.x, p.global_position.z - a.global_position.z).length() > 5.0 and p.state == "normal")
	T.check("pik: and the crowd flows after her", await _until(T, func(): return _near_all(a, p.global_position, 5.5), 6.0) and _bad(a) == "", _bad(a))

	# ---------------------------------------------------------------- throw, whistle
	_put(T, a, 0, 4)
	mode.p1.aim = Vector3(0, 0, -1)
	await _until(T, func(): return _near_all(a, p.global_position, 5.0), 6.0)
	# The throw goes where the cursor was on the last physics step. If the crowd is
	# already round her, the wait above returns at once and the cursor still lies
	# off her old spot and old aim (story runs threw it 9 m BEHIND her). Let it
	# catch up with the teleport first.
	var ahead := func() -> Vector3: return p.global_position + mode.p1.aim * mode.p1.reach
	await _until(T, func(): return Vector2(mode.p1.target.x - ahead.call().x, mode.p1.target.z - ahead.call().z).length() < 0.3, 2.0)
	var y0: float = p.global_position.y
	await _tap(T, "attack")
	var th: int = _followers(a)
	T.check("pik: {attack} throws one at once (no sword swing)", th == 9 and p.state == "normal", "following %d state %s" % [th, p.state])
	var tgt: Vector3 = mode.p1.target
	T.check("pik: it lands at the cursor and waits", await _until(T, func(): return sq.units.any(func(u): return u.state == "idle" and Vector2(u.pos.x - tgt.x, u.pos.z - tgt.z).length() < 1.2), 3.0))
	Input.action_press("attack")
	await _until(T, func(): return _followers(a) <= 2, 4.0)
	Input.action_release("attack")
	T.check("pik: holding it keeps throwing", _followers(a) <= 2, "%d left" % _followers(a))
	await _until(T, func(): return not sq.units.any(func(u): return u.state == "thrown"), 3.0)
	T.tp(p.global_position + Vector3(0, 0, 4))
	await T.frames(4)
	Input.action_press("jump")
	var grew: bool = await _until(T, func(): return mode.p1.whistle_r > 8.0, 3.0)
	Input.action_release("jump")
	await T.frames(4)
	T.check("pik: {jump} whistles a growing circle, everyone in it falls in", grew and _followers(a) == 10 and absf(p.global_position.y - y0) < 0.6, "grew %s, %d" % [grew, _followers(a)])
	T.check("pik: the whistle stops with the button", await _until(T, func(): return mode.p1.whistle == 0.0, 2.0))

	# ---------------------------------------------------------------- troops
	await _squad(T, a, {"toasty": 6, "soggy": 5, "zippy": 4})
	mode.p1.type = "toasty"
	await _tap(T, "item_next")
	var t1: String = mode.p1.type
	await _tap(T, "item_next")
	var t2: String = mode.p1.type
	await _tap(T, "item_prev")
	T.check("pik: {item_next}/{item_prev} change troop, not her item", t1 == "soggy" and t2 == "zippy" and mode.p1.type == "soggy" and Game.slot_item == "telescope", "%s %s %s" % [t1, t2, mode.p1.type])
	await _tap(T, "attack")
	T.check("pik: the chosen troop is thrown", mode.p1.counts["soggy"] == 4 and mode.p1.counts["toasty"] == 6, str(mode.p1.counts))
	await _until(T, func(): return not sq.units.any(func(u): return u.state == "thrown"), 3.0)
	await _tap(T, "roll")
	T.check("pik: {roll} dismisses (and she doesn't roll)", _followers(a) == 0 and p.state == "normal")
	await T.wait(1.5)
	var mix := true
	for u in sq.units:
		for o in sq.units:
			if o.type != u.type and o.pos.distance_to(u.pos) < 0.45:
				mix = false
	T.check("pik: dismissed into separate troops", mix and _bad(a) == "", _bad(a))
	await _tap(T, "recenter")
	T.check("pik: a button steps the zoom", mode.zoom == 2)
	mode.zoom = 1

	# ---------------------------------------------------------------- work, carry, fight
	await _squad(T, a, {"toasty": 5, "zippy": 3})
	var w := _job(a, "work", Vector3(0, 0, -4), 3, 6)
	w.position.y = a.G
	w.effort = 1.2
	var done_sig: Array = []
	sq.task_done.connect(func(t): done_sig.append(t))
	_put(T, a, 0, 2)
	mode.p1.aim = Vector3(0, 0, -1)
	mode.p1.type = "toasty"
	await _until(T, func(): return _near_all(a, p.global_position, 5.0), 6.0)
	await _until(T, func(): return mode.p1.snap == w, 2.0)
	T.check("pik: the cursor snaps to a task", mode.p1.snap == w)
	await _tap(T, "attack")
	await _until(T, func(): return w.workers_now == 1, 4.0)
	await T.wait(0.6)
	T.check("pik: one isn't enough for a job that needs three", w.workers_now == 1 and w.worked == 0.0 and not w.done, "now %d worked %.2f" % [w.workers_now, w.worked])
	for k in 3:
		await _tap(T, "attack", 3)
		await T.wait(0.25)
	T.check("pik: three get it done, then stand about", await _until(T, func(): return w.done, 6.0) and done_sig.has(w) and w.n_seen >= 3)
	await T.frames(4)
	T.check("pik: freed workers wait for the whistle", sq.units.filter(func(u): return u.state == "idle").size() == 4)
	w.queue_free()
	await T.frames(3)
	# carry, with whistling off half way
	sq.call_in(mode.p1, p.global_position, 30.0)
	var c := _job(a, "carry", Vector3(-4, 0, -6), 3, 6)
	c.dest = a.pods["toasty"].global_position
	await T.frames(3)
	var gang: Array = sq.units.slice(0, 4)
	for u in gang:
		sq.assign(u, c)
	var c0: Vector3 = c.global_position
	T.check("pik: carriers lift it and set off", await _until(T, func(): return c.global_position.distance_to(c0) > 2.0, 8.0))
	for u in gang.slice(0, 2):
		sq.follow(u, mode.p1)
		c.get_meta("x", 0)
		sq.job_of(c).units.erase(u)
		u.task = null
	await T.frames(6)
	var c1: Vector3 = c.global_position
	await T.wait(0.5)
	T.check("pik: too few hands: it stays where it was dropped", Vector2(c.global_position.x - c1.x, c.global_position.z - c1.z).length() < 0.1)
	for u in gang.slice(0, 2):
		sq.assign(u, c)
	T.check("pik: carried to the Pod, delivered once", await _until(T, func(): return c.done, 25.0) and c.deliveries == 1 and done_sig.has(c))
	await T.frames(5)
	c.queue_free()
	# a fight with something that wanders off
	sq.call_in(mode.p1, p.global_position, 60.0)
	await _until(T, func(): return not sq.units.any(func(u): return u.state == "thrown"), 3.0)
	var f := _job(a, "fight", Vector3(4, 0, -2), 1, 8)
	f.effort = 2.0
	await T.frames(3)
	for u in sq.units.slice(0, 4):
		sq.assign(u, f)
	await _until(T, func(): return f.worked > 0.2, 5.0)
	f.global_position += Vector3(-6, 0, 2)
	T.check("pik: fighters chase a foe that moves and beat it", await _until(T, func(): return f.done, 10.0))
	var victim = sq.units[0]
	sq.knock(victim, Vector3(5, 5, 0))
	T.check("pik: knock() sends one tumbling", victim.state == "knocked")
	T.check("pik: it lands, sits dazed, then waits", await _until(T, func(): return victim.state == "idle", 5.0) and _bad(a) == "", _bad(a))
	f.queue_free()

	# ---------------------------------------------------------------- hazards and immunity
	for pair in [["fire", "toasty"], ["shock", "zippy"], ["water", "soggy"]]:
		_put(T, a, 0, 4)
		await _squad(T, a, {"toasty": 2, "soggy": 2, "zippy": 2})
		var hz := Hazard.new()
		hz.kind = pair[0]
		a.add_child(hz)
		hz.global_position = p.global_position
		hz.r = 12.0
		sq._scan = 0.0
		await _until(T, func(): return sq.units.filter(func(u): return u.state == "panic").size() == 4, 3.0)
		var fine: Array = sq.units.filter(func(u): return u.state != "panic")
		T.check("pik: %s: only %s don't mind" % [pair[0], Models.PLURALS[pair[1]]], fine.size() == 2 and fine.all(func(u): return u.type == pair[1]), str(fine.map(func(u): return u.type)))
		if pair[0] == "fire":
			hz.r = 0.0
			Input.action_press("jump")
			await T.wait(0.5)
			Input.action_release("jump")
			await T.frames(3)
			T.check("pik: a quick whistle saves them all", _followers(a) == 6 and sq.count("zippy") == 2)
			hz.r = 12.0
			sq._scan = 0.0
		T.check("pik: too slow: poof, a seed flies home", await _until(T, func(): return sq.units.filter(func(u): return u.state == "seed").size() == 4, 5.0))
		hz.queue_free()
		sq._hazards.clear()
		T.check("pik: and sprouts by its Pod: nobody is lost", await _until(T, func(): return sq.units.filter(func(u): return u.state == "sprout").size() == 4, 6.0) and sq.population("toasty") + sq.population("soggy") + sq.population("zippy") == 6)
		for u in sq.units:
			if u.state == "sprout" and Vector2(u.pos.x - a.pods[u.type].global_position.x, u.pos.z - a.pods[u.type].global_position.z).length() > 6.0:
				T.check("pik: sprout by its own Pod", false, u.type)
		await T.frames(2)

	# ---------------------------------------------------------------- ledges, pools, walls
	await _squad(T, a, {"toasty": 3, "soggy": 3, "zippy": 3})
	_put(T, a, 9, 10)
	mode.p1.aim = Vector3(1, 0, 0)
	mode.p1.reach = 6.0
	await _until(T, func(): return _near_all(a, p.global_position, 5.0), 6.0)
	var up := {}
	for ty in TYPES:
		mode.p1.type = ty
		await T.frames(2)
		var ok_c: bool = mode.p1.ok
		var u = sq.throw(mode.p1, mode.p1.target)
		await _until(T, func(): return u.state != "thrown", 4.0)
		up[ty] = [u.pos.y > a.global_position.y + a.G + 2.0, ok_c]
	T.check("pik: only Zippies reach the ledge (and the cursor says so)", up["zippy"] == [true, true] and up["toasty"] == [false, false] and up["soggy"] == [false, false], str(up))
	var z1 = sq.units.filter(func(u): return u.type == "zippy" and u.pos.y > a.global_position.y + a.G + 2.0)
	sq.call_in(mode.p1, p.global_position, 20.0)
	T.check("pik: whistled, it's cut off up there, so it bubbles home", z1.size() == 1 and await _until(T, func(): return z1[0].state == "follow" and z1[0].pos.y < a.global_position.y + a.G + 0.5, 9.0))
	# into the pool
	_put(T, a, -9, 9)
	mode.p1.aim = Vector3(-1, 0, 0)
	await _until(T, func(): return _near_all(a, p.global_position, 5.0), 6.0)
	mode.p1.type = "soggy"
	await T.frames(2)
	var s = sq.throw(mode.p1, mode.p1.target)
	await _until(T, func(): return s.state != "thrown", 3.0)
	T.check("pik: Soggies swim", s.state == "idle" and a.pool(s.pos.x - a.global_position.x, s.pos.z - a.global_position.z), s.state)
	mode.p1.type = "toasty"
	var d = sq.throw(mode.p1, mode.p1.target)
	await _until(T, func(): return d.state != "thrown", 3.0)
	T.check("pik: Toasties don't (splash, panic)", d.state == "panic" and d.hurt == "water")
	sq.call_in(mode.p1, d.pos, 4.0)
	T.check("pik: whistled out of the water, back on land", await _until(T, func(): return d.state == "follow" and not a.pool(d.pos.x - a.global_position.x, d.pos.z - a.global_position.z), 8.0), "%s" % d.state)
	# round the U wall
	_put(T, a, -14, -8)
	T.check("pik: the squad finds its way round walls", await _until(T, func(): return _near_all(a, p.global_position, 5.0), 12.0) and _bad(a) == "", _bad(a))
	_put(T, a, -14, -18)
	T.check("pik: and back out again", await _until(T, func(): return _near_all(a, p.global_position, 5.0), 12.0))
	# the closed gate: no way through, then a way
	var gate_job := _job(a, "work", Vector3(15, 0, -3), 1, 4)
	gate_job.effort = 0.3
	_put(T, a, 15, 0)
	await _until(T, func(): return _near_all(a, p.global_position, 6.0), 12.0)
	var gp := sq.nav.path(a.to_global(Vector3(15, 2, 0)), a.to_global(Vector3(15, 2, -12)), "toasty") as PackedVector3Array
	T.check("pik: no path through a closed gate", gp.is_empty() or gp[-1].z > a.global_position.z - 4.0)
	T.check("pik: a wall stops a throw", sq.throw_spot(p.global_position, a.to_global(Vector3(15, 2, -8)), "zippy").z > a.global_position.z - 3.6)
	_put(T, a, 15, -12)
	await T.wait(7.0)
	T.check("pik: they can't follow her past a closed gate: they wait, and never hop it", sq.units.all(func(u): return u.state == "follow" and u.pos.z > a.global_position.z - 4.5), str(sq.units.map(func(u): return [u.state, int(u.pos.z - a.global_position.z)])))
	_put(T, a, 15, 0)
	for u in sq.units:
		u.pos = a.to_global(Vector3(15, 2, -14)) + Vector3(u.seed, 0, 0)
		sq.follow(u, mode.p1)
	T.check("pik: shut in (cut off from their Pods): bubbled out to her", await _until(T, func(): return sq.units.all(func(u): return u.state == "follow" and u.pos.z > a.global_position.z - 4.5), 14.0), str(sq.units.map(func(u): return [u.state, int(u.pos.z - a.global_position.z)])))
	_put(T, a, 15, -12)
	for u in sq.units:
		u.pos = a.to_global(Vector3(15, 2, 2)) + Vector3(u.seed, 0, 0)
		u.noway = 0.0
		u.path.clear()
		sq.follow(u, mode.p1)
	a.set_gate(true)
	sq.nav.finish()
	gp = sq.nav.path(a.to_global(Vector3(15, 2, 0)), a.to_global(Vector3(15, 2, -12)), "toasty")
	T.check("pik: the gate opens (nav_changed): they walk through", not gp.is_empty() and gp[-1].z < a.global_position.z - 10.0 and await _until(T, func(): return _near_all(a, p.global_position, 6.0), 8.0))
	gate_job.queue_free()
	a.set_gate(false)
	sq.nav.finish()
	a.vent_on = true
	a.nav_changed.emit()
	sq.nav.finish()
	T.check("pik: a live fire patch is open to Toasties only", sq.nav.raw(a.to_global(Vector3(-2, 2, -18)), "toasty") and not sq.nav.raw(a.to_global(Vector3(-2, 2, -18)), "zippy"))
	a.vent_on = false
	a.nav_changed.emit()
	sq.nav.finish()

	# ---------------------------------------------------------------- sixty of them
	_put(T, a, 0, 0)
	await _squad(T, a, {"toasty": 25, "soggy": 25, "zippy": 25})
	T.check("pik: sixty out at most; the rest rest in their Pods", sq.field() == 60 and sq.resting("zippy") == 15 and sq.population("zippy") == 25, "%d out" % sq.field())
	var worst := ""
	for leg in [Vector2(28, 0), Vector2(28, -28), Vector2(-28, -28), Vector2(-28, 20), Vector2(-28.5, 0), Vector2(0, 0)]:
		_put(T, a, leg.x, leg.y)
		for k in 10:
			await T.frames(8)
			if worst == "":
				worst = _bad(a)
	T.check("pik: sixty herded along the shore: nobody ever off the land", worst == "", worst)
	T.check("pik: and they all catch up", await _until(T, func(): return _near_all(a, p.global_position, 9.0), 15.0))
	Input.action_press("move_right")
	sq.cost_us = 0.0
	await T.wait(3.0)
	Input.action_release("move_right")
	print("      pik: 60 following, squad physics tick %.2f ms (smoothed)" % (sq.cost_us / 1000.0))
	T.check("pik: the crowd stays cheap (under 4 ms a tick even on a busy test machine)", sq.cost_us < 4000.0, "%.2f ms" % (sq.cost_us / 1000.0))
	var spot: Vector3 = a.pods["toasty"].global_position
	sq.sprout("toasty", 1, spot)
	var late = sq.units.filter(func(u): return u.state == "sprout")[0]
	sq.pluck(late, mode.p1)
	T.check("pik: plucking with sixty out sends it to rest", late.state == "seed" and late.rest and await _until(T, func(): return not late in sq.units, 6.0) and sq.resting("toasty") == sq.population("toasty") - sq.count("toasty"), "%s rest %s of %d, %d out" % [late.state, sq.resting("toasty"), sq.population("toasty"), sq.count("toasty")])
	# the Pod menu
	T.tp(spot + Vector3(0, 0.2, 2.4))
	await T.frames(6)
	T.check("pik: a Pod offers its menu", p.interact_target == mode._spots[0] and not mode._spots[0].get_prompt().is_empty())
	T.answers = [2]
	mode._spots[0].interact()
	await T.idle()
	T.check("pik: Everyone home!", await _until(T, func(): return sq.units.is_empty(), 5.0))
	T.answers = [0]
	mode._spots[1].interact()
	await T.idle()
	T.answers.clear()
	T.check("pik: one type called out", sq.count("soggy") == 25 and sq.field() == 25)
	await _until(T, func(): return _followers(a) == 25, 6.0)

	# ---------------------------------------------------------------- co-op mini-captains
	var Coop = load("res://scripts/coop.gd")
	var co = Coop.ensure()
	var h = co.claim(31)
	h.sim_on = true
	co.pick_confirm(h)
	_put(T, a, 0, 4)
	await T.frames(6)
	var hc = mode.captain_of(h)
	T.check("pik co-op: a helper is a captain with their own colour", hc != null and hc.helper and hc.col == h.col and mode._looks.has(hc))
	h.global_position = a.to_global(Vector3(0, a.G + 0.1, -4))     # in view: no toss back
	_put(T, a, 0, 2)
	await _squad(T, a, {"toasty": 8})
	await _tap(T, "roll")
	await T.frames(3)
	h.sim = {"move": Vector2.ZERO, "jump": true}
	hc.aim = (p.global_position - h.global_position).normalized()
	hc.reach = 6.0
	await T.wait(1.2)
	h.sim = {}
	await T.frames(4)
	T.check("pik co-op: their whistle calls Pikpiks to them (no jump)", hc.n >= 5 and h.is_on_floor(), "%d floor %s %s at %s vel %s" % [hc.n, h.is_on_floor(), h.state, h.global_position - a.global_position, h.velocity])
	await _until(T, func(): return sq.units.filter(func(u): return u.captain == hc).all(func(u): return u.pos.distance_to(h.global_position) < 5.0), 8.0)
	var n0: int = hc.n
	h.sim = {"attack": true}
	for i in 3:                         # physics steps, as _tap: held longer, it throws again
		await T.get_tree().physics_frame
	h.sim = {}
	await T.frames(3)
	T.check("pik co-op: they throw their own (no sword)", hc.n == n0 - 1 and h.state == "normal", "%d -> %d" % [n0, hc.n])
	sq.spawn("zippy", 3, h.global_position)
	await _until(T, func(): return int(hc.counts["zippy"]) == 3, 4.0)
	h.sim = {"troop_next": true}
	await T.frames(3)
	h.sim = {}
	T.check("pik co-op: their d-pad picks their troop", hc.type == "zippy" and mode.p1.type != "zippy", hc.type)
	h.sim = {"roll": true}
	await T.frames(3)
	h.sim = {}
	await T.frames(2)
	T.check("pik co-op: and they can dismiss", hc.n == 0)
	sq.call_in(hc, h.global_position, 40.0)
	var had: int = hc.n
	co.remove(h)
	await T.frames(4)
	T.check("pik co-op: a helper leaves; their squad just waits", had > 0 and mode.captain_of(h) == null and sq.captains.size() == 1 and sq.units.filter(func(u): return u.state == "idle").size() >= had)

	# ---------------------------------------------------------------- leaving, every way
	await _leave_steps(T, a)

	# ---------------------------------------------------------------- tidy up
	for ty in TYPES:
		if pops[ty] == null:
			Game.flags.erase("pik_pop_" + ty)
		else:
			Game.flags["pik_pop_" + ty] = pops[ty]
	a.queue_free()
	await T.frames(5)
	T.check("pik: the island can vanish mid-visit and leaves nothing behind", p.pik == null and Game.rig.pik == null and T.hud.hud_layer.get_children().filter(func(n): return n is Mode.SquadHud and n.visible).is_empty())
	Game.items.assign(items0)
	Game.slot_item = slot0
	rig.pitch = pitch0
	T.tp(back + Vector3(0, 0.3, 0))
	await T.frames(6)


## The normal game, exactly: no hooks, camera down, buttons do what they did.
static func _normal(T, what: String) -> void:
	var p = T.player
	var rig = Game.rig
	T.check("pik: %s: the mode is over" % what, p.pik == null and Game.hud.item_slot != null)
	T.check("pik: %s: the camera comes down" % what, await _until(T, func(): return rig.pik == null, 4.0))
	await T.wait(0.8)


static func _leave_steps(T, a: Arena) -> void:
	var p = T.player
	var rig = Game.rig
	var mode = a.mode
	var sq = mode.squad
	_put(T, a, 0, 18)
	await _squad(T, a, {"toasty": 6})
	var yaw0: float = rig.yaw
	var pitch1: float = rig.pitch
	Input.action_press("cam_up")
	await T.wait(0.3)
	Input.action_release("cam_up")
	T.check("pik: the stick's up/down moves the cursor, not the normal camera's tilt", absf(rig.pitch - pitch1) < 0.001 and mode.p1.reach > 7.0, "%.2f reach %.1f" % [rig.pitch - pitch1, mode.p1.reach])
	# pause menu and back
	T.hud._open_menu()
	await T.get_tree().process_frame
	T.hud._close_overlays()
	await T.frames(4)
	T.check("pik: pausing changes nothing", mode.active and p.pik == mode and mode._hud.visible)
	# photo mode and back
	var pm = T.hud.get_node_or_null("PhotoMode")
	if pm != null:
		Game.unlock_time = 0.0
		var op: bool = pm.open()
		await T.get_tree().process_frame
		await T.get_tree().process_frame
		var hid: bool = not mode._looks[mode.p1]["ring"].visible
		pm.close()
		await T.frames(4)
		T.check("pik: photo mode works and comes back overhead", op and hid and mode.active and mode.cam_k >= 1.0 and rig.cam.current)
	# a conversation freezes her and the orders
	await T.idle()
	Game.unlock_time = 0.0
	Game.lock()
	await T.frames(3)
	Input.action_press("attack")
	await T.frames(4)
	Input.action_release("attack")
	T.check("pik: no orders during a conversation", _followers(a) == 6)
	Game.unlock()
	Game.clear_buffer()
	await T.wait(0.3)
	# a cutscene films it and gives the overhead view back
	rig.cine(p.global_position + Vector3(6, 4, 6), p.global_position)
	p.state = "cutscene"
	await T.frames(10)
	p.state = "normal"
	rig.end_cine()
	await T.frames(6)
	T.check("pik: a cutscene hands back the overhead view", mode.active and rig.cam.current and rig.cam.global_position.y > p.global_position.y + 10.0)
	# 1: walk onto the dock
	Game.slot_item = "bombs"
	_put(T, a, 0, 20)
	await T.frames(4)
	var cyc: String = Game.slot_item
	_put(T, a, 0, 25)
	T.check("pik: the dock ends the mode", await _until(T, func(): return not mode.active, 2.0))
	await _normal(T, "dock")
	T.check("pik: dock: camera, tilt, lens and HUD as before", absf(rig.pitch - pitch1) < 0.35 and rig.cam.fov > 68.0 and rig.hit_len < 12.0 and not mode._hud.visible and Game.slot_item == cyc, "pitch %.2f->%.2f fov %.1f len %.1f" % [pitch1, rig.pitch, rig.cam.fov, rig.hit_len])
	T.check("pik: the squad waits on the shore", sq.units.size() == 6 and sq.units.all(func(u): return u.state == "idle" or u.state == "go"))
	Game.unlock_time = 0.0
	await _tap(T, "jump")
	T.check("pik: dock: {jump} jumps again", p.velocity.y > 0.5 or not p.is_on_floor() or p.jump_chain > 0)
	await _until(T, func(): return p.is_on_floor(), 3.0)
	await _tap(T, "attack", 2)
	T.check("pik: dock: {attack} swings the sword again", p.state == "attack" or p.combo_window > 0.0, p.state)
	await T.wait(0.8)
	await _tap(T, "item_next")
	T.check("pik: dock: the d-pad cycles items again", Game.slot_item != "bombs", Game.slot_item)
	# 2: back in, then Old Rudder
	Game.slot_item = "bombs"
	load("res://scripts/bomb.gd").use()
	await T.frames(3)
	var bombs0: int = Game.bombs
	var holding: bool = not T.get_tree().get_nodes_in_group("held_bomb").is_empty()
	_put(T, a, 0, 18)
	T.check("pik: stepping back in with a lit bomb: safe", await _until(T, func(): return mode.active, 3.0) and holding and Game.bombs == bombs0 + 1)
	T.check("pik: the squad on the shore falls in again", await _until(T, func(): return _followers(a) == 6, 4.0), "%d" % _followers(a))
	await _until(T, func(): return T.get_tree().get_nodes_in_group("held_bomb").is_empty(), 2.0)
	T.boat.global_position = a.to_global(Vector3(0, 0, 38))
	T.boat.board()
	T.check("pik: boarding Old Rudder ends it at once", await _until(T, func(): return not mode.active and p.in_boat, 3.0))
	await _normal(T, "boat")
	T.check("pik: boat: the boat's own camera", rig.mode == "boat" and rig.cam.fov > 68.0)
	# 3: ashore again, then a Whoops! back onto the dock
	_put(T, a, 0, 18)
	await _until(T, func(): return mode.active, 3.0)
	p.last_safe = a.to_global(Vector3(0, a.G + 0.1, 26))
	p.safe_timer = -2.0                  # (no fresh safe spot during the fade)
	p.whoops()
	T.check("pik: a Whoops! onto the dock ends it", await _until(T, func(): return not mode.active and not p.whoopsing, 5.0))
	await T.idle()
	await _normal(T, "whoops")
	# 4: whisked away (warps, fainting, story)
	_put(T, a, 0, 18)
	await _until(T, func(): return mode.active and mode.cam_k > 0.5, 3.0)
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	T.check("pik: being whisked away ends it", await _until(T, func(): return not mode.active, 2.0))
	await _normal(T, "warp")
	# 5: on horseback
	_put(T, a, 0, 18)
	await _until(T, func(): return mode.active, 3.0)
	T.check("pik: and it all starts again next time", mode.active and _followers(a) == 6, "%d" % _followers(a))
	T.check("pik: yaw was never forced", absf(angle_difference(rig.yaw, yaw0)) < 3.2)
