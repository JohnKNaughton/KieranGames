extends RefCounted
## Fall Dudes (cell 0,6): the shape of the course, in the island's local space
## (north = -z, the dock). Everything solid is an analytic shape (box, upright
## cylinder, ball, capsule) on a deterministic clock, so obstacles cost a
## transform each and the dudes (falldudes_dude.gd) collide with them without
## the physics engine. falldudes_island.gd draws it; the static parts are also
## baked into one trimesh for Old Rudder, the camera and Wren on the dock.
##
## The climb: ten stages wind round a three-tier cake tower. Each stage runs
## between two round decks; under most stages hangs a net that slopes back to a
## springy strip, which bounces you up onto that stage's start deck. Bigger
## falls land on the tier below (terrace 1, terrace 2, the ground), and each of
## those has a ramp back up to the deck where its tier starts.

const BOX := 0
const CYL := 1
const BALL := 2
const CAP := 3

const S_NORM := 0
const S_GOO := 1
const S_ICE := 2
const S_BELT := 3
const S_BOUNCE := 4                 # trampolines: up at vec.y, keep the run
const S_NET := 5
const S_PAD := 6                    # launch pads: velocity = vec (world)

const M_NONE := 0
const M_SPIN := 1
const M_SWING := 2
const M_SLIDE := 3
const M_SLAM := 4
const M_BLINK := 5
const M_ROLL := 6
const M_TILT := 7
const M_PUNCH := 8

const G := 2.0                      # the ground floor
const LAND_R := 100.0
const BEACH_R := 114.0
const TER1_Y := 20.0
const TER1_R := 62.0
const TER2_Y := 34.0
const TER2_R := 33.0
const CORE_R := 14.0
const SUMMIT_Y := 64.0
const SUMMIT_R := 15.0
const DECK_R := 7.5
const SPIRAL_R := 21.0
const SPIRAL_W := 6.0
const GATE_Z := -100.0
const DOCK_Y := 1.6
const CELL := 6.0
const GRAV := 26.0                  # the dudes' gravity (pads aim with it)
const BELL := Vector3(0, SUMMIT_Y + 3.4, 2.0)

## [angle deg (0 = north, clockwise), radius, top y]
const DECKS := [[20.0, 80.0, 7.0], [75.0, 80.0, 11.0], [130.0, 80.0, 15.0], [185.0, 80.0, 19.0], [240.0, 78.0, 23.0],
	[300.0, 60.0, 28.0], [0.0, 52.0, 33.0], [70.0, 48.0, 38.0], [150.0, 42.0, 43.0], [250.0, 32.0, 48.0]]

const STAGES := [
	{"name": "THE TWIRLIES", "col": Color("ff6b6b"), "alt": Color("ffd0c8")},
	{"name": "BONK ALLEY", "col": Color("ff9f1c"), "alt": Color("ffe2b0")},
	{"name": "BOINGO FIELD", "col": Color("2ec4b6"), "alt": Color("c8f4ef")},
	{"name": "THE WOBBLES", "col": Color("9b5de5"), "alt": Color("e4d2fa")},
	{"name": "LOG JAM", "col": Color("c97b3c"), "alt": Color("f2d8b4")},
	{"name": "BLOW HARD", "col": Color("4ea8de"), "alt": Color("d2ecfa")},
	{"name": "GOO & GLOSS", "col": Color("f15bb5"), "alt": Color("fcd4ec")},
	{"name": "MIND THE GAP", "col": Color("3a86ff"), "alt": Color("cfe0ff")},
	{"name": "TREADMILL TANTRUM", "col": Color("80b918"), "alt": Color("def5b8")},
	{"name": "LAST GASP", "col": Color("ffbe0b"), "alt": Color("fff1c2")},
]


## One solid thing. Its pose is base * motion(t) * loc.
class Shape:
	var kind := 0
	var h := Vector3.ONE             # BOX half size; CYL/CAP (radius, half height); BALL (radius)
	var base := Transform3D.IDENTITY
	var loc := Transform3D.IDENTITY
	var xf := Transform3D.IDENTITY
	var inv := Transform3D.IDENTITY
	var prev := Transform3D.IDENTITY
	var mot := 0
	var axis := Vector3.UP
	var amp := 0.0
	var w := 0.0
	var ph := 0.0
	var duty := 0.6
	var dir := Vector3.ZERO          # SLIDE / PUNCH / ROLL direction (base space)
	var surf := 0
	var vec := Vector3.ZERO          # belt speed (base space), bounce / pad velocity (world)
	var aim := Vector3.INF           # pads: where they lob you to (from wherever you stand)
	var aim_t := 1.0
	var bonk := 0.0                  # moving: knocks you over; still: a springy bumper
	var on := true
	var stage := -1
	var area := ""                   # where you are when you stand on it (recovery)
	var col := Color.WHITE
	var alt := Color.WHITE
	var look := ""                   # "" = baked with the stage; else drawn as a mover
	var lo := Vector3.ZERO           # world bounds over the whole motion
	var hi := Vector3.ZERO
	var tilt := Vector2.ZERO         # M_TILT state: pitch, roll
	var tilt_v := Vector2.ZERO
	var load := Vector2.ZERO
	var warn := 0.0                  # 0..1 how close a blink / slam / punch is (drawing)
	var node: Node3D = null
	var id := 0

	func period() -> float:
		if mot == M_SPIN or mot == M_SWING or mot == M_SLIDE:
			return TAU / maxf(absf(w), 0.001)
		if mot == M_SLAM or mot == M_PUNCH or mot == M_ROLL or mot == M_BLINK:
			return 1.0 / maxf(absf(w), 0.001)
		return 1.0

	func phase(t: float) -> float:
		return fposmod(t * w + ph, 1.0)

	func pose_at(t: float) -> Transform3D:
		match mot:
			M_SPIN:
				return base * Transform3D(Basis(axis, w * t + ph), Vector3.ZERO) * loc
			M_SWING:
				return base * Transform3D(Basis(axis, amp * sin(w * t + ph)), Vector3.ZERO) * loc
			M_SLIDE:
				return base * Transform3D(Basis.IDENTITY, dir * (amp * sin(w * t + ph))) * loc
			M_SLAM:
				return base * Transform3D(Basis.IDENTITY, dir * (amp * slam_k(phase(t)))) * loc
			M_PUNCH:
				return base * Transform3D(Basis.IDENTITY, dir * (amp * punch_k(phase(t)))) * loc
			M_ROLL:
				var u := phase(t)
				var d := amp * u
				return base * Transform3D(Basis(axis, -d / maxf(h.x, 0.1)), dir * d) * loc
			M_TILT:
				return base * Transform3D(Basis.from_euler(Vector3(tilt.x, 0, tilt.y)), Vector3.ZERO) * loc
		return base * loc

	## 0 up, 1 down. Waits, shivers (drawn only), drops fast, rests, rises.
	static func slam_k(u: float) -> float:
		if u < 0.62:
			return 0.0
		if u < 0.67:
			var k := (u - 0.62) / 0.05
			return k * k
		if u < 0.84:
			return 1.0
		return 1.0 - (u - 0.84) / 0.16

	static func punch_k(u: float) -> float:
		if u < 0.55:
			return 0.0
		if u < 0.76:
			return -0.18 * sin((u - 0.55) / 0.21 * PI * 0.5)
		if u < 0.8:
			return lerpf(-0.18, 1.0, (u - 0.76) / 0.04)
		if u < 0.88:
			return 1.0
		return 1.0 - (u - 0.88) / 0.12

	func blink_on(t: float) -> bool:
		return phase(t) < duty

	## How close the next hit / vanish is, 0..1 (for tells).
	func warn_at(t: float) -> float:
		var u := phase(t)
		match mot:
			M_SLAM:
				return clampf((u - 0.4) / 0.22, 0.0, 1.0) if u < 0.62 else 0.0
			M_PUNCH:
				return clampf((u - 0.4) / 0.36, 0.0, 1.0) if u < 0.76 else 0.0
			M_BLINK:
				return clampf((u - (duty - 0.2)) / 0.2, 0.0, 1.0) if u < duty else 0.0
		return 0.0

	func set_pose(t: float) -> void:
		prev = xf
		xf = pose_at(t)
		inv = xf.affine_inverse()
		if mot == M_ROLL and prev.origin.distance_squared_to(xf.origin) > 9.0:
			prev = xf
		if mot == M_BLINK:
			on = blink_on(t)
		if mot == M_ROLL:
			var u := phase(t)
			on = u > 0.02 and u < 0.97

	## World velocity of the body at world point q over the last tick.
	func vel_at(q: Vector3, dt: float) -> Vector3:
		if mot == M_NONE or mot == M_BLINK:
			return Vector3.ZERO
		return (q - prev * (inv * q)) / dt


## A route point for the residents and the test runner.
## flag: "" walk | jump (jump here toward the next) | dive | pad | bounce | wait | draft
class Way:
	var p := Vector3.ZERO
	var flag := ""
	var stage := 0


var shapes: Array = []              # every Shape
var movers: Array = []              # the ones that move
var tilts: Array = []
var zones: Array = []               # fans: {xf, inv, h, acc, up, w, ph, duty, stage}
var stage_c: Array = []             # [centre, radius] per stage (11: the summit)
var stage_frames: Array = []        # Transform3D per stage (local frame, z = forward)
var stage_len: Array = []
var stage_movers: Array = []        # Array of movers per stage
var decks: Array = []               # world centre of each deck's top
var route: Array = []               # Way, dock to summit
var racks: Array = []               # {"p", "kind"} weapon spots
var homes: Array = []               # [area, point to walk to, then the deck it leads up to]
var nets: Array = []                # {"k", "strip"} per stage net
var signs: Array = []               # [text, pos, yaw, col]
var deco: Array = []                # [mesh, xf, col] baked with the stage (no collision)
var deco_stage: Array = []
var grid := {}
var clock := 0.0                    # the course's time (falldudes_island.gd keeps it)
var build_t := 0.0
var _cur := -1                      # stage being built
var _F := Transform3D.IDENTITY      # its frame


