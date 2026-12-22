extends RefCounted
## BIOSLOP desert foe models (DUNEFOES). Same kit and node names as bs_foe_models.gd
## (Body, Pupils, LegA/LegB, WingL/WingR, Spin, Prop, Gun, Glow). Baked once per kind.
## Colour rule: every foe reads on sand. Saturated purples, blues, magentas and teals,
## thick ink outlines (CM.commit "body"), never beige on beige.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const FM = preload("res://scripts/bs_foe_models.gd")

const INK := Color(0.10, 0.07, 0.13)
const SPICE := Color("ff8a1e")       # glowing orange spice
const SPICE_L := Color("ffd04a")
const BLUE_EYE := Color("2f7bff")    # spice-blue eyes
const SHIELD := Color("4fd8ff")

static var _tmpl := {}


static func build(kind: String) -> Node3D:
	if not _tmpl.has(kind):
		var root := Node3D.new()
		root.name = "Model"
		var body := Node3D.new()
		body.name = "Body"
		root.add_child(body)
		match kind:
			"shield_goon":
				_m_shield_goon(body, false)
			"shield_trooper":
				_m_shield_goon(body, true)
			"sand_trout":
				_m_sand_trout(body)
			"spice_cultist":
				_m_spice_cultist(body)
			"harvester_drone":
				_m_harvester_drone(body)
			"thopter_goon":
				_m_thopter_goon(body)
			_:
				FM._m_slop_blob(body)
		_tmpl[kind] = root
	return (_tmpl[kind] as Node3D).duplicate()


static func clear_cache() -> void:
	for k in _tmpl:
		var n: Node = _tmpl[k]
		if is_instance_valid(n):
			n.free()
	_tmpl.clear()


static func _blue_eyes(b: Dictionary, body: Node3D, c: Vector3, r: float, gap: float) -> void:
	# whites tinted blue, deep blue pupils: the "too much spice" look
	var pb := GM.begin()
	for sx in [-1.0, 1.0]:
		var ec := c + Vector3(sx * gap, 0, 0)
		CM.ball(b, r, Color("9fd0ff"), ec)
		CM.ball(pb, r * 0.55, BLUE_EYE.darkened(0.25), Vector3(sx * gap, -r * 0.05, r * 0.78), Vector3(1, 1, 0.45), Vector3.ZERO, 10)
		CM.ball(pb, r * 0.16, Color.WHITE, Vector3(sx * gap + r * 0.18, r * 0.12, r * 1.0), Vector3(1, 1, 0.4), Vector3.ZERO, 8)
	var pn := FM._node(body, "Pupils", c)
	CM.commit(pn, pb, "noline")


