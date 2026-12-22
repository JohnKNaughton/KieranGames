extends Node3D
## BIOSLOP hero lineup (HEROES agent). Every hero in a row cycling poses.
##   godot --audio-driver Dummy --path <dev> res://scenes/bs_lineup.tscn
##   ... -- --shot=<dir> [--only=<prefix>]   saves PNGs and quits (needs pixels:
##   no --headless). Shots: pose_<state>.png (all heroes), game.png (4 slot
##   colours at gameplay camera distance), captives.png, icons.png.

const Heroes = preload("res://scripts/bs_heroes.gd")
const Roster = preload("res://scripts/bs_roster.gd")
const Captives = preload("res://scripts/bs_captives.gd")
const Toon = preload("res://scripts/toon.gd")

const PER_ROW := 6
const GAP := 1.85
const ROW_H := 3.0

var heroes: Array = []
var cam: Camera3D
var _t := 0.0
var _auto := true
var _state_i := 0


func _ready() -> void:
	var dir := ""
	var only := ""
	var yaw := PI * 0.5 - 0.45   # --yaw=<rad>: turn every hero (0.8 = complete-screen cheer, 1.1 = podium)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			dir = a.substr(7)
		elif a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--yaw="):
			yaw = float(a.substr(6))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9cc4d8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c8d8f0")
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 35
	add_child(cam)
	cam.current = true
	var ids := Roster.ids()
	for i in ids.size():
		var row := i / PER_ROW
		var col := i % PER_ROW
		var x := (col - (PER_ROW - 1) * 0.5) * GAP
		var y := (1 - row) * ROW_H
		var slab := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.12, 1.4)
		slab.mesh = bm
		slab.material_override = Toon.mat(Color("a8c47a"), false)
		slab.position = Vector3(x, y - 0.06, 0)
		add_child(slab)
		var h := Heroes.build(ids[i], Roster.SLOT_COLORS[i % 4])
		h.position = Vector3(x, y, 0)
		h.rotation.y = yaw
		add_child(h)
		heroes.append(h)
	cam.position = Vector3(0, ROW_H * 0.5 + 0.85, 11.0)
	if dir != "":
		_auto = false
		await _shots(dir, only)
		get_tree().quit()


func _process(delta: float) -> void:
	if not _auto:
		return
	_t += delta
	var st: String = Heroes.STATES[int(_t / 2.5) % Heroes.STATES.size()]
	var aim := Vector2(1, 0)
	if st == "shoot":
		aim = Vector2(cos(sin(_t) * 1.2), sin(sin(_t) * 1.2))
	for h in heroes:
		h.pose(st, _t, aim)


func _set_all(st: String, tt: float, aim: Vector2) -> void:
	for h in heroes:
		h.pose("idle", 0.0, aim)
		h.pose(st, 50.0, aim)
		h.pose(st, 50.0 + tt, aim)


func _snap(dir: String, nm: String) -> void:
	for k in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(nm + ".png"))
	print("[bs_lineup] shot ", nm)


