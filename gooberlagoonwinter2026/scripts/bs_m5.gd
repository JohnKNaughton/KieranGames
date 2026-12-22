extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 5: MOON COLONY (LEVELS-C).
## Lunaville, a 1950s-futurist moon colony gone sloppy. Low gravity everywhere
## (huge floaty jumps) except inside the Comet Dome, which has air and normal
## gravity for contrast.
##   A   0-130  Lunaville landing pad + welcome gate (hoppers, first crater worms, UFOs)
##   B 130-256  the Monorail of Tomorrow (walk the stopped rail over a crater field), lock
##   C 256-388  the Comet Dome: Cosmo Putt-Putt + Comet Diner, slop pools, AIR, lock
##   D 388-650  the Moon Buggy rally under a hanging Earth, lock
##   E 650-760  Main Street (the Moon Mayor's statue, rocket houses)
##   G 760-830  the Observatory ridge: a floaty staircase climb, then a long leap down
##   F 830-880  the big crater: boss "moon_worm" (FOES; falls back to a big dummy)
## Safety: no bottomless pits (craters are walkable dips), every ledge is within a
## lowgrav jump (3.9 m; 2.5 m in the dome), lock arenas only wait for foes spawned
## inside them, and a stuck lock frees off-screen stragglers after 14 s.

const Moon = preload("res://scripts/bs_biome_moon.gd")
const Play = preload("res://scripts/bs_play.gd")
## Play bounce heights assume normal gravity; out here they fly 36/14 = 2.57x higher
const LG := 14.0 / 36.0

const END_X := 880.0
const DOME_X0 := 262.0
const DOME_X1 := 386.0

## the whole ground line: [x, top_y] knots; equal x = a vertical step
const KNOTS := [
	[-40.0, 0.0], [30.0, 0.0], [33.0, -1.5], [41.0, -1.5], [44.0, 0.0],
	[84.0, 0.0], [88.0, -2.2], [96.0, -2.2], [100.0, 0.0],
	[150.0, 0.0], [153.0, -1.5], [159.0, -1.5], [162.0, 0.0],
	[180.0, 0.0], [184.0, -2.2], [192.0, -2.2], [196.0, 0.0],
	[215.0, 0.0], [218.0, -1.2], [222.0, -1.2], [225.0, 0.0],
	[283.0, 0.0], [286.5, -2.0], [295.5, -2.0], [299.0, 0.0],
	[329.0, 0.0], [332.5, -2.0], [339.5, -2.0], [343.0, 0.0],
	[400.0, 0.0], [410.0, 2.5], [420.0, 2.5], [428.0, 0.0], [432.0, 0.0], [436.0, -1.8], [448.0, -1.8],
	[454.0, 0.8], [476.0, 0.8], [484.0, 3.2], [496.0, 3.2], [504.0, 0.0],
	[538.0, 0.0], [542.0, -2.0], [556.0, -2.0], [562.0, 0.5], [586.0, 0.5], [596.0, 2.2], [612.0, 2.2], [622.0, 0.0],
	[690.0, 0.0], [693.0, -1.6], [699.0, -1.6], [702.0, 0.0], [770.0, 0.0], [770.0, 2.5], [778.0, 2.5], [778.0, 5.0], [786.0, 5.0], [786.0, 7.5], [810.0, 7.5], [826.0, 0.0], [950.0, 0.0],
]

var st: Dictionary
var st_dome: Dictionary
var B: Dictionary
var earth_n: Node3D
var stars_n: Node3D


func _init() -> void:
	title = "MOON COLONY"
	subtitle = "one small step for slop"
	music = "m5"
	length = END_X
	spawn = Vector3(4, 0.3, 0)
	biome = "moon"
	default_medium = "lowgrav"


static func gy(x: float) -> float:
	## ground top at x from KNOTS (the highest knot run covering x)
	for i in KNOTS.size() - 1:
		var a: Array = KNOTS[i]
		var b: Array = KNOTS[i + 1]
		var x0: float = a[0]
		var x1: float = b[0]
		if x1 <= x0:
			continue
		if x >= x0 and x <= x1:
			return lerpf(float(a[1]), float(b[1]), (x - x0) / (x1 - x0))
	return 0.0


func build_steps() -> Array:
	st = Kit.style(biome)
	st.merge({"top": Color("b9b4a6"), "ground": Color("8e8a80")}, true)   # a bit darker so heroes pop
	st_dome = st.duplicate()
	st_dome.merge({"sky_top": Color("2a7aa8"), "sky_bot": Color("ffc4dc"), "fog": Color("c8a8d0"),
		"sun_energy": 1.15, "ambient": 0.8, "water": Color("6ad83a")}, true)
	B = Moon.begin()
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -40.0, END_X + 60.0, "domes"),
		_terrain,
		_part_a,
		_part_b,
		_part_c,
		_part_d,
		_part_e,
		_part_g,
		_part_f,
		_events_ab,
		_events_cd,
		_events_ef,
		_set_pieces,
		_toys,
		_grottos,
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
		func(): _cheese = Moon.chaser(self, "cheese"),
		_decor_far,
		_decor_commit,
		_sky,
	]


# ------------------------------------------------------------------ geometry

