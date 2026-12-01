extends RefCounted
## Merged-mesh kit: bake many coloured primitives into ONE ArrayMesh with
## vertex colours, drawn with a single toon material (+ ink outline pass).
## A palm built from 14 separate parts was ~28 draw calls; baked it is 2.

const INK := Color(0.10, 0.07, 0.13)

static var _vmats := {}


## Vertex-colour toon material (matches Toon.mat's look).
static func vmat(outline: bool = true, cull_off: bool = false) -> StandardMaterial3D:
	var key := "%s|%s" % [outline, cull_off]
	if _vmats.has(key):
		return _vmats[key]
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
	if cull_off:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if outline:
		var o := StandardMaterial3D.new()
		o.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		o.cull_mode = BaseMaterial3D.CULL_FRONT
		o.albedo_color = INK
		o.grow = true
		o.grow_amount = 0.035
		m.next_pass = o
	_vmats[key] = m
	return m


static var _arr_cache := {}   # mesh instance id -> [WeakRef, arrays]
static var _purge_at := 2048
static var _prim_cache := {}  # primitive shape parameters -> arrays (Toon makes a fresh mesh per call)


## Primitive meshes as [unit-shape arrays, scale to apply]: Toon makes a fresh
## Box/Sphere/CylinderMesh per call and reading any mesh's arrays back is a GPU
## read-back, so each SHAPE (unit size) is read once and scaled per use.
static func _canon(m: Mesh) -> Array:
	var cls := m.get_class()
	if cls == "BoxMesh":
		var bm := m as BoxMesh
		if bm.size.x > 0.0 and bm.size.y > 0.0 and bm.size.z > 0.0 and bm.subdivide_width == 0 and bm.subdivide_height == 0 and bm.subdivide_depth == 0:
			return [_unit("B", m), Vector3(bm.size)]
	elif cls == "SphereMesh":
		var sm := m as SphereMesh
		if sm.radius > 0.0 and sm.height > 0.0:
			return [_unit("S%d|%d|%s" % [sm.radial_segments, sm.rings, sm.is_hemisphere], m), Vector3(sm.radius, sm.height * 0.5, sm.radius)]
	elif cls == "CylinderMesh":
		var cm := m as CylinderMesh
		var base := maxf(cm.top_radius, cm.bottom_radius)
		if base > 0.0 and cm.height > 0.0:
			return [_unit("C%.3f|%.3f|%d|%d|%s%s" % [cm.top_radius / base, cm.bottom_radius / base, cm.radial_segments, cm.rings, cm.cap_top, cm.cap_bottom], m), Vector3(base, cm.height, base)]
	return []


## Arrays of the unit version of primitive `m` (built once per shape key).
static func _unit(key: String, m: Mesh) -> Array:
	if _prim_cache.has(key):
		return _prim_cache[key]
	var u: PrimitiveMesh = m.duplicate()
	if u is BoxMesh:
		(u as BoxMesh).size = Vector3.ONE
	elif u is SphereMesh:
		(u as SphereMesh).radius = 1.0
		(u as SphereMesh).height = 2.0
	elif u is CylinderMesh:
		var cm := u as CylinderMesh
		var base := maxf(cm.top_radius, cm.bottom_radius)
		cm.top_radius = cm.top_radius / base
		cm.bottom_radius = cm.bottom_radius / base
		cm.height = 1.0
	var arr := u.get_mesh_arrays()
	_prim_cache[key] = arr
	return arr


## Surface-0 arrays of `mesh`. surface_get_arrays() is a GPU read-back (it
## stalled the boot for ~10 s), so every mesh's arrays are remembered (weakly
## keyed, so freed meshes don't leak; meshes must not change after baking).
static func arrays(mesh: Mesh) -> Array:
	var id := mesh.get_instance_id()
	var e = _arr_cache.get(id)
	if e != null and (e[0] as WeakRef).get_ref() == mesh:
		return e[1]
	var arr: Array = mesh.surface_get_arrays(0)
	if _arr_cache.size() >= _purge_at:
		for k in _arr_cache.keys():   # drop the arrays of meshes that are gone
			if (_arr_cache[k][0] as WeakRef).get_ref() == null:
				_arr_cache.erase(k)
		_purge_at = maxi(2048, _arr_cache.size() * 2)
	_arr_cache[id] = [weakref(mesh), arr]
	return arr


