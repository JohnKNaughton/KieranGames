extends RefCounted
## Old Rudder's deluxe model (boat.gd calls build()). Everything is procedural:
## a lofted, hollow, clinker-painted hull (stations bow to stern, rounded bilge,
## flared gunwales, raked stem, tucked transom), an open interior with floor
## planks, ribs, thwarts and a foredeck, a carved figurehead (char_models), a
## curved shader sail on a swinging yard, rigging, a pennant, a stern lantern
## and a rudder. Static parts are baked into two meshes (outlined hull + props,
## un-outlined interior) so the whole boat stays ~a dozen draw calls.
##
## Local frame: +Z = bow, +X = port (left), origin = waterline amidships.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")

const ZS := -3.2          # transom (top)
const ZB := 5.2           # stem head
const BEAM := 1.65        # max half beam
const T := 0.09           # planking thickness
const FLOOR := 0.44       # floorboards (Wren / horse / monkeys stand here)
const UA := 0.012         # interior starts (just inside the transom)
const UB := 0.80          # interior ends (foredeck bulkhead)
const MAST_Z := 1.3
const MAST_TOP := 6.5
const YARD_Y := 5.85
const SAIL_W := 4.1
const SAIL_H := 3.9
const SEAT := Vector3(0, FLOOR, -1.2)   # Wren sits on the aft thwart
const FACE_POS := Vector3(0, 1.86, 4.72)
const FACE_SCALE := 1.25

# hull rows (0 = keel .. 1 = gunwale) and the paint between them
const TH := [0.0, 0.1, 0.2, 0.3, 0.37, 0.44, 0.52, 0.63, 0.74, 0.85, 0.89, 1.0]
const NAVY := Color("2b3456")
const CREAM := Color("f4efe2")
const RED_A := Color("c4443a")
const RED_B := Color("b2372f")
const GOLD := Color("e8b44a")
const RAIL := Color("6b3f22")
const WOOD := Color("c89b62")
const WOOD_D := Color("b3854f")
const WOOD_L := Color("d9ad6e")
const RIB := Color("8a5a32")
const SPAR := Color("7a4a24")
const ROPE := Color("e2cf9c")
const BRASS := Color("e0b04a")


# ------------------------------------------------------------------ hull lines

static func half_beam(u: float) -> float:
	if u < 0.42:
		return BEAM * (0.66 + 0.34 * sin(PI * 0.5 * u / 0.42))
	var t := (u - 0.42) / 0.58
	return BEAM * pow(maxf(cos(PI * 0.5 * t), 0.0), 0.75)


static func keel_y(u: float) -> float:
	var s := smoothstep(0.55, 1.0, u)
	return -0.55 + 0.95 * pow(s, 1.6) + 0.32 * pow(maxf(0.0, 1.0 - u / 0.3), 2.0)


static func sheer_y(u: float) -> float:
	var s := smoothstep(0.5, 1.0, u)
	return 0.98 + 0.5 * pow(s, 1.8) + 0.25 * pow(maxf(0.0, 1.0 - u / 0.35), 2.0)


## A point on the hull skin. th 0 = keel, 1 = gunwale; side +1 port / -1 starboard;
## inset > 0 gives the inner skin.
static func hull_pt(u: float, th: float, side: float, inset: float = 0.0) -> Vector3:
	var hb := maxf(half_beam(u) - inset, 0.0)
	var a := th * PI * 0.5
	var k := keel_y(u) + inset
	var s := sheer_y(u)
	var x := hb * pow(sin(a), 0.55) * (0.93 + 0.07 * th * th) * side
	var y := k + (s - k) * (1.0 - cos(a))
	var z := lerpf(ZS, ZB, u)
	z -= 1.1 * pow(u, 7.0) * (1.0 - th)          # raked stem: the forefoot sweeps aft
	z += 0.45 * pow(1.0 - u, 6.0) * (1.0 - th)   # tucked transom
	return Vector3(x, y, z)


## Row parameter where the inner skin reaches height y.
static func th_at(u: float, y: float, inset: float = T) -> float:
	var k := keel_y(u) + inset
	var s := sheer_y(u)
	var q := clampf((y - k) / maxf(s - k, 0.01), 0.0, 1.0)
	return acos(1.0 - q) / (PI * 0.5)


