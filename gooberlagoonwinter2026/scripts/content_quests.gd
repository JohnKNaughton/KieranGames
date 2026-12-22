extends Node3D
## Extra side content linking the newer islands (Veggie Survival Island,
## Spearington Isle, Monkeyshine, Spike Sands, Dolphin Disco Isle). Built by
## veggie_island.gd once the world exists:
##   content = ContentScript.new(); add_child(content); content.setup(self)
##
## "The Heirloom Seeds" (sq_seeds): Granny Allium's six heirloom seeds blew
##   away in the last volcano burp. One fell on each of the new islands (two
##   on Veggie). Pick them up (flags seed_0..seed_5), bring them to Granny.
##   Reward: a Gem Shard (shard_seeds) + 40 sea glass; a little seed garden
##   sprouts by her burrow.
## "Hot Sauce Diplomacy" (sq_sauce): Chief Paprika wants her Volcano Hot
##   Sauce on the menu at Tiki Tony's (Spike Sands resort). Carry the bottle
##   (flag sauce_carry), Tony tastes it (flag sauce_tony, hooked from
##   side_resort.gd via tony_hook()), report back. Reward: 60 sea glass.

const Toon = preload("res://scripts/toon.gd")
const Story = preload("res://scripts/story.gd")

## [where (text), island key, local position (y = ground offset; -1 = use isle height)]
const SEEDS := [
	["by the hot springs, Veggie Survival Island", "veggie", Vector3(40, -1, -2)],
	["deep in the lava tube, Veggie Survival Island", "veggie", Vector3(-50, -1, -41)],
	["on the croquet lawn, Spearington Isle", "asparagus", Vector3(12, 2.0, -2)],
	["somewhere on Monkeyshine Isle (the monkeys were juggling it)", "monkey", Vector3(18, 2.0, 22)],
	["on the beach at Spike Sands", "volley", Vector3(-22, 2.0, 46)],
	["near the dance floor on Dolphin Disco Isle", "beegee", Vector3(24, 2.0, 18)],
]

var isle            # veggie_island.gd
var seeds: Array = []
var granny
var paprika
var garden: Node3D


func setup(v) -> void:
	isle = v
	name = "ContentQuests"
	for f in isle.folk:
		if not is_instance_valid(f):
			continue
		if f.npc_name == "Granny Allium":
			granny = f
		elif f.npc_name == "Chief Paprika":
			paprika = f
	if granny:
		granny.on_talk = _talk_granny
		granny.important = not Game.flag("sq_seeds")
	if paprika:
		paprika.on_talk = _talk_paprika
		paprika.important = not Game.flag("sq_sauce") or (Game.flag("sauce_tony") and not Game.flag("sq_sauce_done"))
	_place_seeds.call_deferred()
	if Game.flag("sq_seeds_done"):
		_grow_garden()


func _island(key: String):
	var w = isle.world
	match key:
		"veggie":
			return isle
		"asparagus":
			return isle.asparagus
		"monkey":
			return w.monkey_isle if "monkey_isle" in w else null
		"volley":
			return w.volley if "volley" in w else null
		"beegee":
			return w.beegee_isle if "beegee_isle" in w else null
	return null


func _place_seeds() -> void:
	for i in SEEDS.size():
		seeds.append(null)
		if Game.flag("seed_%d" % i):
			continue
		var host: Node3D = _island(SEEDS[i][1])
		if host == null or not is_instance_valid(host):
			continue
		var p: Vector3 = SEEDS[i][2]
		if p.y < 0.0:
			p.y = isle.height(p.x, p.z)
		var s := Seed.new()
		s.idx = i
		s.owner_c = self
		s.position = p
		host.add_child(s)
		seeds[i] = s


static func found() -> int:
	var n := 0
	for i in SEEDS.size():
		if Game.flag("seed_%d" % i):
			n += 1
	return n