func _terrain() -> void:
	for i in KNOTS.size() - 1:
		var a: Array = KNOTS[i]
		var b: Array = KNOTS[i + 1]
		var x0: float = a[0]
		var x1: float = b[0]
		if x1 - x0 < 0.01:
			continue
		if absf(float(a[1]) - float(b[1])) < 0.01:
			Kit.ground(self, x0, x1, float(a[1]), st, maxf(10.0, float(a[1]) + 12.0))   # raised runs reach down past the view
		else:
			Kit.slope(self, x0, float(a[1]), x1, float(b[1]), st)
	# crater rims (decor) so dips read as craters
	for c in [[37.0, 7.0], [92.0, 9.0], [156.0, 7.0], [188.0, 9.0], [220.0, 6.0], [442.0, 10.0], [549.0, 12.0], [696.0, 7.0]]:
		var cx: float = c[0]
		var w: float = c[1]
		Moon.cyl(B, Vector3(cx, gy(cx) - 0.1, -3.0), w * 0.55, w * 0.62, 0.3, Color("8a867c"), Vector3.ZERO, false, 18)


func _part_a() -> void:
	Kit.block(self, 58.0, 0.0, 6.0, 2.5, st)
	Kit.platform(self, 47.0, 3.5, 5.0, st)
	Kit.platform(self, 66.0, 6.0, 5.0, st)
	Kit.block(self, 104.0, 0.0, 1.6, 2.0, st, st["wall"])
	Kit.barrel(self, 54.0, 0.0)
	Kit.barrel(self, 110.0, 0.0)
	Kit.label(self, "LUNAVILLE", 10.0, 8.2, -4.0, Moon.NEON_Y)
	Kit.label(self, "pop. 312 (mostly slop)", 10.0, 6.9, -4.0, Color("dcd8cc"))
	Moon.box(B, Vector3(10.0, 7.6, -4.3), Vector3(10.0, 3.0, 0.3), Color("2a2840"))
	for sx in [5.5, 14.5]:
		Moon.cyl(B, Vector3(sx, 4.0, -4.3), 0.25, 0.3, 8.0, Moon.CHROME, Vector3.ZERO, false, 8)
		Moon.ball(B, Vector3(sx, 8.4, -4.3), 0.4, Moon.NEON_P, Vector3.ONE, true)
	# landing pad + a parked rocket
	Moon.cyl(B, Vector3(-4.0, 0.05, -6.0), 6.0, 6.2, 0.3, Color("5a5a66"), Vector3.ZERO, false, 24)
	Moon.cyl(B, Vector3(-4.0, 0.12, -6.0), 4.0, 4.0, 0.3, Moon.NEON_Y, Vector3.ZERO, false, 24)
	Moon.rocket_house(B, -4.0, 0.2, -6.0, 1.4, Moon.RED)
	Moon.dome(B, 26.0, 0.0, -14.0, 7.0)
	Moon.tower(B, 46.0, 0.0, -9.0, 11.0)
	Moon.dish(B, 76.0, 0.0, -5.0, 1.2)
	Moon.dome(B, 70.0, 0.0, -24.0, 11.0, Color("b8e4d8"))
	Moon.rocket_house(B, 108.0, 0.0, -8.0, 1.0, Moon.TEAL)
	Moon.neon(self, B, "SLOW: CRATERS", 82.0, 2.4, -2.2, Moon.NEON_Y)
	Kit.prop(self, "flag", 3.0, 0.0, -1.8)
	Kit.prop(self, "antenna", 122.0, 0.0, -3.0)


func _part_b() -> void:
	# the walkable (stopped) monorail: jump-through decks on chrome pylons
	for d in [[138.0, 30.0], [172.0, 26.0], [204.0, 26.0]]:
		Kit.platform(self, d[0], 3.4, d[1], st)
		var xx: float = d[0] + 3.0
		while xx < float(d[0]) + float(d[1]) - 1.0:
			Moon.cyl(B, Vector3(xx, (3.0 + gy(xx)) * 0.5 - 0.2, -1.2), 0.25, 0.4, 3.0 - gy(xx), Moon.WHITE, Vector3.ZERO, false, 8)
			xx += 9.0
	Kit.platform(self, 158.0, 6.8, 10.0, st)
	Kit.platform(self, 187.0, 6.8, 10.0, st)
	Moon.train(B, 152.0, 3.4, -1.6, 10.0)
	Moon.neon(self, B, "MONORAIL OF TOMORROW", 150.0, 9.8, -3.0, Moon.NEON_C, 0.0, false)
	Moon.neon(self, B, "OUT OF ORDER", 186.0, 4.7, -3.0, Color("ff6a5a"), 0.0, false)
	Moon.tower(B, 168.0, 0.0, -12.0, 14.0, Moon.PINK)
	Moon.dome(B, 214.0, 0.0, -16.0, 8.0)
	Moon.rocket_house(B, 236.0, 0.0, -7.0, 1.1, Moon.RED)
	Moon.dish(B, 246.0, 0.0, -4.0)
	Kit.barrel(self, 232.0, 0.0)


