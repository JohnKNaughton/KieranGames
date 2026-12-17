extends RefCounted
## CORE tests: movement, shooting, pickups, crates, camera, lock, mediums, death rules,
## 4 players. Run: bs_test.tscn -- --steps=core

const Kit = preload("res://scripts/bs_kit.gd")


static func run(t) -> void:
	var m = t.main
	await t.start(1, "easy", 0)
	t.ok(m.state == "playing", "sandbox starts playing")
	t.ok(m.players.size() == 1, "one player")
	var p = t.player(0)
	t.ok(p != null and p.alive, "player alive")
	await t.wait_until(func(): return p.on_ground, 120)
	t.ok(p.on_ground, "player lands on the ground")
	await t.shot("core_start")

	# --- run right
	var x0: float = p.global_position.x
	t.hold(0, "right", true)
	await t.wait_phys(40)
	t.hold(0, "right", false)
	t.ok(p.global_position.x > x0 + 3.0, "runs right (%.1f -> %.1f)" % [x0, p.global_position.x])
	t.ok(p.facing == 1, "faces right")

	# --- jump + variable height
	await t.wait_until(func(): return p.on_ground, 60)
	var y0: float = p.global_position.y
	t.hold(0, "jump", true)
	var peak := y0
	for i in 50:
		await t.wait_phys(1)
		peak = maxf(peak, p.global_position.y)
	t.hold(0, "jump", false)
	await t.wait_phys(2)
	t.ok(peak > y0 + 2.0, "full jump is high (%.2f m)" % (peak - y0))
	await t.wait_until(func(): return p.on_ground, 120)
	t.press(0, "jump", 3)
	var peak2: float = p.global_position.y
	var yb: float = p.global_position.y
	for i in 50:
		await t.wait_phys(1)
		peak2 = maxf(peak2, p.global_position.y)
	t.ok(peak2 - yb < (peak - y0) * 0.75, "tap jump is lower (%.2f m)" % (peak2 - yb))
	await t.wait_until(func(): return p.on_ground, 120)

	# --- coyote time: walk off a platform edge and still jump
	var pl = null
	var bestd := 1e9
	for n in m.get_tree().get_nodes_in_group("bs_platform"):
		var dd: float = absf(n.plat_top().x - p.global_position.x)
		if dd < bestd:
			bestd = dd
			pl = n
	if pl != null:
		var top: Vector3 = pl.plat_top()
		t.put(0, Vector3(top.x + 1.0, top.z + 1.5, 0))
		await t.wait_until(func(): return p.plat == pl, 90)
		t.ok(p.plat == pl, "lands on a jump-through platform")
		# drop through
		t.hold(0, "down", true)
		t.press(0, "jump", 2)
		await t.wait_phys(10)
		t.hold(0, "down", false)
		t.ok(p.plat != pl and p.global_position.y < top.z - 0.2, "down + jump drops through")
		await t.wait_until(func(): return p.on_ground, 120)
		# pass up through from below
		t.put(0, Vector3(top.x + 1.5, top.z - 2.2, 0))
		await t.wait_until(func(): return p.is_on_floor(), 60)
		t.hold(0, "jump", true)
		await t.wait_until(func(): return p.plat == pl, 90)
		t.hold(0, "jump", false)
		t.ok(p.plat == pl, "jumps up through and lands on top")
		# coyote: run off the right end then jump a few frames late
		t.hold(0, "right", true)
		await t.wait_until(func(): return p.plat == null, 120)
		await t.wait_phys(3)
		var vy_before: float = p.velocity.y
		t.press(0, "jump", 2)
		await t.wait_phys(4)
		t.hold(0, "right", false)
		t.ok(vy_before <= 0.0 and p.velocity.y > 2.5, "coyote jump after leaving the edge (%.1f -> %.1f)" % [vy_before, p.velocity.y])
		await t.wait_until(func(): return p.on_ground, 120)

	# --- shooting a dummy
	var px: float = p.global_position.x
	var d = Kit.dummy(m.mission, px + 6.0, m.mission.ground_y(px + 6.0), {"hp": 3.0, "touch": false})
	await t.wait_phys(2)
	p.facing = 1
	var hits0: int = m.bullets.hits_total
	t.hold(0, "fire", true)
	var dw: WeakRef = weakref(d)
	await t.wait_until(func(): return dw.get_ref() == null or not dw.get_ref().alive, 180)
	t.hold(0, "fire", false)
	t.ok(m.bullets.hits_total > hits0, "pea shots hit a dummy")
	t.ok(not is_instance_valid(d) or not d.alive, "dummy pops")
	t.ok(p.score > 0, "score went up (%d)" % p.score)

	# --- muzzle height
	var mz: Vector3 = p.muzzle_pos()
	t.ok(mz.y - p.global_position.y > 0.6 and mz.y - p.global_position.y < 1.7, "muzzle at arm height (%.2f)" % (mz.y - p.global_position.y))
	t.hold(0, "right", true)
	t.hold(0, "fire", true)
	await t.wait_phys(12)
	mz = p.muzzle_pos()
	t.ok(mz.y - p.global_position.y > 0.6, "muzzle at arm height while running (%.2f, x %.2f)" % [mz.y - p.global_position.y, mz.x - p.global_position.x])
	var low := 0
	for bd in m.bullets.b:
		if (bd["p"] as Vector3).y - p.global_position.y < 0.4:
			low += 1
	t.ok(low == 0, "no bullets skim the floor (%d low of %d)" % [low, m.bullets.b.size()])
	t.hold(0, "right", false)
	t.hold(0, "fire", false)
	await t.wait_phys(2)

	# --- 12-direction aim: every 30°, facing follows the stick's side
	p.give_weapon("pistol")
	var bad: Array = []
	for i in 12:
		var want_deg := i * 30.0
		if i == 9:
			continue   # straight down on the ground is the crouch (checked in the air below)
		var raw_deg := want_deg + (7.0 if i % 2 == 0 else -8.0)   # snapping check
		var BsI = load("res://scripts/bs_input.gd")
		BsI.stick(p.device, Vector2.from_angle(deg_to_rad(raw_deg)) * 0.9)
		var face0: int = p.facing
		await t.wait_phys(3)
		var s0: int = p.shots
		t.press(0, "fire", 2)
		await t.wait_until(func(): return p.shots > s0, 20)
		var v: Vector3 = m.bullets.last_vel
		var got := rad_to_deg(Vector2(v.x, v.y).angle())
		var diff := absf(wrapf(got - want_deg, -180.0, 180.0))
		var ax := cos(deg_to_rad(want_deg))
		var want_face := face0 if absf(ax) < 0.01 else (1 if ax > 0.0 else -1)
		if diff > 1.0 or p.facing != want_face:
			bad.append("%d°: shot %.1f°, facing %d (want %d)" % [int(want_deg), got, p.facing, want_face])
		BsI.stick(p.device, Vector2.ZERO)
		await t.wait_phys(8)
	# straight down: airborne it shoots down; on the ground it crouches and shoots ahead
	var BsJ = load("res://scripts/bs_input.gd")
	t.put(0, p.global_position + Vector3(0, 5.0, 0))
	await t.wait_phys(2)
	BsJ.stick(p.device, Vector2.from_angle(deg_to_rad(-90.0 + 8.0)))
	await t.wait_phys(2)
	var s2: int = p.shots
	t.press(0, "fire", 2)
	await t.wait_until(func(): return p.shots > s2, 20)
	var vd: Vector3 = m.bullets.last_vel
	if absf(wrapf(rad_to_deg(Vector2(vd.x, vd.y).angle()) + 90.0, -180.0, 180.0)) > 1.0:
		bad.append("270° in the air: shot %.1f°" % rad_to_deg(Vector2(vd.x, vd.y).angle()))
	await t.wait_until(func(): return p.on_ground, 120)
	await t.wait_phys(14)
	t.ok(p.crouching, "stick straight down on the ground crouches")
	var s3: int = p.shots
	t.press(0, "fire", 2)
	await t.wait_until(func(): return p.shots > s3, 20)
	t.ok(absf(m.bullets.last_vel.y) < 0.01, "crouch shoots straight ahead")
	BsJ.stick(p.device, Vector2.ZERO)
	await t.wait_phys(8)
	t.ok(bad.is_empty(), "12 aim directions shoot within 1° and face the right way %s" % str(bad))
	p.facing = 1
	await t.wait_phys(2)
	var s1: int = p.shots
	t.press(0, "fire", 2)
	await t.wait_until(func(): return p.shots > s1, 20)
	t.ok(absf(m.bullets.last_vel.y) < 0.01 and m.bullets.last_vel.x > 0.0, "stick centred shoots straight ahead")

	# --- aim up
	t.hold(0, "up", true)
	await t.wait_phys(2)
	t.ok(p.aim.y > 0.9, "holding up aims up")
	t.hold(0, "up", false)

	# --- pickup gives weapon
	var pk = m.spawn_pickup("heavy", p.global_position + Vector3(0, 0.5, 0))
	await t.wait_until(func(): return p.weapon == "heavy", 120)
	t.ok(p.weapon == "heavy" and p.ammo == 200, "H pickup gives the Heavy Slopper with 200")
	var a0: int = p.ammo
	t.hold(0, "fire", true)
	await t.wait_phys(20)
	t.hold(0, "fire", false)
	t.ok(p.ammo < a0, "firing uses ammo")
	await t.wait_phys(2)
	p.ammo = 1
	t.hold(0, "fire", true)
	await t.wait_until(func(): return p.weapon == "pistol", 30)
	t.hold(0, "fire", false)
	await t.wait_phys(2)
	t.ok(p.weapon == "pistol", "empty gun falls back to the pea shooter")
	m.spawn_pickup("goo", p.global_position)
	var b0: int = p.bombs
	await t.wait_until(func(): return p.bombs > b0, 120)
	t.ok(p.bombs > b0, "G pickup gives grenades")

	# --- grenade
	b0 = p.bombs
	var d2 = Kit.dummy(m.mission, p.global_position.x + 5.0, m.mission.ground_y(p.global_position.x + 5.0), {"hp": 6.0, "touch": false})
	p.facing = 1
	t.press(0, "bomb", 2)
	var dw2: WeakRef = weakref(d2)
	await t.wait_until(func(): return dw2.get_ref() == null or not dw2.get_ref().alive, 150)
	t.ok(p.bombs == b0 - 1, "throwing uses a grenade")
	t.ok(not is_instance_valid(d2) or not d2.alive, "goo grenade pops a dummy")

	# --- crate breaks and drops its item
	var c = Kit.crate(m.mission, p.global_position.x + 4.0, m.mission.ground_y(p.global_position.x + 4.0), "laser")
	await t.wait_phys(2)
	p.facing = 1
	t.hold(0, "fire", true)
	var cw: WeakRef = weakref(c)
	await t.wait_until(func(): return cw.get_ref() == null, 180)
	t.hold(0, "fire", false)
	t.ok(not is_instance_valid(c), "crate breaks")
	var got := false
	for n in m.get_tree().get_nodes_in_group("bs_pickup"):
		if n.kind == "laser":
			got = true
	t.ok(got, "crate dropped an L pickup")

	# --- melee bonk when touching
	var d3 = Kit.dummy(m.mission, p.global_position.x + 0.8, p.global_position.y, {"hp": 4.0, "touch": false})
	await t.wait_phys(2)
	p.facing = 1
	var shots0: int = p.shots_fired
	t.press(0, "fire", 2)
	await t.wait_phys(4)
	t.ok(not is_instance_valid(d3) or not d3.alive, "close foe gets bonked")
	t.ok(p.shots_fired == shots0, "bonk replaces the shot")

	# --- camera never scrolls back
	var cx0: float = m.cam.cx
	t.hold(0, "right", true)
	await t.wait_phys(60)
	t.hold(0, "right", false)
	var cx1: float = m.cam.cx
	t.ok(cx1 > cx0, "camera follows forward")
	t.hold(0, "left", true)
	await t.wait_phys(90)
	t.hold(0, "left", false)
	t.ok(m.cam.cx >= cx1 - 0.01, "camera never scrolls back")
	t.ok(p.global_position.x >= m.screen_rect().position.x + 0.3, "left edge holds the player in view")

	# --- mediums
	var mis = m.mission
	t.ok(mis.medium_at(Vector3(140, 0, 0)) == "water", "water zone reports water")
	t.ok(mis.medium_at(Vector3(165, 5, 0)) == "lowgrav", "lowgrav zone reports lowgrav")
	t.ok(mis.medium_at(Vector3(20, 2, 0)) == "air", "elsewhere is air")
	mis.add_medium("water", Rect2(p.global_position.x - 5.0, -20.0, 10.0, 40.0))
	await t.wait_phys(3)
	t.ok(p.medium == "water", "player notices water")
	var vy_min := 0.0
	for i in 40:
		await t.wait_phys(1)
		vy_min = minf(vy_min, p.velocity.y)
	t.ok(vy_min > -4.0, "water sinks slowly (%.1f)" % vy_min)
	mis.media.pop_back()
	mis.add_medium("lowgrav", Rect2(p.global_position.x - 5.0, -20.0, 10.0, 40.0))
	await t.wait_until(func(): return p.on_ground, 120)
	var yl: float = p.global_position.y
	t.hold(0, "jump", true)
	var pk_l := yl
	for i in 90:
		await t.wait_phys(1)
		pk_l = maxf(pk_l, p.global_position.y)
	t.hold(0, "jump", false)
	t.ok(pk_l - yl > peak - y0 + 0.5, "lowgrav jumps higher (%.2f m)" % (pk_l - yl))
	mis.media.pop_back()
	mis.add_medium("space", Rect2(p.global_position.x - 5.0, -20.0, 10.0, 40.0))
	await t.wait_phys(30)
	t.ok(p.medium == "space" and p.velocity.y > -4.5, "space drifts")
	mis.media.pop_back()
	await t.wait_until(func(): return p.on_ground, 200)

	# --- easy death rules
	p.invuln = 0.0
	var hp0: int = p.hp
	p.bs_hit(1.0, p.global_position, "test", null)
	t.ok(p.hp == hp0 - 1 and p.invuln > 0.0, "easy: a hit costs one heart and gives invuln")
	p.invuln = 0.0
	p.hp = 1
	p.bs_hit(1.0, p.global_position, "test", null)
	t.ok(not p.alive, "easy: last heart downs you")
	await t.wait_until(func(): return p.alive, 200)
	t.ok(p.alive and p.hp == p.max_hp, "easy: pops back in with full hearts")
	await t.shot("core_respawn")

	# --- lock arena
	var cam = m.cam
	var lk0: float = cam.cx - 10.0
	cam.lock(lk0, lk0 + 34.0)
	await t.wait_phys(90)
	var lx: float = cam.cx
	t.hold(0, "right", true)
	await t.wait_phys(240)
	t.hold(0, "right", false)
	t.ok(absf(cam.cx - lx) < 0.3 and p.global_position.x <= cam.right_edge(), "locked camera holds the arena while a hero pushes the right edge (drift %.2f m)" % (cam.cx - lx))
	t.ok(cam.right_edge() <= lk0 + 34.0 + 0.6, "locked view never passes the arena's right wall (%.1f vs %.1f)" % [cam.right_edge(), lk0 + 34.0])
	cam.unlock()

	# --- arcade rules
	await t.start(2, "arcade", 0)
	var a = t.player(0)
	var b = t.player(1)
	t.ok(a.max_hp == 1 and a.lives == 3, "arcade: one hit, 3 lives")
	a.invuln = 0.0
	a.bs_hit(1.0, a.global_position, "test", null)
	t.ok(not a.alive and a.lives == 2, "arcade: a hit loses a life")
	await t.wait_until(func(): return a.alive, 200)
	t.ok(a.alive, "arcade: respawns while lives remain")
	var outs := [0]
	var cb := func(): outs[0] += 1
	m.all_out.connect(cb)
	for q in [a, b]:
		q.lives = 1
		q.invuln = 0.0
		q.bs_hit(1.0, q.global_position, "test", null)
	await t.wait_phys(2)
	t.ok(a.out and b.out, "arcade: out of lives")
	t.ok(outs[0] == 1 and m.state == "continue", "arcade: all_out fires once")
	m.all_out.disconnect(cb)
	var s_before: int = a.score
	a.score = 1234
	m.continue_all()
	await t.wait_phys(2)
	t.ok(a.alive and a.lives == 3 and a.score == 0, "continue: lives back, score reset")
	t.ok(m.state == "playing", "continue: playing again")

	# --- 4 players
	await t.start(4, "easy", 0)
	t.ok(m.players.size() == 4, "four players")
	for i in 4:
		t.hold(i, "right", true)
	await t.wait_phys(60)
	for i in 4:
		t.hold(i, "right", false)
	var all_alive := true
	for q in m.players:
		all_alive = all_alive and q.alive
	t.ok(all_alive, "four players run together")
	var r: Rect2 = m.screen_rect()
	var inside := true
	for q in m.players:
		inside = inside and r.grow(0.5).has_point(Vector2(q.global_position.x, q.global_position.y + 0.5))
	t.ok(inside, "everyone is on screen")
	# spread: P1 far ahead, the others behind -> zoom out + push stragglers
	var cxs: float = m.cam.cx
	t.put(0, Vector3(cxs + 13.0, m.mission.ground_y(cxs + 13.0) + 0.5, 0))
	for i in [1, 2, 3]:
		t.put(i, Vector3(cxs - 13.0 + i * 0.3, m.mission.ground_y(cxs - 13.0) + 0.5, 0))
	await t.wait_phys(90)
	print("    rect %s  dist %.1f  xs %s" % [m.screen_rect(), m.cam.dist, [t.player(0).global_position.x, t.player(1).global_position.x]])
	t.ok(m.cam.dist > m.cam.BASE_DIST + 0.5, "camera zooms out as players spread (%.1f)" % m.cam.dist)
	var lmin := 1e9
	for q in m.players:
		lmin = minf(lmin, q.global_position.x)
	t.ok(lmin >= m.screen_rect().position.x + 0.2, "stragglers pushed by the left edge")
	await t.shot("core_four")
	# all shoot at once
	for i in 4:
		t.hold(i, "fire", true)
	await t.wait_phys(30)
	for i in 4:
		t.hold(i, "fire", false)
	t.ok(m.bullets.count() > 4 or m.bullets.hits_total > 0, "four players shoot (%d bullets)" % m.bullets.count())
	await _perf(t)
	await _bot_run(t)
	await _more(t)
	await _playground(t)
	await _batch3(t)
	await _softlocks(t)
	await _occlusion(t)
	await _boss_rules(t)
	await _kit_gallery(t)
	if t.shooting:
		await _tour(t)


