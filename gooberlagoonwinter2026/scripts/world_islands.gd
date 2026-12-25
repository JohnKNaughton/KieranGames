extends Node3D
## The rest of the 5x5 sea: Windmere (hub, center), three Gloam Keeps
## (corners, sealed for now) and 20 small islands, each with one fun thing.

# boot time: the far islands' scripts load() where they are built (staged boot)
const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const Enemies = preload("res://scripts/enemies.gd")
const NPCScript = preload("res://scripts/npc.gd")
const Story = preload("res://scripts/story.gd")
const Cine = preload("res://scripts/cine.gd")   # cine agent: shared cutscene camera kit
const Grapple = preload("res://scripts/grapple.gd")
const MonkeyScript = preload("res://scripts/monkey_island.gd")
const VolleyScript = preload("res://scripts/volleyball_island.gd")
const LandIsles = preload("res://scripts/land_isles.gd")
const LandSea = preload("res://scripts/land_sea.gd")
const GfxMesh = preload("res://scripts/gfx_mesh.gd")
const IslesFun = preload("res://scripts/isles_fun.gd")   # a mini-activity per small island (isles agent)

## Staged boot: compiling the far scripts is most of what a far step costs, so
## each one loads in its own frame first, the scripts it preloads before it.
const FAR_SCRIPTS := [
	"keep_galecrag", "citadel",
	"horse", "windmere_city", "windmere_parkour", "windmere_fun", "windmere", "naval_yard",
	"keep_thornwood", "keep_embermaw", "horse_island",
	"disco_pearls", "beegee_island", "trivia_show", "veggie_island", "lullaby_island",
	"aquarium_hall", "zoo_island", "battle_island",
	"pikpik_models", "pikpik_squad", "pikpik_mode", "pikpik_tasks", "pikpik_foes", "pikpik_island",
	"monkeysphere_map", "monkeysphere_ball", "monkeysphere_mode", "monkeysphere_island",
	"falldudes_map", "falldudes_dude", "falldudes_bot", "falldudes_suit", "falldudes_sfx", "falldudes_weapons", "falldudes_hud", "falldudes_mode", "falldudes_island",
	"cats_data", "cats_model", "cats_sfx", "cats_desert", "cats_adopt", "cats_island",
	"northfront_field", "northfront", "naval_encounters", "leviathan_edge", "living_world",
	"sky_flotilla", "sky_quests", "sky_zipline", "sky_island",
	"sky_whale", "sub_lagoon", "sky_chaos", "goober_gp",
	"space_prince", "space_galaxy", "space_xwing",
	"ghibli_seaplane", "skater_island", "mirrors_island", "katamari_island", "crazycab_island",
]

const SAND := Color("f2dc9b")
const GRASS := Color("54a83c")

# kind: chest_high | heart | trader | targets | crabs | sparkle
const SMALL := [
	{"cell": Vector2i(1, 4), "name": "Pebble Pile", "kind": "trader", "npc": "Mo the Rock Enthusiast", "offset": Vector3(-60, 0, 0)},
	{"cell": Vector2i(2, 4), "name": "Twin Teeth", "kind": "chest_high", "glass": 40},
	{"cell": Vector2i(3, 4), "name": "Hoofbeat Isle", "kind": "custom"},   # horse_island.gd (replaced Gull's Rest)
	{"cell": Vector2i(1, 4), "name": "Snapjack Shoal", "kind": "crabs", "glass": 60, "count": 4, "offset": Vector3(60, 0, 0), "id": "isle_0_3"},   # moved: shares Pebble Pile's cell
	{"cell": Vector2i(0, 3), "name": "Monkeyshine Isle", "kind": "monkey"},   # monkey_island.gd
	{"cell": Vector2i(1, 3), "name": "Spike Sands", "kind": "custom", "script": "volley"},   # volleyball_island.gd (Lonely Palm moved to 1,2)
	{"cell": Vector2i(1, 2), "name": "Lonely Palm", "kind": "sparkle", "reward": "container", "id": "isle_1_3", "offset": Vector3(75, 0, 75)},
	{"cell": Vector2i(2, 3), "name": "Dolphin Disco Isle", "kind": "custom", "script": "beegee"},   # beegee_island.gd (Bottle Beach moved to 2,4)
	{"cell": Vector2i(2, 4), "name": "Bottle Beach", "kind": "sparkle", "reward": "bottle", "id": "isle_2_3", "offset": Vector3(90, 0, 70)},   # moved: shares Twin Teeth's cell
	{"cell": Vector2i(3, 3), "name": "Tollbooth Isle", "kind": "trader", "npc": "Barnaby, Tollkeeper"},
	{"cell": Vector2i(4, 3), "name": "Mushroom Atoll", "kind": "chest_high", "glass": 50, "grass": Color("a98be0"), "mushrooms": true, "feather": "feather_mushroom"},
	{"cell": Vector2i(0, 2), "name": "Veggie Survival Island", "kind": "custom", "script": "veggie"},   # veggie_island.gd (Old Watchtower moved to 0,1)
	{"cell": Vector2i(1, 2), "name": "Kelpie Cove", "kind": "trader", "npc": "Sheila (Retired Sea Witch)"},
	{"cell": Vector2i(3, 2), "name": "Bellbuoy Rock", "kind": "targets", "quiver": true},
	{"cell": Vector2i(4, 2), "name": "Lullaby Island", "kind": "custom", "script": "lullaby"},   # lullaby_island.gd (Scarecrow Isle moved to 4,1)
	{"cell": Vector2i(0, 1), "name": "Lantern Rock", "kind": "sparkle", "reward": "glass40", "secret": "container", "offset": Vector3(-55, 0, 40)},
	{"cell": Vector2i(0, 1), "name": "Old Watchtower", "kind": "heart", "tower": true, "id": "isle_0_2", "offset": Vector3(65, 0, -45)},   # moved: shares Lantern Rock's cell
	{"cell": Vector2i(1, 1), "name": "Puddlewick Zoo", "kind": "custom", "script": "zoo"},   # zoo_island.gd (Cactus Key moved to 2,1)
	{"cell": Vector2i(2, 1), "name": "Whale Bones", "kind": "chest_high", "glass": 60, "bones": true, "feather": "feather_whale"},
	{"cell": Vector2i(2, 1), "name": "Cactus Key", "kind": "crabs", "glass": 40, "count": 3, "grass": Color("e3c07a"), "cactus": true, "id": "isle_1_1", "offset": Vector3(95, 0, -70)},   # moved: shares Whale Bones' cell
	{"cell": Vector2i(3, 1), "name": "Painter's Perch", "kind": "trader", "npc": "Ines the Painter"},
	{"cell": Vector2i(4, 1), "name": "Giant's Bathtub", "kind": "trader", "npc": "The Duck"},
	{"cell": Vector2i(4, 1), "name": "Scarecrow Isle", "kind": "trader", "npc": "Crowley", "id": "isle_4_2", "offset": Vector3(60, 0, 95)},   # moved: shares Giant's Bathtub's cell
	{"cell": Vector2i(1, 0), "name": "Mizzen's Market", "kind": "trader", "npc": "Mizzen the Mysterious"},
	{"cell": Vector2i(2, 0), "name": "Fort Turtlebury", "kind": "custom", "script": "battle"},   # battle_island.gd (Frostbite Islet moved to 3,0)
	{"cell": Vector2i(3, 0), "name": "Stormwatch Spire", "kind": "heart"},
	{"cell": Vector2i(3, 0), "name": "Frostbite Islet", "kind": "chest_high", "glass": 50, "grass": Color("eef6ff"), "sand": Color("dfe9f2"), "secret": "gerald", "id": "isle_2_0", "secret_id": "sec_2_0", "offset": Vector3(95, 0, -62)},   # moved: shares Stormwatch's cell
	{"cell": Vector2i(0, 5), "name": "Pikpik Island", "kind": "custom", "script": "pikpik", "late": true},   # pikpik_island.gd: first of the southern grid (late: the title flyover starts facing away)
]

## Mama Kettle's bottled fairy (revives Wren once; flag "fairy_jar", combat_fx.gd).
const FAIRY_PRICE := 40

var shop_npc
var dulcie
var duck_quacks := 0
var galecrag
var embermaw
var thornwood
var fern_npc
var gerald
var hub_node: Node3D
var windmere       # windmere.gd (the hub island)
var hoofbeat       # horse_island.gd (Hoofbeat Isle, cell 3,4)
var monkey_isle    # monkey_island.gd (Monkeyshine Isle, cell 0,3)
var volley         # volleyball_island.gd (Spike Sands, cell 1,3)
var veggie_isle    # veggie_island.gd (Veggie Survival Island, cell 0,2)
var beegee_isle    # beegee_island.gd (Dolphin Disco Isle, cell 2,3)
var battle_isle    # battle_island.gd (Fort Turtlebury, cell 2,0)
var zoo_isle       # zoo_island.gd (Puddlewick Zoo, cell 1,1)
var monkeysphere_isle   # monkeysphere_island.gd (Monkeysphere Island, southern cell 1,5)
var lullaby_isle   # lullaby_island.gd (Lullaby Island, cell 4,2)
var pikpik_isle    # pikpik_island.gd (Pikpik Island, cell 0,5)
var falldudes_isle   # falldudes_island.gd (Fall Dudes, southern cell 0,6)
var cats_isle   # cats_island.gd (Cats of various sizes, southern cell 1,6)
var skater_isle # skater_island.gd (Hawk's Bay Skatepark — THPS2, cell 2,5)
var mirrors_isle # mirrors_island.gd (Prism Run City — 1st-person Mirror's Edge, cell 3,5)
var katamari_isle # katamari_island.gd (Roll-a-Mari Atoll — Katamari Damacy, cell 4,5)
var crazycab_isle # crazycab_island.gd (Crazy Cabby Isle — Crazy Taxi, cell 2,6)
var sky_island  # sky_island.gd (Cloudperch Sky Market high above Windmere)
var sky_whale   # sky_whale.gd (Roaming Giant Flying Sky Whale)
var sub_lagoon  # sub_lagoon.gd (Yellow Submarine & Sunken Reef)
var sky_chaos   # sky_chaos.gd (Baron von Honk, Human Cannons, Bounce Mushrooms & Giant Ducky)
var goober_gp   # goober_gp.gd (Goober Grand Prix Jet-Ski Stunt Circuit)
var space_sys   # space_xwing.gd (Tiny X-Wing & Goober Solar System!)
var north_front    # northfront.gd (the secret northern row, cells 1..3,-1)
var last_boat_cell := Vector2i(-9, -9)
var isle_nodes: Array = []   # [name, node, radius] of the generic small islands (debug views)

