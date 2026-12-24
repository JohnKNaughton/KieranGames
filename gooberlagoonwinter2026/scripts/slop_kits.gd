extends RefCounted
## SUPER SLOP BROS — Bespoke 240-Fighter Signature Moveset & Quirk Engine!
## 64 distinct special move mechanics (18 N-B, 18 S-B, 14 U-B, 14 D-B), 20 passive quirks,
## and 10 dramatic Final Smashes composed into 240 100%-unique character kits!

const QUIRKS := {
	"aura_rage": {"label": "AURA RAGE", "desc": "+45% dmg/KB at high %"},
	"one_punch": {"label": "SERIOUS POWER", "desc": "1.42x Smash & KO power"},
	"long_grab": {"label": "4-MILE GRAB", "desc": "74px Melee grab reach"},
	"glass_rocket": {"label": "GLASS CANNON", "desc": "Light, +15% spd, +24% dmg"},
	"float_queen": {"label": "ROYAL FLOAT", "desc": "Low grav + extra air jumps"},
	"wall_god": {"label": "WALL CLIMBER", "desc": "Infinite wall-jumps & air"},
	"heavy_armor": {"label": "TITAN ARMOR", "desc": "Armored smashes & shield"},
	"slippery_luigi": {"label": "WAXED BOOTS", "desc": "Low traction wavedashes"},
	"multi_jump": {"label": "MULTI-HOPPER", "desc": "+2 extra midair jumps"},
	"vampire_drain": {"label": "LIFE-STEAL", "desc": "KOs heal -22%, hits drain"},
	"crit_gambler": {"label": "+4 MULT CRITS", "desc": "18% chance 1.55x CRIT!"},
	"shield_shredder": {"label": "GUARD CRUSHER", "desc": "1.75x shield-break dmg"},
	"electric_body": {"label": "HIGH VOLTAGE", "desc": "Electric shock smashes"},
	"tiny_menace": {"label": "SMOL MENACE", "desc": "0.84x size, +12% speed"},
	"giant_boss": {"label": "COLOSSAL", "desc": "1.22x reach & heavyweight"},
	"combo_cancel": {"label": "TURBO CANCEL", "desc": "Cancel hits into Special!"},
	"dodge_god": {"label": "ULTRA INSTINCT", "desc": "Longer dodge invuln"},
	"rapid_reload": {"label": "OVERCLOCKED", "desc": "40% faster special CDs"},
	"bounce_king": {"label": "RUBBER BOUNCE", "desc": "+12% jump height"},
	"zen_tank": {"label": "UNBOTHERED", "desc": "-18% KB taken on ground"},
}

const DEFAULT_N_LABELS := {
	"fireball": "Bouncy Fireball", "laser": "Rapid Pew Laser", "charge_orb": "Mega Charge Shot",
	"blade_wave": "Crescent Wave", "magma_orb": "Blazing Cannon", "hadou": "Energy Hadouken",
	"tjolt": "Thunder Jolt", "homing_nova": "Homing Spirit Orb", "star_vacuum": "Vacuum Star Spit",
	"falcon_punch": "Nuclear Slop Punch", "snack_arc": "Lobbed Toss", "mystery_toss": "Mystery Toss",
	"boomerang": "Returning Rang", "burst_shot": "Triple Gatling", "sonic_honk": "Sonic Honk Wave",
	"frost_beam": "Cryo Freeze Ray", "mega_boulder": "Rolling Mega-Rock", "snack_heal": "Snack Bite Heal",
}
const DEFAULT_S_LABELS := {
	"illusion_dash": "Flash Cross-Up", "dancing_blade": "3-Hit Blade Chain", "raptor_boost": "Turbo Pop-Dash",
	"suplex": "Armored Suplex", "shield_pound": "Shield-Break Pound", "cape_flip": "Super Flip Reflect",
	"homing_missile": "Homing Missile", "arc_flame": "Flame Pillar Bolt", "tornado_kick": "Hurricane Spin",
	"volt_zip": "Volt-Zip Lunge", "tongue_pull": "Grapple Yank", "judge_hammer": "Judge Roll 1-9",
	"spin_wheel": "Shredder Spin-Roll", "blink_slash": "Shadow Backstab", "minecart_ram": "Armored Ram Charge",
	"knife_flurry": "4-Way Volley Fan", "giant_slap": "Colossal Mega-Slap", "banana_slide": "Trap-Drop Slide",
}
const DEFAULT_U_LABELS := {
	"firefox": "8-Way Jet Rocket", "coin_rise": "Coin-Punch Rise", "dolphin_slash": "Tipper Uppercut",
	"whirl_fort": "Armored Cyclone", "star_cutter": "Rising Meteor Chop", "sky_grab": "Sky-Dive Grab",
	"screw_attack": "Electric Corkscrew", "shoryuken": "Dragon Uppercut", "volt_warp": "Lightning Warp",
	"arcane_blink": "Arcane Blink Boom", "egg_flutter": "Flutter Bomb-Drop", "spring_pad": "Stage Spring Pad",
	"rocket_jet": "Supersonic Liftoff", "web_tether": "Sky Tether Zip",
}
const DEFAULT_D_LABELS := {
	"shine": "Frame-1 Shine", "rest": "Nuclear Rest Slam", "counter": "Parry Counter",
	"sky_thunder": "Sky Lightning Bolt", "drop_bomb": "Tactical Bomb", "anvil_slam": "800-lb Meteor Slam",
	"black_hole_mini": "Mini Gravity Well", "self_nuke": "360° Self-Detonate", "turbo_aura": "Overdrive Power-Up",
	"quake_stomp": "Twin Quake Waves", "item_conjure": "Conjure Mystery Item", "turret_drone": "Orbiting Pulse Orb",
	"banana_trap": "Hazard Snare Plant", "glitch_swap": "Glitch Blink Pop",
}
const DEFAULT_FINALS := {
	"omnislash": "CRITICAL OMNISLASH!", "giga": "GIGA-SLOP RAMPAGE!", "singularity": "ASTRAL SINGULARITY!",
	"helix": "TWIN-HELIX INFERNO!", "meteor": "CHAOS METEOR STORM!", "beam": "HYPER PLASMA CANNON!",
	"one_punch_ko": "ONE-PUNCH OBLITERATION!", "bullet_hell": "BULLET-HELL BARRAGE!",
	"moon_drop": "COLOSSAL SKY DROP!", "time_freeze": "CHRONO TIME FREEZE!",
}

