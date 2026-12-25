extends Control
## TRIVIA SURVIVAL ISLAND — Full Playable Pastel Survival Board Game!
## Combines Ravine + Betrayal at House on the Hill + Survivor + LOST + Jackbox Trivia
## for 1 to 12 players (works with both Classic 3,010-Q Trivia AND 1,430-Q MCAT Mode!).
##
## Full Game Loop:
##   1. CABIN PASSIVE DRAFT: Each player picks 1 of 2 wearable permanent passives + Parachute.
##   2. PLANE CRASH & TITLE CARD: Animated explosion + parachuting survivors + Title Card.
##   3. PARACHUTE LANDING: Random order, random island drop point -> pick 1 of 3 closest nodes;
##      starting HP rolls randomly between 4 and 8 (of 8 max, +2 with Heartwood Locket!).
##   4. DAILY LOOP (Days 1..15+):
##      - Fair Scrambled Turn Order (never same slot two days in a row, balanced long-run!)
##      - Day 5 reveals 1 of 6 replayable Rescue / Twist Scenarios (House on the Hill style!)
##      - MOVE + FORAGE (each player in order): Move 1 node (or 2 w/ Running Shoes) or stay ->
##        Guaranteed 1 Active Item + Real Trivia Question (correct = 2nd Active Item!) +
##        secret Day 4..8 2nd Passive Crate discovery!
##      - GLORIOUS SUNSET CAMP (same order): Eat/share food, trigger special tactical items!
##      - NIGHT: Roll 1 of 16 Weather Cards (persists into tomorrow!) + per-node conditional
##        Encounter Cards (Trivia Trials, Game-Theory Dilemmas, Beast/Weather Hazards, Boons)!
##   5. DAY 15+ RESCUE FINALE: Evaluate escape parameters, celebrate rescued survivors & awards!

signal closed
signal hints_changed

const P := preload("res://scripts/tsi_pastel_theme.gd")
const CAST := preload("res://scripts/tmp0_cast.gd")
const MAP := preload("res://scripts/tsi_island_map.gd")
const ITEMS := preload("res://scripts/tsi_items.gd")
const ENC := preload("res://scripts/tsi_encounters.gd")
const SFX := preload("res://scripts/tmp0_sfx.gd")
const TSI_AUDIO := preload("res://scripts/tsi_audio.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")
const UI := preload("res://scripts/ui_kit.gd")

# FULLSCREEN ISLAND LAYOUT — Island lifted cleanly above y=600 so ALL 12 nodes stay 100% unobstructed!
# Bottom cards show active dancing survivor + worn passive chips + glowing Ghost · Jury cards;
# Move/Parachute tucks item cards neatly behind the active card (popping full-size on hover)!
const MAP_RECT := Rect2(0.0, 0.0, 1600.0, 680.0)
const ROSTER_RECT := Rect2(20.0, 770.0, 1560.0, 118.0)
const QUIT_RECT := Rect2(1468.0, 14.0, 114.0, 38.0)
const LOG_RECT := Rect2(1346.0, 14.0, 112.0, 38.0)
const GOAL_RECT := Rect2(1134.0, 14.0, 202.0, 38.0)
const AUTOSAVE_PATH := "user://tsi_autosave.json"

var bank = null
var _sfx = SFX.new()
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _cur_fit := Transform2D.IDENTITY
var _shake_t := 0.0
var _shake_amp := 0.0
var show_log_modal := false
var chronicle: Array = []          # [{day, tag, text}] newest first
var _move_anims: Array = []        # [{pidx, pts:[Vector2], t, dur}] zoom-on-foot trail runners!
var _popups: Array = []            # [{pos, text, col, t, dur}] floating HP/status popups!
var _sparks: Array = []            # [{pos, vel, col, r, t, dur}] confetti & dust puff bursts!
var _pending_forage_t := 0.0       # watch character zoom across the island trail before Forage opens!

# Core game state
# Phases: "draft_passive" | "crash" | "title_card" | "parachute" | "morning" |
#         "day5_reveal" | "move" | "move_hop" | "forage_q" | "forage_res" | "mid_passive" |
#         "supply_drop" | "camp" | "tribal_council" | "weather" | "ghost_turn" |
#         "encounter" | "encounter_q" | "encounter_res" | "jury_vote" | "finale"
var phase := "draft_passive"
var day := 1
var players: Array = []          # Array of player state Dicts
var turn_order: Array = []       # Today's scrambled indices into `players`
var turn_pos := 0                # Current index inside `turn_order`
var prev_slot := {}              # player_idx -> yesterday's slot index
var slot_sum := {}               # player_idx -> cumulative slot sum for long-run fairness
var inspect_p := -1              # Optional player idx being inspected on right dock (-1 = active)
var show_goal_modal := false
var confirm_quit := false

# Draft / Parachute state
var _draft_idx := 0
var _draft_pair: Array = []
var _drop_order: Array = []
var _drop_pos := 0
var _drop_pt := Vector2(-1, -1)
var _drop_choices: Array = []
var _crash_t := 0.0

# Move / Forage / Trivia state
var _reachable: Array = []
var _hover_node := ""
var _cur_q: Dictionary = {}
var _cur_q_raw: Dictionary = {}
var _q_rerolled := false
var _q_eliminated: Array = []    # eliminated wrong option indices (Soggy Encyclopedia!)
var _q_picked := -1
var _forage_first_item: Dictionary = {}
var _forage_second_item: Dictionary = {}
var _forage_note := ""
var _mid_passive_pair: Array = []
var _mid_passive_pidx := -1

# Camp & Survivor Event state
var _camp_target_item_idx := -1  # when choosing use/feed/gift/bait target at Sunset Camp
var _camp_log := ""
var _node_flares := {}           # node_id -> true (lit tonight!)
var _node_bait := {}             # node_id -> planter_nick (planted Poisoned Mango Tart!)
var supply_drop_node := ""       # Day 7 Golden Supply Drop location!
var _supply_drop_pidx := -1
var _tribal_done := false        # Day 10 Survivor Tribal Council!
var _tribal_step := ""           # "idols" | "vote" | "result"
var _tribal_voter_pos := 0
var _tribal_votes := {}          # voter_pidx -> target_pidx
var _tribal_immune := {}         # pidx -> true (played Hidden Immunity Idol!)
var _tribal_lines: Array = []

# Night / Weather / Ghost Spirits / Encounter state
var weather: Dictionary = {}
var _weather_log := ""
var _ghost_queue: Array = []       # eliminated player indices acting as Island Ghosts tonight!
var _ghost_pos := 0
var _ghost_power := ""             # "" | "breeze" | "haunt" | "hint"
var _jury_queue: Array = []        # Ghosts voting on Day 15 Survivor Jury!
var _jury_pos := 0
var _jury_votes := {}              # ghost_pidx -> target_pidx
var _jury_done := false
var _enc_nodes: Array = []         # occupied node IDs to resolve tonight
var _enc_node_pos := 0
var _cur_enc: Dictionary = {}
var _cur_enc_node := ""
var _cur_enc_players: Array = [] # living player indices at this node
var _enc_res_lines: Array = []
var _recent_encs: Array = []

# Day-5 Rescue / Haunt Scenario state (100% open information on shared screen!)
var scenario: Dictionary = {}    # empty until Day 5!
var scenario_progress := 0
var lit_beacons := {}            # node_id -> true
var scorched_nodes := {}         # node_id -> true (Volcano Sinking Island!)
var tribe_stars := {"coral": 0, "mint": 0}
var _finale_rescued: Array = []
var _finale_title := ""
var _finale_sub := ""
var _finale_awards: Array = []

# Clickable button hitboxes rebuilt cleanly each draw pass: [{rect: Rect2, action: String, arg: Variant}]
var _btns: Array = []
var _hover_btn := -1
var _kb_btn := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


# =================================================================== Dawn Auto-Save & Resume

static func has_autosave() -> bool:
	return FileAccess.file_exists(AUTOSAVE_PATH)


static func autosave_summary() -> Dictionary:
	if not FileAccess.file_exists(AUTOSAVE_PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(AUTOSAVE_PATH))
	if not (parsed is Dictionary):
		return {}
	var d: Dictionary = parsed as Dictionary
	var pls: Array = d.get("players", [])
	return {"day": int(d.get("day", 1)), "count": pls.size(), "mode": str(d.get("mode", "classic"))}


static func clear_autosave() -> void:
	if FileAccess.file_exists(AUTOSAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTOSAVE_PATH))


func save_autosave() -> void:
	if players.is_empty() or phase == "finale":
		return
	var data := {
		"v": 1,
		"day": day,
		"phase": "day5_reveal" if phase == "day5_reveal" else "morning",
		"mode": "mcat" if (bank != null and bank.is_mcat()) else "classic",
		"players": players,
		"turn_order": turn_order,
		"prev_slot": prev_slot,
		"slot_sum": slot_sum,
		"weather": weather,
		"scenario": scenario,
		"scenario_progress": scenario_progress,
		"lit_beacons": lit_beacons,
		"scorched_nodes": scorched_nodes,
		"tribe_stars": tribe_stars,
		"node_bait": _node_bait,
		"supply_drop_node": supply_drop_node,
		"tribal_done": _tribal_done,
		"recent_encs": _recent_encs,
		"chronicle": chronicle,
	}
	var f := FileAccess.open(AUTOSAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
		f.close()


func resume_from_autosave(shared_bank = null) -> bool:
	if not FileAccess.file_exists(AUTOSAVE_PATH):
		return false
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(AUTOSAVE_PATH))
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed as Dictionary
	_rng = RandomNumberGenerator.new()
	_rng.randomize()
	var saved_mode := str(d.get("mode", "classic"))
	if shared_bank != null and ((saved_mode == "mcat") == bool(shared_bank.is_mcat())):
		bank = shared_bank
	else:
		bank = BANK_CLS.new("", saved_mode)
	day = int(d.get("day", 1))
	phase = str(d.get("phase", "morning"))
	players = []
	for pv in (d.get("players", []) as Array):
		if pv is Dictionary:
			var pd: Dictionary = (pv as Dictionary).duplicate(true)
			pd["idx"] = int(pd.get("idx", players.size()))
			pd["cast_id"] = int(pd.get("cast_id", 0))
			pd["hp"] = int(pd.get("hp", 8))
			pd["max_hp"] = int(pd.get("max_hp", 8))
			pd["mid_passive_day"] = int(pd.get("mid_passive_day", 6))
			pd["trivia_ok"] = int(pd.get("trivia_ok", 0))
			pd["trivia_total"] = int(pd.get("trivia_total", 0))
			pd["trivia_streak"] = int(pd.get("trivia_streak", 0))
			pd["food_eaten"] = int(pd.get("food_eaten", 0))
			pd["helped_others"] = int(pd.get("helped_others", 0))
			pd["steals"] = int(pd.get("steals", 0))
			pd["betrayals"] = int(pd.get("betrayals", 0))
			pd["got_poisoned"] = int(pd.get("got_poisoned", 0))
			pd["min_hp_seen"] = int(pd.get("min_hp_seen", pd["hp"]))
			pd["jury_votes"] = int(pd.get("jury_votes", 0))
			pd["mood"] = int(pd.get("mood", CAST.IDLE))
			players.append(pd)
	if players.is_empty():
		return false
	turn_order = []
	for tv in (d.get("turn_order", []) as Array):
		turn_order.append(int(tv))
	turn_pos = 0
	prev_slot = {}
	for pk in (d.get("prev_slot", {}) as Dictionary):
		prev_slot[int(pk)] = int((d["prev_slot"] as Dictionary)[pk])
	slot_sum = {}
	for sk in (d.get("slot_sum", {}) as Dictionary):
		slot_sum[int(sk)] = int((d["slot_sum"] as Dictionary)[sk])
	weather = (d.get("weather", ENC.WEATHERS[0]) as Dictionary).duplicate(true)
	scenario = (d.get("scenario", {}) as Dictionary).duplicate(true)
	scenario_progress = int(d.get("scenario_progress", 0))
	lit_beacons = (d.get("lit_beacons", {}) as Dictionary).duplicate(true)
	scorched_nodes = (d.get("scorched_nodes", {}) as Dictionary).duplicate(true)
	tribe_stars = {"coral": int((d.get("tribe_stars", {}) as Dictionary).get("coral", 0)), "mint": int((d.get("tribe_stars", {}) as Dictionary).get("mint", 0))}
	_node_bait = (d.get("node_bait", {}) as Dictionary).duplicate(true)
	supply_drop_node = str(d.get("supply_drop_node", ""))
	_tribal_done = bool(d.get("tribal_done", false))
	_recent_encs = (d.get("recent_encs", []) as Array).duplicate(true)
	chronicle = (d.get("chronicle", []) as Array).duplicate(true)
	_node_flares.clear()
	_ghost_queue.clear()
	_ghost_pos = 0
	_ghost_power = ""
	_jury_queue.clear()
	_jury_pos = 0
	_jury_votes.clear()
	_jury_done = false
	_move_anims.clear()
	_popups.clear()
	_sparks.clear()
	_pending_forage_t = 0.0
	show_goal_modal = false
	show_log_modal = false
	confirm_quit = false
	inspect_p = -1
	_kb_btn = 0
	visible = true
	TSI_AUDIO.enter_mode(_time_phase(), str(weather.get("id", "")))
	hints_changed.emit()
	queue_redraw()
	return true


func _log_event(tag: String, text: String) -> void:
	chronicle.push_front({"day": day, "tag": tag, "text": text})
	if chronicle.size() > 40:
		chronicle.pop_back()


func _spawn_popup(node_id: String, text: String, col: Color) -> void:
	var pos := MAP.map_to_screen(MAP_RECT, MAP.node_pos(node_id)) if node_id != "" else Vector2(800, 400)
	pos += Vector2(_rng.randf_range(-24.0, 24.0), -36.0)
	_popups.append({"pos": pos, "text": text, "col": col, "t": 0.0, "dur": 1.7})


func _spawn_sparks(pos: Vector2, col: Color, count: int = 14) -> void:
	for _i in count:
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(55.0, 195.0)
		_sparks.append({
			"pos": pos, "vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0, -45.0),
			"col": col if _rng.randf() < 0.6 else P.BUTTER,
			"r": _rng.randf_range(4.0, 8.5), "t": 0.0, "dur": _rng.randf_range(0.55, 1.05),
		})


func _start_hop_anim(pidx: int, from_node: String, to_node: String) -> void:
	if from_node == "" or to_node == "" or from_node == to_node:
		return
	var node_path := MAP.shortest_path(from_node, to_node)
	var pts: Array = []
	for nid in node_path:
		pts.append(MAP.map_to_screen(MAP_RECT, MAP.node_pos(str(nid))))
	for i in range(_move_anims.size() - 1, -1, -1):
		if int(_move_anims[i]["pidx"]) == pidx:
			_move_anims.remove_at(i)
	_move_anims.append({"pidx": pidx, "pts": pts, "t": 0.0, "dur": 0.62 if pts.size() <= 2 else 0.84, "dust_acc": 0.0})


func start_match(roster: Array, shared_bank = null, seed_val: int = 0) -> void:
	_rng = RandomNumberGenerator.new()
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()
	bank = shared_bank if shared_bank != null else BANK_CLS.new()
	day = 1
	players.clear()
	prev_slot.clear()
	slot_sum.clear()
	scenario = {}
	scenario_progress = 0
	lit_beacons.clear()
	scorched_nodes.clear()
	tribe_stars = {"coral": 0, "mint": 0}
	_recent_encs.clear()
	_node_flares.clear()
	_node_bait.clear()
	supply_drop_node = ""
	_supply_drop_pidx = -1
	_tribal_done = false
	_tribal_step = ""
	_tribal_votes.clear()
	_tribal_immune.clear()
	_tribal_lines.clear()
	_ghost_queue.clear()
	_ghost_pos = 0
	_ghost_power = ""
	_jury_queue.clear()
	_jury_pos = 0
	_jury_votes.clear()
	_jury_done = false
	show_goal_modal = false
	show_log_modal = false
	confirm_quit = false
	inspect_p = -1
	chronicle.clear()
	_move_anims.clear()
	_popups.clear()
	_sparks.clear()
	_pending_forage_t = 0.0
	_shake_t = 0.0
	weather = ENC.WEATHERS[0]

	for i in roster.size():
		var r: Dictionary = roster[i]
		players.append({
			"idx": i,
			"nick": str(r.get("nick", "P%d" % (i + 1))),
			"cast_id": int(r.get("cast_id", i % CAST.count())),
			"hp": 8,
			"max_hp": 8,
			"alive": true,
			"node": "",
			"passives": [],
			"items": [],
			"mods": {},              # mod_id -> remaining_days (int)
			"cosmetics": [],         # permanent cosmetic titles
			"mid_passive_day": _rng.randi_range(4, 8),
			"mid_passive_done": false,
			"tribe": "",             # "coral" | "mint" (Divided Tribes)
			"has_idol_relic": false, # Golden Idols scenario
			"trivia_ok": 0,
			"trivia_total": 0,
			"trivia_streak": 0,
			"ate_today": false,
			"food_eaten": 0,
			"helped_others": 0,
			"steals": 0,
			"betrayals": 0,
			"got_poisoned": 0,
			"min_hp_seen": 8,
			"jury_votes": 0,
			"smoke_safe": false,
			"idol_safe": false,
			"codex_ready": false,
			"mood": CAST.IDLE,
			"mood_t": 0.0,
		})
		prev_slot[i] = -1
		slot_sum[i] = 0

	# Start with Phase 1: Cabin Passive Draft (before the plane explodes!)
	_draft_idx = 0
	_draft_pair = ITEMS.deal_two_passives(_rng)
	phase = "draft_passive"
	_kb_btn = 0
	visible = true
	TSI_AUDIO.enter_mode("day", str(weather.get("id", "")))
	hints_changed.emit()
	queue_redraw()


func hints() -> Array:
	if phase in ["forage_q", "encounter_q"]:
		return [["nav", "Choose"], ["confirm", "Answer"], ["cancel", "Menu"]]
	return [["nav", "Select"], ["confirm", "Confirm"], ["cancel", "Back / Quit"]]


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for p in players:
		p["mood_t"] = float(p["mood_t"]) + delta
		if float(p["mood_t"]) > 2.4 and int(p["mood"]) in [CAST.HAPPY, CAST.SCARED, CAST.FIGHT]:
			p["mood"] = _default_mood(p)
	if phase == "crash":
		_crash_t += delta
		if _crash_t >= 1.3 and _crash_t - delta < 1.3:
			_shake_t = 0.45
			_shake_amp = 14.0
		if _crash_t >= 4.2:
			phase = "title_card"
			_sfx.play("organ", -3.0)
	if _pending_forage_t > 0.0:
		_pending_forage_t -= delta
		if _pending_forage_t <= 0.0 and phase == "move_hop":
			phase = "forage_q"
			_kb_btn = 0
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)
	for i in range(_move_anims.size() - 1, -1, -1):
		var anim: Dictionary = _move_anims[i]
		anim["t"] = float(anim["t"]) + delta
		anim["dust_acc"] = float(anim.get("dust_acc", 0.0)) + delta
		if float(anim["dust_acc"]) >= 0.075:
			anim["dust_acc"] = 0.0
			var pos_now := _eval_hop_pos(anim)
			_sparks.append({"pos": pos_now + Vector2(0, 14), "vel": Vector2(_rng.randf_range(-28, 28), _rng.randf_range(-24, -4)), "col": P.PAPER_WARM, "r": _rng.randf_range(5.0, 8.0), "t": 0.0, "dur": 0.38})
		if float(anim["t"]) >= float(anim["dur"]):
			_move_anims.remove_at(i)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["t"] = float(_popups[i]["t"]) + delta
		_popups[i]["pos"] = (_popups[i]["pos"] as Vector2) + Vector2(0.0, -34.0 * delta)
		if float(_popups[i]["t"]) >= float(_popups[i]["dur"]):
			_popups.remove_at(i)
	for i in range(_sparks.size() - 1, -1, -1):
		_sparks[i]["t"] = float(_sparks[i]["t"]) + delta
		_sparks[i]["vel"] = (_sparks[i]["vel"] as Vector2) + Vector2(0.0, 190.0 * delta)
		_sparks[i]["pos"] = (_sparks[i]["pos"] as Vector2) + (_sparks[i]["vel"] as Vector2) * delta
		if float(_sparks[i]["t"]) >= float(_sparks[i]["dur"]):
			_sparks.remove_at(i)
	TSI_AUDIO.enter_mode(_time_phase(), str(weather.get("id", "")))
	queue_redraw()


func _default_mood(p: Dictionary) -> int:
	if not bool(p["alive"]):
		return CAST.SAD
	var mods: Dictionary = p["mods"]
	if mods.has("poisoned"):
		return CAST.POISONED
	if mods.has("confused"):
		return CAST.CONFUSED
	if mods.has("in_love"):
		return CAST.IN_LOVE
	if int(p["hp"]) <= 2:
		return CAST.SAD
	return CAST.IDLE


# =================================================================== Core Game Rules & Fair Turn Order

func _living_indices() -> Array:
	var out: Array = []
	for i in players.size():
		if bool(players[i]["alive"]):
			out.append(i)
	return out


func _ghost_indices() -> Array:
	var out: Array = []
	for i in players.size():
		if not bool(players[i]["alive"]):
			out.append(i)
	return out


## Fair Scrambled Daily Turn Order:
##   1) Never places any player in the exact same slot as the previous day (when >= 2 alive).
##   2) Samples candidate derangements and chooses the one minimizing positional imbalance
##      over the 15+ day game so every player gets fair early, mid, and late turns!
func _scramble_daily_order() -> void:
	var alive := _living_indices()
	if alive.size() <= 1:
		turn_order = alive.duplicate()
		turn_pos = 0
		return

	var best: Array = []
	var best_score := INF
	var n := alive.size()
	for _attempt in 48:
		var cand := alive.duplicate()
		# Fisher-Yates shuffle with deterministic _rng
		for i in range(n - 1, 0, -1):
			var j := _rng.randi() % (i + 1)
			var tmp = cand[i]
			cand[i] = cand[j]
			cand[j] = tmp
		# Fix any fixed-point collision with yesterday's slot!
		var ok := true
		for s in n:
			var pidx: int = int(cand[s])
			if int(prev_slot.get(pidx, -1)) == s:
				var swapped := false
				for k in n:
					if k != s and int(prev_slot.get(int(cand[k]), -1)) != s and int(prev_slot.get(pidx, -1)) != k:
						var t2 = cand[s]
						cand[s] = cand[k]
						cand[k] = t2
						swapped = true
						break
				if not swapped:
					ok = false
					break
		if not ok:
			continue
		# Evaluate long-run positional fairness variance
		var avg := 0.0
		var totals: Array = []
		for s in n:
			var val := float(int(slot_sum.get(int(cand[s]), 0)) + s)
			totals.append(val)
			avg += val
		avg /= float(n)
		var variance := 0.0
		for v in totals:
			var d := float(v) - avg
			variance += d * d
		# Tiny noise tie-breaker so Day 1 is genuinely unpredictable
		variance += _rng.randf() * 0.25
		if variance < best_score:
			best_score = variance
			best = cand

	if best.is_empty():
		# Guaranteed cyclic shift derangement fallback!
		best = alive.duplicate()
		var first = best.pop_front()
		best.append(first)
	turn_order = best
	turn_pos = 0
	for s in turn_order.size():
		var pidx: int = int(turn_order[s])
		prev_slot[pidx] = s
		slot_sum[pidx] = int(slot_sum.get(pidx, 0)) + s


