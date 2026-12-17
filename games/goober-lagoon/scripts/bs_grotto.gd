extends RefCounted
## ===================================================================== BIOSLOP GROTTOS (GROTTO)
## Hidden cozy nooks off the main path, each with one cute friend to meet.
##   const Grotto = preload("res://scripts/bs_grotto.gd")   (or load() at runtime)
##
## PLACE (LEVELS call this from a build step; anywhere before or after Kit.finish):
##   Grotto.place(m, id, x, y, entrance, opts = {}) -> Node3D
##       m         the mission (its `biome` picks the colours)
##       id        a key of Grotto.FRIENDS
##       x, y      the MAIN-PATH ground point where the nook starts (y = floor height there).
##                 The room is 7 m wide and spans x .. x+7.5; the approach sits LEFT of x
##                 (crack/curtain: from x-3.6; high_ledge: from x-11; shaft: from x-0.5).
##                 Needs fairly flat ground under x-4 .. x+8 (it hangs ABOVE the path: walk under it).
##       entrance  "crack_wall"  room floor 2.6 m up (floor underside 2.1 m: heroes walk under it).
##                               A step + porch on the left; a cracked wall with light leaking
##                               through: shoot it (5 hits) to open it.
##                 "curtain"     same height; the doorway hides behind a falling curtain of slop.
##                 "high_ledge"  room floor 7.2 m up; three narrow jump-throughs (the middle one
##                               slides) climb to it from the left: the TOUGH optional jumps.
##                 "shaft"       room floor 7.6 m up; a hidden 2 m shaft rises into its floor from
##                               the left end (jump-through slats every 2 m; walls start 3.4 m up).
##       opts      "h": room floor height override (m above y), "w": room width (default 7),
##                 "style": a Kit.style Dictionary override, "hp": crack hits (default 5),
##                 "tough": true (high_ledge only: 9.6 m up, five narrow steps, two sliding; the
##                 approach starts at x-18)
##   Vehicles: tall rides collide with their lower 3.2 m, so put crack/curtain rooms where no
##   ride passes (they'd bump the 2.1 m floor); high_ledge / shaft are ride-safe.
##
## CATALOG
##   Grotto.FRIENDS      {id: {name, mission, blurb, lines: [2-4], again, gift, color}}
##   Grotto.ids() -> Array (catalog order),  Grotto.TOTAL
##   Grotto.mission_friends(idx) -> Array of ids for mission idx (1..6)
##   gift: a pickup kind for main.spawn_pickup: heart life goo heavy flame laser rocket spread
##
## SAVE (user://bioslop_friends.json, kill-safe like bs_save: temp, old file to .bak, temp in;
## the loader tries the file, then .tmp, then .bak)
##   Grotto.total() -> int (15), Grotto.listen(cb(id, is_new)) / unlisten(cb), or join group
##   "bs_friend_listener" with on_friend_met(id, is_new), or main's hook "friend"
##   {id, new, player, found, total}   (META: badges toward unlocks)
##   Grotto.found_count() -> int, Grotto.is_found(id) -> bool, Grotto.found_ids() -> Array
##   Grotto.mark_found(id) -> bool (true when new), Grotto.reset_save() (tests)
##   Grotto.summary(idx = 0) -> String   e.g. "FRIENDS FOUND 4/15  (here 1/3)"  (SHELL's tally)
##   Grotto.save_path   static, tests point it elsewhere
##
## RUNTIME (the node `place` returns, group "bs_grotto")
##   g.id, g.room (Rect2, interior in world XY), g.npc, g.crack (or null), g.state
##   ("idle" | "talk" | "done"), g.revealed (0..1), signal friend_met(id, is_new)
##   A hero within 2.4 m sees "△ TALK"; △ (act_p) talks: the lines show in a speech bubble
##   over the friend (△ skips ahead), then the gift: a Friend Badge (saved) + one pickup +
##   1000 points. Gifts come once per RUN (a mission restart or continue doesn't re-gift);
##   talking again later gets the friend's `again` line.
##   The front of the room is a cover that fades away while a hero is inside.
## ======================================================================================

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Kit = preload("res://scripts/bs_kit.gd")
const NPCS = preload("res://scripts/bs_grotto_npcs.gd")
const Art = preload("res://scripts/bs_art.gd")

## Outside looks per friend (visual only). "deco": the cover reads as a piece of the Sogsworth
## deco hall it hangs in (marble panels, brass trim, rivets) instead of a flat rock box.
const LOOKS := {"upperton": "deco"}
const MARBLE := Color("efe6d2")
const BRASS := Color("e0b040")

const SAVE_PATH := "user://bioslop_friends.json"
const INK := Color(0.10, 0.07, 0.13)
const TOTAL := 20
const ROOM_W := 7.0
const ROOM_H := 3.6
const T := 0.5
const HATCH := 1.6        # the trapdoor at the right end of every room floor (the always-there way out)

static var save_path := SAVE_PATH
static var _data = null

