extends Node3D
## Ambient veggie hang-gliders: a few villagers on bright gliders drifting on
## long lazy loops over Veggie Survival Island, Monkeyshine Isle and the sea
## between (one circles the volcano thermal, one show-off does loop-the-loops,
## two trail streamers). One manager, all paths are analytic (a function of
## time), so far-off gliders cost nothing: only the ones near the camera are
## posed. A happy "wheee!" when Wren flies close.
## Built by veggie_pyramids.gd. Also: --glideshot=<dir> takes flight screenshots.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Folk = preload("res://scripts/veggie_folk.gd")
const Glider = preload("res://scripts/glider.gd")

## kind, name, sail colours, path kind, streamer
const FLYERS := [
	["carrot", "Carrot Top Gun", [Color("e0453a"), Color("ffffff")], "showoff", true],
	["tomato", "Tomasso Thermal", [Color("ffd23f"), Color("ff6b3d")], "thermal", false],
	["pea", "Sweet Pea", [Color("6cc04a"), Color("ffffff")], "eight", true],
	["corn", "Pop", [Color("3fa9f5"), Color("ffd23f")], "loop", false],
	["broccoli", "Brock Lee", [Color("a05ad8"), Color("ff8ac8")], "monkey", false],
]
const NEAR := 420.0

var port
var flyers: Array = []       # [root, model, wing, ribbons, def, last pos]
var t := 0.0
var veg_c := Vector3.ZERO    # world centres
var volc := Vector3.ZERO
var monk := Vector3.ZERO
var wheee_cd := 0.0


func setup(pt) -> void:
	port = pt
	var vi = pt.isle
	veg_c = vi.global_position
	volc = vi.to_global(Vector3(vi.VC.x, 0, vi.VC.y))
	monk = Game.cell_center(0, 3)
	t = randf() * 200.0
	for i in FLYERS.size():
		var d: Array = FLYERS[i]
		var root := Node3D.new()
		root.name = "Flyer_" + str(d[1]).replace(" ", "")
		root.top_level = true
		add_child(root)
		var wing := MeshInstance3D.new()
		wing.mesh = Glider.wing_mesh(d[2][0], d[2][1])
		wing.material_override = GM.vmat(true)
		wing.position = Vector3(0, 1.9, 0)
		root.add_child(wing)
		var model := Node3D.new()
		model.position = Vector3(0, 0.75, 0.1)
		model.rotation.x = 1.15
		root.add_child(model)
		Folk.build_model(model, d[0], "headband", d[2][0], "grin", Color(0, 0, 0, 0))
		var ribbons: Array = []
		if d[4]:
			var prev: Node3D = wing
			for k in 6:
				var seg := Node3D.new()
				seg.position = Vector3(0, 0.12, -0.6) if k == 0 else Vector3(0, 0, -0.55)
				prev.add_child(seg)
				var m := Toon.box(seg, Vector3(0.16, 0.02, 0.56), d[2][k % 2], Vector3(0, 0, -0.28), Vector3.ZERO, false)
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ribbons.append(seg)
				prev = seg
		flyers.append([root, model, wing, ribbons, d, Vector3.ZERO, 0.0])
		_pose(i, 0.0)
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--glideshot="):
			_glideshot.call_deferred(a.substr(12))


## World position of flyer i at time tt.
func path(i: int, tt: float) -> Vector3:
	var kind: String = FLYERS[i][3]
	match kind:
		"thermal":   # circling up the volcano thermal and gliding back down
			var a := tt * 0.32
			var y := 105.0 + 32.0 * sin(tt * 0.045)
			return volc + Vector3(cos(a) * 16.0, y, sin(a) * 16.0)
		"eight":     # figure eight between Veggie Island and Monkeyshine
			var a := tt * 0.034
			var mid := (veg_c + monk) * 0.5
			return mid + Vector3(sin(a * 2.0) * 120.0, 78.0 + 10.0 * sin(tt * 0.11), sin(a) * 190.0)
		"monkey":    # wide oval round Monkeyshine and out over the sea
			var a := -tt * 0.05
			return monk + Vector3(cos(a) * 150.0, 72.0 + 8.0 * sin(tt * 0.13), sin(a) * 110.0) + Vector3(40, 0, -20)
		"showoff":   # big circuit round Veggie Island, low over the surf
			var a := tt * 0.085
			return veg_c + Vector3(cos(a) * 140.0, 46.0 + 6.0 * sin(tt * 0.2), sin(a) * 125.0)
		_:           # lazy loop over the island and the near sea
			var a := tt * 0.045 + 1.7
			return veg_c + Vector3(cos(a) * 175.0 + 30.0, 92.0 + 8.0 * sin(tt * 0.09), sin(a) * 105.0)


