extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 4: ORBITAL SLOP STATION (LEVELS-B).
## The rocket from M3 docks (badly) at Station Sunny-Side: docking bay, goo-filled
## corridors, AIRLOCK 3 blows (a zero-g "space" stretch with drifting floor chunks and
## junk), the hydroponics garden gone slop (giant googly veggies), then a jet-pod EVA
## outside the hull (auto-scrolling shmup over the hull, Earth below, debris), back in
## through the observation deck with the giant window onto Earth, and the station's eye
## boss in the core. `route` lists the intended footholds in order (flag "space" =
## floating is allowed there, so gaps don't need a normal jump).
## Optional fun (PLAYGROUND toys) sits on top of the forgiving main path: `optional` lists
## each side route (toy, where it leaves and rejoins), `secrets` the tough challenge ledges;
## grottos come from GROTTO. The jet pods get parked at the inner hatch after the EVA.

const BL = preload("res://scripts/bs_biome_launch.gd")
const BS = preload("res://scripts/bs_biome_station.gd")
const Play = preload("res://scripts/bs_play.gd")

const CEIL := 9.0
const BREACH0 := 206.0
const BREACH1 := 290.0
const EVA0 := 438.0
const EVA1 := 648.0
const ARENA := Rect2(776.0, 3.2, 34.0, 17.0)

var st: Dictionary
var route: Array = []
var optional: Array = []
var secrets: Array = []
var grottos: Array = []
var _sweep_t := 0.0
var _breached := false
var _wind_t := 0.0
var _debris: Array = []


func _init() -> void:
	title = "ORBITAL SLOP STATION"
	subtitle = "Mission 4: the station is sloppy and the view is fantastic"
	music = "m4"
	length = 840.0
	spawn = Vector3(4, 0.2, 0)
	biome = "station"


func build_steps() -> Array:
	st = Kit.style(biome)
	# darker hull panels so heroes pop; the stock station look is very bright
	st["ground"] = Color("4e5570")
	st["top"] = Color("8fa0c0")
	return [
		func(): Kit.env(self, st),
		_part_sky,
		_part_dock,
		_part_corridor,
		_part_breach,
		_part_garden,
		_part_eva,
		_part_window,
		_part_core,
		_part_play,
		_part_grottos,
		_part_events,
		_part_set_pieces,
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
	]


# ------------------------------------------------------------------ helpers

func _run(x0: float, x1: float, y: float, flag: String = "") -> void:
	Kit.ground(self, x0, x1, y, st)
	route.append([Vector2(x0 + 0.4, y), flag])
	route.append([Vector2(x1 - 0.4, y), flag])


func _rp(x: float, y: float, flag: String = "") -> void:
	route.append([Vector2(x, y), flag])


func _crowd(kind: String, xs: Array, y: float, d0: float = 0.0, dd: float = 0.6, opts: Dictionary = {}) -> Array:
	var out: Array = []
	var d := d0
	for x in xs:
		out.append({"kind": kind, "x": float(x), "y": y, "delay": d, "opts": opts})
		d += dd
	return out


func _glow_box(s: Vector3, c: Color, pos: Vector3, g: float = 1.2) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = load("res://scripts/toon.gd").box_mesh(s)
	mi.material_override = load("res://scripts/toon.gd").mat(c, false, g)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ------------------------------------------------------------------ build parts

func _part_sky() -> void:
	# station-module silhouettes only behind the first corridors; real space after that
	var before := get_child_count()
	Kit.backdrop(self, st, -40.0, 190.0)
	BS.drop_floor(self, before)
	BS.starfield(self, -40.0, 880.0, 520)
	BS.earth(self, Vector3(262.0, -14.0, -110.0), 30.0)

func _part_dock() -> void:
	_run(-20.0, 70.0, 0.0)
	BS.corridor(self, -20.0, 70.0, 0.0, CEIL, st)
	BS.dressing(self, 8.0, 66.0, 0.0, CEIL, 3)
	# the HOPEFUL 9 nose, parked through the bay wall (badly)
	var r := BL.rocket(self, -6.0, 3.0, 22.0, Color("c94a3a"), -2.0)
	r.rotation_degrees = Vector3(0, 0, -78)
	var l := Kit.label(self, "STATION SUNNY-SIDE", 22.0, 6.6, -3.4, Color("5af0ff"))
	l.font_size = 96
	Kit.label(self, "now slop-side up!", 22.0, 5.1, -3.4, Color("9aff4f"))
	Kit.label(self, "PARKING: NOT LIKE THAT", 4.0, 7.6, -3.4, Color("ffcf3a"))
	BS.door(self, 46.0, 0.0, 6.0, Color("5af0ff"), "DECK A")
	Kit.crate(self, 12.0, 0.0, "heavy")
	Kit.crate(self, 34.0, 0.0)
	Kit.crate(self, 34.0, 1.3, "gem")
	Kit.platform(self, 52.0, 3.6, 6.0, st)
	Kit.barrel(self, 60.0, 0.0)


