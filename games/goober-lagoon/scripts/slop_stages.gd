extends RefCounted
## SUPER SLOP BROS — 8 Competitive & Fun Stages!
## Coordinates: World (0, 0) is stage center; +Y is DOWN (standard Godot 2D).
## Each stage defines:
##   solids: Array of Rect2 (solid stage body; top edges are walkable, sides are walls, top corners are grab ledges!)
##   plats:  Array of {x, y, w, amp_x, amp_y, spd, phase} (one-way drop-through soft platforms!)
##   blast:  Rect2 (crossing outside = instant blast-zone KO!)
##   spawns: 8 Vector2 spawn positions for up to 8 players!
##   wind:   Optional gentle rhythmic breeze (Goober Dreamland)

const STAGES := [
	{
		"id": "battlefield",
		"name": "Slop Battlefield",
		"subtitle": "Tournament Classic  •  Tri-Platform",
		"tag": "COMPETITIVE",
		"sky_top": Color("1a2658"),
		"sky_bot": Color("5878b8"),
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
		"subtitle": "No Platforms  •  Pure Neutral Skill",
		"tag": "TOURNAMENT",
		"sky_top": Color("0d0a22"),
		"sky_bot": Color("3a1a5e"),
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
		"subtitle": "Gullhaven Pier  •  Gentle Ocean Breeze",
		"tag": "GOOBER-VERSE",
		"sky_top": Color("2a8cd8"),
		"sky_bot": Color("a4e8ff"),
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
		"subtitle": "High-Altitude Biplane Carrier & Moving Gliders",
		"tag": "DYNAMIC",
		"sky_top": Color("1f68c8"),
		"sky_bot": Color("f6d4a8"),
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
		"sky_top": Color("2a1c42"),
		"sky_bot": Color("e68a46"),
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
		"sky_top": Color("080d24"),
		"sky_bot": Color("1e2c5c"),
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
		"subtitle": "Melee Counterpick  •  Wide Floor & Low Side Plats",
		"tag": "COUNTERPICK",
		"sky_top": Color("142438"),
		"sky_bot": Color("2a527a"),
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
		"sky_top": Color("221430"),
		"sky_bot": Color("6a2c4a"),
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


static func draw_backdrop(c: CanvasItem, stage: Dictionary, vp_size: Vector2, t: float) -> void:
	var top: Color = stage["sky_top"]
	var bot: Color = stage["sky_bot"]
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])

	# Vertical sky gradient via 36 silky-smooth bands
	var bands := 36
	var bh := vp_size.y / float(bands) + 1.5
	for i in bands:
		var k := float(i) / float(bands - 1)
		c.draw_rect(Rect2(0.0, float(i) * (vp_size.y / float(bands)), vp_size.x, bh), top.lerp(bot, k), true)

	match theme:
		"space", "asteroid":
			# Starfield + nebula glow
			for i in 46:
				var sx := fmod(float(i * 197 + 41) * 13.7, vp_size.x)
				var sy := fmod(float(i * 113 + 29) * 19.3, vp_size.y * 0.85)
				var tw := 0.55 + 0.45 * sin(t * 2.5 + float(i))
				c.draw_circle(Vector2(sx, sy), 1.4 + float(i % 3) * 0.7, Color(1.0, 0.98, 0.9, tw))
			if theme == "space":
				c.draw_circle(Vector2(vp_size.x * 0.5, vp_size.y * 0.44), 210.0, Color(acc.r, acc.g, acc.b, 0.09))
				c.draw_arc(Vector2(vp_size.x * 0.5, vp_size.y * 0.44), 210.0 + sin(t) * 14.0, 0.0, TAU, 40, Color(acc.r, acc.g, acc.b, 0.22), 2.5)
			else:
				# Distant Goober planet + Rose moon
				c.draw_circle(Vector2(vp_size.x * 0.78, vp_size.y * 0.28), 64.0, Color("3898e8"))
				c.draw_circle(Vector2(vp_size.x * 0.78 - 18.0, vp_size.y * 0.28 - 12.0), 16.0, Color("5cd458"))
				c.draw_arc(Vector2(vp_size.x * 0.78, vp_size.y * 0.28), 90.0, -0.3, 3.4, 24, Color(1.0, 0.85, 0.55, 0.35), 4.0)
		"goober":
			# Bright tropical sun + distant Goober islands + sparkling sea
			c.draw_circle(Vector2(vp_size.x * 0.82, vp_size.y * 0.2), 54.0, Color("fff088"))
			c.draw_circle(Vector2(vp_size.x * 0.82, vp_size.y * 0.2), 78.0, Color(1.0, 0.94, 0.55, 0.22))
			var sea_y := vp_size.y * 0.76
			c.draw_rect(Rect2(0.0, sea_y, vp_size.x, vp_size.y - sea_y), Color("1f76c4"), true)
			for i in 10:
				var wx := fmod(float(i) * 185.0 + t * 24.0, vp_size.x + 120.0) - 60.0
				var wy := sea_y + 18.0 + float(i % 4) * 26.0
				c.draw_line(Vector2(wx, wy), Vector2(wx + 55.0, wy), Color(1, 1, 1, 0.3), 3.0)
			# Distant silhouette islands
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(vp_size.x * 0.08, sea_y), Vector2(vp_size.x * 0.16, sea_y - 54.0), Vector2(vp_size.x * 0.26, sea_y)
			]), Color("4aa06e"))
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(vp_size.x * 0.72, sea_y), Vector2(vp_size.x * 0.82, sea_y - 70.0), Vector2(vp_size.x * 0.94, sea_y)
			]), Color("3c8e62"))
		"cloudperch":
			# Fluffy passing cloud sea + distant biplane silhouette
			for i in 8:
				var cx := fmod(float(i) * 230.0 + t * (16.0 + float(i % 3) * 8.0), vp_size.x + 260.0) - 130.0
				var cy := vp_size.y * (0.64 + float(i % 3) * 0.11)
				c.draw_circle(Vector2(cx, cy), 54.0, Color(1, 1, 1, 0.34))
				c.draw_circle(Vector2(cx + 42.0, cy + 8.0), 42.0, Color(1, 1, 1, 0.34))
				c.draw_circle(Vector2(cx - 42.0, cy + 10.0), 38.0, Color(1, 1, 1, 0.34))
		"cantina":
			# Twin sunset suns + desert dunes!
			c.draw_circle(Vector2(vp_size.x * 0.26, vp_size.y * 0.32), 48.0, Color("ffd866"))
			c.draw_circle(Vector2(vp_size.x * 0.34, vp_size.y * 0.42), 34.0, Color("ff7c3a"))
			var dune_y := vp_size.y * 0.78
			c.draw_rect(Rect2(0.0, dune_y, vp_size.x, vp_size.y - dune_y), Color("a85c34"), true)
		"stadium", "colosseum":
			# Stadium floodlights + giant scoreboard arch
			for sx in [0.16, 0.84]:
				var px := vp_size.x * float(sx)
				c.draw_line(Vector2(px, vp_size.y), Vector2(px, vp_size.y * 0.18), Color(1, 1, 1, 0.12), 10.0)
				c.draw_circle(Vector2(px, vp_size.y * 0.18), 32.0, Color(acc.r, acc.g, acc.b, 0.18))
				c.draw_circle(Vector2(px, vp_size.y * 0.18), 12.0, Color(1.0, 0.96, 0.8, 0.75))
		_:
			# Battlefield majestic floating sky-temple pillars & sunbeams
			c.draw_circle(Vector2(vp_size.x * 0.5, vp_size.y * 0.25), 95.0, Color(acc.r, acc.g, acc.b, 0.14))
			for i in 6:
				var cx := fmod(float(i) * 290.0 + t * 11.0, vp_size.x + 220.0) - 110.0
				var cy := vp_size.y * 0.72 + float(i % 2) * 45.0
				c.draw_circle(Vector2(cx, cy), 46.0, Color(1, 1, 1, 0.16))
				c.draw_circle(Vector2(cx + 38.0, cy + 6.0), 34.0, Color(1, 1, 1, 0.16))