func _process(delta: float) -> void:
	t += delta
	wheee_cd = maxf(0.0, wheee_cd - delta)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	for i in flyers.size():
		var f: Array = flyers[i]
		var root: Node3D = f[0]
		var p := path(i, t)
		var near := p.distance_to(cp) < NEAR
		root.visible = near
		if near:
			_pose(i, delta)
			if wheee_cd <= 0.0 and p.distance_to(cp) < 40.0:
				wheee_cd = randf_range(6.0, 11.0)
				Sfx.play_at("veg_wheee", p, 0.15, -2.0)


func _pose(i: int, delta: float) -> void:
	var f: Array = flyers[i]
	var root: Node3D = f[0]
	var wing: Node3D = f[2]
	var p := path(i, t)
	var ahead := path(i, t + 0.25)
	var vel := (ahead - p) / 0.25
	var hv := Vector2(vel.x, vel.z)
	var yaw := atan2(hv.x, hv.y) if hv.length() > 0.1 else root.rotation.y
	var prev_yaw: float = f[6]
	var turn := angle_difference(prev_yaw, yaw) / maxf(delta, 0.001) if delta > 0.0 else 0.0
	f[6] = yaw
	var bank := clampf(-turn * 0.9, -0.6, 0.6)
	var pitch := clampf(-vel.y / maxf(hv.length(), 1.0), -0.4, 0.4)
	var loop := 0.0
	if FLYERS[i][3] == "showoff":
		# every 16 s: a loop-the-loop (forward offset + height on a vertical circle)
		var ph := fmod(t, 16.0)
		if ph < 3.2:
			loop = ph / 3.2 * TAU
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			p += fwd * sin(loop) * 10.0 + Vector3(0, (1.0 - cos(loop)) * 10.0, 0)
	root.global_position = p
	root.rotation = Vector3(0, yaw, 0)
	root.rotate_object_local(Vector3.RIGHT, -loop + pitch)
	root.rotate_object_local(Vector3.BACK, bank)
	wing.scale.y = 1.0 + sin(t * 16.0 + i) * 0.05
	var ribbons: Array = f[3]
	for k in ribbons.size():
		var seg: Node3D = ribbons[k]
		seg.rotation.x = sin(t * 8.0 + k * 1.1 + i) * 0.3
		seg.rotation.y = sin(t * 5.0 + k * 0.7) * 0.15


# ================================================================ screenshots

## --glideshot=<dir>: launch Wren from the Sky Port and grab a few frames.
func _glideshot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	for k in 240:
		await get_tree().process_frame
	var m = Game.main
	if m and m.has_method("on_game_start"):
		if Game.hud:
			Game.hud.title_open = false
			if Game.hud.get("title"):
				Game.hud.title.visible = false
		get_tree().paused = false
		Game.unlock_time = 0.0
		m.on_game_start()
	for k in 30:
		await get_tree().process_frame
	while Game.hud and Game.hud.dialog_active:
		Game.hud.advanced.emit()
		await get_tree().process_frame
	if m and "time_of_day" in m:
		m.time_of_day = 11.0
	Game.set_meta("wind_lock", true)
	Game.wind_dir = Vector2(0.6, 0.8).normalized()
	Game.wind_strength = 0.6
	var p = Game.player
	p.global_position = port.to_global(port.deck_c + Vector3(-2.4, 0.3, 1.5))
	p.velocity = Vector3.ZERO
	p.model.rotation.y = -PI * 0.75
	Game.rig.yaw = PI * 0.25
	Game.rig.pitch = -0.25
	Game.rig.snap()
	for k in 90:
		await get_tree().process_frame
	_shot(dir, "G0_port_deck")
	port.take_glider()
	var g = p.glider
	var plan := [[40, Vector2.ZERO, "G1_launch"], [120, Vector2(0.0, -0.8), "G2_dive"], [110, Vector2(0.7, 0.0), "G3_bank"], [160, Vector2(0.0, 0.0), "G4_cruise"]]
	for st in plan:
		g.test_input = st[1]
		for k in int(st[0]):
			await get_tree().process_frame
		_shot(dir, st[2])
	# side-on: check Wren's prone hang under the keel
	g.test_input = Vector2.ZERO
	var sideways := Vector3(cos(g.heading), 0, -sin(g.heading))
	for k in 4:
		Game.rig.cine(p.global_position + sideways * 5.0 + Vector3(0, 0.6, 0), p.global_position + Vector3(0, 0.6, 0))
		await get_tree().process_frame
	_shot(dir, "G6_side")
	Game.rig.end_cine()
	# beside a flyer
	var fp := path(0, t + 1.0)
	p.global_position = fp + Vector3(12, 4, 12)
	g.heading = flyers[0][0].rotation.y
	for k in 45:
		await get_tree().process_frame
	_shot(dir, "G5_flock")
	g.test_input = null
	get_tree().quit()


func _shot(dir: String, nm: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir + "/" + nm + ".png")
	print("shot ", nm)
