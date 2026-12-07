extends RefCounted
## One rolling ball on Monkeysphere Island: the physics only. Arcade and
## forgiving, worked out from the map's own shapes (no physics engine), in the
## island's local space.
##
## state: free   rolling on ground / decks, or in the air
##        track  riding a ribbon in (s, u) metres: grip sections hold it on
##        fly    a scripted flight (launchers, springs, cannons)
##        hold   loaded in a cannon
##        bubble floating back to the last checkpoint
## Whoever drives it sets `stick` (world direction, 0..1), hop / boost / brake
## before each step(). Things worth a sound or a puff land in `events`.

const Map = preload("res://scripts/monkeysphere_map.gd")

const R := 1.1
const GRAV := 24.0
const ROLL_G := 15.0               # downhill pull on tracks
const ACC := 20.0
const TOP := 17.5
const AIR := 0.45
const BOOST := 27.0
const BOOST_CD := 1.6
const HARD_TOP := 36.0
const GRIP_MIN := 16.0
const HOP := 9.2
const BUBBLE_T := 1.25
const WEDGE_T := 4.5
const FALL_T := 5.5

var map
var num := 0                       # 1..8 = players, 0 = a monkey
var p := Vector3.ZERO
var v := Vector3.ZERO
var up := Vector3.UP
var state := "free"
var grounded := false
var face := Vector3(0, 0, 1)       # where the character inside is heading
var spin := Quaternion.IDENTITY    # the shell's roll

var stick := Vector3.ZERO
var hop := false
var boost := false
var brake := false

var rib = null
var s := 0.0
var u := 0.0
var h := 0.0
var vs := 0.0
var vu := 0.0
var vh := 0.0
var grip := false

var boost_cd := 0.0
var hop_buf := 0.0                 # a press just before touching down still counts
var boost_buf := 0.0
var attach_cd := 0.0
var trig_cd := 0.0
var bonk_cd := 0.0
var coyote := 0.0
var cp := 0                        # last checkpoint
var arc := {}
var arc_t := 0.0
var from := Vector3.ZERO           # bubble ride
var to := Vector3.ZERO
var fly_yaw := 0.0
var wedge_at := Vector3.ZERO
var wedge_t := 0.0
var fall_t := 0.0
var bubbles := 0                   # (tests)
var loops := 0
var events: Array = []             # [name, local position, strength]
var _grip_was := false
var _grip_from := 0.0
var _land_v := 0.0


func place(at: Vector3, yaw_deg: float) -> void:
	p = at
	v = Vector3.ZERO
	up = Vector3.UP
	state = "free"
	rib = null
	grip = false
	grounded = false
	stick = Vector3.ZERO
	var a := deg_to_rad(yaw_deg)
	face = Vector3(sin(a), 0, cos(a))
	wedge_t = 0.0
	wedge_at = at
	fall_t = 0.0
	attach_cd = 0.0
	trig_cd = 0.4


func _ev(n: String, at: Vector3, k := 1.0) -> void:
	events.append([n, at, k])


func speed() -> float:
	return v.length()


func step(dt: float) -> void:
	boost_cd = maxf(0.0, boost_cd - dt)
	attach_cd = maxf(0.0, attach_cd - dt)
	trig_cd = maxf(0.0, trig_cd - dt)
	bonk_cd = maxf(0.0, bonk_cd - dt)
	coyote = 0.1 if grounded else maxf(0.0, coyote - dt)
	hop_buf = 0.12 if hop else maxf(0.0, hop_buf - dt)
	boost_buf = 0.15 if boost else maxf(0.0, boost_buf - dt)
	var was := p
	match state:
		"bubble":
			_bubble(dt)
		"hold":
			arc_t += dt
			v = Vector3.ZERO
			if arc_t > 0.55:
				state = "fly"
				arc_t = 0.0
				_ev("cannon", p)
		"fly":
			_fly(dt)
		"track":
			_buttons()
			if state == "track":
				_track(dt)
		_:
			_buttons()
			var sub := 2 if v.length() * dt > 0.45 else 1
			for k in sub:
				if state == "free":
					_free(dt / sub)
	hop = false
	boost = false
	if state == "free" or state == "track":
		_triggers()
		_safety(dt)
	_look(was, dt)


# ------------------------------------------------------------------ buttons