## Real-size arrays of any mesh (verts + normals; indices kept), without a GPU
## read-back for Box/Sphere/CylinderMesh. Treat the result as read-only.
static func shape_arrays(mesh: Mesh) -> Array:
	var cn := _canon(mesh)
	if cn.is_empty():
		return arrays(mesh)
	var unit: Array = cn[0]
	var sc: Vector3 = cn[1]
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(sc), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var un: PackedVector3Array = unit[Mesh.ARRAY_NORMAL]
	var inv := Vector3(1.0 / sc.x, 1.0 / sc.y, 1.0 / sc.z)
	var nn := PackedVector3Array()
	nn.resize(un.size())
	for k in un.size():
		nn[k] = (un[k] * inv).normalized()
	out[Mesh.ARRAY_NORMAL] = nn
	return out


## Convex collider for a mesh (like create_convex_shape, minus the read-back).
static func convex(mesh: Mesh) -> ConvexPolygonShape3D:
	var sh := ConvexPolygonShape3D.new()
	sh.points = shape_arrays(mesh)[Mesh.ARRAY_VERTEX]
	return sh


## Triangle soup of indexed arrays (for ConcavePolygonShape3D.set_faces).
static func faces(arr: Array) -> PackedVector3Array:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx = arr[Mesh.ARRAY_INDEX]
	if idx == null or (idx as PackedInt32Array).is_empty():
		return v
	var out := PackedVector3Array()
	out.resize((idx as PackedInt32Array).size())
	var k := 0
	for i in (idx as PackedInt32Array):
		out[k] = v[i]
		k += 1
	return out


## A builder is just a Dictionary of packed arrays.
static func begin() -> Dictionary:
	return {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}


## Append a PrimitiveMesh (Box/Cylinder/Sphere/Prism...) or ArrayMesh surface 0.
static func add(b: Dictionary, mesh: Mesh, xf: Transform3D, col: Color) -> void:
	var arr: Array
	var cn := _canon(mesh)
	if cn.is_empty():
		arr = arrays(mesh)
	else:
		arr = cn[0]
		xf = xf * Transform3D(Basis.from_scale(cn[1]), Vector3.ZERO)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx = arr[Mesh.ARRAY_INDEX]
	var base: int = (b["v"] as PackedVector3Array).size()
	var nb := xf.basis.inverse().transposed()
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var c: PackedColorArray = b["c"]
	var ii: PackedInt32Array = b["i"]
	for k in verts.size():
		v.append(xf * verts[k])
		n.append((nb * norms[k]).normalized() if norms.size() > k else Vector3.UP)
		c.append(col)
	if idx == null or (idx as PackedInt32Array).size() == 0:
		for k in verts.size():
			ii.append(base + k)
	else:
		for k in (idx as PackedInt32Array):
			ii.append(base + k)
	b["v"] = v
	b["n"] = n
	b["c"] = c
	b["i"] = ii


## Append a raw triangle (clockwise seen from the front: Godot winding).
static func tri(b: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, col: Color, nrm: Vector3 = Vector3.ZERO) -> void:
	var nn := nrm
	if nn == Vector3.ZERO:
		nn = (p2 - p0).cross(p1 - p0).normalized()
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var c: PackedColorArray = b["c"]
	var ii: PackedInt32Array = b["i"]
	var base := v.size()
	v.append(p0)
	v.append(p1)
	v.append(p2)
	n.append(nn)
	n.append(nn)
	n.append(nn)
	c.append(col)
	c.append(col)
	c.append(col)
	ii.append(base)
	ii.append(base + 1)
	ii.append(base + 2)
	b["v"] = v
	b["n"] = n
	b["c"] = c
	b["i"] = ii