const FRIENDS := {
	"purl": {"name": "Auntie Purl", "mission": 1, "gift": "heart", "color": Color("6fd6b0"),
		"blurb": "A retired slop-blob librarian. Knits scarves for lighthouses.",
		"lines": ["Oh! A visitor! Mind the yarn, dear.",
			"I'm knitting a scarf for the lighthouse. It gets so chilly up there.",
			"It's 400 metres long. I'm nearly at the first stripe!",
			"Here, take a heart. And a badge. Library rules."],
		"again": "Shh. Row 9,000. Purl one, purl one, purl one..."},
	"pinch": {"name": "Curator Pinch", "mission": 1, "gift": "spread", "color": Color("ff6a4a"),
		"blurb": "A hermit crab who runs the Grand Museum of One (1) Shell.",
		"lines": ["Welcome to the Grand Museum of One Shell! Tickets are free. Please gasp.",
			"Our exhibit is: a shell. It is VERY shiny.",
			"I live in the other shell. That one is not in the museum. That one is my house.",
			"For being our first visitor this century: a gift from the gift shop!"],
		"again": "The shell is still here. Still shiny. Thank you for asking."},
	"upperton": {"name": "Mr. Upperton", "mission": 1, "gift": "life", "color": Color("a8243a"),
		"blurb": "Sogsworth's lift operator. Waiting for passengers since 1957.",
		"lines": ["Going up? ...You are? Oh, splendid! My first passenger since 1957!",
			"The lift is out of order. It has been out of order for a while.",
			"But I polish the buttons every morning. You must keep up standards.",
			"Please accept this complimentary extra life. Mind the gap!"],
		"again": "Going up? No? Very good. I'll be right here."},
	"glimmer": {"name": "Glimmer", "mission": 2, "gift": "laser", "color": Color("3a5ac8"),
		"blurb": "A lantern fish who is scared of the dark. Collects night-lights.",
		"lines": ["Eep! Oh, phew, you're not the dark.",
			"I'm a lantern fish, but I'm a teeny bit scared of the dark.",
			"So I collect night-lights. Six so far! The deep sea is VERY dark.",
			"You're brave. Take this laser: it's like a night-light that zaps!"],
		"again": "If you find a night-light, it's mine. I mean, please?"},
	"octavia": {"name": "Postie Octavia", "mission": 2, "gift": "goo", "color": Color("b064d8"),
		"blurb": "An octopus mail carrier. Delivers letters nobody sent (they're all nice).",
		"lines": ["Mail call! I have a letter for... you! Nobody sent it, but it's for you.",
			"It says: 'You are doing a great job.' Signed: 'Somebody.'",
			"Eight arms, eight deliveries at once. Postal efficiency!",
			"Here's a parcel too. It's goo grenades. Handle with all arms."],
		"again": "No new mail. But I'll write you one later!"},
	"chuckles": {"name": "Chuckles-9", "mission": 3, "gift": "heavy", "color": Color("ff9a3a"),
		"blurb": "A robot who knows exactly one joke and is very proud of it.",
		"lines": ["GREETINGS. I KNOW ONE JOKE. PREPARE.",
			"WHY DID THE ROCKET GO TO SCHOOL?",
			"TO GET A LITTLE BIT... HIGHER. BA-DUM-TSS.",
			"YOUR LAUGHTER HAS BEEN LOGGED. REWARD DISPENSED."],
		"again": "I AM WORKING ON A SECOND JOKE. IT IS ALSO ABOUT ROCKETS."},
	"pip": {"name": "Pip Countdown", "mission": 3, "gift": "rocket", "color": Color("a8a0b0"),
		"blurb": "A mouse astronaut who has been counting down since Tuesday.",
		"lines": ["T-minus nine million, four hundred... oh! Hello!",
			"I'm counting down to my launch. I started on Tuesday.",
			"I'm not nervous. My ears are just doing a little dance.",
			"Take these rockets! You're more ready than me."],
		"again": "...nine million, three hundred and ninety-nine thousand..."},
	"wobbles": {"name": "Wobbles", "mission": 3, "gift": "heart", "color": Color("8ee04a"),
		"blurb": "A little slop blob who really, REALLY wants to be a rocket.",
		"lines": ["Shh! I'm in disguise. I'm a rocket now.",
			"I made the fins myself. From a box. Rockets love boxes.",
			"One day I'll go WHOOSH right up to space! ...Do I look pointy enough?",
			"You look like you go whoosh a lot. Have a heart!"],
		"again": "Whoosh. Whooosh. Practising."},
	"parsnip": {"name": "Professor Parsnip", "mission": 4, "gift": "heart", "color": Color("f2e2b0"),
		"blurb": "A floating botanist who reads bedtime stories to the tomatoes.",
		"lines": ["Ah! Quietly, please. The tomatoes are sleeping.",
			"In space, plants grow every which way. I read them stories so they grow up.",
			"Tonight's story: 'The Very Hungry Slop.' It's a bit scary for a lettuce.",
			"Here, a fresh heart, grown right here in the station!"],
		"again": "...and the little sprout grew and grew. The end. Shh!"},
	"sock": {"name": "The Lonesome Sock", "mission": 4, "gift": "life", "color": Color("ff7ab0"),
		"blurb": "Floated off the station laundry line years ago. Looking for its pair.",
		"lines": ["Oh! Have you seen another sock? Pink? Stripy? Very handsome?",
			"I floated away from laundry day and never found my way back.",
			"Space is big. But socks are hopeful.",
			"If you see my pair, tell them I said hi. Here, take an extra life!"],
		"again": "Still looking. Still hopeful. Still stripy."},
	"lunelle": {"name": "Lunelle", "mission": 5, "gift": "laser", "color": Color("9ad8ff"),
		"blurb": "A moon-moth poet. Writes long poems about one very nice lamp.",
		"lines": ["Ah, a reader! Would you like to hear a poem?",
			"'O lamp. O lamp so warm and bright. You are... a lamp. And you are light.'",
			"It's a work in progress. All 600 pages are about this lamp.",
			"For my audience: a gift! A laser. It is also, technically, a light."],
		"again": "'O lamp, part two.' ...I'm still writing it."},
	"regolith": {"name": "Granny Regolith", "mission": 5, "gift": "heart", "color": Color("9ad890"),
		"blurb": "A moon-rock tortoise. Bakes cookies out of moon dust. They're crunchy.",
		"lines": ["Come in, come in! You look like you need a cookie.",
			"Moon-dust cookies! Fresh from the oven. They're crunchy. VERY crunchy.",
			"I've lived on the moon for 300 years. The neighbours are quiet.",
			"Have a heart, dearie. It's softer than the cookies."],
		"again": "Another cookie? Mind your teeth!"},
	"ping": {"name": "Ping", "mission": 5, "gift": "spread", "color": Color("4f8aff"),
		"blurb": "A satellite pup who fetches signals and brings them back slobbery.",
		"lines": ["BEEP! Beep beep! Wag wag!",
			"(Ping drops a slightly slobbery radio signal at your feet.)",
			"Beep? Beep beep! (That means 'good friend.')",
			"(Ping digs up something shiny and gives it to you!)"],
		"again": "Beep! (Ping rolls over for belly rubs. It's a metal belly.)"},
	"drizzle": {"name": "Mrs. Drizzle", "mission": 6, "gift": "life", "color": Color("ff8ac8"),
		"blurb": "A slop blob who refuses to be mean. Runs a tiny free tea stand.",
		"lines": ["Hello, dear! Don't worry, I'm one of the NICE blobs.",
			"Everyone else here gloops and growls. I make tea.",
			"Two sugars? Five? It's goo, dear, it's all sugar.",
			"Take this for the road. Go and give that big Slop a good talking-to!"],
		"again": "More tea? It's still free. Still goo."},
	"peekaboo": {"name": "Peekaboo", "mission": 6, "gift": "heavy", "color": Color("c86aff"),
		"blurb": "A very shy little goo-eye who built a cushion fort.",
		"lines": ["...!",
			"...you're not going to shout at me? Everyone here shouts.",
			"I built a fort. It's very safe. You can be in it. Only a little.",
			"I, um... I made you something. Don't look! ...Okay, look."],
		"again": "...hi again. (Peekaboo waves from the fort.)"},
	"rinse": {"name": "Rinse-O", "mission": 7, "gift": "heavy", "color": Color("7dff9a"),
		"blurb": "The cafeteria's dishwasher robot. Has never once seen a clean plate.",
		"lines": ["BLOOP. WELCOME TO THE DISH PIT. MIND THE SUDS.",
			"I HAVE WASHED 9,999,999 PLATES. EACH ONE CAME BACK DIRTY IN 0.4 SECONDS.",
			"ONE DAY I WILL SEE A CLEAN PLATE. I WILL CALL IT... 'GARY.'",
			"PLEASE TAKE THIS. IT IS CLEAN. ENJOY IT WHILE IT LASTS."],
		"again": "PLATE 10,000,000 INCOMING. STILL NOT GARY."},
	"nebbie": {"name": "Nebbie", "mission": 7, "gift": "laser", "color": Color("c86aff"),
		"blurb": "A teeny galaxy who fell into the soup. Calls it a spa day.",
		"lines": ["Oh, hello! Don't mind me, I'm a galaxy. A small one.",
			"I fell in the soup about a million years ago. It's very warm. I'm staying.",
			"I've got four hundred billion stars and one crouton.",
			"Here, have a little starlight. Mind, it's hot!"],
		"again": "Still soaking. The crouton says hi."},
	"cloche": {"name": "Monsieur Cloche", "mission": 7, "gift": "heart", "color": Color("d8e0ea"),
		"blurb": "A retired space waiter. He is a serving dome. He is very elegant.",
		"lines": ["Bonsoir! A table for... ah, the whole squad? Right this way.",
			"I waited tables here for three thousand years. Never dropped a single meatball.",
			"Well. One. It became a moon. We don't talk about it.",
			"For you, the special of the day: one heart, lightly toasted."],
		"again": "Can I interest you in dessert? It's also a heart."},
	"nana": {"name": "Nana Nosh", "mission": 7, "gift": "life", "color": Color("8fe3c4"),
		"blurb": "Madame Munch's mum. Retired. Keeps the good biscuits in a secret pantry.",
		"lines": ["Well, well! Nobody ever finds my pantry. Biscuit?",
			"I'm little Munchie's mum. Oh, she's a big lunch lady now. So proud.",
			"Psst! The Slop is her greens. She hid them in the fridge when she was six. Four billion years ago!",
			"Go on, take this. And tell her Nana says: EAT YOUR VEGETABLES."],
		"again": "Don't tell Munchie I told you. Another biscuit?"},
	# D1 (id 8, "THE DUNE SEA"): a Dune Buddy in a hidden cave hideout in a rock island
	"dusty": {"name": "Dusty Dewdrop", "mission": 8, "gift": "heavy", "color": Color("d9b27a"),
		"blurb": "A Dune Buddy in a very serious stillsuit. Has saved one drop of water for forty years. It's called Gerald.",
		"lines": ["Shh! Walk without rhythm! ...Oh, we're indoors. Never mind. Welcome to my hideout!",
			"This is my stillsuit. It recycles everything. EVERYTHING. Please don't ask.",
			"Forty years I've saved one drop of water. His name is Gerald. Say hi, Gerald.",
			"Those shiny shield goons? Fast shots bounce off. Take this heavy blaster: the slow shot gets through!"],
		"again": "Gerald says thanks for visiting. He's doing great. Still wet."},
}

## Voice hints for AUDIO (`main.sfx.friend_talk(voice: Dictionary)` is called per line when it exists):
## style: warble | squeak | beep | deep | bubbly | whisper | posh | sing,  pitch: 0.5 (low) .. 2.0 (high)
const VOICES := {
	"purl": {"style": "warble", "pitch": 1.1}, "pinch": {"style": "squeak", "pitch": 1.7},
	"upperton": {"style": "posh", "pitch": 0.85}, "glimmer": {"style": "bubbly", "pitch": 1.6},
	"octavia": {"style": "bubbly", "pitch": 1.2}, "chuckles": {"style": "beep", "pitch": 1.0},
	"pip": {"style": "squeak", "pitch": 1.9}, "wobbles": {"style": "bubbly", "pitch": 1.4},
	"parsnip": {"style": "whisper", "pitch": 1.0}, "sock": {"style": "warble", "pitch": 1.3},
	"lunelle": {"style": "sing", "pitch": 1.5}, "regolith": {"style": "warble", "pitch": 0.8},
	"ping": {"style": "beep", "pitch": 1.8}, "drizzle": {"style": "warble", "pitch": 1.2},
	"peekaboo": {"style": "whisper", "pitch": 1.6}, "rinse": {"style": "beep", "pitch": 0.7},
	"nebbie": {"style": "sing", "pitch": 1.7}, "cloche": {"style": "posh", "pitch": 1.0},
	"nana": {"style": "warble", "pitch": 0.9}, "dusty": {"style": "whisper", "pitch": 1.2},
}