## A stand-in PLAYGROUND gizmo for the grab-hook tests.
class TestGizmo extends Node3D:
	var hold_pose := "hang"
	var dropped := 0

	func player_dropped(_p: Node) -> void:
		dropped += 1


## grab/release/launch hook, moving solid floors, slingshot, camera zoom, deaths, squads.
static func _playground(t) -> void:
	var m = t.main
	await t.start(1, "easy", 0)
	var p = t.player(0)
	m.god = true
	m.cam.reset(Vector3(30, 0, 0))
	await t.wait_phys(5)
	# grab: the gizmo owns the position, no own gravity
	var g := TestGizmo.new()
	m.mission.add_child(g)
	t.ok(p.grab(g), "grab() takes the hero")
	t.ok(not p.grab(g), "grab() refuses a hero who is already held")
	var hx: float = m.cam.cx
	for i in 30:
		p.global_position = Vector3(hx, 7.0, 0)
		await t.wait_phys(1)
	t.ok(absf(p.global_position.y - 7.0) < 0.05 and p.state == "hang" and p.held_by == g, "held: no own physics, pose from hold_pose (%s, y %.2f)" % [p.state, p.global_position.y])
	p.release(Vector3(3.0, 8.0, 0))
	await t.wait_phys(3)
	t.ok(p.held_by == null and p.global_position.y > 7.2, "release() gives control back with the given velocity (y %.2f)" % p.global_position.y)
	await t.wait_until(func(): return p.on_ground, 240)
	# forced off: going down tells the gizmo
	t.ok(p.grab(g), "grab again")
	p._down()
	t.ok(g.dropped == 1 and p.held_by == null, "a hero forced off calls gizmo.player_dropped()")
	await t.wait_until(func(): return p.alive and p.on_ground, 400)
	g.queue_free()
	# launch (spring): full height, no jump-cut
	await t.wait_phys(5)
	var y0: float = p.global_position.y
	p.launch(Vector3(0, 20.0, 0))
	var top := y0
	for i in 90:
		await t.wait_phys(1)
		top = maxf(top, p.global_position.y)
	t.ok(top - y0 > 5.0, "launch() keeps the full spring height (%.2f m)" % (top - y0))
	await t.wait_until(func(): return p.on_ground, 240)
	# a solid block moved by Kit.mover carries the hero
	var bx: float = m.cam.cx - 2.0
	var by: float = m.mission.ground_y(bx) + 4.5
	var blk = Kit.block(m.mission, bx, by, 4.0, 0.8, Kit.style("beach"))
	Kit.mover(blk, Vector3(3.0, 0, 0), 3.0)
	await t.wait_phys(2)
	t.put(0, Vector3(bx + 2.0, by + 1.2, 0))
	await t.wait_until(func(): return p.on_ground, 90)
	var rx0: float = p.global_position.x
	var bx0: float = blk.global_position.x
	await t.wait_phys(40)
	var moved: float = p.global_position.x - rx0
	var bmoved: float = blk.global_position.x - bx0
	t.ok(absf(bmoved) > 0.5 and absf(moved - bmoved) < 0.25 and p.riding_platform != null, "a moving solid block carries the hero (%.2f vs %.2f)" % [moved, bmoved])
	blk.queue_free()
	await t.wait_until(func(): return p.on_ground, 240)
	# deaths count
	var td0: int = m.total_deaths
	var pd0: int = p.deaths
	m.god = false
	p.invuln = 0.0
	p._down()
	t.ok(m.total_deaths == td0 + 1 and p.deaths == pd0 + 1, "a down adds to total_deaths and the hero's deaths")
	await t.wait_until(func(): return p.alive, 400)
	# camera zoom: event (keeps mode), zone, y_up
	m.god = true
	m.mission.run_event({"type": "cam", "zoom": 1.5})
	await t.wait_phys(200)
	t.ok(m.cam.mode == "x" and m.cam.dist > m.cam.BASE_DIST * 1.42, "cam zoom event widens the view smoothly (dist %.1f)" % m.cam.dist)
	m.cam.zoom = 1.0
	var zn = Kit.cam_zone(m.mission, Rect2(p.global_position.x - 60.0, -100.0, 120.0, 300.0), 1.3)
	await t.wait_phys(200)
	t.ok(absf(m.cam.dist - m.cam.BASE_DIST * 1.3) < 0.6, "a Kit.cam_zone zooms while the players are inside (dist %.1f)" % m.cam.dist)
	zn.queue_free()
	await t.wait_phys(200)
	t.ok(m.cam.dist < m.cam.BASE_DIST * 1.08, "leaving the zone zooms back in (dist %.1f)" % m.cam.dist)
	m.cam.set_mode("y_up")
	await t.wait_phys(5)
	t.ok(m.cam.zoom_now >= m.cam.AUTO_Y_ZOOM, "y_up rooms zoom out automatically")
	m.cam.set_mode("x")
	# a wave squad entry spawns (squadron or fallback singles)
	var n0: int = m.get_tree().get_nodes_in_group("bs_enemy").size()
	var sx: float = m.cam.right_edge() - 3.0
	m.mission.run_event({"type": "wave", "foes": [{"kind": "dummy", "squad": "vee", "x": sx, "y": m.mission.ground_y(sx) + 3.0, "n": 3}]})
	await t.wait_until(func(): return m.get_tree().get_nodes_in_group("bs_enemy").size() > n0, 120)
	t.ok(m.get_tree().get_nodes_in_group("bs_enemy").size() > n0, "a wave 'squad' entry spawns foes")
	# MODS + HOOKS
	var seen := {}
	var on_hook := func(nm: String, _d: Dictionary): seen[nm] = int(seen.get(nm, 0)) + 1
	m.hook.connect(on_hook)
	var mh0: int = p.max_hp
	m.mods = {"dmg": 2.0, "max_hp": 2, "move_speed": 1.5, "split": 2, "bullet_size": 1.5}
	await t.wait_phys(2)
	t.ok(p.max_hp == mh0 + 2, "max_hp mod raises max hearts (%d)" % p.max_hp)
	t.ok(m.mod("nope", 7) == 7 and float(m.mod("dmg")) == 2.0, "mod(key, default) reads mods")
	p.give_weapon("pistol")
	p.facing = 1
	m.bullets.clear()
	var hx2: float = p.global_position.x
	var dm = Kit.dummy(m.mission, hx2 + 4.0, m.mission.ground_y(hx2 + 4.0), {"hp": 2.0, "touch": false})
	await t.wait_phys(3)
	t.hold(0, "fire", true)
	await t.wait_until(func(): return m.bullets.count() > 0, 20)
	t.hold(0, "fire", false)
	var bd: Dictionary = m.bullets.b[0] if m.bullets.count() > 0 else {}
	t.ok(not bd.is_empty() and absf(float(bd["dmg"]) - 2.0) < 0.01 and float(bd["r"]) > 0.19 * 1.4, "dmg + bullet_size mods change hero bullets")
	await t.wait_until(func(): return not is_instance_valid(dm) or not dm.alive, 90)
	await t.wait_phys(2)
	t.ok(int(seen.get("shot", 0)) > 0 and int(seen.get("bullet_hit", 0)) > 0 and int(seen.get("kill", 0)) > 0, "hooks: shot, bullet_hit, kill (%s)" % str(seen.keys()))
	t.ok(m.bullets.count() >= 1 or int(seen.get("bullet_hit", 0)) > 1, "split mod sends mini shots out of the hit")
	var x0r: float = p.global_position.x
	t.hold(0, "right", true)
	await t.wait_phys(30)
	t.hold(0, "right", false)
	t.ok(p.global_position.x - x0r > 4.0, "move_speed mod runs faster (%.2f m in 0.5 s)" % (p.global_position.x - x0r))
	await t.wait_until(func(): return p.on_ground, 60)
	var land0: int = int(seen.get("land", 0))
	t.hold(0, "jump", true)
	await t.wait_until(func(): return not p.on_ground, 30)
	t.hold(0, "jump", false)
	await t.wait_until(func(): return p.on_ground and int(seen.get("land", 0)) > land0, 120)
	t.ok(int(seen.get("jump", 0)) > 0 and int(seen.get("land", 0)) > 0, "hooks: jump, land")
	m.mods = {"revive": 1}
	m.revives_used = 0
	p.invuln = 0.0
	var dth: int = p.deaths
	p._down()
	t.ok(p.alive and p.deaths == dth and int(seen.get("revive", 0)) == 1, "revive mod saves a hero once")
	p._down()
	t.ok(not p.alive and int(seen.get("down", 0)) > 0, "the second down is real (hook down)")
	await t.wait_until(func(): return p.alive, 400)
	m.reset_mods()
	await t.wait_phys(2)
	t.ok(p.max_hp == mh0, "reset_mods() puts max_hp back")
	m.hook.disconnect(on_hook)
	# slingshot: two heroes, one pinned at the back edge
	await t.start(2, "easy", 0)
	m.god = true
	var a = t.player(0)
	var b = t.player(1)
	m.cam.reset(Vector3(80, 3, 0))
	await t.wait_until(func(): return a._sling_t <= 0.0 and b._sling_t <= 0.0 and a.on_ground and b.on_ground, 200)
	await t.wait_phys(3)
	var lx: float = m.cam.left_edge()
	t.put(1, Vector3(lx + 10.0, 7.0, 0))
	t.put(0, Vector3(lx + 0.6, 7.0, 0))
	await t.wait_until(func(): return a.on_ground and b.on_ground and a.is_on_floor(), 200)
	await t.wait_phys(5)
	var hp0: int = a.hp
	t.hold(0, "left", true)
	var sl0: int = a.slings
	var slung: bool = await t.wait_until(func(): return a.slings > sl0, 90)
	t.hold(0, "left", false)
	t.ok(slung, "a hero pinned at the back edge gets slingshotted (x %.1f, edge %.1f, lead %.1f)" % [a.global_position.x, m.cam.left_edge(), b.global_position.x])
	for i in 120:
		if a._sling_t <= 0.0 and a.on_ground and i > 2:
			break
		await t.wait_phys(1)
	t.ok(absf(a.global_position.x - b.global_position.x) < 4.5 and a.hp == hp0 and a.alive, "the slingshot lands near the leader, no damage (dx %.1f)" % (a.global_position.x - b.global_position.x))
	# far behind: slung too
	t.put(0, Vector3(m.cam.left_edge() - 4.0, 3.0, 0))
	await t.wait_phys(2)
	t.ok(a.state == "sling" or a.slings >= 2, "a far straggler is slingshotted")
	await t.wait_until(func(): return a._sling_t <= 0.0 and a.on_ground, 240)
	# mission stats carry the deaths
	m.mission_clear()
	t.ok(m.stats.has("total_deaths") and m.stats.has("player_deaths") and m.stats.has("deaths"), "mission_cleared stats include deaths")
	m.god = false


