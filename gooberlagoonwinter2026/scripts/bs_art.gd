extends RefCounted
## ===================================================================== BIOSLOP ART KIT (ART)
## The shared look of the level kit (bs_kit.gd) and the generic backdrops. All procedural, no
## asset files. Chunky toon shapes that match the heroes: bevelled edges that catch the light,
## panel seams, hex bolts, hazard stripes, vents, chipped paint (a darker under-layer), grime
## gradients (vertex colours: darker at the base) and a faint shared grit texture.
## Every kit piece is ONE mesh (one draw + its ink pass); platforms, crates, barrels and props
## share cached meshes, so repeated pieces cost nothing extra to build.
##   const Art = preload("res://scripts/bs_art.gd")
## BUILDING BLOCKS (b = Art.begin(), an Art.MB; Art.out(parent, b) makes the MeshInstance3D)
##   Art.bevel_box(b, centre, size, top, side, bev = 0.08, grime = 0.3, xf = IDENTITY)
##   Art.rect(b, x0, y0, x1, y1, z, col, col_bottom = col)    camera-facing quad (a decal)
##   Art.rect_top(b, x0, z0, x1, z1, y, col)                   upward-facing quad
##   Art.poly(b, pts: PackedVector2Array, z, col)              camera-facing star-shaped polygon
##   Art.bolt(b, x, y, z, r, col)                              hex bolt head facing the camera
##   Art.hazard(b, x0, y0, x1, y1, z, ca, cb, stripe_w)        diagonal hazard stripes
##   Art.vent(b, x0, y0, x1, y1, z, frame, slot)               louvred vent
##   Art.chip(b, rng, x, y, r, z, under, edge)                 chipped paint
##   Art.crack(b, rng, x, y, len, z, col)                      a zig-zag crack
##   Art.stone(b, pos, r, col, rng)                            a lumpy inked stone
##   Art.mat(ink = true)  the grit toon material (vertex colours)   Art.haze_mat()  backdrops
## RECIPES
##   Art.look(st) -> {"lip", "face", "plat"}  per biome; a mission may override any of them with
##       st["art"] = {"lip": "deck", "face": "panels", "plat": "girder"} before building.
##       lips: grass | brass | crust | steel | deck | regolith | slime
##       faces: strata | deco | rock | panels | flesh       plats: wood | deco | rock | girder | panel | flesh
## KIT VISUALS (called by bs_kit.gd; collision is never touched here)
##   ground_vis, slope_vis, block_vis, walljump_vis, pit_vis, plat_mesh, crate_mesh, barrel_mesh,
##   prop_vis, backdrop_layer
## ======================================================================================

const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

const INK := Color(0.10, 0.07, 0.13)
const ZF := 2.2      # = Kit.Z_FRONT
const ZB := -3.5     # = Kit.Z_BACK
const DZ := 0.012    # decal lift off a face
const FACE_DEPTH := 5.0   # how far down a ground face gets detail (the camera rarely sees more)
const CHUNK := 24.0       # ground detail is split into chunks this long (culling)

static var _mats := {}
static var _grit: Texture2D
static var _meshes := {}


# ------------------------------------------------------------------ builder

## A mesh builder (packed arrays, appended in place). commit() -> ArrayMesh (auto-LOD via GM).
class MB extends RefCounted:
	const G = preload("res://scripts/gfx_mesh.gd")
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func tri3(p0: Vector3, p1: Vector3, p2: Vector3, c0: Color, c1: Color, c2: Color, nrm: Vector3) -> void:
		var k := v.size()
		if (p2 - p0).cross(p1 - p0).dot(nrm) < 0.0:
			v.append(p0)
			v.append(p2)
			v.append(p1)
			c.append(c0)
			c.append(c2)
			c.append(c1)
		else:
			v.append(p0)
			v.append(p1)
			v.append(p2)
			c.append(c0)
			c.append(c1)
			c.append(c2)
		n.append(nrm)
		n.append(nrm)
		n.append(nrm)
		i.append(k)
		i.append(k + 1)
		i.append(k + 2)

	func quad4(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, c0: Color, c1: Color, c2: Color, c3: Color, nrm: Vector3) -> void:
		tri3(p0, p1, p2, c0, c1, c2, nrm)
		tri3(p0, p2, p3, c0, c2, c3, nrm)

	## append a primitive (Box/Sphere/CylinderMesh) or any mesh's surface 0
	func prim(mesh: Mesh, xf: Transform3D, col: Color) -> void:
		var arr: Array
		var cn: Array = G._canon(mesh)
		if cn.is_empty():
			arr = G.arrays(mesh)
		else:
			arr = cn[0]
			xf = xf * Transform3D(Basis.from_scale(cn[1]), Vector3.ZERO)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var nb := xf.basis.inverse().transposed()
		var flip := xf.basis.determinant() < 0.0
		var base := v.size()
		for k in verts.size():
			v.append(xf * verts[k])
			n.append((nb * norms[k]).normalized() if norms.size() > k else Vector3.UP)
			c.append(col)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx == null or (idx as PackedInt32Array).size() == 0:
			for k in verts.size() / 3:
				if flip:
					i.append_array([base + k * 3, base + k * 3 + 2, base + k * 3 + 1])
				else:
					i.append_array([base + k * 3, base + k * 3 + 1, base + k * 3 + 2])
		else:
			var pi: PackedInt32Array = idx
			for k in pi.size() / 3:
				if flip:
					i.append_array([base + pi[k * 3], base + pi[k * 3 + 2], base + pi[k * 3 + 1]])
				else:
					i.append_array([base + pi[k * 3], base + pi[k * 3 + 1], base + pi[k * 3 + 2]])

	## move/rotate everything added from vertex `from` on (used to tilt a finished piece)
	func xform_from(from: int, xf: Transform3D) -> void:
		var nb := xf.basis.inverse().transposed()
		for k in range(from, v.size()):
			v[k] = xf * v[k]
			n[k] = (nb * n[k]).normalized()

	func empty() -> bool:
		return v.size() == 0

	func commit() -> ArrayMesh:
		return G.commit({"v": v, "n": n, "c": c, "i": i})


static func begin() -> MB:
	return MB.new()


## the faint grit texture shared by every kit piece (triplanar, so no UVs needed)
static func grit_tex() -> Texture2D:
	if _grit == null:
		var nt := NoiseTexture2D.new()
		nt.width = 128
		nt.height = 128
		nt.seamless = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.03
		fn.fractal_octaves = 2
		fn.seed = 7
		nt.noise = fn
		var g := Gradient.new()
		g.set_color(0, Color(0.9, 0.89, 0.9))
		g.set_color(1, Color(1.0, 1.0, 1.0))
		nt.color_ramp = g
		_grit = nt
	return _grit


## the kit's toon material: vertex colours x grit, toon light, optional ink hull (shared)
static func mat(ink: bool = true) -> StandardMaterial3D:
	var key := "kit|%s" % ink
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.8
	m.metallic_specular = 0.25
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.55
	m.albedo_texture = grit_tex()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.16, 0.16, 0.16)   # one tile = ~6 m: soft blotches, never a speckle
	if ink:
		m.next_pass = bold_ink()
	_mats[key] = m
	return m


## a slightly heavier ink hull than the characters' (0.035): big set shapes read chunky and
## graphic, while heroes and foes keep their own finer line
static func bold_ink() -> StandardMaterial3D:
	if _mats.has("bold_ink"):
		return _mats["bold_ink"]
	var o: StandardMaterial3D = Toon.outline_mat().duplicate()
	o.grow_amount = 0.055
	_mats["bold_ink"] = o
	return o


## backdrops: unshaded vertex colours (calm, hazy, no light bands), no shadows
static func haze_mat() -> StandardMaterial3D:
	if _mats.has("haze"):
		return _mats["haze"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_receive_shadows = true
	_mats["haze"] = m
	return m


## near backdrop layer: soft toon light (some form), no ink, no grit
static func near_mat() -> StandardMaterial3D:
	if _mats.has("near"):
		return _mats["near"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.disable_receive_shadows = true
	_mats["near"] = m
	return m


## one MeshInstance3D from a builder (kit toon + ink by default)
static func out(parent: Node, b: MB, ink: bool = true, nm: String = "Art") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit()
	mi.material_override = mat(ink)
	parent.add_child(mi)
	return mi


static func place(parent: Node, mesh: Mesh, pos: Vector3 = Vector3.ZERO, ink: bool = true, nm: String = "Art") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat(ink)
	mi.position = pos
	parent.add_child(mi)
	return mi


# ------------------------------------------------------------------ shapes

## A box with chamfered edges. Top faces take `top`, the rest `side` with a grime gradient
## (darker toward the bottom by `grime`); the top bevels catch a bright highlight, so every edge
## reads like the heroes' chunky bevelled metal. `c` is the centre; xf moves the whole piece.
static func bevel_box(b: MB, c: Vector3, s: Vector3, top: Color, side: Color, bev: float = 0.08, grime: float = 0.3, xf: Transform3D = Transform3D.IDENTITY) -> void:
	var h := s * 0.5
	var e := clampf(bev, 0.0, minf(h.x, minf(h.y, h.z)) * 0.45)
	var nb := xf.basis.inverse().transposed()
	var cols := [top, side, grime]
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[ax] = sg
			var a1 := (ax + 1) % 3
			var a2 := (ax + 2) % 3
			var q: Array = []
			for uv in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = sg * h[ax]
				p[a1] = uv.x * (h[a1] - e)
				p[a2] = uv.y * (h[a2] - e)
				q.append(p)
			_bq(b, q, nrm, c, h, cols, xf, nb)
	if e <= 0.001:
		return
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var q: Array = []
				for sl in [-1.0, 1.0]:
					var pa := Vector3.ZERO
					pa[ax] = sl * (h[ax] - e)
					pa[a1] = s1 * h[a1]
					pa[a2] = s2 * (h[a2] - e)
					var pb := Vector3.ZERO
					pb[ax] = sl * (h[ax] - e)
					pb[a1] = s1 * (h[a1] - e)
					pb[a2] = s2 * h[a2]
					q.append(pa)
					q.append(pb)
				var nrm := Vector3.ZERO
				nrm[a1] = s1
				nrm[a2] = s2
				_bq(b, [q[0], q[2], q[3], q[1]], nrm.normalized(), c, h, cols, xf, nb)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var p0 := Vector3(sx * h.x, sy * (h.y - e), sz * (h.z - e))
				var p1 := Vector3(sx * (h.x - e), sy * h.y, sz * (h.z - e))
				var p2 := Vector3(sx * (h.x - e), sy * (h.y - e), sz * h.z)
				var nrm := Vector3(sx, sy, sz).normalized()
				var wn: Vector3 = (nb * nrm).normalized()
				b.tri3(xf * (c + p0), xf * (c + p1), xf * (c + p2), _bc(p0, nrm, h, cols), _bc(p1, nrm, h, cols), _bc(p2, nrm, h, cols), wn)


static func _bq(b: MB, q: Array, nrm: Vector3, c: Vector3, h: Vector3, cols: Array, xf: Transform3D, nb: Basis) -> void:
	var wn: Vector3 = (nb * nrm).normalized()
	var p0: Vector3 = q[0]
	var p1: Vector3 = q[1]
	var p2: Vector3 = q[2]
	var p3: Vector3 = q[3]
	b.quad4(xf * (c + p0), xf * (c + p1), xf * (c + p2), xf * (c + p3), _bc(p0, nrm, h, cols), _bc(p1, nrm, h, cols), _bc(p2, nrm, h, cols), _bc(p3, nrm, h, cols), wn)


static func _bc(p: Vector3, nrm: Vector3, h: Vector3, cols: Array) -> Color:
	var top: Color = cols[0]
	var side: Color = cols[1]
	var grime: float = cols[2]
	var t := clampf((p.y + h.y) / maxf(0.001, h.y * 2.0), 0.0, 1.0)
	if nrm.y > 0.75:
		return top
	if nrm.y > 0.2:
		return top.lerp(side, 0.3).lightened(0.2)          # top bevel: the catch-light
	if nrm.y < -0.75:
		return side.darkened(0.4 + grime * 0.3)
	var cc := side.darkened(grime * (1.0 - t))
	if nrm.y < -0.2:
		cc = cc.darkened(0.25)
	elif absf(nrm.x) > 0.2 and absf(nrm.z) > 0.2:
		cc = cc.lightened(0.07)                              # vertical bevels: a soft edge
	return cc


static func rect(b: MB, x0: float, y0: float, x1: float, y1: float, z: float, col: Color, col_bot = null) -> void:
	if x1 <= x0 or y1 <= y0:
		return
	var cb: Color = col_bot if col_bot is Color else col
	b.quad4(Vector3(x0, y0, z), Vector3(x0, y1, z), Vector3(x1, y1, z), Vector3(x1, y0, z), cb, col, col, cb, Vector3.BACK)


static func rect_top(b: MB, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	b.quad4(Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), col, col, col, col, Vector3.UP)


## camera-facing polygon (star-shaped around its centroid; fan triangulated)
static func poly(b: MB, pts: PackedVector2Array, z: float, col: Color, col_c = null) -> void:
	if pts.size() < 3:
		return
	var cen := Vector2.ZERO
	for p in pts:
		cen += p
	cen /= float(pts.size())
	var cc: Color = col_c if col_c is Color else col
	for k in pts.size():
		var a := pts[k]
		var d := pts[(k + 1) % pts.size()]
		b.tri3(Vector3(cen.x, cen.y, z), Vector3(a.x, a.y, z), Vector3(d.x, d.y, z), cc, col, col, Vector3.BACK)


## hex bolt head facing the camera (inked: reads like the heroes' rivets)
static func bolt(b: MB, x: float, y: float, z: float, r: float, col: Color) -> void:
	b.prim(Toon.cyl_mesh(r * 0.82, r, r * 0.55, 6), GM.xf(Vector3(x, y, z + r * 0.18), Vector3(90, 0, 30)), col)


static func _clip_x(pts: PackedVector2Array, x0: float, x1: float) -> PackedVector2Array:
	var out := pts
	for side in 2:
		var src := out
		out = PackedVector2Array()
		if src.is_empty():
			break
		for k in src.size():
			var a := src[k]
			var d := src[(k + 1) % src.size()]
			var ina := a.x >= x0 if side == 0 else a.x <= x1
			var ind := d.x >= x0 if side == 0 else d.x <= x1
			var lim := x0 if side == 0 else x1
			if ina:
				out.append(a)
			if ina != ind and absf(d.x - a.x) > 0.00001:
				var t := (lim - a.x) / (d.x - a.x)
				out.append(a.lerp(d, t))
	return out


static func hazard(b: MB, x0: float, y0: float, x1: float, y1: float, z: float, ca: Color, cb: Color, sw: float = 0.35) -> void:
	rect(b, x0, y0, x1, y1, z, cb)
	var hh := y1 - y0
	var x := x0 - hh - fposmod(x0, sw * 2.0)
	while x < x1:
		var pts := PackedVector2Array([Vector2(x, y0), Vector2(x + hh, y1), Vector2(x + hh + sw, y1), Vector2(x + sw, y0)])
		var cl := _clip_x(pts, x0, x1)
		if cl.size() >= 3:
			poly(b, cl, z + 0.004, ca)
		x += sw * 2.0


static func vent(b: MB, x0: float, y0: float, x1: float, y1: float, z: float, frame: Color, slot: Color) -> void:
	rect(b, x0, y0, x1, y1, z, frame.lightened(0.08), frame.darkened(0.1))
	var fw := minf(0.09, (y1 - y0) * 0.15)
	rect(b, x0 + fw, y0 + fw, x1 - fw, y1 - fw, z + 0.003, slot)
	var n := maxi(2, int((y1 - y0) / 0.16))
	var step := (y1 - y0 - fw * 2.0) / float(n)
	for k in n:
		var yy := y0 + fw + step * (k + 0.5)
		rect(b, x0 + fw, yy - step * 0.18, x1 - fw, yy + step * 0.18, z + 0.006, frame.darkened(0.05), frame.darkened(0.3))


static func chip(b: MB, rng: RandomNumberGenerator, x: float, y: float, r: float, z: float, under: Color, edge: Color) -> void:
	var n := rng.randi_range(5, 8)
	var pts := PackedVector2Array()
	var pe := PackedVector2Array()
	var a0 := rng.randf() * TAU
	for k in n:
		var a := a0 + TAU * float(k) / float(n)
		var rr := r * rng.randf_range(0.45, 1.0)
		var dv := Vector2(cos(a), sin(a) * 0.75)
		pts.append(Vector2(x, y) + dv * rr)
		pe.append(Vector2(x, y) + dv * (rr + 0.045) + Vector2(0.02, -0.03))
	poly(b, pe, z, edge)
	poly(b, pts, z + 0.003, under)


static func crack(b: MB, rng: RandomNumberGenerator, x: float, y: float, ln: float, z: float, col: Color) -> void:
	var p := Vector2(x, y)
	var seg := rng.randi_range(3, 5)
	var w := 0.055
	for k in seg:
		var q := p + Vector2(rng.randf_range(-0.35, 0.35), -ln / float(seg))
		var d := (q - p).normalized()
		var nn := Vector2(-d.y, d.x) * w * (1.0 - float(k) / float(seg) * 0.6)
		b.quad4(Vector3(p.x - nn.x, p.y - nn.y, z), Vector3(p.x + nn.x, p.y + nn.y, z), Vector3(q.x + nn.x * 0.7, q.y + nn.y * 0.7, z), Vector3(q.x - nn.x * 0.7, q.y - nn.y * 0.7, z), col, col, col, col, Vector3.BACK)
		p = q


static func stone(b: MB, pos: Vector3, r: float, col: Color, rng: RandomNumberGenerator, depth: float = 0.5) -> void:
	b.prim(Toon.sphere_mesh(1.0, -1.0, 7, 4), GM.xf(pos, Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 60), rng.randf_range(-25, 25)), Vector3(r * rng.randf_range(1.0, 1.4), r * rng.randf_range(0.65, 0.9), r * depth)), col)


# ------------------------------------------------------------------ recipes

const _NEED := ["ground", "top", "rock", "plat", "plat_top", "wall", "trim", "accent"]

## Callers sometimes pass a partial style (e.g. a boss's {"plat", "plat_top"}):
## fill any missing colour from the ones given so the recipes never crash.
static func _full(st: Dictionary) -> Dictionary:
	var ok := true
	for k in _NEED:
		if not st.has(k):
			ok = false
			break
	if ok:
		return st
	var s := st.duplicate()
	var base: Color = s.get("plat", s.get("ground", s.get("wall", Color("9a8a7a"))))
	var hi: Color = s.get("plat_top", s.get("top", base.lightened(0.25)))
	for k in _NEED:
		if not s.has(k):
			match k:
				"top", "plat_top", "trim", "accent":
					s[k] = hi
				_:
					s[k] = base
	return s


static func look(st: Dictionary) -> Dictionary:
	st = _full(st)
	var L := {"lip": "grass", "face": "strata", "plat": "wood"}
	match String(st.get("biome", "")):
		"city":
			L = {"lip": "brass", "face": "deco", "plat": "deco"}
		"trench":
			L = {"lip": "crust", "face": "rock", "plat": "rock"}
		"launch":
			L = {"lip": "steel", "face": "panels", "plat": "girder"}
		"station":
			L = {"lip": "deck", "face": "panels", "plat": "panel"}
		"moon":
			L = {"lip": "regolith", "face": "rock", "plat": "panel"}
		"core":
			L = {"lip": "slime", "face": "flesh", "plat": "flesh"}
		"desert":
			L = {"lip": "dune", "face": "strata", "plat": "rock"}
	var o = st.get("art")
	if o is Dictionary:
		L.merge(o, true)
	return L


## A style for rock islands / outcrops built with Kit.ground / Kit.slope / Kit.block in the
## same biome: dark st.rock body, a pale rock_top, weathered "mesa" lip.
static func rock_style(st: Dictionary) -> Dictionary:
	st = _full(st)
	var d := st.duplicate()
	var rk: Color = st["rock"]
	d["ground"] = rk
	d["wall"] = rk
	d["top"] = st.get("rock_top", rk.lightened(0.45))
	d["art"] = {"lip": "mesa", "face": "strata", "plat": "rock"}
	return d


static func _seed(a: float, b: float, s: String) -> int:
	return hash("%.2f|%.2f|%s" % [a, b, s])


## a colour a little greyer and lighter: bolts and trims on any face
static func _metal(c: Color) -> Color:
	return c.lerp(Color(0.82, 0.83, 0.86), 0.45)


# ------------------------------------------------------------------ ground

## Visuals of a ground run (collision is the kit's). Body with a grime gradient, a per-biome lip
## (the brightest strip: the play plane pops), a shadow band under the lip and face detail.
static func ground_vis(body: Node3D, x0: float, x1: float, top_y: float, d: float, st: Dictionary) -> void:
	st = _full(st)
	_note_run(body.get_parent(), x0 + body.position.x, x1 + body.position.x, top_y + body.position.y)
	var L := look(st)
	var b := MB.new()
	var w := x1 - x0
	var xc := (x0 + x1) * 0.5
	var zc := (ZF + ZB) * 0.5
	var face: Color = st["ground"]
	var top: Color = st["top"]
	bevel_box(b, Vector3(xc, top_y - 0.35 - (d - 0.35) * 0.5, zc), Vector3(w, d - 0.35, ZF - ZB), face, face, 0.14, 0.62)
	var seed_v := _seed(x0, top_y, String(st.get("biome", "")))
	_lip(b, L, st, x0, x1, top_y, seed_v, Transform3D.IDENTITY, 1)
	out(body, b, true, "GroundLook")
	# the detail goes in ~24 m chunks: each culls on its own, casts no shadow
	var tfn := func(_x: float) -> float: return top_y - 0.42
	var n := maxi(1, int(ceilf(w / CHUNK)))
	for k in n:
		var cx0 := x0 + w * float(k) / float(n)
		var cx1 := x0 + w * float(k + 1) / float(n)
		var bd := MB.new()
		_face(bd, L, st, maxf(cx0, x0 + 0.12), minf(cx1, x1 - 0.12), tfn, top_y - minf(d, FACE_DEPTH + 0.4), ZF + DZ, face, seed_v, seed_v + k * 7919)
		_lip(bd, L, st, cx0, cx1, top_y, seed_v + k * 7919, Transform3D.IDENTITY, 2)
		_back_debris(bd, L, st, cx0, cx1, top_y, seed_v + k * 7919)
		if not bd.empty():
			var mi := out(body, bd, true, "GroundDetail%d" % k)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## the lip: the walk surface's edge. top_y is the walk height. Spans x0-0.05 .. x1+0.05.
