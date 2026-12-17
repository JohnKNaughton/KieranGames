extends "res://scripts/bs_mission.gd"
## BIOSLOP chapter D1, id 8 (LEVELS-A): THE DUNE SEA  (working title, see WRITING_NEEDED.md)
## The Baron's slop tanker crash-lands the squad on a desert world: the slop sea has dried
## into dunes. Cross open sand between rock islands without waking the worm, use THUMPERs to
## feed the Baron's goons to OLD MOUTHY, wreck a spice harvester crawler, ride a spice-blow
## geyser up a mesa, then ride Old Mouthy himself through the Baron's harvester convoy.
##
## WORM SIGN (the chapter's rule, kid-fair):
##   - walking on OPEN SAND fills a hero's rhythm meter (about 3 s of steady walking);
##   - hopping breaks your rhythm (each jump off sand knocks the meter down a lot);
##   - rocks, platforms and rides are safe (the meter drains fast there);
##   - a full meter = WORM SIGN: a ripple chases the hero for 2 s with a big "!";
##     reach a rock (or a ride) and it gives up;
##   - otherwise Old Mouthy CHOMPS up out of the sand: the hero is tossed high and dizzy,
##     never hurt. Foes standing next to the chomp get eaten.
## Sections (x): crash rock -40..44 | dune field 44..185 | rock 185..207 | crawler field 207..300
##   | rock + Dusty's grotto 300..352 | spice field 352..455 (geyser 442) | mesa 455..560
##   | dune field 2 572..714 | Old Mouthy ride + convoy 714..900 | end rock 900..960

const D = preload("res://scripts/bs_biome_city.gd")
const Toon = preload("res://scripts/toon.gd")

const END_X := 960.0
const ROCK_Y := 2.0
const MESA_Y := 9.0
const MESA_X0 := 455.0
const MESA_X1 := 560.0
## rock islands: [x0, x1] (top at ROCK_Y, with 2.5 m ramps both sides that count as rock)
const ROCKS := [[-40.0, 44.0], [78.0, 92.0], [118.0, 130.0], [150.0, 162.0], [185.0, 205.0],
	[240.0, 248.0], [272.0, 280.0], [302.0, 318.0], [326.0, 352.0], [380.0, 390.0], [410.0, 420.0],
	[440.0, 452.0], [600.0, 612.0], [640.0, 650.0], [680.0, 692.0], [714.0, 730.0], [900.0, 960.0]]
const RAMP := 2.5
const SAND_T := 3.2            # seconds of steady walking on sand before worm sign
const WARN_T := 2.0            # seconds of warning before the chomp (arcade 1.7)
const HOP_BREAK := 0.38        # each hop off the sand knocks the meter down this much
const THUMPERS := [98.0, 626.0]

var st: Dictionary
var sr: Dictionary             # rock style
var items: Array = []
var surfs: Array = []
var toys: Array = []
var routes: Array = []
var grottos: Array = []
var _lock_age := 0.0
var _barrier: StaticBody3D = null

# worm sign state per hero slot: {m, warn, was_ground, rip (Node3D), bang (Label3D)}
var worm: Dictionary = {}
var chomps := 0                # tests/bots: how many worm-sign chomps happened
var warnings := 0
var thumps := 0                # thumpers used
var _thumpers: Array = []      # [Node3D post, used(bool)]
var _jaws_live: Array = []          # live jaws visuals [node, t, dur, x, depth]
var _geyser_t := 0.0

# finale
var finale := ""               # "" | "board" | "ride" | "off" | "done"
var finale_t := 0.0
var mouthy: Node3D = null
var _last_x := 0.0
var _stall_t := 0.0
var convoy: Array = []
var _convoy_hp0 := 1.0
var _net_t: Dictionary = {}
const RIDE_SPEED := 5.0
const FIN_X0 := 738.0          # where Old Mouthy surfaces
const FIN_STOP := 888.0        # where everybody hops off (end rock starts at 897.5)


func _init() -> void:
	title = "THE DUNE SEA"
	subtitle = "walk without rhythm"
	music = "dune"
	length = END_X
	spawn = Vector3(4.0, ROCK_Y + 0.3, 0)
	biome = "desert"


func build_steps() -> Array:
	st = Kit.style("desert")
	if String(st.get("backdrop", "hills")) == "hills":
		# (placeholder until ART's desert style lands)
		st.merge({"sky_top": Color("4f86d0"), "sky_bot": Color("ffd9a0"), "fog": Color("f0cc96"),
			"sun": Color(1.0, 0.94, 0.8), "sun_energy": 1.15, "ground": Color("d99a4e"), "top": Color("f3c978"),
			"rock": Color("8a4f34"), "plat": Color("7a4a2e"), "plat_top": Color("e09a52"), "wall": Color("9a6a4a"),
			"trim": Color("fff0c0"), "accent": Color("ff8a2a"), "bg_near": Color("d8995a"), "bg_mid": Color("c98a62"),
			"bg_far": Color("e8b888"), "backdrop": "rocks"}, true)
	sr = Kit.Art.rock_style(st)
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -60.0, END_X + 40.0),
		_terrain,
		_crash_site,
		_decor,
		_mesa,
		_geyser,
		_signs,
		_grottos,
		_cams,
		_events,
		_dress,
		func(): Kit.finish(self),
	]


# ================================================================== helpers

func _crate(x: float, y: float, item: String = "", hp: float = 3.0) -> void:
	Kit.crate(self, x, y, item, hp)
	if item != "":
		items.append([item, x, y])


static func _f(kind: String, x: float, y: float, delay: float = 0.0, opts: Dictionary = {}) -> Dictionary:
	return {"kind": kind, "x": x, "y": y, "delay": delay, "opts": opts.duplicate()}


const NE := {"elite": false}
const FLYERS := ["balloon_goon", "prop_goon", "slop_gull", "jet_goon", "laser_drone", "thopter_goon", "harvester_drone"]


## Waves never pop in mid-screen: a foe placed left of the trigger x drops in from above.
func _wave(x: float, foes: Array) -> void:
	for f in foes:
		var fd: Dictionary = f
		var k := str(fd["kind"])
		var fx := float(fd["x"])
		var fy := float(fd["y"])
		if fd.has("squad"):
			continue
		if fx < x:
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


func _rock_at(x: float) -> bool:
	for r in ROCKS:
		if x >= float(r[0]) - RAMP and x <= float(r[1]) + RAMP:
			return true
	return false


