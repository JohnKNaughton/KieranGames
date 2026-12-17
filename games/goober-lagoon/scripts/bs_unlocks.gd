extends RefCounted
## BIOSLOP: THE SLOP LAB unlock catalog (META). Pure data + helpers; the profile lives in bs_meta.gd.
##   const Unlocks = preload("res://scripts/bs_unlocks.gd")
##   Unlocks.ITEMS          Array of {id, cat, name, cost, req: [ids], need: {}, blurb, tier, col}
##   Unlocks.CATS           [[cat, "LABEL"], ...] in Lab column order
##   Unlocks.get_item(id) -> Dictionary ({} when unknown)
##   Unlocks.in_cat(cat) -> Array of items (catalog order)
##   Unlocks.SNACK_PACKS    the snack-pack ids (UPGRADES tags snacks with `unlock: "<pack id>"`)
##   Unlocks.HERO_IDS       {unlock id: roster hero id} for the secret heroes
## `req`  = other unlock ids that must be OWNED first.
## `need` = profile conditions: {"clears": n} (game clears), {"feat": id} (a feat done),
##          {"m1_clears": n}, {"true_clears": n}, {"owned": n} (any n unlocks owned).
## cost 0 + a `need` = a free gift the moment the condition is met (the Lab shows "GIFT!").
## Item `data` per category:
##   snack:   (none) the pack id itself is what snacks reference
##   draft:   {"cards": +n} {"rerolls": +n} {"start": "common"|"rare"} {"luck_rare": f} {"luck_sloppy": f} {"double_first": true}
##   loadout: {"weapon": id} | {"bombs": n} | {"heart": n} | {"ride": kind}
##   hero:    {"hero": roster id}
##   mutator: {"mut": mutator id}  (see bs_mutators.gd MUTATORS)

const CATS := [["snack", "SNACKS"], ["draft", "DRAFT"], ["loadout", "LOADOUTS"], ["hero", "HEROES"], ["mutator", "MUTATORS"]]

const CAT_COL := {"snack": Color("ff9f3a"), "draft": Color("4fd2ff"), "loadout": Color("ff5a7a"), "hero": Color("ffd23f"), "mutator": Color("c77dff")}

