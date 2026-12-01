extends RefCounted
## Checks for Windmere's parkour town (windmere_parkour.gd + windmere_rooftops.gd).
## Driven from windmere_steps.gd (T = side_test):
##   await preload("res://scripts/windmere_parkour_steps.gd").run(T)
## What it guards:
##   * every recorded standable surface is really there (raycast), at its
##     height, with head room, and not buried in another building;
##   * reachability: every roof can be reached from the streets with the real
##     jump envelope (player.gd: jump 1.74 m up, ~3-5 m across; drops are free),
##     springy awnings, and short climbs; the sky bridges carry a rooftop
##     route from the Market Ward to the cathedral summit;
##   * real moves: Wren actually jumps roof-to-roof with the stick, and an
##     awning bounces her high;
##   * rooftop rubies sit on surfaces, the rooftop folk stand on roofs and
##     talk, and the secret chests open.

const City = preload("res://scripts/windmere_city.gd")
const PK = preload("res://scripts/windmere_parkour.gd")
const Routes = preload("res://scripts/windmere_routes.gd")

static func _ray(T, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [T.player.get_rid()]
	return T.player.get_world_3d().direct_space_state.intersect_ray(q)


## distance in xz from point q to plat rect (0 inside)
static func _to_rect(q: Vector3, pl: Dictionary) -> float:
	var c: Vector3 = pl["top"]
	var yaw: float = pl["yaw"]
	var hv: Vector2 = pl["half"]
	var d := q - c
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	var dx := maxf(0.0, absf(d.dot(ax)) - hv.x)
	var dz := maxf(0.0, absf(d.dot(az)) - hv.y)
	return Vector2(dx, dz).length()


## edge-to-edge gap between two plat rects (approx: sampled corners + centres)
static func _gap(a: Dictionary, b: Dictionary) -> float:
	var best := _to_rect(b["top"], a)
	for pts in [_corners(b), _edges(b)]:
		for q in pts:
			best = minf(best, _to_rect(q, a))
	for pts in [_corners(a), _edges(a)]:
		for q in pts:
			best = minf(best, _to_rect(q, b))
	return best


static func _corners(pl: Dictionary) -> Array:
	var c: Vector3 = pl["top"]
	var yaw: float = pl["yaw"]
	var hv: Vector2 = pl["half"]
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	return [c + ax * hv.x + az * hv.y, c - ax * hv.x + az * hv.y, c + ax * hv.x - az * hv.y, c - ax * hv.x - az * hv.y]


static func _edges(pl: Dictionary) -> Array:
	var c: Vector3 = pl["top"]
	var yaw: float = pl["yaw"]
	var hv: Vector2 = pl["half"]
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	return [c + ax * hv.x, c - ax * hv.x, c + az * hv.y, c - az * hv.y]


static func ward_of(p: Vector3) -> int:
	return Routes.ward_of(p)


static func run(T) -> void:
	var wm = T.world.windmere
	var pk = wm.city.parkour if wm and wm.city else null
	var rt = wm.rooftops if wm else null
	T.check("parkour town: built (plats, bouncers, rubies, folk, bridges)", pk != null and rt != null and pk.plats.size() > 120 and pk.bouncers.size() > 25 and pk.rubies.size() > 60 and pk.folk.size() == 4 and pk.bridge_decks.size() > PK.BRIDGES.size(), "plats %d bouncers %d rubies %d folk %d bridges %d" % ([pk.plats.size(), pk.bouncers.size(), pk.rubies.size(), pk.folk.size(), pk.bridge_decks.size()] if pk else [0, 0, 0, 0, 0]))
	if pk == null or rt == null:
		return
	var kinds := {}
	for pl in pk.plats:
		kinds[pl["kind"]] = int(kinds.get(pl["kind"], 0)) + 1
	print("      parkour plats: ", kinds, "  slots: ", pk.slots.size())
	T.player.invuln = 999.0
	T.main.time_of_day = 11.0
	# --- every surface is really there, at its height, with head room
	var bad := ""
	var nb := 0
	for pl in pk.plats:
		var top: Vector3 = wm.to_global(pl["top"])
		var hit := _ray(T, top + Vector3(0, 2.2, 0), top - Vector3(0, 0.6, 0))
		var kind: String = pl["kind"]
		var tol := 1.2 if kind == "gable" else 0.3
		var ok: bool = not hit.is_empty() and absf(float(hit.position.y) - top.y) < tol
		if ok and kind != "gable":
			var up := _ray(T, top + Vector3(0, 0.15, 0), top + Vector3(0, 1.9, 0))
			if not up.is_empty():
				ok = false
		if not ok:
			nb += 1
			if bad.length() < 600:
				bad += " %s@%s:%s" % [kind, str(Vector3i(pl["top"])), ("%.2f" % float(hit.position.y - top.y)) if not hit.is_empty() else "none"]
				if not hit.is_empty():
					bad += "(%s)" % str(hit.collider.name)
	T.check("parkour town: every roof / ledge / bridge is solid at its height with head room", nb == 0, "%d bad:%s" % [nb, bad])
	# --- reachability with the real jump envelope
	var all := Routes.reach(pk, "climb", [0, 1, 2, 3])
	var jump := Routes.reach(pk, "jump", [0, 1, 2, 3])
	var n: int = pk.plats.size()
	var na := 0
	var nj := 0
	var miss := ""
	for i in n:
		if all.has(i):
			na += 1
		elif miss.length() < 400:
			miss += " %s@%s" % [pk.plats[i]["kind"], str(Vector3i(pk.plats[i]["top"]))]
		if jump.has(i):
			nj += 1
	print("      reach: %d/%d with climbing, %d/%d with jumps + bounces only" % [na, n, nj, n])
	T.check("parkour town: every surface reachable (jumps, bounces, short climbs)", na == n, miss)
	T.check("parkour town: most roofs reachable with NO climbing (>= 80%)", nj >= int(n * 0.8), "%d/%d" % [nj, n])
	# the rooftop route: from the Market Ward street up to the summit by roofs + sky bridges only
	var route: Array = Routes.summit_route(pk, wm.spot("square"))
	var via := {}
	for i in route:
		via[pk.plats[i]["kind"]] = true
	print("      summit route: %d hops via %s" % [route.size(), str(via.keys())])
	if route.is_empty():
		var er := Routes.reach(pk, "easy", [0], false)
		var kinds_k := {}
		for i in er:
			if i >= 0:
				var key := "%s%d" % [pk.plats[i]["kind"], int(pk.plats[i]["k"])]
				kinds_k[key] = int(kinds_k.get(key, 0)) + 1
		print("      easy reach from the Market Ward street (no street hops): ", kinds_k)
		for kk in 3:
			printraw("      ward %d: " % kk)
			for sl in pk.slots:
				if int(sl["k"]) == kk:
					printraw("%d:%.1f%s%s " % [int(sl["a"]), float(sl["h"]), "*" if sl["fixed"] else "", str(sl["style"]).substr(0, 1)])
			print("")
		var r2 := ""
		for i in er:
			if i >= 0 and int(pk.plats[i]["k"]) >= 1:
				r2 += " %s%d@%d" % [pk.plats[i]["kind"], int(pk.plats[i]["k"]), int(rad_to_deg(atan2((pk.plats[i]["top"] as Vector3).z - City.CC.z, (pk.plats[i]["top"] as Vector3).x - City.CC.x)) + 360) % 360]
		print("      upper reached:", r2)
		for st in pk.plats:
			if st["kind"] == "step" and int(st["k"]) == 3:
				var bestg := INF
				var bdy := 0.0
				var bk := ""
				for q in pk.plats:
					if q == st or q["kind"] == "step":
						continue
					var gg := Routes.gap(q, st)
					if gg < bestg:
						bestg = gg
						bdy = (st["top"] as Vector3).y - (q["top"] as Vector3).y
						bk = q["kind"]
				print("      summit step %s: nearest %s gap %.2f dy %.2f" % [str(Vector3i(st["top"])), bk, bestg, bdy])
				for qi in pk.plats.size():
					var q: Dictionary = pk.plats[qi]
					if q["kind"] == "bridge" and Routes.gap(q, st) < 0.5:
						print("        bridge %d %s reached %s edge %s" % [qi, str(Vector3i(q["top"])), str(er.has(qi)), str(Routes.edge(q, st, "easy"))])
	T.check("parkour town: an EASY rooftop route runs from Gull Square to the cathedral summit", route.size() > 5, str(route.size()))
	# --- the sky bridges: a solid deck all the way across
	var bridge_bad := ""
	for bd in pk.bridge_decks:
		var a: Vector3 = wm.to_global(bd[0])
		var b: Vector3 = wm.to_global(bd[1])
		for i in 9:
			var q := a.lerp(b, (i + 0.5) / 9.0)
			var hit := _ray(T, q + Vector3(0, 1.5, 0), q - Vector3(0, 1.0, 0))
			if hit.is_empty() or absf(float(hit.position.y) - q.y) > 0.2:
				bridge_bad += " %s@%d" % [str(Vector3i(bd[0])), i]
				break
	T.check("sky bridges: solid decks from ward to ward", bridge_bad == "", bridge_bad)
	# --- rubies sit just above a surface (not floating, not buried)
	var rb := ""
	for r in rt.ruby_list:
		var rp: Vector3 = wm.to_global(r[0])
		var hit := _ray(T, rp + Vector3(0, 0.1, 0), rp - Vector3(0, 2.0, 0))
		if hit.is_empty() or rp.y - float(hit.position.y) > 1.3 or rp.y - float(hit.position.y) < 0.2:
			if rb.length() < 300:
				rb += " %s" % str(Vector3i(r[0]))
	T.check("rooftop rubies: every one sits over a roof", rb == "", rb)
	# --- a real awning bounce
	var bo: Dictionary = {}
	for b in pk.bouncers:
		if float(b["v"]) >= 17.0 and ward_of(b["c"]) == 0:
			bo = b
			break
	var bc: Vector3 = wm.to_global(bo["c"])
	T.tp(bc + Vector3(0, 3.5, 0))
	var b0: int = rt.bounces
	var peak := -999.0
	var bounced := false
	for i in 150:
		await T.get_tree().physics_frame
		if rt.bounces > b0:
			bounced = true
		if bounced:
			peak = maxf(peak, T.player.global_position.y)
			if T.player.is_on_floor():
				break
	T.check("awnings: dropping onto one BOINGS Wren high (> 4.5 m up)", bounced and peak > bc.y + 4.5, "bounced %s peak %.2f vs %.2f" % [str(bounced), peak, bc.y])
	# --- real roof-to-roof jumps with the stick
	var pairs := _jump_pairs(pk)
	var jumped := 0
	var jtxt := ""
	for pr in pairs:
		var res: String = await _do_jump(T, wm, pr[0], pr[1])
		if res == "":
			jumped += 1
		else:
			jtxt += " " + res
	print("      roof jumps: %d/%d %s" % [jumped, pairs.size(), jtxt])
	T.check("roof hops: Wren jumps from roof to roof with the stick (%d tried)" % pairs.size(), pairs.size() >= 3 and jumped >= pairs.size() - 1, "%d/%d%s" % [jumped, pairs.size(), jtxt])
	# --- rooftop folk: on their roofs, and chatty
	for who in ["pigeon", "sunbather", "sweep", "kite"]:
		var npc = rt.folk.get(who)
		if npc == null:
			T.check("rooftop folk: %s" % who, false, "missing")
			continue
		var gp: Vector3 = npc.global_position
		var hit := _ray(T, gp + Vector3(0, 1.2, 0), gp - Vector3(0, 1.0, 0))
		var on_roof: bool = not hit.is_empty() and absf(float(hit.position.y) - gp.y) < 0.4 and gp.y > wm.global_position.y + City.top_y(ward_of(wm.to_local(gp))) + 3.0
		T.near(npc)
		await T.frames(2)
		var g0 := Game.glass
		var talked: bool = await T.talk(npc)
		T.check("rooftop folk: %s stands up high and talks (+10 first time)" % who, on_roof and talked and Game.flag("wm_roof_" + who) and Game.glass >= g0 + 10, "roof %s talked %s glass %d" % [str(on_roof), str(talked), Game.glass - g0])
	# --- secret chests
	for ch in rt.chests:
		var c: Node3D = ch
		var gy := _ray(T, c.global_position + Vector3(0, 0.3, 0), c.global_position - Vector3(0, 0.6, 0))
		T.tp(c.global_position + c.global_basis.z * 1.3 + Vector3(0, 0.5, 0))
		await T.frames(3)
		var g1 := Game.glass
		c.interact()
		await T.wait(0.6)
		await T.idle()
		T.check("rooftop secret: %s opens (+rubies) on solid ground" % c.get("id"), Game.glass > g1 and not gy.is_empty())
	# --- zip lines: roof -> hay mound, and Wren ends up on her feet
	var fun = wm.fun
	for zs in rt.zip_spots:
		var z0: int = rt.zipped
		T.tp(zs.global_position + Vector3(0, 0.4, 0))
		await T.frames(3)
		zs.interact()
		var rode: bool = await T._wait_for(func(): return not fun.is_riding(), 10.0)
		await T.wait(1.0)
		var hit := _ray(T, T.player.global_position + Vector3(0, 0.5, 0), T.player.global_position - Vector3(0, 3.0, 0))
		T.check("zip line: rides down and lands softly (%s)" % str(Vector3i(zs.position)), rode and rt.zipped == z0 + 1 and T.player.state == "normal" and not hit.is_empty() and T.player.global_position.y < zs.global_position.y - 8.0, "%s y %.1f" % [str(rode), T.player.global_position.y])
	# --- the giant windmill: ride a sail up and over onto the cap deck
	T.tp(wm.sail_spot.global_position + Vector3(0, 0.4, 0))
	await T.frames(3)
	wm.sail_spot.interact()
	var sailed: bool = await T._wait_for(func(): return not fun.is_riding(), 8.0)
	await T.wait(0.8)
	var cap_y: float = wm.to_global(wm.mill_cap).y
	T.check("windmill: ride a sail onto the cap deck", sailed and Game.flag("wm_sail_ride") and absf(T.player.global_position.y - cap_y) < 0.8 and T.player.is_on_floor(), "y %.2f vs cap %.2f" % [T.player.global_position.y, cap_y])
	# --- updraft vents lift a glider
	var G = load("res://scripts/glider.gd")
	var lifts := ""
	T.main.time_of_day = 12.0
	for v in pk.vents:
		var gv: Vector3 = wm.to_global(v) + Vector3(0, 12.0, 0)
		if G.lift_at(gv) < 3.0:
			lifts += " %s:%.1f" % [str(Vector3i(v)), G.lift_at(gv)]
	T.check("updraft vents: a thermal over each (glider)", pk.vents.size() >= 3 and lifts == "", lifts)
	# --- the Sky Road Dash: start it, fly through every ring, finish on the summit
	var dash = wm.dash
	T.tp(dash.spot.global_position + Vector3(0, 0.4, 0))
	await T.frames(2)
	dash.spot.interact()
	await T.frames(2)
	T.check("sky road dash: starts with a ring route to the summit", dash.running and dash.rings.size() >= 6, "rings %d par %.0f" % [dash.rings.size(), dash.par])
	print("      dash: %d rings, par %.0f s, route %d hops" % [dash.rings.size(), dash.par, dash.route.size()])
	var g2 := Game.glass
	for i in dash.rings.size():
		T.tp(wm.to_global(dash.rings[i]) - Vector3(0, 0.9, 0))
		await T.frames(3)
	await T.wait(0.5)
	await T.idle()
	T.check("sky road dash: through every ring -> finished, rewarded, best time kept", dash.finished == 1 and not dash.running and Game.flag("wm_dash_done") and Game.glass >= g2 + 30 and float(Game.flags.get("wm_dash_best", 0.0)) > 0.0, "finished %d glass +%d" % [dash.finished, Game.glass - g2])
	# --- the dash route, hop by hop, with the real controls (every jump gap)
	var hops := 0
	var hops_ok := 0
	var htxt := ""
	for i in range(1, dash.route.size()):
		var pa: Dictionary = pk.plats[dash.route[i - 1]]
		var pb: Dictionary = pk.plats[dash.route[i]]
		if Routes.gap(pa, pb) < 0.4 or pa["kind"] == "gable" or pb["kind"] == "gable":
			continue
		hops += 1
		var res: String = await _do_jump(T, wm, pa, pb)
		if res == "":
			hops_ok += 1
		else:
			htxt += " " + res
	print("      dash hops: %d/%d %s" % [hops_ok, hops, htxt])
	T.check("sky road dash: Wren makes the route's jumps with the stick (%d hops)" % hops, hops > 0 and hops_ok >= int(ceil(hops * 0.85)), "%d/%d%s" % [hops_ok, hops, htxt])
	# --- collect a ruby by walking into it
	var r0: Array = rt.ruby_list[0]
	var got0: int = rt.ruby_got
	T.tp(wm.to_global(r0[0]) - Vector3(0, 0.45, 0))
	await T.frames(4)
	T.check("rooftop rubies: walk into one to collect it", rt.ruby_got == got0 + 1)
	T.player.invuln = 0.0


## A few neighbouring Market Ward decks with a real gap to hop.
static func _jump_pairs(pk) -> Array:
	var out: Array = []
	var decks: Array = pk.plats.filter(func(p): return p["kind"] == "deck" and (p["half"] as Vector2).x > 2.5)
	for i in decks.size():
		for j in decks.size():
			if i == j or out.size() >= 4:
				continue
			var a: Dictionary = decks[i]
			var b: Dictionary = decks[j]
			var dy: float = (b["top"] as Vector3).y - (a["top"] as Vector3).y
			var g := _gap(a, b)
			if g > 0.3 and g < 2.2 and dy > -1.2 and dy < 0.8:
				var dup := false
				for o in out:
					if o[0] == a or o[1] == a:
						dup = true
				if not dup:
					out.append([a, b])
	return out


static func _do_jump(T, wm, a: Dictionary, b: Dictionary) -> String:
	var ac: Vector3 = wm.to_global(a["top"])
	var bcv: Vector3 = wm.to_global(b["top"])
	var d := bcv - ac
	d.y = 0
	d = d.normalized()
	var yaw := atan2(-d.x, -d.z)
	var p = T.player
	var g := Routes.gap(a, b)
	var run := g > 1.8
	for act in ["move_forward", "move_back", "move_left", "move_right", "sprint", "crouch", "jump"]:
		Input.action_release(act)
	# start a short run-up back from A's edge (or A's centre if A is small)
	var e := _edge_dist(a["top"], a, b["top"])
	T.tp(wm.to_global((a["top"] as Vector3) + d * maxf(0.0, e - (2.2 if run else 1.4))) + Vector3(0, 0.4, 0))
	Game.stamina = 100.0
	Game.exhausted = false
	for i in 25:
		Game.rig.yaw = yaw
		await T.get_tree().physics_frame
	Game.clear_buffer()
	Input.action_press("move_forward")
	if run:
		Input.action_press("sprint")
	var jumped := false
	var landed := false
	var peak := -99.0
	var jf := -1
	for i in 220:
		Game.rig.yaw = yaw
		await T.get_tree().physics_frame
		var lp: Vector3 = wm.to_local(p.global_position)
		if not jumped and _edge_dist(lp, a, b["top"]) < 0.35:
			Input.action_press("jump")
			jumped = true
			jf = i
		elif jumped and i > jf + 10:
			Input.action_release("jump")
		# over the target and coming down: let go of the stick
		if jumped and p.velocity.y < 0.0 and Routes.to_rect(lp, b) <= 0.0:
			Input.action_release("move_forward")
			Input.action_release("sprint")
		peak = maxf(peak, p.global_position.y)
		if jumped and i > jf + 4 and p.is_on_floor() and p.velocity.y <= 0.1:
			landed = true
			break
	for act in ["move_forward", "sprint", "jump"]:
		Input.action_release(act)
	var lp2: Vector3 = wm.to_local(p.global_position)
	var low := minf((a["top"] as Vector3).y, (b["top"] as Vector3).y)
	if landed and ((Routes.to_rect(lp2, b) < 0.3 and absf(lp2.y - (b["top"] as Vector3).y) < 0.5) or lp2.y > low - 0.6):
		return ""
	return "[%s->%s gap %.1f jumped@%d peak+%.1f landed %s at %s]" % [str(Vector3i(a["top"])), str(Vector3i(b["top"])), g, jf, peak - ac.y, str(landed), str(Vector3i(lp2))]


## how far she is from leaving rect a toward point `to`
static func _edge_dist(lp: Vector3, a: Dictionary, to: Vector3) -> float:
	var c: Vector3 = a["top"]
	var d := to - c
	d.y = 0
	d = d.normalized()
	# step along d until outside the rect
	for i in 80:
		var q := lp + d * (i * 0.1)
		if _to_rect(q, a) > 0.0:
			return i * 0.1
	return 8.0
