extends Node
## BIOSLOP bot playtest runner (BOTS). Scene: res://scenes/bs_playtest.tscn
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path <proj> res://scenes/bs_playtest.tscn \
##         -- --mission=1 --bots=4 --diff=easy
## Options:
##   --mission=N      0 = sandbox, 1..9 = bs_m<N>.gd (8 = D1 Dune Sea, 9 = D2 Spice Citadel; campaign order 1,8,2,9,3,4,5,6)
##   --bots=1..4      bot players (virtual pads 100+slot)
##   --diff=easy|arcade
##   --speed=4        windowed runs: Engine.time_scale = N with physics ticks scaled (delta stays 1/60);
##                    headless: prefer --fixed-fps 60 (runs as fast as the CPU allows)
##   --max_min=20     give up after this many game minutes
##   --stuck=20       camera without progress (outside locks) for N game seconds = STUCK
##   --lockmax=120    a lock / boss arena held longer than N s is reported (LONG LOCK)
##   --shots=<dir>    screenshots at stuck spots + every checkpoint (needs a window)
##   --no_rides       bots ignore vehicles
##   --toytest        drop the bot before every PLAYGROUND toy and check it uses it
##   --toy_at=x       the same, only for toys within 15 m of x
##   --no_probe       skip the ideal-input jump probe at stuck spots
##   --god            players can't be hurt (route-only run)
## Prints a timeline ("[  12.3s] ...") and a summary block:
##   ==== BS PLAYTEST RESULT ==== key=value ...
## Times are GAME seconds (physics frames / 60). Exit code 0 = clear, 1 = not clear.
## At a STUCK spot it measures the geometry, tries the move with ideal input (teleport + run-up
## + full jump, also from ledges/platforms) to tell "bot stupidity" from "level problem",
## then rescues the team 6 m forward and carries on (max 6 rescues).

##   --party          party features on: random heroes + random hats/skins, a random dare forced
##                    live each mission, ghosts/hats checked (GHOST LEFTOVER / HAT ...)
##   --fullrun        a whole run through SHELL: lobby -> M1..M6 with drafts, dare cards (accepted),
##                    CONTINUEs, then podium, JARS EARNED, initials, back to the title (implies --party)
##   --seed=N         party randomness (default: random)
## Saves (bioslop.json, meta, hats, friends) go to per-process scratch files, never the real ones.

const Bot = preload("res://scripts/bs_bot.gd")
const BsInput = preload("res://scripts/bs_input.gd")
const P_HATS := "res://scripts/bs_hats.gd"
const P_DARES := "res://scripts/bs_dares.gd"
const P_AWARDS := "res://scripts/bs_awards.gd"
const P_ROSTER := "res://scripts/bs_roster.gd"
const P_SAVE := "res://scripts/bs_save.gd"
const P_META := "res://scripts/bs_meta.gd"
const P_GROTTO := "res://scripts/bs_grotto.gd"

var main: Node
var mission_idx := 0
var n_bots := 1
var diff := "easy"
var speed := 1.0
var max_min := 20.0
var stuck_sec := 20.0
var lock_max := 120.0
var shot_dir := ""
var use_rides := true
var probe_on := true
var god := false
var trace := Vector2(-1, -1)   # --trace=t0,t1 : print P1 every 0.25 s between those game seconds
var probe_at := Vector2.INF
var _logf: FileAccess = null      # --log=<path>: the timeline, flushed line by line   # --probe_at=x,y : skip the run, just probe that spot
var bots: Array = []
var frames := 0
var log_lines: Array = []

# tallies
var deaths: Array = []          # [t, slot, x, y, cause]
var hits := 0
var continues := 0
var stucks: Array = []          # Dictionaries
var rescues := 0
var long_locks: Array = []
var checkpoints: Array = []     # [t, x]
var boss_t0 := -1.0
var boss_t1 := -1.0
var boss_name := ""
var boss_hp0 := 0.0
var lock_t0 := -1.0
var lock_max_seen := 0.0
var locks: Array = []           # [x0, x1, secs]
var phys_sum := 0.0
var phys_max := 0.0
var phys_n := 0
var frame_max_ms := 0.0
var foes_peak := 0
var bullets_peak := 0
var nodes_peak := 0
var rides: Array = []
var _last_state := "playing"
var toy_at := -1.0e9           # --toy_at=x: toy test only for toys within 15 m of x
var _hp_prev := {}
var _veh_prev := {}
var _err: ErrLog
var _t_wall0 := 0
var _last_us := 0
var _slow_frames := 0
var _skip_perf := false
var _alive_ids := {}           # instance id -> kind (live foes last scan)
var kills_n := 0
var despawned := 0
var _lock_foes := ""
var spikes: Array = []
var spikes_n := 0
# ---- party features (--party / --fullrun)
var party_on := false
var fullrun := false
var rng := RandomNumberGenerator.new()
var seed_v := -1
var looks: Array = []           # per slot {hero, hat, skin}
var _dressed := {}              # player instance id -> true
var ghosts_seen := {}           # ghost instance id -> true
var _ghost_bad := {}            # ghost instance id -> seconds alive while its hero is up
var ghost_left: Array = []      # "M%d x%.0f P%d %.1fs"
var hat_issues: Array = []
var _hat_rep := {}
var dare_log: Array = []        # "M1 id:won"
var _dare_m := {}               # mission idx -> forced dare id
var flow: Array = []            # fullrun: shell beats seen (podium, summary, group, ...)
var _flow_last := ""
var stuck_menus: Array = []
var _menu_t := 0                # frames the same menu has been up
var _menu_key := ""
var _voted := {}                # dare card instance id -> true
var _saves: Array = []          # scratch save files to delete at the end
var m_results: Array = []       # fullrun per mission "M1 CLEAR 210s c0"
var _cur_mi := 0
# ---- PILLOW BRAWL matrix (--brawl --arena=N --bmode=brawl|potato|hill --humans=H --fill=B)
var brawl_on := false
var b_arena := 0
var b_mode := "brawl"
var b_humans := 1
var b_fill := 3
var rescue_cap := 6             # rescues per mission before ABORT (fullrun: 25)


class ErrLog extends Logger:
	var errors := 0
	var seen := {}
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT or error_type == Logger.ERROR_TYPE_ERROR:
			errors += 1
			var k := "%s:%d %s" % [file.get_file(), line, rationale if rationale != "" else code]
			seen[k] = int(seen.get(k, 0)) + 1
	func _log_message(message: String, error: bool) -> void:
		pass


func _ready() -> void:
	add_to_group("bs_test")   # so bs_main doesn't auto-start anything
	_err = ErrLog.new()
	OS.add_logger(_err)
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--mission="):
			mission_idx = int(s.substr(10))
		elif s.begins_with("--bots="):
			n_bots = clampi(int(s.substr(7)), 1, 4)
		elif s.begins_with("--diff="):
			diff = s.substr(7)
		elif s.begins_with("--speed="):
			speed = maxf(1.0, float(s.substr(8)))
		elif s.begins_with("--max_min="):
			max_min = float(s.substr(10))
		elif s.begins_with("--stuck="):
			stuck_sec = float(s.substr(8))
		elif s.begins_with("--lockmax="):
			lock_max = float(s.substr(10))
		elif s.begins_with("--shots="):
			shot_dir = s.substr(8)
		elif s == "--no_rides":
			use_rides = false
		elif s == "--no_probe":
			probe_on = false
		elif s == "--god":
			god = true
		elif s.begins_with("--log="):
			_logf = FileAccess.open(s.substr(6), FileAccess.WRITE)
		elif s.begins_with("--trace="):
			var tt := s.substr(8).split(",")
			trace = Vector2(float(tt[0]), float(tt[1]))
		elif s.begins_with("--toy_at="):
			toy_at = float(s.substr(9))
		elif s.begins_with("--probe_at="):
			var xy := s.substr(11).split(",")
			probe_at = Vector2(float(xy[0]), float(xy[1]))
		elif s == "--party":
			party_on = true
		elif s == "--fullrun":
			fullrun = true
			party_on = true
		elif s == "--brawl":
			brawl_on = true
		elif s.begins_with("--arena="):
			b_arena = int(s.substr(8))
		elif s.begins_with("--bmode="):
			b_mode = s.substr(8)
		elif s.begins_with("--humans="):
			b_humans = clampi(int(s.substr(9)), 0, 4)
		elif s.begins_with("--fill="):
			b_fill = clampi(int(s.substr(7)), 0, 4)
		elif s.begins_with("--seed="):
			seed_v = int(s.substr(7))
	if seed_v >= 0:
		rng.seed = seed_v
	else:
		rng.randomize()
		seed_v = int(rng.seed % 1000000)
		rng.seed = seed_v
	_scratch_saves()
	if DisplayServer.get_name() == "headless":
		shot_dir = ""
	var scn: PackedScene = load("res://scenes/bioslop.tscn")
	main = scn.instantiate()
	main.set_meta("bs_test", true)
	add_child(main)
	_run.call_deferred()


func T() -> float:
	return frames / 60.0


