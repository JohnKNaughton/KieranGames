extends RefCounted
## Checks for the Northern Front (northfront.gd: the secret row (1..3,-1)).
## Driven by side_steps.gd through
##   await preload("res://scripts/northfront_steps.gd").run(T)

const Lev = preload("res://scripts/leviathan_edge.gd")
const NF = preload("res://scripts/northfront.gd")
const PropsScript = preload("res://scripts/props.gd")
const Ocean = preload("res://scripts/ocean.gd")

const DRAW_BUDGET := 110    # mesh / multimesh items per square (each ~2 draws)


static func _sail(T, at: Vector3, yaw: float, spd: float) -> void:
	var b = T.boat
	b.unlocked = true
	if not T.player.in_boat:
		T.tp(at + Vector3(0, 0.6, 0))
		b.global_position = at
		b.board()
		await T.frames(3)
	b.global_position = Vector3(at.x, b.global_position.y, at.z)
	b.rotation = Vector3(0, yaw, 0)
	b.sail_up = true
	b.speed = spd


## Wait out a Grumbletide toss (skips it: it's been seen by now).
static func _toss(T, lev) -> bool:
	var n0: int = lev.tosses
	var trig: bool = await T._wait_for(func(): return lev.busy, 5.0)
	if trig:
		await T.frames(12)
		lev.request_skip()
		await T._wait_for(func(): return lev.tosses > n0 and not lev.busy, 12.0)
		await T.frames(4)
	return trig


## Under an NPC / chest / signpost (shared props every island has)?
static func _in_prop(x: Node, root: Node) -> bool:
	var n := x.get_parent()
	while n != null and n != root:
		if n.is_in_group("interactable") or n.has_method("interact"):
			return true
		n = n.get_parent()
	return false


