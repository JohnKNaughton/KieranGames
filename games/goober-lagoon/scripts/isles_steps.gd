extends RefCounted
## Checks for the small islands' mini-activities (isles_fun.gd). Driven by
## side_steps.gd through
##   await preload("res://scripts/isles_steps.gd").run(T)

const Fun = preload("res://scripts/isles_fun.gd")
const Story = preload("res://scripts/story.gd")

const EXPECT := {
	"Pebble Pile": "skip", "Twin Teeth": "tide", "Snapjack Shoal": "hermits", "Lonely Palm": "palm",
	"Bottle Beach": "bottles", "Tollbooth Isle": "permit", "Mushroom Atoll": "choir", "Kelpie Cove": "potion",
	"Bellbuoy Rock": "fish", "Lantern Rock": "lanterns", "Old Watchtower": "signal", "Whale Bones": "ghost",
	"Cactus Key": "castle", "Painter's Perch": "pose", "Giant's Bathtub": "ducklings", "Scarecrow Isle": "crows",
	"Mizzen's Market": "cups", "Stormwatch Spire": "statue", "Frostbite Islet": "yeti",
}


static func _fun(T, nm: String):
	for e in T.world.isle_nodes:
		if str(e[0]) == nm:
			return (e[1] as Node3D).get_node_or_null("Fun")
	return null


static func _go(T, f, key: String) -> void:
	var s = f.spots.get(key)
	if s:
		T.tp((s as Node3D).global_position + Vector3(0, 0.6, 0.0))
		await T.frames(2)


static func _use(T, f, key: String, ans: Array = []) -> bool:
	var s = f.spots.get(key)
	if s == null:
		return false
	await _go(T, f, key)
	return await T.talk(s, ans)


static func run(T) -> void:
	# --- every generic small island has its own activity
	var missing: Array = []
	for nm in EXPECT:
		var f = _fun(T, nm)
		if f == null or f.activity() != EXPECT[nm]:
			missing.append(nm)
	T.check("isles: every small island has its own activity (%d)" % EXPECT.size(), missing.is_empty(), str(missing))
	T.check("isles: activities are all different", EXPECT.values().size() == _uniq(EXPECT.values()))
	if not missing.is_empty():
		return
	T.player.invuln = 999.0
	await _skip(T)
	await _castle(T)
	await _tide(T)
	await _hermits(T)
	await _palm(T)
	await _bottles(T)
	await _permit(T)
	await _choir(T)
	await _potion(T)
	await _fish(T)
	await _lanterns(T)
	await _signal(T)
	await _ghost(T)
	await _pose(T)
	await _ducks(T)
	await _crows(T)
	await _cups(T)
	await _statue(T)
	await _yeti(T)
	for q in ["hermits", "bottlepost", "permit", "potion", "ducklings"]:
		T.check("isles: journal row '%s' shows as done" % q, Story.side_quests().any(func(x): return x["id"] == q and x["state"] == "done"))
	for h in ["skimmer", "bucket_hat", "beret", "duck_hat"]:
		T.check("isles: hat '%s' owned and buildable" % h, Game.flag("cos_" + h) and Story.COSMETICS.has(h) and _hat_builds(h))
	Game.flags["cosmetic_worn"] = ""
	Story.refresh_hat()
	await T.idle()


static func _uniq(a: Array) -> int:
	var d := {}
	for x in a:
		d[x] = true
	return d.size()


static func _hat_builds(h: String) -> bool:
	var n := Node3D.new()
	load("res://scripts/side_cosmetics.gd").build(n, h)
	var ok := n.get_child_count() > 0
	n.free()
	return ok