## Handcrafted Signature Kits for Iconic, Goober-Verse & Absurd Fan-Favorites!
## Format: name -> {n, s, u, d, f, q, labels:[n,s,u,d], fname, stats:{...optional overrides}}
const HANDCRAFTED := {
	# ---- CLASSIC ICONS ----
	"Plumbero": {"n": "fireball", "s": "cape_flip", "u": "coin_rise", "d": "anvil_slam", "f": "helix", "q": "bounce_king", "labels": ["Bouncy Fireball", "Super Cape Flip", "Coin-Punch Rise", "Ground-Pound"], "fname": "PLUMBERO FINALE INFERNO!"},
	"Greenigio": {"n": "fireball", "s": "raptor_boost", "u": "shoryuken", "d": "tornado_kick", "f": "singularity", "q": "slippery_luigi", "labels": ["Green Fireball", "Green Missile", "Super Jump Punch", "Luigi Cyclone"], "fname": "NEGATIVE ZONE VORTEX!", "stats": {"jump": 645.0, "grav": 1340.0}},
	"Princess Apricot": {"n": "snack_arc", "s": "shield_pound", "u": "egg_flutter", "d": "item_conjure", "f": "time_freeze", "q": "float_queen", "labels": ["Royal Turnip", "Apricot Bomber", "Parasol Glide", "Pluck Mystery Item"], "fname": "ROYAL PEACH BLOSSOM!"},
	"Bowsy King": {"n": "magma_orb", "s": "suplex", "u": "whirl_fort", "d": "anvil_slam", "f": "giga", "q": "heavy_armor", "labels": ["Flame Breath", "Flying Slam", "Whirling Shell", "Bowsy Bomb"], "fname": "GIGA-BOWSY RAMPAGE!"},
	"Donkey Bongos": {"n": "falcon_punch", "s": "giant_slap", "u": "whirl_fort", "d": "quake_stomp", "f": "one_punch_ko", "q": "heavy_armor", "labels": ["Giant Bongo Punch", "Expand-o-Slap", "Spinning Kong", "Hand-Slap Quake"], "fname": "BONGOS OF DOOM!"},
	"Diddy Bananas": {"n": "burst_shot", "s": "banana_slide", "u": "rocket_jet", "d": "banana_trap", "f": "helix", "q": "bounce_king", "labels": ["Peanut Pop-Gun", "Monkey Flip Slide", "Rocketbarrel Jet", "Banana Peel Trap"], "fname": "HYPER ROCKETBARREL!"},
	"Yosho": {"n": "snack_arc", "s": "tongue_pull", "u": "egg_flutter", "d": "anvil_slam", "f": "giga", "q": "multi_jump", "labels": ["Egg Toss", "Tongue Snatch", "Flutter Egg-Jump", "Yosho Bomb"], "fname": "TAX-EVADING STAMPEDE!"},
	"Wario-Warez": {"n": "star_vacuum", "s": "minecart_ram", "u": "whirl_fort", "d": "self_nuke", "f": "giga", "q": "vampire_drain", "labels": ["Garlic Chomp", "Wario Bike Ram", "Corkscrew Spin", "FULL GARLIC WAFT!"], "fname": "WARIO-MAN CHAOS!"},
	"Waluigoid": {"n": "boomerang", "s": "raptor_boost", "u": "spring_pad", "d": "banana_trap", "f": "time_freeze", "q": "bounce_king", "labels": ["Tennis Racket Lob", "WAH! Lunge", "Piranha Spring", "Bob-omb Drop"], "fname": "WALUIGI TIME FREEZE!"},
	"Toadstool Tim": {"n": "snack_arc", "s": "banana_slide", "u": "coin_rise", "d": "banana_trap", "f": "meteor", "q": "tiny_menace", "labels": ["Spore Toss", "Cartwheel Slide", "Mushroom Hop", "Spore Cloud Trap"], "fname": "ANOTHER CASTLE STORM!"},
	"Kirbo": {"n": "star_vacuum", "s": "giant_slap", "u": "star_cutter", "d": "anvil_slam", "f": "omnislash", "q": "float_queen", "labels": ["Poyo Vacuum Spit", "Hammer Flip", "Final Cutter", "10-Ton Stone Drop"], "fname": "ULTRA-SWORD POYO!"},
	"Meta Knightmare": {"n": "blade_wave", "s": "blink_slash", "u": "star_cutter", "d": "counter", "f": "omnislash", "q": "float_queen", "labels": ["Mach Tornado Wave", "Dimensional Cape", "Shuttle Loop", "Galaxia Parry"], "fname": "BANNED IN 2008 SLASH!", "stats": {"run": 475.0, "jumps": 5}},
	"King Deedeedoo": {"n": "mega_boulder", "s": "shield_pound", "u": "rocket_jet", "d": "anvil_slam", "f": "moon_drop", "q": "shield_shredder", "labels": ["Gordo Bounce", "Jet Hammer Pound", "Super Dedede Jump", "Royal Belly Slam"], "fname": "CLOBBERIN' ROYAL DROP!"},
	"Sonk the Hedge": {"n": "spin_wheel", "s": "raptor_boost", "u": "spring_pad", "d": "turbo_aura", "f": "helix", "q": "bounce_king", "labels": ["Homing Spin-Ball", "Spin-Dash Blitz", "Sonic Spring Pad", "Super Emeralds"], "fname": "SUPER SONK HYPER-DASH!", "stats": {"run": 585.0}},
	"Tailsy Fox": {"n": "boomerang", "s": "homing_missile", "u": "screw_attack", "d": "drop_bomb", "f": "beam", "q": "float_queen", "labels": ["Wrench Rang", "Tornado Drone", "Twin-Tail Copter", "Dummy Ring Bomb"], "fname": "CYCLONE MEGA-LASER!"},
	"Knuckz": {"n": "falcon_punch", "s": "raptor_boost", "u": "shoryuken", "d": "quake_stomp", "f": "one_punch_ko", "q": "wall_god", "labels": ["Master Emerald Fist", "Spiral Upper Dash", "Dig Uppercut", "Emerald Quake"], "fname": "MAXIMUM HEAT KNUCKZ!"},
	"Dr. Omelette": {"n": "turret_drone", "s": "homing_missile", "u": "firefox", "d": "drop_bomb", "f": "bullet_hell", "q": "rapid_reload", "labels": ["Badnik Drone", "Egg-Missile", "Egg-Mobile Jet", "Wrecking Bomb"], "fname": "DEATH OMELETTE BARRAGE!"},
	"Puck-Man": {"n": "snack_arc", "s": "spin_wheel", "u": "spring_pad", "d": "item_conjure", "f": "giga", "q": "bounce_king", "labels": ["Bonus Fruit Toss", "Power-Pellet Roll", "Pac-Trampoline", "Fire Hydrant Drop"], "fname": "SUPER PUCK-MAN CHOMP!"},
	"Mega Dude": {"n": "burst_shot", "s": "boomerang", "u": "spring_pad", "d": "turret_drone", "f": "beam", "q": "rapid_reload", "labels": ["Lemon Buster x3", "Metal Blade Rang", "Rush Coil Spring", "Leaf Shield Orb"], "fname": "MEGA LEGENDS LASER!"},
	"Bomber Buddy": {"n": "drop_bomb", "s": "banana_slide", "u": "rocket_jet", "d": "self_nuke", "f": "meteor", "q": "rapid_reload", "labels": ["Toss Bomb", "Kick-Bomb Slide", "Blast-Off Jump", "MEGA CROSS-BOMB!"], "fname": "BOMBER APOCALYPSE!"},
	"Crashy Bandicute": {"n": "snack_arc", "s": "tornado_kick", "u": "egg_flutter", "d": "drop_bomb", "f": "meteor", "q": "bounce_king", "labels": ["Wumpa Bazooka", "WOAH! Cyclone Spin", "Jetpack Hop", "TNT Crate Drop"], "fname": "AKU-AKU NITRO RAIN!"},
	"Tetris L-Block": {"n": "mega_boulder", "s": "minecart_ram", "u": "spring_pad", "d": "anvil_slam", "f": "moon_drop", "q": "heavy_armor", "labels": ["Drop Tetromino", "T-Spin Slide", "Line-Clear Boost", "HARD DROP SLAM!"], "fname": "QUAD-LINE TETRIS DROP!"},

	# ---- ADVENTURE ICONS ----
	"Lonk": {"n": "boomerang", "s": "blade_wave", "u": "dolphin_slash", "d": "drop_bomb", "f": "beam", "q": "combo_cancel", "labels": ["Gale Boomerang", "Hero Bow Wave", "Spin Attack", "Remote Bomb"], "fname": "ANCIENT ARROW BEAM!"},
	"Princess Zolda": {"n": "homing_nova", "s": "arc_flame", "u": "arcane_blink", "d": "counter", "f": "singularity", "q": "float_queen", "labels": ["Din's Fire Orb", "Phantom Flame", "Farore's Wind", "Nayru's Love"], "fname": "TRIFORCE OF WISDOM!"},
	"Ganon-Dork": {"n": "falcon_punch", "s": "suplex", "u": "sky_grab", "d": "anvil_slam", "f": "one_punch_ko", "q": "one_punch", "labels": ["WARLOCK SLOP!!", "Flame Choke", "Dark Dive", "Wizard's Foot"], "fname": "DORIIYAH!! BEAST KING!", "stats": {"dmg": 1.38, "kb": 1.35}},
	"Tingle-Bell": {"n": "mystery_toss", "s": "banana_slide", "u": "spring_pad", "d": "glitch_swap", "f": "meteor", "q": "float_queen", "labels": ["Kooloo-Limpah!", "Confetti Slide", "Red Balloon Pop", "Fairy Teleport"], "fname": "RUPEE RAINFALL!!"},
	"Sammy Aran": {"n": "charge_orb", "s": "homing_missile", "u": "screw_attack", "d": "drop_bomb", "f": "beam", "q": "rapid_reload", "labels": ["Charge Plasma", "Super Missile", "Screw Attack", "Morph Ball Bomb"], "fname": "ZERO LASER CANNON!"},
	"Ridley-Saurus": {"n": "magma_orb", "s": "suplex", "u": "sky_grab", "d": "quake_stomp", "f": "beam", "q": "giant_boss", "labels": ["Plasma Fireball", "Space Pirate Drag", "Wing Blitz", "Tail Skewer Quake"], "fname": "PLASMA SCREAM BEAM!"},
	"Faux McCloud": {"n": "laser", "s": "illusion_dash", "u": "firefox", "d": "shine", "f": "beam", "q": "dodge_god", "labels": ["Rapid Blaster", "Faux Illusion", "Fire-Faux Rocket", "20XX Reflect Shine"], "fname": "ARWING HYPER-STRIKE!"},
	"Falco Lombardy": {"n": "laser", "s": "illusion_dash", "u": "firefox", "d": "shine", "f": "beam", "q": "bounce_king", "labels": ["Stun Laser", "Phantasm Spike", "Fire-Bird", "Shine Kick"], "fname": "HANDS OFF MY BREAD!", "stats": {"jump": 665.0}},
	"Cap'n Falafel": {"n": "falcon_punch", "s": "raptor_boost", "u": "sky_grab", "d": "anvil_slam", "f": "one_punch_ko", "q": "combo_cancel", "labels": ["FALAFEL PUNCH!!", "Raptor Boost", "Falafel Dive", "Meteor Kick"], "fname": "BLUE FALAFEL EXPRESS!!"},
	"Peekachu": {"n": "tjolt", "s": "volt_zip", "u": "volt_warp", "d": "sky_thunder", "f": "helix", "q": "electric_body", "labels": ["Thunder Jolt", "Skull Bash Zip", "Quick Attack", "SKY THUNDER!"], "fname": "VOLT TACKLE OVERDRIVE!"},
	"Jiggly-Poof": {"n": "star_vacuum", "s": "shield_pound", "u": "egg_flutter", "d": "rest", "f": "giga", "q": "float_queen", "labels": ["Rollout Puff", "Shield-Break Pound", "Sing-Float", "NUCLEAR REST!!"], "fname": "PUFF UP COLOSSUS!"},
	"Cloudy Strife": {"n": "blade_wave", "s": "dancing_blade", "u": "star_cutter", "d": "turbo_aura", "f": "omnislash", "q": "shield_shredder", "labels": ["Blade Beam", "Cross Slash x3", "Climhazzard", "LIMIT CHARGE!"], "fname": "OMNISLASH VER. 5!"},
	"Sephi-Wrath": {"n": "charge_orb", "s": "blink_slash", "u": "dolphin_slash", "d": "counter", "f": "singularity", "q": "glass_rocket", "labels": ["Gigaflare Orb", "Shadow Flare Blink", "Octaslash Rise", "Scintilla Counter"], "fname": "SUPERNOVA ECLIPSE!"},
	"Marf the Prince": {"n": "blade_wave", "s": "dancing_blade", "u": "dolphin_slash", "d": "counter", "f": "omnislash", "q": "long_grab", "labels": ["Shield Breaker", "Dancing Blade x3", "Dolphin Slash", "Royal Counter"], "fname": "CRITICAL HIT!! (4-MILE)"},
	"Ness-quick": {"n": "charge_orb", "s": "arc_flame", "u": "volt_warp", "d": "black_hole_mini", "f": "meteor", "q": "float_queen", "labels": ["PK Flash Orb", "PK-FIRE! Pillar", "PK Thunder Rocket", "PSI Magnet Well"], "fname": "PK STARSTORM!!"},
	"Kratos-Toast": {"n": "boomerang", "s": "suplex", "u": "star_cutter", "d": "quake_stomp", "f": "one_punch_ko", "q": "aura_rage", "labels": ["Leviathan Frost Axe", "Spartan Grapple", "Blades of Chaos", "Spartan Quake"], "fname": "SPARTAN RAGE!! BOY!!"},

	# ---- ARCADE ICONS ----
	"Ryuu-ken": {"n": "hadou", "s": "tornado_kick", "u": "shoryuken", "d": "counter", "f": "beam", "q": "combo_cancel", "labels": ["Hadouken", "Tatsumaki Spin", "SHORYUKEN!", "Focus Parry"], "fname": "SHINKU HADOUKEN!!"},
	"Scorpion-Bro": {"n": "arc_flame", "s": "tongue_pull", "u": "volt_warp", "d": "self_nuke", "f": "helix", "q": "long_grab", "labels": ["Hellfire Bolt", "GET OVER HERE!!", "Hellport Warp", "Flame Burst"], "fname": "TOASTY!! INFERNO!"},
	"Sub-Chilly": {"n": "frost_beam", "s": "banana_slide", "u": "arcane_blink", "d": "banana_trap", "f": "time_freeze", "q": "slippery_luigi", "labels": ["Ice Ball Ray", "Ice Slide", "Frost Blink", "Ice Clone Trap"], "fname": "ABSOLUTE ZERO FREEZE!"},
	"Little Mac-n-Cheese": {"n": "falcon_punch", "s": "raptor_boost", "u": "shoryuken", "d": "counter", "f": "one_punch_ko", "q": "heavy_armor", "labels": ["KO UPPERCUT!!", "Jolt Haymaker", "Rising Uppercut", "Slip Counter"], "fname": "GIGA MAC-N-CHEESE!!", "stats": {"run": 565.0, "air": 215.0, "dmg": 1.32, "grav": 1820.0}},
	"Bayo-Net": {"n": "burst_shot", "s": "volt_zip", "u": "rocket_jet", "d": "counter", "f": "time_freeze", "q": "combo_cancel", "labels": ["Bullet Climax", "Heel Slide", "Witch Twist", "WITCH TIME Counter"], "fname": "INFERNAL WITCH TIME!"},
	"Snake-in-a-Box": {"n": "drop_bomb", "s": "homing_missile", "u": "rocket_jet", "d": "banana_trap", "f": "bullet_hell", "q": "heavy_armor", "labels": ["Hand Grenade", "Nikita Missile", "Cypher Drone", "C4 Explosive Trap"], "fname": "TACTICAL BARRAGE!!"},
	"Doom-Guyver": {"n": "burst_shot", "s": "tongue_pull", "u": "rocket_jet", "d": "self_nuke", "f": "beam", "q": "heavy_armor", "labels": ["Super Shotgun x3", "Meathook Pull", "Thruster Boost", "BFG Shockwave"], "fname": "BFG-9000 OBLITERATION!"},
	"Phoenix Wright-ish": {"n": "sonic_honk", "s": "judge_hammer", "u": "spring_pad", "d": "item_conjure", "f": "time_freeze", "q": "crit_gambler", "labels": ["OBJECTION!! Wave", "Evidence Roll 1-9", "Courtroom Bench", "Find Evidence"], "fname": "TURNABOUT OBJECTION!!"},
	"Crazy Taxi Cab": {"n": "mega_boulder", "s": "minecart_ram", "u": "rocket_jet", "d": "quake_stomp", "f": "moon_drop", "q": "slippery_luigi", "labels": ["Spare Tire Launch", "CRAZY DASH RAM!", "Crazy Hop Boost", "E-Brake Quake"], "fname": "YA YA YA! 5-STAR FARE!", "stats": {"run": 555.0}},
	"Metal Slugger": {"n": "burst_shot", "s": "homing_missile", "u": "rocket_jet", "d": "drop_bomb", "f": "bullet_hell", "q": "rapid_reload", "labels": ["HEAVY MACHINE GUN!", "Rocket Launcher", "Slug Eject Jet", "Grenade Pack"], "fname": "METAL SLUG TANK BLITZ!"},

	# ---- INDIE & PC ICONS ----
	"Steve-o Blox": {"n": "snack_arc", "s": "minecart_ram", "u": "egg_flutter", "d": "item_conjure", "f": "moon_drop", "q": "shield_shredder", "labels": ["Pickaxe Toss", "Minecart Ram!", "Elytra Glide", "Craft Item / TNT"], "fname": "HOUSE OF BOOM!!"},
	"Creeper-Aw-Man": {"n": "drop_bomb", "s": "minecart_ram", "u": "rocket_jet", "d": "self_nuke", "f": "moon_drop", "q": "zen_tank", "labels": ["Gunpowder Lob", "Hissing Charge", "Blast-Off Jump", "SSSSSS... KABOOM!!"], "fname": "CHARGED CREEPER NUKE!"},
	"Sanz the Skelly": {"n": "knife_flurry", "s": "blink_slash", "u": "volt_warp", "d": "black_hole_mini", "f": "bullet_hell", "q": "glass_rocket", "labels": ["Bone Volley Fan", "Shortcut Slash", "Blue Shortcut", "Blue-Soul Gravity"], "fname": "GASTER BLASTER STORM!!", "stats": {"weight": 62.0, "dmg": 1.28}},
	"Hollow Bug": {"n": "hadou", "s": "illusion_dash", "u": "dolphin_slash", "d": "anvil_slam", "f": "singularity", "q": "wall_god", "labels": ["Vengeful Spirit", "Shade Cloak Dash", "Abyss Shriek", "Descending Dark"], "fname": "SHADE LORD VOID!!"},
	"Hornet-Shaw": {"n": "boomerang", "s": "volt_zip", "u": "web_tether", "d": "counter", "f": "omnislash", "q": "wall_god", "labels": ["Needle Throw", "SHAW!! Lunge", "Silk Tether", "Gossamer Parry"], "fname": "SILKSONG THREAD STORM!"},
	"Goose-Untitler": {"n": "sonic_honk", "s": "tongue_pull", "u": "egg_flutter", "d": "item_conjure", "f": "meteor", "q": "bounce_king", "labels": ["HONK!! Shockwave", "Beak Yoink", "Angry Flap", "Steal Random Item"], "fname": "UNTITLED GOOSE CHAOS!"},
	"Among-Sus Red": {"n": "laser", "s": "blink_slash", "u": "volt_warp", "d": "glitch_swap", "f": "time_freeze", "q": "dodge_god", "labels": ["Tongue Zap", "VENT BACKSTAB!", "Emergency Vent", "Sabotage Blink"], "fname": "EMERGENCY MEETING!!"},
	"Balatro Joker": {"n": "mystery_toss", "s": "knife_flurry", "u": "spring_pad", "d": "turbo_aura", "f": "bullet_hell", "q": "crit_gambler", "labels": ["Wildcard Throw", "Royal Flush Fan", "Spring Deck", "+4 MULT OVERDRIVE!"], "fname": "ANTE 8 MULT EXPLOSION!"},
	"Vampire Garlic": {"n": "knife_flurry", "s": "boomerang", "u": "arcane_blink", "d": "turret_drone", "f": "bullet_hell", "q": "vampire_drain", "labels": ["99 Bat Knives", "Holy Cross Rang", "Bat Swarm Blink", "King Bible Orbit"], "fname": "30-MINUTE DEATH SWARM!"},
	"Peppino Pizza": {"n": "snack_arc", "s": "raptor_boost", "u": "rocket_jet", "d": "anvil_slam", "f": "helix", "q": "slippery_luigi", "labels": ["Pepperoni Toss", "MACH 4 ANXIETY!!", "Superjump Rocket", "Body Slam"], "fname": "PIZZA TIME OVERDRIVE!!", "stats": {"run": 575.0}},
	"Heavy Weapons Guy": {"n": "burst_shot", "s": "suplex", "u": "whirl_fort", "d": "snack_heal", "f": "bullet_hell", "q": "zen_tank", "labels": ["SASHA MINIGUN x3", "Bear Hug Slam", "Heavy Spin", "EAT SANDVICH (-8%)"], "fname": "UBERCHARGE BULLET STORM!"},
	"Chell-Portal": {"n": "laser", "s": "glitch_swap", "u": "volt_warp", "d": "black_hole_mini", "f": "time_freeze", "q": "dodge_god", "labels": ["Energy Pellet", "Portal Swap!", "Portal Loop Warp", "Companion Cube Well"], "fname": "LUNAR PORTAL VACUUM!!"},
	"V1-Ultrabots": {"n": "boomerang", "s": "illusion_dash", "u": "rocket_jet", "d": "shine", "f": "bullet_hell", "q": "electric_body", "labels": ["RICOSHOT COIN!", "Whiplash Dash", "Slam Storage Jump", "FEEDBACKER PARRY!"], "fname": "ULTRAKILL +FISTFUL OF DOLLAR!"},

	# ---- ANIME & TOONS ICONS ----
	"Broku": {"n": "charge_orb", "s": "raptor_boost", "u": "shoryuken", "d": "turbo_aura", "f": "beam", "q": "aura_rage", "labels": ["KAME-HAME-SLOP!", "Meteor Smash", "Dragon Fist", "SUPER SLOP-YAN!"], "fname": "SPIRIT BOMB CANNON!!"},
	"Veggie-ta": {"n": "burst_shot", "s": "illusion_dash", "u": "firefox", "d": "turbo_aura", "f": "beam", "q": "aura_rage", "labels": ["Ki Volley Spam", "Galick Dash", "Final Rocket", "OVER 9000 AURA!"], "fname": "FINAL FLASH BEAM!!"},
	"Luffy-Stretch": {"n": "falcon_punch", "s": "giant_slap", "u": "web_tether", "d": "anvil_slam", "f": "giga", "q": "long_grab", "labels": ["GUM-GUM PISTOL!", "Gum-Gum Whip", "Gum-Gum Rocket", "Gear 3 Stomp"], "fname": "GEAR 5 GIANT BAJRANG!"},
	"Saitama-Bald": {"n": "falcon_punch", "s": "raptor_boost", "u": "shoryuken", "d": "counter", "f": "one_punch_ko", "q": "one_punch", "labels": ["SERIOUS PUNCH!", "Normal Punches", "Moon Jump", "Casual Dodge"], "fname": "ONE SERIOUS PUNCH!!", "stats": {"dmg": 1.48, "kb": 1.45, "run": 490.0}},
	"Sponge-Bobble": {"n": "snack_arc", "s": "giant_slap", "u": "spring_pad", "d": "item_conjure", "f": "meteor", "q": "bounce_king", "labels": ["Krabby Patty Flip", "Karate Chop", "Jellyfish Spring", "Bubble Buddy Item"], "fname": "GOOFY GOOBER ROCK!!"},
	"Shrek-o": {"n": "sonic_honk", "s": "suplex", "u": "whirl_fort", "d": "quake_stomp", "f": "giga", "q": "heavy_armor", "labels": ["SWAMP ROAR!!", "Ogre Suplex", "Onion Spin", "GET OUT OF MY STAGE"], "fname": "ALL-STAR SWAMP RAMPAGE!"},
	"Ultra-Shaggy": {"n": "charge_orb", "s": "illusion_dash", "u": "volt_warp", "d": "shine", "f": "one_punch_ko", "q": "dodge_god", "labels": ["0.01% Ki Blast", "Zoinks Flash", "Instant Zoinks", "Ultra Shine"], "fname": "0.02% OF TRUE POWER!!", "stats": {"run": 530.0, "dmg": 1.26}},
	"Garf the Cat": {"n": "snack_heal", "s": "shield_pound", "u": "egg_flutter", "d": "rest", "f": "moon_drop", "q": "vampire_drain", "labels": ["Eat Lasagna (-8%)", "Belly Bounce", "Monday Escape", "MONDAY NAP (REST)"], "fname": "GIANT LASAGNA DROP!!"},
	"Bluey-Pup": {"n": "snack_arc", "s": "banana_slide", "u": "spring_pad", "d": "item_conjure", "f": "meteor", "q": "bounce_king", "labels": ["Keepy-Uppy Balloon", "Scooter Slide", "Trampoline Bounce", "Magic Xylophone"], "fname": "KEEPY-UPPY PARTY!!"},

	# ---- MOVIES & SCIFI ICONS ----
	"Daft Vader": {"n": "boomerang", "s": "tongue_pull", "u": "arcane_blink", "d": "counter", "f": "singularity", "q": "heavy_armor", "labels": ["Saber Throw", "FORCE CHOKE PULL", "Dark Force Leap", "Saber Deflect"], "fname": "DEATH STAR SINGULARITY!"},
	"Luke Sky-Slopper": {"n": "blade_wave", "s": "dancing_blade", "u": "dolphin_slash", "d": "counter", "f": "omnislash", "q": "dodge_god", "labels": ["Force Push Wave", "Jedi Combo x3", "Force Somersault", "Jedi Deflect"], "fname": "RETURN OF THE SLOP!"},
	"Gandalf-Grey": {"n": "homing_nova", "s": "cape_flip", "u": "arcane_blink", "d": "sky_thunder", "f": "time_freeze", "q": "zen_tank", "labels": ["Staff of Light", "YOU SHALL NOT PASS", "Shadowfax Blink", "Storm Lightning"], "fname": "FLAME OF ANOR FREEZE!"},
	"Bat-Dude": {"n": "boomerang", "s": "knife_flurry", "u": "web_tether", "d": "counter", "f": "time_freeze", "q": "combo_cancel", "labels": ["Batarang", "Batarang Fan x4", "Grapnel Gun", "Prep-Time Counter"], "fname": "PREP-TIME CHECKMATE!!"},
	"Super-Buddy": {"n": "frost_beam", "s": "raptor_boost", "u": "rocket_jet", "d": "anvil_slam", "f": "beam", "q": "heavy_armor", "labels": ["Frost Breath Ray", "Supersonic Tackle", "Up Up & Away!", "Meteor Dive"], "fname": "SOLAR HEAT VISION!!"},
	"Spidey-Web": {"n": "burst_shot", "s": "tongue_pull", "u": "web_tether", "d": "banana_trap", "f": "omnislash", "q": "wall_god", "labels": ["Web-Ball x3", "THWIP! Web Yank", "Web-Swing Zip", "Web-Trap Snare"], "fname": "MAXIMUM SPIDER!!"},
	"Thor-Hammer": {"n": "boomerang", "s": "giant_slap", "u": "rocket_jet", "d": "sky_thunder", "f": "one_punch_ko", "q": "shield_shredder", "labels": ["Mjolnir Throw", "Stormbreaker Swing", "Bifrost Flight", "GOD OF THUNDER!!"], "fname": "RAGNAROK LIGHTNING!!"},
	"Neo-Dodge": {"n": "laser", "s": "illusion_dash", "u": "volt_warp", "d": "counter", "f": "time_freeze", "q": "dodge_god", "labels": ["Dual Pistols", "Matrix Flash", "Code Teleport", "Bullet-Time Parry"], "fname": "THERE IS NO STOCK!!"},
	"Godzilla-Lil": {"n": "magma_orb", "s": "minecart_ram", "u": "rocket_jet", "d": "quake_stomp", "f": "beam", "q": "giant_boss", "labels": ["Atomic Blue Orb", "Kaiju Tail-Slide", "Atomic Flight", "Kaiju Stomp"], "fname": "ATOMIC SPIRAL BREATH!!"},
	"The Little Prince": {"n": "star_vacuum", "s": "dancing_blade", "u": "rocket_jet", "d": "black_hole_mini", "f": "meteor", "q": "float_queen", "labels": ["Starlight Catch", "Rose Rapier x3", "Asteroid Flight", "B-612 Gravity"], "fname": "B-612 STARFALL!!"},

	# ---- GOOBER-VERSE ICONS ----
	"Wren (Goober)": {"n": "boomerang", "s": "dancing_blade", "u": "egg_flutter", "d": "item_conjure", "f": "omnislash", "q": "bounce_king", "labels": ["Grapple Rang", "Lagoon Cutlass x3", "Hang-Glider Boost", "Pirate Loot Pull"], "fname": "ARCHIPELAGO HERO SLASH!"},
	"Captain Barnaby": {"n": "laser", "s": "homing_missile", "u": "firefox", "d": "shine", "f": "bullet_hell", "q": "dodge_god", "labels": ["Biplane MG Burst", "Wingman Rocket", "Barrel-Roll Jet", "Beagle Shine ARF!"], "fname": "BIPLANE ARMADA BLITZ!"},
	"Old Rudder": {"n": "mega_boulder", "s": "minecart_ram", "u": "whirl_fort", "d": "quake_stomp", "f": "moon_drop", "q": "heavy_armor", "labels": ["Broadside Cannon", "Full-Sail Ram!", "Whirlpool Spin", "Anchor Slam Quake"], "fname": "TIDAL WAVE BROADSIDE!"},
	"The Giant Duck": {"n": "sonic_honk", "s": "shield_pound", "u": "egg_flutter", "d": "anvil_slam", "f": "moon_drop", "q": "giant_boss", "labels": ["QUACK!! Shockwave", "Rubber Belly Bash", "Bathtub Splash", "MEGA DUCK DROP!"], "fname": "BATHTUB DEITY DROP!!"},
	"King Pinch-a-Kraken": {"n": "mega_boulder", "s": "giant_slap", "u": "sky_grab", "d": "quake_stomp", "f": "giga", "q": "long_grab", "labels": ["Ink Cannonball", "8-Arm Mega-Slap", "Kraken Tentacle", "Abyssal Quake"], "fname": "KRAKEN UNLEASHED!!"},
	"Sir Rowan (SoE)": {"n": "blade_wave", "s": "dancing_blade", "u": "dolphin_slash", "d": "counter", "f": "omnislash", "q": "shield_shredder", "labels": ["Mask Beam", "Knight Combo x3", "Aurelia Rising", "Mask Parry Counter"], "fname": "MASK OF ETERNITY SLASH!"},
	"Lucreto the Dark": {"n": "homing_nova", "s": "arc_flame", "u": "arcane_blink", "d": "black_hole_mini", "f": "singularity", "q": "vampire_drain", "labels": ["Dark Mask Orb", "Cathedral Fire", "Shadow Teleport", "Eternity Void Well"], "fname": "SHATTERED MASK ECLIPSE!"},
	"Slop Itself": {"n": "mystery_toss", "s": "judge_hammer", "u": "spring_pad", "d": "glitch_swap", "f": "giga", "q": "bounce_king", "labels": ["Ooze Blob Toss", "Slop Roll 1-9", "Jello Bounce", "Puddle Morph"], "fname": "SUPREME SLOP TITAN!!"},

	# ---- ABSURD & MEMES ICONS ----
	"Sentient Toaster": {"n": "snack_arc", "s": "minecart_ram", "u": "spring_pad", "d": "drop_bomb", "f": "meteor", "q": "electric_body", "labels": ["Sourdough Pop!", "Chrome Slide", "POP-UP SPRING!!", "Burnt Toast Bomb"], "fname": "THERMONUCLEAR BRUNCH!!"},
	"Abraham Lincolator": {"n": "sonic_honk", "s": "suplex", "u": "shoryuken", "d": "quake_stomp", "f": "one_punch_ko", "q": "heavy_armor", "labels": ["Gettysburg Shout", "Honest Abe Suplex", "Tophat Uppercut", "Emancipation Quake"], "fname": "FOUR SCORE & 7 STOCKS!!"},
	"Albert E=MC-Slop": {"n": "charge_orb", "s": "cape_flip", "u": "arcane_blink", "d": "black_hole_mini", "f": "time_freeze", "q": "glass_rocket", "labels": ["E=MC² Photon", "Light-Speed Flip", "Wormhole Blink", "Relativity Well"], "fname": "GENERAL RELATIVITY!!"},
	"T-Rex in a Suit": {"n": "sonic_honk", "s": "suplex", "u": "sky_grab", "d": "quake_stomp", "f": "giga", "q": "giant_boss", "labels": ["Boardroom Roar", "Hostile Takeover", "Apex Leap", "Portfolio Stomp"], "fname": "MERGER & ACQUISITION!!"},
	"Angry Roomba": {"n": "star_vacuum", "s": "spin_wheel", "u": "whirl_fort", "d": "banana_trap", "f": "omnislash", "q": "tiny_menace", "labels": ["Dust Vacuum", "DUCT-TAPE SWORD!", "Gyro Clean-Spin", "Charging Dock Trap"], "fname": "ROOMBA BLADE FRENZY!!"},
	"Florida Man": {"n": "mystery_toss", "s": "judge_hammer", "u": "rocket_jet", "d": "self_nuke", "f": "meteor", "q": "crit_gambler", "labels": ["Throw Alligator", "Headline Roll 1-9", "Lawnmower Liftoff", "Firework Detonate"], "fname": "BREAKING NEWS CHAOS!!"},
	"Buff Doge": {"n": "falcon_punch", "s": "shield_pound", "u": "shoryuken", "d": "quake_stomp", "f": "one_punch_ko", "q": "one_punch", "labels": ["MEGA BONK!!", "Very Knockback", "Much Uppercut", "Wow Quake"], "fname": "SUPREME BONK!! WOW!!"},
	"Gigachad": {"n": "falcon_punch", "s": "suplex", "u": "shoryuken", "d": "counter", "f": "one_punch_ko", "q": "one_punch", "labels": ["CHAD JAWLINE FIST", "Chad Suplex", "Alpha Uppercut", "Refuses To Flinch"], "fname": "CAN YOU FEEL MY STOCK!!", "stats": {"dmg": 1.32, "kb": 1.28}},
	"Skibidi Toilet-ish": {"n": "mystery_toss", "s": "judge_hammer", "u": "rocket_jet", "d": "self_nuke", "f": "singularity", "q": "bounce_king", "labels": ["Plunger Toss", "Flush Roll 1-9", "Turbo Flush Jet!", "Porcelain Kaboom"], "fname": "MEGA FLUSH VORTEX!!"},
	"A Whole Taco": {"n": "snack_arc", "s": "arc_flame", "u": "egg_flutter", "d": "self_nuke", "f": "helix", "q": "bounce_king", "labels": ["Chunky Salsa Lob", "Ghost-Pepper Fire", "Crunchy Flip", "Taco Tuesday Boom"], "fname": "SUPREME SALSA INFERNO!"},
	"Caffeinated Racoon": {"n": "burst_shot", "s": "raptor_boost", "u": "volt_warp", "d": "turbo_aura", "f": "helix", "q": "wall_god", "labels": ["Espresso Spit x3", "2AM Zoomies!", "Caffeine Blink", "6th ESPRESSO!!"], "fname": "HYPER-CAFFEINE BLITZ!", "stats": {"run": 570.0}},
	"Capybara Zen": {"n": "snack_heal", "s": "shield_pound", "u": "egg_flutter", "d": "rest", "f": "time_freeze", "q": "zen_tank", "labels": ["Balance Orange (-8%)", "Chill Bump", "Hot-Spring Float", "UNBOTHERED NAP!"], "fname": "OK I PULL UP!! ZEN!!", "stats": {"weight": 144.0}},
	"Traffic Cone": {"n": "mega_boulder", "s": "banana_slide", "u": "spring_pad", "d": "banana_trap", "f": "moon_drop", "q": "zen_tank", "labels": ["Roadblock Roll", "Detour Slide", "Cone Bounce", "Pothole Snare"], "fname": "HIGHWAY CLOSURE DROP!"},
	"Office Chair 3000": {"n": "spin_wheel", "s": "tornado_kick", "u": "whirl_fort", "d": "turbo_aura", "f": "helix", "q": "slippery_luigi", "labels": ["Caster Spin-Launch", "9000 RPM SPIN!!", "Pneumatic Lift", "Ergonomic Overclock"], "fname": "9000 RPM TORNADO!!"},
	"Grand Piano": {"n": "mega_boulder", "s": "giant_slap", "u": "whirl_fort", "d": "anvil_slam", "f": "moon_drop", "q": "heavy_armor", "labels": ["Rolling Note-Ball", "Lid Slam Chomp", "Crescendo Spin", "800-LB BEETHOVEN!"], "fname": "SYMPHONY #9 DROP!!", "stats": {"weight": 148.0, "dmg": 1.34}},
	"Rubber Chicken": {"n": "sonic_honk", "s": "banana_slide", "u": "spring_pad", "d": "rest", "f": "bullet_hell", "q": "bounce_king", "labels": ["AAAAAUUUUGHHH!!", "Floppy Slide", "Squeak Bounce", "Ear-Shatter Scream"], "fname": "1000 RUBBER CHICKENS!!"},
	"Wizard Frog": {"n": "homing_nova", "s": "tongue_pull", "u": "arcane_blink", "d": "sky_thunder", "f": "singularity", "q": "float_queen", "labels": ["Ribbit-Ball Lv 9", "Arcane Tongue", "Pond Blink", "Frog-Storm Bolt"], "fname": "ELDRITCH RIBBIT VOID!!"},
	"Shark with Legs": {"n": "falcon_punch", "s": "tornado_kick", "u": "sky_grab", "d": "anvil_slam", "f": "giga", "q": "combo_cancel", "labels": ["Jaws Bite Punch", "Land-Shark Kick", "Breach Grab", "Fin Dropkick"], "fname": "SHARKNADO RAMPAGE!!"},
	"DJ Turntable": {"n": "sonic_honk", "s": "turret_drone", "u": "spring_pad", "d": "sky_thunder", "f": "bullet_hell", "q": "electric_body", "labels": ["LETHAL BASS DROP!", "Vinyl Disc Orbit", "Subwoofer Bounce", "Electro-Drop Bolt"], "fname": "FESTIVAL HEADLINER!!"},
	"Banana Peel": {"n": "snack_arc", "s": "banana_slide", "u": "spring_pad", "d": "banana_trap", "f": "meteor", "q": "slippery_luigi", "labels": ["Mini Peel Lob", "Slippery Drift", "Peel Flip", "TRIPLE PEEL MINE!"], "fname": "POTASSIUM APOCALYPSE!!"},
	"The Moon Itself": {"n": "mega_boulder", "s": "shield_pound", "u": "arcane_blink", "d": "black_hole_mini", "f": "moon_drop", "q": "heavy_armor", "labels": ["Crater Meteor", "Tidal Orbit", "Lunar Eclipse", "Lunar Gravity"], "fname": "DAWN OF THE FINAL DAY!!", "stats": {"weight": 152.0, "grav": 980.0, "jumps": 4}},
	"Guy Named Greg": {"n": "snack_heal", "s": "cape_flip", "u": "coin_rise", "d": "item_conjure", "f": "meteor", "q": "crit_gambler", "labels": ["Eat Pretzels (-8%)", "Polite Excuse Me", "Normal Step-Ladder", "Check Pantry Item"], "fname": "COSTCO SAMPLE CART!!"},

	# ---- PASS 5 BONUS EXPANSION ICONS ----
	"GLaDOS-Spud": {"n": "frost_beam", "s": "turret_drone", "u": "rocket_jet", "d": "drop_bomb", "f": "bullet_hell", "q": "rapid_reload", "labels": ["Neurotoxin Ray", "Sentry Turret", "Aperture Lift", "Sarcastic Bomb"], "fname": "DEADLY NEUROTOXIN!!"},
	"Flowey-Grin": {"n": "burst_shot", "s": "knife_flurry", "u": "web_tether", "d": "turret_drone", "f": "bullet_hell", "q": "tiny_menace", "labels": ["Friendliness Pellets", "Pellet Ring Fan", "Vine Grapple", "Omega Vine Orb"], "fname": "PHOTOSHOP FLOWEY HELL!"},
	"Ultra-Broku": {"n": "charge_orb", "s": "illusion_dash", "u": "volt_warp", "d": "shine", "f": "time_freeze", "q": "dodge_god", "labels": ["Silver Kamehameha", "Autonomous Flash", "Instant Transmission", "UI Auto-Reflect"], "fname": "MASTERED ULTRA SLOP!!"},
	"Shai-Hulud Worm": {"n": "star_vacuum", "s": "minecart_ram", "u": "rocket_jet", "d": "quake_stomp", "f": "moon_drop", "q": "giant_boss", "labels": ["Spice Vacuum", "Sand-Swallow Ram", "Dune Breach!", "Thumper Quake"], "fname": "BLESS THE MAKER DROP!!"},
	"Forklift Certified": {"n": "mega_boulder", "s": "minecart_ram", "u": "sky_grab", "d": "anvil_slam", "f": "moon_drop", "q": "heavy_armor", "labels": ["Pallet Launch", "OSHA Ram", "Hydraulic Lift!", "Fork-Drop Slam"], "fname": "OSHA VIOLATION DROP!!"},
	"404 Not Found": {"n": "laser", "s": "blink_slash", "u": "volt_warp", "d": "glitch_swap", "f": "time_freeze", "q": "glass_rocket", "labels": ["Null Pointer Zap", "Segfault Backstab", "Redirect 302", "HTTP 404 Glitch"], "fname": "404: STOCK NOT FOUND!!"},
	"Goose w/ Knife": {"n": "sonic_honk", "s": "blink_slash", "u": "egg_flutter", "d": "counter", "f": "omnislash", "q": "glass_rocket", "labels": ["MENACING HONK!", "Knife Backstab!!", "Hostile Flutter", "Butter-Knife Parry"], "fname": "PEACE WAS NEVER OPTION!"},

	# ---- PASS 6 AAA EXPANSION: +32 BELOVED FAN-FAVORITE HANDCRAFTED KITS! ----
	"Banjo Bear": {"n": "snack_arc", "s": "minecart_ram", "u": "spring_pad", "d": "drop_bomb", "f": "giga", "q": "heavy_armor", "labels": ["Breegull Egg-Pop", "WONDERWING RAM!", "Shock Spring Pad", "Grenade Egg Rear"], "fname": "THE MIGHTY JINJONATOR!"},
	"Spyro the Drake": {"n": "magma_orb", "s": "raptor_boost", "u": "egg_flutter", "d": "anvil_slam", "f": "helix", "q": "multi_jump", "labels": ["Dragon Flame Spit", "Horn Charge Dash", "Purple Wing Glide", "Headbash Slam"], "fname": "SUPERFLAME DRAGON RUSH!"},
	"Charizardo": {"n": "magma_orb", "s": "minecart_ram", "u": "shoryuken", "d": "quake_stomp", "f": "helix", "q": "heavy_armor", "labels": ["Flamethrower Orb", "FLARE BLITZ!!", "Fly Rising Blaze", "Rock Smash Quake"], "fname": "MEGA DRAGON INFERNO!"},
	"Mew-Three": {"n": "charge_orb", "s": "cape_flip", "u": "arcane_blink", "d": "black_hole_mini", "f": "singularity", "q": "glass_rocket", "labels": ["Shadow Ball", "Confusion Flip", "Psychic Teleport", "Psystrike Gravity"], "fname": "PSYCHIC LAB SINGULARITY!"},
	"Lucari-Bro": {"n": "charge_orb", "s": "tongue_pull", "u": "firefox", "d": "counter", "f": "beam", "q": "aura_rage", "labels": ["Aura Sphere", "Force Palm Yank", "Extreme Speed", "Double Team Parry"], "fname": "AURA STORM CANNON!!"},
	"Tifa Punch": {"n": "hadou", "s": "raptor_boost", "u": "shoryuken", "d": "turbo_aura", "f": "omnislash", "q": "combo_cancel", "labels": ["Chi Burst", "Beat Rush Blitz", "DOLPHIN BLOW!!", "Unbridled Strength"], "fname": "FINAL HEAVEN COMBO!!"},
	"Roy Boy": {"n": "falcon_punch", "s": "dancing_blade", "u": "shoryuken", "d": "counter", "f": "omnislash", "q": "combo_cancel", "labels": ["FLARE BLADE!!", "Double-Edge Dance", "Blazer Uppercut", "Binding Counter"], "fname": "CRITICAL PH1R3 SLASH!"},
	"Ike-a Furniture": {"n": "blade_wave", "s": "minecart_ram", "u": "star_cutter", "d": "counter", "f": "omnislash", "q": "heavy_armor", "labels": ["Eruption Wave", "Quick Draw Ram", "AETHER METEOR!!", "Flat-Pack Counter"], "fname": "GREAT AETHER ALLEN!!"},
	"Master Chef": {"n": "burst_shot", "s": "tongue_pull", "u": "rocket_jet", "d": "drop_bomb", "f": "beam", "q": "heavy_armor", "labels": ["BR-55 Triple Burst", "Grappleshot Yank", "Thruster Pack", "Plasma Grenade"], "fname": "SPARTAN LASER FINISH!"},
	"Sora-Keys": {"n": "fireball", "s": "dancing_blade", "u": "whirl_fort", "d": "counter", "f": "omnislash", "q": "float_queen", "labels": ["Firaga Bounce", "Sonic Blade x3", "Aerial Sweep", "Reflega Parry"], "fname": "TRINITY KEYBLADE SEAL!"},
	"Chun-Lightning": {"n": "hadou", "s": "tornado_kick", "u": "whirl_fort", "d": "counter", "f": "omnislash", "q": "combo_cancel", "labels": ["Kikoken Orb", "Spinning Bird Kick", "Lightning Legs", "V-Shift Parry"], "fname": "HOYOKUSEN 100 KICKS!!"},
	"Terry Bogus": {"n": "blade_wave", "s": "raptor_boost", "u": "shoryuken", "d": "quake_stomp", "f": "one_punch_ko", "q": "aura_rage", "labels": ["POWER WAVE!", "BURNING KNUCKLE!", "Rising Tackle", "POWER GEYSER!!"], "fname": "ARE YOU OKAY? BUSTER WOLF!"},
	"Kazuya-Boi": {"n": "laser", "s": "raptor_boost", "u": "shoryuken", "d": "suplex", "f": "beam", "q": "electric_body", "labels": ["Devil Forehead Beam", "EWGF!! Upper Dash", "Devil Wings Rise", "Heaven's Door Slam"], "fname": "FINAL DEVIL BLASTER!!"},
	"Dante-Inferno": {"n": "burst_shot", "s": "dancing_blade", "u": "shoryuken", "d": "counter", "f": "omnislash", "q": "combo_cancel", "labels": ["Ebony & Ivory x3", "Stinger Combo x3", "High Time Rise", "ROYAL GUARD!!"], "fname": "SMOKIN' SEXY SLOP!!"},
	"Gordon Crowbar": {"n": "charge_orb", "s": "tongue_pull", "u": "spring_pad", "d": "drop_bomb", "f": "beam", "q": "shield_shredder", "labels": ["Tau Cannon", "Gravity Gun Yank", "Long-Jump Module", "Satchel Charge"], "fname": "RESONANCE CASCADE!!"},
	"Papy-Pasta": {"n": "boomerang", "s": "minecart_ram", "u": "spring_pad", "d": "snack_heal", "f": "meteor", "q": "bounce_king", "labels": ["Blue Bone Rang", "NYEH-HEH-HEH Charge", "Cool-Dude Leap", "Eat Spaghetti (-8%)"], "fname": "THE GREAT SPECIAL ATTACK!"},
	"Shovel Buddy": {"n": "mega_boulder", "s": "raptor_boost", "u": "spring_pad", "d": "anvil_slam", "f": "moon_drop", "q": "bounce_king", "labels": ["Flare Wand Rock", "Propeller Dagger", "Shovel Pogo Bounce", "SHOVEL DROP!!"], "fname": "STEEL THY SHOVEL DROP!"},
	"Cup-Bro": {"n": "burst_shot", "s": "illusion_dash", "u": "egg_flutter", "d": "counter", "f": "beam", "q": "rapid_reload", "labels": ["Peashooter x3", "Smoke Bomb Dash", "Parry-Pink Hop", "Pink Slap Parry"], "fname": "SUPER ART I: MILK BEAM!"},
	"Madeline-Climb": {"n": "star_vacuum", "s": "volt_zip", "u": "volt_warp", "d": "turbo_aura", "f": "helix", "q": "wall_god", "labels": ["Strawberry Pop", "Wavedash Zip!", "8-Way Hyper Dash", "Badeline Boost"], "fname": "SUMMIT FEATHER STORM!"},
	"Freddy Faz-Slop": {"n": "sonic_honk", "s": "suplex", "u": "spring_pad", "d": "self_nuke", "f": "time_freeze", "q": "heavy_armor", "labels": ["Jumpscare Honk!", "Bite of '87 Grab", "Stage Spring", "Power Outage Boom"], "fname": "HAR HAR HAR-HAR HAR!!"},
	"Zagreus-Hades": {"n": "boomerang", "s": "blink_slash", "u": "dolphin_slash", "d": "arc_flame", "f": "omnislash", "q": "dodge_god", "labels": ["Bloodstone Cast", "Athena Dash-Slash", "Stygian Uppercut", "Zeus-Ares Boon"], "fname": "CALL OF OLYMPUS!!"},
	"Scout-Bonk": {"n": "snack_arc", "s": "raptor_boost", "u": "spring_pad", "d": "turbo_aura", "f": "one_punch_ko", "q": "multi_jump", "labels": ["Sandman Baseball", "Force-a-Nature Dash", "Atomizer Triple-Hop", "DRINK BONK! AURA"], "fname": "BONK!! HOME-RUN BLITZ!"},
	"R2-Goober": {"n": "tjolt", "s": "spin_wheel", "u": "rocket_jet", "d": "turret_drone", "f": "bullet_hell", "q": "electric_body", "labels": ["Electro-Prod Zap", "Dome Spin-Ram", "Booster Rockets!", "Holo-Drone Orbit"], "fname": "BEEP-BOOP OVERLOAD!!"},
	"Iron-Tin-Man": {"n": "laser", "s": "homing_missile", "u": "rocket_jet", "d": "turret_drone", "f": "beam", "q": "rapid_reload", "labels": ["Repulsor Blast", "Micro-Missile", "Arc Flight Jet", "Jarvis Drone"], "fname": "UNIBEAM MAXIMUM!!"},
	"Hulk-Smashy": {"n": "mega_boulder", "s": "giant_slap", "u": "sky_grab", "d": "quake_stomp", "f": "giga", "q": "aura_rage", "labels": ["Chunk of Stage", "THUNDERCLAP!!", "Gamma Sky-Leap", "HULK QUAKE!!"], "fname": "WORLD-BREAKER SMASH!!"},
	"Wall-Beep": {"n": "mega_boulder", "s": "minecart_ram", "u": "rocket_jet", "d": "item_conjure", "f": "moon_drop", "q": "zen_tank", "labels": ["Trash Cube Launch", "Tread Roll Ram", "Fire Extinguisher!", "Find Shiny Boot"], "fname": "COMPACTED MEGA-CUBE!!"},
	"Nyan Pop-Cat": {"n": "star_vacuum", "s": "volt_zip", "u": "egg_flutter", "d": "turbo_aura", "f": "helix", "q": "float_queen", "labels": ["Frosting Star", "Rainbow Zoom!", "Pop-Tart Flutter", "8-Bit Sugar Rush"], "fname": "INFINITE RAINBOW NYAN!"},
	"Totoro-Fluff": {"n": "sonic_honk", "s": "shield_pound", "u": "egg_flutter", "d": "rest", "f": "giga", "q": "zen_tank", "labels": ["Forest Spirit Roar", "Belly Bounce", "Leaf Umbrella Float", "Giant Acorn Nap"], "fname": "CATBUS EXPRESS RAMPAGE!"},
	"Astro-Botto": {"n": "laser", "s": "spin_wheel", "u": "rocket_jet", "d": "turret_drone", "f": "bullet_hell", "q": "bounce_king", "labels": ["DualSense Laser", "Hover-Spin Kick", "Laser Jet-Boots!", "Rescue Bot Orbit"], "fname": "DUALSENSE SQUAD BLITZ!"},
	"Brassie Bolt": {"n": "burst_shot", "s": "minecart_ram", "u": "rocket_jet", "d": "drop_bomb", "f": "bullet_hell", "q": "heavy_armor", "labels": ["Rivet Repeater x3", "Diving-Bell Ram", "Bubble Thruster", "Depth-Charge Bomb"], "fname": "BIOSLOP DEEP-SEA SALVO!"},
	"Granny Gigawatt": {"n": "tjolt", "s": "arc_flame", "u": "volt_warp", "d": "sky_thunder", "f": "singularity", "q": "electric_body", "labels": ["Shock-Cane Jolt", "Static Knitting Bolt", "Lightning Blink", "GRANNY THUNDER!!"], "fname": "1.21 GIGAWATT STORM!!"},
	"Aurelion Stag": {"n": "homing_nova", "s": "raptor_boost", "u": "rocket_jet", "d": "quake_stomp", "f": "helix", "q": "aura_rage", "labels": ["Sun-Antler Orb", "Golden Antler Rush", "Celestial Bound", "Radiant Hoof-Quake"], "fname": "SUNBEAM OF ETERNITY!!"},
}

