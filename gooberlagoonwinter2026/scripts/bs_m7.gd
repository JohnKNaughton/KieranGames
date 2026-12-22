extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 7: THE COSMIC CAFETERIA (LEVELS-C). The TRUE FINALE.
## Unlocked after 3 clears; a run that beats M6 rolls on into it. Harder than M6
## (elites in every arena, fewer hearts), still fair for 4 heroes.
## The rift behind the Slop Core opens onto a cafeteria at the edge of the
## universe. The Slop was never a monster: it's LEFTOVERS, and Mom wants it back.
##   A   0-100  the Edge of the Universe: floating lunch trays, a jello crater
##   B 100-230  the Kitchen: planet-meatball conveyors, boiling pots (steam rides up),
##              a soup pit crossed on ladle swing bars (goo net below)
##   C 230-350  the Lunch Line: goofy alien diners, tray-slide zip lines, lock
##   D 350-470  the Jello Hall: jello bounce floors, fork swing bars, cracker crumbler route
##   E 470-620  LUNCH RUSH: zero-g serving deck, a Jet Pod each, squadron gauntlet,
##              the elite SLOP BLIMP, lock; then "please return your trays"
##   F 620-760  the Dish Pit: tipping plates over a goo net, dish stacks, elite lock
##   G 760-836  the Kitchen Doors: last breather, barks
##   H 836-880  MADAME MUNCH, THE COSMIC LUNCH LADY: boss "true" (FOES), cam zoomed out
## Safety: no bottomless pits (every dip is a walkable bowl with a bounce-goo net),
## lock waves only spawn inside their arenas, a stuck lock pops off-screen and
## left-edge stragglers after 8 s (everything after 30 s), and the camera never
## creeps right inside a lock.

const Moon = preload("res://scripts/bs_biome_moon.gd")
const Play = preload("res://scripts/bs_play.gd")
const Toon = preload("res://scripts/toon.gd")

const END_X := 879.5   # just past the arena: the locked/focused view never reaches much further
const ARENA := Rect2(842.0, 0.0, 36.0, 18.0)
const RUSH_X0 := 478.0
const RUSH_X1 := 618.0

const TILE := Color("f2e8d0")
const TRAY := Color("c0c8d8")
const SOUP := Color("ffae3a")
const JELLO := Color("ff6fa8")
const JELLO_G := Color("7ee05a")
const MEAT := Color("8a4a2e")
const SAUCE := Color("e8443a")
const STEEL := Color("9fabbd")
const PURPLE := Color("5a3a9a")
const ALIEN := [Color("7ee05a"), Color("5ac8ff"), Color("ffcf3a"), Color("ff8ac8"), Color("b07aff")]

## ground line: [x, top_y]; equal x = a vertical step
const KNOTS := [
	[-40.0, 0.0], [58.0, 0.0], [61.0, -2.2], [69.0, -2.2], [72.0, 0.0],
	[118.0, 0.0], [118.0, 1.8], [146.0, 1.8], [150.0, 0.0],
	[200.0, 0.0], [204.0, -2.5], [214.0, -2.5], [218.0, 0.0],
	[356.0, 0.0], [359.0, -2.0], [371.0, -2.0], [374.0, 0.0],
	[391.0, 0.0], [395.0, -2.5], [411.0, -2.5], [415.0, 0.0],
	[628.0, 0.0], [634.0, -3.0], [660.0, -3.0], [666.0, 0.0],
	[1000.0, 0.0],
]

var st: Dictionary
var st_rush: Dictionary
var B: Dictionary
var stars_n: Node3D
var meatballs: Array = []
var planets: Array = []


func _init() -> void:
	title = "THE COSMIC CAFETERIA"
	subtitle = "the true finale"
	music = "m7"
	length = END_X
	spawn = Vector3(4, 0.3, 0)
	biome = "station"


static func gy(x: float) -> float:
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
	st = Kit.style("station")
	st.merge({"sky_top": Color("140a30"), "sky_bot": Color("6a2a78"), "fog": Color("3a2060"),
		"sun": Color(1.0, 0.95, 0.9), "sun_energy": 1.15, "ambient": 0.72,
		"ground": Color("6a5a9a"), "top": TILE, "rock": Color("7a6aa8"), "plat": TRAY, "plat_top": SOUP,
		"wall": STEEL, "trim": Color("fff7c8"), "accent": JELLO, "water": SOUP,
		"bg_near": Color("3a2a6a"), "bg_mid": Color("2a1f55"), "bg_far": Color("201845"),
		"goo": JELLO, "mush": SAUCE}, true)
	st_rush = st.duplicate()
	st_rush.merge({"sky_top": Color("04030e"), "sky_bot": Color("2a1450"), "fog": Color("1a1036"), "ambient": 0.68}, true)
	B = Moon.begin()
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -40.0, END_X + 60.0, "stars"),
		_terrain,
		_part_a,
		_part_b,
		_part_c,
		_part_d,
		_part_e,
		_part_f,
		_part_gh,
		_events_ab,
		_events_cd,
		_events_ef,
		_events_gh,
		_grottos,
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
		_decor_far,
		func(): Moon.commit(self, B, "CafeDecor"),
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
			Kit.ground(self, x0, x1, float(a[1]), st, maxf(10.0, float(a[1]) + 12.0))
		else:
			Kit.slope(self, x0, float(a[1]), x1, float(b[1]), st)
	# checker stripes on the cafeteria floor (decor, just behind the play plane)
	var x := -36.0
	while x < END_X + 40.0:
		Moon.box(B, Vector3(x, gy(x) - 0.12, -1.75), Vector3(1.4, 0.26, 0.6), Color("d8cbe8"))
		x += 2.8


