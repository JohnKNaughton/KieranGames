extends RefCounted
## BIOSLOP beach decor (LEVELS-A, M1 "Slop Beach"). Static, batched (see bs_biome_city.gd).
##   const BB = preload("res://scripts/bs_biome_beach.gd")
##   BB.sea(m, x0, x1)                       the sunny sea behind the beach, foam lines, islands
##   BB.landing_craft(b, x, z, s)            a boxy landing craft beached in the surf
##   BB.sandbags(b, x, y, z, w)              a sandbag row (decor; pair with Kit.block for cover)
##   BB.bunker(b, gb, x, y, z)               a concrete pillbox with a fez-shaped dome
##   BB.fortress(b, gb, x0, x1, y, z)        the Baron's beach fortress back wall + towers
##   BB.umbrella(b, x, y, z, col)            a beach umbrella (goofy holiday leftovers)
##   BB.slop_puddle(gb, x, y, z, r)          a glowing green slop puddle
##   BB.palms(m, xs, y, z)                   palm trees (Kit.prop palms, baked by Kit.finish)

const D = preload("res://scripts/bs_biome_city.gd")
const Kit = preload("res://scripts/bs_kit.gd")

const SAND_D := Color("c9a46a")
const CONCRETE := Color("a8a396")
const CONCRETE_D := Color("7e7a70")
const FEZ := Color("c8323a")
const SLOP := Color("9be33c")
const OLIVE := Color("6f7a4a")


static func sea(m: Node3D, x0: float, x1: float, y: float = -0.35) -> void:
	var b := D.batch()
	var cx := (x0 + x1) * 0.5
	var w := x1 - x0 + 260.0
	D.box(b, Vector3(w, 0.2, 150.0), Vector3(cx, y - 0.1, -3.6 - 75.0), Color("4aa8d8"))
	# bands of deeper water toward the horizon (pushed back, cooler)
	D.box(b, Vector3(w, 0.2, 60.0), Vector3(cx, y - 0.05, -110.0), Color("3a8cc0"))
	out_noink(m, b, "Sea")
	var fb := D.batch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for row in 4:
		var z := -5.0 - row * 6.0 - rng.randf() * 2.0
		var x := x0 - 40.0
		while x < x1 + 40.0:
			var l := rng.randf_range(3.0, 9.0)
			D.box(fb, Vector3(l, 0.08, 0.35 + row * 0.15), Vector3(x + l * 0.5, y + 0.02, z), Color("e8f6ff"))
			x += l + rng.randf_range(3.0, 10.0)
	out_noink(m, fb, "Foam")
	# little islands with palms way out
	var ib := D.batch()
	var ix := x0 + 30.0
	while ix < minf(x1, 400.0):
		var r := rng.randf_range(5.0, 10.0)
		var z2 := rng.randf_range(-60.0, -45.0)
		D.ball(ib, r, Vector3(ix, y - r * 0.55, z2), Color("e8d29a").lerp(Color("cfe3ef"), 0.4), Vector3(1.6, 1.0, 0.8), 12)
		D.ball(ib, r * 0.6, Vector3(ix + r * 0.3, y + r * 0.2, z2 - 1.0), Color("6fae6a").lerp(Color("cfe3ef"), 0.4), Vector3(1.2, 0.8, 0.7), 10)
		ix += rng.randf_range(45.0, 80.0)
	out_noink(m, ib, "Islands")


static func out_noink(m: Node3D, b: Dictionary, nm: String) -> void:
	var mi := D.out(m, b, false, nm)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func landing_craft(b: Dictionary, x: float, y: float, z: float, s: float = 1.0) -> void:
	var c := Color("5f7268")
	D.box(b, Vector3(8.0, 2.2, 4.4) * s, Vector3(x, y + 0.6 * s, z), c)
	D.box(b, Vector3(8.2, 0.3, 4.6) * s, Vector3(x, y + 1.75 * s, z), c.lightened(0.15))
	D.box(b, Vector3(2.0, 2.0, 3.4) * s, Vector3(x - 2.6 * s, y + 2.7 * s, z), c.darkened(0.1))       # wheelhouse
	D.box(b, Vector3(1.6, 0.5, 0.1) * s, Vector3(x - 2.6 * s, y + 3.1 * s, z + 1.72 * s), Color("bfe6ff"))
	D.box(b, Vector3(0.3, 2.6, 4.2) * s, Vector3(x + 4.4 * s, y + 0.5 * s, z), c.darkened(0.15), Vector3(0, 0, -38))  # dropped ramp
	D.box(b, Vector3(6.0, 0.35, 0.12) * s, Vector3(x, y + 1.0 * s, z + 2.25 * s), Color("ffd23f"))   # stripe
	D.cyl(b, 0.08, 0.08, 2.5, Vector3(x - 3.2 * s, y + 4.6 * s, z), Color("e0e0e0"))
	D.box(b, Vector3(1.3, 0.8, 0.05), Vector3(x - 2.5 * s, y + 5.3 * s, z), Color("ff5a5a"))


