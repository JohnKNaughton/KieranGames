extends Node3D
## BIOSLOP root (CORE): the script on scenes/bioslop.tscn. Group "bs_main".
## See BIOSLOP.md for the contract. Extras beyond the contract (all safe to call):
##   world: Node3D        everything gameplay lives under it (pausable). main itself is
##                        PROCESS_MODE_ALWAYS, so SHELL UI added under main keeps running.
##   state: String        "idle" | "building" | "playing" | "clear" | "continue" | "title" | "done"
##   god: bool            (tests) players ignore hits
##   hitstop_enabled: bool
##   shell: Node          SHELL's bs_title.gd flow, created once in _ready (stays for the scene)
##   mission_begun(idx)   extra signal: building done, play starts (mission_started fires
##                        before the build steps, so SHELL can show the card meanwhile)
##   restart_mission(), continue_run()
##   lead_player(exclude = null), continue_all(), continue_player(slot)
##   spawn_enemy(kind, at, opts = {}), spawn_vehicle(kind, at), spawn_captive(item, at),
##   spawn_boss(id, arena), say(text, who = "RADIO"), play_sfx(id, pos = null),
##   mission_clear(), apply_env(style), medium_at(pos)
## Missions: mission_idx 1..6 load res://scripts/bs_m<idx>.gd; 0 (or a missing file)
## loads the sandbox (bs_sandbox.gd).
## Auto flow when nobody listens: if no one is connected to mission_cleared, main calls
## next_mission() after 3.5 s; to all_out, main continues everyone after 3 s; to
## run_finished, main returns to the BIOSLOP title. SHELL connects to take over.
## Standalone: bioslop.tscn shows SHELL's title if bs_title.gd exists, else auto-starts the sandbox
## with one player on keyboard + pad 0 (device -3). `-- --bssandbox` forces the sandbox.

signal mission_started(idx)
signal mission_cleared(idx, stats)
signal player_down(p)
signal all_out
signal run_finished
signal mission_begun(idx)
## HOOK LAYER (UPGRADES / META / mutators): see "MODS + HOOKS" below and BIOSLOP.md ## Status.
signal hook(name: String, data: Dictionary)   # (extra) build finished, players placed, play starts

const Player = preload("res://scripts/bs_player.gd")
const BulletsScr = preload("res://scripts/bs_bullets.gd")
const FxScr = preload("res://scripts/bs_fx.gd")
const CamScr = preload("res://scripts/bs_camera.gd")
const PickupScr = preload("res://scripts/bs_pickup.gd")
const Kit = preload("res://scripts/bs_kit.gd")
const BsInput = preload("res://scripts/bs_input.gd")

const SLOT_COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]
const MISSION_COUNT := 6   # the id of the LAST campaign chapter (SAVE.ORDER ends with it)
const SAVE = preload("res://scripts/bs_save.gd")   # SAVE.ORDER: the campaign order of mission ids
const MAX_FOES := 40

var players: Array = []
var party: Array = []
var difficulty := "easy"
var mission_idx := 0
var mission: Node3D
var cam: Camera3D
var bullets: Node3D
var fx: Node3D
var tags: Node = null       # bs_tags.gd: P-tag fan-out + rider tag rows
var funw = null             # FUNWEAPONS: bs_funweapons.gd (guarded; null = no fun weapons)
var sfx = null
var music = null
var announcer = null
var hud = null
var paused := false: set = _set_paused

var world: Node3D
var state := "idle"
var god := false
var hitstop_enabled := true
var shell: Node = null
var stats := {}
## ---- MODS + HOOKS ---------------------------------------------------------------
## mods: squad-wide tunables. CORE never clears them on its own (call reset_mods() when
## a new run starts; UPGRADES/META own that). Read with mod(key, default).
## Multipliers default 1.0, additive keys default 0. Full key list in BIOSLOP.md Status.
var mods: Dictionary = {}
var revives_used := 0        # "revive" mod charges used this mission
var total_deaths := 0        # whole group, whole run: +1 every time any hero goes down (both difficulties)
var style_pts := 0.0         # Arcade Style/Hype meter (0..100 -> C / B / A / S / SSS SLOP KING!)
var style_bump := 0.0        # HUD emblem scale bounce on style gain / rank up
var run_stats := {}          # filled just before run_finished: total_deaths, player_deaths {slot: n}, scores
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var _steps: Array = []
var _step_i := 0
var _hitstop_until := 0
var _auto_next := -1.0
var _auto_cont := -1.0
var _enemy_shot_cd := 0.0
var _pause_node: Node = null


