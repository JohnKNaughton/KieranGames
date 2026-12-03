extends RefCounted
## Checks for Grumbletide, the leviathan at the chart's edge (leviathan_edge.gd).
## Driven by side_steps.gd:
##   await preload("res://scripts/leviathan_steps.gd").run(T)

const Lev = preload("res://scripts/leviathan_edge.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Naval = preload("res://scripts/naval_encounters.gd")


## Independent re-check of a landing spot (not Lev.spot_ok): central 9 cells
## away from their outer edges, open water under it and 40 m all round,
## clear of naval zone centres, the Citadel and Fort Turtlebury's lane.
## mz: middle of the grid it should be in (0, or Game.SOUTH for the southern one).
static func _valid(T, p: Vector3, mz: float = 0.0) -> String:
	var c: Vector2i = Game.cell_of(p - Vector3(0, 0, mz))
	if c.x < 1 or c.x > 3 or c.y < 1 or c.y > 3:
		return "cell %s" % str(c)
	if absf(p.x) > 480.0 - 40.0 or absf(p.z - mz) > 480.0 - 40.0:
		return "near the central block's edge"
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	for r in [0.0, 10.0, 20.0, 30.0, 40.0]:
		for k in (1 if r == 0.0 else 24):
			var a := k * TAU / 24.0
			var q: Vector3 = p + Vector3(cos(a), 0, sin(a)) * float(r)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, 120.0, q.z), Vector3(q.x, -10.0, q.z), 1))
			if hit and float(hit.position.y) > -1.0:
				return "land %.0f m away (%.1f, %.1f)" % [r, q.x, q.z]
	if Ocean._shore_row >= Ocean.SHORE_RES and Ocean.shore_at(p.x, p.z) < 0.95:
		return "shore map %.2f" % Ocean.shore_at(p.x, p.z)
	for z in Naval.ZONES:
		if Vector2(p.x, p.z).distance_to(z[0]) < float(z[2]) + 40.0:
			return "naval zone %s" % str(z[0])
	if Vector2(p.x, p.z).distance_to(Vector2(160, 160)) < 120.0:
		return "citadel"
	if Vector2(p.x, p.z).distance_to(Vector2(0, -640)) < 250.0 or (p.x > 70.0 and p.x < 130.0 and p.z < -400.0):
		return "Fort Turtlebury lane"
	return ""


static func _after(T, lev) -> String:
	var bad := ""
	if Game.lock_count != 0:
		bad += " lock_count=%d" % Game.lock_count
	if T.player.state == "cutscene":
		bad += " state=cutscene"
	if Game.rig.cine_cam.current:
		bad += " cine camera still on"
	if lev.busy:
		bad += " still busy"
	return bad


