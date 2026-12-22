extends RefCounted
## One puffy-suited dude on Fall Dudes: the movement only. Arcade and floppy,
## worked out against the map's own shapes (falldudes_map.gd), in the island's
## local space. Nothing here hurts: a knock sends you tumbling for a moment,
## then you pop back up.
##
## state: run   on your feet (or jumping)
##        dive  a belly flop forward, then a short slide
##        flop  knocked over: ragdoll tumble, then up
##        held  somebody has hold of you
## Whoever drives it sets stick (world direction, 0..1), jump / dive / shove /
## grab presses before each step(). Things worth a sound go to `events`.

const Map = preload("res://scripts/falldudes_map.gd")

const R1 := 0.62                    # the lower sphere (feet to waist)
const C2 := 1.22
const R2 := 0.55
const GRAV := Map.GRAV
const RUN := 7.4
const ACC := 46.0
const AIR_ACC := 20.0
const JUMP := 10.6
const DIVE_F := 10.5
const DIVE_UP := 4.6
const FLOP_T := 0.65
const IMMUNE_T := 0.9
const STEP_UP := 0.55

var map
var num := 0                        # 1..8 = players, 0 = a resident
var p := Vector3.ZERO
var v := Vector3.ZERO
var face := Vector3(0, 0, 1)
var state := "run"
var t_state := 0.0
var grounded := false
var coyote := 0.0
var jump_buf := 0.0
var floor_s = null                  # the shape underfoot (null = the ground itself)
var floor_n := Vector3.UP
var plat_v := Vector3.ZERO
var launched := 0.0                 # a pad's flight: less steering
var immune := 0.0
var bonk_cd := 0.0
var pad_cd := 0.0
var dive_cd := 0.0
var stagger := 0.0                  # shoved: steering dulled for a moment
var flop_len := FLOP_T
var spin := Vector3.ZERO            # tumble (drawing)
var roll := Basis.IDENTITY
var squash := 0.0
var held_by = null                  # the dude holding this one
var holding = null                  # the dude this one holds
var weapon = null                   # a weapon in hand (falldudes_weapons.gd)
var area := "ground"
var stuck_t := 0.0
var stuck_at := Vector3.ZERO
var recovers := 0                   # (tests) brought back from the sea / a wedge
var bonks := 0                      # (tests) times knocked over
var events: Array = []              # [name, local position, strength]
var was := Vector3.ZERO             # last tick's position (smooth drawing)
var run_t := 0.0
var in_zone := false
var wind := Vector3.ZERO            # a fan's push on somebody standing (m/s, last tick)

# --- inputs
var stick := Vector3.ZERO
var jump := false
var dive := false
var jump_held := false


func place(at: Vector3, yaw: float) -> void:
	p = at
	was = at
	v = Vector3.ZERO
	state = "run"
	t_state = 0.0
	face = Vector3(sin(yaw), 0, cos(yaw))
	grounded = false
	launched = 0.0
	stuck_t = 0.0
	stuck_at = at
	roll = Basis.IDENTITY
	if held_by != null:
		held_by.holding = null
		held_by = null


func _ev(n: String, k := 1.0) -> void:
	events.append([n, p, k])


func speed() -> float:
	return Vector2(v.x, v.z).length()


func can_move() -> bool:
	return state == "run"


## Knocked over: off you go, tumbling. `k` is the new velocity.
func flop(k: Vector3, len := FLOP_T) -> void:
	if immune > 0.0 or state == "held":
		v += k * 0.35
		return
	state = "flop"
	t_state = 0.0
	v = k
	grounded = false
	flop_len = minf(len, 2.0)          # never a long stun
	spin = Vector3(k.z, 0, -k.x).normalized() * clampf(k.length() * 0.9, 4.0, 14.0) if Vector2(k.x, k.z).length() > 0.2 else Vector3(6, 0, 0)
	bonks += 1
	if holding != null:
		let_go(Vector3.ZERO)
	_ev("bonk", clampf(k.length() / 12.0, 0.3, 1.5))


## A light shove: knocked back a bit, steering dulled, no tumble.
func shove(k: Vector3) -> void:
	if state == "held":
		return
	v.x += k.x
	v.z += k.z
	v.y = maxf(v.y, k.y)
	if k.y > 1.0:
		grounded = false
	stagger = 0.3
	_ev("shoved", 0.6)


func let_go(toss: Vector3) -> void:
	var h = holding
	holding = null
	if h != null:
		h.held_by = null
		h.state = "run"
		h.t_state = 0.0
		if toss.length() > 0.1:
			h.immune = 0.0
			h.flop(toss, 0.45)


