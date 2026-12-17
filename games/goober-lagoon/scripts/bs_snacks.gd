extends RefCounted
## POWER SNACKS (UPGRADES): the run-upgrade catalog plus small helpers. Static, no state.
##   const Snacks = preload("res://scripts/bs_snacks.gd")   (or load())
##   Snacks.ALL                      Array of snack Dictionaries (see fields below)
##   Snacks.get_s(id) -> Dictionary  ({} if unknown)
##   Snacks.pool(owned, unlocked = [], players = 1) -> Array   ids that can show up in a draft
##   Snacks.roll(n, owned, unlocked, players, rng, mission = 1) -> Array   n distinct ids, rarity-weighted
##   Snacks.icon(id) -> Texture2D    64 px, cached (for HUD rows, menus)
##   Snacks.draw_icon(ci, id, centre, radius, alpha = 1.0)   vector drawing on any CanvasItem
##   Snacks.owned(main) -> Array     the run's snack ids (one entry per stack, pick order)
##   Snacks.give(main, id)           eat a snack (applies mods + effects); Snacks.reset(main)
##   Snacks.describe_owned(main) -> Array[String]   "Bouncy Beans x2: shots bounce off walls"
##   Snacks.unlockables() -> Array   [{id, name, rarity}] of META-locked snacks
## Snack fields:
##   id, name, joke (one silly line), fx (one plain effect line), rarity ("common" | "rare" |
##   "sloppy"), pack (META snack-pack id for locked snacks), tags (bullet defence coop chaos grenade vehicle move captive spicy draft),
##   food (icon shape), col (icon tint), stack (max copies), requires (ids the squad must own:
##   FUSION snacks), coop (true = only offered with 2+ players), unlock ("" = always in the pool;
##   else a META unlock id = the snack id), mods ({bs_main.mods key: value} per copy:
##   MULT keys multiply, everything else adds), eff ({effect key: value} per copy, summed;
##   bs_snack_fx.gd runs these).

const FX_PATH := "res://scripts/bs_snack_fx.gd"

## mods keys that multiply (default 1.0); every other key adds (default 0)
const MULT := ["dmg", "fire_rate", "bullet_speed", "bullet_size", "bullet_life", "move_speed", "jump",
	"invuln", "respawn_time", "grenade_r", "grenade_dmg", "hero_scale", "head_scale", "ammo",
	"gravity", "game_speed", "cam_zoom"]

const RARITY_COL := {"common": Color("8fd3ff"), "rare": Color("d38bff"), "sloppy": Color("ffd23f")}
const RARITY_W := {"common": 60.0, "rare": 30.0, "sloppy": 8.0}

