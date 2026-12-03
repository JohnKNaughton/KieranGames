extends RefCounted
## One piece of Monkeysphere track: a ribbon of road along a curve. Built with
## the turtle calls (start / to / straight / loop / screw / helix), then bake()
## resamples it into evenly spaced frames. Balls ride it in (s, u) coordinates
## (metres along / metres to the right), so nobody can fall out of a loop.
## All positions are local to the island.

const GM = preload("res://scripts/gfx_mesh.gd")
const STEP := 1.0              # m between baked frames
const DENSE := 0.4             # m between builder points
const BANK_K := 24.0           # bank angle per unit of curvature (about right at 25 m/s)
const BANK_MAX := 0.55
const THICK := 0.5
const RAIL_H := 0.75
const RAIL_W := 0.32

var id := ""
var col := Color.WHITE
var col2 := Color.WHITE
var rail_col := Color.WHITE
var closed := false
var length := 0.0
var ds := 1.0
var n := 0
var pads: Array = []           # [s from, s to, speed] boost pads along the ribbon
var end_arc := {}              # {"to": Vector3, "apex": m}: rolling off the end flies there
var P := PackedVector3Array()
var T := PackedVector3Array()
var U := PackedVector3Array()
var R := PackedVector3Array()
var W := PackedFloat32Array()  # half width
var C := PackedFloat32Array()  # cross-section radius (0 = flat, else a pipe)
var K := PackedFloat32Array()  # curvature (+ = turning right)
var G := PackedByteArray()     # 1 = grip: a loop / corkscrew, no falling, speed kept up
var RL := PackedByteArray()    # rail on the left edge
var RR := PackedByteArray()

# --- the frame at(s) last looked up
var fp := Vector3.ZERO
var ft := Vector3.FORWARD
var fu := Vector3.UP
var fr := Vector3.RIGHT
var fw := 4.0
var fc := 0.0
var fk := 0.0
var fi := 0

# --- builder state
var _pos := Vector3.ZERO
var _yaw := 0.0
var _slope := 0.0
var w := 4.0
var pipe := 0.0
var rail_l := true
var rail_r := true
var bank := 1.0
var _d: Array = []             # [pos, explicit up (ZERO = auto), w, pipe, grip, rl, rr, bank]


func _add(p: Vector3, up := Vector3.ZERO, grip := 0) -> void:
	if not _d.is_empty() and (_d[-1][0] as Vector3).distance_to(p) < 0.05:
		return
	_d.append([p, up, w, pipe, grip, int(rail_l), int(rail_r), bank])


## Yaw 0 = south (+z), 90 = east (+x), 180 = north, -90 = west.
static func dir_of(yaw_deg: float) -> Vector3:
	var a := deg_to_rad(yaw_deg)
	return Vector3(sin(a), 0, cos(a))


func start(p: Vector3, yaw_deg: float, half_w := 4.0, slope := 0.0):
	_pos = p
	_yaw = yaw_deg
	_slope = slope
	w = half_w
	_add(p)
	return self


## Smooth curve to a point and heading. `slope` = rise per metre on arrival;
## `bow` scales how far the curve swings out; `w1` = half width on arrival.
func to(p: Vector3, yaw_deg: float, slope := 0.0, bow := 1.0, w1 := -1.0):
	var flat := Vector2(p.x - _pos.x, p.z - _pos.z).length()
	var f0 := dir_of(_yaw) * flat * bow
	var f1 := dir_of(yaw_deg) * flat * bow
	var cnt := maxi(4, int(flat * 1.25 / DENSE))
	var w0 := w
	var wt := w if w1 < 0.0 else w1
	for i in range(1, cnt + 1):
		var t := float(i) / cnt
		var t2 := t * t
		var t3 := t2 * t
		var h00 := 2.0 * t3 - 3.0 * t2 + 1.0
		var h10 := t3 - 2.0 * t2 + t
		var h01 := -2.0 * t3 + 3.0 * t2
		var h11 := t3 - t2
		var q := _pos * h00 + f0 * h10 + p * h01 + f1 * h11
		q.y = _pos.y * h00 + _slope * flat * h10 + p.y * h01 + slope * flat * h11
		w = lerpf(w0, wt, t)
		_add(q)
	_pos = p
	_yaw = yaw_deg
	_slope = slope
	return self


func straight(dist: float, slope := INF):
	var sl := _slope if is_inf(slope) else slope
	var p := _pos + dir_of(_yaw) * dist + Vector3(0, (_slope + sl) * 0.5 * dist, 0)
	return to(p, _yaw, sl)


