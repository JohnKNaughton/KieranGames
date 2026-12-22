extends RefCounted
## Windmere's big landmarks for the parkour town (geometry; windmere_parkour.gd
## calls reserve() before the house rows and build() after them):
##   * THE HIGH AQUEDUCT: a two-tier stone arcade striding from the cathedral
##     summit down over the Lantern + Hearth Wards to the CISTERN TOWER on the
##     Market Ward (a waterfall into a splash pool, ledges spiralling up it).
##     Walk the channel from the summit, or climb the cistern to walk it up.
##   * the BATTLEMENTS: catwalks round every wall tower and over both gates, so
##     the outer wall walk is one big loop that touches the Market Ward roofs
##   * UPDRAFT VENTS: grates that breathe warm air (glider thermals)
##   * ZIP LINES: Gullwing Tower -> a hay mound, Cistern -> a hay mound

const City = preload("res://scripts/windmere_city.gd")
const PKS = preload("res://scripts/windmere_parkour.gd")

const AQ_A := 55.0                 # the aqueduct's bearing (deg round CC)
const AQ_Y := 19.0                 # channel walk height (summit + 1.8)
const CIS_R := 63.9                # cistern tower (Market Ward inner strip)
const CIS_RAD := 2.4
const STONE := Color("e4d6b8")
const STONE_D := Color("c2b08c")
const WATER := Color("5ac8e6")
const VENTS := [[0, 64.4, 5.0], [1, 44.0, 190.0], [2, 24.5, 300.0]]
const ZIPS := [["gullwing", 340.0], ["cistern", 82.0]]

var c
var pk


## Corridors and towers kept clear before the house rows are laid out.
func reserve(city) -> void:
	var r := 18.0
	while r <= 66.0:
		city.reserve(City.pol(r, AQ_A, 0.0), 3.4)
		r += 2.5
	for t in wall_towers():
		var ta: float = t[0]
		city.reserve(City.pol(80.0, ta, 0.0), 6.0)
	for ga in [City.GATE_A[0], City.MEADOW_A]:
		for sd: float in [-1.0, 1.0]:
			city.reserve(City.pol(81.2, float(ga) + sd * 7.0, 0.0), 3.0)
	for v in VENTS:
		city.reserve(City.pol(float(v[1]), float(v[2]), 0.0), 2.6)


## [angle, radius] of every tower on the outer wall (as windmere_city builds them).
static func wall_towers() -> Array:
	var out: Array = []
	for ta in range(15, 360, 30):
		var a := float(ta)
		if _near(a, City.GATE_A[0], 12.0) or _near(a, City.MEADOW_A, 12.0) or _near(a, 225.0, 4.0):
			continue
		out.append([a, 3.2])
	return out


static func _near(a: float, b: float, tol: float) -> bool:
	return absf(wrapf(a - b, -180.0, 180.0)) < tol


func build(city, parkour) -> void:
	c = city
	pk = parkour
	_aqueduct()
	_cistern()
	_battlements()
	_vents()
	_zips()
	c = null
	pk = null


# ====================================================================== aqueduct