const ALL := [
	# ------------------------------------------------------------------ stats
	{"id": "hot_wings", "name": "Extra Hot Wings", "joke": "Your blaster is sweating.", "fx": "Shots hit 25% harder.",
		"rarity": "common", "tags": ["bullet"], "food": "drumstick", "col": Color("ff6a2a"), "stack": 5,
		"mods": {"dmg": 1.25}},
	{"id": "turbo_taco", "name": "Turbo Taco", "joke": "Crunch faster.", "fx": "Fire 20% faster.",
		"rarity": "common", "tags": ["bullet"], "food": "taco", "col": Color("ffc23a"), "stack": 5,
		"mods": {"fire_rate": 1.2}},
	{"id": "sneaker_noodles", "name": "Sneaker Noodles", "joke": "Slurp, then sprint.", "fx": "Run 15% faster.",
		"rarity": "common", "tags": ["move"], "food": "bowl", "col": Color("ffe08a"), "stack": 3,
		"mods": {"move_speed": 1.15}},
	{"id": "spring_rolls", "name": "Spring Rolls", "joke": "Boing is a food group.", "fx": "Jump 15% higher.",
		"rarity": "common", "tags": ["move"], "food": "roll", "col": Color("e8b060"), "stack": 3,
		"mods": {"jump": 1.15}},
	{"id": "zoom_juice", "name": "Zoom Juice", "joke": "Bullets with somewhere to be.", "fx": "Shots fly 30% faster and further.",
		"rarity": "common", "tags": ["bullet"], "food": "soda", "col": Color("4fd0ff"), "stack": 3,
		"mods": {"bullet_speed": 1.3, "bullet_life": 1.15}},
	{"id": "beefy_beans", "name": "Beefy Beans", "joke": "Big beans. Big dreams.", "fx": "Shots are 35% bigger.",
		"rarity": "common", "tags": ["bullet"], "food": "bean", "col": Color("c0603a"), "stack": 3,
		"mods": {"bullet_size": 1.35}},
	{"id": "hearty_stew", "name": "Hearty Stew", "joke": "Grandma's recipe. Probably.", "fx": "+1 heart (ARCADE: +1 life).",
		"rarity": "common", "tags": ["defence"], "food": "bowl", "col": Color("b5532c"), "stack": 4,
		"mods": {"max_hp": 1}, "eff": {"arcade_life": 1}},
	{"id": "pocket_goo", "name": "Pocket Goo", "joke": "It was in your pocket the whole time.", "fx": "+4 grenades every mission, +5 max.",
		"rarity": "common", "tags": ["grenade"], "food": "jelly", "col": Color("7dff4f"), "stack": 3,
		"mods": {"bombs": 4, "bomb_max": 5}, "eff": {"bombs_now": 4}},
	{"id": "bottomless_fries", "name": "Bottomless Fries", "joke": "They just keep coming.", "fx": "Letter guns get 50% more ammo.",
		"rarity": "common", "tags": ["bullet"], "food": "fries", "col": Color("ffd23f"), "stack": 3,
		"mods": {"ammo": 1.5}},
	{"id": "gummy_armour", "name": "Gummy Armour", "joke": "Wobbly but loyal.", "fx": "Blink 60% longer after a hit.",
		"rarity": "common", "tags": ["defence"], "food": "gummy", "col": Color("ff5ab0"), "stack": 2,
		"mods": {"invuln": 1.6}},
	{"id": "power_nap", "name": "Power Nap Pudding", "joke": "Zzz... BACK!", "fx": "Downed heroes pop back twice as fast.",
		"rarity": "common", "tags": ["defence"], "food": "pudding", "col": Color("a77a4a"), "stack": 2,
		"mods": {"respawn_time": 0.5}},
	{"id": "double_dip", "name": "Double Dip", "joke": "Two chips. One dip. Zero manners.", "fx": "Every shot fires 1 extra bullet.",
		"rarity": "rare", "tags": ["bullet"], "food": "chip", "col": Color("ffcf5a"), "stack": 3,
		"mods": {"extra_shots": 1}},
	# ------------------------------------------------------------------ bullet behaviours
	{"id": "bouncy_beans", "name": "Bouncy Beans", "joke": "Boing. Boing. Boing.", "fx": "Shots bounce off walls (+1 bounce).",
		"rarity": "common", "tags": ["bullet"], "food": "bean", "col": Color("6ad0ff"), "stack": 3,
		"mods": {"bounce": 1}},
	{"id": "split_pea", "name": "Split Pea Soup", "joke": "It splits. It's in the name.", "fx": "Shots burst into 2 mini peas on the first foe.",
		"rarity": "rare", "tags": ["bullet"], "food": "bowl", "col": Color("8fd14f"), "stack": 2,
		"mods": {"split": 2}},
	{"id": "kebab_skewer", "name": "Kebab Skewer", "joke": "Three foes. One stick.", "fx": "Shots pierce 1 extra foe.",
		"rarity": "common", "tags": ["bullet"], "food": "skewer", "col": Color("d0703a"), "stack": 4,
		"mods": {"pierce": 1}},
	{"id": "homing_hummus", "name": "Homing Hummus", "joke": "It knows where you live.", "fx": "Shots gently home in on foes.",
		"rarity": "rare", "tags": ["bullet"], "food": "dip", "col": Color("e6c27a"), "stack": 3,
		"mods": {"homing": 0.8}},
	{"id": "popcorn_rounds", "name": "Popcorn Rounds", "joke": "Pop. Pop. POP.", "fx": "Shots pop in a small blast.",
		"rarity": "rare", "tags": ["bullet", "chaos"], "food": "popcorn", "col": Color("fff3c0"), "stack": 2,
		"mods": {"explode_r": 1.1}},
	{"id": "goo_gravy", "name": "Goo Gravy", "joke": "Leaves a mess. On purpose.", "fx": "Hits can leave goo puddles that hurt foes.",
		"rarity": "common", "tags": ["bullet", "chaos"], "food": "gravy", "col": Color("7dff4f"), "stack": 3,
		"eff": {"puddle": 0.12}},
	{"id": "boomerang_bagel", "name": "Boomerang Bagel", "joke": "It always comes back. Like a bagel should.", "fx": "Shots swing back for a second pass.",
		"rarity": "rare", "tags": ["bullet"], "food": "bagel", "col": Color("e0a050"), "stack": 1,
		"eff": {"boomerang": 1}},
	{"id": "jumbo_meatball", "name": "Jumbo Meatball", "joke": "Slow. Huge. Basically a planet.", "fx": "Giant shots hit 80% harder but fly slower.",
		"rarity": "rare", "tags": ["bullet"], "food": "meatball", "col": Color("a0502c"), "stack": 2,
		"mods": {"bullet_size": 2.0, "dmg": 1.8, "bullet_speed": 0.6, "fire_rate": 0.85, "bullet_life": 1.4}},
	{"id": "orbit_olives", "name": "Orbiting Olives", "joke": "Your own tiny moons.", "fx": "2 olives circle each hero, bonk foes and eat shots.",
		"rarity": "rare", "tags": ["bullet", "defence"], "food": "olive", "col": Color("5a8a2a"), "stack": 3,
		"eff": {"orbit": 2}},
	{"id": "chain_chili", "name": "Chain Chili", "joke": "Spicy enough to jump.", "fx": "Hits zap a nearby foe for half damage.",
		"rarity": "rare", "tags": ["bullet", "spicy"], "food": "pepper", "col": Color("ff3b3b"), "stack": 2,
		"eff": {"chain": 1}},
	{"id": "crit_crackers", "name": "Crit Crackers", "joke": "CRACK!", "fx": "1 hit in 6 deals triple damage.",
		"rarity": "common", "tags": ["bullet"], "food": "cracker", "col": Color("f0c060"), "stack": 3,
		"eff": {"crit": 0.16}},
	{"id": "disco_donut", "name": "Disco Donut", "joke": "Every colour of the sprinkle.", "fx": "Rainbow shots hit 10% harder.",
		"rarity": "common", "tags": ["bullet", "chaos"], "food": "donut", "col": Color("ff7ad9"), "stack": 1,
		"mods": {"dmg": 1.1}, "eff": {"disco": 1}},
	# ------------------------------------------------------------------ defence
	{"id": "bubble_tea", "name": "Bubble Tea", "joke": "One big bubble. Do not pop. (It will pop.)", "fx": "A bubble blocks one hit, regrows in 10 s.",
		"rarity": "rare", "tags": ["defence"], "food": "boba", "col": Color("c8a0ff"), "stack": 2,
		"eff": {"shield": 1}},
	{"id": "second_helping", "name": "Second Helping", "joke": "Back for seconds.", "fx": "Once per mission, a hero who'd go down bounces back.",
		"rarity": "rare", "tags": ["defence"], "food": "plate", "col": Color("ffffff"), "stack": 3,
		"mods": {"revive": 1}},
	{"id": "buddy_soup", "name": "Buddy Soup", "joke": "Best shared with a friend.", "fx": "Go down near a buddy: pop right back (ARCADE: keep the life).",
		"rarity": "common", "tags": ["defence", "coop"], "food": "bowl", "col": Color("ffb0b0"), "stack": 1, "coop": true,
		"eff": {"buddy_revive": 1}},
	{"id": "fortune_cookie", "name": "Lucky Fortune Cookie", "joke": "You will dodge. Lucky numbers: 4, 8, 15.", "fx": "20% of enemy shots miss you.",
		"rarity": "common", "tags": ["defence"], "food": "fortune", "col": Color("f0c070"), "stack": 2,
		"eff": {"dodge": 0.2}},
	{"id": "tiny_tapas", "name": "Tiny Tapas", "joke": "Small plates. Small heroes.", "fx": "Heroes shrink and dodge 25% of shots.",
		"rarity": "rare", "tags": ["defence", "chaos"], "food": "tapas", "col": Color("ff9a6a"), "stack": 1,
		"mods": {"hero_scale": 0.72}, "eff": {"dodge": 0.25}},
	{"id": "artichoke_armour", "name": "Artichoke Armour", "joke": "Leafy. Layered. Lovely.", "fx": "Rides get 50% more armour and self-repair.",
		"rarity": "common", "tags": ["vehicle", "defence"], "food": "artichoke", "col": Color("6ab04a"), "stack": 2,
		"eff": {"veh_armour": 0.5, "veh_regen": 2.0}},
	{"id": "vampire_bread", "name": "Vampire Garlic Bread", "joke": "Garlic bread... with a bite.", "fx": "Every 20 squad kills, everyone heals 1 heart.",
		"rarity": "rare", "tags": ["defence"], "food": "bread", "col": Color("f0d080"), "stack": 2,
		"eff": {"kill_heal": 1}},
	# ------------------------------------------------------------------ co-op
	{"id": "huddle_hotpot", "name": "Huddle Hotpot", "joke": "Share the pot, share the power.", "fx": "Shots hit 40% harder with a buddy within 5 m.",
		"rarity": "common", "tags": ["coop", "bullet"], "food": "pot", "col": Color("ff8a3a"), "stack": 3, "coop": true,
		"eff": {"huddle": 0.4}},
	{"id": "high_five_fries", "name": "High-Five Fries", "joke": "Up top!", "fx": "Bump into a buddy: both heal 1 heart (8 s cooldown).",
		"rarity": "common", "tags": ["coop", "defence"], "food": "fries", "col": Color("ffb03a"), "stack": 1, "coop": true,
		"eff": {"highfive": 1}},
	{"id": "tether_taffy", "name": "Tether Taffy", "joke": "Stretchy. Zappy. Sticky.", "fx": "Zappy taffy beams link buddies and hurt foes.",
		"rarity": "rare", "tags": ["coop", "chaos"], "food": "taffy", "col": Color("ff9ad8"), "stack": 2, "coop": true,
		"eff": {"tether": 1}},
	{"id": "last_bowl_ramen", "name": "Last Bowl Ramen", "joke": "When you're the last one at the table...", "fx": "The last hero standing hits 2x harder and fires 50% faster.",
		"rarity": "rare", "tags": ["coop", "spicy"], "food": "ramen", "col": Color("ffd080"), "stack": 1, "coop": true,
		"eff": {"rage": 1}},
	{"id": "conga_corn", "name": "Conga Corn", "joke": "Everybody follow the leader!", "fx": "Slingshotted stragglers fling a ring of shots.",
		"rarity": "common", "tags": ["coop", "chaos", "move"], "food": "corn", "col": Color("ffe040"), "stack": 1, "coop": true,
		"eff": {"sling_ring": 10}},
	{"id": "potluck_pie", "name": "Potluck Pie", "joke": "Everyone brought something.", "fx": "Every pickup gives ALL heroes 2 grenades.",
		"rarity": "common", "tags": ["coop", "grenade"], "food": "pie", "col": Color("d0803a"), "stack": 2, "coop": true,
		"eff": {"potluck": 2}},
	# ------------------------------------------------------------------ chaos
	{"id": "jumping_jellybeans", "name": "Jumping Jellybeans", "joke": "Every hop is a party.", "fx": "Every jump fires a ring of 8 shots.",
		"rarity": "rare", "tags": ["chaos", "move", "bullet"], "food": "jellybean", "col": Color("ff4f8a"), "stack": 2,
		"eff": {"jump_ring": 8}},
	{"id": "confetti_cake", "name": "Confetti Cake", "joke": "SURPRISE!!", "fx": "Beaten foes sometimes leave a confetti bomb.",
		"rarity": "common", "tags": ["chaos"], "food": "cake", "col": Color("ff9ad8"), "stack": 3,
		"eff": {"confetti_bomb": 0.22}},
	{"id": "big_head_brioche", "name": "Big Head Brioche", "joke": "Brain food. Very effective.", "fx": "HUGE heads, and +10% damage (brains).",
		"rarity": "common", "tags": ["chaos"], "food": "brioche", "col": Color("e8a050"), "stack": 1,
		"mods": {"head_scale": 1.8, "dmg": 1.1}},
	{"id": "grenade_gumdrops", "name": "Grenade Gumdrops", "joke": "It's raining goo!", "fx": "Hurting a boss rains goo grenades on it.",
		"rarity": "rare", "tags": ["chaos", "grenade"], "food": "gumdrop", "col": Color("7dff4f"), "stack": 2,
		"eff": {"boss_rain": 1}},
	{"id": "moon_pie", "name": "Moon Pie", "joke": "One small bite for a hero.", "fx": "Floaty low-gravity jumps.",
		"rarity": "common", "tags": ["move", "chaos"], "food": "moonpie", "col": Color("c0b090"), "stack": 1,
		"mods": {"gravity": 0.72}},
	{"id": "pound_cake", "name": "Ground Pound Cake", "joke": "Thud. THUD. THUUUD.", "fx": "Big landings blast nearby foes.",
		"rarity": "common", "tags": ["move", "chaos"], "food": "cake", "col": Color("e8c070"), "stack": 2,
		"eff": {"stomp": 1}},
	# ------------------------------------------------------------------ grenades
	{"id": "popcorn_grenades", "name": "Popcorn Grenades", "joke": "One pop becomes many pops.", "fx": "Goo grenades burst into 3 mini grenades.",
		"rarity": "rare", "tags": ["grenade", "chaos"], "food": "popcorn", "col": Color("ffe070"), "stack": 1,
		"eff": {"cluster": 3}},
	{"id": "super_ball_bombs", "name": "Super Ball Bombs", "joke": "Boing... boing... KABOOM.", "fx": "Grenades bounce 2 more times, blasts 25% bigger.",
		"rarity": "common", "tags": ["grenade"], "food": "gumball", "col": Color("ff5a5a"), "stack": 2,
		"mods": {"grenade_r": 1.25}, "eff": {"bomb_bounce": 2}},
	{"id": "grenade_garden", "name": "Grenade Garden", "joke": "Grows back if you water it.", "fx": "Every 12 s each hero regrows a grenade.",
		"rarity": "common", "tags": ["grenade"], "food": "sprout", "col": Color("5ed46a"), "stack": 2,
		"eff": {"bomb_regen": 1}},
	{"id": "hot_potato", "name": "Hot Potato", "joke": "Don't hold it!", "fx": "Grenades hit 50% harder.",
		"rarity": "common", "tags": ["grenade"], "food": "potato", "col": Color("c89050"), "stack": 3,
		"mods": {"grenade_dmg": 1.5}},
	# ------------------------------------------------------------------ vehicles
	{"id": "ejector_espresso", "name": "Ejector Espresso", "joke": "Wake up and BLAST off.", "fx": "Hopping out of a ride sets off a friendly blast.",
		"rarity": "common", "tags": ["vehicle", "chaos"], "food": "coffee", "col": Color("8a5a3a"), "stack": 1,
		"eff": {"exit_boom": 1}},
	{"id": "road_trip_mix", "name": "Road Trip Trail Mix", "joke": "Are we there yet?", "fx": "While riding, regain a heart every 6 s.",
		"rarity": "common", "tags": ["vehicle", "defence"], "food": "trailmix", "col": Color("c08a50"), "stack": 1,
		"eff": {"ride_heal": 1}},
	# ------------------------------------------------------------------ captives
	{"id": "thank_you_toffee", "name": "Thank-You Toffee", "joke": "Grateful interns bake for you.", "fx": "Freed captives drop an extra goodie.",
		"rarity": "common", "tags": ["captive"], "food": "toffee", "col": Color("d09040"), "stack": 2,
		"eff": {"captive_gift": 1}},
	{"id": "pep_rally_punch", "name": "Pep Rally Punch", "joke": "WOOO! GO HEROES!", "fx": "Freeing a captive heals everyone 1 heart + 3 s sparkle shield.",
		"rarity": "rare", "tags": ["captive", "defence"], "food": "punch", "col": Color("ff5a8a"), "stack": 1,
		"eff": {"captive_cheer": 1}},
	{"id": "intern_drone", "name": "Intern Drone Donut", "joke": "The intern built a drone. Out of a donut.", "fx": "Freed captives hover by a hero and shoot for 20 s.",
		"rarity": "rare", "tags": ["captive", "chaos", "bullet"], "food": "donut", "col": Color("6ad0ff"), "stack": 1,
		"unlock": "intern_drone", "pack": "snacks_drive", "eff": {"drone": 1}},
	# ------------------------------------------------------------------ spicy trade-offs
	{"id": "glass_noodles", "name": "Glass Noodles", "joke": "Fragile. Ferocious.", "fx": "Shots hit 2x harder, but -2 hearts (ARCADE: -1 life).",
		"rarity": "rare", "tags": ["spicy", "bullet"], "food": "noodles", "col": Color("c0f0ff"), "stack": 1,
		"mods": {"dmg": 2.0, "max_hp": -2}, "eff": {"arcade_life": -1}},
	{"id": "sugar_rush", "name": "Sugar Rush", "joke": "AAAAAAAAAAAAA", "fx": "Fire 70% faster, but shots wobble all over.",
		"rarity": "rare", "tags": ["spicy", "bullet"], "food": "candy", "col": Color("ff5ad0"), "stack": 1,
		"mods": {"fire_rate": 1.7}, "eff": {"wobble": 14.0}},
	{"id": "ghost_pepper", "name": "Ghost Pepper", "joke": "So hot it's see-through.", "fx": "Shots pierce 3 foes and home, but hit 30% softer.",
		"rarity": "rare", "tags": ["spicy", "bullet"], "food": "pepper", "col": Color("e8e8ff"), "stack": 1,
		"mods": {"pierce": 3, "homing": 0.6, "dmg": 0.7}},
	{"id": "lead_lasagna", "name": "Lead Lasagna", "joke": "Heavy. Cheesy. Devastating.", "fx": "+60% damage, bigger shots; run and jump slower.",
		"rarity": "common", "tags": ["spicy", "bullet"], "food": "lasagna", "col": Color("e0603a"), "stack": 2,
		"mods": {"dmg": 1.6, "bullet_size": 1.3, "move_speed": 0.85, "jump": 0.93}},
	{"id": "diet_soda", "name": "Diet Soda", "joke": "Zero calories. Zero hearts.", "fx": "Run 25% faster, jump higher, but -1 heart.",
		"rarity": "common", "tags": ["spicy", "move"], "food": "soda", "col": Color("d0d0d0"), "stack": 1,
		"mods": {"move_speed": 1.25, "jump": 1.1, "max_hp": -1}},
	{"id": "mystery_meat", "name": "Mystery Meat", "joke": "Don't ask. Just chew.", "fx": "Get 2 random snacks now... it eats one you own.",
		"rarity": "common", "tags": ["spicy", "chaos"], "food": "mystery", "col": Color("b07ad0"), "stack": 3,
		"eff": {"mystery": 1}},
	{"id": "triple_espresso", "name": "Triple Espresso", "joke": "Everything is FAST now.", "fx": "The whole game runs 15% faster. You too!",
		"rarity": "rare", "tags": ["spicy", "chaos"], "food": "coffee", "col": Color("5a3a2a"), "stack": 1,
		"unlock": "triple_espresso", "pack": "snacks_chaos", "mods": {"game_speed": 1.15}},
	# ------------------------------------------------------------------ draft snacks
	{"id": "bigger_menu", "name": "Bigger Menu", "joke": "Ooh, specials!", "fx": "Future drafts show 1 more card.",
		"rarity": "rare", "tags": ["draft"], "food": "menu", "col": Color("ffd23f"), "stack": 1,
		"eff": {"draft_cards": 1}},
	{"id": "doggy_bag", "name": "Doggy Bag", "joke": "Save some for later.", "fx": "+1 reroll in every draft.",
		"rarity": "common", "tags": ["draft"], "food": "bag", "col": Color("c09060"), "stack": 2,
		"eff": {"draft_rerolls": 1}},
	# ------------------------------------------------------------------ sloppy (legendary)
	{"id": "slop_buffet", "name": "All-You-Can-Slop Buffet", "joke": "Yes. To everything.", "fx": "+1 bounce, +1 pierce, +20% damage and fire rate.",
		"rarity": "sloppy", "tags": ["bullet"], "food": "plate", "col": Color("ffd23f"), "stack": 2,
		"mods": {"bounce": 1, "pierce": 1, "dmg": 1.2, "fire_rate": 1.2}},
	{"id": "pizza_party", "name": "Infinite Pizza Party", "joke": "Everybody gets a slice. Forever.", "fx": "Everyone heals 1 heart every 10 s.",
		"rarity": "sloppy", "tags": ["defence", "coop"], "food": "pizza", "col": Color("ffb03a"), "stack": 1,
		"unlock": "pizza_party", "pack": "snacks_sloppy2", "eff": {"regen": 1}},
	{"id": "golden_gobstopper", "name": "Golden Goo Gobstopper", "joke": "Shiny. Sticky. Unstoppable.", "fx": "Every 5th shot is a giant golden exploding slug.",
		"rarity": "sloppy", "tags": ["bullet", "chaos"], "food": "gobstopper", "col": Color("ffd23f"), "stack": 1,
		"unlock": "golden_gobstopper", "pack": "snacks_sloppy1", "eff": {"golden": 1}},
	{"id": "mirror_muffin", "name": "Mirror Muffin", "joke": "Your shadow wants a turn.", "fx": "Every shot also fires out the back.",
		"rarity": "sloppy", "tags": ["bullet", "chaos"], "food": "muffin", "col": Color("9ad7f5"), "stack": 1,
		"unlock": "mirror_muffin", "pack": "snacks_sloppy1", "eff": {"mirror": 1}},
	{"id": "slop_storm", "name": "Slop Storm Souffle", "joke": "It rises. Then it rains.", "fx": "Every kill launches 2 homing peas.",
		"rarity": "sloppy", "tags": ["bullet", "chaos"], "food": "souffle", "col": Color("ffe8a0"), "stack": 1,
		"unlock": "slop_storm", "pack": "snacks_sloppy2", "eff": {"kill_peas": 2}},
	{"id": "nuclear_nachos", "name": "Nuclear Nachos", "joke": "Cheese-powered. Do not microwave.", "fx": "Every 30 squad kills, a NACHO NUKE hits every foe on screen.",
		"rarity": "sloppy", "tags": ["chaos"], "food": "nacho", "col": Color("ffc23a"), "stack": 1,
		"unlock": "nuclear_nachos", "pack": "snacks_forbidden", "eff": {"nuke": 1}},
	# ------------------------------------------------------------------ FUSIONS (need their ingredients)
	{"id": "pinball_pierogi", "name": "Pinball Pierogi", "joke": "TILT! TILT! TILT!", "fx": "+2 bounces, and every bounce spits a mini pea.",
		"rarity": "sloppy", "tags": ["bullet", "fusion"], "food": "pierogi", "col": Color("ffe0a0"), "stack": 1,
		"requires": ["bouncy_beans", "split_pea"], "mods": {"bounce": 2}, "eff": {"bounce_split": 1}},
	{"id": "seeker_sausages", "name": "Seeker Sausages", "joke": "Heat-seeking. Meat-seeking.", "fx": "Sharper homing, bigger pops, +30% damage.",
		"rarity": "sloppy", "tags": ["bullet", "fusion"], "food": "hotdog", "col": Color("d0603a"), "stack": 1,
		"requires": ["homing_hummus", "popcorn_rounds"], "mods": {"homing": 0.8, "explode_r": 0.8, "dmg": 1.3}},
	{"id": "group_hug_gumbo", "name": "Group Hug Gumbo", "joke": "Bring it in!", "fx": "High-fives blast a shockwave; huddle range doubles.",
		"rarity": "sloppy", "tags": ["coop", "fusion"], "food": "pot", "col": Color("ff6a8a"), "stack": 1, "coop": true,
		"requires": ["huddle_hotpot", "high_five_fries"], "eff": {"hug_boom": 1, "huddle_range": 5.0, "huddle": 0.2}},
	{"id": "thunder_sub", "name": "Thunder Sub", "joke": "A foot-long of lightning.", "fx": "Taffy beams zap 2x and chain to 2 more foes.",
		"rarity": "sloppy", "tags": ["coop", "fusion"], "food": "sub", "col": Color("8ad0ff"), "stack": 1, "coop": true,
		"requires": ["tether_taffy", "chain_chili"], "eff": {"tether": 1, "tether_chain": 2}},
	{"id": "pogo_pancakes", "name": "Pogo Pancakes", "joke": "Stack 'em high. Hop 'em higher.", "fx": "Landings ALSO fire a ring; jump 20% higher.",
		"rarity": "sloppy", "tags": ["move", "chaos", "fusion"], "food": "pancake", "col": Color("e8b060"), "stack": 1,
		"requires": ["jumping_jellybeans", "spring_rolls"], "mods": {"jump": 1.2}, "eff": {"land_ring": 8}},
	{"id": "fondue_volcano", "name": "Fondue Volcano", "joke": "Cheese lava. The friendly kind.", "fx": "Puddles grow huge; every grenade leaves one.",
		"rarity": "sloppy", "tags": ["grenade", "chaos", "fusion"], "food": "fondue", "col": Color("ffc23a"), "stack": 1,
		"requires": ["goo_gravy", "hot_potato"], "eff": {"puddle_big": 1, "bomb_puddle": 1, "puddle": 0.08}},
	{"id": "popcorn_apocalypse", "name": "Popcorn Apocalypse", "joke": "The sky is snacking.", "fx": "Mini grenades pop AGAIN; boss rain falls 2x.",
		"rarity": "sloppy", "tags": ["grenade", "chaos", "fusion"], "food": "popcorn", "col": Color("ff9a3a"), "stack": 1,
		"requires": ["popcorn_grenades", "grenade_gumdrops"], "eff": {"cluster_gen": 1, "boss_rain": 1}},
	{"id": "bubble_wrap_burrito", "name": "Bubble Wrap Burrito", "joke": "Pop pop pop pop pop.", "fx": "Popping bubbles blast foes; bubbles regrow 2x faster.",
		"rarity": "sloppy", "tags": ["defence", "fusion"], "food": "burrito", "col": Color("c8e0ff"), "stack": 1,
		"requires": ["bubble_tea", "second_helping"], "eff": {"shield_boom": 1, "shield": 1}},
	{"id": "meatball_moons", "name": "Meatball Moons", "joke": "That's no moon. It's a meatball.", "fx": "+2 giant orbiters that hit 2x harder.",
		"rarity": "sloppy", "tags": ["bullet", "defence", "fusion"], "food": "meatball", "col": Color("c06a3a"), "stack": 1,
		"requires": ["orbit_olives", "jumbo_meatball"], "eff": {"orbit": 2, "orbit_big": 1}},
	{"id": "phoenix_pho", "name": "Phoenix Pho", "joke": "Rise from the broth!", "fx": "+2 revives per mission; revived heroes erupt in a ring of fire.",
		"rarity": "sloppy", "tags": ["defence", "spicy", "fusion"], "food": "ramen", "col": Color("ff6a2a"), "stack": 1,
		"requires": ["glass_noodles", "second_helping"], "mods": {"revive": 2}, "eff": {"revive_ring": 12}},
	# ------------------------------------------------------------------ META unlocks (Slop Lab snack packs)
	{"id": "snack_drawer", "name": "Snack Drawer Surprise", "joke": "Who put a grenade in here?", "fx": "+1 heart, +3 grenades a mission, +10% damage.",
		"rarity": "common", "tags": ["defence", "grenade"], "food": "bag", "col": Color("ffb0b0"), "stack": 2,
		"unlock": "snack_drawer", "pack": "snacks_pantry", "mods": {"max_hp": 1, "dmg": 1.1}, "eff": {"bombs_now": 3, "arcade_life": 1}},
	{"id": "cereal_crunch", "name": "Cereal Crunch", "joke": "Part of a balanced breakfast blast.", "fx": "Fire 15% faster and run 10% faster.",
		"rarity": "common", "tags": ["bullet", "move"], "food": "bowl", "col": Color("ffcf5a"), "stack": 3,
		"unlock": "cereal_crunch", "pack": "snacks_pantry", "mods": {"fire_rate": 1.15, "move_speed": 1.1}},
	{"id": "rubber_ravioli", "name": "Rubber Ravioli", "joke": "Pasta that refuses to sit still.", "fx": "+2 bounces and shots last 30% longer.",
		"rarity": "rare", "tags": ["bullet"], "food": "pierogi", "col": Color("ff9a6a"), "stack": 2,
		"unlock": "rubber_ravioli", "pack": "snacks_bouncy", "mods": {"bounce": 2, "bullet_life": 1.3}},
	{"id": "trampoline_toast", "name": "Trampoline Toast", "joke": "Butter side BOING.", "fx": "Jump 30% higher; big landings fire a ring.",
		"rarity": "rare", "tags": ["move", "chaos"], "food": "bread", "col": Color("e8b060"), "stack": 1,
		"unlock": "trampoline_toast", "pack": "snacks_bouncy", "mods": {"jump": 1.3}, "eff": {"land_ring": 6}},
	{"id": "lava_lollipop", "name": "Lava Lollipop", "joke": "Lick at your own risk.", "fx": "Shots hit 2.5x harder and pop, but -3 hearts (ARCADE: -1 life).",
		"rarity": "sloppy", "tags": ["spicy", "bullet"], "food": "candy", "col": Color("ff4a1a"), "stack": 1,
		"unlock": "lava_lollipop", "pack": "snacks_spicy", "mods": {"dmg": 2.5, "max_hp": -3, "explode_r": 0.8}, "eff": {"arcade_life": -1}},
	{"id": "wasabi_wallop", "name": "Wasabi Wallop", "joke": "Clears your sinuses AND the screen.", "fx": "1 hit in 3 crits, but shots wobble a bit.",
		"rarity": "rare", "tags": ["spicy", "bullet"], "food": "jelly", "col": Color("8fe04f"), "stack": 1,
		"unlock": "wasabi_wallop", "pack": "snacks_spicy", "eff": {"crit": 0.33, "wobble": 7.0}},
	{"id": "friendship_fries", "name": "Friendship Bracelet Fries", "joke": "BFF: Best Fries Forever.", "fx": "Huddle bonus +60% and reaches 9 m.",
		"rarity": "rare", "tags": ["coop", "bullet"], "food": "fries", "col": Color("ff7ad9"), "stack": 1, "coop": true,
		"unlock": "friendship_fries", "pack": "snacks_buddy", "eff": {"huddle": 0.6, "huddle_range": 4.0}},
	{"id": "group_photo_pudding", "name": "Group Photo Pudding", "joke": "Everybody say CHEESE!", "fx": "Go down near a buddy: pop back AND bubble up.",
		"rarity": "rare", "tags": ["coop", "defence"], "food": "pudding", "col": Color("ffd0e0"), "stack": 1, "coop": true,
		"unlock": "group_photo_pudding", "pack": "snacks_buddy", "eff": {"buddy_revive": 1, "shield": 1}},
	{"id": "monster_truck_muffin", "name": "Monster Truck Muffin", "joke": "Vroom. Crumb. Vroom.", "fx": "Rides get 2x armour, fast repairs, and exits go BOOM.",
		"rarity": "rare", "tags": ["vehicle", "chaos"], "food": "muffin", "col": Color("ff6a2a"), "stack": 1,
		"unlock": "monster_truck_muffin", "pack": "snacks_drive", "eff": {"veh_armour": 1.0, "veh_regen": 4.0, "exit_boom": 1}},
	{"id": "mochi_mortar", "name": "Mega Mochi Mortar", "joke": "Squishy. Then very not squishy.", "fx": "Grenades blast 60% bigger, hit harder and split in 2.",
		"rarity": "sloppy", "tags": ["grenade", "chaos"], "food": "gumdrop", "col": Color("ffb0e0"), "stack": 1,
		"unlock": "mochi_mortar", "pack": "snacks_boom", "mods": {"grenade_r": 1.6, "grenade_dmg": 1.5}, "eff": {"cluster": 2, "bombs_now": 3}},
	{"id": "kaboom_kebab", "name": "Kaboom Kebab", "joke": "Skewered. Then exploded.", "fx": "Shots pierce 2 foes and every hit pops.",
		"rarity": "rare", "tags": ["bullet", "chaos"], "food": "skewer", "col": Color("ff5a3a"), "stack": 1,
		"unlock": "kaboom_kebab", "pack": "snacks_boom", "mods": {"pierce": 2, "explode_r": 0.9}},
	{"id": "bouncy_castle_cake", "name": "Bouncy Castle Cake", "joke": "No shoes in the cake.", "fx": "Super floaty jumps; every landing thumps foes.",
		"rarity": "rare", "tags": ["move", "chaos"], "food": "cake", "col": Color("9ad7f5"), "stack": 1,
		"unlock": "bouncy_castle_cake", "pack": "snacks_chaos", "mods": {"gravity": 0.55}, "eff": {"stomp": 2}},
	{"id": "meal_deal", "name": "Mega Meal Deal", "joke": "Would you like to supersize your blaster?", "fx": "+40% damage, +30% fire rate, +1 shot.",
		"rarity": "sloppy", "tags": ["bullet", "fusion"], "food": "drumstick", "col": Color("ffb03a"), "stack": 1,
		"unlock": "meal_deal", "pack": "snacks_fusion", "requires": ["hot_wings", "turbo_taco"], "mods": {"dmg": 1.4, "fire_rate": 1.3, "extra_shots": 1}},
	{"id": "sundae_storm", "name": "Sundae Storm", "joke": "With sprinkles. Of doom.", "fx": "Kills launch homing peas AND leave confetti bombs.",
		"rarity": "sloppy", "tags": ["chaos", "fusion"], "food": "cake", "col": Color("ff9ad8"), "stack": 1,
		"unlock": "sundae_storm", "pack": "snacks_fusion", "requires": ["confetti_cake", "crit_crackers"], "eff": {"kill_peas": 2, "confetti_bomb": 0.25}},
	{"id": "forbidden_fruitcake", "name": "Forbidden Fruitcake", "joke": "Nobody knows who baked it. Nobody.", "fx": "+50% damage, fire rate and size; -2 hearts; the game speeds up.",
		"rarity": "sloppy", "tags": ["spicy", "chaos"], "food": "cake", "col": Color("7a3a8a"), "stack": 1,
		"unlock": "forbidden_fruitcake", "pack": "snacks_forbidden", "mods": {"dmg": 1.5, "fire_rate": 1.5, "bullet_size": 1.3, "max_hp": -2, "game_speed": 1.1}, "eff": {"arcade_life": -1}},
]

