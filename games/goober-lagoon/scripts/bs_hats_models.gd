extends RefCounted
## BIOSLOP HATS (HATS agent): the procedural hat models. Chunky, 2-4 colours, ink outlines,
## baked into one vertex-colour mesh per hat (+ a flat face mesh for hats with eyes), same kit as
## the heroes (char_models.gd).
##   const HM = preload("res://scripts/bs_hats_models.gd")
##   HM.build(id) -> Node3D   the hat, base at y = 0, sized for a head ~0.8 m wide
##                            (bs_hats.gd scales/places it on each hero's head)
## Some hats move: a spinning propeller, a bobbing halo, a wobbling candle flame (HatLife).

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const INK := Color(0.10, 0.07, 0.13)
const GOLD := Color("ffd23f")
const WHITE := Color("fbf6ec")

static var _cache := {}


## A tiny animator: spins `spin`, bobs `bob`.
class HatLife extends Node3D:
	var spin: Node3D
	var spin_speed := 9.0
	var bob: Node3D
	var bob_y := 0.0
	var t := 0.0

	func _process(delta: float) -> void:
		t += delta
		if spin != null:
			spin.rotation.y += delta * spin_speed
		if bob != null:
			bob.position.y = bob_y + sin(t * 2.6) * 0.035


static func build(id: String) -> Node3D:
	var root := HatLife.new()
	root.name = "Hat"
	if id == "" or id == "none":
		return root
	if id == "pip":
		# a grotto friend as a hat: Pip Countdown rides along (the real friend model)
		var npcs = load("res://scripts/bs_grotto_npcs.gd")
		var f: Node3D = npcs.build("pip")
		f.scale = Vector3.ONE * 0.42
		f.position = Vector3(0, -0.04, 0)
		root.add_child(f)
		return root
	if not _cache.has(id):
		_cache[id] = _bake(id)
	var k: Dictionary = _cache[id]
	if k.get("body") != null:
		CM.place(root, k["body"], "body", "HatBody")
	if k.get("flat") != null:
		CM.place(root, k["flat"], "flat", "HatFace")
	if k.get("spin") != null:
		var sp := Node3D.new()
		sp.name = "HatSpin"
		sp.position = k["spin_at"]
		root.add_child(sp)
		CM.place(sp, k["spin"], "body", "")
		root.spin = sp
		root.spin_speed = float(k.get("spin_speed", 9.0))
	if k.get("bob") != null:
		var bb := Node3D.new()
		bb.name = "HatBob"
		bb.position = k["bob_at"]
		root.add_child(bb)
		CM.place(bb, k["bob"], "body", "")
		root.bob = bb
		root.bob_y = (k["bob_at"] as Vector3).y
	return root


static func _bake(id: String) -> Dictionary:
	var b := GM.begin()
	var fb := GM.begin()
	var k := {"nf": 0}
	match id:
		"propeller": _propeller(b, k)
		"cone": _cone(b)
		"chef": _chef(b)
		"party": _party(b)
		"crown": _crown(b)
		"viking": _viking(b)
		"cake": _cake(b, k)
		"fish": _fish(b, fb, k)
		"halo": _halo(b, k)
		"bucket": _bucket(b)
		"stack": _stack(b)
		"tophat": _tophat(b)
		"pirate": _pirate(b, fb, k)
		"wizard": _wizard(b)
		"cowboy": _cowboy(b)
		"duck": _duck(b, fb, k)
		"pot": _pot(b)
		"bunny": _bunny(b)
		"unicorn": _unicorn(b)
		"pineapple": _pineapple(b)
		_: _party(b)
	k["body"] = GM.commit(b)
	k["flat"] = GM.commit(fb) if int(k["nf"]) > 0 else null
	return k


static func _eye(fb: Dictionary, k: Dictionary, p: Vector3, n: Vector3, r: float) -> void:
	CM.dot(fb, p, n, r, r, INK, 0.0)
	CM.dot(fb, p, n, r * 0.38, r * 0.38, Color.WHITE, 0.004, r * 0.3, r * 0.3)
	k["nf"] = int(k["nf"]) + 1


# ------------------------------------------------------------------ the free hats

