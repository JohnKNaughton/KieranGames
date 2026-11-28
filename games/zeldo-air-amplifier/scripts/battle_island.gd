extends Node3D
## FORT TURTLEBURY (cell 2,0; Frostbite Islet moved to share 3,0 with
## Stormwatch Spire). A forty-one-year cartoon siege you sail right through:
##   * the Shellguard (teal + cream, shell banner): turtle soldiers holding a
##     huge coastal fortress with a walled town, a central keep, a fortified
##     harbour with mole towers, a sea gate and a chain boom. Tactics: wall
##     cannons, archers, catapults, fire-raft decoys, sallying knights and a
##     repair crew patching glitter off the walls.
##   * the Honking Armada (plum + gold, goose banner): a fleet of chunky
##     galleons firing broadsides, plus a beachhead with trebuchets, rolling
##     siege towers and marching goose blocks.
## Everybody fights with enchanted glitter flares (nobody gets hurt; walls
## get "glittered", which is how they keep score). The flares are pooled,
## additive and drawn by ONE MultiMesh (heads + trails + flashes), puffs by a
## second. A north-south sea lane (x ~ 82..118) runs between the harbour and
## the fleet; splashes there rock the boat but never hurt. A smouldering wreck
## on a sandbar at the lane's north end hides a chest (daring reward).
## Perf: static stuff is baked (GfxMesh), soldiers are MultiMeshes, no lights;
## the simulation only runs within ACTIVE_DIST of the camera.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const BM = preload("res://scripts/battle_models.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")

const G := 2.0
const ISLE_C := Vector3(-50, 0, 0)
const ISLE_R := 88.0
const SAND := Color("f2dc9b")
const GRASS := Color("62b04a")
const STONE := Color("d9cdb4")
const STONE2 := Color("b9ab92")
const ROOF := Color("2fa3a0")
# fortress walls (local x/z bounds) and height
const FX0 := -80.0
const FX1 := 10.0
const FZ0 := -45.0
const FZ1 := 15.0
const WH := 9.0
const WT := 3.0
const GATE_X := -35.0
const KEEP_C := Vector3(-35, 0, -20)
# harbour moles + sea gate
const MOLE_X0 := 30.0
const MOLE_X1 := 78.0
const MOLE_N := -48.0
const MOLE_S := 18.0
const SEA_GATE_Z := -15.0
# the sail-through lane (between the sea gate and the fleet)
const LANE_X0 := 84.0
const LANE_X1 := 116.0
const WRECK_C := Vector3(100, 0, -138)
const SHIP_POS := [Vector3(126, 0, -88), Vector3(126, 0, -22), Vector3(126, 0, 44), Vector3(150, 0, -55), Vector3(150, 0, 11), Vector3(150, 0, 78)]
const TREB_POS := [Vector3(-70, 0, 56), Vector3(-40, 0, 62), Vector3(-10, 0, 56)]
const TOWER_X := [-62.0, -12.0]
const ACTIVE_DIST := 520.0
const NP := 56          # flare pool
const TR := 10          # trail dots per flare
const NFL := 24         # flash pool
const NPF := 170        # puff pool
const ATK_COLS := [Color(3.2, 1.1, 2.6), Color(3.0, 2.2, 0.7), Color(2.6, 0.9, 3.2)]
const DEF_COLS := [Color(0.7, 2.6, 3.0), Color(0.9, 3.0, 1.6), Color(2.4, 2.8, 3.2)]

var world
var ships: Array = []          # Node3D
var towers: Array = []         # fortress tower positions (local)
var trebs: Array = []          # [arm pivot, swing t]
var siege: Array = []          # Node3D
var rafts: Array = []          # [Node3D, t]
var chain: Node3D
var npcs: Array = []
var batteries: Array = []      # Dictionaries
var proj: Array = []           # Dictionaries (pool)
var flashes: Array = []
var puffs: Array = []
var flare_mm: MultiMesh
var puff_mm: MultiMesh
var atk_mm: MultiMesh
var def_mm: MultiMesh
var atk_base: Array = []       # [Vector3 pos, phase, yaw, group]
var def_base: Array = []       # [Vector3 pos, phase, yaw, group]
var active := false
var shots_fired := 0
var impacts := 0
var lane_splashes := 0
var night := 0.0
var t := 0.0
var _night_cd := 0.0
var _boom_cd := 0.0
var _far_cd := 0.0             # distant cannon booms (Sfx.play_far)
var _cry_cd := 3.0             # turtle / goose battle cries
var _cry_n := 0
var siege_forcing := false     # we set Music.force_track = "siege" (at sea nearby)
const SIEGE_C := Vector3(40, 0, 0)   # between the fort and the fleet
const SIEGE_R := 175.0
const Songs = preload("res://scripts/content_songs.gd")
var _rock_cd := 0.0
var _sally := 0.0


func build(w) -> void:
	world = w
	name = "BattleIsland"
	_land()
	_fortress()
	_town()
	_harbour()
	_beachhead()
	_fleet()
	_wreck()
	_armies()
	_fx_pools()
	_batteries()
	_folk()
	Music.register_theme("battle", {}, "siege", 170.0, true)
	Music.register_theme("siege", Songs.siege())   # at sea: forced by _siege_music()
	if "--battleperf" in OS.get_cmdline_user_args():
		_perf_probe.call_deferred()


# ================================================================== geometry

func _land() -> void:
	Toon.land(self, ISLE_R + 8.0, ISLE_R, -5.0, 1.0, SAND, ISLE_C.x, ISLE_C.z, 48)
	Toon.land(self, ISLE_R - 4.0, ISLE_R - 8.0, 1.0, G, GRASS, ISLE_C.x, ISLE_C.z, 48)
	# cobbled town floor inside the walls
	Toon.box(self, Vector3(FX1 - FX0 - 2.0, 0.08, FZ1 - FZ0 - 2.0), Color("cfc3a8"), Vector3((FX0 + FX1) * 0.5, G + 0.04, (FZ0 + FZ1) * 0.5), Vector3.ZERO, false)


func _wall(b: Dictionary, a: Vector3, c: Vector3) -> void:
	var d := c - a
	var ln := d.length()
	var mid := (a + c) * 0.5
	var yaw := rad_to_deg(atan2(d.x, d.z))
	var col := StaticBody3D.new()
	col.position = mid + Vector3(0, G + WH * 0.5, 0)
	col.rotation_degrees.y = yaw
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(WT, WH, ln)
	cs.shape = sh
	col.add_child(cs)
	add_child(col)
	GM.add(b, Toon.box_mesh(Vector3(WT, WH, ln)), GM.xf(mid + Vector3(0, G + WH * 0.5, 0), Vector3(0, yaw, 0)), STONE)
	GM.add(b, Toon.box_mesh(Vector3(WT + 0.3, 0.5, ln)), GM.xf(mid + Vector3(0, G + WH - 0.2, 0), Vector3(0, yaw, 0)), STONE2)
	# crenellations on both lips
	var n := int(ln / 2.2)
	var dir := d / ln
	var side := dir.cross(Vector3.UP)
	for i in n:
		var p := a + dir * (1.1 + i * 2.2)
		for s in [-1.0, 1.0]:
			GM.add(b, Toon.box_mesh(Vector3(0.5, 1.0, 1.1)), GM.xf(p + side * s * (WT * 0.5 - 0.15) + Vector3(0, G + WH + 0.45, 0), Vector3(0, yaw, 0)), STONE)


