extends RefCounted
## SUPER SLOP BROS — Complete 240-Fighter Crossover Knockoff Roster, 12 Competitive Archetypes,
## & 240 100%-Unique Signature Moveset Kits + Passive Quirks!
## Every fighter is a distinct, charming parody spanning classic & modern gaming, cartoons,
## anime, sci-fi, Goober Lagoon / Bioslop / Shard of Eternity, history, food, and pure absurdity.

const KITS := preload("res://scripts/slop_kits.gd")

const CATEGORIES := [
	"ALL",
	"CLASSIC",
	"ADVENTURE",
	"ARCADE",
	"INDIE & PC",
	"ANIME & TOONS",
	"MOVIES & SCIFI",
	"GOOBER-VERSE",
	"ABSURD & MEMES",
]

## 12 Competitive Melee-style Archetypes:
## weight (70..135), run_spd, air_spd, jump_v, jumps, grav, fall_max,
## special labels [neutral, side, up, down], dmg_mul, kb_mul
const ARCHETYPES := {
	"spacie": {
		"label": "Fast-Faller Spacie",
		"weight": 82.0, "run": 470.0, "air": 330.0, "jump": 610.0, "jumps": 2, "grav": 1820.0, "fall": 690.0,
		"dmg": 1.0, "kb": 1.05,
		"moves": ["Rapid Laser", "Flash Illusion", "Fire-Fox Ignition", "Reflector Shine"],
		"final_name": "HYPER PLASMA CANNON!",
	},
	"plumber": {
		"label": "Balanced All-Rounder",
		"weight": 98.0, "run": 395.0, "air": 310.0, "jump": 585.0, "jumps": 2, "grav": 1460.0, "fall": 560.0,
		"dmg": 1.0, "kb": 1.0,
		"moves": ["Bouncy Fireball", "Super Cape Flip", "Coin-Punch Rise", "Slam Drop"],
		"final_name": "TWIN-HELIX INFERNO!",
	},
	"swordie": {
		"label": "Tipper Sword Spacer",
		"weight": 92.0, "run": 430.0, "air": 325.0, "jump": 595.0, "jumps": 2, "grav": 1520.0, "fall": 590.0,
		"dmg": 1.06, "kb": 1.08,
		"moves": ["Blade Wave", "3-Hit Dancing Blade", "Dolphin Uppercut", "Parry Counter"],
		"final_name": "CRITICAL OMNISLASH!",
	},
	"heavy": {
		"label": "Armored Super-Heavy",
		"weight": 132.0, "run": 330.0, "air": 255.0, "jump": 545.0, "jumps": 2, "grav": 1560.0, "fall": 630.0,
		"dmg": 1.24, "kb": 1.22,
		"moves": ["Magma Cannon", "Flying Suplex", "Whirling Fortress", "Quake Bomb"],
		"final_name": "GIGA-SLOP RAMPAGE!",
	},
	"puff": {
		"label": "5-Jump Air Floaty",
		"weight": 72.0, "run": 360.0, "air": 365.0, "jump": 500.0, "jumps": 5, "grav": 1060.0, "fall": 420.0,
		"dmg": 0.96, "kb": 1.12,
		"moves": ["Star Vacuum Spit", "Shield-Break Pound", "Rising Star-Cutter", "Rest Super-Slam"],
		"final_name": "CHAOS METEOR STORM!",
	},
	"speedster": {
		"label": "Hyper Rushdown",
		"weight": 88.0, "run": 530.0, "air": 355.0, "jump": 615.0, "jumps": 2, "grav": 1680.0, "fall": 640.0,
		"dmg": 0.98, "kb": 1.06,
		"moves": ["Falcon-Slop Punch", "Raptor Boost", "Sky-Dive Grab", "Meteor Kick"],
		"final_name": "TWIN-HELIX INFERNO!",
	},
	"zoner": {
		"label": "Projectile Zoner",
		"weight": 104.0, "run": 365.0, "air": 285.0, "jump": 565.0, "jumps": 2, "grav": 1320.0, "fall": 510.0,
		"dmg": 1.04, "kb": 1.02,
		"moves": ["Charge Plasma", "Homing Missile", "Screw-Attack Spiral", "Power Bomb"],
		"final_name": "HYPER PLASMA CANNON!",
	},
	"brawler": {
		"label": "Combo Martial Artist",
		"weight": 102.0, "run": 415.0, "air": 300.0, "jump": 575.0, "jumps": 2, "grav": 1580.0, "fall": 600.0,
		"dmg": 1.12, "kb": 1.10,
		"moves": ["Energy Hadouken", "Tornado Kick", "Dragon Shoryuken", "Focus Counter"],
		"final_name": "CRITICAL OMNISLASH!",
	},
	"trickster": {
		"label": "Agile Electric Chaos",
		"weight": 80.0, "run": 460.0, "air": 345.0, "jump": 600.0, "jumps": 2, "grav": 1500.0, "fall": 580.0,
		"dmg": 0.95, "kb": 1.04,
		"moves": ["Ground Thunder Jolt", "Volt-Zip Lunge", "Quick-Zip Teleport", "Sky Thunder"],
		"final_name": "ASTRAL SINGULARITY!",
	},
	"mage": {
		"label": "Mystic Glass Cannon",
		"weight": 84.0, "run": 380.0, "air": 320.0, "jump": 570.0, "jumps": 2, "grav": 1280.0, "fall": 490.0,
		"dmg": 1.10, "kb": 1.14,
		"moves": ["Homing Arcane Nova", "Arc Flame Pillar", "Farore's Blink", "Magic Reflect"],
		"final_name": "ASTRAL SINGULARITY!",
	},
	"creature": {
		"label": "Quirky Critter Scrapper",
		"weight": 94.0, "run": 420.0, "air": 335.0, "jump": 605.0, "jumps": 3, "grav": 1400.0, "fall": 540.0,
		"dmg": 1.02, "kb": 1.04,
		"moves": ["Lobbed Snack", "Tongue Grapple", "Flutter Egg-Boost", "Belly Flop"],
		"final_name": "GIGA-SLOP RAMPAGE!",
	},
	"wildcard": {
		"label": "Chaotic Wildcard",
		"weight": 96.0, "run": 405.0, "air": 315.0, "jump": 580.0, "jumps": 2, "grav": 1440.0, "fall": 555.0,
		"dmg": 1.08, "kb": 1.12,
		"moves": ["Mystery Toss", "Judge Hammer 1-9", "Spring Trampoline", "Anvil Slam"],
		"final_name": "CHAOS METEOR STORM!",
	},
}