func _ready() -> void:
	add_to_group("bs_main")
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.time_scale = 1.0
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world_env = WorldEnvironment.new()
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = Vector3(-52, -28, 0)
	add_child(sun)
	apply_env(Kit.style("beach"))
	cam = CamScr.new()
	cam.main = self
	cam.name = "Cam"
	world.add_child(cam)
	bullets = BulletsScr.new()
	bullets.main = self
	bullets.name = "Bullets"
	world.add_child(bullets)
	fx = FxScr.new()
	fx.main = self
	fx.name = "Fx"
	world.add_child(fx)
	tags = load("res://scripts/bs_tags.gd").new()   # P-tag fan-out + rider tag rows
	tags.main = self
	tags.name = "Tags"
	world.add_child(tags)
	sfx = _opt("res://scripts/bs_sfx.gd")
	music = _opt("res://scripts/bs_music.gd")
	announcer = _opt("res://scripts/bs_announcer.gd")
	hud = _opt("res://scripts/bs_hud.gd")
	if hud is Node and (hud as Node).has_method("setup"):
		hud.setup(self)
	# SHELL's flow (title -> lobby -> start_run; cards; pause) lives for the whole scene
	shell = _opt("res://scripts/bs_title.gd")
	if shell is Node and (shell as Node).has_method("setup"):
		shell.setup(self)
	_opt("res://scripts/bs_ghost.gd")   # GHOST: knocked-out heroes float as ghosts (guarded; watches players)
	funw = _opt("res://scripts/bs_funweapons.gd")   # FUNWEAPONS: throwaway fun weapons (crates, stands, drops)
	call_deferred("_boot")


## Guarded load of another agent's module. Nodes are added under main.
func _opt(path: String):
	if not ResourceLoader.exists(path):
		return null
	var scr = load(path)
	if scr == null or not (scr is Script) or not (scr as Script).can_instantiate():
		return null
	var o = scr.new()
	if o is Node:
		(o as Node).name = path.get_file().get_basename()
		add_child(o)
	return o


func _boot() -> void:
	if has_meta("bs_test") or (get_parent() != null and get_parent().is_in_group("bs_test")):
		return
	if OS.get_cmdline_user_args().has("--bssandbox"):
		start_run([], "easy", 0)
	elif shell == null:
		start_run([], "easy", 0)   # no SHELL yet: straight into the sandbox


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if music != null and music.has_method("stop"):
		music.stop()


# ---------------------------------------------------------------- run flow

func default_party() -> Array:
	return [{"slot": 0, "device": -3, "hero": "", "color": SLOT_COLORS[0]}]


func mod(key: String, default = 1.0):
	return mods.get(key, default)


func reset_mods() -> void:
	mods = {}


## emit `hook(name, data)`; data always gets "name".
func emit_hook(name: String, data: Dictionary = {}) -> void:
	data["name"] = name
	hook.emit(name, data)


## shared kill / captive / bullet-hit reporting (bullets, explosions, bonks call this)
func after_hit(tn: Node, was_alive: bool, by: Node, kind: String, dmg: float, at: Vector3, is_bullet: bool) -> void:
	if not is_instance_valid(tn):
		return
	if is_bullet:
		emit_hook("bullet_hit", {"target": tn, "by": by, "kind": kind, "dmg": dmg, "pos": at})
	var al = tn.get("alive")
	if not was_alive or al == null or bool(al):
		return
	var tm = tn.get("team")
	var team := int(tm) if tm != null else 1
	if team == 1:
		stats["kills"] = int(stats.get("kills", 0)) + 1
		add_style(6.0)
		if by != null and is_instance_valid(by):
			if by.has_method("on_kill_streak"):
				by.on_kill_streak(at)
			else:
				var drv = by.get("driver")
				if drv is Node and is_instance_valid(drv) and (drv as Node).has_method("on_kill_streak"):
					(drv as Node).on_kill_streak(at)
		emit_hook("kill", {"target": tn, "by": by, "kind": kind, "pos": at, "boss": tn == (mission.get("boss") if mission != null else null)})
	elif team == -1 and tn.get("freed") != null:
		notify_captive(tn, by)


## captives call this (or CORE does when a hit frees one): hook "captive"
func notify_captive(c: Node, by: Node) -> void:
	if c != null and c.has_meta("bs_hooked"):
		return
	if c != null:
		c.set_meta("bs_hooked", true)
	if by != null and by.get("rescues") != null:
		by.rescues += 1
	emit_hook("captive", {"captive": c, "by": by, "pos": (c as Node3D).global_position if c is Node3D else Vector3.ZERO})


func _base_time_scale() -> float:
	return clampf(float(mod("game_speed", 1.0)), 0.25, 3.0)


var last_mission := MISSION_COUNT   # META sets 7 for TRUE FINALE runs; start_run doesn't reset it
var custom_script := ""       # set by start_run_script: mission idx 0 loads this instead of the sandbox
var brawl_dmg := 1.0          # PILLOW BRAWL modes: damage multiplier hero-on-hero (0 = shove only)
var brawl := false            # PILLOW BRAWL (ARENA, bs_brawl.gd): heroes' shots and booms hit OTHER heroes