## open sand under x (not a rock island, not the mesa)
func sand_at(x: float) -> bool:
	if x < -30.0 or x > 900.0:
		return false
	if x >= MESA_X0 - 0.5 and x <= MESA_X1 + 12.0:
		return false
	return not _rock_at(x)


# ================================================================== terrain

func _terrain() -> void:
	# the sand floor everywhere (rocks sit on top of it)
	Kit.ground(self, -60.0, MESA_X0, 0.0, st)
	Kit.ground(self, 572.0, END_X + 40.0, 0.0, st)
	for r in ROCKS:
		var x0 := float(r[0])
		var x1 := float(r[1])
		if x0 > -39.0:
			Kit.slope(self, x0 - RAMP, 0.0, x0, ROCK_Y, sr)
		if x1 < 959.0:
			Kit.slope(self, x1, ROCK_Y, x1 + RAMP, 0.0, sr)
		Kit.ground(self, x0, x1, ROCK_Y, sr, 3.0)
		routes.append([Vector2(x0, ROCK_Y), Vector2(x1, ROCK_Y)])
	# dune humps behind the play plane (looks like a sea of sand, not a floor)
	var b := D.batch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	for i in 70:
		var x := rng.randf_range(-50.0, END_X + 30.0)
		var w := rng.randf_range(8.0, 18.0)
		D.ball(b, w * 0.5, Vector3(x, -w * 0.32, rng.randf_range(-9.0, -5.0)), (st["top"] as Color).darkened(rng.randf_range(0.0, 0.12)), Vector3(1.0, 0.36, 0.5))
	D.out(self, b, false, "Dunes")
	# rock islands: a pale rim stripe + boulders so they read as SAFE stone
	var rb := D.batch()
	for r in ROCKS:
		var x0 := float(r[0])
		var x1 := maxf(x0 + 1.0, minf(float(r[1]), 958.0))
		for k in int((x1 - x0) / 7.0) + 1:
			var bx := x0 + 1.5 + k * 7.0
			if bx < x1 - 1.0:
				D.ball(rb, rng.randf_range(0.8, 1.4), Vector3(bx, ROCK_Y + 0.2, rng.randf_range(-2.6, -2.0)), (st["rock"] as Color).lightened(rng.randf_range(0.0, 0.15)), Vector3(1.2, 0.8, 1.0))
	D.out(self, rb, true, "RockDress")


func _dress() -> void:
	# ART's background vignettes (behind the plane), kept clear of Dusty's grotto
	Kit.Art.dress(self, -40.0, 335.0, "desert", 0.6)
	Kit.Art.dress(self, 345.0, 960.0, "desert", 0.6)


func _crash_site() -> void:
	# the Baron's slop tanker, nose-first in the sand: a hull chunk + scattered drums
	var b := D.batch()
	var hull := Color("6f7f8c")
	D.box(b, Vector3(14.0, 5.0, 5.0), Vector3(-14.0, ROCK_Y + 2.2, -4.6), hull, Vector3(0, 0, -9))
	D.box(b, Vector3(14.4, 0.6, 5.2), Vector3(-14.0, ROCK_Y + 4.6, -4.6), Color("9be33c"), Vector3(0, 0, -9))
	D.prism(b, Vector3(5.0, 5.0, 5.0), Vector3(-4.6, ROCK_Y + 1.0, -4.6), hull.darkened(0.15), Vector3(0, 0, -100))
	D.cyl(b, 0.6, 0.8, 3.0, Vector3(-18.0, ROCK_Y + 6.0, -4.6), Color("3a3f48"))
	for i in 4:
		D.ball(b, 0.6, Vector3(-18.0 + i * 0.5, ROCK_Y + 8.0 + i * 1.1, -4.8), Color(0.5, 0.5, 0.52), Vector3.ONE * (1.0 + i * 0.25))
	D.out(self, b, true, "Wreck")
	Kit.prop(self, "wreck", 2.0, ROCK_Y, -3.2, 1.0)
	Kit.label(self, "S.S. MIRACLE SLOP\n(PARKED)", -14.0, ROCK_Y + 2.4, -2.0, Color("9be33c")).font_size = 44
	Kit.barrel(self, 12.0, ROCK_Y)
	_crate(24.0, ROCK_Y, "spread")
	_crate(25.4, ROCK_Y, "")


func _decor() -> void:
	# spice piles (orange mounds) + bleached bones + a few cacti-ish rock fingers
	var b := D.batch()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2088
	for x in [358.0, 371.0, 396.0, 404.0, 427.0, 433.0]:
		Kit.prop(self, "spice_pile", x, 0.0, -3.0)
	for i in 20:
		var x := rng.randf_range(-20.0, 900.0)
		D.ball(b, rng.randf_range(0.6, 1.3), Vector3(x, 0.0, rng.randf_range(-3.2, -2.2)), (st["top"] as Color).darkened(0.08), Vector3(1.6, 0.6, 1.0))
	for x in [160.0, 420.0, 690.0]:
		for k in 5:
			D.cyl(b, 0.12, 0.16, 1.8, Vector3(x + k * 0.6, 0.5 + sin(k) * 0.3, -2.8), Color("f4ead2"), Vector3(0, 0, 70 - k * 25))
	D.out(self, b, true, "SpiceDress")
	# moisture vaporators on the rocks (a little nod; any desert needs them)
	for x in [36.0, 200.0, 344.0, 606.0, 720.0]:
		var vb := D.batch()
		D.cyl(vb, 0.25, 0.35, 3.0, Vector3(x, ROCK_Y + 1.5, -2.4), Color("dfe3e8"))
		for k in 3:
			D.ring(vb, 0.3, 0.55, Vector3(x, ROCK_Y + 1.0 + k * 0.8, -2.4), Color("9aa3ad"), Vector3(90, 0, 0))
		D.out(self, vb, true, "Vaporator")


