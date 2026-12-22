extends RefCounted
## SUPER SLOP BROS — Pass 2 Enriched 8 Competitive & Fun Stages!
## Each stage features unique animated world landmarks, parallax scenery, stage-matched music,
## and live match-reactive touches (Slop Stadium's live Jumbotron, Cloudperch's biplane, etc.)!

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
		"subtitle": "The Little Prince's Rose & Orbiting Satellites",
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
]


static func count() -> int:
	return STAGES.size()


static func get_stage(idx: int) -> Dictionary:
	return STAGES[posmod(idx, STAGES.size())]


static func platform_rect(pl: Dictionary, t: float) -> Rect2:
	var px: float = float(pl["x"]) + sin(t * float(pl["spd"]) + float(pl["ph"])) * float(pl["ax"])
	var py: float = float(pl["y"]) + cos(t * float(pl["spd"]) + float(pl["ph"])) * float(pl["ay"])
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


static func wind_force(stage: Dictionary, t: float) -> float:
	if not bool(stage.get("wind", false)):
		return 0.0
	var cyc := sin(t * 0.42)
	if absf(cyc) < 0.62:
		return 0.0
	return signf(cyc) * 145.0 * ((absf(cyc) - 0.62) / 0.38)


static func draw_backdrop(c: CanvasItem, stage: Dictionary, vp_size: Vector2, t: float, jumbo_text: String = "") -> void:
	var top: Color = stage["sky_top"]
	var bot: Color = stage["sky_bot"]
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])

	# Silky-smooth 36-band sky gradient
	var bands := 36
	var bh := vp_size.y / float(bands) + 1.5
	for i in bands:
		var k := float(i) / float(bands - 1)
		c.draw_rect(Rect2(0.0, float(i) * (vp_size.y / float(bands)), vp_size.x, bh), top.lerp(bot, k), true)

	match theme:
		"space", "asteroid":
			# Deep starfield + shooting stars
			for i in 56:
				var sx := fmod(float(i * 197 + 41) * 13.7, vp_size.x)
				var sy := fmod(float(i * 113 + 29) * 19.3, vp_size.y * 0.88)
				var tw := 0.5 + 0.5 * sin(t * 2.8 + float(i))
				c.draw_circle(Vector2(sx, sy), 1.3 + float(i % 3) * 0.7, Color(1.0, 0.98, 0.9, tw))
			# Shooting star streak
			var s_prog := fmod(t * 0.25, 1.0)
			if s_prog < 0.28:
				var sp := Vector2(vp_size.x * (0.15 + s_prog * 2.6), vp_size.y * (0.12 + s_prog * 0.7))
				c.draw_line(sp - Vector2(65.0, 18.0), sp, Color(1, 1, 1, 0.65), 2.4)
			if theme == "space":
				# Swirling cosmic Final Sloppination vortex!
				var vc := Vector2(vp_size.x * 0.5, vp_size.y * 0.42)
				c.draw_circle(vc, 240.0, Color(acc.r, acc.g, acc.b, 0.08))
				c.draw_circle(vc, 145.0, Color(0.65, 0.25, 1.0, 0.14))
				for ri in 3:
					var rr := 120.0 + float(ri) * 58.0 + sin(t * 1.4 + float(ri)) * 12.0
					c.draw_arc(vc, rr, t * (0.35 if ri % 2 == 0 else -0.25), t * (0.35 if ri % 2 == 0 else -0.25) + 4.4, 32, Color(acc.r, acc.g, acc.b, 0.22), 3.0)
			else:
				# Distant Goober Water-Planet with rings!
				var gp := Vector2(vp_size.x * 0.80, vp_size.y * 0.26)
				c.draw_circle(gp, 68.0, Color("3898e8"))
				c.draw_circle(gp + Vector2(-18.0, -12.0), 18.0, Color("5cd458"))
				c.draw_circle(gp + Vector2(22.0, 16.0), 13.0, Color("52c44e"))
				c.draw_arc(gp, 96.0, -0.25, 3.4, 24, Color(1.0, 0.88, 0.58, 0.36), 4.5)
		"goober":
			# Bright tropical sun + distant Goober islands + Gullhaven Lighthouse + sparkling sea
			c.draw_circle(Vector2(vp_size.x * 0.82, vp_size.y * 0.19), 54.0, Color("fff088"))
			c.draw_circle(Vector2(vp_size.x * 0.82, vp_size.y * 0.19), 82.0, Color(1.0, 0.94, 0.55, 0.22))
			var sea_y := vp_size.y * 0.74
			c.draw_rect(Rect2(0.0, sea_y, vp_size.x, vp_size.y - sea_y), Color("1f76c4"), true)
			for i in 12:
				var wx := fmod(float(i) * 165.0 + t * 26.0, vp_size.x + 120.0) - 60.0
				var wy := sea_y + 16.0 + float(i % 4) * 28.0
				c.draw_line(Vector2(wx, wy), Vector2(wx + 58.0, wy), Color(1, 1, 1, 0.32), 3.0)
			# Distant Gullhaven islands + tiny striped lighthouse
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(vp_size.x * 0.06, sea_y), Vector2(vp_size.x * 0.16, sea_y - 62.0), Vector2(vp_size.x * 0.27, sea_y)
			]), Color("4aa06e"))
			c.draw_rect(Rect2(vp_size.x * 0.15, sea_y - 102.0, 14.0, 46.0), Color("f4f2eb"), true)
			c.draw_rect(Rect2(vp_size.x * 0.15, sea_y - 90.0, 14.0, 12.0), Color("e03c3c"), true)
			c.draw_circle(Vector2(vp_size.x * 0.15 + 7.0, sea_y - 105.0), 7.0, Color("ffe866"))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(vp_size.x * 0.72, sea_y), Vector2(vp_size.x * 0.83, sea_y - 74.0), Vector2(vp_size.x * 0.95, sea_y)
			]), Color("3c8e62"))
		"cloudperch":
			# Fluffy passing cloud sea + Captain Barnaby's WW1 Biplane looping overhead!!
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
			# Twin sunset suns + desert dunes + adobe skyline + zipping Starfighter silhouette!
			c.draw_circle(Vector2(vp_size.x * 0.24, vp_size.y * 0.30), 50.0, Color("ffd866"))
			c.draw_circle(Vector2(vp_size.x * 0.33, vp_size.y * 0.41), 35.0, Color("ff7c3a"))
			var dune_y := vp_size.y * 0.76
			c.draw_rect(Rect2(0.0, dune_y, vp_size.x, vp_size.y - dune_y), Color("a85c34"), true)
			# Distant adobe dome silhouettes
			c.draw_circle(Vector2(vp_size.x * 0.14, dune_y), 48.0, Color("7c4428"))
			c.draw_circle(Vector2(vp_size.x * 0.85, dune_y), 56.0, Color("7c4428"))
			# Zipping X-Wing silhouette!
			var xw := vp_size.x + 120.0 - fmod(t * 240.0, vp_size.x + 280.0)
			var yw := vp_size.y * 0.20 + sin(t * 2.5) * 18.0
			c.draw_line(Vector2(xw + 18.0, yw), Vector2(xw + 54.0, yw), Color("ff6644"), 3.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(xw - 18.0, yw), Vector2(xw + 14.0, yw - 9.0), Vector2(xw + 14.0, yw + 9.0)]), Color("dce4f2"))
		"stadium":
			# Floodlights + LIVE MELEE JUMBOTRON!!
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
		"colosseum":
			# Roman Colosseum arches + flickering torches + cheering crowd silhouettes!
			var arch_y := vp_size.y * 0.72
			c.draw_rect(Rect2(0.0, arch_y, vp_size.x, vp_size.y - arch_y), Color("3c1c30"), true)
			for i in 10:
				var ax := float(i) * (vp_size.x / 10.0) + 24.0
				c.draw_rect(Rect2(ax, arch_y - 95.0, 96.0, 95.0), Color("4e263c"), true)
				c.draw_circle(Vector2(ax + 48.0, arch_y - 45.0), 28.0, Color("241022"))
				# Bouncing cheering spectator heads!
				var hop := absf(sin(t * 6.0 + float(i) * 1.3)) * 10.0
				c.draw_circle(Vector2(ax + 36.0, arch_y - 16.0 - hop), 8.0, Color("1a0d1a"))
				c.draw_circle(Vector2(ax + 60.0, arch_y - 16.0 - absf(cos(t * 5.5 + float(i))) * 10.0), 8.0, Color("1a0d1a"))
			for sx in [0.16, 0.84]:
				var px := vp_size.x * float(sx)
				c.draw_line(Vector2(px, vp_size.y), Vector2(px, vp_size.y * 0.18), Color(1, 1, 1, 0.14), 10.0)
				c.draw_circle(Vector2(px, vp_size.y * 0.18), 28.0 + sin(t * 9.0) * 4.0, Color("ff9232") * Color(1, 1, 1, 0.28))
				c.draw_circle(Vector2(px, vp_size.y * 0.18), 11.0, Color("ffe875"))
		_:
			# Battlefield majestic floating sky-temple pillars & sunbeams
			c.draw_circle(Vector2(vp_size.x * 0.5, vp_size.y * 0.24), 104.0, Color(acc.r, acc.g, acc.b, 0.14))
			for px_k in [0.14, 0.86]:
				var px := vp_size.x * float(px_k)
				c.draw_rect(Rect2(px - 22.0, vp_size.y * 0.42, 44.0, 140.0), Color(0.22, 0.3, 0.52, 0.35), true)
				c.draw_rect(Rect2(px - 30.0, vp_size.y * 0.40, 60.0, 16.0), Color(0.32, 0.42, 0.68, 0.45), true)
			for i in 7:
				var cx := fmod(float(i) * 265.0 + t * 12.0, vp_size.x + 220.0) - 110.0
				var cy := vp_size.y * 0.72 + float(i % 2) * 45.0
				c.draw_circle(Vector2(cx, cy), 48.0, Color(1, 1, 1, 0.18))
				c.draw_circle(Vector2(cx + 38.0, cy + 6.0), 36.0, Color(1, 1, 1, 0.18))


