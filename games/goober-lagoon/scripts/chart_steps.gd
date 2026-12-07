extends RefCounted
## Checks for the Sea Chart (ui_widgets.gd MapView): one chart that grows with
## the built world, the snapping pointer and its hover label (with the chart's
## fog rules), pan / zoom reach, the pause menu's chart, the marker hook and
## the old draw_chart / on_sheet / _w2m callers.
## Driven by side_steps.gd; alone: side_test.tscn -- --steps=chart
## Screenshots (needs a window, not --headless): add -- --chartshot=<dir>

const W = preload("res://scripts/ui_widgets.gd")


## A stand-in for another system using the chart's MARKER HOOK.
class FakeMarks extends Node:
	var at := Vector3.ZERO

	func chart_markers() -> Array:
		return [{"pos": at, "label": "Stranded veggies!", "color": Color("6cc24a")}]


static func _shot_dir() -> String:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--chartshot="):
			return str(a).substr(12)
	return ""


static func _shot(T, nm: String, pad: bool = false) -> void:
	var d := _shot_dir()
	if d == "" or DisplayServer.get_name() == "headless":
		return
	var pad0: bool = Game.using_pad
	Game.using_pad = pad   # pad = show the controller hint glyphs
	T.hud.map_view.queue_redraw()
	if T.hud.menu_chart != null and is_instance_valid(T.hud.menu_chart):
		T.hud.menu_chart.queue_redraw()
	await T.frames(6)   # let the pointer ease in
	DirAccess.make_dir_recursive_absolute(d)
	var img: Image = T.get_viewport().get_texture().get_image()
	img.save_png(d.path_join(nm + ".png"))
	Game.using_pad = pad0


static func _tap(T, a: String, strength: float = 1.0) -> void:
	Input.action_press(a, strength)
	await T.frames(2)
	Input.action_release(a)
	await T.frames(2)


## Press nav buttons until the chart's pointer sits on `target`.
static func _go(T, mv, target: Vector2i) -> bool:
	for i in 40:
		if mv.cursor == target:
			break
		var d: Vector2i = target - mv.cursor
		var a := ""
		if d.x != 0:
			a = "nav_right" if d.x > 0 else "nav_left"
		else:
			a = "nav_down" if d.y > 0 else "nav_up"
		var was: Vector2i = mv.cursor
		Input.action_press(a)
		await T._wait_for(func(): return mv.cursor != was, 2.0)
		Input.action_release(a)
		await T.frames(2)
		if mv.cursor == was:
			return false
	await T._wait_for(func(): return mv.view.distance_to(mv.view_goal) < 0.01, 3.0)
	return mv.cursor == target


static func _has(info: Dictionary, nm: String) -> bool:
	return nm in Array(info["names"])


