extends Node3D
## Dolphin Disco Isle's platforming playground and its seven DISCO PEARLS.
## A child of beegee_island.gd (built by its build()), in island-local
## coordinates. Adds Pearl Point, a west annex with the Glitter Tower, the
## Bass Drum Vault and the cliff-side boardwalk, plus a Beat Bridge out over
## the sea, glitter geysers on the promenade and a hidden Backstage Grotto.
##
## Challenges (each ends in a Disco Pearl worth PEARL_PAY rubies):
##   tower  - step on the gold pad, then climb the Glitter Tower's spiralling
##            records before the clock runs out (TOWER_TIME s)
##   rings  - touch all 8 neon rings round the island; a pearl appears over
##            the dance floor
##   beat   - the Beat Bridge: platforms over the sea are only solid on
##            their half of the beat (they pulse with the disco)
##   secret - the Backstage Grotto behind the stage
##   spout  - spray Spout's water into the four Glitter Geysers
##   race   - race Zippy the dolphin along the cliff-side boardwalk
##   pound  - ground-pound the four drums in the Bass Drum Vault
## All seven: Story.finish_quest("pearls") + the Mirror Ball Cap.
## Flags: dp_<id> (Story.DISCO_PEARLS). Progress n/7 on the dock sign and in
## the journal ("pearls" side quest). Checks: disco_pearl_steps.gd.
## Perf: static meshes, one MultiMesh for the confetti, animation only while
## the camera is within ANIM_DIST.

const Toon = preload("res://scripts/toon.gd")
const Story = preload("res://scripts/story.gd")
const CM = preload("res://scripts/char_models.gd")
const Side = preload("res://scripts/side_content.gd")
const MG = preload("res://scripts/minigame_ui.gd")   # UX agent: shared minigame start / score / results cards
var _mg_show := ""   # last text this script put in the shared score widget
const Fx = preload("res://scripts/fx.gd")

const G := 2.0
const PEARL_PAY := 25
const ANIM_DIST := 190.0
## Pearl Point (the annex) centre, island-local.
const AC := Vector3(-84, 0, 4)
const TOWER_TIME := 75.0
const TOWER_STEPS := 16
const TOWER_TOP := 26.0
const BRIDGE_N := 8
const RACE_TIME := 8.0
const BW_Z := 27.0
const BW_X0 := -64.0
const BW_X1 := -104.0
const GEYSER_C := Vector3(38, 0, 24)
const VAULT_C := Vector3(-104, 0, 2)
const NEON := [Color("ff4fb8"), Color("3ff0ff"), Color("b45cff"), Color("ffe14a"), Color("5cff8a"), Color("ff8a3d")]
## The 8 neon rings (island-local centres).
const RINGS := [
	Vector3(-8, G + 1.4, -1), Vector3(13.5, G + 7.8, -33), Vector3(15, G + 1.5, -1.5), Vector3(0, 2.6, 66),
	Vector3(-70, G + 5.2, -12), Vector3(-84, G + 1.6, 27), Vector3(-84, G + 1.6, -39.6), Vector3(-87.0, G + 15.0, 0.5),
]

var isle                      # beegee_island.gd
var t := 0.0
var pearls := {}              # id -> Node3D (the floating pearl)
var pearl_at := {}            # id -> island-local position
var sign_label: Label3D
var hud_label: Label
var _hl: CanvasLayer
var spin_nodes: Array = []    # [Node3D, speed] records / mirror balls
var bouncers: Array = []      # [island-local top centre, radius, launch v, cone node]
var bounce_cd := 0.0
var launches := 0             # tests
# tower
var tower_t := 0.0            # > 0 while the climb clock runs
var tower_pad := Vector3.ZERO
# rings
var ring_nodes: Array = []
var ring_got: Array = []
# beat bridge
var bridge: Array = []        # [StaticBody3D, CollisionShape3D, mesh, group 0/1, local pos]
var bridge_phase := -1
var bridge_end := Vector3.ZERO
# spout geysers
var geysers: Array = []       # [StaticBody3D, fill 0..1, jet node]
var geyser_lit: Array = []
# race
var racing := false
var race_t := 0.0
var zippy: Node3D
var race_result := ""         # "", "won", "lost" (tests)
# pound vault
var drums: Array = []         # [StaticBody3D, cap node]
var drum_on: Array = []
# dressing
var confetti_mm: MultiMesh
var confetti: Array = []      # [pos, vel, life]
var cannon_t := 0.0
var cannons: Array = []
var tourists: Array = []      # [Node3D, base, phase]


func build(island) -> void:
	isle = island
	name = "DiscoPearls"
	_annex()
	_tower()
	_rings()
	_bridge()
	_grotto()
	_geysers()
	_boardwalk()
	_vault()
	_bouncers()
	_dressing()
	_dock_sign()
	_hud()
	_refresh()


# ------------------------------------------------------------------ helpers

func _glow(c: Color, a: float = 1.0) -> StandardMaterial3D:
	return isle.glow_mat(c, a)