func picked(i: int) -> void:
	Game.set_flag("seed_%d" % i)
	Music.stinger("item_get")
	var n := found()
	var extra := "" if Game.flag("sq_seeds") else "\n(A stripy seed with a tiny root sticking out. Somebody on Veggie Survival Island must be missing it.)"
	await Game.say([["★ Heirloom Seed! (%d/%d)" % [n, SEEDS.size()], "It's warm and it wriggles a little." + extra]])
	if n >= SEEDS.size() and Game.flag("sq_seeds") and granny:
		granny.important = true


# ------------------------------------------------------------------ Granny Allium

func _talk_granny(_f) -> void:
	if Game.flag("sq_seeds_done"):
		Game.say([["Granny Allium", ["Look at my seedlings! *sniff* No, these are happy tears. Onion tears. Same thing.", "That one's a sky-turnip. It grows UP. Very up. We'll need a ladder.", "Six seeds from six places. They argue at night. Very relatable."].pick_random()]])
		return
	if not Game.flag("sq_seeds"):
		await Game.say([
			["Granny Allium", "Oh, a visitor! *sniff* Sorry dear, I'm an onion. Everybody cries around me."],
			["Granny Allium", "I'm crying for real today though. The volcano burped last week and blew my heirloom seeds right out of their pouch!"],
			["Granny Allium", "Six seeds, older than me. And I'm VERY old. I remember when the volcano was a hill."],
			["Granny Allium", "Kernel Cobb saw them fly. Two stayed on our island, the rest went out to sea. Spearington, Monkeyshine, Spike Sands, that disco place..."],
			["Granny Allium", "You've got a boat. Would you bring them home, dear? They glitter a bit. Seeds do that when they're nervous."],
		])
		Story.start_quest("seeds")
		granny.important = found() >= SEEDS.size()
		return
	var n := found()
	if n < SEEDS.size():
		var left: Array = []
		for i in SEEDS.size():
			if not Game.flag("seed_%d" % i):
				left.append(SEEDS[i][0])
		Game.say([["Granny Allium", "%d of %d seeds! Lovely. Kernel Cobb says one fell %s." % [n, SEEDS.size(), left.pick_random()]]])
		return
	await Game.say([
		["Granny Allium", "All SIX! Oh, come here, dear. *sniff* Don't mind the smell. It's a hug smell."],
		["★", "Granny plants the seeds in a neat row by her burrow. Six tiny sprouts pop up at once and wave."],
		["Granny Allium", "They like you! Here, I found this in the pouch too. Shiny rubbish. You young people like shiny rubbish."],
	])
	granny.important = false
	_grow_garden()
	await Story.give_shard("seeds")
	Game.add_glass(40)
	if Game.hud:
		Game.hud.toast("+40 {cur}", 2.5)
	Story.finish_quest("seeds")


func _grow_garden() -> void:
	if garden or isle == null:
		return
	garden = Node3D.new()
	garden.name = "SeedGarden"
	add_child(garden)
	var c := Vector2(isle.ROOT_V.x - 8.0, isle.ROOT_V.y - 9.0)
	var cols := [Color("ff9ec4"), Color("ffd23f"), Color("7fd8f0"), Color("e0453a"), Color("b48cf0"), Color("8fd14f")]
	for k in 6:
		var x := c.x + (k - 2.5) * 1.1
		var y: float = isle.height(x, c.y)
		Toon.box(garden, Vector3(0.9, 0.2, 0.9), Color("6b4423"), Vector3(x, y + 0.1, c.y), Vector3.ZERO, false)
		Toon.cyl(garden, 0.05, 0.06, 0.7, Color("4f9e3a"), Vector3(x, y + 0.5, c.y), Vector3.ZERO, false, 6)
		Toon.ball(garden, 0.22, cols[k], Vector3(x, y + 0.9, c.y), Vector3(1, 0.8, 1), true)


# ------------------------------------------------------------------ Chief Paprika