static func sandbags(b: Dictionary, x: float, y: float, z: float, w: float, rows: int = 2) -> void:
	for r in rows:
		var n := int(w / 0.75)
		for i in n:
			var bx := x + 0.375 + i * 0.75 + (0.37 if r % 2 == 1 else 0.0)
			if bx > x + w:
				continue
			D.ball(b, 0.42, Vector3(bx, y + 0.25 + r * 0.42, z), Color("cdb07a").darkened(0.05 * ((i + r) % 3)), Vector3(1.0, 0.6, 0.8), 8)


static func bunker(b: Dictionary, gb: Dictionary, x: float, y: float, z: float, s: float = 1.0) -> void:
	D.box(b, Vector3(7.0, 3.4, 5.0) * s, Vector3(x, y + 1.7 * s, z), CONCRETE)
	D.box(b, Vector3(7.4, 0.5, 5.4) * s, Vector3(x, y + 3.5 * s, z), CONCRETE_D)
	D.box(b, Vector3(4.6, 0.45, 0.2) * s, Vector3(x, y + 2.4 * s, z + 2.52 * s), Color("1a1a22"))     # gun slit
	# the Baron's fez dome on top (with tassel)
	D.cyl(b, 1.3 * s, 1.7 * s, 1.6 * s, Vector3(x, y + 4.5 * s, z), FEZ)
	D.cyl(b, 0.08, 0.08, 1.0 * s, Vector3(x + 0.6 * s, y + 5.0 * s, z + 0.6), Color("1a1a22"), Vector3(0, 0, -30))
	D.ball(b, 0.22 * s, Vector3(x + 1.0 * s, y + 4.5 * s, z + 0.6), Color("ffd23f"))
	D.ball(gb, 0.18 * s, Vector3(x - 2.6 * s, y + 3.0 * s, z + 2.6 * s), Color("ff4a4a"))
	sandbags(b, x - 4.5 * s, y, z + 1.6, 2.4 * s, 2)


static func fortress(b: Dictionary, gb: Dictionary, x0: float, x1: float, y: float, z: float = -6.0) -> void:
	var h := 11.0
	D.box(b, Vector3(x1 - x0, h, 3.0), Vector3((x0 + x1) * 0.5, y + h * 0.5, z), CONCRETE)
	D.box(b, Vector3(x1 - x0, 0.6, 3.4), Vector3((x0 + x1) * 0.5, y + 2.0, z + 0.1), CONCRETE_D)
	# crenellations
	var x := x0 + 1.0
	while x < x1 - 0.5:
		D.box(b, Vector3(1.4, 1.2, 3.2), Vector3(x, y + h + 0.6, z), CONCRETE_D)
		x += 2.6
	# towers with fez roofs every ~24 m
	var tx := x0 + 4.0
	while tx < x1:
		D.cyl(b, 2.6, 2.9, h + 5.0, Vector3(tx, y + (h + 5.0) * 0.5, z + 0.5), CONCRETE.lightened(0.05), Vector3.ZERO, 14)
		D.cyl(b, 2.0, 3.1, 2.8, Vector3(tx, y + h + 6.4, z + 0.5), FEZ, Vector3.ZERO, 14)
		D.ball(b, 0.4, Vector3(tx + 1.7, y + h + 5.6, z + 2.5), Color("ffd23f"))
		D.cyl(b, 0.07, 0.07, 1.8, Vector3(tx + 1.0, y + h + 6.8, z + 2.0), Color("1a1a22"), Vector3(0, 0, -40))
		D.box(gb, Vector3(1.0, 1.6, 0.1), Vector3(tx, y + h + 1.5, z + 3.25), Color("ffd27a"))   # lit window
		load("res://scripts/bs_art.gd").into(b, load("res://scripts/bs_art.gd").fort_tower(tx, y, z + 0.5, h + 5.0, 2.75, CONCRETE))   # ART
		tx += 24.0
	# big slop-green banners with a goofy blob logo
	var bx := x0 + 16.0
	while bx < x1 - 6.0:
		D.box(b, Vector3(3.0, 6.0, 0.15), Vector3(bx, y + h - 3.6, z + 1.6), Color("3a7a2a"))
		D.ball(b, 0.9, Vector3(bx, y + h - 3.2, z + 1.72), SLOP, Vector3(1.0, 0.8, 0.2))
		D.ball(b, 0.2, Vector3(bx - 0.3, y + h - 2.9, z + 1.82), Color.WHITE, Vector3(1, 1, 0.3))
		D.ball(b, 0.2, Vector3(bx + 0.3, y + h - 2.9, z + 1.82), Color.WHITE, Vector3(1, 1, 0.3))
		D.prism(b, Vector3(3.0, 1.0, 0.15), Vector3(bx, y + h - 7.1, z + 1.6), Color("3a7a2a"), Vector3(0, 0, 180))
		bx += 24.0
	# ART: stone courses, grime toward the foot, arrow slits, shell damage + rubble (one bulk append)
	load("res://scripts/bs_art.gd").into(b, load("res://scripts/bs_art.gd").fortress_detail(x0, x1, y, z + 1.5, h, CONCRETE))