## parts: 1 = the slab only, 2 = the trims/fringe only, 3 = both
static func _lip(b: MB, L: Dictionary, st: Dictionary, x0: float, x1: float, top_y: float, seed_v: int, tilt: Transform3D = Transform3D.IDENTITY, parts: int = 3) -> void:
	var top: Color = st["top"]
	var face: Color = st["ground"]
	var w := x1 - x0 + 0.1
	var xc := (x0 + x1) * 0.5
	var zc := (ZF + ZB) * 0.5
	var zl := ZF + 0.1 + DZ
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 11
	var kind := String(L["lip"])
	var side := top.darkened(0.16)
	match kind:
		"steel", "deck", "brass":
			side = _metal(face).darkened(0.12) if kind == "steel" else top.darkened(0.22)
		"slime":
			side = top.darkened(0.1)
	var start := b.v.size()
	if parts & 1:
		bevel_box(b, Vector3(xc, top_y - 0.2, zc), Vector3(w, 0.42, ZF - ZB + 0.2), top, side, 0.1, 0.25)
	if not (parts & 2):
		if tilt != Transform3D.IDENTITY:
			b.xform_from(start, tilt)
		return
	# the soft shadow the lip casts on the face just under it (a depth cue)
	rect(b, x0, top_y - 0.85, x1, top_y - 0.42, ZF + DZ * 0.5, face.darkened(0.06), face.darkened(0.32))
	match kind:
		"grass":
			var x := x0 + 0.1
			var k := 0
			while x < x1 - 0.2:
				var ln := rng.randf_range(0.14, 0.4)
				var ww := rng.randf_range(0.28, 0.5)
				var cg := top.darkened(0.28) if k % 2 == 0 else top.darkened(0.12)
				b.tri3(Vector3(x, top_y - 0.38, zl), Vector3(x + ww, top_y - 0.38, zl), Vector3(x + ww * 0.5 + rng.randf_range(-0.08, 0.08), top_y - 0.38 - ln, zl), cg, cg, cg.darkened(0.15), Vector3.BACK)
				x += ww * rng.randf_range(0.7, 1.0)
				k += 1
			# a few blades at the BACK edge only (never in front of feet)
			var tx := x0 + rng.randf_range(0.5, 2.0)
			while tx < x1 - 0.3:
				var tz := ZB + rng.randf_range(0.2, 0.9)
				var th := rng.randf_range(0.25, 0.45)
				b.tri3(Vector3(tx - 0.16, top_y, tz), Vector3(tx + 0.16, top_y, tz), Vector3(tx + rng.randf_range(-0.1, 0.1), top_y + th, tz), top.darkened(0.2), top.darkened(0.2), top.lightened(0.1), Vector3.BACK)
				tx += rng.randf_range(2.0, 5.0)
		"brass":
			rect(b, x0, top_y - 0.27, x1, top_y - 0.21, zl, top.darkened(0.45))
			var bx := ceilf(x0 / 1.5) * 1.5 + 0.75
			while bx < x1 - 0.2:
				bolt(b, bx, top_y - 0.12, zl, 0.055, top.lightened(0.25))
				bx += 1.5
		"steel", "deck":
			var bx2 := ceilf(x0 / 1.2) * 1.2 + 0.6
			while bx2 < x1 - 0.2:
				bolt(b, bx2, top_y - 0.21, zl, 0.06, _metal(face).lightened(0.15))
				bx2 += 1.2
			if kind == "deck":
				var tr: Color = (st["trim"] as Color).lerp(face, 0.35)
				rect(b, x0, top_y - 0.36, x1, top_y - 0.31, zl, tr)
			else:
				# tread plates on the top face, far half only (never a busy pattern under feet)
				var tx2 := ceilf(x0 / 0.6) * 0.6
				while tx2 < x1 - 0.2:
					b.quad4(Vector3(tx2, top_y + DZ, ZB + 0.3), Vector3(tx2 + 0.08, top_y + DZ, ZB + 0.3), Vector3(tx2 + 0.38, top_y + DZ, ZB + 0.9), Vector3(tx2 + 0.3, top_y + DZ, ZB + 0.9), top.darkened(0.14), top.darkened(0.14), top.darkened(0.14), top.darkened(0.14), Vector3.UP)
					tx2 += 0.6
		"crust", "regolith":
			var cx := x0 + rng.randf_range(0.1, 0.6)
			while cx < x1 - 0.3:
				var r := rng.randf_range(0.22, 0.42)
				var cc := top.darkened(rng.randf_range(0.0, 0.2)) if kind == "crust" else top.lerp(face, rng.randf_range(0.0, 0.35))
				b.prim(Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(cx, top_y - 0.3, ZF + 0.04), Vector3(0, 0, rng.randf_range(-10, 10)), Vector3(r * 1.4, r * 0.75, 0.22)), cc)
				cx += r * rng.randf_range(1.6, 2.6)
		"mesa":
			# weathered rock top: a pale stripe under the lip, dark cracks and a few pebbles at the back
			rect(b, x0, top_y - 0.62, x1, top_y - 0.5, ZF + DZ, top.lerp(face, 0.25))
			var kx := x0 + rng.randf_range(0.4, 1.5)
			while kx < x1 - 0.3:
				rect(b, kx, top_y - 0.38, kx + 0.07, top_y - 0.05, zl, face.darkened(0.3))
				kx += rng.randf_range(1.2, 2.6)
			var px := x0 + rng.randf_range(0.5, 2.0)
			while px < x1 - 0.4:
				stone(b, Vector3(px, top_y + 0.04, ZB + rng.randf_range(0.3, 0.9)), rng.randf_range(0.12, 0.22), face.lerp(top, 0.4), rng, 0.8)
				px += rng.randf_range(2.5, 5.0)
		"dune":
			# soft wind-blown sand lip spilling over the edge, ripples on the far half of the top only
			var sx := x0 + rng.randf_range(0.0, 0.5)
			while sx < x1 - 0.4:
				var sr := rng.randf_range(0.5, 1.0)
				b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 4), GM.xf(Vector3(sx, top_y - 0.32, ZF + 0.02), Vector3.ZERO, Vector3(sr * 1.6, sr * 0.32, 0.2)), top.darkened(rng.randf_range(0.04, 0.12)))
				sx += sr * rng.randf_range(2.0, 3.0)
			var rc := top.darkened(0.13)
			var rz := ZB + 0.35
			while rz < (ZB + ZF) * 0.5 - 0.6:
				var ph := rng.randf() * TAU
				var rx := x0
				while rx < x1 - 0.05:
					var rn := minf(rx + 0.8, x1)
					var w0 := sin(rx * 0.9 + ph) * 0.12
					var w1 := sin(rn * 0.9 + ph) * 0.12
					b.quad4(Vector3(rx, top_y + DZ, rz + w0), Vector3(rx, top_y + DZ, rz + w0 + 0.09), Vector3(rn, top_y + DZ, rz + w1 + 0.09), Vector3(rn, top_y + DZ, rz + w1), rc, rc, rc, rc, Vector3.UP)
					rx = rn
				rz += rng.randf_range(0.5, 0.75)
		"slime":
			rect(b, x0, top_y - 0.12, x1, top_y - 0.06, zl, top.lightened(0.4))
			var dx := x0 + rng.randf_range(0.3, 1.0)
			while dx < x1 - 0.3:
				var ln2 := rng.randf_range(0.3, 1.3)
				var rr := rng.randf_range(0.09, 0.16)
				b.prim(Toon.cyl_mesh(rr * 0.35, rr, ln2, 6), GM.xf(Vector3(dx, top_y - 0.38 - ln2 * 0.5, ZF + 0.06)), top.darkened(0.08))
				b.prim(Toon.sphere_mesh(rr * 1.25, -1.0, 6, 3), GM.xf(Vector3(dx, top_y - 0.38 - ln2, ZF + 0.06)), top.darkened(0.05))
				dx += rng.randf_range(0.8, 2.0)
	if tilt != Transform3D.IDENTITY:
		b.xform_from(start, tilt)


## detail on a camera-facing face between ytop(x) and ybot, at depth z
## seed_v: the whole run's (continuous bands line up across chunks); seed_c: this chunk's scatter
static func _face(b: MB, L: Dictionary, st: Dictionary, x0: float, x1: float, ytop: Callable, ybot: float, z: float, base: Color, seed_v: int, seed_c: int = -1) -> void:
	if x1 - x0 < 0.4:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_c if seed_c != -1 else seed_v
	var rb := RandomNumberGenerator.new()
	rb.seed = seed_v
	match String(L["face"]):
		"strata":
			_bands(b, x0, x1, ytop, ybot, z, base, rb, [[0.55, 1.1, 0.07], [1.9, 2.7, 0.12], [3.4, 4.5, 0.18]])
			_stones(b, x0, x1, ytop, ybot, base.lerp(st["rock"], 0.55), rng, 2.4, 5.2)
			var cx := x0 + rng.randf_range(2.0, 6.0)
			while cx < x1 - 1.0:
				var ty: float = ytop.call(cx) - rng.randf_range(0.5, 1.2)
				if ty - 1.2 > ybot:
					crack(b, rng, cx, ty, rng.randf_range(0.6, 1.2), z + 0.004, base.darkened(0.35))
				cx += rng.randf_range(7.0, 14.0)
		"rock":
			_bands(b, x0, x1, ytop, ybot, z, base, rb, [[0.5, 1.3, 0.1], [2.2, 3.3, 0.16]])
			_stones(b, x0, x1, ytop, ybot, base.lightened(0.1), rng, 2.2, 4.8)
			var moon := String(st.get("biome", "")) == "moon"
			var px := x0 + rng.randf_range(1.0, 3.0)
			while px < x1 - 0.8:
				var py: float = ytop.call(px) - rng.randf_range(0.9, 3.4)
				var r := rng.randf_range(0.25, 0.55)
				if py - r > ybot and py + r < float(ytop.call(px)) - 0.2:
					if moon:
						_crater(b, px, py, r, z + 0.004, base)
					else:
						for k in rng.randi_range(3, 5):
							b.prim(Toon.sphere_mesh(1.0, -1.0, 6, 3), GM.xf(Vector3(px + rng.randf_range(-r, r), py + rng.randf_range(-r, r) * 0.6, z)), base.lerp(st["accent"], 0.18).lightened(0.12))
				px += rng.randf_range(3.0, 7.0)
		"panels":
			_panels(b, st, x0, x1, ytop, ybot, z, base, rng, 2.4 if String(st.get("biome", "")) == "station" else 3.0)
		"deco":
			_deco(b, st, x0, x1, ytop, ybot, z, base, rng)
		"flesh":
			_bands(b, x0, x1, ytop, ybot, z, base, rb, [[0.7, 1.6, 0.1], [2.6, 3.6, 0.16]])
			var vx := x0 + rng.randf_range(0.5, 2.5)
			while vx < x1 - 0.5:
				var vy: float = ytop.call(vx) - 0.3
				var p := Vector2(vx, vy)
				var ln := rng.randf_range(1.6, 3.4)
				var segs := 5
				var vc: Color = base.lerp(Color("c04a8a"), 0.35)
				for k in segs:
					var q := p + Vector2(rng.randf_range(-0.45, 0.45), -ln / float(segs))
					if q.y < ybot + 0.1:
						break
					var ww := 0.09 * (1.0 - float(k) / float(segs) * 0.5)
					b.quad4(Vector3(p.x - ww, p.y, z), Vector3(p.x + ww, p.y, z), Vector3(q.x + ww * 0.8, q.y, z), Vector3(q.x - ww * 0.8, q.y, z), vc, vc, vc, vc, Vector3.BACK)
					p = q
				var bx: float = vx + rng.randf_range(-1.0, 1.0)
				var by: float = float(ytop.call(vx)) - rng.randf_range(1.0, 2.8)
				if by > ybot + 0.4:
					b.prim(Toon.sphere_mesh(1.0, -1.0, 7, 4), GM.xf(Vector3(bx, by, z), Vector3.ZERO, Vector3.ONE * rng.randf_range(0.12, 0.24) * Vector3(1, 1, 0.6)), base.lightened(0.28).lerp(Color("ff8ac8"), 0.25))
				vx += rng.randf_range(2.5, 5.0)


static func _bands(b: MB, x0: float, x1: float, ytop: Callable, ybot: float, z: float, base: Color, rng: RandomNumberGenerator, bands: Array) -> void:
	var step := 1.0
	for bd in bands:
		var p1 := rng.randf() * TAU
		var p2 := rng.randf() * TAU
		var p3 := rng.randf() * TAU
		var col := base.darkened(float(bd[2]))
		var x := x0
		while x < x1 - 0.01:
			var xn := minf(x + step, x1)
			var t0: float = float(ytop.call(x))
			var t1: float = float(ytop.call(xn))
			var a0 := minf(t0 - float(bd[0]) + 0.13 * sin(x * 0.7 + p1) + 0.07 * sin(x * 1.9 + p2), t0 - 0.06)
			var a1 := minf(t1 - float(bd[0]) + 0.13 * sin(xn * 0.7 + p1) + 0.07 * sin(xn * 1.9 + p2), t1 - 0.06)
			var b0 := maxf(t0 - float(bd[1]) + 0.12 * sin(x * 0.6 + p3), ybot)
			var b1 := maxf(t1 - float(bd[1]) + 0.12 * sin(xn * 0.6 + p3), ybot)
			if a0 > b0 + 0.02 and a1 > b1 + 0.02:
				b.quad4(Vector3(x, b0, z), Vector3(x, a0, z), Vector3(xn, a1, z), Vector3(xn, b1, z), col.darkened(0.05), col, col, col.darkened(0.05), Vector3.BACK)
			x = xn


static func _stones(b: MB, x0: float, x1: float, ytop: Callable, ybot: float, col: Color, rng: RandomNumberGenerator, gap0: float, gap1: float) -> void:
	var x := x0 + rng.randf_range(0.5, gap0)
	while x < x1 - 0.5:
		var r := rng.randf_range(0.16, 0.36)
		var y: float = float(ytop.call(x)) - rng.randf_range(0.65, 3.6)
		if y - r > ybot and y + r < float(ytop.call(x)) - 0.1:
			stone(b, Vector3(x, y, ZF - r * 0.05), r, col.darkened(rng.randf_range(0.0, 0.15)), rng, 0.45)
		x += rng.randf_range(gap0, gap1)


static func _crater(b: MB, x: float, y: float, r: float, z: float, base: Color) -> void:
	var rim := PackedVector2Array()
	var pit := PackedVector2Array()
	for k in 10:
		var a := TAU * float(k) / 10.0
		rim.append(Vector2(x + cos(a) * r * 1.15, y + sin(a) * r * 0.62 + 0.04))
		pit.append(Vector2(x + cos(a) * r, y + sin(a) * r * 0.5))
	poly(b, rim, z, base.lightened(0.14))
	poly(b, pit, z + 0.003, base.darkened(0.2), base.darkened(0.32))


static func _panels(b: MB, st: Dictionary, x0: float, x1: float, ytop: Callable, ybot: float, z: float, base: Color, rng: RandomNumberGenerator, P: float) -> void:
	var seam := base.darkened(0.4)
	var hi := base.lightened(0.14)
	var boltc := _metal(base).lightened(0.05)
	var k0 := int(ceilf(x0 / P))
	var k1 := int(floorf(x1 / P))
	var rows := [1.75, 3.55]
	# vertical seams (world-aligned, so neighbouring runs line up)
	for k in range(k0, k1 + 1):
		var sx := float(k) * P
		if sx - x0 < 0.15 or x1 - sx < 0.15:
			continue
		var ty: float = float(ytop.call(sx))
		var lo := maxf(ybot, ty - FACE_DEPTH)
		rect(b, sx - 0.035, lo, sx + 0.03, ty, z, seam)
		rect(b, sx + 0.03, lo, sx + 0.075, ty, z, hi)
	# horizontal seams
	for ry in rows:
		var x := x0
		while x < x1 - 0.01:
			var xn := minf(x1, x + 2.0)
			var y0: float = float(ytop.call(x)) - float(ry)
			var y1: float = float(ytop.call(xn)) - float(ry)
			if y0 > ybot + 0.1 and y1 > ybot + 0.1:
				b.quad4(Vector3(x, y0 - 0.035, z), Vector3(x, y0 + 0.035, z), Vector3(xn, y1 + 0.035, z), Vector3(xn, y1 - 0.035, z), seam, seam, seam, seam, Vector3.BACK)
				b.quad4(Vector3(x, y0 - 0.08, z), Vector3(x, y0 - 0.035, z), Vector3(xn, y1 - 0.035, z), Vector3(xn, y1 - 0.08, z), hi, hi, hi, hi, Vector3.BACK)
			x = xn
	# per panel: corner bolts, a vent now and then, chipped paint, a rust run
	for k in range(k0 - 1, k1 + 1):
		var px0 := maxf(x0, float(k) * P)
		var px1 := minf(x1, float(k + 1) * P)
		if px1 - px0 < 0.8:
			continue
		var ty0: float = float(ytop.call(px0))
		var ty1: float = float(ytop.call(px1))
		var tyl := minf(ty0, ty1)
		for by in [0.3, float(rows[0]) - 0.28, float(rows[0]) + 0.3]:
			for bx in [px0 + 0.24, px1 - 0.24]:
				var yy: float = float(ytop.call(bx)) - float(by)
				if yy > ybot + 0.15:
					bolt(b, bx, yy, z, 0.065, boltc)
		var hsh := absi(hash(k * 31 + int(st.get("biome", "").length())))
		if hsh % 3 == 1 and px1 - px0 > 1.9 and tyl - 1.45 > ybot:
			var vc := (px0 + px1) * 0.5
			vent(b, vc - 0.6, tyl - 1.4, vc + 0.6, tyl - 0.72, z + 0.002, base.darkened(0.12), base.darkened(0.6))
		elif hsh % 3 == 2 and tyl - 1.5 > ybot:
			# a rust/grime run streaking down from a bolt
			var sx2 := px0 + 0.24
			rect(b, sx2 - 0.06, tyl - 1.5, sx2 + 0.06, tyl - 0.38, z + 0.002, base.darkened(0.22), base.darkened(0.02))
		if rng.randf() < 0.6:
			var cx := rng.randf_range(px0 + 0.3, px1 - 0.3)
			var cy: float = float(ytop.call(cx)) - rng.randf_range(0.5, 3.0)
			if cy - 0.35 > ybot:
				chip(b, rng, cx, cy, rng.randf_range(0.14, 0.3), z + 0.004, base.darkened(0.34), base.lightened(0.18))


static func _deco(b: MB, st: Dictionary, x0: float, x1: float, ytop: Callable, ybot: float, z: float, base: Color, rng: RandomNumberGenerator) -> void:
	var P := 4.0
	var brass: Color = (st["trim"] as Color).lerp(Color("b8863a"), 0.55).darkened(0.12)
	var seam := base.darkened(0.35)
	# a brass band under the lip
	var x := x0
	while x < x1 - 0.01:
		var xn := minf(x1, x + 2.0)
		var t0: float = float(ytop.call(x))
		var t1: float = float(ytop.call(xn))
		b.quad4(Vector3(x, t0 - 0.62, z), Vector3(x, t0 - 0.46, z), Vector3(xn, t1 - 0.46, z), Vector3(xn, t1 - 0.62, z), brass.lightened(0.1), brass.lightened(0.1), brass.lightened(0.1), brass.lightened(0.1), Vector3.BACK)
		x = xn
	var k0 := int(ceilf(x0 / P))
	var k1 := int(floorf(x1 / P))
	for k in range(k0, k1 + 1):
		var sx := float(k) * P
		if sx - x0 < 0.3 or x1 - sx < 0.3:
			continue
		var ty: float = float(ytop.call(sx))
		var lo := maxf(ybot, ty - FACE_DEPTH)
		rect(b, sx - 0.17, lo, sx + 0.17, ty - 0.62, z, brass, brass.darkened(0.3))
		rect(b, sx - 0.03, lo, sx + 0.03, ty - 0.62, z + 0.003, brass.darkened(0.35))
		bolt(b, sx, ty - 0.85, z + 0.003, 0.07, brass.lightened(0.25))
	for k in range(k0 - 1, k1 + 1):
		var px0 := maxf(x0, float(k) * P) + 0.45
		var px1 := minf(x1, float(k + 1) * P) - 0.45
		if px1 - px0 < 1.2:
			continue
		var ty0 := minf(float(ytop.call(px0)), float(ytop.call(px1)))
		var lo2 := maxf(ybot + 0.2, ty0 - 3.6)
		if ty0 - 1.0 - lo2 < 0.6:
			continue
		rect(b, px0, lo2, px1, ty0 - 1.0, z, base.darkened(0.1), base.darkened(0.2))
		rect(b, px0, ty0 - 1.06, px1, ty0 - 1.0, z + 0.002, base.lightened(0.15))
		rect(b, px0, lo2, px0 + 0.05, ty0 - 1.0, z + 0.002, seam)
		# a deco chevron (sunburst stub) near the top of the panel
		var mx := (px0 + px1) * 0.5
		poly(b, PackedVector2Array([Vector2(mx - 0.55, ty0 - 1.15), Vector2(mx + 0.55, ty0 - 1.15), Vector2(mx, ty0 - 1.6)]), z + 0.004, brass.darkened(0.1))
		if rng.randf() < 0.45:
			chip(b, rng, rng.randf_range(px0 + 0.3, px1 - 0.3), rng.randf_range(lo2 + 0.4, ty0 - 1.8), rng.randf_range(0.14, 0.26), z + 0.006, base.darkened(0.3), base.lightened(0.16))


## low, sparse rubble behind the play plane on the ground's top (never in front of heroes)
static func _back_debris(b: MB, L: Dictionary, st: Dictionary, x0: float, x1: float, top_y: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v + 99
	var face: Color = st["ground"]
	var top: Color = st["top"]
	var x := x0 + rng.randf_range(2.0, 7.0)
	while x < x1 - 1.0:
		var z := rng.randf_range(ZB + 0.35, -2.2)
		match String(L["face"]):
			"panels", "deco":
				# a bolt-studded deck plate seam + a dropped panel or pipe stub
				if rng.randf() < 0.5:
					bevel_box(b, Vector3(x, top_y + 0.09, z), Vector3(rng.randf_range(0.6, 1.1), 0.18, 0.5), _metal(face), _metal(face).darkened(0.1), 0.04, 0.2)
				else:
					b.prim(Toon.cyl_mesh(0.13, 0.13, rng.randf_range(0.8, 1.6), 8), GM.xf(Vector3(x, top_y + 0.13, z), Vector3(0, rng.randf_range(-30, 30), 90)), _metal(face).darkened(0.15))
			"flesh":
				b.prim(Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(x, top_y, z), Vector3.ZERO, Vector3(0.45, 0.28, 0.35)), top.darkened(0.15))
			_:
				for k in rng.randi_range(1, 3):
					stone(b, Vector3(x + k * 0.35, top_y + 0.05, z + rng.randf_range(-0.2, 0.2)), rng.randf_range(0.12, 0.24), (st["rock"] as Color).lerp(top, 0.25), rng, 0.8)
		x += rng.randf_range(7.0, 15.0)


# ------------------------------------------------------------------ slope

static func slope_vis(body: Node3D, x0: float, y0: float, x1: float, y1: float, yb: float, st: Dictionary) -> void:
	st = _full(st)
	var L := look(st)
	var b := MB.new()
	var face: Color = st["ground"]
	var zf := ZF
	var y0d := y0 - 0.38
	var y1d := y1 - 0.38
	var dark := face.darkened(0.6)
	# front face with a grime gradient (top bright, bottom dark): two bands so the top 4 m read
	var c4 := face.darkened(0.25)
	var y0m := maxf(yb, y0d - 4.0)
	var y1m := maxf(yb, y1d - 4.0)
	b.quad4(Vector3(x0, y0m, zf), Vector3(x0, y0d, zf), Vector3(x1, y1d, zf), Vector3(x1, y1m, zf), c4, face, face, c4, Vector3.BACK)
	b.quad4(Vector3(x0, yb, zf), Vector3(x0, y0m, zf), Vector3(x1, y1m, zf), Vector3(x1, yb, zf), dark, c4, c4, dark, Vector3.BACK)
	var tfn := func(x: float) -> float: return lerpf(y0d, y1d, clampf((x - x0) / maxf(0.01, x1 - x0), 0.0, 1.0)) - 0.05
	var seed_v := _seed(x0, y0, String(st.get("biome", "")) + "s")
	_face_shadow(b, x0, x1, tfn, yb, zf + DZ * 0.5, face)
	_face(b, L, st, x0 + 0.15, x1 - 0.15, tfn, maxf(yb, minf(y0d, y1d) - FACE_DEPTH), zf + DZ, face, seed_v)
	# the sloped lip: a bevelled slab tilted along the ramp (same spot as before)
	var dx := x1 - x0
	var dy := y1 - y0
	var ln := sqrt(dx * dx + dy * dy)
	var ang := atan2(dy, dx)
	var xf := Transform3D(Basis(Vector3.BACK, ang), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.2, 0.0))
	var lst := st.duplicate()
	var hl := ln * 0.5 + 0.15
	_lip(b, L, lst, -hl, hl, 0.2, seed_v, xf)
	out(body, b)


static func _face_shadow(b: MB, x0: float, x1: float, ytop: Callable, ybot: float, z: float, face: Color) -> void:
	var x := x0
	while x < x1 - 0.01:
		var xn := minf(x1, x + 3.0)
		var t0: float = float(ytop.call(x))
		var t1: float = float(ytop.call(xn))
		if t0 - 0.45 > ybot and t1 - 0.45 > ybot:
			b.quad4(Vector3(x, t0 - 0.45, z), Vector3(x, t0, z), Vector3(xn, t1, z), Vector3(xn, t1 - 0.45, z), face.darkened(0.3), face.darkened(0.06), face.darkened(0.06), face.darkened(0.3), Vector3.BACK)
		x = xn


# ------------------------------------------------------------------ block / wall