## Old Rudder's comments the first time you sail into a square.
const CRANK_LINES := {
	Vector2i(2, 2): "Windmere. Busy, noisy, smells of fish pie. I LOVE it here. Don't tell anyone.",
	Vector2i(1, 4): "Pebble Pile. A man who talks to rocks lives here. Finally, someone who'll listen to HIM.",
	Vector2i(3, 3): "Tollbooth Isle. If he tries to charge ME for floating, I'm ramming the booth.",
	Vector2i(4, 1): "Is that... a DUCK? A giant duck? I refuse to acknowledge the duck.",
	Vector2i(4, 2): "Lullaby Island. Everyone there is asleep. Even the clouds. Don't yawn, Wren, it's catching. I can feel my pistons getting heavy.",
	Vector2i(2, 1): "Whale Bones. Poor fellow. Probably got steered by a thirteen-year-old. And Cactus Key next door: those crabs are SNAPPY. Like me before coffee. I don't drink coffee. I'm a boat.",
	Vector2i(1, 1): "Puddlewick Zoo. Rays, seals, a walrus who JUDGES. Go on, Wren. I'll wait. Somebody has to guard the dock from the penguins.",
	Vector2i(4, 3): "Purple mushrooms. Do NOT eat those. Last sailor who did thought he was a teapot for a week.",
	Vector2i(1, 0): "Mizzen's Market. Keep a hand on your {cur}. And your boat. And your teeth.",
	Vector2i(1, 2): "Kelpie Cove. The sea witch retired here. I dated her cousin. It was a SHIPWRECK.",
	Vector2i(2, 0): "Fort Turtlebury. Turtles in a fortress, geese in a fleet, and US in the MIDDLE. Keep to the lane, Wren. And duck.",
	Vector2i(3, 1): "Painter's Perch. She painted me once. Said my 'grumpy face' was 'iconic'. I don't HAVE a face. ...Do I?",
	Vector2i(4, 0): "Galecrag Keep. The wind here has OPINIONS. Mostly rude ones.",
	Vector2i(0, 0): "Thornwood Keep. Thorns. Brambles. Splinters. It's like a forest that hates boats specifically.",
	Vector2i(0, 1): "Lantern Rock. Somebody keeps lighting that lantern. Nobody lives here. Nobody. I've checked. Twice. And that old watchtower? Also empty. Probably.",
	Vector2i(0, 2): "Veggie Survival Island. A smoking volcano full of talking vegetables. I'm a talking BOAT. I have no room to judge.",
	Vector2i(4, 4): "Embermaw Keep. It's warm here. Too warm. I'm made of WOOD, Wren.",
	Vector2i(3, 0): "Stormwatch Spire. Lightning hits that thing twice a day. Let's not be the third. And Frostbite Islet next door: my planks are freezing. I can't feel my keel.",
	Vector2i(3, 4): "Hoofbeat Isle. Horses. Jumping. On PURPOSE. And they call ME unseaworthy.",
	Vector2i(2, 3): "Dolphin Disco Isle. Is that a MIRROR BALL? Wren, my hull is tapping. I can't stop it. Don't look at me.",
	Vector2i(2, 5): "Hawk's Bay Skatepark! Frosted tips, giant brick phones, and ska horns! Try not to kickflip into my mast, Wren!",
	Vector2i(3, 5): "Prism Run City. Blinding white towers and red stripes everywhere. Somebody REALLY loves minimalist architecture.",
	Vector2i(4, 5): "Roll-a-Mari Atoll! Hold onto your rudder — that giant sticky ball just swallowed a seagull and a moped!",
	Vector2i(2, 6): "Crazy Cabby Isle! Steep hills, yellow cabs flying thirty feet in the air, and a giant pink donut! Classic!",
}
const SQUALL_LINES := [
	"Squall: You narrate every island, bathtub? That's sad. Even for a boat.",
	"Squall: I could fly there faster. Backwards. Asleep.",
	"Squall: Wren, your boat creaks when he's offended. He creaks a LOT.",
	"Squall: I've perched on nicer boats than this. ...Fine. Not nicer. Drier.",
]


## Old Rudder's one-off quips around the northwest once things happen there.
const NW_LINES := [
	["ck_nw_mines", "has_bombs", Vector2i(0, 0), "Those spiky floating things are bramble MINES. Lob a bomb at them, {item}, before they kiss my hull."],
	["ck_nw_bombs", "has_bombs", Vector2i(0, 1), "You're carrying a bag of BOMBS. On a WOODEN boat. I want you to know I've noticed."],
	["ck_nw_done", "tw_done", Vector2i(0, 0), "Thornwood's eye is dark. Roses on the walls. ROSES. I hate how pretty it is now."],
	["ck_nw_lantern", "has_bombs", Vector2i(1, 0), "Mizzen's Market. If she tries to sell you a 'mystery bomb', it's a rock. With a fuse stuck in it. I've seen it."],
]


var _bt0 := 0
var _bt_on := false


## --boottime: print how long each world piece took to build.
func _bt(label: String) -> void:
	if _bt_on:
		var t := Time.get_ticks_usec()
		print("BOOT  %-28s %7.1f ms" % [label, (t - _bt0) / 1000.0])
		_bt0 = t


## Boot time: main.gd sets [member staged] before add_child. Then _ready builds
## only the islands near Gullhaven (seen behind the title) and main.gd calls
## build_step() once per frame for the rest; ensure_all_built() finishes at once
## (game start, tests, tours). Unstaged, _ready builds everything as before.
var staged := false
var kinds_hint := {}            # staged: Game.island_kinds as the last full boot saw it (main.gd)
var early_side                  # staged: side_content.gd built before Windmere (windmere.gd adopts it)
var _steps: Array = []          # [label, Callable, near Gullhaven]
var _step_i := 0
var _sea_rng: RandomNumberGenerator
var _nf_steps: Array = []
const NEAR_HOME := 460.0        # cell centres this close to Gullhaven build before the first frame


func _ready() -> void:
	_bt_on = "--boottime" in OS.get_cmdline_user_args()
	_bt0 = Time.get_ticks_usec()
	_steps = _boot_steps()
	if staged:
		var near: Array = []
		var far: Array = []
		for st in _steps:
			if st[2]:
				near.append(st)
			else:
				far.append(st)
		_steps = near + far
		while _step_i < _steps.size() and _steps[_step_i][2]:
			build_step()
		randomize()   # _small() seeded the global RNG per island for a fixed layout
	else:
		ensure_all_built()


func is_built() -> bool:
	return _step_i >= _steps.size()


## Staged: true while the next step may run behind the title. The welcome signs
## and landing flags (one is on Gullhaven's dock) wait for the game start.
func title_step_next() -> bool:
	return _step_i < _steps.size() and str(_steps[_step_i][0]) != "signs"


## Builds the next piece of the world. True once everything is built.
func build_step() -> bool:
	if _step_i < _steps.size():
		var st: Array = _steps[_step_i]
		_step_i += 1
		if staged:
			_bt0 = Time.get_ticks_usec()
		(st[1] as Callable).call()
		_bt(str(st[0]))
	return is_built()


func ensure_all_built() -> void:
	while not build_step():
		pass


static func _near_home(cell: Vector2i) -> bool:
	return Game.cell_center(cell.x, cell.y).distance_to(Game.cell_center(0, 4)) <= NEAR_HOME


## The world build, in its original order (staged boots run the near ones first).
func _boot_steps() -> Array:
	var s: Array = []
	s.append(["ticker+cue", _st_ticker, true])
	if staged:
		for f in FAR_SCRIPTS:
			s.append(["load " + f, _st_load.bind("res://scripts/%s.gd" % f), false])
	s.append(["citadel", _st_citadel, false])
	s.append(["windmere", _hub, false])
	# parkour agent: Windmere builds in pieces (windmere.gd BUILD_STEPS, kept in sync)
	for i in range(1, 14):
		s.append(["windmere %d" % i, _hub_part.bind(i), false])
	s.append(["thornwood", _st_thornwood, false])
	s.append(["galecrag", _st_galecrag, false])
	s.append(["embermaw", _st_embermaw, false])
	s.append(["orrery", _st_orrery, staged])   # its whirlpool and sky tower are in view of Gullhaven
	for d in SMALL:
		s.append([d["name"], _small_step.bind(d), staged and _near_home(d["cell"]) and not d.get("late", false)])
	s.append(["Monkeysphere Island", _st_monkeysphere, false])
	s.append(["Fall Dudes", _st_falldudes, false])
	s.append(["Cats of various sizes", _st_cats, false])
	s.append(["Hawk's Bay Skatepark", _st_skater, false])
	s.append(["Prism Run City", _st_mirrors, false])
	s.append(["Roll-a-Mari Atoll", _st_katamari, false])
	s.append(["Crazy Cabby Isle", _st_crazycab, false])
	if staged:
		# seen from Gullhaven's dock: the sea landmarks (side_content.gd) and
		# the sea rocks; the buoys wait for every island
		s.append(["side content", _st_side_early, true])
	if staged and not kinds_hint.is_empty():
		s.append(["sea rocks", _st_sea_early, true])
		s.append(["buoys", _st_sea_late, false])
	else:
		s.append(["land_sea", _st_land_sea, false])
	s.append(["world_bombs", _st_world_bombs, false])
	s.append(["north_front", _st_north_front, false])
	for i in 4:
		s.append(["north_front %d" % (i + 1), _st_north_front_part.bind(i + 1), false])
	s.append(["isle_extras", _st_extras, false])
	s.append(["Cloudperch Sky Market", _st_sky_island, false])
	s.append(["Sky Whale & Sunken Reef", _st_expansions, false])
	s.append(["signs", _st_signs, false])
	return s


var _far_scripts: Array = []    # keeps them compiled until their step runs


func _st_load(path: String) -> void:
	if Game.main != null and Game.main.get("_finishing"):
		return   # the game is starting: the build steps load what they need
	if ResourceLoader.exists(path):
		_far_scripts.append(load(path))


## Staged: true when the step that just ran only compiled a script.
func step_was_load() -> bool:
	return _step_i > 0 and str(_steps[_step_i - 1][0]).begins_with("load ")


## Runs an island's build steps: the first now, the rest as the next boot steps
## (unstaged: all of them now).
func _run_isle(label: String, isle: Node3D) -> void:
	var st: Array = isle.build_steps(self)
	if not staged:
		for c in st:
			(c as Callable).call()
		return
	# perf_cull must not touch a half-built island: the draw ranges it sets
	# would keep those meshes out of the island's later bake
	isle.visible = false
	isle.set_meta("no_cull", true)
	(st[0] as Callable).call()
	for i in range(1, st.size()):
		_steps.insert(_step_i + i - 1, ["%s %d" % [label, i], _isle_piece.bind(isle, st[i], i == st.size() - 1), false])


func _isle_piece(isle: Node3D, piece: Callable, last: bool) -> void:
	piece.call()
	if last:
		isle.remove_meta("no_cull")
		isle.visible = true


func _st_ticker() -> void:
	add_child(load("res://scripts/gfx_ticker.gd").new())   # night glow / bioluminescence feed
	add_child(load("res://scripts/interact_cue.gd").new())   # readability: the one "you can use this" icon language


func _st_citadel() -> void:
	add_child(load("res://scripts/citadel.gd").new())   # FINAL: the Gloam Citadel (hidden until citadel_risen)


func _st_thornwood() -> void:
	var tk := _keep(Vector2i(0, 0), "Thornwood Keep", Color("3d5a3a"), Color("5b3a7a"), true)
	thornwood = load("res://scripts/keep_thornwood.gd").new()
	thornwood.position = Game.cell_center(0, 0) + Vector3(0, 200, 0)
	add_child(thornwood)
	thornwood.setup(tk)
	# floating bramble mines in the Thornwood sea
	for i in 6:
		var a := i * TAU / 6.0 + 0.5
		PropsScript.sea_mine(self, Game.cell_center(0, 0) + Vector3(cos(a) * 82.0, 0.0, sin(a) * 82.0))


