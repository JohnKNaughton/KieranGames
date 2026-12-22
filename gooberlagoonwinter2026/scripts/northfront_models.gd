extends RefCounted
## Baked meshes for the Northern Front (northfront.gd). Each builder returns
## ONE vertex-colour ArrayMesh (GfxMesh) and is cached, so a MultiMesh of
## them is 2 draw calls (body + ink). Everything faces +Z.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const BM = preload("res://scripts/battle_models.gd")

const ATK := BM.ATK          # Honking Armada plum
const ATK2 := BM.ATK2        # gold
const DEF := BM.DEF          # Shellguard teal
const DEF2 := BM.DEF2        # cream
const WOOD := BM.WOOD
const DWOOD := BM.DWOOD
const INK := BM.INK
const GOOSE := Color("fbfbf8")
const BEAK := Color("ff9a2e")
const TURTLE := Color("8fd16a")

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


static func _eyes(b: Dictionary, y: float, z: float, sp: float = 0.11) -> void:
	for sx in [-1.0, 1.0]:
		_ball(b, 1.0, INK, Vector3(sx * sp, y, z), Vector3(0.055, 0.075, 0.03), 6)
		_ball(b, 1.0, Color.WHITE, Vector3(sx * sp + 0.015, y + 0.03, z + 0.025), Vector3(0.02, 0.02, 0.01), 4)
		_ball(b, 1.0, Color("ff9bb0"), Vector3(sx * (sp + 0.08), y - 0.08, z - 0.04), Vector3(0.05, 0.03, 0.02), 4)


## Goose knight on a round little pony, lance couched, ~2.6 m tall.
static func knight() -> ArrayMesh:
	if _cache.has("knight"):
		return _cache["knight"]
	var b := GM.begin()
	var pony := Color("c8843a")
	# pony: barrel body, four stubby legs, head, mane, plum caparison
	_ball(b, 1.0, pony, Vector3(0, 1.0, 0), Vector3(0.55, 0.5, 0.95), 12)
	for sx in [-1.0, 1.0]:
		for zz in [-0.55, 0.55]:
			_cy(b, 0.13, 0.15, 0.7, pony.darkened(0.15), Vector3(sx * 0.3, 0.38, zz))
			_ball(b, 1.0, INK, Vector3(sx * 0.3, 0.06, zz), Vector3(0.16, 0.08, 0.18), 6)
	_ball(b, 1.0, pony, Vector3(0, 1.55, 0.95), Vector3(0.3, 0.32, 0.42), 10)
	_ball(b, 1.0, pony.lightened(0.25), Vector3(0, 1.45, 1.28), Vector3(0.2, 0.18, 0.16), 8)   # muzzle
	_eyes(b, 1.66, 1.2, 0.16)
	for sx in [-1.0, 1.0]:
		_cy(b, 0.0, 0.07, 0.22, pony.darkened(0.2), Vector3(sx * 0.14, 1.9, 0.9))   # ears
	_bx(b, Vector3(0.12, 0.35, 0.8), Color("5a3a22"), Vector3(0, 1.62, 0.55))      # mane
	_bx(b, Vector3(1.18, 0.55, 1.3), ATK, Vector3(0, 0.85, -0.05))                  # caparison
	_bx(b, Vector3(1.2, 0.1, 1.32), ATK2, Vector3(0, 0.6, -0.05))
	_ball(b, 1.0, ATK2, Vector3(0.6, 0.9, 0.0), Vector3(0.05, 0.22, 0.22), 8)       # goose crest on the cloth
	_ball(b, 1.0, ATK2, Vector3(-0.6, 0.9, 0.0), Vector3(0.05, 0.22, 0.22), 8)
	_cy(b, 0.05, 0.12, 0.5, Color("5a3a22"), Vector3(0, 0.95, -0.95), Vector3(-50, 0, 0), 6)    # tail
	# goose rider
	_ball(b, 1.0, ATK, Vector3(0, 1.75, -0.05), Vector3(0.34, 0.36, 0.3), 12)
	_ball(b, 1.0, GOOSE, Vector3(0, 2.25, 0.05), Vector3(0.28, 0.27, 0.27), 12)
	_ball(b, 1.0, BEAK, Vector3(0, 2.19, 0.33), Vector3(0.1, 0.06, 0.15), 8)
	_eyes(b, 2.27, 0.26, 0.1)
	_ball(b, 1.0, Color("dfe6ee"), Vector3(0, 2.43, 0.0), Vector3(0.31, 0.2, 0.31), 12)   # helm
	_bx(b, Vector3(0.06, 0.32, 0.5), Color("ff6ad5"), Vector3(0, 2.68, -0.05))            # plume
	# couched lance with a soft pillow tip + shield
	_cy(b, 0.05, 0.09, 3.2, Color("ffe08a"), Vector3(0.42, 1.85, 1.2), Vector3(84, 0, 0), 6)
	_ball(b, 1.0, Color("ff8ad8"), Vector3(0.42, 1.98, 2.8), Vector3(0.22, 0.22, 0.22), 8)
	_cy(b, 0.42, 0.42, 0.08, ATK2, Vector3(-0.42, 1.8, 0.1), Vector3(0, 0, 90), 12)
	_ball(b, 1.0, ATK, Vector3(-0.47, 1.8, 0.1), Vector3(0.03, 0.22, 0.22), 8)
	var m := GM.commit(b)
	_cache["knight"] = m
	return m