func _aqueduct() -> void:
	var a := AQ_A
	var r0 := City.rim(3) - 1.6
	var r1 := CIS_R - CIS_RAD + 0.2
	var p0 := City.pol(r0, a, AQ_Y)
	var p1 := City.pol(r1, a, AQ_Y)
	var mid := (p0 + p1) * 0.5
	var ln := r1 - r0
	var dir := (p1 - p0).normalized()
	var fb := Basis.looking_at(dir, Vector3.UP)
	# deck slab + curbs + the water channel
	c.bxb(Vector3(3.6, 1.0, ln + 0.4), mid - Vector3(0, 0.65, 0), fb, STONE, true, true, 999.0)
	for s: float in [-1.0, 1.0]:
		c.bxb(Vector3(0.5, 0.6, ln + 0.4), mid + fb.x * (s * 1.55) + Vector3(0, 0.15, 0), fb, STONE_D, true, true, 999.0)
	c.bxb(Vector3(2.5, 0.04, ln + 0.3), mid - Vector3(0, 0.13, 0), fb, WATER, false, false, 200.0)
	# lanterns along both curbs (window glow: lit at night)
	var nl := int(ln / 6.0)
	for i in nl:
		var q := p0.lerp(p1, (i + 0.5) / nl)
		for s: float in [-1.0, 1.0]:
			c.window(q + fb.x * (s * 1.55) + Vector3(0, 0.62, 0), atan2(dir.x, dir.z), Vector2(0.3, 0.3))
	# corbels under the deck edge (a crisp silhouette)
	var nc := int(ln / 1.6)
	for i in nc:
		var q := p0.lerp(p1, (i + 0.5) / nc)
		c.bxb(Vector3(4.0, 0.25, 0.5), q - Vector3(0, 1.2, 0), fb, STONE_D, false, false, 120.0)
	# supports: tier rims + piers (avoid the Lantern Ward road at r 27.7..32.3)
	var sup: Array = [[City.rim(3), 3], [23.6, 2], [36.4, 2], [City.rim(2), 2], [44.5, 1], [51.0, 1], [57.2, 1], [r1, 0]]
	for i in sup.size():
		var sr: float = sup[i][0]
		var gk: int = sup[i][1]
		var gy := City.top_y(gk)
		if i > 0 and i < sup.size() - 1 and sr != City.rim(2):
			var pp := City.pol(sr, a, 0.0)
			var ph := AQ_Y - 1.15 - gy
			c.bxb(Vector3(3.2, ph, 2.2), Vector3(pp.x, gy + ph * 0.5, pp.z), fb, STONE, true, true, 999.0)
			c.bxb(Vector3(3.6, 0.5, 2.6), Vector3(pp.x, gy + 0.25, pp.z), fb, STONE_D, false, false, 120.0)
		if i < sup.size() - 1:
			var sr2: float = sup[i + 1][0]
			var gy2 := City.top_y(int(sup[i + 1][1]))
			_arch(a, sr + (1.1 if i > 0 else 0.0), sr2 - 1.1, AQ_Y - 1.15, maxf(gy, gy2), fb)
			# a lower arcade where the piers are tall (the Hearth Ward stretch)
			if gk == 1 and int(sup[i + 1][1]) == 1:
				var low_top := gy + 5.2
				_arch(a, sr + 1.1, sr2 - 1.1, low_top, gy, fb)
				var q0 := City.pol(sr + 1.1, a, low_top + 0.35)
				var q1 := City.pol(sr2 - 1.1, a, low_top + 0.35)
				c.bxb(Vector3(3.2, 0.7, q0.distance_to(q1) + 0.2), (q0 + q1) * 0.5, fb, STONE, true, true, 200.0)
				var lq := (q0 + q1) * 0.5 + Vector3(0, 0.35, 0)
				pk._plat(lq, atan2(dir.x, dir.z), Vector2(1.4, q0.distance_to(q1) * 0.5), "arcade", 1)
				if sr > 44.0 and sr < 46.0:
					# a secret on the lower arcade: plain to see from the street, a climb to reach
					pk.chests.append({"pos": lq - dir * 1.6, "id": "wm_pk_arcade", "glass": 25, "yaw": atan2(dir.x, dir.z) + PI * 0.5})
					pk.rubies.append([lq + Vector3(0, 0.5, 0) + dir * 1.8, 1])
	# summit landing: a step down inside the parapet
	var st := City.pol(City.rim(3) - 2.3, a, City.top_y(3) + 0.45)
	c.bxb(Vector3(3.0, 0.9, 2.6), st, fb, STONE, true, true, 60.0)
	pk._plat(st + Vector3(0, 0.45, 0), -deg_to_rad(a), Vector2(1.3, 1.5), "step", 3)
	# walkable plats + rubies along the channel
	var ns := int(ceil(ln / 2.0))
	var yaw := atan2(dir.x, dir.z)
	for i in ns:
		var q := p0.lerp(p1, (i + 0.5) / ns)
		pk._plat(q - Vector3(0, 0.15, 0), yaw, Vector2(1.2, ln / ns * 0.5 + 0.05), "aqueduct", 2)
		if i % 2 == 1:
			pk.rubies.append([q + Vector3(0, 0.35, 0), 1])
	pk.bridge_decks.append([p0 - Vector3(0, 0.15, 0), p1 - Vector3(0, 0.15, 0)])
	pk.spots["aqueduct_mid"] = mid


