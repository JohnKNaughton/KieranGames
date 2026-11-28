extends Node3D
## CITADEL SHELLMONT, cell (1,-1): the Shellguard's mighty citadel on the
## Northern Front (northfront.gd). An octagonal curtain wall with eight big
## towers around the Great Stone Turtle: a keep shaped like a giant turtle
## (shell dome, crowned head over the courtyard, leg bastions). The harbour is
## east (two piers); a goose blockade galleon lies off the north and south
## shores and trades glitter broadsides with the tower cannons. Walk in
## through the east gate; a ramp inside the west wall leads up to the
## wall-walk chest. Commanders: Grand Marshal Shellington, Sergeant Slowpoke.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const BM = preload("res://scripts/battle_models.gd")
const NM = preload("res://scripts/northfront_models.gd")
const FxPool = preload("res://scripts/northfront_fx.gd")
const PropsScript = preload("res://scripts/props.gd")

const G := 2.0
const ISLE_R := 100.0
const WALL_R := 62.0
const WALL_H := 11.0
const WALL_T := 3.5
const STONE := Color("d9cdb4")
const STONE2 := Color("b9ab92")
const SHELL := Color("3a9a86")
const SHELL2 := Color("e8dcb0")
const SKIN := Color("8fd16a")
const ROOF := Color("2fa3a0")
const KEEP_C := Vector3(-6, 0, 0)
const SHIPS := [Vector3(30, 0, -134), Vector3(-26, 0, 136)]
const CHEST_ID := "nf_citadel_chest"
const DEF_COLS := [Color(0.7, 2.6, 3.0), Color(0.9, 3.0, 1.6), Color(2.4, 2.8, 3.2)]
const ATK_COLS := [Color(3.2, 1.1, 2.6), Color(3.0, 2.2, 0.7), Color(2.6, 0.9, 3.2)]

var world
var front
var fx
var active := false
var t := 0.0
var night := 0.0
var _night_cd := 0.0
var ships: Array = []
var corners: Array = []          # tower centres (local)
var drill: Array = []            # [base, phase, yaw, group]
var drill_mm: MultiMesh
var npcs: Array = []
var head: Node3D
var _cd := {}
var _anim_cd := 0.0
var _cry_cd := 3.0


func build(w, f) -> void:
	world = w
	front = f
	name = "CitadelShellmont"
	Toon.land(self, ISLE_R + 8.0, ISLE_R, -5.0, 1.0, Color("f2dc9b"), 0.0, 0.0, 56)
	Toon.land(self, ISLE_R - 4.0, ISLE_R - 8.0, 1.0, G, Color("62b04a"), 0.0, 0.0, 56)
	_walls()
	_keep()
	_harbour()
	_blockade()
	fx = FxPool.new()
	fx.name = "CitadelFx"
	add_child(fx)
	fx.setup(28, 120, 110, 3)
	fx.on_impact = _impact
	_troops()
	_folk()


func _corner(k: int) -> Vector3:
	var a := k * TAU / 8.0 + TAU / 16.0
	return Vector3(cos(a) * WALL_R, 0.0, sin(a) * WALL_R)


