extends Node3D
## HONKHAVEN, cell (3,-1): the Honking Armada's great war-harbour on the
## Northern Front (northfront.gd). A crescent island around a harbour basin
## that opens WEST (toward Sparklebash Fields): galleons moored between two
## long piers (dock Old Rudder in the middle), a shipyard with a half-built
## galleon and a swinging crane, the Honk-House lighthouse on the north arm,
## a practice battery on the south arm lobbing flares at floating targets,
## and CASTLE HONKENSTEIN up on its plateau: a plum keep with four needle
## spires and a giant golden goose on the roof. Ramp up from the docks; the
## chest is in the castle yard. Commanders: Duchess Honkington, Quartermaster Waddles.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const BM = preload("res://scripts/battle_models.gd")
const NM = preload("res://scripts/northfront_models.gd")
const FxPool = preload("res://scripts/northfront_fx.gd")
const PropsScript = preload("res://scripts/props.gd")

const G := 2.0
const SAND := Color("f2dc9b")
const GRASS := Color("8bbf54")
const PLUM := Color("6b3f8a")
const PLUM2 := Color("a37cff")
const GOLD := Color("ffc93c")
const STONE := Color("cfc6d8")
const STONE2 := Color("a99fb8")
# [x, z, r] land discs (local)
const DISCS := [[72.0, 0.0, 80.0], [10.0, -88.0, 38.0], [-46.0, -80.0, 26.0], [10.0, 88.0, 38.0], [-46.0, 80.0, 26.0]]
const PLAT_C := Vector3(92, 0, 0)
const PLAT_R := 30.0
const PLAT_H := 12.0
const PIER_Z := [-12.0, 12.0]
const MOOR := [Vector3(-28, 0, -32), Vector3(-28, 0, 32)]
const TARGETS := [Vector3(-112, 0, 58), Vector3(-126, 0, 92), Vector3(-104, 0, 122)]
const BATTERY := Vector3(-46, 0, 80)
const LIGHT := Vector3(-46, 0, -80)
const CHEST_ID := "nf_harbour_chest"
const ATK_COLS := [Color(3.2, 1.1, 2.6), Color(3.0, 2.2, 0.7), Color(2.6, 0.9, 3.2)]

var world
var front
var fx
var active := false
var t := 0.0
var night := 0.0
var _night_cd := 0.0
var ships: Array = []
var targets: Array = []
var crane: Node3D
var geese: Array = []
var goose_mm: MultiMesh
var npcs: Array = []
var target_hits := 0
var _cd := 2.0
var _anim_cd := 0.0
var _cry_cd := 4.0


func build(w, f) -> void:
	world = w
	front = f
	name = "Honkhaven"
	var i := 0
	for d in DISCS:
		var r: float = d[2]
		Toon.land(self, r + 8.0, r, -5.0, 1.0, SAND, float(d[0]), float(d[1]), 44)
		Toon.land(self, r - 4.0, r - 8.0, 1.0, G, GRASS if i % 2 == 0 else GRASS.lightened(0.08), float(d[0]), float(d[1]), 44)
		i += 1
	_docks()
	_castle()
	_yard()
	_arms()
	fx = FxPool.new()
	fx.name = "HarbourFx"
	add_child(fx)
	fx.setup(24, 100, 90, 4)
	fx.on_impact = _impact
	_troops()
	_folk()


