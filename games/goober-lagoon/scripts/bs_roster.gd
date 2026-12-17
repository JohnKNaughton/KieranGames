extends RefCounted
## BIOSLOP hero roster (HEROES agent). Picks are cosmetic: every hero plays
## the same. Models come from bs_heroes.gd build(id, slot_colour).
##
## Entry keys:
##   id, name, blurb          lobby text (blurbs are quirky lines, fine to tweak)
##   group                    "squad" (original Slop Squad) | "veggie" | "cameo"
##   main, accent             the hero's two signature colours (icons, HUD)
##   tint                     where the slot colour shows on the model (lobby hint)
##   voice                    hints for AUDIO's hero-select bark (hero_<id>):
##                            pitch (1.0 = normal adult), style word, gibberish
##                            syllables the announcer / hero yelp can lean on
##   height                   model height in metres (hitbox stays the player's)

const ROSTER := [
	{"id": "brassie", "name": "Brassie Bolt", "group": "squad",
		"blurb": "A deep-sea diver in a helmet so big it has its own weather.",
		"main": Color("c9973a"), "accent": Color("5d7d8f"), "tint": "collar and belt",
		"voice": {"pitch": 0.75, "style": "booming, echoey (talks from inside a fishbowl of brass)", "syl": ["bloop", "glub", "HOO"]},
		"height": 1.75},
	{"id": "granny", "name": "Granny Gigawatt", "group": "squad",
		"blurb": "Ninety-one years young. Her cane runs on lightning and spite.",
		"main": Color("f4f1ea"), "accent": Color("8a5ad0"), "tint": "shawl",
		"voice": {"pitch": 1.25, "style": "crackly, cackling, sharp", "syl": ["heh", "zzap", "whippersnap"]},
		"height": 1.6},
	{"id": "zip", "name": "Zip", "group": "squad",
		"blurb": "Built a jetpack out of a leaf blower. Has not landed since Tuesday.",
		"main": Color("f2862a"), "accent": Color("9aa4b4"), "tint": "jacket",
		"voice": {"pitch": 1.55, "style": "squeaky, hyper, talks too fast", "syl": ["zoom", "yip", "wheee"]},
		"height": 1.6},
	{"id": "nines", "name": "Butler-9", "group": "squad",
		"blurb": "A robot butler. Will blast your slop and then offer you a biscuit.",
		"main": Color("2a2c3a"), "accent": Color("c8d2dc"), "tint": "bowtie and cuffs",
		"voice": {"pitch": 0.9, "style": "polite, posh, slightly robotic", "syl": ["indeed", "beep", "quite"]},
		"height": 1.85},
	{"id": "blorb", "name": "Blorb", "group": "squad",
		"blurb": "Used to be slop. Read one self-help book. Now fights for good.",
		"main": Color("7ed957"), "accent": Color("b48ce8"), "tint": "collar ring",
		"voice": {"pitch": 1.1, "style": "gloopy, gurgly, sweet", "syl": ["blorb", "blub", "glorp"]},
		"height": 1.55},
	{"id": "moonpie", "name": "Captain Moonpie", "group": "squad",
		"blurb": "Flew to the moon in 1957. Still waiting for someone to ask about it.",
		"main": Color("f4f1ea"), "accent": Color("e0453a"), "tint": "suit stripes",
		"voice": {"pitch": 0.85, "style": "square-jawed radio hero, crackly mic", "syl": ["roger", "ho-ho", "BLASTOFF"]},
		"height": 1.75},
	{"id": "sprout", "name": "Sprout", "group": "veggie",
		"blurb": "A carrot from Veggie Island. Very brave. Now extremely crunchy.",
		"main": Color("f2862a"), "accent": Color("4fa83d"), "tint": "headband",
		"voice": {"pitch": 1.4, "style": "earnest little hero", "syl": ["hup", "crunch", "yah"]},
		"height": 1.6},
	{"id": "broc", "name": "Sgt. Broccoli", "group": "veggie",
		"blurb": "Drill sergeant. Hates slop. Loves cheese sauce. Do not ask why.",
		"main": Color("3f8f3a"), "accent": Color("a6d46e"), "tint": "beret",
		"voice": {"pitch": 0.7, "style": "barking drill sergeant", "syl": ["HUP", "TEN-HUT", "move"]},
		"height": 1.6},
	{"id": "wren", "name": "Wren", "group": "cameo",
		"blurb": "On loan from Goober Lagoon. Thought this was a sailing trip.",
		"main": Color("2aa198"), "accent": Color("9a3f1c"), "tint": "scarf",
		"voice": {"pitch": 1.3, "style": "bright, determined", "syl": ["hyah", "hup", "okay"]},
		"height": 1.6},
	{"id": "momo", "name": "Momo", "group": "cameo",
		"blurb": "A Monkeyshine monkey. Signed up because someone said bananas.",
		"main": Color("a8774a"), "accent": Color("fbe8cc"), "tint": "fez",
		"voice": {"pitch": 1.45, "style": "chattery monkey", "syl": ["ook", "eek", "hoo-hoo"]},
		"height": 1.45},
	{"id": "pip", "name": "Pip", "group": "cameo",
		"blurb": "A tiny penguin in a big hurry. Waddles at full speed, shoots at full speed.",
		"main": Color("2b2f45"), "accent": Color("ffa53a"), "tint": "scarf",
		"voice": {"pitch": 1.7, "style": "tiny, peepy, fierce", "syl": ["peep", "wark", "pip!"]},
		"height": 1.4},
]

## Slot colours (contract): P1..P4.
const SLOT_COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]


static func count() -> int:
	return ROSTER.size()


static func ids() -> Array:
	var out: Array = []
	for e in ROSTER:
		out.append(e["id"])
	return out


static func entry(i: int) -> Dictionary:
	return ROSTER[posmod(i, ROSTER.size())]


static func index_of(id: String) -> int:
	for i in ROSTER.size():
		if ROSTER[i]["id"] == id:
			return i
	return 0


static func by_id(id: String) -> Dictionary:
	return ROSTER[index_of(id)]


static func name_of(id: String) -> String:
	return str(by_id(id)["name"])