static func draw_stage_world(c: CanvasItem, stage: Dictionary, t: float) -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var solids: Array = stage["solids"]
	var plats: Array = stage["plats"]
	var ink := Color("121520")

	var br: Rect2 = stage["blast"]
	c.draw_rect(br, Color(1.0, 0.32, 0.32, 0.18), false, 3.0)

	# Stage-specific deck landmarks BEHIND fighters!
	var main_r: Rect2 = solids[0]
	match theme:
		"goober":
			# Whispy-style grinning Goober Palm Tree puffing the ocean breeze!
			var tx := 0.0
			var ty := main_r.position.y
			c.draw_rect(Rect2(tx - 22.0, ty - 155.0, 44.0, 155.0), Color("8a552c"), true)
			c.draw_rect(Rect2(tx - 22.0, ty - 155.0, 44.0, 155.0), ink, false, 2.5)
			# Lush palm crown swaying with wind
			var wf := wind_force(stage, t)
			var sway := wf * 0.12 + sin(t * 2.2) * 5.0
			for ox in [-58.0, -28.0, 0.0, 28.0, 58.0]:
				c.draw_circle(Vector2(tx + float(ox) + sway, ty - 165.0 + absf(float(ox)) * 0.22), 34.0, Color("38b44c"))
			# Cute sleepy/blowing Whispy eyes on trunk!
			c.draw_circle(Vector2(tx - 9.0, ty - 88.0), 5.0, ink)
			c.draw_circle(Vector2(tx + 9.0, ty - 88.0), 5.0, ink)
			c.draw_circle(Vector2(tx + signf(wf) * 4.0, ty - 68.0), 8.0 if absf(wf) > 5.0 else 4.5, ink)
		"asteroid":
			# The Little Prince's Glass-Domed Red Rose right at center deck!
			var rx := 0.0
			var ry := main_r.position.y
			c.draw_line(Vector2(rx, ry), Vector2(rx, ry - 44.0), Color("46b848"), 3.5)
			c.draw_circle(Vector2(rx, ry - 48.0), 10.0, Color("ff3458"))
			c.draw_circle(Vector2(rx - 3.0, ry - 50.0), 4.0, Color("ff809a"))
			c.draw_arc(Vector2(rx, ry - 32.0), 26.0, PI, TAU, 16, Color(0.75, 0.92, 1.0, 0.55), 2.5)
			c.draw_line(Vector2(rx - 26.0, ry - 32.0), Vector2(rx - 26.0, ry), Color(0.75, 0.92, 1.0, 0.5), 2.2)
			c.draw_line(Vector2(rx + 26.0, ry - 32.0), Vector2(rx + 26.0, ry), Color(0.75, 0.92, 1.0, 0.5), 2.2)
		"cantina":
			# Glowing Neon "MOS GOOBER CANTINA" Sign above deck!
			var sr := Rect2(-120.0, main_r.position.y - 120.0, 240.0, 42.0)
			c.draw_rect(sr, Color(0.14, 0.08, 0.22, 0.72), true)
			c.draw_rect(sr, Color("ff7832"), false, 3.0)
			var font := ThemeDB.fallback_font
			if font != null:
				c.draw_string(font, Vector2(sr.position.x, sr.position.y + 28.0), "MOS GOOBER CANTINA", HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 18, Color("ffba42"))
		"cloudperch":
			pass

	# Main solid stage geometry
	for s in solids:
		var r: Rect2 = s
		var under := PackedVector2Array([
			Vector2(r.position.x + 14.0, r.end.y - 6.0),
			Vector2(r.end.x - 14.0, r.end.y - 6.0),
			Vector2(r.end.x - 95.0, r.end.y + 85.0),
			Vector2(r.get_center().x, r.end.y + 115.0),
			Vector2(r.position.x + 95.0, r.end.y + 85.0),
		])
		var under_col := Color("2b344c")
		var top_col := Color("58b84c")
		var body_col := Color("46506c")
		match theme:
			"space":
				top_col = Color("6ae4ff")
				body_col = Color("242646")
				under_col = Color("171630")
			"goober":
				top_col = Color("f0cf7a")
				body_col = Color("8a5832")
				under_col = Color("5c3a20")
			"cloudperch":
				top_col = Color("d8563c")
				body_col = Color("8c725a")
				under_col = Color("5a483a")
			"cantina":
				top_col = Color("e2aa68")
				body_col = Color("9c6440")
				under_col = Color("6b422a")
			"asteroid":
				top_col = Color("c87686")
				body_col = Color("5a4668")
				under_col = Color("342842")
			"stadium":
				top_col = Color("4cd858")
				body_col = Color("3a4a64")
				under_col = Color("242e42")
			"colosseum":
				top_col = Color("e6c88a")
				body_col = Color("7a5846")
				under_col = Color("4c342a")

		c.draw_colored_polygon(under, under_col)
		c.draw_rect(r.grow(3.0), ink, true)
		c.draw_rect(r, body_col, true)
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 18.0), top_col, true)
		c.draw_line(Vector2(r.position.x, r.position.y + 18.0), Vector2(r.end.x, r.position.y + 18.0), ink, 2.5)
		# Center glowing emblem
		var pulse := 0.65 + 0.35 * sin(t * 3.5)
		c.draw_rect(Rect2(r.get_center().x - 46.0, r.position.y + 34.0, 92.0, 12.0), Color(acc.r, acc.g, acc.b, pulse), true)
		# Crisp grab-ledge corner jewels!
		c.draw_circle(Vector2(r.position.x, r.position.y + 6.0), 8.0, acc)
		c.draw_circle(Vector2(r.end.x, r.position.y + 6.0), 8.0, acc)

	if theme == "cloudperch":
		# Spinning brass sky-carrier propellers clearly visible below deck!
		for prop_p in [Vector2(main_r.position.x + 80.0, main_r.end.y + 38.0), Vector2(0.0, main_r.end.y + 108.0), Vector2(main_r.end.x - 80.0, main_r.end.y + 38.0)]:
			var pp: Vector2 = prop_p
			var bw := 42.0 * absf(cos(t * 18.0 + pp.x))
			c.draw_line(pp - Vector2(bw, 0.0), pp + Vector2(bw, 0.0), Color("ffe070"), 7.0)
			c.draw_circle(pp, 8.0, Color("b87838"))
			c.draw_circle(pp, 4.0, Color("fff0a0"))

	# Soft drop-through platforms
	for pl in plats:
		var pr := platform_rect(pl, t)
		c.draw_rect(pr.grow(2.2), ink, true)
		c.draw_rect(pr, Color("3c4864"), true)
		c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 5.5), acc, true)
		for k in 3:
			var cx := pr.position.x + pr.size.x * (0.25 + float(k) * 0.25)
			c.draw_line(Vector2(cx - 5.0, pr.position.y + 8.0), Vector2(cx, pr.position.y + 11.5), Color(1, 1, 1, 0.45), 1.6)
			c.draw_line(Vector2(cx, pr.position.y + 11.5), Vector2(cx + 5.0, pr.position.y + 8.0), Color(1, 1, 1, 0.45), 1.6)

	# Gentle breeze streaks on Goober Dreamland
	var wf2 := wind_force(stage, t)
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
	c.draw_rect(rect, top.lerp(bot, 0.55), true)
	c.draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, rect.size.y * 0.45), top, true)
	var sc := rect.size.x / 1180.0
	var org := rect.get_center() + Vector2(0.0, 4.0)
	for s in stage["solids"]:
		var r: Rect2 = s
		var mr := Rect2(org + r.position * sc, r.size * sc)
		c.draw_rect(mr, Color("3c4660"), true)
		c.draw_rect(Rect2(mr.position.x, mr.position.y, mr.size.x, maxf(3.0, 16.0 * sc)), acc, true)
	for pl in stage["plats"]:
		var pr := platform_rect(pl, 0.0)
		var mr := Rect2(org + pr.position * sc, Vector2(pr.size.x * sc, maxf(3.0, 12.0 * sc)))
		c.draw_rect(mr, Color.WHITE, true)
