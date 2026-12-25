extends RefCounted
## TRIVIA SURVIVAL ISLAND — 16 Weather Cards, 68 Conditional Night Encounters,
## & 6 Replayable Day-5 Rescue / Haunt Scenarios (Ravine + LOST + Survivor +
## Betrayal at House on the Hill + High-Stakes Trivia!).

# =================================================================== 16 WEATHER CARDS
# Rolled at start of NIGHT and carried over into the next DAY!
# Mostly mild/cosmetic charm, with 6 tactical weather hazards where Poncho (+1 Def) shines.
const WEATHERS := [
	{"id": "rose_breeze", "name": "Rosewater Breeze", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Soft hibiscus-scented trade winds drift across the lagoon. Purely peaceful."},
	{"id": "golden_winds", "name": "Golden Trade Winds", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Warm amber breezes rattle the palm fronds. Everyone rests comfortably."},
	{"id": "lavender_dusk", "name": "Lavender Twilight", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "A dreamy pastel violet haze blankets the sky. A gorgeous evening."},
	{"id": "fireflies", "name": "Firefly Lanterns", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Thousands of warm golden fireflies dance across every trail."},
	{"id": "rainbow", "name": "Double Pastel Rainbow", "cosmetic": false, "dmg": 0, "heal_all": 1, "tag": "Blessing",
		"desc": "Twin pastel rainbows arch from caldera to coral! Every survivor restores +1 HP!"},
	{"id": "shooting_stars", "name": "Meteor Shower", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Silvery shooting stars streak over the ocean. Make a wish for rescue!"},
	{"id": "sea_mist", "name": "Velvet Sea Mist", "cosmetic": true, "dmg": 0, "tag": "Mild",
		"desc": "Cool pearl mist curls up from the surf, muffling distant footsteps."},
	{"id": "sunshower", "name": "Gentle Sunshower", "cosmetic": true, "dmg": 0, "tag": "Mild",
		"desc": "Warm sparkling droplets fall under clear skies. Refreshing and harmless."},
	{"id": "cicadas", "name": "Cicada Symphony", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Rhythmic island cicadas hum lullabies through the bamboo and banyans."},
	{"id": "biolume", "name": "Bioluminescent Tide", "cosmetic": false, "dmg": 0, "coastal_bonus": true, "tag": "Bonus",
		"desc": "Electric-mint plankton glows along the shore! Survivors on coast/beach nodes heal +1 HP!"},
	# ---- 6 Tactical Weather Hazards (Poncho gives +1 Weather Defense!) ----
	{"id": "monsoon", "name": "Tropical Monsoon", "cosmetic": false, "dmg": 1, "tag": "Weather -1 HP",
		"desc": "Sheets of warm rain lash the island! All survivors take 1 Weather damage (blocked by Poncho!)."},
	{"id": "cyclone", "name": "Howling Cyclone", "cosmetic": false, "dmg": 2, "tag": "Weather -2 HP",
		"desc": "Fierce island squalls rip through camp! Take 2 Weather damage (Poncho cuts by 1, Jungle/Bunker cuts by 1!)."},
	{"id": "ashfall", "name": "Volcanic Ashfall", "cosmetic": false, "dmg": 1, "biomes": ["volcano", "cliff", "ruins", "waterfall"], "tag": "Highland -1 HP",
		"desc": "Warm gray ash drifts off Ember Caldera! High-elevation nodes take 1 Weather damage (blocked by Poncho!)."},
	{"id": "heatwave", "name": "Scorching Heatwave", "cosmetic": false, "dmg": 1, "biomes": ["beach", "coast", "volcano", "cliff"], "tag": "Exposed -1 HP",
		"desc": "Blistering humidity bakes exposed shores & cliffs! Take 1 Weather damage unless shaded in Jungle/Falls/Bunker or wearing Poncho!"},
	{"id": "magnetic_fog", "name": "Eerie Magnetic Fog", "cosmetic": false, "dmg": 0, "mystery_boost": true, "tag": "LOST Anomaly",
		"desc": "Compasses spin wildly as a low hum vibrates from The Hatch! Strange island encounters stir tonight..."},
	{"id": "squall", "name": "Midnight Salt Squall", "cosmetic": false, "dmg": 1, "biomes": ["beach", "coast", "marsh"], "tag": "Shore -1 HP",
		"desc": "Whitecap spray floods coastal camps! Beach, coast & marsh nodes take 1 Weather damage (blocked by Poncho!)."},
]

# =================================================================== 6 DAY-5 RESCUE / HAUNT SCENARIOS
# Revealed on Morning of Day 5 (Betrayal at House on the Hill style!)
# Clearly tracked in the top Rescue Goal banner & Scenario Details card!
const SCENARIOS := [
	{
		"id": "signal_beacons", "name": "THE THREE SIGNAL BEACONS", "min_players": 1,
		"subtitle": "Cooperative Race • Rescue at Signal Bluffs on Day 15+",
		"rescue_node": "signal_cliff", "target_nodes": ["signal_cliff", "volcano_rim", "driftwood_point"],
		"goal_count": 3,
		"summary": "A search plane sweeps the horizon on Day 15! Before Day 15+, survivors must light ALL 3 Signal Beacons at Signal Bluffs, Ember Caldera, and Driftwood Point (by answering correctly during Forage or lighting a Signal Flare there!). Once all 3 are lit, EVERYONE alive standing on Signal Bluffs on Day 15+ escapes!",
		"twist": "Watch the clock: if you're stranded across the island on Day 15, the rescue chopper leaves without you!",
	},
	{
		"id": "divided_tribes", "name": "DIVIDED TRIBES: CORAL vs. MINT", "min_players": 2,
		"subtitle": "House on the Hill Rivalry • Only ONE Tribe Boards the Raft!",
		"rescue_node": "wreckage_beach", "target_nodes": ["ancient_temple", "dharma_bunker", "wreckage_beach"],
		"goal_count": 10,
		"summary": "Survivors split into two rival Tribes: CORAL TRIBE vs. MINT TRIBE! Only ONE rescue raft lands at Wreckage Beach on Day 15+. Every correct Trivia answer earns +1 Tribe Star (and +2 Stars at Sunstone Ruins or The Hatch!). On Day 15+, the Tribe with MORE Stars claims the raft and escapes — the rival Tribe is stranded!",
		"twist": "Do you share food with the rival tribe to survive tonight, or let them starve so your Tribe wins the raft?",
	},
	{
		"id": "hatch_protocol", "name": "THE HATCH PROTOCOL (4-8-15-16-23-42)", "min_players": 1,
		"subtitle": "LOST Co-op Mystery • Submarine Rescue at Coral Lagoon!",
		"rescue_node": "coral_reef", "target_nodes": ["dharma_bunker", "misty_falls", "ancient_temple"],
		"goal_count": 6,
		"summary": "The buried computer inside The Hatch Bunker is destabilizing the island's magnetic field! Collectively enter 6 Stabilization Codes by answering Trivia correctly at The Hatch Bunker, Emerald Falls, or Sunstone Ruins. Once 6 codes are entered, a submarine surfaces at Coral Lagoon on Day 15+ to rescue all living survivors there!",
		"twist": "Until 6 codes are entered, night anomalies hit harder after Day 10 — coordinate your trivia strengths!",
	},
	{
		"id": "volcano_eruption", "name": "THE SINKING CALDERA", "min_players": 1,
		"subtitle": "Shrinking Island • Limited Coast Guard Cutter Seats!",
		"rescue_node": "driftwood_point", "target_nodes": ["driftwood_point"],
		"goal_count": 5,
		"summary": "Ember Caldera is erupting! Starting Day 6, every 2 days another outer node floods with lava (dealing 2 HP if you stay there!). Retreat toward Driftwood Point! On Day 15+, the Coast Guard Cutter arrives at Driftwood Point — survivors there with at least 4 personal Trivia Correct (or holding a Signal Flare) board and escape!",
		"twist": "Space gets tight fast — crowding onto safe nodes triggers intense group dilemmas!",
	},
	{
		"id": "golden_idols", "name": "THE GOLDEN IDOL YACHT", "min_players": 1,
		"subtitle": "Competitive-Coop Hybrid • Bribe Your Way Aboard!",
		"rescue_node": "coral_reef", "target_nodes": ["ancient_temple", "volcano_rim", "dharma_bunker"],
		"goal_count": 3,
		"summary": "A suspiciously fancy billionaire yacht anchors off Coral Lagoon on Day 15 — but demands proof of worth! Claim Ancient Idols by answering correctly at Sunstone Ruins, Ember Caldera, or The Hatch Bunker, OR earn 5+ personal Trivia Correct! On Day 15+, anyone at Coral Lagoon with an Idol OR 5+ Trivia Correct escapes!",
		"twist": "Players with an Idol automatically rescue 1 extra teammate standing beside them at Coral Lagoon!",
	},
	{
		"id": "limited_chopper", "name": "THE LAST HELICOPTER", "min_players": 2,
		"subtitle": "Open-Info Game Theory • Fuel All 6 Cells Together, or Race for Limited Seats!",
		"rescue_node": "signal_cliff", "target_nodes": ["signal_cliff", "dharma_bunker", "volcano_rim"],
		"goal_count": 6,
		"summary": "A rescue chopper lands at Signal Bluffs on Day 15 — with ONLY enough seats for HALF the group (rounded up)! Your public Rescue Score (Trivia ×2 + Helpful Camp Acts) sets seat priority — UNLESS the group cooperates to fuel all 6 Mega-Chopper Cells (correct Forage answers at Signal Bluffs, The Hatch, or Ember Caldera), unlocking seats for EVERYONE alive at Signal Bluffs!",
		"twist": "100% open info on the shared screen! Cooperate to unlock seats for all — or fight for a top Rescue Score if fuel runs short!",
	},
]

# =================================================================== 68 RICH CONDITIONAL ENCOUNTER SCENARIOS!
# Fields:
#   id, title, kind ("trivia" | "dilemma" | "hazard" | "mystery" | "boon"),
#   biomes ([] = any, or subset), min_day, max_day, group ("any" | "solo" | "group"),
#   weather ("" = any, or specific id), attack_type ("animal" | "weather" | "mystery" | "none"),
#   dmg (base damage), reward_items (int), heal (int), mod (status modifier id or ""),
#   cosmetic (permanent cosmetic badge or ""), mood (CAST mood id),
#   flavor (evocative 1-2 sentence scenario text),
#   choices (for dilemma: [{label, effect, desc}])
static var _encounters_cache: Array = []


static func all_encounters() -> Array:
	if not _encounters_cache.is_empty():
		return _encounters_cache
	_encounters_cache = [
		# ==================== 24 HIGH-STAKES TRIVIA CHALLENGE ENCOUNTERS ====================
		_triv("hatch_numbers", "The 108-Minute Countdown", ["bunker"], 1, 99, "any", "", "mystery", 2, 2, 0, "",
			"An emerald CRT screen inside The Hatch flashes 4-8-15-16-23-42! Answer this question correctly to enter the code and pop open a Dharma supply locker (+2 items), or fail and eat a 2-HP magnetic shock!"),
		_triv("sphinx_idol", "The Sunstone Sphinx", ["ruins"], 1, 99, "any", "", "mystery", 2, 2, 1, "blessed",
			"A mossy sandstone statue hums with pastel light and demands wisdom. Answer correctly for +2 items & Reef Blessing (+1 HP/night); miss and dart traps deal 2 HP!"),
		_triv("parrot_toll", "Professor Squawk's Midnight Quiz", ["jungle", "waterfall"], 1, 99, "any", "", "animal", 1, 1, 1, "",
			"A monocled emerald macaw swoops onto your campfire demanding trivia tribute! Answer right for a stolen fruit basket (+1 item & +1 HP); miss and he pecks everyone for 1 Animal HP!"),
		_triv("cone_snail", "Venomous Reef Riddle", ["coast", "beach"], 1, 99, "any", "", "animal", 2, 1, 0, "poisoned",
			"A gorgeous marbled shell gleams in the tidepool — is it a harmless conch or a venomous cone snail? Answer right to harvest a feast (+1 item); miss to take 2 Animal HP & Poison!"),
		_triv("lava_vents", "Pyroclastic Chemistry Check", ["volcano"], 1, 99, "any", "", "weather", 2, 2, 0, "",
			"Sulfur vents hiss beneath your boots along Ember Caldera! Nail the trivia to ride the safe thermal ridge to a crystal cache (+2 items); miss and blistering steam hits for 2 Weather HP!"),
		_triv("radio_freq", "Ghostly Maritime Broadcast", ["cliff", "bunker"], 3, 99, "any", "", "mystery", 1, 2, 0, "",
			"Static crackles through a washed-up transistor radio! Answer correctly to tune the frequency & triangulate an airdrop (+2 items); miss and feedback zaps you for 1 HP!"),
		_triv("crab_king", "Court of the Giant Coconut Crab", ["beach", "coast"], 2, 99, "any", "", "animal", 2, 2, 0, "",
			"A massive pastel-blue coconut crab blocks your packs with clicking claws! Outsmart him with trivia to claim his beach hoard (+2 items); fail and suffer a 2-HP pinch!"),
		_triv("swamp_willow", "Lanterns of the Mangrove", ["marsh"], 1, 99, "any", "", "mystery", 2, 1, 1, "confused",
			"Floating willow-wisps try to lead you deeper into the bog. Answer right to follow the true path (+1 item & +1 HP); miss and wander in circles (-2 HP & Confused!)."),
		_triv("banyan_owl", "The Elder Owl's Bargain", ["jungle"], 1, 99, "any", "", "animal", 1, 2, 0, "",
			"An impossibly scholarly barn owl perches overhead holding two wrapped parcels. Answer correctly to win both (+2 items); miss and get dive-bombed for 1 Animal HP!"),
		_triv("tidal_lock", "Sea Cave Rising Tide", ["coast"], 2, 99, "any", "", "weather", 2, 1, 0, "",
			"The tide surges into your cove faster than expected! Answer right to spot the dry cliff chimney (+1 item); miss and swallow saltwater for 2 Weather HP!"),
		_triv("airdrop_lock", "Pin-Locked Cargo Crate", ["beach", "cliff", "jungle"], 4, 99, "any", "", "none", 1, 2, 0, "",
			"A pastel parachute crate snagged in the palms has a 4-digit trivia padlock! Crack it for +2 items, or jam the spring latch on your thumb (-1 HP)!"),
		_triv("volcano_oracle", "Obsidian Mirror Vision", ["volcano", "ruins"], 5, 99, "any", "", "mystery", 2, 1, 2, "adrenaline",
			"Heat-shimmering obsidian reflects a vivid puzzle. Solve it to gain +2 HP, +1 item & Adrenaline (move 2 spaces tomorrow!); fail and get scorched for 2 HP!"),
		_triv("bunker_turret", "Rusted Security Laser", ["bunker"], 4, 99, "any", "", "mystery", 2, 2, 0, "",
			"An ancient automated camera whirs awake in The Hatch hallway! Pass its trivia password for +2 items; fail and take a 2-HP stun bolt!"),
		_triv("waterfall_grotto", "Hidden Cavern Behind the Falls", ["waterfall"], 1, 99, "any", "", "weather", 1, 2, 1, "",
			"Behind the roaring curtain of Emerald Falls lies a carved stone chest. Answer right to dry-dive inside (+2 items & +1 HP); miss and slip on wet moss (-1 HP)!"),
		_triv("tribal_torch", "Midnight Tribal Council Pop-Quiz", [], 5, 99, "group", "", "mystery", 2, 2, 0, "",
			"Tiki torches ignite spontaneously around your camp! Work together on this trivia trial: pass and everyone scores +2 items; fail and the island spirits dock everyone 2 HP!"),
		_triv("botanical_test", "Mystery Berry Tasting", ["jungle", "marsh", "waterfall"], 1, 99, "any", "", "none", 2, 1, 2, "poisoned",
			"Plump iridescent lavender berries hang inches from your nose. Identify them via trivia for +2 HP & +1 item, or suffer nasty stomach cramps (-2 HP & Poisoned)!"),
		_triv("constellation_map", "Celestial Navigation Trial", ["cliff", "beach", "volcano"], 3, 99, "any", "", "none", 1, 2, 0, "",
			"Clear starlight maps the currents around the archipelago. Pass this trivia check to uncover a hidden smuggler's cache (+2 items), or strain your eyes (-1 HP)!"),
		_triv("monkey_chess", "Capuchin Shell Game", ["jungle", "ruins"], 1, 99, "any", "", "animal", 1, 2, 0, "",
			"Three cheeky capuchins shuffle coconut shells over stolen snacks! Win their trivia wager for +2 items; lose and they chuck mangoes at your head (-1 Animal HP)!"),
		_triv("storm_shelter", "Lightning Rod Engineering", [], 3, 99, "any", "cyclone", "weather", 2, 1, 0, "",
			"Crackling lightning arcs straight toward your camp! Nail the trivia to ground a bamboo shelter (+1 item), or absorb a 2-HP Weather jolt!"),
		_triv("fog_whisper", "Whispers in the Magnetic Fog", [], 2, 99, "any", "magnetic_fog", "mystery", 2, 2, 0, "confused",
			"A disembodied voice in the magnetic fog recites a riddle! Solve it to claim a mysterious parcel (+2 items); fail and lose 2 HP + Confused!"),
		_triv("ancient_dial", "The Rotating Calendar Wheel", ["ruins"], 5, 99, "any", "", "mystery", 2, 2, 1, "",
			"A giant stone zodiac wheel grinds beneath Sunstone Ruins! Answer correctly to unlock an inner vault (+2 items & +1 HP); miss and rolling stones graze you for 2 HP!"),
		_triv("luggage_combo", "First-Class Suitcase Cipher", ["beach", "coast"], 1, 8, "any", "", "none", 1, 2, 0, "",
			"A pristine pastel Rimowa trunk washed up from Flight TSI-26! Crack the owner's trivia combo for +2 items; snap the clasp on your fingers (-1 HP) if wrong!"),
		_triv("cliff_nest", "Albatross Egg Trivia", ["cliff"], 2, 99, "any", "", "animal", 2, 2, 0, "",
			"A giant nesting albatross eyes your backpack from the chalk ledge. Pass the trivia to trade peacefully (+2 items); fail and suffer a 2-HP wing slap!"),
		_triv("endgame_gauntlet", "The Island's Final Exam", [], 11, 99, "any", "", "mystery", 3, 2, 1, "",
			"The island senses rescue drawing near and unleashes a brutal late-game trivia test! Pass for +2 items & +1 HP, or take a punishing 3-HP hit!"),

		# ==================== 16 GAME-THEORY & SURVIVOR DILEMMA ENCOUNTERS ====================
		_dilemma("supply_crate", "The Prisoner's Supply Crate", [], 2, 99, "group", "",
			"A locked airline galley cart lies between everyone at this node! Do you split it fairly, or risk grabbing the deluxe shelf?", [
				{"label": "Split Fairly (+1 item each)", "kind": "share_items", "val": 1},
				{"label": "Pry the Deluxe Shelf (50% +2 items, 50% -2 HP!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2},
			]),
		_dilemma("rope_bridge", "The Creaking Vine Bridge", ["jungle", "waterfall", "cliff"], 2, 99, "any", "",
			"A mossy suspension bridge sways over a steep ravine! How do you cross at dusk?", [
				{"label": "Cross Carefully (Safe, lose 0 HP)", "kind": "safe", "val": 0},
				{"label": "Sprint for the Hanging Pack (60% +2 items, 40% -2 HP!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2},
			]),
		_dilemma("glow_shrooms", "Luminous Pastel Toadstools", ["marsh", "jungle", "bunker"], 1, 99, "any", "",
			"Glowing seafoam mushrooms sprout in a perfect ring beside your sleeping mat. Tempting...", [
				{"label": "Take a Bite (55% +3 HP!, 45% Poisoned & -1 HP)", "kind": "gamble_heal", "val": 3, "fail_mod": "poisoned"},
				{"label": "Leave Them Alone (Safe, +0 HP)", "kind": "safe", "val": 0},
			]),
		_dilemma("smoke_monster", "The Black Smoke Approaches", ["jungle", "bunker", "ruins"], 4, 99, "any", "",
			"Ticking mechanical roars echo through the trees! A pillar of dark smoke glides straight toward camp!", [
				{"label": "Stand Dead Still (Safe if 2+ players here, else -2 HP!)", "kind": "group_check", "need": 2, "fail_dmg": 2},
				{"label": "Bolt to a Neighboring Node (Escape safely, lose 1 random item)", "kind": "flee_drop", "val": 1},
			]),
		_dilemma("bonfire_watch", "Who Takes Night Watch?", [], 1, 99, "group", "",
			"Strange shadows prowl past the firelight. Someone needs to stay awake feeding the embers.", [
				{"label": "Take Turns Resting (-1 HP each from fatigue, +1 item found at dawn)", "kind": "trade_hp_item", "dmg": 1, "items": 1},
				{"label": "Let the Fire Burn Out (65% peaceful +1 HP rest, 35% -2 HP ambush!)", "kind": "gamble_heal", "val": 1, "fail_dmg": 2},
			]),
		_dilemma("shark_fin", "Lagoon Drift-Chest", ["coast", "beach"], 1, 99, "any", "",
			"A floating life-raft full of canned peaches bobs 20 yards offshore... right next to a circling dorsal fin.", [
				{"label": "Swim for It! (60% +2 items, 40% -2 Animal HP bite!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2, "atk": "animal"},
				{"label": "Stay Dry on Shore (Safe)", "kind": "safe", "val": 0},
			]),
		_dilemma("cursed_idol", "The Whispering Tiki Idol", ["ruins", "volcano"], 3, 99, "any", "",
			"A solid gold idol gleams on an altar, radiating a suspiciously cozy warmth.", [
				{"label": "Pocket the Relic (+2 items & +1 HP, but Cursed for 2 nights!)", "kind": "curse_loot", "items": 2},
				{"label": "Bow Respectfully (+1 HP & Island Royalty cosmetic!)", "kind": "blessing", "heal": 1, "cosmetic": "Flower Crown"},
			]),
		_dilemma("blood_altar", "Altar of the Crimson Orchid", ["ruins", "jungle"], 4, 99, "any", "",
			"Ancient petals swirl around a stone bowl etched: 'Give vitality, receive abundance.'", [
				{"label": "Prick Finger (-2 HP, gain +2 items & Adrenaline tomorrow!)", "kind": "trade_hp_item", "dmg": 2, "items": 2, "mod": "adrenaline"},
				{"label": "Step Back Politely (Safe)", "kind": "safe", "val": 0},
			]),
		_dilemma("bunker_button", "The Mysterious Red Hatch Button", ["bunker"], 2, 99, "any", "",
			"A dusty red button labeled 'DO NOT PRESS (SERIOUSLY)' beckons under a flickering bulb.", [
				{"label": "PRESS IT! (50% +2 HP & +2 items, 50% -2 HP alarm zap!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2},
				{"label": "Tape Over It (+1 item from spare duct tape)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("hot_spring", "Steaming Sulfur Spring", ["volcano", "waterfall"], 1, 99, "any", "",
			"Turquoise mineral water bubbles invitingly near a fumarole. Could heal aching bones... or scald!", [
				{"label": "Soak in the Pool (70% +2 HP & cure Poison!, 30% -2 Weather HP)", "kind": "gamble_heal", "val": 2, "fail_dmg": 2, "atk": "weather"},
				{"label": "Dip Toes Only (+1 HP safely)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("boar_truce", "Baby Wild Piglet", ["jungle", "beach", "marsh"], 1, 99, "any", "",
			"An adorable striped island piglet trots up sniffing your pockets... while Mama Boar grunts nearby!", [
				{"label": "Toss a Snack & Back Away (Safe + Adorable Friend cosmetic!)", "kind": "blessing", "heal": 1, "cosmetic": "Boar Whisperer"},
				{"label": "Grab Its Truffle Stash (55% +2 items, 45% -2 Animal HP charge!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2, "atk": "animal"},
			]),
		_dilemma("cliff_nest_egg", "Precarious Cliffside Nest", ["cliff", "volcano"], 2, 99, "any", "",
			"A glittering luggage strap hangs over a 100-foot chalk drop-off.", [
				{"label": "Reach Out for the Bag (60% +2 items, 40% -2 HP slip!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2},
				{"label": "Enjoy the Sunset View (+1 HP calm)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("hermit_trade", "Barnaby the Castaway Hermit", [], 3, 99, "any", "",
			"A bearded castaway with a volleyball friend offers a bizarre midnight trade.", [
				{"label": "Trade 1 HP of Sweat Labor for +2 Items", "kind": "trade_hp_item", "dmg": 1, "items": 2},
				{"label": "Swap Stories Around the Fire (+1 HP)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("sunken_galley", "Half-Submerged Beverage Cart", ["coast"], 1, 99, "any", "",
			"Flight TSI-26's snack cart glints 12 feet below the coral shelf!", [
				{"label": "Free-Dive Down! (65% +2 items, 35% -2 HP lung burn)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2},
				{"label": "Scoop Floating Pretzels (+1 item safely)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("monsoon_cave", "Cramped Sea-Bat Cave", ["cliff", "coast", "waterfall"], 2, 99, "any", "",
			"Rain patters outside a warm cave — though dozens of tiny pastel bats hang from the ceiling.", [
				{"label": "Shelter Quietly (70% +1 HP dry rest, 30% -1 Animal HP bat panic)", "kind": "gamble_heal", "val": 1, "fail_dmg": 1, "atk": "animal"},
				{"label": "Camp Outside (-1 Weather HP unless Poncho)", "kind": "weather_hit", "dmg": 1},
			]),
		_dilemma("survivor_alliance", "Midnight Whispered Pact", [], 5, 99, "group", "",
			"Everyone here huddles low by the coals. Trust is precious on Trivia Survival Island...", [
				{"label": "Swear an Alliance (+1 HP each & In-Love glow!)", "kind": "blessing", "heal": 1, "mod": "in_love"},
				{"label": "Sleep With One Eye Open (Safe, +1 item spotted in the dark)", "kind": "free_loot", "val": 1},
			]),

		# ==================== 18 BEAST, HAZARD & RAVINE-STYLE SURVIVAL ENCOUNTERS ====================
		_haz("wild_boar", "Charging Razorback Boar!", ["jungle", "beach", "marsh"], 1, 99, "any", "", "animal", 2, "",
			"A furious wild boar bursts through the hibiscus bushes! Deals 2 Animal damage (reduced by Bramble Vest!)."),
		_haz("mangrove_croc", "Mangrove Snap-Jaw Ambush!", ["marsh", "coast"], 2, 99, "any", "", "animal", 2, "",
			"Two glowing golden eyes rise silently from the muddy reeds! Deals 2 Animal damage (reduced by Bramble Vest!)."),
		_haz("frigate_raid", "Dive-Bombing Frigatebirds!", ["beach", "cliff", "coast"], 1, 99, "any", "", "animal", 1, "",
			"A noisy flock of frigatebirds swoops down tearing at hats and hair! Deals 1 Animal damage."),
		_haz("howler_swarm", "Midnight Howler Monkey Raid!", ["jungle", "ruins"], 2, 99, "any", "", "animal", 1, "confused",
			"Shrieking howler monkeys rain green coconuts from the canopy! Deals 1 Animal damage & leaves you Confused!"),
		_haz("army_ants", "March of the Ruby Fire-Ants!", ["jungle", "marsh", "beach"], 1, 99, "any", "", "animal", 2, "",
			"A shimmering carpet of biting red ants sweeps straight through camp! Deals 2 Animal damage (reduced by Bramble Vest!)."),
		_haz("viper_strike", "Emerald Bamboo Viper!", ["jungle", "marsh"], 3, 99, "any", "", "animal", 1, "poisoned",
			"A coiled pastel-green viper strikes from a bamboo stalk! Deals 1 Animal damage & inflicts Poisoned (2 nights)!"),
		_haz("giant_centipede", "Bunker Millipede Stampede!", ["bunker", "ruins"], 3, 99, "any", "", "animal", 2, "",
			"Foot-long armored island centipedes skitter out of the vents! Deals 2 Animal damage."),
		_haz("stingray_shuffle", "Reef Stingray Shuffle!", ["coast", "beach"], 1, 99, "any", "", "animal", 1, "poisoned",
			"You step squarely on a camouflaged pastel stingray in the surf! Deals 1 Animal damage & Poisoned!"),
		_haz("flash_flood", "Emerald Falls Flash Flood!", ["waterfall", "marsh"], 2, 99, "any", "", "weather", 2, "",
			"Upstream rains swell the river in seconds, washing out your sleeping ledge! Deals 2 Weather damage (reduced by Poncho!)."),
		_haz("rogue_wave", "King Tide Rogue Wave!", ["beach", "coast"], 2, 99, "any", "", "weather", 2, "",
			"A towering turquoise wave crashes way past the high-tide line! Deals 2 Weather damage (reduced by Poncho!)."),
		_haz("lava_tremor", "Caldera Tremor & Cinders!", ["volcano"], 3, 99, "any", "", "weather", 2, "",
			"Ember Caldera rumbles underfoot, showering warm cinders across camp! Deals 2 Weather damage (reduced by Poncho!)."),
		_haz("cliff_gale", "Shearing Cliffside Gale!", ["cliff", "volcano"], 1, 99, "any", "", "weather", 2, "",
			"Howling updrafts nearly blow your camp gear out to sea! Deals 2 Weather damage (reduced by Poncho!)."),
		_haz("mosquito_cloud", "Relentless Marsh Mosquitoes!", ["marsh"], 1, 99, "any", "", "animal", 1, "poisoned",
			"A buzzing cloud of twilight mosquitoes feasts relentlessly! Deals 1 Animal damage & Poisoned (2 nights)!"),
		_haz("sandfly_swarm", "No-See-Um Sandflies!", ["beach"], 1, 99, "any", "", "animal", 1, "",
			"Invisible beach sandflies keep everyone scratching all night! Deals 1 Animal damage."),
		_haz("falling_coconut", "Gravity's Tropical Joke!", ["beach", "jungle"], 1, 99, "solo", "", "none", 2, "confused",
			"BONK! A hefty ripe coconut drops straight onto your noggin from 40 feet up! Deals 2 HP & Confused!"),
		_haz("bunker_leak", "Dharma Coolant Leak!", ["bunker"], 4, 99, "any", "", "mystery", 2, "poisoned",
			"Hissing violet mist vents from a cracked Hatch pipe! Deals 2 Mystery damage (Firefly Headband helps!) & Poisoned!"),
		_haz("temple_dart", "Pressure-Plate Dart Wall!", ["ruins"], 3, 99, "any", "", "mystery", 2, "",
			"Oops — someone's foot depressed a carved sun tile! Deals 2 Mystery damage (reduced by Firefly Headband!)."),
		_haz("late_storm", "Super-Typhoon Outer Band!", [], 9, 99, "any", "", "weather", 3, "",
			"Late-game storm fury rips across the archipelago! Deals 3 Weather damage (Poncho & Flares save lives!)."),

		# ==================== 10 BOONS, MYSTERIES & PERMANENT COSMETIC/MODIFIER ENCOUNTERS ====================
		_boon("sea_turtle_hatch", "Baby Sea Turtle Hatching!", ["beach", "coast"], 1, 99, "any", 2, 1, "", "Turtle Friend",
			"Dozens of tiny pastel sea turtles paddle toward the moonlit surf! Restores +2 HP, +1 item & permanent 'Turtle Friend' badge!"),
		_boon("healing_falls", "Moonlit Waterfall Mist", ["waterfall"], 1, 99, "any", 2, 0, "blessed", "",
			"Cool mineral spray washes away cuts and scrapes! Restores +2 HP & grants Blessed (+1 HP/night for 2 nights)!"),
		_boon("abandoned_picnic", "Intact Airline First-Class Meal!", ["beach", "jungle", "cliff"], 1, 9, "any", 1, 2, "", "",
			"Miraculously intact tiny foil trays of warm pastries & mango juice! Restores +1 HP & +2 items!"),
		_boon("flower_lei", "Hibiscus Garland Blessing", ["jungle", "waterfall"], 1, 99, "any", 1, 1, "in_love", "Hibiscus Crown",
			"Fragrant blossoms drift onto your shoulders like an island coronation! +1 HP, +1 item & permanent 'Hibiscus Crown' cosmetic!"),
		_boon("bunker_espresso", "Vintage Dharma Espresso Machine", ["bunker"], 1, 99, "any", 1, 1, "adrenaline", "Caffeinated",
			"Somehow still plugged in from 1977! +1 HP, +1 item & Adrenaline (move 2 nodes tomorrow!) + permanent 'Caffeinated' title!"),
		_boon("golden_sunset_nap", "Deep Hammock Slumber", [], 1, 99, "any", 2, 0, "", "",
			"For once, zero beasts, zero leaks, zero nightmares — pure ocean-wave sleep! Everyone here heals +2 HP!"),
		_boon("volcano_gems", "Warm Obsidian Pocket Stones", ["volcano", "ruins"], 2, 99, "any", 0, 2, "", "Ember-Touched",
			"Smooth pastel-pink pumice stones warm your hands through the night! Gain +2 items & permanent 'Ember-Touched' cosmetic!"),
		_boon("dolphin_gift", "Friendly Lagoon Dolphins!", ["coast"], 1, 99, "any", 1, 2, "blessed", "Dolphin Pal",
			"Playful dolphins nudge floating supply packs right up to your toes! +1 HP, +2 items & permanent 'Dolphin Pal' badge!"),
		_boon("ancient_warpaint", "Chalk Cliff Sun-Paint", ["cliff", "ruins"], 1, 99, "any", 1, 1, "adrenaline", "Sun-Painted",
			"Vibrant pastel ochre clay empowers your spirit! +1 HP, +1 item, Adrenaline tomorrow & permanent 'Sun-Painted' cosmetic!"),
		_boon("firefly_choir", "Campfire Harmony", [], 3, 99, "group", 2, 1, "blessed", "Camp Legend",
			"Sharing laughs under the stars lifts every weary survivor! Everyone heals +2 HP, gains +1 item & Blessed!"),

		# ==================== 8 SURVIVOR-SHOW SAVE-OR-BETRAY DILEMMAS & TRIALS ====================
		_dilemma("surv_blanket", "One Dry Blanket in the Squall", [], 4, 99, "group", "",
			"Cold midnight drizzle soaks your lean-to and there is only ONE dry wool blanket left! Who gets kept warm tonight?",
			[
				{"label": "Sacrifice for Campmates (-1 HP to you, +2 HP & +1 item to allies here!)", "kind": "sacrifice_for_others"},
				{"label": "Keep the Blanket Yourself (+2 HP to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 2, "items": 0},
				{"label": "Huddle Together (0 HP lost if 2+ survivors here!)", "kind": "group_check", "need": 2, "fail_dmg": 2},
			]),
		_dilemma("surv_mutiny", "The Survivor Mutiny Offer!", [], 5, 99, "group", "",
			"A weathered crate washes ashore labeled 'TAKE ALL & BETRAY' or 'SPLIT WITH CAMP'! Everyone on the couch is watching...",
			[
				{"label": "Split Fairly with Camp (+1 item each, nobody hurt)", "kind": "share_items"},
				{"label": "MUTINY! Grab 2 Items & Leave Allies in the Cold (-1 HP to allies here!)", "kind": "selfish_betray", "heal": 0, "items": 2},
			]),
		_triv("surv_firemaking", "Jeff's Fire-Making Tiebreaker!", ["beach", "cliff", "volcano"], 5, 99, "any", "", "none", 2, 2, 1, "blessed",
			"Sparks fly from flint and coconut husk! Answer this Trivia Trial to ignite a roaring blaze (+2 items, +1 HP & Blessed), or fail and lose 2 HP in the dark!"),
		_dilemma("surv_auction", "The Island Auction Covered Platter", ["beach", "ruins", "bunker"], 4, 99, "any", "",
			"Two silver cloches sit on a driftwood table — one smells like warm garlic lobster, the other rattles with mysterious survival gear!",
			[
				{"label": "Bid 1 HP for the Gear Platter (+2 random items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2},
				{"label": "Gamble on the Feast Platter (60%: +3 HP & cure Poison | 40%: -1 HP & Poisoned!)", "kind": "gamble_heal", "val": 3, "fail_dmg": 1, "fail_mod": "poisoned"},
				{"label": "Pass on the Auction (Stay safe)", "kind": "safe"},
			]),
		_dilemma("surv_last_coconut", "The Last Golden Coconut", ["jungle", "beach", "coast"], 3, 99, "group", "",
			"High in the palm hangs one glowing oversized coconut — enough for a gentle sip each, or a huge feast for whoever snatches it first!",
			[
				{"label": "Climb & Share Evenly (+1 HP to everyone here)", "kind": "blessing", "heal": 1},
				{"label": "Snatch & Hoard It (+3 HP to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 3, "items": 0},
			]),
		_dilemma("surv_night_watch", "Who Takes Midnight Watch?", [], 6, 99, "group", "",
			"Glowing yellow eyes prowl just beyond the firelight! Someone needs to stay awake feeding the embers until dawn...",
			[
				{"label": "Volunteer for Watch (-1 HP to you, +2 HP & +1 item to all allies here!)", "kind": "sacrifice_for_others"},
				{"label": "Everyone Sleep & Hope for the Best (58%: +1 item | 42%: -2 Animal HP!)", "kind": "gamble_loot", "val": 1, "fail_dmg": 2, "atk": "animal"},
			]),
		_dilemma("surv_marooning", "Reef Supply Crate at High Tide", ["coast", "beach", "waterfall"], 3, 99, "any", "",
			"A floating airline cargo chest bobs just beyond the breaking pastel surf — waves are rising fast!",
			[
				{"label": "Form a Human Chain (Need 2+ here: +1 item each, safe!)", "kind": "group_check_loot", "need": 2, "fail_dmg": 2},
				{"label": "Dive Solo for the Big Haul (58%: +2 items | 42%: -2 Weather HP!)", "kind": "gamble_loot", "val": 2, "fail_dmg": 2, "atk": "weather"},
				{"label": "Let the Tide Take It (Stay dry)", "kind": "safe"},
			]),
		_triv("surv_idol_clue", "Tree Mail: Hidden Idol Riddle!", ["jungle", "ruins", "bunker", "waterfall"], 4, 99, "any", "", "mystery", 2, 0, 0, "idol_prize",
			"A rolled parchment tied to a hibiscus branch whispers of a buried Hidden Immunity Idol! Answer correctly to unearth a REAL Hidden Immunity Idol — miss and trigger a 2-HP snare!"),
	]
	return _encounters_cache


static func _triv(id: String, title: String, biomes: Array, min_d: int, max_d: int, grp: String, wth: String,
		atk: String, dmg: int, rew: int, heal: int, mod: String, flavor: String) -> Dictionary:
	return {
		"id": id, "title": title, "kind": "trivia", "biomes": biomes,
		"min_day": min_d, "max_day": max_d, "group": grp, "weather": wth,
		"attack_type": atk, "dmg": dmg, "reward_items": rew, "heal": heal,
		"mod": mod, "cosmetic": "", "flavor": flavor, "choices": [],
	}


static func _dilemma(id: String, title: String, biomes: Array, min_d: int, max_d: int, grp: String, wth: String,
		flavor: String, choices: Array) -> Dictionary:
	return {
		"id": id, "title": title, "kind": "dilemma", "biomes": biomes,
		"min_day": min_d, "max_day": max_d, "group": grp, "weather": wth,
		"attack_type": "none", "dmg": 0, "reward_items": 0, "heal": 0,
		"mod": "", "cosmetic": "", "flavor": flavor, "choices": choices,
	}


static func _haz(id: String, title: String, biomes: Array, min_d: int, max_d: int, grp: String, wth: String,
		atk: String, dmg: int, mod: String, flavor: String) -> Dictionary:
	return {
		"id": id, "title": title, "kind": "hazard", "biomes": biomes,
		"min_day": min_d, "max_day": max_d, "group": grp, "weather": wth,
		"attack_type": atk, "dmg": dmg, "reward_items": 0, "heal": 0,
		"mod": mod, "cosmetic": "", "flavor": flavor, "choices": [],
	}


static func _boon(id: String, title: String, biomes: Array, min_d: int, max_d: int, grp: String,
		heal: int, rew: int, mod: String, cosm: String, flavor: String) -> Dictionary:
	return {
		"id": id, "title": title, "kind": "boon", "biomes": biomes,
		"min_day": min_d, "max_day": max_d, "group": grp, "weather": "",
		"attack_type": "none", "dmg": 0, "reward_items": rew, "heal": heal,
		"mod": mod, "cosmetic": cosm, "flavor": flavor, "choices": [],
	}


## Roll a Weather card for tonight -> tomorrow!
## Knife's-Edge Progression:
##   Days 1-5  (Early Island): mostly calm/cosmetic & gentle breezes (~22% storm rate)
##   Days 6-10 (The Squeeze):  storms ramp up (~50% storm rate — Poncho shines!)
##   Days 11+  (Final Stretch): fierce tropical squalls (~68% storm rate!)
static func roll_weather(day: int, rng: RandomNumberGenerator, prev_id: String = "") -> Dictionary:
	var pool: Array = []
	for w in WEATHERS:
		var wid := str(w["id"])
		if wid == prev_id:
			continue
		if day <= 2 and wid == "cyclone":
			continue
		var is_calm := bool(w.get("cosmetic", false)) or int(w.get("dmg", 0)) == 0
		var reps := 1
		if day <= 5:
			reps = 3 if is_calm else 1
		elif day <= 10:
			reps = 1 if is_calm else 2
		else:
			reps = 1 if is_calm else 4
		for _k in reps:
			pool.append(w)
	return pool[rng.randi() % pool.size()]


## Pick a rich conditional Encounter card matching biome, day, group size, and active weather!
static func pick_encounter(biome: String, day: int, group_n: int, weather_id: String,
		rng: RandomNumberGenerator, recent_ids: Array = []) -> Dictionary:
	var all := all_encounters()
	var weighted: Array = []
	for e in all:
		var eid := str(e["id"])
		if eid in recent_ids:
			continue
		if day < int(e["min_day"]) or day > int(e["max_day"]):
			continue
		var grp := str(e["group"])
		if grp == "solo" and group_n > 1:
			continue
		if grp == "group" and group_n < 2:
			continue
		var ew := str(e["weather"])
		if ew != "" and ew != weather_id:
			continue
		var eb: Array = e["biomes"]
		if not eb.is_empty() and not (biome in eb):
			continue
		# Strongly prefer biome-specific, weather-specific, & high-stakes Trivia Trials in Days 6+!
		var w := 1
		if not eb.is_empty():
			w += 3
		if ew != "":
			w += 4
		var k := str(e["kind"])
		if k == "trivia":
			w += 8 if day >= 6 else 2
		elif k == "hazard" and day >= 8:
			w += 3
		elif k == "boon":
			if day >= 10:
				continue
			if day >= 7:
				w = 1
		for _k in w:
			weighted.append(e)
	if weighted.is_empty():
		return all[rng.randi() % all.size()]
	return weighted[rng.randi() % weighted.size()]


## Pick a Day-5 Rescue/Haunt Scenario valid for the current player count!
static func pick_scenario(player_count: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for sc in SCENARIOS:
		if player_count >= int(sc.get("min_players", 1)):
			pool.append(sc)
	if pool.is_empty():
		return SCENARIOS[0]
	return pool[rng.randi() % pool.size()]
