extends CanvasLayer
## BIOSLOP shell flow (SHELL): the title screen plus the state machine that runs
## title -> lobby -> bs_main.start_run -> cards -> results -> title.
## CORE creates it once in bs_main._ready (main.shell) and it lives for the whole scene.
## Only ONE flow lives per bs_main (group "bs_flow"): a second instance hands over to the
## first (which re-shows its title) and frees itself.
## Under CORE's test harness (main has meta "bs_test") it stays hidden until a run starts.
## Mission numbers follow CORE: 1..6 (0 = the sandbox test zone).
## It listens to bs_main's signals (mission_started, mission_cleared, all_out, run_finished)
## and calls back next_mission(), continue_run(), restart_mission(), quit_to_bioslop_title(),
## quit_to_goober() (each guarded with has_method). See the "## Status" notes in BIOSLOP.md.
## States: title | select | scores | lab | friends | lobby | picker | run | draft | paused | results | summary
## Replayability wiring (all guarded by ResourceLoader.exists, see BIOSLOP.md "Replayability"):
##   lobby -> [META mutator picker] -> main.reset_mods() -> Meta.begin_run -> main.start_run
##   -> (first mission_begun) UPGRADES "start" draft -> play -> MISSION COMPLETE (+ GROTTO friends line)
##   -> "clear" draft -> next_mission ... M6 -> (TRUE FINALE: "...WAIT. SOMETHING'S COOKING." -> M7)
##   -> ending / game over / pause quit -> Meta.end_run -> JARS EARNED -> leaderboards -> title.
##   Only runs the flow started itself (`run_live`) get drafts and JARS EARNED; harness runs don't.
## Tests: `pads.press(device, key, frames)` fakes menu input (device -1 = keyboard).

signal state_changed(state: String)

const UI := preload("res://scripts/ui_kit.gd")
const SAVE := preload("res://scripts/bs_save.gd")
const LOBBY := preload("res://scripts/bs_lobby.gd")
const CARDS := preload("res://scripts/bs_cards.gd")
const PAUSE := preload("res://scripts/bs_pause.gd")
# WRITING NEEDED (user): the line under the BIOSLOP logo. Blank = no tagline.
const TAGLINE := "4-PLAYER RUN-AND-GUN SLOP MAYHEM!"
## Every title row; rows whose screen isn't in the project yet are left out (see menu()).
const MENU_ALL := [["start", "Start Bioslop"], ["slopbros", "Super Slop Bros (8P Melee!)"], ["brawl", "Pillow Brawl"], ["lab", "The Slop Lab"], ["select", "Mission Select"], ["friends", "Friends"], ["scores", "High Scores"], ["goober", "Back to Goober Lagoon"]]
const SLOP_BROS_SCENE := "res://scenes/slop_bros.tscn"
const META_PATH := "res://scripts/bs_meta.gd"
const LAB_PATH := "res://scripts/bs_lab.gd"
const RS_PATH := "res://scripts/bs_run_summary.gd"
const AWARDS_PATH := "res://scripts/bs_awards.gd"   # AWARDS: per-player stats + the trophy podium
const DRAFT_PATH := "res://scripts/bs_draft.gd"
const SNACKS_PATH := "res://scripts/bs_snacks.gd"
const GROTTO_PATH := "res://scripts/bs_grotto.gd"
const GALLERY_PATH := "res://scripts/bs_grotto_gallery.gd"
const SLIME := Color("9bff3a")
const SLIME_MID := Color("4fc21f")
const SLIME_DK := Color("16480e")
const LOGO := "BIOSLOP"
## where each letter's drips hang (0..1 across the glyph, where the glyph has ink at its foot)
const DRIPS := [[0.28, 0.72], [0.5], [0.5], [0.42], [0.22, 0.8], [0.38, 0.66], [0.2]]

var main: Node = null
var pads
var state := ""
var sel := 0
var sel_mission := 0
var screen: Control
var lobby: Control
var cards: Control
var pause: Control
var party: Array = []
var difficulty := "easy"
var start_idx := 0
var brawl_lobby := false      # ARENA: this lobby is for PILLOW BRAWL (bs_brawl.gd), not the campaign
var mission_idx := 0
var _t := 0.0
var _intro := 0.0
var _queue: Array = []        # pending name entries [{slot, device, score}]
var _rank := -1
var _snap: Array = []         # scores captured when a run ends [{slot, device, score}]
var _run_entry := {}          # a finished run waiting for its group initials
var _run_rank := -1
var _own := {}                # fallback audio objects when bs_main has none
var _card_for := -99          # mission whose start card is already up (hud.mission_card)
var _token: Node = null
## the run's death count (bs_main.total_deaths / player.deaths win when CORE has them)
var deaths := 0
var slot_deaths := {}
var run_time := 0.0
var run_from := 1             # the mission this run started at (best runs need 1)
var scores_page := 0          # title High Scores: 0 best runs, 1 top scores
var lab: Control = null       # THE SLOP LAB (META)
var rs: Control = null        # JARS EARNED + mutator picker (META)
var gallery: Node = null      # FRIENDS gallery (GROTTO), made on demand (it frees itself)
var draft: Node = null        # the open POWER SNACKS draft (UPGRADES), else null
var run_live := false         # a run this flow started (lobby) is going: drafts + JARS EARNED apply
var _pending_draft := ""      # "start": open the run-start draft on the first mission_begun
var _after_summary := Callable()
var _awards_busy := false      # AWARDS: the podium is up / end_run is carrying on after it
var awards_pod: Control = null  # AWARDS: the open podium (tests read it)
var _cheer_t := 0.0
var draft_cheered := false    # tests: the heroes cheered during a draft reveal
var _dupe := false


func _init() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var m0 := get_tree().get_first_node_in_group("bs_main") if main == null else main
	for f in get_tree().get_nodes_in_group("bs_flow"):
		if f != self and is_instance_valid(f) and not f.is_queued_for_deletion():
			_dupe = true
			f.show_title()
			if m0 != null:
				m0.set("shell", f.make_token())
			queue_free()
			return
	add_to_group("bs_flow")
	pads = PAUSE.Pads.new()
	screen = Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.draw.connect(_draw_screen)
	add_child(screen)
	lobby = LOBBY.new()
	lobby.pads = pads
	lobby.flow = self
	add_child(lobby)
	lobby.done.connect(_on_lobby_done)
	lobby.back.connect(_on_lobby_back)
	cards = CARDS.new()
	cards.pads = pads
	cards.flow = self
	add_child(cards)
	cards.finished.connect(_on_card_done)
	pause = PAUSE.new()
	pause.pads = pads
	add_child(pause)
	pause.chosen.connect(_on_pause_chosen)
	if ResourceLoader.exists(LAB_PATH):
		lab = load(LAB_PATH).new()
		lab.pads = pads
		lab.flow = self
		add_child(lab)
		lab.closed.connect(_on_lab_closed)
	if ResourceLoader.exists(RS_PATH):
		rs = load(RS_PATH).new()
		rs.pads = pads
		rs.flow = self
		add_child(rs)
		rs.finished.connect(_on_rs_finished)
	if main == null:
		var m := get_tree().get_first_node_in_group("bs_main")
		if m != null and m != self:
			setup(m)
	if state == "":
		_first_screen()


func _first_screen() -> void:
	if main != null and main.has_meta("bs_test"):
		screen.visible = false
		_set_state("idle")
		return
	show_title()


## Hook bs_main's signals. Safe to call more than once.
func setup(m: Node) -> void:
	if _dupe:
		var f := get_tree().get_first_node_in_group("bs_flow") if is_inside_tree() else null
		if f != null and m != null:
			m.set("shell", f.make_token())
		return
	main = m
	if main == null:
		return
	for pair in [["mission_started", _on_mission_started], ["mission_begun", _on_mission_begun], ["mission_cleared", _on_mission_cleared], ["all_out", _on_all_out], ["run_finished", _on_run_finished], ["player_down", _on_player_down]]:
		var sig: String = pair[0]
		var cb: Callable = pair[1]
		if main.has_signal(sig) and not main.is_connected(sig, cb):
			main.connect(sig, cb)
	if not Input.joy_connection_changed.is_connected(on_joy):
		Input.joy_connection_changed.connect(on_joy)
	if is_node_ready() and state == "":
		_first_screen()


## A pad plugged (back) in mid-run under a NEW id while a party pad is missing: hand that
## player's slot to it, so an unplug/replug never leaves a hero without a controller.
## Returns the slot it took over, or -1.
func on_joy(dev: int, connected: bool) -> int:
	if not connected or main == null or not is_instance_valid(main) or not (main.get("party") is Array):
		return -1
	var pty: Array = main.get("party")
	for e in pty:
		if int(e.get("device", -99)) == dev:
			return -1   # its own player is back
	for e in pty:
		var od := int(e.get("device", -99))
		if od >= 0 and od < 100 and od != dev and not pads.connected(od):
			e["device"] = dev
			for p in (main.get("players") if main.get("players") is Array else []):
				if is_instance_valid(p) and int(p.get("slot")) == int(e.get("slot", -1)):
					p.set("device", dev)
			return int(e.get("slot", -1))
	return -1


## A throwaway child of main that main may free (its _close_shell) without touching the flow.
func make_token() -> Node:
	if _token == null or not is_instance_valid(_token) or _token.is_queued_for_deletion():
		_token = Node.new()
		_token.name = "ShellToken"
		if main != null and is_instance_valid(main):
			main.add_child(_token)
	return _token


func _set_state(s: String) -> void:
	state = s
	state_changed.emit(s)


func _hud() -> Node:
	if main == null or not is_instance_valid(main):
		return null
	var h = main.get("hud")
	return h if h is Node and is_instance_valid(h) else null


# ------------------------------------------------------------------ audio (all guarded)

func _audio(key: String, path: String) -> Object:
	if main != null and is_instance_valid(main):
		var o = main.get(key)
		if o is Object and is_instance_valid(o):
			return o
	if _own.has(key):
		return _own[key]
	var obj: Object = null
	if ResourceLoader.exists(path):
		var s = load(path)
		if s != null and s.can_instantiate():
			obj = s.new()
			if obj is Node:
				add_child(obj)
	_own[key] = obj
	return obj


func sfx(id: String) -> void:
	var o := _audio("sfx", "res://scripts/bs_sfx.gd")
	if o != null and o.has_method("play"):
		o.play(id)


func announce(id: String) -> void:
	var o := _audio("announcer", "res://scripts/bs_announcer.gd")
	if o != null and o.has_method("say"):
		o.say(id)


func music(theme: String) -> void:
	var o := _audio("music", "res://scripts/bs_music.gd")
	if o != null and o.has_method("play"):
		o.play(theme)


# ------------------------------------------------------------------ screens

func show_title() -> void:
	get_tree().paused = false
	if main != null and is_instance_valid(main) and "paused" in main:
		main.paused = false
	lobby.close()
	cards.hide_card()
	pause.close()
	if lab != null and lab.visible and lab.has_method("close"):
		lab.close()
	if rs != null:
		rs.visible = false
	var h := _hud()
	if h != null:
		h.visible = false
		if h.has_method("reset"):
			h.reset()
	screen.visible = true
	_intro = 0.0
	sel = 0
	_set_state("title")
	music("title")


func _open_lobby(idx: int) -> void:
	start_idx = idx
	brawl_lobby = false
	screen.visible = false
	lobby.open()
	_set_state("lobby")
	music("lobby")


func _on_lobby_back() -> void:
	lobby.close()
	screen.visible = true
	_set_state("title")


func _on_lobby_done(p: Array, diff: String) -> void:
	party = p
	difficulty = diff
	lobby.close()
	if brawl_lobby:   # ARENA: PILLOW BRAWL runs its own rounds (its setup screen: mode, arena, + BOTS)
		brawl_lobby = false
		screen.visible = false
		_new_run(0)
		run_live = false
		_set_state("run")
		if ResourceLoader.exists(DARES_PATH):
			load(DARES_PATH).reset(main)   # QA5 S-2: no campaign dare follows into the brawl
		load("res://scripts/bs_brawl.gd").start(main, p, 0, true)
		return
	var meta = _meta()
	if meta != null and rs != null and bool(meta.picker_needed()):
		screen.visible = true   # swamp backdrop behind the picker
		_set_state("picker")
		rs.show_picker(_devices_of(party))
		return
	_begin_run(null)


## The run starts for real: mods reset, META's run (feats, mutators, TRUE FINALE gate), then CORE.
## UPGRADES' "start" draft opens when the first mission is built (mission_begun).
func _begin_run(cfg) -> void:
	screen.visible = false
	_set_state("run")
	_new_run(start_idx)
	run_live = true
	if main == null or not is_instance_valid(main):
		return
	snacks_reset()
	if main.has_method("reset_mods"):
		main.reset_mods()
	var meta = _meta()
	if meta != null:
		meta.begin_run(main, cfg)
	if ResourceLoader.exists(AWARDS_PATH):
		load(AWARDS_PATH).begin(main, party)
	_pending_draft = "start" if ResourceLoader.exists(DRAFT_PATH) else ""
	if ResourceLoader.exists(DARES_PATH):
		load(DARES_PATH).reset(main)   # DARES: a fresh run forgets the last run's dares
	if main.has_method("start_run"):
		main.start_run(party, difficulty, start_idx)


func _meta():
	return load(META_PATH) if ResourceLoader.exists(META_PATH) else null


func snacks_reset() -> void:
	if main != null and is_instance_valid(main) and ResourceLoader.exists(SNACKS_PATH):
		load(SNACKS_PATH).reset(main)


func _devices_of(p: Array) -> Array:
	var out: Array = []
	for e in p:
		out.append(int(e.get("device", -1)))
	if out.is_empty():
		out.append(-1)
	return out


## The last mission of this run (CORE's main.last_mission: 7 on TRUE FINALE runs, set by Meta.begin_run).
func last_mission() -> int:
	if main != null and is_instance_valid(main) and main.get("last_mission") != null:
		return int(main.get("last_mission"))
	return SAVE.last_id()   # the last chapter id (6)


func _on_rs_finished(kind: String, result: Variant) -> void:
	match kind:
		"picker":
			if state != "picker":
				return
			if result == null:   # ○ on the picker: back to the lobby
				screen.visible = false
				lobby.open()
				_set_state("lobby")
			else:
				_begin_run(result)
		"summary":
			var cb := _after_summary
			_after_summary = Callable()
			if cb.is_valid():
				cb.call()
			elif state == "summary":
				show_title()


## Every way a run ends comes through here ONCE: META's tally (Meta.end_run) + the JARS EARNED
## screen, the run's snacks cleared, then `then` (leaderboards / title / Goober).
## quit_world: tear the level down first (pause quits), so JARS EARNED sits on the swamp backdrop.
func end_run(then: Callable, quit_world := false) -> void:
	if awards_pod != null and is_instance_valid(awards_pod) and not bool(awards_pod.get("closed")):
		return   # AWARDS podium up: its ✕ carries on
	if run_live and _awards_open(then, quit_world):
		return
	var devs := _party_devices()
	var meta = _meta()
	var live := run_live
	run_live = false
	_run_serial += 1
	_pending_draft = ""
	_close_run_overlays()
	var res := {}
	if live and meta != null and main != null and is_instance_valid(main):
		res = meta.end_run(main)
	snacks_reset()
	if quit_world:
		if main != null and is_instance_valid(main) and main.has_method("quit_to_bioslop_title"):
			main.quit_to_bioslop_title()
		var h := _hud()
		if h != null:
			h.visible = false
		screen.visible = true
	if not live or rs == null or meta == null:
		then.call()
		return
	cards.hide_card()
	_set_state("summary")
	_after_summary = then
	rs.show_summary(res, devs)


## UPGRADES' POWER SNACKS draft ("start" | "clear"), then `then`. The draft freezes the world itself.
func open_draft(kind: String, then: Callable = Callable()) -> void:
	if not ResourceLoader.exists(DRAFT_PATH) or main == null or not is_instance_valid(main):
		if then.is_valid():
			then.call()
		return
	var prev := state
	_set_state("draft")
	var d = load(DRAFT_PATH).new()
	main.add_child(d)
	draft = d
	var mo := _audio("music", "res://scripts/bs_music.gd")
	var roomed: bool = mo != null and mo.has_method("room") and mo.has_method("room_end")
	if roomed:
		mo.room("draft")   # the PICK A SNACK! jingle, then the level theme resumes where it was
	d.open(main, kind, {"pads": pads})
	await d.done
	if roomed and is_instance_valid(mo):
		mo.room_end()
	draft = null
	if state == "draft":
		_set_state(prev if prev in ["run", "results"] else "run")
	if then.is_valid():
		then.call()


## Waits while the MISSION START banner or the pause menu is up (QA5 S-1: the draft / dare
## must never open under or over the pause menu). Returns false if a run ended meanwhile.
func _wait_overlays_clear() -> bool:
	var live_id := _run_serial
	while live_id == _run_serial:   # (a pause can last as long as it likes; end_run stops the wait)
		var banner: bool = cards != null and is_instance_valid(cards) and cards.visible and str(cards.kind) == "mission_start"
		var paused: bool = pause != null and is_instance_valid(pause) and pause.visible
		if not banner and not paused:
			break
		await get_tree().process_frame
	return live_id == _run_serial


func _on_mission_begun(_idx: int = 0) -> void:
	# the MISSION START banner (and any pause menu) clears first: the snack draft / dare card never open over it (QA)
	if not await _wait_overlays_clear():
		return
	if _pending_draft != "" and run_live:
		var k := _pending_draft
		_pending_draft = ""
		var sid := _run_serial
		open_draft(k, func() -> void:
			if run_live and sid == _run_serial:
				offer_dare())   # DARES: the dare card right after the snack draft (not if the run ended under it)
	elif run_live:
		offer_dare()


var _run_serial := 0   # bumped when a run ends: stale waits for the draft / dare give up


## Quit / game over / ending: close an open snack draft or dare card (they'd otherwise sit
## over JARS EARNED and the title) and drop the live dare tracker (QA5 S-1 / S-2).
func _close_run_overlays() -> void:
	if draft != null and is_instance_valid(draft) and draft.has_method("_close"):
		draft._close()
	if dare_card != null and is_instance_valid(dare_card) and dare_card.has_method("_close"):
		dare_card.set("accepted", false)
		dare_card._close()
	if main != null and is_instance_valid(main) and ResourceLoader.exists(DARES_PATH):
		load(DARES_PATH).reset(main)


## DARES: one optional dare card per mission (bs_dares.gd votes, tracks and pays it).
const DARES_PATH := "res://scripts/bs_dares.gd"
var dare_card = null   # the open dare card (tests: dare_card.vote(device, 0 accept / 1 skip))
func offer_dare() -> void:
	if not ResourceLoader.exists(DARES_PATH) or main == null or not is_instance_valid(main):
		return
	if main.has_meta("bs_test") and not main.has_meta("bs_dares_test"):
		return   # other suites' scripted runs don't stop for a vote (bs_steps_dares opts in)
	if not await _wait_overlays_clear():
		return
	var card = load(DARES_PATH).offer(main, {"pads": pads})
	if card == null:
		return
	dare_card = card
	var prev := state
	_set_state("draft")
	await card.done
	dare_card = null
	if state == "draft":
		_set_state(prev if prev in ["run", "results"] else "run")


func _on_lab_closed() -> void:
	screen.visible = true
	_intro = 1.0
	_set_state("title")
	music("title")


func _on_friends_closed() -> void:
	gallery = null
	screen.visible = true
	_intro = 1.0
	_set_state("title")


## The title rows that exist in this build (Lab / Friends only when their screens are in).
func menu() -> Array:
	var out: Array = []
	for row in MENU_ALL:
		match str(row[0]):
			"slopbros":
				if not ResourceLoader.exists(SLOP_BROS_SCENE):
					continue
			"lab":
				if lab == null:
					continue
			"friends":
				if not ResourceLoader.exists(GALLERY_PATH):
					continue
		out.append(row)
	return out


func open_slop_bros() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	sfx("ui_ok")
	if main != null and is_instance_valid(main) and main.get("music") != null and main.music.has_method("stop"):
		main.music.stop()
	get_tree().change_scene_to_file(SLOP_BROS_SCENE)


func back_to_goober() -> void:
	get_tree().paused = false
	sfx("ui_back")
	if main != null and is_instance_valid(main) and main.has_method("quit_to_goober"):
		main.quit_to_goober()
	else:
		get_tree().change_scene_to_file("res://scenes/main.tscn")


## CORE (QA5): who may open / steer the pause menu: in PILLOW BRAWL the brawl's own humans,
## else the party; either way through main.menu_devices, so with their pads unplugged any
## present pad or the keyboard can still pause.
func _pause_devices() -> Array:
	var br = get_tree().get_first_node_in_group("bs_brawl")
	if br != null and is_instance_valid(br) and br.has_method("_devs"):
		return br._devs()
	var devs := _party_devices()
	if main != null and is_instance_valid(main) and main.has_method("menu_devices"):
		return main.menu_devices(devs)
	return devs


func _party_devices() -> Array:
	var out: Array = []
	var src: Array = party
	if main != null and is_instance_valid(main) and main.get("party") is Array and not (main.get("party") as Array).is_empty():
		src = main.get("party")
	for e in src:
		out.append(int(e.get("device", -1)))
	if out.is_empty():
		out.append(-1)
	return out


func _process(delta: float) -> void:
	_t += delta
	_intro += delta
	pads.poll(delta)
	if state in ["run", "results"] and not get_tree().paused and not (main != null and main.get("paused") == true):
		run_time += delta / maxf(Engine.time_scale, 0.01)
	if state == "draft":
		_draft_cheer(delta)
	match state:
		"title":
			_title_input()
		"select":
			_select_input()
		"scores":
			if pads.any_p("left") != -99 or pads.any_p("right") != -99:
				scores_page = 1 - scores_page
				sfx("ui_move")
			elif pads.any_p("ok") != -99 or pads.any_p("back") != -99:
				sfx("ui_back")
				_set_state("title")
		"run":
			if not cards.visible or cards.kind == "mission_start":
				var d: int = pads.any_p("pause", _pause_devices())
				if d != -99:
					_open_pause(d)
	if screen.visible:
		screen.queue_redraw()


func _title_input() -> void:
	if _intro < 0.5:
		return
	var rows := menu()
	var n := rows.size()
	sel = clampi(sel, 0, n - 1)
	if pads.any_p("up") != -99:
		sel = (sel - 1 + n) % n
		sfx("ui_move")
	elif pads.any_p("down") != -99:
		sel = (sel + 1) % n
		sfx("ui_move")
	elif pads.any_p("ok") != -99:
		_activate_title_row(str(rows[sel][0]))


func _activate_title_row(id: String) -> void:
	sfx("ui_ok")
	match id:
		"start":
			_open_lobby(1)
		"slopbros":
			open_slop_bros()
		"brawl":
			_open_lobby(0)
			brawl_lobby = true
		"lab":
			screen.visible = false
			lab.open()
			_set_state("lab")
			music("lab")
		"friends":
			gallery = load(GALLERY_PATH).new()
			add_child(gallery)
			gallery.closed.connect(_on_friends_closed)
			screen.visible = false
			_set_state("friends")
		"select":
			sel_mission = clampi(SAVE.unlocked() - 1, 0, SAVE.count() - 1)
			_set_state("select")
		"scores":
			scores_page = 0
			_set_state("scores")
		"goober":
			back_to_goober()


func _input(event: InputEvent) -> void:
	if screen == null or not screen.visible or _intro < 0.5:
		return
	if state == "title":
		var rows := menu()
		if rows.is_empty():
			return
		var vs := screen.size
		var step := 70.0 if rows.size() <= 4 else (56.0 if rows.size() <= 5 else (50.0 if rows.size() <= 7 else 44.0))
		var y0 := 600.0 if rows.size() <= 4 else (548.0 if rows.size() <= 5 else (522.0 if rows.size() <= 7 else 510.0))
		if event is InputEventMouseMotion:
			var mp: Vector2 = (event as InputEventMouseMotion).position
			for i in rows.size():
				var ry := y0 + i * step
				if Rect2(vs.x * 0.5 - 380.0, ry - step * 0.75, 760.0, step).has_point(mp):
					if sel != i:
						sel = i
						sfx("ui_move")
					break
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = (event as InputEventMouseButton).position
			for i in rows.size():
				var ry := y0 + i * step
				if Rect2(vs.x * 0.5 - 380.0, ry - step * 0.75, 760.0, step).has_point(mp):
					sel = i
					_activate_title_row(str(rows[sel][0]))
					get_viewport().set_input_as_handled()
					break
	elif state == "select":
		var vs := screen.size
		var un := SAVE.unlocked()
		if event is InputEventMouseMotion:
			var mp: Vector2 = (event as InputEventMouseMotion).position
			for i in un:
				var ry := 410.0 + i * 70.0
				if Rect2(vs.x * 0.5 - 400.0, ry - 50.0, 800.0, 64.0).has_point(mp):
					if sel_mission != i:
						sel_mission = i
						sfx("ui_move")
					break
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mp: Vector2 = (event as InputEventMouseButton).position
			for i in un:
				var ry := 410.0 + i * 70.0
				if Rect2(vs.x * 0.5 - 400.0, ry - 50.0, 800.0, 64.0).has_point(mp):
					sel_mission = i
					sfx("ui_ok")
					_open_lobby(SAVE.id_at(sel_mission + 1))
					get_viewport().set_input_as_handled()
					break


func _select_input() -> void:
	var un := SAVE.unlocked()
	if pads.any_p("up") != -99:
		sel_mission = (sel_mission - 1 + un) % un
		sfx("ui_move")
	elif pads.any_p("down") != -99:
		sel_mission = (sel_mission + 1) % un
		sfx("ui_move")
	elif pads.any_p("back") != -99:
		sfx("ui_back")
		_set_state("title")
	elif pads.any_p("ok") != -99:
		sfx("ui_ok")
		_open_lobby(SAVE.id_at(sel_mission + 1))   # select rows are chapter POSITIONS; lobby takes the id


# ------------------------------------------------------------------ pause

func _open_pause(device: int) -> void:
	var slot := 0
	for e in (main.get("party") if main != null and main.get("party") is Array else party):
		if int(e.get("device", -99)) == device:
			slot = int(e.get("slot", 0))
	get_tree().paused = true
	if main != null and "paused" in main:
		main.paused = true
	pause.snack_lines = PAUSE.owned_snacks(main)
	var pdevs := _pause_devices()
	if not pdevs.has(-1):
		pdevs.append(-1)   # the keyboard can always steer the pause menu (a pad may be unplugged)
	pause.open(device, slot, pdevs)
	pads.eat(device, "back")   # keyboard Esc is both pause and back: don't resume on the same press
	for d2 in pads.cur.keys():   # CORE (QA5 P-1): a 2nd pause on the same frame doesn't close it again
		pads.eat(int(d2), "pause")
		pads.eat(int(d2), "back")
	sfx("ui_ok")
	_set_state("paused")


