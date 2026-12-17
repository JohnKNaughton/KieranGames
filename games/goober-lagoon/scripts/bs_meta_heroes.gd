extends RefCounted
## BIOSLOP SECRET HEROES (META): models for the Slop Lab's unlockable heroes, built with the same
## kit + rig as bs_heroes.gd (so pose(), muzzle(), hand_top(), set_head_scale()... all work).
##   const MetaHeroes = preload("res://scripts/bs_meta_heroes.gd")
##   MetaHeroes.ROSTER         roster entries in bs_roster.gd's format + "secret": <unlock id>
##   MetaHeroes.has(id) -> bool
##   MetaHeroes.build(id, color) -> Node3D      (same contract as bs_heroes.build)
##   MetaHeroes.portrait(id, slot) -> Array     ellipse recipe for bs_heroes.icon (same format as _portrait)
## The lobby shows them only when `Meta.hero_visible(id)` (bs_meta.gd) is true.

const H = preload("res://scripts/bs_heroes.gd")
const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const ROSTER := [
	{"id": "rudder", "name": "Old Rudder", "group": "secret", "secret": "hero_rudder",
		"blurb": "Goober Lagoon's talking seal-boat figurehead. Waddles into battle. Smells of varnish.",
		"main": Color("7d8794"), "accent": Color("1f3a6b"), "tint": "neckerchief",
		"voice": {"pitch": 0.65, "style": "old sea dog, gravelly, honking", "syl": ["arr", "hronk", "AHOY"]}, "height": 1.5},
	{"id": "golden_intern", "name": "The Golden Intern", "group": "secret", "secret": "hero_intern",
		"blurb": "So grateful to be rescued that they turned to solid gold. Still fetches coffee.",
		"main": Color("ffd23f"), "accent": Color("fff3a0"), "tint": "tie",
		"voice": {"pitch": 1.2, "style": "eager, sparkly, keeps saying thank you", "syl": ["thanks", "ooh", "shiny"]}, "height": 1.65},
	{"id": "slop_baron", "name": "The Slop Baron", "group": "secret", "secret": "hero_baron",
		"blurb": "Reformed (mostly). Brought his own moustache wax and a very small apology.",
		"main": Color("5b2a86"), "accent": Color("9bff3a"), "tint": "sash",
		"voice": {"pitch": 0.8, "style": "pompous villain, rolling Rs", "syl": ["mwah", "hrrm", "SLOP"]}, "height": 1.85},
	{"id": "slopling", "name": "Slopling", "group": "secret", "secret": "hero_slopling",
		"blurb": "What was left after the TRUE FINALE. It just wants a hug. And to shoot things.",
		"main": Color("9bff3a"), "accent": Color("ff4f7a"), "tint": "bow",
		"voice": {"pitch": 1.8, "style": "tiny gurgles, very happy", "syl": ["blip", "gloop", "hee"]}, "height": 1.3},
]

static var _cache := {}


static func has(id: String) -> bool:
	for e in ROSTER:
		if str(e["id"]) == id:
			return true
	return false


static func entry(id: String) -> Dictionary:
	for e in ROSTER:
		if str(e["id"]) == id:
			return e
	return {}


static func build(id: String, color: Color) -> Node3D:
	if not has(id):
		return H.build(id, color)
	var key := "%s|%s" % [id, color.to_html()]
	var k: Dictionary
	if _cache.has(key):
		k = _cache[key]
	else:
		k = _bake(id, color)
		_cache[key] = k
	var rig: Node3D = H._assemble(id, k)
	rig.set("height", float(entry(id).get("height", 1.7)))
	return rig


