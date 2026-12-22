extends RefCounted
## BIOSLOP enemy models (FOES). Chunky baked meshes, googly eyes, 2-4 colours.
## build(kind) -> Node3D (feet at y = 0, facing +Z). Each kind is baked ONCE
## into a template and duplicated per spawn (meshes are shared, so 40 foes
## cost ~3 draw calls each).
## Named child nodes the enemy animates (all optional):
##   "Body"    the squash/stretch pivot (everything hangs under it)
##   "Pupils"  googly pupils, jiggled
##   "LegA"/"LegB"  swung opposite while walking
##   "WingL"/"WingR" flapped, "Spin" spun on Y, "Prop" spun on Z
##   "Gun"     recoils on shots (local +Z kick back)
##   "Glow"    pulsing emissive bit (lure, visor, beacon)

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const INK := Color(0.10, 0.07, 0.13)
const WHITE := Color(1, 1, 1)
# Palette
const SLOP := Color("9be33c")
const SLOP_D := Color("5fae2a")
const SLOP_L := Color("d6ff8a")
const SUIT := Color("7a5cc4")      # the Baron's goons: purple diving suits
const SUIT_D := Color("4e3a8a")
const BRASS := Color("e8b64a")
const GOON_HELM := Color("6e7a78")   # goon helmets: gunmetal (brass is Brassie Bolt's look)
const FEZ := Color("e0393f")
const SKIN := Color("f2c29a")
const DECO := Color("2fb5a8")      # Sogsworth art-deco teal
const CREAM := Color("f4ead2")
const STEEL := Color("9aa6b8")
const HAZ := Color("ffb02e")

static var _tmpl := {}


static func build(kind: String) -> Node3D:
	if not _tmpl.has(kind):
		var root := Node3D.new()
		root.name = "Model"
		var body := Node3D.new()
		body.name = "Body"
		root.add_child(body)
		var fn := "_m_" + kind
		if has_static(fn):
			_call(fn, body)
		else:
			_m_slop_blob(body)
		_tmpl[kind] = root
	return (_tmpl[kind] as Node3D).duplicate()


static func has_static(fn: String) -> bool:
	var s: Script = load("res://scripts/bs_foe_models.gd")
	for m in s.get_script_method_list():
		if str(m["name"]) == fn:
			return true
	return false


static func _call(fn: String, body: Node3D) -> void:
	var s: Script = load("res://scripts/bs_foe_models.gd")
	s.call(fn, body)


## Frees cached templates (call on quit to keep exit clean).
static func clear_cache() -> void:
	for k in _tmpl:
		var n: Node = _tmpl[k]
		if is_instance_valid(n):
			n.free()
	_tmpl.clear()


# ------------------------------------------------------------------ helpers