static func u_of(z: float) -> float:
	return (z - ZS) / (ZB - ZS)


## Inner half-width at local (z, y).
static func inner_x(z: float, y: float) -> float:
	var u := u_of(z)
	return hull_pt(u, th_at(u, y), 1.0, T).x


# ------------------------------------------------------------------ mesh kit

## Smooth normals for a grid P[r][c], oriented away from (sgn 1) or toward
## (sgn -1) each ring's centre line.
static func _normals(P: Array, sgn: float) -> Array:
	var R := P.size()
	var C: int = (P[0] as Array).size()
	var N: Array = []
	for r in R:
		var row: Array = []
		var r0 := maxi(r - 1, 0)
		var r1 := mini(r + 1, R - 1)
		var cen := Vector3(0, 0, 0)
		for c in C:
			cen += P[r][c]
		cen /= float(C)
		cen.x = 0.0
		for c in C:
			var c0 := maxi(c - 1, 0)
			var c1 := mini(c + 1, C - 1)
			var dc: Vector3 = P[r][c1] - P[r][c0]
			var dr: Vector3 = P[r1][c] - P[r0][c]
			var n := dc.cross(dr)
			if n.length() < 1e-6:
				n = Vector3.ZERO
			else:
				n = n.normalized()
				var away: Vector3 = P[r][c] - cen
				if absf(away.x) > 1e-4 or absf(away.y) > 1e-4:
					if n.dot(away) * sgn < 0.0:
						n = -n
			row.append(n)
		N.append(row)
	# degenerate rings (the stem) borrow their neighbour's normals
	for r in R:
		for c in C:
			if (N[r][c] as Vector3) == Vector3.ZERO:
				var rr := r - 1 if r > 0 else r + 1
				N[r][c] = N[rr][c] if (N[rr][c] as Vector3) != Vector3.ZERO else Vector3.UP
	return N


## Emit a grid as quad bands between columns; cols[c] paints band c..c+1.
## Each band gets its own verts (hard paint lines) but shares smooth normals.
static func _grid(b: Dictionary, P: Array, N: Array, cols: Array) -> void:
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var cc: PackedColorArray = b["c"]
	var ii: PackedInt32Array = b["i"]
	var R := P.size()
	var C: int = (P[0] as Array).size()
	for c in C - 1:
		var base := v.size()
		var col: Color = cols[c]
		for r in R:
			v.append(P[r][c])
			n.append(N[r][c])
			cc.append(col)
			v.append(P[r][c + 1])
			n.append(N[r][c + 1])
			cc.append(col)
		for r in R - 1:
			var a := base + r * 2
			_tri_i(ii, v, n, a, a + 1, a + 3)
			_tri_i(ii, v, n, a, a + 3, a + 2)
	b["v"] = v
	b["n"] = n
	b["c"] = cc
	b["i"] = ii


static func _tri_i(ii: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, k0: int, k1: int, k2: int) -> void:
	var f := (v[k2] - v[k0]).cross(v[k1] - v[k0])
	if f.dot(n[k0] + n[k1] + n[k2]) < 0.0:
		ii.append_array([k0, k2, k1])
	else:
		ii.append_array([k0, k1, k2])


## Flat polygon (fan from its centroid) facing `nrm`.
static func _fan(b: Dictionary, pts: Array, nrm: Vector3, col: Color) -> void:
	var cen := Vector3.ZERO
	for p in pts:
		cen += p
	cen /= float(pts.size())
	for i in pts.size():
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[(i + 1) % pts.size()]
		var f := (p1 - cen).cross(p0 - cen)
		if f.dot(nrm) < 0.0:
			GM.tri(b, cen, p1, p0, col, nrm)
		else:
			GM.tri(b, cen, p0, p1, col, nrm)


static func _quad(b: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, col: Color) -> void:
	_fan(b, [p0, p1, p2, p3], nrm, col)


static func _box(b: Dictionary, size: Vector3, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO) -> void:
	GM.add(b, Toon.box_mesh(size), GM.xf(pos, rot_deg), col)


static func _cyl(b: Dictionary, r_top: float, r_bot: float, h: float, pos: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, seg: int = 10) -> void:
	GM.add(b, Toon.cyl_mesh(r_top, r_bot, h, seg), GM.xf(pos, rot_deg), col)


