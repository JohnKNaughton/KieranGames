extends RefCounted
## BIOSLOP decor helpers (LEVELS-A) + SOGSWORTH (the leaky art-deco undersea city, M1 only).
##   const D = preload("res://scripts/bs_biome_city.gd")
## Generic batching (one draw call per batch, everything static):
##   var b := D.batch()                         start a batch
##   D.box(b, size, pos, col, rot_deg = 0)      D.cyl(b, top, bot, h, pos, col, rot_deg, seg)
##   D.ball(b, r, pos, col, scale)              D.ring(b, inner, outer, pos, col, rot_deg)
##   D.out(m, b, ink = true, name = "")         -> MeshInstance3D (toon vertex colour; ink hull optional)
##   D.glow_out(m, b, energy = 2.2)             -> MeshInstance3D (unshaded, HDR: blooms with the env glow)
##   D.alpha_out(m, b, a)                       -> transparent unshaded (water sheets, glass)
## Sogsworth pieces (fy = floor top y, h = hall height):
##   D.hall(m, x0, x1, fy, h, opts)             back wall with windows onto the sea, pilasters,
##                                              ceiling band, sunburst arches, chequered floor
##   D.neon(m, text, x, y, z, col, size)        glowing sign with a dark backing panel
##   D.fish_school(m, x, y, z, n, span)         a few slow fish (one scripted node, cheap)
##   D.whale(m, x0, x1, y, z)                   a big friendly whale silhouette drifting past
##   D.leak(m, x, top_y, bot_y, z)              a falling water sheet from a burst pipe
##   D.chandelier(gb, b, x, y, z)               adds to batches
##   D.statue(b, gb, x, fy, z)                  the Slop Baron, in brass, very pleased with himself

const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

const MARBLE := Color("d9ccb0")
const MARBLE_D := Color("b8a88a")
const BRASS := Color("d6a648")
const BRASS_D := Color("9a7230")
const TEAL := Color("1f6f72")
const TEAL_D := Color("164a52")
const INK := Color(0.1, 0.07, 0.13)
const SEA := Color("0b3a52")

static var _glow_mats := {}
static var _alpha_mats := {}


static func batch() -> Dictionary:
	return GM.begin()


