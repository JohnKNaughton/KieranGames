extends Node3D
## Gullhaven, Wren's home island (bottom-left square). Fishing village,
## training yard, lighthouse mesa, windmill secret, dock, and the tutorial
## story that ends with Rook being carried off by the Gloamwing.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Enemies = preload("res://scripts/enemies.gd")
const NPCScript = preload("res://scripts/npc.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit

const G := 2.2
const SAND := Color("f2dc9b")
const GRASS := Color("54a83c")
const GRASS2 := Color("46963a")
const CLIFF := Color("b9a98f")
const CLIFF2 := Color("9c8b74")
const WOOD := Color("a8743f")
const DARKWOOD := Color("6b4423")
const CREAM := Color("f7efdc")

var oona
var marlo
var gus
var pim
var nettie
var rook
var dummies_hit := {}
var targets_hit := 0
var crates_left := 6
var racing := false
var race_t := 0.0
var blades: Node3D
var bird: Node3D
var bird_wings: Array = []
var cine_follow := false
var abducting := false        # a Gloamwing cutscene is running
var boarded_hint := false
var sail_inside := false      # Wren has been aboard inside Gullhaven's waters (so leaving them counts)
const SAIL_AWAY_R := 100.0      # sail this far from Gullhaven's centre (boat moors at 83) before Rook is taken -> the plot advances


func _ready() -> void:
	position = Game.cell_center(0, 4)
	Game.island_names[Vector2i(0, 4)] = "Gullhaven"
	Game.add_island_spot("Gullhaven", position, 160.0)
	Game.island_kinds[Vector2i(0, 4)] = "home"
	_terrain()
	_village()
	_training_yard()
	_lighthouse()
	_windmill()
	_dock()
	_rook_stash()
	_npcs()
	_hat_stand()
	add_child(preload("res://scripts/house_decor.gd").new())   # photo agent: walk-in house + Decorate mode
	_spawn_home_cat()
	# Pell's Pump Shed (NE grass): the optional Spout water pack (waterpack.gd)
	preload("res://scripts/waterpack.gd").build(self, Vector3(30, G, -30), -45.0)
	# Barnaby's WW1 Airstrip & Biplane (unused SE shore & pier): optional 3D flight!
	load("res://scripts/sky_biplane.gd").build_gullhaven_airstrip(self)
	# Mackerel Express Ghibli Seaplane & Chef Toro's Cove (SW shore pier): ocean takeoff, sushi & Hellfire missiles!
	load("res://scripts/ghibli_seaplane.gd").build_gullhaven_cove(self)
	for p in [Vector3(-48, 1.4, -14), Vector3(-51, 1.4, 4), Vector3(-46, 1.4, 22)]:
		Enemies.crab(self, p)
	_restore()


## Side quest "whiskers": Nettie's cat stowed away on a fishing boat and was
## spotted on top of the Old Aqueduct (side_content.gd places her there).
func _whiskers_talk() -> void:
	var Story = load("res://scripts/story.gd")
	if Game.flag("side_cat_found"):
		await Game.say([
			["Nettie", "WHISKERS! You found her! On an AQUEDUCT? She can't even climb the stairs here!"],
			["Whiskers", "Mrrp. (She looks extremely pleased with herself.)"],
			["Nettie", "Here. Courier's thanks. And this. She chewed it, so it's hers, but she wants you to have it."],
		])
		Game.add_glass(40)
		await Story.give_cosmetic("cat_ears")
		Story.finish_quest("whiskers")
		nettie.important = false
		_spawn_home_cat()
		return
	if Game.flag("sq_whiskers"):
		Game.say([["Nettie", "Whiskers was last seen on the Old Aqueduct, far west. Right at the top. She's a cat. Of course she's at the top."]])
		return
	await Game.say([
		["Nettie", "Wren! Have you seen Whiskers? My cat? She stowed away on a fishing boat three days ago."],
		["Nettie", "A fisherman says she jumped off at the Old Aqueduct, way out west. And climbed it. Please bring her home."],
	])
	Story.start_quest("whiskers")
	nettie.important = true


var home_cat: Node3D


func _spawn_home_cat() -> void:
	if home_cat or not Game.flag("sq_whiskers_done"):
		return
	home_cat = load("res://scripts/side_content.gd").cat_model()
	home_cat.position = nettie.position + Vector3(1.2, 0, 0.4)
	add_child(home_cat)


## Wren's hat stand by her front door: swap the hats won in side quests.
func _hat_stand() -> void:
	var at := Vector3(-9.5, G, 21.0)
	Toon.cyl(self, 0.06, 0.08, 1.6, DARKWOOD, at + Vector3(0, 0.8, 0))
	Toon.cyl(self, 0.35, 0.4, 0.08, DARKWOOD, at + Vector3(0, 0.04, 0))
	for k in 3:
		Toon.cyl(self, 0.03, 0.03, 0.4, DARKWOOD, at + Vector3(cos(k * 2.1) * 0.15, 1.5, sin(k * 2.1) * 0.15), Vector3(cos(k * 2.1) * 40.0, 0, sin(k * 2.1) * 40.0), false)
	var spot = load("res://scripts/side_content.gd").Spot.new()
	spot.prompt = "Hat stand"
	spot.interact_radius = 2.2
	spot.on_use = _use_hat_stand
	spot.position = at
	add_child(spot)


func _use_hat_stand() -> void:
	var Story = load("res://scripts/story.gd")
	var owned: Array = Story.cosmetics_owned()
	if owned.is_empty():
		Game.say([["Hat stand", "Grandpa's old hat stand. No hats on it yet. Win some out at sea!"]])
		return
	var opts: Array = []
	for id in owned:
		opts.append(str(Story.COSMETICS[id][0]))
	opts.append("No hat")
	var r: int = await Game.ask("Hat stand", "Which hat?", opts)
	Game.flags["cosmetic_worn"] = str(owned[r]) if r >= 0 and r < owned.size() else ""
	Game.request_save()
	Story.refresh_hat()


## Continue/load: put the tutorial back the way the saved flags say it was.
func _restore() -> void:
	oona.important = not Game.flag("got_telescope")
	marlo.important = Game.flag("got_telescope") and not Game.has("sword")
	gus.important = Game.flag("dummies_done") and not Game.flag("talked_gus") and not Game.flag("rook_taken")
	if Game.flag("dummies_done"):
		dummies_hit = {0: true, 1: true, 2: true}
	if Game.flag("rook_taken"):
		targets_hit = 3
		oona.position = Vector3(55, 1.0, 8.5)
		if rook:
			rook.queue_free()
			rook = null
	elif Game.objective.begins_with("Shoot the 3 targets"):
		# the targets aren't saved (they stand back up): the count starts again
		Game.objective = "Shoot the 3 targets in the sea, north of the lighthouse (0/3)"


func spawn_point() -> Vector3:
	return to_global(Vector3(-6, G + 0.3, 13))


func boat_point() -> Vector3:
	return to_global(Vector3(83, 0, -0.5))


# ====================================================================== build

func _terrain() -> void:
	Toon.land(self, 66, 58, -5.0, 1.0, SAND)
	Toon.land(self, 54, 50, 1.0, G, GRASS)
	for i in 26:
		var a := i * TAU / 26.0 + 0.1
		if absf(wrapf(a, -PI, PI)) < 0.25:
			continue   # keep the dock clear (east)
		if absf(wrapf(a - deg_to_rad(48.0), -PI, PI)) < 0.38:
			continue   # keep Barnaby's SE airstrip clear!
		if absf(wrapf(a - deg_to_rad(142.0), -PI, PI)) < 0.34:
			continue   # keep Chef Toro's SW Seaplane Cove clear!
		var r := randf_range(52.0, 56.5)
		if i % 3 == 0:
			Toon.palm(self, Vector3(cos(a) * r, 1.0, sin(a) * r), randf_range(5.0, 7.5), randf_range(5, 20))
		elif i % 3 == 1:
			Toon.rock(self, Vector3(cos(a) * (r + 2.0), 0.5, sin(a) * (r + 2.0)), randf_range(1.2, 2.6), Color("8d8a99"))
	for p in [Vector3(-30, G, -24), Vector3(30, G, -6), Vector3(14, G, 44), Vector3(-40, G, 30), Vector3(-10, G, 40)]:
		Toon.palm(self, p, randf_range(5.0, 7.0), randf_range(5, 15))
	# (readability pass: the 18 random green cone "shrubs" that dotted the lawn are gone: pure noise)
	for p in [Vector3(-5, G, 6), Vector3(10, G, 4), Vector3(-20, G, -2), Vector3(30, G, 24), Vector3(-12, G, 36)]:
		PropsScript.drop(to_global(p + Vector3(0, 0.3, 0)), "glass")


func _village() -> void:
	Toon.house(self, Vector3(-13, G, 25), 7, 6, 4, CREAM, Color("3f6fd9"))
	Toon.sign_label(self, "Wren's House", Vector3(-13, G + 7.2, 25), 40)
	Toon.house(self, Vector3(6, G, 31), 6, 5, 3.6, Color("f2e1c4"), Color("d9483b"))
	Toon.house(self, Vector3(-29, G, 15), 6, 6, 3.6, CREAM, Color("4fa83d"), 90)
	Toon.house(self, Vector3(-25, G, 34), 5, 5, 3.4, Color("f6d9b8"), Color("f28a1e"))
	# drying nets
	for x in [-21.0, -15.0]:
		Toon.cyl(self, 0.1, 0.12, 2.6, DARKWOOD, Vector3(x, G + 1.3, 3))
	Toon.box(self, Vector3(6, 1.6, 0.05), Color("3b5f6b"), Vector3(-18, G + 1.6, 3), Vector3.ZERO, false)
	for i in 6:
		Toon.box(self, Vector3(0.04, 1.6, 0.06), Color("1f3a44"), Vector3(-20.5 + i, G + 1.6, 3.01), Vector3.ZERO, false)
	# pots
	for p in [Vector3(-16.5, G, 21), Vector3(-15.4, G, 21.4), Vector3(2.6, G, 27.5), Vector3(9.4, G, 27.6), Vector3(-25.5, G, 12), Vector3(-25.5, G, 18), Vector3(-21, G, 31)]:
		PropsScript.crate(self, p, "random", true)
	# Pim's pebble stand
	Toon.solid_box(self, Vector3(2.6, 0.9, 1.1), Color("c89b62"), Vector3(2, G + 0.45, 11.5))
	for i in 5:
		Toon.ball(self, 0.14, Color("9a97a6"), Vector3(1.2 + i * 0.4, G + 1.0, 11.5), Vector3(1, 0.7, 1))
	Toon.cyl(self, 0.06, 0.06, 2.4, DARKWOOD, Vector3(0.8, G + 1.2, 11.0))
	Toon.cyl(self, 0.06, 0.06, 2.4, DARKWOOD, Vector3(3.2, G + 1.2, 11.0))
	Toon.box(self, Vector3(2.8, 0.1, 1.4), Color("e0453a"), Vector3(2, G + 2.4, 11.4), Vector3(-10, 0, 0))
	Toon.sign_label(self, "PREMIUM PEBBLES  1◆", Vector3(2, G + 2.9, 11.6), 34, Color("ffd23f"))


func _training_yard() -> void:
	var c := Vector3(20, G, 16)
	for i in 16:
		var a := i * TAU / 16.0
		if i == 8:
			continue   # entrance on the west side
		var p := c + Vector3(cos(a) * 7.0, 0, sin(a) * 7.0)
		Toon.cyl(self, 0.12, 0.14, 1.3, WOOD, p + Vector3(0, 0.65, 0))
	Toon.sign_label(self, "Marlo's Training Yard", c + Vector3(0, 3.2, -7.5), 40)
	var spots := [Vector3(17, G, 13), Vector3(23, G, 13), Vector3(20, G, 19.5)]
	for i in 3:
		var d := Dummy.new()
		d.id = i
		d.callback = _on_dummy
		d.position = spots[i]
		add_child(d)


func _lighthouse() -> void:
	# the mesa
	Toon.solid_box(self, Vector3(22, 10.5, 22), CLIFF, Vector3(0, 6.25, -34))
	Toon.box(self, Vector3(22.3, 0.3, 22.3), GRASS, Vector3(0, 11.4, -34))
	Toon.box(self, Vector3(22.2, 0.5, 22.2), CLIFF2, Vector3(0, 4.0, -34), Vector3.ZERO, false)
	Toon.box(self, Vector3(22.2, 0.5, 22.2), CLIFF2, Vector3(0, 8.0, -34), Vector3.ZERO, false)
	for p in [Vector3(-11, G, -23), Vector3(11, G, -45), Vector3(-11, G, -45), Vector3(-6, G, -22.5)]:
		Toon.rock(self, p, randf_range(2.0, 3.2), Color("8d8a99"))
	# path: ramp, platform, gap, platform, ramp, landing
	Toon.ramp(self, Vector3(13.5, G, -14), Vector3(13.5, 6.0, -24.2), 3.0, WOOD)
	Toon.solid_box(self, Vector3(3.6, 0.6, 3.2), WOOD, Vector3(13.5, 5.7, -25.6))
	Toon.solid_box(self, Vector3(3.6, 0.6, 3.6), WOOD, Vector3(13.5, 6.3, -33.4))
	Toon.ramp(self, Vector3(13.5, 6.6, -35.0), Vector3(13.5, 11.5, -43.0), 3.0, WOOD)
	Toon.solid_box(self, Vector3(5.0, 0.6, 3.6), WOOD, Vector3(12.0, 11.2, -44.6))
	for p in [Vector3(12, 0, -24.4), Vector3(15, 0, -26.8), Vector3(12, 0, -31.9), Vector3(15, 0, -34.9), Vector3(14.2, 0, -46), Vector3(10, 0, -46)]:
		var top: float = 5.4 if p.z > -28.0 else (6.0 if p.z > -40.0 else 10.9)
		Toon.cyl(self, 0.15, 0.18, top - G + 0.1, DARKWOOD, Vector3(p.x, G + (top - G) * 0.5, p.z))
	PropsScript.signpost(self, Vector3(15.2, 6.0, -24.8), "Signpost", ["GAP AHEAD!", "Hold {sprint} to sprint, then {jump} to jump the gap.", "Sprinting, jumping and rolling use stamina: the green bar under your Health Gems. It refills when you rest."], 180)
	PropsScript.signpost(self, Vector3(16.2, G, -12), "Signpost", ["Lighthouse  ↑", "(Keep left. Mind the gap. Mind Gus.)"], 180)
	# crates blocking the ramp
	for row in 2:
		for i in 3:
			if Game.flag("crates_clear"):
				crates_left = 0
				break
			var cr = PropsScript.crate(self, Vector3(12.25 + i * 1.25, G + row * 1.25, -13.0), "random")
			cr.on_broken = _on_crate
	# lighthouse tower
	var lh := Vector3(0, 11.5, -34)
	Toon.solid(self, Toon.cyl_mesh(2.3, 3.0, 11.0, 20), Color("f7f3ea"), lh + Vector3(0, 5.5, 0))
	for y in [2.0, 6.0]:
		Toon.cyl(self, 3.0 - y * 0.065, 3.05 - y * 0.065, 1.6, Color("e0453a"), lh + Vector3(0, y + 0.8, 0), Vector3.ZERO, false, 20)
	Toon.cyl(self, 2.8, 2.8, 0.4, DARKWOOD, lh + Vector3(0, 11.2, 0))
	var lamp := Toon.cyl(self, 1.6, 1.6, 2.0, Color("fff3a0"), lh + Vector3(0, 12.4, 0))
	lamp.material_override = Toon.mat(Color("fff3a0"), true, 1.5)
	Toon.cyl(self, 0.0, 2.2, 1.8, Color("e0453a"), lh + Vector3(0, 14.3, 0))
	Toon.box(self, Vector3(1.4, 2.2, 0.2), DARKWOOD, lh + Vector3(0, 1.1, 2.95))
	# buoy targets out in the sea to the north
	for p in [Vector3(-14, 0, -72), Vector3(2, 0, -80), Vector3(18, 0, -70)]:
		PropsScript.target(self, to_global(p), to_global(Vector3(6, 11, -41)), _on_target, 2.5)


func _windmill() -> void:
	var c := Vector3(-36, G, -8)
	Toon.solid(self, Toon.cyl_mesh(2.4, 3.4, 10.0, 12), Color("f2e1c4"), c + Vector3(0, 5.0, 0))
	Toon.solid(self, Toon.cyl_mesh(1.2, 3.0, 2.0, 12), Color("d9483b"), c + Vector3(0, 11.0, 0))
	Toon.box(self, Vector3(1.4, 2.2, 0.2), DARKWOOD, c + Vector3(0, 1.1, 3.35))
	blades = Node3D.new()
	blades.position = c + Vector3(0, 8.5, 3.0)
	add_child(blades)
	Toon.cyl(blades, 0.4, 0.4, 0.6, DARKWOOD, Vector3.ZERO, Vector3(90, 0, 0))
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		blades.add_child(arm)
		Toon.box(arm, Vector3(0.25, 5.5, 0.12), DARKWOOD, Vector3(0, 2.9, 0.3))
		Toon.box(arm, Vector3(1.4, 4.2, 0.06), Color("f7f3ea"), Vector3(0.8, 3.3, 0.32))
	# the secret: a spiral of hay bales and crates up to the roof
	for k in 9:
		var a := deg_to_rad(200.0 + k * 40.0)
		var r := lerpf(5.6, 4.2, k / 8.0)
		var top := G + 1.2 * (k + 1)
		var col := Color("e8c95a") if k % 2 == 0 else Color("b5793e")
		var h := top - 1.0
		Toon.solid_box(self, Vector3(1.6, h, 1.6), col, Vector3(c.x + cos(a) * r, 1.0 + h * 0.5, c.z + sin(a) * r), Vector3(0, -rad_to_deg(a), 0))
	PropsScript.container(self, c + Vector3(0, 12.05, 0), "c_home_windmill")
	PropsScript.signpost(self, c + Vector3(3.0, 0, 6.5), "Sign", ["Gullhaven Windmill.", "Do NOT climb the hay bales.\n- Management"], 200)


func _dock() -> void:
	Toon.solid_box(self, Vector3(26, 0.4, 4), WOOD, Vector3(67, 0.8, 4))
	for x in range(56, 82, 4):
		for z in [2.0, 6.0]:
			Toon.cyl(self, 0.18, 0.2, 4.0, DARKWOOD, Vector3(x, -1.0, z))
	for i in 3:
		PropsScript.crate(self, Vector3(60 + i * 1.3, 1.0, 5.2), "random")
	PropsScript.signpost(self, Vector3(56, 1.0, 1.4), "Dock sign", ["GULLHAVEN DOCK", "Moored here: one (1) boat, name of Old Rudder.\nDO NOT WAKE."], 90)


## Rook's secret hideout: a nook in the boulders behind a cracked rock. Only
## a bomb opens it (Thornwood's Bomb Bag).
func _rook_stash() -> void:
	var c := Vector3(-22, G, -40)
	for k in 5:
		var a := PI * 1.25 + k * PI * 0.125
		Toon.rock(self, c + Vector3(cos(a) * 2.6, 0.6, sin(a) * 2.6 + 0.4), 1.7, Color("8d8a99"), 1.0)
	Toon.rock(self, c + Vector3(-2.6, 0.6, 0.6), 1.6, Color("8d8a99"), 1.0)
	Toon.rock(self, c + Vector3(2.6, 0.6, 0.6), 1.6, Color("8d8a99"), 1.0)
	Toon.solid_box(self, Vector3(7.0, 0.8, 6.6), Color("8d8a99"), c + Vector3(0, 3.0, 0.2), Vector3(0, 0, 4))
	PropsScript.chest(self, c + Vector3(0.6, 0, -0.8), "rook_stash", {"glass": 50}, 0)
	PropsScript.signpost(self, c + Vector3(-1.1, 0, -0.2), "Rook's note", [
		"ROOK'S SECRET HIDEOUT. KEEP OUT. ESPECIALLY YOU, WREN.",
		"...ok if you're reading this you blew up a ROCK to get in here, which is honestly amazing. fine. you can have my {cur}.",
		"don't tell Grandma about the rock.",
	], 0)
	PropsScript.cracked_rock(self, c + Vector3(0, 0, 2.2), "sec_home_stash", Vector3(3.4, 3.0, 1.8), [
		"A cracked boulder. Someone has scratched a tiny skull-and-crossbones on it, and the letters \"R.\"",
		"Rook's handwriting. Of course. A good BOOM would get you in.",
	])


func _npc(n: String, look: Dictionary, pos: Vector3, talk: Callable):

	var npc = NPCScript.new()
	npc.npc_name = n
	npc.look = look
	npc.on_talk = talk
	npc.position = pos
	add_child(npc)
	return npc


func _npcs() -> void:
	oona = _npc("Grandma Oona", {"skin": Color("e8b896"), "shirt": Color("8e5bb5"), "pants": Color("5a4a6b"), "hair": Color("ecebf2"), "hair_style": "bun", "glasses": true, "apron": Color("f4efe2"), "scale": 0.9, "wide": 1.1}, Vector3(-7, G, 19), _talk_oona)
	oona.important = true
	marlo = _npc("Old Marlo", {"skin": Color("c98b5e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("bbbbbb"), "beard": Color("e0e0e0"), "eyepatch": true, "hat": "captain", "hat_color": Color("2b2f45"), "scale": 1.1, "wide": 1.2}, Vector3(24.5, G, 18.5), _talk_marlo)
	gus = _npc("Gus", {"skin": Color("f2c6a0"), "shirt": Color("e0742a"), "pants": Color("3b5f8a"), "hair": Color("6b4423"), "hat": "fisher", "hat_color": Color("f2c230"), "beard": Color("8a5a2b"), "wide": 1.3}, Vector3(17.5, G, -10.5), _talk_gus)
	pim = _npc("Pim", {"skin": Color("8d5a3b"), "shirt": Color("3fb34f"), "pants": Color("6b4e3d"), "hair": Color("1d140e"), "hair_style": "spiky", "scale": 0.7}, Vector3(2, G, 10.3), _talk_pim)
	nettie = _npc("Nettie the Courier", {"skin": Color("f5d0b0"), "shirt": Color("d94848"), "pants": Color("2b3a5a"), "hair": Color("f2c230"), "hair_style": "long", "hat": "bandana", "hat_color": Color("4a7fd9"), "scale": 0.95}, Vector3(-18, G, 8.5), _talk_nettie)
	rook = _npc("Rook", {"skin": Color("f5c9a0"), "shirt": Color("3a6fd9"), "pants": Color("e0c08a"), "hair": Color("8a3b1c"), "hair_style": "spiky", "scale": 1.12}, Vector3(6, 11.5, -41), _talk_rook)


# ====================================================================== story

const OONA_GOAL := "Talk to Grandma Oona"


func start_story() -> void:
	# Old Rudder is rideable from the start. Sailing away early triggers the
	# abduction (see _sail_away_check); the birthday tutorial stays optional.
	if Game.boat:
		Game.boat.unlocked = true
	Game.set_objective(OONA_GOAL)
	# move / look: onboarding tip. The nudge waits behind Gullhaven's title card,
	# so it only shows while Oona is still the goal (not after her talk is done).
	Game.hud.toast(Game.fmt("Grandma Oona is waving at you!  {interact} Talk"), 6.0, -1, func() -> bool: return Game.objective == OONA_GOAL)


## Where the HUD's objective arrow points during the Gullhaven chapter
## (Vector3.INF = nothing to point at). Read by hud.objective_target().
func objective_point() -> Vector3:
	if Game.objective == "":
		return Vector3.INF
	if Game.objective.begins_with("Sail to Windmere"):
		return Game.cell_center(2, 2)
	if Game.flag("rook_taken"):
		if Game.objective.begins_with("Run to the boat") and Game.boat != null and is_instance_valid(Game.boat):
			return Game.boat.global_position
		return Vector3.INF
	if not Game.flag("got_telescope"):
		return _np(oona)
	if not Game.has("sword") or not Game.flag("dummies_done"):
		return _np(marlo)
	if Game.has("bow") and targets_hit < 3:
		return to_global(Vector3(2, 0, -76))
	return to_global(Vector3(6, 11.5, -41))   # the lighthouse (Rook)


func _np(n) -> Vector3:
	return n.global_position if n != null and is_instance_valid(n) else Vector3.INF


func _talk_oona() -> void:
	if Game.flag("rook_taken"):
		Game.heal(20)
		var r: String = load("res://scripts/story.gd").react("oona")
		if r != "":
			await Game.say([["Oona", r]])
			return
		await Game.say([["Oona", "I saw it, Wren. That horrible bird."], ["Oona", "Your grandfather sailed after that thing once, in that same grumpy boat."], ["Oona", "Go. Bring your brother home. I'll keep the lighthouse lamp lit for you both."]])
		return
	if not Game.flag("got_telescope"):
		oona.important = false
		await Game.say([
			["Oona", "There's my birthday girl! Thirteen years old today, Wren. THIRTEEN!"],
			["Oona", "On Gullhaven, that's your Wind Day. The day the sea decides you're old enough to go out on it."],
			["Wren", "Grandma, the sea doesn't decide anything. It's water."],
			["Oona", "Hush. Here. This was your grandfather's. He swore it could see all the way to tomorrow."],
		])
		await Game.give_item("telescope")
		await Game.say([
			["Oona", "Old Marlo's been polishing something for you all week. He's at the training yard, east of here."],
			["Oona", "Then go find your brother. Rook's been up at the lighthouse since dawn, being mysterious."],
		])
		Game.set_flag("got_telescope")
		marlo.important = true
		Game.set_objective("Visit Old Marlo at the training yard (east)")
		return
	Game.say([["Oona", ["Marlo first, then your brother. Shoo!", "Pim's selling pebbles again. Don't encourage him.", "Nettie's been bragging she's the fastest on the island. I'd like to see someone humble her."].pick_random()]])


func _talk_marlo() -> void:
	if not Game.flag("got_telescope"):
		Game.say([["Marlo", "Not yet, young Wren! Your grandmother has first dibs on birthday speeches. Go!"]])
		return
	if not Game.has("sword"):
		marlo.important = false
		await Game.say([
			["Marlo", "HALT! Who approaches the Training Yard of Marlo the Magnificent, Terror of the Southern Shoals?!"],
			["Wren", "It's me. Wren. You taught me to tie my shoes."],
			["Marlo", "...So I did. And today I teach you something SHARPER. Well. Bonkier. Behold!"],
		])
		await Game.give_item("sword")
		await Game.say([["Marlo", "Thwack those three training dummies! {attack} to swing. Three quick swings and you'll do my famous finisher!"]])
		Game.set_objective("Strike the 3 training dummies (0/3)")
		return
	if not Game.flag("dummies_done"):
		Game.say([["Marlo", "Thwack! Thwack! THWACK! All three dummies! Use {attack}!"]])
		return
	Game.say([["Marlo", ["In my day we fought sea serpents with a SPOON, Wren.", "Rolling ({roll}) is good for dodging. Also for getting places. Also for fun.", "The Terror of the Southern Shoals never retires! He just... sits more."].pick_random()]])


func _on_dummy(id: int) -> void:
	if not Game.has("sword") or Game.flag("dummies_done") or dummies_hit.has(id):
		return
	dummies_hit[id] = true
	Game.set_objective("Strike the 3 training dummies (%d/3)" % dummies_hit.size())
	if dummies_hit.size() >= 3:
		Game.set_flag("dummies_done")
		await Game.say([
			["Marlo", "MAGNIFICENT! The dummies WEEP!"],
			["Marlo", "Now off to the lighthouse with you. Your brother has a surprise too."],
			["Marlo", "Path's up the north cliff. Though Gus was hauling crates that way and I heard a crash..."],
		])
		gus.important = true
		Game.set_objective("Climb up to the lighthouse (north) and find Rook")


func _talk_gus() -> void:
	gus.important = false
	if Game.flag("dummies_done"):
		Game.set_flag("talked_gus")
	if crates_left > 0:
		Game.say([
			["Gus", "Oh! Wren! Happy birthday! Don't look at the crates. I didn't drop the crates. The crates... fell."],
			["Gus", "They're blocking the lighthouse path. Roll into 'em! {roll} while you run."],
			["Gus", "That's how my dad taught me to open crates. And doors. And one time, a bank."],
		])
	else:
		Game.say([["Gus", ["You're a natural! I'll pick up the... fish. There were fish in those.", "Don't tell Marlo about the crates. He'll make it a LESSON."].pick_random()]])


func _on_crate() -> void:
	crates_left -= 1
	if crates_left == 0:
		Game.set_flag("crates_clear")
		Game.hud.toast("The lighthouse path is clear!")


func _talk_pim() -> void:
	if Game.has("pebble"):
		Game.say([["Pim", "Sorry, one per customer. They're VERY rare."], ["Pim", "...Don't look at the beach."]])
		return
	var r: int = await Game.ask("Pim", "Pebbles! Premium pebbles! Hand-picked from this very beach! Only 1 {cur}!", ["Buy a pebble (1 {cur})", "No thanks"])
	if r == 0:
		if Game.glass >= 1:
			Game.add_glass(-1)
			await Game.say([["Pim", "Pleasure doing business. No refunds. No returns. No questions."]])
			await Game.give_item("pebble")
		else:
			Game.say([["Pim", "No {cur}? Smash pots and crates, there's always some inside. Nobody knows why."]])
	else:
		Game.say([["Pim", "Your loss. These pebbles are gonna be worth a FORTUNE."]])


func _talk_nettie() -> void:
	if racing:
		return
	if Game.flag("rook_taken") and not Game.flag("sq_whiskers_done"):
		await _whiskers_talk()
		return
	if Game.flag("race_won"):
		Game.say([["Nettie", load("res://scripts/story.gd").react_or("nettie", "Rematch? ...No. My legs said no.")]])
		return
	var r: int = await Game.ask("Nettie", "Birthday girl! Bet you can't beat my record: from here to the END of the east dock in 13 seconds! Hold {sprint} to sprint, but watch your stamina!", ["Race! (to the end of the east dock)", "Maybe later"])
	if r == 0:
		racing = true
		race_t = 13.0
		load("res://scripts/minigame_ui.gd").start("Nettie's Dock Dash", "GO! Run to the end of the east dock in 13 seconds!", [["sprint", "Sprint"], ["jump", "Jump"]])   # UX agent: shared start card


func _talk_rook() -> void:
	if not Game.has("sword"):
		Game.say([["Rook", "Hey, birthday girl! Go see Marlo first. If you skip his ceremony he'll sulk for a week."]])
		return
	if not Game.has("bow"):
		rook.important = false
		await Game.say([
			["Rook", "Took you long enough! Did Marlo do the 'Terror of the Southern Shoals' bit?"],
			["Wren", "Twice."],
			["Rook", "Classic. Okay, close your eyes. ...Okay, open them."],
			["Rook", "It's my old bow. I restrung it. Mostly."],
		])
		await Game.give_item("bow")
		await Game.say([["Rook", "Hold {aim} to aim, {fire} to shoot. See those three targets out in the water? Hit all three and I'll tell you a secret."]])
		Game.set_objective("Shoot the 3 targets in the sea, north of the lighthouse (0/3)")
		return
	if targets_hit < 3:
		Game.say([["Rook", "Hold {aim} to aim, then {fire}. The targets are out in the water to the north. Lead them a little, the wind's tricky up here."]])


func _on_target() -> void:
	targets_hit += 1
	if not Game.has("bow"):
		return
	if targets_hit < 3:
		Game.set_objective("Shoot the 3 targets in the sea, north of the lighthouse (%d/3)" % targets_hit)
		return
	_rook_cutscene()


func _rook_cutscene() -> void:
	if abducting or Game.flag("rook_taken"):
		return
	abducting = true
	Game.lock()
	Game.player.state = "cutscene"
	Game.player.aiming = false
	# cine agent: staged with cine.gd (two-shot, reaction zooms, the dive, the long pull-away)
	Cine.begin(self)
	var wp: Vector3 = Game.player.global_position
	var rp: Vector3 = rook.global_position
	var mid := (wp + rp) * 0.5
	var side := (rp - wp).cross(Vector3.UP).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	rook.face_player = false
	Cine.turn(rook.model, wp)
	Cine.turn(Game.player.model, rp)
	# a warm two-shot on the lighthouse balcony, drifting slowly in
	Cine.dolly(mid + side * 8.0 + Vector3(0, 2.2, 0), mid + side * 6.0 + Vector3(0, 1.8, 0), mid + Vector3(0, 1.2, 0), mid + Vector3(0, 1.3, 0), 6.0, 55.0, 50.0)
	await Game.say([["Rook", "Ha! Three for three! Okay, okay. The secret is... it's about Grandpa, actually, he—"]])
	# the wind drops: Rook's face, a dramatic zoom, the music cuts to danger
	Cine.grade(Color("2a1450"), 0.22, 2.0)
	Cine.sting("danger")
	Cine.face(rook.model, 2.4, 1.3, 0.4, "surprise")
	await Game.say([["Rook", "...Wren. Do you hear that?"]])
	bird = _build_gloamwing()
	add_child(bird)
	bird.global_position = rp + Vector3(-60, 40, -110)
	bird.look_at(rp, Vector3.UP)
	# low wide angle: the Gloamwing tears in out of the sky
	Sfx.play("thunder")
	Cine.flash(Color("d8c8ff"), 0.45, 0.6)
	Cine.shot(rp + Vector3(16, 3.0, 12), bird.global_position, 62.0)
	Cine.track(bird)
	var tw := create_tween()
	tw.tween_property(bird, "global_position", rp + Vector3(0, 4.2, 0), 3.0).set_trans(Tween.TRANS_SINE)
	await tw.finished
	Cine.shake(0.55, 0.7)
	Cine.slowmo(0.35, 0.6)
	rook.important = false
	rook.reparent(bird)
	rook.position = Vector3(0, -4.0, 0)
	Cine.emote(rook.model, "surprise", 2.0)
	# close on the bird with Rook dangling from its claws
	Cine.shot(rp + side * 9.0 + Vector3(0, 1.5, 0), bird.global_position + Vector3(0, -3.0, 0), 48.0)
	Cine.track(bird, Vector3(0, -3.0, 0))
	await Game.say([["Rook", "WREN! Get to the boat! Old Rudder knows the w—"]])
	var dest := rp + Vector3(240, 90, -240)
	bird.look_at(dest, Vector3.UP)
	# over Wren's shoulder as it carries him off into the clouds
	Cine.turn(Game.player.model, dest)
	var back: Vector3 = -(dest - wp).normalized()
	back.y = 0.0
	back = back.normalized()
	Cine.dolly(wp + back * 3.5 + Vector3(0, 2.2, 0) + side * 0.8, wp + back * 5.5 + Vector3(0, 2.8, 0) + side * 1.2, bird.global_position, bird.global_position, 5.0, 55.0, 48.0)
	Cine.track(bird)
	_scream_away(5.6)
	var tw2 := create_tween()
	tw2.tween_property(bird, "global_position", dest, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw2.finished
	cine_follow = false
	bird.queue_free()
	bird = null
	rook = null
	# Wren's cry: the Wind Waker zoom on her face
	Cine.turn(Game.player.model, dest)
	Cine.face(Game.player.model, 2.3, 1.15, -0.45, "surprise")
	Cine.shake(0.25, 0.4)
	await Game.say([["Wren", "ROOK!!!"]])
	Cine.emote(Game.player.model, "sad", 2.6)
	Cine.grade(Color("2a1450"), 0.0, 1.5)
	# she turns toward the dock: a slow pull-back in front of her
	var dock: Vector3 = Game.boat.global_position if Game.boat else wp + side * 10.0
	Cine.turn(Game.player.model, dock)
	var tf: Vector3 = Vector3(dock.x - wp.x, 0, dock.z - wp.z).normalized()
	Cine.dolly(wp + tf * 3.2 + Vector3(0, 1.6, 0), wp + tf * 5.5 + Vector3(0, 2.4, 0), wp + Vector3(0, 1.2, 0), wp + Vector3(0, 1.0, 0), 5.0, 45.0, 50.0)
	await Game.say([["Wren", "...The boat. He said get to the boat. Old Rudder?"]])
	Cine.end()
	Game.set_flag("rook_taken")
	Game.set_objective("Run to the boat at the east dock!")
	oona.position = Vector3(55, 1.0, 8.5)   # on the flat sand by the dock (x=52 sank her into the grass slope)
	# Old Rudder "wakes up": talking to him (boat.on_talk) unlocks him again
	if Game.boat and not Game.player.in_boat:
		Game.boat.unlocked = false
	elif Game.player.in_boat:
		# already aboard (shot the targets from the boat): skip straight to Windmere
		await Game.say([["Old Rudder", "That was the Gloamwing. Hold on, girl. We sail for Windmere."]])
		Game.set_objective(Game.fmt("Sail to Windmere, the island at the center of the sea  ({map} chart)"))
	Game.player.state = "normal"
	abducting = false
	Game.unlock()


## Rook screams as the Gloamwing hauls him off: loud at first, then fainter and
## fainter (and a touch lower, like he's dropping out of earshot) over `fade` s.
var scream: AudioStreamPlayer = null

func _scream_away(fade: float) -> void:
	var st: AudioStreamWAV = Sfx._streams.get("rook_scream") if Sfx else null
	if st == null:
		return
	if scream and is_instance_valid(scream):
		scream.queue_free()
	scream = AudioStreamPlayer.new()
	scream.bus = "SFX"
	scream.stream = st
	scream.volume_db = 3.0
	add_child(scream)
	scream.play()
	var p := scream
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -42.0, fade).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(p, "pitch_scale", 0.9, fade)
	tw.tween_callback(p.queue_free)


## Sailed away from Gullhaven before the abduction: the Gloamwing takes Rook
## anyway (a short cutscene), then it's straight on to Windmere. Ends with the
## same state as the full tutorial: rook_taken, Old Rudder met + unlocked,
## telescope/sword/bow in the bag, the tutorial flags set, objective Windmere.
func _sail_away_check() -> void:
	if abducting or Game.flag("rook_taken") or Game.objective == "":   # "" = title screen / screenshot tours
		return
	var p = Game.player
	if p == null or not is_instance_valid(p) or not p.in_boat:
		sail_inside = false
		return
	var lp := to_local(p.global_position)
	var d := Vector2(lp.x, lp.z).length()
	if d <= SAIL_AWAY_R:
		sail_inside = true
		if not boarded_hint:
			boarded_hint = true
			Game.hud.toast("Old Rudder: Zzz... mmf... wha? Fine. FINE. Sail, if you must.", 3.5)
	elif sail_inside and Game.lock_count == 0:
		sail_inside = false
		_sail_away_cutscene()


func _sail_away_cutscene() -> void:
	abducting = true
	Game.lock()
	var b = Game.boat
	if b:
		b.sail_up = false
		b.speed = 0.0
	var rp: Vector3 = rook.global_position if rook and is_instance_valid(rook) else to_global(Vector3(6, 11.5, -41))
	bird = _build_gloamwing()
	add_child(bird)
	bird.global_position = rp + Vector3(-40, 30, -80)
	bird.look_at(rp, Vector3.UP)
	var bp: Vector3 = Game.player.global_position
	# cine agent: from the boat, looking back at the lighthouse as it strikes
	Cine.begin(self)
	var st0: String = str(Game.player.state)
	Game.player.state = "cutscene"   # (like citadel.rise) so the seated model keeps the turn we give it
	Cine.grade(Color("2a1450"), 0.2, 1.0)
	Cine.sting("danger")
	Cine.flash(Color("d8c8ff"), 0.45, 0.6)
	var away: Vector3 = Vector3(rp.x - bp.x, 0, rp.z - bp.z).normalized()
	var aside: Vector3 = away.cross(Vector3.UP).normalized()
	# from the water off Old Rudder's quarter: the boat in the foreground,
	# the lighthouse (and what's diving at it) behind
	Cine.dolly(bp - away * 16.0 + aside * 7.0 + Vector3(0, 4.0, 0), bp - away * 13.0 + aside * 5.5 + Vector3(0, 3.2, 0), rp, rp + Vector3(0, 3, 0), 3.8, 50.0, 40.0)
	Cine.track(bird)
	Sfx.play("thunder")
	var tw := create_tween()
	tw.tween_property(bird, "global_position", rp + Vector3(0, 4.2, 0), 1.6).set_trans(Tween.TRANS_SINE)
	await tw.finished
	Cine.shake(0.4, 0.5)
	if rook and is_instance_valid(rook):
		rook.face_player = false
		rook.important = false
		rook.reparent(bird)
		rook.position = Vector3(0, -4.0, 0)
		Cine.emote(rook.model, "surprise", 2.0)
	var dest := rp + Vector3(240, 90, -240)
	bird.look_at(dest, Vector3.UP)
	_scream_away(3.2)
	var tw2 := create_tween()
	tw2.tween_property(bird, "global_position", dest, 2.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw2.finished
	cine_follow = false
	bird.queue_free()
	bird = null
	rook = null
	# Wren's cry from the deck, then Old Rudder wakes up for real
	Cine.turn(Game.player.model, rp)
	Cine.emote(Game.player.model, "surprise")
	# (seated aboard, her model's facing comes from the seat: frame the side
	# her face is really on, checked in screenshots)
	var wm: Node3D = Game.player.model
	var wf: Vector3 = -wm.global_basis.z
	wf.y = 0.0
	wf = wf.normalized() if wf.length() > 0.01 else away
	var whd: Vector3 = wm.global_position + Vector3(0, 1.2, 0)
	Cine.dolly(whd + wf * 3.6 + wf.cross(Vector3.UP) * 1.2 + Vector3(0, 0.25, 0), whd + wf * 3.0 + wf.cross(Vector3.UP) * 1.0 + Vector3(0, 0.15, 0), whd, whd, 0.35, 46.0, 34.0)
	Cine.shake(0.2, 0.35)
	await Game.say([["Wren", "ROOK!!!"]])
	Cine.emote(Game.player.model, "sad", 2.6)
	Cine.grade(Color("2a1450"), 0.0, 1.2)
	if b:
		var bf: Vector3 = b.global_basis.z
		Cine.dolly(b.global_position + bf * 10.0 + Vector3(0, 3.0, 0) + b.global_basis.x * 4.0, b.global_position + bf * 8.0 + Vector3(0, 2.4, 0) + b.global_basis.x * 3.0, b.global_position + Vector3(0, 1.5, 0), b.global_position + Vector3(0, 1.6, 0), 4.0, 50.0)
	await Game.say([["Old Rudder", "That was the Gloamwing. Hold on, girl. We sail for Windmere."]])
	Cine.end()
	if str(Game.player.state) == "cutscene":
		Game.player.state = st0 if st0 != "cutscene" else "normal"
	# same end state as the tutorial + Old Rudder's talk
	for it in ["telescope", "sword", "bow"]:
		Game.give_item(it, false)
	for f in ["got_telescope", "dummies_done", "talked_gus", "crates_clear", "rook_taken"]:
		Game.set_flag(f)
	targets_hit = 3
	marlo.important = false
	gus.important = false
	oona.important = false
	oona.position = Vector3(55, 1.0, 8.5)
	if b:
		b.unlocked = true
	Game.hud.toast("Rook's bow and Marlo's practice sword were stowed under Old Rudder's seat. You take them.", 4.0)
	Game.set_objective(Game.fmt("Sail to Windmere, the island at the center of the sea  ({map} chart)"))
	abducting = false
	Game.unlock()


func talk_crankshaw() -> void:
	if not Game.flag("rook_taken"):
		Game.say([["Old Rudder", "Zzzzz... mmf... five more years... zzzz..."]])
		return
	await Game.say([
		["Old Rudder", "HRMPH. Who's stomping on my dock at this hour?"],
		["Wren", "You can TALK?!"],
		["Old Rudder", "I can also SINK, young lady, and I'm considering it."],
		["Old Rudder", "...You're the Rook boy's sister. I saw that overgrown pigeon."],
		["Old Rudder", "That was the Gloamwing. Servant of the Gloam. Your grandfather and I chased it once. We lost. Badly. I still have the splinters."],
		["Old Rudder", "...Fine. FINE. Get in. We'll sail to Windmere, the island in the middle of the sea. Someone there will know where that beast nests."],
		["Old Rudder", "{interact} to climb aboard. {roll} raises the sail, {move} steers, {map} shows the sea chart. And don't scratch my paint."],
	])
	Game.boat.unlocked = true
	Game.set_objective(Game.fmt("Sail to Windmere, the island at the center of the sea  ({map} chart)"))


# ====================================================================== per frame

func _process(delta: float) -> void:
	if blades:
		blades.rotation.z += delta * 0.8
	if not Game.flag("rook_taken"):
		_sail_away_check()
	if bird:
		var f := sin(Game.now() * 9.0) * 0.7
		bird_wings[0].rotation.z = f
		bird_wings[1].rotation.z = -f
		if cine_follow:
			Game.rig.cine_cam.look_at(bird.global_position)
	if racing:
		race_t -= delta
		Game.hud.set_timer("%.1f" % maxf(race_t, 0.0))
		var lp := to_local(Game.player.global_position)
		if Vector2(lp.x - 78.0, lp.z - 4.0).length() < 4.0 and lp.y > 0.5:
			racing = false
			Game.hud.set_timer("")
			Game.set_flag("race_won")
			Game.add_glass(20)
			Game.say([["Nettie (from way back there)", "WHAT?! Nobody's EVER— fine. FINE. 20 {cur}, it's yours. Don't tell anyone."]])
			load("res://scripts/minigame_ui.gd").results("Nettie's Dock Dash", {"score": "%.1f s to spare" % maxf(race_t, 0.0), "reward": Game.cur(20), "won": true}, false)
		elif race_t <= 0.0:
			racing = false
			Game.hud.set_timer("")
			load("res://scripts/minigame_ui.gd").results("Nettie's Dock Dash", {"score": "Time's up!", "won": false, "note": "Talk to Nettie to try again"}, false)


func _build_gloamwing() -> Node3D:
	var root := Node3D.new()
	var m := Node3D.new()
	m.scale = Vector3.ONE * 2.4
	m.rotation.y = PI
	root.add_child(m)
	# the Gloamwing's look lives in char_models.gd (model agent)
	bird_wings.clear()
	bird_wings.append_array(preload("res://scripts/char_models.gd").gloamwing(m))
	return root


func debug_views() -> Array:
	return [
		{"name": "01_spawn", "pos": spawn_point(), "yaw": PI, "face": 0.0},
		{"name": "02_village", "pos": to_global(Vector3(10, G, 2)), "yaw": PI * 0.75, "pitch": -0.25},
		{"name": "03_lighthouse_climb", "pos": to_global(Vector3(14, G, -4)), "yaw": 0.0, "pitch": -0.1},
		{"name": "04_lighthouse_top", "pos": to_global(Vector3(6, 11.6, -38)), "yaw": 0.0, "pitch": -0.25, "items": ["sword", "bow"]},
		{"name": "05_aim", "pos": to_global(Vector3(6, 11.6, -38)), "yaw": 0.0, "pitch": -0.2, "aim": true},
		{"name": "06_windmill", "pos": to_global(Vector3(-24, G, 4)), "yaw": PI * 0.25, "pitch": -0.15},
		{"name": "07_boat", "boat": true, "pos": to_global(Vector3(110, 0, -5)), "yaw": PI * 0.5 + PI},
	]


# ====================================================================== dummy

class Dummy extends StaticBody3D:
	var id := 0
	var callback: Callable
	var t := 0.0
	var wob := 0.0
	var model: Node3D

	func _ready() -> void:
		model = Node3D.new()
		add_child(model)
		Toon.cyl(model, 0.1, 0.12, 1.3, Color("6b4423"), Vector3(0, 0.65, 0))
		Toon.cyl(model, 0.38, 0.45, 0.95, Color("e3c07a"), Vector3(0, 1.5, 0))
		Toon.box(model, Vector3(1.5, 0.14, 0.14), Color("6b4423"), Vector3(0, 1.75, 0))
		Toon.ball(model, 0.33, Color("d9b77e"), Vector3(0, 2.25, 0))
		for sx in [-1.0, 1.0]:
			Toon.box(model, Vector3(0.12, 0.03, 0.03), Color("161018"), Vector3(0.12 * sx, 2.3, 0.31), Vector3(0, 0, 45), false)
			Toon.box(model, Vector3(0.12, 0.03, 0.03), Color("161018"), Vector3(0.12 * sx, 2.3, 0.31), Vector3(0, 0, -45), false)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.45
		sh.height = 2.5
		cs.shape = sh
		cs.position.y = 1.25
		add_child(cs)

	func _process(delta: float) -> void:
		t += delta
		wob = maxf(0.0, wob - delta * 1.5)
		model.rotation.z = sin(t * 20.0) * 0.35 * wob

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		wob = 1.0
		if how == "sword" and callback.is_valid():
			callback.call(id)