func _gmesh(mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	return isle._mesh(mesh, _glow(c), pos, rot, parent if parent else self)


func _plat(size: Vector3, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> StaticBody3D:
	return Toon.solid_box(self, size, c, pos, rot)


func _record(pos: Vector3, r: float, label: Color) -> void:
	# a spinning vinyl record platform (round collider, so spinning is visual)
	Toon.solid(self, Toon.cyl_mesh(r, r, 0.3, 24), Color("1d1828"), pos)
	var top := Node3D.new()
	top.position = pos + Vector3(0, 0.16, 0)
	add_child(top)
	Toon.cyl(top, r * 0.36, r * 0.36, 0.03, label, Vector3.ZERO, Vector3.ZERO, false, 16)
	Toon.cyl(top, 0.08, 0.08, 0.05, Color("fbf8f2"), Vector3.ZERO, Vector3.ZERO, false, 8)
	Toon.box(top, Vector3(r * 1.5, 0.02, 0.05), Color("4a4458"), Vector3(0, 0.01, r * 0.3), Vector3.ZERO, false)
	spin_nodes.append([top, 1.6])


func _ploc() -> Vector3:
	var p = Game.player
	if p == null:
		return Vector3(99999, 0, 0)
	return to_local(p.global_position)


func _pearl(id: String, pos: Vector3) -> void:
	var n := Node3D.new()
	n.name = "Pearl_" + id
	n.position = pos
	add_child(n)
	var core := SphereMesh.new()
	core.radius = 0.42
	core.height = 0.84
	var m := Toon.mat(Color("fff4fb"), true, 0.9)
	var mi := MeshInstance3D.new()
	mi.mesh = core
	mi.material_override = m
	n.add_child(mi)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.62
	ring.outer_radius = 0.72
	ring.rings = 18
	ring.ring_segments = 6
	_gmesh(ring, Color("ff8fd0"), Vector3.ZERO, Vector3(70, 0, 0), n)
	_gmesh(ring, Color("3ff0ff"), Vector3.ZERO, Vector3(-70, 0, 0), n)
	var glow := SphereMesh.new()
	glow.radius = 0.9
	glow.height = 1.8
	isle._mesh(glow, _glow(Color("ffd0f0"), 0.25), Vector3.ZERO, Vector3.ZERO, n)
	pearls[id] = n
	pearl_at[id] = pos


func _bouncer(pos: Vector3, v: float) -> void:
	# a bouncy speaker cone: stand on it and it launches you up
	Toon.solid(self, Toon.cyl_mesh(1.3, 1.5, 1.0, 18), Color("15111e"), pos + Vector3(0, 0.5, 0))
	var cone := Node3D.new()
	cone.position = pos + Vector3(0, 1.02, 0)
	add_child(cone)
	Toon.cyl(cone, 1.1, 0.35, 0.18, Color("4a4458"), Vector3.ZERO, Vector3.ZERO, false, 18)
	var dust := Toon.cyl(cone, 0.32, 0.32, 0.06, Color("ff4fb8"), Vector3(0, 0.08, 0), Vector3.ZERO, false, 12)
	dust.material_override = _glow(Color("ff4fb8"))
	bouncers.append([pos + Vector3(0, 1.0, 0), 1.25, v, cone])


# ------------------------------------------------------------------ build

func _annex() -> void:
	# Pearl Point: a second plateau joined to the main island's west beach (east is the (160, 400) naval zone)
	Toon.land(self, 36.0, 29.0, -5.0, 1.0, isle.SAND, AC.x, AC.z)
	Toon.land(self, 27.0, 24.0, 1.0, G, isle.GRASS, AC.x, AC.z)
	var lb := Toon.sign_label(self, "PEARL POINT", AC + Vector3(22, G + 3.0, -2), 70, Color("3ff0ff"))
	lb.outline_modulate = Color("b4206e")


func _tower() -> void:
	var c := AC + Vector3(0, G, 0)
	# the glittering pillar with stripes of neon
	Toon.solid(self, Toon.cyl_mesh(2.4, 2.8, TOWER_TOP, 20), Color("d8d0ff"), c + Vector3(0, TOWER_TOP * 0.5, 0))
	var band := TorusMesh.new()
	band.inner_radius = 2.45
	band.outer_radius = 2.75
	band.rings = 24
	band.ring_segments = 4
	for k in 6:
		var bm := _gmesh(band, NEON[k % NEON.size()], c + Vector3(0, 3.0 + k * 4.0, 0))
		bm.scale = Vector3(1, 0.5, 1)
	# spiral of platforms: plain steps with a spinning record every fourth
	for k in TOWER_STEPS:
		var a := k * 0.5
		var p := c + Vector3(cos(a) * 4.6, 1.5 + k * 1.5, sin(a) * 4.6)
		if k % 4 == 3:
			_record(p, 1.5, NEON[k % NEON.size()])
		else:
			_plat(Vector3(2.4, 0.4, 2.2), NEON[k % NEON.size()].lightened(0.2), p, Vector3(0, -rad_to_deg(a), 0))
	# the top: a round stage with a mirror ball
	Toon.solid(self, Toon.cyl_mesh(3.6, 3.0, 0.6, 24), Color("b45cff"), c + Vector3(0, TOWER_TOP + 0.3, 0))
	var mb := Node3D.new()
	mb.position = c + Vector3(0, TOWER_TOP + 5.0, 0)
	add_child(mb)
	Toon.ball(mb, 1.2, Color("dfe6f2"))
	for k in 10:
		var a2 := k * TAU / 10.0
		Toon.box(mb, Vector3(0.3, 0.3, 0.05), NEON[k % NEON.size()], Vector3(cos(a2) * 1.18, sin(k * 1.7) * 0.5, sin(a2) * 1.18), Vector3(0, -rad_to_deg(a2) + 90, 0), false)
	spin_nodes.append([mb, 0.8])
	Toon.cyl(self, 0.05, 0.05, 3.2, Color("b9b9c9"), c + Vector3(0, TOWER_TOP + 7.8, 0), Vector3.ZERO, false, 6)
	_pearl("tower", c + Vector3(0, TOWER_TOP + 1.6, 0))
	# the gold start pad at the foot
	tower_pad = c + Vector3(7.5, 0, 3.5)
	Toon.solid(self, Toon.cyl_mesh(1.1, 1.2, 0.2, 18), Color("ffcf3a"), tower_pad + Vector3(0, 0.1, 0))
	var sl := Toon.sign_label(self, "GLITTER TOWER  ~ step on the gold pad, beat the clock ~", tower_pad + Vector3(0, 2.6, 0), 40, Color("ffe14a"))
	sl.outline_modulate = Color("1d1828")


func _rings() -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.05
	tm.rings = 20
	tm.ring_segments = 6
	for i in RINGS.size():
		var n := _gmesh(tm, NEON[i % NEON.size()], RINGS[i], Vector3(90, 0, 0))
		ring_nodes.append(n)
		ring_got.append(false)
	_pearl("rings", isle.FLOOR_C + Vector3(0, G + 1.6, 0))


func _bridge() -> void:
	# from Pearl Point's north shore out over the sea to the Moon Rock
	for i in BRIDGE_N:
		var p := AC + Vector3(0, G, -26.0 - i * 4.4)
		var b := StaticBody3D.new()
		b.position = p
		add_child(b)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.2, 0.5, 3.2)
		cs.shape = bs
		b.add_child(cs)
		var bm := BoxMesh.new()
		bm.size = bs.size
		var mi: MeshInstance3D = isle._mesh(bm, _glow(NEON[(i % 2) * 2]), Vector3.ZERO, Vector3.ZERO, b)
		bridge.append([b, cs, mi, i % 2, p])
	bridge_end = AC + Vector3(0, G, -26.0 - BRIDGE_N * 4.4 - 1.6)
	Toon.solid(self, Toon.cyl_mesh(3.0, 4.0, 8.0, 14), Color("8a7fc8"), bridge_end + Vector3(0, -4.0 + 0.1, 0))
	Toon.solid(self, Toon.cyl_mesh(2.0, 2.0, 0.3, 14), Color("ffe14a"), bridge_end + Vector3(0, 0.2, 0))
	_pearl("beat", bridge_end + Vector3(0, 1.6, 0))
	var sl := Toon.sign_label(self, "BEAT BRIDGE  ~ hop on the beat ~", AC + Vector3(0, G + 2.4, -22.5), 44, Color("3ff0ff"))
	sl.outline_modulate = Color("1d1828")


func _grotto() -> void:
	# a rocky mound behind the stage; its doorway faces the backdrop (hidden
	# from the dance floor). Inside: glowing crystals and a pearl.
	var gc := Vector3(0, G, -46)
	var rock := Color("4a3f66")
	Toon.solid_box(self, Vector3(9, 4.4, 0.8), rock, gc + Vector3(0, 2.2, -3.6))            # back
	for sx in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.8, 4.4, 8.0), rock, gc + Vector3(sx * 4.1, 2.2, 0))   # sides
		Toon.solid_box(self, Vector3(3.0, 4.4, 0.8), rock, gc + Vector3(sx * 3.0, 2.2, 3.6))  # front, a doorway in the middle
	Toon.solid_box(self, Vector3(9, 0.8, 8.0), rock.darkened(0.15), gc + Vector3(0, 4.8, 0))  # roof
	for k in 5:
		var a := k * 1.3
		var cp := gc + Vector3(cos(a) * 2.8, 0.5, sin(a) * 2.2 - 0.6)
		var cr := Toon.cyl(self, 0.0, 0.3, 1.1 + (k % 3) * 0.4, NEON[k % NEON.size()], cp + Vector3(0, 0.5, 0), Vector3(0, 0, (k - 2) * 12.0), false, 6)
		cr.material_override = _glow(NEON[k % NEON.size()])
	var sl := Toon.sign_label(self, "BACKSTAGE ~ band only ~", gc + Vector3(0, 3.0, 4.1), 36, Color("fbf8f2"))
	sl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_pearl("secret", gc + Vector3(0, 1.3, -1.0))


