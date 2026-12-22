extends RefCounted
## BIOSLOP deep-sea decor (LEVELS-A, M2 "The Abyss Trench"). Static, batched.
##   const BT = preload("res://scripts/bs_biome_trench.gd")
##   BT.glow_coral(b, gb, x, y, z, s)        bioluminescent slop coral clump
##   BT.kelp(b, x, y, z, h)                  a kelp stalk
##   BT.spire(b, gb, x, y, z, h)             a rock spire with glowing barnacles (background)
##   BT.dock(b, gb, x0, x1, y)               the docking bay: walls, crane, hazard stripes, moon door
##   BT.ship_hull(b, gb, x0, x1, y0, y1)     the sunken cargo ship (back hull wall, ribs, deck, portholes)
##   BT.container(b, x, y, z, col)           a shipping container (Baron Slop Co.)
##   BT.jelly_ghost(gb, x, y, z, s, col)     a giant glowing background jellyfish
##   BT.bubbles(m)                           a few bubble streams that follow the camera
##   BT.light_shafts(m, x0, x1, y)           slanted light rays from far above

const D = preload("res://scripts/bs_biome_city.gd")

const ROCK := Color("2e2a44")
const ROCK_L := Color("454066")
const GLOW_A := Color("4fffd0")
const GLOW_B := Color("ff7ad9")
const GLOW_C := Color("8a7aff")
const STEEL := Color("5a6878")
const STEEL_D := Color("3a4452")
const HAZ := Color("ffd23f")
const RUST := Color("8a4a2a")


static func glow_coral(b: Dictionary, gb: Dictionary, x: float, y: float, z: float, s: float = 1.0, col: Color = GLOW_A) -> void:
	for i in 5:
		var a := -40.0 + i * 20.0
		var h := (1.2 + float((i * 7) % 3) * 0.5) * s
		var r := deg_to_rad(a)
		D.cyl(b, 0.07 * s, 0.16 * s, h, Vector3(x + sin(r) * h * 0.5, y + cos(r) * h * 0.5, z), ROCK_L.lerp(col, 0.25), Vector3(0, 0, -a), 6)
		# small, dim bulbs (QA: big bright balls on the play plane read as bullets)
		D.ball(gb, 0.11 * s, Vector3(x + sin(r) * h, y + cos(r) * h, z), col.darkened(0.45))


static func kelp(b: Dictionary, x: float, y: float, z: float, h: float) -> void:
	var seg := int(h / 1.5)
	for i in seg:
		var yy := y + i * 1.5 + 0.75
		D.cyl(b, 0.1, 0.14, 1.6, Vector3(x + sin(i * 0.9) * 0.3, yy, z), Color("2f6a5a"), Vector3(0, 0, sin(i * 0.9) * 12.0), 5)
		D.box(b, Vector3(0.9, 0.08, 0.35), Vector3(x + sin(i * 0.9) * 0.3 + 0.4, yy, z), Color("3f8a6a"), Vector3(0, 0, 25))


static func spire(b: Dictionary, gb: Dictionary, x: float, y: float, z: float, h: float, w: float = 2.0) -> void:
	D.cyl(b, w * 0.2, w, h, Vector3(x, y + h * 0.5, z), ROCK.lerp(ROCK_L, 0.4), Vector3(0, 0, sin(x) * 4.0), 7)
	for i in 3:
		D.ball(gb, 0.08 * w, Vector3(x + cos(x + i) * w * 0.4, y + h * (0.3 + i * 0.2), z + w * 0.5), (GLOW_A if i % 2 == 0 else GLOW_C).darkened(0.5))