## A round arch (a ring of voussoir blocks + spandrel fill) between radii ra..rb
## along the bearing, crown at `top`, springing no lower than `ground`.
func _arch(a: float, ra: float, rb: float, top: float, ground: float, fb: Basis) -> void:
	var span := rb - ra
	if span < 1.0:
		return
	var rad := span * 0.5
	var cr := (ra + rb) * 0.5
	var spring := maxf(top - 0.6 - rad, ground)
	var n := 9
	for i in n:
		var t0 := PI * float(i) / n
		var t1 := PI * float(i + 1) / n
		var e0 := City.pol(cr - cos(t0) * rad, a, minf(spring + sin(t0) * rad, top - 0.6))
		var e1 := City.pol(cr - cos(t1) * rad, a, minf(spring + sin(t1) * rad, top - 0.6))
		var d := e1 - e0
		if d.length() < 0.05:
			continue
		var dn := d.normalized()
		var vb := Basis.looking_at(dn, fb.x.cross(dn).normalized())
		c.bxb(Vector3(3.3, 0.6, d.length() + 0.12), (e0 + e1) * 0.5, vb, STONE_D, true, false, 200.0)
		# spandrel: fill from the arch up to the deck underside
		var m := (e0 + e1) * 0.5
		var fh := top - m.y
		if fh > 0.2:
			c.bxb(Vector3(3.1, fh, d.length() * absf(d.normalized().dot(fb.z)) + 0.15), Vector3(m.x, m.y + fh * 0.5, m.z), fb, STONE, true, false, 200.0)


# ====================================================================== cistern tower

func _cistern() -> void:
	var a := AQ_A
	var cp := City.pol(CIS_R, a, City.top_y(0))
	var gy := City.top_y(0)
	var h := AQ_Y - gy
	c.cy(CIS_RAD, CIS_RAD + 0.3, h, cp + Vector3(0, h * 0.5, 0), STONE, 16, Vector3.ZERO, true, true, 999.0)
	for yy: float in [4.0, 9.0, 14.0]:
		c.cy(CIS_RAD + 0.12, CIS_RAD + 0.12, 0.3, cp + Vector3(0, yy, 0), STONE_D, 16, Vector3.ZERO, false, false, 200.0)
	# the top: a terracotta rim round a round pool
	c.cy(CIS_RAD + 0.6, CIS_RAD + 0.6, 0.35, cp + Vector3(0, h - 0.175, 0), PKS.DECK, 16, Vector3.ZERO, true, true, 999.0)
	c.cy(CIS_RAD - 0.6, CIS_RAD - 0.6, 0.04, cp + Vector3(0, h + 0.02, 0), WATER, 16, Vector3.ZERO, false, false, 200.0)
	pk._plat(cp + Vector3(0, h, 0), 0.0, Vector2(1.6, 1.6), "deck", 0)
	pk.spots["cistern_top"] = cp + Vector3(0, h, 0)
	pk.rubies.append([cp + Vector3(0, h + 0.5, 0), 5])
	# ledges spiralling up the outer face (the inner face leans on the Hearth Ward wall)
	var out := Vector3(cp.x - City.CC.x, 0, cp.z - City.CC.z).normalized()
	var base_yaw := atan2(out.x, out.z)
	var cols := [-0.75, 0.0, 0.75, 0.0]
	var i := 0
	var y := 1.4
	while y < h - 0.2:
		var ang: float = base_yaw + float(cols[i % 4]) * 1.0
		var o := Vector3(sin(ang), 0, cos(ang))
		var lp := cp + o * (CIS_RAD + 0.75) + Vector3(0, y, 0)
		var lb := Basis(Vector3.UP, ang)
		c.bxb(Vector3(2.2, 0.3, 1.4), lp - Vector3(0, 0.15, 0), lb, PKS.DECK, true, true, 200.0)
		c.bxb(Vector3(0.3, 0.6, 1.0), lp - Vector3(0, 0.6, 0), lb, Color("8a5a2b"), false, false, 40.0)
		pk._plat(lp, ang, Vector2(1.1, 0.7), "ledge", 0)
		if i % 3 == 2:
			pk.rubies.append([lp + Vector3(0, 0.5, 0), 1])
		i += 1
		y += 1.42
	# the waterfall: from a spout near the top down into a splash pool beside it
	var side := Vector3(-out.z, 0, out.x)
	var pool := cp + side * (CIS_RAD + 2.4) - out * 0.2
	c.cy(2.0, 2.1, 0.6, pool + Vector3(0, 0.3, 0), STONE_D, 14, Vector3.ZERO, true, true, 90.0)
	c.cy(1.7, 1.7, 0.05, pool + Vector3(0, 0.58, 0), WATER, 14, Vector3.ZERO, false, false, 60.0)
	c.reserve(pool, 2.3)
	var sp := cp + side * (CIS_RAD + 0.2) + Vector3(0, h - 1.5, 0)
	c.bxb(Vector3(0.8, 0.4, 1.2), sp, Basis(Vector3.UP, atan2(side.x, side.z)), STONE_D, true, false, 120.0)
	var fall_top := sp + side * 0.8
	var fall_bot := pool + Vector3(0, 0.6, 0) - side * 0.6
	var fd := fall_bot - fall_top
	c.bxb(Vector3(0.9, 0.06, fd.length()), (fall_top + fall_bot) * 0.5, Basis.looking_at(fd.normalized(), side), WATER.lightened(0.15), false, false, 200.0)
	pk._bounce(pool + Vector3(0, 0.6, 0), 0.0, Vector2(1.6, 1.6), 7.5, -8.0)
	pk.spots["cistern_pool"] = pool