func _st_galecrag() -> void:
	var gk := _keep(Vector2i(4, 0), "Galecrag Keep", Color("5a5f73"), Color("4a3a8a"), true)
	galecrag = load("res://scripts/keep_galecrag.gd").new()
	galecrag.position = Game.cell_center(4, 0) + Vector3(0, 80, 110)
	add_child(galecrag)
	galecrag.setup(gk)


func _st_embermaw() -> void:
	var ek := _keep(Vector2i(4, 4), "Embermaw Keep", Color("6b3a2a"), Color("8a2a3a"), true)
	embermaw = load("res://scripts/keep_embermaw.gd").new()
	embermaw.position = Game.cell_center(4, 4) + Vector3(0, 140, 0)
	add_child(embermaw)
	embermaw.setup(ek)


func _st_orrery() -> void:
	load("res://scripts/dungeon_orrery.gd").make(self)   # the Moonwell Orrery: optional 4th dungeon under a whirlpool (dungeon2 agent)


func _st_monkeysphere() -> void:
	var cell := Vector2i(1, 5)
	Game.island_names[cell] = "Monkeysphere Island"
	Game.island_kinds[cell] = "monkeysphere"
	Game.add_island_spot("Monkeysphere Island", Game.cell_center(1, 5), 170.0)
	monkeysphere_isle = load("res://scripts/monkeysphere_island.gd").new()
	monkeysphere_isle.position = Game.cell_center(1, 5)
	add_child(monkeysphere_isle)
	_run_isle("Monkeysphere Island", monkeysphere_isle)


## Fall Dudes (agent H): the obstacle-course tower south of Pikpik Island.
func _st_falldudes() -> void:
	var cell := Vector2i(0, 6)
	Game.island_names[cell] = "Fall Dudes"
	Game.island_kinds[cell] = "falldudes"
	falldudes_isle = load("res://scripts/falldudes_island.gd").new()
	falldudes_isle.position = Game.cell_center(0, 6)
	add_child(falldudes_isle)
	_run_isle("Fall Dudes", falldudes_isle)



## Cats of various sizes: 100 cats to spot in a dense jungle.
func _st_cats() -> void:
	var cell := Vector2i(1, 6)
	Game.island_names[cell] = "Cats of various sizes"
	Game.island_kinds[cell] = "cats"
	Game.add_island_spot("Cats of various sizes", Game.cell_center(1, 6), 190.0)   # = cats_island.gd SPOT_R
	cats_isle = load("res://scripts/cats_island.gd").new()
	cats_isle.position = Game.cell_center(1, 6)
	add_child(cats_isle)
	_run_isle("Cats of various sizes", cats_isle)


## Hawk's Bay Skatepark (THPS2 knockoff, cell 2,5 / Chart C6)
func _st_skater() -> void:
	var cell := Vector2i(2, 5)
	Game.island_names[cell] = "Hawk's Bay Skatepark"
	Game.island_kinds[cell] = "skater"
	Game.add_island_spot("Hawk's Bay Skatepark", Game.cell_center(2, 5), 175.0)
	skater_isle = load("res://scripts/skater_island.gd").new()
	skater_isle.position = Game.cell_center(2, 5)
	add_child(skater_isle)
	_run_isle("Hawk's Bay Skatepark", skater_isle)


## Prism Run City (First-Person Mirror's Edge parkour island, cell 3,5 / Chart D6)
func _st_mirrors() -> void:
	var cell := Vector2i(3, 5)
	Game.island_names[cell] = "Prism Run City"
	Game.island_kinds[cell] = "mirrors"
	Game.add_island_spot("Prism Run City", Game.cell_center(3, 5), 175.0)
	mirrors_isle = load("res://scripts/mirrors_island.gd").new()
	mirrors_isle.position = Game.cell_center(3, 5)
	add_child(mirrors_isle)
	_run_isle("Prism Run City", mirrors_isle)


## Roll-a-Mari Atoll (Katamari Damacy surprise knockoff, cell 4,5 / Chart E6)
func _st_katamari() -> void:
	var cell := Vector2i(4, 5)
	Game.island_names[cell] = "Roll-a-Mari Atoll"
	Game.island_kinds[cell] = "katamari"
	Game.add_island_spot("Roll-a-Mari Atoll", Game.cell_center(4, 5), 175.0)
	katamari_isle = load("res://scripts/katamari_island.gd").new()
	katamari_isle.position = Game.cell_center(4, 5)
	add_child(katamari_isle)
	_run_isle("Roll-a-Mari Atoll", katamari_isle)


## Crazy Cabby Isle (Crazy Taxi surprise knockoff, cell 2,6 / Chart C7)
func _st_crazycab() -> void:
	var cell := Vector2i(2, 6)
	Game.island_names[cell] = "Crazy Cabby Isle"
	Game.island_kinds[cell] = "crazycab"
	Game.add_island_spot("Crazy Cabby Isle", Game.cell_center(2, 6), 180.0)
	crazycab_isle = load("res://scripts/crazycab_island.gd").new()
	crazycab_isle.position = Game.cell_center(2, 6)
	add_child(crazycab_isle)
	_run_isle("Crazy Cabby Isle", crazycab_isle)

func _st_land_sea() -> void:
	LandSea.build(self, isle_nodes)   # sea rocks + buoys between the islands
	randomize()   # _small() seeded the global RNG per island for a fixed layout


## Staged: the rocks keep clear of every island, so lend LandSea the full island
## list from the last boot (main.gd checks it against the real one later).
func _st_sea_early() -> void:
	var real: Dictionary = Game.island_kinds
	var all: Dictionary = kinds_hint.duplicate()
	all.merge(real, true)
	Game.island_kinds = all
	_sea_rng = LandSea.build_early(self)
	Game.island_kinds = real


func _st_side_early() -> void:
	# as windmere.gd's make_side(), without compiling Windmere before the title
	early_side = load("res://scripts/side_content.gd").new()
	early_side.name = "SideContent"
	early_side.build(self)
	var host: Node = get_parent() if get_parent() != null else self
	host.add_child.call_deferred(early_side)


func _st_sea_late() -> void:
	LandSea.build_late(self, isle_nodes, _sea_rng)
	randomize()   # _small() seeded the global RNG per island for a fixed layout


func _st_world_bombs() -> void:
	# bomb flowers + powder kegs on the islands (no Bomb Bag needed)
	var wb: Node3D = load("res://scripts/world_bombs.gd").new()
	wb.name = "WorldBombs"
	wb.setup(self)
	add_child(wb)


func _st_north_front() -> void:
	# northfront agent: the secret northern row (1..3,-1), hidden until Wren lands at Fort Turtlebury
	north_front = load("res://scripts/northfront.gd").new()
	add_child(north_front)
	_nf_steps = north_front.build_steps(self)   # = north_front.build(self), a square per step
	(_nf_steps[0] as Callable).call()


func _st_north_front_part(i: int) -> void:
	(_nf_steps[i] as Callable).call()


func _st_extras() -> void:
	load("res://scripts/isle_extras.gd").attach_all(self)   # islandcontent agent: extra activities on the custom islands


func _st_sky_island() -> void:
	sky_island = load("res://scripts/sky_island.gd").new()
	add_child(sky_island)


func _st_expansions() -> void:
	sky_whale = load("res://scripts/sky_whale.gd").new()
	add_child(sky_whale)
	sub_lagoon = load("res://scripts/sub_lagoon.gd").new()
	add_child(sub_lagoon)
	sky_chaos = load("res://scripts/sky_chaos.gd").new()
	add_child(sky_chaos)
	goober_gp = load("res://scripts/goober_gp.gd").new()
	add_child(goober_gp)
	space_sys = load("res://scripts/space_xwing.gd").new()
	add_child(space_sys)


func _st_signs() -> void:
	var ws = load("res://scripts/activities.gd").WelcomeSigns.new()   # UX agent: "Things to do here" sign at each custom island's landing
	ws.world = self
	add_child(ws)
	var lm = load("res://scripts/landmarks.gd").new()   # readability: landing flags + stepping-stone paths (after WelcomeSigns)
	lm.world = self
	add_child(lm)


func _small_step(d: Dictionary) -> void:
	if d["kind"] == "monkey":
		Game.island_names[d["cell"]] = d["name"]
		Game.island_kinds[d["cell"]] = "monkey"
		Game.add_island_spot(d["name"], Game.cell_center(d["cell"].x, d["cell"].y), 150.0)
		monkey_isle = MonkeyScript.new()
		monkey_isle.position = Game.cell_center(d["cell"].x, d["cell"].y)
		add_child(monkey_isle)
		monkey_isle.build(self)
	elif d["kind"] == "custom":
		_custom(d)
	else:
		_small(d)
	if staged and d["kind"] in ["monkey", "custom"] and (d.get("late", false) or not _near_home(d["cell"])):
		var at := _step_i   # after the island's own pieces (_run_isle)
		while at < _steps.size() and str(_steps[at][0]).begins_with(str(d["name"]) + " "):
			at += 1
		_steps.insert(at, [str(d["name"]) + " extras", _st_extras, false])
	elif staged and d["kind"] in ["monkey", "custom"]:
		load("res://scripts/isle_extras.gd").attach_all(self)   # staged boot: this island's extras now (attach_all skips the rest)


## Hand-built islands that replace a SMALL entry.
func _custom(d: Dictionary) -> void:
	var cell: Vector2i = d["cell"]
	Game.island_names[cell] = d["name"]
	Game.add_island_spot(d["name"], Game.cell_center(cell.x, cell.y), 160.0)
	if d.get("script", "") == "veggie":
		Game.island_kinds[cell] = "veggie"
		veggie_isle = load("res://scripts/veggie_island.gd").new()
		veggie_isle.position = Game.cell_center(cell.x, cell.y)
		add_child(veggie_isle)
		_run_isle(d["name"], veggie_isle)
		return
	if d.get("script", "") == "battle":
		Game.island_kinds[cell] = "siege"
		battle_isle = load("res://scripts/battle_island.gd").new()
		battle_isle.position = Game.cell_center(cell.x, cell.y)
		add_child(battle_isle)
		battle_isle.build(self)
		return
	if d.get("script", "") == "lullaby":
		Game.island_kinds[cell] = "lullaby"
		lullaby_isle = load("res://scripts/lullaby_island.gd").new()
		lullaby_isle.position = Game.cell_center(cell.x, cell.y)
		add_child(lullaby_isle)
		lullaby_isle.build(self)
		return
	if d.get("script", "") == "zoo":
		Game.island_kinds[cell] = "zoo"
		zoo_isle = load("res://scripts/zoo_island.gd").new()
		zoo_isle.position = Game.cell_center(cell.x, cell.y)
		add_child(zoo_isle)
		_run_isle(d["name"], zoo_isle)
		return
	if d.get("script", "") == "pikpik":
		Game.island_kinds[cell] = "pikpik"
		pikpik_isle = load("res://scripts/pikpik_island.gd").new()
		pikpik_isle.position = Game.cell_center(cell.x, cell.y)
		add_child(pikpik_isle)
		_run_isle(d["name"], pikpik_isle)
		return
	if d.get("script", "") == "beegee":
		Game.island_kinds[cell] = "beegee"
		beegee_isle = load("res://scripts/beegee_island.gd").new()
		beegee_isle.position = Game.cell_center(cell.x, cell.y)
		add_child(beegee_isle)
		_run_isle(d["name"], beegee_isle)
		return
	if d.get("script", "") == "volley":
		Game.island_kinds[cell] = "volley"
		volley = VolleyScript.new()
		volley.position = Game.cell_center(cell.x, cell.y)
		add_child(volley)
		volley.build(self)
		return
	Game.island_kinds[cell] = "horse"
	hoofbeat = load("res://scripts/horse_island.gd").new()
	hoofbeat.position = Game.cell_center(cell.x, cell.y)
	add_child(hoofbeat)
	hoofbeat.build(self)