func _walls() -> void:
	var b := GM.begin()
	Toon.box(self, Vector3(WALL_R * 1.7, 0.08, WALL_R * 1.7), Color("cfc3a8"), Vector3(0, G + 0.04, 0), Vector3.ZERO, false)
	for k in 8:
		var a := _corner(k)
		var c := _corner((k + 1) % 8)
		corners.append(a)
		var segs: Array = [[a, c]]
		var east := k == 7     # the edge centred on +X (angles 337.5 -> 22.5)
		if east:
			var mid := (a + c) * 0.5
			var dir := (c - a).normalized()
			segs = [[a, mid - dir * 5.0], [mid + dir * 5.0, c]]
		for sg in segs:
			_wall_seg(b, sg[0], sg[1], k != 3)
		if east:
			var mid2 := (a + c) * 0.5
			GM.add(b, Toon.box_mesh(Vector3(WALL_T + 0.6, 3.4, 10.0)), GM.xf(mid2 + Vector3(0, G + WALL_H - 1.7, 0)), STONE2)
			var lbl: Label3D = Toon.sign_label(self, "CITADEL SHELLMONT", mid2 + Vector3(2.6, G + WALL_H + 2.4, 0), 130, Color("fff4d6"))
			lbl.rotation.y = PI * 0.5
	for k in 8:
		var p: Vector3 = corners[k]
		var r := 6.0
		var h := WALL_H + 7.0
		var sb := StaticBody3D.new()
		sb.position = p + Vector3(0, G + h * 0.5, 0)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
		GM.add(b, Toon.cyl_mesh(r, r * 1.1, h, 16), GM.xf(p + Vector3(0, G + h * 0.5, 0)), STONE)
		GM.add(b, Toon.cyl_mesh(r * 1.2, r * 1.1, 1.2, 16), GM.xf(p + Vector3(0, G + h + 0.4, 0)), STONE2)
		GM.add(b, Toon.cyl_mesh(0.0, r * 1.18, r * 1.9, 16), GM.xf(p + Vector3(0, G + h + 1.0 + r * 0.95, 0)), ROOF)
		GM.add(b, Toon.sphere_mesh(0.7), GM.xf(p + Vector3(0, G + h + 1.2 + r * 1.9, 0)), BM.ATK2)
		for j in 4:
			var aa := j * TAU / 4.0 + 0.3
			GM.add(b, Toon.box_mesh(Vector3(0.8, 1.3, 0.3)), GM.xf(p + Vector3(cos(aa) * r * 1.08, G + h * 0.65, sin(aa) * r * 1.08), Vector3(0, -rad_to_deg(aa) + 90, 0)), Color("3b3348"))
		if k % 2 == 0:
			Toon.wind_flag(self, p + Vector3(0, G + h + 1.0 + r * 1.9, 0), 3.4, BM.DEF, 3.0)
	# ramp up to the west wall-walk (inside), the chest waits up there
	var rx := -WALL_R * 0.924 + WALL_T * 0.5 + 1.5
	Toon.ramp(self, Vector3(rx, G, 16.0), Vector3(rx, G + WALL_H, -8.0), 3.0, STONE2, 0.6)
	# wall cannons on the north and south walls (they duel the blockade)
	for k in [1, 2, 5, 6]:
		var m: Vector3 = (_corner(k) + _corner((k + 1) % 8)) * 0.5
		GM.place(self, BM.cannon(), m * 0.99 + Vector3(0, G + WALL_H, 0), atan2(m.x, m.z))
	GM.place(self, GM.commit(b), Vector3.ZERO)
	PropsScript.chest(self, Vector3(-WALL_R * 0.924, G + WALL_H + 0.05, -14.0), CHEST_ID, {"glass": 120}, 90.0)


func _wall_seg(b: Dictionary, a: Vector3, c: Vector3, inner_lip: bool) -> void:
	var d := c - a
	var ln := d.length()
	var mid := (a + c) * 0.5
	var yaw := rad_to_deg(atan2(d.x, d.z))
	var col := StaticBody3D.new()
	col.position = mid + Vector3(0, G + WALL_H * 0.5, 0)
	col.rotation_degrees.y = yaw
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(WALL_T, WALL_H, ln)
	cs.shape = sh
	col.add_child(cs)
	add_child(col)
	GM.add(b, Toon.box_mesh(Vector3(WALL_T, WALL_H, ln)), GM.xf(mid + Vector3(0, G + WALL_H * 0.5, 0), Vector3(0, yaw, 0)), STONE)
	GM.add(b, Toon.box_mesh(Vector3(WALL_T + 0.3, 0.6, ln)), GM.xf(mid + Vector3(0, G + WALL_H - 0.25, 0), Vector3(0, yaw, 0)), STONE2)
	var n := int(ln / 2.4)
	var dir := d / ln
	var side := dir.cross(Vector3.UP)
	var outward := 1.0 if side.dot(mid) > 0.0 else -1.0
	for i in n:
		var p := a + dir * (1.2 + i * 2.4)
		GM.add(b, Toon.box_mesh(Vector3(0.6, 1.1, 1.2)), GM.xf(p + side * outward * (WALL_T * 0.5 - 0.2) + Vector3(0, G + WALL_H + 0.5, 0), Vector3(0, yaw, 0)), STONE)
		if inner_lip and i % 2 == 0:
			GM.add(b, Toon.box_mesh(Vector3(0.4, 0.7, 1.0)), GM.xf(p - side * outward * (WALL_T * 0.5 - 0.15) + Vector3(0, G + WALL_H + 0.3, 0), Vector3(0, yaw, 0)), STONE2)
	# big shell banners hanging on the outside
	if ln > 30.0:
		var bp := mid + side * outward * (WALL_T * 0.5 + 0.12) + Vector3(0, G + WALL_H - 4.5, 0)
		GM.add(b, Toon.box_mesh(Vector3(0.12, 7.0, 4.4)), GM.xf(bp, Vector3(0, yaw, 0)), BM.DEF)
		GM.add(b, Toon.sphere_mesh(1.0), GM.xf(bp + side * outward * 0.1 + Vector3(0, 0.8, 0), Vector3(0, yaw, 0), Vector3(0.2, 1.4, 1.5)), BM.DEF2)


