extends Node
## BIOSLOP bot brain (BOTS). Plays one bs_player like a decent human teammate.
##   const Bot = preload("res://scripts/bs_bot.gd")
##   var bot = Bot.attach(main, player)     # adds a child under the player
##   bot.enabled = false                    # hands off (releases every fake key)
## How it drives the hero: every physics frame (before the player, priority -100) it
## decides an input Dictionary shaped like BsInput.read (move, fire, jump, bomb, act,
## lock, ...) in `think()`, then writes it as fake holds on the player's device with
## BsInput.hold (works for the virtual pads 100+slot that bs_test / bs_playtest use).
## No CORE hook needed. `last` is the Dictionary of the last frame.
## What it does: walks right (or toward the fight inside lock / boss arenas), shoots the
## nearest foe with 8-way aim (L1-plant when the foe is behind or straight up), jumps
## walls <= its jump height and gaps (ray probes), climbs ledges / jump-throughs when
## stalled or the camera climbs, swims / jets in water and space, dodges enemy bullets
## (jump low ones, crouch high ones), throws goo at clusters and bosses, boards rides
## and drives them, frees captives, grabs pickups, stays on screen.
## `threat` (String) names what was closest to hurting it this frame (for death reports).

const BsInput = preload("res://scripts/bs_input.gd")

var main: Node
var p: Node3D
var device := 100
var enabled := true
var use_rides := true
var last: Dictionary = {}
var threat := ""
var note := ""              # what the brain is doing (debug / reports)
var stall := 0              # frames without forward progress (outside locks)
var cost_us := 0            # CPU spent thinking (perf reports subtract it)

var _rng := RandomNumberGenerator.new()
var _fire_on := false
var _jump_frames := 0       # >0: keep holding jump
var _jump_cd := 0
var _prev_jump := false
var _prev_act := false
var _act_cd := 0
var _bomb_cd := 60
var _best := -1.0e9
var _best_y := -1.0e9
var _climb: Vector2 = Vector2.INF   # ledge we are going for
var _climb_t := 0
var _backoff := 0
var _dodge_t := 0
var _crouch_t := 0
var _hesitate := 0
var _ray := PhysicsRayQueryParameters3D.new()
var _pt := PhysicsPointQueryParameters3D.new()
var _hold_n := 0           # frames held by a PLAYGROUND gizmo
var _wj_n := 1000             # wall-jump: frames since our last kick (steer away, then back)
var _wj_dir := 0.0
var _toy: Node3D = null    # a toy we're heading for while stalled
var _toy_t := 0
var hangs := {}            # toy kind -> times we grabbed one (reports)
var walljumps := 0
var _goal_up := false       # PILLOW BRAWL: the goal is up on a ledge
var _was_down := false      # respawn seen: reset progress tracking
var _goal_walk := false     # PILLOW BRAWL: heading for the goal (no planting to turn and shoot)
var _keys := ["left", "right", "up", "down", "fire", "jump", "bomb", "act", "lock"]


static func attach(m: Node, pl: Node3D) -> Node:
	var b = load("res://scripts/bs_bot.gd").new()
	b.main = m
	b.p = pl
	b.device = int(pl.get("device"))
	b.name = "Bot"
	pl.add_child(b)
	return b


func _ready() -> void:
	process_physics_priority = -100
	_rng.seed = 1234 + device * 77
	_ray.collision_mask = 1 | 2
	_pt.collision_mask = 1


func _exit_tree() -> void:
	release()


func release() -> void:
	BsInput.stick(device, Vector2.ZERO)
	for k in _keys:
		BsInput.hold(device, k, false)


func _physics_process(_dt: float) -> void:
	if not enabled or main == null or p == null or not is_instance_valid(p):
		return
	if str(main.get("state")) != "playing" and str(main.get("state")) != "continue":
		release()
		return
	var t0 := Time.get_ticks_usec()
	var o := think()
	last = o
	_apply(o)
	cost_us += Time.get_ticks_usec() - t0


func _apply(o: Dictionary) -> void:
	var mv: Vector2 = o.get("move", Vector2.ZERO)
	var st: Vector2 = o.get("stick", Vector2.INF)
	if st != Vector2.INF:
		# analog aim (CORE's 12-direction stick): the stick both aims and walks
		BsInput.stick(device, st)
		mv = Vector2.ZERO
	else:
		BsInput.stick(device, Vector2.ZERO)
	BsInput.hold(device, "left", mv.x < -0.5)
	BsInput.hold(device, "right", mv.x > 0.5)
	BsInput.hold(device, "up", mv.y > 0.5)
	BsInput.hold(device, "down", mv.y < -0.5)
	for k in ["fire", "jump", "bomb", "act", "lock"]:
		BsInput.hold(device, k, bool(o.get(k, false)))


# ===================================================================== brain

