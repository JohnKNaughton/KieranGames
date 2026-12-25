extends RefCounted
## TRIVIA SURVIVAL ISLAND — 12-Node Pastel Tropical Survivor Island Portrait & Graph!
## Renders a lush, zoomed-out watercolor tropical island map (designed inside a
## 1020x740 portrait viewport, mapped cleanly inside the 1600x900 game canvas).
## Features 12 distinct, diversely landscaped locations, each connected by distinct
## trails to 2 or 3 neighbors (100% planar, zero crossing lines), dynamic Day /
## Glorious Sunset / Starlit Night atmosphere, live weather FX, and animated landmarks!

const P := preload("res://scripts/tsi_pastel_theme.gd")

## The 12 distinct island nodes (every node has degree 2 or 3, 100% symmetric & planar!).
## Coordinates live in map-local space (0..1020 x 0..740).
const NODES := [
	{
		"id": "coral_reef", "name": "Coral Lagoon", "biome": "coast",
		"pos": Vector2(155, 555), "col": "8ee5dd", "accent": "2c8a85",
		"desc": "Crystal turquoise reef shallows & a half-submerged airplane wing.",
		"neighbors": ["wreckage_beach", "tide_pools"],
	},
	{
		"id": "wreckage_beach", "name": "Wreckage Beach", "biome": "beach",
		"pos": Vector2(360, 640), "col": "fce2a6", "accent": "b57830",
		"desc": "Warm golden sandbar strewn with suitcases and smoking fuselage.",
		"neighbors": ["coral_reef", "bamboo_grove", "driftwood_point"],
	},
	{
		"id": "driftwood_point", "name": "Driftwood Point", "biome": "beach",
		"pos": Vector2(655, 645), "col": "f7d6a8", "accent": "a46438",
		"desc": "Sun-bleached timber headland overlooking the open shipping lanes.",
		"neighbors": ["wreckage_beach", "mangrove_marsh", "signal_cliff"],
	},
	{
		"id": "tide_pools", "name": "Tidepool Cove", "biome": "coast",
		"pos": Vector2(160, 365), "col": "9fdcf7", "accent": "37729c",
		"desc": "Pastel anemone basins, sea caves, and scurrying reef critters.",
		"neighbors": ["coral_reef", "banyan_canopy", "dharma_bunker"],
	},
	{
		"id": "bamboo_grove", "name": "Whispering Bamboo", "biome": "jungle",
		"pos": Vector2(430, 495), "col": "a7e2b3", "accent": "2e7c4c",
		"desc": "Swaying jade stalks hiding fresh shoots and rustling eyes.",
		"neighbors": ["wreckage_beach", "banyan_canopy", "mangrove_marsh"],
	},
	{
		"id": "mangrove_marsh", "name": "Mangrove Marsh", "biome": "marsh",
		"pos": Vector2(680, 490), "col": "b6d9a8", "accent": "4c6e3b",
		"desc": "Tangled stilt roots, lantern fireflies, and watchful crocs.",
		"neighbors": ["driftwood_point", "bamboo_grove", "ancient_temple"],
	},
	{
		"id": "signal_cliff", "name": "Signal Bluffs", "biome": "cliff",
		"pos": Vector2(870, 420), "col": "f6c4b8", "accent": "a84e42",
		"desc": "Soaring chalk cliffs where rescue choppers can spot smoke.",
		"neighbors": ["driftwood_point", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "banyan_canopy", "name": "Banyan Canopy", "biome": "jungle",
		"pos": Vector2(345, 330), "col": "9adba8", "accent": "296f44",
		"desc": "Cathedral-tall banyan branches draped in sweet fruit vines.",
		"neighbors": ["tide_pools", "bamboo_grove", "misty_falls"],
	},
	{
		"id": "dharma_bunker", "name": "The Hatch Bunker", "biome": "bunker",
		"pos": Vector2(250, 185), "col": "c9c7e6", "accent": "534f82",
		"desc": "A mysterious rusted steel hatch humming beneath mossy ferns.",
		"neighbors": ["tide_pools", "volcano_rim"],
	},
	{
		"id": "misty_falls", "name": "Emerald Falls", "biome": "waterfall",
		"pos": Vector2(530, 290), "col": "9be8dc", "accent": "217b72",
		"desc": "Sparkling freshwater plunge pool beneath twin pastel waterfalls.",
		"neighbors": ["banyan_canopy", "ancient_temple", "volcano_rim"],
	},
	{
		"id": "ancient_temple", "name": "Sunstone Ruins", "biome": "ruins",
		"pos": Vector2(725, 315), "col": "f1cfa6", "accent": "9c622b",
		"desc": "Carved sandstone pillars, mossy idols, and forgotten riddles.",
		"neighbors": ["mangrove_marsh", "signal_cliff", "misty_falls"],
	},
	{
		"id": "volcano_rim", "name": "Ember Caldera", "biome": "volcano",
		"pos": Vector2(515, 130), "col": "f7b5be", "accent": "a6374b",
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
	return get_node_def(id).get("pos", Vector2(510, 370)) as Vector2


static func neighbors_of(id: String) -> Array:
	return get_node_def(id).get("neighbors", []) as Array


## Returns all node IDs reachable within `max_steps` (1 normally, 2 with Running Shoes!).
## Includes `start_id` itself (staying put is always allowed).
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


## Given a random drop point in map space, return the 3 closest node IDs!
static func closest_three(pt: Vector2) -> Array:
	var scored: Array = []
	for n in NODES:
		var p: Vector2 = n["pos"]
		scored.append([p.distance_squared_to(pt), str(n["id"])])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return [str(scored[0][1]), str(scored[1][1]), str(scored[2][1])]


## Pick a balanced random drop point anywhere over the island landmass.
static func random_drop_point(rng: RandomNumberGenerator) -> Vector2:
	return Vector2(rng.randf_range(150.0, 880.0), rng.randf_range(135.0, 645.0))


# =================================================================== Lush Pastel Watercolor Island Portrait!

static func _poly_ellipse(c: Vector2, rx: float, ry: float, n: int = 36, wobble_seed: float = 0.0, wobble_amp: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := float(i) * TAU / float(n)
		var k := 1.0
		if wobble_amp > 0.0:
			k += sin(a * 3.0 + wobble_seed) * wobble_amp + cos(a * 5.0 - wobble_seed * 1.4) * (wobble_amp * 0.55) + sin(a * 7.0 + wobble_seed * 0.7) * (wobble_amp * 0.25)
		pts.append(c + Vector2(cos(a) * rx * k, sin(a) * ry * k))
	return pts


## Draws the complete zoomed-out pastel tropical island portrait inside `rect`!
## `time_phase`: "day" | "sunset" | "night"
## `weather_id`: id of active weather for live atmospheric FX
## `highlights`: Dict node_id -> Color (e.g. reachable moves or landing choices!)
## `scorched`: Dict node_id -> true (for Volcano Sinking Island scenario!)
## `beacons`: Dict node_id -> true (lit rescue fires / terminals / idols!)
static func draw_island(ci: CanvasItem, rect: Rect2, t: float, time_phase: String, weather_id: String,
		highlights: Dictionary = {}, selected_id: String = "", hover_id: String = "",
		scorched: Dictionary = {}, beacons: Dictionary = {}, drop_pt: Vector2 = Vector2(-1, -1)) -> void:
	var sx := rect.size.x / 1020.0
	var sy := rect.size.y / 740.0
	var sc := minf(sx, sy)
	var ox := rect.position.x + (rect.size.x - 1020.0 * sc) * 0.5
	var oy := rect.position.y + (rect.size.y - 740.0 * sc) * 0.5

	# Helper to map map-local (0..1020, 0..740) -> canvas coords
	var xf := func(p: Vector2) -> Vector2:
		return Vector2(ox + p.x * sc, oy + p.y * sc)

	# --- 1) OCEAN BACKDROP (dynamic Day / Glorious Sunset / Twilight Night!) ---
	var sea_deep := Color("8ccce0")
	var sea_mid := Color("a8e2e8")
	var sea_foam := Color("e4faf7")
	var land_sand := Color("fce8bd")
	var land_grass := Color("b4e2b8")
	var land_mid := Color("95d4a6")
	var land_high := Color("c9d7bc")
	if time_phase == "sunset":
		sea_deep = Color("c592b8")
		sea_mid = Color("f2b5a8")
		sea_foam = Color("ffe9cc")
		land_sand = Color("f8d1a8")
		land_grass = Color("b6c99b")
		land_mid = Color("93b38c")
		land_high = Color("d8b9b4")
	elif time_phase == "night":
		sea_deep = Color("363d66")
		sea_mid = Color("495584")
		sea_foam = Color("869ac4")
		land_sand = Color("87819e")
		land_grass = Color("4d6b73")
		land_mid = Color("3e5a66")
		land_high = Color("646185")

	P.draw_card(ci, rect, sea_deep, P.LAVENDER if time_phase == "night" else P.BORDER_SOFT, 26, 2, 0.14)
	# Soft horizontal ocean gradient bands
	for bi in 6:
		var by := rect.position.y + float(bi) * (rect.size.y / 6.0)
		var frac := float(bi) / 5.0
		var bc := sea_deep.lerp(sea_mid, sin(frac * PI) * 0.72)
		ci.draw_rect(Rect2(rect.position.x + 8, by + 6, rect.size.x - 16, rect.size.y / 6.0 - 4), Color(bc.r, bc.g, bc.b, 0.35))

	# Shimmering gentle pastel ocean wave ripples (animated!)
	for wi in 18:
		var wx := fposmod(float(wi) * 63.0 + t * 8.0, 960.0) + 30.0
		var wy := 42.0 + float((wi * 41) % 660)
		var wp: Vector2 = xf.call(Vector2(wx, wy))
		var wlen := (22.0 + float(wi % 3) * 9.0) * sc
		ci.draw_line(wp - Vector2(wlen * 0.5, 0), wp + Vector2(wlen * 0.5, 0), Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.34), 2.2 * sc, true)

	# Sun / Moon reflection shimmer in top-right ocean!
	if time_phase == "sunset":
		var sun_c: Vector2 = xf.call(Vector2(905, 92))
		ci.draw_circle(sun_c, 64.0 * sc, Color(1.0, 0.88, 0.65, 0.28))
		ci.draw_circle(sun_c, 40.0 * sc, Color(1.0, 0.78, 0.58, 0.75))
		ci.draw_circle(sun_c, 26.0 * sc, Color(1.0, 0.94, 0.76, 0.95))
	elif time_phase == "night":
		var moon_c: Vector2 = xf.call(Vector2(895, 86))
		ci.draw_circle(moon_c, 46.0 * sc, Color(0.84, 0.88, 1.0, 0.22))
		ci.draw_circle(moon_c, 24.0 * sc, Color("f6f0ff"))
		ci.draw_circle(moon_c + Vector2(8 * sc, -5 * sc), 20.0 * sc, sea_deep)
		for si in 24:
			var sp: Vector2 = xf.call(Vector2(30 + (si * 97) % 960, 26 + (si * 53) % 130))
			var tw := 0.45 + 0.55 * sin(t * 2.5 + float(si) * 1.3)
			ci.draw_circle(sp, (1.6 + float(si % 2)) * sc, Color(1.0, 0.98, 0.88, tw * 0.85))

	# --- 2) LAYERED TROPICAL ISLAND SILHOUETTE (Reef -> Foam -> Beach -> Jungle -> Highlands -> Caldera!) ---
	var ctr := Vector2(510, 395)
	var surf_pulse := 1.0 + sin(t * 1.8) * 0.014
	# Shallow turquoise lagoon halo
	var reef_pts := _poly_ellipse(ctr, 442.0 * surf_pulse, 316.0 * surf_pulse, 48, 0.9, 0.075)
	_draw_scaled_poly(ci, reef_pts, ox, oy, sc, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.34))
	# Animated white seafoam rim
	var foam_pts := _poly_ellipse(ctr, 406.0 * surf_pulse, 290.0 * surf_pulse, 48, 0.9, 0.078)
	_draw_scaled_poly(ci, foam_pts, ox, oy, sc, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.62))
	# Warm pastel sandy coastline
	var sand_pts := _poly_ellipse(ctr, 390.0, 276.0, 48, 0.9, 0.078)
	_draw_scaled_poly(ci, sand_pts, ox, oy, sc, land_sand, Color(P.INK.r, P.INK.g, P.INK.b, 0.25), 2.5 * sc)
	# Lush coastal emerald botanical meadow
	var grass_pts := _poly_ellipse(Vector2(505, 382), 344.0, 238.0, 44, 1.3, 0.085)
	_draw_scaled_poly(ci, grass_pts, ox, oy, sc, land_grass)
	# Deep verdant interior rainforest
	var inner_pts := _poly_ellipse(Vector2(495, 355), 245.0, 172.0, 36, 2.2, 0.09)
	_draw_scaled_poly(ci, inner_pts, ox, oy, sc, land_mid)
	# Northern volcanic highlands & terrace ridge
	var high_pts := _poly_ellipse(Vector2(510, 175), 178.0, 88.0, 30, 0.4, 0.08)
	_draw_scaled_poly(ci, high_pts, ox, oy, sc, land_high)
	# Eastern chalk cliff plateau
	var cliff_pts := _poly_ellipse(Vector2(842, 425), 76.0, 82.0, 24, 1.7, 0.09)
	_draw_scaled_poly(ci, cliff_pts, ox, oy, sc, Color("f2d5cb") if time_phase != "night" else Color("776a8c"))
	# Sparkling Emerald Falls river flowing down to the lagoon!
	var river := PackedVector2Array([
		xf.call(Vector2(515, 165)), xf.call(Vector2(532, 245)), xf.call(Vector2(525, 295)),
		xf.call(Vector2(560, 375)), xf.call(Vector2(630, 465)), xf.call(Vector2(690, 560)),
	])
	ci.draw_polyline(river, Color(sea_foam.r, sea_foam.g, sea_foam.b, 0.72), 9.0 * sc, true)
	ci.draw_polyline(river, Color(sea_mid.r, sea_mid.g, sea_mid.b, 0.85), 5.0 * sc, true)

	# Decorative tiny botanical details (palm tufts, marsh reeds, coral dots, volcanic steam!)
	_draw_ambient_landscape(ci, ox, oy, sc, t, time_phase)

	# --- 3) DISTINCT CONNECTING PATHS BETWEEN ALL 12 NODES! ---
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

	# --- 4) THE 12 DISTINCT LANDMARK NODES! ---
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

		# Pulsing landing / move highlight ring!
		if is_hi:
			var hcol: Color = highlights[nid]
			var pulse := 1.0 + 0.14 * sin(t * 5.2)
			ci.draw_circle(np, 36.0 * sc * pulse, Color(hcol.r, hcol.g, hcol.b, 0.34))
			ci.draw_arc(np, 35.0 * sc * pulse, 0.0, TAU, 32, hcol, 4.0 * sc, true)
		if is_sel or is_hov:
			ci.draw_arc(np, 31.0 * sc, 0.0, TAU, 28, P.BUTTER if is_sel else P.INK, 3.5 * sc, true)

		# Node medallion base
		var r_node := 24.5 * sc
		var bg_c := Color("6e4854") if is_scorch else (col.darkened(0.28) if time_phase == "night" else col)
		ci.draw_circle(np + Vector2(0, 3.0 * sc), r_node + 1.5 * sc, Color(P.INK.r, P.INK.g, P.INK.b, 0.18))
		ci.draw_circle(np, r_node + 2.5 * sc, P.PAPER if not is_scorch else P.ROSE_DEEP)
		ci.draw_circle(np, r_node, bg_c)
		ci.draw_arc(np, r_node, 0.0, TAU, 28, P.INK if is_hov else acc, 2.4 * sc, true)

		# Bespoke tiny landmark icon inside every single node!
		_draw_node_landmark_icon(ci, np, str(n["biome"]), nid, acc, sc, t)

		# Sunset campfire glow OR lit rescue beacon badge!
		if has_beacon:
			var bp := np + Vector2(20.0 * sc, -20.0 * sc)
			ci.draw_circle(bp, 10.5 * sc, P.BUTTER)
			ci.draw_arc(bp, 10.5 * sc, 0.0, TAU, 18, P.BUTTER_DEEP, 2.0 * sc, true)
			P.draw_text_centered(ci, f_ui, bp, "★", int(maxf(10.0, 14.0 * sc)), P.BUTTER_DEEP)
		if is_scorch:
			P.draw_text_centered(ci, f_ui, np + Vector2(0, -24.0 * sc), "LAVA!", int(maxf(9.0, 11.0 * sc)), P.ROSE_DEEP)

		# Crisp pastel name pill tucked neatly below each node
		var nm := str(n["name"])
		var nfs := int(clampf(12.5 * sc, 10.0, 15.0))
		var nw := f_ui.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x + 14.0 * sc
		var pr := Rect2(np.x - nw * 0.5, np.y + r_node + 5.0 * sc, nw, 20.0 * sc)
		var pill_bg := P.BUTTER_SOFT if (is_hi or is_hov) else (Color(0.18, 0.16, 0.28, 0.88) if time_phase == "night" else Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.92))
		var pill_tx := P.PAPER if (time_phase == "night" and not (is_hi or is_hov)) else P.INK
		P.draw_pill(ci, pr, pill_bg, acc if is_hi else Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.7), 1)
		P.draw_text_centered(ci, f_ui, pr.get_center(), nm, nfs, pill_tx)

	# Optional Parachute Drop-Zone Crosshair!
	if drop_pt.x >= 0.0:
		var dp: Vector2 = xf.call(drop_pt)
		var dp_r := (18.0 + sin(t * 6.0) * 3.0) * sc
		ci.draw_arc(dp, dp_r, 0.0, TAU, 24, P.PEACH_DEEP, 3.0 * sc, true)
		ci.draw_line(dp - Vector2(dp_r + 6, 0), dp + Vector2(dp_r + 6, 0), P.PEACH_DEEP, 2.2 * sc, true)
		ci.draw_line(dp - Vector2(0, dp_r + 6), dp + Vector2(0, dp_r + 6), P.PEACH_DEEP, 2.2 * sc, true)

	# --- 5) LIVE ATMOSPHERIC WEATHER PARTICLES OVER THE ISLAND! ---
	_draw_weather_overlay(ci, rect, weather_id, t, sc)


