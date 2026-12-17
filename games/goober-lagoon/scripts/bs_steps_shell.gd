extends RefCounted
## SHELL tests for CORE's harness (scenes/bs_test.tscn -- --steps=shell).
## Covers bs_save (on a scratch file), the HUD API, and the whole shell flow driven with
## fake menu presses: title -> lobby -> start_run -> MISSION card -> pause -> mission
## complete -> continue -> game over -> name entry -> high scores -> title.
## Screenshots (when the harness has t.shot): shell_title, shell_select, shell_scores,
## shell_lobby, shell_mission, shell_hud, shell_pause, shell_complete, shell_continue,
## shell_name, shell_table, shell_ending.

const SAVE := preload("res://scripts/bs_save.gd")
const META_TEST := "user://bioslop_meta_SHELLTEST.json"
const META := "res://scripts/bs_meta.gd"
const SNACKS := "res://scripts/bs_snacks.gd"


## Index of a title row id in the flow's current menu (-1 when that row isn't built).
static func _row(shell, id: String) -> int:
	var rows: Array = shell.menu()
	for i in rows.size():
		if str(rows[i][0]) == id:
			return i
	return -1


static func _owned(main: Node) -> Array:
	return load(SNACKS).owned(main) if ResourceLoader.exists(SNACKS) else []


## Wait for the flow's POWER SNACKS draft, vote card 0 on every pad until it closes.
static func _eat_draft(t, shell, shot_name: String = "") -> bool:
	var up: bool = await t.wait_until(func() -> bool: return shell.draft != null and is_instance_valid(shell.draft) and str(shell.draft.state) == "vote", 2400)
	if not up:
		return false
	if shot_name != "":
		await t.wait_phys(20)
		await _shot(t, shot_name)
	for i in 300:
		var d = shell.draft
		if d == null or not is_instance_valid(d):
			break
		if str(d.state) == "vote":
			for v in d.voters:
				if not bool(v["locked"]):
					d.vote(int(v["device"]), 0, true)
		await t.wait_phys(10)
	await _skip_dare(t, shell)
	return shell.draft == null


## DARES: the dare card follows the draft on mission_begun; everyone votes SKIP
static func _skip_dare(t, shell) -> void:
	if shell.get("dare_card") == null:
		await t.wait_phys(3)
	for i in 120:
		var c = shell.get("dare_card")
		if c == null or not is_instance_valid(c):
			return
		for v in c.voters:
			if not bool(v["locked"]):
				c.vote(int(v["device"]), 1, true)
		await t.wait_phys(5)


static func _shot(t, nm: String) -> void:
	if t.has_method("shot"):
		await t.shot(nm)


static func _press(shell, key: String, dev: int = -1) -> void:
	shell.pads.press(dev, key, 2)


## all_out with CORE in "continue" -> the CONTINUE? card; then `leave` takes CORE out of
## "continue" by another path: the card must close within a few frames, with no GAME OVER.
static func _continue_left_by(t, main: Node, shell, what: String, leave: Callable) -> void:
	await t.wait_until(func() -> bool: return str(main.state) == "playing", 1200)
	var m0: Node = main.mission
	main.state = "continue"
	main.emit_signal("all_out")
	t.ok(shell.cards.kind == "continue", "continue card up before %s" % what)
	await t.wait_phys(30)
	leave.call()
	var gone: bool = await t.wait_until(func() -> bool: return shell.cards.kind != "continue", 20)
	var ok_over := true
	for i in 40:   # long enough for a stale 10 s count (t was near 10) to have fired
		await t.wait_phys(1)
		if shell.cards.kind == "gameover":
			ok_over = false
	t.ok(gone and ok_over, "continue card cancels on %s, no GAME OVER (card '%s', shell %s, core %s)" % [what, shell.cards.kind, shell.state, str(main.state)])
	await t.wait_until(func() -> bool: return str(main.state) == "playing", 1200)
	t.ok(shell.state == "run" and str(main.state) == "playing" and is_instance_valid(main.mission), "run still live after %s (shell %s, core %s, same mission %s)" % [what, shell.state, str(main.state), str(main.mission == m0)])


