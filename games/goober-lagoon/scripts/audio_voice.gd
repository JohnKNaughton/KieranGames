extends RefCounted
## Babble-voice synthesizer (Animal Crossing / Wind Waker style), used by Sfx.
## Pure functions + local state only, so it is safe to call from worker threads.
##
## A voice "profile" is a Dictionary of synth knobs. profile_for(speaker) maps a
## speaker name to one (hand-tuned table first, then a deterministic hash of the
## name). build_bank(profile) renders a few short syllables + a greeting emote.

const SR := 22050

## vowel -> [F1, F2, F3] (Hz) for a neutral adult voice; scaled by profile "form".
const VOWELS := {
	"a": [780.0, 1250.0, 2550.0], "e": [520.0, 1850.0, 2600.0], "i": [320.0, 2250.0, 2950.0],
	"o": [520.0, 900.0, 2450.0], "u": [340.0, 780.0, 2300.0], "m": [260.0, 1050.0, 2300.0],
	"y": [420.0, 1500.0, 2500.0],
}

## Knobs (all optional, see _base()):
##  f0 base pitch Hz | wave "saw" "square" "tri" "pulse" | form formant scale (bigger = smaller head)
##  len syllable seconds | jit pitch spread (semitones) at play time | vowels string
##  breath noise mix | creak engine-putter amount | squawk harsh-bird amount | nasal
##  vib vibrato depth (ratio) | vrate Hz | contour "hop" "up" "down" "flat" "sing"
##  cons onset consonant amount | sub sub-octave amount | greet emote type | vol dB
const CAST := {
	"Wren": {"f0": 330.0, "wave": "tri", "form": 1.18, "len": 0.072, "jit": 3.5, "vowels": "aeioa", "breath": 0.08, "contour": "hop", "cons": 0.45, "greet": "hey"},
	"Rook": {"f0": 205.0, "wave": "saw", "form": 1.02, "len": 0.08, "jit": 2.5, "vowels": "aeou", "breath": 0.05, "contour": "down", "cons": 0.5, "greet": "oh"},
	"Old Rudder": {"f0": 78.0, "wave": "pulse", "form": 0.78, "len": 0.115, "jit": 1.5, "vowels": "oau", "breath": 0.1, "creak": 0.85, "contour": "down", "cons": 0.6, "sub": 0.35, "greet": "putter", "vol": 2.5},
	"Squall": {"f0": 560.0, "wave": "saw", "form": 1.35, "len": 0.065, "jit": 4.5, "vowels": "aea", "breath": 0.18, "squawk": 0.75, "contour": "down", "cons": 0.7, "greet": "squawk"},
	"Oona": {"f0": 255.0, "wave": "tri", "form": 1.08, "len": 0.1, "jit": 2.0, "vowels": "oeau", "breath": 0.14, "vib": 0.035, "vrate": 6.5, "contour": "hop", "cons": 0.35, "greet": "oh"},
	"Mama Kettle": {"f0": 235.0, "wave": "saw", "form": 1.05, "len": 0.085, "jit": 3.0, "vowels": "oae", "breath": 0.08, "contour": "hop", "cons": 0.4, "greet": "oh"},
	"Marlo": {"f0": 135.0, "wave": "saw", "form": 0.92, "len": 0.09, "jit": 2.5, "vowels": "aoe", "breath": 0.06, "contour": "hop", "cons": 0.5, "greet": "hey"},
	"Gus": {"f0": 112.0, "wave": "saw", "form": 0.88, "len": 0.1, "jit": 2.0, "vowels": "oua", "breath": 0.1, "creak": 0.2, "contour": "down", "cons": 0.45, "greet": "grunt"},
	"Farmer Oats": {"f0": 118.0, "wave": "saw", "form": 0.9, "len": 0.105, "jit": 2.2, "vowels": "aou", "breath": 0.1, "vib": 0.02, "contour": "down", "cons": 0.4, "greet": "hm"},
	"Colonel Canter": {"f0": 125.0, "wave": "square", "form": 0.9, "len": 0.08, "jit": 3.0, "vowels": "aoe", "breath": 0.05, "contour": "down", "cons": 0.75, "greet": "grunt"},
	"Barnaby": {"f0": 140.0, "wave": "saw", "form": 0.95, "len": 0.075, "jit": 1.0, "vowels": "eee", "breath": 0.04, "nasal": 0.6, "contour": "flat", "cons": 0.6, "greet": "hm"},
	"Mo": {"f0": 98.0, "wave": "saw", "form": 0.85, "len": 0.11, "jit": 1.5, "vowels": "ou", "breath": 0.06, "contour": "flat", "cons": 0.3, "greet": "hm"},
	"Crowley": {"f0": 150.0, "wave": "saw", "form": 0.95, "len": 0.09, "jit": 4.0, "vowels": "aoa", "breath": 0.2, "squawk": 0.3, "contour": "down", "cons": 0.6, "greet": "squawk"},
	"Gerald": {"f0": 102.0, "wave": "saw", "form": 0.86, "len": 0.1, "jit": 2.0, "vowels": "ue", "breath": 0.1, "vib": 0.03, "contour": "flat", "cons": 0.4, "greet": "hm"},
	"Felix": {"f0": 190.0, "wave": "tri", "form": 1.0, "len": 0.11, "jit": 5.0, "vowels": "aoea", "breath": 0.05, "vib": 0.03, "vrate": 5.5, "contour": "sing", "cons": 0.3, "greet": "oh"},
	"Toby": {"f0": 430.0, "wave": "tri", "form": 1.32, "len": 0.06, "jit": 4.0, "vowels": "aei", "breath": 0.06, "contour": "up", "cons": 0.5, "greet": "giggle"},
	"Pim": {"f0": 450.0, "wave": "tri", "form": 1.35, "len": 0.058, "jit": 4.5, "vowels": "iea", "breath": 0.06, "contour": "hop", "cons": 0.5, "greet": "giggle"},
	"Pip": {"f0": 470.0, "wave": "tri", "form": 1.36, "len": 0.055, "jit": 4.5, "vowels": "eia", "breath": 0.06, "contour": "up", "cons": 0.55, "greet": "giggle"},
	"Clementine": {"f0": 300.0, "wave": "tri", "form": 1.14, "len": 0.075, "jit": 3.5, "vowels": "eai", "breath": 0.08, "contour": "hop", "cons": 0.45, "greet": "giggle"},
	"Dulcie": {"f0": 250.0, "wave": "saw", "form": 1.08, "len": 0.08, "jit": 2.5, "vowels": "aeo", "breath": 0.07, "contour": "down", "cons": 0.55, "greet": "hey"},
	"Fern": {"f0": 285.0, "wave": "tri", "form": 1.12, "len": 0.085, "jit": 3.0, "vowels": "eio", "breath": 0.12, "contour": "hop", "cons": 0.35, "greet": "oh"},
	"Bea": {"f0": 310.0, "wave": "tri", "form": 1.15, "len": 0.07, "jit": 1.5, "vowels": "iii", "breath": 0.25, "contour": "flat", "cons": 0.3, "greet": "hm"},
	"Ines": {"f0": 270.0, "wave": "tri", "form": 1.1, "len": 0.09, "jit": 2.5, "vowels": "aeo", "breath": 0.1, "contour": "hop", "cons": 0.4, "greet": "hm"},
	"Nettie": {"f0": 275.0, "wave": "saw", "form": 1.12, "len": 0.075, "jit": 3.0, "vowels": "eai", "breath": 0.14, "contour": "down", "cons": 0.5, "greet": "hey"},
	"Sheila": {"f0": 205.0, "wave": "saw", "form": 1.02, "len": 0.1, "jit": 4.0, "vowels": "eai", "breath": 0.2, "creak": 0.2, "vib": 0.04, "vrate": 7.0, "contour": "hop", "cons": 0.5, "greet": "giggle"},
	"Madame Zola": {"f0": 185.0, "wave": "tri", "form": 0.98, "len": 0.12, "jit": 3.0, "vowels": "ooa", "breath": 0.22, "vib": 0.05, "vrate": 4.5, "contour": "sing", "cons": 0.3, "greet": "oh"},
	"Mizzen": {"f0": 170.0, "wave": "tri", "form": 1.0, "len": 0.075, "jit": 2.0, "vowels": "iea", "breath": 0.55, "contour": "flat", "cons": 0.7, "greet": "hm", "vol": -2.0},
	"Queen Cocoletta": {"f0": 280.0, "wave": "saw", "form": 1.2, "len": 0.09, "jit": 5.0, "vowels": "ouo", "breath": 0.08, "vib": 0.03, "contour": "up", "cons": 0.35, "greet": "ook"},
	"Coach Honk": {"f0": 300.0, "wave": "square", "form": 1.15, "len": 0.09, "jit": 2.5, "vowels": "aaa", "breath": 0.12, "nasal": 1.0, "squawk": 0.25, "contour": "flat", "cons": 0.2, "greet": "honk"},
	"The Duck": {"f0": 260.0, "wave": "square", "form": 1.2, "len": 0.08, "jit": 2.0, "vowels": "aa", "breath": 0.15, "nasal": 1.0, "squawk": 0.4, "contour": "down", "cons": 0.6, "greet": "honk"},
	"Thundertum": {"f0": 380.0, "wave": "saw", "form": 0.9, "len": 0.1, "jit": 5.0, "vowels": "ie", "breath": 0.12, "squawk": 0.5, "sub": 0.5, "contour": "up", "cons": 0.6, "greet": "squawk"},
	"Petunia": {"f0": 215.0, "wave": "tri", "form": 0.95, "len": 0.11, "jit": 4.0, "vowels": "aoa", "breath": 0.14, "vib": 0.04, "vrate": 5.0, "contour": "sing", "cons": 0.3, "sub": 0.2, "greet": "oh"},
	"Lord Sizzleshell": {"f0": 150.0, "wave": "square", "form": 0.95, "len": 0.08, "jit": 4.0, "vowels": "aei", "breath": 0.3, "creak": 0.35, "contour": "down", "cons": 0.8, "greet": "grunt"},
	"The Gloam": {"f0": 62.0, "wave": "saw", "form": 0.74, "len": 0.16, "jit": 2.0, "vowels": "ouo", "breath": 0.25, "vib": 0.06, "vrate": 3.0, "sub": 0.6, "contour": "down", "cons": 0.2, "greet": "gloam", "vol": 1.5},
	"Lambert": {"f0": 300.0, "wave": "saw", "form": 1.15, "len": 0.12, "jit": 1.5, "vowels": "ae", "breath": 0.1, "vib": 0.09, "vrate": 9.0, "nasal": 0.7, "contour": "down", "cons": 0.4, "greet": "baa"},
	"Spout": {"f0": 390.0, "wave": "pulse", "form": 1.25, "len": 0.062, "jit": 5.0, "vowels": "eioa", "breath": 0.05, "vib": 0.03, "vrate": 11.0, "robot": 1.0, "contour": "up", "cons": 0.5, "greet": "beep"},
	"Pell": {"f0": 205.0, "wave": "saw", "form": 1.05, "len": 0.066, "jit": 4.0, "vowels": "aeio", "breath": 0.07, "nasal": 0.35, "contour": "hop", "cons": 0.65, "greet": "oh"},
	"Keeper Wick": {"f0": 128.0, "wave": "saw", "form": 0.9, "len": 0.095, "jit": 3.0, "vowels": "aoe", "breath": 0.12, "creak": 0.15, "vib": 0.03, "vrate": 6.0, "contour": "down", "cons": 0.6, "greet": "grunt"},
	"Hermit Brine": {"f0": 96.0, "wave": "saw", "form": 0.86, "len": 0.11, "jit": 3.5, "vowels": "ou", "breath": 0.25, "creak": 0.3, "contour": "hop", "cons": 0.45, "greet": "hm"},
	"Old Moonbeam": {"f0": 300.0, "wave": "tri", "form": 1.05, "len": 0.13, "jit": 4.0, "vowels": "ouo", "breath": 0.42, "vib": 0.07, "vrate": 4.0, "contour": "sing", "cons": 0.15, "greet": "oh", "vol": -1.0},
	"Maple": {"f0": 232.0, "wave": "saw", "form": 1.06, "len": 0.075, "jit": 3.5, "vowels": "aeo", "breath": 0.06, "contour": "down", "cons": 0.65, "greet": "hey", "vol": 0.5},
	"Lamplighter Lou": {"f0": 160.0, "wave": "tri", "form": 0.96, "len": 0.095, "jit": 2.5, "vowels": "oau", "breath": 0.08, "contour": "hop", "cons": 0.4, "greet": "oh"},
	"Otto": {"f0": 620.0, "wave": "saw", "form": 1.4, "len": 0.045, "jit": 6.0, "vowels": "iei", "breath": 0.15, "squawk": 0.15, "contour": "up", "cons": 0.4, "greet": "giggle"},
	"Pickle Pete": {"f0": 215.0, "wave": "saw", "form": 1.05, "len": 0.07, "jit": 3.0, "vowels": "eia", "breath": 0.06, "nasal": 0.55, "contour": "down", "cons": 0.7, "greet": "hey"},
	"Tiki Tony": {"f0": 130.0, "wave": "tri", "form": 0.92, "len": 0.11, "jit": 4.0, "vowels": "aou", "breath": 0.12, "vib": 0.03, "vrate": 4.5, "contour": "sing", "cons": 0.35, "greet": "oh"},
	# --- species / groups ---
	"monkey": {"f0": 420.0, "wave": "saw", "form": 1.3, "len": 0.06, "jit": 6.0, "vowels": "ouua", "breath": 0.1, "contour": "up", "cons": 0.3, "greet": "ook"},
	"horse": {"f0": 140.0, "wave": "saw", "form": 0.9, "len": 0.08, "jit": 3.0, "vowels": "uh", "breath": 0.4, "vib": 0.08, "vrate": 12.0, "contour": "down", "cons": 0.2, "greet": "neigh"},
	"walrus": {"f0": 85.0, "wave": "saw", "form": 0.78, "len": 0.12, "jit": 2.0, "vowels": "ou", "breath": 0.2, "sub": 0.3, "contour": "down", "cons": 0.3, "greet": "grunt"},
	"hippo": {"f0": 70.0, "wave": "square", "form": 0.76, "len": 0.12, "jit": 3.0, "vowels": "ao", "breath": 0.1, "sub": 0.4, "contour": "hop", "cons": 0.3, "greet": "grunt"},
	"frog": {"f0": 150.0, "wave": "pulse", "form": 0.9, "len": 0.09, "jit": 4.0, "vowels": "aou", "breath": 0.1, "creak": 0.6, "contour": "up", "cons": 0.5, "greet": "grunt"},
	"crab": {"f0": 260.0, "wave": "square", "form": 1.1, "len": 0.06, "jit": 3.0, "vowels": "ei", "breath": 0.2, "creak": 0.4, "contour": "flat", "cons": 0.8, "greet": "hm"},
	"bird": {"f0": 520.0, "wave": "saw", "form": 1.3, "len": 0.06, "jit": 5.0, "vowels": "ae", "breath": 0.15, "squawk": 0.5, "contour": "down", "cons": 0.6, "greet": "squawk"},
	"pig": {"f0": 210.0, "wave": "square", "form": 1.05, "len": 0.08, "jit": 4.0, "vowels": "oi", "breath": 0.2, "nasal": 0.9, "squawk": 0.2, "contour": "up", "cons": 0.4, "greet": "honk"},
	"goat": {"f0": 280.0, "wave": "saw", "form": 1.1, "len": 0.1, "jit": 2.5, "vowels": "ae", "breath": 0.1, "vib": 0.09, "vrate": 9.0, "nasal": 0.6, "contour": "down", "cons": 0.4, "greet": "baa"},
	"crowd": {"f0": 200.0, "wave": "saw", "form": 1.0, "len": 0.09, "jit": 5.0, "vowels": "aeo", "breath": 0.15, "sub": 0.3, "contour": "hop", "cons": 0.4, "greet": "hey"},
	"titan": {"f0": 44.0, "wave": "saw", "form": 0.7, "len": 0.17, "jit": 1.5, "vowels": "ouo", "breath": 0.3, "creak": 0.3, "vib": 0.05, "vrate": 2.5, "sub": 0.8, "contour": "down", "cons": 0.25, "greet": "gloam", "vol": 3.0},   # Grumbletide (leviathan_edge.gd)
	# --- sea giants (sea_giants.gd registers these with Sfx.register_voice) ---
	"whale_deep": {"f0": 56.0, "wave": "tri", "form": 0.7, "len": 0.2, "jit": 2.0, "vowels": "ouo", "breath": 0.22, "vib": 0.05, "vrate": 2.6, "sub": 0.65, "contour": "sing", "cons": 0.12, "greet": "gloam", "vol": 2.5},
	"whale_blue": {"f0": 92.0, "wave": "tri", "form": 0.8, "len": 0.15, "jit": 3.0, "vowels": "oeu", "breath": 0.3, "vib": 0.06, "vrate": 4.0, "sub": 0.45, "contour": "hop", "cons": 0.18, "greet": "oh", "vol": 1.5},
	"turtle_old": {"f0": 105.0, "wave": "saw", "form": 0.86, "len": 0.12, "jit": 4.0, "vowels": "eao", "breath": 0.18, "creak": 0.45, "contour": "down", "cons": 0.5, "greet": "grunt"},
	"manta": {"f0": 240.0, "wave": "saw", "form": 1.12, "len": 0.075, "jit": 5.0, "vowels": "aeo", "breath": 0.12, "squawk": 0.35, "contour": "up", "cons": 0.55, "greet": "squawk"},
	"sunfish": {"f0": 190.0, "wave": "tri", "form": 1.0, "len": 0.16, "jit": 2.5, "vowels": "ooa", "breath": 0.45, "vib": 0.03, "vrate": 3.0, "contour": "down", "cons": 0.15, "greet": "hm", "vol": -1.0},
}

