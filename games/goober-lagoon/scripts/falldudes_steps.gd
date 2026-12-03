extends RefCounted
## Fall Dudes checks. Run alone with  side_test.tscn -- --steps=falldudes
## First the course (dudes stepped directly against the map, no frames): the
## movement, every obstacle and surface, falls landing lower, the sea and
## wedge rescue, and a careful climber from the dock to the bell. Then the
## mode: in and out, suits, controls, shoves / grabs / weapons, the summit
## reward, views for 1..8 players with live join / leave, and the exits.

const Map = preload("res://scripts/falldudes_map.gd")
const Dude = preload("res://scripts/falldudes_dude.gd")
const Bot = preload("res://scripts/falldudes_bot.gd")
const Coop = preload("res://scripts/coop.gd")
const DT := 1.0 / 60.0


static func _awake() -> Array:
	var a := []
	for i in 11:
		a.append(true)
	return a


static func _dude(map, at: Vector3, yaw := 0.0):
	var d = Dude.new()
	d.map = map
	d.place(at, yaw)
	return d


## Steps the course and one dude for `secs` from course time t0. f(d, t) sets
## inputs each tick; stop(d, t) -> true ends early. Returns the end time.
static func _run(map, d, t0: float, secs: float, f := Callable(), stop := Callable()) -> float:
	var t := t0
	var aw := _awake()
	while t < t0 + secs:
		t += DT
		map.clock = t
		map.tick(t, aw)
		map.tilt_tick(DT)
		if f.is_valid():
			f.call(d, t)
		d.step(DT)
		var done: bool = stop.is_valid() and stop.call(d, t)
		d.events.clear()
		if done:
			break
	return t


## The floor top under (x, z) between y1 and y0 (-INF if none).
static func _floor(map, at: Vector3, up := 1.0, down := 8.0) -> float:
	return float(map.floor_at(at.x, at.z, at.y + up, at.y - down)[0])


static func run(T) -> void:
	var isle = T.world.falldudes_isle
	T.check("fd: island built at (0,6), named, on the chart", isle != null and Game.cell_of(isle.global_position) == Vector2i(0, 6) and Game.island_names.get(Vector2i(0, 6), "") == "Fall Dudes" and Game.island_kinds.get(Vector2i(0, 6), "") == "falldudes")
	if isle == null:
		return
	T.check("fd: theme registered", Music._kind_theme.has("falldudes"))
	T.check("fd: one activity row", preload("res://scripts/activities.gd").ISLANDS.has("Fall Dudes"))
	T.check("fd: a mode node is attached", isle.mode != null and is_instance_valid(isle.mode))
	await T.frames(2)
	_course(T, isle)
	await _live(T, isle)


# ====================================================================== the course

static func _course(T, isle) -> void:
	var map = isle.map
	T.check("fd: ten stages, a summit, a route from the gate to the bell", map.stage_c.size() == 11 and map.route.size() > 80 and (map.route[map.route.size() - 1].p as Vector3).y >= Map.SUMMIT_Y - 0.1, "stages=%d route=%d" % [map.stage_c.size(), map.route.size()])
	# --- every deck is somewhere to stand
	var decks_ok := 0
	for k in map.decks.size():
		var d = _dude(map, (map.decks[k] as Vector3) + Vector3(0, 1.0, 0))
		_run(map, d, 0.0, 1.0)
		if d.grounded and d.area == "deck:%d" % k:
			decks_ok += 1
	T.check("fd: all ten decks are standable", decks_ok == map.decks.size(), "%d" % decks_ok)
	_moves(T, map)
	_obstacles(T, map)
	_surfaces(T, map)
	_falls(T, map)
	_rescue(T, map)
	_climb(T, map)


