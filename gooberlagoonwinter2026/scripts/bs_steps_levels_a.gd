extends RefCounted
## LEVELS-A tests (M1 Slop Beach -> Sogsworth, M2 The Abyss Trench).
## For each mission:
##   - it builds through bs_main, title set, events sorted with known types, boss + end last,
##     checkpoints about every minute, every letter gun placed (M1: all six)
##   - a geometry scan along the route: every pit is jumpable (or underwater), every step
##     up is jumpable (or underwater), no huge free-falls in air
##   - a bot run: hold right + fire, jump at gaps/steps, swim in water; cheats only to
##     clear lock arenas and the boss. It must reach the mission end with no long stall.
##   - screenshots along the way with --bsshot (names "la_m1_..." / "la_m2_...").
## Filter: -- --steps=levels_a   (env LA_ONLY=1 or 2 runs one mission)

const STEP := 0.25
const JUMP_UP := 2.2
const MAX_GAP := 4.0
const SHOTS := {
	1: [8.0, 40.0, 92.0, 104.0, 166.0, 190.0, 214.0, 236.0, 252.0, 304.0, 345.0, 372.0, 400.0, 425.0, 470.0, 530.0, 556.0, 580.0, 630.0, 684.0, 700.0, 716.0, 740.0, 790.0, 800.0, 850.0, 905.0, 960.0],
	2: [6.0, 16.0, 30.0, 60.0, 120.0, 175.0, 230.0, 250.0, 276.0, 290.0, 345.0, 358.0, 380.0, 400.0, 430.0, 486.0, 500.0, 520.0, 560.0, 572.0, 584.0, 594.0, 606.0, 650.0],
}


static func run(t) -> void:
	var only := OS.get_environment("LA_ONLY")
	for idx in [1, 2]:
		if only != "" and only != str(idx):
			continue
		await _mission(t, idx)


static func _mission(t, idx: int) -> void:
	var main: Node = t.main
	var tag := "M%d" % idx
	await t.start(1, "easy", idx)
	var m: Node = main.mission
	t.ok(m != null and str(m.get_script().resource_path).ends_with("bs_m%d.gd" % idx), "%s: bs_m%d.gd builds and runs" % [tag, idx])
	if m == null:
		return
	t.ok(str(m.title) != "" and str(m.subtitle) != "", "%s: title '%s' / '%s'" % [tag, m.title, m.subtitle])
	# ---------------------------------------------------------- events
	var evs: Array = m.events
	var sorted := true
	var known := ["wave", "lock", "vehicle", "crate", "captive", "checkpoint", "medium", "cam", "boss", "say", "call", "end"]
	var bad := []
	var cps := 0
	var boss_x := -1.0
	var end_x := -1.0
	var last := -1e9
	for e in evs:
		var x := float(e.get("x", 0.0))
		if x < last:
			sorted = false
		last = x
		var ty := str(e.get("type", ""))
		if not known.has(ty):
			bad.append(ty)
		if ty == "checkpoint":
			cps += 1
		if ty == "boss":
			boss_x = x
		if ty == "end":
			end_x = x
		if ty == "say":
			t.ok(str(e.get("text", "")).length() <= 90, "%s: bark short enough: %s" % [tag, e.get("text", "")])
	t.ok(sorted, "%s: events sorted by x (%d events)" % [tag, evs.size()])
	t.ok(bad.is_empty(), "%s: all event types known %s" % [tag, str(bad)])
	t.ok(boss_x > 0.0 and end_x > boss_x, "%s: boss at %.0f then end at %.0f" % [tag, boss_x, end_x])
	t.ok(cps >= int(end_x / 140.0), "%s: %d checkpoints over %.0f m" % [tag, cps, end_x])
	var got := {}
	for it in m.items:
		got[str(it[0])] = true
	var guns := ["heavy", "flame", "laser", "rocket", "spread", "goo"]
	var missing := []
	for g in guns:
		if not got.has(g):
			missing.append(g)
	t.ok(missing.is_empty(), "%s: every letter gun placed (missing %s)" % [tag, str(missing)])
	# ---------------------------------------------------------- geometry scan
	var scan := _scan(m, m.spawn.x, end_x + 4.0, m.spawn.y)
	var probs: Array = scan["problems"]
	for pr in probs:
		t.ok(false, "%s: route problem: %s" % [tag, pr])
	t.ok(probs.is_empty(), "%s: route scan %.0f..%.0f: pits jumpable, steps climbable (%d gaps checked)" % [tag, m.spawn.x, end_x, int(scan["gaps"])])
	# ---------------------------------------------------------- playground: toys, routes, secrets, aerial, grottos
	_toys_check(t, m, scan, tag)
	# ---------------------------------------------------------- bot run
	await _bot(t, m, scan, tag, idx, end_x)