func _geysers() -> void:
	var c := GEYSER_C + Vector3(0, G, 0)
	Toon.solid(self, Toon.cyl_mesh(2.0, 2.2, 0.5, 20), Color("d8d0ff"), c + Vector3(0, 0.25, 0))
	_pearl("spout", c + Vector3(0, 1.8, 0))
	for k in 4:
		var a := k * TAU / 4.0 + PI * 0.25
		var p := c + Vector3(cos(a) * 6.0, 0, sin(a) * 6.0)
		var b := Geyser.new()
		b.ds = self
		b.idx = k
		b.position = p + Vector3(0, 0.5, 0)
		add_child(b)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.1
		sh.height = 1.0
		cs.shape = sh
		b.add_child(cs)
		Toon.cyl(b, 1.1, 1.2, 1.0, Color("6a5a9a"), Vector3.ZERO, Vector3.ZERO, true, 16)
		var bowl := Toon.cyl(b, 0.85, 0.85, 0.05, Color("2b2238"), Vector3(0, 0.51, 0), Vector3.ZERO, false, 16)
		var jet := MeshInstance3D.new()
		var jm := CylinderMesh.new()
		jm.top_radius = 0.15
		jm.bottom_radius = 0.4
		jm.height = 1.0
		jet.mesh = jm
		jet.material_override = _glow(NEON[k + 1])
		jet.position = Vector3(0, 0.5, 0)
		jet.visible = false
		b.add_child(jet)
		geysers.append([b, 0.0, jet, bowl])
		geyser_lit.append(false)
	var sl := Toon.sign_label(self, "GLITTER GEYSERS  ~ dry as a bone. Add water? ~", c + Vector3(0, 3.2, 0), 40, Color("3ff0ff"))
	sl.outline_modulate = Color("1d1828")