func _mesa() -> void:
	# a big rock mesa: you get up by the spice geyser (or the ledges), and slide down a dune
	Kit.block(self, MESA_X0, 0.0, MESA_X1 - MESA_X0, MESA_Y, sr)
	routes.append([Vector2(MESA_X0, MESA_Y), Vector2(MESA_X1, MESA_Y)])
	Kit.slope(self, MESA_X1, MESA_Y, 572.0, 0.0, st)   # the big dune slide down
	# backup ledges up the mesa's left face (for anyone who misses the geyser)
	for p in [[446.0, 4.0, 3.0], [449.6, 6.0, 3.0], [452.6, 8.0, 2.6]]:
		D.t_plat(self, p[0], p[1], p[2], st)
	# an arch + ruins on top
	var b := D.batch()
	D.box(b, Vector3(1.6, 6.0, 1.6), Vector3(492.0, MESA_Y + 3.0, -3.0), (st["rock"] as Color).lightened(0.1))
	D.box(b, Vector3(1.6, 6.0, 1.6), Vector3(502.0, MESA_Y + 3.0, -3.0), (st["rock"] as Color).lightened(0.1))
	D.box(b, Vector3(12.0, 1.6, 1.8), Vector3(497.0, MESA_Y + 6.6, -3.0), (st["rock"] as Color).lightened(0.15))
	D.out(self, b, true, "Arch")
	D.t_plat(self, 476.0, MESA_Y + 3.0, 5.0, st)
	D.t_plat(self, 528.0, MESA_Y + 3.2, 5.0, st)
	_crate(478.0, MESA_Y + 3.0, "laser")
	_crate(510.0, MESA_Y, "heart")


func _geyser() -> void:
	# the spice-blow geyser: a vent that always throws you up onto the mesa, with a plume
	D.t_spring(self, 443.0, ROCK_Y, MESA_Y + 4.0 - ROCK_Y, st)
	var b := D.batch()
	D.ring(b, 0.7, 1.4, Vector3(443.0, ROCK_Y + 0.05, 0.0), Color("ff8a2a"), Vector3.ZERO)
	D.out(self, b, true, "Vent")
	Kit.label(self, "SPICE BLOW\n(hop on, hold on)", 437.0, ROCK_Y + 5.0, -2.2, Color("ffb04a")).font_size = 44


func _signs() -> void:
	var cols := Color("ffe04a")
	var s1 := Kit.label(self, "WALK WITHOUT\nRHYTHM", 33.0, ROCK_Y + 4.4, -2.0, cols)
	s1.font_size = 56
	_board(33.0, ROCK_Y + 4.4, 6.4, 2.0)
	var s2 := Kit.label(self, "ROCKS = SAFE\nSAND = WORM", 84.5, ROCK_Y + 4.2, -2.0, Color("fff0c0"))
	s2.font_size = 48
	_board(84.5, ROCK_Y + 4.2, 6.0, 1.9)
	Kit.label(self, "HOP TO BREAK\nYOUR RHYTHM", 192.0, ROCK_Y + 4.4, -2.0, cols).font_size = 48
	_board(192.0, ROCK_Y + 4.4, 6.0, 1.9)
	Kit.label(self, "SPICE HARVESTING\nZONE", 306.0, ROCK_Y + 4.6, -2.4, Color("ff8a2a")).font_size = 48
	_board(306.0, ROCK_Y + 4.6, 6.6, 1.9, -2.6)
	Kit.label(self, "THE DUNE SEA\n(no swimming)", 606.0, ROCK_Y + 4.4, -2.4, Color("fff0c0")).font_size = 44
	_board(606.0, ROCK_Y + 4.4, 5.6, 1.8, -2.6)


func _board(x: float, y: float, w: float, h: float, z: float = -2.2) -> void:
	Toon.box(self, Vector3(w, h, 0.2), Color(0.12, 0.08, 0.1), Vector3(x, y, z), Vector3.ZERO, false)


func _grottos() -> void:
	var g := D.t_grotto(self, "dusty", 340.0, ROCK_Y, "curtain")
	if g != null:
		grottos.append(g)


func _cams() -> void:
	Kit.cam_zone(self, Rect2(436.0, -2.0, 30.0, 26.0), 1.2)    # the geyser arc onto the mesa
	Kit.cam_zone(self, Rect2(556.0, -2.0, 20.0, 22.0), 1.1)    # the dune slide


# ================================================================== events