static func run(T) -> void:
	var lev = T.main.get_node_or_null("LeviathanEdge")
	T.check("leviathan: spawned by main", lev != null)
	if lev == null:
		return
	await T._wait_for(func(): return Ocean._shore_row >= Ocean.SHORE_RES and lev.sounds_ready(), 10.0)
	T.check("leviathan: rumble/roar/whoosh/splash synthesised", lev.sounds_ready())
	var space: PhysicsDirectSpaceState3D = T.player.get_world_3d().direct_space_state
	# --- many seeds: every landing spot is valid
	var rng := RandomNumberGenerator.new()
	var bad := []
	var seen := {}
	var fell_back := 0
	for s in 400:
		rng.seed = 1000 + s * 7919
		var p: Vector3 = Lev.pick_landing(rng, space)
		if p == Lev.FALLBACK:
			fell_back += 1
		var why := _valid(T, p)
		if why != "":
			bad.append("%s: %s" % [str(p), why])
		seen[Vector2i(int(p.x / 60.0), int(p.z / 60.0))] = true
	T.check("leviathan: 400 seeded landing spots all open water in the central 9", bad.is_empty(), str(bad.slice(0, 4)))
	T.check("leviathan: landing spots are spread out (%d areas, %d fallbacks)" % [seen.size(), fell_back], seen.size() >= 25 and fell_back == 0)
	T.check("leviathan: fallback spot is itself valid", _valid(T, Lev.FALLBACK) == "" and Lev.spot_ok(Lev.FALLBACK, space), _valid(T, Lev.FALLBACK))
	# --- sailing out: no wall, the toss, back in the middle aboard
	var b = T.boat
	b.unlocked = true
	T.tp(Vector3(790, 0.6, -150))
	b.global_position = Vector3(790, 0, -150)
	b.rotation = Vector3(0, PI * 0.5, 0)   # heading +x, off the map
	b.board()
	await T.frames(3)
	b.global_position = Vector3(812, b.global_position.y, -150)
	b.sail_up = true
	b.speed = 18.0
	await T.frames(4)
	T.check("leviathan: the old invisible wall (x 780) no longer holds the boat", b.global_position.x > 800.0 or lev.busy, "x=%.1f" % b.global_position.x)
	var n0: int = lev.tosses
	var trig: bool = await T._wait_for(func(): return lev.busy, 6.0)
	T.check("leviathan: sailing past the edge raises Grumbletide", trig, "x=%.1f" % b.global_position.x)
	var mid_ok := false
	if trig:
		await T._wait_for(func(): return lev.st > 4.4, 8.0)
		mid_ok = b.global_position.y > 30.0 and T.player.in_boat
		T.check("leviathan: mid-toss Old Rudder flies with Wren aboard", mid_ok, "y=%.1f in_boat=%s" % [b.global_position.y, T.player.in_boat])
	await T._wait_for(func(): return lev.tosses > n0 and not lev.busy, 12.0)
	await T.frames(6)
	var bp: Vector3 = b.global_position
	T.check("leviathan: boat lands in open water in the central 9 cells", lev.tosses > n0 and _valid(T, bp) == "", "%s %s" % [str(bp), _valid(T, bp)])
	T.check("leviathan: Wren still aboard, boat upright and at rest", T.player.in_boat and absf(b.rotation.x) < 0.3 and absf(b.rotation.z) < 0.3 and absf(b.speed) < 0.5 and absf(bp.y) < 4.0, "in_boat=%s rot=%s speed=%.1f" % [T.player.in_boat, str(b.rotation), b.speed])
	T.check("leviathan: no input lock / cutscene left after the sail toss", _after(T, lev) == "", _after(T, lev))
	T.check("leviathan: wake trail reset by the toss", T.main.wake_pts.size() <= 3, str(T.main.wake_pts.size()))
	T.check("leviathan: boat physics running again", b.is_physics_processing())
	# --- swimming out: Wren lands in the water in the middle
	var hp0: int = Game.health
	T.tp(Vector3(-150, -0.6, 845 + Game.SOUTH))   # the south edge: the southern grid's
	T.player.swimming = true
	await T.frames(2)
	n0 = lev.tosses
	trig = await T._wait_for(func(): return lev.busy, 4.0)
	T.check("leviathan: swimming past the edge raises Grumbletide", trig, str(T.player.global_position))
	await T._wait_for(func(): return lev.tosses > n0 and not lev.busy, 12.0)
	await T.frames(10)
	var pp: Vector3 = T.player.global_position
	T.check("leviathan: Wren lands swimming in open water in the central 9", lev.tosses > n0 and not T.player.in_boat and T.player.swimming and _valid(T, pp, Game.SOUTH) == "" and pp.y < 1.0, "%s swim=%s %s" % [str(pp), T.player.swimming, _valid(T, pp, Game.SOUTH)])
	T.check("leviathan: no input lock / cutscene left after the swim toss", _after(T, lev) == "", _after(T, lev))
	T.check("leviathan: no damage from the toss", Game.health == hp0, "%d -> %d" % [hp0, Game.health])
	var sf = preload("res://scripts/side_followers.gd").inst
	if sf != null and sf.followers.size() > 0:
		var far := 0
		for m in sf.followers:
			if is_instance_valid(m) and m.global_position.distance_to(pp) > 30.0:
				far += 1
		T.check("leviathan: monkey followers came along", far == 0, "%d far" % far)
	# --- seen once: skippable
	T.tp(Vector3(860, -0.6, 100))
	T.player.swimming = true
	n0 = lev.tosses
	trig = await T._wait_for(func(): return lev.busy, 4.0)
	await T.frames(12)
	lev.request_skip()
	var t0 := Game.now()
	await T._wait_for(func(): return lev.tosses > n0 and not lev.busy, 10.0)
	await T.frames(4)
	T.check("leviathan: repeat toss can be skipped", trig and lev.tosses > n0 and Game.now() - t0 < 3.0 and _valid(T, T.player.global_position) == "", "%.1f s %s" % [Game.now() - t0, str(T.player.global_position)])
	T.check("leviathan: no lock / cutscene left after a skip", _after(T, lev) == "" and Game.hud.fade_rect.color.a < 0.05, _after(T, lev) + " fade=%.2f" % Game.hud.fade_rect.color.a)
	# --- Old Rudder drifting out alone is returned to the middle
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	b.occupied = false
	b.global_position = Vector3(-850, 0, 40)
	await T._wait_for(func(): return not Lev.outside(b.global_position), 3.0)
	T.check("leviathan: unoccupied Old Rudder past the edge is put back in the middle", _valid(T, b.global_position) == "" and Game.lock_count == 0, str(b.global_position))
	await T.idle()
