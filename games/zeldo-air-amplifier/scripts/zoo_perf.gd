extends Node
## Perf probe for Puddlewick Zoo (zoo agent). Not part of the test suites.
## Run: godot --path <project> res://scenes/zoo_perf.tscn
## Prints ms/frame, GPU ms and draw calls at a Windmere baseline and at the zoo.

var main


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 5:
		await get_tree().process_frame
	Game.hud.title_open = false
	Game.hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	main.on_game_start()
	for i in 30:
		await get_tree().process_frame
	var zi = main.world.zoo_isle
	var c: Vector3 = zi.global_position
	if "--tris" in OS.get_cmdline_user_args():
		var groups := {}
		_tris(zi, zi, groups)
		var keys := groups.keys()
		keys.sort_custom(func(a, b): return groups[a] > groups[b])
		for k in keys.slice(0, 25):
			print("ZOOTRIS %s: %dk" % [k, groups[k] / 1000])
		get_tree().quit()
		return
	var views := [
		["windmere", Game.cell_center(2, 2) + Vector3(-30, 2.4, 20), PI * 0.75],
		["zoo_gate", c + Vector3(0, 3.0, 56), 0.0],
		["zoo_plaza", c + Vector3(-4, 3.0, 26), 0.6],
		["zoo_rays", c + zi.POOL_C + Vector3(4, 3.0, 12), 0.3],
		["zoo_tidepools", c + Vector3(34, 3.0, 24), -0.9],
		["aq_lobby", c + zi.AQUA + Vector3(0, 3.0, -3), 0.0],
		["aq_tunnel", c + zi.AQUA + Vector3(0, 3.0, -14), 0.0],
		["aq_jellies", c + zi.AQUA + Vector3(0, 3.0, -30), 0.0],
	]
	var vrid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vrid, true)
	var p = Game.player
	for v in views:
		if p.in_boat:
			Game.boat.occupied = false
			p.exit_boat(v[1])
		p.global_position = v[1]
		p.velocity = Vector3.ZERO
		Game.rig.yaw = v[2]
		Game.rig.pitch = -0.2
		Game.rig.snap()
		for i in 60:
			await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var gpu := 0.0
		var dc := 0.0
		var prims := 0.0
		for i in 240:
			await get_tree().process_frame
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
		var ms := (Time.get_ticks_usec() - t0) / 240000.0
		print("ZOOPERF %s: %.2f ms/frame (%.0f fps), gpu %.2f ms, %.0f draw calls, %.0fk tris" % [v[0], ms, 1000.0 / ms, gpu / 240.0, dc / 240.0, prims / 240000.0])
	get_tree().quit()


func _tris(root: Node, n: Node, groups: Dictionary) -> void:
	for ch in n.get_children():
		var key := str(ch.name) if n == root else ""
		var t := 0
		if ch is MultiMeshInstance3D and (ch as MultiMeshInstance3D).multimesh and (ch as MultiMeshInstance3D).multimesh.mesh:
			var mm: MultiMesh = (ch as MultiMeshInstance3D).multimesh
			t = _mesh_tris(mm.mesh) * mm.instance_count
		elif ch is MeshInstance3D and (ch as MeshInstance3D).mesh:
			t = _mesh_tris((ch as MeshInstance3D).mesh)
		var top := ch
		while top.get_parent() != root:
			top = top.get_parent()
		var g := str(top.get_class()) + ":" + str(top.name).left(18)
		groups[g] = int(groups.get(g, 0)) + t
		_tris(root, ch, groups)


func _mesh_tris(m: Mesh) -> int:
	var t := 0
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			t += (idx as PackedInt32Array).size() / 3
		else:
			t += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
