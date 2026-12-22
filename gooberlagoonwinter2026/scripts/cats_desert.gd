extends RefCounted
## "Cats of various sizes": the DESERT half (east of the river), built into
## the island node (cats_island.gd) by its staged build steps.
##   ground()     the dune height field (the island blends it with the jungle)
##   pyramid()    the great step pyramid: 8 tiers, a grand stair up the west
##                face, a tomb inside (corridor from the north door, a tall
##                chamber with a dais, columns, a ramp up to a gallery and a
##                passage out onto the second terrace), torches, carvings
##   monuments()  two sphinx cats, obelisks, a colonnade court with a gate,
##                a climbable mesa, scattered sandstone ruins
##   crossings()  the stone bridge, the stepping stones + reed boats, the
##                fallen giant tree, reed boats along the banks
##   flora()      MultiMesh date palms, reeds, lily pads, dry shrubs, dune
##                mounds and rocks; the jungle-meets-sand seam in the south
##   finish()     every torch flame in one mesh + one glow mesh (no lights)
## Static geometry is Toon boxes (GfxMesh.bake_direct merges them, with LODs)
## or merged builders. The tomb's inside ignores the pyramid's own shadow
## (its own materials), so it reads clearly from the couch.
## All coordinates are island-local (north = -z, east = +x).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")

const PY := 2.3                  # plaza / tomb floor height (the island's G + 0.3)
const PYR := Vector2(80, 12)     # pyramid centre
const PYR_W := 56.0              # base width
const TIER_H := 3.6
const TIERS := 8
const INSET := 3.5               # each tier steps in this much per side
const HOLE := 10.0               # chamber half width (tiers 0-2 are hollow)
const STAIR_X0 := 38.0           # the grand stair starts here (west of the base)
const COURT := Vector2(60, -62)  # colonnade court
const MESA := Vector2(102, -60)
const OASIS := Vector2(10, 76)   # (= cats_island.gd OASIS, OASIS_R, RIVER_W)
const OASIS_R := 14.0
const RIVER_W := 8.0
const GATE := Vector2(3, 104)    # the sand-swallowed jungle gate in the south
const LOUNGE := Vector2(66, 72)  # the colossal cat's spot by the pyramid
const SPHINXES := [[Vector2(31, -5), -PI * 0.5], [Vector2(31, 29), -PI * 0.5]]
const OBELISKS := [[Vector2(70, -24), 11.0], [Vector2(90, -24), 11.0], [Vector2(60, -62), 17.0], [Vector2(32, 62), 13.0], [Vector2(46, -96), 9.0]]
## kept clear of trees, ruins and cat yards: [centre, half extents (Vector2) or radius]
const RESERVED := [
	[Vector2(73, 8), Vector2(38, 37)],     # pyramid + plaza + stair + door
	[Vector2(29, 12), Vector2(10, 27)],    # sphinx avenue
	[Vector2(60, -62), Vector2(25, 15)],   # colonnade court
	[Vector2(102, -60), 15.0],             # mesa
	[Vector2(10, 76), 22.0],               # oasis
	[Vector2(3, 104), 9.0],                # jungle gate
	[Vector2(32, 62), 4.0],
	[Vector2(46, -96), 4.0],
]

const STONE := Color("ecd3a0")
const STONE2 := Color("dcbb84")
const STONE3 := Color("c99f66")
const SANDY := Color("f3d59c")
const GOLD := Color("ffcc33")
const LAPIS := Color("3f6fd8")
const TERRA := Color("d0573e")
const TEAL := Color("2fb5a0")
const BROWN := Color("6b4a2e")
const INK := Color(0.10, 0.07, 0.13)
const MOSS := Color("6db04a")
const GREY := Color("b9b2a2")
const BARK := Color("7a5a3c")
const STRAW := Color("e6c66a")
const STRAW2 := Color("c9a548")
const IN_WALL := Color("e9cf9c")
const IN_WALL2 := Color("d9b77f")
const IN_FLOOR := Color("d8b47a")
const IN_FLOOR2 := Color("c79f62")
const NIGHT := Color("26357a")

static var _in_mats := {}
static var _flame_mat: ShaderMaterial
static var _glow_mat: ShaderMaterial


# ====================================================================== shape queries

## Same centre line as cats_island.gd river_x().
static func river_x(z: float) -> float:
	return 4.0 + 9.0 * sin(0.022 * z + 0.6)


static func _rect_k(x: float, z: float, c: Vector2, h: Vector2, f: float) -> float:
	var d := maxf(absf(x - c.x) - h.x, absf(z - c.y) - h.y)
	return 1.0 - smoothstep(0.0, f, d)


## 1 on the flat paved plazas.
static func flat_k(x: float, z: float) -> float:
	var k := _rect_k(x, z, Vector2(73, 8), Vector2(38, 36), 8.0)
	k = maxf(k, _rect_k(x, z, Vector2(29, 12), Vector2(10, 26), 6.0))
	k = maxf(k, _rect_k(x, z, COURT, Vector2(24, 14), 6.0))
	return k


static func paved(x: float, z: float) -> bool:
	return _rect_k(x, z, Vector2(73, 8), Vector2(38, 36), 0.5) > 0.5 or _rect_k(x, z, Vector2(29, 12), Vector2(10, 26), 0.5) > 0.5 or _rect_k(x, z, COURT, Vector2(24, 14), 0.5) > 0.5


## Dune height (wd = distance to the river's edge: the banks stay low and green).
static func ground(x: float, z: float, wd: float) -> float:
	var du := 0.5 + 0.5 * sin(0.055 * x + 0.8 * sin(0.04 * z) + 0.3)
	var du2 := 0.5 + 0.5 * sin(0.09 * z - 0.035 * x + 1.1)
	var dune := 3.0 * du * du * du2 + 0.5 * sin(0.17 * x + 0.11 * z) + 0.5
	dune *= smoothstep(3.0, 16.0, wd)
	return PY + dune * (1.0 - flat_k(x, z))


## Island-local point from a pyramid-local offset (y from the plaza).
static func pyr_local(off: Vector3) -> Vector3:
	return Vector3(PYR.x + off.x, PY + off.y, PYR.y + off.z)


## Outdoor cats keep off the pyramid, its stair and its door.
static func in_pyramid(p: Vector2, pad: float) -> bool:
	var l := p - PYR
	var hw := PYR_W * 0.5 + pad
	if absf(l.x) < hw and absf(l.y) < hw:
		return true
	if p.x > STAIR_X0 - 0.8 - pad and p.x < PYR.x and absf(l.y) < 3.6 + pad:
		return true
	return absf(l.x) < 8.0 + pad and l.y > -33.0 - pad and l.y < 0.0


## Tomb cats stay in the chamber (off the ramp along the east wall).
static func in_chamber(p: Vector2, pad: float) -> bool:
	var l := p - PYR
	return l.x > -HOLE + pad and l.x < 6.6 - pad and absf(l.y) < HOLE - pad


static func in_corridor(p: Vector2) -> bool:
	var l := p - PYR
	return absf(l.x) < 1.6 and l.y > -28.0 and l.y < -10.5


## The bridge / crossing ends (kept clear).
static func crossing_ends() -> Array:
	var rs := river_x(-58.0)
	return [Vector2(-8, 12), Vector2(30, 12), Vector2(rs - 12.0, -58), Vector2(rs + 12.0, -58), Vector2(-21, -104), Vector2(9, -96)]


# ====================================================================== helpers

static func _col_box(isle, size: Vector3, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = xf
	isle._ruins.add_child(cs)


static func _col_cyl(isle, r: float, hh: float, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = hh
	cs.shape = sh
	cs.position = pos
	isle._ruins.add_child(cs)


## A Toon box (merged later) with a matching collider.
static func _box(isle, size: Vector3, pos: Vector3, rot_y: float, col: Color, collide: bool = true, ink: bool = true) -> void:
	Toon.box(isle, size, col, pos, Vector3(0, rad_to_deg(rot_y), 0), ink)
	if collide:
		_col_box(isle, size, Transform3D(Basis(Vector3.UP, rot_y), pos))


## A walkable slab from a to b (centre line of its top surface).
static func _ramp(isle, a: Vector3, b: Vector3, width: float, col: Color, thick: float = 0.8) -> void:
	var d := b - a
	var flat := Vector3(d.x, 0, d.z)
	var yaw := atan2(flat.x, flat.z)
	var pitch := atan2(d.y, flat.length())
	var bs := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	var size := Vector3(width, thick, d.length())
	var c := (a + b) * 0.5 - bs.y * thick * 0.5
	var mi := Toon.box(isle, size, col, Vector3.ZERO)
	mi.transform = Transform3D(bs, c)
	_col_box(isle, size, Transform3D(bs, c))


## Plain quad o, o+u, o+u+v, o+v facing u x v.
static func _rect(b: Dictionary, o: Vector3, u: Vector3, v: Vector3, col: Color) -> void:
	GM.quad(b, o, o + v, o + u + v, o + u, col)


static func in_mat(ink: bool) -> StandardMaterial3D:
	if _in_mats.has(ink):
		return _in_mats[ink]
	var m: StandardMaterial3D = GM.vmat(ink).duplicate()
	m.disable_receive_shadows = true
	_in_mats[ink] = m
	return m


# ------------------------------------------------------------------ carvings

static func _gd(b: Dictionary, xf: Transform3D, x: float, y: float, rx: float, ry: float, col: Color, z: float = 0.02) -> void:
	var t := Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(rx, 0.02, ry)), Vector3(x, y, z))
	GM.add(b, Toon.cyl_mesh(1.0, 1.0, 1.0, 10), xf * t, col)