func _part_a() -> void:
	# floating lunch trays at the edge of everything
	Kit.platform(self, 30.0, 2.4, 4.0, st)
	Kit.platform(self, 37.0, 4.6, 4.0, st)
	Kit.platform(self, 44.0, 6.6, 3.5, st)
	Kit.barrel(self, 52.0, 0.0)
	# the jello crater: a pink bounce net in a walkable bowl
	Play.bounce_goo(self, 61.0, 69.0, -2.2, st, 3.8)
	Kit.platform(self, 82.0, 3.0, 5.0, st)
	Moon.neon(self, B, "THE COSMIC CAFETERIA", 18.0, 9.4, -6.0, JELLO, 0.0, true)
	Kit.label(self, "edge of the universe. no space beyond this point", 18.0, 7.8, -5.9, Color("dcd0ff"))
	Moon.neon(self, B, "PLEASE WAIT TO BE SEATED", 92.0, 7.6, -6.0, Moon.NEON_C, 0.0, true)
	# trays drifting in the void behind
	for i in 9:
		var tx := 8.0 + i * 11.0
		Moon.box(B, Vector3(tx, 4.0 + sin(i * 1.7) * 2.0, -9.0 - (i % 3) * 3.0), Vector3(3.2, 0.25, 2.0), TRAY, Vector3(sin(i) * 20.0, 0, cos(i * 2.0) * 14.0))
		Moon.ball(B, Vector3(tx + 0.6, 4.4 + sin(i * 1.7) * 2.0, -9.0 - (i % 3) * 3.0), 0.5, ALIEN[i % ALIEN.size()])


func _part_b() -> void:
	# the counter run (1.8 m step up) with conveyor belts on top
	Kit.label(self, "THE KITCHEN", 110.0, 5.8, -4.0, SOUP)   # QA3: under the skull pill
	Play.conveyor(self, 120.0, 4.2, 10.0, st, 2.5)
	Play.conveyor(self, 133.0, 5.8, 9.0, st, -2.0)
	# boiling pots: stand on the rim and the steam lifts you to the shelf
	for px in [158.0, 176.0]:
		Kit.block(self, px, 0.0, 3.0, 2.2, st, STEEL)
		Moon.cyl(B, Vector3(px + 1.5, 1.1, 0.0), 1.75, 1.6, 2.2, STEEL, Vector3.ZERO, false, 18)
		Moon.cyl(B, Vector3(px + 1.5, 2.22, 0.0), 1.45, 1.45, 0.08, Color("9be33c"), Vector3.ZERO, true, 18)
		for hx in [-1.95, 1.95]:
			Moon.box(B, Vector3(px + 1.5 + hx, 1.6, 0.0), Vector3(0.5, 0.3, 0.5), Color("3a3048"))
		Play.updraft(self, px + 0.5, 2.2, 2.0, 7.0, st, 55.0)
	Kit.platform(self, 155.0, 9.2, 8.0, st)
	Kit.platform(self, 166.0, 7.4, 4.0, st)
	Kit.platform(self, 173.0, 9.2, 8.0, st)
	Kit.platform(self, 184.0, 6.6, 4.0, st)
	Kit.platform(self, 191.0, 4.0, 4.0, st)
	# the soup pit: ladle swing bars over a goo net
	Play.bounce_goo(self, 204.0, 214.0, -2.5, st, 4.8)
	for sx in [204.0, 210.5]:
		Play.swing_bar(self, sx, 7.4, 3.3, st)
		Moon.cyl(B, Vector3(sx, 9.4, -0.6), 0.18, 0.18, 4.0, STEEL, Vector3.ZERO, false, 8)
		Moon.ball(B, Vector3(sx, 11.6, -0.6), 0.9, STEEL, Vector3(1, 0.45, 1))
	Kit.label(self, "SOUP OF THE DAY: YES", 209.0, 4.2, -3.0, SOUP)   # QA3: under the panels


func _part_c() -> void:
	Kit.label(self, "THE LUNCH LINE", 236.0, 8.8, -4.0, Moon.NEON_Y)
	# tray shelves + tray-slide zip lines (the high route over the line)
	Kit.platform(self, 238.0, 2.2, 3.0, st)
	Kit.platform(self, 242.0, 4.2, 4.0, st)
	Play.zipline(self, Vector2(245.0, 6.0), Vector2(272.0, 2.0), st)
	Play.stairs(self, 276.0, 2.2, 2, 3.5, 2.1, 3.0, st)
	Play.zipline(self, Vector2(281.5, 6.1), Vector2(306.0, 2.0), st)
	# lock arena furniture: a sneeze-guard counter you can stand on
	Kit.platform(self, 316.0, 2.4, 6.0, st)
	Kit.platform(self, 330.0, 3.4, 5.0, st)
	Kit.crate(self, 324.0, 0.0, "")