func _npc(parent: Node, n: String, look: Dictionary, pos: Vector3, talk: Callable):
	var npc = NPCScript.new()
	npc.npc_name = n
	npc.look = look
	npc.on_talk = talk
	npc.position = pos
	parent.add_child(npc)
	return npc


func _base(parent: Node3D, r: float, grass: Color = GRASS, sand: Color = SAND, seed_v: int = -1) -> float:
	if seed_v < 0:
		Toon.land(parent, r + 8.0, r, -5.0, 1.0, sand)
		Toon.land(parent, r - 3.0, r - 6.0, 1.0, 2.0, grass)
		return 2.0
	# irregular coastline: bays and headlands instead of a perfect disc
	Toon.lumpy_land(parent, r + 8.0, r, -5.0, 1.0, sand, seed_v)
	Toon.lumpy_land(parent, r - 3.0, r - 6.0, 1.0, 2.0, grass, seed_v)
	return 2.0


# ====================================================================== hub

func _hub() -> void:
	var cell := Vector2i(2, 2)
	Game.island_names[cell] = "Windmere"
	Game.add_island_spot("Windmere", Game.cell_center(cell.x, cell.y), 210.0)
	Game.island_kinds[cell] = "hub"
	# geometry, horses and the pastoral folk live in windmere.gd
	windmere = load("res://scripts/windmere.gd").new()
	windmere.position = Game.cell_center(2, 2)
	add_child(windmere)
	hub_node = windmere
	_wm_steps = windmere.build_steps(self)   # = windmere.build(self), one piece per step
	(_wm_steps[0] as Callable).call()


var _wm_steps: Array = []


func _hub_part(i: int) -> void:
	if i < _wm_steps.size():
		(_wm_steps[i] as Callable).call()
	if i == _wm_steps.size() - 1:
		_wm_steps = []
		if Game.flag("tw_fern"):
			spawn_fern()


## Fern the florist, back home in Windmere after Thornwood.
func spawn_fern() -> void:
	if fern_npc != null and is_instance_valid(fern_npc):
		return
	var look := {"skin": Color("e8b896"), "shirt": Color("4fa83d"), "pants": Color("6b4e3d"), "hair": Color("d97a3b"), "hair_style": "bun", "apron": Color("ffd9e6"), "hat": "straw"}
	# her flower stall sits on the spiral city's ring road, near Gull Square
	var fp: Vector3 = windmere.spot("fern") if windmere and windmere.has_method("spot") else Vector3(-4, 2.2, 14)
	var fo: Vector3 = Vector3(fp.x - windmere.CC.x, 0, fp.z - windmere.CC.z).normalized() if windmere else Vector3.BACK
	var ft := Vector3(fo.z, 0, -fo.x)
	fern_npc = _npc(hub_node, "Fern the Florist", look, fp + fo * 2.2, _talk_fern)
	for i in 5:
		Toon.ball(hub_node, 0.3, [Color("ff7fb0"), Color("ffd23f"), Color("e0453a")][i % 3], fp + ft * (-1.2 + i * 0.6) + Vector3(0, 0.4, 0), Vector3(1, 0.6, 1))
	var fs := Toon.solid_box(hub_node, Vector3(3.4, 0.8, 1.0), Color("c89b62"), fp + Vector3(0, 0.4, 0))
	fs.rotation.y = atan2(fo.x, fo.z)


func _talk_fern() -> void:
	Game.say([["Fern", [
		"Home sweet home! My tulips missed me. I can tell. They're droopy. Droopy means love.",
		"Petunia sent a letter. Well, a leaf. With teeth marks. I think it says 'sorry'.",
		"Your brother's out there being brave, sweetheart. Go be brave right back at him.",
		"Want a flower? No? The seagull ate it anyway. Of course he did.",
	].pick_random()]])


func _talk_dulcie() -> void:
	if Game.flag("met_dulcie"):
		var lines: Array = []
		var n: int = Story.sigils()
		if Game.flag("citadel_risen"):
			lines = ["That thing out there... the Citadel. My granddad told me about it when I was little. I thought he made it up to scare me. It worked.", "All three Sigils. Fifty years nobody opened ONE Keep. Go get your brother, kid."]
		elif n == 0:
			lines = ["The Keeps are open: " + Story.remaining_text() + ". Pick one and go. Any order. The Gloam won't wait politely.", "Galecrag's wind, Thornwood's thorns, Embermaw's fire. Each Keep holds a Wind Sigil, if the old songs are right.", "Gem Containers are hidden all over the sea. Look on top of things. Look UNDER things.", "Those big glowing feathers sailors keep finding? Gale Feathers. Worth a pretty shard to collectors, and Galecrag's seal likes them."]
		else:
			lines = ["%d Sigil%s! Rook's sister, everybody. Still standing: %s." % [n, "" if n == 1 else "s", Story.remaining_text()], "You opened a Keep. An actual Gloam Keep. Fifty years, and a kid with a bow does it before lunch."]
			if Game.flag("tw_done"):
				lines.append("Alder's compass? Your GRANDPA'S? ...Kid, sit down sometime. I've got stories. Not today. Today you sail.")
		if Game.flag("tw_open") and not Game.flag("tw_done"):
			lines.append("Thornwood's gate is burnt open? Ha! Then climb that ridiculous beanstalk and bring your brother home.")
		elif Game.flag("keeps_open") and not Game.flag("tw_open"):
			lines.append("Old gardeners say bomb flowers grow wherever the Gloam's roots run. Thornwood's gate is FULL of roots. Throw it AWAY from you, mind.")
		if Game.flag("squall_joined") and not Game.flag("dulcie_squall"):
			Game.set_flag("dulcie_squall")
			await Game.say([["Dulcie", lines.pick_random()], ["Dulcie", "...Also, why is there a seagull glaring at me."], ["Squall", "Because you've got a FISH in your coat pocket, lady. I can SMELL it."]])
			return
		Game.say([["Dulcie", lines.pick_random()]])
		return
	Story.open_keeps()
	await Game.say([
		["Dulcie", "A girl sailing a talking boat with a face like a boiled boot. Must be Tuesday."],
		["Old Rudder (from the dock)", "I HEARD THAT."],
		["Wren", "Please, the Gloamwing took my brother! Do you know where it went?"],
		["Dulcie", "...The Gloamwing. I saw it at dawn, circling the whole sea. And everywhere it flew, the Gloam Keeps CRACKED."],
		["Dulcie", "Three Keeps at the far corners: Galecrag in the northeast, Thornwood in the northwest, Embermaw in the southeast. Sealed for fifty years. Now? Their seals are thin as paper."],
		["Dulcie", "That bird's been hopping between all three. If your brother's anywhere, he's in one of those Keeps. Or he was."],
		["Wren", "Then I'll check all three!"],
		["Dulcie", "Or get blown off a cliff, bitten by a hedge and cooked in a volcano. Either way, a story. Any order you like."],
		["Dulcie", "And hunt down the Gem Containers hidden around the islands. You'll want the extra toughness."],
	])
	Game.set_flag("met_dulcie")
	dulcie.important = false
	Game.set_objective(Story.objective())


func _talk_shop() -> void:
	var opts := ["10 arrows - 10 {cur}", "Gem Container - 120 {cur}" if not Game.flag("c_shop") else "(sold out)", "Bottled fairy - %d {cur}" % FAIRY_PRICE if not Game.flag("fairy_jar") else "(you already carry a fairy)", "5 bombs - 15 {cur}" if Game.has("bombs") else "Bombs? (no Bomb Bag yet)", "Just looking"]
	var hello := "Welcome, sweetie! Kettle's Everything Shop: if we don't have it, you don't need it!"
	if Game.flag("tw_done"):
		hello = "TWO keeps! I've stocked up on bombs just for you, sweetie. And bandages. Mostly for the seagull."
	elif Game.has("bombs"):
		hello = "Is that a BOMB BAG? Oh my. Well, I do sell bombs now. Please don't light them in the shop."
	elif Game.flag("galecrag_done"):
		hello = "Our little hero! I dropped a whole pie when I heard. Worth it! And NO seagulls on the counter, please."
	elif Game.flag("galecrag_open"):
		hello = "You opened a KEEP? Sweetie, stock up on arrows, you'll want them."
	var r: int = await Game.ask("Mama Kettle", hello + " You have %d {cur}." % Game.glass, opts)
	match r:
		0:
			if not Game.has("bow"):
				Game.say([["Mama Kettle", "Arrows without a bow? That's just pointy sticks, dear."]])
			elif Game.arrows >= Game.max_arrows:
				Game.say([["Mama Kettle", "Your quiver's already full, sweetie. I won't take your {cur} for nothing."]])
			elif Game.glass < 10:
				Game.say([["Mama Kettle", "Not enough {cur}, sweetie. Floating barrels out at sea are full of it!"]])
			else:
				Game.add_glass(-10)
				Game.add_arrows(10)
				Game.say([["Mama Kettle", "Ten arrows, freshly pointed!"]])
		1:
			if Game.flag("c_shop"):
				Game.say([["Mama Kettle", "Only had the one, dear. Check the islands!"]])
			elif Game.glass < 120:
				Game.say([["Mama Kettle", "That's a precious one, 120 {cur}. Come back when your pockets clink."]])
			else:
				Game.add_glass(-120)
				Game.set_flag("c_shop")
				Game.add_container()
				Game.say([["★ Gem Container!", "Your Health Gems went up by one!"]])
		3:
			if not Game.has("bombs"):
				Game.say([["Mama Kettle", "Bombs? Without a proper Bomb Bag? Sweetie, you'd blow your pockets off."], ["Mama Kettle", "But bomb flowers grow all over the islands, dear. There's a patch behind the Fish Market, and Bo keeps powder kegs at the Naval Yard. Pick one, throw it, run!"], ["Mama Kettle", "They say Thornwood's full of them too... and SOMEBODY must've left a bag up there. A bag lets you CARRY bombs."]])
			elif Game.bombs >= Game.max_bombs:
				Game.say([["Mama Kettle", "Your bag's stuffed full, dear. Any more and you'd be a walking firework."]])
			elif Game.glass < 15:
				Game.say([["Mama Kettle", "Fifteen {cur} for five bombs, sweetie. Explosions aren't cheap!"]])
			else:
				Game.add_glass(-15)
				Game.add_bombs(5)
				Game.say([["Mama Kettle", "Five bombs, fresh from the... well, I don't ask where Felix gets them."], ["Felix (from outside)", "I DON'T get them! Don't tell people that!"]])
		2:
			# (Kettle used to sell a "Swift Sail" here; boat speed now lives only
			# in the Naval Yard's Swift Canvas, so she sells a fairy instead.)
			if Game.flag("fairy_jar"):
				Game.say([["Mama Kettle", "You've already got a fairy in your pocket, sweetie. Two would only bicker."]])
			elif Game.glass < FAIRY_PRICE:
				Game.say([["Mama Kettle", "A fairy's %d {cur}, dear. They eat a LOT of sugar." % FAIRY_PRICE]])
			else:
				Game.add_glass(-FAIRY_PRICE)
				Game.set_flag("fairy_jar", true)
				Game.say([["★ Bottled fairy!", "If you faint on dry land, she pops out and revives you once."], ["Mama Kettle", "Keep her somewhere warm. Not your sock. She hates the sock."], ["Old Rudder (from the dock)", "She is NOT riding on me. Last one tickled."]])
		_:
			Game.say([["Mama Kettle", "Look all you like, sweetie!"]])


