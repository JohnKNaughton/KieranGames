extends RefCounted
## Checks for the southern sea grid: cells (0..4, 5..9), chart A6-E10, open sea
## straight south of the first 5x5. Sailing it, its outer edges, the swell map,
## the chart's two sheets and the visited squares.
## Driven by side_steps.gd; alone: side_test.tscn -- --steps=south_grid

const Lev = preload("res://scripts/leviathan_edge.gd")
const Ocean = preload("res://scripts/ocean.gd")
const Story = preload("res://scripts/story.gd")
const NFS = preload("res://scripts/northfront_steps.gd")
const LevSteps = preload("res://scripts/leviathan_steps.gd")
const Glider = preload("res://scripts/glider.gd")
const GliderSteps = preload("res://scripts/glider_steps.gd")


static func _press(T, a: String) -> void:
	Input.action_press(a)
	await T.frames(2)
	Input.action_release(a)
	await T.frames(2)


static func _islands_part() -> int:
	for p in Story.completion()["parts"]:
		if str(p["label"]) == "Islands visited":
			return int(p["have"])
	return -1


## Sail under canvas from `at` along `yaw` until `cond`.
static func _sail_until(T, at: Vector3, yaw: float, cond: Callable) -> bool:
	await NFS._sail(T, at, yaw, 18.0)
	return await T._wait_for(cond, 8.0)