func _part_d() -> void:
	Kit.label(self, "JELLO HALL", 352.0, 9.0, -4.0, JELLO)
	# a jello floor: the whole bowl bounces
	Play.bounce_goo(self, 359.0, 371.0, -2.0, st, 4.2)
	Kit.platform(self, 378.0, 3.0, 4.0, st)
	# fork swing bars over the custard pit (goo net below)
	Play.bounce_goo(self, 395.0, 411.0, -2.5, st, 4.8)
	for sx in [395.5, 402.0, 408.5]:
		Play.swing_bar(self, sx, 7.6, 3.4, st)
		_fork(sx, 7.6)
	# the cracker route: a spring up to crumbling crackers, down at 458
	Play.split_route(self, 420.0, 458.0, 0.0, 6.0, st, "crumblers")
	Play.secret(self, 418.5, 11.4, st, "gem")    # SUPER bounce (X) off the 420 spring
	Kit.fade_tag(Kit.block(self, 462.0, 0.0, 3.0, 1.6, st, JELLO_G))


func _fork(x: float, y: float) -> void:
	Moon.cyl(B, Vector3(x, y + 2.0, -0.6), 0.16, 0.16, 4.0, STEEL, Vector3.ZERO, false, 8)
	Moon.box(B, Vector3(x, y + 4.2, -0.6), Vector3(1.3, 0.3, 0.2), STEEL)
	for k in 4:
		Moon.box(B, Vector3(x - 0.5 + k * 0.33, y + 5.0, -0.6), Vector3(0.12, 1.4, 0.12), STEEL)


func _part_e() -> void:
	Kit.zone(self, "space", Rect2(RUSH_X0, -100.0, RUSH_X1 - RUSH_X0, 300.0))
	Moon.neon(self, B, "LUNCH RUSH", 488.0, 6.6, -6.0, SAUCE, 0.0, true)   # QA3: under the bark box
	Kit.label(self, "jet pods: please share", 488.0, 5.1, -5.9, Color("dcd0ff"))
	# the pod rack
	Moon.box(B, Vector3(488.0, 0.4, -2.6), Vector3(14.0, 0.8, 1.2), STEEL)
	for i in 4:
		Moon.cyl(B, Vector3(482.5 + i * 3.6, 1.6, -2.6), 0.12, 0.12, 2.4, STEEL, Vector3.ZERO, false, 6)
	# floating trays to grab in zero-g (for anyone without a pod)
	for i in 10:
		var tx := 500.0 + i * 11.0
		Kit.platform(self, tx, 4.8 + float((i * 7) % 5) * 1.2, 3.5, st)   # above the pods' flight band


func _part_f() -> void:
	Kit.label(self, "THE DISH PIT", 626.0, 9.0, -4.0, Moon.NEON_C)
	# tipping plates over the dishwater goo net
	Play.bounce_goo(self, 634.0, 660.0, -3.0, st, 5.2)
	Play.tipper(self, 636.0, 0.8, 4.0, st)
	Play.tipper(self, 644.0, 1.6, 4.0, st)
	Play.tipper(self, 652.0, 0.8, 4.0, st)
	# dish stacks, then a cracker bridge (the ground below is the easy way)
	Kit.fade_tag(Kit.block(self, 672.0, 0.0, 3.0, 2.0, st, Color("e8eef6")))   # fades if it hides a hero
	Kit.fade_tag(Kit.block(self, 675.0, 0.0, 3.0, 4.0, st, Color("e8eef6")))   # touching the 2 m stack: two 2 m steps, no 4 m wall
	Play.crumbler(self, 682.0, 5.2, 3.0, st)
	Play.crumbler(self, 687.5, 5.8, 3.0, st)
	Play.crumbler(self, 693.0, 5.2, 3.0, st)
	Kit.platform(self, 698.5, 3.2, 4.0, st)
	# the dish elevator + a tough leap to a 1-UP
	Kit.fade_tag(Play.riser(self, 712.0, 1.0, 3.0, st, 7.0, 3.6))
	Play.secret(self, 719.5, 10.2, st, "life")
	# lock arena perches
	Kit.platform(self, 728.0, 3.0, 5.0, st)
	Kit.platform(self, 748.0, 3.0, 5.0, st)
	Kit.platform(self, 738.0, 5.8, 4.0, st)


