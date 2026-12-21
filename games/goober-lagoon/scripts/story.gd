extends RefCounted
## Shared, order-agnostic main story hub. All three Keeps call
##   await preload("res://scripts/story.gd").keep_cleared("galecrag"|"thornwood"|"embermaw")
## after their boss + payoff. It awards that Keep's Wind Sigil (flag
## "sigil_<id>"), points the objective at the Keeps still standing, and when
## all three are held raises the Gloam Citadel (flag "citadel_risen").
## Keeps open (flag "keeps_open") on the first visit to Windmere.

const KEEPS := ["galecrag", "thornwood", "embermaw"]
const NAMES := {
	"galecrag": "Galecrag Keep (far northeast)",
	"thornwood": "Thornwood Keep (far northwest)",
	"embermaw": "Embermaw Keep (far southeast)",
}
const SHORT := {"galecrag": "Galecrag (NE)", "thornwood": "Thornwood (NW)", "embermaw": "Embermaw (SE)"}
const CELLS := {"galecrag": Vector2i(4, 0), "thornwood": Vector2i(0, 0), "embermaw": Vector2i(4, 4)}
## FINAL agent: edit this text (and set the flag "citadel_found" etc.) once
## the hidden final island exists.
const CITADEL_OBJECTIVE := "The Sigils flew to the open sea southeast of Windmere. Sail there and bring Rook home!"
const ORDINAL := ["first", "second", "third"]


static func sigils() -> int:
	var n := 0
	for k in KEEPS:
		if Game.flag("sigil_" + k):
			n += 1
	return n


## Keeps not cleared yet, in a fixed order.
static func remaining() -> Array:
	var out: Array = []
	for k in KEEPS:
		if not Game.flag("sigil_" + k):
			out.append(k)
	return out


## "Galecrag (NE), Thornwood (NW) and Embermaw (SE)"
static func remaining_text(long: bool = false) -> String:
	var names: Array = []
	for k in remaining():
		names.append(NAMES[k] if long else SHORT[k])
	if names.is_empty():
		return ""
	if names.size() == 1:
		return names[0]
	return ", ".join(names.slice(0, names.size() - 1)) + " and " + names[-1]


## The objective that fits right now (used after Windmere and after each Keep).
static func objective() -> String:
	if Game.flag("citadel_risen"):
		return CITADEL_OBJECTIVE
	var left := remaining()
	if left.size() == 3:
		return "The Gloam Keeps are open! Find Rook: " + remaining_text()
	if left.size() == 1:
		return "Wind Sigils %d/3. One Keep left: %s" % [sigils(), remaining_text(true)]
	return "Wind Sigils %d/3. Keeps still standing: %s" % [sigils(), remaining_text()]


## Open the three Keeps (first visit to Windmere).
static func open_keeps() -> void:
	if Game.flag("keeps_open"):
		return
	Game.set_flag("keeps_open")


## Drop Squall's lines if he hasn't joined yet (any-order dialog).
static func cast(lines: Array) -> Array:
	if Game.flag("squall_joined"):
		return lines
	var out: Array = []
	for l in lines:
		if not str(l[0]).begins_with("Squall"):
			out.append(l)
	return out


