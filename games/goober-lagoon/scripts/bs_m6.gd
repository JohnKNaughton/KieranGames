extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 6: THE SLOP CORE (LEVELS-C), the finale.
## A rift into the Slop's heart that flashes back through EVERY biome in quick,
## remixed bursts (sky, ground, foes and medium all swap at each rift ring), then
## the pulsing goo core itself: the 4-seat Mega Mech marches through it, the Slop
## Baron realises he was never in charge, and the boss "slop_itself" waits at the
## heart (FOES; falls back to a big dummy). The end event clears the run.
##     0-  60  the Rift          (core)
##    60- 150  Slop Beach        (beach)   crabs, gulls, goons
##   150- 240  Sogsworth         (city)    slopheads, deco bots, waiters
##   240- 330  the Trench        (trench)  WATER: anglers, jellies, eels
##   330- 420  the Launchpad     (launch)  up a gantry: jet goons, turret, rollers
##   420- 500  the Station       (station) SPACE (floaty): floaters, laser drones
##   500- 580  the Moon          (moon)    LOWGRAV: hoppers, worms, UFOs
##   580- 944  the Core          (core)    Mega Mech march, two locks, the Baron beat, boss
## Safety: no pits; ledges <= 2 m in air; locks only wait for foes spawned inside
## them; a stuck lock frees off-screen stragglers after 14 s.

const Core = preload("res://scripts/bs_biome_core.gd")
const Moon = preload("res://scripts/bs_biome_moon.gd")
const Play = preload("res://scripts/bs_play.gd")
const Toon = preload("res://scripts/toon.gd")
const LG := 14.0 / 36.0

const END_X := 944.0

## [x0, x1, biome, backdrop kind, flash text, medium]
## QA: the Core was a magenta/lime clash. A calmer plum backdrop and a darker green floor,
## so lime slop, slop shots and pickups pop against it.
const CORE_CALM := {"sky_top": Color("1a0a16"), "sky_bot": Color("4e2440"), "fog": Color("38182e"),
	"sun": Color(1.0, 0.9, 0.94), "top": Color("5ea83c"), "plat_top": Color("74c24a"), "trim": Color("74c24a"),
	"ground": Color("4a2a44"), "bg_near": Color("4a2e48"), "bg_mid": Color("3a2640"), "bg_far": Color("2c1e34")}

const SECTIONS := [
	[-40.0, 60.0, "core", "rocks", "THE RIFT!", "air"],
	[60.0, 150.0, "beach", "hills", "SLOP BEACH?!", "air"],
	[150.0, 240.0, "city", "deco", "SOGSWORTH?!", "air"],
	[240.0, 330.0, "trench", "trench", "THE TRENCH?!", "water"],
	[330.0, 420.0, "launch", "girders", "LAUNCHPAD?!", "air"],
	[420.0, 500.0, "station", "stars", "THE STATION?!", "space"],
	[500.0, 580.0, "moon", "domes", "THE MOON?!", "lowgrav"],
	[580.0, 1010.0, "core", "rocks", "THE SLOP CORE!", "air"],
]

const KNOTS := [
	[-40.0, 0.0], [92.0, 0.0], [96.0, 1.2], [108.0, 1.2], [112.0, 0.0],
	[340.0, 0.0], [350.0, 3.0], [398.0, 3.0], [408.0, 0.0],
	[520.0, 0.0], [523.0, -1.6], [531.0, -1.6], [534.0, 0.0],
	[548.0, 0.0], [551.0, -2.0], [561.0, -2.0], [564.0, 0.0],
	[640.0, 0.0], [648.0, 1.5], [680.0, 1.5], [688.0, 0.0],
	[760.0, 0.0], [768.0, -1.0], [790.0, -1.0], [798.0, 0.0], [1010.0, 0.0],
]

var styles: Array = []
var B: Dictionary
var heart_n: Node3D
var stars_n: Node3D
var station_earth: Node3D
var blinkers: Array = []
var cur_sec := 0


func _init() -> void:
	title = "THE SLOP CORE"
	subtitle = "where the slop begins"
	music = "m6"
	length = END_X
	spawn = Vector3(4, 0.3, 0)
	biome = "core"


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


static func sec_at(x: float) -> int:
	for i in SECTIONS.size():
		if x < float(SECTIONS[i][1]):
			return i
	return SECTIONS.size() - 1


func build_steps() -> Array:
	styles.clear()
	for s in SECTIONS:
		var sty: Dictionary = Kit.style(String(s[2]))
		if String(s[2]) == "core":
			sty.merge(CORE_CALM, true)
		styles.append(sty)
	B = Core.begin()
	var steps: Array = [func(): Kit.env(self, styles[0])]
	for i in SECTIONS.size():
		steps.append(_backdrop.bind(i))
	steps.append_array([
		_terrain,
		_mediums,
		_dec_rift_beach,
		_dec_city_trench,
		_dec_launch_station,
		_dec_moon,
		_dec_core,
		_events_flash,
		_events_core,
		_events_air,
		_set_pieces,
		_toys,
		func(): load("res://scripts/bs_grotto.gd").place_mission(self, 6),
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
		func(): _surge = Moon.chaser(self, "surge"),
		_dec_far,
		func(): Core.commit(self, B, "CoreDecor"),
		_sky,
	])
	return steps


func st_at(x: float) -> Dictionary:
	return styles[sec_at(x)]


# ------------------------------------------------------------------ geometry