func _boardwalk() -> void:
	# the cliff-side boardwalk along Pearl Point's south shore, with two gaps
	var gaps := [-92.0, -76.0]
	var x := BW_X1
	var segs: Array = []
	var cur0 := BW_X1
	for gx in gaps:
		segs.append([cur0, gx - 1.1])
		cur0 = gx + 1.1
	segs.append([cur0, BW_X0])
	for s in segs:
		var x0: float = s[0]
		var x1: float = s[1]
		Toon.solid_box(self, Vector3(x1 - x0, 0.3, 2.6), Color("c08850"), Vector3((x0 + x1) * 0.5, G + 0.35, BW_Z))
		x = x0
		while x <= x1:
			Toon.cyl(self, 0.12, 0.12, 4.0, Color("6b4423"), Vector3(x, G - 1.6, BW_Z + 1.2), Vector3.ZERO, true, 6)
			x += 4.0
		# a neon rail on the sea side
		var rail := BoxMesh.new()
		rail.size = Vector3(x1 - x0, 0.08, 0.08)
		_gmesh(rail, Color("ff4fb8"), Vector3((x0 + x1) * 0.5, G + 1.4, BW_Z + 1.25))
	Toon.box(self, Vector3(0.2, 3.0, 0.2), Color("fbf8f2"), Vector3(BW_X1 + 0.5, G + 2.0, BW_Z - 1.2))
	Toon.box(self, Vector3(1.4, 0.9, 0.06), Color("ffe14a"), Vector3(BW_X1 + 1.2, G + 3.0, BW_Z - 1.2))
	Toon.sign_label(self, "FINISH", Vector3(BW_X1 + 1.2, G + 3.9, BW_Z - 1.2), 48, Color("ffe14a"))
	# Zippy the dolphin, who waits in the water by the start
	zippy = Node3D.new()
	zippy.name = "Zippy"
	add_child(zippy)
	var c := Color("78a8d8")
	Toon.ball(zippy, 0.5, c, Vector3.ZERO, Vector3(0.8, 0.75, 2.2))
	Toon.ball(zippy, 0.36, Color("eaf6ff"), Vector3(0, -0.15, 0.15), Vector3(0.8, 0.5, 2.0), false)
	Toon.cyl(zippy, 0.05, 0.1, 0.45, c, Vector3(0, 0.0, 1.15), Vector3(90, 0, 0), true, 8)
	Toon.add_mesh(zippy, Toon.prism_mesh(Vector3(0.08, 0.5, 0.55)), c.darkened(0.12), Vector3(0, 0.48, -0.1), Vector3(-20, 0, 0))
	Toon.box(zippy, Vector3(0.8, 0.05, 0.25), c.darkened(0.12), Vector3(0, 0, -1.1))
	Toon.add_mesh(zippy, Toon.torus_mesh(0.42, 0.5), Color("ff4fb8"), Vector3(0, 0.18, 0.55), Vector3(70, 0, 0))   # sweatband
	for sx in [-1.0, 1.0]:
		Toon.ball(zippy, 0.07, Color("161018"), Vector3(0.28 * sx, 0.12, 0.7), Vector3.ONE, false)
		Toon.ball(zippy, 0.025, Color.WHITE, Vector3(0.3 * sx, 0.16, 0.74), Vector3.ONE, false)
	zippy.position = Vector3(BW_X0, 0.2, BW_Z + 5.0)
	zippy.rotation.y = -PI * 0.5
	var sp = Side.Spot.new()
	sp.prompt = "Play: Race Zippy"
	sp.on_use = _talk_zippy
	sp.interact_radius = 3.2
	sp.position = Vector3(BW_X0 - 1.0, G + 0.6, BW_Z)
	add_child(sp)