func _tower(b: Dictionary, p: Vector3, r: float, h: float, banner: Color) -> void:
	towers.append(p)
	var sb := StaticBody3D.new()
	sb.position = p + Vector3(0, G + h * 0.5, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	GM.add(b, Toon.cyl_mesh(r, r * 1.08, h, 16), GM.xf(p + Vector3(0, G + h * 0.5, 0)), STONE)
	GM.add(b, Toon.cyl_mesh(r * 1.18, r * 1.1, 1.0, 16), GM.xf(p + Vector3(0, G + h + 0.3, 0)), STONE2)
	GM.add(b, Toon.cyl_mesh(0.0, r * 1.15, r * 1.6, 16), GM.xf(p + Vector3(0, G + h + 0.8 + r * 0.8, 0)), ROOF)
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		GM.add(b, Toon.box_mesh(Vector3(0.7, 1.1, 0.25)), GM.xf(p + Vector3(cos(a) * (r * 1.09), G + h * 0.7, sin(a) * (r * 1.09)), Vector3(0, -rad_to_deg(a) + 90, 0)), Color("3b3348"))   # arrow slits
	Toon.wind_flag(self, p + Vector3(0, G + h + 0.8 + r * 1.6, 0), 3.0, banner, 2.6)


func _fortress() -> void:
	var b := GM.begin()
	var c00 := Vector3(FX0, 0, FZ0)
	var c10 := Vector3(FX1, 0, FZ0)
	var c11 := Vector3(FX1, 0, FZ1)
	var c01 := Vector3(FX0, 0, FZ1)
	_wall(b, c00, c10)
	_wall(b, c10, c11)
	_wall(b, c00, c01)
	_wall(b, c01, Vector3(GATE_X - 4.0, 0, FZ1))
	_wall(b, Vector3(GATE_X + 4.0, 0, FZ1), c11)
	for p in [c00, c10, c11, c01]:
		_tower(b, p, 5.0, 15.0, BM.DEF)
	_tower(b, Vector3(GATE_X - 5.5, 0, FZ1), 3.6, 12.0, BM.DEF2)
	_tower(b, Vector3(GATE_X + 5.5, 0, FZ1), 3.6, 12.0, BM.DEF2)
	_tower(b, Vector3(FX1, 0, (FZ0 + FZ1) * 0.5), 4.0, 13.0, BM.DEF)
	_tower(b, Vector3((FX0 + FX1) * 0.5 - 10.0, 0, FZ0), 4.0, 13.0, BM.DEF2)
	# gate arch + raised portcullis
	GM.add(b, Toon.box_mesh(Vector3(8.0, 3.0, WT + 0.6)), GM.xf(Vector3(GATE_X, G + WH - 1.5, FZ1)), STONE2)
	for i in 6:
		GM.add(b, Toon.box_mesh(Vector3(0.18, 2.6, 0.18)), GM.xf(Vector3(GATE_X - 2.5 + i, G + WH - 3.6, FZ1 + 0.3)), Color("3a3a4a"))
	# the keep: a fat round tower with a big shell banner
	var kh := 24.0
	towers.append(KEEP_C)
	var sb := StaticBody3D.new()
	sb.position = KEEP_C + Vector3(0, G + kh * 0.5, 0)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 8.0
	sh.height = kh
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	GM.add(b, Toon.cyl_mesh(8.0, 8.6, kh, 20), GM.xf(KEEP_C + Vector3(0, G + kh * 0.5, 0)), STONE)
	GM.add(b, Toon.cyl_mesh(9.2, 8.6, 1.4, 20), GM.xf(KEEP_C + Vector3(0, G + kh + 0.5, 0)), STONE2)
	GM.add(b, Toon.cyl_mesh(0.0, 9.0, 11.0, 20), GM.xf(KEEP_C + Vector3(0, G + kh + 6.6, 0)), ROOF)
	GM.add(b, Toon.sphere_mesh(0.8), GM.xf(KEEP_C + Vector3(0, G + kh + 12.3, 0)), BM.ATK2)
	for s in [Vector3(0, 0, 1), Vector3(1, 0, 0)]:
		var bp: Vector3 = KEEP_C + s * 8.45 + Vector3(0, G + kh - 8.0, 0)
		var yaw := rad_to_deg(atan2(s.x, s.z))
		GM.add(b, Toon.box_mesh(Vector3(5.0, 11.0, 0.2)), GM.xf(bp, Vector3(0, yaw, 0)), BM.DEF)
		GM.add(b, Toon.sphere_mesh(1.0), GM.xf(bp + s * 0.15 + Vector3(0, 1.5, 0), Vector3(0, yaw, 0), Vector3(1.6, 1.4, 0.3)), BM.DEF2)
		GM.add(b, Toon.sphere_mesh(1.0), GM.xf(bp + s * 0.3 + Vector3(0, 1.5, 0), Vector3(0, yaw, 0), Vector3(0.9, 0.8, 0.2)), BM.DEF.darkened(0.25))
		for i in 4:
			GM.add(b, Toon.box_mesh(Vector3(1.0, 0.8, 0.2)), GM.xf(bp + Vector3(0, -5.7, 0) + (s.cross(Vector3.UP)) * (-1.9 + i * 1.25), Vector3(0, yaw, 45)), BM.DEF2)
	# ramps onto the south wall walk (inside), so Wren can watch from the top
	Toon.ramp(self, Vector3(GATE_X - 16.0, G, FZ1 - 13.0), Vector3(GATE_X - 16.0, G + WH, FZ1 - 2.0), 3.0, STONE2, 0.6)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	Toon.sign_label(self, "FORT TURTLEBURY", Vector3(GATE_X, G + WH + 2.2, FZ1 + 2.0), 140, Color("fff4d6"))
	# wall cannons along the east wall + atop the gate towers
	var cm: ArrayMesh = BM.cannon()
	for z in [-36.0, -26.0, -6.0, 4.0]:
		GM.place(self, cm, Vector3(FX1 + 0.3, G + WH, z), PI * 0.5)
	# catapults in the courtyard
	var ct: ArrayMesh = BM.catapult()
	for x in [-62.0, -12.0]:
		GM.place(self, ct, Vector3(x, G, 2.0), PI)
	# repair crew scaffolding against the south wall, outside
	var sc := GM.begin()
	for x in [-60.0, -20.0]:
		for sx in [-1.5, 1.5]:
			GM.add(sc, Toon.box_mesh(Vector3(0.25, 7.0, 0.25)), GM.xf(Vector3(x + sx, G + 3.5, FZ1 + 3.0)), BM.WOOD)
		for k in 3:
			GM.add(sc, Toon.box_mesh(Vector3(3.6, 0.2, 1.4)), GM.xf(Vector3(x, G + 1.8 + k * 2.3, FZ1 + 2.4)), BM.WOOD.lightened(0.1))
		# glitter splats waiting to be scrubbed + fresh patches
		GM.add(sc, Toon.box_mesh(Vector3(2.0, 1.6, 0.1)), GM.xf(Vector3(x - 1.0, G + 5.0, FZ1 + 1.56), Vector3(0, 0, 12)), Color("ff8ad8"))
		GM.add(sc, Toon.box_mesh(Vector3(1.6, 1.3, 0.1)), GM.xf(Vector3(x + 1.2, G + 2.6, FZ1 + 1.56), Vector3(0, 0, -8)), Color("efe6d2"))
	GM.place(self, GM.commit(sc), Vector3.ZERO)


func _town() -> void:
	var n := Node3D.new()
	n.name = "Town"
	add_child(n)
	var walls := [Color("fff4d6"), Color("ffd9b8"), Color("e8f0e0"), Color("f7e1ea")]
	var roofs := [Color("2fa3a0"), Color("e0703a"), Color("3f7fc0"), Color("2fa3a0"), Color("c04a5a")]
	var spots := [Vector3(-72, 0, -36), Vector3(-62, 0, -37), Vector3(-72, 0, -24), Vector3(-72, 0, -10), Vector3(-64, 0, -12),
		Vector3(-18, 0, -37), Vector3(-6, 0, -36), Vector3(2, 0, -24), Vector3(2, 0, -12), Vector3(-8, 0, -10),
		Vector3(-72, 0, 3), Vector3(2, 0, 2)]
	var i := 0
	for p in spots:
		var h := 4.0 + float(i % 3) * 1.4
		Toon.house(n, p + Vector3(0, G, 0), 6.0, 5.5, h, walls[i % walls.size()], roofs[i % roofs.size()], 0.0 if i % 2 == 0 else 180.0)
		i += 1
	# market stalls + a fountain on the square inside the gate
	Toon.cyl(n, 2.2, 2.4, 0.8, STONE2, Vector3(GATE_X, G + 0.4, -2.0))
	Toon.cyl(n, 1.8, 1.8, 0.1, Color("7fd8f0"), Vector3(GATE_X, G + 0.82, -2.0), Vector3.ZERO, false)
	Toon.ball(n, 0.7, BM.DEF2, Vector3(GATE_X, G + 1.6, -2.0), Vector3(1.2, 0.8, 1.0))
	for k in 2:
		var sp := Vector3(GATE_X + (-9.0 if k == 0 else 9.0), G, 5.0)
		for sx in [-1.0, 1.0]:
			Toon.box(n, Vector3(0.2, 2.4, 0.2), BM.DWOOD, sp + Vector3(sx * 1.3, 1.2, 0))
		Toon.box(n, Vector3(3.2, 0.2, 2.0), [BM.DEF, Color("e0703a")][k], sp + Vector3(0, 2.45, 0), Vector3(12, 0, 0))
		Toon.box(n, Vector3(2.8, 0.9, 1.2), BM.WOOD, sp + Vector3(0, 0.45, 0))
	GM.bake(n)


func _harbour() -> void:
	var b := GM.begin()
	var mole_h := 3.2
	var segs := [[Vector3(MOLE_X0, 0, MOLE_N), Vector3(MOLE_X1, 0, MOLE_N)], [Vector3(MOLE_X0, 0, MOLE_S), Vector3(MOLE_X1, 0, MOLE_S)],
		[Vector3(MOLE_X1, 0, MOLE_N), Vector3(MOLE_X1, 0, SEA_GATE_Z - 7.0)], [Vector3(MOLE_X1, 0, SEA_GATE_Z + 7.0), Vector3(MOLE_X1, 0, MOLE_S)]]
	for s in segs:
		var a: Vector3 = s[0]
		var c: Vector3 = s[1]
		var d := c - a
		var ln := d.length()
		var yaw := rad_to_deg(atan2(d.x, d.z))
		var mid := (a + c) * 0.5
		var sz := Vector3(5.0, mole_h + 3.0, ln + 5.0)
		var sb := StaticBody3D.new()
		sb.position = mid + Vector3(0, mole_h * 0.5 - 1.5, 0)
		sb.rotation_degrees.y = yaw
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = sz
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
		GM.add(b, Toon.box_mesh(sz), GM.xf(sb.position, Vector3(0, yaw, 0)), STONE2)
		GM.add(b, Toon.box_mesh(Vector3(5.4, 0.4, ln + 5.4)), GM.xf(mid + Vector3(0, mole_h + 0.2, 0), Vector3(0, yaw, 0)), STONE)
		var n := int(ln / 4.0)
		var side := (d / ln).cross(Vector3.UP)
		for i in n:
			var p := a + d / ln * (2.0 + i * 4.0) + side * 2.3
			GM.add(b, Toon.box_mesh(Vector3(0.6, 1.2, 1.6)), GM.xf(p + Vector3(0, mole_h + 0.9, 0), Vector3(0, yaw, 0)), STONE)
	# quay along the shore
	GM.add(b, Toon.box_mesh(Vector3(6.0, 1.0, MOLE_S - MOLE_N)), GM.xf(Vector3(MOLE_X0 + 1.0, 1.6, (MOLE_N + MOLE_S) * 0.5)), BM.WOOD)
	for p in [Vector3(MOLE_X1, 0, SEA_GATE_Z - 8.5), Vector3(MOLE_X1, 0, SEA_GATE_Z + 8.5), Vector3(MOLE_X1, 0, MOLE_N), Vector3(MOLE_X1, 0, MOLE_S)]:
		_tower(b, p - Vector3(0, G - mole_h, 0), 3.4, 10.0, BM.DEF)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	# the chain boom between the sea-gate towers (visual only: Crankshaw can pass)
	chain = Node3D.new()
	chain.name = "ChainBoom"
	add_child(chain)
	var cb := GM.begin()
	var z0 := SEA_GATE_Z - 7.0
	for i in 15:
		var u := i / 14.0
		var p := Vector3(MOLE_X1, 2.2 - sin(u * PI) * 2.0, z0 + u * 14.0)
		GM.add(cb, Toon.torus_mesh(0.18, 0.42), GM.xf(p, Vector3(0 if i % 2 == 0 else 90, 0, 90)), Color("4a4a5a"))
	GM.place(chain, GM.commit(cb), Vector3.ZERO)
	# Shellguard cogs moored in the basin
	var cog: ArrayMesh = BM.galleon(Color("2a6f7a"), BM.DEF2, BM.DEF, true)
	for p in [Vector3(54, 0, -33), Vector3(52, 0, 4)]:
		var s := GM.place(self, cog, p, PI * 0.5)
		s.position.y = -0.4
	# fire-raft decoys (launched through the sea gate)
	var rm: ArrayMesh = BM.fire_raft()
	for i in 2:
		var r := Node3D.new()
		add_child(r)
		GM.place(r, rm, Vector3.ZERO)
		r.position = Vector3(MOLE_X1 - 6.0, 0.0, SEA_GATE_Z + (i * 2 - 1) * 2.5)
		rafts.append([r, -6.0 * i])


func _beachhead() -> void:
	var fm: ArrayMesh = BM.trebuchet_frame()
	var am: ArrayMesh = BM.trebuchet_arm()
	for p in TREB_POS:
		var n := Node3D.new()
		n.position = p + Vector3(0, G, 0)
		add_child(n)
		GM.place(n, fm, Vector3.ZERO)
		var piv := Node3D.new()
		piv.position = Vector3(0, 6.3, 0)
		n.add_child(piv)
		GM.place(piv, am, Vector3.ZERO)
		piv.rotation.x = -0.9
		trebs.append([piv, 9.0])
	var tm: ArrayMesh = BM.siege_tower()
	for x in TOWER_X:
		var n := Node3D.new()
		n.position = Vector3(x, G, 30.0)
		n.rotation.y = PI
		add_child(n)
		GM.place(n, tm, Vector3.ZERO)
		siege.append(n)
	# camp: striped tents, a campfire glow, banners, beached landing barges
	var b := GM.begin()
	var tents := [Vector3(-88, 0, 66), Vector3(-76, 0, 74), Vector3(-22, 0, 74), Vector3(-6, 0, 68), Vector3(-56, 0, 76)]
	var i := 0
	for p in tents:
		var c := BM.ATK if i % 2 == 0 else BM.ATK2
		GM.add(b, Toon.cyl_mesh(0.0, 3.4, 4.2, 10), GM.xf(p + Vector3(0, G + 2.1, 0)), c)
		GM.add(b, Toon.cyl_mesh(0.0, 3.5, 1.2, 10), GM.xf(p + Vector3(0, G + 0.6, 0)), Color("fff4d6"))
		GM.add(b, Toon.box_mesh(Vector3(1.2, 1.6, 0.1)), GM.xf(p + Vector3(0, G + 0.8, 3.1)), Color("3b3348"))
		i += 1
	for p in [Vector3(-66, 0, 92), Vector3(-30, 0, 94)]:
		GM.add(b, Toon.sphere_mesh(1.0), GM.xf(p + Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(3.0, 1.4, 6.5)), BM.ATK.darkened(0.15))
		GM.add(b, Toon.box_mesh(Vector3(5.2, 0.3, 11.0)), GM.xf(p + Vector3(0, 1.2, 0)), BM.WOOD)
	# tea cart (neutral ground: the tea lady serves both sides)
	GM.add(b, Toon.box_mesh(Vector3(2.4, 1.0, 1.4)), GM.xf(Vector3(-35, G + 0.8, 40)), Color("ff9bb0"))
	GM.add(b, Toon.cyl_mesh(0.45, 0.55, 0.8, 10), GM.xf(Vector3(-35.5, G + 1.7, 40)), Color("fbfbf8"))
	GM.add(b, Toon.box_mesh(Vector3(2.8, 0.15, 1.8)), GM.xf(Vector3(-35, G + 2.9, 40)), Color("fff4d6"))
	GM.place(self, GM.commit(b), Vector3.ZERO)
	for p in [Vector3(-82, 0, 60), Vector3(-48, 0, 70), Vector3(-14, 0, 62)]:
		Toon.wind_flag(self, p + Vector3(0, G, 0), 5.0, BM.ATK, 3.0)
	Toon.sign_label(self, "THE HONKING ARMADA\n(camp)", Vector3(-40, G + 5.5, 80), 90, Color("ffc93c"))
	Toon.sign_label(self, "TEA (both sides)", Vector3(-35, G + 3.6, 40), 50, Color("fff4d6"))


func _fleet() -> void:
	var gm: ArrayMesh = BM.galleon(BM.ATK.darkened(0.15), Color("fff4d6"), BM.ATK2)
	var gm2: ArrayMesh = BM.galleon(Color("5a3a7a"), BM.ATK, BM.ATK2)
	var i := 0
	for p in SHIP_POS:
		var n := Node3D.new()
		n.position = p
		n.rotation.y = 0.0 if i % 2 == 0 else PI
		add_child(n)
		GM.place(n, gm if i < 3 else gm2, Vector3.ZERO)
		Toon.wind_flag(n, Vector3(0, 21.0, 0), 2.0, BM.ATK2, 3.4)
		# hull collider (top ~ deck height: Crankshaw bumps it, Wren can hop aboard)
		var sb := StaticBody3D.new()
		sb.position = Vector3(0, -0.2, 0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(7.0, 5.6, 19.0)
		cs.shape = sh
		sb.add_child(cs)
		n.add_child(sb)
		n.set_meta("phase", i * 1.7)
		ships.append(n)
		i += 1


func _wreck() -> void:
	var n := Node3D.new()
	n.name = "Wreck"
	n.position = WRECK_C
	add_child(n)
	Toon.land(n, 16.0, 12.0, -4.0, 0.9, SAND)
	var w := GM.place(n, BM.wreck(), Vector3(-2.5, 0.2, 1.0), 0.5)
	w.rotation.z = 0.2
	var sb := StaticBody3D.new()
	sb.position = Vector3(-2.5, 1.2, 1.0)
	sb.rotation.y = 0.5
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(5.0, 2.4, 12.0)
	cs.shape = sh
	sb.add_child(cs)
	n.add_child(sb)
	Toon.chimney_smoke(n, Vector3(-2.0, 3.0, -3.0))
	Toon.rock(n, Vector3(6.0, 0.6, -5.0), 1.6, Color("9a93a0"))
	PropsScript.chest(n, Vector3(5.0, 0.9, 3.0), "battle_wreck", {"glass": 100}, -0.6)
	PropsScript.signpost(n, Vector3(7.0, 0.9, 6.5), "Soggy Sign", ["PROPERTY OF THE HONKING ARMADA.", "This ship is NOT sunk. It is 'resting'. - Admiral Gooseberry"], 200)


# ================================================================== soldiers

func _armies() -> void:
	# goose blocks on the beachhead (two marching blocks + trebuchet crews)
	for blk in 2:
		var cx := -58.0 + blk * 34.0
		for r in 4:
			for c in 6:
				atk_base.append([Vector3(cx + (c - 2.5) * 1.8, G, 44.0 + r * 1.9), randf() * TAU, PI, blk])
	for p in TREB_POS:
		for k in 3:
			atk_base.append([(p as Vector3) + Vector3(-2.5 + k * 2.5, G, 4.5), randf() * TAU, PI, 2])
	# goose crews on deck
	for si in ships.size():
		var s: Node3D = ships[si]
		for k in 4:
			atk_base.append([s.position + Vector3((k % 2 - 0.5) * 2.4, 2.6, (k - 1.5) * 3.0), randf() * TAU, -PI * 0.5, 3, si])
	# Shellguard: archers on the south wall, east-wall gunners, knights, repairers
	for k in 12:
		def_base.append([Vector3(FX0 + 6.0 + k * 3.2 + (8.0 if k > 7 else 0.0), G + WH, FZ1 - 0.2), randf() * TAU, 0.0, 0])
	for z in [-36.0, -26.0, -6.0, 4.0]:
		def_base.append([Vector3(FX1 - 1.0, G + WH, z + 1.4), randf() * TAU, PI * 0.5, 1])
	for r in 2:
		for c in 4:
			def_base.append([Vector3(GATE_X + (c - 1.5) * 1.7, G, FZ1 - 4.0 + r * 1.8), randf() * TAU, 0.0, 2])   # knights (sally)
	for x in [-60.0, -20.0]:
		for k in 2:
			def_base.append([Vector3(x - 0.8 + k * 1.6, G + 1.9 + k * 2.3, FZ1 + 2.2), randf() * TAU, PI, 3])   # repair crew
	for p in [Vector3(-20, 0, -2), Vector3(-50, 0, -2), Vector3(-50, 0, -28), Vector3(-20, 0, -30)]:
		def_base.append([p + Vector3(0, G, 0), randf() * TAU, randf() * TAU, 4])   # townsfolk
	atk_mm = _soldier_mm(BM.soldier(true), atk_base.size())
	def_mm = _soldier_mm(BM.soldier(false), def_base.size())
	_place_soldiers(0.0)


func _soldier_mm(mesh: ArrayMesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = GM.vmat(true)
	mi.custom_aabb = AABB(Vector3(-200, -10, -200), Vector3(400, 60, 400))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _place_soldiers(dt: float) -> void:
	_sally = fmod(_sally + dt, 30.0)
	# knights charge out (0..8 s), bonk, trot back (8..16), rest
	var sally_z := 0.0
	if _sally < 6.0:
		sally_z = _sally / 6.0 * 14.0
	elif _sally < 8.0:
		sally_z = 14.0 + sin((_sally - 6.0) * 6.0) * 0.6
	elif _sally < 16.0:
		sally_z = 14.0 * (1.0 - (_sally - 8.0) / 8.0)
	var march := sin(t * 0.25) * 4.0
	for i in atk_base.size():
		var e: Array = atk_base[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var grp: int = e[3]
		var yaw: float = e[2]
		var hop := absf(sin(t * 5.0 + ph)) * 0.28
		if grp < 2:
			p.z += march * (1.0 if grp == 0 else -1.0)
			hop = absf(sin(t * 6.0 + (ph if grp == 1 else 0.0))) * 0.3
		elif grp == 3:
			var s: Node3D = ships[int(e[4])]
			p.y += s.position.y
		var bs := Basis(Vector3.UP, yaw + sin(t * 2.0 + ph) * 0.25).scaled(Vector3(1.0 + hop * 0.2, 1.0 - hop * 0.15, 1.0 + hop * 0.2))
		atk_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, hop, 0)))
	for i in def_base.size():
		var e: Array = def_base[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var grp: int = e[3]
		var yaw: float = e[2]
		var hop := absf(sin(t * 4.0 + ph)) * 0.22
		if grp == 2:
			p.z += sally_z
			yaw = PI if _sally >= 8.0 and _sally < 16.0 else 0.0
			hop = absf(sin(t * 9.0 + ph)) * 0.4 if sally_z > 0.1 else hop
		elif grp == 3:
			hop = absf(sin(t * 8.0 + ph)) * 0.12   # hammering
		elif grp == 4:
			p += Vector3(sin(t * 0.3 + ph) * 4.0, 0, cos(t * 0.23 + ph) * 3.0)
			yaw = t * 0.3 + ph + PI * 0.5
		var bs := Basis(Vector3.UP, yaw + sin(t * 1.7 + ph) * 0.2).scaled(Vector3(1.0 + hop * 0.2, 1.0 - hop * 0.15, 1.0 + hop * 0.2))
		def_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, hop, 0)))


