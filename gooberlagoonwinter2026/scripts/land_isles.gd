extends RefCounted
## Landmark geography for the small islands: sea stacks, spires, arches and
## cliff plateaus with waterfalls. Everything an island gets is baked into ONE
## mesh (2 draw calls) plus one StaticBody3D of smooth convex/box shapes so the
## player can climb and scramble on all of it (ledges every few metres).

const GfxMesh = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

static var _rock_mat: ShaderMaterial
static var lods: Array = []    # far silhouettes of the landmarks (material set by gfx_ticker)
static var _fall_mat: ShaderMaterial

# per-island recipe: features + palette
const LOOK := {
	"Twin Teeth": {"f": ["teeth"]},
	"Pebble Pile": {"f": ["boulders"]},
	"Snapjack Shoal": {"f": ["arch"]},
	"Lonely Palm": {"f": ["stack1"]},
	"Bottle Beach": {"f": ["arch"]},
	"Tollbooth Isle": {"f": ["arch", "stack1"]},
	"Mushroom Atoll": {"f": ["falls", "mush"], "rock": Color("9a8fb0")},
	"Old Watchtower": {"f": ["plateau", "stack1"]},
	"Kelpie Cove": {"f": ["stacks"], "rock": Color("8f9ea0")},
	"Bellbuoy Rock": {"f": ["bell"]},
	"Scarecrow Isle": {"f": ["falls"]},
	"Lantern Rock": {"f": ["spires"], "rock": Color("8d8a99")},
	"Cactus Key": {"f": ["plateau", "boulders"], "rock": Color("c4906a"), "cap": Color("e3c07a")},
	"Whale Bones": {"f": ["stacks"], "rock": Color("b9ad98")},
	"Painter's Perch": {"f": ["falls", "stack1"]},
	"Giant's Bathtub": {"f": ["plateau"]},
	"Mizzen's Market": {"f": ["spires"], "rock": Color("7f7392")},
	"Frostbite Islet": {"f": ["spires"], "rock": Color("9fb0c4"), "cap": Color("f4f8ff")},
	"Stormwatch Spire": {"f": ["bigspire"], "rock": Color("7d8290")},
}
const ROCK := Color("b39a7c")


## The island's rock colour (so rim boulders match its cliffs), a touch darker.
static func rock_color(name: String) -> Color:
	var look: Dictionary = LOOK.get(name, {})
	return (look.get("rock", ROCK) as Color).darkened(0.12)


static func rock_mat() -> ShaderMaterial:
	if _rock_mat == null:
		_rock_mat = ShaderMaterial.new()
		_rock_mat.shader = load("res://scripts/land_rock.gdshader")
		_rock_mat.next_pass = Toon.outline_mat()
	return _rock_mat


## Decorate island node `n` (radius r, ground height g). Returns blockers:
## Array of Vector3(x, z, radius) in n-local space to keep other props out.
static func build(n: Node3D, name: String, r: float, g: float, grass: Color) -> Array:
	var look: Dictionary = LOOK.get(name, {"f": ["stack1"]})
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	var kit := {
		"b": GfxMesh.begin(),
		"body": StaticBody3D.new(),
		"rng": rng,
		"rock": look.get("rock", ROCK),
		"cap": look.get("cap", grass),
		"block": [Vector3(0, 0, 8.0), Vector3(0, -(r - 6.5), 5.5)],   # centre + secret nook stay clear
		"n": n,
		"lod": [],
		"coast": absi(hash(name)) % 100000,   # same seed world_islands._base uses
	}
	var body: StaticBody3D = kit["body"]
	body.name = "Landmarks"
	body.set_meta("grassy", false)
	# main bearing: never toward -Z (the bomb-secret nook lives there)
	var a0 := -PI * 0.5 + rng.randf_range(1.1, TAU - 1.1)
	for f in look["f"]:
		match str(f):
			"stack1":
				var a := a0 + PI + rng.randf_range(-0.6, 0.6)
				_stack(kit, a, r + rng.randf_range(9.0, 13.0), rng.randf_range(10.0, 14.0), rng.randf_range(3.6, 4.6), true)
			"stacks":
				for k in 3:
					var a := a0 + (k - 1) * 0.55
					_stack(kit, a, r + 8.0 + k % 2 * 6.0, rng.randf_range(9.0, 18.0), rng.randf_range(3.4, 5.0), k != 1)
			"bell":
				# between Bellbuoy's three target rocks
				for k in 3:
					var a := 0.4 + PI / 3.0 + k * TAU / 3.0
					_stack(kit, a, r + 9.0, rng.randf_range(10.0, 16.0), rng.randf_range(3.4, 4.4), k == 0)
			"boulders":
				for k in 4:
					var a := a0 + rng.randf_range(-0.9, 0.9)
					_stack(kit, a, r + rng.randf_range(-1.0, 8.0), rng.randf_range(3.5, 7.0), rng.randf_range(2.6, 4.0), false)
			"teeth":
				var side := Vector3(-sin(a0), 0, cos(a0))
				var c := Vector3(cos(a0), 0, sin(a0)) * (r + 3.0)
				_spire(kit, c + side * 5.5, 26.0, 4.6)
				_spire(kit, c - side * 5.5, 21.0, 4.2)
			"spires":
				for k in 4:
					var a := a0 + (k - 1.5) * 0.42
					_spire(kit, Vector3(cos(a), 0, sin(a)) * (r + 2.0 + (k % 2) * 7.0), rng.randf_range(14.0, 24.0), rng.randf_range(2.8, 3.8))
			"bigspire":
				_spire(kit, Vector3(cos(a0), 0, sin(a0)) * (r + 1.0), 38.0, 6.5)
			"arch":
				_arch(kit, a0, r)
			"plateau":
				_plateau(kit, a0, r, g, false)
			"falls":
				_plateau(kit, a0, r, g, true)
			"mush":
				_mushrooms(kit, a0, r, g)
	_beach(kit, r, a0)
	if not look.has("cap"):
		_knolls(kit, r, g, kit["cap"])
		_grove(kit, r, g, a0)
		_meadow(kit, r, g)
	var mi := MeshInstance3D.new()
	mi.mesh = GfxMesh.commit(kit["b"])
	mi.material_override = rock_mat()
	body.add_child(mi)
	n.add_child(body)
	_far_lod(kit)
	return kit["block"]


