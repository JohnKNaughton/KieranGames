extends RefCounted
## SUPER SLOP BROS — 8 Handcrafted AAA Visual Masterpiece Stages!
## Each stage pairs a bespoke high-resolution widescreen digital painting
## (loaded once on GPU with smooth 3D camera parallax!) with lightweight living
## atmospheric motion and razor-crisp, easy-to-read sculptural stage decks —
## creating an unforgettable comedic juxtaposition against our blocky fighters!

const STAGE_ART_DIR := "res://assets/slop/stages/"

static var _bg_tex_cache: Dictionary = {}

const STAGES := [
	{
		"id": "battlefield",
		"name": "Aurelia Sky-Citadel",
		"subtitle": "Golden-Hour Floating Temple  •  Classic Tri-Platform",
		"tag": "TOURNAMENT",
		"music": "battle",
		"sky_top": Color("152654"),
		"sky_bot": Color("f6c28b"),
		"accent": Color("ffd966"),
		"theme": "battlefield",
		"bg_file": "battlefield.jpg",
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
		"name": "Astral Horizon",
		"subtitle": "Eclipsed Nebula Bridge  •  Pure Zero-Platform Neutral",
		"tag": "TOURNAMENT",
		"music": "space",
		"sky_top": Color("050614"),
		"sky_bot": Color("1e1342"),
		"accent": Color("72f2ff"),
		"theme": "space",
		"bg_file": "fd.jpg",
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
		"name": "Moonlit Fountain",
		"subtitle": "Sakura Mirror-Lake  •  Rising & Sinking Water Plats",
		"tag": "COMPETITIVE",
		"music": "fountain",
		"sky_top": Color("0b1030"),
		"sky_bot": Color("5e3e86"),
		"accent": Color("9af6ff"),
		"theme": "fountain",
		"bg_file": "fountain.jpg",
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
		"id": "goober",
		"name": "Gullhaven Sunlit Cove",
		"subtitle": "Azure Goober Archipelago  •  Coastal Sea Breeze",
		"tag": "GOOBER-VERSE",
		"music": "tropical",
		"sky_top": Color("1a68c4"),
		"sky_bot": Color("b8eeff"),
		"accent": Color("ffd458"),
		"theme": "goober",
		"bg_file": "goober.jpg",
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
		"id": "stadium",
		"name": "Grand Prix Colosseum",
		"subtitle": "Twilight Championship Bowl  •  Live Jumbotron & Modes",
		"tag": "COUNTERPICK",
		"music": "battle",
		"sky_top": Color("0b152a"),
		"sky_bot": Color("305482"),
		"accent": Color("7eff52"),
		"theme": "stadium",
		"bg_file": "stadium.jpg",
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
		"id": "shard_spire",
		"name": "Shattered Mask Citadel",
		"subtitle": "Gothic Rose-Window Spires  •  Twin Roaring Fire Beacons",
		"tag": "GRIMDARK",
		"music": "epic",
		"sky_top": Color("0a0716"),
		"sky_bot": Color("4c243e"),
		"accent": Color("ff923c"),
		"theme": "shard",
		"bg_file": "shard_spire.jpg",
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
		"id": "cantina",
		"name": "Twin-Suns Canyon",
		"subtitle": "Desert Spaceport Mesas  •  Dual Sandstone Balconies",
		"tag": "GALAXY",
		"music": "space",
		"sky_top": Color("1c1638"),
		"sky_bot": Color("f6a256"),
		"accent": Color("ffb24c"),
		"theme": "cantina",
		"bg_file": "cantina.jpg",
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
		"id": "temple",
		"name": "Sunken Sanctuary",
		"subtitle": "Alpine Acropolis & Vault  •  8-Player Multi-Level Epic",
		"tag": "8-PLAYER",
		"music": "fountain",
		"sky_top": Color("19427c"),
		"sky_bot": Color("cfe6f8"),
		"accent": Color("ffe472"),
		"theme": "temple",
		"bg_file": "temple.jpg",
		"solids": [
			Rect2(-460.0, 65.0, 920.0, 64.0),   # Upper Grand Acropolis Bridge
			Rect2(-240.0, 245.0, 480.0, 74.0),  # Lantern-Lit Fight Club Undercroft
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
]


static func count() -> int:
	return STAGES.size()


static func get_stage(idx: int) -> Dictionary:
	return STAGES[posmod(idx, STAGES.size())]


static func clear_cache() -> void:
	_bg_tex_cache.clear()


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
				tex = ImageTexture.create_from_image(img)
	_bg_tex_cache[fname] = tex
	return tex


static func platform_rect(pl: Dictionary, t: float, hazards_on: bool = true) -> Rect2:
	var tt := t if hazards_on else 0.0
	var px: float = float(pl["x"]) + (sin(tt * float(pl["spd"]) + float(pl["ph"])) * float(pl["ax"]) if hazards_on else 0.0)
	var py: float = float(pl["y"]) + (cos(tt * float(pl["spd"]) + float(pl["ph"])) * float(pl["ay"]) if hazards_on else 0.0)
	var w: float = float(pl["w"])
	return Rect2(px - w * 0.5, py, w, 15.0)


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


static func great_slop_cannon_phase(_stage: Dictionary, _t: float, _hazards_on: bool = true) -> Dictionary:
	return {"state": "idle", "prog": 0.0}


static func _ell(center: Vector2, rx: float, ry: float, segs: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segs:
		var a := TAU * float(i) / float(segs)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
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
				var mode_s := ("  •  " + smode.to_upper() + " MODE") if smode != "neutral" else "  •  LIVE BROADCAST"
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

static func draw_stage_world(c: CanvasItem, stage: Dictionary, t: float, hazards_on: bool = true) -> void:
	var acc: Color = stage["accent"]
	var theme: String = str(stage["theme"])
	var solids: Array = stage["solids"]
	var plats: Array = stage["plats"]
	var ink := Color("121520")

	# Subtle blast-zone frame
	var br: Rect2 = stage["blast"]
	c.draw_rect(br, Color(1.0, 0.36, 0.36, 0.14), false, 2.5)

	var main_r: Rect2 = solids[0]

	# ---- Minimal, Tasteful Foreground Stage Setpieces (never blocking the AAA art!) ----
	match theme:
		"fountain":
			# Luminous crystal fountain centerpiece & cascading waterfall curtains beneath rising/sinking plats!
			var ty := main_r.position.y
			c.draw_rect(Rect2(-20.0, ty - 74.0, 40.0, 74.0), Color(0.62, 0.94, 1.0, 0.32), true)
			c.draw_rect(Rect2(-9.0, ty - 74.0, 18.0, 74.0), Color(0.94, 0.99, 1.0, 0.36), true)
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(-42.0, ty), Vector2(-30.0, ty - 16.0), Vector2(30.0, ty - 16.0), Vector2(42.0, ty),
			]), Color("dfd8f2"))
			c.draw_rect(Rect2(-34.0, ty - 16.0, 68.0, 4.5), Color("fff6d2"), true)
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

		"shard":
			# Twin Wrought-Iron Fire Beacons flanking the gothic rampart!
			var ty := main_r.position.y
			for bx in [-278.0, 278.0]:
				var px := float(bx)
				c.draw_rect(Rect2(px - 13.0, ty - 64.0, 26.0, 64.0), Color("322a40"), true)
				c.draw_rect(Rect2(px - 13.0, ty - 64.0, 6.0, 64.0), Color("584e6e"), true)
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(px - 22.0, ty - 74.0), Vector2(px + 22.0, ty - 74.0),
					Vector2(px + 14.0, ty - 62.0), Vector2(px - 14.0, ty - 62.0),
				]), Color("221c2e"))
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
			# Vaulted Fight Club Undercroft: fluted Doric columns + warm hanging sanctuary lanterns!
			c.draw_rect(Rect2(-224.0, 126.0, 448.0, 120.0), Color(0.09, 0.11, 0.18, 0.72), true)
			for px in [-205.0, -95.0, 95.0, 205.0]:
				var pxf := float(px)
				var is_outer := absf(pxf) > 150.0
				var col_w := 34.0 if is_outer else 22.0
				var col_c := Color("767084") if is_outer else Color("524e62", 0.80)
				c.draw_rect(Rect2(pxf - col_w * 0.5, 126.0, col_w, 120.0), col_c, true)
				c.draw_rect(Rect2(pxf - col_w * 0.66, 126.0, col_w * 1.32, 11.0), col_c.lightened(0.24), true)
				c.draw_rect(Rect2(pxf - col_w * 0.66, 234.0, col_w * 1.32, 11.0), col_c.lightened(0.18), true)
				c.draw_line(Vector2(pxf - col_w * 0.2, 138.0), Vector2(pxf - col_w * 0.2, 232.0), Color(0, 0, 0, 0.25), 2.0)
				c.draw_line(Vector2(pxf + col_w * 0.2, 138.0), Vector2(pxf + col_w * 0.2, 232.0), Color(1, 1, 1, 0.16), 1.5)
			for lx in [-148.0, 148.0]:
				var lxf := float(lx)
				c.draw_line(Vector2(lxf, 128.0), Vector2(lxf, 152.0), Color("363044"), 2.5)
				c.draw_circle(Vector2(lxf, 158.0), 22.0 + sin(t * 7.0 + lxf) * 2.0, Color(1.0, 0.80, 0.36, 0.24))
				c.draw_circle(Vector2(lxf, 158.0), 6.0, Color("ffe88a"))
			var cp := Vector2(0.0, 186.0)
			var gp_a := 0.42 + 0.16 * sin(t * 2.6)
			c.draw_circle(cp, 36.0, Color(1.0, 0.88, 0.38, gp_a * 0.44))
			for tri_off in [Vector2(0.0, -14.0), Vector2(-13.0, 8.0), Vector2(13.0, 8.0)]:
				var tc := cp + (tri_off as Vector2)
				c.draw_colored_polygon(PackedVector2Array([tc + Vector2(0.0, -11.0), tc + Vector2(-11.0, 9.0), tc + Vector2(11.0, 9.0)]), Color(1.0, 0.90, 0.42, gp_a))

	# ---- Sculpted Architectural Solid Stage Decks ----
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
				var sm_t := stadium_mode(stage, t, hazards_on)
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

		# 3D-faceted underside rock monolith / architectural keel with soft cast shadow
		if theme != "temple" or r == solids[solids.size() - 1]:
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
			c.draw_polyline(PackedVector2Array([under[0], under[4], under[3], under[2], under[1]]), ink, 2.8, true)
			if theme == "battlefield" or theme == "temple":
				for vi in 5:
					var vx := lerpf(r.position.x + 48.0, r.end.x - 48.0, float(vi) / 4.0)
					var vh := 28.0 + float((vi * 23) % 32)
					c.draw_line(Vector2(vx, r.end.y - 2.0), Vector2(vx + sin(t * 1.4 + float(vi)) * 3.5, r.end.y + vh), Color("44a056", 0.82), 3.8, true)

		# Sculpted deck facade with multi-band architectural lighting gradient!
		c.draw_rect(r.grow(2.8), ink, true)
		var d_bands := 6
		var dbh := r.size.y / float(d_bands)
		for dbi in d_bands:
			var du := float(dbi) / float(d_bands - 1)
			var dcol := body_col.lightened(0.08).lerp(body_col.darkened(0.26), du)
			c.draw_rect(Rect2(r.position.x, r.position.y + float(dbi) * dbh, r.size.x, dbh + 1.0), dcol, true)
		c.draw_rect(Rect2(r.position.x, r.position.y + 19.0, r.size.x, 7.0), Color(0.0, 0.0, 0.0, 0.22), true)

		# Carved architectural masonry bays / stadium girders / astral filigree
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
				c.draw_arc(arch_c, minf(22.0, bay_w * 0.28), 0.0, TAU, 16, Color(trim_col.r, trim_col.g, trim_col.b, 0.28), 1.6, true)
			elif theme == "battlefield" or theme == "fountain" or theme == "cantina" or theme == "shard" or theme == "temple":
				var ar := minf(24.0, bay_w * 0.30)
				c.draw_arc(arch_c, ar, PI, TAU, 14, body_col.darkened(0.32), 2.8, true)
				c.draw_rect(Rect2(arch_c.x - ar, arch_c.y, ar * 2.0, r.end.y - arch_c.y - 10.0), Color(0.0, 0.0, 0.0, 0.14), true)

		# Razor-crisp top walkable floor surface with high-contrast sunlit rim!
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 19.0), top_col, true)
		c.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 5.5), rim_hi, true)
		c.draw_line(Vector2(r.position.x, r.position.y + 19.0), Vector2(r.end.x, r.position.y + 19.0), ink, 2.4)

		if theme == "fountain":
			for gl in 7:
				var gx := r.position.x + 36.0 + fmod(float(gl) * 86.0 + t * 24.0, maxf(40.0, r.size.x - 72.0))
				c.draw_line(Vector2(gx, r.position.y + 9.0), Vector2(gx + 28.0, r.position.y + 9.0), Color(1.0, 1.0, 1.0, 0.65), 2.4)
		elif theme == "stadium":
			c.draw_rect(Rect2(r.get_center().x - 3.0, r.position.y, 6.0, 18.0), Color(1, 1, 1, 0.74), true)
			for si_s in 6:
				var sx := r.position.x + 56.0 + float(si_s) * ((r.size.x - 112.0) / 5.0)
				c.draw_line(Vector2(sx, r.position.y + 3.0), Vector2(sx, r.position.y + 17.0), Color(1, 1, 1, 0.36), 2.0)

		# Center ornate crest plaque inlaid cleanly into the deck facade
		var pulse := 0.74 + 0.26 * sin(t * 3.0)
		var crest_r := Rect2(r.get_center().x - 52.0, r.position.y + 32.0, 104.0, 16.0)
		c.draw_rect(crest_r.grow(2.0), ink, true)
		c.draw_rect(crest_r, Color(trim_col.r, trim_col.g, trim_col.b, pulse), true)
		c.draw_rect(Rect2(crest_r.position.x + 6.0, crest_r.position.y + 3.0, crest_r.size.x - 12.0, 4.0), Color(1, 1, 1, 0.65), true)

		# Unmistakable Melee Ledge-Grab Sweetspot Brackets!
		for side_l in [-1.0, 1.0]:
			var sl_f: float = float(side_l)
			var lx: float = r.position.x if sl_f < 0.0 else r.end.x
			var l_in: float = -sl_f
			c.draw_colored_polygon(PackedVector2Array([
				Vector2(lx, r.position.y), Vector2(lx + l_in * 24.0, r.position.y),
				Vector2(lx + l_in * 14.0, r.position.y + 19.0), Vector2(lx, r.position.y + 24.0),
			]), trim_col)
			c.draw_circle(Vector2(lx + l_in * 5.0, r.position.y + 8.0), 4.0, Color.WHITE)

	# ---- Sculpted Floating Soft Platforms ----
	for pl in plats:
		var pr := platform_rect(pl, t, hazards_on)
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

	# Coastal wind breeze ribbons on Gullhaven Sunlit Cove!
	var wf2 := wind_force(stage, t, hazards_on)
	if absf(wf2) > 5.0:
		var dir := signf(wf2)
		for i in 8:
			var sx := fmod(float(i * 190) + t * dir * 320.0 + 1600.0, 1100.0) - 550.0
			var sy := -180.0 + float(i) * 52.0
			c.draw_line(Vector2(sx, sy), Vector2(sx + dir * 84.0, sy), Color(1, 1, 1, 0.42), 2.6, true)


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

	# Clean bottom readability gradient + crisp stage layout silhouette!
	c.draw_rect(Rect2(rect.position.x, rect.end.y - rect.size.y * 0.34, rect.size.x, rect.size.y * 0.34), Color(0.04, 0.06, 0.12, 0.36), true)
	var acc: Color = stage["accent"]
	var sc := rect.size.x / 1280.0
	var org := rect.get_center() + Vector2(0.0, rect.size.y * 0.06)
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