# ---------------------------------------------------------------- shield goons
## A Baron goon in a desert-blue suit with a big golden shield BELT (the "Glow" buckle).
## The shimmering bubble itself is per-foe (bs_dune_foe.gd), so it can flicker and ping.
static func _m_shield_goon(body: Node3D, trooper: bool) -> void:
	var b := GM.begin()
	var suit := Color("c0306a") if trooper else Color("3a5ee0")
	FM._goon(body, b, suit)
	# the belt: thick gold band + a buckle that glows cyan
	CM.torus(b, 0.36, 0.48, Color("ffc21a"), Vector3(0, 0.62, 0), Vector3.ZERO, Vector3(1, 1.6, 0.9))
	if trooper:
		# shoulder pads + a crest so the tougher one reads at a glance
		for sx in [-1.0, 1.0]:
			CM.ball(b, 0.22, Color("ffc21a"), Vector3(sx * 0.42, 1.08, 0), Vector3(1.1, 0.7, 1.0))
		CM.ball(b, 0.2, Color("ffe04a"), Vector3(0, 1.95, -0.1), Vector3(0.35, 1.0, 1.3))
	CM.commit(body, b)
	var gl := FM._node(body, "Glow", Vector3(0, 0.64, 0.42))
	var glb := GM.begin()
	CM.ball(glb, 0.13, SHIELD, Vector3.ZERO, Vector3(1.3, 1, 0.5))
	CM.commit(gl, glb, "flat")
	var g := FM._node(body, "Gun", Vector3(0.32, 0.85, 0.32))
	var gb := GM.begin()
	CM.cyl(gb, 0.08, 0.1, 0.62 if not trooper else 0.8, Color("4a4a5a"), Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.ball(gb, 0.15, SPICE, Vector3(0, 0.12, -0.05), Vector3(1, 1, 1.2))
	CM.commit(g, gb)


# ---------------------------------------------------------------- sand trout
## A little hot-pink wriggler: a round mouth full of goofy teeth, yellow belly. h ~ 0.7
static func _m_sand_trout(body: Node3D) -> void:
	var b := GM.begin()
	var pink := Color("ff2f8a")
	for i in 3:
		CM.ball(b, 0.26 - i * 0.05, pink if i % 2 == 0 else Color("d81f74"), Vector3(-0.22 * i, 0.3 - i * 0.04, -0.05 * i), Vector3(1, 0.9, 0.9))
	CM.ball(b, 0.32, pink, Vector3(0.15, 0.38, 0), Vector3(1.0, 1.0, 0.95))
	CM.ball(b, 0.2, Color("ffe14a"), Vector3(0.18, 0.24, 0.16), Vector3(1.2, 0.6, 0.7))   # belly
	# the round mouth (faces the camera a bit) with a ring of white teeth
	CM.ball(b, 0.16, Color("3a1430"), Vector3(0.4, 0.4, 0.14), Vector3(0.5, 1, 1))
	for i in 6:
		var a := TAU * float(i) / 6.0
		CM.ball(b, 0.045, Color.WHITE, Vector3(0.45, 0.4 + sin(a) * 0.12, 0.14 + cos(a) * 0.12), Vector3(1, 1, 1))
	CM.ball(b, 0.1, Color("8b1fd8"), Vector3(-0.5, 0.32, -0.1), Vector3(1.5, 0.6, 0.4))  # tail fin
	FM._eyes(b, body, Vector3(0.18, 0.62, 0.18), 0.09, 0.1)
	CM.commit(body, b)


# ---------------------------------------------------------------- cultist hopper
## A robed hopper (deep indigo robe, orange sash), huge blue eyes, bouncing on a spring.
static func _m_spice_cultist(body: Node3D) -> void:
	var b := GM.begin()
	var robe := Color("4b2ab8")
	CM.cyl(b, 0.18, 0.46, 1.0, robe, Vector3(0, 0.75, 0), Vector3.ZERO, 14)
	CM.ball(b, 0.38, robe.lightened(0.1), Vector3(0, 1.4, 0), Vector3(1, 1.05, 1))       # hood
	CM.ball(b, 0.3, Color("f2c29a"), Vector3(0, 1.36, 0.14), Vector3(1, 1, 0.8))          # face
	CM.torus(b, 0.3, 0.4, SPICE, Vector3(0, 0.85, 0), Vector3.ZERO, Vector3(1, 1.4, 1))   # sash
	CM.ball(b, 0.12, SPICE_L, Vector3(0.0, 1.9, -0.05), Vector3(1, 1.4, 1))                # hood tassel
	CM.cyl(b, 0.1, 0.1, 0.3, Color("9aa6b8"), Vector3(0, 0.15, 0), Vector3.ZERO, 10)       # spring
	for i in 2:
		CM.torus(b, 0.07, 0.14, Color("c8d0e0"), Vector3(0, 0.06 + i * 0.12, 0), Vector3.ZERO)
	_blue_eyes(b, body, Vector3(0, 1.42, 0.38), 0.12, 0.13)
	FM._mouth(b, Vector3(0, 1.2, 0.42), 0.1, 0.08)
	CM.commit(body, b)


# ---------------------------------------------------------------- harvester drone
## A small hazard-striped flying scoop with a rotor on top and a glowing spice tank.
static func _m_harvester_drone(body: Node3D) -> void:
	var b := GM.begin()
	CM.ball(b, 0.45, Color("ffb000"), Vector3.ZERO, Vector3(1.2, 0.75, 0.9))
	for i in 3:
		CM.box(b, Vector3(0.14, 0.62, 0.82), INK, Vector3(-0.32 + i * 0.32, 0, 0), Vector3(0, 0, 25))
	# scoop jaw underneath
	CM.box(b, Vector3(0.8, 0.14, 0.7), Color("2fb5a8"), Vector3(0.05, -0.38, 0))
	CM.box(b, Vector3(0.12, 0.3, 0.7), Color("2fb5a8"), Vector3(0.42, -0.28, 0))
	CM.cyl(b, 0.03, 0.03, 0.35, INK, Vector3(0, 0.45, 0), Vector3.ZERO, 6)
	CM.ball(b, 0.2, Color.WHITE, Vector3(0.2, 0.08, 0.34), Vector3(1, 1, 0.5))
	CM.commit(body, b)
	var pb := GM.begin()
	CM.ball(pb, 0.1, INK, Vector3(0, 0, 0.08), Vector3(1, 1, 0.4))
	var pn := FM._node(body, "Pupils", Vector3(0.22, 0.08, 0.42))
	CM.commit(pn, pb, "noline")
	var sp := FM._node(body, "Spin", Vector3(0, 0.62, 0))
	var sb := GM.begin()
	CM.ball(sb, 0.6, Color("e0393f"), Vector3.ZERO, Vector3(1, 0.05, 0.14))
	CM.ball(sb, 0.6, Color("e0393f"), Vector3.ZERO, Vector3(0.14, 0.05, 1))
	CM.commit(sp, sb)
	var gl := FM._node(body, "Glow", Vector3(-0.38, 0.12, 0.3))
	var glb := GM.begin()
	CM.ball(glb, 0.16, SPICE, Vector3.ZERO)
	CM.commit(gl, glb, "flat")
	var g := FM._node(body, "Gun", Vector3(0.3, -0.12, 0.25))
	var gb := GM.begin()
	CM.cyl(gb, 0.06, 0.08, 0.4, INK, Vector3(0, 0, 0.15), Vector3(90, 0, 0), 8)
	CM.commit(g, gb)


# ---------------------------------------------------------------- thopter goon
## A goon in a teal bubble cockpit with four flappy dragonfly wings (WingL / WingR).
static func _m_thopter_goon(body: Node3D) -> void:
	var b := GM.begin()
	FM._goon(body, b, Color("19a37a"), false)
	CM.ball(b, 0.6, Color("0e6f8a"), Vector3(0, 0.55, -0.05), Vector3(1.45, 0.6, 1.0))    # pod
	CM.cyl(b, 0.1, 0.05, 1.1, Color("0e6f8a"), Vector3(-0.95, 0.6, -0.05), Vector3(0, 0, 85), 8)  # tail
	CM.ball(b, 0.14, Color("ffc21a"), Vector3(-1.5, 0.64, -0.05))
	CM.commit(body, b)
	for i in 2:
		var w := FM._node(body, "WingL" if i == 0 else "WingR", Vector3(0, 1.05, -0.25))
		var wb := GM.begin()
		var sx := -1.0 if i == 0 else 1.0
		for j in 2:
			CM.ball(wb, 0.8, Color("5fe0ff"), Vector3(sx * 0.85, 0.05, -0.15 + j * 0.3), Vector3(1.0, 0.09, 0.3), Vector3(0, (j * 2 - 1) * 12.0, 0))
		CM.commit(w, wb)
	var g := FM._node(body, "Gun", Vector3(0.4, 0.45, 0.4))
	var gb := GM.begin()
	CM.cyl(gb, 0.07, 0.09, 0.55, Color("4a4a5a"), Vector3(0, 0, 0.2), Vector3(90, 0, 0), 10)
	CM.commit(g, gb)
