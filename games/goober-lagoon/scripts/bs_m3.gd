extends "res://scripts/bs_mission.gd"
## BIOSLOP Mission 3: LAUNCHPAD PANIC (LEVELS-B).
## A seaside rocket base gone slop: the beach approach, Hangar 7 with its conveyor
## belts, the exploding fuel farm, the Hop Mech tarmac, a vertical climb up the launch
## gantry (cam y_up, y-triggered events) while launch control counts down, the gantry
## crane boss on the top deck, then the heroes ride the rocket into space (a set-piece:
## the world falls away under a locked camera, then mission clear).
## `route` lists the intended footholds in order (tests check jumps/climbs with it):
##   [Vector2 feet, flag]  flag "" = walk/jump, "lift" = an elevator carries you.
## Optional fun (PLAYGROUND toys) sits on top of that forgiving main path: `optional`
## lists each side route (its toy, where it leaves and rejoins the main path) and
## `secrets` the tough challenge ledges; grottos come from GROTTO (Grotto.place).

const BL = preload("res://scripts/bs_biome_launch.gd")
const Play = preload("res://scripts/bs_play.gd")

const TOP := 42.5            # gantry top deck height
const G0 := 528.0            # gantry tower left
const G1 := 548.0            # gantry tower right (wall)
const ROCKET_X := 617.0
const DECK_X0 := 606.0
const DECK_X1 := 632.0
const ARENA := Rect2(572.0, 42.5, 33.0, 17.0)

var st: Dictionary
var route: Array = []
var optional: Array = []     # [{name, kind, toy, from: Vector2, to: Vector2, goal: float}]
var secrets: Array = []      # [{name, pos: Vector2}] ledge tops of the tough optional jumps
var grottos: Array = []
var yevents: Array = []      # [{y, ev}] fired when the camera's top edge passes y (climb)
var _yi := 0
var climbing := false
const CLIMB_ZOOM_CAP := 1.3
var board: Label3D
var pad_root: Node3D         # everything that falls away when the rocket lifts off
var sky_root: Node3D         # clouds + stars that stream past during the ride
var boss_started := false
var ride := false
var ride_t := 0.0
var _ride_beats: Array = []
const LIFTOFF_T := 6.6        # rocket ride: liftoff after a 5-second countdown
var _beat_i := 0
var _env_t := 0.0
var _big_count: Label3D
var _fall_v := 0.0


func _init() -> void:
	title = "LAUNCHPAD PANIC"
	subtitle = "Mission 3: the rocket base is sloppy and the countdown is on"
	music = "m3"
	length = DECK_X1
	spawn = Vector3(4, 0.2, 0)
	biome = "launch"
	cam_ceil = TOP + 7.0   # the climb never scrolls into empty sky (boss + ride framing sit at TOP + 6)


func build_steps() -> Array:
	st = Kit.style(biome)
	# calmer than the stock launch look: pale concrete tops, cooler skyline
	st["top"] = Color("c9c2ae")
	st["ground"] = Color("8a9099")
	st["bg_near"] = Color("7f8b9c")
	st["bg_mid"] = Color("9aa5b8")
	st["bg_far"] = Color("b4bfd0")
	return [
		func(): Kit.env(self, st),
		_part_sky,
		_build_pad_root,
		_part_beach,
		_part_hangar,
		_part_fuel,
		_part_tarmac,
		_part_gantry,
		_part_top,
		_part_play,
		_part_grottos,
		_part_events,
		_part_climb_events,
		_part_set_pieces,
		_art_dress,   # ART: Metal Slug set dressing behind the play plane (visual only)
		func(): Kit.finish(self),
		func(): GM_bake(pad_root),
	]


func GM_bake(n: Node3D) -> void:
	var GM = load("res://scripts/gfx_mesh.gd")
	GM.bake(n)


# ------------------------------------------------------------------ helpers

func _run(x0: float, x1: float, y: float, depth: float = 0.0, parent: Node3D = null) -> void:
	Kit.ground(parent if parent != null else self, x0, x1, y, st, depth)
	route.append([Vector2(x0 + 0.4, y), ""])
	route.append([Vector2(x1 - 0.4, y), ""])


func _step(x0: float, x1: float, y: float, flag: String = "") -> void:
	route.append([Vector2(x0, y), flag])
	if absf(x1 - x0) > 0.01:
		route.append([Vector2(x1, y), ""])


func _crowd(kind: String, xs: Array, y: float, d0: float = 0.0, dd: float = 0.6, opts: Dictionary = {}) -> Array:
	var out: Array = []
	var d := d0
	for x in xs:
		out.append({"kind": kind, "x": float(x), "y": y, "delay": d, "opts": opts})
		d += dd
	return out


# ------------------------------------------------------------------ build parts

var _static_bg: Array = []


func _part_sky() -> void:
	var before := get_child_count()
	Kit.backdrop(self, st, -40.0, 470.0, "city")
	var kids := get_children()
	for i in range(before, kids.size()):
		_static_bg.append(kids[i])
	BL.skyline(self, -20.0, 128.0, -1.0, 3)
	BL.skyline(self, 262.0, 520.0, -1.0, 11)

func _build_pad_root() -> void:
	pad_root = BL.mover(self)
	pad_root.name = "PadRoot"
	sky_root = BL.mover(self)
	sky_root.name = "SkyRoot"
	sky_root.visible = false
	Kit.backdrop(pad_root, st, 470.0, 720.0)


func _part_beach() -> void:
	BL.sea(self, -40.0, 400.0)   # spans -80..440; the pad_root sea takes over from 440
	_run(-20.0, 48.0, 0.0)
	Kit.pit(self, 48.0, 51.0, st)
	_run(51.0, 86.0, 0.0)
	Kit.slope(self, 86.0, 0.0, 92.0, 1.5, st)
	route.append([Vector2(91.6, 1.5), "slope"])
	_run(92.0, 130.0, 1.5)
	# decor: welcome sign, palms, cones, distant rockets and cranes
	var l := Kit.label(self, "SUNNY SPOON ROCKET BASE", 12.0, 7.2, -3.5, Color("ffcf3a"))
	l.font_size = 96
	Kit.label(self, "now 80% slop!", 12.0, 5.6, -3.5, Color("7dff4f"))
	Kit.prop(self, "palm", 2.0, 0.0, -3.0)
	Kit.prop(self, "palm", 22.0, 0.0, -3.2, 1.2)
	Kit.prop(self, "sign_post", 7.5, 0.0, -1.6)
	for x in [16.0, 17.2, 36.0, 58.0, 59.0, 104.0]:
		Kit.prop(self, "cone", x, 0.0 if x < 90.0 else 1.5, 1.0)
	Kit.prop(self, "antenna", 44.0, 0.0, -3.0)
	BL.fence(self, 51.0, 86.0, 0.0)
	BL.fence(self, 92.0, 128.0, 1.5)
	BL.stripes(self, 92.0, 130.0, 1.5)
	BL.rocket(self, 70.0, -2.0, 34.0, Color("4a8ac8"), -40.0)
	BL.rocket(self, 150.0, -2.0, 48.0, Color("ff8a2a"), -70.0)
	BL.rocket(self, 260.0, -2.0, 40.0, Color("7dff4f"), -55.0)
	BL.crane(self, 30.0, -1.0, 16.0, -16.0)
	BL.crane(self, 110.0, -1.0, 20.0, -22.0)
	BL.blinker(self, Vector3(44.0, 5.4, -3.0))
	Kit.crate(self, 12.0, 0.0, "heavy")
	Kit.crate(self, 64.0, 0.0)
	Kit.crate(self, 64.0, 1.3, "gem")
	BL.fuel_tank(self, 30.0, 0.0)
	BL.fuel_tank(self, 75.0, 0.0)
	Kit.barrel(self, 40.0, 0.0)
	Kit.barrel(self, 104.0, 1.5)
	Kit.platform(self, 98.0, 4.6, 5.0, st)