static func _node(parent: Node3D, nm: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n


## Googly eyes: whites in the body bake, pupils into their own "Pupils" node.
## brow > 0 adds angry minion brows (colour bc).
static func _eyes(b: Dictionary, body: Node3D, c: Vector3, r: float, gap: float, brow: float = 0.0, bc: Color = INK, sz: Array = [1.0, 1.0]) -> void:
	var pb := GM.begin()
	var i := 0
	for sx in [-1.0, 1.0]:
		var rr: float = r * float(sz[i])
		var ec := c + Vector3(sx * gap, 0, 0)
		CM.ball(b, rr, WHITE, ec, Vector3.ONE, Vector3.ZERO, 14)
		CM.ball(pb, rr * 0.48, INK, Vector3(sx * gap + sx * rr * 0.12, -rr * 0.12, rr * 0.8), Vector3(1, 1, 0.45), Vector3.ZERO, 10)
		CM.ball(pb, rr * 0.13, WHITE, Vector3(sx * gap + sx * rr * 0.12 + rr * 0.14, rr * 0.06, rr * 1.0), Vector3(1, 1, 0.4), Vector3.ZERO, 8)
		if brow > 0.0:
			CM.ball(b, rr * 0.95, bc, ec + Vector3(-sx * 0.0, rr * 0.92, rr * 0.25), Vector3(1.15, 0.28, 0.5), Vector3(0, 0, -brow * sx), 10)
		i += 1
	var pn := _node(body, "Pupils", c)
	CM.commit(pn, pb, "noline")


static func _mouth(b: Dictionary, p: Vector3, w: float, h: float, tongue: bool = true) -> void:
	CM.ball(b, w, Color("3a1430"), p, Vector3(1, h / w, 0.35), Vector3.ZERO, 12)
	if tongue:
		CM.ball(b, w * 0.55, Color("ff6f8c"), p + Vector3(0, -h * 0.45, w * 0.12), Vector3(1, 0.45, 0.3), Vector3.ZERO, 10)


## Drips hanging off a goo body.
static func _drips(b: Dictionary, c: Vector3, r: float, n: int, col: Color, seed_v: int = 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in n:
		var a := -PI * 0.15 + PI * 1.3 * float(i) / float(maxi(1, n - 1))
		var x := cos(a) * r * 0.85
		var z := 0.2 * r + sin(a) * r * 0.3
		var l := rng.randf_range(0.25, 0.55) * r
		CM.cyl(b, r * 0.09, r * 0.05, l, col, c + Vector3(x, -l * 0.5, z), Vector3.ZERO, 8)
		CM.ball(b, r * 0.09, col, c + Vector3(x, -l, z), Vector3(1, 1.3, 1), Vector3.ZERO, 8)


## A goon (the Baron's minion): purple diving suit, brass porthole helmet,
## fez on top, googly eyes behind the glass. h ~ 1.6
static func _goon(body: Node3D, b: Dictionary, suit: Color = SUIT, legs: bool = true) -> void:
	CM.ball(b, 0.42, suit, Vector3(0, 0.78, 0), Vector3(1.0, 1.05, 0.85))          # round body
	CM.ball(b, 0.3, suit.lightened(0.15), Vector3(0, 0.72, 0.22), Vector3(1.0, 1.0, 0.5))
	CM.cyl(b, 0.08, 0.08, 0.06, GOON_HELM, Vector3(0, 0.9, 0.36), Vector3(90, 0, 0), 10)  # belly button rivet
	# helmet: dull gunmetal with slop-green glass, so a goon never reads as Brassie Bolt's brass dome
	CM.ball(b, 0.38, GOON_HELM, Vector3(0, 1.38, 0), Vector3.ONE)                   # helmet
	CM.torus(b, 0.22, 0.3, GOON_HELM.darkened(0.35), Vector3(0, 1.36, 0.3), Vector3(90, 0, 0))
	CM.ball(b, 0.26, Color("b8f27c"), Vector3(0, 1.36, 0.24), Vector3(1, 1, 0.5))  # glass
	CM.cyl(b, 0.13, 0.17, 0.26, FEZ, Vector3(0, 1.82, -0.02), Vector3(-8, 0, 6), 12)
	CM.cyl(b, 0.01, 0.01, 0.2, INK, Vector3(0.06, 1.98, -0.04), Vector3(0, 0, -50), 4)
	CM.ball(b, 0.05, Color("ffd23f"), Vector3(0.15, 1.96, -0.04))                   # tassel
	_eyes(b, body, Vector3(0, 1.38, 0.36), 0.11, 0.11, 18.0)
	if legs:
		for i in 2:
			var sx := -1.0 if i == 0 else 1.0
			var lg := _node(body, "LegA" if i == 0 else "LegB", Vector3(sx * 0.2, 0.45, 0))
			var lb := GM.begin()
			CM.cyl(lb, 0.11, 0.1, 0.36, suit.darkened(0.15), Vector3(0, -0.2, 0))
			CM.ball(lb, 0.15, GOON_HELM.darkened(0.3), Vector3(0, -0.38, 0.06), Vector3(1, 0.6, 1.4))  # boot
			CM.commit(lg, lb)


# ================================================================ BEACH

static func _m_slop_crab(body: Node3D) -> void:
	var b := GM.begin()
	var c := Vector3(0, 0.42, 0)
	CM.ball(b, 0.45, SLOP, c, Vector3(1.3, 0.75, 1.0))
	CM.ball(b, 0.3, SLOP_L, c + Vector3(0, 0.15, 0.12), Vector3(1.2, 0.5, 0.9))
	_drips(b, c + Vector3(0, -0.05, 0), 0.5, 5, SLOP_D, 3)
	for sx in [-1.0, 1.0]:
		for i in 3:
			CM.cyl(b, 0.05, 0.04, 0.42, SLOP_D, Vector3(sx * (0.5 + i * 0.04), 0.18, -0.25 + i * 0.25), Vector3(0, 0, 45 * sx), 8)
		CM.cyl(b, 0.04, 0.05, 0.36, SLOP, Vector3(sx * 0.16, 0.8, 0.2), Vector3(0, 0, -12 * sx), 8)
		# big claws
		CM.ball(b, 0.2, SLOP_L, Vector3(sx * 0.68, 0.5, 0.38), Vector3(1.0, 0.8, 1.2))
		CM.ball(b, 0.12, SLOP, Vector3(sx * 0.72, 0.6, 0.6), Vector3(0.8, 0.5, 1.3), Vector3(-15, 0, 0))
		CM.ball(b, 0.1, SLOP, Vector3(sx * 0.72, 0.42, 0.58), Vector3(0.8, 0.5, 1.3), Vector3(15, 0, 0))
	_eyes(b, body, Vector3(0, 1.0, 0.22), 0.14, 0.16, 0.0, INK, [1.0, 0.8])
	_mouth(b, Vector3(0, 0.36, 0.46), 0.12, 0.06)
	CM.commit(body, b)


static func _m_goon_grunt(body: Node3D) -> void:
	var b := GM.begin()
	_goon(body, b)
	CM.commit(body, b)
	var g := _node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.62, STEEL, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.ball(gb, 0.16, SLOP, Vector3(0, 0.12, -0.05), Vector3(1, 1, 1.2))    # slop tank on the rifle
	CM.cyl(gb, 0.1, 0.1, 0.08, BRASS, Vector3(0, 0, 0.52), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)


static func _m_goon_bazooka(body: Node3D) -> void:
	var b := GM.begin()
	_goon(body, b, Color("c05a8a"))
	CM.commit(body, b)
	var g := _node(body, "Gun", Vector3(0.36, 1.25, 0.0))
	var gb := GM.begin()
	CM.cyl(gb, 0.17, 0.17, 1.3, Color("5c8a3a"), Vector3(0, 0, 0.1), Vector3(90, 0, 0), 14)
	CM.cyl(gb, 0.22, 0.17, 0.2, HAZ, Vector3(0, 0, 0.8), Vector3(90, 0, 0), 14)
	CM.ball(gb, 0.14, FEZ, Vector3(0, 0, 0.82), Vector3(1, 1, 0.6))          # rocket nose peeking out
	for i in 3:
		CM.cyl(gb, 0.18, 0.18, 0.05, HAZ, Vector3(0, 0, -0.35 + i * 0.25), Vector3(90, 0, 0), 14)
	CM.commit(g, gb)


static func _m_slop_tank(body: Node3D) -> void:
	# goon-in-a-vehicle: a squat bathtub tank on treads, goon popping out the hatch
	var b := GM.begin()
	CM.box(b, Vector3(2.6, 0.55, 1.4), Color("4a4a5a"), Vector3(0, 0.3, 0))
	for i in 5:
		CM.cyl(b, 0.24, 0.24, 1.5, Color("2c2c36"), Vector3(-1.0 + i * 0.5, 0.3, 0), Vector3(90, 0, 0), 12)
	CM.ball(b, 1.05, SUIT, Vector3(0, 0.95, 0), Vector3(1.35, 0.55, 0.8))     # tub hull
	CM.torus(b, 0.9, 1.1, BRASS, Vector3(0, 1.15, 0), Vector3.ZERO, Vector3(1.3, 1, 0.75))
	CM.ball(b, 0.5, SLOP, Vector3(0.0, 1.3, 0.0), Vector3(1.6, 0.5, 0.9))     # slop sloshing in the tub
	for i in 4:
		CM.ball(b, 0.14, CREAM, Vector3(-1.1 + i * 0.73, 0.95, 0.72), Vector3(1, 1, 0.5))   # rivets
	CM.commit(body, b)
	var goon := _node(body, "Goon", Vector3(-0.3, 0.55, 0))
	var gb := GM.begin()
	gb = GM.begin()
	CM.ball(gb, 0.38, GOON_HELM, Vector3(0, 1.38, 0))
	CM.torus(gb, 0.22, 0.3, GOON_HELM.darkened(0.35), Vector3(0, 1.36, 0.3), Vector3(90, 0, 0))
	CM.ball(gb, 0.24, Color("bfe9ff"), Vector3(0, 1.36, 0.24), Vector3(1, 1, 0.5))
	CM.cyl(gb, 0.13, 0.17, 0.26, FEZ, Vector3(0, 1.82, -0.02), Vector3(-8, 0, 6), 12)
	_eyes(gb, goon, Vector3(0, 1.38, 0.33), 0.085, 0.09, 18.0)
	CM.commit(goon, gb)
	var g := _node(body, "Gun", Vector3(0.5, 1.45, 0))
	var tb := GM.begin()
	CM.ball(tb, 0.35, SUIT_D, Vector3.ZERO, Vector3(1.2, 0.8, 1))
	CM.cyl(tb, 0.12, 0.15, 1.2, STEEL, Vector3(0, 0.15, 0.7), Vector3(80, 0, 0), 12)
	CM.cyl(tb, 0.19, 0.19, 0.16, SLOP, Vector3(0, 0.25, 1.3), Vector3(80, 0, 0), 12)
	CM.commit(g, tb)


static func _m_slop_gull(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.42, SLOP, Vector3(0, 0, 0), Vector3(0.9, 0.85, 1.3))
	CM.ball(b, 0.3, SLOP_L, Vector3(0, -0.12, 0.12), Vector3(0.9, 0.6, 1.1))
	CM.ball(b, 0.16, HAZ, Vector3(0, 0.08, 0.62), Vector3(0.8, 0.5, 1.6))       # beak
	_drips(b, Vector3(0, -0.1, -0.1), 0.4, 4, SLOP_D, 5)
	_eyes(b, body, Vector3(0, 0.28, 0.38), 0.13, 0.13)
	CM.commit(body, b)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var w := _node(body, "WingL" if i == 0 else "WingR", Vector3(sx * 0.3, 0.1, 0))
		var wb := GM.begin()
		CM.ball(wb, 0.5, SLOP_D, Vector3(sx * 0.45, 0, -0.05), Vector3(1.0, 0.12, 0.55))
		CM.commit(w, wb)


# ================================================================ CITY (Sogsworth)

static func _m_slophead(body: Node3D) -> void:
	# a drippy splice-y fellow in a pinstripe waistcoat; his head is a slop bubble
	var b := GM.begin()
	CM.cyl(b, 0.24, 0.3, 0.7, Color("3d3550"), Vector3(0, 0.75, 0), Vector3.ZERO, 12)   # waistcoat
	CM.box(b, Vector3(0.08, 0.5, 0.05), CREAM, Vector3(0, 0.8, 0.27))
	CM.ball(b, 0.1, FEZ, Vector3(0, 1.08, 0.27), Vector3(1.6, 0.6, 0.5))             # bow tie
	CM.ball(b, 0.5, SLOP, Vector3(0, 1.48, 0.0), Vector3(1.0, 1.1, 0.95))            # big goo head
	CM.ball(b, 0.2, SLOP_L, Vector3(0.18, 1.72, 0.25), Vector3(1, 0.7, 0.6))
	_drips(b, Vector3(0, 1.3, 0), 0.5, 6, SLOP_D, 9)
	_eyes(b, body, Vector3(0, 1.55, 0.42), 0.15, 0.17, 0.0, INK, [1.0, 1.35])
	_mouth(b, Vector3(0, 1.25, 0.45), 0.16, 0.1)
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.07, 0.06, 0.6, SLOP_D, Vector3(sx * 0.34, 0.8, 0.1), Vector3(20, 0, 25 * sx), 8)
		CM.ball(b, 0.1, SLOP, Vector3(sx * 0.48, 0.55, 0.2))
	CM.commit(body, b)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var lg := _node(body, "LegA" if i == 0 else "LegB", Vector3(sx * 0.14, 0.42, 0))
		var lb := GM.begin()
		CM.cyl(lb, 0.08, 0.07, 0.38, Color("2a2438"), Vector3(0, -0.2, 0))
		CM.ball(lb, 0.11, INK, Vector3(0, -0.38, 0.06), Vector3(1, 0.6, 1.6))
		CM.commit(lg, lb)


static func _m_deco_bot(body: Node3D) -> void:
	# a sloppy art-deco security bot: tiered chrome body, sunburst visor, one wheel
	var b := GM.begin()
	CM.cyl(b, 0.3, 0.5, 0.5, DECO, Vector3(0, 0.6, 0), Vector3.ZERO, 8)
	CM.cyl(b, 0.42, 0.3, 0.4, DECO.lightened(0.15), Vector3(0, 1.05, 0), Vector3.ZERO, 8)
	CM.cyl(b, 0.3, 0.42, 0.12, BRASS, Vector3(0, 0.82, 0), Vector3.ZERO, 8)
	CM.box(b, Vector3(0.55, 0.5, 0.5), CREAM, Vector3(0, 1.5, 0))
	for i in 5:
		CM.box(b, Vector3(0.05, 0.36, 0.04), BRASS, Vector3(0, 1.95, -0.05), Vector3(0, 0, -50 + i * 25))   # sunburst fin
	CM.ball(b, 0.16, FEZ, Vector3(0, 2.1, 0))                                          # siren
	CM.cyl(b, 0.25, 0.25, 0.2, Color("333344"), Vector3(0, 0.25, 0), Vector3(0, 0, 90), 16)  # wheel
	CM.ball(b, 0.3, SLOP, Vector3(0.2, 1.25, 0.2), Vector3(0.9, 0.6, 0.6))           # slop splatter
	_drips(b, Vector3(0.2, 1.2, 0.2), 0.3, 3, SLOP_D, 11)
	_eyes(b, body, Vector3(0, 1.52, 0.26), 0.12, 0.13, 12.0, BRASS)
	CM.commit(body, b)
	var g := _node(body, "Gun", Vector3(0.45, 1.05, 0.1))
	var gb := GM.begin()
	CM.cyl(gb, 0.06, 0.1, 0.5, BRASS, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.ball(gb, 0.08, Color("ff6fd8"), Vector3(0, 0, 0.47))
	CM.commit(g, gb)
	var gl := _node(body, "Glow", Vector3(0, 2.1, 0))
	var glb := GM.begin()
	CM.ball(glb, 0.12, Color("ff6060"), Vector3.ZERO)
	CM.commit(gl, glb, "flat")


static func _m_ceiling_dripper(body: Node3D) -> void:
	# hangs from the ceiling: origin = ceiling contact, hangs DOWN (y negative)
	var b := GM.begin()
	CM.ball(b, 0.55, SLOP, Vector3(0, -0.3, 0), Vector3(1.3, 0.7, 1.0))
	CM.ball(b, 0.42, SLOP, Vector3(0, -0.75, 0.05), Vector3(1.0, 1.0, 0.9))
	CM.ball(b, 0.22, SLOP, Vector3(0, -1.2, 0.1), Vector3(0.9, 1.4, 0.9))
	CM.ball(b, 0.18, SLOP_L, Vector3(0.15, -0.6, 0.35), Vector3(1, 0.7, 0.5))
	_drips(b, Vector3(0, -0.9, 0), 0.45, 5, SLOP_D, 13)
	_eyes(b, body, Vector3(0, -0.72, 0.36), 0.13, 0.15, 0.0, INK, [1.2, 0.9])
	_mouth(b, Vector3(0, -0.98, 0.4), 0.1, 0.08)
	CM.commit(body, b)


static func _m_waiter_bot(body: Node3D) -> void:
	# a cocktail-waiter robot: tuxedo can body, one tray hand held high
	var b := GM.begin()
	CM.cyl(b, 0.36, 0.36, 0.9, INK.lightened(0.15), Vector3(0, 0.85, 0), Vector3.ZERO, 14)
	CM.box(b, Vector3(0.36, 0.7, 0.1), WHITE, Vector3(0, 0.92, 0.32))
	CM.ball(b, 0.09, FEZ, Vector3(0, 1.22, 0.37), Vector3(1.8, 0.7, 0.5))           # bow tie
	CM.ball(b, 0.32, STEEL, Vector3(0, 1.48, 0), Vector3(1, 0.85, 1))
	CM.cyl(b, 0.2, 0.2, 0.15, INK, Vector3(0, 1.75, 0), Vector3.ZERO, 12)            # tiny top hat
	CM.cyl(b, 0.28, 0.28, 0.03, INK, Vector3(0, 1.68, 0), Vector3.ZERO, 12)
	CM.ball(b, 0.16, Color("6a5040"), Vector3(0, 1.38, 0.28), Vector3(1.6, 0.4, 0.5))  # moustache
	CM.cyl(b, 0.22, 0.3, 0.3, STEEL.darkened(0.2), Vector3(0, 0.25, 0), Vector3.ZERO, 14)
	CM.ball(b, 0.12, STEEL, Vector3(-0.42, 0.95, 0.05))
	_eyes(b, body, Vector3(0, 1.55, 0.26), 0.1, 0.12, -10.0, INK)
	CM.commit(body, b)
	var g := _node(body, "Gun", Vector3(0.42, 1.4, 0))
	var gb := GM.begin()
	CM.cyl(gb, 0.05, 0.05, 0.5, STEEL, Vector3(0, 0.25, 0), Vector3.ZERO, 8)
	CM.cyl(gb, 0.36, 0.36, 0.04, Color("d8d8e0"), Vector3(0, 0.52, 0), Vector3.ZERO, 16)
	CM.cyl(gb, 0.07, 0.03, 0.2, Color("9be3ff"), Vector3(0.12, 0.64, 0), Vector3.ZERO, 8)    # slop cocktail
	CM.ball(gb, 0.08, SLOP, Vector3(-0.1, 0.6, 0.05))
	CM.commit(g, gb)


# ================================================================ TRENCH

static func _m_angler_slop(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.7, Color("3a4fa8"), Vector3(0, 0, 0), Vector3(1.2, 1.0, 1.0))
	CM.ball(b, 0.5, SLOP, Vector3(0, -0.2, 0.25), Vector3(1.2, 0.6, 0.8))
	for i in 5:
		CM.cyl(b, 0.0, 0.07, 0.24, WHITE, Vector3(-0.32 + i * 0.16, -0.12, 0.68), Vector3(180, 0, 0), 6)   # silly teeth
	_mouth(b, Vector3(0, -0.22, 0.66), 0.38, 0.12, false)
	CM.ball(b, 0.35, Color("2c3d88"), Vector3(0, 0, -0.85), Vector3(0.25, 1.0, 0.8))     # tail
	CM.cyl(b, 0.04, 0.04, 0.8, Color("2c3d88"), Vector3(0, 0.85, 0.25), Vector3(40, 0, 0), 6)  # lure stalk
	_eyes(b, body, Vector3(0, 0.32, 0.52), 0.16, 0.24, 15.0, Color("2c3d88"), [1.0, 1.4])
	CM.commit(body, b)
	var gl := _node(body, "Glow", Vector3(0, 1.2, 0.55))
	var glb := GM.begin()
	CM.ball(glb, 0.16, Color("fff27a"), Vector3.ZERO)
	CM.commit(gl, glb, "flat")


static func _m_jelly_mine(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.55, Color("ff8ad8"), Vector3(0, 0, 0), Vector3(1.0, 0.75, 1.0))
	CM.ball(b, 0.35, Color("ffc4ee"), Vector3(0, 0.15, 0.1), Vector3(1.0, 0.6, 0.8))
	for i in 6:
		var a := TAU * float(i) / 6.0
		CM.cyl(b, 0.05, 0.02, 0.9, Color("ff6ac8"), Vector3(cos(a) * 0.35, -0.6, sin(a) * 0.3), Vector3(sin(a) * 10, 0, cos(a) * 10), 6)
	for i in 5:   # spikes = it's a mine
		var a2 := PI * 0.1 + PI * 0.8 * float(i) / 4.0
		CM.cyl(b, 0.0, 0.07, 0.26, HAZ, Vector3(cos(a2) * 0.55, sin(a2) * 0.42, 0), Vector3(0, 0, rad_to_deg(a2) - 90), 6)
	_eyes(b, body, Vector3(0, 0.05, 0.45), 0.11, 0.14)
	CM.commit(body, b)
	var gl := _node(body, "Glow", Vector3(0, 0.45, 0))
	var glb := GM.begin()
	CM.ball(glb, 0.1, Color("ff3a3a"), Vector3.ZERO)
	CM.commit(gl, glb, "flat")


static func _m_torpedo_eel(body: Node3D) -> void:
	var b := GM.begin()
	for i in 6:
		var r := 0.32 - i * 0.04
		CM.ball(b, r, Color("e0702a") if i % 2 == 0 else HAZ, Vector3(0, 0, 0.6 - i * 0.38), Vector3(1, 1, 1.3))
	CM.ball(b, 0.34, Color("e0702a"), Vector3(0, 0, 0.85), Vector3(1, 0.95, 1.4))
	CM.cyl(b, 0.0, 0.2, 0.4, STEEL, Vector3(0, 0, 1.4), Vector3(90, 0, 0), 10)        # torpedo nose cone
	CM.ball(b, 0.25, Color("e0702a"), Vector3(0, 0.25, -1.4), Vector3(0.2, 1, 0.8))
	_eyes(b, body, Vector3(0, 0.22, 1.0), 0.11, 0.17, 20.0)
	CM.commit(body, b)


static func _m_sub_goon(body: Node3D) -> void:
	# goon-in-a-vehicle: a one-goon brass mini-sub with a propeller
	var b := GM.begin()
	CM.ball(b, 0.75, BRASS, Vector3(0, 0, 0), Vector3(1.0, 0.8, 1.5))
	CM.ball(b, 0.42, Color("bfe9ff"), Vector3(0, 0.3, 0.6), Vector3(1, 1, 0.8))
	CM.cyl(b, 0.12, 0.12, 0.5, BRASS.darkened(0.2), Vector3(0, 0.75, -0.2), Vector3.ZERO, 10)  # periscope
	CM.box(b, Vector3(0.1, 0.12, 0.3), BRASS.darkened(0.2), Vector3(0, 1.0, -0.05))
	CM.ball(b, 0.2, SUIT, Vector3(0, 0, -1.05), Vector3(1, 1, 0.8))
	CM.cyl(b, 0.18, 0.18, 0.06, FEZ, Vector3(0, 0.68, 0.45), Vector3(-15, 0, 0), 10)
	CM.cyl(b, 0.12, 0.16, 0.22, FEZ, Vector3(0, 0.72, 0.5), Vector3(-15, 0, 0), 10)
	_eyes(b, body, Vector3(0, 0.38, 0.88), 0.1, 0.12, 18.0)
	CM.commit(body, b)
	var p := _node(body, "Prop", Vector3(0, 0, -1.25))
	var pb := GM.begin()
	for i in 3:
		CM.ball(pb, 0.3, STEEL, Vector3(0, 0, 0), Vector3(0.25, 1.0, 0.08), Vector3(0, 0, i * 120.0))
	CM.commit(p, pb)
	var g := _node(body, "Gun", Vector3(0, -0.45, 0.8))
	var gb := GM.begin()
	CM.cyl(gb, 0.08, 0.1, 0.5, STEEL, Vector3(0, 0, 0.1), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)


# ================================================================ LAUNCH

static func _m_jet_goon(body: Node3D) -> void:
	var b := GM.begin()
	_goon(body, b, Color("3f8fd8"))
	CM.cyl(b, 0.16, 0.16, 0.7, STEEL, Vector3(-0.2, 1.0, -0.42), Vector3.ZERO, 12)
	CM.cyl(b, 0.16, 0.16, 0.7, STEEL, Vector3(0.2, 1.0, -0.42), Vector3.ZERO, 12)
	CM.ball(b, 0.16, FEZ, Vector3(-0.2, 1.38, -0.42))
	CM.ball(b, 0.16, FEZ, Vector3(0.2, 1.38, -0.42))
	CM.commit(body, b)
	var gl := _node(body, "Glow", Vector3(0, 0.5, -0.42))
	var glb := GM.begin()
	for sx in [-0.2, 0.2]:
		CM.cyl(glb, 0.15, 0.02, 0.55, Color("ffb03a"), Vector3(sx, 0, 0), Vector3(0, 0, 180), 10)
	CM.commit(gl, glb, "flat")
	var g := _node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.55, STEEL, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)


static func _m_turret_nest(body: Node3D) -> void:
	var b := GM.begin()
	CM.cyl(b, 0.9, 1.1, 0.7, Color("6a6a78"), Vector3(0, 0.35, 0), Vector3.ZERO, 10)
	for i in 6:
		var a := TAU * i / 6.0
		CM.ball(b, 0.32, Color("d9c48a"), Vector3(cos(a) * 0.95, 0.7, sin(a) * 0.8), Vector3(1.2, 0.7, 1))   # sandbags
	for i in 4:
		CM.box(b, Vector3(0.4, 0.12, 0.05), HAZ if i % 2 == 0 else INK, Vector3(-0.6 + i * 0.4, 0.35, 1.08), Vector3(0, 0, 35))
	CM.ball(b, 0.55, SUIT, Vector3(0, 1.0, 0), Vector3(1, 0.8, 1))
	CM.cyl(b, 0.13, 0.17, 0.26, FEZ, Vector3(0, 1.48, 0), Vector3.ZERO, 12)
	_eyes(b, body, Vector3(0, 1.12, 0.42), 0.12, 0.14, 16.0)
	CM.commit(body, b)
	var g := _node(body, "Gun", Vector3(0, 1.0, 0.4))
	var gb := GM.begin()
	for sx in [-0.14, 0.14]:
		CM.cyl(gb, 0.08, 0.08, 1.0, STEEL, Vector3(sx, 0, 0.5), Vector3(90, 0, 0), 10)
	CM.box(gb, Vector3(0.5, 0.3, 0.3), Color("4a4a5a"), Vector3(0, 0, 0.05))
	CM.commit(g, gb)


static func _m_barrel_roller(body: Node3D) -> void:
	# a fuel barrel full of slop that rolls at you (and is weirdly happy about it)
	var b := GM.begin()
	CM.cyl(b, 0.55, 0.55, 1.1, FEZ, Vector3(0, 0, 0), Vector3(90, 0, 0), 16)
	for z in [-0.4, 0.4]:
		CM.torus(b, 0.5, 0.6, INK.lightened(0.2), Vector3(0, 0, z), Vector3(90, 0, 0))
	CM.box(b, Vector3(0.6, 0.6, 0.02), HAZ, Vector3(0, 0, 0.56))
	CM.ball(b, 0.2, SLOP, Vector3(0.3, 0.4, 0.4), Vector3(1, 0.6, 0.6))
	_eyes(b, body, Vector3(0, 0.12, 0.58), 0.12, 0.15)
	_mouth(b, Vector3(0, -0.18, 0.6), 0.13, 0.08)
	CM.commit(body, b)


# ================================================================ STATION

static func _m_zerog_floater(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.6, SLOP, Vector3.ZERO)
	CM.ball(b, 0.62, Color(0.75, 0.95, 1.0), Vector3(0, 0.15, 0), Vector3(1.0, 0.9, 1.0))   # space bubble helmet (opaque, pale)
	CM.ball(b, 0.5, SLOP, Vector3(0, 0.05, 0.12))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		CM.cyl(b, 0.08, 0.05, 0.6, SLOP_D, Vector3(cos(a) * 0.55, -0.45, sin(a) * 0.4), Vector3(sin(a) * 30, 0, cos(a) * 30), 8)
	CM.torus(b, 0.55, 0.68, BRASS, Vector3(0, -0.35, 0), Vector3.ZERO)
	_eyes(b, body, Vector3(0, 0.15, 0.55), 0.14, 0.16, 0.0, INK, [1.3, 0.9])
	_mouth(b, Vector3(0, -0.12, 0.6), 0.1, 0.08)
	CM.commit(body, b)


static func _m_laser_drone(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.45, CREAM, Vector3.ZERO, Vector3(1, 0.8, 1))
	CM.torus(b, 0.45, 0.55, FEZ, Vector3(0, 0, 0), Vector3.ZERO)
	CM.ball(b, 0.32, Color("ff4fa0"), Vector3(0, 0, 0.3), Vector3(1, 1, 0.6))
	CM.ball(b, 0.2, WHITE, Vector3(0, 0.02, 0.45), Vector3(1, 1, 0.5))
	CM.cyl(b, 0.02, 0.02, 0.4, STEEL, Vector3(0, 0.5, 0), Vector3.ZERO, 6)
	CM.commit(body, b)
	var pb := GM.begin()
	CM.ball(pb, 0.1, INK, Vector3(0, 0, 0.12), Vector3(1, 1, 0.4))
	var pn := _node(body, "Pupils", Vector3(0, 0.02, 0.45))
	CM.commit(pn, pb, "noline")
	var p := _node(body, "Spin", Vector3(0, 0.7, 0))
	var sb := GM.begin()
	CM.ball(sb, 0.5, STEEL, Vector3.ZERO, Vector3(1, 0.05, 0.15))
	CM.ball(sb, 0.5, STEEL, Vector3.ZERO, Vector3(0.15, 0.05, 1))
	CM.commit(p, sb)
	var gl := _node(body, "Glow", Vector3(0, 0.02, 0.5))
	var glb := GM.begin()
	CM.ball(glb, 0.08, Color("ff9ad0"), Vector3.ZERO)
	CM.commit(gl, glb, "flat")


static func _m_airlock_blob(body: Node3D) -> void:
	# a big wobbly blob wearing a spacesuit that's three sizes too small
	var b := GM.begin()
	CM.ball(b, 0.9, SLOP, Vector3(0, 0.9, 0), Vector3(1.15, 1.0, 0.95))
	CM.cyl(b, 0.75, 0.85, 0.5, WHITE, Vector3(0, 0.55, 0), Vector3.ZERO, 16)      # suit pants, popping
	CM.box(b, Vector3(0.3, 0.2, 0.08), FEZ, Vector3(0.0, 0.62, 0.82))
	CM.ball(b, 0.35, Color(0.75, 0.95, 1.0), Vector3(0, 1.9, 0.0), Vector3(1, 0.9, 1))  # tiny helmet on top
	CM.ball(b, 0.2, SLOP_L, Vector3(0.4, 1.4, 0.5), Vector3(1, 0.7, 0.5))
	_drips(b, Vector3(0, 0.9, 0), 0.9, 6, SLOP_D, 21)
	_eyes(b, body, Vector3(0, 1.25, 0.78), 0.2, 0.25, 0.0, INK, [1.0, 1.25])
	_mouth(b, Vector3(0, 0.95, 0.88), 0.22, 0.12)
	CM.commit(body, b)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var lg := _node(body, "LegA" if i == 0 else "LegB", Vector3(sx * 0.4, 0.35, 0))
		var lb := GM.begin()
		CM.cyl(lb, 0.2, 0.22, 0.3, WHITE, Vector3(0, -0.15, 0))
		CM.ball(lb, 0.24, Color("c8c8d8"), Vector3(0, -0.3, 0.08), Vector3(1, 0.55, 1.3))
		CM.commit(lg, lb)


# ================================================================ MOON

static func _m_moon_hopper(body: Node3D) -> void:
	# a slop bunny-frog on a pogo spring
	var b := GM.begin()
	CM.ball(b, 0.5, Color("b07ae8"), Vector3(0, 0.85, 0), Vector3(1, 0.9, 0.9))
	CM.ball(b, 0.32, Color("e2c8ff"), Vector3(0, 0.75, 0.25), Vector3(1, 0.9, 0.6))
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.16, Color("b07ae8"), Vector3(sx * 0.22, 1.5, -0.05), Vector3(0.6, 1.8, 0.5), Vector3(0, 0, -12 * sx))   # ears
	CM.cyl(b, 0.12, 0.12, 0.42, STEEL, Vector3(0, 0.22, 0), Vector3.ZERO, 10)
	for i in 3:
		CM.torus(b, 0.08, 0.16, STEEL.lightened(0.2), Vector3(0, 0.1 + i * 0.12, 0), Vector3.ZERO)
	CM.ball(b, 0.2, SLOP, Vector3(-0.3, 1.15, 0.2), Vector3(1, 0.5, 0.6))
	_eyes(b, body, Vector3(0, 1.05, 0.38), 0.14, 0.16)
	_mouth(b, Vector3(0, 0.78, 0.47), 0.12, 0.07)
	CM.commit(body, b)


