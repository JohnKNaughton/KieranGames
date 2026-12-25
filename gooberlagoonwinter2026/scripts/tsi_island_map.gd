extends RefCounted
## TRIVIA SURVIVAL ISLAND — Widescreen Storybook Organic 12-Clearing Island Map!
## Fills the entire screen with a lush hand-crafted archipelago: scalloped sandy coves,
## coral atoll shallows, 3-tone tropical rainforest, swaying palms, winding Emerald River,
## volcanic caldera with glowing magma veins, terracotta mesa, & 12 WIDE SCENIC CLEARINGS
## where castaways physically stand and mill about!

const P := preload("res://scripts/tsi_pastel_theme.gd")

const MAP_W := 1520.0
const MAP_H := 740.0

## 12 generously spaced widescreen clearings across [196..1328] x [108..622] —
## every clearing has 200+ units of room for scenic props, milling characters,
## and huge clickable on-location action buttons with ZERO route overlaps!
const NODES := [
	{
		"id": "coral_reef", "name": "Coral Lagoon", "biome": "coast",
		"pos": Vector2(204, 540), "col": "2ec4b6", "accent": "0a5c54",
		"desc": "Crystal turquoise reef shallows & a half-submerged airplane wing.",
		"neighbors": ["wreckage_beach", "tide_pools"],
	},
	{
		"id": "wreckage_beach", "name": "Wreckage Beach", "biome": "beach",
		"pos": Vector2(536, 622), "col": "ffb703", "accent": "7a4b00",
		"desc": "Sun-baked golden sandbar strewn with suitcases and smoking fuselage.",
		"neighbors": ["coral_reef", "bamboo_grove", "driftwood_point"],
	},
	{
		"id": "driftwood_point", "name": "Driftwood Point", "biome": "beach",
		"pos": Vector2(1004, 620), "col": "f79d42", "accent": "7c3a0a",
		"desc": "Weathered timber headland overlooking the open shipping lanes.",
		"neighbors": ["wreckage_beach", "mangrove_marsh", "signal_cliff"],
	},
	{
		"id": "tide_pools", "name": "Tidepool Cove", "biome": "coast",
		"pos": Vector2(196, 336), "col": "3a86ff", "accent": "103b85",
		"desc": "Vibrant anemone basins, sea caves, and scurrying reef critters.",
		"neighbors": ["coral_reef", "banyan_canopy", "dharma_bunker"],
	},
	{
		"id": "bamboo_grove", "name": "Whispering Bamboo", "biome": "jungle",
		"pos": Vector2(628, 474), "col": "43aa6f", "accent": "145230",
		"desc": "Swaying jade stalks hiding fresh shoots and rustling eyes.",
		"neighbors": ["wreckage_beach", "banyan_canopy", "mangrove_marsh"],
	},
	{
		"id": "mangrove_marsh", "name": "Mangrove Marsh", "biome": "marsh",
		"pos": Vector2(968, 488), "col": "70b85d", "accent": "29521e",
		"desc": "Tangled stilt roots, lantern fireflies, and watchful crocs.",
		"neighbors": ["driftwood_point", "bamboo_grove", "ancient_temple"],
	},
	{
		"id": "signal_cliff", "name": "Signal Bluffs", "biome": "cliff",
		"pos": Vector2(1328, 316), "col": "ff6b57", "accent": "851d10",
		"desc": "Soaring terracotta cliffs where rescue choppers can spot smoke.",
		"neighbors": ["driftwood_point", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "banyan_canopy", "name": "Banyan Canopy", "biome": "jungle",
		"pos": Vector2(496, 304), "col": "2d9d61", "accent": "0f4d2c",
		"desc": "Cathedral-tall banyan branches draped in sweet fruit vines.",
		"neighbors": ["tide_pools", "bamboo_grove", "misty_falls"],
	},
	{
		"id": "dharma_bunker", "name": "The Hatch Bunker", "biome": "bunker",
		"pos": Vector2(368, 154), "col": "9b5de5", "accent": "3c1675",
		"desc": "A mysterious rusted steel hatch humming beneath mossy ferns.",
		"neighbors": ["tide_pools", "volcano_rim"],
	},
	{
		"id": "misty_falls", "name": "Emerald Falls", "biome": "waterfall",
		"pos": Vector2(768, 266), "col": "06d6a0", "accent": "065c44",
		"desc": "Sparkling freshwater plunge pool beneath twin waterfalls.",
		"neighbors": ["banyan_canopy", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "ancient_temple", "name": "Sunstone Ruins", "biome": "ruins",
		"pos": Vector2(1116, 360), "col": "e9963e", "accent": "733b07",
		"desc": "Carved sandstone pillars, golden idols, and forgotten riddles.",
		"neighbors": ["mangrove_marsh", "signal_cliff", "misty_falls"],
	},
	{
		"id": "volcano_rim", "name": "Ember Caldera", "biome": "volcano",
		"pos": Vector2(760, 108), "col": "ff4d6d", "accent": "7d0f26",
		"desc": "Steaming volcanic summit with sweeping views of the whole island.",
		"neighbors": ["dharma_bunker", "misty_falls", "signal_cliff"],
	},
]

# Expansive widescreen organic scalloped coastline (30 hand-crafted contour points!)
const COAST_POLY := [
	Vector2(630, 52), Vector2(760, 42), Vector2(900, 56), Vector2(1045, 92),
	Vector2(1176, 138), Vector2(1292, 184), Vector2(1388, 236), Vector2(1436, 308),
	Vector2(1418, 392), Vector2(1338, 456), Vector2(1268, 534), Vector2(1188, 612),
	Vector2(1078, 672), Vector2(944, 686), Vector2(812, 668), Vector2(686, 666),
	Vector2(552, 686), Vector2(414, 670), Vector2(288, 634), Vector2(168, 600),
	Vector2(104, 532), Vector2(124, 454), Vector2(110, 384), Vector2(106, 294),
	Vector2(168, 214), Vector2(246, 144), Vector2(346, 86), Vector2(486, 66),
]

const JUNGLE_POLY := [
	Vector2(624, 120), Vector2(762, 122), Vector2(912, 136), Vector2(1048, 174),
	Vector2(1164, 224), Vector2(1224, 288), Vector2(1218, 392), Vector2(1176, 480),
	Vector2(1092, 558), Vector2(968, 586), Vector2(832, 576), Vector2(692, 578),
	Vector2(552, 582), Vector2(418, 560), Vector2(304, 514), Vector2(268, 426),
	Vector2(264, 320), Vector2(314, 232), Vector2(412, 158), Vector2(526, 130),
]

const DEEP_CANOPY_POLY := [
	Vector2(592, 206), Vector2(764, 194), Vector2(932, 220), Vector2(1058, 284),
	Vector2(1078, 390), Vector2(1012, 474), Vector2(874, 512), Vector2(680, 516),
	Vector2(512, 488), Vector2(416, 404), Vector2(412, 298), Vector2(492, 224),
]

const VOLCANO_POLY := [
	Vector2(524, 146), Vector2(582, 78), Vector2(688, 56), Vector2(778, 52),
	Vector2(878, 68), Vector2(962, 108), Vector2(998, 166), Vector2(912, 196),
	Vector2(792, 186), Vector2(682, 196), Vector2(562, 184),
]

const BLUFF_POLY := [
	Vector2(1208, 238), Vector2(1304, 214), Vector2(1396, 250), Vector2(1426, 326),
	Vector2(1390, 406), Vector2(1302, 424), Vector2(1222, 394), Vector2(1196, 314),
]


static func get_node_def(id: String) -> Dictionary:
	for n in NODES:
		if str(n["id"]) == id:
			return n
	return NODES[0]


static func node_name(id: String) -> String:
	return str(get_node_def(id).get("name", id))


static func node_biome(id: String) -> String:
	return str(get_node_def(id).get("biome", "jungle"))


static func node_pos(id: String) -> Vector2:
	return get_node_def(id).get("pos", Vector2(760, 370)) as Vector2


static func neighbors_of(id: String) -> Array:
	return get_node_def(id).get("neighbors", []) as Array


static func biome_specialty(biome: String) -> Dictionary:
	match biome:
		"coast":
			return {"label": "Seafood Coast", "loot": "Rich in Meat & Reef Fish (+Meat odds)", "shelter": "Exposed to Salt Squalls", "diet_bias": "meat", "special_mult": 1.0, "col": Color("2ec4b6")}
		"beach":
			return {"label": "Wreckage Shore", "loot": "Balanced Snacks + Washed-Up Gear (1.35x Specials)", "shelter": "Exposed to Cyclones & Heat", "diet_bias": "balanced", "special_mult": 1.35, "col": Color("ffb703")}
		"jungle":
			return {"label": "Fruit Canopy", "loot": "Lush Fruit & Herbs (+Veg odds)", "shelter": "Shaded! -1 Cyclone & Heat dmg", "diet_bias": "veg", "special_mult": 0.9, "col": Color("2d9d61")}
		"marsh":
			return {"label": "Mangrove Bayou", "loot": "Hearty Grubs, Roots & Gear (1.15x Specials)", "shelter": "Watch for Marsh Mosquitoes", "diet_bias": "balanced", "special_mult": 1.15, "col": Color("70b85d")}
		"waterfall":
			return {"label": "Mineral Springs", "loot": "Fresh Fruit & Herbs (+Veg odds)", "shelter": "Shaded from Heatwaves", "diet_bias": "veg", "special_mult": 1.0, "col": Color("06d6a0")}
		"bunker":
			return {"label": "Dharma Vault", "loot": "2x Tactical Gear (Idols, Flares, Talismans!)", "shelter": "Sheltered! -1 Cyclone & Heat dmg", "diet_bias": "balanced", "special_mult": 2.0, "col": Color("9b5de5")}
		"ruins":
			return {"label": "Ancient Relics", "loot": "1.8x Tactical Relics & High-HP Rations", "shelter": "High-stakes Mystery Trials", "diet_bias": "balanced", "special_mult": 1.8, "col": Color("e9963e")}
		"cliff":
			return {"label": "Signal Overlook", "loot": "Sea Birds & Rescue Gear (+Meat, 1.3x Specials)", "shelter": "Exposed to Gales & Ashfall", "diet_bias": "meat", "special_mult": 1.3, "col": Color("ff6b57")}
		"volcano":
			return {"label": "Volcanic Peak", "loot": "High-Yield +2/+3 Rations & 1.6x Specials!", "shelter": "Harsh! Ashfall & Tremors", "diet_bias": "high_tier", "special_mult": 1.6, "col": Color("ff4d6d")}
	return {"label": "Island Trail", "loot": "Balanced island loot", "shelter": "Standard terrain", "diet_bias": "balanced", "special_mult": 1.0, "col": P.MINT}


static func reachable_from(start_id: String, max_steps: int = 1, blocked: Dictionary = {}) -> Array:
	var visited := {start_id: 0}
	var q: Array = [start_id]
	var out: Array = [start_id]
	while not q.is_empty():
		var cur: String = str(q.pop_front())
		var dist: int = int(visited[cur])
		if dist >= max_steps:
			continue
		for nb_v in neighbors_of(cur):
			var nb := str(nb_v)
			if not visited.has(nb) and not bool(blocked.get(nb, false)):
				visited[nb] = dist + 1
				out.append(nb)
				q.append(nb)
	return out


static func shortest_path(start_id: String, goal_id: String) -> Array:
	if start_id == "" or goal_id == "" or start_id == goal_id:
		return [goal_id]
	var prev := {start_id: ""}
	var q: Array = [start_id]
	while not q.is_empty():
		var cur := str(q.pop_front())
		if cur == goal_id:
			break
		for nb_v in neighbors_of(cur):
			var nb := str(nb_v)
			if not prev.has(nb):
				prev[nb] = cur
				q.append(nb)
	if not prev.has(goal_id):
		return [start_id, goal_id]
	var path: Array = []
	var step := goal_id
	while step != "":
		path.push_front(step)
		step = str(prev.get(step, ""))
	return path


static func closest_three(pt: Vector2) -> Array:
	var scored: Array = []
	for n in NODES:
		var p: Vector2 = n["pos"]
		scored.append([p.distance_squared_to(pt), str(n["id"])])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return [str(scored[0][1]), str(scored[1][1]), str(scored[2][1])]


static func random_drop_point(rng: RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randf_range(210.0, 1300.0), rng.randf_range(120.0, 610.0))


# =================================================================== Widescreen Storybook Island Rendering

static func ocean_colors(time_phase: String) -> Dictionary:
	if time_phase == "sunset":
		return {
			"sea_deep": Color("4a1e54"), "sea_mid": Color("b8445c"), "sea_bright": Color("f59842"),
			"sea_foam": Color("ffe3b3"), "sand": Color("f0b467"), "sand_hi": Color("ffe0a3"),
			"grass": Color("4a8a56"), "mid": Color("2a5e44"), "canopy_hi": Color("82bd6a"),
			"clearing_grass": Color("72b068"), "clearing_sand": Color("f7cb82"),
			"high": Color("734357"), "high_hi": Color("9a5d6d"), "cliff": Color("d9764e"),
		}
	elif time_phase == "night":
		return {
			"sea_deep": Color("0d132b"), "sea_mid": Color("17284f"), "sea_bright": Color("244a7a"),
			"sea_foam": Color("70a4d8"), "sand": Color("656887"), "sand_hi": Color("8487a8"),
			"grass": Color("1c4d4a"), "mid": Color("13343a"), "canopy_hi": Color("2c6e66"),
			"clearing_grass": Color("2c6960"), "clearing_sand": Color("7a7d9e"),
			"high": Color("373257"), "high_hi": Color("524a7a"), "cliff": Color("59476e"),
		}
	return {
		"sea_deep": Color("0b6585"), "sea_mid": Color("158ea8"), "sea_bright": Color("2ed4c0"),
		"sea_foam": Color("d8fcf6"), "sand": Color("f5cb73"), "sand_hi": Color("ffeaad"),
		"grass": Color("3bb568"), "mid": Color("23854e"), "canopy_hi": Color("70db80"),
		"clearing_grass": Color("6ed67c"), "clearing_sand": Color("ffe29e"),
		"high": Color("725b6d"), "high_hi": Color("967b8d"), "cliff": Color("e07553"),
	}


static func _offset_poly(pts: Array, ctr: Vector2, scale_k: float, shift: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		var p: Vector2 = pts[i]
		out[i] = ctr + (p - ctr) * scale_k + shift
	return out


static func _smooth_catmull(pts: PackedVector2Array, subdiv: int = 3) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	for i in n:
		var p0 := pts[(i - 1 + n) % n]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n]
		for s in subdiv:
			var u := float(s) / float(subdiv)
			var u2 := u * u
			var u3 := u2 * u
			var q := 0.5 * ((2.0 * p1) + (-p0 + p2) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3)
			out.append(q)
	return out


static func _draw_ellipse_fill(ci: CanvasItem, ctr: Vector2, rx: float, ry: float, fill: Color, outline: Color = Color(0, 0, 0, 0), ow: float = 0.0, segs: int = 28) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs)
	for i in segs:
		var a := float(i) * TAU / float(segs)
		pts[i] = ctr + Vector2(cos(a) * rx, sin(a) * ry)
	ci.draw_colored_polygon(pts, fill)
	if ow > 0.0 and outline.a > 0.01:
		pts.append(pts[0])
		ci.draw_polyline(pts, outline, ow, true)


static func _draw_ellipse_ring(ci: CanvasItem, ctr: Vector2, rx: float, ry: float, col: Color, w: float, segs: int = 32) -> void:
	var pts := PackedVector2Array()
	pts.resize(segs + 1)
	for i in segs + 1:
		var a := float(i) * TAU / float(segs)
		pts[i] = ctr + Vector2(cos(a) * rx, sin(a) * ry)
	ci.draw_polyline(pts, col, w, true)


static func draw_island(ci: CanvasItem, rect: Rect2, t: float, time_phase: String, weather_id: String,
		highlights: Dictionary = {}, selected_id: String = "", hover_id: String = "",
		scorched: Dictionary = {}, beacons: Dictionary = {}, drop_pt: Vector2 = Vector2(-1, -1),
		full_bleed: bool = true, rescue_id: String = "", goal_nodes: Dictionary = {},
		supply_id: String = "", camp_nodes: Dictionary = {}) -> void:
	var sx := rect.size.x / MAP_W
	var sy := rect.size.y / MAP_H
	var sc := minf(sx, sy)
	var ox := rect.position.x + (rect.size.x - MAP_W * sc) * 0.5
	var oy := rect.position.y + (rect.size.y - MAP_H * sc) * 0.5
	var xf := func(p: Vector2) -> Vector2:
		return Vector2(ox + p.x * sc, oy + p.y * sc)

	var pal := ocean_colors(time_phase)
	var sea_deep: Color = pal["sea_deep"]
	var sea_mid: Color = pal["sea_mid"]
	var sea_bright: Color = pal["sea_bright"]
	var sea_foam: Color = pal["sea_foam"]

	# --- 1) RICH TROPICAL OCEAN + BATHYMETRY SUNBURST + OFFSHORE SEA-STACKS ---
	if full_bleed:
		ci.draw_rect(rect, sea_deep)
	else:
		P.draw_card(ci, rect, sea_deep, P.INK, 24, 3, 0.24)
	for bi in 8:
		var by := rect.position.y + float(bi) * (rect.size.y / 8.0)
		var frac := float(bi) / 7.0
		var bc := sea_deep.lerp(sea_mid, sin(frac * PI) * 0.78)
		ci.draw_rect(Rect2(rect.position.x, by, rect.size.x, rect.size.y / 8.0 + 2.0), Color(bc.r, bc.g, bc.b, 0.46))

	# Gentle retro sunburst rays across the ocean
	var ray_c: Vector2 = xf.call(Vector2(760, 360))
	for ri in 16:
		var a0 := float(ri) * TAU / 16.0 + t * 0.018
		var a1 := a0 + (TAU / 16.0) * 0.38
		ci.draw_colored_polygon(PackedVector2Array([
			ray_c, ray_c + Vector2(cos(a0), sin(a0)) * 1550.0 * sc, ray_c + Vector2(cos(a1), sin(a1)) * 1550.0 * sc
		]), Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.07))

	# Offshore drifting manta ray silhouette in the turquoise southwest shallows!
	var mr_ang := t * 0.28
	var mr_c: Vector2 = xf.call(Vector2(66.0 + cos(mr_ang) * 24.0, 445.0 + sin(mr_ang) * 32.0))
	var mr_col := Color(sea_deep.darkened(0.28).r, sea_deep.darkened(0.28).g, sea_deep.darkened(0.28).b, 0.45)
	ci.draw_colored_polygon(PackedVector2Array([
		mr_c + Vector2(0, -14) * sc, mr_c + Vector2(18, 2) * sc, mr_c + Vector2(0, 10) * sc, mr_c + Vector2(-18, 2) * sc
	]), mr_col)
	ci.draw_line(mr_c + Vector2(0, 10) * sc, mr_c + Vector2(sin(t * 4.0) * 5.0, 24) * sc, mr_col, 2.2 * sc, true)

	# Stylized animated ocean wave glints
	for wi in 30:
		var wx := fposmod(float(wi) * 89.0 + t * 12.0, MAP_W + 220.0) - 110.0
		var wy := 24.0 + float((wi * 53) % int(MAP_H - 36))
		var wp: Vector2 = xf.call(Vector2(wx, wy))
		var wlen := (22.0 + float(wi % 3) * 10.0) * sc
		ci.draw_line(wp - Vector2(wlen * 0.5, 0), wp + Vector2(wlen * 0.5, 0), Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.30), 2.4 * sc, true)

	# Tiny offshore rocky sea-stacks & foam collars!
	for rk in [[Vector2(62, 198), 16.0], [Vector2(1466, 512), 18.0], [Vector2(1454, 152), 13.0]]:
		var rp: Vector2 = xf.call(rk[0] as Vector2)
		var rr: float = float(rk[1]) * sc
		_draw_ellipse_fill(ci, rp + Vector2(0, 4 * sc), rr * 1.45, rr * 0.85, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.45))
		_draw_ellipse_fill(ci, rp, rr, rr * 0.72, pal["high"], P.INK, 2.2 * sc)
		_draw_ellipse_fill(ci, rp + Vector2(-rr * 0.2, -rr * 0.18), rr * 0.45, rr * 0.30, pal["high_hi"])

	# Sunset Sun / Night Crescent Moon & Starfield
	if time_phase == "sunset":
		var sun_c: Vector2 = xf.call(Vector2(1418, 86))
		ci.draw_circle(sun_c, 78.0 * sc, Color(1.0, 0.62, 0.25, 0.26))
		ci.draw_circle(sun_c, 46.0 * sc, Color("ffb703"))
		ci.draw_arc(sun_c, 46.0 * sc, 0.0, TAU, 32, P.INK, 2.6 * sc, true)
	elif time_phase == "night":
		var moon_c: Vector2 = xf.call(Vector2(1410, 84))
		ci.draw_circle(moon_c, 52.0 * sc, Color(0.65, 0.80, 1.0, 0.22))
		ci.draw_circle(moon_c, 26.0 * sc, Color("fff6cc"))
		ci.draw_circle(moon_c + Vector2(9 * sc, -6 * sc), 22.0 * sc, sea_deep)
		for si in 40:
			var sp: Vector2 = xf.call(Vector2(-40 + (si * 127) % 1600, 14 + (si * 43) % 150))
			var tw := 0.4 + 0.6 * sin(t * 2.8 + float(si) * 1.4)
			ci.draw_circle(sp, (2.0 + float(si % 2)) * sc, Color(1.0, 0.96, 0.78, tw * 0.88))

	# --- 2) HUGE WIDESCREEN SCALLOPED ISLAND SILHOUETTE & LAYERED BIOMES! ---
	var ctr := Vector2(760, 370)
	var surf_k := 1.0 + sin(t * 2.0) * 0.011
	var coast_smooth := _smooth_catmull(PackedVector2Array(COAST_POLY), 3)
	var reef_outer := _smooth_catmull(_offset_poly(COAST_POLY, ctr, 1.095 * surf_k), 3)
	var foam_ring := _smooth_catmull(_offset_poly(COAST_POLY, ctr, 1.036 * surf_k), 3)
	var coast_shadow := _smooth_catmull(_offset_poly(COAST_POLY, ctr, 1.0, Vector2(9, 13)), 3)

	# Outer shallow turquoise coral shelf + Coral Lagoon crescent atoll reef!
	_draw_scaled_poly(ci, reef_outer, ox, oy, sc, Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.36))
	var atoll_c: Vector2 = xf.call(Vector2(158, 560))
	ci.draw_arc(atoll_c, 84.0 * sc, 0.35, PI * 1.55, 24, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.55), 5.2 * sc, true)
	ci.draw_arc(atoll_c, 64.0 * sc, 0.65, PI * 1.35, 20, Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.65), 4.2 * sc, true)

	# Animated foaming surf rim & bold comic coastline drop shadow
	_draw_scaled_poly(ci, foam_ring, ox, oy, sc, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.76))
	_draw_scaled_poly(ci, coast_shadow, ox, oy, sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.40))
	# Sun-baked golden sandy shoreline
	_draw_scaled_poly(ci, coast_smooth, ox, oy, sc, pal["sand"], P.INK, 3.8 * sc)

	# Golden beach dune ripples & tiny coastal pebbles
	for di in 5:
		var d0: Vector2 = xf.call(Vector2(345 + float(di) * 195, 646 + float(di % 2) * 8))
		ci.draw_arc(d0, 48.0 * sc, PI * 1.15, PI * 1.85, 12, Color(pal["sand_hi"].r, pal["sand_hi"].g, pal["sand_hi"].b, 0.75), 3.0 * sc, true)

	# Lush organic coastal jungle & deep interior rainforest
	_draw_scaled_poly(ci, _smooth_catmull(PackedVector2Array(JUNGLE_POLY), 3), ox, oy, sc, pal["grass"], Color(P.INK.r, P.INK.g, P.INK.b, 0.52), 2.4 * sc)
	_draw_scaled_poly(ci, _smooth_catmull(PackedVector2Array(DEEP_CANOPY_POLY), 3), ox, oy, sc, pal["mid"])

	# Rich Layered Tropical Canopy Foliage Domes nestled cleanly BETWEEN clearings!
	var canopy_domes := [
		[Vector2(358, 412), 46.0], [Vector2(422, 466), 38.0], [Vector2(372, 266), 34.0],
		[Vector2(616, 232), 40.0], [Vector2(624, 366), 44.0], [Vector2(806, 408), 48.0],
		[Vector2(898, 258), 42.0], [Vector2(986, 294), 34.0], [Vector2(768, 536), 38.0],
		[Vector2(506, 538), 32.0], [Vector2(1118, 488), 36.0], [Vector2(474, 198), 36.0],
	]
	for cd in canopy_domes:
		var cp: Vector2 = xf.call(cd[0] as Vector2)
		var cr: float = float(cd[1]) * sc
		ci.draw_circle(cp + Vector2(4 * sc, 6 * sc), cr, Color(P.INK.r, P.INK.g, P.INK.b, 0.22))
		ci.draw_circle(cp, cr, pal["mid"])
		ci.draw_circle(cp + Vector2(-cr * 0.22, -cr * 0.20), cr * 0.68, pal["grass"])
		ci.draw_circle(cp + Vector2(-cr * 0.30, -cr * 0.30), cr * 0.34, Color(pal["canopy_hi"].r, pal["canopy_hi"].g, pal["canopy_hi"].b, 0.72))

	# Northern Ember Caldera: Faceted Volcanic Peak, Rock Ridges & Pulsing Magma Veins!
	var volc_poly := _smooth_catmull(PackedVector2Array(VOLCANO_POLY), 2)
	_draw_scaled_poly(ci, volc_poly, ox, oy, sc, pal["high"], P.INK, 3.0 * sc)
	var ridge_hi := PackedVector2Array([xf.call(Vector2(598, 162)), xf.call(Vector2(692, 74)), xf.call(Vector2(760, 86)), xf.call(Vector2(710, 174))])
	ci.draw_colored_polygon(ridge_hi, Color(pal["high_hi"].r, pal["high_hi"].g, pal["high_hi"].b, 0.72))
	var lava_a := 0.65 + 0.35 * sin(t * 3.8)
	ci.draw_polyline(PackedVector2Array([xf.call(Vector2(786, 114)), xf.call(Vector2(842, 138)), xf.call(Vector2(886, 164))]), Color(1.0, 0.34, 0.22, lava_a), 3.6 * sc, true)
	ci.draw_polyline(PackedVector2Array([xf.call(Vector2(732, 114)), xf.call(Vector2(674, 142)), xf.call(Vector2(628, 162))]), Color(1.0, 0.58, 0.16, lava_a * 0.88), 3.0 * sc, true)

	# Eastern Signal Bluffs Terracotta Peninsula Mesa!
	_draw_scaled_poly(ci, _smooth_catmull(PackedVector2Array(BLUFF_POLY), 2), ox, oy, sc, pal["cliff"], P.INK, 2.8 * sc)
	var mesa_top := PackedVector2Array([xf.call(Vector2(1240, 272)), xf.call(Vector2(1344, 260)), xf.call(Vector2(1378, 344)), xf.call(Vector2(1254, 362))])
	ci.draw_colored_polygon(mesa_top, Color(pal["cliff"].lightened(0.20)))

	# Winding Sparkling Emerald River from Caldera -> Emerald Falls -> Mangrove Marsh -> South Cove!
	var river := PackedVector2Array([
		xf.call(Vector2(764, 142)), xf.call(Vector2(776, 212)), xf.call(Vector2(772, 270)),
		xf.call(Vector2(834, 374)), xf.call(Vector2(920, 466)), xf.call(Vector2(986, 566)), xf.call(Vector2(1018, 654)),
	])
	ci.draw_polyline(river, P.INK, 14.0 * sc, true)
	ci.draw_polyline(river, sea_foam, 10.0 * sc, true)
	ci.draw_polyline(river, sea_bright, 6.2 * sc, true)
	# Animated sparkling river flow dashes!
	for ri in 6:
		var u_f := fposmod(t * 0.22 + float(ri) / 6.0, 0.92)
		var seg_f := u_f * float(river.size() - 1)
		var si := mini(river.size() - 2, int(floor(seg_f)))
		var rp0 := river[si].lerp(river[si + 1], seg_f - float(si))
		var rp1 := river[si].lerp(river[si + 1], minf(1.0, seg_f - float(si) + 0.16))
		ci.draw_line(rp0, rp1, Color(1.0, 1.0, 1.0, 0.72), 2.4 * sc, true)

	# --- 3) TEXTURED SANDY FOOTPATHS CONNECTING ALL 12 CLEARINGS! ---
	var drawn_edges := {}
	for n in NODES:
		var a_id := str(n["id"])
		var pa: Vector2 = xf.call(n["pos"])
		for nb_v in (n["neighbors"] as Array):
			var b_id := str(nb_v)
			var key := (a_id + "|" + b_id) if a_id < b_id else (b_id + "|" + a_id)
			if drawn_edges.has(key):
				continue
			drawn_edges[key] = true
			var pb: Vector2 = xf.call(node_pos(b_id))
			var hi_edge: bool = (a_id == selected_id and highlights.has(b_id)) or (b_id == selected_id and highlights.has(a_id))
			_draw_path(ci, pa, pb, sc, hi_edge, time_phase, t)

	# --- 3.5) PARACHUTE DRIFT LINES (drawn cleanly BEHIND clearings & nameplates!) ---
	if drop_pt.x >= 0.0:
		var dp0: Vector2 = xf.call(drop_pt)
		for hid in highlights:
			var hp0: Vector2 = xf.call(node_pos(str(hid)))
			ci.draw_line(dp0, hp0, Color(1.0, 0.96, 0.85, 0.78), 3.4 * sc, true)

	# --- 4) THE 12 WIDE, HAND-CRAFTED SCENIC CLEARINGS FOR CHARACTERS TO MILL ABOUT! ---
	var f_ui := P.font_ui()
	for n in NODES:
		var nid := str(n["id"])
		var np: Vector2 = xf.call(n["pos"])
		var biome := str(n["biome"])
		var is_hi := highlights.has(nid)
		var is_sel := nid == selected_id
		var is_hov := nid == hover_id
		var is_scorch := bool(scorched.get(nid, false))
		var has_beacon := bool(beacons.get(nid, false))

		_draw_node_clearing(ci, np, nid, biome, pal, sc, t, time_phase, is_hi, highlights.get(nid, P.MINT), is_sel, is_hov, is_scorch, has_beacon)

		# Cozy crackling campfire perched on the clearing rim during Sunset Camp & Night!
		if time_phase in ["sunset", "night"] and bool(camp_nodes.get(nid, false)):
			var fp := np + Vector2(35.0 * sc, 11.0 * sc)
			var fl := 1.0 + sin(t * 14.0 + np.x) * 0.16
			ci.draw_circle(fp, 24.0 * sc * fl, Color(1.0, 0.68, 0.22, 0.26))
			ci.draw_line(fp + Vector2(-9, 3) * sc, fp + Vector2(9, -3) * sc, Color("6b3f22"), 3.6 * sc, true)
			ci.draw_line(fp + Vector2(-9, -3) * sc, fp + Vector2(9, 3) * sc, Color("6b3f22"), 3.6 * sc, true)
			ci.draw_circle(fp + Vector2(0, -4) * sc, 7.2 * sc * fl, Color("ff6b35"))
			ci.draw_circle(fp + Vector2(0, -5) * sc, 4.2 * sc * fl, P.BUTTER)

		# Physical Day 7 Golden Supply Drop Crate + tiny billowing parachute on the clearing's left shoulder!
		if supply_id != "" and nid == supply_id:
			var sp := np + Vector2(-64.0 * sc, -12.0 * sc + sin(t * 4.0) * 2.5 * sc)
			ci.draw_arc(sp + Vector2(0, -20) * sc, 13.0 * sc, PI, TAU, 14, P.PAPER, 8.0 * sc, true)
			ci.draw_arc(sp + Vector2(0, -20) * sc, 17.0 * sc, PI, TAU, 14, P.INK, 1.8 * sc, true)
			ci.draw_line(sp + Vector2(-10, -20) * sc, sp + Vector2(-6, -4) * sc, P.INK, 1.5 * sc)
			ci.draw_line(sp + Vector2(10, -20) * sc, sp + Vector2(6, -4) * sc, P.INK, 1.5 * sc)
			ci.draw_rect(Rect2(sp + Vector2(-10, -6) * sc, Vector2(20, 16) * sc), P.BUTTER)
			ci.draw_rect(Rect2(sp + Vector2(-10, -6) * sc, Vector2(20, 16) * sc), P.INK, false, 2.2 * sc)
			ci.draw_line(sp + Vector2(-10, 2) * sc, sp + Vector2(10, 2) * sc, P.ROSE, 3.0 * sc)
			var sr := Rect2(sp.x - 32.0 * sc, sp.y + 12.0 * sc, 64.0 * sc, 16.0 * sc)
			P.draw_pill(ci, sr, P.BUTTER, P.INK, 2)
			P.draw_text_centered(ci, f_ui, sr.get_center(), "CRATE!", int(maxf(8.5, 9.5 * sc)), P.INK)

		# Clean readable location nameplate!
		# When highlighted (Move/Parachute), sit the nameplate cleanly ABOVE the clearing
		# so the lower rim is 100% open for the HUGE clickable FORAGE HERE / MOVE & FORAGE button!
		var nm := str(n["name"])
		var nfs := int(clampf(12.5 * sc, 11.0, 15.0))
		var nw := f_ui.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x + 18.0 * sc
		var py_off := (-60.0 * sc) if is_hi else (35.0 * sc)
		var pr := Rect2(np.x - nw * 0.5, np.y + py_off, nw, 21.0 * sc)
		var pill_bg := P.BUTTER if is_sel else (P.PAPER if not is_hi else P.PAPER_WARM)
		P.draw_pill(ci, pr, pill_bg, P.INK, 2)
		P.draw_text_centered(ci, f_ui, pr.get_center(), nm, nfs, P.INK)

		if has_beacon:
			var bp := np + Vector2(46.0 * sc, -26.0 * sc)
			ci.draw_circle(bp + Vector2(2, 2), 12.0 * sc, P.INK)
			ci.draw_circle(bp, 12.0 * sc, P.BUTTER)
			ci.draw_arc(bp, 12.0 * sc, 0.0, TAU, 18, P.INK, 2.4 * sc, true)
			P.draw_text_centered(ci, f_ui, bp, "★", int(maxf(11.0, 14.0 * sc)), P.INK)
		elif bool(goal_nodes.get(nid, false)):
			var gp := np + Vector2(48.0 * sc, -26.0 * sc + sin(t * 4.5 + np.x) * 3.0 * sc)
			var gr := Rect2(gp.x - 28.0 * sc, gp.y - 10.0 * sc, 56.0 * sc, 20.0 * sc)
			P.draw_pill(ci, gr, P.BUTTER, P.INK, 2)
			P.draw_text_centered(ci, f_ui, gr.get_center(), "★ GOAL", int(maxf(9.0, 10.5 * sc)), P.INK)
		if rescue_id != "" and nid == rescue_id:
			var rp_y := (-88.0 * sc) if is_hi else (-70.0 * sc)
			var r_bob := sin(t * 5.0) * 3.0 * sc
			var rr := Rect2(np.x - 48.0 * sc, np.y + rp_y + r_bob, 96.0 * sc, 21.0 * sc)
			P.draw_pill(ci, rr, P.PEACH, P.INK, 2)
			P.draw_text_centered(ci, f_ui, rr.get_center(), "★ RESCUE!", int(maxf(9.5, 11.5 * sc)), P.INK)
		if is_scorch:
			var lr := Rect2(np.x - 30 * sc, np.y - 68 * sc, 60 * sc, 18 * sc)
			P.draw_pill(ci, lr, P.ROSE, P.INK, 2)
			P.draw_text_centered(ci, f_ui, lr.get_center(), "LAVA!", int(maxf(9.0, 11.0 * sc)), P.PAPER)

	# --- 5) AMBIENT ISLAND FLORA, PALM TREES, HIBISCUS BLOOMS, VOLCANO STEAM & SEAGULLS! ---
	_draw_ambient_island_life(ci, ox, oy, sc, t, time_phase)

	# --- 6) PARACHUTE DROP CROSSHAIR ---
	if drop_pt.x >= 0.0:
		var dp: Vector2 = xf.call(drop_pt)
		var dp_r := (20.0 + sin(t * 6.0) * 3.5) * sc
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.PAPER, 5.5 * sc, true)
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.ROSE, 3.2 * sc, true)
		ci.draw_line(dp - Vector2(dp_r + 8, 0), dp + Vector2(dp_r + 8, 0), P.ROSE, 3.0 * sc, true)
		ci.draw_line(dp - Vector2(0, dp_r + 8), dp + Vector2(0, dp_r + 8), P.ROSE, 3.0 * sc, true)

	_draw_weather_overlay(ci, rect, weather_id, t, sc)


