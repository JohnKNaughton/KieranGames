extends RefCounted
## SUPER SLOP BROS — 8 Handcrafted AAA Visual Masterpiece Stages!
## Each stage pairs a bespoke high-resolution widescreen digital painting
## (loaded once on GPU with smooth 3D camera parallax!) with lightweight living
## atmospheric motion and razor-crisp, easy-to-read sculptural stage decks —
## creating an unforgettable comedic juxtaposition against our blocky fighters!

const STAGE_ART_DIR := "res://assets/slop/stages/"

static var _bg_tex_cache: Dictionary = {}
static var _ell_unit_cache: Dictionary = {}
static var _ledges_cache: Dictionary = {}
static var _frame_cache_key: String = ""
static var _frame_phase: Dictionary = {}
static var _frame_solids: Array = []
static var _frame_plats: Array = []
static var _frame_hazards: Array = []
static var _frame_bounce: Array = []
static var _frame_boost: Array = []
static var _frame_has_solids: bool = false
static var _frame_has_plats: bool = false
static var _frame_has_hazards: bool = false
static var _frame_has_bounce: bool = false
static var _frame_has_boost: bool = false
static var _frame_has_phase: bool = false

const STAGES := [
	{
		"id": "battlefield",
		"name": "Aurelia Sky-Parade",
		"subtitle": "Poké-Floats Balloons • Gale Tornadoes & Sun-Discs",
		"tag": "SKY PARADE",
		"music": "battle",
		"sky_top": Color("152654"),
		"sky_bot": Color("f6c28b"),
		"accent": Color("ffd966"),
		"theme": "battlefield",
		"bg_file": "battlefield.jpg",
		"solids": [
			Rect2(-310.0, 175.0, 620.0, 88.0),    # Grand Central Sky Temple
			Rect2(-645.0, 92.0, 215.0, 62.0),     # West Cloud-Garden Island
			Rect2(430.0, 92.0, 215.0, 62.0),      # East Belfry Watch-Island
		],
		"plats": [
			{"x": -195.0, "y": 42.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 195.0, "y": 42.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -98.0, "w": 195.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -538.0, "y": -32.0, "w": 145.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 538.0, "y": -32.0, "w": 145.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1080.0, -640.0, 2160.0, 1240.0),
		"wind": false,
		"spawns": [
			Vector2(-210.0, 140.0), Vector2(210.0, 140.0), Vector2(-535.0, 56.0), Vector2(535.0, 56.0),
			Vector2(-195.0, 6.0), Vector2(195.0, 6.0), Vector2(0.0, -134.0), Vector2(0.0, 140.0),
		],
	},
	{
		"id": "fd",
		"name": "Astral Warp-Rift",
		"subtitle": "Morphing Star-Bridge • Gravity Wells & Comet Storms",
		"tag": "COSMIC",
		"music": "orchestra",
		"sky_top": Color("050614"),
		"sky_bot": Color("1e1342"),
		"accent": Color("72f2ff"),
		"theme": "space",
		"bg_file": "fd.jpg",
		"solids": [
			Rect2(-460.0, 170.0, 920.0, 84.0),    # Grand Eclipsed Starlight Viaduct
			Rect2(-675.0, 74.0, 145.0, 52.0),     # West Floating Asteroid Outpost
			Rect2(530.0, 74.0, 145.0, 52.0),      # East Floating Asteroid Outpost
		],
		"plats": [
			{"x": -315.0, "y": 32.0, "w": 140.0, "ax": 34.0, "ay": 14.0, "spd": 0.55, "ph": 0.0},
			{"x": 315.0, "y": 32.0, "w": 140.0, "ax": 34.0, "ay": 14.0, "spd": 0.55, "ph": 3.14},
		],
		"blast": Rect2(-1100.0, -640.0, 2200.0, 1240.0),
		"wind": false,
		"spawns": [
			Vector2(-300.0, 136.0), Vector2(300.0, 136.0), Vector2(-600.0, 40.0), Vector2(600.0, 40.0),
			Vector2(-140.0, 136.0), Vector2(140.0, 136.0), Vector2(-315.0, -4.0), Vector2(315.0, -4.0),
		],
	},
	{
		"id": "fountain",
		"name": "Moonlit Sakura Castle",
		"subtitle": "Pagoda Towers • Koi Floats, Cyclones & Geysers",
		"tag": "CASTLE",
		"music": "fountain",
		"sky_top": Color("0b1030"),
		"sky_bot": Color("5e3e86"),
		"accent": Color("9af6ff"),
		"theme": "fountain",
		"bg_file": "fountain.jpg",
		"solids": [
			Rect2(-415.0, 174.0, 830.0, 88.0),    # Mirror-Lake Shrine Courtyard
			Rect2(-675.0, 52.0, 195.0, 130.0),    # West Pagoda Keep (wall-techable!)
			Rect2(480.0, 102.0, 195.0, 92.0),     # East Moon-Bridge Pavilion
		],
		"plats": [
			{"x": -220.0, "y": 64.0, "w": 155.0, "ax": 0.0, "ay": 64.0, "spd": 0.56, "ph": 0.0},
			{"x": 220.0, "y": 64.0, "w": 155.0, "ax": 0.0, "ay": 64.0, "spd": 0.48, "ph": 2.4},
			{"x": 0.0, "y": -98.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -578.0, "y": -78.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 578.0, "y": -18.0, "w": 155.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1100.0, -640.0, 2200.0, 1240.0),
		"wind": false,
		"spawns": [
			Vector2(-240.0, 140.0), Vector2(240.0, 140.0), Vector2(-575.0, 18.0), Vector2(575.0, 68.0),
			Vector2(0.0, -134.0), Vector2(-575.0, -112.0), Vector2(110.0, 140.0), Vector2(-110.0, 140.0),
		],
	},
	{
		"id": "goober",
		"name": "Goober Armada Bay",
		"subtitle": "Sky-Whale Float • Kraken Tentacles & Biplane Blitz",
		"tag": "GOOBER-VERSE",
		"music": "tropical",
		"sky_top": Color("1a68c4"),
		"sky_bot": Color("b8eeff"),
		"accent": Color("ffd458"),
		"theme": "goober",
		"bg_file": "goober.jpg",
		"solids": [
			Rect2(-380.0, 174.0, 760.0, 96.0),    # Gullhaven Grand Timber Pier
			Rect2(-715.0, 64.0, 220.0, 128.0),    # West Lighthouse Crag
			Rect2(495.0, 114.0, 220.0, 98.0),     # East Tiki Party Islet
		],
		"plats": [
			{"x": -225.0, "y": 40.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 225.0, "y": 40.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -98.0, "w": 185.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -605.0, "y": -64.0, "w": 155.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 605.0, "y": -10.0, "w": 155.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1140.0, -660.0, 2280.0, 1280.0),
		"wind": true,
		"spawns": [
			Vector2(-240.0, 140.0), Vector2(240.0, 140.0), Vector2(-605.0, 30.0), Vector2(605.0, 80.0),
			Vector2(-225.0, 4.0), Vector2(225.0, 4.0), Vector2(0.0, -134.0), Vector2(0.0, 140.0),
		],
	},
	{
		"id": "stadium",
		"name": "Grand Prix Mega-Dome",
		"subtitle": "4 Wild Biomes • Go-Karts, Snowballs & Lava Pillars",
		"tag": "TRANSFORMING",
		"music": "rainbow",
		"sky_top": Color("0b152a"),
		"sky_bot": Color("305482"),
		"accent": Color("7eff52"),
		"theme": "stadium",
		"bg_file": "stadium.jpg",
		"solids": [
			Rect2(-530.0, 174.0, 1060.0, 90.0),   # Massive 1060px Transforming Colosseum Floor!
		],
		"plats": [
			{"x": -305.0, "y": 46.0, "w": 195.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 305.0, "y": 46.0, "w": 195.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -78.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1080.0, -630.0, 2160.0, 1220.0),
		"wind": false,
		"spawns": [
			Vector2(-380.0, 140.0), Vector2(380.0, 140.0), Vector2(-305.0, 10.0), Vector2(305.0, 10.0),
			Vector2(-150.0, 140.0), Vector2(150.0, 140.0), Vector2(0.0, -114.0), Vector2(0.0, 140.0),
		],
	},
	{
		"id": "shard_spire",
		"name": "Shattered Mask Fortress",
		"subtitle": "Castle Siege • Pendulum Axe, Trebuchets & Bolts",
		"tag": "FORTRESS",
		"music": "epic",
		"sky_top": Color("0a0716"),
		"sky_bot": Color("4c243e"),
		"accent": Color("ff923c"),
		"theme": "shard",
		"bg_file": "shard_spire.jpg",
		"solids": [
			Rect2(-415.0, 176.0, 830.0, 92.0),    # Castle Courtyard Rampart
			Rect2(-700.0, 44.0, 215.0, 144.0),    # West Battlement Tower (Hyrule Castle wall!)
			Rect2(485.0, 92.0, 215.0, 112.0),     # East Belfry Crypt Bastion
		],
		"plats": [
			{"x": -220.0, "y": 42.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 220.0, "y": 42.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -108.0, "w": 185.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -592.0, "y": -82.0, "w": 160.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 592.0, "y": -32.0, "w": 160.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1120.0, -650.0, 2240.0, 1260.0),
		"wind": false,
		"spawns": [
			Vector2(-250.0, 140.0), Vector2(250.0, 140.0), Vector2(-590.0, 10.0), Vector2(590.0, 56.0),
			Vector2(-220.0, 6.0), Vector2(220.0, 6.0), Vector2(0.0, -144.0), Vector2(0.0, 140.0),
		],
	},
	{
		"id": "cantina",
		"name": "Twin-Suns Spaceport",
		"subtitle": "Podracer Blitz • Blaster Strafes & Thermal Bombs",
		"tag": "SPACEPORT",
		"music": "cantina",
		"sky_top": Color("1c1638"),
		"sky_bot": Color("f6a256"),
		"accent": Color("ffb24c"),
		"theme": "cantina",
		"bg_file": "cantina.jpg",
		"solids": [
			Rect2(-435.0, 175.0, 870.0, 92.0),    # Spaceport Docking Bay Deck
			Rect2(-710.0, 66.0, 205.0, 122.0),    # West Cantina Sandstone Roof
			Rect2(505.0, 96.0, 205.0, 108.0),     # East Moisture-Vaporator Mesa
		],
		"plats": [
			{"x": -230.0, "y": 32.0, "w": 185.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 230.0, "y": 32.0, "w": 185.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -608.0, "y": -56.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 608.0, "y": -24.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1140.0, -640.0, 2280.0, 1250.0),
		"wind": false,
		"spawns": [
			Vector2(-270.0, 140.0), Vector2(270.0, 140.0), Vector2(-605.0, 30.0), Vector2(605.0, 60.0),
			Vector2(-230.0, -4.0), Vector2(230.0, -4.0), Vector2(-110.0, 140.0), Vector2(110.0, 140.0),
		],
	},
	{
		"id": "temple",
		"name": "Hyrule-Style Sunken Acropolis",
		"subtitle": "Giant Temple • Fight-Club Cave, Boulders & Warps",
		"tag": "MEGA TEMPLE",
		"music": "chiptune",
		"sky_top": Color("19427c"),
		"sky_bot": Color("cfe6f8"),
		"accent": Color("ffe472"),
		"theme": "temple",
		"bg_file": "temple.jpg",
		"solids": [
			Rect2(-565.0, 62.0, 1130.0, 66.0),    # Colossal Upper Grand Acropolis Bridge!
			Rect2(-315.0, 278.0, 630.0, 78.0),    # Deep Lantern-Lit Fight-Club Undercroft!
			Rect2(-835.0, -46.0, 215.0, 120.0),   # West Sky-Watchtower Sanctuary!
			Rect2(620.0, 132.0, 215.0, 96.0),     # East Broken Aqueduct Island!
		],
		"plats": [
			{"x": -380.0, "y": -72.0, "w": 180.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 380.0, "y": -72.0, "w": 180.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -162.0, "w": 215.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -365.0, "y": 192.0, "w": 145.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 365.0, "y": 192.0, "w": 145.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -725.0, "y": -164.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 725.0, "y": 4.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1320.0, -720.0, 2640.0, 1420.0),
		"wind": false,
		"spawns": [
			Vector2(-410.0, 26.0), Vector2(410.0, 26.0), Vector2(-150.0, 242.0), Vector2(150.0, 242.0),
			Vector2(-725.0, -82.0), Vector2(725.0, 96.0), Vector2(0.0, -198.0), Vector2(0.0, 242.0),
		],
	},
]


static func count() -> int:
	return STAGES.size()


static func get_stage(idx: int) -> Dictionary:
	return STAGES[posmod(idx, STAGES.size())]


static func clear_cache() -> void:
	_bg_tex_cache.clear()
	_ledges_cache.clear()
	_frame_cache_key = ""
	_frame_has_phase = false
	_frame_has_solids = false
	_frame_has_plats = false
	_frame_has_hazards = false
	_frame_has_bounce = false
	_frame_has_boost = false


static func _sync_frame_cache(sid: String, t: float, hazards_on: bool) -> void:
	var k := "%s|%.5f|%d" % [sid, t, 1 if hazards_on else 0]
	if k != _frame_cache_key:
		_frame_cache_key = k
		_frame_has_phase = false
		_frame_has_solids = false
		_frame_has_plats = false
		_frame_has_hazards = false
		_frame_has_bounce = false
		_frame_has_boost = false


static func load_bg_texture(stage: Dictionary) -> Texture2D:
	var fname: String = str(stage.get("bg_file", ""))
	if fname == "":
		return null
	if _bg_tex_cache.has(fname):
		return _bg_tex_cache[fname] as Texture2D
	var full: String = STAGE_ART_DIR + fname
	var tex: Texture2D = null
	if FileAccess.file_exists(full):
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(full)
		if not bytes.is_empty():
			var img := Image.new()
			var err := img.load_jpg_from_buffer(bytes)
			if err != OK:
				err = img.load_png_from_buffer(bytes)
			if err == OK:
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(full):
		tex = load(full) as Texture2D
	_bg_tex_cache[fname] = tex
	return tex


static func platform_rect(pl: Dictionary, t: float, hazards_on: bool = true) -> Rect2:
	var tt := t if hazards_on else 0.0
	var px: float = float(pl["x"]) + (sin(tt * float(pl["spd"]) + float(pl["ph"])) * float(pl["ax"]) if hazards_on else 0.0)
	var py: float = float(pl["y"]) + (cos(tt * float(pl["spd"]) + float(pl["ph"])) * float(pl["ay"]) if hazards_on else 0.0)
	var w: float = float(pl["w"])
	return Rect2(px - w * 0.5, py, w, 15.0)


## Every one of the 8 stages constantly transforms through 3-4 distinct thematic phases!
static func stage_phase(stage: Dictionary, t: float, hazards_on: bool = true) -> Dictionary:
	var sid: String = str(stage.get("id", ""))
	_sync_frame_cache(sid, t, hazards_on)
	if _frame_has_phase:
		return _frame_phase
	if not hazards_on:
		_frame_phase = {"id": "tourney", "name": "TOURNEY PURE", "next": "TOURNEY PURE", "rem": 99.0, "col": Color("7effb2"), "index": 0}
		_frame_has_phase = true
		return _frame_phase
	var dur := 16.0 if sid == "stadium" else 13.5
	var defs: Array = []
	match sid:
		"battlefield":
			defs = [
				{"id": "parade", "name": "POKÉ-FLOATS PARADE!", "col": Color("ffe466")},
				{"id": "tempest", "name": "GALE TORNADOES!", "col": Color("72ffbc")},
				{"id": "sunfire", "name": "SUNFIRE FESTIVAL!", "col": Color("ff9248")},
			]
		"fd":
			defs = [
				{"id": "bifrost", "name": "BIFROST OVERDRIVE", "col": Color("72f2ff")},
				{"id": "asteroids", "name": "METEOR BELT!", "col": Color("ffaa48")},
				{"id": "singularity", "name": "BLACK HOLE WELL!", "col": Color("c87aff")},
				{"id": "eclipse", "name": "SUPERNOVA LASERS!", "col": Color("ff5872")},
			]
		"fountain":
			defs = [
				{"id": "geyser", "name": "CRYSTAL GEYSER TIDE", "col": Color("82f4ff")},
				{"id": "lanterns", "name": "KOI LANTERN PARADE", "col": Color("ffbe68")},
				{"id": "blossom", "name": "SAKURA CYCLONE!", "col": Color("ff98d4")},
			]
		"goober":
			defs = [
				{"id": "dogfight", "name": "BIPLANE DOGFIGHT!", "col": Color("ff6e54")},
				{"id": "kraken", "name": "KRAKEN RISING!", "col": Color("c47aff")},
				{"id": "skywhale", "name": "SKY WHALE & TIDAL SURGE", "col": Color("68e8ff")},
			]
		"stadium":
			defs = [
				{"id": "neutral", "name": "GRAND PRIX CIRCUIT", "col": Color("7eff52")},
				{"id": "ice", "name": "ICE GLACIER", "col": Color("7ef0ff")},
				{"id": "volcano", "name": "VOLCANO CALDERA", "col": Color("ff6e36")},
				{"id": "sky", "name": "SKY TURBO CIRCUIT", "col": Color("86ffe0")},
			]
		"shard_spire":
			defs = [
				{"id": "pendulum", "name": "PENDULUM SIEGE!", "col": Color("ff923c")},
				{"id": "trebuchet", "name": "BEACON TREBUCHETS!", "col": Color("ff5238")},
				{"id": "phantom", "name": "PHANTOM STORM!", "col": Color("c682ff")},
			]
		"cantina":
			defs = [
				{"id": "strafe", "name": "STARFIGHTER STRAFE!", "col": Color("ff5454")},
				{"id": "podracer", "name": "PODRACER BLITZ!", "col": Color("ffd448")},
				{"id": "sandstorm", "name": "DETONATOR SANDSTORM!", "col": Color("ff9c44")},
			]
		"temple":
			defs = [
				{"id": "guardian", "name": "BOULDER GAUNTLET!", "col": Color("ffe472")},
				{"id": "aether", "name": "AETHERIAL GRAVITY!", "col": Color("72f2ff")},
				{"id": "relics", "name": "SANCTUARY RELIC STORM!", "col": Color("ffaa58")},
			]
		_:
			defs = [{"id": "normal", "name": "BATTLE", "col": Color("ffe466")}]
	var idx: int = int(floorf(t / dur)) % defs.size()
	var nxt: int = (idx + 1) % defs.size()
	var rem: float = dur - fmod(t, dur)
	var cur: Dictionary = defs[idx]
	var nx: Dictionary = defs[nxt]
	_frame_phase = {
		"id": str(cur["id"]),
		"name": str(cur["name"]),
		"next": str(nx["name"]),
		"rem": rem,
		"col": cur["col"],
		"index": idx,
		"dur": dur,
		"elapsed": fmod(t, dur),
	}
	_frame_has_phase = true
	return _frame_phase


static func all_solids(stage: Dictionary, t: float, hazards_on: bool = true) -> Array:
	var sid: String = str(stage.get("id", ""))
	_sync_frame_cache(sid, t, hazards_on)
	if _frame_has_solids:
		return _frame_solids
	var out: Array = []
	var base: Array = stage["solids"]
	for s in base:
		out.append(s)
	if not hazards_on:
		_frame_solids = out
		_frame_has_solids = true
		return out
	if sid == "stadium":
		var sm := stadium_mode(stage, t, true)
		if sm == "volcano":
			var cyc := fmod(t, 16.0)
			var rise := clampf(cyc / 1.4, 0.0, 1.0) * clampf((16.0 - cyc) / 1.1, 0.0, 1.0)
			var ph := 124.0 * rise
			if ph > 14.0:
				var main_r: Rect2 = base[0]
				out.append(Rect2(-245.0, main_r.position.y - ph, 58.0, ph + 6.0))
				out.append(Rect2(187.0, main_r.position.y - ph, 58.0, ph + 6.0))
	elif sid == "shard_spire":
		var sph := stage_phase(stage, t, true)
		if str(sph["id"]) == "phantom":
			var el: float = float(sph["elapsed"])
			var dur: float = float(sph["dur"])
			var rise := clampf(el / 1.2, 0.0, 1.0) * clampf((dur - el) / 1.0, 0.0, 1.0)
			var wh := 94.0 * rise
			if wh > 14.0:
				var mr: Rect2 = base[0]
				out.append(Rect2(-34.0, mr.position.y - wh, 68.0, wh + 6.0))
	_frame_solids = out
	_frame_has_solids = true
	return out


static func all_platforms(stage: Dictionary, t: float, hazards_on: bool = true) -> Array:
	var sid: String = str(stage.get("id", ""))
	_sync_frame_cache(sid, t, hazards_on)
	if _frame_has_plats:
		return _frame_plats
	var out: Array = []
	var plats: Array = stage["plats"]
	var tt := t if hazards_on else 0.0
	for pl in plats:
		var spd: float = float(pl["spd"])
		var ph: float = float(pl["ph"])
		var ax: float = float(pl["ax"])
		var ay: float = float(pl["ay"])
		var is_dyn: bool = (absf(ax) > 0.01 or absf(ay) > 0.01)
		var vx: float = (cos(tt * spd + ph) * ax * spd) if (hazards_on and is_dyn) else 0.0
		var vy: float = (-sin(tt * spd + ph) * ay * spd) if (hazards_on and is_dyn) else 0.0
		out.append({"rect": platform_rect(pl, t, hazards_on), "vel": Vector2(vx, vy), "kind": "std", "moving": is_dyn})
	if not hazards_on:
		_frame_plats = out
		_frame_has_plats = true
		return out
	var ph_d := stage_phase(stage, t, true)
	var ph_id: String = str(ph_d["id"])
	match sid:
		"battlefield":
			# Golden Sky-Gondola Ferry cruising under/beside the main temple!
			var gx := sin(t * 0.48) * 440.0
			var gvx := cos(t * 0.48) * 440.0 * 0.48
			var gy := 246.0 + sin(t * 1.6) * 8.0
			var gvy := cos(t * 1.6) * 8.0 * 1.6
			out.append({"rect": Rect2(gx - 72.0, gy, 144.0, 16.0), "vel": Vector2(gvx, gvy), "kind": "gondola"})
			# POKÉ-FLOATS GIANT RIDEABLE PARADE BALLOONS cruising continuously across the sprawling sky!!
			var span_p := 1960.0
			var duck_x := -980.0 + fmod(t * 78.0, span_p)
			var duck_y := -185.0 + sin(t * 1.35) * 34.0
			out.append({"rect": Rect2(duck_x - 84.0, duck_y, 168.0, 16.0), "vel": Vector2(78.0, cos(t * 1.35) * 34.0 * 1.35), "kind": "float_duck"})
			var nar_x := 980.0 - fmod(t * 68.0 + 620.0, span_p)
			var nar_y := -42.0 + sin(t * 1.15 + 1.8) * 36.0
			out.append({"rect": Rect2(nar_x - 90.0, nar_y, 180.0, 16.0), "vel": Vector2(-68.0, cos(t * 1.15 + 1.8) * 36.0 * 1.15), "kind": "float_narwhal"})
			if ph_id == "parade":
				var cr_x := -980.0 + fmod(t * 92.0 + 1120.0, span_p)
				var cr_y := 112.0 + sin(t * 1.6 + 0.9) * 26.0
				out.append({"rect": Rect2(cr_x - 80.0, cr_y, 160.0, 16.0), "vel": Vector2(92.0, cos(t * 1.6 + 0.9) * 26.0 * 1.6), "kind": "float_crown"})
		"fd":
			# Morphing Rainbow Bifrost Sky-Bridges & Orbiting Warp Discs!
			if ph_id == "bifrost" or ph_id == "eclipse":
				var by := -58.0 + sin(t * 1.6) * 24.0
				var bvy := cos(t * 1.6) * 24.0 * 1.6
				out.append({"rect": Rect2(-265.0, by, 175.0, 15.0), "vel": Vector2(0.0, bvy), "kind": "bifrost"})
				out.append({"rect": Rect2(90.0, by, 175.0, 15.0), "vel": Vector2(0.0, bvy), "kind": "bifrost"})
				out.append({"rect": Rect2(-85.0, -172.0 - sin(t * 1.2) * 18.0, 170.0, 15.0), "vel": Vector2(0.0, -cos(t * 1.2) * 18.0 * 1.2), "kind": "bifrost"})
			else:
				var ox := sin(t * 0.72) * 370.0
				var ovx := cos(t * 0.72) * 370.0 * 0.72
				out.append({"rect": Rect2(ox - 78.0, -96.0, 156.0, 15.0), "vel": Vector2(ovx, 0.0), "kind": "bifrost"})
				out.append({"rect": Rect2(-ox - 78.0, 22.0, 156.0, 15.0), "vel": Vector2(-ovx, 0.0), "kind": "bifrost"})
		"fountain":
			# Glowing Floating Spirit Koi Lantern Floats swimming across the Sakura rooftops!
			var kspan := 1880.0
			var k1x := -940.0 + fmod(t * 74.0, kspan)
			var k1y := -176.0 + sin(t * 1.8) * 26.0
			out.append({"rect": Rect2(k1x - 76.0, k1y, 152.0, 16.0), "vel": Vector2(74.0, cos(t * 1.8) * 26.0 * 1.8), "kind": "float_koi"})
			if ph_id == "lanterns":
				var k2x := 940.0 - fmod(t * 82.0 + 780.0, kspan)
				var k2y := -48.0 + sin(t * 1.5 + 1.2) * 32.0
				out.append({"rect": Rect2(k2x - 76.0, k2y, 152.0, 16.0), "vel": Vector2(-82.0, cos(t * 1.5 + 1.2) * 32.0 * 1.5), "kind": "float_koi"})
		"goober":
			# Captain Barnaby's Sailboat Ferry cruising the bay!
			var bx := sin(t * 0.38 + 0.7) * 535.0
			var bvx := cos(t * 0.38 + 0.7) * 535.0 * 0.38
			var by := 248.0 + sin(t * 2.4) * 7.0
			var bvy := cos(t * 2.4) * 7.0 * 2.4
			out.append({"rect": Rect2(bx - 76.0, by, 152.0, 16.0), "vel": Vector2(bvx, bvy), "kind": "boat"})
			# COLOSSAL RIDEABLE SKY-WHALE FLOAT gliding overhead across Goober Armada Bay!
			var w_spd := 88.0 if ph_id == "skywhale" else 52.0
			var wx := -1080.0 + fmod(t * w_spd + 350.0, 2160.0)
			var wy := -196.0 + sin(t * 1.1) * 28.0
			out.append({"rect": Rect2(wx - 118.0, wy, 236.0, 16.0), "vel": Vector2(w_spd, cos(t * 1.1) * 28.0 * 1.1), "kind": "float_whale"})
		"stadium":
			var sm := stadium_mode(stage, t, true)
			if sm == "ice":
				out.append({"rect": Rect2(-120.0, -135.0, 240.0, 15.0), "vel": Vector2.ZERO, "kind": "ice_plat"})
				var ix := sin(t * 0.85) * 280.0
				var ivx := cos(t * 0.85) * 280.0 * 0.85
				out.append({"rect": Rect2(ix - 68.0, -210.0, 136.0, 14.0), "vel": Vector2(ivx, 0.0), "kind": "ice_plat"})
			elif sm == "sky":
				var cy1 := -58.0 + sin(t * 1.25) * 64.0
				var cvy1 := cos(t * 1.25) * 64.0 * 1.25
				var cy2 := -58.0 + sin(t * 1.25 + PI) * 64.0
				var cvy2 := cos(t * 1.25 + PI) * 64.0 * 1.25
				out.append({"rect": Rect2(-248.0, cy1, 156.0, 15.0), "vel": Vector2(0.0, cvy1), "kind": "cloud"})
				out.append({"rect": Rect2(92.0, cy2, 156.0, 15.0), "vel": Vector2(0.0, cvy2), "kind": "cloud"})
			elif sm == "neutral":
				# Floating Broadcast Hover-Cam Platform cruising over center court!
				var hx := sin(t * 0.65) * 320.0
				var hvx := cos(t * 0.65) * 320.0 * 0.65
				out.append({"rect": Rect2(hx - 68.0, -175.0, 136.0, 15.0), "vel": Vector2(hvx, 0.0), "kind": "skiff"})
		"shard_spire":
			# Sliding Gothic Gargoyle Stone Platforms bridging the Fortress Battlements!
			var gx1 := -360.0 + sin(t * 0.72) * 125.0
			var gvx1 := cos(t * 0.72) * 125.0 * 0.72
			var gx2 := 360.0 + sin(t * 0.72 + PI) * 125.0
			var gvx2 := cos(t * 0.72 + PI) * 125.0 * 0.72
			out.append({"rect": Rect2(gx1 - 66.0, -44.0, 132.0, 16.0), "vel": Vector2(gvx1, 0.0), "kind": "gargoyle"})
			out.append({"rect": Rect2(gx2 - 66.0, -44.0, 132.0, 16.0), "vel": Vector2(gvx2, 0.0), "kind": "gargoyle"})
		"cantina":
			# Twin Cantina Hover-Skiffs + Cruising Imperial Cargo Shuttle Float!
			var sx1 := -210.0 + sin(t * 0.76) * 135.0
			var svx1 := cos(t * 0.76) * 135.0 * 0.76
			var sx2 := 210.0 + sin(t * 0.76 + PI) * 135.0
			var svx2 := cos(t * 0.76 + PI) * 135.0 * 0.76
			out.append({"rect": Rect2(sx1 - 68.0, -104.0, 136.0, 16.0), "vel": Vector2(svx1, 0.0), "kind": "skiff"})
			out.append({"rect": Rect2(sx2 - 68.0, -104.0, 136.0, 16.0), "vel": Vector2(svx2, 0.0), "kind": "skiff"})
			var sh_x := 1020.0 - fmod(t * 84.0, 2040.0)
			var sh_y := -205.0 + sin(t * 1.4) * 18.0
			out.append({"rect": Rect2(sh_x - 94.0, sh_y, 188.0, 16.0), "vel": Vector2(-84.0, cos(t * 1.4) * 18.0 * 1.4), "kind": "shuttle"})
		"temple":
			# Twin Ancient Temple Elevators + Floating Golden Aether Rune Obelisk!
			var ey1 := 125.0 + cos(t * 0.65) * 120.0
			var evy1 := -sin(t * 0.65) * 120.0 * 0.65
			var ey2 := 125.0 + cos(t * 0.65 + PI) * 120.0
			var evy2 := -sin(t * 0.65 + PI) * 120.0 * 0.65
			out.append({"rect": Rect2(-525.0, ey1, 114.0, 16.0), "vel": Vector2(0.0, evy1), "kind": "elevator"})
			out.append({"rect": Rect2(411.0, ey2, 114.0, 16.0), "vel": Vector2(0.0, evy2), "kind": "elevator"})
			var rx_t := sin(t * 0.52) * 460.0
			var rvx_t := cos(t * 0.52) * 460.0 * 0.52
			out.append({"rect": Rect2(rx_t - 76.0, -242.0, 152.0, 16.0), "vel": Vector2(rvx_t, 0.0), "kind": "rune_plat"})
	_frame_plats = out
	_frame_has_plats = true
	return out


static func ledges_for(stage: Dictionary) -> Array:
	var sid: String = str(stage.get("id", ""))
	if _ledges_cache.has(sid):
		return _ledges_cache[sid] as Array
	var out: Array = []
	var solids: Array = stage["solids"]
	for s in solids:
		var r: Rect2 = s
		out.append({"pos": Vector2(r.position.x, r.position.y), "side": -1.0})
		out.append({"pos": Vector2(r.end.x, r.position.y), "side": 1.0})
	_ledges_cache[sid] = out
	return out


static func bounce_pads(stage: Dictionary, t: float, hazards_on: bool = true) -> Array:
	if not hazards_on:
		return []
	var sid: String = str(stage.get("id", ""))
	_sync_frame_cache(sid, t, hazards_on)
	if _frame_has_bounce:
		return _frame_bounce
	var ph_id: String = str(stage_phase(stage, t, true)["id"])
	var res: Array = []
	match sid:
		"battlefield":
			res = [
				{"rect": Rect2(-582.0, 82.0, 88.0, 14.0), "vy": -760.0, "col": Color("ffd966"), "label": "SPRING"},
				{"rect": Rect2(494.0, 82.0, 88.0, 14.0), "vy": -760.0, "col": Color("ffd966"), "label": "SPRING"},
			]
		"goober":
			res = [
				{"rect": Rect2(-650.0, 54.0, 92.0, 14.0), "vy": -780.0, "col": Color("ff6e54"), "label": "UMBRELLA"},
				{"rect": Rect2(560.0, 104.0, 92.0, 14.0), "vy": -780.0, "col": Color("4ce8ff"), "label": "UMBRELLA"},
			]
		"cantina":
			res = [
				{"rect": Rect2(-652.0, 56.0, 88.0, 14.0), "vy": -760.0, "col": Color("ffb24c"), "label": "AWNING"},
			]
		"stadium":
			if ph_id == "sky":
				res = [
					{"rect": Rect2(-44.0, 164.0, 88.0, 14.0), "vy": -820.0, "col": Color("86ffe0"), "label": "HYPER"},
				]
		"temple":
			if ph_id == "aether":
				res = [
					{"rect": Rect2(-220.0, 268.0, 84.0, 14.0), "vy": -820.0, "col": Color("72f2ff"), "label": "AETHER"},
					{"rect": Rect2(136.0, 268.0, 84.0, 14.0), "vy": -820.0, "col": Color("72f2ff"), "label": "AETHER"},
				]
	_frame_bounce = res
	_frame_has_bounce = true
	return res


static func gravity_scale(stage: Dictionary, t: float, hazards_on: bool = true) -> float:
	if not hazards_on:
		return 1.0
	var sid: String = str(stage.get("id", ""))
	var ph_id: String = str(stage_phase(stage, t, true)["id"])
	if sid == "stadium" and ph_id == "sky":
		return 0.72
	if sid == "fd" and ph_id == "bifrost":
		return 0.76
	if sid == "temple" and ph_id == "aether":
		return 0.74
	return 1.0


static func friction_scale(stage: Dictionary, t: float, hazards_on: bool = true) -> float:
	if not hazards_on:
		return 1.0
	if stadium_mode(stage, t, true) == "ice":
		return 0.26
	return 1.0


static func wind_force(stage: Dictionary, t: float, hazards_on: bool = true) -> float:
	if not hazards_on:
		return 0.0
	var sid: String = str(stage.get("id", ""))
	var ph_id: String = str(stage_phase(stage, t, true)["id"])
	if sid == "goober":
		var base_w := 190.0 if ph_id == "skywhale" else 135.0
		var cyc := sin(t * 0.45)
		if absf(cyc) < 0.55:
			return 0.0
		return signf(cyc) * base_w * ((absf(cyc) - 0.55) / 0.45)
	elif sid == "cantina" and ph_id == "sandstorm":
		return signf(sin(t * 0.42)) * 185.0
	elif sid == "fountain" and ph_id == "blossom":
		return sin(t * 0.75) * 145.0
	elif sid == "battlefield" and ph_id == "tempest":
		return sin(t * 0.68) * 155.0
	elif sid == "stadium" and stadium_mode(stage, t, true) == "ice":
		var cyc3 := sin(t * 0.55)
		if absf(cyc3) < 0.55:
			return 0.0
		return signf(cyc3) * 95.0 * ((absf(cyc3) - 0.55) / 0.45)
	return 0.0


static func updraft_force(stage: Dictionary, pos: Vector2, t: float, hazards_on: bool = true) -> float:
	if not hazards_on:
		return 0.0
	var sid: String = str(stage.get("id", ""))
	var ph_id: String = str(stage_phase(stage, t, true)["id"])
	if sid == "stadium" and ph_id == "volcano":
		if absf(pos.x) < 135.0 and pos.y > -85.0 and pos.y < 190.0:
			return -1020.0
	elif sid == "fountain":
		var fcyc := fmod(t, 11.0)
		if (ph_id == "geyser" or (fcyc >= 6.8 and fcyc <= 9.6)) and absf(pos.x) < 58.0 and pos.y > -200.0 and pos.y < 185.0:
			return -1360.0
	elif sid == "goober":
		var bpx := -940.0 + fmod(t * 240.0, 1920.0)
		if absf(pos.x - bpx) < 105.0 and pos.y > -290.0 and pos.y < -70.0:
			return -780.0
	elif sid == "temple" and ph_id == "aether":
		if absf(pos.x) < 310.0 and pos.y > 140.0 and pos.y < 290.0:
			return -520.0
	return 0.0


static func boost_pads(stage: Dictionary, t: float, hazards_on: bool = true) -> Array:
	if not hazards_on:
		return []
	if str(stage.get("id", "")) == "stadium" and stadium_mode(stage, t, true) == "sky":
		var main_r: Rect2 = stage["solids"][0]
		return [
			{"rect": Rect2(-385.0, main_r.position.y - 10.0, 124.0, 14.0), "dir": 1.0},
			{"rect": Rect2(261.0, main_r.position.y - 10.0, 124.0, 14.0), "dir": -1.0},
		]
	return []


static func warp_pads(stage: Dictionary, hazards_on: bool = true) -> Array:
	if not hazards_on or str(stage.get("id", "")) != "temple":
		return []
	return [
		{"pos": Vector2(0.0, 278.0), "dest": Vector2(0.0, 24.0), "label": "UP"},
		{"pos": Vector2(0.0, 62.0), "dest": Vector2(0.0, 240.0), "label": "VAULT"},
	]


static func sky_ring(stage: Dictionary, t: float, hazards_on: bool = true) -> Dictionary:
	if not hazards_on or str(stage.get("id", "")) != "battlefield":
		return {}
	return {
		"pos": Vector2(sin(t * 0.46) * 320.0, -172.0 + sin(t * 1.45) * 28.0),
		"rad": 30.0,
	}


static func stadium_mode(stage: Dictionary, t: float, hazards_on: bool = true) -> String:
	if not hazards_on or str(stage.get("id", "")) != "stadium":
		return "neutral"
	var modes := ["neutral", "ice", "volcano", "sky"]
	return str(modes[int(floorf(t / 16.0)) % modes.size()])


static func stadium_transition_info(stage: Dictionary, t: float, hazards_on: bool = true) -> Dictionary:
	if not hazards_on or str(stage.get("id", "")) != "stadium":
		return {"mode": "neutral", "next": "neutral", "rem": 99.0}
	var modes := ["neutral", "ice", "volcano", "sky"]
	var idx := int(floorf(t / 16.0)) % modes.size()
	var nxt := (idx + 1) % modes.size()
	var rem := 16.0 - fmod(t, 16.0)
	return {"mode": str(modes[idx]), "next": str(modes[nxt]), "rem": rem}


static func stage_hazards(stage: Dictionary, t: float, hazards_on: bool = true) -> Array:
	if not hazards_on:
		return []
	var sid: String = str(stage.get("id", ""))
	_sync_frame_cache(sid, t, hazards_on)
	if _frame_has_hazards:
		return _frame_hazards
	var out: Array = []
	var main_r: Rect2 = stage["solids"][0]
	var floor_y := main_r.position.y
	var ph_d := stage_phase(stage, t, true)
	var ph_id: String = str(ph_d["id"])
	match sid:
		"battlefield":
			if ph_id == "sunfire":
				var cyc_s := fmod(t, 7.0)
				var sx := (-260.0 if int(floorf(t / 7.0)) % 2 == 0 else 260.0)
				if cyc_s >= 3.2 and cyc_s < 4.8:
					out.append({"kind": "beacon_flare", "phase": "warn", "pos": Vector2(sx, floor_y - 38.0), "rad": 62.0, "prog": (cyc_s - 3.2) / 1.6, "dir": -signf(sx)})
				elif cyc_s >= 4.8 and cyc_s < 5.6:
					out.append({"kind": "beacon_flare", "phase": "active", "pos": Vector2(sx, floor_y - 38.0), "rad": 70.0, "prog": (cyc_s - 4.8) / 0.8, "dir": -signf(sx), "dmg": 13.0, "bkb": 235.0, "kbg": 1.12, "ang": 62.0})
		"fd":
			# Telegraphed Astral Comet Strikes + Black Hole Gravity Well + Supernova Orbital Laser!
			var cyc := fmod(t, 12.0)
			var side := -1.0 if int(floorf(t / 12.0)) % 2 == 0 else 1.0
			var tx := side * 295.0
			if cyc >= 7.8 and cyc < 9.5:
				out.append({"kind": "comet", "phase": "warn", "pos": Vector2(tx, floor_y), "rad": 64.0, "prog": (cyc - 7.8) / 1.7, "dir": -side})
			elif cyc >= 9.5 and cyc < 10.3:
				out.append({"kind": "comet", "phase": "active", "pos": Vector2(tx, floor_y - 16.0), "rad": 80.0, "prog": (cyc - 9.5) / 0.8, "dir": -side, "dmg": 15.0, "bkb": 250.0, "kbg": 1.18, "ang": 62.0})
			if ph_id == "singularity":
				out.append({"kind": "black_hole_well", "phase": "active", "pos": Vector2(sin(t * 0.7) * 140.0, -78.0 + cos(t * 0.9) * 28.0), "rad": 240.0, "prog": 0.5, "dir": 0.0})
			elif ph_id == "eclipse":
				var ecyc := fmod(t, 6.5)
				var ly := 68.0 if int(floorf(t / 6.5)) % 2 == 0 else -42.0
				if ecyc >= 2.2 and ecyc < 4.0:
					out.append({"kind": "orbital_beam", "phase": "warn", "pos": Vector2(0.0, ly), "rad": 28.0, "prog": (ecyc - 2.2) / 1.8, "dir": 1.0})
				elif ecyc >= 4.0 and ecyc < 5.0:
					out.append({"kind": "orbital_beam", "phase": "active", "pos": Vector2(0.0, ly), "rad": 34.0, "prog": (ecyc - 4.0) / 1.0, "dir": 1.0, "dmg": 14.0, "bkb": 255.0, "kbg": 1.18, "ang": 48.0})
		"fountain":
			var fcyc := fmod(t, 11.0)
			if ph_id == "geyser" or (fcyc >= 6.8 and fcyc <= 9.6):
				out.append({"kind": "geyser", "phase": "active", "pos": Vector2(0.0, floor_y), "rad": 58.0, "prog": fmod(t * 0.45, 1.0), "dir": 0.0})
			elif fcyc >= 4.8 and fcyc < 6.8:
				out.append({"kind": "geyser", "phase": "warn", "pos": Vector2(0.0, floor_y), "rad": 52.0, "prog": (fcyc - 4.8) / 2.0, "dir": 0.0})
		"goober":
			if ph_id == "kraken":
				# Giant Goober Kraken Tentacles erupting from the water chasms between islands!
				var kcyc := fmod(t, 4.4)
				var kside := -1.0 if int(floorf(t / 4.4)) % 2 == 0 else 1.0
				var kx := kside * 438.0
				if kcyc >= 0.5 and kcyc < 1.7:
					out.append({"kind": "kraken_slap", "phase": "warn", "pos": Vector2(kx, floor_y + 24.0), "rad": 78.0, "prog": (kcyc - 0.5) / 1.2, "dir": -kside})
				elif kcyc >= 1.7 and kcyc < 3.6:
					out.append({"kind": "kraken_slap", "phase": "active", "pos": Vector2(kx, floor_y - 58.0), "rad": 96.0, "prog": (kcyc - 1.7) / 1.9, "dir": -kside, "dmg": 15.0, "bkb": 265.0, "kbg": 1.20, "ang": 68.0})
		"stadium":
			if stadium_mode(stage, t, true) == "volcano":
				var lcyc := fmod(t, 5.5)
				for side_v in [-1.0, 1.0]:
					var lx := float(side_v) * 410.0
					if lcyc >= 1.8 and lcyc < 3.2:
						out.append({"kind": "lava_vent", "phase": "warn", "pos": Vector2(lx, floor_y), "rad": 46.0, "prog": (lcyc - 1.8) / 1.4, "dir": -float(side_v)})
					elif lcyc >= 3.2 and lcyc < 4.5:
						out.append({"kind": "lava_vent", "phase": "active", "pos": Vector2(lx, floor_y - 52.0), "rad": 48.0, "prog": (lcyc - 3.2) / 1.3, "dir": -float(side_v), "dmg": 14.0, "bkb": 245.0, "kbg": 1.14, "ang": 82.0})
		"shard_spire":
			# Swinging Giant Iron Pendulum Axe + Gothic Lightning Spire Bolts + Fire Beacon Flares!
			if ph_id == "pendulum":
				var p_ang := sin(t * 1.65) * 0.92
				var pivot := Vector2(0.0, -230.0)
				var blade_p := pivot + Vector2(sin(p_ang) * 320.0, cos(p_ang) * 320.0)
				var p_dir := signf(cos(t * 1.65))
				out.append({"kind": "pendulum_axe", "phase": "active", "pos": blade_p, "pivot": pivot, "ang_rad": p_ang, "rad": 52.0, "prog": 0.5, "dir": p_dir, "dmg": 17.0, "bkb": 285.0, "kbg": 1.26, "ang": 50.0})
			var scyc := fmod(t, 10.5)
			var bolt_xs := [-165.0, 0.0, 165.0]
			var bx: float = float(bolt_xs[int(floorf(t / 10.5)) % bolt_xs.size()])
			if scyc >= 6.4 and scyc < 8.0:
				out.append({"kind": "spire_bolt", "phase": "warn", "pos": Vector2(bx, floor_y), "rad": 48.0, "prog": (scyc - 6.4) / 1.6, "dir": 0.0})
			elif scyc >= 8.0 and scyc < 8.8:
				out.append({"kind": "spire_bolt", "phase": "active", "pos": Vector2(bx, floor_y - 135.0), "rad": 52.0, "prog": (scyc - 8.0) / 0.8, "dir": 0.0, "dmg": 16.0, "bkb": 260.0, "kbg": 1.22, "ang": 84.0})
			if ph_id == "trebuchet":
				var fbc := fmod(t + 2.0, 7.5)
				if fbc >= 4.4 and fbc < 5.8:
					for bfx in [-340.0, 340.0]:
						out.append({"kind": "beacon_flare", "phase": "warn", "pos": Vector2(float(bfx), floor_y - 74.0), "rad": 64.0, "prog": (fbc - 4.4) / 1.4, "dir": -signf(float(bfx))})
				elif fbc >= 5.8 and fbc < 6.7:
					for bfx in [-340.0, 340.0]:
						out.append({"kind": "beacon_flare", "phase": "active", "pos": Vector2(float(bfx), floor_y - 74.0), "rad": 72.0, "prog": (fbc - 5.8) / 0.9, "dir": -signf(float(bfx)), "dmg": 13.0, "bkb": 230.0, "kbg": 1.10, "ang": 58.0})
		"cantina":
			# Corneria Starfighter Strafe Warning + Screaming Podracer Lane Warning!
			if ph_id == "strafe":
				var ccyc := fmod(t, 7.0)
				var cdir := 1.0 if int(floorf(t / 7.0)) % 2 == 0 else -1.0
				var sy := floor_y - (36.0 if int(floorf(t / 7.0)) % 3 != 0 else 128.0)
				if ccyc >= 2.8 and ccyc < 4.5:
					out.append({"kind": "strafe", "phase": "warn", "pos": Vector2(0.0, sy), "rad": 28.0, "prog": (ccyc - 2.8) / 1.7, "dir": cdir})
				elif ccyc >= 4.5 and ccyc < 4.9:
					out.append({"kind": "strafe", "phase": "active", "pos": Vector2(-cdir * 720.0, sy), "rad": 26.0, "prog": (ccyc - 4.5) / 0.4, "dir": cdir})
			elif ph_id == "podracer":
				var rcyc := fmod(t, 5.5)
				var rdir := 1.0 if int(floorf(t / 5.5)) % 2 == 0 else -1.0
				if rcyc >= 1.5 and rcyc < 3.1:
					out.append({"kind": "racer_warn", "phase": "warn", "pos": Vector2(0.0, floor_y - 26.0), "rad": 30.0, "prog": (rcyc - 1.5) / 1.6, "dir": rdir})
		"temple":
			if ph_id == "guardian":
				var gcyc := fmod(t, 7.5)
				var gside := -1.0 if int(floorf(t / 7.5)) % 2 == 0 else 1.0
				if gcyc >= 1.8 and gcyc < 3.2:
					out.append({"kind": "boulder_warn", "phase": "warn", "pos": Vector2(gside * 540.0, floor_y - 36.0), "rad": 42.0, "prog": (gcyc - 1.8) / 1.4, "dir": -gside})
	_frame_hazards = out
	_frame_has_hazards = true
	return out


## Wacky Random Thematic Projectiles & Roaming Stage Dangers spawned across all 8 stages!
## Returns events to spawn right at the current simulation timestamp (each has a unique integer `uid`).
static func stage_wave_events(stage: Dictionary, t: float, hazards_on: bool = true) -> Array:
	if not hazards_on or t < 2.5:
		return []
	var out: Array = []
	var sid: String = str(stage.get("id", ""))
	var ph_d := stage_phase(stage, t, true)
	var ph_id: String = str(ph_d["id"])
	var main_r: Rect2 = stage["solids"][0]
	var fy: float = main_r.position.y

	# Primary stage danger cadence (every 4.2s) + secondary rapid chaos (every 6.4s)!
	var slot1 := int(floorf(t / 4.2))
	var rem1 := fmod(t, 4.2)
	if rem1 < 0.14:
		var sdir := 1.0 if slot1 % 2 == 0 else -1.0
		var uid1 := slot1 * 100 + 1
		match sid:
			"battlefield":
				if ph_id == "tempest":
					out.append({"uid": uid1, "kind": "tornado", "pos": Vector2(-sdir * 660.0, fy - 42.0), "vel": Vector2(sdir * 235.0, 0.0), "dmg": 9.0, "bkb": 295.0, "kbg": 1.18, "ang": 84.0, "rad": 38.0, "life": 6.2, "col": Color("68ffbe"), "callout": "🌪 GALE TORNADO!"})
				elif ph_id == "sunfire":
					out.append({"uid": uid1, "kind": "rune_disc", "pos": Vector2(-sdir * 720.0, -40.0 + float((slot1 * 73) % 180)), "vel": Vector2(sdir * 420.0, sin(float(slot1)) * 75.0), "dmg": 12.0, "bkb": 220.0, "kbg": 1.12, "ang": 44.0, "rad": 26.0, "life": 4.2, "col": Color("ffd94a"), "callout": "☀ SUN-DISC!"})
				else:
					# Confetti Pirate Cannonball fired from passing Parade Balloons!
					out.append({"uid": uid1, "kind": "cannonball", "pos": Vector2(-sdir * 580.0, -160.0), "vel": Vector2(sdir * 310.0, -80.0), "dmg": 14.0, "bkb": 255.0, "kbg": 1.16, "ang": 52.0, "rad": 24.0, "life": 5.0, "col": Color("ff78b4"), "callout": "🎉 PARADE CANNON!"})
			"fd":
				if ph_id == "asteroids":
					for mi in 2:
						var mx := -440.0 + float(((slot1 * 179 + mi * 311) % 880))
						out.append({"uid": uid1 + mi * 10, "kind": "boulder", "pos": Vector2(mx, -380.0 - float(mi) * 90.0), "vel": Vector2(sdir * 165.0, 290.0), "dmg": 15.0, "bkb": 255.0, "kbg": 1.20, "ang": 58.0, "rad": 28.0, "life": 5.2, "col": Color("ff8844"), "callout": "☄ METEOR!" if mi == 0 else ""})
				else:
					out.append({"uid": uid1, "kind": "wisp", "pos": Vector2(-sdir * 720.0, -85.0 + float((slot1 * 57) % 160)), "vel": Vector2(sdir * 330.0, 0.0), "dmg": 12.0, "bkb": 225.0, "kbg": 1.12, "ang": 50.0, "rad": 22.0, "life": 4.8, "col": Color("72f2ff"), "callout": "✦ STAR PRISM!"})
			"fountain":
				if ph_id == "blossom":
					out.append({"uid": uid1, "kind": "tornado", "pos": Vector2(-sdir * 620.0, fy - 42.0), "vel": Vector2(sdir * 255.0, 0.0), "dmg": 9.0, "bkb": 295.0, "kbg": 1.16, "ang": 86.0, "rad": 38.0, "life": 6.0, "col": Color("ffa4dc"), "callout": "🌸 SAKURA CYCLONE!"})
				elif ph_id == "lanterns":
					out.append({"uid": uid1, "kind": "wisp", "pos": Vector2(-sdir * 690.0, -90.0 + float((slot1 * 67) % 170)), "vel": Vector2(sdir * 265.0, 0.0), "dmg": 11.0, "bkb": 215.0, "kbg": 1.10, "ang": 56.0, "rad": 22.0, "life": 5.4, "col": Color("ffbe58"), "callout": "🏮 SPIRIT WISP!"})
				else:
					# Giant Leaping Mirror-Lake Koi Fish!
					out.append({"uid": uid1, "kind": "koi", "pos": Vector2(-sdir * 455.0, fy + 85.0), "vel": Vector2(sdir * 365.0, -690.0), "dmg": 13.0, "bkb": 250.0, "kbg": 1.18, "ang": 68.0, "rad": 28.0, "life": 3.8, "col": Color("ff7a38"), "callout": "🐟 GIANT KOI!"})
			"goober":
				if ph_id == "dogfight":
					# Passing WW1 Biplane drops parachuting Coconut Bomb!
					var cx := -340.0 + float((slot1 * 211) % 680)
					out.append({"uid": uid1, "kind": "detonator", "pos": Vector2(cx, -250.0), "vel": Vector2(sdir * 85.0, 125.0), "dmg": 15.0, "bkb": 265.0, "kbg": 1.22, "ang": 66.0, "rad": 22.0, "life": 4.8, "col": Color("b86e34"), "callout": "🥥 COCONUT BOMB!"})
				else:
					# Giant Bouncing Rainbow Beach Ball!
					out.append({"uid": uid1, "kind": "beachball", "pos": Vector2(-sdir * 640.0, -140.0), "vel": Vector2(sdir * 310.0, -120.0), "dmg": 11.0, "bkb": 270.0, "kbg": 1.15, "ang": 64.0, "rad": 32.0, "life": 6.8, "col": Color("ffe055"), "callout": "🏖 GIANT BEACH BALL!"})
			"stadium":
				var sm := stadium_mode(stage, t, true)
				if sm == "neutral":
					# Speeding Grand Prix Mini Go-Kart zooming across the stadium!
					out.append({"uid": uid1, "kind": "racer", "pos": Vector2(-sdir * 720.0, fy - 24.0), "vel": Vector2(sdir * 660.0, 0.0), "dmg": 15.0, "bkb": 275.0, "kbg": 1.24, "ang": 56.0, "rad": 30.0, "life": 2.8, "col": Color("ff4448"), "callout": "🏎 GRAND PRIX KART!"})
				elif sm == "ice":
					# Growing Rolling Giant Snowball!
					out.append({"uid": uid1, "kind": "snowball", "pos": Vector2(-sdir * 520.0, fy - 48.0), "vel": Vector2(sdir * 265.0, -40.0), "dmg": 13.0, "bkb": 245.0, "kbg": 1.18, "ang": 58.0, "rad": 22.0, "life": 5.5, "col": Color("dffaff"), "callout": "❄ GIANT SNOWBALL!"})
				elif sm == "volcano":
					out.append({"uid": uid1, "kind": "trebuchet", "pos": Vector2(0.0, fy + 30.0), "vel": Vector2(sdir * 245.0, -640.0), "dmg": 15.0, "bkb": 265.0, "kbg": 1.22, "ang": 64.0, "rad": 25.0, "life": 4.2, "col": Color("ff5824"), "callout": "🌋 MAGMA ROCK!"})
				else:
					out.append({"uid": uid1, "kind": "rune_disc", "pos": Vector2(-sdir * 700.0, -35.0 + float((slot1 * 89) % 160)), "vel": Vector2(sdir * 450.0, 0.0), "dmg": 11.0, "bkb": 225.0, "kbg": 1.12, "ang": 46.0, "rad": 24.0, "life": 3.8, "col": Color("7effd8"), "callout": "⚡ SKY DRONE RING!"})
			"shard_spire":
				if ph_id == "trebuchet":
					out.append({"uid": uid1, "kind": "trebuchet", "pos": Vector2(-sdir * 720.0, -140.0), "vel": Vector2(sdir * 380.0, -290.0), "dmg": 17.0, "bkb": 285.0, "kbg": 1.24, "ang": 58.0, "rad": 28.0, "life": 4.8, "col": Color("ff6224"), "callout": "🔥 TREBUCHET BOULDER!"})
				else:
					out.append({"uid": uid1, "kind": "wisp", "pos": Vector2(-sdir * 700.0, -60.0 + float((slot1 * 71) % 180)), "vel": Vector2(sdir * 270.0, 0.0), "dmg": 12.0, "bkb": 225.0, "kbg": 1.12, "ang": 52.0, "rad": 23.0, "life": 5.2, "col": Color("c87aff"), "callout": "👻 CURSED MASK WISP!"})
			"cantina":
				if ph_id == "podracer":
					out.append({"uid": uid1, "kind": "racer", "pos": Vector2(-sdir * 780.0, fy - 26.0), "vel": Vector2(sdir * 820.0, 0.0), "dmg": 16.0, "bkb": 295.0, "kbg": 1.26, "ang": 52.0, "rad": 32.0, "life": 2.4, "col": Color("ffb24c"), "callout": "🚀 PODRACER BLITZ!"})
				else:
					out.append({"uid": uid1, "kind": "detonator", "pos": Vector2(-sdir * 620.0, -120.0), "vel": Vector2(sdir * 320.0, -160.0), "dmg": 15.0, "bkb": 265.0, "kbg": 1.20, "ang": 62.0, "rad": 21.0, "life": 4.4, "col": Color("ff5848"), "callout": "💣 THERMAL DETONATOR!"})
			"temple":
				if ph_id == "guardian":
					# Giant Rolling Indiana-Jones Temple Boulder across the 1130px Acropolis bridge!
					out.append({"uid": uid1, "kind": "boulder", "pos": Vector2(-sdir * 600.0, fy - 48.0), "vel": Vector2(sdir * 340.0, -60.0), "dmg": 17.0, "bkb": 290.0, "kbg": 1.26, "ang": 54.0, "rad": 36.0, "life": 6.4, "col": Color("c4b496"), "callout": "🪨 TEMPLE BOULDER!"})
				else:
					out.append({"uid": uid1, "kind": "rune_disc", "pos": Vector2(-sdir * 780.0, -40.0 + float((slot1 * 97) % 240)), "vel": Vector2(sdir * 390.0, 0.0), "dmg": 13.0, "bkb": 235.0, "kbg": 1.15, "ang": 48.0, "rad": 26.0, "life": 5.0, "col": Color("ffe472"), "callout": "⚙ ANCIENT RUNE SAW!"})

	# Secondary wacky surprise every 6.8s (falling icicles / daruma dolls / bouncy beach balls / cannonballs!)
	var slot2 := int(floorf((t + 2.1) / 6.8))
	var rem2 := fmod(t + 2.1, 6.8)
	if rem2 < 0.14:
		var sdir2 := -1.0 if slot2 % 2 == 0 else 1.0
		var uid2 := slot2 * 100 + 77
		if sid == "stadium" and stadium_mode(stage, t, true) == "ice":
			for ii in 3:
				var ix := -360.0 + float(ii) * 360.0 + float((slot2 * 53) % 90 - 45)
				out.append({"uid": uid2 + ii, "kind": "icicle", "pos": Vector2(ix, -340.0 - float(ii) * 60.0), "vel": Vector2(0.0, 520.0), "dmg": 13.0, "bkb": 235.0, "kbg": 1.14, "ang": 270.0, "rad": 18.0, "life": 2.4, "col": Color("8ef4ff"), "callout": "🧊 FALLING ICICLES!" if ii == 0 else ""})
		elif sid == "fountain":
			out.append({"uid": uid2, "kind": "daruma", "pos": Vector2(-sdir2 * 560.0, -120.0), "vel": Vector2(sdir2 * 285.0, -120.0), "dmg": 14.0, "bkb": 250.0, "kbg": 1.18, "ang": 60.0, "rad": 26.0, "life": 5.8, "col": Color("f03e44"), "callout": "🎎 TUMBLING DARUMA!"})
		elif sid == "battlefield":
			out.append({"uid": uid2, "kind": "boulder", "pos": Vector2(-sdir2 * 580.0, -180.0), "vel": Vector2(sdir2 * 290.0, -80.0), "dmg": 14.0, "bkb": 255.0, "kbg": 1.18, "ang": 58.0, "rad": 28.0, "life": 5.4, "col": Color("ffd966"), "callout": "🔔 GOLDEN BELL!"})
	return out


static func great_slop_cannon_phase(_stage: Dictionary, _t: float, _hazards_on: bool = true) -> Dictionary:
	return {"state": "idle", "prog": 0.0}


static func _ell(center: Vector2, rx: float, ry: float, segs: int = 20) -> PackedVector2Array:
	var unit: PackedVector2Array
	if _ell_unit_cache.has(segs):
		unit = _ell_unit_cache[segs]
	else:
		unit = PackedVector2Array()
		unit.resize(segs)
		for i in segs:
			var a := TAU * float(i) / float(segs)
			unit[i] = Vector2(cos(a), sin(a))
		_ell_unit_cache[segs] = unit
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var u := unit[i]
		pts[i] = Vector2(center.x + u.x * rx, center.y + u.y * ry)
	return pts


## Aspect-cover rectangle with optional gentle 3D camera parallax & zoom breathing!
static func _cover_rect(vp: Vector2, tex_sz: Vector2, pad_scale: float = 1.10, parallax_off: Vector2 = Vector2.ZERO) -> Rect2:
	var sc := maxf(vp.x / maxf(1.0, tex_sz.x), vp.y / maxf(1.0, tex_sz.y)) * pad_scale
	var sz := tex_sz * sc
	var pos := (vp - sz) * 0.5 + parallax_off
	# Clamp so edges never pull away from viewport bounds!
	pos.x = clampf(pos.x, vp.x - sz.x, 0.0)
	pos.y = clampf(pos.y, vp.y - sz.y, 0.0)
	return Rect2(pos, sz)


# ==============================================================================
# AAA PAINTED BACKDROP + 3D CAMERA PARALLAX + LIGHTWEIGHT LIVING ATMOSPHERE
# ==============================================================================

static func draw_backdrop_art(c: CanvasItem, stage: Dictionary, vp: Vector2, cam_pos: Vector2 = Vector2.ZERO, cam_zoom: float = 1.0) -> void:
	var tex := load_bg_texture(stage)
	if tex != null:
		var p_zoom := clampf(1.08 + (cam_zoom - 1.0) * 0.14, 1.04, 1.24)
		var p_off := Vector2(-cam_pos.x * 0.055, -cam_pos.y * 0.045)
		var dst := _cover_rect(vp, tex.get_size(), p_zoom, p_off)
		c.draw_texture_rect(tex, dst, false)
	else:
		var top: Color = stage["sky_top"]
		var bot: Color = stage["sky_bot"]
		for i in 24:
			var k := float(i) / 23.0
			c.draw_rect(Rect2(0.0, float(i) * (vp.y / 24.0), vp.x, vp.y / 24.0 + 1.5), top.lerp(bot, k), true)


static func draw_backdrop_live(c: CanvasItem, stage: Dictionary, vp: Vector2, t: float, jumbo_text: String = "", hazards_on: bool = true) -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var ph_info := stage_phase(stage, t, hazards_on)
	var ph_id: String = str(ph_info["id"])

	# Subtle Phase-Reactive Atmospheric Tint so every stage visibly transforms its mood!
	if hazards_on and theme != "stadium":
		var ph_col: Color = ph_info["col"]
		var tint_a := 0.08 if ph_id in ["tempest", "singularity", "eclipse", "blossom", "kraken", "trebuchet", "sandstorm", "aether"] else 0.04
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(ph_col.r, ph_col.g, ph_col.b, tint_a), true)

	match theme:
		"battlefield":
			# Floating sunlit golden dust motes & distant gliding white doves!
			for i in 18:
				var mx := fmod(float(i * 173) + t * (14.0 + float(i % 4) * 5.0), vp.x + 80.0) - 40.0
				var my := vp.y * (0.12 + float(i % 7) * 0.11) + sin(t * 1.1 + float(i)) * 18.0
				var a := 0.28 + 0.34 * sin(t * 2.3 + float(i) * 1.7)
				c.draw_circle(Vector2(mx, my), 2.2 + float(i % 3) * 0.9, Color(1.0, 0.95, 0.72, a))
			for bi in 4:
				var bx := fmod(t * (38.0 + float(bi) * 9.0) + float(bi * 410), vp.x + 120.0) - 60.0
				var by := vp.y * (0.18 + float(bi) * 0.055) + sin(t * 2.4 + float(bi)) * 10.0
				var flap := sin(t * 7.5 + float(bi) * 1.6) * 5.0
				c.draw_polyline(PackedVector2Array([Vector2(bx - 9.0, by - flap), Vector2(bx, by), Vector2(bx + 9.0, by - flap)]), Color(1.0, 0.97, 0.88, 0.65), 1.8, true)

		"space":
			# Translucent cosmic aurora ribbons + periodic shooting meteor!
			for ai in 2:
				var pts := PackedVector2Array()
				for s_i in 22:
					var rx := vp.x * float(s_i) / 21.0
					var ry := vp.y * (0.24 + float(ai) * 0.34) + sin(float(s_i) * 0.45 + t * (0.75 + float(ai) * 0.35)) * 28.0
					pts.append(Vector2(rx, ry))
				c.draw_polyline(pts, Color(0.38, 0.92, 1.0, 0.11) if ai == 0 else Color(0.86, 0.36, 1.0, 0.09), 20.0, true)
			var mp := fmod(t * 0.22, 1.0)
			if mp < 0.20:
				var u := mp / 0.20
				var sp := Vector2(vp.x * (0.10 + u * 0.44), vp.y * (0.08 + u * 0.24))
				c.draw_line(sp - Vector2(88.0, 26.0), sp, Color(0.92, 0.98, 1.0, (1.0 - u) * 0.78), 2.2, true)
				c.draw_circle(sp, 2.8, Color(1, 1, 1, 1.0 - u))

		"fountain":
			# Drifting sakura cherry-blossom petals & moonlight sparkle motes!
			for pi in 22:
				var px := fmod(float(pi * 197) + t * (26.0 + float(pi % 4) * 8.0) + sin(t * 1.6 + float(pi)) * 24.0, vp.x + 80.0) - 40.0
				var py := fmod(float(pi * 113) + t * (20.0 + float(pi % 3) * 8.0), vp.y * 0.88)
				var ang := t * 2.2 + float(pi)
				var pcol := Color("ffd4ec", 0.78) if pi % 2 == 0 else Color("fff0f8", 0.82)
				c.draw_line(Vector2(px, py) - Vector2.from_angle(ang) * 4.5, Vector2(px, py) + Vector2.from_angle(ang) * 4.5, pcol, 3.8, true)

		"goober":
			# Sparkling ocean sun-glints & soaring white seagulls!
			var sea_y := vp.y * 0.62
			for i in 14:
				var wx := fmod(float(i * 175) + t * 18.0, vp.x + 120.0) - 60.0
				var wy := sea_y + 24.0 + float(i % 5) * 38.0
				var a := 0.20 + 0.25 * sin(t * 3.0 + float(i) * 1.3)
				c.draw_line(Vector2(wx, wy), Vector2(wx + 34.0, wy), Color(1.0, 1.0, 0.95, a), 2.2)
			for gi in 4:
				var gx := vp.x - fmod(t * (40.0 + float(gi) * 8.0) + float(gi * 390), vp.x + 120.0) + 60.0
				var gy := vp.y * (0.14 + float(gi) * 0.05) + sin(t * 2.1 + float(gi)) * 11.0
				var fl := sin(t * 6.8 + float(gi) * 1.4) * 4.8
				c.draw_polyline(PackedVector2Array([Vector2(gx - 10.0, gy - fl), Vector2(gx, gy), Vector2(gx + 10.0, gy - fl)]), Color("fffef8", 0.80), 2.0, true)

		"stadium":
			# Sleek Suspended Broadcast Jumbotron + subtle atmospheric mode tint + crowd camera flashes!
			var smode := stadium_mode(stage, t, hazards_on)
			var j_acc := acc
			if smode == "ice":
				j_acc = Color("7ef0ff")
				c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.25, 0.72, 1.0, 0.09), true)
			elif smode == "volcano":
				j_acc = Color("ff6e36")
				c.draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.28, 0.08, 0.10), true)
			elif smode == "sky":
				j_acc = Color("86ffe0")
				c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.24, 0.92, 0.76, 0.08), true)
			var jw := 456.0
			var jh := 96.0
			var jr := Rect2((vp.x - jw) * 0.5, vp.y * 0.035, jw, jh)
			c.draw_line(Vector2(jr.position.x + 54.0, 0.0), Vector2(jr.position.x + 54.0, jr.position.y), Color("283858", 0.85), 5.0)
			c.draw_line(Vector2(jr.end.x - 54.0, 0.0), Vector2(jr.end.x - 54.0, jr.position.y), Color("283858", 0.85), 5.0)
			c.draw_rect(jr.grow(5.0), Color(0.08, 0.12, 0.22, 0.92), true)
			c.draw_rect(jr, Color(0.04, 0.07, 0.14, 0.92), true)
			c.draw_rect(jr, j_acc, false, 2.8)
			c.draw_rect(Rect2(jr.position.x + 4.0, jr.position.y + 4.0, jr.size.x - 8.0, 24.0), Color(j_acc.r, j_acc.g, j_acc.b, 0.16), true)
			var font := ThemeDB.fallback_font
			if font != null:
				var tr_info := stadium_transition_info(stage, t, hazards_on)
				var rem_s: float = float(tr_info["rem"])
				var mode_s := ("  •  " + smode.to_upper() + " ARENA") if smode != "neutral" else "  •  LIVE BROADCAST"
				if hazards_on and rem_s <= 3.2:
					var blink_w := Color("ffe866") if int(t * 10.0) % 2 == 0 else Color("ff5858")
					c.draw_string(font, Vector2(jr.position.x, jr.position.y + 21.0), "⚠ TRANSFORMING → %s IN %d..." % [str(tr_info["next"]).to_upper(), maxi(1, int(ceil(rem_s)))], HORIZONTAL_ALIGNMENT_CENTER, jw, 13, blink_w)
				else:
					c.draw_string(font, Vector2(jr.position.x, jr.position.y + 21.0), "GRAND PRIX COLOSSEUM" + mode_s, HORIZONTAL_ALIGNMENT_CENTER, jw, 13, j_acc)
				var jt := jumbo_text if jumbo_text != "" else "SUPER SLOP BROS CHAMPIONSHIP"
				c.draw_string(font, Vector2(jr.position.x + 12.0, jr.position.y + 66.0), jt, HORIZONTAL_ALIGNMENT_CENTER, jw - 24.0, 20, Color.WHITE)
			for fi in 8:
				var fcyc := fmod(t * 2.1 + float(fi) * 0.41, 1.0)
				if fcyc < 0.08:
					var fx := fmod(float(fi * 317 + int(floorf(t * 2.0)) * 131), vp.x)
					var fy := vp.y * 0.58 + fmod(float(fi * 97), vp.y * 0.34)
					c.draw_circle(Vector2(fx, fy), 8.0, Color(1.0, 0.98, 0.92, 0.55))
					c.draw_circle(Vector2(fx, fy), 2.8, Color.WHITE)

		"shard":
			# Rising crimson-gold cathedral embers!
			for ei in 24:
				var ex := fmod(float(ei * 151) + sin(t * 1.5 + float(ei)) * 36.0, vp.x)
				var ey := vp.y - fmod(t * (38.0 + float(ei % 5) * 12.0) + float(ei * 83), vp.y * 0.95)
				var ea := clampf(ey / (vp.y * 0.85), 0.12, 0.88)
				c.draw_circle(Vector2(ex, ey), 2.2 + float(ei % 2), Color(1.0, 0.64, 0.24, ea))

		"cantina":
			# Twin sleek distant starfighters gliding across the Twin-Suns twilight!
			for si in 2:
				var spd := 205.0 + float(si) * 32.0
				var xw := vp.x + 140.0 - fmod(t * spd + float(si) * 780.0, vp.x + 320.0)
				var yw := vp.y * (0.17 + float(si) * 0.085) + sin(t * 1.9 + float(si) * 1.7) * 14.0
				c.draw_line(Vector2(xw + 14.0, yw), Vector2(xw + 74.0, yw + 1.5), Color(1.0, 0.56, 0.28, 0.55), 2.4, true)
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(xw - 15.0, yw), Vector2(xw + 12.0, yw - 6.0), Vector2(xw + 7.0, yw), Vector2(xw + 12.0, yw + 6.0),
				]), Color("f0f2f8"))
				c.draw_circle(Vector2(xw + 12.0, yw), 2.6, Color("ff9244"))

		"temple":
			# Floating sunlit golden dandelion spores drifting through the Alpine valley!
			for di in 20:
				var dx := fmod(float(di * 183) + t * (16.0 + float(di % 4) * 5.0), vp.x + 60.0) - 30.0
				var dy := fmod(float(di * 109) + sin(t * 1.2 + float(di)) * 26.0 + t * 8.0, vp.y * 0.90)
				c.draw_circle(Vector2(dx, dy), 2.4, Color(1.0, 0.98, 0.80, 0.60))


