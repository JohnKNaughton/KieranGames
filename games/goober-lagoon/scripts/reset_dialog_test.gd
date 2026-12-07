extends Node
## Pause menu > System > "Reset island" from INSIDE a cutscene dialog, through
## the real title screen and a real world reload (agent Q). The main scene runs
## as the tree's current scene, so Game.reset_island()'s reload swaps it and
## this driver (a sibling under the root) keeps going.
##
## Part 1: no leftovers (cutscene, lock, camera, pause) after the reset.
## Part 2: every story cutscene that shows a dialog. For each: reach the beat
## from a calm moment, open the menu at its dialog and Reset island; the save
## must roll back to before the beat (flags + objective + HUD arrow agree), and
## the beat must then run again to its end in the reloaded world.
## Run: godot --headless --audio-driver Dummy --path <project> res://scenes/reset_dialog_test.tscn

const Cine = preload("res://scripts/cine.gd")
const Story = preload("res://scripts/story.gd")
const SAVE := "user://reset_dialog_test_save.json"
const TARGETS_0 := "Shoot the 3 targets in the sea, north of the lighthouse (0/3)"
## keeps put these back to false when they're built (a load is never mid-fight)
const TRANSIENT := ["boss_active", "final_boss_active"]

var passes := 0
var fails := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()


func check(step: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS  ", step)
	else:
		fails += 1
		print("FAIL  ", step, ("   -- " + detail) if detail != "" else "")


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


## Game time (physics steps), never wall-clock: a busy machine runs fewer.
func _wait_for(cond: Callable, sec: float) -> bool:
	var f0 := Engine.get_physics_frames()
	while Engine.get_physics_frames() - f0 < int(sec * Engine.physics_ticks_per_second):
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


func _tap(action: String) -> void:
	Input.action_press(action)
	await frames(3)
	Input.action_release(action)
	await frames(4)


func _hud_ok() -> bool:
	return Game.hud != null and is_instance_valid(Game.hud)


func _cleanup_saves() -> void:
	var dir := SAVE.get_base_dir()
	var base := SAVE.get_file().get_basename()
	for f in DirAccess.get_files_at(dir):
		if f.begins_with(base):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(f)))


func W():
	return Game.main.world


func H():
	return Game.main.home


func tp(pos: Vector3) -> void:
	var p = Game.player
	if p.in_boat:
		Game.boat.occupied = false
		Game.boat.sail_up = false
		Game.boat.speed = 0.0
		p.exit_boat(pos)
	else:
		p.global_position = pos
	p.velocity = Vector3.ZERO
	Game.rig.snap()


## Calm long enough that the save's calm snapshot is this moment.
func _settle() -> bool:
	Game.player.invuln = 9999.0
	# (glass too: calm held for long already, a pickup a frame ago isn't in
	# the snapshot until its next 0.1 s refresh)
	return await _wait_for(func(): return not Game._mid_beat() and Game._calm_held >= Game.CALM_HOLD + 0.25 and str(Game._calm.get("objective", "?")) == Game.objective and int(Game._calm.get("glass", -1)) == Game.glass, 30.0)


func _menu_reset() -> bool:
	await _tap("menu")
	if not (Game.hud.menu_open and str(Game.hud.TABS[Game.hud.tab]) == "system"):
		return false
	for a in ["nav_down", "nav_down", "confirm"]:
		await _tap(a)
	if not (Game.hud.sys_confirm and Game.hud.sys_quit_kind == "reset"):
		return false
	await _tap("nav_up")    # "Yes, reset"
	await _tap("confirm")
	if not await _wait_for(func(): return Game.pending_continue, 20.0):
		return false
	var back: bool = await _wait_for(func(): return not Game.pending_continue and Game.started and _hud_ok() and not Game.hud._quitting_title and Game.player != null and is_instance_valid(Game.player), 120.0)
	await _wait_for(func(): return Game.hud.fade_rect.color.a < 0.05, 10.0)
	await frames(20)
	return back


## Flags compare by meaning: missing == false == "", 2 == 2.0 (a JSON load).
func _norm(v) -> String:
	if v == null or (v is bool and not v) or (v is String and v == ""):
		return "-"
	if v is int or v is float:
		return str(float(v))
	return str(v)