static func _gb(b: Dictionary, xf: Transform3D, x: float, y: float, w: float, h: float, rot_deg: float, col: Color, z: float = 0.02) -> void:
	var t := Transform3D(Basis(Vector3.BACK, deg_to_rad(rot_deg)) * Basis.from_scale(Vector3(w, h, 0.03)), Vector3(x, y, z))
	GM.add(b, Toon.box_mesh(Vector3.ONE), xf * t, col)


## One carved picture-sign (original little pictures: a cat face, an eye, a
## fish, a sun, a wave, a paw, a ball of yarn). xf: panel centre, x right,
## y up, z out of the wall. s: size (m).
static func glyph(b: Dictionary, xf: Transform3D, kind: int, s: float, col: Color, col2: Color) -> void:
	var x := xf * Transform3D(Basis.from_scale(Vector3(s, s, 1.0)), Vector3.ZERO)
	match kind % 7:
		0:
			_gd(b, x, 0.0, -0.03, 0.2, 0.18, col)
			_gb(b, x, -0.13, 0.13, 0.13, 0.13, 45.0, col)
			_gb(b, x, 0.13, 0.13, 0.13, 0.13, 45.0, col)
			_gd(b, x, -0.075, 0.0, 0.035, 0.045, col2, 0.04)
			_gd(b, x, 0.075, 0.0, 0.035, 0.045, col2, 0.04)
		1:
			_gd(b, x, 0.0, 0.03, 0.25, 0.11, col)
			_gd(b, x, 0.0, 0.03, 0.075, 0.075, col2, 0.04)
			_gb(b, x, -0.07, -0.13, 0.045, 0.17, 18.0, col)
		2:
			_gd(b, x, -0.03, 0.0, 0.2, 0.1, col)
			_gb(b, x, 0.21, 0.0, 0.13, 0.13, 45.0, col)
			_gd(b, x, -0.13, 0.025, 0.028, 0.028, col2, 0.04)
		3:
			_gd(b, x, 0.0, 0.0, 0.13, 0.13, col2)
			for k in 8:
				var a := TAU * k / 8.0
				_gb(b, x, cos(a) * 0.21, sin(a) * 0.21, 0.04, 0.09, rad_to_deg(a) - 90.0, col)
		4:
			_gb(b, x, -0.14, 0.0, 0.05, 0.22, 35.0, col)
			_gb(b, x, 0.0, 0.0, 0.05, 0.22, -35.0, col)
			_gb(b, x, 0.14, 0.0, 0.05, 0.22, 35.0, col)
			_gb(b, x, 0.0, -0.17, 0.4, 0.035, 0.0, col2)
		5:
			_gd(b, x, 0.0, -0.07, 0.12, 0.1, col)
			for t in [Vector2(-0.12, 0.06), Vector2(-0.045, 0.13), Vector2(0.045, 0.13), Vector2(0.12, 0.06)]:
				_gd(b, x, t.x, t.y, 0.045, 0.05, col)
		6:
			_gd(b, x, 0.0, 0.02, 0.16, 0.16, col)
			_gb(b, x, 0.0, 0.02, 0.3, 0.025, 30.0, col2, 0.04)
			_gb(b, x, 0.0, 0.02, 0.3, 0.025, -30.0, col2, 0.04)
			_gb(b, x, 0.19, -0.15, 0.18, 0.025, -20.0, col)


## A painted band of carvings along a wall: o = band start (bottom), u = unit
## along the wall, n = unit out of the wall.
static func frieze(b: Dictionary, o: Vector3, u: Vector3, n: Vector3, length: float, hh: float, seed_v: int, bg: Color = Color(0, 0, 0, 0)) -> void:
	if n.cross(u).y < 0.0:
		o += u * length
		u = -u
	var up := n.cross(u).normalized()
	if bg.a > 0.0:
		var ru := u * length
		var rv := up * hh
		if ru.cross(rv).dot(n) < 0.0:
			_rect(b, o + ru + n * 0.01, -ru, rv, bg)
		else:
			_rect(b, o + n * 0.01, ru, rv, bg)
	var cols := [BROWN, LAPIS, TERRA, TEAL, BROWN]
	var step := hh * 0.9
	var cnt := int(floor(length / step))
	var pad := (length - cnt * step) * 0.5
	var basis := Basis(u, up, n)
	for k in cnt:
		var kind := (k * 3 + seed_v) % 7
		var c: Color = cols[(k + seed_v) % cols.size()]
		var p := o + u * (pad + step * (k + 0.5)) + up * hh * 0.5 + n * 0.012
		glyph(b, Transform3D(basis, p), kind, hh * 1.25, c, GOLD if c != TERRA else BROWN)


# ====================================================================== the pyramid

static func pyramid(isle) -> void:
	var B := Vector3(PYR.x, PY, PYR.y)
	# --- the tiers (0-2 hollow round the chamber; the door corridor, the upper passage)
	for k in TIERS:
		var hw := PYR_W * 0.5 - INSET * k
		var y0 := TIER_H * k
		var col: Color = STONE if k % 2 == 0 else STONE2
		var boxes: Array = []   # [centre x, centre z, half x, half z]
		if k == 0:
			boxes = [[0.0, (HOLE + hw) * 0.5, hw, (hw - HOLE) * 0.5],
				[-(2.0 + hw) * 0.5, -(HOLE + hw) * 0.5, (hw - 2.0) * 0.5, (hw - HOLE) * 0.5],
				[(2.0 + hw) * 0.5, -(HOLE + hw) * 0.5, (hw - 2.0) * 0.5, (hw - HOLE) * 0.5],
				[-(HOLE + hw) * 0.5, 0.0, (hw - HOLE) * 0.5, HOLE], [(HOLE + hw) * 0.5, 0.0, (hw - HOLE) * 0.5, HOLE]]
		elif k == 1:
			boxes = [[0.0, (HOLE + hw) * 0.5, hw, (hw - HOLE) * 0.5], [0.0, -(HOLE + hw) * 0.5, hw, (hw - HOLE) * 0.5],
				[-(HOLE + hw) * 0.5, 0.0, (hw - HOLE) * 0.5, HOLE], [(HOLE + hw) * 0.5, 0.0, (hw - HOLE) * 0.5, HOLE]]
		elif k == 2:
			boxes = [[-(1.75 + hw) * 0.5, (HOLE + hw) * 0.5, (hw - 1.75) * 0.5, (hw - HOLE) * 0.5],
				[(1.75 + hw) * 0.5, (HOLE + hw) * 0.5, (hw - 1.75) * 0.5, (hw - HOLE) * 0.5],
				[0.0, -(HOLE + hw) * 0.5, hw, (hw - HOLE) * 0.5],
				[-(HOLE + hw) * 0.5, 0.0, (hw - HOLE) * 0.5, HOLE], [(HOLE + hw) * 0.5, 0.0, (hw - HOLE) * 0.5, HOLE]]
		else:
			boxes = [[0.0, 0.0, hw, hw]]
		for bx in boxes:
			_box(isle, Vector3(float(bx[2]) * 2.0, TIER_H, float(bx[3]) * 2.0), B + Vector3(float(bx[0]), y0 + TIER_H * 0.5, float(bx[1])), 0.0, col)
		# a pale coping band round each terrace edge, and a carved frieze on the base
		var cw := INSET + 0.25
		for s in [-1.0, 1.0]:
			Toon.box(isle, Vector3(hw * 2.0 + 0.2, 0.22, cw), STONE.lightened(0.18), B + Vector3(0, y0 + TIER_H - 0.06, s * (hw - cw * 0.5 + 0.1)), Vector3.ZERO, false)
			Toon.box(isle, Vector3(cw, 0.22, hw * 2.0 - cw * 2.0 + 0.2), STONE.lightened(0.18), B + Vector3(s * (hw - cw * 0.5 + 0.1), y0 + TIER_H - 0.06, 0), Vector3.ZERO, false)
	# --- the grand stair up the west face (visual steps; one walkable slope)
	var x1 := PYR.x - (PYR_W * 0.5 - INSET * (TIERS - 1))
	var top_y := TIER_H * TIERS
	var n := 64
	var rise := top_y / n
	var run := (x1 - STAIR_X0) / n
	for i in n:
		var ty := rise * (i + 1)
		Toon.box(isle, Vector3(run + 0.02, ty, 7.0), STONE2 if i % 2 == 0 else STONE2.darkened(0.04), Vector3(STAIR_X0 + run * (i + 0.5), PY + ty * 0.5, PYR.y), Vector3.ZERO, i % 8 == 0)
	_col_ramp(isle, Vector3(STAIR_X0 - run, PY, PYR.y), Vector3(x1 - run, PY + top_y, PYR.y), 7.0, 1.0)
	_col_box(isle, Vector3(1.4, 0.6, 7.0), Transform3D(Basis(), Vector3(x1 - 0.6, PY + top_y - 0.3, PYR.y)))
	var ang := rad_to_deg(atan2(top_y, x1 - STAIR_X0))
	var blen := Vector2(x1 - STAIR_X0, top_y).length()
	for s in [-1.0, 1.0]:
		Toon.box(isle, Vector3(blen, 0.9, 0.8), STONE3, Vector3((STAIR_X0 + x1) * 0.5, PY + top_y * 0.5 + 0.55, PYR.y + s * 3.9), Vector3(0, 0, ang))
		_cat_head(isle, Vector3(STAIR_X0 - 0.4, PY, PYR.y + s * 3.9), 0.75, STONE3)
	isle.obstacles.append([Vector2(STAIR_X0 + 6.0, PYR.y), 4.6])
	# --- the shrine on top: pillars, a roof, a golden pyramidion, a golden cat
	var top := B + Vector3(0, top_y, 0)
	for p in [Vector3(-2.4, 0, -2.4), Vector3(2.4, 0, -2.4), Vector3(-2.4, 0, 2.4), Vector3(2.4, 0, 2.4)]:
		Toon.cyl(isle, 0.32, 0.36, 2.8, STONE, top + p + Vector3(0, 1.4, 0), Vector3.ZERO, true, 10)
		_col_cyl(isle, 0.36, 2.8, top + p + Vector3(0, 1.4, 0))
	_box(isle, Vector3(6.2, 0.5, 6.2), top + Vector3(0, 3.05, 0), 0.0, STONE2)
	var pb := GM.begin()
	CM.cyl(pb, 0.0, 2.2, 2.0, GOLD, Vector3(0, 4.3, 0), Vector3(0, 45, 0), 4)
	_gold_cat(pb, Vector3(0, 0, 0.6), 1.0, PI)
	var gm := CM.commit(isle, pb, "body", "PyramidTop")
	gm.position = top
	_col_box(isle, Vector3(1.2, 1.6, 1.4), Transform3D(Basis(), top + Vector3(0, 0.8, 0.6)))
	isle.perches_d.append([top + Vector3(1.6, 0.0, -1.6), "pyramid_top"])
	isle.perches_d.append([B + Vector3(22.7, TIER_H * 2.0, -22.7), "terrace"])
	isle.perches_d.append([B + Vector3(-15.8, TIER_H * 4.0, -13.0), "terrace"])
	isle.perches_d.append([B + Vector3(13.0, TIER_H * 3.0, 19.3), "terrace"])
	_door(isle, B)
	_tomb(isle, B)