static func _propeller(b: Dictionary, k: Dictionary) -> void:
	var red := Color("e8453c")
	var blue := Color("3f7fe0")
	CM.ball(b, 0.4, red, Vector3(0, -0.1, 0), Vector3(1.0, 0.62, 1.0), Vector3.ZERO, 20)
	for a in 2:   # two blue panels so it reads as a beanie
		CM.ball(b, 0.401, blue, Vector3(0, -0.1, 0), Vector3(0.45, 0.625, 1.003), Vector3(0, 90 * a, 0), 20)
	CM.torus(b, 0.36, 0.43, GOLD, Vector3(0, -0.1, 0))
	CM.ball(b, 0.2, red, Vector3(0, 0.05, 0.3), Vector3(1.2, 0.18, 0.9))          # a little brim
	CM.cyl(b, 0.035, 0.035, 0.2, Color("9aa4b4"), Vector3(0, 0.22, 0))
	var pb := GM.begin()
	CM.ball(pb, 0.06, GOLD, Vector3.ZERO)
	for sx in [-1.0, 1.0]:
		CM.ball(pb, 0.26, [Color("ffd23f"), Color("4fd2ff")][int(sx > 0)], Vector3(sx * 0.24, 0, 0), Vector3(1.0, 0.1, 0.32), Vector3(12 * sx, 0, 0))
	k["spin"] = GM.commit(pb)
	k["spin_at"] = Vector3(0, 0.33, 0)


static func _cone(b: Dictionary) -> void:
	var orange := Color("ff7a1f")
	CM.box(b, Vector3(0.66, 0.07, 0.66), orange.darkened(0.15), Vector3(0, 0.03, 0))
	CM.cyl(b, 0.05, 0.27, 0.7, orange, Vector3(0, 0.41, 0), Vector3.ZERO, 18)
	CM.cyl(b, 0.142, 0.188, 0.11, WHITE, Vector3(0, 0.33, 0), Vector3.ZERO, 18)
	CM.cyl(b, 0.085, 0.118, 0.08, WHITE, Vector3(0, 0.56, 0), Vector3.ZERO, 18)


static func _chef(b: Dictionary) -> void:
	CM.cyl(b, 0.3, 0.3, 0.22, WHITE, Vector3(0, 0.08, 0), Vector3.ZERO, 18)
	CM.torus(b, 0.27, 0.33, Color("e8e0d0"), Vector3(0, 0.0, 0))
	for i in 5:
		var a := i * TAU / 5.0
		CM.ball(b, 0.17, WHITE, Vector3(cos(a) * 0.17, 0.3, sin(a) * 0.17))
	CM.ball(b, 0.19, WHITE, Vector3(0, 0.38, 0))


static func _party(b: Dictionary) -> void:
	var pink := Color("ff6ab4")
	CM.cyl(b, 0.0, 0.26, 0.62, pink, Vector3(0, 0.3, 0), Vector3(0, 0, -6), 18)
	var dots := [GOLD, Color("4fd2ff"), Color("9bff3a"), GOLD, Color("4fd2ff"), Color("9bff3a")]
	for i in dots.size():
		var a := i * TAU / 6.0 + 0.4
		var y := 0.12 + float(i % 3) * 0.14
		var r := 0.26 * (1.0 - (y + 0.01) / 0.62) + 0.01
		CM.ball(b, 0.045, dots[i], Vector3(cos(a) * r - y * 0.1, y, sin(a) * r))
	CM.ball(b, 0.08, GOLD, Vector3(-0.065, 0.62, 0))
	CM.torus(b, 0.22, 0.28, GOLD, Vector3(0, 0.02, 0), Vector3(0, 0, -6))


# ------------------------------------------------------------------ earned hats

static func _crown(b: Dictionary) -> void:
	var gold := Color("ffc82e")
	CM.cyl(b, 0.3, 0.3, 0.2, gold, Vector3(0, 0.08, 0), Vector3.ZERO, 20)
	for i in 5:
		var a := i * TAU / 5.0
		CM.cyl(b, 0.0, 0.09, 0.22, gold, Vector3(cos(a) * 0.27, 0.28, sin(a) * 0.27), Vector3.ZERO, 8)
		CM.ball(b, 0.04, gold.lightened(0.4), Vector3(cos(a) * 0.27, 0.4, sin(a) * 0.27))
	var gems := [Color("ff3a5a"), Color("3a8aff"), Color("3aff9a"), Color("ff3a5a"), Color("3a8aff")]
	for i in 5:
		var a := i * TAU / 5.0 + TAU / 10.0
		CM.ball(b, 0.05, gems[i], Vector3(cos(a) * 0.3, 0.09, sin(a) * 0.3), Vector3(1, 1, 0.6))
	CM.torus(b, 0.27, 0.33, gold.darkened(0.2), Vector3(0, -0.01, 0))