func _part_gh() -> void:
	Kit.label(self, "KITCHEN: STAFF ONLY", 806.0, 9.4, -4.0, SAUCE)
	# the arena's back wall: the zoomed-out boss view is wider than the arena, so without it
	# heroes could walk past Madame Munch right to the screen edge
	Kit.block(self, ARENA.end.x, 0.0, 2.0, 30.0, st, Color("3a3048"))
	Kit.platform(self, 790.0, 3.0, 4.0, st)
	Kit.platform(self, 798.0, 5.0, 4.0, st)
	Play.mushroom(self, 812.0, 0.0, st, 4.5)
	# the swinging doors (decor) at the arena mouth
	for dz in [-2.4]:
		Moon.box(B, Vector3(826.0, 4.5, dz), Vector3(0.5, 9.0, 0.8), STEEL)
		Moon.box(B, Vector3(838.0, 4.5, dz), Vector3(0.5, 9.0, 0.8), STEEL)
		Moon.box(B, Vector3(832.0, 9.2, dz), Vector3(12.5, 0.6, 0.8), STEEL)
	Moon.box(B, Vector3(828.5, 4.0, -3.4), Vector3(4.6, 7.0, 0.3), Color("d06060"), Vector3(0, 55, 0))
	Moon.box(B, Vector3(835.5, 4.0, -3.4), Vector3(4.6, 7.0, 0.3), Color("d06060"), Vector3(0, -55, 0))


## GROTTO's M7 friends. nebbie (PLAN 160) and cloche (PLAN 252) moved: the pot steam column
## and the tray zip line ran through those rooms.
func _grottos() -> void:
	var G = load("res://scripts/bs_grotto.gd")
	G.place(self, "nebbie", 100.0, 0.0, "curtain")
	G.place(self, "cloche", 222.0, 0.0, "shaft")
	G.place(self, "rinse", 760.0, 0.0, "crack_wall")
	G.place(self, "nana", 787.0, 0.0, "high_ledge", {"tough": true})


# ------------------------------------------------------------------ decor

func _decor_far() -> void:
	# the kitchen: a background conveyor of planet-meatballs
	Moon.box(B, Vector3(165.0, 10.6, -9.0), Vector3(130.0, 0.6, 2.4), Color("3a3048"))
	Moon.box(B, Vector3(165.0, 10.95, -9.0), Vector3(130.0, 0.1, 2.2), Color("6a5a7a"))
	for i in 18:
		Moon.cyl(B, Vector3(102.0 + i * 7.4, 15.0, -9.0), 0.15, 0.15, 8.0, Color("444"), Vector3.ZERO, false, 6)
	# range hoods and hanging pans
	for hx in [130.0, 167.0, 209.0]:
		Moon.box(B, Vector3(hx, 13.0, -5.0), Vector3(14.0, 1.2, 4.0), STEEL)
		for k in 3:
			Moon.cyl(B, Vector3(hx - 4.0 + k * 4.0, 11.0, -4.0), 0.05, 0.05, 2.4, Color("444"), Vector3.ZERO, false, 4)
			Moon.cyl(B, Vector3(hx - 4.0 + k * 4.0, 9.6, -4.0), 0.9, 0.9, 0.2, Color("3a3048"), Vector3(80, 0, 0), false, 12)
	# the lunch line: a long sneeze-guard counter with alien diners queuing behind it
	Moon.box(B, Vector3(290.0, 0.7, -3.6), Vector3(110.0, 1.4, 1.6), STEEL)
	Moon.box(B, Vector3(290.0, 2.2, -3.0), Vector3(110.0, 0.08, 0.9), Color("bfe8ff"))
	for i in 22:
		var ax := 240.0 + i * 5.0
		var c: Color = ALIEN[i % ALIEN.size()]
		var h := 1.4 + float((i * 5) % 4) * 0.35
		Moon.ball(B, Vector3(ax, h, -5.6), 0.9 + float(i % 3) * 0.2, c, Vector3(1, 1.25, 1))
		Moon.ball(B, Vector3(ax - 0.25, h + 0.4, -4.75), 0.22, Color.WHITE)
		Moon.ball(B, Vector3(ax + 0.25, h + 0.4, -4.75), 0.22, Color.WHITE)
		Moon.ball(B, Vector3(ax - 0.25, h + 0.4, -4.55), 0.1, Color("140a30"))
		Moon.ball(B, Vector3(ax + 0.25, h + 0.4, -4.55), 0.1, Color("140a30"))
		if i % 2 == 0:
			Moon.cyl(B, Vector3(ax, h + 1.5, -5.6), 0.05, 0.05, 1.2, c.darkened(0.3), Vector3(0, 0, 14), false, 4)
			Moon.ball(B, Vector3(ax + 0.15, h + 2.1, -5.6), 0.16, Moon.NEON_Y, Vector3.ONE, true)
		Moon.box(B, Vector3(ax + 0.6, h - 0.3, -4.7), Vector3(1.6, 0.12, 0.9), TRAY, Vector3(0, 0, 4))
	Moon.neon(self, B, "TODAY: SLOP  ...AGAIN", 300.0, 8.4, -7.0, Moon.NEON_Y, 0.0, false)
	# jello hall: wobbly jello cubes
	for i in 10:
		var jx := 352.0 + i * 11.0
		var c2: Color = JELLO if i % 2 == 0 else JELLO_G
		# ART: moulded jellos on plates (were plain cubes); same spots and sizes, decor only
		Art_.into(B["d"], Art_.jello(jx, 0.0, -6.5 - float(i % 2) * 2.0, 3.0, 4.0 + float(i % 3) * 2.0, c2, SAUCE))
	# lunch rush: the big serving hatch
	Moon.box(B, Vector3(548.0, 15.0, -8.0), Vector3(140.0, 1.0, 3.0), STEEL)
	for hx in [480.0, 520.0, 560.0, 600.0]:
		Moon.box(B, Vector3(hx, 7.5, -8.0), Vector3(1.0, 15.0, 3.0), STEEL)
	# dish pit: plate stacks + taps
	for i in 12:
		var dx := 624.0 + i * 11.0
		for k in 4 + (i % 3):
			Moon.cyl(B, Vector3(dx, 0.2 + k * 0.32, -5.0), 1.3, 1.2, 0.26, Color("eef2f8"), Vector3.ZERO, false, 16)
		if i % 3 == 0:
			Moon.cyl(B, Vector3(dx + 4.0, 9.0, -6.0), 0.3, 0.3, 4.0, STEEL, Vector3.ZERO, false, 8)
			Moon.cyl(B, Vector3(dx + 4.6, 7.2, -6.0), 0.3, 0.3, 1.6, STEEL, Vector3(0, 0, 90), false, 8)
	# arena backdrop: a giant serving counter and soup pots
	Moon.box(B, Vector3(862.0, 1.6, -9.0), Vector3(60.0, 3.2, 3.0), STEEL)
	for px in [846.0, 856.0, 868.0]:
		Moon.cyl(B, Vector3(px, 5.2, -10.0), 2.6, 2.4, 4.0, Color("3a3048"), Vector3.ZERO, false, 18)
		Moon.cyl(B, Vector3(px, 7.22, -10.0), 2.3, 2.3, 0.1, SOUP, Vector3.ZERO, true, 18)


