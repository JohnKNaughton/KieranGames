extends RefCounted
## Baked meshes for Fort Turtlebury (battle_island.gd): galleons, soldiers,
## trebuchets, siege towers, fire rafts. Each builder returns ONE vertex-colour
## ArrayMesh (GfxMesh), so a whole galleon is 2 draw calls (body + ink).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

# Attackers: the Honking Armada (plum + gold, goose banner)
const ATK := Color("7a3fa0")
const ATK2 := Color("ffc93c")
# Defenders: the Shellguard of Fort Turtlebury (teal + cream, shell banner)
const DEF := Color("2fa3a0")
const DEF2 := Color("fff4d6")
const WOOD := Color("9a6233")
const DWOOD := Color("6b4423")
const INK := Color(0.10, 0.07, 0.13)

static var _cache := {}


static func _sph(seg: int = 10) -> Mesh:
	var k := "s%d" % seg
	if not _cache.has(k):
		_cache[k] = Toon.sphere_mesh(1.0, -1.0, seg, maxi(3, seg / 2))
	return _cache[k]


static func _bx(b: Dictionary, s: Vector3, c: Color, p: Vector3, r: Vector3 = Vector3.ZERO) -> void:
	GM.add(b, Toon.box_mesh(s), GM.xf(p, r), c)


static func _ball(b: Dictionary, r: float, c: Color, p: Vector3, sc: Vector3 = Vector3.ONE, seg: int = 10) -> void:
	GM.add(b, _sph(seg), GM.xf(p, Vector3.ZERO, sc * r), c)


static func _cy(b: Dictionary, top: float, bot: float, h: float, c: Color, p: Vector3, r: Vector3 = Vector3.ZERO, seg: int = 10) -> void:
	GM.add(b, Toon.cyl_mesh(top, bot, h, seg), GM.xf(p, r), c)


## Chunky cartoon galleon, bow toward +Z, ~22 m long. `hull`/`sail`/`trim`
## pick the faction. Cannon ports on both sides.
## part: 0 = whole ship, 1 = hull only, 2 = masts + sails only (so the rig can topple).
static func galleon(hull: Color, sail: Color, trim: Color, small: bool = false, part: int = 0) -> ArrayMesh:
	var key := "gal%s%s%s%d" % [hull.to_html(), sail.to_html(), small, part]
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	var L := 12.0 if small else 18.0
	var W := 5.0 if small else 7.0
	if part != 2:
		_galleon_hull(b, hull, trim, L, W, small)
	if part != 1:
		_galleon_rig(b, sail, trim, L, W, small)
	var mesh := GM.commit(b)
	_cache[key] = mesh
	return mesh


static func _galleon_hull(b: Dictionary, hull: Color, trim: Color, L: float, W: float, small: bool) -> void:
	# hull: fat rounded tub + flat deck
	_ball(b, 1.0, hull, Vector3(0, 0.6, 0), Vector3(W * 0.55, 2.2, L * 0.55), 14)
	_bx(b, Vector3(W * 0.95, 0.5, L * 0.9), WOOD.lightened(0.15), Vector3(0, 2.3, 0))
	_bx(b, Vector3(W * 1.02, 0.45, L * 0.92), trim, Vector3(0, 1.75, 0))       # gold/cream stripe
	# stern castle + bow castle
	_bx(b, Vector3(W * 0.95, 2.6, L * 0.24), hull.lightened(0.1), Vector3(0, 3.6, -L * 0.36))
	_bx(b, Vector3(W * 1.0, 0.35, L * 0.26), trim, Vector3(0, 4.95, -L * 0.36))
	_bx(b, Vector3(W * 0.8, 1.6, L * 0.16), hull.lightened(0.1), Vector3(0, 3.1, L * 0.38))
	# stern windows (warm)
	for sx in [-1.0, 0.0, 1.0]:
		_bx(b, Vector3(0.7, 0.7, 0.1), Color("ffd98a"), Vector3(sx * W * 0.25, 3.7, -L * 0.48 - 0.02))
	# bowsprit + figurehead ball
	_cy(b, 0.12, 0.2, L * 0.35, DWOOD, Vector3(0, 3.2, L * 0.62), Vector3(65, 0, 0), 6)
	_ball(b, 0.55, trim, Vector3(0, 2.6, L * 0.5), Vector3(1, 1, 1.2))
	# cannon ports: dark squares + stubby barrels, both sides
	var n := 3 if small else 5
	for i in n:
		var z := (i - (n - 1) * 0.5) * (L * 0.62 / n)
		for sx in [-1.0, 1.0]:
			_bx(b, Vector3(0.1, 0.8, 0.9), INK, Vector3(sx * W * 0.5, 1.15, z))
			_cy(b, 0.2, 0.24, 0.9, Color("3a3a4a"), Vector3(sx * (W * 0.5 + 0.35), 1.15, z), Vector3(0, 0, 90), 6)


