extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 1 (LEVELS-A): SLOP BEACH -> SOGSWORTH.
## Storm a sunny, slop-covered beach, grab a Slop Tank, smash through the Baron's
## beach fortress, ride the glass Express Tube down to SOGSWORTH (a leaky art-deco
## city under the sea), then wreck the Baron's Bathysphere in the Ballast Hall.
## Sections (x):  beach -40..156 | bunkers + tank 156..300 | fortress 300..432
##   | Express Tube 432..512 (y 0 -> -36) | Promenade 512..600 | Flooded Arcade 600..664
##   | Grand Atrium 664..770 | Ballroom 770..880 | Pipe Gallery 880..932 | Ballast Hall (boss) 932..1012

const D = preload("res://scripts/bs_biome_city.gd")
const BB = preload("res://scripts/bs_biome_beach.gd")
const BT = preload("res://scripts/bs_biome_trench.gd")

const SY := -36.0             # Sogsworth floor
const TUBE_X0 := 432.0
const TUBE_X1 := 512.0
const END_X := 1012.0
const BOSS_ARENA := Rect2(942.0, -36.0, 36.0, 18.0)

var st: Dictionary
var stc: Dictionary
## every item placed (crates + captives), for tests: [[item, x, y], ...]
var items: Array = []
var _lock_age := 0.0
## playground toys + routes placed (D.t_* record them, tests read them)
var surfs: Array = []
var toys: Array = []
var routes: Array = []
var grottos: Array = []
## set pieces
var _tsunami: Node3D = null
var _flood_md: Array = []         # the atrium flood's medium entry [kind, Rect2] (mutated live)
var _flood_vis: Node3D = null
var _flood_top: Node3D = null
var _flood_h := 0.0
var _flood_state := ""            # "" | "wait" | "rise" | "drain"
var _flood_t := 0.0
const FLOOD_X0 := 716.0
const FLOOD_X1 := 756.0
const FLOOD_MAX := 7.2


func _init() -> void:
	title = "SLOP BEACH"
	subtitle = "...and the sunken city of Sogsworth"
	music = "m1"
	length = END_X
	spawn = Vector3(3.0, 0.3, 0)
	biome = "beach"


func build_steps() -> Array:
	st = Kit.style("beach")
	stc = Kit.style("city")
	stc["ground"] = Color("3e4c56")
	stc["top"] = Color("c9a45a")
	stc["plat"] = Color("8a6a2a")
	stc["plat_top"] = Color("e6c066")
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -60.0, 400.0, "hills"),
		func(): BB.sea(self, -60.0, 460.0),
		_beach_ground,
		_beach_decor,
		_bunkers,
		_fortress,
		_tube,
		_sog_backdrop,
		_promenade,
		_flooded,
		_atrium,
		_ballroom,
		_gallery,
		_ballast_hall,
		_toys_beach,
		_toys_city,
		_grottos,
		_cams,
		_events,
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
		func(): _tsunami = BB.chaser(self, "wave"),
	]


# ================================================================== helpers

func _crate(x: float, y: float, item: String = "", hp: float = 3.0) -> void:
	Kit.crate(self, x, y, item, hp)
	if item != "":
		items.append([item, x, y])


func _gate(x: float, y: float, top_y: float) -> void:
	# a stack of crates between the floor and a solid lintel: shoot it open
	for col in 2:
		for row in 3:
			Kit.crate(self, x + 0.65 + col * 1.3, y + row * 1.3, "gem" if (col + row) == 3 else "", 5.0)
	Kit.fade_tag(Kit.block(self, x, y + 3.9, 2.6, top_y - (y + 3.9), st, Color("8e897c")))   # lintel fades if a hero on the crates is behind it


static func _f(kind: String, x: float, y: float, delay: float = 0.0, opts: Dictionary = {}) -> Dictionary:
	return {"kind": kind, "x": x, "y": y, "delay": delay, "opts": opts.duplicate()}


## Waves never pop in mid-screen: a foe placed left of the trigger x (the camera's right
## edge when it fires, or inside a lock arena) drops in from above the screen instead
## (flyers keep their hover height via home_y); eels and drippers start at the right edge.
## no SLOP+ crown: foes in set-piece fights (flood, chases) stay plain so they never pile up
const NE := {"elite": false}
const AIR_SELF := ["gull_rider", "chandelier_bat", "manta_swooper", "swoop_jet", "drone_swarmer", "saucer_swooper", "slop_blimp", "goon_carrier", "moon_mothership"]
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


func _tube_y(x: float) -> float:
	return lerpf(0.0, SY, clampf((x - TUBE_X0) / (TUBE_X1 - TUBE_X0), 0.0, 1.0))


# ================================================================== beach

func _beach_ground() -> void:
	Kit.ground(self, -60.0, 62.0, 0.0, st)
	Kit.slope(self, 62.0, 0.0, 72.0, 2.0, st)
	Kit.ground(self, 72.0, 104.0, 2.0, st)
	Kit.pit(self, 104.0, 107.5, st)
	Kit.ground(self, 107.5, 148.0, 2.0, st)
	Kit.slope(self, 148.0, 2.0, 156.0, 0.0, st)
	Kit.ground(self, 156.0, 432.0, 0.0, st)
	var sand := D.batch()
	for r in [[-60.0, 62.0, 0.0], [72.0, 104.0, 2.0], [107.5, 148.0, 2.0], [156.0, 432.0, 0.0]]:
		D.box(sand, Vector3(r[1] - r[0] + 0.1, 0.12, 5.9), Vector3((r[0] + r[1]) * 0.5, r[2] + 0.02, -0.65), Color("e6c78c"))
	D.box(sand, Vector3(10.4, 0.12, 5.9), Vector3(67.0, 1.02, -0.65), Color("e6c78c"), Vector3(0, 0, rad_to_deg(atan2(2.0, 10.0))))
	D.box(sand, Vector3(8.4, 0.12, 5.9), Vector3(152.0, 1.02, -0.65), Color("e6c78c"), Vector3(0, 0, -rad_to_deg(atan2(2.0, 8.0))))
	D.out(self, sand, false, "Sand")
	# sandbag cover (hop over)
	for c in [[26.0, 0.0], [46.0, 0.0], [124.0, 2.0], [228.0, 0.0], [268.0, 0.0]]:
		Kit.block(self, c[0], c[1], 1.4, 1.0, st, Color("cdb07a"))
	# lifeguard tower + dune platforms
	D.t_plat(self, 35.0, 3.4, 4.0, st)   # the lifeguard tower (spring chair at 31)
	D.t_plat(self, 84.0, 4.8, 5.0, st)   # palm deck (spring chair at 81)
	D.t_plat(self, 114.0, 4.4, 4.0, st)
	D.t_plat(self, 236.0, 2.4, 5.0, st)
	# crates + barrels
	_crate(20.0, 0.0, "heavy")
	_crate(56.0, 0.0, "gem")
	Kit.barrel(self, 50.0, 0.0)
	Kit.barrel(self, 98.0, 2.0)
	_crate(116.0, 4.4, "heart")
	_crate(182.0, 0.0, "flame")
	Kit.barrel(self, 200.0, 0.0)
	Kit.barrel(self, 201.3, 0.0)