static func run(t) -> void:
	var main: Node = t.main
	var real_path := SAVE.path
	SAVE.path = "user://bioslop_shelltest.json"
	SAVE.erase_files()
	await _save_steps(t)
	SAVE.erase_files()

	# META's profile on a scratch file (fresh: no mutators, so no picker)
	var meta_old := ""
	if ResourceLoader.exists(META):
		meta_old = load(META).path
		load(META).path = META_TEST
		load(META).reset()
		load(META).reload_profile()

	# ---- the shell on bs_main
	var shell = main.get_tree().get_first_node_in_group("bs_flow")
	var made := false
	if shell == null or not is_instance_valid(shell):
		shell = load("res://scripts/bs_title.gd").new()
		main.add_child(shell)
		shell.setup(main)
		made = true
	t.ok(shell != null and shell.pads != null, "shell: bs_title flow is up")
	# earlier suites may have left a card up (their runs drive the same flow): start clean
	shell.cards.hide_card()
	shell.cards.devices = []
	shell.pause.close()
	shell.pads.fake.clear()
	main.get_tree().paused = false
	var hud = main.get("hud")
	if hud == null or not is_instance_valid(hud):
		hud = load("res://scripts/bs_hud.gd").new()
		main.add_child(hud)
		hud.setup(main)
		main.set("hud", hud)
	shell.show_title()
	t.ok(shell.state == "title" and shell.screen.visible, "shell: title screen shows")
	await t.wait_until(func() -> bool: return shell._intro > 0.9, 600)
	await _shot(t, "shell_title")
	_press(shell, "down")
	await t.wait_phys(3)
	t.ok(shell.sel == 1, "title: down moves to the 2nd row (sel %d)" % shell.sel)
	if _row(shell, "lab") == 1:
		t.ok(shell.menu()[1][0] == "lab", "title: THE SLOP LAB is right after Start")
		_press(shell, "ok")
		var labbed: bool = await t.wait_until(func() -> bool: return shell.state == "lab" and shell.lab.visible, 30)
		t.ok(labbed and not shell.screen.visible, "title: THE SLOP LAB opens")
		await t.wait_phys(30)
		await _shot(t, "shell_lab")
		_press(shell, "back")
		var back_lab: bool = await t.wait_until(func() -> bool: return shell.state == "title" and shell.screen.visible, 60)
		t.ok(back_lab and not shell.lab.visible, "lab: ○ closes back to the title")
	if _row(shell, "friends") >= 0:
		shell.sel = _row(shell, "friends")
		_press(shell, "ok")
		var fr: bool = await t.wait_until(func() -> bool: return shell.state == "friends" and shell.gallery != null, 30)
		t.ok(fr, "title: FRIENDS opens the grotto gallery")
		await t.wait_phys(30)
		await _shot(t, "shell_friends")
		load("res://scripts/bs_input.gd").press(-1, "back", 2)
		var back_fr: bool = await t.wait_until(func() -> bool: return shell.state == "title", 60)
		t.ok(back_fr and shell.gallery == null, "friends: ○ closes back to the title")
	shell.sel = _row(shell, "select")
	_press(shell, "ok")
	await t.wait_until(func() -> bool: return shell.state == "select", 30)
	t.ok(shell.state == "select", "title: Mission Select opens")
	await _shot(t, "shell_select")
	_press(shell, "back")
	await t.wait_until(func() -> bool: return shell.state == "title", 30)
	shell.sel = _row(shell, "scores")
	_press(shell, "ok")
	await t.wait_until(func() -> bool: return shell.state == "scores", 30)
	t.ok(shell.state == "scores", "title: High Scores opens")
	await _shot(t, "shell_scores")
	_press(shell, "back")
	await t.wait_until(func() -> bool: return shell.state == "title", 30)
	shell.sel = 0
	_press(shell, "ok")
	await t.wait_until(func() -> bool: return shell.state == "lobby", 30)
	t.ok(shell.state == "lobby" and shell.lobby.visible, "title: Start opens the lobby")

	# ---- lobby: keyboard joins, a fake pad (device 7) joins, both ready
	var lb = shell.lobby
	_press(shell, "ok")
	await t.wait_until(func() -> bool: return lb.joined().size() == 1, 30)
	t.ok(lb.joined() == [0] and lb.slot_of_device(-1) == 0, "lobby: keyboard claims P1")
	var h0: String = lb.hero_id(0)
	_press(shell, "right")
	await t.wait_phys(3)
	t.ok(lb.hero_id(0) != h0 or lb.roster.size() == 1, "lobby: right cycles the hero (%s -> %s)" % [h0, lb.hero_id(0)])
	_press(shell, "ok", 7)
	await t.wait_until(func() -> bool: return lb.joined().size() == 2, 30)
	t.ok(lb.slot_of_device(7) == 1, "lobby: a second pad claims P2")
	_press(shell, "back", 7)
	await t.wait_until(func() -> bool: return lb.joined().size() == 1, 30)
	t.ok(lb.slot_of_device(7) == -1, "lobby: ○ on an unready player leaves")
	_press(shell, "ok", 7)
	await t.wait_until(func() -> bool: return lb.joined().size() == 2, 30)
	_press(shell, "down")
	await t.wait_phys(3)
	t.ok(lb.difficulty == "arcade", "lobby: P1 flips the difficulty to ARCADE")
	await t.wait_phys(20)   # let the previews build
	await _shot(t, "shell_lobby")
	_press(shell, "ok")
	_press(shell, "ok", 7)
	var started: bool = await t.wait_until(func() -> bool: return shell.state == "run", 600)
	t.ok(started, "lobby: everyone ready -> countdown -> run")
	t.ok(shell.run_live, "run: the flow's own run is live (drafts + JARS EARNED)")
	if ResourceLoader.exists(META):
		t.ok(main.get_node_or_null("BsFeats") != null, "meta: Meta.begin_run hooked the run (no picker on a fresh profile)")
	t.ok(main.get("difficulty") == "arcade" and (main.get("party") as Array).size() == 2, "run: start_run got the party and difficulty")
	t.ok(SAVE.last_diff() == "arcade" and SAVE.last_party().size() == 2, "save: the lobby remembered the picks")

	# ---- mission card + HUD
	var carded: bool = await t.wait_until(func() -> bool: return shell.cards.visible and shell.cards.kind == "mission_start", 600)
	t.ok(carded, "run: MISSION 1 START! card shows")
	await t.wait_until(func() -> bool: return shell.cards.t > 0.9, 300)
	await _shot(t, "shell_mission")
	if ResourceLoader.exists("res://scripts/bs_draft.gd"):
		var ate: bool = await _eat_draft(t, shell, "shell_draft_start")
		t.ok(ate and shell.state == "run", "draft: the run-start POWER SNACKS draft opens and closes (state %s)" % shell.state)
		t.ok(_owned(main).size() >= 1, "draft: the squad ate a snack (%s)" % str(_owned(main)))
	await t.wait_until(func() -> bool: return not shell.cards.visible, 900)
	t.ok(hud.visible, "hud: visible once the mission starts")
	hud.say("Slop at twelve o'clock! And three. And nine.", "granny")
	hud.boss_bar("King Glorp", 0.6)
	var ps: Array = main.get("players")
	if not ps.is_empty():
		hud.pop_score((ps[0] as Node3D).global_position + Vector3(0, 2, 0), 100, Color("ff5a5a"))
		t.ok(hud.pops.size() >= 1, "hud: pop_score makes a floating +100")
	t.ok(hud.boss_visible(), "hud: boss bar shows")
	await t.wait_phys(60)
	t.ok(not hud.bark.is_empty(), "hud: the radio bark is up")
	await _shot(t, "shell_hud")
	hud.boss_bar("King Glorp", 0.0)
	t.ok(not hud.boss_visible(), "hud: frac 0 hides the boss bar")

	# ---- pause: the flow's own pause (any joined player), then CORE's fallback open_pause
	_press(shell, "pause")
	await t.wait_until(func() -> bool: return shell.state == "paused", 30)
	t.ok(shell.state == "paused" and main.get_tree().paused and shell.pause.visible, "pause: Esc pauses the tree")
	if ResourceLoader.exists(SNACKS):
		t.ok(not shell.pause.snack_lines.is_empty(), "pause: lists the squad's snacks (%s)" % str(shell.pause.snack_lines))
	await _shot(t, "shell_pause")
	_press(shell, "ok")
	await t.wait_until(func() -> bool: return shell.state == "run", 30)
	t.ok(not main.get_tree().paused and not shell.pause.visible and main.get("paused") == false, "pause: Resume unpauses")
	var fb := "_fallback_pause" if main.has_method("_fallback_pause") else "open_pause"
	if main.has_method(fb):
		main.call(fb, 0)
		await t.wait_phys(3)
		var pn = main.get("_pause_node")
		t.ok(main.get("paused") == true and pn != null and is_instance_valid(pn) and pn.visible, "pause: CORE's open_pause shows the SHELL menu too")
		if pn != null and is_instance_valid(pn):
			pn.pads.press(-1, "down", 2)
			await t.wait_phys(4)
			t.ok(pn.sel == 1, "pause: down moves to Restart")
			pn.pads.press(-1, "up", 2)
			await t.wait_phys(4)
			pn.pads.press(-1, "ok", 2)
		await t.wait_until(func() -> bool: return main.get("paused") == false, 60)
		t.ok(main.get("paused") == false and not is_instance_valid(main.get("_pause_node")) or (pn != null and not pn.visible), "pause: Resume unpauses and closes")

	# ---- mission complete (signal faked) -> next mission
	for p in ps:
		if is_instance_valid(p):
			p.set("score", 4321)
	main.emit_signal("mission_cleared", int(main.get("mission_idx")), {"slots": {0: {"kills": 12, "rescues": 3, "shots": 40, "hits": 30}}})
	t.ok(shell.cards.kind == "complete", "cards: MISSION COMPLETE! shows")
	if ResourceLoader.exists("res://scripts/bs_grotto.gd"):
		t.ok(str(shell.cards.data.get("friends", "")).length() > 0, "cards: the friends line shows (%s)" % str(shell.cards.data.get("friends", "")))
	t.ok(SAVE.unlocked() >= 2, "save: clearing M1 unlocks M2 (%d)" % SAVE.unlocked())
	await t.wait_until(func() -> bool: return shell.cards.t > 2.6, 900)
	if shell.cards.cheer != null:
		t.ok(shell.cards.cheer.count() == ps.size() and shell.cards.cheer.posed == "cheer", "cards: every hero cheers over MISSION COMPLETE (%d)" % shell.cards.cheer.count())
	await _shot(t, "shell_complete")
	for i in 5:
		_press(shell, "ok")
		if await t.wait_until(func() -> bool: return shell.cards.kind != "complete", 60):
			break
	t.ok(shell.cards.kind != "complete", "cards: ✕ moves on to the next mission (%s t=%.1f state=%s)" % [shell.cards.kind, shell.cards.t, shell.state])
	if ResourceLoader.exists("res://scripts/bs_draft.gd"):
		var n0 := _owned(main).size()
		var ate2: bool = await _eat_draft(t, shell, "shell_draft_clear")
		t.ok(ate2, "draft: a \"clear\" draft after MISSION COMPLETE")
		t.ok(shell.draft_cheered, "draft: the heroes cheer when a snack wins")
		t.ok(shell.cards.cheer == null or shell.cards.cheer.count() == 0, "cards: the cheering lineup is gone after the card")
		t.ok(_owned(main).size() > n0, "draft: more snacks after the clear draft (%d -> %d)" % [n0, _owned(main).size()])
	var on2: bool = await t.wait_until(func() -> bool: return int(main.get("mission_idx")) == SAVE.next_after(1), 900)   # CORE: D1 (id 8) is next
	t.ok(on2, "complete -> draft -> MISSION 2 (id %d)" % int(main.get("mission_idx")))
	await t.wait_until(func() -> bool: return not shell.cards.visible or shell.cards.kind != "mission_start", 900)

	# ---- CONTINUE? card vs. a run that moved on by another path (BOTS, lockout fix): the card
	# cancels itself the moment CORE leaves "continue"; GAME OVER only if still "continue" at 0
	await _continue_left_by(t, main, shell, "continue_run", func() -> void: main.continue_run())
	await _continue_left_by(t, main, shell, "a continue_player drop-in", func() -> void: main.continue_player(0))
	await _continue_left_by(t, main, shell, "continue_run at the last tick", func() -> void:
		shell.cards.t = 9.97
		main.continue_run())
	await _continue_left_by(t, main, shell, "restart_mission (mission change)", func() -> void: main.restart_mission())
	# GAME OVER card + a drop-in during it: the run lives on
	await t.wait_until(func() -> bool: return str(main.state) == "playing", 1200)
	main.state = "continue"
	main.emit_signal("all_out")
	shell.cards.t = 9.99
	var go_up: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "gameover", 120)
	t.ok(go_up, "continue: still \"continue\" at 0 -> GAME OVER")
	main.continue_player(0)
	var go_gone: bool = await t.wait_until(func() -> bool: return shell.cards.kind != "gameover", 30)
	await t.wait_phys(10)
	t.ok(go_gone and shell.state == "run" and str(main.state) == "playing" and is_instance_valid(main.mission), "continue: a drop-in during GAME OVER cancels it, the run lives on (card %s, shell %s, core %s)" % [shell.cards.kind, shell.state, str(main.state)])

	# ---- arcade: all out -> continue (yes), then all out -> timeout -> game over -> name
	main.state = "continue"   # CORE sets this right before all_out
	main.emit_signal("all_out")
	t.ok(shell.cards.kind == "continue", "cards: CONTINUE? shows on all_out")
	await t.wait_until(func() -> bool: return shell.cards.t > 1.2, 300)
	await _shot(t, "shell_continue")
	_press(shell, "ok")
	await t.wait_until(func() -> bool: return shell.cards.kind != "continue", 60)
	t.ok(shell.state == "run", "continue: ✕ continues")
	ps = main.get("players")
	for p in ps:
		if is_instance_valid(p):
			p.set("score", 98765)
	main.state = "continue"
	main.emit_signal("all_out")
	for i in 12:
		_press(shell, "back")   # ○ hurries the count
		await t.wait_phys(4)
	var over: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "gameover", 1200)
	t.ok(over, "continue: running out of time -> GAME OVER")
	if shell.rs != null:
		var jars: bool = await t.wait_until(func() -> bool: return shell.state == "summary" and shell.rs.visible and shell.rs.mode == "summary", 600)
		t.ok(jars, "game over -> JARS EARNED")
		t.ok(_owned(main).is_empty(), "run end: the run's snacks are cleared")
		await t.wait_phys(90)
		await _shot(t, "shell_jars_gameover")
		for i in 12:
			if not shell.rs.visible:
				break
			shell.rs.pads.press(-1, "ok", 2)
			await t.wait_phys(30)
		t.ok(not shell.rs.visible, "JARS EARNED: ✕ moves on")
	var named: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "name", 1200)
	t.ok(named, "game over -> NEW HIGH SCORE name entry")
	await _shot(t, "shell_name")
	var dev := int(shell.cards.data.get("device", -1))
	_press(shell, "up", dev)
	await t.wait_phys(3)
	for i in 3:
		_press(shell, "ok", dev)
		await t.wait_phys(4)
	var tabled: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "scores" or shell.cards.kind == "name", 300)
	# two players with the same score: a second name entry may follow
	if shell.cards.kind == "name":
		dev = int(shell.cards.data.get("device", -1))
		for i in 3:
			_press(shell, "ok", dev)
			await t.wait_phys(4)
		tabled = await t.wait_until(func() -> bool: return shell.cards.kind == "scores", 300)
	t.ok(tabled, "name entry -> high score table")
	var top: Array = SAVE.scores()
	t.ok(not top.is_empty() and top[0]["name"] == "BAA" and int(top[0]["score"]) == 98765, "save: BAA 98765 is on the table (%s)" % str(top.slice(0, 2)))
	await _shot(t, "shell_table")
	await t.wait_until(func() -> bool: return shell.cards.t > 1.1, 300)
	_press(shell, "ok")
	var home: bool = await t.wait_until(func() -> bool: return shell.state == "title", 300)
	t.ok(home, "high scores -> back to the BIOSLOP title")
	t.ok(not hud.visible, "hud: hidden on the title")

	# ---- the ending card (look only)
	shell.cards.ending()
	await t.wait_phys(30)
	await _shot(t, "shell_ending")
	shell.cards.hide_card()
	shell.show_title()
	if made:
		shell.queue_free()
	elif main.has_meta("bs_test"):
		shell.screen.visible = false   # leave the harness the way we found it
		shell.state = "idle"
	await _bark_shots(t, shell)
	await _best_run_steps(t, shell)
	if ResourceLoader.exists(META) and ResourceLoader.exists("res://scripts/bs_run_summary.gd"):
		await _meta_steps(t, shell)
		load(META).reset()
		load(META).path = meta_old
		load(META).reload_profile()
	SAVE.erase_files()
	SAVE.path = real_path


