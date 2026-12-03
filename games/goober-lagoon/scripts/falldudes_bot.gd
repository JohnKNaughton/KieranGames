extends RefCounted
## A dude who climbs on their own: the residents (clumsy on purpose) and the
## test runner (careful). Follows the map's route, waits for gaps in the
## traffic at "wait" points, jumps the gaps, rides the pads and drafts, and
## after a fall walks back to the way up (net strip, terrace ramp, deck 0).

const Map = preload("res://scripts/falldudes_map.gd")

var map
var i := 0                          # the route point we're heading for
var skill := 1.0                    # 1 = waits properly; less = barges on sometimes
var lost_t := 0.0
var best := 1e9
var wait_t := 0.0
var hop_cd := 0.0
var rng := RandomNumberGenerator.new()
var reached_top := false
var falls := 0
var _last_area := ""


func _init(m, sk := 1.0, seed_v := 1) -> void:
	map = m
	skill = sk
	rng.seed = seed_v


## Sets d.stick / d.jump / d.dive for this tick.
func drive(d, t: float, dt: float) -> void:
	d.stick = Vector3.ZERO
	d.jump = false
	d.dive = false
	hop_cd = maxf(0.0, hop_cd - dt)
	if d.state == "held":
		d.jump = rng.randf() < 0.2
		return
	if d.state == "flop":
		d.jump = d.grounded and d.t_state > 0.35
		return
	if d.state == "dive":
		return
	var area: String = d.area if d.grounded else _last_area
	if d.grounded:
		if area != _last_area and (area.begins_with("net:") or area == "ground" or area == "ter1" or area == "ter2") and _last_area != "" and not _last_area.begins_with("net") and _last_area != area:
			falls += 1
		_last_area = area
	if i >= map.route.size():
		reached_top = true
		return
	# --- fallen somewhere: walk to the way back up
	var home := _home(d, area)
	if home != Vector3.INF:
		_steer(d, home, 1.0)
		if d.grounded and d.floor_s != null and d.floor_s.surf == Map.S_PAD:
			d.stick = Vector3.ZERO
		_unstick(d, home, dt)
		return
	var w = map.route[i]
	var to: Vector3 = w.p - d.p
	var flat := Vector2(to.x, to.z).length()
	var prev = map.route[i - 1] if i > 0 else null
	# the stretch from the last point to this one may need waiting for
	if prev != null and prev.flag == "wait" and wait_t >= 0.0 and d.grounded:
		# (don't wait on a tile that's about to go)
		var going: bool = d.floor_s != null and d.floor_s.mot == Map.M_BLINK and not d.floor_s.blink_on(t + 0.35)
		if not going and not map.clear_path(d.p, w.p, t, 7.0, 0.25) and (skill >= 1.0 or rng.randf() < 0.985):
			wait_t += dt
			if wait_t < 9.0:
				_hold(d, prev.p)
				return
		wait_t = -1.0
	var near_y: bool = to.y > -1.4 and to.y < 1.9
	if flat < (1.1 if w.flag != "pad" else 0.7) and (near_y or (w.flag == "drift" and to.y < 0.7)):
		_arrive(d, w)
		return
	match w.flag:
		"pad":
			_steer(d, w.p, 0.8 if flat > 2.0 else 0.4)
		"drift":
			_steer(d, w.p, 1.0)
		_:
			_steer(d, w.p, 1.0)
	if d.launched > 0.0 and not d.grounded:
		d.stick *= 0.3
	# hop over something about to sweep through our feet
	if d.grounded and hop_cd <= 0.0:
		var th: Vector2 = map.threat(d.p + d.stick * 0.8, t, 0.5)
		if th.x >= 0.1 and th.x <= 0.42 and th.y > th.x + 0.5:
			if skill >= 1.0 or rng.randf() < 0.6:
				d.jump = true
				hop_cd = 0.7
	_unstick(d, w.p, dt)


func _arrive(d, w) -> void:
	i += 1
	best = 1e9
	lost_t = 0.0
	wait_t = 0.0
	if i >= map.route.size():
		reached_top = true
		return
	var nx = map.route[i]
	match w.flag:
		"jump":
			d.jump = true
			_steer(d, nx.p, 1.0)
		"dive":
			d.jump = true
			d.dive = true
	if skill < 1.0 and rng.randf() < 0.05:
		d.jump = true