## Walks the route at the plane z = 0 following the floor (solids only, crates ignored).
static func _scan(m: Node, x0: float, x1: float, y0: float) -> Dictionary:
	var space := (m as Node3D).get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for c in m.get_tree().get_nodes_in_group("bs_crate"):
		var b = c.get("body")
		if b is StaticBody3D:
			ex.append((b as StaticBody3D).get_rid())
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.exclude = ex
	var pq := PhysicsPointQueryParameters3D.new()
	pq.collision_mask = 1
	pq.exclude = ex
	var floor := {}
	var probs: Array = []
	var cur := y0
	var gap_from := -1.0
	var gaps := 0
	var x := x0
	var k := 0
	while x <= x1:
		var wet := str(m.medium_at(Vector3(x, cur + 1.0, 0))) == "water"
		pq.position = Vector3(x, cur + JUMP_UP + 0.1, 0)
		var blocked := not space.intersect_point(pq, 4).is_empty()
		if blocked and wet:
			q.from = Vector3(x, cur + 40.0, 0)
			q.to = Vector3(x, cur - 1.0, 0)
			var ht := space.intersect_ray(q)
			if not ht.is_empty():
				var top := (ht["position"] as Vector3).y
				if top - cur > JUMP_UP and str(m.medium_at(Vector3(x, top + 1.3, 0))) != "water" and not (probs.size() > 0 and str(probs[-1]).begins_with("can't swim over") and absf(x - float(str(probs[-1]).get_slice("x=", 1).to_float())) < 6.0):
					probs.append("can't swim over the wall at x=%.1f (top %.1f, swim cap below it)" % [x, top])
		if blocked and not wet:
			probs.append("wall too tall at x=%.1f (floor %.1f)" % [x, cur])
			# climb on: find the top so the scan can continue
			q.from = Vector3(x, cur + 40.0, 0)
			q.to = Vector3(x, cur - 1.0, 0)
			var hh := space.intersect_ray(q)
			if not hh.is_empty():
				cur = (hh["position"] as Vector3).y
		q.from = Vector3(x, cur + (JUMP_UP if not wet else 14.0), 0)
		q.to = Vector3(x, cur - 60.0, 0)
		var h := space.intersect_ray(q)
		if h.is_empty():
			if gap_from < 0.0:
				gap_from = x
			floor[k] = null
		else:
			var y := (h["position"] as Vector3).y
			if gap_from >= 0.0:
				var w := x - gap_from
				gaps += 1
				var wet_gap := str(m.medium_at(Vector3(gap_from + w * 0.5, cur - 1.0, 0))) == "water"
				if w > MAX_GAP and not wet_gap:
					probs.append("pit %.1f m wide at x=%.1f" % [w, gap_from])
				gap_from = -1.0
			if cur - y > 11.0 and not wet:
				probs.append("drop of %.1f m in air at x=%.1f" % [cur - y, x])
			cur = y
			floor[k] = y
		x += STEP
		k += 1
	if gap_from >= 0.0:
		probs.append("route ends in a hole at x=%.1f" % gap_from)
	return {"floor": floor, "problems": probs, "gaps": gaps, "x0": x0}