static func _galleon_rig(b: Dictionary, sail: Color, trim: Color, L: float, W: float, small: bool) -> void:
	# masts + puffy sails
	var masts := [[0.18, 13.0], [-0.12, 11.0]] if small else [[0.25, 16.0], [0.0, 19.0], [-0.22, 14.0]]
	for m in masts:
		var z: float = float(m[0]) * L
		var h: float = float(m[1]) * (0.75 if small else 1.0)
		_cy(b, 0.22, 0.3, h, DWOOD, Vector3(0, 2.5 + h * 0.5, z), Vector3.ZERO, 6)
		for k in 2:
			var sy := 2.5 + h * (0.42 + k * 0.32)
			var sw := W * (0.95 - k * 0.22) * (1.25 if not small else 1.0)
			_ball(b, 1.0, sail, Vector3(0, sy, z + 0.35), Vector3(sw * 0.55, h * 0.14, 0.55), 12)
			_cy(b, 0.1, 0.1, sw * 1.1, DWOOD, Vector3(0, sy + h * 0.14, z + 0.3), Vector3(0, 0, 90), 5)
		# emblem on the big sail (gold goose disc / cream shell disc)
		_ball(b, 1.0, trim, Vector3(0, 2.5 + h * 0.42, z + 0.95), Vector3(1.05, 1.05, 0.2), 12)
		_ball(b, 1.0, INK, Vector3(0.25, 2.5 + h * 0.42 + 0.3, z + 1.1), Vector3(0.12, 0.12, 0.05), 6)
		_bx(b, Vector3(0.1, 0.7, 1.4), trim, Vector3(0, 2.5 + h + 0.2, z - 0.7))


## A bouncy little soldier, ~1.5 m. goose=true: Honking Armada (white goose
## head, orange beak, plum tunic, gold helmet). Else a Shellguard turtle
## (green head, teal shell, cream helmet).
static func soldier(goose: bool) -> ArrayMesh:
	var key := "sold%s" % goose
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	var tunic := ATK if goose else DEF
	var head := Color("fbfbf8") if goose else Color("8fd16a")
	var helm := ATK2 if goose else DEF2
	_ball(b, 1.0, Color("3b3348"), Vector3(-0.15, 0.15, 0), Vector3(0.16, 0.16, 0.2))   # feet
	_ball(b, 1.0, Color("3b3348"), Vector3(0.15, 0.15, 0), Vector3(0.16, 0.16, 0.2))
	_ball(b, 1.0, tunic, Vector3(0, 0.55, 0), Vector3(0.38, 0.42, 0.34), 12)
	_bx(b, Vector3(0.72, 0.1, 0.62), helm, Vector3(0, 0.5, 0))   # belt
	if not goose:
		_ball(b, 1.0, DEF.darkened(0.25), Vector3(0, 0.62, -0.22), Vector3(0.42, 0.45, 0.28), 12)   # shell
		_ball(b, 1.0, DEF2, Vector3(0, 0.62, -0.42), Vector3(0.12, 0.12, 0.04), 6)
	_ball(b, 1.0, head, Vector3(0, 1.12, 0.03), Vector3(0.32, 0.3, 0.3), 14)
	if goose:
		_ball(b, 1.0, Color("ff9a2e"), Vector3(0, 1.06, 0.33), Vector3(0.11, 0.07, 0.16), 8)   # beak
	_ball(b, 1.0, helm, Vector3(0, 1.3, 0.0), Vector3(0.34, 0.2, 0.34), 12)                     # helmet
	_cy(b, 0.0, 0.06, 0.18, helm.darkened(0.2), Vector3(0, 1.52, 0), Vector3.ZERO, 6)          # spike
	# cute eyes: ink dots with a white glint
	for sx in [-1.0, 1.0]:
		_ball(b, 1.0, INK, Vector3(sx * 0.11, 1.14, 0.28), Vector3(0.055, 0.075, 0.03), 6)
		_ball(b, 1.0, Color.WHITE, Vector3(sx * 0.11 + 0.015, 1.17, 0.305), Vector3(0.02, 0.02, 0.01), 4)
		_ball(b, 1.0, Color("ff9bb0"), Vector3(sx * 0.19, 1.06, 0.24), Vector3(0.05, 0.03, 0.02), 4)   # blush
	# arms + spear / bow
	_ball(b, 1.0, tunic.lightened(0.1), Vector3(-0.36, 0.62, 0.08), Vector3(0.1, 0.18, 0.1))
	_ball(b, 1.0, tunic.lightened(0.1), Vector3(0.36, 0.62, 0.08), Vector3(0.1, 0.18, 0.1))
	_cy(b, 0.03, 0.03, 1.7, DWOOD, Vector3(0.4, 0.9, 0.12), Vector3.ZERO, 5)
	_cy(b, 0.0, 0.08, 0.22, Color("dfe6ee"), Vector3(0.4, 1.86, 0.12), Vector3.ZERO, 5)
	_bx(b, Vector3(0.38, 0.26, 0.04), helm, Vector3(0.4, 1.5, 0.14))   # pennant
	var mesh := GM.commit(b)
	_cache[key] = mesh
	return mesh