func say(s: String) -> void:
	var line := "[%7.1fs] %s" % [T(), s]
	log_lines.append(line)
	print(line)
	if _logf != null:
		_logf.store_line(line)
		_logf.flush()


func _scale_time() -> void:
	if speed > 1.0:
		Engine.physics_ticks_per_second = int(60.0 * speed)
		Engine.max_physics_steps_per_frame = int(8.0 * speed)
		Engine.time_scale = speed


func _run() -> void:
	_t_wall0 = Time.get_ticks_msec()
	await get_tree().physics_frame
	var party: Array = []
	for i in n_bots:
		party.append({"slot": i, "device": 100 + i, "hero": "", "color": main.SLOT_COLORS[i]})
	if party_on:
		_roll_looks(party)
	if fullrun:
		await _fullrun(party)
		return
	if brawl_on:
		await _brawl_run()
		return
	BsInput.clear_fake()
	var b0 := Time.get_ticks_msec()
	main.start_run(party, diff, mission_idx)
	main.hitstop_enabled = false
	main.god = god
	var n := 0
	while str(main.state) != "playing" and n < 3000:
		await get_tree().physics_frame
		n += 1
	var build_s := (Time.get_ticks_msec() - b0) / 1000.0
	if str(main.state) != "playing":
		print("==== BS PLAYTEST RESULT ==== mission=%d bots=%d diff=%s result=NO_START state=%s" % [mission_idx, n_bots, diff, main.state])
		get_tree().quit(1)
		return
	_scale_time()
	var m: Node = main.mission
	say("START M%d '%s' bots=%d diff=%s build %.1fs (wall) spawn %s end_x %s" % [mission_idx, str(m.title), n_bots, diff, build_s, str(m.spawn), str(_end_x(m))])
	for p in main.players:
		var b = Bot.attach(main, p)
		b.use_rides = use_rides
		bots.append(b)
		_hp_prev[p.slot] = int(p.hp)
		_veh_prev[p.slot] = null
	if party_on:
		_dress_all()
	if OS.get_cmdline_user_args().has("--roofscan"):
		_roofscan(m)
		get_tree().quit(0)
		return
	if OS.get_cmdline_user_args().has("--toytest") or toy_at > -1.0e8:
		await _toytest(m)
		get_tree().quit(0)
		return
	if probe_at != Vector2.INF:
		var pl: Node3D = main.players[0]
		for b in bots:
			b.enabled = false
		# fire every event up to the spot (geometry is static; skip the foes)
		var m2: Node = main.mission
		while int(m2.ev_i) < m2.events.size() and float(m2.events[int(m2.ev_i)].get("x", 0.0)) < probe_at.x + 20.0:
			var ev: Dictionary = m2.events[int(m2.ev_i)]
			m2.ev_i = int(m2.ev_i) + 1
			if str(ev.get("type", "")) in ["medium", "call", "cam"]:
				m2.run_event(ev)   # keep zones / env / camera mode, skip foes and locks
		main.cam.set_mode("x")
		pl.global_position = Vector3(probe_at.x, probe_at.y + 0.3, 0)
		main.cam.reset(pl.global_position)
		await _wait(30)
		say("PROBE_AT %s medium=%s geo: %s" % [_v(pl.global_position), str(pl.get("medium")), _geometry(pl.global_position)])
		var pr := await _probe(pl, pl.global_position)
		say("PROBE_AT result: %s" % pr)
		get_tree().quit(0)
		return
	main.player_down.connect(_on_down)
	main.all_out.connect(_on_all_out)
	if party_on:
		var A = load(P_AWARDS) if ResourceLoader.exists(P_AWARDS) else null
		if A != null:
			A.begin(main, party)
		_force_dare()
	var r: String = await _play(m, int(max_min * 3600.0))
	if party_on and r == "clear":
		await _wait(20)
		_dare_note(mission_idx)
	_finish(m if is_instance_valid(m) else null)


## One mission with the bots: timeline, locks, boss, stuck spots. Returns when the mission is
## clear, replaced/freed, the frame budget runs out or too many rescues.
func _play(m: Node, max_frames: int) -> String:
	var cam = main.cam
	var prog_x := float(cam.cx)
	var prog_y := float(cam.cy)
	var still := 0
	var cp_last := float(m.checkpoint_x)
	var cp_t := 0.0
	var was_locked := false
	var lock_kills := 0
	var lock_kill_t := 0.0
	var next_beat := frames + 3600
	_last_us = Time.get_ticks_usec()
	while frames < max_frames:
		await get_tree().physics_frame
		frames += 1
		if main.mission != m or not is_instance_valid(m):
			say("MISSION REPLACED/FREED: state=%s mission_idx=%s paused=%s new mission=%s players=%d" % [str(main.state), str(main.get("mission_idx")), str(main.get("paused")), str(main.mission.name) if is_instance_valid(main.mission) else "none", main.players.size()])
			return "replaced"
		var st := str(main.state)
		if st != _last_state:
			if st != "playing" and st != "continue" or _last_state not in ["playing", "continue"]:
				say("STATE %s -> %s (paused=%s, tree paused=%s)" % [_last_state, st, str(main.get("paused")), str(get_tree().paused)])
			_last_state = st
		if st == "clear":
			return "clear"
		_perf()
		if party_on:
			_party_tick()
		if fullrun and _pump_menus():
			still = 0
			continue
		if T() >= trace.x and T() <= trace.y and frames % 15 == 0:
			var p0: Node3D = main.players[0]
			say("  trace P1 %s v=%s medium=%s ground=%s alive=%s ride=%s brain=%s inp=%s cam=(%.1f,%.1f)" % [_v(p0.global_position), str(p0.get("velocity")), str(p0.get("medium")), str(p0.get("on_ground")), str(p0.get("alive")), str(p0.get("in_vehicle") != null), bots[0].note, str(bots[0].last.get("move")), float(main.cam.cx), float(main.cam.cy)])
		if frames % 3 == 0:
			_track_foes()
		# ---- checkpoints
		if float(m.checkpoint_x) != cp_last:
			cp_last = float(m.checkpoint_x)
			checkpoints.append([T(), cp_last])
			say("CHECKPOINT x=%.0f (section %.1fs)" % [cp_last, T() - cp_t])
			cp_t = T()
			await _shot("cp_%04d" % int(cp_last))
			_skip_perf = true
		# ---- locks + boss
		var locked := bool(cam.get("locked"))
		if locked and not was_locked:
			lock_t0 = T()
			lock_kills = _kills()
			lock_kill_t = T()
			say("LOCK %.0f..%.0f (foes %d)" % [float(cam.lock_x0), float(cam.lock_x1), m.live_foes()])
		elif not locked and was_locked:
			var dur := T() - lock_t0
			locks.append([float(cam.lock_x0), float(cam.lock_x1), dur])
			lock_max_seen = maxf(lock_max_seen, dur)
			say("UNLOCK after %.1fs%s" % [dur, (" (watchdog? foes left 1 s before: %s)" % _lock_foes) if dur > 55.0 else ""])
		if locked and frames % 60 == 0:
			_lock_foes = _foe_list()
		if locked:
			if _kills() != lock_kills:
				lock_kills = _kills()
				lock_kill_t = T()
			var held := T() - lock_t0
			if held > lock_max and int(held * 60.0) % int(lock_max * 60.0) == 0:
				var info := _foe_list()
				long_locks.append({"t": T(), "x0": float(cam.lock_x0), "x1": float(cam.lock_x1), "held": held, "foes": info})
				say("LONG LOCK %.0f..%.0f held %.0fs, last kill %.0fs ago, foes: %s" % [float(cam.lock_x0), float(cam.lock_x1), held, T() - lock_kill_t, info])
		was_locked = locked
		var bo = m.get("boss")
		if bo != null and is_instance_valid(bo) and boss_t0 < 0.0:
			boss_t0 = T()
			boss_name = str(bo.get("boss_name"))
			boss_hp0 = float(bo.get("max_hp")) if bo.get("max_hp") != null else 0.0
			say("BOSS %s appears (hp %.0f)" % [boss_name, boss_hp0])
		if boss_t0 >= 0.0 and boss_t1 < 0.0 and bool(m.get("boss_done")):
			boss_t1 = T()
			say("BOSS down in %.1fs" % (boss_t1 - boss_t0))
		if boss_t0 >= 0.0 and boss_t1 < 0.0 and frames % 900 == 0 and bo != null and is_instance_valid(bo):
			say("  boss hp %.0f/%.0f state %s" % [float(bo.get("hp")), boss_hp0, str(bo.get("state"))])
		# ---- hits taken, rides
		for p in main.players:
			var hp := int(p.hp)
			if hp < int(_hp_prev.get(p.slot, hp)) and p.alive:
				hits += 1
			_hp_prev[p.slot] = hp
			var v = p.in_vehicle
			if v != _veh_prev.get(p.slot):
				if v != null and is_instance_valid(v):
					say("P%d boards %s at x=%.0f" % [p.slot + 1, str(v.get("kind")), p.global_position.x])
					rides.append(str(v.get("kind")))
				elif _veh_prev.get(p.slot) != null:
					say("P%d leaves ride at x=%.0f" % [p.slot + 1, p.global_position.x])
				_veh_prev[p.slot] = v
		# ---- progress / stuck
		var cx := float(cam.cx)
		var cy := float(cam.cy)
		if cx > prog_x + 0.5 or cy > prog_y + 0.5 or locked or st == "continue":
			prog_x = maxf(prog_x, cx)
			prog_y = maxf(prog_y, cy)
			still = 0
		else:
			still += 1
		if frames >= next_beat:
			next_beat += 3600
			var lead = main.lead_player()
			if lead != null and not is_instance_valid(lead):
				lead = null
			say("  ... cam x=%.0f y=%.0f mode=%s ev %d/%d foes %d bullets %d lead %s [%s]" % [cx, cy, str(cam.mode), int(m.ev_i), m.events.size(), m.live_foes(), main.bullets.count(), _v(lead.global_position) if lead != null else "-", bots[0].note if not bots.is_empty() else ""])
		if still > int(stuck_sec * 60.0):
			still = 0
			await _stuck(m)
			prog_x = float(cam.cx)
			prog_y = float(cam.cy)
			if rescues > rescue_cap:
				say("ABORT: too many rescues")
				return "abort"
	return "timeout"


