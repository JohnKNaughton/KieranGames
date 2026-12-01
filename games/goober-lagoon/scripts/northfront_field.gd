extends Node3D
## SPARKLEBASH FIELDS, cell (2,-1), the middle of the Northern Front
## (northfront.gd). Every cute medieval battle at once, all glitter, nobody
## hurt, and you can sail and walk through all of it:
##   * a north-south CHANNEL (x -38..38, lane |x| < 16 kept clear) where three
##     Shellguard galleons (west) and three Armada galleons (east) trade
##     broadsides over Old Rudder's mast; splashes only rock the boat.
##   * WEST BANK: goose knights on ponies charge a turtle pike wall (and
##     bounce, every time); a catapult vs trebuchet duel across the south
##     meadow; Wizard Hill where turtle wizards cast glitter bolts under a
##     Sparkle Shield at goose sky-mages circling on giant kites.
##   * EAST BANK: a siege-tower assault + rubber-duck ram on the Bonkwall,
##     and the goose camp's flare mortars (big glowing volleys at night).
##   * the WHO'S WINNING board, the Peace Cannon Wren can fire (fireworks:
##     both armies stop to say "ooh"), two commanders and a chest on the hill.
## Perf: banks + walls baked per district, soldiers / knights / wizards /
## kites are MultiMeshes, effects are northfront_fx.gd (3 MultiMeshes).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const BM = preload("res://scripts/battle_models.gd")
const NM = preload("res://scripts/northfront_models.gd")
const FxPool = preload("res://scripts/northfront_fx.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")

const G := 2.0
const SAND := Color("f2dc9b")
const GRASS := Color("6cb64e")
const MEADOW := Color("8cc85a")
const STONE := Color("d9cdb4")
const STONE2 := Color("b9ab92")
const ROOF := Color("2fa3a0")
const LANE_HALF := 16.0
const CHANNEL_HALF := 38.0
# [x, z, r] land discs (local)
const WEST := [[-102.0, -78.0, 58.0], [-102.0, 62.0, 60.0], [-120.0, -8.0, 38.0]]
const EAST := [[106.0, -66.0, 62.0], [106.0, 70.0, 60.0], [110.0, 0.0, 50.0]]
const HILL_C := Vector3(-122, 0, -6)
const HILL_H := 13.0
const DEF_SHIPS := [Vector3(-27, 0, -92), Vector3(-27, 0, -8), Vector3(-27, 0, 78)]
const ATK_SHIPS := [Vector3(27, 0, -50), Vector3(27, 0, 34), Vector3(27, 0, 118)]
const PIKE_X := -78.0
const KNIGHT_X0 := -144.0
const CAV_Z := -78.0
const WALL_Z := -40.0
const WALL_X0 := 58.0
const WALL_X1 := 152.0
const WALL_H := 10.0
const GATE_X := 104.0
const TOWER_X := 82.0
const TREB_Z := 26.0
const CATA_Z := 98.0
const DUEL_X := [-122.0, -86.0]
const CAMP_C := Vector3(108, 0, 78)
const CANNON_P := Vector3(-52, 0, 50)
const BOARD_P := Vector3(-84, 0, 112)
const CHEST_ID := "nf_field_chest"
const DEF_COLS := [Color(0.7, 2.6, 3.0), Color(0.9, 3.0, 1.6), Color(2.4, 2.8, 3.2)]
const ATK_COLS := [Color(3.2, 1.1, 2.6), Color(3.0, 2.2, 0.7), Color(2.6, 0.9, 3.2)]
const RAINBOW := [Color(3.2, 0.8, 0.8), Color(3.2, 2.2, 0.6), Color(1.0, 3.0, 0.9), Color(0.7, 1.8, 3.2), Color(2.4, 1.0, 3.2)]

var world
var front
var fx
var active := false
var t := 0.0
var night := 0.0
var _night_cd := 0.0
var ships: Array = []           # Node3D (both fleets)
var trebs: Array = []           # [pivot, swing t]
var catas: Array = []           # Node3D
var tower: Node3D
var ram: Node3D
var shield: MeshInstance3D
var shield_mat: ShaderMaterial
var shield_hit := 0.0
var batteries: Array = []
var knight_mm: MultiMesh
var pike_mm: MultiMesh
var goose_mm: MultiMesh
var turtle_mm: MultiMesh
var wiz_mm: MultiMesh
var kite_mm: MultiMesh
var knights: Array = []         # [base Vector3, phase]
var pikes: Array = []
var geese: Array = []           # [base, phase, yaw, group, extra]
var turtles: Array = []
var wiz_pos: Array = []
var kite_pos: Array = []        # current world-local kite positions
var npcs: Array = []
var score_def := 1204
var score_atk := 1198
var wows := 0
var cheer := 0.0
var board_title: Label3D
var board_score: Label3D
var bar_def: Node3D
var bar_atk: Node3D
var cannon_node: Node3D
var cannon_cd := 0.0
var cav_t := 0.0
var siege_t := 0.0
var ram_t := 0.0
var charges := 0
var bonks := 0
var lane_splashes := 0
var _board_cd := 0.0
var _boom_cd := 0.0
var _knock_cd := 0.0
var _rock_cd := 0.0
var _cry_cd := 2.0
var _cry_n := 0
var _anim_cd := 0.0
var siege_forcing := false


func build(w, f) -> void:
	world = w
	front = f
	name = "SparklebashFields"
	_land()
	_channel_fleets()
	_cavalry_field()
	_duel_meadow()
	_wizard_hill()
	_bonkwall()
	_camp()
	_props()
	fx = FxPool.new()
	fx.name = "FieldFx"
	add_child(fx)
	fx.setup(48, 260, 170, 10)
	fx.on_impact = _impact
	_armies()
	_batteries()
	_folk()
	_board()
	_place(0.0)


# ================================================================== geometry

func _disc(b: Dictionary, x: float, z: float, r: float, seed_v: int) -> void:
	Toon.land(self, r + 8.0, r, -5.0, 1.0, SAND, x, z, 40)
	Toon.land(self, r - 4.0, r - 8.0, 1.0, G, GRASS if seed_v % 2 == 0 else MEADOW, x, z, 40)
	# a few boulders and bushes, baked
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for k in 7:
		var a := rng.randf() * TAU
		var rr := rng.randf_range(r * 0.55, r * 0.8)
		var p := Vector3(x + cos(a) * rr, G, z + sin(a) * rr)
		if absf(p.x) < CHANNEL_HALF + 12.0:
			continue
		if k % 2 == 0:
			GM.add(b, Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(p + Vector3(0, 0.6, 0), Vector3(0, rng.randf() * 360.0, 0), Vector3(1.8, 1.2, 1.5)), Color("4f9a3a"))
		else:
			GM.add(b, Toon.sphere_mesh(1.0, -1.0, 7, 4), GM.xf(p + Vector3(0, 0.4, 0), Vector3(0, rng.randf() * 360.0, 0), Vector3(1.6, 1.0, 1.3)), Color("a9a2ae"))