## Horizon stand-in for the landmarks: main.gd's flat island silhouettes take
## over past ~430 m and the island itself is culled, so tall spires/stacks get
## their own two-tone silhouette prisms that only draw beyond that distance.
static func _far_lod(kit: Dictionary) -> void:
	var n: Node3D = kit["n"]
	var lod: Array = kit["lod"]
	if lod.is_empty() or Game.main == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in lod:
		var p: Vector3 = e[0]
		var rb: float = e[1]
		var h: float = e[2]
		var seg := 6
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var b0 := p + Vector3(cos(a0) * rb, -0.5, sin(a0) * rb)
			var b1 := p + Vector3(cos(a1) * rb, -0.5, sin(a1) * rb)
			var t0 := p + Vector3(cos(a0) * rb * 0.45, h, sin(a0) * rb * 0.45)
			var t1 := p + Vector3(cos(a1) * rb * 0.45, h, sin(a1) * rb * 0.45)
			for v in [[b0, 0.2], [t1, 1.0], [t0, 1.0], [b0, 0.2], [b1, 0.2], [t1, 1.0]]:
				st.set_color(Color(v[1], 0, 0))
				st.add_vertex(v[0])
	var mi := MeshInstance3D.new()
	mi.name = "LandmarkLOD"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = 445.0
	mi.visibility_range_begin_margin = 10.0
	mi.position = n.global_position
	mi.visible = false   # until main's silhouette material exists
	Game.main.add_child.call_deferred(mi)
	lods.append(mi)