func _buttons() -> void:
	if boost_buf > 0.0 and boost_cd <= 0.0 and (grounded or state == "track"):
		boost_buf = 0.0
		boost_cd = BOOST_CD
		var d := stick if stick.length() > 0.3 else (v if v.length() > 1.0 else face)
		if state == "track":
			var dir := signf(vs) if absf(vs) > 2.0 else (signf(d.dot(rib.ft)) if d.dot(rib.ft) != 0.0 else 1.0)
			vs = dir * maxf(absf(vs) + 4.0, BOOST)
			vs = clampf(vs, -HARD_TOP, HARD_TOP)
		else:
			d = (d - up * d.dot(up)).normalized()
			if d.length() > 0.5:
				v = d * maxf(v.length() + 3.0, BOOST)
		_ev("boost", p)
	if hop_buf > 0.0:
		if state == "track":
			if grip:
				if h < 0.3:
					hop_buf = 0.0
					vh = HOP
					_ev("hop", p)
			else:
				hop_buf = 0.0
				var n: Vector3 = up
				_to_free(v + n * HOP)
				attach_cd = 0.16
				_ev("hop", p)
		elif coyote > 0.0:
			hop_buf = 0.0
			coyote = 0.0
			grounded = false
			v.y = maxf(v.y, 0.0) + HOP
			_ev("hop", p)


# ------------------------------------------------------------------ on a track

func _track(dt: float) -> void:
	rib.at(s)
	grip = rib.G[rib.fi] == 1
	var sf: Array = rib.surf(u)
	var n: Vector3 = sf[1]
	var ru: Vector3 = sf[2]
	var as_: float = stick.dot(rib.ft)
	var au: float = stick.dot(ru)
	if grip:
		# loops and corkscrews: held on, kept moving, eased to the middle
		var dir := signf(vs) if absf(vs) > 1.0 else (signf(as_) if absf(as_) > 0.2 else 1.0)
		if absf(vs) < GRIP_MIN:
			vs = move_toward(vs, dir * GRIP_MIN, 26.0 * dt)
		vu += (au * 14.0 - u * 2.0) * dt
		vu *= exp(-2.5 * dt)
		vh -= GRAV * dt
		h = maxf(0.0, h + vh * dt)
		if h <= 0.0:
			vh = maxf(0.0, vh)
	else:
		h = move_toward(h, 0.0, 14.0 * dt)
		vh = 0.0
		vs = _push(vs, as_, ACC, TOP, dt)
		vu = _push(vu, au, ACC * 1.25, TOP, dt)
		vs -= ROLL_G * rib.ft.y * dt
		vu -= ROLL_G * ru.y * dt
		vu -= rib.fk * vs * absf(vs) * 0.8 * dt
		if rib.fc <= 0.0 and absf(au) < 0.15:
			vu *= exp(-1.6 * dt)
			vu -= u * 1.2 * dt
		elif rib.fc > 0.0:
			vu *= exp(-0.35 * dt)
		if brake:
			vs = move_toward(vs, 0.0, 30.0 * dt)
			vu = move_toward(vu, 0.0, 30.0 * dt)
		elif stick.length() < 0.15:
			vs = move_toward(vs, 0.0, 2.2 * dt)
		if absf(vs) > TOP:
			vs = move_toward(vs, signf(vs) * TOP, (absf(vs) - TOP) * 0.35 * dt)
	vs = clampf(vs, -HARD_TOP, HARD_TOP)
	s += vs * dt
	u += vu * dt
	for pd in rib.pads:
		if s >= pd[0] and s <= pd[1] and absf(u) < rib.fw * 0.6 and not brake:
			if absf(vs) < float(pd[2]):
				if absf(vs) < float(pd[2]) - 4.0:
					_ev("pad", p)
				vs = (signf(vs) if absf(vs) > 0.5 else 1.0) * float(pd[2])
	# off the ends
	if rib.closed:
		s = fposmod(s, rib.length)
	elif s < 0.0 or s > rib.length:
		var fwd: bool = s > rib.length
		rib.at(clampf(s, 0.0, rib.length))
		var sf2: Array = rib.surf(u)
		p = (sf2[0] as Vector3) + (sf2[1] as Vector3) * (R + h)
		v = rib.ft * vs + (sf2[2] as Vector3) * vu
		if fwd and not rib.end_arc.is_empty() and vs > 3.0:
			_launch(rib.end_arc["to"], rib.end_arc["apex"], 0.0)
			_ev("launch", p)
		else:
			_to_free(v)
			attach_cd = 0.12
		return
	# edges
	rib.at(s)
	var lim: float = rib.fw - R * 0.55
	if absf(u) > lim:
		var railed: bool = (rib.RR[rib.fi] if u > 0.0 else rib.RL[rib.fi]) == 1 or grip
		if railed:
			if vu * signf(u) > 3.5:
				_ev("rail", p, absf(vu) / 12.0)
			u = signf(u) * lim
			if vu * u > 0.0:
				vu *= -0.35
		elif absf(u) > rib.fw + 0.1:
			var sf3: Array = rib.surf(u)
			_to_free(rib.ft * vs + (sf3[2] as Vector3) * vu)
			attach_cd = 0.2
			return
	sf = rib.surf(u)
	up = sf[1]
	p = (sf[0] as Vector3) + up * (R + h)
	v = rib.ft * vs + (sf[2] as Vector3) * vu
	grounded = h < 0.2
	if grip and not _grip_was:
		_grip_from = s
	if _grip_was and not grip:
		loops += 1
		_ev("loop", p)
	_grip_was = grip