func _talk_felix() -> void:
	var song := "♪ Oh the wind blows WEST, and the wind blows EAST... ♪\n♪ and Felix is the handsomest bard at the feast! ♪\n...Tips appreciated."
	if Game.flag("galecrag_done"):
		song = "♪ Oh WREN climbed the crag where the wild winds blow... ♪\n♪ and bonked a big baby right on its... toe? ♪\nI heard your BOAT wrote a shanty. Mine's better. Tips appreciated."
	var r: int = await Game.ask("Felix", song, ["Tip 1 {cur}", "Clap politely", "Walk away slowly"])
	match r:
		0:
			if Game.glass >= 1:
				Game.add_glass(-1)
				Game.say([["Felix", "My HERO. I'll write a song about you. ♪ Wren, Wren, she tipped me a shard... ♪ ...needs work."]])
			else:
				Game.say([["Felix", "Ah, a fellow starving artist. I respect it."]])
		1:
			Game.say([["Felix", "Polite clapping. The sweetest sound. Second sweetest. {Cur} is sweeter."]])
		_:
			Game.say([["Felix", "♪ She walked away slowly... into the night... ♪ It's noon? ♪ ...into the noon... ♪"]])


func _talk_zola() -> void:
	var hints := [
		"I see... a lonely palm, hiding beside Kelpie Cove. Something glitters beneath it. Something... healthy.",
		"An old watchtower in the west keeps a gem in its crown.",
		"A spire to the north is struck by storms, and crowned with treasure.",
		"Snapjacks guard their shoal beside Pebble Pile, in the south. Defeat them all and their hoard is yours.",
		"Bells ring for those with true aim, on a rock in the east.",
		"Your own windmill hides a secret, child. Management doesn't want you to know.",
		"Floating barrels carry {cur}. Sail right through them, or shoot them!",
	]
	var urgent: Array = []
	if Game.flag("citadel_risen"):
		urgent = ["A fortress of storm and shadow, rising from the deep. Your brother's heartbeat is inside it, child. I can hear it. Loudly. He's very annoyed."]
	elif not Game.flag("keeps_open"):
		urgent = ["Speak with the harbormaster, child. She knows more than her hat suggests."]
	else:
		for k in Story.remaining():
			match k:
				"galecrag":
					urgent.append("Galecrag, in the northeast... golden rings in the sky, and a baby made of fluff and appetite. Knock it down, then bonk it.")
					urgent.append("A block jammed in a corner cannot be pushed. It can only be... YANKED.")
				"thornwood":
					if not Game.flag("tw_open"):
						urgent.append("Brambles in the northwest choke a sleeping gate. Beside it grows a flower that wants very badly to explode. Let it.")
					else:
						urgent.append("A sleepy bud too high to touch... wake its neighbor with an arrow, and let the neighbor do the shouting.")
						urgent.append("Round things roll downhill, child. Even angry round things.")
						urgent.append("Iron thorns fear only the biggest bloom. Pull it down from afar... or shake its pillar until it falls.")
						urgent.append("A flower with a big mouth... feed it something it will regret.")
				"embermaw":
					urgent.append("Fire in the southeast. Embermaw's heart burns hot. Bring water for your boat. He will complain anyway.")
		urgent.append("Three Keeps, three Sigils. Still waiting for you: " + Story.remaining_text() + ".")
		if Game.flag("squall_joined"):
			urgent.append("That seagull on your shoulder... I see in his future: crumbs. So many crumbs.")
	var pick: String = urgent.pick_random() if randf() < 0.7 else hints.pick_random()
	Game.say([["Madame Zola", "Cross my palm with... nothing, I'm feeling generous."], ["Madame Zola", pick]])


func _talk_toby() -> void:
	if Game.flag("tw_done"):
		Game.say([["Toby", ["Fern says you fought a giant FLOWER! Did it have teeth?! It had teeth, didn't it!", "Can I hold a bomb? Just ONE? I'll be careful! ...Mom says no.", "When I grow up I'm gonna blow up a castle too! A small one. A sandcastle."].pick_random()]])
		return
	if Game.has("bombs"):
		Game.say([["Toby", "Is that a BOMB BAG?! Blow up that rock! Any rock! ...Okay, not MY rock."], ["Squall", "Kid's got the right idea. There are cracked rocks all over this sea. BOOM first, questions never."]])
		return
	if Game.flag("galecrag_done"):
		await Game.say([["Toby", "IS THAT A TALKING SEAGULL?! Can he do tricks?!"], ["Squall", "I can do one trick, kid. It's called 'leaving'."], ["Toby", "WHOA."]])
		return
	if Game.flag("galecrag_open"):
		Game.say([["Toby", "You opened GALECRAG?! Everyone's talking about it! Mama Kettle dropped a whole pie!"]])
		return
	Game.say([["Toby", ["I found a feather once! ...It was a chicken feather. Still counts.", "You're Rook's sister?! He's the best sailor EVER! He once out-sailed a waterspout!", "When I grow up I'm gonna have a talking boat too. Mine'll be NICE though.", "Did you know you can shoot arrows from the boat? Hold aim while you're sailing!"].pick_random()]])


# ====================================================================== keeps

func _keep(cell: Vector2i, title: String, rock: Color, gloam: Color, custom_gate: bool = false) -> Node3D:
	Game.island_names[cell] = title
	Game.add_island_spot(title, Game.cell_center(cell.x, cell.y), 150.0)
	Game.island_kinds[cell] = "keep"
	var n := Node3D.new()
	n.position = Game.cell_center(cell.x, cell.y)
	add_child(n)
	Toon.land(n, 56, 48, -5.0, 1.0, rock.lightened(0.35))
	Toon.land(n, 44, 38, 1.0, 3.0, rock)
	for i in 9:
		var a := i * TAU / 9.0
		var r := randf_range(18.0, 34.0)
		var h := randf_range(10.0, 24.0)
		Toon.solid(n, Toon.cyl_mesh(0.5, randf_range(3.0, 5.0), h, 6), rock.darkened(0.2), Vector3(cos(a) * r, 3.0 + h * 0.5, sin(a) * r))
	# the keep: a dark fortress with a sealed gate facing the hub
	var to_hub := (Vector3.ZERO - n.position).normalized()
	var k := Node3D.new()
	k.position = Vector3(0, 3.0, 0)
	k.rotation.y = atan2(to_hub.x, to_hub.z)
	n.add_child(k)
	Toon.solid_box(k, Vector3(22, 16, 16), rock.darkened(0.35), Vector3(0, 8, -6))
	for sx in [-1.0, 1.0]:
		Toon.solid(k, Toon.cyl_mesh(2.6, 3.2, 22, 8), rock.darkened(0.4), Vector3(11 * sx, 11, 2))
		Toon.cyl(k, 0.0, 3.6, 4.0, gloam, Vector3(11 * sx, 24, 2))
	Toon.solid_box(k, Vector3(3, 10, 3), rock.darkened(0.45), Vector3(-4.5, 5, 2.4))
	Toon.solid_box(k, Vector3(3, 10, 3), rock.darkened(0.45), Vector3(4.5, 5, 2.4))
	Toon.solid_box(k, Vector3(12, 3, 3), rock.darkened(0.45), Vector3(0, 11.5, 2.4))
	var eye := Toon.ball(k, 1.2, Color("ffe04a"), Vector3(0, 14, 2.2), Vector3(1.6, 1, 0.4))
	eye.material_override = Toon.mat(Color("ffe04a"), false, 2.5)
	k.set_meta("eye", eye)
	Toon.sign_label(k, title, Vector3(0, 20, 4), 80, gloam.lightened(0.5))
	for i in 3:
		var a := randf() * TAU
		Enemies.crab(n, Vector3(cos(a) * 30.0, 3.5, sin(a) * 30.0))
	if custom_gate:
		return k
	var seal := Toon.box(k, Vector3(6, 10, 0.6), gloam, Vector3(0, 5, 2.4))
	seal.material_override = Toon.mat(gloam.lightened(0.15), false, 1.8)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(6, 10, 1)
	cs.shape = sh
	cs.position = Vector3(0, 5, 2.4)
	body.add_child(cs)
	k.add_child(body)
	var lines := [
		"A wall of swirling Gloam blocks the gate. It hums. It smells faintly of wet socks.",
		"Somewhere far inside, you think you hear someone calling your name...",
		"(This Keep's seal still holds. Coming soon!)",
	]
	PropsScript.signpost(k, Vector3(5.5, 0, 9), "The Sealed Gate", lines, 0)
	return k


# ====================================================================== small islands