## The tomb door on the north face: two pylons, a lintel with a cat face,
## torches, and two plinths for the guard cats.
static func _door(isle, B: Vector3) -> void:
	var z := -PYR_W * 0.5 - 0.6
	for s in [-1.0, 1.0]:
		_box(isle, Vector3(2.4, 6.4, 1.8), B + Vector3(s * 3.4, 3.2, z), 0.0, STONE2)
		Toon.box(isle, Vector3(2.7, 0.5, 2.1), STONE.lightened(0.1), B + Vector3(s * 3.4, 6.55, z), Vector3.ZERO)
		isle.flames.append(B + Vector3(s * 3.4, 7.25, z))
		_box(isle, Vector3(2.2, 1.2, 2.2), B + Vector3(s * 6.0, 0.6, -31.0), 0.0, STONE3)
	_box(isle, Vector3(9.2, 1.4, 2.0), B + Vector3(0, TIER_H + 0.7, z), 0.0, STONE)
	var fb := GM.begin()
	var fx := Transform3D(Basis(), B + Vector3(0, TIER_H + 0.7, z - 1.02))
	fx.basis = Basis(Vector3.UP, PI)
	glyph(fb, fx, 0, 2.6, LAPIS, GOLD)
	for s in [-1.0, 1.0]:
		var side := Transform3D(Basis(Vector3.UP, PI), B + Vector3(s * 3.4, 3.6, z - 0.92))
		for k in 4:
			glyph(fb, side.translated(Vector3(0, -1.9 + k * 1.15, 0)), k * 2 + (1 if s > 0 else 0), 0.95, [BROWN, LAPIS, TERRA, TEAL][k], GOLD)
	CM.commit(isle, fb, "noline", "DoorCarvings")