func _docks() -> void:
	var b := GM.begin()
	for z in PIER_Z:
		var col := StaticBody3D.new()
		col.position = Vector3(-22.0, 1.2, z)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(32.0, 0.4, 3.6)
		cs.shape = sh
		col.add_child(cs)
		add_child(col)
		GM.add(b, Toon.box_mesh(Vector3(32.0, 0.4, 3.6)), GM.xf(Vector3(-22.0, 1.2, z)), BM.WOOD)
		for k in 6:
			for s in [-1.0, 1.0]:
				GM.add(b, Toon.cyl_mesh(0.24, 0.24, 3.4, 6), GM.xf(Vector3(-36.0 + k * 6.0, -0.3, z + s * 1.7)), BM.DWOOD)
		for k in 3:
			GM.add(b, Toon.cyl_mesh(0.3, 0.35, 1.0, 8), GM.xf(Vector3(-34.0 + k * 10.0, 1.9, z + signf(z) * 1.4)), Color("3b3348"))   # bollards
	# quay along the basin, crates, barrels, a big HONKHAVEN sign
	GM.add(b, Toon.box_mesh(Vector3(10.0, 0.12, 60.0)), GM.xf(Vector3(0.0, G + 0.06, 0)), Color("cfc3a8"))
	for k in 8:
		GM.add(b, Toon.box_mesh(Vector3(1.4, 1.4, 1.4)), GM.xf(Vector3(4.0 + (k % 2) * 1.5, G + 0.7 + (k / 4) * 1.4, -26.0 + (k % 4) * 1.6), Vector3(0, k * 23.0, 0)), BM.WOOD.lightened(0.1))
		GM.add(b, Toon.cyl_mesh(0.55, 0.6, 1.2, 10), GM.xf(Vector3(4.0 + (k % 3) * 1.3, G + 0.6, 24.0 + (k % 4) * 1.4)), Color("8a5a2b"))
	GM.place(self, GM.commit(b), Vector3.ZERO)
	var lbl: Label3D = Toon.sign_label(self, "HONKHAVEN", Vector3(6.0, G + 6.5, 0), 180, Color("ffe9a8"))
	lbl.rotation.y = -PI * 0.5
	var gm: ArrayMesh = BM.galleon(PLUM, Color("ffe9a8"), GOLD)
	for p in MOOR:
		var n := Node3D.new()
		n.position = p
		n.rotation.y = -PI * 0.5        # bows out to sea (west)
		add_child(n)
		GM.place(n, gm, Vector3.ZERO)
		n.set_meta("phase", randf() * TAU)
		var sb := StaticBody3D.new()
		sb.position = (p as Vector3) + Vector3(0, 1.0, 0)
		sb.rotation.y = PI * 0.5
		var cs2 := CollisionShape3D.new()
		var sh2 := BoxShape3D.new()
		sh2.size = Vector3(7.0, 4.0, 20.0)
		cs2.shape = sh2
		sb.add_child(cs2)
		add_child(sb)
		ships.append(n)