# ====================================================================== queries

## The launch velocity that carries you from a to b in T seconds.
static func lob(a: Vector3, b: Vector3, T: float) -> Vector3:
	return Vector3((b.x - a.x) / T, (b.y - a.y) / T + 0.5 * GRAV * T, (b.z - a.z) / T)


static func ground(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	if r <= LAND_R:
		return G
	if r >= BEACH_R:
		return -3.0
	var k := (r - LAND_R) / (BEACH_R - LAND_R)
	return lerpf(G, -2.2, k * k * (3.0 - 2.0 * k))


static func polar(a_deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(a_deg)
	return Vector3(sin(a) * r, y, -cos(a) * r)


static func _key(ix: int, iz: int) -> int:
	return (ix + 128) + (iz + 128) * 512


## Shapes that may touch something at p (one grid cell).
func near(p: Vector3) -> Array:
	return grid.get(_key(floori(p.x / CELL), floori(p.z / CELL)), [])


func _hash(s) -> void:
	for ix in range(floori((s.lo.x - 1.0) / CELL), floori((s.hi.x + 1.0) / CELL) + 1):
		for iz in range(floori((s.lo.z - 1.0) / CELL), floori((s.hi.z + 1.0) / CELL) + 1):
			var k := _key(ix, iz)
			if not grid.has(k):
				grid[k] = []
			(grid[k] as Array).append(s)


## Contact of a sphere (centre c, radius r) with s: (normal, depth); w <= 0: none.
static func touch(s, c: Vector3, r: float) -> Vector4:
	var q: Vector3 = s.inv * c
	var hh: Vector3 = s.h
	match s.kind:
		BOX:
			var cl := q.clamp(-hh, hh)
			var d := q - cl
			var l2 := d.length_squared()
			if l2 >= r * r:
				return Vector4.ZERO
			if l2 > 1e-8:
				var l := sqrt(l2)
				var n: Vector3 = s.xf.basis * (d / l)
				return Vector4(n.x, n.y, n.z, r - l)
			var px := hh.x - absf(q.x)
			var py := hh.y - absf(q.y)
			var pz := hh.z - absf(q.z)
			var nl := Vector3(signf(q.x) if q.x != 0.0 else 1.0, 0, 0)
			var pen := px
			if py <= pen:
				pen = py
				nl = Vector3(0, signf(q.y) if q.y != 0.0 else 1.0, 0)
			if pz < pen:
				pen = pz
				nl = Vector3(0, 0, signf(q.z) if q.z != 0.0 else 1.0)
			var n2: Vector3 = s.xf.basis * nl
			return Vector4(n2.x, n2.y, n2.z, pen + r)
		CYL:
			var rh := Vector2(q.x, q.z)
			var L := rh.length()
			var cy := clampf(q.y, -hh.y, hh.y)
			if L > hh.x or absf(q.y) > hh.y:
				var cr := rh * (hh.x / L) if L > hh.x else rh
				var d := Vector3(q.x - cr.x, q.y - cy, q.z - cr.y)
				var l := d.length()
				if l >= r or l < 1e-6:
					return Vector4.ZERO
				var n: Vector3 = s.xf.basis * (d / l)
				return Vector4(n.x, n.y, n.z, r - l)
			var side := hh.x - L
			var top := hh.y - absf(q.y)
			if top < side:
				var n3: Vector3 = s.xf.basis * Vector3(0, signf(q.y) if q.y != 0.0 else 1.0, 0)
				return Vector4(n3.x, n3.y, n3.z, top + r)
			var dn := Vector3(rh.x, 0, rh.y) / L if L > 1e-5 else Vector3(1, 0, 0)
			var n4: Vector3 = s.xf.basis * dn
			return Vector4(n4.x, n4.y, n4.z, side + r)
		BALL:
			var d2: Vector3 = c - s.xf.origin
			var l3: float = d2.length()
			if l3 >= r + hh.x or l3 < 1e-6:
				return Vector4.ZERO
			var n5: Vector3 = d2 / l3
			return Vector4(n5.x, n5.y, n5.z, r + hh.x - l3)
		CAP:
			var d3 := q - Vector3(0, clampf(q.y, -hh.y, hh.y), 0)
			var l4 := d3.length()
			if l4 >= r + hh.x or l4 < 1e-6:
				return Vector4.ZERO
			var n6: Vector3 = s.xf.basis * (d3 / l4)
			return Vector4(n6.x, n6.y, n6.z, r + hh.x - l4)
	return Vector4.ZERO


## The highest standing surface under (x, z) between y0 and y1: [y, shape or null].
func floor_at(x: float, z: float, y1: float, y0: float) -> Array:
	var best := -INF
	var bs = null
	var gy := ground(x, z)
	if gy <= y1 and gy >= y0:
		best = gy
	var c := Vector3(x, y1, z)
	for s in near(c):
		if not s.on or s.hi.y < y0 or s.lo.y > y1 + 0.5:
			continue
		# march a thin probe down
		var y := y1
		while y > maxf(y0, s.lo.y - 0.2):
			var q := touch(s, Vector3(x, y, z), 0.05)
			if q.w > 0.0 and q.y > 0.5:
				if y > best:
					best = y
					bs = s
				break
			y -= 0.25
	return [best, bs]


# ====================================================================== moving things

func tick(t: float, awake: Array) -> void:
	for k in stage_movers.size():
		if not awake[k]:
			continue
		for s in stage_movers[k]:
			s.set_pose(t)


func set_all(t: float) -> void:
	for s in movers:
		s.set_pose(t)
		s.prev = s.xf


## The tilt planks lean under whoever stands on them, and settle back.
func tilt_tick(dt: float) -> void:
	for s in tilts:
		var acc: Vector2 = s.load * 0.12 - s.tilt * 2.4 - s.tilt_v * 2.2
		s.tilt_v += acc * dt
		s.tilt += s.tilt_v * dt
		var lim := 0.34
		if absf(s.tilt.x) > lim:
			s.tilt.x = clampf(s.tilt.x, -lim, lim)
			s.tilt_v.x = 0.0
		if absf(s.tilt.y) > lim:
			s.tilt.y = clampf(s.tilt.y, -lim, lim)
			s.tilt_v.y = 0.0
		s.load = Vector2.ZERO


## Is walking from a to b at `speed`, starting at time t, clear of every knock
## and every vanished tile on the way? (The residents and the runner use it.)
func clear_path(a: Vector3, b: Vector3, t: float, speed: float, look := 0.0) -> bool:
	var d := b - a
	var len := Vector2(d.x, d.z).length()
	var T := len / maxf(speed, 0.5) + look
	var n := int(ceil(T / 0.1)) + 1
	for i in n + 1:
		var tau := minf(T, i * 0.1)
		var k := clampf(tau * speed / maxf(len, 0.01), 0.0, 1.0)
		var pt := a + d * k
		for s in near(pt):
			if s.mot == M_NONE or s.mot == M_TILT:
				continue
			if s.lo.y > pt.y + 2.6 or s.hi.y < pt.y - 1.2:
				continue
			if s.mot == M_BLINK:
				var top: Vector3 = s.base.origin
				if absf(pt.y - (top.y + s.h.y)) < 0.8 and _inside_xz(s, pt) and not s.blink_on(t + tau + 0.15):
					return false
				continue
			if s.bonk <= 0.0 and s.mot != M_SLIDE and s.mot != M_SLAM:
				continue
			var xf: Transform3D = s.pose_at(t + tau)
			var keep_x: Transform3D = s.xf
			var keep_i: Transform3D = s.inv
			s.xf = xf
			s.inv = xf.affine_inverse()
			var hit := touch(s, pt + Vector3(0, 0.7, 0), 1.0).w > 0.0 or touch(s, pt + Vector3(0, 1.5, 0), 0.9).w > 0.0
			s.xf = keep_x
			s.inv = keep_i
			if hit:
				return false
	return true


## When will something moving first knock into the legs (x) or the body (y)
## of somebody standing at p? Seconds from t, INF if not within `horizon`.
func threat(p: Vector3, t: float, horizon: float) -> Vector2:
	var lo := INF
	var hi := INF
	var list: Array = near(p)
	var tau := 0.0
	while tau <= horizon:
		for s in list:
			if s.bonk <= 0.0 or s.mot == M_NONE or s.mot == M_TILT or s.mot == M_BLINK:
				continue
			if s.lo.y > p.y + 2.4 or s.hi.y < p.y - 0.5:
				continue
			var xf: Transform3D = s.pose_at(t + tau)
			var keep_x: Transform3D = s.xf
			var keep_i: Transform3D = s.inv
			s.xf = xf
			s.inv = xf.affine_inverse()
			if lo == INF and touch(s, p + Vector3(0, 0.62, 0), 0.8).w > 0.0:
				lo = tau
			if hi == INF and touch(s, p + Vector3(0, 1.45, 0), 0.7).w > 0.0:
				hi = tau
			s.xf = keep_x
			s.inv = keep_i
		if lo < INF and hi < INF:
			break
		tau += 0.05
	return Vector2(lo, hi)


static func _inside_xz(s, pt: Vector3) -> bool:
	var q: Vector3 = s.base.affine_inverse() * pt
	return absf(q.x) < s.h.x + 0.3 and absf(q.z) < s.h.z + 0.3


# ====================================================================== building

func add(kind: int, xf: Transform3D, h: Vector3, col: Color, surf := S_NORM):
	var s := Shape.new()
	s.kind = kind
	s.base = xf
	s.h = h
	s.col = col
	s.alt = col.lightened(0.35)
	s.surf = surf
	s.stage = _cur
	s.id = shapes.size()
	s.area = ("stage:%d" % _cur) if _cur >= 0 else ""
	shapes.append(s)
	return s


## Stage-local helpers (x right, y up from the start deck, z forward).
func _L(p: Vector3) -> Vector3:
	return _F * p


func box(c: Vector3, size: Vector3, col: Color, surf := S_NORM, rot := Basis.IDENTITY):
	return add(BOX, Transform3D(_F.basis * rot, _F * c), size * 0.5, col, surf)


## A flat slab whose top is at y, from z0 to z1, w wide, centred on x.
func plat(x: float, z0: float, z1: float, w: float, y: float, col: Color, surf := S_NORM, thick := 0.8):
	return box(Vector3(x, y - thick * 0.5, (z0 + z1) * 0.5), Vector3(w, thick, z1 - z0), col, surf)


## A slab whose top runs from (z0, y0) up to (z1, y1).
func slope(x: float, z0: float, z1: float, w: float, y0: float, y1: float, col: Color, surf := S_NORM, thick := 0.8):
	var ang := atan2(y1 - y0, z1 - z0)
	var rot := Basis(Vector3.RIGHT, -ang)
	var len := Vector2(z1 - z0, y1 - y0).length()
	var top := Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	return box(top - rot.y * (thick * 0.5), Vector3(w, thick, len + 0.02), col, surf, rot)


## An upright cylinder whose top is at y.
func post(x: float, z: float, r: float, y: float, col: Color, depth := 1.0, surf := S_NORM):
	return add(CYL, Transform3D(_F.basis, _F * Vector3(x, y - depth * 0.5, z)), Vector3(r, depth * 0.5, 0), col, surf)


func way(p: Vector3, flag := "") -> void:
	var w := Way.new()
	w.p = _L(p)
	w.flag = flag
	w.stage = _cur
	route.append(w)


## A route point given in world space (whatever frame is current).
func _wway(p: Vector3, flag := "") -> void:
	var keep := _F
	_F = Transform3D.IDENTITY
	way(p, flag)
	_F = keep


func mover(s, mot: int):
	s.mot = mot
	s.look = "m"
	movers.append(s)
	(stage_movers[maxi(_cur, 0)] as Array).append(s)
	return s


## A bar spinning flat round a hub (centre c on the floor y, bar `hgt` above it).
func spinner(c: Vector3, half: float, hgt: float, w: float, ph: float, col: Color, thick := 0.6):
	var s = add(BOX, Transform3D(_F.basis, _F * (c + Vector3(0, hgt, 0))), Vector3(half, thick * 0.5, thick * 0.5), col)
	s.axis = Vector3.UP
	s.w = w
	s.ph = ph
	s.bonk = 11.0
	return mover(s, M_SPIN)


func hub(c: Vector3, r: float, hgt: float, col: Color) -> void:
	add(CYL, Transform3D(_F.basis, _F * (c + Vector3(0, hgt * 0.5, 0))), Vector3(r, hgt * 0.5, 0), col)


## A pendulum hammer: pivot p (stage local), arm length, swinging across x.
func hammer(p: Vector3, arm: float, amp: float, w: float, ph: float, col: Color):
	var s = add(CAP, Transform3D(_F.basis, _F * p), Vector3(0.95, 1.15, 0), col)
	s.loc = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -arm, 0))
	s.axis = Vector3(0, 0, 1)
	s.amp = amp
	s.w = w
	s.ph = ph
	s.bonk = 14.0
	s.look = "hammer"
	return mover(s, M_SWING)