static func umbrella(b: Dictionary, x: float, y: float, z: float, col: Color) -> void:
	D.cyl(b, 0.05, 0.05, 2.6, Vector3(x, y + 1.3, z), Color("eeeeee"), Vector3(0, 0, 8))
	D.cyl(b, 0.05, 1.5, 0.6, Vector3(x - 0.18, y + 2.6, z), col, Vector3(0, 0, 8), 8)
	D.box(b, Vector3(1.8, 0.06, 0.9), Vector3(x + 1.2, y + 0.04, z + 0.4), col.lightened(0.3))   # towel


static func slop_puddle(gb: Dictionary, x: float, y: float, z: float, r: float = 1.0) -> void:
	D.ball(gb, r, Vector3(x, y + 0.02, z), SLOP * 0.75, Vector3(1.6, 0.06, 0.8))


static func palms(m: Node3D, xs: Array, y: float, z: float = -3.0) -> void:
	var i := 0
	for x in xs:
		Kit.prop(m, "palm", float(x), y, z - (i % 3) * 0.8, 1.0 + (i % 2) * 0.25)
		i += 1


# ================================================================== set-piece chasers
## A big friendly-scary thing glued to the LEFT edge of the screen while an auto-scroll
## pushes the squad along (the camera does the pushing: no damage, no instant deaths).
##   var c := BB.chaser(m, "wave" | "gulper")     c.start()   c.stop()
## "wave": a towering slop tsunami with googly eyes and a fez of foam.
## "gulper": the Grand Gulper's giant open mouth + glowing lure.
## It sits BEHIND the play plane (z < -1.5) so heroes always read in front of it.
static func chaser(m: Node3D, kind: String) -> Node3D:
	var c := Chaser.new()
	c.kind = kind
	c.name = "Chaser_" + kind
	m.add_child(c)
	return c