func _backdrop(i: int) -> void:
	var s: Array = SECTIONS[i]
	var before := get_child_count()
	# the core's big purple spires would bleed into the moon burst: start its backdrop a bit later
	var bx0: float = float(s[0]) + (70.0 if i == SECTIONS.size() - 1 else 0.0)
	Kit.backdrop(self, styles[i], bx0, float(s[1]), String(s[3]))
	# each call adds its own far floor plane: stagger them so they never z-fight
	for c in range(before, get_child_count()):
		var n := get_child(c)
		if n is MeshInstance3D and (n as MeshInstance3D).mesh is PlaneMesh:
			var pm: PlaneMesh = (n as MeshInstance3D).mesh
			pm.size = Vector2(float(s[1]) - float(s[0]) + 40.0, 220.0)
			(n as Node3D).position.y -= float(i) * 0.15


func _terrain() -> void:
	for i in KNOTS.size() - 1:
		var a: Array = KNOTS[i]
		var b: Array = KNOTS[i + 1]
		var x0: float = a[0]
		var x1: float = b[0]
		if x1 - x0 < 0.01:
			continue
		# split runs at section borders so each biome gets its own ground colours
		var cuts: Array = [x0]
		for s in SECTIONS:
			var sx: float = s[0]
			if sx > x0 + 0.01 and sx < x1 - 0.01:
				cuts.append(sx)
		cuts.append(x1)
		for k in cuts.size() - 1:
			var u0: float = cuts[k]
			var u1: float = cuts[k + 1]
			var stx: Dictionary = st_at((u0 + u1) * 0.5)
			if absf(float(a[1]) - float(b[1])) < 0.01:
				Kit.ground(self, u0, u1, float(a[1]), stx, maxf(10.0, float(a[1]) + 12.0))
			else:
				Kit.slope(self, u0, gy(u0), u1, gy(u1), stx)


func _mediums() -> void:
	for s in SECTIONS:
		var md := String(s[5])
		if md == "air":
			continue
		if md == "water":
			Kit.water(self, float(s[0]), float(s[1]), 13.0, -1.0, styles[SECTIONS.find(s)])
		else:
			Kit.zone(self, md, Rect2(float(s[0]), -40.0, float(s[1]) - float(s[0]), 120.0))


func _dec_rift_beach() -> void:
	var st0: Dictionary = styles[0]
	Kit.label(self, "THE SLOP CORE", 10.0, 9.0, -5.0, Core.GOO)
	Core.rift(B, 6.0, 5.0, -6.0, 6.0)
	Core.tendril(B, 18.0, 0.0, -4.0, 7.0, 0.6)
	Core.tendril(B, 30.0, 0.0, -6.0, 10.0, -0.8)
	Core.eye(B, 40.0, 8.0, -12.0, 2.4)
	Core.vein(B, -30.0, 60.0, 1.0, -3.4, 0.5, 0.3)
	Core.bubbles(B, -20.0, 60.0, 1.0, 14.0, -10.0, -3.0, 30, 11)
	Kit.platform(self, 34.0, 2.4, 5.0, st0)
	Kit.barrel(self, 46.0, 0.0)
	# Beach
	var sb: Dictionary = styles[1]
	for x in [64.0, 78.0, 118.0, 136.0]:
		Kit.prop(self, "palm", x, gy(x), -3.0 - fmod(x, 3.0), 1.0 + fmod(x, 2.0) * 0.2)
	Kit.prop(self, "rock", 86.0, 0.0, -2.6)
	Kit.prop(self, "barrel", 126.0, 0.0, -2.2)
	Kit.platform(self, 100.0, 4.0, 5.0, sb)
	Kit.platform(self, 128.0, 2.6, 6.0, sb)
	Kit.water(self, 60.0, 150.0, -0.2, -2.0, sb)   # a shallow lagoon strip in front (below ground top: decor)
	Moon.neon(self, B, "WELCOME BACK?", 72.0, 3.2, -2.4, Color("ff7a5a"))


func _dec_city_trench() -> void:
	var sc: Dictionary = styles[2]
	for x in [154.0, 170.0, 186.0, 202.0, 218.0, 234.0]:
		Kit.prop(self, "column", x, 0.0, -4.0)
	for x in [162.0, 194.0, 226.0]:
		Kit.prop(self, "lamp", x, 0.0, -2.0)
	Kit.block(self, 176.0, 0.0, 5.0, 1.4, sc)
	Kit.platform(self, 190.0, 3.6, 6.0, sc)
	Kit.block(self, 210.0, 0.0, 3.0, 1.8, sc, sc["wall"])
	Kit.label(self, "SOGSWORTH", 196.0, 9.5, -6.0, Color("f0d58a"))
	# Trench (underwater): coral, bubble jars, a sunken arch
	var stt: Dictionary = styles[3]
	for x in [248.0, 262.0, 284.0, 300.0, 318.0]:
		Kit.prop(self, "coral", x, 0.0, -2.4)
	Kit.prop(self, "bubble_jar", 272.0, 0.0, -3.0)
	Kit.prop(self, "bubble_jar", 308.0, 0.0, -3.0)
	Kit.block(self, 290.0, 0.0, 4.0, 1.0, stt)   # QA (bots b8): 1 m, one swim stroke clears it (2 m needed fast tapping)
	Kit.platform(self, 256.0, 5.0, 6.0, stt)
	Kit.platform(self, 276.0, 7.0, 6.0, stt)
	Core.bubbles(B, 240.0, 330.0, 0.0, 13.0, -8.0, -1.5, 40, 33, Color("8affff"))