func puncher(c: Vector3, d: Vector3, reach: float, w: float, ph: float, col: Color):
	var s = add(BOX, Transform3D(_F.basis, _F * c), Vector3(0.65, 0.65, 0.65), col)
	s.dir = d.normalized()
	s.amp = reach
	s.w = w
	s.ph = ph
	s.bonk = 13.0
	s = mover(s, M_PUNCH)
	s.look = "glove"
	return s


func pad(c: Vector3, target: Vector3, T: float, col := Color("ffd23f")):
	var s = post(c.x, c.z, 1.5, c.y + 0.15, col, 0.4, S_PAD)
	var a: Vector3 = _L(c + Vector3(0, 0.15, 0))
	var b: Vector3 = _L(target)
	s.vec = Vector3((b.x - a.x) / T, (b.y - a.y) / T + 0.5 * GRAV * T, (b.z - a.z) / T)
	s.aim = b
	s.aim_t = T
	s.look = "pad"
	return s


func tramp(c: Vector3, r: float, up: float, col := Color("2ec4b6")):
	var s = post(c.x, c.z, r, c.y + 0.25, col, 0.5, S_BOUNCE)
	s.vec = Vector3(0, up, 0)
	return s


func _deco(mesh: Mesh, xf: Transform3D, col: Color) -> void:
	deco.append([mesh, xf, col])
	deco_stage.append(_cur)


func build() -> void:
	var t0 := Time.get_ticks_usec()
	for i in 11:
		stage_movers.append([])
	# --- decks: world centres
	for d in DECKS:
		decks.append(polar(float(d[0]), float(d[1]), float(d[2])))
	_cur = -1
	_F = Transform3D.IDENTITY
	_tiers()
	for k in 9:
		_stage(k)
	_spiral()
	_summit()
	_extras()
	# bounds + grid
	for s in shapes:
		_bounds(s)
		_hash(s)
	build_t = (Time.get_ticks_usec() - t0) / 1000.0


func _bounds(s) -> void:
	var r: float = s.h.length() + 0.05
	if s.kind == CYL or s.kind == CAP:
		r = Vector2(s.h.x, s.h.y + (s.h.x if s.kind == CAP else 0.0)).length() + 0.05
	if s.kind == BALL:
		r = s.h.x + 0.05
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var n := 1 if s.mot == M_NONE or s.mot == M_BLINK else 32
	var per: float = s.period()
	for i in n:
		var xf: Transform3D = s.pose_at(per * i / float(n))
		var o := xf.origin
		lo = lo.min(o - Vector3.ONE * r)
		hi = hi.max(o + Vector3.ONE * r)
	if s.kind == BOX and s.mot == M_NONE:
		# tighter for plain boxes (most of the course)
		var xf2: Transform3D = s.base * s.loc
		var e := Vector3(
			absf(xf2.basis.x.x) * s.h.x + absf(xf2.basis.y.x) * s.h.y + absf(xf2.basis.z.x) * s.h.z,
			absf(xf2.basis.x.y) * s.h.x + absf(xf2.basis.y.y) * s.h.y + absf(xf2.basis.z.y) * s.h.z,
			absf(xf2.basis.x.z) * s.h.x + absf(xf2.basis.y.z) * s.h.y + absf(xf2.basis.z.z) * s.h.z)
		lo = xf2.origin - e
		hi = xf2.origin + e
	if s.mot == M_TILT:
		lo -= Vector3.ONE * 1.5
		hi += Vector3.ONE * 1.5
	s.lo = lo
	s.hi = hi
	s.xf = s.pose_at(0.0)
	s.prev = s.xf
	s.inv = s.xf.affine_inverse()


# ---------------------------------------------------------------- the cake

func _tiers() -> void:
	var c1 := Color("ffe0a3")
	# tier 1 body and terrace, tier 2, the core, all solid cylinders
	var t1 = add(CYL, Transform3D(Basis.IDENTITY, Vector3(0, (G + TER1_Y) * 0.5 - 0.5, 0)), Vector3(TER1_R, (TER1_Y - G) * 0.5 + 0.5, 0), c1)
	t1.area = "ter1"
	var t2 = add(CYL, Transform3D(Basis.IDENTITY, Vector3(0, (TER1_Y + TER2_Y) * 0.5 - 0.5, 0)), Vector3(TER2_R, (TER2_Y - TER1_Y) * 0.5 + 0.5, 0), Color("c8f0e0"))
	t2.area = "ter2"
	var core = add(CYL, Transform3D(Basis.IDENTITY, Vector3(0, (TER2_Y + SUMMIT_Y) * 0.5 - 1.2, 0)), Vector3(CORE_R, (SUMMIT_Y - TER2_Y) * 0.5 - 0.6, 0), Color("ffd6e8"))
	core.area = "ter2"
	var cap = add(CYL, Transform3D(Basis.IDENTITY, Vector3(0, SUMMIT_Y - 0.7, 0)), Vector3(SUMMIT_R, 0.7, 0), Color("fff1c2"))
	cap.area = "summit"
	# the dock (north) and its gate posts
	var dk = add(BOX, Transform3D(Basis.IDENTITY, Vector3(0, DOCK_Y - 0.25, -118.0)), Vector3(3.2, 0.25, 18.5), Color("c79a64"))
	dk.area = "dock"
	for sx in [-1.0, 1.0]:
		add(CYL, Transform3D(Basis.IDENTITY, Vector3(5.2 * sx, G + 3.5, GATE_Z)), Vector3(0.55, 3.5, 0), Color("ff6b6b"))
	# decks with a pillar down to whatever is below
	for i in decks.size():
		var d: Vector3 = decks[i]
		var col: Color = STAGES[mini(i, 9)]["col"]
		var s = add(CYL, Transform3D(Basis.IDENTITY, d - Vector3(0, 0.6, 0)), Vector3(DECK_R, 0.6, 0), Color("fff6e0"))
		s.area = "deck:%d" % i
		s.alt = col
		var below := _below(d)
		add(CYL, Transform3D(Basis.IDENTITY, Vector3(d.x, (d.y - 1.2 + below) * 0.5, d.z)), Vector3(1.4, (d.y - 1.2 - below) * 0.5, 0), col.lightened(0.25))
	# ramps: ground -> deck 0, terrace 1 -> deck 4, terrace 2 -> deck 7
	_ramp_up(0, G, LAND_R - 2.0, "ground")
	_ramp_up(4, TER1_Y, TER1_R - 2.5, "ter1")
	_ramp_up(7, TER2_Y, TER2_R - 2.5, "ter2")