const POOL_N := ["fireball", "laser", "charge_orb", "blade_wave", "magma_orb", "hadou", "tjolt", "homing_nova", "star_vacuum", "falcon_punch", "snack_arc", "mystery_toss", "boomerang", "burst_shot", "sonic_honk", "frost_beam", "mega_boulder", "snack_heal"]
const POOL_S := ["illusion_dash", "dancing_blade", "raptor_boost", "suplex", "shield_pound", "cape_flip", "homing_missile", "arc_flame", "tornado_kick", "volt_zip", "tongue_pull", "judge_hammer", "spin_wheel", "blink_slash", "minecart_ram", "knife_flurry", "giant_slap", "banana_slide"]
const POOL_U := ["firefox", "coin_rise", "dolphin_slash", "whirl_fort", "star_cutter", "sky_grab", "screw_attack", "shoryuken", "volt_warp", "arcane_blink", "egg_flutter", "spring_pad", "rocket_jet", "web_tether"]
const POOL_D := ["shine", "rest", "counter", "sky_thunder", "drop_bomb", "anvil_slam", "black_hole_mini", "self_nuke", "turbo_aura", "quake_stomp", "item_conjure", "turret_drone", "banana_trap", "glitch_swap"]
const POOL_F := ["omnislash", "giga", "singularity", "helix", "meteor", "beam", "one_punch_ko", "bullet_hell", "moon_drop", "time_freeze"]
const POOL_Q := ["aura_rage", "one_punch", "long_grab", "glass_rocket", "float_queen", "wall_god", "heavy_armor", "slippery_luigi", "multi_jump", "vampire_drain", "crit_gambler", "shield_shredder", "electric_body", "tiny_menace", "giant_boss", "combo_cancel", "dodge_god", "rapid_reload", "bounce_king", "zen_tank"]