## start_run_script, camera focus, wall-jump.
static func _batch3(t) -> void:
	var m = t.main
	# start a run on a custom mission script
	var BsI = load("res://scripts/bs_input.gd")
	BsI.clear_fake()
	var party := [{"slot": 0, "device": 100, "hero": "", "color": m.SLOT_COLORS[0]}]
	var ms = m.start_run_script(party, "easy", "res://scripts/bs_sandbox.gd")
	await t.wait_until(func(): return m.state == "playing", 1200)
	t.ok(ms != null and m.mission == ms and m.custom_script == "res://scripts/bs_sandbox.gd" and m.state == "playing", "start_run_script runs a custom mission script")
	m.hitstop_enabled = false
	if ResourceLoader.exists("res://scripts/bs_play_course.gd"):
		var ms2 = m.start_run_script(party, "easy", "res://scripts/bs_play_course.gd")
		await t.wait_until(func(): return m.state == "playing", 1200)
		t.ok(m.mission == ms2 and (ms2.get_script() as Script).resource_path.ends_with("bs_play_course.gd") and m.players.size() == 1, "start_run_script loads PLAYGROUND's course")
		m.hitstop_enabled = false
	# camera focus
	await t.start(1, "easy", 0)
	var p = t.player(0)
	m.god = true
	m.cam.reset(Vector3(30, 0, 0))
	t.put(0, Vector3(30.0, 1.0, 0))
	await t.wait_phys(60)
	var fr := Rect2(28.0, -1.0, 30.0, 16.0)
	var fid: int = m.cam.add_focus(fr, 1.0)
	await t.wait_phys(240)
	var sr: Rect2 = m.cam.screen_rect()
	t.ok(m.cam.focus_active == fid and m.cam.zoom_now > 1.2 and sr.end.x >= fr.end.x - 1.5 and sr.position.y <= fr.position.y + 1.5 and sr.end.y >= fr.end.y - 1.5, "cam.add_focus frames the room (view %s)" % str(sr))
	m.cam.remove_focus(fid)
	await t.wait_phys(240)
	t.ok(m.cam.focus_active == -1 and m.cam.dist < m.cam.BASE_DIST * 1.1, "remove_focus zooms back (dist %.1f)" % m.cam.dist)
	var far_id: int = m.cam.add_focus(Rect2(400.0, 0.0, 20.0, 10.0), 1.0)
	await t.wait_phys(10)
	t.ok(m.cam.focus_active == -1, "a focus far from every hero does nothing")
	m.cam.remove_focus(far_id)
	# wall-jump shaft (and an ordinary wall that doesn't slide)
	m.cam.reset(Vector3(80, 3, 0))
	await t.wait_phys(5)
	var st := Kit.style("beach")
	var wl = Kit.shaft_wall(m.mission, 77.0, 3.0, 1.0, 14.0, st)
	var wr = Kit.shaft_wall(m.mission, 83.0, 3.0, 1.0, 14.0, st)
	await t.wait_phys(2)
	t.put(0, Vector3(82.4, 12.0, 0))
	t.hold(0, "right", true)
	var slid: bool = await t.wait_until(func(): return p.wall_sliding, 60)
	await t.wait_phys(20)
	t.ok(slid and p.wall_sliding and p.velocity.y >= -3.4 and p.state == "wallslide", "pressing into a shaft wall slides slowly, pose wallslide (vy %.1f, %s)" % [p.velocity.y, p.state])
	t.ok(p.facing == -1 and p.aim.x <= 0.0, "a sliding hero faces and aims away from the wall")
	var wy0: float = p.global_position.y
	t.hold(0, "jump", true)
	await t.wait_phys(8)
	t.ok(p.walljumps == 1 and p.velocity.x < 0.0 and p.global_position.y > wy0 + 0.5, "✕ kicks up and away from the wall")
	t.ok(p.state == "walljump", "the kick poses walljump (%s)" % p.state)
	t.hold(0, "right", false)
	t.hold(0, "left", true)
	await t.wait_until(func(): return p.wall_sliding, 60)
	t.hold(0, "jump", false)
	await t.wait_phys(2)
	t.hold(0, "jump", true)
	await t.wait_phys(8)
	t.hold(0, "jump", false)
	t.hold(0, "left", false)
	t.ok(p.walljumps >= 2, "and back off the other wall (%d kicks)" % p.walljumps)
	await t.wait_until(func(): return p.on_ground, 300)
	wl.queue_free()
	wr.queue_free()
	var nw = Kit.wall(m.mission, 83.0, 3.0, 1.0, 14.0, st)
	await t.wait_phys(2)
	t.put(0, Vector3(82.4, 12.0, 0))
	t.hold(0, "right", true)
	await t.wait_phys(35)
	t.ok(not p.wall_sliding and p.velocity.y < -6.0, "an ordinary wall doesn't slide (vy %.1f)" % p.velocity.y)
	t.hold(0, "right", false)
	nw.queue_free()
	m.god = false
	# last_mission ends the run (META sets 7 for the true finale)
	var fin := [false]
	var on_fin := func(): fin[0] = true
	m.run_finished.connect(on_fin)
	t.ok(m.last_mission == m.MISSION_COUNT, "last_mission defaults to 6")
	m.last_mission = 1
	m.mission_idx = 1
	m.next_mission()
	t.ok(fin[0] and m.state == "done", "clearing mission == last_mission finishes the run")
	m.run_finished.disconnect(on_fin)
	m.last_mission = m.MISSION_COUNT
	await t.start(1, "easy", 0)