## Mirrors bs_heroes._bake's shared tail (face, hurt/happy eyes, legs, gun, commit).
static func _bake(id: String, col: Color) -> Dictionary:
	var k: Dictionary = H._new_k()
	k["col"] = col
	match id:
		"rudder": _rudder(k, col)
		"golden_intern": _intern(k, col)
		"slop_baron": _baron(k, col)
		"slopling": _slopling(k, col)
	# body bits are authored from the ground; the rig hangs the body at the hips, so shift it down to meet the legs
	var dy := float(k.get("dy", 0.0))
	if dy != 0.0:
		var bv: PackedVector3Array = k["b"]["v"]
		for i in bv.size():
			bv[i].y += dy
		k["b"]["v"] = bv
		k["hc"] = (k["hc"] as Vector3) + Vector3(0, dy, 0)
		if k.has("neck"):
			k["neck"] = float(k["neck"]) + dy
	var hc: Vector3 = k["hc"]
	var hr: float = k["hr"]
	var hs: Vector3 = k["hs"]
	var fo: Dictionary = k["fo"]
	var eo := hc + Vector3(0, 0, hr * hs.z * 0.85)
	CM.face(k["fb"], k["eb"], eo, hc, hr, hs, fo)
	var eu: float = fo.get("eu", 0.37)
	var ev: float = fo.get("ev", -0.05)
	var hb := GM.begin()
	var jb := GM.begin()
	for sx in [-1.0, 1.0]:
		var cx: float = eu * sx
		CM.stroke(hb, hc, hr, hs, [Vector2(cx + 0.1 * sx, ev + 0.07), Vector2(cx - 0.07 * sx, ev), Vector2(cx + 0.1 * sx, ev - 0.07)], hr * 0.05, H.INK, 0.014)
		CM.stroke(jb, hc, hr, hs, [Vector2(cx - 0.11, ev - 0.05), Vector2(cx, ev + 0.05), Vector2(cx + 0.11, ev - 0.05)], hr * 0.045, H.INK, 0.014)
	k["eo"] = eo
	k["m_body"] = GM.commit(k["b"])
	k["m_face"] = GM.commit(k["fb"])
	k["m_eyes"] = GM.commit(k["eb"])
	k["m_hurt"] = GM.commit(hb)
	k["m_happy"] = GM.commit(jb)
	H._bake_legs(k)
	H._bake_gun(k, col)
	for kk in ["b", "fb", "eb", "prop_b"]:
		k.erase(kk)
	return k


## Old Rudder: a chunky grey seal with a captain's hat, whiskers and a little ship's wheel on his back.
static func _rudder(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var seal := Color("7d8794")
	var belly := Color("c9cdd2")
	var wood := Color("9a6232")
	k["hip"] = 0.3
	CM.ball(b, 0.46, seal, Vector3(0, 0.42, 0), Vector3(1.0, 1.15, 0.95), Vector3.ZERO, 20)
	CM.ball(b, 0.34, belly, Vector3(0, 0.36, 0.16), Vector3(0.95, 1.1, 0.7))
	CM.ball(b, 0.16, seal, Vector3(0.0, 0.02, -0.38), Vector3(1.8, 0.5, 1.0), Vector3(25, 0, 0))     # tail flipper
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.11, seal.darkened(0.1), Vector3(0.42 * sx, 0.36, 0.05), Vector3(0.6, 1.6, 0.9), Vector3(0, 0, 30 * sx))   # side flippers
	CM.torus(b, 0.26, 0.36, col, Vector3(0, 0.78, 0.02), Vector3(8, 0, 0), Vector3(1, 1.5, 1))        # neckerchief
	CM.ball(b, 0.09, col, Vector3(0.0, 0.7, 0.33), Vector3(1.4, 0.8, 0.7))
	# the little ship's wheel on his back (he IS the figurehead)
	CM.torus(b, 0.2, 0.25, wood, Vector3(0, 0.55, -0.44), Vector3(90, 0, 0))
	for i in 4:
		CM.cyl(b, 0.02, 0.02, 0.56, wood.darkened(0.2), Vector3(0, 0.55, -0.45), Vector3(0, 0, i * 45.0), 6)
	var hc := Vector3(0, 1.08, 0.06)
	var hr := 0.32
	CM.ball(b, hr, seal, hc, Vector3(1.05, 0.95, 1.0))
	CM.ball(b, 0.15, belly, hc + Vector3(0, -0.1, 0.27), Vector3(1.3, 0.8, 0.8))                       # muzzle
	CM.ball(b, 0.06, Color("2a2a30"), hc + Vector3(0, -0.02, 0.36))                                     # nose
	for sx in [-1.0, 1.0]:
		for j in 2:
			CM.cyl(b, 0.008, 0.008, 0.26, Color("f4f1ea"), hc + Vector3(0.2 * sx, -0.1 - j * 0.05, 0.3), Vector3(0, 0, 90 + sx * (8 + j * 10)), 4)
	# captain's hat
	CM.cyl(b, 0.27, 0.29, 0.16, Color("1f3a6b"), hc + Vector3(0, 0.3, -0.02), Vector3(-8, 0, 0), 16)
	CM.cyl(b, 0.36, 0.36, 0.03, Color("152a4e"), hc + Vector3(0, 0.23, 0.04), Vector3(-8, 0, 0), 16)
	CM.ball(b, 0.06, Color("ffd23f"), hc + Vector3(0, 0.31, 0.27), Vector3(1.2, 1, 0.4))
	k["neck"] = 0.8
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = Vector3(1.05, 0.95, 1.0)
	k["fo"] = {"eu": 0.4, "ev": 0.12, "ew": 0.2, "eh": 0.24, "iris": Color("1a1a20"), "mood": "grin", "mouth_v": -0.5, "blush": Color("ff9a9a"), "brow": Color("e8e8e8"), "lash": false}
	k["leg"] = {"sep": 0.17, "r": 0.09, "pants": seal.darkened(0.15), "boot": seal.darkened(0.35), "boot_sc": Vector3(1.6, 0.45, 1.6)}
	k["arm"] = {"y": 0.5, "sw": 0.4, "r": 0.08, "sleeve": seal, "hand": seal.lightened(0.15)}
	k["gun"] = {"style": "blaster", "body": wood, "trim": Color("ffd23f")}


