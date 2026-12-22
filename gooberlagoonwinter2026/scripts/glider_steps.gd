extends RefCounted
## Checks for the Veggie Island step pyramids, the Sky Port and Wren's hang
## glider (veggie_pyramids.gd, glider.gd, glider_flock.gd, glider_sfx.gd).
## Driven by side_steps.gd through
##   await preload("res://scripts/glider_steps.gd").run(T)

const Glider = preload("res://scripts/glider.gd")
const GliderSfx = preload("res://scripts/glider_sfx.gd")


static func _ray(T, at: Vector3, top: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, top, at.z), Vector3(at.x, top - 140.0, at.z), 1)
	q.exclude = [T.player.get_rid()]
	var hit: Dictionary = T.player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else -999.0


## Distance from `q` to the segment a-b, on the ground plane.
static func _flat_dist_to_seg(q: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(q.x, q.z)
	var a2 := Vector2(a.x, a.z)
	var ab := Vector2(b.x, b.z) - a2
	var k := clampf((p2 - a2).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p2.distance_to(a2 + ab * k)


## Put Wren in the air at `at` and launch the glider toward `dir`.
static func _fly_from(T, g, at: Vector3, dir: Vector3, spd: float = 14.0) -> void:
	if g.worn:
		g.stow("")
	T.tp(at)
	await T.frames(1)
	T.player.global_position = at
	g.launch(dir, spd)
	await T.frames(2)


static func run(T) -> void:
	var p = T.player
	var vi = T.world.veggie_isle if "veggie_isle" in T.world else null
	var pyr = vi.pyramids if vi != null and "pyramids" in vi else null
	T.check("glider: pyramids built on Veggie Island", pyr != null and pyr.tops.size() == 3)
	if pyr == null:
		return
	# every pyramid is solid to the top, and its stairs are walkable
	var solid := true
	var info := ""
	for i in pyr.tops.size():
		var tw: Vector3 = pyr.to_global(pyr.tops[i])
		var off: float = float(pyr.PYRAMIDS[i]["top"]) - 0.35
		var y := _ray(T, tw + Vector3(off, 0, off), tw.y + 20.0)
		solid = solid and absf(y - tw.y) < 0.7
		info += "%.1f/%.1f " % [y, tw.y]
	T.check("glider: pyramid tops have collision", solid, info)
	var d0: Dictionary = pyr.PYRAMIDS[0]
	var sd: Vector2 = d0["stair"]
	var c0: Vector3 = pyr.tops[0]
	var mid: Vector3 = pyr.to_global(c0 + Vector3(sd.x, 0, sd.y) * (float(d0["top"]) + 8.0))
	var sy := _ray(T, mid, c0.y + 40.0)
	var gy: float = vi.to_global(Vector3(0, vi.height(pyr.to_local(mid).x, pyr.to_local(mid).z), 0)).y
	T.check("glider: Sky Temple stairs climb above the ground", sy > gy + 3.0, "%.1f vs ground %.1f" % [sy, gy])
	for i in pyr.tops.size():
		var tl: Vector3 = pyr.tops[i]
		var t2 := Vector2(tl.x, tl.z)
		var clash := false
		for pd in vi.PADS:
			if t2.distance_to(pd[0]) < float(pd[1]) + 12.0:
				clash = true
		clash = clash or t2.distance_to(vi.VC) < 60.0 or float(vi.river_at(tl.x, tl.z)[0]) < 12.0 or t2.length() > vi.shore_r(atan2(tl.z, tl.x)) - 15.0
		T.check("glider: %s clear of villages, river, volcano, shore" % str(pyr.PYRAMIDS[i]["name"]), not clash)
	# the port: rack, windsock, ramp, glider-master
	T.check("glider: Sky Port has rack (4 gliders), windsock, ramp, master", pyr.rack != null and pyr.rack_slots.size() == 4 and pyr.sock != null and pyr.master != null and pyr.ramp_b.y < pyr.ramp_a.y)
	var ry := _ray(T, pyr.to_global((pyr.ramp_a + pyr.ramp_b) * 0.5), pyr.deck_y + 10.0)
	T.check("glider: launch ramp is solid", absf(ry - pyr.to_global((pyr.ramp_a + pyr.ramp_b) * 0.5).y) < 0.6, "%.2f" % ry)
	Game.set_meta("wind_lock", true)
	var wd0: Vector2 = Game.wind_dir
	var ws0: float = Game.wind_strength
	Game.wind_dir = Vector2(0, 1)
	Game.wind_strength = 0.5
	T.near(pyr.master, Vector3(0, 0.3, 1.6))
	await T.wait(2.5)
	var sock_ok: bool = absf(angle_difference(pyr.sock.rotation.y, atan2(0.0, 1.0))) < 0.5
	T.check("glider: windsock follows the wind", sock_ok, "%.2f" % pyr.sock.rotation.y)
	T.near(pyr.master, Vector3(0, 0.3, 1.6))
	await T.frames(3)
	var ok: bool = await T.talk(pyr.master, [2])
	T.check("glider: Amelia Aubergine chats (has her own voice)", ok and Sfx._speaker_ids.has(pyr.master.MASTER if "MASTER" in pyr.master else pyr.MASTER))
	T.check("glider: sounds built", GliderSfx.NAMES.all(func(n): return Sfx.has_sound(n)))
	# --- take a glider at the rack
	T.tp(pyr.rack.global_position + Vector3(0, 0.3, 0.8))
	await T.wait(0.5)
	# a villager strolling past can be the nearer thing to talk to for a moment
	# (seen under load): wait for the rack to be the one offered, not the clock
	var other: Array = [null]
	var offers_rack := func() -> bool:
		if p.interact_target != pyr.rack and p.interact_target != null:
			other[0] = p.interact_target
		return p.interact_target == pyr.rack
	await T._wait_for(offers_rack, 8.0)
	T.check("glider: rack offers 'Take a glider'", p.interact_target == pyr.rack and pyr.rack.get_prompt() == "Take a glider", "%s (also offered: %s)" % [p.interact_target, other[0]])
	pyr.rack.interact()
	await T.frames(2)
	var g = p.glider
	T.check("glider: strapped on and launched", g != null and g.worn and p.state == "glide" and not pyr.rack_slots[0].visible)
	if g == null:
		return
	# --- glides straight out from the high launch
	g.test_input = Vector2.ZERO
	var t0 := Game.now()
	await T._wait_for(func(): return g.max_dist > 110.0 or not g.worn, 14.0)
	T.check("glider: stays airborne past 100 m from the Sky Port", g.worn and p.state == "glide" and g.max_dist > 100.0, "dist %.1f worn %s reason %s t %.1f" % [g.max_dist, g.worn, g.last_reason, Game.now() - t0])
	# --- dive is faster, pulling up climbs
	var v0: float = g.speed
	g.test_input = Vector2(0, -1)
	await T.wait(0.8)
	var v1: float = g.speed
	var y1: float = p.global_position.y
	g.test_input = Vector2(0, 1)
	var vy_max := -99.0
	var tp0 := Game.now()
	while Game.now() - tp0 < 1.4:   # time, not frames: headless frames can be very short
		await T.frames(1)
		vy_max = maxf(vy_max, p.velocity.y)
	T.check("glider: diving speeds up, pulling up climbs", v1 > v0 + 3.0 and vy_max > 1.0 and g.speed < v1, "v %.1f -> %.1f -> %.1f, y %.1f -> %.1f, vy max %.1f" % [v0, v1, g.speed, y1, p.global_position.y, vy_max])
	# --- thermal over the volcano raises her
	var volc: Vector3 = vi.to_global(Vector3(vi.VC.x, 0, vi.VC.y))
	await _fly_from(T, g, volc + Vector3(4, 110, 0), Vector3(0, 0, 1), 12.0)
	g.test_input = Vector2(1, 0)
	var ty0: float = p.global_position.y
	await T.wait(3.0)
	T.check("glider: volcano thermal lifts her", g.worn and p.global_position.y > ty0 + 4.0 and Glider.lift_at(p.global_position) > 2.0, "%.1f -> %.1f lift %.1f" % [ty0, p.global_position.y, Glider.lift_at(p.global_position)])
	# --- wind: flying into it is slower over the ground
	Game.wind_strength = 1.0
	g.test_input = Vector2.ZERO
	var sea: Vector3 = vi.global_position + Vector3(170, 60, 70)
	await _fly_from(T, g, sea, Vector3(0, 0, 1), 13.0)
	await T.wait(0.5)
	var down_v: float = Vector2(p.velocity.x, p.velocity.z).length()
	await _fly_from(T, g, sea, Vector3(0, 0, -1), 13.0)
	await T.wait(0.5)
	var up_v: float = Vector2(p.velocity.x, p.velocity.z).length()
	T.check("glider: wind pushes her (downwind faster than upwind)", down_v > up_v + 6.0, "%.1f vs %.1f" % [down_v, up_v])
	Game.wind_strength = 0.5
	# --- let go with interact
	Input.action_press("interact")
	await T.frames(3)
	Input.action_release("interact")
	await T.frames(2)
	T.check("glider: interact lets go", not g.worn and g.last_reason == "release" and p.state != "glide", g.last_reason)
	# --- mid-air relaunch once flown
	p.global_position = sea + Vector3(0, 10, 0)
	p.velocity = Vector3(0, -6, 0)
	await T.frames(8)
	Input.action_press("jump")
	await T.frames(3)
	Input.action_release("jump")
	await T.frames(2)
	T.check("glider: jump while falling high pops it open again", g.worn and p.state == "glide", p.state)
	# the "{jump} open your glider" hint never lingers into the flight
	var h = Game.hud
	var air_q: bool = h._tip_queue.any(func(q): return str(q.get("id", "")) == "glider_air")
	await T.frames(2)
	var air_cur: bool = not h._tip_cur.is_empty() and str(h._tip_cur.get("id", "")) == "glider_air" and h._tip_t < 50.0
	T.check("glider: air-deploy tip not queued/shown while gliding", not air_q and not air_cur, "queued %s cur %s" % [air_q, air_cur])
	T.check("glider: Sky Port sign lettered on both faces", pyr.has_node("PortSignFront") and pyr.has_node("PortSignBack"))
	# --- landing on the ground stows it
	var pad: Vector2 = vi.ROOT_V
	var ground: Vector3 = vi.to_global(Vector3(pad.x, vi.height(pad.x, pad.y), pad.y))
	# dive from the moment of launch, from low enough to touch down on clear
	# ground: from 2.2 m (and the dive set a varying number of physics steps
	# after launch, with gusty wind) some runs glided on ~8 m into a waist-high
	# step by the village, a fair BONK, so the landing check flaked
	g.test_input = Vector2(0, -1)
	# the village's veggie folk have a knee-to-chest-high body: one strolling
	# across the strip (Chief Tuberius's home is beside it) is a fair BONK,
	# ~1 in 15 runs. Hold the nearby ones still and step any on the strip off
	# it for the flight, so this checks the landing and not where they walked.
	var from := ground + Vector3(-6, 1.5, -4)
	var strip_to := ground + Vector3(5, 0, 1)
	var folk: Array = vi.get_children().filter(func(n): return n is Node3D and n.get_script() != null and str(n.get_script().resource_path).ends_with("veggie_folk.gd") and (n as Node3D).global_position.distance_to(ground) < 25.0)
	var side := Vector3(strip_to.z - from.z, 0, from.x - strip_to.x).normalized()   # across the strip
	var moved := {}
	for n in folk:
		n.set_process(false)
		var at: Vector3 = (n as Node3D).global_position
		if _flat_dist_to_seg(at, from, strip_to) < 2.5:
			moved[n] = at
			var s: float = signf(side.dot(at - from)) if absf(side.dot(at - from)) > 0.01 else 1.0
			(n as Node3D).global_position = at + side * s * 4.0
	await _fly_from(T, g, from, Vector3(1, 0, 0), 10.0)
	await T._wait_for(func(): return not g.worn, 4.0)
	# it can stow a moment before her feet settle on bumpy ground: wait for that
	await T._wait_for(func(): return p.state == "normal" and p.is_on_floor(), 2.0)
	for n in folk:
		if is_instance_valid(n):
			if moved.has(n):
				(n as Node3D).global_position = moved[n]
			n.set_process(true)
	T.check("glider: touching ground stows it", not g.worn and g.last_reason == "land" and p.state == "normal" and p.is_on_floor(), "%s %s" % [g.last_reason, p.state])
	# a knee-high lip is touching down; a real wall is still a BONK (mid-air test blocks)
	for wall in [false, true]:
		var at: Vector3 = vi.global_position + Vector3(170, 40, 70)
		var blk := StaticBody3D.new()
		var bcs := CollisionShape3D.new()
		var bb := BoxShape3D.new()
		bb.size = Vector3(1.0, 8.0, 10.0)
		bcs.shape = bb
		blk.add_child(bcs)
		T.main.add_child(blk)
		# 6 m ahead. Its top follows her height until she's close, so the lip
		# meets her ~0.3 m above her feet however much she has sunk (the wall
		# reaches 4 m above them)
		var top_off: float = 4.0 if wall else 0.25
		blk.global_position = at + Vector3(6.5, top_off - 4.0, 0)
		await T.frames(2)
		await _fly_from(T, g, at, Vector3(1, 0, 0), 11.0)
		g.test_input = Vector2.ZERO
		var lip_h := [0.0]
		var follow := func() -> bool:
			if g.worn and blk.global_position.x - 0.5 - p.global_position.x > 1.0:
				blk.global_position.y = p.global_position.y + top_off - 4.0
			lip_h[0] = blk.global_position.y + 4.0 - p.global_position.y
			return not g.worn
		await T._wait_for(follow, 4.0)
		var why: String = "%s (lip %.2f m above her feet)" % [g.last_reason, lip_h[0]]
		blk.queue_free()
		if wall:
			T.check("glider: flying into a wall still BONKs", g.last_reason == "bonk", why)
		else:
			T.check("glider: brushing a knee-high lip touches down (no BONK)", g.last_reason == "land", why)
		T.tp(ground + Vector3(0, 0.5, 0))
		await T.frames(2)
	# --- landing on water drops her into a swim
	await _fly_from(T, g, vi.global_position + Vector3(175, 3.5, 40), Vector3(0, 0, 1), 10.0)
	g.test_input = Vector2(0, -1)
	await T._wait_for(func(): return not g.worn, 5.0)
	await T.frames(4)
	T.check("glider: splashing down swims", not g.worn and g.last_reason == "water" and p.swimming, "%s swim %s" % [g.last_reason, p.swimming])
	await T.wait(2.5)
	T.check("glider: rack refills after the glider flies home", pyr.rack_slots[0].visible)
	g.test_input = null
	# --- ambient veggie gliders
	var fl = pyr.flock
	T.check("glider: 4-6 ambient veggie gliders", fl != null and fl.flyers.size() >= 4 and fl.flyers.size() <= 6)
	if fl != null and not fl.flyers.is_empty():
		var root: Node3D = fl.flyers[0][0]
		T.tp(fl.path(0, fl.t) + Vector3(0, -30, 0))
		p.velocity = Vector3.ZERO
		await T.frames(3)
		var a0 := root.global_position
		# measure ALONG the path (flyer 0 circles a 16 m thermal at ~5 m/s, so the
		# straight-line chord over a short wait is too small to be a fair test)
		var along := 0.0
		var prev := a0
		var tw0 := Game.now()
		while Game.now() - tw0 < 2.0:
			await T.frames(1)
			along += root.global_position.distance_to(prev)
			prev = root.global_position
		var a1 := root.global_position
		T.check("glider: veggie gliders fly their loops (near the camera)", root.visible and along > 6.0 and a1.y > 20.0, "%s -> %s, %.1f m along the path" % [str(a0), str(a1), along])
	# --- map-edge handoff: gliding past the chart's edge, Grumbletide takes over
	var lev = T.world.get_tree().root.find_child("LeviathanEdge", true, false)
	if lev != null:
		var was_seen := Game.flag("leviathan_seen")
		var n0: int = lev.tosses
		lev.cool = 0.0
		await _fly_from(T, g, Vector3(lev.TRIGGER - 12.0, 45.0, 60.0), Vector3(1, 0, 0), 16.0)
		var grabbed: bool = await T._wait_for(func(): return lev.busy, 4.0)
		await T.frames(3)
		var blocked: bool = Game.hud.banner_block
		await T._wait_for(func(): return lev.st > 3.0, 6.0)
		var stowed: bool = not g.worn and g.last_reason == "edge"
		var done: bool = await T._wait_for(func(): return lev.tosses > n0 and not lev.busy, 16.0)
		await T.frames(3)
		var gp: Vector3 = p.global_position
		T.check("glider: past the map edge, the leviathan scoops her up", grabbed and stowed, "busy %s stowed %s reason %s" % [grabbed, stowed, g.last_reason])
		T.check("glider: leviathan tosses her back inside the chart, swimming, no glider", done and not lev.outside(gp) and not g.worn and p.state != "glide" and p.swimming, "done %s pos %s state %s swim %s" % [done, str(gp), p.state, p.swimming])
		T.check("leviathan: island banners suppressed mid-toss, restored after", blocked and not Game.hud.banner_block, "during %s after %s" % [blocked, Game.hud.banner_block])
		if not was_seen:
			Game.flags["leviathan_seen"] = false
	# tidy up
	if g.worn:
		g.stow("")
	Game.flags["glider_flown"] = false
	Game.wind_dir = wd0
	Game.wind_strength = ws0
	Game.remove_meta("wind_lock")
	p.respawn()
	await T.frames(3)
