extends RefCounted
## UI checks run from engine_test.gd: item-slot cycling order, wrap, blocking.


static func run(t, p) -> void:
	var keep_items: Array = Game.items.duplicate()
	var keep_slot: String = Game.slot_item
	for id in ["compass", "bombs", "telescope", "pebble"]:
		Game.give_item(id, false)
	# world_islands auto-slots the Bomb Bag the first time it sees it
	Game.flags["bombs_slotted"] = true
	await t.phys(3)
	var order: Array = Game.cycle_items()
	t.check("cycle: fixed order", order == ["telescope", "bombs", "compass", "pebble"], str(order))
	Game.slot_item = "telescope"
	Game.cycle_slot(1)
	t.check("cycle: next", Game.slot_item == "bombs", Game.slot_item)
	Game.cycle_slot(-1)
	Game.cycle_slot(-1)
	t.check("cycle: prev wraps", Game.slot_item == "pebble", Game.slot_item)
	Game.lock()
	t.check("cycle: blocked while locked", Game.cycle_blocked() != "")
	Game.unlock()
	Game.unlock_time = 0.0
	# real input: one press of item_next moves exactly one step
	Game.slot_item = "telescope"
	await t.phys(4)
	var before: String = Game.slot_item
	await t.press("item_next")
	await t.phys(2)
	t.check("cycle: input steps once", before == "telescope" and Game.slot_item == "bombs", before + " -> " + Game.slot_item)
	Game.items.clear()
	for id in keep_items:
		Game.items.append(id)
	Game.slot_item = keep_slot
	Game.stats_changed.emit()
	await _title_checks(t)


