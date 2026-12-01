extends Node
## Quick run of just the side-content checks (scripts/side_steps.gd).
## Standalone (does not depend on story_test.gd parsing), but offers the same
## helpers side_steps.gd uses, so story_test can drive the same steps.
## Run: godot --path <project> res://scenes/side_test.tscn [--headless]

const BombScript = preload("res://scripts/bomb.gd")

var main
var hud
var home
var world
var player
var boat
var passes := 0
var fails := 0
var answers: Array = []
var auto_frames := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func _process(_delta: float) -> void:
	if hud == null or not hud.dialog_active:
		auto_frames = 0
		return
	auto_frames += 1
	if auto_frames < 2:
		return
	auto_frames = 0
	if hud.choosing:
		var a: int = 0
		if not answers.is_empty():
			a = answers.pop_front()
		hud.chosen.emit(a)
	else:
		hud.advanced.emit()


func check(step: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS  ", step)
	else:
		fails += 1
		print("FAIL  ", step, ("   -- " + detail) if detail != "" else "")


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func idle(timeout: float = 15.0) -> bool:
	var t0 := Game.now()
	var calm := 0
	while Game.now() - t0 < timeout:
		await get_tree().process_frame
		if not hud.dialog_active and Game.lock_count == 0:
			calm += 1
			if calm >= 4:
				return true
		else:
			calm = 0
	print("      (idle timeout: dialog_active=", hud.dialog_active, " lock_count=", Game.lock_count, ")")
	return false


func tp(pos: Vector3) -> void:
	if player.in_boat:
		boat.occupied = false
		boat.sail_up = false
		boat.speed = 0.0
		player.exit_boat(pos)
	else:
		player.global_position = pos
	player.velocity = Vector3.ZERO
	Game.rig.snap()


func near(n: Node3D, off: Vector3 = Vector3(0, 0.3, 1.6)) -> void:
	tp(n.global_position + off)


func talk(n, ans: Array = []) -> bool:
	answers = ans.duplicate()
	n.interact()
	var ok: bool = await idle()
	answers.clear()
	return ok


func collect(root: Node, pred: Callable, out: Array = []) -> Array:
	for c in root.get_children():
		if pred.call(c):
			out.append(c)
		collect(c, pred, out)
	return out


func _wait_for(cond: Callable, timeout: float = 8.0) -> bool:
	var t0 := Game.now()
	while Game.now() - t0 < timeout:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _boom_at(at: Vector3, big: bool = false) -> void:
	var b = BombScript.spawn(at, Vector3.ZERO, 0.01, big)
	await frames(4)
	if is_instance_valid(b):
		b.explode()
	await frames(2)


func _ray_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 120.0, at.z), Vector3(at.x, -10.0, at.z), 1)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else -99.0


func _run() -> void:
	get_tree().create_timer(900.0, true).timeout.connect(func():
		print("==== SIDE TEST TIMEOUT ====")
		get_tree().quit(2))
	await frames(3)
	if main == null or main.get("world") == null or Game.player == null:
		print("==== SIDE TEST DONE: 0 passed, 1 failed (main scene did not build) ====")
		get_tree().quit(1)
		return
	hud = Game.hud
	home = main.home
	world = main.world
	player = Game.player
	boat = Game.boat
	check("boot: main scene built", hud != null and world != null and player != null and boat != null)
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	preload("res://scripts/minigame_ui.gd").allow_retry = false   # UX agent: no "Play again?" choice for the auto-answerer
	main.on_game_start()
	await frames(5)
	await idle()
	boat.unlocked = true
	await preload("res://scripts/side_steps.gd").run(self)
	print("")
	print("==== SIDE TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)
