extends RefCounted
## Windmere's walled SPIRAL CITY (geometry only). windmere.gd builds one of
## these, calls build(wm) and reads the named spots back (spot()).
##
## Layout (local to the Windmere node, +x east, +z south). The city is centred
## on CC (a little north-west of the island centre) and climbs in four tiers,
## each ringed by a wall; a road spirals up through one gate per tier:
##   T1 Market Ward   r 62..84  ground level (on a low stone plinth). Gull
##                   Square, Kettle's, the Salty Gull, stalls. Harbour Gate (W)
##                   and Meadow Gate (SE, road to the stables).
##   T2 Hearth Ward   r 40..62  +5 m. Houses, workshops, gardens, the windmill.
##                   Hearth Gate (N).
##   T3 Lantern Ward  r 20..40  +10 m. Museum, library, observatory, the cannon.
##                   Lantern Gate (ESE).
##   T4 Summit        r < 20    +15 m. The cathedral of Saint Zephyr + its bell
##                   tower (zip line down to the harbour). Cathedral Gate (W).
## Outside the walls: the harbour quay + docks (W), farms (E), stables, paddock
## and riding loop (SE), orchard (S).
##
## Perf: everything static is emitted straight into vertex-coloured chunk
## meshes (GfxMesh._bake_key / _bake_emit: same size classes, grid chunks, draw
## distances and auto-LOD as GfxMesh.bake), with plain box / cylinder colliders.
## Windows are one MultiMesh (shared night-glow material), stained glass one
## mesh with one material.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const G := 2.2
const CC := Vector3(-12, 0, -14)
## [rim radius, top height] per tier (T1 is the market plinth)
const TIERS := [[86.0, G + 0.35], [62.0, G + 5.0], [40.0, G + 10.0], [20.0, G + 15.0]]
const R_WALL := 84.0
const WALL_H := 7.0
## gate angle (deg) of the ramp up INTO tier k (k = 1..3), ramp lengths
const GATE_A := [168.0, 260.0, 40.0, 180.0]
const RAMP_L := [0.0, 24.0, 22.0, 20.0]
const MEADOW_A := 60.0
const RAMP_W := 4.6

const STONE := Color("cdbf9f")
const STONE_D := Color("a8987a")
const PAVE := Color("e6dcc6")
const ROAD := Color("cbb894")
const TIMBER := Color("6b4423")
const WALLS := [Color("fbf3e0"), Color("f2e1c4"), Color("f6d9b8"), Color("e8dcc4"), Color("fde7d2"), Color("e6efe0"), Color("f4e4f0"), Color("fff2c9")]
const ROOFS := [Color("e0453a"), Color("3f6fd9"), Color("4fa83d"), Color("f28a1e"), Color("8e5bb5"), Color("d94848"), Color("2b6b8a"), Color("c8642a")]
const BANNERS := [Color("e0453a"), Color("3f6fd9"), Color("ffd23f"), Color("4fa83d"), Color("8e5bb5")]


class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()


var wm: Node3D
var root: Node3D            # holds the chunk meshes (so windmere's bake_direct skips them)
var groups := {}            # bake key -> Buf
var units := {}             # unit primitive arrays
var shapes := {}            # convex collider cache (same size -> same shape)
var body: StaticBody3D      # current collider body
var windows: Array = []     # Transform3D of window panes (one MultiMesh)
var glass := Buf.new()      # stained glass (one unshaded vertex-colour mesh)
var glass_mat: StandardMaterial3D
var reserved: Array = []    # [Vector3 local, radius]: keep houses away
var spots := {}             # name -> Vector3 (local)
var bells: Node3D
var bell_parts: Array = []
var rng := RandomNumberGenerator.new()
var pieces := 0
var parkour                 # windmere_parkour.gd (rooftops, bridges, bouncers)


# ====================================================================== helpers

static func pol(r: float, deg: float, y: float = 0.0) -> Vector3:
	var a := deg_to_rad(deg)
	return CC + Vector3(cos(a) * r, y, sin(a) * r)


## Ramp centre line radius: its inner edge sits flush on the tier's rim.
static func ramp_re(k: int) -> float:
	return rim(k) + RAMP_W * 0.5


static func top_y(k: int) -> float:
	return float(TIERS[k][1])


static func rim(k: int) -> float:
	return float(TIERS[k][0])


## Ground height of the city at a local point (outside the plinth: G).
static func ground_at(p: Vector3) -> float:
	var r := Vector2(p.x - CC.x, p.z - CC.z).length()
	for k in range(3, -1, -1):
		if r <= rim(k):
			return top_y(k)
	return G


static func yaw_to_cc(p: Vector3) -> float:
	var d := CC - p
	return atan2(d.x, d.z)


func _u(key: String) -> Array:
	if units.has(key):
		return units[key]
	var p := key.split("|")
	var m: PrimitiveMesh
	match p[0]:
		"B":
			m = BoxMesh.new()
		"P":
			m = PrismMesh.new()
		"S":
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = int(p[1])
			sm.rings = int(p[1]) / 2
			m = sm
		_:
			var cm := CylinderMesh.new()
			cm.top_radius = float(p[1])
			cm.bottom_radius = float(p[2])
			cm.height = 1.0
			cm.radial_segments = int(p[3])
			cm.rings = 0
			m = cm
	var arr := m.get_mesh_arrays()
	units[key] = arr
	return arr


## Same size classes / draw distances as GfxMesh.bake, but bigger chunk cells
## for the big classes (the city is one dense lump: fewer, larger chunks).
const CELLS := [24.0, 40.0, 64.0, 96.0]


func _buf_for(ink: bool, r: float, at: Vector3) -> Buf:
	var k := 0
	while k < 3 and r >= float(GM.BAKE_CLASSES[k][0]):
		k += 1
	var cs: float = CELLS[k]
	var key := "%s|%d|%d|%d" % ["I" if ink else "N", k, floori(at.x / cs), floori(at.z / cs)]
	var b = groups.get(key)
	if b == null:
		b = Buf.new()
		groups[key] = b
	return b


func _emit(b: Buf, arr: Array, xf: Transform3D, col: Color) -> void:
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var base := b.v.size()
	var nv := verts.size()
	b.v.append_array(xf * verts)
	var tn: PackedVector3Array = Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO) * norms
	for k in nv:
		tn[k] = tn[k].normalized()
	b.n.append_array(tn)
	var cs := PackedColorArray()
	cs.resize(nv)
	cs.fill(col)
	b.c.append_array(cs)
	var ni := idx.size()
	var at := b.i.size()
	b.i.resize(at + ni)
	for k in ni:
		b.i[at + k] = idx[k] + base
	pieces += 1


## vr >= 0: the draw distance wanted (m), mapped onto the bake size classes
## (<= 45 m, <= 95 m, <= 210 m, always); vr < 0: size from the transform.
func _piece(key: String, xf: Transform3D, col: Color, ink: bool, vr: float) -> void:
	var r := 0.5 * sqrt(xf.basis.x.length_squared() + xf.basis.y.length_squared() + xf.basis.z.length_squared())
	if vr >= 0.0:
		r = 0.5 if vr <= 45.0 else (1.5 if vr <= 95.0 else (3.0 if vr <= 210.0 else 10.0))
	_emit(_buf_for(ink, r, xf.origin), _u(key), xf, col)


static func _basis(rot: Vector3) -> Basis:
	return Basis.from_euler(rot * (PI / 180.0))