## A boss bar + a radio bark at once with 1, 2 and 4 players: the bark sits top-centre.
static func _bark_shots(t, shell) -> void:
	if not t.has_method("start"):
		return
	var main: Node = t.main
	for n in [1, 2, 4]:
		await t.start(n, "easy", 0)
		shell.cards.hide_card()
		var hud = main.get("hud")
		hud.say("Big slop blob dead ahead! Aim for the wobbly bits, and whatever you do, don't lick it.", "granny")
		hud.boss_bar("King Glorp", 0.6)
		await t.wait_phys(150)
		var r: Rect2 = hud.bark_rect(hud.root.size)
		var vs: Vector2 = hud.root.size
		t.ok(not hud.bark.is_empty() and r.end.y < vs.y * 0.34, "hud %dp: the bark sits at the top (%s)" % [n, str(r)])
		var clear := true
		for s in n:
			if r.intersects(hud.panel_rect(s, vs)):
				clear = false
		t.ok(clear, "hud %dp: the bark doesn't cover a player panel" % n)
		await _shot(t, "shell_bark_%dp" % n)
		hud.boss_bar("", 0.0)
	if main.has_method("quit_to_bioslop_title"):
		main.quit_to_bioslop_title()
	if main.has_meta("bs_test"):
		shell.screen.visible = false
		shell.state = "idle"
		main.get("hud").visible = false