static func map_to_screen(rect: Rect2, map_pt: Vector2) -> Vector2:
	var sc := minf(rect.size.x / 1020.0, rect.size.y / 740.0)
	var ox := rect.position.x + (rect.size.x - 1020.0 * sc) * 0.5
	var oy := rect.position.y + (rect.size.y - 740.0 * sc) * 0.5
	return Vector2(ox + map_pt.x * sc, oy + map_pt.y * sc)


static func screen_to_map(rect: Rect2, screen_pt: Vector2) -> Vector2:
	var sc := maxf(0.001, minf(rect.size.x / 1020.0, rect.size.y / 740.0))
	var ox := rect.position.x + (rect.size.x - 1020.0 * sc) * 0.5
	var oy := rect.position.y + (rect.size.y - 740.0 * sc) * 0.5
	return Vector2((screen_pt.x - ox) / sc, (screen_pt.y - oy) / sc)


static func hit_test_node(rect: Rect2, screen_pt: Vector2, radius_map: float = 36.0) -> String:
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
	var ctrl := mid + perp * (14.0 * sc)
	var steps := 14
	var prev := pa
	for i in range(1, steps + 1):
		var u := float(i) / float(steps)
		var q := (1.0 - u) * (1.0 - u) * pa + 2.0 * (1.0 - u) * u * ctrl + u * u * pb
		if highlighted:
			ci.draw_line(prev, q, P.BUTTER, 6.5 * sc, true)
			ci.draw_line(prev, q, P.BUTTER_DEEP, 2.4 * sc, true)
		elif i % 2 == 1:
			var col := Color(1.0, 0.96, 0.88, 0.65) if time_phase == "night" else Color(P.INK.r, P.INK.g, P.INK.b, 0.42)
			ci.draw_line(prev, q, col, 3.2 * sc, true)
		prev = q


