extends RefCounted
## QA5 shell lockouts (RIDES; run: -- --steps=shelllock): every shell screen stays drivable when the pads it captured are gone.
## Pads are "unplugged" by dropping them from shell.pads.sim_connected (and their fakes);
## a "new-id" pad is a fresh id added to sim_connected (+ shell.on_joy, like a real replug).
##   L-1 lobby: lost slot -> P1 duties pass on, a new pad reclaims it, it drops after the grace,
##       any device backs out when every joined pad is gone; P-2 a join cancels the countdown
##   L-2 JARS EARNED: closable by the keyboard / a new-id pad
##   L-3 mutator picker: back + START by the keyboard / a new-id pad
##   S-1 the snack draft / dare card wait for the pause menu; a pause-quit closes them
##   S-2 the dare tracker is dropped on end_run and on PILLOW BRAWL start
##   P-3 the snack draft auto-picks for an idle couch after 30 s
## (bs_save's .bak / type checks / blank initials live in bs_steps_shell._save_steps.)

const SAVE := preload("res://scripts/bs_save.gd")
const META := "res://scripts/bs_meta.gd"
const DARES := "res://scripts/bs_dares.gd"
const SAVE_TEST := "user://bioslop_LOCKOUTTEST.json"
const META_TEST := "user://bioslop_meta_LOCKOUTTEST.json"


static func _unplug(shell, d: int) -> void:
	var sc: Array = shell.pads.sim_connected if shell.pads.sim_connected is Array else []
	sc.erase(d)
	shell.pads.sim_connected = sc
	shell.pads.fake.erase(d)


static func _plug(shell, d: int) -> void:
	var sc: Array = shell.pads.sim_connected if shell.pads.sim_connected is Array else []
	if not sc.has(d):
		sc.append(d)
	shell.pads.sim_connected = sc
	shell.on_joy(d, true)


static func _tap(t, shell, d: int, k: String) -> void:
	shell.pads.press(d, k, 2)
	await t.wait_phys(5)


## Presses ok on `d` until JARS EARNED is gone (it has a tally phase first).
static func _close_jars(t, shell, d: int) -> bool:
	for i in 25:
		if not shell.rs.visible:
			break
		shell.pads.press(d, "ok", 2)
		await t.wait_phys(30)
	return await t.wait_until(func() -> bool: return not shell.rs.visible and shell.state == "title", 120)


static func _party(devs: Array) -> Array:
	var out: Array = []
	for i in devs.size():
		out.append({"slot": i, "device": int(devs[i]), "hero": "", "color": SAVE.SLOT_COLORS[i]})
	return out


## A campaign run through the real flow (lobby done -> _begin_run); waits for the banner.
static func _begin(t, shell, devs: Array) -> bool:
	shell.show_title()
	shell._open_lobby(1)
	shell._on_lobby_done(_party(devs), "easy")
	return await t.wait_until(func() -> bool: return shell.cards.visible and str(shell.cards.kind) == "mission_start" and str(t.main.state) == "playing", 1500)


static func _vote_out_draft(t, shell) -> void:
	for i in 300:
		var d = shell.draft
		if d == null or not is_instance_valid(d):
			return
		if str(d.state) == "vote":
			for v in d.voters:
				if not bool(v["locked"]):
					d.vote(int(v["device"]), 0, true)
		await t.wait_phys(10)


static func run(t) -> void:
	var main: Node = t.main
	var shell = main.get_tree().get_first_node_in_group("bs_flow")
	if shell == null or not is_instance_valid(shell) or shell.get("lobby") == null:
		t.ok(true, "lockout: no BIOSLOP flow in this scene (skipped)")
		return
	var save_old: String = SAVE.path
	SAVE.path = SAVE_TEST
	SAVE.erase_files()
	var Meta = load(META) if ResourceLoader.exists(META) else null
	var meta_old := ""
	if Meta != null:
		meta_old = Meta.path
		Meta.path = META_TEST
		Meta.reset()
		Meta.reload_profile()
	shell.cards.hide_card()
	shell.pause.close()
	shell.pads.fake.clear()
	main.get_tree().paused = false
	var sim_old = shell.pads.sim_connected

	await _lobby(t, shell)
	await _jars(t, shell)
	if Meta != null and shell.rs != null:
		await _picker(t, shell, Meta)
		Meta.reset()
		Meta.reload_profile()
	await _pause_waits(t, shell)
	await _dares(t, shell)

	shell.pads.fake.clear()
	shell.pads.sim_connected = sim_old
	shell.show_title()
	if main.has_meta("bs_test"):
		shell.screen.visible = false
		shell.state = "idle"
		var h = main.get("hud")
		if h != null:
			h.visible = false
	if Meta != null:
		Meta.reset()
		Meta.path = meta_old
		Meta.reload_profile()
	SAVE.erase_files()
	SAVE.path = save_old