## The Golden Intern: a lab intern dipped in gold, goggles up, clipboard pocket, slot-coloured tie.
static func _intern(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var gold := Color("ffcc33")
	var shine := Color("fff3a0")
	k["hip"] = 0.5
	CM.cyl(b, 0.27, 0.33, 0.62, gold, Vector3(0, 0.62, 0), Vector3.ZERO, 16)                          # lab coat
	CM.cyl(b, 0.34, 0.36, 0.14, gold.darkened(0.1), Vector3(0, 0.3, 0), Vector3.ZERO, 16)               # coat hem
	CM.box(b, Vector3(0.08, 0.42, 0.04), shine, Vector3(0, 0.66, 0.29))                                  # placket
	CM.box(b, Vector3(0.07, 0.24, 0.03), col, Vector3(0, 0.78, 0.31))                                    # tie
	CM.box(b, Vector3(0.14, 0.1, 0.03), shine, Vector3(0.16, 0.74, 0.29))                                # pocket + pens
	CM.cyl(b, 0.012, 0.012, 0.1, Color("ff5a5a"), Vector3(0.13, 0.81, 0.3), Vector3.ZERO, 4)
	CM.cyl(b, 0.012, 0.012, 0.1, Color("4fa3ff"), Vector3(0.18, 0.81, 0.3), Vector3.ZERO, 4)
	var hc := Vector3(0, 1.23, 0)
	var hr := 0.3
	CM.ball(b, hr, gold.lightened(0.15), hc)
	CM.ball(b, 0.33, gold.darkened(0.15), hc + Vector3(0, 0.12, -0.05), Vector3(1.0, 0.6, 1.0))        # hair
	CM.torus(b, 0.29, 0.33, Color("6b5420"), hc + Vector3(0, 0.15, 0), Vector3(-10, 0, 0))              # goggle strap
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.08, 0.08, 0.06, Color("b0e8ff"), hc + Vector3(0.1 * sx, 0.24, 0.26), Vector3(70, 0, 0), 12)
	CM.ball(b, 0.05, shine, hc + Vector3(-0.18, 0.2, 0.2))                                              # sparkle
	k["neck"] = 0.95
	k["dy"] = -0.3
	k["hc"] = hc
	k["hr"] = hr
	k["fo"] = {"eu": 0.36, "ev": -0.02, "ew": 0.22, "eh": 0.28, "iris": Color("8a5a10"), "mood": "grin", "mouth_v": -0.42, "blush": Color("ffb070"), "brow": Color("8a6a10"), "lash": false}
	k["leg"] = {"sep": 0.12, "r": 0.075, "pants": gold.darkened(0.25), "boot": Color("6b5420"), "boot_sc": Vector3(1.0, 0.6, 1.35)}
	k["arm"] = {"y": 0.48, "sw": 0.3, "r": 0.07, "sleeve": gold, "hand": gold.lightened(0.2)}
	k["gun"] = {"style": "blaster", "body": gold.darkened(0.3), "trim": shine}