## Renders each of the 12 nodes as a wide, inviting, biome-tailored clearing/campsite meadow
## with unique storybook props arranged cleanly around its perimeter so characters can mill inside!
static func _draw_node_clearing(ci: CanvasItem, c: Vector2, nid: String, biome: String, pal: Dictionary,
		sc: float, t: float, time_phase: String, is_hi: bool, hi_col: Color, is_sel: bool, is_hov: bool,
		is_scorch: bool, has_beacon: bool) -> void:
	var rx := 52.0 * sc
	var ry := 33.0 * sc

	# Pulsing glowing landing/selection ring around reachable clearings!
	if is_hi:
		var pulse := 1.0 + 0.065 * sin(t * 5.2)
		_draw_ellipse_fill(ci, c, rx * 1.24 * pulse, ry * 1.28 * pulse, Color(hi_col.r, hi_col.g, hi_col.b, 0.30))
		_draw_ellipse_ring(ci, c, rx * 1.15 * pulse, ry * 1.18 * pulse, P.PAPER, 6.0 * sc)
		_draw_ellipse_ring(ci, c, rx * 1.15 * pulse, ry * 1.18 * pulse, hi_col, 3.4 * sc)
	elif is_sel or is_hov:
		_draw_ellipse_ring(ci, c, rx * 1.10, ry * 1.12, P.BUTTER if is_sel else P.PAPER, 3.6 * sc)

	# Ground clearing color tailored to each biome!
	var ground_c: Color = pal["clearing_grass"]
	var rim_c: Color = pal["grass"]
	match biome:
		"beach":
			ground_c = pal["clearing_sand"]
			rim_c = pal["sand"].darkened(0.12)
		"coast":
			ground_c = Color("8ef0e2") if time_phase == "day" else (Color("f0bf8a") if time_phase == "sunset" else Color("416d8a"))
			rim_c = pal["sea_bright"]
		"ruins":
			ground_c = Color("f0cfa0") if time_phase != "night" else Color("6e6782")
			rim_c = Color("c99255") if time_phase != "night" else Color("4a4561")
		"bunker":
			ground_c = Color("c9c4d6") if time_phase != "night" else Color("585573")
			rim_c = Color("8a84a3")
		"cliff":
			ground_c = Color("f2a47e") if time_phase != "night" else Color("6e557d")
			rim_c = pal["cliff"].darkened(0.14)
		"volcano":
			ground_c = Color("997d8a") if time_phase != "night" else Color("524869")
			rim_c = Color("573f4d")
		"marsh":
			ground_c = Color("8cc973") if time_phase == "day" else (Color("78a662") if time_phase == "sunset" else Color("2f6356"))
			rim_c = Color("468049")
	if is_scorch:
		ground_c = Color("6b2535")
		rim_c = P.ROSE

	# Soft ground shadow + crisp comic clearing pad + inner warm sunlit center
	_draw_ellipse_fill(ci, c + Vector2(3 * sc, 5 * sc), rx + 2.0 * sc, ry + 2.0 * sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.34))
	_draw_ellipse_fill(ci, c, rx, ry, rim_c, P.INK, 2.8 * sc)
	_draw_ellipse_fill(ci, c + Vector2(0, -1.5 * sc), rx * 0.87, ry * 0.83, ground_c)

	# Bespoke perimeter landmarks framing the open center where characters mill!
	match nid:
		"coral_reef":
			# Half-submerged white & orange airplane wing + pink coral + starfish!
			var wing := PackedVector2Array([c + Vector2(-56, -8) * sc, c + Vector2(-34, -22) * sc, c + Vector2(-24, -10) * sc, c + Vector2(-46, 2) * sc])
			ci.draw_colored_polygon(wing, P.PAPER)
			ci.draw_polyline(PackedVector2Array([wing[0], wing[1], wing[2], wing[3], wing[0]]), P.INK, 2.0 * sc, true)
			ci.draw_line(c + Vector2(-48, -6) * sc, c + Vector2(-33, -15) * sc, P.PEACH, 3.2 * sc, true)
			# Pink coral branches on right edge
			for k in 3:
				var ca := -0.6 + float(k) * 0.55
				ci.draw_line(c + Vector2(44, 10) * sc, c + Vector2(44 + sin(ca) * 14, -4) * sc, P.ROSE, 3.6 * sc, true)
			# Cute tiny orange starfish on bottom-left edge
			ci.draw_circle(c + Vector2(-34, 18) * sc, 4.5 * sc, P.PEACH)
		"wreckage_beach":
			# Smoking Flight TSI-26 striped airplane tail fin + pastel suitcase + tiny campfire ring!
			var wt := c + Vector2(-48, -10) * sc
			var tail := PackedVector2Array([wt + Vector2(-16, 12) * sc, wt + Vector2(14, 12) * sc, wt + Vector2(22, -26) * sc, wt + Vector2(4, -24) * sc])
			ci.draw_colored_polygon(tail, P.PAPER)
			ci.draw_polyline(PackedVector2Array([tail[0], tail[1], tail[2], tail[3], tail[0]]), P.INK, 2.4 * sc, true)
			ci.draw_line(wt + Vector2(4, -12) * sc, wt + Vector2(19, -12) * sc, P.PEACH, 4.5 * sc, true)
			for sm in 2:
				var su := fposmod(t * 0.35 + float(sm) * 0.5, 1.0)
				ci.draw_circle(wt + Vector2(10 - su * 14, -26 - su * 24) * sc, (4.5 + su * 6.5) * sc, Color(0.92, 0.90, 0.94, (1.0 - su) * 0.52))
			# Cute pastel suitcase on right sand edge!
			ci.draw_rect(Rect2(c + Vector2(36, 4) * sc, Vector2(16, 12) * sc), P.LAVENDER)
			ci.draw_rect(Rect2(c + Vector2(36, 4) * sc, Vector2(16, 12) * sc), P.INK, false, 1.8 * sc)
		"driftwood_point":
			# Weathered timber pier jutting into surf + stacked driftwood logs!
			var dp := c + Vector2(40, 12) * sc
			ci.draw_line(dp, dp + Vector2(34, 15) * sc, P.INK, 9.5 * sc, true)
			ci.draw_line(dp, dp + Vector2(34, 15) * sc, Color("b36e3b"), 6.2 * sc, true)
			for plk in 3:
				var pp := dp.lerp(dp + Vector2(30, 13) * sc, float(plk + 1) / 4.0)
				ci.draw_line(pp + Vector2(-4, 5) * sc, pp + Vector2(4, -5) * sc, P.INK, 2.0 * sc, true)
			# Driftwood log bench on left edge
			ci.draw_line(c + Vector2(-48, 8) * sc, c + Vector2(-28, 16) * sc, Color("8f552d"), 5.5 * sc, true)
		"tide_pools":
			# Sparkling azure tidepool puddles + pink sea-cave rocks behind!
			_draw_ellipse_fill(ci, c + Vector2(-38, -14) * sc, 15 * sc, 9 * sc, Color("3a86ff"), P.INK, 1.8 * sc)
			_draw_ellipse_fill(ci, c + Vector2(40, 10) * sc, 13 * sc, 8 * sc, Color("56d0ff"), P.INK, 1.8 * sc)
			ci.draw_circle(c + Vector2(-38, -14) * sc, 4.0 * sc, P.ROSE)
			ci.draw_circle(c + Vector2(40, 10) * sc, 3.2 * sc, P.BUTTER)
		"bamboo_grove":
			# Swaying jade bamboo stalks flanking left & right of clearing!
			for side_v in [-1.0, 1.0]:
				var side := float(side_v)
				for bi in 3:
					var bx := c.x + side * (44.0 + float(bi) * 6.5) * sc
					var by := c.y + (10.0 - float(bi) * 6.0) * sc
					var sw := sin(t * 2.4 + float(bi) + side) * 2.6 * sc
					ci.draw_line(Vector2(bx, by), Vector2(bx + sw, by - 28.0 * sc), P.INK, 5.2 * sc, true)
					ci.draw_line(Vector2(bx, by), Vector2(bx + sw, by - 28.0 * sc), Color("59cf78"), 2.8 * sc, true)
		"mangrove_marsh":
			# Wooden marsh boardwalk planks + pink lotus lilypads!
			for pi in 5:
				var lx := c.x - 24.0 * sc + float(pi) * 12.0 * sc
				ci.draw_line(Vector2(lx, c.y + 12 * sc), Vector2(lx, c.y + 22 * sc), Color("9e683b"), 4.2 * sc, true)
			for lp in [Vector2(-46, 10), Vector2(46, -8)]:
				var lpos := c + (lp as Vector2) * sc
				ci.draw_circle(lpos, 8.5 * sc, Color("2e9c58"))
				ci.draw_circle(lpos + Vector2(1, -2) * sc, 3.8 * sc, P.ROSE)
		"signal_cliff":
			# Blazing signal-fire stone brazier + fluttering rescue flag on right ledge!
			var fp := c + Vector2(44, -14) * sc
			ci.draw_rect(Rect2(fp + Vector2(-8, 0) * sc, Vector2(16, 10) * sc), Color("594c57"))
			var f_sz := (11.0 if has_beacon else 6.5) + sin(t * 8.0) * 2.0
			ci.draw_circle(fp + Vector2(0, -4) * sc, f_sz * sc, Color("ff6b35"))
			ci.draw_circle(fp + Vector2(0, -6) * sc, f_sz * 0.55 * sc, P.BUTTER)
			# Flagpole on left cliff rim
			ci.draw_line(c + Vector2(-46, 8) * sc, c + Vector2(-46, -20) * sc, P.INK, 2.6 * sc, true)
			ci.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-46, -20) * sc, c + Vector2(-28, -15 + sin(t * 5.0) * 2.0) * sc, c + Vector2(-46, -10) * sc
			]), P.ROSE)
		"banyan_canopy":
			# Giant leafy banyan boughs arching over left & right edges + hanging fruit lanterns!
			for side_v in [-1.0, 1.0]:
				var side := float(side_v)
				var bc := c + Vector2(side * 48.0, -14.0) * sc
				ci.draw_circle(bc, 16.0 * sc, pal["mid"])
				ci.draw_circle(bc + Vector2(-3 * sc, -4 * sc), 10.0 * sc, pal["canopy_hi"])
				ci.draw_circle(bc + Vector2(-side * 8.0, 12.0) * sc, 4.2 * sc, P.BUTTER)
		"dharma_bunker":
			# Iconic round steel Dharma Hatch door on top-left edge + blinking radio antenna!
			var hc := c + Vector2(-44, -16) * sc
			ci.draw_circle(hc, 14.5 * sc, Color("706a8f"))
			ci.draw_arc(hc, 14.5 * sc, 0.0, TAU, 20, P.INK, 2.6 * sc, true)
			ci.draw_line(hc - Vector2(9, 0) * sc, hc + Vector2(9, 0) * sc, P.INK, 2.4 * sc)
			ci.draw_line(hc - Vector2(0, 9) * sc, hc + Vector2(0, 9) * sc, P.INK, 2.4 * sc)
			# Radio tower on right edge
			var rt := c + Vector2(46, -10) * sc
			ci.draw_line(rt + Vector2(0, 14) * sc, rt + Vector2(4, -22) * sc, P.INK, 2.6 * sc, true)
			ci.draw_circle(rt + Vector2(4, -22) * sc, 4.0 * sc, P.ROSE if sin(t * 5.5) > 0.0 else P.BUTTER)
		"misty_falls":
			# Foaming twin waterfall plunge pool behind top-right rim + tiny mist rainbow!
			var wp := c + Vector2(40, -16) * sc
			var wr := (18.0 + sin(t * 5.0) * 2.5) * sc
			ci.draw_circle(wp, wr, Color(pal["sea_foam"].r, pal["sea_foam"].g, pal["sea_foam"].b, 0.65))
			ci.draw_circle(wp, wr * 0.65, Color(pal["sea_bright"].r, pal["sea_bright"].g, pal["sea_bright"].b, 0.80))
			ci.draw_arc(wp + Vector2(0, -6) * sc, 15.0 * sc, PI * 1.15, PI * 1.85, 12, Color(1.0, 0.82, 0.35, 0.65), 3.0 * sc, true)
		"ancient_temple":
			# Etched sun-dial mosaic ring in flagstone plaza + sandstone temple pillars & lintel!
			_draw_ellipse_ring(ci, c, rx * 0.56, ry * 0.52, Color(0.65, 0.42, 0.16, 0.45), 2.2 * sc)
			var sr := c + Vector2(44, -14) * sc
			ci.draw_rect(Rect2(sr + Vector2(-12, -12) * sc, Vector2(6, 20) * sc), Color("e6a65c"))
			ci.draw_rect(Rect2(sr + Vector2(6, -12) * sc, Vector2(6, 20) * sc), Color("e6a65c"))
			ci.draw_rect(Rect2(sr + Vector2(-16, -17) * sc, Vector2(32, 6) * sc), Color("f5c882"))
			ci.draw_rect(Rect2(sr + Vector2(-16, -17) * sc, Vector2(32, 6) * sc), P.INK, false, 1.8 * sc)
			# Crumbling broken pillar on left edge
			ci.draw_rect(Rect2(c + Vector2(-50, -6) * sc, Vector2(7, 14) * sc), Color("e6a65c"))
			ci.draw_rect(Rect2(c + Vector2(-50, -6) * sc, Vector2(7, 14) * sc), P.INK, false, 1.6 * sc)
		"volcano_rim":
			# Glowing volcanic crater vent on top rim + jagged basalt crags!
			var vc := c + Vector2(0, -28) * sc
			_draw_ellipse_fill(ci, vc, 22.0 * sc, 9.0 * sc, Color("381824"), P.INK, 2.2 * sc)
			_draw_ellipse_fill(ci, vc, 14.0 * sc, 5.2 * sc, Color(1.0, 0.38 + 0.18 * sin(t * 4.5), 0.18, 0.95))
			for side_v in [-1.0, 1.0]:
				var side := float(side_v)
				var crg := PackedVector2Array([
					c + Vector2(side * 44, 6) * sc, c + Vector2(side * 52, -14) * sc, c + Vector2(side * 60, 6) * sc
				])
				ci.draw_colored_polygon(crg, Color("4a3847"))