func _active_pidx() -> int:
	if phase == "draft_passive":
		return clampi(_draft_idx, 0, maxi(0, players.size() - 1))
	if phase == "parachute":
		if _drop_pos < _drop_order.size():
			return int(_drop_order[_drop_pos])
	if phase == "mid_passive" and _mid_passive_pidx >= 0:
		return _mid_passive_pidx
	if phase == "supply_drop" and _supply_drop_pidx >= 0:
		return _supply_drop_pidx
	if phase == "tribal_council" and _tribal_step == "vote":
		var alive := _living_indices()
		if _tribal_voter_pos < alive.size():
			return int(alive[_tribal_voter_pos])
	if phase == "ghost_turn" and _ghost_pos < _ghost_queue.size():
		return int(_ghost_queue[_ghost_pos])
	if phase == "jury_vote" and _jury_pos < _jury_queue.size():
		return int(_jury_queue[_jury_pos])
	if phase in ["encounter", "encounter_q", "encounter_res"] and not _cur_enc_players.is_empty():
		return int(_cur_enc_players[0])
	if turn_pos < turn_order.size():
		return int(turn_order[turn_pos])
	var alive2 := _living_indices()
	return int(alive2[0]) if not alive2.is_empty() else 0


func rescue_score(p: Dictionary) -> int:
	return int(p.get("trivia_ok", 0)) * 2 + int(p.get("helped_others", 0)) + int(p.get("jury_votes", 0)) * 2


func _has_passive(p: Dictionary, pid: String) -> bool:
	return pid in (p["passives"] as Array)


func _max_bag(p: Dictionary) -> int:
	return 7 if _has_passive(p, "satchel") else 5


func _give_passive(p: Dictionary, pa: Dictionary) -> void:
	var pid := str(pa["id"])
	if not (pid in (p["passives"] as Array)):
		(p["passives"] as Array).append(pid)
	if pid == "heart_locket":
		p["max_hp"] = int(p["max_hp"]) + 2
		p["hp"] = mini(int(p["max_hp"]), int(p["hp"]) + 2)
	p["mood"] = CAST.HAPPY
	p["mood_t"] = 0.0


func _give_item(p: Dictionary, it: Dictionary) -> bool:
	var inv: Array = p["items"]
	if inv.size() >= _max_bag(p):
		# Auto-replace lowest-value +1 food if bag is full and new item is stronger!
		for i in inv.size():
			if str(inv[i].get("kind", "")) == "food" and int(inv[i].get("heal", 1)) == 1:
				inv[i] = it
				return true
		return false
	inv.append(it)
	return true


func _heal_player(p: Dictionary, amt: int) -> int:
	if not bool(p["alive"]) or amt <= 0:
		return 0
	var old_hp: int = int(p["hp"])
	p["hp"] = mini(int(p["max_hp"]), old_hp + amt)
	if int(p["hp"]) > old_hp:
		p["mood"] = CAST.HAPPY
		p["mood_t"] = 0.0
		_spawn_popup(str(p.get("node", "")), "+%d HP!" % (int(p["hp"]) - old_hp), P.MINT)
	return int(p["hp"]) - old_hp


func _damage_player(p: Dictionary, base_dmg: int, atk_type: String = "none", node_id: String = "") -> Dictionary:
	if not bool(p["alive"]) or base_dmg <= 0:
		return {"taken": 0, "blocked": ""}
	if bool(p["idol_safe"]):
		return {"taken": 0, "blocked": "Hidden Immunity Idol"}
	if bool(p["smoke_safe"]):
		return {"taken": 0, "blocked": "Smoke Bomb"}
	var def := 0
	var reasons: Array = []
	if atk_type == "animal" and _has_passive(p, "animal_vest"):
		def += 1
		reasons.append("Bramble Vest -1")
	if atk_type == "weather" and _has_passive(p, "poncho"):
		def += 1
		reasons.append("Poncho -1")
	if atk_type == "mystery" and _has_passive(p, "firefly_crown"):
		def += 1
		reasons.append("Firefly Headband -1")
	if node_id != "" and bool(_node_flares.get(node_id, false)):
		def += 2
		reasons.append("Signal Flare -2")
	var taken := maxi(0, base_dmg - def)
	p["hp"] = maxi(0, int(p["hp"]) - taken)
	if int(p["hp"]) > 0:
		p["min_hp_seen"] = mini(int(p.get("min_hp_seen", 8)), int(p["hp"]))
	if int(p["hp"]) <= 0:
		p["alive"] = false
		p["mood"] = CAST.SAD
		p["mood_t"] = 0.0
		_spawn_popup(str(p.get("node", "")), "FALLEN!", P.ROSE)
		_log_event("FALLEN", "%s succumbed to the island at %s." % [p["nick"], MAP.node_name(str(p.get("node", "")))])
		_shake_t = 0.25
		_shake_amp = 9.0
	elif taken > 0:
		p["mood"] = CAST.SCARED
		p["mood_t"] = 0.0
		_spawn_popup(str(p.get("node", "")), "-%d HP" % taken, P.ROSE)
	return {"taken": taken, "blocked": ", ".join(reasons)}


func _allies_at_node(pidx: int) -> Array:
	var me: Dictionary = players[pidx]
	var out: Array = []
	for i in players.size():
		if i != pidx and bool(players[i]["alive"]) and str(players[i]["node"]) == str(me["node"]):
			out.append(i)
	return out


# =================================================================== Phase Progression Transitions

func _pick_draft_passive(choice_i: int) -> void:
	var p: Dictionary = players[_draft_idx]
	_give_passive(p, _draft_pair[choice_i])
	_sfx.play("pop", -2.0)
	_draft_idx += 1
	if _draft_idx >= players.size():
		# Everyone has their passive + Parachute -> PLANE EXPLODES!!
		phase = "crash"
		_crash_t = 0.0
		_sfx.play("nope", -2.0)
		for pl in players:
			pl["mood"] = CAST.SCARED
			pl["mood_t"] = 0.0
	else:
		_draft_pair = ITEMS.deal_two_passives(_rng)
	_kb_btn = 0


func _begin_parachute_drop() -> void:
	_drop_order.clear()
	for i in players.size():
		_drop_order.append(i)
	for i in range(_drop_order.size() - 1, 0, -1):
		var j := _rng.randi() % (i + 1)
		var tmp = _drop_order[i]
		_drop_order[i] = _drop_order[j]
		_drop_order[j] = tmp
	_drop_pos = 0
	_prep_next_drop()
	phase = "parachute"
	_kb_btn = 0


func _prep_next_drop() -> void:
	_drop_pt = MAP.random_drop_point(_rng)
	_drop_choices = MAP.closest_three(_drop_pt)


func _land_on_node(node_id: String) -> void:
	var pidx: int = int(_drop_order[_drop_pos])
	var p: Dictionary = players[pidx]
	p["node"] = node_id
	# Random starting HP between 4 and 8 (out of 8 base, +2 if Heartwood Locket!)
	var base_start := _rng.randi_range(4, 8)
	var bonus_max := int(p["max_hp"]) - 8
	p["hp"] = clampi(base_start + bonus_max, 4, int(p["max_hp"]))
	p["min_hp_seen"] = int(p["hp"])
	_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(node_id)), P.BUTTER, 12)
	p["mood"] = CAST.HAPPY if base_start >= 7 else CAST.SCARED
	p["mood_t"] = 0.0
	_sfx.play("pop", -3.0)
	_drop_pos += 1
	if _drop_pos >= _drop_order.size():
		_drop_pt = Vector2(-1, -1)
		_drop_choices.clear()
		_begin_day(1)
	else:
		_prep_next_drop()
	_kb_btn = 0


func _begin_day(d: int) -> void:
	day = d
	_node_flares.clear()
	for p in players:
		p["smoke_safe"] = false
		p["idol_safe"] = false
		p["ate_today"] = false
	if _living_indices().is_empty():
		_trigger_finale()
		return

	# Check Day 15+ Rescue Escape Conditions first!
	if day >= 15 and not scenario.is_empty():
		var esc := _evaluate_rescue()
		if not esc.is_empty() or day >= 20 or str(scenario["id"]) in ["divided_tribes", "limited_chopper"]:
			_trigger_finale()
			return

	# Day 7 Golden Survivor Supply Drop lands at Emerald Falls!
	if day == 7:
		supply_drop_node = "misty_falls"

	# Volcano Eruption Scenario: every 2 days starting Day 6, an outer node floods with lava!
	if not scenario.is_empty() and str(scenario["id"]) == "volcano_eruption" and day >= 6 and day % 2 == 0:
		var order := ["volcano_rim", "dharma_bunker", "tide_pools", "coral_reef", "ancient_temple", "banyan_canopy", "signal_cliff"]
		for nid in order:
			if not scorched_nodes.has(nid):
				scorched_nodes[nid] = true
				break

	_scramble_daily_order()

	# DAY 5 DRAMATIC HOUSE-ON-THE-HILL RESCUE SCENARIO REVEAL!!
	if day == 5 and scenario.is_empty():
		scenario = ENC.pick_scenario(_living_indices().size(), _rng)
		_setup_scenario_roles()
		phase = "day5_reveal"
		_log_event("RESCUE", "Day 5 Twist Revealed: %s!" % str(scenario["name"]))
		save_autosave()
		_sfx.play("organ", -3.0)
		_kb_btn = 0
		return

	phase = "morning"
	save_autosave()
	_kb_btn = 0


func _setup_scenario_roles() -> void:
	var sid := str(scenario.get("id", ""))
	if sid == "divided_tribes":
		var alive := _living_indices()
		for i in alive.size():
			players[int(alive[i])]["tribe"] = "coral" if i % 2 == 0 else "mint"


func _begin_move_for_turn() -> void:
	while turn_pos < turn_order.size() and not bool(players[int(turn_order[turn_pos])]["alive"]):
		turn_pos += 1
	if turn_pos >= turn_order.size():
		# All living players moved & foraged -> GLORIOUS SUNSET CAMP PHASE!
		turn_pos = 0
		_begin_camp_for_turn()
		return
	var p: Dictionary = players[int(turn_order[turn_pos])]
	var steps := 2 if (_has_passive(p, "running_shoes") or (p["mods"] as Dictionary).has("adrenaline")) else 1
	_reachable = MAP.reachable_from(str(p["node"]), steps)
	inspect_p = -1
	phase = "move"
	_kb_btn = 0


func _confirm_move(node_id: String, instant_forage: bool = false) -> void:
	var pidx := int(turn_order[turn_pos])
	var p: Dictionary = players[pidx]
	var prev_node := str(p["node"])
	p["node"] = node_id
	p["mood"] = CAST.WALK
	p["mood_t"] = 0.0
	_sfx.play("tick", -4.0)
	var moved := prev_node != "" and prev_node != node_id
	if moved:
		_start_hop_anim(pidx, prev_node, node_id)
	# Immediately draw FORAGE loot using this node's Biome Loot Specialty (or planted Bluff Tart!)
	if _node_bait.has(node_id):
		_forage_first_item = ITEMS.make_trapped_tart(str(_node_bait[node_id]))
		_node_bait.erase(node_id)
	else:
		_forage_first_item = ITEMS.draw_active_item_for_biome(_rng, MAP.node_biome(node_id))
	_give_item(p, _forage_first_item)
	_forage_second_item = {}
	_forage_note = ""
	_q_rerolled = false
	_load_fresh_question(p)
	if not instant_forage and moved and DisplayServer.get_name() != "headless":
		phase = "move_hop"
		_pending_forage_t = 0.68
	else:
		phase = "forage_q"
	_kb_btn = 0


func _load_fresh_question(p: Dictionary) -> void:
	var draw_arr: Array = bank.draw(1)
	if draw_arr.is_empty():
		_cur_q = {"id": "fallback", "question": "Which vitamin is synthesized in human skin upon UVB sunlight exposure?",
			"choices": ["Vitamin D", "Vitamin C", "Vitamin B12", "Vitamin K"], "correct_index": 0, "answer": "Vitamin D", "explanation": ""}
	else:
		_cur_q = draw_arr[0]
	_q_picked = -1
	_q_eliminated.clear()
	if bool(p.get("codex_ready", false)):
		p["codex_ready"] = false
		var cidx := int(_cur_q.get("correct_index", 0))
		var wrongs: Array = []
		for ci in 4:
			if ci != cidx:
				wrongs.append(ci)
		wrongs.shuffle()
		_q_eliminated = [wrongs[0], wrongs[1]]


func _answer_forage_q(ci: int) -> void:
	var pidx := int(turn_order[turn_pos])
	var p: Dictionary = players[pidx]
	_q_picked = ci
	var choices: Array = _cur_q.get("choices", [])
	var cidx := int(_cur_q.get("correct_index", 0))
	var correct := (ci == cidx)
	var picked_txt := str(choices[ci]) if ci >= 0 and ci < choices.size() else ""
	var correct_txt := str(choices[cidx]) if cidx >= 0 and cidx < choices.size() else str(_cur_q.get("answer", ""))
	if str(_cur_q.get("id", "")) != "fallback":
		bank.record_answer(str(_cur_q.get("id", "")), picked_txt, correct_txt)
	p["trivia_total"] = int(p["trivia_total"]) + 1
	if correct:
		p["trivia_ok"] = int(p["trivia_ok"]) + 1
		p["trivia_streak"] = int(p["trivia_streak"]) + 1
		_forage_second_item = ITEMS.draw_active_item_for_biome(_rng, MAP.node_biome(str(p["node"])))
		_give_item(p, _forage_second_item)
		_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(str(p["node"]))), P.MINT, 18)
		p["mood"] = CAST.HAPPY
		p["mood_t"] = 0.0
		_sfx.play("pop", -2.0)
		var extras: Array = []
		if int(p["trivia_streak"]) >= 3:
			extras.append("Hot Streak x%d!" % int(p["trivia_streak"]))
		# Scout's Beret solo bonus!
		if _has_passive(p, "compass_pin") and _allies_at_node(pidx).is_empty():
			if _heal_player(p, 1) > 0:
				extras.append("Scout's Beret +1 HP!")
		# Day-5 Scenario Progress from Correct Forage Trivia!
		var sc_msg := _apply_scenario_trivia_progress(pidx)
		if sc_msg != "":
			extras.append(sc_msg)
		_forage_note = "CORRECT! Bonus item: %s!%s" % [str(_forage_second_item["name"]), ("  •  " + " ".join(extras)) if not extras.is_empty() else ""]
	else:
		p["trivia_streak"] = 0
		p["mood"] = CAST.SAD
		p["mood_t"] = 0.0
		_sfx.play("sad", -4.0)
		var ans_s := str(choices[cidx]) if cidx >= 0 and cidx < choices.size() else str(_cur_q.get("answer", ""))
		if day >= 6 and bool(p["alive"]):
			var miss_dmg := 2 if day >= 11 else 1
			var scrape := _damage_player(p, miss_dmg, "none", "")
			var sc_s := " %s foraging mishap cost -%d HP!" % [("FINAL STRETCH" if day >= 11 else "Deep-island"), int(scrape["taken"])] if int(scrape["taken"]) > 0 else ""
			_forage_note = "Missed! Correct answer: %s.%s You still keep %s!" % [ans_s, sc_s, str(_forage_first_item["name"])]
		else:
			_forage_note = "Missed! Correct answer: %s. You still keep %s!" % [ans_s, str(_forage_first_item["name"])]
	phase = "forage_res"
	_kb_btn = 0


func _apply_scenario_trivia_progress(pidx: int) -> String:
	if scenario.is_empty():
		return ""
	var p: Dictionary = players[pidx]
	var sid := str(scenario["id"])
	var nid := str(p["node"])
	match sid:
		"signal_beacons":
			if nid in (scenario["target_nodes"] as Array) and not lit_beacons.has(nid):
				lit_beacons[nid] = true
				scenario_progress = lit_beacons.size()
				return "SIGNAL BEACON LIT AT %s (%d/3)!" % [MAP.node_name(nid).to_upper(), scenario_progress]
		"divided_tribes":
			var tr := str(p["tribe"])
			if tr != "":
				var pts := 2 if nid in ["ancient_temple", "dharma_bunker"] else 1
				tribe_stars[tr] = int(tribe_stars.get(tr, 0)) + pts
				return "+%d %s TRIBE STAR!" % [pts, tr.to_upper()]
		"hatch_protocol":
			if nid in (scenario["target_nodes"] as Array):
				scenario_progress += 1
				lit_beacons[nid] = true
				return "DHARMA CODE ENTERED (%d/%d)!" % [scenario_progress, int(scenario["goal_count"])]
		"golden_idols":
			if nid in (scenario["target_nodes"] as Array) and not bool(p["has_idol_relic"]):
				p["has_idol_relic"] = true
				lit_beacons[nid] = true
				scenario_progress += 1
				return "CLAIMED ANCIENT GOLDEN IDOL!"
		"limited_chopper":
			if nid in (scenario["target_nodes"] as Array):
				scenario_progress += 1
				lit_beacons[nid] = true
				return "CHOPPER FUEL CELL LOADED (%d/%d)!" % [scenario_progress, int(scenario["goal_count"])]
	return ""


func _finish_forage_step() -> void:
	var pidx := int(turn_order[turn_pos])
	var p: Dictionary = players[pidx]
	# Check Day 7 Golden Survivor Supply Drop!
	if supply_drop_node != "" and str(p["node"]) == supply_drop_node:
		supply_drop_node = ""
		_supply_drop_pidx = pidx
		phase = "supply_drop"
		_sfx.play("organ", -4.0)
		_kb_btn = 0
		return
	# Check secret Mid-Game 2nd Passive Discovery (independently between Day 4 and Day 8!)
	if not bool(p["mid_passive_done"]) and day >= int(p["mid_passive_day"]) and (p["passives"] as Array).size() < 2:
		p["mid_passive_done"] = true
		_mid_passive_pidx = pidx
		_mid_passive_pair = ITEMS.deal_two_passives(_rng, p["passives"])
		phase = "mid_passive"
		_sfx.play("organ", -5.0)
		_kb_btn = 0
		return
	turn_pos += 1
	_begin_move_for_turn()


func _resolve_supply_drop(share_all: bool) -> void:
	var p: Dictionary = players[_supply_drop_pidx]
	if share_all:
		for pl in players:
			if bool(pl["alive"]):
				_heal_player(pl, 1)
				pl["ate_today"] = true
				_give_item(pl, ITEMS.draw_active_item(_rng))
		p["helped_others"] = int(p["helped_others"]) + 3
		_log_event("HERO", "%s shared the Day 7 Supply Drop with the entire island!" % p["nick"])
		_spawn_sparks(Vector2(800, 420), P.MINT, 24)
		_sfx.play("pop", -2.0)
	else:
		_heal_player(p, 3)
		p["ate_today"] = true
		p["betrayals"] = int(p.get("betrayals", 0)) + 1
		for sp in ITEMS.SPECIALS:
			if str(sp["id"]) == "immunity_idol":
				_give_item(p, (sp as Dictionary).duplicate(true))
				break
		_log_event("BETRAYAL", "%s hoarded the Day 7 Supply Drop (+3 HP & Hidden Immunity Idol)!" % p["nick"])
		_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(str(p["node"]))), P.BUTTER, 22)
		_sfx.play("organ", -4.0)
	_supply_drop_pidx = -1
	# Still check mid-game passive crate for this player!
	if not bool(p["mid_passive_done"]) and day >= int(p["mid_passive_day"]) and (p["passives"] as Array).size() < 2:
		p["mid_passive_done"] = true
		_mid_passive_pidx = int(turn_order[turn_pos])
		_mid_passive_pair = ITEMS.deal_two_passives(_rng, p["passives"])
		phase = "mid_passive"
		_kb_btn = 0
		return
	turn_pos += 1
	_begin_move_for_turn()


func _pick_mid_passive(choice_i: int) -> void:
	var p: Dictionary = players[_mid_passive_pidx]
	_give_passive(p, _mid_passive_pair[choice_i])
	_sfx.play("pop", -2.0)
	_mid_passive_pidx = -1
	turn_pos += 1
	_begin_move_for_turn()


# =================================================================== Sunset Camp Phase

func _begin_camp_for_turn() -> void:
	while turn_pos < turn_order.size() and not bool(players[int(turn_order[turn_pos])]["alive"]):
		turn_pos += 1
	if turn_pos >= turn_order.size():
		# Day 10 SURVIVOR TRIBAL COUNCIL (when >= 3 living players)!
		if day == 10 and not _tribal_done and _living_indices().size() >= 3:
			_begin_tribal_council()
			return
		_begin_night()
		return
	_camp_target_item_idx = -1
	_camp_log = "Click a card in your hand below to play, or End Turn."
	inspect_p = -1
	phase = "camp"
	_kb_btn = 0


func _gift_camp_item(inv_idx: int, target_pidx: int) -> void:
	var pidx := int(turn_order[turn_pos])
	var p: Dictionary = players[pidx]
	var inv: Array = p["items"]
	if inv_idx < 0 or inv_idx >= inv.size() or target_pidx < 0 or target_pidx >= players.size():
		return
	var tp: Dictionary = players[target_pidx]
	if (tp["items"] as Array).size() >= _max_bag(tp):
		_camp_log = "%s's bag is full (%d/%d)!" % [tp["nick"], (tp["items"] as Array).size(), _max_bag(tp)]
		_camp_target_item_idx = -1
		return
	var it: Dictionary = inv.pop_at(inv_idx)
	(tp["items"] as Array).append(it)
	p["helped_others"] = int(p["helped_others"]) + 1
	tp["mood"] = CAST.HAPPY
	tp["mood_t"] = 0.0
	_camp_log = "%s gifted %s straight into %s's bag!" % [p["nick"], it["name"], tp["nick"]]
	_log_event("HERO", "%s gifted %s to %s at %s." % [p["nick"], it["name"], tp["nick"], MAP.node_name(str(p["node"]))])
	_spawn_popup(str(p["node"]), "GIFTED!", P.LAVENDER)
	_sfx.play("pop", -3.0)
	_camp_target_item_idx = -1


func _use_bluff_tart(inv_idx: int, target_pidx: int) -> void:
	var pidx := int(turn_order[turn_pos])
	var p: Dictionary = players[pidx]
	var inv: Array = p["items"]
	if inv_idx < 0 or inv_idx >= inv.size():
		return
	var tart := ITEMS.make_trapped_tart(str(p["nick"]))
	if target_pidx < 0:
		inv.remove_at(inv_idx)
		_node_bait[str(p["node"])] = str(p["nick"])
		_camp_log = "%s left a suspiciously delicious 'Golden Mango Tart' as bait at %s..." % [p["nick"], MAP.node_name(str(p["node"]))]
		_sfx.play("poof", -4.0)
	else:
		var tp: Dictionary = players[target_pidx]
		if (tp["items"] as Array).size() >= _max_bag(tp):
			_camp_log = "%s's bag is full — couldn't slip the tart!" % tp["nick"]
			_camp_target_item_idx = -1
			return
		inv.remove_at(inv_idx)
		(tp["items"] as Array).append(tart)
		_camp_log = "%s generously handed %s a 'Golden Mango Tart (+3 HP)'!" % [p["nick"], tp["nick"]]
		_sfx.play("pop", -3.0)
	_camp_target_item_idx = -1