func _part_corridor() -> void:
	# a stepped corridor: floor rises, a sunken goo channel, catwalks
	Kit.ground(self, 70.0, 112.0, 0.0, st)
	_rp(70.4, 0.0)
	Kit.block(self, 92.0, 0.0, 5.0, 1.6, st, Color("8a93a6"))
	_rp(91.6, 0.0)
	_rp(92.4, 1.6)
	_rp(96.6, 1.6)
	_rp(97.4, 0.0)
	_rp(111.6, 0.0)
	Kit.pit(self, 112.0, 115.0, st)
	_run(115.0, 150.0, 1.2)
	_run(150.0, 206.0, 1.2)
	BS.corridor(self, 70.0, 206.0, 0.0, CEIL, st)
	BS.dressing(self, 72.0, 110.0, 0.0, CEIL, 4)
	BS.dressing(self, 116.0, 204.0, 1.2, CEIL - 1.2, 5)
	Kit.platform(self, 126.0, 4.6, 7.0, st)
	Kit.platform(self, 166.0, 4.8, 6.0, st)
	Kit.platform(self, 182.0, 4.8, 6.0, st)
	BS.door(self, 140.0, 1.2, 6.0, Color("5af0ff"), "DECK B")
	Kit.crate(self, 129.0, 4.6, "spread")
	Kit.crate(self, 186.0, 4.8, "goo")
	Kit.label(self, "PLEASE WIPE YOUR SLOP", 104.0, 6.8, -3.4, Color("ffcf3a"))
	_glow_box(Vector3(3.0, 0.2, 2.0), Color("9aff4f"), Vector3(113.5, -0.6, 0.0), 1.4)
	for x in [80.0, 120.0, 160.0, 196.0]:
		Kit.prop(self, "bubble_jar", x, 0.0 if x < 112.0 else 1.2, -2.6)


func _part_breach() -> void:
	# floor chunks drifting in a zero-g stretch (the "space" zone covers it)
	Kit.zone(self, "space", Rect2(BREACH0 + 4.0, -20.0, BREACH1 - BREACH0 - 6.0, 36.5))
	var chunks := [[206.0, 216.0, 1.2], [222.0, 230.0, 2.2], [237.0, 244.0, 3.6], [251.0, 261.0, 1.4], [268.0, 290.0, 1.2]]
	for c in chunks:
		Kit.ground(self, c[0], c[1], c[2], st, 2.2)
		_rp(c[0] + 0.4, c[2], "space")
		_rp(c[1] - 0.4, c[2], "space")
	BS.breach(self, BREACH0, BREACH1, 0.0, CEIL, st)
	BS.ceiling(self, BREACH0, BREACH0 + 6.0, CEIL, st)
	BS.ceiling(self, BREACH1 - 6.0, BREACH1, CEIL, st)
	# escape step: a hero who jets onto the exit ceiling's top (y 10.4) can hop up onto the
	# garden roof (13.4), where the roof guard drops them back inside
	Kit.platform(self, 288.2, CEIL + 2.9, 1.8, st)
	Kit.crate(self, 240.0, 3.6, "flame")
	Kit.platform(self, 255.0, 6.0, 4.0, st)
	var kinds := ["crate", "wrench", "duck", "panel", "rock", "crate", "panel", "wrench"]
	for i in kinds.size():
		var d := BS.debris(self, 212.0 + i * 9.5, 5.0 + float((i * 5) % 7), -1.5 - float(i % 3) * 3.0, 0.9 + float(i % 2) * 0.4, kinds[i])
		_debris.append(d)
	_lid(BREACH0, BREACH1, 16.5)   # zero-g: nobody jets off into the sky (the secret shelf is at 13)
	var sign := Kit.label(self, "ZERO-G: HOLD JUMP TO JET!", 214.0, 8.0, -2.0, Color("ffcf3a"))
	sign.font_size = 60


func _part_garden() -> void:
	_run(290.0, 334.0, 1.2)
	Kit.pit(self, 334.0, 337.5, st)
	_run(337.5, 372.0, 1.2)
	Kit.slope(self, 372.0, 1.2, 380.0, 3.2, st)
	_rp(379.6, 3.2, "slope")
	_run(380.0, 438.0, 3.2)
	BS.corridor(self, 290.0, 438.0, 0.0, CEIL + 3.0, st, false)
	# greenhouse glass ribs + grow lamps + giant goofy veggies
	var x := 292.0
	while x < 436.0:
		Toon_box(Vector3(0.3, CEIL + 3.0, 0.3), Color("9ad0c0"), Vector3(x, (CEIL + 3.0) * 0.5, -3.3))
		x += 8.0
	for gx in [300.0, 324.0, 348.0, 396.0, 420.0]:
		_glow_box(Vector3(5.0, 0.2, 1.0), Color("ff7ad9"), Vector3(gx, CEIL + 2.0, -2.2), 1.3)
	var veg := [["carrot", 298.0], ["tomato", 312.0], ["cabbage", 330.0], ["pea", 352.0], ["carrot", 366.0], ["tomato", 392.0], ["cabbage", 410.0], ["carrot", 428.0]]
	for v in veg:
		BS.veggie(self, v[0], v[1], 1.2 if v[1] < 375.0 else 3.2, -2.6, 1.2)
	BS.vines(self, 292.0, 436.0, CEIL + 3.0)
	for sx in range(296, 436, 6):
		if sx > 368 and sx < 384:
			continue   # no planters on the ramp
		Toon_box(Vector3(5.0, 0.5, 1.2), Color("6a4a2a"), Vector3(float(sx), (1.2 if sx < 375 else 3.2) + 0.2, -2.0))
	Kit.label(self, "HYDROPONICS\n(they grew)", 304.0, 8.6, -3.0, Color("9aff4f"))
	Kit.platform(self, 344.0, 3.4, 6.0, st)
	Kit.platform(self, 398.0, 6.6, 6.0, st)
	Kit.crate(self, 346.0, 3.4, "laser")
	Kit.crate(self, 400.0, 6.6, "heart")


