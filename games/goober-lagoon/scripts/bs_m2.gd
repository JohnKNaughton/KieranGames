extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 2 (LEVELS-A): THE ABYSS TRENCH.
## Gear up in the Slop Squad sub dock, hop into Bubble Subs, ride an auto-scrolling
## swim down a glowing trench, storm the Baron's sunken cargo ship on foot (an air
## pocket), drop down the ledges of the Abyss, and face the Baron's pet angler.
## The whole mission is underwater (default medium "water") except the dock and the
## ship's hold (air zones).
## Sections (x): dock -60..46 | moon door + slope 46..112 | auto-scroll trench 112..330
##   | sunken cargo ship 330..470 | the Drop (ledges, y -20 -> -90) 480..576
##   | abyss floor 576..640 | angler lair (boss) 640..676

const D = preload("res://scripts/bs_biome_city.gd")
const BB = preload("res://scripts/bs_biome_beach.gd")
const BT = preload("res://scripts/bs_biome_trench.gd")

const END_X := 720.0
const BOSS_ARENA := Rect2(640.0, -90.0, 36.0, 18.0)
const SHIP_X0 := 352.0
const SHIP_X1 := 456.0
const SHIP_Y := -20.0
const DECK_Y := -10.5

var st: Dictionary
var sd: Dictionary
var items: Array = []
var _lock_age := 0.0
## playground toys + routes placed (D.t_* record them, tests read them)
var surfs: Array = []
var toys: Array = []
var routes: Array = []
var grottos: Array = []
var _gulper: Node3D = null
## the Drop: [x0, x1, y]
## CORE (QA4 X2): the HUD's GO arrow points down the Drop (bs_hud.go_way)
var go_dirs := [[478.0, 576.0, "down"]]
const LEDGES := [[480.0, 492.0, -20.0], [492.0, 506.0, -30.0], [506.0, 520.0, -40.0], [520.0, 534.0, -50.0],
	[534.0, 548.0, -60.0], [548.0, 562.0, -70.0], [562.0, 576.0, -80.0]]


func _init() -> void:
	title = "THE ABYSS TRENCH"
	subtitle = "deep, dark, and full of slop"
	music = "m2"
	length = END_X
	spawn = Vector3(3.0, 0.3, 0)
	biome = "trench"
	default_medium = "water"


func build_steps() -> Array:
	st = Kit.style("trench")
	sd = st.duplicate()
	sd["ground"] = Color("4a5866")
	sd["top"] = Color("ffd23f")
	sd["plat"] = Color("5a6878")
	sd["plat_top"] = Color("ffd23f")
	sd["rock"] = Color("5a6878")
	return [
		func(): Kit.env(self, st),
		_backdrops,
		_dock,
		_trench_a,
		_trench_b,
		_ship,
		_drop,
		_abyss,
		_toys,
		_grottos,
		_cams,
		_events,
		_swim_cap,
		func(): BT.bubbles(self),
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
		func(): _gulper = BB.chaser(self, "gulper"),
		func(): BT.blackout(self, 248.0, 300.0, -40.0, 8.0),
	]


# ================================================================== helpers

func _crate(x: float, y: float, item: String = "", hp: float = 3.0) -> void:
	Kit.crate(self, x, y, item, hp)
	if item != "":
		items.append([item, x, y])


static func _f(kind: String, x: float, y: float, delay: float = 0.0, opts: Dictionary = {}) -> Dictionary:
	return {"kind": kind, "x": x, "y": y, "delay": delay, "opts": opts.duplicate()}


## Waves never pop in mid-screen: a foe placed left of the trigger x (the camera's right
## edge when it fires, or inside a lock arena) drops in from above the screen instead
## (flyers keep their hover height via home_y); eels and drippers start at the right edge.
const AIR_SELF := ["gull_rider", "chandelier_bat", "manta_swooper", "swoop_jet", "drone_swarmer", "saucer_swooper", "slop_blimp", "goon_carrier", "moon_mothership"]
## no SLOP+ crown: foes in the Gulper chase and the pre-arena stay plain
const NE := {"elite": false}
const FLYERS := ["balloon_goon", "prop_goon", "slop_gull", "angler_slop", "jelly_mine", "sub_goon", "jet_goon", "laser_drone", "zerog_floater", "mini_ufo", "goo_eye"]


func _wave(x: float, foes: Array) -> void:
	for f in foes:
		var fd: Dictionary = f
		var k := str(fd["kind"])
		var fx := float(fd["x"])
		var fy := float(fd["y"])
		if fd.has("squad") or AIR_SELF.has(k):
			continue   # squadrons + airships fly in from the right edge on their own
		if k == "torpedo_eel":
			fd["x"] = maxf(fx, x + 2.0)
		elif k == "ceiling_dripper":
			fd["x"] = maxf(fx, x - 1.5)
		elif fx < x:
			var o: Dictionary = (fd["opts"] as Dictionary).duplicate()
			if FLYERS.has(k):
				o["home_y"] = fy
			fd["y"] = fy + 13.0
			o["awake"] = true
			fd["opts"] = o
	events.append({"x": x, "type": "wave", "foes": foes})


func _say(x: float, who: String, text: String) -> void:
	events.append({"x": x, "type": "say", "who": who, "text": text})


func _cp(x: float) -> void:
	events.append({"x": x, "type": "checkpoint"})


func _captive(x: float, y: float, item: String) -> void:
	events.append({"x": x, "type": "captive", "item": item, "y": y})
	items.append([item, x, y])


# ================================================================== build

