extends RefCounted
## "Cats of various sizes" (cats_island.gd): 120 unique residents (119 cats +
## 1 skunk in a very convincing cardboard-ear disguise!). Spotting 100 unlocks
## the Gem Container and Cat Adoption Office. Every cat gets an extravagant
## name, a height (house cat to very large building), a coat (palette +
## pattern), an accessory, eyes, proportions, and a signature play reaction.
## roster() is deterministic, and no two residents share a look.

const COUNT := 120
const GOAL := 100
const SKUNK_ID := 104

## Indices 0..99 keep their original size bands so existing saves stay 100%
## compatible; indices 100..119 add 20 extra residents (10 small incl. the
## skunk in disguise, 6 medium, 3 large, 1 huge) so reaching 100 feels breezy!
const NAMES := [
	# --- 40 small (0..39: house cats and chonky house cats)
	"Lady Marmalade Fluffington the Third", "Sir Bartholomew Wobblepaws", "Duchess Pipsqueak von Whiskerton",
	"Baker Noodle McSnoozle", "Baroness Crumpet Featherbean", "Lord Biscuit Tumbleweed", "Princess Pudding Pawsworth",
	"Professor Sprinkles Mewington", "Count Fuzzbottom of Lower Snoot", "Madame Teacup Velvetine",
	"Barista Socks O'Pounce", "Little Lord Tater Tot", "Dame Gumdrop Purrcival", "Librarian Waffles Whiskerbottom",
	"Mister Pickle Fancypants", "Contessa Jellybean Snugglesworth", "Baron Muffin von Fluffenstein",
	"Miss Tinsel Twinkletoes", "Sir Pounce-a-Lot the Brave", "Lady Dumpling Moonwhisker",
	"Grand Vizier Peanut Buttons", "Squire Toffee Nibbleton", "Marquis Pompom de Ronron", "Lady Clementine Snorkelpaw",
	"Viscount Cinnamon Bumblefluff", "The Honourable Mittens Puddlejump", "Archduke Nugget Fiddlesticks",
	"Maestro Fig Purrberry", "Mademoiselle Button Snoozewell", "Sir Wigglesworth Beanbag",
	"Countess Marshmallow Tippytoes", "Lord Pebble Whiskerwick", "Duke Sprout of Snoozington", "Lady Petunia Paddlepaw",
	"Beekeeper Jamtart Fuzzwhistle", "Princess Plum Twirlytail", "Bishop Crouton Mewsley",
	"Lady Kumquat Flufferby", "Earl Gingersnap Tiptoe", "Sir Hiccup Bumbleberry",
	# --- 25 medium (40..64: pony to horse sized)
	"Her Fluffiness Queen Apricot", "Clockmaker Waffleton Thunderpurr", "Lady Nutmeg of the Long Nap",
	"Sir Fluffalot Grumblebelly", "The Magnificent Doctor Custard", "Baroness Taffy Moonbeam",
	"Sommelier Pudding Sprinklewhisk", "Lord Cobblestone Purrington", "Dame Butterscotch Wiggleby",
	"Sir Reginald Fuzzypants the Bold", "Madame Snickerdoodle Tailswish", "Count Pumpernickel Snoozeberry",
	"Lady Honeydew Bellyrub", "Grand Duke Bonbon Whiskerface", "Astronomer Crumble Stretchington",
	"Her Grace Lady Lollipop", "Sir Mortimer Mewmuffin", "Princess Paprika Puffball", "The Venerable Mister Mochi",
	"Lady Gooseberry Snoot", "Sir Pancake Pouncewell", "Dowager Duchess Dimple", "Lord Sugarplum Fidget",
	"Baron Bramble Napsworth", "Botanist Fluffington Fizzwhisker",
	# --- 18 large (65..82: barn to house sized)
	"Sir Hugo Hugely Purrsworth", "Lady Rumbletum the Roomy", "King Cuddlesworth the Vast",
	"Head Chef Bumblepaws", "Her Majesty Mount Marmalade", "Sir Lumpington Loafsworth",
	"Baroness Big Bertha Whiskers", "Lord Thunderbelly Snoozeworth", "Duchess Doorframe Fluffington",
	"Old Uncle Oatmeal the Gigantic", "Sir Barnaby Barnsized", "Lady Haystack Purrmore", "Marquis Mudpie Mammoth",
	"The Great Grumbleloaf", "Princess Pillowfort", "Count Cottage Cheese", "Sir Woolly Wardrobe", "Dame Duvet Dozington",
	# --- 11 huge (83..93: tower sized)
	"Lady Lighthouse Longwhiskers", "Sir Steeple Stretchalot", "Queen Clocktower Cuddlesby",
	"Baron Bellfry Bigpaws", "Grand Duchess Granary", "Lord Windmill Wobblebottom", "Architect Aqueduct Purrkins",
	"Her Highness Haybarn Heavenpaw", "Sir Tollgate Thunderpurr", "Judge Courthouse Fuzz", "Madame Museum Mewsworth",
	# --- 6 colossal (94..99: very large buildings)
	"Emperor Snorbert the Unimaginably Large", "Her Enormity Lady Mountainmuffin", "The Colossal Duke of Fluffshire",
	"Grand Empress Skyscraper Whiskerton", "Lord Cathedral Gumbo the Immense", "Ancient Queen Purrgatha the Tallest",
	# --- 20 bonus residents (100..119): varied professions + 1 skunk in disguise!
	# 10 small (100..109)
	"Postmaster Pipkin Velvetpaw", "Florist Daisy Pitterpat", "Dentist Cheddar Nibbles",
	"Violinist Figaro Purrson", "Monsieur Pepe de la Stripe", "Cartographer Maple Compasswhisk",
	"Pharmacist Chamomile Beanloaf", "Watchmaker Gizmo Tickertail", "Lifeguard Sunny Splishpaw",
	"Tailor Thimble Stitchwhisker",
	# 6 medium (110..115)
	"Pastry Chef Brioche Fluffdough", "Meteorologist Nimbus Cloudpurr", "Accountant Ledger Tabbytax",
	"Plumber Wrenchy Pipewhisker", "Archivist Parchment Booknook", "Chocolatier Truffle Cocoafluff",
	# 3 large (116..118)
	"Lighthouse Keeper Barnacle Beam", "Stationmaster Caboose Whiskertrack", "Orchestra Conductor Crescendo Loaf",
	# 1 huge (119)
	"Chief Astronomer Observatory Purr",
]