const ITEMS := [
	# ------------------------------------------------------------ SNACK PACKS (new Power Snacks in the draft pool)
	{"id": "snacks_pantry", "cat": "snack", "tier": 1, "cost": 40, "req": [], "name": "Pantry Raid",
		"blurb": "Six more Power Snacks join the draft. Someone left the lab fridge open."},
	{"id": "snacks_bouncy", "cat": "snack", "tier": 1, "cost": 60, "req": ["snacks_pantry"], "name": "Bouncy Bites",
		"blurb": "Bullets that bounce, split and boomerang. Ricochet responsibly."},
	{"id": "snacks_spicy", "cat": "snack", "tier": 2, "cost": 70, "req": ["snacks_pantry"], "name": "The Spicy Shelf",
		"blurb": "Big power, silly price. Trade-off snacks for brave tummies."},
	{"id": "snacks_buddy", "cat": "snack", "tier": 2, "cost": 80, "req": ["snacks_pantry"], "name": "Buddy Buffet",
		"blurb": "Co-op snacks: high-fives heal, huddles hit harder, tethers zap."},
	{"id": "snacks_drive", "cat": "snack", "tier": 2, "cost": 90, "req": ["snacks_pantry"], "name": "Drive-Thru Menu",
		"blurb": "Ride and grenade snacks. Your tank deserves a treat too."},
	{"id": "snacks_boom", "cat": "snack", "tier": 3, "cost": 130, "req": ["snacks_bouncy"], "name": "Kaboom Kitchen",
		"blurb": "Explosive rounds, goo puddles, chain reactions. Bring earmuffs."},
	{"id": "snacks_chaos", "cat": "snack", "tier": 3, "cost": 160, "req": ["snacks_spicy"], "name": "Chaos Cereal",
		"blurb": "Part of a balanced breakfast of total mayhem."},
	{"id": "snacks_fusion", "cat": "snack", "tier": 3, "cost": 220, "req": ["snacks_boom", "snacks_buddy"], "name": "Fusion Fondue",
		"blurb": "FUSION snacks appear when you own their ingredients. Dip responsibly."},
	{"id": "snacks_sloppy1", "cat": "snack", "tier": 4, "cost": 260, "req": ["snacks_chaos"], "name": "Sloppy Seconds",
		"blurb": "The first wild SLOPPY snacks. They are a little bit illegal."},
	{"id": "snacks_sloppy2", "cat": "snack", "tier": 4, "cost": 420, "req": ["snacks_sloppy1"], "need": {"clears": 1}, "name": "Sloppy Thirds",
		"blurb": "Even sloppier SLOPPIES. The lab interns refuse to touch them."},
	{"id": "snacks_forbidden", "cat": "snack", "tier": 5, "cost": 650, "req": ["snacks_sloppy2", "snacks_fusion"], "need": {"clears": 3}, "name": "The Forbidden Fridge",
		"blurb": "Do not open. (You opened it.) The most ridiculous snacks in the galaxy."},

	# ------------------------------------------------------------ DRAFT upgrades
	{"id": "draft_reroll", "cat": "draft", "tier": 1, "cost": 50, "req": [], "name": "Mulligan Mints",
		"blurb": "One REROLL per draft. Don't like the menu? Ask the chef again.", "data": {"rerolls": 1}},
	{"id": "draft_start", "cat": "draft", "tier": 1, "cost": 70, "req": [], "name": "Lunchbox",
		"blurb": "Every run starts with a free random common snack.", "data": {"start": "common"}},
	{"id": "draft_4th", "cat": "draft", "tier": 2, "cost": 100, "req": ["draft_reroll"], "name": "Extra Plate",
		"blurb": "Drafts show a 4th card.", "data": {"cards": 1}},
	{"id": "draft_luck", "cat": "draft", "tier": 2, "cost": 120, "req": ["draft_start"], "name": "Lucky Ladle",
		"blurb": "Rare snacks show up a lot more often.", "data": {"luck_rare": 0.15}},
	{"id": "draft_reroll2", "cat": "draft", "tier": 3, "cost": 160, "req": ["draft_4th"], "name": "Double Mulligan",
		"blurb": "A second reroll per draft. Picky eaters rejoice.", "data": {"rerolls": 1}},
	{"id": "draft_bento", "cat": "draft", "tier": 3, "cost": 220, "req": ["draft_luck"], "name": "Bento Box",
		"blurb": "The free starting snack is a RARE one.", "data": {"start": "rare"}},
	{"id": "draft_golden", "cat": "draft", "tier": 4, "cost": 300, "req": ["draft_bento"], "need": {"clears": 1}, "name": "Golden Ladle",
		"blurb": "SLOPPY snacks appear far more often.", "data": {"luck_sloppy": 0.12}},
	{"id": "draft_double", "cat": "draft", "tier": 4, "cost": 340, "req": ["draft_reroll2"], "name": "Double Dip",
		"blurb": "The very first draft of a run is a DOUBLE SNACK round.", "data": {"double_first": true}},
	{"id": "draft_5th", "cat": "draft", "tier": 5, "cost": 480, "req": ["draft_double", "draft_golden"], "name": "All-You-Can-Eat",
		"blurb": "Drafts show a 5th card. The buffet never closes.", "data": {"cards": 1}},

	# ------------------------------------------------------------ STARTING LOADOUTS (toggled at run start)
	{"id": "load_bombs", "cat": "loadout", "tier": 1, "cost": 40, "req": [], "name": "Pocket Goo",
		"blurb": "Start every mission with 5 extra goo grenades.", "data": {"bombs": 5}},
	{"id": "load_heavy", "cat": "loadout", "tier": 1, "cost": 60, "req": [], "name": "Heavy Breakfast",
		"blurb": "Start every mission holding the Heavy Slopper (H).", "data": {"weapon": "heavy"}},
	{"id": "load_heart", "cat": "loadout", "tier": 2, "cost": 90, "req": ["load_bombs"], "name": "Spare Heart",
		"blurb": "+1 heart on EASY, +1 life on ARCADE.", "data": {"heart": 1}},
	{"id": "load_spread", "cat": "loadout", "tier": 2, "cost": 110, "req": ["load_heavy"], "name": "Scatter Start",
		"blurb": "Start every mission with the Scatter Blaster (S).", "data": {"weapon": "spread"}},
	{"id": "load_flame", "cat": "loadout", "tier": 2, "cost": 110, "req": ["load_heavy"], "name": "Hot Start",
		"blurb": "Start every mission with the Flame Squirter (F).", "data": {"weapon": "flame"}},
	{"id": "load_laser", "cat": "loadout", "tier": 3, "cost": 150, "req": ["load_spread"], "name": "Noodle Start",
		"blurb": "Start every mission with the Laser Noodle (L).", "data": {"weapon": "laser"}},
	{"id": "load_rocket", "cat": "loadout", "tier": 3, "cost": 170, "req": ["load_flame"], "name": "Rocket Start",
		"blurb": "Start every mission with Rocket Pals (R).", "data": {"weapon": "rocket"}},
	{"id": "load_camel", "cat": "loadout", "tier": 3, "cost": 200, "req": ["load_heart"], "name": "Camel Call-In",
		"blurb": "A Slop Camel waits at the start of every mission. Honk honk.", "data": {"ride": "slop_camel"}},
	{"id": "load_tank", "cat": "loadout", "tier": 4, "cost": 360, "req": ["load_camel"], "need": {"clears": 1}, "name": "Tank Call-In",
		"blurb": "A Slop Tank is parked at the start of every dry mission.", "data": {"ride": "slop_tank"}},

	# ------------------------------------------------------------ SECRET HEROES (the lobby hides them until owned)
	{"id": "hero_rudder", "cat": "hero", "tier": 2, "cost": 120, "req": [], "name": "Old Rudder",
		"blurb": "Goober Lagoon's talking seal-boat figurehead. Waddles into battle. Smells of varnish.", "data": {"hero": "rudder"}},
	{"id": "hero_intern", "cat": "hero", "tier": 2, "cost": 0, "req": [], "need": {"feat": "intern_affairs"}, "name": "The Golden Intern",
		"blurb": "Free every intern in one mission and this one shows up, glowing with gratitude.", "data": {"hero": "golden_intern"}},
	{"id": "hero_baron", "cat": "hero", "tier": 4, "cost": 300, "req": [], "need": {"m1_clears": 5}, "name": "The Slop Baron",
		"blurb": "Beat him five times and he asks to join. He brought his own moustache wax.", "data": {"hero": "slop_baron"}},
	{"id": "hero_slopling", "cat": "hero", "tier": 5, "cost": 0, "req": [], "need": {"true_clears": 1}, "name": "Slopling",
		"blurb": "What was left after the TRUE FINALE. It just wants a hug. And to shoot things.", "data": {"hero": "slopling"}},

	# ------------------------------------------------------------ PARTY MUTATORS (toggled at run start, combinable)
	{"id": "mut_bighead", "cat": "mutator", "tier": 1, "cost": 40, "req": [], "name": "Big Head Mode",
		"blurb": "Huge heads for everyone. Brains not included.", "data": {"mut": "bighead"}},
	{"id": "mut_confetti", "cat": "mutator", "tier": 1, "cost": 40, "req": [], "name": "Confetti Overload",
		"blurb": "Every pop is a party. Every jump is a party. Everything is a party.", "data": {"mut": "confetti"}},
	{"id": "mut_bonk", "cat": "mutator", "tier": 1, "cost": 60, "req": [], "name": "Friendly Bonk",
		"blurb": "Land on a buddy's head for a mega bounce. Rude but effective.", "data": {"mut": "bonk"}},
	{"id": "mut_tiny", "cat": "mutator", "tier": 2, "cost": 70, "req": ["mut_bighead"], "name": "Teeny Squad",
		"blurb": "Heroes shrink to pocket size. Same hitbox, way more adorable.", "data": {"mut": "tiny"}},
	{"id": "mut_moon", "cat": "mutator", "tier": 2, "cost": 80, "req": [], "name": "Moon Gravity Everywhere",
		"blurb": "Floaty jumps in every mission. Water stays wet.", "data": {"mut": "moon"}},
	{"id": "mut_turbo", "cat": "mutator", "tier": 2, "cost": 90, "req": [], "name": "Turbo",
		"blurb": "The whole game runs at 1.3x speed. Coffee for everyone.", "data": {"mut": "turbo"}},
	{"id": "mut_pea", "cat": "mutator", "tier": 2, "cost": 0, "req": [], "need": {"feat": "pea_brain"}, "name": "Pea Shooter Purist",
		"blurb": "No letter guns. Pea Shooters hit twice as hard. Bonus jars for purists.", "data": {"mut": "pea"}},
	{"id": "mut_pinata", "cat": "mutator", "tier": 2, "cost": 110, "req": ["mut_confetti"], "name": "Pinata Party",
		"blurb": "Foes sometimes burst into goodies when popped.", "data": {"mut": "pinata"}},
	{"id": "mut_balloon", "cat": "mutator", "tier": 3, "cost": 120, "req": ["mut_moon"], "name": "Balloon World",
		"blurb": "Walking foes drift up on balloons. Pop! Splat.", "data": {"mut": "balloon"}},
	{"id": "mut_explode", "cat": "mutator", "tier": 3, "cost": 140, "req": ["mut_confetti"], "name": "Everything Explodes",
		"blurb": "Every popped foe goes KABOOM and hurts its friends.", "data": {"mut": "explode"}},
	{"id": "mut_rain", "cat": "mutator", "tier": 3, "cost": 160, "req": ["mut_explode"], "name": "Slop Rain",
		"blurb": "It's raining slop! Little blobs drop from the sky. Bring an umbrella. Or a Heavy Slopper.", "data": {"mut": "rain"}},
	{"id": "mut_shuffle", "cat": "mutator", "tier": 4, "cost": 300, "req": ["mut_turbo", "mut_rain"], "name": "Mutator Roulette",
		"blurb": "Every mission switches on one more random mutator. Good luck!", "data": {"mut": "shuffle"}},
]