func _shots(dir: String, only: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var times := {"run": 0.12, "jump": 0.05, "fall": 0.2, "hurt": 0.2, "die": 2.0, "win": 0.17, "throw": 0.15, "shoot": 0.03, "swim": 0.3, "float": 0.8, "swing": 0.35, "zip": 0.2, "climb": 0.2, "tumble": 0.17, "bounce": 0.04, "wallslide": 0.3, "walljump": 0.08, "cheer": 0.35, "revive": 0.22}
	for st in Heroes.STATES:
		if only != "" and not ("pose_" + st).begins_with(only):
			continue
		var aim := Vector2(1, 0)
		if st == "shoot":
			aim = Vector2(1, 1).normalized()
		_set_all(st, float(times.get(st, 0.5)), aim)
		var props: Array = []
		if st in ["swing", "zip", "climb"]:
			for h in heroes:
				var hp: Vector3 = h.hand_top()
				var bar := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.03
				cm.bottom_radius = 0.03
				cm.height = 0.9 if st == "swing" else 1.6
				bar.mesh = cm
				bar.material_override = Toon.mat(Color("8a8f9a"), false)
				add_child(bar)
				if st == "climb":
					bar.global_position = Vector3(hp.x + 0.25 * signf(h.global_transform.basis.z.x), hp.y - 0.6, hp.z)
				else:
					bar.global_position = hp
					bar.rotation_degrees = Vector3(90, 0, 0) if st == "swing" else Vector3(0, 0, 75)
				props.append(bar)
		await _snap(dir, "pose_" + st)
		for pr in props:
			pr.queue_free()
	if only == "" or "pose_cheer_b".begins_with(only) or only.begins_with("pose_cheer"):
		_set_all("cheer", 0.95, Vector2.RIGHT)
		await _snap(dir, "pose_cheer_b")
	if only == "" or "pose_hurt_flash".begins_with(only) or only.begins_with("pose_hurt"):
		_set_all("hurt", 0.05, Vector2.RIGHT)
		await _snap(dir, "pose_hurt_flash")
	if only == "" or "pose_fidget".begins_with(only) or only.begins_with("pose_fidget"):
		for h in heroes:
			h.pose("jump", 0.0, Vector2.RIGHT)
			h.pose("idle", 10.0, Vector2.RIGHT)
			h.pose("idle", 14.8, Vector2.RIGHT)
		await _snap(dir, "pose_fidget")
	# muzzle markers check: aim straight up
	if only == "" or "aimup".begins_with(only) or only.begins_with("aim"):
		_set_all("idle", 0.5, Vector2(0, 1))
		await _snap(dir, "aim_up")
		_set_all("fall", 0.5, Vector2(0, -1))
		await _snap(dir, "aim_down")
	if only == "" or only.begins_with("aim_wheel") or "aim_wheel".begins_with(only):
		for id in Roster.ids():
			if only == "" or ("aim_wheel_" + id).begins_with(only) or only.begins_with("aim_wheel_" + id) or "aim_wheel".begins_with(only):
				await _wheel_shot(dir, id)
	if only == "" or "bighead".begins_with(only) or only.begins_with("bighead"):
		for h in heroes:
			h.set_head_scale(1.8)
		_set_all("shoot", 0.03, Vector2(1, 0.5).normalized())
		await _snap(dir, "bighead_shoot")
		_set_all("run", 0.12, Vector2(1, 0))
		await _snap(dir, "bighead_run")
		for h in heroes:
			h.set_head_scale(1.0)
	if only == "" or "secret".begins_with(only) or only.begins_with("secret"):
		await _secret_shot(dir)
	if only == "" or "game".begins_with(only):
		await _game_shot(dir)
	if only == "" or "captives".begins_with(only):
		await _captive_shot(dir)
	if only == "" or "icons".begins_with(only):
		await _icon_shot(dir)


## One hero at all 7 side-plane aims (90..-90). -90 is airborne ("fall"); the
## rest stand ("shoot"). A thin red ray continues each barrel along the aim.
func _wheel_shot(dir: String, id: String) -> void:
	for h in heroes:
		h.visible = false
	var made: Array = []
	var degs := [90, 60, 30, 0, -30, -60, -90]
	var base_y := -200.0
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(16, 0.2, 3)
	g.mesh = bm
	g.material_override = Toon.mat(Color("a8c47a"), false)
	g.position = Vector3(0, base_y - 0.1, 0)
	add_child(g)
	made.append(g)
	var ray_mat := StandardMaterial3D.new()
	ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ray_mat.albedo_color = Color("ff3355")
	for i in degs.size():
		var a := deg_to_rad(float(degs[i]))
		var face := -1.0 if i % 2 == 1 else 1.0
		var h = Heroes.build(id, Roster.SLOT_COLORS[i % 4])
		h.position = Vector3(-5.7 + i * 1.9, base_y + (0.9 if degs[i] == -90 else 0.0), 0)
		h.rotation.y = (PI * 0.5 - 0.45) * face
		add_child(h)
		made.append(h)
		var st := "fall" if degs[i] == -90 else "shoot"
		var aim := Vector2(face * cos(a), sin(a))
		h.pose("idle", 0.0, aim)
		h.pose(st, 50.0, aim)
		h.pose(st, 50.26, aim)
		var mz: Vector3 = h.muzzle()
		var ray := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.015
		cm.bottom_radius = 0.015
		cm.height = 1.2
		ray.mesh = cm
		ray.material_override = ray_mat
		add_child(ray)
		var d := Vector3(aim.x, aim.y, 0).normalized()
		var x := d.cross(Vector3.BACK).normalized() if absf(d.z) < 0.9 else Vector3.RIGHT
		ray.global_transform = Transform3D(Basis(x, d, x.cross(d)), mz + d * 0.6)
		made.append(ray)
	var old := cam.position
	cam.position = Vector3(0, base_y + 1.4, 12.5)
	await _snap(dir, "aim_wheel_" + id)
	cam.position = old
	for n in made:
		n.queue_free()
	for h in heroes:
		h.visible = true


## The META secret heroes (built through bs_heroes.build), normal and big-headed.
func _secret_shot(dir: String) -> void:
	var path := "res://scripts/bs_meta_heroes.gd"
	if not ResourceLoader.exists(path):
		return
	var MH = load(path)
	for h in heroes:
		h.visible = false
	var made: Array = []
	var i := 0
	for e in MH.ROSTER:
		for big in [1.0, 1.8]:
			var h = Heroes.build(str(e["id"]), Roster.SLOT_COLORS[i % 4])
			h.position = Vector3(-5.6 + i * 1.6, -300.0, 0)
			h.rotation.y = PI * 0.5 - 0.45
			add_child(h)
			h.pose("idle", 0.0, Vector2.RIGHT)
			h.pose("shoot", 1.0, Vector2.RIGHT)
			h.set_head_scale(big)
			made.append(h)
			i += 1
	var old := cam.position
	cam.position = Vector3(0, -300.0 + 1.1, 9.5)
	await _snap(dir, "secret_heroes")
	cam.position = old
	for h in made:
		h.queue_free()
	for h in heroes:
		h.visible = true


## Gameplay distance: ~30 m of the plane visible, 4 heroes in slot colours.
func _game_shot(dir: String) -> void:
	for h in heroes:
		h.visible = false
	var g := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(60, 1, 6)
	g.mesh = bm
	g.material_override = Toon.mat(Color("c8b48a"), false)
	g.position = Vector3(0, -50.5, 0)
	add_child(g)
	var picks := ["brassie", "granny", "sprout", "pip"]
	var made: Array = []
	for i in 4:
		var h = Heroes.build(picks[i], Roster.SLOT_COLORS[i])
		h.position = Vector3(-8 + i * 3.0, -50, 0)
		h.rotation.y = PI * 0.5 - 0.45
		add_child(h)
		h.pose(["run", "shoot", "jump", "idle"][i], 0.3, Vector2(1, 0.3 * i).normalized())
		made.append(h)
	var ids := Roster.ids()
	for i in 7:
		var h = Heroes.build(ids[4 + i], Roster.SLOT_COLORS[i % 4])
		h.position = Vector3(5 + i * 1.6, -50, 0)
		h.rotation.y = PI * 0.5 - 0.45
		add_child(h)
		h.pose("idle", 0.3, Vector2.RIGHT)
		made.append(h)
	var old := cam.position
	cam.position = Vector3(0, -50 + 3.2, 27.0)
	cam.rotation_degrees = Vector3(-5, 0, 0)
	await _snap(dir, "game")
	cam.position = old
	cam.rotation = Vector3.ZERO
	for h in made:
		h.queue_free()
	g.queue_free()
	for h in heroes:
		h.visible = true


func _captive_shot(dir: String) -> void:
	for h in heroes:
		h.visible = false
	var made: Array = []
	var i := 0
	for b in ["city", "trench", "moon", "city"]:
		var c := Captives.spawn(Vector3(-4.5 + i * 3.0, -100, 0), "heavy", b)
		if c.get_parent() == null:
			add_child(c)
		made.append(c)
		i += 1
	var old := cam.position
	cam.position = Vector3(0, -100 + 1.2, 9.0)
	await _snap(dir, "captives")
	made[3].free_now(null)
	for k in 50:
		await get_tree().physics_frame
	await _snap(dir, "captives_freed")
	cam.position = old
	for c in made:
		if is_instance_valid(c):
			c.queue_free()
	for h in heroes:
		h.visible = true


func _icon_shot(dir: String) -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color("20242e")
	bg.size = Vector2(1600, 900)
	cl.add_child(bg)
	var ids := Roster.ids()
	for i in ids.size():
		for s in 2:
			var tr := TextureRect.new()
			tr.texture = Heroes.icon(ids[i], Roster.SLOT_COLORS[i % 4], 128 if s == 0 else 48)
			tr.position = Vector2(30 + i * 140, 60 + s * 180)
			cl.add_child(tr)
	await _snap(dir, "icons")
	cl.queue_free()