func _beach_decor() -> void:
	var b := D.batch()
	var gb := D.batch()
	BB.landing_craft(b, -15.0, 0.0, 0.0, 1.0)
	BB.landing_craft(b, -2.0, -0.5, -9.0, 0.9)
	BB.landing_craft(b, 22.0, -0.5, -20.0, 1.0)
	BB.sandbags(b, 25.8, 0.0, -2.4, 3.0)
	BB.sandbags(b, 45.0, 0.0, -2.6, 3.4)
	BB.umbrella(b, 9.0, 0.0, -2.6, Color("ff5a7a"))
	BB.umbrella(b, 31.0, 0.0, -2.8, Color("4fa3ff"))
	BB.umbrella(b, 140.0, 2.0, -2.6, Color("ffd23f"))
	for p in [[12.0, 0.0], [64.0, 0.4], [92.0, 2.0], [131.0, 2.0], [172.0, 0.0]]:
		BB.slop_puddle(gb, p[0], p[1], -1.0, 1.2)
	# lifeguard tower legs + a "NO SLOP" sign that clearly didn't work
	D.box(b, Vector3(0.25, 3.4, 0.25), Vector3(35.4, 1.7, -0.8), Color("e8e0d0"))
	D.box(b, Vector3(0.25, 3.4, 0.25), Vector3(38.6, 1.7, -0.8), Color("e8e0d0"))
	D.box(b, Vector3(3.6, 1.2, 0.1), Vector3(37.0, 4.3, -1.1), Color("ff5a5a"))
	D.out(self, b, true, "BeachDecor")
	D.glow_out(self, gb, 1.6)
	BB.palms(self, [-8.0, 6.0, 17.0, 33.0, 52.0, 70.0, 79.0, 101.0, 120.0, 135.0, 152.0, 168.0, 196.0, 222.0, 248.0, 276.0], 0.0, -3.0)
	Kit.label(self, "SLOP BEACH", 14.0, 7.5, -6.0, Color("ffd23f"))
	Kit.label(self, "NO SLOP\nBEYOND THIS POINT", 37.0, 4.3, -1.0, Color("ffffff")).font_size = 40
	# QA3 (LEVELS-C): a short post, so the words sit under the heroes' tag row, not in it
	Kit.prop(self, "sign_post", 60.0, -0.9, -1.6)
	Kit.label(self, "SWIMMING\nCANCELLED", 60.0, 1.1, -1.5, Color("ff7a5a")).font_size = 36


func _bunkers() -> void:
	# a pillbox you can stand on (turret nest on the roof)
	Kit.block(self, 186.0, 0.0, 8.0, 2.0, st, Color("a8a396"))
	var b := D.batch()
	var gb := D.batch()
	BB.bunker(b, gb, 162.0, 0.0, -6.0)
	BB.bunker(b, gb, 210.0, 0.0, -8.5, 1.2)
	BB.bunker(b, gb, 258.0, 0.0, -6.5)
	D.box(b, Vector3(8.2, 0.4, 2.8), Vector3(190.0, 2.0, 0.0), Color("7e7a70"))
	D.cyl(b, 1.0, 1.3, 1.0, Vector3(190.0, 2.6, -1.6), BB.FEZ)
	BB.sandbags(b, 228.0, 0.0, -1.0, 1.4, 2)
	BB.sandbags(b, 268.0, 0.0, -1.0, 1.4, 2)
	D.out(self, b, true, "Bunkers")
	D.glow_out(self, gb, 2.0)
	Kit.label(self, "SLOP TANK\nPARKING", 214.0, 5.2, -2.6, Color("5ed46a")).font_size = 48


func _fortress() -> void:
	var b := D.batch()
	var gb := D.batch()
	BB.fortress(b, gb, 290.0, 436.0, 0.0, -6.5)
	D.out(self, b, true, "Fortress")
	D.glow_out(self, gb, 1.8)
	_gate(301.5, 0.0, 12.0)
	_crate(292.0, 0.0, "goo")
	D.t_plat(self, 316.0, 2.4, 5.0, st)
	D.t_plat(self, 334.0, 2.4, 6.0, st)
	D.t_plat(self, 342.0, 4.8, 4.0, st)
	D.t_plat(self, 352.0, 2.4, 5.0, st)
	_crate(338.0, 0.0, "laser")
	Kit.barrel(self, 348.0, 0.0)
	Kit.barrel(self, 326.0, 0.0)
	_gate(372.0, 0.0, 12.0)
	Kit.block(self, 390.0, 0.0, 6.0, 1.6, st, Color("a8a396"))
	D.t_plat(self, 402.0, 2.4, 5.0, st)
	_crate(400.0, 0.0, "heart")
	Kit.label(self, "BARON'S BEACH FORTRESS", 330.0, 6.4, -4.9, Color("ff7a5a"))
	Kit.label(self, "NO\nHEROES", 303.0, 8.5, 1.4, Color("ffd23f")).font_size = 56
	Kit.label(self, "SOGSWORTH\nEXPRESS ->", 424.0, 6.0, -3.0, Color("5af0ff"))
	var hb := D.batch()
	D.box(hb, Vector3(6.0, 1.0, 5.5), Vector3(428.0, 3.6, -0.6), Color("7e7a70"))
	D.ring(hb, 3.6, 4.4, Vector3(TUBE_X0 + 0.5, 2.2, 0.0), D.BRASS, Vector3(0, 0, 90))
	D.out(self, hb, true, "TubeMouth")