## The Great Stone Turtle: shell dome, leg bastions, a crowned head.
func _keep() -> void:
	var b := GM.begin()
	var c := KEEP_C + Vector3(0, G, 0)
	GM.add(b, Toon.sphere_mesh(1.0, -1.0, 28, 14), GM.xf(c, Vector3.ZERO, Vector3(24.0, 17.0, 29.0)), SHELL)
	GM.add(b, Toon.cyl_mesh(25.0, 25.5, 2.2, 28), GM.xf(c + Vector3(0, 1.1, 0), Vector3.ZERO, Vector3(1.0, 1.0, 1.2)), SHELL2)
	# hex plates on the dome
	for ring in [[0.35, 6], [0.7, 9]]:
		var el: float = ring[0]
		var cnt: int = ring[1]
		for k in cnt:
			var az := k * TAU / cnt + el
			var n := Vector3(cos(az) * cos(el * 1.3), sin(el * 1.3 + 0.35), sin(az) * cos(el * 1.3)).normalized()
			var p := c + Vector3(n.x * 24.0, n.y * 17.0, n.z * 29.0)
			var bs := Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.95 else Vector3.FORWARD)
			GM.add(b, Toon.cyl_mesh(4.2, 4.6, 0.8, 6), Transform3D(bs * Basis(Vector3(1, 0, 0), PI * 0.5), p), SHELL2.darkened(0.05))
	GM.add(b, Toon.cyl_mesh(5.0, 5.4, 0.9, 6), GM.xf(c + Vector3(0, 17.0, 0)), SHELL2)
	# lookout + banner on the top
	GM.add(b, Toon.cyl_mesh(4.0, 4.4, 3.0, 12), GM.xf(c + Vector3(0, 18.5, 0)), STONE)
	for k in 8:
		var a := k * TAU / 8.0
		GM.add(b, Toon.box_mesh(Vector3(1.2, 1.0, 0.6)), GM.xf(c + Vector3(cos(a) * 4.0, 20.5, sin(a) * 4.0), Vector3(0, -rad_to_deg(a), 0)), STONE2)
	Toon.wind_flag(self, c + Vector3(0, 20.0, 0), 9.0, BM.DEF, 6.0)
	# leg bastions
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lp := c + Vector3(sx * 17.0, 0, sz * 22.0)
			GM.add(b, Toon.cyl_mesh(5.0, 6.0, 9.0, 14), GM.xf(lp + Vector3(0, 4.5, 0)), SKIN.darkened(0.08))
			for k in 3:
				GM.add(b, Toon.sphere_mesh(1.0), GM.xf(lp + Vector3(sx * 2.0 + (k - 1) * 2.0 * sz, 0.6, sz * 5.2), Vector3.ZERO, Vector3(1.2, 0.8, 1.2)), Color("f4eed8"))   # toes
	# tail (west)
	GM.add(b, Toon.cyl_mesh(0.0, 4.0, 10.0, 12), GM.xf(c + Vector3(-27.0, 3.0, 0), Vector3(0, 0, 70)), SKIN)
	GM.place(self, GM.commit(b), Vector3.ZERO)
	var sb := StaticBody3D.new()
	sb.position = c
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for j in 6:
		var el := j * (PI * 0.5) / 5.0
		for i in (16 if j < 5 else 1):
			var az := i * TAU / 16.0
			pts.append(Vector3(cos(el) * cos(az) * 24.5, sin(el) * 17.5, cos(el) * sin(az) * 29.5))
	for i in 16:
		var az2 := i * TAU / 16.0
		pts.append(Vector3(cos(az2) * 24.5, -1.0, sin(az2) * 29.5))
	sh.points = pts
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	# the head (its own node: it nods and looks about)
	head = Node3D.new()
	head.position = c + Vector3(30.0, 9.0, 0)
	add_child(head)
	var hb := GM.begin()
	GM.add(hb, Toon.cyl_mesh(5.0, 6.0, 10.0, 16), GM.xf(Vector3(-5.0, -2.0, 0), Vector3(0, 0, 70)), SKIN)
	GM.add(hb, Toon.sphere_mesh(1.0, -1.0, 20, 10), GM.xf(Vector3(2.0, 1.0, 0), Vector3.ZERO, Vector3(8.0, 6.5, 6.8)), SKIN)
	for sz in [-1.0, 1.0]:
		GM.add(hb, Toon.sphere_mesh(1.0), GM.xf(Vector3(8.2, 2.6, sz * 2.9), Vector3.ZERO, Vector3(1.3, 1.9, 1.5)), Color.WHITE)
		GM.add(hb, Toon.sphere_mesh(1.0), GM.xf(Vector3(9.25, 2.5, sz * 2.8), Vector3.ZERO, Vector3(0.55, 1.2, 0.9)), BM.INK)
		GM.add(hb, Toon.sphere_mesh(1.0), GM.xf(Vector3(9.7, 3.0, sz * 2.55), Vector3.ZERO, Vector3(0.2, 0.35, 0.3)), Color.WHITE)
		GM.add(hb, Toon.sphere_mesh(1.0), GM.xf(Vector3(7.7, -0.4, sz * 4.4), Vector3.ZERO, Vector3(0.6, 0.6, 1.0)), Color("ff9bb0"))
	GM.add(hb, Toon.box_mesh(Vector3(0.4, 0.6, 4.4)), GM.xf(Vector3(9.75, -1.0, 0), Vector3(0, 0, -20)), Color("4a7a3a"))   # smile
	# a crenellated crown with a big gold shell gem
	GM.add(hb, Toon.cyl_mesh(5.2, 5.6, 2.6, 16), GM.xf(Vector3(1.6, 7.4, 0)), STONE)
	for k in 10:
		var a := k * TAU / 10.0
		GM.add(hb, Toon.box_mesh(Vector3(1.4, 1.4, 1.0)), GM.xf(Vector3(1.6 + cos(a) * 5.0, 9.2, sin(a) * 5.0), Vector3(0, -rad_to_deg(a), 0)), STONE2)
	GM.add(hb, Toon.sphere_mesh(1.0), GM.xf(Vector3(6.6, 7.4, 0), Vector3.ZERO, Vector3(0.5, 1.2, 1.2)), BM.ATK2)
	GM.place(head, GM.commit(hb), Vector3.ZERO)
	var hs := StaticBody3D.new()
	hs.position = head.position + Vector3(2.0, 1.0, 0)
	var hcs := CollisionShape3D.new()
	var hsh := SphereShape3D.new()
	hsh.radius = 6.5
	hcs.shape = hsh
	hs.add_child(hcs)
	add_child(hs)