static var _by_id: Dictionary = {}
static var _icons: Dictionary = {}


static func _index() -> Dictionary:
	if _by_id.is_empty():
		for s in ALL:
			_by_id[String(s["id"])] = s
	return _by_id


static func get_s(id: String) -> Dictionary:
	return _index().get(id, {})


static func exists(id: String) -> bool:
	return _index().has(id)


static func is_fusion(id: String) -> bool:
	return not (get_s(id).get("requires", []) as Array).is_empty()


static func count_of(owned: Array, id: String) -> int:
	var n := 0
	for o in owned:
		if String(o) == id:
			n += 1
	return n


## Ids that may be offered: unlocked, not at max stacks, fusion ingredients owned, co-op ones only with 2+ heroes.
static func pool(owned: Array, unlocked: Array = [], players: int = 1) -> Array:
	var out: Array = []
	for s in ALL:
		var id := String(s["id"])
		var ul := String(s.get("unlock", ""))
		if ul != "" and not unlocked.has(ul):
			continue
		if bool(s.get("coop", false)) and players < 2:
			continue
		if count_of(owned, id) >= int(s.get("stack", 1)):
			continue
		var ok := true
		for r in s.get("requires", []):
			if not owned.has(String(r)):
				ok = false
				break
		if ok:
			out.append(id)
	return out