## a solid block (x, y bottom-left). The look: bevelled body (grime toward the base), a cap in
## the lip colour, and face detail fitted to its size and the biome.
static func block_vis(body: Node3D, x: float, y: float, w: float, h: float, st: Dictionary, c: Color, zd: float, is_wall: bool = false) -> void:
	st = _full(st)
	var L := look(st)
	var b := MB.new()
	var top: Color = st["top"]
	var bev := clampf(minf(w, h) * 0.08, 0.04, 0.16)
	bevel_box(b, Vector3(x + w * 0.5, y + h * 0.5, 0), Vector3(w, h, zd), c, c, bev, 0.42 if h > 1.2 else 0.25)
	var capt := 0.3
	var cap_side := top.darkened(0.18)
	if String(L["lip"]) in ["steel", "deck", "brass"]:
		cap_side = top.darkened(0.25)
	bevel_box(b, Vector3(x + w * 0.5, y + h - capt * 0.5, 0), Vector3(w + 0.08, capt, zd + 0.08), top, cap_side, 0.07, 0.2)
	var z := zd * 0.5 + DZ
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(x, y, String(st.get("biome", "")) + "b")
	var tfn := func(_x: float) -> float: return y + h - capt
	var fx0 := x + bev + 0.05
	var fx1 := x + w - bev - 0.05
	var ytop := y + h - capt
	var fk := String(L["face"])
	if h - capt < 0.5 or w < 0.6:
		pass
	elif fk == "panels" or fk == "deco" or is_wall:
		var seam := c.darkened(0.38)
		var hi := c.lightened(0.14)
		var boltc := _metal(c)
		# an inset frame: the classic riveted plate
		var m := minf(0.2, minf(w, h) * 0.12)
		var ix0 := fx0 + m
		var ix1 := fx1 - m
		var iy0 := y + bev + m
		var iy1 := ytop - m
		if ix1 - ix0 > 0.4 and iy1 - iy0 > 0.3:
			rect(b, ix0, iy1 - 0.05, ix1, iy1, z, seam)
			rect(b, ix0, iy0, ix1, iy0 + 0.05, z, hi)
			rect(b, ix0, iy0, ix0 + 0.05, iy1, z, seam)
			rect(b, ix1 - 0.05, iy0, ix1, iy1, z, hi)
			var bs := 0.05 if minf(w, h) < 1.2 else 0.065
			for bx in [ix0 + 0.14, ix1 - 0.14]:
				for by in [iy0 + 0.14, iy1 - 0.14]:
					bolt(b, bx, by, z, bs, boltc)
			# tall walls: a seam + bolts every 2 m
			if iy1 - iy0 > 3.0:
				var sy := iy0 + 2.0
				while sy < iy1 - 0.8:
					rect(b, ix0, sy - 0.03, ix1, sy + 0.03, z, seam)
					rect(b, ix0, sy - 0.07, ix1, sy - 0.03, z, hi)
					for bx2 in [ix0 + 0.14, ix1 - 0.14]:
						bolt(b, bx2, sy + 0.16, z, bs, boltc)
					sy += 2.0
			# wide blocks: vertical seams every ~2.5 m
			if ix1 - ix0 > 3.5:
				var nseg := int(round((ix1 - ix0) / 2.5))
				for k in range(1, nseg):
					var sx := ix0 + (ix1 - ix0) * float(k) / float(nseg)
					rect(b, sx - 0.03, iy0, sx + 0.03, iy1, z, seam)
					bolt(b, sx + 0.16, iy1 - 0.14, z, bs, boltc)
			if w * h > 4.0 and rng.randf() < 0.7:
				var vx := (ix0 + ix1) * 0.5
				var vw := minf(0.6, (ix1 - ix0) * 0.3)
				var vy := iy0 + (iy1 - iy0) * 0.62
				if vy + 0.25 < iy1 - 0.2:
					vent(b, vx - vw, vy - 0.22, vx + vw, vy + 0.22, z + 0.002, c.darkened(0.1), c.darkened(0.6))
			for k in int(clampf(w * h / 3.0, 1.0, 4.0)):
				if rng.randf() < 0.7:
					chip(b, rng, rng.randf_range(ix0 + 0.2, ix1 - 0.2), rng.randf_range(iy0 + 0.2, iy1 - 0.2), rng.randf_range(0.1, 0.22), z + 0.004, c.darkened(0.34), c.lightened(0.18))
	else:
		# natural: strata, a crack and a few stones
		_bands(b, fx0, fx1, tfn, y + bev, z, c, rng, [[0.35, 0.8, 0.08], [1.4, 2.1, 0.14]])
		if h > 1.4:
			crack(b, rng, rng.randf_range(fx0 + 0.3, fx1 - 0.3), ytop - 0.2, minf(1.4, h * 0.5), z + 0.004, c.darkened(0.4))
		var sx2 := fx0 + rng.randf_range(0.3, 1.2)
		while sx2 < fx1 - 0.3:
			var r := rng.randf_range(0.12, 0.24)
			var sy2 := rng.randf_range(y + bev + r + 0.1, ytop - r - 0.15)
			if sy2 > y + r:
				stone(b, Vector3(sx2, sy2, zd * 0.5 - r * 0.05), r, c.lightened(0.12), rng, 0.45)
			sx2 += rng.randf_range(1.2, 2.6)
	# a soft shadow line under the cap
	if h - capt > 0.4:
		rect(b, x + bev, ytop - 0.22, x + w - bev, ytop, z - 0.004, c.darkened(0.05), c.darkened(0.25))
	out(body, b)


## wall-jump walls: chunky hazard grips down both faces + rungs on the inner sides
static func walljump_vis(body: Node3D, x: float, y: float, w: float, h: float, st: Dictionary, zd: float) -> void:
	st = _full(st)
	var b := MB.new()
	var acc: Color = (st["accent"] as Color).lerp(Color(1, 1, 1), 0.2)
	var dk := INK.lerp(st["wall"], 0.25)
	var z := zd * 0.5 + DZ * 2.0
	var sw := minf(0.28, w * 0.22)
	for ex in [[x + 0.06, x + 0.06 + sw], [x + w - 0.06 - sw, x + w - 0.06]]:
		var yy := y + 0.3
		var top := y + h - 0.45
		var k := 0
		while yy < top:
			var yn := minf(top, yy + 0.4)
			rect(b, float(ex[0]), yy, float(ex[1]), yn, z, acc if k % 2 == 0 else dk)
			yy = yn
			k += 1
	# grip rungs on the side faces (where the hero's hands are)
	var n := int(h / 1.6)
	for i in n:
		var yy2 := y + 0.8 + i * 1.6
		for sx in [x - 0.04, x + w + 0.04]:
			bevel_box(b, Vector3(sx, yy2, 0.0), Vector3(0.1, 0.16, zd * 0.75), acc, acc.darkened(0.2), 0.03, 0.1)
	out(body, b)


static func pit_vis(m: Node3D, x0: float, x1: float, st: Dictionary) -> MeshInstance3D:
	st = _full(st)
	var b := MB.new()
	var c: Color = (st["accent"] as Color).lerp(Color(0.3, 0.9, 0.3), 0.5).darkened(0.35)
	bevel_box(b, Vector3((x0 + x1) * 0.5, -9.0, (ZF + ZB) * 0.5), Vector3(x1 - x0 + 2.0, 0.5, ZF - ZB), c.lightened(0.15), c, 0.1, 0.3)
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(x0, x1, "pit")
	var x := x0 - 0.6
	while x < x1 + 0.6:
		b.prim(Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(x, -8.75, rng.randf_range(ZB + 0.5, ZF - 0.5)), Vector3.ZERO, Vector3.ONE * rng.randf_range(0.12, 0.3)), c.lightened(0.35))
		x += rng.randf_range(0.6, 1.6)
	var mi := out(m, b, false, "PitGoo")
	return mi


# ------------------------------------------------------------------ platforms (cached meshes)

## the look of a jump-through platform w wide, top surface at y = 0, x 0..w (Kit.platform).
## Cached by size + colours, so 20 platforms of one size are one mesh resource.
static func plat_mesh(w: float, thick: float, st: Dictionary) -> ArrayMesh:
	st = _full(st)
	var L := look(st)
	var pc: Color = st["plat"]
	var pt: Color = st["plat_top"]
	var kind := String(L["plat"])
	var key := "plat|%s|%.2f|%.2f|%s|%s|%s" % [kind, w, thick, pc.to_html(), pt.to_html(), (st["trim"] as Color).to_html()]
	if _meshes.has(key):
		return _meshes[key]
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var zd := 2.2
	var fz := zd * 0.5 + DZ
	var cy := -thick * 0.5 - 0.06
	var bev := clampf(minf(w, thick) * 0.18, 0.03, 0.09)
	# deck (top) + body (fascia)
	bevel_box(b, Vector3(w * 0.5, cy, 0), Vector3(w, thick, zd), pc, pc, bev, 0.35)
	bevel_box(b, Vector3(w * 0.5, -0.07, 0), Vector3(w + 0.1, 0.14, zd + 0.1), pt, pt.darkened(0.2), 0.04, 0.15)
	var yb := -thick - 0.06
	var yt := -0.14
	var seam := pc.darkened(0.4)
	var hi := pc.lightened(0.15)
	# chunky end caps (proud of the fascia; a darker trim at the joins)
	if w >= 0.8 and kind != "flesh":
		var capc := pc.darkened(0.28) if kind != "deco" else (st["trim"] as Color).lerp(Color("b8863a"), 0.5).darkened(0.1)
		for ex in [0.09, w - 0.09]:
			bevel_box(b, Vector3(ex, cy, 0.02), Vector3(0.2, thick + 0.06, zd + 0.06), capc.lightened(0.1), capc, 0.03, 0.2)
	match kind:
		"wood":
			# plank joints (staggered) on the fascia
			var jx := 1.1
			while jx < w - 0.3:
				rect(b, jx - 0.02, yb + 0.02, jx + 0.02, yt - 0.02, fz, seam)
				jx += 1.6
			# boards: seams along the fascia + nail heads; board seams on the deck's back half
			var nb := maxi(1, int(round(thick / 0.2)))
			for k in range(1, nb):
				var sy := lerpf(yb, yt, float(k) / float(nb))
				rect(b, 0.06, sy - 0.02, w - 0.06, sy + 0.02, fz, seam)
			var nx := 0.25
			while nx < w - 0.1:
				for k in nb:
					bolt(b, nx, lerpf(yb, yt, (float(k) + 0.5) / float(nb)), fz, 0.03, pc.darkened(0.5))
				nx += maxf(0.9, w / maxf(1.0, round(w / 1.4)))
			for zz in [-0.3, -0.75]:
				b.quad4(Vector3(0.05, DZ, zz - 0.02), Vector3(w - 0.05, DZ, zz - 0.02), Vector3(w - 0.05, DZ, zz + 0.02), Vector3(0.05, DZ, zz + 0.02), pt.darkened(0.28), pt.darkened(0.28), pt.darkened(0.28), pt.darkened(0.28), Vector3.UP)
		"girder", "panel", "deco":
			# I-beam / plate fascia: bright flanges, a web with bolts, hazard ends (girder)
			rect(b, 0.04, yt - 0.06, w - 0.04, yt, fz, hi)
			rect(b, 0.04, yb, w - 0.04, yb + 0.06, fz, seam)
			var bc := _metal(pc) if kind != "deco" else (st["trim"] as Color).lerp(Color("b8863a"), 0.5)
			var nbx := maxi(1, int(w / 0.9))
			for k in nbx:
				var bx := (float(k) + 0.5) * w / float(nbx)
				bolt(b, bx, (yb + yt) * 0.5, fz, 0.045 if thick < 0.5 else 0.055, bc)
			if (kind == "girder" or kind == "panel") and w > 1.4:
				for ex in [[0.04, 0.42], [w - 0.42, w - 0.04]]:
					hazard(b, float(ex[0]), yb + 0.07, float(ex[1]), yt - 0.07, fz + 0.002, Color("ffcf3a"), INK.lerp(pc, 0.2), 0.12)
			if kind == "panel":
				var tr: Color = (st["trim"] as Color).lerp(pc, 0.3)
				rect(b, 0.08, yb + 0.1, w - 0.08, yb + 0.15, fz + 0.002, tr)
			if kind == "deco" and w > 1.6:
				var mx := w * 0.5
				poly(b, PackedVector2Array([Vector2(mx - 0.4, yt - 0.08), Vector2(mx + 0.4, yt - 0.08), Vector2(mx, yb + 0.1)]), fz + 0.002, bc.darkened(0.15))
		"rock":
			_bands(b, 0.1, w - 0.1, func(_x: float) -> float: return yt, yb + 0.03, fz, pc, rng, [[0.06, 0.18, 0.12]])
			var sx := rng.randf_range(0.2, 0.7)
			while sx < w - 0.2:
				b.prim(Toon.sphere_mesh(1.0, -1.0, 7, 4), GM.xf(Vector3(sx, -0.04, zd * 0.5 - 0.05), Vector3.ZERO, Vector3(rng.randf_range(0.18, 0.3), 0.1, 0.16)), pt.darkened(rng.randf_range(0.0, 0.2)))
				sx += rng.randf_range(0.45, 0.9)
		"flesh":
			var dx := rng.randf_range(0.2, 0.8)
			while dx < w - 0.2:
				var ln := rng.randf_range(0.2, 0.6)
				b.prim(Toon.cyl_mesh(0.03, 0.07, ln, 6), GM.xf(Vector3(dx, yb - ln * 0.5 + 0.04, zd * 0.5 - 0.02)), pt.darkened(0.12))
				dx += rng.randf_range(0.6, 1.4)
	# under-structure: a shallow truss behind the play plane (wide) or corbels (narrow)
	var sc: Color = pc.darkened(0.3)
	var zs := -0.55
	if w >= 2.6 and kind in ["girder", "panel", "wood", "deco"]:
		var dep := 0.5
		var y0 := yb - dep
		bevel_box(b, Vector3(w * 0.5, y0 + 0.06, zs), Vector3(w - 0.5, 0.13, 0.18), sc, sc, 0.02, 0.1)
		# triangular gusset brackets at both ends (a clear support silhouette)
		for gx in [0.25, w - 0.25]:
			var sgn := 1.0 if gx < w * 0.5 else -1.0
			b.tri3(Vector3(gx, yb, zs + 0.1), Vector3(gx + sgn * 0.7, yb, zs + 0.1), Vector3(gx, y0, zs + 0.1), sc.lightened(0.06), sc.lightened(0.06), sc, Vector3.BACK)
		var nseg := maxi(1, int(round((w - 0.5) / 1.1)))
		var segw := (w - 0.5) / float(nseg)
		for k in nseg + 1:
			var px := 0.25 + segw * float(k)
			bevel_box(b, Vector3(px, (y0 + yb) * 0.5, zs), Vector3(0.12, dep, 0.16), sc, sc, 0.02, 0.1)
		for k in nseg:
			var ax := 0.25 + segw * float(k)
			var ang := atan2(dep, segw) * (1.0 if k % 2 == 0 else -1.0)
			var dl := sqrt(segw * segw + dep * dep)
			bevel_box(b, Vector3.ZERO, Vector3(dl, 0.09, 0.12), sc, sc, 0.015, 0.0, Transform3D(Basis(Vector3.BACK, ang), Vector3(ax + segw * 0.5, (y0 + yb) * 0.5, zs)))
	elif w >= 0.8:
		for ex in [0.3, w - 0.3]:
			bevel_box(b, Vector3(ex, yb - 0.25, zs), Vector3(0.22, 0.5, 0.2), sc, sc, 0.03, 0.2)
			var sg := 1.0 if ex < w * 0.5 else -1.0
			b.tri3(Vector3(ex, yb, zs + 0.1), Vector3(ex + sg * 0.45, yb, zs + 0.1), Vector3(ex, yb - 0.5, zs + 0.1), sc.lightened(0.06), sc.lightened(0.06), sc, Vector3.BACK)
	var am := b.commit()
	_meshes[key] = am
	return am


# ------------------------------------------------------------------ crate / barrel (cached)

static func crate_mesh(size: float) -> ArrayMesh:
	var key := "crate|%.2f" % size
	if _meshes.has(key):
		return _meshes[key]
	var b := MB.new()
	var wood := Color("c98a4a")
	var dark := Color("8a5a2a")
	var metal := Color("8c8f96")
	var h := size * 0.5
	bevel_box(b, Vector3(0, h, 0), Vector3(size, size, size), wood.lightened(0.06), wood, 0.05, 0.22)
	var f := 0.17
	var z := h + 0.035
	# the frame planks on the front (proud of the face, inked) + a diagonal brace
	for fr in [[-h, h - f, h, h], [-h, -h, h, -h + f]]:
		bevel_box(b, Vector3((float(fr[0]) + float(fr[2])) * 0.5, h + (float(fr[1]) + float(fr[3])) * 0.5, h + 0.02), Vector3(float(fr[2]) - float(fr[0]), float(fr[3]) - float(fr[1]), 0.07), dark.lightened(0.1), dark, 0.02, 0.15)
	for sx in [-h + f * 0.5, h - f * 0.5]:
		bevel_box(b, Vector3(sx, h, h + 0.02), Vector3(f, size - f * 2.0, 0.07), dark.lightened(0.1), dark, 0.02, 0.15)
	var dl := sqrt(2.0) * (size - f * 2.0)
	bevel_box(b, Vector3.ZERO, Vector3(dl, f * 0.9, 0.06), dark.lightened(0.12), dark, 0.02, 0.1, Transform3D(Basis(Vector3.BACK, deg_to_rad(45.0)), Vector3(0, h, h + 0.015)))
	# board seams between the frame
	for k in [1, 2]:
		var sy := -h + f + (size - f * 2.0) * float(k) / 3.0
		rect(b, -h + f, h + sy - 0.015, h - f, h + sy + 0.015, z - 0.03, wood.darkened(0.3))
	# steel corner caps + bolts
	for cx in [-h, h]:
		for cy in [0.0, size]:
			bevel_box(b, Vector3(cx * 0.93, cy + (0.12 if cy == 0.0 else -0.12), h * 0.93), Vector3(0.26, 0.26, 0.26), metal.lightened(0.1), metal, 0.04, 0.15)
			bolt(b, cx * 0.84, cy + (0.16 if cy == 0.0 else -0.16), h + 0.07, 0.035, metal.lightened(0.25))
	# the top: two boards + a frame (seen a little from above)
	rect_top(b, -h + 0.08, -h + 0.08, h - 0.08, -0.03, size + 0.004, wood.lightened(0.1))
	rect_top(b, -h + 0.08, 0.03, h - 0.08, h - 0.08, size + 0.004, wood.lightened(0.04))
	var am := b.commit()
	_meshes[key] = am
	return am


static func barrel_mesh() -> ArrayMesh:
	if _meshes.has("barrel"):
		return _meshes["barrel"]
	var b := MB.new()
	var red := Color("e84a3a")
	var yel := Color("ffd23f")
	var goo := Color("7dff4f")
	b.prim(Toon.cyl_mesh(0.55, 0.55, 1.2, 14), GM.xf(Vector3(0, 0.6, 0)), red)
	for yy in [0.08, 1.12]:
		b.prim(Toon.cyl_mesh(0.575, 0.575, 0.12, 14), GM.xf(Vector3(0, yy, 0)), red.darkened(0.35))
	for yy2 in [0.36, 0.84]:
		b.prim(Toon.cyl_mesh(0.572, 0.572, 0.12, 14), GM.xf(Vector3(0, yy2, 0)), yel)
	# hazard diamond on the front: "this one goes BOOM"
	var dz := 0.575
	poly(b, PackedVector2Array([Vector2(0, 0.38), Vector2(0.2, 0.6), Vector2(0, 0.82), Vector2(-0.2, 0.6)]), dz, INK)
	poly(b, PackedVector2Array([Vector2(0, 0.44), Vector2(0.14, 0.6), Vector2(0, 0.76), Vector2(-0.14, 0.6)]), dz + 0.004, yel)
	rect(b, -0.025, 0.55, 0.025, 0.7, dz + 0.008, INK)
	rect(b, -0.025, 0.49, 0.025, 0.53, dz + 0.008, INK)
	# the lid + slop bubbling over (drips down the front)
	b.prim(Toon.cyl_mesh(0.5, 0.5, 0.06, 14), GM.xf(Vector3(0, 1.2, 0)), red.darkened(0.45))
	b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 5), GM.xf(Vector3(0, 1.22, 0), Vector3.ZERO, Vector3(0.36, 0.16, 0.36)), goo)
	for d in [[0.18, 0.32], [-0.22, 0.2]]:
		var ln: float = d[1]
		b.prim(Toon.cyl_mesh(0.035, 0.07, ln, 6), GM.xf(Vector3(float(d[0]), 1.18 - ln * 0.5, 0.53)), goo.darkened(0.08))
		b.prim(Toon.sphere_mesh(0.075, -1.0, 6, 3), GM.xf(Vector3(float(d[0]), 1.18 - ln, 0.54)), goo)
	var am := b.commit()
	_meshes["barrel"] = am
	return am


# ------------------------------------------------------------------ props (cached)