func _harbour() -> void:
	var b := GM.begin()
	for z in [-24.0, 24.0]:
		var col := StaticBody3D.new()
		col.position = Vector3(108.0, 1.2, z)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(28.0, 0.4, 3.6)
		cs.shape = sh
		col.add_child(cs)
		add_child(col)
		GM.add(b, Toon.box_mesh(Vector3(28.0, 0.4, 3.6)), GM.xf(Vector3(108.0, 1.2, z)), BM.WOOD)
		for k in 5:
			for s in [-1.0, 1.0]:
				GM.add(b, Toon.cyl_mesh(0.24, 0.24, 3.4, 6), GM.xf(Vector3(96.0 + k * 6.0, -0.3, z + s * 1.7)), BM.DWOOD)
	# path from the piers to the gate, lamp posts + crates
	GM.add(b, Toon.box_mesh(Vector3(36.0, 0.1, 8.0)), GM.xf(Vector3(78.0, G + 0.05, 0)), Color("cfc3a8"))
	for x in [70.0, 86.0]:
		for s in [-1.0, 1.0]:
			GM.add(b, Toon.cyl_mesh(0.15, 0.18, 4.0, 6), GM.xf(Vector3(x, G + 2.0, s * 5.0)), Color("3b3348"))
			GM.add(b, Toon.sphere_mesh(0.45), GM.xf(Vector3(x, G + 4.2, s * 5.0)), Color("fff1a8"))
	for k in 6:
		GM.add(b, Toon.box_mesh(Vector3(1.4, 1.4, 1.4)), GM.xf(Vector3(92.0 + (k % 3) * 1.5, G + 0.7 + (k / 3) * 1.4, 12.0), Vector3(0, k * 17.0, 0)), BM.WOOD.lightened(0.1))
	# a smithy outside the wall (chimney smoke)
	Toon.house(self, Vector3(80.0, G, -30.0), 8.0, 7.0, 5.0, Color("efe6d2"), ROOF, 0.0)
	Toon.chimney_smoke(self, Vector3(80.0, G + 9.0, -30.0))
	GM.place(self, GM.commit(b), Vector3.ZERO)
	# two little turtle sloops at the piers
	var sm: ArrayMesh = BM.galleon(Color("3f8f8a"), Color("fff4d6"), BM.DEF, true)
	for z in [-36.0, 36.0]:
		var n := Node3D.new()
		n.position = Vector3(118.0, 0, z)
		n.rotation.y = PI * 0.5
		add_child(n)
		GM.place(n, sm, Vector3.ZERO)
		n.set_meta("phase", randf() * TAU)
		ships.append(n)