static func draw_backdrop(c: CanvasItem, stage: Dictionary, vp_size: Vector2, t: float, jumbo_text: String = "", hazards_on: bool = true, cam_pos: Vector2 = Vector2.ZERO, cam_zoom: float = 1.0) -> void:
	draw_backdrop_art(c, stage, vp_size, cam_pos, cam_zoom)
	draw_backdrop_live(c, stage, vp_size, t, jumbo_text, hazards_on)


# ==============================================================================
# ULTRA-CRISP, EASY-TO-READ SCULPTURAL STAGE DECKS & FLOATING PLATFORMS
# ==============================================================================

## Bounding rect in world space covering ALL static solids, platforms & architectural decor for GPU baking!
static func static_world_bounds(stage: Dictionary) -> Rect2:
	var min_x := -760.0
	var max_x := 760.0
	var min_y := -240.0
	var max_y := 420.0
	for s in stage["solids"]:
		var r: Rect2 = s
		min_x = minf(min_x, r.position.x - 44.0)
		max_x = maxf(max_x, r.end.x + 44.0)
		min_y = minf(min_y, r.position.y - 120.0)
		max_y = maxf(max_y, r.end.y + 128.0)
	for pl in stage["plats"]:
		var px: float = float(pl["x"])
		var py: float = float(pl["y"])
		var pw: float = float(pl["w"])
		min_x = minf(min_x, px - pw * 0.5 - 24.0)
		max_x = maxf(max_x, px + pw * 0.5 + 24.0)
		min_y = minf(min_y, py - 24.0)
		max_y = maxf(max_y, py + 40.0)
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)


