extends "res://scripts/bs_mission.gd"
## BIOSLOP PLAYGROUND course (PLAYGROUND): a test level showing every platforming toy in
## bs_play.gd, left to right. Played standalone by scenes/bs_playground.tscn and by the
## bs_steps_play tests. Not one of the 6 missions (start it with PlayCourse.start()).
## Sections (x): springs + goo -10..32 | mushrooms 32..50 | movers / tipper / crumblers
##   over a goo-net pit 52..88 | conveyor + updraft + gusts 88..122 | swing bars over a
##   goo-net pit 122..146 | climb tower + zip line 146..192 | split route 192..236
##   | shaft climb 236..252 | roof run 252..300

const Play = preload("res://scripts/bs_play.gd")

var st: Dictionary
var toys := {}                 # name -> node (tests and the shot tour use these)


func _init() -> void:
	title = "PLAYGROUND"
	subtitle = "bounce, swing, zip and climb"
	music = "m3"
	length = 300.0
	spawn = Vector3(3.0, 0.3, 0)
	biome = "beach"


## Start a run on this course instead of a numbered mission (bs_main has no hook for a
## custom mission script, so this mirrors bs_main._load_mission).
static func start(main: Node, party: Array, difficulty: String = "easy") -> Node:
	main.start_run(party, difficulty, 0)
	main._teardown_mission()
	var ms = load("res://scripts/bs_play_course.gd").new()
	ms.name = "Mission"
	ms.main = main
	main.mission = ms
	main.mission_idx = 0
	main.world.add_child(ms)
	main.state = "building"
	main._steps = ms.build_steps()
	main._step_i = 0
	if main.hud != null and main.hud.has_method("mission_card"):
		main.hud.mission_card(0, ms.title, ms.subtitle)
	return ms


func build_steps() -> Array:
	st = Kit.style(biome)
	return [
		func(): Kit.env(self, st),
		func(): Kit.backdrop(self, st, -40.0, 340.0, "hills"),
		_ground,
		_springs,
		_mushrooms,
		_movers,
		_air,
		_swings,
		_climb,
		_split,
		_shaft,
		_events,
		func(): Kit.finish(self),
	]


func _sign(text: String, x: float, y: float) -> void:
	Kit.label(self, text, x, y, -2.6, Color("ffd23f"))


func _ground() -> void:
	Kit.ground(self, -20.0, 52.0, 0.0, st)
	Kit.ground(self, 52.0, 88.0, -3.5, st)      # pit floor (under a goo net)
	Kit.ground(self, 88.0, 122.0, 0.0, st)
	Kit.ground(self, 122.0, 143.0, -3.5, st)    # pit floor (under a goo net)
	Kit.ground(self, 143.0, 250.0, 0.0, st)
	Kit.ground(self, 250.0, 320.0, 14.0, st, 20.0)
	for x in [2.0, 31.5, 112.5, 160.0, 214.0]:
		Kit.prop(self, "palm", x, 0.0, -3.2, 1.1)
	Kit.prop(self, "rock", 46.0, 0.0, -2.6)
	Kit.prop(self, "sign_post", 7.0, 0.0, -1.6)
	_sign("BIOSLOP PLAYGROUND", 6.0, 7.0)


func _springs() -> void:
	toys["spring"] = Play.spring(self, 12.0, 0.0, 7.0, st)
	Kit.platform(self, 13.5, 6.5, 4.0, st)
	Kit.crate(self, 15.5, 6.5, "heavy")
	toys["goo"] = Play.bounce_goo(self, 21.0, 30.0, 0.35, st, 3.5)
	_sign("PRESS ✕ ON THE GOO!", 25.5, 9.5)
	Play.secret(self, 26.0, 5.6, st, "gem")       # only a super bounce reaches it
	Play.spring(self, 36.0, 0.0, 4.0, st, 25.0)   # a tilted spring toward the mushrooms


func _mushrooms() -> void:
	toys["mushroom"] = Play.mushroom(self, 40.0, 0.0, st, 5.5, 2.6, 1.8)
	Play.mushroom(self, 45.0, 0.0, st, 6.5, 2.2, 2.6)
	Kit.platform(self, 47.5, 7.0, 4.0, st)
	Kit.crate(self, 49.5, 7.0, "spread")