static func _m_crater_worm(body: Node3D) -> void:
	# pops up out of the ground: origin = ground, rises to y ~ 2.2
	var b := GM.begin()
	for i in 5:
		CM.ball(b, 0.5 - i * 0.03, Color("ff9a5a") if i % 2 == 0 else Color("ffc07a"), Vector3(0, 0.3 + i * 0.4, 0), Vector3(1, 0.8, 1))
	CM.ball(b, 0.55, Color("ff9a5a"), Vector3(0, 2.2, 0.05))
	_eyes(b, body, Vector3(0, 2.4, 0.45), 0.13, 0.17, 10.0)
	_mouth(b, Vector3(0, 2.05, 0.5), 0.2, 0.14)
	CM.ball(b, 0.14, SLOP, Vector3(0.3, 2.6, 0.3), Vector3(1, 0.5, 0.6))
	CM.commit(body, b)


static func _m_mini_ufo(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.9, STEEL, Vector3.ZERO, Vector3(1.0, 0.25, 1.0))
	CM.torus(b, 0.8, 0.95, Color("6ad0ff"), Vector3(0, 0, 0), Vector3.ZERO)
	CM.ball(b, 0.45, Color(0.75, 0.95, 1.0), Vector3(0, 0.2, 0))
	CM.ball(b, 0.3, SLOP, Vector3(0, 0.25, 0.05))
	_eyes(b, body, Vector3(0, 0.38, 0.28), 0.09, 0.1)
	CM.commit(body, b)
	var gl := _node(body, "Glow", Vector3(0, -0.15, 0))
	var glb := GM.begin()
	for i in 6:
		var a := TAU * i / 6.0
		CM.ball(glb, 0.09, Color("ffe14a") if i % 2 == 0 else Color("ff5ad0"), Vector3(cos(a) * 0.7, 0, sin(a) * 0.7))
	CM.commit(gl, glb, "flat")