## A vertical loop, coming out `shift` m to the right of where it went in.
func loop(rad: float, shift: float):
	var f := dir_of(_yaw)
	var rt := f.cross(Vector3.UP)
	var p0 := _pos
	var cnt := int(TAU * rad / DENSE)
	for i in range(1, cnt + 1):
		var a := TAU * i / cnt
		var k := smoothstep(0.0, 1.0, float(i) / cnt)
		_add(p0 + f * rad * sin(a) + Vector3(0, rad * (1.0 - cos(a)), 0) + rt * shift * k, (Vector3(0, cos(a), 0) - f * sin(a)).normalized(), 1)
	_pos = p0 + rt * shift
	_slope = 0.0
	return self


## A corkscrew: the road rolls once right round an axis `rad` m overhead.
func screw(dist: float, rad: float, dir := 1.0):
	var f := dir_of(_yaw)
	var rt := f.cross(Vector3.UP)
	var p0 := _pos
	var cnt := int((dist + TAU * rad) / DENSE)
	for i in range(1, cnt + 1):
		var t := float(i) / cnt
		var a := TAU * smoothstep(0.0, 1.0, t)
		var rel := (rt * sin(a) * dir - Vector3(0, cos(a), 0)) * rad
		_add(p0 + f * dist * t + Vector3(0, rad, 0) + rel, -rel.normalized(), 1)
	_pos = p0 + f * dist
	_slope = 0.0
	return self


## Spiral round the point c (xz) from here: turns > 0 goes clockwise seen from
## above (a right turn). Ends at height y1.
func helix(c: Vector3, turns: float, y1: float):
	var rel := Vector3(_pos.x - c.x, 0, _pos.z - c.z)
	var rad := rel.length()
	var a0 := atan2(rel.x, rel.z)
	var y0 := _pos.y
	var cnt := int(absf(turns) * TAU * rad / DENSE)
	var sl := (y1 - y0) / (absf(turns) * TAU * rad)
	for i in range(1, cnt + 1):
		var t := float(i) / cnt
		var a := a0 - turns * TAU * t
		_add(Vector3(c.x + sin(a) * rad, lerpf(y0, y1, t), c.z + cos(a) * rad))
	_pos = _d[-1][0]
	_yaw = rad_to_deg(a0 - turns * TAU) - 90.0 * signf(turns)
	_slope = sl
	return self


func pad(s0: float, s1: float, speed := 27.0):
	pads.append([s0, s1, speed])
	return self


## How far along the turtle is now, in metres (before bake).
func here() -> float:
	var l := 0.0
	for i in range(1, _d.size()):
		l += (_d[i][0] as Vector3).distance_to(_d[i - 1][0])
	return l


func bake():
	var m := _d.size()
	var cum := PackedFloat32Array()
	cum.resize(m)
	for i in range(1, m):
		cum[i] = cum[i - 1] + (_d[i][0] as Vector3).distance_to(_d[i - 1][0])
	length = cum[m - 1]
	n = maxi(3, int(round(length / STEP)) + 1)
	ds = length / float(n - 1)
	var exp_up := PackedVector3Array()
	var bk := PackedFloat32Array()
	var bank_a := PackedFloat32Array()
	exp_up.resize(n)
	bk.resize(n)
	bank_a.resize(n)
	P.resize(n)
	T.resize(n)
	U.resize(n)
	R.resize(n)
	W.resize(n)
	C.resize(n)
	K.resize(n)
	G.resize(n)
	RL.resize(n)
	RR.resize(n)
	var j := 0
	for i in n:
		var s := minf(i * ds, length)
		while j < m - 2 and cum[j + 1] < s:
			j += 1
		var seg := maxf(0.0001, cum[j + 1] - cum[j])
		var f := clampf((s - cum[j]) / seg, 0.0, 1.0)
		var a: Array = _d[j]
		var b: Array = _d[j + 1]
		P[i] = (a[0] as Vector3).lerp(b[0], f)
		var ua: Vector3 = a[1]
		var ub: Vector3 = b[1]
		exp_up[i] = ua.lerp(ub, f) if ua != Vector3.ZERO and ub != Vector3.ZERO else (ua if f < 0.5 else ub)
		W[i] = lerpf(a[2], b[2], f)
		C[i] = lerpf(a[3], b[3], f) if float(a[3]) > 0.0 and float(b[3]) > 0.0 else 0.0
		G[i] = mini(a[4], b[4])
		RL[i] = a[5]
		RR[i] = a[6]
		bk[i] = a[7]
	for i in n:
		T[i] = (P[_ix(i + 1)] - P[_ix(i - 1)]).normalized()
	# curvature (flat heading change per metre), then smooth bank angles
	for i in n:
		var t0 := T[_ix(i - 1)]
		var t1 := T[_ix(i + 1)]
		var k := -angle_difference(atan2(t0.x, t0.z), atan2(t1.x, t1.z)) / (2.0 * ds)
		if G[i] == 1 or Vector2(t0.x, t0.z).length() < 0.3 or Vector2(t1.x, t1.z).length() < 0.3:
			k = 0.0
		K[i] = clampf(k, -0.12, 0.12)
		bank_a[i] = clampf(K[i] * BANK_K * bk[i], -BANK_MAX, BANK_MAX)
	for it in 3:
		bank_a = _smooth(bank_a, 5)
		K = _smooth(K, 2)
	for i in n:
		if not closed:
			bank_a[i] *= smoothstep(0.0, 9.0, i * ds) * smoothstep(0.0, 9.0, length - i * ds)
		var t := T[i]
		var base := (Vector3.UP - t * t.y).normalized()
		var rt := t.cross(base)
		var auto := (base * cos(bank_a[i]) + rt * sin(bank_a[i])).normalized()
		U[i] = auto if exp_up[i] == Vector3.ZERO else (exp_up[i] - t * exp_up[i].dot(t)).normalized()
	# round off the joins between loops and ordinary road
	for it in 2:
		var u2 := U.duplicate()
		for i in n:
			var sum := U[_ix(i - 1)] + U[i] + U[_ix(i + 1)]
			var v := sum - T[i] * sum.dot(T[i])
			u2[i] = v.normalized() if v.length() > 0.05 else U[i]
		U = u2
	for i in n:
		R[i] = T[i].cross(U[i]).normalized()
	_d.clear()
	return self


