extends Node
## BIOSLOP PLAYGROUND stage (PLAYGROUND). Scene: res://scenes/bs_playground.tscn
## Plays the toy course (bs_play_course.gd) standalone, straight in, no title/lobby:
##   godot --audio-driver Dummy --path <proj> res://scenes/bs_playground.tscn
##       P1 = keyboard + pad 0.  -- --players=2..4 adds pads 1..3 as P2..P4.
##   ... -- --shot=<dir>   (needs a window) a 4-hero screenshot tour of every toy, then quits.
## Toys and their API: scripts/bs_play.gd.

const Course = preload("res://scripts/bs_play_course.gd")
const BsInput = preload("res://scripts/bs_input.gd")
const HEROES := ["brassie", "granny", "zip", "blorb"]

var main: Node
var course: Node
var shot_dir := ""
var n_players := 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_dir = a.substr(7)
		elif a.begins_with("--players="):
			n_players = clampi(int(a.substr(10)), 1, 4)
	var scn: PackedScene = load("res://scenes/bioslop.tscn")
	main = scn.instantiate()
	main.set_meta("bs_test", true)   # no auto-boot: we start the course ourselves
	add_child(main)
	_go.call_deferred()


func _go() -> void:
	await get_tree().process_frame
	var party: Array = []
	var n := 4 if shot_dir != "" else n_players
	for i in n:
		var dev := (-3 if i == 0 else i) if shot_dir == "" else 100 + i
		party.append({"slot": i, "device": dev, "hero": HEROES[i], "color": main.SLOT_COLORS[i]})
	course = Course.start(main, party, "easy")
	while main.state != "playing":
		await get_tree().physics_frame
	if shot_dir != "":
		main.god = true
		await _wait(200)   # let the mission card clear
		await _tour()
		get_tree().quit(0)


# ---------------------------------------------------------------- screenshot tour

func _put(i: int, pos: Vector3, vel: Vector3 = Vector3.ZERO) -> void:
	var p: Node3D = main.players[i]
	if p.get("held_by") != null and p.has_method("release"):
		p.release(Vector3.ZERO)
	p.global_position = pos
	p.set("velocity", vel)
	p.set("plat", null)


func _cam(x: float, y: float) -> void:
	main.cam.reset(Vector3(x, y, 0))


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var path := shot_dir.path_join(name + ".png")
	img.save_png(path)
	print("  shot " + path)


func _tour() -> void:
	var t: Dictionary = course.toys
	# 1. spring + goo
	_cam(16, 0)
	_put(0, Vector3(12.0, 2.5, 0), Vector3(0, -8, 0))
	_put(1, Vector3(23.0, 1.5, 0), Vector3(0, -5, 0))
	_put(2, Vector3(26.0, 0.6, 0))
	_put(3, Vector3(16.0, 6.6, 0))
	BsInput.hold(102, "jump", true)
	await _wait(14)
	await _shot("pg_01_spring_goo")
	BsInput.hold(102, "jump", false)
	await _wait(30)
	await _shot("pg_02_bouncing")
	# 2. mushrooms
	_cam(42, 0)
	for i in 4:
		_put(i, Vector3(39.0 + i * 2.0, 4.5, 0), Vector3(0, -4, 0))
	await _wait(16)
	await _shot("pg_03_mushrooms")
	# 3. movers, tipper, crumblers
	_cam(70, 0)
	var sl: Node3D = t["slider"]
	_put(0, sl.global_position + Vector3(1.5, 0.4, 0))
	_put(1, Vector3(70.4, 4.5, 0))
	_put(2, Vector3(76.5, 3.4, 0))
	_put(3, Vector3(60.0, -3.0, 0), Vector3(0, -3, 0))
	await _wait(40)
	await _shot("pg_04_movers")
	await _wait(30)
	await _shot("pg_05_tip_crumble")
	# 4. conveyor / updraft / gust
	_cam(104, 0)
	_put(0, Vector3(92.0, 0.6, 0))
	_put(1, Vector3(100.5, 1.0, 0))
	_put(2, Vector3(104.0, 9.2, 0))
	_put(3, Vector3(112.0, 0.2, 0))
	await _wait(40)
	await _shot("pg_06_air")
	# 5. swings
	_cam(131, 0)
	var sw: Node3D = t["swing"]
	var bp: Vector3 = sw.bar_pos()
	_put(0, bp + Vector3(-0.2, -1.95, 0), Vector3(6, 0, 0))
	_put(1, bp + Vector3(0.2, -1.95, 0), Vector3(6, 0, 0))
	_put(2, Vector3(131.0, 3.6, 0), Vector3(3, 0, 0))
	_put(3, Vector3(137.5, 3.7, 0))
	BsInput.stick(100, Vector2(1, 0))
	await _wait(35)
	await _shot("pg_07_swings")
	BsInput.stick(100, Vector2.ZERO)
	await _wait(20)
	await _shot("pg_08_swings_b")
	# 6. tower + zip
	_cam(162, 4)
	for i in 4:
		_put(i, Vector3.ZERO)
	var ch: Node3D = t["chain"]
	_put(0, Vector3(ch.global_position.x, 4.0, 0), Vector3(0, 1, 0))
	_put(1, Vector3(ch.global_position.x, 7.0, 0), Vector3(0, 1, 0))
	var z: Node3D = t["zip"]
	var p1: Vector3 = z.point(8.0)
	var p2: Vector3 = z.point(14.0)
	_put(2, p1 + Vector3(0, -1.9, 0), Vector3(4, 0, 0))
	_put(3, p2 + Vector3(0, -1.9, 0), Vector3(4, 0, 0))
	BsInput.stick(100, Vector2(0, 1))
	BsInput.hold(102, "fire", true)
	BsInput.stick(103, Vector2(1, -1))
	BsInput.hold(103, "fire", true)
	await _wait(25)
	await _shot("pg_09_climb_zip")
	await _wait(25)
	await _shot("pg_10_zip_b")
	BsInput.clear_fake()
	# 7. split route + shaft
	_cam(214, 2)
	_put(0, Vector3(205.0, 6.5, 0))
	_put(1, Vector3(212.0, 0.2, 0))
	_put(2, Vector3(208.0, 0.2, 0))
	_put(3, Vector3(220.0, 6.5, 0))
	await _wait(30)
	await _shot("pg_11_split")
	_cam(248, 8)
	_put(0, Vector3(243.0, 0.2, 0))
	_put(1, Vector3(241.0, 3.0, 0))
	_put(2, Vector3(243.0, 8.0, 0))
	_put(3, Vector3(252.0, 14.2, 0))
	await _wait(30)
	await _shot("pg_12_shaft")