static func _viking(b: Dictionary) -> void:
	var steel := Color("a8b4c4")
	var horn := Color("f4e8cc")
	CM.ball(b, 0.4, steel, Vector3(0, -0.12, 0), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 20)
	CM.torus(b, 0.36, 0.44, Color("b07a3a"), Vector3(0, -0.12, 0))
	CM.box(b, Vector3(0.07, 0.4, 0.04), Color("b07a3a"), Vector3(0, 0.03, 0.35), Vector3(-30, 0, 0))
	for sx in [-1.0, 1.0]:
		# chunky horns: out to the side, then curling up (tapering balls along a curve)
		for s in 7:
			var u := float(s) / 6.0
			var p := Vector3(sx * (0.34 + u * 0.2 - u * u * 0.06), -0.02 + u * u * 0.34, 0)
			CM.ball(b, 0.1 * (1.0 - u * 0.7), horn, p)


static func _cake(b: Dictionary, k: Dictionary) -> void:
	var cream := Color("fff0d8")
	var pink := Color("ff8ab8")
	CM.cyl(b, 0.34, 0.34, 0.2, Color("c8844a"), Vector3(0, 0.08, 0), Vector3.ZERO, 20)
	CM.cyl(b, 0.35, 0.35, 0.05, pink, Vector3(0, 0.2, 0), Vector3.ZERO, 20)
	CM.cyl(b, 0.22, 0.22, 0.16, cream, Vector3(0, 0.3, 0), Vector3.ZERO, 18)
	CM.cyl(b, 0.23, 0.23, 0.04, pink, Vector3(0, 0.39, 0), Vector3.ZERO, 18)
	for i in 10:
		var a := i * TAU / 10.0
		CM.ball(b, 0.05, pink, Vector3(cos(a) * 0.34, 0.16, sin(a) * 0.34), Vector3(1, 1.6, 1))
		if i % 2 == 0:
			CM.ball(b, 0.035, Color("e8453c"), Vector3(cos(a) * 0.22, 0.43, sin(a) * 0.22))   # cherries
	CM.cyl(b, 0.03, 0.03, 0.16, Color("6ac8ff"), Vector3(0, 0.49, 0), Vector3.ZERO, 8)
	var fl := GM.begin()
	CM.ball(fl, 0.05, Color("ffb02e"), Vector3.ZERO, Vector3(1, 1.7, 1))
	CM.ball(fl, 0.028, Color("fff27a"), Vector3(0, -0.01, 0.02), Vector3(1, 1.5, 1))
	k["bob"] = GM.commit(fl)
	k["bob_at"] = Vector3(0, 0.62, 0)


static func _fish(b: Dictionary, fb: Dictionary, k: Dictionary) -> void:
	var o := Color("ff8a3a")
	CM.ball(b, 0.3, o, Vector3(0, 0.13, 0), Vector3(1.35, 0.62, 0.55), Vector3(0, 0, 6))
	CM.ball(b, 0.3, WHITE, Vector3(0.0, 0.07, 0), Vector3(1.2, 0.35, 0.56), Vector3(0, 0, 6))
	CM.ball(b, 0.18, Color("3f7fe0"), Vector3(-0.47, 0.2, 0), Vector3(0.45, 1.0, 0.18), Vector3(0, 0, 30))   # tail
	CM.ball(b, 0.14, Color("3f7fe0"), Vector3(-0.47, 0.06, 0), Vector3(0.45, 0.8, 0.18), Vector3(0, 0, -30))
	CM.ball(b, 0.12, Color("3f7fe0"), Vector3(-0.02, 0.33, 0), Vector3(1.1, 0.5, 0.15), Vector3(0, 0, -15))   # top fin
	for sz in [-1.0, 1.0]:
		var s := CM.surf(Vector3(0, 0.13, 0), 0.3, Vector3(1.35, 0.62, 0.55), 0.62, 0.25 * 1.0)
		var p: Vector3 = s[0]
		var n: Vector3 = s[1]
		p.z *= sz
		n.z *= sz
		_eye(fb, k, p, n, 0.045)
	CM.ball(b, 0.035, Color("e8453c"), Vector3(0.4, 0.09, 0), Vector3(0.6, 1.0, 1.8))   # mouth