# ================================================================ CORE

static func _m_slop_blob(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.5, SLOP, Vector3(0, 0.42, 0), Vector3(1.1, 0.85, 1.0))
	CM.ball(b, 0.18, SLOP_L, Vector3(0.18, 0.66, 0.3), Vector3(1, 0.6, 0.5))
	_drips(b, Vector3(0, 0.35, 0), 0.5, 4, SLOP_D, 31)
	_eyes(b, body, Vector3(0, 0.55, 0.4), 0.13, 0.15)
	_mouth(b, Vector3(0, 0.3, 0.48), 0.1, 0.06)
	CM.commit(body, b)


static func _m_mega_blob(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 1.4, SLOP, Vector3(0, 1.3, 0), Vector3(1.15, 0.95, 0.95))
	CM.ball(b, 0.5, SLOP_L, Vector3(0.5, 2.0, 0.7), Vector3(1, 0.6, 0.5))
	for i in 5:   # bits of junk stuck in it
		var a := float(i) * 1.3
		CM.box(b, Vector3(0.3, 0.3, 0.3), [BRASS, FEZ, DECO, STEEL, HAZ][i], Vector3(cos(a) * 1.0, 0.8 + sin(a) * 0.6, 0.9), Vector3(i * 20, i * 33, 0))
	_drips(b, Vector3(0, 1.0, 0), 1.4, 7, SLOP_D, 41)
	_eyes(b, body, Vector3(0, 1.75, 1.15), 0.3, 0.38, 0.0, INK, [1.0, 1.3])
	_mouth(b, Vector3(0, 1.05, 1.3), 0.4, 0.2)
	CM.commit(body, b)