## Where each friend lives (GROTTO's plan; LEVELS may move them). [mission, id, x, y, entrance, (opts)]
const PLAN := [
	[1, "pinch", 256.0, 0.0, "high_ledge"],
	[1, "upperton", 680.0, -36.0, "shaft"],
	[1, "purl", 788.0, -36.0, "crack_wall"],
	[2, "octavia", 354.0, -20.0, "crack_wall"],
	[2, "glimmer", 604.0, -90.0, "curtain"],
	[3, "chuckles", 122.0, 1.5, "high_ledge"],
	[3, "wobbles", 262.0, 1.5, "curtain"],
	[3, "pip", 340.0, 0.5, "shaft"],
	[4, "parsnip", 300.0, 1.2, "crack_wall"],
	[4, "sock", 664.0, 3.2, "curtain"],
	[5, "lunelle", 120.0, 0.0, "high_ledge"],
	[5, "ping", 196.0, 0.0, "shaft"],
	[5, "regolith", 584.0, 0.0, "high_ledge"],
	[6, "drizzle", 300.0, 1.2, "curtain"],   # QA (bots b8): raised 1.2 m so a floating swimmer clears the room floor (it snagged at x 307, y 1)
	[6, "peekaboo", 804.0, 0.0, "high_ledge"],
	[7, "nebbie", 100.0, 0.0, "curtain"],
	[7, "cloche", 222.0, 0.0, "shaft"],
	[7, "rinse", 760.0, 0.0, "crack_wall"],
	[7, "nana", 787.0, 0.0, "high_ledge", {"tough": true}],
	[8, "dusty", 340.0, 2.0, "curtain"],   # D1 rock island (LEVELS-A's spot; worm-safe), a sand-fall curtain
]


## One call per mission: places every PLAN friend of mission `idx` under `m`.
## (LEVELS: add `func(): load("res://scripts/bs_grotto.gd").place_mission(self, N)` as a build step.)
static func place_mission(m: Node3D, idx: int) -> Array:
	var out: Array = []
	for row in PLAN:
		if int(row[0]) == idx:
			out.append(place(m, str(row[1]), float(row[2]), float(row[3]), str(row[4]), row[5] if row.size() > 5 else {}))
	return out


static func plan_for(id: String) -> Array:
	for row in PLAN:
		if str(row[1]) == id:
			return row
	return []


static func total() -> int:
	return FRIENDS.size()


## META hook: every friend met (gift moment) calls each listener with (id: String, is_new: bool),
## and calls `on_friend_met(id, is_new)` on every node in group "bs_friend_listener".
static var _listeners: Array = []


static func listen(cb: Callable) -> void:
	if not _listeners.has(cb):
		_listeners.append(cb)


static func unlisten(cb: Callable) -> void:
	_listeners.erase(cb)


static func _notify(tree: SceneTree, id: String, is_new: bool) -> void:
	for cb in _listeners.duplicate():
		if (cb as Callable).is_valid():
			(cb as Callable).call(id, is_new)
		else:
			_listeners.erase(cb)
	if tree != null:
		tree.call_group("bs_friend_listener", "on_friend_met", id, is_new)


static func ids() -> Array:
	return NPCS.IDS.duplicate()


static func mission_friends(idx: int) -> Array:
	var out: Array = []
	for id in NPCS.IDS:
		if int((FRIENDS[id] as Dictionary)["mission"]) == idx:
			out.append(id)
	return out


# ================================================================ save

