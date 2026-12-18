extends RefCounted
## LEVELS-C tests: Mission 5 (Moon Colony), Mission 6 (The Slop Core), Mission 7 (The Cosmic Cafeteria).
## Run: bs_test.tscn -- --steps=levels_c        (add --m=5, --m=6 or --m=7 for one mission)
## Shots: (no --headless) -- --steps=levels_c --bsshot=<dir> [--only=lc_m5]
## For each mission: it builds (right script, ground, decor), the event list is sane
## (sorted, ends with "end", a boss, every weapon at least once, checkpoints about
## every minute, lock waves spawn inside their arena, nothing past the end), then a
## simulated run start -> end: one god-mode hero holds right, jumps over things,
## hops into rides, the test pops every foe inside lock arenas and beats the boss
## (after checking it spawned). Fails on any long stall (a softlock) or falls.

const WEAPONS := ["heavy", "flame", "laser", "rocket", "spread", "goo"]

## --lc_real: a pacing run. The hero still can't die, but lock arenas are only
## helped after 45 s and the boss after 60 s, so the frame count is a rough
## "how long does this mission take" figure.
static var real := false
## The harness gives the whole step file 21600 frames: every mission gets a fair share of
## what's left, and running out is a FAIL, never a hang.
const FILE_BUDGET := 20400
static var used := 0
static var budget := 7000
const WEIGHT := {5: 880.0, 6: 944.0, 7: 880.0, 9: 760.0}   # mission lengths (m), for the budget split


static func run(t) -> void:
	var only := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--m="):
			only = int(a.substr(4))
		elif a == "--lc_real":
			real = true
	used = 0
	var todo: Array = []
	for idx in [5, 6, 7, 9]:
		if (only == 0 and idx != 9) or only == idx:   # D2 (id 9) runs in its own step file: levels_d2
			todo.append(idx)
	for i in todo.size():
		# a share of what's left, weighted by mission length (M6 is the longest); the bot run's
		# pace swings ~500 frames from run to run, so an even split starved M6 after a slow M5
		var wsum := 0.0
		for j in range(i, todo.size()):
			wsum += float(WEIGHT.get(int(todo[j]), 900.0))
		budget = maxi(600, int(float(FILE_BUDGET - used) * float(WEIGHT.get(int(todo[i]), 900.0)) / wsum))
		var f0 := Engine.get_physics_frames()
		await _mission(t, int(todo[i]))
		used += Engine.get_physics_frames() - f0