func think() -> Dictionary:
	var o := {"move": Vector2.ZERO, "fire": false, "jump": false, "bomb": false, "act": false, "lock": false}
	threat = ""
	if not bool(p.get("alive")) or bool(p.get("out")):
		_prev_jump = false
		note = "down"
		_was_down = true
		return o
	var pos0: Vector3 = p.global_position
	if _was_down or pos0.x < _best - 8.0 or pos0.y < _best_y - 6.0:
		# back from a respawn (or put back by a continue / teleport): progress counts from here.
		# A stale best x/y (e.g. from before dying further on, or from standing up on a sign)
		# made the bot "stalled" on open ground, so it climbed back to ledges / zips behind it
		# (M7 1-bot arcade x~230 loop).
		_was_down = false
		_best = pos0.x
		_best_y = pos0.y
		stall = 0
		_climb = Vector2.INF
		_toy = null
	_jump_cd -= 1
	_act_cd -= 1
	_ban_t -= 1
	_stuck_xt -= 1
	_bomb_cd -= 1
	var r: Rect2 = main.screen_rect()
	var pos: Vector3 = p.global_position
	var cam = main.cam
	var locked := bool(cam.get("locked"))
	var cmode := str(cam.get("mode"))
	var medium := str(p.get("medium"))
	var on_g := bool(p.get("on_ground"))
	var foes := _foes(r)
	var tgt = _pick(foes, pos)
	var blocked := false
	if tgt != null:
		blocked = not _los(pos + Vector3(0, 1.12, 0), (tgt[1] as Rect2).get_center())
	_scan_threats(pos)
	# ---------------------------------------------------------------- riding
	if p.get("in_vehicle") != null and is_instance_valid(p.get("in_vehicle")):
		return _ride(o, r, pos, foes, tgt, locked)
	# ---------------------------------------------------------------- held by a toy
	var hb = p.get("held_by")
	if hb != null and is_instance_valid(hb):
		return _hang(o, hb, tgt, pos)
	_hold_n = 0
	# ---------------------------------------------------------------- where to go
	var dir := 1.0
	var want_x := pos.x + 12.0
	note = "advance"
	if locked:
		var lx0 := float(cam.get("lock_x0")) + 2.0
		var lx1 := float(cam.get("lock_x1")) - 2.0
		if tgt != null:
			var tc: Vector2 = (tgt[1] as Rect2).get_center()
			var side := -1.0 if tc.x > pos.x else 1.0
			if tc.x < lx0 + 6.0:
				side = 1.0
			elif tc.x > lx1 - 6.0:
				side = -1.0
			var hgt := tc.y - (pos.y + 1.12)
			var dxw := 6.5 + float(int(p.get("slot")) % 2) * 2.0
			want_x = clampf(tc.x + side * dxw, lx0, lx1)
			_kite_shoot = false
			if blocked and _blocked_n > 40:
				want_x = tc.x   # it hides behind cover: go get it (jumps come from the probes)
				note = "flank"
			elif hgt > 4.0 and float(_g(tgt[0], "max_hp", 1.0)) < 40.0:
				# high flyers that keep their distance: run away, then turn, plant and fire
				# up-diagonal while it drifts across the 45-degree line (kiting)
				_kite = (_kite + 1) % 100
				if _kite < 55:
					var away := -1.0 if tc.x > pos.x else 1.0
					if (away < 0.0 and pos.x < lx0 + 3.0) or (away > 0.0 and pos.x > lx1 - 3.0):
						away = -away
					want_x = clampf(pos.x + away * 6.0, lx0, lx1)
					note = "kite (run)"
				else:
					want_x = pos.x
					_kite_shoot = true
					note = "kite (shoot)"
			elif hgt > 1.5:
				want_x = _line_up(tc, hgt, pos.x, lx0, lx1)   # a clean 45-degree (or straight-up) shot
			note = "arena fight"
		else:
			want_x = clampf(pos.x + 3.0, lx0, lx1)
			note = "arena wait"
		var bg = _brawl_goal()
		if bg is Vector2:
			want_x = clampf((bg as Vector2).x, lx0, lx1)   # PILLOW BRAWL modes: the bomb / the hill
			note = "brawl goal"
			_goal_up = (bg as Vector2).y > pos.y + 1.5 and absf((bg as Vector2).x - pos.x) < 7.0
			_goal_walk = absf(want_x - pos.x) > 0.5 or _goal_up
		else:
			_goal_up = false
			_goal_walk = false
	else:
		_goal_walk = false
	# progress / stall (outside locks)
	if pos.x > _best + 0.3 or pos.y > _best_y + 0.6:
		_best = maxf(_best, pos.x)
		_best_y = maxf(_best_y, pos.y)
		stall = 0
	elif not locked:
		stall += 1
	else:
		stall = 0
	# side quests: rides, captives, pickups (only when close and roughly level)
	var side_x = _side_quest(pos, r, locked)
	if side_x != null:
		want_x = float(side_x)
		note = "fetch"
		if _fetch_y != INF and medium == "space":
			stall = 0   # sinking to the rack isn't a stall (the fetch timeout still bans it after 6 s)
	if _want_act:
		o["act"] = true
		_want_act = false
	# camera climbs: head for ledges above
	if cmode == "y_up" or cmode == "auto_y":
		if _climb == Vector2.INF or _climb_t <= 0:
			_plan_climb(pos, medium, true)
		if _climb != Vector2.INF:
			want_x = _climb.x
			note = "climb"
	elif stall > 150 and not locked:
		if _climb == Vector2.INF or _climb_t <= 0:
			_plan_climb(pos, medium, false)
		if _climb != Vector2.INF:
			want_x = _climb.x
			note = "climb (stalled)"
	if _goal_up and locked:
		if _climb == Vector2.INF or _climb_t <= 0:
			_plan_climb(pos, medium, true)
		if _climb != Vector2.INF:
			want_x = _climb.x
			note = "brawl climb"
	_climb_t -= 1
	if _climb != Vector2.INF and pos.y > _climb.y - 0.3 and absf(pos.x - _climb.x) < 1.2:
		_climb = Vector2.INF
	# stuck a long time: back off for a run-up
	if stall > 240 and stall % 240 < 30 and not locked and medium == "air" and on_g:
		want_x = pos.x - 4.0
		note = "run-up"
	# stalled up a grotto shaft (walls both sides, slats every 2 m): down + ✕ through the slats
	# and walk out the open bottom, rather than "climbing" at a room floor it can't reach (QA4 M7 x223)
	if stall > 90 and not locked and on_g and cmode != "y_up" and cmode != "auto_y":
		var sh := _shaft_at(pos)
		if sh != Vector2.INF:
			note = "shaft drop"
			_climb = Vector2.INF
			_shaft_n += 1
			o["move"] = Vector2(0, -1)
			o["stick"] = Vector2(0, -1)
			o["jump"] = _shaft_n % 12 >= 6
			_prev_jump = bool(o["jump"])
			_act(o)
			return o
	# stalled: try a playground toy nearby (spring, chain, swing bar, zip line)
	if stall > 90 and not locked and medium != "water":
		if _toy == null or not is_instance_valid(_toy) or _toy_t <= 0:
			_toy = _find_toy(pos) if stall % 60 == 0 else null
			_toy_t = 300
		if _toy != null and is_instance_valid(_toy):
			want_x = _toy_x(_toy)
			note = "toy %s" % _toy_kind(_toy)
	_toy_t -= 1
	# don't run off the right edge; give foes ahead a little respect
	if not locked:
		want_x = minf(want_x, r.end.x - 2.0)
		if tgt != null and _hesitate <= 0:
			var tc2: Vector2 = (tgt[1] as Rect2).get_center()
			var dx2 := tc2.x - pos.x
			if dx2 > 0.0 and dx2 < 2.6 and absf(tc2.y - (pos.y + 0.9)) < 1.6 and float(_g(tgt[0], "touch_dmg", 1.0)) > 0.0:
				want_x = pos.x - 1.0   # back off from contact damage
				note = "back off"
	_hesitate -= 1
	_blocked_n = _blocked_n + 1 if blocked else 0
	var mvx := 0.0
	if absf(want_x - pos.x) > 0.35:
		mvx = signf(want_x - pos.x)
	if mvx != 0.0:
		dir = mvx
	# ---------------------------------------------------------------- aim + fire
	var aim := Vector2(float(p.get("facing")), 0)
	var lock := false
	var mvy := 0.0
	if tgt != null:
		var mz := pos + Vector3(0, 1.12, 0)
		var tc3: Vector2 = (tgt[1] as Rect2).get_center()
		var d := Vector2(tc3.x - mz.x, tc3.y - mz.y)
		var a := _snap8(d, on_g)
		if blocked and _blocked_n > 40 and locked:
			pass   # walking to it: no turning-in-place
		elif _goal_walk and mvx != 0.0 and (signf(a.x) != mvx or a.y > 0.5):
			a = Vector2(mvx, 0)   # on the way to the hill / away from the bomb: shoot ahead, keep walking
		elif _kite_shoot and locked:
			a = Vector2(signf(d.x), 1).normalized() if absf(d.x) > 1.0 else Vector2(0, 1)
			lock = true
		elif a.y > 0.5 and absf(a.x) < 0.1:
			lock = true          # straight up: plant and aim
		elif a.x != 0.0 and signf(a.x) != mvx:
			if mvx == 0.0 or d.length() < 11.0 or locked:
				lock = true      # turn around without walking away
		if lock:
			_lock_n += 1
			if _lock_n > 90 and not locked:
				_lock_n = -60    # planted too long outside an arena: walk on for a second
		elif _lock_n > 0:
			_lock_n = 0
		if _lock_n < 0:
			_lock_n += 1
			lock = false
			if a.y > 0.5:
				a = Vector2(mvx if mvx != 0.0 else 1.0, 1).normalized()
		if lock:
			mvx = 0.0
			aim = a
		else:
			if a.y > 0.5:
				mvy = 1.0
			elif a.y < -0.5 and not on_g:
				mvy = -1.0
			aim = a
		_fire_on = not _fire_on
		o["fire"] = _fire_on
		var dn := d.normalized()
		if on_g and dn.y < -0.9:
			dn = Vector2(signf(d.x) if absf(d.x) > 0.05 else float(p.get("facing")), -0.3).normalized()   # not a crouch
		if lock or mvx == 0.0 or signf(d.x) == mvx:
			o["stick"] = dn
		# goo grenades: clusters, big things, bosses
		if _bomb_cd <= 0 and int(p.get("bombs")) > 0 and not lock and absf(aim.y) < 0.5:
			var near := 0
			for f in foes:
				var c: Vector2 = (f[1] as Rect2).get_center()
				if absf(c.x - pos.x) < 9.0 and signf(c.x - pos.x) == float(p.get("facing")) and absf(c.y - pos.y) < 4.0:
					near += 1
			var big: bool = main.mission != null and main.mission.get("boss") != null and is_instance_valid(main.mission.get("boss"))
			if near >= 3 or (big and int(p.get("bombs")) > 2 and d.length() < 12.0) or (float(_g(tgt[0], "hp", 1.0)) >= 9.0 and d.length() < 10.0):
				o["bomb"] = true
				_bomb_cd = 75
	else:
		# nothing to shoot: tap fire now and then (crates, captives in the way)
		_fire_on = not _fire_on and _rng.randf() < 0.3
		o["fire"] = _fire_on
	# ---------------------------------------------------------------- dodge
	var dodge := _dodge(pos, on_g)
	if dodge == "crouch" and on_g:
		_crouch_t = 10
	_crouch_t -= 1
	if _crouch_t > 0 and on_g and not lock:
		mvy = -1.0
		mvx = 0.0
		o["stick"] = Vector2(0, -1)
	# ---------------------------------------------------------------- jump / swim
	var want_jump := false
	var hold_frames := 18
	var surf := medium == "air" and not on_g and str(main.medium_at(pos + Vector3(0, -0.4, 0))) == "water"
	if medium == "water" or medium == "space" or (surf and (_wall_ahead(pos, dir, 6.0) > 0.0 or stall > 40)):
		var gy := _ground_below(pos, 30.0)
		var want_y := gy + 2.2
		if _climb != Vector2.INF:
			want_y = _climb.y + 1.0
		if _wall_ahead(pos, dir, 2.2) > 0.0 or stall > 40:
			want_y = pos.y + 3.0
		if tgt != null and locked:
			want_y = clampf((tgt[1] as Rect2).get_center().y - 0.5, gy + 1.0, r.end.y - 3.0)
		if medium == "space" and note == "fetch" and _fetch_y != INF:
			want_y = _fetch_y   # down to the pod rack
		if (medium == "water" or (not on_g and str(main.medium_at(pos + Vector3(0, -0.4, 0))) == "water")) and (_wall_ahead(pos, dir, 6.0) > 0.0 or stall > 40):
			# climbing out at a wall: hold ✕ (re-press every half second), like the probe
			_swim_n += 1
			o["jump"] = _swim_n % 12 >= 3   # mash: the leap-out needs a fresh press with the head up
			_prev_jump = bool(o["jump"])
			o["move"] = Vector2(dir, 0)
			o["lock"] = false
			_act(o)
			return o
		if medium == "water":
			if pos.y < want_y and float(p.get("velocity").y) < 0.5 and _jump_cd <= 0:
				want_jump = true
				hold_frames = 3
				_jump_cd = 9
		else:
			o["jump"] = pos.y < want_y
			if o["jump"] and not _prev_jump and _jump_cd <= 0:
				_jump_cd = 12
			_prev_jump = bool(o["jump"])
			o["move"] = Vector2(mvx, mvy)
			o["lock"] = lock
			_act(o)
			return o
	elif on_g:
		_wj_dir = 0.0
		if dodge == "jump":
			want_jump = true
			hold_frames = 10
		elif mvx != 0.0 and not lock:
			var reach := _reach_h(medium)   # jump + double jump (the air branch fires the second one)
			var wall := _wall_ahead(pos, dir, reach + 1.5)
			if wall > 0.0 and wall <= reach:
				want_jump = true
			elif wall > reach and _climb == Vector2.INF:
				_plan_climb(pos, medium, false)
			if _gap_ahead(pos, dir):
				want_jump = true
		if _climb != Vector2.INF and absf(_climb.x - pos.x) < 1.6 and _climb.y > pos.y + 0.4:
			want_jump = true
		if _toy != null and is_instance_valid(_toy) and note.begins_with("toy") and absf(_toy_x(_toy) - pos.x) < 0.8:
			if _toy_kind(_toy) == "chain":
				mvy = 1.0
				o["stick"] = Vector2(0, 1)
			else:
				want_jump = true
				hold_frames = 20
		if stall > 30 and stall < 150 and stall % 16 == 0:
			want_jump = true   # hold right + hop, like a human mashing
		elif stall >= 150 and stall % 45 == 0:
			want_jump = true
	elif not on_g and (medium == "air" or medium == "lowgrav"):
		# DOUBLE / TRIPLE JUMP (bs_player): only on purpose, near the top of the jump, when a
		# ledge we're climbing to or a wall in our way is still above our feet. Every other air
		# frame leaves ✕ released, so no stray presses turn into double jumps.
		var vy := float(p.get("velocity").y)
		if not bool(p.get("wall_sliding")) and not _prev_jump and _jump_frames <= 0 and p.get("held_by") == null:
			var need := false
			if _climb != Vector2.INF and absf(_climb.x - pos.x) < 2.6 and _climb.y > pos.y + 0.35:
				need = true
			elif mvx != 0.0 and not lock and _wall_ahead(pos, dir, 8.0) > 0.35:
				need = true
			if need and int(_g(p, "air_jumps", 0)) > 0 and vy < 1.2:
				_jump_frames = 10       # the double jump (always full height)
				_jump_cd = 6
				note = "double jump"
			elif need and bool(_g(p, "_tj_ready", false)) and int(_g(p, "air_jumps", 0)) <= 0 and absf(vy) <= 3.0:
				_jump_frames = 30       # the triple jump, held so it isn't jump-cut
				_jump_cd = 6
				note = "triple jump"
		# wall-jump: sliding down a climbable wall while we need to go up -> kick, steer away, come back
		_wj_n += 1
		if bool(p.get("wall_sliding")) and (stall > 20 or _climb != Vector2.INF or cmode == "y_up" or _wall_ahead(pos, dir, 30.0) > _jump_h(medium)) and _jump_cd <= 0 and not _prev_jump:
			want_jump = true
			hold_frames = 14
			_wj_n = 0
			_wj_dir = dir
			walljumps += 1
		if _wj_dir != 0.0 and _wj_n < 10:
			mvx = -_wj_dir
			o.erase("stick")
		elif _wj_dir != 0.0 and _wj_n < 40:
			mvx = _wj_dir
			o.erase("stick")
	var fresh := false
	if want_jump and _jump_cd <= 0 and not _prev_jump:
		_jump_frames = hold_frames
		_jump_cd = 14
		fresh = true
	var jh := false
	if _jump_frames > 0:
		_jump_frames -= 1
		jh = true
	if jh and _prev_jump and fresh:
		jh = false   # need a released frame before a new press
	o["jump"] = jh
	_prev_jump = jh
	o["move"] = Vector2(mvx, mvy)
	o["lock"] = lock
	_act(o)
	return o