func _backdrops() -> void:
	for seg in [[-60.0, 330.0, -12.0], [300.0, 500.0, -22.0], [470.0, END_X + 40.0, -92.0]]:
		var off := Node3D.new()
		off.position = Vector3(0, float(seg[2]), 0)
		add_child(off)
		Kit.backdrop(off, st, float(seg[0]), float(seg[1]), "trench")
		D.tame_backdrop_floor(off, float(seg[0]), float(seg[1]))
	var gb := D.batch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for i in 22:
		var x := rng.randf_range(40.0, END_X)
		var y := -6.0 - (x / END_X) * 70.0 + rng.randf_range(-6.0, 14.0)
		BT.jelly_ghost(gb, x, y, rng.randf_range(-36.0, -26.0), rng.randf_range(0.8, 1.8), [BT.GLOW_A, BT.GLOW_B, BT.GLOW_C][i % 3])
	D.glow_out(self, gb, 1.4)
	BT.light_shafts(self, 50.0, 300.0, 6.0)


func _dock() -> void:
	Kit.ground(self, -60.0, 46.0, 0.0, sd)
	Kit.zone(self, "air", Rect2(-60.0, -6.0, 106.0, 60.0))
	var b := D.batch()
	var gb := D.batch()
	BT.dock(b, gb, -60.0, 46.0, 0.0)
	# docking cradles under the subs + barrels and a tool rack
	for x in [10.0, 19.0]:
		D.box(b, Vector3(4.4, 0.5, 2.4), Vector3(x, 0.25, -1.6), BT.HAZ)
	D.out(self, b, true, "Dock")
	D.glow_out(self, gb, 2.2)
	var ab := D.batch()
	D.box(ab, Vector3(0.2, 12.0, 7.0), Vector3(46.0, 6.0, -0.8), Color("5af0ff"))
	D.alpha_out(self, ab, 0.18)
	D.t_plat(self, 26.0, 2.4, 5.0, sd)
	_crate(28.0, 2.4, "heavy")
	_crate(36.0, 0.0, "gem")
	Kit.barrel(self, 40.0, 0.0)
	Kit.label(self, "SLOP SQUAD SUB DOCK", 0.0, 8.5, -4.2, Color("ffd23f"))
	Kit.label(self, "MOON DOOR", 44.0, 10.6, -1.0, Color("5af0ff"))
	Kit.label(self, "SUBS: PRESS TRIANGLE.\nNO SWIMMING IN THE SUBS.", 14.0, 5.0, -4.2, Color("ffffff")).font_size = 40


func _trench_a() -> void:
	Kit.ground(self, 46.0, 72.0, 0.0, st)
	Kit.slope(self, 72.0, 0.0, 110.0, -14.0, st)
	Kit.ground(self, 110.0, 150.0, -14.0, st)
	Kit.slope(self, 150.0, -14.0, 160.0, -10.0, st)
	Kit.ground(self, 160.0, 190.0, -10.0, st)
	Kit.fade_tag(Kit.block(self, REEFS[0][0], -10.0, 3.0, 5.0, st, BT.ROCK_L))   # fades if a swimmer is behind it
	Kit.slope(self, 190.0, -10.0, 198.0, -16.0, st)
	_crate(140.0, -14.0, "gem")
	var b := D.batch()
	var gb := D.batch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	var x := 50.0
	while x < 200.0:
		var gy := _floor_at(x)
		BT.glow_coral(b, gb, x, gy, rng.randf_range(-3.2, -2.2), rng.randf_range(0.8, 1.4), [BT.GLOW_A, BT.GLOW_B, BT.GLOW_C][int(x) % 3])
		BT.kelp(b, x + 3.0, gy, rng.randf_range(-6.0, -4.0), rng.randf_range(5.0, 12.0))
		BT.spire(b, gb, x + 5.0, gy - 2.0, rng.randf_range(-14.0, -9.0), rng.randf_range(8.0, 18.0))
		x += rng.randf_range(7.0, 11.0)
	D.out(self, b, true, "TrenchA")
	D.glow_out(self, gb, 2.2)
	D.fish_school(self, 90.0, -4.0, -6.0, 6, 26.0, Color("ffb04a"))
	D.fish_school(self, 170.0, -2.0, -10.0, 5, 30.0, Color("5af0ff"))
	Kit.label(self, "THE ABYSS TRENCH\n(NO LIFEGUARD ON DUTY)", 120.0, -5.0, -8.0, Color("4fffd0")).font_size = 56   # (under the panels + bark box)


func _trench_b() -> void:
	Kit.ground(self, 198.0, 250.0, -16.0, st)
	Kit.fade_tag(Kit.block(self, REEFS[1][0], -16.0, 4.0, 7.0, st, BT.ROCK_L))   # fades if a swimmer is behind it
	Kit.slope(self, 250.0, -16.0, 270.0, -20.0, st)
	# ART (QA7 V-18): a greyer steel floor for the hold run, so the purple goons stand out on it
	var sh: Dictionary = st.duplicate()
	sh["ground"] = Color("4e5660")
	sh["top"] = Color("97a0aa")
	Kit.ground(self, 270.0, 480.0, -20.0, sh)
	_crate(214.0, -16.0, "spread")
	var b := D.batch()
	var gb := D.batch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	var x := 200.0
	while x < 340.0:
		var gy := _floor_at(x)
		BT.glow_coral(b, gb, x, gy, rng.randf_range(-3.2, -2.2), rng.randf_range(0.8, 1.5), [BT.GLOW_B, BT.GLOW_A, BT.GLOW_C][int(x) % 3])
		BT.kelp(b, x + 4.0, gy, rng.randf_range(-6.0, -4.0), rng.randf_range(6.0, 14.0))
		BT.spire(b, gb, x + 2.0, gy - 2.0, rng.randf_range(-15.0, -9.0), rng.randf_range(10.0, 22.0), 2.6)
		x += rng.randf_range(7.0, 11.0)
	# a giant slop-covered anchor stuck in the sea floor (the ship is close)
	D.cyl(b, 0.5, 0.5, 14.0, Vector3(300.0, -13.0, -6.0), BT.RUST, Vector3(0, 0, 14))
	D.ring(b, 3.0, 3.8, Vector3(298.5, -19.0, -6.0), BT.RUST, Vector3(90, 0, 0))
	D.out(self, b, true, "TrenchB")
	D.glow_out(self, gb, 2.2)
	D.fish_school(self, 240.0, -8.0, -8.0, 6, 30.0, Color("ff7ad9"))