# ------------------------------------------------------------------ playground (optional fun)

## mid: "from" / "to" / "both" = that end is on another side route, not the main path
func _opt(name: String, kind: String, toy: Node3D, from: Vector2, to: Vector2, goal: float = 0.0, mid: String = "") -> void:
	optional.append({"name": name, "kind": kind, "toy": toy, "from": from, "to": to, "goal": goal, "mid": mid})


func _secret(name: String, x: float, y: float, item: String) -> void:
	Play.secret(self, x, y, st, item)
	secrets.append({"name": name, "pos": Vector2(x, y)})


func _part_play() -> void:
	var sl := st.duplicate()
	sl["goo"] = Color("9aff4f")
	sl["mush"] = Color("6fd04a")
	# --- dock: a cable chain up to a maintenance catwalk, zip line back down
	var ch := Play.chain(self, 30.0, 5.6, 0.0, sl, "chain")
	Kit.platform(self, 29.0, 5.6, 9.0, st)
	var zp := Play.zipline(self, Vector2(37.6, 7.4), Vector2(49.0, 4.4), sl, 0.0)
	Kit.label(self, "MAINTENANCE ONLY\n(and heroes)", 33.0, 8.2, -2.0, Color("ffcf3a")).font_size = 36
	_opt("dock cable", "chain", ch, Vector2(29.0, 0.0), Vector2(32.0, 5.6), 0.0, "to")
	_opt("dock zip", "zip", zp, Vector2(36.6, 5.6), Vector2(51.0, 0.0), 0.0, "from")
	# --- corridor: air-vent fans up to the catwalks; crumbling hull plates in between
	var f1 := Play.updraft(self, 123.0, 1.2, 2.0, 4.2, sl, 60.0)
	_opt("corridor fan", "updraft", f1, Vector2(122.4, 1.2), Vector2(129.0, 4.6), 4.6, "to")
	var f2 := Play.updraft(self, 150.4, 1.2, 2.0, 4.0, sl, 60.0)
	for c in [[153.6, 4.8], [158.0, 5.2], [162.4, 5.0], [174.0, 5.0], [178.4, 4.9]]:
		Play.crumbler(self, c[0], c[1], 2.4, sl, 0.9, 3.5)
	_opt("hull plates", "updraft", f2, Vector2(149.8, 1.2), Vector2(190.0, 1.2), 4.8)
	# --- breach: an air leak tugs you back toward the hole; a tough float to a secret shelf
	Play.wind(self, Rect2(242.0, 7.5, 14.0, 9.0), Vector2(-5.0, 0.0), sl, 1.2)
	_secret("breach shelf", 250.0, 13.0, "life")
	Kit.label(self, "AIR LEAK\nhold on to something", 249.0, 15.6, -1.6, Color("5af0ff")).font_size = 36
	Kit.cam_zone(self, Rect2(206.0, -5.0, 84.0, 30.0), 1.2)
	# --- hydroponics: bouncy cabbage, wobbly planter tippers, a tough hop to a secret
	var mu := Play.mushroom(self, 339.6, 1.2, sl, 5.0, 2.6, 1.6)
	for c in [[343.0, 6.2], [350.6, 6.8], [358.2, 6.4]]:
		Play.tipper(self, c[0], c[1], 5.0, sl)
	_secret("veggie shelf", 365.8, 8.4, "gem")
	var vine := Play.chain(self, 398.8, 6.6, 3.2, sl, "vine")
	_opt("bouncy cabbage", "spring", mu, Vector2(337.8, 1.2), Vector2(368.0, 1.2), 6.2)
	_opt("garden vine", "chain", vine, Vector2(396.0, 3.2), Vector2(400.0, 6.6), 0.0, "to")
	Kit.cam_zone(self, Rect2(336.0, 0.0, 36.0, 14.0), 1.15)
	# --- observation deck: a cable up to the window frame, zip down past the view
	var ch2 := Play.chain(self, 677.4, 9.6, 3.2, sl, "chain")
	Kit.platform(self, 676.5, 9.6, 7.5, st)
	var zp2 := Play.zipline(self, Vector2(683.6, 11.4), Vector2(706.0, 7.0), sl, 3.2)
	_opt("window cable", "chain", ch2, Vector2(676.0, 3.2), Vector2(680.0, 9.6), 0.0, "to")
	_opt("window zip", "zip", zp2, Vector2(682.6, 9.6), Vector2(709.0, 3.2), 0.0, "from")
	Kit.cam_zone(self, Rect2(672.0, 0.0, 40.0, 16.0), 1.15)


func _part_grottos() -> void:
	var G = load("res://scripts/bs_grotto.gd")
	if G == null:
		return
	for row in [["parsnip", 300.0, 1.2, "crack_wall"], ["sock", 664.0, 3.2, "curtain"]]:
		var g = G.place(self, row[0], row[1], row[2], row[3])
		if g != null:
			grottos.append(g)


## An invisible ceiling (collision only, nothing to bake) over the zero-g stretches.
func _lid(x0: float, x1: float, y: float) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(x1 - x0, 1.0, 8.0)
	cs.shape = bx
	b.add_child(cs)
	b.position = Vector3((x0 + x1) * 0.5, y + 0.5, 0)
	b.name = "Lid"
	add_child(b)


func Toon_box(s: Vector3, c: Color, pos: Vector3) -> void:
	load("res://scripts/toon.gd").box(self, s, c, pos, Vector3.ZERO, false)