func _blockade() -> void:
	var gm: ArrayMesh = BM.galleon(Color("6b3f8a"), Color("ffe9a8"), BM.ATK2)
	for p in SHIPS:
		var n := Node3D.new()
		n.position = p
		n.rotation.y = PI * 0.5
		add_child(n)
		GM.place(n, gm, Vector3.ZERO)
		n.set_meta("phase", randf() * TAU)
		n.set_meta("goose", true)
		var sb := StaticBody3D.new()
		sb.position = (p as Vector3) + Vector3(0, 1.0, 0)
		sb.rotation.y = PI * 0.5
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(7.0, 4.0, 20.0)
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
		ships.append(n)


func _troops() -> void:
	# drill square in the south courtyard: Sergeant Slowpoke's slowest march
	for r in 4:
		for c in 6:
			drill.append([Vector3(20.0 + c * 2.2, G, 38.0 + r * 2.2), randf() * TAU, PI * 0.5, 0])
	# archers + gunners on the walls and towers
	for k in 8:
		var a: Vector3 = corners[k]
		var bnext: Vector3 = corners[(k + 1) % 8]
		for j in 3:
			var p := a.lerp(bnext, 0.25 + j * 0.25)
			if k == 7 and j == 1:
				continue
			drill.append([p * 0.985 + Vector3(0, G + WALL_H, 0), randf() * TAU, atan2(p.x, p.z), 1])
	# townsfolk strolling the courtyard ring
	for k in 8:
		var a := k * TAU / 8.0 + 0.2
		drill.append([Vector3(cos(a) * 42.0, G, sin(a) * 42.0), randf() * TAU, a, 2])
	drill_mm = MultiMesh.new()
	drill_mm.transform_format = MultiMesh.TRANSFORM_3D
	drill_mm.mesh = BM.soldier(false)
	drill_mm.instance_count = drill.size()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = drill_mm
	mi.material_override = GM.vmat(true)
	mi.custom_aabb = AABB(Vector3(-110, -5, -110), Vector3(220, 40, 220))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_place(0.0)