## Inside: lining (floor tiles, carved walls, a starry ceiling), the dais and
## its cat bed, the golden idol, columns, the ramp, the gallery, treasure.
static func _tomb(isle, B: Vector3) -> void:
	var lb := GM.begin()     # walls / floors / ceilings (no ink)
	var pb := GM.begin()     # props (ink)
	var e := 0.05
	var H := TIER_H * 3.0
	# floor tiles: chamber, corridor, passage
	for ix in 10:
		for iz in 10:
			var c: Color = IN_FLOOR if (ix + iz) % 2 == 0 else IN_FLOOR2
			_rect(lb, B + Vector3(-HOLE + ix * 2.0, 0.02, -HOLE + iz * 2.0), Vector3(0, 0, 2.0), Vector3(2.0, 0, 0), c)
	for iz in 9:
		_rect(lb, B + Vector3(-2.0, 0.02, -28.0 + iz * 2.0), Vector3(0, 0, 2.0), Vector3(4.0, 0, 0), IN_FLOOR if iz % 2 == 0 else IN_FLOOR2)
	for iz in 5:
		_rect(lb, B + Vector3(-1.75, TIER_H * 2.0 + 0.02, HOLE + iz * 2.2), Vector3(0, 0, 2.2), Vector3(3.5, 0, 0), IN_FLOOR if iz % 2 == 0 else IN_FLOOR2)
	# chamber walls (with the door and the passage openings)
	var rects_n := [[-HOLE, -2.0, 0.0, H], [2.0, HOLE, 0.0, H], [-2.0, 2.0, TIER_H, H]]
	for r in rects_n:
		_rect(lb, B + Vector3(r[0], r[2], -HOLE + e), Vector3(float(r[1]) - float(r[0]), 0, 0), Vector3(0, float(r[3]) - float(r[2]), 0), IN_WALL)
	var rects_s := [[-HOLE, -1.75, 0.0, H], [1.75, HOLE, 0.0, H], [-1.75, 1.75, 0.0, TIER_H * 2.0]]
	for r in rects_s:
		_rect(lb, B + Vector3(r[1], r[2], HOLE - e), Vector3(float(r[0]) - float(r[1]), 0, 0), Vector3(0, float(r[3]) - float(r[2]), 0), IN_WALL)
	_rect(lb, B + Vector3(-HOLE + e, 0, HOLE), Vector3(0, 0, -HOLE * 2.0), Vector3(0, H, 0), IN_WALL2)
	_rect(lb, B + Vector3(HOLE - e, 0, -HOLE), Vector3(0, 0, HOLE * 2.0), Vector3(0, H, 0), IN_WALL2)
	# starry ceiling
	_rect(lb, B + Vector3(-HOLE, H - e, -HOLE), Vector3(HOLE * 2.0, 0, 0), Vector3(0, 0, HOLE * 2.0), NIGHT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var down := Basis(Vector3.RIGHT, PI * 0.5)
	for k in 46:
		var sp := B + Vector3(rng.randf_range(-9.4, 9.4), H - e - 0.01, rng.randf_range(-9.4, 9.4))
		var r := rng.randf_range(0.06, 0.13)
		_gd(lb, Transform3D(down, sp), 0.0, 0.0, r, r, GOLD, 0.0)
	# corridor + passage walls and ceilings
	_rect(lb, B + Vector3(-2.0 + e, 0, -10.0), Vector3(0, 0, -18.0), Vector3(0, TIER_H, 0), IN_WALL2)
	_rect(lb, B + Vector3(2.0 - e, 0, -28.0), Vector3(0, 0, 18.0), Vector3(0, TIER_H, 0), IN_WALL2)
	_rect(lb, B + Vector3(-2.0, TIER_H - e, -28.0), Vector3(4.0, 0, 0), Vector3(0, 0, 18.0), NIGHT)
	var y2 := TIER_H * 2.0
	_rect(lb, B + Vector3(-1.75 + e, y2, 21.0), Vector3(0, 0, -11.0), Vector3(0, TIER_H, 0), IN_WALL2)
	_rect(lb, B + Vector3(1.75 - e, y2, 10.0), Vector3(0, 0, 11.0), Vector3(0, TIER_H, 0), IN_WALL2)
	_rect(lb, B + Vector3(-1.75, H - e, 10.0), Vector3(3.5, 0, 0), Vector3(0, 0, 11.0), NIGHT)
	# carved friezes: two bands round the chamber, one down each corridor wall
	var band := Color("f4e2b8")
	frieze(lb, B + Vector3(-HOLE, 1.7, -HOLE + e), Vector3.RIGHT, Vector3.BACK, 8.0, 1.1, 1, band)
	frieze(lb, B + Vector3(2.0, 1.7, -HOLE + e), Vector3.RIGHT, Vector3.BACK, 8.0, 1.1, 2, band)
	frieze(lb, B + Vector3(HOLE, 1.7, HOLE - e), Vector3.LEFT, Vector3.FORWARD, 8.25, 1.1, 3, band)
	frieze(lb, B + Vector3(-1.75, 1.7, HOLE - e), Vector3.LEFT, Vector3.FORWARD, 8.25, 1.1, 4, band)
	frieze(lb, B + Vector3(-HOLE + e, 1.7, HOLE), Vector3.FORWARD, Vector3.RIGHT, 20.0, 1.1, 5, band)
	frieze(lb, B + Vector3(HOLE - e, 4.6, -HOLE), Vector3.BACK, Vector3.LEFT, 20.0, 1.1, 6, band)
	frieze(lb, B + Vector3(-HOLE, 8.4, -HOLE + e), Vector3.RIGHT, Vector3.BACK, 20.0, 1.0, 0, band)
	frieze(lb, B + Vector3(-HOLE + e, 8.4, HOLE), Vector3.FORWARD, Vector3.RIGHT, 20.0, 1.0, 2, band)
	frieze(lb, B + Vector3(HOLE - e, 8.4, -HOLE), Vector3.BACK, Vector3.LEFT, 20.0, 1.0, 4, band)
	frieze(lb, B + Vector3(-2.0 + e, 1.5, -10.0), Vector3.FORWARD, Vector3.RIGHT, 18.0, 1.0, 3, band)
	frieze(lb, B + Vector3(2.0 - e, 1.5, -28.0), Vector3.BACK, Vector3.LEFT, 18.0, 1.0, 5, band)
	# --- the dais, its cat bed and the golden idol
	var dc := Vector3(-1.0, 0, -1.0)
	CM.box(pb, Vector3(7.4, 0.4, 7.4), STONE3, B + dc + Vector3(0, 0.2, 0))
	CM.box(pb, Vector3(6.0, 0.4, 6.0), STONE2, B + dc + Vector3(0, 0.6, 0))
	_col_box(isle, Vector3(7.4, 0.4, 7.4), Transform3D(Basis(), B + dc + Vector3(0, 0.2, 0)))
	_col_box(isle, Vector3(6.0, 0.4, 6.0), Transform3D(Basis(), B + dc + Vector3(0, 0.6, 0)))
	CM.ball(pb, 1.0, Color("8b5cf6"), B + dc + Vector3(0, 0.86, 0), Vector3(1.5, 0.16, 1.15))
	CM.torus(pb, 1.1, 1.55, GOLD, B + dc + Vector3(0, 0.88, 0), Vector3.ZERO, Vector3(1.0, 0.6, 0.78))
	_gold_cat(pb, B + dc + Vector3(0, 0.8, 2.3), 1.3, PI)
	_col_box(isle, Vector3(1.6, 2.2, 1.6), Transform3D(Basis(), B + dc + Vector3(0, 1.9, 2.3)))
	isle.obstacles.append([PYR + Vector2(dc.x, dc.z), 4.2])
	# --- columns
	for cp in [Vector2(-6.5, -6.5), Vector2(-6.5, 5.0), Vector2(3.2, -6.8), Vector2(3.2, 5.0)]:
		_column(pb, B + Vector3(cp.x, 0, cp.y), H, false)
		_col_cyl(isle, 0.9, H, B + Vector3(cp.x, H * 0.5, cp.y))
		isle.obstacles.append([PYR + cp, 1.1])
	# --- ramp along the east wall up to the gallery, the gallery, its corbels
	var r0 := Vector3(8.5, 0, -8.0)
	var r1 := Vector3(8.5, y2, 7.0)
	var steps := 16
	for i in steps:
		var ty := y2 / steps * (i + 1)
		CM.box(pb, Vector3(3.0, ty, (r1.z - r0.z) / steps + 0.02), STONE2 if i % 2 == 0 else STONE3, B + Vector3(8.5, ty * 0.5, r0.z + (r1.z - r0.z) / steps * (i + 0.5)))
	var rs := (r1.z - r0.z) / steps
	_col_ramp(isle, B + Vector3(8.5, 0, r0.z - rs), B + Vector3(8.5, y2, r1.z - rs), 3.0)
	_col_box(isle, Vector3(3.0, 0.6, 1.4), Transform3D(Basis(), B + Vector3(8.5, y2 - 0.3, 6.5)))
	CM.box(pb, Vector3(HOLE * 2.0, 0.6, 3.0), STONE2, B + Vector3(0, y2 - 0.3, HOLE - 1.5))
	_col_box(isle, Vector3(HOLE * 2.0, 0.6, 3.0), Transform3D(Basis(), B + Vector3(0, y2 - 0.3, HOLE - 1.5)))
	for cx in [-7.0, -2.5, 4.5]:
		CM.box(pb, Vector3(0.9, y2 - 0.6, 0.9), STONE3, B + Vector3(cx, (y2 - 0.6) * 0.5, HOLE - 0.6))
		_col_box(isle, Vector3(0.9, y2 - 0.6, 0.9), Transform3D(Basis(), B + Vector3(cx, (y2 - 0.6) * 0.5, HOLE - 0.6)))
		isle.obstacles.append([PYR + Vector2(cx, HOLE - 0.6), 0.9])
	# treasure: pots and little heaps of gold
	var pots := [Vector3(-9.0, 0, -9.0), Vector3(-8.0, 0, -9.2), Vector3(-9.2, 0, -7.6), Vector3(-9.0, 0, 3.0), Vector3(5.0, 0, -9.2), Vector3(-6.0, y2, 9.4), Vector3(6.0, y2, 9.4)]
	for k in pots.size():
		var pp: Vector3 = B + pots[k]
		var pc: Color = [TERRA, LAPIS, TEAL, STONE3][k % 4]
		CM.ball(pb, 0.42, pc, pp + Vector3(0, 0.42, 0), Vector3(1.0, 1.1, 1.0), Vector3.ZERO, 10)
		CM.cyl(pb, 0.2, 0.26, 0.28, pc.darkened(0.15), pp + Vector3(0, 0.92, 0), Vector3.ZERO, 10)
	for gp in [Vector3(-8.6, 0, 7.6), Vector3(5.6, 0, 8.0), Vector3(-3.5, 0, -8.6)]:
		CM.ball(pb, 0.75, GOLD, B + gp + Vector3(0, 0.12, 0), Vector3(1.0, 0.32, 1.0), Vector3.ZERO, 10)
		CM.ball(pb, 0.4, GOLD.lightened(0.15), B + gp + Vector3(0.2, 0.36, -0.1), Vector3(1.0, 0.5, 1.0), Vector3.ZERO, 8)
	# torches: the chamber, the corridor, the passage, the gallery
	for tp in [Vector3(-HOLE + 0.35, 3.2, -4.0), Vector3(-HOLE + 0.35, 3.2, 4.0), Vector3(HOLE - 0.35, 5.6, -4.0), Vector3(-4.0, 3.2, -HOLE + 0.35), Vector3(5.0, 3.2, -HOLE + 0.35),
			Vector3(-1.65, 2.5, -22.0), Vector3(1.65, 2.5, -15.0), Vector3(1.4, y2 + 2.4, 16.0), Vector3(-6.0, y2 + 2.4, HOLE - 0.35), Vector3(6.0, y2 + 2.4, HOLE - 0.35)]:
		isle.flames.append(B + tp)
		CM.box(pb, Vector3(0.18, 0.5, 0.18), Color("6a4a2a"), B + tp - Vector3(0, 0.45, 0))
		CM.cyl(pb, 0.2, 0.1, 0.22, Color("8a6a3a"), B + tp - Vector3(0, 0.2, 0), Vector3.ZERO, 8)
	var tomb := Node3D.new()
	tomb.name = "Tomb"
	isle.add_child(tomb)
	var lm := MeshInstance3D.new()
	lm.name = "Lining"
	lm.mesh = GM.commit(lb)
	lm.material_override = in_mat(false)
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lm.visibility_range_end = 160.0
	tomb.add_child(lm)
	var pm := MeshInstance3D.new()
	pm.name = "Props"
	pm.mesh = GM.commit(pb)
	pm.material_override = in_mat(true)
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pm.visibility_range_end = 160.0
	tomb.add_child(pm)


static func _col_ramp(isle, a: Vector3, b: Vector3, width: float, thick: float = 0.8) -> void:
	var d := b - a
	var flat := Vector3(d.x, 0, d.z)
	var bs := Basis(Vector3.UP, atan2(flat.x, flat.z)) * Basis(Vector3.RIGHT, -atan2(d.y, flat.length()))
	_col_box(isle, Vector3(width, thick, d.length()), Transform3D(bs, (a + b) * 0.5 - bs.y * thick * 0.5))


## A column into a builder: base, shaft with painted bands, a flared capital.
static func _column(b: Dictionary, base: Vector3, hh: float, broken: bool) -> void:
	CM.cyl(b, 1.05, 1.15, 0.5, STONE3, base + Vector3(0, 0.25, 0), Vector3.ZERO, 12)
	var sh := hh - (0.5 if broken else 1.9)
	CM.cyl(b, 0.85, 0.95, sh, STONE, base + Vector3(0, 0.5 + sh * 0.5, 0), Vector3.ZERO, 12)
	if broken:
		CM.cyl(b, 0.55, 0.86, 0.35, STONE2, base + Vector3(0, 0.5 + sh + 0.1, 0), Vector3(6, 0, 4), 9)
		return
	for k in 3:
		var bc: Color = [LAPIS, TERRA, TEAL][k]
		CM.cyl(b, 0.88, 0.88, 0.18, bc, base + Vector3(0, 0.5 + sh - 0.35 - k * 0.3, 0), Vector3.ZERO, 12)
	CM.cyl(b, 1.35, 0.85, 1.0, STONE2, base + Vector3(0, 0.5 + sh + 0.5, 0), Vector3.ZERO, 12)
	CM.box(b, Vector3(2.1, 0.4, 2.1), STONE3, base + Vector3(0, hh - 0.2, 0))


## A small golden cat statue (sitting), facing local +z rotated by yaw.
static func _gold_cat(b: Dictionary, at: Vector3, s: float, yaw: float) -> void:
	var r := Basis(Vector3.UP, yaw)
	CM.box(b, Vector3(1.1, 0.3, 1.2) * s, STONE3, at + Vector3(0, 0.15, 0) * s, Vector3(0, rad_to_deg(yaw), 0))
	CM.ball(b, 0.42 * s, GOLD, at + r * Vector3(0, 0.75, -0.05) * s, Vector3(1.0, 1.25, 1.05))
	CM.ball(b, 0.3 * s, GOLD, at + r * Vector3(0, 1.38, 0.12) * s)
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.0, 0.12 * s, 0.26 * s, GOLD, at + r * Vector3(0.15 * sx, 1.68, 0.1) * s, Vector3(0, 0, -16.0 * sx), 4)
		CM.ball(b, 0.06 * s, LAPIS, at + r * Vector3(0.11 * sx, 1.42, 0.38) * s)
	CM.cyl(b, 0.07 * s, 0.09 * s, 0.7 * s, GOLD, at + r * Vector3(0.3, 0.55, -0.35) * s, Vector3(40, rad_to_deg(yaw), 0), 6)


## A stone cat head (finials, half-buried ruins).
static func _cat_head(isle, at: Vector3, r: float, col: Color) -> void:
	var b := GM.begin()
	CM.ball(b, r, col, Vector3(0, r, 0), Vector3(1.05, 0.95, 1.0))
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.0, r * 0.45, r * 0.8, col, Vector3(r * 0.55 * sx, r * 1.75, 0), Vector3(0, 0, -15.0 * sx), 4)
		CM.ball(b, r * 0.2, LAPIS, Vector3(r * 0.38 * sx, r * 1.1, r * 0.85), Vector3(1.0, 1.2, 0.5))
	CM.ball(b, r * 0.13, TERRA, Vector3(0, r * 0.85, r * 0.98))
	var mi := CM.commit(isle, b, "body", "CatHead")
	mi.position = at


