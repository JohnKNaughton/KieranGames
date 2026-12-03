extends RefCounted
## The Fall Dudes jumbo suit: a puffy, eight-lobed pear of a onesie with a
## racing stripe, a front zip, a big round collar the wearer's own head pokes
## out of, fat mitts and boots, and an inflation valve on the back. One colour
## per player; meshes cached per colour. Origin at the feet, facing +Z.

const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

const NECK := 1.18                  # the collar: heads sit just above this
const SHOULDER := Vector3(0.6, 0.98, 0.0)
const HIP := Vector3(0.24, 0.3, 0.02)
const CREAM := Color("fff6e0")

## [y, radius] from the seat to the collar.
const PROFILE := [[0.16, 0.0], [0.2, 0.3], [0.3, 0.52], [0.44, 0.66], [0.62, 0.72], [0.8, 0.7], [0.96, 0.62], [1.08, 0.5], [1.18, 0.38]]

static var _cache := {}


## Builds a suit. Returns {"root", "body", "arm_l", "arm_r", "leg_l", "leg_r"}.
static func build(col: Color) -> Dictionary:
	var key := col.to_html()
	if not _cache.has(key):
		_cache[key] = _bake(col)
	var m: Array = _cache[key]
	var root := Node3D.new()
	root.name = "FDSuit"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	_mi(body, m[0])
	var out := {"root": root, "body": body}
	for side in [["arm_l", -1.0], ["arm_r", 1.0]]:
		var pv := Node3D.new()
		pv.position = Vector3(SHOULDER.x * side[1], SHOULDER.y, SHOULDER.z)
		pv.rotation.z = 0.5 * side[1]
		body.add_child(pv)
		_mi(pv, m[1])
		out[side[0]] = pv
	for side in [["leg_l", -1.0], ["leg_r", 1.0]]:
		var pv := Node3D.new()
		pv.position = Vector3(HIP.x * side[1], HIP.y, HIP.z)
		root.add_child(pv)
		_mi(pv, m[2])
		out[side[0]] = pv
	return out