## Words inside a speaker name that pick a species voice (volleyball teams etc.).
const SPECIES := {"walrus": "walrus", "seal": "walrus", "hippo": "hippo", "frog": "frog", "clam": "crab",
	"crab": "crab", "beak": "bird", "flamingo": "bird", "penguin": "bird", "toucan": "bird", "pig": "pig",
	"goat": "goat", "monkey": "monkey", "horse": "horse", "pony": "horse"}

## Speakers that map onto a shared profile.
const ALIASES := {
	"Grandma Oona": "Oona", "Harbormaster Dulcie": "Dulcie", "Fern the Florist": "Fern",
	"Felix the Bard": "Felix", "Mo the Rock Enthusiast": "Mo", "Barnaby, Tollkeeper": "Barnaby",
	"Sheila (Retired Sea Witch)": "Sheila", "Ines the Painter": "Ines", "Mizzen the Mysterious": "Mizzen",
	"Baa.": "Lambert", "Monkey": "monkey", "Seagull": "Squall", "Everyone": "crowd",
	"Thunderhoof": "horse", "Clip-Clop": "horse", "Noodle": "horse", "Sprout": "horse",
	"Marmalade": "horse", "Duchess Pickles": "horse", "Admiral Waffles": "horse",
	"Biscuit": "horse", "Mister Snuggles": "horse", "Bandit": "monkey",
}