# ================================================================== flares

static var _flare_shader: Shader
static var _puff_shader: Shader


func _fx_pools() -> void:
	if _flare_shader == null:
		_flare_shader = Shader.new()
		_flare_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying vec4 col;
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	col = COLOR;
}
void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = dot(d, d);
	float halo = exp(-r * 4.5);
	float core = exp(-r * 40.0);
	ALBEDO = col.rgb * halo + vec3(core) * 2.5;
	ALPHA = clamp((halo + core) * col.a, 0.0, 1.0);
}
"""
		_puff_shader = Shader.new()
		_puff_shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
varying vec4 col;
void vertex() { col = COLOR; }
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = col.rgb * (0.82 + 0.18 * f);
	ALPHA = col.a * smoothstep(0.0, 0.6, f);
}
"""
	var fm := ShaderMaterial.new()
	fm.shader = _flare_shader
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	flare_mm = MultiMesh.new()
	flare_mm.transform_format = MultiMesh.TRANSFORM_3D
	flare_mm.use_colors = true
	flare_mm.mesh = q
	flare_mm.instance_count = NP * (TR + 1) + NFL + rafts.size() * 3
	var mi := MultiMeshInstance3D.new()
	mi.name = "Flares"
	mi.multimesh = flare_mm
	mi.material_override = fm
	mi.custom_aabb = AABB(Vector3(-220, -20, -220), Vector3(440, 160, 440))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var pm := ShaderMaterial.new()
	pm.shader = _puff_shader
	puff_mm = MultiMesh.new()
	puff_mm.transform_format = MultiMesh.TRANSFORM_3D
	puff_mm.use_colors = true
	puff_mm.mesh = Toon.sphere_mesh(0.5, -1.0, 10, 5)
	puff_mm.instance_count = NPF
	var pmi := MultiMeshInstance3D.new()
	pmi.name = "Puffs"
	pmi.multimesh = puff_mm
	pmi.material_override = pm
	pmi.custom_aabb = AABB(Vector3(-220, -20, -220), Vector3(440, 160, 440))
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pmi)
	for i in NP:
		proj.append({"on": false, "p0": Vector3.ZERO, "p1": Vector3.ZERO, "h": 10.0, "t": 0.0, "dur": 1.0, "col": Color.WHITE, "size": 1.0, "trail": [], "tt": 0.0, "water": false, "lane": false})
	for i in NFL:
		flashes.append({"t": 9.0, "life": 0.4, "pos": Vector3.ZERO, "col": Color.WHITE, "size": 1.0})
	for i in NPF:
		puffs.append({"t": 9.0, "life": 1.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "size": 1.0, "col": Color.WHITE})
	var zero := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	for i in flare_mm.instance_count:
		flare_mm.set_instance_transform(i, zero)
		flare_mm.set_instance_color(i, Color(0, 0, 0, 0))
	for i in NPF:
		puff_mm.set_instance_transform(i, zero)
		puff_mm.set_instance_color(i, Color(0, 0, 0, 0))


