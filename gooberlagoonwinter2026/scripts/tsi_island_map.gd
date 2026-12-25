extends RefCounted
## TRIVIA SURVIVAL ISLAND — Hand-Crafted Organic 12-Node Tropical-Jackbox Island Map!
## Bespoke scalloped bays & coves, layered coral reef atoll, golden sand dunes, lush rainforest
## canopy domes, faceted volcanic caldera with glowing magma veins, foaming waterfall plunge pool,
## Flight TSI-26 tail wreckage on Wreckage Beach, Hatch door, Sunstone pillars, soaring seagulls,
## lifted south coast (100% clear above bottom cards & Move buttons!), & zero route overlaps!

const P := preload("res://scripts/tsi_pastel_theme.gd")

const MAP_W := 1200.0
const MAP_H := 690.0

## All 12 nodes lifted cleanly in y=96..556 so ALL 12 locations stay 100% visible & unobstructed
## above the bottom character cards, tucked card hand, and Move action pills!
const NODES := [
	{
		"id": "coral_reef", "name": "Coral Lagoon", "biome": "coast",
		"pos": Vector2(182, 468), "col": "2ec4b6", "accent": "0a5c54",
		"desc": "Crystal turquoise reef shallows & a half-submerged airplane wing.",
		"neighbors": ["wreckage_beach", "tide_pools"],
	},
	{
		"id": "wreckage_beach", "name": "Wreckage Beach", "biome": "beach",
		"pos": Vector2(418, 554), "col": "ffb703", "accent": "7a4b00",
		"desc": "Sun-baked golden sandbar strewn with suitcases and smoking fuselage.",
		"neighbors": ["coral_reef", "bamboo_grove", "driftwood_point"],
	},
	{
		"id": "driftwood_point", "name": "Driftwood Point", "biome": "beach",
		"pos": Vector2(768, 556), "col": "f79d42", "accent": "7c3a0a",
		"desc": "Weathered timber headland overlooking the open shipping lanes.",
		"neighbors": ["wreckage_beach", "mangrove_marsh", "signal_cliff"],
	},
	{
		"id": "tide_pools", "name": "Tidepool Cove", "biome": "coast",
		"pos": Vector2(188, 294), "col": "3a86ff", "accent": "103b85",
		"desc": "Vibrant anemone basins, sea caves, and scurrying reef critters.",
		"neighbors": ["coral_reef", "banyan_canopy", "dharma_bunker"],
	},
	{
		"id": "bamboo_grove", "name": "Whispering Bamboo", "biome": "jungle",
		"pos": Vector2(495, 424), "col": "43aa6f", "accent": "145230",
		"desc": "Swaying jade stalks hiding fresh shoots and rustling eyes.",
		"neighbors": ["wreckage_beach", "banyan_canopy", "mangrove_marsh"],
	},
	{
		"id": "mangrove_marsh", "name": "Mangrove Marsh", "biome": "marsh",
		"pos": Vector2(746, 446), "col": "70b85d", "accent": "29521e",
		"desc": "Tangled stilt roots, lantern fireflies, and watchful crocs.",
		"neighbors": ["driftwood_point", "bamboo_grove", "ancient_temple"],
	},
	{
		"id": "signal_cliff", "name": "Signal Bluffs", "biome": "cliff",
		"pos": Vector2(1028, 304), "col": "ff6b57", "accent": "851d10",
		"desc": "Soaring terracotta cliffs where rescue choppers can spot smoke.",
		"neighbors": ["driftwood_point", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "banyan_canopy", "name": "Banyan Canopy", "biome": "jungle",
		"pos": Vector2(400, 268), "col": "2d9d61", "accent": "0f4d2c",
		"desc": "Cathedral-tall banyan branches draped in sweet fruit vines.",
		"neighbors": ["tide_pools", "bamboo_grove", "misty_falls"],
	},
	{
		"id": "dharma_bunker", "name": "The Hatch Bunker", "biome": "bunker",
		"pos": Vector2(300, 140), "col": "9b5de5", "accent": "3c1675",
		"desc": "A mysterious rusted steel hatch humming beneath mossy ferns.",
		"neighbors": ["tide_pools", "volcano_rim"],
	},
	{
		"id": "misty_falls", "name": "Emerald Falls", "biome": "waterfall",
		"pos": Vector2(605, 232), "col": "06d6a0", "accent": "065c44",
		"desc": "Sparkling freshwater plunge pool beneath twin waterfalls.",
		"neighbors": ["banyan_canopy", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "ancient_temple", "name": "Sunstone Ruins", "biome": "ruins",
		"pos": Vector2(864, 344), "col": "e9963e", "accent": "733b07",
		"desc": "Carved sandstone pillars, golden idols, and forgotten riddles.",
		"neighbors": ["mangrove_marsh", "signal_cliff", "misty_falls"],
	},
	{
		"id": "volcano_rim", "name": "Ember Caldera", "biome": "volcano",
		"pos": Vector2(602, 98), "col": "ff4d6d", "accent": "7d0f26",
		"desc": "Steaming volcanic summit with sweeping views of the whole island.",
		"neighbors": ["dharma_bunker", "misty_falls", "signal_cliff"],
	},
]

# Hand-crafted organic scalloped coastline silhouette (34 custom contour vertices!)
const COAST_POLY := [
	Vector2(505, 58), Vector2(602, 46), Vector2(705, 56), Vector2(800, 88),
	Vector2(888, 134), Vector2(968, 186), Vector2(1046, 224), Vector2(1098, 286),
	Vector2(1088, 360), Vector2(1024, 412), Vector2(986, 468), Vector2(932, 532),
	Vector2(842, 586), Vector2(738, 606), Vector2(636, 594), Vector2(546, 588),
	Vector2(452, 608), Vector2(342, 592), Vector2(246, 558), Vector2(154, 524),
	Vector2(114, 464), Vector2(138, 404), Vector2(124, 346), Vector2(120, 272),
	Vector2(166, 210), Vector2(218, 146), Vector2(288, 96), Vector2(394, 74),
]

const JUNGLE_POLY := [
	Vector2(495, 114), Vector2(605, 116), Vector2(716, 128), Vector2(810, 162),
	Vector2(898, 212), Vector2(952, 268), Vector2(948, 358), Vector2(918, 434),
	Vector2(854, 502), Vector2(762, 534), Vector2(656, 526), Vector2(548, 528),
	Vector2(442, 534), Vector2(334, 514), Vector2(244, 464), Vector2(216, 386),
	Vector2(212, 294), Vector2(248, 218), Vector2(326, 152), Vector2(416, 124),
]

const DEEP_CANOPY_POLY := [
	Vector2(465, 194), Vector2(598, 182), Vector2(726, 206), Vector2(822, 264),
	Vector2(836, 358), Vector2(786, 434), Vector2(682, 466), Vector2(534, 468),
	Vector2(404, 444), Vector2(328, 368), Vector2(324, 272), Vector2(388, 210),
]

const VOLCANO_POLY := [
	Vector2(422, 134), Vector2(468, 76), Vector2(548, 58), Vector2(616, 54),
	Vector2(692, 68), Vector2(756, 102), Vector2(786, 152), Vector2(716, 184),
	Vector2(624, 174), Vector2(544, 182), Vector2(452, 172),
]

const BLUFF_POLY := [
	Vector2(944, 246), Vector2(1018, 232), Vector2(1078, 278), Vector2(1076, 352),
	Vector2(1014, 392), Vector2(946, 376), Vector2(922, 312),
]

static var _by_id: Dictionary = {}


static func _ensure_index() -> void:
	if not _by_id.is_empty():
		return
	for n in NODES:
		_by_id[str(n["id"])] = n


static func get_node_def(id: String) -> Dictionary:
	_ensure_index()
	return _by_id.get(id, NODES[0])


static func node_name(id: String) -> String:
	return str(get_node_def(id).get("name", id))


static func node_biome(id: String) -> String:
	return str(get_node_def(id).get("biome", "jungle"))


static func node_pos(id: String) -> Vector2:
	return get_node_def(id).get("pos", Vector2(600, 345)) as Vector2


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
	return Vector2(rng.randf_range(190.0, 1010.0), rng.randf_range(108.0, 548.0))


# =================================================================== Hand-Crafted Organic Island Rendering

static func ocean_colors(time_phase: String) -> Dictionary:
	if time_phase == "sunset":
		return {
			"sea_deep": Color("542359"), "sea_mid": Color("c44e5e"), "sea_bright": Color("f59842"),
			"sea_foam": Color("ffe3b3"), "sand": Color("f0b467"), "sand_hi": Color("ffd794"),
			"grass": Color("4e8756"), "mid": Color("2f6346"), "canopy_hi": Color("7ab569"),
			"high": Color("754457"), "high_hi": Color("995c6b"), "cliff": Color("d9764e"),
		}
	elif time_phase == "night":
		return {
			"sea_deep": Color("0f152e"), "sea_mid": Color("1a2a52"), "sea_bright": Color("244775"),
			"sea_foam": Color("6da0d4"), "sand": Color("656682"), "sand_hi": Color("8284a3"),
			"grass": Color("1d4d4a"), "mid": Color("14363b"), "canopy_hi": Color("2b6b63"),
			"high": Color("383357"), "high_hi": Color("504878"), "cliff": Color("57466b"),
		}
	return {
		"sea_deep": Color("0d6b8a"), "sea_mid": Color("1793ab"), "sea_bright": Color("2ed1be"),
		"sea_foam": Color("d4fcf4"), "sand": Color("f5ca73"), "sand_hi": Color("ffe5a3"),
		"grass": Color("3cb368"), "mid": Color("248750"), "canopy_hi": Color("69d47c"),
		"high": Color("755e6e"), "high_hi": Color("967a8a"), "cliff": Color("e07553"),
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


static func draw_island(ci: CanvasItem, rect: Rect2, t: float, time_phase: String, weather_id: String,
		highlights: Dictionary = {}, selected_id: String = "", hover_id: String = "",
		scorched: Dictionary = {}, beacons: Dictionary = {}, drop_pt: Vector2 = Vector2(-1, -1),
		full_bleed: bool = true) -> void:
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

	# --- 1) RICH TROPICAL OCEAN + BATHYMETRY SUNBURST ---
	if full_bleed:
		ci.draw_rect(rect, sea_deep)
	else:
		P.draw_card(ci, rect, sea_deep, P.INK, 24, 3, 0.24)
	for bi in 8:
		var by := rect.position.y + float(bi) * (rect.size.y / 8.0)
		var frac := float(bi) / 7.0
		var bc := sea_deep.lerp(sea_mid, sin(frac * PI) * 0.78)
		ci.draw_rect(Rect2(rect.position.x, by, rect.size.x, rect.size.y / 8.0 + 2.0), Color(bc.r, bc.g, bc.b, 0.45))

	# Gentle retro sunburst rays across the ocean
	var ray_c: Vector2 = xf.call(Vector2(600, 330))
	for ri in 14:
		var a0 := float(ri) * TAU / 14.0 + t * 0.022
		var a1 := a0 + (TAU / 14.0) * 0.40
		ci.draw_colored_polygon(PackedVector2Array([
			ray_c, ray_c + Vector2(cos(a0), sin(a0)) * 1250.0 * sc, ray_c + Vector2(cos(a1), sin(a1)) * 1250.0 * sc
		]), Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.075))

	# Stylized animated wave ripples + tiny drifting reef turtle & sail silhouette!
	for wi in 28:
		var wx := fposmod(float(wi) * 73.0 + t * 11.0, MAP_W + 260.0) - 130.0
		var wy := 28.0 + float((wi * 47) % int(MAP_H - 36))
		var wp: Vector2 = xf.call(Vector2(wx, wy))
		var wlen := (24.0 + float(wi % 3) * 11.0) * sc
		ci.draw_line(wp - Vector2(wlen * 0.5, 0), wp + Vector2(wlen * 0.5, 0), Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.34), 2.6 * sc, true)

	# Sunset Sun / Night Crescent Moon & Starfield
	if time_phase == "sunset":
		var sun_c: Vector2 = xf.call(Vector2(1095, 86))
		ci.draw_circle(sun_c, 74.0 * sc, Color(1.0, 0.62, 0.25, 0.28))
		ci.draw_circle(sun_c, 46.0 * sc, Color("ffb703"))
		ci.draw_arc(sun_c, 46.0 * sc, 0.0, TAU, 32, P.INK, 2.6 * sc, true)
	elif time_phase == "night":
		var moon_c: Vector2 = xf.call(Vector2(1090, 84))
		ci.draw_circle(moon_c, 50.0 * sc, Color(0.65, 0.80, 1.0, 0.22))
		ci.draw_circle(moon_c, 26.0 * sc, Color("fff6cc"))
		ci.draw_circle(moon_c + Vector2(9 * sc, -6 * sc), 22.0 * sc, sea_deep)
		for si in 36:
			var sp: Vector2 = xf.call(Vector2(-60 + (si * 107) % 1320, 14 + (si * 43) % 140))
			var tw := 0.4 + 0.6 * sin(t * 2.8 + float(si) * 1.4)
			ci.draw_circle(sp, (2.0 + float(si % 2)) * sc, Color(1.0, 0.96, 0.78, tw * 0.9))

	# --- 2) HAND-CRAFTED ORGANIC SCALLOPED ISLAND SILHOUETTE & LAYERED BIOMES! ---
	var ctr := Vector2(600, 336)
	var surf_k := 1.0 + sin(t * 2.0) * 0.014
	var coast_smooth := _smooth_catmull(PackedVector2Array(COAST_POLY), 3)
	var reef_outer := _smooth_catmull(_offset_poly(COAST_POLY, ctr, 1.13 * surf_k), 3)
	var foam_ring := _smooth_catmull(_offset_poly(COAST_POLY, ctr, 1.045 * surf_k), 3)
	var coast_shadow := _smooth_catmull(_offset_poly(COAST_POLY, ctr, 1.0, Vector2(9, 12)), 3)

	# Outer shallow turquoise coral lagoon shelf + Coral Lagoon crescent atoll ring!
	_draw_scaled_poly(ci, reef_outer, ox, oy, sc, Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.36))
	var atoll_c: Vector2 = xf.call(Vector2(142, 488))
	ci.draw_arc(atoll_c, 68.0 * sc, 0.4, PI * 1.55, 22, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.55), 5.0 * sc, true)
	ci.draw_arc(atoll_c, 52.0 * sc, 0.7, PI * 1.35, 18, Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.65), 4.0 * sc, true)
	# Animated foaming surf rim
	_draw_scaled_poly(ci, foam_ring, ox, oy, sc, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.74))
	# Bold Jackbox shadow beneath the entire organic coastline
	_draw_scaled_poly(ci, coast_shadow, ox, oy, sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.40))
	# Sun-baked golden sandy beaches with crisp dark comic ink outline!
	_draw_scaled_poly(ci, coast_smooth, ox, oy, sc, pal["sand"], P.INK, 3.8 * sc)
	# Subtle golden beach dune contour highlights along south cove
	for di in 4:
		var d0: Vector2 = xf.call(Vector2(305 + float(di) * 145, 566 + float(di % 2) * 8))
		ci.draw_arc(d0, 42.0 * sc, PI * 1.15, PI * 1.85, 12, Color(pal["sand_hi"].r, pal["sand_hi"].g, pal["sand_hi"].b, 0.75), 3.0 * sc, true)

	# Lush organic coastal jungle & deep interior rainforest
	_draw_scaled_poly(ci, _smooth_catmull(PackedVector2Array(JUNGLE_POLY), 3), ox, oy, sc, pal["grass"], Color(P.INK.r, P.INK.g, P.INK.b, 0.55), 2.4 * sc)
	_draw_scaled_poly(ci, _smooth_catmull(PackedVector2Array(DEEP_CANOPY_POLY), 3), ox, oy, sc, pal["mid"])

	# Layered Tropical Canopy Foliage Domes (hand-illustrated tree clusters with sunlit caps!)
	var canopy_domes := [
		[Vector2(342, 312), 42.0], [Vector2(455, 290), 36.0], [Vector2(442, 396), 44.0],
		[Vector2(548, 378), 38.0], [Vector2(676, 355), 34.0], [Vector2(364, 444), 34.0],
		[Vector2(686, 488), 32.0], [Vector2(804, 434), 32.0], [Vector2(374, 186), 34.0],
	]
	for cd in canopy_domes:
		var cp: Vector2 = xf.call(cd[0] as Vector2)
		var cr: float = float(cd[1]) * sc
		ci.draw_circle(cp + Vector2(3 * sc, 5 * sc), cr, Color(P.INK.r, P.INK.g, P.INK.b, 0.22))
		ci.draw_circle(cp, cr, pal["mid"])
		ci.draw_circle(cp + Vector2(-cr * 0.22, -cr * 0.20), cr * 0.65, pal["grass"])
		ci.draw_circle(cp + Vector2(-cr * 0.30, -cr * 0.30), cr * 0.32, Color(pal["canopy_hi"].r, pal["canopy_hi"].g, pal["canopy_hi"].b, 0.65))

	# Northern Ember Caldera: Faceted Volcanic Cone, Rock Ridges & Glowing Magma Veins!
	var volc_poly := _smooth_catmull(PackedVector2Array(VOLCANO_POLY), 2)
	_draw_scaled_poly(ci, volc_poly, ox, oy, sc, pal["high"], P.INK, 3.0 * sc)
	# Sunlit left-face volcanic ridge highlight & glowing lava fissure lines!
	var ridge_hi := PackedVector2Array([xf.call(Vector2(476, 152)), xf.call(Vector2(552, 72)), xf.call(Vector2(602, 84)), xf.call(Vector2(564, 162))])
	ci.draw_colored_polygon(ridge_hi, Color(pal["high_hi"].r, pal["high_hi"].g, pal["high_hi"].b, 0.72))
	var lava_a := 0.65 + 0.35 * sin(t * 3.8)
	ci.draw_polyline(PackedVector2Array([xf.call(Vector2(602, 98)), xf.call(Vector2(648, 126)), xf.call(Vector2(682, 150))]), Color(1.0, 0.35, 0.25, lava_a), 3.4 * sc, true)
	ci.draw_polyline(PackedVector2Array([xf.call(Vector2(602, 98)), xf.call(Vector2(558, 130)), xf.call(Vector2(522, 148))]), Color(1.0, 0.58, 0.18, lava_a * 0.85), 2.8 * sc, true)

	# Eastern Signal Bluffs Terracotta Peninsula Mesa!
	_draw_scaled_poly(ci, _smooth_catmull(PackedVector2Array(BLUFF_POLY), 2), ox, oy, sc, pal["cliff"], P.INK, 2.8 * sc)
	var mesa_top := PackedVector2Array([xf.call(Vector2(962, 266)), xf.call(Vector2(1038, 260)), xf.call(Vector2(1058, 324)), xf.call(Vector2(972, 342))])
	ci.draw_colored_polygon(mesa_top, Color(pal["cliff"].lightened(0.22)))

	# Winding Turquoise River & Foaming Waterfall Plunge Pool at Emerald Falls!
	var river := PackedVector2Array([
		xf.call(Vector2(602, 130)), xf.call(Vector2(610, 192)), xf.call(Vector2(605, 236)),
		xf.call(Vector2(642, 326)), xf.call(Vector2(698, 410)), xf.call(Vector2(768, 524)),
	])
	ci.draw_polyline(river, P.INK, 12.0 * sc, true)
	ci.draw_polyline(river, sea_foam, 8.5 * sc, true)
	ci.draw_polyline(river, sea_bright, 5.0 * sc, true)
	# Animated foaming waterfall plunge pool splash ring right beside Emerald Falls!
	var wf_c: Vector2 = xf.call(Vector2(606, 246))
	var wf_r := (26.0 + sin(t * 5.0) * 3.0) * sc
	ci.draw_circle(wf_c, wf_r, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.55))
	ci.draw_circle(wf_c, wf_r * 0.65, Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.72))

	# Hand-illustrated Scenic Landmarks RIGHT ON THE ISLAND + Palms, Steam & Soaring Seagulls!
	_draw_scenic_landmarks(ci, ox, oy, sc, t, time_phase)

	# --- 3) DISTINCT, ZERO-OVERLAP CONNECTING TRAILS BETWEEN ALL 12 NODES! ---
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
			_draw_path(ci, pa, pb, sc, hi_edge, time_phase)

	# --- 4) THE 12 BOLD JACKBOX-STYLE LANDMARK MEDALLIONS! ---
	var f_ui := P.font_ui()
	for n in NODES:
		var nid := str(n["id"])
		var np: Vector2 = xf.call(n["pos"])
		var col := Color(str(n["col"]))
		var is_hi := highlights.has(nid)
		var is_sel := nid == selected_id
		var is_hov := nid == hover_id
		var is_scorch := bool(scorched.get(nid, false))
		var has_beacon := bool(beacons.get(nid, false))

		if is_hi:
			var hcol: Color = highlights[nid]
			var pulse := 1.0 + 0.14 * sin(t * 5.6)
			ci.draw_circle(np, 39.0 * sc * pulse, Color(hcol.r, hcol.g, hcol.b, 0.36))
			ci.draw_arc(np, 37.0 * sc * pulse, 0.0, TAU, 32, P.PAPER, 5.8 * sc, true)
			ci.draw_arc(np, 37.0 * sc * pulse, 0.0, TAU, 32, hcol, 3.4 * sc, true)
		if is_sel or is_hov:
			ci.draw_arc(np, 32.5 * sc, 0.0, TAU, 28, P.BUTTER if is_sel else P.PAPER, 3.8 * sc, true)

		var r_node := 24.5 * sc
		var bg_c := Color("4f2734") if is_scorch else (col.darkened(0.18) if time_phase == "night" else col)
		ci.draw_circle(np + Vector2(3.5 * sc, 4.5 * sc), r_node + 2.5 * sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.70))
		ci.draw_circle(np, r_node + 3.0 * sc, P.PAPER if not is_scorch else P.ROSE)
		ci.draw_circle(np, r_node, bg_c)
		ci.draw_arc(np, r_node + 3.0 * sc, 0.0, TAU, 28, P.INK, 2.8 * sc, true)

		_draw_node_landmark_icon(ci, np, str(n["biome"]), nid, P.PAPER, sc, t)

		if has_beacon:
			var bp := np + Vector2(21.0 * sc, -21.0 * sc)
			ci.draw_circle(bp + Vector2(2, 2), 11.0 * sc, P.INK)
			ci.draw_circle(bp, 11.0 * sc, P.BUTTER)
			ci.draw_arc(bp, 11.0 * sc, 0.0, TAU, 18, P.INK, 2.4 * sc, true)
			P.draw_text_centered(ci, f_ui, bp, "★", int(maxf(10.0, 14.0 * sc)), P.INK)
		if is_scorch:
			var lr := Rect2(np.x - 28 * sc, np.y - 40 * sc, 56 * sc, 18 * sc)
			P.draw_pill(ci, lr, P.ROSE, P.INK, 2)
			P.draw_text_centered(ci, f_ui, lr.get_center(), "LAVA!", int(maxf(9.0, 11.0 * sc)), P.PAPER)

		var nm := str(n["name"])
		var nfs := int(clampf(12.5 * sc, 11.0, 15.0))
		var nw := f_ui.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x + 18.0 * sc
		var pr := Rect2(np.x - nw * 0.5, np.y + r_node + 5.0 * sc, nw, 21.0 * sc)
		var pill_bg := P.BUTTER if (is_hi or is_hov) else P.PAPER
		P.draw_pill(ci, pr, pill_bg, P.INK, 2)
		P.draw_text_centered(ci, f_ui, pr.get_center(), nm, nfs, P.INK)

	if drop_pt.x >= 0.0:
		var dp: Vector2 = xf.call(drop_pt)
		var dp_r := (20.0 + sin(t * 6.0) * 3.5) * sc
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.PAPER, 5.5 * sc, true)
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.ROSE, 3.2 * sc, true)
		ci.draw_line(dp - Vector2(dp_r + 8, 0), dp + Vector2(dp_r + 8, 0), P.ROSE, 3.0 * sc, true)
		ci.draw_line(dp - Vector2(0, dp_r + 8), dp + Vector2(0, dp_r + 8), P.ROSE, 3.0 * sc, true)

	_draw_weather_overlay(ci, rect, weather_id, t, sc)