func _part_eva() -> void:
	# out the hatch: the hull is a long safe floor, the rest is space
	_run(438.0, EVA1, 3.2)
	Kit.zone(self, "space", Rect2(EVA0 + 6.0, -20.0, EVA1 - EVA0 - 8.0, 42.0))
	_lid(EVA0, EVA1, 22.0)
	BS.door(self, 441.0, 3.2, 6.0, Color("ffcf3a"), "HATCH 2: EVA")
	BS.hull_bits(self, 450.0, EVA1, 3.2)
	for sx in [470.0, 540.0, 610.0]:
		BS.solar(self, sx, 14.0, -9.0, 18.0)
	BS.earth(self, Vector3(560.0, -78.0, -100.0), 92.0)
	var kinds := ["rock", "rock", "panel", "rock", "duck", "rock", "wrench", "rock", "crate", "rock", "rock", "panel"]
	for i in kinds.size():
		# a few small rocks drift in FRONT of the play plane (parallax); they stay small and
		# fade when they cross a hero. Flat panels / crates always drift behind (QA2: a big
		# foreground panel hid a whole jet pod)
		var front: bool = i % 4 == 3 and kinds[i] == "rock"
		var zz := 3.5 if front else -6.0 - float((i * 7) % 5) * 4.0
		var sc := 0.8 if front else 1.0 + float(i % 3) * 0.6
		var d := BS.debris(self, 470.0 + i * 15.0, 8.0 + float((i * 3) % 8), zz, sc, kinds[i])
		d.set("vel", Vector3(-1.5 - float(i % 3), 0, 0))
		if front:
			d.add_to_group("bs_cam_fade")
		_debris.append(d)
	Kit.label(self, "WATCH THE PAINT", 500.0, 4.6, -1.8, Color("ffcf3a"))
	# floating supply crates (up in the air, so the auto-scroll never pins anyone)
	Kit.crate(self, 520.0, 9.0, "rocket")
	Kit.crate(self, 590.0, 11.0, "spread")


func _part_window() -> void:
	_run(EVA1, 712.0, 3.2)
	Kit.pit(self, 712.0, 715.5, st)
	_run(715.5, 760.0, 3.2)
	# the observation deck: a giant window frame (no back wall) onto Earth
	BS.ceiling(self, EVA1, 760.0, CEIL + 4.0, st)
	BS.door(self, EVA1 + 3.0, 3.2, 6.0, Color("5af0ff"), "OBSERVATION DECK")
	var y0 := 3.2
	Toon_box(Vector3(112.0, 1.0, 0.6), Color("8a93a6"), Vector3(704.0, y0 + 0.5, -4.4))
	Toon_box(Vector3(112.0, 0.8, 0.6), Color("8a93a6"), Vector3(704.0, CEIL + 3.4, -4.4))
	var x := EVA1
	while x <= 760.0:
		Toon_box(Vector3(0.5, CEIL + 1.5, 0.6), Color("a8b0c0"), Vector3(x, y0 + (CEIL + 1.0) * 0.5, -4.4))
		x += 14.0
	_earth = BS.earth(self, Vector3(700.0, 6.0, -95.0), 34.0)
	Kit.fade_tag(_earth)   # keeps it a live node (never baked) so the spin cycle can swing it
	Kit.label(self, "PLEASE DO NOT TAP THE GLASS", 702.0, 12.0, -4.0, Color("eef0f4"))
	Kit.platform(self, 690.0, 6.0, 6.0, st)
	Kit.platform(self, 728.0, 6.8, 6.0, st)
	Kit.crate(self, 692.0, 6.0, "heavy")
	Kit.crate(self, 745.0, 3.2, "goo")
	for bx in [664.0, 700.0, 740.0]:
		Kit.prop(self, "bubble_jar", bx, 3.2, -3.0)


func _part_core() -> void:
	_run(760.0, 840.0, 3.2)
	BS.corridor(self, 760.0, 840.0, 3.2, CEIL + 7.0, st, false)
	BS.dressing(self, 812.0, 838.0, 3.2, CEIL + 3.8, 6)
	BS.door(self, 764.0, 3.2, 7.0, Color("ff5a5a"), "STATION CORE")
	Kit.platform(self, 784.0, 7.6, 6.0, st)
	Kit.platform(self, 800.0, 7.6, 6.0, st)
	# a giant goo-ringed socket on the back wall (the eye lives here)
	var T = load("res://scripts/toon.gd")
	var ring := MeshInstance3D.new()
	ring.mesh = T.torus_mesh(5.0, 6.4)
	ring.material_override = T.mat(Color("9aff4f"), false, 0.8)
	ring.rotation_degrees = Vector3(90, 0, 0)
	ring.position = Vector3(802.5, 11.7, -3.2)   # behind the eye's home spot
	add_child(ring)
	BS.door(self, 830.0, 3.2, 7.0, Color("9aff4f"), "ESCAPE POD")


# ------------------------------------------------------------------ events