## size bands for indices 0..99: [count, min height m, max height m]
## Height = the top of the head (ears) of the standing cat.
const BANDS := [[40, 0.38, 0.95], [25, 1.05, 2.8], [18, 3.2, 7.5], [11, 8.5, 18.0], [6, 22.0, 44.0]]
## extra size bands for indices 100..119: [count, band_id, min height m, max height m]
const EXTRA_BANDS := [[10, 0, 0.42, 0.92], [6, 1, 1.15, 2.65], [3, 2, 3.5, 6.8], [1, 3, 11.8, 11.8]]
const CLIMB_H := 3.0      # cats this tall or taller have solid bodies Wren can climb and ride

const SMALL_REACTS := ["shoulder_hop", "arms_cuddle", "zoomies_circle", "gift_drop"]
const MEDIUM_REACTS := ["bother_friend", "boop_leap", "biscuit_knead", "chase_tail"]
const BIG_REACTS := ["toss_on_back", "purr_quake", "affectionate_nuzzle", "royal_stretch"]

const PATTERNS := ["solid", "tabby", "tuxedo", "calico", "spots", "points", "bicolor", "tortie", "socks", "saddle"]
## [name, base, second, third] coat palettes (soft and readable)
const PALETTES := [
	["ginger", Color("f0a04b"), Color("c9692a"), Color("fff1dc")],
	["cream", Color("f6dfb4"), Color("e0b07a"), Color("ffffff")],
	["charcoal", Color("4a4552"), Color("2e2a36"), Color("f4f1ea")],
	["silver", Color("b9bdc9"), Color("7b8092"), Color("ffffff")],
	["snow", Color("fbf8f2"), Color("d9d2c8"), Color("f0b37a")],
	["chocolate", Color("8a5a3c"), Color("5c3a26"), Color("f3e2c8")],
	["blue", Color("8f9bb8"), Color("616c8c"), Color("eef0f6")],
	["lilac", Color("c8b4d6"), Color("9a85ad"), Color("fbf6ff")],
	["peach", Color("f6c7a4"), Color("e39a72"), Color("fff6ee")],
	["caramel", Color("d69a5c"), Color("9d6331"), Color("fbeedd")],
	["smoke", Color("6d6a78"), Color("46434f"), Color("d8d4e0")],
	["honey", Color("f2c45a"), Color("c88d2c"), Color("fff6d8")],
	["cinnamon", Color("b86b46"), Color("7f4428"), Color("f7dcc8")],
	["fawn", Color("dcc09a"), Color("b39064"), Color("fbf3e6")],
	["midnight", Color("2f2c3a"), Color("1f1d28"), Color("ffd27a")],
	["rose", Color("e8b2b6"), Color("c7848c"), Color("fff4f4")],
	["mint", Color("bfe3cf"), Color("86bfa2"), Color("ffffff")],
	["sky", Color("a9cff0"), Color("6f9fd0"), Color("ffffff")],
	["apricot", Color("f4b67a"), Color("d98048"), Color("4a4552")],
	["sand", Color("e8d2a6"), Color("b89a68"), Color("6d4a34")],
]
const ACCESSORIES := ["bow", "tophat", "crown", "partyhat", "beret", "flower", "collar", "scarf", "bowtie",
	"monocle", "glasses", "wizard", "beanie", "bandana"]
