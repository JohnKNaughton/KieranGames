extends RefCounted
## Cel-shaded materials with ink outlines, plus quick builders for meshes,
## solid (collidable) shapes, terrain, props and people.

static var _mats := {}
static var _outline: StandardMaterial3D
static var _terrain_shader: Shader
static var _scatter_mat: ShaderMaterial
static var _tuft_mesh: ArrayMesh
static var _flower_mesh: ArrayMesh
static var _pebble_mesh: SphereMesh
static var _palms := {}
const GfxMesh = preload("res://scripts/gfx_mesh.gd")

const INK := Color(0.10, 0.07, 0.13)


static func outline_mat() -> StandardMaterial3D:
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.albedo_color = INK
		_outline.grow = true
		_outline.grow_amount = 0.035
	return _outline


static func mat(c: Color, outline: bool = true, glow: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [c.to_html(), outline, glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.8
	m.metallic_specular = 0.25
	m.rim_enabled = true
	m.rim = 0.3
	m.rim_tint = 0.55
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	if outline:
		m.next_pass = outline_mat()
	_mats[key] = m
	return m


static func flat(c: Color) -> StandardMaterial3D:
	var key := "flat|" + c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


# ------------------------------------------------------------------ terrain look

## 0 = grass, 1 = sand, 2 = rock/cliff, -1 = not terrain-ish
static func terrain_kind(c: Color) -> int:
	if c.s > 0.3 and c.h > 0.18 and c.h < 0.45:
		return 0
	if c.h > 0.07 and c.h < 0.18 and c.s > 0.2 and c.s < 0.62 and c.v > 0.78:
		return 1
	if c.s < 0.4 and c.v < 0.86:
		return 2
	return -1


static func terrain_mat(c: Color, kind: int) -> ShaderMaterial:
	var key := "terrain|%s|%d" % [c.to_html(), kind]
	if _mats.has(key):
		return _mats[key]
	if _terrain_shader == null:
		_terrain_shader = load("res://scripts/terrain.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _terrain_shader
	m.set_shader_parameter("base_color", c)
	m.set_shader_parameter("kind", kind)
	m.next_pass = outline_mat()
	_mats[key] = m
	return m


static func _blade(st: SurfaceTool, ang: float, tilt: float, h: float, w: float, off: Vector3) -> void:
	var dir := Vector3(cos(ang), 0, sin(ang))
	var side := Vector3(-dir.z, 0, dir.x) * w
	var tip := off + dir * tilt + Vector3(0, h, 0)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(off - side)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(off + side)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(tip)


static func tuft_mesh() -> ArrayMesh:
	if _tuft_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_color(Color.WHITE)
		for i in 5:
			var a := i * TAU / 5.0 + 0.3
			_blade(st, a, 0.16, 0.42 + (i % 2) * 0.16, 0.09, Vector3(cos(a), 0, sin(a)) * 0.05)
		st.generate_normals()
		_tuft_mesh = st.commit()
	return _tuft_mesh


static func _tri(st: SurfaceTool, col: Color, uv: Vector2, a: Vector3, b: Vector3, c: Vector3) -> void:
	for v in [a, b, c]:
		st.set_color(col)
		st.set_uv(uv)
		st.add_vertex(v)


static func flower_mesh() -> ArrayMesh:
	if _flower_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c := Vector3(0, 0.42, 0)
		_tri(st, Color("3f8f3a"), Vector2(0.0, 0.4), Vector3(-0.025, 0, 0), Vector3(0.025, 0, 0), c)
		for i in 5:
			var a := i * TAU / 5.0
			_tri(st, Color.WHITE, Vector2(1.0, 1.0), c, c + Vector3(cos(a - 0.5) * 0.16, 0.03, sin(a - 0.5) * 0.16), c + Vector3(cos(a + 0.5) * 0.16, 0.03, sin(a + 0.5) * 0.16))
		var e := c + Vector3(0, 0.035, 0)
		for i in 4:
			var a := i * TAU / 4.0
			_tri(st, Color("ffd23f"), Vector2(0.0, 1.0), e, e + Vector3(cos(a), 0, sin(a)) * 0.05, e + Vector3(cos(a + 1.57), 0, sin(a + 1.57)) * 0.05)
		st.generate_normals()
		_flower_mesh = st.commit()
	return _flower_mesh


static func scatter_mat() -> ShaderMaterial:
	if _scatter_mat == null:
		_scatter_mat = ShaderMaterial.new()
		_scatter_mat.shader = load("res://scripts/scatter.gdshader")
	return _scatter_mat


## Scatters tufts, flowers and pebbles over a disc (local to `parent`).
## Purely visual; MultiMesh keeps it to a few draw calls per island.
static func scatter_disc(parent: Node3D, r: float, y: float, grass: Color) -> void:
	var area := PI * r * r
	var counts := [clampi(int(area * 0.02), 6, 480), clampi(int(area * 0.006), 2, 140)]   # readability pass: calmer ground (was 0.03 / 0.007)
	var meshes := [tuft_mesh(), flower_mesh()]
	var pebbles := clampi(int(area * 0.003), 1, 60)
	var flower_cols := [Color("fff6e8"), Color("ffd23f"), Color("ff8fb1"), Color("b9a3ff"), Color("ff7a4d")]
	for si in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = meshes[si]
		mm.instance_count = counts[si]
		var centre := Vector2.ZERO
		for i in mm.instance_count:
			var rr := sqrt(randf()) * r * 0.93
			var a := randf() * TAU
			var pos := Vector2(cos(a), sin(a)) * rr
			if si == 1:
				# flowers cluster in little meadows
				if i % 7 == 0:
					centre = Vector2(cos(a), sin(a)) * sqrt(randf()) * r * 0.85
				pos = centre + Vector2(randf_range(-2.5, 2.5), randf_range(-2.5, 2.5))
				if pos.length() > r * 0.93:
					pos = pos.normalized() * r * 0.9
			var sc := randf_range(0.8, 1.35)
			var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, sc * randf_range(0.85, 1.2), sc))
			mm.set_instance_transform(i, Transform3D(b, Vector3(pos.x, y - 0.02, pos.y)))
			var tint: Color
			if si == 0:
				tint = grass.lerp(Color("9ccf4a"), randf_range(0.0, 0.35)).darkened(randf_range(0.0, 0.12))
			else:
				tint = flower_cols[(i / 7) % flower_cols.size()]
			mm.set_instance_custom_data(i, tint)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = scatter_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 150.0
		mi.visibility_range_end_margin = 20.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mi)
	if _pebble_mesh == null:
		_pebble_mesh = sphere_mesh(0.22, 0.2, 6, 3)
	var pm := MultiMesh.new()
	pm.transform_format = MultiMesh.TRANSFORM_3D
	pm.mesh = _pebble_mesh
	pm.instance_count = pebbles
	for i in pebbles:
		var rr := sqrt(randf()) * r * 0.9
		var a := randf() * TAU
		var sc := randf_range(0.6, 1.6)
		pm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, sc * 0.7, sc * 1.2)), Vector3(cos(a) * rr, y, sin(a) * rr)))
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pm
	pmi.material_override = mat(Color("b4aea3"), false)
	pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pmi.visibility_range_end = 110.0
	parent.add_child(pmi)