## The first readable save: the file, then a finished temp (a kill between the two renames),
## then the backup (same pattern as bs_save).
static func _read_raw():
	for p in [save_path, save_path + ".tmp", save_path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary:
			return raw
	return null


## Deletes the file, its temp and its backup (tests: removing only the file would let the
## loader fall back to the .bak). The cache is dropped too.
static func erase_save() -> void:
	for p in [save_path, save_path + ".tmp", save_path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_data = null


static func _load() -> Dictionary:
	if _data != null:
		return _data
	var d := {"found": {}}
	var j = _read_raw()
	if j is Dictionary and (j as Dictionary).get("found") is Dictionary:
		for k in (j["found"] as Dictionary).keys():
			if FRIENDS.has(str(k)):
				d["found"][str(k)] = (j["found"] as Dictionary)[k]
	_data = d
	return d


static func _save() -> bool:
	var d := _load()
	var txt := JSON.stringify({"ver": 1, "found": d["found"]}, "\t")
	var tmp := save_path + ".tmp"
	var bak := save_path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()
		var dir := DirAccess.open(save_path.get_base_dir())
		if dir != null:
			var moved := true
			if FileAccess.file_exists(save_path):
				if FileAccess.file_exists(bak):
					dir.remove(bak.get_file())
				moved = dir.rename(save_path.get_file(), bak.get_file()) == OK
			if moved and dir.rename(tmp.get_file(), save_path.get_file()) == OK:
				return true
	# the swap failed (Windows: a file held open somewhere): write in place, no stray temp
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var w := FileAccess.open(save_path, FileAccess.WRITE)
	if w == null:
		return false
	w.store_string(txt)
	w.close()
	return true


## Forget the cache (the next read comes from disk).
static func reload_save() -> void:
	_data = null


static func reset_save() -> void:
	_data = {"found": {}}
	_save()


static func found_ids() -> Array:
	var out: Array = []
	var fd: Dictionary = _load()["found"]
	for id in NPCS.IDS:
		if fd.has(id):
			out.append(id)
	return out


static func found_count() -> int:
	return found_ids().size()


static func is_found(id: String) -> bool:
	return (_load()["found"] as Dictionary).has(id)


static func mark_found(id: String) -> bool:
	if not FRIENDS.has(id):
		return false
	var fd: Dictionary = _load()["found"]
	if fd.has(id):
		return false
	fd[id] = int(Time.get_unix_time_from_system())
	_save()
	return true


static func summary(idx: int = 0) -> String:
	var s := "FRIENDS FOUND %d/%d" % [found_count(), total()]
	if idx >= 1 and idx <= 9:
		var here := mission_friends(idx)
		var n := 0
		for id in here:
			if is_found(id):
				n += 1
		s += "  (here %d/%d)" % [n, here.size()]
	return s


# ================================================================ build

static func _box(par: Node3D, x0: float, y0: float, x1: float, y1: float, z0: float, z1: float, c: Color, outline: bool = true) -> MeshInstance3D:
	return Toon.box(par, Vector3(x1 - x0, y1 - y0, z1 - z0), c, Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3.ZERO, outline)


static func _solid(g: Node3D, vis: Node3D, x0: float, y0: float, x1: float, y1: float, c: Color, z0: float = -2.9, z1: float = 2.2, front: Node3D = null) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	g.add_child(b)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(x1 - x0, y1 - y0, 6.0)
	cs.shape = sh
	cs.position = Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, -0.3)
	b.add_child(cs)
	if front != null and z1 > 0.45:
		# the part in front of the play plane goes on a fade-tagged node (it can hide a hero)
		_box(vis, x0, y0, x1, y1, z0, 0.45, c)
		_box(front, x0, y0, x1, y1, 0.45, z1, c)
	else:
		_box(vis, x0, y0, x1, y1, z0, z1, c)


static func place(m: Node3D, id: String, x: float, y: float, entrance: String = "crack_wall", opts: Dictionary = {}) -> Node3D:
	var fid := id if FRIENDS.has(id) else "wobbles"
	var fr: Dictionary = FRIENDS[fid]
	var biome := "beach"
	if m != null and m.get("biome") != null:
		biome = str(m.get("biome"))
	var st: Dictionary = opts.get("style", Kit.style(biome))
	var g := GrottoNode.new()
	g.name = "Grotto_" + fid
	g.id = fid
	g.fr = fr
	g.entrance = entrance
	if m != null:
		m.add_child(g)
	var W := float(opts.get("w", ROOM_W))
	var H := float(opts.get("h", {"high_ledge": 9.6 if bool(opts.get("tough", false)) else 7.2, "shaft": 7.6}.get(entrance, 2.6)))
	var x0 := x
	var x1 := x + W
	var fy := y + H                       # room floor top
	g.room = Rect2(x0, fy, W, ROOM_H)
	g.base_y = y
	var shell: Color = (st["rock"] as Color).lerp(st["wall"], 0.5)
	if biome in ["station", "launch"]:
		shell = (st["wall"] as Color).darkened(0.15)
	var trim: Color = st["top"]
	var look := str(opts.get("look", LOOKS.get(fid, "")))
	if look == "deco":
		shell = MARBLE.darkened(0.1)
		trim = BRASS
	var warm: Color = Color("eab27c").lerp(st["wall"], 0.2)
	var wood := Color("c8884a")
	var vis := Node3D.new()      # plain meshes: baked at the end
	vis.name = "Static"
	g.add_child(vis)
	var front := Node3D.new()    # QA: wall fronts that sit before the play plane fade if they hide a hero
	front.name = "WallFronts"
	g.add_child(front)
	Kit.fade_tag(front)
	var porch := 1.6 if entrance != "shaft" else 0.0
	# floor (with a hole over the shaft), roof, right wall
	if entrance == "shaft":
		_solid(g, vis, x0 - T, fy - 0.5, x0, fy, shell)
		_solid(g, vis, x0 + 2.0, fy - 0.5, x1 - HATCH, fy, shell)
	else:
		_solid(g, vis, x0 - T - porch, fy - 0.5, x1 - HATCH, fy, shell)
	_solid(g, vis, x1, fy - 0.5, x1 + T, fy, shell)
	_hatch(g, x1 - HATCH, x1, fy, shell)
	_box(vis, x0 - T - porch, fy - 0.06, x1 - HATCH, fy + 0.08, -2.4, 2.25, wood, false)
	for i in int((W - HATCH) / 1.2):
		_box(vis, x0 + 0.6 + i * 1.2, fy + 0.081, x0 + 0.64 + i * 1.2, fy + 0.09, -2.4, 2.2, wood.darkened(0.3), false)
	# the roof is LOOKS ONLY (QA4 X3): nobody can stand up there (a hero on a 12 m roof became
	# their own respawn spot, then walked off it out of the view: an arcade death loop). From
	# inside it's out of jump reach; from above you just drop into the cosy room.
	_box(vis, x0 - T - 0.3, fy + ROOM_H, x1 + T + 0.3, fy + ROOM_H + 0.7, -2.9, 2.2, shell)
	_box(vis, x0 - T - 0.4, fy + ROOM_H + 0.6, x1 + T + 0.4, fy + ROOM_H + 0.85, -3.0, 2.35, trim)
	_solid(g, vis, x1, fy, x1 + T, fy + ROOM_H, shell, -2.9, 2.2, front)
	# the cosy inside: warm back wall, wainscot, skirting
	_box(vis, x0 - T, fy - 0.5, x1 + T, fy + ROOM_H + 0.2, -2.95, -2.45, warm, false)
	_box(vis, x0, fy, x1, fy + 0.95, -2.44, -2.35, Color("9a5a3a"), false)
	_box(vis, x0, fy + 0.95, x1, fy + 1.05, -2.44, -2.3, Color("ffe0a8").darkened(0.1), false)
	# rock/hull pillars holding it up behind the path
	for px in [x0 + 0.6, x1 - 0.6]:
		_box(vis, px - 0.55, y - 2.0, px + 0.55, fy - 0.5, -3.6, -2.95, shell.darkened(0.25))
	# entrance
	var door_top := fy + 2.5
	match entrance:
		"crack_wall":
			_solid(g, vis, x0 - T, door_top, x0, fy + ROOM_H, shell, -2.9, 2.2, front)
			var cw := CrackWall.new()
			cw.hp = float(opts.get("hp", 5.0))
			cw.rect = Rect2(x0 - T - 0.05, fy, T + 0.1, door_top - fy)
			cw.col = shell
			g.add_child(cw)
			g.crack = cw
		"curtain":
			_solid(g, vis, x0 - T, door_top, x0, fy + ROOM_H, shell, -2.9, 2.2, front)
			# a waterfall of slop spills from the roof past the porch and hides the doorway
			var cu := Curtain.new()
			cu.rect = Rect2(x0 - T - porch - 0.3, y, porch + T + 0.9, fy + ROOM_H + 0.7 - y)
			cu.col = (st["accent"] as Color).lerp(Color("7dff4f"), 0.5)
			if biome == "desert":
				cu.col = Color("e8c07a")   # D1/D2: a falling-sand curtain, not slop
			g.add_child(cu)
			Kit.fade_tag(cu)   # CORE's occluder fade: the waterfall fades if it hides a hero on the path
		"high_ledge":
			_solid(g, vis, x0 - T, door_top, x0, fy + ROOM_H, shell, -2.9, 2.2, front)
		"shaft":
			_solid(g, vis, x0 - T, fy, x0, fy + ROOM_H, shell, -2.9, 2.2, front)
	g.door_x = x0 - T - porch
	# approach
	var plats: Array = []
	match entrance:
		"crack_wall", "curtain":
			plats.append(Kit.platform(g, x0 - T - porch - 1.7, y + 1.3, 1.5, st))
		"high_ledge":
			var e := x0 - T - porch
			if bool(opts.get("tough", false)):
				# the hardest climb in the game: five narrow steps, two of them sliding
				plats.append(Kit.platform(g, e - 14.6, y + 1.3, 1.0, st))
				plats.append(Kit.platform(g, e - 12.0, fy - 7.8, 0.7, st))
				var t1: Node3D = Kit.platform(g, e - 9.0, fy - 5.8, 0.85, st)
				Kit.mover(t1, Vector3(1.3, 0, 0), 2.6)
				plats.append(t1)
				plats.append(Kit.platform(g, e - 5.6, fy - 3.9, 0.65, st))
				var t2: Node3D = Kit.platform(g, e - 2.6, fy - 2.0, 0.85, st)
				Kit.mover(t2, Vector3(0, 1.0, 0), 2.2, 0.5)
				plats.append(t2)
			else:
				plats.append(Kit.platform(g, e - 8.9, y + 1.3, 1.1, st))
				var mid: Node3D = Kit.platform(g, e - 6.0, fy - 4.0, 0.9, st)
				Kit.mover(mid, Vector3(0.9, 0, 0), 3.2)
				plats.append(mid)
				plats.append(Kit.platform(g, e - 2.9, fy - 2.0, 0.9, st))
		"shaft":
			var wb := y + 3.4
			_solid(g, vis, x0 - T, wb, x0, fy, shell)
			_solid(g, vis, x0 + 2.0, wb, x0 + 2.0 + T, fy - 0.5, shell)
			_box(vis, x0, wb, x0 + 2.0, fy, -2.95, -2.45, warm.darkened(0.35), false)
			var yy := 1.5
			var si := 0
			while yy < H - 0.9:
				plats.append(Kit.platform(g, x0 + (0.05 if si % 2 == 0 else 0.85), y + yy, 1.1, st))
				yy += 2.0
				si += 1
			plats.append(Kit.platform(g, x0 + 0.0, fy, 2.0, st))
			# a little glow at the bottom of the shaft (the hint)
			var hint := NPCS.glow(g, 0.12, Color("ffcf7a"), Vector3(x0 + 1.0, wb - 0.1, -1.0), 2.5)
			hint.scale = Vector3(4.0, 0.6, 1.0)
	g.plats = plats
	# CORE's occluder fade: the outside approach (ledges, shaft slats) fades while it hides a hero.
	# The room itself stays untagged; so does the shaft's top landing, which sits in the room floor.
	for pl in plats:
		if entrance == "shaft" and pl == plats[plats.size() - 1]:
			(pl as Node).remove_from_group("bs_cam_fade")   # Kit.platform tags itself; this one is room floor
		else:
			Kit.fade_tag(pl)
	# fairy lights under the ceiling
	var bulbs := [Color("ffd27a"), Color("ff9ad8"), Color("9affd0"), Color("ffe07a"), Color("9ad8ff")]
	var nb := int(W / 0.9)
	for i in nb + 1:
		var bx := x0 + 0.3 + (W - 0.6) * float(i) / float(nb)
		var sag := sin(float(i) / float(nb) * PI) * 0.35
		NPCS.glow(g, 0.075, bulbs[i % bulbs.size()], Vector3(bx, fy + ROOM_H - 0.25 - sag, -1.9), 2.6)
	# a doormat + welcome sign by the door
	_box(vis, x0 + 0.1, fy, x0 + 1.2, fy + 0.04, -0.6, 0.6, Color("c8603a"), false)
	# the friend's furniture + the friend
	var pr := Node3D.new()
	pr.position = Vector3(x0 + W * 0.5 + 0.3, fy, 0)
	vis.add_child(pr)
	NPCS.props(fid, pr)
	for ch in pr.get_children():
		if ch is Label3D:
			g.signs.append(ch)
	var npc: Node3D = NPCS.build(fid)
	npc.position = Vector3(x0 + W * 0.5 + 0.4, fy, -0.25)
	npc.scale = Vector3.ONE * (1.35 if fid in ["pip", "ping", "pinch", "glimmer"] else 1.15)
	npc.set("height", float(npc.get("height")) * npc.scale.x)
	g.add_child(npc)
	g.npc = npc
	# the front cover (fades while a hero is inside) + its outside hints
	var cov := Rect2(x0, fy, W, ROOM_H)
	g.veil = _veil(g, cov, shell, look != "deco")
	if entrance == "shaft":
		g.veil2 = _veil(g, Rect2(x0 - T, y + 3.4, 2.0 + 2.0 * T, fy - 0.5 - (y + 3.4)), shell, look != "deco")
	if look == "deco":
		_deco_face(g.veil, cov.size, shell, Vector2(W * 0.18, 0.35), 0)
		if g.veil2 != null:
			_deco_face(g.veil2, Vector2(2.0 + 2.0 * T, fy - 0.5 - (y + 3.4)), shell, Vector2(99, 99), 1)
		g.cover_rect2 = Rect2(x0 - T, y + 1.0, 2.0 + 2.0 * T, fy - y)
	# a round window glowing warm on the cover (something cosy is in there)
	var w1 := NPCS.glow(g.veil, 0.4, Color("ffcf7a"), Vector3(W * 0.18, 0.35, 0.32), 1.8)
	w1.scale = Vector3(1, 1, 0.15)
	var wr := Toon.add_mesh(g.veil, Toon.torus_mesh(0.38, 0.5), Color("6a4a2a"), Vector3(W * 0.18, 0.35, 0.34), Vector3(90, 0, 0), false)
	wr.scale = Vector3(1, 0.4, 1)
	Toon.box(g.veil, Vector3(0.08, 0.8, 0.04), Color("6a4a2a"), Vector3(W * 0.18, 0.35, 0.38), Vector3.ZERO, false)
	Toon.box(g.veil, Vector3(0.8, 0.08, 0.04), Color("6a4a2a"), Vector3(W * 0.18, 0.35, 0.38), Vector3.ZERO, false)
	for v in [g.veil, g.veil2]:
		if v == null:
			continue
		Kit.fade_tag(v)   # QA: a hero passing behind the house front (outside) must not vanish
		for ch in (v as Node).get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).material_override != null:
				var um := (ch as MeshInstance3D).material_override.duplicate() as StandardMaterial3D
				um.next_pass = null
				(ch as MeshInstance3D).material_override = um
	# a little lantern hanging by the way in
	var lx := x0 - T - 0.45 if entrance != "shaft" else x0 + 1.0
	var ly := fy + ROOM_H - 0.2 if entrance != "shaft" else y + 3.2
	Toon.cyl(g, 0.015, 0.015, 0.5, INK, Vector3(lx, ly + 0.25, 1.4), Vector3.ZERO, false)
	Toon.cyl(g, 0.16, 0.12, 0.08, Color("3a2a40"), Vector3(lx, ly, 1.4), Vector3.ZERO, false)
	NPCS.glow(g, 0.14, Color("ffcf7a"), Vector3(lx, ly - 0.16, 1.4), 2.6)
	GM.bake(vis)
	return g