static func _draw_ambient_island_life(ci: CanvasItem, ox: float, oy: float, sc: float, t: float, time_phase: String) -> void:
	var xf := func(p: Vector2) -> Vector2:
		return Vector2(ox + p.x * sc, oy + p.y * sc)

	# 14 Lush Swaying Tropical Palms with coconuts tucked cleanly between clearings!
	var palms := [
		Vector2(354, 594), Vector2(760, 636), Vector2(316, 428), Vector2(408, 376),
		Vector2(698, 392), Vector2(860, 356), Vector2(1148, 558), Vector2(546, 208),
		Vector2(952, 212), Vector2(1214, 434), Vector2(280, 250), Vector2(1168, 258),
		Vector2(842, 558), Vector2(444, 524),
	]
	var leaf_c := Color("18614f") if time_phase == "night" else Color("177a47")
	var leaf_hi := Color("2e8a73") if time_phase == "night" else Color("4cd17a")
	var trunk_c := Color("594452") if time_phase == "night" else Color("a86534")
	for i in palms.size():
		var pp: Vector2 = xf.call(palms[i])
		var sway := sin(t * 2.0 + float(i)) * 3.0 * sc
		var top := pp + Vector2(sway, -21.0 * sc)
		ci.draw_line(pp, top, P.INK, 6.0 * sc, true)
		ci.draw_line(pp, top, trunk_c, 3.4 * sc, true)
		for f in 5:
			var fa := -PI * 0.92 + float(f) * 0.46
			var tip := top + Vector2(cos(fa) * 15.0 * sc, sin(fa) * 8.5 * sc)
			ci.draw_line(top, tip, leaf_c, 4.4 * sc, true)
			ci.draw_line(top, tip, leaf_hi, 2.0 * sc, true)
		ci.draw_circle(top + Vector2(-2, 3) * sc, 2.6 * sc, Color("6b3f22"))
		ci.draw_circle(top + Vector2(3, 3) * sc, 2.6 * sc, Color("6b3f22"))

	# Vibrant Tropical Hibiscus Blooms & Tiny Meadow Grass Tufts dotting the rainforest!
	if time_phase != "night":
		var flowers := [
			Vector2(374, 488), Vector2(564, 384), Vector2(812, 466),
			Vector2(1018, 324), Vector2(452, 236), Vector2(886, 294),
		]
		for fi in flowers.size():
			var fp: Vector2 = xf.call(flowers[fi])
			ci.draw_circle(fp, 4.2 * sc, P.ROSE if fi % 2 == 0 else P.BUTTER)
			ci.draw_circle(fp, 1.8 * sc, P.PAPER)
		var tufts := [
			Vector2(450, 412), Vector2(544, 520), Vector2(726, 444), Vector2(864, 404),
			Vector2(666, 294), Vector2(1042, 244), Vector2(362, 344), Vector2(1062, 466),
		]
		for tu in tufts:
			var tp_g: Vector2 = xf.call(tu as Vector2)
			ci.draw_line(tp_g, tp_g + Vector2(-4, -7) * sc, Color("177a47", 0.72), 2.0 * sc, true)
			ci.draw_line(tp_g, tp_g + Vector2(1, -9) * sc, Color("4cd17a", 0.78), 2.0 * sc, true)
			ci.draw_line(tp_g, tp_g + Vector2(5, -6) * sc, Color("177a47", 0.72), 2.0 * sc, true)

	# Soft Lazy Tropical Cloud Shadows drifting gently across the island!
	if time_phase == "day":
		for cli in 2:
			var cx := fposmod(float(cli) * 840.0 + t * 14.0, MAP_W + 340.0) - 170.0
			var cy := 180.0 + float(cli) * 280.0
			var cp: Vector2 = xf.call(Vector2(cx, cy))
			_draw_ellipse_fill(ci, cp, 96.0 * sc, 34.0 * sc, Color(0.05, 0.14, 0.22, 0.055))
			_draw_ellipse_fill(ci, cp + Vector2(44, -10) * sc, 64.0 * sc, 26.0 * sc, Color(0.05, 0.14, 0.22, 0.045))

	# Rising Caldera Steam Rings from Ember Caldera!
	var vp: Vector2 = xf.call(Vector2(760, 72))
	for k in 3:
		var u := fposmod(t * 0.28 + float(k) * 0.33, 1.0)
		var sp := vp + Vector2(sin(u * 5.0 + float(k)) * 12.0 * sc, -u * 36.0 * sc)
		ci.draw_circle(sp, (7.0 + u * 11.0) * sc, Color(1.0, 0.92, 0.88, (1.0 - u) * 0.55))

	# 5 Soaring Animated Tropical Seagulls gliding gracefully across the island!
	for gi in 5:
		var gx := fposmod(float(gi) * 340.0 + t * (22.0 + float(gi % 2) * 8.0), MAP_W + 180.0) - 90.0
		var gy := 46.0 + float(gi % 3) * 185.0 + sin(t * 1.4 + float(gi)) * 14.0
		var gp: Vector2 = xf.call(Vector2(gx, gy))
		var flap := sin(t * 7.5 + float(gi) * 2.0) * 5.0 * sc
		var gc := Color(1.0, 0.98, 0.94, 0.85) if time_phase != "night" else Color(0.85, 0.90, 1.0, 0.45)
		ci.draw_line(gp + Vector2(-9 * sc, flap), gp, gc, 2.2 * sc, true)
		ci.draw_line(gp, gp + Vector2(9 * sc, flap), gc, 2.2 * sc, true)


