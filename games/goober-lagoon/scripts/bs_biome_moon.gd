extends RefCounted
## BIOSLOP moon-colony decor (LEVELS-C). Retro 1950s-futurist "Lunaville":
## glass domes, googie towers, rocket-shaped houses, a monorail, a diner, neon
## signs, a hanging Earth and a star field. All static helpers.
##   const Moon = preload("res://scripts/bs_biome_moon.gd")
##   var B := Moon.begin()                 # {"d": toon builder, "g": glow builder}
##   Moon.dome(B, x, y, z, r) ... (append pieces; nothing is drawn yet)
##   Moon.commit(m, B, "MoonDecor")        # 2 draw calls (toon + glow). Call AFTER Kit.finish.
##   Moon.earth(m) -> Node3D, Moon.stars(m, n) -> Node3D   (park them with follow())
##   Moon.follow(node, cam, k)             # keep a sky object hanging (k = 1: fixed in view)
## Shared by bs_biome_core.gd too (glow_mat, commit, stars, follow).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const WHITE := Color("eef0f2")
const CHROME := Color("c8ccd6")
const GLASS := Color("a8dcea")
const TEAL := Color("5ac8c0")
const PINK := Color("ff8ab4")
const CREAM := Color("f6e6c0")
const RED := Color("e8504a")
const NEON_P := Color("ff5ad0")
const NEON_C := Color("5af0ff")
const NEON_Y := Color("ffd23f")


static func begin() -> Dictionary:
	return {"d": GM.begin(), "g": GM.begin()}


static var _glow: Dictionary = {}