static func _m_goo_eye(body: Node3D) -> void:
	# a floating eyeball on a slop stalk-cloud
	var b := GM.begin()
	CM.ball(b, 0.6, WHITE, Vector3.ZERO)
	CM.ball(b, 0.3, Color("ff4f6a"), Vector3(0, 0, 0.42), Vector3(1, 1, 0.5))
	for i in 5:
		var a := TAU * i / 5.0
		CM.ball(b, 0.25, SLOP, Vector3(cos(a) * 0.55, -0.5 + sin(a) * 0.1, sin(a) * 0.3), Vector3(1, 0.7, 1))
	CM.ball(b, 0.62, SLOP, Vector3(0, 0.35, -0.05), Vector3(1.05, 0.45, 1.0))    # goo eyelid
	CM.commit(body, b)
	var pb := GM.begin()
	CM.ball(pb, 0.15, INK, Vector3(0, 0, 0.0), Vector3(1, 1, 0.4))
	CM.ball(pb, 0.05, WHITE, Vector3(0.05, 0.05, 0.03), Vector3(1, 1, 0.4))
	var pn := _node(body, "Pupils", Vector3(0, 0, 0.58))
	CM.commit(pn, pb, "noline")


static func _m_fuel_blob(body: Node3D) -> void:
	# spicy orange rocket-fuel goo with a fuel cap stuck on its head
	var b := GM.begin()
	var o := Color("ff8a2a")
	CM.ball(b, 0.5, o, Vector3(0, 0.42, 0), Vector3(1.1, 0.85, 1.0))
	CM.ball(b, 0.18, Color("ffd0a0"), Vector3(0.18, 0.66, 0.3), Vector3(1, 0.6, 0.5))
	CM.cyl(b, 0.16, 0.18, 0.14, STEEL, Vector3(-0.05, 0.86, 0), Vector3(0, 0, 12), 10)
	_drips(b, Vector3(0, 0.35, 0), 0.5, 4, o.darkened(0.3), 33)
	_eyes(b, body, Vector3(0, 0.55, 0.4), 0.13, 0.15, 14.0)
	_mouth(b, Vector3(0, 0.3, 0.48), 0.1, 0.06)
	CM.commit(body, b)