## --toytest: for every PLAYGROUND toy in the mission, drop the bot 3.5 m before it, point it
## at the toy and see if it uses it (grab / launch) and where it ends up after 9 s.
func _toytest(m: Node) -> void:
	var toys: Array = []
	for t in get_tree().get_nodes_in_group("bs_gizmo"):
		toys.append(t)
	for t in get_tree().get_nodes_in_group("bs_platform"):
		if (t as Node).has_method("launch_speed"):
			toys.append(t)
	toys = toys.filter(func(t): return Bot._toy_kind(t) != "toy" and (toy_at < -1.0e8 or absf(bots[0]._toy_x(t) - toy_at) < 15.0))
	toys.sort_custom(func(a, b): return (a as Node3D).global_position.x < (b as Node3D).global_position.x)
	var pl: Node3D = main.players[0]
	var b0 = bots[0]
	var ok := 0
	for t in toys:
		if not is_instance_valid(t) or not is_instance_valid(m):
			break
		var k: String = Bot._toy_kind(t)
		var tx: float = b0._toy_x(t)
		while int(m.ev_i) < m.events.size() and float(m.events[int(m.ev_i)].get("x", 0.0)) < tx + 20.0:
			var ev: Dictionary = m.events[int(m.ev_i)]
			m.ev_i = int(m.ev_i) + 1
			if str(ev.get("type", "")) in ["medium", "call", "cam"]:
				m.run_event(ev)
		for f in get_tree().get_nodes_in_group("bs_enemy"):
			if is_instance_valid(f):
				f.queue_free()
		main.cam.set_mode("x")
		var ref_y: float = (t as Node3D).global_position.y
		if k == "zip":
			ref_y = (t.get("a") as Vector2).y - 2.0
		elif k == "swing":
			ref_y = float(t.call("bar_pos").y) - 2.5
		elif k == "chain":
			ref_y = float(t.get("y_bottom")) + 0.5
		var sx := tx - 3.5
		var sy := _floor_at(sx, ref_y + 1.5)
		if sy < -1.0e8:
			sy = _floor_at(sx, ref_y + 8.0)
		pl.global_position = Vector3(sx, sy + 0.3, 0)
		pl.velocity = Vector3.ZERO
		main.cam.reset(pl.global_position)
		var l0 := int(t.get("launches")) if t.get("launches") != null else 0
		var h0 := int(b0.hangs.get(k, 0))
		var start := pl.global_position
		var maxp := start
		var got := false
		for i in 540:
			if not got:
				b0.stall = maxi(b0.stall, 100)
				b0._best = start.x + 30.0   # never "progress": keep it on the toy
				b0._best_y = start.y + 30.0
				if b0._toy == null or not is_instance_valid(b0._toy):
					b0._toy = t
					b0._toy_t = 300
				got = int(b0.hangs.get(k, 0)) > h0 or (t.get("launches") != null and int(t.get("launches")) > l0)
				if got:
					b0._toy = null
					b0.stall = 0
					b0._best = pl.global_position.x
					b0._best_y = pl.global_position.y
			await get_tree().physics_frame
			if not is_instance_valid(pl):
				break
			maxp = Vector3(maxf(maxp.x, pl.global_position.x), maxf(maxp.y, pl.global_position.y), 0)
			if int(b0.hangs.get(k, 0)) > h0 and pl.get("held_by") == null and bool(pl.get("on_ground")) and i > 30:
				break
			if t.get("launches") != null and int(t.get("launches")) > l0 and bool(pl.get("on_ground")) and i > 60:
				break
		var used := int(b0.hangs.get(k, 0)) > h0 or (t.get("launches") != null and int(t.get("launches")) > l0)
		if used:
			ok += 1
		say("TOY %-6s at %s from %s: %s -> end %s (max x %.1f, max y %.1f) %s hangs=%s" % [k, _v((t as Node3D).global_position), _v(start), "USED" if used else "NOT USED", _v(pl.global_position), maxp.x, maxp.y, b0.note, str(b0.hangs)])
		b0._toy = null
	say("TOYTEST M%d: %d/%d toys used, wall-jumps %d" % [mission_idx, ok, toys.size(), int(b0.walljumps)])


## Where would a drop from the sky land on a roof above a walkable floor? (respawn_drop risk)
## Lists x ranges where the top-most solid has another floor 2.2..14 m under it.
func _roofscan(m: Node) -> void:
	var sp: PhysicsDirectSpaceState3D = (m as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	var x1 := _end_x(m)
	if x1 < 0.0:
		x1 = float(m.length)
	var x := float(m.spawn.x)
	var runs: Array = []
	var r0 := -1.0
	var info := ""
	while x <= x1:
		q.from = Vector3(x, 120.0, 0)
		q.to = Vector3(x, -120.0, 0)
		var h: Dictionary = sp.intersect_ray(q)
		var roof := false
		if not h.is_empty():
			var top := (h["position"] as Vector3).y
			# first gap under the top-most solid
			var y := top - 0.05
			var ok := false
			for i in 60:
				y -= 0.25
				var pq := PhysicsPointQueryParameters3D.new()
				pq.collision_mask = 1
				pq.position = Vector3(x, y, 0)
				if sp.intersect_point(pq, 1).is_empty():
					ok = true
					break
			if ok:
				q.from = Vector3(x, y, 0)
				q.to = Vector3(x, y - 14.0, 0)
				var h2: Dictionary = sp.intersect_ray(q)
				if not h2.is_empty():
					var fl := (h2["position"] as Vector3).y
					if top - fl > 2.2 and top - fl < 16.0:
						roof = true
						if r0 < 0.0:
							info = "roof y %.1f over floor y %.1f" % [top, fl]
		if roof and r0 < 0.0:
			r0 = x
		elif not roof and r0 >= 0.0:
			runs.append("x%.0f-%.0f (%s)" % [r0, x, info])
			r0 = -1.0
		x += 1.0
	if r0 >= 0.0:
		runs.append("x%.0f-%.0f (%s)" % [r0, x, info])
	say("ROOFSCAN M%d: %d stretches where a sky drop lands on a roof above a floor: %s" % [mission_idx, runs.size(), "; ".join(runs)])


func _end_x(m: Node) -> float:
	for e in m.events:
		if str(e.get("type", "")) == "end":
			return float(e.get("x", 0.0))
	return -1.0


func _kills() -> int:
	return kills_n


## Counts foes that died (alive -> false) vs. ones freed without dying (despawn / watchdog).
func _track_foes() -> void:
	var now := {}
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e) or e.is_in_group("bs_boss_part"):
			continue
		var id := e.get_instance_id()
		var al = e.get("alive")
		if al != null and not bool(al):
			if _alive_ids.has(id):
				kills_n += 1
			continue
		now[id] = true
	for id in _alive_ids.keys():
		if now.has(id):
			continue
		var o = instance_from_id(id)
		if o == null:
			despawned += 1
		elif o.get("alive") != null and not bool(o.get("alive")):
			kills_n += 1
	_alive_ids = now


static func _v(p: Vector3) -> String:
	return "(%.1f, %.1f)" % [p.x, p.y]


func _foe_list() -> String:
	var r: Rect2 = main.screen_rect()
	var parts: Array = []
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if not is_instance_valid(e):
			continue
		var al = e.get("alive")
		if al != null and not bool(al):
			continue
		var gp: Vector3 = (e as Node3D).global_position
		var on := r.has_point(Vector2(gp.x, gp.y + 0.5))
		parts.append("%s@%s%s" % [str(e.get("kind")) if e.get("kind") != null else e.name, _v(gp), "" if on else "[OFFSCREEN]"])
		if parts.size() >= 8:
			break
	return ", ".join(parts) + " sched=%d" % (int(main.mission.pending_spawns()) if is_instance_valid(main.mission) else -1)