## Best spot on the floor to hit a high target with 8-way aim: 45 degrees from either
## side if it fits in [x0, x1], else straight under it. Hovering foes drift, so it re-picks
## every frame.
func _line_up(tc: Vector2, hgt: float, px: float, x0: float, x1: float) -> float:
	var best := tc.x
	var bd := INF
	for c in [tc.x - hgt, tc.x + hgt]:
		if c >= x0 and c <= x1:
			var d := absf(c - px)
			if d < bd:
				bd = d
				best = c
	return clampf(best, x0, x1)


func _act(o: Dictionary) -> void:
	var a: bool = o.get("act", false)
	if a and _prev_act:
		a = false
	o["act"] = a
	_prev_act = a


# ===================================================================== riding

func _ride(o: Dictionary, r: Rect2, pos: Vector3, foes: Array, tgt, locked: bool) -> Dictionary:
	var v: Node3D = p.get("in_vehicle")
	note = "ride"
	var occ: Array = v.get("occupants") if v.get("occupants") is Array else []
	var seat := occ.find(p)
	var vp := v.global_position
	var aim := Vector2.RIGHT
	if tgt != null:
		var tc: Vector2 = (tgt[1] as Rect2).get_center()
		aim = Vector2(tc.x - vp.x, tc.y - (vp.y + 1.5)).normalized()
	_fire_on = not _fire_on
	o["fire"] = _fire_on and tgt != null or (_fire_on and _rng.randf() < 0.2)
	if seat > 0:
		o["move"] = aim
		return o
	var want_x := vp.x + 12.0
	if locked:
		var rx0 := float(main.cam.get("lock_x0")) + 3.0
		var rx1 := float(main.cam.get("lock_x1")) - 3.0
		want_x = vp.x
		if tgt != null:
			# stand off 8 m on the open side (always "left of it" pinned rides to the wall right
			# over a hero it could no longer hit: PILLOW BRAWL 1v1 stalls)
			var rtc := (tgt[1] as Rect2).get_center().x
			var rside := -1.0 if rtc > vp.x else 1.0
			if rtc + rside * 8.0 < rx0:
				rside = 1.0
			elif rtc + rside * 8.0 > rx1:
				rside = -1.0
			want_x = clampf(rtc + rside * 8.0, rx0, rx1)
	want_x = minf(want_x, r.end.x - 3.0)
	var mvx := 0.0
	if absf(want_x - vp.x) > 0.6:
		mvx = signf(want_x - vp.x)
	var mvy := 0.0
	var fly := bool(v.get("can_fly")) or (bool(v.get("can_swim")) and str(v.get("medium")) == "water")
	var bs: Vector2 = v.get("box_size") if v.get("box_size") is Vector2 else Vector2(3, 2)
	if fly:
		var gy := _ground_below(vp, 14.0)
		if gy > vp.y - 13.9:
			_last_gy = gy
		else:
			gy = _last_gy   # nothing below (open space): keep to the last floor we saw
		var wy := gy + 3.0
		if tgt != null:
			wy = (tgt[1] as Rect2).get_center().y - 0.5
		if _wall_ahead(vp, maxf(mvx, 0.0) if mvx != 0.0 else 1.0, 6.0, bs.x * 0.5 + 0.5) > 0.0:
			wy = vp.y + 4.0
		wy = clampf(wy, r.position.y + 2.0, r.end.y - 3.0)
		if absf(wy - vp.y) > 0.6:
			mvy = signf(wy - vp.y)
		# aim comes from facing for most fliers; stick = move
		o["move"] = Vector2(mvx, mvy)
	else:
		if tgt != null and absf(aim.y) > 0.4:
			mvy = signf(aim.y)
		o["move"] = Vector2(mvx, mvy).normalized() if mvy != 0.0 else Vector2(mvx, 0)
		var jump := false
		if mvx != 0.0:
			var wall := _wall_ahead(vp, mvx, 6.0, bs.x * 0.5 + 0.4)
			if wall > 0.0 and wall < 4.0:
				jump = true
			if _gap_ahead(vp, mvx, bs.x * 0.5 + 0.8):
				jump = true
		if stall > 45 and stall % 45 == 0:
			jump = true
		if jump and _jump_cd <= 0 and not _prev_jump:
			_jump_frames = 16
			_jump_cd = 20
		var jh := _jump_frames > 0
		if jh:
			_jump_frames -= 1
		o["jump"] = jh
		_prev_jump = jh
	if vp.x > _best + 0.3:
		_best = vp.x
		stall = 0
	elif not locked:
		stall += 1
	# a ride that can't get on (wall, pit, water it can't swim): hop out like a human would
	if stall > 150 and not locked and _act_cd <= 0:
		o["act"] = true
		_act_cd = 30
		_ban = v
		_ban_t = 1000000
		# remember WHERE it got stuck: any ride parked here is stuck the same way (QA M2 x428:
		# four bots swapped between two stuck subs, hop out of one, straight into the other)
		_stuck_x = vp.x
		_stuck_xt = 1200
		stall = 0
		note = "hop out (ride stuck)"
	_act(o)
	# shells / missiles now and then (never together with jump: that's the kamikaze)
	if _bomb_cd <= 0 and tgt != null and not bool(o.get("jump", false)):
		o["bomb"] = true
		_bomb_cd = 90
	return o


