extends RefCounted
## Monkeysphere Island checks. Run alone with  side_test.tscn -- --steps=monkeysphere
## First the course itself (balls stepped directly, no frames needed), then the
## mode: in and out, views, co-op join / leave, followers, bananas, the boat.

const Ball = preload("res://scripts/monkeysphere_ball.gd")
const Map = preload("res://scripts/monkeysphere_map.gd")
const Mode = preload("res://scripts/monkeysphere_mode.gd")
const Coop = preload("res://scripts/coop.gd")
const Followers = preload("res://scripts/side_followers.gd")
const DT := 1.0 / 60.0


static func _ball(isle, at: Vector3, yaw := 0.0):
	var b = Ball.new()
	b.map = isle.map
	b.place(at, yaw)
	return b


## Puts a ball on ribbon `id` at s metres with speed sp.
static func _on(isle, id: String, s: float, sp: float, u := 0.0):
	var r = isle.map.ribbon(id)
	var b = _ball(isle, r.point(s, u, Ball.R))
	b.rib = r
	b.state = "track"
	b.s = s
	b.u = u
	b.vs = sp
	b.p = r.point(s, u, Ball.R)
	return b


## Rides `b` holding the stick along the road; stops when off it.
static func _ride(b, secs: float, dir := 1.0) -> float:
	var t := 0.0
	while t < secs and b.state == "track":
		b.rib.at(b.s)
		b.stick = b.rib.ft * dir
		b.step(DT)
		t += DT
	return t


static func _settle(b, secs: float) -> bool:
	var t := 0.0
	var n0: int = b.bubbles
	while t < secs:
		b.stick = Vector3.ZERO
		b.step(DT)
		t += DT
		if b.bubbles > n0:
			return false
		if b.grounded and b.state in ["free", "track"] and t > 0.3:
			return true
	return false


static func run(T) -> void:
	var isle = T.world.monkeysphere_isle
	T.check("ms: island built at (1,5), named, on the chart", isle != null and Game.cell_of(isle.global_position) == Vector2i(1, 5) and Game.island_names.get(Vector2i(1, 5), "") == "Monkeysphere Island" and Game.island_kinds.get(Vector2i(1, 5), "") == "monkeysphere")
	if isle == null:
		return
	T.check("ms: theme registered", Music._kind_theme.has("monkeysphere"))
	T.check("ms: one activity row", preload("res://scripts/activities.gd").ISLANDS.has("Monkeysphere Island"))
	await T.frames(2)
	_course(T, isle)
	await _live(T, isle)


# ====================================================================== the course