## Objective, flags and the HUD arrow tell the same story ("" = they do).
func _agree() -> String:
	var obj: String = Game.objective
	if obj == "":
		return ""
	var t: Vector3 = Game.hud.objective_target()
	if Game.flag("citadel_risen"):
		return "" if t == Game.hud.CITADEL_POS else "arrow %s is not the Citadel" % t
	if Game.flag("keeps_open"):
		var left: Array = Story.remaining()
		if not left.is_empty():
			var on_keep := false
			for k in left:
				var c: Vector3 = Game.cell_center(Story.CELLS[k].x, Story.CELLS[k].y)
				on_keep = on_keep or Vector2(c.x - t.x, c.z - t.z).length() < 1.0
			if not on_keep:
				return "arrow %s is not on a Keep still standing %s" % [t, left]
		if (obj.begins_with("Wind Sigils") or obj.begins_with("The Gloam Keeps")) and obj != Story.objective():
			return "objective '%s' but the Sigils say '%s'" % [obj, Story.objective()]
		for k in Story.KEEPS:
			var nm: String = str(Story.SHORT[k]).split(" ")[0]
			if Game.flag("sigil_" + k) and obj.contains(nm):
				return "objective '%s' names %s, already cleared" % [obj, nm]
		return ""
	return "" if t != Vector3.INF else "no arrow for '%s'" % obj


var _ans := 0   # the choice _advance() picks (trivia: set to the right answer)


func _advance() -> void:
	if Game.hud.choosing:
		Game.hud.chosen.emit(_ans)
	else:
		Game.hud.advanced.emit()


## Answer dialogs until cond() holds (frame by frame, so the dialog that
## makes it true is left waiting on screen).
func _talk_until(cond: Callable, sec: float) -> bool:
	var f0 := Engine.get_physics_frames()
	var n := 0
	while Engine.get_physics_frames() - f0 < int(sec * Engine.physics_ticks_per_second):
		await get_tree().process_frame
		if cond.call():
			return true
		if Game.hud.dialog_active:
			n += 1
			if n % 3 == 0:
				_advance()
	return cond.call()


## Run a beat to its end, answering every dialog. Also measures the unlocked
## gaps inside it: a calm stretch that ends in more cutscene before the end.
var _gap := 0.0


func _drive(done: Callable, sec: float) -> bool:
	_gap = 0.0
	var calm_t := 0.0
	var f0 := Engine.get_physics_frames()
	var n := 0
	var calm_frames := 0
	while Engine.get_physics_frames() - f0 < int(sec * Engine.physics_ticks_per_second):
		var t0 := Engine.get_physics_frames()
		await get_tree().process_frame
		var dt := float(Engine.get_physics_frames() - t0) / Engine.physics_ticks_per_second
		var mid: bool = Game._mid_beat()
		if mid:
			if calm_t > 0.0:
				_gap = maxf(_gap, calm_t)
			calm_t = 0.0
			calm_frames = 0
		else:
			calm_t += dt
			calm_frames += 1
		if done.call() and not mid and calm_frames >= 4:
			return true
		if Game.hud.dialog_active:
			n += 1
			if n % 3 == 0:
				_advance()
	return false