func _ship() -> void:
	Kit.zone(self, "air", Rect2(SHIP_X0, SHIP_Y - 0.6, SHIP_X1 - SHIP_X0, DECK_Y - 0.8 - (SHIP_Y - 0.6)))
	var b := D.batch()
	var gb := D.batch()
	BT.ship_hull(b, gb, SHIP_X0, SHIP_X1, SHIP_Y, DECK_Y)
	BT.container(b, 366.0, SHIP_Y, -3.0, Color("c8323a"))
	BT.container(b, 410.0, SHIP_Y, -3.2, Color("2a7ac8"))
	BT.container(b, 440.0, SHIP_Y, -3.0, Color("e8a02a"))
	BT.container(b, 388.0, SHIP_Y + 2.6, -3.4, Color("3a9a4a"))
	D.out(self, b, true, "Ship")
	D.glow_out(self, gb, 2.2)
	# solid crates-of-crates to hop on (1.8 m: an easy jump)
	Kit.block(self, 375.0, SHIP_Y, 5.0, 1.8, st, Color("c8323a"))
	Kit.block(self, 396.0, SHIP_Y, 6.0, 1.8, st, Color("2a7ac8"))
	Kit.block(self, 428.0, SHIP_Y, 5.0, 1.8, st, Color("e8a02a"))
	D.t_plat(self, 416.0, SHIP_Y + 3.8, 6.0, sd)
	_crate(368.0, SHIP_Y, "rocket")
	_crate(398.0, SHIP_Y + 1.8, "heart")
	_crate(430.0, SHIP_Y + 1.8, "flame")
	Kit.barrel(self, 392.0, SHIP_Y)
	Kit.barrel(self, 420.0, SHIP_Y)
	Kit.barrel(self, 421.3, SHIP_Y)
	Kit.label(self, "S.S. MIRACLE SLOP", 404.0, DECK_Y + 1.7, 2.2, Color("f4ead2"))   # ART (QA7 V-16): 1.5 lower, out of the HUD band
	Kit.label(self, "AIR POCKET\n(SMELLS LIKE SLOP)", 362.0, SHIP_Y + 6.2, -3.8, Color("ffd23f")).font_size = 40
	Kit.label(self, "CARGO HOLD", 430.0, SHIP_Y + 5.6, -2.6, Color("ff7a5a"))


func _drop() -> void:
	for L in LEDGES:
		Kit.ground(self, float(L[0]), float(L[1]), float(L[2]), st)
	var b := D.batch()
	var gb := D.batch()
	for i in LEDGES.size():
		var L: Array = LEDGES[i]
		var x0 := float(L[0])
		var y := float(L[2])
		BT.glow_coral(b, gb, x0 + 6.0, y, -2.6, 1.2, [BT.GLOW_A, BT.GLOW_B, BT.GLOW_C][i % 3])
		BT.spire(b, gb, x0 + 2.0, y - 10.0, -9.0, 18.0, 3.0)
		D.ball(gb, 0.35, Vector3(x0 + 0.3, y - 0.5, 2.3), Color("4fffd0"))   # ledge marker lights
	# a whole reef wall of glowing junk down the cliff (the camera sees every depth here)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	for i in 46:
		var cx := rng.randf_range(476.0, 590.0)
		var cy := rng.randf_range(-96.0, -14.0)
		var cz := rng.randf_range(-10.5, -6.0)
		match i % 4:
			0:
				D.ball(b, rng.randf_range(1.5, 3.5), Vector3(cx, cy, -10.8), BT.ROCK_L.lerp(BT.ROCK, rng.randf()), Vector3(1.4, 0.8, 0.6), 8)
			1:
				BT.glow_coral(b, gb, cx, cy, cz, rng.randf_range(1.0, 2.0), [BT.GLOW_A, BT.GLOW_B, BT.GLOW_C][i % 3])
			2:
				BT.kelp(b, cx, cy, cz, rng.randf_range(4.0, 9.0))
			3:
				D.box(b, Vector3(rng.randf_range(4.0, 8.0), 0.8, 3.0), Vector3(cx, cy, -9.5), BT.ROCK_L)
				D.ball(gb, 0.3, Vector3(cx, cy + 0.6, -8.0), [BT.GLOW_A, BT.GLOW_B, BT.GLOW_C][i % 3])
	# the cliff face behind the drop
	var cb := D.batch()   # unshaded: no stray shadow bands across the big wall
	D.box(cb, Vector3(110.0, 90.0, 2.0), Vector3(530.0, -50.0, -12.0), Color("141330"))
	# ART (QA7 V-13): a ragged rock edge on both sides, so the cliff's straight vertical seam
	# no longer reads as a wall across the chase
	var er := RandomNumberGenerator.new()
	er.seed = 1413
	for ex in [475.0, 585.0]:
		var ey := -94.0
		while ey < -6.0:
			var sgn := -1.0 if ex < 500.0 else 1.0
			D.ball(cb, er.randf_range(2.0, 4.2), Vector3(ex + sgn * er.randf_range(-0.5, 2.2), ey, -12.2), Color("141330").lerp(Color("1c1a40"), er.randf()), Vector3(1.0, 1.3, 0.3), 8)
			ey += er.randf_range(3.0, 5.5)
	D.glow_out(self, cb, 1.0)
	for i in 9:
		D.box(gb, Vector3(0.3, 14.0, 0.1), Vector3(486.0 + i * 11.0, -30.0 - i * 6.5, -10.9), [BT.GLOW_A, BT.GLOW_C, BT.GLOW_B][i % 3] * 0.6, Vector3(0, 0, 25.0 - (i % 3) * 20.0))
	D.out(self, b, true, "Drop")
	D.glow_out(self, gb, 2.4)
	_crate(526.0, -50.0, "gem")
	D.fish_school(self, 505.0, -28.0, -5.0, 6, 26.0, Color("4fffd0"))
	D.fish_school(self, 560.0, -70.0, -5.0, 6, 26.0, Color("ff7ad9"))
	Kit.label(self, "THE DROP", 488.0, -12.0, -4.0, Color("4fffd0"))
	D.fish_school(self, 530.0, -46.0, -6.0, 5, 24.0, Color("8a7aff"))


