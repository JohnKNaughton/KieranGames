extends RefCounted
## GHOST tests (bs_ghost.gd): a knocked-out hero floats as a ghost, drifts on its own
## input, BOO-bonks weak foes only, nudges pickups toward teammates, pokes a teammate
## for a tiny harmless hop, never collides / gets hit / gets framed, and goes away on respawn.
##   -- --steps=ghost        (shots: no --headless, --bsshot=<dir>)

const BsInput = preload("res://scripts/bs_input.gd")
const E = preload("res://scripts/bs_enemies.gd")


static func _clear_foes(t) -> void:
	for n in t.main.get_tree().get_nodes_in_group("bs_enemy"):
		if is_instance_valid(n):
			n.queue_free()
	for n in t.main.get_tree().get_nodes_in_group("bs_pickup"):
		if is_instance_valid(n):
			n.queue_free()
	t.main.bullets.clear()


static func _ground(t, x: float) -> float:
	var m = t.main.mission
	return float(m.ground_y(x)) if m != null and m.has_method("ground_y") else 0.0


static func run(t) -> void:
	var main: Node = t.main
	var mgr: Node = main.get_tree().get_first_node_in_group("bs_ghosts")
	t.ok(mgr != null and mgr.get_parent() == main, "ghost: bs_main loads the ghost manager")
	if mgr == null:
		return
	await t.start(3, "arcade", 0)
	main.god = true
	main.cam.set("speed", 0.0)
	_clear_foes(t)
	await t.wait_phys(2)
	var p0: Node3D = t.player(0)
	var p1: Node3D = t.player(1)
	var p2: Node3D = t.player(2)
	var gy := _ground(t, p0.global_position.x)
	t.ok(mgr.ghost_of(p1) == null, "ghost: nobody is a ghost while alive")

	# ---- a down: P2 is out of lives, so it stays a ghost
	p1.lives = 1
	p1._down()
	t.ok(bool(p1.out) and main.state == "playing", "ghost: P2 out of lives, the run goes on")
	await t.wait_phys(10)
	t.ok(mgr.ghost_of(p1) == null, "ghost: waits a beat before rising (the OOF spin plays first)")
	var up: bool = await t.wait_until(func(): return mgr.ghost_of(p1) != null, 90)
	var g: Node3D = mgr.ghost_of(p1)
	t.ok(up and g != null, "ghost: P2's ghost rises after the down")
	if g == null:
		return
	t.ok(not g.is_in_group("bs_hittable") and not g.is_in_group("bs_enemy") and not (g is CollisionObject3D) and _no_bodies(g), "ghost: no collision, not hittable (bullets fly through)")
	t.ok(not main.players.has(g) and not main.living_players().has(p1), "ghost: not a player and not framed by the camera")
	var r: Rect2 = main.screen_rect()
	t.ok(r.has_point(Vector2(g.global_position.x, g.global_position.y)), "ghost: on screen (%.1f, %.1f)" % [g.global_position.x, g.global_position.y])

	# ---- drift on its own pad, and the screen holds it
	var x0 := g.global_position.x
	var y0 := g.global_position.y
	BsInput.stick(int(p1.device), Vector2(0.7, 0.7))
	await t.wait_phys(25)
	BsInput.stick(int(p1.device), Vector2.ZERO)
	t.ok(g.global_position.x > x0 + 1.5 and g.global_position.y > y0 + 1.0, "ghost: drifts with its stick (%.1f,%.1f -> %.1f,%.1f)" % [x0, y0, g.global_position.x, g.global_position.y])
	BsInput.stick(int(p1.device), Vector2(1, 0))
	await t.wait_phys(150)
	BsInput.stick(int(p1.device), Vector2.ZERO)
	r = main.screen_rect()
	t.ok(g.global_position.x <= r.end.x - 0.5, "ghost: stays inside the screen (x %.1f, right edge %.1f)" % [g.global_position.x, r.end.x])
	t.ok(bool(p0.alive) and bool(p2.alive), "ghost: heroes untouched while it drifts")

	# ---- BOO-bonk: a weak foe takes chip damage
	var fx := p0.global_position.x + 4.0
	var foe: Node3D = E.spawn("slop_crab", Vector3(fx, gy, 0), {"parent": main.mission, "awake": true})
	await t.wait_phys(2)
	foe.set_physics_process(false)    # hold still for the test
	g.global_position = Vector3(foe.global_position.x, foe.global_position.y + 0.2, 0.6)
	await t.wait_phys(1)
	var hp0 := float(foe.hp)
	t.press(1, "jump")
	await t.wait_phys(3)
	t.ok(float(foe.hp) == hp0 - 1.0 and str(g.last_boo) == "bonk", "ghost: ✕ bonks a weak foe for chip damage (hp %.0f -> %.0f, %s)" % [hp0, float(foe.hp), str(g.last_boo)])
	t.press(1, "jump")
	await t.wait_phys(3)
	t.ok(float(foe.hp) == hp0 - 1.0, "ghost: the bonk has a cooldown (hp %.0f)" % float(foe.hp))
	await t.wait_phys(50)
	t.press(1, "jump")
	await t.wait_phys(3)
	t.ok(float(foe.hp) == hp0 - 2.0, "ghost: bonks again after the cooldown (hp %.0f)" % float(foe.hp))
	foe.queue_free()

	# ---- never a tough foe, an elite, or a boss part
	var tank: Node3D = E.spawn("slop_tank", Vector3(fx, gy, 0), {"parent": main.mission, "awake": true})
	await t.wait_phys(2)
	tank.set_physics_process(false)
	g.global_position = Vector3(tank.global_position.x, tank.global_position.y + 0.3, 0.6)
	await t.wait_phys(50)
	var th := float(tank.hp)
	t.press(1, "jump")
	await t.wait_phys(3)
	t.ok(float(tank.hp) == th, "ghost: leaves tough foes alone (slop_tank hp %.0f -> %.0f)" % [th, float(tank.hp)])
	tank.queue_free()
	var elite: Node3D = E.spawn("goon_grunt", Vector3(fx, gy, 0), {"parent": main.mission, "awake": true, "elite": true})
	await t.wait_phys(2)
	elite.set_physics_process(false)
	elite.set("elite", true)
	g.global_position = Vector3(elite.global_position.x, elite.global_position.y + 0.3, 0.6)
	await t.wait_phys(50)
	var eh := float(elite.hp)
	t.press(1, "jump")
	await t.wait_phys(3)
	t.ok(float(elite.hp) == eh, "ghost: leaves elites alone")
	elite.queue_free()
	await t.wait_phys(2)

	# ---- nudge a pickup toward the nearest living teammate
	_clear_foes(t)
	var px := p0.global_position.x + 6.0
	var pk: Node3D = main.spawn_pickup("gem", Vector3(px, gy + 0.5, 0))
	await t.wait_until(func(): return bool(pk.landed), 120)
	g.global_position = Vector3(pk.global_position.x, pk.global_position.y + 0.2, 0.6)
	await t.wait_phys(50)
	var pkx := pk.global_position.x
	t.press(1, "jump")
	await t.wait_phys(3)
	var nv: Vector3 = pk.vel
	t.ok(str(g.last_boo) == "nudge" and nv.x < 0.0 and nv.y > 0.0, "ghost: ✕ nudges a pickup toward a teammate (vel %.1f, %.1f)" % [nv.x, nv.y])
	await t.wait_phys(30)
	t.ok(not is_instance_valid(pk) or pk.global_position.x < pkx, "ghost: the pickup hops closer (%.1f -> %.1f)" % [pkx, pk.global_position.x if is_instance_valid(pk) else -1.0])

	# ---- poke a teammate: a tiny straight-up hop, no harm
	for q in main.get_tree().get_nodes_in_group("bs_pickup"):
		q.queue_free()
	t.put(2, p0.global_position + Vector3(-7.0, 1.0, 0))   # only P1 in reach
	await t.wait_until(func(): return bool(p0.on_ground) and bool(p2.on_ground), 120)
	var hp_before := int(p0.hp)
	var px0 := p0.global_position.x
	var py0 := p0.global_position.y
	g.global_position = Vector3(p0.global_position.x, p0.global_position.y + 0.4, 0.6)
	await t.wait_phys(50)
	t.press(1, "jump")
	var top := py0
	for i in 30:
		await t.wait_phys(1)
		top = maxf(top, p0.global_position.y)
		if i < 6 and OS.get_cmdline_user_args().has("--ghost_dbg"):
			print("    dbg vy %.2f y %.2f p2vy %.2f gnd %s veh %s held %s" % [p0.velocity.y, p0.global_position.y, p2.velocity.y, str(p0.on_ground), str(p0.in_vehicle), str(p0.held_by)])
	t.ok(str(g.last_boo) == "poke" and top > py0 + 0.3 and top < py0 + 2.0, "ghost: ✕ pokes a teammate for a tiny bounce (+%.2f m, %s, ground %s, P3 dx %.1f)" % [top - py0, str(g.last_boo), str(p0.on_ground), p2.global_position.x - p0.global_position.x])
	t.ok(int(p0.hp) == hp_before and bool(p0.alive) and absf(p0.global_position.x - px0) < 0.5, "ghost: the poke is harmless (hp %d, dx %.2f)" % [int(p0.hp), p0.global_position.x - px0])
	await t.wait_phys(20)    # past the boo cooldown, inside the 1.2 s poke gap
	t.press(1, "jump")
	await t.wait_phys(2)
	t.ok(str(g.last_boo) != "poke", "ghost: one poke per teammate per beat (no bounce-locking)")

	# ---- two ghosts at once (P3 too), and a screenshot
	p2.lives = 1
	p2._down()
	await t.wait_until(func(): return mgr.ghost_of(p2) != null, 90)
	t.ok(mgr.ghost_of(p2) != null and mgr.ghost_of(p2) != g, "ghost: each knocked-out hero gets their own ghost")
	var g2: Node3D = mgr.ghost_of(p2)
	if g2 != null:
		g2.global_position = p0.global_position + Vector3(-3.0, 2.5, 0.6)
	g.global_position = p0.global_position + Vector3(3.0, 3.0, 0.6)
	await t.wait_phys(20)
	await t.shot("ghost_two")

	# ---- respawn: the ghost goes away
	main.continue_all()
	await t.wait_phys(3)
	t.ok(mgr.ghost_of(p1) == null and mgr.ghost_of(p2) == null and bool(p1.alive), "ghost: gone the moment the hero is back")

	# ---- a normal easy down: ghost while waiting, gone on the respawn
	await t.start(2, "easy", 0)
	main.god = true
	_clear_foes(t)
	var q1: Node3D = t.player(1)
	q1._down()
	var gq: bool = await t.wait_until(func(): return mgr.ghost_of(q1) != null, 90)
	t.ok(gq, "ghost: an easy-mode down ghosts while it waits")
	var back: bool = await t.wait_until(func(): return bool(q1.alive) and mgr.ghost_of(q1) == null, 240)
	t.ok(back, "ghost: and vanishes when the hero drops back in")

	# ---- the CONTINUE card: everyone out, everyone a ghost
	await t.start(2, "arcade", 0)
	main.god = true
	_clear_foes(t)
	var a0: Node3D = t.player(0)
	var a1: Node3D = t.player(1)
	a0.lives = 1
	a1.lives = 1
	a0._down()
	a1._down()
	var both: bool = await t.wait_until(func(): return mgr.ghost_of(a0) != null and mgr.ghost_of(a1) != null, 90)
	t.ok(both and main.state == "continue", "ghost: everyone floats while the CONTINUE card is up (state %s)" % main.state)
	await t.shot("ghost_continue")
	main.continue_run()
	await t.wait_phys(3)
	t.ok(mgr.ghost_of(a0) == null and mgr.ghost_of(a1) == null, "ghost: CONTINUE brings them back")
	BsInput.clear_fake()


static func _no_bodies(n: Node) -> bool:
	if n is CollisionObject3D or n is CollisionShape3D:
		return false
	for c in n.get_children():
		if not _no_bodies(c):
			return false
	return true