## n distinct ids, weighted by rarity (sloppies get likelier as missions go on; fusions are
## strongly favoured once ready). Never returns more than the pool holds.
static func roll(n: int, owned: Array, unlocked: Array, players: int, rng: RandomNumberGenerator, mission: int = 1, luck: Dictionary = {}) -> Array:
	var pl := pool(owned, unlocked, players)
	var out: Array = []
	var sloppy_w := float(RARITY_W["sloppy"]) + 4.0 * float(clampi(mission, 0, 7))
	# a ready fusion usually gets a seat at the table (60%)
	var ready: Array = []
	for id in pl:
		if is_fusion(String(id)):
			ready.append(id)
	if not ready.is_empty() and n > 0 and rng.randf() < 0.6:
		var fid = ready[rng.randi() % ready.size()]
		out.append(fid)
		pl.erase(fid)
	while out.size() < n and not pl.is_empty():
		var tot := 0.0
		var ws: Array = []
		for id in pl:
			var s := get_s(String(id))
			var w := float(RARITY_W.get(String(s["rarity"]), 10.0))
			if String(s["rarity"]) == "sloppy":
				w = sloppy_w * (1.0 + float(luck.get("luck_sloppy", 0.0)))
			elif String(s["rarity"]) == "rare":
				w *= 1.0 + float(luck.get("luck_rare", 0.0))
			if is_fusion(String(id)):
				w = 40.0
			# tag synergy: a little nudge toward tags the squad already eats
			for t in s.get("tags", []):
				for o in owned:
					if (get_s(String(o)).get("tags", []) as Array).has(t):
						w *= 1.04
			ws.append(w)
			tot += w
		var r := rng.randf() * tot
		var pick := 0
		for i in ws.size():
			r -= float(ws[i])
			if r <= 0.0:
				pick = i
				break
		out.append(pl[pick])
		pl.remove_at(pick)
	return out