static func quad(b: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	tri(b, p0, p1, p2, col)
	tri(b, p0, p2, p3, col)


static func commit(b: Dictionary) -> ArrayMesh:
	var am := ArrayMesh.new()
	if (b["v"] as PackedVector3Array).size() == 0:
		return am
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b["v"]
	arr[Mesh.ARRAY_NORMAL] = b["n"]
	arr[Mesh.ARRAY_COLOR] = b["c"]
	arr[Mesh.ARRAY_INDEX] = b["i"]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if (b["i"] as PackedInt32Array).size() >= lod_min_tris * 3 and lods_enabled:
		_lod_queue(am, arr)
	if (b["v"] as PackedVector3Array).size() < 4000:
		_arr_cache[am.get_instance_id()] = [weakref(am), arr]   # small bakes get re-baked (palms, rocks)
	return am


# ------------------------------------------------------------------ auto LOD
## Every baked mesh with LOD_MIN_TRIS+ triangles gets automatic LODs (Godot
## picks one per instance by screen size, shadows and the ink hull included).
## meshoptimizer runs on WorkerThreadPool (a native ImporterMesh call, no
## script on the thread); a process_frame pump swaps the result into the SAME
## ArrayMesh, so every instance sharing it (cached villagers) gets it.
const LOD_MIN_TRIS := 600
static var lods_enabled := not "--nolods" in OS.get_cmdline_user_args()
static var lod_min_tris := _arg_int("--lodmin=", LOD_MIN_TRIS)


static func _arg_int(prefix: String, dflt: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return int(a.substr(prefix.length()))
	return dflt
static var _lod_jobs: Array = []    # [task id, ImporterMesh, WeakRef(ArrayMesh), arrays]
static var _lod_pumping := false
static var lods_done := 0


static func _lod_queue(am: ArrayMesh, arr: Array) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	var id := WorkerThreadPool.add_task(im.generate_lods.bind(60.0, 25.0, []), false, "lods")
	_lod_jobs.append([id, im, weakref(am), arr])
	if not _lod_pumping:
		_lod_pumping = true
		tree.process_frame.connect(_lod_pump)


## Quitting: finish the LOD jobs still running on worker threads first. Freeing
## their ImporterMesh mid-job (eng_safety clears the static caches on exit)
## crashed the game on quit ("FATAL: Index p_index = 0 is out of bounds").
static func wait_lods() -> void:
	for j in _lod_jobs:
		WorkerThreadPool.wait_for_task_completion(j[0])
	_lod_jobs.clear()
	if _lod_pumping:
		_lod_pumping = false
		var tree := Engine.get_main_loop() as SceneTree
		if tree and tree.process_frame.is_connected(_lod_pump):
			tree.process_frame.disconnect(_lod_pump)


## True while LOD jobs are still running (tests / perf can wait on it).
static func lods_pending() -> int:
	return _lod_jobs.size()


static func _lod_pump() -> void:
	var t0 := Time.get_ticks_usec()
	var i := 0
	while i < _lod_jobs.size():
		var j: Array = _lod_jobs[i]
		if not WorkerThreadPool.is_task_completed(j[0]):
			i += 1
			continue
		WorkerThreadPool.wait_for_task_completion(j[0])
		_lod_jobs.remove_at(i)
		var am: ArrayMesh = (j[2] as WeakRef).get_ref()
		var im: ImporterMesh = j[1]
		if am == null or am.get_surface_count() != 1 or im.get_surface_count() != 1:
			continue
		var lods := {}
		for l in im.get_surface_lod_count(0):
			lods[im.get_surface_lod_size(0, l)] = im.get_surface_lod_indices(0, l)
		if lods.is_empty():
			continue
		am.clear_surfaces()
		# generate_lods may split/reorder vertices: use ITS arrays with its LOD indices
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, im.get_surface_arrays(0), [], lods)
		lods_done += 1
		if Time.get_ticks_usec() - t0 > 3000:
			break   # spread the uploads over frames
	if _lod_jobs.is_empty():
		_lod_pumping = false
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_lod_pump)


static func xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> Transform3D:
	var bs := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(sc)
	return Transform3D(bs, pos)


## Instance a baked mesh under parent.
static func place(parent: Node, mesh: Mesh, pos: Vector3, rot_y: float = 0.0, outline: bool = true, vis_end: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = vmat(outline)
	mi.position = pos
	mi.rotation.y = rot_y
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = vis_end * 0.1
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mi)
	return mi


## Static batching: merge every plain toon MeshInstance3D under `root` (solid
## colour or vertex colour StandardMaterial, no emission/alpha, not under a
## scripted node) into baked meshes. Pieces are grouped by size class and by a
## grid cell (BAKE_CLASSES), so each chunk keeps a draw distance like the
## loose pieces had (perf_cull's size rule), culls and LODs on its own.
## Colliders stay where they are. Returns how many meshes were merged.
static func bake(root: Node3D) -> int:
	var groups := {}
	var found: Array = []
	_bake_walk(root, root, Transform3D.IDENTITY, groups, found)
	if found.size() < 2:
		return 0
	for mi in found:
		(mi as Node).get_parent().remove_child(mi)
		(mi as Node).queue_free()
	_bake_emit(root, groups, "Baked")
	return found.size()