static func _course(T, isle) -> void:
	var map = isle.map
	# --- every road, ridden end to end with the stick held forward
	for r in map.ribbons:
		var b = _on(isle, r.id, 0.5, 8.0)
		var t := _ride(b, 60.0)
		var ok: bool = r.closed or ((b.state == "free" or b.state == "fly") and b.p.distance_to(r.point(r.length, 0.0, 1.1)) < 6.0)
		T.check("ms: %s road rides through" % r.id, ok and b.bubbles == 0, "t=%.1f s=%.0f/%.0f state=%s p=%s" % [t, b.s, r.length, b.state, b.p])
		var ok2 := true
		if not r.closed:
			ok2 = _settle(b, 8.0)
		T.check("ms: the end of %s puts you down safely" % r.id, ok2, "state=%s p=%s" % [b.state, b.p])
	# --- loops and the corkscrew: any speed, even standing still, even backwards
	var red = map.ribbon("red")
	var grips: Array = []
	for i in range(1, red.n):
		if red.G[i] == 1 and red.G[i - 1] == 0:
			grips.append(i * red.ds)
	T.check("ms: two loops and a corkscrew", grips.size() == 3, str(grips))
	for sp in [1.0, 6.0, 12.0, 18.0, 27.0, 34.0]:
		var done := 0
		var top := 0.0
		for g in grips:
			var b = _on(isle, "red", float(g) - 1.5, sp)
			var t := 0.0
			while t < 8.0 and b.loops == 0 and b.state == "track":
				b.rib.at(b.s)
				b.stick = b.rib.ft
				b.step(DT)
				top = maxf(top, -b.up.y)
				t += DT
			if b.loops == 1 and b.s > float(g) + 30.0:
				done += 1
		T.check("ms: loops hold at %.0f m/s" % sp, done == 3 and top > 0.95, "done=%d upside=%.2f" % [done, top])
	var idle = _on(isle, "red", float(grips[0]) + 20.0, 0.0)
	var ti := 0.0
	while ti < 8.0 and idle.loops == 0 and idle.state == "track":
		idle.step(DT)
		ti += DT
	T.check("ms: stopped halfway up a loop with no stick, it still carries you through", idle.loops == 1, "state=%s s=%.0f" % [idle.state, idle.s])
	var back = _on(isle, "red", float(grips[0]) + 40.0, -14.0)
	var tb := 0.0
	while tb < 8.0 and back.loops == 0 and back.state == "track":
		back.rib.at(back.s)
		back.stick = -back.rib.ft
		back.step(DT)
		tb += DT
	T.check("ms: loops hold backwards too", back.loops == 1, "state=%s s=%.0f" % [back.state, back.s])
	var hopper = _on(isle, "red", float(grips[0]) + 18.0, 18.0)
	for i in 120:
		hopper.hop = i % 20 == 0
		hopper.step(DT)
	T.check("ms: hopping inside a loop cannot drop you", hopper.bubbles == 0 and hopper.loops == 1, "state=%s" % hopper.state)
	# --- launchers: springs and cannons land somewhere you can roll
	var li := 0
	for c in map.springs + map.cannons:
		li += 1
		var b = _ball(isle, (c["p"] as Vector3) + Vector3(0, Ball.R + 0.05, 0))
		b.trig_cd = 0.0
		var flew := false
		var t := 0.0
		while t < 12.0:
			b.step(DT)
			flew = flew or b.state == "fly"
			t += DT
			if flew and b.state != "fly":
				break
		var hit := _settle(b, 6.0)
		T.check("ms: launcher %d flies and lands" % li, flew and hit and b.bubbles == 0 and b.p.distance_to(c["to"]) < 16.0, "flew=%s state=%s p=%s want=%s" % [flew, b.state, b.p, c["to"]])
	# --- checkpoints are good places to stand
	for k in map.checkpoints.size():
		var c: Dictionary = map.checkpoints[k]
		var b = _ball(isle, (c["p"] as Vector3) + Vector3(0, Ball.R + 0.9, 0), c["yaw"])
		T.check("ms: checkpoint %d is solid" % k, _settle(b, 4.0) and b.p.distance_to(c["p"]) < 6.0, "%s -> %s %s" % [c["p"], b.p, b.state])
	# --- bananas
	var stray := 0
	for e in map.bananas:
		var q: Vector3 = e[0]
		if Vector2(q.x, q.z).length() > 101.0 and q.y < 2.5:
			stray += 1
	T.check("ms: plenty of bananas, none out at sea", map.bananas.size() > 200 and stray == 0, "%d, %d stray" % [map.bananas.size(), stray])
	# --- hop, boost, brake
	var b1 = _ball(isle, Vector3(20, Map.G + Ball.R, -20))
	_settle(b1, 1.0)
	b1.hop = true
	b1.step(DT)
	var peak := 0.0
	for k in 60:
		b1.step(DT)
		peak = maxf(peak, b1.p.y)
	T.check("ms: hop clears a kerb", peak > Map.G + Ball.R + 1.2 and peak < Map.G + Ball.R + 3.0, "%.2f" % (peak - Map.G - Ball.R))
	b1 = _ball(isle, Vector3(0, Map.G + Ball.R, -50))
	_settle(b1, 1.0)
	b1.stick = Vector3(0, 0, -1)
	b1.boost = true
	b1.step(DT)
	T.check("ms: boost kicks in and cools down", b1.v.length() > 24.0 and b1.boost_cd > 1.0, "%.1f" % b1.v.length())
	b1.boost = true
	var v1: float = b1.v.length()
	b1.step(DT)
	T.check("ms: no boost while cooling down", b1.v.length() <= v1 + 0.1)
	b1.brake = true
	for k in 90:
		b1.stick = Vector3.ZERO
		b1.brake = true
		b1.step(DT)
	T.check("ms: brake stops it", b1.v.length() < 0.5, "%.2f" % b1.v.length())
	# --- falling in the sea, falling off, and being wedged: back to the checkpoint
	b1 = _ball(isle, Vector3(0, 12, 118))
	b1.cp = 1
	for k in 300:
		b1.step(DT)
	T.check("ms: the sea bubbles you back", b1.bubbles == 1 and b1.state == "free" and b1.p.distance_to(map.checkpoints[1]["p"]) < 5.0, "bubbles=%d p=%s" % [b1.bubbles, b1.p])
	b1 = _ball(isle, Vector3(Map.TOWER_R + Ball.R, Map.G + Ball.R, 0))
	b1.cp = 1
	for k in 420:
		b1.stick = Vector3(-1, 0, 0)
		b1.step(DT)
		if b1.bubbles > 0:
			break
	T.check("ms: wedged against something, it bubbles back by itself", b1.bubbles == 1, "p=%s" % b1.p)
	# --- nothing traps a ball: random rolling all over, no NaN, bounded
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var worst := 0
	var bad := 0
	var total := 0
	var far := 0.0
	for k in 12:
		var g: Vector3 = map.goals[k % map.goals.size()]
		var b = _ball(isle, g + Vector3(0, Ball.R + 0.2, 0))
		var dir := Vector3(1, 0, 0)
		for f in 3600:
			if f % 50 == 0:
				dir = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
				b.boost = rng.randf() < 0.3
				b.hop = rng.randf() < 0.3
			b.stick = dir
			b.step(DT)
			b.events.clear()
			if not b.p.is_finite() or not b.spin.is_finite() or absf(b.up.length() - 1.0) > 0.05:
				bad += 1
				break
			far = maxf(far, Vector2(b.p.x, b.p.z).length())
		worst = maxi(worst, b.bubbles)
		total += b.bubbles
	T.check("ms: 12 minutes of random rolling stays sane", bad == 0 and far < 190.0 and worst < 14, "bad=%d far=%.0f bubbles worst=%d total=%d" % [bad, far, worst, total])