## the static look of Kit.prop kinds as one cached mesh (glowing bits are added by the kit).
## Returns null for unknown kinds.
static func prop_mesh(kind: String) -> ArrayMesh:
	var key := "prop|" + kind
	if _meshes.has(key):
		return _meshes[key]
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	match kind:
		"palm":
			var bark := Color("a07a4a")
			for k in 7:
				var t := float(k) / 7.0
				var yy := 0.35 + t * 4.6
				var xx := 0.3 + sin(deg_to_rad(7.0)) * yy
				b.prim(Toon.cyl_mesh(0.2 - t * 0.06, 0.26 - t * 0.06, 0.72, 8), GM.xf(Vector3(xx, yy, 0), Vector3(0, k * 25.0, -7)), bark.darkened(0.12 * float(k % 2)))
			for i in 7:
				var a := float(i) / 7.0 * 360.0
				var leafc := Color("4fae4a").darkened(0.12 * float(i % 2))
				var xf := GM.xf(Vector3(0.88 + cos(deg_to_rad(a)) * 1.1, 5.0, -sin(deg_to_rad(a)) * 1.1), Vector3(0, a, -24))
				b.prim(Toon.box_mesh(Vector3(2.6, 0.1, 0.72)), xf, leafc)
				b.prim(Toon.box_mesh(Vector3(2.0, 0.11, 0.08)), xf * Transform3D(Basis(), Vector3(0, 0.02, 0)), leafc.darkened(0.25))
			for k in 3:
				b.prim(Toon.sphere_mesh(0.22, -1.0, 8, 4), GM.xf(Vector3(0.72 + k * 0.18, 4.78, 0.18 - k * 0.12)), Color("6a4a2a"))
		"rock":
			stone(b, Vector3(0, 0.42, 0), 0.85, Color("8a8478"), rng, 1.0)
			stone(b, Vector3(0.75, 0.22, 0.3), 0.4, Color("8a8478").darkened(0.1), rng, 1.0)
		"barrel":
			var bl := Color("4a8ac8")
			b.prim(Toon.cyl_mesh(0.45, 0.45, 1.1, 12), GM.xf(Vector3(0, 0.55, 0)), bl)
			for yy in [0.3, 0.8]:
				b.prim(Toon.cyl_mesh(0.47, 0.47, 0.1, 12), GM.xf(Vector3(0, yy, 0)), Color("2a4a6a"))
			b.prim(Toon.cyl_mesh(0.4, 0.4, 0.05, 12), GM.xf(Vector3(0, 1.1, 0)), bl.darkened(0.3))
			rect(b, -0.16, 0.42, 0.16, 0.68, 0.455, Color("e8eef6"))
			rect(b, -0.12, 0.52, 0.12, 0.58, 0.46, Color("2a4a6a"))
		"pipe":
			var pg := Color("7a8a8a")
			b.prim(Toon.cyl_mesh(0.4, 0.4, 6.0, 12), GM.xf(Vector3(0, 3.0, 0)), pg)
			for yy in [1.2, 4.8]:
				b.prim(Toon.cyl_mesh(0.52, 0.52, 0.3, 12), GM.xf(Vector3(0, yy, 0)), Color("c9a45a"))
				for k in 6:
					var a := TAU * float(k) / 6.0 + 0.3
					b.prim(Toon.cyl_mesh(0.05, 0.05, 0.36, 6), GM.xf(Vector3(cos(a) * 0.46, yy, sin(a) * 0.46)), Color("e0c27a"))
			b.prim(Toon.box_mesh(Vector3(0.82, 0.08, 0.5)), GM.xf(Vector3(0, 2.2, 0.15)), pg.darkened(0.25))
		"lamp":
			var lc := Color("3a3a40")
			b.prim(Toon.cyl_mesh(0.08, 0.12, 3.6, 8), GM.xf(Vector3(0, 1.8, 0)), lc)
			b.prim(Toon.cyl_mesh(0.22, 0.28, 0.3, 8), GM.xf(Vector3(0, 0.15, 0)), lc.lightened(0.1))
			b.prim(Toon.cyl_mesh(0.12, 0.32, 0.22, 8), GM.xf(Vector3(0, 3.42, 0)), lc.lightened(0.15))
		"girder":
			var gr := Color("c24a3a")
			for sx in [-0.8, 0.8]:
				bevel_box(b, Vector3(sx, 4.0, 0), Vector3(0.4, 8.0, 0.4), gr, gr, 0.04, 0.3)
				for k in 8:
					bolt(b, sx, 0.5 + k * 1.0, 0.2, 0.05, gr.lightened(0.3))
			for i in 4:
				bevel_box(b, Vector3.ZERO, Vector3(2.3, 0.2, 0.2), gr.darkened(0.08), gr.darkened(0.08), 0.03, 0.0, Transform3D(Basis(Vector3.BACK, deg_to_rad(40.0 if i % 2 == 0 else -40.0)), Vector3(0, 1.0 + i * 2.0, 0)))
				bevel_box(b, Vector3(0, 2.0 + i * 2.0, 0), Vector3(1.6, 0.16, 0.3), gr.darkened(0.15), gr.darkened(0.15), 0.03, 0.0)
		"coral":
			for i in 4:
				var col := Color("ff7a9a").lerp(Color("ffb05a"), i / 4.0)
				var ang := -20.0 + i * 14.0
				var ln := 1.2 + i * 0.3
				b.prim(Toon.cyl_mesh(0.08, 0.18, ln, 8), GM.xf(Vector3(i * 0.3 - 0.45, 0.6 + i * 0.15, 0), Vector3(0, 0, ang)), col)
				b.prim(Toon.sphere_mesh(0.2, -1.0, 8, 4), GM.xf(Vector3(i * 0.3 - 0.45 - sin(deg_to_rad(ang)) * (0.6 + i * 0.15), 1.2 + i * 0.3, 0)), Color("ffd0e0"))
			b.prim(Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.9, 0.25, 0.5)), Color("c86a8a"))
		"antenna":
			var ac := Color("a8adb5")
			b.prim(Toon.cyl_mesh(0.06, 0.14, 5.0, 8), GM.xf(Vector3(0, 2.5, 0)), ac)
			b.prim(Toon.cyl_mesh(1.0, 0.1, 0.5, 12), GM.xf(Vector3(0, 5.0, 0), Vector3(30, 0, 0)), Color("e0e4ea"))
			bevel_box(b, Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7), ac.darkened(0.15), ac.darkened(0.25), 0.05, 0.3)
			for k in 3:
				b.prim(Toon.box_mesh(Vector3(0.9 - k * 0.2, 0.05, 0.05)), GM.xf(Vector3(0, 1.6 + k * 1.0, 0)), ac.darkened(0.2))
		"sign_post":
			var wd := Color("8a5a2a")
			b.prim(Toon.cyl_mesh(0.08, 0.08, 2.0, 6), GM.xf(Vector3(0, 1.0, 0)), wd)
			bevel_box(b, Vector3(0, 2.0, 0), Vector3(1.6, 0.8, 0.12), Color("e8d0a0"), Color("e8d0a0"), 0.04, 0.15)
			rect(b, -0.75, 1.98, 0.75, 2.02, 0.065, Color("e8d0a0").darkened(0.25))
			for sx in [-0.65, 0.65]:
				bolt(b, sx, 2.25, 0.06, 0.035, Color("6a6a70"))
		"column":
			var mb := Color("d8c9a0")
			b.prim(Toon.cyl_mesh(0.55, 0.65, 7.0, 12), GM.xf(Vector3(0, 3.5, 0)), mb)
			for k in 6:
				var a := TAU * float(k) / 6.0 + 0.26
				b.prim(Toon.box_mesh(Vector3(0.07, 6.2, 0.07)), GM.xf(Vector3(cos(a) * 0.58, 3.5, sin(a) * 0.58)), mb.darkened(0.2))
			bevel_box(b, Vector3(0, 7.1, 0), Vector3(1.6, 0.4, 1.6), Color("c9a45a"), Color("c9a45a"), 0.07, 0.2)
			bevel_box(b, Vector3(0, 0.2, 0), Vector3(1.6, 0.4, 1.6), Color("c9a45a"), Color("c9a45a"), 0.07, 0.3)
		"bubble_jar":
			b.prim(Toon.cyl_mesh(0.7, 0.7, 2.0, 12), GM.xf(Vector3(0, 0.25, 0)), Color("2a3a40"))
			b.prim(Toon.cyl_mesh(0.76, 0.76, 0.14, 12), GM.xf(Vector3(0, 1.2, 0)), Color("c9a45a"))
			for k in 4:
				var a := TAU * float(k) / 4.0 + 0.4
				bolt(b, cos(a) * 0.7, 0.6, sin(a) * 0.7, 0.05, Color("c9a45a"))
		"cone":
			b.prim(Toon.cyl_mesh(0.05, 0.35, 0.8, 10), GM.xf(Vector3(0, 0.4, 0)), Color("ff7a2a"))
			b.prim(Toon.cyl_mesh(0.2, 0.26, 0.14, 10), GM.xf(Vector3(0, 0.4, 0)), Color("ffffff"))
			bevel_box(b, Vector3(0, 0.03, 0), Vector3(0.8, 0.06, 0.8), Color("ff7a2a").darkened(0.2), Color("ff7a2a").darkened(0.3), 0.02, 0.0)
		"tank":
			var tc := Color("dfe3ea")
			b.prim(Toon.cyl_mesh(1.2, 1.2, 4.0, 14), GM.xf(Vector3(0, 2.0, 0)), tc)
			b.prim(Toon.sphere_mesh(1.2, -1.0, 14, 7), GM.xf(Vector3(0, 4.0, 0), Vector3.ZERO, Vector3(1, 0.5, 1)), tc)
			b.prim(Toon.cyl_mesh(1.22, 1.22, 0.4, 14), GM.xf(Vector3(0, 2.6, 0)), Color("ff8a2a"))
			for yy in [0.9, 3.6]:
				b.prim(Toon.cyl_mesh(1.24, 1.24, 0.08, 14), GM.xf(Vector3(0, yy, 0)), tc.darkened(0.25))
			for k in 4:
				var a := TAU * float(k) / 4.0 + 0.6
				bevel_box(b, Vector3(cos(a) * 1.0, 0.25, sin(a) * 1.0), Vector3(0.3, 0.5, 0.3), tc.darkened(0.35), tc.darkened(0.4), 0.04, 0.2)
			b.prim(Toon.cyl_mesh(0.12, 0.12, 3.8, 8), GM.xf(Vector3(0.0, 2.0, 1.25)), tc.darkened(0.15))
		"crater":
			b.prim(Toon.cyl_mesh(2.0, 2.4, 0.3, 14), GM.xf(Vector3(0, 0.1, 0)), Color("8a867c"))
			b.prim(Toon.cyl_mesh(1.5, 1.6, 0.32, 14), GM.xf(Vector3(0, 0.12, 0)), Color("6a665c"))
			for k in 5:
				var a := TAU * float(k) / 5.0 + 0.4
				stone(b, Vector3(cos(a) * 2.1, 0.25, sin(a) * 2.1), rng.randf_range(0.15, 0.3), Color("9a968c"), rng, 0.8)
		"flag":
			b.prim(Toon.cyl_mesh(0.05, 0.05, 3.0, 6), GM.xf(Vector3(0, 1.5, 0)), Color("e0e0e0"))
			b.prim(Toon.sphere_mesh(0.09, -1.0, 6, 3), GM.xf(Vector3(0, 3.04, 0)), Color("ffd23f"))
			bevel_box(b, Vector3(0.6, 2.6, 0), Vector3(1.2, 0.8, 0.04), Color("ff5a5a"), Color("ff5a5a"), 0.015, 0.0)
			rect(b, 0.02, 2.48, 1.18, 2.56, 0.025, Color("ffffff"))
		"rock_arch":
			# ~7 m wide, ~5 m tall natural arch of stacked rust-rock slabs with pale strata
			var rk := Color("8a4a30")
			var pale := Color("d9a27a")
			for s in [-1.0, 1.0]:
				for k in 4:
					var yy := 0.6 + k * 1.15
					var ww := 1.7 - k * 0.12
					bevel_box(b, Vector3(s * (2.9 - k * 0.12) + rng.randf_range(-0.1, 0.1), yy, 0), Vector3(ww, 1.2, 1.6 - k * 0.1), rk.lightened(0.04 * k), rk.darkened(0.08), 0.12, 0.3)
					rect(b, s * (2.9 - k * 0.12) - ww * 0.5, yy + 0.3, s * (2.9 - k * 0.12) + ww * 0.5, yy + 0.42, 0.81 - k * 0.05, pale)
			bevel_box(b, Vector3(0, 5.0, 0), Vector3(7.6, 1.1, 1.4), rk.lightened(0.1), rk, 0.15, 0.2)
			rect(b, -3.8, 4.85, 3.8, 4.97, 0.71, pale)
			for k in 3:
				stone(b, Vector3(rng.randf_range(-4.5, 4.5), 0.2, rng.randf_range(-0.5, 0.6)), rng.randf_range(0.25, 0.45), rk.darkened(0.05), rng, 0.8)
		"spice_pile":
			var sp := Color("ff9a3a")
			b.prim(Toon.sphere_mesh(1.0, -1.0, 12, 6), GM.xf(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.6, 0.9, 1.1)), sp)
			b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 5), GM.xf(Vector3(0.9, 0.0, 0.3), Vector3.ZERO, Vector3(0.9, 0.55, 0.7)), sp.darkened(0.08))
			b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 5), GM.xf(Vector3(-0.2, 0.6, 0.1), Vector3.ZERO, Vector3(0.7, 0.45, 0.6)), sp.lightened(0.1))
			for k in 7:
				var a := TAU * float(k) / 7.0
				b.prim(Toon.sphere_mesh(0.07, -1.0, 6, 3), GM.xf(Vector3(cos(a) * 1.0, 0.55 + rng.randf_range(0.0, 0.35), sin(a) * 0.6 + 0.3)), Color("ffd27a"))
		"wreck":
			# a crashed slop-tanker hull chunk: half-buried, tilted, ribbed, rusty, with a hazard band
			var hull := Color("9aa0a8")
			var hxf := GM.xf(Vector3(0, 0.9, -0.3), Vector3(0, 0, 14), Vector3.ONE)
			b.prim(Toon.cyl_mesh(1.5, 1.5, 6.0, 14), hxf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO), hull)
			for k in 5:
				var rx := -2.4 + k * 1.2
				b.prim(Toon.cyl_mesh(1.56, 1.56, 0.16, 14), hxf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(rx, 0, 0)), hull.darkened(0.25))
			b.prim(Toon.cyl_mesh(1.58, 1.58, 0.5, 14), hxf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.7, 0, 0)), Color("ffcf3a"))
			b.prim(Toon.cyl_mesh(1.3, 1.3, 0.2, 14), hxf * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-3.05, 0, 0)), Color("3a2a2a"))
			for k in 4:
				chip(b, rng, rng.randf_range(-2.0, 2.0), rng.randf_range(0.8, 1.8), rng.randf_range(0.15, 0.3), 1.25, Color("8a4a2a"), hull.lightened(0.2))
			# sand drifted over the buried end
			b.prim(Toon.sphere_mesh(1.0, -1.0, 12, 5), GM.xf(Vector3(-2.6, -0.1, 0), Vector3.ZERO, Vector3(1.9, 0.9, 1.9)), Color("eeb866").darkened(0.05))
		"thumper_post":
			var mt := Color("7a8088")
			for k in 3:
				var a := TAU * float(k) / 3.0 + 0.5
				b.prim(Toon.cyl_mesh(0.05, 0.07, 1.2, 6), GM.xf(Vector3(cos(a) * 0.35, 0.45, sin(a) * 0.35), Vector3(rad_to_deg(sin(a)) * -0.45, 0, rad_to_deg(cos(a)) * 0.45)), mt.darkened(0.2))
			b.prim(Toon.cyl_mesh(0.12, 0.12, 2.0, 8), GM.xf(Vector3(0, 1.0, 0)), mt)
			b.prim(Toon.cyl_mesh(0.26, 0.26, 0.5, 10), GM.xf(Vector3(0, 1.9, 0)), Color("d23a2a"))
			b.prim(Toon.cyl_mesh(0.3, 0.3, 0.08, 10), GM.xf(Vector3(0, 2.18, 0)), mt.darkened(0.3))
			b.prim(Toon.cyl_mesh(0.22, 0.28, 0.16, 10), GM.xf(Vector3(0, 0.08, 0)), mt.darkened(0.25))
			hazard(b, -0.26, 1.66, 0.26, 1.78, 0.27, Color("ffcf3a"), Color("222222"), 0.12)
		"sand_ripple":
			# worm sign: a few raised sand crescents, ~4 m long, flat on the ground (y 0..0.25)
			var sc := Color("eeb866")
			for k in 4:
				var rl := 3.8 - k * 0.6
				var zz := -0.9 + k * 0.6
				b.prim(Toon.sphere_mesh(1.0, -1.0, 12, 4), GM.xf(Vector3(-k * 0.5, 0.0, zz), Vector3(0, -8.0 + k * 5.0, 0), Vector3(rl * 0.5, 0.16 + 0.03 * k, 0.16)), sc.darkened(0.06 + 0.04 * float(k % 2)))
		_:
			return null
	var am := b.commit()
	_meshes[key] = am
	return am


# ------------------------------------------------------------------ backdrops

## One backdrop layer as a single mesh. li: 0 near (z -18), 1 mid (-40), 2 far (-85).
## Recognisable silhouettes per kind, darker/greyer up close, hazier further back, with a mist
## gradient toward the base. Nothing floats without a reason: every shape stands on the base
## line or hangs off a structure that does.
static func backdrop_layer(k: String, li: int, x0: float, x1: float, z: float, sc: float, col: Color, fog: Color, st: Dictionary, seed_v: int) -> MB:
	st = _full(st)
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var base := -6.0
	var mist := col.lerp(fog, 0.45 + 0.1 * li)
	var hi := col.lerp(fog, 0.12).lightened(0.06)
	match k:
		"city", "deco":
			if li == 2:
				_skyline(b, rng, x0, x1, z, base, 14.0, 40.0, 5.0, 12.0, col, mist, k == "deco", false)
			elif li == 1:
				_skyline(b, rng, x0, x1, z, base, 12.0, 30.0, 5.0, 10.0, col, mist, k == "deco", true)
			else:
				_skyline(b, rng, x0, x1, z, base, 8.0, 20.0, 4.0, 8.0, col, mist, k == "deco", true)
				_ridge(b, rng, x0, x1, z + 1.0, base, 1.0, 3.0, 0.4, 3.0, col.darkened(0.08), mist)
		"girders":
			if li == 2:
				_ridge(b, rng, x0, x1, z, base, 14.0, 34.0, 6.0, 5.0, col, mist)
			elif li == 1:
				var x := x0 + rng.randf_range(0.0, 10.0)
				while x < x1:
					var r := rng.randf()
					if r < 0.4:
						_lattice(b, x, base, z, rng.randf_range(20.0, 34.0), rng.randf_range(3.0, 4.5), col, mist)
					elif r < 0.7:
						_crane(b, rng, x, base, z, rng.randf_range(22.0, 32.0), col, mist)
					else:
						_tanks(b, rng, x, base, z, col, mist)
					x += rng.randf_range(16.0, 30.0)
				_ridge(b, rng, x0, x1, z + 1.5, base, 4.0, 7.0, 1.0, 4.0, col.darkened(0.04), mist)
			else:
				var x2 := x0 + rng.randf_range(0.0, 8.0)
				while x2 < x1:
					if rng.randf() < 0.55:
						_hangar(b, rng, x2, base, z, rng.randf_range(10.0, 16.0), col, mist, hi)
						x2 += rng.randf_range(18.0, 26.0)
					else:
						_tanks(b, rng, x2, base, z, col, mist)
						x2 += rng.randf_range(10.0, 16.0)
		"stars", "station":
			if li == 2:
				_stars(b, rng, x0, x1, z, base + 4.0, base + 60.0, int((x1 - x0) / 3.0), col.lerp(Color(1, 1, 1), 0.7))
			elif li == 1:
				_truss_line(b, rng, x0, x1, z, base + 17.0, col, mist, hi)
				_stars(b, rng, x0, x1, z - 6.0, base + 30.0, base + 55.0, int((x1 - x0) / 8.0), col.lerp(Color(1, 1, 1), 0.55))
			else:
				_hull(b, rng, x0, x1, z, base, col, mist, hi)
		"domes":
			if li == 2:
				_ridge(b, rng, x0, x1, z, base, 10.0, 26.0, 7.0, 4.0, col, mist)
			elif li == 1:
				_ridge(b, rng, x0, x1, z + 1.0, base, 4.0, 8.0, 2.0, 4.0, col.darkened(0.03), mist)
				var x3 := x0 + rng.randf_range(0.0, 12.0)
				while x3 < x1:
					_dome_cluster(b, rng, x3, base + 5.0, z, col, mist, hi)
					x3 += rng.randf_range(26.0, 44.0)
			else:
				_ridge(b, rng, x0, x1, z, base, 3.0, 7.0, 1.5, 3.0, col, mist)
				_boulders(b, rng, x0, x1, z + 1.5, base + 3.0, col, 9.0, 20.0)
		"trench":
			if li == 2:
				_ridge(b, rng, x0, x1, z, base, 22.0, 52.0, 9.0, 4.0, col, mist)
			elif li == 1:
				_ridge(b, rng, x0, x1, z + 1.0, base, 6.0, 12.0, 3.0, 4.0, col, mist)
				var x4 := x0 + rng.randf_range(0.0, 8.0)
				while x4 < x1:
					_spire(b, rng, x4, base, z, rng.randf_range(18.0, 34.0), rng.randf_range(3.0, 5.5), col, mist, hi)
					x4 += rng.randf_range(12.0, 24.0)
			else:
				_ridge(b, rng, x0, x1, z, base, 3.0, 7.0, 2.0, 3.0, col, mist)
				var x5 := x0 + rng.randf_range(0.0, 5.0)
				while x5 < x1:
					if rng.randf() < 0.6:
						_kelp(b, rng, x5, base + 3.0, z + 0.5, rng.randf_range(8.0, 16.0), col.lerp(Color("2a6a5a"), 0.25), mist)
					else:
						_fan(b, rng, x5, base + 4.0, z + 0.5, rng.randf_range(2.5, 4.5), col.lerp(st["accent"], 0.12), mist)
					x5 += rng.randf_range(5.0, 11.0)
		"rocks":
			if li == 2:
				_ridge(b, rng, x0, x1, z, base, 12.0, 30.0, 6.0, 5.0, col, mist)
			elif li == 1:
				_ridge(b, rng, x0, x1, z + 1.0, base, 5.0, 9.0, 2.0, 4.0, col, mist)
				var x6 := x0 + rng.randf_range(0.0, 8.0)
				while x6 < x1:
					_tendril(b, rng, x6, base + 6.0, z, rng.randf_range(12.0, 24.0), col, mist, hi)
					x6 += rng.randf_range(10.0, 20.0)
			else:
				_ridge(b, rng, x0, x1, z, base, 3.0, 6.0, 1.5, 2.5, col, mist)
				_boulders(b, rng, x0, x1, z + 1.0, base + 3.0, col.lightened(0.05), 6.0, 14.0)
		"dunes", "spaceport":   # desert (D1 dunes / D2 refinery + spaceport skyline)
			_desert_layer(b, rng, k == "spaceport", li, x0, x1, z, base, col, mist, hi, st)
		_:   # hills (beach / meadow)
			if li == 2:
				_ridge(b, rng, x0, x1, z, base, 16.0, 38.0, 8.0, 5.0, col, mist)
				_ridge(b, rng, x0, x1, z + 3.0, base, 8.0, 16.0, 2.0, 6.0, col.lerp(mist, 0.25), mist)
			elif li == 1:
				var RP := _ridge(b, rng, x0, x1, z, base, 9.0, 19.0, 1.0, 4.0, col, mist)
				# a few palm groups standing on the headlands (no floating tree puffs)
				var gx := x0 + rng.randf_range(10.0, 30.0)
				while gx < x1:
					for pk in rng.randi_range(1, 3):
						var px2 := gx + pk * rng.randf_range(2.0, 3.5)
						_palm_sil(b, rng, px2, base + _ridge_y(RP, px2) - 0.5, z + 0.3, rng.randf_range(3.5, 5.5), col.lerp(mist, 0.05).darkened(0.04))
					gx += rng.randf_range(30.0, 60.0)
				var lx := x0 + rng.randf_range(30.0, 80.0)
				while lx < x1:
					_tower(b, rng, lx, base + _ridge_y(RP, lx) - 0.6, z + 0.3, col.darkened(0.08), mist, hi)
					lx += rng.randf_range(140.0, 220.0)
			else:
				var RN := _ridge(b, rng, x0, x1, z, base, 5.0, 9.0, 0.8, 4.0, col, mist)
				var px := x0 + rng.randf_range(4.0, 12.0)
				while px < x1:
					_palm_sil(b, rng, px, base + _ridge_y(RN, px) - 0.3, z - 0.3, rng.randf_range(4.0, 6.0), col.lerp(mist, 0.25))
					px += rng.randf_range(14.0, 34.0)
	return b


## a continuous ridge silhouette from `base` up to h(x) (h0..h1 with rough jaggies). Returns its
## shape parameters: _ridge_y(P, x) is its height above base at x (to stand things on it).
static func _ridge(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, base: float, h0: float, h1: float, rough: float, step: float, col: Color, mist: Color) -> Dictionary:
	var P := {"f1": rng.randf_range(0.02, 0.035), "f2": rng.randf_range(0.06, 0.1), "f3": rng.randf_range(0.17, 0.25),
		"p1": rng.randf() * TAU, "p2": rng.randf() * TAU, "p3": rng.randf() * TAU, "h0": h0, "h1": h1, "rough": rough}
	var x := x0
	var hp := _ridge_y(P, x)
	while x < x1:
		var xn := x + step
		var hh := _ridge_y(P, xn)
		var ct0 := col.lerp(mist, clampf(0.3 - hp / 80.0, 0.0, 0.3))
		var ct1 := col.lerp(mist, clampf(0.3 - hh / 80.0, 0.0, 0.3))
		b.quad4(Vector3(x, base, z), Vector3(x, base + hp, z), Vector3(xn, base + hh, z), Vector3(xn, base, z), mist, ct0, ct1, mist, Vector3.BACK)
		hp = hh
		x = xn
	return P


static func _ridge_y(P: Dictionary, x: float) -> float:
	var h0: float = P["h0"]
	var h1: float = P["h1"]
	var rough: float = P["rough"]
	var hh := h0 + (h1 - h0) * (0.5 + 0.5 * (0.6 * sin(x * float(P["f1"]) + float(P["p1"])) + 0.4 * sin(x * float(P["f2"]) + float(P["p2"]))))
	return hh + rough * absf(sin(x * float(P["f3"]) + float(P["p3"]))) - rough * 0.5


static func _skyline(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, base: float, h0: float, h1: float, w0: float, w1: float, col: Color, mist: Color, deco: bool, windows: bool) -> void:
	var x := x0
	var win := col.lerp(Color("ffd27a"), 0.32)
	while x < x1:
		var w := rng.randf_range(w0, w1)
		var h := rng.randf_range(h0, h1)
		var c := col.darkened(rng.randf_range(0.0, 0.08))
		_tower_rect(b, x, x + w, base, base + h, z, c, mist)
		var top := base + h
		if deco:
			# stepped art-deco crown + a needle spire now and then
			var w2 := w * 0.7
			_tower_rect(b, x + (w - w2) * 0.5, x + (w + w2) * 0.5, top, top + h * 0.08, z, c.lightened(0.04), c)
			var w3 := w * 0.42
			_tower_rect(b, x + (w - w3) * 0.5, x + (w + w3) * 0.5, top + h * 0.08, top + h * 0.15, z, c.lightened(0.07), c)
			if rng.randf() < 0.5:
				b.tri3(Vector3(x + w * 0.5 - w * 0.08, top + h * 0.15, z), Vector3(x + w * 0.5 + w * 0.08, top + h * 0.15, z), Vector3(x + w * 0.5, top + h * 0.15 + h * 0.3, z), c.lightened(0.07), c.lightened(0.07), c.lightened(0.12), Vector3.BACK)
			# vertical fins
			for fx in [x + w * 0.2, x + w * 0.8]:
				rect(b, fx - 0.12, base + h * 0.3, fx + 0.12, top, z + 0.05, c.lightened(0.05), mist)
		else:
			var r := rng.randf()
			if r < 0.3:
				# water tank on legs
				var tx := x + w * rng.randf_range(0.25, 0.75)
				for lx in [tx - 0.7, tx + 0.7]:
					rect(b, lx - 0.08, top, lx + 0.08, top + 1.4, z, c)
				poly(b, PackedVector2Array([Vector2(tx - 1.0, top + 1.4), Vector2(tx + 1.0, top + 1.4), Vector2(tx + 1.0, top + 3.0), Vector2(tx, top + 3.6), Vector2(tx - 1.0, top + 3.0)]), z, c.lightened(0.04))
			elif r < 0.55:
				rect(b, x + w * 0.6 - 0.07, top, x + w * 0.6 + 0.07, top + rng.randf_range(3.0, 6.0), z, c)
			elif r < 0.75:
				# a broken top: jagged ruin
				var pts := PackedVector2Array([Vector2(x, top - 0.05), Vector2(x + w, top - 0.05), Vector2(x + w, top + 1.2), Vector2(x + w * 0.7, top + 0.4), Vector2(x + w * 0.5, top + 2.0), Vector2(x + w * 0.25, top + 0.6), Vector2(x, top + 1.6)])
				_fan_tri(b, pts, z, c)
		if windows and w > 3.0:
			var cols := int((w - 1.0) / 1.6)
			var rows := int((h - 3.0) / 2.4)
			for wy in rows:
				for wx in cols:
					if rng.randf() < 0.42:
						var ux := x + 0.8 + wx * 1.6
						var uy := base + 3.0 + wy * 2.4
						rect(b, ux, uy, ux + 0.6, uy + 1.0, z + 0.06, win.lerp(c, rng.randf_range(0.2, 0.6)))
			if not deco and rng.randf() < 0.35:
				# an awning or balcony line
				var ay := base + 3.0 + rng.randi_range(0, maxi(0, rows - 1)) * 2.4 - 0.4
				rect(b, x - 0.3, ay, x + w + 0.3, ay + 0.3, z + 0.1, c.darkened(0.1))
		x += w + rng.randf_range(-0.5, 1.5)