func _movers() -> void:
	toys["net1"] = Play.bounce_goo(self, 52.3, 87.7, -3.15, st, 6.0)
	toys["slider"] = Play.slider(self, 53.0, 0.0, 3.5, st, 5.0, 4.0)
	toys["riser"] = Play.riser(self, 63.5, 0.0, 3.0, st, 4.0, 4.0, 0.5)
	toys["tipper"] = Play.tipper(self, 68.5, 4.0, 5.0, st)
	toys["crumbler"] = Play.crumbler(self, 75.5, 3.0, 2.6, st)
	Play.crumbler(self, 79.6, 3.0, 2.6, st)
	Play.crumbler(self, 83.7, 3.0, 2.6, st)
	# a looping mover for the challenge route above
	Play.mover_platform(self, 58.0, 8.5, 2.6, st, [Vector2(6, 0), Vector2(6, 3), Vector2(0, 3)], 8.0, 0.0, true)
	Play.secret(self, 72.0, 12.0, st, "laser")
	_sign("RIDE! TIP! CRUMBLE!", 70.0, 11.0)


func _air() -> void:
	toys["conveyor"] = Play.conveyor(self, 90.0, 0.4, 7.0, st, 4.0)
	toys["updraft"] = Play.updraft(self, 99.0, 0.0, 3.0, 9.5, st, 60.0)
	Kit.platform(self, 102.5, 9.0, 4.5, st)
	Kit.crate(self, 104.5, 9.0, "rocket")
	toys["gust"] = Play.wind(self, Rect2(108.0, 0.0, 12.0, 6.0), Vector2(-3.0, 0.0), st, 2.0)
	Kit.dummy(self, 116.0, 0.0, {"hp": 2})
	_sign("WHOOSH", 110.0, 8.0)


func _swings() -> void:
	toys["net2"] = Play.bounce_goo(self, 122.3, 142.7, -3.15, st, 6.0)
	toys["swing"] = Play.swing_bar(self, 124.8, 8.4, 4.0, st)
	Play.swing_bar(self, 131.0, 9.2, 4.0, st)
	toys["bar"] = Play.swing_bar(self, 137.5, 5.6, 0.0, st, -3.15)
	_sign("SWING!", 134.0, 12.5)


func _climb() -> void:
	var tw := Play.tower(self, 150.0, 0.0, 12.0, st, -1)
	toys["chain"] = tw[1]
	toys["zip"] = Play.zipline(self, Vector2(154.6, 13.8), Vector2(186.0, 3.6), st, 0.0)
	for x in [162.0, 168.0, 174.0, 180.0]:
		Kit.dummy(self, x, 0.0, {"hp": 1})
	_sign("CLIMB + ZIP!", 160.0, 16.0)


func _split():
	Play.split_route(self, 194.0, 232.0, 0.0, 6.0, st, "movers")
	for x in [204.0, 214.0, 224.0]:
		Kit.crate(self, x, 0.0)
	Kit.platform(self, 212.8, 8.6, 2.4, st)
	Kit.crate(self, 214.0, 8.6, "flame")
	_sign("HIGH ROAD / LOW ROAD", 213.0, 11.5)


func _shaft() -> void:
	Play.shaft(self, 240.0, 0.0, 14.0, 6.0, st)
	Kit.ground(self, 246.0, 250.0, 14.0, st, 0.5)
	toys["roof_goo"] = Play.bounce_goo(self, 258.0, 266.0, 14.35, st, 4.0)
	Play.crumbler(self, 270.0, 17.0, 2.6, st)
	Play.mushroom(self, 278.0, 14.0, st, 5.0)
	_sign("YOU DID IT!", 290.0, 20.0)


func _events() -> void:
	events.append({"x": 70.0, "type": "checkpoint"})
	events.append({"x": 140.0, "type": "checkpoint"})
	events.append({"x": 200.0, "type": "checkpoint"})
	events.append({"x": 30.0, "type": "say", "who": "COACH", "text": "Bounce on the goo! Press jump as you land for a SUPER bounce!"})
	events.append({"x": 140.0, "type": "say", "who": "COACH", "text": "Jump into a bar to grab it. Lean to pump, jump to fling!"})