func _hold(d, at: Vector3) -> void:
	var to: Vector3 = at - d.p
	to.y = 0.0
	if to.length() > 0.8:
		d.stick = to.normalized() * 0.5


func _steer(d, at: Vector3, k: float) -> void:
	var to: Vector3 = at - d.p
	to.y = 0.0
	if to.length() > 0.05:
		d.stick = to.normalized() * clampf(to.length() * 1.5, 0.25, 1.0) * k
	if skill < 1.0:
		d.stick = d.stick.rotated(Vector3.UP, sin(d.run_t * 0.13 + rng.randf() * 0.2) * 0.18 * (1.0 - skill))


## Not getting closer for a while: hop, then think again about where we are.
func _unstick(d, at: Vector3, dt: float) -> void:
	var dist: float = d.p.distance_to(at)
	if dist < best - 0.4:
		best = dist
		lost_t = 0.0
		return
	lost_t += dt
	if lost_t > 2.5 and d.grounded and hop_cd <= 0.0:
		d.jump = true
		hop_cd = 1.0
		d.stick = d.stick.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2))
	if lost_t > 6.0:
		resync(d)


## Pick up the route again from wherever we are standing.
func resync(d) -> void:
	lost_t = 0.0
	best = 1e9
	wait_t = 0.0
	var bj := -1
	var bd := 1e9
	for j in map.route.size():
		var q: Vector3 = map.route[j].p
		var dy: float = q.y - d.p.y
		if dy < -1.5 or dy > 2.0:
			continue
		var dd: float = Vector2(q.x - d.p.x, q.z - d.p.z).length()
		if dd < 14.0 and dd - j * 0.01 < bd:
			bd = dd - j * 0.01
			bj = j
	if bj >= 0:
		i = bj


## Where to walk after a fall (INF = we're on the route).
func _home(d, area: String) -> Vector3:
	if not d.grounded:
		return Vector3.INF
	var w = map.route[i]
	if area.begins_with("net:"):
		var k := int(area.substr(4))
		for n in map.nets:
			if int(n["k"]) == k:
				# after the bounce we're on that deck: carry on from the stage start
				_aim_deck(int(n["deck"]))
				var best_s: Vector3 = n["strip"]
				for sp in n.get("strips", []):
					if (sp as Vector3).distance_to(d.p) < best_s.distance_to(d.p):
						best_s = sp
				return best_s
	if area == "ground" or area == "ter1" or area == "ter2":
		# below where we should be? up the ramp to that tier's deck
		if w.p.y > d.p.y + 2.5:
			for h in map.homes:
				if h[0] == area:
					_aim_deck(int(h[2]))
					var bot: Vector3 = h[1]
					if Vector2(bot.x - d.p.x, bot.z - d.p.z).length() > 1.6 and not _on_ramp(d):
						return _around(d, bot, area)
					return map.decks[int(h[2])]
	return Vector3.INF


func _on_ramp(d) -> bool:
	return d.floor_s != null and d.floor_s.kind == Map.BOX and d.floor_s.stage < 0 and d.floor_s.area != "dock"


func _aim_deck(k: int) -> void:
	for j in map.route.size():
		if map.route[j].stage == k:
			i = j
			return


## Walking to `goal` on a tier: round the tier above, not into its wall.
func _around(d, goal: Vector3, area: String) -> Vector3:
	var inner: float = Map.TER1_R if area == "ground" else (Map.TER2_R if area == "ter1" else Map.CORE_R)
	var a := Vector2(d.p.x, d.p.z)
	var b := Vector2(goal.x, goal.z)
	# closest approach of the straight line to the middle
	var ab := b - a
	var k := clampf(-a.dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
	if (a + ab * k).length() > inner + 3.0:
		return goal
	var ang := atan2(d.p.x, -d.p.z)
	var gang := atan2(goal.x, -goal.z)
	var step := clampf(angle_difference(ang, gang), -0.35, 0.35)
	var rr := maxf(inner + 7.0, a.length())
	return Vector3(sin(ang + step) * rr, d.p.y, -cos(ang + step) * rr)