## Quake-style: the stick adds speed only up to `top` along its direction.
static func _push(cur: float, want: float, acc: float, top: float, dt: float) -> float:
	if absf(want) < 0.05:
		return cur
	var tgt := want * top
	if want > 0.0 and cur < tgt:
		return minf(tgt, cur + acc * want * dt * (1.6 if cur < 0.0 else 1.0))
	if want < 0.0 and cur > tgt:
		return maxf(tgt, cur + acc * want * dt * (1.6 if cur > 0.0 else 1.0))
	return cur


func _to_free(vel: Vector3) -> void:
	state = "free"
	rib = null
	grip = false
	_grip_was = false
	grounded = false
	h = 0.0
	vh = 0.0
	v = vel


func _attach(ribbon, at_s: float, at_u: float, nrm: Vector3) -> void:
	rib = ribbon
	s = at_s
	u = at_u
	h = 0.0
	vh = 0.0
	rib.at(s)
	var sf: Array = rib.surf(u)
	vs = v.dot(rib.ft)
	vu = v.dot(sf[2])
	var hit := -v.dot(nrm)
	if hit > 5.0:
		_ev("land", p, hit / 14.0)
	state = "track"
	grounded = true
	grip = rib.G[rib.fi] == 1
	_grip_was = grip
	up = sf[1]


# ------------------------------------------------------------------ free