## Trebuchet frame (static). The arm is a separate mesh (trebuchet_arm).
static func trebuchet_frame() -> ArrayMesh:
	var b := GM.begin()
	for sx in [-1.0, 1.0]:
		_bx(b, Vector3(0.5, 0.5, 7.0), DWOOD, Vector3(sx * 1.6, 0.6, 0))
		_bx(b, Vector3(0.45, 6.2, 0.45), WOOD, Vector3(sx * 1.6, 3.4, 0.9), Vector3(-14, 0, 0))
		_bx(b, Vector3(0.45, 6.2, 0.45), WOOD, Vector3(sx * 1.6, 3.4, -0.9), Vector3(14, 0, 0))
		for zz in [-2.8, 2.8]:
			_cy(b, 0.6, 0.6, 0.3, DWOOD, Vector3(sx * 1.95, 0.6, zz), Vector3(0, 0, 90), 10)
	_cy(b, 0.25, 0.25, 3.6, DWOOD, Vector3(0, 6.3, 0), Vector3(0, 0, 90), 8)
	_bx(b, Vector3(3.6, 0.3, 0.3), ATK2, Vector3(0, 1.0, 3.4))
	return GM.commit(b)


## Arm pivoting at its origin; long end toward -Z (sling), weight at +Z.
static func trebuchet_arm() -> ArrayMesh:
	var b := GM.begin()
	_bx(b, Vector3(0.4, 0.4, 9.0), WOOD.lightened(0.1), Vector3(0, 0, -2.5))
	_bx(b, Vector3(1.6, 1.6, 1.6), ATK, Vector3(0, -0.6, 2.2))   # counterweight box
	_bx(b, Vector3(1.7, 0.3, 1.7), ATK2, Vector3(0, 0.25, 2.2))
	_ball(b, 0.55, Color("ff6ad5"), Vector3(0, 0, -7.1))             # loaded flare
	return GM.commit(b)


## Rolling siege tower ~11 m tall with plum drapes and a goose flag.
static func siege_tower() -> ArrayMesh:
	var b := GM.begin()
	_bx(b, Vector3(4.2, 10.5, 4.2), WOOD, Vector3(0, 5.6, 0))
	for k in 4:
		_bx(b, Vector3(4.4, 0.3, 4.4), DWOOD, Vector3(0, 1.0 + k * 3.0, 0))
	_bx(b, Vector3(4.3, 6.5, 0.2), ATK, Vector3(0, 6.0, 2.2))       # front hide drape
	_ball(b, 1.0, ATK2, Vector3(0, 7.2, 2.35), Vector3(1.0, 1.0, 0.15), 12)
	_bx(b, Vector3(4.6, 0.9, 4.6), ATK2, Vector3(0, 11.2, 0))
	for sx in [-1.0, 1.0]:
		for zz in [-1.6, 1.6]:
			_cy(b, 0.9, 0.9, 0.4, DWOOD, Vector3(sx * 2.3, 0.9, zz), Vector3(0, 0, 90), 10)
	_bx(b, Vector3(3.6, 0.25, 4.0), DWOOD.lightened(0.1), Vector3(0, 10.0, 3.6), Vector3(-70, 0, 0))   # drawbridge (up)
	return GM.commit(b)