func _below(d: Vector3) -> float:
	var r := Vector2(d.x, d.z).length()
	if r < TER2_R and d.y > TER2_Y:
		return TER2_Y
	if r < TER1_R and d.y > TER1_Y:
		return TER1_Y
	return G


## A ramp from the floor below up to deck k, pointing between where the stage
## arrives and where the next one leaves.
func _ramp_up(k: int, floor_y: float, inside_r: float, area: String) -> void:
	var d: Vector3 = decks[k]
	var dir := Vector3.ZERO
	if k == 0:
		dir = Vector3(-d.x, 0, -84.0 - d.z).normalized()     # toward the plaza by the gate
	else:
		var a: Vector3 = decks[k - 1] - d
		var b: Vector3 = decks[k + 1] - d
		a.y = 0.0
		b.y = 0.0
		dir = (a.normalized() + b.normalized()).normalized()
	var top := d + dir * (DECK_R - 0.6)
	top.y = d.y
	# far enough along to be on that floor
	var len := 8.0
	while len < 60.0:
		var e := top + dir * len
		var r := Vector2(e.x, e.z).length()
		if (area == "ground" and r < LAND_R - 4.0 and r > TER1_R + 4.0) or (area != "ground" and r < inside_r):
			if (d.y - floor_y) / len < 0.42:
				break
		len += 1.0
	var bot := top + dir * len
	bot.y = floor_y
	var mid := (top + bot) * 0.5
	var fwd := (top - bot).normalized()
	var right := Vector3.UP.cross(fwd).normalized()
	var up := fwd.cross(right).normalized()
	var bs := Basis(right, up, fwd)
	var s = add(BOX, Transform3D(bs, mid - up * 0.4), Vector3(2.6, 0.4, top.distance_to(bot) * 0.5 + 0.4), Color("fff6e0"))
	s.area = area
	s.alt = Color("ffbe0b")
	homes.append([area, bot - fwd * 1.5 + Vector3(0, 0.1, 0), k])


func _stage_frame(k: int) -> void:
	var a: Vector3 = decks[k]
	var b: Vector3 = decks[k + 1]
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var fwd := d.normalized()
	var right := Vector3.UP.cross(fwd)
	_F = Transform3D(Basis(right, Vector3.UP, fwd), a + fwd * DECK_R)
	_cur = k
	stage_frames.append(_F)
	stage_len.append(d.length() - DECK_R * 2.0)


func _stage(k: int) -> void:
	_stage_frame(k)
	var L: float = stage_len[k]
	var dy: float = decks[k + 1].y - decks[k].y
	var c: Color = STAGES[k]["col"]
	var a: Color = STAGES[k]["alt"]
	match k:
		0: _s_twirlies(L, dy, c, a)
		1: _s_bonk(L, dy, c, a)
		2: _s_boingo(L, dy, c, a)
		3: _s_wobbles(L, dy, c, a)
		4: _s_logs(L, dy, c, a)
		5: _s_blow(L, dy, c, a)
		6: _s_goo(L, dy, c, a)
		7: _s_gap(L, dy, c, a)
		8: _s_tread(L, dy, c, a)
	# the net under it, sloping back to a springy strip by the start deck
	_net(k, L, dy)
	# arch over the start with the stage's name
	signs.append([str(STAGES[k]["name"]), _L(Vector3(0, 6.2, 0.5)), _F.basis.get_euler().y, c])
	_arch(Vector3(0, 0, 0.5), 7.2, c)
	var mid := _L(Vector3(0, dy * 0.5, L * 0.5))
	stage_c.append([mid, L * 0.5 + 14.0])


func _arch(p: Vector3, hw: float, col: Color) -> void:
	for sx in [-1.0, 1.0]:
		_deco(Toon_cyl(0.3, 0.3, 6.0), Transform3D(_F.basis, _L(p + Vector3(sx * hw, 3.0, 0))), col)
	_deco(Toon_box(Vector3(hw * 2.0 + 0.8, 1.6, 0.35)), Transform3D(_F.basis, _L(p + Vector3(0, 6.2, 0))), col)


static func Toon_box(s: Vector3) -> Mesh:
	var m := BoxMesh.new()
	m.size = s
	return m


static func Toon_cyl(top: float, bot: float, h: float, seg := 12) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bot
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


## How far out to the sides stage k's own bits reach between z0 and z1 (above
## ymin, stage-local): the net's springy strips go outside that.
func _foot_x(k: int, z0: float, z1: float, ymin: float) -> float:
	var inv := _F.affine_inverse()
	var out := 0.0
	for s in shapes:
		if s.stage != k:
			continue
		var xf: Transform3D = inv * (s.base * s.loc)
		var e: float = s.h.length() + s.loc.origin.length() if s.mot != M_NONE else 0.0
		var pts: Array = []
		if e > 0.0 or s.kind != BOX:
			var r: float = e if e > 0.0 else s.h.length()
			for cx in [-1.0, 1.0]:
				for cz in [-1.0, 1.0]:
					for cy in [-1.0, 1.0]:
						pts.append(xf.origin + Vector3(cx * r, cy * r, cz * r))
		else:
			for cx in [-1.0, 1.0]:
				for cy in [-1.0, 1.0]:
					for cz in [-1.0, 1.0]:
						pts.append(xf * Vector3(cx * s.h.x, cy * s.h.y, cz * s.h.z))
		var zlo := 1e9
		var zhi := -1e9
		var ytop := -1e9
		var xm := 0.0
		for q in pts:
			zlo = minf(zlo, q.z)
			zhi = maxf(zhi, q.z)
			ytop = maxf(ytop, q.y)
			xm = maxf(xm, absf(q.x))
		if zhi < z0 or zlo > z1 or ytop < ymin:
			continue
		out = maxf(out, xm)
	return out


func _net(k: int, L: float, dy: float) -> void:
	# wide enough that the strips at its low end sit clear of the stage above
	var reach := _foot_x(k, -0.5, 4.5, -3.5)
	var w := maxf(18.0 if k < 5 else 15.0, 2.0 * (reach + 4.3))
	var y0 := -4.2
	var y1 := -3.2
	var n = slope(0, 3.0, L + 0.5, w, y0, y1, Color("fff6e0"), S_NET, 0.3)
	n.area = "net:%d" % k
	n.alt = STAGES[k]["col"]
	n.look = "net"
	# springy strips at the low end, out to the sides clear of the stage's
	# own floor: up, over the deck's rim and back onto the deck
	var strips: Array = []
	for sx in [-1.0, 1.0]:
		var sxl: float = sx * (w * 0.5 - 1.5)
		var wp: Vector3 = _L(Vector3(sxl, y0, 1.8))
		var wr := Vector2(wp.x, wp.z).length()
		if (wr < TER1_R + 2.5 and wp.y < TER1_Y + 0.5) or (wr < TER2_R + 2.5 and wp.y < TER2_Y + 0.5):
			continue                # that side is buried in a terrace: land there and walk
		var st = box(Vector3(sxl, y0 + 0.02 - 0.25, 1.8), Vector3(2.8, 0.5, 3.6), Color("ffd23f"), S_PAD)
		st.area = "net:%d" % k
		var a: Vector3 = _L(Vector3(sxl, y0 + 0.3, 1.8))
		var b: Vector3 = decks[k] + _F.basis.x * sx * 1.5
		var T := 1.7
		st.aim = b + Vector3(0, 0.3, 0)
		st.aim_t = T
		st.vec = lob(a, st.aim, T)
		st.look = "strip"
		strips.append(_L(Vector3(sxl, y0, 1.8)))
	# the net's floor between the strips
	var mid_floor = plat(0, -0.6, 3.6, w - 5.6, y0 - 0.2, Color("fff6e0"), S_NET, 0.3)
	mid_floor.area = "net:%d" % k
	mid_floor.alt = STAGES[k]["col"]
	mid_floor.look = "net"
	nets.append({"k": k, "strip": strips[0], "strips": strips, "deck": k})
	# lips so you don't simply roll off the sides
	for sx in [-1.0, 1.0]:
		slope(sx * (w * 0.5 + 0.15), 3.0, L + 0.5, 0.3, y0 + 0.5, y1 + 0.5, STAGES[k]["col"], S_NORM, 0.8)


# ---------------------------------------------------------------- 1 THE TWIRLIES