## Shooters. kind: ship | wall | treb | archer | catapult
func _batteries() -> void:
	for s in ships:
		batteries.append({"kind": "ship", "node": s, "cd": randf() * 3.0, "period": 2.6})
	for z in [-36.0, -26.0, -6.0, 4.0]:
		batteries.append({"kind": "wall", "from": Vector3(FX1 + 1.8, G + WH + 1.2, z + 0.4), "cd": randf() * 3.0, "period": 3.4})
	for z in [SEA_GATE_Z - 8.5, SEA_GATE_Z + 8.5, MOLE_N, MOLE_S]:
		batteries.append({"kind": "wall", "from": Vector3(MOLE_X1 + 2.0, 3.2 + 10.0, z), "cd": randf() * 3.0, "period": 4.0})
	for i in trebs.size():
		batteries.append({"kind": "treb", "i": i, "cd": 2.0 + i * 2.3, "period": 7.0})
	batteries.append({"kind": "archer", "cd": 0.5, "period": 0.8})
	for x in [-62.0, -12.0]:
		batteries.append({"kind": "catapult", "from": Vector3(x, G + 2.6, 0.0), "cd": randf() * 4.0, "period": 5.0})


func _lane_point(z_lo: float = -110.0, z_hi: float = 130.0) -> Vector3:
	var p := Vector3(randf_range(LANE_X0 + 2.0, LANE_X1 - 2.0), 0.0, randf_range(z_lo, z_hi))
	# never right on top of Crankshaw: a near-miss at worst
	var bt = Game.boat
	if bt != null and is_instance_valid(bt):
		var bl: Vector3 = bt.global_position - global_position
		var dd := Vector2(p.x - bl.x, p.z - bl.z)
		if dd.length() < 9.0:
			var dir := dd.normalized() if dd.length() > 0.1 else Vector2(1, 0)
			p.x = bl.x + dir.x * 9.0
			p.z = bl.z + dir.y * 9.0
	return p