# ------------------------------------------------------------------ meshes

static func box_mesh(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


static func cyl_mesh(top: float, bot: float, h: float, seg: int = 18) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func sphere_mesh(r: float, h: float = -1.0, seg: int = 16, rings: int = 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = h if h > 0.0 else r * 2.0
	s.radial_segments = seg
	s.rings = rings
	return s


static func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 12 if r >= 0.3 else 8
	c.rings = 4 if r >= 0.3 else 2
	return c


static func torus_mesh(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 20
	t.ring_segments = 8
	return t


static func prism_mesh(s: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = s
	return p


static func add_mesh(parent: Node, mesh: Mesh, c: Color, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, outline: bool = true) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat(c, outline)
	m.position = pos
	m.rotation_degrees = rot
	parent.add_child(m)
	return m


static func box(parent: Node, s: Vector3, c: Color, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, outline: bool = true) -> MeshInstance3D:
	var m := add_mesh(parent, box_mesh(s), c, pos, rot, outline)
	if outline and s.x >= 8.0 and s.z >= 8.0 and s.y < 1.0 and terrain_kind(c) == 0:
		m.material_override = terrain_mat(c, 0)   # big grass caps (mesa tops)
	return m


static func ball(parent: Node, r: float, c: Color, pos: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE, outline: bool = true) -> MeshInstance3D:
	# segments scale with the on-screen size: pebbles and berries don't need 256 tris
	var er := r * maxf(sc.x, maxf(sc.y, sc.z))
	var seg := 16 if er >= 0.6 else (12 if er >= 0.25 else 8)
	var m := add_mesh(parent, sphere_mesh(r, -1.0, seg, seg / 2), c, pos, Vector3.ZERO, outline)
	m.scale = sc
	return m


static func cyl(parent: Node, top: float, bot: float, h: float, c: Color, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, outline: bool = true, seg: int = 16) -> MeshInstance3D:
	return add_mesh(parent, cyl_mesh(top, bot, h, seg), c, pos, rot, outline)


static func capsule(parent: Node, r: float, h: float, c: Color, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return add_mesh(parent, capsule_mesh(r, h), c, pos, rot, true)


# ------------------------------------------------------------------ solids

static func solid(parent: Node, mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, outline: bool = true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation_degrees = rot
	add_mesh(b, mesh, c, Vector3.ZERO, Vector3.ZERO, outline)
	var cs := CollisionShape3D.new()
	cs.shape = GfxMesh.convex(mesh)   # no GPU read-back (create_convex_shape stalled the boot)
	b.add_child(cs)
	parent.add_child(b)
	return b


static func solid_box(parent: Node, s: Vector3, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, outline: bool = true) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation_degrees = rot
	var mi := add_mesh(b, box_mesh(s), c, Vector3.ZERO, Vector3.ZERO, outline)
	if outline and s.y >= 3.0 and minf(s.x, s.z) >= 3.0 and terrain_kind(c) == 2:
		mi.material_override = terrain_mat(c, 2)   # cliff strata
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	return b


## A frustum of land: radius bot_r at height y0 narrowing to top_r at y1.
static func land(parent: Node, bot_r: float, top_r: float, y0: float, y1: float, c: Color, x: float = 0.0, z: float = 0.0, seg: int = 28) -> StaticBody3D:
	var b := solid(parent, cyl_mesh(top_r, bot_r, y1 - y0, seg), c, Vector3(x, (y0 + y1) * 0.5, z))
	var k := terrain_kind(c)
	if k >= 0:
		var mi: MeshInstance3D = b.get_child(0)
		mi.material_override = terrain_mat(c, k)
		mi.set_instance_shader_parameter("y0", y0 + _global_y(parent))
		if k == 0:
			scatter_disc(b, top_r, (y1 - y0) * 0.5, c)
	return b


## Coastline wobble for lumpy_land: same seed -> same bays and headlands, so
## stacked layers (sand, grass) keep parallel edges.
static func coast(seed_v: int, a: float) -> float:
	var r1 := float(seed_v % 97) * 0.37
	var r2 := float(seed_v % 89) * 0.53
	var r3 := float(seed_v % 83) * 0.71
	# only ever pushes outward (headlands), so props placed on the old disc stay on land
	return 1.0 + 0.1 * (0.5 + 0.5 * sin(3.0 * a + r1)) + 0.06 * (0.5 + 0.5 * sin(5.0 * a + r2)) + 0.03 * (0.5 + 0.5 * sin(9.0 * a + r3))


## Like land() but with an irregular coastline (bays and headlands) instead of a
## perfect disc; trimesh collision so the bays are walkable exactly.
static func lumpy_land(parent: Node, bot_r: float, top_r: float, y0: float, y1: float, c: Color, seed_v: int, seg: int = 44) -> StaticBody3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo: Array[Vector3] = []
	var hi: Array[Vector3] = []
	var soup := PackedVector3Array()   # same triangles for the collider (no mesh read-back)
	for i in seg:
		var a := TAU * i / seg
		var j := coast(seed_v, a)
		lo.append(Vector3(cos(a) * bot_r * j, y0, sin(a) * bot_r * j))
		hi.append(Vector3(cos(a) * top_r * j, y1, sin(a) * top_r * j))
	var top := Vector3(0, y1, 0)
	for i in seg:
		var k := (i + 1) % seg
		# sides: smooth-ish normals (radial, tilted by the slope)
		var na := (Vector3(lo[i].x, 0, lo[i].z).normalized() * (y1 - y0) + Vector3(0, bot_r - top_r, 0)).normalized()
		var nb := (Vector3(lo[k].x, 0, lo[k].z).normalized() * (y1 - y0) + Vector3(0, bot_r - top_r, 0)).normalized()
		for v in [[lo[i], na], [hi[k], nb], [hi[i], na], [lo[i], na], [lo[k], nb], [hi[k], nb]]:
			st.set_normal(v[1])
			st.add_vertex(v[0])
			soup.append(v[0])
		for v in [top, hi[i], hi[k]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
			soup.append(v)
	var mesh := st.commit()
	var b := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var kd := terrain_kind(c)
	mi.material_override = terrain_mat(c, kd) if kd >= 0 else mat(c)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var tri := ConcavePolygonShape3D.new()
	tri.set_faces(soup)
	tri.backface_collision = true   # Godot's winding is clockwise-front; rays from above must hit the cap
	cs.shape = tri
	b.add_child(cs)
	parent.add_child(b)
	if kd >= 0:
		mi.set_instance_shader_parameter("y0", y0 + _global_y(parent))
		if kd == 0:
			scatter_disc(b, top_r, y1, c)
	return b


static func _global_y(n: Node) -> float:
	var y := 0.0
	while n is Node3D:
		y += (n as Node3D).position.y
		n = n.get_parent()
	return y


## A walkable plank whose top surface runs from `from` to `to`.
static func ramp(parent: Node, from: Vector3, to: Vector3, width: float, c: Color, thick: float = 0.6) -> StaticBody3D:
	var d := to - from
	var b := Basis.looking_at(d.normalized(), Vector3.UP)
	var center := (from + to) * 0.5 - b.y * (thick * 0.5)
	var body := solid_box(parent, Vector3(width, thick, d.length() + 0.6), c, center)
	body.basis = b
	return body


static var _rocks := {}


static func rock(parent: Node, pos: Vector3, r: float, c: Color, squash: float = 0.7) -> StaticBody3D:
	# chunky faceted boulder (cached by size / squash / variant), same footprint as before
	var key := "%d|%d|%d" % [roundi(r * 5.0), roundi(squash * 10.0), randi() % 4]
	if not _rocks.has(key):
		_rocks[key] = _rock_mesh(roundi(r * 5.0) / 5.0, roundi(squash * 10.0) / 10.0, hash(key))
	var b := solid(parent, _rocks[key], c, pos)
	b.rotation_degrees.y = randf() * 360.0
	return b


## Low-poly boulder: a sphere whose vertices are pushed in/out (welded, so no
## cracks), a flattened base and flat-shaded facets for a chiselled toon read.
static func _rock_mesh(r: float, squash: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var arr: Array = GfxMesh.shape_arrays(sphere_mesh(1.0, 2.0, 9, 5))
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bumps := {}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)   # smooth normals keep the ink hull closed; the lumps read as facets
	for k in idx:
		var v: Vector3 = verts[k]
		var key := Vector3i(roundi(v.x * 100.0), roundi(v.y * 100.0), roundi(v.z * 100.0))
		if not bumps.has(key):
			bumps[key] = rng.randf_range(0.8, 1.0)   # never larger than the old sphere footprint
		var p: Vector3 = v * float(bumps[key])
		p.y = maxf(p.y, -0.55)   # sit flat-ish on the ground
		st.add_vertex(Vector3(p.x * r, p.y * r * squash, p.z * r))
	st.generate_normals()
	return st.commit()


static func palm(parent: Node, pos: Vector3, h: float = 6.0, lean: float = 12.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = randf() * 360.0
	parent.add_child(root)
	# baked into one mesh (2 draw calls); a handful of cached variants
	var key := "palm|%d|%d|%d" % [roundi(h * 2.0), roundi(lean / 6.0), randi() % 3]
	if not _palms.has(key):
		_palms[key] = _palm_mesh(roundi(h * 2.0) * 0.5, roundi(lean / 6.0) * 6.0, hash(key))
	var mi := MeshInstance3D.new()
	mi.mesh = _palms[key]
	mi.material_override = GfxMesh.sway_mat()   # bends downwind with the global wind
	root.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.35
	sh.height = 3.0
	cs.shape = sh
	cs.position.y = 1.5
	body.add_child(cs)
	root.add_child(body)
	return root


## Curved, banded trunk; drooping V-folded fronds with serrated edges; coconuts.
static func _palm_mesh(h: float, lean: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var b := GfxMesh.begin()
	var a := deg_to_rad(maxf(lean, 4.0))
	var off := sin(a) * h * 1.25
	var pts: Array[Vector3] = []
	var segs := 7
	for i in segs + 1:
		var t := float(i) / segs
		# bends more toward the crown, like a wind-trained palm
		pts.append(Vector3(off * pow(t, 1.7), h * t * cos(a * 0.5), 0.0))
	var bark := [Color("a8743f"), Color("8c5e33")]
	for i in segs:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var d := p1 - p0
		var t := float(i) / segs
		var r0 := lerpf(0.36, 0.2, t)
		var r1 := lerpf(0.36, 0.2, t + 1.0 / segs)
		var y := d.normalized()
		var x := y.cross(Vector3.BACK).normalized()
		var z := x.cross(y)
		var bs := Basis(x, y, z)
		GfxMesh.add(b, cyl_mesh(r1, r0 * 1.06, d.length() * 1.04, 8), Transform3D(bs, (p0 + p1) * 0.5), bark[i % 2])
	var top: Vector3 = pts[segs]
	# crown knob
	GfxMesh.add(b, sphere_mesh(0.34, 0.5, 8, 4), Transform3D(Basis(), top), Color("6f4a26"))
	var greens := [Color("3faa4c"), Color("58c65a"), Color("4bb850")]
	var nf := 9
	for f in nf:
		var ang := f * TAU / nf + rng.randf_range(-0.2, 0.2)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-dir.z, 0, dir.x)
		var length := rng.randf_range(3.0, 3.9) * clampf(h / 6.0, 0.8, 1.2)
		var rise := rng.randf_range(0.5, 1.1)
		var col: Color = greens[f % 3]
		var spine: Array[Vector3] = []
		var steps := 6
		for k in steps + 1:
			var t := float(k) / steps
			# up a little, then arcing down past the crown
			var yv := rise * sin(t * PI * 0.6) - t * t * 1.9
			spine.append(top + dir * (length * t) + Vector3(0, yv + 0.1, 0))
		for k in steps:
			var t0 := float(k) / steps
			var t1 := float(k + 1) / steps
			var w0 := 0.62 * pow(sin(t0 * PI * 0.92 + 0.12), 0.8) * (1.15 if k % 2 == 1 else 1.0)
			var w1 := 0.62 * pow(sin(t1 * PI * 0.92 + 0.12), 0.8) * (1.15 if k % 2 == 0 else 1.0)
			var s0: Vector3 = spine[k]
			var s1: Vector3 = spine[k + 1]
			var fold := Vector3(0, 0.0, 0)
			var e0l: Vector3 = s0 + side * w0 - Vector3(0, w0 * 0.35, 0)
			var e1l: Vector3 = s1 + side * w1 - Vector3(0, w1 * 0.35, 0)
			var e0r: Vector3 = s0 - side * w0 - Vector3(0, w0 * 0.35, 0)
			var e1r: Vector3 = s1 - side * w1 - Vector3(0, w1 * 0.35, 0)
			var c2 := col.darkened(0.08) if k % 2 == 0 else col
			# top faces
			GfxMesh.tri(b, s0 + fold, e1l, e0l, c2)
			GfxMesh.tri(b, s0 + fold, s1 + fold, e1l, c2)
			GfxMesh.tri(b, s0 + fold, e0r, e1r, c2)
			GfxMesh.tri(b, s0 + fold, e1r, s1 + fold, c2)
			# undersides (a hair lower, darker)
			var dn := Vector3(0, -0.03, 0)
			var cu := col.darkened(0.3)
			GfxMesh.tri(b, s0 + dn, e0l + dn, e1l + dn, cu)
			GfxMesh.tri(b, s0 + dn, e1l + dn, s1 + dn, cu)
			GfxMesh.tri(b, s0 + dn, e1r + dn, e0r + dn, cu)
			GfxMesh.tri(b, s0 + dn, s1 + dn, e1r + dn, cu)
	for i in 3:
		GfxMesh.add(b, sphere_mesh(0.22, -1.0, 8, 4), Transform3D(Basis(), top + Vector3(cos(i * 2.1) * 0.32, -0.32, sin(i * 2.1) * 0.32)), Color("6b4423"))
	return GfxMesh.commit(b)


static func house(parent: Node, pos: Vector3, w: float, d: float, h: float, wall: Color, roof: Color, rot_y: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	parent.add_child(n)
	solid_box(n, Vector3(w, h, d), wall, Vector3(0, h * 0.5, 0))
	solid(n, prism_mesh(Vector3(w + 0.8, 2.2, d + 0.8)), roof, Vector3(0, h + 1.1, 0))
	box(n, Vector3(1.2, 2.0, 0.12), Color("5b3a22"), Vector3(0, 1.0, d * 0.5 + 0.04))
	for sx in [-0.3, 0.3]:
		var win := box(n, Vector3(0.9, 0.9, 0.1), Color("9ad7f5"), Vector3(w * sx, h * 0.6, d * 0.5 + 0.04))
		win.material_override = window_mat()
	_house_trim(n, w, d, h, wall, roof)
	return n


static func _house_trim(n: Node3D, w: float, d: float, h: float, wall: Color, roof: Color) -> void:
	var trim := roof.darkened(0.35)
	var wood := Color("6b4423")
	var rw := (w + 0.8) * 0.5
	var slope := rad_to_deg(atan2(2.2, rw))
	# eave boards and ridge cap
	for sx in [-1.0, 1.0]:
		box(n, Vector3(0.22, 0.18, d + 1.0), trim, Vector3(sx * (rw - 0.05), h + 0.05, 0), Vector3.ZERO, false)
		# roof tile rows: thin ribs following each slope
		for i in 3:
			var k := 0.25 + i * 0.25
			box(n, Vector3(0.08, 0.08, d + 0.85), trim, Vector3(sx * rw * (1.0 - k), h + 2.2 * k + 0.04, 0), Vector3(0, 0, -slope * sx), false)
	box(n, Vector3(0.32, 0.26, d + 1.0), trim, Vector3(0, h + 2.2, 0), Vector3.ZERO, true)
	# chimney poking through the back slope
	var cx := rw * 0.45
	var cy := h + 2.2 * (1.0 - cx / rw)
	box(n, Vector3(0.7, 1.6, 0.7), Color("b5a89a"), Vector3(cx, cy + 0.5, -d * 0.18))
	box(n, Vector3(0.85, 0.18, 0.85), Color("8d8378"), Vector3(cx, cy + 1.35, -d * 0.18), Vector3.ZERO, false)
	chimney_smoke(n, Vector3(cx, cy + 1.5, -d * 0.18))
	# stone footing
	box(n, Vector3(w + 0.12, 0.35, d + 0.12), wall.darkened(0.25), Vector3(0, 0.17, 0), Vector3.ZERO, false)
	# door frame + knob
	box(n, Vector3(1.45, 2.2, 0.08), wood.darkened(0.2), Vector3(0, 1.08, d * 0.5 + 0.01), Vector3.ZERO, false)
	ball(n, 0.07, Color("ffd23f"), Vector3(0.38, 1.0, d * 0.5 + 0.13), Vector3.ONE, false)
	# window frames, cross bars, shutters and flower boxes
	var flowers := [Color("ff8fb1"), Color("ffd23f"), Color("fff6e8"), Color("ff7a4d")]
	for sx in [-1.0, 1.0]:
		var wp := Vector3(sx * w * 0.3, h * 0.6, d * 0.5 + 0.02)
		box(n, Vector3(1.12, 1.12, 0.06), Color("fbf6ea"), wp, Vector3.ZERO, false)
		box(n, Vector3(0.06, 0.9, 0.04), Color("fbf6ea"), wp + Vector3(0, 0, 0.1), Vector3.ZERO, false)
		box(n, Vector3(0.9, 0.06, 0.04), Color("fbf6ea"), wp + Vector3(0, 0, 0.1), Vector3.ZERO, false)
		for ss in [-1.0, 1.0]:
			box(n, Vector3(0.36, 1.0, 0.05), roof.darkened(0.1), wp + Vector3(ss * 0.78, 0, 0.02), Vector3.ZERO, false)
		box(n, Vector3(1.1, 0.22, 0.3), wood, wp + Vector3(0, -0.62, 0.15))
		for i in 4:
			ball(n, 0.1, flowers[(i + int(sx + 1.0)) % 4], wp + Vector3(-0.39 + i * 0.26, -0.44, 0.17), Vector3.ONE, false)



static var _window_mat: StandardMaterial3D


## Shared house-window glass: sky-blue by day, warm lamplight at night
## (gfx_ticker.gd calls set_window_glow).
static func window_mat() -> StandardMaterial3D:
	if _window_mat == null:
		_window_mat = (mat(Color("9ad7f5")) as StandardMaterial3D).duplicate()
		_window_mat.emission_enabled = true
		_window_mat.emission = Color("ffc864")
		_window_mat.emission_energy_multiplier = 0.0
	return _window_mat


static func set_window_glow(k: float) -> void:
	var m := window_mat()
	m.albedo_color = Color("9ad7f5").lerp(Color("ffd890"), k)
	m.emission_energy_multiplier = k * 1.8


static var _smoke_mat: ShaderMaterial
static var _smoke_mm: MultiMesh


static func smoke_mat() -> ShaderMaterial:
	if _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = load("res://scripts/gfx_smoke.gdshader")
	return _smoke_mat


## Cozy chimney smoke drifting with the wind: 1 draw call, fully shader-driven.
static func chimney_smoke(parent: Node, pos: Vector3) -> MultiMeshInstance3D:
	if _smoke_mm == null:
		_smoke_mm = MultiMesh.new()
		_smoke_mm.transform_format = MultiMesh.TRANSFORM_3D
		_smoke_mm.mesh = sphere_mesh(0.5, -1.0, 8, 5)
		_smoke_mm.instance_count = 5
		for i in 5:
			_smoke_mm.set_instance_transform(i, Transform3D())
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _smoke_mm
	mi.material_override = smoke_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.custom_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 8, 12))
	mi.visibility_range_end = 140.0
	parent.add_child(mi)
	return mi


static var _flag_mats := {}


## A pennant on a pole that streams with the global wind (gfx_flag.gdshader).
## pos = pole foot. Anyone can use it for banners on keeps, docks, boats.
static func wind_flag(parent: Node, pos: Vector3, pole_h: float = 3.0, c: Color = Color("e0453a"), length_m: float = 1.6) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	cyl(root, 0.05, 0.06, pole_h, Color("6b4423"), Vector3(0, pole_h * 0.5, 0), Vector3.ZERO, true, 6)
	ball(root, 0.09, Color("ffd23f"), Vector3(0, pole_h + 0.05, 0), Vector3.ONE, false)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 8
	var hh := length_m * 0.45
	for i in segs:
		var u0 := float(i) / segs
		var u1 := float(i + 1) / segs
		# swallow-tail-ish taper toward the tip
		var h0 := hh * (1.0 - u0 * 0.55)
		var h1 := hh * (1.0 - u1 * 0.55)
		var x0 := u0 * length_m
		var x1 := u1 * length_m
		for v in [[Vector3(x0, 0, 0), u0], [Vector3(x1, 0, 0), u1], [Vector3(x1, -h1, 0), u1], [Vector3(x0, 0, 0), u0], [Vector3(x1, -h1, 0), u1], [Vector3(x0, -h0, 0), u0]]:
			st.set_uv(Vector2(v[1], 0))
			st.set_normal(Vector3.BACK)
			st.add_vertex(v[0])
	var key := c.to_html() + "|%.2f" % length_m
	if not _flag_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scripts/gfx_flag.gdshader")
		m.set_shader_parameter("color", c)
		m.set_shader_parameter("length_m", length_m)
		_flag_mats[key] = m
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _flag_mats[key]
	mi.position = Vector3(0, pole_h - 0.05, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = length_m
	root.add_child(mi)
	return root


static func set_flag_wind(w: Vector3) -> void:
	for k in _flag_mats:
		(_flag_mats[k] as ShaderMaterial).set_shader_parameter("wind", w)


static func sign_label(parent: Node, text: String, pos: Vector3, size: int = 64, color: Color = Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = INK
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# fade out once too far to read (tiny far-off text cluttered the HUD corners)
	l.visibility_range_end = maxf(20.0, size * 0.5)
	l.visibility_range_end_margin = 6.0
	l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(l)
	return l


# ------------------------------------------------------------------ people

## Builds a storybook-anime person facing +Z (~2.0 tall at scale 1, feet at
## y=0). Keys (all optional):
## skin, shirt, pants, hair, hair_style (short|bun|long|spiky|ponytail|bald),
## hat (fisher|captain|straw|bandana|wizard|none), hat_color, beard, apron,
## eyepatch, glasses, scale, wide.
## Extra optional keys: eyes (iris colour), sash, collar, dress (skirt colour),
## scarf, braids (bool).
static func person(p: Dictionary) -> Node3D:
	# chibi villagers (+ species) are built in char_models.gd (model agent)
	return load("res://scripts/char_models.gd").person(p)


## CONTRACT (used by Thornwood): a clump of thorny brambles, VISUAL ONLY
## (callers add their own collision). size = approximate xyz extent.
## Twisting ink-dark vines with hooked thorns, Gloam-purple leaves and a few
## glowing berries. Meshes are cached per (rounded size, variant) so a wall of
## brambles costs a handful of draw calls per clump.
static var _bramble_cache := {}
static var _bramble_leaf_mat: StandardMaterial3D

static func bramble(parent: Node, pos: Vector3, size: Vector3 = Vector3(3, 2, 1)) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	var q := Vector3i(maxi(1, roundi(size.x * 2.0)), maxi(1, roundi(size.y * 2.0)), maxi(1, roundi(size.z * 2.0)))
	var variant := randi() % 3
	var key := "%d|%d|%d|%d" % [q.x, q.y, q.z, variant]
	if not _bramble_cache.has(key):
		_bramble_cache[key] = _bramble_build(Vector3(q) * 0.5, variant)
	var parts: Array = _bramble_cache[key]
	var vine := MeshInstance3D.new()
	vine.mesh = parts[0]
	vine.material_override = mat(Color("5a3c52"))
	n.add_child(vine)
	var leaves := MeshInstance3D.new()
	leaves.mesh = parts[1]
	if _bramble_leaf_mat == null:
		_bramble_leaf_mat = StandardMaterial3D.new()
		_bramble_leaf_mat.vertex_color_use_as_albedo = true
		_bramble_leaf_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_bramble_leaf_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_bramble_leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bramble_leaf_mat.rim_enabled = true
		_bramble_leaf_mat.rim = 0.4
		_bramble_leaf_mat.rim_tint = 0.6
	leaves.material_override = _bramble_leaf_mat
	leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(leaves)
	var berries := MeshInstance3D.new()
	berries.mesh = parts[2]
	berries.material_override = mat(Color("e46bff"), false, 1.8)
	berries.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(berries)
	n.rotation.y = randf_range(-0.08, 0.08)
	return n


## Returns [vine+thorn mesh, leaf mesh (vertex colours), berry mesh].
static func _bramble_build(size: Vector3, variant: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(size) + str(variant))
	var vst := SurfaceTool.new()
	vst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lst := SurfaceTool.new()
	lst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var vines := clampi(int(size.x * size.z * 0.5 + size.y * 1.2), 3, 12)
	var leaf_cols := [Color("9b6ad0"), Color("b884e8"), Color("74a845"), Color("8a5cc0"), Color("5f9a3c")]
	var berry_n := 0
	var leaf_n := 0
	for v in vines:
		# each vine is an arch rooted in the footprint, twisting as it climbs
		var a := Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz))
		var b := Vector3(rng.randf_range(-hx, hx), 0.0, rng.randf_range(-hz, hz))
		if a.distance_to(b) < size.x * 0.3:
			b.x = -a.x
		var h := size.y * rng.randf_range(0.65, 1.05)
		var twist := rng.randf_range(0.25, 0.55) * minf(size.y, 2.5)
		var tph := rng.randf() * TAU
		var turns := rng.randf_range(1.0, 2.2)
		var thick := clampf(size.y * 0.055, 0.06, 0.16) * rng.randf_range(0.8, 1.2)
		var segs := 14
		var pts: Array[Vector3] = []
		for k in segs + 1:
			var u := float(k) / segs
			var p := a.lerp(b, u)
			p.y = sin(u * PI) * h
			var ang := tph + u * turns * TAU
			p += Vector3(cos(ang) * twist * 0.6, sin(ang * 1.3) * twist * 0.25, sin(ang) * twist)
			p.x = clampf(p.x, -hx * 1.1, hx * 1.1)
			p.z = clampf(p.z, -hz * 1.25, hz * 1.25)
			p.y = maxf(p.y, 0.02)
			pts.append(p)
		_bramble_tube(vst, pts, thick)
		# thorns and leaves along the vine
		for k in range(1, segs):
			var p := pts[k]
			var t := (pts[k + 1] - pts[k - 1]).normalized()
			var side := t.cross(Vector3.UP)
			if side.length() < 0.1:
				side = t.cross(Vector3.RIGHT)
			side = side.normalized()
			var up := side.cross(t).normalized()
			var r := 1.0 - absf(float(k) / segs - 0.5)
			var nth := 2 if rng.randf() < 0.6 else 1
			for j in nth:
				var ta := rng.randf() * TAU
				var nrm := (side * cos(ta) + up * sin(ta)).normalized()
				# hooked thorn: leans back along the vine
				var tip := p + nrm * (thick + 0.16 * r + 0.05) - t * 0.07
				_bramble_thorn(vst, p + nrm * thick * 0.6, tip, t, thick * 0.7)
			if rng.randf() < 0.6:
				var la := rng.randf() * TAU
				var ln := (side * cos(la) + up * absf(sin(la))).normalized()
				var lc: Color = leaf_cols[rng.randi() % leaf_cols.size()]
				_bramble_leaf(lst, p + ln * thick, ln, t, rng.randf_range(0.24, 0.4), lc)
				leaf_n += 1
			if berry_n < 3 + int(size.x) and rng.randf() < 0.14:
				berry_n += 1
				var bn := (up + side * rng.randf_range(-1, 1)).normalized()
				_bramble_berry(bst, p + bn * (thick + 0.08), 0.1)
	if leaf_n == 0:
		_bramble_leaf(lst, Vector3(0, size.y * 0.6, 0), Vector3.UP, Vector3.RIGHT, 0.25, leaf_cols[0])
	if berry_n == 0:
		_bramble_berry(bst, Vector3(0, size.y * 0.7, hz * 0.5), 0.07)
	vst.generate_normals()
	return [vst.commit(), lst.commit(), bst.commit()]


static func _bramble_tube(st: SurfaceTool, pts: Array[Vector3], thick: float) -> void:
	var sides := 5
	var rings: Array = []
	for k in pts.size():
		var t: Vector3
		if k == 0:
			t = pts[1] - pts[0]
		elif k == pts.size() - 1:
			t = pts[k] - pts[k - 1]
		else:
			t = pts[k + 1] - pts[k - 1]
		t = t.normalized()
		var side := t.cross(Vector3.UP)
		if side.length() < 0.1:
			side = t.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(t).normalized()
		var u := float(k) / (pts.size() - 1)
		var r := thick * (1.0 - 0.55 * absf(u - 0.35))
		var ring: Array[Vector3] = []
		for s in sides:
			var ang := TAU * s / sides
			ring.append(pts[k] + (side * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)
	for k in pts.size() - 1:
		var r0: Array[Vector3] = rings[k]
		var r1: Array[Vector3] = rings[k + 1]
		for s in sides:
			var s1 := (s + 1) % sides
			st.add_vertex(r0[s]); st.add_vertex(r1[s]); st.add_vertex(r1[s1])
			st.add_vertex(r0[s]); st.add_vertex(r1[s1]); st.add_vertex(r0[s1])


static func _bramble_thorn(st: SurfaceTool, base: Vector3, tip: Vector3, along: Vector3, w: float) -> void:
	var d := (tip - base).normalized()
	var s1 := d.cross(along).normalized() * w
	var s2 := along.normalized() * w
	var c := [base + s1, base + s2, base - s1, base - s2]
	for i in 4:
		st.add_vertex(c[i]); st.add_vertex(tip); st.add_vertex(c[(i + 1) % 4])


static func _bramble_leaf(st: SurfaceTool, base: Vector3, nrm: Vector3, along: Vector3, l: float, col: Color) -> void:
	var dir := (nrm * 0.8 + along * 0.6).normalized()
	var w := dir.cross(nrm).normalized() * l * 0.38
	var tip := base + dir * l
	var mid := base + dir * l * 0.45
	var bend := nrm * l * 0.12
	st.set_color(col.darkened(0.25))
	st.set_normal(nrm)
	st.add_vertex(base)
	st.set_color(col)
	st.add_vertex(mid + w + bend)
	st.set_color(col.lightened(0.15))
	st.add_vertex(tip)
	st.set_color(col.darkened(0.25))
	st.add_vertex(base)
	st.set_color(col.lightened(0.15))
	st.add_vertex(tip)
	st.set_color(col)
	st.add_vertex(mid - w + bend)


static func _bramble_berry(st: SurfaceTool, c: Vector3, r: float) -> void:
	# low-poly octahedron berry
	var v := [Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, r, 0), Vector3(0, -r, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]
	var f := [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]]
	for tri in f:
		for idx in tri:
			var p: Vector3 = v[idx]
			st.set_normal(p.normalized())
			st.add_vertex(c + p)