static func _tower_rect(b: MB, x0: float, x1: float, y0: float, y1: float, z: float, c: Color, mist: Color) -> void:
	b.quad4(Vector3(x0, y0, z), Vector3(x0, y1, z), Vector3(x1, y1, z), Vector3(x1, y0, z), mist, c, c, mist, Vector3.BACK)


## fan-triangulate from the first point (for simple non-convex ruin tops seen flat)
static func _fan_tri(b: MB, pts: PackedVector2Array, z: float, c: Color) -> void:
	for k in range(1, pts.size() - 1):
		b.tri3(Vector3(pts[0].x, pts[0].y, z), Vector3(pts[k].x, pts[k].y, z), Vector3(pts[k + 1].x, pts[k + 1].y, z), c, c, c, Vector3.BACK)


static func _lattice(b: MB, x: float, base: float, z: float, h: float, w: float, col: Color, mist: Color) -> void:
	for lx in [x, x + w]:
		_tower_rect(b, lx - 0.25, lx + 0.25, base, base + h, z, col, mist)
	var y := base + 1.0
	var k := 0
	while y < base + h - 2.0:
		var yn := y + w
		var d1 := Vector2(x, y) if k % 2 == 0 else Vector2(x + w, y)
		var d2 := Vector2(x + w, yn) if k % 2 == 0 else Vector2(x, yn)
		var dv := (d2 - d1).normalized()
		var nn := Vector2(-dv.y, dv.x) * 0.15
		b.quad4(Vector3(d1.x - nn.x, d1.y - nn.y, z), Vector3(d1.x + nn.x, d1.y + nn.y, z), Vector3(d2.x + nn.x, d2.y + nn.y, z), Vector3(d2.x - nn.x, d2.y - nn.y, z), col, col, col, col, Vector3.BACK)
		rect(b, x, yn - 0.15, x + w, yn + 0.15, z, col)
		y = yn
		k += 1
	poly(b, PackedVector2Array([Vector2(x - 0.6, base + h), Vector2(x + w + 0.6, base + h), Vector2(x + w * 0.5, base + h + 2.5)]), z, col.lightened(0.04))


static func _crane(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, h: float, col: Color, mist: Color) -> void:
	_lattice(b, x, base, z, h, 2.2, col, mist)
	var jl := rng.randf_range(12.0, 18.0)
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	var jx0 := x + 1.1 - dir * 4.0
	var jx1 := x + 1.1 + dir * jl
	rect(b, minf(jx0, jx1), base + h - 0.6, maxf(jx0, jx1), base + h + 0.2, z, col)
	rect(b, jx0 - 1.2, base + h - 2.0, jx0 + 1.2, base + h - 0.4, z, col.darkened(0.06))
	var hx := x + 1.1 + dir * jl * 0.75
	rect(b, hx - 0.05, base + h - 7.0, hx + 0.05, base + h - 0.6, z, col)
	rect(b, hx - 0.6, base + h - 7.6, hx + 0.6, base + h - 7.0, z, col.darkened(0.05))


static func _tanks(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, col: Color, mist: Color) -> void:
	for k in rng.randi_range(1, 3):
		var r := rng.randf_range(2.0, 3.5)
		var h := rng.randf_range(6.0, 12.0)
		var cx := x + k * (r * 2.2)
		_tower_rect(b, cx - r, cx + r, base, base + h, z, col.darkened(0.03 * k), mist)
		var pts := PackedVector2Array()
		for i in 9:
			var a := PI * float(i) / 8.0
			pts.append(Vector2(cx + cos(a) * r, base + h + sin(a) * r * 0.5))
		_fan_tri(b, pts, z, col.darkened(0.03 * k))
		rect(b, cx - r, base + h * 0.6, cx + r, base + h * 0.6 + 0.4, z + 0.05, col.lightened(0.06))


static func _hangar(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, w: float, col: Color, mist: Color, hi: Color) -> void:
	var h := w * 0.32
	_tower_rect(b, x, x + w, base, base + h, z, col, mist)
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		pts.append(Vector2(x + w * 0.5 + cos(a) * w * 0.52, base + h + sin(a) * w * 0.22))
	pts.reverse()
	_fan_tri(b, pts, z, col.lightened(0.03))
	rect(b, x + w * 0.2, base, x + w * 0.8, base + h * 0.85, z + 0.05, col.darkened(0.12), mist.darkened(0.08))
	var nr := int(w * 0.6 / 0.9)
	for k in nr:
		rect(b, x + w * 0.2 + k * 0.9, base, x + w * 0.2 + k * 0.9 + 0.06, base + h * 0.85, z + 0.07, col.darkened(0.2))
	rect(b, x - 0.2, base + h - 0.15, x + w + 0.2, base + h + 0.15, z + 0.06, hi)


static func _truss_line(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, y: float, col: Color, mist: Color, hi: Color) -> void:
	# one long station spine (two chords + zig-zag): every module hangs off it
	rect(b, x0, y - 0.25, x1, y + 0.25, z, col)
	rect(b, x0, y + 2.75, x1, y + 3.25, z, col)
	var x := x0
	var k := 0
	while x < x1:
		var xn := x + 3.0
		var a := Vector2(x, y) if k % 2 == 0 else Vector2(x, y + 3.0)
		var d := Vector2(xn, y + 3.0) if k % 2 == 0 else Vector2(xn, y)
		var dv := (d - a).normalized()
		var nn := Vector2(-dv.y, dv.x) * 0.13
		b.quad4(Vector3(a.x - nn.x, a.y - nn.y, z), Vector3(a.x + nn.x, a.y + nn.y, z), Vector3(d.x + nn.x, d.y + nn.y, z), Vector3(d.x - nn.x, d.y - nn.y, z), col, col, col, col, Vector3.BACK)
		x = xn
		k += 1
	var mx := x0 + rng.randf_range(4.0, 16.0)
	while mx < x1:
		var r := rng.randf()
		if r < 0.45:
			# a habitat module hanging under the spine
			var mw := rng.randf_range(8.0, 14.0)
			var mh := rng.randf_range(2.6, 3.6)
			var my := y - 0.25 - mh * 0.5   # its top touches the spine's lower chord
			# a capsule module (flat sides, round ends) with a docking collar up into the spine
			var pts := PackedVector2Array()
			for i in 9:
				var a2 := -PI * 0.5 + PI * float(i) / 8.0
				pts.append(Vector2(mx + mw - mh * 0.5 + cos(a2) * mh * 0.5, my + sin(a2) * mh * 0.5))
			for i in 9:
				var a3 := PI * 0.5 + PI * float(i) / 8.0
				pts.append(Vector2(mx + mh * 0.5 + cos(a3) * mh * 0.5, my + sin(a3) * mh * 0.5))
			poly(b, pts, z + 0.05, col.lightened(0.05), col)
			rect(b, mx + mw * 0.5 - 0.7, my, mx + mw * 0.5 + 0.7, y + 0.3, z + 0.08, col.darkened(0.06))
			rect(b, mx + mh * 0.5, my - 0.08, mx + mw - mh * 0.5, my + 0.08, z + 0.1, col.darkened(0.08))
			for wi in int((mw - mh) / 1.6):
				rect(b, mx + mh * 0.5 + 0.4 + wi * 1.6, my - mh * 0.32, mx + mh * 0.5 + 0.8 + wi * 1.6, my - mh * 0.12, z + 0.1, col.lerp(Color("9ad8ff"), 0.28))
			mx += mw + rng.randf_range(6.0, 14.0)
		elif r < 0.8:
			# a solar wing above the spine (on a mast)
			var sw := rng.randf_range(10.0, 16.0)
			rect(b, mx + sw * 0.5 - 0.1, y + 3.0, mx + sw * 0.5 + 0.1, y + 6.0, z, col)
			rect(b, mx, y + 6.0, mx + sw, y + 9.0, z + 0.05, col.lerp(Color("3a5a9a"), 0.35), col.lerp(Color("3a5a9a"), 0.25))
			for gx in int(sw / 2.0):
				rect(b, mx + gx * 2.0, y + 6.0, mx + gx * 2.0 + 0.08, y + 9.0, z + 0.08, col.darkened(0.1))
			rect(b, mx, y + 7.45, mx + sw, y + 7.55, z + 0.08, col.darkened(0.1))
			mx += sw + rng.randf_range(6.0, 12.0)
		else:
			# a dish on the spine
			rect(b, mx - 0.1, y + 3.0, mx + 0.1, y + 5.0, z, col)
			var pts2 := PackedVector2Array()
			for i in 9:
				var a3 := PI * float(i) / 8.0
				pts2.append(Vector2(mx + cos(a3) * 2.4, y + 5.0 + sin(a3) * 1.2))
			_fan_tri(b, pts2, z + 0.05, col.lightened(0.06))
			mx += rng.randf_range(10.0, 18.0)


static func _hull(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, base: float, col: Color, mist: Color, hi: Color) -> void:
	# a low stepped station hull: deck blocks, domes and antennae, all one connected line
	var x := x0
	while x < x1:
		var w := rng.randf_range(6.0, 14.0)
		var h := rng.randf_range(4.0, 9.0)
		var c := col.darkened(rng.randf_range(0.0, 0.06))
		_tower_rect(b, x, x + w, base, base + h, z, c, mist)
		rect(b, x, base + h - 0.3, x + w, base + h, z + 0.05, hi)
		var r := rng.randf()
		if r < 0.3:
			var pts := PackedVector2Array()
			for i in 9:
				var a := PI * float(i) / 8.0
				pts.append(Vector2(x + w * 0.5 + cos(a) * w * 0.3, base + h + sin(a) * w * 0.25))
			_fan_tri(b, pts, z, c.lightened(0.05))
		elif r < 0.6:
			rect(b, x + w * 0.3 - 0.08, base + h, x + w * 0.3 + 0.08, base + h + rng.randf_range(3.0, 6.0), z, c)
		for wi in int(w / 2.2):
			if rng.randf() < 0.5:
				rect(b, x + 0.8 + wi * 2.2, base + h - 2.0, x + 1.3 + wi * 2.2, base + h - 1.3, z + 0.06, c.lerp(Color("9ad8ff"), 0.35))
		x += w


static func _stars(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, y0: float, y1: float, n: int, col: Color) -> void:
	for k in n:
		var x := rng.randf_range(x0, x1)
		var y := rng.randf_range(y0, y1)
		var r := rng.randf_range(0.12, 0.3)
		var c := col.lerp(Color(1, 1, 1), rng.randf() * 0.4)
		b.quad4(Vector3(x, y - r, z), Vector3(x - r, y, z), Vector3(x, y + r, z), Vector3(x + r, y, z), c, c, c, c, Vector3.BACK)


static func _dome_cluster(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, col: Color, mist: Color, hi: Color) -> void:
	var r := rng.randf_range(5.0, 9.0)
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		pts.append(Vector2(x + cos(a) * r, base + sin(a) * r * 0.75))
	_fan_tri(b, pts, z, col.lightened(0.08))
	rect(b, x - r - 0.3, base - 0.6, x + r + 0.3, base + 0.3, z + 0.05, col.darkened(0.08))
	# rib lines on the dome
	for k in 3:
		var a2 := PI * (0.3 + 0.2 * float(k))
		rect(b, x + cos(a2) * r * 0.98 - 0.08, base, x + cos(a2) * r * 0.98 + 0.08, base + sin(a2) * r * 0.74, z + 0.06, col.darkened(0.05))
	# a googie tower beside it + a connecting tube
	var tx := x + r + rng.randf_range(3.0, 6.0)
	var th := rng.randf_range(10.0, 16.0)
	rect(b, tx - 0.35, base - 0.5, tx + 0.35, base + th, z, col)
	var disc := PackedVector2Array([Vector2(tx - 2.6, base + th), Vector2(tx + 2.6, base + th), Vector2(tx + 1.6, base + th + 0.9), Vector2(tx - 1.6, base + th + 0.9)])
	_fan_tri(b, disc, z + 0.05, col.lightened(0.1))
	rect(b, tx - 0.06, base + th + 0.9, tx + 0.06, base + th + 3.0, z, col)
	rect(b, x + r * 0.7, base + 0.6, tx, base + 1.5, z + 0.03, col.darkened(0.04))


static func _boulders(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, y: float, col: Color, g0: float, g1: float) -> void:
	var x := x0 + rng.randf_range(0.0, g0)
	while x < x1:
		var r := rng.randf_range(0.8, 2.0)
		var pts := PackedVector2Array()
		for i in 8:
			var a := PI * float(i) / 7.0
			pts.append(Vector2(x + cos(a) * r * rng.randf_range(0.85, 1.15), y + sin(a) * r * rng.randf_range(0.5, 0.8)))
		_fan_tri(b, pts, z, col.darkened(rng.randf_range(0.0, 0.1)))
		x += rng.randf_range(g0, g1)


static func _spire(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, h: float, w: float, col: Color, mist: Color, hi: Color) -> void:
	# a tapered rock spire with a couple of ledges and a lumpy tip
	var segs := 5
	var lw := w
	var y := base
	var cx := x
	for k in segs:
		var yn := y + h / float(segs)
		var nw := lw * rng.randf_range(0.7, 0.85)
		var ncx := cx + rng.randf_range(-0.6, 0.6)
		var c0 := col.lerp(mist, 0.5 * (1.0 - float(k) / float(segs)))
		var c1 := col.lerp(mist, 0.5 * (1.0 - float(k + 1) / float(segs)))
		b.quad4(Vector3(cx - lw * 0.5, y, z), Vector3(ncx - nw * 0.5, yn, z), Vector3(ncx + nw * 0.5, yn, z), Vector3(cx + lw * 0.5, y, z), c0, c1, c1, c0, Vector3.BACK)
		if k > 0 and rng.randf() < 0.5:
			rect(b, cx - lw * 0.6, y - 0.25, cx + lw * 0.6, y + 0.25, z + 0.05, c0.lightened(0.04))
		lw = nw
		cx = ncx
		y = yn
	b.tri3(Vector3(cx - lw * 0.5, y, z), Vector3(cx + lw * 0.5, y, z), Vector3(cx + rng.randf_range(-0.3, 0.3), y + lw * 1.2, z), col, col, col.lightened(0.04), Vector3.BACK)


static func _kelp(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, h: float, col: Color, mist: Color) -> void:
	var p := Vector2(x, base)
	var segs := 7
	var ph := rng.randf() * TAU
	for k in segs:
		var q := Vector2(x + sin(ph + k * 0.9) * 0.8, base + h * float(k + 1) / float(segs))
		var w := 0.35 * (1.0 - float(k) / float(segs) * 0.5)
		var c0 := col.lerp(mist, 0.5 * (1.0 - float(k) / float(segs)))
		var c1 := col.lerp(mist, 0.5 * (1.0 - float(k + 1) / float(segs)))
		b.quad4(Vector3(p.x - w, p.y, z), Vector3(q.x - w, q.y, z), Vector3(q.x + w, q.y, z), Vector3(p.x + w, p.y, z), c0, c1, c1, c0, Vector3.BACK)
		if k % 2 == 1:
			var sd := 1.0 if k % 4 == 1 else -1.0
			b.tri3(Vector3(q.x, q.y, z), Vector3(q.x + sd * 1.1, q.y + 0.5, z), Vector3(q.x + sd * 0.2, q.y - 0.7, z), c1, c1, c1, Vector3.BACK)
		p = q


static func _fan(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, r: float, col: Color, mist: Color) -> void:
	rect(b, x - 0.15, base - 2.0, x + 0.15, base, z, col.lerp(mist, 0.3))
	var pts := PackedVector2Array()
	pts.append(Vector2(x, base))
	for i in 9:
		var a := deg_to_rad(20.0 + 140.0 * float(i) / 8.0)
		pts.append(Vector2(x + cos(a) * r * rng.randf_range(0.85, 1.1), base + sin(a) * r * rng.randf_range(0.85, 1.05)))
	_fan_tri(b, pts, z, col)


static func _tendril(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, h: float, col: Color, mist: Color, hi: Color) -> void:
	var p := Vector2(x, base - 6.0)
	var segs := 7
	var ph := rng.randf() * TAU
	var w := rng.randf_range(1.2, 2.0)
	for k in segs:
		var q := Vector2(x + sin(ph + k * 0.7) * 1.4, base - 6.0 + h * float(k + 1) / float(segs))
		var w1 := w * (1.0 - float(k + 1) / float(segs) * 0.7)
		var w0 := w * (1.0 - float(k) / float(segs) * 0.7)
		var c0 := col.lerp(mist, 0.5 * (1.0 - float(k) / float(segs)))
		var c1 := col.lerp(mist, 0.5 * (1.0 - float(k + 1) / float(segs)))
		b.quad4(Vector3(p.x - w0, p.y, z), Vector3(q.x - w1, q.y, z), Vector3(q.x + w1, q.y, z), Vector3(p.x + w0, p.y, z), c0, c1, c1, c0, Vector3.BACK)
		p = q
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * float(i) / 10.0
		pts.append(Vector2(p.x + cos(a) * w * 0.7, p.y + sin(a) * w * 0.6))
	poly(b, pts, z + 0.05, col.lightened(0.06))


static func _tower(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, col: Color, mist: Color, hi: Color) -> void:
	# an old lighthouse on the headland: tapered tower, gallery, lamp room, cap
	var h := rng.randf_range(9.0, 12.0)
	b.quad4(Vector3(x - 1.4, base - 3.0, z), Vector3(x - 0.9, base + h, z), Vector3(x + 0.9, base + h, z), Vector3(x + 1.4, base - 3.0, z), mist, col, col, mist, Vector3.BACK)
	for k in 3:
		var yy := base + 1.5 + k * 3.0
		rect(b, x - 1.25 + k * 0.1, yy, x + 1.25 - k * 0.1, yy + 0.9, z + 0.05, col.lerp(Color("e0d0c0"), 0.25))
	rect(b, x - 1.4, base + h, x + 1.4, base + h + 0.35, z + 0.05, col.darkened(0.05))
	rect(b, x - 0.7, base + h + 0.35, x + 0.7, base + h + 1.6, z, col.lerp(Color("ffe08a"), 0.3))
	b.tri3(Vector3(x - 0.95, base + h + 1.6, z), Vector3(x + 0.95, base + h + 1.6, z), Vector3(x, base + h + 2.8, z), col.darkened(0.05), col.darkened(0.05), col, Vector3.BACK)


static func _palm_sil(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, h: float, col: Color) -> void:
	var lean := rng.randf_range(-1.5, 1.5)
	var top := Vector2(x + lean, base + h)
	b.quad4(Vector3(x - 0.22, base - 3.0, z), Vector3(top.x - 0.14, top.y, z), Vector3(top.x + 0.14, top.y, z), Vector3(x + 0.22, base - 3.0, z), col, col, col, col, Vector3.BACK)
	for i in 6:
		var a := deg_to_rad(-20.0 + 44.0 * float(i)) if i < 5 else deg_to_rad(200.0)
		var ln := rng.randf_range(2.2, 3.2)
		var tip := top + Vector2(cos(a), sin(a) * 0.45 - 0.55) * ln
		var mid := top + Vector2(cos(a), sin(a) * 0.45 + 0.15) * ln * 0.5
		var nn := Vector2(-(tip - top).normalized().y, (tip - top).normalized().x) * 0.35
		b.tri3(Vector3(top.x, top.y, z), Vector3(mid.x + nn.x, mid.y + nn.y, z), Vector3(tip.x, tip.y, z), col, col, col.darkened(0.04), Vector3.BACK)
		b.tri3(Vector3(top.x, top.y, z), Vector3(tip.x, tip.y, z), Vector3(mid.x - nn.x, mid.y - nn.y, z), col, col.darkened(0.04), col, Vector3.BACK)


# ------------------------------------------------------------------ biome helpers

## append a whole Art builder to a GM-style batch Dictionary ({"v","n","c","i"}) in one go
## (GM.add copies the batch arrays on every call; this copies once)
static func into(d: Dictionary, b: MB) -> void:
	if b.empty():
		return
	var v: PackedVector3Array = d["v"]
	var n: PackedVector3Array = d["n"]
	var c: PackedColorArray = d["c"]
	var ii: PackedInt32Array = d["i"]
	var base := v.size()
	v.append_array(b.v)
	n.append_array(b.n)
	c.append_array(b.c)
	var add := PackedInt32Array()
	add.resize(b.i.size())
	for k in b.i.size():
		add[k] = b.i[k] + base
	ii.append_array(add)
	d["v"] = v
	d["n"] = n
	d["c"] = c
	d["i"] = ii


## stone courses, grime, arrow slits, chipped damage and rubble on a fortress wall whose
## front face is at z (x0..x1, from y up h)
static func fortress_detail(x0: float, x1: float, y: float, z: float, h: float, stone_c: Color) -> MB:
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed(x0, x1, "fort")
	var seam := stone_c.darkened(0.3)
	var zz := z + DZ
	# grime toward the foot of the wall (opaque overlay that matches the wall colour at the top)
	rect(b, x0, y, x1, y + 3.5, zz - 0.004, stone_c, stone_c.darkened(0.28))
	var row := 0
	var yy := y + 2.6
	while yy < y + h - 0.3:
		rect(b, x0, yy - 0.04, x1, yy + 0.04, zz, seam)
		rect(b, x0, yy - 0.09, x1, yy - 0.04, zz, stone_c.lightened(0.1))
		var off := 1.1 if row % 2 == 0 else 0.0
		var sx := x0 + off + 0.3
		var yn := minf(yy + 1.1, y + h - 0.3)
		while sx < x1 - 0.2:
			rect(b, sx - 0.04, yy + 0.04, sx + 0.04, yn - 0.04, zz, seam)
			sx += 2.2
		yy += 1.1
		row += 1
	# arrow slits high on the wall
	var ax := x0 + 9.0
	while ax < x1 - 3.0:
		rect(b, ax - 0.13, y + h - 3.3, ax + 0.13, y + h - 1.7, zz + 0.004, stone_c.darkened(0.55))
		rect(b, ax - 0.2, y + h - 3.38, ax + 0.2, y + h - 3.3, zz + 0.004, stone_c.lightened(0.12))
		ax += 12.0
	# rubble piles at the foot
	var dx := x0 + rng.randf_range(3.0, 8.0)
	while dx < x1 - 2.0:
		for k in rng.randi_range(2, 4):
			stone(b, Vector3(dx + rng.randf_range(-1.2, 1.2), y + 0.15, z + rng.randf_range(0.2, 0.9)), rng.randf_range(0.25, 0.5), stone_c.darkened(rng.randf_range(0.05, 0.2)), rng, 0.8)
		dx += rng.randf_range(9.0, 17.0)
	return b


## an organic goo spire (stacked, wobbling, tapering lumps), base at y
static func goo_spire(b: MB, rng: RandomNumberGenerator, x: float, y: float, z: float, h: float, r0: float, col: Color) -> Vector3:
	var segs := 4
	var cx := x
	var yy := y
	var r := r0 * 0.85
	for k in segs:
		var sh := h / float(segs)
		var nr := r * rng.randf_range(0.55, 0.72)
		var lean := rng.randf_range(-8.0, 8.0)
		# calm: smooth tapering, darker toward the base (grime), no rings
		var cc := col.darkened(0.3 - 0.07 * float(k))
		b.prim(Toon.cyl_mesh(nr, r, sh * 1.04, 8), GM.xf(Vector3(cx, yy + sh * 0.5, z), Vector3(0, rng.randf() * 40.0, lean)), cc)
		cx += sin(deg_to_rad(-lean)) * sh
		yy += sh
		r = nr
	b.prim(Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(cx, yy, z), Vector3.ZERO, Vector3(r, r * 1.4, r)), col.darkened(0.04))
	return Vector3(cx, yy + r * 1.2, z)