## Draws ONLY under-deck sailboat ferry (must render behind the baked pier deck on Goober Armada Bay!)
static func draw_stage_under_boats(c: CanvasItem, stage: Dictionary, t: float, hazards_on: bool = true) -> void:
	if str(stage.get("theme", "")) != "goober":
		return
	var ink := Color("121520")
	for pd_b in all_platforms(stage, t, hazards_on):
		var pdb: Dictionary = pd_b
		if str(pdb["kind"]) == "boat":
			var pr: Rect2 = pdb["rect"]
			var mast_x := pr.get_center().x
			c.draw_line(Vector2(mast_x, pr.position.y), Vector2(mast_x, pr.position.y - 64.0), Color("6e4422"), 4.2)
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(mast_x + 2.0, pr.position.y - 60.0),
				Vector2(mast_x + 42.0, pr.position.y - 10.0),
				Vector2(mast_x + 2.0, pr.position.y - 10.0),
			]), Color(1.0, 0.98, 0.92, 0.92))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(mast_x - 2.0, pr.position.y - 52.0),
				Vector2(mast_x - 28.0, pr.position.y - 12.0),
				Vector2(mast_x - 2.0, pr.position.y - 12.0),
			]), Color(1.0, 0.56, 0.26, 0.92))
			var bhull := PackedVector2Array([
				Vector2(pr.position.x - 10.0, pr.position.y), Vector2(pr.end.x + 12.0, pr.position.y),
				Vector2(pr.end.x - 8.0, pr.end.y + 18.0), Vector2(pr.position.x + 12.0, pr.end.y + 18.0),
			])
			c.draw_colored_polygon(bhull, Color("9a5628"))
			c.draw_polyline(PackedVector2Array([bhull[0], bhull[1], bhull[2], bhull[3], bhull[0]]), ink, 2.4)
			c.draw_rect(Rect2(pr.position.x - 6.0, pr.position.y, pr.size.x + 12.0, 7.0), Color("f6d88a"), true)
			c.draw_rect(Rect2(pr.position.x - 4.0, pr.position.y + 1.0, pr.size.x + 8.0, 2.5), Color.WHITE, true)
			for wi_b in 4:
				var wx_b := pr.position.x + 12.0 + float(wi_b) * 34.0 + sin(t * 6.0 + float(wi_b)) * 5.0
				c.draw_line(Vector2(wx_b, pr.end.y + 19.0), Vector2(wx_b + 20.0, pr.end.y + 19.0), Color(0.85, 0.98, 1.0, 0.72), 3.0)