## Like bake(), but only merges the DIRECT plain-toon MeshInstance3D children of
## `root` (nothing nested, nothing in `keep`). For hand-built islands whose decor
## is parented straight to the island node next to animated / referenced parts.
static func bake_direct(root: Node3D, keep: Array = []) -> int:
	var groups := {}
	var found: Array = []
	for ch in root.get_children():
		if ch is MeshInstance3D and not (ch is MultiMeshInstance3D) and ch.get_script() == null and (ch as Node3D).visible and not ch in keep:
			if _bake_one(ch as MeshInstance3D, (ch as Node3D).transform, groups):
				found.append(ch)
	if found.size() < 2:
		return 0
	for mi in found:
		root.remove_child(mi)
		(mi as Node).queue_free()
	_bake_emit(root, groups, "BakedDirect")
	return found.size()


## [max piece radius (m), draw distance (0 = none), chunk cell size (m)]
const BAKE_INK_VIS := 110.0
const BAKE_CLASSES := [[0.82, 45.0, 16.0], [2.0, 95.0, 32.0], [4.5, 210.0, 48.0], [INF, 0.0, 48.0]]


static func _bake_key(outl: bool, r: float, c: Vector3) -> String:
	var k := 0
	while r >= float(BAKE_CLASSES[k][0]):
		k += 1
	var cs: float = BAKE_CLASSES[k][2]
	return "%s|%d|%d|%d" % ["I" if outl else "N", k, floori(c.x / cs), floori(c.z / cs)]


static func _bake_emit(root: Node3D, groups: Dictionary, prefix: String) -> void:
	for key in groups:
		var b: Dictionary = groups[key]
		if (b["v"] as PackedVector3Array).size() == 0:
			continue
		var parts: PackedStringArray = (key as String).split("|")
		var outl := parts[0] == "I"
		var vis: float = BAKE_CLASSES[int(parts[1])][1]
		var out := MeshInstance3D.new()
		out.name = prefix + ("Ink" if outl else "") + "_" + parts[1] + "_" + parts[2] + "_" + parts[3]
		out.mesh = commit(b)
		out.material_override = vmat(outl)
		if outl and (vis <= 0.0 or vis > BAKE_INK_VIS + 20.0):
			# the 3.5 cm ink hull is sub-pixel this far out: a plain twin takes over
			out.visibility_range_end = BAKE_INK_VIS
			out.visibility_range_end_margin = 6.0
			var far := MeshInstance3D.new()
			far.name = "FarNoInk"
			far.mesh = out.mesh
			far.material_override = vmat(false)
			far.visibility_range_begin = BAKE_INK_VIS
			far.visibility_range_begin_margin = 6.0
			if vis > 0.0:
				far.visibility_range_end = vis
				far.visibility_range_end_margin = vis * 0.1
			else:
				far.set_meta("_vr", true)   # perf_cull: no size-based limit for the twin
			out.add_child(far)
		elif vis > 0.0:
			out.visibility_range_end = vis
			out.visibility_range_end_margin = vis * 0.1
		root.add_child(out)


static func _bake_walk(root: Node3D, node: Node, xf: Transform3D, groups: Dictionary, found: Array) -> void:
	for ch in node.get_children():
		if not (ch is Node3D):
			continue
		if ch.get_script() != null:
			continue   # scripted things animate or swap materials: leave them alone
		var n3 := ch as Node3D
		var cxf := xf * n3.transform
		if ch is MeshInstance3D and not (ch is MultiMeshInstance3D) and n3.visible:
			if _bake_one(ch as MeshInstance3D, cxf, groups):
				found.append(ch)
		if ch.get_child_count() > 0:
			_bake_walk(root, ch, cxf, groups, found)