func step(dt: float) -> void:
	was = p
	t_state += dt
	immune = maxf(0.0, immune - dt)
	bonk_cd = maxf(0.0, bonk_cd - dt)
	pad_cd = maxf(0.0, pad_cd - dt)
	dive_cd = maxf(0.0, dive_cd - dt)
	stagger = maxf(0.0, stagger - dt)
	launched = maxf(0.0, launched - dt)
	squash = maxf(0.0, squash - dt * 3.0)
	jump_buf = 0.14 if jump else maxf(0.0, jump_buf - dt)
	coyote = 0.11 if grounded else maxf(0.0, coyote - dt)
	if state == "held":
		jump = false
		dive = false
		return                      # the holder places us
	var surf: int = floor_s.surf if floor_s != null and grounded else Map.S_NORM
	var mult := 1.0
	var acc := ACC
	if surf == Map.S_GOO:
		mult = 0.45
	elif surf == Map.S_ICE:
		acc = 6.0
	elif surf == Map.S_NET:
		mult = 0.85
		acc = 30.0
	var hv := Vector3(v.x, 0, v.z)
	var want := stick * RUN * mult
	match state:
		"run":
			if stick.length() > 0.15:
				face = face.slerp(Vector3(stick.x, 0, stick.z).normalized(), 1.0 - exp(-14.0 * dt)).normalized() if face.dot(stick.normalized()) > -0.95 else Vector3(stick.x, 0, stick.z).normalized()
			if grounded:
				var tgt := want + Vector3(plat_v.x, 0, plat_v.z) + wind
				if stagger > 0.0:
					acc *= 0.25
				hv = hv.move_toward(tgt, acc * dt)
				if surf == Map.S_ICE or surf == Map.S_NET:
					var dn := Vector3(floor_n.x, 0, floor_n.z)
					hv += dn * GRAV * (0.5 if surf == Map.S_ICE else 0.9) * dt
			else:
				if launched > 0.0:
					hv += want * 0.6 * dt
				elif stick.length() > 0.1:
					hv = hv.move_toward(want.normalized() * maxf(want.length(), hv.length() if hv.dot(want) > 0.0 else 0.0), AIR_ACC * dt)
				else:
					hv = hv.move_toward(Vector3.ZERO, 3.0 * dt)
			if jump_buf > 0.0 and (grounded or coyote > 0.0):
				jump_buf = 0.0
				coyote = 0.0
				v.y = JUMP * (0.78 if surf == Map.S_GOO else 1.0) + maxf(0.0, plat_v.y)
				grounded = false
				squash = 0.6
				_ev("jump")
			if dive and dive_cd <= 0.0:
				state = "dive"
				t_state = 0.0
				dive_cd = 0.6
				var f := face
				if stick.length() > 0.2:
					f = Vector3(stick.x, 0, stick.z).normalized()
					face = f
				var sp := maxf(DIVE_F, hv.length() + 2.5)
				hv = f * minf(sp, 13.0)
				v.y = maxf(v.y, DIVE_UP) if not grounded else DIVE_UP + 1.0
				grounded = false
				_ev("dive")
		"dive":
			if stick.length() > 0.2 and not grounded:
				hv = hv.rotated(Vector3.UP, clampf(hv.signed_angle_to(stick, Vector3.UP), -1.0, 1.0) * dt * 1.2)
			if grounded:
				hv = hv.move_toward(Vector3(plat_v.x, 0, plat_v.z), (12.0 if surf != Map.S_ICE else 3.0) * dt)
				if t_state > 0.25 and (jump or hv.length() < 2.0 or t_state > 1.1):
					state = "run"
					t_state = 0.0
					if jump:
						v.y = JUMP * 0.7
						grounded = false
						_ev("jump")
			elif t_state > 2.5:
				state = "flop"
				t_state = 0.0
				flop_len = 0.3
		"flop":
			if grounded:
				hv = hv.move_toward(Vector3(plat_v.x, 0, plat_v.z), 16.0 * dt)
				spin = spin.move_toward(Vector3.ZERO, 30.0 * dt)
				if t_state > flop_len or (jump and t_state > 0.3):
					state = "run"
					t_state = 0.0
					immune = IMMUNE_T
					v.y = 4.0
					grounded = false
					roll = Basis.IDENTITY
					_ev("up")
			elif stick.length() > 0.1:
				hv += stick * 2.0 * dt
			if spin.length() > 0.1:
				roll = (Basis(spin.normalized(), spin.length() * dt) * roll).orthonormalized()
	v.x = hv.x
	v.z = hv.z
	v.y -= GRAV * dt
	_zones(dt)
	v.y = maxf(v.y, -40.0)
	# --- move, in small enough steps not to pass through a slab
	var was_ground := grounded
	var n := clampi(int(ceil(v.length() * dt / 0.3)), 1, 6)
	var sdt := dt / n
	grounded = false
	for i in n:
		p += v * sdt
		_collide(dt, was_ground)
	# stick to the floor walking down slopes / off a moving platform's dip
	if was_ground and not grounded and v.y <= 0.5 + plat_v.y and state != "flop":
		var keep := p
		var vy := v.y
		p.y -= 0.3
		_collide(dt, true)
		if not grounded:
			p = keep
			v.y = vy
	if not grounded:
		floor_s = null
		plat_v = plat_v.move_toward(Vector3.ZERO, 30.0 * dt)
	jump = false
	dive = false
	run_t += dt * (4.0 + speed() * 1.3)
	_safety(dt)