func _abyss() -> void:
	Kit.ground(self, 576.0, END_X + 30.0, -90.0, st)
	_crate(586.0, -90.0, "rocket")
	var b := D.batch()
	var gb := D.batch()
	# giant whale-bone ribs over the lair + glowing vents
	for i in 7:
		var x := 600.0 + i * 12.0
		D.ring(b, 9.0, 10.0, Vector3(x, -90.0, -7.0), Color("d8d0c0").darkened(0.3), Vector3(0, 90, 0))
	for x in [584.0, 606.0, 628.0, 652.0, 672.0, 696.0]:
		BT.glow_coral(b, gb, x, -90.0, -2.8, 1.5, BT.GLOW_B if int(x) % 2 == 0 else BT.GLOW_A)
		D.ball(gb, 0.6, Vector3(x + 3.0, -89.6, -4.0), Color("ff7a3a"), Vector3(1.6, 0.4, 1.0))
	D.out(self, b, true, "Abyss")
	D.glow_out(self, gb, 2.4)
	Kit.label(self, "THE ANGLER'S LAIR\n(KNOCK FIRST)", 632.0, -80.0, -4.0, Color("ff7ad9")).font_size = 56


## Nobody swims off into the empty blue: above ~7 m over the local floor the water
## turns to "air" (you drop straight back in), so the camera always shows the sea floor.
const SWIM_CAP := 5.5


## reef rocks you must swim over: [x0, x1, top_y]
const REEFS := [[176.0, 179.0, -5.0], [222.0, 226.0, -9.0]]


func _cap_floor(x: float) -> float:
	if x < 330.0:
		var f := _floor_at(x)
		for r in REEFS:
			if x > float(r[0]) - 6.0 and x < float(r[1]) + 3.0:
				f = maxf(f, float(r[2]))
		return f
	if x < 480.0:
		return SHIP_Y   # over the ship the cap sits under the deck: you go in through the breach
	for L in LEDGES:
		if x < float(L[1]):
			return float(L[2])
	if x > 598.0 and x < 614.0:
		return -87.0   # a little headroom over Glimmer's grotto
	return -90.0


func _swim_cap() -> void:
	# raw cap = local floor (or reef top) + SWIM_CAP; after a drop it only eases down
	# (0.45 m per m), so a swimmer sinks gently instead of falling through air.
	var step := 2.0
	var x := 46.0
	var prev := -1e9
	var x_start := x
	var cur := 1e9
	while x < END_X + 30.0:
		var raw := ceilf(maxf(_cap_floor(x), _cap_floor(x + step))) + SWIM_CAP
		var c := maxf(raw, prev - 0.45 * step)
		c = snappedf(c, 0.5)
		prev = c
		if absf(c - cur) > 0.01:
			if cur < 1e8:
				Kit.zone(self, "air", Rect2(x_start, cur, x - x_start, 400.0))
			x_start = x
			cur = c
		x += step
	Kit.zone(self, "air", Rect2(x_start, cur, x - x_start, 400.0))
	# the ship's air pocket stays air (re-added so it wins)
	Kit.zone(self, "air", Rect2(SHIP_X0, SHIP_Y - 0.6, SHIP_X1 - SHIP_X0, DECK_Y - 0.8 - (SHIP_Y - 0.6)))


func _floor_at(x: float) -> float:
	if x < 72.0:
		return 0.0
	if x < 110.0:
		return lerpf(0.0, -14.0, (x - 72.0) / 38.0)
	if x < 150.0:
		return -14.0
	if x < 160.0:
		return lerpf(-14.0, -10.0, (x - 150.0) / 10.0)
	if x < 190.0:
		return -10.0
	if x < 198.0:
		return lerpf(-10.0, -16.0, (x - 190.0) / 8.0)
	if x < 250.0:
		return -16.0
	if x < 270.0:
		return lerpf(-16.0, -20.0, (x - 250.0) / 20.0)
	return -20.0


# ================================================================== playground (toys, routes, secrets)
## Main path stays forgiving (you swim most of it; every high route drops you back on it).
## Split routes: DOCK CRANE + ZIP (5..31), CARGO BELTS (383..413), WHALE RIBS (579..600).
## Tough secrets: MOON-DOOR LINTEL (tipper jump, 40), KELP CUBBY (crumbler + kelp rope, 396),
## CURRENT CUBBY (swim against a current, 500), plus Postie Octavia's hidden shaft (ship)
## and Glimmer behind the slop curtain (abyss).