# ====================================================================== the mode

static func _live(T, isle) -> void:
	var p = T.player
	var hud = T.hud
	var m = isle.mode
	var rig = Game.rig
	var root: Viewport = T.get_tree().root
	var old_best := int(Game.flags.get("ms_best", 0))
	Game.flags["ms_best"] = 0
	# --- on the dock she is just Wren
	T.tp(isle.to_global(Vector3(0, 1.8, -112)))
	await T._wait_for(func(): return p.is_on_floor() and isle.awake, 6.0)
	await T.frames(20)
	T.check("ms: on the dock the game is the ordinary one", not m.active and p.pik == null and rig.pik == null and p.is_on_floor(), "y=%.2f" % p.global_position.y)
	# --- Old Rudder can put in and out here
	var b0: Vector3 = T.boat.global_position
	T.check("ms: clear water off the dock", not T.boat._land_at(isle.to_global(Vector3(0, 0, -160))) and not T.boat._land_at(isle.to_global(Vector3(8, 0, -125))))
	T.boat.global_position = isle.to_global(Vector3(7.5, 0, -122))
	T.check("ms: the dock is a landing place", T.boat._find_shore() != null)
	# --- ashore: into the ball
	T.tp(isle.to_global(Vector3(0, 2.6, -94)))
	var ok: bool = await T._wait_for(func(): return m.active, 6.0)
	T.check("ms: past the gate she pops into a ball", ok)
	if not ok:
		return
	var r1 = isle.roller_of(p)
	await T.frames(8)
	T.check("ms: controls, camera and HUD are the island's own", p.pik == m and rig.pik == m and not hud.hud_layer.visible and p.shape.disabled and r1 != null)
	T.check("ms: one player keeps the ordinary full screen", m.split == 0 and not root.disable_3d and m.views.size() == 1 and rig.cam.current)
	T.check("ms: a save from here is on the dock", isle.to_local(p.last_safe).z < Map.GATE_Z)
	r1.ball.place(Vector3(0, Map.G + Ball.R, -70), 0.0)
	m.views[0].fresh = true
	await T.frames(6)
	var z0: float = r1.ball.p.z
	Input.action_press("move_forward")
	await T._wait_for(func(): return r1.ball.p.z > z0 + 6.0, 6.0)
	Input.action_release("move_forward")
	T.check("ms: stick rolls it along the camera, and Wren goes with it", r1.ball.p.z > z0 + 6.0 and p.global_position.distance_to(isle.to_global(r1.ball.p)) < 2.0, "dz=%.1f" % (r1.ball.p.z - z0))
	var cam_d: float = rig.cam.global_position.distance_to(isle.to_global(r1.ball.p))
	T.check("ms: the camera follows the ball", cam_d < 18.0 and cam_d > 2.0, "%.1f" % cam_d)
	r1.ball.place(Vector3(20, Map.G + Ball.R, -20), 0.0)
	await T._wait_for(func(): return r1.ball.grounded, 3.0)
	Input.action_press("jump")
	var hopped: bool = await T._wait_for(func(): return r1.ball.p.y > Map.G + Ball.R + 0.5, 3.0)
	Input.action_release("jump")
	T.check("ms: jump hops", hopped)
	await T._wait_for(func(): return r1.ball.grounded, 3.0)
	Input.action_press("sprint")
	var fast: bool = await T._wait_for(func(): return r1.ball.speed() > 22.0, 3.0)
	Input.action_release("sprint")
	T.check("ms: sprint boosts", fast, "%.1f" % r1.ball.speed())
	# --- bananas
	var pick := Vector3.ZERO
	for i in isle.map.bananas.size():
		if isle.banana_here(i) and absf((isle.map.bananas[i][0] as Vector3).y - Map.G - 1.25) < 0.1:
			pick = isle.map.bananas[i][0]
			break
	var n0: int = r1.bananas
	r1.ball.place(pick, 0.0)
	await T._wait_for(func(): return r1.bananas > n0, 3.0)
	T.check("ms: rolling over a banana eats it", r1.bananas > n0)
	var gone := 0
	for i in isle.map.bananas.size():
		if not isle.banana_here(i):
			gone += 1
	for k in 1300:
		isle._banana_tick(DT)
	var still := 0
	for i in isle.map.bananas.size():
		if not isle.banana_here(i):
			still += 1
	T.check("ms: eaten bananas grow back", gone > 0 and still < gone, "%d -> %d" % [gone, still])
	# --- residents, bumper cars (the whole island stepped, no frames)
	var mk: Array = isle.rollers.filter(func(r): return r.kind == "resident")
	T.check("ms: four resident monkeys in balls", mk.size() == 4)
	var at0: Array = mk.map(func(r): return r.ball.p)
	var eat0: int = isle.eaten
	var drop0: int = isle.dropped
	r1.ball.place(Vector3(0, Map.G + Ball.R, -86), 0.0)
	for k in 2400:
		isle._physics_process(DT)
	var moved := 0
	for i in mk.size():
		if (at0[i] as Vector3).distance_to(mk[i].ball.p) > 5.0:
			moved += 1
	T.check("ms: residents roam, eat bananas and drop new ones", moved >= 3 and isle.eaten > eat0 and isle.dropped > drop0, "moved %d eaten %d dropped %d" % [moved, isle.eaten - eat0, isle.dropped - drop0])
	T.check("ms: dropped bananas stay pooled", isle.live_drops() <= isle.DROP_N)
	r1.ball.place(Vector3(Map.ARENA.x, Map.G + Ball.R, Map.ARENA.z), 0.0)
	var bk: int = isle.bonks
	for k in 1500:
		isle._physics_process(DT)
		if isle.bonks > bk:
			break
	T.check("ms: bumper cars bonk you", isle.bonks > bk)
	var inside := true
	for c in isle.map.cars:
		inside = inside and Vector2(c["p"].x - Map.ARENA.x, c["p"].z - Map.ARENA.z).length() < Map.ARENA_R
	T.check("ms: the cars stay in their arena", inside)
	await T.frames(4)
	# --- a script moves Wren: the ordinary game, at once, where she was put
	T.tp(isle.to_global(Vector3(0, 1.8, -118)))
	await T._wait_for(func(): return not m.active, 4.0)
	T.check("ms: a warp ends it cleanly", not m.active and p.pik == null and rig.pik == null and not p.shape.disabled and isle.roller_of(p) == null and isle.to_local(p.global_position).z < -110.0)
	await T.frames(6)
	var sq: float = p.model.get_meta("sq", 0.0)     # her own landing squash may be playing
	T.check("ms: HUD and camera are back", hud.hud_layer.visible and rig.cam.basis.is_equal_approx(Basis.IDENTITY) and p.model.scale.is_equal_approx(Vector3(1.0 - sq * 0.5, 1.0 + sq, 1.0 - sq * 0.5)) and p.model.position.length() < 0.5, "%s %s %s" % [hud.hud_layer.visible, rig.cam.basis, p.model.scale])
	await T._wait_for(func(): return p.is_on_floor(), 4.0)
	T.check("ms: she stands on the dock again", p.is_on_floor())
	T.check("ms: ... at her own size", await T._wait_for(func(): return p.model.scale.distance_to(Vector3.ONE) < 0.02, 4.0), str(p.model.scale))
	# --- rolling out through the gate
	T.tp(isle.to_global(Vector3(0, 2.6, -94)))
	await T._wait_for(func(): return m.active, 6.0)
	r1 = isle.roller_of(p)
	r1.bananas = 123
	r1.ball.place(Vector3(0, Map.G + Ball.R, -95), 180.0)
	r1.ball.v = Vector3(0, 0, -12)
	await T._wait_for(func(): return not m.active, 5.0)
	await T._wait_for(func(): return p.is_on_floor(), 4.0)
	var q: Vector3 = isle.to_local(p.global_position)
	T.check("ms: rolling out of the gate puts her on the dock on foot", not m.active and q.z < -100.0 and q.z > -112.0 and p.is_on_floor(), str(q))
	T.check("ms: the best count is kept", int(Game.flags.get("ms_best", 0)) == 123)
	# --- the boat
	T.boat.global_position = isle.to_global(Vector3(7.5, 0, -104))
	T.boat.occupied = false
	T.tp(isle.to_global(Vector3(0, 2.6, -94)))
	await T._wait_for(func(): return m.active, 6.0)
	await T._wait_for(func(): return m.board_ok, 3.0)
	T.check("ms: Old Rudder offers to take her aboard", m.board_ok)
	Input.action_press("interact")
	await T._wait_for(func(): return p.in_boat, 4.0)
	Input.action_release("interact")
	T.check("ms: boarding from the ball", p.in_boat and not m.active and p.pik == null and T.boat.occupied)
	await T.frames(6)
	T.tp(isle.to_global(Vector3(0, 1.8, -118)))
	T.boat.global_position = isle.to_global(Vector3(7.5, 0, -128))
	await T.frames(6)
	await _coop(T, isle)
	await _follow(T, isle)
	# --- tidy
	T.boat.global_position = b0
	Game.flags["ms_best"] = old_best
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(6)
	T.check("ms: away from the island nothing is left on", not m.active and not root.disable_3d and m.hidden_isles.is_empty() and m._layer == null)


