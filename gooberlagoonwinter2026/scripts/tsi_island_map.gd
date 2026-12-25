extends RefCounted
## TRIVIA SURVIVAL ISLAND — Fullscreen 12-Node Bold Tropical-Jackbox Island Portrait & Graph!
## Vibrant mid-century tropical illustration meets Jackbox game-show punch:
## Rich cerulean ocean / blazing tropical sunset / velvet starlit night, saturated emerald jungle,
## sun-baked gold sand, crisp dark ink outlines, zero overlapping trails (Sunstone Ruins shifted
## cleanly southeast!), biome loot specialties, shortest-path helper, and crisp hover tooltips!

const P := preload("res://scripts/tsi_pastel_theme.gd")

## The 12 distinct island nodes (every node has degree 2 or 3, 100% symmetric, planar, ZERO route overlap!).
## Coordinates live in map-local space (0..1180 x 0..720) — fills the entire widescreen viewport!
const MAP_W := 1180.0
const MAP_H := 720.0

const NODES := [
	{
		"id": "coral_reef", "name": "Coral Lagoon", "biome": "coast",
		"pos": Vector2(180, 520), "col": "2ec4b6", "accent": "0a5c54",
		"desc": "Crystal turquoise reef shallows & a half-submerged airplane wing.",
		"neighbors": ["wreckage_beach", "tide_pools"],
	},
	{
		"id": "wreckage_beach", "name": "Wreckage Beach", "biome": "beach",
		"pos": Vector2(410, 622), "col": "ffb703", "accent": "7a4b00",
		"desc": "Sun-baked golden sandbar strewn with suitcases and smoking fuselage.",
		"neighbors": ["coral_reef", "bamboo_grove", "driftwood_point"],
	},
	{
		"id": "driftwood_point", "name": "Driftwood Point", "biome": "beach",
		"pos": Vector2(755, 624), "col": "f79d42", "accent": "7c3a0a",
		"desc": "Weathered timber headland overlooking the open shipping lanes.",
		"neighbors": ["wreckage_beach", "mangrove_marsh", "signal_cliff"],
	},
	{
		"id": "tide_pools", "name": "Tidepool Cove", "biome": "coast",
		"pos": Vector2(186, 326), "col": "3a86ff", "accent": "103b85",
		"desc": "Vibrant anemone basins, sea caves, and scurrying reef critters.",
		"neighbors": ["coral_reef", "banyan_canopy", "dharma_bunker"],
	},
	{
		"id": "bamboo_grove", "name": "Whispering Bamboo", "biome": "jungle",
		"pos": Vector2(495, 475), "col": "43aa6f", "accent": "145230",
		"desc": "Swaying jade stalks hiding fresh shoots and rustling eyes.",
		"neighbors": ["wreckage_beach", "banyan_canopy", "mangrove_marsh"],
	},
	{
		"id": "mangrove_marsh", "name": "Mangrove Marsh", "biome": "marsh",
		"pos": Vector2(745, 502), "col": "70b85d", "accent": "29521e",
		"desc": "Tangled stilt roots, lantern fireflies, and watchful crocs.",
		"neighbors": ["driftwood_point", "bamboo_grove", "ancient_temple"],
	},
	{
		"id": "signal_cliff", "name": "Signal Bluffs", "biome": "cliff",
		"pos": Vector2(1018, 336), "col": "ff6b57", "accent": "851d10",
		"desc": "Soaring terracotta cliffs where rescue choppers can spot smoke.",
		"neighbors": ["driftwood_point", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "banyan_canopy", "name": "Banyan Canopy", "biome": "jungle",
		"pos": Vector2(398, 298), "col": "2d9d61", "accent": "0f4d2c",
		"desc": "Cathedral-tall banyan branches draped in sweet fruit vines.",
		"neighbors": ["tide_pools", "bamboo_grove", "misty_falls"],
	},
	{
		"id": "dharma_bunker", "name": "The Hatch Bunker", "biome": "bunker",
		"pos": Vector2(296, 152), "col": "9b5de5", "accent": "3c1675",
		"desc": "A mysterious rusted steel hatch humming beneath mossy ferns.",
		"neighbors": ["tide_pools", "volcano_rim"],
	},
	{
		"id": "misty_falls", "name": "Emerald Falls", "biome": "waterfall",
		"pos": Vector2(605, 258), "col": "06d6a0", "accent": "065c44",
		"desc": "Sparkling freshwater plunge pool beneath twin waterfalls.",
		"neighbors": ["banyan_canopy", "ancient_temple", "volcano_rim"],
	},
	{
		# Shifted cleanly SOUTHEAST to leave a huge ~125px gulf below Ember Caldera -> Signal Bluffs!
		"id": "ancient_temple", "name": "Sunstone Ruins", "biome": "ruins",
		"pos": Vector2(856, 384), "col": "e9963e", "accent": "733b07",
		"desc": "Carved sandstone pillars, golden idols, and forgotten riddles.",
		"neighbors": ["mangrove_marsh", "signal_cliff", "misty_falls"],
	},
	{
		"id": "volcano_rim", "name": "Ember Caldera", "biome": "volcano",
		"pos": Vector2(598, 108), "col": "ff4d6d", "accent": "7d0f26",
		"desc": "Steaming volcanic summit with sweeping views of the whole island.",
		"neighbors": ["dharma_bunker", "misty_falls", "signal_cliff"],
	},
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
	return get_node_def(id).get("pos", Vector2(590, 360)) as Vector2


static func neighbors_of(id: String) -> Array:
	return get_node_def(id).get("neighbors", []) as Array


## Distinct Biome Loot Specialties & Shelter Rules — makes choosing your route strategic from Day 1!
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


## Returns all node IDs reachable within `max_steps` (1 normally, 2 with Running Shoes!).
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


## Shortest node-ID path from `start_id` to `goal_id` (used for bouncy character hopping along trails!).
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
	return Vector2(rng.randf_range(190.0, 1000.0), rng.randf_range(120.0, 610.0))


# =================================================================== Fullscreen Bold Tropical-Jackbox Island Portrait!

static func _poly_ellipse(c: Vector2, rx: float, ry: float, n: int = 44, wobble_seed: float = 0.0, wobble_amp: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := float(i) * TAU / float(n)
		var k := 1.0
		if wobble_amp > 0.0:
			k += sin(a * 3.0 + wobble_seed) * wobble_amp + cos(a * 5.0 - wobble_seed * 1.4) * (wobble_amp * 0.55) + sin(a * 7.0 + wobble_seed * 0.7) * (wobble_amp * 0.25)
		pts.append(c + Vector2(cos(a) * rx * k, sin(a) * ry * k))
	return pts


static func ocean_colors(time_phase: String) -> Dictionary:
	if time_phase == "sunset":
		return {
			"sea_deep": Color("5c275e"), "sea_mid": Color("c9545c"), "sea_bright": Color("f49342"),
			"sea_foam": Color("ffe0ad"), "sand": Color("f0b76e"), "grass": Color("538a59"),
			"mid": Color("336b4a"), "high": Color("7d4c5b"), "cliff": Color("d97b54"),
		}
	elif time_phase == "night":
		return {
			"sea_deep": Color("111730"), "sea_mid": Color("1b2b52"), "sea_bright": Color("24416e"),
			"sea_foam": Color("6595c4"), "sand": Color("696880"), "grass": Color("1e4d4b"),
			"mid": Color("153a3e"), "high": Color("3a3559"), "cliff": Color("57496b"),
		}
	return {
		"sea_deep": Color("0f6e8c"), "sea_mid": Color("1995ad"), "sea_bright": Color("2ec4b6"),
		"sea_foam": Color("c9fbf2"), "sand": Color("f5cc78"), "grass": Color("3eb56b"),
		"mid": Color("268f55"), "high": Color("7a6672"), "cliff": Color("e07b5c"),
	}


## Draws the huge, bold, fullscreen tropical island portrait inside `rect`!
## Set `full_bleed = true` to draw edge-to-edge without any outer box border!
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

	# --- 1) RICH TROPICAL OCEAN BACKDROP (edge-to-edge when full_bleed!) ---
	if full_bleed:
		ci.draw_rect(rect, sea_deep)
	else:
		P.draw_card(ci, rect, sea_deep, P.INK, 24, 3, 0.24)
	for bi in 8:
		var by := rect.position.y + float(bi) * (rect.size.y / 8.0)
		var frac := float(bi) / 7.0
		var bc := sea_deep.lerp(sea_mid, sin(frac * PI) * 0.78)
		ci.draw_rect(Rect2(rect.position.x, by, rect.size.x, rect.size.y / 8.0 + 2.0), Color(bc.r, bc.g, bc.b, 0.45))

	# Subtle sunlit retro sunburst rays radiating softly across the ocean!
	var ray_c: Vector2 = xf.call(Vector2(590, 365))
	for ri in 14:
		var a0 := float(ri) * TAU / 14.0 + t * 0.025
		var a1 := a0 + (TAU / 14.0) * 0.42
		ci.draw_colored_polygon(PackedVector2Array([
			ray_c, ray_c + Vector2(cos(a0), sin(a0)) * 1200.0 * sc, ray_c + Vector2(cos(a1), sin(a1)) * 1200.0 * sc
		]), Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.08))

	# Crisp stylized whitecap wave dashes across the sea!
	for wi in 26:
		var wx := fposmod(float(wi) * 71.0 + t * 11.0, MAP_W + 260.0) - 130.0
		var wy := 34.0 + float((wi * 47) % int(MAP_H - 40))
		var wp: Vector2 = xf.call(Vector2(wx, wy))
		var wlen := (26.0 + float(wi % 3) * 11.0) * sc
		ci.draw_line(wp - Vector2(wlen * 0.5, 0), wp + Vector2(wlen * 0.5, 0), Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.34), 2.8 * sc, true)

	# Blazing Sunset Sun OR Starlit Crescent Moon in upper sky/water corner!
	if time_phase == "sunset":
		var sun_c: Vector2 = xf.call(Vector2(1075, 92))
		ci.draw_circle(sun_c, 74.0 * sc, Color(1.0, 0.62, 0.25, 0.28))
		ci.draw_circle(sun_c, 46.0 * sc, Color("ffb703"))
		ci.draw_arc(sun_c, 46.0 * sc, 0.0, TAU, 32, P.INK, 2.5 * sc, true)
	elif time_phase == "night":
		var moon_c: Vector2 = xf.call(Vector2(1070, 90))
		ci.draw_circle(moon_c, 50.0 * sc, Color(0.65, 0.80, 1.0, 0.22))
		ci.draw_circle(moon_c, 26.0 * sc, Color("fff6cc"))
		ci.draw_circle(moon_c + Vector2(9 * sc, -6 * sc), 22.0 * sc, sea_deep)
		for si in 32:
			var sp: Vector2 = xf.call(Vector2(-60 + (si * 107) % 1300, 18 + (si * 43) % 145))
			var tw := 0.4 + 0.6 * sin(t * 2.8 + float(si) * 1.4)
			ci.draw_circle(sp, (2.0 + float(si % 2)) * sc, Color(1.0, 0.96, 0.78, tw * 0.9))

	# --- 2) HUGE, SATURATED LAYERED ISLAND SILHOUETTE WITH CRISP JACKBOX INK OUTLINES! ---
	var ctr := Vector2(592, 372)
	var surf_pulse := 1.0 + sin(t * 2.0) * 0.015
	# Bright shallow turquoise reef halo
	_draw_scaled_poly(ci, _poly_ellipse(ctr, 524.0 * surf_pulse, 314.0 * surf_pulse, 52, 0.85, 0.068), ox, oy, sc, Color(sea_bright.r, sea_bright.g, sea_bright.b, 0.42))
	# Animated crisp white surf foam ring
	_draw_scaled_poly(ci, _poly_ellipse(ctr, 482.0 * surf_pulse, 286.0 * surf_pulse, 52, 0.85, 0.070), ox, oy, sc, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.72))
	# Hard Jackbox drop shadow beneath the entire island landmass!
	_draw_scaled_poly(ci, _poly_ellipse(ctr + Vector2(8, 11), 462.0, 272.0, 52, 0.85, 0.072), ox, oy, sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.36))
	# Sun-baked golden sandy beach with bold dark ink coast outline
	_draw_scaled_poly(ci, _poly_ellipse(ctr, 462.0, 272.0, 52, 0.85, 0.072), ox, oy, sc, pal["sand"], P.INK, 3.6 * sc)
	# Saturated coastal jungle canopy
	_draw_scaled_poly(ci, _poly_ellipse(Vector2(586, 360), 408.0, 232.0, 48, 1.3, 0.08), ox, oy, sc, pal["grass"], Color(P.INK.r, P.INK.g, P.INK.b, 0.45), 2.2 * sc)
	# Deep lush interior rainforest
	_draw_scaled_poly(ci, _poly_ellipse(Vector2(572, 336), 290.0, 166.0, 40, 2.2, 0.085), ox, oy, sc, pal["mid"])
	# Northern Ember Caldera volcanic slate highlands
	_draw_scaled_poly(ci, _poly_ellipse(Vector2(598, 148), 200.0, 82.0, 32, 0.4, 0.08), ox, oy, sc, pal["high"], P.INK, 2.4 * sc)
	# Eastern terracotta Signal Bluffs plateau
	_draw_scaled_poly(ci, _poly_ellipse(Vector2(986, 344), 86.0, 82.0, 26, 1.7, 0.085), ox, oy, sc, pal["cliff"], P.INK, 2.4 * sc)

	# Sparkling turquoise Emerald Falls river flowing cleanly down to the southern lagoon!
	var river := PackedVector2Array([
		xf.call(Vector2(598, 138)), xf.call(Vector2(608, 215)), xf.call(Vector2(605, 265)),
		xf.call(Vector2(640, 355)), xf.call(Vector2(695, 452)), xf.call(Vector2(768, 565)),
	])
	ci.draw_polyline(river, P.INK, 12.0 * sc, true)
	ci.draw_polyline(river, sea_foam, 8.5 * sc, true)
	ci.draw_polyline(river, sea_bright, 5.0 * sc, true)

	# Bold illustrated palms, caldera steam plumes & graphic clouds
	_draw_ambient_landscape(ci, ox, oy, sc, t, time_phase)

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
		var acc := Color(str(n["accent"]))
		var is_hi := highlights.has(nid)
		var is_sel := nid == selected_id
		var is_hov := nid == hover_id
		var is_scorch := bool(scorched.get(nid, false))
		var has_beacon := bool(beacons.get(nid, false))

		# High-contrast pulsing highlight ring for clickable landing/move targets!
		if is_hi:
			var hcol: Color = highlights[nid]
			var pulse := 1.0 + 0.14 * sin(t * 5.6)
			ci.draw_circle(np, 40.0 * sc * pulse, Color(hcol.r, hcol.g, hcol.b, 0.36))
			ci.draw_arc(np, 38.0 * sc * pulse, 0.0, TAU, 32, P.PAPER, 6.0 * sc, true)
			ci.draw_arc(np, 38.0 * sc * pulse, 0.0, TAU, 32, hcol, 3.6 * sc, true)
		if is_sel or is_hov:
			ci.draw_arc(np, 33.5 * sc, 0.0, TAU, 28, P.BUTTER if is_sel else P.PAPER, 4.0 * sc, true)

		# Bold hard-shadow Jackbox node medallion!
		var r_node := 25.5 * sc
		var bg_c := Color("4f2734") if is_scorch else (col.darkened(0.18) if time_phase == "night" else col)
		ci.draw_circle(np + Vector2(3.5 * sc, 4.5 * sc), r_node + 2.5 * sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.70))
		ci.draw_circle(np, r_node + 3.0 * sc, P.PAPER if not is_scorch else P.ROSE)
		ci.draw_circle(np, r_node, bg_c)
		ci.draw_arc(np, r_node + 3.0 * sc, 0.0, TAU, 28, P.INK, 2.8 * sc, true)

		# Crisp custom landmark emblem inside each medallion
		_draw_node_landmark_icon(ci, np, str(n["biome"]), nid, P.PAPER, sc, t)

		# Lit objective star / Lava warning badge
		if has_beacon:
			var bp := np + Vector2(22.0 * sc, -22.0 * sc)
			ci.draw_circle(bp + Vector2(2, 2), 11.5 * sc, P.INK)
			ci.draw_circle(bp, 11.5 * sc, P.BUTTER)
			ci.draw_arc(bp, 11.5 * sc, 0.0, TAU, 18, P.INK, 2.4 * sc, true)
			P.draw_text_centered(ci, f_ui, bp, "★", int(maxf(11.0, 15.0 * sc)), P.INK)
		if is_scorch:
			var lr := Rect2(np.x - 28 * sc, np.y - 40 * sc, 56 * sc, 18 * sc)
			P.draw_pill(ci, lr, P.ROSE, P.INK, 2)
			P.draw_text_centered(ci, f_ui, lr.get_center(), "LAVA!", int(maxf(9.0, 11.0 * sc)), P.PAPER)

		# Bold high-contrast Jackbox name tag cleanly below each node!
		var nm := str(n["name"])
		var nfs := int(clampf(13.0 * sc, 11.0, 16.0))
		var nw := f_ui.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x + 18.0 * sc
		var pr := Rect2(np.x - nw * 0.5, np.y + r_node + 6.0 * sc, nw, 22.0 * sc)
		var pill_bg := P.BUTTER if (is_hi or is_hov) else P.PAPER
		P.draw_pill(ci, pr, pill_bg, P.INK, 2)
		P.draw_text_centered(ci, f_ui, pr.get_center(), nm, nfs, P.INK)

	# Optional Parachute Drop-Zone Target Crosshair!
	if drop_pt.x >= 0.0:
		var dp: Vector2 = xf.call(drop_pt)
		var dp_r := (20.0 + sin(t * 6.0) * 3.5) * sc
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.PAPER, 5.5 * sc, true)
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.ROSE, 3.2 * sc, true)
		ci.draw_line(dp - Vector2(dp_r + 8, 0), dp + Vector2(dp_r + 8, 0), P.ROSE, 3.0 * sc, true)
		ci.draw_line(dp - Vector2(0, dp_r + 8), dp + Vector2(0, dp_r + 8), P.ROSE, 3.0 * sc, true)

	# --- 5) LIVE ATMOSPHERIC WEATHER PARTICLES ---
	_draw_weather_overlay(ci, rect, weather_id, t, sc)