const MONKEYS := ["Rice", "Cheese", "Cherries", "Broccoli", "Mr. Pickles", "Dumpling", "Waffles", "Nacho",
	"Tofu", "Meatball", "Turnip", "Gnocchi", "Pudding", "Sardine", "Pancake", "Pretzel", "Mochi",
	"Kumquat", "Burrito", "Crumpet", "Radish", "Taco"]

## Speaker names containing these read as objects/narration -> soft typewriter tick.
const NARRATION := ["gate", "carved", "message", "receipt", "box", "portrait", "grandpa's", "rook's",
	"blade", "glove", "bag", "rod", "bow", "pebble", "windmill", "dock", "compass", "telescope",
	"sign", "note", "letter", "book", "plaque", "chest", "bottle", "scroll", "sigil", "map", "song of",
	"crown", " cap", "visor", "conch", "chart", "hat stand", "cracked wall", "vessel", "feather", "charm"]


## Vegetable villagers (veggie_folk.gd): kind -> [f0, form, wave, len, contour, greet, extra]
const VEG := {
	"tomato": [300.0, 1.18, "tri", 0.07, "hop", "giggle", {}],
	"cucumber": [200.0, 1.0, "saw", 0.085, "flat", "hm", {"nasal": 0.4}],
	"carrot": [340.0, 1.2, "square", 0.06, "up", "hey", {}],
	"pea": [520.0, 1.38, "tri", 0.05, "up", "giggle", {}],
	"onion": [240.0, 1.05, "saw", 0.1, "down", "oh", {"vib": 0.05, "vrate": 7.0, "breath": 0.2}],
	"potato": [115.0, 0.86, "saw", 0.11, "down", "grunt", {"sub": 0.25}],
	"broccoli": [180.0, 0.98, "saw", 0.09, "hop", "hm", {"breath": 0.15}],
	"pepper": [380.0, 1.22, "square", 0.055, "up", "hey", {"squawk": 0.2}],
	"eggplant": [105.0, 0.84, "tri", 0.12, "sing", "hm", {"vib": 0.03}],
	"corn": [260.0, 1.08, "saw", 0.075, "hop", "hey", {}],
	"radish": [430.0, 1.3, "square", 0.055, "hop", "giggle", {}],
	"mushroom": [220.0, 1.0, "tri", 0.12, "sing", "oh", {"breath": 0.3}],
	"asparagus": [250.0, 1.1, "tri", 0.09, "down", "hm", {"nasal": 0.5}],
}