func _tube() -> void:
	Kit.slope(self, TUBE_X0, 0.0, TUBE_X1, SY, stc)
	var dx := TUBE_X1 - TUBE_X0
	var dy := SY
	var ln := sqrt(dx * dx + dy * dy)
	var ang := rad_to_deg(atan2(dy, dx))
	var mid := Vector3((TUBE_X0 + TUBE_X1) * 0.5, SY * 0.5 + 2.4, 0.0)
	var ab := D.batch()
	D.cyl(ab, 4.6, 4.6, ln, mid, Color("bff4ff"), Vector3(0, 0, ang - 90.0), 20)
	D.alpha_out(self, ab, 0.1)
	var b := D.batch()
	var gb := D.batch()
	var n := int(ln / 8.0)
	# ART (QA7 V-10): the brass rings cut across heroes. Now the back arc is solid brass and the
	# front arc is a faint ghost (25%); the lamp on top is a brass cap with a dim lens, not a glow ball.
	var fb := D.batch()
	var ax := Vector3(cos(deg_to_rad(ang)), sin(deg_to_rad(ang)), 0.0)
	var nv := Vector3(-ax.y, ax.x, 0.0)
	for i in n + 1:
		var u := float(i) / float(n)
		var p := Vector3(lerpf(TUBE_X0, TUBE_X1, u), lerpf(0.0, SY, u) + 2.4, 0.0)
		for k in 16:
			var t0 := TAU * float(k) / 16.0
			var t1 := TAU * float(k + 1) / 16.0
			var p0 := p + (nv * cos(t0) + Vector3(0, 0, 1) * sin(t0)) * 4.75
			var p1 := p + (nv * cos(t1) + Vector3(0, 0, 1) * sin(t1)) * 4.75
			var dv := p1 - p0
			var yb := dv.normalized()
			var zb := ax.cross(yb)
			var xf := Transform3D(Basis(ax, yb, zb), (p0 + p1) * 0.5)
			var back := sin((t0 + t1) * 0.5) < 0.0
			D.GM.add(b if back else fb, D.Toon.cyl_mesh(0.25, 0.25, dv.length() + 0.12, 8), xf, D.BRASS)
		D.box(b, Vector3(0.5, 0.3, 0.5), p + nv * 4.95, D.BRASS_D, Vector3(0, 0, ang))
		D.box(gb, Vector3(0.36, 0.08, 0.36), p + nv * 4.45, Color("ffe6a0") * 0.55, Vector3(0, 0, ang))
	D.alpha_out(self, fb, 0.25)
	# the sea floor and the ocean around the tube
	D.box(b, Vector3(700.0, 1.0, 120.0), Vector3(720.0, SY - 9.0, -60.0), Color("2a4a5a"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var kx := 380.0
	while kx < 560.0:
		BT.kelp(b, kx, SY - 8.5, rng.randf_range(-16.0, -8.0), rng.randf_range(8.0, 22.0))
		kx += rng.randf_range(4.0, 9.0)
	D.out(self, b, true, "Tube")
	D.glow_out(self, gb, 2.2)
	D.fish_school(self, 470.0, -14.0, -9.0, 6, 26.0, Color("ffb04a"))
	D.fish_school(self, 490.0, -26.0, -12.0, 5, 30.0, Color("ff7ad9"))
	D.whale(self, 420.0, 540.0, -20.0, -30.0)
	Kit.label(self, "PLEASE KEEP HANDS INSIDE THE TUBE", 470.0, -11.0, -4.3, Color("ffd27a")).font_size = 40


func _sog_backdrop() -> void:
	var off := Node3D.new()
	off.name = "SogBackdrop"
	off.position = Vector3(0, SY + 2.0, 0)
	add_child(off)
	Kit.backdrop(off, stc, 470.0, END_X + 40.0, "deco")
	D.tame_backdrop_floor(off, 470.0, END_X + 40.0)
	var gb := D.batch()
	# glowing windows on the far towers
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	for i in 60:
		var x := rng.randf_range(480.0, END_X + 30.0)
		D.box(gb, Vector3(0.9, 1.4, 0.1), Vector3(x, SY + rng.randf_range(2.0, 30.0), -16.2), Color("ffd27a") * 0.6)
	D.glow_out(self, gb, 1.6)
	BT.light_shafts(self, 440.0, 560.0, SY + 10.0)


# ================================================================== Sogsworth

func _promenade() -> void:
	Kit.ground(self, TUBE_X1, 600.0, SY, stc)
	D.hall(self, TUBE_X1, 600.0, SY, 10.0)
	D.neon(self, "SOGSWORTH", 536.0, SY + 5.4, -3.6, Color("5af0ff"), 90)   # (under the panels, bark box and the balcony rail; between the light tubes)
	D.neon(self, "SLURP-O-MAT", 556.0, SY + 6.2, -3.6, Color("ff7ad9"))
	D.neon(self, "GLUG & SONS", 578.0, SY + 6.2, -3.6, Color("ffd23f"))
	D.neon(self, "BARNACLE BANK", 596.0, SY + 8.0, -3.6, Color("7dff4f"), 72)
	D.fish_school(self, 545.0, SY + 5.0, -12.0, 5, 24.0, Color("ffd23f"))
	D.fish_school(self, 585.0, SY + 6.5, -14.0, 4, 20.0, Color("5af0ff"))
	_crate(530.0, SY, "laser")
	_crate(570.0, SY, "gem")
	D.t_plat(self, 548.0, SY + 2.4, 5.0, stc)
	D.t_plat(self, 574.0, SY + 2.4, 4.0, stc)
	var b := D.batch()
	# kiosks + benches + a tonic vending machine
	D.box(b, Vector3(2.4, 3.2, 1.6), Vector3(556.0, SY + 1.6, -3.2), Color("c8323a"))
	D.box(b, Vector3(2.0, 1.0, 0.1), Vector3(556.0, SY + 2.3, -2.38), Color("9be33c"))
	D.box(b, Vector3(3.0, 0.3, 0.8), Vector3(540.0, SY + 0.7, -3.0), D.BRASS_D)
	D.box(b, Vector3(3.0, 0.3, 0.8), Vector3(588.0, SY + 0.7, -3.0), D.BRASS_D)
	D.out(self, b, true, "PromenadeProps")
	Kit.prop(self, "column", 520.0, SY, -3.0, 1.2)
	Kit.prop(self, "lamp", 566.0, SY, -2.4)
	Kit.prop(self, "bubble_jar", 592.0, SY, -2.6)
	D.leak(self, 563.0, SY + 9.0, SY, -2.0)


func _flooded() -> void:
	Kit.ground(self, 600.0, 612.0, SY, stc)
	Kit.ground(self, 612.0, 652.0, SY - 3.0, stc)
	Kit.ground(self, 652.0, 664.0, SY, stc)
	D.hall(self, 600.0, 664.0, SY, 13.0, {"wall": Color("b9c4b0"), "floor_a": Color("9fb8b0"), "floor_b": Color("2a3a40"), "no_floor": true})
	Kit.water(self, 600.0, 664.0, SY + 6.0, SY - 4.0, {"water": Color("2a8fa8")})
	_crate(632.0, SY - 3.0, "rocket")
	var b := D.batch()
	var gb := D.batch()
	for x in [618.0, 627.0, 640.0, 648.0]:
		BT.glow_coral(b, gb, x, SY - 3.0, -2.6, 1.0, BT.GLOW_A if int(x) % 2 == 0 else BT.GLOW_B)
	D.out(self, b, true, "FloodCoral")
	D.glow_out(self, gb, 2.0)
	D.neon(self, "THE SOGGY BISCUIT", 622.0, SY + 4.2, -3.6, Color("ffb03a"), 72)   # (under the panels, seen from the sunken floor)
	D.neon(self, "FLOODED - SORRY!", 650.0, SY + 5.6, -3.6, Color("ff5a5a"), 56)
	D.fish_school(self, 632.0, SY + 2.0, -1.8, 6, 30.0, Color("ffd23f"))
	D.leak(self, 604.0, SY + 9.0, SY, -2.4)


func _atrium() -> void:
	var h := 15.0
	Kit.ground(self, 664.0, 770.0, SY, stc)
	D.hall(self, 664.0, 770.0, SY, h, {"win_every": 13.0, "win_w": 8.5})
	# balconies
	# (Mr. Upperton's hidden shaft grotto sits at 680..688, SY+7.6: keep it clear)
	D.t_plat(self, 669.0, SY + 2.4, 6.0, stc)
	D.t_plat(self, 704.0, SY + 2.4, 6.0, stc)
	D.t_plat(self, 724.0, SY + 2.4, 7.0, stc)
	D.t_plat(self, 735.0, SY + 4.8, 6.0, stc)
	D.t_plat(self, 746.0, SY + 2.4, 6.0, stc)
	_crate(706.0, SY + 2.4, "spread")
	var b := D.batch()
	var gb := D.batch()
	D.statue(b, gb, 716.0, SY, -3.4, 1.15)
	for px in [694.0, 744.0]:   # leaky drain pipes the drippers cling to
		D.cyl(b, 0.35, 0.35, 6.6, Vector3(px, SY + 12.1, -0.8), Color("7a8a8a"))
		D.ring(b, 0.35, 0.55, Vector3(px, SY + 9.0, -0.8), D.BRASS, Vector3.ZERO)
	D.chandelier(b, gb, 690.0, SY + h - 3.0, -2.0)
	D.chandelier(b, gb, 742.0, SY + h - 3.0, -2.0)
	# a grand stair silhouette + fountains of slop either side of the statue
	for sx in [-7.0, 7.0]:
		D.cyl(b, 1.6, 2.0, 1.0, Vector3(716.0 + sx, SY + 0.5, -2.6), D.MARBLE_D)
		D.ball(gb, 0.9, Vector3(716.0 + sx, SY + 1.4, -2.6), Color("9be33c") * 0.8, Vector3(1.5, 0.5, 1.5))
	D.out(self, b, true, "Atrium")
	D.glow_out(self, gb, 2.2)
	# (below the hero panels at the atrium zoom; in front of the founder's hat, which wears it like a sash)
	D.neon(self, "GRAND ATRIUM", 716.0, SY + 10.2, -1.6, Color("ffd23f"), 80)
	Kit.label(self, "OUR FOUNDER\n(VERY HUMBLE)", 716.0, SY + 2.4, -1.4, Color("f4ead2")).font_size = 34
	D.whale(self, 664.0, 770.0, SY + 8.0, -24.0)
	D.fish_school(self, 700.0, SY + 10.0, -12.0, 7, 30.0, Color("ff7ad9"))
	D.fish_school(self, 745.0, SY + 4.0, -10.0, 5, 24.0, Color("5af0ff"))
	D.leak(self, 672.0, SY + h - 1.0, SY, -2.8, 1.8)
	D.leak(self, 760.0, SY + h - 1.0, SY, -2.8, 1.2)
	_build_flood()


func _ballroom() -> void:
	Kit.ground(self, 770.0, 880.0, SY, stc)
	D.hall(self, 770.0, 880.0, SY, 11.0, {"wall": Color("a8344a"), "trim": Color("e8c060"), "win_every": 11.0, "win_w": 3.6,
		"floor_a": Color("f4ead2"), "floor_b": Color("c8323a")})
	Kit.block(self, 846.0, SY, 12.0, 1.2, stc, Color("6a2a3a"))   # the bandstand
	D.t_tipper(self, 812.0, SY + 2.4, 5.0, stc)   # dance-floor seesaws
	D.t_tipper(self, 828.0, SY + 2.4, 5.0, stc)
	_crate(820.0, SY, "heart")
	_crate(856.0, SY + 1.2, "gem")
	var b := D.batch()
	var gb := D.batch()
	for x in [790.0, 812.0, 834.0, 862.0]:
		D.chandelier(b, gb, x, SY + 8.0, -1.6)
	# curtains + a band of (empty) slop-covered instruments
	D.box(b, Vector3(1.6, 10.0, 0.6), Vector3(846.5, SY + 5.5, -3.4), Color("c8323a"))
	D.box(b, Vector3(1.6, 10.0, 0.6), Vector3(857.5, SY + 5.5, -3.4), Color("c8323a"))
	D.box(b, Vector3(12.0, 1.4, 0.6), Vector3(852.0, SY + 10.0, -3.4), Color("e8c060"))
	D.cyl(b, 0.7, 0.7, 0.9, Vector3(849.0, SY + 1.65, -2.4), Color("f4ead2"), Vector3(90, 0, 0))  # drum
	D.ball(b, 0.5, Vector3(855.0, SY + 2.0, -2.6), Color("5a8a34"), Vector3(1.2, 1.0, 1.0))   # ART (QA7 V-4): unlit slop, not a glowing green ball
	D.cyl(b, 0.3, 0.3, 2.6, Vector3(838.0, SY + 10.1, -0.8), Color("7a8a8a"))
	D.ring(b, 0.3, 0.5, Vector3(838.0, SY + 9.0, -0.8), D.BRASS, Vector3.ZERO)
	# a disco ball (art deco disco: anachronistic and proud of it)
	D.ball(b, 0.9, Vector3(825.0, SY + 9.0, -1.0), Color("aebccc"), Vector3.ONE, 8)   # ART (QA7 V-4): a faceted mirror ball, not a white glow orb
	D.cyl(b, 0.03, 0.03, 1.6, Vector3(825.0, SY + 10.7, -1.0), D.BRASS_D)
	# dining tables pushed to the back
	for x in [782.0, 798.0, 870.0]:
		D.cyl(b, 1.1, 1.1, 0.12, Vector3(x, SY + 1.0, -3.0), Color("f4ead2"))
		D.cyl(b, 0.1, 0.1, 1.0, Vector3(x, SY + 0.5, -3.0), D.BRASS_D)
		D.cyl(gb, 0.0, 0.07, 0.22, Vector3(x, SY + 1.2, -3.0), Color("ffd27a") * 0.7)   # ART (QA7 V-4): a candle flame, not a glow ball
	D.out(self, b, true, "Ballroom")
	D.glow_out(self, gb, 2.4)
	D.neon(self, "THE CORAL BALLROOM", 822.0, SY + 10.2, -3.7, Color("ff7ad9"), 100)
	D.neon(self, "TONIGHT: THE SLOP-SHUFFLE", 852.0, SY + 7.6, -3.0, Color("ffd23f"), 48)
	D.fish_school(self, 800.0, SY + 6.0, -12.0, 5, 22.0, Color("ffb04a"))


func _gallery() -> void:
	Kit.ground(self, 880.0, 932.0, SY, stc)
	D.hall(self, 880.0, 932.0, SY, 10.0, {"wall": Color("9aa89a"), "win_every": 9.0, "win_w": 3.0})
	var b := D.batch()
	# big leaky pipes along the back
	D.cyl(b, 0.7, 0.7, 52.0, Vector3(906.0, SY + 2.0, -3.4), Color("7a8a8a"), Vector3(0, 0, 90))
	D.cyl(b, 0.5, 0.5, 52.0, Vector3(906.0, SY + 7.2, -3.6), Color("8a7a5a"), Vector3(0, 0, 90))
	for x in [884.0, 896.0, 908.0, 920.0]:
		D.ring(b, 0.65, 0.9, Vector3(x, SY + 2.0, -3.4), D.BRASS, Vector3(0, 0, 90))
	D.out(self, b, true, "Pipes")
	D.leak(self, 890.0, SY + 7.0, SY, -2.4)
	D.leak(self, 914.0, SY + 7.0, SY, -2.4, 2.0)
	_crate(915.0, SY, "goo")
	_crate(930.0, SY, "heart")   # QA4: one last top-up before the Bathysphere (a 1UP on arcade)
	D.t_riser(self, 893.0, SY + 0.4, 3.0, stc, 5.6, 5.0)   # a brass elevator up to the pipe walk
	D.t_plat(self, 897.5, SY + 6.0, 8.0, stc)
	_crate(903.0, SY + 6.0, "gem")
	D.neon(self, "BALLAST HALL ->", 926.0, SY + 6.0, -3.6, Color("ff5a5a"), 64)
	Kit.prop(self, "pipe", 898.0, SY, -2.6)


func _ballast_hall() -> void:
	Kit.ground(self, 932.0, END_X + 30.0, SY, stc)
	D.hall(self, 932.0, END_X, SY, 17.0, {"wall": Color("6a7a80"), "trim": D.BRASS, "win_every": 12.0, "win_w": 7.0,
		"floor_a": Color("c9b48a"), "floor_b": Color("3a3a44")})
	var b := D.batch()
	var gb := D.batch()
	# big ballast tanks in the back + hazard stripes
	for x in [948.0, 972.0, 996.0]:
		D.cyl(b, 2.0, 2.0, 12.0, Vector3(x, SY + 6.0, -5.6), Color("4a6a72"), Vector3.ZERO, 16)
		D.ring(b, 2.0, 2.3, Vector3(x, SY + 3.0, -5.6), D.BRASS, Vector3.ZERO)
		D.ring(b, 2.0, 2.3, Vector3(x, SY + 9.0, -5.6), D.BRASS, Vector3.ZERO)
		D.ball(gb, 0.5, Vector3(x, SY + 12.5, -2.0), Color("ff5a5a"))
	D.out(self, b, true, "Ballast")
	D.glow_out(self, gb, 2.4)
	D.neon(self, "BALLAST HALL", 960.0, SY + 9.0, -3.6, Color("ff5a5a"), 110)   # (under the panels, pill and bark box)
	D.neon(self, "EXIT", 1004.0, SY + 5.0, -3.6, Color("7dff4f"), 80)


# ================================================================== playground (toys, routes, secrets)
## Main path stays forgiving (everything below is optional or lands you back on it).
## Split routes: PALM SWINGS (84..118), FORTRESS RAMPART + ZIP LINE (365..418),
## PNEUMATIC WALKWAY (525..580), CHANDELIER SWINGS (698..741), PIPE WALK (893..905).
## Tough secrets: CROW'S NEST (crumbler jump, 116.5), CHANDELIER CROWN (fling, 720.5),
## plus Curator Pinch's high-ledge grotto (256) and Mr. Upperton's hidden shaft (680).

func _toys_beach() -> void:
	var s := st.duplicate()
	s["goo"] = Color("9be33c")
	s["accent"] = Color("ff5a3a")
	s["plat"] = Color("c8a060")
	s["plat_top"] = Color("f2d89a")
	# spring-loaded lifeguard chairs
	D.t_spring(self, 31.0, 0.0, 5.5, s)
	D.t_spring(self, 81.0, 2.0, 5.0, s)
	D.t_spring(self, 162.0, 0.0, 7.5, s)
	var b := D.batch()
	for cx in [31.0, 81.0, 162.0]:
		var gy := 2.0 if cx == 81.0 else 0.0
		D.box(b, Vector3(0.12, 2.4, 0.12), Vector3(cx - 0.8, gy + 1.2, -1.0), Color("f4f0e8"))
		D.box(b, Vector3(0.12, 2.4, 0.12), Vector3(cx + 0.8, gy + 1.2, -1.0), Color("f4f0e8"))
		D.box(b, Vector3(1.9, 0.5, 0.2), Vector3(cx, gy + 2.3, -1.0), Color("e8443a"))
	# --- PALM SWINGS: rope swings between palms over the slop pit (high route)
	D.t_route(self, "palm swings", 84.0, 118.0, 4.4)
	D.t_swing(self, 91.8, 12.4, 3.2, s)
	D.t_swing(self, 98.3, 12.4, 3.2, s)
	D.t_plat(self, 102.0, 8.0, 6.0, s)
	# the slop pit has a bounce-goo net: a fall costs nothing
	D.t_goo(self, 104.1, 107.4, -1.0, s, 6.0)
	# CROW'S NEST secret: a crumbling hop, then a long jump up
	D.t_crumbler(self, 110.4, 9.6, 2.0, s)
	D.t_secret(self, "crow's nest", 116.6, 11.6, s, "life")
	for px in [91.8, 98.3]:
		D.cyl(b, 0.22, 0.32, 12.0, Vector3(px + 0.4, 6.6 + 0.4, -1.3), Color("8a6a3a"), Vector3(0, 0, 4.0))
		for a in 5:
			var ang := float(a) / 5.0 * TAU
			D.ball(b, 0.5, Vector3(px + 0.4 + cos(ang) * 1.3, 13.2 + sin(ang) * 0.25, -1.3 + sin(ang) * 0.6), Color("3a9a4a"), Vector3(2.4, 0.35, 1.0))
	D.box(b, Vector3(0.3, 0.3, 0.3), Vector3(116.6, 11.6 + 2.4, -0.6), Color("ffd23f"))
	D.out(self, b, true, "BeachToys")
	Kit.label(self, "PALM\nSWINGS", 86.5, 7.4, -1.2, Color("ffd23f")).font_size = 36
	# --- FORTRESS RAMPART: climb the chain, walk the wall, zip out over the gate
	D.t_route(self, "rampart zip", 365.0, 418.0, 12.0)
	D.t_chain(self, 365.4, 12.0, 0.8, s)
	D.t_plat(self, 366.0, 12.0, 14.0, s)
	_crate(369.0, 12.0, "heart")
	D.t_zip(self, Vector2(379.0, 13.8), Vector2(414.0, 5.6), s, 0.0)


func _toys_city() -> void:
	var s := stc.duplicate()
	s["goo"] = Color("5af0ff")
	s["accent"] = D.BRASS
	s["rock"] = D.BRASS_D
	# --- PNEUMATIC WALKWAY: jump into the tube's updraft (it starts above head height,
	# so walking under it is fine), ride up to a marble walkway with crumbling ledges
	D.t_route(self, "pneumatic walkway", 525.0, 580.0, SY + 5.0)
	D.t_updraft(self, 525.2, SY + 2.3, 2.2, 5.2, s, 55.0)
	D.t_plat(self, 528.0, SY + 7.0, 6.0, s)
	D.t_crumbler(self, 536.0, SY + 7.0, 2.4, s)
	D.t_plat(self, 540.5, SY + 7.0, 5.5, s)
	D.t_slider(self, 548.5, SY + 7.0, 3.0, s, 4.0, 4.0)
	D.t_plat(self, 557.5, SY + 7.0, 5.5, s)
	D.t_crumbler(self, 565.0, SY + 7.0, 2.4, s)
	D.t_plat(self, 569.5, SY + 7.0, 4.5, s)
	D.t_plat(self, 576.5, SY + 5.0, 3.5, s)
	_crate(560.0, SY + 7.0, "heart")
	var ab := D.batch()
	D.cyl(ab, 1.15, 1.15, 6.6, Vector3(526.3, SY + 5.8, -0.2), Color("bdf6ff"), Vector3.ZERO, 14)
	D.alpha_out(self, ab, 0.16)
	var b := D.batch()
	var gb := D.batch()
	D.ring(b, 1.1, 1.4, Vector3(526.3, SY + 2.4, -0.2), D.BRASS, Vector3.ZERO)
	D.ring(b, 1.1, 1.4, Vector3(526.3, SY + 9.0, -0.2), D.BRASS, Vector3.ZERO)
	D.neon(self, "PNEUMATIC EXPRESS", 527.0, SY + 1.4, -1.4, Color("5af0ff"), 30)
	# --- CHANDELIER SWINGS (atrium): a brass elevator up to a balcony, three chandeliers
	# to swing across over the Founder's statue, down onto the far balconies
	D.t_route(self, "chandelier swings", 698.0, 741.0, SY + 4.8)
	D.t_riser(self, 697.5, SY + 0.6, 3.0, s, 6.4, 5.0)
	D.t_plat(self, 702.0, SY + 7.0, 6.0, s)
	_crate(704.5, SY + 7.0, "gem")
	for cx in [710.8, 717.3, 723.8]:
		D.t_swing(self, cx, SY + 14.4, 3.0, s)
		D.chandelier(b, gb, cx, SY + 14.0, -0.9)
	D.t_plat(self, 727.5, SY + 8.2, 5.5, s)
	# CHANDELIER CROWN secret: fling up off the middle chandelier
	D.t_secret(self, "chandelier crown", 720.5, SY + 9.4, s, "life")   # (below the hero panels and clear of both swing arcs: 0.56 m at full swing)
	# shaft of brass for the elevator
	D.box(b, Vector3(0.2, 7.6, 0.2), Vector3(697.3, SY + 3.8, -0.9), D.BRASS_D)
	D.box(b, Vector3(0.2, 7.6, 0.2), Vector3(700.7, SY + 3.8, -0.9), D.BRASS_D)
	D.out(self, b, true, "CityToys")
	D.glow_out(self, gb, 2.2)
	# --- PIPE WALK (gallery): the brass elevator built in _gallery


func _grottos() -> void:
	# GROTTO's plan, adjusted: rides only pass under high_ledge/shaft rooms, so Auntie Purl's
	# crack-wall room sits 3.8 up (a tank's 3.2 m clears it) with an extra step to reach it.
	D.t_grotto(self, "pinch", 256.0, 0.0, "high_ledge")
	D.t_grotto(self, "upperton", 680.0, SY, "shaft")
	var purl := D.t_grotto(self, "purl", 788.0, SY, "crack_wall", {"h": 3.8})
	if purl != null:
		D.t_plat(self, 782.0, SY + 2.3, 1.6, stc)


## near the chandelier swings the camera leans up and widens so the bars read from the floor
func _atrium_focus() -> void:
	if main != null and main.cam != null and main.cam.has_method("add_focus"):
		main.cam.add_focus(Rect2(696.0, SY, 36.0, 15.2), 0.8)


func _cams() -> void:
	Kit.cam_zone(self, Rect2(78.0, -4.0, 44.0, 30.0), 1.3)      # palm swings + crow's nest
	Kit.cam_zone(self, Rect2(214.0, -4.0, 80.0, 30.0), 1.3)     # the blimp crossing
	Kit.cam_zone(self, Rect2(363.0, -4.0, 58.0, 30.0), 1.45)    # rampart + zip line
	Kit.cam_zone(self, Rect2(434.0, SY - 4.0, 76.0, 44.0), 1.2) # the Express Tube descent
	Kit.cam_zone(self, Rect2(520.0, SY - 2.0, 62.0, 14.0), 1.15) # pneumatic walkway
	Kit.cam_zone(self, Rect2(664.0, SY - 2.0, 92.0, 20.0), 1.4) # the tall Grand Atrium


# ================================================================== set pieces
## SLOP TSUNAMI (x 156..244): the sea stands up and chases the squad down the beach. The
## camera auto-scrolls (it does the pushing, like any auto-scroll: no damage), the wave sits
## behind the play plane at the left edge, and it fizzles out before Curator Pinch's grotto.
## ATRIUM FLOOD (the Grand Atrium lock, 718..754): the Baron opens the floodgates mid-fight;
## the water rises to 7.2 m (heroes swim up and leap onto the balconies), drains after.

func _tsunami_on() -> void:
	if _tsunami != null:
		_tsunami.start()
	if main != null and main.cam != null:
		main.cam.shake(0.35)


func _tsunami_off() -> void:
	if _tsunami != null:
		_tsunami.stop()


func _build_flood() -> void:
	add_medium("water", Rect2(FLOOD_X0, SY - 2.0, FLOOD_X1 - FLOOD_X0, 0.0))
	_flood_md = media[media.size() - 1]
	_flood_vis = Node3D.new()
	_flood_vis.name = "AtriumFlood"
	add_child(_flood_vis)
	_flood_vis.position = Vector3((FLOOD_X0 + FLOOD_X1) * 0.5, SY, 0)
	var b := D.batch()
	# the body of the water sits behind the play plane (heroes always read in front)
	D.box(b, Vector3(FLOOD_X1 - FLOOD_X0, 1.0, 3.6), Vector3(0, 0.5, -2.6), Color("2a9fc0"))
	var mi := D.alpha_out(_flood_vis, b, 0.45)
	mi.set_meta("no_bake", true)
	_flood_top = Node3D.new()
	_flood_vis.add_child(_flood_top)
	var tb := D.batch()
	D.box(tb, Vector3(FLOOD_X1 - FLOOD_X0, 0.12, 4.6), Vector3(0, 0, -1.9), Color("bff6ff"))
	var tm := D.alpha_out(_flood_top, tb, 0.55)
	tm.set_meta("no_bake", true)
	_flood_vis.visible = false


func _flood_step(delta: float) -> void:
	if _flood_state == "":
		return
	_flood_t += delta
	match _flood_state:
		"wait":
			if _flood_t > 2.5:
				_flood_state = "rise"
				if main != null:
					main.say("The water's rising! Swim up and keep shooting!", "HQ")
		"rise":
			_flood_h = minf(FLOOD_MAX, _flood_h + 0.55 * delta)
			if _lock.is_empty():
				_flood_state = "drain"
		"drain":
			_flood_h = maxf(0.0, _flood_h - 1.4 * delta)
			if _flood_h <= 0.0:
				_flood_state = ""
	if _flood_state == "wait" and _lock.is_empty():
		_flood_state = ""
	_flood_vis.visible = _flood_h > 0.02
	_flood_vis.get_child(0).scale = Vector3(1, maxf(0.01, _flood_h), 1)
	_flood_top.position.y = _flood_h
	if _flood_md.size() == 2:
		_flood_md[1] = Rect2(FLOOD_X0, SY - 2.0, FLOOD_X1 - FLOOD_X0, (_flood_h + 2.0) if _flood_h > 0.02 else 0.0)


## insert a set-piece event in x order (after events with the same x)
func _ins(e: Dictionary) -> void:
	var x := float(e["x"])
	var i := events.size()
	while i > 0 and float(events[i - 1].get("x", 0.0)) > x:
		i -= 1
	events.insert(i, e)


func _set_piece_events() -> void:
	_ins({"x": 152.0, "type": "say", "who": "HQ", "text": "Uh, Squad? The sea just stood up. Is it supposed to do that?"})
	_ins({"x": 156.0, "type": "cam", "mode": "auto_x", "speed": 4.2})
	_ins({"x": 156.0, "type": "call", "fn": _tsunami_on})
	_ins({"x": 158.0, "type": "say", "who": "BARON", "text": "SLOP TSUNAMI! Surf's up! Surf's VERY up!"})
	_ins({"x": 196.0, "type": "say", "who": "HQ", "text": "Don't look back! Okay, look back. Now RUN!"})
	_ins({"x": 244.0, "type": "cam", "mode": "x"})
	_ins({"x": 244.0, "type": "call", "fn": _tsunami_off})
	_ins({"x": 246.0, "type": "say", "who": "HQ", "text": "It fizzled out. Turns out slop has no stamina."})
	# pacing: a surprise per section + quirky radio
	_ins({"x": 92.0, "type": "wave", "foes": [_f("balloon_goon", 104.0, 10.5), _f("balloon_goon", 110.0, 9.0, 1.2)]})
	_ins({"x": 94.0, "type": "say", "who": "BARON", "text": "My balloon goons! Don't pop them. They cry."})
	_ins({"x": 300.5, "type": "say", "who": "SLOP", "text": "blorp."})
	_ins({"x": 436.0, "type": "say", "who": "HQ", "text": "Mind your head in the tube. And your feet. Mind everything."})
	_ins({"x": 538.0, "type": "wave", "foes": [{"kind": "chandelier_bat", "squad": "dive", "n": 4, "x": 550.0, "y": SY + 7.0, "delay": 0.0, "opts": {}}]})
	_ins({"x": 540.0, "type": "say", "who": "BARON", "text": "Chandelier bats! They came with the building."})
	_ins({"x": 676.0, "type": "say", "who": "SLOP", "text": "bloop bloop. (the slop is enjoying the view)"})
	_ins({"x": 754.0, "type": "call", "fn": func(): _flood_state = "wait"; _flood_t = 0.0})
	_ins({"x": 820.0, "type": "say", "who": "BARON", "text": "Stop bouncing on my dance floor! It's a SEESAW now. My fault."})
	_ins({"x": 896.0, "type": "wave", "foes": [_f("umbrella_goon", 906.0, SY + 9.0), _f("umbrella_goon", 913.0, SY + 9.5, 1.5)]})
	_ins({"x": 940.0, "type": "say", "who": "SLOP", "text": "BLORP! (that's slop for 'good luck')"})


# ================================================================== events

func _events() -> void:
	events = []
	var C := SY + 8.6   # Sogsworth ceiling for drippers
	_say(14.0, "HQ", "Slop Squad, GO! The Slop Baron has gooped the whole beach!")
	_say(42.0, "BARON", "Welcome to MY beach! Please wipe your feet. On my goons.")
	_wave(30.0, [_f("slop_crab", 38.0, 0.0), _f("slop_crab", 41.0, 0.0, 0.5), _f("goon_grunt", 44.0, 0.0, 0.9)])
	_wave(52.0, [_f("slop_gull", 60.0, 8.0), _f("slop_gull", 64.0, 9.0, 0.8), _f("goon_grunt", 37.0, 3.4, 0.4)])
	_captive(66.0, 1.0, "spread")
	_wave(80.0, [_f("goon_grunt", 88.0, 4.8), _f("slop_crab", 92.0, 2.0), _f("slop_crab", 95.0, 2.0, 0.6)])
	_wave(100.0, [_f("slop_gull", 106.0, 10.0), _f("slop_gull", 110.0, 8.0, 0.5), _f("goon_bazooka", 120.0, 2.0)])
	_cp(108.0)
	_wave(112.0, [{"kind": "gull_rider", "squad": "sine", "n": 5, "x": 130.0, "y": 8.0, "delay": 0.0, "opts": {}}])
	_say(116.0, "HQ", "Gull riders! Wipe out the whole squadron for a prize!")
	_wave(125.0, [_f("goon_grunt", 130.0, 2.0), _f("goon_grunt", 134.0, 2.0, 1.0), _f("slop_crab", 140.0, 2.0, 0.4)])
	_say(150.0, "BARON", "My goons are trained professionals! Mostly at napping.")
	_wave(156.0, [_f("balloon_goon", 168.0, 8.5), _f("balloon_goon", 176.0, 10.0, 1.5)])
	_wave(160.0, [_f("goon_grunt", 168.0, 0.0), _f("goon_bazooka", 176.0, 0.0, 0.6), _f("slop_gull", 170.0, 9.0, 1.0)])
	_wave(186.0, [_f("turret_nest", 190.0, 2.0), _f("goon_grunt", 197.0, 0.0, 0.5), _f("slop_crab", 199.0, 0.0, 1.2)])
	_cp(205.0)
	events.append({"x": 214.0, "type": "vehicle", "kind": "slop_tank", "y": 0.3})
	_say(214.0, "HQ", "A Slop Tank! Hop in with TRIANGLE. Bring a friend!")
	_say(224.0, "BARON", "Behold my blimp, the Lady Sloppington! Bombs away! Politely!")
	_wave(224.0, [_f("slop_blimp", 236.0, 9.0)])
	_wave(226.0, [_f("slop_crab", 232.0, 0.0), _f("slop_crab", 235.0, 0.0, 0.3), _f("slop_crab", 238.0, 0.0, 0.6), _f("slop_gull", 236.0, 9.0, 1.0)])
	_wave(246.0, [_f("goon_grunt", 255.0, 0.0), _f("slop_tank", 262.0, 0.0, 0.8)])
	_captive(252.0, 0.0, "rocket")
	_wave(272.0, [_f("goon_bazooka", 281.0, 0.0), _f("goon_grunt", 285.0, 0.0, 0.5), _f("slop_gull", 278.0, 10.0, 0.9)])
	_say(286.0, "BARON", "You'll never get past my fortress! It has a GATE!")
	_wave(300.0, [_f("goon_grunt", 318.0, 2.4), _f("goon_grunt", 322.0, 0.0, 0.6)])
	_cp(312.0)
	# --- mini-arena: the fortress courtyard
	events.append({"x": 362.0, "type": "lock", "w": 34.0, "until": "clear"})
	_say(362.0, "BARON", "Courtyard defence plan! (The plan is: everybody shoot.)")
	_wave(362.0, [
		_f("goon_grunt", 352.0, 0.0), _f("goon_bazooka", 355.0, 2.4, 0.3), _f("slop_crab", 333.0, 0.0, 1.0),
		_f("slop_gull", 345.0, 8.5, 2.0), _f("goon_grunt", 336.0, 2.4, 3.0), _f("turret_nest", 357.0, 0.0, 4.0),
		_f("slop_gull", 340.0, 8.0, 5.5), _f("slop_tank", 356.0, 0.0, 7.0), _f("goon_grunt", 344.0, 4.8, 8.0), _f("balloon_goon", 348.0, 7.5, 9.5)])   # QA4: flyers low so the lock never waits on someone off screen
	_wave(378.0, [{"kind": "gull_rider", "squad": "v", "n": 6, "x": 396.0, "y": 9.0, "delay": 0.0, "opts": {}}])
	_wave(380.0, [_f("goon_grunt", 388.0, 0.0), _f("goon_grunt", 392.0, 1.6, 0.7), _f("slop_crab", 396.0, 0.0, 0.3)])
	_say(412.0, "HQ", "That tube goes down to SOGSWORTH, the Baron's secret city under the sea!")
	_wave(414.0, [_f("goon_bazooka", 420.0, 0.0), _f("slop_gull", 422.0, 9.0, 0.5)])
	events.append({"x": 446.0, "type": "call", "fn": _to_city})
	_cp(452.0)
	_say(458.0, "BARON", "Next stop, Sogsworth! Mind the gap. There is no gap. Mind it anyway.")
	_wave(462.0, [_f("slophead", 470.0, _tube_y(470.0)), _f("slophead", 480.0, _tube_y(480.0), 0.8)])
	_wave(490.0, [_f("slophead", 500.0, _tube_y(500.0)), _f("deco_bot", 518.0, SY, 0.4)])
	# --- Sogsworth
	_say(524.0, "HQ", "Sogsworth! The city of tomorrow, today, now with extra slop. Free those interns!")
	_wave(535.0, [_f("deco_bot", 545.0, SY), _f("slophead", 550.0, SY, 0.5), _f("ceiling_dripper", 548.0, C, 0.0, {"ceil_y": C})])
	_captive(562.0, SY, "heavy")
	_wave(575.0, [_f("slophead", 585.0, SY), _f("slophead", 590.0, SY, 0.6), _f("ceiling_dripper", 582.0, C, 0.0, {"ceil_y": C})])
	_cp(590.0)
	_wave(596.0, [_f("umbrella_goon", 606.0, SY + 9.5)])
	_say(604.0, "HQ", "It's flooded! Tap X to swim up.")
	_wave(612.0, [_f("torpedo_eel", 632.0, SY + 4.0), _f("jelly_mine", 640.0, SY + 5.0), _f("jelly_mine", 646.0, SY + 2.0, 0.3), _f("angler_slop", 654.0, SY + 6.0, 0.8)])
	_wave(640.0, [_f("torpedo_eel", 660.0, SY + 2.0), _f("slop_crab", 656.0, SY, 0.5)])
	_cp(668.0)
	_wave(672.0, [_f("deco_bot", 682.0, SY), _f("slophead", 692.0, SY, 0.6), _f("ceiling_dripper", 694.0, SY + 8.6, 0.0, {"ceil_y": SY + 8.6})])
	events.append({"x": 680.0, "type": "call", "fn": _atrium_focus})
	_wave(700.0, [_f("waiter_bot", 712.0, SY), _f("slophead", 706.0, SY + 2.4, 0.5), _f("umbrella_goon", 714.0, SY + 13.0, 1.2), _f("umbrella_goon", 722.0, SY + 13.5, 2.6)])
	# --- mini-arena 2: the Grand Atrium
	events.append({"x": 754.0, "type": "lock", "w": 36.0, "until": "clear"})
	_say(754.0, "BARON", "Open the floodgates! ...I just had this floor polished.")
	_wave(754.0, [
		_f("deco_bot", 746.0, SY, 0.0, NE), _f("slophead", 734.0, SY, 0.4), _f("ceiling_dripper", 744.0, SY + 8.6, 0.0, {"ceil_y": SY + 8.6}),
		_f("waiter_bot", 750.0, SY, 2.0), _f("slophead", 737.0, SY + 4.8, 3.0), _f("deco_bot", 726.0, SY + 2.4, 5.0, NE),
		_f("slophead", 748.0, SY + 2.4, 6.5), _f("waiter_bot", 728.0, SY, 8.0, NE)])
	_captive(764.0, SY, "goo")
	_cp(774.0)
	_say(782.0, "BARON", "Tonight in the Coral Ballroom: the SLOP-SHUFFLE! Dress code: goo.")
	_wave(786.0, [{"kind": "chandelier_bat", "squad": "loop", "n": 5, "x": 800.0, "y": SY + 6.0, "delay": 0.0, "opts": {}}])
	_wave(790.0, [_f("waiter_bot", 800.0, SY), _f("waiter_bot", 806.0, SY, 0.8), _f("slophead", 810.0, SY, 1.2)])
	_wave(830.0, [_f("waiter_bot", 848.0, SY + 1.2), _f("deco_bot", 854.0, SY + 1.2, 0.5), _f("ceiling_dripper", 838.0, SY + 8.6, 0.0, {"ceil_y": SY + 8.6})])
	_captive(862.0, SY + 1.2, "flame")
	_wave(866.0, [_f("slophead", 876.0, SY), _f("slophead", 880.0, SY, 0.5), _f("slophead", 884.0, SY, 1.0)])
	_cp(890.0)
	_wave(898.0, [_f("ceiling_dripper", 905.0, C, 0.0, {"ceil_y": C}), _f("ceiling_dripper", 912.0, C, 0.0, {"ceil_y": C}),
		_f("ceiling_dripper", 919.0, C, 0.0, {"ceil_y": C}), _f("deco_bot", 922.0, SY, 0.6)])
	_say(926.0, "HQ", "Big brass thing ahead. Big brass BOSS thing.")
	_say(962.0, "BARON", "Behold my BATHYSPHERE! It has a cupholder!")
	events.append({"x": BOSS_ARENA.end.x, "type": "boss", "id": "bathysphere", "arena": BOSS_ARENA})
	events.append({"x": BOSS_ARENA.end.x + 8.0, "type": "end"})
	_set_piece_events()


func _to_city() -> void:
	if main != null and main.has_method("apply_env"):
		main.apply_env(stc)
	biome = "city"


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
	_flood_step(delta)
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


# ------------------------------------------------------------------ ART (visual only)

## set-dressing vignettes behind the play plane on this mission's Kit.ground runs
func _art_dress() -> void:
	Kit.Art.dress(self, -60.0, 400.0, "beach", 1.0)
	Kit.Art.dress(self, 400.0, END_X, "city", 1.0)