## Crisp Jackbox Hover Tooltip showing Biome Loot Specialty, Shelter, & Live Node Status!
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
	var ty := clampf(np.y - th * 0.5, rect.position.y + 68.0, rect.end.y - th - 16.0)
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
	var ctrl := mid + perp * (11.0 * sc)
	var steps := 14
	var prev := pa
	for i in range(1, steps + 1):
		var u := float(i) / float(steps)
		var q := (1.0 - u) * (1.0 - u) * pa + 2.0 * (1.0 - u) * u * ctrl + u * u * pb
		if highlighted:
			ci.draw_line(prev, q, P.INK, 9.5 * sc, true)
			ci.draw_line(prev, q, P.BUTTER, 5.5 * sc, true)
		elif i % 2 == 1:
			var col := Color(1.0, 0.96, 0.85, 0.85) if time_phase == "night" else Color(P.INK.r, P.INK.g, P.INK.b, 0.72)
			ci.draw_line(prev, q, col, 3.8 * sc, true)
		prev = q


static func _draw_ambient_landscape(ci: CanvasItem, ox: float, oy: float, sc: float, t: float, time_phase: String) -> void:
	var xf := func(p: Vector2) -> Vector2:
		return Vector2(ox + p.x * sc, oy + p.y * sc)
	var palms := [
		Vector2(305, 590), Vector2(565, 610), Vector2(280, 425), Vector2(362, 385),
		Vector2(565, 398), Vector2(685, 392), Vector2(888, 535), Vector2(455, 210),
		Vector2(738, 222), Vector2(928, 445),
	]
	var leaf_c := Color("1f6b58") if time_phase == "night" else Color("177a47")
	var trunk_c := Color("594452") if time_phase == "night" else Color("9e6134")
	for i in palms.size():
		var pp: Vector2 = xf.call(palms[i])
		var sway := sin(t * 2.1 + float(i)) * 2.8 * sc
		ci.draw_line(pp, pp + Vector2(sway, -18.0 * sc), P.INK, 5.2 * sc, true)
		ci.draw_line(pp, pp + Vector2(sway, -18.0 * sc), trunk_c, 3.0 * sc, true)
		for f in 4:
			var fa := -PI * 0.85 + float(f) * 0.58
			var tip := pp + Vector2(sway + cos(fa) * 13.0 * sc, -18.0 * sc + sin(fa) * 7.5 * sc)
			ci.draw_line(pp + Vector2(sway, -18.0 * sc), tip, leaf_c, 3.6 * sc, true)

	# Bold rising caldera steam puffs from Ember Caldera!
	var vp: Vector2 = xf.call(Vector2(598, 86))
	for k in 3:
		var u := fposmod(t * 0.28 + float(k) * 0.33, 1.0)
		var sp := vp + Vector2(sin(u * 5.0 + float(k)) * 12.0 * sc, -u * 38.0 * sc)
		ci.draw_circle(sp, (7.0 + u * 11.0) * sc, Color(1.0, 0.94, 0.90, (1.0 - u) * 0.55))

	# Clean mid-century drifting clouds
	for c_i in 3:
		var cx := fposmod(float(c_i) * 410.0 + t * 8.0, MAP_W + 120.0) - 60.0
		var cp: Vector2 = xf.call(Vector2(cx, 38.0 + float(c_i % 2) * 26.0))
		var cc := Color(0.84, 0.88, 0.98, 0.18) if time_phase == "night" else Color(1.0, 0.98, 0.92, 0.45)
		ci.draw_circle(cp, 19.0 * sc, cc)
		ci.draw_circle(cp + Vector2(17 * sc, 2 * sc), 15.0 * sc, cc)
		ci.draw_circle(cp - Vector2(16 * sc, -2 * sc), 14.0 * sc, cc)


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