func _toys() -> void:
	var s := sd.duplicate()
	s["goo"] = Color("ff7ad9")
	s["mush"] = Color("ff7ad9")      # jellyfish bounce pads
	s["accent"] = Color("ffd23f")
	var sw := st.duplicate()
	sw["mush"] = Color("ff9ae8")
	sw["goo"] = Color("4fffd0")
	sw["plat"] = Color("d8d0c0").darkened(0.2)
	sw["plat_top"] = Color("f4ead2")
	# --- DOCK CRANE: climb the crane chain to the catwalk, zip line down to the subs' far side
	D.t_route(self, "dock crane zip", 5.0, 31.0, 2.4)
	D.t_chain(self, 5.0, 6.5, 0.6, s)
	D.t_plat(self, 5.6, 6.5, 7.0, s)
	D.t_zip(self, Vector2(12.0, 8.3), Vector2(25.0, 4.6), s, 0.0)
	# MOON-DOOR LINTEL secret: a wobbly tipper, then a long jump up onto the door frame
	D.t_tipper(self, 33.4, 4.6, 3.0, s)
	D.t_secret(self, "moon-door lintel", 40.0, 6.9, s, "life")
	var b := D.batch()
	D.box(b, Vector3(0.5, 9.0, 0.5), Vector3(3.9, 4.5, -1.4), BT.HAZ)
	D.box(b, Vector3(4.0, 0.5, 0.5), Vector3(5.6, 8.8, -1.4), BT.HAZ)
	D.out(self, b, true, "DockCrane")
	# --- trench: bubble updrafts + jellyfish bounce pads (fun boosts while the current pushes)
	for ux in [131.0, 206.0, 284.0]:
		D.t_updraft(self, ux, _floor_at(ux), 2.0, 4.6, sw, 40.0)
	D.t_mushroom(self, 168.0, -10.0, sw, 4.0, 2.6, 1.0)
	D.t_mushroom(self, 244.0, -16.0, sw, 4.0, 2.6, 1.0)
	# --- CARGO BELTS (ship hold, air): conveyor -> crumbler -> tipper -> crumbler -> catwalk
	D.t_route(self, "cargo belts", 383.0, 413.0, SHIP_Y + 4.2)
	D.t_conveyor(self, 383.0, SHIP_Y + 3.8, 6.0, s, 2.5)
	D.t_crumbler(self, 391.2, SHIP_Y + 4.4, 2.2, s)
	D.t_tipper(self, 397.5, SHIP_Y + 4.6, 4.0, s)
	D.t_crumbler(self, 403.5, SHIP_Y + 4.4, 2.2, s)
	D.t_plat(self, 407.5, SHIP_Y + 4.2, 5.0, s)
	# KELP CUBBY secret: a kelp rope hangs through a hole in the deck
	D.t_chain(self, 394.2, SHIP_Y + 7.1, SHIP_Y + 4.8, s, "vine")
	D.t_secret(self, "kelp cubby", 396.0, SHIP_Y + 7.1, s, "heart")
	# CAPTAIN'S SHELF secret (tough jump): off the catwalk's end onto one wobbly crumbler,
	# then a long hop up to a shelf under the deck with a 1-UP. Miss it and you just land in the hold.
	D.t_crumbler(self, 424.6, SHIP_Y + 5.6, 1.2, s)
	D.t_secret(self, "captain's shelf", 429.6, SHIP_Y + 7.2, s, "life")
	# --- CURRENT CUBBY (the Drop): a cave in the cliff with a current pushing you out
	D.t_wind(self, Rect2(494.0, -29.0, 9.0, 5.0), Vector2(-5.5, 0.0), sw)
	D.t_secret(self, "current cubby", 500.5, -28.0, sw, "gem")
	var cb := D.batch()
	D.box(cb, Vector3(10.0, 0.8, 2.0), Vector3(498.5, -22.6, -2.2), BT.ROCK_L)
	D.box(cb, Vector3(10.0, 0.8, 2.0), Vector3(498.5, -28.8, -2.2), BT.ROCK_L)
	D.out(self, cb, true, "CurrentCubby")
	# --- WHALE RIBS (abyss): a jellyfish pad up onto the ribs, a crumbling rib, back down
	D.t_route(self, "whale ribs", 577.0, 598.0, -87.2)
	D.t_mushroom(self, 577.8, -90.0, sw, 3.0, 2.6, 1.0)
	D.t_plat(self, 580.5, -87.2, 6.0, sw)
	D.t_crumbler(self, 588.5, -86.8, 2.4, sw)
	D.t_plat(self, 593.0, -87.2, 4.5, sw)
	_crate(595.0, -87.2, "heart")
	# the abyss floor is a forgiving bounce net? no need: it's water (you sink slowly)


func _sub_blimp() -> void:
	# the airship mini-boss: the Baron's blimp, refitted as a sub-blimp (drops sub goons)
	var E = load("res://scripts/bs_enemies.gd")
	if E == null:
		return
	var sr: Rect2 = main.screen_rect() if main != null else Rect2()
	var e: Node3D = E.spawn("slop_blimp", Vector3(sr.end.x + 6.0, -9.0, 0), {"awake": true, "parent": self})
	if e != null and e.get("spec") is Dictionary:
		var sp: Dictionary = (e.get("spec") as Dictionary).duplicate()
		sp["drops"] = ["sub_goon", "angler_slop"]
		e.set("spec", sp)


func _grottos() -> void:
	# GROTTO's plan, adjusted: Postie Octavia's room is a SHAFT room 5.6 up (subs pass
	# under it: tall rides only collide with their lower 3.2 m), Glimmer's curtain room sits
	# 3.8 up for the same reason (spare subs swim through the abyss).
	D.t_grotto(self, "octavia", 354.0, SHIP_Y, "shaft", {"h": 5.6})
	var gl := D.t_grotto(self, "glimmer", 604.0, -90.0, "curtain", {"h": 3.8})
	# QA: swimmers over Glimmer's roof vanished behind its front trim. Fade the house shell
	# while a hero is up at roof height outside the room (inside the room it stays solid).
	if gl != null:
		var rf := RoofFade.new()
		rf.g = gl
		add_child(rf)