static func run(T) -> void:
	var hud = T.hud
	var p = T.player
	var seen0: Dictionary = Game.visited.duplicate()
	var north0: bool = Game.flag("north_front_open")
	await T.idle()
	T.tp(T.home.spawn_point())
	await T._wait_for(func(): return Game.can_act(), 4.0)
	await _tap(T, "map")
	var mv = hud.map_view
	await T._wait_for(func(): return hud.map_open and not mv._need_open, 4.0)
	T.check("chart: map opens", hud.map_open and mv.visible)
	# --- the extent: every built square, no empty rows past the last one
	var built: Array = W.MapView.built_cells()
	var max_y := -99
	var miss: Array = []
	for c in built:
		max_y = maxi(max_y, (c as Vector2i).y)
		if not mv.on_chart(c):
			miss.append(c)
	var below := false
	for c in mv.chart_cells():
		below = below or (c as Vector2i).y > max_y
	T.check("chart: every built square is on the chart, nothing below the last built row", miss.is_empty() and not below and mv.extent().end.y - 1 == max_y, "miss %s max_y %d ext %s" % [str(miss), max_y, str(mv.extent())])
	T.check("chart: the southern islands are on it (Pikpik, Monkeysphere, Fall Dudes)", mv.on_chart(Vector2i(0, 5)) and mv.on_chart(Vector2i(1, 5)) and mv.on_chart(Vector2i(0, 6)))
	var empty_row := -1
	for r in range(max_y + 1, 10):
		empty_row = r
		break
	T.check("chart: empty rows below the last island are not shown", empty_row < 0 or not mv.on_chart(Vector2i(0, empty_row)), str(empty_row))
	# a newly built south square grows the chart (and its row's empty squares show as sea)
	var nc := Vector2i(3, max_y + 1)
	Game.island_names[nc] = "Testy Isle"
	mv.refresh_extent()
	var grew: bool = mv.on_chart(nc) and mv.on_chart(Vector2i(0, nc.y)) and not mv.on_chart(Vector2i(0, nc.y + 1)) and mv.extent().end.y == nc.y + 1
	Game.island_names.erase(nc)
	mv.refresh_extent()
	T.check("chart: a newly built square grows the chart by its row, then shrinks back", grew and not mv.on_chart(nc), str(mv.extent()))
	# the secret row only once it's open
	Game.flags["north_front_open"] = false
	mv.refresh_extent()
	var hid: bool = not mv.on_chart(Vector2i(2, -1))
	Game.flags["north_front_open"] = true
	mv.refresh_extent()
	var shown: bool = mv.on_chart(Vector2i(1, -1)) and mv.on_chart(Vector2i(3, -1)) and not mv.on_chart(Vector2i(0, -1)) and not mv.on_chart(Vector2i(4, -1))
	T.check("chart: the secret row shows only once open (B0-D0, no empty corners)", hid and shown)
	# --- opens on where you are
	mv.open_here()
	T.check("chart: opens with the pointer on Gullhaven, in view", mv.cursor == Vector2i(0, 4) and mv.cell_in_view(Vector2i(0, 4)), str(mv.cursor))
	T.check("chart: opens at its default zoom (about five rows tall, readable)", is_equal_approx(mv.zoom, mv.default_zoom()) and mv.zoom >= 80.0, "zoom %.1f min %.1f win %s" % [mv.zoom, mv.min_zoom(), str(mv.win)])
	# --- the pointer: moves, snaps, names
	var hub := Vector2i(2, 2)
	for k in Game.island_kinds:
		if str(Game.island_kinds[k]) == "hub":
			hub = k
	for c in [Vector2i(0, 4), hub, Vector2i(0, 5), Vector2i(1, 5)]:
		Game.visited[c] = true
	await _tap(T, "nav_right")
	T.check("chart: nav right steps the pointer one square", mv.cursor == Vector2i(1, 4), str(mv.cursor))
	await T._wait_for(func(): return mv._cur == Vector2(mv.cursor) + Vector2(0.5, 0.5), 3.0)
	T.check("chart: the pointer snaps onto the square's middle", mv._cur == Vector2(1.5, 4.5), str(mv._cur))
	await _tap(T, "nav_left")
	var gi: Dictionary = mv.cell_info(mv.cursor)
	T.check("chart: Gullhaven's square says A5 / Gullhaven", mv.cursor == Vector2i(0, 4) and gi["code"] == "A5" and _has(gi, "Gullhaven"), str(gi))
	await _shot(T, "chart_full_gullhaven")
	var ok_hub: bool = await _go(T, mv, hub)
	var hi: Dictionary = mv.cell_info(hub)
	T.check("chart: the pointer reaches Windmere's square: C3 / Windmere", ok_hub and hi["code"] == W.MapView.chart_code(hub) and _has(hi, "Windmere") and mv.cell_in_view(hub), "%s %s" % [str(mv.cursor), str(hi)])
	await _shot(T, "chart_full_windmere", true)
	var ok_pik: bool = await _go(T, mv, Vector2i(0, 5))
	var pi: Dictionary = mv.cell_info(Vector2i(0, 5))
	T.check("chart: Pikpik's square says A6 and its name", ok_pik and pi["code"] == "A6" and _has(pi, str(Game.island_names[Vector2i(0, 5)]).split(" & ")[0]) and str(Game.island_names[Vector2i(0, 5)]).contains("Pikpik"), str(pi))
	var ok_mon: bool = await _go(T, mv, Vector2i(1, 5))
	var mi: Dictionary = mv.cell_info(Vector2i(1, 5))
	T.check("chart: Monkeysphere's square says B6 / Monkeysphere Island", ok_mon and mi["code"] == "B6" and _has(mi, "Monkeysphere Island") and mv.cell_in_view(Vector2i(1, 5)), str(mi))
	await _shot(T, "chart_full_monkeysphere")
	# two islands in one square: both named
	var pair := Vector2i(-1, -1)
	for k in Game.island_names:
		if str(Game.island_names[k]).contains(" & ") and str(Game.island_kinds.get(k, "small")) == "small":
			pair = k
			break
	if pair.x >= 0:
		Game.visited[pair] = true
		var pr: Dictionary = mv.cell_info(pair)
		T.check("chart: a square with two isles names both", Array(pr["names"]).size() >= 2 and not _has(pr, "???"), str(pr))
	# --- fog: the label keeps the chart's secrets
	var small := Vector2i(-1, -1)
	for k in Game.island_kinds:
		if str(Game.island_kinds[k]) == "small" and (k as Vector2i).y >= 0:
			small = k
			break
	Game.visited.erase(small)
	var fi: Dictionary = mv.cell_info(small)
	T.check("chart: an unvisited small isle's square says ??? only", Array(fi["names"]) == ["???"] and not str(fi).contains(str(Game.island_names[small]).split(" & ")[0]), str(fi))
	Game.visited.erase(hub)
	T.check("chart: an unvisited Windmere square says ??? (as the chart does)", not _has(mv.cell_info(hub), "Windmere"))
	Game.visited[hub] = true
	var sea := Vector2i(4, 5)
	var sea_ok := not Game.island_names.has(sea)
	Game.visited.erase(sea)
	var s0: Dictionary = mv.cell_info(sea)
	Game.visited[sea] = true
	var s1: Dictionary = mv.cell_info(sea)
	T.check("chart: empty sea says ??? until visited, then Open sea", not sea_ok or (Array(s0["names"]) == ["???"] and Array(s1["names"]) == ["Open sea"]), "%s %s" % [str(s0), str(s1)])
	var cust := Vector2i(-1, -1)
	for k in Game.island_kinds:
		if str(Game.island_kinds[k]) in W.MapView.CUSTOM_KINDS and (k as Vector2i).y >= 0:
			cust = k
			break
	Game.visited.erase(cust)
	T.check("chart: a hand-made island is named even unvisited (as the chart always showed)", _has(mv.cell_info(cust), str(Game.island_names[cust]).split(" & ")[0]), str(mv.cell_info(cust)))
	Game.visited = seen0.duplicate()
	for c in [Vector2i(0, 4), hub, Vector2i(0, 5), Vector2i(1, 5)]:
		Game.visited[c] = true
	# --- the marker hook (other systems' icons + hover label)
	var fm := FakeMarks.new()
	fm.at = Game.cell_center(1, 5) + Vector3(40, 0, 30)
	fm.add_to_group("chart_marker")
	T.main.add_child(fm)
	var mk: Dictionary = mv.cell_info(Vector2i(1, 5))
	T.check("chart: the marker hook adds its hover label to its square only", "Stranded veggies!" in Array(mk["marks"]) and not ("Stranded veggies!" in Array(mv.cell_info(Vector2i(0, 5))["marks"])), str(mk))
	await _shot(T, "chart_full_marker")
	fm.queue_free()
	await T.frames(2)
	# --- old markers: on_sheet / _w2m land where the squares are drawn
	var o: Vector2 = mv.origin()
	var w_s: Vector3 = Game.cell_center(1, 5)
	var w_n: Vector3 = Game.cell_center(2, 0)
	var want_s: Vector2 = o + Vector2(1.5, 5.5) * mv.zoom
	var want_n: Vector2 = o + Vector2(2.5, 0.5) * mv.zoom
	var pane = mv.pane
	T.check("chart: the chart pane answers on_sheet / _w2m for the draw_chart hooks", pane.has_method("on_sheet") and pane.has_method("_w2m") and pane.get("font") != null)
	T.check("chart: _w2m puts world points in the middle of their squares (north and south)", pane._w2m(w_s, o, mv.zoom).distance_to(want_s) < 0.5 and pane._w2m(w_n, o, mv.zoom).distance_to(want_n) < 0.5)
	T.check("chart: on_sheet is true across the whole chart, false out past it", pane.on_sheet(w_s) and pane.on_sheet(w_n) and pane.on_sheet(Game.cell_center(0, 4)) and not pane.on_sheet(Game.cell_center(2, mv.extent().end.y + 1)))
	T.check("chart: the pane is clipped to its window", pane.clip_contents and mv.win.size.x > 100.0)
	# --- pan / zoom: every corner reachable
	Input.action_press("fire", 1.0)
	await T._wait_for(func(): return mv.zoom >= W.MapView.MAX_ZOOM - 0.5, 6.0)
	Input.action_release("fire")
	await T.frames(2)
	T.check("chart: R2 zooms in", mv.zoom >= W.MapView.MAX_ZOOM - 0.5 and mv.cell_in_view(mv.cursor), "zoom %.1f" % mv.zoom)
	var e: Rect2i = mv.extent()
	var corners: Array = []
	for want in [Vector2i(e.position.x, e.position.y), Vector2i(e.end.x - 1, e.position.y), Vector2i(e.position.x, e.end.y - 1), Vector2i(e.end.x - 1, e.end.y - 1)]:
		corners.append(mv.nearest_cell(want))
	var bad: Array = []
	for c in corners:
		var ok: bool = await _go(T, mv, c)
		if not ok or not mv.cell_in_view(c):
			bad.append(c)
	T.check("chart: zoomed in, the pointer reaches every corner and the view follows", bad.is_empty(), "corners %s bad %s" % [str(corners), str(bad)])
	await _shot(T, "chart_full_zoomed_corner")
	# --- panned away: an edge arrow points back to "you"; △ "Find me" snaps back
	var me: Vector2i = mv.nearest_cell(Game.cell_of(p.global_position))
	var you_seen := func() -> bool: return Rect2(Vector2.ZERO, mv.win.size).grow(-6.0).has_point(mv._w2m(p.global_position, mv.origin(), mv.zoom))
	await _go(T, mv, corners[1])   # the far (top-right) corner, away from Gullhaven
	if you_seen.call():   # a tall (headless) window still shows every row zoomed in: look further off
		mv.view_goal += Vector2(8.0, 0.0)
		await T._wait_for(func(): return mv.view.distance_to(mv.view_goal) < 0.01, 3.0)
	var arrow_ok: bool = await T._wait_for(func(): return "you" in mv.edge_arrows, 3.0)
	T.check("chart: panned away from you, a small arrow at the window's edge points back", arrow_ok and not you_seen.call(), "%s me %s arrows %s" % [str(mv.cursor), str(me), str(mv.edge_arrows)])
	var gt: Vector3 = hud.objective_target()
	if gt != Vector3.INF and mv.on_chart(Game.cell_of(gt)) and not mv.view_rect().grow(-0.1).has_point(Vector2(Game.cell_of(gt)) + Vector2(0.16, 0.16)):
		T.check("chart: the goal star out of view gets its own edge arrow", "goal" in mv.edge_arrows, str(mv.edge_arrows))
	await _shot(T, "chart_full_edge_arrow", true)
	var z_before: float = mv.zoom
	await _tap(T, "interact")
	T.check("chart: (Find me) snaps the pointer and the view back to your square, zoom kept", mv.cursor == me and mv.cell_in_view(me) and mv.view == mv.view_goal and is_equal_approx(mv.zoom, z_before), "%s me %s" % [str(mv.cursor), str(me)])
	var arrow_gone: bool = await T._wait_for(func(): return not "you" in mv.edge_arrows, 3.0)
	T.check("chart: ...and the edge arrow goes once you're in view", arrow_gone, str(mv.edge_arrows))
	await _shot(T, "chart_full_find_me", true)
	T.check("chart: the hint row shows Find me (pad and keyboard)", ["interact", "Find me"] in mv.hint_items(true) and ["", "C  Find me"] in mv.hint_items(false))
	# --- the small animated marks live on the per-frame layer (the squares stay cached)
	var bg := Vector2i(-99, -99)
	for k in Game.island_kinds:
		if str(Game.island_kinds[k]) == "beegee":
			bg = k
	var orr = load("res://scripts/dungeon_orrery.gd")
	T.check("chart: the beegee sparkle and the Orrery swirl animate on the live layer", (bg.x == -99 or bg in mv._live_cells) and orr.has_method("draw_chart_live") and mv.top.has_method("_w2m") and mv.top.has_method("on_sheet"), str(mv._live_cells))
	var v0: Vector2 = mv.view_goal
	Input.action_press("cam_up", 1.0)
	await T._wait_for(func(): return mv.view_goal.y <= mv._clamp_view(Vector2(v0.x, -99), mv.zoom).y + 0.01, 6.0)
	Input.action_release("cam_up")
	await T.frames(2)
	T.check("chart: the right stick pans the chart, and the pointer hops along to stay in view", mv.view_goal.y < v0.y - 0.5 and mv.cell_in_view(mv.cursor), "%s -> %s cursor %s" % [str(v0), str(mv.view_goal), str(mv.cursor)])
	Input.action_press("aim", 1.0)
	await T._wait_for(func(): return mv.zoom <= mv.min_zoom() + 0.5, 6.0)
	Input.action_release("aim")
	await T.frames(2)
	var all_in := true
	for c in mv.chart_cells():
		all_in = all_in and mv.cell_in_view(c)
	T.check("chart: L2 zooms out until the whole chart fits", mv.zoom <= mv.min_zoom() + 0.5 and all_in, "zoom %.1f" % mv.zoom)
	await _go(T, mv, Vector2i(1, 5))
	await _shot(T, "chart_full_zoomed_out")
	await _tap(T, "map")
	await T._wait_for(func(): return not hud.map_open, 4.0)
	T.check("chart: closes", not hud.map_open)
	# --- the pause menu's chart
	await T._wait_for(func(): return Game.can_act(), 4.0)
	await _tap(T, "menu")
	var i := 0
	while hud.menu_open and str(hud.TABS[hud.tab]) != "chart" and i < 12:
		await _tap(T, "tab_next")
		i += 1
	var em = hud.menu_chart
	var em_ok: bool = em != null and is_instance_valid(em) and hud.menu_open
	if em_ok:
		await T._wait_for(func(): return not em._need_open, 4.0)
	T.check("chart: the menu's chart opens on Gullhaven", em_ok and em.embedded and em.cursor == Vector2i(0, 4) and em.cell_in_view(em.cursor), str(em.cursor) if em_ok else "no chart")
	if em_ok:
		await _tap(T, "nav_right")
		T.check("chart: in the menu, nav right moves the pointer (and stays on the chart tab)", em.cursor == Vector2i(1, 4) and str(hud.TABS[hud.tab]) == "chart", "%s %s" % [str(em.cursor), str(hud.TABS[hud.tab])])
		var ok_e: bool = await _go(T, em, Vector2i(1, 5))
		T.check("chart: the menu's chart names Monkeysphere's square", ok_e and _has(em.cell_info(em.cursor), "Monkeysphere Island") and em.cell_in_view(em.cursor))
		await _shot(T, "chart_menu_monkeysphere")
		var ok_e2: bool = await _go(T, em, hub)
		await _shot(T, "chart_menu_windmere", true)
		Input.action_press("fire", 1.0)
		await T._wait_for(func(): return em.zoom >= W.MapView.MAX_ZOOM - 0.5, 6.0)
		Input.action_release("fire")
		await T.frames(2)
		var e2: Rect2i = em.extent()
		var far: Vector2i = em.nearest_cell(Vector2i(e2.end.x - 1, e2.end.y - 1))
		var ok_far: bool = await _go(T, em, far)
		T.check("chart: the menu's chart zooms and follows the pointer to the far corner", ok_e2 and ok_far and em.cell_in_view(far), str(em.cursor))
		await _shot(T, "chart_menu_zoomed")
		await _tap(T, "tab_next")
		T.check("chart: R1 still changes tabs from the chart", str(hud.TABS[hud.tab]) != "chart")
	await _tap(T, "menu")
	await T._wait_for(func(): return not hud.menu_open, 4.0)
	T.check("chart: menu closes, game runs on", not hud.menu_open and not T.main.get_tree().paused)
	Game.visited = seen0
	Game.flags["north_front_open"] = north0
	if not north0:
		Game.flags.erase("north_front_open")
	await T.idle()