func _on_pause_chosen(id: String) -> void:
	pause.close()
	get_tree().paused = false
	if main != null and "paused" in main:
		main.paused = false
	match id:
		"resume":
			_set_state("run")
		"restart":
			cards.hide_card()
			_set_state("run")
			var br = get_tree().get_first_node_in_group("bs_brawl")
			if br != null and is_instance_valid(br) and br.has_method("choose"):
				# CORE (QA5 S-3): in PILLOW BRAWL "restart" replays the round in place (the setup
				# screen just resumes); never reload the stale campaign mission with no heroes
				if str(br.get("state")) in ["intro", "play", "over"]:
					br.choose("again")
			elif main.has_method("restart_mission"):
				main.restart_mission()
			elif main.has_method("start_run"):
				main.start_run(main.get("party") if main.get("party") is Array else party, str(main.get("difficulty")), int(main.get("mission_idx")))
		"title":
			end_run(show_title, true)
		"goober":
			end_run(back_to_goober, true)


# ------------------------------------------------------------------ run signals

## bs_hud.mission_card forwards here (CORE calls it before the build steps run).
func show_mission_card(idx: int, title: String, sub: String) -> void:
	if state in ["", "idle", "title", "lobby", "select", "scores"]:
		_new_run(idx)   # a run someone else started (tests): no drafts / JARS EARNED for it
		run_live = false
		_pending_draft = ""
	mission_idx = idx
	SAVE.unlock(idx)
	lobby.close()
	screen.visible = false
	if state != "paused":
		_set_state("run")
	if title == "" and idx >= 1 and idx <= SAVE.MISSION_NAMES.size():   # names by ID
		title = SAVE.MISSION_NAMES[idx - 1][0]
		sub = SAVE.MISSION_NAMES[idx - 1][1]
	if idx == 0 and (title == "PILLOW BRAWL" or (main != null and main.has_meta("brawl_arena"))):
		cards.hide_card()   # PILLOW BRAWL draws its own mode/arena intro banner (never show TEST ZONE START!)
		return
	_card_for = idx
	cards.mission_start(idx, title, sub)


func _on_player_down(p = null) -> void:
	deaths += 1
	if p is Node and is_instance_valid(p) and p.get("slot") != null:
		var sl := int(p.get("slot"))
		slot_deaths[sl] = int(slot_deaths.get(sl, 0)) + 1


## The squad's deaths this run (CORE's count when it keeps one).
func total_deaths() -> int:
	if main != null and is_instance_valid(main) and main.get("total_deaths") != null:
		return int(main.get("total_deaths"))
	return deaths


func player_deaths(p: Node) -> int:
	if p.get("deaths") != null:
		return int(p.get("deaths"))
	return int(slot_deaths.get(int(p.get("slot")), 0))


func _new_run(idx: int) -> void:
	deaths = 0
	slot_deaths.clear()
	run_time = 0.0
	run_from = idx


func _on_mission_started(idx: int = 0) -> void:
	if main != null and bool(main.get("brawl")):   # ARENA: PILLOW BRAWL shows its own intro
		mission_idx = idx
		if state != "paused":
			_set_state("run")
		return
	if _card_for == idx:
		_card_for = -99
		mission_idx = idx
		if state != "paused":
			_set_state("run")
		return
	var title := ""
	var sub := ""
	var ms = main.get("mission") if main != null else null
	if ms != null and is_instance_valid(ms):
		title = str(ms.get("title")) if ms.get("title") != null else ""
		sub = str(ms.get("subtitle")) if ms.get("subtitle") != null else ""
	show_mission_card(idx, title, sub)
	_card_for = -99


func _rows(stats: Dictionary) -> Array:
	var rows: Array = []
	var per: Dictionary = stats.get("slots", {}) if stats.get("slots", {}) is Dictionary else {}
	var roster := {}
	for h in LOBBY.load_roster():
		roster[str(h.get("id", ""))] = h
	for p in (main.get("players") if main.get("players") is Array else []):
		if p == null or not is_instance_valid(p):
			continue
		var slot := int(p.get("slot"))
		var hid := str(p.get("hero_id"))
		if not roster.has(hid):
			hid = str(LOBBY.load_roster()[0].get("id", ""))   # what bs_heroes shows for ""
		var r := {"slot": slot, "score": int(p.get("score")), "hero": hid,
			"name": str(roster.get(hid, {}).get("name", hid))}
		var src: Dictionary = per.get(slot, per.get(str(slot), {}))
		for k in ["kills", "rescues", "shots", "hits"]:
			if src.has(k):
				r[k] = int(src[k])
			elif p.get(k) != null:
				r[k] = int(p.get(k))
		r["deaths"] = player_deaths(p)
		if r.has("shots") and int(r["shots"]) > 0 and r.has("hits"):
			r["acc"] = clampf(float(r["hits"]) / float(r["shots"]), 0.0, 1.0)
		rows.append(r)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	return rows


func _on_mission_cleared(idx: int = 0, stats: Dictionary = {}) -> void:
	mission_idx = idx
	if idx >= 1 and SAVE.next_after(idx) > 0:
		SAVE.unlock(SAVE.next_after(idx))   # the next chapter in the campaign ORDER
	_set_state("results")
	var friends := ""
	if idx >= 1 and ResourceLoader.exists(GROTTO_PATH):
		friends = str(load(GROTTO_PATH).summary(idx))
	cards.mission_complete(idx, _rows(stats), total_deaths(), friends)


func _on_all_out() -> void:
	_set_state("results")
	cards.continue_prompt(_party_devices())


func _on_run_finished() -> void:
	_snapshot()
	_run_entry = {}
	if run_from <= 1 and main != null:
		var p_party: Array = main.get("party") if main.get("party") is Array else party
		var tot := 0
		for e in _snap:
			tot += int(e["score"])
		var heroes: Array = []
		var slots: Array = []
		var plist: Array = []
		for e in p_party:
			slots.append(int(e.get("slot", 0)))
			heroes.append(str(e.get("hero", "")))
			plist.append({"slot": int(e.get("slot", 0)), "device": int(e.get("device", -1)), "hero": str(e.get("hero", ""))})
		for p in (main.get("players") if main.get("players") is Array else []):   # real hero ids (lobby-less runs)
			if p != null and is_instance_valid(p):
				var k := slots.find(int(p.get("slot")))
				if k >= 0 and str(p.get("hero_id")) != "":
					heroes[k] = str(p.get("hero_id"))
					plist[k]["hero"] = heroes[k]
		var first := str(LOBBY.load_roster()[0].get("id", ""))
		for k in heroes.size():
			if str(heroes[k]) == "":   # bs_heroes shows the roster's first hero for ""
				heroes[k] = first
				plist[k]["hero"] = first
		_run_entry = {"deaths": total_deaths(), "score": tot, "time": run_time, "heroes": heroes, "slots": slots,
			"diff": str(main.get("difficulty")), "players": plist}
	_set_state("results")
	cards.ending(_squad_heroes())