func _part_c() -> void:
	# Comet Dome: air inside (normal gravity)
	Kit.zone(self, "air", Rect2(DOME_X0, -30.0, DOME_X1 - DOME_X0, 90.0))
	var slop := st_dome.duplicate()
	Kit.water(self, 283.5, 298.5, -0.4, -2.0, slop)
	Kit.water(self, 329.5, 342.5, -0.4, -2.0, slop)
	# airlock frames (thin foreground arches, sparse)
	for ax in [DOME_X0, DOME_X1]:
		Moon.box(B, Vector3(ax, 4.5, -2.6), Vector3(1.2, 9.0, 0.8), Moon.CHROME)
		Moon.box(B, Vector3(ax, 9.2, -2.6), Vector3(4.0, 0.8, 0.8), Moon.CHROME)
		Moon.box(B, Vector3(ax, 9.2, -2.15), Vector3(3.6, 0.2, 0.1), Moon.NEON_C, Vector3.ZERO, true)
	Moon.neon(self, B, "AIRLOCK: GRAVITY ON", DOME_X0 + 4.0, 6.0, -2.4, Moon.NEON_C, 0.0, false)
	Moon.neon(self, B, "AIRLOCK: GRAVITY OFF", DOME_X1 - 4.0, 6.0, -2.4, Moon.NEON_C, 0.0, false)
	# the glass dome wall seen from inside: chrome mullions + rings behind the action
	var xm := DOME_X0 + 2.0
	while xm < DOME_X1:
		Moon.box(B, Vector3(xm, 12.0, -24.0), Vector3(0.5, 36.0, 0.5), Moon.WHITE)
		xm += 9.0
	for yy in [6.0, 14.0, 22.0]:
		Moon.box(B, Vector3((DOME_X0 + DOME_X1) * 0.5, yy, -24.2), Vector3(DOME_X1 - DOME_X0, 0.4, 0.4), Moon.CHROME)
	Moon.box(B, Vector3((DOME_X0 + DOME_X1) * 0.5, 10.0, -24.6), Vector3(DOME_X1 - DOME_X0, 34.0, 0.2), Color("6aa8bc"))
	# Cosmo Putt-Putt
	Kit.block(self, 304.0, 0.0, 8.0, 0.6, st, Color("4fae5a"))
	Kit.block(self, 314.0, 0.0, 7.0, 1.2, st, Color("4fae5a"))
	Kit.block(self, 322.0, 0.0, 5.0, 0.6, st, Color("4fae5a"))
	Moon.golf(B, 270.0, 0.0, -4.0, 1.6)
	Moon.golf(B, 309.0, 0.6, -2.4, 0.6)
	Moon.flag(B, 325.0, 0.6, -1.0, Moon.RED)
	Moon.rocket_house(B, 316.0, 0.0, -7.0, 0.9, Moon.PINK)
	Moon.neon(self, B, "COSMO PUTT-PUTT", 300.0, 5.6, -6.0, Moon.NEON_Y, 0.0, false)   # QA3: under the panels
	Moon.neon(self, B, "HOLE 9: THE BLACK HOLE", 320.0, 3.4, -2.6, Moon.NEON_P)
	Moon.neon(self, B, "NO SWIMMING IN THE SLOP", 291.0, 2.2, -2.4, Color("7dff4f"))
	Kit.prop(self, "palm", 278.0, 0.0, -3.4)
	Kit.prop(self, "palm", 302.0, 0.0, -5.0, 1.2)
	Kit.prop(self, "lamp", 344.0, 0.0, -2.0)
	# Comet Diner
	Kit.block(self, 362.0, 0.0, 6.0, 1.0, st, Color("e8504a"))
	Kit.platform(self, 350.0, 2.2, 5.0, st)
	Kit.platform(self, 370.0, 2.3, 5.0, st)
	Moon.diner(self, B, 364.0, 0.0, -7.0, 22.0)
	for sx in [352.0, 355.0, 358.0]:
		Moon.cyl(B, Vector3(sx, 0.45, -1.8), 0.1, 0.12, 0.9, Moon.CHROME, Vector3.ZERO, false, 6)
		Moon.cyl(B, Vector3(sx, 0.95, -1.8), 0.4, 0.4, 0.18, Moon.RED, Vector3.ZERO, false, 12)
	Kit.barrel(self, 346.0, 0.0)


func _part_d() -> void:
	# Moon Buggy rally under the hanging Earth
	Moon.neon(self, B, "SCENIC CRATER ROUTE", 404.0, 6.6, -3.0, Moon.NEON_Y)
	Moon.neon(self, B, "SPEED LIMIT: WHEEE", 482.0, 7.0, -3.0, Moon.NEON_C)
	Moon.neon(self, B, "LAST GAS FOR 240,000 MILES", 566.0, 5.0, -3.0, Moon.NEON_P)
	Kit.crate(self, 470.0, 0.8)
	Kit.crate(self, 470.0, 2.1)
	Kit.crate(self, 578.0, 0.5)
	Kit.crate(self, 579.3, 0.5)
	Kit.barrel(self, 530.0, 0.0)
	Kit.barrel(self, 606.0, 2.2)
	for xx in [418.0, 470.0, 520.0, 580.0, 630.0]:
		Moon.dome(B, xx, 0.0, -18.0 - fmod(xx, 9.0), 5.0 + fmod(xx, 4.0))
	for xx in [446.0, 540.0, 610.0]:
		Moon.tower(B, xx, 0.0, -11.0, 9.0 + fmod(xx, 5.0), Moon.TEAL if int(xx) % 2 == 0 else Moon.PINK)
	Moon.dish(B, 500.0, 3.2, -4.0, 1.3)
	Moon.flag(B, 590.0, 0.5, -1.5, Moon.NEON_Y)