class Chaser extends Node3D:
	const DD = preload("res://scripts/bs_biome_city.gd")
	var kind := "wave"
	var on := false
	var t := 0.0
	var slide := 0.0          # 0 hidden (off the left edge) .. 1 in place
	var body: Node3D
	var splash: CPUParticles3D
	var main: Node

	func _ready() -> void:
		main = get_tree().get_first_node_in_group("bs_main")
		body = Node3D.new()
		add_child(body)
		var b := DD.batch()
		var gb := DD.batch()
		if kind == "gulper":
			_build_gulper(b, gb)
		else:
			_build_wave(b, gb)
		for mi in [DD.out(body, b, true, "ChaserBody"), DD.glow_out(body, gb, 2.4)]:
			(mi as MeshInstance3D).set_meta("no_bake", true)
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		splash = CPUParticles3D.new()
		splash.amount = 40
		splash.lifetime = 1.2
		splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		splash.emission_box_extents = Vector3(0.6, 7.0, 1.5)
		splash.direction = Vector3(1, 0.6, 0)
		splash.spread = 35.0
		splash.gravity = Vector3(0, -14, 0)
		splash.initial_velocity_min = 3.0
		splash.initial_velocity_max = 8.0
		splash.scale_amount_min = 0.2
		splash.scale_amount_max = 0.55
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 6
		sm.rings = 3
		splash.mesh = sm
		splash.material_override = DD.glow_mat(0.8)
		splash.color = Color("b6ff6a") if kind == "wave" else Color("7af0ff")
		splash.local_coords = false
		splash.emitting = false
		splash.position = Vector3(2.5, 7.0, -1.6)
		body.add_child(splash)
		visible = false

	func start() -> void:
		on = true
		visible = true
		splash.emitting = kind == "wave"

	func stop() -> void:
		on = false
		splash.emitting = false

	func _process(delta: float) -> void:
		t += delta
		slide = move_toward(slide, 1.0 if on else 0.0, delta * (0.6 if on else 0.35))
		if slide <= 0.0 and not on:
			visible = false
			return
		if main == null or not main.has_method("screen_rect"):
			return
		var r: Rect2 = main.screen_rect()
		if r.size.x <= 0.0:
			return
		var reach := 4.2 if kind == "wave" else 5.0      # how far it pokes into the screen
		var x := r.position.x - 9.0 + (9.0 + reach) * slide
		var y := r.position.y - 1.5 if kind == "wave" else r.get_center().y - 5.0
		global_position = Vector3(x, y, 0)
		body.position.y = sin(t * 1.7) * 0.35
		body.rotation.z = sin(t * 1.1) * 0.03
		if kind == "gulper":
			body.position.x = sin(t * 0.8) * 0.6

	func _build_wave(b: Dictionary, gb: Dictionary) -> void:
		var g := Color("7fd43c")
		var gd := Color("4f9a2a")
		# the wall of slop (behind the play plane), a curling crest, foam, drips
		DD.box(b, Vector3(10.0, 15.0, 4.6), Vector3(-5.0, 7.5, -4.2), gd)
		DD.box(b, Vector3(3.0, 13.0, 4.6), Vector3(1.0, 6.5, -4.2), g)
		DD.ring(b, 2.2, 4.2, Vector3(0.6, 14.0, -3.6), g)
		DD.ball(b, 2.6, Vector3(2.4, 15.2, -3.4), g, Vector3(1.3, 0.8, 1.0))
		# ART (QA7 V-11): unlit pale-green foam pushed back to z -3.0 (bright glowing foam at -2.0 hid trailing heroes)
		for i in 9:
			DD.ball(b, 0.5 + (i % 3) * 0.15, Vector3(2.6 + (i % 2) * 0.6, 1.0 + i * 1.6, -3.0), Color("c4e6a8"))
		for i in 6:
			DD.ball(gb, 0.5, Vector3(-1.0 + i * 0.9, 16.2 + (i % 2) * 0.5, -2.6), Color("f4fff0") * 0.9)
		# googly eyes + a grin, so it's silly-scary
		for ex in [-0.6, 2.0]:
			DD.ball(b, 1.0, Vector3(ex, 10.6, -1.8), Color.WHITE)
			DD.ball(b, 0.45, Vector3(ex + 0.35, 10.4, -1.0), Color("101018"))
		DD.box(b, Vector3(3.6, 0.5, 0.3), Vector3(0.8, 8.0, -1.9), Color("2a4a18"))
		# the Baron's fez riding the crest
		DD.cyl(b, 0.7, 0.9, 1.0, Vector3(0.8, 17.4, -3.2), Color("c8323a"))

	func _build_gulper(b: Dictionary, gb: Dictionary) -> void:
		var skin := Color("3d7a52")
		var belly := Color("9ad6a8")
		DD.ball(b, 6.0, Vector3(-5.0, 5.0, -4.6), skin, Vector3(1.2, 1.0, 0.8))
		# a huge open mouth: upper + lower jaw with teeth
		DD.box(b, Vector3(6.0, 1.6, 4.0), Vector3(1.0, 9.0, -3.8), skin, Vector3(0, 0, 14))
		DD.box(b, Vector3(6.0, 1.6, 4.0), Vector3(1.0, 1.0, -3.8), belly, Vector3(0, 0, -14))
		DD.box(b, Vector3(5.0, 6.4, 0.4), Vector3(-0.5, 5.0, -5.6), Color("5a1a2a"))
		for i in 6:
			DD.prism(b, Vector3(0.9, 1.4, 0.6), Vector3(-1.5 + i * 0.95, 7.8, -2.3), Color("f4f0e0"), Vector3(0, 0, 180))
			DD.prism(b, Vector3(0.9, 1.4, 0.6), Vector3(-1.5 + i * 0.95, 2.2, -2.3), Color("f4f0e0"))
		# eye + lure
		DD.ball(gb, 1.1, Vector3(-2.5, 11.0, -2.6), Color("ffe04a"))
		DD.ball(b, 0.5, Vector3(-2.1, 11.0, -1.7), Color("101018"))
		DD.cyl(b, 0.12, 0.12, 6.0, Vector3(0.0, 13.6, -3.0), Color("1a1a30"), Vector3(0, 0, -40))
		DD.ball(gb, 0.9, Vector3(2.2, 15.6, -2.6), Color("9affe0"))