static func _floor_at(scan: Dictionary, x: float):
	var k := int(round((x - float(scan["x0"])) / STEP))
	return (scan["floor"] as Dictionary).get(k, null)


static func _bot(t, m: Node, scan: Dictionary, tag: String, idx: int, end_x: float) -> void:
	var main: Node = t.main
	main.god = true
	var p: Node3D = t.player(0)
	var from := OS.get_environment("LA_FROM")
	if from != "":
		# debug: start the bot further along (skips the events before it)
		var fx := float(from)
		while m.ev_i < m.events.size() and float(m.events[m.ev_i].get("x", 0.0)) < fx + 12.0:
			m.ev_i += 1
		var fy = _floor_at(scan, fx)
		t.put(0, Vector3(fx, (float(fy) if fy != null else 0.0) + 0.5, 0))
		main.cam.reset(p.global_position)
		await t.wait_phys(5)
	t.hold(0, "right", true)
	var shots: Array = SHOTS.get(idx, []).duplicate()
	var best := p.global_position.x
	var stall := 0
	var worst_stall := 0
	var stuck_at := -1.0
	var falls := 0
	var hp0 := int(p.hp)
	var jump_cd := 0
	var frames := 0
	var boss_seen := false
	var max_frames := 60 * 60 * 5
	var cheat_cd := 0
	var flood_seen := false
	while frames < max_frames and str(main.state) == "playing":
		frames += 1
		await t.wait_phys(1)
		if not is_instance_valid(p):
			break
		var px := p.global_position.x
		# falls (god ignores hits, but falling off screen still costs a heart)
		if int(p.hp) < hp0:
			falls += 1
			print("  [%s] fell near x=%.1f" % [tag, px])
		hp0 = int(p.hp)
		if int(p.hp) <= 1:
			p.hp = p.max_hp
			hp0 = int(p.hp)
		if px > best + 0.3:
			best = px
			stall = 0
		else:
			stall += 1
		# lock arenas / boss: clear them (cheat), the route test is about geometry
		var locked := bool(main.cam.get("locked"))
		if m.boss != null and is_instance_valid(m.boss):
			boss_seen = true
		if locked:
			stall = 0
			cheat_cd -= 1
			if cheat_cd <= 0:
				cheat_cd = 20
				for e in m.get_tree().get_nodes_in_group("bs_enemy"):
					if is_instance_valid(e) and e.has_method("bs_hit") and not e.is_in_group("bs_boss"):
						e.bs_hit(999.0, (e as Node3D).global_position, "test", p)
				if m.boss != null and is_instance_valid(m.boss) and m.boss.has_method("damage") and bool(m.boss.get("alive")):
					m.boss.damage(60.0)
		elif m.get("boss_done") == false and m.boss != null and not is_instance_valid(m.boss):
			pass
		worst_stall = maxi(worst_stall, stall)
		if stall == 300:
			print("  [%s] stalled 5 s at x=%.1f y=%.1f medium=%s" % [tag, px, p.global_position.y, p.get("medium")])
		if frames % 600 == 0:
			print("  [%s] f%d x=%.1f y=%.1f locked=%s foes=%d sched=%d cam=%s ev=%d/%d lock=%.0f..%.0f rect=%s boss=%s" % [tag, frames, px, p.global_position.y, locked, m.live_foes(), m.pending_spawns(), main.cam.mode, m.ev_i, m.events.size(), main.cam.lock_x0, main.cam.lock_x1, str(main.screen_rect()), (str(m.boss.get("state")) + " hp " + str(m.boss.get("hp"))) if m.boss != null and is_instance_valid(m.boss) else "none/" + str(m.boss_done)])
		if stall > 60 * 12:
			stuck_at = px
			break
		# screenshots
		if not shots.is_empty() and px >= float(shots[0]):
			var sx := float(shots.pop_front())
			print("  [%s] shot %.0f: hero (%.1f, %.1f) medium %s, view %s zoom %.2f" % [tag, sx, px, p.global_position.y, p.get("medium"), str(main.screen_rect()), float(main.cam.get("zoom_now")) if main.cam.get("zoom_now") != null else 1.0])
			if OS.get_environment("LA_PROBE") != "" and sx >= 500.0 and sx < 501.0:
				_probe(m, p)
			if bool(t.get("shooting")):
				await t.shot("la_m%d_%04d" % [idx, int(sx)])
			if OS.get_environment("LA_PROBE") != "":
				var hid := []
				for n in m.get_children():
					if n is GeometryInstance3D and str(n.name).begins_with(OS.get_environment("LA_PROBE")):
						n.visible = false
						hid.append(n)
				await t.shot("la_m%d_%04d_probe" % [idx, int(sx)])
				for n in hid:
					n.visible = true
		# set-piece check: the atrium flood rises during its lock, heroes can swim in it
		if m.get("_flood_h") != null and float(m.get("_flood_h")) > 3.0 and not flood_seen:
			flood_seen = true
			print("  [%s] flood at %.1f m, hero medium %s" % [tag, float(m.get("_flood_h")), p.get("medium")])
			if bool(t.get("shooting")):
				await t.shot("la_m%d_flood" % idx)
		# mash fire (the pistol isn't automatic: holding only fires the first shot)
		if frames % 8 == 0:
			t.press(0, "fire", 3)
		# jump logic
		jump_cd -= 1
		var wet := str(p.get("medium")) == "water"
		if wet:
			if jump_cd <= 0:
				t.press(0, "jump", 3)
				jump_cd = 14 if stall < 30 else 7
			continue
		var on_g := bool(p.get("on_ground"))
		var cur = _floor_at(scan, px)
		var need := false
		for d in [0.3, 0.5, 0.7, 0.9, 1.1]:
			var fa = _floor_at(scan, px + d)
			if (fa == null and d <= 0.7) or (fa != null and cur != null and float(fa) > float(cur) + 0.45):
				need = true
				break
		if stall > 40:
			need = true
		if need and on_g and jump_cd <= 0:
			t.press(0, "jump", 26)
			jump_cd = 22
	t.hold(0, "right", false)
	t.hold(0, "fire", false)
	if str(main.state) == "playing" and stuck_at < 0.0:
		stuck_at = p.global_position.x
	print("  [%s] bot: frames %d, best x %.1f, worst stall %.1f s, falls %d, state %s" % [tag, frames, best, worst_stall / 60.0, falls, main.state])
	t.ok(boss_seen, "%s: the boss (or its stand-in) spawned" % tag)
	t.ok(str(main.state) == "clear", "%s: bot reached the mission end (stuck at x=%.1f)" % [tag, stuck_at])
	t.ok(falls <= 1, "%s: bot fell %d times" % [tag, falls])
	if idx == 1:
		t.ok(flood_seen, "%s: the Grand Atrium floods during its fight" % tag)
	main.god = false