static var _used_sigs: Dictionary = {}


static func reset_unique_tracker() -> void:
	_used_sigs.clear()


## Builds a 100%-unique personality-matched kit for ANY of the 240 fighters!
static func build_kit(raw: Array, arch_dict: Dictionary) -> Dictionary:
	var nm: String = str(raw[0])
	var low := nm.to_lower()
	var arch_key: String = str(raw[2])
	var shape: String = str(raw[3])
	var hat: String = str(raw[6])
	var weapon: String = str(raw[7])
	var tag: String = str(raw[8]).to_lower()
	var h: int = abs(hash(nm + "|" + tag))

	var n_id := ""
	var s_id := ""
	var u_id := ""
	var d_id := ""
	var f_id := ""
	var q_id := ""
	var labels: Array = []
	var fname := ""
	var stat_ov: Dictionary = {}

	if HANDCRAFTED.has(nm):
		var hc: Dictionary = HANDCRAFTED[nm]
		n_id = str(hc["n"])
		s_id = str(hc["s"])
		u_id = str(hc["u"])
		d_id = str(hc["d"])
		f_id = str(hc["f"])
		q_id = str(hc["q"])
		labels = (hc["labels"] as Array).duplicate()
		fname = str(hc["fname"])
		if hc.has("stats"):
			stat_ov = (hc["stats"] as Dictionary).duplicate()
	else:
		# Trait-driven thematic kit synthesis tuned to each character's name, weapon, hat, shape & tagline!
		var base := _arch_defaults(arch_key)
		n_id = str(base[0]); s_id = str(base[1]); u_id = str(base[2]); d_id = str(base[3]); f_id = str(base[4]); q_id = str(base[5])

		# Weapon & flavor overrides so every fighter feels genuinely stylized to their lore!
		if weapon == "blaster":
			n_id = "burst_shot" if (h % 3 == 0) else ("charge_orb" if (h % 3 == 1) else "laser")
			s_id = "homing_missile" if (h % 2 == 0) else "illusion_dash"
			f_id = "bullet_hell" if (h % 2 == 0) else "beam"
		elif weapon == "sword" or weapon == "saber":
			n_id = "blade_wave" if (h % 2 == 0) else "boomerang"
			s_id = "dancing_blade" if (h % 2 == 0) else "blink_slash"
			u_id = "dolphin_slash" if (h % 2 == 0) else "star_cutter"
			d_id = "counter" if (h % 2 == 0) else "turbo_aura"
			f_id = "omnislash"
		elif weapon == "hammer" or weapon == "pan" or weapon == "club":
			n_id = "snack_arc" if weapon == "pan" else ("mega_boulder" if (h % 2 == 0) else "falcon_punch")
			s_id = "giant_slap" if (h % 2 == 0) else "shield_pound"
			d_id = "anvil_slam" if (h % 2 == 0) else "quake_stomp"
			q_id = "shield_shredder"
		elif weapon == "wand":
			n_id = "homing_nova" if (h % 2 == 0) else "frost_beam"
			s_id = "arc_flame" if (h % 2 == 0) else "cape_flip"
			u_id = "arcane_blink"
			d_id = "sky_thunder" if (h % 2 == 0) else "black_hole_mini"
			f_id = "singularity" if (h % 2 == 0) else "time_freeze"
		elif weapon == "guitar":
			n_id = "sonic_honk"
			s_id = "tornado_kick"
			d_id = "turbo_aura"
			f_id = "bullet_hell"
		elif weapon == "wrench":
			n_id = "boomerang"
			s_id = "turret_drone" if (h % 2 == 0) else "minecart_ram"
			u_id = "spring_pad"
			d_id = "drop_bomb"

		# Tagline / Name keyword thematic flair!
		if low.contains("ice") or low.contains("frost") or tag.contains("frost") or tag.contains("freez"):
			n_id = "frost_beam"; q_id = "slippery_luigi"
		elif tag.contains("whip") or tag.contains("tongue") or tag.contains("stretch") or tag.contains("tether"):
			s_id = "tongue_pull"; u_id = "web_tether"; q_id = "long_grab"
		elif tag.contains("spin") or tag.contains("rpm") or tag.contains("tornado"):
			s_id = "spin_wheel"; u_id = "whirl_fort"
		elif tag.contains("honk") or tag.contains("squawk") or tag.contains("whistle") or tag.contains("scream") or tag.contains("roar") or tag.contains("clarinet") or tag.contains("bass"):
			n_id = "sonic_honk"
		elif tag.contains("fire") or tag.contains("flame") or tag.contains("pizza") or tag.contains("magma") or tag.contains("volcan"):
			n_id = "magma_orb"; s_id = "arc_flame"; f_id = "helix"
		elif tag.contains("thunder") or tag.contains("volt") or tag.contains("electric") or tag.contains("shock"):
			n_id = "tjolt"; d_id = "sky_thunder"; q_id = "electric_body"
		elif tag.contains("bomb") or tag.contains("kaboom") or tag.contains("explod") or tag.contains("trap"):
			d_id = "drop_bomb"; s_id = "banana_slide"
		elif tag.contains("clone") or tag.contains("ninja") or tag.contains("shadow") or tag.contains("invis"):
			s_id = "blink_slash"; u_id = "volt_warp"; q_id = "dodge_god"
		elif tag.contains("snack") or tag.contains("donut") or tag.contains("waffle") or tag.contains("tea") or tag.contains("pie"):
			n_id = "snack_heal" if (h % 2 == 0) else "snack_arc"; d_id = "item_conjure"
		elif hat == "beak" or hat == "halo" or shape == "float":
			u_id = "egg_flutter"; q_id = "float_queen"
		elif shape == "quad":
			s_id = "raptor_boost"; u_id = "egg_flutter"; q_id = "multi_jump"
		elif shape == "box":
			s_id = "minecart_ram"; d_id = "anvil_slam"; f_id = "moon_drop"

		# Deterministic personality twist so sibling characters in the same category STILL play distinctly!
		match h % 4:
			0: n_id = POOL_N[posmod(maxi(0, POOL_N.find(n_id)) + ((h >> 3) % 5), POOL_N.size())] if (h & 8) != 0 else n_id
			1: s_id = POOL_S[posmod(maxi(0, POOL_S.find(s_id)) + ((h >> 3) % 5), POOL_S.size())] if (h & 8) != 0 else s_id
			2: u_id = POOL_U[posmod(maxi(0, POOL_U.find(u_id)) + ((h >> 3) % 4), POOL_U.size())] if (h & 8) != 0 else u_id
			3: d_id = POOL_D[posmod(maxi(0, POOL_D.find(d_id)) + ((h >> 3) % 5), POOL_D.size())] if (h & 8) != 0 else d_id
		if (h & 16) != 0:
			q_id = POOL_Q[(h >> 5) % POOL_Q.size()]

	# Guarantee 100% unique (n, s, u, d, f, q) signature across ALL 240 fighters!
	var sig := "%s|%s|%s|%s|%s|%s" % [n_id, s_id, u_id, d_id, f_id, q_id]
	var guard := 0
	var mutated_slot := false
	while _used_sigs.has(sig) and guard < 60:
		guard += 1
		var step := h + guard * 7
		match guard % 4:
			0: d_id = POOL_D[posmod(step, POOL_D.size())]; mutated_slot = true
			1: s_id = POOL_S[posmod(step, POOL_S.size())]; mutated_slot = true
			2: n_id = POOL_N[posmod(step, POOL_N.size())]; mutated_slot = true
			3: q_id = POOL_Q[posmod(step, POOL_Q.size())]
		sig = "%s|%s|%s|%s|%s|%s" % [n_id, s_id, u_id, d_id, f_id, q_id]
	_used_sigs[sig] = nm

	if labels.size() != 4 or mutated_slot:
		labels = [
			_move_label(n_id, "Signature Shot"),
			_move_label(s_id, "Signature Rush"),
			_move_label(u_id, "Signature Rise"),
			_move_label(d_id, "Signature Trap"),
		]
	if fname == "":
		var short_nm: String = nm.split(" ")[0].to_upper()
		fname = "%s %s" % [short_nm, str(DEFAULT_FINALS.get(f_id, "SUPER SLOP SMASH!"))]
		if fname.length() > 28:
			fname = str(DEFAULT_FINALS.get(f_id, "SUPER SLOP SMASH!"))

	# Apply Quirk physics personality automatically (fun, asymmetric, memorable!)
	var w_mul := 1.0
	var r_mul := 1.0
	var a_mul := 1.0
	var j_mul := 1.0
	var g_mul := 1.0
	var d_mul := 1.0
	var k_mul := 1.0
	var extra_j := 0
	match q_id:
		"glass_rocket": w_mul = 0.84; r_mul = 1.15; d_mul = 1.24; k_mul = 1.12
		"float_queen": g_mul = 0.78; extra_j = 2; a_mul = 1.12
		"wall_god": a_mul = 1.18; r_mul = 1.08
		"heavy_armor": w_mul = 1.14; d_mul = 1.10
		"slippery_luigi": r_mul = 1.06; j_mul = 1.06
		"multi_jump": extra_j = 2
		"tiny_menace": w_mul = 0.88; r_mul = 1.12
		"giant_boss": w_mul = 1.18; d_mul = 1.14; k_mul = 1.12; r_mul = 0.92
		"bounce_king": j_mul = 1.12
		"one_punch": d_mul = 1.16; k_mul = 1.14
		"zen_tank": w_mul = 1.15

	var q_meta: Dictionary = QUIRKS.get(q_id, QUIRKS["bounce_king"])
	return {
		"n": n_id, "s": s_id, "u": u_id, "d": d_id, "f": f_id,
		"q": q_id,
		"q_label": str(q_meta["label"]),
		"q_desc": str(q_meta["desc"]),
		"labels": labels,
		"fname": fname,
		"w_mul": w_mul, "r_mul": r_mul, "a_mul": a_mul, "j_mul": j_mul,
		"g_mul": g_mul, "d_mul": d_mul, "k_mul": k_mul, "extra_j": extra_j,
		"stats": stat_ov,
		"sig": sig,
	}