static func unlockables() -> Array:
	var out: Array = []
	for s in ALL:
		if String(s.get("unlock", "")) != "":
			out.append({"id": s["id"], "name": s["name"], "rarity": s["rarity"], "unlock": s["unlock"]})
	return out


# ---------------------------------------------------------------- run state (lives in bs_snack_fx.gd)

static func fx(main: Node, create: bool = true) -> Node:
	if main == null or not is_instance_valid(main):
		return null
	for c in main.get_children():
		if c.is_in_group("bs_snack_fx"):
			return c
	if not create or not ResourceLoader.exists(FX_PATH):
		return null
	var n: Node = load(FX_PATH).new()
	n.name = "SnackFx"
	main.add_child(n)
	if n.has_method("setup"):
		n.setup(main)
	return n


static func owned(main: Node) -> Array:
	var f := fx(main, false)
	return (f.owned as Array).duplicate() if f != null else []


static func give(main: Node, id: String) -> void:
	var f := fx(main)
	if f != null:
		f.give(id)


static func reset(main: Node) -> void:
	var f := fx(main, false)
	if f != null:
		f.reset()


static func describe_owned(main: Node) -> Array[String]:
	var out: Array[String] = []
	var seen: Array = []
	var own := owned(main)
	for id in own:
		if seen.has(id):
			continue
		seen.append(id)
		var s := get_s(String(id))
		if s.is_empty():
			continue
		var n := count_of(own, String(id))
		out.append("%s%s: %s" % [s["name"], (" x%d" % n) if n > 1 else "", s["fx"]])
	return out