func _part_hangar() -> void:
	Kit.ground(self, 130.0, 260.0, 1.5, st)
	route.append([Vector2(139.6, 1.5), ""])
	BL.hangar(self, 130.0, 260.0, 1.5, 15.0, st, "")
	BL.hangar_dressing(self, 130.0, 260.0, 1.5, 15.0, 7)
	# conveyors are raised 1 m: an easy hop up, they carry you along
	BL.conveyor(self, 140.0, 2.5, 12.0, 2.6, st)
	_step(140.4, 151.6, 2.5)
	route.append([Vector2(152.6, 1.5), ""])
	route.append([Vector2(165.6, 1.5), ""])
	BL.conveyor(self, 166.0, 2.5, 10.0, -1.4, st)
	_step(166.4, 175.6, 2.5)
	route.append([Vector2(176.6, 1.5), ""])
	route.append([Vector2(187.6, 1.5), ""])
	BL.conveyor(self, 188.0, 2.5, 14.0, 3.0, st)
	_step(188.4, 201.6, 2.5)
	route.append([Vector2(202.6, 1.5), ""])
	route.append([Vector2(259.6, 1.5), ""])
	# catwalks for the turret nests and a goodie
	Kit.platform(self, 156.0, 5.6, 7.0, st)
	Kit.platform(self, 207.0, 5.4, 6.0, st)
	Kit.platform(self, 230.0, 5.4, 6.0, st)
	Kit.platform(self, 241.0, 8.6, 6.0, st)
	Kit.crate(self, 159.0, 5.6, "spread")
	Kit.crate(self, 220.0, 1.5, "goo")
	Kit.crate(self, 244.0, 8.6, "heart")
	for x in [146.0, 147.3, 196.0]:
		Kit.prop(self, "barrel", x, 2.5, -1.6)
	BL.fuel_tank(self, 214.0, 1.5)
	# (two lines, beside the HANGAR 7 sign and under the hero panels)
	Kit.label(self, "PLEASE DO NOT\nRIDE THE BELTS", 155.0, 8.6, -4.4, Color("ff8a2a")).font_size = 56
	Kit.label(self, "CARGO: SLOP (VERY)", 226.0, 8.0, -4.4, Color("eef0f4"))


func _part_fuel() -> void:
	_run(260.0, 290.0, 1.5)
	Kit.pit(self, 290.0, 293.5, st)
	_run(293.5, 318.0, 1.5)
	Kit.pit(self, 318.0, 326.0, st)
	Kit.platform(self, 320.5, 2.6, 3.0, st)
	_step(320.9, 323.1, 2.6)
	_run(326.0, 360.0, 0.5)
	# pipelines + a whole tank farm behind
	Toon_box(Vector3(100.0, 0.5, 0.5), Color("c9cdd4"), Vector3(310.0, 4.2, -3.6))
	Toon_box(Vector3(100.0, 0.4, 0.4), Color("ff8a2a"), Vector3(310.0, 3.4, -3.8))
	for i in 7:
		_tanks.append(Kit.prop(self, "tank", 266.0 + i * 14.0, 0.5 if i >= 5 else 1.5, -7.0 - float(i % 2) * 3.0, 1.6))
	BL.fuel_tank(self, 276.0, 1.5)
	BL.fuel_tank(self, 298.0, 1.5)
	BL.fuel_tank(self, 302.0, 1.5)
	BL.fuel_tank(self, 351.0, 0.5)
	Kit.barrel(self, 304.0, 1.5)
	Kit.barrel(self, 356.0, 0.5)
	Kit.platform(self, 281.0, 5.0, 5.0, st)
	Kit.crate(self, 283.0, 5.0, "flame")
	# (QA3: on a dark board in the play band, right of the Wobbles shed; it used to sit under the
	# hero panels, and lower down the shed hid it)
	var ff := Kit.label(self, "FUEL FARM\nno slop-smoking", 291.0, 7.8, -3.0, Color("ffe04a"))
	ff.font_size = 52
	BL.Toon.box(self, Vector3(5.6, 1.9, 0.2), BL.INKY, Vector3(291.0, 7.8, -3.25), Vector3.ZERO, false)
	BL.stripes(self, 326.0, 360.0, 0.5)
	BL.yard(self, 296.0, 360.0, 0.5, 9)


func _part_tarmac() -> void:
	Kit.ground(self, 360.0, 548.0, 0.5, st)
	route.append([Vector2(360.4, 0.5), ""])
	# cargo containers: one-hop steps (<= 2.0 m), good mech jumping
	var boxes := [[388.0, 4.0, 1.8, Color("4a8ac8")], [418.0, 5.0, 2.0, Color("c94a3a")], [423.0, 3.0, 3.8, Color("ffcf3a")],
		[452.0, 4.0, 1.6, Color("5ed46a")], [488.0, 6.0, 2.0, Color("ff8a2a")]]
	for b in boxes:
		Kit.block(self, b[0], 0.5, b[1], b[2], st, b[3])
		BL.container_ribs(self, b[0], 0.5, b[1], b[2], b[3])
	BL.yard(self, 362.0, 520.0, 0.5, 5)
	for rp in [[387.6, 0.5], [388.4, 2.3], [391.6, 2.3], [392.4, 0.5], [417.6, 0.5], [418.4, 2.5], [422.6, 2.5], [423.4, 4.3],
			[425.6, 4.3], [426.4, 0.5], [451.6, 0.5], [452.4, 2.1], [455.6, 2.1], [456.4, 0.5], [487.6, 0.5], [488.4, 2.5],
			[493.6, 2.5], [494.4, 0.5]]:
		route.append([Vector2(rp[0], rp[1]), ""])
	Kit.platform(self, 400.0, 4.8, 6.0, st)
	Kit.platform(self, 466.0, 4.6, 6.0, st)
	Kit.platform(self, 500.0, 5.0, 5.0, st)
	Kit.crate(self, 403.0, 4.8, "laser")
	Kit.crate(self, 470.0, 0.5, "goo")
	Kit.crate(self, 502.0, 5.0, "rocket")
	BL.fuel_tank(self, 440.0, 0.5)
	BL.fuel_tank(self, 480.0, 0.5)
	# (QA4: by the rides' new parking spot, left of them so it never sits under the HOP IN prompt)
	Kit.label(self, "MECH BAY ->", 252.0, 6.3, -4.0, Color("ffcf3a"))
	BL.Toon.box(self, Vector3(4.8, 1.2, 0.2), BL.INKY, Vector3(252.0, 6.3, -4.25), Vector3.ZERO, false)
	Kit.label(self, "STOMP\nRESPONSIBLY", 374.0, 4.8, -3.0, Color("eef0f4"))
	for x in [384.0, 436.0, 462.0, 510.0]:
		Kit.prop(self, "lamp", x, 0.5, -2.4)
	BL.stripes(self, 360.0, 548.0, 0.5)
	BL.crane(self, 400.0, -1.0, 24.0, -20.0)
	BL.rocket(self, 430.0, -2.0, 30.0, Color("b98aff"), -30.0)