func _events() -> void:
	var TR2 := {"swarm": 2}
	var TR3 := {"swarm": 3}
	# crash site
	_say(6.0, "HQ", "Squad? SQUAD! You crashed on a desert planet. The slop sea dried up into dunes!")
	_say(30.0, "DUNE BUDDY", "Psst. Strangers. The sand is LISTENING. Walk without rhythm!")
	_wave(40.0, [_f("goon_grunt", 52.0, 0.0), _f("spice_cultist", 58.0, 0.0, 0.6)])
	# dune field 1
	_wave(70.0, [_f("sand_trout", 72.0, 0.0, 0.0, TR2), _f("thopter_goon", 90.0, 7.0, 1.0)])
	_say(90.0, "DUNE BUDDY", "See that THUMPER? Touch it and Old Mouthy comes to lunch. Not on US. Hopefully.")
	_wave(100.0, [_f("goon_grunt", 110.0, 0.0), _f("spice_cultist", 114.0, 0.0, 0.3), _f("goon_bazooka", 120.0, ROCK_Y, 0.6),
		_f("spice_cultist", 116.0, 0.0, 1.0), _f("goon_grunt", 112.0, 0.0, 1.6), _f("spice_cultist", 110.0, 0.0, 2.2)])
	_captive(126.0, ROCK_Y, "heart")
	_wave(140.0, [_f("thopter_goon", 152.0, 7.5), _f("harvester_drone", 158.0, 8.5, 0.6), _f("sand_trout", 140.0, 0.0, 0.4, TR2)])
	_wave(168.0, [_f("goon_grunt", 180.0, 0.0), _f("para_trooper", 184.0, 11.0, 0.5), _f("spice_cultist", 189.0, ROCK_Y, 1.1)])
	_cp(190.0)
	# crawler field (a ride to start: a camel doesn't care about worms)
	events.append({"x": 205.0, "type": "vehicle", "kind": "slop_camel", "y": ROCK_Y + 0.5})
	_say(214.0, "BARON", "Ha! My SPICE HARVESTER will scoop you up with the rest of the sand!")
	_wave(226.0, [_f("sand_trout", 228.0, 0.0, 0.0, TR2), _f("harvester_drone", 246.0, 8.0, 0.6)])
	events.append({"x": 298.0, "type": "lock", "w": 34.0, "until": "clear"})
	events.append({"x": 298.0, "type": "call", "fn": _spawn_crawler.bind(296.0, 268.0, 1.0)})
	_wave(298.0, [_f("spice_cultist", 290.0, 0.0, 2.0, NE), _f("thopter_goon", 280.0, 8.0, 4.0, NE), _f("goon_grunt", 268.0, 0.0, 6.0, NE)])
	_say(299.0, "DUNE BUDDY", "Shoot that harvester till it pops! Stay on the rocks if you can...")
	_cp(310.0)
	_captive(312.0, ROCK_Y, "laser")
	# spice field
	_say(356.0, "HQ", "That orange stuff is SPICE. Do not eat the spice. Do not SNIFF the spice.")
	_wave(364.0, [_f("spice_cultist", 376.0, 0.0), _f("sand_trout", 370.0, 0.0, 0.3, TR2), _f("harvester_drone", 380.0, 8.0, 0.8)])
	events.append({"x": 386.0, "type": "vehicle", "kind": "flapcopter", "y": ROCK_Y + 0.5, "optional": true})
	_wave(398.0, [_f("goon_bazooka", 414.0, ROCK_Y), _f("thopter_goon", 410.0, 8.0, 0.5), _f("spice_cultist", 420.0, ROCK_Y, 1.0)])
	_say(432.0, "DUNE BUDDY", "The spice blow! Hop on the vent. Wheee is optional but traditional.")
	_wave(428.0, [_f("sand_trout", 432.0, 0.0, 0.0, TR2)])
	# mesa
	_cp(470.0)
	_wave(478.0, [_f("thopter_goon", 492.0, MESA_Y + 7.0), _f("thopter_goon", 498.0, MESA_Y + 8.0, 0.5), _f("goon_grunt", 500.0, MESA_Y, 0.4)])
	_say(486.0, "BARON", "My THOPTER GOONS will swat you like the desert flies you are!")
	_wave(516.0, [_f("goon_bazooka", 530.0, MESA_Y + 3.2), _f("spice_cultist", 538.0, MESA_Y, 0.3), _f("harvester_drone", 534.0, MESA_Y + 8.0, 0.8),
		_f("goon_grunt", 546.0, MESA_Y, 1.2)])
	_say(552.0, "DUNE BUDDY", "Down the big dune! Then a long walk on sand. Hop a lot. Rhythm is the enemy!")
	# dune field 2 (one shield goon, with a rocket crate right before him: slow shots get through)
	_cp(586.0)
	_wave(586.0, [_f("spice_cultist", 600.0, ROCK_Y), _f("sand_trout", 590.0, 0.0, 0.4, TR3), _f("thopter_goon", 604.0, 7.0, 0.8)])
	_captive(608.0, ROCK_Y, "rocket")
	_wave(618.0, [_f("shield_goon", 632.0, 0.0), _f("goon_grunt", 636.0, 0.0, 0.3), _f("goon_bazooka", 644.0, ROCK_Y, 0.5),
		_f("spice_cultist", 638.0, 0.0, 1.0), _f("sand_trout", 620.0, 0.0, 1.2, TR2)])
	events.append({"x": 650.0, "type": "call", "fn": _spawn_crawler.bind(672.0, 652.0, 0.75)})
	_wave(660.0, [_f("thopter_goon", 676.0, 8.0), _f("harvester_drone", 682.0, 9.0, 0.6), _f("goon_grunt", 690.0, ROCK_Y, 0.5)])
	_say(700.0, "DUNE BUDDY", "The Baron's convoy is coming! Time to ride the big fella. Be polite. He bites.")
	_cp(718.0)
	# finale: ride Old Mouthy through the harvester convoy
	events.append({"x": 744.0, "type": "call", "fn": _finale_start})


# ================================================================== runtime

func on_begin() -> void:
	super()
	for x in THUMPERS:
		_thumpers.append([_make_thumper(float(x)), false])


func on_event(e: Dictionary) -> bool:
	var ty := str(e.get("type", ""))
	if ty == "lock":
		_add_barrier(float(e.get("x", 0.0)))
	elif ty == "vehicle" and bool(e.get("optional", false)):
		var V = load("res://scripts/bs_vehicles.gd")
		if V == null or not (V.KINDS as Dictionary).has(String(e.get("kind", ""))):
			return true   # that ride isn't built yet: skip it quietly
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
	_barrier.global_position = Vector3(x + 0.1, 39.6, 0)


func _physics_process(delta: float) -> void:
	super(delta)
	if not started or main == null:
		return
	_lock_guard(delta)
	_worm_sign(delta)
	_thumper_step(delta)
	_jaws_step(delta)
	_finale_step(delta)


func _lock_guard(delta: float) -> void:
	if _lock.is_empty():
		_lock_age = 0.0
		if _barrier != null and is_instance_valid(_barrier):
			_barrier.queue_free()
		_barrier = null
		return
	_lock_age += delta
	if _lock_age >= 25.0:
		var r: Rect2 = main.screen_rect()
		for e in get_tree().get_nodes_in_group("bs_enemy"):
			if not is_instance_valid(e) or not (e is Node3D):
				continue
			var p: Vector3 = (e as Node3D).global_position
			if _lock_age > 60.0 or not r.grow(1.0).has_point(Vector2(p.x, p.y)):
				if e.has_method("bs_hit"):
					e.bs_hit(9999.0, p, "boom", null)
				if is_instance_valid(e) and not (e is Harvester):
					e.queue_free()


# ------------------------------------------------------------------ worm sign

func _hero_on_sand(p: Node3D) -> bool:
	if p.get("in_vehicle") != null or p.get("held_by") != null:
		return false
	if not bool(p.get("on_ground")) or p.get("plat") != null:
		return false
	var gp := p.global_position
	return gp.y < 0.7 and sand_at(gp.x)