# ---------------------------------------------------------------- icons
## Each food is a list of primitives in a -1..1 box (y down):
##   ["c", Vector2 centre, radius, Color]   ["r", Rect2, Color]   ["p", PackedVector2Array, Color]
##   ["l", a, b, width, Color]   Colours: Color values, or "m" (main tint), "d" (darker tint), "l" (lighter)

static func _shapes(food: String) -> Array:
	match food:
		"drumstick":
			return [["l", Vector2(0.25, 0.25), Vector2(0.7, 0.7), 0.22, Color("f4efe2")], ["c", Vector2(0.75, 0.62), 0.14, Color("f4efe2")], ["c", Vector2(0.62, 0.75), 0.14, Color("f4efe2")],
				["c", Vector2(-0.15, -0.15), 0.62, "m"], ["c", Vector2(-0.3, -0.3), 0.2, "l"]]
		"taco":
			return [["p", PackedVector2Array([Vector2(-0.9, 0.45), Vector2(0.9, 0.45), Vector2(0.6, -0.25), Vector2(0, -0.5), Vector2(-0.6, -0.25)]), Color("5ed46a")],
				["p", _half(Vector2(0, 0.45), 0.85), "m"], ["c", Vector2(-0.3, -0.05), 0.12, Color("ff5a5a")], ["c", Vector2(0.25, -0.12), 0.12, Color("ff5a5a")]]
		"bowl", "pot", "ramen", "gravy", "fondue":
			var extra: Array = []
			if food == "ramen":
				extra = [["l", Vector2(-0.4, -0.1), Vector2(0.5, -0.9), 0.08, Color("c08a50")], ["l", Vector2(-0.1, -0.1), Vector2(0.75, -0.75), 0.08, Color("c08a50")]]
			if food == "pot":
				extra = [["r", Rect2(-1.0, -0.15, 0.25, 0.15), Color("444a5a")], ["r", Rect2(0.75, -0.15, 0.25, 0.15), Color("444a5a")]]
			return extra + [["c", Vector2(0, -0.05), 0.82, "l"], ["r", Rect2(-0.9, -0.1, 1.8, 0.2), "l"],
				["p", PackedVector2Array([Vector2(-0.9, 0.0), Vector2(0.9, 0.0), Vector2(0.55, 0.7), Vector2(-0.55, 0.7)]), "d"],
				["r", Rect2(-0.92, -0.12, 1.84, 0.18), "m"], ["c", Vector2(-0.3, -0.1), 0.1, Color(1, 1, 1, 0.8)]]
		"roll", "sub", "burrito":
			return [["c", Vector2(-0.55, 0), 0.4, "m"], ["c", Vector2(0.55, 0), 0.4, "m"], ["r", Rect2(-0.55, -0.4, 1.1, 0.8), "m"],
				["l", Vector2(-0.3, -0.35), Vector2(-0.1, 0.35), 0.08, "d"], ["l", Vector2(0.15, -0.35), Vector2(0.35, 0.35), 0.08, "d"], ["c", Vector2(-0.5, -0.15), 0.1, "l"]]
		"soda", "punch", "boba", "coffee", "milk":
			var top: Color = Color("ffffff")
			var arr: Array = [["p", PackedVector2Array([Vector2(-0.55, -0.6), Vector2(0.55, -0.6), Vector2(0.42, 0.85), Vector2(-0.42, 0.85)]), "m"],
				["r", Rect2(-0.62, -0.72, 1.24, 0.18), top], ["r", Rect2(-0.48, -0.1, 0.96, 0.3), "l"]]
			if food == "boba":
				arr += [["c", Vector2(-0.2, 0.6), 0.1, Color("3a2a2a")], ["c", Vector2(0.15, 0.55), 0.1, Color("3a2a2a")], ["c", Vector2(0, 0.7), 0.1, Color("3a2a2a")]]
			if food != "coffee":
				arr.append(["l", Vector2(0.1, -0.7), Vector2(0.35, -1.0), 0.1, Color("ff5a5a")])
			else:
				arr.append(["c", Vector2(0.7, 0.1), 0.22, "d"])
			return arr
		"bean", "jellybean":
			return [["c", Vector2(-0.25, 0.1), 0.55, "m"], ["c", Vector2(0.3, -0.1), 0.5, "m"], ["c", Vector2(-0.3, -0.15), 0.15, "l"]]
		"jelly", "gummy", "pudding":
			return [["p", PackedVector2Array([Vector2(-0.7, 0.7), Vector2(0.7, 0.7), Vector2(0.5, -0.4), Vector2(-0.5, -0.4)]), "m"],
				["c", Vector2(0, -0.4), 0.5, "m"], ["c", Vector2(-0.22, -0.45), 0.13, "l"], ["r", Rect2(-0.8, 0.65, 1.6, 0.14), Color("f4efe2")]]
		"fries", "chip":
			if food == "chip":
				return [["p", PackedVector2Array([Vector2(-0.8, 0.6), Vector2(0.8, 0.5), Vector2(0.1, -0.8)]), "m"], ["c", Vector2(-0.1, 0.1), 0.1, "d"], ["c", Vector2(0.25, 0.25), 0.08, "d"]]
			return [["r", Rect2(-0.55, -0.8, 0.2, 0.9), "m"], ["r", Rect2(-0.25, -0.95, 0.2, 1.0), "m"], ["r", Rect2(0.05, -0.85, 0.2, 0.9), "m"], ["r", Rect2(0.35, -0.75, 0.2, 0.9), "m"],
				["p", PackedVector2Array([Vector2(-0.7, -0.1), Vector2(0.7, -0.1), Vector2(0.55, 0.85), Vector2(-0.55, 0.85)]), Color("ff3b5c")], ["c", Vector2(0, 0.35), 0.18, Color("ffd23f")]]
		"skewer":
			return [["l", Vector2(-0.95, 0.95), Vector2(0.95, -0.95), 0.08, Color("c8a070")], ["c", Vector2(-0.45, 0.45), 0.3, "m"], ["c", Vector2(0.0, 0.0), 0.3, Color("5ed46a")], ["c", Vector2(0.45, -0.45), 0.3, "m"]]
		"dip":
			return [["c", Vector2(0, 0.2), 0.75, Color("f4efe2")], ["c", Vector2(0, 0.15), 0.6, "m"], ["c", Vector2(0.1, 0.1), 0.15, Color("6ab04a")], ["p", PackedVector2Array([Vector2(-0.3, -0.2), Vector2(0.2, -0.95), Vector2(0.5, -0.3)]), Color("ffcf5a")]]
		"popcorn":
			return [["p", PackedVector2Array([Vector2(-0.6, -0.2), Vector2(0.6, -0.2), Vector2(0.45, 0.9), Vector2(-0.45, 0.9)]), Color("ff3b5c")],
				["r", Rect2(-0.1, -0.2, 0.2, 1.1), Color("ffffff")], ["c", Vector2(-0.4, -0.35), 0.3, "m"], ["c", Vector2(0.0, -0.55), 0.32, "m"], ["c", Vector2(0.4, -0.35), 0.3, "m"], ["c", Vector2(-0.15, -0.25), 0.25, "l"]]
		"bagel", "donut":
			return [["c", Vector2.ZERO, 0.85, "m"], ["c", Vector2.ZERO, 0.62, "l" if food == "donut" else "m"], ["c", Vector2(-0.3, -0.35), 0.08, Color("5ed46a")], ["c", Vector2(0.35, -0.25), 0.08, Color("4fa3ff")], ["c", Vector2(0.2, 0.4), 0.08, Color("ffd23f")], ["c", Vector2.ZERO, 0.28, Color("2a2440")]]
		"meatball", "olive", "gumball", "gobstopper":
			return [["c", Vector2.ZERO, 0.8, "m"], ["c", Vector2(-0.3, -0.3), 0.22, "l"], ["c", Vector2(0.25, 0.3), 0.1, "d"]]
		"pepper":
			return [["l", Vector2(0.3, -0.6), Vector2(0.5, -0.95), 0.12, Color("5ed46a")],
				["p", PackedVector2Array([Vector2(-0.1, -0.7), Vector2(0.6, -0.55), Vector2(0.4, 0.2), Vector2(-0.4, 0.85), Vector2(-0.3, 0.1)]), "m"], ["c", Vector2(0.15, -0.35), 0.12, "l"]]
		"cracker", "toffee", "lasagna", "bread", "brioche", "nacho":
			if food == "nacho":
				return [["p", PackedVector2Array([Vector2(-0.85, 0.7), Vector2(0.85, 0.7), Vector2(0.0, -0.85)]), "m"], ["c", Vector2(0.0, 0.05), 0.25, Color("ffe040")], ["c", Vector2(-0.3, 0.45), 0.12, Color("ff5a5a")], ["c", Vector2(0.3, 0.4), 0.12, Color("5ed46a")]]
			if food == "lasagna":
				return [["r", Rect2(-0.85, -0.6, 1.7, 1.3), "m"], ["r", Rect2(-0.85, -0.25, 1.7, 0.18), Color("ffe08a")], ["r", Rect2(-0.85, 0.15, 1.7, 0.18), Color("ffe08a")], ["r", Rect2(-0.85, -0.7, 1.7, 0.18), Color("ffd040")]]
			if food == "brioche" or food == "bread":
				return [["c", Vector2(0, -0.1), 0.75, "m"], ["r", Rect2(-0.75, -0.1, 1.5, 0.8), "m"], ["c", Vector2(-0.25, -0.35), 0.2, "l"], ["l", Vector2(-0.4, 0.2), Vector2(0.4, 0.2), 0.08, "d"]]
			return [["r", Rect2(-0.75, -0.75, 1.5, 1.5), "m"], ["c", Vector2(-0.35, -0.35), 0.09, "d"], ["c", Vector2(0.35, -0.35), 0.09, "d"], ["c", Vector2(-0.35, 0.35), 0.09, "d"], ["c", Vector2(0.35, 0.35), 0.09, "d"], ["c", Vector2.ZERO, 0.09, "d"]]
		"fortune":
			return [["p", PackedVector2Array([Vector2(-0.9, 0.3), Vector2(-0.3, -0.6), Vector2(0, 0.1), Vector2(0.3, -0.6), Vector2(0.9, 0.3), Vector2(0, 0.6)]), "m"], ["r", Rect2(-0.1, 0.0, 0.9, 0.2), Color("ffffff")]]
		"tapas":
			return [["p", _half(Vector2(0, 0.35), 0.9), Color("f4efe2")], ["c", Vector2(-0.45, 0.05), 0.25, "m"], ["c", Vector2(0.1, -0.05), 0.25, Color("5ed46a")], ["c", Vector2(0.55, 0.1), 0.22, "m"]]
		"artichoke", "sprout", "broccoli":
			return [["r", Rect2(-0.12, 0.1, 0.24, 0.8), Color("4a8a2a")], ["c", Vector2(0, -0.2), 0.6, "m"], ["c", Vector2(-0.4, 0.05), 0.35, "m"], ["c", Vector2(0.4, 0.05), 0.35, "m"], ["c", Vector2(-0.15, -0.4), 0.2, "l"]]
		"corn":
			return [["p", PackedVector2Array([Vector2(-0.45, 0.85), Vector2(-0.8, -0.1), Vector2(-0.2, 0.3)]), Color("5ed46a")], ["p", PackedVector2Array([Vector2(0.45, 0.85), Vector2(0.8, -0.1), Vector2(0.2, 0.3)]), Color("5ed46a")],
				["c", Vector2(0, -0.35), 0.35, "m"], ["r", Rect2(-0.35, -0.35, 0.7, 0.95), "m"], ["c", Vector2(-0.12, -0.2), 0.08, "l"], ["c", Vector2(0.12, 0.05), 0.08, "l"], ["c", Vector2(-0.12, 0.3), 0.08, "l"]]
		"pie", "pizza", "cake", "moonpie", "pancake", "souffle", "muffin":
			if food == "pizza":
				return [["p", PackedVector2Array([Vector2(-0.85, -0.6), Vector2(0.85, -0.6), Vector2(0.0, 0.95)]), "m"], ["r", Rect2(-0.9, -0.8, 1.8, 0.25), Color("d08a3a")], ["c", Vector2(-0.25, -0.25), 0.14, Color("ff3b3b")], ["c", Vector2(0.25, -0.2), 0.14, Color("ff3b3b")], ["c", Vector2(0.0, 0.25), 0.12, Color("ff3b3b")]]
			if food == "muffin" or food == "souffle":
				return [["p", PackedVector2Array([Vector2(-0.6, 0.0), Vector2(0.6, 0.0), Vector2(0.45, 0.85), Vector2(-0.45, 0.85)]), Color("c08a50")], ["c", Vector2(0, -0.2), 0.7, "m"], ["c", Vector2(-0.25, -0.4), 0.18, "l"]]
			if food == "pancake" or food == "moonpie":
				return [["r", Rect2(-0.85, 0.3, 1.7, 0.3), "m"], ["r", Rect2(-0.8, 0.0, 1.6, 0.3), "d"], ["r", Rect2(-0.75, -0.3, 1.5, 0.3), "m"], ["r", Rect2(-0.2, -0.45, 0.4, 0.2), Color("ffe040")]]
			return [["r", Rect2(-0.8, -0.3, 1.6, 1.0), "m"], ["r", Rect2(-0.8, -0.45, 1.6, 0.3), Color("ffffff")], ["c", Vector2(0, -0.6), 0.16, Color("ff3b5c")], ["l", Vector2(0.0, -0.75), Vector2(0.0, -1.0), 0.06, Color("ffd23f")]]
		"gumdrop":
			return [["c", Vector2(0, -0.1), 0.6, "m"], ["r", Rect2(-0.6, -0.1, 1.2, 0.8), "m"], ["c", Vector2(-0.2, -0.3), 0.15, "l"]]
		"potato":
			return [["c", Vector2(-0.2, 0.05), 0.6, "m"], ["c", Vector2(0.3, -0.05), 0.55, "m"], ["c", Vector2(-0.3, -0.1), 0.06, "d"], ["c", Vector2(0.3, 0.2), 0.06, "d"], ["p", PackedVector2Array([Vector2(0.4, -0.6), Vector2(0.55, -1.0), Vector2(0.7, -0.6)]), Color("ff6a2a")]]
		"trailmix":
			return [["p", PackedVector2Array([Vector2(-0.65, -0.5), Vector2(0.65, -0.5), Vector2(0.55, 0.85), Vector2(-0.55, 0.85)]), Color("9ad7f5")],
				["c", Vector2(-0.25, 0.3), 0.18, "m"], ["c", Vector2(0.2, 0.45), 0.16, Color("ff5a5a")], ["c", Vector2(0.15, 0.05), 0.16, "d"], ["c", Vector2(-0.2, -0.15), 0.14, Color("ffd23f")]]
		"noodles":
			return [["l", Vector2(-0.6, -0.8), Vector2(-0.4, 0.6), 0.12, "m"], ["l", Vector2(-0.1, -0.85), Vector2(0.0, 0.6), 0.12, "m"], ["l", Vector2(0.4, -0.8), Vector2(0.35, 0.6), 0.12, "m"],
				["p", PackedVector2Array([Vector2(-0.9, 0.2), Vector2(0.9, 0.2), Vector2(0.5, 0.85), Vector2(-0.5, 0.85)]), Color("9ad7f5")]]
		"candy":
			return [["p", PackedVector2Array([Vector2(-0.95, -0.4), Vector2(-0.4, 0), Vector2(-0.95, 0.4)]), "d"], ["p", PackedVector2Array([Vector2(0.95, -0.4), Vector2(0.4, 0), Vector2(0.95, 0.4)]), "d"],
				["c", Vector2.ZERO, 0.5, "m"], ["l", Vector2(-0.3, -0.3), Vector2(0.3, 0.3), 0.12, Color("ffffff")]]
		"mystery":
			return [["c", Vector2(0, 0.1), 0.75, "m"], ["c", Vector2(-0.25, -0.1), 0.15, "d"], ["c", Vector2(0.3, 0.25), 0.12, "d"], ["l", Vector2(-0.15, -0.95), Vector2(0.15, -0.6), 0.1, Color("5ed46a")]]
		"menu":
			return [["r", Rect2(-0.6, -0.85, 1.2, 1.7), Color("f4efe2")], ["r", Rect2(-0.6, -0.85, 1.2, 0.3), "m"], ["l", Vector2(-0.4, -0.2), Vector2(0.4, -0.2), 0.08, Color("444a5a")], ["l", Vector2(-0.4, 0.15), Vector2(0.3, 0.15), 0.08, Color("444a5a")], ["l", Vector2(-0.4, 0.5), Vector2(0.4, 0.5), 0.08, Color("444a5a")]]
		"bag":
			return [["p", PackedVector2Array([Vector2(-0.7, -0.45), Vector2(0.7, -0.45), Vector2(0.6, 0.85), Vector2(-0.6, 0.85)]), "m"], ["r", Rect2(-0.7, -0.6, 1.4, 0.2), "d"], ["c", Vector2(0, 0.2), 0.2, Color("ff5a5a")]]
		"plate":
			return [["c", Vector2(0, 0.3), 0.85, Color("f4efe2")], ["c", Vector2(0, 0.3), 0.6, Color("e0d8c8")], ["c", Vector2(-0.2, 0.05), 0.3, "m"], ["c", Vector2(0.25, 0.1), 0.25, Color("5ed46a")], ["c", Vector2(0.0, -0.2), 0.25, Color("ff6a2a")]]
		"taffy":
			return [["p", PackedVector2Array([Vector2(-0.95, -0.35), Vector2(-0.5, 0), Vector2(-0.95, 0.35)]), "m"], ["p", PackedVector2Array([Vector2(0.95, -0.35), Vector2(0.5, 0), Vector2(0.95, 0.35)]), "m"],
				["r", Rect2(-0.55, -0.32, 1.1, 0.64), "m"], ["l", Vector2(-0.4, -0.3), Vector2(-0.1, 0.3), 0.1, Color("ffffff")], ["l", Vector2(0.1, -0.3), Vector2(0.4, 0.3), 0.1, Color("ffffff")]]
		"pierogi":
			return [["p", _half(Vector2(0, 0.25), 0.8), "m"], ["l", Vector2(-0.7, 0.25), Vector2(0.7, 0.25), 0.1, "d"], ["c", Vector2(-0.2, -0.15), 0.15, "l"]]
		"hotdog":
			return [["c", Vector2(-0.6, 0.15), 0.3, Color("e8b060")], ["c", Vector2(0.6, 0.15), 0.3, Color("e8b060")], ["r", Rect2(-0.6, -0.15, 1.2, 0.6), Color("e8b060")],
				["c", Vector2(-0.75, -0.05), 0.2, "m"], ["c", Vector2(0.75, -0.05), 0.2, "m"], ["r", Rect2(-0.75, -0.25, 1.5, 0.4), "m"], ["l", Vector2(-0.5, -0.05), Vector2(0.5, -0.05), 0.06, Color("ffd23f")]]
	return [["c", Vector2.ZERO, 0.75, "m"], ["c", Vector2(-0.25, -0.25), 0.2, "l"]]