func _small(d: Dictionary) -> void:
	var cell: Vector2i = d["cell"]
	# two islands can share a cell (Lonely Palm + Kelpie Cove): names combine
	Game.island_names[cell] = (str(Game.island_names[cell]) + " & " + str(d["name"])) if Game.island_names.has(cell) else d["name"]
	Game.island_kinds[cell] = "small"
	# deterministic layout per island (reproducible runs/tests); the global RNG
	# is re-randomized once the world is built (see _ready)
	seed(hash(str(d["name"])))
	var n := Node3D.new()
	var jitter := Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
	if d.has("offset"):
		jitter = d["offset"]
	n.position = Game.cell_center(cell.x, cell.y) + jitter
	Game.add_island_spot(str(d["name"]), n.position, 95.0)
	add_child(n)
	var r := randf_range(20.0, 27.0)
	var grass: Color = d.get("grass", GRASS)
	var sand: Color = d.get("sand", SAND)
	var g := _base(n, r, grass, sand, absi(hash(str(d["name"]))) % 100000)
	var id: String = d.get("id", "isle_%d_%d" % [cell.x, cell.y])
	# landmark geography: stacks, spires, arches, cliff plateaus (land_isles.gd)
	var blockers: Array = LandIsles.build(n, str(d["name"]), r, g, grass)
	isle_nodes.append([str(d["name"]), n, r])
	# scenery
	for i in randi_range(2, 4):
		var a := randf() * TAU
		var rr := randf_range(6.5, r - 8.0)   # centre (NPC, chest) and sign stay clear
		var p := Vector3(cos(a) * rr, g, sin(a) * rr)
		if blockers.any(func(bl: Vector3) -> bool: return Vector2(p.x - bl.x, p.z - bl.y).length() < bl.z):
			continue
		if d.get("cactus", false):
			_cactus(n, p)
		elif d.get("mushrooms", false):
			pass
		else:
			Toon.palm(n, p, randf_range(4.5, 6.5))
	for i in randi_range(2, 4):
		var a := randf() * TAU
		Toon.rock(n, Vector3(cos(a) * (r + 1.5), 0.6, sin(a) * (r + 1.5)), randf_range(1.2, 2.4), LandIsles.rock_color(str(d["name"])))
	match str(d["kind"]):
		"chest_high":
			var top := _climb(n, g, 7, d.get("mushrooms", false), d.get("bones", false))
			PropsScript.chest(n, top + Vector3(0, 0.0, 0), id, {"glass": d["glass"]})
			if d.has("feather"):
				_feather(n, top + Vector3(0, 0.1, 1.5), str(d["feather"]))
		"heart":
			var top := _climb(n, g, 9 if d.get("tower", false) else 11, false, false, d.get("tower", false))
			PropsScript.container(n, top + Vector3(0, 0.1, 0), "c_" + id)
		"targets":
			var hits := [0]
			var reward: Dictionary = {"arrows": true} if d.get("quiver", false) else {"glass": d.get("glass", 40)}
			var on_all := func():
				hits[0] += 1
				if hits[0] == 3:
					Game.hud.toast("All three targets hit! A chest appeared!")
					PropsScript.chest(n, Vector3(0, g, 0), id, reward)
			if Game.flag(id):
				PropsScript.chest(n, Vector3(0, g, 0), id, reward)
			for i in 3:
				var a := i * TAU / 3.0 + 0.4
				var p := n.to_global(Vector3(cos(a) * (r + 14.0), 0, sin(a) * (r + 14.0)))
				if d.get("quiver", false):
					Toon.rock(n, Vector3(cos(a) * (r + 14.0), 0.0, sin(a) * (r + 14.0)), 2.2, Color("8d8a99"))
				PropsScript.target(n, p, n.global_position + Vector3(0, 3, 0), on_all, 3.0)
			PropsScript.signpost(n, Vector3(3, g, 3), "Sign", ["Three targets surround this island.", "Hit all three, and the island shall reward you!\n(Try shooting from your boat.)"], 45)
		"crabs":
			var left := [int(d["count"])]
			var reward2: Dictionary = {"glass": d["glass"]}
			var on_dead := func():
				left[0] -= 1
				if left[0] == 0:
					Game.hud.toast("All the Snapjacks are gone! A chest appeared!")
					PropsScript.chest(n, Vector3(0, g, 0), id, reward2)
			if Game.flag(id):
				PropsScript.chest(n, Vector3(0, g, 0), id, reward2)
			else:
				for i in int(d["count"]):
					var a := randf() * TAU
					Enemies.crab(n, Vector3(cos(a) * 8.0, g + 0.5, sin(a) * 8.0), on_dead)
		"sparkle":
			var a := randf() * TAU
			var p := Vector3(cos(a) * 6.0, g, sin(a) * 6.0)
			if d["reward"] == "container":
				Toon.palm(n, p + Vector3(1.2, 0, 0), 7.5, 25)
			PropsScript.sparkle(n, p, id, _sparkle_reward.bind(str(d["reward"]), n.to_global(p) + Vector3(0, 0.5, 0)))
		"trader":
			_trader(n, d, g, id)
	if d.has("secret"):
		_secret(n, g, r, str(d["secret"]), str(d.get("secret_id", "sec_%d_%d" % [cell.x, cell.y])))
	IslesFun.new().setup(self, n, d, g, r, id, blockers)   # isles_fun.gd: this island's activity
	# merge the island's static toon props into one baked mesh (draw calls)
	GfxMesh.bake(n)


## A bomb-only secret: a nook of boulders sealed by a cracked rock.
func _secret(n: Node3D, g: float, r: float, kind: String, id: String) -> void:
	var c := Vector3(0, g, -(r - 6.5))
	for k in 5:
		var a := PI * 0.25 + k * PI * 0.125 + PI
		Toon.rock(n, c + Vector3(cos(a) * 2.6, 0.6, sin(a) * 2.6 + 0.4), 1.7, Color("8d8a99"), 1.0)
	Toon.rock(n, c + Vector3(-2.6, 0.6, 0.6), 1.6, Color("8d8a99"), 1.0)
	Toon.rock(n, c + Vector3(2.6, 0.6, 0.6), 1.6, Color("8d8a99"), 1.0)
	Toon.solid_box(n, Vector3(7.0, 0.8, 6.6), Color("8d8a99"), c + Vector3(0, 3.0, 0.2), Vector3(0, 0, 4))
	var lines: Array = []
	match kind:
		"container":
			lines = ["Behind the cracked rock, something glows a soft, healthy red.", "A good BOOM would do it."]
		"gerald":
			lines = ["A muffled voice from inside the rock: \"HELLO? Is someone out there? I've been stuck in here for THREE WEEKS!\"", "\"...Okay, two days. It FEELS like three weeks. Do you have anything EXPLOSIVE? Asking for me.\""]
			if not Game.flag("sec_gerald_thanks"):
				gerald = _npc(n, "Gerald", {"skin": Color("f2c6a0"), "shirt": Color("e0453a"), "pants": Color("3b5f8a"), "hair": Color("e8cf7a"), "hair_style": "spiky", "hat": "bandana", "hat_color": Color("4fa83d")}, c + Vector3(0, 0, 0.3), _talk_gerald)   # clear of the back boulders
				gerald.interact_radius = 2.2
				gerald.important = true
	var rock = PropsScript.cracked_rock(n, c + Vector3(0, 0, 2.2), id, Vector3(3.4, 3.0, 1.8), lines, _on_secret.bind(n, c, kind, id))
	if rock == null:
		_on_secret(n, c, kind, id, false)


func _on_secret(n: Node3D, c: Vector3, kind: String, id: String, fresh: bool = true) -> void:
	match kind:
		"container":
			var p = PropsScript.container(n, c + Vector3(0, 0.1, 0), "c_" + id)
			if fresh and p:
				Game.hud.toast("KA-BOOM! The rock crumbles... and something red sparkles inside!")
		"gerald":
			if fresh:
				Game.hud.toast("Gerald: FREEDOM! Sweet, crunchy, salty FREEDOM!")


func _talk_gerald() -> void:
	if not Game.flag("sec_2_0"):
		Game.say([["Gerald (muffled)", "Mmmf! I can hear you! I can't SEE you! There's a ROCK in the way! Bomb it! BOMB IT!"]])
		return
	if Game.flag("sec_gerald_thanks"):
		Game.say([["Gerald", ["Freedom tastes like snow. And a little like rock dust.", "I'm going to stay here a while. It's peaceful. Rocky, but peaceful.", "If you see that bird, tell it Gerald says 'no hard feelings'. And also 'ow'."].pick_random()]])
		return
	await Game.say([
		["Gerald", "You blew up my rock! My HERO! Gerald. Yes. THAT Gerald. From the notice board."],
		["Gerald", "I tried to ride the Gloamwing. Everyone said don't. I said, 'what's the worst that could happen?'"],
		["Gerald", "The worst that could happen is: it drops you on a frozen island, and a rock rolls over your cave. That's the worst. I've checked."],
		["Squall", "You rode the GLOAMWING? ...Respect. Stupid, but respect."],
		["Gerald", "Here, it's all I have. I found it in the cave. I've been licking it for warmth. It's clean. Mostly."],
	])
	Game.add_glass(40)
	Game.hud.toast("+40 {cur}")
	Game.set_flag("sec_gerald_thanks")
	if is_instance_valid(gerald):
		gerald.important = false



func _cactus(n: Node3D, p: Vector3) -> void:
	var c := Color("4fa83d")
	Toon.cyl(n, 0.45, 0.5, 3.0, c, p + Vector3(0, 1.5, 0))
	Toon.ball(n, 0.45, c, p + Vector3(0, 3.0, 0))
	Toon.cyl(n, 0.25, 0.28, 1.2, c, p + Vector3(0.7, 1.8, 0), Vector3(0, 0, 0))
	Toon.cyl(n, 0.25, 0.28, 0.6, c, p + Vector3(0.45, 1.3, 0), Vector3(0, 0, 90))
	Toon.ball(n, 0.2, Color("ff6fa3"), p + Vector3(0, 3.45, 0))


## A pillar in the middle of the island with a spiral of stepping columns
## around it. Returns the local position of the pillar's top.
func _climb(n: Node3D, g: float, steps: int, mushrooms: bool, bones: bool, tower: bool = false) -> Vector3:
	var top_h := g + 1.2 * steps + 1.2
	var c := Vector3(0, 0, 0)
	if tower:
		Toon.solid(n, Toon.cyl_mesh(2.2, 2.6, top_h - 1.0, 10), Color("c9c3d6"), Vector3(0, 1.0 + (top_h - 1.0) * 0.5, 0))
		for i in 8:
			var a := i * TAU / 8.0
			Toon.box(n, Vector3(0.8, 0.8, 0.8), Color("c9c3d6"), Vector3(cos(a) * 2.0, top_h + 0.4, sin(a) * 2.0))
	elif bones:
		Toon.solid(n, Toon.cyl_mesh(2.2, 3.0, top_h - 1.0, 8), Color("f4efe2"), Vector3(0, 1.0 + (top_h - 1.0) * 0.5, 0))
		for i in 6:
			var z := -9.0 + i * 3.6
			for sx in [-1.0, 1.0]:
				Toon.cyl(n, 0.3, 0.4, 9.0, Color("f4efe2"), Vector3(6.5 * sx, g + 3.5, z), Vector3(0, 0, -25 * sx))
	else:
		# natural rock spire in the island's own stone (land_isles.gd)
		LandIsles.rock_pillar(n, top_h, Color("a8957a"), int(n.position.x * 7.0 + n.position.z * 13.0))
	for k in steps:
		var a := k * deg_to_rad(42.0)
		var r := lerpf(5.6, 4.2, float(k) / maxf(1.0, steps - 1.0))
		var t := g + 1.2 * (k + 1)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if mushrooms:
			Toon.cyl(n, 0.35, 0.45, t - 1.0, Color("f4efe2"), Vector3(p.x, 1.0 + (t - 1.5) * 0.5, p.z))
			Toon.solid(n, Toon.cyl_mesh(0.6, 1.4, 0.7, 12), Color("e0453a") if k % 2 == 0 else Color("ff8fd0"), Vector3(p.x, t - 0.35, p.z))
		else:
			var col := Color("9c8b74").lightened(0.08 * (k % 3))
			if bones:
				col = Color("f4efe2")
			Toon.solid_box(n, Vector3(1.6, t - 1.0, 1.6), col, Vector3(p.x, 1.0 + (t - 1.0) * 0.5, p.z), Vector3(0, -rad_to_deg(a), 0))
	return c + Vector3(0, top_h, 0)