func _sky() -> void:
	stars_n = Moon.stars(self, 320, 220.0, 90.0, -150.0, 707)
	# far-away planets, a galaxy swirl, and planet-meatballs rolling along the kitchen belt
	var pl := [[Vector3(0, 18, -120), 9.0, Color("8a4a2e")], [Vector3(-60, 8, -110), 5.0, Color("ffae3a")], [Vector3(50, 28, -125), 4.0, Color("5ac8ff")]]
	for p in pl:
		var n := MeshInstance3D.new()
		n.mesh = Toon.sphere_mesh(float(p[1]), -1.0, 20, 10)
		n.material_override = Toon.mat(p[2], false)
		n.set_meta("off", p[0])
		add_child(n)
		planets.append(n)
	for i in 6:
		var mb := MeshInstance3D.new()
		mb.mesh = Toon.sphere_mesh(1.1 + float(i % 3) * 0.3, -1.0, 12, 6)
		mb.material_override = Toon.mat(MEAT if i % 2 == 0 else Color("6a8ad8"))
		var dot := MeshInstance3D.new()
		dot.mesh = Toon.sphere_mesh(0.5, -1.0, 8, 4)
		dot.material_override = Toon.mat(SAUCE, false)
		dot.position = Vector3(0.6, 0.8, 0.5)
		mb.add_child(dot)
		add_child(mb)
		meatballs.append(mb)
	_process(0.0)


func _process(_dt: float) -> void:
	for i in meatballs.size():
		var mb: Node3D = meatballs[i]
		var u := fposmod(t * 3.0 + float(i) * 22.0, 132.0)
		mb.position = Vector3(100.0 + u, 12.1 + float(i % 3) * 0.3, -9.0)
		mb.rotation.z = -u / 1.2
	if main == null or main.cam == null:
		return
	Moon.follow(stars_n, main.cam, 1.0, Vector3(0, 6.0, 0))
	for n in planets:
		Moon.follow(n, main.cam, 0.95, n.get_meta("off"))


# ------------------------------------------------------------------ events

func _w(x: float, foes: Array) -> Dictionary:
	return {"x": x, "type": "wave", "foes": foes}


func _f(kind: String, x: float, y = null, delay: float = 0.0, elite: bool = false) -> Dictionary:
	var d := {"kind": kind, "x": x, "y": gy(x) if y == null else float(y), "delay": delay}
	if elite:
		d["opts"] = {"elite": true}
	return d


func _sq(kind: String, squad: String, n: int, y: float, delay: float = 0.0, elite: bool = false) -> Dictionary:
	var d := {"kind": kind, "squad": squad, "n": n, "y": y, "delay": delay}
	if elite:
		d["opts"] = {"elite": true}
	return d


func _say(x: float, who: String, text: String) -> Dictionary:
	return {"x": x, "type": "say", "who": who, "text": text}