func _s_twirlies(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 4, 12, 0, a)
	way(Vector3(0, 0, 1))
	var zs := [L * 0.24, L * 0.535, L * 0.83]
	var ys := [0.8, 2.0, 3.2]
	var prev_z := 4.0
	var prev_y := 0.0
	for i in 3:
		var z: float = zs[i]
		var y: float = ys[i]
		slope(0, prev_z, z - 6.2, 4.6, prev_y, y, a)
		var d = post(0, z, 6.6, y, c, 1.0)
		d.alt = a
		hub(Vector3(0, y, z), 0.8, 1.5, Color("fff6e0"))
		way(Vector3(0, y, z - 6.6))
		spinner(Vector3(0, y, z), 6.2, 0.55, [1.0, -1.25, 1.5][i], i * 1.3, Color("ff3b5c"))
		if i == 1:
			# a high bar a quarter turn behind the low one: jump one, then stay down
			spinner(Vector3(0, y, z), 6.2, 2.3, -1.25, i * 1.3 + PI * 0.5, Color("ff3b5c"))
		if i == 2:
			spinner(Vector3(0, y, z), 6.2, 0.55, 1.5, i * 1.3 + PI * 0.5, Color("ff3b5c"))
		way(Vector3(2.4, y, z))
		way(Vector3(0, y, z + 6.4))
		prev_z = z + 6.2
		prev_y = y
	slope(0, prev_z, L - 1.0, 4.6, prev_y, dy, a)
	plat(0, L - 1.0, L + 5.0, 12, dy, a)
	way(Vector3(0, dy, L + 1.0))
	# the stepping posts round the outside: slower, no bars
	for i in 11:
		var z := 6.0 + i * (L - 9.0) / 10.0
		post(9.6, z, 1.25, lerpf(0.4, dy - 0.2, i / 10.0), c.lightened(0.2), 1.0)
	plat(6.6, 4.0, 7.5, 3.0, 0.0, a)


# ---------------------------------------------------------------- 2 BONK ALLEY

func _s_bonk(L: float, dy: float, c: Color, a: Color) -> void:
	var spans := [[-5.0, L * 0.31, 0.0, dy * 0.33], [L * 0.31 + 2.4, L * 0.65, dy * 0.4, dy * 0.7], [L * 0.65 + 2.4, L, dy * 0.77, dy]]
	way(Vector3(0, 0, 1))
	for i in 3:
		var sp: Array = spans[i]
		slope(0, sp[0], sp[1], 13, sp[2], sp[3], a if i % 2 == 0 else c.lightened(0.45))
		# two hammers per span, opposite phase
		for j in 2:
			var z: float = lerpf(sp[0] if i > 0 else 2.0, sp[1], 0.3 + 0.4 * j)
			var fy: float = lerpf(sp[2], sp[3], (z - float(sp[0])) / (float(sp[1]) - float(sp[0])))
			hammer(Vector3(0, fy + 9.2, z), 7.7, 1.05, 2.0, PI * (j + i * 0.5), Color("ff3b5c"))
			for sx in [-1.0, 1.0]:
				_deco(Toon_cyl(0.32, 0.4, 9.6), Transform3D(_F.basis, _L(Vector3(sx * 7.4, fy + 4.6, z))), c)
				add(CYL, Transform3D(_F.basis, _L(Vector3(sx * 7.4, fy + 1.5, z))), Vector3(0.4, 1.5, 0), c)
			_deco(Toon_box(Vector3(15.4, 0.5, 0.5)), Transform3D(_F.basis, _L(Vector3(0, fy + 9.4, z))), c)
			way(Vector3(0, fy, z - 3.2), "wait")
			way(Vector3(0, fy, z + 1.6))
		if i < 2:
			way(Vector3(0, sp[3], float(sp[1]) - 0.8), "jump")
	plat(0, L, L + 5, 13, dy, a)
	way(Vector3(0, dy, L + 1.0))
	# the gutter on the left: lower, no hammers, but the punchers shove you out
	slope(-9.6, 1.0, L * 0.5, 2.4, -0.6, dy * 0.5 - 0.6, c.lightened(0.3))
	slope(-9.6, L * 0.5, L + 2.0, 2.4, dy * 0.5 - 0.6, dy, c.lightened(0.3))
	for i in 3:
		var z := L * (0.22 + 0.28 * i)
		var fy := lerpf(-0.6, dy, z / L)
		puncher(Vector3(-7.4, fy + 0.8, z), Vector3(-1, 0, 0), 2.7, 0.42, i * 0.33, Color("ff6b6b"))


# ---------------------------------------------------------------- 3 BOINGO FIELD

func _s_boingo(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 5, 14, 0, a)
	way(Vector3(0, 0, 1))
	var ca := Vector3(0, dy * 0.5, L * 0.36)
	var cb := Vector3(0, dy * 0.75, L * 0.65)
	pad(Vector3(0, 0, 3.0), ca + Vector3(0, 0.05, -1.0), 1.15)
	way(Vector3(0, 0, 3.0), "pad")
	post(ca.x, ca.z, 5.0, ca.y, c, 1.0).alt = a
	way(ca + Vector3(0, 0, -1.0))
	pad(ca + Vector3(0, 0, 2.6), cb + Vector3(0, 0.05, -1.0), 1.1)
	way(ca + Vector3(0, 0, 2.6), "pad")
	post(cb.x, cb.z, 5.0, cb.y, c, 1.0).alt = a
	way(cb + Vector3(0, 0, -1.0))
	for q in [ca, cb]:
		for sx in [-1.0, 1.0]:
			var bp = post(sx * 3.1, q.z - 0.8, 0.75, q.y + 1.5, Color("ffd23f"), 1.5)
			bp.bonk = 9.0
	plat(0, L - 5.5, L + 5, 14, dy, a)
	pad(cb + Vector3(0, 0, 2.6), Vector3(0, dy + 0.05, L - 2.0), 1.1)
	way(cb + Vector3(0, 0, 2.6), "pad")
	way(Vector3(0, dy, L - 1.5))
	way(Vector3(0, dy, L + 1.0))
	# left: a chain of trampolines
	for i in 7:
		var z := 7.0 + i * (L - 13.5) / 6.0
		tramp(Vector3(-8.2, lerpf(0.0, dy - 0.4, i / 6.0), z), 1.9, 12.2)
	# right: little cushions to hop along
	for i in 12:
		var z := 6.0 + i * (L - 9.0) / 11.0
		post(8.6, z, 1.6, lerpf(0.3, dy - 0.1, i / 11.0), c.lightened(0.25), 0.9)


# ---------------------------------------------------------------- 4 THE WOBBLES

func _s_wobbles(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 3.5, 12, 0, a)
	way(Vector3(0, 0, 1))
	# seesaw along the run
	var s1 = box(Vector3(0, -0.05, 10.5), Vector3(6.4, 0.7, 13.6), c)
	s1.alt = a
	_tilt(s1)
	way(Vector3(0, 0.3, 4.6))
	way(Vector3(0, 0.3, 16.8))
	plat(0, 17.4, 21.4, 9, 0.9, a)
	slope(0, 16.6, 17.4, 9, 0.3, 0.9, a)
	way(Vector3(0, 0.9, 19.5))
	# seesaw across
	var s2 = box(Vector3(0, 1.05, 27.0), Vector3(10.0, 0.7, 10.6), c)
	s2.alt = a
	_tilt(s2)
	way(Vector3(0, 1.4, 22.5))
	way(Vector3(0, 1.4, 31.5))
	plat(0, 32.3, 36.4, 10, 2.0, a)
	slope(0, 31.6, 32.3, 10, 1.4, 2.0, a)
	way(Vector3(0, 2.0, 35.6), "wait")
	# the blinking tiles
	var rows := 4
	var z0 := 38.4
	var dz := (L - 6.0 - z0) / (rows - 1)
	for r in rows:
		for k in 3:
			var x := (k - 1) * 4.4
			var ty := lerpf(2.4, dy - 0.4, r / float(rows - 1))
			var t = plat(x, z0 + r * dz - 1.9, z0 + r * dz + 1.9, 3.9, ty, Color("fff6e0"), S_NORM, 0.5)
			t.alt = c
			# each row lags the one before it: a wave rolling up the stage,
			# 1.6 s to step across while both are out, 1.2 s gone
			t.w = 0.25
			t.duty = 0.7
			t.ph = fposmod(-0.3 * r + 0.33 * k, 1.0)
			mover(t, M_BLINK)
			t.look = "tile"
	for r in rows:
		var ty2 := lerpf(2.4, dy - 0.4, r / float(rows - 1))
		way(Vector3(0, ty2, z0 + r * dz), "wait")
	plat(0, L - 4.0, L + 5, 12, dy, a)
	way(Vector3(0, dy, L - 2.0))
	way(Vector3(0, dy, L + 1.0))
	# the skinny beam on the right
	slope(8.4, 2.0, L * 0.5, 1.1, 0.0, dy * 0.5, c.lightened(0.2))
	slope(8.4, L * 0.5, L - 3.5, 1.1, dy * 0.5, dy, c.lightened(0.2))
	plat(6.8, 1.0, 3.5, 3.6, 0.0, a)


func _tilt(s) -> void:
	var hub_p: Vector3 = s.base.origin
	s.loc = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	s.base = Transform3D(s.base.basis, hub_p)
	mover(s, M_TILT)
	tilts.append(s)
	s.look = "tilt"
	_deco(Toon_cyl(0.5, 0.9, 3.0), Transform3D(_F.basis, hub_p - Vector3(0, 1.9, 0)), Color("fff6e0"))


# ---------------------------------------------------------------- 5 LOG JAM