# ------------------------------------------------------------------ desert (D1 dunes, D2 spaceport)

## One desert backdrop layer. Cool, dusty mauve dunes behind a warm play plane (heroes pop),
## mesas and arches standing on the dunes, two moons in the far sky; spaceport adds the spice
## refinery and spaceport skyline in the mid layer.
static func _desert_layer(b: MB, rng: RandomNumberGenerator, port: bool, li: int, x0: float, x1: float, z: float, base: float, col: Color, mist: Color, hi: Color, st: Dictionary) -> void:
	if li == 2:
		_moons(b, x0, x1, z - 4.0, base, col, st)
		_dunes(b, rng, x0, x1, z, base, 12.0, 26.0, 70.0, col, mist)
		var mx := x0 + rng.randf_range(10.0, 40.0)
		while mx < x1:
			_mesa(b, rng, mx, base + 10.0, z + 0.5, rng.randf_range(16.0, 30.0), rng.randf_range(9.0, 16.0), col.lerp(mist, 0.15), mist)
			mx += rng.randf_range(70.0, 130.0)
	elif li == 1:
		var P := _dunes(b, rng, x0, x1, z + 1.0, base, 6.0, 13.0, 46.0, col, mist)
		var x := x0 + rng.randf_range(0.0, 30.0)
		while x < x1:
			var gy := base + _ridge_y(P, x) - 1.0
			if port:
				var r := rng.randf()
				if r < 0.4:
					_refinery(b, rng, x, gy, z, col, mist, hi, st)
					x += rng.randf_range(30.0, 46.0)
				elif r < 0.7:
					_port_tower(b, rng, x, gy, z, col, mist, hi)
					x += rng.randf_range(22.0, 34.0)
				else:
					_hangar(b, rng, x, gy, z, rng.randf_range(12.0, 18.0), col, mist, hi)
					x += rng.randf_range(24.0, 32.0)
			else:
				if rng.randf() < 0.5:
					_mesa(b, rng, x, gy, z, rng.randf_range(12.0, 22.0), rng.randf_range(6.0, 12.0), col, mist)
				else:
					_arch(b, rng, x, gy, z, rng.randf_range(12.0, 18.0), rng.randf_range(8.0, 12.0), col, mist)
				x += rng.randf_range(45.0, 90.0)
	else:
		var N := _dunes(b, rng, x0, x1, z, base, 3.5, 7.5, 30.0, col, mist)
		var x2 := x0 + rng.randf_range(10.0, 40.0)
		while x2 < x1:
			var gy2 := base + _ridge_y(N, x2) - 0.5
			_rock_spire(b, rng, x2, gy2, z + 0.3, rng.randf_range(4.0, 7.0), col.darkened(0.06), mist)
			x2 += rng.randf_range(40.0, 80.0)


## smooth dunes: a lit windward slope and a darker lee face for each crest (sharp crest line)
static func _dunes(b: MB, rng: RandomNumberGenerator, x0: float, x1: float, z: float, base: float, h0: float, h1: float, wl: float, col: Color, mist: Color) -> Dictionary:
	var P := _ridge(b, rng, x0, x1, z, base, h0, h1, 0.0, 3.0, col, mist)
	P["rough"] = 0.0
	# lee faces: the steep side of each crest, a touch darker and cooler
	var lee := col.darkened(0.1).lerp(Color("6a5a8a"), 0.08)
	var x := x0 + rng.randf_range(0.0, wl * 0.5)
	while x < x1:
		var w := rng.randf_range(wl * 0.25, wl * 0.45)
		var cy := base + _ridge_y(P, x)
		var ey := base + _ridge_y(P, x + w)
		b.tri3(Vector3(x, cy, z + 0.05), Vector3(x + w, minf(ey, cy) - (cy - base) * 0.45, z + 0.05), Vector3(x, cy - (cy - base) * 0.55, z + 0.05), lee, lee.lerp(mist, 0.5), lee.lerp(mist, 0.4), Vector3.BACK)
		x += rng.randf_range(wl * 0.6, wl * 1.2)
	return P


## a flat-topped mesa with strata bands and talus at the foot
static func _mesa(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, w: float, h: float, col: Color, mist: Color) -> void:
	var tw := w * rng.randf_range(0.6, 0.8)
	var c0 := col.darkened(0.06)
	var top := col.lightened(0.08)
	var pts := PackedVector2Array([Vector2(x - w * 0.5, base), Vector2(x - tw * 0.5, base + h), Vector2(x + tw * 0.5, base + h), Vector2(x + w * 0.5, base)])
	b.quad4(Vector3(pts[0].x, pts[0].y, z), Vector3(pts[1].x, pts[1].y, z), Vector3(pts[2].x, pts[2].y, z), Vector3(pts[3].x, pts[3].y, z), mist, c0, c0, mist, Vector3.BACK)
	# cap rock: a slightly wider, lighter slab
	rect(b, x - tw * 0.5 - 0.6, base + h - 0.9, x + tw * 0.5 + 0.6, base + h + 0.3, z + 0.05, top)
	# strata bands
	for k in 3:
		var t := 0.25 + 0.22 * float(k)
		var yy := base + h * t
		var hw := lerpf(w, tw, t) * 0.5
		rect(b, x - hw, yy, x + hw, yy + h * 0.05, z + 0.04, c0.lerp(top, 0.5 if k % 2 == 0 else 0.0).darkened(0.03 * k))
	# talus
	b.tri3(Vector3(x - w * 0.5 - w * 0.2, base, z + 0.06), Vector3(x - w * 0.5, base + h * 0.25, z + 0.06), Vector3(x - w * 0.3, base, z + 0.06), mist, c0, mist, Vector3.BACK)
	b.tri3(Vector3(x + w * 0.3, base, z + 0.06), Vector3(x + w * 0.5, base + h * 0.25, z + 0.06), Vector3(x + w * 0.5 + w * 0.2, base, z + 0.06), mist, c0, mist, Vector3.BACK)


## a natural rock arch: two legs and a sagging span, sky through the middle
static func _arch(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, w: float, h: float, col: Color, mist: Color) -> void:
	var c0 := col.darkened(0.05)
	var lw := w * 0.22
	for s in [-1.0, 1.0]:
		var lx: float = x + s * (w * 0.5 - lw * 0.5)
		b.quad4(Vector3(lx - lw * 0.6, base, z), Vector3(lx - lw * 0.45, base + h, z), Vector3(lx + lw * 0.45, base + h, z), Vector3(lx + lw * 0.6, base, z), mist, c0, c0, mist, Vector3.BACK)
	# the span: an arc of quads, thick at the ends
	var n := 8
	for i in n:
		var t0 := float(i) / float(n)
		var t1 := float(i + 1) / float(n)
		var ax0 := x - w * 0.5 + w * t0
		var ax1 := x - w * 0.5 + w * t1
		var th0 := h * (0.12 + 0.2 * absf(t0 - 0.5))
		var th1 := h * (0.12 + 0.2 * absf(t1 - 0.5))
		var y0 := base + h + sin(t0 * PI) * h * 0.08
		var y1 := base + h + sin(t1 * PI) * h * 0.08
		b.quad4(Vector3(ax0, y0 - th0, z), Vector3(ax0, y0 + 0.6, z), Vector3(ax1, y1 + 0.6, z), Vector3(ax1, y1 - th1, z), c0.darkened(0.04), col.lightened(0.06), col.lightened(0.06), c0.darkened(0.04), Vector3.BACK)
	rect(b, x - w * 0.5 - 0.4, base + h * 0.45, x + w * 0.5 + 0.4, base + h * 0.45 + 0.5, z + 0.04, c0.lerp(mist, 0.3))


## a short weathered rock spire (near dunes)
static func _rock_spire(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, h: float, col: Color, mist: Color) -> void:
	var w := h * rng.randf_range(0.35, 0.5)
	var pts := PackedVector2Array([Vector2(x - w * 0.5, base), Vector2(x - w * 0.35, base + h * 0.6), Vector2(x - w * 0.15, base + h), Vector2(x + w * 0.25, base + h * 0.92), Vector2(x + w * 0.5, base)])
	poly(b, pts, z, col, col.lightened(0.04))
	rect(b, x - w * 0.42, base + h * 0.35, x + w * 0.45, base + h * 0.38, z + 0.03, col.lightened(0.07))


## two moons: a big pale one with dark seas and a small cool one (every ~130 m so a pair is
## almost always in view of the far layer)
static func _moons(b: MB, x0: float, x1: float, z: float, base: float, col: Color, st: Dictionary) -> void:
	var sky: Color = st.get("sky_top", Color("3a6a9a"))
	var m1 := Color("fff0d8").lerp(sky, 0.18)
	var m2 := Color("cfe6ff").lerp(sky, 0.28)
	var x := ceilf(x0 / 130.0) * 130.0 + 20.0
	while x < x1:
		_disc(b, x, base + 24.0, z, 5.0, m1, 20)
		_disc(b, x + 1.5, base + 25.0, z + 0.02, 1.3, m1.darkened(0.12), 10)
		_disc(b, x - 1.8, base + 22.8, z + 0.02, 0.9, m1.darkened(0.1), 10)
		_disc(b, x + 11.0, base + 27.0, z, 2.2, m2, 14)
		x += 130.0


static func _disc(b: MB, x: float, y: float, z: float, r: float, col: Color, n: int) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / float(n)
		pts.append(Vector2(x + cos(a) * r, y + sin(a) * r))
	poly(b, pts, z, col)


## a spice refinery block: cracking towers with flare tips, sphere tanks and a pipe rack
static func _refinery(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, col: Color, mist: Color, hi: Color, st: Dictionary) -> void:
	var spice: Color = (st["accent"] as Color).lerp(col, 0.45)
	var w := rng.randf_range(16.0, 24.0)
	_tower_rect(b, x, x + w, base, base + 5.0, z, col, mist)
	rect(b, x, base + 5.0, x + w, base + 5.4, z + 0.04, hi)
	# stacks
	for k in rng.randi_range(2, 3):
		var sx := x + 2.0 + float(k) * w / 3.2
		var sh := rng.randf_range(12.0, 20.0)
		_tower_rect(b, sx - 0.6, sx + 0.6, base + 5.0, base + sh, z, col.darkened(0.03), col)
		for yy in [0.45, 0.75]:
			rect(b, sx - 0.8, base + sh * yy, sx + 0.8, base + sh * yy + 0.35, z + 0.03, col.lightened(0.05))
		_disc(b, sx, base + sh + 0.5, z + 0.04, 0.6, spice.lightened(0.15), 8)
	# sphere tanks on legs
	var tx := x + w * 0.65
	var r := rng.randf_range(2.2, 3.0)
	rect(b, tx - r * 0.6, base + 5.0, tx - r * 0.45, base + 5.0 + r, z, col.darkened(0.06))
	rect(b, tx + r * 0.45, base + 5.0, tx + r * 0.6, base + 5.0 + r, z, col.darkened(0.06))
	_disc(b, tx, base + 5.0 + r * 1.6, z + 0.03, r, col.lightened(0.04), 14)
	rect(b, tx - r, base + 5.0 + r * 1.6 - 0.15, tx + r, base + 5.0 + r * 1.6 + 0.15, z + 0.05, spice)
	# pipe rack
	rect(b, x - 6.0, base + 2.6, x, base + 3.0, z + 0.02, col.darkened(0.05))
	rect(b, x - 6.0, base + 3.4, x, base + 3.7, z + 0.02, col.darkened(0.05))


## a spaceport control tower with a saucer cab and a landed lander on a pad beside it
static func _port_tower(b: MB, rng: RandomNumberGenerator, x: float, base: float, z: float, col: Color, mist: Color, hi: Color) -> void:
	var h := rng.randf_range(14.0, 20.0)
	b.quad4(Vector3(x - 1.6, base, z), Vector3(x - 0.8, base + h, z), Vector3(x + 0.8, base + h, z), Vector3(x + 1.6, base, z), mist, col, col, mist, Vector3.BACK)
	poly(b, PackedVector2Array([Vector2(x - 3.6, base + h), Vector2(x - 2.4, base + h + 1.6), Vector2(x + 2.4, base + h + 1.6), Vector2(x + 3.6, base + h), Vector2(x + 2.0, base + h - 0.8), Vector2(x - 2.0, base + h - 0.8)]), z + 0.03, col.lightened(0.06))
	rect(b, x - 2.6, base + h + 0.3, x + 2.6, base + h + 0.8, z + 0.05, hi.lerp(Color("ffd27a"), 0.3))
	rect(b, x - 0.06, base + h + 1.6, x + 0.06, base + h + 4.0, z, col)
	# lander on its pad
	var lx := x + rng.randf_range(7.0, 10.0)
	rect(b, lx - 4.5, base, lx + 4.5, base + 0.7, z + 0.02, col.darkened(0.05))
	poly(b, PackedVector2Array([Vector2(lx - 3.6, base + 1.6), Vector2(lx - 1.8, base + 3.6), Vector2(lx + 1.8, base + 3.6), Vector2(lx + 3.6, base + 1.6), Vector2(lx + 2.4, base + 0.9), Vector2(lx - 2.4, base + 0.9)]), z + 0.03, col.lightened(0.04))
	for s in [-1.0, 1.0]:
		b.quad4(Vector3(lx + s * 2.2, base + 1.2, z + 0.01), Vector3(lx + s * 2.5, base + 1.4, z + 0.01), Vector3(lx + s * 3.4, base + 0.7, z + 0.01), Vector3(lx + s * 3.1, base + 0.7, z + 0.01), col.darkened(0.08), col.darkened(0.08), col.darkened(0.08), col.darkened(0.08), Vector3.BACK)
	_disc(b, lx, base + 4.0, z + 0.02, 1.1, col.lightened(0.02), 10)


# ------------------------------------------------------------------ big walls (round 2)

## darken every vertex added since `start` that sits below y = gy (a grime gradient at the foot)
static func _grime(b: MB, start: int, y0: float, gy: float, amt: float) -> void:
	for i in range(start, b.v.size()):
		var y := b.v[i].y
		if y < gy:
			b.c[i] = b.c[i].darkened(amt * clampf((gy - y) / maxf(0.01, gy - y0), 0.0, 1.0))


## Structure for a big flat industrial wall whose front face is at z, spanning x0..x1, y0..y1:
## recessed bays with shadowed tops and lit sills, ribs with bolts at the joins, a low conduit
## with brackets, signage plates, a lit slot here and there, and grime at the foot.
## gaps: Array of Vector2(xa, xb) x ranges to leave alone (windows / doors).
static func panel_wall(x0: float, x1: float, y0: float, y1: float, z: float, base: Color, seed_v: int, gaps: Array = [], bay: float = 4.0, ribs: bool = true) -> MB:
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var h := y1 - y0
	var dk := base.darkened(0.16)
	var rib := base.darkened(0.3)
	var lit := base.lerp(Color(1, 1, 1), 0.45)
	var zz := z + DZ
	var bx := floorf(x0 / bay) * bay
	var k := 0
	while bx < x1:
		var a := maxf(bx, x0)
		var e := minf(bx + bay, x1)
		var skip := false
		for g in gaps:
			var gv: Vector2 = g
			if a < gv.y - 0.05 and e > gv.x + 0.05:
				skip = true
		if e - a > 1.2 and not skip:
			var rows: Array = [[y0 + 0.7, y0 + h * 0.48], [y0 + h * 0.52 + 0.1, y1 - 0.6]] if h > 5.0 else [[y0 + 0.6, y1 - 0.5]]
			for r in rows:
				var ra: float = r[0]
				var rb2: float = r[1]
				if rb2 - ra < 0.6:
					continue
				var ia := a + 0.35
				var ie := e - 0.35
				rect(b, ia, ra, ie, rb2, zz, dk, dk.darkened(0.06))
				rect(b, ia, rb2 - 0.14, ie, rb2, zz + DZ, base.darkened(0.42))           # shadowed top lip
				rect(b, ia, ra, ie, ra + 0.07, zz + DZ, base.lightened(0.14))             # lit sill
				rect(b, ia, ra, ia + 0.06, rb2, zz + DZ, base.darkened(0.3))
				rect(b, ie - 0.06, ra, ie, rb2, zz + DZ, base.lightened(0.08))
			# a signage plate / hazard plate / lit slot on some bays
			var roll := rng.randf()
			var my := y0 + h * 0.36
			var mx := (a + e) * 0.5
			if roll < 0.18:
				bevel_box(b, Vector3(mx, my, z + 0.03), Vector3(1.4, 0.55, 0.06), Color("e8e4d4"), Color("b8b4a4"), 0.02, 0.0)
				hazard(b, mx - 0.62, my - 0.2, mx + 0.62, my - 0.06, z + 0.07, Color("ffcf3a"), INK.lerp(base, 0.2), 0.16)
				rect(b, mx - 0.55, my + 0.04, mx + 0.25, my + 0.14, z + 0.07, INK.lerp(base, 0.3))
			elif roll < 0.3:
				rect(b, mx - 0.9, y0 + h * 0.74, mx + 0.9, y0 + h * 0.74 + 0.22, zz + DZ * 2.0, lit)
				rect(b, mx - 0.98, y0 + h * 0.74 - 0.06, mx + 0.98, y0 + h * 0.74, zz + DZ * 2.0, rib)
			elif roll < 0.42:
				vent(b, mx - 0.6, y0 + h * 0.2, mx + 0.6, y0 + h * 0.2 + 0.5, zz + DZ * 2.0, base.darkened(0.05), base.darkened(0.6))
		# a rib at every bay join (proud, darker, bolted)
		if ribs and bx > x0 + 0.3 and bx < x1 - 0.3:
			var ok := true
			for g in gaps:
				var gv2: Vector2 = g
				if bx > gv2.x - 0.3 and bx < gv2.y + 0.3:
					ok = false
			if ok:
				bevel_box(b, Vector3(bx, (y0 + y1) * 0.5, z + 0.1), Vector3(0.34, h, 0.2), rib.lightened(0.08), rib, 0.04, 0.0)
				var by := y0 + 0.6
				while by < y1 - 0.3:
					bolt(b, bx, by, z + 0.21, 0.05, _metal(base))
					by += 1.3
		bx += bay
		k += 1
	# a low conduit with brackets
	var cy := y0 + minf(1.1, h * 0.16)
	var cx := x0
	while cx < x1 - 0.05:
		var cn := minf(cx + 6.0, x1)
		b.prim(Toon.cyl_mesh(0.1, 0.1, cn - cx, 8), GM.xf(Vector3((cx + cn) * 0.5, cy, z + 0.28), Vector3(0, 0, 90)), base.darkened(0.2).lerp(Color("c98a4a"), 0.25))
		cx = cn
	var kx := ceilf(x0 / 2.0) * 2.0
	while kx < x1:
		bevel_box(b, Vector3(kx, cy, z + 0.16), Vector3(0.12, 0.34, 0.3), rib, rib, 0.02, 0.0)
		kx += 2.0
	_grime(b, 0, y0, y0 + minf(1.6, h * 0.3), 0.3)
	return b


## Inset panels, frames and grime for the deco hall's flat marble bands (bs_biome_city.hall).
## Front face of the wall at z; wainscot y0..wa, piers between windows given by `gaps`.
static func deco_wall(x0: float, x1: float, y0: float, wa: float, z: float, wall: Color, trim: Color, seed_v: int) -> MB:
	var b := MB.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var zz := z + DZ
	# wainscot: framed inset panels every 2.5 m
	var px := ceilf(x0 / 2.5) * 2.5
	while px < x1 - 0.5:
		var a := maxf(px + 0.2, x0 + 0.2)
		var e := minf(px + 2.3, x1 - 0.2)
		if e - a > 0.8 and wa - y0 > 1.0:
			var ia := y0 + 0.4
			var ib := wa - 0.4
			rect(b, a, ia, e, ib, zz, wall.darkened(0.12))
			rect(b, a, ib - 0.08, e, ib, zz + DZ, trim.darkened(0.15))
			rect(b, a, ia, e, ia + 0.08, zz + DZ, trim.darkened(0.15))
			rect(b, a, ia, a + 0.08, ib, zz + DZ, trim.darkened(0.25))
			rect(b, e - 0.08, ia, e, ib, zz + DZ, trim.darkened(0.25))
			# a deco diamond in the middle
			var mx := (a + e) * 0.5
			var my := (ia + ib) * 0.5
			var r := minf(0.35, (ib - ia) * 0.3)
			poly(b, PackedVector2Array([Vector2(mx, my + r), Vector2(mx + r * 1.3, my), Vector2(mx, my - r), Vector2(mx - r * 1.3, my)]), zz + DZ * 2.0, trim.darkened(0.05))
		px += 2.5
	_grime(b, 0, y0, y0 + 1.2, 0.25)
	return b


# ------------------------------------------------------------------ set dressing (round 2)

## Kit.ground runs register here (per parent node), so dress() can stand things on them.
static func _note_run(host: Node, x0: float, x1: float, top_y: float) -> void:
	if host == null:
		return
	var runs: Array = host.get_meta("bs_runs", [])
	runs.append(Vector3(x0, x1, top_y))
	host.set_meta("bs_runs", runs)


## Metal Slug-style set dressing behind the play plane (z -3.25..-2.35, never in front of a
## hero), standing on the ground runs built with Kit.ground under `m` between x0 and x1.
## biome: st["biome"] (or "" for a generic mix); density ~1 = a piece every 5-10 m. One merged,
## shadowless mesh per 24 m chunk; colours a touch darker than the play plane.
static func dress(m: Node3D, x0: float, x1: float, biome: String = "", density: float = 1.0, seed_v: int = 0) -> void:
	if density <= 0.0:
		return
	var runs := _gather_runs(m)
	if runs.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v if seed_v != 0 else hash("%.1f|%.1f|%s" % [x0, x1, biome])
	var vigs: Array = _vignettes(biome)
	var kinds: Array = _dress_kinds(biome)
	var chunks := {}
	var used := {}
	for r in runs:
		var rv: Vector3 = r
		var a := maxf(rv.x, x0) + 1.5
		var e := minf(rv.y, x1) - 1.5
		if e - a < 5.0:
			continue
		# one recognisable vignette per 24 m chunk (most chunks), plus a filler piece
		var cx := floorf(a / CHUNK) * CHUNK
		while cx < e:
			var ci := int(floorf(cx / CHUNK))
			var lo := maxf(a, cx + 1.0)
			var hi := minf(e - 6.0, cx + CHUNK - 7.0)
			if hi > lo and not used.has(ci) and rng.randf() < clampf(0.8 * density, 0.0, 1.0):
				used[ci] = true
				if not chunks.has(ci):
					chunks[ci] = MB.new()
				var vx := rng.randf_range(lo, hi)
				_vignette(chunks[ci], rng, String(vigs[rng.randi() % vigs.size()]), vx, rv.z)
				# a small filler piece a little way off
				var fx := vx + rng.randf_range(9.0, 13.0)
				if fx < e - 2.0 and fx < cx + CHUNK - 1.0 and rng.randf() < 0.6 * density:
					_dress_piece(chunks[ci], rng, String(kinds[rng.randi() % kinds.size()]), fx, rv.z, -2.6 + rng.randf_range(-0.2, 0.2))
			cx += CHUNK
	for ci in chunks:
		var cb: MB = chunks[ci]
		# calmer than the play plane: a touch darker and greyer
		for i in cb.c.size():
			var c: Color = cb.c[i]
			var g := (c.r + c.g + c.b) / 3.0
			cb.c[i] = c.lerp(Color(g, g, g, c.a), 0.15).darkened(0.08)
		var mi := out(m, cb, true, "Dress%d" % int(ci))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## ground runs registered under m or any of its descendants, in m's local space
static func _gather_runs(m: Node3D) -> Array:
	var outv: Array = []
	var stack: Array = [m]
	var inv := m.global_transform.affine_inverse() if m.is_inside_tree() else Transform3D.IDENTITY
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.has_meta("bs_runs"):
			var xf := Transform3D.IDENTITY
			if n is Node3D and n != m and m.is_inside_tree() and (n as Node3D).is_inside_tree():
				xf = inv * (n as Node3D).global_transform
			for r in n.get_meta("bs_runs"):
				var rv: Vector3 = r
				var p0 := xf * Vector3(rv.x, rv.z, 0)
				var p1 := xf * Vector3(rv.y, rv.z, 0)
				outv.append(Vector3(p0.x, p1.x, p0.y))
		for ch in n.get_children():
			stack.append(ch)
	return outv