# ===================================================================== senses

func _g(n, k: String, dflt):
	if n == null or not is_instance_valid(n):
		return dflt
	var v = n.get(k)
	return dflt if v == null else v


## Live team-1 hittables on (or just off) screen: [[node, Rect2]].
func _foes(r: Rect2) -> Array:
	var out: Array = []
	var rr := r.grow(1.0)
	if bool(main.get("brawl")):
		# PILLOW BRAWL (ARENA): the other living heroes are the targets
		for q in get_tree().get_nodes_in_group("bs_player"):
			if q == p or not is_instance_valid(q) or not bool(_g(q, "alive", false)):
				continue
			var qb: Rect2 = q.bs_box()
			if rr.intersects(qb):
				out.append([q, qb])
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if not is_instance_valid(n):
			continue
		var tm = n.get("team")
		if tm == null or int(tm) != 1:
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		if bool(_g(n, "hidden_box", false)):
			continue
		var b: Rect2 = n.bs_box()
		if b.size.x <= 0.0 or not rr.intersects(b):
			continue
		out.append([n, b])
	return out


func _pick(foes: Array, pos: Vector3):
	var best = null
	var bd := INF
	var me := Vector2(pos.x, pos.y + 1.0)
	var brawl := bool(main.get("brawl"))
	var chase := _brawl_chase() if brawl else -1
	for f in foes:
		var c: Vector2 = (f[1] as Rect2).get_center()
		var d := me.distance_to(c)
		if c.x < me.x and not brawl:
			d *= 1.4      # prefer what's ahead
		if chase >= 0 and (f[0] as Node).is_in_group("bs_player") and int(_g(f[0], "slot", -9)) == chase:
			d *= 0.25     # KING OF THE SLOP HILL: bonk whoever is running away with it
		if d < bd:
			bd = d
			best = f
	return best