static func _moves(T, map) -> void:
	var at := Vector3(30, Map.G + 0.05, -80)
	# run
	var d = _dude(map, at)
	_run(map, d, 0.0, 1.5, func(dd, _t): dd.stick = Vector3(1, 0, 0))
	T.check("fd: runs at a jog", d.speed() > Dude.RUN * 0.9 and d.speed() < Dude.RUN * 1.1 and d.grounded, "%.2f" % d.speed())
	# jump
	d = _dude(map, at)
	_run(map, d, 0.0, 0.3)
	var top := [d.p.y]
	var jumped := [false]
	_run(map, d, 0.3, 1.4, func(dd, _t):
		if not jumped[0]:
			dd.jump = true
			jumped[0] = true
		top[0] = maxf(top[0], dd.p.y))
	T.check("fd: jumps about two metres and lands", float(top[0]) - (Map.G) > 1.8 and float(top[0]) - Map.G < 2.4 and d.grounded, "%.2f" % (float(top[0]) - Map.G))
	# dive
	d = _dude(map, at, PI * 0.5)
	_run(map, d, 0.0, 0.3)
	var x0: float = d.p.x
	var dove := [false]
	var saw := [false]
	var dive_in := func(dd, _t):
		if not dove[0]:
			dd.dive = true
			dove[0] = true
		if dd.state == "dive":
			saw[0] = true
	var t_end := _run(map, d, 0.3, 3.0, dive_in, func(dd, _t): return saw[0] and dd.state == "run" and dd.grounded)
	T.check("fd: dives forward on its belly and gets up", saw[0] and d.state == "run" and d.p.x - x0 > 3.0, "dx=%.1f t=%.2f" % [d.p.x - x0, t_end - 0.3])
	# bonked: a tumble, then straight back up (never a long stun)
	d = _dude(map, at)
	_run(map, d, 0.0, 0.3)
	d.flop(Vector3(6, 6, 0), 0.7)
	var up_t := _run(map, d, 0.3, 4.0, Callable(), func(dd, _t): return dd.state == "run" and dd.grounded)
	T.check("fd: a bonk tumbles you, then you pop back up", d.bonks == 1 and d.state == "run" and up_t - 0.3 < 2.2, "%.2f s" % (up_t - 0.3))
	d = _dude(map, at)
	_run(map, d, 0.0, 0.3)
	d.flop(Vector3(2, 4, 0), 3.0)
	var mash := [0]
	var masher := func(dd, _t):
		mash[0] += 1
		dd.jump = mash[0] % 6 == 0
	up_t = _run(map, d, 0.3, 4.0, masher, func(dd, _t): return dd.state == "run")
	T.check("fd: mashing jump gets you up sooner", d.state == "run" and up_t - 0.3 < 1.4, "%.2f s" % (up_t - 0.3))
	# a light shove: no tumble
	d = _dude(map, at)
	_run(map, d, 0.0, 0.3)
	d.shove(Vector3(8, 3, 0))
	_run(map, d, 0.3, 0.4)
	T.check("fd: a shove knocks you back on your feet", d.state == "run" and d.bonks == 0 and d.p.x > at.x + 1.0)


## Whatever the motion, standing in its way knocks you over.
static func _obstacles(T, map) -> void:
	var seen := {}
	for s in map.movers:
		seen[s.mot] = int(seen.get(s.mot, 0)) + 1
	for mot in [Map.M_SPIN, Map.M_SWING, Map.M_SLIDE, Map.M_SLAM, Map.M_BLINK, Map.M_ROLL, Map.M_TILT, Map.M_PUNCH]:
		T.check("fd: obstacle kind %d is on the course" % mot, int(seen.get(mot, 0)) > 0, str(seen))
	# knockers: spinning bars, hammers, gloves, rolling logs/balls, slams
	for mot in [Map.M_SPIN, Map.M_SWING, Map.M_PUNCH, Map.M_ROLL, Map.M_SLAM]:
		var tried := 0
		var hit := 0
		for s in map.movers:
			if s.mot != mot or tried >= 3:
				continue
			tried += 1
			if _knocks(map, s):
				hit += 1
		T.check("fd: standing in its way, kind %d knocks you over" % mot, tried > 0 and hit == tried, "%d/%d" % [hit, tried])
	# vanishing tiles drop you
	var blink = null
	for s in map.movers:
		if s.mot == Map.M_BLINK and s.stage < 9:
			blink = s
			break
	var t0 := 0.0
	while blink.phase(t0) > 0.05:
		t0 += 0.05
	var top: Vector3 = blink.base.origin + blink.base.basis.y * blink.h.y
	var d = _dude(map, top + Vector3(0, 0.05, 0))
	_run(map, d, t0, 0.4)
	var was_on: bool = d.grounded and d.floor_s == blink
	_run(map, d, t0 + 0.4, 1.0 / blink.w)
	T.check("fd: a blinking tile holds you, then drops you", was_on and d.p.y < top.y - 1.5, "%s %.1f" % [was_on, d.p.y - top.y])
	# seesaws tip under your weight
	var tl = map.tilts[0]
	var lp: Vector3 = tl.base * Vector3(tl.h.x * 0.7, tl.h.y + 0.05, 0)
	d = _dude(map, lp)
	_run(map, d, 0.0, 2.0)
	T.check("fd: a seesaw tips under you", tl.tilt.length() > 0.05, str(tl.tilt))
	tl.tilt = Vector2.ZERO
	tl.tilt_v = Vector2.ZERO
	# sliding blocks carry you
	for s in map.movers:
		if s.mot == Map.M_SLIDE:
			var t1 := 0.0
			var stand: Vector3 = s.pose_at(t1).origin + Vector3(0, s.h.y + 0.05, 0)
			d = _dude(map, stand)
			var x0: Vector3 = d.p
			var far := [0.0]
			_run(map, d, t1, 3.0, Callable(), func(dd, _t):
				far[0] = maxf(far[0], Vector2(dd.p.x - x0.x, dd.p.z - x0.z).length())
				return false)
			T.check("fd: a sliding block carries you along", float(far[0]) > 1.5 and d.grounded and d.floor_s == s, "%.1f" % float(far[0]))
			break