func _vault() -> void:
	# the Bass Drum Vault: a walled room with four big drums to ground-pound
	var c := VAULT_C + Vector3(0, G, 0)
	var wall := Color("b45cff")
	Toon.solid_box(self, Vector3(12, 3.2, 0.6), wall, c + Vector3(0, 1.6, -6))
	Toon.solid_box(self, Vector3(12, 3.2, 0.6), wall, c + Vector3(0, 1.6, 6))
	Toon.solid_box(self, Vector3(0.6, 3.2, 12), wall, c + Vector3(-6, 1.6, 0))
	for sz in [-1.0, 1.0]:
		Toon.solid_box(self, Vector3(0.6, 3.2, 4.4), wall, c + Vector3(6, 1.6, sz * 3.8))   # doorway in the east wall (faces the tower)
	var lb := Toon.sign_label(self, "BASS DRUM VAULT", c + Vector3(6.4, 3.8, 0), 48, Color("ffe14a"))
	lb.outline_modulate = Color("1d1828")
	for k in 4:
		var p := c + Vector3((k % 2) * 5.0 - 2.5, 0, (k / 2) * 5.0 - 2.5)
		var d := Drum.new()
		d.ds = self
		d.idx = k
		d.position = p + Vector3(0, 0.3, 0)
		add_child(d)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.0
		sh.height = 0.6
		cs.shape = sh
		d.add_child(cs)
		Toon.cyl(d, 1.0, 1.0, 0.6, Color("e0453a"), Vector3.ZERO, Vector3.ZERO, true, 18)
		var cap := Toon.cyl(d, 0.92, 0.92, 0.05, Color("fbf8f2"), Vector3(0, 0.31, 0), Vector3.ZERO, false, 18)
		drums.append([d, cap])
		drum_on.append(false)
	_pearl("pound", c + Vector3(0, 1.6, 0))


func _bouncers() -> void:
	# launch pads: up the speaker stack, onto the kiosk roof, half-way up the tower
	_bouncer(Vector3(17.6, G, -29.0), 19.0)
	_bouncer(Vector3(-64.0, G, -6.0), 15.0)
	_bouncer(AC + Vector3(-5.5, G, 5.5), 21.0)
	# a promenade kiosk with a flat roof (ring on top)
	Toon.solid_box(self, Vector3(5, 3.6, 4), Color("ff8fd0"), Vector3(-70, G + 1.8, -12))
	Toon.solid_box(self, Vector3(6, 0.3, 5), Color("fbf8f2"), Vector3(-70, G + 3.75, -12))
	var kl := Toon.sign_label(self, "SNO-CONES", Vector3(-70, G + 2.6, -9.9), 40, Color("1d1828"))
	kl.billboard = BaseMaterial3D.BILLBOARD_DISABLED


func _dressing() -> void:
	# neon palms round Pearl Point
	for k in 7:
		var a := k * TAU / 7.0 + 0.4
		var p := AC + Vector3(cos(a) * 20.0, G, sin(a) * 20.0)
		if absf(p.x - VAULT_C.x) < 8.0 and absf(p.z - VAULT_C.z) < 8.0:
			continue
		if p.z < AC.z - 15.0 and absf(p.x - AC.x) < 4.0:
			continue
		Toon.palm(self, p, 6.0, 0.0)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.3
		ring.outer_radius = 0.42
		ring.rings = 12
		ring.ring_segments = 6
		_gmesh(ring, NEON[k % NEON.size()], p + Vector3(0, 0.8, 0))
	# animal tourists on the promenade, in shades and swim rings
	var kinds := [["penguin", Color("2b2b3a")], ["hippo", Color("a89ac8")], ["flamingo", Color("ff8fb0")], ["capybara", Color("b08a5a")], ["walrus", Color("a07858")], ["toucan", Color("2b2b3a")]]
	for k in kinds.size():
		var ex := {"sunglasses": NEON[k % NEON.size()]} if k % 2 == 0 else {"swim_ring": NEON[(k + 2) % NEON.size()]}
		var an := CM.animal(str(kinds[k][0]), kinds[k][1], 0.5, Color(0, 0, 0, 0), ex)
		var bp := Vector3(-36.0 - k * 2.4, G, 10.0 + (k % 2) * 2.5)
		an.position = bp
		an.rotation.y = -PI * 0.5 + (k % 3 - 1) * 0.6
		add_child(an)
		tourists.append([an, bp, k * 0.9])
	# confetti cannons by the dance floor
	for sx in [-1.0, 1.0]:
		var cp: Vector3 = isle.FLOOR_C + Vector3(sx * 9.5, G, -4.5)
		Toon.cyl(self, 0.35, 0.45, 1.2, Color("ffcf3a"), cp + Vector3(0, 0.6, 0), Vector3(0, 0, -sx * 20.0), true, 12)
		cannons.append(cp + Vector3(-sx * 0.3, 1.4, 0))
	var q := QuadMesh.new()
	q.size = Vector2(0.18, 0.12)
	confetti_mm = isle._mm(q, 120, self)
	confetti_mm.visible_instance_count = 0
	# sparkly water: glints on the sea round Pearl Point
	var glint := QuadMesh.new()
	glint.size = Vector2(0.5, 0.5)
	var gm: MultiMesh = isle._mm(glint, 90, self)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 90:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(38.0, 52.0)
		var bs := Basis(Vector3.RIGHT, -PI * 0.5).rotated(Vector3.UP, rng.randf() * TAU)
		gm.set_instance_transform(i, Transform3D(bs, AC + Vector3(cos(a) * rr, 0.25, sin(a) * rr)))
		gm.set_instance_color(i, Color("e8fbff"))