# ====================================================================== monuments

static func monuments(isle) -> void:
	for sp in SPHINXES:
		_sphinx(isle, sp[0], float(sp[1]))
	for ob in OBELISKS:
		_obelisk(isle, ob[0], float(ob[1]))
	_court(isle)
	_mesa(isle)
	_scatter(isle)


## A great reclining sphinx cat on a carved plinth (climbable all over).
static func _sphinx(isle, at: Vector2, yaw: float) -> void:
	var gy: float = isle.height(at.x, at.y)
	var b := GM.begin()
	CM.box(b, Vector3(8.4, 1.4, 16.0), STONE2, Vector3(0, 0.7, 0))
	for s in [-1.0, 1.0]:
		frieze(b, Vector3(s * 4.2, 0.25, -8.0 if s > 0 else 8.0), Vector3(0, 0, 1.0 if s > 0 else -1.0), Vector3(s, 0, 0), 16.0, 0.9, 2 if s > 0 else 5)
	CM.ball(b, 1.0, STONE, Vector3(0, 3.5, -2.0), Vector3(3.0, 2.1, 5.2))
	for s in [-1.0, 1.0]:
		CM.ball(b, 1.0, STONE, Vector3(2.0 * s, 3.0, -4.6), Vector3(1.6, 1.7, 2.3))
		CM.box(b, Vector3(1.3, 1.1, 4.6), STONE, Vector3(1.45 * s, 1.95, 4.6))
		CM.ball(b, 0.8, STONE, Vector3(1.45 * s, 1.95, 6.9), Vector3(1.0, 0.7, 0.9))
		CM.cyl(b, 0.0, 0.95, 2.0, STONE, Vector3(1.35 * s, 9.5, 2.6), Vector3(0, 0, -14.0 * s), 4)
		CM.cyl(b, 0.0, 0.55, 1.2, TERRA, Vector3(1.32 * s, 9.3, 2.95), Vector3(0, 0, -14.0 * s), 4)
		CM.ball(b, 0.42, LAPIS, Vector3(0.85 * s, 8.0, 4.55), Vector3(1.0, 1.2, 0.5))
		CM.ball(b, 0.16, INK, Vector3(0.85 * s, 8.0, 4.78), Vector3(0.7, 1.3, 0.5))
	CM.ball(b, 1.0, STONE, Vector3(0, 4.6, 2.2), Vector3(2.5, 2.7, 2.0))
	CM.cyl(b, 2.3, 2.6, 0.9, LAPIS, Vector3(0, 5.6, 2.3), Vector3(-12, 0, 0), 16)
	CM.cyl(b, 2.32, 2.32, 0.24, GOLD, Vector3(0, 6.1, 2.35), Vector3(-12, 0, 0), 16)
	CM.ball(b, 2.1, STONE, Vector3(0, 7.6, 2.9), Vector3(1.1, 1.0, 1.0))
	CM.ball(b, 0.75, STONE, Vector3(0, 7.0, 4.7), Vector3(1.3, 0.8, 0.8))
	CM.ball(b, 0.22, TERRA, Vector3(0, 7.35, 5.35))
	CM.ball(b, 0.3, GOLD, Vector3(0, 8.95, 4.4))
	var tail := [Vector3(2.7, 1.9, -7.2), Vector3(3.5, 1.9, -4.0), Vector3(3.6, 1.9, -0.8), Vector3(3.3, 2.4, 1.4)]
	for k in 3:
		var a: Vector3 = tail[k]
		var c: Vector3 = tail[k + 1]
		var d := c - a
		var bs := Basis.looking_at(d.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
		GM.add(b, Toon.cyl_mesh(0.42, 0.48, 1.0, 8), Transform3D(bs * Basis.from_scale(Vector3(1, d.length() + 0.3, 1)), (a + c) * 0.5), STONE)
	var mi := CM.commit(isle, b, "body", "Sphinx")
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, gy - 0.1, at.y))
	mi.transform = xf
	_col_box(isle, Vector3(8.4, 1.4, 16.0), xf * Transform3D(Basis(), Vector3(0, 0.7, 0)))
	_col_box(isle, Vector3(6.0, 3.6, 10.0), xf * Transform3D(Basis(), Vector3(0, 3.2, -2.0)))
	_col_box(isle, Vector3(4.2, 1.2, 4.8), xf * Transform3D(Basis(), Vector3(0, 1.95, 4.8)))
	_col_box(isle, Vector3(4.4, 8.4, 4.0), xf * Transform3D(Basis(), Vector3(0, 5.5, 2.8)))
	isle.obstacles.append([at, 8.6])
	isle.perches_d.append([xf * Vector3(0, 5.0, -3.6), "sphinx_back"])
	isle.perches_d.append([xf * Vector3(0, 9.7, 2.6), "sphinx_head"])


static func _obelisk(isle, at: Vector2, hh: float) -> void:
	var gy: float = isle.height(at.x, at.y)
	var b := GM.begin()
	CM.box(b, Vector3(3.4, 1.2, 3.4), STONE3, Vector3(0, 0.6, 0))
	CM.box(b, Vector3(2.6, 0.4, 2.6), STONE2, Vector3(0, 1.4, 0))
	var rb := 1.05
	var rt := 0.62
	CM.cyl(b, rt, rb, hh, STONE, Vector3(0, 1.6 + hh * 0.5, 0), Vector3(0, 45, 0), 4)
	CM.cyl(b, 0.0, rt, 1.3, GOLD, Vector3(0, 1.6 + hh + 0.65, 0), Vector3(0, 45, 0), 4)
	for f in 4:
		var n := Vector3(sin(f * PI * 0.5), 0, cos(f * PI * 0.5))
		var u := Vector3.UP.cross(n)
		for k in 5:
			var y := 2.8 + k * (hh - 3.0) / 5.0
			var r := lerpf(rb, rt, (y - 1.6) / hh) * 0.7071
			glyph(b, Transform3D(Basis(u, Vector3.UP, n), n * (r + 0.015) + Vector3(0, y, 0)), k + f, 0.85, [LAPIS, BROWN, TERRA, TEAL][(k + f) % 4], GOLD)
	var mi := CM.commit(isle, b, "body", "Obelisk")
	mi.position = Vector3(at.x, gy - 0.1, at.y)
	_col_box(isle, Vector3(3.4, 1.6, 3.4), Transform3D(Basis(), Vector3(at.x, gy + 0.7, at.y)))
	_col_box(isle, Vector3(1.4, hh, 1.4), Transform3D(Basis(), Vector3(at.x, gy + 1.6 + hh * 0.5, at.y)))
	isle.obstacles.append([at, 2.6])
	isle.perches_d.append([Vector3(at.x + 1.3, gy + 1.5, at.y + 1.3), "obelisk"])


## The colonnade court: two rows of columns (one row a broken stair up to its
## roof beams), a gate of two towers, and the tall obelisk in the middle.
static func _court(isle) -> void:
	var b := GM.begin()
	var y0: float = PY
	var broken_h := [1.3, 2.6, 3.9, 5.2, 6.5]
	for row in 2:
		var z := COURT.y + (-8.0 if row == 0 else 8.0)
		for i in 9:
			var x := COURT.x - 20.0 + i * 5.0
			var hh := 7.0
			var broken := false
			if row == 0 and i < 5:
				hh = broken_h[i]
				broken = true
			elif row == 1 and i >= 5:
				hh = [4.2, 2.2, 5.6, 1.6][i - 5]
				broken = true
			_column(b, Vector3(x, y0, z), hh, broken)
			_col_cyl(isle, 0.95, hh, Vector3(x, y0 + hh * 0.5, z))
			isle.obstacles.append([Vector2(x, z), 1.3])
			if broken and hh > 2.0 and (i == 2 or i == 7):
				isle.perches_d.append([Vector3(x, y0 + hh + 0.35, z), "column"])
		# roof beams over the standing columns: a walkway in the sky
		var i0 := 4 if row == 0 else 0
		var i1 := 8 if row == 0 else 4
		var x0 := COURT.x - 20.0 + i0 * 5.0 - 1.0
		var x1 := COURT.x - 20.0 + i1 * 5.0 + 1.0
		CM.box(b, Vector3(x1 - x0, 0.8, 2.2), STONE2, Vector3((x0 + x1) * 0.5, y0 + 7.4, z))
		_col_box(isle, Vector3(x1 - x0, 0.8, 2.2), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, y0 + 7.4, z)))
		frieze(b, Vector3(x0, y0 + 7.05, z - 1.1 if row == 0 else z + 1.1), Vector3.RIGHT if row == 0 else Vector3.RIGHT, Vector3.FORWARD if row == 0 else Vector3.BACK, x1 - x0, 0.7, row * 3)
	isle.perches_d.append([Vector3(COURT.x + 6.0, y0 + 7.8, COURT.y - 8.0), "beam"])
	# fallen drums
	for fd in [Vector3(COURT.x + 9.0, 0, COURT.y + 11.5), Vector3(COURT.x + 17.0, 0, COURT.y + 4.5), Vector3(COURT.x - 12.0, 0, COURT.y - 3.0)]:
		CM.cyl(b, 0.9, 0.9, 1.6, STONE, Vector3(fd.x, y0 + 0.85, fd.z), Vector3(0, 30, 90), 12)
		_col_box(isle, Vector3(1.6, 1.7, 1.7), Transform3D(Basis(Vector3.UP, deg_to_rad(30)), Vector3(fd.x, y0 + 0.85, fd.z)))
		isle.obstacles.append([Vector2(fd.x, fd.z), 1.3])
	# the gate on the west side: two towers and a lintel with a cat-eyed sun
	var gx := COURT.x - 25.0
	for s in [-1.0, 1.0]:
		CM.box(b, Vector3(3.6, 9.0, 5.0), STONE2, Vector3(gx, y0 + 4.5, COURT.y + s * 5.5))
		CM.box(b, Vector3(4.0, 0.6, 5.4), STONE.lightened(0.12), Vector3(gx, y0 + 9.2, COURT.y + s * 5.5))
		_col_box(isle, Vector3(3.6, 9.0, 5.0), Transform3D(Basis(), Vector3(gx, y0 + 4.5, COURT.y + s * 5.5)))
		frieze(b, Vector3(gx - 1.81, y0 + 1.2, COURT.y + s * 5.5 + 2.5), Vector3.FORWARD, Vector3.LEFT, 5.0, 1.0, 1 if s > 0 else 4)
		frieze(b, Vector3(gx - 1.81, y0 + 3.0, COURT.y + s * 5.5 + 2.5), Vector3.FORWARD, Vector3.LEFT, 5.0, 1.0, 3 if s > 0 else 6)
		isle.obstacles.append([Vector2(gx, COURT.y + s * 5.5), 3.2])
	CM.box(b, Vector3(3.2, 1.6, 6.2), STONE, Vector3(gx, y0 + 7.4, COURT.y))
	_col_box(isle, Vector3(3.2, 1.6, 6.2), Transform3D(Basis(), Vector3(gx, y0 + 7.4, COURT.y)))
	var sun := Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(gx - 1.62, y0 + 7.4, COURT.y))
	_gd(b, sun, 0.0, 0.0, 0.62, 0.62, GOLD)
	for s in [-1.0, 1.0]:
		_gd(b, sun, 1.1 * s, 0.05, 0.42, 0.18, LAPIS)
		_gd(b, sun, 1.1 * s, 0.05, 0.1, 0.12, INK, 0.04)
		_gd(b, sun, 0.24 * s, 0.1, 0.09, 0.12, LAPIS, 0.04)
	isle.perches_d.append([Vector3(gx, y0 + 9.5, COURT.y - 5.5), "gate"])
	CM.commit(isle, b, "body", "Court")