func _free(dt: float) -> void:
	var was_y := p.y
	var flat := Vector3(stick.x, 0, stick.z).limit_length(1.0)
	var gk := 1.0 if grounded else AIR
	if flat.length() > 0.08:
		var d := flat.normalized()
		if grounded:
			d = (d - up * d.dot(up)).normalized()
		var cur := v.dot(d)
		var tgt := TOP * flat.length()
		if cur < tgt:
			v += d * minf(tgt - cur, ACC * gk * flat.length() * dt * (1.6 if cur < 0.0 else 1.0))
		if grounded:
			# steer: bleed off the sideways part so turns feel tight
			var side := v - d * v.dot(d) - up * v.dot(up)
			v -= side * (1.0 - exp(-1.8 * dt))
	elif grounded:
		v = v.move_toward(up * v.dot(up), 3.0 * dt)
	if brake and grounded:
		v = v.move_toward(Vector3.ZERO, 30.0 * dt)
	if grounded and v.length() > TOP:
		v = v.move_toward(v.normalized() * TOP, (v.length() - TOP) * 0.5 * dt)
	v.y -= GRAV * dt
	v = v.limit_length(44.0)
	p += v * dt
	var was_ground := grounded
	grounded = false
	var new_up := Vector3.UP
	# --- the ground
	if p.x * p.x + p.z * p.z < 12100.0:
		var gy: float = Map.ground(p.x, p.z)
		if p.y - gy < R + 1.6 and p.y > gy - 2.5:
			var n := Vector3.UP if Map.is_flat(p.x, p.z) else Map.ground_n(p.x, p.z)
			var d0 := (p.y - gy) * n.y - R
			var vn := v.dot(n)
			# keep hold over gentle crests when rolling
			if d0 < 0.0 or (was_ground and d0 < 0.22 and vn < 3.0 and vn > -6.0):
				p += n * -d0
				_contact(n, vn)
				new_up = n
	# --- decks
	for dk in map.decks:
		var c: Vector3 = dk["c"]
		var dx := p.x - c.x
		var dz := p.z - c.z
		var rr: float = dk["r"]
		var d2 := dx * dx + dz * dz
		if d2 > (rr + 0.4) * (rr + 0.4):
			continue
		if p.y - R < c.y and was_y - R > c.y - 0.5 and v.y <= 0.5:
			p.y = c.y + R
			_contact(Vector3.UP, v.y)
			new_up = Vector3.UP
		if bool(dk["rail"]) and p.y - R > c.y - 0.6 and p.y - R < c.y + 2.2 and d2 > (rr - 0.9) * (rr - 0.9):
			if not Map.in_gap(dk["gaps"], rad_to_deg(atan2(dx, dz))):
				var d := sqrt(d2)
				_wall(Vector3(dx / d, 0, dz / d) * -1.0, d - (rr - 0.9))
	# --- round walls
	for rl in map.rails:
		var c2: Vector3 = rl["c"]
		if p.y - R > float(rl["y1"]) or p.y < float(rl["y0"]):
			continue
		var ex := p.x - c2.x
		var ez := p.z - c2.z
		var er: float = rl["r"]
		var e := sqrt(ex * ex + ez * ez)
		if absf(e - er) < R and e > 0.1 and not Map.in_gap(rl["gaps"], rad_to_deg(atan2(ex, ez))):
			var o := Vector3(ex / e, 0, ez / e)
			if e < er:
				_wall(-o, e - (er - R))
			else:
				_wall(o, er + R - e)
	# --- bumpers and the tower
	for po in map.posts_near(p):
		var f: Vector3 = po["p"]
		var px := p.x - f.x
		var pz := p.z - f.z
		var pr: float = float(po["r"]) + R
		var q2 := px * px + pz * pz
		if q2 < pr * pr and p.y - R < f.y + float(po["h"]) and p.y + R > f.y:
			var q := maxf(0.05, sqrt(q2))
			var o2 := Vector3(px / q, 0, pz / q)
			p += o2 * (pr - q)
			var b: float = po["bounce"]
			if b > 0.0:
				v -= o2 * v.dot(o2)
				v += o2 * b
				v.y = maxf(v.y, 4.5)
				po["pop"] = 1.0
				_ev("bumper", f + Vector3(0, 1.2, 0) + o2 * float(po["r"]))
			else:
				var vn2 := v.dot(o2)
				if vn2 < 0.0:
					v -= o2 * vn2 * 1.3
	# --- the gate at the dock: balls stay ashore
	if absf(p.x) < Map.DOCK_W + 1.0 and p.z < Map.GATE_Z - 2.0 and p.y < 8.0:
		p.z = Map.GATE_Z - 2.0
		v.z = maxf(v.z, 5.0)
	if attach_cd <= 0.0:
		_seek_track(was_y)
	if state == "free":
		up = up.lerp(new_up, 1.0 - exp(-12.0 * dt)).normalized()


func _contact(n: Vector3, vn: float) -> void:
	if vn < -5.0:
		_ev("land", p, -vn / 14.0)
	if vn < 0.0:
		v -= n * vn * (1.28 if vn < -9.0 else 1.0)
	elif vn > 0.0 and vn < 3.0:
		v -= n * vn
	grounded = true


func _wall(n: Vector3, depth: float) -> void:
	p += n * maxf(0.0, depth)
	var vn := v.dot(n)
	if vn < 0.0:
		if vn < -4.0:
			_ev("rail", p, -vn / 12.0)
		v -= n * vn * 1.4