# ====================================================================== battlements

## Catwalks round every outer-wall tower and over both gates.
func _battlements() -> void:
	var y := City.top_y(0) + City.WALL_H
	for t in wall_towers():
		var ta: float = t[0]
		_catwalk(ta, 5.6, 2.3, 79.6, y)
	for ga in [City.GATE_A[0], City.MEADOW_A]:
		_catwalk(float(ga), 8.6, 6.0, 80.2, y)
		pk._plat(City.pol(84.0, float(ga), y), -deg_to_rad(float(ga)) + PI * 0.5, Vector2(1.2, 3.0), "wall", 0)
	# a chest on the Harbour Gate's lintel: in plain view from Gull Square
	var gp := City.pol(84.0, City.GATE_A[0] + 1.3, y)
	pk.chests.append({"pos": gp, "id": "wm_pk_gate", "glass": 20, "yaw": City.yaw_to_cc(gp)})
	# wall-walk plats (between towers) for the reachability graph + rubies
	var a := 1.0
	var n := 0
	while a < 360.0:
		var blocked := false
		for t in wall_towers():
			if _near(a, float(t[0]), 4.0):
				blocked = true
		for ga in [City.GATE_A[0], City.MEADOW_A]:
			if _near(a, float(ga), 7.0):
				blocked = true
		if not blocked:
			var p := City.pol(83.7, a, y)
			pk._plat(p, -deg_to_rad(a) + PI * 0.5, Vector2(0.9, 2.0), "wall", 0)
			n += 1
			if n % 6 == 0:
				pk.rubies.append([p + Vector3(0, 0.5, 0), 1])
		a += 4.0


## A plank catwalk that leaves the wall walk at ta-out, swings in round the
## tower (radius in_r) and rejoins it at ta+out.
func _catwalk(ta: float, out_deg: float, in_deg: float, in_r: float, y: float) -> void:
	var pts := [City.pol(83.4, ta - out_deg, y), City.pol(in_r, ta - in_deg, y), City.pol(in_r, ta + in_deg, y), City.pol(83.4, ta + out_deg, y)]
	for i in 3:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var d := p1 - p0
		var bs := Basis(Vector3.UP, atan2(d.x, d.z))
		c.bxb(Vector3(1.5, 0.3, d.length() + 1.0), (p0 + p1) * 0.5 - Vector3(0, 0.15, 0), bs, PKS.PLANK, true, true, 200.0)
		# rope rail on the town side
		var inw := Vector3(City.CC.x - (p0.x + p1.x) * 0.5, 0, City.CC.z - (p0.z + p1.z) * 0.5).normalized()
		c.bxb(Vector3(0.08, 0.08, d.length() + 0.6), (p0 + p1) * 0.5 + inw * 0.68 + Vector3(0, 0.85, 0), bs, PKS.ROPE, false, false, 60.0)
		pk._plat((p0 + p1) * 0.5, atan2(d.x, d.z), Vector2(0.6, d.length() * 0.5 + 0.3), "catwalk", 0)
	for i in 4:
		var q: Vector3 = pts[i]
		c.bxb(Vector3(0.18, 1.0, 0.18), q + Vector3(0, 0.4, 0), Basis(), PKS.PLANK.darkened(0.2), false, false, 40.0)