## A sandstone mesa: two tiers, a ramp hugging each cliff, flat on top.
static func _mesa(isle) -> void:
	var gy: float = isle.height(MESA.x, MESA.y)
	var b := GM.begin()
	var base := Vector3(MESA.x, gy - 0.5, MESA.y)
	CM.cyl(b, 11.0, 12.5, 5.0, STONE3, base + Vector3(0, 2.5, 0), Vector3(0, 10, 0), 11)
	CM.cyl(b, 11.2, 11.2, 0.4, SANDY, base + Vector3(0, 5.1, 0), Vector3(0, 10, 0), 11)
	CM.cyl(b, 7.6, 8.6, 4.0, STONE2, base + Vector3(0, 7.0, 0), Vector3(0, 30, 0), 9)
	CM.cyl(b, 7.8, 7.8, 0.4, SANDY, base + Vector3(0, 9.1, 0), Vector3(0, 30, 0), 9)
	for k in 5:
		var a := TAU * k / 5.0 + 0.4
		CM.ball(b, 1.6, STONE3.darkened(0.06), base + Vector3(cos(a) * 12.6, 0.8, sin(a) * 12.6), Vector3(1.2, 0.7, 1.0), Vector3(0, k * 40, 0), 7)
	CM.commit(isle, b, "body", "Mesa")
	_col_cyl(isle, 11.8, 5.0, base + Vector3(0, 2.5, 0))
	_col_cyl(isle, 8.1, 4.0, base + Vector3(0, 7.0, 0))
	_ramp(isle, base + Vector3(-11.6, gy - base.y + 0.1, 9.5), base + Vector3(-11.6, 5.3, -1.0), 2.6, STONE2)
	_ramp(isle, base + Vector3(7.2, 5.3, -7.0), base + Vector3(7.2, 9.3, 2.5), 2.2, STONE2)
	isle.obstacles.append([MESA, 13.5])
	isle.perches_d.append([base + Vector3(1.5, 9.3, -1.0), "mesa"])


## Scattered sandstone ruins: doorways, half-buried cat heads, little step
## pyramids, column clusters, a fallen obelisk.
static func _scatter(isle) -> void:
	var rng: RandomNumberGenerator = isle._rng
	var spots := 0
	var tries := 0
	while spots < 18 and tries < 4000:
		tries += 1
		var a := rng.randf() * TAU
		var rr := rng.randf_range(20.0, 126.0)
		var p := Vector2(cos(a) * rr, sin(a) * rr)
		if not isle._open_at(p, 4.0, 1) or isle._blocked(p, 5.0) or in_pyramid(p, 6.0):
			continue
		var gy: float = isle.height(p.x, p.y)
		var rot := rng.randf() * PI
		var dir := Vector3(cos(rot), 0, sin(rot))
		var kind := spots % 5
		if kind == 0:
			for s in [-1.0, 1.0]:
				_box(isle, Vector3(2.4, 3.6, 1.0), Vector3(p.x, gy + 1.5, p.y) + dir * 2.2 * s, -rot, STONE2)
			_box(isle, Vector3(6.8, 0.9, 1.2), Vector3(p.x, gy + 3.75, p.y), -rot, STONE)
			isle.perches_d.append([Vector3(p.x, gy + 4.2, p.y) + dir * 2.6, "doorway"])
			isle.obstacles.append([p + Vector2(dir.x, dir.z) * 2.2, 1.6])
			isle.obstacles.append([p - Vector2(dir.x, dir.z) * 2.2, 1.6])
		elif kind == 1:
			var r := rng.randf_range(2.0, 2.8)
			_cat_head(isle, Vector3(p.x, gy - r * 0.55, p.y), r, STONE)
			var cs := CollisionShape3D.new()
			var sh := SphereShape3D.new()
			sh.radius = r * 0.98
			cs.shape = sh
			cs.position = Vector3(p.x, gy - r * 0.55 + r, p.y)
			isle._ruins.add_child(cs)
			isle.obstacles.append([p, r + 0.6])
			isle.perches_d.append([Vector3(p.x, gy - r * 0.55 + r * 1.94, p.y), "head"])
		elif kind == 2:
			for t in 3:
				var w := 6.0 - t * 1.8
				_box(isle, Vector3(w, 1.4, w), Vector3(p.x, gy + 0.5 + t * 1.4, p.y), -rot, STONE if t % 2 == 0 else STONE2)
			isle.obstacles.append([p, 4.4])
			isle.perches_d.append([Vector3(p.x, gy + 4.2, p.y), "steps"])
		elif kind == 3:
			var cb := GM.begin()
			for s in [-1.0, 1.0]:
				var hh := 5.0 if s > 0 else 2.8
				_column(cb, Vector3(p.x, gy, p.y) + dir * 1.9 * s, hh, s < 0)
				_col_cyl(isle, 0.95, hh, Vector3(p.x, gy + hh * 0.5, p.y) + dir * 1.9 * s)
			CM.cyl(cb, 0.9, 0.9, 1.6, STONE, Vector3(p.x, gy + 0.7, p.y) + Vector3(dir.z, 0, -dir.x) * 2.6, Vector3(0, rad_to_deg(-rot), 90), 12)
			CM.commit(isle, cb, "body", "Columns")
			isle.obstacles.append([p, 3.6])
			isle.perches_d.append([Vector3(p.x, gy + 5.0, p.y) + dir * 1.9, "column"])
		else:
			var ob := GM.begin()
			var L := 9.0
			CM.cyl(ob, 0.6, 1.0, L, STONE, Vector3.ZERO, Vector3(0, 45, 0), 4)
			CM.cyl(ob, 0.0, 0.6, 1.0, GOLD, Vector3(0, L * 0.5 + 0.5, 0), Vector3(0, 45, 0), 4)
			var mi := CM.commit(isle, ob, "body", "FallenObelisk")
			mi.transform = Transform3D(Basis(Vector3.UP, -rot) * Basis(Vector3.BACK, PI * 0.5 - 0.06), Vector3(p.x, gy + 0.45, p.y))
			_col_box(isle, Vector3(L, 1.3, 1.3), Transform3D(Basis(Vector3.UP, -rot), Vector3(p.x, gy + 0.45, p.y)))
			isle.obstacles.append([p, 4.8])
			isle.perches_d.append([Vector3(p.x, gy + 1.15, p.y) + dir * 1.5, "obelisk"])
		spots += 1


## A sun-warmed stone patio under a large desert cat's favourite napping spot.
static func patio(isle, home: Vector3, length: float) -> void:
	var r := clampf(length * 0.8, 2.5, 7.0)
	var b := GM.begin()
	for k in 7:
		var a := TAU * k / 7.0
		var q := Vector3(cos(a), 0, sin(a)) * r * 0.55 if k > 0 else Vector3.ZERO
		var gy: float = isle.height(home.x + q.x, home.z + q.z)
		CM.box(b, Vector3(r * 0.62, 0.5, r * 0.62), STONE if k % 2 == 0 else STONE2, Vector3(home.x + q.x, gy - 0.18, home.z + q.z), Vector3(0, k * 23.0, 0))
	CM.commit(isle, b, "body", "Patio")


# ====================================================================== crossings