static func _halo(b: Dictionary, k: Dictionary) -> void:
	CM.cyl(b, 0.012, 0.012, 0.3, Color("fff3a0"), Vector3(0.0, 0.12, -0.18), Vector3(-25, 0, 0), 6)   # a tiny stand at the back
	var hb := GM.begin()
	CM.torus(hb, 0.2, 0.28, Color("ffe04a"), Vector3.ZERO, Vector3.ZERO, Vector3(1, 1.6, 1))
	k["bob"] = GM.commit(hb)
	k["bob_at"] = Vector3(0, 0.28, 0)


static func _bucket(b: Dictionary) -> void:
	var tin := Color("9aa8b8")
	var slop := Color("9bff3a")
	CM.cyl(b, 0.25, 0.33, 0.42, tin, Vector3(0, 0.16, 0), Vector3(0, 0, 4), 18)
	CM.torus(b, 0.3, 0.36, tin.darkened(0.25), Vector3(0, -0.04, 0))
	CM.torus(b, 0.21, 0.27, tin.darkened(0.25), Vector3(0.015, 0.37, 0))
	for i in 7:   # slop dribbling down from under the rim
		var a := i * TAU / 7.0 + 0.3
		var l := 0.12 + float((i * 5) % 3) * 0.07
		CM.ball(b, 0.06, slop, Vector3(cos(a) * 0.32, 0.03 - l * 0.4, sin(a) * 0.32), Vector3(1, l / 0.06 * 0.5, 1))
	CM.ball(b, 0.05, slop, Vector3(0.12, 0.42, 0.1))
	CM.torus(b, 0.02, 0.04, tin.darkened(0.4), Vector3(0.3, 0.2, 0), Vector3(0, 0, 90), Vector3(4, 1, 4))


static func _stack(b: Dictionary) -> void:
	# THREE little hats stacked up: a bowler, a beanie, a tiny top hat (Hat Trick!)
	CM.ball(b, 0.3, Color("6a4a2a"), Vector3(0, 0.02, 0), Vector3(1.0, 0.55, 1.0), Vector3.ZERO, 18)
	CM.cyl(b, 0.42, 0.42, 0.03, Color("5a3a20"), Vector3(0, 0.0, 0), Vector3.ZERO, 20)
	CM.ball(b, 0.22, Color("4fd2ff"), Vector3(0, 0.2, 0), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 16)
	CM.ball(b, 0.06, WHITE, Vector3(0, 0.36, 0))
	CM.cyl(b, 0.2, 0.2, 0.02, INK.lightened(0.1), Vector3(0.02, 0.38, 0), Vector3(0, 0, 8), 16)
	CM.cyl(b, 0.12, 0.13, 0.24, INK.lightened(0.1), Vector3(0.04, 0.5, 0), Vector3(0, 0, 8), 16)
	CM.cyl(b, 0.132, 0.132, 0.05, Color("e8453c"), Vector3(0.03, 0.42, 0), Vector3(0, 0, 8), 16)


# ------------------------------------------------------------------ Lab hats (goo jars)

static func _tophat(b: Dictionary) -> void:
	var blk := Color("2a2834")
	CM.cyl(b, 0.42, 0.42, 0.04, blk, Vector3(0, 0.0, 0), Vector3.ZERO, 22)
	CM.cyl(b, 0.27, 0.25, 0.5, blk, Vector3(0, 0.26, 0), Vector3.ZERO, 20)
	CM.cyl(b, 0.262, 0.262, 0.09, Color("c83a5a"), Vector3(0, 0.07, 0), Vector3.ZERO, 20)
	CM.ball(b, 0.06, Color("ffd8e8"), Vector3(0.2, 0.08, 0.17))


static func _pirate(b: Dictionary, fb: Dictionary, k: Dictionary) -> void:
	var blk := Color("2a2834")
	CM.ball(b, 0.32, blk, Vector3(0, -0.02, 0), Vector3(1.0, 0.55, 1.0), Vector3.ZERO, 18)
	CM.ball(b, 0.5, blk, Vector3(0, 0.12, 0), Vector3(1.2, 0.48, 0.42), Vector3.ZERO, 20)
	CM.ball(b, 0.5, GOLD, Vector3(0, 0.1, 0), Vector3(1.22, 0.5, 0.40), Vector3.ZERO, 20)
	CM.ball(b, 0.5, blk, Vector3(0, 0.125, 0), Vector3(1.19, 0.46, 0.44), Vector3.ZERO, 20)
	# a jolly little skull (round, smiling)
	var p := Vector3(0, 0.22, 0.225)
	CM.ball(b, 0.075, WHITE, p, Vector3(1, 0.95, 0.4))
	_eye(fb, k, p + Vector3(-0.028, 0.012, 0.03), Vector3(0, 0, 1), 0.016)
	_eye(fb, k, p + Vector3(0.028, 0.012, 0.03), Vector3(0, 0, 1), 0.016)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.02, WHITE, p + Vector3(sx * 0.07, -0.08, 0.0), Vector3(1.0, 1.0, 1.0))
		CM.box(b, Vector3(0.14, 0.025, 0.02), WHITE, p + Vector3(0, -0.08, 0.0), Vector3(0, 0, 35 * sx))