func _part_gantry() -> void:
	# tower frame + right wall (you go UP here, not right)
	BL.gantry_frame(self, G0, G1, 0.5, TOP + 2.0, -2.4)
	Kit.wall(self, G1, 0.5, 2.5, TOP - 3.5, st)
	board = Kit.label(self, "T-MINUS 120", (G0 + G1) * 0.5, 15.0, -2.8, Color("ff5a5a"))
	board.font_size = 140
	# (QA3: on a dark board with a yellow trim, so it reads against the pale sky + haze)
	var gl := Kit.label(self, "GANTRY 1: GOING UP!", 520.0, 6.0, -3.0, Color("ffe04a"))
	gl.outline_size = 26
	BL.Toon.box(self, Vector3(10.8, 1.5, 0.2), BL.INKY, Vector3(520.0, 6.0, -3.25), Vector3.ZERO, false)
	BL.Toon.box(self, Vector3(11.0, 0.12, 0.12), Color("ffcf3a"), Vector3(520.0, 6.8, -3.2), Vector3.ZERO, false)
	BL.Toon.box(self, Vector3(11.0, 0.12, 0.12), Color("ffcf3a"), Vector3(520.0, 5.2, -3.2), Vector3.ZERO, false)
	# route: from the tarmac under the tower, then platform by platform
	route.append([Vector2(537.0, 0.5), ""])
	var lv := [[2.6, 536.0, 9.0], [4.7, 530.0, 9.0], [6.8, 536.0, 9.0], [8.9, 530.0, 9.0], [11.0, 536.0, 10.0]]
	for i in lv.size():
		var L: Array = lv[i]
		Kit.platform(self, L[1], L[0], L[2], st)
		_step(537.2, 537.2 if i < lv.size() - 1 else 543.5, L[0])
	# a zig-zag of scaffold steps 11.0 -> 21.5 (plain jumps, every rise 2.1 m; was a lift)
	for sp in [[541.5, 13.1, 4.5], [537.5, 15.2, 4.5], [541.0, 17.3, 4.0], [537.5, 19.4, 4.5], [541.5, 21.5, 4.5]]:
		Kit.platform(self, sp[0], sp[1], sp[2], st)
	for rp in [[543.0, 13.1], [541.0, 15.2], [542.5, 17.3], [541.0, 19.4], [542.5, 21.5]]:
		route.append([Vector2(rp[0], rp[1]), ""])
	# (build 9: the 29.9 deck ran out to x 546 under nothing but the pad's solid underside, a
	# dead end the probe couldn't climb from: it now stops at 542, by the right-hand ladder)
	var lv2 := [[23.6, 533.0, 9.0], [25.7, 538.0, 9.0], [27.8, 530.0, 9.0], [29.9, 536.0, 6.0]]
	var foot := [[541.6, 539.0], [539.5, 538.7], [538.7, 537.0], [537.0, 536.4]]
	for i in lv2.size():
		var L2: Array = lv2[i]
		Kit.platform(self, L2[1], L2[0], L2[2], st)
		_step(foot[i][0], foot[i][1], L2[0])
	# more steps 29.9 -> 38.9 (rises of 1.8 m; was a lift)
	for sp in [[531.2, 31.7, 4.2], [535.0, 33.5, 4.5], [531.2, 35.3, 4.2], [535.0, 37.1, 4.5], [531.2, 38.9, 4.2]]:
		Kit.platform(self, sp[0], sp[1], sp[2], st)
	for rp in [[534.5, 31.7], [536.0, 33.5], [534.5, 35.3], [536.0, 37.1], [534.5, 38.9]]:
		route.append([Vector2(rp[0], rp[1]), ""])
	# (build 8: the right end of the 37.1 step was a dead end under the 40.9 deck, where
	# a bot stalled: a short step there lets you hop straight up: 37.1 -> 38.9 -> 40.9)
	Kit.platform(self, 537.8, 38.9, 2.0, st)
	Kit.platform(self, 532.0, 40.9, 8.0, st)
	_step(534.6, 539.6, 40.9)
	# side ledges for the turret nests + a goodie
	Kit.platform(self, 545.5, 17.0, 2.5, st)
	Kit.platform(self, 528.5, 34.5, 2.5, st)
	Kit.crate(self, 546.7, 17.0, "spread")
	for y in [8.0, 20.0, 32.0]:
		BL.blinker(self, Vector3(G0, y, -2.0))
		BL.blinker(self, Vector3(G1, y, -2.0))


func _part_top() -> void:
	# the top deck + rocket service arm live under pad_root (they fall away at liftoff)
	# a little half-step from the last scaffold (40.9) up to the deck lip (bots stalled here)
	Kit.platform(pad_root, 539.4, TOP - 0.8, 1.6, st)
	_step(539.8, 540.6, TOP - 0.8)
	_run(541.0, DECK_X0, TOP, 1.2, pad_root)
	BL.gantry_frame(pad_root, 560.0, 604.0, TOP, TOP + 14.0, -8.0)
	BL.stripes(pad_root, 541.0, DECK_X0, TOP)
	Kit.platform(pad_root, 578.0, TOP + 4.2, 6.0, st)
	Kit.platform(pad_root, 592.0, TOP + 4.2, 6.0, st)
	for x in [552.0, 566.0]:
		Kit.prop(pad_root, "antenna", x, TOP, -2.6)
	BL.blinker(pad_root, Vector3(552.0, TOP + 5.4, -2.6))
	Kit.label(pad_root, "LAUNCH DECK", 556.0, TOP + 7.0, -3.0, Color("ffcf3a"))
	BL.sea(pad_root, 480.0, 720.0)   # spans 440..760 (falls away at liftoff)
	# the rocket itself stays put (it's what you ride); the deck in front is its escape ring
	var r := BL.rocket(self, ROCKET_X, -6.0, 96.0, Color("c94a3a"), -9.0, 6.0)
	r.name = "BigRocket"
	# (above the porthole, below the bark box; the countdown digits sit just over it)
	var lr := Kit.label(self, "HOPEFUL 9", ROCKET_X, TOP + 5.9, -2.8, Color("2a2a34"))
	lr.font_size = 110
	lr.outline_modulate = Color("eef0f4")
	Kit.ground(self, DECK_X0, DECK_X1, TOP, st, 1.2)
	route.append([Vector2(DECK_X0 + 0.4, TOP), ""])
	route.append([Vector2(DECK_X1 - 2.0, TOP), ""])
	Kit.wall(self, DECK_X1, TOP, 1.2, 9.0, st)
	BL.stripes(self, DECK_X0, DECK_X1, TOP)
	for x in [DECK_X0 + 1.0, DECK_X1 - 1.0]:
		BL.blinker(self, Vector3(x, TOP + 0.4, 1.8), Color("ffcf3a"), 0.2)
	_big_count = Kit.label(self, "", ROCKET_X, TOP + 8.0, 1.0, Color("ffcf3a"))
	_big_count.font_size = 260
	# ride scenery: clouds + stars (hidden until liftoff)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in 26:
		var c := BL.mover(sky_root)
		c.position = Vector3(ROCKET_X + rng.randf_range(-34.0, 34.0), TOP + rng.randf_range(-10.0, 40.0), rng.randf_range(-30.0, -6.0) if i % 4 != 0 else rng.randf_range(-5.0, -3.6))   # (QA3: all behind the squad)
		var s := rng.randf_range(1.2, 3.0)
		for k in 3:
			var b := Toon_ball_on(c, s * (1.0 - k * 0.2), Color(1, 1, 1), Vector3(k * s * 0.9 - s, rng.randf_range(-0.3, 0.3), 0))
			b.scale = Vector3(1.3, 0.8, 0.8)
		c.set_meta("cloud", true)
	for i in 60:
		var sm := BL.blinker(sky_root, Vector3(ROCKET_X + rng.randf_range(-60.0, 60.0), TOP + rng.randf_range(-20.0, 60.0), rng.randf_range(-70.0, -40.0)), Color(1, 1, 0.9), rng.randf_range(0.12, 0.3))
		sm.set_meta("star", true)
		sm.visible = false


# ------------------------------------------------------------------ playground (optional fun)

## mid: "from" / "to" / "both" = that end is on another side route, not the main path
func _opt(name: String, kind: String, toy: Node3D, from: Vector2, to: Vector2, goal: float = 0.0, mid: String = "") -> void:
	optional.append({"name": name, "kind": kind, "toy": toy, "from": from, "to": to, "goal": goal, "mid": mid})


func _secret(name: String, x: float, y: float, item: String) -> void:
	Play.secret(self, x, y, st, item)
	secrets.append({"name": name, "pos": Vector2(x, y)})


## A launch pad on a 1.6 m stand (a jump-through ledge you hop onto); `apex` = the feet
## height a plain bounce reaches.
func _pad(x: float, ground_y: float, apex: float) -> Node3D:
	var sy := ground_y + 1.6
	Kit.platform(self, x - 1.3, sy, 2.6, st)
	BL.scaffold_legs(self, x - 1.3, 2.6, sy, ground_y)
	var sl := st.duplicate()
	return Play.spring(self, x, sy, apex - sy - 0.8, sl)