func _place(_dt: float) -> void:
	var march := sin(t * 0.18) * 6.0
	for i in drill.size():
		var e: Array = drill[i]
		var p: Vector3 = e[0]
		var ph: float = e[1]
		var yaw: float = e[2]
		var grp: int = e[3]
		var hop := absf(sin(t * 3.0 + ph)) * 0.15
		if grp == 0:
			p.x += march
			yaw = PI * 0.5 if cos(t * 0.18) > 0.0 else -PI * 0.5
			hop = absf(sin(t * 2.4)) * 0.22    # all in step. very slow step.
		elif grp == 2:
			var a := ph + t * 0.05
			p = Vector3(cos(a) * 42.0, G, sin(a) * 42.0)
			yaw = -a
		var bs := Basis(Vector3.UP, yaw + sin(t * 1.5 + ph) * 0.15).scaled(Vector3(1.0 + hop * 0.2, 1.0 - hop * 0.15, 1.0 + hop * 0.2))
		drill_mm.set_instance_transform(i, Transform3D(bs, p + Vector3(0, hop, 0)))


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
	head.rotation.y = sin(t * 0.2) * 0.25
	head.rotation.z = sin(t * 0.13) * 0.05
	# tower cannons vs the blockade, and the blockade back at the walls
	for k in 4:
		var key := "c%d" % k
		_cd[key] = float(_cd.get(key, randf() * 4.0)) - delta
		if float(_cd[key]) <= 0.0:
			_cd[key] = randf_range(2.6, 4.6)
			_volley(k)
	_anim_cd -= 1.0
	if d < 220.0 or _anim_cd <= 0.0:
		_anim_cd = 3.0
		_place(delta)
	fx.glow_begin()
	fx.glow(head.position + Vector3(6.6, 7.4, 0), Color(3.0, 2.4, 0.8, 0.6 + night * 0.4), 2.2)
	fx.glow_end()
	if randf() < delta * 2.0:
		fx.puff(Vector3(80.0 + randf_range(-0.5, 0.5), G + 9.5, -30.0), Vector3(0.4, 2.5, 0), Color(0.7, 0.7, 0.72, 0.5), 2.2, 4.5)
	fx.step(delta)
	_cry_cd -= delta
	if _cry_cd <= 0.0 and Sfx.has_method("play_far"):
		_cry_cd = randf_range(6.0, 11.0)
		Sfx.play_far("turtle_cry", to_global(Vector3(30, G + WALL_H, 40)), -6.0, 180.0, 0.06)


func sleep() -> void:
	active = false
	fx.clear()


func _volley(k: int) -> void:
	var north := k % 2 == 0
	var ship: Vector3 = SHIPS[0] if north else SHIPS[1]
	if k < 2:
		# a tower cannon fires at the goose galleon (near misses mostly)
		var sk: int = ([5, 6] if north else [1, 2])[randi() % 2]
		var mp: Vector3 = (_corner(sk) + _corner((sk + 1) % 8)) * 0.5
		var from := mp * 1.03 + Vector3(0, G + WALL_H + 1.2, 0)
		var to := ship + Vector3(randf_range(-14, 14), 0, randf_range(-8, 8))
		if fx.launch(from, _safe(to), DEF_COLS[randi() % 3], 1.0, randf_range(10.0, 16.0), 1.0, "flare_d"):
			fx.flash(from, Color(3.0, 2.4, 1.2), 3.0, 0.25)
			fx.puff(from, Vector3(0, 1.2, 0), Color(0.92, 0.9, 0.95, 0.7), 1.8, 1.4)
	else:
		# broadside at the curtain wall: splats of glitter on stone
		for j in 3:
			var from2 := ship + Vector3(randf_range(-6, 6), 2.4, (4.0 if not north else -4.0) * -1.0)
			var wk := (4 + randi() % 3) if north else (randi() % 3)
			var wp: Vector3 = (corners[wk] as Vector3).lerp(corners[(wk + 1) % 8], randf_range(0.2, 0.8))
			fx.launch(from2, wp * 1.03 + Vector3(0, G + randf_range(3.0, WALL_H), 0), ATK_COLS[randi() % 3], 0.9, randf_range(6.0, 12.0), 1.1, "flare_a")
		if Sfx.has_method("play_far"):
			Sfx.play_far("cannon_far", to_global(ship), -4.0, 320.0, 0.12)


