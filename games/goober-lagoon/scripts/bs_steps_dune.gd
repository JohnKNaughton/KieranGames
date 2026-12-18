extends RefCounted
## LEVELS-A tests for Dune chapter D1 (id 8, bs_m8.gd "THE DUNE SEA").
##   - builds, title, events sorted, ends with the finale call
##   - worm sign: steady walking on open sand warns, then CHOMPs (toss, no damage, no death)
##   - rocks are safe; hopping breaks your rhythm; reaching a rock mid-warning cancels it
##   - a THUMPER eats the foes around it
##   - a harvester crawler can be shot down
##   - the Old Mouthy finale runs to the mission clear (1 and 4 heroes), no lockout
## Filter: -- --steps=dune


static func run(t) -> void:
	await _basics(t)
	await _worm(t)
	await _thumper(t)
	await _crawler(t)
	await _crawler_lock(t)
	await _tease(t)
	await _finale(t, 1)
	await _finale(t, 4)


static func _basics(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	var m: Node = main.mission
	t.ok(m != null and str(m.get_script().resource_path).ends_with("bs_m8.gd"), "D1: bs_m8.gd builds and runs")
	if m == null:
		return
	t.ok(str(m.title) != "" and str(m.subtitle) != "", "D1: title '%s' / '%s'" % [m.title, m.subtitle])
	var evs: Array = m.events
	var sorted := true
	for i in range(1, evs.size()):
		if float(evs[i]["x"]) < float(evs[i - 1]["x"]):
			sorted = false
	t.ok(sorted, "D1: events sorted by x (%d events)" % evs.size())
	var cps := 0
	for e in evs:
		if str(e["type"]) == "checkpoint":
			cps += 1
	t.ok(cps >= 5, "D1: %d checkpoints" % cps)
	t.ok(str(evs[evs.size() - 1]["type"]) == "call", "D1: last event is the Old Mouthy finale")
	t.ok(m.sand_at(104.0) and not m.sand_at(84.0) and not m.sand_at(500.0), "D1: sand/rock/mesa zones")


## teleport + move the camera there (heroes are clamped to the screen)
static func _tp(t, slot: int, pos: Vector3) -> void:
	if t.main.cam != null:
		t.main.cam.cx = pos.x + 3.0
		if t.main.cam.has_method("_apply"):
			t.main.cam._apply(0.0)
	t.put(slot, pos)
	var p: Node = t.player(slot)
	if p != null:
		p.last_safe = pos     # (the camera glides; an off-screen check would send us back)
		p.has_safe = true


static func _wiggle(t, secs: float, hop: bool = false) -> void:
	var n := int(secs / 0.5)
	for i in n:
		var k := "right" if i % 2 == 0 else "left"
		t.hold(0, k, true)
		if hop:
			t.press(0, "jump", 3)
		await t.wait_phys(30)
		t.hold(0, k, false)


static func _fill(m: Node, p: Node) -> void:
	var d: Dictionary = m.ws._m.get(p, {})
	if not d.is_empty():
		d["k"] = 1.0


## D1 uses the shared worm-sign rule (bs_worm_sign.gd, QA6): walking on sand fills it, a hop
## or rock/ride cancels the warning, ignoring it gets you CHOMPED (no damage)
static func _worm(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	var m: Node = main.mission
	m.ev_i = m.events.size()     # no waves in this test
	t.ok(m.ws != null and m.ws.ranges.size() >= 8, "worm: D1 runs the shared worm sign over %d sand stretches" % (m.ws.ranges.size() if m.ws != null else 0))
	if m.ws == null:
		return
	var ws: Node = m.ws
	t.ok(not ws.on_sand(84.0) and not ws.on_sand(500.0) and ws.on_sand(104.0), "worm: rocks and the mesa are not sand")
	var p: Node = t.player(0)
	var lives0 := int(p.lives)
	# steady walking on sand -> warning -> chomp, no damage
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(10)
	var hp0 := int(p.hp)
	await _wiggle(t, 4.5)
	t.ok(int(ws.warnings) >= 1, "worm: steady walking on sand gives WORM SIGN (warnings %d)" % ws.warnings)
	await t.wait_phys(150)
	t.ok(int(ws.chomps) >= 1, "worm: keeping the rhythm through the warning gets CHOMPED")
	# a clean chomp, watched from the start: standing on sand with a full meter
	await t.wait_phys(60)
	var c1 := int(ws.chomps)
	_fill(m, p)
	var top := 0.0
	for i in 200:
		await t.wait_phys(1)
		top = maxf(top, (p as Node3D).global_position.y)
	t.ok(int(ws.chomps) == c1 + 1, "worm: full meter on sand -> one CHOMP")
	t.ok(top > 1.5, "worm: the chomp tosses the hero (top y %.1f)" % top)
	await t.wait_phys(60)
	t.ok(bool(p.alive) and int(p.hp) == hp0 and int(p.lives) == lives0, "worm: the chomp does no damage (hp %d->%d)" % [hp0, p.hp])
	# rocks are safe
	var w0 := int(ws.warnings)
	_tp(t, 0, Vector3(124.0, 2.4, 0))
	await t.wait_phys(20)
	await _wiggle(t, 6.0)
	t.ok(int(ws.warnings) == w0, "worm: walking on a rock island never wakes the worm")
	# hopping breaks your rhythm
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(60)
	(ws._m[p] as Dictionary)["k"] = 0.0
	await _wiggle(t, 6.0, true)
	t.ok(int(ws.warnings) == w0, "worm: hopping while walking on sand breaks the rhythm (meter %.2f)" % ws.meter(p))
	# a hop during the warning cancels it
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(60)
	var c2 := int(ws.chomps)
	var d2 := int(ws.dodges)
	_fill(m, p)
	await t.wait_phys(10)
	t.ok(float((ws._m[p] as Dictionary)["warn"]) >= 0.0, "worm: full meter starts the warning")
	t.press(0, "jump", 4)
	await t.wait_phys(150)
	t.ok(int(ws.chomps) == c2 and int(ws.dodges) == d2 + 1, "worm: a hop during the warning cancels it (PHEW)")
	# reaching a rock during the warning cancels it
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(60)
	_fill(m, p)
	await t.wait_phys(10)
	var c3 := int(ws.chomps)
	_tp(t, 0, Vector3(124.0, 2.4, 0))
	await t.wait_phys(150)
	t.ok(int(ws.chomps) == c3, "worm: reaching a rock during the warning cancels the chomp")
	# arcade: the chomp still never downs you
	await t.start(1, "arcade", 8)
	m = main.mission
	m.ev_i = m.events.size()
	p = t.player(0)
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(30)
	var lives_a := int(p.lives)
	_fill(m, p)
	await t.wait_phys(150)
	t.ok(int(m.ws.chomps) >= 1 and bool(p.alive) and int(p.lives) == lives_a, "worm: arcade chomp tosses, never downs (lives %d)" % p.lives)


static func _thumper(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	var m: Node = main.mission
	m.ev_i = m.events.size()
	_tp(t, 0, Vector3(90.0, 2.4, 0))
	await t.wait_phys(60)
	var foes: Array = []
	for x in [104.0, 108.0, 112.0]:
		foes.append(main.spawn_enemy("goon_grunt", Vector3(x, 0.5, 0), {"awake": false, "elite": false}))
	await t.wait_phys(5)
	_tp(t, 0, Vector3(98.0, 0.4, 0))
	await t.wait_until(func(): return int(m.thumps) >= 1, 60)
	t.ok(int(m.thumps) >= 1, "thumper: touching the post plants it")
	_tp(t, 0, Vector3(90.0, 2.4, 0))
	await t.wait_phys(200)
	var left := 0
	for f in foes:
		if is_instance_valid(f) and bool(f.get("alive")):
			left += 1
	t.ok(left == 0, "thumper: Old Mouthy eats the foes round it (%d left)" % left)


static func _crawler(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	var m: Node = main.mission
	m.ev_i = m.events.size()
	_tp(t, 0, Vector3(244.0, 2.4, 0))
	await t.wait_phys(60)
	var c: Node3D = m._spawn_crawler(258.0, 250.0, 1.0)
	await t.wait_phys(120)
	t.ok(is_instance_valid(c) and c.global_position.x < 258.0, "crawler: creeps toward the squad on screen")
	t.ok(c.is_in_group("bs_enemy") and c.has_method("bs_box"), "crawler: is a hittable foe")
	c.bs_hit(9999.0, c.global_position, "pea", t.player(0))
	await t.wait_phys(100)
	t.ok(not is_instance_valid(c), "crawler: shot down and cleaned up")


## QA6 C-2: the "shoot that harvester" hint plays while the crawler lock is on
static func _crawler_lock(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	main.god = true
	var m: Node = main.mission
	var li := -1
	var si := -1
	for i in m.events.size():
		var e: Dictionary = m.events[i]
		if li < 0 and str(e["type"]) == "lock" and float(e["x"]) > 250.0:
			li = i
		if str(e["type"]) == "say" and str(e.get("text", "")).begins_with("Shoot that harvester"):
			si = i
	m.ev_i = li
	_tp(t, 0, Vector3(284.0, 2.4, 0))
	await t.wait_until(func(): return not m._lock.is_empty(), 600)
	await t.wait_phys(30)
	t.ok(not m._lock.is_empty() and si >= 0 and m.ev_i > si, "crawler lock: the harvester hint has played while the lock is on")
	var c: Node3D = null
	for e in main.get_tree().get_nodes_in_group("bs_enemy"):
		if str(e.get("kind")) == "spice_harvester":
			c = e
	t.ok(c != null and absf(c.global_position.x - 276.0) < 25.0, "crawler lock: the harvester is there")
	# QA6 L-1 repro: the crawler parked hard against the lock's left edge (268), the hero
	# squeezed at x 264.8 holding right and hopping every 1/3 s: it must pop out, not juggle
	if c != null:
		c.stop_x = 268.0
		c.global_position.x = 268.0
		var p: Node3D = t.player(0)
		await t.wait_until(func(): return main.screen_rect().position.x < 264.3, 600)
		t.put(0, Vector3(264.8, 0.4, 0))
		p.last_safe = Vector3(264.8, 0.4, 0)
		p.has_safe = true
		var inside := 0
		var past := 0.0
		t.hold(0, "right", true)
		for i in 480:
			if i % 20 == 0:
				t.press(0, "jump", 3)
			await t.wait_phys(1)
			if i < 240:
				past = maxf(past, p.global_position.x)
			if is_instance_valid(c) and (c.bs_box() as Rect2).grow(-0.4).has_point(Vector2(p.global_position.x, p.global_position.y + 0.8)):
				inside += 1
		t.hold(0, "right", false)
		t.ok(past > 272.0 and inside < 90, "crawler lock: a hero squeezed at the lock edge gets past the crawler in 4 s (max x %.1f, %d/480 frames inside)" % [past, inside])
	main.god = false


## Q62 A: the background worm tease, decoration only
static func _tease(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	var m: Node = main.mission
	var idx := -1
	for i in m.events.size():
		if float(m.events[i]["x"]) >= 118.0:
			idx = i
			break
	m.ev_i = idx
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_until(func(): return int(m.teases) >= 1, 600)
	t.ok(int(m.teases) >= 1, "tease: Old Mouthy arcs through the background in the first dune field")
	await t.wait_phys(90)
	var arc: Node3D = m.get_node_or_null("WormTease")
	t.ok(arc != null, "tease: the arc is up")
	if arc != null:
		var far := true
		var solid := false
		for c in arc.get_children():
			if c is Node3D and (c as Node3D).global_position.z > -30.0:
				far = false
		var stack: Array = [arc]
		while not stack.is_empty():
			var nd: Node = stack.pop_back()
			if nd is CollisionObject3D or nd.is_in_group("bs_enemy") or nd.is_in_group("bs_hittable"):
				solid = true
			stack.append_array(nd.get_children())
		t.ok(far and not solid, "tease: far behind the play plane (z <= -30), no collision, not a foe")
	var n0 := int(m.teases)
	await t.wait_phys(400)
	t.ok(m.get_node_or_null("WormTease") == null and int(m.teases) == n0, "tease: once, then it's gone")


static func _finale(t, n: int) -> void:
	var main: Node = t.main
	await t.start(n, "easy", 8)
	main.god = true
	var m: Node = main.mission
	var idx := 0
	for i in m.events.size():
		if float(m.events[i]["x"]) >= 744.0:
			idx = i
			break
	m.ev_i = idx
	var Hats = load("res://scripts/bs_hats.gd")
	for s in n:
		_tp(t, s, Vector3(728.0 + s * 1.5, 2.4, 0))
		var pl: Node = t.player(s)
		Hats.dress(pl.model, "propeller", "classic", Color.WHITE)   # a hat to blow off
	var ok_board: bool = await t.wait_until(func(): return str(m.finale) == "ride", 60 * 20)
	t.ok(ok_board, "finale %dP: Old Mouthy surfaces and everybody gets aboard" % n)
	t.ok(m.ws == null or not bool(m.ws.enabled), "finale %dP: the worm sign is off for the ride" % n)
	var riding := 0
	for s in n:
		if m._riding(t.player(s)):
			riding += 1
	t.ok(riding == n, "finale %dP: %d/%d heroes riding" % [n, riding, n])
	await t.wait_until(func(): return str(m.finale) == "off" or main.state == "clear", 60 * 90)
	var f0 := Engine.get_physics_frames()
	var ok_end: bool = await t.wait_until(func(): return main.state == "clear", 60 * 30)
	var fr := Engine.get_physics_frames() - f0
	t.ok(fr <= 60 * 3 + 30, "finale %dP: the burp + sink don't delay the clear (%.1f s after 'everybody off')" % [n, fr / 60.0])
	var left := 0
	for c in m.convoy:
		if is_instance_valid(c) and bool(c.alive):
			left += 1
	var on_rock := 0
	for s2 in n:
		if t.player(s2).global_position.x >= 897.0:
			on_rock += 1
	t.ok(on_rock == n, "finale %dP: everybody hops off onto the end rock (%d/%d, P1 x %.1f)" % [n, on_rock, n, t.player(0).global_position.x])
	t.ok(bool(m.burped) and int(m.hats_blown) == n, "finale %dP: the BURP blew off %d/%d hats" % [n, m.hats_blown, n])
	var back := 0
	for s in n:
		var hat: Node3D = t.player(s).model.head.get_node_or_null("Hat")
		if hat != null and hat.visible:
			back += 1
	t.ok(back == n, "finale %dP: every hat popped back on (%d/%d)" % [n, back, n])
	t.ok(ok_end and left == 0, "finale %dP: the ride smashes the convoy and clears the mission (state %s, x %.0f)" % [n, main.state, m.mouthy.global_position.x if is_instance_valid(m.mouthy) else -1.0])
	main.god = false