## [{slot, hero}] of the live heroes, by slot (the cheering lineup on the ending card).
func _squad_heroes() -> Array:
	var out: Array = []
	if main == null or not is_instance_valid(main):
		return out
	for p in (main.get("players") if main.get("players") is Array else []):
		if p != null and is_instance_valid(p):
			out.append({"slot": int(p.get("slot")), "hero": str(p.get("hero_id"))})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["slot"]) < int(b["slot"]))
	return out


## While a POWER SNACK is revealed (the draft's "reveal"), the heroes in the (frozen) level cheer.
## Their own pose() takes over again when the world unpauses.
func _draft_cheer(delta: float) -> void:
	if draft == null or not is_instance_valid(draft) or str(draft.get("state")) != "reveal":
		_cheer_t = 0.0
		return
	_cheer_t += delta
	for p in (main.get("players") if main != null and main.get("players") is Array else []):
		if p == null or not is_instance_valid(p):
			continue
		var m = p.get("model")
		if m is Node3D and is_instance_valid(m) and m.has_method("pose"):
			m.pose("cheer", _cheer_t + int(p.get("slot")) * 0.3, Vector2.RIGHT)
			draft_cheered = true


func _snapshot() -> void:
	_snap.clear()
	if main == null:
		return
	for p in (main.get("players") if main.get("players") is Array else []):
		if p != null and is_instance_valid(p):
			_snap.append({"slot": int(p.get("slot")), "device": int(p.get("device")), "score": int(p.get("score"))})
	_snap.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))


func _on_card_done(kind: String, result: Variant) -> void:
	if (kind == "continue" or kind == "gameover") and typeof(result) == TYPE_STRING and str(result) == "cancel":
		# CORE left the continue state by another path: back to the run, no GAME OVER
		if main != null and is_instance_valid(main) and str(main.get("state")) in ["playing", "building", "clear"]:
			_set_state("run")
		return
	match kind:
		"mission_start":
			pass
		"complete":
			var idx := mission_idx
			if run_live and idx >= 1 and SAVE.pos_of(idx) < SAVE.pos_of(last_mission()) and ResourceLoader.exists(DRAFT_PATH):
				open_draft("clear", _after_clear.bind(idx))
			else:
				_after_clear(idx)
		"cooking":
			_set_state("run")
			if main != null and main.has_method("next_mission"):
				main.next_mission()
		"continue":
			if result == true:
				_set_state("run")
				_do_continue()
			else:
				_snapshot()
				cards.game_over()
		"ending":
			end_run(_after_ending)
		"group":
			var e2 := _run_entry.duplicate()
			e2["names"] = result
			e2.erase("players")
			_run_rank = SAVE.add_run(e2)
			_run_entry = {}
			cards.best_runs(_run_rank)
		"runs":
			_queue = _snap.duplicate()
			_rank = -1
			_next_name()
		"gameover":
			end_run(_names_after_game_over)
		"name":
			var e: Dictionary = _queue.pop_front()
			_rank = SAVE.add_score(str(result), int(e["score"]), maxi(mission_idx, 1), difficulty if main == null else str(main.get("difficulty")))
			_next_name()
		"scores":
			if main != null and main.has_method("quit_to_bioslop_title"):
				main.quit_to_bioslop_title()
			show_title()


## After MISSION COMPLETE (and its draft): roll on, via the "cooking" beat when M7 is next.
func _after_clear(idx: int) -> void:
	if idx == SAVE.last_id() and last_mission() == SAVE.FINALE:
		_set_state("results")
		cards.cooking()
		sfx("cooking_sting")
		return
	_set_state("run")
	if main != null and is_instance_valid(main) and main.has_method("next_mission"):
		main.next_mission()


## After the ending card and JARS EARNED: group initials (top 20 best runs) / best runs / names.
func _after_ending() -> void:
	_set_state("results")
	_run_rank = -1
	if not _run_entry.is_empty() and SAVE.run_rank(int(_run_entry["deaths"]), int(_run_entry["score"]), float(_run_entry["time"])) >= 0:
		cards.group_name(_run_entry["players"], int(_run_entry["deaths"]))
	elif not _run_entry.is_empty():
		cards.best_runs(-1)
	else:
		_queue = _snap.duplicate()
		_rank = -1
		_next_name()


func _names_after_game_over() -> void:
	_set_state("results")
	_queue = _snap.duplicate()
	_rank = -1
	_next_name()


func _next_name() -> void:
	while not _queue.is_empty():
		var e: Dictionary = _queue[0]
		if SAVE.is_high(int(e["score"])):
			cards.name_entry(int(e["slot"]), int(e["device"]), int(e["score"]))
			return
		_queue.pop_front()
	cards.high_scores(_rank)


func _do_continue() -> void:
	if main.has_method("continue_run"):
		main.continue_run()
		return
	if main.has_method("continue_all"):
		main.continue_all()
		return
	for p in (main.get("players") if main.get("players") is Array else []):
		if p != null and is_instance_valid(p):
			p.set("lives", 3)
			p.set("score", 0)
			if p.has_method("respawn_drop"):
				p.respawn_drop()


# ------------------------------------------------------------------ title drawing

