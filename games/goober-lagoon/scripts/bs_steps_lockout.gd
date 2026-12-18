extends RefCounted
## CORE / ARENA (QA5): no lockouts. main.menu_devices + PILLOW BRAWL's setup screen,
## scoreboard and pause with the human pads unplugged, Restart from the brawl setup,
## two pauses on one frame, and the brawl's freed-crate guard.
## Run: bs_test.tscn -- --steps=lockout   (add --bsshot=<dir> for screenshots)

const Brawl = preload("res://scripts/bs_brawl.gd")


static func _unplug(sh, d: int) -> void:
	var sc: Array = (sh.pads.sim_connected as Array).duplicate() if sh.pads.sim_connected is Array else []
	sc.erase(d)
	sh.pads.sim_connected = sc
	sh.pads.fake.erase(d)
	_mirror(sh, sc)
	sh.on_joy(d, false)


static func _plug(sh, d: int) -> int:
	var sc: Array = (sh.pads.sim_connected as Array).duplicate() if sh.pads.sim_connected is Array else []
	if not sc.has(d):
		sc.append(d)
	sh.pads.sim_connected = sc
	_mirror(sh, sc)
	return sh.on_joy(d, true)


## QA tip: the brawl has its own Pads (null pad list headless): keep its plug list in step.
static func _mirror(sh, sc: Array) -> void:
	var br = sh.get_tree().get_first_node_in_group("bs_brawl")
	if br != null and br.get("pads") != null:
		br.pads.sim_connected = sc.duplicate()