func _fire_battery(b: Dictionary) -> void:
	match str(b["kind"]):
		"ship":
			var s: Node3D = b["node"]
			var from := s.position + Vector3(-4.2, 2.0 + s.position.y, randf_range(-6.0, 6.0))
			var r := randf()
			var to: Vector3
			var lane := false
			if r < 0.55:
				to = Vector3(FX1 + randf_range(-30.0, 0.5), G + randf_range(2.0, WH), randf_range(FZ0, FZ1))
			elif r < 0.75:
				to = towers[randi() % towers.size()] + Vector3(randf_range(-2, 2), G + randf_range(6.0, 12.0), randf_range(-2, 2))
			elif r < 0.9:
				to = _lane_point(s.position.z - 30.0, s.position.z + 30.0)
				lane = true
			else:
				to = Vector3(randf_range(MOLE_X0 + 6.0, MOLE_X1 - 6.0), 0.0, randf_range(MOLE_N + 5.0, MOLE_S - 5.0))
			_muzzle(from, Color(2.6, 1.6, 0.8))
			_far_boom(from)
			_launch(from, to, ATK_COLS.pick_random(), 1.1, randf_range(16.0, 26.0), lane)
		"wall":
			var from: Vector3 = b["from"]
			var s: Node3D = ships[randi() % ships.size()]
			var to: Vector3
			var lane := false
			var r := randf()
			if r < 0.35:
				to = s.position + Vector3(randf_range(-2.0, 2.0), randf_range(4.0, 12.0), randf_range(-6.0, 6.0))
			elif r < 0.8:
				var a := randf() * TAU
				to = s.position + Vector3(cos(a) * randf_range(7.0, 14.0), 0.0, sin(a) * randf_range(10.0, 16.0))
			else:
				to = _lane_point()
				lane = true
			_muzzle(from, Color(1.2, 2.4, 2.6))
			_far_boom(from)
			_launch(from, to, DEF_COLS.pick_random(), 1.0, randf_range(14.0, 22.0), lane)
		"treb":
			var i: int = b["i"]
			trebs[i][1] = 0.0
			var tp: Vector3 = TREB_POS[i]
			var from := tp + Vector3(0, G + 12.0, -6.0)
			var to := Vector3(randf_range(FX0 + 6.0, FX1 - 6.0), G + randf_range(0.0, WH), randf_range(FZ0 + 4.0, FZ1 - 2.0))
			if randf() < 0.3:
				to = Vector3(randf_range(FX0 + 4.0, FX1 - 4.0), G + WH * 0.7, FZ1 + 1.6)   # splat the south wall
			_launch(from, to, [Color(3.4, 1.0, 2.8), Color(3.2, 2.4, 0.8)].pick_random(), 2.0, randf_range(34.0, 44.0), false)
			if Sfx.has_method("play_far"):
				Sfx.play_far("flare_whistle", to_global(to.lerp(from, 0.3) + Vector3(0, 12, 0)), -6.0, 170.0)
		"archer":
			var e: Array = def_base[randi() % 12]
			var from: Vector3 = (e[0] as Vector3) + Vector3(0, 1.6, 1.0)
			var to: Vector3
			if randf() < 0.5:
				var st: Node3D = siege[randi() % siege.size()]
				to = st.position + Vector3(randf_range(-2.0, 2.0), randf_range(3.0, 10.0), randf_range(-1.0, 1.5))
			else:
				to = Vector3(randf_range(-66.0, -10.0), G, randf_range(42.0, 52.0))
			_launch(from, to, Color(3.0, 2.8, 1.8), 0.45, randf_range(4.0, 7.0), false, 1.6)
		"catapult":
			var from: Vector3 = b["from"]
			var to := Vector3(randf_range(-85.0, 0.0), G, randf_range(32.0, 66.0))
			_muzzle(from, Color(1.0, 2.4, 2.8))
			_far_boom(from)
			_launch(from, to, DEF_COLS.pick_random(), 1.4, randf_range(26.0, 34.0), false)