static func draw_node_tooltip(ci: CanvasItem, rect: Rect2, node_id: String, scorched: bool = false,
		lit: bool = false, has_supply: bool = false, occupants: Array = []) -> void:
	if node_id == "":
		return
	var nd := get_node_def(node_id)
	var spec := biome_specialty(str(nd["biome"]))
	var np := map_to_screen(rect, nd["pos"] as Vector2)
	var tw := 312.0
	var lines: Array = [
		[str(spec["loot"]), P.INK],
		[str(spec["shelter"]), P.INK_SOFT],
	]
	if has_supply:
		lines.append(["★ GOLDEN SUPPLY DROP HERE!", P.BUTTER_DEEP])
	if scorched:
		lines.append(["LAVA FLOODED (-2 HP/night!)", P.ROSE_DEEP])
	if lit:
		lines.append(["✦ OBJECTIVE ACTIVE HERE", P.MINT_DEEP])
	if not occupants.is_empty():
		lines.append(["Camped here: " + ", ".join(occupants), P.LAVENDER_DEEP])

	var th := 52.0 + float(lines.size()) * 22.0 + 12.0
	var tx := np.x + 56.0
	if tx + tw > rect.end.x - 18.0:
		tx = np.x - tw - 56.0
	var ty := clampf(np.y - th * 0.5, rect.position.y + 64.0, rect.end.y - th - 16.0)
	var tr := Rect2(tx, ty, tw, th)

	P.draw_card(ci, tr, P.PAPER, P.INK, 16, 3, 0.24)
	var hdr_r := Rect2(tr.position.x + 6, tr.position.y + 6, tr.size.x - 12, 30)
	P.draw_pill(ci, hdr_r, spec["col"], P.INK, 2)
	P.draw_text_centered(ci, P.font_ui(), hdr_r.get_center(), "%s • %s" % [str(nd["name"]), str(spec["label"])], 13, P.INK)
	var ly := tr.position.y + 56.0
	for ln in lines:
		var txt := str(ln[0])
		if txt.length() > 42:
			txt = txt.substr(0, 39) + "..."
		P.draw_text(ci, P.font_body(), Vector2(tr.position.x + 14, ly), txt, 13, ln[1])
		ly += 22.0