func _part_e() -> void:
	Kit.block(self, 710.0, 0.0, 5.0, 2.0, st)
	Kit.block(self, 722.0, 0.0, 4.0, 3.0, st)
	Kit.platform(self, 734.0, 3.5, 6.0, st)
	Kit.barrel(self, 686.0, 0.0)
	Kit.barrel(self, 746.0, 0.0)
	Moon.statue(B, 666.0, 0.0, -4.0)
	Moon.neon(self, B, "MAIN STREET", 680.0, 7.5, -6.0, Moon.NEON_Y, 0.0, false)
	for i in 5:
		var xx := 676.0 + i * 16.0
		Moon.rocket_house(B, xx, 0.0, -8.0 - float(i % 2) * 4.0, 0.9 + float(i % 3) * 0.2, [Moon.RED, Moon.TEAL, Moon.PINK][i % 3])
	Moon.tower(B, 700.0, 0.0, -16.0, 16.0, Moon.PINK)
	Moon.dome(B, 740.0, 0.0, -20.0, 9.0)
	Moon.monorail(B, 640.0, 780.0, 13.0, -22.0)
	Moon.train(B, 712.0, 13.0, -22.0, 12.0)


func _part_g() -> void:
	# the Observatory ridge: steps of 2.5 m (easy floaty hops), a plateau, a long slope down
	Moon.dome(B, 798.0, 7.5, -7.0, 6.0, Color("d8dce6"))
	Moon.cyl(B, Vector3(800.5, 14.6, -6.0), 0.9, 1.1, 7.0, Moon.CHROME, Vector3(0, 0, -38), false, 14)
	Moon.cyl(B, Vector3(802.7, 17.4, -6.0), 1.15, 1.15, 0.5, Moon.NEON_P, Vector3(0, 0, -38), true, 14)
	Moon.neon(self, B, "LUNAVILLE OBSERVATORY", 792.0, 18.5, -8.0, Moon.NEON_C, 0.0, false)
	Moon.neon(self, B, "NOW VIEWING: EARTH", 774.0, 4.6, -2.6, Moon.NEON_Y)
	Kit.platform(self, 790.0, 10.6, 5.0, st)
	Moon.dish(B, 808.0, 7.5, -3.0, 0.9)
	Kit.prop(self, "antenna", 783.0, 5.0, -2.6)


func _part_f() -> void:
	# the big crater arena (flat floor, rim decor, warning signs)
	Moon.cyl(B, Vector3(853.0, -0.05, -9.0), 13.0, 14.0, 0.5, Color("7a766c"), Vector3.ZERO, false, 32)
	Moon.cyl(B, Vector3(853.0, 0.0, -9.0), 10.0, 10.5, 0.52, Color("5a564c"), Vector3.ZERO, false, 32)
	Moon.neon(self, B, "DANGER: WORM CROSSING", 832.0, 3.0, -2.6, Color("ff6a5a"))
	Moon.flag(B, 840.0, 0.0, -3.0)
	Moon.flag(B, 868.0, 0.0, -3.0, Moon.NEON_C)
	Kit.platform(self, 844.0, 4.0, 5.0, st)
	Kit.platform(self, 858.0, 4.0, 5.0, st)
	Kit.label(self, "THE BIG CRATER", 854.0, 7.2, -6.0, Color("ff7ad9"))
	Kit.prop(self, "antenna", 884.0, 0.0, -2.5)
	Moon.dome(B, 900.0, 0.0, -12.0, 8.0)


func _toys() -> void:
	# A: a moon mushroom in the first crater. A plain bounce is a big floaty hop; a SUPER
	# bounce (✕ as you land) reaches the secret 1UP ledge (tough optional jump).
	Play.mushroom(self, 37.0, -1.5, st, 5.5 * LG)
	Play.secret(self, 35.0, 8.6, st, "life")
	# B: an updraft vent up to the upper monorail deck
	Play.updraft(self, 165.0, 0.0, 2.0, 6.0, st, 40.0)
	# E: a runaway monorail car shuttling along Main Street (high route over the hoppers)
	Play.mover_platform(self, 654.0, 4.2, 5.0, st, [Vector2(18.0, 1.5)], 5.5)
	# C (dome, normal gravity): a jukebox spring; SUPER it for the gem above the diner
	Play.spring(self, 344.5, 0.0, 6.0, st)
	Play.secret(self, 346.5, 9.6, st, "gem")
	Kit.fade_tag(Play.tipper(self, 333.0, 1.6, 4.0, st))   # a seesaw putting green over the slop pool
	# D: a zip line off the big mesa, rolling down to the rally route
	Play.zipline(self, Vector2(494.0, 5.2), Vector2(519.0, 1.8), st)
	Play.spring(self, 541.0, -2.0, 2.4, st)   # crater-floor low-grav spring (~6 m)
	# E: crumbling regolith ledges over the Main Street crater (high route onto the mesas)
	Play.crumbler(self, 687.0, 3.0, 3.0, st)
	Play.crumbler(self, 693.5, 4.3, 3.0, st)
	Play.crumbler(self, 700.0, 3.2, 3.0, st)
	# G: an observatory spring; SUPER it for the gem over the telescope, then zip into the crater
	Play.spring(self, 797.0, 7.5, 6.5 * LG, st)
	Play.secret(self, 806.0, 17.2, st, "gem")
	Play.zipline(self, Vector2(809.0, 9.4), Vector2(833.0, 1.8), st)
	# QA: a buggy (or a SUPER spring) off the observatory roof flew up under the HUD panels:
	# the view widens over the dome so the floaty arc stays in the play band
	Kit.cam_zone(self, Rect2(764.0, -2.0, 68.0, 30.0), 1.35)


