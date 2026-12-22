extends Node
## Feeds the day/night state (read from the sky material main.gd animates)
## to the graphics materials that react to it: night glow on mushrooms and
## flowers, bioluminescent wake and plankton in the sea, sea-stack mist.

const Toon = preload("res://scripts/toon.gd")
const LandIsles = preload("res://scripts/land_isles.gd")
const Fx = preload("res://scripts/fx.gd")
const Grass = preload("res://scripts/grass.gd")
const GfxMesh = preload("res://scripts/gfx_mesh.gd")

var t := 0.0
var last_night := -1.0
var swirls: Array = []      # [MeshInstance3D, ShaderMaterial, time_left]
var swirl_mesh: ArrayMesh


static var water_noise: NoiseTexture2D


## Baked seamless fbm for the water shader (replaces per-pixel procedural
## gradient noise: the sea fragment shader was the biggest GPU cost).
static func water_noise_tex() -> NoiseTexture2D:
	if water_noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_PERLIN
		fn.seed = 7
		fn.frequency = 1.0 / 64.0
		fn.fractal_type = FastNoiseLite.FRACTAL_FBM
		fn.fractal_octaves = 3
		fn.fractal_lacunarity = 2.03
		fn.fractal_gain = 0.5
		water_noise = NoiseTexture2D.new()
		water_noise.width = 512
		water_noise.height = 512
		water_noise.seamless = true
		water_noise.generate_mipmaps = true
		water_noise.noise = fn
	return water_noise


func _ready() -> void:
	var gm = Game.main
	if gm and "water_mat" in gm and gm.water_mat:
		gm.water_mat.set_shader_parameter("noise_tex", water_noise_tex())
	if Game.has_signal("wind_called"):
		Game.connect("wind_called", _on_wind_called)
	if "wind_dir" in Game:
		wind_s = Vector3(Game.wind_dir.x, Game.wind_dir.y, Game.wind_strength)
	swirl_mesh = _swirl_mesh()
	var sh: Shader = load("res://scripts/gfx_wind.gdshader")
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = swirl_mesh
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("period", randf_range(2.8, 3.8))
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.extra_cull_margin = 4.0
		add_child(mi)
		swirls.append([mi, m, randf_range(0.0, 3.0)])