static func map_to_screen(rect: Rect2, map_pt: Vector2) -> Vector2:
	var sc := minf(rect.size.x / MAP_W, rect.size.y / MAP_H)
	var ox := rect.position.x + (rect.size.x - MAP_W * sc) * 0.5
	var oy := rect.position.y + (rect.size.y - MAP_H * sc) * 0.5
	return Vector2(ox + map_pt.x * sc, oy + map_pt.y * sc)


static func screen_to_map(rect: Rect2, screen_pt: Vector2) -> Vector2:
	var sc := maxf(0.001, minf(rect.size.x / MAP_W, rect.size.y / MAP_H))
	var ox := rect.position.x + (rect.size.x - MAP_W * sc) * 0.5
	var oy := rect.position.y + (rect.size.y - MAP_H * sc) * 0.5
	return Vector2((screen_pt.x - ox) / sc, (screen_pt.y - oy) / sc)


static func hit_test_node(rect: Rect2, screen_pt: Vector2, radius_map: float = 54.0) -> String:
	var mp := screen_to_map(rect, screen_pt)
	var best_id := ""
	var best_d := radius_map * radius_map
	for n in NODES:
		var d := mp.distance_squared_to(n["pos"] as Vector2)
		if d < best_d:
			best_d = d
			best_id = str(n["id"])
	return best_id