## One beat: pre (calm setup) -> go (start it) -> at (its dialog on screen)
## -> Reset island from the menu -> rolled back? -> pre2 + go again -> done.
func _beat(name: String, pre: Callable, go: Callable, at: Callable, done: Callable, obj_after: Callable, pre2: Callable = Callable(), refires: bool = false) -> void:
	print("---- beat: ", name)
	if pre.is_valid():
		await pre.call()
	var calm: bool = await _settle()
	var flags0: Dictionary = Game.flags.duplicate(true)
	var obj0: String = Game.objective
	go.call()
	var there: bool = await _talk_until(func(): return Game.hud.dialog_active and at.call(), 90.0)
	await frames(8)
	check(name + ": its dialog is up (from a calm moment)", calm and there and Game.hud.dialog_active, "calm %s there %s" % [calm, there])
	if not (there and Game.hud.dialog_active):
		return
	var keys: Array = []
	for k in flags0.keys() + Game.flags.keys():
		if not k in keys and not k in TRANSIENT and _norm(flags0.get(k)) != _norm(Game.flags.get(k)):
			keys.append(k)
	var mid_obj: String = Game.objective
	var reset: bool = await _menu_reset()
	check(name + ": Reset island from its dialog reloads", reset)
	if not reset:
		return
	var h = Game.hud
	if refires:
		# she wakes up still inside its trigger: the beat starts over by itself
		check(name + ": it starts over by itself after the reset", Cine.active() and h.dialog_active and not get_tree().paused and not h.menu_open)
	else:
		check(name + ": reset leaves no cutscene, lock, dialog or pause", not Cine.active() and Game.lock_count == 0 and Game.can_act() and not h.dialog_active and not h.menu_open and not get_tree().paused and is_equal_approx(Engine.time_scale, 1.0) and Game.rig.cam.current,
			"cine %s lock %d dialog %s paused %s" % [Cine.active(), Game.lock_count, h.dialog_active, get_tree().paused])
	var wrong: Array = []
	for k in keys:
		if _norm(Game.flags.get(k)) != _norm(flags0.get(k)):
			wrong.append("%s=%s (was %s)" % [k, _norm(Game.flags.get(k)), _norm(flags0.get(k))])
	check(name + ": rolled back to before the beat (flags %s)" % [keys], wrong.is_empty(), ", ".join(wrong))
	check(name + ": objective rolled back too", Game.objective == obj0, "'%s' (mid-beat '%s', before '%s')" % [Game.objective, mid_obj, obj0])
	var a := _agree()
	check(name + ": objective, flags and arrow agree after the reset", a == "", a)
	# --- the story carries on: the beat runs again, to its end
	Game.player.invuln = 9999.0
	if pre2.is_valid():
		await pre2.call()
	go.call()
	var ok: bool = await _drive(done, 400.0)
	check(name + ": runs again after the reset, to its end", ok, "lock %d dialog %s cine %s obj '%s'" % [Game.lock_count, Game.hud.dialog_active, Cine.active(), Game.objective])
	var want: String = obj_after.call()
	check(name + ": objective after it is right", want == "" or Game.objective == want, "'%s' want '%s'" % [Game.objective, want])
	a = _agree()
	check(name + ": objective, flags and arrow agree after it", a == "", a)
	print("      longest unlocked gap inside it: %.2f s" % _gap)
	check(name + ": no unlocked gap inside it long enough to save mid-beat", _gap < Game.CALM_HOLD, "gap %.2f s" % _gap)