# ================================================================ AERIAL (formation flyers)

static func _m_swoop_jet(body: Node3D) -> void:
	# a stubby goon fighter-jet with a fez on the canopy
	var b := GM.begin()
	CM.ball(b, 0.5, Color("e0393f"), Vector3.ZERO, Vector3(0.8, 0.7, 1.7))
	CM.ball(b, 0.3, Color("bfe9ff"), Vector3(0, 0.25, 0.25), Vector3(0.9, 0.8, 1.2))
	CM.cyl(b, 0.1, 0.13, 0.16, FEZ.darkened(0.2), Vector3(0, 0.55, 0.2), Vector3.ZERO, 10)
	CM.box(b, Vector3(2.0, 0.08, 0.5), STEEL, Vector3(0, -0.05, -0.1))
	CM.box(b, Vector3(0.08, 0.5, 0.35), STEEL, Vector3(0, 0.3, -0.7))
	_eyes(b, body, Vector3(0, 0.28, 0.5), 0.08, 0.09, 14.0)
	CM.commit(body, b)
	var gl := _node(body, "Glow", Vector3(0, 0, -0.9))
	var gb := GM.begin()
	CM.cyl(gb, 0.18, 0.02, 0.5, Color("ffb03a"), Vector3(0, 0, -0.2), Vector3(90, 0, 0), 10)
	CM.commit(gl, gb, "flat")