func _use_camp_item(inv_idx: int, target_pidx: int = -1) -> void:
	var pidx := int(turn_order[turn_pos])
	var p: Dictionary = players[pidx]
	var inv: Array = p["items"]
	if inv_idx < 0 or inv_idx >= inv.size():
		return
	var it: Dictionary = inv[inv_idx]
	var kind := str(it.get("kind", ""))
	var iid := str(it.get("id", ""))
	var allies := _allies_at_node(pidx)

	# Food: eat self OR share with ally at same node (watch out for disguised Poisoned Mango Tarts!)
	if kind == "food":
		var tp: Dictionary = players[target_pidx] if target_pidx >= 0 else p
		inv.remove_at(inv_idx)
		if bool(it.get("trapped", false)):
			var pr := _damage_player(tp, 2, "none", "")
			tp["got_poisoned"] = int(tp.get("got_poisoned", 0)) + 1
			if bool(tp["alive"]):
				(tp["mods"] as Dictionary)["poisoned"] = 2
				tp["mood"] = CAST.POISONED
				tp["mood_t"] = 0.0
			var who := str(it.get("planter", "someone"))
			for pl in players:
				if str(pl["nick"]) == who:
					pl["betrayals"] = int(pl.get("betrayals", 0)) + 2
			_camp_log = "BLUFF SPRUNG!! %s's Golden Mango Tart was POISONED! %s took -%d HP & Poisoned!" % [who, tp["nick"], int(pr["taken"])]
			_log_event("POISON", "%s bit into %s's disguised Poisoned Mango Tart (-%d HP)!" % [tp["nick"], who, int(pr["taken"])])
			_spawn_popup(str(tp["node"]), "POISONED!", P.ROSE)
			_shake_t = 0.30
			_shake_amp = 10.0
			_sfx.play("sad", -3.0)
			_camp_target_item_idx = -1
			return
		var base_h := int(it.get("heal", 1))
		var diet := str(it.get("diet", "veg"))
		var bonus := 1 if ((diet == "veg" and _has_passive(tp, "veg_hat")) or (diet == "meat" and _has_passive(tp, "meat_scarf"))) else 0
		var gained := _heal_player(tp, base_h + bonus)
		tp["ate_today"] = true
		p["food_eaten"] = int(p["food_eaten"]) + 1
		if target_pidx >= 0 and target_pidx != pidx:
			p["helped_others"] = int(p["helped_others"]) + 1
			_camp_log = "%s fed %s to %s (+%d HP%s — Well Fed!)" % [p["nick"], it["name"], tp["nick"], gained, (" incl. passive!" if bonus > 0 else "")]
		else:
			_camp_log = "%s ate %s (+%d HP%s — Well Fed!)" % [p["nick"], it["name"], gained, (" incl. passive!" if bonus > 0 else "")]
		_sfx.play("pop", -3.0)
		_camp_target_item_idx = -1
		return

	# Special Tactical Items!
	match iid:
		"martyr_vial":
			if allies.is_empty():
				_camp_log = "Nobody else is at your node to receive Martyr's Vial!"
				return
			if int(p["hp"]) <= 1:
				_camp_log = "You need at least 2 HP to sacrifice 1 HP with Martyr's Vial!"
				return
			var tid := target_pidx if target_pidx >= 0 else int(allies[0])
			var tp: Dictionary = players[tid]
			p["hp"] = int(p["hp"]) - 1
			var g := _heal_player(tp, 3)
			inv.remove_at(inv_idx)
			p["helped_others"] = int(p["helped_others"]) + 2
			_camp_log = "%s sacrificed 1 HP to heal %s by +%d HP!" % [p["nick"], tp["nick"], g]
			_log_event("HERO", "%s used Martyr's Vial (-1 HP) to heal %s (+%d HP)!" % [p["nick"], tp["nick"], g])
		"heartwood_sac":
			if allies.is_empty():
				_camp_log = "Nobody else is at your node for Heartwood Sacrifice!"
				return
			p["max_hp"] = maxi(2, int(p["max_hp"]) - 1)
			p["hp"] = mini(int(p["hp"]), int(p["max_hp"]))
			for aid in allies:
				var ap: Dictionary = players[int(aid)]
				ap["max_hp"] = int(ap["max_hp"]) + 1
				ap["hp"] = mini(int(ap["max_hp"]), int(ap["hp"]) + 1)
				ap["mood"] = CAST.IN_LOVE
				ap["mood_t"] = 0.0
			inv.remove_at(inv_idx)
			p["helped_others"] = int(p["helped_others"]) + allies.size() * 2
			_camp_log = "%s gave 1 MAX HP permanently so ALL %d allies gained +1 MAX HP!" % [p["nick"], allies.size()]
			_log_event("HERO", "%s made a Heartwood Sacrifice (-1 Max HP) to boost %d allies!" % [p["nick"], allies.size()])
		"talisman_falls", "talisman_bluffs", "talisman_bunker":
			var dest := str(it.get("tp_node", "misty_falls"))
			var old_n := str(p["node"])
			p["node"] = dest
			p["mood"] = CAST.HAPPY
			p["mood_t"] = 0.0
			_start_hop_anim(pidx, old_n, dest)
			_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(dest)), P.MINT, 16)
			_camp_log = "%s shimmered through the reusable Talisman straight to %s!" % [p["nick"], MAP.node_name(dest)]
		"signal_flare":
			var nid := str(p["node"])
			_node_flares[nid] = true
			inv.remove_at(inv_idx)
			var extra_s := ""
			if not scenario.is_empty() and str(scenario["id"]) == "signal_beacons" and nid in (scenario["target_nodes"] as Array) and not lit_beacons.has(nid):
				lit_beacons[nid] = true
				scenario_progress = lit_beacons.size()
				extra_s = " & LIT SIGNAL BEACON (%d/3)!" % scenario_progress
			_camp_log = "%s fired a Signal Flare (+2 Def for everyone at %s tonight%s)!" % [p["nick"], MAP.node_name(nid), extra_s]
		"smoke_bomb":
			p["smoke_safe"] = true
			inv.remove_at(inv_idx)
			_camp_log = "%s prepped a Coconut Smoke Bomb — 0 encounter damage tonight!" % p["nick"]
		"immunity_idol":
			p["idol_safe"] = true
			inv.remove_at(inv_idx)
			_camp_log = "%s played a HIDDEN IMMUNITY IDOL! Total protection tonight!" % p["nick"]
		"miracle_poultice":
			var tid := target_pidx if target_pidx >= 0 else pidx
			var tp: Dictionary = players[tid]
			for bad in ["poisoned", "confused", "cursed"]:
				(tp["mods"] as Dictionary).erase(bad)
			_heal_player(tp, 1)
			inv.remove_at(inv_idx)
			_camp_log = "%s applied Miracle Poultice on %s (cured ailments & +1 HP)!" % [p["nick"], tp["nick"]]
		"scavenger_hook":
			if allies.is_empty():
				_camp_log = "Nobody else is at your node to steal from!"
				return
			var tid := target_pidx if target_pidx >= 0 else int(allies[0])
			var tp: Dictionary = players[tid]
			if bool(tp["idol_safe"]):
				inv.remove_at(inv_idx)
				_camp_log = "%s tried to steal from %s — BLOCKED by their Hidden Immunity Idol!" % [p["nick"], tp["nick"]]
			elif (tp["items"] as Array).is_empty():
				_camp_log = "%s's pockets are empty!" % tp["nick"]
				return
			else:
				var steal_i := _rng.randi() % (tp["items"] as Array).size()
				var stolen: Dictionary = (tp["items"] as Array).pop_at(steal_i)
				inv.remove_at(inv_idx)
				_give_item(p, stolen)
				p["steals"] = int(p["steals"]) + 1
				p["betrayals"] = int(p.get("betrayals", 0)) + 1
				tp["mood"] = CAST.FIGHT
				tp["mood_t"] = 0.0
				_camp_log = "%s swiped %s right out of %s's bag!" % [p["nick"], stolen["name"], tp["nick"]]
				_log_event("BETRAYAL", "%s stole %s from %s with a Scavenger's Hook!" % [p["nick"], stolen["name"], tp["nick"]])
				_spawn_popup(str(p["node"]), "STOLEN!", P.PEACH)
		"campfire_pot":
			var cnt := 1
			_heal_player(p, 2)
			p["ate_today"] = true
			for aid in allies:
				_heal_player(players[int(aid)], 2)
				players[int(aid)]["ate_today"] = true
				cnt += 1
			inv.remove_at(inv_idx)
			p["helped_others"] = int(p["helped_others"]) + allies.size()
			_camp_log = "%s simmered Sunset Campfire Pot — healed & fed %d survivor(s) (+2 HP)!" % [p["nick"], cnt]
		"poisoned_snack":
			_use_bluff_tart(inv_idx, target_pidx)
			return
		"trivia_codex":
			p["codex_ready"] = true
			inv.remove_at(inv_idx)
			_camp_log = "%s studied the Soggy Encyclopedia! 2 wrong choices eliminated on next Trivia!" % p["nick"]
	_sfx.play("pop", -3.0)
	_camp_target_item_idx = -1


# =================================================================== Day 10 Survivor Tribal Council!

func _begin_tribal_council() -> void:
	_tribal_done = true
	_tribal_votes.clear()
	_tribal_immune.clear()
	_tribal_lines.clear()
	_tribal_voter_pos = 0
	var has_idol_holder := false
	for pidx in _living_indices():
		for it in (players[int(pidx)]["items"] as Array):
			if str((it as Dictionary).get("id", "")) == "immunity_idol":
				has_idol_holder = true
				break
	_tribal_step = "idols" if has_idol_holder else "vote"
	phase = "tribal_council"
	_sfx.play("organ", -3.0)
	_kb_btn = 0


func _play_tribal_idol(pidx: int) -> void:
	var inv: Array = players[pidx]["items"]
	for i in inv.size():
		if str((inv[i] as Dictionary).get("id", "")) == "immunity_idol":
			inv.remove_at(i)
			_tribal_immune[pidx] = true
			players[pidx]["idol_safe"] = true
			players[pidx]["mood"] = CAST.HAPPY
			players[pidx]["mood_t"] = 0.0
			_sfx.play("pop", -2.0)
			return


func _cast_tribal_vote(target_pidx: int) -> void:
	var alive := _living_indices()
	if _tribal_voter_pos >= alive.size():
		return
	var voter := int(alive[_tribal_voter_pos])
	_tribal_votes[voter] = target_pidx
	_sfx.play("tick", -3.0)
	_tribal_voter_pos += 1
	if _tribal_voter_pos >= alive.size():
		_tally_tribal_votes()


func _tally_tribal_votes() -> void:
	var raw_counts := {}
	var valid_counts := {}
	for voter in _tribal_votes:
		var tgt := int(_tribal_votes[voter])
		raw_counts[tgt] = int(raw_counts.get(tgt, 0)) + 1
		if not bool(_tribal_immune.get(tgt, false)):
			valid_counts[tgt] = int(valid_counts.get(tgt, 0)) + 1

	for pidx in _tribal_immune:
		var blk := int(raw_counts.get(pidx, 0))
		if blk > 0:
			_tribal_lines.append("HIDDEN IMMUNITY IDOL!! %d vote(s) for %s — DOES NOT COUNT!!" % [blk, players[int(pidx)]["nick"]])
		else:
			_tribal_lines.append("%s played a Hidden Immunity Idol (0 votes negated, immune tonight!)." % players[int(pidx)]["nick"])

	var exiled := -1
	var top_v := -1
	for tgt in valid_counts:
		var c := int(valid_counts[tgt])
		if c > top_v or (c == top_v and exiled >= 0 and int(players[int(tgt)]["trivia_ok"]) < int(players[exiled]["trivia_ok"])):
			top_v = c
			exiled = int(tgt)

	if exiled >= 0:
		var ep: Dictionary = players[exiled]
		var old_n := str(ep["node"])
		ep["node"] = "volcano_rim"
		ep["hp"] = maxi(1, int(ep["hp"]) - 2)
		ep["min_hp_seen"] = mini(int(ep.get("min_hp_seen", 8)), int(ep["hp"]))
		ep["mood"] = CAST.SCARED
		ep["mood_t"] = 0.0
		_start_hop_anim(exiled, old_n, "volcano_rim")
		_spawn_popup("volcano_rim", "EXILED!", P.ROSE)
		_shake_t = 0.30
		_shake_amp = 10.0
		_log_event("TRIBAL", "Day 10 Tribal Council: %s was EXILED to Ember Caldera (%d vote%s)!" % [ep["nick"], top_v, ("s" if top_v != 1 else "")])
		_tribal_lines.append("THE TRIBE HAS SPOKEN: %s (%d vote%s) is EXILED to Ember Caldera (-2 HP)!" % [ep["nick"], top_v, ("s" if top_v != 1 else "")])
		for pidx in _living_indices():
			if int(pidx) != exiled:
				var fp: Dictionary = players[int(pidx)]
				_heal_player(fp, 2)
				fp["ate_today"] = true
		_tribal_lines.append("Everyone else enjoys the Tribal Feast (+2 HP & Well Fed)!")
	else:
		_tribal_lines.append("EVERY vote was blocked by Immunity Idols! Nobody is exiled — everyone gets +1 HP!")
		for pidx in _living_indices():
			_heal_player(players[int(pidx)], 1)
			players[int(pidx)]["ate_today"] = true
	_tribal_step = "result"
	_sfx.play("organ", -3.0)
	_kb_btn = 0


# =================================================================== Night Phase: Weather + Node Encounters

func _begin_night() -> void:
	weather = ENC.roll_weather(day, _rng, str(weather.get("id", "")))
	var w_lines: Array = [str(weather["desc"])]

	# Apply island-wide Weather, Second-Half Island Hunger (Days 6+), & start-of-night status ticks!
	var w_dmg := int(weather.get("dmg", 0))
	var w_biomes: Array = weather.get("biomes", [])
	for p in players:
		if not bool(p["alive"]):
			continue
		var nid := str(p["node"])
		var biome := MAP.node_biome(nid)
		# Volcano Sinking Island lava hazard!
		if bool(scorched_nodes.get(nid, false)):
			var res := _damage_player(p, 2, "weather", nid)
			if int(res["taken"]) > 0:
				w_lines.append("%s scorched on lava-flooded %s (-%d HP)!" % [p["nick"], MAP.node_name(nid), int(res["taken"])])
		# Positive weather boons
		if int(weather.get("heal_all", 0)) > 0:
			_heal_player(p, int(weather["heal_all"]))
		if bool(weather.get("coastal_bonus", false)) and biome in ["coast", "beach"]:
			_heal_player(p, 1)
		# Negative weather damage (Poncho + shelter checks!)
		if w_dmg > 0:
			var applies := w_biomes.is_empty() or (biome in w_biomes)
			if applies:
				var eff_dmg := w_dmg
				if str(weather["id"]) == "cyclone" and biome in ["jungle", "bunker"]:
					eff_dmg = maxi(0, eff_dmg - 1)
				var res := _damage_player(p, eff_dmg, "weather", nid)
				if int(res["taken"]) > 0:
					w_lines.append("%s took -%d Weather HP" % [p["nick"], int(res["taken"])])
				elif str(res["blocked"]) != "":
					w_lines.append("%s stayed dry (%s)!" % [p["nick"], res["blocked"]])
		# Second-Half Island Hunger (Days 6+): unfed survivors lose 1 HP overnight unless Blessed!
		if day >= 6 and bool(p["alive"]) and not bool(p["ate_today"]) and not (p["mods"] as Dictionary).has("blessed"):
			var hr := _damage_player(p, 1, "none", "")
			if int(hr["taken"]) > 0:
				w_lines.append("%s went hungry (-1 HP)" % p["nick"])
		# Final Stretch Exposure (Days 11+): relentless tropical fatigue (-1 Weather HP unless Poncho/Blessed/Idol)!
		if day >= 11 and bool(p["alive"]) and not (p["mods"] as Dictionary).has("blessed"):
			var ex := _damage_player(p, 1, "weather", nid)
			if int(ex["taken"]) > 0:
				w_lines.append("%s felt Final Stretch exposure (-1 HP)" % p["nick"])
		# Multi-day status modifier ticks
		var mods: Dictionary = p["mods"]
		for mk in mods.keys().duplicate():
			if mk == "poisoned":
				var pr := _damage_player(p, 1, "none", "")
				if int(pr["taken"]) > 0:
					w_lines.append("%s suffered -1 HP from Poison!" % p["nick"])
			elif mk == "cursed":
				var cr := _damage_player(p, 1, "mystery", "")
				if int(cr["taken"]) > 0:
					w_lines.append("%s suffered -1 HP from Cursed Idol!" % p["nick"])
			elif mk == "blessed":
				_heal_player(p, 1)
			mods[mk] = int(mods[mk]) - 1
			if int(mods[mk]) <= 0:
				mods.erase(mk)

	_weather_log = "  •  ".join(w_lines.slice(0, 5))
	# Collect every occupied node with >= 1 living survivor!
	_enc_nodes.clear()
	for n in MAP.NODES:
		var nid := str(n["id"])
		for p in players:
			if bool(p["alive"]) and str(p["node"]) == nid:
				_enc_nodes.append(nid)
				break
	_enc_node_pos = 0
	phase = "weather"
	_sfx.play("poof", -3.0)
	_kb_btn = 0


func _begin_ghost_turns_or_encounters() -> void:
	_ghost_queue = _ghost_indices()
	_ghost_pos = 0
	_ghost_power = ""
	if not _ghost_queue.is_empty() and not _living_indices().is_empty():
		phase = "ghost_turn"
		_sfx.play("poof", -4.0)
		_kb_btn = 0
		return
	_next_node_encounter()


func _apply_ghost_action(ghost_pidx: int, power: String, target_pidx: int) -> String:
	var gp: Dictionary = players[ghost_pidx]
	var msg := ""
	if power != "pass" and target_pidx >= 0 and target_pidx < players.size() and bool(players[target_pidx]["alive"]):
		var tp: Dictionary = players[target_pidx]
		var tnode := str(tp["node"])
		match power:
			"breeze":
				var g := _heal_player(tp, 1)
				tp["ate_today"] = true
				_spawn_popup(tnode, "GHOST +1 HP!", P.MINT)
				_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(tnode)), P.MINT, 14)
				msg = "Ghost %s sent a Guardian Breeze to %s (+%d HP & Well Fed)!" % [gp["nick"], tp["nick"], g]
				_log_event("GHOST", msg)
				_sfx.play("pop", -3.0)
			"haunt":
				var r := _damage_player(tp, 1, "mystery", tnode)
				if bool(tp["alive"]):
					(tp["mods"] as Dictionary)["confused"] = 1
				_spawn_popup(tnode, "HAUNTED!", P.LAVENDER)
				_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(tnode)), P.LAVENDER, 14)
				var blk := (" (%s)" % r["blocked"]) if str(r["blocked"]) != "" else ""
				msg = "Ghost %s haunted %s (-%d Mystery HP%s & Confused)!" % [gp["nick"], tp["nick"], int(r["taken"]), blk]
				_log_event("GHOST", msg)
				_sfx.play("sad", -4.0)
			"hint":
				tp["codex_ready"] = true
				_spawn_popup(tnode, "50/50 HINT!", P.BUTTER)
				_spawn_sparks(MAP.map_to_screen(MAP_RECT, MAP.node_pos(tnode)), P.BUTTER, 14)
				msg = "Ghost %s whispered a 50/50 Trivia Hint to %s!" % [gp["nick"], tp["nick"]]
				_log_event("GHOST", msg)
				_sfx.play("pop", -3.0)
	_ghost_power = ""
	_ghost_pos += 1
	if _ghost_pos >= _ghost_queue.size() or _living_indices().is_empty():
		_next_node_encounter()
	else:
		_kb_btn = 0
	return msg


func _cast_jury_vote(target_pidx: int) -> void:
	if _jury_pos >= _jury_queue.size():
		return
	var gidx := int(_jury_queue[_jury_pos])
	if target_pidx >= 0 and target_pidx < players.size() and bool(players[target_pidx]["alive"]):
		_jury_votes[gidx] = target_pidx
		players[target_pidx]["jury_votes"] = int(players[target_pidx].get("jury_votes", 0)) + 1
		_log_event("JURY", "Juror %s cast their Survivor Jury Vote for %s (+2 Rescue Score)!" % [players[gidx]["nick"], players[target_pidx]["nick"]])
		_spawn_sparks(Vector2(800, 360), P.BUTTER, 16)
		_sfx.play("pop", -2.0)
	_jury_pos += 1
	if _jury_pos >= _jury_queue.size():
		_trigger_finale(true)
	else:
		_kb_btn = 0


func _next_node_encounter() -> void:
	while _enc_node_pos < _enc_nodes.size():
		var nid := str(_enc_nodes[_enc_node_pos])
		_cur_enc_players.clear()
		for i in players.size():
			if bool(players[i]["alive"]) and str(players[i]["node"]) == nid:
				_cur_enc_players.append(i)
		if not _cur_enc_players.is_empty():
			_cur_enc_node = nid
			var biome := MAP.node_biome(nid)
			_cur_enc = ENC.pick_encounter(biome, day, _cur_enc_players.size(), str(weather.get("id", "")), _rng, _recent_encs)
			_recent_encs.append(str(_cur_enc["id"]))
			if _recent_encs.size() > 14:
				_recent_encs.pop_front()
			_enc_res_lines.clear()
			# Snappy 1-Step Hazards & Boons: resolve immediately on the spot with flavor + outcome on ONE card!
			# Trivia Trials & Strategic Dilemmas stay full interactive modals!
			var kind := str(_cur_enc.get("kind", "hazard"))
			if kind in ["hazard", "boon"]:
				_begin_encounter_action()
				return
			phase = "encounter"
			_kb_btn = 0
			return
		_enc_node_pos += 1
	# All occupied nodes resolved -> DAWN OF NEXT DAY!
	_begin_day(day + 1)


func _begin_encounter_action() -> void:
	var kind := str(_cur_enc.get("kind", "hazard"))
	if kind == "trivia":
		_load_fresh_question(players[int(_cur_enc_players[0])])
		phase = "encounter_q"
		_kb_btn = 0
		return
	elif kind == "hazard":
		var dmg := int(_cur_enc.get("dmg", 1)) + (1 if day >= 11 else 0)
		var atk := str(_cur_enc.get("attack_type", "none"))
		var mod := str(_cur_enc.get("mod", ""))
		for pidx in _cur_enc_players:
			var p: Dictionary = players[int(pidx)]
			var r := _damage_player(p, dmg, atk, _cur_enc_node)
			if int(r["taken"]) > 0:
				var extra := ""
				if mod != "" and bool(p["alive"]):
					(p["mods"] as Dictionary)[mod] = 2
					extra = " & %s!" % mod.capitalize()
				_enc_res_lines.append("%s took -%d HP%s%s" % [p["nick"], int(r["taken"]), (" (%s)" % r["blocked"] if str(r["blocked"]) != "" else ""), extra])
			else:
				_enc_res_lines.append("%s avoided all damage! (%s)" % [p["nick"], str(r["blocked"]) if str(r["blocked"]) != "" else "Safe"])
		_sfx.play("sad", -4.0)
	elif kind == "boon":
		var hl := int(_cur_enc.get("heal", 0))
		var rew := int(_cur_enc.get("reward_items", 0))
		var mod := str(_cur_enc.get("mod", ""))
		var cosm := str(_cur_enc.get("cosmetic", ""))
		for pidx in _cur_enc_players:
			var p: Dictionary = players[int(pidx)]
			var parts: Array = []
			if hl > 0:
				parts.append("+%d HP" % _heal_player(p, hl))
			for _k in rew:
				var it := ITEMS.draw_active_item(_rng)
				_give_item(p, it)
				parts.append(str(it["name"]))
			if mod != "":
				(p["mods"] as Dictionary)[mod] = 2
				parts.append(mod.capitalize())
			if cosm != "" and not (cosm in (p["cosmetics"] as Array)):
				(p["cosmetics"] as Array).append(cosm)
				parts.append("Badge: " + cosm)
			_enc_res_lines.append("%s gained: %s!" % [p["nick"], ", ".join(parts)])
		_sfx.play("pop", -2.0)
	phase = "encounter_res"
	_kb_btn = 0