static func _wizard(b: Dictionary) -> void:
	var blue := Color("4a46c8")
	CM.cyl(b, 0.46, 0.46, 0.03, blue.darkened(0.15), Vector3(0, 0.0, 0), Vector3.ZERO, 22)
	CM.cyl(b, 0.12, 0.28, 0.48, blue, Vector3(0, 0.25, 0), Vector3.ZERO, 18)
	CM.cyl(b, 0.0, 0.12, 0.34, blue, Vector3(0.1, 0.6, 0), Vector3(0, 0, -32), 14)
	CM.ball(b, 0.05, GOLD, Vector3(0.22, 0.75, 0))
	for i in 6:
		var a := i * 1.7
		var y := 0.1 + float(i % 3) * 0.12
		var r := 0.28 - y * 0.34 + 0.01
		CM.ball(b, 0.04, GOLD, Vector3(cos(a) * r, y, sin(a) * r), Vector3(1, 1, 0.5), Vector3(0, -rad_to_deg(a), 45))
	CM.torus(b, 0.25, 0.3, GOLD, Vector3(0, 0.04, 0))


static func _cowboy(b: Dictionary) -> void:
	var tan := Color("c8935a")
	CM.cyl(b, 0.5, 0.5, 0.04, tan, Vector3(0, 0.0, 0), Vector3.ZERO, 24, Vector3(1.0, 1.0, 0.85))
	for sx in [-1.0, 1.0]:   # curled-up sides
		CM.ball(b, 0.2, tan, Vector3(sx * 0.44, 0.06, 0), Vector3(0.3, 0.35, 1.6), Vector3(0, 0, -30 * sx))
	CM.ball(b, 0.27, tan, Vector3(0, 0.12, 0), Vector3(1.0, 1.05, 0.9), Vector3.ZERO, 18)
	CM.box(b, Vector3(0.06, 0.1, 0.5), tan.darkened(0.25), Vector3(0, 0.38, 0))    # the dent
	CM.cyl(b, 0.272, 0.272, 0.07, Color("6a3a2a"), Vector3(0, 0.05, 0), Vector3.ZERO, 18, Vector3(1.0, 1.0, 0.9))


static func _duck(b: Dictionary, fb: Dictionary, k: Dictionary) -> void:
	var y := Color("ffd83a")
	CM.ball(b, 0.27, y, Vector3(0, 0.15, 0), Vector3(1.25, 0.75, 1.0), Vector3.ZERO, 18)
	CM.ball(b, 0.1, y, Vector3(-0.3, 0.26, 0), Vector3(1.2, 0.8, 1.0), Vector3(0, 0, 40))   # tail flick
	var hc := Vector3(0.18, 0.42, 0)
	CM.ball(b, 0.16, y, hc, Vector3.ONE, Vector3.ZERO, 16)
	CM.ball(b, 0.08, Color("ff8a1f"), hc + Vector3(0.15, -0.03, 0), Vector3(1.3, 0.45, 0.9))
	for sz in [-1.0, 1.0]:
		var s := CM.surf(hc, 0.16, Vector3.ONE, 0.35, 0.3)
		var p: Vector3 = s[0]
		var n: Vector3 = s[1]
		# turn the eye to face sideways+forward
		p = hc + Vector3(0.07, 0.05, 0.13 * sz)
		n = (p - hc).normalized()
		_eye(fb, k, p, n, 0.03)
	CM.ball(b, 0.1, y.darkened(0.08), Vector3(0, 0.2, 0.2), Vector3(1.3, 0.5, 0.4), Vector3(0, 0, -10))   # wing