# ---------------------------------------------------------------- Pebble Pile
static func _skip(T) -> void:
	var f = _fun(T, "Pebble Pile")
	T.check("skip: skip count rises with aim x timing", Fun.skip_count(0.0, 1.0) == 0 and Fun.skip_count(0.5, 0.5) < Fun.skip_count(1.0, 1.0) and Fun.skip_count(1.0, 1.0) >= Fun.SKIP_HAT and Fun.skip_count(0.4, 0.4) <= Fun.SKIP_RECORD)
	var g0: int = Game.glass
	await _go(T, f, "skip")
	f.spots["skip"].interact()
	await T.frames(3)
	T.check("skip: starts in the aim phase, Wren held still", str(f.st["phase"]) == "aim" and Game.lock_count > 0 and (f.bits["arrow"] as Node3D).visible)
	await T.wait(0.3)
	var a1: float = f.st["aim"]
	await T.wait(0.3)
	T.check("skip: the aim arrow sweeps", absf(float(f.st["aim"]) - a1) > 0.01)
	f.st["aim"] = 0.0
	f.skip_press()
	T.check("skip: power phase shows a meter", str(f.st["phase"]) == "power" and (f.bits["meter"] as Label3D).visible)
	f.st["pow"] = 0.85
	f.skip_press()
	var ok: bool = await T._wait_for(func(): return str(f.st["phase"]) == "" and not T.hud.dialog_active, 25.0)
	await T.idle()
	T.check("skip: a perfect throw beats Mo's record and wins the hat", ok and int(f.st["last"]) >= Fun.SKIP_HAT and Game.flag("if_skip_won") and Game.flag("cos_skimmer") and Game.glass >= g0 + 40, "last=%s glass %d->%d" % [f.st.get("last"), g0, Game.glass])
	# a wild throw hits the rocks
	f.spots["skip"].interact()
	await T.frames(2)
	f.st["aim"] = 0.9
	f.skip_press()
	f.st["pow"] = 0.85
	f.skip_press()
	await T._wait_for(func(): return str(f.st["phase"]) == "" and not T.hud.dialog_active, 15.0)
	await T.idle()
	T.check("skip: off-lane throws hit a rock (0 skips), lock released", int(f.st["last"]) == 0 and Game.lock_count == 0)


# ---------------------------------------------------------------- Cactus Key
static func _castle(T) -> void:
	var f = _fun(T, "Cactus Key")
	T.check("castle: three crab judges with score cards", f.bits.has("card0") and f.bits.has("card2") and f.spots.has("judge1"))
	T.check("castle: plain picks lose, listening to the judges wins", Fun.castle_total([0, 0, 0, 0, 0]) <= Fun.RIVAL_CASTLE and Fun.castle_total([0, 0, 0, 0, 1]) > Fun.RIVAL_CASTLE, "%d / %d" % [Fun.castle_total([0, 0, 0, 0, 0]), Fun.castle_total([0, 0, 0, 0, 1])])
	await _use(T, f, "build", [3, 2, 2, 2, 2])
	T.check("castle: a wobbly heap scores low, built and judged", (f.bits["castle"] as Node3D).get_child_count() > 0 and int(str((f.bits["card0"] as Label3D).text)) > 0 and not Game.flag("if_castle_won"))
	var g0: int = Game.glass
	await _use(T, f, "build", [0, 0, 0, 0, 0, 1])
	T.check("castle: rebuild + a winning castle -> prize and bucket hat", Game.flag("if_castle_won") and Game.flag("cos_bucket_hat") and Game.glass >= g0 + 35, "best=%s" % Game.flags.get("if_castle_best"))


# ---------------------------------------------------------------- Twin Teeth
static func _tide(T) -> void:
	var f = _fun(T, "Twin Teeth")
	T.check("tide: low tide at dawn and dusk only", Fun.low_tide(6.0) and Fun.low_tide(18.0) and not Fun.low_tide(12.0) and not Fun.low_tide(0.5))
	var m = Game.main
	m.time_of_day = 12.0
	await T.frames(3)
	var shut: bool = not (f.bits["wall"] as CollisionShape3D).disabled
	var tom = f.npcs["tom"]
	var had_chest: bool = Game.flag("if_tide_chest")   # (story_test may have opened every chest)
	Game.flags.erase("if_tide_chest")
	T.tp(tom.global_position + Vector3(0, 0.3, 1.5))
	await T.talk(tom, [0])
	if had_chest:
		Game.set_flag("if_tide_chest")
	await T.frames(3)
	T.check("tide: high tide seals the cave; napping with Old Tom brings low tide and opens it", shut and Fun.low_tide(float(m.time_of_day)) and (f.bits["wall"] as CollisionShape3D).disabled, "t=%.1f" % float(m.time_of_day))
	m.time_of_day = 11.0
	await T.frames(2)