static func dock(b: Dictionary, gb: Dictionary, x0: float, x1: float, y: float) -> void:
	var h := 12.0
	D.box(b, Vector3(x1 - x0, h + 2.0, 1.0), Vector3((x0 + x1) * 0.5, y + h * 0.5, -4.8), STEEL)
	# wall ribs + hazard stripes along the bottom
	var x := x0 + 2.0
	while x < x1:
		D.box(b, Vector3(0.7, h + 2.0, 1.4), Vector3(x, y + h * 0.5, -4.4), STEEL_D)
		x += 6.0
	var sx := x0
	var k := 0
	while sx < x1:
		D.box(b, Vector3(1.0, 0.6, 0.2), Vector3(sx + 0.5, y + 0.6, -4.2), HAZ if k % 2 == 0 else Color("1a1a22"), Vector3(0, 0, 0))
		sx += 1.0
		k += 1
	# ceiling girder + gantry crane with a hook
	D.box(b, Vector3(x1 - x0, 1.0, 6.0), Vector3((x0 + x1) * 0.5, y + h, -2.0), STEEL_D)
	D.box(b, Vector3(1.2, 1.4, 2.0), Vector3(x0 + 16.0, y + h - 1.2, -1.5), HAZ)
	D.cyl(b, 0.05, 0.05, 4.0, Vector3(x0 + 16.0, y + h - 3.9, -1.5), Color("222222"))
	D.box(b, Vector3(2.4, 1.4, 1.6), Vector3(x0 + 16.0, y + h - 6.5, -1.5), Color("c8323a"))   # a dangling crate
	# lamps
	var lx := x0 + 4.0
	while lx < x1:
		D.box(gb, Vector3(1.6, 0.25, 0.4), Vector3(lx, y + h - 0.7, -1.0), Color("fff4c8"))
		lx += 8.0
	# the moon door (an open pressure door onto the sea) at x1
	D.box(b, Vector3(1.2, h + 2.0, 6.0), Vector3(x1 + 0.6, y + h + 4.5, -0.8), STEEL_D)   # door slab hoisted up
	D.box(b, Vector3(1.5, 2.0, 7.0), Vector3(x1 + 0.6, y + h - 0.5, -0.8), HAZ)
	D.box(gb, Vector3(0.25, h - 1.0, 0.25), Vector3(x1 - 0.5, y + h * 0.5, 2.6), Color("ff5a5a"))
	D.box(gb, Vector3(0.25, h - 1.0, 0.25), Vector3(x1 - 0.5, y + h * 0.5, -3.8), Color("ff5a5a"))