static func veg_profile(kind: String, speaker: String) -> Dictionary:
	var v: Array = VEG.get(kind, VEG["tomato"])
	var r := RandomNumberGenerator.new()
	r.seed = hash(speaker) & 0x7fffffff
	var p := {"f0": float(v[0]) * r.randf_range(0.9, 1.12), "form": float(v[1]), "wave": v[2], "len": float(v[3]),
		"contour": v[4], "greet": v[5], "jit": 3.5, "vowels": ["aeo", "eio", "oua", "iea"][r.randi() % 4], "cons": 0.5}
	var extra: Dictionary = v[6]
	for k in extra:
		p[k] = extra[k]
	return p


## Returns [profile_id, profile]. profile_id == "" means "no voice: narration tick".
static func profile_for(speaker: String) -> Array:
	var s := speaker.strip_edges()
	if s == "":
		return ["", {}]
	if CAST.has(s):
		return [s, CAST[s]]
	if ALIASES.has(s):
		var a: String = ALIASES[s]
		return [a, CAST[a]]
	if s in MONKEYS:
		return ["monkey", CAST["monkey"]]
	var c0 := s.unicode_at(0)
	var letter := (c0 >= 65 and c0 <= 90) or (c0 >= 97 and c0 <= 122)
	if not letter or s.ends_with("!") or s.ends_with("?") or (s == s.to_upper() and s.length() > 3):
		return ["", {}]
	var low := s.to_lower()
	for k in NARRATION:
		if low.contains(k):
			return ["", {}]
	for w in SPECIES:
		if low.contains(str(w)):
			var sp: String = SPECIES[w]
			return [sp, CAST[sp]]
	# partial match against the cast ("Old Gus", "Mama Kettle's ...")
	for k in CAST.keys():
		if s.contains(str(k)):
			return [str(k), CAST[k]]
	return ["h:" + s, hashed(s)]