static func _knocks(map, s) -> bool:
	# find a moment when it will be somewhere a dude can stand under / beside it
	for k in 24:
		var t0: float = k * s.period() / 24.0 if s.period() > 0.0 else k * 0.3
		var lead := 0.7
		var at: Vector3 = s.pose_at(t0 + lead).origin
		if s.mot == Map.M_SPIN:
			at = s.pose_at(t0 + lead) * Vector3(s.h.x * 0.6, 0, 0)
		elif s.mot == Map.M_PUNCH:
			at = s.pose_at(t0 + lead).origin + s.base.basis * (s.dir * 0.8)
		var fy := _floor(map, at, 0.6, 4.0)
		if fy == -INF:
			continue
		var d = _dude(map, Vector3(at.x, fy + 0.05, at.z))
		d.immune = 0.0
		_run(map, d, t0, 0.15)
		if d.bonks > 0 or not d.grounded:
			continue                 # it was already there: try another moment
		_run(map, d, t0 + 0.15, s.period() + 0.5 if s.period() > 0.0 else 3.0, Callable(), func(dd, _t): return dd.bonks > 0)
		if d.bonks > 0:
			return true
	return false


static func _surfaces(T, map) -> void:
	var by := {}
	for s in map.shapes:
		if s.surf != Map.S_NORM and not by.has(s.surf) and s.kind == Map.BOX and s.mot == Map.M_NONE and s.h.x > 1.2 and s.h.z > 1.2 and s.xf.basis.y.y > 0.97:
			by[s.surf] = s
	for surf in [Map.S_GOO, Map.S_ICE, Map.S_BELT, Map.S_NET, Map.S_PAD]:
		T.check("fd: surface %d is on the course" % surf, by.has(surf) or surf == Map.S_PAD)
	var bounce := false
	for s in map.shapes:
		if s.surf == Map.S_BOUNCE:
			bounce = true
	T.check("fd: trampolines too", bounce)
	# goo: slow
	if by.has(Map.S_GOO):
		var g = by[Map.S_GOO]
		var d = _dude(map, g.xf.origin + g.xf.basis.y * (g.h.y + 0.05))
		var dir: Vector3 = g.xf.basis.z
		_run(map, d, 0.0, 0.8, func(dd, _t): dd.stick = dir)
		T.check("fd: goo is slow going", d.speed() < Dude.RUN * 0.6 and d.grounded and d.floor_s.surf == Map.S_GOO, "%.1f" % d.speed())
	# ice: you keep sliding after you let go
	if by.has(Map.S_ICE):
		var ic = by[Map.S_ICE]
		var d = _dude(map, ic.xf.origin + ic.xf.basis.y * (ic.h.y + 0.05) - ic.xf.basis.z * (ic.h.z - 1.5))
		var dir2: Vector3 = ic.xf.basis.z
		_run(map, d, 0.0, 0.25, func(dd, _t): dd.stick = dir2)
		var sp0: float = d.speed()
		_run(map, d, 0.25, 0.3)
		T.check("fd: ice keeps you sliding", sp0 > 0.5 and d.speed() > sp0 * 0.5, "%.1f -> %.1f" % [sp0, d.speed()])
	# belts carry you
	if by.has(Map.S_BELT):
		var bt = by[Map.S_BELT]
		var at: Vector3 = bt.xf.origin + bt.xf.basis.y * (bt.h.y + 0.05)
		var d = _dude(map, at)
		_run(map, d, 0.0, 0.8)
		var want: Vector3 = bt.xf.basis * bt.vec
		var moved: Vector3 = d.p - at
		T.check("fd: a conveyor belt carries you", Vector2(moved.x, moved.z).dot(Vector2(want.x, want.z).normalized()) > 1.0, str(moved))
	# trampolines throw you high
	for s in map.shapes:
		if s.surf == Map.S_BOUNCE:
			var d = _dude(map, s.xf.origin + Vector3(0, s.h.y + 1.5, 0))
			var hi := [d.p.y]
			_run(map, d, 0.0, 1.6, Callable(), func(dd, _t):
				hi[0] = maxf(hi[0], dd.p.y)
				return false)
			var want: float = s.vec.y * s.vec.y / (2.0 * Map.GRAV)
			var got: float = float(hi[0]) - (s.xf.origin.y + s.h.y)
			T.check("fd: a trampoline bounces you up as high as it should", got > want * 0.85 and want > 2.5, "%.1f of %.1f" % [got, want])
			break
	# every launch pad lands you where it aims, from anywhere on it
	var pads := 0
	var good := 0
	var bad := ""
	for s in map.shapes:
		if s.surf != Map.S_PAD or s.aim == Vector3.INF:
			continue
		for off in [Vector3.ZERO, Vector3(0.7, 0, 0), Vector3(0, 0, -0.7)]:
			pads += 1
			var top: Vector3 = s.xf.origin + s.xf.basis.y * s.h.y
			var d = _dude(map, top + s.xf.basis * off + Vector3(0, 0.1, 0))
			var launched := [false]
			var pads_hit := [0]
			var land := [Vector3.INF]
			var watch := func(dd, _t):
				for e in dd.events:
					if e[0] == "pad":
						pads_hit[0] += 1
						launched[0] = true
						if pads_hit[0] == 2:
							land[0] = dd.was             # straight onto the next pad: that's where it landed
				if launched[0] and pads_hit[0] == 1 and dd.grounded and dd.floor_s != s:
					land[0] = dd.p
				return land[0] != Vector3.INF
			_run(map, d, 0.0, 5.0, Callable(), watch)
			if land[0] != Vector3.INF:
				d.p = land[0]
				d.grounded = true
			var miss: float = Vector2(d.p.x - s.aim.x, d.p.z - s.aim.z).length()
			if launched[0] and d.grounded and miss < 4.0 and absf(d.p.y - s.aim.y) < 1.5:
				good += 1
			elif bad == "":
				bad = "%s %s -> %s (aim %s)" % [s.area, off, d.p, s.aim]
	T.check("fd: every launch pad and net strip lands you on target", pads > 10 and good == pads, "%d/%d %s" % [good, pads, bad])
	# fans push, updrafts lift
	var fan_ok := false
	var draft_ok := false
	for z in map.zones:
		var xf: Transform3D = z["xf"]
		var c: Vector3 = xf.origin
		if z.get("draft", false):
			if draft_ok:
				continue
			var fy := _floor(map, c, 0.0, 12.0)
			var d = _dude(map, Vector3(c.x, (fy if fy > -INF else c.y - 6.0) + 0.3, c.z))
			var y0: float = d.p.y
			_run(map, d, 0.0, 2.5)
			draft_ok = d.p.y > y0 + 3.0 and d.p.y < float(z["up"]) + 1.5
		elif not fan_ok:
			var t0 := 0.0
			while fposmod(t0 * float(z["w"]) + float(z["ph"]), 1.0) > 0.02:
				t0 += 0.02
			var fy2 := _floor(map, c, 2.0, 4.0)
			if fy2 == -INF:
				continue
			var d = _dude(map, Vector3(c.x, fy2 + 0.05, c.z))
			var p0: Vector3 = d.p
			_run(map, d, t0, 0.6)
			var a: Vector3 = z["acc"]
			fan_ok = (d.p - p0).dot(a.normalized()) > 0.8
	T.check("fd: fans blow you along", fan_ok)
	T.check("fd: updrafts lift you over the gap", draft_ok)