static func draw_stage_world(c: CanvasItem, stage: Dictionary, t: float) -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var solids: Array = stage["solids"]
	var plats: Array = stage["plats"]
	var ink := Color("121520")

	# Subtle blast-zone danger outline far out
	var br: Rect2 = stage["blast"]
	c.draw_rect(br, Color(1.0, 0.32, 0.32, 0.18), false, 3.0)

	# Main solid stage geometry
	for s in solids:
		var r: Rect2 = s
		# Under-island tapered underside for visual drama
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
		# Crisp walkable top turf/deck strip
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 18.0), top_col, true)
		c.draw_line(Vector2(r.position.x, r.position.y + 18.0), Vector2(r.end.x, r.position.y + 18.0), ink, 2.5)
		# Stage emblem stripe in center
		c.draw_rect(Rect2(r.get_center().x - 42.0, r.position.y + 34.0, 84.0, 12.0), Color(acc.r, acc.g, acc.b, 0.72), true)
		# Ledge grab highlight corners!
		c.draw_circle(Vector2(r.position.x, r.position.y + 6.0), 7.5, acc)
		c.draw_circle(Vector2(r.end.x, r.position.y + 6.0), 7.5, acc)

	# Soft drop-through platforms
	for pl in plats:
		var pr := platform_rect(pl, t)
		c.draw_rect(pr.grow(2.2), ink, true)
		c.draw_rect(pr, Color("3c4864"), true)
		c.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 5.5), acc, true)
		# Subtle drop-through chevrons
		for k in 3:
			var cx := pr.position.x + pr.size.x * (0.25 + float(k) * 0.25)
			c.draw_line(Vector2(cx - 5.0, pr.position.y + 8.0), Vector2(cx, pr.position.y + 11.5), Color(1, 1, 1, 0.45), 1.6)
			c.draw_line(Vector2(cx, pr.position.y + 11.5), Vector2(cx + 5.0, pr.position.y + 8.0), Color(1, 1, 1, 0.45), 1.6)

	# Gentle breeze streaks on Goober Dreamland
	var wf := wind_force(stage, t)
	if absf(wf) > 5.0:
		var dir := signf(wf)
		for i in 7:
			var sx := fmod(float(i * 190) + t * dir * 320.0 + 1600.0, 1100.0) - 550.0
			var sy := -180.0 + float(i) * 58.0
			c.draw_line(Vector2(sx, sy), Vector2(sx + dir * 75.0, sy), Color(1, 1, 1, 0.32), 2.5)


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