static func ship_hull(b: Dictionary, gb: Dictionary, x0: float, x1: float, y0: float, y1: float) -> void:
	var hull := Color("6a3a2e")
	var cx := (x0 + x1) * 0.5
	# back hull plate and ribs (we see the inside of the hold)
	D.box(b, Vector3(x1 - x0, y1 - y0 + 2.0, 1.0), Vector3(cx, (y0 + y1) * 0.5, -4.8), hull.darkened(0.25))
	var x := x0 + 3.0
	while x < x1:
		D.box(b, Vector3(0.6, y1 - y0 + 2.0, 1.6), Vector3(x, (y0 + y1) * 0.5, -4.3), RUST)
		D.ring(b, 0.5, 0.75, Vector3(x + 3.0, y1 - 3.5, -4.25), Color("b07a2a"))
		# ART (QA7 V-4): unlit dark-glass portholes with a highlight (glowing orbs read as shots)
		D.ball(b, 0.5, Vector3(x + 3.0, y1 - 3.5, -4.35), Color("24506a"), Vector3(1, 1, 0.2))
		D.box(b, Vector3(0.28, 0.08, 0.05), Vector3(x + 2.85, y1 - 3.3, -4.22), Color("8ac8e0"), Vector3(0, 0, 35))
		x += 7.0
	# the deck (ceiling of the hold) + the hull's outside: a big rusty shell
	D.box(b, Vector3(x1 - x0 + 2.0, 1.4, 7.5), Vector3(cx, y1 + 0.7, -1.3), hull)
	D.box(b, Vector3(x1 - x0 + 2.0, 0.4, 7.6), Vector3(cx, y1 + 1.5, -1.3), RUST)
	# bridge tower on the deck
	D.box(b, Vector3(10.0, 8.0, 6.0), Vector3(x1 - 14.0, y1 + 5.5, -2.5), Color("d8d0c0").darkened(0.35))
	for i in 4:
		D.box(gb, Vector3(1.2, 0.9, 0.1), Vector3(x1 - 18.0 + i * 2.6, y1 + 7.0, 0.55), Color("ffd27a") * 0.8)
	D.cyl(b, 1.2, 1.4, 5.0, Vector3(x1 - 24.0, y1 + 4.0, -2.5), Color("c8323a"))     # funnel with a fez band
	D.cyl(b, 1.45, 1.45, 0.6, Vector3(x1 - 24.0, y1 + 5.5, -2.5), Color("1a1a22"))
	# bow and stern caps
	# (the bow sits BEHIND the play plane: QA2 found the old full-depth wedge covering heroes on
	# the sea floor, and it read as a flat placeholder, so it got plating, portholes and a name)
	var by := (y0 + y1) * 0.5 + 0.5
	D.prism(b, Vector3(10.0, y1 - y0 + 3.0, 2.4), Vector3(x1 + 4.0, by, -4.2), hull.darkened(0.1), Vector3(0, 0, -90))
	D.prism(b, Vector3(1.2, y1 - y0 + 1.6, 2.5), Vector3(x1 + 3.6, by, -4.15), RUST, Vector3(0, 0, -90))   # keel stripe
	for k in 3:   # plating seams (vertical straps, shorter toward the tip)
		var sx := x1 + 0.5 + k * 3.0
		var sh := 10.0 * (x1 + 10.25 - sx) / 12.5 * 0.8   # (the wedge narrows toward its tip)
		D.box(b, Vector3(0.25, sh, 0.12), Vector3(sx, by, -2.92), RUST)
	for k in 2:   # portholes
		var px := x1 + 1.8 + k * 3.0
		D.ring(b, 0.4, 0.6, Vector3(px, by + 1.6 - k * 0.4, -2.88), Color("b07a2a"))
		D.ball(b, 0.4, Vector3(px, by + 1.6 - k * 0.4, -2.95), Color("24506a"), Vector3(1, 1, 0.2))   # ART (QA7 V-4)
	# a little anchor hanging off the bow (ring + shank + arms)
	D.ring(b, 0.25, 0.4, Vector3(x1 + 2.0, by - 1.6, -2.85), Color("4a4a52"))
	D.box(b, Vector3(0.22, 1.8, 0.15), Vector3(x1 + 2.0, by - 2.7, -2.85), Color("4a4a52"))
	D.box(b, Vector3(1.4, 0.22, 0.15), Vector3(x1 + 2.0, by - 3.5, -2.85), Color("4a4a52"), Vector3(0, 0, 0))
	# hazard lamps strung along the hold
	var lx := x0 + 5.0
	while lx < x1:
		# ART (QA7 V-4): caged box lamps pushed back, not glowing balls
		D.box(b, Vector3(0.7, 0.12, 0.5), Vector3(lx, y1 - 0.45, -3.6), Color("3a3a40"))
		D.box(gb, Vector3(0.5, 0.22, 0.3), Vector3(lx, y1 - 0.62, -3.6), Color("ffe08a") * 0.6)
		lx += 9.0


static func container(b: Dictionary, x: float, y: float, z: float, col: Color, w: float = 6.0) -> void:
	D.box(b, Vector3(w, 2.6, 2.6), Vector3(x, y + 1.3, z), col)
	var i := 0.0
	while i < w - 0.2:
		D.box(b, Vector3(0.12, 2.5, 2.7), Vector3(x - w * 0.5 + 0.3 + i, y + 1.3, z), col.darkened(0.2))
		i += 0.6
	D.box(b, Vector3(w * 0.6, 0.6, 0.05), Vector3(x, y + 1.6, z + 1.33), Color("f4ead2"))


static func jelly_ghost(gb: Dictionary, x: float, y: float, z: float, s: float, col: Color) -> void:
	D.ball(gb, 2.0 * s, Vector3(x, y, z), col * 0.45, Vector3(1.0, 0.65, 1.0))
	for i in 5:
		D.cyl(gb, 0.05 * s, 0.12 * s, 5.0 * s, Vector3(x - 1.2 * s + i * 0.6 * s, y - 3.0 * s, z), col * 0.3, Vector3(0, 0, (i - 2) * 6.0), 4)