static func _save_steps(t) -> void:
	t.ok(SAVE.unlocked() == 1 and SAVE.scores().is_empty(), "save: a fresh file has M1 unlocked and no scores")
	SAVE.unlock(3)
	t.ok(SAVE.unlocked() == SAVE.pos_of(3), "save: unlock(3) opens M3 (and every chapter before it in the ORDER)")
	SAVE.unlock(1)
	t.ok(SAVE.unlocked() == SAVE.pos_of(3), "save: unlocking never goes backwards")
	for i in 12:
		SAVE.add_score("A%02d" % i, (i + 1) * 100, 1, "easy")
	var sc: Array = SAVE.scores()
	t.ok(sc.size() == 10 and int(sc[0]["score"]) == 1200 and int(sc[9]["score"]) == 300, "save: top 10 kept, sorted")
	t.ok(not SAVE.is_high(250) and SAVE.is_high(301), "save: is_high uses the 10th place")
	SAVE.remember_party([{"slot": 0, "device": -1, "hero": "zip", "color": Color.RED}, {"slot": 2, "device": 3, "hero": "blorb"}], "arcade")
	t.ok(SAVE.last_hero(0) == "zip" and SAVE.last_hero(2) == "blorb" and SAVE.last_hero(1) == "" and SAVE.last_diff() == "arcade", "save: last party round-trips")
	t.ok(not FileAccess.file_exists(SAVE.path + ".tmp"), "save: no temp file left behind")
	t.ok(FileAccess.file_exists(SAVE.path + ".bak"), "save: the previous file is kept as .bak")
	var f := FileAccess.open(SAVE.path, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	t.ok(SAVE.unlocked() == SAVE.pos_of(3), "save: a broken file falls back to the .bak")
	# a hard kill between the two renames: no file, a finished .tmp and the .bak -> the newer .tmp wins
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE.path))
	f = FileAccess.open(SAVE.path + ".tmp", FileAccess.WRITE)
	f.store_string(JSON.stringify({"unlocked": 5}))
	f.close()
	t.ok(SAVE.unlocked() == SAVE.pos_of(5), "save: a missing file falls back to a finished .tmp (an old-style count, migrated)")
	f = FileAccess.open(SAVE.path + ".tmp", FileAccess.WRITE)
	f.store_string("{\"unlocked\": 6, \"sco")
	f.close()
	t.ok(SAVE.unlocked() == SAVE.pos_of(3), "save: a half-written .tmp falls back to the .bak")
	SAVE.unlock(4)
	t.ok(FileAccess.file_exists(SAVE.path) and not FileAccess.file_exists(SAVE.path + ".tmp") and SAVE.unlocked() == SAVE.pos_of(4), "save: the next save writes a clean file again")
	SAVE.erase_files()
	f = FileAccess.open(SAVE.path, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	t.ok(SAVE.unlocked() == 1, "save: a broken file with no backup falls back to defaults")
	SAVE.erase_files()
	# P-6: nulls and nested objects where numbers/strings belong load as defaults, no script errors
	f = FileAccess.open(SAVE.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"unlocked": null, "diff": {"x": 1}, "party": [null, {"slot": {"a": 1}, "hero": [1]}, 7],
		"scores": [null, {"name": null, "score": {"n": 1}, "mission": [], "diff": null}, {"name": "ok", "score": "40", "mission": 2}],
		"runs": [{"names": [null, {"a": 1}], "heroes": null, "slots": [null], "deaths": null, "score": [], "time": {"t": 1}, "date": "x"}]}))
	f.close()
	var dd := SAVE.load_data()
	t.ok(int(dd["unlocked"]) == 1 and str(dd["diff"]) == "easy", "save: null unlocked / object diff load as defaults")
	t.ok(dd["party"].size() == 1 and int(dd["party"][0]["slot"]) == 0 and str(dd["party"][0]["hero"]) == "" and SAVE.last_hero(0) == "", "save: junk party entries are cleaned")
	var sc2: Array = dd["scores"]
	t.ok(sc2.size() == 2 and str(sc2[0]["name"]) == "ok" and int(sc2[0]["score"]) == 40 and str(sc2[1]["name"]) == "???" and int(sc2[1]["score"]) == 0, "save: junk score fields load as ??? / 0 (%s)" % str(sc2))
	var r0: Dictionary = dd["runs"][0]
	t.ok(r0["names"] == ["???", "???"] and r0["heroes"].is_empty() and int(r0["deaths"]) == 0 and float(r0["time"]) == 0.0, "save: junk run fields load as defaults (%s)" % str(r0))
	SAVE.erase_files()
	# P-8: blank initials never reach the boards
	SAVE.add_score("   ", 500, 1, "easy")
	SAVE.add_score("", 400, 1, "easy")
	SAVE.add_run({"names": [" ", "AB "], "deaths": 1, "score": 1, "time": 1.0})
	t.ok(str(SAVE.scores()[0]["name"]) == "???" and str(SAVE.scores()[1]["name"]) == "???", "save: blank initials become ???")
	t.ok(SAVE.runs()[0]["names"] == ["???", "AB"], "save: blank run initials become ??? (%s)" % str(SAVE.runs()[0]["names"]))
	SAVE.erase_files()
	# best runs: fewest deaths, then score, then time; top 20; v1 files migrate
	f = FileAccess.open(SAVE.path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"unlocked": 2, "scores": [{"name": "OLD", "score": 50, "mission": 1, "diff": "easy"}]}))
	f.close()
	t.ok(SAVE.runs().is_empty() and SAVE.scores().size() == 1 and SAVE.unlocked() == SAVE.pos_of(2), "save: a v1 file migrates (no runs, scores kept)")
	SAVE.add_run({"names": ["AAA"], "heroes": ["zip"], "slots": [0], "deaths": 5, "score": 100, "time": 900.0, "diff": "easy"})
	SAVE.add_run({"names": ["BBB"], "heroes": ["zip"], "slots": [0], "deaths": 2, "score": 10, "time": 900.0, "diff": "easy"})
	SAVE.add_run({"names": ["CCC"], "heroes": ["zip"], "slots": [0], "deaths": 5, "score": 300, "time": 950.0, "diff": "arcade"})
	SAVE.add_run({"names": ["DDD"], "heroes": ["zip"], "slots": [0], "deaths": 5, "score": 300, "time": 800.0, "diff": "arcade"})
	var order: Array = []
	for r in SAVE.runs():
		order.append(r["names"][0])
	t.ok(order == ["BBB", "DDD", "CCC", "AAA"], "save: runs sort by deaths, then score, then time (%s)" % str(order))
	for i in 20:
		SAVE.add_run({"names": ["Z%02d" % i], "deaths": 50 + i, "score": 0, "time": 1.0})
	t.ok(SAVE.runs().size() == 20 and SAVE.run_rank(99, 0, 1.0) == -1 and SAVE.run_rank(3, 0, 1.0) == 1, "save: runs keep the top 20; run_rank places a new run")
	SAVE.erase_files()