func _events_ab() -> void:
	events.append_array([
		_say(6.0, "MISSION CONTROL", "Squad... the rift behind the Slop Core opens onto something BIGGER. Readings say it's a... cafeteria? At the edge of the universe?"),
		_say(18.0, "SLOP BARON", "Why is the Slop running AWAY from this place? Oh, I don't like this. I don't like this one bit."),
		_w(20.0, [_f("slop_blob", 32.0), _f("slop_blob", 35.0, null, 0.3), _f("goo_eye", 40.0, 7.0, 0.6), _f("waiter_bot", 44.0, null, 1.0)]),
		{"x": 40.0, "type": "crate", "item": "heavy", "y": 4.6},
		_say(30.0, "THE SLOP ITSELF", "blorp. (that means 'we are SO grounded')"),
		_w(48.0, [_f("goon_grunt", 60.0, 0.0), _f("goo_eye", 64.0, 8.0, 0.4), _f("goon_bazooka", 76.0, null, 0.8), _f("slop_blob", 66.0, -2.2, 1.2)]),
		_w(76.0, [_sq("saucer_swooper", "dive", 4, 9.0)]),
		_w(84.0, [_f("waiter_bot", 96.0, null, 0.0, true), _f("deco_bot", 100.0, null, 0.5), _f("slophead", 104.0, null, 1.0)]),
		{"x": 92.0, "type": "say", "who": "INTERCOM", "text": "Attention, diners! Lunch is served in FIVE minutes. Anyone not in line will BE lunch!"},
		{"x": 98.0, "type": "checkpoint"},
		_say(110.0, "MISSION CONTROL", "Those things on the conveyor belts are PLANETS. Planet-sized MEATBALLS. Whose kitchen IS this?"),
		_w(104.0, [_f("barrel_roller", 128.0, 1.8), _f("waiter_bot", 136.0, 1.8, 0.4), _f("goo_eye", 142.0, 8.0, 0.8), _f("slop_blob", 124.0, 1.8, 1.2)]),
		{"x": 152.0, "type": "crate", "item": "laser", "y": 0.0},
		_say(156.0, "MISSION CONTROL", "Hop on a boiling pot and ride the steam up to the shelf. Do NOT taste anything."),
		_w(150.0, [_f("fuel_blob", 164.0), _f("turret_nest", 170.0, null, 0.3), _f("jet_goon", 176.0, 9.5, 0.6), _f("slop_blob", 184.0, null, 1.0)]),
		_w(186.0, [_f("balloon_goon", 196.0, 9.0), _f("umbrella_goon", 202.0, 10.0, 0.6), _f("goon_grunt", 220.0, null, 1.0, true)]),
		_w(214.0, [_f("mega_blob", 226.0), _f("goo_eye", 222.0, 8.0, 0.6)]),
		{"x": 224.0, "type": "crate", "item": "heart", "y": 0.0},
	])