func _s_logs(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 2.5, 14, 0, a)
	way(Vector3(0, 0, 1))
	# logs lying along the run, rolling you sideways
	for i in 3:
		var x := (i - 1) * 4.6
		var s = add(CAP, Transform3D(_F.basis * Basis(Vector3.RIGHT, PI * 0.5), _L(Vector3(x, -0.9, 9.0))), Vector3(1.3, 5.6, 0), c)
		s.axis = Vector3.UP
		s.w = 2.0 * (1.0 if i % 2 == 0 else -1.0)
		s.look = "log"
		mover(s, M_SPIN)
	way(Vector3(0, 0.4, 3.4), "jump")
	way(Vector3(0, 0.4, 14.6))
	plat(0, 15.8, 20.0, 14, 0.4, a)
	way(Vector3(0, 0.4, 18.5))
	# the ramp the balls roll down
	var z1 := L * 0.76
	var ytop := dy - 1.6
	slope(0, 20.0, z1, 14, 0.4, ytop, a)
	for lane in 3:
		var x := (lane - 1) * 4.6
		for j in 2:
			var s = add(BALL, Transform3D(Basis.IDENTITY, _L(Vector3(x, ytop + 1.25, z1 - 0.6))), Vector3(1.25, 0, 0), Color("ff3b5c"))
			var start: Vector3 = _L(Vector3(x, ytop + 1.25, z1 - 0.6))
			var end: Vector3 = _L(Vector3(x, 0.4 + 1.25, 20.4))
			s.base = Transform3D(Basis.IDENTITY, start)
			s.dir = (end - start).normalized()
			s.amp = start.distance_to(end)
			s.axis = s.dir.cross(Vector3.UP).normalized()
			s.w = 1.0 / 3.4
			s.ph = fposmod(j * 0.5 + lane * 0.29, 1.0)
			s.bonk = 12.0
			s.look = "ball"
			mover(s, M_ROLL)
	way(Vector3(-2.3, 0.4, 21.0), "wait")
	way(Vector3(-2.3, ytop, z1 - 1.0))
	plat(0, z1, z1 + 3.6, 14, ytop, a)
	way(Vector3(0, ytop, z1 + 2.4))
	# logs across, rolling you back
	for i in 2:
		var z := z1 + 5.2 + i * 3.0
		var s2 = add(CAP, Transform3D(_F.basis * Basis(Vector3.FORWARD, PI * 0.5), _L(Vector3(0, ytop - 1.0, z))), Vector3(1.2, 6.4, 0), c)
		s2.axis = Vector3.UP
		s2.w = 2.4
		s2.look = "log"
		mover(s2, M_SPIN)
	way(Vector3(0, ytop + 0.2, z1 + 8.4))
	slope(0, z1 + 9.9, L - 1.0, 14, ytop, dy, a)
	plat(0, L - 1.0, L + 5, 14, dy, a)
	way(Vector3(0, dy, L + 1.0))
	# the right-hand ledge: posts over the logs, a quiet shelf, a puncher
	for i in 4:
		post(9.4, 4.0 + i * 3.6, 1.2, 0.4, c.lightened(0.25), 1.0)
	slope(9.4, 18.0, L - 1.0, 2.2, 0.4, dy, c.lightened(0.25))
	puncher(Vector3(11.3, lerpf(0.4, dy, 0.55) + 0.8, L * 0.55), Vector3(-1, 0, 0), 2.6, 0.4, 0.2, Color("ff6b6b"))


# ---------------------------------------------------------------- 6 BLOW HARD

func _s_blow(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 3.0, 12, 0, a)
	way(Vector3(0, 0, 1))
	var zb := L * 0.42
	slope(0, 3.0, zb, 5.0, 0.0, 1.0, a)
	way(Vector3(0, 0.1, 4.0))
	# side fans: pulse one way then the other; shields on the windward edge
	for i in 2:
		var z0 := 3.0 + (zb - 3.0) * i * 0.5
		var z1 := z0 + (zb - 3.0) * 0.5
		var sx := -1.0 if i == 0 else 1.0
		var zn := {"xf": Transform3D(_F.basis, _L(Vector3(0, 1.5, (z0 + z1) * 0.5))), "h": Vector3(5.0, 2.5, (z1 - z0) * 0.5),
			"acc": _F.basis.x * (-sx * 30.0), "up": -1.0, "w": 0.32, "ph": i * 0.5, "duty": 0.45, "stage": _cur, "fan": _L(Vector3(sx * 7.5, 1.5, (z0 + z1) * 0.5))}
		zn["inv"] = (zn["xf"] as Transform3D).affine_inverse()
		zones.append(zn)
		_deco(Toon_cyl(1.8, 1.8, 0.6, 18), Transform3D(_F.basis * Basis(Vector3.FORWARD, PI * 0.5), _L(Vector3(sx * 7.6, 1.6, (z0 + z1) * 0.5))), Color("4ea8de"))
		_deco(Toon_box(Vector3(0.5, 3.6, 0.5)), Transform3D(_F.basis, _L(Vector3(sx * 7.6, -0.6, (z0 + z1) * 0.5))), c)
		var sh := lerpf(z0, z1, 0.5)
		var fy := lerpf(0.0, 1.0, sh / zb)
		box(Vector3(sx * 2.0, fy + 0.7, sh), Vector3(0.5, 1.4, 2.4), c)
		way(Vector3(-sx * 0.9, fy, sh - 2.4), "wait")
		way(Vector3(-sx * 0.9, fy, sh + 0.8))
	plat(0, zb, zb + 5.0, 12, 1.0, a)
	way(Vector3(0, 1.0, zb + 3.8))
	# the gap with updrafts
	var g0 := zb + 5.0
	var g1 := L - 7.0
	# two rows of three: float up on one, drift over onto the next, then off
	for j in 2:
		var cz := lerpf(g0 + 2.4, g1 - 3.2, float(j))
		var top := dy + 0.6 + j * 1.0
		for i in 3:
			var cx := (i - 1) * 4.0
			var zn2 := {"xf": Transform3D(_F.basis, _L(Vector3(cx, (-4.0 + top) * 0.5, cz))), "h": Vector3(1.9, (top + 4.0) * 0.5, 1.9),
				"acc": Vector3.ZERO, "up": _L(Vector3(0, top, 0)).y, "w": 0.0, "ph": 0.0, "duty": 1.0, "stage": _cur, "fan": _L(Vector3(cx, -3.9, cz)), "draft": true}
			zn2["inv"] = (zn2["xf"] as Transform3D).affine_inverse()
			zones.append(zn2)
			_deco(Toon_cyl(2.0, 2.0, 0.4, 16), Transform3D(_F.basis, _L(Vector3(cx, -3.95, cz))), Color("4ea8de"))
	way(Vector3(0, 1.0, g0 - 0.3), "draft")
	way(Vector3(0, dy + 0.6, g0 + 2.4), "drift")
	way(Vector3(0, dy + 1.6, g1 - 3.2), "drift")
	plat(0, g1, L + 5, 12, dy, a)
	way(Vector3(0, dy, g1 + 1.5))
	way(Vector3(0, dy, L + 1.0))
	# left: two sliding stepping blocks across the gap
	for i in 2:
		var s = box(Vector3(-8.0, lerpf(1.0, dy, 0.35 + 0.3 * i) - 0.3, lerpf(g0, g1, 0.25 + 0.5 * i)), Vector3(3.2, 0.6, 3.2), c)
		s.dir = Vector3(0, 0, 1)
		s.amp = 2.2
		s.w = 0.9
		s.ph = i * PI
		mover(s, M_SLIDE)
	plat(-7.0, zb, zb + 5.0, 4.0, 1.0, a)


# ---------------------------------------------------------------- 7 GOO & GLOSS

func _s_goo(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 3.0, 12, 0, a)
	way(Vector3(0, 0, 1))
	var z1 := L * 0.27
	plat(0, 3.0, z1, 12, 0, Color("f15bb5"), S_GOO)
	for i in 6:
		var x := -2.6 if i % 2 == 0 else 2.6
		post(x, 4.6 + i * (z1 - 6.0) / 5.0, 1.05, 0.35, Color("fff6e0"), 0.8)
	way(Vector3(0, 0, z1 - 1.0))
	var z2 := L * 0.62
	slope(0, z1, z2, 12, 0, 2.0, Color("bde8ff"), S_ICE)
	for i in 4:
		var bp = post(-3.0 + (i % 2) * 6.0, lerpf(z1, z2, 0.2 + 0.2 * i), 0.85, lerpf(0.0, 2.0, 0.2 + 0.2 * i) + 1.4, Color("ffd23f"), 2.0)
		bp.bonk = 8.0
	var zm := lerpf(z1, z2, 0.55)
	hub(Vector3(0, lerpf(0.0, 2.0, 0.55), zm), 0.6, 1.4, Color("fff6e0"))
	spinner(Vector3(0, lerpf(0.0, 2.0, 0.55), zm), 5.8, 0.5, 1.3, 0.0, Color("ff3b5c"))
	way(Vector3(0, 0.6, zm - 6.2), "wait")
	way(Vector3(0, 2.0, z2 - 0.8))
	plat(0, z2, z2 + 3.4, 12, 2.0, a)
	# goo stairs
	var z3 := L - 1.0
	var steps := 4
	for i in steps:
		var y := 2.0 + (dy - 2.0) * (i + 1) / float(steps)
		var za := z2 + 3.4 + i * (z3 - z2 - 3.4) / steps
		var zb2 := za + (z3 - z2 - 3.4) / steps
		plat(-1.0, za, zb2, 10, y, Color("f15bb5"), S_GOO)
		way(Vector3(-1.0, y - (dy - 2.0) / steps, za - 0.6), "jump")
		way(Vector3(-1.0, y, za + 1.4))
	plat(0, z3, L + 5, 12, dy, a)
	way(Vector3(0, dy, L + 1.0))
	# the slippery side ramp
	slope(5.4, z2 + 3.4, z3, 2.0, 2.0, dy, Color("bde8ff"), S_ICE)