func _castle() -> void:
	Toon.land(self, PLAT_R + 12.0, PLAT_R, G - 0.2, G + PLAT_H, Color("9a93a0"), PLAT_C.x, PLAT_C.z, 32)
	var top := G + PLAT_H
	var b := GM.begin()
	# ramp from the quay up the west face
	Toon.ramp(self, Vector3(PLAT_C.x - PLAT_R - 28.0, G, 20.0), Vector3(PLAT_C.x - PLAT_R + 2.0, top, 20.0), 4.0, STONE2, 0.7)
	# low curtain on the plateau rim with a gap where the ramp arrives
	for k in 20:
		var a0 := k * TAU / 20.0
		var a1 := (k + 1) * TAU / 20.0
		var mid := (a0 + a1) * 0.5
		var p := PLAT_C + Vector3(cos(mid) * (PLAT_R - 1.5), 0, sin(mid) * (PLAT_R - 1.5))
		if absf(p.z - 20.0) < 6.0 and p.x < PLAT_C.x:
			continue
		var ln := 2.0 * (PLAT_R - 1.5) * sin(PI / 20.0)
		var yaw := rad_to_deg(-mid) + 90.0
		GM.add(b, Toon.box_mesh(Vector3(ln + 0.3, 2.4, 1.2)), GM.xf(p + Vector3(0, top + 1.2, 0), Vector3(0, yaw, 0)), STONE)
		GM.add(b, Toon.box_mesh(Vector3(1.0, 0.9, 1.3)), GM.xf(p + Vector3(0, top + 2.8, 0), Vector3(0, yaw, 0)), STONE2)
		var col := StaticBody3D.new()
		col.position = p + Vector3(0, top + 1.2, 0)
		col.rotation_degrees.y = yaw
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(ln + 0.3, 2.4, 1.2)
		cs.shape = sh
		col.add_child(cs)
		add_child(col)
	# the keep
	var kc := PLAT_C + Vector3(8, top, 0)
	var kh := 20.0
	GM.add(b, Toon.box_mesh(Vector3(18.0, kh, 18.0)), GM.xf(kc + Vector3(0, kh * 0.5, 0)), PLUM)
	GM.add(b, Toon.box_mesh(Vector3(19.0, 1.2, 19.0)), GM.xf(kc + Vector3(0, kh + 0.6, 0)), GOLD)
	for k in 8:
		for s in [-1.0, 1.0]:
			GM.add(b, Toon.box_mesh(Vector3(1.2, 1.4, 1.0)), GM.xf(kc + Vector3(-8.4 + k * 2.4, kh + 1.9, s * 9.0)), PLUM.lightened(0.1))
			GM.add(b, Toon.box_mesh(Vector3(1.0, 1.4, 1.2)), GM.xf(kc + Vector3(s * 9.0, kh + 1.9, -8.4 + k * 2.4)), PLUM.lightened(0.1))
	# windows + a huge goose banner on the west face
	for r in 3:
		for c in 3:
			GM.add(b, Toon.box_mesh(Vector3(0.2, 2.0, 1.4)), GM.xf(kc + Vector3(-9.05, 4.0 + r * 5.0, -5.0 + c * 5.0)), Color("ffe9a8"))
	GM.add(b, Toon.box_mesh(Vector3(0.2, 12.0, 5.0)), GM.xf(kc + Vector3(-9.2, 11.0, 0)), GOLD)
	GM.add(b, Toon.sphere_mesh(1.0), GM.xf(kc + Vector3(-9.35, 12.5, 0), Vector3.ZERO, Vector3(0.2, 2.0, 1.8)), Color("fbfbf8"))
	GM.add(b, Toon.sphere_mesh(1.0), GM.xf(kc + Vector3(-9.4, 11.6, 1.6), Vector3.ZERO, Vector3(0.2, 0.4, 0.9)), Color("ff9a2e"))
	# four needle spires
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var sp := kc + Vector3(sx * 9.5, 0, sz * 9.5)
			GM.add(b, Toon.cyl_mesh(2.6, 3.0, kh + 8.0, 12), GM.xf(sp + Vector3(0, (kh + 8.0) * 0.5, 0)), STONE)
			GM.add(b, Toon.cyl_mesh(3.3, 3.0, 1.0, 12), GM.xf(sp + Vector3(0, kh + 8.5, 0)), GOLD)
			GM.add(b, Toon.cyl_mesh(0.0, 3.3, 13.0, 12), GM.xf(sp + Vector3(0, kh + 15.5, 0)), PLUM2)
			GM.add(b, Toon.sphere_mesh(0.8), GM.xf(sp + Vector3(0, kh + 22.4, 0)), GOLD)
			var sb := StaticBody3D.new()
			sb.position = sp + Vector3(0, (kh + 8.0) * 0.5, 0)
			var scs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 2.9
			cyl.height = kh + 8.0
			scs.shape = cyl
			sb.add_child(scs)
			add_child(sb)
	# THE GOLDEN GOOSE (roof statue)
	var gp := kc + Vector3(0, kh + 1.2, 0)
	GM.add(b, Toon.sphere_mesh(1.0, -1.0, 18, 9), GM.xf(gp + Vector3(0, 3.2, 0), Vector3.ZERO, Vector3(4.2, 3.2, 3.0)), GOLD)
	GM.add(b, Toon.cyl_mesh(0.9, 1.3, 5.0, 10), GM.xf(gp + Vector3(-2.8, 6.4, 0), Vector3(0, 0, -25)), GOLD)
	GM.add(b, Toon.sphere_mesh(1.0, -1.0, 14, 7), GM.xf(gp + Vector3(-4.2, 9.2, 0), Vector3.ZERO, Vector3(1.6, 1.5, 1.5)), GOLD)
	GM.add(b, Toon.sphere_mesh(1.0), GM.xf(gp + Vector3(-6.0, 8.9, 0), Vector3.ZERO, Vector3(1.0, 0.45, 0.6)), Color("ff9a2e"))
	for sz in [-1.0, 1.0]:
		GM.add(b, Toon.sphere_mesh(1.0), GM.xf(gp + Vector3(-5.1, 9.7, sz * 0.9), Vector3.ZERO, Vector3(0.25, 0.35, 0.2)), BM.INK)
		GM.add(b, Toon.sphere_mesh(1.0), GM.xf(gp + Vector3(0.5, 4.2, sz * 2.6), Vector3(sz * 15.0, 0, 0), Vector3(3.0, 1.6, 0.6)), GOLD.darkened(0.08))   # wings
	GM.add(b, Toon.box_mesh(Vector3(2.4, 2.4, 2.4)), GM.xf(gp + Vector3(0, 0.6, 0)), GOLD.darkened(0.15))
	GM.place(self, GM.commit(b), Vector3.ZERO)
	var ksb := StaticBody3D.new()
	ksb.position = kc + Vector3(0, kh * 0.5, 0)
	var kcs := CollisionShape3D.new()
	var ksh := BoxShape3D.new()
	ksh.size = Vector3(18.0, kh, 18.0)
	kcs.shape = ksh
	ksb.add_child(kcs)
	add_child(ksb)
	Toon.wind_flag(self, kc + Vector3(-9.5, kh + 22.0, -9.5), 4.0, PLUM, 4.0)
	Toon.wind_flag(self, kc + Vector3(-9.5, kh + 22.0, 9.5), 4.0, GOLD, 4.0)
	PropsScript.chest(self, PLAT_C + Vector3(-12.0, top + 0.05, -14.0), CHEST_ID, {"glass": 120}, 180.0)
	PropsScript.signpost(self, PLAT_C + Vector3(-18.0, top + 0.05, 14.0), "Castle Honkenstein", ["Seat of the Honking Armada.", "Please wipe your feet. Webbed or otherwise."], -90)