static func _vignettes(biome: String) -> Array:
	match biome:
		"beach", "hills":
			return ["boat", "lifeguard", "sandbag_wall", "sandcastle"]
		"city", "deco":
			return ["toppled_statue", "planters", "diving_bell"]
		"trench":
			return ["ship_ribs", "anchor_chain", "coral_heads"]
		"launch":
			return ["fuel_tanks", "gantry_legs", "pallets", "forklift"]
		"station":
			return ["consoles", "cargo", "valves"]
		"moon":
			return ["rover", "flag", "crater_rim", "dish"]
		"core":
			return ["slop_vat", "valves"]
		"desert":
			return ["harvester_wreck", "ship_hull", "ribcage", "tents", "spice_cache", "broken_thumper"]
	return ["sandbag_wall", "pallets", "valves"]


# little shape helpers for the vignettes (world-space position, degrees)
static func _vc(b: MB, r0: float, r1: float, h: float, pos: Vector3, rot: Vector3, col: Color, seg: int = 10) -> void:
	b.prim(Toon.cyl_mesh(r0, r1, h, seg), GM.xf(pos, rot), col)


static func _vs(b: MB, pos: Vector3, sc: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, seg: int = 10) -> void:
	b.prim(Toon.sphere_mesh(1.0, -1.0, seg, maxi(3, seg / 2)), GM.xf(pos, rot, sc), col)


static func _vb(b: MB, pos: Vector3, size: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
	bevel_box(b, Vector3.ZERO, size, col.lightened(0.07), col, clampf(minf(size.x, minf(size.y, size.z)) * 0.15, 0.02, 0.1), 0.25, GM.xf(pos, rot))


## one Metal Slug-style vignette (2-4 props, bigger pieces at the back) standing at (x, gy)
static func _vignette(b: MB, rng: RandomNumberGenerator, kd: String, x: float, gy: float) -> void:
	var zb := -3.3   # back
	var zm := -2.75  # middle
	match kd:
		# ---------------------------------------------------------------- beach
		"boat":
			var hc := Color("c8553a")
			_vs(b, Vector3(x + 2.0, gy + 0.2, zb), Vector3(2.2, 0.75, 0.9), hc, Vector3(0, 0, 8), 14)
			_vb(b, Vector3(x + 2.0, gy + 0.62, zb + 0.1), Vector3(3.8, 0.12, 1.2), Color("e8e0cc"), Vector3(0, 0, 8))
			for k in 2:
				_vb(b, Vector3(x + 1.4 + k * 1.3, gy + 0.72 + k * 0.18, zb + 0.1), Vector3(0.2, 0.1, 1.3), Color("8a5a3a"), Vector3(0, 0, 8))
			_vc(b, 0.04, 0.04, 2.6, Vector3(x + 4.2, gy + 0.3, zm), Vector3(0, 0, 70), Color("9a7a5a"), 5)
			_vb(b, Vector3(x + 5.3, gy + 0.08, zm), Vector3(0.6, 0.06, 0.2), Color("9a7a5a"), Vector3(0, 0, -20))
			_dress_piece(b, rng, "buoy", x - 0.6, gy, zm)
		"lifeguard":
			var wd := Color("e8e4d8")
			for lx in [x, x + 2.0]:
				for lz in [zb - 0.4, zb + 0.6]:
					_vc(b, 0.08, 0.1, 2.6, Vector3(lx, gy + 1.3, lz), Vector3.ZERO, wd.darkened(0.1), 6)
			_vb(b, Vector3(x + 1.0, gy + 2.65, zb + 0.1), Vector3(2.6, 0.15, 1.4), Color("8a6a4a"))
			_vb(b, Vector3(x + 1.0, gy + 3.3, zb - 0.1), Vector3(1.8, 1.2, 1.0), Color("d84a3a"))
			poly(b, PackedVector2Array([Vector2(x - 0.1, gy + 3.9), Vector2(x + 2.1, gy + 3.9), Vector2(x + 1.0, gy + 4.6)]), zb + 0.42, Color("f0e8d8"))
			rect(b, x + 0.85, gy + 3.05, x + 1.15, gy + 3.6, zb + 0.41, Color("ffffff"))
			rect(b, x + 0.72, gy + 3.18, x + 1.28, gy + 3.46, zb + 0.415, Color("ffffff"))
			for k in 5:
				_vb(b, Vector3(x + 2.5, gy + 0.3 + k * 0.5, zm), Vector3(0.5, 0.06, 0.4), wd.darkened(0.15), Vector3(0, 0, -30))
		"sandbag_wall":
			var bag := Color("b8a47a")
			for row in 3:
				for k in 8 - row:
					_vs(b, Vector3(x + 0.2 + k * 0.7 + row * 0.35, gy + 0.2 + row * 0.33, zb + 0.2), Vector3(0.38, 0.2, 0.3), bag.darkened(rng.randf_range(0.0, 0.15)), Vector3(0, 0, rng.randf_range(-6, 6)), 8)
			for px in [x - 0.4, x + 6.0]:
				_vc(b, 0.04, 0.04, 1.6, Vector3(px, gy + 0.8, zb + 0.6), Vector3(0, 0, rng.randf_range(-8, 8)), Color("6a5a4a"), 5)
			for k in 3:
				_vc(b, 0.015, 0.015, 6.4, Vector3(x + 2.8, gy + 0.9 + k * 0.25, zb + 0.6), Vector3(0, 0, 90), Color("5a5a5a"), 4)
			_dress_piece(b, rng, "barrels", x + 7.0, gy, zm)
		"sandcastle":
			var sd := Color("e0c48a")
			_vb(b, Vector3(x + 1.0, gy + 0.3, zm), Vector3(2.0, 0.6, 1.0), sd)
			for k in 3:
				_vc(b, 0.25, 0.3, 0.7 + (k % 2) * 0.3, Vector3(x + 0.3 + k * 0.7, gy + 0.9 + (k % 2) * 0.15, zm), Vector3.ZERO, sd.lightened(0.05), 8)
				_vc(b, 0.0, 0.3, 0.35, Vector3(x + 0.3 + k * 0.7, gy + 1.4 + (k % 2) * 0.3, zm), Vector3.ZERO, sd.darkened(0.05), 8)
			_vc(b, 0.3, 0.22, 0.45, Vector3(x + 2.6, gy + 0.22, zm + 0.3), Vector3.ZERO, Color("3a8ad8"), 10)
			_vb(b, Vector3(x + 3.1, gy + 0.4, zm), Vector3(0.12, 0.8, 0.05), Color("ffcf3a"), Vector3(0, 0, -25))
			_vc(b, 0.03, 0.03, 1.6, Vector3(x + 1.0, gy + 2.2, zm), Vector3.ZERO, Color("6a5a4a"), 4)
			_vb(b, Vector3(x + 1.25, gy + 2.8, zm), Vector3(0.5, 0.3, 0.03), Color("ff5a8a"))
			_dress_piece(b, rng, "driftwood", x + 4.0, gy, zb)
		# ---------------------------------------------------------------- deco city
		"toppled_statue":
			var mb := Color("d8d0c0")
			_vb(b, Vector3(x, gy + 0.6, zb), Vector3(1.4, 1.2, 1.2), mb.darkened(0.12))
			rect(b, x - 0.7, gy + 1.0, x + 0.7, gy + 1.1, zb + 0.61, Color("b8863a"))
			_vc(b, 0.4, 0.5, 2.6, Vector3(x + 2.2, gy + 0.45, zb + 0.2), Vector3(0, 0, 84), mb, 10)
			_vs(b, Vector3(x + 4.2, gy + 0.42, zm), Vector3(0.45, 0.45, 0.45), mb, Vector3.ZERO, 10)
			_vc(b, 0.1, 0.12, 1.1, Vector3(x + 1.4, gy + 0.85, zb + 0.4), Vector3(0, 0, 40), mb, 6)
			for k in 3:
				stone(b, Vector3(x + 0.8 + k * 0.6, gy + 0.12, zm + 0.2), 0.18, mb.darkened(0.1), rng, 0.6)
		"planters":
			for k in 3:
				_dress_piece(b, rng, "planter", x + k * 2.2, gy, zb + 0.3)
			_dress_piece(b, rng, "bench", x + 1.0, gy, zm + 0.1)
		"diving_bell":
			var br := Color("c9a045")
			_vc(b, 0.9, 1.3, 1.6, Vector3(x + 1.3, gy + 0.8, zb), Vector3.ZERO, br, 14)
			_vs(b, Vector3(x + 1.3, gy + 1.6, zb), Vector3(0.9, 0.7, 0.9), br, Vector3.ZERO, 14)
			_vc(b, 1.34, 1.34, 0.12, Vector3(x + 1.3, gy + 0.1, zb), Vector3.ZERO, br.darkened(0.3), 14)
			_vc(b, 1.12, 1.12, 0.1, Vector3(x + 1.3, gy + 1.0, zb), Vector3.ZERO, br.darkened(0.25), 14)
			for k in 2:
				_vc(b, 0.26, 0.26, 0.1, Vector3(x + 0.85 + k * 0.9, gy + 0.9, zb + 1.08), Vector3(90, 0, 0), br.darkened(0.3), 10)
				_vc(b, 0.18, 0.18, 0.12, Vector3(x + 0.85 + k * 0.9, gy + 0.9, zb + 1.1), Vector3(90, 0, 0), Color("2a5a6a"), 10)
			_vc(b, 0.12, 0.12, 0.6, Vector3(x + 1.3, gy + 2.5, zb), Vector3.ZERO, br.darkened(0.2), 6)
			_vc(b, 0.03, 0.03, 4.0, Vector3(x + 3.2, gy + 0.08, zm), Vector3(0, 30, 90), Color("5a4a3a"), 4)
		# ---------------------------------------------------------------- trench
		"ship_ribs":
			var wd2 := Color("5a4a3a")
			_vb(b, Vector3(x + 3.0, gy + 0.2, zb), Vector3(7.0, 0.4, 0.5), wd2.darkened(0.1), Vector3(0, 0, -3))
			for k in 5:
				var rx := x + 0.4 + k * 1.4
				var hgt := 3.6 - absf(float(k) - 2.0) * 0.5 - rng.randf_range(0.0, 1.2)
				_vc(b, 0.1, 0.16, hgt, Vector3(rx, gy + hgt * 0.5, zb - 0.2), Vector3(0, 0, -10 + k * 5), wd2, 6)
			_dress_piece(b, rng, "barrels", x + 6.5, gy, zm)
		"anchor_chain":
			_dress_piece(b, rng, "anchor", x, gy, zb + 0.3)
			for k in 10:
				_vc(b, 0.09, 0.09, 0.16, Vector3(x + 0.5 + k * 0.32, gy + 0.08, zm + sin(k * 0.8) * 0.2), Vector3(90 * (k % 2), 0, 90), Color("4a4a55"), 8)
			_dress_piece(b, rng, "coral", x + 4.0, gy, zb)
		"coral_heads":
			var cols := [Color("d86a7a"), Color("e8a04a"), Color("8a6ac8")]
			for k in 4:
				var cc: Color = cols[k % 3]
				var s := rng.randf_range(0.6, 1.3)
				_vs(b, Vector3(x + k * 1.3, gy + 0.3 * s, zb + rng.randf_range(0.0, 0.6)), Vector3(0.8, 0.6, 0.6) * s, cc, Vector3.ZERO, 10)
				_vc(b, 0.06, 0.14, 1.4 * s, Vector3(x + k * 1.3 + 0.2, gy + 0.9 * s, zb), Vector3(0, 0, rng.randf_range(-25, 25)), cc.darkened(0.15), 6)
		# ---------------------------------------------------------------- launch
		"fuel_tanks":
			_dress_piece(b, rng, "fuel_tank", x, gy, zb)
			_dress_piece(b, rng, "fuel_tank", x + 0.6, gy + 1.5, zb - 0.1)
			_dress_piece(b, rng, "cones", x + 4.0, gy, zm + 0.2)
		"gantry_legs":
			var gn := Color("c8503a")
			for lx in [x, x + 3.0]:
				_vb(b, Vector3(lx, gy + 2.5, zb - 0.2), Vector3(0.3, 5.0, 0.3), gn)
				hazard(b, lx - 0.15, gy + 0.1, lx + 0.15, gy + 0.9, zb - 0.04, Color("ffcf3a"), INK, 0.12)
			for k in 4:
				_vb(b, Vector3(x + 1.5, gy + 0.9 + k * 1.2, zb - 0.2), Vector3(3.0, 0.14, 0.16), gn.darkened(0.1))
			_vb(b, Vector3(x + 1.5, gy + 2.4, zb - 0.2), Vector3(3.6, 0.12, 0.14), gn.darkened(0.15), Vector3(0, 0, 52))
			_dress_piece(b, rng, "crates", x + 4.0, gy, zm)
		"pallets":
			for k in 2:
				var px := x + k * 2.0
				_vb(b, Vector3(px + 0.8, gy + 0.08, zb + 0.3), Vector3(1.7, 0.16, 1.2), Color("a07a4a"))
				_vb(b, Vector3(px + 0.8, gy + 0.66, zb + 0.3), Vector3(1.5, 1.0, 1.0), [Color("6a8a5a"), Color("8a7a5a")][k])
				rect(b, px + 0.75, gy + 0.16, px + 0.85, gy + 1.16, zb + 0.81, Color("e0d0a0"))
			_dress_piece(b, rng, "barrels", x + 4.6, gy, zm)
		"forklift":
			var fy := Color("ffb02a")
			_vb(b, Vector3(x + 1.0, gy + 0.65, zb + 0.3), Vector3(2.0, 0.9, 1.1), fy)
			_vb(b, Vector3(x + 0.6, gy + 1.5, zb + 0.3), Vector3(0.9, 0.8, 1.0), Color("3a3a40"))
			for cx in [x + 0.2, x + 1.0]:
				_vc(b, 0.04, 0.04, 1.4, Vector3(cx, gy + 1.8, zb + 0.8), Vector3.ZERO, Color("2a2a2a"), 4)
			_vb(b, Vector3(x + 2.15, gy + 1.4, zb + 0.3), Vector3(0.14, 2.8, 0.9), Color("4a4a50"))
			_vb(b, Vector3(x + 2.6, gy + 0.3, zb + 0.3), Vector3(0.9, 0.06, 0.7), Color("5a5a60"))
			for wx in [x + 0.4, x + 1.6]:
				_vc(b, 0.3, 0.3, 0.22, Vector3(wx, gy + 0.3, zb + 0.9), Vector3(90, 0, 0), Color("2a2a2a"), 10)
			hazard(b, x + 0.05, gy + 0.3, x + 1.95, gy + 0.45, zb + 0.86, Color("ffcf3a"), INK, 0.18)
			_dress_piece(b, rng, "crates", x + 3.4, gy, zm)
		# ---------------------------------------------------------------- station
		"consoles":
			_dress_piece(b, rng, "console", x, gy, zb + 0.2)
			_dress_piece(b, rng, "console", x + 1.7, gy, zb + 0.2)
			_dress_piece(b, rng, "canisters", x + 4.0, gy, zm)
		"cargo":
			_dress_piece(b, rng, "cargo_net", x, gy, zb + 0.2)
			_dress_piece(b, rng, "cargo_net", x + 0.4, gy + 1.4, zb - 0.1)
			_dress_piece(b, rng, "canisters", x + 2.6, gy, zm)
		"valves":
			var pc := Color("8a939e")
			for k in 2:
				_vc(b, 0.2, 0.2, 6.0, Vector3(x + 3.0, gy + 0.6 + k * 0.7, zb), Vector3(0, 0, 90), pc.darkened(0.1 * k), 10)
			for vx in [x + 1.2, x + 4.4]:
				_vc(b, 0.08, 0.08, 0.5, Vector3(vx, gy + 1.65, zb + 0.15), Vector3.ZERO, pc, 6)
				_vc(b, 0.35, 0.35, 0.06, Vector3(vx, gy + 1.92, zb + 0.15), Vector3.ZERO, Color("d84a3a"), 12)
			_vc(b, 0.28, 0.28, 0.1, Vector3(x + 2.8, gy + 1.2, zb + 0.25), Vector3(90, 0, 0), Color("f0f0e8"), 12)
			rect(b, x + 2.78, gy + 1.2, x + 2.82, gy + 1.42, zb + 0.31, Color("d84a3a"))
			for sx in [x + 0.2, x + 5.8]:
				_vb(b, Vector3(sx, gy + 0.55, zb), Vector3(0.25, 1.1, 0.6), pc.darkened(0.3))
		# ---------------------------------------------------------------- moon
		"rover":
			_dress_piece(b, rng, "rover", x, gy, zb + 0.3)
			_dress_piece(b, rng, "rim_rocks", x + 3.0, gy, zm)
		"flag":
			_vc(b, 0.04, 0.04, 3.0, Vector3(x, gy + 1.5, zb + 0.2), Vector3.ZERO, Color("e0e0e0"), 5)
			_vb(b, Vector3(x + 0.65, gy + 2.6, zb + 0.2), Vector3(1.3, 0.8, 0.03), Color("ff5a5a"))
			rect(b, x + 0.05, gy + 2.45, x + 1.25, gy + 2.55, zb + 0.23, Color("ffffff"))
			for k in 6:
				_vs(b, Vector3(x + 0.6 + k * 0.5, gy + 0.01, zm + (k % 2) * 0.25), Vector3(0.12, 0.03, 0.08), Color("6a665c"), Vector3.ZERO, 6)
			_dress_piece(b, rng, "canisters", x + 3.4, gy, zb + 0.4)
		"crater_rim":
			_vc(b, 1.8, 2.3, 0.35, Vector3(x + 2.0, gy + 0.05, zb), Vector3.ZERO, Color("8a867c"), 14)
			_vc(b, 1.4, 1.5, 0.37, Vector3(x + 2.0, gy + 0.07, zb), Vector3.ZERO, Color("5a564e"), 14)
			_dress_piece(b, rng, "rim_rocks", x + 4.2, gy, zm)
		"dish":
			var dc := Color("d8dce0")
			for k in 3:
				var a := TAU * float(k) / 3.0
				_vc(b, 0.05, 0.05, 1.8, Vector3(x + cos(a) * 0.5, gy + 0.8, zb + sin(a) * 0.5), Vector3(rad_to_deg(sin(a)) * 0.3, 0, rad_to_deg(cos(a)) * -0.3), dc.darkened(0.3), 5)
			_vs(b, Vector3(x, gy + 2.2, zb), Vector3(1.4, 0.35, 1.4), dc, Vector3(0, 0, -35), 14)
			_vc(b, 0.03, 0.03, 1.0, Vector3(x + 0.35, gy + 2.7, zb + 0.1), Vector3(0, 0, -35), dc.darkened(0.2), 4)
			_dress_piece(b, rng, "rover", x + 2.0, gy, zm)
		# ---------------------------------------------------------------- core
		"slop_vat":
			var vt := Color("6a6e7a")
			_vc(b, 1.4, 1.4, 2.6, Vector3(x + 1.4, gy + 1.3, zb), Vector3.ZERO, vt, 14)
			_vc(b, 1.3, 1.3, 0.1, Vector3(x + 1.4, gy + 2.62, zb), Vector3.ZERO, Color("7dff4f"), 14)
			for yy in [0.5, 1.6]:
				_vc(b, 1.44, 1.44, 0.12, Vector3(x + 1.4, gy + yy, zb), Vector3.ZERO, vt.darkened(0.3), 14)
			for k in 4:
				_vb(b, Vector3(x + 2.9, gy + 0.3 + k * 0.6, zb + 0.6), Vector3(0.5, 0.06, 0.08), vt.darkened(0.2))
			_vc(b, 0.16, 0.16, 3.0, Vector3(x + 3.8, gy + 1.8, zb), Vector3(0, 0, 90), vt.darkened(0.1), 8)
			_vs(b, Vector3(x + 0.4, gy + 0.05, zm), Vector3(0.9, 0.08, 0.5), Color("7dff4f"), Vector3.ZERO, 10)
		# ---------------------------------------------------------------- desert
		"harvester_wreck":
			var hv := Color("a8742e")
			_vb(b, Vector3(x + 3.0, gy + 1.0, zb - 0.6), Vector3(6.0, 2.4, 2.2), hv, Vector3(0, 0, -7))
			_vb(b, Vector3(x + 1.4, gy + 2.5, zb - 0.6), Vector3(1.8, 1.0, 1.6), hv.darkened(0.12), Vector3(0, 0, -7))
			_vc(b, 0.3, 0.35, 2.4, Vector3(x + 4.4, gy + 2.8, zb - 0.8), Vector3(0, 0, -20), hv.darkened(0.25), 8)
			_vb(b, Vector3(x + 3.0, gy + 0.2, zb + 0.5), Vector3(6.4, 0.6, 0.3), Color("3a3430"), Vector3(0, 0, -7))
			for k in 6:
				rect(b, x + 0.3 + k * 1.0, gy + 0.0 - k * 0.1, x + 0.5 + k * 1.0, gy + 0.45 - k * 0.1, zb + 0.66, Color("6a5a4a"))
			hazard(b, x + 1.0, gy + 1.5, x + 3.0, gy + 1.8, zb + 0.52, Color("ffcf3a"), INK, 0.2)
			_vs(b, Vector3(x + 5.6, gy - 0.1, zb), Vector3(2.0, 0.9, 1.6), Color("eeb866").darkened(0.08), Vector3.ZERO, 12)
		"ship_hull":
			var sh := Color("9aa0a8")
			_vc(b, 1.3, 1.0, 6.0, Vector3(x + 3.0, gy + 0.6, zb - 0.6), Vector3(0, 0, 76), sh, 14)
			_vc(b, 1.0, 0.1, 1.6, Vector3(x + 6.2, gy + 1.4, zb - 0.6), Vector3(0, 0, -104), sh.lightened(0.05), 14)
			poly(b, PackedVector2Array([Vector2(x - 0.2, gy + 0.4), Vector2(x + 1.0, gy + 1.0), Vector2(x + 0.4, gy + 2.6)]), zb + 0.72, sh.darkened(0.2))
			for k in 3:
				_vc(b, 1.34, 1.34, 0.12, Vector3(x + 1.6 + k * 1.4, gy + 0.25 + k * 0.33, zb - 0.6), Vector3(0, 0, 76), Color("ff7a1a").darkened(0.15) if k == 1 else sh.darkened(0.3), 14)
			_vs(b, Vector3(x + 0.6, gy - 0.1, zb), Vector3(1.8, 0.8, 1.6), Color("eeb866").darkened(0.08), Vector3.ZERO, 12)
		"ribcage":
			var bn := Color("efe6cc")
			_vc(b, 0.18, 0.2, 7.0, Vector3(x + 3.4, gy + 0.3, zb - 0.3), Vector3(0, 0, 88), bn.darkened(0.05), 8)
			for k in 6:
				var rx := x + 0.6 + k * 1.1
				var hh := 3.2 - absf(float(k) - 2.5) * 0.5
				_vc(b, 0.06, 0.13, hh, Vector3(rx + 0.25, gy + hh * 0.5, zb - 0.3), Vector3(0, 0, -14), bn, 6)
			_vs(b, Vector3(x + 7.6, gy + 0.6, zm), Vector3(0.9, 0.7, 0.7), bn, Vector3(0, 0, 10), 10)
			_vs(b, Vector3(x + 7.85, gy + 0.7, zm + 0.55), Vector3(0.2, 0.18, 0.1), Color("3a2a2a"), Vector3.ZERO, 6)
		"tents":
			var tc := [Color("c86a4a"), Color("d8b47a")]
			for k in 2:
				var tx := x + k * 3.2
				var c: Color = tc[k]
				poly(b, PackedVector2Array([Vector2(tx, gy), Vector2(tx + 2.6, gy), Vector2(tx + 1.3, gy + 2.2)]), zb + 0.3 + k * 0.2, c)
				poly(b, PackedVector2Array([Vector2(tx + 0.9, gy), Vector2(tx + 1.7, gy), Vector2(tx + 1.3, gy + 1.2)]), zb + 0.32 + k * 0.2, INK.lerp(c, 0.3))
				_vc(b, 0.04, 0.04, 2.6, Vector3(tx + 1.3, gy + 1.3, zb + 0.28 + k * 0.2), Vector3.ZERO, Color("6a5a4a"), 4)
				# a tattered flap
				b.tri3(Vector3(tx + 2.6, gy, zb + 0.31 + k * 0.2), Vector3(tx + 3.1, gy + 0.2, zb + 0.31 + k * 0.2), Vector3(tx + 2.0, gy + 1.0, zb + 0.31 + k * 0.2), c.darkened(0.15), c.darkened(0.15), c.darkened(0.1), Vector3.BACK)
			_dress_piece(b, rng, "crates", x + 6.4, gy, zm)
		"spice_cache":
			_dress_piece(b, rng, "crates", x, gy, zb + 0.3)
			_dress_piece(b, rng, "barrels", x + 2.4, gy, zm)
			_dress_piece(b, rng, "spice", x + 5.0, gy, zm)
		"broken_thumper":
			var mt := Color("7a8088")
			_vc(b, 0.12, 0.12, 2.0, Vector3(x + 0.6, gy + 0.8, zm), Vector3(0, 0, -35), mt, 8)
			_vc(b, 0.26, 0.26, 0.5, Vector3(x + 1.2, gy + 1.6, zm), Vector3(0, 0, -35), Color("d23a2a"), 10)
			_vc(b, 0.26, 0.26, 0.5, Vector3(x + 2.3, gy + 0.2, zm + 0.3), Vector3(0, 30, 90), Color("d23a2a").darkened(0.1), 10)
			for k in 3:
				_vc(b, 0.04, 0.05, 1.2, Vector3(x + 0.2 + k * 0.4, gy + 0.3, zm - 0.3), Vector3(0, k * 50, 60 + k * 20), mt.darkened(0.2), 5)
			_dress_piece(b, rng, "rim_rocks", x + 3.4, gy, zb)


static func _dress_kinds(biome: String) -> Array:
	match biome:
		"beach", "hills":
			return ["sandbags", "driftwood", "buoy", "hull_chunk", "barrels", "crates"]
		"city", "deco":
			return ["statue", "planter", "bench", "crates", "planter"]
		"trench":
			return ["wreck", "coral", "anchor", "barrels", "coral"]
		"launch":
			return ["fuel_tank", "cones", "gantry", "crates", "barrels", "generator"]
		"station":
			return ["console", "cargo_net", "canisters", "generator", "crates"]
		"moon":
			return ["rover", "rim_rocks", "antenna", "canisters", "rim_rocks"]
		"core":
			return ["pods", "pods", "barrels", "wreck"]
		"desert":
			return ["rim_rocks", "spice", "hull_chunk", "sandbags", "barrels", "antenna"]
	return ["sandbags", "barrels", "crates", "generator", "antenna", "pipes"]


## one dressing piece standing at (x, gy) at depth z; returns its width
static func _dress_piece(b: MB, rng: RandomNumberGenerator, kd: String, x: float, gy: float, z: float) -> float:
	match kd:
		"sandbags":
			var bag := Color("b8a47a")
			for row in 3:
				var n := 4 - row
				for k in n:
					var bx := x + (float(k) - float(n - 1) * 0.5) * 0.72
					b.prim(Toon.sphere_mesh(1.0, -1.0, 8, 4), GM.xf(Vector3(bx, gy + 0.2 + row * 0.33, z), Vector3(0, 0, rng.randf_range(-6, 6)), Vector3(0.38, 0.2, 0.3)), bag.darkened(rng.randf_range(0.0, 0.15)))
			return 3.0
		"barrels":
			var cols := [Color("b84a3a"), Color("4a7ab8"), Color("6a8a4a")]
			var c: Color = cols[rng.randi() % 3]
			for k in rng.randi_range(2, 3):
				var bx2 := x + k * 0.95
				b.prim(Toon.cyl_mesh(0.42, 0.42, 1.1, 10), GM.xf(Vector3(bx2, gy + 0.55, z + rng.randf_range(-0.2, 0.2))), c.darkened(0.08 * k))
				for yy in [0.25, 0.85]:
					b.prim(Toon.cyl_mesh(0.44, 0.44, 0.08, 10), GM.xf(Vector3(bx2, gy + yy, z)), c.darkened(0.35))
			if rng.randf() < 0.5:
				b.prim(Toon.cyl_mesh(0.42, 0.42, 1.1, 10), GM.xf(Vector3(x + 0.5, gy + 1.5, z - 0.1), Vector3(0, 0, 90)), c.darkened(0.15))
			return 3.0
		"crates":
			var wd := Color("a87a4a")
			for k in 3:
				var s := 1.0 if k < 2 else 0.8
				var p := Vector3(x + float(k % 2) * 1.05 + (0.5 if k == 2 else 0.0), gy + s * 0.5 + (1.0 if k == 2 else 0.0), z)
				bevel_box(b, p, Vector3(s, s, s), wd.lightened(0.05), wd.darkened(0.1), 0.05, 0.25)
				rect(b, p.x - s * 0.42, p.y - 0.04, p.x + s * 0.42, p.y + 0.04, p.z + s * 0.5 + DZ, wd.darkened(0.4))
			return 2.2
		"generator":
			var gc := Color("6a7a5a")
			bevel_box(b, Vector3(x + 0.9, gy + 0.6, z), Vector3(1.8, 1.2, 1.0), gc.lightened(0.08), gc, 0.06, 0.3)
			vent(b, x + 0.25, gy + 0.35, x + 1.1, gy + 0.85, z + 0.5 + DZ, gc.darkened(0.1), gc.darkened(0.6))
			hazard(b, x + 1.25, gy + 0.85, x + 1.65, gy + 1.05, z + 0.5 + DZ, Color("ffcf3a"), INK, 0.12)
			b.prim(Toon.cyl_mesh(0.08, 0.1, 0.9, 8), GM.xf(Vector3(x + 1.5, gy + 1.6, z - 0.2)), gc.darkened(0.3))
			for wx in [x + 0.3, x + 1.5]:
				b.prim(Toon.cyl_mesh(0.22, 0.22, 0.14, 10), GM.xf(Vector3(wx, gy + 0.2, z + 0.55), Vector3(90, 0, 0)), INK.lerp(gc, 0.3))
			return 2.0
		"antenna":
			var ac := Color("8a8f98")
			b.prim(Toon.cyl_mesh(0.06, 0.09, 4.0, 6), GM.xf(Vector3(x, gy + 2.0, z - 0.2)), ac)
			bevel_box(b, Vector3(x, gy + 0.2, z - 0.2), Vector3(0.6, 0.4, 0.6), ac.darkened(0.2), ac.darkened(0.3), 0.04, 0.2)
			b.prim(Toon.sphere_mesh(0.5, -1.0, 8, 4), GM.xf(Vector3(x + 0.3, gy + 3.2, z - 0.1), Vector3(0, 0, -50), Vector3(1, 0.3, 1)), ac.lightened(0.1))
			for yy in [1.4, 2.6]:
				b.prim(Toon.cyl_mesh(0.03, 0.03, 0.8, 4), GM.xf(Vector3(x, gy + yy, z - 0.2), Vector3(0, 0, 90)), ac.darkened(0.1))
			return 1.0
		"pipes":
			var pc := Color("7a8a8a")
			for k in 2:
				b.prim(Toon.cyl_mesh(0.18, 0.18, 4.0, 8), GM.xf(Vector3(x + 2.0, gy + 0.35 + k * 0.42, z - k * 0.1), Vector3(0, 0, 90)), pc.darkened(0.1 * k))
			for fx in [x + 0.4, x + 3.6]:
				bevel_box(b, Vector3(fx, gy + 0.4, z), Vector3(0.2, 0.8, 0.5), pc.darkened(0.3), pc.darkened(0.35), 0.03, 0.2)
			return 4.0
		"driftwood":
			var dw := Color("9a7a5a")
			b.prim(Toon.cyl_mesh(0.18, 0.24, 3.0, 7), GM.xf(Vector3(x + 1.5, gy + 0.2, z), Vector3(0, 10, 87)), dw)
			b.prim(Toon.cyl_mesh(0.06, 0.1, 0.9, 5), GM.xf(Vector3(x + 2.2, gy + 0.55, z), Vector3(0, 0, -30)), dw.darkened(0.1))
			return 3.0
		"buoy":
			b.prim(Toon.sphere_mesh(0.55, -1.0, 10, 5), GM.xf(Vector3(x, gy + 0.45, z)), Color("d84a3a"))
			b.prim(Toon.cyl_mesh(0.56, 0.56, 0.16, 10), GM.xf(Vector3(x, gy + 0.5, z)), Color("f0ece0"))
			b.prim(Toon.cyl_mesh(0.04, 0.04, 0.8, 5), GM.xf(Vector3(x, gy + 1.2, z)), Color("5a5a5a"))
			return 1.2
		"hull_chunk":
			var hc := Color("7a8a96")
			b.prim(Toon.cyl_mesh(1.0, 1.0, 3.2, 12), GM.xf(Vector3(x + 1.6, gy + 0.3, z - 0.2), Vector3(0, 0, 80)), hc)
			for k in 3:
				b.prim(Toon.cyl_mesh(1.04, 1.04, 0.1, 12), GM.xf(Vector3(x + 0.6 + k * 1.0, gy + 0.3 + k * 0.17, z - 0.2), Vector3(0, 0, 80)), hc.darkened(0.3))
			b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 4), GM.xf(Vector3(x + 0.4, gy - 0.1, z), Vector3.ZERO, Vector3(1.2, 0.5, 1.0)), Color("c8a878").darkened(0.1))
			return 3.2
		"statue":
			var mb := Color("d8d0c0")
			bevel_box(b, Vector3(x, gy + 0.6, z), Vector3(1.2, 1.2, 1.0), mb.darkened(0.1), mb.darkened(0.2), 0.06, 0.25)
			rect(b, x - 0.6, gy + 1.0, x + 0.6, gy + 1.1, z + 0.5 + DZ, Color("b8863a"))
			b.prim(Toon.cyl_mesh(0.25, 0.4, 1.4, 8), GM.xf(Vector3(x, gy + 1.9, z)), mb)
			b.prim(Toon.sphere_mesh(0.32, -1.0, 8, 4), GM.xf(Vector3(x, gy + 2.85, z)), mb)
			b.prim(Toon.cyl_mesh(0.08, 0.1, 0.8, 6), GM.xf(Vector3(x + 0.4, gy + 2.6, z), Vector3(0, 0, -40)), mb)
			return 1.4
		"planter":
			var pl := Color("2f7a6e")
			bevel_box(b, Vector3(x + 0.6, gy + 0.4, z), Vector3(1.3, 0.8, 0.9), pl.lightened(0.08), pl, 0.05, 0.2)
			rect(b, x - 0.05, gy + 0.6, x + 1.25, gy + 0.68, z + 0.45 + DZ, Color("c9a45a"))
			for k in 3:
				b.prim(Toon.sphere_mesh(0.45, -1.0, 8, 4), GM.xf(Vector3(x + 0.25 + k * 0.35, gy + 1.0 + (k % 2) * 0.2, z)), Color("4a9a4a").darkened(0.08 * k))
			return 1.4
		"bench":
			var bn := Color("8a5a3a")
			bevel_box(b, Vector3(x + 1.0, gy + 0.5, z), Vector3(2.0, 0.12, 0.6), bn.lightened(0.1), bn, 0.02, 0.0)
			bevel_box(b, Vector3(x + 1.0, gy + 0.95, z - 0.28), Vector3(2.0, 0.5, 0.08), bn, bn.darkened(0.1), 0.02, 0.0)
			for lx in [x + 0.2, x + 1.8]:
				bevel_box(b, Vector3(lx, gy + 0.25, z), Vector3(0.1, 0.5, 0.5), Color("3a3a3a"), Color("2a2a2a"), 0.02, 0.0)
			return 2.0
		"wreck":
			var wr := Color("5a6a6a")
			bevel_box(b, Vector3(x + 1.2, gy + 0.6, z), Vector3(2.4, 1.2, 1.2), wr, wr.darkened(0.1), 0.08, 0.35)
			for k in 3:
				chip(b, rng, x + 0.4 + k * 0.7, gy + 0.7, 0.16, z + 0.6 + DZ, Color("8a4a2a"), wr.lightened(0.15))
			b.prim(Toon.cyl_mesh(0.35, 0.35, 0.25, 10), GM.xf(Vector3(x + 0.5, gy + 0.3, z + 0.65), Vector3(90, 0, 0)), INK.lerp(wr, 0.3))
			return 2.6
		"coral":
			var cc := Color("d86a7a")
			for k in 4:
				b.prim(Toon.cyl_mesh(0.06, 0.14, rng.randf_range(0.6, 1.3), 6), GM.xf(Vector3(x + rng.randf_range(-0.4, 0.4), gy + 0.5, z), Vector3(0, 0, rng.randf_range(-30, 30))), cc.darkened(rng.randf_range(0.0, 0.2)))
			b.prim(Toon.sphere_mesh(0.4, -1.0, 8, 4), GM.xf(Vector3(x, gy + 0.15, z), Vector3.ZERO, Vector3(1.4, 0.6, 1.0)), Color("8a6aa0"))
			return 1.2
		"anchor":
			var an := Color("4a4a55")
			b.prim(Toon.cyl_mesh(0.08, 0.08, 2.2, 6), GM.xf(Vector3(x, gy + 1.0, z), Vector3(0, 0, 15)), an)
			b.prim(Toon.cyl_mesh(0.07, 0.07, 1.6, 6), GM.xf(Vector3(x - 0.28, gy + 2.0, z), Vector3(0, 0, 105)), an)
			b.prim(Toon.cyl_mesh(0.08, 0.08, 1.6, 6), GM.xf(Vector3(x + 0.2, gy + 0.15, z), Vector3(0, 0, 90)), an)
			return 1.6
		"fuel_tank":
			var ft := Color("e0e4ea")
			b.prim(Toon.cyl_mesh(0.75, 0.75, 3.2, 12), GM.xf(Vector3(x + 1.6, gy + 1.0, z - 0.2), Vector3(0, 0, 90)), ft)
			b.prim(Toon.cyl_mesh(0.77, 0.77, 0.3, 12), GM.xf(Vector3(x + 2.4, gy + 1.0, z - 0.2), Vector3(0, 0, 90)), Color("ff8a2a"))
			for sx in [x + 0.6, x + 2.6]:
				bevel_box(b, Vector3(sx, gy + 0.2, z - 0.2), Vector3(0.3, 0.4, 1.2), ft.darkened(0.4), ft.darkened(0.45), 0.03, 0.2)
			return 3.2
		"cones":
			for k in 3:
				b.prim(Toon.cyl_mesh(0.05, 0.28, 0.7, 8), GM.xf(Vector3(x + k * 0.7, gy + 0.35, z + rng.randf_range(-0.2, 0.2))), Color("ff7a2a"))
				b.prim(Toon.cyl_mesh(0.17, 0.2, 0.1, 8), GM.xf(Vector3(x + k * 0.7, gy + 0.38, z)), Color("f0f0f0"))
			return 2.0
		"gantry":
			var gn := Color("c8503a")
			for lx in [x, x + 1.6]:
				bevel_box(b, Vector3(lx, gy + 1.6, z - 0.3), Vector3(0.16, 3.2, 0.16), gn, gn.darkened(0.1), 0.02, 0.0)
			for k in 3:
				bevel_box(b, Vector3(x + 0.8, gy + 0.7 + k * 1.1, z - 0.3), Vector3(1.6, 0.1, 0.12), gn.darkened(0.1), gn.darkened(0.15), 0.02, 0.0)
			bevel_box(b, Vector3.ZERO, Vector3(1.9, 0.08, 0.1), gn.darkened(0.15), gn.darkened(0.2), 0.02, 0.0, Transform3D(Basis(Vector3.BACK, 0.8), Vector3(x + 0.8, gy + 1.75, z - 0.3)))
			return 1.8
		"console":
			var cn := Color("5a6478")
			bevel_box(b, Vector3(x + 0.8, gy + 0.55, z), Vector3(1.6, 1.1, 0.8), cn.lightened(0.08), cn, 0.05, 0.2)
			rect(b, x + 0.15, gy + 0.65, x + 1.45, gy + 1.0, z + 0.4 + DZ, Color("2a3448"))
			for k in 4:
				rect(b, x + 0.25 + k * 0.32, gy + 0.3, x + 0.4 + k * 0.32, gy + 0.42, z + 0.4 + DZ, [Color("ff5a5a"), Color("ffcf3a"), Color("5ed46a"), Color("4fa3ff")][k])
			return 1.6
		"cargo_net":
			var cg := Color("8a7a5a")
			bevel_box(b, Vector3(x + 1.0, gy + 0.7, z), Vector3(2.0, 1.4, 1.0), cg, cg.darkened(0.1), 0.06, 0.3)
			for k in 5:
				rect(b, x + 0.05 + k * 0.45, gy + 0.05, x + 0.1 + k * 0.45, gy + 1.38, z + 0.5 + DZ, Color("3a3a2a"))
			for k in 3:
				rect(b, x + 0.05, gy + 0.3 + k * 0.42, x + 1.95, gy + 0.35 + k * 0.42, z + 0.5 + DZ * 2.0, Color("3a3a2a"))
			return 2.0
		"canisters":
			for k in 3:
				var cc2: Color = [Color("d8dce6"), Color("ffcf3a"), Color("8ad0e8")][k]
				b.prim(Toon.cyl_mesh(0.22, 0.22, 1.0, 8), GM.xf(Vector3(x + k * 0.5, gy + 0.5, z + rng.randf_range(-0.2, 0.2))), cc2)
				b.prim(Toon.cyl_mesh(0.1, 0.14, 0.14, 8), GM.xf(Vector3(x + k * 0.5, gy + 1.07, z)), Color("5a5a66"))
			return 1.5
		"rover":
			var rv := Color("d8d4c8")
			bevel_box(b, Vector3(x + 1.0, gy + 0.75, z), Vector3(2.0, 0.6, 1.1), rv, rv.darkened(0.15), 0.06, 0.2)
			for wx in [x + 0.35, x + 1.65]:
				b.prim(Toon.cyl_mesh(0.32, 0.32, 0.2, 10), GM.xf(Vector3(wx, gy + 0.32, z + 0.6), Vector3(90, 0, 0)), Color("3a3a40"))
			b.prim(Toon.cyl_mesh(0.03, 0.03, 1.0, 4), GM.xf(Vector3(x + 1.7, gy + 1.5, z)), rv.darkened(0.3))
			b.prim(Toon.sphere_mesh(0.3, -1.0, 8, 4), GM.xf(Vector3(x + 1.7, gy + 2.0, z), Vector3(0, 0, 30), Vector3(1, 0.3, 1)), rv)
			return 2.2
		"rim_rocks":
			var rc := Color("8a7a6a")
			for k in rng.randi_range(2, 4):
				stone(b, Vector3(x + k * 0.6, gy + 0.2, z + rng.randf_range(-0.3, 0.3)), rng.randf_range(0.25, 0.55), rc.darkened(rng.randf_range(0.0, 0.2)), rng, 0.9)
			return 2.0
		"spice":
			b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 4), GM.xf(Vector3(x + 0.8, gy, z), Vector3.ZERO, Vector3(1.0, 0.55, 0.7)), Color("ff9a3a").darkened(0.1))
			return 1.8
		"pods":
			for k in 3:
				b.prim(Toon.sphere_mesh(0.4, -1.0, 8, 4), GM.xf(Vector3(x + k * 0.6, gy + 0.3 + (k % 2) * 0.2, z), Vector3.ZERO, Vector3(1, 1.3, 1)), Color("7a3a6a").lightened(0.1 * k))
			return 1.8
	return 1.0


