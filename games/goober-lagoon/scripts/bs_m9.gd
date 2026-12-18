extends "res://scripts/bs_mission.gd"
## BIOSLOP chapter D2 (id 9): SPICE CITADEL (working title, see WRITING_NEEDED). LEVELS-C.
## Campaign order: M1 -> D1 -> M2 -> **D2** -> M3. A loving DUNE parody: every name is our own.
## The Baron's spice refinery fortress and spaceport on the desert world. He escapes at the end
## on suspensors (he has had a LOT of slop) to his rocket, which is where M3 picks up.
##   A   0-150  the Citadel Gates: dunes, a sand bowl, a robot camel, the first shield-belt goons
##              ("THE SLOW SHOT GETS THROUGH!": goo bombs, heavy, rockets, stomps and ride rams)
##   B 150-300  the Refinery: two SPICE-MIST rooms (floaty jumps, amber haze, spice vents lift you
##              to the catwalks), spice-sack conveyors; lock 266..300
##   C 300-340  the Dune Buddy cave hideout: a rock cave full of friendly desert folk (captives)
##   D 340-480  the Spaceport: landing pads, parked ships, the cantina band, a Flapcopter (a Jet Pod
##              until RIDES lands it), thopter goons; lock 436..470
##   E 480-660  the Ramparts: up the citadel walls, shield troopers, harvester drones; lock 606..640
##   F 660-700  the Hangar Doors: the Baron's last word
##   G 700-738  BEEFO in his giant spice harvester (boss "beefo", LEVELS-C)
##   H 738-760  the Baron floats off on suspensors to his rocket: on to the launch base (M3)
## Desert foes come from DUNEFOES; until a kind exists it plays as a placeholder (FOE_ALIAS).
## Safety: no pits (the sand bowl is a walkable dip), locks only spawn inside their arenas, a
## stuck lock pops off-screen/left-edge stragglers after 8 s (everything after 30 s), and the
## camera never creeps right inside a lock.

const Moon = preload("res://scripts/bs_biome_moon.gd")
const Play = preload("res://scripts/bs_play.gd")
const Toon = preload("res://scripts/toon.gd")

const ARENA := Rect2(700.0, 0.0, 38.0, 18.0)
const END_X := 760.0
const MIST := [Vector2(166.0, 206.0), Vector2(222.0, 260.0)]   # spice-mist rooms (x0, x1)

const SAND := Color("e8b86a")
const SAND_D := Color("c8924a")
const ROCK := Color("a0623a")
const ROCK_D := Color("7a4428")
const SPICE := Color("ff8a2a")
const STEEL := Color("8a8f9a")
const BRASS := Color("d8a84a")
const PURPLE := Color("5b2a86")
const BUDDY := Color("4a7ac8")   # Dune Buddy stillsuit blue

## Desert foes by DUNEFOES; a missing kind plays as the placeholder until it lands.
const FOE_ALIAS := {
	"shield_goon": "goon_grunt", "shield_trooper": "goon_bazooka", "sand_trout": "slop_crab",
	"spice_cultist": "moon_hopper", "harvester_drone": "laser_drone", "thopter_goon": "jet_goon",
}
const SQUAD_ALIAS := {"thopter_goon": "swoop_jet"}
const RIDE_ALIAS := {"flapcopter": "jet_pod"}

## ground line: [x, top_y]; equal x = a vertical step
const KNOTS := [
	[-40.0, 0.0], [34.0, 0.0], [42.0, 1.4], [56.0, 1.4], [64.0, 0.0],
	[92.0, 0.0], [98.0, -1.6], [112.0, -1.6], [118.0, 0.0],
	[486.0, 0.0], [492.0, 1.8], [536.0, 1.8], [536.0, 3.4], [582.0, 3.4], [592.0, 0.0],
	[1000.0, 0.0],
]

var st: Dictionary
var st_mist: Dictionary
var rst: Dictionary   # ART's rock outcrop style (sandstone blocks)
var B: Dictionary
var moons: Array = []
var _in_mist := -1
var _baron: Node3D
var _rocket: Node3D
var _focus_id := -1