static func box(b: Dictionary, s: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
	GM.add(b, Toon.box_mesh(s), GM.xf(pos, rot), col)


static func cyl(b: Dictionary, top: float, bot: float, h: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, seg: int = 12) -> void:
	GM.add(b, Toon.cyl_mesh(top, bot, h, seg), GM.xf(pos, rot), col)


static func ball(b: Dictionary, r: float, pos: Vector3, col: Color, sc: Vector3 = Vector3.ONE, seg: int = 10) -> void:
	GM.add(b, Toon.sphere_mesh(r, -1.0, seg, maxi(4, seg / 2)), GM.xf(pos, Vector3.ZERO, sc), col)


static func ring(b: Dictionary, inner: float, outer: float, pos: Vector3, col: Color, rot: Vector3 = Vector3(90, 0, 0)) -> void:
	GM.add(b, Toon.torus_mesh(inner, outer), GM.xf(pos, rot), col)


static func prism(b: Dictionary, s: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
	GM.add(b, Toon.prism_mesh(s), GM.xf(pos, rot), col)


static func out(m: Node3D, b: Dictionary, ink: bool = true, nm: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = GM.vmat(ink)
	if nm != "":
		mi.name = nm
	mi.set_meta("no_bake", true)
	m.add_child(mi)
	return mi


static func glow_mat(energy: float) -> StandardMaterial3D:
	var k := snappedf(energy, 0.1)
	if _glow_mats.has(k):
		return _glow_mats[k]
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.albedo_color = Color(k, k, k)
	_glow_mats[k] = mt
	return mt


static func glow_out(m: Node3D, b: Dictionary, energy: float = 2.2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = glow_mat(energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Glow"
	mi.set_meta("no_bake", true)
	m.add_child(mi)
	return mi


static func alpha_out(m: Node3D, b: Dictionary, a: float = 0.4) -> MeshInstance3D:
	var k := snappedf(a, 0.05)
	var mt: StandardMaterial3D = _alpha_mats.get(k)
	if mt == null:
		mt = StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(1.0, 1.0, 1.0, k)
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		_alpha_mats[k] = mt
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Alpha"
	mi.set_meta("no_bake", true)
	m.add_child(mi)
	return mi


# ------------------------------------------------------------------ Sogsworth

## The hall: back wall at z = -4.6 with tall windows onto the sea every `win_every` m,
## pilasters, a teal frieze, sunburst fans, a ceiling band and a chequered floor.
## opts: win_every (10), win_w (4.2), wall (Color), trim (Color), floor_a/floor_b, no_floor
static func hall(m: Node3D, x0: float, x1: float, fy: float, h: float, opts: Dictionary = {}) -> void:
	var b := batch()
	var gb := batch()
	var wall: Color = opts.get("wall", MARBLE)
	var trim: Color = opts.get("trim", BRASS)
	var every: float = float(opts.get("win_every", 10.0))
	var ww: float = float(opts.get("win_w", 4.2))
	var zw := -4.6
	var wy0 := fy + 2.6
	var wy1 := fy + h - 2.6
	# lower and upper wall bands
	box(b, Vector3(x1 - x0, wy0 - (fy - 1.0), 1.0), Vector3((x0 + x1) * 0.5, (wy0 + fy - 1.0) * 0.5, zw), wall.darkened(0.08))
	box(b, Vector3(x1 - x0, fy + h + 1.0 - wy1, 1.0), Vector3((x0 + x1) * 0.5, (wy1 + fy + h + 1.0) * 0.5, zw), wall)
	# the building goes on above the ceiling (so a high camera never peeks outside)
	box(b, Vector3(x1 - x0 + 0.2, 18.0, 7.0), Vector3((x0 + x1) * 0.5, fy + h + 1.6 + 9.0, -2.0), TEAL_D.darkened(0.35))
	var px2 := x0 + 3.0
	while px2 < x1 - 1.0:
		ring(b, 0.7, 1.0, Vector3(px2, fy + h + 4.6, 1.55), BRASS)
		ball(gb, 0.72, Vector3(px2, fy + h + 4.6, 1.5), Color("1f6f8a") * 0.8, Vector3(1, 1, 0.15))
		box(gb, Vector3(minf(5.0, x1 - px2), 0.14, 0.1), Vector3(px2 + 2.5, fy + h + 2.6, 1.56), Color("ffd27a") * 0.5)
		px2 += 6.0
	# brass skirting + teal frieze
	box(b, Vector3(x1 - x0, 0.35, 1.15), Vector3((x0 + x1) * 0.5, wy0 - 0.2, zw + 0.05), trim)
	box(b, Vector3(x1 - x0, 0.9, 1.2), Vector3((x0 + x1) * 0.5, wy1 + 0.9, zw + 0.1), TEAL)
	box(b, Vector3(x1 - x0, 0.18, 1.25), Vector3((x0 + x1) * 0.5, wy1 + 1.45, zw + 0.12), trim)
	box(b, Vector3(x1 - x0, 0.18, 1.25), Vector3((x0 + x1) * 0.5, wy1 + 0.35, zw + 0.12), trim)
	# piers between windows (+ windows)
	var x := x0
	var i := 0
	while x < x1:
		var wx0 := x + (every - ww) * 0.5
		var wx1 := wx0 + ww
		if wx1 > x1 - 0.5:
			box(b, Vector3(x1 - x, wy1 - wy0, 1.0), Vector3((x + x1) * 0.5, (wy0 + wy1) * 0.5, zw), wall)
			break
		box(b, Vector3(wx0 - x, wy1 - wy0, 1.0), Vector3((x + wx0) * 0.5, (wy0 + wy1) * 0.5, zw), wall)
		if x + every <= x1:
			box(b, Vector3(x + every - wx1, wy1 - wy0, 1.0), Vector3((wx1 + x + every) * 0.5, (wy0 + wy1) * 0.5, zw), wall)
		# brass window frame + mullions
		var wc := (wx0 + wx1) * 0.5
		box(b, Vector3(ww + 0.5, 0.3, 1.3), Vector3(wc, wy0, zw + 0.1), trim)
		box(b, Vector3(ww + 0.5, 0.3, 1.3), Vector3(wc, wy1, zw + 0.1), trim)
		box(b, Vector3(0.3, wy1 - wy0, 1.3), Vector3(wx0, (wy0 + wy1) * 0.5, zw + 0.1), trim)
		box(b, Vector3(0.3, wy1 - wy0, 1.3), Vector3(wx1, (wy0 + wy1) * 0.5, zw + 0.1), trim)
		box(b, Vector3(0.12, wy1 - wy0, 0.5), Vector3(wc, (wy0 + wy1) * 0.5, zw), trim.darkened(0.2))
		box(b, Vector3(ww, 0.12, 0.5), Vector3(wc, wy0 + (wy1 - wy0) * 0.62, zw), trim.darkened(0.2))
		# sunburst fan over the window (glow rays)
		for k in 7:
			var a := -60.0 + k * 20.0
			var r := deg_to_rad(a)
			box(gb, Vector3(0.12, 1.3, 0.1), Vector3(wc + sin(r) * 0.9, wy1 + 0.9 + cos(r) * 0.9 * 0.5, zw + 0.75), Color("ffd27a") * 0.9, Vector3(0, 0, -a))
		# pilaster in the pier middle
		var px := x + every
		if px < x1 - 0.5:
			box(b, Vector3(1.0, h + 1.0, 1.6), Vector3(px, fy + h * 0.5 - 0.5, zw + 0.3), TEAL_D)
			box(b, Vector3(1.3, 0.5, 1.9), Vector3(px, fy + 0.25, zw + 0.3), trim)
			box(b, Vector3(1.3, 0.6, 1.9), Vector3(px, fy + h - 0.3, zw + 0.3), trim)
			# ART (QA7 V-4): an unlit teal inlay, not a glowing tube (vertical cyan tubes read as lasers)
			box(b, Vector3(0.3, h - 2.0, 0.1), Vector3(px, fy + h * 0.5, zw + 1.12), Color("3a8a84"))
		x += every
		i += 1
	# ceiling band (behind the play plane so it never hangs over a hero)
	box(b, Vector3(x1 - x0, 1.6, 5.0), Vector3((x0 + x1) * 0.5, fy + h + 0.8, -2.4), TEAL_D)
	box(b, Vector3(x1 - x0, 0.3, 5.1), Vector3((x0 + x1) * 0.5, fy + h, -2.4), trim)
	# hanging lamps on the ceiling band
	var lx := x0 + 5.0
	while lx < x1 - 2.0:
		cyl(b, 0.04, 0.04, 1.2, Vector3(lx, fy + h - 0.6, -2.0), BRASS_D)
		# ART (QA7 V-4): a brass shade with a dim glow under it, not a glowing ball
		cyl(b, 0.12, 0.5, 0.45, Vector3(lx, fy + h - 1.3, -2.0), BRASS)
		cyl(gb, 0.3, 0.3, 0.06, Vector3(lx, fy + h - 1.55, -2.0), Color("ffe6a0") * 0.6)
		lx += 10.0
	# chequered floor tiles on top of the ground run (purely visual, 2 rows)
	if not bool(opts.get("no_floor", false)):
		var fa: Color = opts.get("floor_a", Color("efe6d2"))
		var fb: Color = opts.get("floor_b", Color("2a3438"))
		var tx := x0
		var ti := 0
		while tx < x1 - 0.1:
			var w := minf(2.0, x1 - tx)
			for row in 3:
				var zc := -3.0 + row * 2.0
				var c := fa if (ti + row) % 2 == 0 else fb
				box(b, Vector3(w, 0.06, 1.95), Vector3(tx + w * 0.5, fy + 0.02, zc), c)
			tx += 2.0
			ti += 1
	# ART: framed inset panels on the wainscot and the marble piers, grime at the foot
	var Art = load("res://scripts/bs_art.gd")
	var ab = Art.deco_wall(x0, x1, fy, wy0 - 0.4, zw + 0.5, wall.darkened(0.08), trim, int(x0 * 3.0))
	var qx := x0
	while qx < x1 - 0.5:
		var qa := qx + (every - ww) * 0.5
		var qb := qa + ww
		if qb > x1 - 0.5:
			break
		Art.inset_panel(ab, qx + 0.8, wy0 + 0.6, qa - 0.45, wy1 - 0.6, zw + 0.5, wall, trim)
		if qx + every <= x1:
			Art.inset_panel(ab, qb + 0.45, wy0 + 0.6, qx + every - 0.8, wy1 - 0.6, zw + 0.5, wall, trim)
		qx += every
	Art.into(b, ab)
	out(m, b, true, "Hall")
	glow_out(m, gb, 2.0)
	# the sea behind the windows: deep teal curtain far back, plus kelp
	var sb := batch()
	var kx := x0 + 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0 * 13.0)
	while kx < x1:
		var kh := rng.randf_range(5.0, 11.0)
		var kz := rng.randf_range(-14.0, -9.0)
		cyl(sb, 0.12, 0.3, kh, Vector3(kx, fy - 1.0 + kh * 0.5, kz), Color("2f7a4a").lerp(SEA, 0.35), Vector3(0, 0, rng.randf_range(-8, 8)), 6)
		ball(sb, 0.6, Vector3(kx, fy - 1.0 + kh * 0.75, kz + 0.2), Color("3f8a52").lerp(SEA, 0.35), Vector3(0.6, 1.8, 0.6), 6)
		kx += rng.randf_range(3.0, 7.0)
	out(m, sb, false, "SeaBehind")


static func neon(m: Node3D, text: String, x: float, y: float, z: float, col: Color, size: int = 96) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.012
	l.outline_size = 18
	l.modulate = Color(col.r * 2.0, col.g * 2.0, col.b * 2.0)
	l.outline_modulate = col.darkened(0.55)
	l.position = Vector3(x, y, z + 0.12)
	l.shaded = false
	l.double_sided = false
	m.add_child(l)
	# dark backing panel + glowing frame tube
	var w := float(text.length()) * float(size) * 0.012 * 0.62 + 1.0
	var hh := float(size) * 0.012 * 1.25
	var b := batch()
	box(b, Vector3(w, hh, 0.2), Vector3(x, y, z - 0.05), Color("1c1a28"))
	out(m, b, true, "NeonBack")
	var gb := batch()
	box(gb, Vector3(w + 0.1, 0.1, 0.1), Vector3(x, y + hh * 0.5, z + 0.08), col)
	box(gb, Vector3(w + 0.1, 0.1, 0.1), Vector3(x, y - hh * 0.5, z + 0.08), col)
	box(gb, Vector3(0.1, hh, 0.1), Vector3(x - w * 0.5, y, z + 0.08), col)
	box(gb, Vector3(0.1, hh, 0.1), Vector3(x + w * 0.5, y, z + 0.08), col)
	glow_out(m, gb, 2.4)
	return l


static func chandelier(b: Dictionary, gb: Dictionary, x: float, y: float, z: float) -> void:
	cyl(b, 0.05, 0.05, 2.0, Vector3(x, y + 1.0, z), BRASS_D)
	ring(b, 1.2, 1.45, Vector3(x, y, z), BRASS, Vector3.ZERO)
	ring(b, 0.6, 0.8, Vector3(x, y - 0.5, z), BRASS, Vector3.ZERO)
	for k in 8:
		var a := TAU * k / 8.0
		# ART (QA7 V-4): candle flames (small cones) and crystal drops, not glowing balls
		cyl(gb, 0.0, 0.08, 0.26, Vector3(x + cos(a) * 1.33, y + 0.22, z + sin(a) * 1.33), Color("fff0b8") * 0.8)
		cyl(b, 0.02, 0.06, 0.6, Vector3(x + cos(a) * 1.33, y - 0.35, z + sin(a) * 1.33), Color("bfe4ef"))
	cyl(b, 0.22, 0.0, 0.55, Vector3(x, y - 0.95, z), Color("bfe4ef"))


static func statue(b: Dictionary, gb: Dictionary, x: float, fy: float, z: float, s: float = 1.0) -> void:
	# a big brass Slop Baron on a plinth: top hat, monocle, giant moustache, arms wide
	box(b, Vector3(4.0, 1.6, 3.0) * s, Vector3(x, fy + 0.8 * s, z), MARBLE_D)
	box(b, Vector3(4.4, 0.3, 3.3) * s, Vector3(x, fy + 1.6 * s, z), BRASS_D)
	var by := fy + 1.75 * s
	ball(b, 1.5 * s, Vector3(x, by + 2.6 * s, z), BRASS, Vector3(1.0, 1.25, 0.9))     # tum
	cyl(b, 0.45 * s, 0.55 * s, 1.8 * s, Vector3(x - 0.6 * s, by + 0.9 * s, z), BRASS_D)
	cyl(b, 0.45 * s, 0.55 * s, 1.8 * s, Vector3(x + 0.6 * s, by + 0.9 * s, z), BRASS_D)
	ball(b, 1.0 * s, Vector3(x, by + 5.0 * s, z + 0.1), BRASS)                          # head
	cyl(b, 0.75 * s, 0.75 * s, 1.6 * s, Vector3(x, by + 6.7 * s, z), BRASS_D)           # top hat
	cyl(b, 1.2 * s, 1.2 * s, 0.15 * s, Vector3(x, by + 5.9 * s, z), BRASS_D)
	ball(b, 0.5 * s, Vector3(x - 0.65 * s, by + 4.65 * s, z + 0.85 * s), BRASS_D, Vector3(1.6, 0.45, 0.6))  # moustache
	ball(b, 0.5 * s, Vector3(x + 0.65 * s, by + 4.65 * s, z + 0.85 * s), BRASS_D, Vector3(1.6, 0.45, 0.6))
	ring(gb, 0.22 * s, 0.3 * s, Vector3(x + 0.38 * s, by + 5.2 * s, z + 0.95 * s), Color("bff4ff"))         # monocle
	for sx in [-1.0, 1.0]:
		cyl(b, 0.3 * s, 0.35 * s, 2.4 * s, Vector3(x + sx * 2.1 * s, by + 3.9 * s, z), BRASS, Vector3(0, 0, -sx * 55.0))
		ball(b, 0.42 * s, Vector3(x + sx * 3.1 * s, by + 4.7 * s, z), BRASS)
	# a slop puddle dribbling off his hat
	ball(gb, 0.5 * s, Vector3(x + 0.3 * s, by + 7.5 * s, z + 0.4), Color("9be33c") * 0.8, Vector3(1.6, 0.5, 1.2))


static func leak(m: Node3D, x: float, top_y: float, bot_y: float, z: float = -1.5, w: float = 1.4) -> void:
	var ab := batch()
	box(ab, Vector3(w, top_y - bot_y, 0.1), Vector3(x, (top_y + bot_y) * 0.5, z), Color("8fe0ff"))
	alpha_out(m, ab, 0.45)
	var b := batch()
	cyl(b, 0.45, 0.45, 2.4, Vector3(x, top_y + 0.2, z - 0.6), Color("7a8a8a"), Vector3(0, 0, 90))
	ring(b, 0.4, 0.62, Vector3(x + 0.3, top_y + 0.2, z - 0.6), BRASS, Vector3(0, 0, 90))
	box(b, Vector3(w * 2.0, 0.25, 1.4), Vector3(x, bot_y + 0.1, z), Color("bff4ff"))
	out(m, b, true, "Leak")
	var p := CPUParticles3D.new()
	p.amount = 10
	p.lifetime = 0.9
	p.position = Vector3(x, bot_y + 0.2, z + 0.3)
	p.direction = Vector3(0, 1, 0)
	p.spread = 50.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -9, 0)
	p.scale_amount_min = 0.15
	p.scale_amount_max = 0.3
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	p.material_override = Toon.flat(Color("dff6ff"))
	m.add_child(p)


static func fish_school(m: Node3D, x: float, y: float, z: float, n: int = 5, span: float = 20.0, col: Color = Color("ffb04a")) -> Node3D:
	var f := FishSchool.new()
	f.position = Vector3(x, y, z)
	f.n = n
	f.span = span
	f.col = col
	m.add_child(f)
	return f


static func whale(m: Node3D, x0: float, x1: float, y: float, z: float) -> Node3D:
	var w := Whale.new()
	w.x0 = x0
	w.x1 = x1
	w.position = Vector3(x0, y, z)
	m.add_child(w)
	return w


class FishSchool extends Node3D:
	const GMi = preload("res://scripts/gfx_mesh.gd")
	const TNi = preload("res://scripts/toon.gd")
	var n := 5
	var span := 20.0
	var col := Color("ffb04a")
	var t := 0.0
	var fish: Array = []
	var dir := 1.0

	func _ready() -> void:
		t = randf() * 20.0
		dir = 1.0 if randf() < 0.5 else -1.0
		var b := GMi.begin()
		GMi.add(b, TNi.sphere_mesh(0.5, -1.0, 8, 4), GMi.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.4, 0.8, 0.5)), col)
		GMi.add(b, TNi.prism_mesh(Vector3(0.7, 0.8, 0.15)), GMi.xf(Vector3(-0.85, 0, 0), Vector3(0, 0, 90)), col.darkened(0.2))
		GMi.add(b, TNi.sphere_mesh(0.1, -1.0, 6, 3), GMi.xf(Vector3(0.4, 0.12, 0.22)), Color(0.1, 0.07, 0.13))
		var mesh := GMi.commit(b)
		var mat := GMi.vmat(false)
		for i in n:
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var s := randf_range(0.6, 1.2)
			mi.scale = Vector3(s, s, s)
			add_child(mi)
			fish.append([mi, randf() * span, randf_range(-1.5, 1.5), randf() * TAU, randf_range(0.8, 1.4)])

	func _process(delta: float) -> void:
		t += delta
		for f in fish:
			var mi: MeshInstance3D = f[0]
			var u := fposmod(float(f[1]) + t * float(f[4]) * 1.3, span)
			var xx := u if dir > 0.0 else span - u
			mi.position = Vector3(xx - span * 0.5, float(f[2]) + sin(t * 1.7 + float(f[3])) * 0.4, 0)
			mi.rotation.y = 0.0 if dir > 0.0 else PI


class Whale extends Node3D:
	const GMi = preload("res://scripts/gfx_mesh.gd")
	const TNi = preload("res://scripts/toon.gd")
	var x0 := 0.0
	var x1 := 100.0
	var t := 0.0
	var tail: Node3D

	func _ready() -> void:
		var c := Color("2c5a78")
		var b := GMi.begin()
		GMi.add(b, TNi.sphere_mesh(3.0, -1.0, 14, 7), GMi.xf(Vector3.ZERO, Vector3.ZERO, Vector3(3.0, 1.0, 1.0)), c)
		GMi.add(b, TNi.sphere_mesh(2.6, -1.0, 12, 6), GMi.xf(Vector3(1.5, -0.9, 0), Vector3.ZERO, Vector3(2.8, 0.55, 0.95)), Color("b9c9cf"))
		GMi.add(b, TNi.sphere_mesh(0.35, -1.0, 8, 4), GMi.xf(Vector3(6.4, 0.5, 2.3)), Color(0.1, 0.07, 0.13))
		GMi.add(b, TNi.box_mesh(Vector3(2.4, 0.3, 1.2)), GMi.xf(Vector3(2.5, -1.8, 1.6), Vector3(0, 0, -30)), c)
		var mi := MeshInstance3D.new()
		mi.mesh = GMi.commit(b)
		mi.material_override = GMi.vmat(false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		tail = Node3D.new()
		tail.position = Vector3(-8.5, 0, 0)
		add_child(tail)
		var tb := GMi.begin()
		GMi.add(tb, TNi.box_mesh(Vector3(1.2, 4.5, 0.4)), GMi.xf(Vector3(-0.6, 0, 0)), c)
		var tmi := MeshInstance3D.new()
		tmi.mesh = GMi.commit(tb)
		tmi.material_override = GMi.vmat(false)
		tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tail.add_child(tmi)

	func _process(delta: float) -> void:
		t += delta
		position.x = x0 + fposmod(t * 2.2, x1 - x0 + 40.0) - 20.0
		position.y += sin(t * 0.6) * 0.004
		tail.rotation.z = sin(t * 1.6) * 0.35


# ================================================================== playground toys (recorded)
## Thin wrappers over PLAYGROUND's bs_play.gd that also record what was placed on the
## mission (m.surfs / m.toys / m.routes / m.items), so LEVELS-A's tests can check that
## every toy is reachable and every optional route rejoins the main path.
##   surfs:  [x0, x1, y, tag, dy]       standing tops (jump-throughs, movers, secrets)
##   toys:   {kind, x, y, ...}           bouncers / hang toys / air (entry point x, y)
##   routes: {name, x0, x1, y, secret}   optional high routes + secret jumps

const PlayAPI = preload("res://scripts/bs_play.gd")
const KitAPI = preload("res://scripts/bs_kit.gd")


static func t_plat(m: Node3D, x: float, y: float, w: float, st: Dictionary) -> Node3D:
	m.surfs.append([x, x + w, y, "plat", 0.0])
	return KitAPI.platform(m, x, y, w, st)


static func t_crumbler(m: Node3D, x: float, y: float, w: float, st: Dictionary) -> Node3D:
	m.surfs.append([x, x + w, y, "crumbler", 0.0])
	return _fade(PlayAPI.crumbler(m, x, y, w, st, 0.9, 3.0))


static func t_tipper(m: Node3D, x: float, y: float, w: float, st: Dictionary) -> Node3D:
	m.surfs.append([x, x + w, y, "tipper", 0.0])
	return _fade(PlayAPI.tipper(m, x, y, w, st))


static func t_conveyor(m: Node3D, x: float, y: float, w: float, st: Dictionary, speed: float) -> Node3D:
	m.surfs.append([x, x + w, y, "conveyor", 0.0])
	return PlayAPI.conveyor(m, x, y, w, st, speed)


static func t_slider(m: Node3D, x: float, y: float, w: float, st: Dictionary, dx: float, period: float = 4.0) -> Node3D:
	m.surfs.append([x, x + w + dx, y, "slider", 0.0])
	return PlayAPI.slider(m, x, y, w, st, dx, period)


## a brass elevator: rides from y up by dy
static func t_riser(m: Node3D, x: float, y: float, w: float, st: Dictionary, dy: float, period: float = 5.0) -> Node3D:
	m.surfs.append([x, x + w, y, "riser", dy])
	return _fade(PlayAPI.riser(m, x, y, w, st, dy, period))


static func t_spring(m: Node3D, x: float, y: float, height: float, st: Dictionary) -> Node3D:
	m.toys.append({"kind": "spring", "x": x, "y": y + 0.8, "h": height})
	return _fade(PlayAPI.spring(m, x, y, height, st))


static func t_goo(m: Node3D, x0: float, x1: float, y: float, st: Dictionary, height: float) -> Node3D:
	m.toys.append({"kind": "goo", "x": (x0 + x1) * 0.5, "x0": x0, "x1": x1, "y": y, "h": height})
	return _fade(PlayAPI.bounce_goo(m, x0, x1, y, st, height))


static func t_mushroom(m: Node3D, x: float, y: float, st: Dictionary, height: float, cap_w: float = 2.6, stem: float = 1.4) -> Node3D:
	m.toys.append({"kind": "mushroom", "x": x, "y": y + stem, "h": height})
	return _fade(PlayAPI.mushroom(m, x, y, st, height, cap_w, stem))


## anchor at (x, y_anchor); the bar hangs rope below it
static func t_swing(m: Node3D, x: float, y_anchor: float, rope: float, st: Dictionary) -> Node3D:
	m.toys.append({"kind": "swing", "x": x, "y": y_anchor - rope})
	return PlayAPI.swing_bar(m, x, y_anchor, rope, st)


static func t_zip(m: Node3D, a: Vector2, b: Vector2, st: Dictionary, pole_to: float) -> Node3D:
	m.toys.append({"kind": "zip", "x": a.x, "y": a.y, "x1": b.x, "y1": b.y})
	return PlayAPI.zipline(m, a, b, st, pole_to)


static func t_chain(m: Node3D, x: float, y_top: float, y_bottom: float, st: Dictionary, look: String = "chain") -> Node3D:
	m.toys.append({"kind": "chain", "x": x, "y": y_bottom, "y1": y_top})
	return PlayAPI.chain(m, x, y_top, y_bottom, st, look)


static func t_updraft(m: Node3D, x: float, y: float, w: float, h: float, st: Dictionary, lift: float = 60.0) -> Node3D:
	m.toys.append({"kind": "updraft", "x": x + w * 0.5, "x0": x, "x1": x + w, "y": y, "h": h + 1.0})
	return PlayAPI.updraft(m, x, y, w, h, st, lift)


static func t_wind(m: Node3D, rect: Rect2, force: Vector2, st: Dictionary) -> Node3D:
	return PlayAPI.wind(m, rect, force, st)


## a secret reward ledge for a tough optional jump (records its crate in m.items)
static func t_secret(m: Node3D, name: String, x: float, y: float, st: Dictionary, item: String) -> Array:
	m.surfs.append([x - 1.2, x + 1.2, y, "secret", 0.0])
	m.items.append([item, x, y])
	m.routes.append({"name": name, "x0": x - 1.2, "x1": x + 1.2, "y": y, "secret": true})
	return PlayAPI.secret(m, x, y, st, item)


## an optional high route between x0 and x1 (its last surface is at y, ends at x1)
static func t_route(m: Node3D, name: String, x0: float, x1: float, y: float) -> void:
	m.routes.append({"name": name, "x0": x0, "x1": x1, "y": y, "secret": false})


## a hidden grotto friend (GROTTO's bs_grotto.gd), if that file is there
static func t_grotto(m: Node3D, id: String, x: float, y: float, entrance: String, opts: Dictionary = {}) -> Node3D:
	if not ResourceLoader.exists("res://scripts/bs_grotto.gd"):
		return null
	var G = load("res://scripts/bs_grotto.gd")
	if G == null or not (G as Script).get_script_constant_map().has("FRIENDS"):
		return null
	if not (G.FRIENDS as Dictionary).has(id):
		return null
	var g: Node3D = G.place(m, id, x, y, entrance, opts)
	if g != null:
		m.grottos.append(g)
	return g


## Kit.backdrop adds a wide far "floor" plane that reaches z +10 (in front of the play plane).
## Under an offset backdrop (raised/lowered parent) that plane can cut across the gameplay
## and hide heroes below it, so keep it behind the play area (z <= -14) and inside x0-20..x1+20.
static func tame_backdrop_floor(off: Node3D, x0: float, x1: float) -> void:
	for c in off.get_children():
		var mi := c as MeshInstance3D
		if mi != null and mi.mesh is PlaneMesh:
			var pm := (mi.mesh as PlaneMesh).duplicate() as PlaneMesh
			pm.size = Vector2(x1 - x0 + 40.0, 200.0)
			mi.mesh = pm
			mi.position = Vector3((x0 + x1) * 0.5, mi.position.y, -114.0)


## foreground toys fade (camera) while they hide a hero
static func _fade(n: Node3D) -> Node3D:
	if n != null:
		n.add_to_group("bs_cam_fade")
	return n