## The trapdoor: solid until a hero inside pushes against the right wall (~0.35 s) or presses
## down+✕ on it; then it swings open for a moment and drops them back to the main path.
static func _hatch(g: Node3D, hx0: float, hx1: float, fy: float, shell: Color) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	g.add_child(b)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(hx1 - hx0, 0.5, 6.0)
	cs.shape = sh
	cs.position = Vector3((hx0 + hx1) * 0.5, fy - 0.25, -0.3)
	b.add_child(cs)
	# QA: hinged along the BACK edge, so the open lid drops against the back wall and never
	# stands between the camera and a hero (swinging up/down in x, its 4.6 m depth hid them)
	var hinge := Node3D.new()
	hinge.position = Vector3(hx1, fy, -2.4)
	g.add_child(hinge)
	Kit.fade_tag(hinge)
	Toon.box(hinge, Vector3(hx1 - hx0, 0.5, 4.6), shell, Vector3(-(hx1 - hx0) * 0.5, -0.25, 2.3))
	Toon.box(hinge, Vector3(hx1 - hx0, 0.08, 4.6), Color("a86a3a"), Vector3(-(hx1 - hx0) * 0.5, 0.04, 2.3), Vector3.ZERO, false)
	Toon.box(hinge, Vector3(0.1, 0.1, 0.9), Color("ffcf5a"), Vector3(-(hx1 - hx0) + 0.25, 0.1, 2.8), Vector3.ZERO, false)
	var l := Label3D.new()
	l.text = "EXIT\n▼"
	l.font_size = 40
	l.pixel_size = 0.008
	l.outline_size = 12
	l.modulate = Color("ffe9b0")
	l.outline_modulate = INK
	l.position = Vector3((hx0 + hx1) * 0.5, fy + 1.1, -2.2)
	l.visible = false
	g.add_child(l)
	g.hatch_body = b
	g.hatch_lid = hinge
	g.hatch_rect = Rect2(hx0, fy - 0.5, hx1 - hx0, 0.5)
	g.hatch_sign = l


static func _veil(g: Node3D, r: Rect2, c: Color, boulders: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(r.size.x, r.size.y, 0.25)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c.darkened(0.05)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	mi.position = Vector3(r.get_center().x, r.get_center().y, 2.12)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(mi)
	# a few darker boulders / panels on it so it reads as solid stuff
	for i in (3 if boulders else 0):
		var b := Toon.ball(mi, 0.45 + 0.15 * float(i % 2), c.darkened(0.2), Vector3((float(i + 1) / 3.0 - 0.5) * r.size.x * 0.8, (0.25 if i % 2 == 0 else -0.22) * r.size.y, 0.12), Vector3(1.4, 0.8, 0.15), false)
		b.material_override = mat.duplicate()
		(b.material_override as StandardMaterial3D).albedo_color = c.darkened(0.2)
	return mi


## Deco-hall dressing on a cover's front face (ART's kit: inset marble panels with brass frames,
## a brass frieze + base band, rivets, a little nameless brass plaque). Children of the cover
## so they fade with it; each gets its OWN material (the fade writes alpha into it).
## `win`: the round window's centre in cover-local XY (panels leave it room).
static func _deco_face(v: MeshInstance3D, sz: Vector2, wall: Color, win: Vector2, seed_v: int) -> void:
	if v == null:
		return
	var b := Art.begin()
	var z := 0.125
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	# frieze + base band
	Art.rect(b, -hx, hy - 0.32, hx, hy - 0.08, z + 0.01, BRASS)
	Art.rect(b, -hx, hy - 0.4, hx, hy - 0.34, z + 0.01, BRASS.darkened(0.35))
	Art.rect(b, -hx, -hy + 0.06, hx, -hy + 0.26, z + 0.01, BRASS.darkened(0.15))
	# a row of deco chevrons in the frieze
	var cx := -hx + 0.5
	while cx < hx - 0.3:
		Art.poly(b, PackedVector2Array([Vector2(cx - 0.16, hy - 0.28), Vector2(cx, hy - 0.12), Vector2(cx + 0.16, hy - 0.28)]), z + 0.02, BRASS.darkened(0.3))
		cx += 0.7
	# inset panels: columns ~1.6 m wide, rows split by a rail; skip the window's panel
	var cols := maxi(1, int(round(sz.x / 1.7)))
	var rows := 2 if sz.y > 2.6 else 1
	var y_top := hy - 0.55
	var y_bot := -hy + 0.4
	var cw := (sz.x - 0.4) / float(cols)
	var rh := (y_top - y_bot) / float(rows)
	for c in cols:
		for r in rows:
			var a := -hx + 0.2 + c * cw + 0.12
			var e := a + cw - 0.24
			var p0 := y_bot + r * rh + 0.1
			var p1 := p0 + rh - 0.2
			if win.x > a - 0.45 and win.x < e + 0.45 and win.y > p0 - 0.45 and win.y < p1 + 0.45:
				# the window's panel: a brass frame plate behind the porthole instead
				Art.rect(b, win.x - 0.62, win.y - 0.62, win.x + 0.62, win.y + 0.62, z + 0.01, wall.darkened(0.22))
				continue
			Art.inset_panel(b, a, p0, e, p1, z, wall, BRASS)
			var mx := (a + e) * 0.5
			var my := (p0 + p1) * 0.5
			var rr := minf(0.28, (p1 - p0) * 0.25)
			Art.poly(b, PackedVector2Array([Vector2(mx, my + rr), Vector2(mx + rr * 1.3, my), Vector2(mx, my - rr), Vector2(mx - rr * 1.3, my)]), z + 0.03, BRASS.darkened(0.1))
	# rivets down both edges and a brass plaque (no name: a secret is a secret)
	var ry := -hy + 0.5
	while ry < hy - 0.5:
		Art.bolt(b, -hx + 0.1, ry, z + 0.02, 0.045, BRASS.darkened(0.2))
		Art.bolt(b, hx - 0.1, ry, z + 0.02, 0.045, BRASS.darkened(0.2))
		ry += 0.6
	if sz.x > 3.0:
		Art.bevel_box(b, Vector3(hx * 0.45, -hy + 0.55, z + 0.03), Vector3(1.0, 0.3, 0.05), BRASS, BRASS.darkened(0.25), 0.02, 0.0)
	var mi := Art.out(v, b, false, "DecoFace")
	var m := (Art.mat(false) as StandardMaterial3D).duplicate() as StandardMaterial3D
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ================================================================ runtime nodes

## The breakable cracked wall (team -1 like crates: only heroes' shots hurt it).
class CrackWall extends Node3D:
	const TN = preload("res://scripts/toon.gd")
	signal opened
	var team := -1
	var alive := true
	var hp := 5.0
	var rect := Rect2()
	var col := Color("8a7a6a")
	var body: StaticBody3D
	var vis: Node3D
	var flash := 0.0

	func _ready() -> void:
		add_to_group("bs_hittable")
		add_to_group("bs_crack_wall")
		body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(rect.size.x, rect.size.y, 6.0)
		cs.shape = sh
		cs.position = Vector3(rect.get_center().x, rect.get_center().y, -0.3)
		body.add_child(cs)
		vis = Node3D.new()
		vis.position = Vector3(rect.get_center().x, rect.get_center().y, 0)
		add_child(vis)
		TN.box(vis, Vector3(rect.size.x, rect.size.y, 5.0), col.lightened(0.05), Vector3(0, 0, -0.35))
		# zig-zag cracks with warm light leaking through
		var h := rect.size.y
		var pts := [Vector2(0.0, 0.45), Vector2(-0.12, 0.2), Vector2(0.1, -0.05), Vector2(-0.08, -0.3), Vector2(0.05, -0.48)]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i] * Vector2(1, h)
			var b: Vector2 = pts[i + 1] * Vector2(1, h)
			var mid := (a + b) * 0.5
			var ang := atan2(b.y - a.y, b.x - a.x)
			for side in [-1.0, 1.0]:
				var cr := TN.box(vis, Vector3(a.distance_to(b) + 0.05, 0.09, 0.04), Color("ffcf7a"), Vector3(mid.x, mid.y, 2.2 * side), Vector3(0, 0, rad_to_deg(ang)), false)
				cr.material_override = TN.mat(Color("ffcf7a"), false, 2.4)
		var lbl := Label3D.new()
		lbl.text = "!"
		lbl.font_size = 64
		lbl.pixel_size = 0.008
		lbl.modulate = Color("ffe9b0")
		lbl.outline_size = 12
		lbl.outline_modulate = Color(0.1, 0.07, 0.13)
		lbl.position = Vector3(-0.1, h * 0.5 + 0.35, 2.3)
		lbl.name = "Hint"
		vis.add_child(lbl)

	func bs_box() -> Rect2:
		return rect

	func bs_hit(dmg: float, _at: Vector3, _kind: String, from: Node) -> void:
		if not alive:
			return
		hp -= maxf(1.0, dmg)
		flash = 0.1
		vis.position.x = rect.get_center().x + 0.07 * (1.0 if randf() < 0.5 else -1.0)
		var mn := get_tree().get_first_node_in_group("bs_main") if is_inside_tree() else null
		if mn != null and mn.has_method("play_sfx"):
			mn.play_sfx("hit", Vector3(rect.get_center().x, rect.get_center().y, 0))
		if hp <= 0.0:
			_break(from)

	func _break(_from: Node) -> void:
		alive = false
		var c := Vector3(rect.get_center().x, rect.get_center().y, 0)
		var mn := get_tree().get_first_node_in_group("bs_main") if is_inside_tree() else null
		if mn != null:
			if mn.has_method("play_sfx"):
				mn.play_sfx("crate_break", c)
			if mn.get("fx") != null:
				for i in 14:
					mn.fx.chip(c + Vector3(0, randf_range(-1.0, 1.0), 0), Vector3(randf_range(-2, 7), randf_range(2, 9), randf_range(-1, 2)), randf_range(0.2, 0.45), 1.2, col if i % 2 == 0 else col.darkened(0.3), 22.0)
				mn.fx.puff(c, Color(0.9, 0.85, 0.75), 6)
				mn.fx.confetti(c, 12)
			if mn.has_method("shake"):
				mn.shake(0.25)
		body.queue_free()
		vis.queue_free()
		opened.emit()

	func _physics_process(delta: float) -> void:
		if flash > 0.0 and vis != null and is_instance_valid(vis):
			flash -= delta
			if flash <= 0.0:
				vis.position.x = rect.get_center().x