static func glow_mat(boost: float = 2.2) -> StandardMaterial3D:
	var key := str(boost)
	if _glow.has(key):
		return _glow[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = Color(boost, boost, boost)
	_glow[key] = m
	return m


static func commit(m: Node3D, B: Dictionary, nm: String) -> void:
	for k in ["d", "g"]:
		var b: Dictionary = B[k]
		if (b["v"] as PackedVector3Array).size() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = nm + ("_Glow" if k == "g" else "")
		mi.mesh = GM.commit(b)
		mi.material_override = glow_mat() if k == "g" else GM.vmat(true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.add_child(mi)
	B["d"] = GM.begin()
	B["g"] = GM.begin()


# ------------------------------------------------------------------ primitives

static func box(B: Dictionary, pos: Vector3, s: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, glow: bool = false) -> void:
	GM.add(B["g" if glow else "d"], Toon.box_mesh(s), GM.xf(pos, rot), col)


static func ball(B: Dictionary, pos: Vector3, r: float, col: Color, sc: Vector3 = Vector3.ONE, glow: bool = false) -> void:
	GM.add(B["g" if glow else "d"], Toon.sphere_mesh(r, -1.0, 14 if r > 1.0 else 10, 7 if r > 1.0 else 5), GM.xf(pos, Vector3.ZERO, sc), col)


static func cyl(B: Dictionary, pos: Vector3, top: float, bot: float, h: float, col: Color, rot: Vector3 = Vector3.ZERO, glow: bool = false, seg: int = 14) -> void:
	GM.add(B["g" if glow else "d"], Toon.cyl_mesh(top, bot, h, seg), GM.xf(pos, rot), col)


# ------------------------------------------------------------------ colony pieces

## A glass dome on a chrome ring, with a spire and a row of glowing portholes.
static func dome(B: Dictionary, x: float, y: float, z: float, r: float, tint: Color = GLASS) -> void:
	cyl(B, Vector3(x, y + 0.35, z), r * 1.04, r * 1.1, 0.7, CHROME, Vector3.ZERO, false, 24)
	GM.add(B["d"], Toon.sphere_mesh(r, -1.0, 24, 10), GM.xf(Vector3(x, y + 0.6, z), Vector3.ZERO, Vector3(1, 0.82, 1)), tint)
	for i in 3:   # ribs
		var a := -50.0 + i * 50.0
		GM.add(B["d"], Toon.torus_mesh(r * 0.98, r * 1.03), GM.xf(Vector3(x, y + 0.6, z), Vector3(90, 0, a), Vector3(1, 1, 0.82)), WHITE)
	cyl(B, Vector3(x, y + r * 0.82 + 1.4, z), 0.08, 0.25, 2.2, CHROME)
	ball(B, Vector3(x, y + r * 0.82 + 2.6, z), 0.3, RED, Vector3.ONE, true)
	var n := int(r * 1.2)
	for i in n:
		var a2 := PI * (0.15 + 0.7 * float(i) / maxf(1.0, float(n - 1)))
		box(B, Vector3(x - cos(a2) * r * 1.07, y + 0.4, z + sin(a2) * r * 1.07), Vector3(0.5, 0.18, 0.1), NEON_C, Vector3(0, rad_to_deg(a2) - 90.0, 0), true)


## A googie tower: tapering stem, flying-saucer deck, glow ring, antenna.
static func tower(B: Dictionary, x: float, y: float, z: float, h: float, col: Color = TEAL) -> void:
	cyl(B, Vector3(x, y + h * 0.5, z), 0.45, 1.0, h, WHITE, Vector3.ZERO, false, 10)
	for i in 3:
		var a := float(i) * 120.0
		box(B, Vector3(x + cos(deg_to_rad(a)) * 1.0, y + h * 0.18, z + sin(deg_to_rad(a)) * 1.0), Vector3(0.25, h * 0.36, 0.9), col, Vector3(0, -a, 0))
	cyl(B, Vector3(x, y + h, z), 2.6, 1.4, 0.7, col, Vector3.ZERO, false, 20)
	cyl(B, Vector3(x, y + h + 0.55, z), 1.2, 2.4, 0.5, WHITE, Vector3.ZERO, false, 20)
	GM.add(B["g"], Toon.torus_mesh(2.4, 2.62), GM.xf(Vector3(x, y + h + 0.05, z)), NEON_C)
	cyl(B, Vector3(x, y + h + 2.2, z), 0.05, 0.12, 3.0, CHROME)
	ball(B, Vector3(x, y + h + 3.8, z), 0.28, NEON_P, Vector3.ONE, true)


## A house shaped like a 1950s rocket: fins, portholes, a stubby nose.
static func rocket_house(B: Dictionary, x: float, y: float, z: float, s: float = 1.0, col: Color = RED) -> void:
	cyl(B, Vector3(x, y + 3.0 * s, z), 1.3 * s, 1.5 * s, 6.0 * s, WHITE, Vector3.ZERO, false, 16)
	cyl(B, Vector3(x, y + 7.0 * s, z), 0.05, 1.3 * s, 2.2 * s, col, Vector3.ZERO, false, 16)
	cyl(B, Vector3(x, y + 4.0 * s, z), 1.36 * s, 1.36 * s, 0.4 * s, col, Vector3.ZERO, false, 16)
	for i in 3:
		var a := float(i) * 120.0 + 90.0
		var r := 1.7 * s
		box(B, Vector3(x + cos(deg_to_rad(a)) * r, y + 1.2 * s, z + sin(deg_to_rad(a)) * r), Vector3(0.18 * s, 2.4 * s, 1.4 * s), col, Vector3(0, -a, -8))
	for j in 2:
		cyl(B, Vector3(x, y + (2.4 + j * 2.4) * s, z + 1.42 * s), 0.38 * s, 0.38 * s, 0.08, NEON_C, Vector3(90, 0, 0), true, 12)


## The elevated monorail: a beam on T-pylons from x0 to x1 at height y (top), depth z.
static func monorail(B: Dictionary, x0: float, x1: float, y: float, z: float, ground: float = 0.0) -> void:
	box(B, Vector3((x0 + x1) * 0.5, y - 0.3, z), Vector3(x1 - x0, 0.55, 0.9), Color("7c8294"))
	box(B, Vector3((x0 + x1) * 0.5, y + 0.0, z), Vector3(x1 - x0, 0.1, 0.5), PINK.darkened(0.3))
	var x := x0 + 4.0
	while x < x1 - 2.0:
		cyl(B, Vector3(x, (y + ground) * 0.5 - 0.4, z), 0.35, 0.55, y - ground - 0.8, Color("a8aebb"), Vector3.ZERO, false, 8)
		box(B, Vector3(x, y - 0.9, z), Vector3(1.8, 0.4, 1.0), TEAL)
		x += 14.0
	# ART: footings, collar bands, cap braces, hazard bands and beam rivets
	var Art = load("res://scripts/bs_art.gd")
	Art.into(B["d"], Art.monorail_detail(x0, x1, y, z, ground, Color("a8aebb"), Color("7c8294")))


## A bubble-nosed monorail car (decor), length L, sitting on a beam at y.
static func train(B: Dictionary, x: float, y: float, z: float, L: float = 9.0) -> void:
	box(B, Vector3(x, y + 1.1, z), Vector3(L - 2.0, 1.8, 1.6), WHITE)
	ball(B, Vector3(x + (L - 2.0) * 0.5, y + 1.1, z), 1.0, WHITE, Vector3(1.6, 0.9, 0.8))
	ball(B, Vector3(x - (L - 2.0) * 0.5, y + 1.1, z), 1.0, WHITE, Vector3(1.2, 0.9, 0.8))
	box(B, Vector3(x, y + 0.45, z), Vector3(L - 1.5, 0.35, 1.7), PINK)
	var n := int(L / 1.6)
	for i in n:
		box(B, Vector3(x - (L - 2.0) * 0.5 + 0.6 + i * 1.45, y + 1.4, z + 0.81), Vector3(0.9, 0.6, 0.05), NEON_C, Vector3.ZERO, true)
	box(B, Vector3(x + (L - 2.0) * 0.5 + 1.4, y + 1.0, z + 0.2), Vector3(0.1, 0.25, 0.5), NEON_C, Vector3.ZERO, true)


## Lumpy moon rocks + crater rims across a strip (background dressing).
static func rubble(B: Dictionary, x0: float, x1: float, y: float, z0: float, z1: float, seed_v: int, col: Color = Color("9a968c")) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var x := x0
	while x < x1:
		var z := rng.randf_range(z0, z1)
		if rng.randf() < 0.45:
			var r := rng.randf_range(1.2, 3.2)
			GM.add(B["d"], Toon.cyl_mesh(r, r * 1.2, 0.35, 16), GM.xf(Vector3(x, y + 0.1, z)), col.darkened(0.08))
			GM.add(B["d"], Toon.cyl_mesh(r * 0.75, r * 0.8, 0.37, 16), GM.xf(Vector3(x, y + 0.12, z)), col.darkened(0.25))
		else:
			var r2 := rng.randf_range(0.4, 1.3)
			ball(B, Vector3(x, y + r2 * 0.3, z), r2, col.lerp(Color("7a766c"), rng.randf()), Vector3(1.3, 0.7, 1.0))
		x += rng.randf_range(3.0, 8.0)


## neon(): a neon sign: dark board, glowing frame, text via Label3D.
static func neon(m: Node3D, B: Dictionary, text: String, x: float, y: float, z: float, col: Color = NEON_P, w: float = 0.0, posts: bool = true) -> Label3D:
	var ww := w if w > 0.0 else maxf(4.0, float(text.length()) * 0.62 + 1.2)
	# ART (QA7 V-5): a dark slab with bright top/bottom bars read as a ledge. Now a chunkier board in a
	# closed tube frame (all four sides, dimmer), with a slanted header cap and hanging wires when
	# there are no posts, so it reads as a sign and never as something to stand on.
	box(B, Vector3(x, y, z - 0.1), Vector3(ww, 1.8, 0.2), Color("2c2840"))
	var fc := col * 0.75
	for sy in [0.95, -0.95]:
		box(B, Vector3(x, y + sy, z), Vector3(ww + 0.16, 0.08, 0.08), fc, Vector3.ZERO, true)
	for sx in [-ww * 0.5 - 0.04, ww * 0.5 + 0.04]:
		box(B, Vector3(x + sx, y, z), Vector3(0.08, 1.98, 0.08), fc, Vector3.ZERO, true)
	box(B, Vector3(x, y + 1.18, z - 0.12), Vector3(ww * 0.4, 0.3, 0.16), Color("2c2840"), Vector3(0, 0, 0))
	if posts:
		for sx in [-ww * 0.4, ww * 0.4]:
			cyl(B, Vector3(x + sx, (y - 0.9) * 0.5, z - 0.2), 0.1, 0.1, maxf(0.2, y - 0.9), CHROME, Vector3.ZERO, false, 6)
	else:
		for sx in [-ww * 0.35, ww * 0.35]:
			cyl(B, Vector3(x + sx, y + 3.3, z - 0.15), 0.03, 0.03, 4.6, CHROME.darkened(0.3), Vector3.ZERO, false, 4)
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = 0.012
	l.outline_size = 14
	l.modulate = col.lerp(Color.WHITE, 0.35)
	l.outline_modulate = Color(0.08, 0.05, 0.12)
	l.position = Vector3(x, y, z + 0.06)
	l.shaded = false
	m.add_child(l)
	return l


## The Comet Diner: a chrome-banded diner car with a tail fin and a roof sign.
static func diner(m: Node3D, B: Dictionary, x: float, y: float, z: float, w: float = 18.0) -> void:
	box(B, Vector3(x, y + 2.0, z), Vector3(w, 4.0, 4.0), CREAM)
	box(B, Vector3(x, y + 2.6, z + 2.02), Vector3(w, 0.3, 0.06), RED)
	box(B, Vector3(x, y + 1.0, z + 2.02), Vector3(w, 0.4, 0.06), CHROME)
	cyl(B, Vector3(x + w * 0.5, y + 2.0, z), 2.0, 2.0, 4.0, CREAM, Vector3(90, 0, 0), false, 18)
	cyl(B, Vector3(x - w * 0.5, y + 2.0, z), 2.0, 2.0, 4.0, CREAM, Vector3(90, 0, 0), false, 18)
	box(B, Vector3(x - w * 0.5 + 1.0, y + 5.0, z), Vector3(0.3, 3.0, 2.4), RED, Vector3(0, 0, 18))
	var n := int(w / 2.4)
	for i in n:
		box(B, Vector3(x - w * 0.5 + 1.6 + i * 2.4, y + 3.3, z + 2.03), Vector3(1.6, 0.9, 0.05), Color("ffe6a0"), Vector3.ZERO, true)
	neon(m, B, "COMET DINER", x, y + 5.6, z + 0.5, NEON_P, 0.0, false)


## A giant golf ball, a tee and a flag (mini-golf dressing).
static func golf(B: Dictionary, x: float, y: float, z: float, s: float = 1.0) -> void:
	ball(B, Vector3(x, y + 1.3 * s, z), 1.2 * s, WHITE)
	for i in 6:
		var a := float(i) * 1.05
		ball(B, Vector3(x + cos(a) * 0.9 * s, y + 1.3 * s + sin(a) * 0.9 * s, z + 0.75 * s), 0.16 * s, Color("c8c8c8"), Vector3(1, 1, 0.3))
	cyl(B, Vector3(x, y + 0.08, z), 0.3 * s, 0.8 * s, 0.16, Color("ff6a3a"))


static func flag(B: Dictionary, x: float, y: float, z: float, col: Color = RED) -> void:
	cyl(B, Vector3(x, y + 1.6, z), 0.05, 0.05, 3.2, WHITE, Vector3.ZERO, false, 6)
	box(B, Vector3(x + 0.6, y + 2.8, z), Vector3(1.2, 0.75, 0.05), col)


## A pompous statue of the Moon Mayor (someone drew a slop moustache on it).
static func statue(B: Dictionary, x: float, y: float, z: float) -> void:
	box(B, Vector3(x, y + 0.8, z), Vector3(2.6, 1.6, 2.6), Color("b8b2a4"))
	var st := Color("c9c2a8")
	cyl(B, Vector3(x, y + 3.0, z), 0.7, 0.9, 2.8, st)
	ball(B, Vector3(x, y + 5.0, z), 0.8, st)
	cyl(B, Vector3(x, y + 6.1, z), 0.45, 0.55, 0.9, st)        # top hat
	cyl(B, Vector3(x, y + 5.65, z), 0.9, 0.9, 0.1, st)
	box(B, Vector3(x + 0.9, y + 4.0, z), Vector3(0.35, 1.8, 0.35), st, Vector3(0, 0, -50))  # waving arm
	box(B, Vector3(x, y + 4.75, z + 0.78), Vector3(0.9, 0.18, 0.1), Color("7dff4f"), Vector3(0, 0, 0), true)  # the moustache


## A radar dish on a stalk.
static func dish(B: Dictionary, x: float, y: float, z: float, s: float = 1.0) -> void:
	cyl(B, Vector3(x, y + 1.5 * s, z), 0.15 * s, 0.3 * s, 3.0 * s, CHROME, Vector3.ZERO, false, 8)
	GM.add(B["d"], Toon.sphere_mesh(1.6 * s, 1.0 * s, 16, 6), GM.xf(Vector3(x, y + 3.2 * s, z), Vector3(35, 0, -20)), WHITE)
	ball(B, Vector3(x, y + 3.6 * s, z + 0.4 * s), 0.18 * s, NEON_C, Vector3.ONE, true)


# ------------------------------------------------------------------ sky

## A big hanging Earth (separate node so it can follow the camera).
static func earth(m: Node3D, r: float = 9.0) -> Node3D:
	var n := Node3D.new()
	n.name = "Earth"
	m.add_child(n)
	var B := begin()
	GM.add(B["d"], Toon.sphere_mesh(r, -1.0, 32, 16), GM.xf(Vector3.ZERO), Color("3a7ae0"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in 9:   # continents: flattened blobs on the front face
		var a := rng.randf_range(-0.9, 0.9)
		var b := rng.randf_range(-0.8, 0.8)
		var d := Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b)).normalized()
		var rr := r * rng.randf_range(0.18, 0.34)
		var basis := Basis.looking_at(-d, Vector3.UP)
		GM.add(B["d"], Toon.sphere_mesh(rr, -1.0, 12, 6), Transform3D(basis.scaled(Vector3(1.0, 0.8, 0.12)), d * r * 0.99), Color("5ecf6a").lerp(Color("c8b46a"), rng.randf() * 0.4))
	for i in 7:   # cloud streaks
		var a2 := rng.randf_range(-0.7, 0.7)
		var b2 := rng.randf_range(-0.7, 0.7)
		var d2 := Vector3(sin(a2) * cos(b2), sin(b2), cos(a2) * cos(b2)).normalized()
		var basis2 := Basis.looking_at(-d2, Vector3.UP)
		GM.add(B["d"], Toon.sphere_mesh(r * 0.22, -1.0, 10, 5), Transform3D(basis2.scaled(Vector3(1.3, 0.3, 0.08)), d2 * r * 0.995), Color("f4f8ff"))
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(B["d"])
	mi.material_override = GM.vmat(false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	# a soft glowing atmosphere rim (behind)
	var halo := MeshInstance3D.new()
	halo.mesh = Toon.sphere_mesh(r * 1.035, -1.0, 24, 12)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.albedo_color = Color(0.55, 0.8, 1.25)
	hm.cull_mode = BaseMaterial3D.CULL_FRONT
	halo.material_override = hm
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(halo)
	n.rotation_degrees = Vector3(0, 0, 18)
	return n


## A star field (one MultiMesh) on a wide sheet; pair with follow(node, cam, 1.0).
static func stars(m: Node3D, n: int = 260, w: float = 220.0, h: float = 90.0, z: float = -150.0, seed_v: int = 77) -> Node3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Stars"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = Toon.box_mesh(Vector3(0.35, 0.35, 0.35))
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in n:
		var s := rng.randf_range(0.5, 1.8)
		var p := Vector3(rng.randf_range(-w * 0.5, w * 0.5), rng.randf_range(-h * 0.15, h), z + rng.randf_range(-10.0, 10.0))
		mm.set_instance_transform(i, Transform3D(Basis().rotated(Vector3(0, 0, 1), rng.randf() * PI).scaled(Vector3(s, s, s)), p))
		var c := Color(1.0, 1.0, 1.0).lerp(Color("ffe6a0") if rng.randf() < 0.5 else Color("a0d8ff"), rng.randf_range(0.0, 0.6))
		mm.set_instance_color(i, c)
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.8, 1.8, 1.8)
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(mmi)
	return mmi


## Keep a sky node hanging: x tracks the camera by k (1 = fixed on screen), plus an offset.
static func follow(node: Node3D, cam: Node, k: float, off: Vector3) -> void:
	if node == null or cam == null or not is_instance_valid(node):
		return
	var cx: float = float(cam.get("cx"))
	var cy: float = float(cam.get("cy"))
	node.position = Vector3(cx * k + off.x, cy * k * 0.6 + off.y, off.z)


# ================================================================== set-piece chasers
## A big goofy thing glued to the LEFT screen edge while the camera auto-scrolls the squad on.
## It never hurts anyone: the camera does the pushing (stragglers get the slingshot).
##   var c := Moon.chaser(m, "cheese" | "surge")   c.start()   c.stop()
## "cheese": the Great Lunar Cheese Wheel, rolling, with googly eyes and a flag stuck in it.
## "surge":  a towering wall of Slop with a dozen eyes and waving goo arms.
## Make it AFTER Kit.finish (its meshes must not be baked). It sits behind the play plane.
static func chaser(m: Node3D, kind: String) -> Node3D:
	var c := Chaser.new()
	c.kind = kind
	c.name = "Chaser_" + kind
	m.add_child(c)
	return c


class Chaser extends Node3D:
	const MoonS = preload("res://scripts/bs_biome_moon.gd")
	var kind := "cheese"
	var on := false
	var slide := 0.0
	var t := 0.0
	var puff_t := 0.0
	var spin: Node3D
	var arms: Array = []
	var main: Node

	func _ready() -> void:
		main = get_tree().get_first_node_in_group("bs_main")
		spin = Node3D.new()
		add_child(spin)
		var B := MoonS.begin()
		var B2 := MoonS.begin()
		if kind == "surge":
			_build_surge(B, B2)
		else:
			_build_cheese(B, B2)
		MoonS.commit(spin, B, "ChaserBody")
		MoonS.commit(self, B2, "ChaserStill")
		visible = false

	func _build_cheese(B: Dictionary, B2: Dictionary) -> void:
		var Y := Color("ffcf3a")
		MoonS.cyl(B, Vector3.ZERO, 7.0, 7.0, 3.2, Y, Vector3(90, 0, 0), false, 28)
		MoonS.cyl(B, Vector3(0, 0, 0.02), 7.05, 7.05, 1.0, Color("e8a828"), Vector3(90, 0, 0), false, 28)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for i in 14:
			var a := rng.randf() * TAU
			var r := rng.randf_range(1.0, 5.6)
			MoonS.cyl(B, Vector3(cos(a) * r, sin(a) * r, 1.62), 0.7, 0.7, 0.06, Color("d89a20"), Vector3(90, 0, 0), false, 10)
		MoonS.cyl(B, Vector3(0.4, 7.6, 0.0), 0.08, 0.08, 2.4, MoonS.CHROME, Vector3.ZERO, false, 6)
		MoonS.box(B, Vector3(1.1, 8.4, 0.0), Vector3(1.3, 0.8, 0.06), MoonS.RED)
		# the googly eyes and grin don't roll (they sit on the still layer in front)
		for ex in [-2.0, 2.0]:
			MoonS.ball(B2, Vector3(ex, 2.0, 1.9), 1.3, Color.WHITE)
			MoonS.ball(B2, Vector3(ex + 0.5, 2.0, 3.0), 0.55, Color("140a30"))
		MoonS.box(B2, Vector3(0.4, -1.6, 1.8), Vector3(4.0, 0.5, 0.3), Color("6a2a10"))

	func _build_surge(B: Dictionary, B2: Dictionary) -> void:
		var G := Color("8fd43a")
		var rng := RandomNumberGenerator.new()
		rng.seed = 909
		for i in 16:
			var y := float(i % 8) * 1.9 + 0.5
			var x := -2.0 + rng.randf_range(-1.4, 1.4) + (1.6 if i >= 8 else 0.0)
			MoonS.ball(B2, Vector3(x, y, -0.5 - float(i / 8) * 1.2), rng.randf_range(2.0, 2.8), G.darkened(rng.randf_range(0.0, 0.25)))
		for i in 9:
			var ey := 1.6 + float(i) * 1.6
			var ex := 0.8 + rng.randf_range(-0.6, 0.9)
			var er := rng.randf_range(0.45, 0.85)
			MoonS.ball(B2, Vector3(ex, ey, 1.4), er, Color.WHITE)
			MoonS.ball(B2, Vector3(ex + er * 0.45, ey, 1.4 + er * 0.8), er * 0.45, Color("1a0a20"))
		# waving goo arms (the spin node wobbles them)
		for k in 2:
			MoonS.cyl(B, Vector3(1.5, 0, 0), 0.6, 0.9, 6.0, G, Vector3(0, 0, -70 + k * 40), false, 10)
			MoonS.ball(B, Vector3(4.2, 1.2 + k * 1.4, 0), 1.0, G.lightened(0.15))

	func start() -> void:
		on = true
		visible = true

	func stop() -> void:
		on = false

	func _process(dt: float) -> void:
		t += dt
		slide = clampf(slide + (dt if on else -dt) * 0.8, 0.0, 1.0)
		visible = slide > 0.01
		if not visible or main == null:
			return
		var r: Rect2 = main.screen_rect()
		var m = get_parent()
		var gx := r.position.x
		var gy: float = m.ground_y(gx + 2.0) if m.has_method("ground_y") else 0.0
		if kind == "surge":
			position = Vector3(gx - 4.5 + slide * 3.5, gy - 0.5 + sin(t * 2.2) * 0.3, -2.2)
			spin.position = Vector3(1.0, 6.0, 0)
			spin.rotation.z = sin(t * 3.0) * 0.5
		else:
			position = Vector3(gx - 7.5 + slide * 4.5, gy + 7.0 + absf(sin(t * 3.0)) * 0.5, -2.6)
			spin.rotation.z = -t * 0.9
		puff_t -= dt
		if puff_t <= 0.0 and on and main.get("fx") != null:
			puff_t = 0.35
			main.fx.puff(Vector3(position.x + 5.0, gy + 0.3, -1.0), Color("d8d0b8") if kind == "cheese" else Color("b6ff6a"), 3)