## Shellguard pikeman: turtle with a tall shield and a long pike (foam tip).
static func pikeman() -> ArrayMesh:
	if _cache.has("pike"):
		return _cache["pike"]
	var b := GM.begin()
	_ball(b, 1.0, Color("3b3348"), Vector3(-0.15, 0.15, 0), Vector3(0.16, 0.16, 0.2))
	_ball(b, 1.0, Color("3b3348"), Vector3(0.15, 0.15, 0), Vector3(0.16, 0.16, 0.2))
	_ball(b, 1.0, DEF, Vector3(0, 0.55, 0), Vector3(0.38, 0.42, 0.34), 12)
	_ball(b, 1.0, DEF.darkened(0.25), Vector3(0, 0.62, -0.22), Vector3(0.42, 0.45, 0.28), 12)
	_ball(b, 1.0, TURTLE, Vector3(0, 1.12, 0.03), Vector3(0.32, 0.3, 0.3), 14)
	_eyes(b, 1.14, 0.28)
	_ball(b, 1.0, DEF2, Vector3(0, 1.3, 0.0), Vector3(0.34, 0.2, 0.34), 12)
	# kite shield
	_bx(b, Vector3(0.9, 1.15, 0.12), DEF2, Vector3(-0.15, 0.7, 0.42))
	_bx(b, Vector3(0.6, 0.8, 0.14), DEF, Vector3(-0.15, 0.72, 0.43))
	_ball(b, 1.0, DEF2, Vector3(-0.15, 0.78, 0.5), Vector3(0.16, 0.16, 0.05), 8)
	# pike, levelled forward
	_cy(b, 0.035, 0.035, 4.2, DWOOD, Vector3(0.36, 0.95, 1.3), Vector3(78, 0, 0), 5)
	_ball(b, 1.0, Color("bff3ee"), Vector3(0.36, 1.38, 3.35), Vector3(0.18, 0.18, 0.18), 8)
	var m := GM.commit(b)
	_cache["pike"] = m
	return m