func _cams() -> void:
	Kit.cam_zone(self, Rect2(-14.0, -2.0, 60.0, 22.0), 1.2)     # dock crane + zip
	Kit.cam_zone(self, Rect2(228.0, -30.0, 100.0, 40.0), 1.25)  # the sub-blimp crossing
	Kit.cam_zone(self, Rect2(476.0, -96.0, 102.0, 90.0), 1.15)  # the Drop (tall)
	Kit.cam_zone(self, Rect2(576.0, -92.0, 24.0, 20.0), 1.1)    # whale ribs


# ================================================================== set pieces
## THE GULPER CHASE (x 538..634): halfway down the Drop the Grand Gulper wakes up early and
## chases the squad to her lair. Auto-scroll pushes (no damage); her giant mouth sits behind
## the play plane at the left edge; at the lair she swims round to face you as the boss.

func _gulper_on() -> void:
	if _gulper != null:
		_gulper.start()
	if main != null and main.cam != null:
		main.cam.shake(0.3)


func _gulper_off() -> void:
	if _gulper != null:
		_gulper.stop()


## The Drop: a wave placed inside the camera's current view (see the QA4 note in _events).
func _drop_wave(spec: Array) -> void:
	if main == null:
		return
	var r: Rect2 = main.screen_rect()
	var foes: Array = []
	for a in spec:
		var y := r.position.y + r.size.y * float(a[2])
		foes.append({"kind": String(a[0]), "x": r.end.x - float(a[1]), "y": y, "delay": float(a[3]), "opts": (a[4] as Dictionary).merged({"home_y": y})})
	run_event({"x": r.end.x, "type": "wave", "foes": foes})


func _ins(e: Dictionary) -> void:
	var x := float(e["x"])
	var i := events.size()
	while i > 0 and float(events[i - 1].get("x", 0.0)) > x:
		i -= 1
	events.insert(i, e)


func _set_piece_events() -> void:
	# LIGHTS OUT: the trench goes pitch black, only lures (and the squad) glow
	_ins({"x": 246.0, "type": "say", "who": "HQ", "text": "Who turned off the ocean?!"})
	_ins({"x": 262.0, "type": "say", "who": "SLOP", "text": "boo."})
	_ins({"x": 268.0, "type": "wave", "foes": [_f("angler_slop", 284.0, -12.0, 0.0, NE)]})
	_ins({"x": 302.0, "type": "say", "who": "HQ", "text": "Lights back on. Nobody look at me, I was scared."})
	_ins({"x": 536.0, "type": "say", "who": "BARON", "text": "Oh no. She's up early. And HUNGRY. Swim, Squad, SWIM!"})
	_ins({"x": 538.0, "type": "cam", "mode": "auto_x", "speed": 3.0})
	_ins({"x": 538.0, "type": "call", "fn": _gulper_on})
	_ins({"x": 576.0, "type": "say", "who": "HQ", "text": "Big teeth behind you! Keep going, it's slower than it looks!"})
	# QA4: the chase was over in ~9 s; it now runs on across the abyss floor to x634
	# (~20 s) with a jelly-mine slalom and a last sprint past Glimmer's grotto
	_ins({"x": 596.0, "type": "say", "who": "BARON", "text": "Mind the jellies! She LOVES jellies. Well. She loves everything."})
	_ins({"x": 634.0, "type": "cam", "mode": "x"})
	_ins({"x": 634.0, "type": "call", "fn": _gulper_off})
	# pacing: a surprise per section + quirky radio
	_ins({"x": 34.0, "type": "wave", "foes": [_f("balloon_goon", 42.0, 8.0, 0.4)]})
	_ins({"x": 36.0, "type": "say", "who": "SLOP", "text": "blub."})
	_ins({"x": 134.0, "type": "say", "who": "HQ", "text": "Bubble columns give you a lift. Saying 'wheee' is optional."})
	_ins({"x": 288.0, "type": "wave", "foes": [{"kind": "manta_swooper", "squad": "dive", "n": 4, "x": 300.0, "y": -12.0, "delay": 0.0, "opts": {}}]})
	_ins({"x": 384.0, "type": "say", "who": "BARON", "text": "Those belts are for CARGO! Stop riding my belts!"})
	_ins({"x": 404.0, "type": "wave", "foes": [_f("slop_crab", 412.0, SHIP_Y + 8.0), _f("slop_crab", 415.0, SHIP_Y + 8.5, 0.3),
		_f("slop_crab", 418.0, SHIP_Y + 8.0, 0.6)]})
	_ins({"x": 406.0, "type": "say", "who": "HQ", "text": "Crabs in the rafters! Why is it always crabs?"})
	_ins({"x": 484.0, "type": "say", "who": "HQ", "text": "Down we go. Mind the jellies. And the eels. Mind everything."})
	_ins({"x": 600.0, "type": "say", "who": "HQ", "text": "She went back to her lair. Probably to floss. Catch your breath!"})


# ================================================================== events