## Cannon fire carries across the bay (one boom per 0.45 s at most).
func _far_boom(from: Vector3) -> void:
	if _far_cd > 0.0 or not Sfx.has_method("play_far"):
		return
	_far_cd = 0.45
	Sfx.play_far("cannon_far", to_global(from), -3.0, 320.0, 0.12)


## Now and then a block of geese honk-chants or the Shellguard cheer on the walls.
func _battle_cries(delta: float) -> void:
	_cry_cd -= delta
	if _cry_cd > 0.0 or not Sfx.has_method("play_far"):
		return
	_cry_cd = randf_range(4.0, 8.0)
	_cry_n += 1
	if _cry_n % 2 == 0:
		Sfx.play_far("goose_chant", to_global(Vector3(-41.0, G + 1.0, 48.0)), -4.0, 190.0, 0.06)
	else:
		Sfx.play_far("turtle_cry", to_global(Vector3(-35.0, G + WH, FZ1)), -4.0, 190.0, 0.06)


## At sea near the fight, the stirring siege march plays (register_theme only
## covers land, so force it like the BeeGee disco does).
func _siege_music() -> void:
	var p = Game.player
	var near := false
	if p != null and is_instance_valid(p) and p.is_inside_tree() and bool(p.get("in_boat")) and not Game.flag("boss_active"):
		var c := to_global(SIEGE_C)
		near = Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length() < SIEGE_R
	if near and Music.is_ready("siege"):
		if Music.force_track == "" or Music.force_track == "siege":
			Music.force_track = "siege"
			siege_forcing = true
	elif siege_forcing:
		if Music.force_track == "siege":
			Music.force_track = ""
		siege_forcing = false


func _exit_tree() -> void:
	if siege_forcing and Music.force_track == "siege":
		Music.force_track = ""
	siege_forcing = false


func _launch(from: Vector3, to: Vector3, c: Color, size: float, h: float, lane: bool, speed: float = 1.0) -> void:
	for pr in proj:
		if pr["on"]:
			continue
		pr["on"] = true
		pr["p0"] = from
		pr["p1"] = to
		pr["h"] = h
		pr["t"] = 0.0
		pr["dur"] = clampf(from.distance_to(to) / 34.0, 1.2, 3.6) / speed
		pr["col"] = c
		pr["size"] = size
		var tr0: Array = []
		for k in TR:
			tr0.append(from)
		pr["trail"] = tr0
		pr["tt"] = 0.0
		pr["water"] = to.y < 0.5 and not _on_land(to)
		pr["lane"] = lane
		shots_fired += 1
		return


func _on_land(p: Vector3) -> bool:
	return Vector2(p.x - ISLE_C.x, p.z - ISLE_C.z).length() < ISLE_R


func _flash(p: Vector3, c: Color, size: float, life: float = 0.45) -> void:
	for f in flashes:
		if float(f["t"]) >= float(f["life"]):
			f["t"] = 0.0
			f["life"] = life
			f["pos"] = p
			f["col"] = c
			f["size"] = size
			return


func _puff(p: Vector3, vel: Vector3, c: Color, size: float, life: float) -> void:
	for f in puffs:
		if float(f["t"]) >= float(f["life"]):
			f["t"] = 0.0
			f["life"] = life
			f["pos"] = p
			f["vel"] = vel
			f["col"] = c
			f["size"] = size
			return


func _muzzle(p: Vector3, c: Color) -> void:
	_flash(p, c, 3.0, 0.25)
	_puff(p, Vector3(randf_range(-0.6, 0.6), 1.2, randf_range(-0.6, 0.6)), Color(0.92, 0.9, 0.95, 0.75), 1.8, 1.4)


func _impact(pr: Dictionary) -> void:
	impacts += 1
	var p: Vector3 = pr["p1"]
	var c: Color = pr["col"]
	var sz: float = pr["size"]
	_flash(p + Vector3(0, 0.6, 0), c, 5.0 * sz, 0.5)
	var gp := to_global(p)
	var near_p := false
	var pl = Game.player
	if pl != null and is_instance_valid(pl):
		near_p = pl.global_position.distance_to(gp) < 90.0
	if pr["water"]:
		for k in 4:
			_puff(p + Vector3(randf_range(-0.8, 0.8), 0.2, randf_range(-0.8, 0.8)), Vector3(randf_range(-1.0, 1.0), randf_range(5.0, 9.0) * sz, randf_range(-1.0, 1.0)), Color(0.95, 0.98, 1.0, 0.9), 1.1 * sz, 0.9)
		if near_p:
			Fx.splash(gp, true)
			if _boom_cd <= 0.0:
				Sfx.play_at("splash", gp, 0.15, -4.0)
				_boom_cd = 0.12
		if pr["lane"]:
			lane_splashes += 1
		_rock_boat(gp, sz)
	else:
		var tint := Color(c.r * 0.3 + 0.7, c.g * 0.3 + 0.7, c.b * 0.3 + 0.7, 0.85)
		tint.r = minf(tint.r, 1.0)
		tint.g = minf(tint.g, 1.0)
		tint.b = minf(tint.b, 1.0)
		for k in 3:
			_puff(p + Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 2.5), randf_range(-1.5, 1.5)), tint, 1.6 * sz, 1.2)
		if near_p and _boom_cd <= 0.0:
			Sfx.play_at("explosion", gp, 0.2, -14.0)
			_boom_cd = 0.2


## Splashes near Crankshaw rock the boat (cosmetic, never damage).
func _rock_boat(gp: Vector3, sz: float) -> void:
	var bt = Game.boat
	var pl = Game.player
	if bt == null or pl == null or not is_instance_valid(bt) or not pl.in_boat:
		return
	var d: float = Vector2(bt.global_position.x - gp.x, bt.global_position.z - gp.z).length()
	if d > 18.0:
		return
	var k := (1.0 - d / 18.0) * sz
	bt.rotation.z += 0.16 * k * (1.0 if randf() < 0.5 else -1.0)
	bt.rotation.x += 0.05 * k
	Game.rumble(0.3 * k, 0.5 * k, 0.2)
	if _rock_cd <= 0.0 and Game.lock_count == 0 and Game.hud:
		_rock_cd = 40.0
		Game.hud.toast("Crankshaw: " + ["WHOA! That one splashed my DIGNITY.", "They're not even aiming at us, Wren. Somehow that's WORSE.", "Glitter! In my BILGE! I'll be sparkling for a WEEK."].pick_random(), 4.0)


func _process(delta: float) -> void:
	_siege_music()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := Vector2(cam.global_position.x - global_position.x, cam.global_position.z - global_position.z).length()
	active = d < ACTIVE_DIST
	if not active:
		return
	tick(minf(delta, 0.1))


## One simulation step (public so tests can drive it).
func tick(delta: float) -> void:
	t += delta
	_boom_cd -= delta
	_far_cd -= delta
	_battle_cries(delta)
	_rock_cd -= delta
	_night_cd -= delta
	if _night_cd <= 0.0:
		_night_cd = 1.0
		if Game.main and "sky_mat" in Game.main and Game.main.sky_mat:
			night = clampf(float(Game.main.sky_mat.get_shader_parameter("night")), 0.0, 1.0)
	for b in batteries:
		b["cd"] = float(b["cd"]) - delta
		if float(b["cd"]) <= 0.0:
			b["cd"] = float(b["period"]) * randf_range(0.6, 1.4)
			_fire_battery(b)
	_animate(delta)
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(global_position + Vector3(-30, 0, 20)) < 260.0:
		_place_soldiers(delta)
	_draw_fx(delta)