static func _mission(t, idx: int) -> void:
	var main = t.main
	var tag := "m%d" % idx
	var np := 2 if t.shooting else 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lc_np="):
			np = clampi(int(a.substr(8)), 1, 4)   # shots with a bigger party (heroes 2+ just follow along)
	await t.start(np, "easy", idx)
	var m = main.mission
	t.ok(m != null and str(m.get_script().resource_path) == "res://scripts/bs_m%d.gd" % idx, "%s: bs_m%d.gd loads and builds (%s)" % [tag, idx, str(m.title) if m != null else "-"])
	if m == null:
		return
	t.ok(main.state == "playing", "%s: playing" % tag)
	t.ok(m.ground_y(m.spawn.x) > -40.0, "%s: ground under the spawn" % tag)
	_check_events(t, m, tag)

	# ---------------------------------------------------------------- traversal
	var p = t.player(0)
	main.god = true
	for q in main.players:
		q.bombs = 0   # keep the run deterministic-ish
	var best_cx: float = main.cam.cx
	var still := 0
	var frames := 0
	var falls := 0
	var rode := {}
	var boss_seen := false
	var boss_t := 0
	var lock_frames := 0
	var stalls := 0
	var tj: bool = OS.get_cmdline_user_args().has("--lc_tj")
	var tj_t := -999
	var tj_done := -1
	var off_cam := 0
	var grottos := 0
	var ride_frames := 0
	var next_shot: float = m.spawn.x - 1.0
	var shot_i := 0
	var want_ride: String = {5: "moon_buggy", 6: "mega_mech", 7: "jet_pod", 9: "slop_camel"}[idx]   # the test hero only boards the signature ride
	var max_frames := 21000 if real else budget - 200
	if not real and main.get("mods") is Dictionary:
		main.mods["move_speed"] = 1.8   # a brisk test hero so three missions fit the harness budget
	t.hold(0, "right", true)
	t.hold(0, "fire", true)
	for k in range(1, np):
		t.hold(k, "right", true)
		t.hold(k, "fire", true)
	var prev_y: float = p.global_position.y
	var dbg_ev := 0
	while frames < max_frames and not m.cleared:
		await t.wait_phys(1)
		frames += 1
		# rides: hop in the first time we're next to one
		if p.in_vehicle == null and frames % 3 == 0:
			for v in main.get_tree().get_nodes_in_group("bs_vehicle"):
				if is_instance_valid(v) and str(v.get("kind")) == want_ride and not rode.has(want_ride) and absf((v as Node3D).global_position.x - p.global_position.x) < 3.0 and v.has_method("can_board") and v.can_board(p):
					t.press(0, "act", 2)
					if OS.get_cmdline_user_args().has("--lc_dbg"):
						var NB = load("res://scripts/bs_vehicles.gd")
						print("    act near %s dx=%.2f p=(%.1f,%.1f) nearest=%s ground=%s" % [str(v.get("kind")), (v as Node3D).global_position.x - p.global_position.x, p.global_position.x, p.global_position.y, str(NB.nearest_boardable(p)), str(p.on_ground)])
					break
		for q in main.players:
			if q.in_vehicle != null and is_instance_valid(q.in_vehicle):
				rode[str(q.in_vehicle.get("kind"))] = true
		# rides are slower than a brisk hero: once the ride is proven, hop out (budget)
		if not real and p.in_vehicle != null and is_instance_valid(p.in_vehicle) and rode.has(want_ride):
			ride_frames += 1
			if ride_frames > 120 and p.in_vehicle.has_method("eject_all"):
				p.in_vehicle.eject_all()
		# a re-spawn shows up as a big upward teleport while on foot
		var y: float = p.global_position.y
		if p.in_vehicle == null and y - prev_y > 6.0:
			falls += 1
			print("    %s fell/respawned near x=%.1f" % [tag, p.global_position.x])
		prev_y = y
		# jumping: hop now and then, and always when stuck
		var on_g: bool = p.on_ground if p.in_vehicle == null else true
		if OS.get_cmdline_user_args().has("--lc_dbg") and frames % 30 == 0:
			for v3 in main.get_tree().get_nodes_in_group("bs_vehicle"):
				if absf((v3 as Node3D).global_position.x - p.global_position.x) < 20.0 or frames % 600 == 0:
					print("    veh %s at (%.1f,%.1f) hero (%.1f,%.1f) can_board=%s alive=%s state=%s" % [str(v3.get("kind")), (v3 as Node3D).global_position.x, (v3 as Node3D).global_position.y, p.global_position.x, p.global_position.y, str(v3.can_board(p)), str(v3.get("alive")), str(v3.get("state"))])
		if OS.get_cmdline_user_args().has("--lc_dbg") and m.ev_i != dbg_ev:
			for k in range(dbg_ev, m.ev_i):
				var de: Dictionary = m.events[k]
				if str(de.get("type")) in ["vehicle", "lock", "boss"] or (float(de.get("x")) > 570.0 and float(de.get("x")) < 640.0):
					print("    ev %s x=%.0f cam=%.1f hero=%.1f" % [str(de.get("type")), float(de.get("x")), main.cam.cx, p.global_position.x])
			dbg_ev = m.ev_i
		if OS.get_cmdline_user_args().has("--lc_dbg") and main.cam.cx > 560.0 and main.cam.cx < 625.0 and frames % 15 == 0:
			print("    f%d cam=%.1f locked=%s mlock=%s edge=%.1f ev_i=%d next=%s cleared=%s started=%s" % [frames, main.cam.cx, str(main.cam.locked), str(m._lock), main.cam.right_edge(), m.ev_i, str(m.events[m.ev_i].get("x")) if m.ev_i < m.events.size() else "-", str(m.cleared), str(m.started)])
		var ride_ahead := false
		if p.in_vehicle == null:
			for v2 in main.get_tree().get_nodes_in_group("bs_vehicle"):
				if is_instance_valid(v2) and str(v2.get("kind")) == want_ride and not rode.has(want_ride):
					var dx2: float = (v2 as Node3D).global_position.x - p.global_position.x
					if dx2 > -2.0 and dx2 < 14.0:
						ride_ahead = true   # stay on the ground so we can hop in
		# --lc_tj: a show-off hero who chains jump -> double -> triple all the way (the new air moves)
		if tj and p.in_vehicle == null and not ride_ahead:
			if on_g and frames - tj_t > 70:
				tj_t = frames
				t.press(0, "jump", 16)
			elif frames - tj_t == 24:
				t.press(0, "jump", 12)
			elif frames - tj_t >= 40 and frames - tj_t <= 60 and p.velocity.y < 0.5 and p.velocity.y > -3.0 and tj_done != tj_t:
				tj_done = tj_t
				t.press(0, "jump", 10)
			var sr: Rect2 = main.screen_rect()
			if p.global_position.y + 1.8 < sr.position.y or p.global_position.y > sr.end.y:
				off_cam += 1
		elif frames % 50 == 0 and on_g and not ride_ahead:
			t.press(0, "jump", 18)
		if still > 40 and still % 30 == 0:
			t.press(0, "jump", 24)
		# auto-scroll set pieces: a brisk test hero outruns them, so hurry the scroll (budget)
		if not real and str(main.cam.get("mode")) == "auto_x":
			main.cam.set("speed", maxf(float(main.cam.get("speed")), 9.0))
		# lock arenas: the test pops foes so the camera can move on
		var locked: bool = main.cam.locked
		if locked:
			lock_frames += 1
			if lock_frames % 25 == 0 and (not real or lock_frames > 60 * 45):
				if not real:
					m._sched.clear()   # don't wait out the wave's spawn delays
				for e in main.get_tree().get_nodes_in_group("bs_enemy"):
					if is_instance_valid(e) and e.has_method("bs_hit") and bool(e.get("alive") if e.get("alive") != null else true):
						e.bs_hit(999.0, (e as Node3D).global_position, "test", p)
		else:
			if lock_frames > 0 and real:
				print("    %s lock near cam x %.0f held %.1f s" % [tag, main.cam.cx, lock_frames / 60.0])
			lock_frames = 0
		var b = m.get("boss")
		if b != null and is_instance_valid(b):
			if not boss_seen:
				boss_seen = true
				await t.shot("lc_%s_boss" % tag)
			boss_t += 1
			if boss_t == 200:
				await t.shot("lc_%s_boss2" % tag)   # the boss in full view, before the test hurts it
			var bt0 := 3600 if real else 240
			if boss_t == bt0 and b.has_method("damage"):
				b.damage(float(b.get("max_hp")) * 0.5)
			elif boss_t == bt0 + 120 and b.has_method("damage"):
				b.damage(float(b.get("max_hp")) * 2.0)
			elif boss_t == bt0 + 960 and not bool(m.boss_done):
				m._on_boss_defeated()   # a boss that won't die must not hold the run
				t.ok(false, "%s: boss died from damage() within 14 s" % tag)
		elif str(m._lock.get("until", "")) == "clear" and m.boss == null and _has_boss_event(m) and m.ev_i >= _boss_event_index(m):
			boss_seen = true   # the big-dummy stand-in (no boss script yet)
		# progress / softlock watch
		if main.cam.cx > best_cx + 0.05:
			best_cx = main.cam.cx
			still = 0
		else:
			still += 1
		# the test hero only holds right, so it can't walk back out of a grotto room it hopped into:
		# a visit is fine (players leave through the door), pop it out past the room
		if still > 60 * 4 and still % 60 == 0 and not locked:
			for gn in main.get_tree().get_nodes_in_group("bs_grotto"):
				var room = gn.get("room")
				if not room is Rect2:
					continue
				var rr: Rect2 = (room as Rect2).grow(1.5)
				if rr.has_point(Vector2(p.global_position.x, p.global_position.y)):
					grottos += 1
					var gx: float = rr.end.x + 2.0
					var out := Vector3(gx, m.ground_y(gx) + 0.5, 0)
					if p.in_vehicle != null and is_instance_valid(p.in_vehicle):
						(p.in_vehicle as Node3D).global_position = out + Vector3(0, 0.6, 0)
					else:
						t.put(0, out)
					print("    %s popped out of a grotto room near x=%.0f" % [tag, gx])
					still = 0
					break
		if still > 60 * 25 and not locked:
			stalls += 1
			t.ok(false, "%s: STALL at cam x=%.1f, hero at (%.1f, %.1f), medium %s" % [tag, main.cam.cx, p.global_position.x, p.global_position.y, m.medium_at(p.global_position)])
			t.put(0, p.global_position + Vector3(6.0, 4.0, 0))   # keep going so the rest still gets checked
			still = 0
			if stalls > 4:
				break
		if still > 60 * 60:
			break
		# screenshots along the way
		if t.shooting and main.cam.cx >= next_shot:
			await t.shot("lc_%s_%02d_x%03d" % [tag, shot_i, int(main.cam.cx)])
			shot_i += 1
			next_shot = main.cam.cx + 55.0
	t.hold(0, "right", false)
	t.hold(0, "fire", false)
	for k in range(1, np):
		t.hold(k, "right", false)
		t.hold(k, "fire", false)
	if real:
		print("    PACING %s: %.0f s for a god-mode pistol hero (locks helped after 45 s, boss after 60 s)" % [tag, frames / 60.0])
	t.ok(m.cleared or real, "%s: simulated run reaches the end (%d frames = %.0f s, cam x %.0f / %.0f)" % [tag, frames, frames / 60.0, main.cam.cx, m.length])
	if tj:
		print("    TJ %s: %d triple jumps, %d off-camera frames (y; screen rect is y-up)" % [tag, int(p.get("triple_jumps")), off_cam])
		t.ok(off_cam < 30, "%s: a triple-jumping hero stays in the camera's view (%d frames out)" % [tag, off_cam])
	t.ok(stalls == 0, "%s: no stalls (softlocks; %d grotto visits popped out)" % [tag, grottos])
	t.ok(falls == 0, "%s: no falls into pits (%d)" % [tag, falls])
	t.ok(boss_seen, "%s: boss (or its stand-in) spawned" % tag)
	t.ok(rode.has(want_ride), "%s: the %s was there to ride (%s)" % [tag, want_ride, str(rode.keys())])
	main.god = false
	if not real and main.get("mods") is Dictionary:
		main.mods.erase("move_speed")
	await t.wait_phys(30)