## A finished run with 3 squad deaths: the HUD counter, the tally, group initials on two
## pads at once, the BEST RUNS table, then the title's High Scores pages.
static func _best_run_steps(t, shell) -> void:
	if not t.has_method("start"):
		return
	var main: Node = t.main
	await t.start(2, "easy", 1)
	shell.cards.hide_card()
	var hud = main.get("hud")
	t.ok(hud.deaths() == 0, "deaths: a new run starts at 0 (%d)" % hud.deaths())
	for i in 3:
		if main.get("total_deaths") != null:
			main.set("total_deaths", int(main.get("total_deaths")) + 1)
		else:
			main.emit_signal("player_down", t.player(i % 2))
	await t.wait_phys(5)
	t.ok(hud.deaths() == 3, "deaths: the HUD counts squad deaths (%d)" % hud.deaths())
	await _shot(t, "shell_deaths_hud")
	for p in main.get("players"):
		p.set("score", 500)
	main.emit_signal("mission_cleared", int(main.get("mission_idx")), {})
	t.ok(shell.cards.kind == "complete" and int(shell.cards.data.get("deaths", -1)) == 3, "deaths: MISSION COMPLETE shows the squad deaths")
	await t.wait_until(func() -> bool: return shell.cards.t > 2.6, 900)
	await _shot(t, "shell_complete_deaths")
	shell.cards.hide_card()
	shell._set_state("run")
	main.emit_signal("run_finished")
	t.ok(shell.cards.kind == "ending", "run_finished -> ending card")
	await t.wait_until(func() -> bool: return shell.cards.t > 2.2, 600)
	_press(shell, "ok", 100)
	var grp: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "group", 120)
	t.ok(grp, "best runs: the squad made the top 20 -> group initials")
	await t.wait_phys(10)
	await _shot(t, "shell_group")
	for dev in [100, 101]:
		_press(shell, "up", dev)
	await t.wait_phys(4)
	for i in 3:
		for dev in [100, 101]:
			_press(shell, "ok", dev)
		await t.wait_phys(4)
	var tab: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "runs", 120)
	var rs: Array = SAVE.runs()
	t.ok(tab and not rs.is_empty() and rs[0]["names"] == ["BAA", "BAA"] and int(rs[0]["deaths"]) == 3 and int(rs[0]["score"]) == 1000, "best runs: the group entry is saved (%s)" % str(rs.slice(0, 1)))
	await t.wait_phys(20)
	await _shot(t, "shell_runs")
	await t.wait_until(func() -> bool: return shell.cards.t > 1.1, 300)
	_press(shell, "ok", 100)
	# then the usual top-score names (500 makes the table), then the score table
	for k in 6:
		await t.wait_until(func() -> bool: return shell.cards.kind != "runs" and shell.cards.t > 0.1, 60)
		if shell.cards.kind == "name":
			var d := int(shell.cards.data.get("device", -1))
			for i in 3:
				_press(shell, "ok", d)
				await t.wait_phys(4)
		elif shell.cards.kind == "scores":
			await t.wait_until(func() -> bool: return shell.cards.t > 1.1, 300)
			_press(shell, "ok")
			break
	var home: bool = await t.wait_until(func() -> bool: return shell.state == "title", 300)
	t.ok(home, "best runs -> scores -> back to the title")
	shell._set_state("scores")
	shell.scores_page = 0
	await t.wait_phys(5)
	await _shot(t, "shell_title_runs")
	_press(shell, "right")
	await t.wait_phys(5)
	t.ok(shell.scores_page == 1, "title High Scores: ◀▶ flips to the top scores")
	shell.show_title()
	if main.has_meta("bs_test"):
		shell.screen.visible = false
		shell.state = "idle"