## Open-sea landmark between islands (navigation beacons you can climb):
## kind "arch" | "teeth" | "stack". Built under `n` (a world root), centred on it.
static func sea_landmark(n: Node3D, kind: String, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var kit := {
		"b": GfxMesh.begin(),
		"body": StaticBody3D.new(),
		"rng": rng,
		"rock": [Color("b39a7c"), Color("9a93a6"), Color("a8927a")][seed_v % 3],
		"cap": Color("62b24a"),
		"block": [],
		"n": n,
		"lod": [],
		"flags": true,   # summit pennants: a reward vista and a wind gauge
	}
	var body: StaticBody3D = kit["body"]
	body.name = "SeaLandmark"
	body.set_meta("grassy", false)
	var a := rng.randf() * TAU
	match kind:
		"arch":
			# _arch spans from radius r-1 to r+17 along `a`: centre it on n
			_arch(kit, a, -8.0)
		"teeth":
			var side := Vector3(-sin(a), 0, cos(a))
			_spire(kit, side * 5.0, rng.randf_range(20.0, 28.0), 4.4)
			_spire(kit, -side * 5.0, rng.randf_range(15.0, 20.0), 3.8)
			_stack(kit, a, 13.0, 5.0, 2.8, false)
		_:
			_stack(kit, a, 0.0, rng.randf_range(16.0, 22.0), 5.5, true)
			_stack(kit, a + 0.8, 11.0, 6.0, 3.0, false)
	var mi := MeshInstance3D.new()
	mi.mesh = GfxMesh.commit(kit["b"])
	mi.material_override = rock_mat()
	body.add_child(mi)
	n.add_child(body)
	_far_lod(kit)


## The central treasure pillar of a small island as a natural rock spire
## (flat top exactly at top_y, convex tier colliders). Own mesh + body.
static func rock_pillar(n: Node3D, top_y: float, col: Color, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var kit := {"b": GfxMesh.begin(), "body": StaticBody3D.new(), "rng": rng, "rock": col, "cap": col.lightened(0.1), "block": [], "n": n, "lod": []}
	var h := top_y - 0.5
	var tiers: Array = []
	var n_t := 3
	var rb := 3.3
	for t in n_t:
		var rt := rb - 0.3
		tiers.append([rb, rt, h / n_t, 0.0, 0.0])
		rb = rt
	_column(kit, Vector3(0, 0.5, 0), tiers)
	var mi := MeshInstance3D.new()
	mi.mesh = GfxMesh.commit(kit["b"])
	mi.material_override = rock_mat()
	var body: StaticBody3D = kit["body"]
	body.add_child(mi)
	n.add_child(body)


# ------------------------------------------------------------------ pieces

## A rough polygonal column of stacked tiers. tiers: [[rb, rt, h, dx, dz], ...]
## starting at `base` (y = bottom). Each tier is one convex collider; a narrower
## tier on top leaves a rest ledge. Returns the top centre.
static func _column(kit: Dictionary, base: Vector3, tiers: Array, cap_top: bool = true) -> Vector3:
	var rng: RandomNumberGenerator = kit["rng"]
	var b: Dictionary = kit["b"]
	var rock: Color = kit["rock"]
	var cap: Color = kit["cap"]
	cap.a = 0.0
	var sides := 9
	var jit := PackedFloat32Array()
	for i in sides:
		jit.append(rng.randf_range(0.82, 1.14))
	var c := base
	var spin := rng.randf() * TAU
	for t in tiers.size():
		var tr: Array = tiers[t]
		var rb: float = tr[0]
		var rt: float = tr[1]
		var h: float = tr[2]
		var c1 := c + Vector3(float(tr[3]), h, float(tr[4]))
		var col := rock.darkened(0.06 * (t % 2))
		col.a = 1.0
		var lo: Array[Vector3] = []
		var md: Array[Vector3] = []
		var hi: Array[Vector3] = []
		var cm := (c + c1) * 0.5
		for i in sides:
			var a := spin + TAU * i / sides
			var j: float = jit[i] * rng.randf_range(0.93, 1.07)
			var dv := Vector3(cos(a), 0, sin(a))
			lo.append(c + dv * rb * j)
			# bulging middle ring: rounded, weathered buttresses instead of a cone
			md.append(cm + dv * (rb + rt) * 0.5 * j * rng.randf_range(1.02, 1.14) + Vector3(0, rng.randf_range(-0.15, 0.15) * h, 0))
			hi.append(c1 + dv * rt * j)
		for i in sides:
			var k := (i + 1) % sides
			GfxMesh.tri(b, lo[i], md[k], md[i], col)
			GfxMesh.tri(b, lo[i], lo[k], md[k], col)
			GfxMesh.tri(b, md[i], hi[k], hi[i], col.lightened(0.03))
			GfxMesh.tri(b, md[i], md[k], hi[k], col.lightened(0.03))
		var last := t == tiers.size() - 1
		var cc := cap if (cap_top or not last) else col
		for i in sides:
			GfxMesh.tri(b, c1, hi[i], hi[(i + 1) % sides], cc)
		var pts := PackedVector3Array()
		pts.append_array(lo)
		pts.append_array(md)
		pts.append_array(hi)
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		sh.points = pts
		cs.shape = sh
		(kit["body"] as StaticBody3D).add_child(cs)
		c = c1
	kit["b"] = b
	return c


## Sea stack: 3-4 tiers stepping in, a grassy crown and a wind-swept tree.
static func _stack(kit: Dictionary, a: float, dist: float, h: float, rad: float, tree: bool) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var base := Vector3(cos(a) * dist, -4.0, sin(a) * dist)
	var n := 3 if h < 12.0 else 4
	var tiers: Array = []
	var rb := rad * 1.15
	var total := h + 4.0
	for t in n:
		var th := total / n * (1.25 if t == 0 else 0.92)
		var rt := rb * rng.randf_range(0.86, 0.94)
		tiers.append([rb, rt, th, rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)])
		rb = rt * rng.randf_range(0.72, 0.84)   # ledge to rest on
	var top := _column(kit, base, tiers)
	(kit["lod"] as Array).append([Vector3(base.x, 0, base.z), rad, top.y + (3.0 if tree else 0.0)])
	if kit.get("flags", false) and h > 12.0:
		Toon.wind_flag(kit["n"], top + Vector3(0.6, 0, 0.4), 3.2, Color("e0453a"))
	if tree:
		_windtree(kit, top, rng.randf_range(3.2, 4.4), a)
	(kit["block"] as Array).append(Vector3(base.x, base.z, rad * 1.3))


## Tall thin spire with small ledges all the way up.
static func _spire(kit: Dictionary, at: Vector3, h: float, rad: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var n := int(clampf(h / 5.0, 3.0, 8.0))
	var tiers: Array = []
	var rb := rad
	var total := h + 4.0
	for t in n:
		var th := total / n
		var rt := rb * rng.randf_range(0.84, 0.92)
		if t == n - 1:
			rt = rb * 0.35   # pointed tip
		tiers.append([rb, rt, th, rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35)])
		rb = maxf(rt * rng.randf_range(0.8, 0.9), 0.8)
	_column(kit, Vector3(at.x, -4.0, at.z), tiers)
	(kit["lod"] as Array).append([Vector3(at.x, 0, at.z), rad, h])
	(kit["block"] as Array).append(Vector3(at.x, at.z, rad * 1.3))


## Natural stone arch from the beach out into the sea; walkable over the top.
static func _arch(kit: Dictionary, a: float, r: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-dir.z, 0, dir.x)
	var p1 := dir * (r - 1.0)
	var p2 := dir * (r + 17.0)
	var leg_h := 7.5
	_column(kit, p1 + Vector3(0, -4.0, 0), [[4.4, 3.6, 4.0 + leg_h * 0.5, 0, 0], [3.4, 3.0, leg_h * 0.5, 0, 0]], false)
	_column(kit, p2 + Vector3(0, -4.0, 0), [[4.8, 3.8, 4.0 + leg_h * 0.5, 0, 0], [3.6, 3.2, leg_h * 0.5, 0, 0]], false)
	var b: Dictionary = kit["b"]
	var rock: Color = kit["rock"]
	rock.a = 1.0
	var cap: Color = kit["cap"]
	cap.a = 0.0
	var mid := (p1 + p2) * 0.5
	var half := (p2 - p1).length() * 0.5
	var rise := 4.5
	var segs := 9
	var prev := Vector3.ZERO
	for i in segs + 1:
		var t := float(i) / segs
		var ang := PI * (1.0 - t)
		var p := mid + dir * cos(ang) * half + Vector3(0, leg_h + 0.6 + sin(ang) * rise, 0)
		if i > 0:
			var d := p - prev
			var x := d.normalized()
			var y := x.cross(side).normalized() * -1.0
			if y.y < 0.0:
				y = -y
			var bs := Basis(x, y, x.cross(y))
			var cen := (p + prev) * 0.5
			var thick := 2.6 + (1.0 - sin(ang)) * 1.6
			var sz := Vector3(d.length() + 0.5, thick, 4.2 + rng.randf_range(-0.3, 0.3))
			GfxMesh.add(b, Toon.box_mesh(sz), Transform3D(bs, cen - y * (thick * 0.5 - 0.3)), rock.darkened(0.05 * (i % 2)))
			GfxMesh.add(b, Toon.box_mesh(Vector3(sz.x + 0.1, 0.3, sz.z - 0.6)), Transform3D(bs, cen + y * 0.35), cap)
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(sz.x, thick, sz.z)
			cs.shape = sh
			cs.transform = Transform3D(bs, cen - y * (thick * 0.5 - 0.5))
			(kit["body"] as StaticBody3D).add_child(cs)
		prev = p
	kit["b"] = b
	_windtree(kit, mid + Vector3(0, leg_h + rise + 0.8, 0) + side * 1.0, 3.0, a)
	(kit["n"] as Node3D).set_meta("arch_top", [mid + Vector3(0, leg_h + rise + 1.2, 0), dir])
	(kit["block"] as Array).append(Vector3(p1.x, p1.z, 5.0))


## A cliff plateau on one side of the island: lower terrace, upper crag, a
## stair of stepping ledges up the inland face, optional waterfall seaward.
static func _plateau(kit: Dictionary, a: float, r: float, g: float, falls: bool) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-dir.z, 0, dir.x)
	var R := clampf(r * 0.42, 8.5, 11.0)
	var c := dir * maxf(r - 2.0, R * 1.45 + 8.0)
	var h1 := g + 5.0
	var h2 := 5.5
	var top := _column(kit, c + Vector3(0, -4.0, 0), [[R + 1.2, R, h1 + 4.0, 0, 0], [R * 0.62, R * 0.52, h2, dir.x * 2.0, dir.z * 2.0]])
	# stepping ledges spiralling up the inland face (1.1 m risers)
	var b: Dictionary = kit["b"]
	var rock: Color = kit["rock"]
	var cap: Color = kit["cap"]
	cap.a = 0.0
	var steps1 := int(ceil((h1 - g) / 1.1))
	for k in steps1:
		var ang := a + PI + (k - steps1 * 0.5) * 0.16
		var p := c + Vector3(cos(ang), 0, sin(ang)) * (R + 0.9)
		var ty := g + 1.1 * (k + 1) - 0.05
		_step(kit, p, ty, ang)
	var t2 := Vector3(top.x, h1, top.z)
	var steps2 := int(ceil(h2 / 1.1))
	for k in steps2:
		var ang := a + PI * 0.55 + k * 0.22
		var p := t2 + Vector3(cos(ang), 0, sin(ang)) * (R * 0.6 + 0.8)
		_step(kit, Vector3(p.x, 0, p.z), h1 + 1.1 * (k + 1) - 0.05, ang)
	# a lone wind-bent tree and a boulder on the upper crag
	_windtree(kit, top + side * 1.5, rng.randf_range(3.4, 4.2), a)
	if falls:
		_waterfall(kit, top + dir * (R * 0.5 - 0.4), dir, top.y + 0.05)
	(kit["block"] as Array).append(Vector3(c.x, c.z, R + 2.5))
	(kit["lod"] as Array).append([Vector3(c.x, 0, c.z), R + 1.0, h1 + h2 * 0.6])
	kit["b"] = b