# ---------------------------------------------------------------- Snapjack Shoal
static func _hermits(T) -> void:
	var f = _fun(T, "Snapjack Shoal")
	await _use(T, f, "shell0")
	await _use(T, f, "hermit2")
	T.check("hermits: a wrong-size shell is refused", not Game.flag("if_hermit_2") and int(f.st["carry"]) == 0 and Game.flag("sq_hermits"))
	for k in 3:
		await _use(T, f, "shell%d" % k)
		await _use(T, f, "hermit%d" % k)
	T.check("hermits: all three housed", f.hermits_housed() == 3 and (f.bits["hshell1"] as Node3D).visible)
	var g0: int = Game.glass
	var sh = f.npcs["shelly"]
	T.tp(sh.global_position + Vector3(0, 0.3, 1.5))
	await T.talk(sh)
	T.check("hermits: Shelly pays commission, quest done", Game.flag("sq_hermits_done") and Game.glass >= g0 + 40)


# ---------------------------------------------------------------- Lonely Palm
static func _palm(T) -> void:
	var f = _fun(T, "Lonely Palm")
	for k in 3:
		await _use(T, f, "shake")
		await T.wait(0.7)
		await _use(T, f, "mound%d" % k)
	await _use(T, f, "palm")
	T.check("palm: three coconuts planted, the palm is happy", f.palms_planted() == 3 and Game.flag("if_palm_done") and (f.bits["sap2"] as Node3D).visible)


# ---------------------------------------------------------------- Bottle Post
static func _bottles(T) -> void:
	var chain: Array = Fun.BOTTLE_CHAIN
	var f0 = _fun(T, chain[1])
	await T.frames(2)
	T.check("bottles: later bottles wait their turn", not (f0.bits["bottle"] as Node3D).visible and f0.spots["bottle"].can_interact() == false)
	for k in chain.size():
		var f = _fun(T, chain[k])
		await T.frames(2)
		await _use(T, f, "bottle")
	var fb = _fun(T, "Bottle Beach")
	T.check("bottles: four bottles read, island to island", int(Game.flags.get("if_bottle", 0)) == 4 and Game.flag("sq_bottlepost"))
	await _use(T, fb, "dig")
	T.check("bottles: digging by the X finds Cap'n Corky's chest", Game.flag("if_bottle_dug") and Game.flag("sq_bottlepost_done") and T.collect(fb, func(x): return "on_open" in x or ("id" in x and str(x.id) == "if_corky_chest")).size() > 0)


# ---------------------------------------------------------------- Tollbooth Isle
static func _permit(T) -> void:
	var f = _fun(T, "Tollbooth Isle")
	await _use(T, f, "bench")
	T.check("permit: the bench wants a permit", Game.flag("sq_permit") and not Game.flag("sq_permit_done"))
	for who in ["bertie", "brenda"]:
		var n = f.npcs[who]
		T.tp(n.global_position + Vector3(0, 0.3, 1.5))
		await T.talk(n)
	T.check("permit: both clerks wait for each other", not Game.flag("if_stamp_1") and not Game.flag("if_stamp_2"))
	await _use(T, f, "box")
	for who in ["bertie", "brenda"]:
		var n = f.npcs[who]
		T.tp(n.global_position + Vector3(0, 0.3, 1.5))
		await T.talk(n)
	await _use(T, f, "bench")
	T.check("permit: the suggestion box breaks the loop; a legal sit", Game.flag("if_stamp_1") and Game.flag("if_stamp_2") and Game.flag("sq_permit_done"))


# ---------------------------------------------------------------- Mushroom Atoll
static func _choir(T) -> void:
	var f = _fun(T, "Mushroom Atoll")
	var pad: Node3D = f.bits["pad2"]
	T.tp(pad.global_position + Vector3(0, 1.3, 0))
	await T.wait(0.5)
	T.check("choir: standing on a toadstool rings it", int(f.st["on"]) == 2 or (f.st["seq"] as Array).has(2), "on=%s y=%.2f pad=%.2f" % [f.st["on"], T.player.global_position.y, pad.global_position.y])
	T.tp(pad.global_position + Vector3(4, 1.0, 4))
	await T.frames(4)
	f.step_pad(1)
	for k in Fun.SONG:
		f.step_pad(int(k))
	await T.wait(1.2)
	await T.idle()
	T.check("choir: Grandma's song, hopped in order, pays out", Game.flag("if_choir_done"))