func _on_down(p) -> void:
	# CORE's own record of what hurt the hero (last_hit_kind / last_hit_by); the bot's
	# nearest-threat guess only when CORE has none
	var cause := ""
	var lk = p.get("last_hit_kind")
	if lk != null and str(lk) != "":
		var lb = p.get("last_hit_by")
		cause = str(lk) + ((" " + str(lb)) if lb != null and str(lb) != "" else "")
	else:
		for b in bots:
			if is_instance_valid(b) and b.p == p:
				cause = "guess: " + str(b.threat) if str(b.threat) != "" else ""
	if cause == "":
		cause = "?"
	var gp: Vector3 = p.global_position
	deaths.append([T(), int(p.slot), gp.x, gp.y, cause])
	say("DOWN P%d at %s by %s%s" % [int(p.slot) + 1, _v(gp), cause, " (OUT)" if bool(p.out) else ""])


func _on_all_out() -> void:
	continues += 1
	var sh = main.get("shell")
	if sh != null and is_instance_valid(sh):
		# the real flow: SHELL shows its 10 s CONTINUE card; press ✕ on it like a player
		say("ALL OUT -> continue #%d (pressing ✕ on SHELL's CONTINUE card)" % continues)
		_press_continue.call_deferred()
	else:
		say("ALL OUT -> continue #%d" % continues)
		main.continue_run.call_deferred()


func _press_continue() -> void:
	var dev := 100
	if not main.players.is_empty() and is_instance_valid(main.players[0]):
		dev = int(main.players[0].device)
	for i in 90:
		await get_tree().physics_frame
		if not is_instance_valid(main) or str(main.state) != "continue":
			return
		if i % 6 == 3:
			# SHELL's cards read their own menu pads (bs_pause Pads), not BsInput's fake keys
			var sh = main.get("shell")
			var pads = sh.get("pads") if sh != null and is_instance_valid(sh) else null
			if pads != null and pads.has_method("press"):
				pads.press(dev, "ok", 2)
			else:
				BsInput.press(dev, "ok", 2)
	if is_instance_valid(main) and str(main.state) == "continue":
		say("  CONTINUE card ignored ✕ for 1.5 s -> runner calls continue_run()")
		main.continue_run()