static func _snap8(d: Vector2, on_g: bool) -> Vector2:
	if d.length() < 0.01:
		return Vector2.RIGHT
	var a := snappedf(d.angle(), PI / 4.0)
	var v := Vector2.from_angle(a)
	v = Vector2(roundf(v.x), roundf(v.y))
	if v.y < -0.5 and on_g:
		v = Vector2(signf(d.x) if absf(d.x) > 0.01 else 1.0, 0)
	return v


func _space() -> PhysicsDirectSpaceState3D:
	return p.get_world_3d().direct_space_state


func _los(a: Vector3, b: Vector2) -> bool:
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.from = a
	q.to = Vector3(b.x, b.y, 0)
	q.exclude = [(p as CollisionObject3D).get_rid()]
	return _space().intersect_ray(q).is_empty()


func _ground_below(pos: Vector3, depth: float) -> float:
	_ray.from = pos + Vector3(0, 0.5, 0)
	_ray.to = pos + Vector3(0, -depth, 0)
	var h := _space().intersect_ray(_ray)
	if h.is_empty():
		return pos.y - depth
	return (h["position"] as Vector3).y


## Height of a solid in front (feet-relative top), 0 = none. Probes layer 1 only.
func _wall_ahead(pos: Vector3, dir: float, max_up: float, off: float = 0.0) -> float:
	var sp := _space()
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var ex: Array[RID] = [(p as CollisionObject3D).get_rid()]
	q.exclude = ex
	var hit := false
	for hy in [0.35, 0.9, 1.5]:
		q.from = pos + Vector3(off * dir, hy, 0)
		q.to = pos + Vector3((off + 1.3) * dir, hy, 0)
		if not sp.intersect_ray(q).is_empty():
			hit = true
			break
	if not hit:
		return 0.0
	# how tall: ray down just past the face
	for fx in [1.0, 1.5]:
		q.from = pos + Vector3((off + fx) * dir, max_up + 2.0, 0)
		q.to = pos + Vector3((off + fx) * dir, 0.05, 0)
		var h := sp.intersect_ray(q)
		if not h.is_empty():
			var top := (h["position"] as Vector3).y - pos.y
			if top > 0.05:
				return top
	return max_up + 1.0