func _dock_sign() -> void:
	var p := Vector3(3.6, 1.0, isle.R + 2.0)
	Toon.box(self, Vector3(0.2, 2.6, 0.2), Color("6b4423"), p + Vector3(0, 1.3, 0))
	Toon.box(self, Vector3(2.8, 1.1, 0.12), Color("1d1828"), p + Vector3(0, 2.4, 0))
	sign_label = Toon.sign_label(self, "", p + Vector3(0, 2.4, 0.1), 44, Color("ffe14a"))
	sign_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sign_label.rotation.y = PI


func _hud() -> void:
	_hl = CanvasLayer.new()
	_hl.layer = 5
	add_child(_hl)
	hud_label = Label.new()
	hud_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hud_label.position.y = 70
	hud_label.add_theme_font_size_override("font_size", 30)
	hud_label.add_theme_color_override("font_color", Color("ffe14a"))
	hud_label.add_theme_color_override("font_outline_color", Color("1d1828"))
	hud_label.add_theme_constant_override("outline_size", 8)
	hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_label.visible = false
	_hl.add_child(hud_label)


# ------------------------------------------------------------------ state

func count() -> int:
	return Story.pearl_count()


func _refresh() -> void:
	sign_label.text = "DISCO PEARLS\n%d / %d" % [count(), Story.DISCO_PEARLS.size()]
	for id in pearls:
		(pearls[id] as Node3D).visible = _pearl_open(str(id))
	var rdone := Game.flag("dp_rings")
	for i in ring_nodes.size():
		(ring_nodes[i] as Node3D).visible = not rdone and not ring_got[i]


func _pearl_open(id: String) -> bool:
	if Game.flag("dp_" + id):
		return false
	match id:
		"tower":
			return tower_t > 0.0
		"rings":
			return not ring_got.has(false)
		"spout":
			return not geyser_lit.has(false)
		"pound":
			return not drum_on.has(false)
		"race":
			return false
	return true


## Award pearl `id` (once): rubies, the journal row, and the hat for all 7.
func award(id: String) -> void:
	if Game.flag("dp_" + id):
		return
	Game.set_flag("dp_" + id)
	Story.start_quest("pearls")
	Game.add_glass(25)
	Sfx.play("glass")
	Music.stinger("item_get")
	var n := count()
	if Game.hud:
		Game.hud.toast("★ Disco Pearl! (%d/%d)  +%s" % [n, Story.DISCO_PEARLS.size(), Game.cur(PEARL_PAY)], 3.5)
	if pearls.has(id):
		Fx.sparks((pearls[id] as Node3D).global_position, Color("ffd0f0"), 12)
	if n >= Story.DISCO_PEARLS.size():
		Story.finish_quest("pearls")
		Story.give_cosmetic("mirror_cap")
	_refresh()
	Game.request_save()


func start_tower() -> void:
	if Game.flag("dp_tower") or tower_t > 0.0:
		return
	tower_t = TOWER_TIME
	MG.start("Glitter Tower", "Climb to the pearl at the top before the clock runs out!", [["jump", "Jump"], ["move", "Climb"]])
	_refresh()


func touch_ring(i: int) -> void:
	if ring_got[i] or Game.flag("dp_rings"):
		return
	ring_got[i] = true
	Fx.sparks(global_position + (RINGS[i] as Vector3), NEON[i % NEON.size()], 8)
	isle._play_note(mini(i, isle.STONE_NOTES.size() - 1), Game.player.global_position if Game.player else global_position)
	var got := ring_got.count(true)
	if Game.hud:
		Game.hud.toast("Neon ring %d / %d%s" % [got, RINGS.size(), "  ~ a pearl appeared over the dance floor!" if got == RINGS.size() else ""], 2.0)
	_refresh()


func soak(k: int, amount: float = 0.35) -> void:
	if geyser_lit[k] or Game.flag("dp_spout"):
		return
	geysers[k][1] = minf(1.0, float(geysers[k][1]) + amount)
	if float(geysers[k][1]) >= 1.0:
		geyser_lit[k] = true
		(geysers[k][2] as Node3D).visible = true
		isle._play_note(k * 2, global_position + (geysers[k][0] as Node3D).position)
		if not geyser_lit.has(false) and Game.hud:
			Game.hud.toast("All four Glitter Geysers are gushing! A pearl rises from the fountain.", 3.0)
		_refresh()