func _resolve_dilemma_choice(ci: int) -> void:
	var chs: Array = _cur_enc.get("choices", [])
	if ci < 0 or ci >= chs.size():
		return
	var ch: Dictionary = chs[ci]
	var ck := str(ch.get("kind", "safe"))
	for pidx in _cur_enc_players:
		var p: Dictionary = players[int(pidx)]
		match ck:
			"safe":
				_enc_res_lines.append("%s played it safe (0 HP lost)." % p["nick"])
			"share_items", "free_loot":
				var it := ITEMS.draw_active_item(_rng)
				_give_item(p, it)
				_enc_res_lines.append("%s collected %s!" % [p["nick"], it["name"]])
			"blessing":
				var g := _heal_player(p, int(ch.get("heal", 1)))
				var csm := str(ch.get("cosmetic", ""))
				if csm != "" and not (csm in (p["cosmetics"] as Array)):
					(p["cosmetics"] as Array).append(csm)
				var md := str(ch.get("mod", ""))
				if md != "":
					(p["mods"] as Dictionary)[md] = 2
				_enc_res_lines.append("%s felt restored (+%d HP%s)!" % [p["nick"], g, (" • " + csm) if csm != "" else ""])
			"gamble_loot":
				if _rng.randf() < 0.58:
					var names: Array = []
					for _k in int(ch.get("val", 2)):
						var it := ITEMS.draw_active_item(_rng)
						_give_item(p, it)
						names.append(str(it["name"]))
					_enc_res_lines.append("%s struck gold: %s!" % [p["nick"], ", ".join(names)])
				else:
					var r := _damage_player(p, int(ch.get("fail_dmg", 2)), str(ch.get("atk", "none")), _cur_enc_node)
					_enc_res_lines.append("%s got caught! (-%d HP)" % [p["nick"], int(r["taken"])])
			"gamble_heal":
				if _rng.randf() < 0.60:
					var g := _heal_player(p, int(ch.get("val", 2)))
					(p["mods"] as Dictionary).erase("poisoned")
					_enc_res_lines.append("%s hit the jackpot! (+%d HP!)" % [p["nick"], g])
				else:
					var fd := int(ch.get("fail_dmg", 1))
					var r := _damage_player(p, fd, str(ch.get("atk", "none")), _cur_enc_node)
					var fm := str(ch.get("fail_mod", ""))
					if fm != "" and bool(p["alive"]):
						(p["mods"] as Dictionary)[fm] = 2
					_enc_res_lines.append("%s backfired! (-%d HP%s)" % [p["nick"], int(r["taken"]), (" & " + fm.capitalize()) if fm != "" else ""])
			"group_check":
				if _cur_enc_players.size() >= int(ch.get("need", 2)):
					_enc_res_lines.append("%s held steady together — the danger drifted past!" % p["nick"])
				else:
					var r := _damage_player(p, int(ch.get("fail_dmg", 2)), "mystery", _cur_enc_node)
					_enc_res_lines.append("%s was alone! (-%d HP)" % [p["nick"], int(r["taken"])])
			"flee_drop":
				var nbs := MAP.neighbors_of(_cur_enc_node)
				if not nbs.is_empty():
					p["node"] = str(nbs[_rng.randi() % nbs.size()])
				if not (p["items"] as Array).is_empty():
					(p["items"] as Array).pop_back()
				_enc_res_lines.append("%s bolted safely to %s!" % [p["nick"], MAP.node_name(str(p["node"]))])
			"trade_hp_item":
				var r := _damage_player(p, int(ch.get("dmg", 1)), str(ch.get("atk", "none")), _cur_enc_node)
				var names: Array = []
				for _k in int(ch.get("items", 1)):
					var it := ITEMS.draw_active_item(_rng)
					_give_item(p, it)
					names.append(str(it["name"]))
				if str(ch.get("mod", "")) != "":
					(p["mods"] as Dictionary)[str(ch["mod"])] = 2
				_enc_res_lines.append("%s traded -%d HP for %s!" % [p["nick"], int(r["taken"]), ", ".join(names)])
			"trade_item_heal":
				var inv_p: Array = p["items"]
				if inv_p.is_empty():
					_enc_res_lines.append("%s had no item to trade (stayed safe)." % p["nick"])
				else:
					var paid: Dictionary = inv_p.pop_back()
					var g := _heal_player(p, int(ch.get("heal", 3)))
					p["ate_today"] = true
					for bad in ["poisoned", "cursed"]:
						(p["mods"] as Dictionary).erase(bad)
					if str(ch.get("mod", "")) != "":
						(p["mods"] as Dictionary)[str(ch["mod"])] = 2
					_enc_res_lines.append("%s traded %s for +%d HP (Well Fed & cured)!" % [p["nick"], paid["name"], g])
			"heal_with_mod":
				var g := _heal_player(p, int(ch.get("heal", 3)))
				var md := str(ch.get("mod", "poisoned"))
				(p["mods"] as Dictionary)[md] = 2
				_enc_res_lines.append("%s gained +%d HP — but is %s for 2 nights!" % [p["nick"], g, md.capitalize()])
			"cleanse_with_mod":
				for bad in ["poisoned", "cursed"]:
					(p["mods"] as Dictionary).erase(bad)
				var g := _heal_player(p, int(ch.get("heal", 2)))
				var md := str(ch.get("mod", "confused"))
				(p["mods"] as Dictionary)[md] = 2
				_enc_res_lines.append("%s cleansed Poison/Curse & healed +%d HP (%s 2d)!" % [p["nick"], g, md.capitalize()])
			"cleanse_with_dmg":
				var r := _damage_player(p, int(ch.get("dmg", 1)), "none", "")
				for bad in ["poisoned", "cursed", "confused"]:
					(p["mods"] as Dictionary).erase(bad)
				var g := _heal_player(p, int(ch.get("heal", 3)))
				_enc_res_lines.append("%s smashed the glass (-%d HP), cured all ailments & healed +%d HP!" % [p["nick"], int(r["taken"]), g])
			"cleanse_free":
				for bad in ["poisoned", "cursed", "confused"]:
					(p["mods"] as Dictionary).erase(bad)
				var g := _heal_player(p, int(ch.get("heal", 1)))
				_enc_res_lines.append("%s chewed bitter root: cured ailments & +%d HP!" % [p["nick"], g])
			"curse_loot":
				_heal_player(p, 1)
				for _k in int(ch.get("items", 2)):
					_give_item(p, ITEMS.draw_active_item(_rng))
				(p["mods"] as Dictionary)["cursed"] = 2
				_enc_res_lines.append("%s pocketed 2 relics (+1 HP) — but feels CURSED for 2 nights!" % p["nick"])
			"weather_hit":
				var r := _damage_player(p, int(ch.get("dmg", 1)), "weather", _cur_enc_node)
				_enc_res_lines.append("%s braved the storm (-%d HP)." % [p["nick"], int(r["taken"])])
			"group_check_loot":
				if _cur_enc_players.size() >= int(ch.get("need", 2)):
					var it := ITEMS.draw_active_item(_rng)
					_give_item(p, it)
					_enc_res_lines.append("%s teamed up on the human chain & grabbed %s!" % [p["nick"], it["name"]])
				else:
					var r := _damage_player(p, int(ch.get("fail_dmg", 2)), "weather", _cur_enc_node)
					_enc_res_lines.append("%s had no backup in the surf! (-%d HP)" % [p["nick"], int(r["taken"])])
			"sacrifice_for_others":
				var leader := int(_cur_enc_players[0])
				if int(pidx) == leader:
					var r := _damage_player(p, 1, "none", "")
					p["helped_others"] = int(p["helped_others"]) + 3
					_enc_res_lines.append("%s stepped up to protect camp (-%d HP, +3 Help Score)!" % [p["nick"], int(r["taken"])])
				else:
					var g := _heal_player(p, 2)
					var it := ITEMS.draw_active_item(_rng)
					_give_item(p, it)
					_enc_res_lines.append("%s stayed safe thanks to %s (+%d HP & %s)!" % [p["nick"], players[leader]["nick"], g, it["name"]])
			"selfish_betray":
				var leader := int(_cur_enc_players[0])
				if int(pidx) == leader:
					var parts: Array = []
					var sh := int(ch.get("heal", 0))
					if sh > 0:
						parts.append("+%d HP" % _heal_player(p, sh))
					for _k in int(ch.get("items", 0)):
						var it := ITEMS.draw_active_item(_rng)
						_give_item(p, it)
						parts.append(str(it["name"]))
					_enc_res_lines.append("%s made a cutthroat Survivor play (%s)!" % [p["nick"], ", ".join(parts)])
					p["betrayals"] = int(p.get("betrayals", 0)) + 1
					_log_event("BETRAYAL", "%s made a selfish Survivor play at %s!" % [p["nick"], MAP.node_name(_cur_enc_node)])
				else:
					var r := _damage_player(p, 1, "none", "")
					p["mood"] = CAST.FIGHT
					p["mood_t"] = 0.0
					_enc_res_lines.append("%s was left out in the cold by %s (-%d HP)!" % [p["nick"], players[leader]["nick"], int(r["taken"])])
	_sfx.play("pop", -3.0)
	phase = "encounter_res"
	_kb_btn = 0


func _answer_encounter_q(ci: int) -> void:
	_q_picked = ci
	var choices: Array = _cur_q.get("choices", [])
	var cidx := int(_cur_q.get("correct_index", 0))
	var correct := (ci == cidx)
	var picked_txt := str(choices[ci]) if ci >= 0 and ci < choices.size() else ""
	var correct_txt := str(choices[cidx]) if cidx >= 0 and cidx < choices.size() else str(_cur_q.get("answer", ""))
	if str(_cur_q.get("id", "")) != "fallback":
		bank.record_answer(str(_cur_q.get("id", "")), picked_txt, correct_txt)
	if correct:
		_sfx.play("pop", -2.0)
		var rew := int(_cur_enc.get("reward_items", 1))
		var hl := int(_cur_enc.get("heal", 0))
		var mod := str(_cur_enc.get("mod", ""))
		_enc_res_lines.append("TRIVIA PASSED! (%s)" % str(choices[cidx]))
		for pidx in _cur_enc_players:
			var p: Dictionary = players[int(pidx)]
			p["trivia_ok"] = int(p["trivia_ok"]) + 1
			p["trivia_total"] = int(p["trivia_total"]) + 1
			var bits: Array = []
			for _k in rew:
				var it := ITEMS.draw_active_item(_rng)
				_give_item(p, it)
				bits.append(str(it["name"]))
			if hl > 0:
				bits.append("+%d HP" % _heal_player(p, hl))
			if mod in ["blessed", "adrenaline"]:
				(p["mods"] as Dictionary)[mod] = 2
				bits.append(mod.capitalize())
			elif mod == "idol_prize":
				for sp in ITEMS.SPECIALS:
					if str(sp["id"]) == "immunity_idol":
						_give_item(p, (sp as Dictionary).duplicate(true))
						bits.append("Hidden Immunity Idol")
						break
			_enc_res_lines.append("%s won: %s!" % [p["nick"], ", ".join(bits)])
	else:
		_sfx.play("sad", -3.0)
		var ans_s := str(choices[cidx]) if cidx >= 0 and cidx < choices.size() else ""
		_enc_res_lines.append("TRIVIA FAILED! Correct answer: %s" % ans_s)
		var dmg := int(_cur_enc.get("dmg", 2)) + (2 if day >= 11 else (1 if day >= 6 else 0))
		var atk := str(_cur_enc.get("attack_type", "none"))
		var mod := str(_cur_enc.get("mod", ""))
		for pidx in _cur_enc_players:
			var p: Dictionary = players[int(pidx)]
			p["trivia_total"] = int(p["trivia_total"]) + 1
			p["trivia_streak"] = 0
			var r := _damage_player(p, dmg, atk, _cur_enc_node)
			if int(r["taken"]) > 0 and mod in ["poisoned", "confused", "cursed"] and bool(p["alive"]):
				(p["mods"] as Dictionary)[mod] = 2
			_enc_res_lines.append("%s took -%d HP%s" % [p["nick"], int(r["taken"]), (" (%s)" % r["blocked"] if str(r["blocked"]) != "" else "")])
	phase = "encounter_res"
	_kb_btn = 0


# =================================================================== Day 15+ Rescue Evaluation & Finale

func _evaluate_rescue() -> Array:
	var escaped: Array = []
	var sid := str(scenario.get("id", ""))
	var rnode := str(scenario.get("rescue_node", "signal_cliff"))
	match sid:
		"signal_beacons":
			if scenario_progress >= int(scenario["goal_count"]):
				for i in players.size():
					if bool(players[i]["alive"]) and str(players[i]["node"]) == rnode:
						escaped.append(i)
		"divided_tribes":
			var win_tr := "coral" if int(tribe_stars["coral"]) >= int(tribe_stars["mint"]) else "mint"
			for i in players.size():
				if bool(players[i]["alive"]) and str(players[i]["tribe"]) == win_tr:
					escaped.append(i)
		"hatch_protocol":
			if scenario_progress >= int(scenario["goal_count"]):
				for i in players.size():
					if bool(players[i]["alive"]) and str(players[i]["node"]) == rnode:
						escaped.append(i)
		"volcano_eruption":
			for i in players.size():
				if bool(players[i]["alive"]) and str(players[i]["node"]) == rnode and int(players[i]["trivia_ok"]) >= 4:
					escaped.append(i)
		"golden_idols":
			var extra_seats := 0
			for i in players.size():
				if bool(players[i]["alive"]) and str(players[i]["node"]) == rnode:
					if bool(players[i]["has_idol_relic"]):
						escaped.append(i)
						extra_seats += 1
					elif int(players[i]["trivia_ok"]) >= 5:
						escaped.append(i)
			for i in players.size():
				if extra_seats > 0 and bool(players[i]["alive"]) and str(players[i]["node"]) == rnode and not (i in escaped):
					escaped.append(i)
					extra_seats -= 1
		"limited_chopper":
			var at_pad: Array = []
			for i in players.size():
				if bool(players[i]["alive"]) and str(players[i]["node"]) == rnode:
					at_pad.append(i)
			if scenario_progress >= int(scenario["goal_count"]):
				escaped = at_pad
			else:
				var seats := maxi(1, int(ceili(float(maxi(1, _living_indices().size())) * 0.5)))
				at_pad.sort_custom(func(a, b):
					var sa := rescue_score(players[int(a)])
					var sb := rescue_score(players[int(b)])
					if sa != sb:
						return sa > sb
					return int(players[int(a)]["hp"]) > int(players[int(b)]["hp"]))
				escaped = at_pad.slice(0, mini(seats, at_pad.size()))
	return escaped


func _trigger_finale(skip_jury: bool = false) -> void:
	# Day 15 Survivor Jury Vote! Eliminated Ghosts each cast +2 Rescue Score for their favorite living survivor!
	if not skip_jury and not _jury_done and not _ghost_indices().is_empty() and _living_indices().size() >= 2:
		_jury_queue = _ghost_indices()
		_jury_pos = 0
		_jury_votes.clear()
		_jury_done = true
		phase = "jury_vote"
		_sfx.play("organ", -3.0)
		_kb_btn = 0
		return
	clear_autosave()
	_finale_rescued = _evaluate_rescue()
	var alive := _living_indices()
	if alive.is_empty():
		_finale_title = "LOST TO THE ISLAND..."
		_finale_sub = "Everyone succumbed by Day %d. The island keeps its secrets for another flight!" % day
	elif _finale_rescued.is_empty():
		_finale_title = "RESCUE MISSED ON DAY %d!" % day
		_finale_sub = "The rescue vessel sailed past the horizon. Better pack more snacks next run!"
	else:
		_finale_title = "RESCUED ON DAY %d!!" % day
		var names: Array = []
		for i in _finale_rescued:
			names.append(str(players[int(i)]["nick"]))
		_finale_sub = "Escaped safely: %s! (%d / %d survivors made it home!)" % [", ".join(names), _finale_rescued.size(), players.size()]

	# Compute hilarious Jackbox-style Finale Superlative Awards!
	_finale_awards.clear()
	var top_triv: Dictionary = players[0]
	var top_help: Dictionary = players[0]
	var top_food: Dictionary = players[0]
	var top_betray: Dictionary = players[0]
	var top_poison: Dictionary = players[0]
	var miracle_p: Dictionary = {}
	for p in players:
		if int(p["trivia_ok"]) > int(top_triv["trivia_ok"]):
			top_triv = p
		if int(p["helped_others"]) > int(top_help["helped_others"]):
			top_help = p
		if int(p["food_eaten"]) > int(top_food["food_eaten"]):
			top_food = p
		if int(p.get("betrayals", 0)) > int(top_betray.get("betrayals", 0)):
			top_betray = p
		if int(p.get("got_poisoned", 0)) > int(top_poison.get("got_poisoned", 0)):
			top_poison = p
		if bool(p["alive"]) and int(p.get("min_hp_seen", 8)) <= 1 and miracle_p.is_empty():
			miracle_p = p
	_finale_awards.append("Trivia Brainiac: %s (%d correct)" % [top_triv["nick"], int(top_triv["trivia_ok"])])
	if int(top_help["helped_others"]) > 0:
		_finale_awards.append("Camp Angel: %s (helped %d times)" % [top_help["nick"], int(top_help["helped_others"])])
	if int(top_betray.get("betrayals", 0)) > 0:
		_finale_awards.append("Most Ruthless Betrayer: %s (%d cutthroat moves!)" % [top_betray["nick"], int(top_betray["betrayals"])])
	if not miracle_p.is_empty():
		_finale_awards.append("Knife's-Edge Miracle: %s (survived after hitting 1 HP!)" % miracle_p["nick"])
	if int(top_poison.get("got_poisoned", 0)) > 0:
		_finale_awards.append("Poisoned Tart Victim: %s (fell for the bluff!)" % top_poison["nick"])
	var top_jury: Dictionary = {}
	for p in players:
		if int(p.get("jury_votes", 0)) > int(top_jury.get("jury_votes", 0)):
			top_jury = p
	if not top_jury.is_empty() and int(top_jury.get("jury_votes", 0)) > 0:
		var jv := int(top_jury["jury_votes"])
		_finale_awards.append("Survivor Jury Champion: %s (%d Jury vote%s!)" % [top_jury["nick"], jv, ("s" if jv != 1 else "")])
	if _finale_awards.size() < 4:
		_finale_awards.append("Island Gourmet: %s (%d snacks)" % [top_food["nick"], int(top_food["food_eaten"])])
	phase = "finale"
	_spawn_sparks(Vector2(800, 320), P.BUTTER, 32)
	_sfx.play("organ", -2.0)
	_kb_btn = 0


# =================================================================== Input (Mouse + Keyboard + Gamepad!)

func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600.0, 900.0) * k) * 0.5)


func _to_design(p: Vector2) -> Vector2:
	return _fit().affine_inverse() * p


func nav(a: String) -> void:
	if _btns.is_empty():
		return
	var d := 1 if a in ["nav_right", "nav_down"] else -1
	_kb_btn = posmod(_kb_btn + d, _btns.size())
	UI.play_ui("move")


func choose() -> void:
	if _btns.is_empty():
		return
	var idx := clampi(_kb_btn, 0, _btns.size() - 1)
	_fire_btn(_btns[idx])


func cancel() -> void:
	if show_log_modal:
		show_log_modal = false
		return
	if show_goal_modal:
		show_goal_modal = false
		return
	if inspect_p >= 0:
		inspect_p = -1
		return
	if _camp_target_item_idx >= 0:
		_camp_target_item_idx = -1
		return
	if confirm_quit:
		confirm_quit = false
		return
	if phase == "finale":
		_exit_game()
	else:
		confirm_quit = true


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var q := _to_design(event.position)
		_hover_btn = -1
		for i in range(_btns.size() - 1, -1, -1):
			if (_btns[i]["rect"] as Rect2).has_point(q):
				_hover_btn = i
				break
		_hover_node = MAP.hit_test_node(MAP_RECT, q) if (_hover_btn < 0 and MAP_RECT.has_point(q)) else ""
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var q := _to_design(event.position)
		# Check modal/UI buttons top-down first (including fanned hand cards!)
		for i in range(_btns.size() - 1, -1, -1):
			if (_btns[i]["rect"] as Rect2).has_point(q):
				_fire_btn(_btns[i])
				accept_event()
				return
		# Clicking open map dismisses any quick-inspect popover
		if inspect_p >= 0:
			inspect_p = -1
		# Direct island node click during Parachute Drop OR Move!
		if MAP_RECT.has_point(q) and not show_goal_modal and not show_log_modal and not confirm_quit:
			var nid := MAP.hit_test_node(MAP_RECT, q, 46.0)
			if nid != "":
				if phase == "parachute" and nid in _drop_choices:
					_land_on_node(nid)
					accept_event()
					return
				elif phase == "move" and nid in _reachable:
					_confirm_move(nid)
					accept_event()
					return
	elif event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if phase in ["forage_q", "encounter_q"]:
			var pick := -1
			if kc == KEY_1: pick = 0
			elif kc == KEY_2: pick = 1
			elif kc == KEY_3: pick = 2
			elif kc == KEY_4: pick = 3
			if pick >= 0 and not (pick in _q_eliminated):
				if phase == "forage_q":
					_answer_forage_q(pick)
				else:
					_answer_encounter_q(pick)
				accept_event()


func _fire_btn(b: Dictionary) -> void:
	var act := str(b.get("action", ""))
	var arg = b.get("arg")
	match act:
		"quit_ask": confirm_quit = true
		"quit_no": confirm_quit = false
		"quit_yes": _exit_game()
		"goal_toggle":
			show_goal_modal = not show_goal_modal
			show_log_modal = false
		"log_toggle":
			show_log_modal = not show_log_modal
			show_goal_modal = false
		"inspect":
			var target_i := int(arg)
			inspect_p = -1 if inspect_p == target_i else target_i
		"inspect_close":
			inspect_p = -1
		"draft": _pick_draft_passive(int(arg))
		"crash_skip":
			phase = "title_card"
			_sfx.play("organ", -3.0)
		"title_go": _begin_parachute_drop()
		"land": _land_on_node(str(arg))
		"morning_go":
			turn_pos = 0
			_begin_move_for_turn()
		"day5_go":
			phase = "morning"
		"move": _confirm_move(str(arg))
		"answer_forage": _answer_forage_q(int(arg))
		"reroll_q":
			var p: Dictionary = players[int(turn_order[turn_pos])]
			_q_rerolled = true
			_load_fresh_question(p)
			_sfx.play("tick", -4.0)
		"forage_next": _finish_forage_step()
		"supply_drop": _resolve_supply_drop(bool(arg))
		"mid_passive": _pick_mid_passive(int(arg))
		"camp_use":
			var inv_i := int(arg)
			var pidx := int(turn_order[turn_pos])
			var p: Dictionary = players[pidx]
			var it: Dictionary = (p["items"] as Array)[inv_i]
			var allies := _allies_at_node(pidx)
			if str(it.get("id", "")) == "poisoned_snack" or not allies.is_empty():
				_camp_target_item_idx = inv_i
			else:
				_use_camp_item(inv_i, -1)
		"camp_target":
			_use_camp_item(_camp_target_item_idx, int(arg))
		"camp_gift":
			_gift_camp_item(_camp_target_item_idx, int(arg))
		"camp_bluff":
			_use_bluff_tart(_camp_target_item_idx, int(arg))
		"camp_cancel_target":
			_camp_target_item_idx = -1
		"camp_end":
			turn_pos += 1
			_begin_camp_for_turn()
		"tribal_idol":
			_play_tribal_idol(int(arg))
		"tribal_to_vote":
			_tribal_step = "vote"
			_tribal_voter_pos = 0
		"tribal_vote":
			_cast_tribal_vote(int(arg))
		"tribal_done":
			_begin_night()
		"weather_go":
			_begin_ghost_turns_or_encounters()
		"ghost_power":
			var pw := str(arg)
			if pw == "pass":
				_apply_ghost_action(int(_ghost_queue[_ghost_pos]), "pass", -1)
			else:
				_ghost_power = pw
				_sfx.play("tick", -4.0)
		"ghost_back":
			_ghost_power = ""
		"ghost_target":
			_apply_ghost_action(int(_ghost_queue[_ghost_pos]), _ghost_power, int(arg))
		"jury_vote":
			_cast_jury_vote(int(arg))
		"enc_go":
			_begin_encounter_action()
		"enc_dilemma":
			_resolve_dilemma_choice(int(arg))
		"answer_enc":
			_answer_encounter_q(int(arg))
		"enc_next":
			_enc_node_pos += 1
			_next_node_encounter()
		"finale_exit":
			_exit_game()
	_kb_btn = 0


func _exit_game() -> void:
	TSI_AUDIO.enter_mode("cabin", "")
	visible = false
	closed.emit()


# =================================================================== Fullscreen Bold Tropical-Jackbox Rendering

func _add_btn(r: Rect2, action: String, arg = null) -> int:
	var idx := _btns.size()
	_btns.append({"rect": r, "action": action, "arg": arg})
	return idx


func _btn_hot(idx: int) -> bool:
	return _hover_btn == idx or (_hover_btn < 0 and _kb_btn == idx)


func _draw_modal_scrim(col: Color) -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), col)
	draw_set_transform_matrix(_cur_fit)


func _time_phase() -> String:
	if phase in ["camp", "tribal_council", "jury_vote"]:
		return "sunset"
	if phase in ["weather", "ghost_turn", "encounter", "encounter_q", "encounter_res"]:
		return "night"
	return "day"