## A thin rod from a to b.
static func _rod(b: Dictionary, a: Vector3, c: Vector3, r: float, col: Color, seg: int = 6) -> void:
	var d := c - a
	var l := d.length()
	if l < 1e-4:
		return
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var xf := Transform3D(Basis(x, y, z), (a + c) * 0.5)
	GM.add(b, Toon.cyl_mesh(r, r, l, seg), xf, col)


# ------------------------------------------------------------------ build

## Builds the model under `boat`; returns the live parts boat.gd animates.
static func build(boat: Node3D) -> Dictionary:
	var hull := GM.begin()      # outlined: skin, rail, stem, thwarts, mast, props
	var inner := GM.begin()     # no outline: inner skin, floor, ribs, foredeck
	_hull_skin(hull)
	_transom(hull, inner)
	_rail(hull)
	_interior(inner)
	_fittings(hull, inner)
	var out := {}
	_lantern(boat, out, hull)
	out["pennant_mat"] = _pennant(boat, inner)
	var hm := GM.place(boat, GM.commit(hull), Vector3.ZERO)
	hm.name = "Hull"
	var im := GM.place(boat, GM.commit(inner), Vector3.ZERO, 0.0, false)
	im.name = "HullInside"
	# aft thwart: its own mesh so it can hide while a horse stands on the deck
	var th := GM.begin()
	var zt := -1.25
	var w := inner_x(zt, 0.8) * 2.0 + 0.02
	_box(th, Vector3(w, 0.09, 0.52), Vector3(0, 0.755, zt), WOOD_L)
	_box(th, Vector3(0.16, 0.34, 0.16), Vector3(0, 0.58, zt), WOOD_D)
	out["thwart"] = GM.place(boat, GM.commit(th), Vector3.ZERO)
	out["sail_node"] = _sail_rig(boat, out)
	out["rudder"] = _rudder(boat)
	var face := Node3D.new()
	face.name = "Figurehead"
	face.position = FACE_POS
	face.scale = Vector3.ONE * FACE_SCALE
	boat.add_child(face)
	CM.crankshaw_face(face)
	out["face"] = face
	var seat := Node3D.new()
	seat.name = "Seat"
	seat.position = SEAT
	boat.add_child(seat)
	out["seat"] = seat
	return out


static func _hull_skin(b: Dictionary) -> void:
	var rings := 34
	var S := TH.size() - 1
	var P: Array = []
	for r in rings:
		var u := float(r) / float(rings - 1)
		u = u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65   # denser at both ends
		var row: Array = []
		for c in 2 * S + 1:
			var side := -1.0 if c < S else 1.0
			var th: float = TH[absi(c - S)]
			row.append(hull_pt(u, th, side))
		P.append(row)
	var N := _normals(P, 1.0)
	var band := [NAVY, NAVY, NAVY, NAVY, NAVY, CREAM, RED_A, RED_B, RED_A, GOLD, CREAM]
	var cols: Array = []
	for c in 2 * S:
		var k := (S - 1 - c) if c < S else (c - S)
		cols.append(band[k])
	_grid(b, P, N, cols)
	# keel strip: a dark batten along the bottom and up the stem
	var kp: Array = []
	for r in 25:
		var u := float(r) / 24.0
		kp.append(hull_pt(u, 0.0, 1.0) + Vector3(0, -0.04, 0))
	for r in 7:
		var th := float(r + 1) / 7.0
		kp.append(hull_pt(1.0, th, 1.0) + Vector3(0, 0, 0.04))
	for i in kp.size() - 1:
		_rod(b, kp[i], kp[i + 1], 0.075, RAIL, 6)