## upper half-disc (flat side down) as a polygon
static func _half(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 13:
		var a := PI + PI * float(i) / 12.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts


static func _col(c, tint: Color) -> Color:
	if c is Color:
		return c
	match String(c):
		"d":
			return tint.darkened(0.35)
		"l":
			return tint.lightened(0.4)
	return tint


## Draw a snack's icon on any CanvasItem (inside _draw). Ink outline included.
static func draw_icon(ci: CanvasItem, id: String, c: Vector2, r: float, alpha: float = 1.0) -> void:
	var s := get_s(id)
	var tint: Color = s.get("col", Color.WHITE)
	var shapes := _shapes(String(s.get("food", "")))
	var ink := Color(0.08, 0.05, 0.12, alpha)
	var ow := maxf(1.5, r * 0.09)
	for pass_i in 2:
		for sh in shapes:
			var col := _col(sh[sh.size() - 1], tint)
			if col.a <= 0.01:
				continue
			col.a *= alpha
			var cc := ink if pass_i == 0 else col
			var g := ow if pass_i == 0 else 0.0
			match String(sh[0]):
				"c":
					ci.draw_circle(c + (sh[1] as Vector2) * r, float(sh[2]) * r + g, cc)
				"r":
					var rc: Rect2 = sh[1]
					ci.draw_rect(Rect2(c + rc.position * r - Vector2(g, g), rc.size * r + Vector2(g, g) * 2.0), cc)
				"p":
					var pts := PackedVector2Array()
					for pt in (sh[1] as PackedVector2Array):
						pts.append(c + pt * r)
					if pass_i == 0:
						var cl := pts.duplicate()
						cl.append(pts[0])
						ci.draw_polyline(cl, cc, g * 2.0)
					ci.draw_colored_polygon(pts, cc)
				"l":
					ci.draw_line(c + (sh[1] as Vector2) * r, c + (sh[2] as Vector2) * r, cc, float(sh[3]) * r * 2.0 + g * 2.0)


## Rasterised 64 px icon (cached). Same shapes as draw_icon.
static func icon(id: String) -> Texture2D:
	if _icons.has(id):
		return _icons[id]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var s := get_s(id)
	var tint: Color = s.get("col", Color.WHITE)
	var shapes := _shapes(String(s.get("food", "")))
	var mask := PackedByteArray()
	mask.resize(sz * sz)
	var scale := sz * 0.42
	var ctr := Vector2(sz * 0.5, sz * 0.5)
	for y in sz:
		for x in sz:
			var q := (Vector2(x + 0.5, y + 0.5) - ctr) / scale
			var col := Color(0, 0, 0, 0)
			for sh in shapes:
				if _inside(sh, q):
					var cc := _col(sh[sh.size() - 1], tint)
					if cc.a > 0.01:
						col = cc
						mask[y * sz + x] = 1
			if col.a > 0.0:
				img.set_pixel(x, y, col)
	# ink outline: 2 px dilation of the mask
	var ink := Color(0.08, 0.05, 0.12)
	for y in sz:
		for x in sz:
			if mask[y * sz + x] == 1:
				continue
			var near := false
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var xx := x + dx
					var yy := y + dy
					if xx >= 0 and yy >= 0 and xx < sz and yy < sz and mask[yy * sz + xx] == 1 and dx * dx + dy * dy <= 5:
						near = true
						break
				if near:
					break
			if near:
				img.set_pixel(x, y, ink)
	var tex := ImageTexture.create_from_image(img)
	_icons[id] = tex
	return tex


static func _inside(sh: Array, q: Vector2) -> bool:
	match String(sh[0]):
		"c":
			return q.distance_to(sh[1]) <= float(sh[2])
		"r":
			return (sh[1] as Rect2).has_point(q)
		"p":
			return Geometry2D.is_point_in_polygon(q, sh[1])
		"l":
			var a: Vector2 = sh[1]
			var b: Vector2 = sh[2]
			var cp := Geometry2D.get_closest_point_to_segment(q, a, b)
			return q.distance_to(cp) <= float(sh[3])
	return false