func _safe(p: Vector3, clear: float = 9.0) -> Vector3:
	var bt = Game.boat
	if bt != null and is_instance_valid(bt):
		var l: Vector3 = to_local(bt.global_position)
		var dd := Vector2(p.x - l.x, p.z - l.z)
		if dd.length() < clear:
			var dir := dd.normalized() if dd.length() > 0.1 else Vector2(1, 0)
			p.x = l.x + dir.x * clear
			p.z = l.z + dir.y * clear
	return p


func _impact(p: Vector3, c: Color, sz: float, _kind: String) -> void:
	if p.y < 0.6 and Vector2(p.x, p.z).length() > ISLE_R:
		fx.splash(p, sz)
	else:
		fx.boom(p, c, sz * 0.8, p.y)


func reveal_salvo() -> void:
	for k in 4:
		_volley(k)


# ================================================================== folk

func _folk() -> void:
	var specs := [
		["Grand Marshal Shellington", {"species": "turtle", "shirt": BM.DEF, "pants": BM.DEF2, "hat": "captain", "hat_color": BM.ATK2, "body": "chunky", "scale": 1.15}, Vector3(48.0, G, 10.0), _talk_marshal, "walrus"],
		["Sergeant Slowpoke", {"species": "turtle", "shirt": Color("e8c860"), "pants": BM.DEF, "hat": "beanie", "hat_color": BM.DEF}, Vector3(18.0, G, 32.0), _talk_slowpoke, "turtle_old"],
	]
	for s in specs:
		var npc = world._npc(self, str(s[0]), s[1], s[2], s[3])
		npcs.append(npc)
		Sfx.register_voice(str(s[0]), str(s[4]))


func _talk_marshal() -> void:
	if not Game.flag("nf_met_marshal"):
		Game.set_flag("nf_met_marshal")
		await Game.say([
			["Grand Marshal Shellington", "Welcome, sailor, to CITADEL SHELLMONT! The mightiest fortress in the whole Shellguard!"],
			["Grand Marshal Shellington", "Eight towers! Walls eleven metres thick! ...High. Eleven metres HIGH. Thick is about three. Still very thick."],
			["Grand Marshal Shellington", "And our keep is a turtle. A GIANT stone turtle. Morale went up four hundred percent when we built the face."],
			["Grand Marshal Shellington", "Somewhere on the west wall there's a chest for anyone who climbs up. Our soldiers never find it. They take the stairs very, very slowly."],
		])
		return
	Game.say([["Grand Marshal Shellington", [
		"The geese have blockaded us for sixty years. We wave at them on birthdays.",
		"Fire the left tower! No, the OTHER left. Ah. That one's a chimney. Fire it anyway.",
		"A turtle never retreats. A turtle simply goes forward very, very slowly in the other direction.",
		"Tea at four. The siege stops for tea. Even the geese bring scones.",
	].pick_random()]])


func _talk_slowpoke() -> void:
	Game.say([["Sergeant Slowpoke", [
		"LEFT... ...... ...... RIGHT. LEFT... ...... ...... RIGHT. Lovely pace, troops. Lovely.",
		"We've been marching to the gate since breakfast. We'll be there by Tuesday. Tuesday next year.",
		"Speed is for geese, sailor. Turtles have STAMINA. And snacks.",
	].pick_random()]])


func debug_views() -> Array:
	var c := global_position
	return [
		{"name": "NF9_citadel_sea", "boat": true, "pos": c + Vector3(150, 0, 40), "yaw": PI * 0.5 - 0.25, "pitch": -0.02, "heading": -PI * 0.5},
		{"name": "NF10_citadel_court", "pos": c + Vector3(30, G + 0.3, -40), "yaw": 2.4, "pitch": 0.12},
		{"name": "NF11_citadel_night", "boat": true, "pos": c + Vector3(60, 0, -125), "yaw": PI + 0.35, "pitch": 0.0, "heading": 0.0, "time": 22.5},
		{"name": "NF15_citadel_high", "boat": true, "pos": c + Vector3(125, 0, 70), "yaw": PI * 0.3, "pitch": -0.55, "heading": -PI * 0.5},
	]