static func run(t) -> void:
	var main = t.main
	var sh = main.get("shell")
	if sh == null or not sh.has_method("on_joy") or not main.has_method("menu_devices"):
		t.ok(false, "lockout: needs the shell (bs_title) and main.menu_devices")
		return

	# ---------------------------------------------------------------- main.menu_devices
	var party0: Array = (main.party as Array).duplicate(true)
	sh.pads.sim_connected = [0, 1]
	t.ok(main.menu_devices([0]) == [0, -1], "menu_devices: a captured pad that is plugged in drives it, plus the laptop keyboard (%s)" % str(main.menu_devices([0])))
	t.ok(main.menu_devices([-1]) == [-1], "menu_devices: the keyboard always counts")
	_unplug(sh, 0)
	var fb: Array = main.menu_devices([0])
	t.ok(fb.has(-1) and fb.has(1) and not fb.has(0), "menu_devices: captured pad gone: every plugged-in pad + the keyboard (%s)" % str(fb))
	main.party = [{"slot": 0, "device": 0, "hero": "", "color": main.SLOT_COLORS[0]}]
	sh.pads.sim_connected = [1]
	var took: int = _plug(sh, 3)   # the same player's pad comes back as id 3
	var rm: Array = main.menu_devices([0])
	t.ok(took == 0 and rm.has(3), "menu_devices: a party pad back under a NEW id counts (slot %d, %s)" % [took, str(rm)])
	# N-5/N-6: P1's pad dead, P2's still plugged in: P2's pad AND the laptop keyboard drive menus
	sh.pads.sim_connected = [1]
	var n5: Array = main.menu_devices([0, 1])
	t.ok(n5.has(1) and n5.has(-1) and not n5.has(0), "N-5: P1's pad gone, P2's plugged in: P2's pad and the keyboard both drive menus (%s)" % str(n5))
	main.party = party0

	# ---------------------------------------------------------------- L-4: brawl setup, pad gone
	sh.pads.sim_connected = [0, 1, 2, 3]
	if sh.cards.visible:   # earlier suites can leave a mission card up; that blocks pause by design
		sh.cards.hide_card()
	sh._open_lobby(0)
	sh.brawl_lobby = true
	sh._on_lobby_done([{"slot": 0, "device": 0, "hero": "", "color": main.SLOT_COLORS[0]}], "easy")
	await t.wait_phys(2)
	var b = main.get_tree().get_first_node_in_group("bs_brawl")
	t.ok(b != null and b.state == "setup", "L-4: one human on pad 0 opens the brawl setup screen")
	if b == null:
		return
	await t.wait_phys(30)
	_unplug(sh, 0)
	var s0 := int(b.setup_sel)
	b.pads.press(-1, "down")
	await t.wait_phys(4)
	t.ok(int(b.setup_sel) != s0, "L-4: pad 0 unplugged: the keyboard steers the setup screen (%d -> %d)" % [s0, int(b.setup_sel)])
	_plug(sh, 5)   # a pad comes back under a new id
	var s1 := int(b.setup_sel)
	b.pads.press(5, "down")
	await t.wait_phys(4)
	t.ok(int(b.setup_sel) != s1, "L-4: a pad back under a new id steers it too (%d -> %d)" % [s1, int(b.setup_sel)])
	var s2 := int(b.setup_sel)
	b.pads.press(-1, "up")
	await t.wait_phys(4)
	t.ok(int(b.setup_sel) != s2, "N-6: with a human pad present again, the laptop keyboard still steers the brawl setup (%d -> %d, devs %s)" % [s2, int(b.setup_sel), str(b._devs())])
	_unplug(sh, 5)

	# ---------------------------------------------------------------- pause with no human pad, S-3 restart, P-1
	sh.pads.press(-1, "pause")
	await t.wait_phys(3)
	t.ok(str(sh.state) == "paused", "pause: the keyboard can pause the brawl setup with the human's pad gone (%s, card %s/%s, tree paused %s)" % [str(sh.state), str(sh.cards.visible), str(sh.cards.kind), str(sh.get_tree().paused)])
	await t.shot("lockout_a_setup_pause")
	if str(sh.state) == "paused":
		sh.pause.close()
		sh._on_pause_chosen("restart")
		await t.wait_phys(5)
	var b2 = main.get_tree().get_first_node_in_group("bs_brawl")
	t.ok(b2 == b and b2.state == "setup" and str(sh.state) == "run", "S-3: Restart on the brawl setup screen keeps the setup screen (no heroless campaign reload) (%s / %s)" % [str(b2.state) if b2 != null else "gone", str(sh.state)])
	# P-1: two pauses on one frame
	_plug(sh, 1)
	sh.pads.press(-1, "pause")
	sh.pads.press(1, "pause")
	await t.wait_phys(4)
	t.ok(str(sh.state) == "paused" and sh.pause.visible, "P-1: two pause presses on the same frame pause once (state %s)" % str(sh.state))
	if str(sh.state) == "paused":
		sh.pause.close()
		sh._on_pause_chosen("resume")
		await t.wait_phys(3)
	_unplug(sh, 1)

	# ---------------------------------------------------------------- START from the keyboard, P-7a, L-5 scoreboard
	while int(b.setup_sel) != 3:
		b.pads.press(-1, "down")
		await t.wait_phys(4)
	b.pads.press(-1, "ok")
	var built: bool = await t.wait_until(func(): return is_instance_valid(b) and (b.state == "intro" or b.state == "play"), 1200)
	t.ok(built, "L-4: the keyboard STARTs the round from the setup screen")
	await t.wait_until(func(): return b.state == "play", 300)
	# P-7a: a crate whose node was freed under it (a restart) is skipped, no script error
	b._crate_t = 0.0
	await t.wait_phys(2)
	if not (b._crates as Array).is_empty():
		((b._crates as Array)[0]["n"] as Node).free()
	await t.wait_phys(10)
	t.ok(b.state == "play", "P-7a: a freed crate is skipped (the round runs on; script errors fail the run)")
	# S-3 mid-round: Restart replays the round in place
	b.bonks[0] = 3
	sh._on_pause_chosen("restart")
	await t.wait_phys(5)
	t.ok(is_instance_valid(b) and int(b.bonks.get(0, 0)) == 0 and (b.state == "intro" or b.state == "play") and main.players.size() == 4, "S-3: Restart mid-round replays the brawl round (state %s, %d heroes)" % [str(b.state), main.players.size()])
	await t.wait_until(func(): return b.state == "play", 300)
	b.end_round()
	await t.wait_phys(4)
	b._close_podium()
	b._awards_done()   # (the podium is AWARDS' screen; skip straight to the scoreboard)
	await t.wait_until(func(): return b.state == "over", 600)
	await t.wait_phys(70)   # (the scoreboard listens after 1 s)
	var m0 := int(b.menu_sel)
	b.pads.press(-1, "right")
	await t.wait_phys(4)
	t.ok(b.state == "over" and int(b.menu_sel) != m0, "L-5: scoreboard with the human pad gone: the keyboard moves the menu (%d -> %d)" % [m0, int(b.menu_sel)])
	await t.shot("lockout_b_scoreboard")
	sh.pads.press(-1, "pause")
	await t.wait_phys(3)
	t.ok(str(sh.state) == "paused", "L-5: and can open pause over the scoreboard (%s)" % str(sh.state))
	if str(sh.state) == "paused":
		sh.pause.close()
		sh._on_pause_chosen("resume")
		await t.wait_phys(3)
	b.menu_sel = 0
	b.pads.press(-1, "ok")   # AGAIN
	var again: bool = await t.wait_until(func(): return is_instance_valid(b) and (b.state == "intro" or b.state == "play"), 600)
	t.ok(again, "L-5: the keyboard picks AGAIN on the scoreboard")
	b.choose("back")
	await t.wait_phys(10)
	sh.pads.sim_connected = null
	t.ok(main.get_tree().get_nodes_in_group("bs_brawl").is_empty() or not bool(main.brawl), "lockout: BACK leaves the brawl")
	await _howto(t, main, sh)