func _shape(sh: Shape3D, xf: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = sh
	cs.transform = xf
	body.add_child(cs)


## Collider bodies are filled OUT of the tree and added in finish(): adding
## shapes to a live body rebuilds its physics compound every time (slow boot).
var pending_bodies: Array = []


func new_body(nm: String) -> StaticBody3D:
	body = StaticBody3D.new()
	body.name = nm
	pending_bodies.append(body)
	return body


## Box (size s) at pos, rotation in degrees (YXZ like a node).
func bx(s: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, ink: bool = true, collide: bool = false, vr: float = -1.0) -> void:
	bxb(s, pos, _basis(rot), col, ink, collide, vr)


func bxb(s: Vector3, pos: Vector3, bs: Basis, col: Color, ink: bool = true, collide: bool = false, vr: float = -1.0) -> void:
	_piece("B", Transform3D(bs * Basis.from_scale(s), pos), col, ink, vr)
	if collide:
		var sh := BoxShape3D.new()
		sh.size = s
		_shape(sh, Transform3D(bs, pos))


## Cylinder / cone (top, bottom radius, height h) centred at pos.
func cy(top: float, bot: float, h: float, pos: Vector3, col: Color, seg: int = 12, rot: Vector3 = Vector3.ZERO, ink: bool = true, collide: bool = false, vr: float = -1.0) -> void:
	var base := maxf(top, bot)
	var key := "C|%.3f|%.3f|%d" % [top / base, bot / base, seg]
	var bs := _basis(rot)
	_piece(key, Transform3D(bs * Basis.from_scale(Vector3(base * 2.0, h, base * 2.0)) * Basis.from_scale(Vector3(0.5, 1.0, 0.5)), pos), col, ink, vr)
	if collide:
		if absf(top - bot) < 0.01:
			var sh := CylinderShape3D.new()
			sh.radius = base
			sh.height = h
			_shape(sh, Transform3D(bs, pos))
		else:
			var sk := "%s|%.2f|%.2f" % [key, base, h]
			var cv: ConvexPolygonShape3D = shapes.get(sk)
			if cv == null:
				cv = ConvexPolygonShape3D.new()
				var pts := PackedVector3Array()
				for v in (_u(key)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
					pts.append(Vector3(v.x * base, v.y * h, v.z * base))
				cv.points = pts
				shapes[sk] = cv
			_shape(cv, Transform3D(bs, pos))


## Prism (ridge along local z, like Toon.prism_mesh).
func pr(s: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, ink: bool = true, collide: bool = false) -> void:
	var bs := _basis(rot)
	_piece("P", Transform3D(bs * Basis.from_scale(s), pos), col, ink, -1.0)
	if collide:
		var sk := "P|%.2f|%.2f|%.2f" % [s.x, s.y, s.z]
		var cv: ConvexPolygonShape3D = shapes.get(sk)
		if cv == null:
			cv = ConvexPolygonShape3D.new()
			var pts := PackedVector3Array()
			for v in (_u("P")[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				pts.append(v * s)
			cv.points = pts
			shapes[sk] = cv
		_shape(cv, Transform3D(bs, pos))


func ball(r: float, pos: Vector3, col: Color, sc: Vector3 = Vector3.ONE, ink: bool = false, seg: int = 10) -> void:
	_piece("S|%d" % seg, Transform3D(Basis.from_scale(sc * r), pos), col, ink, 40.0 if r * maxf(sc.x, maxf(sc.y, sc.z)) < 0.6 else (90.0 if r < 2.0 else 200.0))


## A flat strip from a to b (y from a), no collision.
func strip(a: Vector3, b: Vector3, wdt: float, col: Color, th: float = 0.06) -> void:
	var d := b - a
	d.y = 0.0
	var bs := Basis(Vector3.UP, atan2(d.x, d.z))
	bxb(Vector3(wdt, th, d.length() + wdt * 0.35), (a + b) * 0.5 + Vector3(0, th * 0.5, 0), bs, col, false, false, 40.0)


## A walkable slab whose top runs from a to b; `thick` hangs below it.
func ramp(a: Vector3, b: Vector3, wdt: float, col: Color, thick: float) -> void:
	var d := b - a
	var bs := Basis.looking_at(d.normalized(), Vector3.UP)
	var c := (a + b) * 0.5 - bs.y * (thick * 0.5)
	bxb(Vector3(wdt, thick, d.length() + 0.6), c, bs, col, true, true, 30.0)


func glass_quad(c: Vector3, right: Vector3, up: Vector3, col: Color) -> void:
	# two-sided pane (both windings) so it reads from inside and outside
	var p0 := c - right - up
	var p1 := c + right - up
	var p2 := c + right + up
	var p3 := c - right + up
	var nrm := right.cross(up).normalized()
	for tri in [[p0, p2, p1], [p0, p3, p2], [p0, p1, p2], [p0, p2, p3]]:
		var base := glass.v.size()
		for v in tri:
			glass.v.append(v)
			glass.n.append(nrm)
			glass.c.append(col)
		glass.i.append(base)
		glass.i.append(base + 1)
		glass.i.append(base + 2)


func window(pos: Vector3, yaw: float, s: Vector2 = Vector2(0.85, 0.95)) -> void:
	windows.append(Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(s.x, s.y, 0.1)), pos))


func reserve(p: Vector3, r: float) -> void:
	reserved.append([p, r])


func is_free(p: Vector3, r: float) -> bool:
	for rv in reserved:
		var q: Vector3 = rv[0]
		if Vector2(p.x - q.x, p.z - q.z).length() < r + float(rv[1]):
			return false
	return true


## Banner flag on a pole (the cloth animates in the wind; the pole is baked).
func banner(top: Vector3, col: Color, pole: float = 3.0, ln: float = 2.2) -> void:
	cy(0.07, 0.08, pole, top + Vector3(0, pole * 0.5, 0), TIMBER, 6, Vector3.ZERO, true, false, 3.0)
	ball(0.14, top + Vector3(0, pole + 0.08, 0), Color("ffd23f"), Vector3.ONE, false, 8)
	var f: Node3D = Toon.wind_flag(wm, top, pole, col, ln)
	for i in 2:
		f.get_child(0).free()   # keep only the cloth (the pole + knob are baked)


# ====================================================================== build

func build(w: Node3D) -> void:
	for st in build_steps(w):
		(st as Callable).call()


## Boot time: build() in pieces (windmere.gd hands them to the staged boot).
## windmere.gd adds its shops and exhibits with the same helpers, then finish().
func build_steps(w: Node3D) -> Array:
	var out: Array = [_b_head.bind(w), _houses_a]
	parkour = load("res://scripts/windmere_parkour.gd").new()
	var ps: Array = parkour.build_steps(self)
	out.append(ps[0])
	out.append(ps[1])
	out.append(ps[2])
	out.append(ps[3])
	out.append(ps[4])
	out.append(_houses_b)
	out.append(_greenery)
	return out


func _b_head(w: Node3D) -> void:
	wm = w
	rng.seed = 20260
	root = Node3D.new()
	root.name = "CityMeshes"
	w.add_child(root)
	glass_mat = StandardMaterial3D.new()
	glass_mat.vertex_color_use_as_albedo = true
	glass_mat.vertex_color_is_srgb = true
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var prof := "--boottime" in OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_usec()
	for step in [_reserve_features, _tiers, _outer_wall, _tier_walls, _ramps_and_roads, _cathedral, _bell_tower]:
		(step as Callable).call()
		if prof:
			print("BOOT      city %-20s %6.1f ms" % [(step as Callable).get_method(), (Time.get_ticks_usec() - t0) / 1000.0])
		t0 = Time.get_ticks_usec()


## Spots the shops, exhibits and NPCs use (houses keep clear of them).
func _reserve_features() -> void:
	var sq := pol(73.0, 168.0, top_y(0))
	spots["square"] = sq
	reserve(sq, 9.5)
	spots["kettle"] = pol(78.0, 154.0, top_y(0))
	reserve(spots["kettle"], 6.0)
	spots["tavern"] = pol(78.0, 182.0, top_y(0))
	reserve(spots["tavern"], 7.0)
	spots["zola"] = pol(65.0, 160.0, top_y(0))
	spots["fern"] = pol(65.5, 150.0, top_y(0))
	spots["juggler"] = pol(71.0, 197.0, top_y(0))
	spots["lostfound"] = pol(65.5, 140.0, top_y(0))
	spots["coop"] = pol(78.0, 118.0, top_y(0))
	reserve(spots["coop"], 6.5)
	spots["alley"] = pol(82.0, 231.0, top_y(0))
	spots["roofrun"] = pol(78.0, 205.0, top_y(0))
	for a in range(203, 228, 5):
		reserve(pol(78.0, float(a), 0.0), 2.5)
	spots["windmill"] = pol(55.0, 205.0, top_y(1))
	reserve(spots["windmill"], 11.0)   # the giant windmill (sails sweep wide)
	spots["kick"] = pol(55.0, 300.0, top_y(1))
	reserve(spots["kick"], 5.0)
	spots["thimble"] = pol(55.0, 335.0, top_y(1))
	reserve(spots["thimble"], 6.5)
	spots["workshop"] = pol(56.0, 350.0, top_y(1))
	spots["museum"] = pol(36.0, 80.0, top_y(2))
	reserve(spots["museum"], 8.0)
	spots["library"] = pol(36.0, 118.0, top_y(2))
	reserve(spots["library"], 6.0)
	spots["observatory"] = pol(35.5, 15.0, top_y(2))
	reserve(spots["observatory"], 5.0)
	spots["cannon"] = pol(26.5, 200.0, top_y(2))   # on the inner terrace (the outer row is rooftops)
	reserve(spots["cannon"], 4.0)
	spots["summit"] = pol(0.0, 0.0, top_y(3))
	# keep the gates, gatehouses and the meadow road clear
	for k in 4:
		var r := R_WALL if k == 0 else rim(k)
		reserve(pol(r, GATE_A[k], 0.0), 7.0)
	reserve(pol(R_WALL, MEADOW_A, 0.0), 7.0)
	for k in range(1, 4):
		var ga: float = GATE_A[k]
		var re := ramp_re(k)
		var span := rad_to_deg(atan(RAMP_L[k] / re))
		var a := ga - span
		while a <= ga:
			reserve(pol(re, a, 0.0), 4.0)
			a += 3.0


# ---------------------------------------------------------------------- tiers

func _tiers() -> void:
	new_body("CityTiers")
	# T1: a low market plinth with a gentle lip all round (no step to trip on)
	var p0 := top_y(0)
	cy(rim(0), rim(0) + 4.0, p0 - (G - 0.3), pol(0, 0, (p0 + G - 0.3) * 0.5), STONE, 64, Vector3.ZERO, true, true, 999.0)
	cy(rim(0) - 2.0, rim(0) - 2.0, 0.06, pol(0, 0, p0 + 0.03), PAVE, 64, Vector3.ZERO, false, false, 999.0)
	for k in range(1, 4):
		var y0 := top_y(k - 1) - 0.4
		var y1 := top_y(k)
		var r := rim(k)
		cy(r, r + 0.5, y1 - y0, pol(0, 0, (y0 + y1) * 0.5), STONE, 64, Vector3.ZERO, true, false, 999.0)
		var sh := CylinderShape3D.new()
		sh.radius = r + 0.1
		sh.height = y1 - y0
		_shape(sh, Transform3D(Basis(), pol(0, 0, (y0 + y1) * 0.5)))
		cy(r - 0.2, r - 0.2, 0.06, pol(0, 0, y1 + 0.03), PAVE.darkened(0.02 * k), 64, Vector3.ZERO, false, false, 999.0)
		# a darker coping band + footing band on the retaining wall
		cy(r + 0.2, r + 0.2, 0.35, pol(0, 0, y1 - 0.2), STONE_D, 64, Vector3.ZERO, false, false, 999.0)
		cy(r + 0.55, r + 0.55, 0.6, pol(0, 0, y0 + 0.7), STONE_D, 64, Vector3.ZERO, false, false, 999.0)


# ---------------------------------------------------------------------- walls

func _angle_near(a: float, b: float, tol: float) -> bool:
	return absf(wrapf(a - b, -180.0, 180.0)) < tol


## Round tower with a conical roof standing on y0, top at y1.
func tower(p: Vector3, rad: float, y0: float, y1: float, roof: Color, flag: int = -1) -> void:
	cy(rad, rad + 0.25, y1 - y0, Vector3(p.x, (y0 + y1) * 0.5, p.z), STONE.lightened(0.05), 12, Vector3.ZERO, true, true, 999.0)
	cy(rad + 0.35, rad + 0.35, 0.45, Vector3(p.x, y1 - 0.2, p.z), STONE_D, 12, Vector3.ZERO, false, false, 60.0)
	# slit windows
	for i in 3:
		var a := i * TAU / 3.0 + 0.4
		bxb(Vector3(0.3, 1.1, 0.12), Vector3(p.x + cos(a) * (rad + 0.05), (y0 + y1) * 0.5 + 1.0, p.z + sin(a) * (rad + 0.05)), Basis(Vector3.UP, -a + PI * 0.5), Color("3b3048"), false, false, 3.0)
	cy(0.0, rad + 0.7, rad * 1.7, Vector3(p.x, y1 + rad * 0.85, p.z), roof, 12, Vector3.ZERO, true, true, 999.0)
	if flag >= 0:
		banner(Vector3(p.x, y1 + rad * 1.65, p.z), BANNERS[flag % BANNERS.size()], 2.4, 2.0)


func _outer_wall() -> void:
	new_body("OuterWall")
	var y0 := top_y(0)
	var y1 := y0 + WALL_H
	var step := 3.0
	var a := step * 0.5
	var chord := 2.0 * R_WALL * sin(deg_to_rad(step * 0.5)) + 0.35
	while a < 360.0:
		if not _angle_near(a, GATE_A[0], 3.0) and not _angle_near(a, MEADOW_A, 3.0):
			var p := pol(R_WALL, a, (y0 + y1) * 0.5)
			var bs := Basis(Vector3.UP, -deg_to_rad(a))
			bxb(Vector3(2.4, WALL_H, chord), p, bs, STONE, true, true, 999.0)
			# merlons on the outer edge of the wall walk
			for s in [-0.25, 0.25]:
				var mp := pol(R_WALL + 0.95, a + s * step, y1 + 0.5)
				bxb(Vector3(0.5, 1.0, 1.1), mp, bs, STONE.lightened(0.04), true, true, 3.0)
			# a darker plinth course
			bxb(Vector3(2.7, 0.8, chord), pol(R_WALL, a, y0 + 0.4), bs, STONE_D, false, false, 60.0)
		a += step
	# towers round the wall, and gatehouses
	var ti := 0
	for ta in range(15, 360, 30):
		if _angle_near(float(ta), GATE_A[0], 12.0) or _angle_near(float(ta), MEADOW_A, 12.0) or _angle_near(float(ta), 225.0, 4.0):
			continue
		reserve(pol(R_WALL, float(ta)), 3.4)
		tower(pol(R_WALL, float(ta)), 3.2, y0, y1 + 4.0, ROOFS[ti % ROOFS.size()], ti if ti % 2 == 0 else -1)
		ti += 1
	for ga in [GATE_A[0], MEADOW_A]:
		_gatehouse(R_WALL, ga, y0, y1, 3.4)
	spots["harbour_gate"] = pol(R_WALL + 3.0, GATE_A[0], G)
	spots["meadow_gate"] = pol(R_WALL + 3.0, MEADOW_A, G)


## Twin towers either side of a gate, a lintel arch and a portcullis.
func _gatehouse(r: float, ga: float, y0: float, y1: float, half_w: float, tr: float = 2.3, extra: float = 4.5) -> void:
	var da := rad_to_deg(half_w / r)
	for s in [-1.0, 1.0]:
		var tp := pol(r, ga + s * (da + rad_to_deg((tr - 0.3) / r)))
		tower(tp, tr, y0, y1 + extra, Color("3f6fd9"), 0 if s < 0 else 2)
		reserve(tp, 2.6)
	var bs := Basis(Vector3.UP, -deg_to_rad(ga))
	var lw := 2.0 * half_w + 2.0
	bxb(Vector3(2.8, 1.6, lw), pol(r, ga, y1 - 0.8), bs, STONE.lightened(0.06), true, true, 80.0)
	bxb(Vector3(3.0, 0.5, lw + 0.4), pol(r, ga, y1 + 0.25), bs, STONE_D, true, false, 80.0)
	# pointed arch hint + a raised portcullis
	for s in [-1.0, 1.0]:
		var ap := pol(r + 1.25, ga + s * rad_to_deg(half_w * 0.5 / r), y1 - 2.0)
		bxb(Vector3(0.3, 0.5, half_w * 1.15), ap, bs * Basis(Vector3.RIGHT, s * 0.5), STONE_D, false, false, 20.0)
	for i in 5:
		var off := -half_w + 0.7 + i * (half_w * 2.0 - 1.4) / 4.0
		var gp := pol(r + 1.3, ga + rad_to_deg(off / r), y1 - 1.6)
		bxb(Vector3(0.12, 1.4, 0.12), gp, bs, Color("3b3b4a"), false, false, 20.0)


func _tier_walls() -> void:
	new_body("TierWalls")
	var tower_as := [[], [190.0, 320.0, 95.0, 145.0, 355.0], [120.0, 230.0, 300.0], [70.0, 250.0]]
	for k in range(1, 4):
		var r := rim(k)
		var y := top_y(k)
		var ga: float = GATE_A[k]
		var gap := rad_to_deg(3.0 / r)
		var step := 6.0 if k == 1 else (7.5 if k == 2 else 12.0)
		var a := step * 0.5
		while a < 360.0:
			var a0 := a - step * 0.5
			var a1 := a + step * 0.5
			# trim the segment around the gate gap
			var rel0 := wrapf(a0 - ga, -180.0, 180.0)
			var rel1 := rel0 + step
			if rel1 <= -gap or rel0 >= gap:
				_parapet(k, a0, a1)
			else:
				if rel0 < -gap:
					_parapet(k, a0, a0 + (-gap - rel0))
				if rel1 > gap:
					_parapet(k, a1 - (rel1 - gap), a1)
			a += step
		var ti := 0
		for ta in tower_as[k]:
			# the summit's two towers stand tall: the skyline you see from the sea
			tower(pol(r + 0.4, ta), 2.0 if k < 3 else 2.4, top_y(k - 1), y + (3.5 if k < 3 else 13.0), ROOFS[(ti + k * 3) % ROOFS.size()] if k < 3 else Color("3f5fa8"), ti + k)
			reserve(pol(r + 0.4, ta), 2.4)
			ti += 1
		if k == 3:
			_gatehouse(r - 2.0, ga, y, y + 4.6, 3.0, 1.2, 1.2)   # low summit gate: keeps the rose window in view
		else:
			_gatehouse(r - 2.5, ga, y, y + 5.4, 3.0)


func _parapet(k: int, a0: float, a1: float) -> void:
	if a1 - a0 < 0.3:
		return
	var r := rim(k) - 0.35
	var y := top_y(k)
	var am := (a0 + a1) * 0.5
	var ln := 2.0 * r * sin(deg_to_rad((a1 - a0) * 0.5)) + 0.25
	var bs := Basis(Vector3.UP, -deg_to_rad(am))
	bxb(Vector3(0.6, 1.0, ln), pol(r, am, y + 0.5), bs, STONE.lightened(0.04), true, true, 999.0)
	var nm := maxi(1, int(ln / 2.2))
	for i in nm:
		var f := (i + 0.5) / nm
		bxb(Vector3(0.62, 0.5, 0.8), pol(r, lerpf(a0, a1, f), y + 1.25), bs, STONE.lightened(0.04), false, false, 3.0)


# ---------------------------------------------------------------------- road

func _arc(r: float, a0: float, a1: float, y: float, wdt: float, col: Color, step: float = 5.0) -> void:
	var n := maxi(1, int(ceil(absf(a1 - a0) / step)))
	for i in n:
		strip(pol(r, lerpf(a0, a1, float(i) / n), y), pol(r, lerpf(a0, a1, float(i + 1) / n), y), wdt, col)


func _ramps_and_roads() -> void:
	new_body("Ramps")
	var road_r: Array = [0.0, 0.0, 0.0, 0.0]
	for k in range(1, 4):
		var ga: float = GATE_A[k]
		var re := ramp_re(k)
		var lo := top_y(k - 1)
		var hi := top_y(k)
		var e := pol(re, ga, hi)
		var t := Vector3(-sin(deg_to_rad(ga)), 0, cos(deg_to_rad(ga)))
		var s: Vector3 = e - t * float(RAMP_L[k])
		s.y = lo
		ramp(s, e, RAMP_W, Color("d9cbb0"), hi - lo + 1.2)
		road_r[k - 1] = Vector2(s.x - CC.x, s.z - CC.z).length()
		spots["ramp%d_bottom" % k] = s
		spots["ramp%d_top" % k] = e
		# step lines + a low outer railing
		var d := (e - s)
		var nst := int(d.length() / 1.1)
		var side := Vector3.UP.cross(t).normalized()   # points away from the centre
		var bs := Basis.looking_at(d.normalized(), Vector3.UP)
		for i in range(1, nst):
			var p := s + d * (float(i) / nst)
			bxb(Vector3(RAMP_W - 0.3, 0.05, 0.14), p + bs.y * 0.03, bs, Color("b5a586"), false, false, 25.0)
		var rail_c := (s + e) * 0.5 + side * (RAMP_W * 0.5 - 0.15) + Vector3(0, 0.45, 0)
		bxb(Vector3(0.35, 0.9, d.length()), rail_c, bs, STONE.lightened(0.05), true, true, 40.0)
		# landing at the top: a solid gatehouse base reaching down to the tier below
		# (it starts where the ramp ends, so there is no step up onto it)
		var lp := pol(rim(k) + 1.6, ga, (lo + hi) * 0.5) + t * 2.7
		bxb(Vector3(6.6, hi - lo, 5.4), lp, Basis(Vector3.UP, -deg_to_rad(ga)), STONE, true, true, 60.0)
		bxb(Vector3(6.6, 0.06, 5.0), Vector3(lp.x, hi + 0.03, lp.z), Basis(Vector3.UP, -deg_to_rad(ga)), ROAD, false, false, 40.0)
	road_r[3] = 0.0
	# the spiral road: T1 is a full ring (the market loop), the upper tiers run
	# from their gate round to the next ramp
	var y0 := top_y(0) + 0.06
	_arc(road_r[0], 0.0, 360.0, y0, 5.2, ROAD, 4.0)
	strip(pol(R_WALL + 4.0, GATE_A[0], y0), pol(road_r[0], GATE_A[0], y0), 5.6, ROAD)
	strip(pol(R_WALL + 4.0, MEADOW_A, y0), pol(road_r[0], MEADOW_A, y0), 5.0, ROAD)
	for k in range(1, 3):
		var y := top_y(k) + 0.06
		var ga: float = GATE_A[k]
		strip(pol(rim(k) - 1.0, ga, y), pol(road_r[k], ga, y), 4.6, ROAD)
		var nxt: float = GATE_A[k + 1]
		var span := rad_to_deg(atan(RAMP_L[k + 1] / ramp_re(k + 1)))
		var a_end := nxt - span
		while a_end < ga:
			a_end += 360.0
		_arc(road_r[k], ga, a_end, y, 4.6, ROAD)
	# summit: gate straight to the cathedral doors
	strip(pol(rim(3) - 1.0, GATE_A[3], top_y(3) + 0.06), pol(11.0, GATE_A[3], top_y(3) + 0.06), 4.6, ROAD)
	spots["road_r"] = Vector3(road_r[0], road_r[1], road_r[2])


# ---------------------------------------------------------------------- cathedral

## Saint Zephyr's: nave along +x (west doors face the Cathedral Gate), apse
## east, transepts, flying buttresses, rose window, organ + choir inside.
func _cathedral() -> void:
	new_body("Cathedral")
	var K := pol(0, 0, top_y(3))
	var wall := Color("efe6d2")
	var trim := Color("c9b994")
	var roof := Color("3f5fa8")
	var H := 11.0
	var x0 := -10.0
	var x1 := 8.0
	# side walls (hollow nave), with lancet windows
	for sz in [-1.0, 1.0]:
		bx(Vector3(x1 - x0, H, 0.8), K + Vector3((x0 + x1) * 0.5, H * 0.5, sz * 5.0), wall, Vector3.ZERO, true, true, 999.0)
		bx(Vector3(x1 - x0 + 0.3, 0.5, 1.1), K + Vector3((x0 + x1) * 0.5, H - 0.1, sz * 5.0), trim, Vector3.ZERO, false, false, 60.0)
		for i in 4:
			var wx := x0 + 2.2 + i * 2.6
			if i == 3:
				wx = x0 + 2.2 + 2 * 2.6 + 1.2
			for face in [-1.0, 1.0]:
				var c := K + Vector3(wx, 6.2, sz * (5.0 + face * 0.42))
				var cols := [Color("e0453a"), Color("3f6fd9"), Color("ffd23f"), Color("4fa83d"), Color("8e5bb5")]
				glass_quad(c + Vector3(0, -0.9, 0), Vector3(0.45, 0, 0), Vector3(0, 1.0, 0), cols[i % 5])
				glass_quad(c + Vector3(0, 1.2, 0), Vector3(0.45, 0, 0), Vector3(0, 0.6, 0), cols[(i + 2) % 5])
				glass_quad(c + Vector3(0, 2.15, 0), Vector3(0.22, 0, 0), Vector3(0, 0.3, 0), Color("fff2c9"))
	# west front: door gap 3.4 wide x 5.6 high
	var fx := x0 - 0.05
	bx(Vector3(1.0, H, 3.3), K + Vector3(fx, H * 0.5, -3.35), wall, Vector3.ZERO, true, true, 999.0)
	bx(Vector3(1.0, H, 3.3), K + Vector3(fx, H * 0.5, 3.35), wall, Vector3.ZERO, true, true, 999.0)
	bx(Vector3(1.0, H - 5.6, 3.6), K + Vector3(fx, 5.6 + (H - 5.6) * 0.5, 0), wall, Vector3.ZERO, true, true, 999.0)
	pr(Vector3(10.8, 5.0, 1.0), K + Vector3(fx, H + 2.5, 0), wall, Vector3(0, 90, 0), true, true)
	# pointed door arch + open doors
	for s in [-1.0, 1.0]:
		bx(Vector3(0.6, 0.45, 2.3), K + Vector3(fx - 0.45, 6.15, s * 0.85), trim, Vector3(s * 32.0, 0, 0), true, false, 20.0)
		bx(Vector3(0.6, 5.6, 0.5), K + Vector3(fx - 0.45, 2.8, s * 1.95), trim, Vector3.ZERO, true, false, 20.0)
		bx(Vector3(1.5, 5.0, 0.15), K + Vector3(fx + 0.7, 2.5, s * 2.35), Color("7a4a2a"), Vector3(0, s * -60.0, 0), true, false, 20.0)
	# rose window: tracery ring, petals, hub (outside and inside)
	var rc := Vector3(fx, 8.3, 0)
	cy(2.55, 2.55, 0.5, K + rc + Vector3(-0.3, 0, 0), trim, 20, Vector3(0, 0, 90), true, false, 80.0)
	for face in [-0.58, 0.58]:
		var fc := K + rc + Vector3(face, 0, 0)
		var petals := [Color("e0453a"), Color("3f6fd9"), Color("ffd23f"), Color("8e5bb5"), Color("4fa83d"), Color("f28a1e"), Color("5ac8e6"), Color("ff7fb0")]
		for i in 8:
			var a := i * TAU / 8.0
			var pc := fc + Vector3(0, sin(a), cos(a)) * 1.45
			glass_quad(pc, Vector3(0, -sin(a), -cos(a)).cross(Vector3.RIGHT) * 0.5, Vector3(0, sin(a), cos(a)) * 0.62, petals[i])
		for i in 8:
			var a2 := (i + 0.5) * TAU / 8.0
			glass_quad(fc + Vector3(0, sin(a2), cos(a2)) * 1.9, Vector3(0, 0, 0.22).rotated(Vector3.RIGHT, -a2), Vector3(0, 0.22, 0).rotated(Vector3.RIGHT, -a2), Color("fff2c9"))
		glass_quad(fc, Vector3(0, 0, 0.6), Vector3(0, 0.6, 0), Color("ffd23f"))
	for i in 8:
		var a3 := i * TAU / 8.0 + TAU / 16.0
		bx(Vector3(0.2, 2.4, 0.16), K + rc + Vector3(-0.6, sin(a3) * 1.2, cos(a3) * 1.2), trim, Vector3(-rad_to_deg(a3), 0, 0), false, false, 20.0)
	ball(0.35, K + rc + Vector3(-0.62, 0, 0), trim, Vector3(0.4, 1, 1), false, 10)
	# west corner turrets with pinnacles
	for s in [-1.0, 1.0]:
		bx(Vector3(1.8, 15.0, 1.8), K + Vector3(fx - 0.2, 7.5, s * 5.5), wall, Vector3.ZERO, true, true, 999.0)
		cy(0.0, 1.3, 4.0, K + Vector3(fx - 0.2, 17.0, s * 5.5), roof, 8, Vector3.ZERO, true, true, 999.0)
		ball(0.25, K + Vector3(fx - 0.2, 19.1, s * 5.5), Color("ffd23f"), Vector3.ONE, false, 8)
	# nave roof + ceiling (the camera boom stops at the ceiling)
	pr(Vector3(11.8, 5.2, x1 - x0 + 0.6), K + Vector3((x0 + x1) * 0.5, H + 2.6, 0), roof, Vector3(0, 90, 0), true, true)
	bx(Vector3(x1 - x0, 0.35, 9.4), K + Vector3((x0 + x1) * 0.5, H - 0.2, 0), Color("d9c9a5"), Vector3.ZERO, false, true, 60.0)
	# ridge crests
	for i in 7:
		cy(0.0, 0.18, 0.7, K + Vector3(x0 + 1.5 + i * 2.6, H + 5.5, 0), Color("ffd23f"), 6, Vector3.ZERO, false, false, 40.0)
	# transepts (closed chapels) with small rose windows
	for sz in [-1.0, 1.0]:
		bx(Vector3(6.0, 10.0, 4.6), K + Vector3(3.0, 5.0, sz * 7.2), wall, Vector3.ZERO, true, true, 999.0)
		pr(Vector3(6.8, 4.0, 5.2), K + Vector3(3.0, 12.0, sz * 7.4), roof, Vector3.ZERO, true, true)
		var tc := K + Vector3(3.0, 7.2, sz * 9.56)
		cy(1.35, 1.35, 0.3, tc - Vector3(0, 0, sz * 0.1), trim, 16, Vector3(90, 0, 0), false, false, 40.0)
		for i in 6:
			var a4 := i * TAU / 6.0
			glass_quad(tc + Vector3(cos(a4), sin(a4), 0) * 0.75 + Vector3(0, 0, sz * 0.08), Vector3(0.32, 0, 0).rotated(Vector3.BACK, a4), Vector3(0, 0.32, 0).rotated(Vector3.BACK, a4), [Color("e0453a"), Color("3f6fd9"), Color("ffd23f")][i % 3])
		glass_quad(tc + Vector3(0, 0, sz * 0.08), Vector3(0.35, 0, 0), Vector3(0, 0.35, 0), Color("fff2c9"))
	# apse: a half ring of wall + cone roof
	var ac := K + Vector3(x1, 0, 0)
	for i in 6:
		var a5 := -PI * 0.5 + (i + 0.5) * PI / 6.0
		var p5 := ac + Vector3(cos(a5) * 4.6, H * 0.5, sin(a5) * 4.6)
		bxb(Vector3(0.8, H, 2.55), p5, Basis(Vector3.UP, -a5), wall, true, true, 999.0)
		if i > 0 and i < 5:
			for face in [-0.43, 0.43]:
				var gp := ac + Vector3(cos(a5) * (4.6 + face), 6.0, sin(a5) * (4.6 + face))
				var tg := Vector3(-sin(a5), 0, cos(a5))
				glass_quad(gp, tg * 0.4, Vector3(0, 1.4, 0), [Color("3f6fd9"), Color("e0453a"), Color("ffd23f"), Color("8e5bb5")][i % 4])
	cy(0.0, 5.6, 4.6, ac + Vector3(0, H + 2.3, 0), roof, 12, Vector3.ZERO, true, true, 999.0)
	cy(5.0, 5.0, 0.35, ac + Vector3(0, H - 0.2, 0), Color("d9c9a5"), 12, Vector3.ZERO, false, true, 60.0)
	# flying buttresses: piers with pinnacles, two flyers each
	for sz in [-1.0, 1.0]:
		for bxp in [-8.3, -5.2, -2.1, 6.6]:
			var pz: float = sz * 8.6
			bx(Vector3(1.1, 8.6, 1.5), K + Vector3(bxp, 4.3, pz), wall.darkened(0.04), Vector3.ZERO, true, true, 999.0)
			cy(0.0, 0.7, 2.6, K + Vector3(bxp, 9.9, pz), roof, 6, Vector3.ZERO, true, false, 90.0)
			for fy in [[7.9, 10.2], [5.4, 7.6]]:
				var a6 := Vector3(bxp, float(fy[0]), pz - sz * 0.6)
				var b6 := Vector3(bxp, float(fy[1]), sz * 5.4)
				var d6 := b6 - a6
				var bs6 := Basis.looking_at(d6.normalized(), Vector3.UP)
				bxb(Vector3(0.55, 0.5, d6.length()), K + (a6 + b6) * 0.5, bs6, wall.darkened(0.02), true, false, 90.0)
	# --- interior: aisle, pews, pillars, altar, organ, chandeliers
	bx(Vector3(x1 - x0 - 0.6, 0.05, 2.0), K + Vector3((x0 + x1) * 0.5, 0.03, 0), Color("b3372e"), Vector3.ZERO, false, false, 30.0)
	for i in 7:
		var px := x0 + 1.8 + i * 1.45
		for sz in [-1.0, 1.0]:
			bx(Vector3(0.55, 0.45, 2.6), K + Vector3(px, 0.45, sz * 2.55), Color("8a5a2b"), Vector3.ZERO, true, true, 20.0)
			bx(Vector3(0.12, 0.6, 2.6), K + Vector3(px + 0.3, 0.9, sz * 2.55), Color("6b4423"), Vector3.ZERO, false, false, 12.0)
	for i in 5:
		for sz in [-1.0, 1.0]:
			var cx := x0 + 1.0 + i * 4.0
			cy(0.32, 0.38, H - 0.4, K + Vector3(cx, (H - 0.4) * 0.5, sz * 4.15), Color("e4d8bd"), 10, Vector3.ZERO, true, true, 40.0)
	bx(Vector3(1.4, 1.1, 3.0), K + Vector3(6.2, 0.55, 0), Color("fbf6ea"), Vector3.ZERO, true, true, 20.0)
	bx(Vector3(1.5, 0.14, 3.1), K + Vector3(6.2, 1.12, 0), Color("ffd23f"), Vector3.ZERO, false, false, 12.0)
	bx(Vector3(1.6, 0.25, 5.0), K + Vector3(6.2, 0.12, 0), Color("c9b994"), Vector3.ZERO, false, true, 20.0)
	# organ: a wooden case and a fan of golden pipes round the apse
	bx(Vector3(1.6, 2.2, 5.4), K + Vector3(11.0, 1.1, 0), Color("6b4423"), Vector3.ZERO, true, true, 30.0)
	bx(Vector3(0.9, 0.2, 3.2), K + Vector3(10.0, 1.4, 0), Color("fbf6ea"), Vector3.ZERO, false, false, 10.0)
	for i in 11:
		var oz := -2.5 + i * 0.5
		var oh := 3.0 + (5.0 - absf(i - 5.0)) * 0.6
		cy(0.17, 0.17, oh, K + Vector3(11.4 - absf(oz) * 0.25, 2.2 + oh * 0.5, oz), Color("e8c45a"), 8, Vector3.ZERO, true, false, 40.0)
		cy(0.0, 0.17, 0.4, K + Vector3(11.4 - absf(oz) * 0.25, 2.2 + oh + 0.2, oz), Color("c9a23a"), 8, Vector3.ZERO, false, false, 20.0)
	spots["organ"] = K + Vector3(9.4, 0, 0)
	spots["choir"] = K + Vector3(8.0, 0, 0)
	spots["cathedral_door"] = K + Vector3(x0 - 3.0, 0, 0)
	spots["nave"] = K + Vector3(-2.0, 0, 0)
	spots["altar"] = K + Vector3(6.2, 0, 0)
	reserve(K, 15.0)


func _bell_tower() -> void:
	new_body("BellTower")
	var K := pol(0, 0, top_y(3))
	var tp := K + Vector3(9.5, 0, -12.0)
	var wall := Color("efe6d2")
	var trim := Color("c9b994")
	var shaft := 22.0
	bx(Vector3(5.0, shaft, 5.0), tp + Vector3(0, shaft * 0.5, 0), wall, Vector3.ZERO, true, true, 999.0)
	for yy in [7.0, 14.5]:
		bx(Vector3(5.3, 0.4, 5.3), tp + Vector3(0, yy, 0), trim, Vector3.ZERO, false, false, 90.0)
	for face in 4:
		var yaw := face * PI * 0.5
		var out := Vector3(sin(yaw), 0, cos(yaw))
		for wy in [10.5, 17.5]:
			bxb(Vector3(0.7, 1.8, 0.12), tp + out * 2.52 + Vector3(0, wy, 0), Basis(Vector3.UP, yaw), Color("3b3048"), false, false, 30.0)
	# door (south face) for the bell-rope lift
	bx(Vector3(1.4, 2.6, 0.14), tp + Vector3(0, 1.3, 2.53), Color("7a4a2a"), Vector3.ZERO, false, false, 30.0)
	spots["lift_bottom"] = tp + Vector3(0, 0, 3.6)
	# belfry: deck, 4 corner piers, low balustrade (open to the west for the zip)
	var by := shaft
	bx(Vector3(6.4, 0.5, 6.4), tp + Vector3(0, by + 0.25, 0), trim, Vector3.ZERO, true, true, 999.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			bx(Vector3(1.0, 6.0, 1.0), tp + Vector3(sx * 2.7, by + 3.5, sz * 2.7), wall, Vector3.ZERO, true, true, 999.0)
	for side in [[0, 1], [1, 0], [0, -1]]:
		var o := Vector3(float(side[0]), 0, float(side[1])) * 2.9
		var sz2 := Vector3(0.35, 1.0, 4.4) if side[0] != 0 else Vector3(4.4, 1.0, 0.35)
		bx(sz2, tp + o + Vector3(0, by + 1.0, 0), trim, Vector3.ZERO, true, true, 40.0)
	bx(Vector3(6.8, 0.6, 6.8), tp + Vector3(0, by + 6.8, 0), trim, Vector3.ZERO, true, true, 999.0)
	cy(0.0, 3.4, 14.0, tp + Vector3(0, by + 14.1, 0), Color("3f5fa8"), 8, Vector3.ZERO, true, true, 999.0)
	ball(0.45, tp + Vector3(0, by + 21.4, 0), Color("ffd23f"), Vector3.ONE, true, 10)
	banner(tp + Vector3(0, by + 21.6, 0), Color("ffd23f"), 2.6, 2.6)
	spots["belfry"] = tp + Vector3(0, by + 0.5, 0)
	spots["zip_a"] = tp + Vector3(-3.4, by + 3.3, 0)
	spots["bell_at"] = tp + Vector3(0, by + 4.5, 0)
	# the bells (live nodes: they swing when the hours ring)
	bells = Node3D.new()
	bells.name = "Bells"
	bells.position = tp + Vector3(0, by + 5.9, 0)
	wm.add_child(bells)
	bx(Vector3(5.6, 0.3, 0.3), tp + Vector3(0, by + 6.05, 0), Color("6b4423"), Vector3.ZERO, true, false, 30.0)
	for i in 3:
		var piv := Node3D.new()
		piv.position = Vector3(-1.6 + i * 1.6, 0, 0)
		bells.add_child(piv)
		var sz3 := 1.0 if i == 1 else 0.75
		Toon.cyl(piv, 0.35 * sz3, 0.95 * sz3, 1.4 * sz3, Color("e8b43a"), Vector3(0, -0.9 * sz3, 0), Vector3.ZERO, true, 12)
		Toon.ball(piv, 0.36 * sz3, Color("e8b43a"), Vector3(0, -0.25 * sz3, 0), Vector3(1, 0.6, 1), false)
		Toon.ball(piv, 0.18 * sz3, Color("8a6a2a"), Vector3(0, -1.65 * sz3, 0), Vector3.ONE, false)
		bell_parts.append(piv)
	reserve(tp, 4.5)


# ---------------------------------------------------------------------- houses

## One townhouse at p (door facing yaw). style: 0 gabled, 1 tall + pyramid
## roof, 2 flat roof you can walk on (rooftop run).
func house(p: Vector3, yaw: float, w: float, d: float, h: float, style: int = 0, wall_c: Color = Color(0, 0, 0, 0), roof_c: Color = Color(0, 0, 0, 0)) -> void:
	var wc: Color = wall_c if wall_c.a > 0.0 else WALLS[rng.randi() % WALLS.size()]
	var rc: Color = roof_c if roof_c.a > 0.0 else ROOFS[rng.randi() % ROOFS.size()]
	var bs := Basis(Vector3.UP, yaw)
	var fwd := bs.z
	var rt := bs.x
	bxb(Vector3(w, h, d), p + Vector3(0, h * 0.5, 0), bs, wc, true, true, 999.0)
	bxb(Vector3(w + 0.15, 0.4, d + 0.15), p + Vector3(0, 0.2, 0), bs, wc.darkened(0.25), false, false, 30.0)
	# timber framing on the front: band + posts
	bxb(Vector3(w + 0.05, 0.18, 0.08), p + Vector3(0, h * 0.52, 0) + fwd * (d * 0.5 + 0.02), bs, TIMBER, false, false, 25.0)
	for sx in [-0.5, 0.5]:
		bxb(Vector3(0.2, h, 0.1), p + Vector3(0, h * 0.5, 0) + rt * (w * sx) + fwd * (d * 0.5 + 0.02), bs, TIMBER, false, false, 25.0)
	# door + step
	bxb(Vector3(1.2, 2.1, 0.12), p + Vector3(0, 1.05, 0) + fwd * (d * 0.5 + 0.04), bs, Color("5b3a22"), false, false, 30.0)
	bxb(Vector3(1.6, 0.18, 0.6), p + Vector3(0, 0.09, 0) + fwd * (d * 0.5 + 0.3), bs, Color("b5a89a"), false, false, 20.0)
	# windows (MultiMesh, glow at night) + flower boxes
	var rows := 1 if h < 5.0 else 2
	for ry in rows:
		var wy := h * (0.62 if rows == 1 else (0.3 + ry * 0.42)) + (0.25 if rows == 2 and ry == 0 else 0.0)
		for sx in [-0.3, 0.3]:
			if ry == 0 and rows == 2 and absf(sx) < 0.1:
				continue
			var wp: Vector3 = p + Vector3(0, wy, 0) + rt * (w * sx) + fwd * (d * 0.5 + 0.06)
			window(wp, yaw)
			bxb(Vector3(1.05, 1.1, 0.06), wp - fwd * 0.03, bs, Color("fbf6ea"), false, false, 20.0)
			if ry == 0:
				bxb(Vector3(1.0, 0.22, 0.3), wp + Vector3(0, -0.62, 0) + fwd * 0.12, bs, TIMBER, false, false, 12.0)
				ball(0.16, wp + Vector3(-0.25, -0.45, 0) + fwd * 0.15, [Color("ff8fb1"), Color("ffd23f"), Color("ff7a4d")][rng.randi() % 3], Vector3.ONE, false, 6)
				ball(0.16, wp + Vector3(0.22, -0.45, 0) + fwd * 0.15, [Color("fff6e8"), Color("e0453a"), Color("8e5bb5")][rng.randi() % 3], Vector3.ONE, false, 6)
	# side window
	window(p + Vector3(0, h * 0.62, 0) + rt * (w * 0.5 + 0.06), yaw + PI * 0.5)
	match style:
		0:
			var rh := 2.2 + w * 0.12
			pr(Vector3(w + 0.8, rh, d + 0.8), p + Vector3(0, h + rh * 0.5, 0), rc, Vector3(0, rad_to_deg(yaw), 0), true, true)
			bxb(Vector3(0.3, 0.25, d + 0.95), p + Vector3(0, h + rh, 0), bs, rc.darkened(0.35), false, false, 40.0)
			var cx := (w + 0.8) * 0.22
			bxb(Vector3(0.7, 1.6, 0.7), p + Vector3(0, h + rh * 0.6 + 0.4, 0) + rt * cx - fwd * (d * 0.2), bs, Color("b5a89a"), true, false, 30.0)
		1:
			var rh2 := w * 0.9
			cy(0.0, w * 0.78, rh2, p + Vector3(0, h + rh2 * 0.5, 0), rc, 4, Vector3(0, rad_to_deg(yaw) + 45.0, 0), true, true, 999.0)
			ball(0.16, p + Vector3(0, h + rh2 + 0.1, 0), Color("ffd23f"), Vector3.ONE, false, 6)
		2:
			bxb(Vector3(w + 0.3, 0.3, d + 0.3), p + Vector3(0, h + 0.15, 0), bs, Color("d9774a"), true, true, 60.0)
			for sx in [-1.0, 1.0]:
				bxb(Vector3(0.25, 0.5, d + 0.3), p + Vector3(0, h + 0.55, 0) + rt * (sx * (w * 0.5 + 0.02)), bs, rc.darkened(0.25), false, false, 30.0)


func _row(k: int, r: float, a0: float, a1: float, dmin: float, dmax: float, hmin: float, hmax: float) -> void:
	var y := top_y(k)
	var a := a0
	while a < a1:
		var w := snappedf(rng.randf_range(5.6, 8.0), 0.5)
		var d := snappedf(rng.randf_range(dmin, dmax), 0.5)
		var gap := rng.randf_range(0.9, 2.4)
		var half := rad_to_deg((w * 0.5 + gap * 0.5) / r)
		var am := a + half
		var p := pol(r, am, y)
		if is_free(p, maxf(w, d) * 0.5):
			var tall := rng.randf() < 0.22
			var h := snappedf(rng.randf_range(hmin, hmax) * (1.45 if tall else 1.0), 0.5)
			house(p, yaw_to_cc(p), w if not tall else w * 0.8, d, h, 1 if tall else 0)
		a += half * 2.0


func _houses_a() -> void:
	new_body("Houses")
	# rooftop run (T1, north-west): flat roofs stepping up to the outer wall walk
	var hs := [3.4, 4.4, 5.4, 6.4, 7.2]
	for i in 5:
		var p := pol(78.5, 205.0 + i * 5.0, top_y(0))
		house(p, yaw_to_cc(p), 5.2, 5.4, hs[i], 2, WALLS[i % WALLS.size()], ROOFS[(i + 2) % ROOFS.size()])
		if i < 4:
			# plank bridge to the next roof
			var a := pol(78.5, 205.0 + i * 5.0 + 1.6, top_y(0) + hs[i] + 0.3)
			var b := pol(78.5, 205.0 + (i + 1) * 5.0 - 1.6, top_y(0) + hs[i + 1] + 0.3)
			ramp(a, b, 1.3, Color("a8743f"), 0.2)
	# last roof -> the wall walk
	var lr := pol(78.5, 225.0, top_y(0) + hs[4] + 0.3)
	var ww := pol(83.4, 229.5, top_y(0) + WALL_H)
	ramp(lr, ww, 1.3, Color("a8743f"), 0.2)
	spots["roof_sock"] = pol(78.5, 215.0, top_y(0) + hs[2] + 0.3)
	spots["roof_chest"] = pol(83.6, 236.0, top_y(0) + WALL_H)
	# two big steps up onto the first roof
	bx(Vector3(1.4, 1.2, 1.4), pol(74.6, 202.6, top_y(0) + 0.6), Color("a8743f"), Vector3(0, -202.6, 0), true, true, 30.0)
	bx(Vector3(1.4, 2.4, 1.4), pol(76.0, 202.0, top_y(0) + 1.2), Color("8a5a2b"), Vector3(0, -202.0, 0), true, true, 30.0)
	# the rest of the town: the parkour town (windmere_parkour.gd): dense
	# pastel rows with stepping roofs, awnings, sky bridges up the wards
	# (its build steps run next, see build_steps)


func _houses_b() -> void:
	# kick alley (T2): two tall walls to wall-kick (or climb) between
	var kp: Vector3 = spots["kick"]
	var kyaw := yaw_to_cc(kp)
	var kb := Basis(Vector3.UP, kyaw)
	for s in [-1.0, 1.0]:
		bxb(Vector3(0.9, 9.0, 6.0), kp + kb.x * (s * 1.65) + Vector3(0, 4.5, 0), kb, Color("e8dcc4"), true, true, 90.0)
	bxb(Vector3(4.2, 0.4, 3.6), kp + Vector3(0, 9.2, 0) - kb.z * 1.2, kb, Color("a8743f"), true, true, 60.0)
	spots["kick_top"] = kp + Vector3(0, 9.4, 0) - kb.z * 2.1


# ---------------------------------------------------------------------- greenery

func tree(p: Vector3, h: float, leaf: Color) -> void:
	cy(0.22, 0.32, h, p + Vector3(0, h * 0.5, 0), Color("8a5a2b"), 6, Vector3.ZERO, true, false, 30.0)
	ball(h * 0.4, p + Vector3(0, h + h * 0.15, 0), leaf, Vector3(1, 0.85, 1), true, 10)
	ball(h * 0.28, p + Vector3(h * 0.22, h + h * 0.4, h * 0.08), leaf.lightened(0.1), Vector3.ONE, false, 8)


func _greenery() -> void:
	var leaves := [Color("4fb848"), Color("3fa34a"), Color("ff9ec4"), Color("62c05a")]
	# T1 inner side: trees + planters between the road and the Hearth Ward wall
	var a := 2.0
	while a < 360.0:
		var p := pol(64.6, a, top_y(0))
		if is_free(p, 2.0) and not _angle_near(a, 250.0, 14.0):
			if int(a) % 3 == 0:
				tree(p, rng.randf_range(3.2, 4.2), leaves[rng.randi() % 4])
			else:
				bx(Vector3(2.2, 0.6, 1.0), p + Vector3(0, 0.3, 0), Color("b5a89a"), Vector3(0, -a, 0), true, false, 20.0)
				for i in 3:
					ball(0.3, p + Vector3(0, 0.75, 0) + Vector3(cos(deg_to_rad(a + 90)) * (i - 1) * 0.6, 0, sin(deg_to_rad(a + 90)) * (i - 1) * 0.6), [Color("ff8fb1"), Color("ffd23f"), Color("8e5bb5")][i], Vector3.ONE, false, 6)
		a += 11.0
	# T2 inner side: allotment gardens with cabbages + a tree each
	a = 50.0
	while a < 350.0:
		var p2 := pol(43.2, a, top_y(1))
		if is_free(p2, 3.0) and not _angle_near(a, 26.0, 18.0):
			bxb(Vector3(3.4, 0.25, 2.2), p2 + Vector3(0, 0.12, 0), Basis(Vector3.UP, -deg_to_rad(a)), Color("8a5a2b"), false, false, 25.0)
			for i in 4:
				ball(0.32, p2 + Vector3(0, 0.4, 0) + Vector3(cos(deg_to_rad(a + 90)) * (i - 1.5) * 0.75, 0, sin(deg_to_rad(a + 90)) * (i - 1.5) * 0.75), Color("6fc44f"), Vector3(1, 0.8, 1), false, 6)
			tree(pol(45.6, a + 4.0, top_y(1)), 3.4, leaves[rng.randi() % 4])
		a += 16.0
	# T3 inner side + summit: blossom trees
	a = 0.0
	while a < 360.0:
		var p3 := pol(23.5, a, top_y(2))
		if is_free(p3, 2.0) and not _angle_near(a, 160.0, 26.0):
			tree(p3, 3.0, leaves[2] if int(a / 24.0) % 2 == 0 else leaves[0])
		a += 24.0
	for p4 in [pol(16.0, 120.0, top_y(3)), pol(16.0, 240.0, top_y(3)), pol(15.0, 265.0, top_y(3)), pol(16.5, 90.0, top_y(3))]:
		tree(p4, 3.2, leaves[2])


# ---------------------------------------------------------------------- finish

func finish() -> void:
	for bd in pending_bodies:
		wm.add_child(bd)
	pending_bodies.clear()
	var out := {}
	for key in groups:
		var b: Buf = groups[key]
		out[key] = {"v": b.v, "n": b.n, "c": b.c, "i": b.i}
	GM._bake_emit(root, out, "City")
	# stained glass: one mesh, one material
	var gm := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = glass.v
	arr[Mesh.ARRAY_NORMAL] = glass.n
	arr[Mesh.ARRAY_COLOR] = glass.c
	arr[Mesh.ARRAY_INDEX] = glass.i
	gm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var gi := MeshInstance3D.new()
	gi.name = "StainedGlass"
	gi.mesh = gm
	gi.material_override = glass_mat
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wm.add_child(gi)
	# windows: one MultiMesh with the shared night-glow window material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Toon.box_mesh(Vector3.ONE)
	mm.instance_count = windows.size()
	for i in windows.size():
		mm.set_instance_transform(i, windows[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "CityWindows"
	mi.multimesh = mm
	mi.material_override = Toon.window_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wm.add_child(mi)
	groups.clear()