static func _transom(hull: Dictionary, inner: Dictionary) -> void:
	# outer face: the ring at u = 0, painted in its bands with a gold border
	var S := TH.size() - 1
	var ring: Array = []
	for c in 2 * S + 1:
		var side := -1.0 if c < S else 1.0
		ring.append(hull_pt(0.0, TH[absi(c - S)], side))
	var r0: Vector3 = ring[0]
	var rs: Vector3 = ring[S]
	var r2: Vector3 = ring[2 * S]
	var nrm := (r0 - rs).cross(r2 - rs).normalized()
	if nrm.z > 0.0:
		nrm = -nrm
	_fan(hull, ring, nrm, RED_B)
	# a gold name board across the top of the transom
	var top_y: float = (ring[0] as Vector3).y
	var tz: float = (ring[0] as Vector3).z
	var hw: float = absf((ring[0] as Vector3).x) * 0.62
	_box(hull, Vector3(hw * 2.0, 0.2, 0.05), Vector3(0, top_y - 0.24, tz - 0.03), GOLD, Vector3(-12, 0, 0))
	# inner face, slightly forward, wood
	var ip: Array = []
	var thf := th_at(UA, FLOOR)
	for i in 6:
		var th := lerpf(1.0, thf, float(i) / 5.0)
		ip.append(hull_pt(UA, th, 1.0, T))
	for i in 6:
		var th := lerpf(thf, 1.0, float(i) / 5.0)
		ip.append(hull_pt(UA, th, -1.0, T))
	_fan(inner, ip, Vector3(0, 0, 1), WOOD_D)


static func _rail(b: Dictionary) -> void:
	# gunwale cap: a dark varnished rail riding the sheer, both sides + transom
	var n := 40
	for side in [1.0, -1.0]:
		var P: Array = []
		for r in n:
			var u := float(r) / float(n - 1)
			var o := hull_pt(u, 1.0, side)
			var i := hull_pt(u, 1.0, side, T + 0.03)
			var out := Vector3(side * 0.05, 0, 0)
			P.append([o + out + Vector3(0, -0.13, 0), o + out + Vector3(0, 0.07, 0), i + Vector3(0, 0.07, 0), i + Vector3(0, -0.06, 0)])
		var N: Array = []
		for r in n:
			var row: Array = []
			var d: Vector3 = (P[mini(r + 1, n - 1)][1] as Vector3) - (P[maxi(r - 1, 0)][1] as Vector3)
			var outn := Vector3(d.z, 0.0, -d.x).normalized()
			if outn.x * float(side) < 0.0:
				outn = -outn
			row.append(outn)
			row.append((outn + Vector3.UP).normalized())
			row.append((-outn + Vector3.UP).normalized())
			row.append(-outn)
			N.append(row)
		_grid(b, P, N, [RAIL, RAIL, RAIL])
	# across the transom
	var lt := hull_pt(0.0, 1.0, 1.0) + Vector3(0.05, 0, 0)
	var rt := hull_pt(0.0, 1.0, -1.0) + Vector3(-0.05, 0, 0)
	_box(b, Vector3(lt.x - rt.x, 0.2, 0.2), Vector3(0, lt.y - 0.03, lt.z + 0.06), RAIL)
	# stem post rising through the foredeck (the figurehead's plinth)
	var st := hull_pt(1.0, 1.0, 1.0)
	_cyl(b, 0.16, 0.2, 0.34, st + Vector3(0, 0.12, -0.12), RAIL, Vector3.ZERO, 10)


static func _interior(b: Dictionary) -> void:
	var rings := 26
	var cols_n := 6
	# inner skin from the floorboards up to the rail, both sides
	for side in [1.0, -1.0]:
		var P: Array = []
		for r in rings:
			var u := lerpf(UA, UB, float(r) / float(rings - 1))
			var thf := th_at(u, FLOOR - 0.02)
			var row: Array = []
			for c in cols_n:
				row.append(hull_pt(u, lerpf(thf, 1.0, float(c) / float(cols_n - 1)), side, T))
			P.append(row)
		var N := _normals(P, -1.0)
		_grid(b, P, N, [WOOD_D, WOOD, WOOD_D, WOOD, WOOD_D])
		# ribs: frames curving up the inside of the skin
		for k in 9:
			var zc := lerpf(-2.55, 3.1, float(k) / 8.0)
			var uc := u_of(zc)
			var RP: Array = []
			for dz in [-0.05, 0.05]:
				var uu: float = uc + dz / (ZB - ZS)
				var thf2 := th_at(uu, FLOOR)
				var row2: Array = []
				for c in 5:
					row2.append(hull_pt(uu, lerpf(thf2, 0.97, float(c) / 4.0), side, T + 0.035))
				RP.append(row2)
			_grid(b, RP, _normals(RP, -1.0), [RIB, RIB, RIB, RIB])
	# floorboards: planks running fore and aft
	var planks := 7
	var P2: Array = []
	for r in rings:
		var u := lerpf(UA, UB, float(r) / float(rings - 1))
		var hw := hull_pt(u, th_at(u, FLOOR), 1.0, T).x
		var z := hull_pt(u, th_at(u, FLOOR), 1.0, T).z
		var row: Array = []
		for c in planks + 1:
			row.append(Vector3(lerpf(-hw, hw, float(c) / float(planks)), FLOOR, z))
		P2.append(row)
	var N2: Array = []
	for r in rings:
		var row: Array = []
		for c in planks + 1:
			row.append(Vector3.UP)
		N2.append(row)
	var pc: Array = []
	for c in planks:
		pc.append(WOOD_L if c % 2 == 0 else WOOD)
	_grid(b, P2, N2, pc)
	# foredeck: a little planked deck over the bow, just under the rail
	var P3: Array = []
	var fr := 10
	for r in fr:
		var u := lerpf(UB - 0.01, 1.0, float(r) / float(fr - 1))
		var y := sheer_y(u) - 0.1
		var p := hull_pt(u, th_at(u, y), 1.0, T)
		P3.append([Vector3(-p.x, y, p.z), Vector3(0, y + 0.02, p.z), Vector3(p.x, y, p.z)])
	var N3: Array = []
	for r in fr:
		N3.append([Vector3.UP, Vector3.UP, Vector3.UP])
	_grid(b, P3, N3, [WOOD_L, WOOD])
	# bulkhead under the foredeck's aft edge
	var ub := UB - 0.01
	var yd := sheer_y(ub) - 0.1
	var bp: Array = []
	for i in 6:
		bp.append(hull_pt(ub, lerpf(th_at(ub, FLOOR), th_at(ub, yd), float(i) / 5.0), 1.0, T))
	for i in 6:
		bp.append(hull_pt(ub, lerpf(th_at(ub, yd), th_at(ub, FLOOR), float(i) / 5.0), -1.0, T))
	_fan(b, bp, Vector3(0, 0, -1), WOOD_D)


static func _fittings(hull: Dictionary, inner: Dictionary) -> void:
	# mast through a partner thwart
	var mz := MAST_Z
	var w := inner_x(mz, 0.78) * 2.0 + 0.02
	_box(hull, Vector3(w, 0.09, 0.46), Vector3(0, 0.755, mz), WOOD_L)
	_cyl(hull, 0.1, 0.13, MAST_TOP - FLOOR, Vector3(0, (MAST_TOP + FLOOR) * 0.5, mz), SPAR, Vector3.ZERO, 10)
	_cyl(hull, 0.2, 0.2, 0.08, Vector3(0, 0.82, mz), BRASS, Vector3.ZERO, 10)
	GM.add(hull, Toon.sphere_mesh(0.16, -1.0, 10, 6), GM.xf(Vector3(0, MAST_TOP + 0.08, mz)), BRASS)
	# rigging: forestay to the stem head, shrouds to each rail
	var top := Vector3(0, MAST_TOP - 0.25, mz)
	var stem := hull_pt(1.0, 1.0, 1.0) + Vector3(0, 0.25, -0.35)
	_rod(inner, top, stem, 0.022, Color("3a2a22"))
	for s in [1.0, -1.0]:
		var at := hull_pt(u_of(mz - 0.75), 1.0, s) + Vector3(0, 0.07, 0)
		_rod(inner, Vector3(0, MAST_TOP - 0.55, mz), at, 0.022, Color("3a2a22"))
		# chain plate
		_box(hull, Vector3(0.06, 0.28, 0.1), at + Vector3(0.04 * s, -0.1, 0), BRASS)
	# backstay to the transom quarters
	for s in [1.0, -1.0]:
		var aq := hull_pt(0.04, 1.0, s) + Vector3(0, 0.07, 0)
		_rod(inner, Vector3(0, MAST_TOP - 0.4, mz), aq, 0.018, Color("3a2a22"))
	# oarlocks on the rail + a pair of oars stowed along the thwarts
	for s in [1.0, -1.0]:
		var ol := hull_pt(u_of(-0.2), 1.0, s, T * 0.5) + Vector3(0, 0.07, 0)
		GM.add(hull, Toon.torus_mesh(0.06, 0.13), GM.xf(ol + Vector3(0, 0.12, 0), Vector3(90, 90, 0)), BRASS)
		var a := Vector3((inner_x(-2.0, 0.85) - 0.16) * s, 0.84, -2.0)
		var c := Vector3((inner_x(2.0, 0.85) - 0.2) * s, 0.84, 2.0)
		var obx: float = (inner_x(2.75, 0.85) - 0.22) * s
		_rod(hull, a, c, 0.045, WOOD_L, 8)
		_box(hull, Vector3(0.05, 0.22, 0.8), Vector3(obx, 0.84, 2.4), WOOD_L, Vector3(0, rad_to_deg(atan2(obx - c.x, 0.4)), 90))
	# barrel (port quarter) and a crate (starboard quarter)
	var bz := -2.35
	var bx := inner_x(bz, FLOOR + 0.3) - 0.36
	_cyl(hull, 0.26, 0.26, 0.62, Vector3(bx, FLOOR + 0.31, bz), Color("a8743f"), Vector3.ZERO, 12)
	_cyl(hull, 0.3, 0.3, 0.3, Vector3(bx, FLOOR + 0.31, bz), Color("b98450"), Vector3.ZERO, 12)
	for yy in [0.1, 0.52]:
		_cyl(hull, 0.285, 0.285, 0.05, Vector3(bx, FLOOR + yy, bz), Color("4a3a3a"), Vector3.ZERO, 12)
	var cx := -inner_x(bz, FLOOR + 0.25) + 0.36
	_box(hull, Vector3(0.5, 0.44, 0.5), Vector3(cx, FLOOR + 0.22, bz + 0.05), Color("d6a55c"), Vector3(0, 12, 0))
	_box(hull, Vector3(0.52, 0.06, 0.52), Vector3(cx, FLOOR + 0.3, bz + 0.05), Color("8a5a32"), Vector3(0, 12, 0))
	# coil of rope on the floor, forward
	for k in 3:
		GM.add(hull, Toon.torus_mesh(0.13, 0.3 - k * 0.03), GM.xf(Vector3(0.45, FLOOR + 0.05 + k * 0.08, 3.05)), ROPE)