func _talk_paprika(_f) -> void:
	var name_p := "Chief Paprika"
	if Game.flag("sq_sauce_done"):
		Game.say([[name_p, ["Tony says the sauce is a HIT! Three tourists cried. Happy crying! Mostly!", "Pod Tribe Volcano Sauce: now international! Well. Inter-island. Same thing.", "We're hot stuff. Literally. Don't lick me."].pick_random()]])
		return
	if Game.flag("sauce_tony"):
		await Game.say([
			[name_p, "You're back! Did he like it? Did he CRY? Tell me he cried."],
			["Wren", "He said it tasted like 'a volcano that's angry at your tongue'. He's putting it on the menu."],
			[name_p, "HA! Pods are going global! Roots never got on a MENU. Here, a little thank-you. Don't spend it all on coconuts."],
		])
		paprika.important = false
		Game.add_glass(60)
		if Game.hud:
			Game.hud.toast("+60 {cur}", 2.5)
		Story.finish_quest("sauce")
		return
	if Game.flag("sauce_carry"):
		Game.say([[name_p, "The sauce goes to Tiki Tony at the resort on Spike Sands. East of here, then a bit south. Follow the smell of coconut."]])
		return
	await Game.say([
		[name_p, "Psst. Human. You sail around, yes? Meet people? Drink coconuts?"],
		[name_p, "Behold! Pod Tribe Volcano Hot Sauce! Brewed on the crater rim, aged in a pepper. Me. I'm the pepper."],
		[name_p, "There's a coconut man at the Spike Sands resort. Tiki Tony. His drinks are VERY mild. Tragically mild."],
		[name_p, "Take him this bottle. If he puts it on his menu, the whole sea will know the Pod Tribe's name!"],
		["★", "You got a bottle of Volcano Hot Sauce! The cork is sweating."],
	])
	Game.set_flag("sauce_carry")
	Story.start_quest("sauce")
	paprika.important = false


## side_resort.gd's _talk_tony() calls this first; true = handled.
static func tony_hook() -> bool:
	if not Game.flag("sauce_carry") or Game.flag("sauce_tony"):
		return false
	await Game.say([
		["Tiki Tony", "A delivery? From the VEGETABLES? They've never ordered so much as a coconut."],
		["★", "Tony takes one cautious sniff, then a very small taste."],
		["Tiki Tony", "...Oh. OH. That's... a volcano. That's a volcano that's angry at my tongue. I can hear colours."],
		["Tiki Tony", "Put it on the menu! 'The Eruption': coconut, umbrella, one drop of this. ONE. Tell the pepper she's a genius."],
	])
	Game.set_flag("sauce_tony")
	Game.flags.erase("sauce_carry")
	return true


# ------------------------------------------------------------------ the seed pickup

class Seed extends Node3D:
	const ToonC = preload("res://scripts/toon.gd")
	var idx := 0
	var owner_c
	var interact_radius := 2.4
	var t := 0.0
	var gem: Node3D

	func _ready() -> void:
		add_to_group("interactable")
		gem = Node3D.new()
		add_child(gem)
		var b := ToonC.ball(gem, 0.22, Color("c98a3a"), Vector3(0, 0.6, 0), Vector3(0.8, 1.15, 0.8), true)
		b.material_override = ToonC.mat(Color("e8a84a"), true, 0.6)
		ToonC.ball(gem, 0.08, Color("6cc04a"), Vector3(0.05, 0.9, 0), Vector3(1.6, 0.5, 0.8), false)
		ToonC.box(gem, Vector3(0.36, 0.05, 0.05), Color("7a4a26"), Vector3(0, 0.6, 0.17), Vector3.ZERO, false)

	func _process(delta: float) -> void:
		t += delta
		gem.position.y = sin(t * 2.4) * 0.12
		gem.rotation.y += delta * 1.6

	func get_prompt() -> String:
		return "Pick up: Heirloom Seed"

	func interact() -> void:
		remove_from_group("interactable")
		visible = false
		if owner_c and is_instance_valid(owner_c):
			await owner_c.picked(idx)
		queue_free()


func debug_views() -> Array:
	return []