static func _mi(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = GM.vmat(true)
	mi.set_meta("_vr", true)
	parent.add_child(mi)
	return mi


static func _bake(col: Color) -> Array:
	var b := GM.begin()
	var dark := col.darkened(0.28)
	var light := col.lightened(0.22)
	_lathe(b, col, light, dark)
	# collar, zip, valve, a round chest badge
	GM.add(b, Toon.torus_mesh(0.3, 0.46), GM.xf(Vector3(0, NECK, 0), Vector3.ZERO, Vector3(1, 1.6, 1)), CREAM)
	GM.add(b, Toon.box_mesh(Vector3(0.06, 0.42, 0.05)), GM.xf(Vector3(0, 0.93, 0.665), Vector3(-22, 0, 0)), CREAM)
	GM.add(b, Toon.torus_mesh(0.035, 0.08), GM.xf(Vector3(0, 0.7, 0.735), Vector3(90, 0, 0)), Color("ffd23f"))
	GM.add(b, Toon.cyl_mesh(0.12, 0.14, 0.12, 12), GM.xf(Vector3(0, 0.82, -0.72), Vector3(-90, 0, 0)), Color("ffd23f"))
	GM.add(b, Toon.cyl_mesh(0.06, 0.06, 0.1, 10), GM.xf(Vector3(0, 0.82, -0.82), Vector3(-90, 0, 0)), CREAM)
	GM.add(b, Toon.cyl_mesh(0.15, 0.15, 0.04, 16), GM.xf(Vector3(0.3, 0.86, 0.6), Vector3(70, 25, 0)), CREAM)
	GM.add(b, Toon.cyl_mesh(0.09, 0.09, 0.05, 5), GM.xf(Vector3(0.3, 0.86, 0.6), Vector3(70, 25, 0)), dark)
	var body := GM.commit(b)
	# arm: a puffy sleeve hanging from the shoulder, a fat cream mitt
	var a := GM.begin()
	GM.add(a, Toon.sphere_mesh(0.2, 0.44, 12, 6), GM.xf(Vector3(0, -0.14, 0)), light)
	GM.add(a, Toon.sphere_mesh(0.17, 0.4, 12, 6), GM.xf(Vector3(0, -0.34, 0)), col)
	GM.add(a, Toon.sphere_mesh(0.18, 0.38, 12, 6), GM.xf(Vector3(0, -0.56, 0.02)), CREAM)
	GM.add(a, Toon.sphere_mesh(0.07, 0.14, 8, 4), GM.xf(Vector3(0, -0.5, 0.16)), CREAM)
	var arm := GM.commit(a)
	# leg: stubby, with a big rounded boot
	var l := GM.begin()
	GM.add(l, Toon.sphere_mesh(0.2, 0.36, 12, 6), GM.xf(Vector3(0, -0.08, 0)), col)
	GM.add(l, Toon.sphere_mesh(0.22, 0.26, 12, 6), GM.xf(Vector3(0, -0.24, 0.07), Vector3.ZERO, Vector3(1.0, 1.0, 1.35)), dark)
	var leg := GM.commit(l)
	return [body, arm, leg]


## The lobed pear, smooth-shaded, two-tone with a cream belly stripe.
static func _lathe(b: Dictionary, col: Color, light: Color, dark: Color) -> void:
	var seg := 48
	var rows: Array = []
	# finer rows by interpolating the profile
	var prof: Array = []
	for i in PROFILE.size() - 1:
		var p0: Array = PROFILE[i]
		var p1: Array = PROFILE[i + 1]
		for k in 3:
			var t := k / 3.0
			prof.append([lerpf(p0[0], p1[0], t), lerpf(p0[1], p1[1], t)])
	prof.append(PROFILE[PROFILE.size() - 1])
	for i in prof.size():
		var y: float = prof[i][0]
		var r: float = prof[i][1]
		var ring: Array = []
		for j in seg:
			var th := TAU * j / seg
			var lobe := 0.93 + 0.07 * sqrt(absf(cos(4.0 * th)))
			ring.append(Vector3(sin(th) * r * lobe, y, cos(th) * r * lobe))
		rows.append(ring)
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var c: PackedColorArray = b["c"]
	var ii: PackedInt32Array = b["i"]
	var base := v.size()
	for i in rows.size():
		for j in seg:
			var pt: Vector3 = rows[i][j]
			var up: Vector3 = rows[mini(i + 1, rows.size() - 1)][j]
			var dn: Vector3 = rows[maxi(i - 1, 0)][j]
			var lf: Vector3 = rows[i][(j + seg - 1) % seg]
			var rt: Vector3 = rows[i][(j + 1) % seg]
			var nn := (rt - lf).cross(up - dn)
			var radial := Vector3(pt.x, 0, pt.z)
			if nn.length() < 1e-6:
				nn = Vector3.DOWN if i == 0 else radial
			nn = nn.normalized()
			if nn.dot(radial) < 0.0 and radial.length() > 0.01:
				nn = -nn
			if i == 0:
				nn = Vector3.DOWN
			v.append(pt)
			n.append(nn)
			var th := TAU * j / seg
			var seam := absf(cos(4.0 * th)) < 0.12
			var cl := light if pt.y > 0.66 else col
			if pt.y > 0.55 and pt.y < 0.64:
				cl = CREAM
			if seam:
				cl = cl.darkened(0.22) if cl != CREAM else CREAM.darkened(0.08)
			if pt.y < 0.24:
				cl = dark
			c.append(cl)
	for i in rows.size() - 1:
		for j in seg:
			var a0 := base + i * seg + j
			var a1 := base + i * seg + (j + 1) % seg
			var b0 := base + (i + 1) * seg + j
			var b1 := base + (i + 1) * seg + (j + 1) % seg
			# front faces wind clockwise seen from outside
			ii.append_array([a0, b0, a1, a1, b0, b1])
	b["v"] = v
	b["n"] = n
	b["c"] = c
	b["i"] = ii


## How far to lift (and how much to shrink) a character so its head pokes out
## of the collar: [lift, scale].
static func fit(ch: Node3D) -> Array:
	var top := 0.0
	var stack: Array = [ch]
	var base_inv := ch.global_transform.affine_inverse() if ch.is_inside_tree() else Transform3D.IDENTITY
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var xf := _rel(ch, mi) if not ch.is_inside_tree() else base_inv * mi.global_transform
			var ab := xf * mi.mesh.get_aabb()
			top = maxf(top, ab.end.y)
	if top <= 0.1:
		return [0.0, 1.0]
	# a head is about the top 40% of these characters
	var head_bottom := top * 0.62
	return [maxf(0.0, NECK - 0.06 - head_bottom), 1.0]


static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != root:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf
