extends RefCounted
## INPUT tests (BOTS; scenes/bs_test.tscn -- --steps=input). "Does it work for 1-4 pads, and
## can a 4th person play on the laptop keyboard?" The REAL device paths are driven:
## keyboard = physical keys and pads 0..3 = joypad buttons/axes, through
## Input.parse_input_event, with the shell's Pads.sim_connected standing in for
## plugged-in pads. Configs: 1, 2, 3, 4 pads; 3 pads + keyboard as P4; keyboard alone.
## Each one: lobby join / hero pick / difficulty / ready -> run -> draft vote -> every hero
## moves on its own device only (no keyboard/pad double count) -> pause -> CONTINUE.
## The two keyboard configs also check 12-way pad aim, keyboard aim, crouch, fire, jump,
## goo bomb, ride in/out, initials (single + group), the Lab and the run summary, plus
## unplugging pads mid-run (run, pause, draft, initials, CONTINUE never stall) and a
## replug under a new id.

const SAVE := preload("res://scripts/bs_save.gd")
const META := "res://scripts/bs_meta.gd"
const META_TEST := "user://bioslop_meta_INPUTTEST.json"
const KB := -1
const KEYS := [KEY_ENTER, KEY_SPACE, KEY_K, KEY_J, KEY_L, KEY_I, KEY_ESCAPE, KEY_P, KEY_SHIFT,
	KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_BACKSPACE]
const BTNS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_START,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]


# ------------------------------------------------------------------ raw device events

