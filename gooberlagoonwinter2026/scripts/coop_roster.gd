extends RefCounted
## Couch co-op character roster (coop agent). Original helper characters,
## built from char_models.gd's PUBLIC KIT (person / monkey) and veggie_folk's
## build_model. Each model faces +Z with its feet at y = 0.

const CM = preload("res://scripts/char_models.gd")
const Veg = preload("res://scripts/veggie_folk.gd")

## id, name, kind, blurb. "look" keys go to CM.person (the shirt takes the
## player's colour unless the look sets "keep_shirt").
const ROSTER := [
	{"id": "momo", "name": "Momo", "kind": "monkey", "fur": Color("a8774a"), "hat_c": Color("ffd23f"),
		"blurb": "A Monkeyshine monkey with a banana in each pocket. Allegedly."},
	{"id": "sprout", "name": "Sprout", "kind": "veggie", "veg": "carrot", "acc": "headband",
		"blurb": "A carrot from Veggie Island. Very brave. Slightly crunchy."},
	{"id": "ottie", "name": "Ottie", "kind": "person", "scale": 0.86,
		"look": {"species": "otter", "pants": Color("5a4a6b"), "hat": "beanie"},
		"blurb": "Swims like a dream. Holds hands with sea snails when nervous."},
	{"id": "ribbit", "name": "Ribbit", "kind": "person", "scale": 0.82,
		"look": {"species": "frog", "pants": Color("6b4e3d"), "hat": "straw"},
		"blurb": "Jumps first, thinks about it on the way down."},
	{"id": "pip", "name": "Pip", "kind": "person", "scale": 0.84,
		"look": {"species": "penguin", "pants": Color("2b2f45"), "hat": "none"},
		"blurb": "A tiny penguin in a big hurry. Waddles at full speed."},
	{"id": "cappy", "name": "Cappy", "kind": "person", "scale": 0.86,
		"look": {"species": "capybara", "pants": Color("3f6fd9"), "hat": "sunhat", "body": "round"},
		"blurb": "The calmest capybara alive. Nothing has ever bothered Cappy."},
	{"id": "juni", "name": "Juni", "kind": "person", "scale": 0.8,
		"look": {"species": "human", "skin": Color("e8b48c"), "hair": Color("d0702a"), "pants": Color("6b4e3d"), "hat": "bandana", "hair_style": "pigtails"},
		"blurb": "A village kid from Windmere who wants to see EVERYTHING."},
	{"id": "bun", "name": "Bun", "kind": "person", "scale": 0.82,
		"look": {"species": "rabbit", "pants": Color("7a5a9a"), "hat": "none"},
		"blurb": "Big ears, bigger snacks. Hears treasure from three islands away."},
]


static func count() -> int:
	return ROSTER.size()


static func entry(i: int) -> Dictionary:
	return ROSTER[posmod(i, ROSTER.size())]


static func index_of(id: String) -> int:
	for i in ROSTER.size():
		if ROSTER[i]["id"] == id:
			return i
	return 0


## Builds the character for roster slot `i` tinted with the player colour.
static func build(i: int, col: Color) -> Node3D:
	var e := entry(i)
	var root := Node3D.new()
	root.name = "Char"
	match str(e["kind"]):
		"monkey":
			var holder := Node3D.new()
			root.add_child(holder)
			CM.monkey(holder, e["fur"], col, 1)
			holder.scale = Vector3.ONE * 0.95
		"veggie":
			var holder := Node3D.new()
			root.add_child(holder)
			Veg.build_model(holder, str(e["veg"]), str(e["acc"]), col, "grin", Color(0, 0, 0, 0))
			holder.scale = Vector3.ONE * 0.95
		_:
			var lk: Dictionary = (e["look"] as Dictionary).duplicate()
			if not lk.has("shirt"):
				lk["shirt"] = col
			var m := CM.person(lk)
			m.scale = Vector3.ONE * float(e.get("scale", 0.85))
			root.add_child(m)
	return root