## Turtle wizard: starry pointed hat, robe, staff (orb drawn as a glow).
static func wizard() -> ArrayMesh:
	if _cache.has("wiz"):
		return _cache["wiz"]
	var b := GM.begin()
	var robe := Color("4a5ad8")
	_cy(b, 0.25, 0.48, 1.0, robe, Vector3(0, 0.5, 0), Vector3.ZERO, 12)
	_ball(b, 1.0, DEF.darkened(0.25), Vector3(0, 0.75, -0.25), Vector3(0.42, 0.45, 0.28), 12)
	_ball(b, 1.0, TURTLE, Vector3(0, 1.22, 0.03), Vector3(0.32, 0.3, 0.3), 14)
	_eyes(b, 1.24, 0.28)
	_bx(b, Vector3(0.36, 0.3, 0.1), Color("eef6ff"), Vector3(0, 1.0, 0.25))      # beard
	_cy(b, 0.6, 0.6, 0.06, robe.darkened(0.2), Vector3(0, 1.4, 0), Vector3.ZERO, 14)
	_cy(b, 0.0, 0.36, 1.1, robe, Vector3(0, 1.98, -0.05), Vector3(-10, 0, 0), 12)
	for k in 4:
		var a := k * 1.7
		_ball(b, 1.0, Color("ffe066"), Vector3(cos(a) * 0.22, 1.65 + k * 0.17, sin(a) * 0.2 + 0.02), Vector3(0.06, 0.06, 0.06), 4)
	_cy(b, 0.04, 0.05, 2.0, DWOOD, Vector3(0.5, 1.0, 0.25), Vector3.ZERO, 5)
	_cy(b, 0.14, 0.05, 0.2, ATK2, Vector3(0.5, 2.0, 0.25), Vector3.ZERO, 6)
	var m := GM.commit(b)
	_cache["wiz"] = m
	return m


## A giant festival kite with a goose sky-mage riding it. Sail faces +Z,
## ~7 m tall; the rider stands on the cross-spar.
static func kite() -> ArrayMesh:
	if _cache.has("kite"):
		return _cache["kite"]
	var b := GM.begin()
	var a := Vector3(0, 4.2, 0)
	var r := Vector3(2.6, 0.6, 0)
	var l := Vector3(-2.6, 0.6, 0)
	var d := Vector3(0, -3.0, 0)
	var cols := [ATK, Color("ff6ad5"), ATK2, Color("a37cff")]
	var c0 := Vector3(0, 0.6, 0.05)
	GM.tri(b, a, r, c0, cols[0])
	GM.tri(b, r, d, c0, cols[1])
	GM.tri(b, d, l, c0, cols[0])
	GM.tri(b, l, a, c0, cols[2])
	GM.tri(b, a, c0, r, cols[0])
	GM.tri(b, r, c0, d, cols[1])
	GM.tri(b, d, c0, l, cols[0])
	GM.tri(b, l, c0, a, cols[2])
	_cy(b, 0.06, 0.06, 7.2, DWOOD, Vector3(0, 0.6, 0.12), Vector3.ZERO, 5)
	_cy(b, 0.06, 0.06, 5.2, DWOOD, Vector3(0, 0.6, 0.12), Vector3(0, 0, 90), 5)
	for k in 5:
		_bx(b, Vector3(0.5, 0.3, 0.05), cols[k % 4], Vector3(sin(k * 1.3) * 0.4, -3.4 - k * 0.6, 0.0), Vector3(0, 0, 20 * sin(k)))
	# goose mage on the front, hat and all
	var y := 0.65
	_ball(b, 1.0, Color("a37cff"), Vector3(0, y + 0.45, 0.5), Vector3(0.34, 0.4, 0.3), 12)
	_ball(b, 1.0, GOOSE, Vector3(0, y + 0.98, 0.55), Vector3(0.28, 0.27, 0.27), 12)
	_ball(b, 1.0, BEAK, Vector3(0, y + 0.93, 0.84), Vector3(0.1, 0.06, 0.15), 8)
	_eyes(b, y + 1.0, 0.77, 0.1)
	_cy(b, 0.0, 0.32, 0.9, Color("a37cff").darkened(0.25), Vector3(0, y + 1.55, 0.5), Vector3(-12, 0, 0), 10)
	_cy(b, 0.5, 0.5, 0.05, Color("a37cff").darkened(0.25), Vector3(0, y + 1.15, 0.55), Vector3.ZERO, 12)
	var m := GM.commit(b)
	_cache["kite"] = m
	return m