## The lobby's HOW TO PLAY card: any device opens / closes it, it never steals a join or a
## ready, ○ closes it without leaving, and the countdown runs with it open.
static func _howto(t, main, sh) -> void:
	var lb = sh.get("lobby")
	if lb == null or lb.get("help_open") == null:
		t.ok(false, "how to play: the lobby has the card")
		return
	if sh.cards.visible:
		sh.cards.hide_card()
	sh._open_lobby(1)
	await t.wait_phys(3)
	t.ok(str(sh.state) == "lobby" and not bool(lb.help_open), "how to play: the lobby opens with the card closed")
	sh.pads.press(-1, "help")
	await t.wait_phys(3)
	t.ok(bool(lb.help_open) and lb.joined().is_empty(), "how to play: the keyboard (H) opens it, and that joins nobody")
	await t.shot("lobby_howto")
	sh.pads.press(100, "ok")
	await t.wait_phys(3)
	var si: int = lb.slot_of_device(100)
	t.ok(si >= 0 and bool(lb.help_open), "how to play: a pad still joins with the card up (slot %d)" % si)
	sh.pads.press(100, "help")
	await t.wait_phys(3)
	t.ok(not bool(lb.help_open), "how to play: any device closes it (the pad's △)")
	sh.pads.press(101, "help")   # a pad that never joined
	await t.wait_phys(3)
	t.ok(bool(lb.help_open) and lb.slot_of_device(101) == -1, "how to play: an unjoined pad opens it without joining")
	sh.pads.press(100, "back")
	await t.wait_phys(3)
	t.ok(not bool(lb.help_open) and lb.slot_of_device(100) == si, "how to play: ○ closes it and the player stays joined")
	sh.pads.press(-1, "help")
	await t.wait_phys(3)
	sh.pads.press(100, "ok")
	await t.wait_phys(3)
	t.ok(bool(lb.help_open) and bool(lb.slots[si]["ready"]) and float(lb.start_t) >= 0.0, "how to play: ready-up works with the card up and the countdown starts (%.2f)" % float(lb.start_t))
	sh.pads.press(100, "back")   # first ○ closes the card ...
	await t.wait_phys(3)
	sh.pads.press(100, "back")   # ... then un-readies, then leaves
	await t.wait_phys(3)
	sh.pads.press(100, "back")
	await t.wait_phys(3)
	t.ok(lb.joined().is_empty() and float(lb.start_t) < 0.0, "how to play: ○ then un-readies and leaves as before")
	sh._on_lobby_back()
	await t.wait_phys(2)