## Softlock guards: respawns under roofs, y_up falls, falling out of the level, hero_scale box.
static func _softlocks(t) -> void:
	var m = t.main
	await t.start(2, "arcade", 0)
	m.god = true
	var a = t.player(0)
	var b = t.player(1)
	m.cam.reset(Vector3(36, 0, 0))
	await t.wait_until(func(): return a._sling_t <= 0.0 and b._sling_t <= 0.0 and a.on_ground and b.on_ground, 240)
	# a corridor: a thick roof over the floor (like M4)
	var st := Kit.style("station")
	var roof = Kit.block(m.mission, 22.0, 6.0, 30.0, 3.0, st)
	await t.wait_phys(2)
	t.put(0, Vector3(38.0, 0.5, 0))
	t.put(1, Vector3(34.0, 0.5, 0))
	await t.wait_until(func(): return a.on_ground and b.on_ground, 120)
	await t.wait_phys(10)
	b.respawn_drop()
	await t.wait_phys(2)
	t.ok(b.state == "revive", "respawn_drop poses revive (%s)" % b.state)
	var ok_all := true
	for i in 4:
		b.respawn_drop()
		await t.wait_until(func(): return b.on_ground, 120)
		if b.global_position.y > 3.0 or not b.on_ground:
			ok_all = false
	t.ok(ok_all, "respawns land on the squad's floor, not the corridor roof (y %.1f)" % b.global_position.y)
	# solo-ish: the lead is gone, our own last safe spot is used
	a.process_mode = Node.PROCESS_MODE_DISABLED
	a.alive = false
	b.respawn_drop()
	await t.wait_until(func(): return b.on_ground, 120)
	t.ok(b.global_position.y < 3.0, "with no lead, a respawn uses the last safe ground (y %.1f)" % b.global_position.y)
	a.alive = true
	a.process_mode = Node.PROCESS_MODE_INHERIT
	roof.queue_free()
	await t.wait_phys(2)
	# falling at full speed for too long = out of the level -> whooped back to safe ground
	t.put(1, Vector3(36.0, 2.0, 0))
	b.velocity = Vector3(0, -24.0, 0)
	b._track_safe(false, 1.6)
	await t.wait_until(func(): return b.on_ground, 160)
	t.ok(b.on_ground and b.global_position.y < 3.0 and b.global_position.y > -1.0, "a hero falling out of the level is whooped back to safe ground")
	# y_up: falling off the bottom never makes the camera climb (the old endless sky climb)
	await t.start(1, "arcade", 0)
	m.god = true
	var p = t.player(0)
	m.cam.reset(Vector3(30, 0, 0))
	await t.wait_until(func(): return p.on_ground, 200)
	m.cam.set_mode("y_up")
	await t.wait_phys(30)
	var cy0: float = m.cam.cy
	var lives0: int = p.lives
	for i in 5:
		p.invuln = 3.0
		t.put(0, Vector3(p.global_position.x, m.cam.bottom_edge() - 4.0, 0))
		await t.wait_phys(3)
		await t.wait_until(func(): return p.on_ground, 200)
	t.ok(m.cam.cy < cy0 + 1.5 and p.on_ground and p.lives == lives0, "y_up: falling off the bottom lands back on ground, camera doesn't climb (cy %.1f -> %.1f)" % [cy0, m.cam.cy])
	# the camera never climbs past ceil_y
	m.cam.ceil_y = cy0 + 1.0
	var hp_pl = Kit.platform(m.mission, p.global_position.x - 2.0, cy0 + 8.0, 4.0, Kit.style("beach"))
	t.put(0, Vector3(p.global_position.x, cy0 + 9.0, 0))
	await t.wait_until(func(): return p.plat == hp_pl, 120)
	await t.wait_phys(120)
	t.ok(m.cam.cy <= cy0 + 1.01, "y_up never climbs past ceil_y (%.1f)" % m.cam.cy)
	m.cam.ceil_y = 1.0e9
	m.cam.set_mode("x")
	hp_pl.queue_free()
	# occluder fade: a foreground prop in front of the hero fades, then comes back
	m.cam.set_mode("x")
	await t.wait_phys(30)
	await t.wait_until(func(): return p.on_ground and p.alive, 300)
	await t.wait_phys(20)
	var fpx: float = p.global_position.x
	var cpos: Vector3 = m.cam.global_position
	var fx: float = fpx + (cpos.x - fpx) * (1.6 / cpos.z)   # on the camera->hero line at z 1.6
	var fprop = Kit.prop(m.mission, "column", fx, p.global_position.y - 0.2, 1.6, 1.0)
	await t.wait_phys(45)
	var fade_max := 0.0
	for g in fprop.find_children("*", "GeometryInstance3D", true, false):
		fade_max = maxf(fade_max, (g as GeometryInstance3D).transparency)
	t.ok(fade_max > 0.5 and m.cam.faded_count > 0, "a Kit.prop between camera and hero fades (%.2f)" % fade_max)
	fprop.position.x += 30.0
	await t.wait_phys(60)
	fade_max = 0.0
	for g in fprop.find_children("*", "GeometryInstance3D", true, false):
		fade_max = maxf(fade_max, (g as GeometryInstance3D).transparency)
	t.ok(fade_max < 0.05, "and fades back in once it's clear (%.2f)" % fade_max)
	fprop.queue_free()
	# hero_scale shrinks the real hit box
	var box0: Rect2 = p.bs_box()
	m.mods = {"hero_scale": 0.5}
	await t.wait_phys(2)
	var box1: Rect2 = p.bs_box()
	t.ok(absf(box1.size.y - box0.size.y * 0.5) < 0.05 and absf(box1.size.x - box0.size.x * 0.5) < 0.05, "hero_scale mod scales the hit box")
	m.reset_mods()
	await t.wait_phys(2)
	m.god = false