## Title: one Space / A press is confirm AND jump. On New Game (with a save)
## it must stop at the "Start over?" prompt, not skip past it or bounce back.
static func _title_checks(t) -> void:
	var h = Game.hud
	var keep_path: String = Game.SAVE_PATH
	Game.SAVE_PATH = "user://ui_test_save.json"
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string('{"version": 1}')
	f.close()
	# another run, a damaged one and a stranger's file: only real runs are listed
	var extra := {"user://ui_test_save_111.json": '{"version": 1}', "user://ui_test_save_222.json": "{broken", "user://ui_test_save_x.json": '{"version": 1}'}
	for p: String in extra:
		_write(p, extra[p])
	h.title_open = true
	h.title.visible = true
	h._goober_menu_inited = false
	h.title_idx = 0
	h._title_main()
	t.check("title: top launcher lists all 4 games + Quit", h.title_entries == ["goober", "johnbox", "bioslop", "shard", "quit"], str(h.title_entries))
	t.check("title: loading wheel hidden on top launcher", h.title_load_wheel != null and not h.title_load_wheel.visible)
	t.check("title: top launcher shows (and more!) and info card with animated previews", h.title_art.show_and_more and h.title_info_panel.visible and h.title_info_desc.text.contains("dream island") and h.title_info_updated.text.begins_with("Last updated:") and h.title_info_previews.size() == 2 and h.title_info_previews[0].tex != null and h.title_info_previews[1].tex != null, h.title_info_desc.text)
	h.title_idx = h.title_entries.find("shard")
	h._draw_title()
	t.check("title: Shard of Eternity reads game_meta.json updated info", h.title_info_name.text == "SHARD OF ETERNITY" and h.title_info_updated.text.contains("Last updated:"), h.title_info_updated.text)
	h.title_idx = 0
	h._draw_title()
	h.banner("Gullhaven")
	t.check("title: island banners blocked while title is open", not h.banner_card.visible and h.banner_card.modulate.a < 0.05)
	# JohnBox and Trivia Survival Island: open from top launcher, poke all four, leave by Back
	h.title_idx = h.title_entries.find("johnbox")
	h._draw_title()
	t.check("title: hovering JohnBox and Trivia Survival Island updates info card", h.title_info_name.text.contains("JOHNBOX") and h.title_info_name.text.contains("TRIVIA SURVIVAL ISLAND") and h.title_info_desc.text.contains("jackbox"), h.title_info_name.text)
	await t.press("confirm")
	await t.phys(3)
	t.check("johnbox: opens", h.title_state == "johnbox" and h.johnbox.visible and not h.title_menu.visible)
	for i in 4:
		h.johnbox.sel = i
		await t.press("confirm")
		await t.phys(2)
	t.check("johnbox: every game reacts", h.johnbox.pokes == [1, 1, 1, 1], str(h.johnbox.pokes))
	await preload("res://scripts/tmp0_test.gd").run(t, h)   # Trivia Murder Party 0: featured card + lobby
	await preload("res://scripts/jb_test.gd").run(t, h)   # the four placeholder games' toy pages
	h.johnbox.sel = 2
	await t.press("nav_down")
	await t.phys(2)
	t.check("johnbox: down reaches Back", h.johnbox.sel == 4, str(h.johnbox.sel))
	await t.press("confirm")
	await t.phys(3)
	t.check("johnbox: Back returns to the top launcher", h.title_state == "main" and not h.johnbox.visible and h.title_art.visible and str(h.title_entries[h.title_idx]) == "johnbox", h.title_state)
	# Enter Goober Lagoon sub-menu from top launcher!
	h.title_idx = h.title_entries.find("goober")
	await t.press("confirm")
	await t.phys(3)
	t.check("goober sub-menu: opens with Start, Load Runs, Settings, Credits, Back", h.title_state == "goober" and h.title_entries == ["new", "runs", "settings", "credits", "back_main"] and not h.title_art.show_and_more and not h.title_info_panel.visible and h.title_load_wheel.visible, str(h.title_entries))
	t.check("title: start row text", h.title_menu.get_child(0).text == "Start new Goober Lagoon adventure")
	t.check("runs: only runs that load are listed", h.title_runs.size() == 2, str(h.title_runs))
	# a new adventure gets its own file and leaves the others alone
	var run_path: String = Game.SAVE_PATH
	Game.start_fresh_run()
	t.check("runs: a new run never reuses a file", Game.SAVE_PATH != run_path and not Game.has_save() and Game._run_base() == "ui_test_save", Game.SAVE_PATH)
	t.check("runs: still listed from another run", Game.recent_runs().size() == 2)
	Game.SAVE_PATH = run_path
	for n in [333, 444]:
		extra["user://ui_test_save_%d.json" % n] = '{"version": 1}'
		_write("user://ui_test_save_%d.json" % n, '{"version": 1}')
	h._title_goober(1)
	t.check("runs: at most three are offered", h.title_runs.size() == 3, str(h.title_runs.size()))
	h.title_idx = h.title_entries.find("runs")
	await t.press("confirm")
	await t.phys(3)
	t.check("runs: Load Runs lists them", h.title_state == "runs" and h.title_entries == ["run:0", "run:1", "run:2", "back"], str(h.title_entries))
	await t.press("cancel")
	await t.phys(3)
	t.check("runs: back returns to Goober sub-menu", h.title_state == "goober" and str(h.title_entries[h.title_idx]) == "runs", h.title_state)
	h.title_idx = h.title_entries.find("new")
	h._draw_title()
	await t.phys(3)
	await t.get_tree().process_frame
	Input.action_press("confirm")
	Input.action_press("jump")
	await t.get_tree().process_frame
	Input.action_release("confirm")
	Input.action_release("jump")
	await t.phys(6)
	t.check("title: a fourth run asks first (one press)", h.title_open and h.title_state == "confirm_new" and h.title_idx == 0, h.title_state + " idx " + str(h.title_idx))
	await t.press("cancel")
	await t.phys(3)
	t.check("title: back from the prompt", h.title_state == "goober" and str(h.title_entries[h.title_idx]) == "new", h.title_state)
	h.title_idx = h.title_entries.find("runs")
	await t.press("nav_down")
	await t.phys(2)
	t.check("title: nav moves one row", str(h.title_entries[h.title_idx]) == "settings", str(h.title_entries[h.title_idx]))
	await t.press("confirm")
	await t.phys(3)
	t.check("title: Settings opens", h.title_state == "settings" and h.title_panel.visible)
	await t.press("menu")
	await t.phys(3)
	t.check("title: Settings back", h.title_state == "goober" and not h.title_panel.visible)
	h.title_idx = h.title_entries.find("credits")
	await t.press("confirm")
	await t.phys(3)
	t.check("title: Credits open", h.title_state == "credits" and h.credits_clip.visible)
	await t.press("cancel")
	await t.phys(3)
	t.check("title: Credits back", h.title_state == "goober")
	# mouse: a click on a row picks THAT row; a click on empty space does nothing
	h.title_idx = h.title_entries.find("new")
	h._draw_title()
	await t.phys(3)
	await _click(t, Vector2(30, 30))
	t.check("title: stray click ignored", h.title_state == "goober" and h.title_open, h.title_state)
	var row: Control = h.title_menu.get_child(h.title_entries.find("settings"))
	await _click(t, row.get_global_rect().get_center())
	t.check("title: clicking a row picks it", h.title_state == "settings", h.title_state + " idx " + str(h.title_idx))
	await t.press("menu")
	await t.phys(3)
	await t.press("cancel")
	await t.phys(3)
	t.check("goober sub-menu: cancel returns to top launcher", h.title_state == "main" and str(h.title_entries[h.title_idx]) == "goober" and not h.title_load_wheel.visible, h.title_state)
	h.title_open = false
	h.title.visible = false
	h.title_menu.visible = false
	h.title_info_panel.visible = false
	h.title_state = "main"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	for p: String in extra:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Game.SAVE_PATH = keep_path
	Game.clear_buffer()
	await t.phys(3)


static func _write(path: String, txt: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()


static func _click(t, at: Vector2) -> void:
	var pos: Vector2 = at
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	var vp: Viewport = t.get_viewport()
	vp.push_input(mm, true)   # viewport coords (headless windows are tiny)
	await t.get_tree().process_frame
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = pos
		e.global_position = pos
		vp.push_input(e, true)
		await t.get_tree().process_frame
	await t.phys(4)
