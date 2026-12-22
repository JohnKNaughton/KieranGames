extends Node3D
## Veggie model lineup (veggie agent). Standalone:
##   godot --path <dev> res://scenes/veggie_lineup.tscn -- --lshot=<dir>

const Folk = preload("res://scripts/veggie_folk.gd")
const Toon = preload("res://scripts/toon.gd")

const ROW := [["tomato", "headband"], ["cucumber", "straw"], ["carrot", "headband"], ["pea", ""], ["onion", ""], ["potato", "crown"],
	["broccoli", "crown"], ["pepper", ""], ["eggplant", "headband"], ["corn", "straw"], ["radish", ""], ["mushroom", "headband"], ["asparagus", "monocle"], ["asparagus", "tophat"]]


func _ready() -> void:
	var dir := "user://veggie_lineup"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lshot="):
			dir = a.substr(8)
	DirAccess.make_dir_recursive_absolute(dir)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("8fd3f4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b8d8f0")
	env.ambient_light_energy = 0.45
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	g.mesh = pm
	g.material_override = Toon.mat(Color("9cc76a"), false)
	add_child(g)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.current = true
	for i in ROW.size():
		var m := Node3D.new()
		m.position = Vector3((i % 7) * 1.5 - 4.5, 0, -(i / 7) * 2.2)
		add_child(m)
		Folk.build_model(m, ROW[i][0], ROW[i][1], Color("e0453a"), "grin" if i % 3 == 0 else "smile", Color(0, 0, 0, 0))
	for v in [["far", Vector3(0, 3.2, 9.0)], ["close", Vector3(-2.2, 1.4, 4.0)]]:
		cam.position = v[1]
		cam.look_at(Vector3(v[1].x * 0.6, 0.6, -1.0), Vector3.UP)
		for k in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir + "/veggies_" + str(v[0]) + ".png")
	get_tree().quit()