static func _step(kit: Dictionary, p: Vector3, top_y: float, ang: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var b: Dictionary = kit["b"]
	var rock: Color = kit["rock"]
	rock.a = 1.0
	var cap: Color = kit["cap"]
	cap.a = 0.0
	var h := top_y - 0.5
	var sz := Vector3(2.0 + rng.randf_range(0.0, 0.5), h + 0.5, 1.9)
	var bs := Basis(Vector3.UP, -ang)
	GfxMesh.add(b, Toon.box_mesh(sz), Transform3D(bs, Vector3(p.x, top_y - sz.y * 0.5, p.z)), rock.lightened(0.05))
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	cs.transform = Transform3D(bs, Vector3(p.x, top_y - sz.y * 0.5, p.z))
	(kit["body"] as StaticBody3D).add_child(cs)
	kit["b"] = b


## Wind-swept broadleaf: bent trunk, lopsided canopy of chunky puffs.
static func _windtree(kit: Dictionary, at: Vector3, h: float, lean_a: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var b: Dictionary = kit["b"]
	var lean := Vector3(cos(lean_a), 0, sin(lean_a))
	var bark := Color("7a5236")
	bark.a = 0.0
	var p0 := at
	var p1 := at + Vector3(0, h * 0.55, 0) + lean * h * 0.18
	var p2 := at + Vector3(0, h * 0.9, 0) + lean * h * 0.5
	for seg in [[p0, p1, 0.32], [p1, p2, 0.22]]:
		var a0: Vector3 = seg[0]
		var a1: Vector3 = seg[1]
		var d := a1 - a0
		var y := d.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		GfxMesh.add(b, Toon.cyl_mesh(float(seg[2]) * 0.75, float(seg[2]), d.length() * 1.05, 7), Transform3D(Basis(x, y, x.cross(y)), (a0 + a1) * 0.5), bark)
	var leaf := Color("4fae4a").lerp(Color("6cc35a"), rng.randf())
	leaf.a = 0.0
	var puffs := [[p2 + Vector3(0, 0.4, 0), 1.5], [p2 + lean * 1.2 + Vector3(0, 0.1, 0), 1.2], [p2 - lean * 0.8 + Vector3(0, 0.5, 0), 1.05], [p1 + lean * 0.6 + Vector3(0, 0.6, 0), 0.9]]
	for i in puffs.size():
		var pr: Array = puffs[i]
		var rr: float = pr[1] * h / 3.6
		var col := leaf.darkened(0.08) if i % 2 == 1 else leaf
		GfxMesh.add(b, Toon.sphere_mesh(1.0, -1.0, 9, 5), Transform3D(Basis.from_scale(Vector3(rr * 1.25, rr * 0.8, rr * 1.15)), pr[0]), col)
	kit["b"] = b


## Beach dressing on the flat sand rim (y = 1): a tide pool ringed with
## stones, a bleached driftwood log, shells and starfish. Baked, no colliders
## except the log.
static func _beach(kit: Dictionary, r: float, a0: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var b: Dictionary = kit["b"]
	var stone := Color("a59ea8")
	stone.a = 1.0
	# tide pool, opposite-ish the main landmark
	var ap := a0 + PI + rng.randf_range(-0.5, 0.5)
	var cs_seed: int = kit.get("coast", -1)
	var rr := func(a: float, d: float) -> float: return (r * Toon.coast(cs_seed, a) if cs_seed >= 0 else r) - d
	var pc := Vector3(cos(ap) * rr.call(ap, 1.4), 1.0, sin(ap) * rr.call(ap, 1.4))
	(kit["n"] as Node3D).set_meta("pool", pc)
	var pool := Color("5fd0d8")
	pool.a = 0.0
	GfxMesh.add(b, Toon.cyl_mesh(1.25, 1.25, 0.06, 12), GfxMesh.xf(pc + Vector3(0, 0.02, 0)), pool)
	GfxMesh.add(b, Toon.cyl_mesh(0.55, 0.55, 0.07, 10), GfxMesh.xf(pc + Vector3(0.3, 0.03, -0.2)), Color("8fe6e4", 0.0))
	for k in 7:
		var a := k * TAU / 7.0 + rng.randf()
		var sc := rng.randf_range(0.3, 0.5)
		GfxMesh.add(b, Toon.sphere_mesh(1.0, 1.2, 6, 3), GfxMesh.xf(pc + Vector3(cos(a) * 1.45, 0.05, sin(a) * 1.45), Vector3(0, rng.randf() * 360.0, 0), Vector3(sc * 1.3, sc, sc)), stone.darkened(0.06 * (k % 2)))
	# a starfish in the pool
	_starfish(b, pc + Vector3(-0.35, 0.07, 0.2), 0.28, Color("ff7a4d", 0.0), rng.randf() * TAU)
	# driftwood log along the shore
	var al := ap + rng.randf_range(1.2, 2.0)
	var lc := Vector3(cos(al) * rr.call(al, 1.5), 1.25, sin(al) * rr.call(al, 1.5))
	var tang := Vector3(-sin(al), 0, cos(al))
	var wood := Color("c9b79c")
	wood.a = 1.0
	var log_basis := Basis.looking_at(tang, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	GfxMesh.add(b, Toon.cyl_mesh(0.26, 0.32, 3.2, 8), Transform3D(log_basis, lc), wood)
	GfxMesh.add(b, Toon.cyl_mesh(0.07, 0.1, 0.9, 5), Transform3D(Basis(Vector3.UP, al) * Basis(Vector3.FORWARD, 0.9), lc + tang * 0.8 + Vector3(0, 0.3, 0)), wood.darkened(0.1))
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.3
	sh.height = 3.2
	cs.shape = sh
	cs.transform = Transform3D(log_basis, lc)
	(kit["body"] as StaticBody3D).add_child(cs)
	# shells and starfish scattered on the rim
	for k in 6:
		var a := rng.randf() * TAU
		var dd: float = rr.call(a, rng.randf_range(0.4, 2.6))
		var p := Vector3(cos(a) * dd, 1.02, sin(a) * dd)
		if k % 3 == 0:
			_starfish(b, p, rng.randf_range(0.18, 0.26), [Color("ff7a4d", 0.0), Color("ffb347", 0.0), Color("e0453a", 0.0)][k % 3], rng.randf() * TAU)
		else:
			GfxMesh.add(b, Toon.sphere_mesh(0.14, 0.12, 6, 3), GfxMesh.xf(p, Vector3(0, rng.randf() * 360.0, 0), Vector3(1.0, 1.0, 1.3)), [Color("fff0e6", 0.0), Color("ffc8d6", 0.0)][k % 2])
	kit["b"] = b


static func _starfish(b: Dictionary, p: Vector3, size: float, col: Color, rot: float) -> void:
	for i in 5:
		var a := rot + i * TAU / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		var sd := Vector3(-d.z, 0, d.x) * size * 0.32
		var up := Vector3(0, 0.035, 0)
		GfxMesh.tri(b, p + up * 1.5, p + d * size + up * 0.3, p + sd + up, col)
		GfxMesh.tri(b, p + up * 1.5, p - sd + up, p + d * size + up * 0.3, col)


## A couple of wind-bent broadleaf trees among the palms (with trunk colliders).
static func _grove(kit: Dictionary, r: float, g: float, a0: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var blocks: Array = kit["block"]
	var placed := 0
	var tries := 0
	while placed < 2 and tries < 30:
		tries += 1
		var a := rng.randf() * TAU
		var d := rng.randf_range(8.5, r - 7.5)
		var p := Vector3(cos(a) * d, g, sin(a) * d)
		if blocks.any(func(bl: Vector3) -> bool: return Vector2(p.x - bl.x, p.z - bl.y).length() < bl.z + 2.0):
			continue
		_windtree(kit, p, rng.randf_range(3.6, 4.8), a0 + rng.randf_range(-0.4, 0.4))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.35
		sh.height = 3.0
		cs.shape = sh
		cs.position = p + Vector3(0, 1.5, 0)
		(kit["body"] as StaticBody3D).add_child(cs)
		blocks.append(Vector3(p.x, p.z, 2.5))
		placed += 1


## One or two gentle grassy knolls so island tops aren't billiard-table flat.
## Smooth convex domes (walkable), grass terrain material, scatter on top.
static func _knolls(kit: Dictionary, r: float, g: float, grass: Color) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var blocks: Array = kit["block"]
	var n: Node3D = kit["n"]
	var made := 0
	var tries := 0
	while made < 2 and tries < 20:
		tries += 1
		var a := rng.randf() * TAU
		var d := rng.randf_range(9.0, r - 9.0)
		var rad := rng.randf_range(3.5, 5.5)
		var p := Vector2(cos(a), sin(a)) * d
		if blocks.any(func(bl: Vector3) -> bool: return p.distance_to(Vector2(bl.x, bl.y)) < bl.z + rad + 1.0):
			continue
		var hgt := rng.randf_range(0.9, 1.6)
		var mesh := Toon.sphere_mesh(rad, hgt * 2.0, 18, 6)
		var body := StaticBody3D.new()
		body.position = Vector3(p.x, g - hgt * 0.15, p.y)
		body.scale = Vector3.ONE
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = Toon.terrain_mat(grass, 0)
		body.add_child(mi)
		var cs := CollisionShape3D.new()
		cs.shape = GfxMesh.convex(mesh)
		body.add_child(cs)
		n.add_child(body)
		blocks.append(Vector3(p.x, p.y, rad))
		made += 1


## Two or three dense wildflower meadows (one MultiMesh, 1 draw call).
static func _meadow(kit: Dictionary, r: float, g: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var blocks: Array = kit["block"]
	var palettes := [[Color("fff6e8"), Color("ffd23f")], [Color("b9a3ff"), Color("ff8fb1")], [Color("ff7a4d"), Color("ffd23f")], [Color("9fd8ff"), Color("fff6e8")]]
	var xfs: Array = []
	var cols: Array = []
	for m in rng.randi_range(2, 3):
		var a := rng.randf() * TAU
		var d := rng.randf_range(8.0, r - 8.0)
		var c := Vector2(cos(a), sin(a)) * d
		if blocks.any(func(bl: Vector3) -> bool: return c.distance_to(Vector2(bl.x, bl.y)) < bl.z + 2.0):
			continue
		var pal: Array = palettes[rng.randi() % palettes.size()]
		for i in 42:
			var q := c + Vector2(rng.randfn(0.0, 1.6), rng.randfn(0.0, 1.6))
			if q.length() > r - 6.5:
				continue
			var sc := rng.randf_range(0.9, 1.5)
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.3), sc)), Vector3(q.x, g - 0.02, q.y)))
			cols.append(pal[i % 2])
	if xfs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Toon.flower_mesh()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_custom_data(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Toon.scatter_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 110.0
	(kit["n"] as Node3D).add_child(mi)


## Giant toadstools on the Mushroom Atoll, also baked in.
static func _mushrooms(kit: Dictionary, a: float, r: float, g: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var b: Dictionary = kit["b"]
	var stem := Color("f4efe2")
	stem.a = 0.0
	var caps := [Color("e0453a"), Color("ff8fd0"), Color("ffb347")]
	for k in 5:
		var ang := a + PI * 0.6 + k * 0.5
		var d := r * rng.randf_range(0.55, 0.8)
		var p := Vector3(cos(ang) * d, g, sin(ang) * d)
		var h := rng.randf_range(2.5, 5.0)
		var cr := h * 0.55
		GfxMesh.add(b, Toon.cyl_mesh(0.28 * h * 0.4, 0.4 * h * 0.4, h, 8), Transform3D(Basis(), p + Vector3(0, h * 0.5, 0)), stem)
		var cc: Color = caps[k % 3]
		cc.a = 0.3
		GfxMesh.add(b, Toon.sphere_mesh(cr, cr * 1.1, 12, 6), Transform3D(Basis(), p + Vector3(0, h, 0)), cc)
		for s in 4:
			var sa := s * TAU / 4.0 + k
			GfxMesh.add(b, Toon.sphere_mesh(cr * 0.16, -1.0, 6, 3), Transform3D(Basis(), p + Vector3(cos(sa) * cr * 0.62, h + cr * 0.34, sin(sa) * cr * 0.62)), Color(1, 1, 0.95, 0.3))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = cr * 0.95
		sh.height = 0.6
		cs.shape = sh
		cs.position = p + Vector3(0, h + 0.1, 0)
		(kit["body"] as StaticBody3D).add_child(cs)
		var cs2 := CollisionShape3D.new()
		var sh2 := CylinderShape3D.new()
		sh2.radius = 0.4
		sh2.height = h
		cs2.shape = sh2
		cs2.position = p + Vector3(0, h * 0.5, 0)
		(kit["body"] as StaticBody3D).add_child(cs2)
		(kit["block"] as Array).append(Vector3(p.x, p.z, cr + 0.5))
	kit["b"] = b


# ------------------------------------------------------------------ waterfall

## Toon waterfall: a scrolling ribbon over the cliff lip down to the sea, with
## a bobbing foam collar at the bottom. Own tiny mesh + shader (2 draw calls).
static func _waterfall(kit: Dictionary, lip: Vector3, dir: Vector3, top_y: float) -> void:
	var n: Node3D = kit["n"]
	n.set_meta("falls", [lip, dir])
	if _fall_mat == null:
		_fall_mat = ShaderMaterial.new()
		_fall_mat.shader = load("res://scripts/land_falls.gdshader")
	var side := Vector3(-dir.z, 0, dir.x)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv2(Vector2.ZERO)   # every vertex carries UV2 (mist puffs use it)
	var w := 2.2
	# path: over the lip, then down the cliff face bulging outward
	var path: Array[Vector3] = []
	var rows := 10
	var drop := top_y - 0.0
	for i in rows + 1:
		var t := float(i) / rows
		var out := 0.6 + sqrt(t) * 2.2
		path.append(lip + dir * out + Vector3(0, -drop * t, 0) + Vector3(0, 0.15 * (1.0 - t), 0))
	path.insert(0, lip - dir * 1.5 + Vector3(0, 0.05, 0))
	for i in path.size() - 1:
		var a: Vector3 = path[i]
		var c: Vector3 = path[i + 1]
		var v0 := float(i) / (path.size() - 1)
		var v1 := float(i + 1) / (path.size() - 1)
		var wa := w * (1.0 + v0 * 0.35)
		var wc := w * (1.0 + v1 * 0.35)
		var nrm := (c - a).cross(side).normalized()
		for q in [[a - side * wa, Vector2(0, v0)], [a + side * wa, Vector2(1, v0)], [c + side * wc, Vector2(1, v1)], [a - side * wa, Vector2(0, v0)], [c + side * wc, Vector2(1, v1)], [c - side * wc, Vector2(0, v1)]]:
			st.set_normal(-nrm)
			st.set_uv(q[1])
			st.add_vertex(q[0])
	# foam collar: puffs on the water at the foot (UV.y = 2 marks foam)
	var foot: Vector3 = path[path.size() - 1]
	var puff := Toon.sphere_mesh(1.0, 1.2, 8, 4)
	var arr: Array = GfxMesh.shape_arrays(puff)
	var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for k in 7:
		var ang := k * TAU / 7.0
		var off := foot + Vector3(cos(ang) * w * 1.3, 0.1, sin(ang) * w * 0.9) + dir * 0.6
		var s := 0.9 + 0.35 * (k % 3)
		for idx in pi:
			st.set_normal(pn[idx])
			st.set_uv(Vector2(float(k) / 7.0, 2.0))
			st.add_vertex(off + pv[idx] * s)
	# spray mist: puffs that billow up from the plunge pool (UV.y = 3, UV2.x = radius)
	var mist := Toon.sphere_mesh(1.0, -1.0, 8, 4)
	var marr: Array = GfxMesh.shape_arrays(mist)
	var mv: PackedVector3Array = marr[Mesh.ARRAY_VERTEX]
	var mn: PackedVector3Array = marr[Mesh.ARRAY_NORMAL]
	var mix_: PackedInt32Array = marr[Mesh.ARRAY_INDEX]
	for k in 6:
		var ang := k * TAU / 6.0 + 0.4
		var c := foot + Vector3(cos(ang) * w * 0.9, 0.4, sin(ang) * w * 0.6) + dir * 1.2
		var r0 := 0.9 + 0.3 * (k % 2)
		for idx in mix_:
			st.set_normal(mn[idx])
			st.set_uv(Vector2(float(k) / 6.0, 3.0))
			st.set_uv2(Vector2(r0, 0.0))
			st.add_vertex(c + mv[idx] * r0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _fall_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