static func _sail_rig(boat: Node3D, out: Dictionary) -> Node3D:
	var sn := Node3D.new()
	sn.name = "Sail"
	sn.position = Vector3(0, YARD_Y, MAST_Z + 0.16)
	boat.add_child(sn)
	var yb := GM.begin()
	_cyl(yb, 0.075, 0.075, SAIL_W + 0.5, Vector3.ZERO, SPAR, Vector3(0, 0, 90), 8)
	for s in [1.0, -1.0]:
		GM.add(yb, Toon.sphere_mesh(0.11, -1.0, 8, 5), GM.xf(Vector3(s * (SAIL_W * 0.5 + 0.27), 0, 0)), BRASS)
	# parrel: the yard's collar round the mast
	_cyl(yb, 0.1, 0.1, 0.22, Vector3(0, 0, -0.1), Color("3a2a22"), Vector3(90, 0, 0), 8)
	GM.place(sn, GM.commit(yb), Vector3.ZERO).name = "Yard"
	# the canvas: a subdivided sheet hanging under the yard, deformed in the shader
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 16
	var ny := 14
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			st.set_uv(Vector2(u, v))
			st.set_normal(Vector3.BACK)
			# the foot is cut with a gentle curve (roach), like a real square sail
			st.add_vertex(Vector3((u - 0.5) * SAIL_W, -v * SAIL_H, 0))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			var b2 := a + 1
			var c := a + nx + 1
			var d := c + 1
			st.add_index(a)
			st.add_index(b2)
			st.add_index(c)
			st.add_index(b2)
			st.add_index(d)
			st.add_index(c)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/boat_sail.gdshader")
	mat.set_shader_parameter("width", SAIL_W)
	mat.set_shader_parameter("height", SAIL_H)
	var mi := MeshInstance3D.new()
	mi.name = "Canvas"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = Vector3(0, -0.06, 0.02)
	mi.extra_cull_margin = 1.5
	sn.add_child(mi)
	out["sail_mat"] = mat
	out["canvas"] = mi
	return sn