func start_run(p_party: Array, p_difficulty: String, p_mission_idx: int) -> void:
	custom_script = ""
	brawl = false
	brawl_dmg = 1.0
	_start_party(p_party, p_difficulty)
	_load_mission(p_mission_idx)


## Start a run on any mission script (a bs_mission.gd subclass), e.g. PLAYGROUND's course.
## The mission runs as idx 0; next_mission()/restart reload the same script. Returns the
## mission node (still building; mission_begun fires when it's ready).
func start_run_script(p_party: Array, p_difficulty: String, path: String) -> Node:
	custom_script = path if ResourceLoader.exists(path) else ""
	_start_party(p_party, p_difficulty)
	_load_mission(0)
	return mission


func _start_party(p_party: Array, p_difficulty: String) -> void:
	_teardown_mission()
	_clear_players()
	total_deaths = 0
	style_pts = 0.0
	run_stats = {}
	party = p_party.duplicate(true) if not p_party.is_empty() else default_party()
	difficulty = p_difficulty if p_difficulty in ["easy", "arcade"] else "easy"
	paused = false
	for e in party:
		var ent: Dictionary = e
		if not ent.has("color"):
			ent["color"] = SLOT_COLORS[int(ent.get("slot", 0)) % 4]
		var p: CharacterBody3D = Player.new()
		p.setup(self, ent, difficulty)
		world.add_child(p)
		players.append(p)


func next_mission() -> void:
	_auto_next = -1.0
	if mission_idx == 0:
		_load_mission(0)
	elif _next_id() == 0:
		state = "done"
		run_stats = _death_stats()
		run_finished.emit()
		if run_finished.get_connections().is_empty():
			quit_to_bioslop_title()
	else:
		_load_mission(_next_id())


## Dune chapters: the mission id after this one in the campaign ORDER (1, 8, 2, 9, 3, 4, 5, 6,
## then 7 when last_mission says this is a TRUE FINALE run); 0 = this run ends here.
func _next_id() -> int:
	if mission_idx == last_mission or SAVE.pos_of(mission_idx) >= SAVE.pos_of(last_mission):
		return 0
	var n := SAVE.next_after(mission_idx)
	if n == 0 and last_mission == SAVE.FINALE and mission_idx == SAVE.last_id():
		n = SAVE.FINALE
	return n


## Tears the run down; SHELL (if present) shows its own title afterwards.
func quit_to_bioslop_title() -> void:
	_teardown_mission()
	_clear_players()
	paused = false
	state = "title"
	Engine.time_scale = 1.0
	if music != null and music.has_method("stop"):
		music.stop()
	if shell == null or not is_instance_valid(shell):
		start_run([], "easy", 0)


## CORE (QA5, no lockouts): who may drive a menu that captured `captured` devices when it
## opened. Keeps the captured devices still present (keyboard -1 and virtual pads >= 100
## always are; a pad while plugged in), plus party pads that came back under a NEW id (the
## shell's on_joy moves the party's slot to the new id). If none of them is present: every
## plugged-in pad. The laptop keyboard (-1) is ALWAYS in the list (QA5 N-5/N-6), so whoever
## is at the laptop can help on shared menus. Gameplay input stays per-player (not this).
## "Plugged in" asks the shell's Pads (tests simulate unplugging there), else Godot.
func menu_devices(captured: Array) -> Array:
	var out: Array = []
	var lost := false
	for d in captured:
		var di := int(d)
		if pad_present(di):
			if not out.has(di):
				out.append(di)
		else:
			lost = true
	if lost:
		for e in party:
			var pd := int((e as Dictionary).get("device", -99)) if e is Dictionary else -99
			if pd >= 0 and pd < 100 and pad_present(pd) and not out.has(pd):
				out.append(pd)   # a party pad back under a new id
	if out.is_empty():
		for d in pads_plugged():
			if not out.has(int(d)):
				out.append(int(d))
	if not out.has(-1):
		out.append(-1)   # QA5 N-5/N-6: the laptop keyboard always helps on shared menus
	return out


## CORE: can device d press anything right now? (keyboard / virtual: always; a pad: plugged in)
func pad_present(d: int) -> bool:
	if d < 0 or d >= 100:
		return true
	var sp = shell.get("pads") if shell != null and is_instance_valid(shell) else null
	if sp != null and sp.has_method("connected"):
		return bool(sp.connected(d))
	return Input.get_connected_joypads().has(d)


## CORE: the pads plugged in right now (the shell's view, so tests can unplug them).
func pads_plugged() -> Array:
	var sp = shell.get("pads") if shell != null and is_instance_valid(shell) else null
	if sp != null and sp.has_method("pads_in"):
		return sp.pads_in()
	return Array(Input.get_connected_joypads())