static func _coop(T, isle) -> void:
	var p = T.player
	var m = isle.mode
	var root: Viewport = T.get_tree().root
	var co = Coop.ensure()
	var sun0: bool = T.main.sun.shadow_enabled
	var glow0: bool = T.main.env.glow_enabled
	await T._wait_for(func(): return p.is_on_floor(), 4.0)
	var hs: Array = []
	var h = co.claim(40)
	h.sim_on = true
	co.pick_confirm(h)
	hs.append(h)
	await T.frames(10)
	T.check("ms: on the dock a helper is an ordinary helper", not m.active and isle.roller_of(h) == null and not h.shape.disabled)
	var mxf: Transform3D = h.model.transform
	T.tp(isle.to_global(Vector3(0, 2.6, -94)))
	await T._wait_for(func(): return m.active and m.views.size() == 2, 8.0)
	T.check("ms: the helper gets a ball and a view too", m.split == 2 and isle.roller_of(h) != null and root.disable_3d and h.shape.disabled)
	# live joins, 3 .. 8 views
	var first = m.views[0]
	var second = m.views[1]
	for n in range(3, 9):
		var h2 = co.claim(40 + n)
		h2.sim_on = true
		co.pick_confirm(h2)
		hs.append(h2)
		await T._wait_for(func(): return m.views.size() == n, 6.0)
		var good: bool = m.views.size() == n and m.split == n
		var area := 0.0
		var whole: Vector2 = T.main.get_viewport().get_visible_rect().size
		for i in m.views.size():
			var w = m.views[i]
			good = good and w.vp != null and w.cam.current and w.vp.size.x >= 64 and Rect2(Vector2.ZERO, whole).grow(0.5).encloses(w.rect)
			area += w.rect.get_area()
			for j in i:
				good = good and not w.rect.grow(-1.0).intersects(m.views[j].rect.grow(-1.0))
		T.check("ms: %d players, %d views" % [n, n], good and area > whole.x * whole.y * 0.95, "views=%d area=%.2f" % [m.views.size(), area / (whole.x * whole.y)])
	T.check("ms: those already playing keep their view and camera", m.views[0] == first and m.views[1] == second)
	T.check("ms: small views drop shadows, glow and the far islands", not T.main.sun.shadow_enabled and not T.main.env.glow_enabled)
	# each one has their own pad and camera
	var a = hs[0]
	var b = hs[1]
	var ra = isle.roller_of(a)
	var rb = isle.roller_of(b)
	ra.ball.place(Vector3(16, Map.G + Ball.R, -24), 90.0)
	rb.ball.place(Vector3(-22, Map.G + Ball.R, -20), 0.0)
	m.view_of(ra).fresh = true
	m.view_of(rb).fresh = true
	await T.frames(6)
	var b_was: Vector3 = rb.ball.p
	var a_was: Vector3 = ra.ball.p
	a.sim = {"move": Vector2(0, -1)}
	await T._wait_for(func(): return ra.ball.p.x > a_was.x + 4.0, 5.0)
	T.check("ms: a helper rolls their own ball by their own camera", ra.ball.p.x > a_was.x + 4.0 and rb.ball.p.distance_to(b_was) < 4.0, "%.1f" % (ra.ball.p.x - a_was.x))
	a.sim = {}
	T.check("ms: helpers go along inside their balls", a.global_position.distance_to(isle.to_global(ra.ball.p)) < 2.0 and not a.ring.visible and not a.tag.visible)
	var hh: Vector3 = m.view_of(rb).h
	b.sim = {"cam": Vector2(1, 0)}
	await T._wait_for(func(): return m.view_of(rb).h.angle_to(hh) > 0.4, 4.0)
	T.check("ms: their right stick turns only their view", m.view_of(rb).h.angle_to(hh) > 0.4)
	rb.ball.place(Vector3(-22, Map.G + Ball.R, -20), 0.0)
	b.sim = {}
	await T._wait_for(func(): return rb.ball.grounded, 3.0)
	b.sim = {"jump": true}
	var hop: bool = await T._wait_for(func(): return not rb.ball.grounded, 3.0)
	T.check("ms: helpers hop", hop)
	b.sim = {}
	# bumping
	var r1 = isle.roller_of(p)
	r1.ball.place(Vector3(0, Map.G + Ball.R, -70), 0.0)
	ra.ball.place(Vector3(0, Map.G + Ball.R, -65), 0.0)
	r1.ball.v = Vector3(0, 0, 18)
	await T._wait_for(func(): return ra.ball.v.z > 4.0, 3.0)
	T.check("ms: balls bump each other", ra.ball.v.z > 4.0, "%.1f" % ra.ball.v.z)
	# pause menu, photo mode, a cutscene: views stay out of the way and return
	T.hud._open_menu()
	await T.frames(4)
	T.check("ms: the pause menu opens over the views", T.hud.menu_open and m._layer.visible and m.views.size() == 8)
	T.hud._close_overlays()
	await T.frames(6)
	var ph = preload("res://scripts/photo_mode.gd").inst()
	if ph.open():
		for k in 4:
			await T.get_tree().process_frame
		T.check("ms: photo mode has the whole screen", not m._layer.visible and not root.disable_3d)
		ph.close()
		for k in 4:
			await T.get_tree().process_frame
		T.check("ms: and the views come back after", m._layer.visible and root.disable_3d and m.active)
	else:
		T.check("ms: photo mode opens", false)
	Game.rig.cine(isle.to_global(Vector3(0, 30, -140)), isle.to_global(Vector3.ZERO))
	for k in 4:
		await T.get_tree().process_frame
	T.check("ms: a cutscene camera has the whole screen", not m._layer.visible and not root.disable_3d)
	Game.rig.end_cine()
	for k in 4:
		await T.get_tree().process_frame
	T.check("ms: then the views again", m._layer.visible and root.disable_3d)
	# live leave
	co.remove(hs.pop_back())
	await T._wait_for(func(): return m.views.size() == 7, 4.0)
	T.check("ms: somebody leaves: seven views", m.views.size() == 7 and m.split == 7 and isle.players().size() == 7)
	while hs.size() > 1:
		co.remove(hs.pop_back())
	await T._wait_for(func(): return m.views.size() == 2, 4.0)
	T.check("ms: two again, shadows and glow back", m.views.size() == 2 and T.main.sun.shadow_enabled == sun0 and T.main.env.glow_enabled == glow0)
	# out
	isle.roller_of(p).ball.place(Vector3(0, Map.G + Ball.R, -95), 180.0)
	isle.roller_of(p).ball.v = Vector3(0, 0, -12)
	await T._wait_for(func(): return not m.active, 5.0)
	await T.frames(8)
	T.check("ms: helpers step out with Wren", not m.active and not a.shape.disabled and a.mode == "play" and a.tag.visible and a.global_position.distance_to(p.global_position) < 15.0 and a.model.scale.is_equal_approx(mxf.basis.get_scale()) and a.model.position.length() < 0.5)
	T.check("ms: one ordinary screen, nothing left over", not root.disable_3d and m.views.is_empty() and m.split == 0 and T.hud.hud_layer.visible and m.hidden_isles.is_empty())
	co.remove_all()
	await T.frames(8)