static func run(T) -> void:
	var lev = T.main.get_node_or_null("LeviathanEdge")
	var b = T.boat
	var p = T.player
	if not await T._wait_for(func(): return Ocean._shore_row >= Ocean.SHORE_RES, 12.0):
		T.check("south: ocean shore map baked", false, str(Ocean._shore_row))
		return
	var rook: bool = Game.flag("rook_taken")
	Game.flags["rook_taken"] = true   # no abduction cutscene when the boat leaves Gullhaven
	var seen0: Dictionary = Game.visited.duplicate()
	for c in 5:
		for r in range(5, 10):
			Game.visited.erase(Vector2i(c, r))
	# --- where the edges are
	var bad: Array = []
	for q in [Vector3(-640, 0, 960), Vector3(640, 0, 2240), Vector3(0, 0, 840), Vector3(830, 0, 1600), Vector3(-830, 0, 1600), Vector3(0, 0, 2430)]:
		if Lev.outside(q):
			bad.append("in " + str(q))
	for q in [Vector3(0, 0, 2440), Vector3(840, 0, 1600), Vector3(-840, 0, 1600), Vector3(840, 0, 0), Vector3(700, 0, -840)]:
		if not Lev.outside(q):
			bad.append("out " + str(q))
	T.check("south: the southern grid is inside the chart, its outer edges and the old ones are not", bad.is_empty(), str(bad))
	# --- the swell map: open sea in the south, the same calm shores as before in the north
	var open := true
	for c in 5:
		for r in range(5, 10):
			if not Game.island_names.has(Vector2i(c, r)):
				open = open and Ocean.shore_at((c - 2) * 320.0 + 5.0, (r - 2) * 320.0 + 5.0) > 0.99
	var gull: Vector3 = Game.cell_center(0, 4)
	T.check("south: full swell in the empty southern squares, calm at Gullhaven", open and Ocean.shore_at(gull.x, gull.z) < 0.05, "gullhaven %.2f" % Ocean.shore_at(gull.x, gull.z))
	var want := "vec2(%.1f, %.1f)" % [Ocean.SHORE_W * Ocean.SHORE_CELL, Ocean.SHORE_RES * Ocean.SHORE_CELL]
	T.check("south: shader and script agree on the swell map's size", want in FileAccess.get_file_as_string("res://scripts/ocean.gdshaderinc"), want)
	var rng := RandomNumberGenerator.new()
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var bad_l: Array = []
	for s in 60:
		rng.seed = 77 + s * 7919
		var lp: Vector3 = Lev.pick_landing(rng, space, Game.SOUTH)
		var why: String = LevSteps._valid(T, lp, Game.SOUTH)
		if why != "":
			bad_l.append("%s %s" % [str(lp), why])
	T.check("south: Grumbletide's southern landing spots are open water in its middle 9", bad_l.is_empty() and LevSteps._valid(T, Lev.FALLBACK_S, Game.SOUTH) == "", str(bad_l.slice(0, 3)))
	# --- Gullhaven's waters -> (0,5): no toss, no turn-back line
	b.unlocked = true
	var n0: int = lev.tosses
	b.grumble_cd = 0.0
	var into: bool = await _sail_until(T, Vector3(-500, 0, 780), 0.0, func(): return b.global_position.z > 845.0 or lev.busy)
	T.check("south: Old Rudder sails from Gullhaven's waters into A6", into and not lev.busy and b.global_position.z > 845.0 and b.grumble_cd <= 0.0, "z=%.1f busy=%s grumble_cd=%.1f" % [b.global_position.z, lev.busy, b.grumble_cd])
	await T._wait_for(func(): return Game.visited.has(Vector2i(0, 5)), 4.0)
	T.check("south: A6 (0,5) is marked visited", Game.cell_of(b.global_position) == Vector2i(0, 5) and Game.visited.has(Vector2i(0, 5)), str(Game.visited.keys()))
	# --- the far corner (4,9)
	var east: bool = await _sail_until(T, Vector3(620, 0, 2200), 0.0, func(): return b.global_position.z > 2240.0 or lev.busy)
	await T._wait_for(func(): return Game.visited.has(Vector2i(4, 9)), 4.0)
	T.check("south: Old Rudder sails E10 (4,9), marked visited", east and not lev.busy and Game.visited.has(Vector2i(4, 9)) and b.grumble_cd <= 0.0, "%s busy=%s" % [str(b.global_position), lev.busy])
	# the ambience context and the banner tick refresh a few times a second
	await T._wait_for(func(): return T.main.last_banner == "" and bool(Sfx.ambience._ctx.get("sea")) and str(Sfx.ambience._ctx.get("kind")) == "" and Vector3(Sfx.ambience._ctx.get("pos", Vector3.ZERO)).distance_to(p.global_position) < 60.0, 6.0)
	T.check("south: empty sea shows no island name card and sounds like open sea", T.main.last_banner == "" and not Game.island_kinds.has(Vector2i(4, 9)) and bool(Sfx.ambience._ctx.get("sea")) and not bool(Sfx.ambience._ctx.get("keep")), "banner '%s' ctx %s" % [T.main.last_banner, str(Sfx.ambience._ctx)])
	var mus: String = Music._choose()
	T.check("south: sailing music in the open southern sea", mus in ["sailing", "sailing_b", "night", "storm"], mus)
	# --- outer south edge: Old Rudder's warning, then Grumbletide, back to the southern middle
	b.grumble_cd = 0.0
	await NFS._sail(T, Vector3(100, 0, 2380), 0.0, 18.0)
	var warned: bool = await T._wait_for(func(): return b.grumble_cd > 0.0, 4.0)
	T.check("south: edge warning at the outer south edge", warned and not lev.busy and b.global_position.z < 2400.0, "z=%.1f" % b.global_position.z)
	var toss: bool = await NFS._toss(T, lev)
	T.check("south: Grumbletide guards the outer south edge and tosses back to the southern middle", toss and lev.tosses > n0 and LevSteps._valid(T, b.global_position, Game.SOUTH) == "" and p.in_boat, "%s %s" % [str(b.global_position), LevSteps._valid(T, b.global_position, Game.SOUTH)])
	await T.idle()
	b.grumble_cd = 0.0
	await NFS._sail(T, Vector3(770, 0, 1500), PI * 0.5, 18.0)
	var warned_e: bool = await T._wait_for(func(): return b.grumble_cd > 0.0, 5.0)
	var toss_e: bool = await NFS._toss(T, lev)
	T.check("south: the southern grid's east edge warns and turns back too", warned_e and toss_e and absf(b.global_position.x) < 480.0, str(b.global_position))
	await T.idle()
	# the failsafe clamp (boat.gd) moved south with the edge
	lev.cool = 30.0
	b.sail_up = false
	b.speed = 0.0
	b.global_position = Vector3(0, b.global_position.y, 2900)
	await T.frames(4)
	var zc: float = b.global_position.z
	b.global_position = Vector3(160, b.global_position.y, 1440)
	await T.frames(2)
	lev.cool = 0.0
	T.check("south: boat failsafe clamp 160 m past the new south edge", absf(zc - 2560.0) < 1.0, "%.1f" % zc)
	# --- swimming in the south
	T.tp(Vector3(160, -0.6, 1430))
	p.swimming = true
	await T.frames(20)
	T.check("south: Wren swims in the open south (no toss, no respawn)", not lev.busy and p.global_position.distance_to(Vector3(160, 0, 1430)) < 12.0, str(p.global_position))
	# --- gliding: free over the south, Grumbletide past its south edge
	p.swimming = false
	var g = Glider.attach(p)
	await GliderSteps._fly_from(T, g, Vector3(60, 60, 860), Vector3(0, 0, 1), 16.0)
	await T._wait_for(func(): return p.global_position.z > 862.0 or lev.busy or not g.worn, 8.0)
	T.check("south: gliding on past the old south edge", g.worn and not lev.busy and p.global_position.z > 862.0, "%s worn %s busy %s" % [str(p.global_position), g.worn, lev.busy])
	await GliderSteps._fly_from(T, g, Vector3(60, 45, Lev.SOUTH_Z - 12.0), Vector3(0, 0, 1), 16.0)
	var toss_g: bool = await NFS._toss(T, lev)
	T.check("south: gliding past the new south edge, Grumbletide turns her back", toss_g and not g.worn and LevSteps._valid(T, p.global_position, Game.SOUTH) == "", "%s worn %s" % [str(p.global_position), g.worn])
	await T.idle()
	# --- the chart: opens on the player's sheet, nav up / down flips it
	var hud = T.hud
	await T._wait_for(func(): return Game.can_act(), 4.0)
	await _press(T, "map")
	var mv = hud.map_view
	T.check("chart: opens on the South sheet in the south", hud.map_open and mv.sheet == 1, "open %s sheet %d" % [hud.map_open, mv.sheet])
	T.check("chart: the player's marker belongs to the South sheet only", mv.on_sheet(p.global_position) and not mv.on_sheet(gull))
	await _press(T, "nav_up")
	T.check("chart: nav up flips to the North sheet", mv.sheet == 0 and hud.map_open and mv.on_sheet(gull) and mv.on_sheet(Game.cell_center(1, -1)))
	await _press(T, "nav_up")
	T.check("chart: nav up again stays on the North sheet", mv.sheet == 0 and hud.map_open)
	await _press(T, "nav_down")
	T.check("chart: nav down flips back to the South sheet", mv.sheet == 1 and hud.map_open)
	await _press(T, "map")
	await T._wait_for(func(): return not hud.map_open, 4.0)
	T.check("chart: closes again", not hud.map_open)
	# the pause menu's chart tab
	await _press(T, "menu")
	var i := 0
	while hud.menu_open and str(hud.TABS[hud.tab]) != "chart" and i < 12:
		await _press(T, "tab_next")
		i += 1
	var em = hud.menu_chart
	var em_ok: bool = em != null and is_instance_valid(em)
	T.check("chart: the menu's chart tab opens on the South sheet too", hud.menu_open and em_ok and em.embedded and em.sheet == 1)
	if em_ok:
		await _press(T, "nav_up")
		T.check("chart: nav up flips the menu's chart (and stays on that tab)", em.sheet == 0 and str(hud.TABS[hud.tab]) == "chart")
	await _press(T, "menu")
	await T._wait_for(func(): return not hud.menu_open, 4.0)
	T.check("chart: menu closes, game runs on", not hud.menu_open and not T.main.get_tree().paused)
	await T._wait_for(func(): return Game.can_act(), 4.0)
	T.tp(T.home.spawn_point())
	await T.frames(6)
	await _press(T, "map")
	T.check("chart: opens on the North sheet at Gullhaven", hud.map_open and mv.sheet == 0)
	await _press(T, "map")
	await T.frames(6)
	# --- empty squares never count as islands
	Game.visited = seen0.duplicate()
	var have0 := _islands_part()
	for c in 5:
		for r in range(5, 10):
			Game.visited[Vector2i(c, r)] = true
	T.check("south: empty southern squares don't add to 'Islands visited'", have0 >= 0 and _islands_part() == have0, "%d -> %d" % [have0, _islands_part()])
	Game.visited = seen0
	if not rook:
		Game.flags.erase("rook_taken")
	b.sail_up = false
	b.speed = 0.0
	b.global_position = T.home.boat_point()
	await T.idle()