## Baked ONCE per match/biome into a 4x MSAA SubViewport: ALL static solid decks, arches, columns & stationary platforms!
static func draw_stage_static(c: CanvasItem, stage: Dictionary, sm_t: String = "neutral") -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var solids: Array = stage["solids"]
	var plats: Array = stage["plats"]
	var ink := Color("121520")
	var main_r: Rect2 = solids[0]

	# Static architectural background setpieces (columns, pagoda eaves, beacon pedestals, fountain base)
	match theme:
		"fountain":
			var ty := main_r.position.y
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(-42.0, ty), Vector2(-30.0, ty - 16.0), Vector2(30.0, ty - 16.0), Vector2(42.0, ty),
			]), Color("dfd8f2"))
			c.draw_rect(Rect2(-34.0, ty - 16.0, 68.0, 4.5), Color("fff6d2"), true)
			for ti_p in range(1, solids.size()):
				var tr_p: Rect2 = solids[ti_p]
				var eave := PackedVector2Array([
					Vector2(tr_p.position.x - 24.0, tr_p.position.y + 8.0),
					Vector2(tr_p.position.x + 8.0, tr_p.position.y - 6.0),
					Vector2(tr_p.end.x - 8.0, tr_p.position.y - 6.0),
					Vector2(tr_p.end.x + 24.0, tr_p.position.y + 8.0),
					Vector2(tr_p.end.x + 10.0, tr_p.position.y + 22.0),
					Vector2(tr_p.position.x - 10.0, tr_p.position.y + 22.0),
				])
				c.draw_colored_polygon(eave, Color("9e243c"))
				c.draw_polyline(PackedVector2Array([eave[0], eave[1], eave[2], eave[3]]), Color("ffe082"), 2.6)
		"shard":
			var ty := main_r.position.y
			for bx in [-330.0, 330.0]:
				var px := float(bx)
				c.draw_rect(Rect2(px - 13.0, ty - 64.0, 26.0, 64.0), Color("322a40"), true)
				c.draw_rect(Rect2(px - 13.0, ty - 64.0, 6.0, 64.0), Color("584e6e"), true)
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(px - 22.0, ty - 74.0), Vector2(px + 22.0, ty - 74.0),
					Vector2(px + 14.0, ty - 62.0), Vector2(px - 14.0, ty - 62.0),
				]), Color("221c2e"))
		"temple":
			c.draw_rect(Rect2(-296.0, 126.0, 592.0, 154.0), Color(0.08, 0.10, 0.17, 0.74), true)
			for px in [-278.0, -135.0, 135.0, 278.0]:
				var pxf := float(px)
				var is_outer := absf(pxf) > 200.0
				var col_w := 36.0 if is_outer else 24.0
				var col_c := Color("767084") if is_outer else Color("545066", 0.86)
				c.draw_rect(Rect2(pxf - col_w * 0.5, 126.0, col_w, 154.0), col_c, true)
				c.draw_rect(Rect2(pxf - col_w * 0.68, 126.0, col_w * 1.36, 12.0), col_c.lightened(0.24), true)
				c.draw_rect(Rect2(pxf - col_w * 0.68, 266.0, col_w * 1.36, 12.0), col_c.lightened(0.18), true)
				c.draw_line(Vector2(pxf - col_w * 0.2, 139.0), Vector2(pxf - col_w * 0.2, 265.0), Color(0, 0, 0, 0.25), 2.2)
				c.draw_line(Vector2(pxf + col_w * 0.2, 139.0), Vector2(pxf + col_w * 0.2, 265.0), Color(1, 1, 1, 0.18), 1.6)

	# Sculpted Architectural Solid Stage Decks
	for s in solids:
		var r: Rect2 = s
		var under_col := Color("3b3c58")
		var top_col := Color("58be56")
		var rim_hi := Color("c4ff9e")
		var body_col := Color("d6cbb6")
		var trim_col := acc

		match theme:
			"battlefield":
				top_col = Color("58c264"); rim_hi = Color("d8ffc2"); body_col = Color("dfd4c0"); under_col = Color("5a526c"); trim_col = Color("f2be4a")
			"space":
				top_col = Color("52eaff"); rim_hi = Color("ecffff"); body_col = Color("161a34"); under_col = Color("0c0e24"); trim_col = Color("ecc66a")
			"fountain":
				top_col = Color("82ecff"); rim_hi = Color("f0feff"); body_col = Color("dfd8f2"); under_col = Color("302a60"); trim_col = Color("ffe082")
			"goober":
				top_col = Color("f6d88a"); rim_hi = Color("fff9d6"); body_col = Color("c29260"); under_col = Color("644226"); trim_col = Color("f2b046")
			"stadium":
				if sm_t == "ice":
					top_col = Color("86e8ff"); rim_hi = Color("eafcff"); body_col = Color("344c6e"); under_col = Color("1c2e48"); trim_col = Color("7ef0ff")
				elif sm_t == "volcano":
					top_col = Color("ff6c2c"); rim_hi = Color("ffd896"); body_col = Color("462826"); under_col = Color("2a1616"); trim_col = Color("ff8c38")
				elif sm_t == "sky":
					top_col = Color("7ef8d6"); rim_hi = Color("e6fff8"); body_col = Color("2e5266"); under_col = Color("1a3240"); trim_col = Color("86ffe0")
				else:
					top_col = Color("4ad660"); rim_hi = Color("c8ffae"); body_col = Color("2e3e58"); under_col = Color("1a2438"); trim_col = Color("7eff52")
			"shard":
				top_col = Color("a29ac0"); rim_hi = Color("ece6ff"); body_col = Color("322c42"); under_col = Color("1a1426"); trim_col = Color("ff923c")
			"cantina":
				top_col = Color("f4ca86"); rim_hi = Color("fff4d4"); body_col = Color("b26e46"); under_col = Color("5e3222"); trim_col = Color("ffb44c")
			"temple":
				top_col = Color("eee6cc"); rim_hi = Color("fffef4"); body_col = Color("8a8496"); under_col = Color("423e54"); trim_col = Color("f6d464")

		if theme != "temple" or r != solids[0]:
			var under := PackedVector2Array([
				Vector2(r.position.x + 14.0, r.end.y - 4.0),
				Vector2(r.end.x - 14.0, r.end.y - 4.0),
				Vector2(r.end.x - minf(98.0, r.size.x * 0.20), r.end.y + 72.0),
				Vector2(r.get_center().x, r.end.y + 104.0),
				Vector2(r.position.x + minf(98.0, r.size.x * 0.20), r.end.y + 72.0),
			])
			c.draw_colored_polygon(under, under_col)
			c.draw_colored_polygon(PackedVector2Array([under[0], Vector2(r.get_center().x, r.end.y - 4.0), under[3], under[4]]), under_col.lightened(0.18))
			c.draw_colored_polygon(PackedVector2Array([Vector2(r.get_center().x, r.end.y - 4.0), under[1], under[2], under[3]]), under_col.darkened(0.24))
			c.draw_line(Vector2(r.get_center().x, r.end.y), under[3], Color(1.0, 1.0, 1.0, 0.14), 2.0)
			c.draw_polyline(PackedVector2Array([under[0], under[4], under[3], under[2], under[1]]), ink, 2.8)
			if theme == "battlefield" or theme == "temple":
				for vi in 5:
					var vx := lerpf(r.position.x + 48.0, r.end.x - 48.0, float(vi) / 4.0)
					var vh := 28.0 + float((vi * 23) % 32)
					c.draw_line(Vector2(vx, r.end.y - 2.0), Vector2(vx + (2.5 if vi % 2 == 0 else -2.5), r.end.y + vh), Color("44a056", 0.85), 3.8)

		c.draw_rect(r.grow(2.8), ink, true)
		var d_bands := 6
		var dbh := r.size.y / float(d_bands)
		for dbi in d_bands:
			var du := float(dbi) / float(d_bands - 1)
			var dcol := body_col.lightened(0.08).lerp(body_col.darkened(0.26), du)
			c.draw_rect(Rect2(r.position.x, r.position.y + float(dbi) * dbh, r.size.x, dbh + 1.0), dcol, true)
		c.draw_rect(Rect2(r.position.x, r.position.y + 19.0, r.size.x, 7.0), Color(0.0, 0.0, 0.0, 0.22), true)

		var bay_n := maxi(4, int(r.size.x / 92.0))
		var bay_w := r.size.x / float(bay_n)
		for bi in bay_n:
			var bx := r.position.x + float(bi) * bay_w
			if bi > 0:
				c.draw_line(Vector2(bx, r.position.y + 20.0), Vector2(bx, r.end.y - 4.0), body_col.darkened(0.36), 2.4)
				c.draw_line(Vector2(bx + 2.4, r.position.y + 20.0), Vector2(bx + 2.4, r.end.y - 4.0), body_col.lightened(0.18), 1.4)
			var arch_c := Vector2(bx + bay_w * 0.5, r.position.y + 48.0)
			if theme == "stadium":
				c.draw_line(Vector2(bx + 6.0, r.position.y + 22.0), Vector2(bx + bay_w - 6.0, r.end.y - 8.0), body_col.darkened(0.36), 3.0)
				c.draw_line(Vector2(bx + bay_w - 6.0, r.position.y + 22.0), Vector2(bx + 6.0, r.end.y - 8.0), body_col.darkened(0.36), 3.0)
			elif theme == "space":
				c.draw_arc(arch_c, minf(22.0, bay_w * 0.28), 0.0, TAU, 16, Color(trim_col.r, trim_col.g, trim_col.b, 0.28), 1.6)
			elif theme == "battlefield" or theme == "fountain" or theme == "cantina" or theme == "shard" or theme == "temple":
				var ar := minf(24.0, bay_w * 0.30)
				c.draw_arc(arch_c, ar, PI, TAU, 14, body_col.darkened(0.32), 2.8)
				c.draw_rect(Rect2(arch_c.x - ar, arch_c.y, ar * 2.0, r.end.y - arch_c.y - 10.0), Color(0.0, 0.0, 0.0, 0.14), true)

		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 19.0), top_col, true)
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.5), rim_hi, true)
		c.draw_line(Vector2(r.position.x, r.position.y + 19.0), Vector2(r.end.x, r.position.y + 19.0), ink, 2.4)

		if theme == "stadium":
			c.draw_rect(Rect2(r.get_center().x - 3.0, r.position.y, 6.0, 18.0), Color(1, 1, 1, 0.74), true)
			for si_s in 6:
				var sx := r.position.x + 56.0 + float(si_s) * ((r.size.x - 112.0) / 5.0)
				c.draw_line(Vector2(sx, r.position.y + 3.0), Vector2(sx, r.position.y + 17.0), Color(1, 1, 1, 0.36), 2.0)

		var crest_r := Rect2(r.get_center().x - 52.0, r.position.y + 32.0, 104.0, 16.0)
		c.draw_rect(crest_r.grow(2.0), ink, true)
		c.draw_rect(crest_r, trim_col, true)
		c.draw_rect(Rect2(crest_r.position.x + 6.0, crest_r.position.y + 3.0, crest_r.size.x - 12.0, 4.0), Color(1, 1, 1, 0.65), true)

		for side_l in [-1.0, 1.0]:
			var sl_f: float = float(side_l)
			var lx: float = r.position.x if sl_f < 0.0 else r.end.x
			var l_in: float = -sl_f
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(lx, r.position.y), Vector2(lx + l_in * 24.0, r.position.y),
				Vector2(lx + l_in * 14.0, r.position.y + 19.0), Vector2(lx, r.position.y + 24.0),
			]), trim_col)
			c.draw_circle(Vector2(lx + l_in * 5.0, r.position.y + 8.0), 4.0, Color.WHITE)

	# Stationary Soft Platforms (ax == 0 and ay == 0) baked directly into the static stage texture!
	var p_body := Color("343e5a")
	if theme == "battlefield" or theme == "temple":
		p_body = Color("d2c8b6")
	elif theme == "fountain":
		p_body = Color("5e5298")
	elif theme == "goober" or theme == "cantina":
		p_body = Color("96623e")
	elif theme == "shard":
		p_body = Color("3a324c")
	for pl in plats:
		if absf(float(pl["ax"])) > 0.01 or absf(float(pl["ay"])) > 0.01:
			continue
		var pr := platform_rect(pl, 0.0, false)
		c.draw_rect(Rect2(pr.position.x + 8.0, pr.end.y + 1.0, pr.size.x - 16.0, 6.0), Color(0, 0, 0, 0.28), true)
		c.draw_rect(pr.grow(2.2), ink, true)
		c.draw_rect(pr, p_body, true)
		c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 6.5), acc, true)
		c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.5), Color(1.0, 1.0, 1.0, 0.80), true)
		c.draw_circle(Vector2(pr.position.x + 5.0, pr.position.y + 8.0), 3.2, acc.lightened(0.25))
		c.draw_circle(Vector2(pr.end.x - 5.0, pr.position.y + 8.0), 3.2, acc.lightened(0.25))
		for k in 3:
			var cx := pr.position.x + pr.size.x * (0.25 + float(k) * 0.25)
			c.draw_line(Vector2(cx - 5.0, pr.position.y + 8.5), Vector2(cx, pr.position.y + 12.0), Color(1, 1, 1, 0.70), 1.8)
			c.draw_line(Vector2(cx, pr.position.y + 12.0), Vector2(cx + 5.0, pr.position.y + 8.5), Color(1, 1, 1, 0.70), 1.8)