static func _follow(T, isle) -> void:
	var p = T.player
	var m = isle.mode
	var pal = null
	for mk in T.world.monkey_isle.monkeys:
		if not Followers.is_following(mk):
			pal = mk
			break
	if pal == null or Followers.count() >= Followers.MAX or not Followers.recruit(pal):
		T.check("ms: a monkey to bring along", Followers.count() > 0)
		return
	await T.frames(10)
	T.tp(isle.to_global(Vector3(0, 2.6, -94)))
	await T._wait_for(func(): return m.active and isle.roller_of(pal) != null, 8.0)
	var r = isle.roller_of(pal)
	T.check("ms: a follower rolls in its own ball", r != null and r.kind == "follower" and pal.has_meta("ms_ball"))
	if r != null:
		var r1 = isle.roller_of(p)
		r1.ball.place(Vector3(0, Map.G + Ball.R, -55), 0.0)
		r.ball.place(Vector3(3, Map.G + Ball.R, -84), 0.0)
		await T._wait_for(func(): return r.ball.p.distance_to(r1.ball.p) < 12.0, 12.0)
		T.check("ms: and keeps up with Wren", r.ball.p.distance_to(r1.ball.p) < 14.0 and pal.global_position.distance_to(isle.to_global(r.ball.p)) < 3.0, "%.1f" % r.ball.p.distance_to(r1.ball.p))
	T.tp(isle.to_global(Vector3(0, 1.8, -118)))
	await T._wait_for(func(): return not m.active, 4.0)
	await T.frames(20)
	T.check("ms: back on the dock it follows on foot", not pal.has_meta("ms_ball") and Followers.is_following(pal) and pal.scale.is_equal_approx(Vector3.ONE) and pal.global_position.distance_to(p.global_position) < 26.0 and isle.roller_of(pal) == null)
	Followers.dismiss(pal)
	await T.frames(6)