static func crossings(isle) -> void:
	# --- the stone bridge on the sphinx avenue
	var z := PYR.y
	var deck := 3.0
	_box(isle, Vector3(34.0, 0.8, 5.0), Vector3(11.0, deck - 0.4, z), 0.0, STONE2)
	for s in [-1.0, 1.0]:
		_box(isle, Vector3(34.0, 0.9, 0.5), Vector3(11.0, deck + 0.45, z + s * 2.25), 0.0, STONE)
		for x in [-6.0, 28.0]:
			_cat_head(isle, Vector3(x, deck + 0.9, z + s * 2.25), 0.55, STONE3)
	for x in [5.0, 11.0, 17.0]:
		Toon.cyl(isle, 1.3, 1.5, 6.0, STONE3, Vector3(x, deck - 3.6, z), Vector3.ZERO, true, 12)
		_col_cyl(isle, 1.4, 6.0, Vector3(x, deck - 3.6, z))
	var wy: float = isle.height(-10.5, z)
	var ey: float = isle.height(32.5, z)
	_ramp(isle, Vector3(-10.5, wy - 0.05, z), Vector3(-5.8, deck, z), 5.0, STONE2)
	_ramp(isle, Vector3(32.5, ey - 0.05, z), Vector3(27.8, deck, z), 5.0, STONE2)
	# --- stepping stones and reed boats across the river
	var rs := river_x(-58.0)
	var hops := [-8.0, -5.0, -2.0, 1.0, 4.2]
	for k in hops.size():
		var x: float = rs + hops[k] + 1.6
		if k % 2 == 0:
			Toon.cyl(isle, 0.8, 0.95, 3.2, GREY, Vector3(x, -1.05, -58.0), Vector3.ZERO, true, 10)
			_col_cyl(isle, 0.88, 3.2, Vector3(x, -1.05, -58.0))
		else:
			reed_boat(isle, Vector3(x, 0.45, -58.0 + (0.6 if k == 1 else -0.5)), 0.12 * k, 3.6)
	isle.perches_d.append([Vector3(rs - 3.4, 0.45, -57.4), "reed_boat"])
	# --- the fallen giant tree
	_log_bridge(isle, Vector3(-21.0, isle.height(-21.0, -104.0) + 0.3, -104.0), Vector3(9.0, isle.height(9.0, -96.0) + 0.2, -96.0))
	# --- reed boats moored along the banks, one on the oasis
	for bp in [[-20.0, 0.9, 0.3], [30.0, -0.9, -0.2], [-122.0, 0.85, 0.15], [52.0, -0.95, 0.25]]:
		var bz: float = bp[0]
		var bx: float = river_x(bz) + float(bp[1]) * 5.6
		reed_boat(isle, Vector3(bx, 0.45, bz), float(bp[2]), 4.2)
	reed_boat(isle, Vector3(OASIS.x - 3.0, 0.45, OASIS.y + 4.0), 1.1, 3.8)


## A little reed boat: a bundle of reeds tied up at both curled ends.
static func reed_boat(isle, top: Vector3, yaw: float, length: float) -> void:
	var b := GM.begin()
	var n := 10
	var pts: Array = []
	for k in n + 1:
		var t := float(k) / n * 2.0 - 1.0
		pts.append(Vector3(0, -0.22 + 0.8 * pow(absf(t), 3.0), t * length * 0.5))
	for k in n:
		var pa: Vector3 = pts[k]
		var pc: Vector3 = pts[k + 1]
		var t := (float(k) + 0.5) / n * 2.0 - 1.0
		var r := 0.5 * (1.0 - 0.8 * t * t) + 0.06
		var d := pc - pa
		var bs := Basis.looking_at(d.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
		GM.add(b, Toon.cyl_mesh(1.0, 1.0, 1.0, 8), Transform3D(bs * Basis.from_scale(Vector3(r, d.length() + 0.1, r * 0.75)), (pa + pc) * 0.5), STRAW if k % 2 == 0 else STRAW2)
		if k % 2 == 1:
			GM.add(b, Toon.cyl_mesh(1.0, 1.0, 1.0, 8), Transform3D(bs * Basis.from_scale(Vector3(r + 0.04, 0.09, r * 0.75 + 0.04)), pa), BROWN)
	var mi := CM.commit(isle, b, "body", "ReedBoat")
	mi.transform = Transform3D(Basis(Vector3.UP, yaw), top - Vector3(0, 0.2, 0))
	_col_box(isle, Vector3(1.3, 0.5, length * 0.8), Transform3D(Basis(Vector3.UP, yaw), top - Vector3(0, 0.25, 0)))


## A fallen giant jungle tree spanning the river: roots in the jungle, a
## leafy crown on the sand. Walk along the top.
static func _log_bridge(isle, a: Vector3, c: Vector3) -> void:
	var b := GM.begin()
	var d := c - a
	var mid := (a + c) * 0.5
	var bs := Basis.looking_at(d.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	var r := 1.3
	GM.add(b, Toon.cyl_mesh(1.0, 1.0, 1.0, 14), Transform3D(bs * Basis.from_scale(Vector3(r, d.length() + 2.0, r)), mid), BARK)
	for k in 6:
		var t := (k + 0.5) / 6.0
		CM.ball(b, 0.9, MOSS, a.lerp(c, t) + Vector3(0, r - 0.15, 0), Vector3(1.4, 0.32, 1.0), Vector3(0, k * 50, 0), 8)
	# roots
	var back := -d.normalized()
	for k in 6:
		var ang := TAU * k / 6.0
		var side := back.cross(Vector3.UP).normalized()
		var tip := a + back * 3.4 + side * cos(ang) * 2.4 + Vector3(0, sin(ang) * 1.6 - 0.4, 0)
		var rd := tip - (a - back * 0.2)
		var rbs := Basis.looking_at(rd.normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
		GM.add(b, Toon.cyl_mesh(0.22, 0.55, 1.0, 7), Transform3D(rbs * Basis.from_scale(Vector3(1, rd.length(), 1)), (tip + a - back * 0.2) * 0.5), BARK.darkened(0.1))
	GM.add(b, Toon.cyl_mesh(1.0, 1.0, 0.2, 14), Transform3D(bs * Basis.from_scale(Vector3(r - 0.15, 1.0, r - 0.15)), a - d.normalized() * 1.05), Color("d9b07a"))
	# the crown, lying on the sand
	var fwd := d.normalized()
	for k in 5:
		var q := c + fwd * (2.5 + k * 1.1) + Vector3(sin(k * 2.1) * 2.6, 0.8 + (k % 2) * 0.8, cos(k * 1.7) * 2.2)
		CM.ball(b, 2.2, [Color("4caf43"), Color("57ba48"), Color("3f9a3a")][k % 3], q, Vector3(1.0, 0.65, 1.0), Vector3.ZERO, 8)
	CM.commit(isle, b, "body", "LogBridge")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = r
	cap.height = d.length() + r * 2.0 + 1.0
	cs.shape = cap
	cs.transform = Transform3D(bs, mid)
	isle._ruins.add_child(cs)


# ====================================================================== flora

static func templates(isle) -> void:
	var tm: Dictionary = isle._tmpl
	# date palm: a tall ringed trunk, a big dark crown, orange dates
	var pb := GM.begin()
	for k in 8:
		var t := float(k) / 8.0
		CM.cyl(pb, 0.3, 0.38, 1.6, Color("a88050") if k % 2 == 0 else Color("8e6a40"), Vector3(t * t * 1.2, 0.8 + k * 1.45, 0), Vector3(0, 0, -t * 12.0), 7)
	for k in 9:
		var a := TAU * k / 9.0
		CM.ball(pb, 1.0, Color("4f9a3a") if k % 2 == 0 else Color("3f8a33"), Vector3(1.2 + cos(a) * 2.3, 11.6 - 0.9, sin(a) * 2.3), Vector3(2.8, 0.16, 0.65), Vector3(0, -rad_to_deg(a), -26), 6)
	for k in 3:
		CM.ball(pb, 0.42, Color("e8862a"), Vector3(1.2 + cos(k * 2.1) * 0.5, 10.7, sin(k * 2.1) * 0.5), Vector3(1.0, 1.3, 1.0), Vector3.ZERO, 6)
	tm["dpalm"] = [GM.commit(pb), true, 0.0]
	# reeds: thin stalks with fluffy tops (cheap: 3-sided stalks)
	var rb := GM.begin()
	for k in 6:
		var a := TAU * k / 6.0
		var hh := 1.7 + 0.35 * (k % 3)
		var rp := Vector3(cos(a) * 0.28, hh * 0.5, sin(a) * 0.28)
		CM.cyl(rb, 0.025, 0.05, hh, Color("5f9a3a"), rp, Vector3(cos(a) * 8.0, 0, sin(a) * 8.0), 3)
		CM.cyl(rb, 0.0, 0.2, 0.32, Color("c9a35a"), rp + Vector3(0, hh * 0.5 + 0.1, 0), Vector3(180, 0, 0), 4)
	tm["reed"] = [GM.commit(rb), false, 75.0]
	var lb := GM.begin()
	CM.cyl(lb, 0.55, 0.55, 0.04, Color("4caf50"), Vector3(0, 0.03, 0), Vector3.ZERO, 7)
	CM.ball(lb, 0.12, Color("ff8ac4"), Vector3(0.18, 0.12, 0.1), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 5)
	tm["lily"] = [GM.commit(lb), false, 60.0]
	var sb := GM.begin()
	for k in 4:
		var a := TAU * k / 4.0
		CM.ball(sb, 0.55 + 0.12 * (k % 2), Color("9aa055").darkened(0.05 * k), Vector3(cos(a) * 0.45, 0.4 + 0.08 * k, sin(a) * 0.45), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 6)
	tm["shrub"] = [GM.commit(sb), true, 80.0]
	var gb := GM.begin()
	for k in 5:
		var a := TAU * k / 5.0
		CM.cyl(gb, 0.0, 0.07, 0.9 + 0.2 * (k % 3), Color("d6c063").darkened(0.06 * (k % 3)), Vector3(cos(a) * 0.15, 0.45, sin(a) * 0.15), Vector3(cos(a) * 18, 0, sin(a) * 18), 3)
	tm["drygrass"] = [GM.commit(gb), false, 55.0]
	var mb := GM.begin()
	CM.ball(mb, 1.0, SANDY, Vector3(0, -0.15, 0), Vector3(3.2, 0.7, 2.0), Vector3.ZERO, 8)
	tm["mound"] = [GM.commit(mb), false, 120.0]
	var kb := GM.begin()
	CM.ball(kb, 0.9, STONE3, Vector3(0, 0.3, 0), Vector3(1.3, 0.8, 1.0), Vector3(0, 0, 8), 6)
	CM.ball(kb, 0.55, STONE2, Vector3(0.9, 0.15, 0.3), Vector3(1.0, 0.8, 1.0), Vector3(0, 30, 0), 6)
	tm["srock"] = [GM.commit(kb), true, 90.0]


static func flora(isle) -> void:
	templates(isle)
	var rng: RandomNumberGenerator = isle._rng
	var ends := crossing_ends()
	# reeds and lily pads along both banks of the river, palms on the sandy bank
	var z := -140.0
	while z < OASIS.y:
		var rx := river_x(z)
		for s in [-1.0, 1.0]:
			var near_x := false
			for e in ends:
				if absf(z - (e as Vector2).y) < 6.0:
					near_x = true
			if absf(z - PYR.y) < 5.0:
				near_x = true
			if near_x:
				continue
			if rng.randf() < 0.7:
				var x: float = rx + s * (RIVER_W + rng.randf_range(-1.2, 1.0))
				if isle.inland(x, z) > 0.3:
					isle._mm_add("reed", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(x, isle.height(x, z) - 0.1, z)))
			if rng.randf() < 0.35:
				var lx: float = rx + s * (RIVER_W - rng.randf_range(1.5, 3.8))
				isle._mm_add("lily", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), Vector3(lx, 0.02, z)))
		var px: float = rx + RIVER_W + rng.randf_range(4.5, 9.0)
		var pp := Vector2(px, z)
		if fmod(z + 140.0, 7.0) < 1.7 and isle.inland(px, z) > 0.5 and not isle._reserved_hit(pp, 1.0) and not isle._blocked(pp, 1.0):
			_palm(isle, pp, rng)
		z += 1.6
	# the oasis: a ring of palms and reeds
	for k in 16:
		var a := TAU * k / 16.0 + rng.randf_range(-0.08, 0.08)
		var rr := OASIS_R_OUT + rng.randf_range(-0.5, 3.0)
		var p := OASIS + Vector2(cos(a), sin(a)) * rr
		if k % 2 == 0:
			_palm(isle, p, rng)
		var q := OASIS + Vector2(cos(a + 0.2), sin(a + 0.2)) * (OASIS_R + rng.randf_range(-0.8, 0.8))
		isle._mm_add("reed", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(q.x, isle.height(q.x, q.y) - 0.1, q.y)))
		var lq := OASIS + Vector2(cos(a - 0.3), sin(a - 0.3)) * (OASIS_R - rng.randf_range(2.0, 5.0))
		isle._mm_add("lily", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(lq.x, 0.02, lq.y)))
	# the desert: dry shrubs, grass, rocks, soft sand mounds, a few palms
	for k in 900:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 134.0
		var p := Vector2(cos(a), sin(a)) * rr
		var dk: float = isle.desert_k(p.x, p.y)
		if dk < 0.3 or isle.inland(p.x, p.y) < 0.35 or isle.water_d(p.x, p.y) < 3.0 or in_pyramid(p, 3.0) or isle._blocked(p, 0.8):
			continue
		if paved(p.x, p.y) or isle._reserved_hit(p, -1.0):
			continue
		var gy: float = isle.height(p.x, p.y)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(p.x, gy - 0.05, p.y))
		var roll := rng.randf()
		if dk < 0.75:
			# the seam: dry grass and drifts creeping into the jungle
			if roll < 0.55:
				isle._mm_add("drygrass", xf)
			elif roll < 0.8:
				isle._mm_add("mound", xf)
			else:
				isle._mm_add("shrub", xf)
			continue
		if isle._in_meadow(p, 0.0):
			if roll < 0.1:
				isle._mm_add("drygrass", xf)
			continue
		if roll < 0.28:
			isle._mm_add("shrub", xf)
			isle.obstacles.append([p, 0.6])
		elif roll < 0.58:
			isle._mm_add("drygrass", xf)
		elif roll < 0.75:
			isle._mm_add("srock", xf)
			isle.obstacles.append([p, 1.0])
		elif roll < 0.97:
			isle._mm_add("mound", xf)
		elif not isle._blocked(p, 2.0):
			_palm(isle, p, rng)
	_gate(isle)