func _dec_launch_station() -> void:
	var sl: Dictionary = styles[4]
	for x in [336.0, 364.0, 392.0, 414.0]:
		Kit.prop(self, "girder", x, gy(x), -4.0)
	Kit.prop(self, "tank", 380.0, 3.0, -5.0)
	Moon.rocket_house(B, 372.0, 3.0, -12.0, 2.6, Color("ff7a5a"))
	Kit.platform(self, 358.0, 6.2, 5.0, sl)
	Kit.platform(self, 384.0, 6.2, 5.0, sl)
	Kit.label(self, "T-MINUS ...SOON", 372.0, 11.0, -6.0, Color("ffcf3a"))
	# Station: hull ceiling, windows, floating decks
	var ss: Dictionary = styles[5]
	# QA: the hull ceiling read as a blank pale slab across the screen: dark hull plating with a row
	# of lit portholes and a hazard trim underneath, so it reads as the station's roof
	var hull: StaticBody3D = Kit.block(self, 420.0, 12.0, 80.0, 3.0, ss, Color("343a56"))
	Kit.fade_tag(hull)   # it hid a hero at x 457
	Toon.box(hull, Vector3(80.0, 0.22, 2.7), Color("ffcf3a"), Vector3(460.0, 12.11, 0), Vector3.ZERO, false)
	for k in 20:
		var px := 422.0 + k * 4.0
		Toon.box(hull, Vector3(0.06, 2.4, 0.04), Color("242840"), Vector3(px + 2.0, 13.4, 1.32), Vector3.ZERO, false)
		Toon.box(hull, Vector3(1.1, 0.7, 0.05), Color("9ad8ff"), Vector3(px, 13.5, 1.33), Vector3.ZERO, false)
	# QA3: the hull still covered heroes floating up under it (its front face sat 1.3 m before the
	# play plane). Its LOOK now sits behind the heroes (z -2.9..-0.3); the solid ceiling stays put.
	for ch in hull.get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).position.z -= 1.62
	for x in [428.0, 492.0]:
		Moon.box(B, Vector3(x, 6.0, -3.6), Vector3(6.0, 5.0, 0.3), Color("0a0a20"))
		Moon.box(B, Vector3(x, 8.6, -3.4), Vector3(6.4, 0.25, 0.2), ss["trim"], Vector3.ZERO, true)
		Moon.box(B, Vector3(x, 3.4, -3.4), Vector3(6.4, 0.25, 0.2), ss["trim"], Vector3.ZERO, true)
	# the signature beat: one huge observation window onto Earth (frame + mullions, open middle)
	Moon.box(B, Vector3(460.0, 11.4, -6.0), Vector3(38.0, 1.2, 1.0), Color("aab0c0"))
	Moon.box(B, Vector3(460.0, 1.0, -6.0), Vector3(38.0, 1.4, 1.0), Color("aab0c0"))
	for mx in [441.0, 450.5, 460.0, 469.5, 479.0]:
		Moon.box(B, Vector3(mx, 6.2, -6.0), Vector3(0.6, 9.6, 0.8), Color("8a90a0"))
	Moon.box(B, Vector3(460.0, 10.7, -5.4), Vector3(37.0, 0.15, 0.15), ss["trim"], Vector3.ZERO, true)
	Moon.box(B, Vector3(460.0, 1.8, -5.4), Vector3(37.0, 0.15, 0.15), ss["trim"], Vector3.ZERO, true)
	Moon.box(B, Vector3(460.0, 6.0, -15.0), Vector3(46.0, 26.0, 0.5), Color("05051a"))   # deep space behind the glass
	var rng := RandomNumberGenerator.new()
	rng.seed = 4600
	for i in 40:
		Moon.box(B, Vector3(rng.randf_range(438.0, 482.0), rng.randf_range(-4.0, 18.0), -14.6), Vector3.ONE * rng.randf_range(0.08, 0.2), Color(1, 1, 1), Vector3(0, 0, 45), true)
	Moon.neon(self, B, "OBSERVATION DECK: DO NOT LICK THE GLASS", 466.0, 9.6, -5.6, Moon.NEON_C, 0.0, false)
	# blinking control consoles along the floor (two sets, toggled in _process)
	for k in 2:
		var bn := Node3D.new()
		bn.name = "Blink%d" % k
		add_child(bn)
		blinkers.append(bn)
		var BB := Moon.begin()
		for cx in [432.0, 446.0, 474.0, 488.0]:
			for j in 4:
				var col: Color = [Color("ff4a4a"), Color("5af0ff"), Color("ffd23f"), Color("7dff4f")][(j + k * 2) % 4]
				Moon.box(BB, Vector3(cx - 1.2 + j * 0.8 + k * 0.4, 1.35 + float((j + k) % 2) * 0.35, -2.2), Vector3(0.3, 0.22, 0.1), col, Vector3.ZERO, true)
		Moon.commit(bn, BB, "Lights")
	for cx in [432.0, 446.0, 474.0, 488.0]:
		Moon.box(B, Vector3(cx, 0.6, -2.5), Vector3(3.6, 1.2, 0.8), Color("6a7088"))
		Moon.box(B, Vector3(cx, 1.4, -2.4), Vector3(3.6, 0.9, 0.3), Color("3a3f5a"), Vector3(-25, 0, 0))
	Kit.platform(self, 436.0, 4.0, 5.0, ss)
	Kit.platform(self, 458.0, 6.5, 5.0, ss)
	Kit.platform(self, 450.0, 9.2, 4.0, ss)   # a float-up perch (space: jumps drift ~3 m)
	Kit.platform(self, 478.0, 4.0, 5.0, ss)
	Kit.prop(self, "antenna", 496.0, 0.0, -2.6)


func _dec_moon() -> void:
	var sm: Dictionary = styles[6]
	Moon.dome(B, 512.0, 0.0, -12.0, 6.0)
	Moon.tower(B, 540.0, 0.0, -10.0, 10.0)
	Moon.rocket_house(B, 570.0, 0.0, -7.0, 1.0)
	Moon.statue(B, 528.0, 0.0, -5.0)
	Kit.platform(self, 538.0, 3.4, 6.0, sm)
	Kit.prop(self, "flag", 576.0, 0.0, -1.6)
	Moon.rubble(B, 500.0, 580.0, 0.0, -4.5, -8.0, 77)