static func _has_boss_event(m) -> bool:
	return _boss_event_index(m) >= 0


static func _boss_event_index(m) -> int:
	for i in m.events.size():
		if str(m.events[i].get("type", "")) == "boss":
			return i
	return -1


static func _check_events(t, m, tag: String) -> void:
	var ev: Array = m.events
	var sorted := true
	for i in range(1, ev.size()):
		if float(ev[i].get("x", 0.0)) < float(ev[i - 1].get("x", 0.0)):
			sorted = false
	t.ok(sorted, "%s: %d events sorted by x" % [tag, ev.size()])
	t.ok(not ev.is_empty() and str(ev[ev.size() - 1].get("type", "")) == "end", "%s: last event is the end" % tag)
	t.ok(_has_boss_event(m), "%s: has a boss event" % tag)
	var items := {}
	var cps: Array = [float(m.spawn.x)]
	var past_end := 0
	var says := 0
	var bad_lock := ""
	var end_x := float(ev[ev.size() - 1].get("x", 0.0)) if not ev.is_empty() else 0.0
	for i in ev.size():
		var e: Dictionary = ev[i]
		var typ := str(e.get("type", ""))
		if typ in ["crate", "captive"]:
			items[str(e.get("item", ""))] = true
		elif typ == "checkpoint":
			cps.append(float(e["x"]))
		elif typ == "say":
			says += 1
		elif typ == "lock":
			var x1 := float(e["x"])
			var x0 := x1 - float(e.get("w", 30.0))
			for f in ev:
				if str(f.get("type", "")) == "wave" and absf(float(f["x"]) - x1) < 0.01:
					for fd in f.get("foes", []):
						var fx := float(fd.get("x", 0.0))
						if fx < x0 - 0.01 or fx > x1 + 0.01:
							bad_lock += " %s@%.0f" % [str(fd.get("kind", "")), fx]
		if float(e.get("x", 0.0)) > end_x + 0.01:
			past_end += 1
		# foes spawned beyond a later lock's right edge would sleep there and hold it
		if typ == "wave":
			for f2 in ev:
				if str(f2.get("type", "")) == "lock" and float(f2["x"]) > float(e["x"]) + 0.01:
					for fd2 in e.get("foes", []):
						if float(fd2.get("x", 0.0)) > float(f2["x"]) + 0.01:
							bad_lock += " early:%s@%.0f" % [str(fd2.get("kind", "")), float(fd2.get("x", 0.0))]
					break
	cps.append(end_x)
	var missing: Array = []
	for w in WEAPONS:
		if not items.has(w):
			missing.append(w)
	t.ok(missing.is_empty(), "%s: every weapon appears (missing: %s)" % [tag, str(missing)])
	var gap := 0.0
	for i in range(1, cps.size()):
		gap = maxf(gap, float(cps[i]) - float(cps[i - 1]))
	t.ok(gap <= 150.0, "%s: %d checkpoints, biggest gap %.0f m" % [tag, cps.size() - 2, gap])
	t.ok(past_end == 0, "%s: nothing after the end" % tag)
	t.ok(bad_lock == "", "%s: lock waves spawn inside their arenas%s" % [tag, bad_lock])
	t.ok(says >= 5, "%s: radio barks (%d)" % [tag, says])
	t.ok(float(m.length) >= end_x, "%s: length %.0f covers the end x %.0f" % [tag, float(m.length), end_x])