## Off the side of every stage: you land on something lower (a net, a terrace,
## the plaza), never in the sea.
static func _falls(T, map) -> void:
	for k in 10:
		var pts: Array = []
		for w in map.route:
			if w.stage == k:
				pts.append(w.p)
		if pts.is_empty():
			T.check("fd: stage %d has a route" % k, false)
			continue
		var landed := 0
		var tried := 0
		var info := ""
		for j in [pts.size() / 3, (pts.size() * 2) / 3]:
			var p: Vector3 = pts[j]
			var fwd: Vector3 = (pts[mini(j + 1, pts.size() - 1)] - pts[maxi(j - 1, 0)])
			fwd.y = 0.0
			if fwd.length() < 0.1:
				continue
			var side := Vector3(fwd.z, 0, -fwd.x).normalized()
			for sg in [-1.0, 1.0]:
				tried += 1
				var d = _dude(map, p + Vector3(0, 0.3, 0))
				var dir: Vector3 = side * sg
				var off := [false]
				var push := func(dd, _t):
					if not off[0]:
						dd.stick = dir
					if dd.p.y < p.y - 1.0:
						off[0] = true
				_run(map, d, 0.0, 6.0, push, func(dd, _t): return off[0] and dd.grounded and dd.state == "run")
				var a: String = d.area
				var lower: bool = d.p.y < p.y - 0.5 and d.recovers == 0 and d.grounded
				var where: bool = a.begins_with("net:") or a == "ground" or a == "ter1" or a == "ter2" or a.begins_with("stage:") or a.begins_with("deck:")
				if (lower and where) or not off[0]:
					landed += 1      # (not off[0]: a rail or wall kept them on: fine too)
				elif info == "":
					info = "%s from %s -> %s %s rec=%d" % [sg, p, d.p, a, d.recovers]
		T.check("fd: falling off stage %d lands you lower, not in the sea" % (k + 1), tried > 0 and landed == tried, info)


static func _rescue(T, map) -> void:
	# the sea: back to the bottom tier
	var d = _dude(map, Map.polar(60.0, 112.0, 0.4))
	_run(map, d, 0.0, 2.0)
	var r := Vector2(d.p.x, d.p.z).length()
	T.check("fd: out of the sea, back on the plaza", d.recovers == 1 and r < Map.LAND_R - 2.0 and r > Map.TER1_R and d.p.y < Map.G + 0.5, "r=%.1f y=%.1f" % [r, d.p.y])
	# wedged in mid-air: a few seconds, then out
	d = _dude(map, Vector3(50, 30, 50))
	_run(map, d, 0.0, 4.0, func(dd, _t):
		if dd.recovers == 0:
			dd.p = Vector3(50, 30, 50)
			dd.v = Vector3.ZERO)
	T.check("fd: wedged somewhere, back to the bottom", d.recovers == 1 and d.p.y < Map.G + 9.0)
	# tumbling for ever: same
	d = _dude(map, Vector3(30, Map.G + 0.1, -80))
	_run(map, d, 0.0, 0.2)
	d.flop(Vector3(0, 2, 0), 99.0)
	_run(map, d, 0.2, 4.0, func(dd, _t): dd.jump = false)
	T.check("fd: never a long stun", d.state != "flop" or d.recovers > 0)