func _events_cd() -> void:
	events.append_array([
		{"x": 230.0, "type": "checkpoint"},
		_say(236.0, "ALIEN IN LINE", "Hey, no cutting! ...Oh, you're HEROES? Cut away! Grab a tray and slide the rail!"),
		_w(234.0, [_f("slophead", 248.0), _f("deco_bot", 254.0, null, 0.4), _f("waiter_bot", 258.0, null, 0.8, true), _f("goo_eye", 262.0, 9.0, 1.0)]),
		{"x": 262.0, "type": "captive", "item": "flame", "y": 0.0},
		_w(270.0, [_sq("chandelier_bat", "loop", 5, 9.0)]),
		_w(282.0, [_f("goon_bazooka", 296.0), _f("slop_blob", 300.0, null, 0.4), _f("mega_blob", 306.0, null, 1.0)]),
		_say(300.0, "THE SLOP ITSELF", "blorp blorp. (I just want to go back in the fridge.)"),
		{"x": 344.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(344.0, [_f("waiter_bot", 318.0, null, 0.0, true), _f("slophead", 326.0, null, 0.4), _f("goo_eye", 322.0, 9.0, 0.8), _f("deco_bot", 334.0, null, 1.2),
			_f("goon_bazooka", 340.0, null, 2.0), _f("mega_blob", 330.0, null, 3.0), _f("goo_eye", 336.0, 10.0, 3.5, true), _f("jet_goon", 328.0, 10.0, 4.0), _f("slop_blob", 338.0, null, 5.0)]),
		# --- jello hall
		{"x": 350.0, "type": "checkpoint"},
		_say(360.0, "MISSION CONTROL", "Jello floors! Bounce high, or hold DOWN to land. Mind the wobble."),
		_w(356.0, [_f("slop_blob", 366.0, -2.0), _f("goo_eye", 370.0, 8.0, 0.4), _f("jet_goon", 380.0, 9.0, 0.8)]),
		{"x": 380.0, "type": "crate", "item": "goo", "y": 3.0},
		_say(398.0, "SLOP BARON", "Swing on the forks! Don't look down! There's... custard down there."),
		_w(384.0, [_f("laser_drone", 404.0, 10.0), _f("slophead", 418.0, null, 0.5), _f("goo_eye", 412.0, 7.0, 1.0)]),
		_w(422.0, [_f("prop_goon", 434.0, 9.0), _f("balloon_goon", 442.0, 10.0, 0.6), _f("deco_bot", 450.0, null, 0.9, true), _f("turret_nest", 458.0, null, 1.2)]),
		_w(446.0, [_sq("drone_swarmer", "circle", 5, 8.0)]),
		{"x": 466.0, "type": "crate", "item": "heart", "y": 1.6},
	])


func _events_ef() -> void:
	events.append_array([
		{"x": 472.0, "type": "checkpoint"},
		{"x": RUSH_X0 + 4.0, "type": "call", "fn": _rush.bind(true)},
		_say(478.0, "INTERCOM", "LUNCH RUSH! LUNCH RUSH! All servers to the floor! Zero gravity for faster service!"),
		# QA4: two pods, not four (heroes float fine in zero-g, so 1 of 4 got used)
		{"x": 485.6, "type": "vehicle", "kind": "jet_pod", "y": 1.0},
		{"x": 490.4, "type": "vehicle", "kind": "jet_pod", "y": 1.0},
		_say(486.0, "MISSION CONTROL", "Two Jet Pods on the rack! Homing blasters and a boost roll. Climb in with TRIANGLE and FLY!"),
		{"x": 497.0, "type": "captive", "item": "rocket", "y": 0.0},   # no crates in the rush: they wall in the pods
		_w(500.0, [_sq("swoop_jet", "v", 5, 9.0)]),
		_w(514.0, [_sq("saucer_swooper", "dive", 5, 7.0, 0.0, true)]),
		_w(528.0, [_f("zerog_floater", 540.0, 6.0), _f("laser_drone", 546.0, 9.0, 0.4), _f("zerog_floater", 552.0, 3.0, 0.8)]),
		_w(540.0, [{"kind": "slop_blimp", "x": 560.0, "y": 8.5, "delay": 0.0, "opts": {"elite": true}}]),
		_say(544.0, "SLOP BARON", "A GOLDEN SLOP BLIMP?! That's MY blimp! She's been using it as a GRAVY BOAT!"),
		{"x": 560.0, "type": "checkpoint"},
		_w(560.0, [_sq("drone_swarmer", "circle", 6, 10.0)]),
		_w(574.0, [_sq("chandelier_bat", "loop", 5, 6.0, 1.0)]),
		{"x": 616.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(616.0, [_f("zerog_floater", 596.0, 5.0), _f("laser_drone", 604.0, 9.0, 0.4, true), _f("jet_goon", 610.0, 10.0, 1.0), _f("zerog_floater", 590.0, 8.0, 2.0),
			_f("mini_ufo", 600.0, 11.0, 3.0, true), _f("jet_goon", 594.0, 7.0, 4.0), _f("laser_drone", 612.0, 4.0, 5.0)]),
		{"x": RUSH_X1 + 4.0, "type": "call", "fn": _rush.bind(false)},
		_say(624.0, "INTERCOM", "Please return your trays and jet pods to the rack. Thank you, valued diners!"),
		{"x": 626.0, "type": "checkpoint"},
		{"x": 630.0, "type": "crate", "item": "heart", "y": 0.0},
		# --- dish pit
		_say(634.0, "MISSION CONTROL", "The dish pit. Those plates TIP, so keep moving. The goo net below will bounce you back up."),
		_w(630.0, [_f("slop_blob", 642.0, -3.0), _f("slop_blob", 648.0, -3.0, 0.4), _f("goo_eye", 652.0, 6.0, 0.8), _f("goon_bazooka", 670.0, null, 1.2)]),
		_w(664.0, [_f("barrel_roller", 686.0), _f("deco_bot", 690.0, null, 0.4), _f("slophead", 696.0, null, 0.8, true), _f("goo_eye", 700.0, 9.0, 1.2)]),
		{"x": 690.0, "type": "captive", "item": "spread", "y": 0.0},
		_say(700.0, "SLOP BARON", "Wait. The Slop was LEFTOVERS?! I conquered half a planet with somebody's old LUNCH?!"),
		_say(712.0, "THE SLOP ITSELF", "blorp. (Mom is gonna be SO mad.)"),
		_w(700.0, [_f("para_trooper", 712.0, 12.0), _f("prop_goon", 718.0, 9.0, 0.6), _f("goon_grunt", 720.0, null, 1.0)]),
		{"x": 758.0, "type": "lock", "w": 36.0, "until": "clear"},
		# QA4: one mega_blob per lock (contact deaths); the elite is a goo_eye now
		_w(758.0, [_f("goo_eye", 750.0, 9.0, 0.0, true), _f("waiter_bot", 740.0, null, 0.4, true), _f("goon_bazooka", 754.0, null, 1.0), _f("goo_eye", 736.0, 10.0, 1.4),
			_f("slophead", 730.0, null, 2.2), _f("deco_bot", 746.0, null, 3.0, true), _f("slop_blob", 742.0, null, 4.0), _f("jet_goon", 738.0, 11.0, 5.0), _f("mega_blob", 732.0, null, 2.6)]),
	])


func _events_gh() -> void:
	events.append_array([
		{"x": 762.0, "type": "checkpoint"},
		_say(770.0, "INTERCOM", "Who's making that racket in my kitchen? Come in, dearies. I've saved you a seat. ON A PLATE."),
		_w(770.0, [_f("slop_blob", 784.0), _f("goo_eye", 790.0, 8.0, 0.4), _f("waiter_bot", 796.0, null, 0.8, true), _sq("saucer_swooper", "dive", 4, 10.0, 1.2)]),
		{"x": 788.0, "type": "crate", "item": "heart", "y": 0.0},
		_w(800.0, [_f("goon_grunt", 812.0), _f("goon_bazooka", 818.0, null, 0.5), _f("slophead", 822.0, null, 1.0)]),
		_say(806.0, "MISSION CONTROL", "That's HER. Madame Munch, the Cosmic Lunch Lady. Shoot her FACE when she leans in to sniff!"),
		{"x": 818.0, "type": "crate", "item": "rocket", "y": 0.0},
		_say(826.0, "SLOP BARON", "I would like to speak to the MANAGER! ...She IS the manager? Oh no. Oh no no no."),
		{"x": 830.0, "type": "checkpoint"},
		{"x": 834.0, "type": "crate", "item": "heavy", "y": 0.0},
		{"x": 836.0, "type": "cam", "zoom": 1.2, "x0": ARENA.position.x - 22.0, "x1": END_X + 40.0},   # QA3: was 1.6 (heroes ~50 px)
		{"x": ARENA.end.x, "type": "boss", "id": "true", "arena": ARENA},
		{"x": ARENA.end.x - 0.05, "type": "call", "fn": _boss_focus},   # with the boss lock (the locked view ends at exactly end.x)
		_say(ARENA.end.x + 0.5, "MISSION CONTROL", "GOLD STARS FOR EVERYONE! Squad... you just saved the universe's lunch break."),
		{"x": END_X, "type": "end"},
	])


## Madame Munch is ~17 m tall: lean the framing up over the whole arena (floor to her hairnet).
var _focus_id := -1

func _boss_focus() -> void:
	if main != null and main.cam != null and main.cam.has_method("add_focus"):
		# QA3: tighter (was 50 x 22 m, heroes ~50 px): 2 m spare on both sides, her hat just
		# under the HUD panels
		# QA7 V-2: tighter again (heroes were ~45-55 px): floor to just over her face (13.8 m);
		# the top of her hairnet may tuck under the panels. The lock still shows the whole 36 m.
		_focus_id = main.cam.add_focus(Rect2(ARENA.position.x + 3.0, ARENA.position.y, ARENA.size.x - 6.0, 15.5), 1.0)


## LUNCH RUSH on/off: night-sky look in, and on the way out every Jet Pod goes back on the rack.
func _rush(on: bool) -> void:
	Kit.env(self, st_rush if on else st)
	if main == null:
		return
	var h = main.get("hud")
	if h != null and h.has_method("flash"):
		h.flash("LUNCH RUSH!" if on else "TRAYS BACK, PLEASE!", SAUCE if on else Moon.NEON_C)
	main.shake(0.3)
	if on:
		return
	for v in get_tree().get_nodes_in_group("bs_vehicle"):
		if is_instance_valid(v) and str(v.get("kind")) == "jet_pod":
			if v.has_method("eject_all"):
				v.eject_all()
			if main.get("fx") != null:
				main.fx.confetti((v as Node3D).global_position, 12)
			v.queue_free()


# ------------------------------------------------------------------ safety

var _lock_cap := -1.0e9

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not started or cleared or main == null:
		return
	if _focus_id >= 0 and boss_done and main.cam != null and main.cam.has_method("remove_focus"):
		main.cam.remove_focus(_focus_id)   # let the view roll on to the end
		_focus_id = -1
	if not _lock.is_empty() and main.cam != null and main.cam.locked:
		if _lock_cap < -1.0e8:
			_lock_cap = maxf(main.cam.cx, (main.cam.lock_x0 + main.cam.lock_x1) * 0.5)
		main.cam.cx = minf(main.cam.cx, _lock_cap)
	else:
		_lock_cap = -1.0e9
	if _lock.is_empty():
		return
	var until = _lock.get("until", "clear")
	if until is String and until == "clear" and t - _lock_t > 8.0:
		var r: Rect2 = main.screen_rect().grow(-0.5)
		var late := t - _lock_t > 30.0
		for e in get_tree().get_nodes_in_group("bs_enemy"):
			if not is_instance_valid(e):
				continue
			var p3 := (e as Node3D).global_position
			if late or not r.has_point(Vector2(p3.x, p3.y)) or p3.x < main.cam.lock_x0 + 1.5:
				e.queue_free()


# ------------------------------------------------------------------ ART (visual only)

const Art_ = preload("res://scripts/bs_art.gd")

## set-dressing vignettes behind the play plane on this mission's Kit.ground runs
func _art_dress() -> void:
	Kit.Art.dress(self, -60.0, END_X, "station", 0.8)