const ACC_COLORS := [Color("e8434f"), Color("4fa3ff"), Color("ffcf26"), Color("8b5cf6"), Color("2fbf71"),
	Color("ff8ac4"), Color("ff8c2a"), Color("1fc7c7")]
const EYES := [Color("6fc23c"), Color("f2b51c"), Color("3d9bf0"), Color("e87d2a"), Color("2fb5a0"), Color("9b6be0")]


static func band_of(i: int) -> int:
	var n := 0
	for b in BANDS.size():
		n += int(BANDS[b][0])
		if i < n:
			return b
	var ex := i - n
	for eb in EXTRA_BANDS:
		if ex < int(eb[0]):
			return int(eb[1])
		ex -= int(eb[0])
	return BANDS.size() - 1


static func height_of(i: int) -> float:
	if i == SKUNK_ID:
		return 0.58
	var start := 0
	for b in BANDS.size():
		var c: int = BANDS[b][0]
		if i < start + c:
			var k := float(i - start) / maxf(1.0, float(c - 1))
			# log spread inside the band: more small ones than big ones
			return exp(lerpf(log(float(BANDS[b][1])), log(float(BANDS[b][2])), k))
		start += c
	for eb in EXTRA_BANDS:
		var c2: int = int(eb[0])
		if i < start + c2:
			var k2 := 0.5 if c2 <= 1 else float(i - start) / float(c2 - 1)
			return exp(lerpf(log(float(eb[2])), log(float(eb[3])), k2))
		start += c2
	return 1.0


static func react_of(i: int, band: int) -> String:
	if i == SKUNK_ID:
		return "skunk_puff"
	if band == 0:
		return SMALL_REACTS[i % SMALL_REACTS.size()]
	if band == 1:
		return MEDIUM_REACTS[i % MEDIUM_REACTS.size()]
	return BIG_REACTS[i % BIG_REACTS.size()]


## -> Array of Dictionary, one per resident (index = id).
static func roster() -> Array:
	var out: Array = []
	var used := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 777001
	for i in COUNT:
		var d := {}
		d["id"] = i
		d["name"] = NAMES[i]
		d["h"] = height_of(i)
		d["band"] = band_of(i)
		d["is_skunk"] = (i == SKUNK_ID)
		d["react"] = react_of(i, int(d["band"]))
		# coat + accessory: a unique combination for every resident
		if i == SKUNK_ID:
			d["pattern"] = "skunk"
			d["palette"] = "skunk_noir"
			d["coat"] = [Color("1e1c26"), Color("121018"), Color("fbfbf8")]
			d["acc"] = "cardboard_ears"
			d["acc_col"] = Color("d8a96a")
			d["eye"] = Color("2b2333")
			d["chonk"] = 1.28
			d["leg"] = 0.82
			d["ear"] = 0.72
			d["fluff"] = 2.15
		else:
			var pat := i % PATTERNS.size()
			var pal := (i * 7 + i / 10) % PALETTES.size()
			var acc := (i * 5 + i / 14) % ACCESSORIES.size()
			var key := "%d|%d|%d" % [pat, pal, acc]
			while used.has(key):
				acc = (acc + 1) % ACCESSORIES.size()
				if acc == (i * 5 + i / 14) % ACCESSORIES.size():
					pal = (pal + 1) % PALETTES.size()
				key = "%d|%d|%d" % [pat, pal, acc]
			used[key] = true
			d["pattern"] = PATTERNS[pat]
			d["palette"] = PALETTES[pal][0]
			d["coat"] = [PALETTES[pal][1], PALETTES[pal][2], PALETTES[pal][3]]
			d["acc"] = ACCESSORIES[acc]
			d["acc_col"] = ACC_COLORS[(i * 3 + 1) % ACC_COLORS.size()]
			d["eye"] = EYES[(i * 5 + 2) % EYES.size()]
			d["chonk"] = rng.randf_range(0.9, 1.35) if i % 4 != 1 else rng.randf_range(1.35, 1.6)
			d["leg"] = rng.randf_range(0.8, 1.2)
			d["ear"] = rng.randf_range(0.85, 1.25)
			d["fluff"] = rng.randf_range(0.8, 1.5)
		d["seed"] = 1000 + i * 37
		# behaviour: shy small ones dart and hide; some medium / big ones bat Wren
		var h: float = d["h"]
		d["shy"] = (not bool(d["is_skunk"])) and h < 1.2 and i % 3 != 2
		d["batter"] = (not bool(d["is_skunk"])) and h >= 0.8 and h <= 14.0 and (i % 4 == 3 or i % 7 == 0)
		d["climb"] = h >= CLIMB_H
		out.append(d)
	return out


## Look signature for the uniqueness check.
static func look_key(d: Dictionary) -> String:
	return "%s|%s|%s" % [d["pattern"], d["palette"], d["acc"]]