func _worm_sign(delta: float) -> void:
	var on := finale == "" or finale == "done"
	var warn_t := WARN_T if str(main.get("difficulty")) != "arcade" else 1.7
	for p in main.players:
		var pl := p as Node3D
		if pl == null:
			continue
		var slot := int(pl.get("slot"))
		if not worm.has(slot):
			worm[slot] = {"m": 0.0, "warn": -1.0, "was_ground": false, "rip": null, "bang": null, "rx": 0.0}
		var w: Dictionary = worm[slot]
		var alive := bool(pl.get("alive")) and not bool(pl.get("out"))
		if not alive or not on:
			_ripple_hide(w)
			w["m"] = 0.0
			w["warn"] = -1.0
			continue
		var gp := pl.global_position
		var ground := bool(pl.get("on_ground"))
		var sand := _hero_on_sand(pl)
		var safe := (ground and not sand) or pl.get("in_vehicle") != null
		var vx := absf((pl.get("velocity") as Vector3).x) if pl.get("velocity") is Vector3 else 0.0
		# hopping breaks your rhythm: leaving the sand with a jump knocks the meter down
		if bool(w["was_ground"]) and not ground and float(w["warn"]) < 0.0 and sand_at(gp.x) and gp.y < 1.5:
			w["m"] = maxf(0.0, float(w["m"]) - HOP_BREAK)
		w["was_ground"] = ground
		if float(w["warn"]) >= 0.0:
			# WORM SIGN: get to a rock or get chomped
			w["warn"] = float(w["warn"]) + delta
			if safe:
				w["warn"] = -1.0
				w["m"] = 0.45
				_ripple_hide(w)
				if main.fx != null:
					main.fx.text(gp + Vector3(0, 2.6, 0), "PHEW!", Color("fff0c0"), 0.9)
				continue
			_ripple_show(w, pl, clampf(float(w["warn"]) / warn_t, 0.0, 1.0), delta, true)
			if float(w["warn"]) >= warn_t:
				w["warn"] = -1.0
				w["m"] = 0.0
				_ripple_hide(w)
				if sand_at(gp.x) and gp.y < 7.0:
					_chomp_hero(pl)
			continue
		if sand:
			if vx > 1.2:
				w["m"] = float(w["m"]) + delta / SAND_T
			else:
				w["m"] = maxf(0.0, float(w["m"]) - delta * 0.12)
		elif ground or pl.get("in_vehicle") != null:
			w["m"] = maxf(0.0, float(w["m"]) - delta * 1.5)
		var m := float(w["m"])
		if m >= 1.0:
			w["warn"] = 0.0
			warnings += 1
			_sfx("worm_rumble", gp)
			if main.fx != null:
				main.fx.text(gp + Vector3(0, 3.0, 0), "WORM SIGN!", Color("ff5a3a"), 1.2)
		elif m > 0.55 and sand:
			_ripple_show(w, pl, (m - 0.55) / 0.45 * 0.35, delta, false)   # a faint ripple: a hint, not yet a threat
		else:
			_ripple_hide(w)


func _ripple_show(w: Dictionary, pl: Node3D, k: float, delta: float, warning: bool) -> void:
	var rip = w["rip"]
	if rip == null or not is_instance_valid(rip):
		rip = Node3D.new()
		rip.name = "WormRipple"
		add_child(rip)
		for i in 4:
			Toon.ball(rip, 0.55 - i * 0.08, (st["ground"] as Color).darkened(0.18 + i * 0.03), Vector3(-i * 0.9, 0, 0.3), Vector3(1.6, 0.5, 1.0))
		var bang := Label3D.new()
		bang.text = "!"
		bang.font_size = 160
		bang.pixel_size = 0.012
		bang.outline_size = 28
		bang.modulate = Color("ff4a2a")
		bang.outline_modulate = Color(0.1, 0.07, 0.13)
		bang.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		rip.add_child(bang)
		w["rip"] = rip
		w["bang"] = bang
		w["rx"] = pl.global_position.x - float(pl.get("facing")) * 4.0
	rip.visible = true
	var tx := pl.global_position.x
	w["rx"] = lerpf(float(w["rx"]), tx - float(pl.get("facing")) * (2.2 * (1.0 - k)), clampf(delta * 3.0, 0.0, 1.0))
	var wob := sin(t * 18.0) * 0.08
	rip.global_position = Vector3(float(w["rx"]), 0.05 + wob, 0.0)
	rip.scale = Vector3.ONE * (0.6 + k * 1.1)
	var bang: Label3D = w["bang"]
	bang.visible = warning
	bang.position = Vector3(0, 3.2 + sin(t * 12.0) * 0.15, 0) / rip.scale.y
	if warning and main.fx != null and fmod(t, 0.12) < delta:
		main.fx.puff(Vector3(float(w["rx"]), 0.2, 0.6), (st["top"] as Color), 2)


func _ripple_hide(w: Dictionary) -> void:
	var rip = w.get("rip")
	if rip != null and is_instance_valid(rip):
		rip.visible = false


## Old Mouthy pops up under a hero who kept the rhythm going: a big toss, a dizzy spell, no damage.
func _chomp_hero(pl: Node3D) -> void:
	chomps += 1
	var gp := pl.global_position
	_jaws(gp.x, 2.2, 1.4)
	_sfx("worm_chomp", gp)
	main.shake(0.5)
	if pl.has_method("launch"):
		pl.launch(Vector3(float(pl.get("facing")) * 5.0, 17.0, 0.0))
	pl.set("invuln", maxf(float(pl.get("invuln")), 1.6))
	if main.fx != null:
		main.fx.text(gp + Vector3(0, 3.4, 0), "CHOMP!", Color("ffcf3a"), 1.4)
	if main.has_method("emit_hook"):
		main.emit_hook("worm_chomp", {"player": pl, "pos": gp})
	_eat_foes(gp.x, 3.5, null)


func _eat_foes(x: float, r: float, by: Node) -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e) or not (e is Node3D) or e is Harvester or e.is_in_group("bs_boss"):
			continue
		var al = e.get("alive")
		if al != null and not bool(al):
			continue
		var p: Vector3 = (e as Node3D).global_position
		if absf(p.x - x) <= r and p.y < 9.0 and e.has_method("bs_hit"):
			e.bs_hit(9999.0, p, "boom", by)
			n += 1
	return n


# ------------------------------------------------------------------ jaws (the worm popping up)