func _yard() -> void:
	var b := GM.begin()
	# drydock: stone basin edges + scaffold around a half-built galleon
	var dc := Vector3(40, 0, 52)
	for s in [-1.0, 1.0]:
		GM.add(b, Toon.box_mesh(Vector3(26.0, 1.2, 1.6)), GM.xf(dc + Vector3(0, G + 0.6, s * 6.0)), STONE2)
	for k in 6:
		for s in [-1.0, 1.0]:
			GM.add(b, Toon.box_mesh(Vector3(0.25, 7.0, 0.25)), GM.xf(dc + Vector3(-11.0 + k * 4.4, G + 3.5, s * 5.0)), BM.WOOD)
		GM.add(b, Toon.box_mesh(Vector3(0.25, 0.25, 10.0)), GM.xf(dc + Vector3(-11.0 + k * 4.4, G + 6.8, 0)), BM.WOOD)
	GM.place(self, BM.galleon(PLUM.lightened(0.15), Color("ffe9a8"), GOLD, false, 1), dc + Vector3(0, G - 0.6, 0), PI * 0.5)
	# barracks tents north
	for k in 5:
		GM.place(self, NM.tent([PLUM, GOLD][k % 2], [GOLD, PLUM][k % 2]), Vector3(48.0 + k * 9.0, G, -46.0 - (k % 2) * 8.0), k * 0.7)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	# the crane: its own node (the arm swings)
	crane = Node3D.new()
	crane.position = dc + Vector3(14.0, G, -9.0)
	add_child(crane)
	var cb := GM.begin()
	GM.add(cb, Toon.box_mesh(Vector3(1.0, 14.0, 1.0)), GM.xf(Vector3(0, 7.0, 0)), BM.WOOD)
	GM.add(cb, Toon.box_mesh(Vector3(0.8, 0.8, 16.0)), GM.xf(Vector3(0, 13.5, 5.0)), BM.WOOD.lightened(0.1))
	GM.add(cb, Toon.box_mesh(Vector3(0.1, 6.0, 0.1)), GM.xf(Vector3(0, 10.5, 12.0)), Color("3b3348"))
	GM.add(cb, Toon.box_mesh(Vector3(2.0, 1.6, 2.0)), GM.xf(Vector3(0, 7.2, 12.0)), BM.WOOD)
	GM.add(cb, Toon.box_mesh(Vector3(2.0, 2.0, 2.0)), GM.xf(Vector3(0, 13.0, -3.0)), PLUM)
	GM.place(crane, GM.commit(cb), Vector3.ZERO)
	Toon.chimney_smoke(self, Vector3(70.0, G + 6.0, 40.0))
	Toon.house(self, Vector3(70.0, G, 40.0), 9.0, 7.0, 5.0, Color("efe6d2"), PLUM, 0.3)