## Occlusion scan: no mesh may sit between the camera and a hero on the main path.
## Backdrops must never occlude (test). Other occluders are printed as "OCCLUDER ..." lines
## (owner hints) for the Status report. Missions 0 (sandbox) and 1..7 that exist.
static func _occlusion(t) -> void:
	var m = t.main
	var LAYER := 1 << 19
	for idx in [0, 1, 2, 3, 4, 5, 6, 7]:
		if idx > 0 and not ResourceLoader.exists("res://scripts/bs_m%d.gd" % idx):
			continue
		await t.start(1, "easy", idx)
		var ms = m.mission
		var p = t.player(0)
		p.process_mode = Node.PROCESS_MODE_DISABLED
		m.god = true
		await t.wait_phys(2)
		var bodies: Array = []
		var owner_of := {}
		for n in ms.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var skip := false
			var a: Node = mi
			while a != null and a != ms:
				for g in ["bs_hittable", "bs_enemy", "bs_vehicle", "bs_boss", "bs_pickup", "bs_cam_fade"]:
					if a.is_in_group(g):
						skip = true
				var nm := String(a.name).to_lower()
				if nm.contains("water") or nm.contains("goo_surface") or nm.contains("bubble"):
					skip = true
				a = a.get_parent()
			var mat = mi.material_override
			if mat == null and mi.mesh.get_surface_count() > 0:
				mat = mi.get_active_material(0)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				skip = true   # see-through on purpose (cutaway walls, glass)
			if skip:
				continue
			var gb: AABB = mi.global_transform * mi.get_aabb()
			if gb.end.z < 0.3:
				continue   # entirely behind the heroes: can't hide them
			var sh := mi.mesh.create_trimesh_shape()
			if sh == null:
				continue
			var sb := StaticBody3D.new()
			sb.collision_layer = LAYER
			sb.collision_mask = 0
			var cs := CollisionShape3D.new()
			cs.shape = sh
			sb.add_child(cs)
			ms.add_child(sb)
			sb.global_transform = mi.global_transform
			bodies.append(sb)
			owner_of[sb.get_instance_id()] = str(ms.get_path_to(mi))
		await t.wait_phys(2)
		var space: PhysicsDirectSpaceState3D = ms.get_world_3d().direct_space_state
		var hits := {}
		var backdrop_hits := 0
		var samples := 0
		var sp: Vector3 = ms.spawn
		var prev_y: float = sp.y
		var x: float = sp.x
		var x_end: float = float(ms.length)
		var pitch := deg_to_rad(-5.0)
		while x < x_end:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, prev_y + 4.0, 0), Vector3(x, prev_y - 14.0, 0), 1)
			var h := space.intersect_ray(q)
			if not h.is_empty() and (h["normal"] as Vector3).y > 0.5:
				var y: float = (h["position"] as Vector3).y
				prev_y = y
				samples += 1
				var cam := Vector3(x + 2.5, y + 3.7 - sin(pitch) * 20.5, cos(pitch) * 20.5)
				for hy in [0.5, 1.4]:
					var tgt := Vector3(x, y + hy, 0)
					var q2 := PhysicsRayQueryParameters3D.create(cam, tgt + (cam - tgt).normalized() * 0.4, LAYER)
					q2.hit_back_faces = true
					var h2 := space.intersect_ray(q2)
					if not h2.is_empty():
						var who := String(owner_of.get((h2["collider"] as Object).get_instance_id(), "?"))
						if who.contains("Backdrop"):
							backdrop_hits += 1
						if not hits.has(who):
							hits[who] = [0, x, x]
						var e: Array = hits[who]
						e[0] = int(e[0]) + 1
						e[2] = x
						break
			x += 6.0
		for who in hits.keys():
			var e2: Array = hits[who]
			print("OCCLUDER M%d: %s hides heroes at %d spot(s), x %.0f..%.0f" % [idx, who, int(e2[0]), float(e2[1]), float(e2[2])])
		t.ok(samples > 5 and backdrop_hits == 0, "M%d: no backdrop mesh covers a hero on the main path (%d spots, %d other occluders)" % [idx, samples, hits.size()])
		for b in bodies:
			b.queue_free()
		m.god = false
		p.process_mode = Node.PROCESS_MODE_INHERIT