static func _draw_ambient_landscape(ci: CanvasItem, ox: float, oy: float, sc: float, t: float, time_phase: String) -> void:
	var xf := func(p: Vector2) -> Vector2:
		return Vector2(ox + p.x * sc, oy + p.y * sc)
	# Cute pastel palm clusters around beaches & jungles
	var palms := [
		Vector2(260, 610), Vector2(495, 625), Vector2(245, 455), Vector2(310, 415),
		Vector2(485, 420), Vector2(605, 415), Vector2(775, 555), Vector2(390, 230),
		Vector2(635, 225), Vector2(780, 370),
	]
	var leaf_c := Color("49756a") if time_phase == "night" else Color("7bc994")
	var trunk_c := Color("695866") if time_phase == "night" else Color("c99c74")
	for i in palms.size():
		var pp: Vector2 = xf.call(palms[i])
		var sway := sin(t * 1.9 + float(i)) * 2.5 * sc
		ci.draw_line(pp, pp + Vector2(sway, -15.0 * sc), trunk_c, 2.8 * sc, true)
		for f in 4:
			var fa := -PI * 0.85 + float(f) * 0.58
			var tip := pp + Vector2(sway + cos(fa) * 11.0 * sc, -15.0 * sc + sin(fa) * 6.5 * sc)
			ci.draw_line(pp + Vector2(sway, -15.0 * sc), tip, leaf_c, 3.0 * sc, true)

	# Drifting pastel volcano steam plumes rising from Ember Caldera!
	var vp: Vector2 = xf.call(Vector2(515, 108))
	for k in 3:
		var u := fposmod(t * 0.25 + float(k) * 0.33, 1.0)
		var sp := vp + Vector2(sin(u * 5.0 + float(k)) * 12.0 * sc, -u * 36.0 * sc)
		ci.draw_circle(sp, (6.0 + u * 10.0) * sc, Color(1.0, 0.94, 0.96, (1.0 - u) * 0.45))

	# Gentle cotton clouds floating along top edges
	for c_i in 3:
		var cx := fposmod(float(c_i) * 350.0 + t * 7.0, 1060.0) - 20.0
		var cp: Vector2 = xf.call(Vector2(cx, 44.0 + float(c_i % 2) * 28.0))
		var cc := Color(0.84, 0.86, 0.96, 0.22) if time_phase == "night" else Color(1.0, 0.98, 0.96, 0.55)
		ci.draw_circle(cp, 18.0 * sc, cc)
		ci.draw_circle(cp + Vector2(16 * sc, 2 * sc), 14.0 * sc, cc)
		ci.draw_circle(cp - Vector2(15 * sc, -2 * sc), 13.0 * sc, cc)