static func _move_label(mid: String, fallback: String) -> String:
	if DEFAULT_N_LABELS.has(mid):
		return str(DEFAULT_N_LABELS[mid])
	if DEFAULT_S_LABELS.has(mid):
		return str(DEFAULT_S_LABELS[mid])
	if DEFAULT_U_LABELS.has(mid):
		return str(DEFAULT_U_LABELS[mid])
	if DEFAULT_D_LABELS.has(mid):
		return str(DEFAULT_D_LABELS[mid])
	return fallback


static func _arch_defaults(arch_key: String) -> Array:
	match arch_key:
		"spacie": return ["laser", "illusion_dash", "firefox", "shine", "beam", "dodge_god"]
		"plumber": return ["fireball", "cape_flip", "coin_rise", "anvil_slam", "helix", "bounce_king"]
		"swordie": return ["blade_wave", "dancing_blade", "dolphin_slash", "counter", "omnislash", "long_grab"]
		"heavy": return ["magma_orb", "suplex", "whirl_fort", "quake_stomp", "giga", "heavy_armor"]
		"puff": return ["star_vacuum", "shield_pound", "star_cutter", "rest", "meteor", "float_queen"]
		"speedster": return ["falcon_punch", "raptor_boost", "sky_grab", "anvil_slam", "helix", "combo_cancel"]
		"zoner": return ["charge_orb", "homing_missile", "screw_attack", "drop_bomb", "beam", "rapid_reload"]
		"brawler": return ["hadou", "tornado_kick", "shoryuken", "counter", "omnislash", "combo_cancel"]
		"trickster": return ["tjolt", "volt_zip", "volt_warp", "sky_thunder", "singularity", "electric_body"]
		"mage": return ["homing_nova", "arc_flame", "arcane_blink", "black_hole_mini", "singularity", "glass_rocket"]
		"creature": return ["snack_arc", "tongue_pull", "egg_flutter", "anvil_slam", "giga", "multi_jump"]
		_: return ["mystery_toss", "judge_hammer", "spring_pad", "item_conjure", "meteor", "crit_gambler"]