## Replay the current mission from its start (scores kept as they were when it began).
func restart_mission() -> void:
	var sc0: Dictionary = stats.get("score0", {})
	for p in players:
		if sc0.has(p.slot):
			p.score = int(sc0[p.slot])
		p.out = false
		if difficulty == "arcade" and p.lives <= 0:
			p.lives = 3
	paused = false
	_load_mission(mission_idx)


func quit_to_goober() -> void:
	Engine.time_scale = 1.0
	if music != null and music.has_method("stop"):
		music.stop()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _close_shell() -> void:
	if shell != null and is_instance_valid(shell):
		shell.queue_free()
	shell = null


func _clear_players() -> void:
	for p in players:
		if is_instance_valid(p):
			p.queue_free()
	players.clear()


func _teardown_mission() -> void:
	_prebuilt_bosses.clear()
	if mission != null and is_instance_valid(mission):
		world.remove_child(mission)
		mission.queue_free()
	mission = null
	for n in get_tree().get_nodes_in_group("bs_enemy"):
		if is_instance_valid(n) and not n.is_queued_for_deletion() and world.is_ancestor_of(n):
			n.queue_free()
	if bullets != null:
		bullets.clear()
	if fx != null:
		fx.clear()
	BsInput.clear_fake()


func _load_mission(idx: int) -> void:
	_teardown_mission()
	style_pts = 0.0
	_auto_next = -1.0
	_auto_cont = -1.0
	mission_idx = idx
	var path := "res://scripts/bs_m%d.gd" % idx
	var fallback := false
	if idx == 0 and custom_script != "":
		path = custom_script
	elif idx <= 0 or not ResourceLoader.exists(path):
		path = "res://scripts/bs_sandbox.gd"
		fallback = idx > 0
	var scr = load(path)
	if scr == null or not (scr as Script).can_instantiate():
		scr = load("res://scripts/bs_sandbox.gd")
		fallback = idx > 0
	mission = scr.new()
	mission.name = "Mission"
	mission.main = self
	if fallback:
		mission.title = "MISSION %d" % SAVE.pos_of(idx)
		mission.subtitle = "(not built yet: here's the sandbox)"
	world.add_child(mission)
	for p in players:
		(p as Node).process_mode = Node.PROCESS_MODE_DISABLED
		(p as Node3D).visible = false
	state = "building"
	_steps = mission.build_steps()
	_steps.append(_prewarm)   # last build step: rides + bosses this mission uses
	_step_i = 0
	if hud != null and hud.has_method("mission_card"):
		hud.mission_card(idx, mission.title, mission.subtitle)
	mission_started.emit(idx)   # SHELL shows the card while the steps build
	if announcer != null and announcer.has_method("say"):
		announcer.say("mission_start")


func _begin_mission() -> void:
	state = "playing"
	cam.reset(mission.spawn)
	mission.begin()   # after the reset, so a lock / ceil / zoom set in begin() or on_begin() sticks
	stats = {"t0": Time.get_ticks_msec(), "kills": 0, "downs": 0, "pickups": 0, "score0": {}}
	revives_used = 0
	Engine.time_scale = _base_time_scale()
	var i := 0
	for p in players:
		var pl: CharacterBody3D = p
		pl.process_mode = Node.PROCESS_MODE_INHERIT
		pl.visible = true
		pl.global_position = mission.spawn + Vector3(-1.2 * i, 0.5, 0)
		pl.velocity = Vector3.ZERO
		pl.alive = true
		pl.out = false
		pl.hp = pl.max_hp
		pl.invuln = 1.0
		pl.plat = null
		pl.in_vehicle = null
		pl.collision_layer = 1 << 2
		pl.collision_mask = 1
		(stats["score0"] as Dictionary)[pl.slot] = pl.score
		i += 1
	if music != null and music.has_method("play"):
		music.play(mission.music)
	emit_hook("mission_start", {"idx": mission_idx, "mission": mission})
	mission_begun.emit(mission_idx)


func mission_clear() -> void:
	if state != "playing":
		return
	state = "clear"
	stats["time"] = (Time.get_ticks_msec() - int(stats.get("t0", 0))) / 1000.0
	var sc := {}
	for p in players:
		sc[p.slot] = p.score
		p.invuln = 999.0
	stats["scores"] = sc
	stats.merge(_death_stats(), true)
	if announcer != null and announcer.has_method("say"):
		announcer.say("mission_complete")
	if music != null and music.has_method("play"):
		music.play("clear")
	emit_hook("mission_clear", {"idx": mission_idx, "stats": stats})
	mission_cleared.emit(mission_idx, stats)
	if mission_cleared.get_connections().is_empty():
		_auto_next = 3.5


## deaths: "deaths" (this mission), "total_deaths" (run so far), "player_deaths" {slot: n}
func _death_stats() -> Dictionary:
	var pd := {}
	var sc := {}
	for p in players:
		pd[p.slot] = int(p.get("deaths")) if p.get("deaths") != null else 0
		sc[p.slot] = p.score
	return {"deaths": int(stats.get("downs", 0)), "total_deaths": total_deaths, "player_deaths": pd, "scores": sc}