func _eval_hop_pos(anim: Dictionary) -> Vector2:
	var pts: Array = anim["pts"]
	if pts.size() < 2:
		return pts[0] as Vector2 if not pts.is_empty() else Vector2(800, 400)
	var u := clampf(float(anim["t"]) / maxf(0.01, float(anim["dur"])), 0.0, 1.0)
	var segs := pts.size() - 1
	var scaled := u * float(segs)
	var si := mini(segs - 1, int(floor(scaled)))
	var su := scaled - float(si)
	var p0: Vector2 = pts[si]
	var p1: Vector2 = pts[si + 1]
	# Crisp bouncy on-foot sprint arc along the trail!
	var pos := p0.lerp(p1, su)
	pos.y -= absf(sin(su * PI * 3.0)) * 16.0
	return pos


func _draw() -> void:
	if not visible:
		return
	_btns.clear()
	var fit := _fit()
	if _shake_t > 0.0:
		var shk := Vector2(sin(_t * 70.0), cos(_t * 83.0)) * (_shake_amp * clampf(_shake_t * 3.0, 0.0, 1.0))
		fit = Transform2D(0.0, fit.get_scale(), 0.0, fit.origin + shk)
	_cur_fit = fit
	var tp := _time_phase()

	# Fullscreen edge-to-edge tropical ocean fill (zero boxes, zero letterbox bars!)
	var oc := MAP.ocean_colors(tp)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), oc["sea_deep"])
	draw_set_transform_matrix(fit)

	# Fullscreen Intro & Finale Cutscenes
	if phase == "crash":
		P.draw_pastel_backdrop(self, size, fit, _t, false)
		draw_set_transform_matrix(fit)
		_draw_crash_cutscene()
		return
	if phase == "title_card":
		_draw_title_card()
		return
	if phase == "finale":
		_draw_finale_screen()
		return

	# 1) FULLSCREEN BOLD TROPICAL ISLAND (fills the entire screen edge-to-edge!)
	var highlights := {}
	if supply_drop_node != "":
		highlights[supply_drop_node] = P.BUTTER
	if phase == "parachute":
		for nid in _drop_choices:
			highlights[nid] = P.PEACH
	elif phase == "move":
		var ap: Dictionary = players[_active_pidx()]
		for nid in _reachable:
			highlights[nid] = P.BUTTER if nid == str(ap["node"]) else P.MINT
	var sel_node := str(players[_active_pidx()]["node"]) if not players.is_empty() else ""
	MAP.draw_island(self, MAP_RECT, _t, tp, str(weather.get("id", "")),
		highlights, sel_node, _hover_node, scorched_nodes, lit_beacons, _drop_pt, true)

	# 2) Character Tokens (including live Zoom-on-Foot trail runners!) + Floating Popups & Sparkles
	_draw_map_tokens(tp)
	_draw_fx_layer()

	# 3) Minimal Corner Top Chips (ZERO bulky header bar!)
	_draw_top_bar(tp)

	# 4) Tucked Item Cards during Move/Parachute peek neatly BEHIND the active bottom card (popping full-size on hover!)
	var modal_blocking := phase in ["draft_passive", "mid_passive", "morning", "day5_reveal", "forage_q", "forage_res", "supply_drop", "tribal_council", "weather", "ghost_turn", "encounter", "encounter_q", "encounter_res", "jury_vote"] or show_goal_modal or show_log_modal or confirm_quit
	var act_card_center_x := _roster_active_center_x()
	var tucked_hot := {}
	if not modal_blocking and not players.is_empty() and phase in ["move", "move_hop", "parachute"]:
		tucked_hot = _draw_active_card_hand(act_card_center_x, true)

	# 5) Bottom Character Cards (active player pops up, glows Gold, & DANCES! Plus worn passive chips & Ghost · Jury!)
	act_card_center_x = _draw_roster_strip(tp)

	# 6) Full Sunset Camp Fanned Hand + Clean Action Buttons + Popped Hovered Tucked Card ALWAYS ON TOP!
	if not modal_blocking and not players.is_empty() and phase in ["move", "move_hop", "camp", "parachute"]:
		if phase == "camp":
			_draw_active_card_hand(act_card_center_x, false)
		_draw_turn_choices(act_card_center_x)
		if not tucked_hot.is_empty():
			ITEMS.draw_item_card(self, _cur_fit, tucked_hot["pos"] as Vector2, tucked_hot["sz"] as Vector2, 0.0, tucked_hot["item"] as Dictionary, true, false, _t)

	# 7) Crisp Biome Loot Specialty Hover Tooltip on Map Nodes (only when no modal covers map!)
	if not modal_blocking and _hover_node != "":
		var occ: Array = []
		for pl in players:
			if bool(pl["alive"]) and str(pl["node"]) == _hover_node:
				occ.append(str(pl["nick"]))
		MAP.draw_node_tooltip(self, MAP_RECT, _hover_node, bool(scorched_nodes.get(_hover_node, false)),
			bool(lit_beacons.get(_hover_node, false)), supply_drop_node == _hover_node, occ)
		# Clear action ribbon right above hovered reachable node during Move!
		if phase == "move" and _hover_node in _reachable:
			var np := MAP.map_to_screen(MAP_RECT, MAP.node_pos(_hover_node))
			var is_here := _hover_node == str(players[_active_pidx()]["node"])
			var lbl := "FORAGE HERE" if is_here else "MOVE HERE & FORAGE"
			var rr := Rect2(np.x - 92, np.y - 68, 184, 28)
			P.draw_pill(self, rr, P.BUTTER if is_here else P.MINT, P.INK, 2)
			P.draw_text_centered(self, P.font_ui(), rr.get_center(), lbl, 13, P.INK)

	# 8) Optional Quick-Inspect Popover when clicking another player's bottom card!
	if not modal_blocking and inspect_p >= 0 and inspect_p < players.size():
		_draw_quick_inspect_popover(inspect_p)

	# 9) Contextual Modals (Drafts, Morning, Day 5, Trivia, Supply Drop, Tribal Council, Ghost Spirits, Night & Jury!)
	match phase:
		"draft_passive":
			_draw_passive_draft_modal(false)
		"mid_passive":
			_draw_passive_draft_modal(true)
		"morning":
			_draw_morning_modal()
		"day5_reveal":
			_draw_day5_modal()
		"forage_q":
			_draw_trivia_modal(false)
		"forage_res":
			_draw_forage_result_modal()
		"supply_drop":
			_draw_supply_drop_modal()
		"tribal_council":
			_draw_tribal_council_modal()
		"weather":
			_draw_weather_modal()
		"ghost_turn":
			_draw_ghost_turn_modal()
		"encounter":
			_draw_encounter_modal()
		"encounter_q":
			_draw_trivia_modal(true)
		"encounter_res":
			_draw_encounter_result_modal()
		"jury_vote":
			_draw_jury_vote_modal()

	if show_goal_modal:
		_draw_goal_details_modal()
	if show_log_modal:
		_draw_chronicle_modal()
	if confirm_quit:
		_draw_quit_modal()


func _draw_top_bar(tp: String) -> void:
	var f_ui := P.font_ui()
	var ph_map := {
		"draft_passive": "GEAR DRAFT", "parachute": "LANDING", "morning": "DAWN",
		"day5_reveal": "DAY 5 TWIST", "move": "MOVE & FORAGE", "move_hop": "TRAVELING...",
		"forage_q": "FORAGE TRIVIA", "forage_res": "FORAGE LOOT", "mid_passive": "CRATE!",
		"supply_drop": "SUPPLY DROP!", "camp": "SUNSET CAMP", "tribal_council": "TRIBAL COUNCIL",
		"weather": "NIGHT WEATHER", "ghost_turn": "GHOST SPIRITS", "encounter": "ENCOUNTER",
		"encounter_q": "TRIVIA TRIAL", "encounter_res": "OUTCOME", "jury_vote": "SURVIVOR JURY",
	}
	# Top-Left: Ultra-clean minimal Day/Phase pill + tiny Weather chip!
	var day_r := Rect2(18, 14, 248, 38)
	var day_bg := P.PEACH if tp == "sunset" else (P.LAVENDER if tp == "night" else P.BUTTER)
	P.draw_pill(self, day_r, day_bg, P.INK, 3)
	P.draw_text_centered(self, f_ui, day_r.get_center(), "DAY %d · %s" % [day, str(ph_map.get(phase, phase))], 15, P.PAPER if tp == "night" else P.INK)

	var w_str := "%s" % str(weather.get("name", "Calm"))
	var w_w := maxf(152.0, f_ui.get_string_size(w_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.0)
	var w_r := Rect2(276, 14, w_w, 38)
	P.draw_pill(self, w_r, P.PAPER, P.INK, 2)
	P.draw_text_centered(self, f_ui, w_r.get_center(), w_str, 13, P.INK)

	# Top-Right: 3 crisp compact floating pills (Goal, Chronicle Log, Lobby)
	var g_idx := _add_btn(GOAL_RECT, "goal_toggle")
	var g_lbl := "Day 5 Goal · Rules"
	if not scenario.is_empty():
		if str(scenario["id"]) == "divided_tribes":
			g_lbl = "CORAL %d★ vs MINT %d★" % [int(tribe_stars["coral"]), int(tribe_stars["mint"])]
		else:
			g_lbl = "Goal %d/%d · Info" % [scenario_progress, int(scenario["goal_count"])]
	P.draw_pill(self, GOAL_RECT, P.BUTTER if (_btn_hot(g_idx) or not scenario.is_empty()) else P.PAPER, P.INK, 3)
	P.draw_text_centered(self, f_ui, GOAL_RECT.get_center(), g_lbl, 13, P.INK)

	var l_idx := _add_btn(LOG_RECT, "log_toggle")
	var l_lbl := "Log (%d)" % chronicle.size() if not chronicle.is_empty() else "Log"
	P.draw_pill(self, LOG_RECT, P.LAVENDER_SOFT if _btn_hot(l_idx) else P.PAPER, P.INK, 2)
	P.draw_text_centered(self, f_ui, LOG_RECT.get_center(), l_lbl, 13, P.INK)

	var q_idx := _add_btn(QUIT_RECT, "quit_ask")
	P.draw_pill(self, QUIT_RECT, P.ROSE if _btn_hot(q_idx) else P.PAPER, P.INK, 2)
	P.draw_text_centered(self, f_ui, QUIT_RECT.get_center(), "← Lobby", 14, P.PAPER if _btn_hot(q_idx) else P.INK)


func _draw_map_tokens(tp: String) -> void:
	# Track who is currently zooming on foot along a trail!
	var moving_map := {}
	for anim in _move_anims:
		moving_map[int(anim["pidx"])] = anim

	var by_node := {}
	for i in players.size():
		var p: Dictionary = players[i]
		var nid := str(p["node"])
		if nid == "" or not bool(p["alive"]) or moving_map.has(i):
			continue
		if not by_node.has(nid):
			by_node[nid] = []
		(by_node[nid] as Array).append(i)

	var act_i := _active_pidx()
	var f_ui := P.font_ui()
	for nid in by_node:
		var arr: Array = by_node[nid]
		var center := MAP.map_to_screen(MAP_RECT, MAP.node_pos(str(nid)))
		if tp == "sunset" or bool(_node_flares.get(str(nid), false)):
			var fr := 36.0 + sin(_t * 9.0 + center.x) * 5.0
			draw_circle(center, fr, Color(1.0, 0.72, 0.28, 0.34))
		for k in arr.size():
			var pidx: int = int(arr[k])
			var p: Dictionary = players[pidx]
			var ang := -PI * 0.5 + float(k) * (TAU / float(maxi(1, arr.size())))
			var off := Vector2.ZERO if arr.size() == 1 else Vector2(cos(ang) * 32.0, sin(ang) * 22.0 - 6.0)
			var pos := center + off + Vector2(0, -18.0)
			if pidx == act_i:
				draw_circle(pos + Vector2(0, 8), 28.0, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.85))
				draw_arc(pos + Vector2(0, 8), 28.0, 0.0, TAU, 24, P.INK, 3.5, true)
			var xf := _cur_fit * Transform2D(0.0, Vector2(0.35, 0.35), 0.0, pos)
			CAST.draw(self, int(p["cast_id"]), xf, _t, int(p["mood"]), float(p["mood_t"]), p["passives"])
			draw_set_transform_matrix(_cur_fit)
			var nbg := P.PEACH if str(p["tribe"]) == "coral" else (P.MINT if str(p["tribe"]) == "mint" else (P.BUTTER if pidx == act_i else P.PAPER))
			var nr := Rect2(pos.x - 24, pos.y - 36, 48, 16)
			P.draw_pill(self, nr, nbg, P.INK, 2)
			P.draw_text_centered(self, f_ui, nr.get_center(), str(p["nick"]), 11, P.INK)

	# Draw anyone actively zooming on foot along the dashed island trail!
	for pidx_k in moving_map:
		var pidx: int = int(pidx_k)
		var p: Dictionary = players[pidx]
		var anim: Dictionary = moving_map[pidx]
		var pos := _eval_hop_pos(anim) + Vector2(0, -18.0)
		# Crisp speed trail & ground shadow!
		draw_circle(pos + Vector2(0, 22), 18.0, Color(P.INK.r, P.INK.g, P.INK.b, 0.32))
		var lean := 0.14 * sin(_t * 28.0)
		var xf := _cur_fit * Transform2D(lean, Vector2(0.40, 0.40), 0.0, pos)
		CAST.draw(self, int(p["cast_id"]), xf, _t * 2.2, CAST.WALK, 0.0, p["passives"])
		draw_set_transform_matrix(_cur_fit)
		var nr := Rect2(pos.x - 26, pos.y - 40, 52, 18)
		P.draw_pill(self, nr, P.BUTTER, P.INK, 2)
		P.draw_text_centered(self, f_ui, nr.get_center(), str(p["nick"]), 11, P.INK)


func _draw_fx_layer() -> void:
	for sp in _sparks:
		var a := clampf(1.0 - float(sp["t"]) / maxf(0.01, float(sp["dur"])), 0.0, 1.0)
		var c: Color = sp["col"]
		draw_circle(sp["pos"] as Vector2, float(sp["r"]) * a, Color(c.r, c.g, c.b, a))
	var f_u := P.font_ui()
	for pop in _popups:
		var a := clampf(1.0 - float(pop["t"]) / maxf(0.01, float(pop["dur"])), 0.0, 1.0)
		var pos: Vector2 = pop["pos"]
		var txt := str(pop["text"])
		var col: Color = pop["col"]
		var pw := f_u.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 22.0
		var pr := Rect2(pos.x - pw * 0.5, pos.y - 14.0, pw, 28.0)
		P.draw_pill(self, pr, Color(col.r, col.g, col.b, a), Color(P.INK.r, P.INK.g, P.INK.b, a), 2)
		P.draw_text_centered(self, f_u, pr.get_center(), txt, 15, Color(P.INK.r, P.INK.g, P.INK.b, a))


func _display_roster_order() -> Array:
	var out: Array = []
	var seen := {}
	var base := turn_order if not turn_order.is_empty() else range(players.size())
	for v in base:
		var idx := int(v)
		if idx >= 0 and idx < players.size() and not seen.has(idx):
			out.append(idx)
			seen[idx] = true
	# Keep eliminated Island Ghosts / Jury members right on the strip so they stay part of the game!
	for i in players.size():
		if not seen.has(i):
			out.append(i)
			seen[i] = true
	return out


func _roster_active_center_x() -> float:
	var order := _display_roster_order()
	var n := maxi(1, order.size())
	var gap := 10.0
	var cw := minf(248.0, (ROSTER_RECT.size.x - float(n - 1) * gap) / float(n))
	var tot_w := cw * float(n) + gap * float(n - 1)
	var x0 := ROSTER_RECT.position.x + (ROSTER_RECT.size.x - tot_w) * 0.5
	var act_i := _active_pidx()
	for slot_i in order.size():
		if int(order[slot_i]) == act_i:
			return x0 + float(slot_i) * (cw + gap) + cw * 0.5
	return 800.0


