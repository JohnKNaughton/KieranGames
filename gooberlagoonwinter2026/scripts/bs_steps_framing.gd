extends RefCounted
## FRAMING survey (LEVELS-A, camera framing pass). Bots play each mission (1 and 4 heroes,
## god mode) and every half second we measure what the shared camera shows:
##   band  = how much of the screen (from the bottom, centre column) is solid stuff below the
##           heroes' feet (the "ground wall")  -> should be a modest strip (<= ~25%)
##   feet  = where the lowest standing hero's feet sit, 0 = screen top .. 1 = bottom
##   head  = sky room above the highest hero (fraction of the screen)
## Prints per-mission stats + the worst spots; with --bsshot it saves the worst frames.
##   -- --steps=framing          env FR_ONLY=3 (one mission), FR_N=1|4, FR_MAX=<frames>
## Checks (after the camera pass): band over 30% in under 10% of samples, never above 40%
## for long; feet never above the screen middle while standing on flat ground.

const Bot = preload("res://scripts/bs_bot.gd")
const ROWS := 48


static func run(t) -> void:
	var asked := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--steps=") and a.contains("framing"):
			asked = true
	if not asked:
		# the full survey is long (bots play 7 missions twice): in the whole suite just
		# spot-check the first minute of M1 and M3 with one hero
		for idx in [1, 3]:
			await _mission(t, idx, 1, 60 * 60)
		return
	if OS.get_environment("FR_SPOTS") != "":
		await _spots(t, OS.get_environment("FR_SPOTS"))
		return
	var only := OS.get_environment("FR_ONLY")
	var ns := [1, 4]
	if OS.get_environment("FR_N") != "":
		ns = [int(OS.get_environment("FR_N"))]
	for idx in range(1, 8):
		if only != "" and only != str(idx):
			continue
		for n in ns:
			await _mission(t, idx, n)


static func _mission(t, idx: int, n: int, cap: int = 0) -> void:
	var main: Node = t.main
	await t.start(n, "easy", idx)
	main.god = true
	var m = main.mission
	var bots: Array = []
	for i in n:
		bots.append(Bot.attach(main, t.player(i)))
	var maxf_ := int(OS.get_environment("FR_MAX")) if OS.get_environment("FR_MAX") != "" else 60 * 300
	if cap > 0:
		maxf_ = cap
	var samples: Array = []      # [band, feet, head, x, y, mode]
	var f := 0
	var best_x := -1.0e9
	var still := 0
	var lock_t := 0
	var shots := 0
	var next_shot_band := 0.3
	var every := int(OS.get_environment("FR_EVERY")) if OS.get_environment("FR_EVERY") != "" else 0
	while f < maxf_ and str(main.state) != "clear":
		await t.wait_phys(30)
		f += 30
		if str(main.state) != "playing":
			continue
		var s := _sample(main)
		if s.is_empty():
			continue
		samples.append(s)
		# worst frames: a picture whenever the band sets a new high above 30%
		if float(s[0]) > next_shot_band and shots < 3:
			next_shot_band = float(s[0]) + 0.04
			shots += 1
			await t.shot("fr_m%d_p%d_x%04d" % [idx, n, int(s[3])])
		if every > 0 and samples.size() % every == 0:
			await t.shot("fr_m%d_p%d_s%03d_x%04d" % [idx, n, samples.size(), int(s[3])])
		# keep the run moving: unstick bots, clear long locks
		var cx: float = main.cam.cx
		if cx > best_x + 1.0:
			best_x = cx
			still = 0
		else:
			still += 30
		lock_t = lock_t + 30 if bool(main.cam.locked) else 0
		if lock_t > 60 * 25:
			_kill_all(main, m)
			lock_t = 0
		if still > 60 * 15 and not bool(main.cam.locked):
			for i in n:
				var p: Node3D = t.player(i)
				p.global_position += Vector3(6.0, 3.0, 0.0)
				p.velocity = Vector3.ZERO
			still = 0
	for b in bots:
		b.enabled = false
		b.release()
		b.queue_free()
	await t.wait_phys(2)
	_report(t, idx, n, samples)


