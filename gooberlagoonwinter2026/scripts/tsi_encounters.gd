extends RefCounted
## TRIVIA SURVIVAL ISLAND — 16 Weather Cards, 110 ZERO-RNG Strategic & Trivia Encounters,
## & 6 Open-Information Day-5 Rescue / Twist Scenarios!
## ZERO coin-flip / random-chance gambling choices: every encounter is pure Trivia skill,
## clear deterministic trade-offs, Survivor save-or-betray game theory, or passive-countered hazards!

# =================================================================== 16 WEATHER CARDS
const WEATHERS := [
	{"id": "rose_breeze", "name": "Tradewind Breeze", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Hibiscus-scented trade winds drift across the lagoon. Purely peaceful."},
	{"id": "golden_winds", "name": "Golden Trade Winds", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Warm amber breezes rattle the palm fronds. Everyone rests comfortably."},
	{"id": "lavender_dusk", "name": "Twilight Glow", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "A vivid tropical violet dusk settles over the island. Calm evening."},
	{"id": "fireflies", "name": "Firefly Lanterns", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Thousands of warm golden fireflies dance across every trail."},
	{"id": "rainbow", "name": "Double Tropical Rainbow", "cosmetic": false, "dmg": 0, "heal_all": 1, "tag": "Blessing",
		"desc": "Twin rainbows arch from caldera to coral! Every survivor restores +1 HP!"},
	{"id": "shooting_stars", "name": "Meteor Shower", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Silvery shooting stars streak over the ocean. Make a wish for rescue!"},
	{"id": "sea_mist", "name": "Velvet Sea Mist", "cosmetic": true, "dmg": 0, "tag": "Mild",
		"desc": "Cool pearl mist curls up from the surf, muffling distant footsteps."},
	{"id": "sunshower", "name": "Warm Sunshower", "cosmetic": true, "dmg": 0, "tag": "Mild",
		"desc": "Sparkling warm droplets fall under clear skies. Refreshing and harmless."},
	{"id": "cicadas", "name": "Cicada Symphony", "cosmetic": true, "dmg": 0, "tag": "Calm",
		"desc": "Rhythmic island cicadas hum through the bamboo and banyans."},
	{"id": "biolume", "name": "Bioluminescent Tide", "cosmetic": false, "dmg": 0, "coastal_bonus": true, "tag": "Bonus",
		"desc": "Electric-teal plankton glows along the shore! Coast & beach survivors heal +1 HP!"},
	# ---- 6 Tactical Weather Hazards (Poncho gives +1 Weather Defense!) ----
	{"id": "monsoon", "name": "Tropical Monsoon", "cosmetic": false, "dmg": 1, "tag": "Weather -1 HP",
		"desc": "Sheets of rain lash the island! All survivors take 1 Weather damage (blocked by Poncho!)."},
	{"id": "cyclone", "name": "Howling Cyclone", "cosmetic": false, "dmg": 2, "tag": "Weather -2 HP",
		"desc": "Fierce island squalls rip through camp! Take 2 Weather damage (Poncho -1, Jungle/Bunker -1!)."},
	{"id": "ashfall", "name": "Volcanic Ashfall", "cosmetic": false, "dmg": 1, "biomes": ["volcano", "cliff", "ruins", "waterfall"], "tag": "Highland -1 HP",
		"desc": "Hot ash drifts off Ember Caldera! High-elevation nodes take 1 Weather damage (blocked by Poncho!)."},
	{"id": "heatwave", "name": "Scorching Heatwave", "cosmetic": false, "dmg": 1, "biomes": ["beach", "coast", "volcano", "cliff"], "tag": "Exposed -1 HP",
		"desc": "Blistering heat bakes exposed shores & cliffs! Take 1 Weather damage unless shaded in Jungle/Falls/Bunker or wearing Poncho!"},
	{"id": "magnetic_fog", "name": "Eerie Magnetic Fog", "cosmetic": false, "dmg": 0, "mystery_boost": true, "tag": "LOST Anomaly",
		"desc": "Compasses spin wildly as a low hum vibrates from The Hatch! Strange island anomalies stir tonight..."},
	{"id": "squall", "name": "Midnight Salt Squall", "cosmetic": false, "dmg": 1, "biomes": ["beach", "coast", "marsh"], "tag": "Shore -1 HP",
		"desc": "Whitecap spray floods coastal camps! Beach, coast & marsh nodes take 1 Weather damage (blocked by Poncho!)."},
]

# =================================================================== 6 OPEN-INFO DAY-5 RESCUE SCENARIOS
const SCENARIOS := [
	{
		"id": "signal_beacons", "name": "THE THREE SIGNAL BEACONS", "min_players": 1,
		"subtitle": "Cooperative Race • Rescue at Signal Bluffs on Day 15+",
		"rescue_node": "signal_cliff", "target_nodes": ["signal_cliff", "volcano_rim", "driftwood_point"],
		"goal_count": 3,
		"summary": "A search plane sweeps the horizon on Day 15! Before Day 15+, light ALL 3 Signal Beacons at Signal Bluffs, Ember Caldera, and Driftwood Point (by answering Forage Trivia correctly or firing a Signal Flare there!). Once all 3 are lit, EVERYONE alive at Signal Bluffs on Day 15+ escapes!",
		"twist": "Watch the clock — anyone stranded across the island on Day 15 gets left behind!",
	},
	{
		"id": "divided_tribes", "name": "DIVIDED TRIBES: CORAL vs. MINT", "min_players": 2,
		"subtitle": "House on the Hill Rivalry • Only ONE Tribe Boards the Raft!",
		"rescue_node": "wreckage_beach", "target_nodes": ["ancient_temple", "dharma_bunker", "wreckage_beach"],
		"goal_count": 10,
		"summary": "Survivors split into two rival Tribes: CORAL vs. MINT! Only ONE rescue raft lands at Wreckage Beach on Day 15+. Every correct Trivia answer earns +1 Tribe Star (+2 at Sunstone Ruins or The Hatch!). On Day 15+, the Tribe with MORE Stars claims the raft and escapes!",
		"twist": "Do you feed a rival to survive tonight's storm, or let them starve so your Tribe claims the raft?",
	},
	{
		"id": "hatch_protocol", "name": "THE HATCH PROTOCOL (4-8-15-16-23-42)", "min_players": 1,
		"subtitle": "LOST Co-op Mystery • Submarine Rescue at Coral Lagoon!",
		"rescue_node": "coral_reef", "target_nodes": ["dharma_bunker", "misty_falls", "ancient_temple"],
		"goal_count": 6,
		"summary": "The buried computer inside The Hatch Bunker is destabilizing the island! Collectively enter 6 Stabilization Codes by answering Trivia correctly at The Hatch Bunker, Emerald Falls, or Sunstone Ruins. Once 6 codes are entered, a submarine surfaces at Coral Lagoon on Day 15+!",
		"twist": "Coordinate your trivia strengths across all three sites before Day 15 arrives!",
	},
	{
		"id": "volcano_eruption", "name": "THE SINKING CALDERA", "min_players": 1,
		"subtitle": "Shrinking Island • Coast Guard Cutter at Driftwood Point!",
		"rescue_node": "driftwood_point", "target_nodes": ["driftwood_point"],
		"goal_count": 5,
		"summary": "Ember Caldera is erupting! Starting Day 6, every 2 days another outer node floods with lava (dealing 2 HP/night if you linger!). Retreat toward Driftwood Point! On Day 15+, survivors at Driftwood Point with 4+ personal Trivia Correct board the Coast Guard Cutter!",
		"twist": "Safe nodes shrink fast — crowding together triggers cutthroat Survivor group dilemmas!",
	},
	{
		"id": "golden_idols", "name": "THE GOLDEN IDOL YACHT", "min_players": 1,
		"subtitle": "Competitive-Coop Hybrid • Bribe Your Way Aboard!",
		"rescue_node": "coral_reef", "target_nodes": ["ancient_temple", "volcano_rim", "dharma_bunker"],
		"goal_count": 3,
		"summary": "A billionaire yacht anchors off Coral Lagoon on Day 15 — demanding proof of worth! Claim Ancient Idols via correct Trivia at Sunstone Ruins, Ember Caldera, or The Hatch Bunker, OR earn 5+ personal Trivia Correct! Anyone at Coral Lagoon with an Idol OR 5+ Trivia escapes!",
		"twist": "Each Idol holder automatically rescues 1 extra teammate standing beside them at Coral Lagoon!",
	},
	{
		"id": "limited_chopper", "name": "THE LAST HELICOPTER", "min_players": 2,
		"subtitle": "Open-Info Game Theory • Fuel 6 Cells Together, or Race for Seats!",
		"rescue_node": "signal_cliff", "target_nodes": ["signal_cliff", "dharma_bunker", "volcano_rim"],
		"goal_count": 6,
		"summary": "A chopper lands at Signal Bluffs on Day 15 — with seats for ONLY HALF the living group (rounded up)! Public Rescue Score (Trivia x2 + Helpful Camp Acts) sets seat priority — UNLESS the group loads 6 Fuel Cells (correct Forage answers at Signal Bluffs, The Hatch, or Ember Caldera) so EVERYONE fits!",
		"twist": "100% open info! Cooperate to unlock seats for all — or protect your Rescue Score if fuel runs short!",
	},
]

static var _encounters_cache: Array = []


static func all_encounters() -> Array:
	if not _encounters_cache.is_empty():
		return _encounters_cache
	_encounters_cache = [
		# ==================== 42 HIGH-STAKES TRIVIA TRIAL ENCOUNTERS (ZERO RNG!) ====================
		_triv("hatch_numbers", "The 108-Minute Countdown", ["bunker"], 1, 99, "any", "", "mystery", 2, 2, 0, "",
			"An emerald CRT inside The Hatch flashes 4-8-15-16-23-42! Nail this trivia question to pop open a Dharma supply locker (+2 items), or miss and absorb a 2-HP magnetic shock!"),
		_triv("sphinx_idol", "The Sunstone Sphinx", ["ruins"], 1, 99, "any", "", "mystery", 2, 2, 1, "blessed",
			"A carved sandstone sphinx hums with golden light. Answer right for +2 items, +1 HP & Blessed; miss and stone darts deal 2 HP!"),
		_triv("parrot_toll", "Professor Squawk's Midnight Quiz", ["jungle", "waterfall"], 1, 99, "any", "", "animal", 1, 1, 1, "",
			"A monocled macaw lands on your backpack demanding trivia! Answer right and he drops a ripe fruit bundle (+1 item & +1 HP); miss and his beak nips for 1 Animal HP!"),
		_triv("radio_burst", "Crackling Mayday Frequency", ["cliff", "volcano", "bunker"], 1, 99, "any", "", "none", 1, 2, 0, "",
			"A burst of static crackles from a washed-up transceiver! Pass the trivia calibration to locate an air-dropped supply pack (+2 items), or miss for -1 HP!"),
		_triv("crab_court", "The Coconut Crab Tribunal", ["beach", "coast"], 1, 99, "any", "", "animal", 2, 1, 0, "",
			"Twelve giant coconut crabs encircle your shoes clicking rhythmically! Answer their trivia riddle for +1 item; fail and suffer 2 Animal HP of pinches!"),
		_triv("lava_vents", "Whispering Magma Fissure", ["volcano"], 1, 99, "any", "", "weather", 2, 2, 0, "",
			"Superheated steam hisses across the caldera ridge! Pass the trivia check to read the wind shift and salvage obsidian gear (+2 items), or take 2 Weather HP!"),
		_triv("octopus_jar", "Tidepool Kraken Puzzle", ["coast"], 1, 99, "any", "", "animal", 1, 2, 0, "",
			"A clever reef octopus guards a sealed airline survival tin! Outsmart it via trivia for +2 items, or get inked for 1 Animal HP!"),
		_triv("banyan_owl", "The Canopy Scholar Owl", ["jungle"], 1, 99, "any", "", "animal", 1, 1, 1, "adrenaline",
			"A giant tufted owl hoots a riddle from above! Answer right for +1 item, +1 HP & Adrenaline (move 2 spaces tomorrow!); fail and get swooped for 1 Animal HP!"),
		_triv("marsh_lantern", "Will-o'-the-Wisp Bargain", ["marsh"], 1, 99, "any", "", "mystery", 2, 2, 0, "",
			"Floating teal orbs bob above the mangrove roots! Solve their trivia riddle to find a dry waterproof satchel (+2 items), or sink ankle-deep for 2 Mystery HP!"),
		_triv("driftwood_bottle", "Message in a Vintage Bottle", ["beach", "coast"], 1, 99, "any", "", "none", 1, 2, 0, "",
			"A wax-sealed rum bottle washes against your boot with a coded riddle! Crack the trivia for +2 hidden cache items, or pull a muscle searching (-1 HP)!"),
		_triv("bunker_turret", "Rusted Security Laser", ["bunker"], 4, 99, "any", "", "mystery", 2, 2, 0, "",
			"An automated Dharma camera whirs awake! Pass its trivia override for +2 items; fail and eat a 2-HP stun bolt!"),
		_triv("waterfall_grotto", "Hidden Cavern Behind the Falls", ["waterfall"], 1, 99, "any", "", "weather", 1, 2, 1, "",
			"Behind the roaring curtain of Emerald Falls lies a carved chest. Answer right to dry-dive inside (+2 items & +1 HP); miss and slip on wet moss (-1 Weather HP)!"),
		_triv("tribal_torch", "Midnight Tribal Pop-Quiz", [], 5, 99, "group", "", "mystery", 2, 2, 0, "",
			"Tiki torches ignite spontaneously around camp! Nail this group trivia trial for +2 items each, or the island spirits dock everyone 2 Mystery HP!"),
		_triv("botanical_test", "Mystery Berry Identification", ["jungle", "marsh", "waterfall"], 1, 99, "any", "", "none", 2, 1, 2, "poisoned",
			"Plump iridescent berries dangle overhead. Identify them via trivia for +2 HP & +1 item, or suffer nasty cramps (-2 HP & Poisoned)!"),
		_triv("constellation_map", "Celestial Navigation Trial", ["cliff", "beach", "volcano"], 3, 99, "any", "", "none", 1, 2, 0, "",
			"Starlight illuminates an old captain's chart. Pass the trivia check to uncover a smuggler's stash (+2 items), or misread the shoals (-1 HP)!"),
		_triv("monkey_chess", "Capuchin Shell Game", ["jungle", "ruins"], 1, 99, "any", "", "animal", 1, 2, 0, "",
			"Three cheeky capuchins shuffle coconut shells over stolen snacks! Win their trivia wager for +2 items; lose and catch mangoes to the noggin (-1 Animal HP)!"),
		_triv("storm_shelter", "Lightning Rod Engineering", [], 3, 99, "any", "cyclone", "weather", 2, 1, 0, "",
			"Crackling lightning arcs straight toward camp! Nail the trivia to ground a bamboo shelter (+1 item), or absorb a 2-HP Weather jolt!"),
		_triv("fog_whisper", "Whispers in the Magnetic Fog", [], 2, 99, "any", "magnetic_fog", "mystery", 2, 2, 0, "confused",
			"A disembodied voice in the magnetic fog recites a riddle! Solve it to claim a mysterious parcel (+2 items); fail and lose 2 Mystery HP + Confused!"),
		_triv("ancient_dial", "The Rotating Sunstone Wheel", ["ruins"], 5, 99, "any", "", "mystery", 2, 2, 1, "",
			"A giant stone zodiac wheel grinds beneath Sunstone Ruins! Answer right to unlock an inner vault (+2 items & +1 HP); miss and rolling stones hit for 2 Mystery HP!"),
		_triv("luggage_combo", "First-Class Suitcase Cipher", ["beach", "coast"], 1, 8, "any", "", "none", 1, 2, 0, "",
			"A pristine aluminum trunk washed up from Flight TSI-26! Crack the owner's trivia combo for +2 items, or jam your fingers (-1 HP)!"),
		_triv("cliff_nest", "Albatross Ledge Barter", ["cliff"], 2, 99, "any", "", "animal", 2, 2, 0, "",
			"A giant nesting albatross guards dropped cargo on the cliff! Pass the trivia to trade peacefully (+2 items); fail and suffer a 2-HP wing slap!"),
		_triv("endgame_gauntlet", "The Island's Final Exam", [], 11, 99, "any", "", "mystery", 3, 2, 1, "",
			"The island senses rescue drawing near and unleashes a brutal late-game trivia gauntlet! Pass for +2 items & +1 HP, or take a punishing 3-HP Mystery blast!"),
		_triv("surv_firemaking", "Jeff's Fire-Making Tiebreaker!", ["beach", "cliff", "volcano"], 5, 99, "any", "", "none", 2, 2, 1, "blessed",
			"Sparks fly from flint and coconut husk! Pass this Trivia Trial to ignite a roaring blaze (+2 items, +1 HP & Blessed), or lose 2 HP shivering in the dark!"),
		_triv("surv_idol_clue", "Tree Mail: Hidden Idol Riddle!", ["jungle", "ruins", "bunker", "waterfall"], 4, 99, "any", "", "mystery", 2, 0, 0, "idol_prize",
			"A rolled parchment whispers of a buried Hidden Immunity Idol! Answer right to unearth a REAL Hidden Immunity Idol — miss and trigger a 2-HP snare!"),
		# ---- 18 BRAND-NEW TRIVIA TRIALS (EXPANDED VARIETY!) ----
		_triv("black_box", "Flight TSI-26 Black Box", ["beach", "jungle", "marsh"], 2, 99, "any", "", "mystery", 2, 2, 0, "",
			"A glowing orange flight recorder beeps beneath tangled vines! Pass its diagnostic trivia to pop the emergency kit (+2 items), or short-circuit for 2 Mystery HP!"),
		_triv("reef_nautilus", "The Golden Nautilus Shell", ["coast"], 3, 99, "any", "", "animal", 2, 2, 1, "",
			"A spiral shell rests inside a giant clam's jaws! Answer right to time the tide cleanly (+2 items & +1 HP), or get clamped for 2 Animal HP!"),
		_triv("bamboo_flute", "Ghostly Bamboo Chimes", ["jungle"], 2, 99, "any", "", "mystery", 2, 1, 2, "blessed",
			"Hollow stalks hum an ancient melody in the breeze. Match the trivia harmony for +2 HP, +1 item & Blessed, or endure a splitting 2-HP echo!"),
		_triv("bunker_vent", "Dharma Airlock Dial", ["bunker"], 2, 99, "any", "", "mystery", 2, 2, 0, "adrenaline",
			"A heavy submarine wheel blocks a pantry vault! Nail the trivia code to crack it open (+2 items & Adrenaline), or inhale stale coolant (-2 Mystery HP)!"),
		_triv("caldera_geysers", "Timing the Caldera Geysers", ["volcano"], 4, 99, "any", "", "weather", 2, 2, 0, "",
			"Boiling mineral vents erupt on a strict interval! Nail the trivia to sprint past for volcanic crystals (+2 items), or get scalded for 2 Weather HP!"),
		_triv("mangrove_kayak", "Sunken Outrigger Canoe", ["marsh", "coast"], 2, 99, "any", "", "animal", 2, 2, 0, "",
			"A mossy outrigger hides strapped dry-bags — while river piranhas circle! Pass trivia to hook the haul (+2 items), or take 2 Animal HP!"),
		_triv("cliff_lighthouse", "Abandoned Signal Lantern", ["cliff"], 3, 99, "any", "", "weather", 2, 2, 1, "",
			"A rusted brass Fresnel lens crowns the bluff! Answer trivia to align the mirror and raid the keeper's box (+2 items & +1 HP), or take 2 Weather HP!"),
		_triv("ruins_sundial", "Moonlight Sundial Alignment", ["ruins"], 2, 99, "any", "", "mystery", 2, 2, 0, "blessed",
			"Carved moon glyphs glow on the temple floor! Pass the trivia check for +2 items & Blessed, or trigger a 2-HP stone shockwave!"),
		_triv("falls_rainbow", "Plunge-Pool Treasure Ledge", ["waterfall"], 3, 99, "any", "", "weather", 2, 2, 1, "",
			"A dry shelf sparkles halfway up the misty cliff! Pass the trivia balance test for +2 items & +1 HP, or tumble into cold spray (-2 Weather HP)!"),
		_triv("monsoon_catch", "Rainwater Cistern Puzzle", [], 2, 99, "any", "monsoon", "weather", 2, 1, 2, "",
			"The tropical monsoon pours down in sheets! Answer right to rig bamboo gutters (+2 HP & +1 item), or get drenched for 2 Weather HP!"),
		_triv("ash_filter", "Volcanic Respirator Craft", [], 4, 99, "any", "ashfall", "weather", 2, 2, 0, "",
			"Choking gray cinders drift across camp! Nail the trivia to fashion charcoal masks (+2 items), or cough through 2 Weather HP!"),
		_triv("heat_oasis", "Mirage or Real Spring?", [], 3, 99, "any", "heatwave", "weather", 2, 1, 2, "",
			"Shimmering water glints past the dunes in blistering heat! Pass the trivia to find the real seep (+2 HP & +1 item), or suffer 2 Weather HP heatstroke!"),
		_triv("salt_knot", "Squall Anchor Tie-Down", [], 3, 99, "any", "squall", "weather", 2, 2, 0, "",
			"Salt spray batters your shelter lines! Nail the trivia to lash a bowline hitch (+2 items saved), or take 2 Weather HP!"),
		_triv("tiki_riddle", "The Laughing Tiki Totem", ["ruins", "beach", "jungle"], 6, 99, "any", "", "mystery", 2, 2, 0, "",
			"A bright painted totem's jaw clicks open demanding an answer! Pass for +2 items; fail and eat 2 Mystery HP!"),
		_triv("night_gecko", "Neon Gecko Trail", ["jungle", "waterfall"], 3, 99, "any", "", "animal", 1, 2, 0, "adrenaline",
			"A glowing electric-blue gecko darts toward a hidden hollow! Pass trivia to follow its tracks (+2 items & Adrenaline), or scratch yourself on thorns (-1 Animal HP)!"),
		_triv("solo_echo", "Solo Castaway Sanity Test", [], 6, 99, "solo", "", "mystery", 2, 2, 1, "",
			"Out here completely alone, the waves seem to whisper your name! Nail this trivia check to stay razor-sharp (+2 items & +1 HP), or lose 2 Mystery HP!"),
		_triv("group_symposium", "Campfire Braintrust Challenge", [], 7, 99, "group", "", "none", 2, 2, 1, "",
			"Put your heads together around the coals! Pass this tough group trivia to unlock a massive morale boost (+2 items & +1 HP each), or miss for -2 HP each!"),
		_triv("late_vault", "The Captain's Emergency Safe", ["bunker", "ruins", "cliff"], 9, 99, "any", "", "mystery", 3, 0, 1, "idol_prize",
			"A titanium emergency safe blinks green! Crack this high-stakes trivia for +1 HP & a Hidden Immunity Idol, or eat a 3-HP security jolt!"),

		# ==================== 32 ZERO-RNG STRATEGIC & SURVIVOR DILEMMA ENCOUNTERS ====================
		_dilemma("supply_crate", "The Prisoner's Galley Cart", [], 2, 99, "group", "",
			"A locked airline galley cart lies between everyone here! Cooperate for fair rations, or grab the deluxe shelf for yourself?", [
				{"label": "Split Fairly (+1 item each, nobody hurt)", "kind": "share_items", "val": 1},
				{"label": "Hog the Deluxe Shelf (+2 items to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 0, "items": 2},
			]),
		_dilemma("rope_bridge", "The Creaking Vine Bridge", ["jungle", "waterfall", "cliff"], 2, 99, "any", "",
			"A mossy suspension bridge sways over a steep gorge with a supply pack dangling halfway across!", [
				{"label": "Cross Carefully (Safe, 0 HP lost)", "kind": "safe", "val": 0},
				{"label": "Climb Out for the Pack (-1 HP scrape, guaranteed +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2},
			]),
		_dilemma("glow_shrooms", "Luminous Canopy Toadstools", ["marsh", "jungle", "bunker"], 1, 99, "any", "",
			"Glowing neon mushrooms sprout around camp — potent medicine, though bitterly toxic on an empty stomach!", [
				{"label": "Brew Medicinal Tonic (+3 HP now, but Poisoned for 2 nights!)", "kind": "heal_with_mod", "heal": 3, "mod": "poisoned"},
				{"label": "Pack Spores as Tinder (+1 item safely)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("smoke_monster", "The Black Smoke Approaches", ["jungle", "bunker", "ruins"], 4, 99, "any", "",
			"Ticking mechanical roars echo through the trees! A pillar of dark smoke glides straight toward camp!", [
				{"label": "Stand Dead Still (Safe if 2+ survivors here, else -2 Mystery HP!)", "kind": "group_check", "need": 2, "fail_dmg": 2},
				{"label": "Bolt to a Neighboring Node (Escape safely, drop 1 item)", "kind": "flee_drop", "val": 1},
			]),
		_dilemma("bonfire_watch", "Double-Shift Bonfire Watch", [], 2, 99, "group", "",
			"Glowing eyes circle the embers. Either everyone pitches in to keep watch, or one hero carries the night!", [
				{"label": "Share the Watch (-1 HP each, guaranteed +1 item each at dawn)", "kind": "trade_hp_item", "dmg": 1, "items": 1},
				{"label": "Volunteer Solo Watch (-1 HP to you, +2 HP & +1 item to allies!)", "kind": "sacrifice_for_others"},
			]),
		_dilemma("shark_fin", "Lagoon Drift-Chest", ["coast", "beach"], 1, 99, "any", "",
			"A floating life-raft packed with supplies bobs 20 yards offshore while a reef shark circles!", [
				{"label": "Form a Lifeguard Chain (Need 2+ here: +1 item each safely!)", "kind": "group_check_loot", "need": 2, "fail_dmg": 2},
				{"label": "Sprint-Swim Solo (-1 Animal HP nip, guaranteed +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2, "atk": "animal"},
				{"label": "Stay Dry on Shore (Safe, 0 HP lost)", "kind": "safe", "val": 0},
			]),
		_dilemma("cursed_idol", "The Whispering Tiki Idol", ["ruins", "volcano"], 3, 99, "any", "",
			"A gleaming gold idol radiates eerie warmth on a carved pedestal!", [
				{"label": "Pocket the Relic (+2 items & +1 HP, but Cursed for 2 nights!)", "kind": "curse_loot", "items": 2},
				{"label": "Bow Respectfully (+1 HP & 'Flower Crown' badge!)", "kind": "blessing", "heal": 1, "cosmetic": "Flower Crown"},
			]),
		_dilemma("blood_altar", "Altar of the Crimson Orchid", ["ruins", "jungle"], 4, 99, "any", "",
			"Ancient petals swirl around a stone bowl etched: 'Give vitality, receive speed and abundance.'", [
				{"label": "Offer Vitality (-2 HP, gain +2 items & Adrenaline tomorrow!)", "kind": "trade_hp_item", "dmg": 2, "items": 2, "mod": "adrenaline"},
				{"label": "Step Back Politely (Safe)", "kind": "safe", "val": 0},
			]),
		_dilemma("bunker_button", "The Mysterious Red Hatch Button", ["bunker"], 2, 99, "any", "",
			"A dusty red button labeled 'VENT RESERVES' blinks beneath a humming console!", [
				{"label": "Slam the Button (-1 Mystery HP shock, guaranteed +2 items & Adrenaline!)", "kind": "trade_hp_item", "dmg": 1, "items": 2, "mod": "adrenaline", "atk": "mystery"},
				{"label": "Salvage Spare Tape (+1 item safely)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("hot_spring", "Steaming Sulfur Spring", ["volcano", "waterfall"], 1, 99, "any", "",
			"Boiling mineral water bubbles near a fumarole — scalding if rushed, soothing if paced!", [
				{"label": "Deep Mineral Soak (+2 HP & cure Poison/Curse, but Confused 2d from fumes)", "kind": "cleanse_with_mod", "heal": 2, "mod": "confused"},
				{"label": "Dip Toes Only (+1 HP cleanly)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("boar_truce", "Baby Wild Piglet & Truffles", ["jungle", "beach", "marsh"], 1, 99, "any", "",
			"A striped island piglet roots up giant truffles while Mama Boar glares from the brush!", [
				{"label": "Leave Her Be (+1 HP calm & 'Boar Whisperer' badge!)", "kind": "blessing", "heal": 1, "cosmetic": "Boar Whisperer"},
				{"label": "Grab the Truffle Stash (-1 Animal HP graze, guaranteed +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2, "atk": "animal"},
			]),
		_dilemma("cliff_nest_egg", "Precarious Cliffside Suitcase", ["cliff", "volcano"], 2, 99, "any", "",
			"A glittering carry-on hangs from a root just over a 100-foot chalk drop-off!", [
				{"label": "Spot Each Other (Need 2+ here: +1 item each safely!)", "kind": "group_check_loot", "need": 2, "fail_dmg": 2},
				{"label": "Stretch Solo for It (-1 HP bruise, guaranteed +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2},
				{"label": "Enjoy the View (+1 HP calm)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("hermit_trade", "Barnaby the Castaway Hermit", [], 3, 99, "any", "",
			"A bearded castaway with a volleyball friend offers a straightforward midnight barter!", [
				{"label": "Trade 1 HP of Camp Labor for +2 Items", "kind": "trade_hp_item", "dmg": 1, "items": 2},
				{"label": "Swap Stories Around the Fire (+1 HP)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("sunken_galley", "Half-Submerged Beverage Cart", ["coast"], 1, 99, "any", "",
			"Flight TSI-26's snack cart glints 12 feet below the coral shelf!", [
				{"label": "Free-Dive Deep (-1 HP lung burn, guaranteed +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2},
				{"label": "Scoop Floating Pretzels (+1 item safely)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("monsoon_cave", "Cramped Sea-Bat Cave", ["cliff", "coast", "waterfall"], 2, 99, "any", "",
			"Cold rain pours outside a dry cave filled with restless hanging fruit bats!", [
				{"label": "Huddle Inside (-1 Animal HP bat scratches unless Bramble Vest, +1 item!)", "kind": "trade_hp_item", "dmg": 1, "items": 1, "atk": "animal"},
				{"label": "Brave the Rain Outside (-1 Weather HP unless Poncho!)", "kind": "weather_hit", "dmg": 1},
			]),
		_dilemma("survivor_alliance", "Midnight Whispered Pact", [], 5, 99, "group", "",
			"Everyone huddles low by the glowing coals. Trust is the scarcest resource on the island...", [
				{"label": "Swear an Alliance (+1 HP each & In-Love glow!)", "kind": "blessing", "heal": 1, "mod": "in_love"},
				{"label": "Keep Watch Solo (+1 item spotted in the shadows)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("surv_blanket", "One Dry Blanket in the Squall", [], 4, 99, "group", "",
			"Cold midnight rain soaks your lean-to and there is only ONE dry wool blanket left!", [
				{"label": "Sacrifice for Campmates (-1 HP to you, +2 HP & +1 item to allies!)", "kind": "sacrifice_for_others"},
				{"label": "Keep the Blanket Yourself (+2 HP to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 2, "items": 0},
				{"label": "Huddle Together (0 HP lost if 2+ survivors here!)", "kind": "group_check", "need": 2, "fail_dmg": 2},
			]),
		_dilemma("surv_mutiny", "The Survivor Mutiny Offer!", [], 5, 99, "group", "",
			"A crate washes ashore labeled 'TAKE ALL & BETRAY' or 'SPLIT WITH CAMP'! Everyone on the couch is watching...", [
				{"label": "Split Fairly with Camp (+1 item each)", "kind": "share_items"},
				{"label": "MUTINY! Grab 2 Items & Leave Allies Cold (-1 HP to allies here!)", "kind": "selfish_betray", "heal": 0, "items": 2},
			]),
		_dilemma("surv_auction", "The Island Auction Covered Cloches", ["beach", "ruins", "bunker"], 4, 99, "any", "",
			"Two silver cloches sit on a driftwood table — clear price tags, zero tricks!", [
				{"label": "Pay 1 HP for the Gear Cloche (+2 random items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2},
				{"label": "Pay 1 Item for the Warm Stew Cloche (+3 HP & cure Poison!)", "kind": "trade_item_heal", "heal": 3},
				{"label": "Pass on the Auction (Stay safe)", "kind": "safe"},
			]),
		_dilemma("surv_last_coconut", "The Last Golden Coconut", ["jungle", "beach", "coast"], 3, 99, "group", "",
			"High in the palm hangs one glowing oversized coconut — split it gently, or snatch the whole feast?", [
				{"label": "Climb & Share Evenly (+1 HP to everyone here)", "kind": "blessing", "heal": 1},
				{"label": "Snatch & Hoard It (+3 HP to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 3, "items": 0},
			]),
		_dilemma("surv_night_watch", "Predators Beyond the Firelight", [], 6, 99, "group", "",
			"Yellow eyes prowl past the coals! Someone has to guard camp — or bolt into the dark!", [
				{"label": "Volunteer Guard Duty (-1 HP to you, +2 HP & +1 item to all allies!)", "kind": "sacrifice_for_others"},
				{"label": "Abandon Camp to a Neighbor (Escape safely, drop 1 item)", "kind": "flee_drop", "val": 1},
			]),
		_dilemma("surv_marooning", "Reef Cargo Chest at High Tide", ["coast", "beach", "waterfall"], 3, 99, "any", "",
			"A floating airline chest bobs beyond the pastel surf — waves are rising fast!", [
				{"label": "Form a Human Chain (Need 2+ here: +1 item each safely!)", "kind": "group_check_loot", "need": 2, "fail_dmg": 2},
				{"label": "Dive Solo (-1 Weather HP unless Poncho, guaranteed +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2, "atk": "weather"},
				{"label": "Let the Tide Take It (Stay dry)", "kind": "safe"},
			]),
		# ---- 10 BRAND-NEW DETERMINISTIC STRATEGIC DILEMMAS! ----
		_dilemma("bamboo_raft", "Driftwood Shortcut Across the Cove", ["coast", "beach", "marsh"], 2, 99, "any", "",
			"A battered canoe can carry you fast to a neighboring trail — if you're willing to paddle hard!", [
				{"label": "Paddle Hard (-1 HP exertion, gain Adrenaline move-2 tomorrow & +1 item!)", "kind": "trade_hp_item", "dmg": 1, "items": 1, "mod": "adrenaline"},
				{"label": "Rest Beside the Hull (+1 HP)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("bunker_medkit", "Locked Dharma Infirmary Cabinet", ["bunker"], 3, 99, "any", "",
			"Bandages and antibiotics sit behind wired safety glass!", [
				{"label": "Smash the Glass (-1 HP cut, cure ALL ailments & heal +3 HP!)", "kind": "cleanse_with_dmg", "dmg": 1, "heal": 3},
				{"label": "Check Unlocked Drawer (+1 item safely)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("volcano_forge", "Thermal Vent Steam Oven", ["volcano"], 3, 99, "any", "",
			"Natural volcanic steam vents can slow-roast any scrap into a five-star feast!", [
				{"label": "Trade 1 Item to Roast a Feast (+3 HP & Well Fed!)", "kind": "trade_item_heal", "heal": 3},
				{"label": "Warm Hands by the Vent (+1 HP)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("temple_scales", "The Golden Scales of Sunstone", ["ruins"], 4, 99, "any", "",
			"Twin sandstone scales demand an offering — vitality for relics, or gear for healing!", [
				{"label": "Offer 1 Item -> Gain +3 HP & Blessed (2 nights)!", "kind": "trade_item_heal", "heal": 3, "mod": "blessed"},
				{"label": "Offer 2 HP -> Gain +3 Random Items!", "kind": "trade_hp_item", "dmg": 2, "items": 3},
				{"label": "Walk Past Respectfully (Safe)", "kind": "safe"},
			]),
		_dilemma("falls_bridge", "Log Jam Above Emerald Falls", ["waterfall"], 3, 99, "group", "",
			"Floating suitcases are wedged above the roaring drop-off!", [
				{"label": "Pull Together (Need 2+ here: +1 item each safely!)", "kind": "group_check_loot", "need": 2, "fail_dmg": 2},
				{"label": "Grab Nearest Bag & Leave Allies Behind (+2 items to you, -1 HP to allies!)", "kind": "selfish_betray", "heal": 0, "items": 2},
			]),
		_dilemma("cliff_signal", "Emergency Beacon Batteries", ["cliff", "bunker"], 5, 99, "any", "",
			"A half-charged weather beacon hums on a rock shelf — dismantle it for parts, or boost your sprint?", [
				{"label": "Salvage Parts (+1 item & Adrenaline tomorrow, but Confused 1 night)", "kind": "trade_hp_item", "dmg": 1, "items": 2, "mod": "adrenaline"},
				{"label": "Take the Spare Bulb (+1 item safely)", "kind": "free_loot", "val": 1},
			]),
		_dilemma("marsh_herbs", "Apothecary's Mangrove Roots", ["marsh", "jungle"], 2, 99, "any", "",
			"Bitter swamp roots cure poison instantly — or trade 1 item to pack a huge herbal bundle!", [
				{"label": "Chew Bitter Root (Cure Poison/Curse & +1 HP safely!)", "kind": "cleanse_free", "heal": 1},
				{"label": "Dig Deep Through Thorns (-1 Animal HP unless Bramble Vest, +2 items!)", "kind": "trade_hp_item", "dmg": 1, "items": 2, "atk": "animal"},
			]),
		_dilemma("camp_rations", "Emergency Ration Vote", [], 7, 99, "group", "",
			"Only one foil packet of airline pasta survived intact. Who eats tonight?", [
				{"label": "Give It to Your Allies (-1 HP hunger to you, +2 HP & +1 item to allies!)", "kind": "sacrifice_for_others"},
				{"label": "Eat It Yourself While They Sleep (+3 HP to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 3, "items": 0},
				{"label": "Split Cold Bites Evenly (+1 HP each)", "kind": "blessing", "heal": 1},
			]),
		_dilemma("storm_barricade", "Reinforce or Evacuate?", [], 6, 99, "any", "",
			"Howling gusts threaten to flatten your lean-to before sunrise!", [
				{"label": "Brace the Roof Together (Safe if 2+ here, else -2 Weather HP!)", "kind": "group_check", "need": 2, "fail_dmg": 2},
				{"label": "Evacuate to a Neighboring Node (Safe, drop 1 item)", "kind": "flee_drop", "val": 1},
				{"label": "Hunker Down in Your Gear (-1 Weather HP unless Poncho!)", "kind": "weather_hit", "dmg": 1},
			]),
		_dilemma("survivor_mercy", "The Weakest Link Bargain", [], 8, 99, "group", "",
			"Fatigue is setting in across the island. Will your camp pull together or cut dead weight?", [
				{"label": "Carry the Team (-1 HP to you, +2 HP & +1 item to all allies here!)", "kind": "sacrifice_for_others"},
				{"label": "Raid the Shared Stash (+2 items to you, -1 HP to allies here!)", "kind": "selfish_betray", "heal": 0, "items": 2},
			]),

		# ==================== 24 DETERMINISTIC BEASTS, NATURAL HAZARDS & RAVINE THREATS ====================
		_haz("wild_boar", "Charging Razorback Boar!", ["jungle", "beach", "marsh"], 1, 99, "any", "", "animal", 2, "",
			"A furious wild boar bursts through the hibiscus bushes! Deals 2 Animal damage (reduced by Bramble Vest!)."),
		_haz("mangrove_croc", "Mangrove Snap-Jaw Ambush!", ["marsh", "coast"], 2, 99, "any", "", "animal", 2, "",
			"Two glowing golden eyes rise silently from the muddy reeds! Deals 2 Animal damage (reduced by Bramble Vest!)."),
		_haz("frigate_raid", "Dive-Bombing Frigatebirds!", ["beach", "cliff", "coast"], 1, 99, "any", "", "animal", 1, "",
			"A noisy flock of frigatebirds swoops down tearing at hats! Deals 1 Animal damage."),
		_haz("howler_swarm", "Midnight Howler Monkey Raid!", ["jungle", "ruins"], 2, 99, "any", "", "animal", 1, "confused",
			"Shrieking howler monkeys rain green coconuts from the canopy! Deals 1 Animal damage & Confused!"),
		_haz("army_ants", "March of the Ruby Fire-Ants!", ["jungle", "marsh", "beach"], 1, 99, "any", "", "animal", 2, "",
			"A shimmering carpet of biting red ants sweeps straight through camp! Deals 2 Animal damage (Bramble Vest helps!)."),
		_haz("viper_strike", "Emerald Bamboo Viper!", ["jungle", "marsh"], 3, 99, "any", "", "animal", 1, "poisoned",
			"A coiled green viper strikes from a bamboo stalk! Deals 1 Animal damage & Poisoned (2 nights)!"),
		_haz("giant_centipede", "Bunker Millipede Stampede!", ["bunker", "ruins"], 3, 99, "any", "", "animal", 2, "",
			"Foot-long armored island centipedes skitter out of the vents! Deals 2 Animal damage."),
		_haz("stingray_shuffle", "Reef Stingray Shuffle!", ["coast", "beach"], 1, 99, "any", "", "animal", 1, "poisoned",
			"You step squarely on a camouflaged stingray in the surf! Deals 1 Animal damage & Poisoned!"),
		_haz("flash_flood", "Emerald Falls Flash Flood!", ["waterfall", "marsh"], 2, 99, "any", "", "weather", 2, "",
			"Upstream rains swell the river in seconds, washing out your ledge! Deals 2 Weather damage (Poncho helps!)."),
		_haz("rogue_wave", "King Tide Rogue Wave!", ["beach", "coast"], 2, 99, "any", "", "weather", 2, "",
			"A towering turquoise wave crashes way past the high-tide line! Deals 2 Weather damage (Poncho helps!)."),
		_haz("lava_tremor", "Caldera Tremor & Cinders!", ["volcano"], 3, 99, "any", "", "weather", 2, "",
			"Ember Caldera rumbles underfoot, showering hot cinders across camp! Deals 2 Weather damage (Poncho helps!)."),
		_haz("cliff_gale", "Shearing Cliffside Gale!", ["cliff", "volcano"], 1, 99, "any", "", "weather", 2, "",
			"Howling updrafts nearly blow your camp gear out to sea! Deals 2 Weather damage (Poncho helps!)."),
		_haz("mosquito_cloud", "Relentless Marsh Mosquitoes!", ["marsh"], 1, 99, "any", "", "animal", 1, "poisoned",
			"A buzzing cloud of twilight mosquitoes feasts relentlessly! Deals 1 Animal damage & Poisoned (2 nights)!"),
		_haz("sandfly_swarm", "No-See-Um Sandflies!", ["beach"], 1, 99, "any", "", "animal", 1, "",
			"Invisible beach sandflies keep everyone scratching all night! Deals 1 Animal damage."),
		_haz("falling_coconut", "Gravity's Tropical Joke!", ["beach", "jungle"], 1, 99, "solo", "", "none", 2, "confused",
			"BONK! A hefty ripe coconut drops straight onto your noggin from 40 feet up! Deals 2 HP & Confused!"),
		_haz("bunker_leak", "Dharma Coolant Leak!", ["bunker"], 4, 99, "any", "", "mystery", 2, "poisoned",
			"Hissing violet mist vents from a cracked Hatch pipe! Deals 2 Mystery damage (Firefly Headband helps!) & Poisoned!"),
		_haz("temple_dart", "Pressure-Plate Dart Wall!", ["ruins"], 3, 99, "any", "", "mystery", 2, "",
			"Oops — someone's foot depressed a carved sun tile! Deals 2 Mystery damage (Firefly Headband helps!)."),
		_haz("late_storm", "Super-Typhoon Outer Band!", [], 9, 99, "any", "", "weather", 3, "",
			"Late-game storm fury rips across the archipelago! Deals 3 Weather damage (Poncho & Signal Flares save lives!)."),
		# ---- 6 BRAND-NEW BIOME HAZARDS! ----
		_haz("jellyfish_bloom", "Moon-Jellyfish Surge!", ["coast"], 3, 99, "any", "", "animal", 2, "poisoned",
			"Glowing tentacles wash right across the shallow tide line! Deals 2 Animal damage & Poisoned!"),
		_haz("rockslide", "Chalk Bluff Rockslide!", ["cliff", "waterfall"], 4, 99, "any", "", "weather", 2, "",
			"Loose cliff boulders clatter straight through camp! Deals 2 Weather damage (Poncho & Flares help!)."),
		_haz("magnetic_pulse", "Hatch Electromagnetic Surge!", ["bunker", "ruins"], 6, 99, "any", "", "mystery", 2, "confused",
			"Every metal zipper floats upward for three terrifying seconds! Deals 2 Mystery damage & Confused!"),
		_haz("wasp_nest", "Canopy Paper-Wasp Swarm!", ["jungle"], 4, 99, "any", "", "animal", 2, "",
			"Someone bumped a hanging banyan nest in the dark! Deals 2 Animal damage (Bramble Vest helps!)."),
		_haz("sulfur_cloud", "Caldera Sulfur Plume!", ["volcano", "cliff"], 5, 99, "any", "", "weather", 1, "poisoned",
			"Yellow volcanic steam rolls downhill across camp! Deals 1 Weather damage & Poisoned!"),
		_haz("barracuda_snap", "Reef Barracuda Flash!", ["coast", "marsh"], 5, 99, "any", "", "animal", 2, "",
			"A silver dart rockets out of the moonlit shallows! Deals 2 Animal damage (Bramble Vest helps!)."),

		# ==================== 12 BOONS & PERMANENT COSMETIC/MODIFIER MOMENTS (DAYS 1-9!) ====================
		_boon("sea_turtle_hatch", "Baby Sea Turtle Hatching!", ["beach", "coast"], 1, 9, "any", 2, 1, "", "Turtle Friend",
			"Dozens of tiny sea turtles paddle toward the moonlit surf! Restores +2 HP, +1 item & permanent 'Turtle Friend' badge!"),
		_boon("healing_falls", "Moonlit Waterfall Mist", ["waterfall"], 1, 9, "any", 2, 0, "blessed", "",
			"Cool mineral spray washes away cuts and scrapes! Restores +2 HP & Blessed (+1 HP/night for 2 nights)!"),
		_boon("abandoned_picnic", "Intact Airline First-Class Meal!", ["beach", "jungle", "cliff"], 1, 8, "any", 1, 2, "", "",
			"Miraculously intact tiny foil trays of warm pastries & mango juice! Restores +1 HP & +2 items!"),
		_boon("flower_lei", "Hibiscus Garland Blessing", ["jungle", "waterfall"], 1, 9, "any", 1, 1, "in_love", "Hibiscus Crown",
			"Fragrant blossoms drift onto your shoulders! +1 HP, +1 item & permanent 'Hibiscus Crown' cosmetic!"),
		_boon("bunker_espresso", "Vintage Dharma Espresso Machine", ["bunker"], 1, 9, "any", 1, 1, "adrenaline", "Caffeinated",
			"Still plugged in from 1977! +1 HP, +1 item, Adrenaline tomorrow & permanent 'Caffeinated' badge!"),
		_boon("golden_sunset_nap", "Deep Hammock Slumber", [], 1, 8, "any", 2, 0, "", "",
			"For once, zero beasts, zero leaks, zero nightmares — pure ocean-wave sleep! Heals +2 HP!"),
		_boon("volcano_gems", "Warm Obsidian Pocket Stones", ["volcano", "ruins"], 2, 9, "any", 0, 2, "", "Ember-Touched",
			"Smooth warm pumice stones keep your hands toasty! Gain +2 items & permanent 'Ember-Touched' badge!"),
		_boon("dolphin_gift", "Friendly Lagoon Dolphins!", ["coast"], 1, 9, "any", 1, 2, "blessed", "Dolphin Pal",
			"Playful dolphins nudge floating supply packs right up to your toes! +1 HP, +2 items & 'Dolphin Pal' badge!"),
		_boon("ancient_warpaint", "Chalk Cliff Sun-Paint", ["cliff", "ruins"], 1, 9, "any", 1, 1, "adrenaline", "Sun-Painted",
			"Vibrant ochre clay empowers your stride! +1 HP, +1 item, Adrenaline tomorrow & 'Sun-Painted' badge!"),
		_boon("firefly_choir", "Campfire Harmony", [], 3, 9, "group", 2, 1, "blessed", "Camp Legend",
			"Sharing laughs under the stars lifts every weary survivor! Everyone heals +2 HP, +1 item & Blessed!"),
		_boon("fruit_bat_drop", "Generous Mango Fruit Bats", ["jungle", "ruins"], 1, 9, "any", 1, 2, "", "Night Owl",
			"Clumsy fruit bats drop ripe mangoes straight into your lap! +1 HP, +2 items & 'Night Owl' badge!"),
		_boon("tide_shell_harp", "Singing Tidepool Conch", ["coast", "beach"], 1, 9, "any", 2, 0, "blessed", "Wave Rider",
			"Harmonic ocean breezes soothe battered spirits! +2 HP, Blessed & 'Wave Rider' badge!"),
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


## Pick an Open-Information Day-5 Rescue Scenario valid for the current player count!
static func pick_scenario(player_count: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array = []
	for sc in SCENARIOS:
		if player_count >= int(sc.get("min_players", 1)):
			pool.append(sc)
	if pool.is_empty():
		return SCENARIOS[0]
	return pool[rng.randi() % pool.size()]
