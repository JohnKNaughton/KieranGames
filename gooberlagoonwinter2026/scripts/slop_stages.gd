extends RefCounted
## SUPER SLOP BROS — Pass 3 Expanded 12 Competitive & Party Stages!
## Includes 4 brand-new iconic stages: Fountain of Slop (Melee Fountain of Dreams),
## Temple of Hy-Slop (8P Hyrule Temple cavern!), Bioslop Beachfront, & Shard of Eternity Spire!

const STAGES := [
	{
		"id": "battlefield",
		"name": "Slop Battlefield",
		"subtitle": "Tournament Classic  •  Tri-Platform Sky Temple",
		"tag": "COMPETITIVE",
		"music": "battle",
		"sky_top": Color("14204c"),
		"sky_bot": Color("587ec0"),
		"accent": Color("ffd452"),
		"theme": "battlefield",
		"solids": [Rect2(-320.0, 140.0, 640.0, 95.0)],
		"plats": [
			{"x": -185.0, "y": 25.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 185.0, "y": 25.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -95.0, "w": 160.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-780.0, -520.0, 1560.0, 990.0),
		"wind": false,
		"spawns": [
			Vector2(-210.0, 110.0), Vector2(210.0, 110.0), Vector2(-185.0, -10.0), Vector2(185.0, -10.0),
			Vector2(-80.0, 110.0), Vector2(80.0, 110.0), Vector2(0.0, -130.0), Vector2(0.0, 110.0),
		],
	},
	{
		"id": "fd",
		"name": "Final Sloppination",
		"subtitle": "No Platforms  •  Pure 1v1 / 8P Neutral Skill",
		"tag": "TOURNAMENT",
		"music": "space",
		"sky_top": Color("0a081e"),
		"sky_bot": Color("3b1a64"),
		"accent": Color("7ceeff"),
		"theme": "space",
		"solids": [Rect2(-370.0, 145.0, 740.0, 88.0)],
		"plats": [],
		"blast": Rect2(-820.0, -520.0, 1640.0, 1000.0),
		"wind": false,
		"spawns": [
			Vector2(-260.0, 115.0), Vector2(260.0, 115.0), Vector2(-140.0, 115.0), Vector2(140.0, 115.0),
			Vector2(-320.0, 115.0), Vector2(320.0, 115.0), Vector2(-45.0, 115.0), Vector2(45.0, 115.0),
		],
	},
	{
		"id": "fountain",
		"name": "Fountain of Slop",
		"subtitle": "Melee Sanctuary  •  Rising & Sinking Water Plats",
		"tag": "COMPETITIVE",
		"music": "fountain",
		"sky_top": Color("10103a"),
		"sky_bot": Color("483284"),
		"accent": Color("8af4ff"),
		"theme": "fountain",
		"solids": [Rect2(-310.0, 142.0, 620.0, 92.0)],
		"plats": [
			{"x": -185.0, "y": 55.0, "w": 140.0, "ax": 0.0, "ay": 58.0, "spd": 0.55, "ph": 0.0},
			{"x": 185.0, "y": 55.0, "w": 140.0, "ax": 0.0, "ay": 58.0, "spd": 0.48, "ph": 2.4},
			{"x": 0.0, "y": -82.0, "w": 155.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-760.0, -515.0, 1520.0, 985.0),
		"wind": false,
		"spawns": [
			Vector2(-200.0, 112.0), Vector2(200.0, 112.0), Vector2(-100.0, 112.0), Vector2(100.0, 112.0),
			Vector2(0.0, -116.0), Vector2(-260.0, 112.0), Vector2(260.0, 112.0), Vector2(0.0, 112.0),
		],
	},
	{
		"id": "stadium",
		"name": "Slop Stadium",
		"subtitle": "Melee Counterpick  •  Live Jumbotron Arena",
		"tag": "COUNTERPICK",
		"music": "battle",
		"sky_top": Color("122238"),
		"sky_bot": Color("2a5680"),
		"accent": Color("7eff42"),
		"theme": "stadium",
		"solids": [Rect2(-395.0, 148.0, 790.0, 90.0)],
		"plats": [
			{"x": -220.0, "y": 32.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 220.0, "y": 32.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-870.0, -530.0, 1740.0, 1010.0),
		"wind": false,
		"spawns": [
			Vector2(-280.0, 118.0), Vector2(280.0, 118.0), Vector2(-220.0, -4.0), Vector2(220.0, -4.0),
			Vector2(-120.0, 118.0), Vector2(120.0, 118.0), Vector2(-40.0, 118.0), Vector2(40.0, 118.0),
		],
	},
	{
		"id": "goober",
		"name": "Goober Dreamland",
		"subtitle": "Gullhaven Pier  •  Blowing Whispy Palm Breeze",
		"tag": "GOOBER-VERSE",
		"music": "tropical",
		"sky_top": Color("2484d6"),
		"sky_bot": Color("a4eaff"),
		"accent": Color("ffcf48"),
		"theme": "goober",
		"solids": [Rect2(-345.0, 145.0, 690.0, 105.0)],
		"plats": [
			{"x": -205.0, "y": 28.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 205.0, "y": 28.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -90.0, "w": 170.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-830.0, -550.0, 1660.0, 1040.0),
		"wind": true,
		"spawns": [
			Vector2(-220.0, 115.0), Vector2(220.0, 115.0), Vector2(-205.0, -5.0), Vector2(205.0, -5.0),
			Vector2(-90.0, 115.0), Vector2(90.0, 115.0), Vector2(0.0, -125.0), Vector2(0.0, 115.0),
		],
	},
	{
		"id": "cloudperch",
		"name": "Cloudperch Sky Deck",
		"subtitle": "Captain Barnaby's Sky-Carrier & Moving Gliders",
		"tag": "DYNAMIC",
		"music": "tropical",
		"sky_top": Color("1c62c4"),
		"sky_bot": Color("f8d6a8"),
		"accent": Color("ff6e42"),
		"theme": "cloudperch",
		"solids": [Rect2(-335.0, 148.0, 670.0, 82.0)],
		"plats": [
			{"x": -185.0, "y": 28.0, "w": 145.0, "ax": 0.0, "ay": 38.0, "spd": 1.35, "ph": 0.0},
			{"x": 185.0, "y": 28.0, "w": 145.0, "ax": 0.0, "ay": 38.0, "spd": 1.35, "ph": 3.14},
			{"x": 0.0, "y": -100.0, "w": 165.0, "ax": 90.0, "ay": 0.0, "spd": 1.05, "ph": 0.5},
		],
		"blast": Rect2(-810.0, -540.0, 1620.0, 1020.0),
		"wind": false,
		"spawns": [
			Vector2(-230.0, 118.0), Vector2(230.0, 118.0), Vector2(-120.0, 118.0), Vector2(120.0, 118.0),
			Vector2(-185.0, -15.0), Vector2(185.0, -15.0), Vector2(0.0, -135.0), Vector2(0.0, 118.0),
		],
	},
	{
		"id": "cantina",
		"name": "Mos Goober Cantina",
		"subtitle": "Twin-Suns Spaceport Rooftop  •  Dual Balcony",
		"tag": "GALAXY",
		"music": "space",
		"sky_top": Color("26183e"),
		"sky_bot": Color("e88a46"),
		"accent": Color("ff923c"),
		"theme": "cantina",
		"solids": [Rect2(-355.0, 145.0, 710.0, 96.0)],
		"plats": [
			{"x": -215.0, "y": 15.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 215.0, "y": 15.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-810.0, -520.0, 1620.0, 995.0),
		"wind": false,
		"spawns": [
			Vector2(-230.0, 115.0), Vector2(230.0, 115.0), Vector2(-215.0, -20.0), Vector2(215.0, -20.0),
			Vector2(-105.0, 115.0), Vector2(105.0, 115.0), Vector2(-290.0, 115.0), Vector2(290.0, 115.0),
		],
	},
	{
		"id": "asteroid",
		"name": "Asteroid B-613",
		"subtitle": "The Little Prince's Rose & Low-G Satellites",
		"tag": "LOW-G FUN",
		"music": "space",
		"sky_top": Color("070c22"),
		"sky_bot": Color("1e2c60"),
		"accent": Color("ff5c7c"),
		"theme": "asteroid",
		"solids": [Rect2(-290.0, 145.0, 580.0, 92.0)],
		"plats": [
			{"x": -180.0, "y": 35.0, "w": 135.0, "ax": 35.0, "ay": 26.0, "spd": 1.15, "ph": 0.0},
			{"x": 180.0, "y": 35.0, "w": 135.0, "ax": 35.0, "ay": 26.0, "spd": 1.15, "ph": 3.14},
			{"x": 0.0, "y": -85.0, "w": 150.0, "ax": 0.0, "ay": 18.0, "spd": 1.4, "ph": 1.57},
		],
		"blast": Rect2(-760.0, -530.0, 1520.0, 1000.0),
		"wind": false,
		"spawns": [
			Vector2(-190.0, 115.0), Vector2(190.0, 115.0), Vector2(-180.0, 0.0), Vector2(180.0, 0.0),
			Vector2(-75.0, 115.0), Vector2(75.0, 115.0), Vector2(0.0, -120.0), Vector2(0.0, 115.0),
		],
	},
	{
		"id": "bioslop_beach",
		"name": "Bioslop Beachfront",
		"subtitle": "Slop Tank Deck  •  Bouncing Ocean Buoys",
		"tag": "BIOSLOP",
		"music": "tropical",
		"sky_top": Color("1a6ed4"),
		"sky_bot": Color("92ecff"),
		"accent": Color("9bff3a"),
		"theme": "bioslop",
		"solids": [Rect2(-350.0, 146.0, 700.0, 92.0)],
		"plats": [
			{"x": -250.0, "y": 40.0, "w": 135.0, "ax": 0.0, "ay": 16.0, "spd": 2.2, "ph": 0.0},
			{"x": 250.0, "y": 40.0, "w": 135.0, "ax": 0.0, "ay": 16.0, "spd": 2.2, "ph": 3.14},
			{"x": 0.0, "y": -45.0, "w": 180.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-820.0, -530.0, 1640.0, 1010.0),
		"wind": false,
		"spawns": [
			Vector2(-240.0, 116.0), Vector2(240.0, 116.0), Vector2(0.0, -78.0), Vector2(-115.0, 116.0),
			Vector2(115.0, 116.0), Vector2(-250.0, 5.0), Vector2(250.0, 5.0), Vector2(0.0, 116.0),
		],
	},
	{
		"id": "shard_spire",
		"name": "Shard of Eternity Spire",
		"subtitle": "Lee Tessler's Twilight Battlements & Fire Beacons",
		"tag": "GRIMDARK",
		"music": "epic",
		"sky_top": Color("0d0a1a"),
		"sky_bot": Color("3a1e38"),
		"accent": Color("ff8832"),
		"theme": "shard",
		"solids": [Rect2(-340.0, 146.0, 680.0, 96.0)],
		"plats": [
			{"x": -205.0, "y": 24.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 205.0, "y": 24.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -92.0, "w": 155.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-800.0, -525.0, 1600.0, 1000.0),
		"wind": false,
		"spawns": [
			Vector2(-220.0, 116.0), Vector2(220.0, 116.0), Vector2(-205.0, -10.0), Vector2(205.0, -10.0),
			Vector2(-95.0, 116.0), Vector2(95.0, 116.0), Vector2(0.0, -126.0), Vector2(0.0, 116.0),
		],
	},
	{
		"id": "temple",
		"name": "Temple of Hy-Slop",
		"subtitle": "Legendary Multi-Level Party Cavern + Fight Club Basement!",
		"tag": "8-PLAYER",
		"music": "fountain",
		"sky_top": Color("1e3a6e"),
		"sky_bot": Color("a4c8ec"),
		"accent": Color("ffe066"),
		"theme": "temple",
		"solids": [
			Rect2(-460.0, 65.0, 920.0, 64.0),   # Upper Grand Temple Deck!
			Rect2(-240.0, 245.0, 480.0, 74.0),  # The Legendary Underground Fight Club Basement!
		],
		"plats": [
			{"x": -340.0, "y": -60.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 340.0, "y": -60.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -140.0, "w": 180.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -295.0, "y": 172.0, "w": 120.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 295.0, "y": 172.0, "w": 120.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1060.0, -600.0, 2120.0, 1180.0),
		"wind": false,
		"spawns": [
			Vector2(-350.0, 32.0), Vector2(350.0, 32.0), Vector2(-120.0, 212.0), Vector2(120.0, 212.0),
			Vector2(-150.0, 32.0), Vector2(150.0, 32.0), Vector2(0.0, -172.0), Vector2(0.0, 212.0),
		],
	},
	{
		"id": "colosseum",
		"name": "8P Mega Colosseum",
		"subtitle": "Colossal 8-Player Chaos Arena  •  5 Platforms",
		"tag": "8-PLAYER",
		"music": "battle",
		"sky_top": Color("201230"),
		"sky_bot": Color("6e2c4c"),
		"accent": Color("ffcf48"),
		"theme": "colosseum",
		"solids": [Rect2(-530.0, 165.0, 1060.0, 105.0)],
		"plats": [
			{"x": -340.0, "y": 40.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": 40.0, "w": 200.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 340.0, "y": 40.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -185.0, "y": -90.0, "w": 170.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 185.0, "y": -90.0, "w": 170.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-1040.0, -590.0, 2080.0, 1110.0),
		"wind": false,
		"spawns": [
			Vector2(-410.0, 130.0), Vector2(410.0, 130.0), Vector2(-340.0, 5.0), Vector2(340.0, 5.0),
			Vector2(-150.0, 130.0), Vector2(150.0, 130.0), Vector2(-185.0, -125.0), Vector2(185.0, -125.0),
		],
	},
	{
		"id": "poke_floats",
		"name": "Poke-Slop Floats",
		"subtitle": "Melee Sky Parade  •  3 Giant Bobbing Balloons!",
		"tag": "CHAOTIC",
		"music": "tropical",
		"sky_top": Color("1a52b8"),
		"sky_bot": Color("ff9cc8"),
		"accent": Color("ff66b2"),
		"theme": "floats",
		"solids": [Rect2(-240.0, 152.0, 480.0, 82.0)],
		"plats": [
			{"x": -240.0, "y": 24.0, "w": 155.0, "ax": 55.0, "ay": 46.0, "spd": 0.95, "ph": 0.0},
			{"x": 240.0, "y": 24.0, "w": 155.0, "ax": 55.0, "ay": 46.0, "spd": 0.85, "ph": 2.1},
			{"x": 0.0, "y": -92.0, "w": 175.0, "ax": 85.0, "ay": 26.0, "spd": 1.1, "ph": 4.2},
		],
		"blast": Rect2(-840.0, -540.0, 1680.0, 1020.0),
		"wind": false,
		"spawns": [
			Vector2(-160.0, 120.0), Vector2(160.0, 120.0), Vector2(-240.0, -10.0), Vector2(240.0, -10.0),
			Vector2(0.0, -125.0), Vector2(-75.0, 120.0), Vector2(75.0, 120.0), Vector2(0.0, 120.0),
		],
	},
	{
		"id": "great_slop",
		"name": "Star-Ship Great Slop",
		"subtitle": "Corneria Battleship  •  Hyperspace Hull & Fin Deck",
		"tag": "CLASSIC",
		"music": "epic",
		"sky_top": Color("070c26"),
		"sky_bot": Color("244a96"),
		"accent": Color("6ceeff"),
		"theme": "starship",
		"solids": [
			Rect2(-400.0, 146.0, 800.0, 86.0),
			Rect2(170.0, 26.0, 190.0, 48.0),
		],
		"plats": [
			{"x": -230.0, "y": 38.0, "w": 175.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": -20.0, "y": -42.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 265.0, "y": -92.0, "w": 150.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-900.0, -550.0, 1800.0, 1040.0),
		"wind": false,
		"spawns": [
			Vector2(-280.0, 114.0), Vector2(250.0, -6.0), Vector2(-110.0, 114.0), Vector2(60.0, 114.0),
			Vector2(-230.0, 4.0), Vector2(-20.0, -76.0), Vector2(265.0, -126.0), Vector2(-20.0, 114.0),
		],
	},
	{
		"id": "slop_castle",
		"name": "Slop Castle Rooftops",
		"subtitle": "Golden Sunset Battlements  •  Twin Turrets & Canopy",
		"tag": "RETRO 64",
		"music": "battle",
		"sky_top": Color("46225a"),
		"sky_bot": Color("ff9e52"),
		"accent": Color("ffe055"),
		"theme": "castle",
		"solids": [Rect2(-380.0, 148.0, 760.0, 96.0)],
		"plats": [
			{"x": -250.0, "y": 14.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 250.0, "y": 14.0, "w": 165.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
			{"x": 0.0, "y": -64.0, "w": 220.0, "ax": 0.0, "ay": 0.0, "spd": 0.0, "ph": 0.0},
		],
		"blast": Rect2(-850.0, -540.0, 1700.0, 1020.0),
		"wind": false,
		"spawns": [
			Vector2(-240.0, 116.0), Vector2(240.0, 116.0), Vector2(-250.0, -20.0), Vector2(250.0, -20.0),
			Vector2(0.0, -98.0), Vector2(-95.0, 116.0), Vector2(95.0, 116.0), Vector2(0.0, 116.0),
		],
	},
	{
		"id": "rainbow_road",
		"name": "Rainbow Road-Slop",
		"subtitle": "Neon Space Highway  •  Prism Track & Star Gliders",
		"tag": "NEON RACE",
		"music": "rainbow",
		"sky_top": Color("050618"),
		"sky_bot": Color("1a1448"),
		"accent": Color("ff5ce6"),
		"theme": "rainbow",
		"solids": [Rect2(-355.0, 146.0, 710.0, 82.0)],
		"plats": [
			{"x": -190.0, "y": 32.0, "w": 150.0, "ax": 48.0, "ay": 0.0, "spd": 1.3, "ph": 0.0},
			{"x": 190.0, "y": 32.0, "w": 150.0, "ax": 48.0, "ay": 0.0, "spd": 1.3, "ph": 3.14},
			{"x": 0.0, "y": -84.0, "w": 170.0, "ax": 0.0, "ay": 22.0, "spd": 1.6, "ph": 0.8},
		],
		"blast": Rect2(-830.0, -535.0, 1660.0, 1015.0),
		"wind": false,
		"spawns": [
			Vector2(-250.0, 114.0), Vector2(250.0, 114.0), Vector2(-120.0, 114.0), Vector2(120.0, 114.0),
			Vector2(-190.0, -2.0), Vector2(190.0, -2.0), Vector2(0.0, -118.0), Vector2(0.0, 114.0),
		],
	},
]


static func count() -> int:
	return STAGES.size()


static func get_stage(idx: int) -> Dictionary:
	return STAGES[posmod(idx, STAGES.size())]


static func platform_rect(pl: Dictionary, t: float, hazards_on: bool = true) -> Rect2:
	var tt := t if hazards_on else 0.0
	var px: float = float(pl["x"]) + (sin(tt * float(pl["spd"]) + float(pl["ph"])) * float(pl["ax"]) if hazards_on else 0.0)
	var py: float = float(pl["y"]) + (cos(tt * float(pl["spd"]) + float(pl["ph"])) * float(pl["ay"]) if hazards_on else 0.0)
	var w: float = float(pl["w"])
	return Rect2(px - w * 0.5, py, w, 14.0)


static func ledges_for(stage: Dictionary) -> Array:
	var out: Array = []
	var solids: Array = stage["solids"]
	for s in solids:
		var r: Rect2 = s
		out.append({"pos": Vector2(r.position.x, r.position.y), "side": -1.0})
		out.append({"pos": Vector2(r.end.x, r.position.y), "side": 1.0})
	return out


static func wind_force(stage: Dictionary, t: float, hazards_on: bool = true) -> float:
	if not hazards_on or not bool(stage.get("wind", false)):
		return 0.0
	var cyc := sin(t * 0.42)
	if absf(cyc) < 0.62:
		return 0.0
	return signf(cyc) * 145.0 * ((absf(cyc) - 0.62) / 0.38)


static func stadium_mode(stage: Dictionary, t: float, hazards_on: bool = true) -> String:
	if not hazards_on or str(stage.get("id", "")) != "stadium":
		return "neutral"
	var modes := ["neutral", "ice", "volcano", "sky"]
	return str(modes[int(floorf(t / 16.0)) % modes.size()])


static func great_slop_cannon_phase(stage: Dictionary, t: float, hazards_on: bool = true) -> Dictionary:
	if not hazards_on or str(stage.get("id", "")) != "great_slop":
		return {"state": "idle", "prog": 0.0}
	var cyc := fmod(t, 11.0)
	if cyc >= 7.5 and cyc < 9.0:
		return {"state": "charge", "prog": (cyc - 7.5) / 1.5}
	elif cyc >= 9.0 and cyc < 9.6:
		return {"state": "fire", "prog": (cyc - 9.0) / 0.6}
	return {"state": "idle", "prog": 0.0}


static func draw_backdrop(c: CanvasItem, stage: Dictionary, vp_size: Vector2, t: float, jumbo_text: String = "") -> void:
	var top: Color = stage["sky_top"]
	var bot: Color = stage["sky_bot"]
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])

	var bands := 36
	var bh := vp_size.y / float(bands) + 1.5
	for i in bands:
		var k := float(i) / float(bands - 1)
		c.draw_rect(Rect2(0.0, float(i) * (vp_size.y / float(bands)), vp_size.x, bh), top.lerp(bot, k), true)

	match theme:
		"space", "asteroid":
			for i in 56:
				var sx := fmod(float(i * 197 + 41) * 13.7, vp_size.x)
				var sy := fmod(float(i * 113 + 29) * 19.3, vp_size.y * 0.88)
				var tw := 0.5 + 0.5 * sin(t * 2.8 + float(i))
				c.draw_circle(Vector2(sx, sy), 1.3 + float(i % 3) * 0.7, Color(1.0, 0.98, 0.9, tw))
			var s_prog := fmod(t * 0.25, 1.0)
			if s_prog < 0.28:
				var sp := Vector2(vp_size.x * (0.15 + s_prog * 2.6), vp_size.y * (0.12 + s_prog * 0.7))
				c.draw_line(sp - Vector2(65.0, 18.0), sp, Color(1, 1, 1, 0.65), 2.4)
			if theme == "space":
				var vc := Vector2(vp_size.x * 0.5, vp_size.y * 0.42)
				c.draw_circle(vc, 240.0, Color(acc.r, acc.g, acc.b, 0.08))
				c.draw_circle(vc, 145.0, Color(0.65, 0.25, 1.0, 0.14))
				for ri in 3:
					var rr := 120.0 + float(ri) * 58.0 + sin(t * 1.4 + float(ri)) * 12.0
					c.draw_arc(vc, rr, t * (0.35 if ri % 2 == 0 else -0.25), t * (0.35 if ri % 2 == 0 else -0.25) + 4.4, 32, Color(acc.r, acc.g, acc.b, 0.22), 3.0)
				# Sweeping cosmic aurora ribbons!
				for ai in 2:
					var rpts := PackedVector2Array()
					for s_i in 18:
						var rx := vp_size.x * float(s_i) / 17.0
						var ry := vp_size.y * (0.28 + float(ai) * 0.24) + sin(float(s_i) * 0.55 + t * (0.9 + float(ai) * 0.4)) * 34.0
						rpts.append(Vector2(rx, ry))
					c.draw_polyline(rpts, Color(0.45, 0.92, 1.0, 0.14) if ai == 0 else Color(0.88, 0.35, 1.0, 0.12), 16.0)
			else:
				var gp := Vector2(vp_size.x * 0.80, vp_size.y * 0.26)
				c.draw_circle(gp, 68.0, Color("3898e8"))
				c.draw_circle(gp + Vector2(-18.0, -12.0), 18.0, Color("5cd458"))
				c.draw_circle(gp + Vector2(22.0, 16.0), 13.0, Color("52c44e"))
				c.draw_arc(gp, 96.0, -0.25, 3.4, 24, Color(1.0, 0.88, 0.58, 0.36), 4.5)
		"fountain":
			# Starry dream sanctuary + glowing twin crystalline waterfalls!
			for i in 44:
				var sx := fmod(float(i * 173 + 19) * 17.3, vp_size.x)
				var sy := fmod(float(i * 97 + 13) * 14.1, vp_size.y * 0.72)
				c.draw_circle(Vector2(sx, sy), 1.5 + float(i % 2), Color(0.82, 0.96, 1.0, 0.4 + 0.5 * sin(t * 3.0 + float(i))))
			c.draw_circle(Vector2(vp_size.x * 0.5, vp_size.y * 0.28), 115.0, Color(0.55, 0.88, 1.0, 0.14))
			c.draw_circle(Vector2(vp_size.x * 0.5, vp_size.y * 0.28), 54.0, Color("e8f8ff"))
			for wx_k in [0.22, 0.78]:
				var wx := vp_size.x * float(wx_k)
				c.draw_rect(Rect2(wx - 28.0, vp_size.y * 0.42, 56.0, vp_size.y * 0.6), Color(0.45, 0.86, 1.0, 0.22), true)
				for ri in 6:
					var ry := fmod(t * 140.0 + float(ri) * 75.0, vp_size.y * 0.6) + vp_size.y * 0.42
					c.draw_line(Vector2(wx - 18.0, ry), Vector2(wx + 18.0, ry), Color(1, 1, 1, 0.35), 3.0)
		"shard":
			# Twilight crimson crescent moon + gothic castle spires!
			var mp := Vector2(vp_size.x * 0.78, vp_size.y * 0.22)
			c.draw_circle(mp, 62.0, Color("ffcf78"))
			c.draw_circle(mp + Vector2(-18.0, -10.0), 54.0, Color("140d22"))
			for i in 7:
				var sx := vp_size.x * (0.08 + float(i) * 0.14)
				var sh := 160.0 + float((i * 37) % 110)
				c.draw_rect(Rect2(sx - 24.0, vp_size.y - sh, 48.0, sh), Color("191224"), true)
				c.draw_colored_polygon(PackedVector2Array([Vector2(sx - 28.0, vp_size.y - sh), Vector2(sx, vp_size.y - sh - 55.0), Vector2(sx + 28.0, vp_size.y - sh)]), Color("120c1c"))
				# Warm glowing cathedral arched window slit!
				c.draw_rect(Rect2(sx - 5.0, vp_size.y - sh + 28.0, 10.0, 24.0), Color(1.0, 0.58, 0.22, 0.42 + 0.18 * sin(t * 4.0 + float(i))), true)
			# Drifting twilight mist bands
			for mi in 4:
				var mx := fmod(t * (18.0 + float(mi) * 6.0) + float(mi) * 380.0, vp_size.x + 360.0) - 180.0
				var my := vp_size.y * (0.68 + float(mi % 2) * 0.12)
				c.draw_rect(Rect2(mx - 140.0, my, 280.0, 26.0), Color(0.55, 0.32, 0.58, 0.10), true)
		"goober", "bioslop":
			c.draw_circle(Vector2(vp_size.x * 0.82, vp_size.y * 0.19), 54.0, Color("fff088"))
			c.draw_circle(Vector2(vp_size.x * 0.82, vp_size.y * 0.19), 82.0, Color(1.0, 0.94, 0.55, 0.22))
			var sea_y := vp_size.y * 0.74
			c.draw_rect(Rect2(0.0, sea_y, vp_size.x, vp_size.y - sea_y), Color("1f76c4"), true)
			for i in 12:
				var wx := fmod(float(i) * 165.0 + t * 26.0, vp_size.x + 120.0) - 60.0
				var wy := sea_y + 16.0 + float(i % 4) * 28.0
				c.draw_line(Vector2(wx, wy), Vector2(wx + 58.0, wy), Color(1, 1, 1, 0.32), 3.0)
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(vp_size.x * 0.06, sea_y), Vector2(vp_size.x * 0.16, sea_y - 62.0), Vector2(vp_size.x * 0.27, sea_y)
			]), Color("4aa06e"))
			if theme == "goober":
				c.draw_rect(Rect2(vp_size.x * 0.15, sea_y - 102.0, 14.0, 46.0), Color("f4f2eb"), true)
				c.draw_rect(Rect2(vp_size.x * 0.15, sea_y - 90.0, 14.0, 12.0), Color("e03c3c"), true)
				c.draw_circle(Vector2(vp_size.x * 0.15 + 7.0, sea_y - 105.0), 7.0, Color("ffe866"))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(vp_size.x * 0.72, sea_y), Vector2(vp_size.x * 0.83, sea_y - 74.0), Vector2(vp_size.x * 0.95, sea_y)
			]), Color("3c8e62"))
		"cloudperch":
			for i in 9:
				var cx := fmod(float(i) * 215.0 + t * (16.0 + float(i % 3) * 8.0), vp_size.x + 260.0) - 130.0
				var cy := vp_size.y * (0.62 + float(i % 3) * 0.12)
				c.draw_circle(Vector2(cx, cy), 56.0, Color(1, 1, 1, 0.36))
				c.draw_circle(Vector2(cx + 42.0, cy + 8.0), 42.0, Color(1, 1, 1, 0.36))
				c.draw_circle(Vector2(cx - 42.0, cy + 10.0), 38.0, Color(1, 1, 1, 0.36))
			var bx := fmod(t * 145.0, vp_size.x + 260.0) - 130.0
			var by := vp_size.y * 0.22 + sin(t * 1.9) * 38.0
			c.draw_line(Vector2(bx - 48.0, by), Vector2(bx - 16.0, by), Color(1, 1, 1, 0.45), 3.0)
			c.draw_rect(Rect2(bx - 16.0, by - 5.0, 32.0, 10.0), Color("d83832"), true)
			c.draw_rect(Rect2(bx - 4.0, by - 13.0, 14.0, 26.0), Color("f5e6c8"), true)
			c.draw_circle(Vector2(bx + 18.0, by), 5.0, Color("ffd43b"))
		"cantina":
			c.draw_circle(Vector2(vp_size.x * 0.24, vp_size.y * 0.30), 50.0, Color("ffd866"))
			c.draw_circle(Vector2(vp_size.x * 0.33, vp_size.y * 0.41), 35.0, Color("ff7c3a"))
			var dune_y := vp_size.y * 0.76
			c.draw_rect(Rect2(0.0, dune_y, vp_size.x, vp_size.y - dune_y), Color("a85c34"), true)
			c.draw_circle(Vector2(vp_size.x * 0.14, dune_y), 48.0, Color("7c4428"))
			c.draw_circle(Vector2(vp_size.x * 0.85, dune_y), 56.0, Color("7c4428"))
			var xw := vp_size.x + 120.0 - fmod(t * 240.0, vp_size.x + 280.0)
			var yw := vp_size.y * 0.20 + sin(t * 2.5) * 18.0
			c.draw_line(Vector2(xw + 18.0, yw), Vector2(xw + 54.0, yw), Color("ff6644"), 3.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(xw - 18.0, yw), Vector2(xw + 14.0, yw - 9.0), Vector2(xw + 14.0, yw + 9.0)]), Color("dce4f2"))
		"stadium":
			for sx in [0.14, 0.86]:
				var px := vp_size.x * float(sx)
				c.draw_line(Vector2(px, vp_size.y), Vector2(px, vp_size.y * 0.16), Color(1, 1, 1, 0.14), 10.0)
				c.draw_circle(Vector2(px, vp_size.y * 0.16), 34.0, Color(acc.r, acc.g, acc.b, 0.2))
				c.draw_circle(Vector2(px, vp_size.y * 0.16), 12.0, Color(1.0, 0.96, 0.8, 0.8))
			var jw := 430.0
			var jh := 112.0
			var jr := Rect2((vp_size.x - jw) * 0.5, vp_size.y * 0.08, jw, jh)
			c.draw_rect(jr.grow(6.0), Color("162034"), true)
			c.draw_rect(jr, Color("0c1828"), true)
			c.draw_rect(jr, acc, false, 3.0)
			var font := ThemeDB.fallback_font
			if font != null:
				c.draw_string(font, Vector2(jr.position.x, jr.position.y + 30.0), "SLOP STADIUM  •  LIVE FEED", HORIZONTAL_ALIGNMENT_CENTER, jw, 15, acc)
				var jt := jumbo_text if jumbo_text != "" else "SUPER SLOP BROS CHAMPIONSHIP"
				c.draw_string(font, Vector2(jr.position.x + 10.0, jr.position.y + 74.0), jt, HORIZONTAL_ALIGNMENT_CENTER, jw - 20.0, 22, Color.WHITE)
			# Cheering stadium crowd wave along bottom horizon!
			var cy_b := vp_size.y - 110.0
			c.draw_rect(Rect2(0.0, cy_b, vp_size.x, 120.0), Color(0.06, 0.10, 0.18, 0.65), true)
			for ci in 28:
				var cx_c := (float(ci) + 0.5) * (vp_size.x / 28.0)
				var ch_h := absf(sin(t * 7.0 + float(ci) * 0.55)) * 11.0
				c.draw_circle(Vector2(cx_c, cy_b + 8.0 - ch_h), 11.0, Color(0.11, 0.17, 0.28, 0.85))
		"colosseum":
			var arch_y := vp_size.y * 0.72
			c.draw_rect(Rect2(0.0, arch_y, vp_size.x, vp_size.y - arch_y), Color("3c1c30"), true)
			for i in 10:
				var ax := float(i) * (vp_size.x / 10.0) + 24.0
				c.draw_rect(Rect2(ax, arch_y - 95.0, 96.0, 95.0), Color("4e263c"), true)
				c.draw_circle(Vector2(ax + 48.0, arch_y - 45.0), 28.0, Color("241022"))
				var hop := absf(sin(t * 6.0 + float(i) * 1.3)) * 10.0
				c.draw_circle(Vector2(ax + 36.0, arch_y - 16.0 - hop), 8.0, Color("1a0d1a"))
				c.draw_circle(Vector2(ax + 60.0, arch_y - 16.0 - absf(cos(t * 5.5 + float(i))) * 10.0), 8.0, Color("1a0d1a"))
			for sx in [0.16, 0.84]:
				var px := vp_size.x * float(sx)
				c.draw_line(Vector2(px, vp_size.y), Vector2(px, vp_size.y * 0.18), Color(1, 1, 1, 0.14), 10.0)
				c.draw_circle(Vector2(px, vp_size.y * 0.18), 28.0 + sin(t * 9.0) * 4.0, Color("ff9232") * Color(1, 1, 1, 0.28))
				c.draw_circle(Vector2(px, vp_size.y * 0.18), 11.0, Color("ffe875"))
		"temple":
			# High sunlit clouds + majestic distant castle mountains
			for i in 8:
				var cx := fmod(float(i) * 240.0 + t * 9.0, vp_size.x + 260.0) - 130.0
				var cy := vp_size.y * (0.22 + float(i % 3) * 0.14)
				c.draw_circle(Vector2(cx, cy), 48.0, Color(1, 1, 1, 0.34))
				c.draw_circle(Vector2(cx + 38.0, cy + 8.0), 36.0, Color(1, 1, 1, 0.34))
		"floats":
			# Pastel sunset parade sky with drifting confetti clouds + giant background balloons!
			for i in 10:
				var cx := fmod(float(i) * 210.0 + t * (14.0 + float(i % 3) * 7.0), vp_size.x + 240.0) - 120.0
				var cy := vp_size.y * (0.58 + float(i % 3) * 0.14)
				c.draw_circle(Vector2(cx, cy), 52.0, Color(1.0, 0.92, 0.96, 0.35))
				c.draw_circle(Vector2(cx + 42.0, cy + 8.0), 38.0, Color(1.0, 0.92, 0.96, 0.35))
			for bi in 3:
				var bx := vp_size.x * (0.18 + float(bi) * 0.32) + sin(t * 0.9 + float(bi) * 2.0) * 32.0
				var by := vp_size.y * (0.26 + float(bi % 2) * 0.16) + cos(t * 1.2 + float(bi)) * 18.0
				var bcol: Color = [Color("ff80b8"), Color("ffe055"), Color("6ceeff")][bi]
				c.draw_circle(Vector2(bx, by), 44.0, Color(bcol.r, bcol.g, bcol.b, 0.34))
				c.draw_line(Vector2(bx, by + 44.0), Vector2(bx, by + 94.0), Color(1, 1, 1, 0.28), 2.0)
		"starship":
			# Hyperspace streaking star lines + distant mothership fleet!
			for i in 48:
				var sx := vp_size.x - fmod(t * (280.0 + float(i % 5) * 95.0) + float(i * 91), vp_size.x + 140.0) + 70.0
				var sy := fmod(float(i * 137 + 23) * 17.0, vp_size.y)
				c.draw_line(Vector2(sx, sy), Vector2(sx + 28.0 + float(i % 4) * 14.0, sy), Color(0.75, 0.94, 1.0, 0.55), 2.0)
			var py_pl := Vector2(vp_size.x * 0.16, vp_size.y * 0.72)
			c.draw_circle(py_pl, 115.0, Color("2e6ec8"))
			c.draw_circle(py_pl + Vector2(-28.0, -24.0), 38.0, Color("56b868"))
		"castle":
			# Dramatic golden-orange setting sun + distant castle wall battlements!
			var sun_p := Vector2(vp_size.x * 0.5, vp_size.y * 0.44)
			c.draw_circle(sun_p, 115.0, Color(1.0, 0.72, 0.32, 0.22))
			c.draw_circle(sun_p, 66.0, Color("ffd466"))
			var cy_w := vp_size.y * 0.76
			c.draw_rect(Rect2(0.0, cy_w, vp_size.x, vp_size.y - cy_w), Color("3c243a"), true)
			for i in 14:
				var bx := float(i) * (vp_size.x / 14.0)
				c.draw_rect(Rect2(bx + 12.0, cy_w - 28.0, 48.0, 28.0), Color("3c243a"), true)
		"rainbow":
			# Deep neon starfield + giant prism rainbow arch sweeping across the sky!
			for i in 64:
				var sx := fmod(float(i * 193 + 31) * 11.3, vp_size.x)
				var sy := fmod(float(i * 127 + 19) * 17.9, vp_size.y * 0.92)
				var rc_s := Color.from_hsv(fmod(t * 0.4 + float(i) * 0.08, 1.0), 0.75, 1.0)
				c.draw_circle(Vector2(sx, sy), 1.8 + float(i % 3) * 0.8, Color(rc_s.r, rc_s.g, rc_s.b, 0.65))
			var arch_c := Vector2(vp_size.x * 0.5, vp_size.y * 0.95)
			for ri in 6:
				var col_r := Color.from_hsv(fmod(float(ri) / 6.0 + t * 0.18, 1.0), 0.88, 1.0)
				c.draw_arc(arch_c, vp_size.x * 0.44 - float(ri) * 16.0, PI * 1.05, PI * 1.95, 40, Color(col_r.r, col_r.g, col_r.b, 0.24), 14.0)
		_:
			# Radiant golden-twilight Battlefield sun halo + sculpted fluted temple pillars!
			var bf_c := Vector2(vp_size.x * 0.5, vp_size.y * 0.25)
			c.draw_circle(bf_c, 165.0, Color(acc.r, acc.g, acc.b, 0.08))
			c.draw_circle(bf_c, 112.0, Color(acc.r, acc.g, acc.b, 0.16))
			c.draw_circle(bf_c, 68.0, Color(1.0, 0.94, 0.72, 0.24))
			c.draw_arc(bf_c, 92.0, 0.0, TAU, 36, Color(acc.r, acc.g, acc.b, 0.28), 2.6)
			for px_k in [0.14, 0.86]:
				var px := vp_size.x * float(px_k)
				c.draw_rect(Rect2(px - 22.0, vp_size.y * 0.42, 44.0, 175.0), Color(0.20, 0.28, 0.50, 0.45), true)
				c.draw_line(Vector2(px - 9.0, vp_size.y * 0.43), Vector2(px - 9.0, vp_size.y * 0.42 + 170.0), Color(0.45, 0.58, 0.88, 0.25), 3.0)
				c.draw_line(Vector2(px + 9.0, vp_size.y * 0.43), Vector2(px + 9.0, vp_size.y * 0.42 + 170.0), Color(0.10, 0.14, 0.28, 0.35), 3.0)
				c.draw_rect(Rect2(px - 32.0, vp_size.y * 0.40, 64.0, 16.0), Color(0.36, 0.48, 0.76, 0.58), true)
				c.draw_line(Vector2(px - 32.0, vp_size.y * 0.40), Vector2(px + 32.0, vp_size.y * 0.40), Color(acc.r, acc.g, acc.b, 0.42), 2.5)
			for i in 7:
				var cx := fmod(float(i) * 265.0 + t * 12.0, vp_size.x + 220.0) - 110.0
				var cy := vp_size.y * 0.72 + float(i % 2) * 45.0
				c.draw_circle(Vector2(cx, cy), 48.0, Color(0.95, 0.96, 1.0, 0.20))
				c.draw_circle(Vector2(cx + 38.0, cy + 6.0), 36.0, Color(0.95, 0.96, 1.0, 0.20))
				c.draw_circle(Vector2(cx - 34.0, cy + 10.0), 32.0, Color(0.95, 0.96, 1.0, 0.16))
				c.draw_arc(Vector2(cx, cy), 48.0, PI * 1.15, PI * 1.85, 14, Color(acc.r, acc.g, acc.b, 0.24), 2.5)


static func draw_stage_world(c: CanvasItem, stage: Dictionary, t: float, hazards_on: bool = true) -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var solids: Array = stage["solids"]
	var plats: Array = stage["plats"]
	var ink := Color("121520")

	var br: Rect2 = stage["blast"]
	c.draw_rect(br, Color(1.0, 0.32, 0.32, 0.18), false, 3.0)

	var main_r: Rect2 = solids[0]
	match theme:
		"goober":
			var tx := 0.0
			var ty := main_r.position.y
			c.draw_rect(Rect2(tx - 22.0, ty - 155.0, 44.0, 155.0), Color("8a552c"), true)
			c.draw_rect(Rect2(tx - 22.0, ty - 155.0, 44.0, 155.0), ink, false, 2.5)
			var wf := wind_force(stage, t, hazards_on)
			var sway := wf * 0.12 + sin(t * 2.2) * 5.0
			for ox in [-58.0, -28.0, 0.0, 28.0, 58.0]:
				c.draw_circle(Vector2(tx + float(ox) + sway, ty - 165.0 + absf(float(ox)) * 0.22), 34.0, Color("38b44c"))
			c.draw_circle(Vector2(tx - 9.0, ty - 88.0), 5.0, ink)
			c.draw_circle(Vector2(tx + 9.0, ty - 88.0), 5.0, ink)
			c.draw_circle(Vector2(tx + signf(wf) * 4.0, ty - 68.0), 8.0 if absf(wf) > 5.0 else 4.5, ink)
		"bioslop":
			# Parked Green SLOP TANK silhouette with animated tracking turret barrel!
			var ty := main_r.position.y
			c.draw_rect(Rect2(-64.0, ty - 34.0, 128.0, 26.0), Color("2c4a24"), true)
			c.draw_rect(Rect2(-46.0, ty - 56.0, 92.0, 24.0), Color("4ea836"), true)
			c.draw_rect(Rect2(-46.0, ty - 56.0, 92.0, 24.0), ink, false, 2.0)
			var barrel_ang := sin(t * 1.4) * 0.22
			var btip := Vector2(30.0, ty - 46.0) + Vector2(cos(barrel_ang) * 58.0, -10.0 + sin(barrel_ang) * 28.0)
			c.draw_line(Vector2(30.0, ty - 46.0), btip, ink, 13.0)
			c.draw_line(Vector2(30.0, ty - 46.0), btip, Color("367a26"), 9.0)
			for wx in [-46.0, -16.0, 16.0, 46.0]:
				c.draw_circle(Vector2(float(wx), ty - 10.0), 11.0, Color("1a221c"))
				c.draw_circle(Vector2(float(wx), ty - 10.0), 4.5, Color("6c8066"))
		"shard":
			# Flickering Twin Fire Beacons + rising ember sparks on Shard of Eternity Spire!
			var ty := main_r.position.y
			for bx in [-265.0, 265.0]:
				var px := float(bx)
				c.draw_rect(Rect2(px - 14.0, ty - 70.0, 28.0, 70.0), Color("342e42"), true)
				c.draw_rect(Rect2(px - 22.0, ty - 78.0, 44.0, 12.0), Color("4c445e"), true)
				var fl := sin(t * 14.0 + px) * 5.0
				c.draw_circle(Vector2(px, ty - 92.0 + fl * 0.4), 28.0, Color(1.0, 0.45, 0.14, 0.30))
				c.draw_colored_polygon(PackedVector2Array([Vector2(px - 15.0, ty - 80.0), Vector2(px + fl * 0.7, ty - 118.0), Vector2(px + 15.0, ty - 80.0)]), Color("ff581c"))
				c.draw_colored_polygon(PackedVector2Array([Vector2(px - 8.0, ty - 82.0), Vector2(px + fl * 0.4, ty - 106.0), Vector2(px + 8.0, ty - 82.0)]), Color("ffe866"))
				for sp_i in 3:
					var sp_p := fmod(t * 1.4 + float(sp_i) * 0.33 + absf(px) * 0.01, 1.0)
					c.draw_circle(Vector2(px + sin(t * 7.0 + float(sp_i) * 2.0) * 12.0, ty - 92.0 - sp_p * 72.0), 2.8 * (1.0 - sp_p), Color(1.0, 0.85, 0.35, 1.0 - sp_p))
		"fountain":
			# Shimmering central water fountain column + cascading side-platform waterfalls!
			var ty := main_r.position.y
			c.draw_rect(Rect2(-24.0, ty - 92.0, 48.0, 92.0), Color(0.55, 0.92, 1.0, 0.38), true)
			c.draw_rect(Rect2(-12.0, ty - 92.0, 24.0, 92.0), Color(0.88, 0.98, 1.0, 0.28), true)
			c.draw_rect(Rect2(-38.0, ty - 14.0, 76.0, 14.0), Color("9af6ff"), true)
			for bi in 7:
				var fy := ty - fmod(t * 86.0 + float(bi) * 16.0, 98.0)
				c.draw_circle(Vector2(sin(t * 5.0 + float(bi)) * 16.0, fy), 5.5, Color(0.88, 0.99, 1.0, 0.72))
			for si in 6:
				var sph := fmod(t * 1.2 + float(si) * 0.17, 1.0)
				var sdir := -1.0 if si % 2 == 0 else 1.0
				var spx := sdir * (16.0 + sph * 52.0)
				var spy := ty - 86.0 + sph * sph * 86.0 - sph * 18.0
				c.draw_circle(Vector2(spx, spy), 3.6 * (1.0 - sph * 0.4), Color(0.82, 0.98, 1.0, (1.0 - sph) * 0.76))
			# Shimmering waterfall ribbons cascading from the rising/sinking side platforms!
			for pi_f in mini(2, plats.size()):
				var pfr := platform_rect(plats[pi_f], t, hazards_on)
				var wh := maxf(0.0, ty - pfr.end.y)
				if wh > 4.0:
					c.draw_rect(Rect2(pfr.position.x + 24.0, pfr.end.y, pfr.size.x - 48.0, wh), Color(0.45, 0.88, 1.0, 0.22), true)
					for wi in 3:
						var wy := pfr.end.y + fmod(t * 120.0 + float(wi) * 32.0, wh)
						c.draw_line(Vector2(pfr.position.x + 32.0, wy), Vector2(pfr.end.x - 32.0, wy), Color(1.0, 1.0, 1.0, 0.42), 2.4)
					c.draw_circle(Vector2(pfr.get_center().x, ty - 2.0), 18.0 + sin(t * 10.0 + float(pi_f)) * 4.0, Color(0.75, 0.96, 1.0, 0.35))
		"temple":
			# Ornate carved stone pillars + glowing Triforce-Slop crest in the Fight Club Basement!
			for px in [-200.0, 200.0]:
				var pxf := float(px)
				c.draw_rect(Rect2(pxf - 18.0, 125.0, 36.0, 122.0), Color("585468"), true)
				c.draw_rect(Rect2(pxf - 24.0, 125.0, 48.0, 12.0), Color("88829a"), true)
				c.draw_rect(Rect2(pxf - 24.0, 234.0, 48.0, 12.0), Color("88829a"), true)
				c.draw_line(Vector2(pxf - 6.0, 138.0), Vector2(pxf - 6.0, 232.0), Color(0, 0, 0, 0.25), 2.0)
				c.draw_line(Vector2(pxf + 6.0, 138.0), Vector2(pxf + 6.0, 232.0), Color(0, 0, 0, 0.25), 2.0)
			# Glowing ancient crest emblem on basement wall!
			var cp := Vector2(0.0, 186.0)
			var gp_a := 0.34 + 0.16 * sin(t * 2.8)
			c.draw_circle(cp, 34.0, Color(1.0, 0.88, 0.35, gp_a * 0.45))
			for tri_off in [Vector2(0.0, -14.0), Vector2(-13.0, 8.0), Vector2(13.0, 8.0)]:
				var tc := cp + (tri_off as Vector2)
				c.draw_colored_polygon(PackedVector2Array([tc + Vector2(0.0, -11.0), tc + Vector2(-11.0, 9.0), tc + Vector2(11.0, 9.0)]), Color(1.0, 0.88, 0.35, gp_a))
		"asteroid":
			var rx := 0.0
			var ry := main_r.position.y
			c.draw_line(Vector2(rx, ry), Vector2(rx, ry - 44.0), Color("46b848"), 3.5)
			c.draw_circle(Vector2(rx, ry - 48.0), 10.0, Color("ff3458"))
			c.draw_circle(Vector2(rx - 3.0, ry - 50.0), 4.0, Color("ff809a"))
			c.draw_arc(Vector2(rx, ry - 32.0), 26.0, PI, TAU, 16, Color(0.75, 0.92, 1.0, 0.55), 2.5)
			c.draw_line(Vector2(rx - 26.0, ry - 32.0), Vector2(rx - 26.0, ry), Color(0.75, 0.92, 1.0, 0.5), 2.2)
			c.draw_line(Vector2(rx + 26.0, ry - 32.0), Vector2(rx + 26.0, ry), Color(0.75, 0.92, 1.0, 0.5), 2.2)
		"cantina":
			var sr := Rect2(-120.0, main_r.position.y - 120.0, 240.0, 42.0)
			c.draw_rect(sr, Color(0.14, 0.08, 0.22, 0.72), true)
			c.draw_rect(sr, Color("ff7832"), false, 3.0)
			var font := ThemeDB.fallback_font
			if font != null:
				c.draw_string(font, Vector2(sr.position.x, sr.position.y + 28.0), "MOS GOOBER CANTINA", HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 18, Color("ffba42"))
		"starship":
			# Star-Ship Great Slop blazing twin thrusters & nose plasma cannon (w/ telegraphed laser!)
			c.draw_circle(Vector2(main_r.end.x + 18.0, main_r.get_center().y), 24.0 + sin(t * 24.0) * 5.0, Color(0.35, 0.86, 1.0, 0.65))
			c.draw_circle(Vector2(main_r.end.x + 26.0, main_r.get_center().y), 13.0, Color.WHITE)
			var muz := Vector2(main_r.position.x - 54.0, main_r.position.y + 29.0)
			c.draw_rect(Rect2(main_r.position.x - 54.0, main_r.position.y + 18.0, 56.0, 22.0), Color("526484"), true)
			var cph := great_slop_cannon_phase(stage, t, hazards_on)
			var cst: String = str(cph["state"])
			if cst == "charge":
				var cpr: float = float(cph["prog"])
				c.draw_line(muz, muz + Vector2(-560.0, 0.0), Color(1.0, 0.72, 0.18, 0.35 + cpr * 0.55), 3.0 + cpr * 6.0)
				c.draw_circle(muz, 14.0 + cpr * 18.0, Color(1.0, 0.78, 0.24, 0.7))
				c.draw_circle(muz, 8.0 + cpr * 8.0, Color.WHITE)
			elif cst == "fire":
				c.draw_line(muz, muz + Vector2(-620.0, 0.0), Color(0.35, 0.92, 1.0, 0.55), 44.0)
				c.draw_line(muz, muz + Vector2(-620.0, 0.0), Color("7ceeff"), 24.0)
				c.draw_line(muz, muz + Vector2(-620.0, 0.0), Color.WHITE, 11.0)
				c.draw_circle(muz, 26.0, Color.WHITE)
			else:
				c.draw_circle(muz, 10.0 + sin(t * 8.0) * 3.0, Color("6ceeff"))
		"stadium":
			var smode := stadium_mode(stage, t, hazards_on)
			if smode == "volcano":
				# Glowing thermal magma vent in center of Slop Stadium!
				c.draw_rect(Rect2(-115.0, main_r.position.y - 160.0, 230.0, 160.0), Color(1.0, 0.34, 0.10, 0.14), true)
				for vi in 8:
					var vp_p := fmod(t * 1.4 + float(vi) * 0.13, 1.0)
					var vx := -95.0 + float(vi) * 27.0 + sin(t * 6.0 + float(vi)) * 8.0
					c.draw_circle(Vector2(vx, main_r.position.y - vp_p * 175.0), 5.0 * (1.0 - vp_p * 0.5), Color(1.0, 0.65, 0.22, 1.0 - vp_p))
			elif smode == "ice":
				for si in 14:
					var sx := -360.0 + float(si) * 55.0 + sin(t * 2.2 + float(si)) * 18.0
					var sy := -220.0 + fmod(t * 95.0 + float(si * 43), 370.0)
					c.draw_circle(Vector2(sx, sy), 3.6, Color(0.84, 0.96, 1.0, 0.72))
			elif smode == "sky":
				for wi in 10:
					var wx := -320.0 + float(wi) * 72.0
					var wy := main_r.position.y - fmod(t * 175.0 + float(wi * 51), 320.0)
					c.draw_line(Vector2(wx, wy), Vector2(wx, wy - 38.0), Color(0.65, 0.94, 1.0, 0.36), 3.2)
		"castle":
			# Twin Castle Turrets with crimson fluttering banners!
			var ty := main_r.position.y
			for bx in [-260.0, 260.0]:
				var px := float(bx)
				c.draw_rect(Rect2(px - 26.0, ty - 130.0, 52.0, 130.0), Color("6a5c72"), true)
				c.draw_rect(Rect2(px - 32.0, ty - 144.0, 64.0, 16.0), Color("867690"), true)
				c.draw_rect(Rect2(px - 10.0, ty - 106.0, 20.0, 62.0), Color("df3638"), true)
				c.draw_circle(Vector2(px, ty - 78.0), 6.0, Color("ffe055"))

	for s in solids:
		var r: Rect2 = s
		var under := PackedVector2Array([
			Vector2(r.position.x + 14.0, r.end.y - 6.0),
			Vector2(r.end.x - 14.0, r.end.y - 6.0),
			Vector2(r.end.x - minf(95.0, r.size.x * 0.2), r.end.y + 72.0),
			Vector2(r.get_center().x, r.end.y + 98.0),
			Vector2(r.position.x + minf(95.0, r.size.x * 0.2), r.end.y + 72.0),
		])
		var under_col := Color("2b344c")
		var top_col := Color("58b84c")
		var body_col := Color("46506c")
		match theme:
			"space":
				top_col = Color("6ae4ff"); body_col = Color("242646"); under_col = Color("171630")
			"fountain":
				top_col = Color("86e8ff"); body_col = Color("3a3872"); under_col = Color("24204c")
			"goober", "bioslop":
				top_col = Color("f0cf7a"); body_col = Color("8a5832"); under_col = Color("5c3a20")
			"cloudperch":
				top_col = Color("d8563c"); body_col = Color("8c725a"); under_col = Color("5a483a")
			"cantina":
				top_col = Color("e2aa68"); body_col = Color("9c6440"); under_col = Color("6b422a")
			"asteroid":
				top_col = Color("c87686"); body_col = Color("5a4668"); under_col = Color("342842")
			"stadium":
				var sm_t := stadium_mode(stage, t, hazards_on)
				if sm_t == "ice":
					top_col = Color("8cecff"); body_col = Color("3a5476"); under_col = Color("243652")
				elif sm_t == "volcano":
					top_col = Color("ff6228"); body_col = Color("522e2a"); under_col = Color("321a18")
				elif sm_t == "sky":
					top_col = Color("9effec"); body_col = Color("345a6e"); under_col = Color("203c4c")
				else:
					top_col = Color("4cd858"); body_col = Color("3a4a64"); under_col = Color("242e42")
			"colosseum":
				top_col = Color("e6c88a"); body_col = Color("7a5846"); under_col = Color("4c342a")
			"shard":
				top_col = Color("6c627e"); body_col = Color("322c42"); under_col = Color("1e182a")
			"temple":
				top_col = Color("d8cfa8"); body_col = Color("747082"); under_col = Color("484458")
			"floats":
				top_col = Color("ff80c4"); body_col = Color("64468a"); under_col = Color("3c285a")
			"starship":
				top_col = Color("86d8ff"); body_col = Color("425270"); under_col = Color("263046")
			"castle":
				top_col = Color("d8c494"); body_col = Color("6e5e74"); under_col = Color("46384c")
			"rainbow":
				top_col = Color.from_hsv(fmod(t * 0.35, 1.0), 0.85, 1.0); body_col = Color("262252"); under_col = Color("161238")

		if (theme != "temple" or r == solids[solids.size() - 1]) and not (theme == "starship" and r != main_r):
			# Faceted 3D-shaded floating island underside with left light & right shadow facets!
			c.draw_colored_polygon(under, under_col)
			var u_left := PackedVector2Array([under[0], Vector2(r.get_center().x, r.end.y - 6.0), under[3], under[4]])
			var u_right := PackedVector2Array([Vector2(r.get_center().x, r.end.y - 6.0), under[1], under[2], under[3]])
			c.draw_colored_polygon(u_left, under_col.lightened(0.14))
			c.draw_colored_polygon(u_right, under_col.darkened(0.20))
			c.draw_polyline(PackedVector2Array([under[0], under[4], under[3], under[2], under[1]]), ink, 3.0)
		elif theme == "starship" and r != main_r:
			# Sleek angled wing-fin strut joining the upper Star-Ship fin deck to the main hull!
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(r.position.x + 22.0, r.end.y - 2.0), Vector2(r.end.x - 10.0, r.end.y - 2.0),
				Vector2(r.end.x - 24.0, main_r.position.y + 4.0), Vector2(r.position.x + 56.0, main_r.position.y + 4.0),
			]), Color("2a364e"))
		c.draw_rect(r.grow(3.0), ink, true)
		c.draw_rect(r, body_col, true)
		# Architectural deck bevels, recessed masonry/hull ribs, and bottom shadow lip!
		c.draw_rect(Rect2(r.position.x, r.end.y - 16.0, r.size.x, 16.0), body_col.darkened(0.24), true)
		var rib_n := maxi(3, int(r.size.x / 115.0))
		for ri_b in range(1, rib_n):
			var rx_b := r.position.x + r.size.x * float(ri_b) / float(rib_n)
			c.draw_line(Vector2(rx_b, r.position.y + 20.0), Vector2(rx_b, r.end.y - 4.0), body_col.darkened(0.32), 2.5)
			c.draw_line(Vector2(rx_b + 2.5, r.position.y + 20.0), Vector2(rx_b + 2.5, r.end.y - 4.0), body_col.lightened(0.12), 1.5)
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 18.0), top_col, true)
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.0), top_col.lightened(0.26), true)
		if theme == "fountain":
			# Shimmering starlit reflection glints across the Fountain of Slop water surface!
			for gl in 6:
				var gx := r.position.x + 40.0 + fmod(float(gl) * 98.0 + t * 22.0, maxf(40.0, r.size.x - 80.0))
				c.draw_line(Vector2(gx, r.position.y + 7.0), Vector2(gx + 26.0, r.position.y + 7.0), Color(1.0, 1.0, 1.0, 0.55), 2.4)
		if theme == "rainbow":
			for ri in 6:
				var rw := r.size.x / 6.0
				var rcol := Color.from_hsv(fmod(float(ri) / 6.0 + t * 0.45, 1.0), 0.92, 1.0)
				c.draw_rect(Rect2(r.position.x + float(ri) * rw, r.position.y, rw + 1.0, 18.0), rcol, true)
			if hazards_on:
				# Glowing Turbo Boost Chevron Pads on outer edges of Rainbow Road!
				for bpad in [[-230.0, 1.0], [230.0, -1.0]]:
					var bx_p: float = float(bpad[0])
					var bdir: float = float(bpad[1])
					for ci in 3:
						var cx_p := bx_p + (float(ci) - 1.0) * 18.0 * bdir + fmod(t * 40.0, 12.0) * bdir
						var cy_p := r.position.y + 9.0
						c.draw_polyline(PackedVector2Array([
							Vector2(cx_p - 6.0 * bdir, cy_p - 5.5), Vector2(cx_p + 5.0 * bdir, cy_p), Vector2(cx_p - 6.0 * bdir, cy_p + 5.5),
						]), Color.WHITE, 3.0)
		c.draw_line(Vector2(r.position.x, r.position.y + 18.0), Vector2(r.end.x, r.position.y + 18.0), ink, 2.5)
		var pulse := 0.68 + 0.32 * sin(t * 3.5)
		var crest_r := Rect2(r.get_center().x - 52.0, r.position.y + 32.0, 104.0, 16.0)
		c.draw_rect(crest_r.grow(2.0), ink, true)
		c.draw_rect(crest_r, Color(acc.r, acc.g, acc.b, pulse), true)
		c.draw_rect(Rect2(crest_r.position.x + 6.0, crest_r.position.y + 3.0, crest_r.size.x - 12.0, 4.0), Color(1, 1, 1, 0.55), true)
		# Crisp Melee Ledge-Grab Corner Brackets (makes edgeguard sweetspots immediately readable!)
		for side_l in [-1.0, 1.0]:
			var sl_f: float = float(side_l)
			var lx: float = r.position.x if sl_f < 0.0 else r.end.x
			var l_in: float = -sl_f
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(lx, r.position.y), Vector2(lx + l_in * 24.0, r.position.y),
				Vector2(lx + l_in * 14.0, r.position.y + 18.0), Vector2(lx, r.position.y + 24.0),
			]), acc)
			c.draw_circle(Vector2(lx + l_in * 5.0, r.position.y + 8.0), 4.2, Color.WHITE)

	if theme == "cloudperch":
		for prop_p in [Vector2(main_r.position.x + 80.0, main_r.end.y + 38.0), Vector2(0.0, main_r.end.y + 92.0), Vector2(main_r.end.x - 80.0, main_r.end.y + 38.0)]:
			var pp: Vector2 = prop_p
			var bw := 42.0 * absf(cos(t * 18.0 + pp.x))
			c.draw_line(pp - Vector2(bw, 0.0), pp + Vector2(bw, 0.0), Color("ffe070"), 7.0)
			c.draw_circle(pp, 8.0, Color("b87838"))
			c.draw_circle(pp, 4.0, Color("fff0a0"))

	for pl in plats:
		var pr := platform_rect(pl, t, hazards_on)
		c.draw_rect(Rect2(pr.position.x + 6.0, pr.end.y + 1.0, pr.size.x - 12.0, 6.0), Color(0, 0, 0, 0.24), true)
		c.draw_rect(pr.grow(2.2), ink, true)
		c.draw_rect(pr, Color("34405c"), true)
		c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 6.0), acc, true)
		c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y + 1.0, pr.size.x - 4.0, 2.0), Color(1, 1, 1, 0.65), true)
		c.draw_circle(Vector2(pr.position.x + 4.0, pr.position.y + 7.0), 3.0, acc.lightened(0.2))
		c.draw_circle(Vector2(pr.end.x - 4.0, pr.position.y + 7.0), 3.0, acc.lightened(0.2))
		for k in 3:
			var cx := pr.position.x + pr.size.x * (0.25 + float(k) * 0.25)
			c.draw_line(Vector2(cx - 5.0, pr.position.y + 8.0), Vector2(cx, pr.position.y + 11.5), Color(1, 1, 1, 0.55), 1.7)
			c.draw_line(Vector2(cx, pr.position.y + 11.5), Vector2(cx + 5.0, pr.position.y + 8.0), Color(1, 1, 1, 0.55), 1.7)

	var wf2 := wind_force(stage, t, hazards_on)
	if absf(wf2) > 5.0:
		var dir := signf(wf2)
		for i in 8:
			var sx := fmod(float(i * 190) + t * dir * 320.0 + 1600.0, 1100.0) - 550.0
			var sy := -180.0 + float(i) * 52.0
			c.draw_line(Vector2(sx, sy), Vector2(sx + dir * 80.0, sy), Color(1, 1, 1, 0.36), 2.8)


