extends Node
## SHELL: driven round trip Goober title -> BIOSLOP -> back to the Goober title.
## Run: godot --headless --audio-driver Dummy --path <proj> res://scenes/bs_roundtrip_test.tscn
## Prints "==== BS ROUNDTRIP DONE ==== pass N fail M". Grep the log for SCRIPT ERROR too
## (autoloads touching the freed Goober hud/player while bioslop.tscn runs would print one).

var driver := false
var passes := 0
var fails := 0


func _ready() -> void:
	if driver:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_run.call_deferred()
		return
	# the scene root is freed by the first scene change: hand over to a driver on the root
	var d = (get_script() as GDScript).new()
	d.driver = true
	d.name = "BsRoundTrip"
	get_tree().root.add_child.call_deferred(d)


func ok(c: bool, label: String) -> void:
	if c:
		passes += 1
		print("  ok   " + label)
	else:
		fails += 1
		print("  FAIL " + label)


func _until(cb: Callable, max_steps: int) -> bool:
	for i in max_steps:
		if cb.call():
			return true
		await get_tree().physics_frame
	return bool(cb.call())


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _goober_title_up() -> bool:
	var h = Game.hud
	return is_instance_valid(h) and h.is_inside_tree() and str(h.get("title_state")) == "main" and bool(h.get("title_open"))


func _goober_logo() -> bool:
	var h = Game.hud
	return is_instance_valid(h) and h.is_inside_tree() and bool(h.get("title_open")) and str(h.get("title_state")) in ["logo", "main"]


## Wait for the Goober title, then press confirm (like a player) to reach its menu.
func _to_goober_menu() -> bool:
	if not await _until(_goober_logo, 30000):
		return false
	for k in 40:
		if _goober_title_up():
			return true
		Input.action_press("confirm")
		await _frames(3)
		Input.action_release("confirm")
		await _frames(10)
	return _goober_title_up()


func _scene_is(path: String) -> bool:
	var cs := get_tree().current_scene
	return cs != null and is_instance_valid(cs) and cs.scene_file_path == path


func _run() -> void:
	get_tree().create_timer(400.0, true, false, true).timeout.connect(func() -> void:
		print("==== BS ROUNDTRIP TIMEOUT ==== pass %d fail %d" % [passes, fails])
		get_tree().quit(2))
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	ok(await _to_goober_menu(), "goober: the title menu comes up")
	var h = Game.hud
	var entries: Array = h.title_entries
	var i := entries.find("bioslop")
	ok(i == entries.find("johnbox") + 1, "goober: BIOSLOP sits right after JohnBOX (%s)" % str(entries))
	await _frames(30)
	h.title_idx = i
	h._title_activate()
	ok(await _until(func() -> bool: return _scene_is("res://scenes/bioslop.tscn"), 3000), "bioslop: the scene loads")
	var flow_up := func() -> bool:
		var f := get_tree().get_first_node_in_group("bs_flow")
		return f != null and str(f.get("state")) == "title"
	ok(await _until(flow_up, 3000), "bioslop: the BIOSLOP title shows")
	ok(not is_instance_valid(Game.hud) and not is_instance_valid(Game.player), "autoloads: Goober's hud/player are gone (Game keeps stale refs)")
	# poke the autoload paths that touch Game.hud while it's freed
	Game._on_joy_changed(0, true)
	Game._on_joy_changed(0, false)
	Game.save_game()
	await _frames(240)   # Music/Sfx/Game _process with no Goober scene
	ok(true, "autoloads: ran 240 frames inside BIOSLOP")
	var f = get_tree().get_first_node_in_group("bs_flow")
	await _until(func() -> bool: return float(f.get("_intro")) > 0.8, 2000)
	var m: Array = f.menu()
	var back_idx := m.size() - 1
	for k in m.size():
		if str(m[k][0]) == "goober":
			back_idx = k
			break
	f.sel = back_idx   # Back to Goober Lagoon
	f.pads.press(-1, "ok", 2)
	ok(await _until(func() -> bool: return _scene_is("res://scenes/main.tscn"), 3000), "back: main.tscn loads again")
	ok(not get_tree().paused, "back: the tree isn't left paused")
	ok(await _to_goober_menu(), "back: the Goober title menu is back")
	h = Game.hud
	ok(is_instance_valid(h) and (h.title_entries as Array).has("bioslop"), "back: the BIOSLOP row is still there")
	await _frames(600)   # let the staged boot keep building behind the title
	ok(is_instance_valid(Game.hud) and bool(Game.hud.get("title_open")), "back: still healthy after 600 frames of staged boot")
	print("==== BS ROUNDTRIP DONE ==== pass %d fail %d" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)