func on_player_down(p: Node) -> void:
	if brawl:
		return   # PILLOW BRAWL KOs are bonks: no death counts, no player_down (bs_brawl counts them)
	stats["downs"] = int(stats.get("downs", 0)) + 1
	total_deaths += 1
	player_down.emit(p)
	if difficulty != "arcade":
		return
	for q in players:
		if not q.out:
			return
	state = "continue"
	if announcer != null and announcer.has_method("say"):
		announcer.say("continue")
	all_out.emit()
	if all_out.get_connections().is_empty():
		_auto_cont = 3.0


func continue_all() -> void:
	_auto_cont = -1.0
	for p in players:
		if p.out:
			p.continue_play()
	if state == "continue":
		state = "playing"


## SHELL's CONTINUE: every party player gets 3 lives, score 0, and drops back in.
func continue_run() -> void:
	_auto_cont = -1.0
	for p in players:
		p.continue_play()
	if state == "continue":
		state = "playing"


func continue_player(slot: int) -> void:
	for p in players:
		if p.slot == slot and p.out:
			p.continue_play()
	if state == "continue":
		state = "playing"


func on_pickup(p: Node, kind: String) -> void:
	stats["pickups"] = int(stats.get("pickups", 0)) + 1
	emit_hook("pickup", {"player": p, "kind": kind})


func on_lock(_e: Dictionary) -> void:
	pass


func on_unlock() -> void:
	if hud != null and hud.has_method("go_arrow"):
		hud.go_arrow()
	elif fx != null:
		var r := screen_rect()
		fx.text(Vector3(r.end.x - 4.0, r.get_center().y + 2.0, 0), "GO ->", Color("ffd23f"), 1.6)


func on_checkpoint(_x: float) -> void:
	pass


func on_boss_defeated(b: Node) -> void:
	emit_hook("boss_kill", {"boss": b, "idx": mission_idx})
	if hud != null and hud.has_method("boss_bar"):
		hud.boss_bar("", 0.0)
	shake(1.0)


# ---------------------------------------------------------------- frame

func _process(_delta: float) -> void:
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = _base_time_scale()
	if state == "building":
		var n := 0
		var t0 := Time.get_ticks_usec()
		while _step_i < _steps.size():
			var c: Callable = _steps[_step_i]
			_step_i += 1
			if c.is_valid():
				c.call()
			n += 1
			if Time.get_ticks_usec() - t0 > 8000:
				break
		if _step_i >= _steps.size():
			_begin_mission()
		return
	if state in ["playing", "clear", "continue"] and shell == null:
		for p in players:   # fallback pause only when SHELL is missing
			var i: Dictionary = BsInput.read(p.device)
			if i.get("pause_p", false):
				_fallback_pause(p.slot)
				break


func _physics_process(delta: float) -> void:
	if paused:
		return
	_enemy_shot_cd = maxf(0.0, _enemy_shot_cd - delta)
	style_bump = maxf(0.0, style_bump - delta * 3.8)
	if not brawl and state == "playing" and style_pts > 0.0:
		var decay := 3.6 if style_pts >= 62.0 else (2.6 if style_pts >= 25.0 else 1.8)
		style_pts = maxf(0.0, style_pts - decay * delta)
	if _auto_next > 0.0:
		_auto_next -= delta
		if _auto_next <= 0.0:
			next_mission()
	if _auto_cont > 0.0:
		_auto_cont -= delta
		if _auto_cont <= 0.0:
			continue_all()
	if state == "clear":
		for p in players:
			if p.alive and p.model != null and p.model.has_method("pose"):
				p.state = "cheer"


func _fallback_pause(slot: int) -> void:
	if paused:
		if _pause_node == null or not is_instance_valid(_pause_node):
			paused = false
		return
	var path := "res://scripts/bs_pause.gd"
	paused = true
	if ResourceLoader.exists(path):
		var scr = load(path)
		if scr != null and (scr as Script).can_instantiate():
			_pause_node = scr.new()
			add_child(_pause_node)
			if _pause_node.has_method("setup"):
				_pause_node.setup(self, slot)


func _set_paused(v: bool) -> void:
	paused = v
	if world != null:
		world.process_mode = Node.PROCESS_MODE_DISABLED if v else Node.PROCESS_MODE_PAUSABLE
	if music != null and music.has_method("duck"):
		music.duck(v)


# ---------------------------------------------------------------- services

func fire(from: Vector3, dir: Vector3, bullet: String, team: int, shooter: Node) -> void:
	var kd: Dictionary = BulletsScr.KINDS.get(bullet, BulletsScr.KINDS["enemy"])
	var vel := dir
	if dir.length() <= 1.5:
		vel = dir.normalized() * float(kd["speed"])
	bullets.spawn(from, vel, bullet, team, shooter)
	if team == 1 and _enemy_shot_cd <= 0.0:
		_enemy_shot_cd = 0.06
		play_sfx("enemy_shot", from)