## The player called the wind: a burst of curling wind lines sweeps past the
## camera in the new direction, bigger and faster than the ambient streaks.
func _on_wind_called(dir: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := Vector3(dir.x, 0, dir.y).normalized() if dir.length() > 0.01 else Vector3.RIGHT
	var side := d.cross(Vector3.UP)
	var sh: Shader = load("res://scripts/gfx_wind.gdshader")
	var now := Time.get_ticks_msec() / 1000.0
	for i in 12:
		var mi := MeshInstance3D.new()
		mi.mesh = swirl_mesh
		var m := ShaderMaterial.new()
		m.shader = sh
		var per := randf_range(1.1, 1.5)
		m.set_shader_parameter("period", per)
		m.set_shader_parameter("width", randf_range(0.1, 0.16))
		# stagger the starts a little so the gust rolls through
		m.set_shader_parameter("phase", per - fmod(now, per) - i * 0.04)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 6.0
		add_child(mi)
		var p := cam.global_position - d * randf_range(6.0, 12.0) + side * randf_range(-10.0, 10.0)
		p.y = maxf(cam.global_position.y + randf_range(-3.0, 3.0), Game.WATER_Y + 0.8)
		mi.global_position = p
		mi.rotation = Vector3(0, atan2(-d.z, d.x) + randf_range(-0.15, 0.15), randf_range(-0.2, 0.2))
		mi.scale = Vector3.ONE * randf_range(1.2, 1.8)
		get_tree().create_timer(per * 0.98, false).timeout.connect(mi.queue_free)
	wind_s = Vector3(lerpf(wind_s.x, d.x, 0.5), lerpf(wind_s.y, d.z, 0.5), wind_s.z)


## Curly streak path: a wavy run that finishes in a loop-the-loop.
func _swirl_mesh() -> ArrayMesh:
	var pts: Array[Vector3] = []
	var n := 72
	for i in n + 1:
		var s := float(i) / n
		var p := Vector3(s * 11.0, sin(s * 7.0) * 0.45, sin(s * 4.0 + 1.0) * 0.35)
		if s > 0.62:
			var th := (s - 0.62) / 0.38 * TAU * 1.05
			p += Vector3(sin(th) * 1.3 - th * 0.35, (1.0 - cos(th)) * 1.3, 0.0)
		pts.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ta := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized()
		var tb := (pts[mini(i + 2, n)] - pts[i]).normalized()
		var sa := float(i) / n
		var sb := float(i + 1) / n
		for v in [[a, ta, sa, -1.0], [a, ta, sa, 1.0], [b, tb, sb, 1.0], [a, ta, sa, -1.0], [b, tb, sb, 1.0], [b, tb, sb, -1.0]]:
			st.set_normal(v[1])
			st.set_uv(Vector2(v[2], v[3]))
			st.add_vertex(v[0])
	return st.commit()


func _swirl_tick(delta: float, night: float, storm: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var want := (1.0 - night * 0.95) * (1.0 - storm * 0.4) * clampf(0.4 + _wind().z * 1.2, 0.0, 1.0)
	for sw in swirls:
		var mi: MeshInstance3D = sw[0]
		var m: ShaderMaterial = sw[1]
		sw[2] -= delta
		if sw[2] <= 0.0:
			# respawn one streak in front of the camera, riding the wind (+X)
			var per: float = m.get_shader_parameter("period")
			sw[2] = per
			var side := fwd.cross(Vector3.UP)
			var p := cp + fwd * randf_range(8.0, 20.0) + side * randf_range(-12.0, 12.0)
			p.y = maxf(cp.y + randf_range(-2.0, 1.5), Game.WATER_Y + 1.0)
			var w := _wind()
			# start upwind so the streak races across the view with the wind
			p -= Vector3(w.x, 0, w.y) * 5.0
			mi.global_position = p
			mi.rotation = Vector3(0, atan2(-w.y, w.x) + randf_range(-0.25, 0.25), randf_range(-0.12, 0.12))
			# restart the streak animation from its tail
			m.set_shader_parameter("phase", per - fmod(Time.get_ticks_msec() / 1000.0, per))
			mi.visible = randf() < 0.75 and want > 0.05
		m.set_shader_parameter("strength", want)


var last_flash := 0.0
var bolt: MeshInstance3D
var bolt_t := 0.0


## Storm lightning: a jagged toon bolt stabs down to the sea when main.gd flashes.
func _bolt_tick(delta: float, flash: float) -> void:
	if flash > 0.9 and last_flash < 0.5:
		var cam := get_viewport().get_camera_3d()
		if cam:
			if bolt == null:
				bolt = MeshInstance3D.new()
				var m := StandardMaterial3D.new()
				m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				m.albedo_color = Color(0.95, 0.93, 1.0)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				bolt.material_override = m
				bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(bolt)
			bolt.mesh = _bolt_mesh()
			var fwd := -cam.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
			var p := cam.global_position + fwd.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * randf_range(140.0, 260.0)
			bolt.global_position = Vector3(p.x, Game.WATER_Y, p.z)
			bolt.look_at(Vector3(cam.global_position.x, Game.WATER_Y, cam.global_position.z), Vector3.UP)
			bolt.visible = true
			bolt_t = 0.22
	last_flash = flash
	if bolt and bolt.visible:
		bolt_t -= delta
		bolt.visible = bolt_t > 0.0 and fmod(bolt_t, 0.08) > 0.025   # flicker


func _bolt_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := 120.0
	var pts: Array[Vector3] = []
	var x := 0.0
	for i in 11:
		var y := h * (1.0 - i / 10.0)
		pts.append(Vector3(x, y, 0))
		x += randf_range(-7.0, 7.0)
	var segs: Array = []
	for i in pts.size() - 1:
		segs.append([pts[i], pts[i + 1], 1.4 * (1.0 - i / 14.0)])
	# a forked branch
	var b0: Vector3 = pts[4]
	var bx := b0
	for i in 4:
		var nx := bx + Vector3(randf_range(4.0, 9.0) * (1 if randf() < 0.5 else -1), -randf_range(9.0, 13.0), 0)
		segs.append([bx, nx, 0.7])
		bx = nx
	for sg in segs:
		var a: Vector3 = sg[0]
		var c: Vector3 = sg[1]
		var w: float = sg[2]
		var s := Vector3(w, 0, 0)
		for v in [a - s, a + s, c + s, a - s, c + s, c - s]:
			st.add_vertex(v)
	return st.commit()


var was_floor := true
var fall_v := 0.0
var step_t := 0.0


## Dust puffs for Wren: a ring on hard landings, little kicks while running.
func _dust_tick(delta: float) -> void:
	if not is_instance_valid(Game.player):
		return
	var p = Game.player
	if not (p is CharacterBody3D):
		return
	if p.in_boat or p.swimming:
		was_floor = true
		return
	var on := (p as CharacterBody3D).is_on_floor()
	var v: Vector3 = p.velocity
	if not on:
		fall_v = minf(fall_v, v.y)
	elif not was_floor:
		if fall_v < -7.0:
			var n := 6 if fall_v < -13.0 else 4
			for i in n:
				var a := i * TAU / n
				Fx.dust(p.global_position + Vector3(cos(a), 0, sin(a)) * 0.35, 1, Color("efe3c8"), 0.32)
		fall_v = 0.0
	was_floor = on
	var hs := Vector2(v.x, v.z).length()
	if on and hs > 6.5:
		step_t -= delta
		if step_t <= 0.0:
			step_t = 0.26
			Fx.dust(p.global_position - Vector3(v.x, 0, v.z).normalized() * 0.3, 1, Color("efe3c8"), 0.22)


var wind_off := Vector2.ZERO
var wind_t := 0.0


## Global wind (Game.wind_dir / wind_strength, from the engine agent): sea foam
## drift every frame; grass/flower sway direction and rain slant 4x a second.
var wind_s := Vector3(1.0, 0.0, 0.5)   # smoothed (dir.x, dir.z, strength)


## Smoothed global wind (Game.wind_dir / wind_strength): eases toward the
## target so swings of the wind (storms, the late-game wind item) read as a
## turning breeze instead of a snap.
func _wind() -> Vector3:
	return wind_s


func _wind_follow(delta: float) -> void:
	var target := Vector3(1.0, 0.0, 0.5)
	if "wind_dir" in Game:
		var wd: Vector2 = Game.wind_dir
		var ws: float = Game.wind_strength if "wind_strength" in Game else 0.5
		target = Vector3(wd.x, wd.y, ws)
	var k := 1.0 - exp(-1.6 * delta)
	var d := Vector2(wind_s.x, wind_s.y).lerp(Vector2(target.x, target.y), k)
	d = d.normalized() if d.length() > 0.01 else Vector2(target.x, target.y)
	wind_s = Vector3(d.x, d.y, lerpf(wind_s.z, target.z, k))


func _wind_tick(delta: float) -> void:
	_wind_follow(delta)
	var w := _wind()
	if not is_instance_valid(Game.main):
		return
	var m = Game.main
	wind_off -= Vector2(w.x, w.y) * (0.3 + 0.6 * w.z) * delta
	if m and "water_mat" in m and m.water_mat:
		m.water_mat.set_shader_parameter("wind_off", wind_off)
	wind_t -= delta
	if wind_t > 0.0:
		return
	wind_t = 0.1
	Toon.scatter_mat().set_shader_parameter("wind", w)
	GfxMesh.set_wind(w)
	Toon.smoke_mat().set_shader_parameter("wind", w)
	Toon.set_flag_wind(w)
	var gm = Grass.material()
	if gm:
		gm.set_shader_parameter("wind", w)
	if m and "rain" in m and m.rain and m.rain.process_material is ParticleProcessMaterial:
		var pm: ParticleProcessMaterial = m.rain.process_material
		pm.direction = Vector3(w.x * (0.1 + 0.4 * w.z), -1.0, w.y * (0.1 + 0.4 * w.z))


func _process(delta: float) -> void:
	_dust_tick(delta)
	_wind_tick(delta)
	if not is_instance_valid(Game.main):
		return
	var mm = Game.main
	if mm and "flash" in mm:
		_bolt_tick(delta, float(mm.flash))
	if mm and "sky_mat" in mm and mm.sky_mat:
		_swirl_tick(delta, float(mm.sky_mat.get_shader_parameter("night")), float(mm.sky_mat.get_shader_parameter("storm")))
	t -= delta
	if t > 0.0:
		return
	t = 0.25
	if not is_instance_valid(Game.main):
		return
	var m = Game.main
	if m == null or not ("sky_mat" in m) or m.sky_mat == null:
		return
	if not LandIsles.lods.is_empty() and "sil_mat" in m and m.sil_mat:
		for l in LandIsles.lods:
			if is_instance_valid(l):
				l.material_override = m.sil_mat
				l.visible = true
		LandIsles.lods.clear()
	var night: float = float(m.sky_mat.get_shader_parameter("night"))
	var storm: float = float(m.sky_mat.get_shader_parameter("storm"))
	var glow := clampf((night - 0.25) / 0.6, 0.0, 1.0) * (1.0 - storm * 0.5)
	if absf(night + storm * 3.0 - last_night) < 0.005:
		return
	last_night = night + storm * 3.0
	if "water_mat" in m and m.water_mat:
		m.water_mat.set_shader_parameter("glow", glow)
	LandIsles.rock_mat().set_shader_parameter("glow", glow)
	Toon.scatter_mat().set_shader_parameter("glow", glow)
	Toon.set_window_glow(clampf((night - 0.1) / 0.5, 0.0, 1.0))