static func light_shafts(m: Node3D, x0: float, x1: float, y: float) -> void:
	var ab := D.batch()
	var x := x0
	var i := 0
	while x < x1:
		D.box(ab, Vector3(2.5 + (i % 3), 40.0, 0.1), Vector3(x, y, -12.0 - (i % 4) * 3.0), Color("9fe0ff"), Vector3(0, 0, 18))
		x += 9.0 + (i % 3) * 4.0
		i += 1
	D.alpha_out(m, ab, 0.06)


static func bubbles(m: Node3D) -> Node3D:
	var n := Bubbles.new()
	m.add_child(n)
	return n


class Bubbles extends Node3D:
	const TNi = preload("res://scripts/toon.gd")
	var ps: Array = []

	func _ready() -> void:
		for i in 3:
			var p := CPUParticles3D.new()
			p.amount = 14
			p.lifetime = 5.0
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(18.0, 0.5, 1.5)   # ART (QA7 V-4): stays behind z -4.5
			p.direction = Vector3(0, 1, 0)
			p.spread = 12.0
			p.gravity = Vector3(0, 1.2, 0)
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 2.0
			p.scale_amount_min = 0.06
			p.scale_amount_max = 0.22
			var sm := SphereMesh.new()
			sm.radius = 0.5
			sm.height = 1.0
			sm.radial_segments = 6
			sm.rings = 3
			p.mesh = sm
			p.material_override = TNi.flat(Color(0.75, 0.95, 1.0, 0.28))   # ART (QA7 V-4): fainter
			p.local_coords = false
			p.position = Vector3(-14.0 + i * 14.0, -10.0, -6.0 - i * 3.0)   # ART (QA7 V-4): pushed back
			add_child(p)
			ps.append(p)

	func _process(_d: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			global_position = Vector3(cam.global_position.x, cam.global_position.y - 2.0, 0)


# ------------------------------------------------------------------ LIGHTS OUT (set piece)
## A blackout stretch: a black veil behind the play plane fades in while the camera is
## between x0 and x1, so only lures, glow and the heroes (always lit, in front) read.
## The terrain stays lit too, so nothing you can stand on ever goes dark.
static func blackout(m: Node3D, x0: float, x1: float, y0: float, y1: float, dark: float = 0.82) -> Node3D:
	var b := Blackout.new()
	b.name = "Blackout"
	b.x0 = x0
	b.x1 = x1
	b.dark = dark
	m.add_child(b)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(x1 - x0 + 60.0, y1 - y0)
	mi.mesh = q
	mi.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -3.5)   # behind the glow corals (z -2.2..-3.2)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.0, 0.0, 0.02, 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_bake", true)
	b.add_child(mi)
	b.mat = mat
	# a few big drifting lure-lights so the dark has something to look at
	for i in 5:
		var l := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.22
		s.height = 0.44
		l.mesh = s
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = [GLOW_A, Color("fff27a"), GLOW_B][i % 3]
		lm.emission_enabled = true
		lm.emission = lm.albedo_color
		lm.emission_energy_multiplier = 2.0
		l.material_override = lm
		l.set_meta("no_bake", true)
		l.position = Vector3(x0 + (x1 - x0) * (0.12 + 0.19 * i), lerpf(y0, y1, 0.6 + 0.07 * (i % 3)), -1.7 - 0.3 * (i % 2))
		l.visible = false
		b.add_child(l)
		b.lures.append(l)
	return b


class Blackout extends Node3D:
	var x0 := 0.0
	var x1 := 0.0
	var dark := 0.82
	var mat: StandardMaterial3D
	var lures: Array = []
	var main: Node
	var a := 0.0
	var _t := 0.0

	func _ready() -> void:
		main = get_tree().get_first_node_in_group("bs_main")

	func _process(delta: float) -> void:
		_t += delta
		var cx := -1.0e9
		if main != null and main.has_method("screen_rect"):
			cx = (main.screen_rect() as Rect2).get_center().x
		var want := 0.0
		if cx > x0 and cx < x1:
			want = clampf(minf(cx - x0, x1 - cx) / 6.0, 0.0, 1.0) * dark
		a = move_toward(a, want, delta * 1.6)
		if mat != null:
			mat.albedo_color.a = a
		for i in lures.size():
			var l: MeshInstance3D = lures[i]
			l.visible = a > 0.15
			l.position.y += sin(_t * 1.3 + i) * delta * 0.4
