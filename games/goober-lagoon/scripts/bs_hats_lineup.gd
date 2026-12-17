extends Node3D
## HATS lineup: every hero (the roster + the secret heroes) wearing hats, for screenshot sheets.
##   godot --audio-driver Dummy --resolution 1600x900 --path <proj> res://scenes/bs_hats_lineup.tscn
##       -- --hatshot=<dir>     saves hats_0..3.png (each hero in a different hat per sheet, so
##                              every hat shows up), skins.png (the colour swaps) and close.png
##   It never touches the saved picks (it dresses the models directly).

const Hats = preload("res://scripts/bs_hats.gd")
const Roster = preload("res://scripts/bs_roster.gd")

var cam: Camera3D
var shot_dir := ""
var heroes: Array = []    # [id, rig, label]
var t := 0.0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hatshot="):
			shot_dir = a.substr(10)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.09, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.85)
	e.ambient_light_energy = 0.8
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -24, 0)
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 32.0
	add_child(cam)
	cam.current = true
	var ids: Array = Roster.ids().duplicate()
	if ResourceLoader.exists("res://scripts/bs_meta_heroes.gd"):
		for en in load("res://scripts/bs_meta_heroes.gd").ROSTER:
			ids.append(str(en["id"]))
	var H = load("res://scripts/bs_heroes.gd")
	for i in ids.size():
		var id := str(ids[i])
		var rig: Node3D = H.build(id, Roster.SLOT_COLORS[i % 4])
		add_child(rig)
		rig.position = Vector3((i % 5) * 2.3 - 4.6, -(i / 5) * 3.1, 0)
		rig.rotation.y = 0.35
		var lb := Label3D.new()
		lb.pixel_size = 0.004
		lb.font_size = 44
		lb.outline_size = 10
		lb.position = rig.position + Vector3(0, -0.32, 0.6)
		add_child(lb)
		heroes.append([id, rig, lb])
	cam.position = Vector3(0, -2.2, 17.5)
	if shot_dir != "":
		_shoot()


func _dress_all(sheet: int) -> void:
	var hats: Array = Hats.hat_ids()
	hats.erase("none")
	for i in heroes.size():
		var rig: Node3D = heroes[i][1]
		var hat_id := "none"
		var skin_id := "classic"
		if sheet < 4:
			hat_id = str(hats[(i + sheet * 5) % hats.size()])
		else:
			skin_id = str(Hats.skin_ids()[1 + (i % 3)])
			hat_id = str(hats[(i * 3) % hats.size()])
		Hats.dress(rig, hat_id, skin_id, Roster.SLOT_COLORS[i % 4])
		(heroes[i][2] as Label3D).text = "%s\n%s" % [Hats.hat_name(hat_id), Hats.skin_name(skin_id) if sheet == 4 else ""]


func _shoot() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	for sheet in 5:
		_dress_all(sheet)
		for f in 40:
			_pose_all(f / 60.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var fn := "%s/%s.png" % [shot_dir, "hats_%d" % sheet if sheet < 4 else "skins"]
		get_viewport().get_texture().get_image().save_png(fn)
		print("HATS SHOT ", fn)
	# a close-up of the first row (fit check)
	cam.position = Vector3(0, 1.1, 7.0)
	cam.fov = 40.0
	_dress_all(0)
	for f in 30:
		_pose_all(f / 60.0)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/close.png" % shot_dir)
	print("==== HATS LINEUP DONE ====")
	get_tree().quit(0)


func _pose_all(tt: float) -> void:
	for h in heroes:
		var rig: Node3D = h[1]
		if rig.has_method("pose"):
			rig.pose("idle", tt, Vector2.RIGHT)


func _process(delta: float) -> void:
	t += delta
	if shot_dir == "":
		_pose_all(t)