func _part_events() -> void:
	var E: Array = []
	E.append({"x": 14.0, "type": "say", "who": "LAUNCH CONTROL", "text": "You docked! Sort of. The station is full of slop. Of course it is."})
	E.append({"x": 26.0, "type": "wave", "foes": _crowd("zerog_floater", [36.0, 40.0], 3.5, 0.0, 0.8)})
	E.append({"x": 40.0, "type": "say", "who": "SLOP BARON", "text": "Welcome to MY space station! Wipe your boots! Actually don't. More slop!"})
	E.append({"x": 46.0, "type": "wave", "foes": _crowd("laser_drone", [58.0, 62.0], 5.5, 0.0, 1.0) + _crowd("slop_blob", [56.0, 58.0], 3.6, 0.5)})
	E.append({"x": 70.0, "type": "checkpoint"})
	E.append({"x": 78.0, "type": "wave", "foes": _crowd("goon_grunt", [88.0, 100.0], 1.6) + _crowd("zerog_floater", [96.0], 5.0, 1.0)})
	E.append({"x": 104.0, "type": "captive", "item": "rocket", "y": 0.0})
	E.append({"x": 116.0, "type": "wave", "foes": [{"kind": "airlock_blob", "x": 130.0, "y": 1.2}] + _crowd("laser_drone", [124.0], 7.0, 1.0)})
	E.append({"x": 126.0, "type": "say", "who": "THE SLOP", "text": "squeeze... squeeze... we fit in the spacesuits now... hee"})
	E.append({"x": 146.0, "type": "wave", "foes": _crowd("zerog_floater", [154.0, 158.0, 162.0], 4.0, 0.0, 0.7)})
	E.append({"x": 156.0, "type": "checkpoint"})
	E.append({"x": 192.0, "type": "lock", "w": 32.0, "until": "clear"})
	E.append({"x": 192.0, "type": "say", "who": "STATION AI", "text": "Intruder alert. Also, slop alert. Also, have a nice day."})
	E.append({"x": 192.0, "type": "wave", "foes": [
		{"kind": "laser_drone", "x": 186.0, "y": 7.0}, {"kind": "laser_drone", "x": 170.0, "y": 7.5, "delay": 1.0},
		{"kind": "airlock_blob", "x": 188.0, "y": 1.2, "delay": 2.0},
		{"kind": "zerog_floater", "x": 178.0, "y": 5.0, "delay": 4.0}, {"kind": "zerog_floater", "x": 184.0, "y": 3.0, "delay": 4.5},
		{"kind": "goon_grunt", "x": 186.0, "y": 4.8, "delay": 7.0},
	]})
	E.append({"x": 200.0, "type": "checkpoint"})
	E.append({"x": 214.0, "type": "call", "fn": _breach})
	E.append({"x": 230.0, "type": "wave", "foes": _crowd("zerog_floater", [236.0, 246.0, 256.0], 6.0, 0.0, 0.6)})
	E.append({"x": 252.0, "type": "say", "who": "THE SLOP", "text": "floaty floaty floaty... wheee..."})
	E.append({"x": 262.0, "type": "wave", "foes": _crowd("laser_drone", [270.0, 278.0], 7.0, 0.0, 0.8) + _crowd("goo_eye", [282.0], 5.0, 1.0)})
	E.append({"x": 286.0, "type": "checkpoint"})
	# garden
	E.append({"x": 298.0, "type": "say", "who": "STATION AI", "text": "Welcome to Hydroponics. The vegetables are... looking at you."})
	E.append({"x": 300.0, "type": "wave", "foes": _crowd("slop_blob", [310.0, 313.0, 316.0], 1.2, 0.0, 0.4) + _crowd("goo_eye", [318.0], 6.0, 1.0)})
	E.append({"x": 322.0, "type": "captive", "item": "laser", "y": 1.2})
	E.append({"x": 336.0, "type": "wave", "foes": [{"kind": "mega_blob", "x": 356.0, "y": 1.2}] + _crowd("fuel_blob", [346.0], 4.8, 1.0)})
	E.append({"x": 360.0, "type": "checkpoint"})
	E.append({"x": 378.0, "type": "wave", "foes": _crowd("slop_blob", [388.0, 391.0, 394.0], 3.2, 0.0, 0.5)})
	E.append({"x": 420.0, "type": "lock", "w": 34.0, "until": "clear"})
	E.append({"x": 420.0, "type": "say", "who": "SLOP BARON", "text": "My prize-winning slop salad! Toss them, salad! TOSS THEM!"})
	E.append({"x": 420.0, "type": "wave", "foes": [
		# (QA2: the arena used to sit empty for seconds; the whole salad now lands within ~3 s)
		{"kind": "mega_blob", "x": 414.0, "y": 3.2, "delay": 0.0},
		{"kind": "goo_eye", "x": 404.0, "y": 9.0, "delay": 0.3}, {"kind": "goo_eye", "x": 412.0, "y": 9.5, "delay": 0.8},
		{"kind": "slop_blob", "x": 410.0, "y": 3.2, "delay": 2.0}, {"kind": "slop_blob", "x": 413.0, "y": 3.2, "delay": 2.4},
		{"kind": "laser_drone", "x": 410.0, "y": 8.0, "delay": 3.0},
	]})
	E.append({"x": 420.0, "type": "call", "fn": _second_helping.bind(420.0, {})})
	E.append({"x": 432.0, "type": "checkpoint"})
	# EVA
	E.append({"x": 440.0, "type": "call", "fn": _spawn_pods})
	E.append({"x": 444.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Jet Pods by the hatch! TRIANGLE to hop in. Mind the space rocks!"})
	E.append({"x": 462.0, "type": "cam", "mode": "auto_x", "speed": 4.6})
	E.append({"x": 476.0, "type": "wave", "foes": _crowd("zerog_floater", [486.0, 490.0, 494.0], 10.0, 0.0, 0.5)})
	E.append({"x": 500.0, "type": "wave", "foes": [{"kind": "drone_swarmer", "squad": "circle", "n": 6, "x": 520.0, "y": 10.0}]})
	E.append({"x": 524.0, "type": "say", "who": "SLOP BARON", "text": "Launch the CARRIER! The big one!"})
	E.append({"x": 520.0, "type": "say", "who": "THE SLOP", "text": "the big blue ball... we want it... it looks squishy... hee hee"})
	E.append({"x": 528.0, "type": "wave", "foes": [{"kind": "goon_carrier", "x": 560.0, "y": 11.0}]})
	E.append({"x": 550.0, "type": "checkpoint"})
	E.append({"x": 556.0, "type": "wave", "foes": _crowd("zerog_floater", [568.0], 6.0, 1.0)})
	E.append({"x": 584.0, "type": "wave", "foes": _crowd("laser_drone", [594.0, 598.0], 11.0, 0.0, 1.0) + _crowd("zerog_floater", [600.0, 604.0], 7.0, 0.5)})
	E.append({"x": 606.0, "type": "say", "who": "SLOP BARON", "text": "Stop flying around my station! You don't even have a space licence!"})
	E.append({"x": 612.0, "type": "wave", "foes": _crowd("mini_ufo", [622.0, 626.0], 12.0) + _crowd("goo_eye", [628.0, 632.0], 9.0, 0.6)})
	E.append({"x": 640.0, "type": "wave", "foes": [{"kind": "drone_swarmer", "squad": "sine", "n": 5, "x": 660.0, "y": 8.0}]})
	E.append({"x": 652.0, "type": "call", "fn": _park_pods})
	E.append({"x": 656.0, "type": "cam", "mode": "x"})
	E.append({"x": 658.0, "type": "checkpoint"})
	# observation deck
	E.append({"x": 664.0, "type": "say", "who": "STATION AI", "text": "Observation Deck. Please enjoy the view of Earth. Please do not slop the view of Earth."})
	E.append({"x": 672.0, "type": "wave", "foes": _crowd("goon_grunt", [682.0, 686.0], 3.2) + _crowd("laser_drone", [690.0], 9.0, 0.6)})
	E.append({"x": 690.0, "type": "captive", "item": "flame", "y": 3.2})
	E.append({"x": 700.0, "type": "wave", "foes": [{"kind": "airlock_blob", "x": 710.0, "y": 3.2}] + _crowd("zerog_floater", [706.0, 716.0], 8.0, 0.8)})
	E.append({"x": 744.0, "type": "lock", "w": 34.0, "until": "clear"})
	E.append({"x": 744.0, "type": "say", "who": "SLOP BARON", "text": "Look at that view! Soon it'll ALL be slop! Lovely, lovely slop!"})
	E.append({"x": 744.0, "type": "wave", "foes": [
		{"kind": "goon_bazooka", "x": 740.0, "y": 3.2, "delay": 0.0, "opts": NE},
		{"kind": "laser_drone", "x": 730.0, "y": 10.0, "delay": 0.3, "opts": NE}, {"kind": "laser_drone", "x": 722.0, "y": 11.0, "delay": 0.7, "opts": NE},
		{"kind": "airlock_blob", "x": 738.0, "y": 3.2, "delay": 2.0, "opts": NE},
		{"kind": "goo_eye", "x": 726.0, "y": 9.0, "delay": 2.8, "opts": NE}, {"kind": "goo_eye", "x": 736.0, "y": 9.0, "delay": 3.2, "opts": NE},
	]})
	E.append({"x": 744.0, "type": "call", "fn": _second_helping.bind(744.0, NE)})
	E.append({"x": 754.0, "type": "checkpoint"})
	E.append({"x": 790.0, "type": "say", "who": "THE SLOP", "text": "we see you... we see EVERYTHING... hee hee hee"})
	E.append({"x": 808.0, "type": "boss", "id": "station_eye", "arena": ARENA})
	E.append({"x": 826.0, "type": "say", "who": "LAUNCH CONTROL", "text": "The eye is closed! Escape pod's warm. Next stop: the Moon!"})
	E.append({"x": 830.0, "type": "end"})
	events = E


## QA4: with 3-4 heroes the two mini-arenas (x420 salad, x744 view) were over in
## 3-4 s. A second batch drops in 5-8 s after the lock, sized to the live squad:
## 1 hero = 1 extra foe, 2 = 2, 3+ = all 3 (solo locks already run long).
func _second_helping(lx: float, opts: Dictionary) -> void:
	var n := 4
	if main != null and main.has_method("living_players"):
		n = (main.living_players() as Array).size()
	var foes: Array = [
		{"kind": "goo_eye", "x": lx - 12.0, "y": 9.5, "delay": 5.0, "opts": opts},
		{"kind": "airlock_blob", "x": lx - 6.0, "y": 3.2, "delay": 6.5, "opts": opts},
		{"kind": "slop_blob", "x": lx - 20.0, "y": 3.2, "delay": 8.0, "opts": opts},
	]
	run_event({"x": lx, "type": "wave", "foes": foes.slice(0, clampi(n, 1, 3))})


func on_event(e: Dictionary) -> bool:
	var ty := String(e.get("type", ""))
	if ty == "lock":
		_add_barrier(float(e.get("x", 0.0)))
	elif ty == "boss":
		var ar: Rect2 = e.get("arena", Rect2())
		_add_barrier(ar.end.x if ar.size.x > 0.0 else float(e.get("x", 0.0)))
		# the arena zooms out to fit: lift the view so the Eye isn't squashed against the top
		cam_floor = ar.position.y + 6.0
		if main != null and main.cam != null:
			main.cam.floor_y = cam_floor
	return false


func _breach() -> void:
	if _breached or main == null:
		return
	_breached = true
	_wind_t = 2.2
	main.say("AIRLOCK BREACH! Everything not bolted down is going for a float!", "STATION AI")
	main.play_sfx("alarm")
	main.shake(0.9)
	main.play_sfx("boom_m")
	if main.fx != null:
		for i in 12:
			main.fx.puff(Vector3(BREACH0 + 8.0 + i * 3.0, randf_range(2.0, 8.0), randf_range(-2.0, 1.0)), Color(0.9, 0.95, 1.0), 3)
	_suck_foes()


## Roofs (anti-softlock): the corridors are closed boxes; a hero who ends up on top of a
## ceiling (a respawn drop from the screen top, a big jet) is put back on the floor below.
## (build 9: [284, 290, 9.6] = the top of the breach exit ceiling + the escape step, where a
## jetting hero could end up stranded above the garden door)
const ROOFS := [[-20.0, 206.0, 9.0], [206.0, 290.0, 16.5], [284.0, 290.0, 9.6], [290.0, 438.0, 12.0], [438.0, 648.0, 22.0], [648.0, 760.0, 13.0], [760.0, 840.0, 16.0]]


func _roof_guard() -> void:
	var r: Rect2 = main.screen_rect()
	for p in main.players:
		var pl := p as CharacterBody3D
		if pl == null or not bool(pl.get("alive")) or pl.get("in_vehicle") != null or pl.get("held_by") != null:
			continue
		var gp := pl.global_position
		for rf in ROOFS:
			if gp.x < float(rf[0]) or gp.x > float(rf[1]) or gp.y < float(rf[2]) + 0.6:
				continue
			# straight down through the roof, at the same x (kept on screen), onto the floor
			var x := clampf(gp.x, r.position.x + 1.5, r.end.x - 1.5)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, float(rf[2]) - 0.3, 0), Vector3(x, float(rf[2]) - 30.0, 0), 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			var fy: float = (hit["position"] as Vector3).y if not hit.is_empty() else 3.2
			pl.global_position = Vector3(x, fy + 0.3, 0)
			pl.velocity = Vector3.ZERO
			break


## End of the EVA: everyone hops out at the inner hatch and the pods drift off
## (no flying rides inside the observation deck or its grotto).
func _park_pods() -> void:
	if main == null:
		return
	for p in main.players:
		if p != null and p.get("in_vehicle") != null and p.has_method("exit_vehicle"):
			p.exit_vehicle(false)
	for v in get_tree().get_nodes_in_group("bs_vehicle"):
		var sp = v.get_script()
		if sp != null and str(sp.resource_path).ends_with("bs_veh_jet_pod.gd"):
			v.queue_free()
	main.say("Pods parked! Inside, everyone. Wipe your space-feet.", "LAUNCH CONTROL")


func _spawn_pods() -> void:
	if main == null:
		return
	var n := maxi(1, main.players.size())
	for i in n:
		main.spawn_vehicle("jet_pod", Vector3(EVA0 + 6.0 + i * 3.2, 4.6, 0))


# ------------------------------------------------------------------ runtime

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not started or main == null or cleared:
		return
	_guards(delta)
	_safety(delta)
	_roof_guard()
	_spin_step(delta)
	# the breach gust: a friendly shove forward (never backward)
	if _wind_t > 0.0:
		_wind_t -= delta
		for p in main.players:
			var pl := p as Node3D
			if pl != null and bool(pl.get("alive")) and pl.get("in_vehicle") == null:
				var gp := pl.global_position
				if gp.x > BREACH0 - 12.0 and gp.x < BREACH1:
					pl.global_position.x += 3.0 * delta
	# EVA debris drifts left; wrap it back to the right of the view
	if main.cam != null:
		var r: Rect2 = main.screen_rect()
		for d in _debris:
			var n := d as Node3D
			if n != null and n.get("vel") != Vector3.ZERO and n.position.x < r.position.x - 25.0 and r.end.x < EVA1:
				n.call("shift", Vector3(r.size.x + 45.0, 0, 0))


## Anti-softlock: while a "clear" lock holds the camera, foes far off screen are tidied
## up, and a lock that drags past 60 s pops whatever is left.
func _safety(delta: float) -> void:
	if _lock.is_empty() or _lock_age < 8.0:
		return
	_sweep_t += delta
	if _sweep_t < 1.0:
		return
	_sweep_t = 0.0
	var r: Rect2 = main.screen_rect().grow(9.0)
	var until = _lock.get("until", "clear")
	if not (until is String and until == "clear"):
		return   # boss fights: hands off (boss parts may live off screen)
	var stale: bool = t - _lock_t > 25.0   # stragglers (stuck or hidden) never hold a lock long
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		var n := e as Node3D
		if n == null or not is_instance_valid(n) or n == boss or n.is_in_group("bs_boss"):
			continue
		if n.get_script() != null and (str(n.get_script().resource_path).ends_with("bs_foe_part.gd") or str(n.get_script().resource_path).ends_with("bs_foe_airship.gd")):
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		var p := n.global_position
		if not r.has_point(Vector2(p.x, p.y)):
			n.queue_free()
		elif stale and n.has_method("bs_hit"):
			n.bs_hit(999.0, p, "boom", null)


# ------------------------------------------------------------------ anti-softlock guards
## (same recipe as LEVELS-A) 1) an invisible wall at a lock's right edge so nobody walks
## out of an arena while the camera is held (removed when the lock ends); 2) a boss that
## started dying but got bumped into another state still finishes dying.

var _barrier: StaticBody3D = null
var _boss_dying_t := 0.0
var _lock_age := 0.0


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
	_barrier.global_position = Vector3(x + 0.6, ground_y(x - 1.0) + 39.6, 0)


func _guards(delta: float) -> void:
	if _lock.is_empty():
		_lock_age = 0.0
		if _barrier != null and is_instance_valid(_barrier):
			_barrier.queue_free()
		_barrier = null
	else:
		_lock_age += delta
	if boss != null and is_instance_valid(boss) and bool(boss.get("dying")):
		var bst := str(boss.get("state"))
		if bst != "dying" and bst != "gone":
			_boss_dying_t += delta
			if _boss_dying_t > 1.0 and boss.has_method("go"):
				boss.go("dying")
				_boss_dying_t = 0.0
		else:
			_boss_dying_t = 0.0


# ------------------------------------------------------------------ set pieces (LEVELS-A pass)
## AIRLOCK BLOWOUT: when Airlock 3 blows, every foe on screen gets sucked out into space
## (spinning, shrinking, waving goodbye). Heroes only get the friendly forward gust.
## SPIN CYCLE: during the observation-deck fight the station's spin thrusters misfire and
## Earth whirls round and round the window. Pure spectacle: the floor never moves.
const NE := {"elite": false}
var _earth: Node3D
var _spin_t := -1.0
var _spin_a := 0.0
var _spun := false


func _part_set_pieces() -> void:
	var X: Array = []
	X.append({"x": 30.0, "type": "say", "who": "STATION AI", "text": "Gift shop is closed. Gift shop is also slop."})
	X.append({"x": 196.0, "type": "say", "who": "SLOP BARON", "text": "Guard Airlock 3, boys! And whatever you do, don't lean on the big red button."})
	X.append({"x": 197.0, "type": "wave", "foes": _crowd("goon_grunt", [207.0, 210.0, 213.0], 1.2, 0.0, 0.3, NE) + _crowd("laser_drone", [211.0], 6.0, 0.4, 0.6, NE)})
	X.append({"x": 224.0, "type": "say", "who": "SLOP BARON", "text": "WHO LEANED ON THE BUTTON?!"})
	X.append({"x": 340.0, "type": "say", "who": "THE SLOP", "text": "carrots... with eyes... finally, someone gets us"})
	X.append({"x": 470.0, "type": "say", "who": "STATION AI", "text": "Reminder: space is big. Please don't touch it."})
	X.append({"x": 744.5, "type": "call", "fn": _spin_start})
	X.append({"x": 756.0, "type": "say", "who": "STATION AI", "text": "Spin cycle complete. Your heroes are now fluffy and dry."})
	X.append({"x": 772.0, "type": "say", "who": "SLOP BARON", "text": "You'll never close my big eye! I don't even BLINK!"})
	for e in X:
		events.append(e)
	events.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))