func _run() -> void:
	get_tree().create_timer(4000.0, true, false, true).timeout.connect(func():
		print("==== RESET DIALOG TEST TIMEOUT ====")
		_cleanup_saves()
		get_tree().quit(2))
	Game.SAVE_PATH = SAVE
	_cleanup_saves()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await frames(2)
	get_tree().current_scene = main
	# --- the real title screen -> "Start new adventure"
	var at_title: bool = await _wait_for(func(): return _hud_ok() and Game.hud.title_open and not Game.hud._starting and Game.main != null, 240.0)
	check("title screen up", at_title)
	Game.hud._start_new_game()
	var started: bool = await _wait_for(func(): return Game.started and not Game.hud.title_open and Game.can_act(), 120.0)
	check("new adventure started", started)
	await _wait_for(func(): return Game.hud.fade_rect.color.a < 0.05, 10.0)
	check("a calm moment is on record", await _settle())
	var obj0: String = Game.objective
	# --- a cutscene with a dialog (the first Wind Sigil's item-get scene)
	Story.keep_cleared("thornwood")
	var in_dialog: bool = await _wait_for(func(): return Game.hud.dialog_active and Cine.active(), 20.0)
	check("sigil cutscene dialog up", in_dialog)
	await frames(10)
	var line0: String = Game.hud.text_label.text
	# --- Options over the dialog, then Resume: the dialog is untouched
	await _tap("menu")
	check("menu opens over the cutscene dialog (System tab)", Game.hud.menu_open and str(Game.hud.TABS[Game.hud.tab]) == "system")
	await _tap("confirm")   # Resume
	check("Resume: the same dialog line waits", not Game.hud.menu_open and Game.hud.dialog_active and Game.hud.text_label.text == line0 and Cine.active())
	# --- a controller unplugged mid-dialog pauses (System tab), Resume carries on
	var pad0: bool = Game.using_pad
	var paused0: bool = get_tree().paused
	Game.using_pad = true
	Game.hud.on_pad_lost()
	Game.using_pad = pad0
	await frames(3)
	check("pad lost mid-dialog: paused on the System tab over the dialog", Game.hud.menu_open and Game.hud._menu_over_dialog and get_tree().paused and str(Game.hud.TABS[Game.hud.tab]) == "system")
	await _tap("confirm")   # Resume
	check("pad lost: Resume hands back the same dialog line", not Game.hud.menu_open and Game.hud.dialog_active and Game.hud.text_label.text == line0 and Cine.active())
	check("pad lost: unpaused again after Resume (the dialog runs on)", get_tree().paused == paused0 and not Game.hud._menu_over_dialog)
	# --- Options again -> Reset island -> Yes, reset
	await _tap("menu")
	for a in ["nav_down", "nav_down", "confirm"]:
		await _tap(a)
	check("System > Reset island asks first", Game.hud.sys_confirm and Game.hud.sys_quit_kind == "reset")
	await _tap("nav_up")    # "Yes, reset"
	await _tap("confirm")
	var reloading: bool = await _wait_for(func(): return Game.pending_continue, 20.0)
	check("Reset island reloads the world", reloading)
	var back: bool = await _wait_for(func(): return not Game.pending_continue and Game.started and _hud_ok() and not Game.hud._quitting_title and Game.player != null and is_instance_valid(Game.player), 120.0)
	check("the reloaded world is up", back)
	await _wait_for(func(): return Game.hud.fade_rect.color.a < 0.05, 10.0)
	await frames(30)
	# --- no leftovers
	var h = Game.hud
	check("reset: no cutscene left running (no skip ring, no camera moves)", not Cine.active())
	check("reset: Wren can act (no lock left)", Game.lock_count == 0 and Game.can_act(), "lock %d" % Game.lock_count)
	check("reset: not paused, normal speed", not get_tree().paused and is_equal_approx(Engine.time_scale, 1.0))
	check("reset: no dialog or menu left open", not h.dialog_active and not h.menu_open and not h.map_open and not h.title_open)
	check("reset: gameplay camera is live", Game.rig != null and Game.rig.cam.current and str(Game.player.state) != "cutscene")
	check("reset: rolled back to before the half-done beat (no Sigil, same objective)", not Game.flag("sigil_thornwood") and Game.objective == obj0, "sigil %s obj '%s'" % [Game.flag("sigil_thornwood"), Game.objective])
	# a new cutscene in the new world locks, releases and hands the camera back
	var lc0: int = Game.lock_count
	Cine.begin()
	var at: Vector3 = Game.player.global_position
	Cine.shot(at + Vector3(0, 3, 6), at)
	await frames(3)
	var locked: bool = Game.lock_count == lc0 + 1 and Game.rig.cine_cam.current
	Cine.end()
	await frames(3)
	check("reset: the next cutscene locks, releases and returns the camera", locked and Game.lock_count == lc0 and Game.rig.cam.current and not Cine.active(),
		"locked %s lock %d cam %s active %s" % [locked, Game.lock_count, Game.rig.cam.current, Cine.active()])
	if not "--part1" in OS.get_cmdline_user_args():
		await _story_beats()
	if not "--part1" in OS.get_cmdline_user_args() or "--earned" in OS.get_cmdline_user_args():
		await _earned_checks()
	_cleanup_saves()
	print("")
	print("==== RESET DIALOG TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


# ------------------------------------------------------------------ part 2

func _flags(fs: Array) -> void:
	for f in fs:
		Game.set_flag(f)


func _story_beats() -> void:
	var only: String = ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--from="):
			only = a.trim_prefix("--from=")
	# --- Gullhaven: the abduction (3rd target) and the sail-away version
	if only == "":
		await _beat("abduction", func() -> void:
			for it in ["telescope", "sword", "bow"]:
				Game.give_item(it, false)
			_flags(["got_telescope", "dummies_done", "talked_gus", "crates_clear"])
			Game.set_objective(TARGETS_0)
			tp(H().to_global(Vector3(6, 11.9, -38))),
			func() -> void:
				H().targets_hit = 2
				H()._on_target(),
			func(): return Cine.active(),
			func(): return Game.flag("rook_taken") and not H().abducting,
			func(): return "" if Game.player.in_boat else "Run to the boat at the east dock!",
			func() -> void: tp(H().to_global(Vector3(6, 11.9, -38))))
		await _beat("sail-away abduction", func() -> void:
			Game.flags.erase("rook_taken")
			Game.set_objective(TARGETS_0)
			Game.boat.unlocked = true
			Game.boat.global_position = H().boat_point()
			if not Game.player.in_boat:
				Game.boat.board(),
			func() -> void: H()._sail_away_cutscene(),
			func(): return Cine.active(),
			func(): return Game.flag("rook_taken") and not H().abducting,
			func(): return Game.fmt("Sail to Windmere, the island at the center of the sea  ({map} chart)"),
			func() -> void:
				if not Game.player.in_boat:
					Game.boat.global_position = H().boat_point()
					Game.boat.board()
					await frames(3))
	# --- the Keeps (Windmere done: the Keeps are open)
	for it in ["telescope", "sword", "bow"]:
		Game.give_item(it, false)
	_flags(["got_telescope", "dummies_done", "talked_gus", "crates_clear", "rook_taken", "ck_2_2", "keeps_open"])
	Game.boat.unlocked = true
	Game.visited[Vector2i(2, 2)] = true
	Game.set_objective(Story.objective())
	if only in ["", "keeps"]:
		await _keep_beats("thornwood", "tw", "Explore Thornwood Keep and find Rook", "Go through the door behind Petunia and look for Rook", ["tw_open"])
		await _keep_beats("galecrag", "gk", "Explore Galecrag Keep and find Rook", "Grab the Gem Container, then ride the updraft out of Galecrag Keep", ["gk_open"])
	if only in ["", "keeps", "orrery"]:
		await _orrery_beats()
		await _beat("north front reveal", Callable(),
			func() -> void: W().north_front.reveal(),
			func(): return Cine.active(),
			func(): return Game.flag("north_front_open") and not W().north_front.reveal_busy,
			func(): return "")
	if only in ["orrery", "citadel"]:
		_flags(["sigil_thornwood", "sigil_galecrag", "tw_done", "galecrag_done", "tw_boss", "gk_boss", "squall_joined"])
		Game.set_objective(Story.objective())
	await _keep_beats("embermaw", "em", "Explore Embermaw Keep", "Read the scratches on the Cauldron wall", ["em_open"])
	await _citadel_beats()


## A Keep: the way in, the boss's intro and outro, the way out (victory +
## Wind Sigil; the third one raises the Citadel).
func _keep_beats(id: String, pf: String, obj_in: String, obj_boss: String, open_flags: Array) -> void:
	var K := func(): return W().get(id)
	var outside := func() -> void:
		_flags(open_flags)
		tp(K.call().outside_point() + Vector3(0, 0.3, 0))
		await frames(3)
	var beaten_flag: String = {"tw": "tw_boss", "gk": "gk_boss", "em": "em_boss"}[pf]
	var done_flag: String = {"tw": "tw_done", "gk": "galecrag_done", "em": "em_done"}[pf]
	var beaten_fn: String = "on_chick_beaten" if pf == "gk" else "on_boss_beaten"
	await _beat(id + ": into the Keep", outside,
		func() -> void: K.call().warp(true),
		func(): return Cine.active(),
		func(): return Game.flag(pf + "_entered"),
		func(): return obj_in, outside)
	var inside := func() -> void:
		if Game.player.in_boat or Game.player.global_position.distance_to(K.call().outside_point()) < 30.0:
			await outside.call()
			K.call().warp(true)
			await _drive(func(): return true, 30.0)
	await _beat(id + ": boss intro", inside,
		func() -> void: K.call().start_boss(),
		func(): return Cine.active(),
		func(): return K.call().boss_started,
		func(): return "", inside)
	# the outro: at its last dialog (Galecrag's is Squall's talk, after the cage opens)
	var last := func(): return Game.flag(beaten_flag) and (pf != "gk" or not Cine.active())
	await _beat(id + ": boss beaten", inside,
		func() -> void: K.call().call(beaten_fn),
		last,
		func(): return Game.flag(beaten_flag) and (pf != "gk" or Game.flag("squall_joined")),
		func(): return obj_boss, inside)
	# out: victory, then the Wind Sigil (reset at the Sigil's own dialog)
	var n: int = Story.sigils() + 1
	await _beat(id + ": victory + Wind Sigil %d" % n, inside,
		func() -> void: K.call().warp(false),
		func(): return Game.flag("sigil_" + id) and (n < 3 or Game.flag("citadel_risen")),
		func(): return Game.flag(done_flag) and Game.flag("sigil_" + id) and (n < 3 or Game.flag("citadel_risen")),
		func(): return Story.objective(), inside)


func _orrery_beats() -> void:
	var O := func(): return W().get_node("Orrery")
	var story_obj: String = Game.objective
	var outside := func() -> void:
		tp(O.call().outside_point() + Vector3(0, 0.3, 0))
		await frames(3)
	await _beat("Orrery: in", outside,
		func() -> void: O.call().warp(true),
		func(): return Cine.active(),
		func(): return Game.flag("or_entered"),
		func(): return "Explore the Moonwell Orrery", outside)
	var inside := func() -> void:
		if Game.player.in_boat or Game.player.global_position.distance_to(O.call().outside_point()) < 30.0:
			await outside.call()
			O.call().warp(true)
			await _drive(func(): return true, 30.0)
	# the two fights start when Wren steps into their rooms (and reset if she
	# leaves): walk in from just outside, or be in the fight already
	var near_room := func(z: float) -> void:
		await inside.call()
		tp(O.call().to_global(Vector3(0, 0.5, z + 18.0)))
		await frames(3)
	var in_fight := func(z: float, started: String) -> void:
		await near_room.call(z)
		tp(O.call().to_global(Vector3(0, 0.5, z + 5.0)))
		await _drive(func(): return O.call().get(started), 60.0)
	var MZ: float = O.call().MINI_Z
	var BZ: float = O.call().BOSS_Z
	await _beat("Orrery: Sir Puffington intro", near_room.bind(MZ),
		func() -> void: tp(O.call().to_global(Vector3(0, 0.5, MZ + 5.0))),
		func(): return Cine.active(),
		func(): return O.call().mini_started,
		func(): return "", near_room.bind(MZ))
	await _beat("Orrery: Sir Puffington beaten", in_fight.bind(MZ, "mini_started"),
		func() -> void: O.call().on_mini_beaten(),
		func(): return Cine.active(),
		func(): return Game.flag("or_mini"),
		func(): return "Moonwell Orrery: open the chest Sir Puffington was guarding", in_fight.bind(MZ, "mini_started"))
	await _beat("Orrery: Professor Octavo intro", near_room.bind(BZ),
		func() -> void: tp(O.call().to_global(Vector3(0, 0.5, BZ + 5.0))),
		func(): return Cine.active(),
		func(): return O.call().boss_started,
		func(): return "", near_room.bind(BZ))
	await _beat("Orrery: Professor Octavo beaten", in_fight.bind(BZ, "boss_started"),
		func() -> void: O.call().on_boss_beaten(),
		func(): return Cine.active(),
		func(): return Game.flag("or_boss"),
		func(): return "Moonwell Orrery: read the Star-Keepers' Log, then ride the spout back up", in_fight.bind(BZ, "boss_started"))
	await _beat("Orrery: out (the whirlpool calms)", inside,
		func() -> void: O.call().warp(false),
		func(): return Game.flag("or_done"),
		func(): return Game.flag("or_done"),
		func(): return story_obj, inside)


func _citadel_beats() -> void:
	var C := func(): return W().get_node("Citadel")
	for it in ["bow", "sword", "grapple", "bombs"]:
		Game.give_item(it, false)
	Game.boat.unlocked = true
	var at_sea := func() -> void:
		var c: Vector3 = C.call().CENTER + Vector3(-180, 0, -180)   # out of the rising range (170 m)
		if not Game.player.in_boat:
			tp(c)
			Game.boat.global_position = c
			Game.boat.board()
		else:
			Game.boat.global_position = c
		await frames(3)
	await _beat("Citadel rises", at_sea,
		func() -> void: Game.boat.global_position = C.call().CENTER + Vector3(-100, 0, -100),   # sail in: it rises by itself
		func(): return Cine.active(),
		func(): return Game.flag("citadel_up"),
		func(): return "Storm the Gloam Citadel and bring Rook home!", at_sea, true)
	var gate := func() -> void:
		Game.set_flag("cit_gate")
		tp(C.call().gate_point())
		await frames(4)
	var arena := func() -> void:
		await gate.call()
		tp(C.call().arena_point())   # stepping into the arena wakes the Gloam
		await frames(4)
	await _beat("the Gloam: intro", gate,
		func() -> void: tp(C.call().arena_point()),
		func(): return Cine.active(),
		func(): return C.call().boss != null and C.call().boss.phase == 1,
		func(): return "Defeat the Gloam!", gate)
	var fight := func() -> void:
		await arena.call()
		if C.call().boss.phase == 0:
			C.call().start_boss()
			await _drive(func(): return C.call().boss.phase == 1, 60.0)
	await _beat("the Gloam: phase 2", fight,
		func() -> void: C.call().on_phase(2),
		func(): return Cine.active(),
		func(): return Game.flag("cit_boss1"),
		func(): return "", fight)
	await _beat("the Gloam: beaten", fight,
		func() -> void: C.call().on_boss_beaten(),
		func(): return Cine.active(),
		func(): return Game.flag("gloam_beaten"),
		func(): return "", fight)
	var beaten := func() -> void:
		if not Game.flag("gloam_beaten"):
			await fight.call()
			C.call().on_boss_beaten()
			await _drive(func(): return Game.flag("gloam_beaten"), 60.0)
		tp(C.call().arena_point())
		await frames(3)
	await _beat("Rook freed + the ending", beaten,
		func() -> void: C.call().free_rook(),
		func(): return H().has_node("Homecoming"),
		func(): return Game.flag("ending_done"),
		func(): return "Thanks for playing! The sea is yours. (Rook is waiting at the lighthouse.)", beaten)


# ------------------------------------------------------------------ part 3
## What the player earned survives: the free-play autosave still runs, a
## prize won just before Menu > Save is kept, Save/Quit partway through a long
## locked activity keeps everything earned before it, and house decorating
## (which holds the lock for the whole session) keeps every placement.

func _saved() -> Dictionary:
	return Game._read_save()


func _menu_save() -> void:
	# Menu > (tab back to) System > Save game, as fast as the buttons allow
	await _tap("menu")
	if not Game.hud._menu_over_dialog:
		await _tap("tab_prev")
	await _tap("nav_down")
	await _tap("confirm")
	if Game.hud.menu_open:
		await _tap("cancel")


func _earned_checks() -> void:
	print("---- part 3: what the player earned survives")
	Game.player.invuln = 9999.0
	if Game.player.in_boat:
		tp(H().spawn_point())
	# --- the free-play autosave still runs on its own (no menu)
	await _settle()
	var g0: int = Game.glass
	Game.add_glass(7)
	Game.request_save()
	var auto: bool = await _wait_for(func(): return int(_saved().get("glass", -1)) == g0 + 7, 8.0)
	check("autosave: free play is saved on its own within a few seconds", auto, "file %s, live %d" % [_saved().get("glass"), Game.glass])
	# --- right after a locked moment ends (a prize paid as it unlocks), the
	# autosave waits for calm instead of writing the older moment and moving on
	await _settle()
	g0 = Game.glass
	Game.lock()
	Game.add_glass(5)
	Game.request_save()
	await frames(10)
	Game.unlock()
	auto = await _wait_for(func(): return int(_saved().get("glass", -1)) == g0 + 5, 8.0)
	check("autosave: a prize paid as a lock ends is saved (not skipped)", auto, "file %s, live %d" % [_saved().get("glass"), Game.glass])
	# --- won, then straight to Menu > Save game: the prize is in the save
	await _settle()
	g0 = Game.glass
	Game.lock()
	Game.add_glass(25)
	await frames(10)
	Game.unlock()
	await _menu_save()
	check("menu: Save game right after a prize keeps it", int(_saved().get("glass", -1)) == g0 + 25, "file %s, live %d" % [_saved().get("glass"), Game.glass])
	# --- a long locked activity (the trivia match): Save partway through keeps
	# what was earned before it, and the finished match keeps its prize
	var vi = W().veggie_isle if "veggie_isle" in W() else null
	var tv = vi.trivia if vi != null and "trivia" in vi else null
	check("trivia show found", tv != null)
	if tv != null:
		tp(tv.host.global_position + Vector3(0, 0.3, 1.2))
		await frames(3)
		Game.add_glass(3)
		await _settle()
		var before: int = Game.glass
		var wins0: int = int(Game.flags.get("trivia_wins", 0))
		tv.ai_buzz_override = 0.0
		tv.on_question = func(i: int) -> void: _ans = i
		_ans = 0
		tv.host.interact()
		var q: bool = await _talk_until(func(): return tv.wren_playing and Game.hud.dialog_active and Game.hud.choosing and str(tv.board_q.text).begins_with("Q"), 60.0)
		check("trivia: a question is up mid-match (lock held)", q and Game.lock_count > 0)
		await _menu_save()   # over the question dialog: System opens straight away
		await frames(5)
		var d := _saved()
		check("trivia: Save partway keeps what was earned before the match", int(d.get("glass", -1)) == before, "file %s, before %d" % [d.get("glass"), before])
		check("trivia: ...and no half-played match", int((d.get("flags", {}) as Dictionary).get("trivia_wins", 0)) == wins0)
		check("trivia: the match carries on after the menu", tv.wren_playing and Game.hud.dialog_active)
		var done: bool = await _drive(func(): return not tv.wren_playing, 120.0)
		var won: bool = int(Game.flags.get("trivia_wins", 0)) == wins0 + 1
		await _menu_save()
		d = _saved()
		check("trivia: the won match and its prize are in a save made right after", done and won and int((d.get("flags", {}) as Dictionary).get("trivia_wins", 0)) == wins0 + 1 and int(d.get("glass", -1)) == Game.glass,
			"done %s won %s file glass %s live %d" % [done, won, d.get("glass"), Game.glass])
		tv.on_question = Callable()
		tv.ai_buzz_override = -1.0
		_ans = 0
	# --- house decorating holds the lock the whole time: each placement counts
	var hs = H().get_node_or_null("WrenHouse")
	check("Wren's house found", hs != null)
	if hs != null:
		if hs.storage().is_empty():
			Game.set_flag("sigil_galecrag")   # (a short run: earn a trophy to place)
		await _settle()
		hs.decorate(true)
		await frames(5)
		var item: String = ""
		for it in hs.storage():
			item = str(it)
			break
		var spot := Vector2i(-1, -1)
		if item != "":
			for gz in hs.GD:
				for gx in hs.GW:
					if spot.x < 0 and hs.fits(item, gx, gz, 0):
						spot = Vector2i(gx, gz)
		var placed: bool = item != "" and spot.x >= 0 and hs.place(item, spot.x, spot.y, 0)
		await frames(5)
		check("decorating: a piece placed (lock held: %d)" % Game.lock_count, placed and hs.decorating and Game.lock_count > 0, "item '%s' spot %s" % [item, spot])
		Game.save_game()   # what closing the window does
		var lay: Array = (_saved().get("flags", {}) as Dictionary).get("decor_layout", [])
		var kept := false
		for pl in lay:
			kept = kept or (str(pl[0]) == item and int(pl[1]) == spot.x and int(pl[2]) == spot.y)
		check("decorating: a save mid-session keeps the placement", kept, str(lay))
		hs.decorate(false)
		await frames(5)
		check("decorating: done, lock released", not hs.decorating and Game.lock_count == 0)