## Draws the bottom row of Character Cards! Active player pops up, glows Mango Gold, & DANCES!
## Every living card displays color-coded Worn Passive Chips; eliminated players glow as Island Ghosts & Jury!
func _draw_roster_strip(tp: String) -> float:
	var order := _display_roster_order()
	var n := maxi(1, order.size())
	var gap := 10.0
	var cw := minf(248.0, (ROSTER_RECT.size.x - float(n - 1) * gap) / float(n))
	var tot_w := cw * float(n) + gap * float(n - 1)
	var x0 := ROSTER_RECT.position.x + (ROSTER_RECT.size.x - tot_w) * 0.5
	var f_u := P.font_ui()
	var f_b := P.font_body()
	var act_i := _active_pidx()
	var act_cx := 800.0

	for slot_i in order.size():
		var pidx := int(order[slot_i])
		var p: Dictionary = players[pidx]
		var is_act := (pidx == act_i)
		var alive := bool(p["alive"])
		var lift := 16.0 if is_act else 0.0
		var r := Rect2(x0 + float(slot_i) * (cw + gap), ROSTER_RECT.position.y - lift, cw, ROSTER_RECT.size.y + lift * 0.6)
		if is_act:
			act_cx = r.get_center().x
		_add_btn(r, "inspect", pidx)
		var bg := (P.BUTTER if alive else Color("58458a")) if is_act else (P.PAPER if alive else Color("3a2f5c"))
		var bd := P.INK if alive else Color("8ff0ff")
		if is_act:
			var glow := Rect2(r.position - Vector2(4, 4), r.size + Vector2(8, 8))
			var gc := Color(1.0, 0.92, 0.45, 0.55 + 0.25 * sin(_t * 6.0)) if alive else Color(0.56, 0.94, 1.0, 0.55 + 0.25 * sin(_t * 6.0))
			P.draw_card(self, glow, gc, P.PAPER, 22, 3, 0.0)
		P.draw_card(self, r, bg, bd, 18, 4 if is_act else 3, 0.26 if is_act else 0.16)

		# Crown pill atop active player's card (living OR active Ghost/Juror!)
		if is_act:
			var tr := Rect2(r.get_center().x - 58, r.position.y - 13, 116, 22)
			var tlbl := "YOUR TURN!"
			var tbg := P.MINT
			if not alive:
				tlbl = "JURY VOTE!" if phase == "jury_vote" else "GHOST TURN!"
				tbg = Color("8ff0ff")
			elif tp == "sunset":
				tlbl = "CAMP TURN!"
				tbg = P.PEACH
			P.draw_pill(self, tr, tbg, P.INK, 2)
			P.draw_text_centered(self, f_u, tr.get_center(), tlbl, 11, P.INK)

		# Character Portrait — DANCING JOYFULLY when active, OR glowing ethereal float when Ghost!
		var char_base := Vector2(r.position.x + 40.0, r.get_center().y + 10.0)
		if not alive:
			var gbob := sin(_t * 3.4 + float(pidx)) * 5.5
			draw_circle(char_base + Vector2(0, gbob - 2.0), 26.0, Color(0.56, 0.94, 1.0, 0.28 + 0.10 * sin(_t * 4.5)))
			P.draw_text_centered(self, f_u, char_base + Vector2(-22, gbob - 24), "✦", 12, Color("9ef5ff"))
			P.draw_text_centered(self, f_u, char_base + Vector2(22, gbob - 18), "✧", 11, P.LAVENDER_SOFT)
			var gxf := _cur_fit * Transform2D(sin(_t * 2.4 + float(pidx)) * 0.06, Vector2(0.36, 0.36), 0.0, char_base + Vector2(0, gbob))
			CAST.draw(self, int(p["cast_id"]), gxf, _t, CAST.IDLE, 0.0, p["passives"])
			draw_set_transform_matrix(_cur_fit)
		elif is_act:
			var dance_hop := -absf(sin(_t * 8.5)) * 11.0
			var dance_rot := sin(_t * 8.5) * 0.15
			var sx := 0.43 * (1.0 + sin(_t * 17.0) * 0.06)
			var sy := 0.43 * (1.0 - sin(_t * 17.0) * 0.06)
			var note_y := char_base.y - 26.0 + sin(_t * 9.0) * 4.0
			P.draw_text_centered(self, f_u, Vector2(char_base.x - 24, note_y), "♪", 14, P.PEACH_DEEP)
			P.draw_text_centered(self, f_u, Vector2(char_base.x + 24, note_y - 4), "✦", 13, P.LAVENDER_DEEP)
			var dxf := _cur_fit * Transform2D(dance_rot, Vector2(sx, sy), 0.0, char_base + Vector2(0, dance_hop))
			CAST.draw(self, int(p["cast_id"]), dxf, _t * 1.4, CAST.HAPPY, 0.0, p["passives"])
			draw_set_transform_matrix(_cur_fit)
		else:
			var xf := _cur_fit * Transform2D(0.0, Vector2(0.35, 0.35), 0.0, char_base)
			CAST.draw(self, int(p["cast_id"]), xf, _t, int(p["mood"]), float(p["mood_t"]), p["passives"])
			draw_set_transform_matrix(_cur_fit)

		# Compact Card Stats + VISIBLE WORN PASSIVE CHIPS!
		var tx := r.position.x + 74.0
		var name_col := P.INK if alive else P.PAPER
		var slot_prefix := ("#%d " % (slot_i + 1)) if alive else "✦ "
		P.draw_text(self, f_u, Vector2(tx, r.position.y + 25), slot_prefix + str(p["nick"]), 15, name_col)
		if alive:
			var hp := int(p["hp"])
			var mhp := int(p["max_hp"])
			var h_col := P.ROSE_DEEP if hp <= 2 else P.MINT_DEEP
			var hp_txt := "♥ %d/%d • %d Card%s" % [hp, mhp, (p["items"] as Array).size(), ("" if (p["items"] as Array).size() == 1 else "s")]
			P.draw_text(self, f_u, Vector2(tx, r.position.y + 45), hp_txt, 12, h_col if not is_act else P.INK)
			# Mini visual heart dots
			var max_dots := mini(mhp, 10)
			for hi in max_dots:
				var hx := tx + float(hi) * 12.0 + 4.5
				var hy := r.position.y + 59.0
				draw_circle(Vector2(hx, hy), 4.2, P.ROSE if hi < hp else Color(P.INK.r, P.INK.g, P.INK.b, 0.22))
			# Visible Color-Coded Worn Passive Chips (e.g. [Veg+1] [Move2])!
			var p_arr: Array = p["passives"]
			var chip_x := tx
			var chip_y := r.position.y + 70.0
			for pi in mini(2, p_arr.size()):
				var pid := str(p_arr[pi])
				var pa := ITEMS.get_passive(pid)
				var clbl := ITEMS.passive_short_chip(pid)
				var ch_w := maxf(44.0, f_u.get_string_size(clbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0)
				if chip_x + ch_w <= r.end.x - 6.0:
					var cr := Rect2(chip_x, chip_y, ch_w, 18.0)
					P.draw_pill(self, cr, Color(str(pa.get("col", "b8e3cc"))), P.INK, 1)
					P.draw_text_centered(self, f_u, cr.get_center(), clbl, 10, P.INK)
					chip_x += ch_w + 4.0
			# Location OR Hunger / Tribe micro-tag cleanly below passive chips
			var sub_s := MAP.node_name(str(p["node"])) if str(p["node"]) != "" else "Plane"
			if day >= 6 and not bool(p["ate_today"]) and not (p["mods"] as Dictionary).has("blessed"):
				sub_s = "HUNGRY! (-1 HP)"
			elif str(p["tribe"]) != "":
				sub_s = "%s TRIBE" % str(p["tribe"]).to_upper()
			if sub_s.length() > 21:
				sub_s = sub_s.substr(0, 19) + "…"
			var sub_c := P.ROSE_DEEP if sub_s.begins_with("HUNGRY") else P.INK_SOFT
			P.draw_text(self, f_b, Vector2(tx, r.position.y + 106), sub_s, 11, sub_c)
		else:
			var gpr := Rect2(tx, r.position.y + 38, minf(116.0, r.end.x - tx - 8.0), 22.0)
			P.draw_pill(self, gpr, Color("8ff0ff"), P.INK, 2)
			P.draw_text_centered(self, f_u, gpr.get_center(), "GHOST · JURY", 11, P.INK)
			var gsub := "Haunts & Day 15 Vote"
			if _jury_votes.has(pidx):
				gsub = "Voted: %s!" % players[int(_jury_votes[pidx])]["nick"]
			P.draw_text(self, f_b, Vector2(tx, r.position.y + 82), gsub, 12, Color("d8f8ff"))
	return act_cx


## Fanned Hand of Illustrated Active Item Cards!
## - During Move/Parachute (`tucked=true`): peeks neatly BEHIND the active card (zero island overlap!) and pops full-size on hover!
## - During Sunset Camp (`tucked=false`): rises into full hero hand above the active dancing character!
func _draw_active_card_hand(anchor_x: float, tucked: bool = false) -> Dictionary:
	var pidx := _active_pidx()
	if pidx < 0 or pidx >= players.size():
		return {}
	var p: Dictionary = players[pidx]
	if not bool(p["alive"]):
		return {}
	var inv: Array = p["items"]
	if inv.is_empty():
		return {}
	var is_camp := (not tucked and phase == "camp" and _camp_target_item_idx < 0)
	var card_sz := Vector2(96.0, 114.0) if tucked else Vector2(118.0, 140.0)
	var count := inv.size()
	var spread := minf(card_sz.x * (0.80 if tucked else 0.86), (480.0 if tucked else 580.0) / float(maxi(1, count)))
	var total_w := spread * float(maxi(0, count - 1)) + card_sz.x
	var cx := clampf(anchor_x, total_w * 0.5 + 24.0, 1600.0 - total_w * 0.5 - 24.0)
	var base_y := 744.0 if tucked else 660.0

	var card_infos: Array = []
	var hot_ii := -1
	for ii in count:
		var frac := (float(ii) - float(count - 1) * 0.5) / maxf(1.0, float(count - 1) * 0.5) if count > 1 else 0.0
		var rot := frac * (0.11 if tucked else 0.16)
		var arch_y := absf(frac) * (7.0 if tucked else 14.0)
		var cpos := Vector2(cx + (float(ii) - float(count - 1) * 0.5) * spread, base_y + arch_y)
		# When tucked behind bottom cards, restrict hitbox strictly to the peeking top portion so roster clicks never conflict!
		var hit_r := Rect2(cpos.x - card_sz.x * 0.5, cpos.y - card_sz.y * 0.5, card_sz.x, 66.0) if tucked else Rect2(cpos - card_sz * 0.5, card_sz)
		var bi := _add_btn(hit_r, "camp_use", ii) if is_camp else _add_btn(hit_r, "noop", ii)
		var is_hot := _btn_hot(bi)
		if is_hot:
			hot_ii = ii
		card_infos.append({"ii": ii, "pos": cpos, "rot": rot, "hot": is_hot})

	for ci_v in card_infos:
		var ci: Dictionary = ci_v
		if int(ci["ii"]) == hot_ii:
			continue
		ITEMS.draw_item_card(self, _cur_fit, ci["pos"] as Vector2, card_sz, float(ci["rot"]), inv[int(ci["ii"])], false, is_camp, _t)
	if hot_ii >= 0:
		var hci: Dictionary = card_infos[hot_ii]
		var lift_pos := Vector2((hci["pos"] as Vector2).x, 656.0) if tucked else ((hci["pos"] as Vector2) + Vector2(0, -34.0))
		var lift_sz := Vector2(138.0, 166.0)
		if tucked:
			return {"pos": lift_pos, "sz": lift_sz, "item": inv[hot_ii]}
		ITEMS.draw_item_card(self, _cur_fit, lift_pos, lift_sz, 0.0, inv[hot_ii], true, is_camp, _t)
	return {}


## Simple, Crystal-Clear Pop-Up Choice Buttons cleanly BELOW the south coast & ABOVE the bottom cards!
func _draw_turn_choices(anchor_x: float) -> void:
	var pidx := _active_pidx()
	var p: Dictionary = players[pidx]
	var f_u := P.font_ui()
	var inv: Array = p["items"]

	if phase == "parachute":
		var bw := 215.0
		var gap := 12.0
		var n := _drop_choices.size()
		var tw := bw * float(n) + gap * float(maxi(0, n - 1))
		var bx0 := clampf(anchor_x - tw * 0.5, 24.0, 1576.0 - tw)
		var by := 634.0
		var pr := Rect2(bx0 + tw * 0.5 - 165, by - 34, 330, 26)
		P.draw_pill(self, pr, P.PAPER, P.INK, 2)
		P.draw_text_centered(self, f_u, pr.get_center(), "%s: PICK WHERE TO LAND!" % p["nick"], 13, P.INK)
		for ci in n:
			var nid := str(_drop_choices[ci])
			var br := Rect2(bx0 + float(ci) * (bw + gap), by, bw, 44)
			var bi := _add_btn(br, "land", nid)
			P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.PEACH, P.INK, 3)
			P.draw_text_centered(self, f_u, br.get_center(), "LAND: " + MAP.node_name(nid), 13, P.INK)

	elif phase == "move":
		# Always sits cleanly at y=626..672 — ZERO overlap over south coast (<=599) AND clear above tucked cards (>=687)!
		var cur_n := str(p["node"])
		var opts: Array = [cur_n]
		for nid in _reachable:
			if str(nid) != cur_n:
				opts.append(str(nid))
		var show_opts := opts.slice(0, mini(5, opts.size()))
		var bw := minf(260.0, (1480.0 - float(show_opts.size() - 1) * 10.0) / float(show_opts.size()))
		var gap := 10.0
		var tw := bw * float(show_opts.size()) + gap * float(maxi(0, show_opts.size() - 1))
		var bx0 := clampf(anchor_x - tw * 0.5, 24.0, 1576.0 - tw)
		var by := 626.0
		for oi in show_opts.size():
			var nid := str(show_opts[oi])
			var is_stay := (nid == cur_n)
			var br := Rect2(bx0 + float(oi) * (bw + gap), by, bw, 46)
			var bi := _add_btn(br, "move", nid)
			var lbl := "FORAGE HERE" if is_stay else ("MOVE & FORAGE: " + MAP.node_name(nid))
			if lbl.length() > 30:
				lbl = "MOVE & FORAGE: " + MAP.node_name(nid).substr(0, 13) + "…"
			var bg := P.BUTTER if _btn_hot(bi) else (P.BUTTER_SOFT if is_stay else P.MINT)
			P.draw_pill(self, br, bg, P.INK, 3)
			P.draw_text_centered(self, f_u, br.get_center(), lbl, 11 if lbl.length() > 24 else 13, P.INK)

	elif phase == "camp":
		# Individual Sunset Camp turn controls! Keep ALL 12 island nodes 100% unobstructed!
		var bar_y := 604.0 if not inv.is_empty() else 676.0
		if _camp_target_item_idx >= 0 and _camp_target_item_idx < inv.size():
			var it: Dictionary = inv[_camp_target_item_idx]
			var iid := str(it.get("id", ""))
			var allies := _allies_at_node(pidx)
			var actions: Array = []
			if iid == "poisoned_snack":
				actions.append({"lbl": "Plant Bait Here", "act": "camp_bluff", "arg": -1, "col": P.BUTTER})
				for aid in allies.slice(0, 3):
					actions.append({"lbl": "Slip -> %s" % str(players[int(aid)]["nick"]), "act": "camp_bluff", "arg": int(aid), "col": P.PEACH})
			elif str(it.get("kind", "")) == "food":
				actions.append({"lbl": "Eat Self", "act": "camp_target", "arg": pidx, "col": P.MINT})
				for aid in allies.slice(0, 2):
					actions.append({"lbl": "Feed %s" % str(players[int(aid)]["nick"]), "act": "camp_target", "arg": int(aid), "col": P.MINT_SOFT})
					actions.append({"lbl": "Gift -> %s" % str(players[int(aid)]["nick"]), "act": "camp_gift", "arg": int(aid), "col": P.LAVENDER_SOFT})
			elif iid in ["martyr_vial", "scavenger_hook"]:
				for aid in allies.slice(0, 2):
					actions.append({"lbl": ("Heal %s" if iid == "martyr_vial" else "Steal %s") % str(players[int(aid)]["nick"]), "act": "camp_target", "arg": int(aid), "col": P.BUTTER})
				if allies.size() >= 1:
					actions.append({"lbl": "Gift -> %s" % str(players[int(allies[0])]["nick"]), "act": "camp_gift", "arg": int(allies[0]), "col": P.LAVENDER_SOFT})
			elif iid == "miracle_poultice":
				actions.append({"lbl": "Cure Self", "act": "camp_target", "arg": pidx, "col": P.MINT})
				for aid in allies.slice(0, 2):
					actions.append({"lbl": "Cure %s" % str(players[int(aid)]["nick"]), "act": "camp_target", "arg": int(aid), "col": P.MINT_SOFT})
			else:
				actions.append({"lbl": "Play Card Now", "act": "camp_target", "arg": -1, "col": P.MINT})
				for aid in allies.slice(0, 2):
					actions.append({"lbl": "Gift -> %s" % str(players[int(aid)]["nick"]), "act": "camp_gift", "arg": int(aid), "col": P.LAVENDER_SOFT})
			actions.append({"lbl": "Cancel", "act": "camp_cancel_target", "arg": null, "col": P.ROSE_SOFT})
			var bw := minf(165.0, (1240.0 - float(actions.size() - 1) * 8.0) / float(maxi(1, actions.size())))
			var tw := bw * float(actions.size()) + 8.0 * float(maxi(0, actions.size() - 1))
			var bx0 := clampf(anchor_x - tw * 0.5, 24.0, 1576.0 - tw)
			var hdr_r := Rect2(bx0 + tw * 0.5 - 190, bar_y - 36, 380, 28)
			P.draw_pill(self, hdr_r, P.PAPER, P.INK, 2)
			P.draw_text_centered(self, f_u, hdr_r.get_center(), "PLAYING: %s" % str(it["name"]).to_upper(), 13, P.INK)
			for ai in actions.size():
				var a: Dictionary = actions[ai]
				var ar := Rect2(bx0 + float(ai) * (bw + 8.0), bar_y, bw, 44)
				var abi := _add_btn(ar, str(a["act"]), a["arg"])
				P.draw_pill(self, ar, P.BUTTER if _btn_hot(abi) else a["col"], P.INK, 3)
				P.draw_text_centered(self, f_u, ar.get_center(), str(a["lbl"]), 13, P.INK)
		else:
			# Place Camp Toast + "END CAMP TURN" cleanly in the open ocean BESIDE the fanned card hand (zero island overlap!)
			var btn_w := 284.0
			var hand_w := 0.0
			if not inv.is_empty():
				var sp_c := minf(118.0 * 0.86, 580.0 / float(maxi(1, inv.size())))
				hand_w = sp_c * float(maxi(0, inv.size() - 1)) + 118.0
			var hand_cx := clampf(anchor_x, hand_w * 0.5 + 24.0, 1600.0 - hand_w * 0.5 - 24.0)
			var panel_cx := anchor_x
			var panel_y := 664.0
			if not inv.is_empty():
				if hand_cx <= 800.0:
					panel_cx = minf(1380.0, hand_cx + hand_w * 0.5 + 178.0)
				else:
					panel_cx = maxf(220.0, hand_cx - hand_w * 0.5 - 178.0)
				panel_y = 668.0
			if _camp_log != "":
				var cl := _camp_log if _camp_log.length() <= 60 else (_camp_log.substr(0, 57) + "...")
				var lw := clampf(f_u.get_string_size(cl, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 28.0, 280.0, 520.0)
				var lr := Rect2(clampf(panel_cx - lw * 0.5, 24.0, 1576.0 - lw), panel_y - 38.0, lw, 28.0)
				P.draw_pill(self, lr, P.PAPER, P.INK, 2)
				P.draw_text_centered(self, f_u, lr.get_center(), cl, 12, P.INK)
			var er := Rect2(clampf(panel_cx - btn_w * 0.5, 24.0, 1576.0 - btn_w), panel_y, btn_w, 46.0)
			var ebi := _add_btn(er, "camp_end")
			P.draw_pill(self, er, P.BUTTER if _btn_hot(ebi) else P.MINT, P.INK, 3)
			P.draw_text_centered(self, f_u, er.get_center(), "END %s'S CAMP TURN →" % p["nick"], 14, P.INK)


## Compact Quick-Inspect Popover when clicking any player's bottom card!
func _draw_quick_inspect_popover(pidx: int) -> void:
	var p: Dictionary = players[pidx]
	var r := Rect2(560, 110, 480, 350)
	P.draw_card(self, r, P.PAPER, P.INK, 22, 3, 0.28)
	var x := r.position.x + 20.0
	var y := r.position.y + 18.0
	var pxf := _cur_fit * Transform2D(0.0, Vector2(0.55, 0.55), 0.0, Vector2(x + 48, y + 54))
	CAST.draw(self, int(p["cast_id"]), pxf, _t, int(p["mood"]), float(p["mood_t"]), p["passives"])
	draw_set_transform_matrix(_cur_fit)
	P.draw_text(self, P.font_display(), Vector2(x + 104, y + 32), "%s — %s" % [p["nick"], CAST.cast_name(int(p["cast_id"]))], 22, P.INK)
	P.draw_text(self, P.font_ui(), Vector2(x + 104, y + 58), "HP: %d/%d • Trivia: %d/%d • Score: %d" % [int(p["hp"]), int(p["max_hp"]), int(p["trivia_ok"]), int(p["trivia_total"]), rescue_score(p)], 14, P.MINT_DEEP)
	P.draw_text(self, P.font_body(), Vector2(x + 104, y + 82), "Location: %s" % MAP.node_name(str(p["node"])), 14, P.INK_SOFT)
	var py := y + 114.0
	P.draw_text(self, P.font_ui(), Vector2(x, py), "WORN PASSIVES:", 13, P.INK_FAINT)
	py += 22.0
	var pnames: Array = []
	for pid in (p["passives"] as Array):
		var pa := ITEMS.get_passive(str(pid))
		pnames.append("%s (%s)" % [pa["name"], pa["tag"]])
	P.draw_text(self, P.font_body(), Vector2(x, py), ", ".join(pnames) if not pnames.is_empty() else "None yet", 14, P.INK)
	py += 34.0
	P.draw_text(self, P.font_ui(), Vector2(x, py), "CARDS IN HAND (%d/%d):" % [(p["items"] as Array).size(), _max_bag(p)], 13, P.INK_FAINT)
	py += 22.0
	var inames: Array = []
	for it in (p["items"] as Array):
		inames.append(str((it as Dictionary).get("name", "Card")))
	var il := P.wrap_text(", ".join(inames) if not inames.is_empty() else "Empty hand", P.font_body(), 14, 440.0)
	for ln in il.slice(0, 3):
		P.draw_text(self, P.font_body(), Vector2(x, py), ln, 14, P.INK)
		py += 22.0
	var cr := Rect2(r.end.x - 104, r.end.y - 46, 86, 32)
	var cbi := _add_btn(cr, "inspect_close")
	P.draw_pill(self, cr, P.BUTTER if _btn_hot(cbi) else P.MINT, P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), cr.get_center(), "Close", 13, P.INK)


## Island Chronicle Betrayal & Alliance Log Modal!
func _draw_chronicle_modal() -> void:
	_draw_modal_scrim(Color(0.10, 0.08, 0.18, 0.62))
	var r := Rect2(260, 120, 1080, 640)
	P.draw_card(self, r, P.PAPER, P.INK, 26, 4, 0.30)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 174), "ISLAND CHRONICLE", 34, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 208), "Every alliance, betrayal, poison bluff, idol play & rescue twist so far!", 16, P.INK_SOFT)
	var y := 248.0
	if chronicle.is_empty():
		P.draw_text_centered(self, P.font_body(), Vector2(800, 410), "No major island drama recorded yet — survive a few days!", 18, P.INK_FAINT)
	else:
		for ev in chronicle.slice(0, 10):
			var tag := str(ev.get("tag", "INFO"))
			var col := P.ROSE if tag in ["BETRAYAL", "POISON", "FALLEN"] else (P.BUTTER if tag in ["RESCUE", "TRIBAL", "JURY"] else (Color("8ff0ff") if tag == "GHOST" else P.MINT))
			var tr := Rect2(300, y - 14, 134, 26)
			P.draw_pill(self, tr, col, P.INK, 2)
			P.draw_text_centered(self, P.font_ui(), tr.get_center(), "D%d · %s" % [int(ev.get("day", 1)), tag], 11, P.INK)
			var txt := str(ev.get("text", ""))
			if txt.length() > 78:
				txt = txt.substr(0, 75) + "..."
			P.draw_text(self, P.font_body(), Vector2(448, y + 4), txt, 15, P.INK)
			y += 40.0
	var br := Rect2(680, 692, 240, 48)
	var bi := _add_btn(br, "log_toggle")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
	P.draw_text_centered(self, P.font_ui(), br.get_center(), "Close Chronicle", 16, P.INK)


# =================================================================== Modals & Cutscenes

func _draw_passive_draft_modal(is_mid: bool) -> void:
	_draw_modal_scrim(Color(0.22, 0.18, 0.30, 0.42))
	var r := Rect2(260, 130, 1080, 620)
	P.draw_card(self, r, P.PAPER, P.LAVENDER_DEEP, 28, 3, 0.22)
	var pidx := _mid_passive_pidx if is_mid else _draft_idx
	var p: Dictionary = players[pidx]
	var pair := _mid_passive_pair if is_mid else _draft_pair
	var ttl := "%s FOUND A WASHED-UP PASSIVE CRATE!" % p["nick"] if is_mid else "%s: CHOOSE YOUR STARTING PASSIVE GEAR!" % p["nick"]
	var sub := "Pick 1 of these 2 permanent items — you'll wear BOTH passives for the rest of the game!" if is_mid else "You'll also strap on a Parachute before Flight TSI-26 crosses the island..."
	P.draw_text_centered(self, P.font_display(), Vector2(800, 184), ttl, 32, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 222), sub, 17, P.INK_SOFT)

	for ci in mini(2, pair.size()):
		var pa: Dictionary = pair[ci]
		var cr := Rect2(320.0 + float(ci) * 500.0, 264.0, 460.0, 434.0)
		var bi := _add_btn(cr, "mid_passive" if is_mid else "draft", ci)
		var hot := _btn_hot(bi)
		P.draw_card(self, cr, Color(str(pa["col"])).lightened(0.28) if hot else P.PAPER_WARM, P.INK if hot else Color(str(pa["col"])), 24, 3 if hot else 2, 0.10)
		# Live character preview WEARING this passive item!
		var preview_p: Array = (p["passives"] as Array).duplicate()
		preview_p.append(str(pa["id"]))
		var xf := _cur_fit * Transform2D(0.0, Vector2(1.05, 1.05), 0.0, Vector2(cr.get_center().x, cr.position.y + 135.0))
		CAST.draw(self, int(p["cast_id"]), xf, _t, CAST.HAPPY if hot else CAST.IDLE, 0.0, preview_p)
		draw_set_transform_matrix(_cur_fit)
		P.draw_text_centered(self, P.font_display(), Vector2(cr.get_center().x, cr.position.y + 245.0), str(pa["name"]), 26, P.INK)
		var tr := Rect2(cr.get_center().x - 86, cr.position.y + 266, 172, 30)
		P.draw_pill(self, tr, Color(str(pa["col"])), P.INK, 2)
		P.draw_text_centered(self, P.font_ui(), tr.get_center(), str(pa["tag"]), 14, P.INK)
		var dl := P.wrap_text(str(pa["desc"]), P.font_body(), 17, cr.size.x - 48.0)
		var dy := cr.position.y + 324.0
		for ln in dl:
			P.draw_text_centered(self, P.font_body(), Vector2(cr.get_center().x, dy), ln, 17, P.INK_SOFT)
			dy += 24.0
		var br := Rect2(cr.position.x + 80, cr.end.y - 54, cr.size.x - 160, 40)
		P.draw_pill(self, br, P.MINT if hot else P.PAPER, P.INK if hot else P.BORDER_SOFT, 2)
		P.draw_text_centered(self, P.font_ui(), br.get_center(), "Wear This Item!", 16, P.INK)


func _draw_crash_cutscene() -> void:
	# Dramatic pastel airplane explosion + cute parachuting survivors over the ocean!
	var boom_t := _crash_t - 1.3
	if boom_t < 0.0:
		# Flight TSI-26 sputtering across sunlit clouds!
		var px := lerpf(200.0, 820.0, clampf(_crash_t / 1.3, 0.0, 1.0))
		var py := 280.0 + sin(_t * 18.0) * 14.0
		P.draw_pill(self, Rect2(px - 150, py - 38, 300, 76), P.PAPER, P.INK, 3)
		draw_colored_polygon(PackedVector2Array([Vector2(px - 30, py - 10), Vector2(px - 80, py - 110), Vector2(px + 30, py - 10)]), P.PEACH)
		draw_colored_polygon(PackedVector2Array([Vector2(px - 150, py - 24), Vector2(px - 190, py - 88), Vector2(px - 110, py - 24)]), P.MINT)
		draw_circle(Vector2(px - 140, py + 10), 26.0 + sin(_t * 25.0) * 8.0, P.ROSE)
		P.draw_text_centered(self, P.font_display(), Vector2(800, 560), "FLIGHT TSI-26 IS LOSING ALTITUDE!!", 44, P.ROSE_DEEP, true)
	else:
		# KABOOM!! Pastel Ghibli cloud burst + everyone drifting down on cute parachutes!!
		var r := clampf(boom_t * 260.0, 20.0, 320.0)
		var fade := clampf(1.0 - boom_t / 2.2, 0.0, 1.0)
		if fade > 0.01:
			draw_circle(Vector2(800, 300), r, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, fade * 0.7))
			draw_circle(Vector2(720, 260), r * 0.65, Color(P.PEACH.r, P.PEACH.g, P.PEACH.b, fade * 0.8))
			draw_circle(Vector2(890, 280), r * 0.62, Color(P.ROSE.r, P.ROSE.g, P.ROSE.b, fade * 0.8))
			P.draw_text_centered(self, P.font_display(), Vector2(800, 290), "KABOOM!!", 76, P.INK)
		# Adorable characters drifting down under pastel parachutes!
		for i in players.size():
			var p: Dictionary = players[i]
			var cx := 260.0 + (float(i) + 0.5) * (1080.0 / float(maxi(1, players.size())))
			var cy := 320.0 + boom_t * 95.0 + sin(_t * 3.0 + float(i)) * 18.0
			# Parachute canopy + cords!
			draw_arc(Vector2(cx, cy - 58), 40.0, PI, TAU, 20, P.MINT if i % 2 == 0 else P.PEACH, 24.0, true)
			draw_line(Vector2(cx - 32, cy - 58), Vector2(cx - 10, cy - 18), P.INK, 2.0)
			draw_line(Vector2(cx + 32, cy - 58), Vector2(cx + 10, cy - 18), P.INK, 2.0)
			CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.45, 0.45), 0.0, Vector2(cx, cy)), _t, CAST.SCARED, 0.0, p["passives"])
			draw_set_transform_matrix(_cur_fit)
	var sr := Rect2(680, 790, 240, 48)
	var bi := _add_btn(sr, "crash_skip")
	P.draw_pill(self, sr, P.BUTTER if _btn_hot(bi) else P.PAPER, P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), sr.get_center(), "Continue →", 18, P.INK)