func press_drum(k: int) -> void:
	if drum_on[k] or Game.flag("dp_pound"):
		return
	drum_on[k] = true
	var d: Node3D = drums[k][0]
	(drums[k][1] as MeshInstance3D).material_override = _glow(NEON[k + 1])
	d.position.y -= 0.2
	isle._play_note(7 - k, global_position + d.position)
	if not drum_on.has(false) and Game.hud:
		Game.hud.toast("BOOM BOOM BOOM BOOM! A pearl pops up in the Vault.", 3.0)
	_refresh()


func _talk_zippy() -> void:
	if Game.flag("dp_race"):
		await Game.say([["Zippy", "Eee-hee! Champ! You're faster than a flying fish with a jetpack."]])
		return
	var c: int = await Game.ask("Zippy", "Eee-eee! I'm Zippy, fastest fin in the disco! Race me to the FINISH flag down the boardwalk? Mind the gaps!", ["Ready, set, GO!", "Maybe later"])
	if c == 0:
		start_race()


func start_race() -> void:
	racing = true
	race_t = 0.0
	race_result = ""
	MG.start("Race Zippy", "GO! Beat Zippy to the FINISH flag down the boardwalk. Mind the gaps!", [["sprint", "Sprint"], ["jump", "Jump"]])


func _race_tick(delta: float) -> void:
	race_t += delta
	var f := clampf(race_t / RACE_TIME, 0.0, 1.0)
	zippy.position = Vector3(lerpf(BW_X0, BW_X1, f), 0.2 + absf(sin(race_t * 5.0)) * 1.2, BW_Z + 5.0)
	zippy.rotation.x = cos(race_t * 5.0) * 0.4
	var lp := _ploc()
	if absf(lp.x - BW_X1) < 2.5 and absf(lp.z - BW_Z) < 3.0 and lp.y > G - 0.5:
		racing = false
		race_result = "won"
		var first := not Game.flag("dp_race")
		await Game.say([["Zippy", "WHAT?! Beaten by a land-walker! Eee-hee-hee! Here, you earned this."]])
		award("race")
		_zippy_home()
		MG.results("Race Zippy", {"score": "%.1f s" % race_t, "reward": "Disco Pearl" if first else "", "won": true, "note": "Talk to Zippy to race again"}, false)
	elif race_t >= RACE_TIME:
		racing = false
		race_result = "lost"
		if Game.hud:
			Game.hud.toast("Zippy: Eee-hee! Again? Talk to me at the start!", 3.0)
		_zippy_home()
		MG.results("Race Zippy", {"score": "Zippy won", "won": false, "note": "Talk to Zippy to race again"}, false)


func _zippy_home() -> void:
	zippy.position = Vector3(BW_X0, 0.2, BW_Z + 5.0)
	zippy.rotation.x = 0.0


# ------------------------------------------------------------------ tick

func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	var lp := _ploc()
	if p != null:
		# HUD clock
		var show := ""
		if tower_t > 0.0:
			tower_t -= delta
			show = "Glitter Tower  %d" % int(ceil(tower_t))
			if tower_t <= 0.0:
				tower_t = 0.0
				if Game.hud:
					Game.hud.toast("Time's up! Step on the gold pad to try again.", 2.5)
				_refresh()
		if racing:
			show = "Race Zippy!  %.1f" % maxf(0.0, RACE_TIME - race_t)
			_race_tick(delta)
		# UX agent: the shared HUD score widget instead of a private label
		hud_label.visible = false
		if show != _mg_show:
			_mg_show = show
			MG.score(show)
		# the gold pad starts the climb
		if tower_t <= 0.0 and not Game.flag("dp_tower") and Vector2(lp.x - tower_pad.x, lp.z - tower_pad.z).length() < 1.3 and absf(lp.y - tower_pad.y) < 1.2:
			start_tower()
		# rings
		if not Game.flag("dp_rings"):
			for i in RINGS.size():
				if not ring_got[i] and lp.distance_to(RINGS[i] as Vector3 + Vector3(0, -0.6, 0)) < 1.7:
					touch_ring(i)
		# pearls
		for id in pearls:
			var n: Node3D = pearls[id]
			if n.visible and lp.distance_to(n.position + Vector3(0, -0.7, 0)) < 1.8:
				award(str(id))
	var cam := get_viewport().get_camera_3d()
	if cam == null or to_local(cam.global_position).distance_to(AC * 0.5) > ANIM_DIST:
		return
	_animate(delta, p, lp)


func _physics_process(delta: float) -> void:
	bounce_cd = maxf(0.0, bounce_cd - delta)
	# Beat Bridge: group 0 is solid on even half-bars, group 1 on odd
	var bt: float = isle._beat()
	var ph := int(floor(bt / 2.0)) % 2
	if ph != bridge_phase:
		bridge_phase = ph
		for b in bridge:
			var on: bool = int(b[3]) == ph
			(b[1] as CollisionShape3D).set_deferred("disabled", not on)
			(b[2] as MeshInstance3D).material_override = _glow(NEON[int(b[3]) * 2]) if on else _glow(NEON[int(b[3]) * 2], 0.22)
	# bouncy speaker cones
	var p = Game.player
	if p == null or bounce_cd > 0.0 or p.in_boat:
		return
	var lp := _ploc()
	for bo in bouncers:
		var top: Vector3 = bo[0]
		if Vector2(lp.x - top.x, lp.z - top.z).length() < float(bo[1]) and lp.y > top.y - 0.3 and lp.y < top.y + 0.6 and p.velocity.y <= 0.5:
			launch(p, float(bo[2]))
			(bo[3] as Node3D).scale = Vector3(1.2, 0.5, 1.2)
			break