func _arms() -> void:
	var b := GM.begin()
	# the Honk-House: a lighthouse with a goose-head lantern
	GM.add(b, Toon.cyl_mesh(3.2, 4.2, 20.0, 14), GM.xf(LIGHT + Vector3(0, G + 10.0, 0)), Color("fbfbf8"))
	for k in 3:
		GM.add(b, Toon.cyl_mesh(4.0 - k * 0.3, 4.05 - k * 0.3, 1.6, 14), GM.xf(LIGHT + Vector3(0, G + 4.0 + k * 6.0, 0)), PLUM)
	GM.add(b, Toon.cyl_mesh(3.6, 3.6, 0.6, 14), GM.xf(LIGHT + Vector3(0, G + 20.3, 0)), GOLD)
	GM.add(b, Toon.cyl_mesh(0.0, 3.6, 4.0, 14), GM.xf(LIGHT + Vector3(0, G + 25.0, 0)), PLUM2)
	var sb := StaticBody3D.new()
	sb.position = LIGHT + Vector3(0, G + 10.0, 0)
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 4.0
	cyl.height = 20.0
	cs.shape = cyl
	sb.add_child(cs)
	add_child(sb)
	# the practice battery on the south arm
	var cm: ArrayMesh = BM.cannon()
	for k in 3:
		GM.place(self, cm, BATTERY + Vector3(-6.0 + k * 6.0, G, 4.0), -PI * 0.5 - 0.4)
	GM.add(b, Toon.box_mesh(Vector3(20.0, 1.0, 1.0)), GM.xf(BATTERY + Vector3(0, G + 0.5, 0)), STONE2)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	Toon.wind_flag(self, BATTERY + Vector3(8.0, G, -4.0), 6.0, PLUM, 3.0)
	var tm: ArrayMesh = NM.target_raft()
	for p in TARGETS:
		var n := Node3D.new()
		n.position = p
		n.rotation.y = PI * 0.5 - 0.4
		add_child(n)
		GM.place(n, tm, Vector3.ZERO)
		n.set_meta("phase", randf() * TAU)
		targets.append(n)


func _troops() -> void:
	for r in 3:
		for c in 6:
			geese.append([Vector3(52.0 + c * 2.2, G, -28.0 + r * 2.2), randf() * TAU, 0.0, 0])   # drill
	for k in 6:
		geese.append([Vector3(2.0, G, -20.0 + k * 8.0), randf() * TAU, -PI * 0.5, 1])           # dock workers
	for k in 3:
		geese.append([BATTERY + Vector3(-6.0 + k * 6.0, G, 6.5), randf() * TAU, -PI * 0.5, 2])   # gunners
	for p in MOOR:
		for k in 3:
			geese.append([(p as Vector3) + Vector3(-4.0 + k * 4.0, 2.6, 0), randf() * TAU, PI, 3])
	for k in 6:
		geese.append([PLAT_C + Vector3(-18.0, G + PLAT_H, -10.0 + k * 4.0), randf() * TAU, -PI * 0.5, 4])   # castle guard
	goose_mm = MultiMesh.new()
	goose_mm.transform_format = MultiMesh.TRANSFORM_3D
	goose_mm.mesh = BM.soldier(true)
	goose_mm.instance_count = geese.size()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = goose_mm
	mi.material_override = GM.vmat(true)
	mi.custom_aabb = AABB(Vector3(-150, -5, -150), Vector3(300, 60, 300))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_place()