# ------------------------------------------------------------------ L-1 / P-2 lobby

static func _lobby(t, shell) -> void:
	shell.pads.sim_connected = [0, 1]
	shell.show_title()
	shell._open_lobby(1)
	var lb = shell.lobby
	await t.wait_phys(5)
	await _tap(t, shell, 0, "ok")
	await _tap(t, shell, 1, "ok")
	t.ok(lb.slot_of_device(0) == 0 and lb.slot_of_device(1) == 1 and lb.lead_slot() == 0, "lobby: pads 0 and 1 join as P1 / P2")
	await _tap(t, shell, -1, "back")
	t.ok(shell.state == "lobby", "lobby: an unjoined keyboard can't back out while players are here")
	# P1's pad unplugged: P2 takes the difficulty
	_unplug(shell, 0)
	await t.wait_phys(3)
	t.ok(lb.lead_slot() == 1, "L-1 lobby: P1 unplugged -> P1 duties pass to P2 (lead %d)" % lb.lead_slot())
	var d0: String = lb.difficulty
	await _tap(t, shell, 1, "down")
	t.ok(lb.difficulty != d0, "L-1 lobby: P2 now flips the difficulty (%s -> %s)" % [d0, lb.difficulty])
	# the pad comes back under a new id: it reclaims P1's slot
	_plug(shell, 5)
	await _tap(t, shell, 5, "ok")
	t.ok(lb.slot_of_device(5) == 0 and lb.slots[0] != null and not bool(lb.slots[0]["ready"]) and lb.lead_slot() == 0, "L-1 lobby: a new-id pad reclaims the unplugged P1 slot")
	# both ready -> countdown; P-2: a new player joining cancels it
	await _tap(t, shell, 1, "ok")
	await _tap(t, shell, 5, "ok")
	t.ok(float(lb.start_t) > 0.0, "lobby: both ready -> countdown")
	_plug(shell, 6)
	await _tap(t, shell, 6, "ok")
	t.ok(float(lb.start_t) < 0.0 and lb.slot_of_device(6) == 2 and shell.state == "lobby", "P-2 lobby: a join mid-countdown cancels it (start_t %.2f)" % float(lb.start_t))
	# the newcomer's pad dies un-ready: after the grace the slot drops and the others can go
	_unplug(shell, 6)
	await t.wait_phys(60)
	t.ok(lb.slots[2] != null, "L-1 lobby: an unplugged slot waits out a grace period")
	var dropped: bool = await t.wait_until(func() -> bool: return lb.slots[2] == null, int(60 * (lb.LOST_GRACE + 1.0)))
	t.ok(dropped and float(lb.start_t) > 0.0, "L-1 lobby: after %.0f s the dead slot drops and the countdown runs (start_t %.2f)" % [lb.LOST_GRACE, float(lb.start_t)])
	await _tap(t, shell, 1, "back")   # un-ready before it starts a run
	t.ok(float(lb.start_t) < 0.0 and shell.state == "lobby", "lobby: back un-readies (no run started)")
	# every joined pad gone: the keyboard backs out (no waiting for the grace)
	_unplug(shell, 1)
	_unplug(shell, 5)
	await t.wait_phys(3)
	await _tap(t, shell, -1, "back")
	t.ok(shell.state == "title", "L-1 lobby: every joined pad unplugged -> the keyboard backs out (%s)" % shell.state)
	# a lone joined pad unplugged: it drops after the grace even if nobody presses anything
	shell.pads.sim_connected = [2]
	shell._open_lobby(1)
	await t.wait_phys(5)
	await _tap(t, shell, 2, "ok")
	_unplug(shell, 2)
	var gone: bool = await t.wait_until(func() -> bool: return lb.joined().is_empty(), int(60 * (lb.LOST_GRACE + 1.0)))
	_plug(shell, 3)
	await _tap(t, shell, 3, "back")
	t.ok(gone and shell.state == "title", "L-1 lobby: a lone unplugged slot drops; a new pad backs out")
	shell.pads.fake.clear()


# ------------------------------------------------------------------ L-2 JARS EARNED