static func _key(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func _btn(d: int, b: JoyButton, on: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = d
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func _axis(d: int, ax: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = d
	e.axis = ax
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


static func _release_all() -> void:
	for k in KEYS:
		_key(k, false)
	for d in 4:
		for b in BTNS:
			_btn(d, b, false)
		_axis(d, JOY_AXIS_LEFT_X, 0.0)
		_axis(d, JOY_AXIS_LEFT_Y, 0.0)


## Hold a logical control on a device: keyboard keys or pad buttons.
static func _hold(d: int, what: String, on: bool) -> void:
	if d == KB:
		var km := {"ok": KEY_ENTER, "back": KEY_ESCAPE, "pause": KEY_P, "esc": KEY_ESCAPE, "left": KEY_A, "right": KEY_D,
			"up": KEY_W, "down": KEY_S, "jump": KEY_K, "fire": KEY_J, "bomb": KEY_L, "act": KEY_I, "lock": KEY_SHIFT}
		_key(km[what], on)
	else:
		var bm := {"ok": JOY_BUTTON_A, "back": JOY_BUTTON_B, "pause": JOY_BUTTON_START, "esc": JOY_BUTTON_START,
			"left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN,
			"jump": JOY_BUTTON_A, "fire": JOY_BUTTON_X, "bomb": JOY_BUTTON_B, "act": JOY_BUTTON_Y, "lock": JOY_BUTTON_LEFT_SHOULDER}
		_btn(d, bm[what], on)


static func _tap(t, d: int, what: String) -> void:
	_hold(d, what, true)
	await t.wait_phys(3)
	_hold(d, what, false)
	await t.wait_phys(3)


static func _dn(d: int) -> String:
	return "keyboard" if d == KB else "pad %d" % d


# ------------------------------------------------------------------ the suite

static func run(t) -> void:
	var main: Node = t.main
	var real_path := SAVE.path
	SAVE.path = "user://bioslop_inputtest.json"
	if FileAccess.file_exists(SAVE.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE.path))
	var meta_old := ""
	if ResourceLoader.exists(META):
		meta_old = load(META).path
		load(META).path = META_TEST
		load(META).reset()
		load(META).reload_profile()
	var shell = main.get_tree().get_first_node_in_group("bs_flow")
	if shell == null or not is_instance_valid(shell):
		shell = load("res://scripts/bs_title.gd").new()
		main.add_child(shell)
		shell.setup(main)
	var hud = main.get("hud")
	if hud == null or not is_instance_valid(hud):
		hud = load("res://scripts/bs_hud.gd").new()
		main.add_child(hud)
		hud.setup(main)
		main.set("hud", hud)
	t.ok(shell != null and shell.pads != null and shell.pads.has_method("connected"), "input: shell flow + Pads.connected() are up")

	# the keyboard and a pad are separate players: never merged (device -3 is standalone only)
	_release_all()
	_key(KEY_D, true)
	await t.wait_phys(2)
	t.ok(BsInputRead.mv(KB).x > 0.5 and BsInputRead.mv(0).x == 0.0, "input: keyboard right is not pad 0's right")
	_key(KEY_D, false)
	_btn(0, JOY_BUTTON_DPAD_LEFT, true)
	await t.wait_phys(2)
	t.ok(BsInputRead.mv(0).x < -0.5 and BsInputRead.mv(KB).x == 0.0, "input: pad 0 left is not the keyboard's left")
	_btn(0, JOY_BUTTON_DPAD_LEFT, false)
	t.ok(str(main.default_party()[0]["device"]) == "-3", "input: only the shell-less standalone party uses the merged device -3")

	var cfgs: Array = [[0], [0, 1], [0, 1, 2], [0, 1, 2, 3], [0, 1, 2, KB], [KB]]
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--input_cfg="):   # e.g. --input_cfg=0,1,2,-1 (one layout only)
			cfgs = [Array(str(a).substr(12).split(",")).map(func(x): return int(x))]
	for cfg in cfgs:
		await _config(t, main, shell, hud, cfg, cfg.has(KB))

	await _lab_and_summary(t, shell)

	_release_all()
	shell.pads.sim_connected = null
	shell.pads.fake.clear()
	if ResourceLoader.exists(META):
		load(META).reset()
		load(META).path = meta_old
		load(META).reload_profile()
	if FileAccess.file_exists(SAVE.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE.path))
	SAVE.path = real_path


## One party layout, start to finish.
static func _config(t, main: Node, shell, hud, devs: Array, full: bool) -> void:
	var nm := "+".join(devs.map(func(d): return "KB" if d == KB else "pad%d" % d))
	_release_all()
	shell.pads.fake.clear()
	shell.pads.sim_connected = devs.filter(func(d): return d >= 0)
	shell.cards.hide_card()
	shell.pause.close()
	main.get_tree().paused = false
	main.set("paused", false)
	await t.wait_phys(4)
	# ---- lobby
	shell._open_lobby(0)
	var lb = shell.lobby
	await t.wait_phys(4)
	for i in devs.size():
		await _tap(t, devs[i], "ok")
		await t.wait_until(func() -> bool: return lb.joined().size() == i + 1, 30)
	var joined_ok := true
	for i in devs.size():
		joined_ok = joined_ok and lb.slot_of_device(devs[i]) == i
	t.ok(joined_ok and lb.joined().size() == devs.size(), "[%s] lobby: each device joins its own slot (%s)" % [nm, str(lb.joined())])
	var pick_ok := true
	for i in devs.size():
		var before: Array = []
		for j in devs.size():
			before.append(lb.hero_id(j))
		await _tap(t, devs[i], "right")
		for j in devs.size():
			var changed: bool = lb.hero_id(j) != before[j]
			if (j == i and not changed and lb.roster.size() > 1) or (j != i and changed):
				pick_ok = false
	t.ok(pick_ok, "[%s] lobby: ◀ ▶ changes only that player's hero" % nm)
	if devs.has(KB):
		t.ok(lb.key_hint().contains("J fire") and lb.key_hint().contains("Esc/P pause"), "[%s] lobby: the keyboard player's card shows the keys" % nm)
	var d0: String = lb.difficulty
	await _tap(t, devs[0], "down")
	t.ok(lb.difficulty != d0, "[%s] lobby: P1 flips the difficulty (%s -> %s)" % [nm, d0, lb.difficulty])
	if lb.difficulty != "arcade":
		await _tap(t, devs[0], "down")
	for i in devs.size():
		await _tap(t, devs[i], "ok")
	var started: bool = await t.wait_until(func() -> bool: return shell.state in ["run", "draft"] and str(main.state) in ["building", "playing"], 900)
	t.ok(started, "[%s] lobby: everyone ready -> run (shell %s, core %s)" % [nm, shell.state, str(main.state)])
	var party: Array = main.get("party")
	var pdev_ok: bool = party.size() == devs.size()
	for e in party:
		pdev_ok = pdev_ok and int(e["device"]) == devs[int(e["slot"])]
	t.ok(pdev_ok and str(main.get("difficulty")) == "arcade", "[%s] run: party devices %s, %s" % [nm, str(party.map(func(e): return e["device"])), str(main.get("difficulty"))])
	# ---- the run-start draft: everyone votes on their own device
	if ResourceLoader.exists("res://scripts/bs_draft.gd"):
		var up: bool = await t.wait_until(func() -> bool: return shell.draft != null and is_instance_valid(shell.draft) and str(shell.draft.state) == "vote", 1800)
		if up:
			var dr = shell.draft
			t.ok(dr.voters.size() == devs.size(), "[%s] draft: one voter per player (%d)" % [nm, dr.voters.size()])
			if full:
				# P2's pad gets unplugged mid-vote: the vote must not stall
				var gone: int = devs[1] if devs.size() > 1 and devs[1] != KB else -99
				if gone != -99:
					shell.pads.sim_connected.erase(gone)
				for d in devs:
					if d == gone:
						continue
					await _tap(t, d, "right")
					await _tap(t, d, "ok")
				var closed: bool = await t.wait_until(func() -> bool: return shell.draft == null, 900)
				t.ok(closed, "[%s] draft: keyboard + pads vote, an unplugged pad's vote auto-locks, the draft closes" % nm)
				if gone != -99:
					shell.pads.sim_connected.append(gone)
			else:
				for d in devs:
					await _tap(t, d, "ok")
				var closed2: bool = await t.wait_until(func() -> bool: return shell.draft == null, 900)
				t.ok(closed2, "[%s] draft: every device votes, the draft closes" % nm)
	# the DARE card (or another draft) may follow: everyone votes ✕ on their own device
	for k in 40:
		if shell.state == "run" and str(main.state) == "playing" and main.get("paused") == false:
			break
		if shell.state == "draft":
			for d in devs:
				await _tap(t, d, "ok")
		await t.wait_phys(20)
	await t.wait_until(func() -> bool: return str(main.state) == "playing" and not shell.cards.visible and shell.draft == null and shell.state == "run", 1200)
	main.set("god", true)
	await t.wait_phys(30)
	var pl0 = main.players[0] if not main.players.is_empty() else null
	t.ok(str(main.state) == "playing" and not main.get_tree().paused and main.get("paused") == false and shell.state == "run", "[%s] run: live and free (core %s, tree paused %s, main.paused %s, shell %s, card %s/%s, world %s, P1 %s alive %s)" % [nm, str(main.state), str(main.get_tree().paused), str(main.get("paused")), shell.state, shell.cards.kind, str(shell.cards.visible), str(main.world.process_mode) if main.get("world") != null else "-", str(pl0.get("state")) if pl0 != null else "-", str(pl0.get("alive")) if pl0 != null else "-"])
	var ps: Array = []
	for p in main.players:
		if is_instance_valid(p):
			ps.append(p)
	ps.sort_custom(func(a, b) -> bool: return int(a.slot) < int(b.slot))
	var dev_ok: bool = ps.size() == devs.size()
	for p in ps:
		dev_ok = dev_ok and int(p.device) == devs[int(p.slot)]
	t.ok(dev_ok, "[%s] run: each hero listens to its own device" % nm)
	if devs.has(KB):
		var kp = ps[devs.find(KB)]
		var pad_quiet := true
		for p in ps:
			if int(p.device) != KB and hud.key_hint(p) != "":
				pad_quiet = false
		t.ok(hud.key_hint(kp).contains("J fire") and pad_quiet, "[%s] hud: key glyphs under the keyboard player's panel only (%s)" % [nm, hud.key_hint(kp)])
	# ---- every hero moves on its own device only (no double count)
	var mv_ok := true
	for i in ps.size():
		var x0: Array = ps.map(func(p): return (p as Node3D).global_position.x)
		_hold(devs[i], "right", true)
		await t.wait_phys(24)
		_hold(devs[i], "right", false)
		await t.wait_phys(6)
		for j in ps.size():
			var dx: float = (ps[j] as Node3D).global_position.x - float(x0[j])
			if (j == i and dx < 0.8) or (j != i and absf(dx) > 0.4):
				mv_ok = false
				t.ok(false, "[%s] move: %s held right, P%d moved %.2f m" % [nm, _dn(devs[i]), j + 1, dx])
	t.ok(mv_ok, "[%s] move: each device walks only its own hero" % nm)
	if full:
		await _actions(t, main, shell, ps, devs, nm)
	# ---- pause from the last player's device, then resume
	var pd: int = devs[devs.size() - 1]
	await _tap(t, pd, "pause")
	var paused: bool = await t.wait_until(func() -> bool: return shell.state == "paused", 30)
	await t.wait_phys(10)
	t.ok(paused and shell.state == "paused" and main.get_tree().paused, "[%s] pause: %s pauses (and stays paused)" % [nm, _dn(pd)])
	if pd == KB:
		await _tap(t, KB, "esc")
		var res_esc: bool = await t.wait_until(func() -> bool: return shell.state == "run", 30)
		t.ok(res_esc, "[%s] pause: keyboard Esc resumes" % nm)
		await _tap(t, KB, "esc")
		var p2: bool = await t.wait_until(func() -> bool: return shell.state == "paused", 30)
		await t.wait_phys(10)
		t.ok(p2 and shell.state == "paused", "[%s] pause: keyboard Esc opens the pause menu without closing it on the same press" % nm)
	await _tap(t, devs[0], "back")
	var resumed: bool = await t.wait_until(func() -> bool: return shell.state == "run" and not main.get_tree().paused, 30)
	t.ok(resumed, "[%s] pause: %s ○ resumes" % [nm, _dn(devs[0])])
	# ---- CONTINUE? on the last player's device
	await t.wait_until(func() -> bool: return str(main.state) == "playing", 300)
	main.state = "continue"
	main.emit_signal("all_out")
	await t.wait_phys(10)
	await _tap(t, pd, "ok")
	var cont: bool = await t.wait_until(func() -> bool: return str(main.state) == "playing" and shell.cards.kind != "continue", 60)
	t.ok(cont and shell.state == "run", "[%s] continue: %s ✕ continues" % [nm, _dn(pd)])
	if full:
		await _unplug(t, main, shell, ps, devs, nm)
	# ---- back to the title
	main.set("god", false)
	_release_all()
	main.quit_to_bioslop_title()
	shell.show_title()
	await t.wait_phys(10)


## Aim, crouch, fire, jump, goo bomb, ride in/out for every player of the layout.
static func _actions(t, main: Node, shell, ps: Array, devs: Array, nm: String) -> void:
	for i in ps.size():
		var p = ps[i]
		var d: int = devs[i]
		await t.wait_until(func() -> bool: return bool(p.on_ground), 120)
		# aim
		# digital diagonals (keyboard keys, or a pad's D-pad): 30° off horizontal, 60° with
		# lock (Shift / L1), up/down alone = straight up/down, mirrored on both sides
		var want := [[["right"], false, 0], [["right", "up"], false, 30], [["up"], false, 90], [["left", "up"], false, 150],
			[["left"], false, 180], [["left", "down"], false, -150], [["right", "down"], false, -30],
			[["right", "up"], true, 60], [["left", "up"], true, 120], [["left", "down"], true, -120], [["right", "down"], true, -60]]
		var bad_dig: Array = []
		for w in want:
			for c in w[0]:
				_hold(d, c, true)
			_hold(d, "lock", bool(w[1]))
			await t.wait_phys(4)
			var got := rad_to_deg((p.aim as Vector2).angle())
			if absf(wrapf(got - float(w[2]), -180.0, 180.0)) > 0.01:
				bad_dig.append("%s%s->%.2f" % ["+".join(w[0]), "+lock" if w[1] else "", got])
			for c in w[0]:
				_hold(d, c, false)
			_hold(d, "lock", false)
			await t.wait_phys(3)
			if not bool(p.on_ground):
				await t.wait_until(func() -> bool: return bool(p.on_ground), 120)
		t.ok(bad_dig.is_empty(), "[%s] aim: %s digital diagonals 30° (60° locked), symmetric %s" % [nm, "keys" if d == KB else "D-pad of " + _dn(d), str(bad_dig)])
		if d == KB:
			pass
		else:
			var hits := 0
			var miss: Array = []
			for k in 12:
				var a := k * PI / 6.0
				if k == 9:
					continue   # straight down on the ground = crouch (tested below)
				_axis(d, JOY_AXIS_LEFT_X, cos(a))
				_axis(d, JOY_AXIS_LEFT_Y, -sin(a))
				await t.wait_phys(3)
				var got := rad_to_deg((p.aim as Vector2).angle())
				if absf(wrapf(got - rad_to_deg(a), -180.0, 180.0)) < 1.0:
					hits += 1
				else:
					miss.append("%d->%.0f" % [k * 30, got])
				_axis(d, JOY_AXIS_LEFT_X, 0.0)
				_axis(d, JOY_AXIS_LEFT_Y, 0.0)
				await t.wait_phys(2)
			t.ok(hits == 11, "[%s] aim: %s stick aims all 12 ways (11 + crouch) %s" % [nm, _dn(d), str(miss)])
		# crouch
		_hold(d, "down", true)
		await t.wait_phys(4)
		t.ok(bool(p.crouching), "[%s] crouch: %s down on the ground crouches" % [nm, _dn(d)])
		_hold(d, "down", false)
		await t.wait_phys(4)
		# fire
		var b0 := _bullets_of(main, p)
		var b1 := b0
		_hold(d, "fire", true)
		for k in 24:
			await t.wait_phys(1)
			b1 = maxi(b1, _bullets_of(main, p))
		_hold(d, "fire", false)
		t.ok(b1 > b0, "[%s] fire: %s shoots (%d -> %d bullets)" % [nm, _dn(d), b0, b1])
		await t.wait_phys(4)
		# jump
		var y0: float = (p as Node3D).global_position.y
		_hold(d, "jump", true)
		await t.wait_phys(8)
		var y1: float = (p as Node3D).global_position.y
		_hold(d, "jump", false)
		t.ok(y1 > y0 + 0.3, "[%s] jump: %s jumps (+%.2f m)" % [nm, _dn(d), y1 - y0])
		await t.wait_until(func() -> bool: return bool(p.on_ground), 120)
		# goo bomb
		p.bombs = maxi(int(p.bombs), 3)
		var g0 := int(p.bombs)
		await _tap(t, d, "bomb")
		await t.wait_phys(4)
		t.ok(int(p.bombs) < g0, "[%s] bomb: %s throws goo (%d -> %d)" % [nm, _dn(d), g0, int(p.bombs)])
		await t.wait_phys(20)
	# ride: P1 and the keyboard player board a slop tank and hop out
	for i in ps.size():
		var d2: int = devs[i]
		if i != 0 and d2 != KB:
			continue
		var p2 = ps[i]
		var v = main.spawn_vehicle("slop_tank", (p2 as Node3D).global_position + Vector3(1.2, 0.5, 0))
		await t.wait_phys(20)
		(p2 as Node3D).global_position = (v as Node3D).global_position + Vector3(0, 0.3, 0)
		await t.wait_phys(4)
		await _tap(t, d2, "act")
		var rode: bool = await t.wait_until(func() -> bool: return p2.in_vehicle != null, 30)
		t.ok(rode, "[%s] ride: %s △/I boards" % [nm, _dn(d2)])
		await t.wait_phys(30)
		await _tap(t, d2, "act")
		var off: bool = await t.wait_until(func() -> bool: return p2.in_vehicle == null, 30)
		t.ok(off, "[%s] ride: %s △/I hops out" % [nm, _dn(d2)])
		if is_instance_valid(v):
			v.queue_free()
		await t.wait_phys(10)
	# initials: one player (keyboard), then the whole group on their own devices
	var fin := []
	var cb := func(k, r): fin.append([k, r])
	shell.cards.finished.disconnect(shell._on_card_done)
	shell.cards.finished.connect(cb)
	var kd: int = devs[devs.size() - 1]
	shell.cards.name_entry(devs.size() - 1, kd, 12345)
	await t.wait_phys(4)
	var l0 = shell.cards.data["letters"][0]
	await _tap(t, kd, "up")
	t.ok(shell.cards.data["letters"][0] != l0, "[%s] initials: %s ▲ changes the letter" % [nm, _dn(kd)])
	for k in 3:
		await _tap(t, kd, "ok")
	t.ok(not fin.is_empty() and fin[0][0] == "name", "[%s] initials: %s enters 3 letters (%s)" % [nm, _dn(kd), str(fin)])
	fin.clear()
	var gp: Array = []
	for i in ps.size():
		gp.append({"slot": i, "device": devs[i], "hero": ""})
	shell.cards.group_name(gp, 3)
	await t.wait_phys(4)
	for k in 3:
		for d3 in devs:
			_hold(d3, "ok", true)
		await t.wait_phys(3)
		for d3 in devs:
			_hold(d3, "ok", false)
		await t.wait_phys(3)
	t.ok(not fin.is_empty() and fin[0][0] == "group", "[%s] initials: the group enters names on their own devices (%s)" % [nm, str(fin)])
	fin.clear()
	# unplugged during initials: single falls back to the keyboard, the group skips them
	if devs[0] != KB:
		shell.pads.sim_connected.erase(devs[0])
		shell.cards.name_entry(0, devs[0], 777)
		await t.wait_phys(4)
		for k in 3:
			await _tap(t, KB, "ok")
		t.ok(not fin.is_empty() and fin[0][0] == "name", "[%s] initials: P1's pad unplugged -> the keyboard finishes the name" % nm)
		fin.clear()
		shell.cards.group_name(gp, 3)
		await t.wait_phys(4)
		for k in 3:
			for d4 in devs:
				if d4 != devs[0]:
					_hold(d4, "ok", true)
			await t.wait_phys(3)
			for d4 in devs:
				_hold(d4, "ok", false)
			await t.wait_phys(3)
		t.ok(not fin.is_empty() and fin[0][0] == "group", "[%s] initials: an unplugged pad doesn't hold the group" % nm)
		fin.clear()
		shell.pads.sim_connected.append(devs[0])
	shell.cards.finished.disconnect(cb)
	shell.cards.finished.connect(shell._on_card_done)
	shell.cards.hide_card()


static func _bullets_of(main: Node, p: Node) -> int:
	var n := 0
	var bl = main.get("bullets")
	if bl == null:
		return 0
	for b in bl.b:
		if b.get("shooter") == p:
			n += 1
	return n


## Unplug pads mid-run: the run goes on, the keyboard steers pause, CONTINUE never waits on a
## missing pad, and a pad that comes back under a NEW id takes over its hero.
static func _unplug(t, main: Node, shell, ps: Array, devs: Array, nm: String) -> void:
	var pads_used: Array = devs.filter(func(d): return d >= 0)
	if pads_used.is_empty():
		return
	var gone: int = pads_used[0]
	var gslot: int = devs.find(gone)
	shell.pads.sim_connected.erase(gone)
	await t.wait_phys(120)
	t.ok(str(main.state) == "playing" and shell.state == "run", "[%s] unplug: %s out mid-run, the run goes on" % [nm, _dn(gone)])
	# pause while a pad is gone: the keyboard can always steer the menu
	await _tap(t, devs[devs.size() - 1] if devs[devs.size() - 1] != gone else KB, "pause")
	await t.wait_until(func() -> bool: return shell.state == "paused", 30)
	await _tap(t, KB, "esc")
	var res: bool = await t.wait_until(func() -> bool: return shell.state == "run" and not main.get_tree().paused, 30)
	t.ok(res, "[%s] unplug: the keyboard closes the pause menu" % nm)
	# every party pad unplugged during CONTINUE?: the keyboard (anyone) may continue
	var saved: Array = shell.pads.sim_connected.duplicate()
	shell.pads.sim_connected = []
	await t.wait_until(func() -> bool: return str(main.state) == "playing", 300)
	main.state = "continue"
	main.emit_signal("all_out")
	await t.wait_phys(10)
	await _tap(t, KB, "ok")
	var cont: bool = await t.wait_until(func() -> bool: return str(main.state) == "playing", 60)
	t.ok(cont, "[%s] unplug: no party pad left -> the keyboard still answers CONTINUE?" % nm)
	shell.pads.sim_connected = saved
	# replug under a new id (Godot may hand out the next free id): it takes over the hero
	var nid := 7
	shell.pads.sim_connected.append(nid)
	var took: int = shell.on_joy(nid, true)
	var p = ps[gslot]
	t.ok(took == gslot and int(p.device) == nid, "[%s] replug: pad %d (new id) takes over P%d (slot %d, device %d)" % [nm, nid, gslot + 1, took, int(p.device)])
	var x0: float = (p as Node3D).global_position.x
	_btn(nid, JOY_BUTTON_DPAD_RIGHT, true)
	await t.wait_phys(24)
	_btn(nid, JOY_BUTTON_DPAD_RIGHT, false)
	t.ok((p as Node3D).global_position.x > x0 + 0.8, "[%s] replug: the new pad walks P%d" % [nm, gslot + 1])
	for b in BTNS:
		_btn(nid, b, false)
	shell.pads.sim_connected.erase(nid)


## The Lab and the run summary on the keyboard alone.
static func _lab_and_summary(t, shell) -> void:
	_release_all()
	shell.pads.sim_connected = []
	shell.show_title()
	await t.wait_until(func() -> bool: return shell._intro > 0.9, 600)
	var rows: Array = shell.menu()
	var li := -1
	for i in rows.size():
		if str(rows[i][0]) == "lab":
			li = i
	if li >= 0 and shell.lab != null:
		while shell.sel != li:
			await _tap(t, KB, "down")
		await _tap(t, KB, "ok")
		var opened: bool = await t.wait_until(func() -> bool: return shell.state == "lab" and shell.lab.visible, 60)
		t.ok(opened, "lab: keyboard Enter opens THE SLOP LAB")
		await t.wait_phys(20)
		await _tap(t, KB, "right")
		await _tap(t, KB, "esc")
		var back: bool = await t.wait_until(func() -> bool: return shell.state == "title", 60)
		t.ok(back, "lab: keyboard Esc leaves the Lab")
	if shell.rs != null:
		var fin := []
		var cb := func(k, r): fin.append(k)
		shell.rs.finished.connect(cb)
		shell._set_state("summary")   # JARS EARNED shows in the flow's "summary" state (no title menu reading ✕)
		shell.rs.show_summary({"jars": 3, "lines": []}, [KB])
		for i in 30:
			await _tap(t, KB, "ok")
			if not fin.is_empty():
				break
			await t.wait_phys(10)
		t.ok(not fin.is_empty(), "summary: keyboard Enter steps through JARS EARNED")
		shell.rs.finished.disconnect(cb)
		shell.rs.visible = false
	shell.show_title()


## BsInput reads for the checks above (the move vector of a device this frame).
class BsInputRead:
	static func mv(d: int) -> Vector2:
		var r: Dictionary = load("res://scripts/bs_input.gd").read(d)
		return r.get("move", Vector2.ZERO)