## Deterministic profile from a name.
static func hashed(s: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(s) & 0x7fffffff
	var grown := r.randf() < 0.75
	var f0 := r.randf_range(105.0, 300.0) if grown else r.randf_range(330.0, 460.0)
	var waves := ["saw", "tri", "square", "saw"]
	var conts := ["hop", "down", "up", "hop", "flat"]
	var vs := ["aeo", "aoi", "eau", "oua", "iea", "aei"]
	return {
		"f0": f0, "wave": waves[r.randi() % waves.size()], "form": clampf(0.82 + (f0 - 100.0) / 650.0 + r.randf_range(-0.05, 0.05), 0.8, 1.35),
		"len": r.randf_range(0.065, 0.1), "jit": r.randf_range(2.0, 4.5), "vowels": vs[r.randi() % vs.size()],
		"breath": r.randf_range(0.03, 0.18), "vib": 0.03 if r.randf() < 0.2 else 0.0, "contour": conts[r.randi() % conts.size()],
		"cons": r.randf_range(0.3, 0.65), "greet": ["hm", "hey", "oh", "grunt", "giggle"][r.randi() % 5] if grown else "giggle",
	}


static func _base(p: Dictionary) -> Dictionary:
	var d := {"f0": 200.0, "wave": "saw", "form": 1.0, "len": 0.08, "jit": 3.0, "vowels": "aeo", "breath": 0.06,
		"creak": 0.0, "squawk": 0.0, "nasal": 0.0, "vib": 0.0, "vrate": 6.0, "contour": "hop", "cons": 0.4,
		"sub": 0.0, "greet": "hm", "vol": 0.0, "robot": 0.0}
	for k in p:
		d[k] = p[k]
	return d


## -> {"syl": [AudioStreamWAV x6], "greet": AudioStreamWAV|null, "p": profile}
static func build_bank(profile: Dictionary, seed_v: int) -> Dictionary:
	var p := _base(profile)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var syl: Array = []
	var vs: String = p["vowels"]
	var onsets := ["t", "k", "b", "", "s", "m"]
	for i in 6:
		var v := vs[i % vs.length()]
		if not VOWELS.has(v):
			v = "a"
		var on: String = onsets[(i + seed_v) % onsets.size()]
		var len: float = float(p["len"]) * rng.randf_range(0.85, 1.2)
		var c0 := 1.0
		var c1 := 1.0
		match str(p["contour"]):
			"up": c1 = 1.08
			"down": c1 = 0.92
			"hop": c0 = 0.97; c1 = 1.03 if i % 2 == 0 else 0.95
			"sing": c0 = 1.0; c1 = 1.0
		var b := _voice(p, [[v, len, c0, c1]], on, rng)
		syl.append(_wav(b, 0.55))
	var g := _greet(p, rng)
	return {"syl": syl, "greet": _wav(g, 0.7) if g.size() > 0 else null, "p": p}


## Greeting emote buffer by profile "greet" type.
static func _greet(p: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var q := p.duplicate()
	match str(p["greet"]):
		"hm":     # closed-mouth "hm?" rising
			q["breath"] = float(p["breath"]) * 0.5
			return _voice(q, [["m", 0.26, 0.98, 1.32]], "h", rng)
		"hey":    # bright "hey!" falling
			return _voice(q, [["e", 0.2, 1.22, 0.98], ["i", 0.07, 0.98, 0.95]], "h", rng)
		"oh":     # "oh!" pleasant surprise, up then down
			return _voice(q, [["o", 0.1, 1.05, 1.25], ["u", 0.16, 1.25, 1.05]], "", rng)
		"grunt":  # short low "hrmph"
			q["creak"] = maxf(0.35, float(p["creak"]))
			q["f0"] = float(p["f0"]) * 0.8
			return _voice(q, [["u", 0.09, 1.0, 0.95], ["m", 0.16, 0.95, 0.82]], "h", rng)
		"giggle": # "hee-hee-hee"
			var parts: Array = []
			for k in 4:
				parts.append(["i", 0.055, 1.3 - k * 0.07, 1.2 - k * 0.07])
				parts.append(["-", 0.03, 1.0, 1.0])
			return _voice(q, parts, "h", rng)
		"ook":    # monkey "oo-oo-AH"
			return _voice(q, [["u", 0.07, 0.9, 1.15], ["-", 0.035, 1, 1], ["u", 0.07, 1.0, 1.3], ["-", 0.035, 1, 1], ["a", 0.16, 1.45, 1.15]], "", rng)
		"squawk": # harsh "RAWK!"
			q["squawk"] = maxf(0.8, float(p["squawk"]))
			q["breath"] = 0.3
			return _voice(q, [["a", 0.24, 1.15, 0.78]], "k", rng)
		"honk":   # goose: two nasal honks
			q["nasal"] = 1.0
			return _voice(q, [["a", 0.12, 1.0, 0.96], ["-", 0.05, 1, 1], ["a", 0.16, 1.02, 0.9]], "", rng)
		"putter": # engine sputter into a grumble
			q["creak"] = 1.0
			return _voice(q, [["o", 0.12, 1.15, 0.95], ["-", 0.03, 1, 1], ["u", 0.14, 1.0, 0.85], ["m", 0.14, 0.85, 0.78]], "b", rng)
		"beep":   # robot "bee-boo?" (nervous and cheerful)
			return _voice(q, [["i", 0.07, 1.3, 1.3], ["-", 0.04, 1, 1], ["u", 0.07, 1.0, 1.0], ["-", 0.03, 1, 1], ["i", 0.09, 1.2, 1.6]], "", rng)
		"gloam":  # long, low, swelling "hhhmmm..."
			return _voice(q, [["o", 0.25, 0.9, 1.05], ["m", 0.35, 1.05, 0.8]], "h", rng)
	return PackedFloat32Array()   # "neigh" / "baa": Sfx reuses its own animal sounds


## Render a run of [vowel, seconds, pitch_mult_start, pitch_mult_end] segments.
## "-" is a short silence. Pitch and formants glide continuously across segments.
static func _voice(p: Dictionary, segs: Array, onset: String, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var total := 0.0
	for s in segs:
		total += float(s[1])
	var n := int((total + 0.02) * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var f0: float = p["f0"]
	var form: float = p["form"]
	var wave: String = p["wave"]
	var breath: float = p["breath"]
	var creak: float = p["creak"]
	var squawk: float = p["squawk"]
	var nasal: float = p["nasal"]
	var vib: float = p["vib"]
	var vrate: float = p["vrate"]
	var sub: float = p["sub"]
	var robot: float = p["robot"]
	var rph := 0.0
	var ph := rng.randf()
	var sph := 0.0
	var cph := 0.0
	# 3 formant resonators (2-pole): pole radius from bandwidth, plus state
	var r1 := exp(-PI * (80.0 + nasal * 80.0) / SR)
	var r2 := exp(-PI * (140.0 + nasal * 80.0) / SR)
	var r3 := exp(-PI * (200.0 + nasal * 80.0) / SR)
	var a1 := 0.0
	var b1 := 0.0
	var a2 := 0.0
	var b2 := 0.0
	var a3 := 0.0
	var b3 := 0.0
	var nlp := 0.0
	var c1 := 0.0
	var c2 := 0.0
	var c3 := 0.0
	var q1 := r1 * r1
	var q2 := r2 * r2
	var q3 := r3 * r3
	var g1 := 1.0 - r1
	var g2 := 1.0 - r2
	var g3 := 1.0 - r3
	var wi := {"square": 1, "tri": 2, "pulse": 3}.get(wave, 0) as int
	var is_m := false
	var k := 0
	for si in segs.size():
		var sg: Array = segs[si]
		var v: String = sg[0]
		var sn := int(float(sg[1]) * SR)
		var silent := v == "-"
		is_m = v == "m"
		var fm: Array = VOWELS.get(v, VOWELS["a"])
		var nx: Array = fm
		if si + 1 < segs.size() and VOWELS.has(str(segs[si + 1][0])):
			nx = VOWELS[str(segs[si + 1][0])]
		for j in sn:
			if k >= n:
				break
			var u := float(j) / maxf(1.0, sn)
			var t := float(k) / SR
			if silent:
				out[k] = 0.0
				k += 1
				continue
			var pm := lerpf(float(sg[2]), float(sg[3]), u)
			var f := f0 * pm
			if vib > 0.0:
				f *= 1.0 + vib * sin(TAU * vrate * t)
			if squawk > 0.0:
				f *= 1.0 + squawk * 0.04 * rng.randf_range(-1.0, 1.0)
			ph += f / SR
			ph -= floor(ph)
			var x := 0.0
			if wi == 1:
				x = 1.0 if ph < 0.5 else -1.0
			elif wi == 2:
				x = 4.0 * absf(ph - 0.5) - 1.0
			elif wi == 3:
				x = 1.0 if ph < 0.22 else -0.3
			else:
				x = 2.0 * ph - 1.0
			if sub > 0.0:
				sph += f * 0.5 / SR
				sph -= floor(sph)
				x += sub * (2.0 * sph - 1.0)
			if creak > 0.0:
				# engine-putter: amplitude chopped by a low, wobbling pulse train
				cph += (22.0 + 6.0 * sin(TAU * 1.7 * t)) / SR
				cph -= floor(cph)
				x *= 1.0 - creak * (0.0 if cph < 0.45 else 0.85)
			nlp += 0.5 * (rng.randf_range(-1.0, 1.0) - nlp)
			var src := x * (1.0 - breath * 0.5) + nlp * breath * 2.0
			if (j & 15) == 0:
				# vowel glides into the next one over the last 35% (coeffs every 16 samples)
				var w := clampf((u - 0.65) / 0.35, 0.0, 1.0)
				var F1: float = lerpf(float(fm[0]), float(nx[0]), w) * form
				var F2: float = lerpf(float(fm[1]), float(nx[1]), w) * form
				var F3: float = minf(lerpf(float(fm[2]), float(nx[2]), w) * form, SR * 0.42)
				if nasal > 0.0:
					F2 = lerpf(F2, 1100.0 * form, nasal * 0.6)
				c1 = 2.0 * r1 * cos(TAU * F1 / SR)
				c2 = 2.0 * r2 * cos(TAU * F2 / SR)
				c3 = 2.0 * r3 * cos(TAU * F3 / SR)
			var o1 := g1 * src + c1 * a1 - q1 * b1
			b1 = a1; a1 = o1
			var o2 := g2 * src + c2 * a2 - q2 * b2
			b2 = a2; a2 = o2
			var o3 := g3 * src + c3 * a3 - q3 * b3
			b3 = a3; a3 = o3
			var y := o1 + o2 * 0.7 + o3 * 0.35
			if is_m:
				y = y * 0.5 + x * 0.06
			if squawk > 0.0:
				y = tanh(y * (1.0 + squawk * 6.0)) / (1.0 + squawk)
			if robot > 0.0:
				# tin-can robot: ring-modulate at 1.5x pitch and crush to a few levels
				rph += f * 1.5 / SR
				rph -= floor(rph)
				y *= 1.0 - robot * 0.45 * (1.0 + sin(TAU * rph)) * 0.5
				y = lerpf(y, roundf(y * 10.0) / 10.0, robot * 0.5)
			# envelope: quick attack, rounded release per segment
			var e := minf(1.0, float(j) / (0.006 * SR)) * minf(1.0, float(sn - j) / (0.018 * SR))
			out[k] = y * e
			k += 1
	# consonant onset: a short filtered noise / click at the very start
	var cons: float = p["cons"]
	if onset != "" and cons > 0.0:
		var cn := int((0.012 if onset in ["t", "k", "b"] else 0.028) * SR)
		var cut := {"t": 0.85, "k": 0.45, "b": 0.12, "s": 0.95, "m": 0.08, "h": 0.6}.get(onset, 0.5) as float
		var l := 0.0
		for j in mini(cn, n):
			l += cut * (rng.randf_range(-1.0, 1.0) - l)
			var e := 1.0 - float(j) / cn
			if onset == "h":
				e = sin(PI * float(j) / cn)
			out[j] += l * e * cons * (0.35 if onset == "h" else 0.6)
	return out


## Loudness-matched export: DC-blocked, scaled to a common RMS (so squawky and
## soft voices sit at the same level), with `peak` as a hard ceiling.
static func _wav(b: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var px := 0.0
	var py := 0.0
	var m := 0.0001
	var ss := 0.0
	for i in b.size():
		var y := b[i] - px + 0.995 * py
		px = b[i]
		py = y
		b[i] = y
		m = maxf(m, absf(y))
		ss += y * y
	var rms := sqrt(ss / maxf(1.0, b.size()))
	var g := minf(peak / m, 0.15 / maxf(rms, 0.0001))
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		bytes.encode_s16(i * 2, int(clampf(b[i] * g, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = SR
	s.stereo = false
	s.data = bytes
	return s


## Wren's wordless effort voices (Wind Waker style): "hup" (mantle / climb jump),
## "hyah" (big sword swing), "oof" (taking a hit), "huff" (landing a big jump).
static func build_efforts(profile: Dictionary, seed_v: int) -> Dictionary:
	var p := _base(profile)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out := {}
	var q := p.duplicate()
	q["breath"] = 0.3
	out["hup"] = _wav(_voice(q, [["u", 0.11, 1.15, 0.92]], "h", rng), 0.5)
	out["hyah"] = _wav(_voice(q, [["y", 0.05, 1.05, 1.2], ["a", 0.17, 1.25, 0.95]], "h", rng), 0.55)
	q["breath"] = 0.4
	out["oof"] = _wav(_voice(q, [["u", 0.06, 1.1, 1.0], ["o", 0.12, 1.0, 0.72]], "", rng), 0.5)
	out["huff"] = _wav(_voice(q, [["a", 0.09, 0.95, 0.85]], "h", rng), 0.4)
	return out