func launch(p, v: float) -> void:
	bounce_cd = 0.4
	launches += 1
	if p.state != "normal":
		p.state = "normal"
	p.velocity.y = v
	p.global_position.y += 0.2
	Sfx.play("jump", 0.1, 2.0)


func bridge_solid(i: int) -> bool:
	return not (bridge[i][1] as CollisionShape3D).disabled


func _animate(delta: float, _p, _lp: Vector3) -> void:
	var bt: float = isle._beat()
	var kick := pow(1.0 - fmod(bt, 1.0), 3.0)
	for s in spin_nodes:
		(s[0] as Node3D).rotation.y += delta * float(s[1])
	for id in pearls:
		var n: Node3D = pearls[id]
		if n.visible:
			n.rotation.y += delta * 2.0
			n.scale = Vector3.ONE * (1.0 + 0.08 * kick)
	for i in ring_nodes.size():
		var rn: Node3D = ring_nodes[i]
		if rn.visible:
			rn.rotation.y = t * 1.5 + i
			rn.position.y = (RINGS[i] as Vector3).y + sin(t * 2.0 + i) * 0.15
	for bo in bouncers:
		var cn: Node3D = bo[3]
		cn.scale = cn.scale.lerp(Vector3.ONE * (1.0 + 0.06 * kick), 1.0 - exp(-10.0 * delta))
	for g in geysers:
		var jet: Node3D = g[2]
		if jet.visible:
			var hgt := 2.5 + kick * 1.5
			jet.scale = Vector3(1, hgt, 1)
			jet.position.y = 0.5 + hgt * 0.5
	for tr in tourists:
		var an: Node3D = tr[0]
		an.position = (tr[1] as Vector3) + Vector3(0, absf(sin(bt * PI + float(tr[2]))) * 0.15, 0)
	if not racing:
		zippy.position.y = 0.2 + sin(t * 1.5) * 0.15
	# confetti cannons pop every few seconds
	cannon_t -= delta
	if cannon_t <= 0.0:
		cannon_t = 5.0
		for cp in cannons:
			for k in 30:
				if confetti.size() >= confetti_mm.instance_count:
					break
				var dir := Vector3(randf_range(-2.5, 2.5), randf_range(9.0, 13.0), randf_range(-2.5, 2.5))
				confetti.append([cp, dir, 2.6, NEON[k % NEON.size()]])
	var keep: Array = []
	for c in confetti:
		c[2] = float(c[2]) - delta
		if float(c[2]) <= 0.0:
			continue
		var v: Vector3 = c[1]
		v.y -= 9.0 * delta
		v *= 1.0 - 1.2 * delta
		c[1] = v
		c[0] = (c[0] as Vector3) + v * delta
		keep.append(c)
	confetti = keep
	for i in confetti.size():
		var c2: Array = confetti[i]
		var bs := Basis(Vector3(0.3, 1, 0.5).normalized(), t * 7.0 + i)
		confetti_mm.set_instance_transform(i, Transform3D(bs, c2[0]))
		confetti_mm.set_instance_color(i, c2[3])
	confetti_mm.visible_instance_count = confetti.size()


func debug_views() -> Array:
	var c := global_position
	var vs := [
		["6a_disco_tower", AC + Vector3(-16, G + 4.0, 22), AC + Vector3(0, G + 12.0, 0), 11.0],
		["6b_disco_bridge", AC + Vector3(12, G + 6.0, -14), AC + Vector3(0, G, -44), 11.0],
		["6c_disco_point", AC + Vector3(42, G + 14.0, 30), AC + Vector3(-6, G, -2), 12.0],
		["6d_disco_vault", VAULT_C + Vector3(12, G + 6.0, 0), VAULT_C + Vector3(0, G, 0), 11.0],
		["6e_disco_geysers", GEYSER_C + Vector3(-10, G + 4.0, 12), GEYSER_C + Vector3(0, G + 1, 0), 11.0],
		["6f_disco_grotto", Vector3(0, G + 1.6, -40.5), Vector3(0, G + 1.2, -47), 11.0],
	]
	var out: Array = []
	for v in vs:
		var pos: Vector3 = c + (v[1] as Vector3)
		var look: Vector3 = c + (v[2] as Vector3) - pos
		out.append({"name": str(v[0]), "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": atan2(look.y, Vector2(look.x, look.z).length()), "face": atan2(look.x, look.z), "time": float(v[3])})
	return out


## A dry glitter geyser: Spout's spray fills it (waterpack.gd calls on_water).
class Geyser extends StaticBody3D:
	var ds
	var idx := 0

	func on_water(_p) -> void:
		ds.soak(idx)


## A big bass drum switch: only a ground pound presses it.
class Drum extends StaticBody3D:
	var ds
	var idx := 0

	func on_hit(_dmg, _at = null, kind: String = "") -> void:
		if kind == "pound":
			ds.press_drum(idx)