## Rolling or dropping onto a ribbon; bumping into the side of a low one.
func _seek_track(was_y: float) -> void:
	var best_h := 1e9
	var br = null
	var bl := Vector3.ZERO
	var bn := Vector3.UP
	for key in map.near(p):
		var r = map.ribbons[key >> 16]
		var i: int = key & 0xffff
		var q: Vector3 = p - r.P[i]
		var al: float = q.dot(r.T[i])
		if al > r.ds * 0.6 or al < -r.ds * 0.6:
			continue
		var l: Vector3 = r.locate(i, p)
		var w: float = r.W[i]
		if absf(l.y) > w + R or l.z < -1.2 or l.z > R + 1.4:
			continue
		if l.x < 0.0 or l.x > r.length:
			continue
		var n: Vector3 = r.U[i]
		if r.C[i] > 0.0:
			var th: float = l.y / r.C[i]
			n = r.U[i] * cos(th) - r.R[i] * sin(th)
		var vn: float = v.dot(n)
		if l.z < R + 0.14 and absf(l.y) <= w:
			# from above (it was no lower than the deck a moment ago)
			var depth_ok: bool = l.z > R - 0.45 or (l.z > R - 0.45 + vn * 0.03 and vn < 0.0)
			if depth_ok and vn < 1.6 and (n.y > 0.25 or r.G[i] == 1):
				if absf(l.z - R) < absf(best_h - R):
					best_h = l.z
					br = r
					bl = l
					bn = n
				continue
		# the invisible top of a rail: keeps hops on the road
		if l.z > R and l.z < R + 1.4 and r.G[i] == 0:
			var lim: float = w - R * 0.55
			var rail: int = r.RR[i] if l.y > 0.0 else r.RL[i]
			if rail == 1 and absf(l.y) > lim and absf(l.y) < w + 0.2 and v.dot(r.R[i]) * l.y > 0.0:
				_wall(r.R[i] * -signf(l.y), absf(l.y) - lim)
				continue
		# the kerb side of a low road
		if l.z > -0.2 and l.z < R - 0.45 and absf(l.y) > w - 1.2 and grounded and r.G[i] == 0:
			_wall(r.R[i] * signf(l.y), w + R * 0.5 - absf(l.y))
	if br != null and p.y < was_y + 0.6:
		p += bn * (R - bl.z)
		_attach(br, bl.x, bl.y, bn)


# ------------------------------------------------------------------ flights

func _launch(target: Vector3, apex: float, late: float) -> void:
	arc = Map.make_arc(p, target, apex, late)
	arc_t = 0.0
	state = "fly"
	rib = null
	grip = false
	_grip_was = false
	grounded = false
	fly_yaw = atan2(target.x - p.x, target.z - p.z)


func _fly(dt: float) -> void:
	arc_t += dt
	var T: float = arc["T"]
	var was := p
	p = Map.arc_pos(arc, minf(arc_t, T))
	v = (p - was) / maxf(dt, 0.0001)
	up = up.lerp(Vector3.UP, 1.0 - exp(-4.0 * dt)).normalized()
	if arc_t >= T:
		_to_free(v.limit_length(34.0))
		if absf(v.y) > 14.0:
			v.y = signf(v.y) * 14.0
		trig_cd = 0.5


func _triggers() -> void:
	for i in map.checkpoints.size():
		if i == cp:
			continue
		var c: Dictionary = map.checkpoints[i]
		if grounded and p.distance_squared_to(c["p"]) < float(c["r"]) * float(c["r"]):
			cp = i
			_ev("check", c["p"])
			break
	if trig_cd > 0.0:
		return
	if state == "free" and grounded:
		for g in map.gpads:
			var q: Vector3 = p - g["p"]
			if absf(q.y) > 3.0:
				continue
			var a := deg_to_rad(float(g["yaw"]))
			var f := Vector3(sin(a), 0, cos(a))
			if absf(q.dot(f)) < float(g["hl"]) and absf(q.dot(Vector3(f.z, 0, -f.x))) < float(g["hw"]) and not brake:
				if v.dot(f) < float(g["speed"]) - 3.0:
					_ev("pad", p)
				if v.dot(f) < float(g["speed"]):
					v = f * float(g["speed"])
		for sp in map.springs:
			var sq: Vector3 = sp["p"]
			if Vector2(p.x - sq.x, p.z - sq.z).length() < float(sp["r"]) and absf(p.y - R - sq.y) < 1.0:
				_launch(sp["to"], sp["apex"], 0.0)
				_ev("spring", sq)
				trig_cd = 0.5
				return
		for cn in map.cannons:
			var cq: Vector3 = cn["p"]
			if Vector2(p.x - cq.x, p.z - cq.z).length() < float(cn["r"]) and absf(p.y - R - cq.y) < 1.4:
				p = cq + Vector3(0, R + 0.4, 0)
				_launch(cn["to"], cn["apex"], cn["late"])
				state = "hold"
				_ev("load", p)
				trig_cd = 0.5
				return


# ------------------------------------------------------------------ never stuck