## META wiring: a 3-clear profile (temp save) -> lobby done -> MUTATOR PICKER (○ back to the lobby,
## then START) -> start draft -> M6 complete -> clear draft -> "SOMETHING'S COOKING." -> MISSION 7
## -> clear -> ending -> JARS EARNED -> group initials -> best runs; then a pause-quit run -> JARS EARNED -> title.
static func _meta_steps(t, shell) -> void:
	var main: Node = t.main
	var Meta = load(META)
	Meta.reset()
	Meta.load_profile()["stats"]["clears"] = 3
	Meta.save_profile()
	Meta.reload_profile()
	t.ok(Meta.clears() == 3 and Meta.true_finale_unlocked() and Meta.picker_needed(), "meta: a faked 3-clear profile (TRUE FINALE + SLOP+ picker)")
	shell.show_title()
	var party := [{"slot": 0, "device": 100, "hero": "", "color": SAVE.SLOT_COLORS[0]}, {"slot": 1, "device": 101, "hero": "", "color": SAVE.SLOT_COLORS[1]}]
	shell._open_lobby(6)
	shell._on_lobby_done(party, "easy")
	t.ok(shell.state == "picker" and shell.rs.visible and shell.rs.mode == "picker", "picker: shows after the lobby when META has toggles")
	await t.wait_phys(40)
	await _shot(t, "shell_picker")
	shell.rs.pads.press(100, "back", 2)
	var back: bool = await t.wait_until(func() -> bool: return shell.state == "lobby" and shell.lobby.visible, 60)
	t.ok(back, "picker: ○ goes back to the lobby")
	shell._on_lobby_done(party, "easy")
	for i in 10:
		if shell.rs.on_start:
			break
		shell.rs.pads.press(100, "down", 2)
		await t.wait_phys(4)
	shell.rs.pads.press(100, "ok", 2)
	var go: bool = await t.wait_until(func() -> bool: return shell.state == "run" and int(main.get("mission_idx")) == 6, 120)
	t.ok(go and shell.run_live, "picker: START begins the run at Mission 6")
	# bs_m7.gd isn't in yet, so Meta.begin_run set last_mission 6; fake what it does once LEVELS lands it
	if Meta.next_mission_after(6) != 7:
		main.set("last_mission", 7)
	t.ok(int(main.get("last_mission")) == 7, "M7: this run's last mission is 7")
	shell.run_from = 1   # count it as a full run so the group leaderboard shows after
	var ate: bool = await _eat_draft(t, shell)
	t.ok(ate, "M7 run: the start draft")
	await t.wait_until(func() -> bool: return not shell.cards.visible, 900)
	main.emit_signal("mission_cleared", 6, {})
	t.ok(shell.cards.kind == "complete", "M6: MISSION COMPLETE")
	await t.wait_until(func() -> bool: return shell.cards.t > 2.6, 900)
	await _shot(t, "shell_complete_friends")
	_press(shell, "ok", 100)
	var ate2: bool = await _eat_draft(t, shell)
	t.ok(ate2, "M6: a clear draft (M7 is still to come)")
	var cook: bool = await t.wait_until(func() -> bool: return shell.cards.visible and shell.cards.kind == "cooking", 300)
	t.ok(cook, "M7: \"...WAIT. SOMETHING'S COOKING.\" card")
	await t.wait_until(func() -> bool: return shell.cards.t > 2.6, 600)
	await _shot(t, "shell_cooking")
	var m7: bool = await t.wait_until(func() -> bool: return int(main.get("mission_idx")) == 7, 900)
	t.ok(m7, "M7: the run rolls into Mission 7 instead of the ending (%d)" % int(main.get("mission_idx")))
	await t.wait_until(func() -> bool: return shell.cards.kind == "mission_start" and shell.cards.t > 1.0, 300)
	await _shot(t, "shell_m7_card")
	await t.wait_until(func() -> bool: return not shell.cards.visible, 900)
	main.emit_signal("mission_cleared", 7, {})
	await t.wait_until(func() -> bool: return shell.cards.t > 2.6, 900)
	_press(shell, "ok", 100)
	var end_card: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "ending", 600)
	t.ok(end_card and shell.draft == null, "M7 clear: no draft after the last mission -> ending")
	await t.wait_until(func() -> bool: return shell.cards.t > 2.2, 600)
	if shell.cards.cheer != null:
		t.ok(shell.cards.cheer.count() == 2, "ending: the squad cheers under the ending text (%d)" % shell.cards.cheer.count())
	await _shot(t, "shell_ending_cheer")
	_press(shell, "ok", 100)
	var jars: bool = await t.wait_until(func() -> bool: return shell.state == "summary" and shell.rs.visible, 300)
	t.ok(jars, "ending -> JARS EARNED")
	await t.wait_phys(120)
	await _shot(t, "shell_jars_ending")
	for i in 20:
		if not shell.rs.visible:
			break
		shell.rs.pads.press(100, "ok", 2)
		await t.wait_phys(30)
	var grp: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "group", 120)
	t.ok(grp, "JARS EARNED -> group initials (death leaderboard)")
	await t.wait_phys(30)
	if shell.cards.cheer != null:
		t.ok(shell.cards.cheer.count() == 2, "group sign-in: both heroes cheer (%d)" % shell.cards.cheer.count())
	await _shot(t, "shell_group_cheer")
	for i in 3:
		for dev in [100, 101]:
			_press(shell, "ok", dev)
		await t.wait_phys(4)
	var tab: bool = await t.wait_until(func() -> bool: return shell.cards.kind == "runs", 120)
	t.ok(tab, "-> BEST RUNS table")
	await t.wait_until(func() -> bool: return shell.cards.t > 1.1, 300)
	_press(shell, "ok", 100)
	for k in 8:
		await t.wait_until(func() -> bool: return shell.cards.kind != "runs" and shell.cards.t > 0.1, 60)
		if shell.cards.kind == "name":
			var d := int(shell.cards.data.get("device", -1))
			for i in 3:
				_press(shell, "ok", d)
				await t.wait_phys(4)
		elif shell.cards.kind == "scores":
			await t.wait_until(func() -> bool: return shell.cards.t > 1.1, 300)
			_press(shell, "ok")
			break
	var home: bool = await t.wait_until(func() -> bool: return shell.state == "title", 300)
	t.ok(home and not shell.run_live, "M7 run -> leaderboards -> title")
	main.set("last_mission", 6)

	# ---- pause -> quit: JARS EARNED, then the title
	shell._open_lobby(1)
	shell._on_lobby_done(party, "easy")
	for i in 10:
		if shell.rs.on_start:
			break
		shell.rs.pads.press(100, "down", 2)
		await t.wait_phys(4)
	shell.rs.pads.press(100, "ok", 2)
	await t.wait_until(func() -> bool: return shell.state == "run", 120)
	await _eat_draft(t, shell)
	await t.wait_until(func() -> bool: return not shell.cards.visible, 900)
	_press(shell, "pause", 100)
	await t.wait_until(func() -> bool: return shell.state == "paused", 30)
	await t.wait_phys(5)
	await _shot(t, "shell_pause_snacks")
	shell.pause.sel = 2   # Quit to BIOSLOP title
	_press(shell, "ok", 100)
	var qj: bool = await t.wait_until(func() -> bool: return shell.state == "summary" and shell.rs.visible, 120)
	t.ok(qj and _owned(main).is_empty(), "pause quit -> JARS EARNED (snacks cleared)")
	for i in 20:
		if not shell.rs.visible:
			break
		shell.rs.pads.press(100, "ok", 2)
		await t.wait_phys(30)
	var home2: bool = await t.wait_until(func() -> bool: return shell.state == "title", 120)
	t.ok(home2 and not shell.run_live, "JARS EARNED -> the BIOSLOP title")
	await t.wait_until(func() -> bool: return shell._intro > 0.9, 600)
	await _shot(t, "shell_title_meta")
	shell.show_title()
	if main.has_meta("bs_test"):
		shell.screen.visible = false
		shell.state = "idle"
