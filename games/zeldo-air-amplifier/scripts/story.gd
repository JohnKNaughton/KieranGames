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
	Music.stinger("item_get")
	var lines: Array = [["★ Wind Sigil! (%d/3)" % n, "A disc of warm, humming light rises out of the Keep and settles into your hands. The Wind Sigil of %s!" % str(SHORT[id]).split(" ")[0]]]
	match n:
		1:
			lines.append(["Wren", "It's... warm. Like it's breathing. That's my first Sigil."])
			lines.append(["Crankshaw (from the shore)", "Wind Sigils. Your grandfather spoke of them. Three Keeps, three Sigils. Something about them being a KEY. ...He was very dramatic about it."])
		2:
			lines.append(["Wren", "That's my second Sigil! They're humming at each other."])
			lines.append(["Squall", "Great. Now they're SINGING. Nobody told me there'd be singing."])
		_:
			lines.append(["Wren", "That's all three Sigils!"])
	await Game.say(cast(lines))
	if n >= 3:
		await citadel()
	else:
		Game.set_objective(objective())


## All three Sigils: the Gloam Citadel rises.
static func citadel() -> void:
	Game.set_flag("citadel_risen")
	if Game.rig and Game.rig.has_method("shake"):
		Game.rig.shake(1.0)
	Sfx.play("thunder")
	Sfx.play("explosion", 0.0, -6.0)
	if Game.hud:
		Game.hud.toast("The whole sea rumbles...", 4.0)
	await Game.say(cast([
		["★", "The three Sigils lift out of your bag and spin around you, faster and faster... then shoot off into the sky like shooting stars."],
		["★", "Far across the sea, the water boils. Something huge and dark rises out of the waves, wrapped in Gloam and lightning."],
		["Crankshaw", "...The Gloam Citadel. Alder said it would come back. I hoped he was wrong. He was never wrong. It was INFURIATING."],
		["Squall", "Okay, I'll say it. That is the scariest castle I've ever seen. And I've seen YOUR boat's paint job."],
		["Wren", "Rook's in there. I know it. The Sigils went straight for it."],
		["Crankshaw", "Then we follow them. Hold on to something, girl. And seagull... hold on to HER."],
	]))
	Game.set_objective(CITADEL_OBJECTIVE)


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
	["sunken", "Sunken Lights", "Crankshaw", "the open sea", "Glowing rings on the water mean sunken treasure. Sail Crankshaw over them. (Three are out there, between the islands.)", "All three sunken treasures hauled up."],
	["bandit", "Monkey Business", "Queen Cocoletta", "Monkeyshine Isle", "A golden monkey named Bandit stole the Queen's crown. Catch him! (Watch out for banana peels.)", "The Queen's crown is back on her head."],
	["volley", "Spike Sands Challenger", "Coach Honk", "Spike Sands", "Team up with Otto the otter on the challenge court and beat a team. First to 5!", "Spike Sands champion!"],
	["whiskers", "Where's Whiskers?", "Nettie the Courier", "Gullhaven / the Old Aqueduct", "Nettie's cat Whiskers stowed away on a boat and was seen on top of the Old Aqueduct, far west. Fetch her home.", "Whiskers is home, and smug about it."],
	["letters", "Forty Years of Letters", "Hermit Brine", "Driftwood Key / Glimmer Point", "Carry Brine's letter to Keeper Wick at Glimmer Point, then bring Wick's reply back to Brine.", "Brine and Wick are still arguing. Happily."],
	["lamplighter", "The Lamplighter", "Lamplighter Lou", "Windmere plaza (at night)", "Lou's ladder broke. At night, light the four lamps round Windmere's plaza, then tell Lou.", "Windmere's lamps glow every night."],
	["conch", "The Gale Conch", "Old Moonbeam", "Echo Grotto / Glimmer Point", "Fetch Grandpa Alder's conch from the rock in the Echo Grotto (east of Windmere), then bring it to Old Moonbeam at Glimmer Point at night.", "The Gale Conch calls the wind."],
	["veggie", "The Ember Feast", "Chief Tuberius", "Veggie Survival Island", "Fetch the Ember Pot from Lookout Morel on the volcano rim.", "The three tribes feasted together."],
	["pickle", "Pickleball Open", "Pickle Pete", "Spike Sands (east courts)", "Beat a captain at singles on Pickle Pete's challenge court. First to 5. Run under the green ring.", "You won at the Pickleball Open!"],
	["cave", "The Whispering Cave", "Old Moonbeam", "Hollow Crag", "Inside the Hollow Crag one wall hums louder than the others. Bombs might help.", "You found the Whispering Cave."],
	["disco", "Glow Tiles", "Glitter Gus", "BeeGee Island (south of Windmere)", "On BeeGee Island's dance floor, step on the GOLD tile before it fades. Hit 7 of 10. Talk to Gus to play.", "You're a disco dynamo!"],
	["trivia", "Brain Sprouts!", "Quizmaster Portobello", "Veggie Survival Island (south beach stage)", "Win a Brain Sprouts! quiz match (first to 3 points). Talk to Portobello on the south beach stage to play.", "Brain Sprouts champion! (Play again any time for {cur}.)"],
	["seeds", "The Heirloom Seeds", "Granny Allium", "Veggie Survival Island and the islands round it", "Find Granny Allium's six glittering seeds: two on Veggie Survival Island, one each on Spearington Isle, Monkeyshine, Spike Sands and BeeGee Island. Bring them to Granny.", "Granny's seed garden is sprouting. And arguing."],
	["sauce", "Hot Sauce Diplomacy", "Chief Paprika", "Veggie Survival Island / Spike Sands resort", "Carry the Pod Tribe's Volcano Hot Sauce to Tiki Tony at the Spike Sands resort, then tell Chief Paprika what he thought.", "'The Eruption' is on Tiki Tony's menu. The Pods are famous."],
	["zoo", "The Zoo Passport", "Tour Guide Tilly", "Puddlewick Zoo (north-west of Windmere)", "Get a stamp at every exhibit in Puddlewick Zoo and its Aquarium (poke, pet, wave or cheer at each). Show Tilly at the gate a full passport.", "Honorary Puddlewick Keeper!"],
]

## Gem Shard sources. 4 shards = +1 Health Gem; keep the count a multiple
## of 4 (20 shards = 5 Gems). economy_steps.gd checks each id has a source.
const SHARDS := ["lighthouse", "sentinel", "ledge", "dig", "sunken", "bandit", "volley", "cave", "aqueduct", "treetop", "lamplighter", "windmill", "disco", "gk_chimney", "tw_sprouts", "em_vault", "trivia", "seeds", "zoo", "pickle"]
## Every Gem Container flag in the game (for completion).
const CONTAINERS := ["c_home_windmill", "c_embermaw", "c_galecrag", "c_thornwood", "c_isle_0_2", "c_isle_3_0", "isle_1_3", "c_sec_0_1", "mk_container", "c_shop", "c_hoofbeat"]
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
		out.append({"id": q[0], "title": q[1], "giver": q[2], "where": q[3], "state": st, "text": Game.fmt(q[4] if st == "active" else q[5])})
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
	parts.append({"label": "Islands visited", "have": mini(Game.visited.size(), 25), "total": 25})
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