func _jaws(x: float, r: float, dur: float) -> void:
	var j := Node3D.new()
	j.name = "Jaws"
	add_child(j)
	var body := Color("c9925a")
	for i in 5:
		Toon.cyl(j, r * (0.95 - i * 0.04), r * (1.0 - i * 0.04), 1.6, body.darkened(0.08 * (i % 2)), Vector3(0, -0.8 - i * 1.5, 0))
	Toon.cyl(j, r * 0.92, r * 0.92, 0.3, Color("5a1a2a"), Vector3(0, 0.05, 0), Vector3.ZERO, false)
	for i in 12:
		var a := TAU * float(i) / 12.0
		Toon.box(j, Vector3(0.22, 0.7, 0.22) * (r / 2.2), Color("fff6e0"), Vector3(cos(a) * r * 0.8, 0.35, sin(a) * r * 0.8), Vector3(0, 0, 0))
	j.rotation_degrees = Vector3(28, 0, 0)    # tip the mouth toward the camera: you see the teeth
	j.global_position = Vector3(x, -6.0, -0.4)
	_jaws_live.append([j, 0.0, dur, x, r])
	_sfx("worm_surface", Vector3(x, 0.5, 0))
	if main.fx != null:
		for i in 8:
			main.fx.chip(Vector3(x + randf_range(-r, r), 0.3, 0.5), Vector3(randf_range(-6, 6), randf_range(6, 13), randf_range(-1, 2)), randf_range(0.25, 0.5), 1.0, (st["top"] as Color), 22.0)
		main.fx.puff(Vector3(x, 0.4, 0.8), (st["top"] as Color), 6)


func _jaws_step(delta: float) -> void:
	var keep: Array = []
	for jd in _jaws_live:
		var j: Node3D = jd[0]
		if not is_instance_valid(j):
			continue
		jd[1] = float(jd[1]) + delta
		var k := float(jd[1])
		var dur := float(jd[2])
		var r := float(jd[4])
		var y := -6.0
		if k < 0.25:
			y = lerpf(-6.0, r * 1.2, k / 0.25)
		elif k < dur - 0.5:
			y = r * 1.2 + sin(k * 9.0) * 0.12
		else:
			y = lerpf(r * 1.2, -7.0, clampf((k - (dur - 0.5)) / 0.5, 0.0, 1.0))
		j.global_position.y = y
		if k >= dur:
			j.queue_free()
		else:
			keep.append(jd)
	_jaws_live = keep


# ------------------------------------------------------------------ THUMPERs