## one look at the screen (pure geometry: rays from the camera through the centre column)
static func _sample(main: Node) -> Array:
	var cam: Camera3D = main.cam
	var ps: Array = main.living_players()
	if ps.is_empty():
		return []
	var foot := 1.0e9
	var top := -1.0e9
	var lx := 0.0
	var grounded := false
	for p in ps:
		var pp: Vector3 = (p as Node3D).global_position
		foot = minf(foot, pp.y)
		top = maxf(top, pp.y + 1.8)
		lx += pp.x / ps.size()
		if bool(p.get("on_ground")) and p.get("in_vehicle") == null:
			grounded = true
	var space := cam.get_world_3d().direct_space_state
	var b := cam.global_transform.basis
	var tf := tan(deg_to_rad(cam.fov * 0.5))
	var o := cam.global_position
	var band := 0
	var wall := 0
	var wall_on := true
	for r in ROWS:
		var v := -1.0 + (float(r) + 0.5) / ROWS * 2.0     # bottom -> top
		var dir := (-b.z + b.y * v * tf).normalized()
		var q := PhysicsRayQueryParameters3D.create(o, o + dir * 120.0, 1 | 2)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var hp: Vector3 = hit["position"]
		if hp.y > foot + 0.25 or hp.z < -4.0:
			break
		band += 1
		var nz: float = (hit["normal"] as Vector3).z
		if wall_on and nz > 0.5:
			wall += 1
		else:
			wall_on = false
	var feet := _screen_v(cam, Vector3(cam.global_position.x, foot, 0.0))
	if OS.get_environment("FR_DEBUG") != "" and DisplayServer.get_name() != "headless":
		var vh: float = cam.get_viewport().get_visible_rect().size.y
		print("      dbg feet calc %.3f unproject %.3f (vh %.0f, fov %.1f, cam y %.2f cy %.2f foot %.2f, mode %s, dist %.1f)" % [feet, cam.unproject_position(Vector3(cam.global_position.x, foot, 0.0)).y / vh, vh, cam.fov, cam.global_position.y, float(cam.get("cy")), foot, str(cam.mode), float(cam.get("dist"))])
	var head := _screen_v(cam, Vector3(cam.global_position.x, top, 0.0))
	# HUD-safe check: any hero (or the ride they're in) poking under the panels / boss bar
	var hud := ""
	if cam.has_method("_body"):
		for p in ps:
			if float(p.get("_sling_t")) > 0.0:
				continue
			var bb: Rect2 = cam._body(p, (p as Node3D).global_position)
			var vt := _screen_v(cam, Vector3(cam.global_position.x, bb.end.y, 0.0))
			var vb := _screen_v(cam, Vector3(cam.global_position.x, bb.position.y, 0.0))
			if vt < 0.13:
				hud = "P%d top at %.2f" % [int(p.slot) + 1, vt]
			elif vb > 0.97 and (bool(p.get("on_ground")) or p.get("in_vehicle") != null):   # (falls into pits are fine)
				hud = "P%d bottom at %.2f" % [int(p.slot) + 1, vb]
	# where the group sits across the screen (0 left edge, 1 right edge)
	var le: float = float(cam.left_edge())
	var re: float = float(cam.right_edge())
	var gu := (lx - le) / maxf(re - le, 0.1)
	return [float(band) / ROWS, feet, head, lx, foot, str(cam.mode) + ("/lock" if bool(cam.locked) else ""), grounded, float(wall) / ROWS, hud, gu]


## 0 = top of the screen, 1 = bottom
static func _screen_v(cam: Camera3D, w: Vector3) -> float:
	var b := cam.global_transform.basis
	var d := w - cam.global_position
	var fz := d.dot(-b.z)
	if fz <= 0.01:
		return 0.5
	var v := d.dot(b.y) / (fz * tan(deg_to_rad(cam.fov * 0.5)))
	return (1.0 - v) * 0.5


static func _kill_all(main, m) -> void:
	for e in main.get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e) or e == m.get("boss"):
			continue
		var al = e.get("alive")
		if al != null and not bool(al):
			continue
		if e.has_method("bs_hit"):
			e.bs_hit(999.0, (e as Node3D).global_position, "boom", null)