## True when the floor just ahead drops away by more than ~1.2 m.
func _gap_ahead(pos: Vector3, dir: float, off: float = 0.0) -> bool:
	_ray.from = pos + Vector3((off + 0.9) * dir, 0.5, 0)
	_ray.to = pos + Vector3((off + 0.9) * dir, -1.3, 0)
	return _space().intersect_ray(_ray).is_empty()


## Climb reach with the double jump (bs_player: 0.88x at the top of a normal jump, about
## +2 m in air). Kept a little short of the real 4.5 m so the bot doesn't aim at ledges it
## only just clears.
func _reach_h(medium: String) -> float:
	match medium:
		"air":
			return 4.0
		"lowgrav":
			return 5.8
	return _jump_h(medium)


func _jump_h(medium: String) -> float:
	match medium:
		"lowgrav":
			return 3.6
		"water", "space":
			return 6.0
	return 2.35


## Picks a ledge / jump-through above to go for (x, top y). up_bias: prefer highest.
func _plan_climb(pos: Vector3, medium: String, up_bias: bool) -> void:
	var jh := _jump_h(medium)
	var reach := _reach_h(medium)
	var sp := _space()
	var best := Vector2.INF
	var bs := -INF
	var x := -8.0
	while x <= 10.0:
		_ray.from = Vector3(pos.x + x, pos.y + reach, 0)
		_ray.to = Vector3(pos.x + x, pos.y + 0.45, 0)
		var h := sp.intersect_ray(_ray)
		if not h.is_empty():
			var y := (h["position"] as Vector3).y
			_pt.position = Vector3(pos.x + x, y + 1.0, 0)
			if sp.intersect_point(_pt, 1).is_empty() and not _overhang(sp, pos.x + x, pos.y + 0.45, y - 0.15):
				var s := (y - pos.y) * (3.0 if up_bias else 1.0) + x * (0.15 if up_bias else 0.6) - absf(x) * 0.1
				if not up_bias and x < -1.0:
					s -= 6.0
				if y - pos.y > jh - 0.3:
					s -= 4.0   # a full-height jump barely makes it (QA b9 M3 39.4 -> 41.7): take the lower step first
				if s > bs:
					bs = s
					best = Vector2(pos.x + x, y)
		x += 0.75
	_climb = best
	_climb_t = 150


var _up_ray := PhysicsRayQueryParameters3D.new()


## A solid underside between our level and that ledge top in that column (QA b9 M3 (540.4, 39.2):
## the launch deck's solid run overhead; jumping at it just bonks). Air under the hit = a real
## overhang; stacked terrain boxes (solid under the hit too) don't count.
func _overhang(sp: PhysicsDirectSpaceState3D, cx: float, y0: float, y1: float) -> bool:
	if y1 <= y0 + 0.3:
		return false
	_up_ray.collision_mask = 1
	_up_ray.from = Vector3(cx, y0, 0)
	_up_ray.to = Vector3(cx, y1, 0)
	var h := sp.intersect_ray(_up_ray)
	if h.is_empty():
		return false
	_pt.position = (h["position"] as Vector3) + Vector3(0, -0.3, 0)
	return sp.intersect_point(_pt, 1).is_empty()


func _side_quest(pos: Vector3, r: Rect2, locked: bool):
	var best = null
	var bd := 9.0
	_fetch_y = INF
	# rides first
	if use_rides:
		for v in get_tree().get_nodes_in_group("bs_vehicle"):
			if not is_instance_valid(v) or not v.has_method("can_board") or not v.can_board(p):
				continue
			if v == _ban and _ban_t > 0:
				continue
			if _stuck_xt > 0 and absf((v as Node3D).global_position.x - _stuck_x) < 10.0:
				continue   # a ride just failed right here: walk on for a while (re-board cooldown)
			if bool(main.get("brawl")) and v.get("occupants") is Array and not (v.get("occupants") as Array).is_empty():
				continue   # PILLOW BRAWL: never queue up behind a rival's ride (1v1 fetch stall)
			var vp: Vector3 = (v as Node3D).global_position
			var d := absf(vp.x - pos.x)
			var near_ok := d < 14.0 and absf(vp.y - pos.y) < 3.0 and r.has_point(Vector2(vp.x, vp.y + 0.5))
			# zero-g (M7 LUNCH RUSH, M4 EVA): heroes float high over the rack, so a free flier
			# anywhere up/down the screen and not left behind is worth the swim: homing guns + boost
			if not near_ok and str(p.get("medium")) == "space" and bool(v.get("can_fly")) and not locked:
				near_ok = d < 16.0 and vp.x > pos.x - 7.0 and absf(vp.y - pos.y) < 16.0 and r.grow(4.0).has_point(Vector2(vp.x, vp.y + 0.5))
			if near_ok:
				_fetch_y = vp.y + 0.2
				var V = load("res://scripts/bs_vehicles.gd")
				if V.nearest_boardable(p) == v and _act_cd <= 0:
					_act_cd = 20
					_want_act = true
				_fetch_n = _fetch_n + 1 if v == _fetch_v else 0
				_fetch_v = v
				if _fetch_n > 360:
					_ban = v   # 6 s chasing one ride without getting on: give up on it for a while
					_ban_t = 900
					_fetch_n = 0
				return vp.x
	for c in get_tree().get_nodes_in_group("bs_captive"):
		if not is_instance_valid(c) or not bool(_g(c, "alive", false)):
			continue
		var cp: Vector3 = (c as Node3D).global_position
		var d2 := absf(cp.x - pos.x)
		if d2 < bd and absf(cp.y - pos.y) < 2.2 and (not locked or r.grow(-1.0).has_point(Vector2(cp.x, cp.y + 0.5))):
			bd = d2
			best = cp.x
	for k in get_tree().get_nodes_in_group("bs_pickup"):
		if not is_instance_valid(k) or bool(_g(k, "taken", true)):
			continue
		if k.has_method("can_take") and not k.can_take(p):
			continue   # FUNWEAPONS: hands full / riding: don't stand on a fun item we can't take
		var kp: Vector3 = (k as Node3D).global_position
		var d3 := absf(kp.x - pos.x)
		if d3 < bd and kp.y - pos.y < 2.2 and kp.y - pos.y > -3.0 and kp.x > r.position.x + 1.0 and kp.x < r.end.x - 1.0:
			bd = d3
			best = kp.x
	return best