func _part_play() -> void:
	var sl := st.duplicate()
	sl["goo"] = Color("9aff4f")
	# --- beach: a LAUNCH PAD + rickety scaffolds that crumble fast -> tough secret ledge
	# (launch pads stand on little stands beside the path: you hop up on purpose, walking past is safe)
	var sp := _pad(19.0, 0.0, 6.8)
	Kit.label(self, "LAUNCH PAD\n(test model)", 19.0, 3.0, -1.2, Color("ff8a2a")).font_size = 40
	for c in [[22.6, 5.4], [27.0, 6.6]]:
		Play.crumbler(self, c[0], c[1], 2.2, sl, 0.6, 3.0)
		BL.scaffold_legs(self, c[0], 2.2, c[1], 0.0)
	_secret("beach scaffolds", 31.8, 8.2, "gem")
	_opt("beach launch pad", "spring", sp, Vector2(17.4, 0.0), Vector2(36.0, 0.0), 5.4)
	# --- beach: crane hooks as swing bars over the gap (a high route; the low route just hops the pit)
	var sp2 := _pad(43.2, 0.0, 6.3)
	Kit.platform(self, 44.6, 5.0, 4.4, st)
	var b1 := Play.swing_bar(self, 51.8, 13.4, 4.0, sl)
	Play.swing_bar(self, 58.0, 14.2, 4.0, sl)
	Play.swing_bar(self, 64.5, 10.6, 0.0, sl, 0.0)
	Kit.platform(self, 69.0, 5.0, 6.0, st)
	Kit.platform(self, 76.5, 2.8, 3.0, st)
	BL.crane_arm(self, 50.0, 60.0, 14.2, 47.0, 0.0)
	Kit.label(self, "CRANE HOOKS\nhold on tight!", 58.0, 16.6, -1.0, Color("ffcf3a")).font_size = 44
	Kit.crate(self, 72.0, 5.0, "heart")
	_opt("crane hooks", "spring", sp2, Vector2(41.6, 0.0), Vector2(80.5, 0.0), 5.0)
	_opt("crane hook swing", "swing", b1, Vector2(48.6, 5.0), Vector2(72.0, 5.0), 0.0, "both")
	Kit.cam_zone(self, Rect2(38.0, -2.0, 46.0, 24.0), 1.25)
	# --- hangar: a launch pad up to the catwalk, crane hooks across, crumbling shelves to a secret
	var sp3 := _pad(154.6, 1.5, 6.9)
	var b2 := Play.swing_bar(self, 165.8, 14.0, 4.0, sl)
	Play.swing_bar(self, 172.0, 14.8, 4.0, sl)
	Play.swing_bar(self, 178.5, 11.2, 0.0, sl, 2.5)
	Kit.platform(self, 183.0, 5.6, 7.0, st)
	BL.crane_arm(self, 164.0, 174.0, 14.8, 181.5, 1.5)
	for c in [[191.0, 7.6], [195.2, 9.4]]:
		Play.crumbler(self, c[0], c[1], 2.0, sl, 0.6, 3.0)
	_secret("hangar shelves", 200.2, 11.0, "life")
	_opt("hangar launch pad", "spring", sp3, Vector2(152.6, 1.5), Vector2(202.6, 1.5), 5.6)
	_opt("hangar crane hooks", "swing", b2, Vector2(162.6, 5.6), Vector2(186.0, 5.6), 0.0, "both")
	Kit.cam_zone(self, Rect2(150.0, 0.0, 56.0, 18.0), 1.2)
	# --- fuel farm: climb the fuel-line pylon, zip down the line over the gap
	var ch := Play.chain(self, 284.2, 10.0, 1.5, sl, "chain")
	Kit.platform(self, 282.8, 10.0, 5.0, st)
	BL.fuel_pylon(self, 283.0, 1.5, 10.0)
	var zp := Play.zipline(self, Vector2(287.4, 11.8), Vector2(309.0, 6.4), sl, 1.5)
	_opt("fuel pylon", "chain", ch, Vector2(283.0, 1.5), Vector2(285.0, 10.0), 0.0, "to")
	_opt("fuel line zip", "zip", zp, Vector2(286.5, 10.0), Vector2(312.0, 1.5), 0.0, "from")
	Kit.cam_zone(self, Rect2(278.0, 0.0, 38.0, 18.0), 1.2)
	# --- tarmac: launch pad up onto rickety scaffolds over the containers; a super-spring secret
	var sp4 := _pad(443.6, 0.5, 7.3)
	for cx in [446.4, 450.8, 455.2, 459.6]:
		var cy := 6.4 if cx < 453.0 else 6.6
		Play.crumbler(self, cx, cy, 2.6, sl, 1.0, 3.5)
		if cx < 450.0 or cx > 457.0:
			BL.scaffold_legs(self, cx, 2.6, cy, 0.5)
	var sp5 := Play.spring(self, 470.6, 4.6, 4.0, sl)
	Kit.label(self, "SUPER SPRING\n(press JUMP as you land)", 470.6, 7.4, -1.4, Color("ffcf3a")).font_size = 36
	_secret("tarmac super spring", 474.6, 10.4, "gem")
	_opt("tarmac scaffolds", "spring", sp4, Vector2(441.6, 0.5), Vector2(476.0, 0.5), 6.4)
	_opt("tarmac super spring", "super", sp5, Vector2(468.0, 4.6), Vector2(476.0, 0.5), 10.4, "from")
	Kit.cam_zone(self, Rect2(440.0, 0.0, 40.0, 16.0), 1.15)
	# --- gantry: a rocket exhaust vent blows you straight up to level 5 (a shortcut)
	var ud := Play.updraft(self, 546.2, 0.5, 1.7, 11.6, sl, 60.0)
	BL.exhaust_vent(self, 546.2, 0.5, 1.7)
	_opt("exhaust vent", "updraft", ud, Vector2(537.0, 0.5), Vector2(543.5, 11.0), 11.0)


func _part_grottos() -> void:
	var G = load("res://scripts/bs_grotto.gd")
	if G == null:
		return
	for row in [["chuckles", 122.0, 1.5, "high_ledge"], ["wobbles", 266.0, 1.5, "curtain"], ["pip", 340.0, 0.5, "shaft"]]:
		var g = G.place(self, row[0], row[1], row[2], row[3])
		if g != null:
			grottos.append(g)


func Toon_box(s: Vector3, c: Color, pos: Vector3) -> void:
	var T = load("res://scripts/toon.gd")
	T.box(self, s, c, pos, Vector3.ZERO, false)


func Toon_ball_on(parent: Node3D, r: float, c: Color, pos: Vector3) -> MeshInstance3D:
	var T = load("res://scripts/toon.gd")
	return T.ball(parent, r, c, pos, Vector3.ONE, false)


# ------------------------------------------------------------------ events