func _draw_screen() -> void:
	var vs := screen.size
	_draw_bg(vs)
	match state:
		"scores":
			if scores_page == 0:
				CARDS.draw_runs_table(screen, vs, SAVE.runs(), -1, _t)
			else:
				CARDS.draw_scores_table(screen, vs, SAVE.scores(), -1, _t)
			UI.draw_text(screen, UI.font(), Vector2(0, vs.y - 16), "◀ ▶  %s      ✕ / ○  back" % ("top scores" if scores_page == 0 else "best runs (deaths)"), 26, Color(1, 1, 1, 0.8), 6, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
			return
		"select":
			_draw_logo(Vector2(vs.x * 0.5, 190), 120)
			_draw_select(vs)
			return
	var drop := clampf(_intro / 0.45, 0.0, 1.0)
	var sc := lerpf(2.6, 1.0, drop * drop)
	if drop >= 1.0:
		sc = 1.0 + sin(clampf((_intro - 0.45) / 0.35, 0.0, 1.0) * PI) * 0.08 * (1.0 - clampf((_intro - 0.45) / 0.35, 0.0, 1.0))
	var shake := Vector2.ZERO
	if _intro > 0.45 and _intro < 0.85:
		var k := (0.85 - _intro) * 30.0
		shake = Vector2(sin(_intro * 97.0) * k, cos(_intro * 83.0) * k)
	var c := Vector2(vs.x * 0.5, 310) + shake
	_base_xf = Transform2D(0.0, Vector2(sc, sc), 0.0, c * (1.0 - sc))
	_draw_logo(c, 210)
	_base_xf = Transform2D.IDENTITY
	screen.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _intro > 0.45:
		_splats(c, _intro - 0.45)
	if TAGLINE != "":
		UI.draw_text(screen, UI.font_title(), Vector2(0, 456), TAGLINE, 26, Color("ffd23f"), 8, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	var ma := clampf((_intro - 0.6) * 4.0, 0.0, 1.0)
	var rows := menu()
	var step := 70.0 if rows.size() <= 4 else (56.0 if rows.size() <= 5 else (50.0 if rows.size() <= 7 else 44.0))
	var y0 := 600.0 if rows.size() <= 4 else (548.0 if rows.size() <= 5 else (522.0 if rows.size() <= 7 else 510.0))
	var meta = _meta()
	if meta != null:
		_draw_jars(vs, int(meta.jars()), ma)
	for i in rows.size():
		var y := y0 + i * step
		var on := i == sel
		var row_id := str(rows[i][0])
		var txt := str(rows[i][1]).to_upper()
		var fs := (50 if on else 40) if step >= 70.0 else ((44 if on else 34) if step >= 56.0 else ((40 if on else 31) if step >= 50.0 else (36 if on else 28)))
		if row_id == "lab" and meta != null and bool(meta.has_new()):
			var tw := UI.font_title().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var pulse := 1.0 + sin(_t * 6.0) * 0.12
			var nfs := int(26 * pulse)
			UI.draw_text(screen, UI.font_title(), Vector2(vs.x * 0.5 + tw * 0.5 + 64, y - 8), "NEW!", nfs, Color(Color("ff4fb0"), ma), 8)
		elif row_id == "slopbros":
			var tw2 := UI.font_title().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var sp_col := Color("5af0ff") if fmod(_t, 1.2) < 0.6 else Color("ffd23f")
			UI.draw_text(screen, UI.font_title(), Vector2(vs.x * 0.5 + tw2 * 0.5 + (66 if on else 18), y - 6), "★", 24, Color(sp_col, ma), 6)
		if on:
			var w := UI.font_title().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 120.0
			var bh := 66.0 if step >= 70.0 else (56.0 if step >= 56.0 else (50.0 if step >= 50.0 else 44.0))
			UI.draw_rr(screen, Rect2(vs.x * 0.5 - w * 0.5, y - bh * 0.79, w, bh), Color(SLIME_DK, 0.85 * ma), bh * 0.5)
			UI.draw_rr(screen, Rect2(vs.x * 0.5 - w * 0.5 + 6, y - bh * 0.79 + 6, w - 12, 10), Color(SLIME, 0.25 * ma), 5)
			var bob := sin(_t * 8.0) * 6.0
			UI.draw_text(screen, UI.font_title(), Vector2(vs.x * 0.5 - w * 0.5 + 18 + bob, y), ">", fs, Color(SLIME, ma), 10)
			UI.draw_text(screen, UI.font_title(), Vector2(vs.x * 0.5 + w * 0.5 - 50 - bob, y), "<", fs, Color(SLIME, ma), 10)
		var base_col := Color("ffd23f") if on else (Color("a8f6ff") if row_id == "slopbros" else Color.WHITE)
		UI.draw_text(screen, UI.font_title(), Vector2(0, y), txt, fs, Color(base_col, ma), 10, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.draw_text(screen, UI.font(), Vector2(0, vs.y - 24), "✕ / Enter / Click  choose", 26, Color(1, 1, 1, 0.55 * ma), 5, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


## Goo Jar count (META) in the title's top-right corner.
func _draw_jars(vs: Vector2, n: int, a: float) -> void:
	var c := Vector2(vs.x - 190, 62)
	if ResourceLoader.exists(LAB_PATH):
		var L = load(LAB_PATH)
		L.draw_jar(screen, c, 56.0, SLIME, 0.75, sin(_t * 1.5) * 0.06)
	UI.draw_text(screen, UI.font_title(), c + Vector2(40, 18), "x %d" % n, 40, Color(Color("ffd23f"), a), 8)


func _draw_select(vs: Vector2) -> void:
	var un := SAVE.unlocked()
	UI.draw_text(screen, UI.font_title(), Vector2(0, 330), "MISSION SELECT", 56, Color("ffd23f"), 12, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	for i in SAVE.count():   # the BUILT chapters
		var y := 410.0 + i * 70.0
		var open := i < un
		var on := open and i == sel_mission
		var txt := "%d   %s" % [i + 1, str(SAVE.name_of(SAVE.id_at(i + 1))[0]).to_upper()] if open else "%d   ? ? ?" % (i + 1)
		if on:
			UI.draw_rr(screen, Rect2(vs.x * 0.5 - 400, y - 50, 800, 64), Color(SLIME_DK, 0.9), 30)
		UI.draw_text(screen, UI.font_title(), Vector2(0, y), txt, 46 if on else 38, Color("ffd23f") if on else (Color.WHITE if open else Color(1, 1, 1, 0.3)), 10, HORIZONTAL_ALIGNMENT_CENTER, vs.x)
	UI.draw_text(screen, UI.font(), Vector2(0, vs.y - 24), "✕ play    ○ back", 26, Color(1, 1, 1, 0.7), 5, HORIZONTAL_ALIGNMENT_CENTER, vs.x)


func _draw_bg(vs: Vector2) -> void:
	# swampy night gradient
	var top := Color(0.11, 0.04, 0.2)
	var bot := Color(0.04, 0.16, 0.1)
	var steps := 12
	for i in steps:
		var a := float(i) / steps
		screen.draw_rect(Rect2(0, vs.y * a, vs.x, vs.y / steps + 1.0), top.lerp(bot, a))
	# rising bubbles
	for k in 26:
		var x := fmod(k * 137.0 + 50.0, vs.x) + sin(_t * 0.8 + k) * 18.0
		var y := vs.y + 40.0 - fmod(_t * (24.0 + (k % 6) * 9.0) + k * 77.0, vs.y + 120.0)
		var r := 6.0 + (k % 5) * 6.0
		if state in ["title", "select"] and absf(x - vs.x * 0.5) < 330.0 + r and y > 450.0:
			continue   # keep the bubbles off the menu words
		screen.draw_arc(Vector2(x, y), r, 0, TAU, 20, Color(SLIME, 0.16), 3.0)
		screen.draw_circle(Vector2(x - r * 0.35, y - r * 0.35), r * 0.2, Color(1, 1, 1, 0.18))
	# goo pool along the bottom
	var pts := PackedVector2Array()
	pts.append(Vector2(0, vs.y))
	for i in 41:
		var x := vs.x * i / 40.0
		pts.append(Vector2(x, vs.y - 70.0 + sin(x * 0.012 + _t * 1.6) * 12.0 + sin(x * 0.031 - _t * 2.3) * 6.0))
	pts.append(Vector2(vs.x, vs.y))
	screen.draw_colored_polygon(pts, Color(SLIME_DK, 0.9))
	var lip := PackedVector2Array()
	for i in range(1, pts.size() - 1):
		lip.append(pts[i])
	screen.draw_polyline(lip, Color(SLIME_MID, 0.8), 6.0, true)


## The wobbly, dripping BIOSLOP wordmark, centred on c (c.y = the baseline-ish middle).
func _draw_logo(c: Vector2, fs: int) -> void:
	var f := UI.font_title()
	var widths: Array = []
	var total := 0.0
	for ch in LOGO:
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 0.94
		widths.append(w)
		total += w
	var base := c.y + fs * 0.33
	var ol := int(fs * 0.2)
	# per-letter wobble: bob, squash and a little tilt
	var xs: Array = []
	var x := c.x - total * 0.5
	for i in LOGO.length():
		xs.append(x)
		x += float(widths[i])
	for pass_i in 3:
		for i in LOGO.length():
			var ch := LOGO[i]
			var w: float = widths[i]
			var ph := _t * 2.6 + i * 0.9
			var off := Vector2(0, sin(ph) * fs * 0.035)
			var rot := sin(ph * 0.7 + 1.3) * 0.05
			var sq := 1.0 + sin(ph * 1.3) * 0.04
			var pivot := Vector2(float(xs[i]) + w * 0.5, base)
			var xf := Transform2D(rot, Vector2(1.0 / sq, sq), 0.0, pivot + off) * Transform2D(0.0, -pivot)
			screen.draw_set_transform_matrix(_cur_xf() * xf)
			var gp := Vector2(float(xs[i]), base)
			match pass_i:
				0:   # shadow + dark goo outline + drip outlines
					screen.draw_string_outline(f, gp + Vector2(6, fs * 0.07), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol + 6, Color(0, 0, 0, 0.45))
					screen.draw_string_outline(f, gp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ol, SLIME_DK)
					_drips(i, gp, w, fs, true)
				1:   # mid rim + body
					screen.draw_string_outline(f, gp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(ol * 0.35), SLIME_MID)
					screen.draw_string(f, gp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, SLIME)
					_drips(i, gp, w, fs, false)
				2:   # shine
					screen.draw_string(f, gp + Vector2(-fs * 0.018, -fs * 0.03), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 0.85, 0.28))
					screen.draw_string(f, gp, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(SLIME, 0.75))
					screen.draw_circle(gp + Vector2(w * 0.3, -fs * 0.55), fs * 0.035, Color(1, 1, 1, 0.65))
	screen.draw_set_transform_matrix(_cur_xf())


var _base_xf := Transform2D.IDENTITY


## The transform set by _draw_screen (scale-in) so letter wobble composes with it.
func _cur_xf() -> Transform2D:
	return _base_xf


func _drips(i: int, gp: Vector2, w: float, fs: int, dark: bool) -> void:
	var list: Array = DRIPS[i % DRIPS.size()]
	for j in list.size():
		var fx: float = list[j]
		var seed := i * 7 + j * 3
		var period := 2.2 + float(seed % 5) * 0.45
		var u := fmod(_t / period + seed * 0.37, 1.0)
		var maxlen := fs * (0.22 + float(seed % 4) * 0.07)
		var rad := fs * (0.045 + float(seed % 3) * 0.012)
		var top := Vector2(gp.x + w * fx, gp.y - fs * 0.1)
		var grow := clampf(u / 0.75, 0.0, 1.0)
		var length := maxlen * grow * grow
		if u > 0.75:
			length = maxlen * (1.0 - (u - 0.75) / 0.25 * 0.6)
		var tip := top + Vector2(0, length)
		var bulb := rad * (1.0 + grow * 0.35)
		var o := fs * 0.05 if dark else 0.0
		var col := SLIME_DK if dark else SLIME
		screen.draw_rect(Rect2(top.x - rad - o, top.y, (rad + o) * 2.0, length), col)
		screen.draw_circle(tip, bulb + o, col)
		if not dark:
			screen.draw_line(top + Vector2(-rad * 0.45, 0), tip + Vector2(-rad * 0.45, 0), Color(1, 1, 0.8, 0.35), rad * 0.35)
		# the drop that lets go and falls
		if u > 0.75:
			var k := (u - 0.75) / 0.25
			# a short drop that fades out above the menu (QA3: drops used to fall onto the menu words)
			var dp := tip + Vector2(0, k * k * fs * 0.35)
			var a := (1.0 - k) * (1.0 - k)
			screen.draw_circle(dp, bulb * 0.9 + o, Color(col, a))


func _splats(c: Vector2, k: float) -> void:
	if k > 0.9:
		return
	for n in 14:
		var ang := n * TAU / 14.0 + 0.3
		var sp := 380.0 + (n % 3) * 160.0
		var p := c + Vector2(cos(ang) * 1.7, sin(ang) * 0.8) * sp * k + Vector2(0, 600.0 * k * k)
		var r := (18.0 + (n % 4) * 7.0) * (1.0 - k)
		if absf(p.x - c.x) < 330.0 and p.y > 470.0:
			continue   # never splat over the menu words
		screen.draw_circle(p, r + 4.0, SLIME_DK)
		screen.draw_circle(p, r, SLIME)


## AWARDS: the trophy podium comes first when a live run ends (game over, ending, or a pause
## quit once at least one mission was cleared); ✕ there carries on with end_run as usual.
func _awards_open(then: Callable, quit_world: bool) -> bool:
	if _awards_busy or not ResourceLoader.exists(AWARDS_PATH) or main == null or not is_instance_valid(main):
		return false
	var A = load(AWARDS_PATH)
	var trk = A.tracker(main)
	if trk == null or int(trk.started) < 1 or (quit_world and int(trk.cleared) < 1):
		return false
	_awards_busy = true
	if cards != null and cards.has_method("hide_card"):
		cards.hide_card()
	awards_pod = A.show(self, trk.result(), null, func() -> void:
		awards_pod = null
		end_run(then, quit_world)
		_awards_busy = false, self)
	if (main.has_meta("bs_test") or (main.get_parent() != null and main.get_parent().is_in_group("bs_test"))) and awards_pod != null:
		awards_pod.set("auto_close", 0.5)   # harness runs don't wait on a ✕ (AWARDS' own tests switch this off)
	return true