func _safety(dt: float) -> void:
	if not p.is_finite() or not v.is_finite():
		p = map.checkpoints[cp]["p"]
		v = Vector3.ZERO
		bubble()
		return
	var r2 := p.x * p.x + p.z * p.z
	if p.y < Map.SEA_Y or (r2 > 11200.0 and p.y < 1.4):
		_ev("splash", p)
		bubble()
		return
	fall_t = fall_t + dt if state == "free" and not grounded else 0.0
	if fall_t > FALL_T:
		bubble()
		return
	if state == "free" and p.y < Map.ground(p.x, p.z) - 3.0:
		bubble()
		return
	if stick.length() > 0.4 and not brake and p.distance_to(wedge_at) < 1.5:
		wedge_t += dt
		if wedge_t > WEDGE_T:
			bubble()
	else:
		wedge_t = 0.0
		wedge_at = p


func bubble() -> void:
	state = "bubble"
	rib = null
	grip = false
	_grip_was = false
	grounded = false
	from = p
	var c: Dictionary = map.checkpoints[cp]
	to = (c["p"] as Vector3) + Vector3(0, R + 0.9, 0)
	arc_t = 0.0
	v = Vector3.ZERO
	wedge_t = 0.0
	fall_t = 0.0
	bubbles += 1
	fly_yaw = deg_to_rad(float(c["yaw"]))
	_ev("bubble", p)


func _bubble(dt: float) -> void:
	arc_t += dt
	var k := smoothstep(0.0, 1.0, clampf(arc_t / BUBBLE_T, 0.0, 1.0))
	p = from.lerp(to, k) + Vector3(0, sin(k * PI) * minf(8.0, 2.0 + from.distance_to(to) * 0.1), 0)
	up = up.lerp(Vector3.UP, 1.0 - exp(-8.0 * dt)).normalized()
	if arc_t >= BUBBLE_T:
		var keep := cp
		place(to, rad_to_deg(fly_yaw))
		cp = keep
		v = Vector3(0, -1.0, 0)
		_ev("unbubble", p)


# ------------------------------------------------------------------ being hit

## A shove (other balls, bumper cars), whatever the state.
func shove(dv: Vector3, strength: float) -> void:
	if state == "track":
		rib.at(s)
		var sf: Array = rib.surf(u)
		if dv.dot(sf[1]) > 2.5 and not grip:
			_to_free(v + dv)
			attach_cd = 0.15
		else:
			vs += dv.dot(rib.ft)
			vu += dv.dot(sf[2])
	elif state == "free":
		v += dv
	if bonk_cd <= 0.0 and strength > 2.0:
		bonk_cd = 0.18
		_ev("bonk", p, strength / 10.0)


func push_out(d: Vector3) -> void:
	if state == "track":
		rib.at(s)
		s += d.dot(rib.ft)
		u += d.dot((rib.surf(u) as Array)[2])
	elif state == "free":
		p += d


# ------------------------------------------------------------------ looks

func _look(was: Vector3, dt: float) -> void:
	var mv := p - was
	var flat := mv - up * mv.dot(up)
	if state in ["free", "track"] and flat.length() > 0.0005:
		var ax := up.cross(flat).normalized()
		if ax.is_normalized():
			spin = (Quaternion(ax, flat.length() / R) * spin).normalized()
	var want := Vector3.ZERO
	if state == "fly" or state == "hold" or state == "bubble":
		want = Vector3(sin(fly_yaw), 0, cos(fly_yaw))
	elif v.length() > 1.2:
		want = v - up * v.dot(up)
	elif stick.length() > 0.3:
		want = stick
	if want.length() > 0.2:
		var wn := want.normalized()
		if face.dot(wn) <= -0.98:
			face = wn
		elif face.normalized().cross(wn).length_squared() < 1e-6:
			face = face.lerp(wn, 1.0 - exp(-10.0 * dt))   # (nearly) parallel: slerp's axis would be ~0 ("axis must be normalized")
		else:
			face = face.slerp(wn, 1.0 - exp(-10.0 * dt))
	face = face - up * face.dot(up)
	if face.length() < 0.05:
		face = up.cross(Vector3.RIGHT) if absf(up.x) < 0.9 else up.cross(Vector3.FORWARD)
	face = face.normalized()


## Upright-along-the-road basis for the character inside (they face +Z).
func stand() -> Basis:
	var z := face
	var x := up.cross(z).normalized()
	return Basis(x, up, x.cross(up))