static func _m_gull_rider(body: Node3D) -> void:
	# a goon riding a slop gull like a pony, with goggles
	var b := GM.begin()
	CM.ball(b, 0.5, SLOP, Vector3(0, -0.1, 0), Vector3(0.9, 0.8, 1.4))
	CM.ball(b, 0.18, HAZ, Vector3(0, -0.02, 0.72), Vector3(0.8, 0.5, 1.6))
	CM.ball(b, 0.28, SUIT, Vector3(0, 0.45, -0.1), Vector3(1, 1.1, 0.9))     # rider
	CM.ball(b, 0.22, BRASS, Vector3(0, 0.82, -0.05))
	CM.cyl(b, 0.09, 0.12, 0.16, FEZ, Vector3(0, 1.06, -0.05), Vector3.ZERO, 10)
	_eyes(b, body, Vector3(0, 0.84, 0.14), 0.07, 0.08, 14.0)
	CM.ball(b, 0.09, Color(1, 1, 1), Vector3(-0.15, 0.12, 0.55))
	CM.ball(b, 0.09, Color(1, 1, 1), Vector3(0.15, 0.12, 0.55))
	CM.commit(body, b)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var w := _node(body, "WingL" if i == 0 else "WingR", Vector3(sx * 0.35, 0.0, 0))
		var wb := GM.begin()
		CM.ball(wb, 0.6, SLOP_D, Vector3(sx * 0.55, 0, -0.05), Vector3(1.0, 0.12, 0.55))
		CM.commit(w, wb)


static func _m_manta_swooper(body: Node3D) -> void:
	var b := GM.begin()
	var c := Color("5a6ad8")
	CM.ball(b, 0.6, c, Vector3.ZERO, Vector3(1.0, 0.35, 1.0))
	CM.ball(b, 0.4, Color("c8d0ff"), Vector3(0, -0.08, 0.1), Vector3(1.0, 0.3, 0.9))
	CM.cyl(b, 0.04, 0.01, 1.2, c.darkened(0.2), Vector3(0, 0, -1.0), Vector3(90, 0, 0), 6)
	_eyes(b, body, Vector3(0, 0.18, 0.5), 0.1, 0.16)
	_mouth(b, Vector3(0, -0.05, 0.6), 0.12, 0.05, false)
	CM.commit(body, b)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var w := _node(body, "WingL" if i == 0 else "WingR", Vector3(sx * 0.4, 0, 0))
		var wb := GM.begin()
		CM.ball(wb, 0.8, c, Vector3(sx * 0.6, 0, -0.1), Vector3(1.0, 0.08, 0.6))
		CM.commit(w, wb)