static func _bake_one(mi: MeshInstance3D, xf: Transform3D, groups: Dictionary) -> bool:
	if mi.mesh == null or mi.mesh.get_surface_count() != 1 or mi.visibility_range_end > 0.0 or mi.get_child_count() > 0:
		return false
	var m = mi.material_override
	if not (m is StandardMaterial3D):
		return false
	var sm := m as StandardMaterial3D
	if sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.diffuse_mode != BaseMaterial3D.DIFFUSE_TOON or sm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or sm.cull_mode != BaseMaterial3D.CULL_BACK:
		return false
	if sm.albedo_texture != null:
		return false
	var arr: Array
	var cn := _canon(mi.mesh)
	if cn.is_empty():
		arr = arrays(mi.mesh)
	else:
		arr = cn[0]
		xf = xf * Transform3D(Basis.from_scale(cn[1]), Vector3.ZERO)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	if verts.size() == 0 or norms.size() != verts.size():
		return false
	var cols = arr[Mesh.ARRAY_COLOR]
	var use_vc := sm.vertex_color_use_as_albedo and cols != null and (cols as PackedColorArray).size() == verts.size()
	var idx = arr[Mesh.ARRAY_INDEX]
	var ab: AABB = mi.mesh.get_aabb()
	var xs: Vector3 = xf.basis.get_scale()
	var pr: float = ab.size.length() * 0.5 * maxf(xs.x, maxf(xs.y, xs.z))
	var key := _bake_key(sm.next_pass != null, pr, xf * ab.get_center())
	if not groups.has(key):
		groups[key] = begin()
	var b: Dictionary = groups[key]
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var c: PackedColorArray = b["c"]
	var ii: PackedInt32Array = b["i"]
	var base := v.size()
	var nb := xf.basis.inverse().transposed()
	var flip := xf.basis.determinant() < 0.0
	var tint := sm.albedo_color
	for k in verts.size():
		v.append(xf * verts[k])
		n.append((nb * norms[k]).normalized())
		c.append((cols as PackedColorArray)[k] * tint if use_vc else tint)
	if idx == null or (idx as PackedInt32Array).size() == 0:
		for k in verts.size() / 3:
			if flip:
				ii.append_array([base + k * 3, base + k * 3 + 2, base + k * 3 + 1])
			else:
				ii.append_array([base + k * 3, base + k * 3 + 1, base + k * 3 + 2])
	else:
		var pi: PackedInt32Array = idx
		for k in pi.size() / 3:
			if flip:
				ii.append_array([base + pi[k * 3], base + pi[k * 3 + 2], base + pi[k * 3 + 1]])
			else:
				ii.append_array([base + pi[k * 3], base + pi[k * 3 + 1], base + pi[k * 3 + 2]])
	b["v"] = v
	b["n"] = n
	b["c"] = c
	b["i"] = ii
	return true


# ------------------------------------------------------------------ wind sway

const SWAY_COMMON := """
uniform vec3 wind = vec3(1.0, 0.0, 0.5);   // xy = direction (XZ), z = strength
uniform float height = 6.0;
vec3 sway(vec3 v, mat4 mm) {
	vec3 o = (mm * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 wl = (inverse(mm) * vec4(wind.x, 0.0, wind.y, 0.0)).xyz;
	float k = clamp(v.y / height, 0.0, 1.3);
	float gust = 0.65 + 0.35 * sin(TIME * 1.3 + o.x * 0.21 + o.z * 0.17);
	float flutter = sin(TIME * 4.0 + v.x * 1.7 + v.z * 1.3) * 0.04 * k;
	return v + wl * (k * k * (0.18 + 0.55 * wind.z) * gust) + vec3(0.0, flutter, 0.0);
}
"""

static var _sway_mat: ShaderMaterial


## Vertex-colour toon material whose verts bend downwind with height (palms).
static func sway_mat() -> ShaderMaterial:
	if _sway_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode diffuse_toon, specular_toon;\n" + SWAY_COMMON + """
varying vec3 vc;
void vertex() {
	VERTEX = sway(VERTEX, MODEL_MATRIX);
	vc = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, step(COLOR.rgb, vec3(0.04045)));
}
void fragment() {
	ALBEDO = vc;
	ROUGHNESS = 0.8;
	RIM = 0.3;
	RIM_TINT = 0.55;
}
"""
		var ink := Shader.new()
		ink.code = "shader_type spatial;\nrender_mode unshaded, cull_front;\n" + SWAY_COMMON + """
void vertex() {
	VERTEX = sway(VERTEX + NORMAL * 0.035, MODEL_MATRIX);
}
void fragment() {
	ALBEDO = vec3(0.10, 0.07, 0.13);
}
"""
		_sway_mat = ShaderMaterial.new()
		_sway_mat.shader = sh
		var im := ShaderMaterial.new()
		im.shader = ink
		_sway_mat.next_pass = im
	return _sway_mat


static func set_wind(w: Vector3) -> void:
	var m := sway_mat()
	m.set_shader_parameter("wind", w)
	(m.next_pass as ShaderMaterial).set_shader_parameter("wind", w)