func _perf() -> void:
	# wall time of one whole frame (headless --fixed-fps: all game logic, no GPU)
	var now := Time.get_ticks_usec()
	var fm := (now - _last_us) / 1000.0
	_last_us = now
	if frames > 120 and not _skip_perf:
		phys_sum += fm
		phys_n += 1
		phys_max = maxf(phys_max, fm)
		frame_max_ms = phys_max
		if fm > 8.0:
			_slow_frames += 1
		if fm > 50.0:
			spikes_n += 1
		if fm > 50.0 and spikes.size() < 40:
			spikes.append("%.0fms@%.0fs(x%.0f,foes %d)" % [fm, T(), float(main.cam.cx), int(main.mission.live_foes()) if is_instance_valid(main.mission) else -1])
	_skip_perf = false
	if frames % 10 == 0:
		if is_instance_valid(main.mission):
			foes_peak = maxi(foes_peak, main.mission.live_foes())
		nodes_peak = maxi(nodes_peak, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
	bullets_peak = maxi(bullets_peak, main.bullets.count())


# ===================================================================== stuck spots

func _stuck(m) -> void:
	if m == null or not is_instance_valid(m):
		return
	var lead = main.lead_player()
	if lead == null or not is_instance_valid(lead):
		lead = main.players[0]
	var in_ride := ""
	for p in main.players:
		if p.in_vehicle != null and is_instance_valid(p.in_vehicle):
			in_ride = str(p.in_vehicle.get("kind"))
			p.exit_vehicle(false)
	var pos: Vector3 = lead.global_position
	var cam = main.cam
	var nxt := ""
	if int(m.ev_i) < m.events.size():
		var e: Dictionary = m.events[int(m.ev_i)]
		nxt = "%s@%.0f" % [str(e.get("type", "")), float(e.get("x", 0.0))]
	var geo := _geometry(pos)
	var info := {"t": T(), "x": pos.x, "y": pos.y, "cam": str(cam.mode), "next": nxt, "geo": geo,
		"note": str(bots[0].note) if not bots.is_empty() else "", "medium": str(lead.medium), "ride": in_ride}
	say("STUCK at %s cam=%s rect=%s next=%s medium=%s brain=%s%s | %s" % [_v(pos), str(cam.mode), str(main.screen_rect()), nxt, info["medium"], info["note"], (" (was riding %s, ejected)" % in_ride) if in_ride != "" else "", geo])
	await _shot("stuck_%04d" % int(pos.x))
	if probe_on and str(cam.mode) in ["x", "y_up"]:
		var pr := await _probe(lead, pos)
		info["probe"] = pr
		say("  PROBE (ideal input): %s" % pr)
	stucks.append(info)
	if not is_instance_valid(main.mission) or not is_instance_valid(lead):
		return
	# rescue: everyone 6 m forward on the next floor
	rescues += 1
	var tx := pos.x + 6.0
	var ty := _floor_at(tx, pos.y + 8.0)
	if str(cam.mode) == "y_up":
		# a climb: lift the team onto the next floor above instead of shoving them sideways
		# (6 m forward can be a pit at the foot of the tower, M3 x~550)
		var up := _floor_at(pos.x, pos.y + 15.0)
		if up > pos.y + 1.0:
			tx = pos.x
			ty = up
	for p in main.players:
		if not is_instance_valid(p) or p.in_vehicle != null:
			continue
		p.global_position = Vector3(tx + p.slot * 0.5, ty + 0.3, 0)
		p.velocity = Vector3.ZERO
		p.set("plat", null)
	for b in bots:
		if is_instance_valid(b):
			b.enabled = true
			b.stall = 0
	_skip_perf = true
	_last_us = Time.get_ticks_usec()
	say("  RESCUE #%d: team moved to x=%.1f y=%.1f" % [rescues, tx, ty])


func _floor_at(x: float, from_y: float) -> float:
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1 | 2
	q.from = Vector3(x, from_y, 0)
	q.to = Vector3(x, from_y - 60.0, 0)
	var h: Dictionary = (main.mission as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
	return (h["position"] as Vector3).y if not h.is_empty() else from_y - 6.0


## Floor heights around the spot (relative to the hero's feet) + walls / gaps.
func _geometry(pos: Vector3) -> String:
	var sp: PhysicsDirectSpaceState3D = (main.mission as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1 | 2
	var prof: Array = []
	var x := -2.0
	var max_up := -99.0
	var max_x := 0.0
	var gap0 := -99.0
	var gaps: Array = []
	while x <= 8.0:
		q.from = Vector3(pos.x + x, pos.y + 14.0, 0)
		q.to = Vector3(pos.x + x, pos.y - 30.0, 0)
		var h: Dictionary = sp.intersect_ray(q)
		if h.is_empty():
			prof.append("_")
			if gap0 < -90.0:
				gap0 = x
		else:
			var dy := (h["position"] as Vector3).y - pos.y
			prof.append("%+.1f" % dy)
			if gap0 > -90.0:
				gaps.append("%.1fm" % (x - gap0))
				gap0 = -99.0
			if x > 0.0 and dy > max_up:
				max_up = dy
				max_x = pos.x + x
		x += 1.0
	# ceiling just above?
	q.from = pos + Vector3(0, 1.8, 0)
	q.to = pos + Vector3(0, 8.0, 0)
	var c: Dictionary = sp.intersect_ray(q)
	var ceil_s := "none" if c.is_empty() else "%.1f" % ((c["position"] as Vector3).y - pos.y)
	return "floor dy x-2..+8: [%s] highest ahead %+.1f m at x=%.0f, gaps %s, ceiling %s" % [" ".join(prof), max_up, max_x, str(gaps), ceil_s]


## Tries to get past the spot with ideal input: teleport, run-up, full jump.
func _probe(lead: Node3D, pos: Vector3) -> String:
	var was_god: bool = main.god
	main.god = true
	for b in bots:
		b.enabled = false
		b.release()
	var dev := int(lead.get("device"))
	var target_x := pos.x + 2.5
	var target_y := pos.y + 0.0
	var tries := [[0.0, 0, 10], [1.5, 6, 0], [3.0, 12, 0], [5.0, 18, 0], [3.0, 0, 0], [5.0, 8, 0], [0.0, 0, 4], [0.0, 0, 24], [0.0, 0, 1]]
	var result := "FAILED all %d run-up/jump timings" % tries.size()
	for tr in tries:
		var back: float = tr[0]
		var delay: int = tr[1]
		var sy := _floor_at(pos.x - back, pos.y + 3.0)
		lead.global_position = Vector3(pos.x - back, sy + 0.2, 0)
		lead.velocity = Vector3.ZERO
		lead.set("plat", null)
		BsInput.clear_fake()
		await _wait(6)
		BsInput.hold(dev, "right", true)
		await _wait(delay)
		BsInput.hold(dev, "jump", true)
		var ok := false
		var cad: int = tr[2]
		var spam := cad > 0 and (str(lead.get("medium")) != "air" or back == 0.0)
		for i in (200 if spam else 70):
			await get_tree().physics_frame
			if i == 22 and not spam:
				BsInput.hold(dev, "jump", false)
			if spam:
				BsInput.hold(dev, "jump", cad == 1 or i % cad < maxi(1, cad * 7 / 10))   # strokes / jets / re-jumps (1 = hold)
			var gp: Vector3 = lead.global_position
			if gp.x > target_x and gp.y > target_y - 1.0:
				ok = true
				break
		BsInput.clear_fake()
		if ok:
			result = "PASSED with run-up %.1f m, jump after %d frames%s -> bot stupidity" % [back, delay, (", jump cadence %d" % cad) if spam else ""]
			if probe_at == Vector2.INF:
				break
			say("    probe try %s: PASSED" % str(tr))
		elif probe_at != Vector2.INF:
			say("    probe try %s: failed (ended at %s)" % [str(tr), _v(lead.global_position)])
	if result.begins_with("FAILED"):
		result += " -> LEVEL PROBLEM (or needs a ledge the probe doesn't try)"
	lead.global_position = pos
	lead.velocity = Vector3.ZERO
	main.god = was_god
	return result


func _wait(n: int) -> void:
	for i in maxi(0, n):
		await get_tree().physics_frame


func _shot(name: String) -> void:
	if shot_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var path := shot_dir.path_join("m%d_b%d_%s_%s.png" % [mission_idx, n_bots, diff, name])
	img.save_png(path)
	say("  shot " + path)


# ===================================================================== summary

func _finish(m) -> void:
	for b in bots:
		if is_instance_valid(b):
			b.enabled = false
			b.release()
	Engine.time_scale = 1.0
	var st := str(main.state) if is_instance_valid(main) else "?"
	var res := "CLEAR" if st == "clear" else ("TIMEOUT" if frames >= int(max_min * 3600.0) else "ABORT")
	var lead = main.lead_player() if is_instance_valid(main) else null
	var where := _v(lead.global_position) if lead != null and is_instance_valid(lead) else "-"
	if boss_t0 >= 0.0 and boss_t1 < 0.0:
		var bo = m.get("boss") if m != null and is_instance_valid(m) else null
		say("BOSS still up at the end (%s hp %s)" % [boss_name, str(bo.get("hp")) if bo != null and is_instance_valid(bo) else "?"])
	var kills := _kills()
	var downs := deaths.size()
	var cause_count := {}
	for d in deaths:
		var c := str(d[4])
		cause_count[c] = int(cause_count.get(c, 0)) + 1
	print("")
	print("---- deaths by cause: %s" % str(cause_count))
	var sec: Array = []
	var tp := 0.0
	for c in checkpoints:
		sec.append("%.0f:%.0fs" % [float(c[1]), float(c[0]) - tp])
		tp = float(c[0])
	print("---- sections (checkpoint x: time): %s, last -> end %.0fs" % [", ".join(sec), T() - tp])
	print("---- locks (x0..x1: s): %s" % ", ".join(locks.map(func(l): return "%.0f..%.0f:%.0f" % [l[0], l[1], l[2]])))
	print("---- frame spikes > 50 ms: %s" % ", ".join(spikes))
	print("---- foes killed %d, despawned/freed without dying %d" % [kills_n, despawned])
	if _err.errors > 0:
		print("---- %d engine/script errors:" % _err.errors)
		var ks: Array = _err.seen.keys()
		for i in mini(ks.size(), 12):
			print("     %dx %s" % [int(_err.seen[ks[i]]), ks[i]])
	var avg := phys_sum / maxf(1.0, float(phys_n))
	var bot_us := 0
	for b in bots:
		if is_instance_valid(b):
			bot_us += int(b.cost_us)
	print("---- bot brains cost %.2f ms/frame of the %.2f ms average (game alone ~%.2f ms)" % [bot_us / 1000.0 / maxf(1.0, float(frames)), avg, avg - bot_us / 1000.0 / maxf(1.0, float(frames))])
	print("==== BS PLAYTEST RESULT ==== mission=%d bots=%d diff=%s result=%s time=%.1fs end_at=%s cam_x=%.0f deaths=%d hits=%d continues=%d kills=%d stuck=%d rescues=%d long_locks=%d boss=%s boss_time=%s lock_max=%.0fs rides=%s frame_avg=%.2fms frame_max=%.1fms p_max=%.0fms frames_over8ms=%d foes_peak=%d bullets_peak=%d nodes_peak=%d errors=%d toys=%s wall=%.0fs" % [
		mission_idx, n_bots, diff, res, T(), where, float(main.cam.cx) if is_instance_valid(main) and main.cam != null else -1.0, downs, hits, continues, kills, stucks.size(), rescues, long_locks.size(),
		boss_name if boss_name != "" else "-", ("%.1fs" % (boss_t1 - boss_t0)) if boss_t1 >= 0.0 else ("UNBEATEN" if boss_t0 >= 0.0 else "-"),
		lock_max_seen, ",".join(rides) if not rides.is_empty() else "-", avg, phys_max, frame_max_ms, _slow_frames, foes_peak, bullets_peak, nodes_peak, _err.errors, _toy_str(),
		(Time.get_ticks_msec() - _t_wall0) / 1000.0])
	if party_on:
		print("---- ghost leftovers: %s" % ", ".join(ghost_left))
		print("---- hat issues: %s" % " | ".join(hat_issues))
		print("==== BS PARTY ==== mission=%d bots=%d diff=%s result=%s dare=%s ghosts=%d ghost_left=%d hat_issues=%d frame_max=%.1fms spikes=%d errors=%d seed=%d looks=%s" % [
			mission_idx, n_bots, diff, res, ",".join(dare_log) if not dare_log.is_empty() else "-", ghosts_seen.size(), ghost_left.size(), hat_issues.size(), phys_max, spikes_n, _err.errors, seed_v, _looks_str()])
	_drop_saves()
	get_tree().quit(0 if res == "CLEAR" else 1)


func _toy_str() -> String:
	var tot := {}
	var wj := 0
	for b in bots:
		if not is_instance_valid(b):
			continue
		wj += int(b.walljumps)
		for k in b.hangs:
			tot[k] = int(tot.get(k, 0)) + int(b.hangs[k])
	var parts: Array = []
	for k in tot:
		parts.append("%s:%d" % [k, int(tot[k])])
	if wj > 0:
		parts.append("walljump:%d" % wj)
	return ",".join(parts) if not parts.is_empty() else "-"


# ===================================================================== party features

## Scratch save files per process, so runs never touch the player's saves (and parallel runs
## don't touch each other's).
func _scratch_saves() -> void:
	var tag := "PLAYTEST_%d" % OS.get_process_id()
	if ResourceLoader.exists(P_SAVE):
		var S = load(P_SAVE)
		S.path = "user://bioslop_%s.json" % tag
		# bs_save keeps .bak/.tmp and loads fall back to them: clear all three (a reused PID's
		# leftovers too), or a deleted scratch save "comes back" from its .bak between bot runs
		S.erase_files()
		_saves.append_array([S.path, S.path + ".tmp", S.path + ".bak"])
	if ResourceLoader.exists(P_META):
		var M = load(P_META)
		M.path = "user://bioslop_meta_%s.json" % tag
		M.reset()
		M.reload_profile()
		_saves.append_array([M.path, M.path + ".bak", M.path + ".tmp"])
	if ResourceLoader.exists(P_HATS):
		var H = load(P_HATS)
		H.save_path = "user://bioslop_hats_%s.json" % tag
		H.reload_save()
		_saves.append_array([H.save_path, H.save_path + ".tmp", H.save_path + ".bak"])
	if ResourceLoader.exists(P_GROTTO):
		var G = load(P_GROTTO)
		G.save_path = "user://bioslop_friends_%s.json" % tag
		G.reload_save()
		_saves.append_array([G.save_path, G.save_path + ".tmp", G.save_path + ".bak"])


func _drop_saves() -> void:
	if ResourceLoader.exists(P_SAVE):
		var S = load(P_SAVE)
		if str(S.path).contains("PLAYTEST_"):
			S.erase_files()   # only ever our scratch file, never the real save
	for f in _saves:
		var p := str(f)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Random heroes (no repeats) + a random hat and skin per slot.
func _roll_looks(party: Array) -> void:
	var ids: Array = load(P_ROSTER).ids().duplicate() if ResourceLoader.exists(P_ROSTER) else []
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = ids[i]
		ids[i] = ids[j]
		ids[j] = tmp
	var hats: Array = []
	var skins: Array = []
	if ResourceLoader.exists(P_HATS):
		hats = load(P_HATS).hat_ids()
		skins = load(P_HATS).skin_ids()
	looks.clear()
	for i in party.size():
		var hero := str(ids[i % ids.size()]) if not ids.is_empty() else ""
		party[i]["hero"] = hero
		var hat := str(hats[rng.randi() % hats.size()]) if not hats.is_empty() else "none"
		var skin := str(skins[rng.randi() % skins.size()]) if not skins.is_empty() else "classic"
		looks.append({"hero": hero, "hat": hat, "skin": skin})
	print("PARTY seed=%d looks: %s" % [seed_v, _looks_str()])


func _looks_str() -> String:
	var a: Array = []
	for i in looks.size():
		a.append("P%d:%s/%s/%s" % [i + 1, looks[i]["hero"], looks[i]["hat"], looks[i]["skin"]])
	return ",".join(a)


## Put the slot's hat + skin on every player model not dressed yet (new players each mission).
func _dress_all() -> void:
	if not ResourceLoader.exists(P_HATS):
		return
	var H = load(P_HATS)
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var id: int = (p as Node).get_instance_id()
		if _dressed.has(id):
			continue
		_dressed[id] = true
		var sl := int(p.slot)
		if sl >= looks.size():
			continue
		var lk: Dictionary = looks[sl]
		if str(p.get("hero_id")) != str(lk["hero"]):
			_hat_issue("hero%d" % sl, "P%d is '%s', the party asked for '%s'" % [sl + 1, str(p.get("hero_id")), lk["hero"]])
		var mdl = p.get("model")
		if mdl == null or not is_instance_valid(mdl):
			_hat_issue("model%d" % sl, "P%d has no model to dress" % (sl + 1))
			continue
		if not (mdl.get("head") is Node3D):
			_hat_issue("head%d" % sl, "P%d model (%s) has no head for a hat" % [sl + 1, lk["hero"]])
			continue
		H.dress(mdl, str(lk["hat"]), str(lk["skin"]), p.color)


func _hat_issue(key: String, s: String) -> void:
	if _hat_rep.has(key):
		return
	_hat_rep[key] = true
	var x := float(main.cam.cx) if main.cam != null else 0.0
	hat_issues.append("M%d x%.0f %s" % [int(main.get("mission_idx")), x, s])
	say("HAT ISSUE: %s" % s)


## Force a random dare from this mission's pool live (harness runs never get the card).
func _force_dare() -> void:
	if not ResourceLoader.exists(P_DARES):
		return
	var D = load(P_DARES)
	var mi := int(main.get("mission_idx"))
	var pool: Array = D.pool(main, mi)
	if pool.is_empty():
		dare_log.append("M%d none" % mi)
		return
	var d: Dictionary = pool[rng.randi() % pool.size()]
	D.tracker(main).begin(d)
	_dare_m[mi] = str(d["id"])
	say("DARE forced live: %s '%s'" % [str(d["id"]), str(d.get("name", ""))])


## The tracker's verdict for this mission ("live" after a clear = stuck dare).
func _dare_note(mi: int) -> void:
	if not ResourceLoader.exists(P_DARES):
		return
	var t = main.get_node_or_null("BsDares") if main.get_node_or_null("BsDares") != null else null
	if t == null:
		for c in main.get_children():
			if c.get_script() != null and str(c.get_script().resource_path).ends_with("bs_dares.gd") and c.get("status") != null:
				t = c
	if t == null:
		dare_log.append("M%d -" % mi)
		return
	var st := str(t.get("status"))
	var did := str((t.get("dare") as Dictionary).get("id", "")) if t.get("dare") is Dictionary else "?"
	if int(t.get("mission")) != mi:
		dare_log.append("M%d none" % mi)
		return
	dare_log.append("M%d %s:%s%s" % [mi, did, st, ("(" + str(t.get("why")) + ")") if str(t.get("why")) != "" else ""])
	say("DARE M%d %s -> %s %s" % [mi, did, st, str(t.get("why"))])
	if st == "live":
		say("DARE STUCK: still live after the mission ended")


## Every 6 frames: dress newcomers, ghost leftovers (a ghost while its hero is up), hats.
func _party_tick() -> void:
	if frames % 6 != 0:
		return
	_dress_all()
	for mgr in get_tree().get_nodes_in_group("bs_ghosts"):
		var gd = mgr.get("ghosts")
		if not (gd is Dictionary):
			continue
		for g in (gd as Dictionary).values():
			if g == null or not is_instance_valid(g) or (g as Node).is_queued_for_deletion():
				continue
			var gid: int = (g as Node).get_instance_id()
			if not ghosts_seen.has(gid):
				ghosts_seen[gid] = true
			var hp = g.get("p")
			var up: bool = hp == null or not is_instance_valid(hp) or bool(hp.get("alive"))
			if up:
				_ghost_bad[gid] = float(_ghost_bad.get(gid, 0.0)) + 0.1
				if absf(float(_ghost_bad[gid]) - 1.0) < 0.05:
					var sl := int(hp.slot) if hp != null and is_instance_valid(hp) else -1
					var s := "M%d x%.0f P%d" % [int(main.get("mission_idx")), (g as Node3D).global_position.x, sl + 1]
					ghost_left.append(s)
					say("GHOST LEFTOVER: %s's ghost still up 1 s after the hero is alive (hero %s)" % ["P%d" % (sl + 1), "freed" if hp == null or not is_instance_valid(hp) else "alive"])
			else:
				_ghost_bad.erase(gid)
	if frames % 30 != 0:
		return
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var sl := int(p.slot)
		if sl >= looks.size() or str(looks[sl]["hat"]) == "none":
			continue
		var mdl = p.get("model")
		if mdl == null or not is_instance_valid(mdl):
			_hat_issue("gone%d" % sl, "P%d model freed mid-mission" % (sl + 1))
			continue
		var head = mdl.get("head")
		if not (head is Node3D):
			continue
		var hat := (head as Node3D).get_node_or_null("Hat") as Node3D
		if hat == null:
			_hat_issue("lost%d" % sl, "P%d's %s hat came off (ride=%s alive=%s)" % [sl + 1, looks[sl]["hat"], str(p.in_vehicle != null), str(p.alive)])
		elif bool(p.alive) and p.in_vehicle == null and (mdl as Node3D).is_visible_in_tree():
			var dd: float = hat.global_position.distance_to((p as Node3D).global_position)
			if dd > 4.0:
				_hat_issue("far%d" % sl, "P%d's hat floats %.1f m from the hero" % [sl + 1, dd])


# ===================================================================== full run through SHELL

func _shell():
	var sh = main.get("shell")
	return sh if sh != null and is_instance_valid(sh) else null


## Fullrun: answer whatever SHELL shows (dare card: everyone accepts; cards / drafts / JARS EARNED /
## initials: ✕ on every party pad now and then). Returns true while a menu holds the game.
func _pump_menus() -> bool:
	var sh = _shell()
	if sh == null:
		return false
	var key := ""
	var dc = sh.get("dare_card")
	if dc != null and is_instance_valid(dc):
		key = "dare"
		var did: int = (dc as Node).get_instance_id()
		if not _voted.has(did) and str(dc.get("state")) == "vote":
			_voted[did] = true
			for v in dc.get("voters"):
				dc.vote(int(v["device"]), 0)
			say("DARE card: everyone accepts '%s'" % str((dc.get("dare") as Dictionary).get("name", "?")))
	var ss := str(sh.get("state"))
	var pod = sh.get("awards_pod")
	if key == "":
		if pod != null and is_instance_valid(pod):
			key = "podium"
		elif sh.cards != null and sh.cards.visible and str(sh.cards.kind) != "":
			key = "card:" + str(sh.cards.kind)
		elif ss != "run":
			key = ss
	if key != _menu_key:
		_menu_key = key
		_menu_t = 0
		if key != "" and key != _flow_last:
			_flow_last = key
			flow.append(key)
			say("MENU %s (shell %s, core %s)" % [key, ss, str(main.state)])
	elif key != "":
		_menu_t += 1
		if _menu_t == 3600:
			stuck_menus.append("M%d %s" % [int(main.get("mission_idx")), key])
			say("STUCK MENU: '%s' up for 60 s (shell %s, core %s)" % [key, ss, str(main.state)])
	if key == "" or ss == "title":
		return false
	if key in ["card:mission_start"]:
		return false   # the mission-start card rides over live play
	if frames % 20 == 0 and sh.pads != null:
		for e in main.party if main.get("party") is Array else []:
			sh.pads.press(int(e.get("device", 100)), "ok", 2)
	return true


func _attach_bots() -> void:
	var live: Array = []
	for b in bots:
		if is_instance_valid(b):
			live.append(b)
	bots = live
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var has := false
		for b in bots:
			if b.p == p:
				has = true
		if has:
			continue
		var b = Bot.attach(main, p)
		b.use_rides = use_rides
		bots.append(b)
		_hp_prev[p.slot] = int(p.hp)
		_veh_prev[p.slot] = null


func _fullrun(party: Array) -> void:
	var sh = _shell()
	if sh == null:
		print("==== BS FULLRUN RESULT ==== bots=%d diff=%s result=NO_SHELL" % [n_bots, diff])
		_drop_saves()
		get_tree().quit(1)
		return
	main.set_meta("bs_dares_test", true)   # the dare card shows (and we vote on it)
	rescue_cap = 25
	BsInput.clear_fake()
	main.player_down.connect(_on_down)
	main.all_out.connect(_on_all_out)
	say("FULLRUN bots=%d diff=%s seed=%d looks %s" % [n_bots, diff, seed_v, _looks_str()])
	sh._open_lobby(1)
	await _wait(10)
	sh._on_lobby_done(party, diff)
	await _wait(5)
	if str(sh.state) == "picker":
		say("mutator picker -> plain run")
		sh._begin_run(null)
	main.hitstop_enabled = false
	main.god = god
	var max_frames := int(max_min * 3600.0)
	var last_m: Node = null
	var at_title := false
	_last_us = Time.get_ticks_usec()
	while frames < max_frames and not at_title:
		while frames < max_frames:
			await get_tree().physics_frame
			frames += 1
			_perf()
			_party_tick()
			_pump_menus()
			if str(sh.state) == "title":
				at_title = true
				break
			if str(main.state) == "playing" and is_instance_valid(main.mission) and main.mission != last_m and str(sh.state) == "run":
				break
		if at_title or frames >= max_frames:
			break
		var m: Node = main.mission
		last_m = m
		_cur_mi = int(main.get("mission_idx"))
		_attach_bots()
		_dress_all()
		boss_t0 = -1.0
		boss_t1 = -1.0
		boss_name = ""
		rescues = 0
		var t0 := T()
		var c0 := continues
		var d0 := deaths.size()
		say("==== M%d '%s' starts (run so far %.0fs)" % [_cur_mi, str(m.title), t0])
		var r: String = await _play(m, max_frames)
		var line := "M%d %s %.0fs cont%d downs%d" % [_cur_mi, r.to_upper(), T() - t0, continues - c0, deaths.size() - d0]
		if boss_name != "":
			line += " boss %s" % (("%.0fs" % (boss_t1 - boss_t0)) if boss_t1 >= 0.0 else "UNBEATEN")
		m_results.append(line)
		say("==== %s" % line)
		if r == "clear":
			await _wait(20)
			_dare_note(_cur_mi)
		elif r != "replaced":
			break
	_finish_full(at_title)


func _finish_full(at_title: bool) -> void:
	for b in bots:
		if is_instance_valid(b):
			b.enabled = false
			b.release()
	var sh = _shell()
	var cleared := 0
	for l in m_results:
		if " CLEAR " in str(l):
			cleared += 1
	var last := int(main.get("last_mission")) if main.get("last_mission") != null else 6
	var need: int = load("res://scripts/bs_save.gd").pos_of(last)   # chapters in this run (8, or 9 with the finale)
	var res := "COMPLETE" if at_title and cleared >= need else ("ENDED_EARLY" if at_title else ("TIMEOUT" if frames >= int(max_min * 3600.0) else "ABORT"))
	if ResourceLoader.exists(P_DARES):
		var t = null
		for c in main.get_children():
			if c.get_script() != null and str(c.get_script().resource_path).ends_with("bs_dares.gd") and c.get("status") != null:
				t = c
		if t != null:
			var a: Array = []
			for r in t.results():
				a.append("M%d %s:%s" % [int(r["mission"]), str(r["id"]), "won" if bool(r["ok"]) else "failed"])
			print("---- dares (tracker): %s" % ", ".join(a))
	var cause_count := {}
	for d in deaths:
		cause_count[str(d[4])] = int(cause_count.get(str(d[4]), 0)) + 1
	print("")
	print("---- missions: %s" % " | ".join(m_results))
	print("---- flow: %s" % " > ".join(flow))
	print("---- deaths by cause: %s" % str(cause_count))
	print("---- dares (seen at each clear): %s" % ", ".join(dare_log))
	print("---- frame spikes > 50 ms: %s" % ", ".join(spikes))
	print("---- ghost leftovers: %s" % ", ".join(ghost_left))
	print("---- hat issues: %s" % " | ".join(hat_issues))
	print("---- stuck menus: %s" % ", ".join(stuck_menus))
	if _err.errors > 0:
		print("---- %d engine/script errors:" % _err.errors)
		var ks: Array = _err.seen.keys()
		for i in mini(ks.size(), 12):
			print("     %dx %s" % [int(_err.seen[ks[i]]), ks[i]])
	var avg := phys_sum / maxf(1.0, float(phys_n))
	print("==== BS FULLRUN RESULT ==== bots=%d diff=%s result=%s cleared=%d/%d time=%.0fs continues=%d deaths=%d dares=%s podium=%s jars=%s initials=%s ghosts=%d ghost_left=%d hat_issues=%d stuck_menus=%d frame_avg=%.2fms frame_max=%.1fms spikes=%d errors=%d shell=%s seed=%d looks=%s wall=%.0fs" % [
		n_bots, diff, res, cleared, last, T(), continues, deaths.size(), ",".join(dare_log) if not dare_log.is_empty() else "-",
		str(flow.has("podium")), str(flow.has("summary")), str(flow.has("card:group") or flow.has("card:name")),
		ghosts_seen.size(), ghost_left.size(), hat_issues.size(), stuck_menus.size(), avg, phys_max, spikes_n, _err.errors,
		str(sh.state) if sh != null else "-", seed_v, _looks_str(), (Time.get_ticks_msec() - _t_wall0) / 1000.0])
	_drop_saves()
	get_tree().quit(0 if res == "COMPLETE" else 1)



# ===================================================================== PILLOW BRAWL matrix

var br_rounds: Array = []      # one line per round
var br_issues: Array = []
var br_flow: Array = []
var br_idle: Array = []
var br_hill_seen := {}         # hill index -> true
var br_hill_used := {}         # hill index -> frames someone stood in it
var br_back := "-"
var br_heroes := 0
var br_out := 0
var br_orphan := 0
var br_nobomb_max := 0.0


func _br_issue(s: String) -> void:
	if br_issues.has(s):
		return
	br_issues.append(s)
	say("BRAWL ISSUE: " + s)


func _br_mgr():
	for n in get_tree().get_nodes_in_group("bs_brawl"):
		if is_instance_valid(n) and not (n as Node).is_queued_for_deletion():
			return n
	return null


func _br_inside(q) -> bool:
	var g: Vector3 = (q as Node3D).global_position
	return g.x > -1.5 and g.x < 31.5 and g.y > -6.0 and g.y < 40.0


func _br_frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		frames += 1


func _br_press(b, k: String) -> void:
	for d in b._devs():
		b.pads.press(int(d), k, 2)
	await _br_frames(5)


func _brawl_run() -> void:
	var Brawl = load("res://scripts/bs_brawl.gd")
	var sh = _shell()
	var humans: Array = []
	for i in b_humans:
		humans.append({"slot": i, "device": 100 + i, "hero": "", "color": main.SLOT_COLORS[i]})
	if sh != null:
		sh.screen.visible = false
		sh._set_state("run")
	BsInput.clear_fake()
	say("BRAWL arena=%d mode=%s humans=%d fill=%d" % [b_arena, b_mode, b_humans, b_fill])
	var b = Brawl.start(main, humans, b_arena, false, b_mode, b_fill)
	main.hitstop_enabled = false
	_last_us = Time.get_ticks_usec()
	var plan := ["again", "mode", "back"]
	for r in 3:
		b = _br_mgr()
		if b == null:
			_br_issue("round %d: no brawl manager" % (r + 1))
			break
		var ok: bool = await _br_round(b, r + 1)
		if not ok:
			break
		await _br_choose(b, plan[r])
	await _br_frames(10)
	if br_flow.has("back"):
		var no_mgr := _br_mgr() == null
		var good: bool = no_mgr and not bool(main.brawl) and float(main.brawl_dmg) == 1.0 and (main.mods as Dictionary).is_empty() and not bool(main.paused)
		var shs := str(sh.state) if sh != null else "-"
		br_back = "ok" if good and (sh == null or shs == "title") else "BAD(mgr gone %s brawl %s dmg %s mods %s paused %s shell %s)" % [str(no_mgr), str(main.brawl), str(main.brawl_dmg), str(main.mods), str(main.paused), shs]
		if br_back != "ok":
			_br_issue("BACK didn't restore campaign rules: " + br_back)
	_br_finish()


## One round: wait for play, attach bots to the "human" slots, watch it to the end, close the podium.
func _br_round(b, r: int) -> bool:
	var n := 0
	while not (b.state in ["intro", "play"]):
		await _br_frames(1)
		n += 1
		if not is_instance_valid(b) or n > 1500:
			_br_issue("round %d never started (state %s)" % [r, str(b.state) if is_instance_valid(b) else "freed"])
			return false
	for p in main.players:
		if is_instance_valid(p) and p.get_node_or_null("Bot") == null:
			var bt = Bot.attach(main, p)
			bt.use_rides = b_mode != "potato"
	var want := maxi(2, b_humans + b_fill)
	br_heroes = main.players.size()
	if main.players.size() != want:
		_br_issue("round %d: %d heroes, wanted %d" % [r, main.players.size(), want])
	var t0 := frames
	var last := {}
	var still := {}
	var orphan_run := 0
	var nobomb := 0.0
	var out_slots := {}
	while true:
		await _br_frames(1)
		if not is_instance_valid(b):
			_br_issue("round %d: manager freed mid-round" % r)
			return false
		_perf()
		var st := str(b.state)
		if st in ["awards", "over"]:
			break
		if frames - t0 > int((b.ROUND_T + 40.0) * 60.0):
			_br_issue("round %d didn't end by itself (t_left %.1f, state %s, paused %s)" % [r, float(b.t_left), st, str(main.paused)])
			b.end_round()
			continue
		if st != "play":
			continue
		if T() >= trace.x and T() <= trace.y and frames % 30 == 0:
			var parts: Array = []
			for q in main.players:
				var bt = q.get_node_or_null("Bot")
				parts.append("P%d %s hp%d %s f%d [%s]" % [int(q.slot) + 1, _v((q as Node3D).global_position), int(q.hp), "up" if q.alive else "DOWN", int(q.facing), str(bt.note) if bt != null else "-"])
			say("  trace t%.1f bonks %s bullets %d | %s" % [float(b._t), str(b.bonks), main.bullets.count(), " | ".join(parts)])
		var living := 0
		for q in main.players:
			if is_instance_valid(q) and q.alive:
				living += 1
		if b_mode == "potato":
			var bomb = b._bomb
			var hv: bool = b.holder != null and is_instance_valid(b.holder)
			if bomb != null and is_instance_valid(bomb) and bomb.visible and not hv:
				orphan_run += 1
				if orphan_run == 30:
					br_orphan += 1
					_br_issue("potato: bomb visible with no holder (arena %d, round %d, t %.0f)" % [b_arena, r, float(b._t)])
			else:
				orphan_run = 0
			if b.holder != null and not is_instance_valid(b.holder):
				_br_issue("potato: holder freed but still referenced (round %d)" % r)
			if not hv and living >= 2:
				nobomb += 1.0 / 60.0
				br_nobomb_max = maxf(br_nobomb_max, nobomb)
				if absf(nobomb - 6.0) < 0.01:
					_br_issue("potato: no bomb in play for 6 s with %d heroes up (round %d)" % [living, r])
			else:
				nobomb = 0.0
		if b_mode == "hill":
			var hs: Array = main.mission.get("hills") if main.mission.get("hills") is Array else []
			var hi := int(b._hill_i) % maxi(1, hs.size())
			br_hill_seen[hi] = true
			var zone: Rect2 = b.hill_rect().grow(0.2)
			for q in main.players:
				if is_instance_valid(q) and q.alive and zone.has_point((q.bs_box() as Rect2).get_center()):
					br_hill_used[hi] = int(br_hill_used.get(hi, 0)) + 1
					break
		if frames % 60 == 0:
			for q in main.players:
				if not is_instance_valid(q) or not q.alive:
					continue
				var sl := int(q.slot)
				var g: Vector3 = (q as Node3D).global_position
				if not _br_inside(q):
					br_out += 1
					if not out_slots.has(sl):
						out_slots[sl] = true
						_br_issue("P%d outside the arena at %s (arena %d, round %d)" % [sl + 1, _v(g), b_arena, r])
				if last.has(sl) and (last[sl] as Vector3).distance_to(g) < 0.3 and q.in_vehicle == null:
					still[sl] = int(still.get(sl, 0)) + 1
					if int(still[sl]) == 10:
						var why := ""
						if b_mode == "hill" and b.hill_rect().grow(0.3).has_point((q.bs_box() as Rect2).get_center()):
							why = " (on the hill)"
						elif b_mode == "potato" and q != b.holder:
							why = " (potato: waiting away from the bomb)"
						br_idle.append("R%d P%d %s%s" % [r, sl + 1, _v(g), why])
						say("IDLE 10 s: P%d at %s%s" % [sl + 1, _v(g), why])
				else:
					still[sl] = 0
				last[sl] = g
	var by := "timer" if float(b.t_left) <= 0.01 else "target"
	var sc: Array = []
	for k in b.bonks:
		sc.append(int(b.bonks[k]))
	sc.sort()
	sc.reverse()
	var line := "R%d %s %.0fs scores=%s kos=%s pops=%d crates=%d rides=%d" % [r, by, float(b._t), str(sc), str(b.kos.values()), int(b.pops), int(b.crates_dropped), int(b.rides_dropped)]
	br_rounds.append({"by": by, "t": float(b._t), "sc": sc, "line": line})
	say("ROUND " + line)
	# podium -> scoreboard
	var k2 := 0
	while str(b.state) == "awards" and k2 < 60 * 40:
		await _br_frames(10)
		k2 += 10
		for d in b._devs():
			b.pads.press(int(d), "ok", 2)
	if str(b.state) != "over":
		_br_issue("round %d: podium didn't hand over to the scoreboard (state %s)" % [r, str(b.state)])
		return false
	if not bool(main.paused):
		_br_issue("round %d: scoreboard up but the arena isn't frozen" % r)
	br_flow.append("podium")
	return true


## Scoreboard: AGAIN (✕) / MODE (↓↓ ✕, then START on the setup screen) / BACK (↓↓↓ ✕).
func _br_choose(b, c: String) -> void:
	var n := 0
	while float(b._over_t) < 1.1 and n < 300:
		await _br_frames(1)
		n += 1
	var downs := {"again": 0, "new": 1, "mode": 2, "back": 3}
	for i in int(downs[c]):
		await _br_press(b, "down")
	await _br_press(b, "ok")
	br_flow.append(c)
	if c == "mode":
		if str(b.state) != "setup":
			_br_issue("MODE didn't open the setup screen (state %s)" % str(b.state))
			return
		await _br_frames(30)
		for i in 3:
			await _br_press(b, "down")
		await _br_press(b, "ok")
		if not (str(b.state) in ["build", "intro", "play"]):
			_br_issue("setup START didn't start a round (state %s, row %d)" % [str(b.state), int(b.setup_sel)])
		elif str(b.mode) != b_mode or int(b.arena) != b_arena:
			_br_issue("setup START changed mode/arena (%s/%d)" % [str(b.mode), int(b.arena)])
	elif c == "again":
		await _br_frames(5)
		if not (str(b.state) in ["build", "intro", "play"]):
			_br_issue("AGAIN didn't start a round (state %s)" % str(b.state))


func _br_finish() -> void:
	var ends: Array = []
	var lens: Array = []
	var spread: Array = []
	for rr in br_rounds:
		ends.append(rr["by"])
		lens.append("%.0f" % float(rr["t"]))
		var sc: Array = rr["sc"]
		spread.append("%d-%d" % [int(sc[0]), int(sc[sc.size() - 1])] if not sc.is_empty() else "-")
	for rr in br_rounds:
		print("---- " + str(rr["line"]))
	print("---- idle 10 s+: %s" % ", ".join(br_idle))
	if b_mode == "hill":
		var hu: Array = []
		for h in br_hill_seen:
			hu.append("hill%d:%.0fs" % [int(h), int(br_hill_used.get(h, 0)) / 60.0])
		print("---- hill time occupied (anyone inside, any count): %s" % ", ".join(hu))
	print("---- frame spikes > 50 ms: %s" % ", ".join(spikes))
	if _err.errors > 0:
		print("---- %d engine/script errors:" % _err.errors)
		var ks: Array = _err.seen.keys()
		for i in mini(ks.size(), 12):
			print("     %dx %s" % [int(_err.seen[ks[i]]), ks[i]])
	var hills := "-"
	if b_mode == "hill":
		var used := 0
		for h in br_hill_seen:
			if int(br_hill_used.get(h, 0)) > 0:
				used += 1
		hills = "%d/%d" % [used, br_hill_seen.size()]
	var avg := phys_sum / maxf(1.0, float(phys_n))
	var res := "OK" if br_issues.is_empty() and _err.errors == 0 else "ISSUES"
	print("==== BS BRAWL RESULT ==== arena=%d mode=%s humans=%d fill=%d heroes=%d result=%s rounds=%d ends=%s lens=%s scores=%s out=%d orphan=%d nobomb_max=%.1fs hills=%s idle=%d flow=%s back=%s frame_avg=%.2fms frame_max=%.1fms spikes=%d errors=%d issues=%s wall=%.0fs" % [
		b_arena, b_mode, b_humans, b_fill, br_heroes, res, br_rounds.size(), ",".join(ends), ",".join(lens),
		"|".join(br_rounds.map(func(rr): return ",".join((rr["sc"] as Array).map(func(v): return str(v))))), br_out, br_orphan, br_nobomb_max, hills, br_idle.size(),
		">".join(br_flow), br_back, avg, phys_max, spikes_n, _err.errors, " | ".join(br_issues) if not br_issues.is_empty() else "-", (Time.get_ticks_msec() - _t_wall0) / 1000.0])
	_drop_saves()
	get_tree().quit(0 if res == "OK" else 1)

func _exit_tree() -> void:
	_drop_saves()