static func _jars(t, shell) -> void:
	if shell.rs == null:
		return
	for who in [-1, 7]:
		shell.pads.sim_connected = [0, 1]
		shell.show_title()
		shell._set_state("summary")
		shell._after_summary = Callable(shell, "show_title")
		shell.rs.show_summary({}, [0, 1])
		await t.wait_phys(10)
		_unplug(shell, 0)
		_unplug(shell, 1)
		if who != -1:
			_plug(shell, who)
		var shut: bool = await _close_jars(t, shell, who)
		t.ok(shut, "L-2 JARS EARNED: its pads unplugged -> %s closes it (%s)" % ["the keyboard" if who == -1 else "new pad %d" % who, shell.state])
	shell.pads.fake.clear()


# ------------------------------------------------------------------ L-3 mutator picker (+ a real quit -> JARS EARNED)

static func _picker(t, shell, Meta) -> void:
	var main: Node = t.main
	Meta.reset()
	Meta.load_profile()["stats"]["clears"] = 3
	Meta.save_profile()
	Meta.reload_profile()
	if not bool(Meta.picker_needed()):
		t.ok(true, "picker: META has no toggles here (skipped)")
		return
	shell.pads.sim_connected = [0, 1]
	shell.show_title()
	shell._open_lobby(1)
	shell._on_lobby_done(_party([0, 1]), "easy")
	t.ok(shell.state == "picker" and shell.rs.visible, "picker: up for pads 0 / 1")
	await t.wait_phys(20)
	_unplug(shell, 0)
	_unplug(shell, 1)
	await _tap(t, shell, -1, "back")
	var back: bool = await t.wait_until(func() -> bool: return shell.state == "lobby", 60)
	t.ok(back, "L-3 picker: its pads unplugged -> the keyboard goes back (%s)" % shell.state)
	shell._on_lobby_done(_party([0, 1]), "easy")
	await t.wait_phys(10)
	_plug(shell, 7)
	for i in 12:
		if shell.rs.on_start:
			break
		await _tap(t, shell, 7, "down")
	await _tap(t, shell, 7, "ok")
	var go: bool = await t.wait_until(func() -> bool: return shell.state in ["run", "draft"] and shell.run_live, 120)
	t.ok(go, "L-3 picker: a new-id pad reaches START and begins the run (%s)" % shell.state)
	if not go:
		return
	await t.wait_until(func() -> bool: return str(main.state) == "playing", 1500)
	# the run's pads are gone too: a quit lands on JARS EARNED, which the new pad closes
	_unplug(shell, 7)
	shell.end_run(Callable(shell, "show_title"), true)
	t.ok(shell.state == "summary" and shell.rs.visible and shell.draft == null, "quit -> JARS EARNED (no draft left over)")
	var shut: bool = await _close_jars(t, shell, -1)
	t.ok(shut, "L-2 JARS EARNED after a real run: the keyboard closes it with the party's pads gone")
	shell.pads.fake.clear()


# ------------------------------------------------------------------ S-1 / P-3: pause during the banner