static func _rudder(boat: Node3D) -> Node3D:
	var rn := Node3D.new()
	rn.name = "Rudder"
	var hinge := hull_pt(0.0, 1.0, 1.0)
	rn.position = Vector3(0, hinge.y + 0.05, ZS - 0.12)
	boat.add_child(rn)
	var b := GM.begin()
	# stock down the transom, a rounded blade aft, tiller forward over the rail
	_box(b, Vector3(0.12, 1.75, 0.16), Vector3(0, -0.85, 0), RAIL, Vector3(-16, 0, 0))
	_box(b, Vector3(0.09, 0.95, 0.58), Vector3(0, -1.62, -0.66), RAIL, Vector3(-16, 0, 0))
	_box(b, Vector3(0.1, 0.1, 0.6), Vector3(0, -1.16, -0.53), BRASS, Vector3(-16, 0, 0))
	_rod(b, Vector3(0, 0.08, 0.0), Vector3(0, 0.0, 1.05), 0.05, WOOD_L, 8)
	GM.add(b, Toon.sphere_mesh(0.07, -1.0, 8, 5), GM.xf(Vector3(0, 0.0, 1.08)), BRASS)
	GM.place(rn, GM.commit(b), Vector3.ZERO)
	return rn


static func _lantern(boat: Node3D, out: Dictionary, b: Dictionary) -> void:
	var base := hull_pt(0.035, 1.0, 1.0, T * 0.5) + Vector3(0, 0.07, 0)
	_cyl(b, 0.045, 0.055, 1.1, base + Vector3(0, 0.55, 0), SPAR, Vector3.ZERO, 6)
	_rod(b, base + Vector3(0, 1.05, 0), base + Vector3(0, 1.05, -0.42), 0.035, SPAR)
	var lp := base + Vector3(0, 0.72, -0.42)
	_cyl(b, 0.04, 0.17, 0.14, lp + Vector3(0, 0.25, 0), Color("3a3a4a"), Vector3.ZERO, 8)
	_cyl(b, 0.15, 0.15, 0.06, lp + Vector3(0, -0.2, 0), Color("3a3a4a"), Vector3.ZERO, 8)
	for k in 4:
		var a := k * PI * 0.5 + PI * 0.25
		_cyl(b, 0.018, 0.018, 0.38, lp + Vector3(cos(a) * 0.13, 0.0, sin(a) * 0.13), Color("3a3a4a"), Vector3.ZERO, 4)
	_rod(b, lp + Vector3(0, 0.32, 0), base + Vector3(0, 1.05, -0.42), 0.012, Color("3a3a4a"), 4)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("ffd88a")
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.emission_enabled = true
	gm.emission = Color("ffb84a")
	gm.emission_energy_multiplier = 0.0
	var glass := MeshInstance3D.new()
	glass.name = "LanternGlass"
	glass.mesh = Toon.cyl_mesh(0.11, 0.11, 0.34, 8)
	glass.material_override = gm
	glass.position = lp
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boat.add_child(glass)
	var light := OmniLight3D.new()
	light.name = "LanternLight"
	light.light_color = Color("ffc070")
	light.omni_range = 8.5
	light.light_energy = 0.0
	light.shadow_enabled = false
	light.position = lp + Vector3(0, 0.0, 0.25)
	light.visible = false
	boat.add_child(light)
	out["lantern_mat"] = gm
	out["lantern_light"] = light


static func _pennant(boat: Node3D, b: Dictionary) -> ShaderMaterial:
	var fp := Vector3(0, MAST_TOP + 0.1, MAST_Z)
	var f := Toon.wind_flag(boat, fp, 0.55, GOLD, 1.5)
	f.name = "Pennant"
	# keep only the cloth: the staff is short, bake it with the boat's colours
	for ch in f.get_children():
		if ch is MeshInstance3D and not ((ch as MeshInstance3D).material_override is ShaderMaterial):
			ch.queue_free()
	# Old Rudder's own rook pennant (black, gold edge, tiny gold rook)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://scripts/boat_pennant.gdshader")
	pm.set_shader_parameter("length_m", 1.5)
	for ch in f.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is ShaderMaterial:
			(ch as MeshInstance3D).material_override = pm
	_cyl(b, 0.03, 0.04, 0.6, fp + Vector3(0, 0.3, 0), SPAR, Vector3.ZERO, 6)
	GM.add(b, Toon.sphere_mesh(0.07, -1.0, 8, 5), GM.xf(fp + Vector3(0, 0.62, 0)), BRASS)
	return pm