func _place() -> void:
	for i in geese.size():
		var e: Array = geese[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var yaw: float = e[2]
		var grp: int = e[3]
		var hop := absf(sin(t * 5.0 + ph)) * 0.25
		if grp == 0:
			var u := fmod(t * 0.1, 2.0)
			p.z += (u if u < 1.0 else 2.0 - u) * 14.0
			yaw = 0.0 if u < 1.0 else PI
			hop = absf(sin(t * 6.0)) * 0.3
		elif grp == 1:
			p.x += sin(t * 0.4 + ph) * 2.0
			yaw = -PI * 0.5 + sin(t * 0.4 + ph) * 1.2
		elif grp == 3:
			p.y += ships[0].position.y if p.z < 0.0 else ships[1].position.y
		var bs := Basis(Vector3.UP, yaw + sin(t * 2.0 + ph) * 0.2).scaled(Vector3(1.0 + hop * 0.2, 1.0 - hop * 0.15, 1.0 + hop * 0.2))
		goose_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, hop, 0)))


# ================================================================== tick

func tick(delta: float, d: float = 0.0) -> void:
	active = true
	t += delta
	_night_cd -= delta
	if _night_cd <= 0.0:
		_night_cd = 1.0
		if Game.main and "sky_mat" in Game.main and Game.main.sky_mat:
			night = clampf(float(Game.main.sky_mat.get_shader_parameter("night")), 0.0, 1.0)
		fx.night = night
	for s in ships:
		var ph: float = s.get_meta("phase")
		s.position.y = sin(t * 0.9 + ph) * 0.3 - 0.2
		s.rotation.z = sin(t * 0.7 + ph) * 0.035
	for n in targets:
		var ph2: float = n.get_meta("phase")
		n.position.y = sin(t * 1.1 + ph2) * 0.3
		n.rotation.x = sin(t * 0.8 + ph2) * 0.06
	crane.rotation.y = sin(t * 0.15) * 0.9
	_cd -= delta
	if _cd <= 0.0:
		_cd = randf_range(2.2, 3.8)
		_battery()
	_anim_cd -= 1.0
	if d < 220.0 or _anim_cd <= 0.0:
		_anim_cd = 3.0
		_place()
	fx.glow_begin()
	var beam := 0.7 + 0.3 * sin(t * 2.0)
	fx.glow(LIGHT + Vector3(0, G + 22.0, 0), Color(3.0, 2.4, 0.9, 0.5 + night * 0.5), (4.0 + night * 5.0) * beam)
	fx.glow(PLAT_C + Vector3(8.0, G + PLAT_H + 31.0, 0), Color(3.0, 2.6, 1.0, 0.3 + night * 0.5), 3.0 + night * 3.0)
	fx.glow_end()
	fx.step(delta)
	_cry_cd -= delta
	if _cry_cd <= 0.0 and Sfx.has_method("play_far"):
		_cry_cd = randf_range(6.0, 11.0)
		Sfx.play_far("goose_chant", to_global(Vector3(58, G, -24)), -6.0, 180.0, 0.06)


func sleep() -> void:
	active = false
	fx.clear()


func _battery() -> void:
	var k := randi() % 3
	var from := BATTERY + Vector3(-6.0 + k * 6.0 - 1.5, G + 1.4, 3.0)
	var tg: Node3D = targets[randi() % targets.size()]
	var to := tg.position + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))
	var bt = Game.boat
	if bt != null and is_instance_valid(bt):
		var l: Vector3 = to_local(bt.global_position)
		if Vector2(to.x - l.x, to.z - l.z).length() < 10.0:
			return    # never lob one at Old Rudder: skip this shot
	if fx.launch(from, to, ATK_COLS[randi() % 3], 1.0, randf_range(10.0, 16.0), 1.0, "flare_a"):
		fx.flash(from, Color(3.0, 2.4, 1.2), 3.0, 0.25)
		fx.puff(from, Vector3(-1.0, 1.2, 0), Color(0.92, 0.9, 0.95, 0.7), 1.8, 1.4)
		if Sfx.has_method("play_far"):
			Sfx.play_far("cannon_far", to_global(from), -6.0, 300.0, 0.12)


