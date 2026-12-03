extends RefCounted
## Pause menu checks (agent Q), driven from ux_steps.gd:
##   * the menu opens over a dialog (System tab only) and Resume hands the
##     dialog back exactly where it was;
##   * a press left over from play (✕ = jump AND confirm, ○ = roll AND cancel)
##     doesn't pick a row or shut a menu that has just opened;
##   * cine.abort() drops a cutscene cleanly (what a world reload relies on).
## The full "Reset island from inside a dialog" reload runs in
## scenes/reset_dialog_test.tscn (a reload restarts the suite's own scene).

const Cine = preload("res://scripts/cine.gd")


static func _tap(T, action: String) -> void:
	Input.action_press(action)
	await T.frames(3)
	Input.action_release(action)
	await T.frames(3)


static func run(T) -> void:
	var h = T.hud
	var p = T.player
	await T.idle()
	if p.in_boat:
		T.tp(T.home.spawn_point())
		await T.frames(3)
		await T.idle()

	# --- the pause menu over a dialog
	Game.say([["Tester", "A test chat, first line."], ["Tester", "And the second line."]])
	T.auto_frames = -1000000000   # hold the suite's auto-answerer while we look
	await T.frames(2)
	var line0: String = h.text_label.text
	await _tap(T, "menu")
	var over: bool = h.menu_open and str(h.TABS[h.tab]) == "system" and h.dialog_active and h.get_tree().paused
	T.check("pause: the menu opens over a dialog, on System", over, "open %s tab %s dialog %s" % [h.menu_open, h.TABS[h.tab], h.dialog_active])
	await _tap(T, "tab_next")
	await _tap(T, "nav_right")
	T.check("pause: other tabs stay shut while a dialog waits", h.menu_open and str(h.TABS[h.tab]) == "system", str(h.TABS[h.tab]))
	h.sys_idx = 0
	await _tap(T, "confirm")   # Resume
	T.check("pause: Resume hands the dialog back intact", not h.menu_open and h.dialog_active and h.text_label.text == line0 and not h.get_tree().paused,
		"menu %s dialog %s '%s' paused %s" % [h.menu_open, h.dialog_active, h.text_label.text, h.get_tree().paused])
	T.auto_frames = 0
	var done: bool = await T.idle()
	T.check("pause: ...and the dialog then runs to its end", done and not h.dialog_active)

	# --- presses left over from play don't act in a menu that just opened
	var items0: Array = Game.items.duplicate()
	var slot0: String = Game.slot_item
	Game.items.clear()
	Game.items.append("telescope")
	Game.slot_item = ""
	Game._press_ms["confirm"] = Time.get_ticks_msec()        # ✕ for a jump, then Options
	Game._press_frame["confirm"] = Engine.get_physics_frames()
	h._open_menu()
	h._menu_input()
	var confirm_ok: bool = h.menu_open and Game.slot_item == ""
	h._close_overlays()
	Game._press_ms["cancel"] = Time.get_ticks_msec()         # ○ for a roll, then Options
	Game._press_frame["cancel"] = Engine.get_physics_frames()
	h._open_menu()
	h._menu_input()
	var cancel_ok: bool = h.menu_open
	h._close_overlays()
	Game.items.clear()
	for it in items0:
		Game.items.append(str(it))
	Game.slot_item = slot0
	T.check("pause: a leftover ✕ press doesn't pick a menu row", confirm_ok, "slot '%s'" % Game.slot_item)
	T.check("pause: a leftover ○ press doesn't shut the menu", cancel_ok)
	await T.frames(3)
	await T.idle()

	# --- cine.abort(): nothing of the cutscene is left running
	var lc0: int = Game.lock_count
	var at: Vector3 = p.global_position
	Cine.begin()
	Cine.dolly(at + Vector3(0, 3, 7), at + Vector3(0, 3, 5), at, at, 6.0)
	await T.frames(3)
	var running: bool = Cine.active() and Game.rig.cine_cam.current and Game.lock_count == lc0 + 1
	Cine.abort()
	Game.lock_count = lc0            # the reload path (Game.continue_game) resets the lock itself
	Game.rig.end_cine()
	await T.frames(3)
	Cine.begin()
	var relocks: bool = Game.lock_count == lc0 + 1
	Cine.end()
	await T.frames(2)
	T.check("pause: cine.abort() drops a running cutscene; the next one locks and hands the camera back",
		running and relocks and not Cine.active() and Game.lock_count == lc0 and Game.rig.cam.current,
		"running %s relocks %s active %s lock %d/%d" % [running, relocks, Cine.active(), Game.lock_count, lc0])
	await T.idle()