func _animate(delta: float) -> void:
	for s in ships:
		var ph: float = s.get_meta("phase")
		s.position.y = sin(t * 0.9 + ph) * 0.35 - 0.2
		s.rotation.z = sin(t * 0.7 + ph) * 0.04
		s.rotation.x = sin(t * 0.55 + ph * 1.3) * 0.02
	for e in trebs:
		var piv: Node3D = e[0]
		var st: float = e[1] + delta
		e[1] = st
		if st < 0.35:
			piv.rotation.x = lerpf(-0.9, 1.25, st / 0.35)
		elif st < 4.0:
			piv.rotation.x = lerpf(1.25, -0.9, clampf((st - 0.8) / 3.2, 0.0, 1.0))
		else:
			piv.rotation.x = -0.9 + sin(t * 2.0) * 0.02
	for i in siege.size():
		var n: Node3D = siege[i]
		n.position.z = 27.0 + sin(t * 0.12 + i * 2.0) * 4.0
		n.rotation.z = sin(t * 3.0 + i) * 0.015
	# chain boom: lowered while a fire raft heads out, raised otherwise
	var any_out := false
	for r in rafts:
		var rn: Node3D = r[0]
		var rt: float = float(r[1]) + delta
		if rt > 22.0:
			rt = -4.0
		r[1] = rt
		if rt < 0.0:
			rn.position = Vector3(MOLE_X1 - 8.0, 0.0, rn.position.z)
			rn.visible = true
		else:
			any_out = any_out or rt < 3.0
			rn.position.x = MOLE_X1 - 8.0 + rt * 1.9
			rn.position.y = sin(t * 2.0 + rt) * 0.15
			rn.rotation.y = PI * 0.5 + sin(t * 0.8) * 0.1
			rn.visible = rt < 18.0
			if rt >= 18.0 and rt - delta < 18.0:
				_flash(rn.position + Vector3(0, 1.0, 0), Color(3.0, 1.8, 0.6), 8.0, 0.6)
				for k in 5:
					_puff(rn.position + Vector3(0, 1.0, 0), Vector3(randf_range(-2, 2), randf_range(2, 4), randf_range(-2, 2)), Color(1.0, 0.9, 0.75, 0.85), 2.2, 1.6)
	chain.position.y = lerpf(chain.position.y, -2.6 if any_out else 0.0, 1.0 - exp(-2.0 * delta))


func _draw_fx(delta: float) -> void:
	var boost := 1.0 + night * 0.6
	var zero := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	var idx := 0
	for pr in proj:
		if pr["on"]:
			var tt: float = float(pr["t"]) + delta
			pr["t"] = tt
			var u := tt / float(pr["dur"])
			if u >= 1.0:
				pr["on"] = false
				_impact(pr)
			else:
				var p0: Vector3 = pr["p0"]
				var p1: Vector3 = pr["p1"]
				var pos := p0.lerp(p1, u) + Vector3(0, 4.0 * float(pr["h"]) * u * (1.0 - u), 0)
				var tr: Array = pr["trail"]
				pr["tt"] = float(pr["tt"]) + delta
				if float(pr["tt"]) > 0.028:
					pr["tt"] = 0.0
					tr.pop_back()
					tr.push_front(pos)
				pr["shown"] = true
				var c: Color = pr["col"]
				# daytime: a soft candy-coloured smoke trail so the arcs read against the sky
				pr["st"] = float(pr.get("st", 0.0)) + delta
				if night < 0.55 and float(pr["st"]) > 0.09 and float(pr["size"]) > 0.6:
					pr["st"] = 0.0
					var mx := maxf(c.r, maxf(c.g, c.b))
					_puff(pos, Vector3(0, 0.4, 0), Color(0.55 + 0.45 * c.r / mx, 0.55 + 0.45 * c.g / mx, 0.55 + 0.45 * c.b / mx, 0.55 * (1.0 - night)), 0.9 * float(pr["size"]), 1.1)
				var s: float = float(pr["size"]) * boost
				flare_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * s * (3.6 + sin(t * 30.0 + idx) * 0.4)), pos))
				flare_mm.set_instance_color(idx, Color(c.r, c.g, c.b, 1.0))
				for k in TR:
					var f: float = 1.0 - float(k + 1) / float(TR + 1)
					flare_mm.set_instance_transform(idx + 1 + k, Transform3D(Basis.from_scale(Vector3.ONE * s * (0.9 + 2.2 * f)), tr[k]))
					flare_mm.set_instance_color(idx + 1 + k, Color(c.r, c.g, c.b, 0.75 * f))
				idx += TR + 1
				continue
		if pr.get("shown", true):
			pr["shown"] = false
			for k in TR + 1:
				flare_mm.set_instance_transform(idx + k, zero)
		idx += TR + 1
	for f in flashes:
		var ft: float = float(f["t"])
		var life: float = float(f["life"])
		if ft < life:
			ft += delta
			f["t"] = ft
			var k := clampf(ft / life, 0.0, 1.0)
			var c: Color = f["col"]
			flare_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * float(f["size"]) * boost * (0.5 + k * 1.2)), f["pos"]))
			flare_mm.set_instance_color(idx, Color(c.r, c.g, c.b, (1.0 - k) * (1.0 - k)))
			f["shown"] = true
		elif f.get("shown", true):
			f["shown"] = false
			flare_mm.set_instance_transform(idx, zero)
		idx += 1
	# fire-raft flames
	for r in rafts:
		var rn: Node3D = r[0]
		for k in 3:
			if rn.visible and float(r[1]) >= 0.0:
				var fp := rn.position + Vector3((k - 1) * 0.5, 1.6 + k * 0.4 + sin(t * 9.0 + k) * 0.2, -0.4)
				flare_mm.set_instance_transform(idx, Transform3D(Basis.from_scale(Vector3.ONE * (2.4 - k * 0.5) * boost), fp))
				flare_mm.set_instance_color(idx, Color(3.0, 1.4 + k * 0.4, 0.4, 0.9))
			else:
				flare_mm.set_instance_transform(idx, zero)
			idx += 1
	var j := 0
	for f in puffs:
		var ft: float = float(f["t"])
		var life: float = float(f["life"])
		if ft < life:
			ft += delta
			f["t"] = ft
			var k := clampf(ft / life, 0.0, 1.0)
			var v: Vector3 = f["vel"]
			v.y -= 3.0 * delta if v.y > 3.0 else 0.0
			v *= 1.0 - minf(1.0, 1.5 * delta)
			f["vel"] = v
			f["pos"] = (f["pos"] as Vector3) + v * delta
			var c: Color = f["col"]
			puff_mm.set_instance_transform(j, Transform3D(Basis.from_scale(Vector3.ONE * float(f["size"]) * (0.6 + k * 1.1)), f["pos"]))
			puff_mm.set_instance_color(j, Color(c.r, c.g, c.b, c.a * (1.0 - k)))
			f["shown"] = true
		elif f.get("shown", true):
			f["shown"] = false
			puff_mm.set_instance_transform(j, zero)
		j += 1


func active_flares() -> int:
	var n := 0
	for pr in proj:
		if pr["on"]:
			n += 1
	return n


## Tests: true when a boat-height ray line down the lane hits no land.
func lane_clear() -> bool:
	var space := get_world_3d().direct_space_state
	var x := (LANE_X0 + LANE_X1) * 0.5
	for k in 49:
		var z := -150.0 + k * 6.0
		if Vector2(x - WRECK_C.x, z - WRECK_C.z).length() < 22.0:
			continue
		for dx in [-6.0, 0.0, 6.0]:
			var p := to_global(Vector3(x + dx, 0, z))
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80.0, p.z), Vector3(p.x, -8.0, p.z), 1)
			var hit := space.intersect_ray(q)
			if hit and hit.position.y > -0.7:
				return false
	return true


# ================================================================== folk

