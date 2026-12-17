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
	t.ok(m.sand_at(100.0) and not m.sand_at(84.0) and not m.sand_at(500.0), "D1: sand/rock/mesa zones")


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


static func _worm(t) -> void:
	var main: Node = t.main
	await t.start(1, "easy", 8)
	var m: Node = main.mission
	m.ev_i = m.events.size()     # no waves in this test
	var p: Node = t.player(0)
	# steady walking on sand -> warning -> chomp, no damage
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(10)
	var hp0 := int(p.hp)
	var lives0 := int(p.lives)
	await _wiggle(t, 4.5)
	t.ok(int(m.warnings) >= 1, "worm: steady walking on sand gives WORM SIGN (warnings %d)" % m.warnings)
	await t.wait_phys(200)
	t.ok(int(m.chomps) >= 1, "worm: keeping the rhythm through the warning gets CHOMPED")
	# a clean chomp, watched from the start: standing on sand with a full meter
	await t.wait_phys(60)
	var c1 := int(m.chomps)
	m.worm[0]["m"] = 1.3
	var top := 0.0
	for i in 200:
		await t.wait_phys(1)
		top = maxf(top, (p as Node3D).global_position.y)
	t.ok(int(m.chomps) == c1 + 1, "worm: full meter on sand -> one CHOMP")
	t.ok(top > 3.5, "worm: the chomp tosses the hero high (top y %.1f)" % top)
	await t.wait_phys(90)
	t.ok(bool(p.alive) and int(p.hp) == hp0 and int(p.lives) == lives0, "worm: the chomp does no damage (hp %d->%d)" % [hp0, p.hp])
	# rocks are safe
	var w0 := int(m.warnings)
	_tp(t, 0, Vector3(124.0, 2.4, 0))
	await t.wait_phys(20)
	await _wiggle(t, 6.0)
	t.ok(int(m.warnings) == w0, "worm: walking on a rock island never wakes the worm")
	# hopping breaks your rhythm
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(60)
	m.worm[0]["m"] = 0.0
	await _wiggle(t, 6.0, true)
	t.ok(int(m.warnings) == w0, "worm: hopping while walking on sand breaks the rhythm (meter %.2f)" % float(m.worm[0]["m"]))
	# warning cancelled by reaching a rock
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(60)
	m.worm[0]["m"] = 1.3
	await t.wait_phys(5)
	var c0 := int(m.chomps)
	t.ok(float(m.worm[0]["warn"]) >= 0.0, "worm: full meter starts the warning (x %.1f y %.1f sand %s)" % [(p as Node3D).global_position.x, (p as Node3D).global_position.y, m._hero_on_sand(p)])
	_tp(t, 0, Vector3(124.0, 2.4, 0))
	await t.wait_phys(180)
	t.ok(int(m.chomps) == c0, "worm: reaching a rock during the warning cancels the chomp")
	# arcade: the chomp still never downs you
	await t.start(1, "arcade", 8)
	m = main.mission
	m.ev_i = m.events.size()
	p = t.player(0)
	_tp(t, 0, Vector3(108.0, 0.4, 0))
	await t.wait_phys(10)
	var lives_a := int(p.lives)
	m.worm[0]["m"] = 1.3
	await t.wait_phys(150)
	t.ok(int(m.chomps) >= 1 and bool(p.alive) and int(p.lives) == lives_a, "worm: arcade chomp tosses, never downs (lives %d)" % p.lives)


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
	for s in n:
		_tp(t, s, Vector3(728.0 + s * 1.5, 2.4, 0))
	var ok_board: bool = await t.wait_until(func(): return str(m.finale) == "ride", 60 * 20)
	t.ok(ok_board, "finale %dP: Old Mouthy surfaces and everybody gets aboard" % n)
	var riding := 0
	for s in n:
		if m._riding(t.player(s)):
			riding += 1
	t.ok(riding == n, "finale %dP: %d/%d heroes riding" % [n, riding, n])
	var ok_end: bool = await t.wait_until(func(): return main.state == "clear", 60 * 90)
	var left := 0
	for c in m.convoy:
		if is_instance_valid(c) and bool(c.alive):
			left += 1
	t.ok(ok_end and left == 0, "finale %dP: the ride smashes the convoy and clears the mission (state %s, x %.0f)" % [n, main.state, m.mouthy.global_position.x if is_instance_valid(m.mouthy) else -1.0])
	main.god = false