static func _pause_waits(t, shell) -> void:
	var main: Node = t.main
	shell.pads.sim_connected = []
	# A: pause on the banner -> no draft until resume; then an idle couch auto-picks after 30 s
	var up: bool = await _begin(t, shell, [100, 101])
	t.ok(up, "S-1: run up with the MISSION START banner")
	if not up:
		return
	shell._open_pause(100)
	await t.wait_phys(60 * 5)
	t.ok(shell.pause.visible and shell.draft == null and shell.dare_card == null, "S-1: paused through the banner -> no snack draft over the pause menu")
	shell._on_pause_chosen("resume")
	var drafted: bool = await t.wait_until(func() -> bool: return shell.draft != null and is_instance_valid(shell.draft) and str(shell.draft.state) == "vote", 900)
	t.ok(drafted and not shell.pause.visible, "S-1: the draft opens once the pause menu closes")
	if drafted:
		# N-7: a voter still browsing at 25 s isn't auto-picked; the 30 s counts from their last press
		await t.wait_phys(60 * 25)
		shell.pads.press(100, "right", 2)
		await t.wait_phys(60 * 10)
		t.ok(shell.draft != null and str(shell.draft.state) == "vote", "N-7 draft: a press at 25 s restarts the idle timer (still voting at 35 s)")
		var t0 := Time.get_ticks_msec()
		var f0 := Engine.get_physics_frames() - 60 * 10
		var idle: bool = await t.wait_until(func() -> bool: return shell.draft == null or str(shell.draft.state) != "vote", 60 * 40)
		var secs := float(Engine.get_physics_frames() - f0) / 60.0
		t.ok(idle and secs > 29.0 and secs < 33.0, "P-3 draft: no input for ~30 s -> the highlighted snacks lock in (%.1f s after the last press)" % secs)
		var shut: bool = await t.wait_until(func() -> bool: return shell.draft == null, 1200)
		t.ok(shut, "P-3 draft: the idle draft closes and the run goes on (%d ms)" % (Time.get_ticks_msec() - t0))
	shell.end_run(Callable(shell, "show_title"), true)
	await _close_jars(t, shell, 100)

	# B: pause on the banner, quit to title -> the draft never opens after
	up = await _begin(t, shell, [100, 101])
	if up:
		shell._open_pause(100)
		await t.wait_phys(10)
		shell._on_pause_chosen("title")
		t.ok(shell.state == "summary", "S-1: pause-quit during the banner -> JARS EARNED")
		await _close_jars(t, shell, 100)
		await t.wait_phys(60 * 5)
		t.ok(shell.state == "title" and shell.draft == null and shell.dare_card == null, "S-1: no draft / dare pops up after the quit (%s)" % shell.state)

	# C: a draft open when the run ends (game over / quit) is closed, not left over JARS EARNED
	up = await _begin(t, shell, [100, 101])
	if up:
		var d_up: bool = await t.wait_until(func() -> bool: return shell.draft != null and is_instance_valid(shell.draft), 900)
		var d = shell.draft
		shell.end_run(Callable(shell, "show_title"), true)
		await t.wait_phys(3)
		t.ok(d_up and shell.draft == null and (d == null or not is_instance_valid(d) or str(d.state) == "closed"), "S-1: end_run closes an open snack draft")
		t.ok(not main.get_tree().paused, "S-1: ...and the world isn't left frozen")
		await _close_jars(t, shell, 100)


# ------------------------------------------------------------------ S-1 / S-2 dares

static func _dares(t, shell) -> void:
	if not ResourceLoader.exists(DARES):
		return
	var main: Node = t.main
	var D = load(DARES)
	main.set_meta("bs_dares_test", true)
	shell.pads.sim_connected = []
	var up: bool = await _begin(t, shell, [100, 101])
	if up:
		var d_up: bool = await t.wait_until(func() -> bool: return shell.draft != null and is_instance_valid(shell.draft) and str(shell.draft.state) == "vote", 900)
		shell._open_pause(100)   # (a pause that lands as the draft ends)
		await _vote_out_draft(t, shell)
		await t.wait_phys(120)
		t.ok(d_up and shell.draft == null and shell.dare_card == null, "S-1: the dare card waits while the pause menu is up")
		shell._on_pause_chosen("resume")
		var dare: bool = await t.wait_until(func() -> bool: return shell.dare_card != null and is_instance_valid(shell.dare_card), 600)
		t.ok(dare, "S-1: the dare card opens after the pause menu closes")
		if dare:
			var c = shell.dare_card
			await t.wait_until(func() -> bool: return str(c.state) == "vote", 600)
			for v in c.voters:
				c.vote(int(v["device"]), 0, true)
			await t.wait_until(func() -> bool: return shell.dare_card == null, 900)
		t.ok(main.get_node_or_null(D.NODE_NAME) != null, "S-2: a dare is live")
		shell._on_pause_chosen("title")
		t.ok(main.get_node_or_null(D.NODE_NAME) == null, "S-2: quit-to-title drops the live dare")
		await _close_jars(t, shell, 100)
	# a tracker somehow alive at the brawl: the brawl start drops it
	D.tracker(main)
	t.ok(main.get_node_or_null(D.NODE_NAME) != null, "S-2: (a stray dare tracker)")
	shell.show_title()
	shell.brawl_lobby = true
	shell.lobby.open()
	shell._set_state("lobby")
	shell._on_lobby_done(_party([100, 101]), "easy")
	t.ok(main.get_node_or_null(D.NODE_NAME) == null, "S-2: PILLOW BRAWL start drops any campaign dare")
	await t.wait_phys(30)
	for b in main.get_tree().get_nodes_in_group("bs_brawl"):
		if b.has_method("_shutdown"):
			b._shutdown()
	main.get_tree().paused = false
	if main.has_method("quit_to_bioslop_title"):
		main.quit_to_bioslop_title()
	shell.show_title()
	await t.wait_phys(10)
	main.remove_meta("bs_dares_test")