static func _m_chandelier_bat(body: Node3D) -> void:
	# a slop bat that stole a crystal chandelier earring
	var b := GM.begin()
	CM.ball(b, 0.42, Color("6a4a8a"), Vector3.ZERO, Vector3(1, 0.95, 0.9))
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.0, 0.14, 0.35, Color("6a4a8a"), Vector3(sx * 0.2, 0.45, 0), Vector3(0, 0, -15 * sx), 8)   # ears
	CM.ball(b, 0.15, Color("bfe9ff"), Vector3(0, -0.55, 0.1), Vector3(1, 1.4, 1))    # dangling crystal
	CM.cyl(b, 0.02, 0.02, 0.2, BRASS, Vector3(0, -0.38, 0.1), Vector3.ZERO, 6)
	_eyes(b, body, Vector3(0, 0.1, 0.34), 0.12, 0.14)
	_mouth(b, Vector3(0, -0.15, 0.38), 0.08, 0.05)
	CM.commit(body, b)
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var w := _node(body, "WingL" if i == 0 else "WingR", Vector3(sx * 0.35, 0.05, 0))
		var wb := GM.begin()
		CM.ball(wb, 0.55, Color("3d2a55"), Vector3(sx * 0.45, 0, 0), Vector3(1.0, 0.5, 0.1))
		CM.commit(w, wb)


static func _m_drone_swarmer(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.32, CREAM, Vector3.ZERO, Vector3(1, 0.8, 1))
	CM.torus(b, 0.3, 0.4, Color("4fa3ff"), Vector3.ZERO)
	CM.ball(b, 0.2, Color("4fa3ff"), Vector3(0, 0, 0.22), Vector3(1, 1, 0.5))
	CM.commit(body, b)
	var pb := GM.begin()
	CM.ball(pb, 0.08, INK, Vector3(0, 0, 0.08), Vector3(1, 1, 0.4))
	var pn := _node(body, "Pupils", Vector3(0, 0, 0.32))
	CM.commit(pn, pb, "noline")
	var sp := _node(body, "Spin", Vector3(0, 0.4, 0))
	var sb := GM.begin()
	CM.ball(sb, 0.35, STEEL, Vector3.ZERO, Vector3(1, 0.06, 0.15))
	CM.ball(sb, 0.35, STEEL, Vector3.ZERO, Vector3(0.15, 0.06, 1))
	CM.commit(sp, sb)


static func _m_saucer_swooper(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.6, Color("ffd23f"), Vector3.ZERO, Vector3(1.0, 0.28, 1.0))
	CM.ball(b, 0.3, Color(0.75, 0.95, 1.0), Vector3(0, 0.15, 0))
	CM.ball(b, 0.2, Color("b07ae8"), Vector3(0, 0.18, 0.05))
	_eyes(b, body, Vector3(0, 0.26, 0.2), 0.06, 0.07)
	CM.commit(body, b)
	var gl := _node(body, "Glow", Vector3(0, -0.12, 0))
	var glb := GM.begin()
	for i in 4:
		var a := TAU * i / 4.0
		CM.ball(glb, 0.07, Color("ff5ad0"), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45))
	CM.commit(gl, glb, "flat")


# ================================================================ AERIAL (goons aloft)

static func _m_balloon_goon(body: Node3D) -> void:
	var b := GM.begin()
	_goon(body, b, SUIT, true)
	CM.cyl(b, 0.01, 0.01, 1.0, INK, Vector3(0.1, 2.3, -0.05), Vector3(0, 0, -6), 4)   # string
	CM.commit(body, b)
	var lf := _node(body, "Lift", Vector3(0.15, 3.4, -0.05))
	var lb := GM.begin()
	CM.ball(lb, 0.62, Color("ff5a8a"), Vector3.ZERO, Vector3(1, 1.15, 1))
	CM.ball(lb, 0.16, Color("ffc0d8"), Vector3(-0.22, 0.28, 0.45), Vector3(1, 1.4, 0.5))
	CM.cyl(lb, 0.08, 0.02, 0.14, Color("ff5a8a"), Vector3(0, -0.72, 0), Vector3.ZERO, 8)
	CM.commit(lf, lb)
	var g := _node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.55, STEEL, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)


static func _m_prop_goon(body: Node3D) -> void:
	var b := GM.begin()
	_goon(body, b, Color("5ed46a"), true)
	CM.cyl(b, 0.03, 0.03, 0.3, INK, Vector3(0, 2.05, -0.02), Vector3.ZERO, 6)
	CM.commit(body, b)
	var sp := _node(body, "Spin", Vector3(0, 2.2, -0.02))
	var sb := GM.begin()
	CM.ball(sb, 0.6, Color("ffd23f"), Vector3.ZERO, Vector3(1, 0.05, 0.16))
	CM.ball(sb, 0.6, Color("4fa3ff"), Vector3.ZERO, Vector3(0.16, 0.05, 1))
	CM.ball(sb, 0.08, FEZ, Vector3(0, 0.03, 0))
	CM.commit(sp, sb)
	var g := _node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.55, STEEL, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)


static func _m_umbrella_goon(body: Node3D) -> void:
	# a Sogsworth goon floating down under a bubble-umbrella
	var b := GM.begin()
	_goon(body, b, Color("2fb5a8"), true)
	CM.cyl(b, 0.03, 0.03, 1.3, INK, Vector3(-0.3, 2.2, 0), Vector3.ZERO, 6)
	CM.commit(body, b)
	var lf := _node(body, "Lift", Vector3(-0.3, 2.95, 0))
	var lb := GM.begin()
	CM.ball(lb, 1.0, Color("bfe9ff"), Vector3.ZERO, Vector3(1, 0.45, 1))
	for i in 6:
		var a := TAU * i / 6.0
		CM.ball(lb, 0.14, CREAM, Vector3(cos(a) * 0.9, -0.15, sin(a) * 0.9))
	CM.ball(lb, 0.1, FEZ, Vector3(0, 0.45, 0))
	CM.commit(lf, lb)
	var g := _node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.55, STEEL, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)


static func _m_para_trooper(body: Node3D) -> void:
	var b := GM.begin()
	_goon(body, b, Color("8a7a4a"), true)
	CM.commit(body, b)
	var lf := _node(body, "Lift", Vector3(0, 3.3, 0))
	var lb := GM.begin()
	CM.ball(lb, 1.2, Color(1, 1, 1), Vector3.ZERO, Vector3(1, 0.5, 0.8))
	CM.ball(lb, 1.21, FEZ, Vector3(0, 0.02, 0), Vector3(0.35, 0.5, 0.81))
	for sx in [-1.0, 1.0]:
		CM.cyl(lb, 0.015, 0.015, 1.6, INK, Vector3(sx * 0.55, -0.9, 0), Vector3(0, 0, sx * 22), 4)
	CM.commit(lf, lb)
	var g := _node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.55, STEEL, Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)