func explode(at: Vector3, radius: float, dmg: float, team: int, size: String = "m", by: Node = null) -> void:
	if fx != null:
		fx.explosion(at, radius)
	play_sfx("boom_" + size, at)
	shake({"s": 0.25, "m": 0.45, "l": 0.8}.get(size, 0.4))
	if size == "l":
		hitstop(0.08)
	if dmg <= 0.0:
		return   # a cosmetic boom (boss death pops, crash pops): hits no one
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if not is_instance_valid(n):
			continue
		var al = n.get("alive")
		if al != null and not bool(al):
			continue
		var tm = n.get("team")
		var tteam: int = int(tm) if tm != null else 1
		if team == 0 and not (tteam == 1 or tteam == -1):
			if not (brawl and n.is_in_group("bs_player") and n != by and not _same_hero(n, by)):
				continue
		if team == 1 and tteam != 0:
			continue
		var r: Rect2 = n.bs_box()
		var cp := Vector2(clampf(at.x, r.position.x, r.end.x), clampf(at.y, r.position.y, r.end.y))
		if cp.distance_to(Vector2(at.x, at.y)) <= radius:
			var hd := dmg * (brawl_dmg if brawl and n.is_in_group("bs_player") else 1.0)
			n.bs_hit(hd, at, "boom", by if is_instance_valid(by) else null)
			after_hit(n, true, by, "boom", dmg, at, false)


## PILLOW BRAWL: is `by` (a hero, or the ride a hero drives) the hero n itself?
func _same_hero(n: Node, by: Node) -> bool:
	if by == null or not is_instance_valid(by):
		return false
	if by == n:
		return true
	return n.get("in_vehicle") == by


func spawn_pickup(kind: String, at: Vector3) -> Node3D:
	var pk: Node3D = PickupScr.new()
	pk.setup(self, kind, true)
	var par: Node = mission if mission != null else world
	par.add_child(pk)
	pk.global_position = Vector3(at.x, at.y, 0)
	return pk


func add_style(pts: float) -> void:
	if brawl or state != "playing" or pts <= 0.0:
		return
	var prev_t := int(style_rank()["tier"])
	style_pts = clampf(style_pts + pts, 0.0, 100.0)
	style_bump = minf(1.0, style_bump + 0.55)
	var cur: Dictionary = style_rank()
	var new_t := int(cur["tier"])
	if new_t > prev_t and new_t >= 3:
		style_bump = 1.0
		var lead = lead_player()
		if lead != null:
			var lp: Vector3 = (lead as Node3D).global_position
			play_sfx("oneup" if new_t >= 5 else "pickup", lp)
			if fx != null:
				fx.ring(lp + Vector3(0, 1.0, 0), 0.4, 2.5, 0.30, (cur["col"] as Color).lightened(0.15))
				var rtxt := "SLOP KING!!" if new_t >= 5 else ("RANK %s!" % str(cur["code"]))
				fx.text(lp + Vector3(0, 2.6, 0), rtxt, cur["col"], 1.15)


func drop_style(amount: float = 24.0) -> void:
	if brawl:
		return
	style_pts = maxf(0.0, style_pts - amount)


func style_rank() -> Dictionary:
	if style_pts >= 84.0:
		return {"tier": 5, "code": "SSS", "label": "SLOP KING!", "mult": 3.0, "col": Color("ff58e8"), "frac": clampf((style_pts - 84.0) / 16.0, 0.0, 1.0)}
	elif style_pts >= 62.0:
		return {"tier": 4, "code": "S", "label": "SLOPPY!", "mult": 2.5, "col": Color("ff5c8a"), "frac": (style_pts - 62.0) / 22.0}
	elif style_pts >= 42.0:
		return {"tier": 3, "code": "A", "label": "AWESOME", "mult": 2.0, "col": Color("ffd23f"), "frac": (style_pts - 42.0) / 20.0}
	elif style_pts >= 25.0:
		return {"tier": 2, "code": "B", "label": "BOLD", "mult": 1.5, "col": Color("7dff4f"), "frac": (style_pts - 25.0) / 17.0}
	elif style_pts >= 12.0:
		return {"tier": 1, "code": "C", "label": "COOL", "mult": 1.2, "col": Color("5ce8ff"), "frac": (style_pts - 12.0) / 13.0}
	return {"tier": 0, "code": "", "label": "", "mult": 1.0, "col": Color.WHITE, "frac": 0.0}