func _draw_title_card() -> void:
	# Glorious zoomed-out island behind sunlit Survivor-style pastel Title Card!
	MAP.draw_island(self, Rect2(140, 60, 1320, 780), _t, "day", "rose_breeze")
	var cr := Rect2(310, 220, 980, 440)
	P.draw_card(self, cr, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.94), P.BUTTER_DEEP, 36, 4, 0.24)
	var mode_tag := "MCAT MODE (CALIFORNIA 515–528)" if (bank != null and bank.is_mcat()) else "CLASSIC EDITION (3,010 QUESTIONS)"
	var tr := Rect2(570, 256, 460, 36)
	P.draw_pill(self, tr, P.MINT if (bank != null and bank.is_mcat()) else P.LAVENDER, P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), tr.get_center(), mode_tag, 15, P.INK)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 355), "TRIVIA SURVIVAL ISLAND", 60, P.INK, true)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 422), "15 Days  •  12 Locations  •  Cooperate, Betray, Answer Tough Trivia, Escape Alive!", 20, P.INK_SOFT)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 460), "%d Castaways drifting down with Parachutes — Rescue Rules reveal on Day 5!" % players.size(), 18, P.MINT_DEEP)
	var br := Rect2(610, 540, 380, 68)
	var bi := _add_btn(br, "title_go")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
	P.draw_text_centered(self, P.font_display(), br.get_center(), "Deploy Parachutes! →", 26, P.INK)


func _draw_morning_modal() -> void:
	_draw_modal_scrim(Color(0.22, 0.18, 0.30, 0.35))
	var r := Rect2(340, 190, 920, 480)
	P.draw_card(self, r, P.PAPER, P.MINT_DEEP, 28, 3, 0.20)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 252), "DAWN OF DAY %d" % day, 46, P.INK)
	var sub := "Today's Fair Scrambled Turn Order (nobody repeats yesterday's slot!):"
	P.draw_text_centered(self, P.font_body(), Vector2(800, 298), sub, 18, P.INK_SOFT)
	var ord_names: Array = []
	for si in turn_order.size():
		ord_names.append("#%d %s" % [si + 1, players[int(turn_order[si])]["nick"]])
	var ol := P.wrap_text("   →   ".join(ord_names), P.font_ui(), 20, 820.0)
	var oy := 352.0
	for ln in ol:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, oy), ln, 20, P.LAVENDER_DEEP)
		oy += 30.0
	P.draw_text_centered(self, P.font_body(), Vector2(800, 456), "Active Weather: %s — %s" % [weather["name"], weather["desc"]], 16, P.PERIWINKLE_DEEP)
	if day == 4:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 496), "Heads up: Rescue Parameters reveal TOMORROW (Day 5) — & hidden Passive Crates start appearing!", 15, P.PEACH_DEEP)
	elif day == 6:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 496), "THE SQUEEZE BEGINS! Eat food at Camp to avoid -1 Hunger HP — & a Golden Supply Drop lands TOMORROW at Emerald Falls!", 14, P.ROSE_DEEP)
	elif day == 7 and supply_drop_node != "":
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 496), "GOLDEN SUPPLY DROP LANDED AT EMERALD FALLS! First survivor there chooses: Solo Feast + Idol, or Share with All!", 15, P.BUTTER_DEEP)
	elif day == 10 and _living_indices().size() >= 3:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 496), "TONIGHT AFTER CAMP: SURVIVOR TRIBAL COUNCIL! Vote 1 survivor to Exile (Hidden Immunity Idols can block votes!)", 15, P.ROSE_DEEP)
	elif day == 11:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 496), "FINAL STRETCH (DAYS 11–15)! Night exposure (-1 Weather HP), harsher storms, & missed Forage costs -2 HP!", 14, P.ROSE_DEEP)
	elif day >= 13 and not scenario.is_empty():
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 496), "RESCUE COUNTDOWN: Reach %s by Day 15!" % MAP.node_name(str(scenario["rescue_node"])), 17, P.ROSE_DEEP)
	var br := Rect2(610, 566, 380, 62)
	var bi := _add_btn(br, "morning_go")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
	P.draw_text_centered(self, P.font_display(), br.get_center(), "Begin Move & Forage →", 24, P.INK)


func _draw_day5_modal() -> void:
	_draw_modal_scrim(Color(0.18, 0.14, 0.28, 0.56))
	var r := Rect2(220, 120, 1160, 640)
	P.draw_card(self, r, P.PAPER, P.BUTTER_DEEP, 30, 4, 0.25)
	var badge := Rect2(570, 150, 460, 38)
	P.draw_pill(self, badge, P.BUTTER, P.BUTTER_DEEP, 2)
	P.draw_text_centered(self, P.font_ui(), badge.get_center(), "DAY 5 RESCUE PARAMETERS REVEALED!", 16, P.INK)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 240), str(scenario.get("name", "")), 42, P.INK)
	P.draw_text_centered(self, P.font_ui(), Vector2(800, 282), str(scenario.get("subtitle", "")), 19, P.PEACH_DEEP)
	var lines := P.wrap_text(str(scenario.get("summary", "")), P.font_body(), 20, 1020.0)
	var y := 342.0
	for ln in lines:
		P.draw_text_centered(self, P.font_body(), Vector2(800, y), ln, 20, P.INK)
		y += 32.0
	var tw_r := Rect2(290, y + 14, 1020, 72)
	P.draw_card(self, tw_r, P.LAVENDER_SOFT, P.LAVENDER_DEEP, 16, 2, 0.04)
	var tw_lines := P.wrap_text("TWIST: " + str(scenario.get("twist", "")), P.font_ui(), 16, tw_r.size.x - 44.0)
	var tw_y := tw_r.get_center().y - float(tw_lines.size() - 1) * 12.0
	for tw_ln in tw_lines:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, tw_y), tw_ln, 16, P.LAVENDER_DEEP)
		tw_y += 24.0
	if str(scenario.get("id", "")) == "divided_tribes":
		var c_n: Array = []
		var m_n: Array = []
		for p in players:
			if str(p["tribe"]) == "coral": c_n.append(str(p["nick"]))
			elif str(p["tribe"]) == "mint": m_n.append(str(p["nick"]))
		P.draw_text_centered(self, P.font_ui(), Vector2(800, tw_r.end.y + 34), "CORAL TRIBE: %s   vs.   MINT TRIBE: %s" % [", ".join(c_n), ", ".join(m_n)], 18, P.PEACH_DEEP)
	elif str(scenario.get("id", "")) == "limited_chopper":
		var seats := maxi(1, int(ceili(float(maxi(1, _living_indices().size())) * 0.5)))
		P.draw_text_centered(self, P.font_ui(), Vector2(800, tw_r.end.y + 34), "BASE SEATS: %d / %d survivors  •  FUEL 6 CELLS = UNLIMITED SEATS FOR EVERYONE AT SIGNAL BLUFFS!" % [seats, _living_indices().size()], 16, P.MINT_DEEP)
	var br := Rect2(600, 668, 400, 60)
	var bi := _add_btn(br, "day5_go")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
	P.draw_text_centered(self, P.font_display(), br.get_center(), "Got It — Start Day 5! →", 23, P.INK)


func _draw_trivia_modal(is_encounter: bool) -> void:
	_draw_modal_scrim(Color(0.18, 0.14, 0.28, 0.52))
	var r := Rect2(200, 82, 1200, 646)
	P.draw_card(self, r, P.PAPER, P.ROSE_DEEP if is_encounter else P.MINT_DEEP, 28, 3, 0.24)
	var p: Dictionary = players[_active_pidx()]
	var hdr := ("ENCOUNTER TRIVIA: " + str(_cur_enc.get("title", ""))) if is_encounter else ("%s's FORAGE TRIVIA  •  Found: %s!" % [p["nick"], str(_forage_first_item.get("name", ""))])
	var hr := Rect2(240, 104, 1120, 40)
	P.draw_pill(self, hr, P.ROSE_SOFT if is_encounter else P.MINT_SOFT, P.ROSE_DEEP if is_encounter else P.MINT_DEEP, 2)
	P.draw_text_centered(self, P.font_ui(), hr.get_center(), hdr, 17, P.INK)

	# Jackbox Character Reaction: active survivor sweating & thinking with animated "?" bubbles!
	var cpos := Vector2(284.0, 238.0)
	draw_circle(cpos + Vector2(0, 4), 52.0, P.BUTTER_SOFT if not is_encounter else P.ROSE_SOFT)
	draw_arc(cpos + Vector2(0, 4), 52.0, 0.0, TAU, 28, P.INK, 3.0, true)
	var wobble := sin(_t * 4.5) * 0.07
	CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D(wobble, Vector2(0.62, 0.62), 0.0, cpos + Vector2(0, 6)), _t, CAST.CONFUSED, 0.0, p["passives"])
	draw_set_transform_matrix(_cur_fit)
	# Animated cartoon sweat-drop & bobbing "?" thought bubbles!
	var drop_y := cpos.y - 26.0 + fposmod(_t * 24.0, 18.0)
	draw_circle(Vector2(cpos.x + 34.0, drop_y), 5.0, Color("56d0ff"))
	draw_colored_polygon(PackedVector2Array([Vector2(cpos.x + 34.0, drop_y - 10.0), Vector2(cpos.x + 29.0, drop_y - 1.0), Vector2(cpos.x + 39.0, drop_y - 1.0)]), Color("56d0ff"))
	var q_bob := sin(_t * 6.0) * 5.0
	P.draw_pill(self, Rect2(cpos.x - 48, cpos.y - 68 + q_bob, 30, 26), P.BUTTER, P.INK, 2)
	P.draw_text_centered(self, P.font_display(), Vector2(cpos.x - 33, cpos.y - 55 + q_bob), "?", 18, P.INK)
	P.draw_pill(self, Rect2(cpos.x + 24, cpos.y - 62 - q_bob, 26, 24), P.LAVENDER_SOFT, P.INK, 2)
	P.draw_text_centered(self, P.font_display(), Vector2(cpos.x + 37, cpos.y - 50 - q_bob), "?", 15, P.INK)
	P.draw_text_centered(self, P.font_ui(), Vector2(cpos.x, cpos.y + 70), str(p["nick"]), 14, P.INK)

	# Auto-scaled question stem (inset safely to the right of the reacting character!)
	var q_str := str(_cur_q.get("question", ""))
	var f_q := P.font_display()
	var q_fs := 27
	var ql := P.wrap_text(q_str, f_q, q_fs, 960.0)
	if ql.size() > 3:
		q_fs = 22
		ql = P.wrap_text(q_str, f_q, q_fs, 960.0)
	if ql.size() > 5:
		q_fs = 18
		ql = P.wrap_text(q_str, f_q, q_fs, 960.0)
	var qy := 188.0
	for ln in ql:
		P.draw_text_centered(self, f_q, Vector2(858, qy), ln, q_fs, P.INK)
		qy += float(q_fs) * 1.32

	# 4 Crisp Answer Cards (2x2 grid — also press 1-4!)
	var choices: Array = _cur_q.get("choices", [])
	var letters := ["1 • A", "2 • B", "3 • C", "4 • D"]
	var ay0 := maxf(352.0, qy + 16.0)
	for ci in mini(4, choices.size()):
		var col_i := ci % 2
		var row_i := ci / 2
		var cr := Rect2(250.0 + float(col_i) * 560.0, ay0 + float(row_i) * 114.0, 540.0, 96.0)
		var elim := ci in _q_eliminated
		var bi := _add_btn(cr, "answer_enc" if is_encounter else "answer_forage", ci) if not elim else -1
		var hot := bi >= 0 and _btn_hot(bi)
		var bg := Color("e6e0ec") if elim else (P.BUTTER if hot else P.PAPER_WARM)
		P.draw_card(self, cr, bg, P.INK if hot else P.LAVENDER, 18, 3 if hot else 2, 0.08)
		var lp := Rect2(cr.position.x + 14, cr.get_center().y - 16, 62, 32)
		P.draw_pill(self, lp, P.LAVENDER if not elim else P.BORDER_SOFT, P.INK, 1)
		P.draw_text_centered(self, P.font_ui(), lp.get_center(), letters[ci], 13, P.INK)
		var txt := "(Eliminated by Encyclopedia)" if elim else str(choices[ci])
		var cl := P.wrap_text(txt, P.font_body(), 18, cr.size.x - 102.0)
		var cy := cr.get_center().y - float(cl.size() - 1) * 11.0
		for cln in cl:
			P.draw_text(self, P.font_body(), Vector2(cr.position.x + 88, cy + 5), cln, 18, P.INK_FAINT if elim else P.INK)
			cy += 22.0

	# Optional Scholar's Monocle 1/Forage Reroll Button!
	if not is_encounter and not _q_rerolled and _has_passive(p, "monocle"):
		var rr := Rect2(620, r.end.y - 52, 360, 40)
		var rbi := _add_btn(rr, "reroll_q")
		P.draw_pill(self, rr, P.LAVENDER if _btn_hot(rbi) else P.LAVENDER_SOFT, P.LAVENDER_DEEP, 2)
		P.draw_text_centered(self, P.font_ui(), rr.get_center(), "Scholar's Monocle: Reroll Question (1/1)", 15, P.INK)


func _draw_forage_result_modal() -> void:
	_draw_modal_scrim(Color(0.20, 0.16, 0.28, 0.48))
	var r := Rect2(240, 152, 1120, 520)
	var ok := not _forage_second_item.is_empty()
	P.draw_card(self, r, P.PAPER, P.MINT_DEEP if ok else P.PEACH_DEEP, 28, 3, 0.22)
	var p: Dictionary = players[_active_pidx()]

	# Jackbox Victory Leap OR Sad Slump Reaction Character on the left!
	var cpos := Vector2(382.0, 390.0)
	draw_circle(cpos, 76.0, P.MINT_SOFT if ok else P.ROSE_SOFT)
	draw_arc(cpos, 76.0, 0.0, TAU, 32, P.INK, 3.5, true)
	var hop := (-absf(sin(_t * 8.5)) * 16.0) if ok else (sin(_t * 2.5) * 2.0)
	var mood_now := CAST.HAPPY if ok else (CAST.SCARED if day >= 6 else CAST.SAD)
	CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D((sin(_t * 8.5) * 0.12 if ok else 0.0), Vector2(0.84, 0.84), 0.0, cpos + Vector2(0, 12.0 + hop)), _t * (1.35 if ok else 1.0), mood_now, 0.0, p["passives"])
	draw_set_transform_matrix(_cur_fit)
	if ok:
		for si in 5:
			var ang := float(si) * TAU / 5.0 + _t * 1.8
			var sp := cpos + Vector2(cos(ang) * 86.0, sin(ang) * 70.0)
			P.draw_text_centered(self, P.font_ui(), sp, "★", 18, P.BUTTER if si % 2 == 0 else P.MINT_DEEP)
	else:
		# Cute comic gloomy raincloud above head!
		draw_circle(cpos + Vector2(-12, -88), 16.0, Color("8a8aa8"))
		draw_circle(cpos + Vector2(8, -92), 20.0, Color("767696"))
		draw_circle(cpos + Vector2(24, -86), 14.0, Color("8a8aa8"))
		for ri in 3:
			var ry := cpos.y - 68.0 + fposmod(_t * 36.0 + float(ri) * 7.0, 18.0)
			draw_line(Vector2(cpos.x - 8 + float(ri) * 14, ry), Vector2(cpos.x - 10 + float(ri) * 14, ry + 7), Color("56b4e9"), 2.4)
	P.draw_text_centered(self, P.font_ui(), Vector2(cpos.x, cpos.y + 96), "%s (%d/%d HP)" % [p["nick"], int(p["hp"]), int(p["max_hp"])], 15, P.INK)

	# Result Headline, Loot Summary, Illustrated Drawn Item Card(s) & Optional MCAT Study Note!
	var rx := 906.0
	P.draw_text_centered(self, P.font_display(), Vector2(rx, 214), "BONUS LOOT EARNED!" if ok else "FORAGE COMPLETE", 38, P.MINT_DEEP if ok else P.PEACH_DEEP)
	var nl := P.wrap_text(_forage_note, P.font_ui(), 18, 780.0)
	var y := 268.0
	for ln in nl:
		P.draw_text_centered(self, P.font_ui(), Vector2(rx, y), ln, 18, P.INK)
		y += 26.0
	var expl := str(_cur_q.get("explanation", "")).strip_edges()
	if expl != "":
		var er := Rect2(520, maxf(y + 12.0, 344.0), 772, 146)
		P.draw_card(self, er, P.MINT_SOFT, P.MINT_DEEP, 16, 2, 0.0)
		var el := P.wrap_text("Study Note: " + expl, P.font_body(), 16, 730.0)
		var ey := er.position.y + 28.0
		for eli in mini(5, el.size()):
			P.draw_text(self, P.font_body(), Vector2(er.position.x + 20, ey), el[eli], 16, P.INK)
			ey += 23.0
	else:
		# Showcase the actual illustrated playing card(s) added to the player's hand!
		var cards_won: Array = []
		if not _forage_first_item.is_empty():
			cards_won.append(_forage_first_item)
		if not _forage_second_item.is_empty():
			cards_won.append(_forage_second_item)
		var card_y := maxf(y + 92.0, 446.0)
		for ci in cards_won.size():
			var off_x := (float(ci) - float(cards_won.size() - 1) * 0.5) * 168.0
			var rot := (-0.06 if ci == 0 else 0.06) if cards_won.size() == 2 else 0.0
			ITEMS.draw_item_card(self, _cur_fit, Vector2(rx + off_x, card_y), Vector2(132.0, 158.0), rot, cards_won[ci], ci == 1, false, _t)
	var br := Rect2(716, 588, 380, 58)
	var bi := _add_btn(br, "forage_next")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
	P.draw_text_centered(self, P.font_display(), br.get_center(), "Next Survivor →", 24, P.INK)


func _draw_supply_drop_modal() -> void:
	_draw_modal_scrim(Color(0.20, 0.16, 0.28, 0.54))
	var r := Rect2(260, 170, 1080, 540)
	P.draw_card(self, r, P.PAPER, P.BUTTER_DEEP, 30, 4, 0.25)
	var p: Dictionary = players[_supply_drop_pidx]
	var badge := Rect2(580, 198, 440, 36)
	P.draw_pill(self, badge, P.BUTTER, P.BUTTER_DEEP, 2)
	P.draw_text_centered(self, P.font_ui(), badge.get_center(), "DAY 7 GOLDEN SURVIVOR SUPPLY DROP!", 15, P.INK)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 282), "%s REACHED THE PARACHUTE CRATE FIRST!" % p["nick"], 34, P.INK)
	CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.72, 0.72), 0.0, Vector2(800, 366)), _t, CAST.HAPPY, 0.0, p["passives"])
	draw_set_transform_matrix(_cur_fit)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 456), "Will you look out for yourself — or lift the entire island?", 20, P.INK_SOFT)
	var b1 := Rect2(310, 514, 460, 146)
	var b2 := Rect2(830, 514, 460, 146)
	var i1 := _add_btn(b1, "supply_drop", false)
	var i2 := _add_btn(b2, "supply_drop", true)
	P.draw_card(self, b1, P.PEACH if _btn_hot(i1) else P.PEACH_SOFT, P.PEACH_DEEP, 20, 3 if _btn_hot(i1) else 2, 0.08)
	P.draw_text_centered(self, P.font_display(), Vector2(b1.get_center().x, b1.position.y + 44), "Claim Solo Feast!", 24, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(b1.get_center().x, b1.position.y + 84), "+3 HP, Well Fed tonight,", 16, P.INK_SOFT)
	P.draw_text_centered(self, P.font_ui(), Vector2(b1.get_center().x, b1.position.y + 112), "+ FREE Hidden Immunity Idol!", 16, P.PEACH_DEEP)
	P.draw_card(self, b2, P.MINT if _btn_hot(i2) else P.MINT_SOFT, P.MINT_DEEP, 20, 3 if _btn_hot(i2) else 2, 0.08)
	P.draw_text_centered(self, P.font_display(), Vector2(b2.get_center().x, b2.position.y + 44), "Airdrop to Everyone!", 24, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(b2.get_center().x, b2.position.y + 84), "ALL living players gain +1 HP,", 16, P.INK_SOFT)
	P.draw_text_centered(self, P.font_ui(), Vector2(b2.get_center().x, b2.position.y + 112), "Well Fed + 1 Item (+3 Rescue Score!)", 16, P.MINT_DEEP)


func _draw_tribal_council_modal() -> void:
	_draw_modal_scrim(Color(0.14, 0.10, 0.22, 0.62))
	var r := Rect2(220, 126, 1160, 628)
	P.draw_card(self, r, P.PAPER, P.ROSE_DEEP, 30, 4, 0.26)
	var badge := Rect2(560, 152, 480, 36)
	P.draw_pill(self, badge, P.ROSE, P.ROSE_DEEP, 2)
	P.draw_text_centered(self, P.font_ui(), badge.get_center(), "DAY 10 SURVIVOR TRIBAL COUNCIL!", 16, P.INK)
	var alive := _living_indices()

	if _tribal_step == "idols":
		P.draw_text_centered(self, P.font_display(), Vector2(800, 238), "ANY HIDDEN IMMUNITY IDOLS?", 38, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(800, 286), "Playing an Idol before votes are cast negates ALL votes against you and deflects Exile to the runner-up!", 18, P.INK_SOFT)
		var holders: Array = []
		for pidx in alive:
			for it in (players[int(pidx)]["items"] as Array):
				if str((it as Dictionary).get("id", "")) == "immunity_idol":
					holders.append(int(pidx))
					break
		var y := 346.0
		for hidx in holders:
			var hp: Dictionary = players[hidx]
			var played := bool(_tribal_immune.get(hidx, false))
			var hr := Rect2(470, y, 660, 56)
			if played:
				P.draw_pill(self, hr, P.BUTTER, P.BUTTER_DEEP, 2)
				P.draw_text_centered(self, P.font_ui(), hr.get_center(), "%s PLAYED A HIDDEN IMMUNITY IDOL! (IMMUNE!)" % hp["nick"], 17, P.INK)
			else:
				var hbi := _add_btn(hr, "tribal_idol", hidx)
				P.draw_pill(self, hr, P.BUTTER if _btn_hot(hbi) else P.BUTTER_SOFT, P.INK, 2)
				P.draw_text_centered(self, P.font_ui(), hr.get_center(), "%s: Play Hidden Immunity Idol Now!" % hp["nick"], 18, P.INK)
			y += 72.0
		var br := Rect2(580, 660, 440, 60)
		var bi := _add_btn(br, "tribal_to_vote")
		P.draw_pill(self, br, P.MINT if _btn_hot(bi) else P.PEACH, P.INK, 3)
		P.draw_text_centered(self, P.font_display(), br.get_center(), "Proceed to Open Votes →", 23, P.INK)
	elif _tribal_step == "vote":
		var vidx := int(alive[clampi(_tribal_voter_pos, 0, alive.size() - 1)])
		var vp: Dictionary = players[vidx]
		P.draw_text_centered(self, P.font_display(), Vector2(800, 232), "%s'S VOTE: EXILE TO EMBER CALDERA" % vp["nick"], 34, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(800, 274), "The exiled player moves to Ember Caldera (-2 HP); everyone else shares a Tribal Feast (+2 HP & Well Fed)!", 17, P.INK_SOFT)
		var cands: Array = []
		for pidx in alive:
			if int(pidx) != vidx:
				cands.append(int(pidx))
		var cols := mini(4, maxi(1, cands.size()))
		var cw := 230.0
		var ch := 162.0
		var gap := 18.0
		for ci in cands.size():
			var tidx := int(cands[ci])
			var tp: Dictionary = players[tidx]
			var row_i := ci / cols
			var col_i := ci % cols
			var row_cnt := mini(cols, cands.size() - row_i * cols)
			var rx0 := 800.0 - (float(row_cnt) * cw + float(row_cnt - 1) * gap) * 0.5
			var cr := Rect2(rx0 + float(col_i) * (cw + gap), 314.0 + float(row_i) * (ch + 16.0), cw, ch)
			var cbi := _add_btn(cr, "tribal_vote", tidx)
			P.draw_card(self, cr, P.ROSE if _btn_hot(cbi) else P.PAPER_WARM, P.INK if _btn_hot(cbi) else P.ROSE_DEEP, 18, 3 if _btn_hot(cbi) else 2, 0.08)
			CAST.draw(self, int(tp["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.46, 0.46), 0.0, Vector2(cr.get_center().x, cr.position.y + 56)), _t, CAST.SCARED if _btn_hot(cbi) else CAST.IDLE, 0.0, tp["passives"])
			draw_set_transform_matrix(_cur_fit)
			P.draw_text_centered(self, P.font_ui(), Vector2(cr.get_center().x, cr.position.y + 114), str(tp["nick"]), 18, P.INK)
			var info_s := "%d/%d HP • %d Trivia" % [int(tp["hp"]), int(tp["max_hp"]), int(tp["trivia_ok"])]
			if bool(_tribal_immune.get(tidx, false)):
				info_s = "★ IDOL IMMUNE ★"
			P.draw_text_centered(self, P.font_body(), Vector2(cr.get_center().x, cr.position.y + 138), info_s, 13, P.BUTTER_DEEP if bool(_tribal_immune.get(tidx, false)) else P.INK_SOFT)
	else:
		P.draw_text_centered(self, P.font_display(), Vector2(800, 240), "THE TRIBE HAS SPOKEN!", 40, P.INK)
		var y := 316.0
		for ln in _tribal_lines:
			var wl := P.wrap_text(str(ln), P.font_ui(), 20, 1020.0)
			for wln in wl:
				P.draw_text_centered(self, P.font_ui(), Vector2(800, y), wln, 20, P.ROSE_DEEP if str(ln).contains("IDOL") else P.INK)
				y += 32.0
			y += 10.0
		var br := Rect2(580, 660, 440, 60)
		var bi := _add_btn(br, "tribal_done")
		P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.LAVENDER, P.INK, 3)
		P.draw_text_centered(self, P.font_display(), br.get_center(), "Enter Night 10 →", 23, P.INK)


func _draw_weather_modal() -> void:
	_draw_modal_scrim(Color(0.10, 0.10, 0.22, 0.56))
	var r := Rect2(310, 200, 980, 460)
	P.draw_card(self, r, P.PAPER, P.PERIWINKLE_DEEP, 28, 3, 0.24)
	P.draw_text_centered(self, P.font_ui(), Vector2(800, 248), "NIGHT %d WEATHER FORECAST (PERSISTS INTO TOMORROW)" % day, 16, P.PERIWINKLE_DEEP)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 304), str(weather.get("name", "")), 44, P.INK)
	var wl := P.wrap_text(_weather_log, P.font_body(), 19, 880.0)
	var y := 366.0
	for ln in wl:
		P.draw_text_centered(self, P.font_body(), Vector2(800, y), ln, 19, P.INK_SOFT)
		y += 29.0
	var br := Rect2(540, 572, 520, 60)
	var bi := _add_btn(br, "weather_go")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.LAVENDER, P.INK, 3)
	var gcnt := _ghost_indices().size()
	var wbtn_lbl := ("Ghost Spirits (%d) & Encounters (%d) →" % [gcnt, _enc_nodes.size()]) if gcnt > 0 else ("Resolve Night Encounters (%d) →" % _enc_nodes.size())
	P.draw_text_centered(self, P.font_display(), br.get_center(), wbtn_lbl, 21, P.INK)