## A curtain of falling slop over a doorway (no collision). It parts while a hero is in it.
class Curtain extends Node3D:
	var rect := Rect2()
	var col := Color("9aff4f")
	var visual_only := false
	var mat: ShaderMaterial
	var part := 0.0
	const SH := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 col : source_color;
uniform float part = 0.0;
void fragment() {
	float x = UV.x * 9.0;
	float s = sin(x * 3.1 + sin(x * 1.7) * 2.0);
	float flow = fract(UV.y * 3.0 - TIME * 1.6 + s * 0.3);
	float streak = smoothstep(0.2, 0.9, sin(x * 6.0 + s) * 0.5 + 0.5);
	float a = mix(0.62, 0.9, streak) * (0.75 + 0.25 * flow);
	ALBEDO = mix(col.rgb, vec3(1.0), 0.18 * flow * streak);
	EMISSION = col.rgb * 0.5;
	ALPHA = a * (1.0 - part * 0.75);
}
"""

	func _ready() -> void:
		var sh := Shader.new()
		sh.code = SH
		mat = ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("col", col)
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = rect.size
		mi.mesh = q
		mi.material_override = mat
		mi.position = Vector3(rect.get_center().x, rect.get_center().y, 1.3)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		# a foamy splash where it lands
		for i in 4:
			var f := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.35
			sm.height = 0.4
			f.mesh = sm
			var fm := StandardMaterial3D.new()
			fm.albedo_color = col.lerp(Color.WHITE, 0.5)
			fm.emission_enabled = true
			fm.emission = col
			fm.emission_energy_multiplier = 0.4
			f.material_override = fm
			f.position = Vector3(rect.position.x + 0.3 + i * rect.size.x / 4.0, rect.position.y + 0.05, 1.3)
			add_child(f)

	func _physics_process(delta: float) -> void:
		if visual_only:
			return
		var mn := get_tree().get_first_node_in_group("bs_main")
		var inside := false
		if mn != null:
			for p in mn.players:
				if is_instance_valid(p) and rect.grow(0.6).has_point(Vector2(p.global_position.x, p.global_position.y + 0.8)):
					inside = true
		part = move_toward(part, 1.0 if inside else 0.0, delta * 4.0)
		mat.set_shader_parameter("part", part)


## The grotto itself: reveal, talk cue, dialog bubble, gift.
class GrottoNode extends Node3D:
	signal friend_met(id, is_new)
	var id := ""
	var fr: Dictionary = {}
	var entrance := ""
	var room := Rect2()
	var base_y := 0.0           # the main-path ground height the grotto was placed on
	var cover_rect2 := Rect2()
	var door_x := 0.0
	var npc: Node3D
	var crack: Node3D = null
	var plats: Array = []
	var veil: MeshInstance3D
	var veil2: MeshInstance3D = null
	var veil_glow: Array = []
	var revealed := 0.0
	var force_reveal := -1.0   # lineup/screenshots: pin the cover fade (0..1)
	var state := "idle"
	var line_i := 0
	var line_t := 0.0
	var line_dur := 3.0
	var lines: Array = []
	var talker: Node = null
	var gave := false
	var gifts := 0             # pickups handed out by this node (tests)
	var hatch_body: StaticBody3D
	var hatch_lid: Node3D
	var hatch_rect := Rect2()
	var hatch_sign: Label3D
	var hatch_open := 0.0       # seconds left open
	var hatch_opens := 0        # (tests)
	var _push := {}             # player instance id -> seconds pushing the right wall
	var focus_id := -1          # bs_camera focus while a hero is inside
	var focus_w := 0.0
	## VISIT GRACE (QA4 X3): a hero visiting a friend holds the shared camera for the rest of the
	## squad only for GRACE s (longer while they're mid-chat, up to TALK_CAP). Then the camera
	## lets go, the room scrolls off and the straggler slingshot flings the visitor to the squad.
	## Everybody inside (or solo) = no clock: stay as long as you like.
	const GRACE := 10.0
	const TALK_CAP := 30.0
	var visit_t := 0.0          # seconds a hero has been visiting while someone else waits
	var _empty_t := 99.0        # seconds since anyone was inside
	var _told := false
	var guests: Array = []      # heroes inside the room this frame
	var waiting: Array = []     # living heroes elsewhere (not in or near the room)
	var _music_in := false      # AUDIO: the cosy "friends" theme is on (music.room)
	var _music_out := 0.0
	var _out_t := 0.0
	var _near := false
	var cue: Label3D
	var bubble: Node3D
	var b_text: Label3D
	var b_name: Label3D
	var b_bg: MeshInstance3D
	var b_ink: MeshInstance3D
	var _bt := 0.0
	var _cue_hold := 0.0
	var signs: Array = []       # wall signs: they fade out while the cue or a bubble is up
	var _sign_a := 1.0

	func _ready() -> void:
		add_to_group("bs_grotto")
		process_physics_priority = 10
		cue = Label3D.new()
		cue.text = "△ TALK"
		cue.font_size = 56
		cue.pixel_size = 0.0085
		cue.outline_size = 16
		cue.modulate = Color("ffe14f")
		cue.outline_modulate = Color(0.1, 0.07, 0.13)
		cue.no_depth_test = true
		cue.render_priority = 5
		cue.visible = false
		add_child(cue)
		bubble = Node3D.new()
		bubble.visible = false
		add_child(bubble)
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(1, 0.99, 0.95, 0.99)
		bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bm.no_depth_test = true
		bm.render_priority = 6
		var im := StandardMaterial3D.new()
		im.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		im.albedo_color = Color(0.1, 0.07, 0.13, 0.99)
		im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		im.no_depth_test = true
		im.render_priority = 5
		b_ink = MeshInstance3D.new()
		b_ink.mesh = QuadMesh.new()
		b_ink.material_override = im
		bubble.add_child(b_ink)
		b_bg = MeshInstance3D.new()
		b_bg.mesh = QuadMesh.new()
		b_bg.material_override = bm
		bubble.add_child(b_bg)
		var tail := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.5, 0.45, 0.01)
		tail.mesh = pm
		tail.material_override = im
		tail.rotation_degrees = Vector3(0, 0, 180)
		tail.name = "Tail"
		bubble.add_child(tail)
		var tail2 := MeshInstance3D.new()
		var pm2 := PrismMesh.new()
		pm2.size = Vector3(0.36, 0.33, 0.01)
		tail2.mesh = pm2
		tail2.material_override = bm
		tail2.rotation_degrees = Vector3(0, 0, 180)
		tail2.name = "Tail2"
		bubble.add_child(tail2)
		b_text = Label3D.new()
		b_text.font_size = 46
		b_text.pixel_size = 0.0068
		b_text.modulate = Color(0.1, 0.07, 0.13)
		b_text.outline_size = 0
		b_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_text.width = 560.0
		b_text.no_depth_test = true
		b_text.render_priority = 8
		bubble.add_child(b_text)
		b_name = Label3D.new()
		b_name.font_size = 40
		b_name.pixel_size = 0.0068
		b_name.outline_size = 12
		b_name.modulate = (fr.get("color", Color.WHITE) as Color).lightened(0.25)
		b_name.outline_modulate = Color(0.1, 0.07, 0.13)
		b_name.no_depth_test = true
		b_name.render_priority = 9
		b_name.text = str(fr.get("name", "")).to_upper()
		bubble.add_child(b_name)

	func _main() -> Node:
		return get_tree().get_first_node_in_group("bs_main") if is_inside_tree() else null

	func _players() -> Array:
		var mn := _main()
		if mn == null:
			return []
		var out: Array = []
		for p in mn.players:
			if is_instance_valid(p) and bool(p.alive) and p.get("in_vehicle") == null:
				out.append(p)
		return out

	func _physics_process(delta: float) -> void:
		_bt += delta
		var ps := _players()
		var inside := false
		var best: Node3D = null
		var bd := INF
		var np: Vector3 = npc.global_position if npc != null else global_position
		guests.clear()
		for p in ps:
			var pp: Vector3 = (p as Node3D).global_position
			var c2 := Vector2(pp.x, pp.y + 0.8)
			if room.grow(0.7).has_point(c2) or (cover_rect2.size.x > 0.0 and cover_rect2.has_point(c2)):
				inside = true
				guests.append(p)
			var d := Vector2(pp.x - np.x, pp.y - np.y).length()
			if d < bd:
				bd = d
				best = p
		_exits(ps, delta)
		_off_the_walls(ps)
		_camera(inside, delta)
		_room_music(inside, delta)
		# reveal the inside
		revealed = move_toward(revealed, 1.0 if inside else 0.0, delta * 2.5) if force_reveal < 0.0 else force_reveal
		_fade(veil)
		_fade(veil2)
		# the friend notices you
		if npc != null and npc.has_method("look_at_x"):
			if best != null and bd < (4.2 if _near else 3.4):
				npc.look_at_x(best.global_position.x, 1.0)
				if not _near:
					_near = true
					npc.notice()
			else:
				npc.look_at_x(np.x, 0.0)
				_near = false
		var h: float = float(npc.get("height")) if npc != null else 1.5
		_cue_hold = maxf(0.0, _cue_hold - delta)
		cue.visible = state != "talk" and best != null and bd < 2.4 and _cue_hold <= 0.0
		cue.position = np + Vector3(-1.0, minf(h + 0.2, room.size.y - 0.5) + sin(_bt * 5.0) * 0.08, 1.2)
		cue.text = "△ TALK"
		# talk
		match state:
			"idle", "done":
				for p in ps:
					var pp2: Vector3 = (p as Node3D).global_position
					if Vector2(pp2.x - np.x, pp2.y - np.y).length() < 2.4 and bool((p.get("inp") as Dictionary).get("act_p", false)):
						start_talk(p)
						break
			"talk":
				line_t += delta
				var skip := false
				if line_t > 0.3:
					for p in ps:
						var pp3: Vector3 = (p as Node3D).global_position
						if Vector2(pp3.x - np.x, pp3.y - np.y).length() < 6.0 and bool((p.get("inp") as Dictionary).get("act_p", false)):
							skip = true
				if line_t >= line_dur or skip:
					_next_line()
		_sign_a = move_toward(_sign_a, 0.0 if (bubble.visible or cue.visible) else 1.0, delta * 5.0)
		for sg in signs:
			if is_instance_valid(sg):
				(sg as Label3D).modulate.a = _sign_a
				(sg as Label3D).outline_modulate.a = _sign_a
				(sg as Label3D).visible = _sign_a > 0.02
		if bubble.visible:
			var k := minf(1.0, line_t / 0.12)
			bubble.scale = Vector3.ONE * (0.6 + 0.4 * k)
			bubble.position = np + Vector3(0, h + 0.35, 1.2)

	## The way out: the trapdoor at the right end of the floor.
	func _exits(ps: Array, delta: float) -> void:
		if hatch_body == null:
			return
		var trig := false
		var any_in := false
		for p in ps:
			var pp: Vector3 = (p as Node3D).global_position
			if not room.grow(0.3).has_point(Vector2(pp.x, pp.y + 0.8)):
				_push.erase(p.get_instance_id())
				continue
			any_in = true
			var inp: Dictionary = p.get("inp") if p.get("inp") is Dictionary else {}
			var mv: Vector2 = inp.get("move", Vector2.ZERO)
			var over := pp.x > hatch_rect.position.x - 0.2
			var k: int = p.get_instance_id()
			if over and mv.x > 0.5:
				_push[k] = float(_push.get(k, 0.0)) + delta
			else:
				_push[k] = 0.0
			if float(_push[k]) > 0.35 or (over and mv.y < -0.5 and bool(inp.get("jump_p", false))):
				trig = true
		if hatch_sign != null:
			hatch_sign.visible = any_in and revealed > 0.5
		if trig and hatch_open <= 0.0:
			hatch_opens += 1
			var mn := _main()
			if mn != null and mn.has_method("play_sfx"):
				mn.play_sfx("crate_break", Vector3(hatch_rect.get_center().x, hatch_rect.position.y, 0))
		if trig:
			hatch_open = 0.9
		if hatch_open > 0.0:
			hatch_open = maxf(0.0, hatch_open - delta)
		var open := hatch_open > 0.0
		hatch_body.collision_layer = 0 if open else 1
		if open:
			# QA: a swimming hero (M6 trench room) floats, so the open trapdoor pulls everyone over it down
			for p in ps:
				var hp: Vector3 = (p as Node3D).global_position
				if hp.x > hatch_rect.position.x - 0.1 and hp.x < hatch_rect.end.x + 0.1 and room.grow(0.3).has_point(Vector2(hp.x, hp.y + 0.8)):
					var pb := p as CharacterBody3D
					if pb != null:
						pb.velocity.y = minf(pb.velocity.y, 0.0)
					(p as Node3D).global_position.y -= 4.0 * delta
		if hatch_lid != null:
			# QA: drops down against the back wall (swinging up in x, the 4.6 m deep lid stood in the room and hid heroes)
			hatch_lid.rotation.x = lerp_angle(hatch_lid.rotation.x, 1.5 if open else 0.0, minf(1.0, delta * 14.0))

	## Ask CORE's camera to frame the room while a hero is inside.
	func _camera(inside: bool, delta: float) -> void:
		var mn := _main()
		var cam = mn.get("cam") if mn != null else null
		if cam == null or not cam.has_method("add_focus"):
			return
		# who's waiting for the visitor (alive, on the field, not in or near the room)
		waiting.clear()
		var near := room.grow(4.0)
		var living: Array = mn.living_players() if mn.has_method("living_players") else _players()
		for p in living:
			if guests.has(p):
				continue
			var pp: Vector3 = (p as Node3D).global_position
			if not near.has_point(Vector2(pp.x, pp.y + 0.8)) and not (cover_rect2.size.x > 0.0 and cover_rect2.grow(1.0).has_point(Vector2(pp.x, pp.y + 0.8))):
				waiting.append(p)
		if inside:
			_empty_t = 0.0
			if not waiting.is_empty():
				visit_t += delta
		else:
			_empty_t += delta
			if _empty_t > 3.0:          # a real goodbye (not a hop down the shaft and back)
				visit_t = 0.0
				_told = false
		var hold := inside and (waiting.is_empty() or visit_t < GRACE or (state == "talk" and visit_t < TALK_CAP))
		if hold:
			_out_t = 0.0
			# someone waiting: frame room + squad fully (zooms out to show both) and keep the
			# visitor from being flung while the grace lasts
			var w := 0.85 if waiting.is_empty() else 1.0
			if focus_id < 0 or not is_equal_approx(w, focus_w):
				if focus_id >= 0:
					cam.remove_focus(focus_id)
				focus_id = int(cam.add_focus(room.grow(1.2), w))
				focus_w = w
			if not waiting.is_empty():
				for g in guests:
					if is_instance_valid(g) and g.get("_pin_t") != null:
						g.set("_pin_t", 0.0)
				if not _told and visit_t > 1.5:
					_told = true
					_tell_waiting(mn)
		elif focus_id >= 0:
			_out_t += delta
			if _out_t > (0.0 if inside else 0.6):   # grace over: let go at once
				cam.remove_focus(focus_id)
				focus_id = -1

	## Nobody perches on the room's wall tops (under the see-through roof): slide them into the room.
	func _off_the_walls(ps: Array) -> void:
		var top := room.end.y
		for p in ps:
			var pp: Vector3 = (p as Node3D).global_position
			if pp.y > top - 0.35 and pp.y < top + 1.2 and pp.x > room.position.x - T - 0.6 and pp.x < room.end.x + T + 0.6 and bool(p.get("on_ground")):
				(p as Node3D).global_position.x += 0.14 * signf(room.get_center().x - pp.x)

	## A friendly nudge over the waiting heroes: who's visiting (they'll be flung back soon).
	func _tell_waiting(mn: Node) -> void:
		var fxn = mn.get("fx")
		if fxn == null or not fxn.has_method("text") or guests.is_empty():
			return
		var g: Node3D = guests[0]
		var slot := int(g.get("slot")) if g.get("slot") != null else 0
		var col: Color = g.get("color") if g.get("color") is Color else Color("ffd23f")
		for p in waiting:
			fxn.text((p as Node3D).global_position + Vector3(0, 2.9, 0), "P%d IS VISITING A FRIEND!" % (slot + 1), col.lightened(0.3), 1.0)

	## AUDIO: swap in the cosy "friends" theme while a hero is inside (level theme resumes after).
	func _room_music(inside: bool, delta: float) -> void:
		if inside:
			_music_out = 0.0
			if not _music_in:
				var mn := _main()
				var mu = mn.get("music") if mn != null else null
				if mu != null and mu.has_method("room") and mu.has_method("room_end"):
					_music_in = true
					mu.room("friends")
		elif _music_in:
			_music_out += delta
			if _music_out > 0.6:
				_room_music_end()

	func _room_music_end() -> void:
		if not _music_in:
			return
		_music_in = false
		var mn := _main()
		var mu = mn.get("music") if mn != null else null
		if mu != null and is_instance_valid(mu) and mu.has_method("room_end"):
			mu.room_end()

	func _exit_tree() -> void:
		_room_music_end()
		if focus_id >= 0:
			var mn := _main()
			if mn != null and mn.get("cam") != null and is_instance_valid(mn.cam) and mn.cam.has_method("remove_focus"):
				mn.cam.remove_focus(focus_id)
			focus_id = -1

	func _fade(v: MeshInstance3D) -> void:
		if v == null:
			return
		var a := 1.0 - revealed
		v.visible = a > 0.02
		var m := v.material_override as StandardMaterial3D
		m.albedo_color.a = a
		for ch in v.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).material_override is StandardMaterial3D:
				var cm := (ch as MeshInstance3D).material_override as StandardMaterial3D
				if cm.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
					cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				cm.albedo_color.a = a

	func _run_key(mn: Node) -> String:
		if mn == null or mn.players.is_empty():
			return "none"
		return str((mn.players[0] as Object).get_instance_id())

	## Gift already handed out this run?
	func given_this_run() -> bool:
		var mn := _main()
		if mn == null:
			return gave
		var reg: Dictionary = mn.get_meta("bs_grotto_run", {})
		if str(reg.get("key", "")) != _run_key(mn):
			return false
		return (reg.get("given", {}) as Dictionary).has(id)

	func _mark_given() -> void:
		gave = true
		var mn := _main()
		if mn == null:
			return
		var reg: Dictionary = mn.get_meta("bs_grotto_run", {})
		if str(reg.get("key", "")) != _run_key(mn):
			reg = {"key": _run_key(mn), "given": {}}
		(reg["given"] as Dictionary)[id] = true
		mn.set_meta("bs_grotto_run", reg)

	func start_talk(p: Node) -> void:
		talker = p
		if given_this_run():
			lines = [str(fr.get("again", "Hello again!"))]
		else:
			lines = (fr.get("lines", ["Hello!"]) as Array).duplicate()
		line_i = -1
		state = "talk"
		_next_line()

	func _next_line() -> void:
		line_i += 1
		if line_i >= lines.size():
			bubble.visible = false
			if npc != null:
				npc.set("talking", false)
			if not given_this_run():
				_give()
			state = "done"
			return
		var s := str(lines[line_i])
		_show(s)
		line_t = 0.0
		line_dur = clampf(1.4 + s.length() * 0.05, 2.4, 5.5)
		if npc != null:
			npc.set("talking", true)
		var mn := _main()
		if mn != null:
			var sx = mn.get("sfx")
			if sx != null and sx.has_method("friend_talk"):
				sx.friend_talk(load("res://scripts/bs_grotto.gd").VOICES.get(id, {"style": "warble", "pitch": 1.0}))
			elif mn.has_method("play_sfx"):
				mn.play_sfx("ui_move", npc.global_position if npc != null else global_position)

	func _show(s: String) -> void:
		b_text.text = s
		var fs := float(b_text.font_size)
		var ps := b_text.pixel_size
		var px := s.length() * fs * 0.5
		var lines_n := maxi(1, ceili(px / 540.0))
		# measure the real word wrap (long lines like Nana's secret wrap to more rows than the estimate)
		var fnt: Font = b_text.font if b_text.font != null else ThemeDB.fallback_font
		if fnt != null:
			var msz: Vector2 = fnt.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_CENTER, b_text.width, int(fs), -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
			var lh: float = fnt.get_height(int(fs))
			if lh > 0.0:
				lines_n = maxi(lines_n, roundi(msz.y / lh))
		var w := minf(px, 560.0) * ps + 0.5
		var hgt := lines_n * fs * 1.25 * ps + 0.4
		w = maxf(w, str(fr.get("name", "")).length() * 40.0 * 0.6 * ps + 0.5)
		(b_bg.mesh as QuadMesh).size = Vector2(w, hgt)
		(b_ink.mesh as QuadMesh).size = Vector2(w + 0.12, hgt + 0.12)
		b_bg.position = Vector3(0, hgt * 0.5, 0.0)
		b_ink.position = Vector3(0, hgt * 0.5, -0.01)
		b_text.position = Vector3(0, hgt * 0.5, 0.01)
		b_name.position = Vector3(-w * 0.5 + str(fr.get("name", "")).length() * 40.0 * 0.29 * ps + 0.15, hgt + 0.32, 0.02)   # its own row above the bubble
		var tl := bubble.get_node("Tail") as Node3D
		var t2 := bubble.get_node("Tail2") as Node3D
		tl.position = Vector3(-0.2, -0.17, -0.01)
		t2.position = Vector3(-0.2, -0.09, 0.0)
		bubble.visible = true

	func _give() -> void:
		_mark_given()
		_cue_hold = 3.5
		var G = load("res://scripts/bs_grotto.gd")
		var is_new: bool = G.mark_found(id)
		var np: Vector3 = npc.global_position if npc != null else global_position
		if npc != null and npc.has_method("cheer"):
			npc.cheer()
		var mn := _main()
		if mn != null:
			var kind := str(fr.get("gift", "heart"))
			if mn.has_method("spawn_pickup"):
				var pk: Node3D = mn.spawn_pickup(kind, np + Vector3(-0.8, 1.6, 0))
				gifts += 1
				if pk != null and pk.get("vel") != null:
					pk.set("vel", Vector3(-1.5, 6.0, 0))
			if talker != null and is_instance_valid(talker) and mn.has_method("add_score"):
				mn.add_score(int(talker.get("slot")), 1000, np + Vector3(0, 2.4, 0))
			if mn.has_method("play_sfx"):
				mn.play_sfx("captive_free", np)
				mn.play_sfx("coin", np)
			if mn.get("fx") != null:
				mn.fx.confetti(np + Vector3(0, 1.5, 0), 24)
			var hud = mn.get("hud")
			if hud != null and hud.has_method("flash"):
				hud.flash("FRIEND BADGE!  %d/%d" % [G.found_count(), G.TOTAL], Color("ffd23f"))
		_badge(np + Vector3(0, float(npc.get("height")) if npc != null else 1.5, 0.8))
		friend_met.emit(id, is_new)
		G._notify(get_tree() if is_inside_tree() else null, id, is_new)
		var mh := _main()
		if mh != null and mh.has_method("emit_hook"):
			mh.emit_hook("friend", {"id": id, "new": is_new, "player": talker, "found": G.found_count(), "total": G.TOTAL})

	func _badge(at: Vector3) -> void:
		var b := Node3D.new()
		add_child(b)
		b.position = at
		var coin := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.45
		cm.bottom_radius = 0.45
		cm.height = 0.12
		coin.mesh = cm
		coin.rotation_degrees = Vector3(90, 0, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color("ffd23f")
		mat.emission_enabled = true
		mat.emission = Color("ffb03a")
		mat.emission_energy_multiplier = 1.2
		coin.material_override = mat
		b.add_child(coin)
		var l := Label3D.new()
		l.text = "★"
		l.font_size = 90
		l.pixel_size = 0.008
		l.modulate = Color.WHITE
		l.outline_size = 14
		l.outline_modulate = Color(0.55, 0.3, 0.05)
		l.position = Vector3(0, 0, 0.08)
		b.add_child(l)
		var l2 := Label3D.new()
		l2.text = "FRIEND BADGE"
		l2.font_size = 44
		l2.pixel_size = 0.008
		l2.outline_size = 14
		l2.modulate = Color("ffe14f")
		l2.outline_modulate = Color(0.1, 0.07, 0.13)
		l2.position = Vector3(0, -0.75, 0.1)
		l2.no_depth_test = true
		b.add_child(l2)
		b.scale = Vector3.ONE * 0.2
		var tw := create_tween()
		tw.tween_property(b, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(b, "position", at + Vector3(0, 1.2, 0), 0.6)
		tw.parallel().tween_property(coin, "rotation_degrees", Vector3(90, 720, 0), 1.6)
		tw.tween_interval(1.4)
		tw.tween_property(b, "scale", Vector3.ONE * 0.01, 0.25)
		tw.tween_callback(b.queue_free)