## Battering ram cart with a big rubber-duck head (it squeaks, it bonks).
static func ram() -> ArrayMesh:
	if _cache.has("ram"):
		return _cache["ram"]
	var b := GM.begin()
	_bx(b, Vector3(2.6, 0.4, 6.0), DWOOD, Vector3(0, 0.9, 0))
	for sx in [-1.0, 1.0]:
		for zz in [-2.0, 2.0]:
			_cy(b, 0.7, 0.7, 0.3, WOOD, Vector3(sx * 1.4, 0.7, zz), Vector3(0, 0, 90), 10)
		_bx(b, Vector3(0.2, 2.4, 0.2), WOOD, Vector3(sx * 1.1, 2.2, -1.8))
		_bx(b, Vector3(0.2, 2.4, 0.2), WOOD, Vector3(sx * 1.1, 2.2, 1.8))
	_bx(b, Vector3(2.6, 0.25, 4.4), ATK, Vector3(0, 3.45, 0), Vector3(0, 0, 0))     # canopy
	_bx(b, Vector3(2.7, 0.12, 4.5), ATK2, Vector3(0, 3.6, 0))
	_cy(b, 0.42, 0.42, 6.4, WOOD.lightened(0.15), Vector3(0, 2.0, 0.6), Vector3(90, 0, 0), 10)
	_ball(b, 1.0, Color("ffd23f"), Vector3(0, 2.25, 4.1), Vector3(0.85, 0.8, 0.8), 12)   # duck head
	_ball(b, 1.0, BEAK, Vector3(0, 2.05, 4.85), Vector3(0.45, 0.18, 0.4), 10)
	for sx in [-1.0, 1.0]:
		_ball(b, 1.0, INK, Vector3(sx * 0.38, 2.5, 4.7), Vector3(0.1, 0.13, 0.05), 6)
	var m := GM.commit(b)
	_cache["ram"] = m
	return m


## Floating practice target: a raft with a bullseye board.
static func target_raft() -> ArrayMesh:
	if _cache.has("tgt"):
		return _cache["tgt"]
	var b := GM.begin()
	_bx(b, Vector3(4.0, 0.5, 4.0), WOOD, Vector3(0, 0.1, 0))
	for k in 4:
		var rr := 1.8 - k * 0.42
		_cy(b, rr, rr, 0.12, [Color("ffffff"), Color("e0453a"), Color("ffffff"), Color("e0453a")][k], Vector3(0, 2.4, 0.06 * k), Vector3(90, 0, 0), 16)
	_bx(b, Vector3(0.3, 2.4, 0.3), DWOOD, Vector3(0, 1.2, -0.3))
	var m := GM.commit(b)
	_cache["tgt"] = m
	return m


## Stack of glitter-smouldering hay bales (smoke source).
static func haystack() -> ArrayMesh:
	if _cache.has("hay"):
		return _cache["hay"]
	var b := GM.begin()
	_cy(b, 1.2, 1.6, 1.5, Color("e8c860"), Vector3(0, 0.75, 0), Vector3.ZERO, 12)
	_cy(b, 0.0, 1.25, 1.2, Color("dcb84e"), Vector3(0, 2.1, 0), Vector3.ZERO, 12)
	_ball(b, 1.0, Color("ff8ad8"), Vector3(0.8, 1.2, 0.9), Vector3(0.4, 0.3, 0.1), 6)
	var m := GM.commit(b)
	_cache["hay"] = m
	return m


## Tent for the camps (stripe colours by faction).
static func tent(a: Color, c: Color) -> ArrayMesh:
	var key := "tent" + a.to_html() + c.to_html()
	if _cache.has(key):
		return _cache[key]
	var b := GM.begin()
	_cy(b, 0.0, 2.4, 3.0, a, Vector3(0, 1.5, 0), Vector3.ZERO, 10)
	_cy(b, 2.42, 2.42, 0.4, c, Vector3(0, 0.3, 0), Vector3.ZERO, 10)
	_cy(b, 0.06, 0.06, 1.0, DWOOD, Vector3(0, 3.4, 0), Vector3.ZERO, 5)
	_bx(b, Vector3(0.7, 0.4, 0.04), c, Vector3(0.35, 3.7, 0))
	var m := GM.commit(b)
	_cache[key] = m
	return m