func _dec_core() -> void:
	var sc: Dictionary = styles[7]
	Core.rift(B, 584.0, 5.5, -3.2, 6.5)
	Core.vein(B, 580.0, 1000.0, 0.6, -6.0, 0.6, 0.35, Color("2e4030"))   # ART (QA7 V-12): back from hero depth, grey-green; QA: dim (the pulse shader brightens x1.7), so it reads as background
	Core.vein(B, 580.0, 1000.0, 8.0, -16.0, 2.0, 0.4, Core.FLESH.darkened(0.45).lerp(Color("5a4a5e"), 0.5))   # ART (QA7 V-12): calmer
	for x in [604.0, 626.0, 662.0, 700.0, 736.0, 780.0, 820.0, 866.0, 910.0]:
		Core.tendril(B, x, gy(x), -7.0 - fmod(x, 4.0), 6.0 + fmod(x, 5.0), 0.7 if int(x) % 2 == 0 else -0.7, Color("3e5038"))   # ART (QA7 V-12): pushed back, desaturated
	for e in [[620.0, 9.0, -14.0, 2.2], [690.0, 11.0, -18.0, 3.0], [748.0, 7.0, -10.0, 1.6], [812.0, 10.0, -16.0, 2.6], [872.0, 8.0, -12.0, 2.0]]:
		Core.eye(B, e[0], e[1], e[2], e[3])
	Core.bubbles(B, 580.0, 1000.0, 1.0, 16.0, -14.0, -3.0, 70, 66)
	Kit.block(self, 660.0, 1.5, 4.0, 1.5, sc)
	Kit.block(self, 722.0, 0.0, 3.0, 1.6, sc)
	Kit.block(self, 836.0, 0.0, 4.0, 1.8, sc)
	Kit.platform(self, 708.0, 4.2, 6.0, sc)
	Kit.platform(self, 776.0, 3.0, 6.0, sc)
	Kit.platform(self, 850.0, 4.0, 6.0, sc)
	Kit.platform(self, 910.0, 4.0, 5.0, sc)
	Kit.platform(self, 924.0, 4.0, 5.0, sc)
	Kit.barrel(self, 616.0, 0.0)
	Kit.barrel(self, 744.0, 0.0)
	Kit.barrel(self, 880.0, 0.0)
	Kit.label(self, "THE HEART OF THE SLOP", 902.0, 9.8, -8.0, Core.GOO)   # QA: down out of the HUD band, left of the boss


func _dec_far() -> void:
	Core.spires(B, -40.0, 60.0, -16.0, 5)
	Core.spires(B, 618.0, 1000.0, -18.0, 6, Color("6a3a66"))
	Core.spires(B, 640.0, 1000.0, -32.0, 7, Color("5a3a58"))   # desaturated plum, not hot pink
	# a rift ring at every biome border, framing the action
	for i in range(1, SECTIONS.size() - 1):
		Core.rift(B, float(SECTIONS[i][0]), 6.0, -3.0, 7.0, Core.MAGENTA if i % 2 == 0 else Core.GOO)


func _sky() -> void:
	station_earth = Moon.earth(self, 4.2)
	station_earth.position = Vector3(463.0, 5.0, -11.5)
	heart_n = Core.heart(self, Vector3(930.0, 9.0, -48.0), 15.0)
	stars_n = Moon.stars(self, 160, 220.0, 90.0, -150.0, 909)
	stars_n.visible = false


func _process(_dt: float) -> void:
	if main == null or main.cam == null:
		return
	Core.beat(heart_n, t)
	for i in blinkers.size():
		(blinkers[i] as Node3D).visible = (int(t * 2.5) + i) % 2 == 0
	if station_earth != null:
		station_earth.rotation.z = 0.3 + sin(t * 0.2) * 0.03
	if stars_n != null:
		Moon.follow(stars_n, main.cam, 1.0, Vector3(0, 6.0, 0))


# ------------------------------------------------------------------ events

## Swap the whole look to section i (called as the camera crosses a rift ring).
func _enter(i: int) -> void:
	cur_sec = i
	Kit.env(self, styles[i])
	if stars_n != null:
		stars_n.visible = String(SECTIONS[i][2]) in ["station", "moon"]
	if main == null:
		return
	var h = main.get("hud")
	if h != null and h.has_method("flash"):
		h.flash(String(SECTIONS[i][4]), Core.MAGENTA if i % 2 == 0 else Core.GOO)
	main.shake(0.35)
	if main.get("fx") != null:
		var c := Vector3(float(SECTIONS[i][0]), 5.0, 0.0)
		main.fx.confetti(c, 24)
		main.fx.goo(c, 16)


## QA4: THE SLOP ITSELF spits the squad out of the Mega Mech as the boss lock closes (the
## M7 jet-pod eject: eject_all + confetti), then coughs up the Core's crates for the fight.
func _spit_out() -> void:
	if main == null:
		return
	for v in get_tree().get_nodes_in_group("bs_vehicle"):
		if is_instance_valid(v) and str(v.get("kind")) == "mega_mech":
			var riders: Array = []
			for o in v.get("occupants"):
				if o != null and is_instance_valid(o):
					riders.append(o)
			if v.has_method("eject_all"):
				v.eject_all()
			# spat back over the crates, clear of its goo arms
			for i in riders.size():
				var p: Node3D = riders[i]
				if p.has_method("launch"):
					p.launch(Vector3(clampf((905.0 + 2.0 * i - p.global_position.x) / 0.9, -16.0, 0.0), 13.0, 0))
			if main.get("fx") != null:
				main.fx.confetti((v as Node3D).global_position + Vector3(0, 3.5, 0), 20)
			v.queue_free()
	var h = main.get("hud")
	if h != null and h.has_method("flash"):
		h.flash("PTOOEY!", Core.GOO)
	main.shake(0.5)
	main.say("PTOOEY! (no robots in the soup. FEET ONLY.)", "THE SLOP ITSELF")
	for c in [[904.0, "heart"], [909.0, "laser"], [914.0, "spread"]]:
		Kit.crate(self, float(c[0]), ground_y(float(c[0])), String(c[1]))