static func _draw_scaled_poly(ci: CanvasItem, pts: PackedVector2Array, ox: float, oy: float, sc: float,
		fill: Color, outline: Color = Color(0, 0, 0, 0), ow: float = 0.0) -> void:
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		out[i] = Vector2(ox + pts[i].x * sc, oy + pts[i].y * sc)
	ci.draw_colored_polygon(out, fill)
	if ow > 0.0 and outline.a > 0.01:
		out.append(out[0])
		ci.draw_polyline(out, outline, ow, true)


static func _draw_path(ci: CanvasItem, pa: Vector2, pb: Vector2, sc: float, highlighted: bool, time_phase: String, t: float = 0.0) -> void:
	var mid := (pa + pb) * 0.5
	var perp := (pb - pa).normalized().orthogonal()
	var ctrl := mid + perp * (11.0 * sc)
	var steps := 16
	var prev := pa
	for i in range(1, steps + 1):
		var u := float(i) / float(steps)
		var q := (1.0 - u) * (1.0 - u) * pa + 2.0 * (1.0 - u) * u * ctrl + u * u * pb
		if highlighted:
			ci.draw_line(prev, q, P.INK, 10.5 * sc, true)
			var pulse_c := P.BUTTER.lerp(P.MINT, 0.5 + 0.5 * sin(t * 5.0 - float(i) * 0.4))
			ci.draw_line(prev, q, pulse_c, 6.0 * sc, true)
		else:
			# Subtle sandy-dirt footpath track!
			var dirt_c := Color(0.88, 0.78, 0.58, 0.42) if time_phase != "night" else Color(0.75, 0.80, 0.95, 0.25)
			ci.draw_line(prev, q, dirt_c, 6.2 * sc, true)
			if i % 2 == 1:
				var dash_c := Color(1.0, 0.96, 0.85, 0.72) if time_phase == "night" else Color(P.INK.r, P.INK.g, P.INK.b, 0.58)
				ci.draw_line(prev, q, dash_c, 2.8 * sc, true)
		prev = q