var _shaft_n := 0
var _fetch_y := INF      # the height of the ride we're fetching (space: swim to it)


## Inside a grotto's entry shaft, above the open bottom (walls start 3.4 m up)? Vector2(x0, base_y) or INF.
func _shaft_at(pos: Vector3) -> Vector2:
	for g in get_tree().get_nodes_in_group("bs_grotto"):
		if not is_instance_valid(g) or str(_g(g, "entrance", "")) != "shaft":
			continue
		var rm = g.get("room")
		if not (rm is Rect2):
			continue
		var x0 := (rm as Rect2).position.x
		var by := float(_g(g, "base_y", 0.0))
		if pos.x > x0 - 0.3 and pos.x < x0 + 2.3 and pos.y > by + 1.0 and pos.y < (rm as Rect2).position.y - 0.3:
			return Vector2(x0, by)
	return Vector2.INF


var _want_act := false
var _fetch_v: Node = null      # the ride we're walking to (fetch timeout)
var _fetch_n := 0
var _lock_n := 0
var _swim_n := 0
var _kite := 0
var _last_gy := 0.0
var _blocked_n := 0
var _kite_shoot := false
var _ban: Node = null       # a ride we gave up on
var _ban_t := 0
var _stuck_x := 0.0      # where our last ride got stuck ...
var _stuck_xt := 0       # ... and for how long rides near there are off the menu


## Enemy bullets about to hit (0.45 s look-ahead): "jump" | "crouch" | "".
func _dodge(pos: Vector3, on_g: bool) -> String:
	var bl = main.get("bullets")
	if bl == null:
		return ""
	var me := Rect2(pos.x - 0.38, pos.y + 0.05, 0.76, 1.65)
	var res := ""
	for d in bl.b:
		if int(d["team"]) != 1:
			continue
		var bp: Vector3 = d["p"]
		if absf(bp.x - pos.x) > 9.0 or absf(bp.y - pos.y) > 7.0:
			continue
		var bv: Vector3 = d["v"]
		var g := float(d["g"])
		var rr := float(d["r"]) + 0.15
		var tt := 0.0
		while tt <= 0.45:
			var q := bp + bv * tt + Vector3(0, -0.5 * g * tt * tt, 0)
			if me.grow(rr).has_point(Vector2(q.x, q.y)):
				var rel := q.y - pos.y
				if rel > 1.0 and on_g:
					res = "crouch"
				else:
					res = "jump"
				return res
			tt += 0.05
	return res


## Snapshot of the nearest danger, for "died to what" reports.
func _scan_threats(pos: Vector3) -> void:
	var best := 3.0
	var me := Vector2(pos.x, pos.y + 0.9)
	var bl = main.get("bullets")
	if bl != null:
		for d in bl.b:
			if int(d["team"]) != 1:
				continue
			var bp: Vector3 = d["p"]
			var dd := me.distance_to(Vector2(bp.x, bp.y))
			if dd < best:
				best = dd
				var sh = d.get("shooter")
				var who := str(_g(sh, "kind", "")) if sh != null and is_instance_valid(sh) else ""
				if who == "" and sh != null and is_instance_valid(sh):
					who = str(_g(sh, "boss_name", (sh as Node).name))
				threat = "%s shot (%s)" % [str(d["kind"]), who]
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e) or not bool(_g(e, "alive", true)) or not e.has_method("bs_box"):
			continue
		var c: Vector2 = (e.bs_box() as Rect2).get_center()
		var dd2 := me.distance_to(c) - 0.6
		if dd2 < best:
			best = dd2
			var k := str(_g(e, "kind", ""))
			if k == "":
				var bo = e.get("boss")
				k = "boss part" if bo != null else (e as Node).name
			threat = "touch " + k
	var r: Rect2 = main.screen_rect()
	if pos.y < r.position.y + 0.5:
		threat = "fell (pit)"


# ===================================================================== playground toys

static func _toy_kind(t: Node) -> String:
	if t.get("rope_len") != null:
		return "swing"
	if t.get("y_top") != null:
		return "chain"
	if t.get("riders") is Dictionary and t.get("a") is Vector2:
		return "zip"
	if t.has_method("launch_speed"):
		return "spring"
	return "toy"


## Where to stand to use it: under the chain / bar, at the zip's top end, on the spring.
func _toy_x(t: Node3D) -> float:
	match _toy_kind(t):
		"swing":
			return float(t.call("bar_pos").x) - 0.3
		"zip":
			return (t.get("a") as Vector2).x + 0.6
		_:
			return t.global_position.x