func _suck_foes() -> void:
	var r: Rect2 = main.screen_rect().grow_individual(4.0, 4.0, 14.0, 4.0)
	var n_sucked := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		var f := e as Node3D
		if f == null or not is_instance_valid(f) or f.is_in_group("bs_boss"):
			continue
		if f.get("alive") != null and not bool(f.get("alive")):
			continue
		var p := f.global_position
		if not r.has_point(Vector2(p.x, p.y)):
			continue
		n_sucked += 1
		f.process_mode = Node.PROCESS_MODE_DISABLED
		f.remove_from_group("bs_hittable")
		var tw := create_tween()
		tw.set_parallel(true)
		var to := Vector3(p.x + randf_range(3.0, 9.0), p.y + randf_range(3.0, 7.0), -26.0)
		var dur := randf_range(1.2, 1.8)
		tw.tween_property(f, "global_position", to, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(f, "rotation", Vector3(randf_range(-6.0, 6.0), randf_range(-9.0, 9.0), randf_range(-12.0, 12.0)), dur)
		tw.tween_property(f, "scale", Vector3.ONE * 0.15, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(func():
			if is_instance_valid(f):
				f.queue_free())
	if n_sucked > 0:
		main.say("WHOOSH! Bye-bye, goons! Write when you land!", "LAUNCH CONTROL")


func _spin_start() -> void:
	if _spun or _spin_t >= 0.0 or main == null:
		return
	_spin_t = 0.0
	main.say("Spin thrusters misfiring. Please hold on to your snacks.", "STATION AI")
	main.play_sfx("alarm")
	main.shake(0.4)


func _spin_step(delta: float) -> void:
	if _spin_t < 0.0 or _earth == null:
		return
	_spin_t += delta
	# spin up, whirl, spin down: about two laps round the window in 12 s
	var k := clampf(minf(_spin_t / 2.0, (12.0 - _spin_t) / 2.0), 0.0, 1.0)
	_spin_a += delta * k * 1.15
	# Earth loops round the window (it never leaves it) and tumbles: the station is spinning
	_earth.position = Vector3(700.0 + 22.0 * k + sin(_spin_a) * 26.0 * k, 6.0 + (1.0 - cos(_spin_a)) * 9.0 * k, -95.0)
	_earth.rotation.z = _spin_a * 1.4
	if _spin_t > 1.0 and fmod(_spin_t, 3.0) < delta:
		main.shake(0.2)
	if _spin_t >= 12.0:
		_earth.position = Vector3(700.0, 6.0, -95.0)
		_earth.rotation = Vector3.ZERO
		_spin_t = -1.0
		_spun = true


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
	Kit.Art.dress(self, -60.0, 1200.0, "station", 1.0)