func _init() -> void:
	title = "SPICE CITADEL"
	subtitle = "the Baron's refinery"
	music = "citadel"
	length = END_X
	spawn = Vector3(4, 0.3, 0)
	biome = "desert"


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
	st = Kit.style("desert")
	if not _art_has_desert():
		# ART's "desert" style isn't in yet: our own sandy look (ART's wins once it lands)
		st.merge({"sky_top": Color("f0a050"), "sky_bot": Color("ffe0a0"), "fog": Color("f0c890"),
			"sun": Color(1.0, 0.92, 0.75), "sun_energy": 1.15, "ambient": 0.62,
			"ground": SAND_D, "top": SAND, "rock": ROCK, "plat": STEEL, "plat_top": BRASS,
			"wall": ROCK, "trim": Color("fff0c0"), "accent": SPICE, "water": Color("3fa7d6"),
			"bg_near": Color("d8a060"), "bg_mid": Color("c89068"), "bg_far": Color("d8b090"),
			"backdrop": "rocks", "goo": SPICE, "mush": Color("ff5a3a")}, true)
	else:
		st["backdrop"] = "spaceport"   # ART: refinery stacks, sphere tanks, the spaceport tower, two moons
	rst = Kit.Art.rock_style(st) if _art_has_desert() else st
	st_mist = st.duplicate()
	st_mist.merge({"sky_top": Color("c05a20"), "sky_bot": Color("ffb060"), "fog": Color("ff9a4a"), "ambient": 0.7}, true)
	B = Moon.begin()
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -40.0, END_X + 60.0),
		_terrain,
		_part_a,
		_part_b,
		_part_cd,
		_part_ef,
		_part_gh,
		_dress,
		_events_ab,
		_events_cd,
		_events_ef,
		_events_gh,
		func(): Kit.finish(self),
		_decor_far,
		func(): Moon.commit(self, B, "CitadelDecor"),
		_sky,
	]


func _art_has_desert() -> bool:
	return str(Kit.style("desert").get("backdrop", "hills")) != "hills"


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
	# wind ripples on the sand (decor, behind the play plane)
	var x := -36.0
	while x < 150.0:
		Moon.box(B, Vector3(x, gy(x) - 0.05, -1.9), Vector3(1.8, 0.1, 0.25), SAND.lightened(0.15))
		x += 3.3


## ART's desert scatter (rocks, spice mounds, hull chunks...) behind the plane, at a moderate density.
## Kept clear of the signs, the mist rooms, the cave, the cantina, the rampart sign and Beefo's hangar.
const DRESS_RUNS := [[4.0, 52.0], [68.0, 146.0], [268.0, 298.0], [338.0, 368.0], [408.0, 594.0], [608.0, 672.0]]


func _dress() -> void:
	for r in DRESS_RUNS:
		Kit.Art.dress(self, float(r[0]), float(r[1]), "desert", 0.6)


func _part_a() -> void:
	# the Citadel gates: dune rocks, a cracked statue of the Baron (pointing the wrong way)
	Kit.block(self, 74.0, 0.0, 3.0, 1.6, rst)
	Kit.platform(self, 80.0, 3.4, 5.0, st)
	# QA7 V-7: two short lines, ~35% smaller (it ran off both screen edges); between the riders
	# (heads ~4.6 m) and the radio box (y >= 10 sat under it)
	var hl := Kit.label(self, "THE SLOW SHOT\nGETS THROUGH!", 60.0, 8.3, -3.0, SPICE)
	hl.pixel_size = 0.0085
	var sub := Kit.label(self, "goo bombs · heavy · rockets\nflame · bonks · ride rams", 60.0, 6.7, -3.0, Color("fff0c0"))
	sub.pixel_size = 0.0062
	Kit.block(self, 126.0, 0.0, 4.0, 1.8, rst)
	Kit.prop(self, "rock_arch", 100.0, -1.6, -5.0)
	Kit.prop(self, "wreck", 20.0, 0.0, -4.0)
	Kit.prop(self, "spice_pile", 88.0, 0.0, -2.6)
	Kit.platform(self, 133.0, 4.0, 5.0, st)
	# the gate arch (behind the play plane)
	for gx in [146.0, 158.0]:
		Moon.box(B, Vector3(gx, 6.0, -3.6), Vector3(2.4, 12.0, 2.4), ROCK_D)
	Moon.box(B, Vector3(152.0, 12.6, -3.6), Vector3(15.0, 2.0, 2.6), ROCK_D)
	Kit.label(self, "SPICE CITADEL", 152.0, 12.6, -2.2, BRASS)