func _sparkle_reward(kind: String, where: Vector3) -> void:
	match kind:
		"container":
			var p = PropsScript.Pickup.new()
			p.kind = "container"
			p.id = "c_lonely_palm"
			Game.main.add_child(p)
			p.global_position = where
			Game.hud.toast("Something was buried under the palm!")
		"bottle":
			Game.add_glass(20)
			Game.say([["Message in a bottle", "\"To whoever finds this: I have been stranded on this beach for three days. Send help. Also snacks.\""], ["Message in a bottle", "\"P.S. Never mind, I was rescued. Keep the {cur}.\"   (+20 {cur})"]])
		"glass40":
			Game.add_glass(40)
			Game.say([["★ Treasure!", "An old lantern, packed with 40 {cur}! Who keeps {cur} in a lantern?"]])


# ====================================================================== traders

func _trader(n: Node3D, d: Dictionary, g: float, id: String) -> void:
	var who: String = d["npc"]
	var looks := {
		"Mo the Rock Enthusiast": {"skin": Color("e8b896"), "shirt": Color("8a8f99"), "pants": Color("5a4a3b"), "hair": Color("6b4423"), "beard": Color("6b4423"), "glasses": true, "hat": "straw"},
		"Barnaby, Tollkeeper": {"skin": Color("a8c070"), "shirt": Color("8a5a2b"), "pants": Color("3b3b3b"), "hair": Color("3b5f2b"), "hair_style": "spiky", "wide": 1.5, "scale": 1.3},
		"Sheila (Retired Sea Witch)": {"skin": Color("9ad7c0"), "shirt": Color("2b6b6b"), "pants": Color("1d3a3a"), "hair": Color("e8e8f0"), "hair_style": "long", "hat": "wizard", "hat_color": Color("2b2f45")},
		"Crowley": {"skin": Color("e3c07a"), "shirt": Color("6b8a3b"), "pants": Color("3b5f8a"), "hair": Color("e8cf7a"), "hair_style": "spiky", "hat": "straw"},
		"Ines the Painter": {"skin": Color("f5d0b0"), "shirt": Color("f4efe2"), "pants": Color("3f6fd9"), "hair": Color("d94848"), "hair_style": "bun", "apron": Color("ff8fd0"), "hat": "bandana", "hat_color": Color("ffd23f")},
		"Mizzen the Mysterious": {"skin": Color("c98b5e"), "shirt": Color("2a1838"), "pants": Color("2a1838"), "hair": Color("161018"), "hat": "wizard", "hat_color": Color("161018"), "wide": 1.2},
	}
	if who == "The Duck":
		_duck(n, g, id)
		return
	var talk := Callable()
	match who:
		"Mo the Rock Enthusiast":
			talk = _talk_mo.bind(id)
		"Barnaby, Tollkeeper":
			talk = _talk_barnaby.bind(id)
			Toon.solid_box(n, Vector3(2, 2.6, 2), Color("d9483b"), Vector3(-2.5, g + 1.3, 0))
			Toon.box(n, Vector3(4, 0.2, 0.2), Color("f7f3ea"), Vector3(0.5, g + 1.2, 0), Vector3(0, 0, 0))
		"Sheila (Retired Sea Witch)":
			talk = _talk_sheila.bind(id)
			Toon.cyl(n, 0.9, 0.7, 1.0, Color("2b2f45"), Vector3(2.0, g + 0.5, 0))
			var brew := Toon.cyl(n, 0.75, 0.75, 0.1, Color("6be36b"), Vector3(2.0, g + 1.0, 0), Vector3.ZERO, false)
			brew.material_override = Toon.mat(Color("6be36b"), false, 1.5)
		"Crowley":
			talk = _talk_crowley.bind(id)
			_feather(n, Vector3(2.4, g + 0.1, -1.4), "feather_crowley")
			Toon.cyl(n, 0.08, 0.08, 3.0, Color("6b4423"), Vector3(0, g + 1.0, -1.2))
			Toon.box(n, Vector3(2.4, 0.1, 0.1), Color("6b4423"), Vector3(0, g + 1.8, -1.2))
		"Ines the Painter":
			talk = _talk_ines.bind(id)
			Toon.box(n, Vector3(1.4, 1.8, 0.1), Color("f4efe2"), Vector3(1.8, g + 1.6, 0.3), Vector3(-10, 30, 0))
			Toon.cyl(n, 0.05, 0.05, 2.0, Color("6b4423"), Vector3(1.8, g + 1.0, 0.6), Vector3(10, 30, 0))
		"Mizzen the Mysterious":
			talk = _talk_mizzen.bind(id)
			for i in 3:
				Toon.box(n, Vector3(0.8, 0.8, 0.8), Color("5b3a7a"), Vector3(1.6 + i * 0.3, g + 0.4 + i * 0.8, -0.5), Vector3(0, i * 20, 0))
	_npc(n, who, looks.get(who, {}), Vector3(0, g, 0), talk).important = not Game.flag(id)


func _done(id: String) -> void:
	Game.set_flag(id)
	for npc in get_tree().get_nodes_in_group("interactable"):
		if "important" in npc and npc.get_parent() and npc.get_parent().get_parent() == self and Game.cell_of(npc.global_position) == Game.cell_of(Game.player.global_position):
			npc.important = false


func _talk_mo(id: String) -> void:
	if Game.flag(id):
		Game.say([["Mo", ["Rock fact: some rocks are older than other rocks.", "Rock fact: if you stack enough rocks, it's a cliff.", "I've named every rock on this island. That one's Kevin."].pick_random()]])
		return
	await Game.say([
		["Mo", "A visitor! Do you like rocks? Of course you do. Everyone secretly loves rocks."],
		["Mo", "Rock fact one: this island is MADE of rocks. Under the sand. Rocks."],
		["Mo", "Rock fact two: pebbles are just rocks that believe in themselves less."],
		["Mo", "Rock fact three: ...I'm out of facts. Here, take some {cur}. It's a rock that went to art school."],
	])
	Game.add_glass(30)
	Game.hud.toast("+30 {cur}")
	_done(id)


func _talk_barnaby(id: String) -> void:
	if Game.flag(id):
		Game.say([["Barnaby", "Your standing permit is valid! Please enjoy standing."]])
		return
	var r: int = await Game.ask("Barnaby", "HALT! This is a TOLL island. Standing here costs 5 {cur}. Sitting is extra.", ["Pay 5 {cur}", "Refuse"])
	if r == 0 and Game.glass >= 5:
		Game.add_glass(-5)
		await Game.say([["Barnaby", "Thank you! The island is now legally yours to stand on. Here's your receipt."]])
		await Game.give_item("receipt")
		_done(id)
	elif r == 0:
		Game.say([["Barnaby", "Not enough! You may stand on ONE foot until you can pay."]])
	else:
		Game.say([["Barnaby", "Then I shall glare at you. *glares* ...okay that's tiring. Fine. Stand for free. Just this once."]])


func _talk_sheila(id: String) -> void:
	if not Game.has("bow"):
		Game.say([["Sheila", "Come back when you've got something to shoot with, dearie."]])
		return
	Game.add_arrows(99)
	var curses := ["sneeze at every wedding you attend", "always pick the slowest line at the market", "hear seagulls laughing at you. Specifically you", "never find matching socks again"]
	await Game.say([
		["Sheila", "Ooh, a quiver! Let me fill that up for you. Free! I'm retired, I do what I want."],
		["Sheila", "Old habits though. I curse you to... %s. Hee hee!" % curses.pick_random()],
		["★", "Your arrows were refilled!"],
	])
	_done(id)


func _talk_crowley(id: String) -> void:
	if Game.flag(id):
		Game.say([["Crowley", "Still no crows. I'm VERY good at my job."]])
		return
	await Game.say([
		["Crowley", "Don't call me a scarecrow. I'm a crow-scarer. Totally different union."],
		["Crowley", "I've scared off every crow on this island. There were zero. I scared all zero of them."],
		["Crowley", "Well. There WAS one enormous dark bird yesterday. It dropped that big glowy feather over there and fled. I'm counting it as a win."],
		["Crowley", "Here, have my wages. I don't have pockets."],
	])
	Game.add_glass(10)
	Game.hud.toast("+10 {cur}")
	_done(id)


func _talk_ines(id: String) -> void:
	if Game.flag(id):
		Game.say([["Ines", "How's the portrait? I think I really captured your... general shape."]])
		return
	await Game.say([
		["Ines", "Oh! Oh, don't move. The LIGHT on you. Hold still..."],
		["Ines", "...and DONE! Eleven seconds. A masterpiece. Take it, it's yours."],
	])
	await Game.give_item("portrait")
	_done(id)


func _talk_mizzen(id: String) -> void:
	var r: int = await Game.ask("Mizzen", "Psst. Mystery box. 20 {cur}. What's inside? It's a MYSTERY. That's the whole point.", ["Buy a mystery box (20 {cur})", "That sounds like a scam"])
	if r != 0:
		Game.say([["Mizzen", "Scam is such an ugly word. I prefer 'surprise economy'."]])
		return
	if Game.glass < 20:
		Game.say([["Mizzen", "No {cur}, no mystery. Them's the rules."]])
		return
	Game.add_glass(-20)
	var roll := randf()
	if roll < 0.35:
		Game.add_glass(50)
		Game.say([["Mystery box", "It's... 50 {cur}! Mizzen looks as surprised as you are."]])
	elif roll < 0.6 and Game.has("bow"):
		Game.add_arrows(99)
		Game.say([["Mystery box", "A big bundle of arrows! Quiver refilled."]])
	elif roll < 0.8:
		Game.heal(20)
		Game.say([["Mystery box", "A warm sandwich. You feel fully healed. Mostly by the sandwich."]])
	else:
		Game.say([["Mystery box", "It's empty."], ["Mizzen", "...Huh. Mysterious!"]])
	_done(id)


func _duck(n: Node3D, g: float, id: String) -> void:
	var duck := Node3D.new()
	duck.position = Vector3(0, g, 0)
	n.add_child(duck)
	var y := Color("ffd23f")
	Toon.ball(duck, 3.0, y, Vector3(0, 2.6, 0), Vector3(1.2, 0.85, 1.4))
	Toon.ball(duck, 1.8, y, Vector3(0, 5.8, 2.2))
	Toon.ball(duck, 0.9, Color("f28a1e"), Vector3(0, 5.5, 4.0), Vector3(1.2, 0.45, 1.3))
	for sx in [-1.0, 1.0]:
		Toon.ball(duck, 0.35, Color("161018"), Vector3(0.8 * sx, 6.3, 3.6))
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 3.4
	cs.shape = sh
	cs.position = Vector3(0, 2.6, 0)
	body.add_child(cs)
	duck.add_child(body)
	var talker = NPCScript.new()
	talker.npc_name = "The Duck"
	talker.look = {"scale": 0.01}
	talker.on_talk = _talk_duck.bind(id)
	talker.interact_radius = 6.5
	talker.face_player = false
	talker.position = Vector3(0, g, 4.5)
	talker.important = not Game.flag(id)
	n.add_child(talker)
	load("res://scripts/bubble_bath.gd").new().setup(n, g, talker)   # Bubble Bath minigame (bubble_bath.gd)