static func run(T) -> void:
	var w = T.world
	var nf = w.get("north_front")
	T.check("northfront: built under the world", nf != null and nf.citadel != null and nf.field != null and nf.harbour != null)
	if nf == null:
		return
	var lev = T.main.get_node_or_null("LeviathanEdge")
	var b = T.boat
	var p = T.player
	# --- the three squares
	var ok_cells := true
	var detail := ""
	for i in 3:
		var c: Vector2i = NF.CELLS[i]
		var node: Node3D = [nf.citadel, nf.field, nf.harbour][i]
		if Game.cell_of(node.global_position) != c or str(Game.island_names.get(c, "")) != NF.NAMES[i]:
			ok_cells = false
			detail += "%s at %s; " % [NF.NAMES[i], str(Game.cell_of(node.global_position))]
	T.check("northfront: 3 squares built at (1,-1) (2,-1) (3,-1), named", ok_cells, detail)
	var r: Rect2 = NF.strip_rect()
	T.check("northfront: the new row spans x -480..480, z -1120..-800", r.position.is_equal_approx(Vector2(-480, -1120)) and r.size.is_equal_approx(Vector2(960, 320)), str(r))
	T.check("northfront: citadel (towers, keep, blockade), harbour (moorings, targets) and field (fleets, engines) built",
		nf.citadel.corners.size() == 8 and nf.citadel.head != null and nf.citadel.ships.size() == 4
		and nf.harbour.ships.size() == 2 and nf.harbour.targets.size() == 3
		and nf.field.ships.size() == 6 and nf.field.trebs.size() == 2 and nf.field.catas.size() == 2 and nf.field.tower != null and nf.field.ram != null,
		"%d corners, %d field ships" % [nf.citadel.corners.size(), nf.field.ships.size()])
	T.check("northfront: armies are MultiMeshes", nf.field.knight_mm.instance_count >= 16 and nf.field.pike_mm.instance_count >= 20 and nf.field.goose_mm.instance_count >= 40 and nf.field.turtle_mm.instance_count >= 30 and nf.citadel.drill_mm.instance_count >= 40 and nf.harbour.goose_mm.instance_count >= 30)
	T.check("northfront: the channel sail-through lane is clear", nf.field.lane_clear())
	# --- the shore map now covers the row (old map clamped at z -820 = open sea)
	await T._wait_for(func(): return Ocean._shore_row >= Ocean.SHORE_RES, 12.0)
	var sc: float = Ocean.shore_at(nf.citadel.global_position.x, nf.citadel.global_position.z)
	var sh: float = Ocean.shore_at(nf.harbour.global_position.x + 70.0, nf.harbour.global_position.z)
	T.check("northfront: ocean shore map covers the new row (calm swell at its islands)", Ocean.SHORE_HALF >= 1120.0 and sc < 0.2 and sh < 0.2, "citadel %.2f harbour %.2f" % [sc, sh])
	# --- LOCKED before landing at Fort Turtlebury
	nf.debug_lock()
	await T.frames(2)
	T.check("northfront: locked before the Fort Turtlebury landing (hidden, edge guarded)", not NF.is_open() and not nf.visible and Lev.outside(Vector3(0, 0, -900)) and Lev.outside(Vector3(-320, 0, -960)))
	var bi = w.battle_isle
	if lev != null:
		await _sail(T, Vector3(60, 0, -812), PI, 18.0)
		var tossed: bool = await _toss(T, lev)
		T.check("northfront: sailing north before the unlock still meets Grumbletide", tossed and b.global_position.z > -800.0, str(b.global_position))
		await T.idle()
	# --- UNLOCK: go ashore at Fort Turtlebury
	T.tp(bi.to_global(Vector3(bi.GATE_X + 6.0, bi.G + 0.4, -6.0)))
	var opened: bool = await T._wait_for(func(): return NF.is_open(), 6.0)
	T.check("northfront: going ashore at Fort Turtlebury sets north_front_open", opened)
	var rev: bool = await T._wait_for(func(): return not nf.reveal_busy and Game.lock_count == 0, 40.0)
	await T.idle()
	T.check("northfront: reveal cine plays and hands control back", opened and rev and nf.visible and Game.lock_count == 0 and not Game.hud.dialog_active, "busy=%s lock=%d" % [nf.reveal_busy, Game.lock_count])
	T.check("northfront: sea chart row + silhouettes return once open", Game.flag(NF.FLAG) and nf._sil_store.is_empty())
	# --- edges: open strip inside, Grumbletide everywhere else
	var inside := [Vector3(0, 0, -900), Vector3(-470, 0, -1110), Vector3(470, 0, -840), Vector3(0, 0, -1150)]
	var outside := [Vector3(0, 0, -1160), Vector3(-520, 0, -960), Vector3(520, 0, -960), Vector3(700, 0, -900), Vector3(-700, 0, -1000), Vector3(0, 0, 840 + Game.SOUTH), Vector3(840, 0, 0), Vector3(-840, 0, 0)]
	var bad: Array = []
	for q in inside:
		if Lev.outside(q):
			bad.append("in " + str(q))
	for q in outside:
		if not Lev.outside(q):
			bad.append("out " + str(q))
	T.check("northfront: leviathan edge opens the strip only (its outer edges + elsewhere still guarded)", bad.is_empty(), str(bad))
	if lev != null:
		await _sail(T, Vector3(0, 0, -790), PI, 18.0)
		var t0 := Game.now()
		var crossed: bool = await T._wait_for(func(): return b.global_position.z < -845.0 or lev.busy, 6.0)
		T.check("northfront: after the unlock Old Rudder sails north into the new row", crossed and not lev.busy and b.global_position.z < -845.0, "z=%.1f busy=%s (%.1fs)" % [b.global_position.z, lev.busy, Game.now() - t0])
		await T.frames(8)
		T.check("northfront: the new square is marked visited on the chart", Game.visited.has(Game.cell_of(b.global_position)) and Game.cell_of(b.global_position).y == -1, str(Game.cell_of(b.global_position)))
		# the strip's north edge
		await _sail(T, Vector3(0, 0, -1140), PI, 18.0)
		var t_n: bool = await _toss(T, lev)
		T.check("northfront: Grumbletide still guards the new row's north edge", t_n and not Lev.outside(b.global_position) and b.global_position.z > -480.0, str(b.global_position))
		await T.idle()
		# ...and its east edge
		await _sail(T, Vector3(500, 0, -960), PI * 0.5, 18.0)
		var t_e: bool = await _toss(T, lev)
		T.check("northfront: Grumbletide still guards the new row's east edge", t_e and absf(b.global_position.x) < 480.0, str(b.global_position))
		await T.idle()
		# the failsafe clamp (boat.gd) gives the open row room: -1280 there, -960 elsewhere
		lev.cool = 30.0
		await _sail(T, Vector3(0, 0, -1300), PI, 0.0)
		await T.frames(4)
		var zc: float = b.global_position.z
		b.global_position = Vector3(-700, b.global_position.y, -1300)
		await T.frames(4)
		var zc2: float = b.global_position.z
		b.global_position = Vector3(0, b.global_position.y, -900)
		await T.frames(2)
		lev.cool = 0.0
		T.check("northfront: boat failsafe clamp: -1280 in the open row, -960 beside it", absf(zc + 1280.0) < 1.0 and absf(zc2 + 960.0) < 1.0, "%.1f / %.1f" % [zc, zc2])
	# --- the battle simulates: flares, spells, charges, the siege
	var f = nf.field
	var s0: int = f.fx.shots
	var h0: int = f.fx.hits
	var c0: int = f.charges
	var b0: int = f.bonks
	var peak := 0
	for k in 360:
		f.tick(0.05, 50.0)
		peak = maxi(peak, f.fx.active_count())
	T.check("northfront: field battle runs (flares, bolts, charges, siege bonks; pooled)", f.fx.shots > s0 + 40 and f.fx.hits > h0 + 25 and f.charges > c0 and f.bonks > b0 + 1 and peak <= f.fx.np, "shots %d hits %d charges %d bonks %d peak %d" % [f.fx.shots - s0, f.fx.hits - h0, f.charges - c0, f.bonks - b0, peak])
	T.check("northfront: who's-winning board updates", f.board_score.text.contains("Shellguard") and f.winning() in ["tied", "Shellguard", "Armada"], f.board_score.text)
	for cc in [nf.citadel, nf.harbour]:
		var cs0: int = cc.fx.shots
		for k in 400:
			cc.tick(0.05, 50.0)
		T.check("northfront: %s fires its volleys" % cc.name, cc.fx.shots > cs0 + 3, "%d" % (cc.fx.shots - cs0))
	# --- the Peace Cannon (Wren fires it): a firework, both armies cheer
	T.near(f.cannon_node, Vector3(-2.0, 0.3, 1.5))
	await T.frames(2)
	var w0: int = f.wows
	f.cannon_cd = 0.0
	f.cannon_node.interact()
	for k in 120:
		f.tick(0.05, 30.0)
	T.check("northfront: the Peace Cannon fires a firework (Wren's Wows)", f.wows > w0 and f.cheer >= 0.0, "wows %d" % f.wows)
	# --- commanders
	var talks := [[f.npcs[0], "nf_met_pokes"], [f.npcs[1], "nf_met_honks"], [nf.citadel.npcs[0], "nf_met_marshal"], [nf.harbour.npcs[0], "nf_met_duchess"]]
	for tk in talks:
		T.near(tk[0], Vector3(0, 0.3, 1.6))
		await T.frames(2)
		T.check("northfront: %s chats" % tk[0].npc_name, await T.talk(tk[0]) and Game.flag(str(tk[1])))
	# --- chests: one per square, standing on solid ground, and they open
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	for id in [nf.citadel.CHEST_ID, f.CHEST_ID, nf.harbour.CHEST_ID]:
		var ch: Array = T.collect(nf, func(x): return x is PropsScript.Chest and x.id == id)
		var grounded := false
		if ch.size() == 1:
			var cp: Vector3 = (ch[0] as Node3D).global_position
			var q := PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.6, 1.8), cp + Vector3(0, -2.0, 1.8), 1)
			var q2 := PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.6, -1.8), cp + Vector3(0, -2.0, -1.8), 1)
			var q3 := PhysicsRayQueryParameters3D.create(cp + Vector3(1.8, 0.6, 0), cp + Vector3(1.8, -2.0, 0), 1)
			var q4 := PhysicsRayQueryParameters3D.create(cp + Vector3(-1.8, 0.6, 0), cp + Vector3(-1.8, -2.0, 0), 1)
			grounded = not space.intersect_ray(q).is_empty() or not space.intersect_ray(q2).is_empty() or not space.intersect_ray(q3).is_empty() or not space.intersect_ray(q4).is_empty()
			if not Game.flag(id):
				T.near(ch[0], Vector3(0, 0.4, 1.6))
				await T.frames(3)
				ch[0].interact()
				await T.idle()
		T.check("northfront: chest %s obtainable" % id, ch.size() == 1 and grounded and Game.flag(id), "found %d grounded %s" % [ch.size(), grounded])
	# --- perf sanity: few draw items per square, sleeping when far
	var counts: Array = []
	var over := false
	var ref := 0
	for x in T.collect(bi, func(x): return x is GeometryInstance3D and not (x is Label3D) and not _in_prop(x, bi)):
		ref += 1
	var budget := DRAW_BUDGET
	for cc in [nf.citadel, nf.field, nf.harbour]:
		var n := 0
		for x in T.collect(cc, func(x): return x is GeometryInstance3D and not (x is Label3D) and not _in_prop(x, cc)):
			n += 1
		counts.append(n)
		over = over or n > budget
	T.check("northfront: perf budget (each square <= %d mesh/multimesh items; Fort Turtlebury has %d)" % [budget, ref], not over, "%s vs fort %d" % [str(counts), ref])
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	var slept: bool = await T._wait_for(func(): return not nf.citadel.active and not nf.field.active and not nf.harbour.active, 4.0)
	var cam: Camera3D = T.player.get_viewport().get_camera_3d()
	T.check("northfront: squares sleep (no simulation) when the camera is far", slept, "cam %s, active %s %s %s, reveal_t %.1f" % [str(cam.global_position) if cam else "-", nf.citadel.active, nf.field.active, nf.harbour.active, nf.reveal_t])
	await T.idle()