func _part_b() -> void:
	# the refinery: two spice-mist rooms with vents up to the catwalks, conveyors between
	for r in MIST:
		var x0: float = r.x
		var x1: float = r.y
		Kit.zone(self, "lowgrav", Rect2(x0, -10.0, x1 - x0, 40.0))
		# back wall, beams, hanging lamps (all behind the play plane)
		Moon.box(B, Vector3((x0 + x1) * 0.5, 7.0, -4.2), Vector3(x1 - x0, 14.0, 0.6), Color("6a4030"))
		for bx in range(int(x0) + 4, int(x1), 8):
			Moon.box(B, Vector3(float(bx), 7.0, -3.7), Vector3(0.6, 14.0, 0.5), Color("4a2c20"))
		Moon.box(B, Vector3((x0 + x1) * 0.5, 13.4, -3.0), Vector3(x1 - x0, 0.6, 2.0), Color("4a2c20"))
		Moon.neon(self, B, "SPICE MIST:\nFLOATY JUMPS!", x0 + 20.0, 4.0, -3.6, SPICE, 9.6)   # ART (QA7 V-20): a two-line board on posts by the floor, in the clear stretch between the catwalks (was one wide line at y 11.8, under the bark box)
		# the vents: spice puffs lift you up to the catwalks
		for vx in [x0 + 8.0, x1 - 10.0]:
			Moon.cyl(B, Vector3(vx + 1.0, 0.25, -0.9), 0.9, 1.1, 0.5, STEEL)
			Play.updraft(self, vx, 0.0, 2.0, 7.0, st, 45.0)
		Kit.platform(self, x0 + 4.0, 6.0, 7.0, st)
		Kit.platform(self, x0 + 14.0, 8.4, 6.0, st)
		Kit.platform(self, x1 - 13.0, 6.0, 7.0, st)
		_mist_motes(x0, x1)
	Play.conveyor(self, 210.0, 1.2, 9.0, st, 3.0)
	Moon.neon(self, B, "FEAR IS THE SNACK-KILLER", 214.0, 6.0, -3.4, BRASS)
	# a spice-sack pile and a silo to hop over before the lock
	Kit.block(self, 274.0, 0.0, 3.0, 1.4, st, Color("b0703a"))
	Kit.prop(self, "spice_pile", 268.0, 0.0, -2.6)
	Kit.prop(self, "spice_pile", 296.0, 0.0, -2.8)
	Kit.platform(self, 284.0, 3.6, 5.0, st)