static func _draw_scenic_landmarks(ci: CanvasItem, ox: float, oy: float, sc: float, t: float, time_phase: String) -> void:
	var xf := func(p: Vector2) -> Vector2:
		return Vector2(ox + p.x * sc, oy + p.y * sc)

	# 1. SMOKING FLIGHT TSI-26 AIRPLANE TAIL WRECKAGE sticking out of Wreckage Beach!!
	var wt: Vector2 = xf.call(Vector2(344, 544))
	var tail := PackedVector2Array([wt + Vector2(-18, 12) * sc, wt + Vector2(18, 12) * sc, wt + Vector2(26, -26) * sc, wt + Vector2(6, -24) * sc])
	ci.draw_colored_polygon(tail, P.PAPER)
	ci.draw_polyline(PackedVector2Array([tail[0], tail[1], tail[2], tail[3], tail[0]]), P.INK, 2.4 * sc, true)
	ci.draw_line(wt + Vector2(6, -12) * sc, wt + Vector2(22, -12) * sc, P.PEACH, 4.5 * sc, true)
	for sm in 2:
		var su := fposmod(t * 0.35 + float(sm) * 0.5, 1.0)
		ci.draw_circle(wt + Vector2(12 - su * 14, -26 - su * 24) * sc, (5.0 + su * 7.0) * sc, Color(0.88, 0.85, 0.90, (1.0 - su) * 0.5))

	# 2. TINY STEEL DHARMA HATCH & RADIO ANTENNA next to The Hatch Bunker!
	var hb: Vector2 = xf.call(Vector2(242, 168))
	ci.draw_rect(Rect2(hb - Vector2(12, 8) * sc, Vector2(24, 16) * sc), Color("79739c"))
	ci.draw_rect(Rect2(hb - Vector2(12, 8) * sc, Vector2(24, 16) * sc), P.INK, false, 2.0 * sc)
	ci.draw_line(hb + Vector2(8, -8) * sc, hb + Vector2(12, -26) * sc, P.INK, 2.2 * sc, true)
	ci.draw_circle(hb + Vector2(12, -26) * sc, 3.0 * sc, P.ROSE if sin(t * 5.0) > 0.0 else P.BUTTER)

	# 3. CARVED SANDSTONE RUINS ARCHWAY beside Sunstone Ruins!
	var sr: Vector2 = xf.call(Vector2(822, 396))
	ci.draw_rect(Rect2(sr + Vector2(-14, -14) * sc, Vector2(6, 18) * sc), Color("e6a65c"))
	ci.draw_rect(Rect2(sr + Vector2(8, -14) * sc, Vector2(6, 18) * sc), Color("e6a65c"))
	ci.draw_rect(Rect2(sr + Vector2(-18, -19) * sc, Vector2(36, 6) * sc), Color("f0be7a"))
	ci.draw_rect(Rect2(sr + Vector2(-18, -19) * sc, Vector2(36, 6) * sc), P.INK, false, 1.8 * sc)

	# 4. TIMBER DRIFTWOOD PIER jutting into the ocean at Driftwood Point!
	var dp: Vector2 = xf.call(Vector2(824, 578))
	ci.draw_line(dp, dp + Vector2(28, 12) * sc, P.INK, 8.0 * sc, true)
	ci.draw_line(dp, dp + Vector2(28, 12) * sc, Color("a66332"), 5.0 * sc, true)

	# 5. Lush Swaying Illustrated Palms (with fuller fronds & coconuts!)
	var palms := [
		Vector2(276, 512), Vector2(564, 548), Vector2(256, 378), Vector2(342, 344),
		Vector2(560, 356), Vector2(686, 344), Vector2(886, 488), Vector2(452, 182),
		Vector2(746, 200), Vector2(944, 404),
	]
	var leaf_c := Color("1a6352") if time_phase == "night" else Color("177a47")
	var leaf_hi := Color("2e8a73") if time_phase == "night" else Color("48c774")
	var trunk_c := Color("594452") if time_phase == "night" else Color("a66434")
	for i in palms.size():
		var pp: Vector2 = xf.call(palms[i])
		var sway := sin(t * 2.1 + float(i)) * 3.0 * sc
		var top := pp + Vector2(sway, -20.0 * sc)
		ci.draw_line(pp, top, P.INK, 6.0 * sc, true)
		ci.draw_line(pp, top, trunk_c, 3.4 * sc, true)
		for f in 5:
			var fa := -PI * 0.92 + float(f) * 0.46
			var tip := top + Vector2(cos(fa) * 15.0 * sc, sin(fa) * 8.5 * sc)
			ci.draw_line(top, tip, leaf_c, 4.4 * sc, true)
			ci.draw_line(top, tip, leaf_hi, 2.0 * sc, true)

	# 6. Rising Caldera Smoke Rings from Ember Caldera!
	var vp: Vector2 = xf.call(Vector2(602, 74))
	for k in 3:
		var u := fposmod(t * 0.28 + float(k) * 0.33, 1.0)
		var sp := vp + Vector2(sin(u * 5.0 + float(k)) * 12.0 * sc, -u * 36.0 * sc)
		ci.draw_circle(sp, (7.0 + u * 11.0) * sc, Color(1.0, 0.92, 0.88, (1.0 - u) * 0.55))

	# 7. Soaring Animated Tropical Seagulls gliding smoothly across the archipelago!
	for gi in 4:
		var gx := fposmod(float(gi) * 320.0 + t * (22.0 + float(gi % 2) * 8.0), MAP_W + 160.0) - 80.0
		var gy := 52.0 + float(gi % 3) * 165.0 + sin(t * 1.4 + float(gi)) * 14.0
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
		lines.append(["🔥 LAVA FLOODED (-2 HP/night!)", P.ROSE_DEEP])
	if lit:
		lines.append(["✦ OBJECTIVE ACTIVE HERE", P.MINT_DEEP])
	if not occupants.is_empty():
		lines.append(["Camped here: " + ", ".join(occupants), P.LAVENDER_DEEP])

	var th := 52.0 + float(lines.size()) * 22.0 + 12.0
	var tx := np.x + 42.0
	if tx + tw > rect.end.x - 18.0:
		tx = np.x - tw - 42.0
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