## ---------------------------------------------------------------- playground checks
## Every toy and route surface is reachable from the main path (a reach graph using the
## hero's jump: 2.4 m up / ~4.5 m across, springs/goo/mushrooms/updrafts launch, swings,
## zip lines and chains carry), every placed item is on something reachable, optional
## routes end over solid main floor (they rejoin), and nothing optional hangs over a pit
## without a bounce-goo net.
const JUMP_H := 2.4
const JUMP_X := 4.5


static func _toys_check(t, m: Node, scan: Dictionary, tag: String) -> void:
	if m.get("surfs") == null:
		return
	var surfs: Array = m.surfs
	var toys: Array = m.toys
	var routes: Array = m.routes
	var n_split := 0
	var n_secret := 0
	for r in routes:
		if bool(r["secret"]):
			n_secret += 1
		else:
			n_split += 1
	t.ok(n_split >= 2, "%s: %d split routes (high/low)" % [tag, n_split])
	t.ok(n_secret >= 2, "%s: %d tough optional secret jumps" % [tag, n_secret])
	var kinds := {}
	for y in toys:
		kinds[str(y["kind"])] = true
	for s in surfs:
		kinds[str(s[3])] = true
	t.ok(kinds.size() >= 6, "%s: playground variety %s" % [tag, str(kinds.keys())])
	# ---- reach graph
	var s_ok := []
	s_ok.resize(surfs.size())
	s_ok.fill(false)
	var y_ok := []
	y_ok.resize(toys.size())
	y_ok.fill(false)
	var changed := true
	var guard := 0
	while changed and guard < 60:
		changed = false
		guard += 1
		# stands = main floor (implicit) + reachable surfaces (risers count at their top)
		var stands: Array = []
		for i in surfs.size():
			if s_ok[i]:
				var s: Array = surfs[i]
				stands.append([float(s[0]), float(s[1]), float(s[2]) + float(s[4])])
		# launches/hangs = apex boxes: [x0, x1, y_max, kind]
		var outs: Array = []
		for j in toys.size():
			var y: Dictionary = toys[j]
			var k := str(y["kind"])
			if not y_ok[j]:
				var ent := _toy_entry(m, scan, y, stands, toys, y_ok)
				if ent:
					y_ok[j] = true
					changed = true
			if y_ok[j]:
				match k:
					"spring", "mushroom", "goo", "updraft":
						outs.append([float(y["x"]) - 6.0, float(y["x"]) + 6.0, float(y["y"]) + float(y["h"])])
					"swing":
						outs.append([float(y["x"]) - 8.0, float(y["x"]) + 8.0, float(y["y"]) + 1.5])
					"zip":
						outs.append([float(y["x1"]) - 3.0, float(y["x1"]) + 7.0, float(y["y1"])])
					"chain":
						outs.append([float(y["x"]) - 2.0, float(y["x"]) + 2.0, float(y["y1"]) + 0.6])
		for i in surfs.size():
			if s_ok[i]:
				continue
			var s: Array = surfs[i]
			var x0 := float(s[0])
			var x1 := float(s[1])
			var ty := float(s[2])
			var hit := _wet(m, (x0 + x1) * 0.5, ty) or _from_floor(scan, x0, x1, ty)
			if not hit:
				for st2 in stands:
					if _jump_ok(st2, x0, x1, ty):
						hit = true
						break
			if not hit:
				for o in outs:
					if ty <= float(o[2]) and x1 >= float(o[0]) and x0 <= float(o[1]):
						hit = true
						break
			if hit:
				s_ok[i] = true
				changed = true
	for i in surfs.size():
		var s: Array = surfs[i]
		if not s_ok[i]:
			t.ok(false, "%s: %s at x %.1f..%.1f y %.1f is reachable" % [tag, s[3], s[0], s[1], s[2]])
	var bad_s := s_ok.count(false)
	var bad_y := y_ok.count(false)
	for j in toys.size():
		if not y_ok[j]:
			t.ok(false, "%s: toy %s at (%.1f, %.1f) can't be reached" % [tag, toys[j]["kind"], toys[j]["x"], toys[j]["y"]])
	t.ok(bad_s == 0 and bad_y == 0, "%s: all %d toys + %d toy surfaces reachable from the main path" % [tag, toys.size(), surfs.size()])
	# ---- items sit on something reachable
	var lost := []
	for it in m.items:
		var ix := float(it[1])
		var iy := float(it[2])
		var on := _wet(m, ix, iy)
		var f = _floor_at(scan, ix)
		if f != null and iy - float(f) > -0.7 and iy - float(f) < 3.0:
			on = true   # on the floor (or dropped onto it: interns fall to the ground)
		for i in surfs.size():
			var s: Array = surfs[i]
			if s_ok[i] and ix >= float(s[0]) - 0.3 and ix <= float(s[1]) + 0.3 and absf(float(s[2]) - iy) < 0.7:
				on = true
		if not on:
			lost.append("%s@%.0f,%.1f" % [it[0], ix, iy])
	t.ok(lost.is_empty(), "%s: every item (crates, interns, secrets) is on reachable ground %s" % [tag, str(lost)])
	# ---- optional routes rejoin the main path; no unnetted pits under optional bits
	for r in routes:
		var x1 := float(r["x1"])
		var ry := float(r["y"])
		var rejoin := true
		for k in 7:
			var fx := x1 + k * 0.5
			var f = _floor_at(scan, fx)
			if f == null or float(f) > ry + 0.5:
				rejoin = false
		if not bool(r["secret"]):
			t.ok(rejoin, "%s: route '%s' rejoins the main floor after x %.0f" % [tag, r["name"], x1])
		var holes := []
		var x := float(r["x0"]) - (3.0 if bool(r["secret"]) else 0.0)
		while x <= x1 + (3.0 if bool(r["secret"]) else 0.0):
			if _floor_at(scan, x) == null and not _wet(m, x, ry - 3.0):
				var netted := false
				for y in toys:
					if str(y["kind"]) == "goo" and x >= float(y["x0"]) - 0.3 and x <= float(y["x1"]) + 0.3:
						netted = true
				if not netted:
					holes.append(snappedf(x, 0.5))
			x += 0.5
		t.ok(holes.is_empty(), "%s: no un-netted pit under '%s' %s" % [tag, r["name"], str(holes.slice(0, 4))])
	# ---- aerial foes + camera zones + grottos
	var squads := 0
	var ships := 0
	var aloft := 0
	for e in m.events:
		var ty := str(e.get("type", ""))
		if ty == "call" and str(e.get("fn", "")).contains("blimp"):
			ships += 1
		if ty != "wave":
			continue
		for f in e["foes"]:
			var k := str(f.get("kind", ""))
			if f.has("squad"):
				squads += 1
			if k in ["slop_blimp", "goon_carrier", "moon_mothership"]:
				ships += 1
			if k in ["balloon_goon", "prop_goon", "umbrella_goon", "para_trooper"]:
				aloft += 1
	t.ok(squads >= 2, "%s: %d aerial squadrons" % [tag, squads])
	t.ok(ships == 1, "%s: exactly one airship mini-boss (%d)" % [tag, ships])
	if tag == "M1":
		t.ok(aloft >= 3, "%s: %d goons aloft" % [tag, aloft])
	var zones := m.get_tree().get_nodes_in_group("bs_cam_zone").size()
	t.ok(zones >= 3, "%s: %d camera zoom zones" % [tag, zones])
	if ResourceLoader.exists("res://scripts/bs_grotto.gd"):
		var gs: Array = m.grottos
		t.ok(gs.size() >= 2, "%s: %d grotto friends placed" % [tag, gs.size()])
		for g in gs:
			var rr: Rect2 = g.get("room")
			var clash := []
			for s in surfs:
				if Rect2(float(s[0]), float(s[2]) - 0.5, float(s[1]) - float(s[0]), 1.0).intersects(rr.grow(0.6)):
					clash.append(s[0])
			t.ok(clash.is_empty(), "%s: grotto %s room %s is clear of route surfaces %s" % [tag, g.get("id"), str(rr), str(clash)])