func _impact(p: Vector3, c: Color, sz: float, _kind: String) -> void:
	for n in targets:
		if Vector2(p.x - n.position.x, p.z - n.position.z).length() < 2.6:
			target_hits += 1
			fx.boom(n.position + Vector3(0, 2.4, 0), Color(3.0, 2.8, 1.0), 1.0, 0.3)
			return
	fx.splash(p, sz)


func reveal_salvo() -> void:
	for k in 3:
		_battery()


# ================================================================== folk

func _folk() -> void:
	var specs := [
		["Duchess Honkington", {"species": "bird", "fur": Color("fbfbf8"), "shirt": PLUM, "pants": GOLD, "hat": "captain", "hat_color": GOLD, "body": "round", "scale": 1.15}, PLAT_C + Vector3(-14.0, G + PLAT_H, 0.0), _talk_duchess, "pig"],
		["Quartermaster Waddles", {"species": "bird", "fur": Color("fbfbf8"), "shirt": Color("e8c860"), "pants": PLUM, "hat": "bandana", "hat_color": PLUM, "apron": Color("efe6d2")}, Vector3(1.0, G, 2.0), _talk_waddles, "bird"],
	]
	for s in specs:
		var npc = world._npc(self, str(s[0]), s[1], s[2], s[3])
		npcs.append(npc)
		Sfx.register_voice(str(s[0]), str(s[4]))


func _talk_duchess() -> void:
	if not Game.flag("nf_met_duchess"):
		Game.set_flag("nf_met_duchess")
		await Game.say([
			["Duchess Honkington", "HONK. I mean: GREETINGS. I am Duchess Honkington, Warlord of the Honking Armada, Keeper of the Golden Goose!"],
			["Duchess Honkington", "You like my castle? Four spires. One goose. The goose is solid gold. Well. Gold PAINT. On a lot of bread."],
			["Duchess Honkington", "The turtles across the water have a castle shaped like a turtle. HONESTLY. So vain."],
			["Duchess Honkington", "There's a chest in my yard for brave sailors. Take it. A Duchess is generous. Also it's in the way."],
		])
		return
	Game.say([["Duchess Honkington", [
		"Our fleet is the mightiest on the sea. Mostly because we keep it in the harbour. Where it's SAFE.",
		"The Honk-House guides our ships home at night. Also moths. So many moths.",
		"One day the Armada will win the Great Bench. On that day... I shall SIT.",
		"Don't tell Admiral Gooseberry, but I think the turtles are rather charming.",
	].pick_random()]])


func _talk_waddles() -> void:
	Game.say([["Quartermaster Waddles", [
		"Glitter in, glitter out! Forty barrels a day! We're running out of SPARKLE, sailor.",
		"That half-built ship in the drydock? Twelve years. We keep adding cannons. It may never float.",
		"Dock in the middle, between the piers. Mind the moored ships, they're very sensitive.",
	].pick_random()]])


func debug_views() -> Array:
	var c := global_position
	return [
		{"name": "NF12_harbour_mouth", "boat": true, "pos": c + Vector3(-120, 0, 0), "yaw": -PI * 0.5 + 0.1, "pitch": 0.0, "heading": PI * 0.5},
		{"name": "NF13_harbour_castle", "pos": c + PLAT_C + Vector3(-22.0, G + PLAT_H + 0.3, 10.0), "yaw": -PI * 0.5 - 0.3, "pitch": 0.35},
		{"name": "NF14_harbour_night", "boat": true, "pos": c + Vector3(-90, 0, 70), "yaw": -PI * 0.5 - 0.6, "pitch": 0.04, "heading": PI * 0.5, "time": 22.0},
	]