func _events() -> void:
	events = []
	events.append({"x": 10.0, "type": "vehicle", "kind": "bubble_sub", "y": 0.6})
	events.append({"x": 19.0, "type": "vehicle", "kind": "bubble_sub", "y": 0.6})
	_say(8.0, "HQ", "The Baron's hiding in the Abyss Trench. Hop in a Bubble Sub with TRIANGLE!")
	_wave(30.0, [_f("goon_grunt", 38.0, 0.0), _f("goon_grunt", 42.0, 0.0, 0.8)])
	_say(40.0, "BARON", "The Abyss Trench is MY trench. I named it. Well, I renamed it.")
	_wave(56.0, [_f("slop_crab", 68.0, 0.0), _f("jelly_mine", 78.0, -3.0, 0.4), _f("torpedo_eel", 98.0, -6.0, 1.2)])
	_cp(100.0)
	events.append({"x": 112.0, "type": "cam", "mode": "auto_x", "speed": 3.2})
	_say(114.0, "HQ", "Current's got us! Keep moving and keep shooting!")
	_wave(125.0, [_f("angler_slop", 135.0, -8.0), _f("jelly_mine", 140.0, -6.0, 0.3), _f("jelly_mine", 143.0, -10.0, 0.6)])
	_wave(150.0, [_f("torpedo_eel", 165.0, -4.0), _f("torpedo_eel", 168.0, -7.0, 0.6), _f("sub_goon", 172.0, -4.0, 1.0)])
	_captive(162.0, -10.0, "laser")
	_wave(166.0, [{"kind": "manta_swooper", "squad": "sine", "n": 5, "x": 180.0, "y": -5.0, "delay": 0.0, "opts": {}}])
	_wave(185.0, [_f("jelly_mine", 192.0, -5.0), _f("jelly_mine", 196.0, -11.0), _f("jelly_mine", 200.0, -7.0),
		_f("jelly_mine", 204.0, -3.0), _f("angler_slop", 210.0, -9.0, 0.6)])
	_cp(198.0)
	_wave(215.0, [_f("sub_goon", 228.0, -6.0), _f("torpedo_eel", 232.0, -11.0, 0.8), _f("slop_crab", 230.0, -16.0)])
	events.append({"x": 228.0, "type": "call", "fn": _sub_blimp})
	_say(230.0, "BARON", "The Lady Sloppington goes UNDERWATER too! She's a sub-blimp now!")
	_say(236.0, "BARON", "Jellies! Eels! Anglers! I collect them. Like stamps. Angry stamps.")
	_wave(245.0, [_f("angler_slop", 258.0, -9.0), _f("angler_slop", 262.0, -13.0, 1.0), _f("jelly_mine", 255.0, -11.0)])
	_wave(275.0, [_f("sub_goon", 290.0, -12.0), _f("torpedo_eel", 292.0, -15.0, 0.5), _f("torpedo_eel", 295.0, -9.0, 1.2)])
	_say(300.0, "BARON", "That's my cargo ship! It's full of Miracle Slop! Don't touch anything!")
	_cp(310.0)
	events.append({"x": 334.0, "type": "cam", "mode": "x"})
	_wave(338.0, [_f("slop_crab", 346.0, SHIP_Y), _f("angler_slop", 345.0, -13.0, 0.4)])
	_say(356.0, "HQ", "An air pocket! Hop out and stretch your legs.")
	_cp(360.0)
	_wave(362.0, [_f("goon_grunt", 372.0, SHIP_Y), _f("goon_grunt", 377.0, SHIP_Y + 1.8, 0.4), _f("slop_crab", 381.0, SHIP_Y, 0.8)])
	_wave(392.0, [_f("goon_bazooka", 402.0, SHIP_Y + 1.8), _f("goon_grunt", 406.0, SHIP_Y, 0.5)])
	# --- mini-arena: the cargo hold
	events.append({"x": 446.0, "type": "lock", "w": 34.0, "until": "clear"})
	_say(446.0, "BARON", "Goons! Defend the slop! It's very expensive slop!")
	_wave(446.0, [
		_f("goon_grunt", 438.0, SHIP_Y), _f("goon_bazooka", 430.0, SHIP_Y + 1.8, 0.3), _f("slop_crab", 420.0, SHIP_Y, 1.0),
		_f("goon_grunt", 444.0, SHIP_Y, 3.0), _f("goon_grunt", 418.0, SHIP_Y + 3.8, 4.0), _f("slop_tank", 441.0, SHIP_Y, 6.0),
		_f("slop_crab", 436.0, SHIP_Y, 7.0)])
	_captive(452.0, SHIP_Y, "goo")
	events.append({"x": 468.0, "type": "vehicle", "kind": "bubble_sub", "y": SHIP_Y + 0.6})
	events.append({"x": 476.0, "type": "vehicle", "kind": "bubble_sub", "y": SHIP_Y + 0.6})
	_cp(470.0)
	_say(478.0, "HQ", "Spare subs! Then down we go. Waaay down.")
	# QA4: the Drop's foes used to spawn 6-20 m under the camera (1 kill a run): the camera
	# trails the squad's dive. They are now placed against the live view when the wave fires
	# ([kind, metres in from the right edge, height in the view 0=bottom..1=top, delay, opts]).
	events.append({"x": 490.0, "type": "call", "fn": _drop_wave.bind([["jelly_mine", 5.0, 0.35, 0.0, {}], ["jelly_mine", 9.0, 0.2, 0.0, {}], ["torpedo_eel", 1.5, 0.3, 0.5, {}]])})
	events.append({"x": 515.0, "type": "call", "fn": _drop_wave.bind([["angler_slop", 4.0, 0.3, 0.0, {}], ["jelly_mine", 8.0, 0.18, 0.0, {}], ["torpedo_eel", 1.5, 0.25, 0.5, {}]])})
	_captive(540.0, -60.0, "heavy")
	events.append({"x": 540.0, "type": "call", "fn": _drop_wave.bind([["sub_goon", 3.0, 0.3, 0.0, NE], ["jelly_mine", 7.0, 0.2, 0.0, {}], ["angler_slop", 4.0, 0.15, 1.0, NE]])})
	_cp(548.0)
	_wave(562.0, [{"kind": "manta_swooper", "squad": "loop", "n": 5, "x": 580.0, "y": -82.0, "delay": 0.0, "opts": {}}])
	_wave(565.0, [_f("slop_crab", 580.0, -90.0), _f("slop_crab", 584.0, -90.0, 0.3), _f("angler_slop", 590.0, -82.0, 0.0, NE), _f("torpedo_eel", 600.0, -84.0, 1.0)])
	_wave(588.0, [_f("jelly_mine", 604.0, -83.0), _f("jelly_mine", 609.0, -78.0, 0.3), _f("jelly_mine", 614.0, -85.0, 0.6),
		_f("jelly_mine", 620.0, -79.0, 0.9), _f("jelly_mine", 625.0, -84.0, 1.2)])   # the slalom
	_wave(612.0, [_f("angler_slop", 622.0, -84.0, 0.0, NE), _f("sub_goon", 628.0, -86.0, 0.6, NE)])
	_cp(632.0)
	_say(632.0, "BARON", "Meet my pet! She's a little shy. And a little ENORMOUS.")
	events.append({"x": BOSS_ARENA.end.x, "type": "boss", "id": "angler", "arena": BOSS_ARENA})
	events.append({"x": BOSS_ARENA.end.x + 8.0, "type": "end"})
	_set_piece_events()