## Compact Fighter Entries:
## [name, cat_idx (1..8), archetype, body_shape, col_primary_hex, col_accent_hex, headgear, weapon, tagline]
## body_shape: "std" | "round" | "tall" | "blocky" | "wide" | "quad" | "float" | "box"
## headgear: "cap" | "crown" | "spiky" | "visor" | "ears_fox" | "ears_cat" | "ears_dog" | "ears_long" |
##           "hood" | "bandana" | "horns" | "wizard" | "beak" | "tophat" | "halo" | "antenna" | "leaf" | "vader" | "helmet" | "afro" | "none"
## weapon:   "none" | "sword" | "saber" | "hammer" | "wand" | "blaster" | "wrench" | "shield" | "pan" | "guitar" | "club"
const RAW_FIGHTERS := [
	# ======================== 1. CLASSIC (27) ========================
	["Plumbero", 1, "plumber", "std", "e03530", "2e64d8", "cap", "none", "It's-a me, legally distinct!"],
	["Greenigio", 1, "plumber", "tall", "35b048", "284cb8", "cap", "none", "Slippery jump master"],
	["Princess Apricot", 1, "puff", "tall", "ff7eb8", "ffd23f", "crown", "pan", "Turnips & royal parasols"],
	["Bowsy King", 1, "heavy", "wide", "46a844", "ff8c24", "horns", "none", "Spiky fire-breathing dad"],
	["Donkey Bongos", 1, "heavy", "wide", "7d4422", "e03630", "none", "club", "Expand-o-slap champion"],
	["Diddy Bananas", 1, "trickster", "std", "9e5a30", "e03630", "cap", "blaster", "Peanut pop-gun menace"],
	["Yosho", 1, "creature", "round", "52c842", "ff5a36", "none", "none", "Tax-evading dino pal"],
	["Wario-Warez", 1, "heavy", "wide", "ffd426", "7c3ec8", "cap", "none", "Garlic-fueled shoulder bash"],
	["Waluigoid", 1, "speedster", "tall", "6b32b8", "1e202c", "cap", "club", "WAH! Finally invited!"],
	["Toadstool Tim", 1, "plumber", "round", "faf2df", "e03630", "afro", "none", "Your princess is elsewhere"],
	["Kirbo", 1, "puff", "round", "ff99cc", "e83858", "none", "hammer", "Poyo! Eats literally anything"],
	["Meta Knightmare", 1, "swordie", "round", "2b388c", "ffd23f", "visor", "sword", "Banned in 2008 tournaments"],
	["King Deedeedoo", 1, "heavy", "wide", "3476d8", "e03630", "beak", "hammer", "Clobberin' penguin royalty"],
	["Sonk the Hedge", 1, "speedster", "std", "2970e8", "e03630", "spiky", "none", "Gotta go moderately quick"],
	["Tailsy Fox", 1, "puff", "std", "f59e24", "faf2df", "ears_fox", "wrench", "Twin-tail helicopter buddy"],
	["Knuckz", 1, "brawler", "std", "df2e2e", "ffd23f", "spiky", "none", "Unlike Sonk he don't chuckle"],
	["Dr. Omelette", 1, "zoner", "wide", "e03630", "1e222e", "visor", "blaster", "300 IQ mustache genius"],
	["Puck-Man", 1, "trickster", "round", "ffe126", "e03630", "none", "none", "Waka-waka-waka forever"],
	["Mega Dude", 1, "zoner", "std", "2d8cf0", "5ce8ff", "helmet", "blaster", "Blue lemon-shooter robot"],
	["Bomber Buddy", 1, "zoner", "round", "faf2df", "2d68d8", "antenna", "none", "Oops, trapped myself"],
	["Crashy Bandicute", 1, "speedster", "std", "f07a24", "2f66c8", "ears_fox", "none", "WOAH! Spinning marsupial"],
	["Spyro the Drake", 1, "creature", "quad", "8a44d8", "ffd23f", "horns", "none", "Lil purple flame-charge"],
	["Banjo Bear", 1, "creature", "wide", "9c5c2e", "ffd23f", "beak", "none", "Guh-huh! Backpack bird"],
	["Ray-Limbless", 1, "brawler", "std", "7e42c4", "ffd23f", "spiky", "none", "Floating fists of fury"],
	["Froggerton", 1, "creature", "round", "48b848", "ffe048", "none", "none", "Dodges 8 lanes of traffic"],
	["Q-Bort", 1, "trickster", "round", "f58220", "3ce8ff", "none", "none", "@!#?@! Pyramid hopper"],
	["Tetris L-Block", 1, "wildcard", "blocky", "f07a24", "ffd23f", "none", "none", "Rotates with extreme prejudice"],

	# ======================== 2. ADVENTURE (27) ========================
	["Lonk", 2, "swordie", "std", "42ad48", "ffd23f", "hood", "sword", "HYAAAH! Destroyer of pots"],
	["Princess Zolda", 2, "mage", "tall", "b85ce8", "ffd23f", "crown", "wand", "Triforce wisdom blaster"],
	["Ganon-Dork", 2, "heavy", "tall", "2d2c3a", "df3630", "horns", "sword", "DORIIYAH! Slow & lethal"],
	["Tingle-Bell", 2, "wildcard", "round", "48c254", "e03630", "hood", "none", "Kooloo-Limpah balloon guy"],
	["Sammy Aran", 2, "zoner", "tall", "f07a24", "df3230", "visor", "blaster", "Bounty hunter in a ball"],
	["Ridley-Saurus", 2, "heavy", "tall", "68329e", "e84a68", "horns", "none", "Definitely not too big"],
	["Faux McCloud", 2, "spacie", "std", "d68438", "faf2df", "ears_fox", "blaster", "HIYAAH! 20XX Shine god"],
	["Falco Lombardy", 2, "spacie", "std", "2e64d8", "df3630", "beak", "blaster", "Hands off my bread!"],
	["Wolf O'Howl", 2, "spacie", "tall", "7a8496", "9a38c8", "ears_fox", "blaster", "Can't let you brew that"],
	["Slippy Toads", 2, "trickster", "round", "4ec84a", "ffd23f", "cap", "wrench", "WHOA! Help me Faux!"],
	["Cap'n Falafel", 2, "speedster", "tall", "2e52b8", "ffd23f", "helmet", "none", "SHOW ME YA MOVES!!"],
	["Peekachu", 2, "trickster", "round", "ffe026", "e03630", "ears_long", "none", "Pika-pika voltage mouse"],
	["Jiggly-Poof", 2, "puff", "round", "ffb3d9", "4cd4c8", "ears_cat", "none", "Back-air wall of pain"],
	["Charizardo", 2, "heavy", "wide", "f06824", "2ea89c", "horns", "none", "Flaming winged lizard"],
	["Mew-Three", 2, "mage", "tall", "d8c2f0", "924cd8", "ears_cat", "none", "Psychic lab-coat prodigy"],
	["Lucari-Bro", 2, "brawler", "std", "2c68c8", "1e222e", "ears_fox", "none", "Stronger when losing"],
	["Cloudy Strife", 2, "swordie", "tall", "2d3548", "ffd23f", "spiky", "sword", "Impossibly huge butter knife"],
	["Sephi-Wrath", 2, "swordie", "tall", "1c1e28", "cfd8e8", "spiky", "sword", "One-winged range menace"],
	["Tifa Punch", 2, "brawler", "std", "faf2df", "df3630", "none", "none", "Dolphin-blow combo queen"],
	["Marf the Prince", 2, "swordie", "tall", "2d56b8", "ffd23f", "crown", "sword", "Melee grab range = 4 miles"],
	["Roy Boy", 2, "swordie", "std", "df3630", "2d56b8", "bandana", "sword", "Our boy! Hilarious sweetspot"],
	["Ike-a Furniture", 2, "heavy", "tall", "2d56b8", "df3630", "bandana", "sword", "Fights for his Allen wrench"],
	["Ness-quick", 2, "mage", "std", "e03630", "ffd23f", "cap", "club", "PK-FIRE! PK-FIRE! PK-FIRE!"],
	["Master Chef", 2, "zoner", "tall", "46783c", "ffd23f", "visor", "blaster", "Needs a spatula & shield"],
	["Kratos-Toast", 2, "heavy", "tall", "f2ece4", "df3030", "none", "sword", "BOY!! Throws frosty axe"],
	["Sora-Keys", 2, "swordie", "std", "df3630", "ffd23f", "spiky", "sword", "Giant magical house key"],
	["Pit-Stop", 2, "puff", "std", "faf2df", "ffd23f", "halo", "sword", "Never learned how to read"],

	# ======================== 3. ARCADE (27) ========================
	["Ryuu-ken", 3, "brawler", "std", "faf2df", "e03630", "bandana", "none", "Shoryuken from downtown"],
	["Ken-do", 3, "brawler", "std", "e03630", "ffd23f", "spiky", "none", "Flaming uppercut bro"],
	["Chun-Lightning", 3, "speedster", "std", "2c74dc", "ffd23f", "crown", "none", "100 kicks per second"],
	["Guile-Hair", 3, "zoner", "tall", "46783c", "ffd23f", "spiky", "none", "Theme goes with everything"],
	["Scorpion-Bro", 3, "brawler", "tall", "ffd23f", "1e202c", "hood", "sword", "GET OVER HERE!!"],
	["Sub-Chilly", 3, "mage", "tall", "2c88e8", "1e202c", "hood", "none", "Freezes you mid-combo"],
	["Terry Bogus", 3, "brawler", "tall", "e03630", "2d64c8", "cap", "none", "Are you okay? BUSTER WOLF!"],
	["Kazuya-Boi", 3, "heavy", "tall", "faf2df", "7c32b8", "spiky", "none", "Electric wind god slap"],
	["Little Mac-n-Cheese", 3, "speedster", "std", "34a848", "1e222e", "none", "none", "God onstage, rock offstage"],
	["Sol Bad-Dude", 3, "brawler", "tall", "df3630", "faf2df", "bandana", "sword", "VOLCANIC VIPER!!"],
	["Dante-Inferno", 3, "swordie", "tall", "c82828", "e8ecf5", "spiky", "sword", "Stylish pizza demon hunter"],
	["Bayo-Net", 3, "trickster", "tall", "1e1c28", "df3630", "crown", "blaster", "Witch-time heel-blaster"],
	["Snake-in-a-Box", 3, "zoner", "tall", "4e5a68", "3a4654", "bandana", "blaster", "Kept you waiting, huh?"],
	["Doom-Guyver", 3, "heavy", "tall", "3d7a3c", "c87a2c", "visor", "blaster", "Rip & tear until bedtime"],
	["Gordon Crowbar", 3, "brawler", "tall", "f07a24", "2b2e3a", "visor", "wrench", "... (Says nothing, swings)"],
	["Duke Nuke-Ham", 3, "heavy", "tall", "df3630", "ffd23f", "spiky", "blaster", "All out of bubblegum"],
	["Simon Whip-it", 3, "zoner", "tall", "a86832", "ffd23f", "bandana", "club", "Throws axes & holy water"],
	["Arthur Boxers", 3, "zoner", "std", "cfd8e6", "df3630", "helmet", "sword", "Armor pops off in 1 hit"],
	["Ryu Hayabusa-ish", 3, "speedster", "std", "242c44", "df3630", "hood", "sword", "Izuna drop ninja master"],
	["Strider Hiryu-oo", 3, "speedster", "std", "2c56b8", "df3630", "bandana", "sword", "Plasma cypher acrobat"],
	["Viewtiful Joe-sh", 3, "brawler", "std", "e03630", "ffd23f", "helmet", "none", "Henshin-a-go-go baby!"],
	["Ammy Wolf", 3, "creature", "quad", "faf2df", "e03630", "ears_fox", "shield", "Celestial paintbrush pup"],
	["Phoenix Wright-ish", 3, "wildcard", "tall", "2446a8", "e03630", "spiky", "none", "OBJECTION!! Finger poke"],
	["Pepsi-Guy", 3, "speedster", "tall", "2668d8", "d8e2f0", "none", "none", "Refreshes at Mach 4"],
	["Crazy Taxi Cab", 3, "wildcard", "box", "ffe026", "1e202c", "none", "none", "YA YA YA YA YA!!"],
	["Metal Slugger", 3, "zoner", "std", "e8d4a2", "4a7838", "bandana", "blaster", "HEAVY MACHINE GUN!!"],
	["Dig-Dugger", 3, "trickster", "round", "faf2df", "2d68d8", "helmet", "wrench", "Pumps foes like balloons"],

	# ======================== 4. INDIE & PC (27) ========================
	["Steve-o Blox", 4, "wildcard", "blocky", "3aa6c8", "463c8c", "none", "sword", "Builds dirt wall offstage"],
	["Creeper-Aw-Man", 4, "heavy", "blocky", "48b848", "1c221c", "none", "none", "Sssssss... KABOOM!!"],
	["Sanz the Skelly", 4, "zoner", "round", "3c8ae8", "faf2df", "hood", "none", "Gonna have a goofy time"],
	["Papy-Pasta", 4, "speedster", "tall", "faf2df", "e03630", "none", "club", "NYEH HEH HEH! Spaghetti!"],
	["Hollow Bug", 4, "swordie", "round", "faf2df", "2b3248", "horns", "sword", "Silent nail-pogo legend"],
	["Hornet-Shaw", 4, "speedster", "tall", "df3236", "faf2df", "horns", "sword", "SHAW!! Silksong is real"],
	["Shovel Buddy", 4, "brawler", "std", "2c78d8", "ffd23f", "horns", "club", "Steel thy shovel!"],
	["Cup-Bro", 4, "zoner", "round", "faf2df", "e03630", "none", "blaster", "Finger-gun jazz cartoon"],
	["Madeline-Climb", 4, "speedster", "std", "e04838", "3c68c8", "none", "none", "8-way strawberry air-dash"],
	["Goose-Untitler", 4, "creature", "round", "faf2df", "ff8c24", "beak", "none", "HONK! Steals your stock"],
	["Among-Sus Red", 4, "trickster", "round", "e03030", "7ce8ff", "visor", "none", "Definitely saw him vent"],
	["Freddy Faz-Slop", 4, "heavy", "wide", "8a542c", "1c1c24", "tophat", "none", "Har har har-har har"],
	["Balatro Joker", 4, "wildcard", "tall", "df3630", "2d68d8", "crown", "wand", "+4 Mult on every jab!"],
	["Vampire Garlic", 4, "mage", "tall", "2a2238", "df3630", "crown", "wand", "Auto-fires 99 orbiting bats"],
	["Zagreus-Hades", 4, "swordie", "tall", "df3630", "24222c", "spiky", "sword", "Dashes out of the underworld"],
	["Peppino Pizza", 4, "speedster", "std", "faf2df", "1e202c", "cap", "pan", "MACH 4 ANXIETY RUN!!"],
	["Isaac-Cries", 4, "zoner", "round", "f5c8b4", "66d4ff", "none", "none", "Fires tactical teardrops"],
	["Super Meat-Cube", 4, "speedster", "blocky", "e03636", "ff9999", "none", "none", "Wall-jumps at light speed"],
	["Spelunky Guy", 4, "plumber", "std", "c88a42", "df3630", "cap", "club", "Whip, rope, and instant traps"],
	["Heavy Weapons Guy", 4, "heavy", "wide", "c83830", "3c4252", "none", "blaster", "Sandvich makes him strong!"],
	["Scout-Bonk", 4, "speedster", "std", "c83830", "2d3548", "cap", "club", "BONK! Grass grows, birds fly"],
	["Chell-Portal", 4, "trickster", "tall", "f07a24", "38c8ff", "none", "blaster", "Thinking with blast zones"],
	["Fall-Bean", 4, "puff", "round", "ff66aa", "ffd23f", "crown", "none", "WOO-WOO! Stumbling bean"],
	["Octo-Dad", 4, "wildcard", "tall", "2d56a8", "f07a24", "none", "none", "Totally normal human dad"],
	["Goat-Sim", 4, "creature", "quad", "e6e2d8", "8a7a68", "horns", "none", "Ragdoll tongue physics"],
	["V1-Ultrabots", 4, "spacie", "tall", "2c64d8", "ffd23f", "visor", "blaster", "Punches his own coins"],
	["Terraria Guide", 4, "swordie", "std", "8c643c", "42a848", "none", "sword", "Opens doors at night"],

	# ======================== 5. ANIME & TOONS (27) ========================
	["Broku", 5, "brawler", "tall", "f07a24", "2656c8", "spiky", "none", "KAME-HAME-SLOP!!"],
	["Veggie-ta", 5, "spacie", "std", "2656c8", "ffd23f", "spiky", "none", "Over 9000% damage!!"],
	["Luffy-Stretch", 5, "brawler", "std", "e03630", "ffd23f", "cap", "none", "Rubber gum-gum rocket"],
	["Naru-Toe", 5, "speedster", "std", "f07a24", "1e202c", "bandana", "none", "Believe it! Shadow clones"],
	["Saitama-Bald", 5, "heavy", "tall", "ffd23f", "e03630", "none", "none", "100 pushups, 1 serious punch"],
	["Ashy-Ketch", 5, "plumber", "std", "2c64d8", "e03630", "cap", "none", "Turns cap backwards for +10%"],
	["Sailor Moon-Pie", 5, "mage", "tall", "2c64d8", "ffd23f", "crown", "wand", "Tiara boomerang justice!"],
	["Spike Cowboy", 5, "spacie", "tall", "2d468c", "ffd23f", "afro", "blaster", "See you, Space Slopper"],
	["Eva Unit-Slop", 5, "heavy", "tall", "7c3ec8", "66f048", "horns", "sword", "Get in the arena, Shinji"],
	["Sponge-Bobble", 5, "wildcard", "blocky", "ffe026", "8c5428", "none", "pan", "I'm ready!! Krabby flip"],
	["Pat-Starfish", 5, "heavy", "wide", "ff88aa", "56c848", "none", "none", "No, this is Pat-Starfish"],
	["Squid-Clarinet", 5, "zoner", "tall", "76b8a8", "9e6b3b", "none", "guitar", "Weaponized bad clarinet"],
	["Shrek-o", 5, "heavy", "wide", "68a83c", "d8c49a", "ears_long", "none", "GET OUT OF MY STAGE!!"],
	["Donkay", 5, "creature", "quad", "8a8896", "3a3640", "ears_long", "none", "Making waffles at 3 AM"],
	["Scooby-Snax", 5, "creature", "quad", "9c622e", "3ce8ff", "ears_dog", "none", "Ruh-roh! Zoinks dash!"],
	["Ultra-Shaggy", 5, "spacie", "tall", "54b842", "8a482c", "none", "none", "Using 0.01% of his power"],
	["Bugs-Boi", 5, "trickster", "tall", "b8beca", "faf2df", "ears_long", "hammer", "Eh, what's up, stock?"],
	["Daffy-Quack", 5, "trickster", "std", "1e202c", "ff8c24", "beak", "none", "You're despicable!"],
	["Garf the Cat", 5, "heavy", "wide", "f07a24", "1e202c", "ears_cat", "pan", "Hates Mondays & edgeguards"],
	["Snoopy-Ace", 5, "puff", "std", "faf2df", "1e202c", "ears_dog", "none", "Red Baron doghouse pilot"],
	["Homer-Doh", 5, "heavy", "wide", "ffe026", "faf2df", "none", "none", "D'OH!! Donut-powered slam"],
	["Bender-Bot", 5, "brawler", "tall", "9aa6b8", "ffd23f", "antenna", "wrench", "Bite my shiny metal hitbox"],
	["Finn the Kid", 5, "swordie", "std", "38a4e8", "faf2df", "ears_cat", "sword", "Mathematical sword time!"],
	["Jake the Stretchy", 5, "creature", "wide", "f5a824", "1e202c", "ears_dog", "none", "Bacon pancakes shapeshifter"],
	["Perry the Platy", 5, "spacie", "std", "26b8a8", "ff8c24", "tophat", "none", "*Chatter!* Secret agent!"],
	["Kermit-Tea", 5, "trickster", "std", "58b842", "a8e858", "none", "guitar", "Sips tea, flails arms"],
	["Bluey-Pup", 5, "creature", "std", "4ca8e8", "f0a858", "ears_dog", "none", "Keepy-Uppy combo pro!"],

	# ======================== 6. MOVIES & SCIFI (27) ========================
	["Daft Vader", 6, "heavy", "tall", "1a1c24", "e03030", "vader", "saber", "Heavy breathing & Force toss"],
	["Luke Sky-Slopper", 6, "swordie", "std", "faf2df", "46e85c", "none", "saber", "Uses the Goober Force"],
	["Ham Solo", 6, "spacie", "tall", "faf2df", "1e222e", "none", "blaster", "Definitely jabbed first"],
	["Chew-Barker", 6, "heavy", "tall", "7a4822", "4a2a14", "none", "blaster", "RAAWRGH! Bowcaster hug"],
	["Master Yogurts", 6, "trickster", "round", "58c44e", "c8b288", "ears_long", "saber", "Flip 14 times, I will!"],
	["R2-Goober", 6, "zoner", "round", "faf2df", "2c64d8", "antenna", "blaster", "Beep-boop jet-thruster"],
	["Capt. Pik-Card", 6, "mage", "tall", "d83434", "1e202c", "none", "blaster", "Make it Slop! Engage!"],
	["Cmdr. Spork", 6, "brawler", "tall", "2b7cd8", "1e202c", "ears_long", "none", "Vulcan shoulder-pinch KO"],
	["Gandalf-Grey", 6, "mage", "tall", "98a0b0", "faf2df", "wizard", "wand", "YOU SHALL NOT RECOVER!"],
	["Frodo-Ring", 6, "trickster", "round", "5a783c", "ffd23f", "none", "sword", "Turns invisible to dodge"],
	["Bat-Dude", 6, "brawler", "tall", "242838", "ffd23f", "ears_cat", "none", "Prep-time batarang master"],
	["Super-Buddy", 6, "heavy", "tall", "2c64d8", "e03630", "none", "none", "Laser eyes & frost breath"],
	["Spidey-Web", 6, "speedster", "std", "e03232", "2c60d8", "visor", "none", "Thwip! Web-swing tether"],
	["Iron-Tin-Man", 6, "zoner", "tall", "d83030", "ffd23f", "visor", "blaster", "Repulsor beam billionaire"],
	["Hulk-Smashy", 6, "heavy", "wide", "44b844", "7c3ec8", "none", "none", "SLOPPY SMASH!!"],
	["Thor-Hammer", 6, "heavy", "tall", "3a465c", "e03630", "helmet", "hammer", "Throws Mjolnir across stage"],
	["Indy-Whip", 6, "plumber", "tall", "9c693a", "d8c092", "tophat", "club", "Belongs in a museum!"],
	["Marty-Hover", 6, "speedster", "std", "e03630", "2c64d8", "none", "guitar", "88 MPH hoverboard dash"],
	["Robo-Blop", 6, "zoner", "tall", "9aa8bc", "1e222e", "visor", "blaster", "Dead or alive, get spiked"],
	["Terminator-800", 6, "heavy", "tall", "20242c", "e03030", "visor", "blaster", "I'll be back (from ledge)"],
	["Neo-Dodge", 6, "speedster", "tall", "181a24", "48e868", "visor", "none", "Leans back under every laser"],
	["Jack Sparrows", 6, "swordie", "tall", "faf2df", "8a482c", "bandana", "sword", "Got a jar of dirt!"],
	["Godzilla-Lil", 6, "heavy", "wide", "384852", "4ce8ff", "horns", "none", "Atomic blue-breath kaiju"],
	["King Konger", 6, "heavy", "wide", "3e342e", "7a685c", "none", "none", "Climbs Battlefield platforms"],
	["E.T. Phone-Zone", 6, "mage", "round", "a87c54", "ff6e48", "none", "wand", "Glowing finger meteor"],
	["Wall-Beep", 6, "wildcard", "box", "e6a228", "7a8496", "antenna", "none", "Cubes up your garbage"],
	["The Little Prince", 6, "puff", "std", "3ca660", "ffd23f", "crown", "sword", "Guards his Rose from orbit"],

	# ======================== 7. GOOBER-VERSE (27) ========================
	["Wren (Goober)", 7, "plumber", "std", "2eb5b0", "e8942c", "none", "sword", "Hero of Goober Lagoon!"],
	["Captain Barnaby", 7, "spacie", "quad", "c97b38", "df342c", "ears_dog", "blaster", "WW1 Beagle Copilot! ARF!"],
	["Old Rudder", 7, "heavy", "box", "b84032", "faf2df", "none", "none", "Grumpy talking sailboat!"],
	["Squall the Gull", 7, "puff", "round", "faf2df", "ffd23f", "beak", "none", "Sarcastic seagull sidekick"],
	["The Giant Duck", 7, "heavy", "wide", "ffe126", "ff7a1c", "beak", "none", "QUACK!! Bathtub deity"],
	["Admiral Squeaks", 7, "creature", "round", "ffe126", "2e62c8", "cap", "none", "Sailor rubber ducky"],
	["Baron von Honk", 7, "spacie", "std", "faf2df", "df2f2b", "helmet", "blaster", "Crimson triplane goose ace"],
	["Commander Kazoo", 7, "brawler", "std", "df3630", "ffd23f", "beak", "none", "SQUAWK-HA! Cloudperch brass"],
	["Admiral Duckworth", 7, "plumber", "std", "faf2df", "2c64d8", "cap", "none", "Air Taxi dispatch boss"],
	["Sir Falco McCloud", 7, "spacie", "std", "3468d8", "ffd23f", "beak", "blaster", "Do a barrel roll, Einstein!"],
	["Chocobob", 7, "speedster", "tall", "ffd23f", "ff8c24", "beak", "none", "KWEH!! Glorious golden hair"],
	["Beep-Beep Strider", 7, "speedster", "std", "2c88e8", "6ef0ff", "beak", "none", "MEEP-MEEP! Uncatchable"],
	["Moby Cloud", 7, "heavy", "wide", "3d7ec4", "6ef0ff", "none", "none", "Mini flying sky whale!"],
	["King Pinch-a-Kraken", 7, "heavy", "wide", "6b2ca8", "ff5c8a", "tophat", "none", "Cool shades octopus boss"],
	["Prof. Octavius", 7, "mage", "round", "9a58d8", "ffd23f", "visor", "wand", "Atlantis Tiki mixologist"],
	["Sir Rowan (SoE)", 7, "swordie", "tall", "4a6898", "ffd23f", "helmet", "sword", "Hero of Shard of Eternity!"],
	["Lucreto the Dark", 7, "mage", "tall", "2a1c38", "a848ff", "horns", "saber", "Villain of Shard of Eternity"],
	["Slop Trooper", 7, "zoner", "std", "9bff3a", "2d5628", "helmet", "blaster", "BIOSLOP run-and-gun hero!"],
	["Beefo the Boss", 7, "heavy", "wide", "df4a3a", "ffd23f", "horns", "hammer", "BIOSLOP beefy juggernaut"],
	["Slop Itself", 7, "wildcard", "round", "80ff2a", "2d7818", "none", "none", "Sentient wobbling ooze"],
	["Grandma Oona", 7, "brawler", "std", "9a58c8", "faf2df", "crown", "pan", "Fish-pie frying pan fury"],
	["Coach Honk", 7, "heavy", "wide", "faf2df", "e03630", "cap", "none", "Blows whistle at 140 dB"],
	["Thunderhoof", 7, "speedster", "quad", "2a2430", "3f6fd9", "none", "none", "Windmere's finest steed"],
	["Queen Cocoletta", 7, "mage", "std", "8c5428", "ffd23f", "crown", "wand", "Disco coconut royalty"],
	["The Gloamwing", 7, "puff", "wide", "34244a", "ff5898", "horns", "none", "Shadowy archipelago menace"],
	["Captain Jet-Skid", 7, "speedster", "std", "eb3832", "ffd426", "visor", "none", "Goober Grand Prix champ"],
	["Hermit Barnacle Bob", 7, "plumber", "std", "e6a235", "ffd23f", "cap", "wrench", "Lives on a whale's back"],

	# ======================== 8. ABSURD & MEMES (27) ========================
	["Sentient Toaster", 8, "wildcard", "box", "cfd8e6", "ff6c26", "none", "none", "Pops piping-hot sourdough"],
	["Abraham Lincolator", 8, "brawler", "tall", "242630", "faf2df", "tophat", "none", "Four score & seven stocks"],
	["Albert E=MC-Slop", 8, "mage", "std", "d8d4cc", "66e8ff", "afro", "wand", "Relatively huge knockback"],
	["T-Rex in a Suit", 8, "heavy", "wide", "4aa848", "242838", "tophat", "none", "Tiny arms, huge portfolio"],
	["Angry Roomba", 8, "trickster", "round", "2e3442", "df3630", "antenna", "sword", "Someone taped a sword to it"],
	["Florida Man", 8, "wildcard", "tall", "ff7c2c", "38c8ff", "cap", "pan", "Wrestles gators for stocks"],
	["Buff Doge", 8, "heavy", "wide", "e8b85c", "faf2df", "ears_dog", "club", "BONK! Very knockback, wow"],
	["Cheems-Burger", 8, "creature", "round", "e2ae52", "df3630", "ears_dog", "none", "Smol & surprisingly lethal"],
	["Nyan Pop-Cat", 8, "puff", "box", "ff7eb8", "8e96a8", "ears_cat", "none", "Leaves rainbow smash trails"],
	["Pepe the Frogge", 8, "plumber", "round", "52b846", "2e64d8", "none", "none", "Feels good to 3-stock"],
	["Gigachad", 8, "heavy", "tall", "8a909e", "faf2df", "none", "none", "Refuses to shield, wins"],
	["Skibidi Toilet-ish", 8, "wildcard", "box", "faf2df", "38b8ff", "none", "none", "Chaotic plumbing anomaly"],
	["A Whole Taco", 8, "wildcard", "wide", "f2c23c", "df3630", "leaf", "none", "Extra salsa fire-breath"],
	["Caffeinated Racoon", 8, "speedster", "quad", "6e7482", "1e202c", "ears_cat", "pan", "Drank 6 espressos at 2 AM"],
	["Capybara Zen", 8, "heavy", "quad", "9c6a3e", "ff9824", "leaf", "none", "Unbothered orange on head"],
	["Traffic Cone", 8, "wildcard", "tall", "ff6c1c", "faf2df", "none", "none", "Standing menacingly in lane"],
	["Office Chair 3000", 8, "speedster", "box", "242834", "cfd8e6", "none", "none", "Spins at 9000 RPM"],
	["Grand Piano", 8, "heavy", "box", "181a22", "faf2df", "none", "none", "Drops 800 lbs of Beethoven"],
	["Rubber Chicken", 8, "trickster", "tall", "ffe126", "e03630", "beak", "none", "AAAAAUUUUGHHH!!"],
	["Wizard Frog", 8, "mage", "round", "48b848", "7c3ec8", "wizard", "wand", "Casts Ribbit-Ball Lv 9"],
	["Shark with Legs", 8, "brawler", "tall", "4e88b8", "faf2df", "none", "none", "Land-shark dropkick pro"],
	["Spooky Skeleton", 8, "speedster", "tall", "f4efe4", "9a58d8", "none", "guitar", "Rattles your stocks away"],
	["DJ Turntable", 8, "zoner", "box", "2e3446", "66eeff", "visor", "guitar", "Drops lethal bass waves"],
	["Garden Gnome", 8, "brawler", "round", "e03630", "2e64d8", "wizard", "wrench", "Guards the lawn aggressively"],
	["Banana Peel", 8, "trickster", "round", "ffe126", "6e4818", "none", "none", "Trips every single dash"],
	["The Moon Itself", 8, "heavy", "round", "d8d8e6", "8c90a4", "none", "none", "Slowly descending menace"],
	["Guy Named Greg", 8, "plumber", "std", "5e82b8", "c8a472", "none", "none", "Just showed up for snacks"],
	# ======================== PASS 5 BONUS EXPANSION (+24 -> 240 UNIQUE!) ========================
	["Chrono-Spiky", 1, "swordie", "std", "df4a2c", "5ce8ff", "spiky", "sword", "Time-traveling Luminaire slash!"],
	["Earthworm Jimbo", 1, "zoner", "tall", "ff9ab2", "e8ecf4", "visor", "blaster", "Groovy!! Super-suit plasma!"],
	["Astro-Botto", 1, "plumber", "round", "f4f7fc", "2e94ff", "visor", "none", "Tiny blue-LED jet-boot hero!"],
	["Kefka-Clown", 2, "mage", "tall", "ffd23f", "c82858", "crown", "wand", "Unhinged laugh & light of doom!"],
	["Midna-Imp", 2, "trickster", "round", "282c3a", "4ce8d8", "helmet", "wand", "Twilight shadow-hand slap!"],
	["Ratchet-Lombax", 2, "zoner", "std", "f0a638", "3c78d8", "ears_fox", "wrench", "Giant wrench & RYNO rockets!"],
	["Akuma-Raging", 3, "brawler", "std", "2c2438", "df3630", "spiky", "none", "Die one thousand stocks!"],
	["Morrigan-Bat", 3, "mage", "tall", "46d89a", "7a38c8", "horns", "none", "Soul-fist nocturnal combos!"],
	["Zangief-Spin", 3, "heavy", "wide", "e03630", "ffd23f", "bandana", "none", "Spinning piledriver muscle!"],
	["GLaDOS-Spud", 4, "zoner", "round", "c99c58", "ffe048", "antenna", "blaster", "Sarcastic neurotoxin potato!"],
	["Flowey-Grin", 4, "trickster", "round", "ffe026", "48b848", "leaf", "none", "Friendliness pellets!!"],
	["Sack-Boyo", 4, "plumber", "round", "9c6c42", "ffd23f", "none", "hammer", "Stitched burlap imagination!"],
	["Ultra-Broku", 5, "spacie", "tall", "dce6f8", "68c4ff", "spiky", "none", "Auto-dodges in silver hair!"],
	["Totoro-Fluff", 5, "heavy", "wide", "7a828c", "e8e2d0", "ears_cat", "leaf", "Giant forest spirit belly-hop"],
	["Gumball-Bluecat", 5, "trickster", "std", "4ca8e8", "e6c498", "ears_cat", "none", "Cartoon physics meltdown!"],
	["Mando-Bucket", 6, "zoner", "tall", "98a4b8", "6e482c", "visor", "blaster", "This is the Slop Way!"],
	["Groot-Twig", 6, "heavy", "tall", "7c5432", "58c44e", "leaf", "none", "I am Groot-Twig!"],
	["Shai-Hulud Worm", 6, "heavy", "wide", "c89c60", "ff8832", "none", "none", "Bless the Maker & his stocks"],
	["Brassie Bolt", 7, "zoner", "std", "e6a235", "3888d8", "helmet", "blaster", "BIOSLOP diving-suit star!"],
	["Granny Gigawatt", 7, "mage", "std", "e8eef8", "4fa3ff", "visor", "wand", "BIOSLOP shock-cane legend!"],
	["Aurelion Stag", 7, "creature", "quad", "ffe066", "fff6cc", "horns", "none", "Radiant beast of SoE Ch. I!"],
	["Forklift Certified", 8, "heavy", "box", "ffd23f", "262a34", "helmet", "none", "OSHA-approved upward lift!"],
	["404 Not Found", 8, "trickster", "box", "1e2438", "ff4858", "visor", "none", "Hitbox failed to load!"],
	["Goose w/ Knife", 8, "speedster", "quad", "faf2df", "ff8a24", "beak", "sword", "HONK!! Peace was never option"],
]

