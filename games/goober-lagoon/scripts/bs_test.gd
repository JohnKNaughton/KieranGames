extends Node
## BIOSLOP test harness (CORE). Scene: res://scenes/bs_test.tscn
## Run (headless, muted, fast):
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path <proj> res://scenes/bs_test.tscn
##   ... -- --steps=core,foes         only bs_steps_core.gd and bs_steps_foes.gd
##   (screenshots need pixels: drop --headless)
##   ... -- --bsshot=<dir> [--only=<prefix>]
## Loads every res://scripts/bs_steps_*.gd (core first, then alphabetical) and calls
## `static func run(t) -> void` (may await). A step file that errors or hangs is
## reported as one failure after its time budget, then the next file runs.
## `t` API:
##   t.main                          the bs_main instance (scenes/bioslop.tscn)
##   t.ok(cond, label)
##   await t.wait_phys(n)
##   await t.wait_until(callable, max_steps = 600) -> bool
##   t.press(slot, key, frames = 2)  keys: fire jump bomb act pause ok back lock left right up down
##   t.hold(slot, key, on)           hold / release
##   await t.start(n_players = 1, difficulty = "easy", mission_idx = 0)
##                                   fresh run with virtual pads (devices 100 + slot);
##                                   waits until the mission is playing; hitstop off, god off
##   t.player(slot) -> bs_player
##   t.put(slot, pos: Vector3)       teleport a player (velocity zeroed)
##   await t.shot(name)              saves <bsshot dir>/<name>.png when --bsshot is set and
##                                   name starts with --only (no-op otherwise)
##   t.shooting -> bool              true when --bsshot is set
##   t.suite -> String               current step file id ("core", "foes", ...)

const BsInput = preload("res://scripts/bs_input.gd")

var main: Node
var passes := 0
var fails := 0
var shooting := false
var shot_dir := ""
var only := ""
var suite := ""
var _filter: Array = []
var _done := false
var _fail_list: Array = []
var _log: ErrLog


## Counts script errors so a step file that crashes mid-way is reported as a failure.
class ErrLog extends Logger:
	var errors := 0
	var last := ""
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			errors += 1
			last = "%s:%d %s" % [file.get_file(), line, rationale if rationale != "" else code]
	func _log_message(message: String, error: bool) -> void:
		pass


func _ready() -> void:
	add_to_group("bs_test")
	_log = ErrLog.new()
	OS.add_logger(_log)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--steps="):
			for s in a.substr(8).split(",", false):
				_filter.append(s.strip_edges())
		elif a.begins_with("--bsshot="):
			shot_dir = a.substr(9)
			shooting = true
		elif a.begins_with("--only="):
			only = a.substr(7)
	var scn: PackedScene = load("res://scenes/bioslop.tscn")
	main = scn.instantiate()
	main.set_meta("bs_test", true)
	add_child(main)
	_run.call_deferred()


func _run() -> void:
	# last-resort cap (real seconds); each step file also has its own hang budget below
	var t_start := Time.get_ticks_msec()
	get_tree().create_timer(3600.0, true, false, true).timeout.connect(func():
		print("==== BIOSLOP TEST TIMEOUT ==== pass %d fail %d (%.0f s)" % [passes, fails, (Time.get_ticks_msec() - t_start) / 1000.0])
		get_tree().quit(2))
	await wait_phys(3)
	var files: Array = []
	var d := DirAccess.open("res://scripts")
	if d != null:
		for f in d.get_files():
			var fn := String(f).trim_suffix(".remap")
			if fn.begins_with("bs_steps_") and fn.ends_with(".gd"):
				var id := fn.trim_prefix("bs_steps_").trim_suffix(".gd")
				if not files.has(id):
					files.append(id)
	files.sort()
	if files.has("core"):
		files.erase("core")
		files.push_front("core")
	for id in files:
		if not _filter.is_empty() and not _filter.has(id):
			continue
		suite = id
		print("---- bs_steps_%s" % id)
		var scr = load("res://scripts/bs_steps_%s.gd" % id)
		if scr == null or not (scr as Script).can_instantiate():
			ok(false, "%s: step file loads" % id)
			continue
		_done = false
		var s0 := Time.get_ticks_msec()
		var e0 := _log.errors
		_wrap(scr)
		var fin := await wait_until(func(): return _done, 60 * 60 * 6)
		if not fin:
			ok(false, "%s: step file finished (hung)" % id)
		if _log.errors > e0:
			ok(false, "%s: %d script error(s), last: %s" % [id, _log.errors - e0, _log.last])
		print("---- bs_steps_%s took %.0f s" % [id, (Time.get_ticks_msec() - s0) / 1000.0])
		_reset_between()
	print("")
	if not _fail_list.is_empty():
		print("FAILED:")
		for f in _fail_list:
			print("  - " + String(f))
	print("==== BIOSLOP TEST DONE ==== pass %d fail %d (%.0f s)" % [passes, fails, (Time.get_ticks_msec() - t_start) / 1000.0])
	get_tree().quit(1 if fails > 0 else 0)


func _wrap(scr) -> void:
	await scr.run(self)
	_done = true


func _reset_between() -> void:
	BsInput.clear_fake()
	Engine.time_scale = 1.0
	if main != null:
		main.paused = false
		main.god = false


# ---------------------------------------------------------------- API

func ok(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  ok   " + label)
	else:
		fails += 1
		_fail_list.append("[%s] %s" % [suite, label])
		print("  FAIL " + label)


func wait_phys(n: int = 1) -> void:
	for i in maxi(1, n):
		await get_tree().physics_frame


func wait_until(c: Callable, max_steps: int = 600) -> bool:
	for i in max_steps:
		if c.call():
			return true
		await get_tree().physics_frame
	return bool(c.call())


func player(slot: int) -> Node:
	for p in main.players:
		if p.slot == slot:
			return p
	return null


func _dev(slot: int) -> int:
	var p := player(slot)
	return int(p.device) if p != null else 100 + slot


func press(slot: int, key: String, frames: int = 2) -> void:
	BsInput.press(_dev(slot), key, frames)


func hold(slot: int, key: String, on: bool) -> void:
	BsInput.hold(_dev(slot), key, on)


func put(slot: int, pos: Vector3) -> void:
	var p := player(slot)
	if p == null:
		return
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.plat = null


func start(n_players: int = 1, difficulty: String = "easy", mission_idx: int = 0) -> void:
	BsInput.clear_fake()
	Engine.time_scale = 1.0
	var party: Array = []
	for i in n_players:
		party.append({"slot": i, "device": 100 + i, "hero": "", "color": main.SLOT_COLORS[i]})
	main.start_run(party, difficulty, mission_idx)
	main.hitstop_enabled = false
	main.god = false
	await wait_until(func(): return main.state == "playing", 1200)
	await wait_phys(2)


func shot(name: String) -> void:
	if not shooting:
		return
	if only != "" and not name.begins_with(only):
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var path := shot_dir.path_join(name + ".png")
	img.save_png(path)
	print("  shot " + path)