func _talk_duck(id: String) -> void:
	duck_quacks += 1
	if Game.flag(id):
		Game.say([["The Duck", "quack."]])
	elif duck_quacks < 3:
		Game.say([["The Duck", "QUACK." if duck_quacks == 1 else "...QUACK."]])
	else:
		await Game.say([["The Duck", "QUACK QUACK QUACK."], ["★", "The Duck has left a gift? It's 25 {cur}. You decide not to ask where it came from."]])
		Game.add_glass(25)
		_done(id)


func _feather(n: Node3D, pos: Vector3, fid: String) -> void:
	if Game.flag(fid):
		return
	var p = PropsScript.Pickup.new()
	p.kind = "feather"
	p.id = fid
	p.position = pos
	n.add_child(p)


func on_feather() -> void:
	var n: int = load("res://scripts/keep_galecrag.gd").feathers()
	if galecrag and galecrag.gate:
		galecrag.gate.refresh()
	var lore := [
		"Scratched into the quill, tiny: \"The wind remembers.\" Who writes on a FEATHER?",
		"It smells like a storm and, faintly, like an angry bird. The Gloamwing must have shed it.",
		"When you hold it up, it points northeast, toward Galecrag. Then it sneezes. Feathers can't sneeze.",
	]
	Game.add_glass(15)
	if n >= 3:
		Game.add_glass(50)
		await Game.say([["★ Gale Feather! (3/3)", "A huge, glowing feather, still humming with wind. That's all three! (+15 {cur})"], ["★", "The three feathers hum together and shed a little shower of {cur}. (+50 bonus {cur}!)"], ["Wren", "Pretty. And they make Galecrag's wind behave a little nicer, I bet."]])
	else:
		await Game.say([["★ Gale Feather! (%d/3)" % n, "A huge, glowing feather, still humming with wind. (+15 {cur})"], ["★", lore[clampi(n - 1, 0, 2)]]])


## cine agent: the first time Old Rudder sails into Windmere's square, a short
## Wind Waker style island reveal: a slow sweep around the town from the sea.
func _windmere_arrival(line: String) -> void:
	Game.lock()
	var b = Game.boat
	if b:
		b.sail_up = false
	Cine.begin(self)
	var c: Vector3 = Game.cell_center(2, 2)
	var bp: Vector3 = b.global_position if b else c + Vector3(-100, 0, 0)
	var a0 := atan2(bp.x - c.x, bp.z - c.z)
	# the spiral city: sweep round the walls, looking up at the cathedral
	var cc: Vector3 = windmere.to_global(windmere.CC) if windmere else c
	Cine.orbit(cc, 118.0, 30.0, a0 - 0.25, a0 + 0.35, 4.5, 50.0, 14.0)
	Cine.sting("small")
	await Cine.hold(4.0)
	Cine.end()
	Game.unlock()
	Game.hud.toast(line, 6.0)


func _process(_delta: float) -> void:
	var p = Game.player
	if p == null:
		return
	Grapple.attach_visuals()
	if Game.has("grapple") and not Game.flag("glove_slotted"):
		Game.set_flag("glove_slotted")
		Game.slot_item = "grapple"
		Game.stats_changed.emit()
	if not Game.flag("keeps_open") and Game.visited.has(Vector2i(2, 2)):
		Story.open_keeps()
	if Game.has("bombs") and not Game.flag("bombs_slotted"):
		Game.set_flag("bombs_slotted")
		Game.slot_item = "bombs"
		Game.stats_changed.emit()
	if not p.in_boat or not Game.flag("rook_taken"):
		return
	var cell := Game.cell_of(p.global_position)
	if cell == last_boat_cell:
		return
	last_boat_cell = cell
	var key := "ck_%d_%d" % [cell.x, cell.y]
	if CRANK_LINES.has(cell) and not Game.flag(key) and Game.lock_count == 0:
		Game.set_flag(key)
		var line: String = "Old Rudder: " + CRANK_LINES[cell]
		if Game.flag("squall_joined"):
			line += "\n" + SQUALL_LINES.pick_random()
		if cell == Vector2i(2, 2):
			_windmere_arrival(line)   # cine agent: first sight of Windmere
			return
		Game.hud.toast(line, 6.0)
		return
	for q in NW_LINES:
		var cond: bool = Game.has("bombs") if q[1] == "has_bombs" else Game.flag(q[1])
		if cell == q[2] and cond and not Game.flag(q[0]) and Game.lock_count == 0:
			Game.set_flag(q[0])
			Game.hud.toast("Old Rudder: " + Game.fmt(q[3]), 6.0)
			return


func debug_views() -> Array:
	var hub := Game.cell_center(2, 2)
	return [
		{"name": "08_hub", "pos": hub + Vector3(-84, 2.9, 4), "yaw": -1.33, "pitch": 0.05},
		{"name": "09_keep", "boat": true, "pos": Game.cell_center(4, 0) + Vector3(-95, 0, 95), "yaw": PI * 0.75 + PI},
		{"name": "20_gk_gate", "pos": galecrag.outside_point() + Vector3(0, 0.5, 0), "yaw": galecrag.keep_node.global_rotation.y, "pitch": -0.15},
		{"name": "21_gk_eyes", "pos": galecrag.to_global(Vector3(0, 0.5, -16)), "yaw": 0.0, "pitch": -0.1},
		{"name": "22_gk_court", "pos": galecrag.to_global(Vector3(0, 0.5, -48)), "yaw": 0.0, "pitch": -0.2, "items": ["grapple"]},
		{"name": "23_gk_hookgap", "pos": galecrag.to_global(Vector3(3, 0.5, -80)), "yaw": 0.0, "pitch": -0.1},
		{"name": "24_gk_yank", "pos": galecrag.to_global(Vector3(4, 0.5, -126)), "yaw": 0.3, "pitch": -0.25},
		{"name": "25_gk_nest", "pos": galecrag.to_global(Vector3(0, 0.5, -157)), "yaw": 0.0, "pitch": -0.05},
	] + thornwood.debug_views() + embermaw.debug_views() + _secret_views() + windmere.debug_views() + hoofbeat.debug_views() + monkey_isle.debug_views() + (volley.debug_views() if volley else []) + (veggie_isle.debug_views() if veggie_isle else []) + (beegee_isle.debug_views() if beegee_isle else []) + (zoo_isle.debug_views() if zoo_isle else []) + (battle_isle.debug_views() if battle_isle else []) + (lullaby_isle.debug_views() if lullaby_isle else []) + (pikpik_isle.debug_views() if pikpik_isle else []) + (get_node("Citadel").debug_views() if has_node("Citadel") else []) + _isle_views() + IslesFun.views(self) + (get_node("Orrery").debug_views() if has_node("Orrery") else []) + (north_front.debug_views() if north_front else [])   # dungeon2 agent; northfront agent


## --only=5 : a boat-eye view of each generic small island (landmark geography).
func _isle_views() -> Array:
	var out: Array = []
	var i := 0
	for e in isle_nodes:
		var n: Node3D = e[1]
		var a := 0.9 + i * 1.3
		var off := Vector3(cos(a), 0, sin(a)) * (float(e[2]) + 70.0)
		var look := -off
		out.append({"name": "5%02d_%s" % [i, str(e[0]).to_lower().replace(" ", "_").replace("'", "")], "boat": true, "pos": n.global_position + off, "yaw": atan2(look.x, look.z), "pitch": -0.1})
		if i % 6 == 1 and n.has_meta("pool"):
			var pc: Vector3 = n.to_global(n.get_meta("pool"))
			var inward := (n.global_position - pc) * Vector3(1, 0, 1)
			var sp := pc + inward.normalized() * 5.5 + Vector3(0, 1.5, 0)
			var lk := pc - sp
			out.append({"name": "54_pool_%d" % i, "pos": sp, "yaw": atan2(-lk.x, -lk.z), "pitch": -0.42, "face": atan2(lk.x, lk.z)})
		if n.has_meta("falls") and not out.any(func(v): return str(v["name"]).begins_with("55_")):
			var fl: Array = n.get_meta("falls")
			var lip: Vector3 = n.to_global(fl[0])
			var fdir: Vector3 = fl[1]
			var fp := Vector3(lip.x, 0, lip.z) + fdir * 26.0 + fdir.cross(Vector3.UP) * 6.0
			var fl2 := Vector3(lip.x, 0, lip.z) - fp
			out.append({"name": "55_falls", "boat": true, "pos": fp, "yaw": atan2(fl2.x, fl2.z), "pitch": -0.06})
		if n.has_meta("arch_top") and not out.any(func(v): return str(v["name"]).begins_with("56_")):
			var at: Array = n.get_meta("arch_top")
			var tp: Vector3 = n.to_global(at[0])
			var ad: Vector3 = at[1]
			out.append({"name": "56_arch_top", "pos": tp - ad * 5.0, "yaw": atan2(ad.x, ad.z) + PI * 0.85, "pitch": -0.25, "face": atan2(ad.x, ad.z)})
		if str(e[0]) == "Twin Teeth" or str(e[0]) == "Whale Bones":
			var off2 := Vector3(13.0, 0.0, 9.0)
			out.append({"name": "53_pillar_%d" % i, "pos": n.global_position + off2 + Vector3(0, 2.5, 0), "yaw": atan2(off2.x, off2.z), "pitch": -0.05, "face": atan2(-off2.x, -off2.z)})
		if str(e[0]) == "Mushroom Atoll":
			var nv: Dictionary = out[-1].duplicate()
			nv["name"] = "59_night_mushroom"
			nv["time"] = 22.5
			out.append(nv)
		i += 1
	for k in 3:
		var sl := get_node_or_null("SeaLandmark%d" % k)
		if sl:
			var off := Vector3(cos(k * 2.0), 0, sin(k * 2.0)) * 55.0
			out.append({"name": "58_sea_mark_%d" % k, "boat": true, "pos": sl.global_position + off, "yaw": atan2(-off.x, -off.z), "pitch": -0.06})
	out.append({"name": "58_far_horizon", "boat": true, "pos": Game.cell_center(4, 1) + Vector3(170, 0, 60), "yaw": -PI * 0.5 + 0.25, "pitch": -0.04})
	if Game.main and "home" in Game.main and Game.main.home:
		out.append({"name": "57_0warmup", "pos": Game.main.home.spawn_point(), "yaw": PI, "pitch": -0.25, "time": 22.5})
		for wv in windmere.debug_views():
			if str(wv["name"]).begins_with("08g"):
				var nt: Dictionary = wv.duplicate()
				nt["name"] = "57_night_town"
				nt["time"] = 22.5
				out.append(nt)
		out.append({"name": "57_night_sky", "pos": Game.main.home.spawn_point(), "yaw": PI * 0.6, "pitch": 0.35, "time": 23.0})
		out.append({"name": "57_night_village", "pos": Game.main.home.spawn_point(), "yaw": PI, "pitch": -0.25, "time": 22.5})
	return out


func _secret_views() -> Array:
	var out: Array = []
	for r in get_tree().get_nodes_in_group("interactable"):
		if r is PropsScript.CrackedRock and r.get_parent() != thornwood:
			var f: Vector3 = r.global_position + r.global_basis.z * 6.0
			out.append({"name": "37_secret_" + r.id, "pos": f + Vector3(0, 0.5, 0), "yaw": atan2(r.global_basis.z.x, r.global_basis.z.z), "pitch": -0.15})
	return out