# ---------------------------------------------------------------- Kelpie Cove
static func _potion(T) -> void:
	var f = _fun(T, "Kelpie Cove")
	await _use(T, f, "cauldron")
	T.check("potion: the cauldron starts the quest", Game.flag("sq_potion"))
	for k in 3:
		await _use(T, f, "ing%d" % k)
	var ok_wrong: bool = not f.add_ingredient(2) and not (f.st["got"] as Array)[0] and (f.bits["ing0"] as Node3D).visible
	T.check("potion: out-of-rhyme order fizzles and resets", ok_wrong)
	for k in 3:
		await _use(T, f, "ing%d" % k)
	await _use(T, f, "cauldron", [0, 0, 0])
	T.check("potion: snail, star, kelp brews the Potion of Mild Fizz", Game.flag("sq_potion_done"))


# ---------------------------------------------------------------- Bellbuoy Rock
static func _fish(T) -> void:
	var f = _fun(T, "Bellbuoy Rock")
	await _go(T, f, "fish")
	f.spots["fish"].interact()
	await T.frames(3)
	T.check("fish: derby starts (float out, score shown)", str(f.st["phase"]) == "wait" and (f.bits["bob"] as Node3D).visible)
	f.st["phase"] = "bite"
	f.st["win_t"] = 0.8
	await T.wait(1.2)
	T.check("fish: a missed bite gets away", str(f.st["phase"]) == "wait" and int(f.st["me"]) == 0)
	for k in 3:
		f.fish_hook()
	await T.idle()
	T.check("fish: three fish beat Squawkins", Game.flag("if_fish_won") and Game.lock_count == 0 and str(f.st["phase"]) == "")


# ---------------------------------------------------------------- Lantern Rock
static func _lanterns(T) -> void:
	var f = _fun(T, "Lantern Rock")
	f.light_lantern(0)
	f.st["lit"][0] = 0.05
	await T.wait(0.3)
	T.check("lanterns: a lantern burns out", float(f.st["lit"][0]) <= 0.0 and not (f.bits["flame0"] as Node3D).visible)
	for k in 4:
		await _use(T, f, "lantern%d" % k)
	await T.wait(2.0)
	await T.idle()
	T.check("lanterns: all four burning wakes the wisp", Game.flag("if_lantern_done"))


# ---------------------------------------------------------------- Old Watchtower
static func _signal(T) -> void:
	var f = _fun(T, "Old Watchtower")
	var ship: Node3D = f.bits["ship"]
	var p0 := ship.global_position
	await T.wait(0.5)
	T.check("signal: the ship sails round", ship.global_position.distance_to(p0) > 0.05)
	for k in 3:
		var n := 0
		while int(f.st["have"][k]) != int(f.st["want"][k]) and n < 5:
			await _use(T, f, "pole%d" % k)
			n += 1
	var len_ = f.npcs["lenny"]
	T.tp(len_.global_position + Vector3(0, 0.3, 1.5))
	await T.talk(len_)
	T.check("signal: matching flags gets a hello (and pudding)", f.flags_match() and Game.flag("if_signal_done"))


# ---------------------------------------------------------------- Whale Bones
static func _ghost(T) -> void:
	var f = _fun(T, "Whale Bones")
	var gh = f.npcs["marrow"]
	T.tp(gh.global_position + Vector3(0, 0.3, 1.5))
	await T.talk(gh, [0, 0])
	T.check("ghost: a wrong answer starts over", not Game.flag("if_marrow_solved"))
	await T.talk(gh, [0, 1, 2])
	T.check("ghost: three right answers reveal the X", Game.flag("if_marrow_solved") and (f.bits["x"] as Node3D).visible)
	await _use(T, f, "dig")
	T.check("ghost: digging finds Captain Marrow's chest", Game.flag("if_marrow_dug") and T.collect(f, func(x): return "id" in x and str(x.id) == "if_marrow_chest").size() == 1)


# ---------------------------------------------------------------- Painter's Perch
static func _pose(T) -> void:
	var f = _fun(T, "Painter's Perch")
	await _use(T, f, "pose")
	await T._wait_for(func(): return str(f.st["phase"]) == "pose", 3.0)
	T.tp(T.player.global_position + Vector3(2.0, 0, 0))
	await T.frames(3)
	await T.idle()
	T.check("pose: moving spoils the portrait", str(f.st["phase"]) == "" and not Game.flag("if_pose_done"))
	await _use(T, f, "pose")
	await T._wait_for(func(): return str(f.st["phase"]) == "pose", 3.0)
	var pose_p0: Vector3 = T.player.global_position
	var ok: bool = await T._wait_for(func(): return str(f.st["phase"]) == "", Fun.POSE_TIME + 3.0)
	var pose_why := "ok=%s pt=%.2f moved=%.2f ts=%.2f state=%s" % [ok, float(f.st.get("pt", -1.0)), T.player.global_position.distance_to(pose_p0), Engine.time_scale, T.player.state]
	await T.idle()
	T.check("pose: eight still seconds earns the beret", ok and Game.flag("if_pose_done") and Game.flag("cos_beret"), pose_why)