static func _draw_node_landmark_icon(ci: CanvasItem, c: Vector2, biome: String, _nid: String, acc: Color, sc: float, t: float) -> void:
	match biome:
		"volcano":
			var tri := PackedVector2Array([c + Vector2(-13, 10) * sc, c + Vector2(-4, -10) * sc, c + Vector2(4, -10) * sc, c + Vector2(13, 10) * sc])
			ci.draw_colored_polygon(tri, acc)
			ci.draw_circle(c + Vector2(0, -10) * sc, 4.5 * sc, P.BUTTER)
		"bunker":
			ci.draw_circle(c, 11.0 * sc, acc)
			ci.draw_circle(c, 7.5 * sc, P.PAPER)
			ci.draw_line(c - Vector2(7, 0) * sc, c + Vector2(7, 0) * sc, acc, 2.2 * sc)
			ci.draw_line(c - Vector2(0, 7) * sc, c + Vector2(0, 7) * sc, acc, 2.2 * sc)
		"waterfall":
			ci.draw_rect(Rect2(c + Vector2(-9, -11) * sc, Vector2(18, 17) * sc), acc)
			ci.draw_rect(Rect2(c + Vector2(-5, -10) * sc, Vector2(10, 15) * sc), P.PAPER)
			ci.draw_arc(c + Vector2(0, 7) * sc, 9.0 * sc, 0.0, PI, 12, acc, 2.5 * sc, true)
		"ruins":
			for sx in [-8.0, 0.0, 8.0]:
				ci.draw_rect(Rect2(c + Vector2(sx - 2.2, -7) * sc, Vector2(4.4, 16) * sc), acc)
			ci.draw_rect(Rect2(c + Vector2(-12, -11) * sc, Vector2(24, 4.5) * sc), acc)
		"cliff":
			var cl := PackedVector2Array([c + Vector2(-12, 10) * sc, c + Vector2(-8, -9) * sc, c + Vector2(11, -5) * sc, c + Vector2(13, 10) * sc])
			ci.draw_colored_polygon(cl, acc)
			ci.draw_line(c + Vector2(0, -8) * sc, c + Vector2(0, -16) * sc, P.INK, 2.0 * sc)
			ci.draw_circle(c + Vector2(0, -16) * sc, (3.2 + sin(t * 5.0) * 0.8) * sc, P.BUTTER)
		"coast":
			for k in 3:
				var a := -0.7 + float(k) * 0.7
				ci.draw_line(c + Vector2(0, 9) * sc, c + Vector2(sin(a) * 12, -9) * sc, acc, 3.0 * sc, true)
		"beach":
			ci.draw_arc(c + Vector2(0, 4) * sc, 11.0 * sc, PI, TAU, 16, acc, 3.2 * sc, true)
			ci.draw_line(c + Vector2(-12, 8) * sc, c + Vector2(12, 8) * sc, acc, 2.4 * sc, true)
		"marsh":
			for sx in [-7.0, 0.0, 7.0]:
				ci.draw_line(c + Vector2(sx, 10) * sc, c + Vector2(sx, -8) * sc, acc, 2.4 * sc, true)
				ci.draw_circle(c + Vector2(sx, -9) * sc, 2.6 * sc, P.BUTTER)
		_:
			# Jungle palm/banyan crown
			ci.draw_line(c + Vector2(0, 11) * sc, c + Vector2(0, -4) * sc, acc, 3.0 * sc, true)
			ci.draw_circle(c + Vector2(0, -6) * sc, 8.5 * sc, acc)
			ci.draw_circle(c + Vector2(-6, -2) * sc, 5.5 * sc, acc)
			ci.draw_circle(c + Vector2(6, -2) * sc, 5.5 * sc, acc)


