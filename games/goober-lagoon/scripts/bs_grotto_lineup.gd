extends Node3D
## GROTTO lineup: every friend in its grotto, for screenshots (no bs_main needed).
##   godot --audio-driver Dummy --resolution 1280x720 --path <proj> res://scenes/bs_grotto_lineup.tscn
##       -- --grottoshot=<dir> [--only=<id>]      saves <id>_in.png (inside, talking) and <id>_out.png
##   Without --grottoshot it just shows the lineup (←/→ to move between friends).

const Grotto = preload("res://scripts/bs_grotto.gd")
const Kit = preload("res://scripts/bs_kit.gd")
const BIOME := {1: "city", 2: "trench", 3: "launch", 4: "station", 5: "moon", 6: "core", 7: "station"}

var cam: Camera3D
var we: WorldEnvironment
var sun: DirectionalLight3D
var grottos: Array = []
var styles: Array = []
var shot_dir := ""
var only := ""
var idx := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grottoshot="):
			shot_dir = a.substr(13)
		elif a.begins_with("--only="):
			only = a.substr(7)
	we = WorldEnvironment.new()
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.shadow_enabled = true
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 35.0
	add_child(cam)
	cam.current = true
	var i := 0
	for id in Grotto.ids():
		if only != "" and id != only:
			continue
		var row: Array = Grotto.plan_for(id)
		var mi := int(row[0]) if not row.is_empty() else 1
		var biome: String = BIOME.get(mi, "beach")
		if id == "pinch":
			biome = "beach"
		var st := Kit.style(biome)
		var x := i * 80.0
		var holder := Node3D.new()
		add_child(holder)
		Kit.ground(holder, x - 30.0, x + 30.0, 0.0, st)
		var ent := str(row[4]) if not row.is_empty() else "crack_wall"
		var opts: Dictionary = (row[5] as Dictionary).duplicate() if row.size() > 5 else {}
		opts["style"] = st
		var g: Node3D = Grotto.place(holder, id, x, 0.0, ent, opts)
		var hero: Node3D = load("res://scripts/bs_heroes.gd").build("", Color("ff5a5a"))
		holder.add_child(hero)
		hero.position = Vector3(g.room.position.x + 1.4, g.room.position.y, 0.3)
		hero.rotation.y = PI * 0.5 - 0.3
		hero.set_meta("bs_hero", true)
		grottos.append([id, g, st, hero])
		i += 1
	if shot_dir != "" and OS.get_cmdline_user_args().has("--gallery"):
		DirAccess.make_dir_recursive_absolute(shot_dir)
		_shoot_gallery.call_deferred()
	elif shot_dir != "":
		DirAccess.make_dir_recursive_absolute(shot_dir)
		_shoot.call_deferred()
	else:
		_frame(0, true)


func _frame(k: int, inside: bool) -> void:
	var e: Array = grottos[k]
	var g: Node3D = e[1]
	var st: Dictionary = e[2]
	we.environment = Kit.make_env(st)
	sun.light_color = st["sun"]
	sun.light_energy = float(st["sun_energy"])
	var r: Rect2 = g.room
	g.force_reveal = 1.0 if inside else 0.0
	if inside:
		cam.position = Vector3(r.get_center().x - 0.6, r.position.y + 3.0, 13.5)
		cam.rotation_degrees = Vector3(-6, 0, 0)
	else:
		cam.position = Vector3(r.get_center().x - 3.0, r.position.y * 0.5 + 3.6, 20.5)
		cam.rotation_degrees = Vector3(-5, 0, 0)


func _shoot() -> void:
	for k in grottos.size():
		var e: Array = grottos[k]
		var g: Node3D = e[1]
		var hero: Node3D = e[3]
		for inside in [false, true]:
			_frame(k, inside)
			if inside:
				var lines: Array = g.fr["lines"]
				g._show(str(lines[1 if lines.size() > 1 else 0]))
				g.line_t = 1.0
				g.npc.set("talking", true)
				g.npc.look_at_x(hero.global_position.x, 1.0)
			else:
				g.bubble.visible = false
				g.npc.set("talking", false)
			for f in 30:
				await get_tree().process_frame
			if hero.has_method("pose"):
				hero.pose("idle", 1.0, Vector2.RIGHT)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var fn := "%s/%s_%s.png" % [shot_dir, e[0], "in" if inside else "out"]
			img.save_png(fn)
			print("GROTTO SHOT ", fn)
	print("==== GROTTO LINEUP DONE ====")
	get_tree().quit(0)


func _shoot_gallery() -> void:
	var old: String = Grotto.save_path
	Grotto.save_path = "user://bioslop_friends_LINEUP.json"
	Grotto.reset_save()
	for id in ["purl", "pinch", "glimmer", "chuckles", "sock", "lunelle", "drizzle", "rinse", "nana"]:
		Grotto.mark_found(id)
	var gal: Node = load("res://scripts/bs_grotto_gallery.gd").new()
	add_child(gal)
	for i in 2:
		for f in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/gallery_%d.png" % [shot_dir, i])
		gal._pick(18 if i == 0 else 3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Grotto.save_path))
	Grotto.save_path = old
	Grotto.reload_save()
	print("==== GROTTO LINEUP DONE ====")
	get_tree().quit(0)


func _unhandled_input(ev: InputEvent) -> void:
	if shot_dir != "" or grottos.is_empty():
		return
	if ev is InputEventKey and ev.pressed:
		if ev.keycode == KEY_RIGHT:
			idx = (idx + 1) % grottos.size()
		elif ev.keycode == KEY_LEFT:
			idx = (idx - 1 + grottos.size()) % grottos.size()
		_frame(idx, true)