## Fire-ship decoy: a tiny raft with a straw-dummy sailor and a hay pile.
static func fire_raft() -> ArrayMesh:
	var b := GM.begin()
	for i in 5:
		_cy(b, 0.3, 0.3, 4.2, WOOD, Vector3((i - 2) * 0.6, 0.3, 0), Vector3(90, 0, 0), 6)
	_ball(b, 1.0, Color("e8c860"), Vector3(0, 0.9, -0.6), Vector3(1.1, 0.7, 1.0))
	_cy(b, 0.08, 0.08, 2.4, DWOOD, Vector3(0, 1.6, 0.8), Vector3.ZERO, 5)
	_bx(b, Vector3(1.4, 1.0, 0.06), DEF, Vector3(0.7, 2.3, 0.8))
	_ball(b, 1.0, Color("e8c860"), Vector3(0.6, 1.1, 1.0), Vector3(0.3, 0.45, 0.3))
	_ball(b, 1.0, Color("e8c860"), Vector3(0.6, 1.75, 1.0), Vector3(0.24, 0.24, 0.24))
	return GM.commit(b)


## Catapult (Shellguard): low cart with a spoon arm (static).
static func catapult() -> ArrayMesh:
	var b := GM.begin()
	_bx(b, Vector3(2.6, 0.5, 3.6), DWOOD, Vector3(0, 0.8, 0))
	for sx in [-1.0, 1.0]:
		for zz in [-1.3, 1.3]:
			_cy(b, 0.55, 0.55, 0.3, WOOD, Vector3(sx * 1.4, 0.55, zz), Vector3(0, 0, 90), 10)
		_bx(b, Vector3(0.3, 1.8, 0.3), WOOD, Vector3(sx * 0.9, 1.8, 0.4))
	_bx(b, Vector3(2.2, 0.3, 0.3), DEF, Vector3(0, 2.6, 0.4))
	_bx(b, Vector3(0.3, 0.3, 3.2), WOOD.lightened(0.1), Vector3(0, 1.4, -0.6), Vector3(-25, 0, 0))
	_ball(b, 1.0, WOOD, Vector3(0, 2.1, -2.0), Vector3(0.55, 0.25, 0.55))
	_ball(b, 0.4, Color("6ff0ff"), Vector3(0, 2.4, -2.0))
	return GM.commit(b)


## Wall cannon on a little cart (static).
static func cannon() -> ArrayMesh:
	var b := GM.begin()
	_bx(b, Vector3(1.2, 0.5, 1.6), DWOOD, Vector3(0, 0.45, 0))
	for sx in [-1.0, 1.0]:
		_cy(b, 0.4, 0.4, 0.2, WOOD, Vector3(sx * 0.7, 0.4, 0), Vector3(0, 0, 90), 8)
	_cy(b, 0.28, 0.36, 2.0, Color("3a3a4a"), Vector3(0, 0.95, 0.5), Vector3(80, 0, 0), 10)
	_cy(b, 0.32, 0.32, 0.12, DEF2, Vector3(0, 1.1, 1.4), Vector3(80, 0, 0), 10)
	return GM.commit(b)


## A smouldering half-sunk galleon wreck lying on a sandbar.
static func wreck() -> ArrayMesh:
	var b := GM.begin()
	_ball(b, 1.0, Color("5a3a26"), Vector3(0, 0.6, 0), Vector3(3.4, 2.0, 9.0), 14)
	_bx(b, Vector3(6.0, 0.4, 13.0), Color("7a5232"), Vector3(0, 2.0, 0))
	_bx(b, Vector3(6.2, 0.4, 13.2), Color("2a2230"), Vector3(0, 1.5, 0))   # scorch line
	_cy(b, 0.25, 0.32, 9.0, DWOOD, Vector3(0, 6.0, 1.0), Vector3(0, 0, 18), 6)   # snapped mast
	_bx(b, Vector3(0.1, 3.0, 2.6), ATK.darkened(0.3), Vector3(1.4, 7.0, 1.0), Vector3(0, 0, 18))   # torn sail
	_bx(b, Vector3(5.6, 2.2, 3.0), Color("6a4228"), Vector3(0, 3.0, -5.0))
	for i in 4:
		_bx(b, Vector3(0.3, 0.3, 2.0), Color("2a2230"), Vector3(-1.5 + i, 2.3, 3.0 + (i % 2)), Vector3(0, i * 25, 0))
	return GM.commit(b)