static func draw_thumbnail(c: CanvasItem, stage: Dictionary, rect: Rect2) -> void:
	var top: Color = stage["sky_top"]
	var bot: Color = stage["sky_bot"]
	var acc: Color = stage["accent"]
	var theme: String = str(stage.get("theme", "battlefield"))
	var bands := 6
	var bh := rect.size.y / float(bands) + 1.0
	for bi in bands:
		var k := float(bi) / float(bands - 1)
		c.draw_rect(Rect2(rect.position.x, rect.position.y + float(bi) * (rect.size.y / float(bands)), rect.size.x, bh), top.lerp(bot, k), true)
	# Miniature iconic celestial/theme accent in each stage card!
	var cc := rect.get_center()
	match theme:
		"space", "rainbow", "starship", "asteroid":
			for si in 10:
				var sx := rect.position.x + fmod(float(si * 73 + 17), rect.size.x - 8.0) + 4.0
				var sy := rect.position.y + fmod(float(si * 41 + 9), rect.size.y * 0.65) + 4.0
				c.draw_circle(Vector2(sx, sy), 1.3, Color(1, 1, 1, 0.7))
			if theme == "space":
				c.draw_arc(cc + Vector2(0.0, -6.0), rect.size.y * 0.34, 0.0, TAU, 18, Color(acc.r, acc.g, acc.b, 0.35), 2.2)
			elif theme == "rainbow":
				c.draw_arc(Vector2(cc.x, rect.end.y), rect.size.x * 0.38, PI * 1.1, PI * 1.9, 18, Color(1.0, 0.45, 0.9, 0.35), 4.0)
		"fountain":
			c.draw_circle(Vector2(cc.x, rect.position.y + rect.size.y * 0.32), 14.0, Color(0.85, 0.97, 1.0, 0.72))
		"goober", "bioslop", "castle":
			c.draw_circle(Vector2(rect.end.x - 36.0, rect.position.y + 28.0), 13.0, Color(1.0, 0.92, 0.55, 0.78))
		"cantina":
			c.draw_circle(Vector2(rect.position.x + 56.0, rect.position.y + 30.0), 12.0, Color("ffd866"))
			c.draw_circle(Vector2(rect.position.x + 76.0, rect.position.y + 42.0), 8.5, Color("ff7c3a"))
		"stadium":
			c.draw_rect(Rect2(cc.x - 32.0, rect.position.y + 12.0, 64.0, 20.0), Color("0c1828"), true)
			c.draw_rect(Rect2(cc.x - 32.0, rect.position.y + 12.0, 64.0, 20.0), acc, false, 1.5)
		"shard":
			c.draw_circle(Vector2(rect.end.x - 38.0, rect.position.y + 26.0), 12.0, Color("ffcf78"))
			c.draw_circle(Vector2(rect.end.x - 42.0, rect.position.y + 24.0), 10.0, top)
		_:
			c.draw_circle(Vector2(cc.x, rect.position.y + rect.size.y * 0.32), 20.0, Color(acc.r, acc.g, acc.b, 0.25))
	var sc := rect.size.x / 1240.0
	var org := rect.get_center() + Vector2(0.0, 2.0)
	for s in stage["solids"]:
		var r: Rect2 = s
		var mr := Rect2(org + r.position * sc, r.size * sc)
		var u_pts := PackedVector2Array([
			Vector2(mr.position.x + 4.0, mr.end.y), Vector2(mr.end.x - 4.0, mr.end.y),
			Vector2(mr.get_center().x, mr.end.y + maxf(8.0, 65.0 * sc)),
		])
		c.draw_colored_polygon(u_pts, Color("20283c"))
		c.draw_rect(mr, Color("3c4660"), true)
		c.draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, maxf(3.0, 16.0 * sc)), acc, true)
	for pl in stage["plats"]:
		var pr := platform_rect(pl, 0.0)
		var mr := Rect2(org + pr.position * sc, Vector2(pr.size.x * sc, maxf(3.0, 12.0 * sc)))
		c.draw_rect(mr, Color("2a344c"), true)
		c.draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, 2.0), Color.WHITE, true)