# ====================================================================== updraft vents

func _vents() -> void:
	for v in VENTS:
		var k: int = v[0]
		var p := City.pol(float(v[1]), float(v[2]), City.top_y(k))
		c.cy(1.7, 1.8, 0.2, p + Vector3(0, 0.1, 0), Color("8a7a6a"), 16, Vector3.ZERO, true, true, 60.0)
		c.cy(1.4, 1.4, 0.04, p + Vector3(0, 0.22, 0), Color("3b3b4a"), 16, Vector3.ZERO, false, false, 40.0)
		for i in 4:
			c.bxb(Vector3(2.8, 0.06, 0.14), p + Vector3(0, 0.25, 0), Basis(Vector3.UP, i * PI * 0.25), Color("c9b9a6"), false, false, 30.0)
		for i in 3:
			var ang := i * TAU / 3.0
			var bp := p + Vector3(cos(ang) * 2.0, 0, sin(ang) * 2.0)
			c.cy(0.06, 0.07, 2.6, bp + Vector3(0, 1.3, 0), Color("6b4423"), 6, Vector3.ZERO, true, false, 60.0)
			# ribbons streaming straight UP: "rising air here"
			for j in 3:
				c.bxb(Vector3(0.06, 1.1, 0.22), bp + Vector3(0, 3.1 + j * 0.25, 0) + Vector3(cos(ang + j), 0, sin(ang + j)) * 0.15, Basis(Vector3.UP, ang + j) * Basis(Vector3.RIGHT, 0.15), [Color("ffd23f"), Color("ff7fb0"), Color("5ac8e6")][(i + j) % 3], false, false, 60.0)
		pk.vents.append(p)


# ====================================================================== zip lines

func _zips() -> void:
	for z in ZIPS:
		var top: Vector3 = pk.spots.get(str(z[0]) + "_top", Vector3.ZERO)
		if top == Vector3.ZERO:
			continue
		var hay: Vector3 = pk.spots.get("hay_%d" % int(z[1]), Vector3.ZERO)
		if hay == Vector3.ZERO:
			continue
		var to_hay := Vector3(hay.x - top.x, 0, hay.z - top.z).normalized()
		var a := top + to_hay * 2.4 + Vector3(0, 2.7, 0)
		var b := hay + Vector3(0, 1.75 + 2.15 + 0.5, 0) - to_hay * 0.3
		# the start mast on the roof, the end post by the hay
		c.cy(0.12, 0.14, 3.2, top + to_hay * 2.6 + Vector3(0, 1.6, 0), Color("6b4423"), 6, Vector3.ZERO, true, true, 200.0)
		c.bxb(Vector3(1.0, 0.18, 0.18), top + to_hay * 2.6 + Vector3(0, 3.0, 0), Basis(Vector3.UP, atan2(to_hay.x, to_hay.z) + PI * 0.5), Color("e0453a"), false, false, 120.0)
		var post := hay + to_hay * 0.9 + Vector3(0, 1.6, 0)
		c.cy(0.12, 0.15, b.y + 0.4 - post.y, Vector3(post.x, (b.y + 0.4 + post.y) * 0.5, post.z), Color("6b4423"), 6, Vector3.ZERO, true, false, 200.0)
		var d := b + to_hay * 1.2 + Vector3(0, 0.3, 0) - a
		c.bxb(Vector3(0.07, 0.07, d.length()), a + d * 0.5, Basis.looking_at(d.normalized(), Vector3.UP), Color("3b3b4a"), false, false, 999.0)
		pk.zips.append({"a": a, "b": b, "start": top + to_hay * 1.6, "name": str(z[0])})