func _grottos() -> void:
	var G = load("res://scripts/bs_grotto.gd")
	if G == null:
		return
	# own spots (flat ground, clear of the monorail decks and the buggy route's solids)
	G.place(self, "lunelle", 128.0, 0.0, "high_ledge")
	G.place(self, "ping", 200.0, 0.0, "shaft")
	G.place(self, "regolith", 524.0, 0.0, "high_ledge")


func _decor_far() -> void:
	Moon.rubble(B, -30.0, END_X + 50.0, 0.0, -4.5, -9.0, 5150)
	Moon.monorail(B, 120.0, 260.0, 9.5, -14.0)
	Moon.train(B, 236.0, 9.5, -14.0, 11.0)
	Moon.monorail(B, 400.0, 640.0, 14.0, -34.0)
	Moon.train(B, 520.0, 14.0, -34.0, 14.0)


func _decor_commit() -> void:
	Moon.commit(self, B, "MoonDecor")


func _sky() -> void:
	stars_n = Moon.stars(self, 300)
	earth_n = Moon.earth(self, 8.5)
	if main != null and main.cam != null:
		_process(0.0)


func _process(_dt: float) -> void:
	if main == null or main.cam == null:
		return
	Moon.follow(stars_n, main.cam, 1.0, Vector3(0, 6.0, 0))
	Moon.follow(earth_n, main.cam, 0.97, Vector3(52.0, 22.0, -130.0))


# ------------------------------------------------------------------ events

func _env(dome: bool) -> void:
	Kit.env(self, st_dome if dome else st)
	if main == null:
		return
	var h = main.get("hud")
	if h != null and h.has_method("flash"):
		h.flash("GRAVITY ON!" if dome else "GRAVITY OFF!", Moon.NEON_C)
	main.shake(0.25)


func _w(x: float, foes: Array) -> Dictionary:
	return {"x": x, "type": "wave", "foes": foes}


func _f(kind: String, x: float, y = null, delay: float = 0.0) -> Dictionary:
	return {"kind": kind, "x": x, "y": gy(x) if y == null else float(y), "delay": delay}


func _sq(kind: String, squad: String, n: int, y: float, delay: float = 0.0) -> Dictionary:
	return {"kind": kind, "squad": squad, "n": n, "y": y, "delay": delay}


## QA4: a foe that only comes when at least n heroes are in the game (a lock's late tranche,
## so 3-4 player arenas don't melt in 4 s while 1-2 player runs stay as they were).
func _p(fd: Dictionary, n: int) -> Dictionary:
	fd["min_p"] = n
	return fd


func on_event(e: Dictionary) -> bool:
	if String(e.get("type", "")) != "wave" or e.get("_party", false):
		return false
	var np: int = (main.players as Array).size() if main != null else 1
	var keep: Array = []
	var cut := false
	for f in e.get("foes", []):
		if int((f as Dictionary).get("min_p", 0)) > np:
			cut = true
		else:
			keep.append(f)
	if not cut:
		return false
	var e2 := e.duplicate()
	e2["foes"] = keep
	e2["_party"] = true
	run_event(e2)
	return true


func _events_ab() -> void:
	events.append_array([
		{"x": 12.0, "type": "say", "who": "MOON MAYOR", "text": "Welcome to Lunaville, heroes! Gravity's one-sixth here. Jump like you MEAN it!"},
		{"x": 16.0, "type": "crate", "item": "heavy", "y": 0.0},
		_w(34.0, [_f("moon_hopper", 44.0), _f("moon_hopper", 50.0, null, 0.5), _f("moon_hopper", 56.0, null, 1.0)]),
		{"x": 49.5, "type": "crate", "item": "goo", "y": 3.5},
		_w(70.0, [_f("mini_ufo", 82.0, 9.0), _f("mini_ufo", 86.0, 11.0, 1.0)]),
		{"x": 78.0, "type": "captive", "item": "spread", "y": 0.0},
		{"x": 90.0, "type": "say", "who": "MOON MAYOR", "text": "Careful! Crater worms! They're shy, but VERY spitty."},
		_w(92.0, [_f("crater_worm", 92.0), _f("crater_worm", 95.0, null, 0.8), _f("moon_hopper", 104.0, null, 0.4), _f("moon_hopper", 108.0, null, 1.2)]),
		_w(116.0, [_f("mini_ufo", 124.0, 8.0), _f("mini_ufo", 128.0, 10.0, 0.6), _f("mini_ufo", 132.0, 7.0, 1.2)]),
		{"x": 128.0, "type": "checkpoint"},
		{"x": 140.0, "type": "say", "who": "MOON MAYOR", "text": "The Monorail of Tomorrow! It's not running today. Or tomorrow. Walk on it!"},
		_w(150.0, [_sq("saucer_swooper", "dive", 5, 9.0)]),
		_w(146.0, [_f("para_trooper", 158.0, 12.0), _f("prop_goon", 164.0, 9.0, 0.6), _f("moon_hopper", 162.0, 3.4, 1.0)]),   # QA4: was a copy of hopper x2 + ufo
		{"x": 176.0, "type": "crate", "item": "flame", "y": 3.4},
		_w(176.0, [_f("crater_worm", 187.0), _f("crater_worm", 191.0, null, 0.8), _f("moon_hopper", 198.0, null, 0.3), _f("mini_ufo", 200.0, 10.0, 1.4)]),
		_w(206.0, [_sq("drone_swarmer", "sine", 5, 9.0), _f("moon_hopper", 220.0, 3.4, 0.8)]),   # QA4: was a copy of hopper x2 + ufo
		{"x": 250.0, "type": "lock", "w": 32.0, "until": "clear"},
		_w(250.0, [_f("crater_worm", 220.0), _f("crater_worm", 236.0, null, 0.6), _f("crater_worm", 244.0, null, 1.4),
			_f("mini_ufo", 240.0, 10.0, 1.0), _f("mini_ufo", 228.0, 9.0, 2.5), _f("moon_hopper", 246.0, null, 3.0), _f("moon_hopper", 234.0, null, 4.0)]),
		{"x": 254.0, "type": "say", "who": "MISSION CONTROL", "text": "Nice! Next up, the Comet Dome. It has AIR in it, so your jumps go back to normal."},
		{"x": 256.0, "type": "checkpoint"},
	])