func _land() -> void:
	var b := GM.begin()
	var i := 0
	for d in WEST + EAST:
		_disc(b, float(d[0]), float(d[1]), float(d[2]), 9100 + i)
		i += 1
	# Wizard Hill: a walkable grassy mound with a rune circle on top
	Toon.land(self, 30.0, 13.0, G - 0.2, HILL_H, Color("7fc05a"), HILL_C.x, HILL_C.z, 36)
	for k in 12:
		var a := k * TAU / 12.0
		GM.add(b, Toon.box_mesh(Vector3(0.9, 2.2, 0.6)), GM.xf(HILL_C + Vector3(cos(a) * 11.0, HILL_H + 1.0, sin(a) * 11.0), Vector3(0, -rad_to_deg(a), 0)), Color("a9a2ae"))
	GM.add(b, Toon.cyl_mesh(6.0, 6.0, 0.08, 24), GM.xf(HILL_C + Vector3(0, HILL_H + 0.05, 0)), Color("bfe8ff"))
	GM.add(b, Toon.cyl_mesh(4.4, 4.4, 0.1, 24), GM.xf(HILL_C + Vector3(0, HILL_H + 0.07, 0)), Color("7d8fe8"))
	# piers for Old Rudder on both banks
	for pz in [[-40.0, CANNON_P.z - 8.0], [40.0, -60.0]]:
		var px: float = pz[0]
		var zz: float = pz[1]
		var sx := signf(px)
		var col := StaticBody3D.new()
		col.position = Vector3(px + sx * 4.0, 1.2, zz)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(12.0, 0.4, 3.4)
		cs.shape = sh
		col.add_child(cs)
		add_child(col)
		GM.add(b, Toon.box_mesh(Vector3(12.0, 0.4, 3.4)), GM.xf(Vector3(px + sx * 4.0, 1.2, zz)), BM.WOOD)
		for k in 3:
			for s in [-1.0, 1.0]:
				GM.add(b, Toon.cyl_mesh(0.22, 0.22, 3.4, 6), GM.xf(Vector3(px + sx * (k * 4.5 - 1.0), -0.3, zz + s * 1.5)), BM.DWOOD)
	GM.place(self, GM.commit(b), Vector3.ZERO)


func _channel_fleets() -> void:
	var gd: ArrayMesh = BM.galleon(Color("3f8f8a"), Color("fff4d6"), BM.DEF)
	var ga: ArrayMesh = BM.galleon(Color("6b3f8a"), Color("ffe9a8"), BM.ATK2)
	var all := []
	for p in DEF_SHIPS:
		all.append([p, gd, 0.0])
	for p in ATK_SHIPS:
		all.append([p, ga, PI])
	for e in all:
		var n := Node3D.new()
		n.position = e[0]
		n.rotation.y = e[2]
		add_child(n)
		GM.place(n, e[1], Vector3.ZERO)
		n.set_meta("phase", randf() * TAU)
		n.set_meta("side", 1.0 if float(e[2]) == 0.0 else -1.0)
		var sb := StaticBody3D.new()
		sb.position = (e[0] as Vector3) + Vector3(0, 1.0, 0)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(7.0, 4.0, 20.0)
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
		ships.append(n)


func _cavalry_field() -> void:
	var b := GM.begin()
	# tilt-yard fence posts + flags around the charge lane
	for k in 10:
		var x := KNIGHT_X0 + 4.0 + k * 8.0
		for s in [-1.0, 1.0]:
			GM.add(b, Toon.box_mesh(Vector3(0.25, 1.2, 0.25)), GM.xf(Vector3(x, G + 0.6, CAV_Z + s * 19.0)), BM.WOOD)
			GM.add(b, Toon.box_mesh(Vector3(8.0, 0.18, 0.12)), GM.xf(Vector3(x + 4.0, G + 1.0, CAV_Z + s * 19.0)), [BM.DEF2, BM.ATK2][k % 2])
	# goose knights' pavilion (start line) + turtle stockade behind the pikes
	GM.place(self, NM.tent(BM.ATK, BM.ATK2), Vector3(KNIGHT_X0 + 6.0, G, CAV_Z - 27.0))
	GM.place(self, NM.tent(BM.ATK2, BM.ATK), Vector3(KNIGHT_X0 + 14.0, G, CAV_Z + 27.0))
	for k in 9:
		GM.add(b, Toon.cyl_mesh(0.35, 0.4, 3.0, 6), GM.xf(Vector3(PIKE_X + 9.0, G + 1.5, CAV_Z - 16.0 + k * 4.0)), BM.DWOOD)
		GM.add(b, Toon.cyl_mesh(0.0, 0.4, 0.7, 6), GM.xf(Vector3(PIKE_X + 9.0, G + 3.35, CAV_Z - 16.0 + k * 4.0)), BM.WOOD)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	Toon.wind_flag(self, Vector3(KNIGHT_X0 + 2.0, G, CAV_Z - 21.0), 6.0, BM.ATK, 3.0)
	Toon.wind_flag(self, Vector3(PIKE_X + 12.0, G, CAV_Z), 6.0, BM.DEF, 3.0)


func _duel_meadow() -> void:
	var tf: ArrayMesh = BM.trebuchet_frame()
	var ta: ArrayMesh = BM.trebuchet_arm()
	for x in DUEL_X:
		var n := Node3D.new()
		n.position = Vector3(x, G, TREB_Z)
		n.rotation.y = PI          # sling end toward +Z (south, the catapults)
		add_child(n)
		GM.place(n, tf, Vector3.ZERO)
		var piv := Node3D.new()
		piv.position = Vector3(0, 6.3, 0)
		n.add_child(piv)
		GM.place(piv, ta, Vector3.ZERO)
		piv.rotation.x = -0.9
		trebs.append([piv, 9.0, n])
	var cm: ArrayMesh = BM.catapult()
	for x in DUEL_X:
		var c := Node3D.new()
		c.position = Vector3(x + 4.0, G, CATA_Z)
		c.rotation.y = PI
		add_child(c)
		GM.place(c, cm, Vector3.ZERO)
		catas.append(c)
	# hay bales smouldering with glitter, both camps
	var hm: ArrayMesh = NM.haystack()
	for p in [Vector3(-136, G, TREB_Z - 10), Vector3(-72, G, CATA_Z + 10), Vector3(-96, G, 60)]:
		GM.place(self, hm, p, randf() * TAU)