func _w(x: float, foes: Array) -> Dictionary:
	return {"x": x, "type": "wave", "foes": foes}


func _f(kind: String, x: float, y = null, delay: float = 0.0) -> Dictionary:
	return {"kind": kind, "x": x, "y": gy(x) if y == null else float(y), "delay": delay}


func _events_flash() -> void:
	for i in range(1, SECTIONS.size()):
		events.append({"x": float(SECTIONS[i][0]) + 14.0, "type": "call", "fn": _enter.bind(i)})
	events.append_array([
		{"x": 8.0, "type": "say", "who": "MISSION CONTROL", "text": "This is it, Squad. The rift leads to the heart of the Slop. Expect... everything."},
		{"x": 22.0, "type": "say", "who": "SLOP BARON", "text": "Mwahaha! Welcome to MY Slop Core! Mind the flashbacks, they get everywhere."},
		_w(30.0, [_f("slop_blob", 40.0), _f("slop_blob", 44.0, null, 0.4), _f("goo_eye", 48.0, 7.0, 0.8)]),
		{"x": 36.5, "type": "crate", "item": "goo", "y": 2.4},
		# --- beach
		{"x": 66.0, "type": "checkpoint"},
		{"x": 76.0, "type": "say", "who": "MISSION CONTROL", "text": "Wait, is that the BEACH? The Slop is replaying your greatest hits!"},
		{"x": 80.0, "type": "crate", "item": "heavy", "y": 0.0},
		_w(82.0, [_f("slop_crab", 92.0), _f("slop_crab", 96.0, null, 0.3), _f("slop_gull", 100.0, 9.0, 0.6), _f("goon_grunt", 106.0, null, 1.0)]),
		_w(112.0, [_f("slop_gull", 124.0, 10.0), _f("slop_gull", 128.0, 8.0, 0.5), _f("goon_bazooka", 134.0, null, 0.8), _f("slop_crab", 130.0, null, 1.2)]),
		{"x": 140.0, "type": "crate", "item": "heart", "y": 0.0},
		# --- city
		{"x": 154.0, "type": "checkpoint"},
		{"x": 164.0, "type": "say", "who": "SOGSWORTH P.A.", "text": "Sogsworth welcomes you back! Please mind the leaks. And the giant rift."},
		_w(168.0, [_f("slophead", 178.0), _f("slophead", 184.0, null, 0.5), _f("deco_bot", 190.0, null, 0.9)]),
		{"x": 196.0, "type": "captive", "item": "flame", "y": 0.0},
		_w(200.0, [_f("waiter_bot", 214.0, 1.8), _f("deco_bot", 222.0, null, 0.6), _f("slophead", 228.0, null, 1.0), _f("slophead", 232.0, null, 1.6)]),
		{"x": 240.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(240.0, [_f("deco_bot", 236.0), _f("slophead", 222.0, null, 0.6), _f("waiter_bot", 230.0, null, 1.2),
			_f("slophead", 214.0, null, 2.0), _f("deco_bot", 208.0, 1.8, 3.0), _f("slophead", 238.0, null, 3.8)]),
		# --- trench
		{"x": 246.0, "type": "checkpoint"},
		{"x": 256.0, "type": "say", "who": "MISSION CONTROL", "text": "Water! Hold X to swim up. And please don't hug the jellyfish."},
		{"x": 262.0, "type": "crate", "item": "laser", "y": 0.0},
		_w(262.0, [_f("jelly_mine", 270.0, 6.0), _f("angler_slop", 276.0, 9.0, 0.4), _f("jelly_mine", 282.0, 3.0, 0.8)]),
		_w(290.0, [_f("torpedo_eel", 304.0, 5.0), _f("sub_goon", 310.0, 8.0, 0.6), _f("torpedo_eel", 316.0, 2.5, 1.4), _f("angler_slop", 320.0, 10.0, 2.0)]),
		_w(318.0, [_f("jelly_mine", 330.0, 6.0), _f("angler_slop", 336.0, 9.0, 0.5), _f("jelly_mine", 340.0, 3.0, 1.0)]),   # QA4: the trench went quiet x290-352
		# --- launch
		{"x": 338.0, "type": "checkpoint"},
		{"x": 346.0, "type": "say", "who": "COUNTDOWN VOICE", "text": "T-minus... um... soon! Very soon! Probably!"},
		{"x": 356.0, "type": "crate", "item": "rocket", "y": 3.0},
		_w(352.0, [_f("barrel_roller", 366.0), _f("jet_goon", 368.0, 9.0, 0.4), _f("turret_nest", 378.0, null, 0.2), _f("fuel_blob", 372.0, null, 1.0)]),
		_w(386.0, [_f("jet_goon", 398.0, 10.0), _f("barrel_roller", 404.0, null, 0.5), _f("jet_goon", 410.0, 8.0, 1.2), _f("fuel_blob", 414.0, null, 1.6)]),
		{"x": 420.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(420.0, [_f("turret_nest", 400.0, 3.0), _f("jet_goon", 408.0, 10.0, 0.5), _f("barrel_roller", 418.0, null, 1.2),
			_f("jet_goon", 392.0, 9.0, 2.0), _f("fuel_blob", 414.0, null, 2.8), _f("goon_bazooka", 416.0, null, 3.6),
			# QA4: a late tranche for 3-4 heroes (the lock ended in 3.6 s)
			_p(_f("jet_goon", 404.0, 11.0, 6.0), 3), _p(_f("barrel_roller", 418.0, null, 6.5), 3), _p(_f("turret_nest", 396.0, 3.0, 7.5), 3), _p(_f("jet_goon", 412.0, 9.0, 8.5), 4)]),
		{"x": 360.0, "type": "say", "who": "SLOP BARON", "text": "Every place you've been, rebuilt out of SLOP! Impressive, right? I had... help."},
		# --- station
		{"x": 426.0, "type": "checkpoint"},
		{"x": 434.0, "type": "say", "who": "STATION A.I.", "text": "Gravity is now optional. Please float responsibly. And enjoy the view!"},
		{"x": 452.0, "type": "crate", "item": "heart", "y": 9.2},
		_w(436.0, [_f("zerog_floater", 448.0, 6.0), _f("laser_drone", 454.0, 9.0, 0.5), _f("zerog_floater", 458.0, 3.0, 1.0)]),
		{"x": 466.0, "type": "captive", "item": "spread", "y": 0.0},
		_w(470.0, [_f("laser_drone", 482.0, 8.0), _f("zerog_floater", 488.0, 5.0, 0.6), _f("airlock_blob", 494.0, null, 1.0)]),
		# --- moon
		{"x": 506.0, "type": "checkpoint"},
		{"x": 514.0, "type": "say", "who": "MOON MAYOR", "text": "Lunaville says hi! Sorry about the worms. They're having a week."},
		_w(516.0, [_f("moon_hopper", 526.0), _f("crater_worm", 527.0, null, 0.4), _f("mini_ufo", 534.0, 9.0, 0.8)]),
		{"x": 540.5, "type": "crate", "item": "goo", "y": 3.4},
		_w(546.0, [_f("crater_worm", 556.0), _f("mini_ufo", 562.0, 10.0, 0.5), _f("moon_hopper", 568.0, null, 0.9), _f("moon_hopper", 574.0, null, 1.3)]),
		{"x": 578.0, "type": "lock", "w": 34.0, "until": "clear"},
		_w(578.0, [_f("crater_worm", 556.0), _f("mini_ufo", 566.0, 10.0, 0.6), _f("moon_hopper", 574.0, null, 1.2),
			_f("crater_worm", 570.0, null, 2.0), _f("mini_ufo", 550.0, 9.0, 2.8), _f("moon_hopper", 560.0, null, 3.6)]),
	])


func _events_core() -> void:
	events.append_array([
		{"x": 590.0, "type": "checkpoint"},
		{"x": 598.0, "type": "vehicle", "kind": "mega_mech", "y": 0.0},
		{"x": 600.0, "type": "say", "who": "MISSION CONTROL", "text": "The real Slop Core! And a MEGA MECH! Four seats, one giant robot. Everybody IN!"},
		_w(612.0, [_f("slop_blob", 622.0), _f("slop_blob", 625.0, null, 0.3), _f("slop_blob", 628.0, null, 0.6), _f("goo_eye", 630.0, 8.0, 0.9)]),
		_w(640.0, [_f("mega_blob", 654.0, 1.5), _f("goo_eye", 660.0, 9.0, 0.6), _f("goon_bazooka", 666.0, 1.5, 1.0)]),
		# QA4: no Core crates on the march (riders can't pick them up): they drop after the spit-out
		_w(672.0, [_f("deco_bot", 684.0), _f("jet_goon", 688.0, 9.0, 0.5), _f("goo_eye", 700.0, 8.0, 0.8), _f("laser_drone", 704.0, 10.0, 1.1)]),
		{"x": 720.0, "type": "lock", "w": 36.0, "until": "clear"},
		# QA4: flyers and high foes the chest cannon and turrets hit (blobs at its shins stalled this 16-30 s)
		_w(720.0, [_f("jet_goon", 714.0, 9.0), _f("goo_eye", 700.0, 9.0, 0.6), _f("goo_eye", 712.0, 11.0, 1.2), _f("goo_eye", 700.0, 8.0, 2.0),
			_f("laser_drone", 716.0, 7.0, 2.6), _f("prop_goon", 708.0, 10.0, 3.2), _f("laser_drone", 706.0, 10.0, 4.0), _f("jet_goon", 712.0, 11.0, 5.0)]),
		{"x": 722.0, "type": "checkpoint"},
		# --- the Baron beat
		{"x": 744.0, "type": "say", "who": "SLOP BARON", "text": "Behold my glorious, obedient Slop Core! It does whatever I... wait. Why is it humming?"},
		{"x": 760.0, "type": "say", "who": "THE SLOP ITSELF", "text": "blorp."},
		_w(752.0, [_f("slop_blob", 764.0), _f("goo_eye", 770.0, 8.0, 0.4), _f("slop_blob", 774.0, null, 0.8), _f("sub_goon", 780.0, 9.0, 1.2)]),
		{"x": 778.0, "type": "say", "who": "SLOP BARON", "text": "It says it was in charge the WHOLE time?! So I'm just... the hat guy?!"},
		_w(790.0, [_f("mega_blob", 804.0), _f("goo_eye", 808.0, 10.0, 0.5), _f("turret_nest", 812.0, null, 0.9), _f("slop_blob", 798.0, null, 1.4)]),
		{"x": 800.0, "type": "say", "who": "SLOP BARON", "text": "...Heroes? Could you maybe, um, pop it? I'll hold your coats."},
		{"x": 812.0, "type": "checkpoint"},
		_w(824.0, [_f("goo_eye", 836.0, 9.0), _f("laser_drone", 842.0, 7.0, 0.3), _f("jet_goon", 846.0, 10.0, 0.7)]),
		{"x": 870.0, "type": "lock", "w": 36.0, "until": "clear"},
		_w(870.0, [_f("jet_goon", 866.0, 9.0), _f("prop_goon", 852.0, 10.0, 1.5), _f("goo_eye", 846.0, 10.0, 0.5), _f("goo_eye", 860.0, 12.0, 2.5),
			_f("laser_drone", 864.0, 7.0, 3.5), _f("goo_eye", 840.0, 8.0, 4.5), _f("balloon_goon", 868.0, 10.0, 5.0)]),
		{"x": 874.0, "type": "checkpoint"},
		_w(884.0, [_f("goo_eye", 896.0, 9.0), _f("jet_goon", 900.0, 10.0, 0.5), _f("laser_drone", 892.0, 7.0, 1.0)]),   # QA4: an honour guard on the last walk
		{"x": 935.9, "type": "call", "fn": _spit_out},   # QA4: the finale is fought on foot
		{"x": 888.0, "type": "say", "who": "MISSION CONTROL", "text": "That's the heart of the Slop. Big, wobbly, and very, very rude. Light it up, Squad!"},
		{"x": 936.0, "type": "boss", "id": "slop_itself", "arena": Rect2(900.0, 0.0, 36.0, 18.0)},
		{"x": 940.0, "type": "say", "who": "SLOP BARON", "text": "You did it! The Slop is... confetti?! I'm going to need a new hobby."},
		{"x": END_X, "type": "end"},
	])


# ------------------------------------------------------------------ aerial foes + toys

func _sq(kind: String, squad: String, n: int, y: float, delay: float = 0.0) -> Dictionary:
	return {"kind": kind, "squad": squad, "n": n, "y": y, "delay": delay}


## QA4: a foe that only comes when at least n heroes are in the game (a lock's late tranche).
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


func _events_air() -> void:
	events.append_array([
		_w(70.0, [_sq("gull_rider", "sine", 4, 8.0)]),
		_w(186.0, [_sq("chandelier_bat", "loop", 4, 9.0), _f("umbrella_goon", 196.0, 9.0, 1.0)]),
		_w(372.0, [_sq("swoop_jet", "v", 5, 10.0)]),
		_w(456.0, [_sq("drone_swarmer", "circle", 5, 7.0)]),
		_w(532.0, [_sq("saucer_swooper", "dive", 4, 9.0)]),
		# the core's airship: a goon carrier crawls over the Baron beat
		_w(742.0, [{"kind": "goon_carrier", "x": 760.0, "y": 8.5}, _f("prop_goon", 758.0, 8.0, 1.5), _f("balloon_goon", 766.0, 9.0, 2.5)]),
		{"x": 748.0, "type": "say", "who": "MISSION CONTROL", "text": "GOON CARRIER overhead! Pop its pods before it drops a goon party on your heads!"},
		_w(834.0, [_sq("swoop_jet", "loop", 4, 11.0), _f("para_trooper", 852.0, 12.0, 1.0)]),
	])


func _toys() -> void:
	var s0: Dictionary = styles[0]
	var sb: Dictionary = styles[1]
	var sc: Dictionary = styles[2]
	var sl: Dictionary = styles[4]
	var sm: Dictionary = styles[6]
	var sk: Dictionary = styles[7]
	# rift: a wobbly goo bounce membrane to say hello, then two pulsing tipper blobs
	# (rides collide with jump-throughs from the side, so toys stay out of the Mega Mech's 3.2 m band)
	Play.bounce_goo(self, 12.0, 16.0, 0.0, s0, 3.5)
	Kit.fade_tag(Play.tipper(self, 22.0, 2.2, 3.5, s0))
	Kit.fade_tag(Play.tipper(self, 29.0, 3.4, 3.5, s0))
	# beach: a spring on the dune, SUPER-bounce (X) up to a hidden gem (tough secret 1)
	Play.spring(self, 102.0, 1.2, 7.0, sb)
	Play.secret(self, 102.0, 11.6, sb, "gem")
	# city: rooftop split route over the street brawl
	for n in Play.split_route(self, 166.0, 196.0, 0.0, 6.0, sc, "plats"):
		Kit.fade_tag(n)   # foreground occluder scan (CORE)
	# launch: gantry spring to a high gem (tough secret 2)
	Kit.fade_tag(Play.spring(self, 394.0, 3.0, 8.5, sl))
	Play.secret(self, 397.0, 13.0, sl, "gem")
	# moon flashback: a crater mushroom
	Kit.fade_tag(Play.mushroom(self, 527.0, -1.6, sm, 5.0 * LG))
	Play.secret(self, 531.0, 7.4, sm, "life")   # tough secret 3: SUPER bounce (X) off the mushroom
	# core: tendril swing-bar high route (all above the mech), then a vein zip line back down
	Play.spring(self, 606.0, 0.0, 8.5, sk)
	for k in 3:
		Kit.platform(self, 607.2 + k * 11.0, 7.0, 2.5, sk)
		Play.swing_bar(self, 613.2 + k * 11.0, 12.0, 3.2, sk)
	Kit.platform(self, 640.2, 7.0, 3.0, sk)
	Play.zipline(self, Vector2(642.0, 8.8), Vector2(676.0, 3.3), sk)


# ------------------------------------------------------------------ set pieces

## THE SLOP SURGE (x 752..808): right as the Baron finds out who's really in charge, the Slop
## stands up as a wall of eyes and chases everyone through the core. Auto-scroll 4.6 m/s; it
## sits on the left edge and never hurts. Foes in it stay plain under SLOP+.
## FLASHBACK GLITCH (the Sogsworth lock at 240): the memory skips mid-fight, flipping the whole
## look between old missions every 3 s (visual only; floors and gravity stay put).
func _set_pieces() -> void:
	events.append_array([
		{"x": 752.0, "type": "cam", "mode": "auto_x", "speed": 4.6},
		{"x": 752.0, "type": "call", "fn": func(): _set_surge(true)},
		{"x": 753.0, "type": "say", "who": "MISSION CONTROL", "text": "The Slop just STOOD UP. It has... so many eyes. RUN, Squad!"},
		{"x": 808.0, "type": "cam", "mode": "x"},
		{"x": 808.0, "type": "call", "fn": func(): _set_surge(false)},
		{"x": 240.5, "type": "say", "who": "MISSION CONTROL", "text": "The flashback's glitching! Ignore the scenery, keep shooting!"},
		# pacing barks
		{"x": 48.0, "type": "say", "who": "THE SLOP ITSELF", "text": "blorp? (oh. you again.)"},
		{"x": 120.0, "type": "say", "who": "SLOP BARON", "text": "Remember my beach? I put a gift shop in it. Everything is slop-flavoured."},
		{"x": 300.0, "type": "say", "who": "MISSION CONTROL", "text": "A curtain of bubbles down here... somebody might live behind it."},
		{"x": 470.0, "type": "say", "who": "SLOP BARON", "text": "I named that space station after myself. It's called... the Station."},
		{"x": 540.0, "type": "say", "who": "THE SLOP ITSELF", "text": "blorp blorp. (the moon tastes like cheese. trust me.)"},
		{"x": 850.0, "type": "say", "who": "SLOP BARON", "text": "Heroes! I have a plan! It's 'you do everything'. Good plan, yes?"},
	])
	for e in events:
		if str(e.get("type", "")) == "wave" and float(e["x"]) >= 752.0 and float(e["x"]) < 808.0:
			for fd in e.get("foes", []):
				if not (fd as Dictionary).has("opts"):
					fd["opts"] = {"elite": false}


func _set_surge(on: bool) -> void:
	if _surge != null:
		if on:
			_surge.start()
		else:
			_surge.stop()
	if main != null:
		var h = main.get("hud")
		if h != null and h.has_method("flash") and on:
			h.flash("SLOP SURGE!", Core.GOO)
		main.shake(0.5 if on else 0.2)


func _glitch_tick() -> void:
	var active := not _lock.is_empty() and absf(float(_lock.get("x", 0.0)) - 240.0) < 0.1
	var ph := int((t - _lock_t) / 3.0) if active else -1
	if ph == _glitch:
		return
	_glitch = ph
	if not active:
		Kit.env(self, styles[cur_sec])
		return
	var pick: Array = [1, 3, 5, 6, 0]
	var k: int = pick[ph % pick.size()]
	Kit.env(self, styles[k])
	if main != null:
		var h = main.get("hud")
		if h != null and h.has_method("flash"):
			h.flash("BZZT! " + String(SECTIONS[k][4]), Core.MAGENTA)
		main.shake(0.2)


# ------------------------------------------------------------------ safety

var _lock_cap := -1.0e9
var _surge: Node3D
var _glitch := -1   # flashback-glitch phase during the Sogsworth lock (-1 = off)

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
	_glitch_tick()
	_hatch_pocket(delta)
	if _lock.is_empty():
		return
	var until = _lock.get("until", "clear")
	if until is String and until == "clear" and t - _lock_t > 8.0:
		# stragglers off-screen (or wedged under a ride) never hold an arena for long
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
	for s in SECTIONS:
		Kit.Art.dress(self, float(s[0]), float(s[1]), String(s[2]), 1.0)


# ------------------------------------------------------------------ drizzle grotto hatch pocket
## Build 13 bots + plain inputs (mash ✕ while holding →): a swimmer who drops out of Mrs. Drizzle's
## floor hatch floats back up into the hole as the lid shuts and gets pinned between the lid and
## the room's right wall (x 307). A ramp or lip can't go under the hatch (it's the room's only
## exit), so anyone lingering in that pocket gets a gentle current down and to the right.
var _pocket_t := {}     # player instance id -> seconds spent in the pocket
var _pocket_push := {}  # player instance id -> seconds of push left
var _pocket_rect := Rect2()
var _pocket_look := 0.0

func _hatch_pocket(delta: float) -> void:
	if _pocket_rect.size.x <= 0.0:
		_pocket_look -= delta
		if _pocket_look > 0.0:
			return
		_pocket_look = 1.0    # the grotto may be placed a little after begin: look once a second
		for gn in get_tree().get_nodes_in_group("bs_grotto"):
			var hr = gn.get("hatch_rect")
			if hr is Rect2 and (hr as Rect2).size.x > 0.0 and absf((hr as Rect2).position.x - 305.4) < 6.0:
				var h: Rect2 = hr
				# feet from 2.2 m under the lid up to just under it (never the room floor above the
				# lid, where visitors stand), a little past both ends
				_pocket_rect = Rect2(h.position.x - 0.3, h.position.y - 2.2, h.size.x + 0.7, 2.3)
		if _pocket_rect.size.x <= 0.0:
			return
	if not main.has_method("living_players"):
		return
	for p in main.living_players():
		if not (p is CharacterBody3D) or p.get("in_vehicle") != null:
			continue
		var id: int = (p as Object).get_instance_id()
		var pos: Vector3 = (p as Node3D).global_position
		if float(_pocket_push.get(id, 0.0)) > 0.0:
			_pocket_push[id] = float(_pocket_push[id]) - delta
			(p as CharacterBody3D).velocity = Vector3(4.5, -6.0, 0.0)
			continue
		if _pocket_rect.has_point(Vector2(pos.x, pos.y)):
			_pocket_t[id] = float(_pocket_t.get(id, 0.0)) + delta
			if float(_pocket_t[id]) > 0.6:
				_pocket_t[id] = 0.0
				_pocket_push[id] = 0.5
		else:
			_pocket_t.erase(id)