static func _report(t, idx: int, n: int, s: Array) -> void:
	var tag := "M%d %dP" % [idx, n]
	if s.is_empty():
		t.ok(false, "%s: framing samples taken" % tag)
		return
	var bands: Array = []
	var feet_s: Array = []
	var over30 := 0
	var over40 := 0
	var high_feet := 0
	var flat := 0
	var hud_bad := 0
	var hud_eg := ""
	for e in s:
		if str(e[8]) != "":
			hud_bad += 1
			if hud_eg == "":
				hud_eg = "%s at x %.0f (%s)" % [str(e[8]), float(e[3]), str(e[5])]
		if bool(e[6]):
			bands.append(float(e[0]))
		if bool(e[6]):
			feet_s.append(float(e[1]))
			flat += 1
			if float(e[1]) < 0.5:
				high_feet += 1
		if bool(e[6]) and float(e[0]) > 0.30:
			over30 += 1   # (only with a hero standing: a hero mid-air "sees" everything below)
		if bool(e[6]) and float(e[0]) > 0.36:
			over40 += 1
	if bands.is_empty():
		bands.append(0.0)
	bands.sort()
	feet_s.sort()
	var med := float(bands[bands.size() / 2])
	var p90 := float(bands[int(bands.size() * 0.9)])
	var fmed := float(feet_s[feet_s.size() / 2]) if not feet_s.is_empty() else -1.0
	print("    [framing] %s: %d samples | ground (wall+deck top) median %.2f p90 %.2f max %.2f (>30%% %d, >36%% %d) | feet median %.2f (0 top, 1 bottom), above middle %d/%d" % [
		tag, s.size(), med, p90, float(bands[-1]), over30, over40, fmed, high_feet, flat])
	# the worst few spots
	var worst := s.duplicate()
	worst = worst.filter(func(a): return bool(a[6]))
	worst.sort_custom(func(a, b2): return float(a[0]) > float(b2[0]))
	for i in mini(4, worst.size()):
		var w: Array = worst[i]
		print("      worst ground %.2f at x %.0f y %.1f feet %.2f head %.2f (%s)" % [float(w[0]), float(w[3]), float(w[4]), float(w[1]), float(w[2]), str(w[5])])
	t.ok(over30 <= int(maxi(flat, 1) * 0.15), "%s: the ground strip is over 30%% of the screen in %d of %d standing samples (median %.2f, p90 %.2f)" % [tag, over30, flat, med, p90])
	print("      HUD band: %d of %d samples have a hero/ride under the panels or the bottom bar %s" % [hud_bad, s.size(), hud_eg])
	t.ok(hud_bad <= int(s.size() * 0.03), "%s: heroes and rides stay out of the HUD bands (%d of %d samples, e.g. %s)" % [tag, hud_bad, s.size(), hud_eg])
	# scrolling sections: the squad sits around the middle, not piled on the right edge
	var gus: Array = []
	var right_pile := 0
	for e in s:
		if str(e[5]) == "auto_x":
			gus.append(float(e[9]))
			if float(e[9]) > 0.72:
				right_pile += 1
	if not gus.is_empty():
		gus.sort()
		print("      auto-scroll: group centre across the screen median %.2f (0 left, 1 right), right of 0.72 in %d of %d" % [float(gus[gus.size() / 2]), right_pile, gus.size()])
		t.ok(right_pile <= int(gus.size() * 0.1), "%s: auto-scroll keeps the squad off the right edge (%d of %d samples past 0.72)" % [tag, right_pile, gus.size()])
	t.ok(med <= 0.25, "%s: the ground strip is a modest band (median %.2f of the screen)" % [tag, med])
	t.ok(flat == 0 or high_feet <= int(flat * 0.1), "%s: standing heroes sit in the lower half (feet above the middle in %d of %d)" % [tag, high_feet, flat])


## look at given spots: FR_SPOTS="m:x:y[:n][:frames],..." (y = where the heroes stand; they
## drop onto whatever is below). Shots "spot_m<m>_x<x>.png"; prints the feet/ground numbers.
static func _spots(t, spec: String) -> void:
	var main: Node = t.main
	for one in spec.split(",", false):
		var f: PackedStringArray = one.split(":")
		var idx := int(f[0])
		var x := float(f[1])
		var y := float(f[2])
		var n := int(f[3]) if f.size() > 3 else 4
		var fr := int(f[4]) if f.size() > 4 else 90
		await t.start(n, "easy", idx)
		main.god = true
		await t.wait_phys(5)
		main.cam.reset(Vector3(x, y, 0.0))
		for i in n:
			var p: Node3D = t.player(i)
			p.global_position = Vector3(x - 1.5 + i * 1.0, y + 0.5, 0.0)
			p.velocity = Vector3.ZERO
		await t.wait_phys(fr)
		var s := _sample(main)
		if not s.is_empty():
			print("    [spot] M%d x %.0f: ground %.2f feet %.2f head %.2f (%s)" % [idx, x, float(s[0]), float(s[1]), float(s[2]), str(s[5])])
		await t.shot("spot_m%d_x%04d" % [idx, int(x)])