## The Slop Baron: tall purple coat, top hat, monocle, a moustache you could hang laundry on.
static func _baron(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var coat := Color("5b2a86")
	var skin := Color("d9f2c0")
	var slime := Color("9bff3a")
	k["hip"] = 0.55
	CM.cyl(b, 0.3, 0.38, 0.75, coat, Vector3(0, 0.72, 0), Vector3.ZERO, 16)
	CM.cyl(b, 0.38, 0.44, 0.24, coat.darkened(0.15), Vector3(0, 0.3, 0), Vector3.ZERO, 16)             # coat tails
	CM.box(b, Vector3(0.12, 0.6, 0.04), Color("f4f1ea"), Vector3(0, 0.75, 0.33))                        # shirt front
	CM.box(b, Vector3(0.62, 0.11, 0.05), col, Vector3(0, 0.72, 0.32), Vector3(0, 0, -32))              # sash
	for i in 3:
		CM.ball(b, 0.03, Color("ffd23f"), Vector3(-0.08, 0.92 - i * 0.14, 0.35))
	CM.ball(b, 0.08, slime, Vector3(0.2, 0.95, 0.3), Vector3(1, 1, 0.5))                                 # slop medal
	var hc := Vector3(0, 1.36, 0)
	var hr := 0.3
	CM.ball(b, hr, skin, hc, Vector3(0.95, 1.05, 1.0))
	for sx in [-1.0, 1.0]:                                                                                # moustache
		CM.ball(b, 0.09, Color("2a1a30"), hc + Vector3(0.13 * sx, -0.12, 0.27), Vector3(1.9, 0.6, 0.7), Vector3(0, 0, -18 * sx))
		CM.ball(b, 0.05, Color("2a1a30"), hc + Vector3(0.3 * sx, -0.06, 0.22), Vector3(1, 1, 1))
	CM.torus(b, 0.07, 0.09, Color("ffd23f"), hc + Vector3(0.13, 0.04, 0.3), Vector3(90, 0, 0))         # monocle
	CM.cyl(b, 0.2, 0.22, 0.42, Color("1d1424"), hc + Vector3(0, 0.45, -0.02), Vector3(-6, 0, 0), 16)    # top hat
	CM.cyl(b, 0.34, 0.34, 0.03, Color("1d1424"), hc + Vector3(0, 0.25, 0.0), Vector3(-6, 0, 0), 16)
	CM.cyl(b, 0.215, 0.225, 0.07, slime, hc + Vector3(0, 0.3, -0.01), Vector3(-6, 0, 0), 16)            # slime hat band
	k["neck"] = 1.1
	k["dy"] = -0.26
	k["hc"] = hc
	k["hr"] = hr
	k["hs"] = Vector3(0.95, 1.05, 1.0)
	k["fo"] = {"eu": 0.34, "ev": 0.06, "ew": 0.19, "eh": 0.22, "iris": Color("6a1a8a"), "mood": "grin", "mouth_v": -0.5, "blush": Color("c8e8a0"), "brow": Color("2a1a30"), "lash": false}
	k["leg"] = {"sep": 0.13, "r": 0.07, "pants": Color("2a1a30"), "boot": Color("120c16"), "boot_sc": Vector3(1.0, 0.6, 1.5)}
	k["arm"] = {"y": 0.6, "sw": 0.33, "r": 0.075, "sleeve": coat, "hand": Color("f4f1ea")}
	k["gun"] = {"style": "blaster", "body": coat.darkened(0.3), "trim": slime}


## Slopling: a small, very happy blob of leftover slop with a bow and a sprout.
static func _slopling(k: Dictionary, col: Color) -> void:
	var b: Dictionary = k["b"]
	var goo := Color("9bff3a")
	var deep := Color("4fc21f")
	k["hip"] = 0.26
	CM.ball(b, 0.38, goo, Vector3(0, 0.26, 0), Vector3(1.15, 0.85, 1.05), Vector3.ZERO, 20)          # body blob
	for p in [Vector3(0.34, 0.08, 0.2), Vector3(-0.36, 0.1, 0.14), Vector3(0.1, 0.02, 0.34), Vector3(-0.15, 0.04, -0.3), Vector3(0.28, 0.06, -0.24)]:
		CM.ball(b, 0.12, goo, p, Vector3(0.9, 1.4, 0.9))
	for p in [Vector3(0.24, 0.36, 0.3), Vector3(-0.3, 0.22, 0.28), Vector3(0.05, 0.1, 0.4)]:
		CM.ball(b, 0.06, deep, p, Vector3(1, 1, 0.5))
	var hc := Vector3(0, 0.84, 0.06)
	var hr := 0.34
	CM.ball(b, hr, goo, hc, Vector3(1.05, 0.95, 1.0), Vector3.ZERO, 20)                                 # head blob
	CM.ball(b, 0.2, goo, hc + Vector3(0, -0.26, 0), Vector3(1.4, 0.6, 1.2))                              # gloopy neck
	CM.ball(b, 0.06, deep, hc + Vector3(0, 0.38, -0.05))
	CM.cyl(b, 0.02, 0.02, 0.18, Color("4fa83d"), hc + Vector3(0, 0.46, -0.05), Vector3.ZERO, 6)        # sprout
	CM.ball(b, 0.07, Color("4fa83d"), hc + Vector3(0.07, 0.56, -0.05), Vector3(1.6, 0.6, 0.8), Vector3(0, 0, 25))
	for sx in [-1.0, 1.0]:                                                                                # bow
		CM.ball(b, 0.09, col, hc + Vector3(0.18 + 0.1 * sx, 0.3, 0.05), Vector3(1.3, 0.9, 0.6), Vector3(0, 0, 25 * sx))
	CM.ball(b, 0.05, col.darkened(0.2), hc + Vector3(0.18, 0.3, 0.08))
	k["neck"] = 0.56
	k["hs"] = Vector3(1.05, 0.95, 1.0)
	k["hc"] = hc
	k["hr"] = hr
	k["fo"] = {"eu": 0.36, "ev": 0.05, "ew": 0.27, "eh": 0.34, "iris": Color("ff4f7a"), "mood": "grin", "mouth_v": -0.45, "blush": Color("ff8fb0"), "lash": false}
	k["leg"] = {"sep": 0.15, "r": 0.08, "pants": goo.darkened(0.1), "boot": deep, "boot_sc": Vector3(1.2, 0.5, 1.4)}
	k["arm"] = {"y": 0.36, "sw": 0.38, "r": 0.07, "sleeve": goo, "hand": goo.lightened(0.2)}
	k["gun"] = {"style": "blaster", "body": Color("ff4f7a").darkened(0.3), "trim": goo.lightened(0.3)}


## bs_heroes.icon ellipse recipe: [cx, cy, rx, ry, colour] in -1..1, y up.
static func portrait(id: String, slot: Color) -> Array:
	match id:
		"rudder":
			return [[0.0, -0.1, 0.62, 0.58, Color("7d8794")], [0.0, -0.3, 0.3, 0.2, Color("c9cdd2")], [0.0, -0.22, 0.08, 0.06, Color("2a2a30")],
				[-0.22, 0.02, 0.09, 0.12, H.INK], [0.22, 0.02, 0.09, 0.12, H.INK], [0.0, 0.5, 0.5, 0.14, Color("1f3a6b")], [0.0, 0.58, 0.08, 0.06, Color("ffd23f")]]
		"golden_intern":
			return [[0.0, 0.32, 0.56, 0.36, Color("d9a520")], [0.0, -0.08, 0.52, 0.56, Color("ffdd66")], [-0.2, 0.36, 0.13, 0.1, Color("b0e8ff")], [0.2, 0.36, 0.13, 0.1, Color("b0e8ff")],
				[-0.2, -0.04, 0.08, 0.11, H.INK], [0.2, -0.04, 0.08, 0.11, H.INK], [0.0, -0.36, 0.16, 0.06, Color("8a5a10")]]
		"slop_baron":
			return [[0.0, -0.12, 0.48, 0.56, Color("d9f2c0")], [0.0, 0.52, 0.42, 0.3, Color("1d1424")], [0.0, 0.32, 0.5, 0.07, Color("9bff3a")],
				[-0.2, -0.02, 0.07, 0.09, H.INK], [0.2, -0.02, 0.11, 0.12, Color("ffd23f")], [0.2, -0.02, 0.06, 0.08, H.INK], [0.0, -0.3, 0.42, 0.08, Color("2a1a30")]]
		"slopling":
			return [[0.0, -0.1, 0.66, 0.6, Color("9bff3a")], [-0.24, 0.0, 0.14, 0.17, H.INK], [0.24, 0.0, 0.14, 0.17, H.INK], [-0.21, 0.05, 0.05, 0.06, Color.WHITE],
				[0.27, 0.05, 0.05, 0.06, Color.WHITE], [0.34, 0.48, 0.2, 0.12, slot], [0.0, -0.32, 0.14, 0.07, Color("ff4f7a")]]
	return []