func _events_cd() -> void:
	events.append_array([
		{"x": DOME_X0 + 12.0, "type": "call", "fn": _env.bind(true)},
		{"x": 272.0, "type": "say", "who": "DOME P.A.", "text": "Welcome to Cosmo Putt-Putt! Please don't swim in the slop. Or do. We're not your mum."},
		_w(280.0, [_f("slop_blob", 290.0, -2.0), _f("slop_blob", 294.0, -2.0, 0.5), _f("moon_hopper", 302.0, null, 0.8)]),
		_w(312.0, [_f("slop_blob", 318.0, 1.4), _f("slop_blob", 324.0, 1.0, 0.4), _f("moon_hopper", 328.0, null, 0.9)]),
		{"x": 328.0, "type": "captive", "item": "laser", "y": 0.0},
		_w(334.0, [_f("slop_blob", 336.0, -2.0), _f("slop_blob", 340.0, -2.0, 0.5)]),
		{"x": 346.0, "type": "say", "who": "JUKEBOX", "text": "Shoo-bee-doo-wop... the SLOP is on the menu!"},
		{"x": 352.0, "type": "crate", "item": "rocket", "y": 0.0},
		_w(344.0, [_f("waiter_bot", 360.0), _f("waiter_bot", 366.0, null, 0.8)]),   # QA4: diner waiters before the lock (the room went quiet)
		{"x": 384.0, "type": "lock", "w": 32.0, "until": "clear"},
		_w(384.0, [_f("slop_blob", 364.0, 1.0, 0.5), _f("waiter_bot", 376.0, null, 1.0),
			_f("slop_blob", 370.0, 2.3, 2.0), _f("slop_blob", 360.0, null, 3.0), _f("waiter_bot", 356.0, null, 4.0)]),
		{"x": 386.0, "type": "checkpoint"},
		{"x": DOME_X1 + 12.0, "type": "call", "fn": _env.bind(false)},
		{"x": 391.0, "type": "vehicle", "kind": "moon_buggy", "y": 0.0},
		{"x": 397.0, "type": "vehicle", "kind": "moon_buggy", "y": 0.0},
		{"x": 383.5, "type": "vehicle", "kind": "slop_camel", "y": 0.0},   # seat for a 4th hero
		{"x": 394.0, "type": "say", "who": "MISSION CONTROL", "text": "MOON BUGGY! Six wheels, three seats, zero seatbelts. TRIANGLE to hop in! Spare robot camel for whoever is left over."},
		{"x": 426.0, "type": "crate", "item": "heart", "y": 0.0},
		_w(420.0, [_f("mini_ufo", 432.0, 10.0), _f("mini_ufo", 436.0, 8.0, 0.8), _f("crater_worm", 442.0, null, 0.4)]),
		_w(452.0, [_f("prop_goon", 464.0, 9.0), _f("para_trooper", 470.0, 12.0, 0.5), _f("moon_hopper", 468.0, null, 1.0)]),   # QA4: was a copy of hopper x2 + ufo
		{"x": 466.0, "type": "say", "who": "MISSION CONTROL", "text": "Is that Earth up there? Wave hello! ...It's not waving back. Rude."},
		_w(486.0, [_f("crater_worm", 490.0), _f("mini_ufo", 500.0, 12.0), _f("mini_ufo", 504.0, 10.0, 0.5), _f("mini_ufo", 508.0, 9.0, 1.0)]),
		{"x": 508.0, "type": "checkpoint"},
		{"x": 520.0, "type": "crate", "item": "heavy", "y": 0.0},
		_w(532.0, [{"kind": "moon_mothership", "x": 532.0, "y": 9.0}]),
		{"x": 534.0, "type": "say", "who": "MISSION CONTROL", "text": "MOTHERSHIP! Shoot the engines, then the gondola. Mind the drop-bears. Er, drop-blobs."},
		_w(524.0, [_f("moon_hopper", 534.0), _f("moon_hopper", 538.0, null, 0.4), _f("crater_worm", 548.0, null, 0.2), _f("crater_worm", 552.0, null, 0.8)]),
		_w(560.0, [_f("mini_ufo", 572.0, 10.0), _f("mini_ufo", 576.0, 12.0, 0.6), _f("mini_ufo", 580.0, 9.0, 1.2), _f("mini_ufo", 584.0, 11.0, 1.8)]),
		_w(604.0, [_sq("saucer_swooper", "dive", 5, 10.0, 0.5)]),
		_w(590.0, [_f("crater_worm", 600.0), _f("crater_worm", 606.0, null, 0.5), _f("moon_hopper", 616.0, null, 0.9)]),
		{"x": 618.0, "type": "checkpoint"},
		{"x": 650.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(650.0, [_f("mini_ufo", 630.0, 10.0), _f("mini_ufo", 640.0, 9.0, 1.0), _f("mini_ufo", 646.0, 12.0, 2.0),
			_f("crater_worm", 636.0, null, 0.5), _f("crater_worm", 644.0, null, 1.5), _f("moon_hopper", 648.0, null, 3.0), _f("moon_hopper", 626.0, null, 4.0),
			# QA4: a late tranche for 3-4 heroes (the lock ended in 4.6 s)
			_p(_f("prop_goon", 640.0, 9.0, 6.0), 3), _p(_f("crater_worm", 632.0, null, 6.5), 3), _p(_f("para_trooper", 646.0, 12.0, 7.5), 3), _p(_f("mini_ufo", 628.0, 11.0, 8.5), 4)]),
	])


func _events_ef() -> void:
	events.append_array([
		{"x": 654.0, "type": "say", "who": "MOON MAYOR", "text": "You saved Main Street! ...Hey! Who drew a slop moustache on my statue?!"},
		{"x": 664.0, "type": "crate", "item": "rocket", "y": 0.0},
		_w(670.0, [_f("moon_hopper", 680.0), _f("moon_hopper", 684.0, null, 0.4), _f("moon_hopper", 688.0, null, 0.8), _f("mini_ufo", 690.0, 9.0, 1.0)]),
		{"x": 704.0, "type": "captive", "item": "heart", "y": 0.0},
		_w(676.0, [_f("prop_goon", 686.0, 8.0), _f("prop_goon", 694.0, 9.5, 0.8)]),
		_w(700.0, [_f("crater_worm", 696.0), _f("moon_hopper", 712.0, 2.0, 0.4), _f("mini_ufo", 720.0, 11.0, 0.8)]),
		_w(726.0, [_f("moon_hopper", 736.0, 3.5), _f("mini_ufo", 740.0, 10.0, 0.4), _f("mini_ufo", 744.0, 8.0, 1.0)]),
		{"x": 746.0, "type": "lock", "w": 36.0, "until": "clear"},
		_w(746.0, [_f("moon_hopper", 716.0, 2.0), _f("moon_hopper", 724.0, 3.0, 0.6), _f("mini_ufo", 730.0, 10.0, 1.0),
			_f("crater_worm", 738.0, null, 1.6), _f("mini_ufo", 742.0, 9.0, 2.4), _f("crater_worm", 714.0, null, 3.2), _f("moon_hopper", 744.0, null, 4.0)]),
		{"x": 750.0, "type": "checkpoint"},
		{"x": 762.0, "type": "say", "who": "MOON MAYOR", "text": "Up to the Observatory! Big jumps, heroes. Big, BIG, floaty jumps."},
		_w(766.0, [_f("moon_hopper", 774.0), _f("moon_hopper", 782.0, null, 0.5), _f("mini_ufo", 790.0, 14.0, 1.0)]),
		{"x": 792.5, "type": "crate", "item": "spread", "y": 10.6},
		_w(792.0, [_f("mini_ufo", 800.0, 13.0), _f("mini_ufo", 806.0, 15.0, 0.6), _f("crater_worm", 804.0, null, 0.3), _f("mini_ufo", 812.0, 12.0, 1.2)]),
		{"x": 800.0, "type": "say", "who": "OBSERVATORY", "text": "Now viewing: Earth. It's blue. It's lovely. Back to you, heroes."},
		_w(776.0, [_sq("saucer_swooper", "loop", 4, 12.0)]),
		{"x": 822.0, "type": "checkpoint"},
		{"x": 826.0, "type": "say", "who": "MISSION CONTROL", "text": "Seismic alert! Something BIG is wriggling under the crater... no wait. Under YOU."},
		{"x": 870.0, "type": "boss", "id": "moon_worm", "arena": Rect2(836.0, 0.0, 34.0, 17.0)},
		{"x": 869.95, "type": "call", "fn": _boss_focus},   # frame the crater floor above the boss HP bar
		{"x": END_X, "type": "end"},
	])


# ------------------------------------------------------------------ set pieces

## THE GREAT LUNAR CHEESE ROLL (x 540..640): the moon's legendary cheese wheel breaks loose
## and rolls after the buggy rally. Auto-scroll 4.8 m/s; the wheel sits on the left edge and
## never hurts (the camera pushes, stragglers slingshot). Foes in it stay plain under SLOP+.
## GRAVITY HICCUPS (the Main Street lock at 746): the colony's gravity generator hiccups every
## 4 s, flipping between moon gravity and normal gravity mid-fight. Floors stay walkable.
func _set_pieces() -> void:
	events.append_array([
		{"x": 538.0, "type": "say", "who": "MOON MAYOR", "text": "Oh no. OH NO. Somebody unlocked the Great Lunar Cheese Wheel!"},
		{"x": 540.0, "type": "cam", "mode": "auto_x", "speed": 4.8},
		{"x": 540.0, "type": "call", "fn": func(): _set_cheese(true)},
		{"x": 556.0, "type": "say", "who": "SLOP BARON", "text": "The moon IS made of cheese! I KNEW it! ...Why is it chasing ME?"},
		{"x": 596.0, "type": "say", "who": "MISSION CONTROL", "text": "Floor it! That wheel is aged four billion years and VERY grumpy!"},
		{"x": 640.0, "type": "cam", "mode": "x"},
		{"x": 640.0, "type": "call", "fn": func(): _set_cheese(false)},
		{"x": 642.0, "type": "say", "who": "MOON MAYOR", "text": "It rolled into a crater. Lunch is sorted for a thousand years!"},
		{"x": 746.5, "type": "say", "who": "LUNAVILLE GRAVITY", "text": "*hic* Gravity generator has the hiccups! *HIC* Please hold on to something!"},
		# pacing barks
		{"x": 60.0, "type": "say", "who": "THE SLOP ITSELF", "text": "blorp. (the moon is very crunchy)"},
		{"x": 210.0, "type": "say", "who": "SLOP BARON", "text": "You'll never catch me on the moon! I have a moon HAT!"},
		{"x": 312.0, "type": "say", "who": "MISSION CONTROL", "text": "Normal gravity in the dome. Try not to bonk your heads on the ceiling."},
		{"x": 486.0, "type": "say", "who": "SLOP BARON", "text": "My saucers are the finest in the galaxy! Well. The finest on THIS rock."},
		{"x": 700.0, "type": "say", "who": "THE SLOP ITSELF", "text": "blorp blorp. (someone ate the statue's nose)"},
		{"x": 790.0, "type": "say", "who": "MISSION CONTROL", "text": "Spring on the plateau! Hold X on the bounce for a SUPER jump. There's a gem up top."},
	])
	for e in events:
		if str(e.get("type", "")) == "wave" and float(e["x"]) >= 540.0 and float(e["x"]) < 640.0:
			for fd in e.get("foes", []):
				if not (fd as Dictionary).has("opts"):
					fd["opts"] = {"elite": false}


func _set_cheese(on: bool) -> void:
	if _cheese != null:
		if on:
			_cheese.start()
		else:
			_cheese.stop()
	if main != null:
		var h = main.get("hud")
		if h != null and h.has_method("flash") and on:
			h.flash("CHEESE ROLL!", Moon.NEON_Y)
		main.shake(0.4 if on else 0.2)


func _hiccup() -> void:
	var active := not _lock.is_empty() and absf(float(_lock.get("x", 0.0)) - 746.0) < 0.1
	var ph := int((t - _lock_t) / 4.0) % 2 if active else -1
	if ph == _hic:
		return
	_hic = ph
	default_medium = "air" if ph == 1 else "lowgrav"
	if active and main != null:
		var h = main.get("hud")
		if h != null and h.has_method("flash"):
			h.flash("*HIC* GRAVITY ON!" if ph == 1 else "*HIC* GRAVITY OFF!", Moon.NEON_C)
		main.shake(0.25)


# ------------------------------------------------------------------ safety

var _lock_cap := -1.0e9
var _cheese: Node3D
var _hic := -1   # gravity-hiccup phase during the Main Street brawl (-1 = off)
var _focus_id := -1


## Big Moonie's arena, framed with ~3 m of moon below the crater floor (a 16:9 box, the arena's width), so
## the worm and the heroes fight above the boss HP bar at the bottom of the screen.
func _boss_focus() -> void:
	if main != null and main.cam != null and main.cam.has_method("add_focus"):
		_focus_id = main.cam.add_focus(Rect2(837.5, -2.5, 31.0, 16.0), 1.0)   # QA3: tighter (was 40 x 22.5, heroes ~70 px): the lock still shows the 34 m arena edge to edge

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not started or cleared or main == null:
		return
	# hold locked arenas still: heroes pushing on the right edge must not drag the camera on
	# (the camera's follow and its lock pull fight each other and it creeps right)
	if not _lock.is_empty() and main.cam != null and main.cam.locked:
		if _lock_cap < -1.0e8:
			_lock_cap = maxf(main.cam.cx, (main.cam.lock_x0 + main.cam.lock_x1) * 0.5)
		main.cam.cx = minf(main.cam.cx, _lock_cap)
	else:
		_lock_cap = -1.0e9
	if _focus_id >= 0 and boss_done and main.cam != null and main.cam.has_method("remove_focus"):
		main.cam.remove_focus(_focus_id)   # let the view roll on to the end
		_focus_id = -1
	_hiccup()
	if _lock.is_empty():
		return
	var until = _lock.get("until", "clear")
	if until is String and until == "clear" and t - _lock_t > 8.0:
		# a stuck arena: anything off-screen or wedged at the left edge gets popped; after 30 s, everything
		var r: Rect2 = main.screen_rect().grow(-0.5)
		var late := t - _lock_t > 30.0
		for e in get_tree().get_nodes_in_group("bs_enemy"):
			if not is_instance_valid(e):
				continue
			var p3 := (e as Node3D).global_position
			if late or not r.has_point(Vector2(p3.x, p3.y)) or p3.x < main.cam.lock_x0 + 1.5:
				e.queue_free()


# ------------------------------------------------------------------ ART (visual only)

## set-dressing vignettes behind the play plane on this mission's Kit.ground runs
func _art_dress() -> void:
	Kit.Art.dress(self, -60.0, END_X, "moon", 1.0)
