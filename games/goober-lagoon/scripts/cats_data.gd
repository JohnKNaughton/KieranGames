extends RefCounted
## "Cats of various sizes" (cats_island.gd): the 100 cats. Every cat gets an
## original extravagant name, a height (house cat to very large building), a
## coat (palette + pattern), an accessory, eyes and body proportions. roster()
## is deterministic, and no two cats share a look (cats_steps.gd checks it).

const COUNT := 100

## Ordered small -> colossal: the size bands below follow this order.
const NAMES := [
	# --- 40 small (house cats and chonky house cats)
	"Lady Marmalade Fluffington the Third", "Sir Bartholomew Wobblepaws", "Duchess Pipsqueak von Whiskerton",
	"Captain Noodle McSnoozle", "Baroness Crumpet Featherbean", "Lord Biscuit Tumbleweed", "Princess Pudding Pawsworth",
	"Professor Sprinkles Mewington", "Count Fuzzbottom of Lower Snoot", "Madame Teacup Velvetine",
	"Admiral Socks O'Pounce", "Little Lord Tater Tot", "Dame Gumdrop Purrcival", "Sergeant Waffles Whiskerbottom",
	"Mister Pickle Fancypants", "Contessa Jellybean Snugglesworth", "Baron Muffin von Fluffenstein",
	"Miss Tinsel Twinkletoes", "Sir Pounce-a-Lot the Brave", "Lady Dumpling Moonwhisker",
	"Grand Vizier Peanut Buttons", "Squire Toffee Nibbleton", "Marquis Pompom de Ronron", "Lady Clementine Snorkelpaw",
	"Viscount Cinnamon Bumblefluff", "The Honourable Mittens Puddlejump", "Archduke Nugget Fiddlesticks",
	"Maestro Fig Purrberry", "Mademoiselle Button Snoozewell", "Sir Wigglesworth Beanbag",
	"Countess Marshmallow Tippytoes", "Lord Pebble Whiskerwick", "Duke Sprout of Snoozington", "Lady Petunia Paddlepaw",
	"General Jamtart Fuzzwhistle", "Princess Plum Twirlytail", "Bishop Crouton Mewsley",
	"Lady Kumquat Flufferby", "Earl Gingersnap Tiptoe", "Sir Hiccup Bumbleberry",
	# --- 25 medium (pony to horse sized)
	"Her Fluffiness Queen Apricot", "Colonel Waffleton Thunderpurr", "Lady Nutmeg of the Long Nap",
	"Sir Fluffalot Grumblebelly", "The Magnificent Doctor Custard", "Baroness Taffy Moonbeam",
	"Commodore Pudding Sprinklewhisk", "Lord Cobblestone Purrington", "Dame Butterscotch Wiggleby",
	"Sir Reginald Fuzzypants the Bold", "Madame Snickerdoodle Tailswish", "Count Pumpernickel Snoozeberry",
	"Lady Honeydew Bellyrub", "Grand Duke Bonbon Whiskerface", "Captain Crumble Stretchington",
	"Her Grace Lady Lollipop", "Sir Mortimer Mewmuffin", "Princess Paprika Puffball", "The Venerable Mister Mochi",
	"Lady Gooseberry Snoot", "Sir Pancake Pouncewell", "Dowager Duchess Dimple", "Lord Sugarplum Fidget",
	"Baron Bramble Napsworth", "Admiral Fluffington Fizzwhisker",
	# --- 18 large (barn to house sized)
	"Sir Hugo Hugely Purrsworth", "Lady Rumbletum the Roomy", "King Cuddlesworth the Vast",
	"Grand Marshal Bumblepaws", "Her Majesty Mount Marmalade", "Sir Lumpington Loafsworth",
	"Baroness Big Bertha Whiskers", "Lord Thunderbelly Snoozeworth", "Duchess Doorframe Fluffington",
	"Old Uncle Oatmeal the Gigantic", "Sir Barnaby Barnsized", "Lady Haystack Purrmore", "Marquis Mudpie Mammoth",
	"The Great Grumbleloaf", "Princess Pillowfort", "Count Cottage Cheese", "Sir Woolly Wardrobe", "Dame Duvet Dozington",
	# --- 11 huge (tower sized)
	"Lady Lighthouse Longwhiskers", "Sir Steeple Stretchalot", "Queen Clocktower Cuddlesby",
	"Baron Bellfry Bigpaws", "Grand Duchess Granary", "Lord Windmill Wobblebottom", "Admiral Aqueduct Purrkins",
	"Her Highness Haybarn Heavenpaw", "Sir Tollgate Thunderpurr", "Captain Courthouse Fuzz", "Madame Museum Mewsworth",
	# --- 6 colossal (very large buildings)
	"Emperor Snorbert the Unimaginably Large", "Her Enormity Lady Mountainmuffin", "The Colossal Duke of Fluffshire",
	"Grand Empress Skyscraper Whiskerton", "Lord Cathedral Gumbo the Immense", "Ancient Queen Purrgatha the Tallest",
]

## size bands in NAMES order: [count, min height m, max height m]
## Height = the top of the head (ears) of the standing cat.
const BANDS := [[40, 0.38, 0.95], [25, 1.05, 2.8], [18, 3.2, 7.5], [11, 8.5, 18.0], [6, 22.0, 44.0]]
const CLIMB_H := 3.0      # cats this tall or taller have solid bodies Wren can climb and ride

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
	return BANDS.size() - 1


static func height_of(i: int) -> float:
	var start := 0
	for b in BANDS.size():
		var c: int = BANDS[b][0]
		if i < start + c:
			var k := float(i - start) / maxf(1.0, float(c - 1))
			# log spread inside the band: more small ones than big ones
			return exp(lerpf(log(float(BANDS[b][1])), log(float(BANDS[b][2])), k))
		start += c
	return 1.0


## -> Array of Dictionary, one per cat (index = cat id).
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
		# coat + accessory: a unique combination for every cat
		var pat := i % PATTERNS.size()
		var pal := (i * 7 + i / 10) % PALETTES.size()
		var acc := (i * 5 + i / 14) % ACCESSORIES.size()
		var key := "%d|%d|%d" % [pat, pal, acc]
		while used.has(key):
			acc = (acc + 1) % ACCESSORIES.size()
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
		d["shy"] = h < 1.2 and i % 3 != 2
		d["batter"] = h >= 0.8 and h <= 14.0 and (i % 4 == 3 or i % 7 == 0)
		d["climb"] = h >= CLIMB_H
		out.append(d)
	return out


## Look signature for the uniqueness check.
static func look_key(d: Dictionary) -> String:
	return "%s|%s|%s" % [d["pattern"], d["palette"], d["acc"]]