func _folk() -> void:
	var specs := [
		["Castellan Shelby", {"species": "turtle", "shirt": BM.DEF, "pants": BM.DEF2, "hat": "captain", "hat_color": BM.DEF, "body": "chunky"}, Vector3(GATE_X + 4.0, G, -3.0), _talk_shelby, "walrus"],
		["Patch the Mason", {"species": "turtle", "shirt": Color("e8c860"), "pants": BM.DEF, "hat": "bandana", "hat_color": BM.DEF2, "apron": Color("efe6d2")}, Vector3(GATE_X - 22.0, G, FZ1 + 5.0), _talk_patch, "frog"],
		["Admiral Gooseberry", {"species": "bird", "fur": Color("fbfbf8"), "shirt": BM.ATK, "pants": BM.ATK2, "hat": "captain", "hat_color": BM.ATK, "body": "round"}, Vector3(-40, G, 70), _talk_admiral, "bird"],
		["Private Honk", {"species": "bird", "fur": Color("fbfbf8"), "shirt": BM.ATK, "pants": Color("3b3348"), "hat": "beanie", "hat_color": BM.ATK2, "scale": 0.8}, Vector3(-36, G, 63), _talk_honk, "bird"],
		["Marjorie, Tea Lady", {"skin": Color("e8b896"), "shirt": Color("ff9bb0"), "pants": Color("6b4e3d"), "hair": Color("d8d8e0"), "hair_style": "bun", "apron": Color("fbfbf8")}, Vector3(-32.5, G, 40.5), _talk_tea, ""],
	]
	for s in specs:
		var npc = world._npc(self, str(s[0]), s[1], s[2], s[3])
		npcs.append(npc)
		if str(s[4]) != "":
			Sfx.register_voice(str(s[0]), str(s[4]))


func _talk_shelby() -> void:
	if not Game.flag("bt_met_shelby"):
		Game.set_flag("bt_met_shelby")
		await Game.say([
			["Castellan Shelby", "HALT! Friend or goose? ...You have no beak. Friend. Welcome to Fort Turtlebury!"],
			["Castellan Shelby", "We have held these walls for forty-one years. Slowly. Very, very slowly. That is the turtle way."],
			["Castellan Shelby", "Cannons on the east wall, archers on the south, catapults in the yard, and a CHAIN across the harbour. Nobody gets in. Except the tea lady."],
			["Crankshaw", "(from the harbour) Ask them what they're even fighting ABOUT, Wren!"],
			["Castellan Shelby", "...Nobody remembers. Something about a bench. A very nice sunny bench."],
		])
		return
	Game.say([["Castellan Shelby", [
		"Fire rafts away! They're made of hay and good intentions. The geese chase them EVERY time.",
		"Knights! Sally forth! ...And sally back. Mind the trebuchets. Lovely day for it.",
		"The flares don't hurt, you know. They just make everything SPARKLY. A sparkly wall is a lost wall.",
		"Tactics, young sailor: never retreat. Mostly because we can't run.",
	].pick_random()]])


func _talk_patch() -> void:
	Game.say([["Patch the Mason", [
		"Glitter! Glitter on my lovely wall! Scrub, patch, scrub. Forty-one years. Best job I ever had.",
		"Every pink splat is a point for the geese. Every patch is a point for us. Nobody's actually counting.",
		"Hand me that bucket? No? That's fine. I'll scrub with my FEELINGS.",
		"I've patched this exact brick three thousand times. I call him Kevin.",
	].pick_random()]])


func _talk_admiral() -> void:
	if not Game.flag("bt_met_admiral"):
		Game.set_flag("bt_met_admiral")
		await Game.say([
			["Admiral Gooseberry", "HONK! I mean... hello. Admiral Gooseberry, Supreme Honker of the Honking Armada!"],
			["Admiral Gooseberry", "My fleet! My trebuchets! My towers on WHEELS! Fort Turtlebury will fall any decade now!"],
			["Admiral Gooseberry", "You sailed through my battle line? In THAT tub? Bold. I respect bold. One of my ships 'rested' up north. On a sandbar. With a chest."],
			["Admiral Gooseberry", "It's yours if you're brave enough to sail past the cannons. They're glitter cannons. Still. Bravery!"],
		])
		return
	Game.say([["Admiral Gooseberry", [
		"Fire the BIG pink ones! The turtles hate the big pink ones!",
		"Our siege towers roll forward a little every day. Then they roll back. It's a rhythm thing.",
		"A goose never gives up. A goose sometimes has a nap. But a goose never gives up.",
		"Tea break at noon. Even wars need biscuits.",
	].pick_random()]])


func _talk_honk() -> void:
	Game.say([["Private Honk", [
		"I load the trebuchet! Load, fling, PWEEEE, sparkle! Load, fling, PWEEEE, sparkle! Best job!",
		"Psst. I've never actually seen a turtle up close. Are they nice? They LOOK nice.",
		"Sir says if we win we get the bench. I don't know what the bench is. I just want to sit on it.",
	].pick_random()]])


func _talk_tea() -> void:
	Game.say([["Marjorie, Tea Lady", [
		"Tea, dear? I serve both sides. Turtles take it slow. Geese take it LOUD.",
		"Forty-one years I've stood in the middle of this battle. Never spilled a drop. Well. Once. Glitter in the sugar.",
		"Between you and me, it's MY bench. I just haven't told them.",
	].pick_random()]])


# ================================================================== views

func debug_views() -> Array:
	var c := global_position
	var out: Array = []
	out.append({"name": "X1_battle_lane", "boat": true, "pos": c + Vector3(100, 0, 150), "yaw": 0.0, "pitch": -0.04, "heading": PI})
	out.append({"name": "X2_battle_fort_sea", "boat": true, "pos": c + Vector3(100, 0, 40), "yaw": PI * 0.5 - 0.35, "pitch": 0.02, "heading": -PI * 0.5 - 0.35})
	out.append({"name": "X3_battle_night", "boat": true, "pos": c + Vector3(100, 0, 150), "yaw": 0.0, "pitch": 0.02, "heading": PI, "time": 22.5})
	out.append({"name": "X4_battle_fleet_night", "boat": true, "pos": c + Vector3(96, 0, 10), "yaw": -PI * 0.5 + 0.4, "pitch": 0.06, "heading": PI * 0.5 + 0.4, "time": 22.5})
	out.append({"name": "X5_battle_beachhead", "pos": c + Vector3(-35, G + 0.3, 34), "yaw": PI * 0.95, "pitch": -0.05})
	out.append({"name": "X6_battle_town", "pos": c + Vector3(GATE_X, G + 0.3, 8), "yaw": 0.0, "pitch": 0.05})
	out.append({"name": "X7_battle_camp", "pos": c + Vector3(-40, G + 0.3, 76), "yaw": 0.0, "pitch": 0.0})
	out.append({"name": "X8_battle_wreck", "boat": true, "pos": c + WRECK_C + Vector3(-30, 0, 12), "yaw": atan2(30.0, -12.0) + PI, "pitch": -0.08, "heading": atan2(30.0, -12.0)})
	out.append({"name": "X9_battle_harbour", "boat": true, "pos": c + Vector3(104, 0, -15), "yaw": PI * 0.5, "pitch": 0.0, "heading": -PI * 0.5, "time": 19.5})
	return out


## -- --battleperf : sail into the lane and print frame time / draw calls
## (night + day) next to the battle. Debug only.
func _perf_probe() -> void:
	for i in 240:
		await get_tree().process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	if Game.hud and "title_open" in Game.hud:
		Game.hud.title_open = false
		Game.hud.title.visible = false
	get_tree().paused = false
	var p = Game.player
	for v in [[Vector3(100, 0, 60), 11.0], [Vector3(100, 0, 60), 22.5], [Vector3(100, 0, -40), 22.5]]:
		Game.boat.unlocked = true
		Game.boat.global_position = global_position + (v[0] as Vector3)
		Game.boat.rotation.y = PI
		if not p.in_boat:
			Game.boat.board()
		if "time_of_day" in Game.main:
			Game.main.time_of_day = float(v[1])
		Game.rig.yaw = 0.0
		Game.rig.pitch = -0.05
		Game.rig.snap()
		for i in 90:
			await get_tree().process_frame
		var vrid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vrid, true)
		var t0 := Time.get_ticks_usec()
		var dc := 0
		var gpu := 0.0
		for i in 300:
			await get_tree().process_frame
			dc += RenderingServer.viewport_get_render_info(vrid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
		print("BATTLEPERF %s t=%.1f: %.2f ms/frame, %d draw calls, gpu %.2f ms, flares %d" % [str(v[0]), float(v[1]), (Time.get_ticks_usec() - t0) / 300000.0, dc / 300, gpu / 300.0, active_flares()])
	get_tree().quit()