## Screenshot tour of the sandbox (only with --bsshot).
static func _tour(t) -> void:
	var m = t.main
	await t.start(2, "easy", 0)
	m.god = true
	var p = t.player(0)
	await t.wait_phys(200)   # let SHELL's mission card clear
	await t.shot("core_tour_a_start")
	p.give_weapon("heavy")
	t.hold(0, "right", true)
	t.hold(0, "fire", true)
	t.hold(1, "right", true)
	t.hold(1, "fire", true)
	await t.wait_phys(70)
	await t.shot("core_tour_b_run_gun")
	t.hold(0, "fire", false)
	t.hold(1, "fire", false)
	t.press(0, "bomb", 2)
	t.press(1, "jump", 4)
	await t.wait_phys(40)
	await t.shot("core_tour_c_grenade")
	t.hold(0, "right", false)
	t.hold(1, "right", false)
	for xw in [[66.0, "d_slope"], [96.0, "e_arena"], [136.0, "f_water"], [166.0, "g_lowgrav"], [214.0, "h_boss"]]:
		var x: float = xw[0]
		m.cam.unlock()
		m.cam.reset(Vector3(x, m.mission.ground_y(x), 0))
		t.put(0, Vector3(x - 3.0, m.mission.ground_y(x - 3.0) + 1.0, 0))
		t.put(1, Vector3(x - 5.0, m.mission.ground_y(x - 5.0) + 1.0, 0))
		p.give_weapon(["spread", "laser", "flame", "rocket", "heavy"][int(x) % 5])
		await t.wait_phys(40)
		t.hold(0, "fire", true)
		t.hold(1, "up", true)
		t.hold(1, "fire", true)
		await t.wait_phys(12)
		await t.shot("core_tour_" + String(xw[1]))
		t.hold(0, "fire", false)
		t.hold(1, "fire", false)
		t.hold(1, "up", false)
	# enemy shots against the bright sky
	m.cam.reset(Vector3(30, 0, 0))
	t.put(0, Vector3(24.0, 0.5, 0))
	t.put(1, Vector3(22.0, 0.5, 0))
	for xx in [32.0, 36.0, 40.0]:
		Kit.dummy(m.mission, xx, 0.0, {"shoot": 0.35, "hop": false, "hp": 99.0})
	await t.wait_phys(50)
	for k2 in ["enemy_big", "enemy_laser"]:
		m.fire(Vector3(38, 6, 0), Vector3(-1, -0.3, 0), k2, 1, null)
	await t.wait_phys(8)
	await t.shot("core_tour_j_enemy_shots")
	m.explode(p.global_position + Vector3(4, 1, 0), 3.0, 0.0, 1, "l")
	await t.wait_phys(6)
	await t.shot("core_tour_i_boom")
	m.god = false