static func hit_test_node(rect: Rect2, screen_pt: Vector2, radius_map: float = 40.0) -> String:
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


static func _draw_path(ci: CanvasItem, pa: Vector2, pb: Vector2, sc: float, highlighted: bool, time_phase: String) -> void:
	var mid := (pa + pb) * 0.5
	var perp := (pb - pa).normalized().orthogonal()
	var ctrl := mid + perp * (10.0 * sc)
	var steps := 14
	var prev := pa
	for i in range(1, steps + 1):
		var u := float(i) / float(steps)
		var q := (1.0 - u) * (1.0 - u) * pa + 2.0 * (1.0 - u) * u * ctrl + u * u * pb
		if highlighted:
			ci.draw_line(prev, q, P.INK, 9.2 * sc, true)
			ci.draw_line(prev, q, P.BUTTER, 5.2 * sc, true)
		elif i % 2 == 1:
			var col := Color(1.0, 0.96, 0.85, 0.85) if time_phase == "night" else Color(P.INK.r, P.INK.g, P.INK.b, 0.72)
			ci.draw_line(prev, q, col, 3.6 * sc, true)
		prev = q


static func _draw_node_landmark_icon(ci: CanvasItem, c: Vector2, biome: String, _nid: String, acc: Color, sc: float, t: float) -> void:
	match biome:
		"volcano":
			var tri := PackedVector2Array([c + Vector2(-13, 10) * sc, c + Vector2(-4, -10) * sc, c + Vector2(4, -10) * sc, c + Vector2(13, 10) * sc])
			ci.draw_colored_polygon(tri, P.INK)
			ci.draw_circle(c + Vector2(0, -10) * sc, 5.0 * sc, P.BUTTER)
		"bunker":
			ci.draw_circle(c, 11.5 * sc, P.INK)
			ci.draw_circle(c, 7.5 * sc, acc)
			ci.draw_line(c - Vector2(7, 0) * sc, c + Vector2(7, 0) * sc, P.INK, 2.4 * sc)
			ci.draw_line(c - Vector2(0, 7) * sc, c + Vector2(0, 7) * sc, P.INK, 2.4 * sc)
		"waterfall":
			ci.draw_rect(Rect2(c + Vector2(-9, -11) * sc, Vector2(18, 17) * sc), P.INK)
			ci.draw_rect(Rect2(c + Vector2(-5, -10) * sc, Vector2(10, 15) * sc), acc)
			ci.draw_arc(c + Vector2(0, 7) * sc, 9.0 * sc, 0.0, PI, 12, P.INK, 2.6 * sc, true)
		"ruins":
			for sx in [-8.0, 0.0, 8.0]:
				ci.draw_rect(Rect2(c + Vector2(sx - 2.4, -7) * sc, Vector2(4.8, 16) * sc), P.INK)
			ci.draw_rect(Rect2(c + Vector2(-12, -11) * sc, Vector2(24, 5.0) * sc), P.INK)
		"cliff":
			var cl := PackedVector2Array([c + Vector2(-12, 10) * sc, c + Vector2(-8, -9) * sc, c + Vector2(11, -5) * sc, c + Vector2(13, 10) * sc])
			ci.draw_colored_polygon(cl, P.INK)
			ci.draw_line(c + Vector2(0, -8) * sc, c + Vector2(0, -16) * sc, acc, 2.4 * sc)
			ci.draw_circle(c + Vector2(0, -16) * sc, (3.6 + sin(t * 5.0) * 0.9) * sc, P.BUTTER)
		"coast":
			for k in 3:
				var a := -0.7 + float(k) * 0.7
				ci.draw_line(c + Vector2(0, 9) * sc, c + Vector2(sin(a) * 12, -9) * sc, P.INK, 3.2 * sc, true)
		"beach":
			ci.draw_arc(c + Vector2(0, 4) * sc, 11.0 * sc, PI, TAU, 16, P.INK, 3.4 * sc, true)
			ci.draw_line(c + Vector2(-12, 8) * sc, c + Vector2(12, 8) * sc, P.INK, 2.8 * sc, true)
		"marsh":
			for sx in [-7.0, 0.0, 7.0]:
				ci.draw_line(c + Vector2(sx, 10) * sc, c + Vector2(sx, -8) * sc, P.INK, 2.6 * sc, true)
				ci.draw_circle(c + Vector2(sx, -9) * sc, 3.0 * sc, P.BUTTER)
		_:
			ci.draw_line(c + Vector2(0, 11) * sc, c + Vector2(0, -4) * sc, P.INK, 3.4 * sc, true)
			ci.draw_circle(c + Vector2(0, -6) * sc, 8.8 * sc, P.INK)
			ci.draw_circle(c + Vector2(-6, -2) * sc, 5.8 * sc, P.INK)
			ci.draw_circle(c + Vector2(6, -2) * sc, 5.8 * sc, P.INK)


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
				ci.draw_arc(rc, (390.0 - float(ri) * 9.0) * sc, PI * 1.15, PI * 1.85, 36, Color(col.r, col.g, col.b, 0.32), 8.5 * sc, true)