## Draws ONLY the dynamic/animated stage elements (moving platforms, Poke-Floats, hazards, flames, bounce pads)!
static func draw_stage_dynamic(c: CanvasItem, stage: Dictionary, t: float, hazards_on: bool = true) -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var solids: Array = stage["solids"]
	var plats: Array = stage["plats"]
	var ink := Color("121520")

	var br: Rect2 = stage["blast"]
	c.draw_rect(br, Color(1.0, 0.36, 0.36, 0.14), false, 2.5)
	var main_r: Rect2 = solids[0]

	# Animated stage-specific foreground elements (fountain spray, beacon flames, hanging lanterns, Triforce pulse)
	match theme:
		"fountain":
			var ty := main_r.position.y
			c.draw_rect(Rect2(-20.0, ty - 74.0, 40.0, 74.0), Color(0.62, 0.94, 1.0, 0.32), true)
			c.draw_rect(Rect2(-9.0, ty - 74.0, 18.0, 74.0), Color(0.94, 0.99, 1.0, 0.36), true)
			for si in 8:
				var sph := fmod(t * 1.15 + float(si) * 0.125, 1.0)
				var sdir := -1.0 if si % 2 == 0 else 1.0
				var spx := sdir * (12.0 + sph * 52.0)
				var spy := ty - 72.0 + sph * sph * 72.0 - sph * 16.0
				c.draw_circle(Vector2(spx, spy), 3.4 * (1.0 - sph * 0.4), Color(0.88, 0.99, 1.0, (1.0 - sph) * 0.80))
			for pi_f in mini(2, plats.size()):
				var pfr := platform_rect(plats[pi_f], t, hazards_on)
				var wh := maxf(0.0, ty - pfr.end.y)
				if wh > 4.0:
					c.draw_rect(Rect2(pfr.position.x + 28.0, pfr.end.y, pfr.size.x - 56.0, wh), Color(0.52, 0.90, 1.0, 0.24), true)
					c.draw_rect(Rect2(pfr.position.x + 44.0, pfr.end.y, pfr.size.x - 88.0, wh), Color(0.92, 0.99, 1.0, 0.20), true)
					for wi in 3:
						var wy := pfr.end.y + fmod(t * 125.0 + float(wi) * 34.0, wh)
						c.draw_line(Vector2(pfr.position.x + 36.0, wy), Vector2(pfr.end.x - 36.0, wy), Color(1.0, 1.0, 1.0, 0.50), 2.2)
					c.draw_colored_polygon(_ell(Vector2(pfr.get_center().x, ty - 2.0), 32.0 + sin(t * 8.0 + float(pi_f)) * 4.0, 8.0, 14), Color(0.86, 0.98, 1.0, 0.46))
			for ti_p in range(1, solids.size()):
				var tr_p: Rect2 = solids[ti_p]
				for lside in [-1.0, 1.0]:
					var lx_p := tr_p.position.x - 14.0 if lside < 0.0 else tr_p.end.x + 14.0
					var ly_p := tr_p.position.y + 28.0 + sin(t * 3.0 + lside) * 2.0
					c.draw_line(Vector2(lx_p, tr_p.position.y + 12.0), Vector2(lx_p, ly_p - 6.0), Color("ffe082"), 1.8)
					c.draw_circle(Vector2(lx_p, ly_p), 16.0, Color(1.0, 0.62, 0.28, 0.24))
					c.draw_colored_polygon(_ell(Vector2(lx_p, ly_p), 7.5, 10.0, 10), Color("ff5844"))
					c.draw_circle(Vector2(lx_p, ly_p), 4.0, Color("ffe88a"))
			for gl in 6:
				var gx := main_r.position.x + 36.0 + fmod(float(gl) * 116.0 + t * 24.0, maxf(40.0, main_r.size.x - 72.0))
				c.draw_line(Vector2(gx, main_r.position.y + 9.0), Vector2(gx + 28.0, main_r.position.y + 9.0), Color(1.0, 1.0, 1.0, 0.65), 2.4)
		"shard":
			var ty := main_r.position.y
			for bx in [-330.0, 330.0]:
				var px := float(bx)
				var fl := sin(t * 13.0 + px) * 4.5
				c.draw_circle(Vector2(px, ty - 86.0), 42.0 + fl * 0.8, Color(1.0, 0.46, 0.14, 0.20))
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(px - 16.0, ty - 74.0), Vector2(px + fl * 0.7, ty - 114.0), Vector2(px + 16.0, ty - 74.0),
				]), Color("f8521c"))
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(px - 10.0, ty - 74.0), Vector2(px + fl * 0.4, ty - 98.0), Vector2(px + 10.0, ty - 74.0),
				]), Color("ffbc38"))
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(px - 4.5, ty - 74.0), Vector2(px + fl * 0.2, ty - 86.0), Vector2(px + 4.5, ty - 74.0),
				]), Color("fff6c4"))
			for ti_s in range(1, solids.size()):
				var tr_s: Rect2 = solids[ti_s]
				var bc_s := tr_s.get_center().x
				var b_sway := sin(t * 2.8 + bc_s) * 4.0
				var banner := PackedVector2Array([
					Vector2(bc_s - 22.0, tr_s.end.y - 2.0), Vector2(bc_s + 22.0, tr_s.end.y - 2.0),
					Vector2(bc_s + 20.0 + b_sway, tr_s.end.y + 62.0), Vector2(bc_s + b_sway, tr_s.end.y + 44.0),
					Vector2(bc_s - 20.0 + b_sway, tr_s.end.y + 62.0),
				])
				c.draw_colored_polygon(banner, Color("721c38"))
				c.draw_polyline(PackedVector2Array([banner[0], banner[4], banner[3], banner[2], banner[1]]), Color("ff923c"), 2.0)
		"stadium":
			var smode := stadium_mode(stage, t, hazards_on)
			if smode == "volcano":
				c.draw_rect(Rect2(-120.0, main_r.position.y - 160.0, 240.0, 160.0), Color(1.0, 0.34, 0.10, 0.15), true)
				for vi in 8:
					var vp_p := fmod(t * 1.4 + float(vi) * 0.13, 1.0)
					var vx := -95.0 + float(vi) * 27.0 + sin(t * 6.0 + float(vi)) * 8.0
					c.draw_circle(Vector2(vx, main_r.position.y - vp_p * 175.0), 4.8 * (1.0 - vp_p * 0.5), Color(1.0, 0.68, 0.24, 1.0 - vp_p))
			elif smode == "ice":
				for si in 14:
					var sx := -360.0 + float(si) * 55.0 + sin(t * 2.2 + float(si)) * 18.0
					var sy := -220.0 + fmod(t * 95.0 + float(si * 43), 370.0)
					c.draw_circle(Vector2(sx, sy), 3.4, Color(0.84, 0.96, 1.0, 0.72))
			elif smode == "sky":
				for wi in 10:
					var wx := -320.0 + float(wi) * 72.0
					var wy := main_r.position.y - fmod(t * 175.0 + float(wi * 51), 320.0)
					c.draw_line(Vector2(wx, wy), Vector2(wx, wy - 38.0), Color(0.65, 0.94, 1.0, 0.36), 3.0)
		"temple":
			for lx in [-206.0, 206.0]:
				var lxf := float(lx)
				c.draw_line(Vector2(lxf, 128.0), Vector2(lxf, 160.0), Color("363044"), 2.6)
				c.draw_circle(Vector2(lxf, 166.0), 26.0 + sin(t * 7.0 + lxf) * 2.5, Color(1.0, 0.80, 0.36, 0.26))
				c.draw_circle(Vector2(lxf, 166.0), 7.0, Color("ffe88a"))
			var cp := Vector2(0.0, 202.0)
			var gp_a := 0.44 + 0.16 * sin(t * 2.6)
			c.draw_circle(cp, 40.0, Color(1.0, 0.88, 0.38, gp_a * 0.44))
			for tri_off in [Vector2(0.0, -15.0), Vector2(-14.0, 9.0), Vector2(14.0, 9.0)]:
				var tc := cp + (tri_off as Vector2)
				c.draw_colored_polygon(PackedVector2Array([tc + Vector2(0.0, -12.0), tc + Vector2(-12.0, 10.0), tc + Vector2(12.0, 10.0)]), Color(1.0, 0.90, 0.42, gp_a))

	# ---- Dynamic / Moving Platforms + Poké-Floats Balloons (skip already-baked static std plats!) ----
	var all_p := all_platforms(stage, t, hazards_on)
	for pd_v in all_p:
		var pd: Dictionary = pd_v
		var pr: Rect2 = pd["rect"]
		var pkind: String = str(pd["kind"])
		if pkind == "boat":
			continue
		if pkind == "std" and not bool(pd.get("moving", false)):
			continue
		match pkind:
			"gondola":
				# Golden Sky-Citadel Floating Gondola Ferry with side wings & rope lanterns!
				var gc := pr.get_center()
				var hull := PackedVector2Array([
					Vector2(pr.position.x - 10.0, pr.position.y), Vector2(pr.end.x + 10.0, pr.position.y),
					Vector2(pr.end.x - 10.0, pr.end.y + 12.0), Vector2(pr.position.x + 10.0, pr.end.y + 12.0),
				])
				c.draw_colored_polygon(hull, Color("7d4c24"))
				c.draw_polyline(PackedVector2Array([hull[0], hull[1], hull[2], hull[3], hull[0]]), ink, 2.2)
				c.draw_rect(Rect2(pr.position.x - 6.0, pr.position.y, pr.size.x + 12.0, 7.0), Color("ffd966"), true)
				c.draw_rect(Rect2(pr.position.x - 4.0, pr.position.y + 1.0, pr.size.x + 8.0, 2.5), Color.WHITE, true)
				for lx_g in [pr.position.x + 14.0, pr.end.x - 14.0]:
					c.draw_circle(Vector2(float(lx_g), pr.end.y + 14.0), 7.0, Color(1.0, 0.86, 0.36, 0.45))
					c.draw_circle(Vector2(float(lx_g), pr.end.y + 14.0), 3.4, Color("fff2a6"))
				c.draw_circle(Vector2(gc.x, pr.end.y + 5.0), 4.5, Color("7ceeff"))
			"float_duck":
				# POKÉ-FLOATS GIANT RUBBER DUCK PARADE BALLOON!
				var dc := Vector2(pr.get_center().x, pr.position.y + 42.0)
				# Dangling parade balloon tether ribbons underneath!
				for tri_d in [-32.0, 32.0]:
					var rsw := sin(t * 4.5 + float(tri_d)) * 6.0
					c.draw_line(dc + Vector2(float(tri_d), 32.0), dc + Vector2(float(tri_d) + rsw, 62.0), Color("ffe482", 0.72), 2.4)
				# Cute tail tuft
				c.draw_colored_polygon(PackedVector2Array([
					dc + Vector2(-pr.size.x * 0.44, -6.0), dc + Vector2(-pr.size.x * 0.60, -22.0), dc + Vector2(-pr.size.x * 0.38, 12.0),
				]), Color("f5c428"))
				c.draw_colored_polygon(_ell(dc, pr.size.x * 0.50, 36.0, 22), Color("ffd838"))
				c.draw_polyline(_ell(dc, pr.size.x * 0.50, 36.0, 22), ink, 2.6, true)
				# Glossy balloon highlight & wing
				c.draw_colored_polygon(_ell(dc + Vector2(-12.0, -12.0), 34.0, 10.0, 12), Color(1.0, 0.98, 0.78, 0.45))
				c.draw_colored_polygon(_ell(dc + Vector2(-6.0, 8.0), 36.0, 14.0, 14), Color("f2b61c"))
				c.draw_polyline(_ell(dc + Vector2(-6.0, 8.0), 36.0, 14.0, 14), ink, 1.8, true)
				# Walkable Parade Saddle Cushion cleanly resting on the duck's back!
				c.draw_rect(Rect2(pr.position.x + 8.0, pr.position.y, pr.size.x - 16.0, 10.0).grow(1.5), ink, true)
				c.draw_rect(Rect2(pr.position.x + 8.0, pr.position.y, pr.size.x - 16.0, 10.0), Color("ff5872"), true)
				c.draw_rect(Rect2(pr.position.x + 10.0, pr.position.y + 1.0, pr.size.x - 20.0, 3.2), Color("fff6a8"), true)
				# Head sits proudly right in front of the saddle (never sliced by the deck line!)
				var dhead := dc + Vector2(pr.size.x * 0.42, -20.0)
				c.draw_circle(dhead, 24.0, Color("ffe248"))
				c.draw_arc(dhead, 24.0, 0.0, TAU, 18, ink, 2.4)
				c.draw_colored_polygon(PackedVector2Array([
					dhead + Vector2(18.0, -5.0), dhead + Vector2(36.0, 3.0), dhead + Vector2(18.0, 10.0),
				]), Color("ff7824"))
				c.draw_polyline(PackedVector2Array([dhead + Vector2(18.0, -5.0), dhead + Vector2(36.0, 3.0), dhead + Vector2(18.0, 10.0)]), ink, 2.0)
				c.draw_circle(dhead + Vector2(8.0, -6.0), 4.4, ink)
				c.draw_circle(dhead + Vector2(9.2, -7.4), 1.6, Color.WHITE)
				c.draw_circle(dhead + Vector2(2.0, 4.0), 5.0, Color("ff8aa4", 0.55))
			"float_narwhal":
				# POKÉ-FLOATS GIANT PASTEL TUSK-TUSK NARWHAL BALLOON!
				var nc := Vector2(pr.get_center().x, pr.position.y + 38.0)
				var nsw := sin(t * 5.0) * 7.0
				# Cute tail fluke on right
				c.draw_colored_polygon(PackedVector2Array([
					nc + Vector2(pr.size.x * 0.46, 0.0), nc + Vector2(pr.size.x * 0.64, -18.0 + nsw), nc + Vector2(pr.size.x * 0.64, 16.0 + nsw),
				]), Color("5bc2e6"))
				c.draw_colored_polygon(_ell(nc, pr.size.x * 0.50, 32.0, 22), Color("7ad8f4"))
				c.draw_polyline(_ell(nc, pr.size.x * 0.50, 32.0, 22), ink, 2.6, true)
				c.draw_colored_polygon(_ell(nc + Vector2(0.0, 12.0), pr.size.x * 0.36, 15.0, 16), Color("e6faff"))
				# Golden spiral horn pointing left with candy-cane stripes!
				var h_base1 := nc + Vector2(-pr.size.x * 0.46, -8.0)
				var h_tip := nc + Vector2(-pr.size.x * 0.78, -20.0)
				var h_base2 := nc + Vector2(-pr.size.x * 0.46, 4.0)
				c.draw_colored_polygon(PackedVector2Array([h_base1, h_tip, h_base2]), Color("ffe055"))
				c.draw_polyline(PackedVector2Array([h_base1, h_tip, h_base2]), ink, 2.0)
				for hs in [0.25, 0.52, 0.76]:
					var p_top := h_base1.lerp(h_tip, float(hs))
					var p_bot := h_base2.lerp(h_tip, float(hs))
					c.draw_line(p_top, p_bot, Color("d88c1c"), 2.0)
				c.draw_circle(nc + Vector2(-pr.size.x * 0.30, -5.0), 4.4, ink)
				c.draw_circle(nc + Vector2(-pr.size.x * 0.31, -6.4), 1.5, Color.WHITE)
				c.draw_circle(nc + Vector2(-pr.size.x * 0.22, 3.0), 5.5, Color("ff9eb8", 0.75))
				# Walkable cloud-blue saddle pad cleanly atop narwhal!
				c.draw_rect(Rect2(pr.position.x + 10.0, pr.position.y, pr.size.x - 20.0, 9.0).grow(1.5), ink, true)
				c.draw_rect(Rect2(pr.position.x + 10.0, pr.position.y, pr.size.x - 20.0, 9.0), Color("88f4ff"), true)
				c.draw_rect(Rect2(pr.position.x + 12.0, pr.position.y + 1.0, pr.size.x - 24.0, 2.8), Color.WHITE, true)
			"float_crown":
				# POKÉ-FLOATS GIANT GOLDEN SLOP-CROWN ZEPPELIN!
				var cc_f := Vector2(pr.get_center().x, pr.position.y + 30.0)
				# Regal golden spires behind the velvet top cushion
				for si_c in 4:
					var spx := lerpf(pr.position.x + 14.0, pr.end.x - 14.0, float(si_c) / 3.0)
					c.draw_colored_polygon(PackedVector2Array([Vector2(spx - 14.0, pr.position.y + 14.0), Vector2(spx, pr.position.y - 12.0), Vector2(spx + 14.0, pr.position.y + 14.0)]), Color("ffd94a"))
					c.draw_circle(Vector2(spx, pr.position.y - 12.0), 5.0, Color("fff4a6"))
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(pr.position.x - 6.0, pr.position.y + 12.0), Vector2(pr.end.x + 6.0, pr.position.y + 12.0),
					Vector2(pr.end.x - 16.0, pr.position.y + 54.0), Vector2(pr.position.x + 16.0, pr.position.y + 54.0),
				]), Color("e6aa28"))
				c.draw_colored_polygon(_ell(cc_f + Vector2(0.0, 8.0), pr.size.x * 0.46, 20.0, 18), Color("b82442"))
				for ji in 4:
					var jx := lerpf(pr.position.x + 24.0, pr.end.x - 24.0, float(ji) / 3.0)
					c.draw_circle(Vector2(jx, pr.position.y + 34.0), 6.5, Color("68f0ff") if ji % 2 == 0 else Color("ff5888"))
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 8.5), Color("ffe866"), true)
				c.draw_rect(Rect2(pr.position.x + 4.0, pr.position.y + 1.5, pr.size.x - 8.0, 2.8), Color.WHITE, true)
			"float_koi":
				# LUMINOUS SPIRIT KOI LANTERN FLOAT (Koinobori Paper Balloon)!
				var kc := Vector2(pr.get_center().x, pr.position.y + 30.0)
				c.draw_circle(kc, pr.size.x * 0.48, Color(1.0, 0.72, 0.28, 0.18))
				# Dangling crimson silk lantern tassel below!
				var ksw := sin(t * 4.5 + kc.x * 0.01) * 5.0
				c.draw_line(kc + Vector2(0.0, 24.0), kc + Vector2(ksw, 54.0), Color("ff4448"), 3.6)
				c.draw_circle(kc + Vector2(0.0, 26.0), 4.0, Color("ffe472"))
				var tail_sw := sin(t * 7.0) * 8.0
				c.draw_colored_polygon(PackedVector2Array([
					kc + Vector2(-pr.size.x * 0.46, 0.0), kc + Vector2(-pr.size.x * 0.72, -20.0 + tail_sw), kc + Vector2(-pr.size.x * 0.72, 20.0 + tail_sw),
				]), Color("ffa848", 0.92))
				c.draw_colored_polygon(_ell(kc, pr.size.x * 0.48, 26.0, 20), Color("ff702c"))
				c.draw_colored_polygon(_ell(kc + Vector2(6.0, 2.0), pr.size.x * 0.28, 16.0, 14), Color("fff6e8"))
				# Paper-lantern curved rib lines!
				for rbi in [-26.0, -8.0, 10.0, 28.0]:
					c.draw_line(kc + Vector2(float(rbi), -21.0), kc + Vector2(float(rbi), 21.0), Color(0.55, 0.16, 0.08, 0.34), 1.6)
				c.draw_polyline(_ell(kc, pr.size.x * 0.48, 26.0, 20), ink, 2.2, true)
				# Cute koi eye + golden whisker!
				c.draw_circle(kc + Vector2(pr.size.x * 0.32, -4.0), 4.2, ink)
				c.draw_circle(kc + Vector2(pr.size.x * 0.33, -5.2), 1.5, Color.WHITE)
				c.draw_line(kc + Vector2(pr.size.x * 0.46, 4.0), kc + Vector2(pr.size.x * 0.58, 12.0 + sin(t * 8.0) * 3.0), Color("ffe482"), 2.2)
				c.draw_rect(Rect2(pr.position.x + 8.0, pr.position.y, pr.size.x - 16.0, 8.0).grow(1.2), ink, true)
				c.draw_rect(Rect2(pr.position.x + 8.0, pr.position.y, pr.size.x - 16.0, 8.0), Color("ffe482"), true)
				c.draw_rect(Rect2(pr.position.x + 10.0, pr.position.y + 1.0, pr.size.x - 20.0, 2.4), Color.WHITE, true)
			"float_whale":
				# COLOSSAL GOOBER LAGOON SKY-WHALE FLOAT (Poké-Floats Wailord Tribute!)
				var wc := Vector2(pr.get_center().x, pr.position.y + 42.0)
				var f_sw := sin(t * 4.5) * 9.0
				c.draw_colored_polygon(PackedVector2Array([
					wc + Vector2(-pr.size.x * 0.46, 0.0), wc + Vector2(-pr.size.x * 0.70, -28.0 + f_sw), wc + Vector2(-pr.size.x * 0.70, 24.0 + f_sw),
				]), Color("225ea6"))
				c.draw_colored_polygon(_ell(wc, pr.size.x * 0.52, 42.0, 24), Color("2e78cc"))
				c.draw_colored_polygon(_ell(wc + Vector2(6.0, 16.0), pr.size.x * 0.42, 20.0, 18), Color("d6eeff"))
				# Classic belly grooves + happy pectoral fin + big smile!
				for gvi in 4:
					var gvy := wc.y + 12.0 + float(gvi) * 5.0
					c.draw_line(Vector2(wc.x - pr.size.x * 0.30, gvy), Vector2(wc.x + pr.size.x * 0.32, gvy), Color("8cc2e8"), 1.6)
				c.draw_polyline(_ell(wc, pr.size.x * 0.52, 42.0, 24), ink, 2.6, true)
				c.draw_colored_polygon(PackedVector2Array([wc + Vector2(-10.0, 14.0), wc + Vector2(-42.0, 46.0), wc + Vector2(18.0, 26.0)]), Color("2568b8"))
				c.draw_circle(wc + Vector2(pr.size.x * 0.32, -4.0), 5.2, ink)
				c.draw_circle(wc + Vector2(pr.size.x * 0.33, -5.5), 1.8, Color.WHITE)
				c.draw_arc(wc + Vector2(pr.size.x * 0.28, 6.0), 16.0, 0.25, 1.35, 10, ink, 2.4)
				# Twin sparkling sky-mist blowhole fountain jets!
				var bh := Vector2(pr.end.x - 42.0, pr.position.y - 2.0)
				for bs_dir in [-1.0, 1.0]:
					c.draw_arc(bh + Vector2(float(bs_dir) * 14.0, -14.0), 14.0, PI if bs_dir > 0.0 else 0.0, TAU if bs_dir > 0.0 else PI, 10, Color(0.84, 0.98, 1.0, 0.78), 3.6)
				c.draw_circle(bh + Vector2(0.0, -24.0 + sin(t * 10.0) * 3.0), 7.5, Color(0.92, 0.99, 1.0, 0.72))
				c.draw_rect(Rect2(pr.position.x + 10.0, pr.position.y, pr.size.x - 20.0, 8.5).grow(1.4), ink, true)
				c.draw_rect(Rect2(pr.position.x + 10.0, pr.position.y, pr.size.x - 20.0, 8.5), Color("ffd966"), true)
				c.draw_rect(Rect2(pr.position.x + 12.0, pr.position.y + 1.0, pr.size.x - 24.0, 2.8), Color.WHITE, true)
			"gargoyle":
				c.draw_rect(pr.grow(2.2), ink, true)
				c.draw_rect(pr, Color("423856"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 7.0), Color("c48aff"), true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.4), Color.WHITE, true)
				for side_g in [-1.0, 1.0]:
					var gx_w := pr.get_center().x + float(side_g) * (pr.size.x * 0.48)
					c.draw_colored_polygon(PackedVector2Array([
						Vector2(gx_w, pr.position.y + 8.0), Vector2(gx_w + float(side_g) * 20.0, pr.position.y - 8.0), Vector2(gx_w + float(side_g) * 12.0, pr.end.y + 8.0),
					]), Color("584c74"))
			"shuttle":
				# Imperial Desert Spaceport Cargo Shuttle Float!
				var sc_s := pr.get_center()
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(pr.position.x - 18.0, pr.end.y + 10.0), Vector2(pr.position.x + 14.0, pr.position.y),
					Vector2(pr.end.x - 14.0, pr.position.y), Vector2(pr.end.x + 18.0, pr.end.y + 10.0),
				]), Color("cfd6e6"))
				c.draw_rect(pr.grow(2.0), ink, true)
				c.draw_rect(pr, Color("7e889e"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 7.0), Color("ffb24c"), true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.5), Color.WHITE, true)
				c.draw_circle(Vector2(pr.end.x + 12.0, sc_s.y + 6.0), 8.0 + sin(t * 20.0) * 2.5, Color("64e8ff", 0.65))
			"rune_plat":
				c.draw_rect(pr.grow(4.0), Color(1.0, 0.88, 0.36, 0.22), true)
				c.draw_rect(pr.grow(2.2), ink, true)
				c.draw_rect(pr, Color("5a5476"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 7.0), Color("ffe472"), true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.5), Color.WHITE, true)
			"bifrost":
				# Shimmering Rainbow-Cyan Astral Bifrost Wing!
				var rc_b := Color.from_hsv(fmod(t * 0.45, 1.0), 0.72, 1.0)
				c.draw_rect(pr.grow(5.0), Color(0.38, 0.94, 1.0, 0.24), true)
				c.draw_rect(pr.grow(2.0), ink, true)
				c.draw_rect(pr, Color("1a2858"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 7.0), rc_b, true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.6), Color.WHITE, true)
			"boat":
				# Captain Barnaby's Wooden Sailboat Ferry on Gullhaven Waves!
				var bc := pr.get_center()
				var mast_x := bc.x
				# Crisp triangular white sail behind deck (pure visual depth, non-blocking!)
				c.draw_line(Vector2(mast_x, pr.position.y), Vector2(mast_x, pr.position.y - 68.0), Color("6e4422"), 4.2)
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(mast_x + 2.0, pr.position.y - 64.0),
					Vector2(mast_x + 42.0, pr.position.y - 12.0),
					Vector2(mast_x + 2.0, pr.position.y - 12.0),
				]), Color(1.0, 0.98, 0.92, 0.86))
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(mast_x - 2.0, pr.position.y - 54.0),
					Vector2(mast_x - 28.0, pr.position.y - 14.0),
					Vector2(mast_x - 2.0, pr.position.y - 14.0),
				]), Color(1.0, 0.56, 0.26, 0.86))
				var bhull := PackedVector2Array([
					Vector2(pr.position.x - 10.0, pr.position.y), Vector2(pr.end.x + 12.0, pr.position.y),
					Vector2(pr.end.x - 8.0, pr.end.y + 18.0), Vector2(pr.position.x + 12.0, pr.end.y + 18.0),
				])
				c.draw_colored_polygon(bhull, Color("9a5628"))
				c.draw_polyline(PackedVector2Array([bhull[0], bhull[1], bhull[2], bhull[3], bhull[0]]), ink, 2.4)
				c.draw_rect(Rect2(pr.position.x - 6.0, pr.position.y, pr.size.x + 12.0, 7.0), Color("f6d88a"), true)
				c.draw_rect(Rect2(pr.position.x - 4.0, pr.position.y + 1.0, pr.size.x + 8.0, 2.5), Color.WHITE, true)
				# Sparkling azure wake ripples below the boat!
				for wi_b in 4:
					var wx_b := pr.position.x + 12.0 + float(wi_b) * 34.0 + sin(t * 6.0 + float(wi_b)) * 5.0
					c.draw_line(Vector2(wx_b, pr.end.y + 19.0), Vector2(wx_b + 20.0, pr.end.y + 19.0), Color(0.85, 0.98, 1.0, 0.72), 3.0)
			"ice_plat":
				c.draw_rect(pr.grow(3.0), Color(0.45, 0.92, 1.0, 0.25), true)
				c.draw_rect(pr.grow(2.0), ink, true)
				c.draw_rect(pr, Color("68c6ec"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 7.0), Color("dffaff"), true)
				for ic in 5:
					var ix := pr.position.x + 14.0 + float(ic) * ((pr.size.x - 28.0) / 4.0)
					c.draw_colored_polygon(PackedVector2Array([Vector2(ix - 5.0, pr.end.y), Vector2(ix + 5.0, pr.end.y), Vector2(ix, pr.end.y + 12.0)]), Color("a8f2ff"))
			"cloud":
				var cc := pr.get_center()
				for ci_c in [-36.0, -14.0, 14.0, 36.0]:
					c.draw_circle(Vector2(cc.x + float(ci_c), cc.y + 3.0), 15.0, Color("d4f6ff"))
				c.draw_rect(pr.grow(2.0), ink, true)
				c.draw_rect(pr, Color("f0fcff"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 6.0), Color("86ffe0"), true)
			"skiff":
				# Star-Wars Cantina Hover-Skiff with twin cyan repulsor jets!
				c.draw_rect(pr.grow(2.2), ink, true)
				c.draw_rect(pr, Color("5a4438"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 6.5), Color("ffb44c"), true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.5), Color.WHITE, true)
				for rx_s in [pr.position.x + 20.0, pr.end.x - 20.0]:
					var rpulse := 10.0 + sin(t * 22.0 + float(rx_s)) * 3.5
					c.draw_circle(Vector2(float(rx_s), pr.end.y + 6.0), rpulse, Color(0.32, 0.88, 1.0, 0.34))
					c.draw_circle(Vector2(float(rx_s), pr.end.y + 4.0), 5.0, Color("84f4ff"))
			"elevator":
				# Ancient Sunken Sanctuary Golden Stone Elevator on glowing guide rail!
				var ex := pr.get_center().x
				c.draw_line(Vector2(ex, -12.0), Vector2(ex, 224.0), Color(1.0, 0.88, 0.42, 0.28), 4.0)
				c.draw_rect(pr.grow(2.2), ink, true)
				c.draw_rect(pr, Color("8e889e"), true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 7.0), Color("ffe472"), true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.5), Color.WHITE, true)
				c.draw_circle(Vector2(ex, pr.end.y + 4.0), 5.0, Color("ffe472"))
			_:
				c.draw_rect(Rect2(pr.position.x + 8.0, pr.end.y + 1.0, pr.size.x - 16.0, 6.0), Color(0, 0, 0, 0.28), true)
				c.draw_rect(pr.grow(2.2), ink, true)
				var p_body := Color("343e5a")
				if theme == "battlefield" or theme == "temple":
					p_body = Color("d2c8b6")
				elif theme == "fountain":
					p_body = Color("5e5298")
				elif theme == "goober" or theme == "cantina":
					p_body = Color("96623e")
				elif theme == "shard":
					p_body = Color("3a324c")
				c.draw_rect(pr, p_body, true)
				c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 6.5), acc, true)
				c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.5), Color(1.0, 1.0, 1.0, 0.80), true)
				c.draw_circle(Vector2(pr.position.x + 5.0, pr.position.y + 8.0), 3.2, acc.lightened(0.25))
				c.draw_circle(Vector2(pr.end.x - 5.0, pr.position.y + 8.0), 3.2, acc.lightened(0.25))
				for k in 3:
					var cx := pr.position.x + pr.size.x * (0.25 + float(k) * 0.25)
					c.draw_line(Vector2(cx - 5.0, pr.position.y + 8.5), Vector2(cx, pr.position.y + 12.0), Color(1, 1, 1, 0.70), 1.8)
					c.draw_line(Vector2(cx, pr.position.y + 12.0), Vector2(cx + 5.0, pr.position.y + 8.5), Color(1, 1, 1, 0.70), 1.8)

	# ---- Dynamic Solid Obsidian Pillars (Grand Prix Colosseum Volcano Mode!) ----
	var dyn_solids := all_solids(stage, t, hazards_on)
	if dyn_solids.size() > solids.size():
		for si_d in range(solids.size(), dyn_solids.size()):
			var dr: Rect2 = dyn_solids[si_d]
			c.draw_rect(dr.grow(2.4), ink, true)
			c.draw_rect(dr, Color("3c2020"), true)
			c.draw_rect(Rect2(dr.position.x + dr.size.x * 0.5, dr.position.y, dr.size.x * 0.5, dr.size.y), Color("281414"), true)
			# Glowing molten magma fracture vein running down pillar face!
			var vx0 := dr.get_center().x
			c.draw_polyline(PackedVector2Array([
				Vector2(vx0 - 4.0, dr.position.y + 12.0),
				Vector2(vx0 + 7.0, dr.position.y + dr.size.y * 0.36),
				Vector2(vx0 - 6.0, dr.position.y + dr.size.y * 0.68),
				Vector2(vx0 + 3.0, dr.end.y - 6.0),
			]), Color("ff6c24", 0.92), 4.2, true)
			c.draw_polyline(PackedVector2Array([
				Vector2(vx0 - 4.0, dr.position.y + 12.0),
				Vector2(vx0 + 7.0, dr.position.y + dr.size.y * 0.36),
				Vector2(vx0 - 6.0, dr.position.y + dr.size.y * 0.68),
				Vector2(vx0 + 3.0, dr.end.y - 6.0),
			]), Color("ffe878", 0.85), 1.8, true)
			c.draw_rect(Rect2(dr.position.x, dr.position.y, dr.size.x, 10.0), Color("ff8c38"), true)
			c.draw_rect(Rect2(dr.position.x + 2.0, dr.position.y + 1.0, dr.size.x - 4.0, 3.0), Color("ffe498"), true)

	# ---- Interactive Stage Toy Overlays: Sky-Ring, Boost Pads, Warp Pads, Gullhaven Biplane ----
	var sring := sky_ring(stage, t, hazards_on)
	if not sring.is_empty():
		var srp: Vector2 = sring["pos"]
		var srr: float = float(sring["rad"])
		c.draw_circle(srp, srr + 12.0 + sin(t * 6.0) * 3.0, Color(1.0, 0.88, 0.34, 0.20))
		c.draw_arc(srp, srr, 0.0, TAU, 24, Color("ffd966"), 5.5)
		c.draw_arc(srp, srr - 4.0, 0.0, TAU, 20, Color.WHITE, 2.0)
		for wi_r in 4:
			var ang_r := t * 2.6 + float(wi_r) * PI * 0.5
			c.draw_circle(srp + Vector2(cos(ang_r), sin(ang_r)) * srr, 4.2, Color("fff8c4"))

	for bp_v in boost_pads(stage, t, hazards_on):
		var bp: Dictionary = bp_v
		var bpr: Rect2 = bp["rect"]
		var bdir: float = float(bp["dir"])
		c.draw_rect(bpr.grow(1.5), ink, true)
		c.draw_rect(bpr, Color("14243e"), true)
		for ci_b in 4:
			var ph_b := fmod(t * 4.5 + float(ci_b) * 0.25, 1.0)
			var cx_b := lerpf(bpr.position.x + 12.0, bpr.end.x - 12.0, ph_b if bdir > 0.0 else (1.0 - ph_b))
			var col_b := Color("58ffea") if ci_b % 2 == 0 else Color("ffe866")
			c.draw_line(Vector2(cx_b - bdir * 8.0, bpr.position.y + 2.0), Vector2(cx_b + bdir * 4.0, bpr.get_center().y), col_b, 3.0)
			c.draw_line(Vector2(cx_b + bdir * 4.0, bpr.get_center().y), Vector2(cx_b - bdir * 8.0, bpr.end.y - 2.0), col_b, 3.0)

	# Thematic Bounce Pads / Domed Beach Umbrellas / Spring Awnings!
	for sp_v in bounce_pads(stage, t, hazards_on):
		var sp: Dictionary = sp_v
		var spr: Rect2 = sp["rect"]
		var scol: Color = sp["col"]
		var sstyle: String = str(sp.get("label", "SPRING")).to_lower()
		var boing := sin(t * 6.0) * 2.5
		var ar_x := spr.get_center().x
		if sstyle == "umbrella":
			# Adorable Domed Scalloped Beach Umbrella!
			var pole_top := Vector2(ar_x, spr.position.y + 4.0 + boing)
			c.draw_line(pole_top, Vector2(ar_x, spr.end.y + 8.0), Color("7d4c24"), 5.5)
			var dome := PackedVector2Array()
			var rx_u := spr.size.x * 0.54
			for ui in 13:
				var a_u := PI + float(ui) * PI / 12.0
				dome.append(Vector2(ar_x + cos(a_u) * rx_u, spr.end.y + boing + sin(a_u) * 24.0))
			c.draw_colored_polygon(dome, scol)
			# Crisp alternating white beach-umbrella ribs!
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(ar_x, spr.end.y - 24.0 + boing),
				Vector2(ar_x - rx_u * 0.42, spr.end.y + boing),
				Vector2(ar_x + rx_u * 0.42, spr.end.y + boing),
			]), Color.WHITE)
			var d_out := dome.duplicate()
			d_out.append(dome[0])
			c.draw_polyline(d_out, ink, 2.4, true)
			c.draw_circle(Vector2(ar_x, spr.end.y - 24.0 + boing), 4.2, Color("ffe472"))
		elif sstyle == "awning":
			# Cantina Striped Scalloped Awning!
			var aw_r := Rect2(spr.position.x, spr.position.y + boing, spr.size.x, spr.size.y + 4.0)
			c.draw_rect(aw_r.grow(1.8), ink, true)
			c.draw_rect(aw_r, scol, true)
			for stri in 3:
				var sx_s := spr.position.x + float(stri * 2 + 1) * (spr.size.x / 6.0)
				c.draw_rect(Rect2(sx_s, spr.position.y + boing, spr.size.x / 6.0, spr.size.y + 4.0), Color("fff6e0"), true)
			for sci in 6:
				var scx := spr.position.x + (float(sci) + 0.5) * (spr.size.x / 6.0)
				c.draw_circle(Vector2(scx, aw_r.end.y), spr.size.x / 12.0, scol if sci % 2 == 0 else Color("fff6e0"))
		else:
			# Coiled Golden Spring Pad / Aether Bounce Cushion!
			c.draw_line(Vector2(spr.position.x + 14.0, spr.end.y + 2.0), Vector2(spr.end.x - 14.0, spr.position.y + 8.0 + boing), Color("b8c4dc"), 3.6)
			c.draw_line(Vector2(spr.end.x - 14.0, spr.end.y + 2.0), Vector2(spr.position.x + 14.0, spr.position.y + 8.0 + boing), Color("b8c4dc"), 3.6)
			c.draw_rect(Rect2(spr.position.x, spr.position.y + boing, spr.size.x, spr.size.y).grow(1.8), ink, true)
			c.draw_rect(Rect2(spr.position.x, spr.position.y + boing, spr.size.x, spr.size.y), scol, true)
			c.draw_rect(Rect2(spr.position.x + 4.0, spr.position.y + 2.0 + boing, spr.size.x - 8.0, 4.0), Color(1.0, 1.0, 1.0, 0.72), true)
		var ar_y := spr.position.y - 14.0 - fmod(t * 28.0, 18.0)
		c.draw_line(Vector2(ar_x - 12.0, ar_y + 6.0), Vector2(ar_x, ar_y), scol, 2.8, true)
		c.draw_line(Vector2(ar_x, ar_y), Vector2(ar_x + 12.0, ar_y + 6.0), scol, 2.8, true)

	for wp_v in warp_pads(stage, hazards_on):
		var wp: Dictionary = wp_v
		var wpp: Vector2 = wp["pos"]
		var wp_pulse := 0.55 + 0.35 * sin(t * 5.2)
		c.draw_colored_polygon(_ell(wpp + Vector2(0.0, 2.0), 34.0, 9.0, 16), Color(1.0, 0.88, 0.32, 0.35 * wp_pulse))
		c.draw_rect(Rect2(wpp.x - 28.0, wpp.y - 5.0, 56.0, 8.0), Color("ffe472"), true)
		c.draw_rect(Rect2(wpp.x - 24.0, wpp.y - 3.0, 48.0, 3.0), Color.WHITE, true)
		c.draw_line(Vector2(wpp.x - 16.0, wpp.y - 6.0), Vector2(wpp.x - 16.0, wpp.y - 42.0), Color(1.0, 0.94, 0.55, 0.32 * wp_pulse), 3.0)
		c.draw_line(Vector2(wpp.x + 16.0, wpp.y - 6.0), Vector2(wpp.x + 16.0, wpp.y - 42.0), Color(1.0, 0.94, 0.55, 0.32 * wp_pulse), 3.0)
		var fnt_w := ThemeDB.fallback_font
		if fnt_w != null:
			c.draw_string(fnt_w, Vector2(wpp.x - 65.0, wpp.y - 16.0), "WARP " + str(wp["label"]), HORIZONTAL_ALIGNMENT_CENTER, 130.0, 11, Color("fff4a6"))

	# Passing Captain Barnaby WW1 Red Biplane on Gullhaven Sunlit Cove!
	if hazards_on and theme == "goober":
		var bpx := -740.0 + fmod(t * 210.0, 1520.0)
		var bpy := -172.0 + sin(t * 3.4) * 14.0
		# Slipstream air ribbons below the biplane
		for si_p in 3:
			c.draw_line(Vector2(bpx - 50.0 - float(si_p) * 32.0, bpy + 24.0 + float(si_p) * 14.0), Vector2(bpx - 10.0 - float(si_p) * 32.0, bpy + 24.0 + float(si_p) * 14.0), Color(1, 1, 1, 0.42), 2.4)
		# Red biplane fuselage + cream wings + cute beagle head in cockpit!
		c.draw_rect(Rect2(bpx - 32.0, bpy - 8.0, 64.0, 16.0), ink, true)
		c.draw_rect(Rect2(bpx - 29.0, bpy - 6.0, 58.0, 12.0), Color("e2342e"), true)
		c.draw_rect(Rect2(bpx - 6.0, bpy - 21.0, 20.0, 42.0), Color("f8e8c8"), true)
		c.draw_circle(Vector2(bpx + 4.0, bpy - 9.0), 7.0, Color("b8783a"))
		c.draw_line(Vector2(bpx + 33.0, bpy - 15.0), Vector2(bpx + 33.0, bpy + 15.0), Color("ffe466"), 3.6)

	# ---- Telegraphed AAA Stage Hazards (crystal-clear Warn -> Active!) ----
	for hz_v in stage_hazards(stage, t, hazards_on):
		var hz: Dictionary = hz_v
		var hkind: String = str(hz["kind"])
		var hph: String = str(hz["phase"])
		var hp: Vector2 = hz["pos"]
		var hrad: float = float(hz["rad"])
		var prog: float = float(hz["prog"])
		match hkind:
			"geyser":
				if hph == "warn":
					var pulse_g := 0.45 + 0.45 * sin(t * 24.0)
					c.draw_rect(Rect2(hp.x - hrad * 0.7, hp.y - 38.0 * prog, hrad * 1.4, 38.0 * prog), Color(0.45, 0.94, 1.0, 0.35 * pulse_g), true)
					c.draw_arc(hp + Vector2(0.0, -6.0), hrad * (0.7 + 0.3 * prog), 0.0, TAU, 18, Color("84f4ff"), 3.0)
				else:
					var jet_h := 295.0 * sin(clampf(prog, 0.0, 1.0) * PI)
					c.draw_rect(Rect2(hp.x - hrad * 0.72, hp.y - jet_h, hrad * 1.44, jet_h), Color(0.36, 0.90, 1.0, 0.42), true)
					c.draw_rect(Rect2(hp.x - hrad * 0.35, hp.y - jet_h, hrad * 0.70, jet_h), Color(0.92, 0.99, 1.0, 0.58), true)
					for gi_w in 5:
						var wy_g := hp.y - fmod(t * 420.0 + float(gi_w) * 62.0, maxf(24.0, jet_h))
						c.draw_circle(Vector2(hp.x + sin(t * 14.0 + float(gi_w)) * 18.0, wy_g), 7.0, Color(1, 1, 1, 0.75))
			"comet":
				if hph == "warn":
					var blink_c := 0.5 + 0.5 * sin(t * 22.0)
					var src_c := hp + Vector2(-float(hz["dir"]) * 380.0, -460.0)
					var cur_c := src_c.lerp(hp, prog * prog)
					c.draw_line(src_c, hp, Color(0.48, 0.94, 1.0, 0.22 * blink_c), 3.0)
					c.draw_arc(hp, hrad * (1.2 - prog * 0.35), 0.0, TAU, 22, Color(1.0, 0.48, 0.42, 0.85 * blink_c), 3.2)
					c.draw_circle(cur_c, 18.0, Color("7ceeff"))
					c.draw_circle(cur_c, 9.0, Color.WHITE)
				else:
					var inv_c := 1.0 - prog
					c.draw_circle(hp, hrad * (0.65 + prog * 0.75), Color(0.42, 0.94, 1.0, inv_c * 0.55))
					c.draw_arc(hp, hrad * (0.75 + prog * 0.95), 0.0, TAU, 22, Color(1.0, 0.94, 0.65, inv_c), 5.0)
			"lava_vent":
				if hph == "warn":
					var blink_l := 0.5 + 0.5 * sin(t * 24.0)
					c.draw_rect(Rect2(hp.x - 28.0, hp.y - 12.0, 56.0, 14.0), Color(1.0, 0.34, 0.08, 0.82 * blink_l), true)
					c.draw_arc(hp, 34.0, 0.0, TAU, 16, Color("ff8c28"), 3.0)
				else:
					var lh := 145.0 * sin(clampf(prog, 0.0, 1.0) * PI)
					c.draw_rect(Rect2(hp.x - 26.0, hp.y + 46.0 - lh, 52.0, lh), Color(1.0, 0.34, 0.08, 0.78), true)
					c.draw_rect(Rect2(hp.x - 13.0, hp.y + 46.0 - lh * 0.85, 26.0, lh * 0.85), Color("ffe466"), true)
			"spire_bolt":
				if hph == "warn":
					var blink_s := 0.5 + 0.5 * sin(t * 26.0)
					c.draw_rect(Rect2(hp.x - 22.0, hp.y - 440.0, 44.0, 440.0), Color(0.76, 0.42, 1.0, 0.16 * blink_s), true)
					c.draw_arc(hp, hrad * (1.25 - prog * 0.4), 0.0, TAU, 20, Color("e6a4ff"), 3.4)
				else:
					var inv_s := 1.0 - prog
					c.draw_line(Vector2(hp.x, hp.y - 340.0), Vector2(hp.x, hp.y + 120.0), Color(0.78, 0.48, 1.0, inv_s * 0.85), 42.0 * inv_s + 8.0)
					c.draw_line(Vector2(hp.x, hp.y - 340.0), Vector2(hp.x, hp.y + 120.0), Color(1.0, 0.98, 0.85, inv_s), 14.0 * inv_s + 3.0)
					c.draw_circle(Vector2(hp.x, hp.y + 115.0), 58.0 * (0.5 + prog * 0.6), Color(0.86, 0.64, 1.0, inv_s * 0.65))
			"beacon_flare":
				if hph == "warn":
					c.draw_arc(hp, hrad * (0.6 + prog * 0.5), 0.0, TAU, 18, Color(1.0, 0.76, 0.24, 0.78), 3.2)
				else:
					var inv_b := 1.0 - prog
					c.draw_circle(hp, hrad * (0.7 + prog * 0.5), Color(1.0, 0.48, 0.14, inv_b * 0.55))
					c.draw_arc(hp, hrad * (0.85 + prog * 0.6), 0.0, TAU, 20, Color(1.0, 0.92, 0.46, inv_b), 4.5)
			"strafe":
				if hph == "warn":
					var blink_r := 0.58 + 0.42 * absf(sin(t * 14.0))
					var sdir := float(hz["dir"])
					c.draw_rect(Rect2(-760.0, hp.y - 16.0, 1520.0, 32.0), Color(1.0, 0.22, 0.18, 0.14 * blink_r), true)
					c.draw_line(Vector2(-760.0, hp.y), Vector2(760.0, hp.y), Color(1.0, 0.24, 0.24, 0.90 * blink_r), 4.2)
					c.draw_line(Vector2(-760.0, hp.y - 16.0), Vector2(760.0, hp.y - 16.0), Color(1.0, 0.56, 0.24, 0.48 * blink_r), 1.8)
					c.draw_line(Vector2(-760.0, hp.y + 16.0), Vector2(760.0, hp.y + 16.0), Color(1.0, 0.56, 0.24, 0.48 * blink_r), 1.8)
					var wx_arr := -sdir * 380.0
					c.draw_colored_polygon(PackedVector2Array([
						Vector2(wx_arr + sdir * 26.0, hp.y), Vector2(wx_arr - sdir * 12.0, hp.y - 14.0), Vector2(wx_arr - sdir * 12.0, hp.y + 14.0),
					]), Color(1.0, 0.34, 0.24, blink_r))
			"pendulum_axe":
				# Colossal Swinging Gothic Crescent Executioner's Axe on forged chain!
				var piv: Vector2 = hz["pivot"]
				var p_ang: float = float(hz["ang_rad"])
				# Forged gothic ceiling anchor bracket
				c.draw_circle(piv, 15.0, Color("262034"))
				c.draw_arc(piv, 15.0, 0.0, TAU, 14, Color("ff923c"), 2.4)
				c.draw_line(piv, hp, Color("181422"), 10.0)
				c.draw_line(piv, hp, Color("7e7694"), 5.5)
				for li in 9:
					var lp_c := piv.lerp(hp, float(li) / 8.5)
					c.draw_circle(lp_c, 6.0, Color("38324a"))
					c.draw_arc(lp_c, 6.0, 0.0, TAU, 10, Color("c4bed8"), 1.6)
				# Curved Twin-Blade Gothic Crescent Axe with razor bevel highlight!
				var tang := Vector2(cos(p_ang), -sin(p_ang))
				var rad_d := Vector2(sin(p_ang), cos(p_ang))
				var axe_poly := PackedVector2Array([
					hp - tang * 74.0 - rad_d * 24.0, hp - tang * 28.0 - rad_d * 10.0,
					hp + tang * 28.0 - rad_d * 10.0, hp + tang * 74.0 - rad_d * 24.0,
					hp + tang * 84.0 + rad_d * 12.0, hp + tang * 46.0 + rad_d * 34.0,
					hp + rad_d * 24.0,
					hp - tang * 46.0 + rad_d * 34.0, hp - tang * 84.0 + rad_d * 12.0,
				])
				c.draw_colored_polygon(axe_poly, Color("aeb6cc"))
				c.draw_polyline(PackedVector2Array([axe_poly[4], axe_poly[5], axe_poly[6], axe_poly[7], axe_poly[8]]), Color("ffffff"), 4.2, true)
				var axe_cl := axe_poly.duplicate()
				axe_cl.append(axe_poly[0])
				c.draw_polyline(axe_cl, ink, 3.0, true)
				c.draw_circle(hp, 18.0, Color("2e2640"))
				c.draw_circle(hp, 12.0, Color("ff6c24"))
				c.draw_circle(hp, 5.5, Color("ffe878"))
			"kraken_slap":
				# Giant Goober Kraken Tentacle erupting from ocean chasm!
				if hph == "warn":
					var bk := 0.5 + 0.5 * sin(t * 22.0)
					c.draw_colored_polygon(_ell(hp, hrad * (0.65 + 0.35 * prog), 18.0, 18), Color(0.66, 0.28, 0.96, 0.55 * bk))
					c.draw_arc(hp, hrad * (0.7 + 0.3 * prog), 0.0, TAU, 18, Color("e6a4ff"), 3.4)
				else:
					var slam := sin(clampf(prog, 0.0, 1.0) * PI)
					var kdir := float(hz["dir"])
					var base_k := Vector2(hp.x, hp.y + 165.0)
					# Crashing ocean foam splash at the chasm surface!
					c.draw_colored_polygon(_ell(Vector2(hp.x, hp.y + 148.0), 48.0 + slam * 18.0, 14.0, 14), Color(0.86, 0.98, 1.0, 0.78))
					# Smooth tapered 9-point curling purple Kraken Tentacle with dark outline & pink suckers!
					var k_pts := PackedVector2Array()
					for ki in 9:
						var u := float(ki) / 8.0
						var curl_x := kdir * (sin(u * PI * 1.15) * 44.0 + u * u * 72.0 * slam)
						var curl_y := -u * (195.0 * (0.35 + 0.65 * slam)) + sin(u * PI) * 18.0
						k_pts.append(base_k + Vector2(curl_x, curl_y))
					for ki in 8:
						var u := float(ki) / 7.0
						var w_out := lerpf(42.0, 14.0, u)
						var w_in := lerpf(30.0, 8.0, u)
						c.draw_line(k_pts[ki], k_pts[ki + 1], ink, w_out + 6.0, true)
						c.draw_line(k_pts[ki], k_pts[ki + 1], Color("6826a8"), w_out, true)
						c.draw_line(k_pts[ki], k_pts[ki + 1], Color("b662ff"), w_in, true)
					c.draw_circle(k_pts[8], 9.0, Color("6826a8"))
					for sui in range(1, 7):
						var sp_k := k_pts[sui] + Vector2(kdir * 11.0, 4.0)
						var sr_k := lerpf(7.5, 4.0, float(sui) / 7.0)
						c.draw_circle(sp_k, sr_k + 1.8, ink)
						c.draw_circle(sp_k, sr_k, Color("ff98dc"))
			"black_hole_well":
				# Pulsing Cosmic Gravity Singularity Well!
				c.draw_circle(hp, 98.0 + sin(t * 6.0) * 10.0, Color(0.42, 0.14, 0.88, 0.16))
				for bi_w in 3:
					c.draw_arc(hp, 36.0 + float(bi_w) * 24.0 + fmod(t * 40.0, 24.0), 0.0, TAU, 24, Color(0.76, 0.44, 1.0, 0.45 - float(bi_w) * 0.12), 2.8)
				c.draw_circle(hp, 26.0, Color("080412"))
				c.draw_arc(hp, 28.0, 0.0, TAU, 20, Color("72f2ff"), 3.4)
			"orbital_beam":
				if hph == "warn":
					var bo := 0.5 + 0.5 * sin(t * 24.0)
					c.draw_rect(Rect2(-820.0, hp.y - 18.0, 1640.0, 36.0), Color(1.0, 0.24, 0.46, 0.18 * bo), true)
					c.draw_line(Vector2(-820.0, hp.y), Vector2(820.0, hp.y), Color("ff5888", 0.9 * bo), 4.0)
				else:
					var inv_o := 1.0 - prog
					c.draw_rect(Rect2(-820.0, hp.y - 30.0 * inv_o, 1640.0, 60.0 * inv_o), Color(1.0, 0.28, 0.52, 0.65 * inv_o + 0.2), true)
					c.draw_rect(Rect2(-820.0, hp.y - 11.0 * inv_o, 1640.0, 22.0 * inv_o), Color(1.0, 0.96, 0.88, 0.92), true)
			"racer_warn", "boulder_warn":
				var bw_p := 0.5 + 0.5 * sin(t * 22.0)
				var wdir := float(hz["dir"])
				var wcol := Color("ffd448") if hkind == "racer_warn" else Color("ff923c")
				c.draw_rect(Rect2(-760.0, hp.y - 22.0, 1520.0, 44.0), Color(wcol.r, wcol.g, wcol.b, 0.14 * bw_p), true)
				c.draw_line(Vector2(-760.0, hp.y), Vector2(760.0, hp.y), Color(wcol.r, wcol.g, wcol.b, 0.78 * bw_p), 3.2)
				for ai_w in 3:
					var ax_w := (-440.0 + float(ai_w) * 440.0)
					c.draw_colored_polygon(PackedVector2Array([
						Vector2(ax_w + wdir * 26.0, hp.y), Vector2(ax_w - wdir * 12.0, hp.y - 14.0), Vector2(ax_w - wdir * 12.0, hp.y + 14.0),
					]), Color(wcol.r, wcol.g, wcol.b, bw_p))

	# Coastal / Desert / Arctic wind ribbons!
	var wf2 := wind_force(stage, t, hazards_on)
	if absf(wf2) > 5.0:
		var dir := signf(wf2)
		var wcol := Color(1.0, 0.86, 0.56, 0.46) if theme == "cantina" else (Color(0.84, 0.96, 1.0, 0.44) if theme == "stadium" else Color(1.0, 1.0, 1.0, 0.44))
		for i in 8:
			var sx := fmod(float(i * 190) + t * dir * 320.0 + 1600.0, 1100.0) - 550.0
			var sy := -180.0 + float(i) * 52.0
			c.draw_line(Vector2(sx, sy), Vector2(sx + dir * 84.0, sy), wcol, 2.6)