func _ix(i: int) -> int:
	if closed:
		return posmod(i, n - 1)
	return clampi(i, 0, n - 1)


func _smooth(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var out := a.duplicate()
	for i in n:
		var sum := 0.0
		for k in range(-r, r + 1):
			sum += a[_ix(i + k)]
		out[i] = sum / float(2 * r + 1)
	return out


# ------------------------------------------------------------------ riding it

## Looks up the frame at s metres (into fp / ft / fu / fr / fw / fc / fk / fi).
func at(s: float) -> void:
	if closed:
		s = fposmod(s, length)
	var x := clampf(s / ds, 0.0, float(n - 1) - 0.001)
	fi = int(x)
	var f := x - fi
	fp = P[fi].lerp(P[fi + 1], f)
	ft = T[fi].lerp(T[fi + 1], f).normalized()
	var u := U[fi].lerp(U[fi + 1], f)
	fu = (u - ft * u.dot(ft)).normalized()
	fr = ft.cross(fu)
	fw = lerpf(W[fi], W[fi + 1], f)
	fc = lerpf(C[fi], C[fi + 1], f) if C[fi] > 0.0 and C[fi + 1] > 0.0 else 0.0
	fk = lerpf(K[fi], K[fi + 1], f)


## Surface at offset u in the frame at() looked up: [point, normal, right]
func surf(u: float) -> Array:
	if fc <= 0.0:
		return [fp + fr * u, fu, fr]
	var th := u / fc
	var sn := sin(th)
	var cn := cos(th)
	return [fp + fr * (fc * sn) + fu * (fc * (1.0 - cn)), fu * cn - fr * sn, fr * cn + fu * sn]


func point(s: float, u := 0.0, h := 0.0) -> Vector3:
	at(s)
	var a: Array = surf(u)
	return (a[0] as Vector3) + (a[1] as Vector3) * h


## (s, u, height above the surface) of point p near sample i.
func locate(i: int, p: Vector3) -> Vector3:
	var d := p - P[i]
	var s := i * ds + d.dot(T[i])
	var x := d.dot(R[i])
	var y := d.dot(U[i])
	var c := C[i]
	if c <= 0.0:
		return Vector3(s, x, y)
	return Vector3(s, atan2(x, c - y) * c, c - Vector2(x, c - y).length())


# ------------------------------------------------------------------ looks

## Bakes the road into chunk meshes: checkered deck, curbs and underside.
func meshes(chunk := 56) -> Array:
	var out: Array = []
	var i0 := 0
	while i0 < n - 1:
		var i1 := mini(i0 + chunk, n - 1)
		if n - 1 - i1 < 12:
			i1 = n - 1
		out.append(_strip(i0, i1))
		i0 = i1
	return out


var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func _strip(i0: int, i1: int) -> ArrayMesh:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	# undersides face away from the sun, so the toon shading already darkens
	# them: only a touch more, or the roads overhead read as navy slabs
	var under := col.darkened(0.1)
	for i in range(i0, i1):
		var i2 := i + 1
		var st := int(floor(i * ds / 3.0))
		var pipe_here := C[i] > 0.0 and C[i2] > 0.0
		var lanes := 10 if pipe_here else 4
		var on_pad := false
		for pd in pads:
			if i * ds >= float(pd[0]) and i * ds < float(pd[1]):
				on_pad = true
		for k in lanes:
			var a := -1.0 + 2.0 * k / lanes
			var c := -1.0 + 2.0 * (k + 1) / lanes
			var lane_col := col if (st + k / (5 if pipe_here else 2)) % 2 == 0 else col2
			if on_pad and absf(a + c) < 1.01:
				lane_col = Color("fff6a8") if i % 3 != 0 else Color("ff8a1e")   # bright boost strip
			_quad_pn(_pt(i, a, pipe_here), _pt(i, c, pipe_here), _pt(i2, c, pipe_here), _pt(i2, a, pipe_here), lane_col)
			if pipe_here:
				_quad_pn(_off(_pt(i, c, true)), _off(_pt(i, a, true)), _off(_pt(i2, a, true)), _off(_pt(i2, c, true)), under)
		var u0 := U[i] * THICK
		var u1 := U[i2] * THICK
		if not pipe_here:
			var l0 := P[i] - R[i] * W[i]
			var r0 := P[i] + R[i] * W[i]
			var l1 := P[i2] - R[i2] * W[i2]
			var r1 := P[i2] + R[i2] * W[i2]
			_flat(r0 - u0, l0 - u0, l1 - u1, r1 - u1, -U[i], under)
			_flat(l0 - u0, l0, l1, l1 - u1, -R[i], under)
			_flat(r0, r0 - u0, r1 - u1, r1, R[i], under)
		for side in [-1.0, 1.0]:
			if (RL[i] if side < 0.0 else RR[i]) == 0:
				continue
			var e0: Array = _pt(i, side, pipe_here)
			var e1: Array = _pt(i2, side, pipe_here)
			var s0: Vector3 = R[i] * side
			var s1: Vector3 = R[i2] * side
			if pipe_here:
				var t0: float = W[i] / C[i]
				var t1: float = W[i2] / C[i2]
				s0 = R[i] * side * cos(t0) + U[i] * sin(t0)
				s1 = R[i2] * side * cos(t1) + U[i2] * sin(t1)
			var h0: Vector3 = (e0[1] as Vector3) * RAIL_H
			var h1: Vector3 = (e1[1] as Vector3) * RAIL_H
			var in0: Vector3 = (e0[0] as Vector3) - s0 * 0.02
			var in1: Vector3 = (e1[0] as Vector3) - s1 * 0.02
			var ou0 := in0 + s0 * RAIL_W
			var ou1 := in1 + s1 * RAIL_W
			var rc := rail_col if int(i * ds / 1.5) % 2 == 0 else Color("fffaf0")
			if side > 0.0:
				_flat(in0, in0 + h0, in1 + h1, in1, -s0, rc)
				_flat(in0 + h0, ou0 + h0, ou1 + h1, in1 + h1, e0[1], rc)
				_flat(ou0 + h0, ou0 - u0, ou1 - u1, ou1 + h1, s0, rc)
			else:
				_flat(in0 + h0, in0, in1, in1 + h1, -s0, rc)
				_flat(ou0 + h0, in0 + h0, in1 + h1, ou1 + h1, e0[1], rc)
				_flat(ou0 - u0, ou0 + h0, ou1 + h1, ou1 - u1, s0, rc)
	return GM.commit({"v": _v, "n": _n, "c": _c, "i": _i})


func _off(p: Array) -> Array:
	return [(p[0] as Vector3) - (p[1] as Vector3) * THICK, -(p[1] as Vector3)]


## Deck point at fraction f (-1..1) across sample i: [point, normal]
func _pt(i: int, f: float, pipe_here: bool) -> Array:
	var u := f * W[i]
	if not pipe_here:
		return [P[i] + R[i] * u, U[i]]
	var th := u / C[i]
	return [P[i] + R[i] * (C[i] * sin(th)) + U[i] * (C[i] * (1.0 - cos(th))), U[i] * cos(th) - R[i] * sin(th)]


## Quad from four [point, normal]: left-near, right-near, right-far, left-far.
func _quad_pn(a: Array, b: Array, c: Array, d: Array, cl: Color) -> void:
	var base := _v.size()
	for e in [a, b, c, d]:
		_v.append(e[0])
		_n.append(e[1])
		_c.append(cl)
	for k in [0, 2, 1, 0, 3, 2]:
		_i.append(base + k)


func _flat(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, cl: Color) -> void:
	var base := _v.size()
	for p in [a, b, c, d]:
		_v.append(p)
		_n.append(nrm)
		_c.append(cl)
	for k in [0, 2, 1, 0, 3, 2]:
		_i.append(base + k)