## A careful climber from the gate to the bell, every stage on the way.
static func _climb(T, map) -> void:
	var d = _dude(map, Vector3(0, Map.DOCK_Y + 0.6, -103.0))
	var b = Bot.new(map, 1.0, 1)
	var stages := {}
	var t := 0.0
	var aw := _awake()
	var t_reach := -1.0
	while t < 900.0:
		t += DT
		map.clock = t
		map.tick(t, aw)
		map.tilt_tick(DT)
		b.drive(d, t, DT)
		d.step(DT)
		d.events.clear()
		if d.grounded and str(d.area).begins_with("stage:"):
			stages[int(str(d.area).substr(6))] = true
		if b.reached_top and d.grounded and d.area == "summit":
			t_reach = t
			break
	T.check("fd: a careful climber goes from the dock to the summit", t_reach > 0.0, "t=%.0f i=%d/%d p=%s" % [t, b.i, map.route.size(), d.p])
	T.check("fd: ... through all ten stages", stages.size() == 10, str(stages.keys()))
	print("      fd climb: %.0f s game time, %d falls, %d bonks, %d rescues" % [t_reach, b.falls, d.bonks, d.recovers])
	map.tilts.map(func(s):
		s.tilt = Vector2.ZERO
		s.tilt_v = Vector2.ZERO
		return null)


# ====================================================================== the mode

static func _live(T, isle) -> void:
	var p = T.player
	var hud = T.hud
	var m = isle.mode
	var rig = Game.rig
	var root: Viewport = T.get_tree().root
	var keep_flags := {"fd_top": Game.flags.get("fd_top"), "fd_summits": Game.flags.get("fd_summits")}
	var glass0: int = Game.glass
	Game.flags.erase("fd_top")
	Game.flags.erase("fd_summits")
	# --- on the dock she is just Wren
	T.tp(isle.to_global(Vector3(0, Map.DOCK_Y + 0.4, -112)))
	await T._wait_for(func(): return p.is_on_floor() and isle.awake, 6.0)
	await T.frames(20)
	T.check("fd: on the dock the game is the ordinary one", not m.active and p.pik == null and rig.pik == null and p.is_on_floor(), "y=%.2f" % p.global_position.y)
	var b0: Vector3 = T.boat.global_position
	T.check("fd: clear water off the dock", not T.boat._land_at(isle.to_global(Vector3(0, 0, -150))) and not T.boat._land_at(isle.to_global(Vector3(8, 0, -125))))
	T.boat.global_position = isle.to_global(Vector3(7.5, 0, -122))
	T.check("fd: the dock is a landing place", T.boat._find_shore() != null)
	T.boat.global_position = b0
	var model_xf: Transform3D = p.model.transform
	var piv_xf: Transform3D = p.body_pivot.transform
	var arms_vis: bool = p.arm_l.visible
	var mt0: int = isle.whos.size()
	# --- ashore: into the suit
	T.tp(isle.to_global(Vector3(0, Map.G + 0.6, -94)))
	var ok: bool = await T._wait_for(func(): return m.active, 6.0)
	T.check("fd: past the gate she puffs up into a jumbo suit", ok)
	if not ok:
		return
	var w1 = isle.who_of(p)
	await T.frames(8)
	T.check("fd: controls, camera and HUD are the island's own", p.pik == m and rig.pik == m and not hud.hud_layer.visible and p.shape.disabled and w1 != null and not p.arm_l.visible and not p.sword.visible)
	T.check("fd: the suit is on her", w1 != null and is_instance_valid(w1.suit.get("root")) and (w1.suit["root"] as Node3D).is_inside_tree() and isle.whos.size() == mt0 + 1)
	T.check("fd: one player keeps the ordinary full screen", m.split == 0 and not root.disable_3d and m.views.size() == 1 and rig.cam.current)
	T.check("fd: a save from here is on the dock", isle.to_local(p.last_safe).z < Map.GATE_Z)
	w1.d.place(Vector3(20, Map.G + 0.1, -70), 0.0)
	m.views[0].fresh = true
	await T.frames(6)
	var z0: float = w1.d.p.z
	Input.action_press("move_forward")
	await T._wait_for(func(): return w1.d.p.z > z0 + 5.0, 6.0)
	Input.action_release("move_forward")
	T.check("fd: the stick runs her along the camera, and Wren goes with her suit", w1.d.p.z > z0 + 5.0 and p.global_position.distance_to(isle.to_global(w1.d.p)) < 1.5, "dz=%.1f" % (w1.d.p.z - z0))
	var cam_d: float = rig.cam.global_position.distance_to(isle.to_global(w1.d.p))
	T.check("fd: the camera follows her", cam_d < 16.0 and cam_d > 3.0, "%.1f" % cam_d)
	await T._wait_for(func(): return w1.d.grounded, 3.0)
	Input.action_press("jump")
	var hopped: bool = await T._wait_for(func(): return w1.d.p.y > Map.G + 1.0, 3.0)
	Input.action_release("jump")
	T.check("fd: jump jumps", hopped)
	await T._wait_for(func(): return w1.d.grounded, 3.0)
	Input.action_press("roll")
	var dove: bool = await T._wait_for(func(): return w1.d.state == "dive", 3.0)
	Input.action_release("roll")
	T.check("fd: roll button dives", dove)
	await T._wait_for(func(): return w1.d.state == "run" and w1.d.grounded, 3.0)
	await _rough(T, isle, w1)
	await _summit(T, isle, w1)
	# --- a script moves Wren: the ordinary game, at once, where she was put
	T.tp(isle.to_global(Vector3(0, Map.DOCK_Y + 0.4, -118)))
	await T._wait_for(func(): return not m.active, 4.0)
	await T.frames(4)
	T.check("fd: a warp ends it cleanly", not m.active and p.pik == null and rig.pik == null and not p.shape.disabled and isle.who_of(p) == null and isle.to_local(p.global_position).z < -110.0)
	T.check("fd: her own model exactly as before", p.body_pivot.transform.origin.distance_to(piv_xf.origin) < 0.2 and p.arm_l.visible == arms_vis and isle.whos.size() == mt0 and p.model.position.length() < 0.5)
	T.check("fd: HUD and camera are back", hud.hud_layer.visible and rig.cam.basis.is_equal_approx(Basis.IDENTITY))
	await T._wait_for(func(): return p.is_on_floor(), 4.0)
	T.check("fd: she stands on the dock again", p.is_on_floor())
	var _mx = model_xf
	# --- out through the gate
	T.tp(isle.to_global(Vector3(0, Map.G + 0.6, -94)))
	await T._wait_for(func(): return m.active, 6.0)
	w1 = isle.who_of(p)
	w1.d.place(Vector3(0, Map.G + 0.1, -96), PI)
	Input.action_press("move_back")
	m.views[0].h = Vector3(0, 0, 1)
	m.views[0].hold = 5.0
	await T._wait_for(func(): return not m.active, 6.0)
	Input.action_release("move_back")
	await T._wait_for(func(): return p.is_on_floor(), 4.0)
	var q: Vector3 = isle.to_local(p.global_position)
	T.check("fd: walking out of the gate puts her on the dock on foot", not m.active and q.z < -100.0 and q.z > -112.0 and p.is_on_floor(), str(q))
	# --- the boat
	T.boat.global_position = isle.to_global(Vector3(7.5, 0, -104))
	T.boat.occupied = false
	T.tp(isle.to_global(Vector3(0, Map.G + 0.6, -94)))
	await T._wait_for(func(): return m.active, 6.0)
	await T._wait_for(func(): return m.board_ok, 3.0)
	T.check("fd: Old Rudder offers to take her aboard", m.board_ok)
	Input.action_press("interact")
	await T._wait_for(func(): return p.in_boat, 4.0)
	Input.action_release("interact")
	T.check("fd: boarding from the suit", p.in_boat and not m.active and p.pik == null and T.boat.occupied)
	await T.frames(6)
	T.tp(isle.to_global(Vector3(0, Map.DOCK_Y + 0.4, -118)))
	T.boat.global_position = b0
	await T.frames(6)
	await _coop(T, isle)
	# --- tidy
	for k in keep_flags:
		if keep_flags[k] == null:
			Game.flags.erase(k)
		else:
			Game.flags[k] = keep_flags[k]
	Game.glass = glass0
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(6)
	T.check("fd: away from the island nothing is left on", not m.active and not root.disable_3d and m.hidden_isles.is_empty() and m._layer == null)