# ---------------------------------------------------------------- 8 MIND THE GAP

func _s_gap(L: float, dy: float, c: Color, a: Color) -> void:
	var y1 := dy * 0.33
	var y2 := dy * 0.66
	var q := L / 4.0
	plat(0, -5, q, 12, 0, a)
	way(Vector3(0, 0, 1))
	slope(0, q, q + 3.0, 12, 0, y1, a)
	plat(0, q + 3.0, 2.0 * q + 2.0, 12, y1, a)
	slope(0, 2.0 * q + 2.0, 2.0 * q + 5.0, 12, y1, y2, a)
	plat(0, 2.0 * q + 5.0, 3.0 * q + 3.0, 12, y2, a)
	slope(0, 3.0 * q + 3.0, L - 1.0, 12, y2, dy, a)
	plat(0, L - 1.0, L + 5, 12, dy, a)
	# sliding walls with two doorways
	var walls := [[q * 0.6, 0.0], [q + 3.0 + q * 0.55, y1], [2.0 * q + 5.0 + q * 0.8, y2]]
	for i in walls.size():
		var z: float = walls[i][0]
		var y: float = walls[i][1]
		for seg in [[-10.2, 6.6], [0.0, 5.0], [10.2, 6.6]]:
			var s = box(Vector3(seg[0], y + 1.4, z), Vector3(seg[1], 2.8, 0.7), c)
			s.dir = Vector3(1, 0, 0)
			s.amp = 3.0
			s.w = 0.85
			s.ph = i * 1.9
			s.alt = a
			mover(s, M_SLIDE)
		way(Vector3(0, y, z - 2.4), "wait")
		way(Vector3(0, y, z + 1.6))
		if i == 0:
			way(Vector3(0, y1, q + 3.6))
		if i == 1:
			way(Vector3(0, y2, 2.0 * q + 5.6))
	# the revolving door on the middle floor
	var zr := q + 3.0 + q * 0.55 + (q - 1.0) * 0.5 + 0.5
	zr = minf(zr, 2.0 * q + 1.0)
	way(Vector3(0, y2, 3.0 * q + 3.0))
	way(Vector3(0, dy, L + 1.0))
	# the outside ledge with punchers
	slope(8.0, 1.0, L * 0.5, 1.3, 0.0, dy * 0.5, c.lightened(0.25))
	slope(8.0, L * 0.5, L + 1.0, 1.3, dy * 0.5, dy, c.lightened(0.25))
	for i in 2:
		var z2 := L * (0.3 + 0.4 * i)
		puncher(Vector3(6.2, dy * z2 / L + 0.8, z2), Vector3(1, 0, 0), 2.4, 0.45, i * 0.5, Color("ff6b6b"))
	var _zr = zr


# ---------------------------------------------------------------- 9 TREADMILL TANTRUM

func _s_tread(L: float, dy: float, c: Color, a: Color) -> void:
	plat(0, -5, 2.0, 13, 0, a)
	way(Vector3(0, 0, 1))
	var secs := [[2.0, L * 0.33, 0.0, dy * 0.25], [L * 0.33 + 2.2, L * 0.66, dy * 0.35, dy * 0.6], [L * 0.66 + 2.2, L - 1.0, dy * 0.7, dy]]
	var speeds := [[-3.5, 3.0, -5.5], [3.0, -4.5, 0.0], [-3.2, -3.2, -3.2]]
	for i in 3:
		var sc: Array = secs[i]
		for lane in 3:
			var x := (lane - 1) * 4.3
			var s = slope(x, sc[0], sc[1], 3.9, sc[2], sc[3], Color("4a4e69"), S_BELT, 0.6)
			var sp: float = speeds[i][lane]
			s.vec = Vector3(0, 0, sp) if not (i == 1 and lane == 2) else Vector3(4.0, 0, 0)
			s.look = "belt"
			s.alt = c
		for lane in 2:
			box(Vector3((lane - 0.5) * 4.3, lerpf(sc[2], sc[3], 0.5) + 0.2, (float(sc[0]) + float(sc[1])) * 0.5), Vector3(0.4, 0.5, float(sc[1]) - float(sc[0])), c)
		if i < 2:
			var lane_x: float = [1, 0][i] * 4.3 - (0.0 if i == 1 else 0.0)
			way(Vector3(lane_x, sc[2], float(sc[0]) + 1.5))
			way(Vector3(lane_x, sc[3], float(sc[1]) - 0.7), "jump")
	way(Vector3(0, secs[2][2], float(secs[2][0]) + 1.2), "wait")
	for i in 2:
		var z := lerpf(float(secs[2][0]), float(secs[2][1]), 0.3 + 0.4 * i)
		var fy := lerpf(float(secs[2][2]), float(secs[2][3]), 0.3 + 0.4 * i)
		puncher(Vector3(-8.0, fy + 0.8, z), Vector3(1, 0, 0), 4.0, 0.36, i * 0.45, Color("ff6b6b"))
		_deco(Toon_box(Vector3(1.0, 2.4, 2.0)), Transform3D(_F.basis, _L(Vector3(-8.9, fy + 0.6, z))), c)
	plat(0, L - 1.0, L + 5, 13, dy, a)
	way(Vector3(0, dy, L - 0.5))
	way(Vector3(0, dy, L + 1.0))


# ---------------------------------------------------------------- 10 LAST GASP (the spiral)