func _wizard_hill() -> void:
	# the Sparkle Shield: a faint additive bubble that flashes when hit
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
uniform float hit = 0.0;
uniform float time_s = 0.0;
void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float hexes = 0.5 + 0.5 * sin(UV.x * 120.0 + time_s) * sin(UV.y * 60.0 - time_s * 0.7);
	vec3 c = vec3(0.45, 0.8, 1.0) * (pow(f, 2.5) * (0.6 + hit * 2.5) + hexes * 0.05 * (1.0 + hit * 4.0));
	ALBEDO = c;
	ALPHA = clamp(length(c), 0.0, 1.0);
}
"""
	shield_mat = ShaderMaterial.new()
	shield_mat.shader = sh
	shield = MeshInstance3D.new()
	shield.mesh = Toon.sphere_mesh(12.0, 12.0, 24, 12)
	shield.material_override = shield_mat
	shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shield.position = HILL_C + Vector3(0, HILL_H, 0)
	add_child(shield)
	PropsScript.chest(self, HILL_C + Vector3(0, HILL_H + 0.1, 0), CHEST_ID, {"glass": 150}, 90.0)
	PropsScript.signpost(self, HILL_C + Vector3(7.5, HILL_H + 0.1, 14.0), "Wizard Hill", ["THE SPARKLE SHIELD. Do not lick.", "Spells cast here are 100% glitter, 0% ouch. - Archmage Mossbeard"], 30)


func _bonkwall() -> void:
	var b := GM.begin()
	var ln := WALL_X1 - WALL_X0
	for seg in [[WALL_X0, GATE_X - 4.5], [GATE_X + 4.5, WALL_X1]]:
		var a: float = seg[0]
		var c: float = seg[1]
		var l := c - a
		var mid := Vector3((a + c) * 0.5, G + WALL_H * 0.5, WALL_Z)
		var col := StaticBody3D.new()
		col.position = mid
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(l, WALL_H, 3.0)
		cs.shape = sh
		col.add_child(cs)
		add_child(col)
		GM.add(b, Toon.box_mesh(Vector3(l, WALL_H, 3.0)), GM.xf(mid), STONE)
		GM.add(b, Toon.box_mesh(Vector3(l, 0.5, 3.3)), GM.xf(mid + Vector3(0, WALL_H * 0.5 - 0.2, 0)), STONE2)
		var n := int(l / 2.2)
		for k in n:
			for s in [-1.0, 1.0]:
				GM.add(b, Toon.box_mesh(Vector3(1.1, 1.0, 0.5)), GM.xf(Vector3(a + 1.1 + k * 2.2, G + WALL_H + 0.45, WALL_Z + s * 1.35)), STONE)
		# glitter splats on the south face
		for k in int(l / 9.0):
			GM.add(b, Toon.box_mesh(Vector3(2.0, 1.6, 0.1)), GM.xf(Vector3(a + 4.0 + k * 9.0, G + 3.0 + fmod(k * 2.3, 4.0), WALL_Z + 1.56), Vector3(0, 0, 12.0 * sin(k))), [Color("ff8ad8"), Color("ffd23f"), Color("b48cff")][k % 3])
	# gate arch + door
	GM.add(b, Toon.box_mesh(Vector3(9.0, 3.0, 3.6)), GM.xf(Vector3(GATE_X, G + WALL_H - 1.5, WALL_Z)), STONE2)
	GM.add(b, Toon.box_mesh(Vector3(8.6, WALL_H - 3.0, 0.6)), GM.xf(Vector3(GATE_X, G + (WALL_H - 3.0) * 0.5, WALL_Z)), BM.DWOOD)
	var gcol := StaticBody3D.new()
	gcol.position = Vector3(GATE_X, G + WALL_H * 0.5, WALL_Z)
	var gcs := CollisionShape3D.new()
	var gsh := BoxShape3D.new()
	gsh.size = Vector3(9.0, WALL_H, 3.0)
	gcs.shape = gsh
	gcol.add_child(gcs)
	add_child(gcol)
	# towers
	for x in [WALL_X0, TOWER_X, GATE_X - 7.0, GATE_X + 7.0, 128.0, WALL_X1]:
		var r := 4.2 if absf(x - GATE_X) > 8.0 else 3.4
		var h := WALL_H + 5.0
		var sb := StaticBody3D.new()
		sb.position = Vector3(x, G + h * 0.5, WALL_Z)
		var tcs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = h
		tcs.shape = cyl
		sb.add_child(tcs)
		add_child(sb)
		GM.add(b, Toon.cyl_mesh(r, r * 1.08, h, 14), GM.xf(Vector3(x, G + h * 0.5, WALL_Z)), STONE)
		GM.add(b, Toon.cyl_mesh(r * 1.18, r * 1.1, 1.0, 14), GM.xf(Vector3(x, G + h + 0.3, WALL_Z)), STONE2)
		GM.add(b, Toon.cyl_mesh(0.0, r * 1.15, r * 1.6, 14), GM.xf(Vector3(x, G + h + 0.8 + r * 0.8, WALL_Z)), ROOF)
		if int(x) % 3 == 0:
			Toon.wind_flag(self, Vector3(x, G + h + 0.8 + r * 1.6, WALL_Z), 2.6, BM.DEF, 2.4)
	# ladders on the south face (geese climb them)
	for x in [70.0, 140.0]:
		for s in [-0.6, 0.6]:
			GM.add(b, Toon.box_mesh(Vector3(0.15, WALL_H + 1.5, 0.15)), GM.xf(Vector3(x + s, G + WALL_H * 0.5, WALL_Z + 2.6), Vector3(-14, 0, 0)), BM.WOOD)
		for k in 7:
			GM.add(b, Toon.box_mesh(Vector3(1.3, 0.12, 0.12)), GM.xf(Vector3(x, G + 0.8 + k * 1.5, WALL_Z + 3.7 - k * 0.37)), BM.WOOD)
	# ramp up the north (turtle) side so Wren can walk the wall
	Toon.ramp(self, Vector3(TOWER_X - 12.0, G, WALL_Z - 16.0), Vector3(TOWER_X - 12.0, G + WALL_H, WALL_Z - 2.0), 3.0, STONE2, 0.6)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	Toon.sign_label(self, "THE BONKWALL", Vector3(GATE_X, G + WALL_H + 2.4, WALL_Z + 2.0), 120, Color("fff4d6"))
	tower = Node3D.new()
	tower.position = Vector3(TOWER_X, G, 24.0)
	tower.rotation.y = PI
	add_child(tower)
	GM.place(tower, BM.siege_tower(), Vector3.ZERO)
	ram = Node3D.new()
	ram.position = Vector3(GATE_X, G, WALL_Z + 6.4)
	ram.rotation.y = PI
	add_child(ram)
	GM.place(ram, NM.ram(), Vector3.ZERO)


func _camp() -> void:
	var b := GM.begin()
	for k in 4:
		var a := k * TAU / 4.0 + 0.4
		GM.place(self, NM.tent([BM.ATK, BM.ATK2][k % 2], [BM.ATK2, BM.ATK][k % 2]), CAMP_C + Vector3(cos(a) * 16.0, G, sin(a) * 12.0 + 8.0), a)
	# flare mortars (stubby cannons pointing up at the wall)
	var cm: ArrayMesh = BM.cannon()
	for k in 3:
		var m := GM.place(self, cm, CAMP_C + Vector3(-12.0 + k * 12.0, G, -6.0), PI)
		m.rotation.x = -0.5
	GM.add(b, Toon.cyl_mesh(2.0, 2.4, 0.6, 12), GM.xf(CAMP_C + Vector3(0, G + 0.3, 14.0)), Color("6b6470"))   # camp fire ring
	GM.place(self, GM.commit(b), Vector3.ZERO)
	GM.place(self, NM.haystack(), CAMP_C + Vector3(22.0, G, 18.0), 0.4)
	Toon.wind_flag(self, CAMP_C + Vector3(0, G, -14.0), 7.0, BM.ATK, 3.4)
	Toon.wind_flag(self, CAMP_C + Vector3(-24.0, G, 2.0), 5.0, BM.ATK2, 2.6)


func _props() -> void:
	cannon_node = PeaceCannon.new()
	cannon_node.field = self
	cannon_node.position = CANNON_P + Vector3(0, G, 0)
	cannon_node.rotation.y = PI * 0.5
	add_child(cannon_node)
	PropsScript.signpost(self, CANNON_P + Vector3(-4.0, G, 4.0), "The Peace Cannon", ["Loaded with FIREWORKS. Fire it and both armies stop to say 'oooh'.", "It is the only thing they agree on."], 90)


# ================================================================== troops

func _mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = GM.vmat(true)
	mi.custom_aabb = AABB(Vector3(-170, -10, -170), Vector3(340, 70, 340))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _armies() -> void:
	for r in 2:
		for c in 8:
			knights.append([Vector3(KNIGHT_X0 - r * 4.0, G, CAV_Z - 12.0 + c * 3.4 + r * 1.7), randf() * TAU])
	for r in 2:
		for c in 11:
			pikes.append([Vector3(PIKE_X + r * 1.8, G, CAV_Z - 15.0 + c * 3.0 + r * 1.5), randf() * TAU])
	# geese: trebuchet crews, siege climbers, ram crew, camp, ship crews
	for x in DUEL_X:
		for k in 3:
			geese.append([Vector3(x - 2.5 + k * 2.5, G, TREB_Z - 5.0), randf() * TAU, PI, 0, 0])
	for x in [70.0, 140.0]:
		for k in 3:
			geese.append([Vector3(x, G, WALL_Z + 4.0), randf() * TAU, PI, 1, k])   # ladder climbers
	for k in 6:
		geese.append([Vector3(GATE_X - 1.0 + (k % 2) * 2.0, G, WALL_Z + 9.0 + (k / 2) * 1.6), randf() * TAU, PI, 2, 0])   # ram crew
	for k in 8:
		geese.append([Vector3(TOWER_X - 3.0 + (k % 4) * 2.0, G, 30.0 + (k / 4) * 2.0), randf() * TAU, PI, 3, k])   # tower pushers
	for k in 10:
		geese.append([CAMP_C + Vector3(-14.0 + (k % 5) * 7.0, G, -2.0 + (k / 5) * 4.0), randf() * TAU, PI, 4, 0])
	for si in ATK_SHIPS.size():
		for k in 3:
			geese.append([Vector3(ATK_SHIPS[si].x, 2.6, ATK_SHIPS[si].z - 4.0 + k * 4.0), randf() * TAU, -PI * 0.5, 5, si + 3])
	# turtles: catapult crews, wall defenders, ship crews, cheering squad
	for x in DUEL_X:
		for k in 3:
			turtles.append([Vector3(x + 1.5 + k * 2.5, G, CATA_Z + 5.0), randf() * TAU, PI, 0, 0])
	for k in 16:
		var x := WALL_X0 + 6.0 + k * 5.6
		if absf(x - GATE_X) < 5.0:
			x += 6.0
		turtles.append([Vector3(x, G + WALL_H, WALL_Z - 0.4), randf() * TAU, 0.0, 1, 0])
	for k in 6:
		turtles.append([Vector3(GATE_X - 5.0 + k * 2.0, G, WALL_Z - 5.0), randf() * TAU, 0.0, 2, 0])   # gate bracers
	for si in DEF_SHIPS.size():
		for k in 3:
			turtles.append([Vector3(DEF_SHIPS[si].x, 2.6, DEF_SHIPS[si].z - 4.0 + k * 4.0), randf() * TAU, PI * 0.5, 5, si])
	for k in 4:
		var a := k * TAU / 3.0
		if k < 3:
			wiz_pos.append(HILL_C + Vector3(cos(a) * 4.5, HILL_H, sin(a) * 4.5))
	knight_mm = _mm(NM.knight(), knights.size())
	pike_mm = _mm(NM.pikeman(), pikes.size())
	goose_mm = _mm(BM.soldier(true), geese.size())
	turtle_mm = _mm(BM.soldier(false), turtles.size())
	wiz_mm = _mm(NM.wizard(), wiz_pos.size())
	kite_mm = _mm(NM.kite(), 3)
	for k in 3:
		kite_pos.append(Vector3.ZERO)


func _batteries() -> void:
	for i in ships.size():
		batteries.append({"kind": "ship", "i": i, "cd": randf() * 3.0, "period": 2.8})
	for i in trebs.size():
		batteries.append({"kind": "treb", "i": i, "cd": 1.0 + i * 2.5, "period": 6.5})
	for i in catas.size():
		batteries.append({"kind": "cata", "i": i, "cd": 3.0 + i * 2.0, "period": 5.5})
	batteries.append({"kind": "archers", "cd": 1.5, "period": 4.0})
	batteries.append({"kind": "mortars", "cd": 2.5, "period": 5.5})
	batteries.append({"kind": "wizards", "cd": 0.8, "period": 1.6})
	batteries.append({"kind": "kites", "cd": 1.4, "period": 1.9})


# ================================================================== tick

## Called by northfront.gd while the camera is near (d = camera distance).
func tick(delta: float, d: float = 0.0) -> void:
	if not active:
		active = true
	t += delta
	_night_cd -= delta
	if _night_cd <= 0.0:
		_night_cd = 1.0
		if Game.main and "sky_mat" in Game.main and Game.main.sky_mat:
			night = clampf(float(Game.main.sky_mat.get_shader_parameter("night")), 0.0, 1.0)
		fx.night = night
	_boom_cd -= delta
	_knock_cd -= delta
	_rock_cd -= delta
	cannon_cd -= delta
	cheer = maxf(0.0, cheer - delta)
	shield_hit = maxf(0.0, shield_hit - delta * 2.5)
	for b in batteries:
		b["cd"] = float(b["cd"]) - delta
		if float(b["cd"]) <= 0.0:
			b["cd"] = float(b["period"]) * randf_range(0.7, 1.3) * (0.7 if b["kind"] == "mortars" and night > 0.5 else 1.0)
			_fire(b)
	_cavalry(delta)
	_siege(delta)
	_animate(delta)
	_smoke(delta)
	_cries(delta)
	_siege_music()
	# soldiers: every frame up close, every 3rd frame further out
	_anim_cd -= 1.0
	if d < 200.0 or _anim_cd <= 0.0:
		_anim_cd = 3.0
		_place(delta)
	_glows()
	fx.step(delta)
	_board_cd -= delta
	if _board_cd <= 0.0:
		_board_cd = 0.5
		_board_update()


func sleep() -> void:
	active = false
	fx.clear()
	if siege_forcing and Music.force_track == "siege":
		Music.force_track = ""
	siege_forcing = false


func _exit_tree() -> void:
	if siege_forcing and Music.force_track == "siege":
		Music.force_track = ""


func _cavalry(delta: float) -> void:
	var prev := cav_t
	cav_t = fmod(cav_t + delta, 16.0)
	if prev < 6.0 and cav_t >= 6.0:
		charges += 1
		bonks += 1
		for k in 5:
			var z := CAV_Z - 10.0 + k * 5.0
			fx.boom(Vector3(PIKE_X - 3.5, G + 1.5, z), [Color(3.0, 2.6, 0.8), Color(2.8, 1.2, 2.6)][k % 2], 0.9, G)
		fx.ring(Vector3(PIKE_X - 3.5, G + 0.3, CAV_Z), Color(2.6, 2.4, 1.6), 22.0, 0.8)
		_snd("explosion", Vector3(PIKE_X - 3.5, G, CAV_Z), -12.0)
		score_def += 3
	if cav_t > 1.5 and cav_t < 6.0 and randf() < delta * 12.0:
		var e: Array = knights[randi() % knights.size()]
		var p := _knight_pos(e)
		fx.dust(p + Vector3(-1.5, 0, 0), 1.0)


func _knight_x() -> float:
	var x := KNIGHT_X0
	var c := cav_t
	if c < 1.5:
		return x
	if c < 6.0:
		var u := (c - 1.5) / 4.5
		return lerpf(KNIGHT_X0, PIKE_X - 8.0, u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65)
	if c < 7.2:
		var u2 := (c - 6.0) / 1.2
		return PIKE_X - 8.0 - u2 * 9.0
	if c < 13.0:
		return lerpf(PIKE_X - 17.0, KNIGHT_X0, (c - 7.2) / 5.8)
	return KNIGHT_X0


func _knight_pos(e: Array) -> Vector3:
	var p: Vector3 = e[0]
	return Vector3(p.x - KNIGHT_X0 + _knight_x(), p.y, p.z)


func _siege(delta: float) -> void:
	siege_t = fmod(siege_t + delta, 40.0)
	var z := 24.0
	if siege_t < 20.0:
		z = lerpf(24.0, WALL_Z + 3.8, siege_t / 20.0)
		if randf() < delta * 3.0:
			fx.dust(tower.position + Vector3(randf_range(-2, 2), 0.2, 2.0), 1.2)
	elif siege_t < 26.0:
		z = WALL_Z + 3.8
	elif siege_t < 30.0:
		var u := (siege_t - 26.0) / 4.0
		z = lerpf(WALL_Z + 3.8, 24.0, 1.0 - (1.0 - u) * (1.0 - u))
	if siege_t >= 26.0 and siege_t - delta < 26.0:
		# the turtles' giant spring: BOING, back it goes
		fx.boom(Vector3(TOWER_X, G + 6.0, WALL_Z + 2.0), Color(0.8, 2.8, 3.0), 1.6, G)
		fx.ring(Vector3(TOWER_X, G + 0.3, WALL_Z + 4.0), Color(0.8, 2.8, 3.0), 18.0, 0.7)
		_snd("explosion", Vector3(TOWER_X, G, WALL_Z), -10.0)
		score_def += 5
		bonks += 1
	tower.position.z = z
	tower.rotation.z = sin(t * 3.0) * 0.015
	# the duck-head ram: back... and BONK
	var prev := ram_t
	ram_t = fmod(ram_t + delta, 2.6)
	var rz := WALL_Z + 6.4
	if ram_t < 1.8:
		rz += ram_t / 1.8 * 3.4
	else:
		var u := (ram_t - 1.8) / 0.8
		rz += 3.4 * (1.0 - u * u)
	ram.position.z = rz
	if prev < 2.5 and ram_t >= 2.5:
		fx.flash(Vector3(GATE_X, G + 2.3, WALL_Z + 1.8), Color(3.0, 2.6, 0.8), 4.0, 0.3)
		fx.ring(Vector3(GATE_X, G + 2.3, WALL_Z + 1.8), Color(3.0, 2.6, 0.8), 5.0, 0.35)
		if Game.player and Game.player.global_position.distance_to(to_global(Vector3(GATE_X, G, WALL_Z))) < 60.0:
			_snd("pop", Vector3(GATE_X, G, WALL_Z), -6.0)
		score_atk += 1


func _animate(delta: float) -> void:
	for s in ships:
		var ph: float = s.get_meta("phase")
		s.position.y = sin(t * 0.9 + ph) * 0.35 - 0.2
		s.rotation.z = sin(t * 0.7 + ph) * 0.04
	for e in trebs:
		var piv: Node3D = e[0]
		var st: float = float(e[1]) + delta
		e[1] = st
		if st < 0.35:
			piv.rotation.x = lerpf(-0.9, 1.25, st / 0.35)
		elif st < 4.0:
			piv.rotation.x = lerpf(1.25, -0.9, clampf((st - 0.8) / 3.2, 0.0, 1.0))
		else:
			piv.rotation.x = -0.9 + sin(t * 2.0) * 0.02
	for c in catas:
		var k: float = c.get_meta("kick", 0.0)
		if k > 0.0:
			k = maxf(0.0, k - delta * 3.0)
			c.set_meta("kick", k)
			c.scale = Vector3(1.0 + k * 0.08, 1.0 - k * 0.12, 1.0 + k * 0.08)
	# kites circle Wizard Hill, bobbing and swaying
	for k in 3:
		var a := t * 0.22 + k * TAU / 3.0
		var r := 44.0 + sin(t * 0.3 + k) * 6.0
		kite_pos[k] = HILL_C + Vector3(cos(a) * r, 34.0 + sin(t * 0.8 + k * 2.0) * 3.0, sin(a) * r)
		var tang := Vector3(-sin(a), 0, cos(a))
		var face := (HILL_C + Vector3(0, 10, 0) - (kite_pos[k] as Vector3)).normalized()
		var fwd := (face * 0.7 + tang * 0.3).normalized()
		var bs := Basis.looking_at(-fwd, Vector3.UP).rotated(fwd, sin(t * 1.3 + k) * 0.25)
		kite_mm.set_instance_transform(k, Transform3D(bs, kite_pos[k]))
	if shield_mat:
		shield_mat.set_shader_parameter("hit", shield_hit)
		shield_mat.set_shader_parameter("time_s", t)


func _place(dt: float) -> void:
	var kx := _knight_x()
	var back := cav_t >= 6.0 and cav_t < 13.0
	var charging := cav_t >= 1.5 and cav_t < 6.0
	var jolly := cheer > 0.0
	for i in knights.size():
		var e: Array = knights[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		p.x += kx - KNIGHT_X0
		var gallop := absf(sin(t * (11.0 if charging else 6.0) + ph * 0.3)) * (0.45 if charging else 0.18)
		var yaw := PI * 0.5
		var roll := 0.0
		if back:
			yaw = -PI * 0.5
			if cav_t < 7.2:
				yaw = PI * 0.5 + (cav_t - 6.0) * 4.0
				gallop = absf(sin((cav_t - 6.0) * 5.0)) * 1.4
				roll = sin(t * 20.0 + ph) * 0.3
		if jolly:
			gallop += absf(sin(t * 8.0 + ph)) * 0.5
		var bs := Basis(Vector3.UP, yaw).rotated(Vector3(0, 0, 1).rotated(Vector3.UP, yaw), roll)
		bs = bs * Basis(Vector3(1, 0, 0), -gallop * 0.12 if charging else 0.0)
		knight_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, gallop, 0)))
	var brace := 0.0
	if cav_t >= 6.0 and cav_t < 7.0:
		brace = sin((cav_t - 6.0) * PI) * 0.35
	for i in pikes.size():
		var e: Array = pikes[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var hop := absf(sin(t * 3.0 + ph)) * 0.1
		if jolly:
			hop += absf(sin(t * 8.0 + ph)) * 0.45
		var bs := Basis(Vector3.UP, -PI * 0.5).rotated(Vector3(0, 0, 1), brace)
		pike_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(brace * 0.6, hop, 0)))
	var tz := tower.position.z
	for i in geese.size():
		var e: Array = geese[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var yaw: float = e[2]
		var grp: int = e[3]
		var hop := absf(sin(t * 5.0 + ph)) * 0.25
		match grp:
			1:   # climb the ladder, slide back down, again
				var u := fmod(t * 0.12 + float(e[4]) * 0.33, 1.0)
				var h := (u / 0.8) * (WALL_H - 0.5) if u < 0.8 else (WALL_H - 0.5) * (1.0 - (u - 0.8) / 0.2)
				p.y += h
				p.z = WALL_Z + 3.9 - h * 0.25
				hop = 0.0
			2:
				p.z += ram.position.z - (WALL_Z + 6.4)
			3:
				p.z += tz - 24.0
				hop = absf(sin(t * 7.0 + ph)) * 0.2 if siege_t < 20.0 else hop
			5:
				var s: Node3D = ships[int(e[4])]
				p.y += s.position.y
		if jolly:
			hop += absf(sin(t * 9.0 + ph)) * 0.5
		var bs := Basis(Vector3.UP, yaw + sin(t * 2.0 + ph) * 0.25).scaled(Vector3(1.0 + hop * 0.2, 1.0 - hop * 0.15, 1.0 + hop * 0.2))
		goose_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, hop, 0)))
	for i in turtles.size():
		var e: Array = turtles[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var yaw: float = e[2]
		var grp: int = e[3]
		var hop := absf(sin(t * 4.0 + ph)) * 0.2
		if grp == 5:
			var s: Node3D = ships[int(e[4])]
			p.y += s.position.y
		if jolly:
			hop += absf(sin(t * 8.0 + ph)) * 0.5
		var bs := Basis(Vector3.UP, yaw + sin(t * 1.7 + ph) * 0.2).scaled(Vector3(1.0 + hop * 0.2, 1.0 - hop * 0.15, 1.0 + hop * 0.2))
		turtle_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, hop, 0)))
	for i in wiz_pos.size():
		var p: Vector3 = wiz_pos[i]
		var to := Vector3(HILL_C.x - p.x, 0, HILL_C.z - p.z)
		var yaw := atan2(-to.x, -to.z)
		var bob := absf(sin(t * 2.0 + i)) * 0.15
		wiz_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, bob, 0)))


## Wand orbs, kite lanterns and the Peace Cannon's fuse glow.
func _glows() -> void:
	fx.glow_begin()
	for i in wiz_pos.size():
		var p: Vector3 = wiz_pos[i]
		var to := Vector3(HILL_C.x - p.x, 0, HILL_C.z - p.z)
		var yaw := atan2(-to.x, -to.z)
		var tip: Vector3 = p + Basis(Vector3.UP, yaw) * Vector3(0.5, 2.15, 0.25)
		fx.glow(tip, Color(0.8, 2.4, 3.0, 0.9), 1.4 + sin(t * 6.0 + i) * 0.3)
	for k in 3:
		fx.glow((kite_pos[k] as Vector3) + Vector3(0, 0.6, 0), Color(2.8, 1.0, 3.0, 0.8), 2.2)
	if cannon_cd <= 0.0:
		fx.glow(CANNON_P + Vector3(0, G + 1.9, 0), Color(3.0, 2.2, 0.6, 0.9), 1.0 + sin(t * 9.0) * 0.3)
	fx.glow_end()


## Smouldering glitter-hay smoke columns (the northern horizon's smoke).
func _smoke(delta: float) -> void:
	if randf() < delta * 6.0:
		var src: Array = [Vector3(-136, G + 2.5, TREB_Z - 10), Vector3(-72, G + 2.5, CATA_Z + 10), Vector3(-96, G + 2.5, 60), CAMP_C + Vector3(22, G + 2.5, 18), CAMP_C + Vector3(0, G + 1.0, 14)]
		var p: Vector3 = src[randi() % src.size()]
		var g := randf_range(0.55, 0.75)
		fx.puff(p + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), Vector3(randf_range(-0.4, 0.4) + 0.6, randf_range(2.5, 3.5), randf_range(-0.4, 0.4)), Color(g, g * 0.98, g * 1.02, 0.55), randf_range(2.0, 3.0), randf_range(4.0, 6.0))


# ================================================================== firing

func _fire(b: Dictionary) -> void:
	match str(b["kind"]):
		"ship":
			var s: Node3D = ships[int(b["i"])]
			var side: float = s.get_meta("side")
			var from := s.position + Vector3(side * 4.0, 2.2 + s.position.y, randf_range(-6.0, 6.0))
			var to: Vector3
			if randf() < 0.45:
				to = _lane_point()
			else:
				var foes: Array = ATK_SHIPS if side > 0.0 else DEF_SHIPS
				var tgt: Vector3 = foes[randi() % foes.size()]
				to = tgt + Vector3(-side * randf_range(3.0, 7.0), 0.0, randf_range(-8.0, 8.0))
			var cols: Array = DEF_COLS if side > 0.0 else ATK_COLS
			if fx.launch(from, to, cols[randi() % cols.size()], 1.0, randf_range(6.0, 12.0), 1.2, "flare_d" if side > 0.0 else "flare_a"):
				fx.flash(from, Color(3.0, 2.4, 1.2), 3.0, 0.25)
				fx.puff(from, Vector3(side * 1.2, 1.0, 0), Color(0.92, 0.9, 0.95, 0.75), 1.8, 1.4)
				_far(from)
		"treb":
			var e: Array = trebs[int(b["i"])]
			e[1] = 0.0
			var n: Node3D = e[2]
			var tgt: Node3D = catas[randi() % catas.size()]
			var to := tgt.position + Vector3(randf_range(-7, 7), 0, randf_range(-6, 4))
			fx.launch(n.position + Vector3(0, 12.0, 4.0), _safe(to), ATK_COLS[randi() % 3], 1.5, 26.0, 0.8, "flare_a")
			_far(n.position)
		"cata":
			var c: Node3D = catas[int(b["i"])]
			c.set_meta("kick", 1.0)
			var tn: Array = trebs[randi() % trebs.size()]
			var to := (tn[2] as Node3D).position + Vector3(randf_range(-7, 7), 0, randf_range(-4, 6))
			fx.launch(c.position + Vector3(0, 3.0, -1.5), _safe(to), DEF_COLS[randi() % 3], 1.3, 20.0, 0.9, "flare_d")
		"archers":
			for k in 6:
				var from := Vector3(WALL_X0 + 10.0 + k * 13.0, G + WALL_H + 1.5, WALL_Z)
				var to := CAMP_C + Vector3(randf_range(-22, 22), G, randf_range(-14, 10))
				fx.launch(from, _safe(to), DEF_COLS[k % 3], 0.55, randf_range(14.0, 18.0), 1.1, "flare_d")
		"mortars":
			var n := 8 if night > 0.5 else 4
			for k in n:
				var from := CAMP_C + Vector3(-12.0 + (k % 3) * 12.0, G + 2.0, -7.0)
				var to := Vector3(randf_range(WALL_X0 + 4.0, WALL_X1 - 4.0), G + WALL_H + randf_range(-6.0, 1.0), WALL_Z + 1.6)
				fx.launch(from, to, ATK_COLS[k % 3], 1.25 if night > 0.5 else 1.0, randf_range(18.0, 26.0), 0.9 + randf() * 0.2, "flare_a")
			_far(CAMP_C)
		"wizards":
			var wp: Vector3 = wiz_pos[randi() % wiz_pos.size()]
			var k := randi() % 3
			var tgt: Vector3 = kite_pos[k]
			var lead := Vector3(-sin(t * 0.22 + k * TAU / 3.0), 0, cos(t * 0.22 + k * TAU / 3.0)) * 10.0
			fx.launch(wp + Vector3(0, 2.2, 0), tgt + lead * 1.2, DEF_COLS[randi() % 3], 0.8, 3.0, 1.8, "bolt_d")
		"kites":
			var k2 := randi() % 3
			var from2: Vector3 = kite_pos[k2]
			var dir := Vector3(randf_range(-1, 1), randf_range(0.4, 1.0), randf_range(-1, 1)).normalized()
			fx.launch(from2, HILL_C + Vector3(0, HILL_H, 0) + dir * 12.0, ATK_COLS[randi() % 3], 0.8, 2.0, 1.6, "bolt_a")


## Aim for the sea lane, but never right on top of Old Rudder (a near miss).
func _lane_point() -> Vector3:
	var p := Vector3(randf_range(-LANE_HALF + 2.0, LANE_HALF - 2.0), 0.0, randf_range(-150.0, 150.0))
	return _safe(p, 9.0)


## Nudge a landing point at least `clear` m away from Wren / the boat.
func _safe(p: Vector3, clear: float = 6.0) -> Vector3:
	for n in [Game.boat, Game.player]:
		if n == null or not is_instance_valid(n):
			continue
		var l: Vector3 = to_local((n as Node3D).global_position)
		var dd := Vector2(p.x - l.x, p.z - l.z)
		if dd.length() < clear:
			var dir := dd.normalized() if dd.length() > 0.1 else Vector2(1, 0)
			p.x = l.x + dir.x * clear
			p.z = l.z + dir.y * clear
	return p


func _on_land(p: Vector3) -> bool:
	for d in WEST + EAST:
		if Vector2(p.x - float(d[0]), p.z - float(d[1])).length() < float(d[2]):
			return true
	return false


func _impact(p: Vector3, c: Color, sz: float, kind: String) -> void:
	if kind == "shell":
		_firework(p)
		return
	if kind.begins_with("bolt"):
		fx.burst(p, c, 12, 6.0, 0.7)
		fx.flash(p, c, 4.0, 0.35)
		if kind == "bolt_a":
			shield_hit = 1.0
			fx.ring(p, Color(0.6, 2.0, 3.0), 4.0, 0.4)
			score_atk += 1
		else:
			score_def += 1
		return
	var water := p.y < 0.6 and not _on_land(p)
	if water:
		fx.splash(p, sz)
		if absf(p.x) < LANE_HALF:
			lane_splashes += 1
		_rock_boat(to_global(p), sz)
		if _boom_cd <= 0.0 and _near_player(p, 60.0):
			_boom_cd = 0.15
			_snd("splash", p, -6.0)
	else:
		fx.boom(p, c, sz, maxf(G, p.y - 0.2) if p.y < G + 1.0 else p.y)
		_knock(to_global(p))
		if _boom_cd <= 0.0 and _near_player(p, 70.0):
			_boom_cd = 0.2
			_snd("explosion", p, -14.0)
	if kind == "flare_d":
		score_def += 1
	else:
		score_atk += 1


func _near_player(p: Vector3, r: float) -> bool:
	var pl = Game.player
	return pl != null and is_instance_valid(pl) and pl.global_position.distance_to(to_global(p)) < r


## Splashes near Old Rudder rock the boat (cosmetic, never damage).
func _rock_boat(gp: Vector3, sz: float) -> void:
	var bt = Game.boat
	var pl = Game.player
	if bt == null or pl == null or not is_instance_valid(bt) or not pl.in_boat:
		return
	var d: float = Vector2(bt.global_position.x - gp.x, bt.global_position.z - gp.z).length()
	if d > 18.0:
		return
	var k := (1.0 - d / 18.0) * sz
	bt.rotation.z += 0.14 * k * (1.0 if randf() < 0.5 else -1.0)
	bt.rotation.x += 0.04 * k
	Game.rumble(0.3 * k, 0.5 * k, 0.2)
	if _rock_cd <= 0.0 and Game.lock_count == 0 and Game.hud:
		_rock_cd = 40.0
		Game.hud.toast("Old Rudder: " + ["Glitter in my rigging! I'll be finding sparkles in my knots for a YEAR.", "That was a WARNING splash. I'm warning THEM.", "Keep to the middle, Wren! The middle is where the splashes miss! Mostly!"].pick_random(), 4.0)


## A poof right next to Wren on foot just nudges her (never damage).
func _knock(gp: Vector3) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl) or pl.in_boat or _knock_cd > 0.0:
		return
	var off: Vector3 = pl.global_position - gp
	off.y = 0.0
	if off.length() > 4.5:
		return
	_knock_cd = 2.5
	var dir := off.normalized() if off.length() > 0.2 else Vector3(1, 0, 0)
	pl.velocity += dir * 5.0 + Vector3(0, 3.5, 0)
	Game.rumble(0.3, 0.3, 0.2)


func _far(from: Vector3) -> void:
	if Sfx.has_method("play_far") and _boom_cd <= 0.0:
		Sfx.play_far("cannon_far", to_global(from), -4.0, 320.0, 0.12)


func _snd(s: String, p: Vector3, db: float) -> void:
	Sfx.play_at(s, to_global(p), 0.15, db)


func _cries(delta: float) -> void:
	_cry_cd -= delta
	if _cry_cd > 0.0 or not Sfx.has_method("play_far"):
		return
	_cry_cd = randf_range(4.0, 8.0)
	_cry_n += 1
	if _cry_n % 2 == 0:
		Sfx.play_far("goose_chant", to_global(CAMP_C), -4.0, 200.0, 0.06)
	else:
		Sfx.play_far("turtle_cry", to_global(Vector3(PIKE_X, G, CAV_Z)), -4.0, 200.0, 0.06)


func _siege_music() -> void:
	var p = Game.player
	var near := false
	if p != null and is_instance_valid(p) and p.is_inside_tree() and not Game.flag("boss_active"):
		near = Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 175.0
	if near and Music.is_ready("siege"):
		if Music.force_track == "" or Music.force_track == "siege":
			Music.force_track = "siege"
			siege_forcing = true
	elif siege_forcing:
		if Music.force_track == "siege":
			Music.force_track = ""
		siege_forcing = false


# ================================================================== peace cannon + fireworks

func fire_peace_cannon() -> void:
	if cannon_cd > 0.0:
		return
	cannon_cd = 3.0
	var from := CANNON_P + Vector3(1.6, G + 1.6, 0)
	var to := Vector3(randf_range(-10.0, 30.0), 0.0, CANNON_P.z + randf_range(-40.0, 40.0))
	fx.launch(from, to, Color(3.2, 3.0, 2.6), 1.6, 70.0, 0.55, "shell")
	fx.flash(from, Color(3.0, 2.6, 1.6), 5.0, 0.3)
	for k in 4:
		fx.puff(from, Vector3(randf_range(0.5, 2.0), randf_range(0.5, 2.0), randf_range(-1, 1)), Color(0.95, 0.93, 0.97, 0.8), 2.0, 1.6)
	_snd("explosion", CANNON_P, -6.0)
	Game.rumble(0.5, 0.6, 0.3)


func _firework(p: Vector3) -> void:
	wows += 1
	cheer = 4.0
	for k in 5:
		var c: Color = RAINBOW[k]
		fx.ring(p + Vector3(0, k * 0.4, 0), c, 14.0 + k * 3.0, 1.1)
	for k in 36:
		var a := k * TAU / 36.0
		var v := Vector3(cos(a), randf_range(-0.6, 0.8), sin(a)).normalized() * randf_range(10.0, 16.0)
		fx.spark(p, v, RAINBOW[k % 5], 1.0, randf_range(1.2, 1.8), 3.0)
	fx.flash(p, Color(3.0, 3.0, 2.6), 14.0, 0.6)
	_snd("explosion", p, -4.0)
	if Game.hud and Game.lock_count == 0:
		Game.hud.toast(["Both armies: OOOOOOOH!", "Every goose and turtle on the field: AAAAAAH!", "The battle pauses. Somebody claps. Then everyone claps.", "Sir Honksalot (far off): ...that was BEAUTIFUL. Carry on."][wows % 4], 3.0)


## The reveal cine: a big volley of fireworks and flares over the field.
func reveal_salvo() -> void:
	for k in 6:
		fx.launch(Vector3(-30 + k * 12.0, 4.0, 40.0 - k * 10.0), Vector3(randf_range(-60, 60), 0, randf_range(-80, 40)), RAINBOW[k % 5], 1.8, 60.0 + k * 6.0, 0.5, "shell")
	for b in batteries:
		b["cd"] = randf() * 0.8


# ================================================================== board + folk

func _board() -> void:
	var n := Node3D.new()
	n.name = "WinningBoard"
	n.position = BOARD_P + Vector3(0, G, 0)
	add_child(n)
	var b := GM.begin()
	for s in [-1.0, 1.0]:
		GM.add(b, Toon.box_mesh(Vector3(0.6, 9.0, 0.6)), GM.xf(Vector3(s * 7.5, 4.5, 0)), BM.DWOOD)
	GM.add(b, Toon.box_mesh(Vector3(16.0, 5.0, 0.5)), GM.xf(Vector3(0, 7.0, 0)), Color("3a2a4a"))
	GM.add(b, Toon.box_mesh(Vector3(16.6, 0.4, 0.7)), GM.xf(Vector3(0, 9.6, 0)), BM.ATK2)
	GM.add(b, Toon.box_mesh(Vector3(14.4, 1.0, 0.3)), GM.xf(Vector3(0, 5.6, 0.3)), Color("1d1626"))
	GM.place(n, GM.commit(b), Vector3.ZERO)
	board_title = Label3D.new()
	board_title.text = "WHO'S WINNING?"
	board_title.font_size = 150
	board_title.pixel_size = 0.01
	board_title.outline_size = 24
	board_title.modulate = Color("fff4d6")
	board_title.position = Vector3(0, 8.6, 0.32)
	n.add_child(board_title)
	board_score = Label3D.new()
	board_score.font_size = 92
	board_score.pixel_size = 0.01
	board_score.outline_size = 18
	board_score.position = Vector3(0, 7.0, 0.32)
	n.add_child(board_score)
	bar_def = Node3D.new()
	bar_def.position = Vector3(-7.2, 5.6, 0.5)
	n.add_child(bar_def)
	Toon.box(bar_def, Vector3(1.0, 0.8, 0.12), BM.DEF, Vector3(0.5, 0, 0), Vector3.ZERO, false)
	bar_atk = Node3D.new()
	bar_atk.position = Vector3(7.2, 5.6, 0.5)
	n.add_child(bar_atk)
	Toon.box(bar_atk, Vector3(1.0, 0.8, 0.12), BM.ATK, Vector3(-0.5, 0, 0), Vector3.ZERO, false)
	_board_update()


func winning() -> String:
	if absi(score_def - score_atk) <= 3:
		return "tied"
	return "Shellguard" if score_def > score_atk else "Armada"


func _board_update() -> void:
	if board_score == null:
		return
	var tot := float(maxi(1, score_def + score_atk))
	var fd := clampf(float(score_def) / tot, 0.2, 0.8)
	bar_def.scale.x = 14.4 * fd
	bar_atk.scale.x = 14.4 * (1.0 - fd)
	var w := winning()
	var tag := "NECK AND NECK!" if w == "tied" else ("SHELLGUARD AHEAD!" if w == "Shellguard" else "ARMADA AHEAD!")
	board_score.text = "Shellguard %d  -  %d Armada\n%s%s" % [score_def, score_atk, tag, ("   Wren's Wows: %d" % wows) if wows > 0 else ""]


func _folk() -> void:
	var specs := [
		["Field Marshal Pokesworth", {"species": "turtle", "shirt": BM.DEF, "pants": BM.DEF2, "hat": "captain", "hat_color": BM.DEF, "body": "chunky"}, Vector3(CANNON_P.x - 8.0, G, CANNON_P.z - 6.0), _talk_pokes, "turtle_old"],
		["Sir Honksalot the Bold", {"species": "bird", "fur": Color("fbfbf8"), "shirt": BM.ATK, "pants": BM.ATK2, "hat": "captain", "hat_color": BM.ATK2, "body": "round"}, Vector3(KNIGHT_X0 + 6.0, G, CAV_Z + 22.0), _talk_honks, "bird"],
		["Archmage Mossbeard", {"species": "turtle", "shirt": Color("4a5ad8"), "pants": Color("2a3a98"), "hat": "beanie", "hat_color": Color("4a5ad8")}, HILL_C + Vector3(6.0, HILL_H, 10.0), _talk_moss, "turtle_old"],
	]
	for s in specs:
		var npc = world._npc(self, str(s[0]), s[1], s[2], s[3])
		npcs.append(npc)
		Sfx.register_voice(str(s[0]), str(s[4]))


func _talk_pokes() -> void:
	if not Game.flag("nf_met_pokes"):
		Game.set_flag("nf_met_pokes")
		await Game.say([
			["Field Marshal Pokesworth", "Halt! Ah, the sailor from Turtlebury. Welcome to Sparklebash Fields, the biggest battle in the whole wide north!"],
			["Field Marshal Pokesworth", "Pikes up! Shields together! Feet... somewhere nearby!"],
			["Field Marshal Pokesworth", "Every afternoon the goose knights charge. Every afternoon they bounce off. It's tradition. We have a plaque."],
			["Field Marshal Pokesworth", "That's the Peace Cannon behind me. Fireworks. Give it a go, both sides LOVE it. It's the only thing we agree on."],
		])
		return
	var w := winning()
	Game.say([["Field Marshal Pokesworth", [
		"The board says it's neck and neck. The board ALWAYS says it's neck and neck. I suspect the board.",
		"Our wizards have practised the Sparkle Shield for nine years. It's mostly sparkle. Very little shield.",
		"If you see a goose on a kite, wave. They LOVE that.",
		("Shellguard ahead! Don't tell the geese. They'll only honk about it." if w == "Shellguard" else "The Armada's ahead? Nonsense. We're simply winning SLOWLY."),
	].pick_random()]])


func _talk_honks() -> void:
	if not Game.flag("nf_met_honks"):
		Game.set_flag("nf_met_honks")
		await Game.say([
			["Sir Honksalot the Bold", "HONK! Sir Honksalot the Bold, First Lance of the Armada, at your service!"],
			["Sir Honksalot the Bold", "Watch my knights charge! Watch them bounce! Watch them charge AGAIN! We never learn. It is our greatest strength."],
			["Sir Honksalot the Bold", "The pillows on our lances are regulation fluffy. Nobody gets hurt. Our pride gets a little bruised."],
		])
		return
	Game.say([["Sir Honksalot the Bold", [
		"My pony is called Biscuit. Biscuit fears nothing. Except puddles. And turtles. And loud noises.",
		"One day we'll break that shield wall. Then we'll have to think of something ELSE to do. Terrifying.",
		"CHAAAARGE! ...Sorry. Habit. I do that when I'm nervous. Or happy. Or awake.",
	].pick_random()]])


func _talk_moss() -> void:
	Game.say([["Archmage Mossbeard", [
		"Behold! The Sparkle Shield! It stops ninety percent of goose spells and one hundred percent of rain.",
		"Those kite-mages up there? Lovely birds. Terrible aim. I taught half of them.",
		"The chest behind me? Prize for anyone who climbs the hill. Most soldiers just roll down it. Wheee.",
	].pick_random()]])


# ================================================================== tests / views

## Tests: a boat-height ray line down the channel lane hits no land.
func lane_clear() -> bool:
	var space := get_world_3d().direct_space_state
	for k in 54:
		var z := -160.0 + k * 6.0
		for dx in [-12.0, 0.0, 12.0]:
			var p := to_global(Vector3(dx, 0, z))
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 80.0, p.z), Vector3(p.x, -8.0, p.z), 1)
			var hit := space.intersect_ray(q)
			if hit and hit.position.y > -0.7:
				return false
	return true


func foot_point() -> Vector3:
	return to_global(Vector3(PIKE_X + 22.0, G + 1.0, CAV_Z + 30.0))


func debug_views() -> Array:
	var c := global_position
	var out: Array = []
	out.append({"name": "NF1_field_channel", "boat": true, "pos": c + Vector3(0, 0, 150), "yaw": 0.0, "pitch": -0.06, "heading": PI})
	out.append({"name": "NF2_field_cavalry", "pos": c + Vector3(PIKE_X + 20.0, G + 0.3, CAV_Z + 26.0), "yaw": 1.03, "pitch": -0.08, "setup": func(): cav_t = 4.6})
	out.append({"name": "NF3_field_wizards", "pos": c + HILL_C + Vector3(9.0, HILL_H + 0.3, 9.0), "yaw": PI * 0.25, "pitch": 0.1})
	out.append({"name": "NF4_field_siege", "pos": c + Vector3(TOWER_X - 16.0, G + 0.3, 4.0), "yaw": -0.3, "pitch": 0.1, "setup": func(): siege_t = 17.0})
	out.append({"name": "NF5_field_night", "boat": true, "pos": c + Vector3(0, 0, 40), "yaw": -PI * 0.5 + 0.35, "pitch": 0.08, "heading": PI, "time": 22.5})
	out.append({"name": "NF6_field_duel", "pos": c + Vector3(-60.0, G + 0.3, 62.0), "yaw": PI * 0.5 - 0.15, "pitch": 0.0})
	out.append({"name": "NF7_field_board", "boat": true, "pos": c + Vector3(-20, 0, 152), "yaw": 1.0, "pitch": 0.04, "heading": PI})
	out.append({"name": "NF8_field_cannon", "pos": c + CANNON_P + Vector3(-6.0, G + 0.3, 6.0), "yaw": -PI * 0.5 - 0.6, "pitch": 0.12, "setup": fire_peace_cannon})
	return out


## Wren's interactable: the Peace Cannon (fires a firework over the channel).
class PeaceCannon extends Node3D:
	var field
	var interact_radius := 3.0
	var fired := 0

	func _ready() -> void:
		add_to_group("interactable")
		var GMi = load("res://scripts/gfx_mesh.gd")
		var BMi = load("res://scripts/battle_models.gd")
		var Ti = load("res://scripts/toon.gd")
		GMi.place(self, BMi.cannon(), Vector3.ZERO)
		var b = GMi.begin()
		for k in 5:
			GMi.add(b, Ti.cyl_mesh(0.62, 0.62, 0.2, 12), GMi.xf(Vector3(0, 0.95, 0.4 + k * 0.32), Vector3(90, 0, 0), Vector3(1.0, 1.0, 1.0)), [Color("e0453a"), Color("ffd23f"), Color("6cc24a"), Color("5fb8ff"), Color("b48cff")][k])
		GMi.place(self, GMi.commit(b), Vector3.ZERO)
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.6, 1.4, 2.6)
		cs.shape = sh
		cs.position.y = 0.7
		sb.add_child(cs)
		add_child(sb)

	func can_interact() -> bool:
		return field != null and field.cannon_cd <= 0.0

	func get_prompt() -> String:
		return "Fire!"

	func interact() -> void:
		fired += 1
		field.fire_peace_cannon()