## Slopes, pits, camera modes, hitstop, pop-forward.
static func _more(t) -> void:
	var m = t.main
	await t.start(1, "easy", 0)
	var p = t.player(0)
	# slope: walk up the ramp from x 58 to the upper ground (y 3)
	m.cam.reset(Vector3(60, 0, 0))
	t.put(0, Vector3(57.0, 0.3, 0))
	await t.wait_until(func(): return p.on_ground, 60)
	t.hold(0, "right", true)
	await t.wait_until(func(): return p.global_position.x > 74.0, 240)
	t.hold(0, "right", false)
	t.ok(p.global_position.x > 74.0 and p.global_position.y > 2.6, "walks up the slope (%.1f, %.1f)" % [p.global_position.x, p.global_position.y])
	# and back down without bouncing into the air
	m.cam.unlock()
	var air := 0
	t.hold(0, "left", true)
	for i in 60:
		await t.wait_phys(1)
		if not p.on_ground:
			air += 1
	t.hold(0, "left", false)
	t.ok(air < 6, "runs down the slope glued to it (%d airborne frames)" % air)
	# pit: fall in -> lose a heart, drop back in
	m.cam.reset(Vector3(102, 3, 0))
	await t.wait_phys(2)
	p.invuln = 0.0
	var hp0: int = p.hp
	t.put(0, Vector3(102.0, 2.0, 0))
	await t.wait_until(func(): return p.hp < hp0, 240)
	t.ok(p.hp == hp0 - 1 and p.alive, "easy: falling in a pit costs a heart")
	await t.wait_until(func(): return p.on_ground, 240)
	t.ok(p.on_ground and p.global_position.y > -1.0, "drops back in on solid ground")
	# auto_x scroll pushes a player who stands still
	m.cam.reset(Vector3(20, 0, 0))
	t.put(0, Vector3(12.0, 0.5, 0))
	await t.wait_phys(5)
	m.cam.set_mode("auto_x", 6.0)
	var cx0: float = m.cam.cx
	await t.wait_phys(120)
	t.ok(m.cam.cx > cx0 + 10.0, "auto_x scrolls on its own (%.1f m)" % (m.cam.cx - cx0))
	t.ok(p.global_position.x >= m.cam.left_edge() + 0.3, "auto_x pushes the player along")
	m.cam.set_mode("x")
	# y_up never scrolls down (and a y-triggered event fires on the climb)
	m.cam.set_mode("y_up")
	var yfired := [false]
	m.mission.yev.append({"type": "call", "trigger_y": m.cam.top_edge() + 3.0, "fn": func(): yfired[0] = true})
	var ypl = Kit.platform(m.mission, p.global_position.x - 2.0, 11.0, 4.0, Kit.style("beach"))
	t.put(0, Vector3(p.global_position.x, 12.0, 0))
	await t.wait_phys(90)
	var cy1: float = m.cam.cy
	t.ok(cy1 > 8.0, "y_up climbs with the player (%.1f)" % cy1)
	t.ok(yfired[0], "a trigger_y event fires when the camera's top edge climbs past it")
	await t.wait_until(func(): return p.on_ground, 200)
	await t.wait_phys(30)
	t.ok(m.cam.cy >= cy1 - 0.01, "y_up never scrolls back down")
	m.cam.set_mode("x")
	ypl.queue_free()
	await t.wait_phys(60)
	# moving platform carries a rider
	var mpx: float = m.cam.cx - 4.0
	var mp = Kit.platform(m.mission, mpx, m.mission.ground_y(mpx) + 1.5, 3.0, Kit.style("beach"))
	Kit.mover(mp, Vector3(4.0, 0, 0), 3.0)
	await t.wait_phys(2)
	t.put(0, Vector3(mpx + 1.5, mp.plat_top().z + 0.4, 0))
	await t.wait_until(func(): return p.plat == mp, 60)
	var rx0: float = p.global_position.x
	var px0: float = mp.global_position.x
	await t.wait_phys(40)
	t.ok(p.plat == mp and absf((p.global_position.x - rx0) - (mp.global_position.x - px0)) < 0.2, "rides a moving platform (moved %.2f, platform %.2f, on %s)" % [p.global_position.x - rx0, mp.global_position.x - px0, p.plat == mp])
	mp.queue_free()
	await t.wait_phys(2)
	# a player stuck far behind the left edge pops forward
	t.put(0, Vector3(m.cam.left_edge() - 5.0, 1.0, 0))
	await t.wait_phys(3)
	t.ok(p.global_position.x > m.cam.left_edge(), "a far straggler pops forward")
	# hitstop slows time and recovers
	m.hitstop_enabled = true
	m.hitstop(0.05)
	t.ok(Engine.time_scale < 0.5, "hitstop slows time")
	await t.wait_until(func(): return Engine.time_scale == 1.0, 600)
	t.ok(Engine.time_scale == 1.0, "hitstop recovers")
	m.hitstop_enabled = false
	# crouch (stick down): smaller box, no walking
	await t.wait_until(func(): return p.on_ground, 200)
	t.hold(0, "down", true)
	var xc: float = p.global_position.x
	await t.wait_phys(20)
	t.ok(p.crouching and (p.bs_box() as Rect2).size.y < 1.2, "crouch shrinks the hit box")
	t.ok(absf(p.global_position.x - xc) < 0.5, "crouch plants your feet")
	t.hold(0, "down", false)
	# up-right aims diagonally and walks right
	t.hold(0, "right", true)
	t.hold(0, "up", true)
	xc = p.global_position.x
	await t.wait_phys(10)
	t.ok(p.aim.x > 0.4 and p.aim.y > 0.4 and p.global_position.x > xc + 0.3, "up-right aims up-diagonal while walking right")
	for k in ["right", "up"]:
		t.hold(0, k, false)
	# every weapon fires something
	for w in ["heavy", "flame", "laser", "rocket", "spread"]:
		p.give_weapon(w)
		m.bullets.clear()
		var s0: int = p.shots
		t.hold(0, "fire", true)
		await t.wait_until(func(): return p.shots > s0, 30)
		var nb: int = m.bullets.count()
		t.hold(0, "fire", false)
		t.ok(p.shots > s0 and p.weapon == w, "%s fires (%d bullets)" % [w, nb])
		await t.wait_phys(30)
	# lock event from the mission data holds until the wave is cleared
	await t.start(1, "easy", 0)
	p = t.player(0)
	m.god = true
	m.cam.reset(Vector3(85, 3, 0))
	t.put(0, Vector3(86.0, 4.0, 0))
	await t.wait_until(func(): return m.cam.locked, 300)
	t.ok(m.cam.locked, "the sandbox lock arena engages")
	await t.wait_phys(60)
	for e in m.get_tree().get_nodes_in_group("bs_enemy"):
		if e.get("alive"):
			e.bs_hit(999.0, e.global_position, "test", p)
	await t.wait_until(func(): return m.mission.pending_spawns() == 0, 300)
	await t.wait_phys(2)
	for e in m.get_tree().get_nodes_in_group("bs_enemy"):
		if e.get("alive"):
			e.bs_hit(999.0, e.global_position, "test", p)
	await t.wait_until(func(): return not m.cam.locked, 300)
	t.ok(not m.cam.locked, "clearing the wave unlocks the arena")
	m.god = false


## Builds a strip of every biome style + every prop with the kit (a gallery for LEVELS).
static func _kit_gallery(t) -> void:
	var m = t.main
	await t.start(1, "easy", 0)
	var mis = m.mission
	if t.shooting:
		await t.wait_phys(200)   # SHELL's mission card
	var x := 400.0
	for b in ["beach", "city", "trench", "launch", "station", "moon", "core"]:
		var st: Dictionary = Kit.style(b)
		t.ok(st.has("ground") and st.has("sky_top") and st.has("backdrop"), "style %s has its keys" % b)
		var holder := Node3D.new()
		mis.add_child(holder)
		holder.set("name", "Gallery_" + b)
		Kit.ground(holder, x, x + 34.0, 0.0, st)
		Kit.slope(holder, x + 20.0, 0.0, x + 26.0, 2.0, st)
		Kit.block(holder, x + 26.0, 0.0, 8.0, 2.0, st)
		Kit.platform(holder, x + 6.0, 3.2, 5.0, st)
		Kit.wall(holder, x + 13.0, 0.0, 1.2, 2.4, st)
		Kit.crate(holder, x + 16.0, 0.0, "spread")
		Kit.barrel(holder, x + 18.0, 0.0)
		Kit.water(holder, x + 1.0, x + 5.0, 1.2, 0.0, st)
		Kit.backdrop(holder, st, x - 10.0, x + 44.0)
		var kinds := ["palm", "rock", "barrel", "pipe", "lamp", "girder", "coral", "antenna", "sign_post", "column", "bubble_jar", "cone", "tank", "crater", "flag"]
		var i := 0
		for k in kinds:
			Kit.prop(holder, k, x + 1.0 + i * 2.2, 0.0, -2.8, 0.6)
			i += 1
		Kit.label(holder, b.to_upper(), x + 10.0, 6.5, -2.0, st["accent"])
		if t.shooting:
			m.apply_env(st)
			m.cam.unlock()
			m.cam.reset(Vector3(x + 15.0, 0, 0))
			t.put(0, Vector3(x + 9.0, 4.0, 0))
			await t.wait_phys(20)
			await t.shot("core_kit_" + b)
		x += 300.0
	t.ok(true, "every kit piece and prop builds in every biome")
	Kit.finish(mis)
	t.ok(true, "Kit.finish bakes without errors")