func _spiral() -> void:
	_cur = 9
	_F = Transform3D.IDENTITY
	var a0 := 256.0
	var n := 11
	var span := 264.0
	var y0: float = decks[9].y
	var y1 := SUMMIT_Y - 1.6
	var c: Color = STAGES[9]["col"]
	var al: Color = STAGES[9]["alt"]
	var pts: Array = []
	for i in n + 1:
		pts.append(polar(a0 + span * i / n, SPIRAL_R, lerpf(y0, y1, float(i) / n)))
	way(decks[9] + Vector3(0, 0, 0))
	# the bridge from deck 9 onto the spiral's first piece
	var bfrom: Vector3 = decks[9] + (pts[0] - decks[9]).normalized() * (DECK_R - 1.0)
	bfrom.y = y0
	var bto: Vector3 = pts[0]
	var bf := (bto - bfrom).normalized()
	var br := Vector3.UP.cross(bf).normalized()
	add(BOX, Transform3D(Basis(br, Vector3.UP, bf), (bfrom + bto) * 0.5 - Vector3(0, 0.4, 0)), Vector3(SPIRAL_W * 0.5, 0.4, bfrom.distance_to(bto) * 0.5 + 0.5), al)
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var fwd := (p1 - p0).normalized()
		var right := Vector3.UP.cross(Vector3(fwd.x, 0, fwd.z)).normalized()
		var up := fwd.cross(right).normalized()
		var bs := Basis(right, up, fwd)
		var mid := (p0 + p1) * 0.5
		var len := p0.distance_to(p1) + 0.7
		var piece_col := al if i % 2 == 0 else c.lightened(0.5)
		var F := Transform3D(Basis(right, Vector3.UP, Vector3(fwd.x, 0, fwd.z).normalized()), mid)
		_F = F
		match i:
			3:
				# two halves blinking turn about
				for k in 2:
					var t = add(BOX, Transform3D(bs, mid - up * 0.3 + right * ((k - 0.5) * SPIRAL_W * 0.5)), Vector3(SPIRAL_W * 0.25 - 0.05, 0.3, len * 0.5), Color("fff6e0"))
					t.alt = c
					t.w = 0.28
					t.duty = 0.6
					t.ph = k * 0.5
					t.look = "tile"
					mover(t, M_BLINK)
				_wway(p0 + Vector3(0, 0, 0), "wait")
			_:
				var s = add(BOX, Transform3D(bs, mid - up * 0.4), Vector3(SPIRAL_W * 0.5, 0.4, len * 0.5), piece_col, S_BELT if i == 8 else S_NORM)
				if i == 8:
					s.vec = Vector3(0, 0, -3.0)
					s.base = Transform3D(bs, mid - up * 0.4)
					s.look = "belt"
					s.alt = c
		match i:
			1:
				var hp := mid + right * 0.0
				add(CYL, Transform3D(Basis.IDENTITY, hp + Vector3(0, 0.7, 0)), Vector3(0.5, 0.7, 0), Color("fff6e0"))
				var sp = add(BOX, Transform3D(Basis.IDENTITY, hp + Vector3(0, 0.55, 0)), Vector3(3.3, 0.3, 0.3), Color("ff3b5c"))
				sp.axis = Vector3.UP
				sp.w = 1.6
				sp.bonk = 11.0
				mover(sp, M_SPIN)
				_wway(p0, "wait")
			5:
				var hm = add(CAP, Transform3D(Basis(right, Vector3.UP, Vector3(fwd.x, 0, fwd.z).normalized()), mid + Vector3(0, 8.6, 0)), Vector3(0.9, 1.1, 0), Color("ff3b5c"))
				hm.loc = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -7.2, 0))
				hm.axis = Vector3(0, 0, 1)
				hm.amp = 0.9
				hm.w = 2.1
				hm.bonk = 14.0
				hm.look = "hammer"
				mover(hm, M_SWING)
				_wway(p0, "wait")
			7:
				var sl = add(BOX, Transform3D(Basis(right, Vector3.UP, Vector3(fwd.x, 0, fwd.z).normalized()), mid + Vector3(0, 4.6, 0)), Vector3(SPIRAL_W * 0.5 - 0.3, 0.6, 1.6), Color("8338ec"))
				sl.dir = Vector3(0, -1, 0)
				sl.amp = 3.5
				sl.w = 0.4
				sl.bonk = 10.0
				sl.look = "slam"
				mover(sl, M_SLAM)
				_wway(p0, "wait")
			9:
				var pu = add(BOX, Transform3D(Basis(right, Vector3.UP, Vector3(fwd.x, 0, fwd.z).normalized()), mid - right * (SPIRAL_W * 0.5 + 0.4) + Vector3(0, 0.9, 0)), Vector3(0.65, 0.65, 0.65), Color("ff6b6b"))
				pu.dir = Vector3(1, 0, 0)
				pu.amp = 4.4
				pu.w = 0.45
				pu.bonk = 13.0
				pu.look = "glove"
				mover(pu, M_PUNCH)
				_wway(p0, "wait")
			_:
				_wway(p0)
		# the safety net below, sliding back towards deck 9
		var nb := Basis(right, up, fwd)
		var net = add(BOX, Transform3D(nb, mid - Vector3(0, 4.6, 0) - up * 0.15), Vector3(SPIRAL_W * 0.5 + 1.2, 0.15, len * 0.5 + 0.1), Color("fff6e0"), S_NET)
		net.area = "net:9"
		net.alt = c
		net.look = "net"
		for sx in [-1.0, 1.0]:
			if i == 0 and sx > 0.0:
				continue            # (open to the outside at the bottom: the way to the strip)
			add(BOX, Transform3D(nb, mid - Vector3(0, 4.6, 0) + right * sx * (SPIRAL_W * 0.5 + 1.3) + up * 0.3), Vector3(0.15, 0.45, len * 0.5), c)
	_F = Transform3D.IDENTITY
	way(pts[n])
	# up to the summit
	var top: Vector3 = pts[n]
	var inward := Vector3(-top.x, 0, -top.z).normalized()
	var end := top + inward * (SPIRAL_R - SUMMIT_R + 1.5)
	end.y = SUMMIT_Y
	var fwd2 := (end - top).normalized()
	var right2 := Vector3.UP.cross(inward).normalized()
	var up2 := fwd2.cross(right2).normalized()
	add(BOX, Transform3D(Basis(right2, up2, fwd2), (top + end) * 0.5 - up2 * 0.4), Vector3(SPIRAL_W * 0.5, 0.4, top.distance_to(end) * 0.5 + 0.6), al)
	way(end + inward * 2.0)
	# the net's low end: a strip that bounces you back up onto deck 9
	var p0n: Vector3 = pts[0] - Vector3(0, 4.6, 0)
	# (just outside the low end, where nothing hangs over it)
	var t0 := polar(a0 + 15.0, SPIRAL_R + 7.0, y0 - 4.6)
	var ra := deg_to_rad(a0 + 4.0)
	var rad_v := Vector3(sin(ra), 0, -cos(ra))
	var tan_v := Vector3(cos(ra), 0, sin(ra))
	var apron = add(BOX, Transform3D(Basis(rad_v, Vector3.UP, tan_v), polar(a0 + 4.0, SPIRAL_R + 5.0, y0 - 4.6) - Vector3(0, 0.2, 0)), Vector3(3.2, 0.15, 6.5), Color("fff6e0"), S_NET)
	apron.area = "net:9"
	apron.alt = c
	apron.look = "net"
	var st = add(BOX, Transform3D(Basis(rad_v, Vector3.UP, tan_v), t0 - Vector3(0, 0.25, 0)), Vector3(1.7, 0.25, 1.7), Color("ffd23f"), S_PAD)
	st.area = "net:9"
	st.look = "strip"
	var b: Vector3 = decks[9] + (decks[9] - t0).normalized() * 1.0
	b.y = decks[9].y
	var T := 1.7
	var a := t0 + Vector3(0, 0.2, 0)
	st.vec = Vector3((b.x - a.x) / T, (b.y + 0.3 - a.y) / T + 0.5 * GRAV * T, (b.z - a.z) / T)
	st.aim = b + Vector3(0, 0.3, 0)
	st.aim_t = T
	nets.append({"k": 9, "strip": t0, "deck": 9})
	var _q = p0n
	stage_c.append([polar(a0 + span * 0.5, SPIRAL_R, (y0 + y1) * 0.5), 40.0])
	signs.append([str(STAGES[9]["name"]), polar(a0 + 4.0, SPIRAL_R + 0.0, y0 + 6.0), deg_to_rad(-(a0 + 4.0)) + PI * 0.5, c])


func _summit() -> void:
	_cur = 10
	_F = Transform3D.IDENTITY
	# the bell arch and the throne
	for sx in [-1.0, 1.0]:
		add(CYL, Transform3D(Basis.IDENTITY, Vector3(sx * 3.6, SUMMIT_Y + 3.5, BELL.z)), Vector3(0.45, 3.5, 0), Color("ffbe0b"))
	var throne = add(BOX, Transform3D(Basis.IDENTITY, Vector3(0, SUMMIT_Y + 0.45, -6.5)), Vector3(1.6, 0.45, 1.2), Color("9b5de5"))
	throne.area = "summit"
	add(BOX, Transform3D(Basis.IDENTITY, Vector3(0, SUMMIT_Y + 2.0, -7.5)), Vector3(1.6, 2.0, 0.3), Color("9b5de5"))
	stage_c.append([Vector3(0, SUMMIT_Y, 0), 22.0])
	racks.append({"p": Vector3(8.0, SUMMIT_Y, 6.0), "kind": "mallet"})
	racks.append({"p": Vector3(-8.0, SUMMIT_Y, 6.0), "kind": "noodle"})


## Weapon racks, the plaza and the way back up, the route's first steps.
func _extras() -> void:
	_cur = -1
	_F = Transform3D.IDENTITY
	# plaza racks by the gate, on each terrace, on the big decks
	var plaza := Vector3(0, G, -84.0)
	racks.append({"p": plaza + Vector3(-7, 0, 4), "kind": "mallet"})
	racks.append({"p": plaza + Vector3(-3.5, 0, 6), "kind": "noodle"})
	racks.append({"p": plaza + Vector3(3.5, 0, 6), "kind": "plunger"})
	racks.append({"p": plaza + Vector3(7, 0, 4), "kind": "glove"})
	racks.append({"p": polar(240.0, 54.0, TER1_Y), "kind": "glove"})
	racks.append({"p": polar(60.0, 55.0, TER1_Y), "kind": "mallet"})
	racks.append({"p": polar(150.0, 54.0, TER1_Y), "kind": "plunger"})
	racks.append({"p": polar(30.0, 26.0, TER2_Y), "kind": "noodle"})
	racks.append({"p": polar(200.0, 26.0, TER2_Y), "kind": "glove"})
	racks.append({"p": decks[4] + Vector3(2.5, 0, 2.5), "kind": "noodle"})
	racks.append({"p": decks[7] + Vector3(-2.5, 0, 2.0), "kind": "plunger"})
	# a few springy toys on the plaza for goofing about
	for i in 3:
		var s = add(CYL, Transform3D(Basis.IDENTITY, Vector3(-18.0 + i * 18.0, G + 0.15, -70.0)), Vector3(2.2, 0.25, 0), Color("2ec4b6"), S_BOUNCE)
		s.vec = Vector3(0, 16.0, 0)
		s.area = "ground"
	# a shortcut launcher on the ground: lands you on deck 2 if you aim it right
	var sp = add(CYL, Transform3D(Basis.IDENTITY, Vector3(0, G + 0.15, 0) + polar(102.0, 94.0, 0.0)), Vector3(1.6, 0.25, 0), Color("ff006e"), S_PAD)
	sp.area = "ground"
	sp.look = "pad"
	var from: Vector3 = sp.base.origin + Vector3(0, 0.25, 0)
	var to: Vector3 = decks[2] + Vector3(0, 0.1, 0) + (Vector3(-decks[2].x, 0, -decks[2].z).normalized() * 0.0)
	var T := 1.9
	sp.vec = Vector3((to.x - from.x) / T, (to.y - from.y) / T + 0.5 * GRAV * T, (to.z - from.z) / T)
	sp.aim = to
	sp.aim_t = T
	signs.append(["SHORTCUT?", sp.base.origin + Vector3(0, 3.2, 0), 0.0, Color("ff006e")])
	# a second one on terrace 1 that lobs you onto deck 6
	var sp2 = add(CYL, Transform3D(Basis.IDENTITY, polar(36.0, 57.5, TER1_Y + 0.15)), Vector3(1.6, 0.25, 0), Color("ff006e"), S_PAD)
	sp2.area = "ter1"
	sp2.look = "pad"
	var f2: Vector3 = sp2.base.origin + Vector3(0, 0.25, 0)
	var t2: Vector3 = decks[6] + Vector3(0, 0.1, 0)
	var T2 := 1.75
	sp2.vec = Vector3((t2.x - f2.x) / T2, (t2.y - f2.y) / T2 + 0.5 * GRAV * T2, (t2.z - f2.z) / T2)
	sp2.aim = t2
	sp2.aim_t = T2
	signs.append(["SHORTCUT?", sp2.base.origin + Vector3(0, 3.2, 0), 0.0, Color("ff006e")])
	# the route's first leg: gate -> deck 0
	var head: Array = []
	for p in [Vector3(0, G, -96.0), Vector3(0, G, -84.0)]:
		var w := Way.new()
		w.p = p
		w.stage = -1
		head.append(w)
	var hm: Array = homes.filter(func(h): return h[0] == "ground")
	if not hm.is_empty():
		var w2 := Way.new()
		w2.p = hm[0][1]
		w2.stage = -1
		head.append(w2)
	route = head + route