# ---------------------------------------------------------------- Giant's Bathtub
static func _ducks(T) -> void:
	var f = _fun(T, "Giant's Bathtub")
	await _use(T, f, "duckling0")
	await T.wait(0.6)
	var dn: Node3D = f.bits["duckling0"]
	T.check("ducks: a duckling follows Wren", (f.st["follow"] as Array).has(0) and dn.global_position.distance_to(T.player.global_position) < 3.0)
	for k in [1, 2, 3]:
		await _use(T, f, "duckling%d" % k)
	T.tp(f.isle.global_position + Vector3(0, 3.0, 6.0))
	await T._wait_for(func(): return f.ducklings_home() == 4, 4.0)
	await T.wait(0.5)
	await T.idle()
	T.check("ducks: all four home, The Duck's hat", f.ducklings_home() == 4 and Game.flag("sq_ducklings_done") and Game.flag("cos_duck_hat"))


# ---------------------------------------------------------------- Scarecrow Isle
static func _crows(T) -> void:
	var f = _fun(T, "Scarecrow Isle")
	await _use(T, f, "bell")
	await T.wait(2.0)
	T.check("crows: ringing the bell brings crows down", str(f.st["phase"]) == "on" and (f.st["crows"] as Array).size() >= 1)
	var g0: int = Game.glass
	var n := 0
	while str(f.st["phase"]) == "on" and n < 200:
		var cs: Array = f.st["crows"]
		if not cs.is_empty():
			T.tp((cs[0] as Node3D).global_position + Vector3(0, 0.5, 0.5))
		await T.wait(0.2)
		n += 1
	await T.idle()
	T.check("crows: running at them scares %d in time" % Fun.CROW_GOAL, Game.flag("if_crow_won") and Game.glass >= g0 + 30, "scared=%s" % f.st.get("scared"))


# ---------------------------------------------------------------- Mizzen's Market
static func _cups(T) -> void:
	var f = _fun(T, "Mizzen's Market")
	await _use(T, f, "cups", [0, 0])
	T.check("cups: a round plays out (shuffle, guess)", Game.lock_count == 0 and int(f.st["streak"]) <= 1)
	f.st["streak"] = 0
	for k in 3:
		await f.cups_guess(1, 1)
	await T.idle()
	T.check("cups: three in a row wins the jackpot", Game.flag("if_cups_won") and int(f.st["streak"]) == 0)


# ---------------------------------------------------------------- Stormwatch Spire
static func _statue(T) -> void:
	var f = _fun(T, "Stormwatch Spire")
	var n := 0
	while not f.statue_right() and n < 9:
		await _use(T, f, "turn")
		await T.wait(0.6)
		n += 1
	var stat: Node3D = f.bits["statue"]
	var arm := stat.global_basis.z
	var hub: Vector3 = Game.cell_center(2, 2) - stat.global_position
	T.check("statue: turned to point at Windmere", f.statue_right() and Vector2(arm.x, arm.z).normalized().dot(Vector2(hub.x, hub.z).normalized()) > 0.85)
	await _use(T, f, "dig")
	T.check("statue: digging where it points finds a chest", Game.flag("if_statue_dug"))


# ---------------------------------------------------------------- Frostbite Islet
static func _yeti(T) -> void:
	var f = _fun(T, "Frostbite Islet")
	var yo = f.npcs["yolanda"]
	for rnd in 3:
		T.tp(yo.global_position + Vector3(0, 0.3, 1.5))
		await T.talk(yo)
		var k: int = f.st["hide"]
		T.check("yeti: round %d, footprints lead to her drift" % (rnd + 1), k >= 0 and (f.bits["prints"] as Node3D).get_child_count() > 3 and not yo.visible)
		await _use(T, f, "drift%d" % ((k + 1) % 3))
		T.check("yeti: round %d, wrong drift is just snow" % (rnd + 1), int(f.st["hide"]) == k)
		await _use(T, f, "drift%d" % k)
		await T.wait(3.2)
	T.check("yeti: found three times", Game.flag("if_yeti_done") and yo.visible)