static func draw_stage_world(c: CanvasItem, stage: Dictionary, t: float, hazards_on: bool = true) -> void:
	draw_stage_under_boats(c, stage, t, hazards_on)
	draw_stage_static(c, stage, stadium_mode(stage, t, hazards_on))
	draw_stage_dynamic(c, stage, t, hazards_on)


## Gallery Stage Card Preview (draws the real AAA painting + crisp architectural layout silhouette!)
static func draw_thumbnail(c: CanvasItem, stage: Dictionary, rect: Rect2) -> void:
	var tex := load_bg_texture(stage)
	if tex != null:
		# Aspect-crop cleanly inside `rect` using draw_texture_rect_region (zero overflow!)
		var tsz := tex.get_size()
		var target_ar := rect.size.x / maxf(1.0, rect.size.y)
		var src_ar := tsz.x / maxf(1.0, tsz.y)
		var src_r := Rect2(Vector2.ZERO, tsz)
		if src_ar > target_ar:
			var nw := tsz.y * target_ar
			src_r = Rect2((tsz.x - nw) * 0.5, 0.0, nw, tsz.y)
		else:
			var nh := tsz.x / maxf(0.01, target_ar)
			src_r = Rect2(0.0, (tsz.y - nh) * 0.5, tsz.x, nh)
		c.draw_texture_rect_region(tex, rect, src_r)
	else:
		var top: Color = stage["sky_top"]
		var bot: Color = stage["sky_bot"]
		c.draw_rect(rect, top.lerp(bot, 0.5), true)

	# Clean bottom readability gradient + auto-scaled crisp sprawling stage silhouette!
	c.draw_rect(Rect2(rect.position.x, rect.end.y - rect.size.y * 0.34, rect.size.x, rect.size.y * 0.34), Color(0.04, 0.06, 0.12, 0.36), true)
	var acc: Color = stage["accent"]
	var max_abs_x := 640.0
	for s_m in stage["solids"]:
		var rm: Rect2 = s_m
		max_abs_x = maxf(max_abs_x, maxf(absf(rm.position.x), absf(rm.end.x)))
	var sc := (rect.size.x * 0.86) / (max_abs_x * 2.0)
	var org := rect.get_center() + Vector2(0.0, rect.size.y * 0.04)
	for s in stage["solids"]:
		var r: Rect2 = s
		var mr := Rect2(org + r.position * sc, r.size * sc)
		var u_pts := PackedVector2Array([
			Vector2(mr.position.x + 4.0, mr.end.y), Vector2(mr.end.x - 4.0, mr.end.y),
			Vector2(mr.get_center().x, mr.end.y + maxf(8.0, 62.0 * sc)),
		])
		c.draw_colored_polygon(u_pts, Color("1a2034", 0.90))
		c.draw_rect(mr.grow(1.5), Color("101320"), true)
		c.draw_rect(mr, Color("3c4660"), true)
		c.draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, maxf(3.5, 16.0 * sc)), acc, true)
		c.draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, 1.8), Color.WHITE, true)
	for pl in stage["plats"]:
		var pr := platform_rect(pl, 0.0)
		var mr := Rect2(org + pr.position * sc, Vector2(pr.size.x * sc, maxf(3.2, 12.0 * sc)))
		c.draw_rect(mr.grow(1.2), Color("101320"), true)
		c.draw_rect(mr, Color("2a344c"), true)
		c.draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, 2.2), acc, true)