## Stress: 4 players on the Heavy Slopper, 36 shooting dummies, a bullet storm.
static func _perf(t) -> void:
	var m = t.main
	await t.start(4, "easy", 0)
	m.god = true
	for i in 4:
		t.player(i).give_weapon("heavy")
		t.hold(i, "fire", true)
		t.hold(i, "up" if i % 2 == 1 else "right", true)
	var r: Rect2 = m.screen_rect()
	for i in 36:
		Kit.dummy(m.mission, r.position.x + 6.0 + (i % 12) * 2.0, 1.0 + float(i / 12) * 3.0, {"hp": 9999.0, "shoot": 0.4, "touch": false})
	await t.wait_phys(30)
	var mx := 0
	var w0 := Time.get_ticks_usec()
	# the frame's own work (first _physics_process .. last _process: scripts + physics), not the
	# idle wait: without --fixed-fps the harness runs in real time and the wall clock sits at 16.7 ms
	var probe := FrameProbe.new()
	m.add_child(probe)
	for i in 120:
		await t.wait_phys(1)
		mx = maxi(mx, m.bullets.count())
	var wall := (Time.get_ticks_usec() - w0) / 120000.0
	var ms: float = probe.avg_ms()
	probe.queue_free()
	print("    perf: %.2f ms of work per frame (wall %.2f ms; headless, everything), %d bullets max" % [ms, wall, mx])
	if DisplayServer.get_name() == "headless":   # windowed runs are vsync-capped
		t.ok(ms < 14.0, "stress: a frame stays cheap (%.2f ms, %d bullets)" % [ms, mx])
	for i in 4:
		t.hold(i, "fire", false)
		t.hold(i, "up", false)
		t.hold(i, "right", false)
	m.god = false


## A god-mode bot runs the whole sandbox: events, lock arena, boss stand-in, end.
static func _bot_run(t) -> void:
	var m = t.main
	await t.start(1, "easy", 0)
	m.god = true
	var p = t.player(0)
	var cleared := [false]
	var cb := func(_i, _s): cleared[0] = true
	m.mission_cleared.connect(cb)
	t.hold(0, "right", true)
	t.hold(0, "fire", true)
	var locked_t := 0
	var f := 0
	while f < 60 * 120 and m.state == "playing":
		await t.wait_phys(1)
		f += 1
		if f % 40 == 0:
			t.press(0, "jump", 14)
		if m.cam.locked:
			locked_t += 1
			if locked_t > 60 * 8:   # help a pea-shooter out of long fights
				for e in m.get_tree().get_nodes_in_group("bs_enemy"):
					if e.get("alive"):
						e.bs_hit(5.0, e.global_position, "test", p)
		else:
			locked_t = 0
	t.hold(0, "right", false)
	t.hold(0, "fire", false)
	print("    bot: %d frames, x %.1f, state %s" % [f, p.global_position.x, m.state])
	t.ok(m.state == "clear" and cleared[0], "bot clears the whole sandbox (%.0f s)" % (f / 60.0))
	t.ok(m.mission.ev_i == m.mission.events.size(), "every sandbox event ran")
	m.mission_cleared.disconnect(cb)
	m.god = false


## Start mission idx with np heroes and wake its boss in its arena (skips the level).
static func _boss_go(t, idx: int, np: int, diff: String) -> Node:
	var main = t.main
	await t.start(np, diff, idx)
	var m = main.mission
	if m == null:
		return null
	var bi := -1
	for i in m.events.size():
		if str((m.events[i] as Dictionary).get("type")) == "boss":
			bi = i
	if bi < 0:
		return null
	var e: Dictionary = m.events[bi]
	var ar: Rect2 = e.get("arena", Rect2(float(e.get("x", 0.0)) - 30.0, 0.0, 30.0, 17.0))
	m.ev_i = bi + 1
	m._lock = {}
	m._sched.clear()
	for en in main.get_tree().get_nodes_in_group("bs_enemy"):
		(en as Node).queue_free()
	for k in main.players.size():
		var q = main.players[k]
		q.global_position = Vector3(ar.position.x + 4.0 + k * 2.0, ar.position.y + 6.0, 0)
		q.velocity = Vector3.ZERO
	main.cam.reset(main.players[0].global_position)
	m.run_event(e)
	await t.wait_phys(2)
	return m.boss


## BOTS bugs: boss death booms downed heroes; boss body contact must be a harmless bump.
static func _boss_rules(t) -> void:
	var main = t.main
	# (1) dmg <= 0 hurts no one, and the death pops are cosmetic
	await t.start(1, "arcade", 0)
	var p0 = t.player(0)
	await t.wait_phys(10)
	p0.invuln = 0.0
	p0.bs_hit(0.0, p0.global_position + Vector3(1, 0, 0), "boom", null)
	t.ok(p0.alive and p0.deaths == 0, "ARCADE: bs_hit with 0 damage doesn't down a hero")
	main.explode(p0.global_position + Vector3(0, 1, 0), 3.0, 0.0, 1, "l")
	t.ok(p0.alive and p0.deaths == 0, "a 0-damage explosion is cosmetic")
	var b = await _boss_go(t, 1, 4, "arcade")
	t.ok(b != null, "M1 boss wakes for the hug test")
	if b != null:
		await t.wait_phys(20)
		b.damage(float(b.max_hp) * 2.0)
		for f in 420:
			if not is_instance_valid(b):
				break
			main.bullets.clear()
			for k in main.players.size():
				var q = main.players[k]
				if q.alive:
					q.global_position = Vector3((b as Node3D).global_position.x - 1.5 + k, (b as Node3D).global_position.y + 1.0, 0)
					q.velocity = Vector3.ZERO
			await t.wait_phys(1)
		var downs := 0
		for q2 in main.players:
			downs += int(q2.deaths)
		t.ok(downs == 0, "ARCADE: 4 heroes hugging a dying boss all survive (%d downs)" % downs)
	# (2) per boss: sitting on a body part is a bump; only telegraphed parts hurt
	var BOSS_M := {1: "bathysphere", 2: "angler", 3: "gantry", 4: "station_eye", 5: "moon_worm", 6: "slop_itself", 7: "true"}
	for idx in BOSS_M.keys():
		var bb = await _boss_go(t, idx, 1, "easy")
		if bb == null:
			t.ok(false, "M%d boss spawns" % idx)
			continue
		var p = t.player(0)
		var tally := {"bad": 0, "ok": 0, "what": ""}
		var cb := func(nm: String, d: Dictionary) -> void:
			if nm != "hurt" or str(d.get("kind")) != "touch":
				return
			var fr = d.get("from")
			if fr is Node and is_instance_valid(fr) and fr.get("boss") != null:
				if bool(bb.is_harmful(fr)):
					tally["ok"] = int(tally["ok"]) + 1
				else:
					tally["bad"] = int(tally["bad"]) + 1
					tally["what"] = "%s in %s" % [str(fr.get("part_id")), str(bb.state)]
		main.hook.connect(cb)
		var touches := 0
		for f in 480:
			if not is_instance_valid(bb) or not p.alive:
				break
			main.bullets.clear()
			p.hp = p.max_hp
			p.invuln = 0.0
			var safe: Array = []
			for pp in bb.parts:
				if is_instance_valid(pp) and pp.alive and pp.enabled and not bb.is_harmful(pp):
					safe.append(pp)
			if not safe.is_empty():
				var r: Rect2 = safe[f % safe.size()].bs_box()
				p.global_position = Vector3(r.get_center().x, r.get_center().y - 0.8, 0)
				p.velocity = Vector3.ZERO
				touches += 1
			await t.wait_phys(1)
		main.hook.disconnect(cb)
		# (the moon worm only shows parts while it leaps = always a telegraphed attack, so it may log 0 touch frames)
		t.ok(int(tally["bad"]) == 0 and (touches > 100 or BOSS_M[idx] == "moon_worm"), "M%d %s: body contact never hurts (%d touch frames, %d bad %s, %d telegraphed hits)" % [idx, BOSS_M[idx], touches, int(tally["bad"]), str(tally["what"]), int(tally["ok"])])


## Times each frame from its first _physics_process to its last _process (the stress test).
class FrameProbe:
	extends Node
	var t0 := -1
	var total := 0
	var frames := 0

	func _ready() -> void:
		process_physics_priority = -1000000
		process_priority = 1000000

	func _physics_process(_d: float) -> void:
		if t0 < 0:
			t0 = Time.get_ticks_usec()

	func _process(_d: float) -> void:
		if t0 >= 0:
			total += Time.get_ticks_usec() - t0
			frames += 1
			t0 = -1

	func avg_ms() -> float:
		return float(total) / 1000.0 / maxf(1.0, float(frames))