## A toy that leads forward / up from here (only when stalled; the main path shouldn't need one).
func _find_toy(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 1.0e9
	var cands: Array = get_tree().get_nodes_in_group("bs_gizmo")
	for sp in get_tree().get_nodes_in_group("bs_platform"):
		if (sp as Node).has_method("launch_speed"):
			cands.append(sp)
	for t in cands:
		if not is_instance_valid(t) or not (t is Node3D):
			continue
		var k := _toy_kind(t)
		var tx := _toy_x(t)
		var dx := tx - pos.x
		if dx < -6.0 or dx > 14.0:
			continue
		var reach_y := pos.y
		match k:
			"chain":
				reach_y = float(t.get("y_bottom"))
				if float(t.get("y_top")) < pos.y + 2.0:
					continue
			"swing":
				reach_y = float(t.call("bar_pos").y) - 3.4
			"zip":
				reach_y = (t.get("a") as Vector2).y - 3.4
				if (t.get("b") as Vector2).x < (t.get("a") as Vector2).x:
					continue   # it rides backwards
			"spring":
				reach_y = (t as Node3D).global_position.y + float(t.get("top"))
				if float(t.get("height")) < 3.0:
					continue
			_:
				continue
		if reach_y > pos.y + _jump_h("air") - 0.2 or reach_y < pos.y - 6.0:
			continue
		var d := absf(dx) + (3.0 if dx < 0.0 else 0.0)
		if d < bd:
			bd = d
			best = t
	return best


## Held by a gizmo (CORE grab hook): swing bars pump and fling forward, chains climb,
## zip lines ride (and shoot), anything else lets go.
func _hang(o: Dictionary, hb: Node, tgt, pos: Vector3) -> Dictionary:
	var k := _toy_kind(hb)
	if _hold_n == 0:
		hangs[k] = int(hangs.get(k, 0)) + 1
		_toy = null
		stall = 0
	_hold_n += 1
	note = "hang %s" % k
	var press := false
	var st := Vector2.ZERO
	match k:
		"swing":
			st = Vector2(1, 0)   # pump (any held side pumps with the swing)
			var th := float(hb.get("theta"))
			var om := float(hb.get("omega"))
			# next bar ahead: let go when the fling's arc passes its grab box; else on the
			# forward swing, rising toward the front
			var nxt := _swing_fling(hb, pos)
			if nxt == 1 or (nxt < 0 and om > 1.3 and th > 0.15 and th < 1.0) or _hold_n > 420:
				press = true
				st = Vector2(1, 0.3).normalized()
		"chain":
			st = Vector2(0.3, 1).normalized()   # climb; at the top this hops onto the ledge
			if _hold_n > 480:
				press = true
				st = Vector2(1, 0.2).normalized()
		"zip":
			if tgt != null:
				var tc: Vector2 = (tgt[1] as Rect2).get_center()
				st = Vector2(tc.x - pos.x, tc.y - pos.y - 1.12).normalized()
			if (hb.get("b") as Vector2).x < (hb.get("a") as Vector2).x or _hold_n > 600:
				press = true
		_:
			press = _hold_n > 60
	if press and _prev_jump:
		press = false   # a fresh press needs one released frame
	o["jump"] = press
	_prev_jump = press
	o["stick"] = st
	_fire_on = not _fire_on
	o["fire"] = _fire_on and tgt != null
	return o


## Swing bar fling planner: -1 = no bar ahead to aim for, 1 = letting go now reaches the
## next bar's grab box (or a jump-through / floor ahead that is higher than the pit), 0 = not yet.
## Simulates the hero's arc (fling = tangent x 1.2 + (stick.x x 2.5, 8); gravity 36, air
## steering toward full run at 45 m/s^2, no jump-cut).
func _swing_fling(hb: Node, pos: Vector3) -> int:
	var my_bp: Vector3 = hb.call("bar_pos")
	var bars: Array = []
	for g in get_tree().get_nodes_in_group("bs_gizmo"):
		if g == hb or not is_instance_valid(g) or g.get("rope_len") == null:
			continue
		var bp: Vector3 = g.call("bar_pos")
		if bp.x > my_bp.x + 2.0 and bp.x < my_bp.x + 14.0 and absf(bp.y - my_bp.y) < 6.0:
			bars.append(bp)
	if bars.is_empty():
		return -1
	var th := float(hb.get("theta"))
	var om := float(hb.get("omega"))
	if om <= 0.3:
		return 0   # backswing: wait
	var rr := float(hb.get("rope_len")) + 1.2
	var v := Vector2(cos(th), sin(th)) * om * rr * 1.2 + Vector2(0.958 * 2.5, 8.0)
	var f := Vector2(pos.x, pos.y)
	var dt := 1.0 / 60.0
	for i in 90:
		v.x = move_toward(v.x, 7.2, 45.0 * dt)
		v.y -= 36.0 * dt
		f += v * dt
		var hx := f.x
		var hy := f.y + 1.9
		for bp in bars:
			var dy: float = (bp as Vector3).y - hy
			if absf(hx - (bp as Vector3).x) < 0.7 and dy < 1.1 and dy > -0.5:
				return 1
		if f.y < my_bp.y - 9.0:
			break
	return 0


## KING OF THE SLOP HILL: the slot to go after, or -1: the leader once they are 3+ points clear
## of EVERYONE (a lone bot on the hill otherwise ran away 12-0-0-0).
func _brawl_chase() -> int:
	var b = get_tree().get_first_node_in_group("bs_brawl")
	if b == null or str(b.get("mode")) != "hill" or str(b.get("state")) != "play":
		return -1
	var bk = b.get("bonks")
	if not (bk is Dictionary) or (bk as Dictionary).size() < 2:
		return -1
	var me := int(p.get("slot"))
	var top := -1
	var top_v := -1
	var second := -1
	for k in bk:
		var v := int(bk[k])
		if v > top_v:
			second = top_v
			top_v = v
			top = int(k)
		elif v > second:
			second = v
	if top < 0 or top == me or top_v - second < 3:
		return -1   # a close race: let it play out (rounds still reach the target)
	return top     # someone is running away with it: everybody goes after them


## PILLOW BRAWL (ARENA): where bs_brawl wants this bot (HOT POTATO chase/flee, the HILL), or null.
func _brawl_goal():
	if not bool(main.get("brawl")):
		return null
	var b = get_tree().get_first_node_in_group("bs_brawl")
	if b == null or not b.has_method("bot_goal"):
		return null
	return b.bot_goal(p)