func _part_events() -> void:
	var E: Array = []
	E.append({"x": 18.0, "type": "say", "who": "SLOP BARON", "text": "My rocket base! My lovely slop! Shoo, heroes, SHOO!"})
	E.append({"x": 30.0, "type": "wave", "foes": _crowd("goon_grunt", [40.0, 44.0], 0.0) + _crowd("slop_crab", [36.0, 38.0], 0.0, 0.4)})
	E.append({"x": 58.0, "type": "wave", "foes": _crowd("jet_goon", [66.0, 70.0], 6.0, 0.0, 1.0)})
	E.append({"x": 80.0, "type": "wave", "foes": _crowd("barrel_roller", [92.0, 96.0, 100.0], 1.5, 0.0, 1.1)})
	E.append({"x": 86.0, "type": "wave", "foes": [{"kind": "swoop_jet", "squad": "v", "n": 5, "x": 110.0, "y": 8.0}]})
	E.append({"x": 96.0, "type": "say", "who": "THE SLOP", "text": "hee hee... rocket go UP... slop go UP..."})
	E.append({"x": 104.0, "type": "wave", "foes": _crowd("goon_grunt", [116.0, 120.0], 1.5) + _crowd("fuel_blob", [104.0, 121.0], 4.6, 1.0)})
	E.append({"x": 112.0, "type": "checkpoint"})
	# hangar
	E.append({"x": 138.0, "type": "wave", "foes": _crowd("barrel_roller", [150.0, 153.0], 2.5, 0.0, 1.4) + _crowd("goon_grunt", [158.0], 5.6)})
	E.append({"x": 160.0, "type": "captive", "item": "rocket", "y": 1.5})
	E.append({"x": 168.0, "type": "wave", "foes": _crowd("jet_goon", [178.0, 182.0, 186.0], 7.0, 0.0, 0.8)})
	E.append({"x": 190.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Uh, heroes? The Baron's goons are fueling OUR rocket. With slop. Hurry!"})
	E.append({"x": 196.0, "type": "wave", "foes": _crowd("fuel_blob", [204.0, 207.0, 210.0], 1.5, 0.0, 0.5) + _crowd("prop_goon", [206.0, 212.0], 8.0, 1.0, 1.2)})
	E.append({"x": 240.0, "type": "lock", "w": 34.0, "until": "clear"})
	E.append({"x": 240.0, "type": "wave", "foes": [
		{"kind": "turret_nest", "x": 209.5, "y": 5.4}, {"kind": "turret_nest", "x": 232.5, "y": 5.4},
		{"kind": "goon_bazooka", "x": 226.0, "y": 1.5, "delay": 1.0},
		{"kind": "jet_goon", "x": 222.0, "y": 11.0, "delay": 3.0}, {"kind": "jet_goon", "x": 214.0, "y": 11.0, "delay": 4.0},
		{"kind": "goon_grunt", "x": 227.0, "y": 1.5, "delay": 6.0}, {"kind": "goon_grunt", "x": 225.0, "y": 1.5, "delay": 6.5},
	]})
	E.append({"x": 240.5, "type": "say", "who": "SLOP BARON", "text": "Turret nests! My goons LOVE turret nests. They're like bathtubs with guns!"})
	E.append({"x": 254.0, "type": "checkpoint"})
	# fuel farm
	E.append({"x": 257.5, "type": "vehicle", "kind": "slop_camel", "y": 2.0})   # (left of the mech: x267 sat behind the shed's goo curtain)
	E.append({"x": 262.0, "type": "vehicle", "kind": "hop_mech", "y": 2.0})
	E.append({"x": 264.0, "type": "say", "who": "LAUNCH CONTROL", "text": "That's a Hop Mech. Press TRIANGLE to climb in. Mostly knees. Very stompy."})
	E.append({"x": 270.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Fuel farm ahead. Shoot the tanks near the goons. Kaboom is encouraged."})
	E.append({"x": 274.0, "type": "wave", "foes": _crowd("goon_grunt", [278.0, 286.0], 1.5) + _crowd("fuel_blob", [282.0], 5.0, 0.5)})
	E.append({"x": 296.0, "type": "wave", "foes": _crowd("goon_grunt", [300.0, 308.0, 311.0], 1.5, 0.0, 0.5) + _crowd("jet_goon", [304.0], 8.0, 1.0)})
	E.append({"x": 318.0, "type": "wave", "foes": _crowd("barrel_roller", [334.0, 338.0, 342.0, 346.0], 0.5, 0.0, 0.9)})
	E.append({"x": 330.0, "type": "checkpoint"})
	E.append({"x": 338.0, "type": "wave", "foes": _crowd("goon_bazooka", [348.0], 0.5) + _crowd("jet_goon", [342.0, 352.0], 7.0, 0.5, 0.8)})
	# mech bay (QA4: the rides now park at the start of the fuel farm, x262, so they get
	# the kaboom stretch too, not just the tarmac)
	E.append({"x": 392.0, "type": "wave", "foes": _crowd("goon_grunt", [398.0, 404.0], 0.5) + [{"kind": "turret_nest", "x": 420.5, "y": 2.5}]})
	E.append({"x": 396.0, "type": "say", "who": "SLOP BARON", "text": "Behold my GOON CARRIER! Shoot the engines? NO!"})
	E.append({"x": 398.0, "type": "wave", "foes": [{"kind": "goon_carrier", "x": 430.0, "y": 9.0, "delay": 1.5}]})
	E.append({"x": 410.0, "type": "captive", "item": "laser", "y": 0.5})
	E.append({"x": 418.0, "type": "wave", "foes": [{"kind": "slop_tank", "x": 434.0, "y": 0.5}]})
	E.append({"x": 436.0, "type": "checkpoint"})
	E.append({"x": 446.0, "type": "wave", "foes": _crowd("fuel_blob", [454.0, 456.0], 2.1) + _crowd("barrel_roller", [470.0, 474.0], 0.5, 1.0, 1.0)})
	E.append({"x": 488.0, "type": "lock", "w": 34.0, "until": "clear"})
	E.append({"x": 488.0, "type": "say", "who": "SLOP BARON", "text": "TANK PARADE! Everybody wave! ...No, not at THEM!"})
	E.append({"x": 488.0, "type": "wave", "foes": [
		{"kind": "slop_tank", "x": 484.0, "y": 0.5, "delay": 0.5},
		{"kind": "goon_bazooka", "x": 474.0, "y": 0.5, "delay": 1.0},
		{"kind": "jet_goon", "x": 476.0, "y": 10.0, "delay": 2.0}, {"kind": "jet_goon", "x": 470.0, "y": 10.0, "delay": 2.5},
		{"kind": "slop_tank", "x": 486.0, "y": 0.5, "delay": 7.0},
		{"kind": "goon_grunt", "x": 480.0, "y": 0.5, "delay": 7.5}, {"kind": "goon_grunt", "x": 482.0, "y": 0.5, "delay": 8.0},
	]})
	E.append({"x": 506.0, "type": "checkpoint"})
	E.append({"x": 530.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Rides don't do ladders! Hop out with TRIANGLE and climb!"})
	E.append({"x": 508.0, "type": "wave", "foes": _crowd("goon_grunt", [520.0, 524.0], 0.5) + _crowd("para_trooper", [514.0, 519.0, 524.0], 12.5, 0.5, 0.7)})
	# the climb: camera goes vertical, events switch to y triggers
	E.append({"x": 540.0, "type": "call", "fn": _start_climb})
	E.append({"x": 540.0, "type": "cam", "mode": "y_up"})
	E.append({"x": 540.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Countdown started! Climb the gantry and get to that rocket!"})
	# top deck (these x's are only reachable from the top: see the tower wall)
	E.append({"x": 572.0, "type": "wave", "foes": [{"kind": "swoop_jet", "squad": "dive", "n": 4, "x": 590.0, "y": TOP + 6.0}] + _crowd("goon_grunt", [586.0], TOP)})
	E.append({"x": 600.0, "type": "say", "who": "SLOP BARON", "text": "Meet my GANTRY GRABBER! It grabs! It gantries! GET THEM!"})
	E.append({"x": 601.0, "type": "boss", "id": "gantry", "arena": ARENA})
	events = E


func _part_climb_events() -> void:
	var Y: Array = []
	Y.append({"y": 16.0, "ev": {"type": "wave", "foes": _crowd("jet_goon", [531.0, 545.0], 14.0, 0.0, 1.2)}})
	Y.append({"y": 16.0, "ev": {"type": "call", "fn": _climb_flyers_on.bind(true)}})   # QA4: flyers keep coming (see _climb_flyers)
	Y.append({"y": 17.0, "ev": {"type": "call", "fn": func(): _board("T-MINUS 90")}})
	Y.append({"y": 22.0, "ev": {"type": "wave", "foes": [{"kind": "turret_nest", "x": 546.7, "y": 17.0}] + _crowd("fuel_blob", [537.0], 11.0, 0.5)}})
	Y.append({"y": 27.0, "ev": {"type": "say", "who": "THE SLOP", "text": "climb climb climb... we're coming too... hee hee"}})
	Y.append({"y": 30.0, "ev": {"type": "wave", "foes": _crowd("barrel_roller", [540.0, 543.0], 25.9, 0.0, 1.5) + _crowd("jet_goon", [530.0], 30.0, 1.0)}})
	Y.append({"y": 31.0, "ev": {"type": "checkpoint", "x": G0}})
	Y.append({"y": 32.0, "ev": {"type": "call", "fn": func(): _board("T-MINUS 60")}})
	# (LEVELS-A fairness pass: the upper turret nest shot climbers stuck mid-zigzag; a jet goon pair instead)
	Y.append({"y": 38.0, "ev": {"type": "wave", "foes": _crowd("jet_goon", [530.0, 540.0], 36.0, 0.0, 1.4) + _crowd("goon_grunt", [538.0], 29.9, 0.5)}})
	Y.append({"y": 44.0, "ev": {"type": "say", "who": "SLOP BARON", "text": "Stop climbing my tower! It's MY tower! I climbed it FIRST!"}})
	Y.append({"y": 46.0, "ev": {"type": "wave", "foes": _crowd("jet_goon", [536.0, 544.0], 44.0, 0.0, 1.0)}})
	Y.append({"y": 47.0, "ev": {"type": "call", "fn": func(): _board("T-MINUS 30")}})
	Y.append({"y": 47.0, "ev": {"type": "call", "fn": _climb_flyers_on.bind(false)}})
	yevents = Y


func _board(s: String) -> void:
	if board != null:
		board.text = s
	if main != null:
		main.play_sfx("alarm")


func _start_climb() -> void:
	climbing = true
	# QA: the shaft zoomed out until heroes were ~25 px tall. Cap it (the climb net whoops
	# stragglers back up) so the camera follows the leaders instead of shrinking everyone.
	if main != null and main.cam != null and main.cam.get("zoom_cap") != null:
		main.cam.zoom_cap = CLIMB_ZOOM_CAP
	_yi = 0
	_board("T-MINUS 120")


func _end_climb() -> void:
	climbing = false
	if main != null and main.cam != null and main.cam.get("zoom_cap") != null:
		main.cam.zoom_cap = main.cam.MAX_ZOOM
	if main != null and main.cam != null:
		main.cam.set_mode("x", 0.0)
	cam_floor = TOP + 2.6
	if main != null and main.cam != null:
		main.cam.floor_y = cam_floor
	_board("T-MINUS 20")
	main.say("Top deck! Run right to the rocket!", "LAUNCH CONTROL")


func on_event(e: Dictionary) -> bool:
	var ty := String(e.get("type", ""))
	if ty == "lock":
		_add_barrier(float(e.get("x", 0.0)))
	elif ty == "boss":
		boss_started = true
		# the arena zooms out to fit: lift the view so the crane's hook stays on screen
		cam_floor = TOP + 6.0
		if main != null and main.cam != null:
			main.cam.floor_y = cam_floor
		var ar: Rect2 = e.get("arena", Rect2())
		_add_barrier(ar.end.x if ar.size.x > 0.0 else float(e.get("x", 0.0)))
	return false


# ------------------------------------------------------------------ runtime

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not started or main == null or cleared:
		return
	if climbing and main.cam != null:
		var top: float = main.cam.top_edge()
		while _yi < yevents.size() and float((yevents[_yi] as Dictionary)["y"]) <= top:
			var ev: Dictionary = (yevents[_yi] as Dictionary)["ev"]
			_yi += 1
			run_event(ev)
		_climb_net()
		_climb_flyers(delta)
		# the climb ends when somebody stands on the top deck (camera-size independent)
		for p in main.living_players():
			var pp: Vector3 = (p as Node3D).global_position
			if pp.y >= TOP - 0.25 and pp.x >= G0 + 12.5 and climbing:
				_end_climb()
				break
	_guards(delta)
	_safety(delta)
	if boss_started and not ride and _lock.is_empty():
		_start_ride()
	if ride:
		_ride_step(delta)
	_seq_step(delta)


var _sweep_t := 0.0
var _climb_fly_t := -1.0   # < 0: off. QA4: the climb sat empty for up to 34 s when the squad slowed down


func _climb_flyers_on(on: bool) -> void:
	_climb_fly_t = 0.0 if on else -1.0


## While the squad climbs (camera top y16..47) a jet goon swoops in from above every
## 6 s, unless 3+ foes are already on screen, so a slow climb never goes quiet.
func _climb_flyers(delta: float) -> void:
	if _climb_fly_t < 0.0:
		return
	_climb_fly_t += delta
	if _climb_fly_t < 6.0:
		return
	_climb_fly_t = 0.0
	var r: Rect2 = main.screen_rect().grow(2.0)
	var near := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		var n := e as Node3D
		if n != null and n.get("alive") != false and r.has_point(Vector2(n.global_position.x, n.global_position.y)):
			near += 1
	if near >= 3:
		return   # (on-screen count: foes stuck far below the climb don't block it)
	var top: float = main.cam.top_edge()
	var fx := randf_range(G0 + 3.0, G1 - 3.0)
	spawn_foe("jet_goon", Vector3(fx, top + 2.0, 0), {"awake": true, "home_y": top - 3.5})


## Anti-softlock: while a "clear" lock holds the camera, foes that wandered far off
## screen (fell in a pit, floated away, stuck below the climb) are tidied up, and a lock
## that drags past 60 s pops whatever is left.
func _safety(delta: float) -> void:
	if _lock.is_empty() or main == null or _lock_age < 8.0:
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


## Climb safety net (anti-softlock): y_up never scrolls back down, so a hero dropping to
## the bottom of the view is popped back onto the lowest gantry step that's still on
## screen (no damage) instead of falling out of the level.
func _climb_net() -> void:
	var bot: float = main.cam.bottom_edge()
	var top: float = main.cam.top_edge()
	for p in main.players:
		var pl := p as CharacterBody3D
		if pl == null or not bool(pl.get("alive")) or pl.get("in_vehicle") != null or pl.get("held_by") != null:
			continue
		if pl.global_position.y > bot + 0.4 or pl.global_position.x < G0 - 4.0 or pl.global_position.x > G1 + 2.0:
			continue
		var best := Vector2(INF, INF)
		for r in route:
			var rp: Vector2 = r[0]
			if rp.x >= G0 - 1.0 and rp.x <= G1 and rp.y >= bot + 1.6 and rp.y <= top - 2.2 and rp.y < best.y:
				best = rp
		if best.y < INF:
			pl.global_position = Vector3(best.x, best.y + 0.3, 0)
			pl.velocity = Vector3.ZERO
			if main.fx != null:
				main.fx.puff(pl.global_position + Vector3(0, 1, 0), Color(1, 1, 1), 4)


## During the rocket ride nobody can be left behind: a wall stops anyone walking back off
## the escape deck, and anyone who still ends up below it is popped back on (no damage).
func _ride_net() -> void:
	for p in main.players:
		var pl := p as CharacterBody3D
		if pl == null or not bool(pl.get("alive")) or pl.get("held_by") != null:
			continue
		var gp := pl.global_position
		if gp.y < TOP - 0.8 or gp.x < DECK_X0 + 0.2:
			if pl.get("in_vehicle") != null and pl.has_method("exit_vehicle"):
				pl.exit_vehicle(false)
			pl.global_position = Vector3(DECK_X0 + 3.0 + float(pl.get("slot")) * 1.5, TOP + 1.0, 0)
			pl.velocity = Vector3.ZERO


func _start_ride() -> void:
	ride = true
	ride_t = 0.0
	_beat_i = 0
	# (QA2: trimmed from ~41 s to ~16 s; QA4: ~13 s with deck targets from the countdown on)
	_ride_beats = [
		[0.2, func(): main.say("ALL ABOARD! Hop onto the rocket's escape deck, quick!", "LAUNCH CONTROL")],
		[2.5, func(): _yoink()],
		[2.55, func(): _seal_deck()],
		[2.6, func(): _count("5")],
		[2.8, func(): main.say("Nooo! That's MY rocket! I paid for the paint!", "SLOP BARON")],
		# QA4: jet goons buzz the deck from the countdown on, so there's always something to shoot
		[3.0, func(): _ride_wave(["jet_goon", "jet_goon"])],
		[3.4, func(): _count("4")], [4.2, func(): _count("3")], [5.0, func(): _count("2")], [5.8, func(): _count("1")],
		[LIFTOFF_T, func(): _liftoff()],
		[7.4, func(): main.say("WHEEEEEE!", "THE SLOP")],
		[7.6, func(): _ride_wave(["jet_goon", "jet_goon", "jet_goon"])],
		[10.2, func(): main.say("Next stop: the Orbital Slop Station. Docking... ish.", "LAUNCH CONTROL")],
		[13.0, func(): _ride_end()],
	]
	if main.cam != null:
		main.cam.set_mode("x", 0.0)
		main.cam.lock(DECK_X0 - 2.0, DECK_X1 + 2.0)


func _count(s: String) -> void:
	if _big_count != null:
		_big_count.text = s
	main.play_sfx("alarm")
	main.shake(0.15 + (10.0 - float(s.to_int())) * 0.03)
	if main.fx != null:
		for i in 4:
			main.fx.puff(Vector3(randf_range(DECK_X0, DECK_X1), TOP - 1.5, randf_range(-2.0, 2.0)), Color(0.95, 0.95, 0.95), 4)


func _seal_deck() -> void:
	# an invisible wall at the deck's left edge: from now on nobody wanders back onto the tower
	Kit.wall(self, DECK_X0 - 1.0, TOP, 1.0, 14.0, st).visible = false


func _yoink() -> void:
	# anyone not on the escape deck gets scooped onto it (no stragglers left on a falling tower)
	for p in main.players:
		var pl := p as Node3D
		if pl == null or not bool(pl.get("alive")):
			continue
		if pl.get("in_vehicle") != null and pl.has_method("exit_vehicle"):
			pl.exit_vehicle(false)
		if pl.global_position.x < DECK_X0 + 0.5 or pl.global_position.y < TOP - 0.5:
			pl.global_position = Vector3(DECK_X0 + 3.0 + float(pl.get("slot")) * 1.5, TOP + 2.0, 0)
			(pl as CharacterBody3D).velocity = Vector3.ZERO


func _liftoff() -> void:
	if _big_count != null:
		_big_count.text = "LIFTOFF!"
	main.shake(1.1)
	main.play_sfx("boom_l")
	sky_root.visible = true
	_fall_v = 0.0
	for n in _static_bg:
		if is_instance_valid(n):
			(n as Node3D).visible = false


func _ride_wave(kinds: Array) -> void:
	var i := 0
	for k in kinds:
		spawn_foe(String(k), Vector3(DECK_X1 - 2.0 - i * 4.0, TOP + 13.0 + i * 1.5, 0), {"awake": true, "home_y": TOP + 5.5 + i * 1.6})
		i += 1


func _ride_end() -> void:
	run_event({"type": "end"})


func _ride_step(delta: float) -> void:
	ride_t += delta
	while _beat_i < _ride_beats.size() and float(_ride_beats[_beat_i][0]) <= ride_t:
		var cb: Callable = _ride_beats[_beat_i][1]
		_beat_i += 1
		cb.call()
		if cleared:
			return
	if ride_t > 3.1:
		_ride_net()
	if ride_t < LIFTOFF_T:
		return
	# rumble + exhaust while climbing
	var k := ride_t - LIFTOFF_T
	_fall_v = minf(_fall_v + delta * 9.0, 38.0)
	pad_root.call("shift", Vector3(0, -_fall_v * delta, 0))
	if _big_count != null and k > 2.5:
		_big_count.text = ""
	if main.cam != null and fmod(ride_t, 0.25) < delta:
		main.shake(0.22 if k > 2.0 else 0.6)
	if main.fx != null and fmod(ride_t, 0.1) < delta:
		main.fx.blob(Vector3(ROCKET_X + randf_range(-4.0, 4.0), TOP - 4.0, randf_range(-3.0, 2.0)), Vector3(randf_range(-2, 2), -14.0, 0), randf_range(1.2, 2.2), 0.7, Color(1.6, 0.8, 0.25), 0.0, 0.2)
	# clouds stream down and wrap; stars fade in as the sky goes dark
	for c in sky_root.get_children():
		var n := c as Node3D
		if n.has_meta("cloud"):
			n.call("shift", Vector3(0, -_fall_v * delta * 1.4, 0))
			if n.position.y < TOP - 16.0 and k < 18.0:
				n.call("shift", Vector3(0, 60.0, 0))
		elif n.has_meta("star"):
			n.visible = k > 3.6
	_env_t += delta
	if _env_t > 0.4:
		_env_t = 0.0
		var f := clampf(k / 3.0, 0.0, 1.0)
		var f2 := clampf((k - 3.0) / 3.2, 0.0, 1.0)
		var s2 := st.duplicate()
		var space := Kit.style("station")
		var high := {"sky_top": Color("1a4ab0"), "sky_bot": Color("5aa0ff"), "fog": Color("6a9ae0")}
		for key in ["sky_top", "sky_bot", "fog"]:
			s2[key] = (st[key] as Color).lerp(high[key], f).lerp(space[key], f2)
		if main.has_method("apply_env"):
			main.apply_env(s2)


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
## THE GREAT FUEL FARM KA-BOOM: a goon drops his slop-cigar, and the whole tank farm
## behind the path goes up one tank at a time, left to right. It's all behind the heroes:
## the blasts only hurt FOES (team 0) near the path, so it's a free, very loud assist.
var _tanks: Array = []
var _seq: Array = []          # [[time_left, Callable]]
var _chain_done := false
const NE := {"elite": false}


func _part_set_pieces() -> void:
	# an extra right-hand foothold on the gantry zig-zag (29.9 -> 31.7 -> 33.5) where the
	# bots kept stalling at x 539: you can now also go straight up on the right
	Kit.platform(self, 537.2, 31.7, 3.0, st)
	# (build 9) the right-hand column was still missing 35.3 (33.5 -> 37.1 is 3.6 m, too high),
	# and at the bottom 2.6 -> 6.8 -> 11.0 (4.2 m rises): bots kept stalling there. Fill both
	# so the right side is a plain ladder too (every rise 1.8-2.1 m)
	Kit.platform(self, 537.8, 35.3, 2.0, st)
	Kit.platform(self, 541.0, 4.7, 2.5, st)
	Kit.platform(self, 541.0, 8.9, 2.5, st)
	# (build 26) the column under the launch pad (x 542.5-548, y 30-41.3) was an empty pocket
	# with nothing to stand on and the pad's solid underside above: fill it as the pad's
	# support so nobody can get wedged there (the ladder up is just to the left)
	Kit.block(self, 542.5, 30.0, G1 - 542.5, TOP - 1.2 - 30.0, st)
	# a soft haze between the busy slab skyline and the gantry tower: the climb reads calmer
	_gantry_haze()
	# the shootable FUEL (SLOPPY) tanks stood right in the heroes' plane and swallowed them
	# whole: tuck them just behind the path (shots hit their 2D box, so nothing else changes)
	for c in get_children():
		if c is BL.FuelTank:
			(c as Node3D).position.z = -1.35
	var X: Array = []
	X.append({"x": 52.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Beach is clear-ish. Mind the crabs. They pinch AND judge."})
	X.append({"x": 142.0, "type": "say", "who": "THE SLOP", "text": "ooh... a hangar... we hang in it... hee"})
	X.append({"x": 290.0, "type": "say", "who": "SLOP BARON", "text": "Careful, boys! Those tanks are VERY... who's smoking?! WHO IS SMOKING?!"})
	X.append({"x": 292.0, "type": "wave", "foes": _crowd("goon_grunt", [304.0, 309.0], 1.5, 0.0, 0.4, NE)})
	X.append({"x": 300.0, "type": "call", "fn": _chain_start})
	X.append({"x": 316.0, "type": "say", "who": "LAUNCH CONTROL", "text": "...We'll put that on the insurance form as 'weather'."})
	X.append({"x": 382.0, "type": "say", "who": "THE SLOP", "text": "stompy legs... we want stompy legs too..."})
	X.append({"x": 460.0, "type": "say", "who": "SLOP BARON", "text": "My tanks are polished! My jets are fueled! My lunch is... where is my lunch?"})
	X.append({"x": 516.0, "type": "say", "who": "LAUNCH CONTROL", "text": "Gantry ahead. Climbing is just jumping with ambition!"})
	for e in X:
		events.append(e)
	events.sort_custom(func(a, b): return float(a["x"]) < float(b["x"]))
	# the countdown climb + the top deck are a set piece: no SLOP+ crowns up there
	for y in yevents:
		_plain((y as Dictionary)["ev"])
	for e in events:
		if float(e.get("x", 0.0)) >= 540.0:
			_plain(e)


func _gantry_haze() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(140.0, 90.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var c: Color = (st["bg_far"] as Color).lerp(Color("e8e4ea"), 0.35)
	c.a = 0.72
	mat.albedo_color = c
	mat.disable_receive_shadows = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(G0 + 14.0, TOP * 0.5 + 6.0, -12.5)
	mi.set_meta("no_bake", true)
	mi.name = "GantryHaze"
	(pad_root if pad_root != null else self).add_child(mi)


func _plain(ev: Dictionary) -> void:
	if String(ev.get("type", "")) != "wave":
		return
	for f in ev.get("foes", []):
		var o: Dictionary = (f.get("opts", {}) as Dictionary).duplicate()
		o["elite"] = false
		f["opts"] = o


func _chain_start() -> void:
	if _chain_done or main == null:
		return
	_chain_done = true
	main.say("FUEL FARM CHAIN REACTION! Cover your ears! And your eyebrows!", "LAUNCH CONTROL")
	main.play_sfx("alarm")
	var t := 0.9
	for n in _tanks:
		var tk := n as Node3D
		if tk == null or tk.global_position.x < 270.0:
			continue
		_seq.append([t, _tank_boom.bind(tk)])
		t += 0.45
	_seq.append([t + 0.4, func(): main.say("KA-BOOOOM!", "THE SLOP")])


func _tank_boom(tk: Node3D) -> void:
	if main == null or not is_instance_valid(tk):
		return
	var p := tk.global_position
	_fireball(Vector3(p.x, p.y + 3.2, p.z + 1.0), 4.2)
	_fireball(Vector3(p.x + 1.6, p.y + 7.0, p.z), 2.6, 0.12)
	main.play_sfx("boom_l")
	main.shake(0.55)
	tk.visible = false
	# the blast wave rolls over the path: foes only (team 0 = the heroes' side). The shared
	# explode() would also draw its grey puff ball right over the heroes, so it runs fx-less
	# here and the path gets a small fireball of our own instead.
	var fx_was = main.fx
	main.fx = null
	main.explode(Vector3(p.x, 2.5, 0.0), 5.0, 8.0, 0, "s")
	main.fx = fx_was
	_fireball(Vector3(p.x, 2.2, -1.2), 1.8, 0.18)


## a proper fuel-tank fireball (the shared fx.explosion is pulled to the path and reads as grey
## smoke from back here): white-hot flash -> rolling yellow/orange core -> a shockwave ring ->
## flying tank bits and embers -> THEN the black smoke column. All drawn at the tank's own depth.
const FB_COLS := [Color(1.0, 0.95, 0.55), Color(1.0, 0.78, 0.18), Color(1.0, 0.5, 0.08), Color(0.85, 0.22, 0.05)]


func _fireball(at: Vector3, r: float, delay: float = 0.0) -> void:
	if delay > 0.0:
		_seq.append([delay, _fireball.bind(at, r, 0.0)])
		return
	var root := Node3D.new()
	root.set_meta("fireball", true)
	add_child(root)
	root.global_position = at
	var tw := root.create_tween().set_parallel(true).set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# white-hot flash
	var fm := _fb_mat(Color(1.0, 1.0, 0.92, 1.0))
	var fl := _fb_mesh(root, _fb_sphere(), fm, Vector3.ZERO, 0.2)
	tw.tween_property(fl, "scale", Vector3.ONE * r * 1.3, 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_property(fm, "albedo_color", Color(1.0, 0.9, 0.4, 0.0), 0.2).set_delay(0.08)
	# the rolling core: a cluster of balls that swell, climb, and cool yellow -> orange -> red
	for i in 9:
		var off := Vector3(randf_range(-0.55, 0.55) * r, randf_range(-0.25, 0.6) * r, randf_range(-0.2, 0.6))
		var cm := _fb_mat(FB_COLS[0])
		var b := _fb_mesh(root, _fb_sphere(), cm, off * 0.25, 0.25)
		var sz := r * randf_range(0.45, 0.72)
		var life := randf_range(0.75, 1.05)
		var rise := Vector3(off.x * 0.35, r * randf_range(0.45, 0.8), 0.0)
		tw.tween_property(b, "scale", Vector3.ONE * sz, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(b, "position", off + rise, life).set_ease(Tween.EASE_OUT)
		tw.tween_property(cm, "albedo_color", FB_COLS[1], 0.18)
		tw.tween_property(cm, "albedo_color", FB_COLS[2], 0.3).set_delay(0.18)
		tw.tween_property(cm, "albedo_color", Color(FB_COLS[3].r, FB_COLS[3].g, FB_COLS[3].b, 0.0), life - 0.48).set_delay(0.48)
		tw.tween_property(b, "scale", Vector3.ONE * sz * 0.6, life - 0.4).set_delay(0.4)
	# the shockwave ring (faces the camera)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.88
	tor.outer_radius = 1.0
	tor.rings = 32
	tor.ring_segments = 6
	var rm := _fb_mat(Color(1.0, 0.92, 0.7, 0.95))
	var ring := _fb_mesh(root, tor, rm, Vector3(0, -0.3 * r, 0.3), 0.3)
	ring.rotation_degrees = Vector3(90, 0, 0)
	tw.tween_property(ring, "scale", Vector3(r * 3.0, r * 0.6, r * 3.0), 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(rm, "albedo_color", Color(1.0, 0.75, 0.4, 0.0), 0.42).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(root.queue_free).set_delay(0.75)
	if main != null and main.fx != null:
		# tank bits: painted panels + dark scrap, tumbling out on big arcs
		for i in 16:
			var a := randf_range(0.15, PI - 0.15)
			var v := Vector3(cos(a) * randf_range(6.0, 15.0), sin(a) * randf_range(8.0, 17.0), randf_range(-1.0, 3.0))
			var c: Color = [Color("d8dde4"), Color("ff8a2a"), Color("3a3d44"), Color("ffcf3a")][i % 4]
			main.fx.chip(at, v, randf_range(0.3, 0.65), randf_range(1.4, 2.2), c, 16.0)
		# embers
		for i in 14:
			var v2 := Vector3(randf_range(-9.0, 9.0), randf_range(4.0, 14.0), randf_range(-0.5, 1.5))
			main.fx.blob(at, v2, randf_range(0.12, 0.22), randf_range(0.6, 1.1), Color(1.0, randf_range(0.5, 0.85), 0.15), 10.0, 0.04, 0.6)
	_seq.append([0.4, _fb_smoke.bind(at, r)])


func _fb_smoke(at: Vector3, r: float) -> void:
	if main == null or main.fx == null:
		return
	for i in 14:
		var o := Vector3(randf_range(-0.5, 0.5) * r, randf_range(0.0, 0.8) * r, -0.6)
		var v := Vector3(randf_range(-0.8, 0.8), randf_range(1.6, 3.4), 0.0)
		var g := randf_range(0.14, 0.3)
		main.fx.blob(at + o, v, r * randf_range(0.25, 0.4), randf_range(1.8, 2.8), Color(g, g * 0.95, g * 1.05), -0.3, r * randf_range(0.55, 0.8), 0.5)


func _fb_sphere() -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 7
	return sm


func _fb_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	return m


func _fb_mesh(root: Node3D, mesh: Mesh, mat: Material, pos: Vector3, sc: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE * sc
	root.add_child(mi)
	return mi


func _seq_step(delta: float) -> void:
	var i := 0
	while i < _seq.size():
		var s: Array = _seq[i]
		s[0] = float(s[0]) - delta
		if float(s[0]) <= 0.0:
			_seq.remove_at(i)
			(s[1] as Callable).call()
		else:
			i += 1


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
	Kit.Art.dress(self, -60.0, 1200.0, "launch", 1.0)