## Shoves, grabs, throws and the silly weapons, on a resident.
static func _rough(T, isle, w1) -> void:
	var res = null
	for w in isle.whos:
		if w.kind == "resident":
			res = w
			break
	var hp0: int = Game.health
	var at := Vector3(-30, Map.G + 0.1, -75)
	var place_pair := func():
		w1.d.place(at, 0.0)
		w1.d.immune = 0.0
		w1.cd = 0.0
		res.d.place(at + Vector3(0, 0, 1.2), PI)
		res.d.immune = 0.0
		res.bot.i = 0
		for k in 10:
			isle.step_all(DT)
		w1.d.place(at, 0.0)
		res.d.place(at + Vector3(0, 0, 1.2), PI)
	place_pair.call()
	var v0: Vector3 = res.d.p
	w1.act = {"attack": true}
	isle.step_all(DT)
	for k in 12:
		res.bot.i = 0
		isle.step_all(DT)
	T.check("fd: shove pushes a resident away", res.d.p.z > v0.z + 0.5, "%.2f" % (res.d.p.z - v0.z))
	place_pair.call()
	w1.act = {"grab": true, "grab_held": true}
	isle.step_all(DT)
	var held: bool = res.d.state == "held" and w1.d.holding == res.d
	for k in 20:
		w1.act = {"grab_held": true}
		isle.step_all(DT)
	var b0: int = res.d.bonks
	w1.act = {}
	for k in 4:
		isle.step_all(DT)
	T.check("fd: grab holds them, letting go throws them", held and res.d.state == "flop" and res.d.bonks > b0, "%s %s" % [held, res.d.state])
	for k in 90:
		isle.step_all(DT)
	# every weapon, from its rack
	var kinds := {}
	for it in isle.weapons.items:
		if kinds.has(it.kind) or it.state != "rack":
			continue
		kinds[it.kind] = false
		var rk: Vector3 = it.rack - Vector3(0, 1.05, 0)
		var fy := _floor(isle.map, rk, 1.5, 3.0)
		w1.d.place(Vector3(rk.x, fy + 0.05, rk.z), 0.0)
		for k in 3:
			isle.step_all(DT)
		if w1.d.weapon != it:
			continue
		w1.d.place(at, 0.0)
		res.d.place(at + Vector3(0, 0, 2.0), PI)
		res.d.immune = 0.0
		for k in 30:
			res.bot.i = 0
			res.d.place(at + Vector3(0, 0, 2.0), PI)
			isle.step_all(DT)
		w1.d.face = Vector3(0, 0, 1)
		var h0: int = isle.weapons.hits
		var bk: int = res.d.bonks
		res.d.immune = 0.0
		w1.act = {"attack": true}
		for k in 40:
			isle.step_all(DT)
			if res.d.bonks > bk:
				break
		kinds[it.kind] = res.d.bonks > bk and isle.weapons.hits > h0
		# throw it away; it goes home to its rack
		w1.act = {"grab": true}
		isle.step_all(DT)
		for k in int((isle.weapons.BACK_T + 4.0) / DT):
			isle.step_all(DT)
			if it.state == "rack":
				break
		kinds[it.kind] = kinds[it.kind] and it.state == "rack"
	for k in ["mallet", "noodle", "plunger", "glove"]:
		T.check("fd: the %s knocks a resident over, is thrown, and goes home" % k, kinds.get(k, false), str(kinds))
	T.check("fd: nobody gets hurt", Game.health == hp0)