static func _wet(m: Node, x: float, y: float) -> bool:
	return str(m.medium_at(Vector3(x, y + 0.9, 0))) == "water"


static func _from_floor(scan: Dictionary, x0: float, x1: float, ty: float) -> bool:
	var x := x0 - JUMP_X
	while x <= x1 + JUMP_X:
		var f = _floor_at(scan, x)
		if f != null and ty - float(f) <= JUMP_H and ty - float(f) > -12.0:
			return true
		x += 0.5
	return false


static func _jump_ok(s: Array, x0: float, x1: float, ty: float) -> bool:
	var gap := maxf(0.0, maxf(x0 - float(s[1]), float(s[0]) - x1))
	var dy := ty - float(s[2])
	if dy <= JUMP_H and gap <= JUMP_X:
		return true
	return dy < 0.0 and gap <= JUMP_X + minf(4.0, -dy * 0.8)


static func _toy_entry(m: Node, scan: Dictionary, y: Dictionary, stands: Array, toys: Array, y_ok: Array) -> bool:
	var k := str(y["kind"])
	var x := float(y["x"])
	var yy := float(y["y"])
	if _wet(m, x, yy):
		return true
	var all: Array = stands.duplicate()
	var f = _floor_at(scan, x)
	var xx := x - 5.0
	while xx <= x + 5.0:
		var ff = _floor_at(scan, xx)
		if ff != null:
			all.append([xx, xx + 0.5, float(ff)])
		xx += 0.5
	match k:
		"spring":
			return f != null and absf(float(f) + 0.8 - yy) < 0.5 or _any(all, func(s): return x >= s[0] - 0.7 and x <= s[1] + 0.7 and absf(s[2] + 0.8 - yy) < 0.6)
		"mushroom":
			return _any(all, func(s): return _jump_ok(s, x - 1.3, x + 1.3, yy))
		"goo":
			return _any(all, func(s): return s[2] >= yy and maxf(0.0, maxf(float(y["x0"]) - s[1], s[0] - float(y["x1"]))) <= 5.0)
		"updraft":
			return _any(all, func(s): return yy <= s[2] + 2.5 and maxf(0.0, maxf(float(y["x0"]) - s[1], s[0] - float(y["x1"]))) <= 2.5)
		"swing":
			if _any(all, func(s): return maxf(0.0, maxf(x - s[1], s[0] - x)) <= 4.0 and yy - s[2] >= 0.0 and yy - s[2] <= 4.8):
				return true
			for j in toys.size():
				var o: Dictionary = toys[j]
				if y_ok[j] and str(o["kind"]) == "swing" and absf(float(o["x"]) - x) <= 8.0 and absf(float(o["y"]) - yy) <= 1.5:
					return true
			return false
		"zip":
			return _any(all, func(s): return maxf(0.0, maxf(x - s[1], s[0] - x)) <= 2.5 and yy - s[2] >= 0.0 and yy - s[2] <= 3.2)
		"chain":
			return _any(all, func(s): return maxf(0.0, maxf(x - s[1], s[0] - x)) <= 1.5 and yy <= s[2] + 4.0 and float(y["y1"]) >= s[2])
	return false


static func _any(arr: Array, f: Callable) -> bool:
	for a in arr:
		if f.call(a):
			return true
	return false



## debug (LA_PROBE=1): what covers the hero's belly on screen?
static func _probe(m: Node, p: Node3D) -> void:
	var cam: Camera3D = m.get_viewport().get_camera_3d()
	var sp := cam.unproject_position(p.global_position + Vector3(0, 0.9, 0))
	for vi in m.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := vi as GeometryInstance3D
		if g == null or not g.is_visible_in_tree():
			continue
		var bb: AABB = g.global_transform * g.get_aabb()
		var r := Rect2(cam.unproject_position(bb.position), Vector2.ZERO)
		for k in 8:
			r = r.expand(cam.unproject_position(bb.get_endpoint(k)))
		if r.has_point(sp) and not str(g.get_path()).contains("Hero_"):
			print("    probe: %s %s aabb %s" % [g.get_path(), g.get_class(), str(bb)])