## Ghost / Survivor Jury Night Action Modal — eliminated friends stay playfully involved EVERY night!
func _draw_ghost_turn_modal() -> void:
	_draw_modal_scrim(Color(0.08, 0.08, 0.22, 0.62))
	var r := Rect2(220, 128, 1160, 608)
	P.draw_card(self, r, P.PAPER, Color("48c9e0"), 30, 4, 0.28)
	var gidx := int(_ghost_queue[clampi(_ghost_pos, 0, maxi(0, _ghost_queue.size() - 1))])
	var gp: Dictionary = players[gidx]
	var badge := Rect2(540, 152, 520, 36)
	P.draw_pill(self, badge, Color("8ff0ff"), P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), badge.get_center(), "ISLAND GHOST SPIRIT ACTION  •  NIGHT %d" % day, 15, P.INK)

	# Floating Ghost Portrait beside header
	var gpos := Vector2(304.0, 232.0)
	draw_circle(gpos, 48.0, Color(0.56, 0.94, 1.0, 0.35))
	CAST.draw(self, int(gp["cast_id"]), _cur_fit * Transform2D(sin(_t * 3.0) * 0.08, Vector2(0.56, 0.56), 0.0, gpos + Vector2(0, sin(_t * 4.0) * 5.0)), _t, CAST.IDLE, 0.0, gp["passives"])
	draw_set_transform_matrix(_cur_fit)

	if _ghost_power == "":
		P.draw_text_centered(self, P.font_display(), Vector2(830, 234), "GHOST %s'S SPIRIT POWER!" % gp["nick"], 36, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(830, 274), "Fallen castaways haunt & bless from beyond — and vote on the Day 15 Survivor Jury!", 17, P.INK_SOFT)
		var powers := [
			{"id": "breeze", "title": "Guardian Breeze", "sub": "Bless a living ally: +1 HP & Well Fed tonight!", "col": P.MINT, "soft": P.MINT_SOFT},
			{"id": "haunt", "title": "Spooky Haunt", "sub": "Curse a rival: -1 Mystery HP & Confused (1d)!", "col": P.LAVENDER, "soft": P.LAVENDER_SOFT},
			{"id": "hint", "title": "Whisper 50/50 Hint", "sub": "Help an ally's next Trivia: eliminates 2 wrong options!", "col": P.BUTTER, "soft": P.BUTTER_SOFT},
		]
		for pi in powers.size():
			var pw: Dictionary = powers[pi]
			var cr := Rect2(268.0 + float(pi) * 362.0, 326.0, 340.0, 268.0)
			var bi := _add_btn(cr, "ghost_power", pw["id"])
			var hot := _btn_hot(bi)
			P.draw_card(self, cr, pw["col"] if hot else pw["soft"], P.INK, 22, 4 if hot else 2, 0.10)
			P.draw_text_centered(self, P.font_display(), Vector2(cr.get_center().x, cr.position.y + 68), str(pw["title"]), 25, P.INK)
			var pl := P.wrap_text(str(pw["sub"]), P.font_body(), 17, 290.0)
			var py := cr.position.y + 132.0
			for pln in pl:
				P.draw_text_centered(self, P.font_body(), Vector2(cr.get_center().x, py), pln, 17, P.INK_SOFT)
				py += 26.0
			var pill_r := Rect2(cr.position.x + 68, cr.end.y - 58, cr.size.x - 136, 38)
			P.draw_pill(self, pill_r, P.BUTTER if hot else P.PAPER, P.INK, 2)
			P.draw_text_centered(self, P.font_ui(), pill_r.get_center(), "Choose Power →", 14, P.INK)
		var pr := Rect2(670, 646, 260, 44)
		var pbi := _add_btn(pr, "ghost_power", "pass")
		P.draw_pill(self, pr, P.ROSE_SOFT if _btn_hot(pbi) else P.PAPER_WARM, P.INK, 2)
		P.draw_text_centered(self, P.font_ui(), pr.get_center(), "Rest Quietly Tonight", 15, P.INK)
	else:
		var pname := "GUARDIAN BREEZE (+1 HP)" if _ghost_power == "breeze" else ("SPOOKY HAUNT (-1 MYSTERY HP)" if _ghost_power == "haunt" else "WHISPER 50/50 TRIVIA HINT")
		P.draw_text_centered(self, P.font_display(), Vector2(830, 232), "%s: PICK A LIVING SURVIVOR!" % gp["nick"], 34, P.INK)
		P.draw_text_centered(self, P.font_ui(), Vector2(830, 272), "Using: %s" % pname, 18, P.LAVENDER_DEEP)
		var alive := _living_indices()
		var cols := mini(4, maxi(1, alive.size()))
		var cw := 236.0
		var ch := 162.0
		var gap := 18.0
		for ci in alive.size():
			var tidx := int(alive[ci])
			var tp: Dictionary = players[tidx]
			var row_i := ci / cols
			var col_i := ci % cols
			var row_cnt := mini(cols, alive.size() - row_i * cols)
			var rx0 := 800.0 - (float(row_cnt) * cw + float(row_cnt - 1) * gap) * 0.5
			var cr := Rect2(rx0 + float(col_i) * (cw + gap), 312.0 + float(row_i) * (ch + 16.0), cw, ch)
			var cbi := _add_btn(cr, "ghost_target", tidx)
			var hot := _btn_hot(cbi)
			P.draw_card(self, cr, (P.LAVENDER if _ghost_power == "haunt" else P.MINT) if hot else P.PAPER_WARM, P.INK, 18, 3 if hot else 2, 0.08)
			CAST.draw(self, int(tp["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.46, 0.46), 0.0, Vector2(cr.get_center().x, cr.position.y + 56)), _t, (CAST.SCARED if _ghost_power == "haunt" else CAST.HAPPY) if hot else CAST.IDLE, 0.0, tp["passives"])
			draw_set_transform_matrix(_cur_fit)
			P.draw_text_centered(self, P.font_ui(), Vector2(cr.get_center().x, cr.position.y + 114), str(tp["nick"]), 18, P.INK)
			P.draw_text_centered(self, P.font_body(), Vector2(cr.get_center().x, cr.position.y + 138), "%d/%d HP • %s" % [int(tp["hp"]), int(tp["max_hp"]), MAP.node_name(str(tp["node"]))], 12, P.INK_SOFT)
		var bkr := Rect2(680, 656, 240, 44)
		var bkbi := _add_btn(bkr, "ghost_back")
		P.draw_pill(self, bkr, P.BUTTER if _btn_hot(bkbi) else P.PAPER_WARM, P.INK, 2)
		P.draw_text_centered(self, P.font_ui(), bkr.get_center(), "← Pick Different Power", 14, P.INK)


## Day 15 Survivor Jury Vote Modal — every eliminated Ghost awards +2 Rescue Score!
func _draw_jury_vote_modal() -> void:
	_draw_modal_scrim(Color(0.14, 0.10, 0.24, 0.64))
	var r := Rect2(220, 126, 1160, 614)
	P.draw_card(self, r, P.PAPER, P.BUTTER_DEEP, 30, 4, 0.28)
	var gidx := int(_jury_queue[clampi(_jury_pos, 0, maxi(0, _jury_queue.size() - 1))])
	var gp: Dictionary = players[gidx]
	var badge := Rect2(520, 152, 560, 36)
	P.draw_pill(self, badge, P.BUTTER, P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), badge.get_center(), "DAY 15 SURVIVOR JURY VOTE (%d/%d)!" % [_jury_pos + 1, _jury_queue.size()], 16, P.INK)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 234), "JUROR %s: CAST YOUR WINNING VOTE!" % gp["nick"], 36, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 274), "Who deserves to escape? Your Jury Vote adds +2 Rescue Score & decides tiebreakers!", 18, P.INK_SOFT)

	var alive := _living_indices()
	var cols := mini(4, maxi(1, alive.size()))
	var cw := 236.0
	var ch := 180.0
	var gap := 18.0
	for ci in alive.size():
		var tidx := int(alive[ci])
		var tp: Dictionary = players[tidx]
		var row_i := ci / cols
		var col_i := ci % cols
		var row_cnt := mini(cols, alive.size() - row_i * cols)
		var rx0 := 800.0 - (float(row_cnt) * cw + float(row_cnt - 1) * gap) * 0.5
		var cr := Rect2(rx0 + float(col_i) * (cw + gap), 316.0 + float(row_i) * (ch + 16.0), cw, ch)
		var cbi := _add_btn(cr, "jury_vote", tidx)
		var hot := _btn_hot(cbi)
		P.draw_card(self, cr, P.BUTTER if hot else P.PAPER_WARM, P.INK, 18, 3 if hot else 2, 0.08)
		CAST.draw(self, int(tp["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.50, 0.50), 0.0, Vector2(cr.get_center().x, cr.position.y + 62)), _t, CAST.HAPPY if hot else CAST.IDLE, 0.0, tp["passives"])
		draw_set_transform_matrix(_cur_fit)
		P.draw_text_centered(self, P.font_ui(), Vector2(cr.get_center().x, cr.position.y + 122), str(tp["nick"]), 19, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(cr.get_center().x, cr.position.y + 148), "Score: %d • Trivia: %d • Helped: %d" % [rescue_score(tp), int(tp["trivia_ok"]), int(tp["helped_others"])], 12, P.INK_SOFT)


func _draw_encounter_modal() -> void:
	_draw_modal_scrim(Color(0.10, 0.10, 0.22, 0.54))
	var r := Rect2(250, 146, 1100, 588)
	var kind := str(_cur_enc.get("kind", "hazard"))
	var bd := P.MINT_DEEP if kind == "boon" else (P.LAVENDER_DEEP if kind == "dilemma" else P.ROSE_DEEP)
	P.draw_card(self, r, P.PAPER, bd, 28, 3, 0.25)

	var pnames: Array = []
	for pidx in _cur_enc_players:
		pnames.append(str(players[int(pidx)]["nick"]))
	var hr := Rect2(290, 172, 1020, 38)
	P.draw_pill(self, hr, P.MINT_SOFT if kind == "boon" else P.ROSE_SOFT, bd, 2)
	P.draw_text_centered(self, P.font_ui(), hr.get_center(), "ENCOUNTER AT %s  •  Survivors: %s" % [MAP.node_name(_cur_enc_node).to_upper(), ", ".join(pnames)], 16, P.INK)

	P.draw_text_centered(self, P.font_display(), Vector2(800, 256), str(_cur_enc.get("title", "")), 38, P.INK)
	# Animated survivors present at this node!
	var n_p := _cur_enc_players.size()
	for k in mini(6, n_p):
		var p: Dictionary = players[int(_cur_enc_players[k])]
		var cx := 800.0 + (float(k) - float(mini(6, n_p) - 1) * 0.5) * 108.0
		var md := CAST.HAPPY if kind == "boon" else CAST.SCARED
		CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.56, 0.56), 0.0, Vector2(cx, 336.0)), _t, md, 0.0, p["passives"])
		draw_set_transform_matrix(_cur_fit)

	var fl := P.wrap_text(str(_cur_enc.get("flavor", "")), P.font_body(), 20, 980.0)
	var fy := 424.0
	for ln in fl:
		P.draw_text_centered(self, P.font_body(), Vector2(800, fy), ln, 20, P.INK)
		fy += 30.0

	if kind == "dilemma":
		var chs: Array = _cur_enc.get("choices", [])
		for ci in chs.size():
			var cr := Rect2(340, 526 + float(ci) * 86, 920, 70)
			var bi := _add_btn(cr, "enc_dilemma", ci)
			P.draw_pill(self, cr, P.BUTTER if _btn_hot(bi) else P.LAVENDER_SOFT, P.INK if _btn_hot(bi) else P.LAVENDER_DEEP, 2)
			P.draw_text_centered(self, P.font_ui(), cr.get_center(), str(chs[ci]["label"]), 18, P.INK)
	else:
		var lbl := "Face the Trivia Trial! →" if kind == "trivia" else ("Claim Blessing! →" if kind == "boon" else "Brace for Impact! →")
		var br := Rect2(570, 624, 460, 64)
		var bi := _add_btn(br, "enc_go")
		P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else (P.MINT if kind == "boon" else P.PEACH), P.INK, 3)
		P.draw_text_centered(self, P.font_display(), br.get_center(), lbl, 24, P.INK)


func _draw_encounter_result_modal() -> void:
	_draw_modal_scrim(Color(0.10, 0.10, 0.22, 0.56))
	var kind := str(_cur_enc.get("kind", "hazard"))
	var is_one_step := kind in ["hazard", "boon"]
	var r := Rect2(240, 134, 1120, 594) if is_one_step else Rect2(290, 190, 1020, 490)
	var bd := P.MINT_DEEP if kind == "boon" else (P.ROSE_DEEP if kind == "hazard" else P.LAVENDER_DEEP)
	P.draw_card(self, r, P.PAPER, bd, 28, 4 if is_one_step else 3, 0.25)

	if is_one_step:
		# Snappy 1-Step Hazard / Boon Card: header + animated survivors + flavor + instant resolved outcome!
		var pnames: Array = []
		for pidx in _cur_enc_players:
			pnames.append(str(players[int(pidx)]["nick"]))
		var hr := Rect2(280, 160, 1040, 38)
		var tag_s := "ISLAND BOON" if kind == "boon" else "NIGHT HAZARD"
		P.draw_pill(self, hr, P.MINT_SOFT if kind == "boon" else P.ROSE_SOFT, bd, 2)
		P.draw_text_centered(self, P.font_ui(), hr.get_center(), "%s AT %s  •  Survivors: %s" % [tag_s, MAP.node_name(_cur_enc_node).to_upper(), ", ".join(pnames)], 16, P.INK)
		P.draw_text_centered(self, P.font_display(), Vector2(800, 238), str(_cur_enc.get("title", "Outcome")), 38, P.INK)
		var n_p := _cur_enc_players.size()
		for k in mini(6, n_p):
			var p: Dictionary = players[int(_cur_enc_players[k])]
			var cx := 800.0 + (float(k) - float(mini(6, n_p) - 1) * 0.5) * 108.0
			var md := CAST.HAPPY if kind == "boon" else (CAST.SAD if not bool(p["alive"]) else CAST.SCARED)
			CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.54, 0.54), 0.0, Vector2(cx, 314.0)), _t, md, 0.0, p["passives"])
			draw_set_transform_matrix(_cur_fit)
		var fl := P.wrap_text(str(_cur_enc.get("flavor", "")), P.font_body(), 18, 980.0)
		var fy := 394.0
		for ln in fl.slice(0, 3):
			P.draw_text_centered(self, P.font_body(), Vector2(800, fy), ln, 18, P.INK_SOFT)
			fy += 26.0
		var show_lines := _enc_res_lines.slice(0, 4)
		var box_h := clampf(float(maxi(1, show_lines.size())) * 34.0 + 48.0, 92.0, 178.0)
		var box_y := minf(maxf(fy + 16.0, 456.0), 634.0 - box_h)
		var box_r := Rect2(310, box_y, 980, box_h)
		P.draw_card(self, box_r, P.MINT_SOFT if kind == "boon" else P.ROSE_SOFT, bd, 18, 2, 0.04)
		var y := box_r.get_center().y - float(maxi(0, show_lines.size() - 1)) * 15.0
		for ln in show_lines:
			P.draw_text_centered(self, P.font_ui(), Vector2(800, y), str(ln), 20, P.INK)
			y += 30.0
		var br := Rect2(590, 648, 420, 60)
		var bi := _add_btn(br, "enc_next")
		P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
		var next_s := "Next Node Encounter →" if _enc_node_pos + 1 < _enc_nodes.size() else ("Wake Up on Day %d →" % (day + 1))
		P.draw_text_centered(self, P.font_display(), br.get_center(), next_s, 22, P.INK)
	else:
		P.draw_text_centered(self, P.font_display(), Vector2(800, 250), str(_cur_enc.get("title", "Outcome")), 34, P.INK)
		var y := 314.0
		for ln in _enc_res_lines.slice(0, 8):
			P.draw_text_centered(self, P.font_body(), Vector2(800, y), str(ln), 19, P.INK)
			y += 32.0
		var br := Rect2(590, 594, 420, 60)
		var bi := _add_btn(br, "enc_next")
		P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
		var next_s := "Next Node Encounter →" if _enc_node_pos + 1 < _enc_nodes.size() else ("Wake Up on Day %d →" % (day + 1))
		P.draw_text_centered(self, P.font_display(), br.get_center(), next_s, 22, P.INK)


func _draw_goal_details_modal() -> void:
	_draw_modal_scrim(Color(0.16, 0.14, 0.26, 0.56))
	var r := Rect2(280, 170, 1040, 520)
	P.draw_card(self, r, P.PAPER, P.BUTTER_DEEP, 28, 3, 0.25)
	if scenario.is_empty():
		P.draw_text_centered(self, P.font_display(), Vector2(800, 238), "SURVIVAL RULES (DAYS 1–4)", 34, P.INK)
		var lines := [
			"• Each day, turn order scrambles fairly (nobody ever repeats yesterday's slot!).",
			"• MOVE 1 space (or 2 with Running Shoes) & FORAGE (1 free item + 1 Trivia bonus item!).",
			"• Between Days 4 and 8, every survivor discovers a 2nd Permanent Passive Item!",
			"• At SUNSET CAMP, eat/share food or use tactical items before NIGHT Weather & Encounters.",
			"• On DAY 5, your unique Rescue Scenario reveals how to escape on Day 15+!",
		]
		var y := 310.0
		for ln in lines:
			P.draw_text(self, P.font_body(), Vector2(340, y), ln, 19, P.INK)
			y += 46.0
	else:
		P.draw_text_centered(self, P.font_display(), Vector2(800, 232), str(scenario["name"]), 34, P.INK)
		P.draw_text_centered(self, P.font_ui(), Vector2(800, 272), str(scenario["subtitle"]), 18, P.PEACH_DEEP)
		var sl := P.wrap_text(str(scenario["summary"]), P.font_body(), 19, 920.0)
		var y := 330.0
		for ln in sl:
			P.draw_text_centered(self, P.font_body(), Vector2(800, y), ln, 19, P.INK)
			y += 30.0
		var gtw := P.wrap_text("TWIST: " + str(scenario["twist"]), P.font_ui(), 16, 920.0)
		var gty := 512.0
		for gln in gtw:
			P.draw_text_centered(self, P.font_ui(), Vector2(800, gty), gln, 16, P.LAVENDER_DEEP)
			gty += 24.0
	var br := Rect2(680, 608, 240, 52)
	var bi := _add_btn(br, "goal_toggle")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), br.get_center(), "Close", 18, P.INK)


func _draw_quit_modal() -> void:
	_draw_modal_scrim(Color(0.16, 0.14, 0.26, 0.56))
	var r := Rect2(480, 290, 640, 280)
	P.draw_card(self, r, P.PAPER, P.ROSE_DEEP, 28, 3, 0.24)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 356), "Return to Cabin Lobby?", 32, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 400), "Your answered questions are already saved in the Question Bank!", 17, P.INK_SOFT)
	var b1 := Rect2(540, 466, 230, 56)
	var b2 := Rect2(830, 466, 230, 56)
	var i1 := _add_btn(b1, "quit_no")
	var i2 := _add_btn(b2, "quit_yes")
	P.draw_pill(self, b1, P.MINT if _btn_hot(i1) else P.PAPER_WARM, P.INK, 2)
	P.draw_text_centered(self, P.font_ui(), b1.get_center(), "Keep Playing", 18, P.INK)
	P.draw_pill(self, b2, P.ROSE if _btn_hot(i2) else P.ROSE_SOFT, P.ROSE_DEEP, 2)
	P.draw_text_centered(self, P.font_ui(), b2.get_center(), "Exit to Lobby", 18, P.INK)


func _draw_finale_screen() -> void:
	MAP.draw_island(self, Rect2(140, 60, 1320, 780), _t, "sunset", "rainbow")
	var r := Rect2(240, 120, 1120, 650)
	P.draw_card(self, r, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.95), P.BUTTER_DEEP, 32, 4, 0.25)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 200), _finale_title, 52, P.INK, true)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 256), _finale_sub, 20, P.INK_SOFT)
	var show_arr := _finale_rescued if not _finale_rescued.is_empty() else range(players.size())
	var m := mini(8, show_arr.size())
	for k in m:
		var p: Dictionary = players[int(show_arr[k])]
		var cx := 800.0 + (float(k) - float(m - 1) * 0.5) * 116.0
		var md := CAST.HAPPY if not _finale_rescued.is_empty() else CAST.SAD
		CAST.draw(self, int(p["cast_id"]), _cur_fit * Transform2D(0.0, Vector2(0.65, 0.65), 0.0, Vector2(cx, 376.0)), _t, md, 0.0, p["passives"])
		draw_set_transform_matrix(_cur_fit)
		P.draw_text_centered(self, P.font_ui(), Vector2(cx, 444.0), str(p["nick"]), 16, P.INK)
	var ay := 502.0
	for aw in _finale_awards:
		P.draw_text_centered(self, P.font_ui(), Vector2(800, ay), "★  " + str(aw), 20, P.LAVENDER_DEEP)
		ay += 34.0
	var br := Rect2(600, 678, 400, 62)
	var bi := _add_btn(br, "finale_exit")
	P.draw_pill(self, br, P.BUTTER if _btn_hot(bi) else P.MINT, P.INK, 3)
	P.draw_text_centered(self, P.font_display(), br.get_center(), "Back to Cabin Lobby →", 24, P.INK)