func _zones(dt: float) -> void:
	in_zone = false
	wind = Vector3.ZERO
	for z in map.zones:
		var q: Vector3 = (z["inv"] as Transform3D) * (p + Vector3(0, 0.9, 0))
		var hh: Vector3 = z["h"]
		if absf(q.x) > hh.x or absf(q.y) > hh.y or absf(q.z) > hh.z:
			continue
		if z.get("draft", false):
			in_zone = true
			var top: float = z["up"]
			v.y += GRAV * dt
			var tv := clampf((top - p.y) * 2.6, -3.0, 9.0)
			v.y = move_toward(v.y, tv, 40.0 * dt)
			if state == "flop":
				state = "run"
		else:
			var u := fposmod(map.clock * float(z["w"]) + float(z["ph"]), 1.0)
			if u < float(z["duty"]):
				in_zone = true
				var a: Vector3 = z["acc"]
				if grounded:
					# on your feet you lean into it, but it still shoves you along
					wind += Vector3(a.x, 0, a.z).normalized() * 4.0
				else:
					v += a * dt


func _collide(dt: float, was_ground: bool) -> void:
	# the ground itself
	var gy := Map.ground(p.x, p.z)
	if p.y < gy:
		p.y = gy
		if v.y < -6.0:
			_landed(v.y)
		v.y = maxf(v.y, 0.0)
		grounded = true
		floor_s = null
		floor_n = Vector3.UP
		plat_v = Vector3.ZERO
		area = "ground"
	var c1 := p + Vector3(0, R1, 0)
	for s in map.near(c1):
		if not s.on or c1.x < s.lo.x - 1.3 or c1.x > s.hi.x + 1.3 or c1.z < s.lo.z - 1.3 or c1.z > s.hi.z + 1.3 or p.y > s.hi.y + 0.5 or p.y + 1.9 < s.lo.y:
			continue
		var q := Map.touch(s, p + Vector3(0, R1, 0), R1)
		if q.w > 0.0:
			_hit(s, Vector3(q.x, q.y, q.z), q.w, true, dt, was_ground)
		var q2 := Map.touch(s, p + Vector3(0, C2, 0), R2)
		if q2.w > 0.0:
			_hit(s, Vector3(q2.x, q2.y, q2.z), q2.w, false, dt, was_ground)