func _mist_motes(x0: float, x1: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(x0)
	for i in int((x1 - x0) * 1.2):
		# ART (QA7 V-4): soft unlit dust flakes pushed back and dimmed (glowing balls read as bullets)
		var fs := rng.randf_range(0.12, 0.26)
		Moon.box(B, Vector3(rng.randf_range(x0, x1), rng.randf_range(0.6, 12.5), rng.randf_range(-6.5, -5.0)), Vector3(fs, fs * 0.55, 0.02), SPICE.darkened(0.15).lerp(Color("c8a890"), 0.4), Vector3(0, 0, rng.randf_range(0.0, 90.0)), false)


func _part_cd() -> void:
	# the Dune Buddy cave hideout: a cosy rock cave (set dressing; the buddies are captives)
	Moon.box(B, Vector3(318.0, 4.6, -4.0), Vector3(26.0, 9.2, 1.0), ROCK_D)
	Moon.box(B, Vector3(318.0, 9.6, -2.6), Vector3(28.0, 1.4, 3.0), ROCK)
	for cx in [306.0, 330.0]:
		Moon.box(B, Vector3(cx, 4.5, -2.6), Vector3(2.0, 9.0, 3.0), ROCK)
	for i in 5:
		Moon.ball(B, Vector3(310.0 + i * 4.0, 8.4, -3.3), 0.16, Color("ffd27a"), Vector3.ONE, true)   # lanterns
	Moon.box(B, Vector3(318.0, 0.5, -3.2), Vector3(3.0, 1.0, 1.2), Color("c86a3a"))   # a rug-covered crate
	Kit.label(self, "DUNE BUDDIES ONLY (and friends)", 318.0, 7.0, -3.3, Color("9ad8ff"))
	Kit.platform(self, 312.0, 3.8, 6.0, st)
	# the spaceport: landing pads, parked ships, the cantina and its band
	for px in [350.0, 362.0]:
		Kit.platform(self, px, 2.6, 6.0, st)
	Kit.platform(self, 356.0, 5.4, 5.0, st)
	for sx in [346.0, 430.0, 458.0]:
		_ship(sx, -7.0)
	_cantina(388.0)
	Kit.platform(self, 446.0, 3.2, 6.0, st)
	Kit.platform(self, 458.0, 5.8, 5.0, st)


func _ship(x: float, z: float) -> void:
	Moon.cyl(B, Vector3(x, 2.6, z), 2.2, 2.6, 4.2, Color("d8d0c0"), Vector3(0, 0, 90), false, 18)
	Moon.ball(B, Vector3(x + 2.2, 2.6, z), 2.2, Color("d8d0c0"), Vector3(0.8, 1, 1))
	Moon.box(B, Vector3(x - 1.4, 4.6, z), Vector3(1.6, 2.4, 0.3), SPICE, Vector3(0, 0, -20))
	for lx in [-1.5, 1.5]:
		Moon.box(B, Vector3(x + lx, 0.4, z), Vector3(0.25, 0.9, 0.25), STEEL)
	Moon.ball(B, Vector3(x + 3.2, 3.0, z + 0.6), 0.6, Color("9ad8ff"), Vector3(1, 0.8, 0.5), true)


## The cantina: a domed hut with a band on its porch (behind the play plane).
func _cantina(x: float) -> void:
	Moon.box(B, Vector3(x, 2.4, -5.0), Vector3(18.0, 4.8, 3.0), Color("e8d0a0"))
	Moon.ball(B, Vector3(x, 4.8, -5.0), 6.0, Color("f0dcb0"), Vector3(1.5, 0.5, 0.5))
	Moon.box(B, Vector3(x, 1.6, -3.4), Vector3(3.0, 3.2, 0.2), Color("4a2c20"))
	Moon.neon(self, B, "THE SANDY SPOON CANTINA", x, 8.4, -4.6, Color("ff7ad8"))
	# the band: four goofy big-headed players with horns
	var cols := [Color("7ee05a"), Color("5ac8ff"), Color("ffcf3a"), Color("ff8ac8")]
	for i in 4:
		var bx := x - 7.5 + i * 2.2 + (11.0 if i >= 2 else 0.0)
		Moon.cyl(B, Vector3(bx, 0.6, -3.0), 0.35, 0.45, 1.2, Color("3a2a4a"), Vector3.ZERO, false, 10)
		Moon.ball(B, Vector3(bx, 1.75, -3.0), 0.6, cols[i], Vector3(1.0, 1.25, 1.0))
		for ex in [-0.2, 0.2]:
			Moon.ball(B, Vector3(bx + ex, 1.95, -2.5), 0.14, Color(0.05, 0.03, 0.08))
		Moon.cyl(B, Vector3(bx + 0.45, 1.4, -2.6), 0.06, 0.2, 0.9, BRASS, Vector3(0, 0, -60), false, 8)
	for i in 3:
		var nl := Kit.label(self, "♪", x - 6.0 + i * 6.0, 3.2 + float(i % 2) * 0.6, -2.8, Color("fff0c0"))
		nl.set_meta("bob", i)


func _part_ef() -> void:
	# the ramparts: battlements, crumbling sandstone, a watchtower
	# a crenellated wall well behind the path (it must not read as steps)
	Moon.box(B, Vector3(545.0, 2.6, -5.2), Vector3(110.0, 5.2, 1.0), ROCK_D)
	for bx in range(492, 600, 6):
		Moon.box(B, Vector3(float(bx), 5.8, -5.2), Vector3(2.6, 1.4, 1.0), ROCK_D)
	Play.crumbler(self, 512.0, 4.8, 4.0, st)
	Play.crumbler(self, 522.0, 6.4, 4.0, st)
	Kit.platform(self, 546.0, 6.4, 6.0, st)
	Kit.platform(self, 562.0, 7.4, 5.0, st)
	Kit.block(self, 612.0, 0.0, 3.0, 1.6, rst)
	Kit.platform(self, 622.0, 3.6, 6.0, st)
	Moon.box(B, Vector3(570.0, 9.0, -4.0), Vector3(4.0, 18.0, 4.0), ROCK_D)   # the watchtower
	Moon.neon(self, B, "NO SANDWORMS PAST THIS POINT", 600.0, 7.6, -3.4, BRASS)


func _part_gh() -> void:
	Kit.label(self, "HANGAR 9: BEEFO'S", 684.0, 8.6, -4.0, SPICE)
	# the arena: two spice silos to stand on, the hangar's back wall
	Kit.platform(self, ARENA.position.x + 6.0, 3.6, 4.0, st)
	Kit.platform(self, ARENA.position.x + 15.0, 6.2, 4.0, st)
	Moon.box(B, Vector3(ARENA.get_center().x, 9.0, -9.0), Vector3(ARENA.size.x + 10.0, 18.0, 0.6), Color("5a3a2c"))
	for wx in [ARENA.position.x - 2.0, ARENA.end.x + 2.0]:
		Moon.box(B, Vector3(wx, 9.0, -6.0), Vector3(2.0, 18.0, 6.0), ROCK_D)


# ------------------------------------------------------------------ decor + sky

func _decor_far() -> void:
	# refinery towers, spice silos and pipes far behind
	for i in 9:
		var x := 150.0 + i * 38.0
		Moon.cyl(B, Vector3(x, 7.0, -16.0), 2.4, 2.8, 14.0, Color("9a7a6a"), Vector3.ZERO, false, 14)
		Moon.ball(B, Vector3(x, 14.2, -16.0), 2.5, Color("8a6a5a"), Vector3(1, 0.5, 1))
		Moon.box(B, Vector3(x + 19.0, 10.0, -17.0), Vector3(38.0, 0.8, 0.8), STEEL)
	# the Baron's rocket on its far pad (he runs for it at the end)
	_rocket = Node3D.new()
	_rocket.name = "BaronRocket"
	add_child(_rocket)
	_rocket.position = Vector3(END_X + 14.0, 0.0, -16.0)
	Toon.box(_rocket, Vector3(1.0, 6.0, 1.0), STEEL, Vector3(-3.6, 3.0, 0))
	var body := MeshInstance3D.new()
	body.mesh = Toon.cyl_mesh(1.4, 1.8, 10.0, 18)
	body.material_override = Toon.mat(Color("e8e0d0"))
	body.position = Vector3(0, 6.0, 0)
	_rocket.add_child(body)
	var nose := MeshInstance3D.new()
	nose.mesh = Toon.cyl_mesh(0.0, 1.4, 3.0, 18)
	nose.material_override = Toon.mat(PURPLE)
	nose.position = Vector3(0, 12.5, 0)
	_rocket.add_child(nose)
	for a in [0.0, 2.1, 4.2]:
		Toon.box(_rocket, Vector3(1.6, 2.6, 0.2), PURPLE, Vector3(cos(a) * 1.6, 1.6, sin(a) * 1.6), Vector3(0, -rad_to_deg(a), 0))


func _sky() -> void:
	if _art_has_desert():
		return   # ART's desert backdrop has the two moons
	# two moons (one big, one small), glued to the far sky
	for m in [[Vector3(-30, 26, -140), 8.0, Color("fff0d8")], [Vector3(14, 30, -135), 3.6, Color("ffd0b0")]]:
		var n := MeshInstance3D.new()
		n.mesh = Toon.sphere_mesh(float(m[1]), -1.0, 20, 10)
		n.material_override = Toon.mat(m[2], true, 0.6)
		n.set_meta("off", m[0])
		add_child(n)
		moons.append(n)
	_process(0.0)


func _process(_dt: float) -> void:
	if main == null or main.cam == null:
		return
	for n in moons:
		Moon.follow(n, main.cam, 0.95, n.get_meta("off"))
	# spice-mist rooms: the amber haze comes on while the squad's camera is inside one
	var cx: float = float(main.cam.get("cx"))
	var room := -1
	for i in MIST.size():
		if cx > MIST[i].x + 4.0 and cx < MIST[i].y - 4.0:
			room = i
	if room != _in_mist:
		_in_mist = room
		Kit.env(self, st_mist if room >= 0 else st)


# ------------------------------------------------------------------ events

func _w(x: float, foes: Array) -> Dictionary:
	return {"x": x, "type": "wave", "foes": foes}


func _f(kind: String, x: float, y = null, delay: float = 0.0, elite: bool = false) -> Dictionary:
	var d := {"kind": kind, "x": x, "y": gy(x) if y == null else float(y), "delay": delay}
	if elite:
		d["opts"] = {"elite": true}
	return d


func _sq(kind: String, squad: String, n: int, y: float, delay: float = 0.0) -> Dictionary:
	return {"kind": kind, "squad": squad, "n": n, "y": y, "delay": delay}


func _say(x: float, who: String, text: String) -> Dictionary:
	return {"x": x, "type": "say", "who": who, "text": text}


## A late tranche only for 3-4 heroes (QA4's party rule, same as M5/M6).
func _p(fd: Dictionary, n: int) -> Dictionary:
	fd["min_p"] = n
	return fd


static func _foe_kinds() -> Dictionary:
	var E = load("res://scripts/bs_enemies.gd")
	return E.all_kinds() if E != null else {}


## Placeholders for desert foes/rides that haven't landed yet, plus the party filter.
func on_event(e: Dictionary) -> bool:
	var typ := String(e.get("type", ""))
	if e.get("_d2", false):
		return false
	if typ == "vehicle":
		var k := String(e.get("kind", ""))
		var V = load("res://scripts/bs_vehicles.gd")
		if V != null and not (V.KINDS as Dictionary).has(k) and RIDE_ALIAS.has(k):
			var ev := e.duplicate()
			ev["kind"] = RIDE_ALIAS[k]
			ev["_d2"] = true
			run_event(ev)
			return true
		return false
	if typ != "wave":
		return false
	var kinds := _foe_kinds()
	var np: int = (main.players as Array).size() if main != null else 1
	var keep: Array = []
	for f in e.get("foes", []):
		var fd: Dictionary = (f as Dictionary).duplicate()
		if int(fd.get("min_p", 0)) > np:
			continue
		var k2 := String(fd.get("kind", ""))
		if not kinds.has(k2):
			if fd.has("squad") and SQUAD_ALIAS.has(k2):
				fd["kind"] = SQUAD_ALIAS[k2]
			elif FOE_ALIAS.has(k2):
				fd["kind"] = FOE_ALIAS[k2]
		keep.append(fd)
	var e2 := e.duplicate()
	e2["foes"] = keep
	e2["_d2"] = true
	run_event(e2)
	return true


## A sand trout entry is one swarm of n fish (DUNEFOES opts {"swarm": n}).
func _sw(f: Dictionary, n: int) -> Dictionary:
	var o: Dictionary = f.get("opts", {})
	o["swarm"] = n
	f["opts"] = o
	return f


func _events_ab() -> void:
	events.append_array([
		{"x": 18.0, "type": "vehicle", "kind": "slop_camel", "y": 0.0},
		_say(8.0, "MISSION CONTROL", "The Baron's SPICE CITADEL! He refines slop into 'spice' and sells it as seasoning. Gross. Go get him!"),
		_say(24.0, "MISSION CONTROL", "A robot camel! Somebody parked it by the dunes. Hop on with TRIANGLE!"),
		_w(26.0, [_sw(_f("sand_trout", 42.0, 1.4), 4), _f("spice_cultist", 54.0, 1.4, 0.8)]),
		{"x": 40.0, "type": "crate", "item": "goo", "y": 1.4},
		{"x": 48.0, "type": "crate", "item": "heavy", "y": 1.4},
		_say(58.0, "DUNE BUDDY", "Psst! Those goons wear SHIELD BELTS. Fast bullets bounce right off. The SLOW SHOT GETS THROUGH!"),
		_w(62.0, [_f("shield_goon", 78.0)]),   # the first shield goon: alone, in the open, just after the goo and heavy crates,
		{"x": 70.0, "type": "captive", "item": "rocket", "y": 0.0},
		_w(96.0, [_sw(_f("sand_trout", 106.0, -1.6), 6), _f("shield_goon", 112.0, null, 0.6), _f("thopter_goon", 116.0, 8.0, 1.0)]),
		_say(110.0, "SLOP BARON", "Welcome to my CITADEL, heroes! Please wipe your feet. Sand gets EVERYWHERE."),
		_w(122.0, [_f("shield_goon", 136.0, 4.0), _f("spice_cultist", 140.0, null, 0.5), _f("shield_trooper", 146.0, null, 1.0)]),
		{"x": 140.0, "type": "checkpoint"},
	])


func _events_cd() -> void:
	events.append_array([
		_say(156.0, "MISSION CONTROL", "Spice mist ahead. Breathe it in and you go all FLOATY. Ride the vents up to the catwalks!"),
		_w(160.0, [_f("spice_cultist", 176.0), _f("spice_cultist", 182.0, 6.0, 0.5), _f("harvester_drone", 190.0, 9.0, 0.9)]),
		{"x": 184.0, "type": "crate", "item": "laser", "y": 8.4},
		_w(196.0, [_f("shield_goon", 204.0), _f("thopter_goon", 212.0, 9.0, 0.5), _f("sand_trout", 216.0, 1.2, 0.8)]),
		{"x": 218.0, "type": "checkpoint"},
		_w(226.0, [_f("spice_cultist", 240.0, 6.0), _f("shield_trooper", 246.0, null, 0.4), _f("harvester_drone", 252.0, 10.0, 0.8)]),
		{"x": 238.0, "type": "crate", "item": "flame", "y": 8.4},
		_say(236.0, "SPICE CULTIST", "The spice is NICE! The spice is NICE! ...Have you tried it on toast?"),
		{"x": 300.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(300.0, [_f("shield_goon", 290.0), _f("spice_cultist", 282.0, null, 0.5), _f("shield_goon", 296.0, null, 1.2), _f("harvester_drone", 278.0, 9.0, 2.0),
			_f("shield_trooper", 286.0, 3.6, 3.0), _f("sand_trout", 270.0, null, 4.0),
			_p(_f("spice_cultist", 292.0, null, 6.0), 3), _p(_f("harvester_drone", 284.0, 10.0, 7.0), 3), _p(_f("shield_goon", 298.0, null, 8.0), 4)]),
		{"x": 304.0, "type": "checkpoint"},
		# the Dune Buddy cave hideout: friendly folk with gifts
		_say(308.0, "DUNE BUDDY", "Welcome to our hideout, off-worlders! Take a snack. Take TWO. The Baron never visits: he hates stairs."),
		{"x": 312.0, "type": "captive", "item": "heart", "y": 0.0},
		{"x": 322.0, "type": "captive", "item": "heavy", "y": 0.0},   # the Heavy Slopper is SLOW: it punches through shield belts
		{"x": 315.0, "type": "crate", "item": "goo", "y": 3.8},
		# the spaceport
		_say(342.0, "SPACEPORT P.A.", "Now boarding: absolutely nobody. The Baron has grounded all flights. Have a sandy day."),
		_w(338.0, [_f("thopter_goon", 352.0, 9.0), _f("shield_goon", 358.0, 2.6, 0.4), _f("spice_cultist", 366.0, null, 0.8)]),
		_say(380.0, "CANTINA ALIEN", "These aren't the goons you're looking for. ...Okay, they ARE. Sorry. Band, play something heroic!"),
		_w(378.0, [_f("shield_trooper", 392.0), _f("sand_trout", 398.0, null, 0.4), _f("harvester_drone", 404.0, 9.0, 0.8)]),
		{"x": 400.0, "type": "checkpoint"},
		{"x": 418.0, "type": "vehicle", "kind": "flapcopter", "y": 0.0},
		_say(414.0, "MISSION CONTROL", "A FLAPCOPTER! It flaps, it copters, it does both at once. TRIANGLE to fly it!"),
		_w(416.0, [_f("thopter_goon", 430.0, 9.0), _f("thopter_goon", 436.0, 10.0, 0.5), _f("thopter_goon", 442.0, 9.0, 1.0)]),
		{"x": 470.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(470.0, [_f("thopter_goon", 452.0, 9.0), _f("shield_goon", 448.0, 3.2, 0.4), _f("shield_goon", 462.0, null, 1.0), _f("thopter_goon", 440.0, 10.0, 1.8),
			_f("spice_cultist", 456.0, 5.8, 2.6), _f("harvester_drone", 466.0, 8.0, 3.4),
			_p(_f("thopter_goon", 444.0, 11.0, 6.0), 3), _p(_f("shield_trooper", 460.0, null, 7.0), 3), _p(_f("thopter_goon", 468.0, 9.0, 8.0), 4)]),
	])


func _events_ef() -> void:
	events.append_array([
		{"x": 474.0, "type": "checkpoint"},
		{"x": 478.0, "type": "crate", "item": "heart", "y": 0.0},
		_say(486.0, "SLOP BARON", "Guards! GUARDS! ...Why are all my guards so SLOW? Oh. The shield belts. Right."),
		_w(492.0, [_f("shield_trooper", 506.0, 1.8), _f("harvester_drone", 512.0, 9.0, 0.5), _f("spice_cultist", 520.0, 1.8, 0.9)]),
		_w(528.0, [_f("shield_goon", 542.0, 3.4), _f("thopter_goon", 550.0, 10.0, 0.4), _f("shield_goon", 556.0, 3.4, 0.9)]),
		{"x": 548.0, "type": "crate", "item": "rocket", "y": 6.4},
		{"x": 560.0, "type": "checkpoint"},
		_w(566.0, [_f("harvester_drone", 578.0, 9.0), _f("shield_trooper", 582.0, 3.4, 0.4), _f("sand_trout", 594.0, null, 0.8)]),
		_say(596.0, "DUNE BUDDY", "The Baron's nephew lives in Hangar 9. He drives the BIG harvester. Mind the scoop!"),
		{"x": 640.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(640.0, [_f("shield_trooper", 630.0), _f("harvester_drone", 620.0, 9.0, 0.5), _f("shield_goon", 636.0, null, 1.0), _f("thopter_goon", 612.0, 10.0, 1.6),
			_f("spice_cultist", 624.0, 3.6, 2.4), _f("shield_goon", 616.0, null, 3.2), _f("harvester_drone", 634.0, 8.0, 4.0),
			_p(_f("shield_trooper", 626.0, null, 6.0), 3), _p(_f("thopter_goon", 618.0, 11.0, 7.0), 3), _p(_f("spice_cultist", 638.0, null, 8.0), 4)]),
	])


func _events_gh() -> void:
	events.append_array([
		{"x": 644.0, "type": "checkpoint"},
		_w(650.0, [_f("sand_trout", 662.0), _f("thopter_goon", 668.0, 9.0, 0.5), _f("spice_cultist", 672.0, null, 0.9)]),
		{"x": 664.0, "type": "crate", "item": "spread", "y": 0.0},
		_say(670.0, "SLOP BARON", "BEEFO! My favourite nephew! My ONLY nephew! Squash these heroes while Uncle packs!"),
		{"x": 688.0, "type": "checkpoint"},
		{"x": 692.0, "type": "crate", "item": "heart", "y": 0.0},
		{"x": 694.0, "type": "crate", "item": "heavy", "y": 0.0},
		{"x": 698.0, "type": "cam", "zoom": 1.15, "x0": ARENA.position.x - 14.0, "x1": END_X + 30.0},
		{"x": ARENA.end.x, "type": "boss", "id": "beefo", "arena": ARENA},
		{"x": ARENA.end.x - 0.05, "type": "call", "fn": _boss_focus},
		# past lock_x1 + 0.5, so these only fire once Beefo is beaten and the lock lifts (QA6 C-1)
		{"x": ARENA.end.x + 1.0, "type": "call", "fn": _baron_escape},
		_say(ARENA.end.x + 1.5, "SLOP BARON", "Ta-ta, heroes! My suspensors and I have a ROCKET to catch! Bye, Beefo, darling!"),
		_say(ARENA.end.x + 8.0, "MISSION CONTROL", "He's flying to his LAUNCH BASE! After him, Squad!"),
		{"x": END_X, "type": "end"},
	])


## Beefo's harvester is big: frame the whole hangar floor to its smokestack.
func _boss_focus() -> void:
	if main != null and main.cam != null and main.cam.has_method("add_focus"):
		_focus_id = main.cam.add_focus(Rect2(ARENA.position.x + 1.0, ARENA.position.y - 1.0, ARENA.size.x - 2.0, 15.0), 1.0)


## The Baron (he has had a LOT of slop) floats off on four glowing suspensors to his rocket,
## which blasts off: the squad chases him to the launch base (M3).
func _baron_escape() -> void:
	if main != null and _focus_id >= 0 and main.cam != null and main.cam.has_method("remove_focus"):
		main.cam.remove_focus(_focus_id)
		_focus_id = -1
	var MH = load("res://scripts/bs_meta_heroes.gd")
	_baron = Node3D.new()
	_baron.name = "BaronFloat"
	add_child(_baron)
	if MH != null and MH.has("slop_baron"):
		var rig: Node3D = MH.build("slop_baron", Color("9bff3a"))
		rig.scale = Vector3(2.2, 1.7, 2.2)   # a LOT of slop
		_baron.add_child(rig)
	for i in 4:
		var orb := MeshInstance3D.new()
		orb.mesh = Toon.sphere_mesh(0.32, -1.0, 12, 6)
		orb.material_override = Toon.mat(Color("7af0ff"), true, 2.2)
		orb.position = Vector3(cos(i * PI * 0.5) * 1.2, 0.2, sin(i * PI * 0.5) * 1.2)
		_baron.add_child(orb)
	_baron.position = Vector3(ARENA.end.x - 4.0, 9.0, -5.0)
	var tw := _baron.create_tween()
	tw.tween_property(_baron, "position", Vector3(END_X + 6.0, 14.0, -12.0), 3.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_baron, "position", Vector3(END_X + 14.0, 12.0, -16.0), 1.2)
	tw.tween_callback(_liftoff)


func _liftoff() -> void:
	if _baron != null and is_instance_valid(_baron):
		_baron.queue_free()
	if _rocket == null or not is_instance_valid(_rocket):
		return
	var fl := MeshInstance3D.new()
	fl.mesh = Toon.cyl_mesh(1.2, 0.2, 4.0, 12)
	fl.material_override = Toon.mat(Color("ffb03a"), true, 2.6)
	fl.position = Vector3(0, -1.0, 0)
	_rocket.add_child(fl)
	var tw := _rocket.create_tween()
	tw.tween_property(_rocket, "position:y", 70.0, 3.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if main != null:
		main.shake(0.4)
		var h = main.get("hud")
		if h != null and h.has_method("flash"):
			h.flash("HE'S GETTING AWAY!", SPICE)


# ------------------------------------------------------------------ safety

var _lock_cap := -1.0e9

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not started or cleared or main == null:
		return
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