const SNACK_PACKS := ["snacks_pantry", "snacks_bouncy", "snacks_spicy", "snacks_buddy", "snacks_drive", "snacks_boom",
	"snacks_chaos", "snacks_fusion", "snacks_sloppy1", "snacks_sloppy2", "snacks_forbidden"]

const HERO_IDS := {"hero_rudder": "rudder", "hero_intern": "golden_intern", "hero_baron": "slop_baron", "hero_slopling": "slopling"}

static var _by_id: Dictionary = {}


static func get_item(id: String) -> Dictionary:
	if _by_id.is_empty():
		for it in ITEMS:
			_by_id[str(it["id"])] = it
	return _by_id.get(id, {})


static func ids() -> Array:
	var out: Array = []
	for it in ITEMS:
		out.append(str(it["id"]))
	return out


static func in_cat(cat: String) -> Array:
	var out: Array = []
	for it in ITEMS:
		if str(it["cat"]) == cat:
			out.append(it)
	return out


static func cat_label(cat: String) -> String:
	for c in CATS:
		if str(c[0]) == cat:
			return str(c[1])
	return cat.to_upper()


static func data(id: String) -> Dictionary:
	var it := get_item(id)
	return it.get("data", {}) if it.get("data", {}) is Dictionary else {}


## The unlock id that reveals a roster hero ("" when the hero isn't secret).
static func unlock_for_hero(hero_id: String) -> String:
	for k in HERO_IDS:
		if str(HERO_IDS[k]) == hero_id:
			return str(k)
	return ""


## Human text for an item's `need` (empty when none), e.g. "Beat the game 1 time".
static func need_text(need: Dictionary) -> String:
	var parts: Array = []
	if need.has("clears"):
		var n := int(need["clears"])
		parts.append("Beat the game %d time%s" % [n, "" if n == 1 else "s"])
	if need.has("m1_clears"):
		parts.append("Beat Mission 1 x%d" % int(need["m1_clears"]))
	if need.has("true_clears"):
		parts.append("Beat the TRUE FINALE")
	if need.has("owned"):
		parts.append("Own %d unlocks" % int(need["owned"]))
	if need.has("feat"):
		var F = load("res://scripts/bs_feats.gd")
		var f: Dictionary = F.get_feat(str(need["feat"])) if F != null else {}
		parts.append("Feat: %s" % str(f.get("name", need["feat"])))
	return ", ".join(parts)