# ================================================================== anti-softlock guards
## 1) A "clear" lock waits for every live foe. If something got stuck off screen
##    (fell in a hole, wedged in a wall), free it after a while so the camera can't hang.
## 2) An invisible wall at a lock's right edge, so nobody wanders out of an arena
##    (the camera follows a pushy hero even while locked). Removed when the lock ends.
## 3) A boss that started dying but got bumped into another state still finishes dying.

var _barrier: StaticBody3D = null
var _boss_dying_t := 0.0


func on_event(e: Dictionary) -> bool:
	var ty := str(e.get("type", ""))
	if ty == "lock":
		_add_barrier(float(e.get("x", 0.0)))
	elif ty == "boss":
		var ar: Rect2 = e.get("arena", Rect2())
		_add_barrier(ar.end.x if ar.size.x > 0.0 else float(e.get("x", 0.0)))
	return false


func _add_barrier(x: float) -> void:
	if _barrier != null and is_instance_valid(_barrier):
		_barrier.queue_free()
	_barrier = StaticBody3D.new()
	_barrier.name = "LockBarrier"
	_barrier.collision_layer = 1
	_barrier.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.0, 80.0, 8.0)
	cs.shape = sh
	_barrier.add_child(cs)
	add_child(_barrier)
	_barrier.global_position = Vector3(x + 0.1, ground_y(x - 1.0) + 39.6, 0)


func _physics_process(delta: float) -> void:
	super(delta)
	if _lock.is_empty() or main == null:
		_lock_age = 0.0
		if _barrier != null and is_instance_valid(_barrier):
			_barrier.queue_free()
		_barrier = null
	else:
		_lock_age += delta
		# hold the view on the arena (the camera follow can creep right while locked)
		var cam = main.cam
		if cam != null and bool(cam.get("locked")):
			var mid := (float(cam.lock_x0) + float(cam.lock_x1)) * 0.5
			if float(cam.cx) > mid + 0.5:
				cam.cx = mid + 0.5
		if _lock_age >= 25.0:
			var r: Rect2 = main.screen_rect()
			for e in get_tree().get_nodes_in_group("bs_enemy"):
				if not is_instance_valid(e) or e.is_in_group("bs_boss") or e.get_script() == null:
					continue
				if not (e is Node3D) or str(e.get_script().resource_path).ends_with("bs_foe_part.gd"):
					continue
				var p: Vector3 = (e as Node3D).global_position
				if _lock_age > 60.0 or not r.grow(1.0).has_point(Vector2(p.x, p.y)):
					e.queue_free()
	if boss != null and is_instance_valid(boss) and bool(boss.get("dying")):
		var bst := str(boss.get("state"))
		if bst != "dying" and bst != "gone":
			_boss_dying_t += delta
			if _boss_dying_t > 1.0 and boss.has_method("go"):
				boss.go("dying")
				_boss_dying_t = 0.0
		else:
			_boss_dying_t = 0.0


## test hook (BS_ELITE=<0..1>): force SLOP+ elite odds for fairness playtests
func on_begin() -> void:
	super()
	var ec := OS.get_environment("BS_ELITE")
	if ec != "" and main != null and main.get("mods") is Dictionary:
		main.mods["elite_chance"] = float(ec)
		main.mods["enemy_hp"] = 1.5
		main.mods["enemy_speed"] = 1.15
		main.mods["enemy_fire_rate"] = 1.2


## fades a grotto's house shell while a hero is near its roof but not inside the room
class RoofFade extends Node:
	var g: Node3D
	var _geo: Array = []
	var _a := 0.0

	func _physics_process(delta: float) -> void:
		if g == null or not is_instance_valid(g):
			return
		var room = g.get("room")
		if not (room is Rect2):
			return
		var r: Rect2 = room
		var main := get_tree().get_first_node_in_group("bs_main")
		if main == null:
			return
		var near := false
		var roof := Rect2(r.position.x - 1.2, r.end.y - 0.6, r.size.x + 2.4, 3.2)
		for p in main.living_players():
			var pp: Vector3 = (p as Node3D).global_position
			var c := Vector2(pp.x, pp.y + 0.9)
			if roof.has_point(c) and not r.has_point(c):
				near = true
		var want := 0.65 if near else 0.0
		if is_equal_approx(want, _a) and (want == 0.0):
			return
		_a = move_toward(_a, want, delta * 3.0)
		if _geo.is_empty():
			var st := g.get_node_or_null("Static")
			if st != null:
				for gi in st.find_children("*", "GeometryInstance3D", true, false):
					_geo.append(gi)
		for gi in _geo:
			if is_instance_valid(gi):
				(gi as GeometryInstance3D).transparency = _a


# ------------------------------------------------------------------ ART (visual only)

## set-dressing vignettes behind the play plane on this mission's Kit.ground runs
func _art_dress() -> void:
	Kit.Art.dress(self, -60.0, END_X, "trench", 1.0)