## a framed, recessed inset panel (deco piers, big plain walls)
static func inset_panel(b: MB, x0: float, y0: float, x1: float, y1: float, z: float, wall: Color, trim: Color) -> void:
	if x1 - x0 < 0.6 or y1 - y0 < 0.6:
		return
	rect(b, x0, y0, x1, y1, z + DZ, wall.darkened(0.1), wall.darkened(0.18))
	rect(b, x0, y1 - 0.12, x1, y1, z + DZ * 2.0, wall.darkened(0.4))
	rect(b, x0, y0, x1, y0 + 0.07, z + DZ * 2.0, trim.lightened(0.05))
	rect(b, x0, y0, x0 + 0.07, y1, z + DZ * 2.0, trim.darkened(0.2))
	rect(b, x1 - 0.07, y0, x1, y1, z + DZ * 2.0, trim.darkened(0.1))


## a fortress tower's detail: stone course rings, a corbel band under the roof, two slit
## windows on the front and darker grime at the foot (centre tx, base y, axis z, radius r)
static func fort_tower(tx: float, y: float, z: float, h: float, r: float, c: Color) -> MB:
	var b := MB.new()
	var yy := y + 1.6
	while yy < y + h - 1.0:
		b.prim(Toon.cyl_mesh(r + 0.05, r + 0.05, 0.12, 16), GM.xf(Vector3(tx, yy, z)), c.darkened(0.18))
		yy += 1.6
	b.prim(Toon.cyl_mesh(r + 0.35, r + 0.1, 0.6, 16), GM.xf(Vector3(tx, y + h - 0.5, z)), c.darkened(0.08))
	for k in 6:
		var a := -0.9 + 0.36 * float(k)
		bevel_box(b, Vector3(tx + sin(a) * (r + 0.3), y + h - 1.0, z + cos(a) * (r + 0.3)), Vector3(0.3, 0.5, 0.3), c.darkened(0.12), c.darkened(0.2), 0.04, 0.0)
	for sy in [y + h * 0.35, y + h * 0.62]:
		bevel_box(b, Vector3(tx, sy, z + r + 0.02), Vector3(0.3, 1.2, 0.12), INK.lerp(c, 0.25), INK.lerp(c, 0.2), 0.02, 0.0)
		rect(b, tx - 0.25, sy - 0.68, tx + 0.25, sy - 0.6, z + r + 0.09, c.lightened(0.12))
	b.prim(Toon.cyl_mesh(r + 0.08, r + 0.12, 1.2, 16), GM.xf(Vector3(tx, y + 0.6, z)), c.darkened(0.22))
	return b


## monorail post + beam detail (bs_biome_moon.monorail): footing, collar bands, cap braces,
## rivets along the beam's side and a darker underside
static func monorail_detail(x0: float, x1: float, y: float, z: float, ground: float, post: Color, beam: Color) -> MB:
	var b := MB.new()
	rect(b, x0, y - 0.55, x1, y - 0.5, z + 0.451, beam.darkened(0.35))
	var bx := ceilf(x0 / 1.5) * 1.5
	while bx < x1:
		bolt(b, bx, y - 0.3, z + 0.46, 0.05, beam.lightened(0.2))
		bx += 1.5
	var x := x0 + 4.0
	while x < x1 - 2.0:
		bevel_box(b, Vector3(x, ground + 0.25, z), Vector3(1.6, 0.5, 1.4), post.darkened(0.25), post.darkened(0.3), 0.06, 0.3)
		for yy in [ground + 1.4, (y + ground) * 0.5]:
			b.prim(Toon.cyl_mesh(0.6, 0.6, 0.18, 12), GM.xf(Vector3(x, yy, z)), post.darkened(0.18))
		for s in [-1.0, 1.0]:
			b.tri3(Vector3(x + s * 0.4, y - 1.1, z + 0.45), Vector3(x + s * 0.9, y - 1.1, z + 0.45), Vector3(x + s * 0.4, y - 2.0, z + 0.45), post.darkened(0.1), post.darkened(0.1), post.darkened(0.2), Vector3.BACK)
		hazard(b, x - 0.5, ground + 0.5, x + 0.5, ground + 0.8, z + 0.71, Color("ffcf3a"), INK, 0.15)
		x += 14.0
	return b


## a moulded jello on a plate (M7 cafeteria decor): fluted tiers, a glossy streak, a sauce
## dollop and a cherry. Centre x, base y, depth z; w wide, h tall.
static func jello(x: float, y: float, z: float, w: float, h: float, col: Color, sauce: Color) -> MB:
	var b := MB.new()
	b.prim(Toon.cyl_mesh(w * 0.72, w * 0.62, 0.14, 16), GM.xf(Vector3(x, y + 0.07, z)), Color("e8eef6"))
	var tiers := 3
	var yy := y + 0.14
	for k in tiers:
		var th := h / float(tiers)
		var r0 := w * (0.5 - 0.08 * float(k))
		var r1 := r0 * 0.86
		b.prim(Toon.cyl_mesh(r1, r0, th, 12), GM.xf(Vector3(x, yy + th * 0.5, z)), col.lightened(0.05 * k))
		b.prim(Toon.cyl_mesh(r0 + 0.03, r0 + 0.03, 0.1, 12), GM.xf(Vector3(x, yy + 0.05, z)), col.darkened(0.18))
		yy += th
	rect(b, x - w * 0.28, y + h * 0.25, x - w * 0.18, y + h * 0.85, z + w * 0.48, col.lightened(0.45))
	b.prim(Toon.sphere_mesh(1.0, -1.0, 10, 5), GM.xf(Vector3(x, yy, z), Vector3.ZERO, Vector3(w * 0.3, w * 0.12, w * 0.3)), sauce)
	b.prim(Toon.sphere_mesh(0.18, -1.0, 8, 4), GM.xf(Vector3(x, yy + w * 0.12 + 0.12, z)), Color("d8203a"))
	return b