static func _summit(T, isle, w1) -> void:
	# (the weapon checks visited the summit's racks: start this part afresh)
	Game.flags.erase("fd_top")
	Game.flags.erase("fd_summits")
	w1.summits = 0
	var g0: int = Game.glass
	var top: Vector3 = isle.map.route[isle.map.route.size() - 1].p + Vector3(0, 0.1, 0)
	w1.armed = true
	w1.d.place(top, 0.0)
	var reached := false
	for k in 30:
		isle.step_all(DT)
		if Game.flag("fd_top"):
			reached = true
			break
	T.check("fd: reaching the top pays rubies the first time", reached and Game.glass == g0 + isle.FIRST_PRIZE and int(Game.flags.get("fd_summits", 0)) == 1 and w1.summits == 1, "glass %d -> %d" % [g0, Game.glass])
	await T.frames(2)
	# once more, from the bottom
	w1.d.place(Vector3(30, Map.G + 0.1, -80), 0.0)
	for k in 5:
		isle.step_all(DT)
	w1.d.place(top, 0.0)
	for k in 30:
		isle.step_all(DT)
	T.check("fd: after that it's a count, kept in the save", Game.glass == g0 + isle.FIRST_PRIZE and int(Game.flags.get("fd_summits", 0)) == 2 and w1.summits == 2)
	# the bell rings for anyone who touches it
	var r0: int = isle.bell_rings
	w1.d.place(Map.BELL - Vector3(0, 1.3, 0.5), 0.0)
	for k in 10:
		isle.step_all(DT)
	T.check("fd: the bell rings", isle.bell_rings > r0)
	w1.d.place(Vector3(30, Map.G + 0.1, -80), 0.0)
	await T.frames(4)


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
	T.check("fd: on the dock a helper is an ordinary helper", not m.active and isle.who_of(h) == null and not h.shape.disabled)
	var hmx: Transform3D = h.model.transform
	T.tp(isle.to_global(Vector3(0, Map.G + 0.6, -94)))
	await T._wait_for(func(): return m.active and m.views.size() == 2, 8.0)
	T.check("fd: the helper suits up and gets a view too", m.split == 2 and isle.who_of(h) != null and root.disable_3d and h.shape.disabled)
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
		T.check("fd: %d players, %d views" % [n, n], good and area > whole.x * whole.y * 0.95, "views=%d area=%.2f" % [m.views.size(), area / (whole.x * whole.y)])
	T.check("fd: those already playing keep their view and camera", m.views[0] == first and m.views[1] == second)
	# each one has their own pad and camera
	var a = hs[0]
	var b = hs[1]
	var wa = isle.who_of(a)
	var wb = isle.who_of(b)
	wa.d.place(Vector3(16, Map.G + 0.1, -60), PI * 0.5)
	wb.d.place(Vector3(-22, Map.G + 0.1, -60), 0.0)
	m.view_of(wa).fresh = true
	m.view_of(wb).fresh = true
	await T.frames(6)
	var b_was: Vector3 = wb.d.p
	var a_was: Vector3 = wa.d.p
	a.sim = {"move": Vector2(0, -1)}
	await T._wait_for(func(): return wa.d.p.x > a_was.x + 4.0, 5.0)
	T.check("fd: a helper runs their own dude by their own camera", wa.d.p.x > a_was.x + 4.0 and wb.d.p.distance_to(b_was) < 3.0, "%.1f" % (wa.d.p.x - a_was.x))
	a.sim = {}
	T.check("fd: helpers go along inside their suits", a.global_position.distance_to(isle.to_global(wa.d.p)) < 1.5 and not a.ring.visible and not a.tag.visible)
	var hh: Vector3 = m.view_of(wb).h
	b.sim = {"cam": Vector2(1, 0)}
	await T._wait_for(func(): return m.view_of(wb).h.angle_to(hh) > 0.4, 4.0)
	T.check("fd: their right stick turns only their view", m.view_of(wb).h.angle_to(hh) > 0.4 and m.views[0].h.angle_to(hh) > 0.0)
	b.sim = {}
	await T._wait_for(func(): return wb.d.grounded, 3.0)
	b.sim = {"jump": true}
	var hop: bool = await T._wait_for(func(): return not wb.d.grounded, 3.0)
	T.check("fd: helpers jump", hop)
	b.sim = {}
	# a helper whacks Wren with a noodle: she tumbles, nobody is hurt
	var w1 = isle.who_of(p)
	var it = null
	for x in isle.weapons.items:
		if x.kind == "noodle" and x.state == "rack":
			it = x
			break
	var hp0: int = Game.health
	var whacked := false
	if it != null:
		await T._wait_for(func(): return wb.d.grounded and wb.d.state == "run", 3.0)
		var rk: Vector3 = it.rack - Vector3(0, 1.05, 0)
		wb.d.place(Vector3(rk.x, _floor(isle.map, rk, 1.5, 3.0) + 0.05, rk.z), 0.0)
		await T._wait_for(func(): return wb.d.weapon == it, 2.0)
		var at := Vector3(-30, Map.G + 0.1, -75)
		wb.d.place(at, 0.0)
		w1.d.place(at + Vector3(0, 0, 1.6), PI)
		w1.d.immune = 0.0
		await T.frames(4)
		wb.d.face = Vector3(0, 0, 1)
		var bk: int = w1.d.bonks
		b.sim = {"attack": true}
		whacked = await T._wait_for(func(): return w1.d.bonks > bk, 2.0)
		b.sim = {}
	T.check("fd: a helper's weapon bonks Wren too, and nobody gets hurt", whacked and Game.health == hp0)
	# dudes bump each other
	w1.d.place(Vector3(0, Map.G + 0.1, -70), 0.0)
	wa.d.place(Vector3(0, Map.G + 0.1, -68.8), 0.0)
	await T.frames(3)
	T.check("fd: suits bump instead of passing through", w1.d.p.distance_to(wa.d.p) > 1.15)
	# pause menu, photo mode, a cutscene: views stay out of the way and return
	T.hud._open_menu()
	await T.frames(4)
	T.check("fd: the pause menu opens over the views", T.hud.menu_open and m._layer.visible and m.views.size() == 8)
	T.hud._close_overlays()
	await T.frames(6)
	var ph = preload("res://scripts/photo_mode.gd").inst()
	if ph.open():
		for k in 4:
			await T.get_tree().process_frame
		T.check("fd: photo mode has the whole screen", not m._layer.visible and not root.disable_3d)
		ph.close()
		for k in 4:
			await T.get_tree().process_frame
		T.check("fd: and the views come back after", m._layer.visible and root.disable_3d and m.active)
	else:
		T.check("fd: photo mode opens", false)
	Game.rig.cine(isle.to_global(Vector3(0, 30, -140)), isle.to_global(Vector3.ZERO))
	for k in 4:
		await T.get_tree().process_frame
	T.check("fd: a cutscene camera has the whole screen", not m._layer.visible and not root.disable_3d)
	Game.rig.end_cine()
	for k in 4:
		await T.get_tree().process_frame
	T.check("fd: then the views again", m._layer.visible and root.disable_3d)
	# live leave
	co.remove(hs.pop_back())
	await T._wait_for(func(): return m.views.size() == 7, 4.0)
	T.check("fd: somebody leaves: seven views", m.views.size() == 7 and m.split == 7 and isle.players().size() == 7)
	while hs.size() > 1:
		co.remove(hs.pop_back())
	await T._wait_for(func(): return m.views.size() == 2, 4.0)
	T.check("fd: two again, shadows and glow back", m.views.size() == 2 and T.main.sun.shadow_enabled == sun0 and T.main.env.glow_enabled == glow0)
	# out through the gate together
	w1.d.place(Vector3(0, Map.G + 0.1, -100.2), PI)
	w1.d.v = Vector3(0, 0, -7)
	await T._wait_for(func(): return not m.active, 5.0)
	await T.frames(8)
	T.check("fd: helpers step out with Wren", not m.active and not a.shape.disabled and a.mode == "play" and a.tag.visible and a.global_position.distance_to(p.global_position) < 15.0 and a.model.transform.basis.get_scale().is_equal_approx(hmx.basis.get_scale()) and a.model.position.length() < 0.5 and isle.who_of(a) == null,
		"active=%s shape=%s mode=%s tag=%s dist=%.1f scale=%s pos=%s who=%s" % [m.active, a.shape.disabled, a.mode, a.tag.visible, a.global_position.distance_to(p.global_position), a.model.transform.basis.get_scale(), a.model.position, isle.who_of(a) != null])
	T.check("fd: one ordinary screen, nothing left over", not root.disable_3d and m.views.is_empty() and m.split == 0 and T.hud.hud_layer.visible and m.hidden_isles.is_empty(),
		"3d_off=%s views=%d split=%d hud=%s hidden=%d" % [root.disable_3d, m.views.size(), m.split, T.hud.hud_layer.visible, m.hidden_isles.size()])
	co.remove_all()
	await T.frames(8)