static func _pot(b: Dictionary) -> void:
	var steel := Color("9aa4b4")
	CM.cyl(b, 0.31, 0.29, 0.32, steel, Vector3(0, 0.12, 0), Vector3.ZERO, 20)
	CM.cyl(b, 0.24, 0.24, 0.02, steel.darkened(0.45), Vector3(0, 0.285, 0), Vector3.ZERO, 18)
	CM.torus(b, 0.27, 0.33, steel.lightened(0.15), Vector3(0, 0.28, 0))
	for sx in [-1.0, 1.0]:
		CM.torus(b, 0.03, 0.06, INK.lightened(0.15), Vector3(sx * 0.34, 0.18, 0), Vector3(0, 0, 90), Vector3(1.6, 1, 1.6))
	CM.cyl(b, 0.025, 0.025, 0.55, Color("b07a3a"), Vector3(0.09, 0.43, -0.04), Vector3(0, 0, -22), 8)   # a wooden spoon
	CM.ball(b, 0.06, Color("b07a3a"), Vector3(0.18, 0.66, -0.04), Vector3(0.8, 1.3, 0.4), Vector3(0, 0, -22))


static func _bunny(b: Dictionary) -> void:
	var w := Color("f4f0f6")
	var pk := Color("ff9ac8")
	for i in 11:   # the headband: an arc over the top, ear to ear
		var a := deg_to_rad(20.0 + i * 14.0)
		CM.ball(b, 0.045, Color("c77dff"), Vector3(cos(a) * 0.4, -0.36 + sin(a) * 0.4, 0.0))
	for sx in [-1.0, 1.0]:
		var p := Vector3(sx * 0.14, 0.26, -0.02)
		CM.ball(b, 0.11, w, p, Vector3(0.85, 2.6, 0.5), Vector3(0, 0, -12 * sx))
		CM.ball(b, 0.07, pk, p + Vector3(0, 0.0, 0.04), Vector3(0.7, 2.6, 0.35), Vector3(0, 0, -12 * sx))
	CM.ball(b, 0.06, pk, Vector3(-0.14, 0.04, 0.33))   # a bow
	CM.ball(b, 0.06, pk, Vector3(-0.03, 0.04, 0.34))


static func _unicorn(b: Dictionary) -> void:
	var horn := Color("fff0a8")
	var bands := [Color("ff9ac8"), Color("9ad8ff"), Color("b8ff9a")]
	CM.cyl(b, 0.0, 0.1, 0.5, horn, Vector3(0, 0.25, 0.08), Vector3(14, 0, 0), 12)
	for i in 3:
		var y := 0.08 + i * 0.12
		var r := 0.1 * (1.0 - (y + 0.0) / 0.5) + 0.012
		CM.torus(b, r * 0.85, r * 1.2, bands[i], Vector3(0, y, 0.08 + y * 0.25), Vector3(14, 0, 0))
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.0, 0.08, 0.16, Color("f4f0f6"), Vector3(sx * 0.2, 0.06, -0.05), Vector3(0, 0, -18 * sx), 8)
	for i in 5:   # a rainbow fringe
		CM.ball(b, 0.08, [Color("ff6a8a"), Color("ffb04a"), Color("ffe04a"), Color("6ae08a"), Color("6ab4ff")][i], Vector3(-0.16 + i * 0.08, 0.0, -0.2 + absf(i - 2) * 0.04))


static func _pineapple(b: Dictionary) -> void:
	var yel := Color("f4b830")
	CM.ball(b, 0.27, yel, Vector3(0, 0.22, 0), Vector3(1.0, 1.25, 1.0), Vector3.ZERO, 18)
	for i in 14:
		var a := i * 2.4
		var yy := 0.05 + float(i) / 14.0 * 0.36
		var d := 0.27 * sqrt(maxf(0.05, 1.0 - pow((yy - 0.22) / 0.34, 2.0)))
		CM.ball(b, 0.035, yel.darkened(0.3), Vector3(cos(a) * d, yy, sin(a) * d), Vector3(1, 1, 0.4), Vector3(0, -rad_to_deg(a) + 90, 45))
	var g := Color("4fae4a")
	for i in 7:
		var a := i * TAU / 7.0
		CM.ball(b, 0.15, g if i % 2 == 0 else g.lightened(0.15), Vector3(cos(a) * 0.05, 0.58, sin(a) * 0.05), Vector3(0.25, 1.1, 0.12), Vector3(0, -rad_to_deg(a), 18))
	CM.ball(b, 0.12, g.darkened(0.1), Vector3(0, 0.66, 0), Vector3(0.25, 1.3, 0.25))