static func _draw_weather_overlay(ci: CanvasItem, rect: Rect2, weather_id: String, t: float, sc: float) -> void:
	match weather_id:
		"monsoon", "cyclone", "sunshower":
			var n := 42 if weather_id != "sunshower" else 18
			var slant := 18.0 if weather_id == "cyclone" else 7.0
			for i in n:
				var rx := fposmod(float(i) * 47.0 + t * slant * 9.0, rect.size.x - 20.0) + rect.position.x + 10.0
				var ry := fposmod(float(i) * 89.0 + t * 290.0, rect.size.y - 20.0) + rect.position.y + 10.0
				ci.draw_line(Vector2(rx, ry), Vector2(rx + slant * sc, ry + 16.0 * sc), Color(0.82, 0.94, 1.0, 0.45), 1.8 * sc)
		"ashfall":
			for i in 30:
				var ax := fposmod(float(i) * 67.0 + sin(t + float(i)) * 22.0, rect.size.x - 20.0) + rect.position.x + 10.0
				var ay := fposmod(float(i) * 53.0 + t * 44.0, rect.size.y - 20.0) + rect.position.y + 10.0
				ci.draw_circle(Vector2(ax, ay), 2.4 * sc, Color(0.45, 0.36, 0.44, 0.48))
		"fireflies", "biolume":
			for i in 24:
				var fx := rect.position.x + 60.0 + fposmod(float(i) * 83.0 + sin(t * 0.8 + float(i)) * 28.0, rect.size.x - 120.0)
				var fy := rect.position.y + 60.0 + fposmod(float(i) * 61.0 + cos(t * 0.9 + float(i)) * 24.0, rect.size.y - 120.0)
				var a := 0.35 + 0.65 * sin(t * 3.5 + float(i) * 1.7)
				var col := Color("ffe875", a * 0.85) if weather_id == "fireflies" else Color("7df7e8", a * 0.85)
				ci.draw_circle(Vector2(fx, fy), 4.0 * sc, col)
		"magnetic_fog", "sea_mist":
			for i in 5:
				var mx := rect.position.x + fposmod(float(i) * 240.0 + t * 18.0, rect.size.x)
				var my := rect.position.y + 120.0 + float(i) * 110.0
				ci.draw_circle(Vector2(mx, my), 110.0 * sc, Color(0.92, 0.88, 0.98, 0.16))
		"rainbow":
			var rc := Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.72)
			var rcols := [P.ROSE, P.PEACH, P.BUTTER, P.MINT, P.PERIWINKLE, P.LAVENDER]
			for ri in rcols.size():
				var col: Color = rcols[ri]
				ci.draw_arc(rc, (340.0 - float(ri) * 8.0) * sc, PI * 1.15, PI * 1.85, 36, Color(col.r, col.g, col.b, 0.28), 7.5 * sc, true)