const OASIS_R_OUT := 19.0


static func _palm(isle, p: Vector2, rng: RandomNumberGenerator) -> void:
	var gy: float = isle.height(p.x, p.y)
	var sc := rng.randf_range(0.85, 1.15)
	var yaw := rng.randf() * TAU
	if isle._in_meadow(p, 1.5):
		return   # never inside a big cat's yard (it would walk into the trunk)
	isle._mm_add("dpalm", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(p.x, gy - 0.2, p.y)))
	isle._trunk_col(Vector3(p.x, gy, p.y), 0.36 * sc, 11.0 * sc)
	isle.obstacles.append([p, 0.6 * sc])


## Where the jungle runs into the sand: an old mossy jungle gate, half
## swallowed by a dune, vines still hanging off it.
static func _gate(isle) -> void:
	var gy: float = isle.height(GATE.x, GATE.y)
	for s in [-1.0, 1.0]:
		var p := Vector3(GATE.x + s * 3.2, gy + 1.6, GATE.y)
		_box(isle, Vector3(1.6, 5.2, 1.6), p, 0.08 * s, Color("b4ab9c"))
		Toon.box(isle, Vector3(1.75, 0.3, 1.75), MOSS, p + Vector3(0, 2.6, 0), Vector3(0, 4.0 * s, 0), false)
	var lt := Vector3(GATE.x, gy + 4.6, GATE.y)
	var mi := Toon.box(isle, Vector3(8.6, 1.0, 1.8), Color("aaa08c"), lt, Vector3(0, 0, -6))
	_col_box(isle, Vector3(8.6, 1.0, 1.8), Transform3D(Basis(Vector3.BACK, deg_to_rad(-6)), lt))
	Toon.box(isle, Vector3(8.0, 0.25, 1.6), MOSS, lt + Vector3(0, 0.6, 0), Vector3(0, 0, -6), false)
	# a dune drifted half over it
	isle._mm_add("mound", Transform3D(Basis(Vector3.UP, 0.3).scaled(Vector3(2.2, 1.6, 2.0)), Vector3(GATE.x + 4.5, gy - 0.2, GATE.y + 1.5)))
	isle._mm_add("mound", Transform3D(Basis(Vector3.UP, -0.6).scaled(Vector3(1.6, 1.2, 1.6)), Vector3(GATE.x - 1.0, gy - 0.3, GATE.y - 2.6)))
	for k in 4:
		var vp := lt + Vector3(-3.0 + k * 2.0, -0.4, 0.6 * (1 if k % 2 == 0 else -1))
		isle._mm_add("vine", Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3(1, 0.42, 1)), vp))
	isle.obstacles.append([GATE + Vector2(3.2, 0), 1.3])
	isle.obstacles.append([GATE - Vector2(3.2, 0), 1.3])
	isle.perches.append([lt + Vector3(-1.2, 0.62, 0), "gate"])


# ====================================================================== torches

static func flame_mat() -> ShaderMaterial:
	if _flame_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	float ph = COLOR.a * 40.0;
	VERTEX.x += sin(TIME * 9.0 + ph) * 0.03 * COLOR.b;
	VERTEX.z += cos(TIME * 7.0 + ph) * 0.03 * COLOR.b;
}
void fragment() {
	float f = 0.85 + 0.15 * sin(TIME * 13.0 + COLOR.a * 30.0);
	ALBEDO = vec3(1.0, 0.62 + 0.25 * COLOR.r, 0.18 * COLOR.r) * f * 1.6;
}
"""
		_flame_mat = ShaderMaterial.new()
		_flame_mat.shader = sh
	return _flame_mat


static func glow_mat() -> ShaderMaterial:
	if _glow_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
void fragment() {
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float f = 0.85 + 0.15 * sin(TIME * 11.0 + COLOR.a * 30.0);
	ALBEDO = vec3(1.0, 0.55, 0.15);
	ALPHA = rim * rim * 0.55 * f;
}
"""
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = sh
	return _glow_mat


## Every torch flame as one mesh, every glow as another.
static func finish(isle) -> void:
	if isle.flames.is_empty():
		return
	var fb := GM.begin()
	var gb := GM.begin()
	var k := 0
	for fp in isle.flames:
		var p: Vector3 = fp
		var ph := fposmod(float(k) * 0.37, 1.0)
		GM.add(fb, Toon.sphere_mesh(1.0, 2.0, 8, 5), Transform3D(Basis.from_scale(Vector3(0.2, 0.34, 0.2)), p + Vector3(0, 0.12, 0)), Color(0.2, 0.0, 1.0, ph))
		GM.add(fb, Toon.sphere_mesh(1.0, 2.0, 8, 5), Transform3D(Basis.from_scale(Vector3(0.11, 0.2, 0.11)), p + Vector3(0, 0.1, 0)), Color(1.0, 0.0, 0.6, ph))
		GM.add(gb, Toon.sphere_mesh(1.0, 2.0, 10, 6), Transform3D(Basis.from_scale(Vector3(0.75, 0.85, 0.75)), p + Vector3(0, 0.1, 0)), Color(1, 1, 1, ph))
		k += 1
	var holder := Node3D.new()
	holder.name = "Torches"
	isle.add_child(holder)
	var fm := MeshInstance3D.new()
	fm.name = "Flames"
	fm.mesh = GM.commit(fb)
	fm.material_override = flame_mat()
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fm.visibility_range_end = 200.0
	holder.add_child(fm)
	var gm := MeshInstance3D.new()
	gm.name = "Glow"
	gm.mesh = GM.commit(gb)
	gm.material_override = glow_mat()
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gm.visibility_range_end = 120.0
	holder.add_child(gm)