static func _draw_weather_overlay(ci: CanvasItem, rect: Rect2, weather_id: String, t: float, sc: float) -> void:
	match weather_id:
		"monsoon", "cyclone", "sunshower":
			var n := 48 if weather_id != "sunshower" else 20
			var slant := 20.0 if weather_id == "cyclone" else 7.0
			for i in n:
				var rx := fposmod(float(i) * 53.0 + t * slant * 9.0, rect.size.x - 20.0) + rect.position.x + 10.0
				var ry := fposmod(float(i) * 89.0 + t * 310.0, rect.size.y - 20.0) + rect.position.y + 10.0
				ci.draw_line(Vector2(rx, ry), Vector2(rx + slant * sc, ry + 18.0 * sc), Color(0.85, 0.96, 1.0, 0.52), 2.0 * sc)
		"ashfall":
			for i in 34:
				var ax := fposmod(float(i) * 67.0 + sin(t + float(i)) * 22.0, rect.size.x - 20.0) + rect.position.x + 10.0
				var ay := fposmod(float(i) * 53.0 + t * 44.0, rect.size.y - 20.0) + rect.position.y + 10.0
				ci.draw_circle(Vector2(ax, ay), 2.8 * sc, Color(0.25, 0.20, 0.28, 0.55))
		"fireflies", "biolume":
			for i in 28:
				var fx := rect.position.x + 60.0 + fposmod(float(i) * 83.0 + sin(t * 0.8 + float(i)) * 28.0, rect.size.x - 120.0)
				var fy := rect.position.y + 60.0 + fposmod(float(i) * 61.0 + cos(t * 0.9 + float(i)) * 24.0, rect.size.y - 120.0)
				var a := 0.35 + 0.65 * sin(t * 3.5 + float(i) * 1.7)
				var col := Color("ffdd4a", a * 0.92) if weather_id == "fireflies" else Color("4ef7e2", a * 0.92)
				ci.draw_circle(Vector2(fx, fy), 4.5 * sc, col)
		"magnetic_fog", "sea_mist":
			for i in 6:
				var mx := rect.position.x + fposmod(float(i) * 260.0 + t * 18.0, rect.size.x)
				var my := rect.position.y + 110.0 + float(i) * 110.0
				ci.draw_circle(Vector2(mx, my), 120.0 * sc, Color(0.90, 0.86, 1.0, 0.14))
		"rainbow":
			var rc := Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.72)
			var rcols := [P.ROSE, P.PEACH, P.BUTTER, P.MINT, P.PERIWINKLE, P.LAVENDER]
			for ri in rcols.size():
				var col: Color = rcols[ri]
				ci.draw_arc(rc, (460.0 - float(ri) * 9.0) * sc, PI * 1.15, PI * 1.85, 36, Color(col.r, col.g, col.b, 0.32), 8.5 * sc, true)