func _make_thumper(x: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Thumper"
	add_child(n)
	n.global_position = Vector3(x, 0.0, 0.2)
	Toon.cyl(n, 0.14, 0.18, 2.2, Color("8a8f98"), Vector3(0, 1.1, 0))
	Toon.box(n, Vector3(0.8, 0.5, 0.8), Color("ff8a2a"), Vector3(0, 2.3, 0))
	Toon.cyl(n, 0.5, 0.6, 0.2, Color("5a5f68"), Vector3(0, 0.1, 0))
	var l := Kit.label(n, "THUMPER\n(touch me)", 0.0, 3.6, 0.0, Color("ffcf3a"))
	l.font_size = 40
	l.name = "Tag"
	return n


func _thumper_step(delta: float) -> void:
	for td in _thumpers:
		var post: Node3D = td[0]
		if not is_instance_valid(post):
			continue
		if td[1] is bool and not bool(td[1]):
			for p in main.living_players():
				var pp := (p as Node3D).global_position
				if absf(pp.x - post.global_position.x) < 1.3 and pp.y < 3.0:
					td[1] = 0.0          # planted: now counts beats
					td.append(p)
					thumps += 1
					var tg := post.get_node_or_null("Tag") as Label3D
					if tg != null:
						tg.text = "THUMP THUMP..."
					_sfx("thumper", post.global_position)
					main.say("THUMPER planted! Old Mouthy LOVES a beat. Stand back... on a rock, ideally.", "DUNE BUDDY")
					break
			continue
		if td[1] is float:
			var k := float(td[1]) + delta
			td[1] = k
			var beat := int(k / 0.55)
			if beat < 3:
				post.get_child(1).position.y = 2.3 + absf(sin(k / 0.55 * PI)) * 0.5
				if fmod(k, 0.55) < delta:
					main.shake(0.15)
					if main.fx != null:
						main.fx.text(post.global_position + Vector3(0, 3.0, 0), "THUMP!", Color("ffcf3a"), 0.9)
						main.fx.puff(post.global_position + Vector3(0, 0.2, 0.5), (st["top"] as Color), 3)
			elif k >= 1.8:
				_thumper_feast(post, td[2] if td.size() > 2 else null)
				td[1] = "used"


func _thumper_feast(post: Node3D, by) -> void:
	var x := post.global_position.x
	var r: Rect2 = main.screen_rect()
	var who: Node = by if by is Node and is_instance_valid(by) else null
	var W = load("res://scripts/bs_veh_old_mouthy.gd") if ResourceLoader.exists("res://scripts/bs_veh_old_mouthy.gd") else null
	# RIDES' summon bites in a circle round the mouth; my sweep makes sure the whole field gets eaten
	if W != null:
		W.summon(Vector3(x + 6.0, 0.0, 0), {"warn": 0.3, "r": 7.0, "dmg": 999.0, "facing": 1, "parent": self})
	else:
		_jaws(x + 6.0, 3.6, 2.0)
		_sfx("worm_chomp", Vector3(x + 6.0, 0.5, 0))
	# everything on the ground from just behind the post to the right edge of the screen
	var x1 := maxf(x + 14.0, r.end.x + 2.0)
	var n := _eat_foes((x - 4.0 + x1) * 0.5, (x1 - x + 4.0) * 0.5, who)
	main.shake(0.9)
	if who != null and who.get("slot") != null:
		main.add_score(int(who.get("slot")), 500 + n * 100, Vector3(x, 3.0, 0))
	if main.fx != null:
		main.fx.text(Vector3(x + 6.0, 7.0, 0.5), "OLD MOUTHY!" if n == 0 else "OM NOM x%d!" % n, Color("ffcf3a"), 1.6)
	var tg := post.get_node_or_null("Tag") as Label3D
	if tg != null:
		tg.text = "(used)"


# ------------------------------------------------------------------ harvester crawlers

func _spawn_crawler(x: float, stop_x: float, hp_k: float) -> Node3D:
	var c := Harvester.new()
	c.mission = self
	c.stop_x = stop_x
	var n := maxi(1, main.living_players().size())
	c.hp = (40.0 + 22.0 * n) * hp_k
	c.max_hp = c.hp
	add_child(c)
	c.global_position = Vector3(x, 0.0, 0.0)
	return c


class Harvester extends Node3D:
	## The Baron's spice harvester crawler: a big treaded scoop-truck that creeps along the
	## sand, lobs shots and drops goons. Shoot it to bits (or let Old Mouthy have it).
	const TN = preload("res://scripts/toon.gd")
	var mission: Node
	var kind := "spice_harvester"
	var team := 1
	var touch_dmg := 0.0          # a truck, not a trap: it shoves, never hurts
	var alive := true
	var hp := 80.0
	var max_hp := 80.0
	var stop_x := -1.0e9
	var speed := 1.1
	var t := 0.0
	var shot_t := 1.6
	var goon_t := 4.0
	var flash := 0.0
	var vis: Node3D
	var wheel: Node3D
	var body_mats: Array = []
	var last_from: Node
	var dying_t := -1.0

	func _ready() -> void:
		add_to_group("bs_hittable")
		add_to_group("bs_enemy")
		vis = Node3D.new()
		add_child(vis)
		var yel := Color("f2b23a")
		var dk := Color("3a3238")
		for sx in [-2.2, 0.0, 2.2]:
			TN.cyl(vis, 0.9, 0.9, 2.6, dk, Vector3(sx, 0.9, 0), Vector3(90, 0, 0))
		TN.box(vis, Vector3(6.6, 0.5, 2.8), dk.lightened(0.2), Vector3(0, 1.9, 0))
		body_mats.append(TN.box(vis, Vector3(5.6, 2.4, 2.6), yel, Vector3(0.4, 3.3, 0)))
		body_mats.append(TN.box(vis, Vector3(2.2, 1.6, 2.2), yel.darkened(0.1), Vector3(1.6, 5.2, 0)))
		TN.box(vis, Vector3(1.6, 0.7, 2.3), Color("5af0ff"), Vector3(1.6, 5.3, 0.1))
		TN.cyl(vis, 0.3, 0.4, 2.2, dk, Vector3(-1.0, 5.6, -0.4))
		TN.ball(vis, 0.9, Color("ff8a2a"), Vector3(-1.6, 4.9, 0.6), Vector3(1.0, 0.8, 1.0))   # the spice tank (glows when hit)
		wheel = Node3D.new()
		wheel.position = Vector3(-3.6, 1.8, 0.0)
		vis.add_child(wheel)
		for i in 6:
			var a := TAU * float(i) / 6.0
			TN.box(wheel, Vector3(0.4, 1.6, 2.2), Color("c8ccd8"), Vector3(cos(a) * 1.1, sin(a) * 1.1, 0), Vector3(0, 0, rad_to_deg(a)))
		TN.cyl(wheel, 0.5, 0.5, 2.4, dk, Vector3.ZERO, Vector3(90, 0, 0))
		var l := Label3D.new()
		l.text = "BARON SPICE CO."
		l.font_size = 40
		l.pixel_size = 0.012
		l.outline_size = 14
		l.modulate = Color("3a2a18")
		l.outline_modulate = Color("fff0c0")
		l.position = Vector3(0.4, 3.3, 1.35)
		vis.add_child(l)

	func bs_box() -> Rect2:
		var p := global_position
		return Rect2(p.x - 3.6, p.y + 0.2, 7.2, 5.6)

	func bs_hit(dmg: float, at: Vector3, _kind: String, from: Node) -> void:
		if not alive:
			return
		hp -= dmg
		flash = 0.06
		if from != null and is_instance_valid(from):
			last_from = from
		if hp <= 0.0:
			die(from)

	func die(by: Node) -> void:
		if not alive:
			return
		alive = false
		hp = 0.0
		dying_t = 0.0
		remove_from_group("bs_hittable")
		var mn := get_tree().get_first_node_in_group("bs_main")
		var c := global_position + Vector3(0, 3.0, 0)
		if mn != null:
			mn.explode(c, 3.0, 0.0, 0, "l")
			if mn.fx != null:
				mn.fx.confetti(c, 24)
				for i in 10:
					mn.fx.chip(c, Vector3(randf_range(-8, 8), randf_range(5, 12), randf_range(-1, 3)), randf_range(0.3, 0.6), 1.3, Color("ff8a2a") if i % 2 == 0 else Color("f2b23a"), 22.0)
				mn.fx.text(c + Vector3(0, 2.5, 0), "HARVESTER DOWN!", Color("ffcf3a"), 1.4)
			var who: Node = by if by != null and is_instance_valid(by) else last_from
			if who != null and is_instance_valid(who) and who.get("slot") != null:
				mn.add_score(int(who.get("slot")), 2000, c)
				if who.get("kills") != null:
					who.kills += 1
			elif mn.has_method("living_players"):
				for p in mn.living_players():
					mn.add_score(int(p.get("slot")), 500, null)

	func _physics_process(delta: float) -> void:
		var mn := get_tree().get_first_node_in_group("bs_main")
		if mn == null or bool(mn.get("paused")):
			return
		t += delta
		if dying_t >= 0.0:
			dying_t += delta
			vis.rotation.z = dying_t * 0.4
			vis.position.y = -dying_t * 3.0
			if fmod(dying_t, 0.2) < delta and mn.fx != null:
				mn.fx.explosion(global_position + Vector3(randf_range(-3, 3), randf_range(1, 5), 0.5), 1.4)
			if dying_t > 1.2:
				queue_free()
			return
		if flash > 0.0:
			flash -= delta
		vis.position.x = (0.08 if flash > 0.0 else 0.0)
		wheel.rotation.z += delta * 3.0
		var r: Rect2 = mn.screen_rect()
		var p := global_position
		var on_screen := r.grow(2.0).has_point(Vector2(p.x, p.y + 2.0))
		if not on_screen:
			return
		if p.x > stop_x:
			global_position.x = maxf(stop_x, p.x - speed * delta)
		if fmod(t, 0.35) < delta and mn.fx != null:
			mn.fx.puff(p + Vector3(-1.0, 6.8, -0.4), Color(0.5, 0.45, 0.42), 1)
			mn.fx.puff(p + Vector3(randf_range(-3, 3), 0.3, 1.2), Color("f3c978"), 1)
		# lobbed shots at the nearest hero
		shot_t -= delta
		var pl = mn.nearest_player(p)
		if shot_t <= 0.0 and pl != null:
			shot_t = 2.4 if str(mn.get("difficulty")) != "arcade" else 1.9
			var from := p + Vector3(-1.0, 6.0, 0)
			var tp: Vector3 = (pl as Node3D).global_position + Vector3(0, 1.0, 0)
			for k in 3:
				var dir := (tp - from).normalized().rotated(Vector3.BACK, deg_to_rad(-10.0 + k * 10.0))
				mn.fire(from, dir, "enemy", 1, self)
		# goons out of the hatch
		goon_t -= delta
		if goon_t <= 0.0:
			goon_t = 7.0
			if mn.has_method("_live_foes") and int(mn._live_foes()) < 7:
				var g = mn.spawn_enemy("goon_grunt", p + Vector3(1.6, 6.2, 0), {"awake": true, "elite": false})
				if g != null and g.has_method("launch"):
					g.launch(Vector3(-4.0, 6.0, 0))
		# a shove for anyone walking into it (no damage: it's a truck, not a trap)
		for h in mn.living_players():
			var hp3 := (h as Node3D).global_position
			if h.get("in_vehicle") == null and bs_box().grow(-0.4).has_point(Vector2(hp3.x, hp3.y + 0.8)):
				var kx := signf(hp3.x - p.x)
				if kx == 0.0:
					kx = -1.0
				h.set("velocity", Vector3(kx * 7.0, 6.0, 0))


# ------------------------------------------------------------------ finale: ride Old Mouthy
## RIDES' real "old_mouthy" ride (4 seats). Every hero hops on; autopilot slithers right
## through the Baron's convoy (crush + CHOMP do the work, heroes shoot too). No-lockout nets:
## Old Mouthy can't be broken here, stragglers get scooped aboard, a stalled worm gets nudged,
## and any crawler left when he reaches the end rock is gobbled.

func _finale_start() -> void:
	if finale != "":
		return
	finale = "board"
	finale_t = 0.0
	var V = load("res://scripts/bs_vehicles.gd")
	mouthy = V.spawn("old_mouthy", Vector3(FIN_X0, 0.5, 0), self) if V != null else null
	if mouthy != null:
		mouthy.set("facing", 1)
		_sfx("worm_surface", Vector3(FIN_X0, 0.5, 0))
	main.shake(0.8)
	main.say("OLD MOUTHY! He wants to help! Everybody HOP ON his back!", "DUNE BUDDY")
	if main.cam != null:
		main.cam.lock(712.0, 752.0)
	_add_barrier(752.5)
	for i in 3:
		convoy.append(_spawn_crawler(800.0 + i * 34.0, -1.0e9, 0.55))
	_convoy_hp0 = 0.0
	for c in convoy:
		_convoy_hp0 += float(c.max_hp)


func _riding(p: Node) -> bool:
	return mouthy != null and is_instance_valid(mouthy) and p.get("in_vehicle") == mouthy


func _scoop(p: Node) -> void:
	if mouthy == null or not is_instance_valid(mouthy):
		return
	var iv = p.get("in_vehicle")
	if iv != null and is_instance_valid(iv) and iv != mouthy and p.has_method("exit_vehicle"):
		p.exit_vehicle(false)
	if mouthy.has_method("board"):
		mouthy.board(p)


func _finale_step(delta: float) -> void:
	if finale == "" or finale == "done":
		return
	finale_t += delta
	if mouthy == null or not is_instance_valid(mouthy):
		# no ride (RIDES' worm missing or gone): the convoy is gobbled from below, then the end
		if finale != "off":
			for c in convoy:
				if is_instance_valid(c) and bool(c.alive):
					_jaws(c.global_position.x, 2.6, 1.0)
					c.die(null)
			finale = "off"
			finale_t = 0.0
		elif finale_t > 3.0:
			finale = "done"
			run_event({"type": "end"})
		return
	mouthy.set("hp", float(mouthy.get("max_hp")))     # he can't be broken in his own finale
	match finale:
		"board":
			if finale_t < 1.0:
				return
			var all_on := true
			for p in main.living_players():
				if not _riding(p):
					all_on = false
			if all_on or finale_t > 12.0:
				for p in main.living_players():
					if not _riding(p):
						_scoop(p)
				finale = "ride"
				finale_t = 0.0
				_last_x = mouthy.global_position.x
				mouthy.set("auto_speed", RIDE_SPEED)
				if _barrier != null and is_instance_valid(_barrier):
					_barrier.queue_free()
				_barrier = null
				if main.cam != null:
					main.cam.unlock()
				main.say("Hold on to something! (He doesn't have handles.)", "DUNE BUDDY")
				main.say("My CONVOY! Somebody protect the spice!", "BARON")
		"ride":
			var x := mouthy.global_position.x
			# stalled (a driver pushing back, or stuck on a crawler)? nudge him on
			if x <= _last_x + 0.02:
				_stall_t += delta
			else:
				_stall_t = 0.0
			_last_x = maxf(_last_x, x)
			if _stall_t > 1.5 and x < FIN_STOP:
				mouthy.set("facing", 1)
				mouthy.global_position.x += RIDE_SPEED * delta
			_ride_net(delta)
			_convoy_bar()
			if x >= FIN_STOP:
				for c in convoy:
					if is_instance_valid(c) and bool(c.alive):
						_jaws(c.global_position.x, 2.6, 1.0)
						c.die(null)
				finale = "off"
				finale_t = 0.0
				mouthy.set("auto_speed", 0.0)
				main.hud.boss_bar("", 0.0)
				main.say("He's full! Everybody off, onto the rocks! Thanks, Old Mouthy!", "DUNE BUDDY")
				if mouthy.has_method("eject_all"):
					mouthy.eject_all()
				for p in main.living_players():
					if p.has_method("launch"):
						p.launch(Vector3(7.0, 13.0, 0))
		"off":
			if finale_t > 3.0:
				finale = "done"
				run_event({"type": "end"})


## nobody gets left behind: a living hero off the worm for a moment is scooped back aboard
func _ride_net(delta: float) -> void:
	for p in main.living_players():
		var slot := int(p.get("slot"))
		_net_t[slot] = 0.0 if _riding(p) else float(_net_t.get(slot, 0.0)) + delta
		if float(_net_t[slot]) > 1.5:
			_net_t[slot] = 0.0
			_scoop(p)


func _convoy_bar() -> void:
	var hp := 0.0
	for c in convoy:
		if is_instance_valid(c) and bool(c.alive):
			hp += float(c.hp)
	if main.hud != null and main.hud.has_method("boss_bar"):
		main.hud.boss_bar("THE BARON'S SPICE CONVOY", hp / maxf(1.0, _convoy_hp0) if hp > 0.0 else 0.0)


func _sfx(id: String, at: Vector3) -> void:
	if main == null:
		return
	var s = main.get("sfx")
	if s != null and s.has_method("has") and not s.has(id):
		return
	main.play_sfx(id, at)