## A Keep's boss and payoff are done: award its Wind Sigil.
static func keep_cleared(id: String) -> void:
	if Game.flag("sigil_" + id):
		return
	Game.set_flag("sigil_" + id)
	var n := sigils()
	# cine agent: a proper item-get moment (low hero shot, the Sigil floats up
	# over Wren's head, then a slow orbit while everyone talks)
	var Cine = load("res://scripts/cine.gd")
	var p = Game.player
	var sig: Node3D = null
	Cine.begin()
	if p != null and is_instance_valid(p) and not p.in_boat:
		var wp: Vector3 = p.global_position
		var fwd: Vector3 = p.model.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.BACK
		sig = _sigil_node(id)
		p.add_child(sig)
		sig.global_position = wp + fwd * 1.2 + Vector3(0, 0.3, 0)
		Cine.dolly(wp + fwd * 4.2 + Vector3(0, 0.7, 0), wp + fwd * 3.4 + Vector3(0, 0.9, 0), wp + Vector3(0, 1.6, 0), wp + Vector3(0, 2.1, 0), 2.4, 50.0, 44.0)
		var tw: Tween = sig.create_tween()
		tw.tween_property(sig, "global_position", wp + Vector3(0, 2.75, 0), 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		Sfx.play("glass", 0.05, 2.0)
		await Cine.hold(1.3)
		Cine.flash(_SIGIL_COL.get(id, Color("fff3a0")), 0.5, 0.6)
		load("res://scripts/fx.gd").light_burst(wp + Vector3(0, 2.75, 0), _SIGIL_COL.get(id, Color("fff3a0")))
		Cine.emote(p.model, "laugh", 1.6)
	Music.stinger("item_get")
	var lines: Array = [["★ Wind Sigil! (%d/3)" % n, "A disc of warm, humming light rises out of the Keep and settles into your hands. The Wind Sigil of %s!" % str(SHORT[id]).split(" ")[0]]]
	await Game.say(lines)
	lines = []
	if sig != null and is_instance_valid(p):
		var c0: Vector3 = p.global_position
		var a0: float = atan2(p.model.global_basis.z.x, p.model.global_basis.z.z)
		Cine.orbit(c0, 4.6, 1.7, a0 + 0.2, a0 + 1.3, 12.0, 50.0, 1.6)
	match n:
		1:
			lines.append(["Wren", "It's... warm. Like it's breathing. That's my first Sigil."])
			lines.append(["Old Rudder (from the shore)", "Wind Sigils. Your grandfather spoke of them. Three Keeps, three Sigils. Something about them being a KEY. ...He was very dramatic about it."])
		2:
			lines.append(["Wren", "That's my second Sigil! They're humming at each other."])
			lines.append(["Squall", "Great. Now they're SINGING. Nobody told me there'd be singing."])
		_:
			lines.append(["Wren", "That's all three Sigils!"])
	await Game.say(cast(lines))
	if sig != null and is_instance_valid(sig):
		# tucked into her bag (or, with all three, kept for the Citadel scene)
		var tw2: Tween = sig.create_tween()
		tw2.tween_property(sig, "scale", Vector3.ONE * 0.01, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		await Cine.hold(0.35)
		sig.queue_free()
	Cine.end()
	if n >= 3:
		await citadel()
	else:
		Game.set_objective(objective())


## All three Sigils: the Gloam Citadel rises.
static func citadel() -> void:
	Game.set_flag("citadel_risen")
	# cine agent: the three Sigils spin around Wren and streak away; then a
	# long look out to sea while the sky turns, thunder and lightning
	var Cine = load("res://scripts/cine.gd")
	var Fx = load("res://scripts/fx.gd")
	var p = Game.player
	Cine.begin()
	var ring: Node3D = null
	var wp: Vector3 = p.global_position if p != null and is_instance_valid(p) else Vector3.ZERO
	var cit := Vector3(160, 0, 160)
	var to_c := Vector3(cit.x - wp.x, 0, cit.z - wp.z).normalized()
	if to_c.length() < 0.1:
		to_c = Vector3.FORWARD
	if p != null and is_instance_valid(p):
		ring = Node3D.new()
		p.get_parent().add_child(ring)
		ring.global_position = wp + Vector3(0, 1.4, 0)
		for i in 3:
			var s := _sigil_node(KEEPS[i])
			ring.add_child(s)
			var a := i * TAU / 3.0
			s.position = Vector3(cos(a) * 1.6, 0, sin(a) * 1.6)
		var spin: Tween = ring.create_tween()
		spin.tween_property(ring, "rotation:y", TAU * 3.0, 2.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		Cine.orbit(wp, 5.5, 1.0, 0.0, 1.6, 2.6, 52.0, 1.5)
		Sfx.play("glass", 0.05, 2.0)
	await Cine.hold(2.3)
	Cine.shake(0.6, 1.2)
	Cine.flash(Color(1, 1, 1), 0.7, 0.7)
	Cine.sting("danger")
	Sfx.play("thunder")
	Sfx.play("explosion", 0.0, -6.0)
	if ring != null and is_instance_valid(ring):
		var up: Tween = ring.create_tween()
		up.tween_property(ring, "global_position", wp + to_c * 90.0 + Vector3(0, 60, 0), 1.2).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		up.tween_callback(ring.queue_free)
		Cine.track(ring)
	if Game.hud:
		Game.hud.toast("The whole sea rumbles...", 4.0)
	await Game.say(cast([
		["★", "The three Sigils lift out of your bag and spin around you, faster and faster... then shoot off into the sky like shooting stars."],
	]))
	# look out to sea, toward the Citadel's water: the sky darkens, lightning
	Cine.grade(Color("2a1450"), 0.32, 2.5)
	Cine.dolly(wp - to_c * 5.0 + Vector3(0, 3.0, 0), wp - to_c * 3.0 + Vector3(0, 2.6, 0), wp + to_c * 120.0 + Vector3(0, 14, 0), wp + to_c * 120.0 + Vector3(0, 8, 0), 10.0, 50.0, 36.0)
	if p != null and is_instance_valid(p):
		Cine.turn(p.model, wp + to_c * 10.0)
	Cine.flash(Color("d8c8ff"), 0.4, 0.5)
	Cine.shake(0.35, 0.8)
	await Game.say(cast([
		["★", "Far across the sea, the water boils. Something huge and dark rises out of the waves, wrapped in Gloam and lightning."],
	]))
	Sfx.play("thunder")
	Cine.flash(Color("d8c8ff"), 0.35, 0.4)
	# Wren in close-up for her line, everyone else over her shoulder out to sea
	var sea := func() -> void:
		Cine.dolly(wp - to_c * 3.5 + Vector3(0, 2.4, 0) + to_c.cross(Vector3.UP) * 1.2, wp - to_c * 2.5 + Vector3(0, 2.2, 0) + to_c.cross(Vector3.UP) * 1.0, wp + to_c * 120.0 + Vector3(0, 8, 0), wp + to_c * 120.0 + Vector3(0, 6, 0), 8.0, 46.0, 40.0)
	var wren := func() -> void:
		if p != null and is_instance_valid(p):
			Cine.face(p.model, 2.4, 1.15, 0.4)
	Cine.auto({"Wren": wren, "*": sea})
	await Game.say(cast([
		["Old Rudder", "...The Gloam Citadel. Alder said it would come back. I hoped he was wrong. He was never wrong. It was INFURIATING."],
		["Squall", "Okay, I'll say it. That is the scariest castle I've ever seen. And I've seen YOUR boat's paint job."],
		["Wren", "Rook's in there. I know it. The Sigils went straight for it."],
		["Old Rudder", "Then we follow them. Hold on to something, girl. And seagull... hold on to HER."],
	]))
	Cine.end()
	Game.set_objective(CITADEL_OBJECTIVE)


## cine agent: the glowing Wind Sigil disc used by the Sigil-get and Citadel scenes.
const _SIGIL_COL := {"galecrag": Color("8fe3ef"), "thornwood": Color("9be86a"), "embermaw": Color("ffb84a")}


static func _sigil_node(id: String) -> Node3D:
	var Toon = load("res://scripts/toon.gd")
	var c: Color = _SIGIL_COL.get(id, Color("fff3a0"))
	var root := Node3D.new()
	root.name = "SigilFx"
	var disc: MeshInstance3D = Toon.ball(root, 0.42, c, Vector3.ZERO, Vector3(1, 1, 0.22), false)
	disc.material_override = Toon.mat(c, false, 2.2)
	var core: MeshInstance3D = Toon.ball(root, 0.2, Color("fffbe8"), Vector3(0, 0, 0.06), Vector3(1, 1, 0.3), false)
	core.material_override = Toon.mat(Color("fffbe8"), false, 3.0)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 2.0
	l.omni_range = 5.0
	root.add_child(l)
	# a slow spin once it's in the tree
	root.ready.connect(func() -> void:
		var t2 := root.create_tween().set_loops()
		t2.tween_property(disc, "rotation:y", TAU, 2.0).from(0.0))
	return root


# ====================================================================== side content
## Side quests, Health Gem shards and completion. The HUD reads these:
##   Story.side_quests()        -> Array of {id, title, giver, where, state, text}
##                                 state: "active" | "done" (quests not started yet are left out)
##   Story.shards()             -> Gem Shards found in total
##   Story.shard_pieces()       -> 0..3 toward the next Health Gem
##   Story.completion()         -> {"percent": int, "parts": [{"label", "have", "total"}]}
##   Story.completion_percent() -> int 0..100
## Flags: sq_<id> (started), sq_<id>_done, shard_<id>, cos_<id> (hat owned);
## Game.flags["cosmetic_worn"] is the hat id Wren wears ("" = none).

## [id, title, giver, where, hint while active, line when done]
const SIDE_QUESTS := [
	["lighthouse", "The Dark Lighthouse", "Keeper Wick", "Glimmer Point (south of Windmere)", "Wick's lamp is out. Fetch the Glowshroom from the top of the Sentinel Spire (north-east of Windmere). Long climb? Maple at its foot can help your stamina.", "The Glimmer Point light shines again."],
	["climb", "The Long Climb", "Maple the Mountaineer", "Sentinel Spire / Hollow Crag", "Maple says: climb the inside of the Hollow Crag (south-west of Windmere) and ring the bell on its rim. Then come back to her.", "Maple gave you a Stamina Vessel."],
	["chart", "The Hermit's Riddle", "Hermit Brine", "Driftwood Key (north of Windmere)", "Hermit Brine lives in a cave half way up his cliff. Answer his riddle for a treasure chart.", "Brine gave you his treasure chart."],
	["dig", "X Marks the Spot", "Treasure Chart", "Skull Sandbar (west of Windmere)", "The chart shows a skull-shaped sandbar west of Windmere, on the way to Kelpie Cove. Find the X and dig ({interact}).", "Treasure dug up!"],
	["sunken", "Sunken Lights", "Old Rudder", "the open sea", "Glowing rings on the water mean sunken treasure. Sail Old Rudder over them. (Three are out there, between the islands.)", "All three sunken treasures hauled up."],
	["bandit", "Monkey Business", "Queen Cocoletta", "Monkeyshine Isle", "A golden monkey named Bandit stole the Queen's crown. Catch him! (Watch out for banana peels.)", "The Queen's crown is back on her head."],
	["volley", "Spike Sands Challenger", "Coach Honk", "Spike Sands", "Team up with Otto the otter on the challenge court and beat a team. First to 5!", "Spike Sands champion!"],
	["whiskers", "Where's Whiskers?", "Nettie the Courier", "Gullhaven / the Old Aqueduct", "Nettie's cat Whiskers stowed away on a boat and was seen on top of the Old Aqueduct, far west. Fetch her home.", "Whiskers is home, and smug about it."],
	["letters", "Forty Years of Letters", "Hermit Brine", "Driftwood Key / Glimmer Point", "Carry Brine's letter to Keeper Wick at Glimmer Point, then bring Wick's reply back to Brine.", "Brine and Wick are still arguing. Happily."],
	["lamplighter", "The Lamplighter", "Lamplighter Lou", "Windmere plaza (at night)", "Lou's ladder broke. At night, light the four lamps round Windmere's plaza, then tell Lou.", "Windmere's lamps glow every night."],
	["conch", "The Gale Conch", "Old Moonbeam", "Echo Grotto / Glimmer Point", "Fetch Grandpa Alder's conch from the rock in the Echo Grotto (east of Windmere), then bring it to Old Moonbeam at Glimmer Point at night.", "The Gale Conch calls the wind."],
	["veggie", "The Ember Feast", "Chief Tuberius", "Veggie Survival Island", "Fetch the Ember Pot from Lookout Morel on the volcano rim.", "The three tribes feasted together."],
	["pickle", "Pickleball Open", "Pickle Pete", "Spike Sands (east courts)", "Beat a captain at singles on Pickle Pete's challenge court. First to 5. Run under the green ring.", "You won at the Pickleball Open!"],
	["cave", "The Whispering Cave", "Old Moonbeam", "Hollow Crag", "Inside the Hollow Crag one wall hums louder than the others. Bombs might help.", "You found the Whispering Cave."],
	["pearls", "The Disco Pearls", "The Disco Dolphins", "Dolphin Disco Isle and Pearl Point", "Seven Disco Pearls hide round Dolphin Disco Isle: climb the Glitter Tower against the clock, touch all 8 neon rings, cross the Beat Bridge on the beat, race Zippy down the boardwalk, wake the Glitter Geysers with Spout, pound the drums in the Bass Drum Vault... and one is a secret. Found {pearls}/7.", "All 7 Disco Pearls found! The Disco Dolphins gave you the Mirror Ball Cap."],
	["disco", "Glow Tiles", "Glitter Gus", "Dolphin Disco Isle (south of Windmere)", "On Dolphin Disco Isle's dance floor, step on the GOLD tile before it fades. Hit 7 of 10. Talk to Gus to play.", "You're a disco dynamo!"],
	["trivia", "Brain Sprouts!", "Quizmaster Portobello", "Veggie Survival Island (south beach stage)", "Win a Brain Sprouts! quiz match (first to 3 points). Talk to Portobello on the south beach stage to play.", "Brain Sprouts champion! (Play again any time for {cur}.)"],
	["seeds", "The Heirloom Seeds", "Granny Allium", "Veggie Survival Island and the islands round it", "Find Granny Allium's six glittering seeds: two on Veggie Survival Island, one each on Spearington Isle, Monkeyshine, Spike Sands and Dolphin Disco Isle. Bring them to Granny.", "Granny's seed garden is sprouting. And arguing."],
	["sauce", "Hot Sauce Diplomacy", "Chief Paprika", "Veggie Survival Island / Spike Sands resort", "Carry the Pod Tribe's Volcano Hot Sauce to Tiki Tony at the Spike Sands resort, then tell Chief Paprika what he thought.", "'The Eruption' is on Tiki Tony's menu. The Pods are famous."],
	["zoo", "The Zoo Passport", "Tour Guide Tilly", "Puddlewick Zoo (north-west of Windmere)", "Get a stamp at every exhibit in Puddlewick Zoo and its Aquarium (poke, pet, wave or cheer at each). Show Tilly at the gate a full passport.", "Honorary Puddlewick Keeper!"],
	["deep", "Friends of the Deep", "Hummock the humpback", "the open sea (Sea Chart)", "Five gentle giants roam slow loops round the islands: Hummock the humpback (by Mushroom Atoll), Bluebell the blue whale (round Puddlewick Zoo), Mossback the garden turtle (round Gullhaven), Flapjack the manta (round Tollbooth Isle) and Lolly the sunfish (by Bellbuoy Rock). Sail up and say hello to each ({interact} from the boat), then visit Hummock again.", "Hummock gave you the Spout Cap. The whole sea hums your name."],
	# isles agent (isles_fun.gd): the small islands' multi-step activities
	["hermits", "Hermit Housing", "Shelly Shellworth, Realtor", "Snapjack Shoal", "Three shivering hermit crabs need new shells: small, medium and big. The empty shells are lying on the beach. Carry each to the crab it fits, then tell Shelly.", "Every hermit crab has a home. Shelly paid commission."],
	["bottlepost", "Bottle Post", "Cap'n Corky", "Bottle Beach, and the islands its bottles point to", "Follow Cap'n Corky's message bottles from island to island: a lonely palm, an island of lanterns, the biggest bird in the biggest bath... then back to Bottle Beach to dig.", "Cap'n Corky's treasure dug up on Bottle Beach."],
	["permit", "Permission to Sit", "Tollbooth Isle's bench", "Tollbooth Isle", "Sitting on Tollbooth Isle's bench needs a Permit. Bertie will only stamp it after Brenda, and Brenda only after Bertie. Perhaps the suggestion box can help?", "Double-stamped, and the best sit of your life."],
	["potion", "A Potion of Mild Fizz", "Sheila (Retired Sea Witch)", "Kelpie Cove", "Find a glowing snail, a starfish and some kelp on Kelpie Cove, and add them to Sheila's cauldron in rhyme order: \"Snail to glow, star to shine, kelp goes last to make it brine!\"", "The potion fizzed. Mildly."],
	["orrery", "The Drowned Orrery", "Old Rudder", "the whirlpool west of the Hollow Crag (B4)", "A whirlpool with a brass bell on it, west of the Hollow Crag. Sail (or swim) into it: there's a whole drowned star-tower down there, and something in it is counting.", "You beat Professor Octavo and read the Star-Keepers' Log. The Gloam came from a fallen star..."],   # dungeon_orrery.gd (dungeon2 agent)
	["ducklings", "Duck, Duck, Duckling", "The Duck", "Giant's Bathtub", "The Duck's four ducklings are lost round Giant's Bathtub (one paddled out to sea on a lily pad). Walk up to each one and lead it home.", "All four ducklings are home. The Duck gave you a hat. QUACK."],
	# islandcontent agent (isle_extras_*.gd): multi-step extras on the custom islands
	["xt_dig", "Clicky's Treasure Dig", "Beachcomber Bea", "Spike Sands", "Walk Clicky the metal-detecting crab round Spike Sands. The faster he beeps, the closer the treasure. When he spins and goes BEEPBEEPBEEP, dig ({interact}). Six treasures are buried.", "All six treasures dug up. Clicky is a legend."],
	["xt_zoo", "The Escape Artists", "Keeper Pim", "Puddlewick Zoo", "Five animals have gone on 'holiday' around Puddlewick Zoo: a penguin, a flamingo, a goat, a tortoise and a capybara. Find each one and ask it nicely to go home, then tell Keeper Pim by the gate. She has hints.", "Everybody's home. Keeper Pim gave you the signed WANTED poster."],
	# veggie rescue (veggie_rescue.gd): {vrhome} = groups home so far
	["vrescue", "Stranded Veggies", "Granny Allium", "Veggie Survival Island and the open sea", "A storm blew ten groups of sprouts off Veggie Survival Island. Find them camping on far-off beaches or clinging to sea buoys, ask them home and bring them to Granny Allium. She marks some on your Sea Chart. Stranded veggies: {vrhome}/10 home.", "Stranded veggies: 10/10 home! The whole archipelago threw them a party."],
	# Cloudperch Sky Market quests (sky_island.gd, sky_flotilla.gd, sky_quests.gd)
	["sky_flotilla", "Carrier Flotilla Raid", "Commander Kazoo", "Battle Zone (Fort Turtlebury)", "Take Barnaby's Biplane north to the Battle Zone above Fort Turtlebury and blast all 11 radar towers, flak cannons, and escort blimps on the Honking Armada's Aircraft Carrier Flotilla!", "The Carrier Flotilla surrendered in a shower of fireworks! Commander Kazoo salutes your wings."],
	["sky_taxi", "Avian Air Taxi", "Admiral Duckworth", "Cloudperch Market (high above Windmere)", "Ferry eccentric bird passengers from Cloudperch Sky Market to their holiday islands below! Fly through the glowing drop-off parachute ring (or land gently) to deliver 3 fares.", "Three VIP bird fares delivered in style! Admiral Duckworth awarded you the Sky Taxi Crown and Golden Propeller."],
	["sky_rings", "Falco's Sky Ring Course", "Sir Falco McCloud", "Cloudperch Market", "Fly through all 12 golden aerial rings weaving around Cloudperch and Windmere's cathedral spire. Pull off Barrel Rolls or Loops through rings for bonus time!", "You conquered Falco's Sky Ring Course! Even Sir Falco admitted you're pretty smooth."],
	# Sky Whale, Sunken Lagoon, Baron von Honk & Goober GP (sky_whale.gd, sub_lagoon.gd, sky_chaos.gd, goober_gp.gd)
	["sky_whale", "Moby Cloud's Sky-Lighthouse", "Hermit Barnacle Bob", "Flying Sky Whale (high above the sea)", "Land Barnaby's biplane (or hang-glide from Cloudperch!) onto the roaming Giant Flying Sky Whale and visit Hermit Barnacle Bob by his crooked sky-lighthouse!", "You befriended Hermit Barnacle Bob aboard Moby Cloud and earned his prized Sky Captain's Cap!"],
	["sunken_lagoon", "The Sunken Lagoon Reef", "Professor Octavius", "Windmere West Harbor (Yellow Submarine)", "Board the USS Goober Yellow Submarine north of Dulcie's Dock, dive into the Sunken Reef, salvage absurd treasures, and pop King Pinch-a-Kraken's 5 glowing suction cups!", "King Pinch-a-Kraken put on cool shades and turned friendly! The Atlantis Tiki Lounge salutes Captain Wren."],
	["baron_honk", "Duel Baron von Honk", "Commander Kazoo", "Northern Sky (above Puddlewick Zoo)", "Take Barnaby's biplane up into the northern skies and out-fly the crimson triplane ace Baron von Honk (dodge his cream pies and land 12 hits)!", "Baron von Honk parachuted away in polka-dots! The skies of Goober Lagoon are safe."],
	["goober_gp", "Goober Grand Prix", "Captain Jet-Skid", "South of Windmere (Goober GP Marina)", "Race 2 thrilling laps on a Turbo Jet-Ski through 12 ocean booster gates, pulling off 360 ramp flips and firing Mystery Crate items against 3 wacky rivals!", "You conquered the Goober Grand Prix across the waves!"],
	# Goober Solar System space quests (space_xwing.gd, space_prince.gd, space_galaxy.gd)
	["little_prince", "Asteroid B-613", "The Little Prince", "Outer Space (via Tiny X-Wing on Gullhaven)", "Launch Red-Goober 5 from Gullhaven into orbit, land on the curved Asteroid B-613, walk 360° around the tiny planet, compliment The Rose, tame The Golden Fox, and chat with The Little Prince!", "You befriended The Little Prince, The Rose, and The Golden Fox on Asteroid B-613!"],
	["galaxy_planet", "Tatoo-Hoth-Endor Prime", "Master Yogurts", "Outer Space (Star Wars Galaxy Planet)", "Fly your Tiny X-Wing to Tatoo-Hoth-Endor Prime, hang out at the Mos Goober Cantina with Star Wars & Star Trek icons, and climb the eastern lava catwalks to claim THE HIGH GROUND!", "IT'S OVER! You claimed THE HIGH GROUND and toured all five stitched biomes of Tatoo-Hoth-Endor Prime!"],
]

## Dolphin Disco Isle's Disco Pearls (disco_pearls.gd), flags dp_<id>.
const DISCO_PEARLS := ["tower", "rings", "beat", "secret", "spout", "race", "pound"]

## Gem Shard sources. 4 shards = +1 Health Gem; keep the count a multiple
## of 4 (20 shards = 5 Gems). economy_steps.gd checks each id has a source.
const SHARDS := ["lighthouse", "sentinel", "ledge", "dig", "sunken", "bandit", "volley", "cave", "aqueduct", "treetop", "lamplighter", "windmill", "disco", "gk_chimney", "tw_sprouts", "em_vault", "trivia", "seeds", "zoo", "pickle"]
## Every Gem Container flag in the game (for completion).
const CONTAINERS := ["c_home_windmill", "c_embermaw", "c_galecrag", "c_thornwood", "c_isle_0_2", "c_isle_3_0", "isle_1_3", "c_sec_0_1", "mk_container", "c_shop", "c_hoofbeat", "c_orrery", "c_cats"]
## Out-of-the-way treasure chests (chest ids) counted by completion():
## Rook's stash, the Keep ledge secrets, the veggie tube and the battle wreck.
const SECRET_CHESTS := ["rook_stash", "gk_secret", "tw_secret", "vg_tube", "battle_wreck"]
## Hats: id -> [name, description]
const COSMETICS := {
	"monkey_hat": ["Monkey Crown", "A tiny golden fez with a banana on top. Monkeys bow when they see it."],
	"visor": ["Champion's Visor", "The Spike Sands champion's visor. Smells faintly of fishsticks."],
	"pennant": ["Sea Dog Cap", "A salty captain's cap with a little pennant, from the Echo Grotto. Smells of seaweed."],
	"cat_ears": ["Whisker Ears", "A headband with fuzzy cat ears, from Nettie. Whiskers chewed one ear. It adds character."],
	"feather_cap": ["Gull Feather Cap", "A cap stuck with gull feathers, from the top of Driftwood Key. Squall pretends not to notice."],
	"keeper_cap": ["Keeper's Cap", "Wick's spare lighthouse cap. Its little lamp glows at night."],
	"spout_cap": ["Spout Cap", "A squishy blue whale beanie with a little white spout on top, from Hummock. It hums when it's windy."],
	"skimmer": ["Skimmer Bandana", "Mo's lucky stone-skipping bandana, for skipping ten. It's been washed. Once."],
	"bucket_hat": ["Champion's Bucket", "The Cactus Key Sandcastle Contest trophy: a little red bucket. Crabs salute it."],
	"beret": ["Painter's Beret", "Ines's spare beret. Everything you look at seems more meaningful."],
	"mirror_cap": ["Mirror Ball Cap", "A glittering mirror-ball beanie from The Disco Dolphins, for finding all seven Disco Pearls. Throws little sparkles on everything."],
	"duck_hat": ["Duckling Hat", "A small yellow rubber duck that sits on your head. A gift from The Duck. Peep."],
	"aviator_goggles": ["Ace Aviator Goggles", "A stitched brown WW1 leather flying cap with gleaming brass goggles, just like Captain Barnaby's!"],
	"sky_crown": ["Cloudperch Sky Crown", "A winged golden aviator crown awarded to the finest sky-taxi pilot above the clouds."],
	"whale_cap": ["Sky-Whale Sou'wester", "Hermit Barnacle Bob's lucky yellow storm cap from Moby Cloud's back. Smells faintly of clouds and sardines."],
}


static func quest_row(id: String) -> Array:
	for q in SIDE_QUESTS:
		if q[0] == id:
			return q
	return []


static func quest_state(id: String) -> String:
	if Game.flag("sq_%s_done" % id):
		return "done"
	if Game.flag("sq_" + id):
		return "active"
	return "hidden"


static func side_quests() -> Array:
	var out: Array = []
	for q in SIDE_QUESTS:
		var st := quest_state(q[0])
		if st == "hidden":
			continue
		out.append({"id": q[0], "title": q[1], "giver": q[2], "where": q[3], "state": st, "text": Game.fmt(str(q[4] if st == "active" else q[5]).replace("{pearls}", str(pearl_count())).replace("{vrhome}", str(veggies_home())))})
	return out


## Start a side quest (once). Toasts and points at the journal.
static func start_quest(id: String) -> void:
	if Game.flag("sq_" + id) or Game.flag("sq_%s_done" % id):
		return
	Game.set_flag("sq_" + id)
	var q := quest_row(id)
	if Game.hud and not q.is_empty():
		Game.hud.toast("New side quest: %s  (see the Journal %s)" % [q[1], Game.btn("menu")], 4.0)


static func finish_quest(id: String) -> void:
	if Game.flag("sq_%s_done" % id):
		return
	Game.set_flag("sq_" + id)
	Game.set_flag("sq_%s_done" % id)
	var q := quest_row(id)
	if Game.hud and not q.is_empty():
		Game.hud.toast("Side quest complete: " + str(q[1]), 4.0)


## Stranded veggie groups brought home (veggie_rescue.gd, flag vr_groups).
static func veggies_home() -> int:
	var n := 0
	var raw = Game.flags.get("vr_groups", [])
	if raw is Array:
		for g in raw:
			if g is Dictionary and int((g as Dictionary).get("st", 0)) == 2:
				n += 1
	return n


static func pearl_count() -> int:
	var n := 0
	for id in DISCO_PEARLS:
		if Game.flag("dp_" + id):
			n += 1
	return n


static func shards() -> int:
	var n := 0
	for s in SHARDS:
		if Game.flag("shard_" + s):
			n += 1
	return n


static func shard_pieces() -> int:
	return shards() % 4


## Award the Gem Shard from source `id` (once). Every 4th shard adds a Health Gem.
static func give_shard(id: String) -> void:
	if Game.flag("shard_" + id):
		return
	Game.set_flag("shard_" + id)
	var n := shards()
	Music.stinger("item_get")
	Game.rumble(0.4, 0.2, 0.3)
	if n % 4 == 0:
		Game.add_container()
		await Game.say([["★ Gem Shard! (4/4)", "The four shards click together into a whole Health Gem! Your Health Gems went up by one, and you're fully healed!"]])
	else:
		await Game.say([["★ Gem Shard! (%d/4)" % (n % 4), "A sliver of a Health Gem. Find %d more to make a whole one." % (4 - n % 4)]])


static func give_cosmetic(id: String) -> void:
	if Game.flag("cos_" + id):
		return
	Game.set_flag("cos_" + id)
	Music.stinger("item_get")
	var c: Array = COSMETICS.get(id, [id, ""])
	Game.flags["cosmetic_worn"] = id
	refresh_hat()
	await Game.say([["★ New hat!", "You got the %s! %s\n(Wren puts it on right away. Swap hats at the hat stand in Wren's house.)" % [c[0], c[1]]]])


## Maple's reward: +25 max stamina per vessel (flag stamina_vessels, applied on load by side_content.gd).
static func give_stamina_vessel() -> void:
	Game.flags["stamina_vessels"] = int(Game.flags.get("stamina_vessels", 0)) + 1
	Game.request_save()
	Game.max_stamina = 100.0 + 25.0 * float(int(Game.flags["stamina_vessels"]))
	Game.stamina = Game.max_stamina
	Game.stats_changed.emit()
	Music.stinger("item_get")
	await Game.say([["★ Stamina Vessel!", "Your stamina wheel grew! You can climb and sprint for longer."]])


static func stamina_vessels() -> int:
	return int(Game.flags.get("stamina_vessels", 0))


static func cosmetics_owned() -> Array:
	var out: Array = []
	for k in COSMETICS:
		if Game.flag("cos_" + k):
			out.append(k)
	return out


static func worn_hat() -> String:
	return str(Game.flags.get("cosmetic_worn", ""))


static func refresh_hat() -> void:
	load("res://scripts/side_cosmetics.gd").apply()


## Completion: Sigils, Gem Containers, Gem Shards, side quests, golden
## coconuts, monkey friends, Gale Feathers, hats, ship upgrades, secret
## chests, islands, Rook rescued.
static func completion() -> Dictionary:
	var parts: Array = []
	parts.append({"label": "Wind Sigils", "have": sigils(), "total": 3})
	var cont := 0
	for c in CONTAINERS:
		if Game.flag(c):
			cont += 1
	parts.append({"label": "Gem Containers", "have": cont, "total": CONTAINERS.size()})
	parts.append({"label": "Gem Shards", "have": shards(), "total": SHARDS.size()})
	var sq := 0
	for q in SIDE_QUESTS:
		if Game.flag("sq_%s_done" % q[0]):
			sq += 1
	parts.append({"label": "Side quests", "have": sq, "total": SIDE_QUESTS.size()})
	var coco := 0
	for i in 13:
		if Game.flag("mk_coco_%d" % i):
			coco += 1
	parts.append({"label": "Golden coconuts", "have": coco, "total": 13})
	var mk := 0
	for i in 6:
		if Game.flag("mk_friend_%d" % i):
			mk += 1
	parts.append({"label": "Monkey friends", "have": mk, "total": 6})
	var fe := 0
	for f in ["feather_crowley", "feather_mushroom", "feather_whale"]:
		if Game.flag(f):
			fe += 1
	parts.append({"label": "Gale Feathers", "have": fe, "total": 3})
	parts.append({"label": "Stamina Vessels", "have": mini(stamina_vessels(), 2), "total": 2})
	parts.append({"label": "Hats", "have": cosmetics_owned().size(), "total": COSMETICS.size()})
	var ups: Array = load("res://scripts/ship_upgrades.gd").UPGRADES
	var up_have := 0
	for u in ups:
		if Game.flag("ship_" + str(u[0])):
			up_have += 1
	parts.append({"label": "Ship upgrades", "have": up_have, "total": ups.size()})
	var sc := 0
	for c in SECRET_CHESTS:
		if Game.flag(c):
			sc += 1
	parts.append({"label": "Secret chests", "have": sc, "total": SECRET_CHESTS.size()})
	# the southern grid (rows 5-9) is mostly open sea: its squares don't count as islands
	var isl := 0
	for c in Game.visited:
		if (c as Vector2i).y < 5:
			isl += 1
	parts.append({"label": "Islands visited", "have": mini(isl, 25), "total": 25})
	parts.append({"label": "Rook rescued", "have": 1 if Game.flag("rook_rescued") else 0, "total": 1})
	var have := 0.0
	var tot := 0.0
	for p in parts:
		# the main story weighs more than the collectibles
		var w := 4.0 if str(p["label"]) in ["Wind Sigils", "Rook rescued"] else 1.0
		have += float(p["have"]) * w
		tot += float(p["total"]) * w
	return {"percent": clampi(int(floor(have / maxf(tot, 1.0) * 100.0)), 0, 100), "parts": parts}


static func completion_percent() -> int:
	return int(completion()["percent"])


## Where the story is, for NPC chatter: start | keeps | one | two | citadel | rescued
static func progress_tag() -> String:
	if Game.flag("rook_rescued"):
		return "rescued"
	if Game.flag("citadel_risen"):
		return "citadel"
	match sigils():
		0:
			return "keeps" if Game.flag("keeps_open") else "start"
		1:
			return "one"
		2:
			return "two"
	return "citadel"


## Story-progress reactions for town folk: REACT[npc][progress_tag()] -> line.
const REACT := {
	"portobello": {
		"one": "A Wind Sigil! I've added a question about it. Nobody knows the answer. Except you. That's cheating. Allowed, though.",
		"citadel": "That dark castle on the horizon has ruined our ratings. Everyone's watching IT instead of US.",
		"rescued": "Your brother's home! Bring him on the show! Siblings round! Ooh, I'll need new podiums.",
	},
	"oona": {
		"one": "One Sigil already! I knitted you a scarf to celebrate. ...You're already wearing a scarf. Now you have two.",
		"two": "Two Keeps, Wren! Marlo's been telling everyone he taught you EVERYTHING.",
		"citadel": "I can see that dark castle from my kitchen window. I've closed the curtains. Bring him home, love.",
		"rescued": "Both my grandchildren under one roof. Rook, wipe your feet. Wren, you too. Heroes still wipe their feet.",
	},
	"pim": {
		"one": "I'm selling Sigil-shaped pebbles now. They're regular pebbles. I squinted at them.",
		"citadel": "Everyone's scared of the big castle. Pebble sales are WAY up. Fear is good for business.",
		"rescued": "Rook's back! He owes me three {cur}. I've been keeping a list.",
	},
	"nettie": {
		"two": "I'm delivering mail to ALL the islands now. Everyone's asking about you. I charge extra for gossip.",
		"rescued": "Rook challenged me to a race. I let him win. That's what I'm telling people.",
	},
	"oats": {
		"keeps": "Gloam's woke up the Keeps, they say. The goats knew. Goats always know.",
		"one": "Heard you knocked over a whole Keep! The wheat's standing up straighter. Proud wheat.",
		"citadel": "Big dark castle in the sea, huh? The windmill's spinning backwards. I've decided not to think about it.",
		"rescued": "Your brother's home! I'm baking a pie. It's mostly turnip. It's a celebration turnip pie.",
	},
	"bea": {
		"one": "The bees made a honeycomb shaped like a Sigil. I didn't ask them to. They're showing off.",
		"citadel": "The bees won't leave the hive. Neither will I, frankly.",
		"rescued": "The bees voted to make you an honorary bee. Gary voted no. Gary always votes no.",
	},
	"pip": {
		"two": "Lambert climbed the windmill. He saw you fight a Keep from up there. He says 'baa'. He means 'wow'.",
		"rescued": "Is it true you rescued your brother? Could you rescue my sheep from the shed roof? Again?",
	},
	"honk": {
		"one": "HONK! A Keep fell! The tournament's doing a minute of silence! ...That's enough silence. HONK!",
		"citadel": "Big scary castle? We play ON. Spike Sands doesn't stop for doom. Or rain. Or crabs.",
		"rescued": "Bring your brother for doubles! Otto's been practicing his bite.",
	},
	"tony": {
		"citadel": "Big scary castle on the horizon? Bookings are DOWN. Have a coconut. Have two.",
		"rescued": "The hero's back! Drinks for your brother are on the house. Coconut. It's always coconut.",
	},
	"pete": {
		"one": "A Keep fell! The goats held a moment of silence. Then they ate the net.",
		"rescued": "Bring your brother for doubles! The Smash Seals have been asking. They're scared of you now.",
	},
	"lou": {
		"citadel": "I've lit every lamp twice tonight. That castle out there makes the dark feel darker.",
		"rescued": "I lit an extra lamp tonight. For your brother. Don't tell the council, it's not in the budget.",
	},
	"queen": {
		"one": "A Keep has fallen, I hear. My subjects held a parade. It was mostly screaming.",
		"citadel": "That dreadful castle! I've ordered my monkeys to throw coconuts at it. They can't reach. They're trying anyway.",
		"rescued": "Your brother is home! I shall knight him. With a banana. It's the royal custom.",
	},
	"canter": {
		"one": "A Keep, Wren! That's a CLEAR ROUND! The Colonel salutes you!",
		"citadel": "The horses are nervous about the castle. The Colonel is NOT nervous. The Colonel is sweating for other reasons.",
		"rescued": "Your brother's back! Does he ride? Everyone should ride. The Colonel insists. Politely. LOUDLY.",
	},
}


## A progress reaction line for `who` ("" if none fits right now).
static func react(who: String) -> String:
	var t: Dictionary = REACT.get(who, {})
	var tag := progress_tag()
	if t.has(tag):
		return str(t[tag])
	# fall back one step: "two" can use "one", "citadel" can use "two"
	var prev := {"two": "one", "citadel": "two"}
	if prev.has(tag) and t.has(prev[tag]):
		return str(t[prev[tag]])
	return ""


## `line`, or (half the time, when one fits) a story-progress reaction for `who`.
static func react_or(who: String, line: String) -> String:
	var r := react(who)
	return r if r != "" and randf() < 0.6 else line