static var _built: Array = []


static func all() -> Array:
	if not _built.is_empty():
		return _built
	KITS.reset_unique_tracker()
	for i in RAW_FIGHTERS.size():
		var r: Array = RAW_FIGHTERS[i]
		var arch_key: String = str(r[2])
		var arch: Dictionary = ARCHETYPES[arch_key]
		var kit: Dictionary = KITS.build_kit(r, arch)
		var ov: Dictionary = kit["stats"]
		# Deterministic subtle per-fighter micro-tuning + quirk physics + signature overrides!
		var h: int = hash(str(r[0]))
		var w_var: float = float((h & 15) - 7) * 0.9
		var s_var: float = float(((h >> 4) & 15) - 7) * 2.2
		var f_weight: float = float(ov.get("weight", (float(arch["weight"]) + w_var) * float(kit["w_mul"])))
		var f_run: float = float(ov.get("run", (float(arch["run"]) + s_var) * float(kit["r_mul"])))
		var f_air: float = float(ov.get("air", (float(arch["air"]) + s_var * 0.6) * float(kit["a_mul"])))
		var f_jump: float = float(ov.get("jump", float(arch["jump"]) * float(kit["j_mul"])))
		var f_jumps: int = int(ov.get("jumps", int(arch["jumps"]) + int(kit["extra_j"])))
		var f_grav: float = float(ov.get("grav", float(arch["grav"]) * float(kit["g_mul"])))
		var f_fall: float = float(ov.get("fall", float(arch["fall"]) * lerpf(1.0, float(kit["g_mul"]), 0.6)))
		var f_dmg: float = float(ov.get("dmg", float(arch["dmg"]) * float(kit["d_mul"])))
		var f_kb: float = float(ov.get("kb", float(arch["kb"]) * float(kit["k_mul"])))
		_built.append({
			"id": i,
			"name": str(r[0]),
			"cat": int(r[1]),
			"arch": arch_key,
			"arch_label": str(arch["label"]),
			"shape": str(r[3]),
			"col1": Color(str(r[4])),
			"col2": Color(str(r[5])),
			"hat": str(r[6]),
			"weapon": str(r[7]),
			"tagline": str(r[8]),
			"weight": clampf(f_weight, 58.0, 160.0),
			"run": clampf(f_run, 275.0, 610.0),
			"air": clampf(f_air, 205.0, 430.0),
			"jump": clampf(f_jump, 470.0, 690.0),
			"jumps": clampi(f_jumps, 2, 6),
			"grav": clampf(f_grav, 920.0, 1950.0),
			"fall": clampf(f_fall, 390.0, 740.0),
			"dmg": clampf(f_dmg, 0.80, 1.55),
			"kb": clampf(f_kb, 0.85, 1.50),
			"moves": kit["labels"],
			"final_name": str(kit["fname"]),
			"kit_n": str(kit["n"]),
			"kit_s": str(kit["s"]),
			"kit_u": str(kit["u"]),
			"kit_d": str(kit["d"]),
			"kit_f": str(kit["f"]),
			"quirk": str(kit["q"]),
			"quirk_label": str(kit["q_label"]),
			"quirk_desc": str(kit["q_desc"]),
			"kit_sig": str(kit["sig"]),
		})
	return _built


static func count() -> int:
	return all().size()


static func by_id(idx: int) -> Dictionary:
	var a := all()
	return a[posmod(idx, a.size())]


static func indices_for_category(cat_idx: int) -> Array:
	var out: Array = []
	var a := all()
	for i in a.size():
		if cat_idx == 0 or int(a[i]["cat"]) == cat_idx:
			out.append(i)
	return out