func _hit(s, n: Vector3, depth: float, low: bool, dt: float, was_ground: bool) -> void:
	var at := p + Vector3(0, R1 if low else C2, 0) - n * (R1 if low else R2)
	var sv: Vector3 = s.vel_at(at, dt) if s.mot != Map.M_NONE else Vector3.ZERO
	if low and n.y > 0.6:
		# standing on it
		p.y += minf(depth / n.y, 0.9)
		var rel := v.y - sv.y
		grounded = true
		floor_s = s
		floor_n = n
		area = s.area
		plat_v = sv
		if s.surf == Map.S_BELT:
			plat_v += s.xf.basis * s.vec
		if s.mot == Map.M_TILT:
			var lp: Vector3 = s.inv * p
			s.load += Vector2(lp.z, -lp.x)
		match s.surf:
			Map.S_PAD:
				if pad_cd <= 0.0:
					v = s.vec if s.aim == Vector3.INF else Map.lob(p, s.aim, s.aim_t)
					pad_cd = 0.4
					launched = 1.3
					grounded = false
					if state != "run":
						state = "run"
						t_state = 0.0
					squash = 1.0
					_ev("pad")
					return
			Map.S_BOUNCE:
				if pad_cd <= 0.0:
					v.y = s.vec.y
					pad_cd = 0.25
					grounded = false
					squash = 1.0
					_ev("boing")
					return
			Map.S_NET:
				if rel < -7.0:
					v.y = sv.y - rel * 0.3
					grounded = false
					_ev("net", clampf(-rel / 20.0, 0.2, 1.2))
					return
		if rel < -6.0:
			_landed(rel)
		v.y = maxf(v.y, sv.y)
		_bonk(s, n, sv)
		return
	if n.y < -0.5:
		# a ceiling: something coming down on top of us
		p += n * depth
		if v.y - sv.y > 0.0:
			v.y = sv.y
		if grounded or was_ground:
			var out := Vector3(p.x - s.xf.origin.x, 0, p.z - s.xf.origin.z)
			if out.length() < 0.1:
				out = -face
			if s.bonk > 0.0:
				immune = 0.0
				flop(out.normalized() * 9.0 + Vector3(0, 3.0, 0), 0.7)
			else:
				p += out.normalized() * 0.15
		return
	# a wall
	var hn := Vector3(n.x, 0, n.z)
	if hn.length() > 0.05:
		hn = hn.normalized()
	p += n * depth if n.y > 0.0 or not grounded else hn * depth
	var rel2 := v - sv
	var vn := rel2.dot(n)
	if vn < 0.0:
		v -= n * vn
	# step up onto low ledges
	if low and (was_ground or coyote > 0.0) and state == "run" and stick.dot(-hn) > 0.3 and at.y - p.y < STEP_UP and v.y < 4.0:
		v.y = 5.2
	_bonk(s, n, sv)


func _bonk(s, n: Vector3, sv: Vector3) -> void:
	if s.bonk <= 0.0 or bonk_cd > 0.0:
		return
	var hn := Vector3(n.x, 0, n.z)
	if s.mot == Map.M_NONE or s.mot == Map.M_TILT:
		# a springy bumper: boing off it, still on your feet
		if hn.length() > 0.1:
			hn = hn.normalized()
			var keep := v.y
			v = hn * s.bonk
			v.y = maxf(keep, 2.5)
			grounded = false
			bonk_cd = 0.25
			stagger = 0.35
			_ev("bumper")
		return
	var sp := sv.length()
	if sp < 2.0:
		return
	bonk_cd = 0.5
	# a good shove, not a cannon: most knocks leave you on (or just off) the
	# thing you were on, the big hammers send you over the side
	var k: Vector3 = hn.normalized() * float(s.bonk) * 0.35 if hn.length() > 0.1 else Vector3.ZERO
	k += Vector3(sv.x, 0, sv.z) * 0.5
	k = k.limit_length(float(s.bonk) * 0.8)
	k.y = 3.5 + s.bonk * 0.15
	flop(k, 0.7)


func _landed(vy: float) -> void:
	var k := clampf(-vy / 18.0, 0.2, 1.4)
	squash = maxf(squash, k)
	_ev("land", k)
	if state == "run" and vy < -24.0:
		# a long drop: a comic splat
		state = "flop"
		t_state = 0.0
		flop_len = 0.5
		spin = Vector3.ZERO
		roll = Basis(Vector3.RIGHT, PI * 0.5)


## The sea and being wedged both bring you back to the bottom tier.
func _safety(dt: float) -> void:
	var r := Vector2(p.x, p.z).length()
	if (p.y < -0.6 and r > Map.LAND_R) or p.y < -6.0 or not p.is_finite():
		_ev("splash")
		recover()
		return
	var moved := p.distance_to(stuck_at)
	if moved > 0.6:
		stuck_at = p
		stuck_t = 0.0
		return
	# not moving although we're airborne (caught on something), or tumbling
	# for too long: give it a few seconds, then out
	if (not grounded and state != "held" and not in_zone) or (state == "flop" and t_state > 3.0) or (state == "dive" and t_state > 3.0):
		stuck_t += dt
	else:
		stuck_t = maxf(0.0, stuck_t - dt)
	if stuck_t > 3.0:
		recover()


## Back to the bottom tier (the plaza's edge in line with where we were).
func recover() -> void:
	recovers += 1
	var a := atan2(p.x, -p.z) if p.is_finite() else 0.0
	var r := 92.0
	if not p.is_finite():
		a = 0.0
	# keep clear of the dock lane
	var at := Vector3(sin(a) * r, Map.G + 7.0, -cos(a) * r)
	place(at, a + PI)
	state = "flop"
	t_state = 0.0
	flop_len = 0.4
	spin = Vector3(4, 0, 0)
	_ev("recover")