func add_score(slot: int, pts: int, at = null) -> void:
	if not brawl and style_pts >= 12.0 and pts > 0:
		pts = int(round(float(pts) * float(style_rank()["mult"])))
	for p in players:
		if p.slot == slot:
			p.score += pts
	if at is Vector3:
		var col: Color = SLOT_COLORS[slot % 4]
		if hud != null and hud.has_method("pop_score"):
			hud.pop_score(at, pts, col)
		elif fx != null:
			fx.text(at, "+%d" % pts, col.lerp(Color.WHITE, 0.35), 0.8)
	if hud != null and hud.has_method("on_score"):
		hud.on_score(slot, pts)


func shake(amount: float) -> void:
	if cam != null:
		cam.shake(amount)


func hitstop(sec: float) -> void:
	if not hitstop_enabled or sec <= 0.0:
		return
	Engine.time_scale = 0.05
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + int(sec * 1000.0))


func living_players() -> Array:
	var out: Array = []
	for p in players:
		if is_instance_valid(p) and p.alive and not p.out and (p as Node).process_mode != Node.PROCESS_MODE_DISABLED:
			out.append(p)
	return out


func nearest_player(pos: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := INF
	for p in living_players():
		var d := (p as Node3D).global_position.distance_squared_to(pos)
		if d < bd:
			bd = d
			best = p
	return best


func lead_player(exclude: Node = null) -> Node3D:
	var best: Node3D = null
	for p in living_players():
		if p == exclude:
			continue
		if best == null or (p as Node3D).global_position.x > best.global_position.x:
			best = p
	return best


func medium_at(pos: Vector3) -> String:
	return mission.medium_at(pos) if mission != null else "air"


func screen_rect() -> Rect2:
	return cam.screen_rect() if cam != null else Rect2(-15, -4, 30, 17)


func play_sfx(id: String, pos = null) -> void:
	if sfx == null:
		return
	if pos is Vector3 and sfx.has_method("play_at"):
		sfx.play_at(id, pos)
	elif sfx.has_method("play"):
		sfx.play(id)


func say(text: String, who: String = "RADIO") -> void:
	if hud != null and hud.has_method("say"):
		hud.say(text, who)
	else:
		print("[BIOSLOP say] %s: %s" % [who, text])


func _live_foes() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		var al = e.get("alive")
		if al == null or bool(al):
			n += 1
	return n


func spawn_enemy(kind: String, at: Vector3, opts: Dictionary = {}) -> Node3D:
	if mission == null or _live_foes() >= MAX_FOES:
		return null
	var path := "res://scripts/bs_enemies.gd"
	if kind != "dummy" and ResourceLoader.exists(path):
		var E = load(path)
		if E != null:
			var e = E.spawn(kind, at, opts)
			if e is Node3D:
				if (e as Node).get_parent() == null:
					mission.add_child(e)
					(e as Node3D).global_position = at
				return e
	var o := {"hop": true, "shoot": 2.6}
	o.merge(opts, true)
	return Kit.dummy(mission, at.x, at.y, o)


func spawn_vehicle(kind: String, at: Vector3) -> Node3D:
	if mission == null:
		return null
	var path := "res://scripts/bs_vehicles.gd"
	if ResourceLoader.exists(path):
		var V = load(path)
		if V != null:
			var v = V.spawn(kind, at)
			if v is Node3D:
				if (v as Node).get_parent() == null:
					mission.add_child(v)
					(v as Node3D).global_position = at
				return v
	var l := Kit.label(mission, "RIDE: " + kind, at.x, at.y + 1.5, -0.5, Color("ffd23f"))
	return l


func spawn_captive(item: String, at: Vector3) -> Node3D:
	if mission == null:
		return null
	var path := "res://scripts/bs_captives.gd"
	if ResourceLoader.exists(path):
		var C = load(path)
		if C != null:
			var c = C.spawn(item, at)
			if c is Node3D:
				if (c as Node).get_parent() == null:
					mission.add_child(c)
					(c as Node3D).global_position = at
				return c
	return Kit.crate(mission, at.x, at.y, item if item != "" else "gem")


## Prewarm (runs as the last build step, behind the MISSION card): every ride kind gets
## built once in front of the camera (asleep) and freed a moment later, so its meshes and
## shaders are ready; every boss with prebuild() is built asleep and reused by spawn_boss.
var _prebuilt_bosses := {}
var _warm_scripts := {}        # path -> Script loaded by _prewarm (kept: a first load mid-level hitches)


func _warm_script(path: String) -> void:
	if path == "" or _warm_scripts.has(path) or not ResourceLoader.exists(path):
		return
	_warm_scripts[path] = load(path)

func _prewarm() -> void:
	if mission == null:
		return
	var evs: Array = []
	evs.append_array(mission.get("events") if mission.get("events") is Array else [])
	evs.append_array(mission.get("yev") if mission.get("yev") is Array else [])
	var rides := {}
	var bosses := {}
	# Scripts this mission loads on first use (a first load/compile is a 30-130 ms hitch
	# mid-level): load them now, under the mission card, and keep them for the session.
	var foes := {}
	var squads := false
	for k in (mission.get("prewarm") if mission.get("prewarm") is Array else []):
		if String(k).begins_with("res://"):
			_warm_script(String(k))
		else:
			foes[String(k)] = true
	for e in evs:
		if not (e is Dictionary):
			continue
		var ty := String(e.get("type", ""))
		if ty == "wave":
			for f in e.get("foes", []):
				if f is Dictionary:
					foes[String((f as Dictionary).get("kind", ""))] = true
					squads = squads or (f as Dictionary).has("squad")
		elif ty == "captive":
			_warm_script("res://scripts/bs_captives.gd")
		if ty == "vehicle" and String(e.get("kind", "")) != "":
			rides[String(e["kind"])] = true
		elif ty == "boss" and String(e.get("id", "")) != "":
			bosses[String(e["id"])] = e.get("arena", Rect2(float(e.get("x", 0.0)) - 30.0, 0.0, 30.0, 17.0))
	var epath := "res://scripts/bs_enemies.gd"
	if not foes.is_empty() and ResourceLoader.exists(epath):
		_warm_script(epath)
		var E = _warm_scripts.get(epath)
		var all: Dictionary = E._all() if E != null else {}
		for k in foes.keys():
			var spec = all.get(k, null)
			if spec is Dictionary:
				if (spec as Dictionary).has("script"):
					_warm_script(String(spec["script"]))
				squads = squads or String((spec as Dictionary).get("ai", "")) == "swoop"
		if squads:
			_warm_script("res://scripts/bs_foe_squad.gd")
	var vpath := "res://scripts/bs_vehicles.gd"
	if not rides.is_empty() and ResourceLoader.exists(vpath):
		var V = load(vpath)
		var at := cam.global_position - cam.global_transform.basis.z * 30.0 if cam != null else Vector3(0, -500, 0)
		for k in rides.keys():
			var v = V.spawn(String(k), Vector3(at.x, at.y, 0), mission)
			if v is Node3D:
				(v as Node).set_meta("bs_prewarm", true)
				(v as Node).process_mode = Node.PROCESS_MODE_DISABLED
				for g in (v as Node).get_groups():
					(v as Node).remove_from_group(g)
				(v as Node3D).global_position = at + Vector3(0, 0, -10.0)
				var vid := (v as Node).get_instance_id()
				get_tree().create_timer(0.25, true, false, true).timeout.connect(func():
					var obj := instance_from_id(vid)
					if obj != null and is_instance_valid(obj):
						(obj as Node).queue_free())
	for id in bosses.keys():
		var path := "res://scripts/bs_boss_%s.gd" % id
		if not ResourceLoader.exists(path) or _prebuilt_bosses.has(id):
			continue
		var scr = load(path)
		if scr == null or not (scr as Script).can_instantiate():
			continue
		var b = scr.new()
		if b.has_method("prebuild"):
			b.set_meta("bs_prewarm", true)
			b.prebuild(bosses[id], mission)
			_prebuilt_bosses[id] = b
		else:
			b.free()


## Returns the boss node, or null when the boss script doesn't exist (then a big
## dummy stands in and the arena unlocks when it pops).
func spawn_boss(id: String, arena: Rect2) -> Node:
	if mission == null:
		return null
	var path := "res://scripts/bs_boss_%s.gd" % id
	if id != "" and ResourceLoader.exists(path):
		var scr = load(path)
		var pre = _prebuilt_bosses.get(id, null)
		_prebuilt_bosses.erase(id)
		if pre != null and is_instance_valid(pre) and (pre as Node).is_inside_tree():
			pre.setup(arena)
			emit_hook("boss_start", {"boss": pre, "id": id, "idx": mission_idx})
			if announcer != null and announcer.has_method("say"):
				announcer.say("boss")
			if music != null and music.has_method("play"):
				music.play("true_boss" if id == "true" else "boss")
			return pre
		if scr != null and (scr as Script).can_instantiate():
			var b = scr.new()
			mission.add_child(b)
			if b.has_method("setup"):
				b.setup(arena)
			emit_hook("boss_start", {"boss": b, "id": id, "idx": mission_idx})
			if announcer != null and announcer.has_method("say"):
				announcer.say("boss")
			if music != null and music.has_method("play"):
				music.play("true_boss" if id == "true" else "boss")
			return b
	var bd = Kit.dummy(mission, arena.end.x - 6.0, mission.ground_y(arena.end.x - 6.0), {"big": true, "hp": 40.0, "shoot": 1.2, "score": 2000, "color": Color("ff7ad9")})
	emit_hook("boss_start", {"boss": bd, "id": id, "idx": mission_idx})
	return null


func apply_env(st: Dictionary) -> void:
	world_env.environment = Kit.make_env(st)
	sun.light_color = st["sun"]
	sun.light_energy = float(st["sun_energy"])
