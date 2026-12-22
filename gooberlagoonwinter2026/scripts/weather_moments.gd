extends Node3D
## Weather moments (living world). main.gd adds this in _ambient; it runs after
## main's sky tick each frame, reading time_of_day / weather / flash.
##   rainbow      after a shower clears in daytime: a big soft arc opposite the sun
##   dawn fog     most mornings, low fog banks roll in off the sea (05:00-08:30)
##   meteors      clear nights: frequent shooting stars, often a proper shower
##   aurora       most clear, calm nights: green/violet curtains in the north
##   lightning    storm flashes light up the cloud puffs (sky banks: sky.gdshader)
## Debug: --moment=rainbow|fog|aurora (forces one on for screenshots).

const RAINBOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float amt = 0.0;
void fragment() {
	float u = UV.y;   // 0 outer .. 1 inner edge of the band
	float hu = u * 0.78;   // red outside .. violet inside
	vec3 c = clamp(vec3(abs(hu * 6.0 - 3.0) - 1.0, 2.0 - abs(hu * 6.0 - 2.0), 2.0 - abs(hu * 6.0 - 4.0)), 0.0, 1.0);
	c = mix(vec3(1.0), c, 0.9);
	float a = sin(u * 3.14159);
	a *= smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);   // ends fade into the sea
	ALBEDO = c * a * amt * 0.8;
}
"""

const FOG_SHADER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.95, 0.92, 1.0);
uniform float amt = 0.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
varying float seed;
void vertex() {
	seed = INSTANCE_CUSTOM.x;
}
float h21(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV;
	float n = vn(uv * vec2(5.0, 2.0) + vec2(TIME * 0.03 + seed * 9.0, seed * 3.0)) * 0.6 + vn(uv * vec2(11.0, 4.0) + seed * 5.0) * 0.4;
	float side = smoothstep(0.0, 0.3, uv.x) * smoothstep(1.0, 0.7, uv.x);
	float top = 1.0 - smoothstep(0.15 + n * 0.45, 0.75 + n * 0.25, 1.0 - uv.y);
	float a = side * top * smoothstep(0.25, 0.6, n + 0.3);
	// soften where it meets the sea / islands, and fade out close to the camera
	float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float scene_z = -vp.z / vp.w;
	float soft = clamp((scene_z - (-VERTEX.z)) / 6.0, 0.0, 1.0);
	float near = smoothstep(18.0, 45.0, length(VERTEX));
	ALBEDO = col.rgb;
	ALPHA = clamp(a * soft * near * amt * 0.95, 0.0, 1.0);
}
"""

const FOG_N := 26

var rainbow: MeshInstance3D
var rainbow_mat: ShaderMaterial
var rainbow_amt := 0.0
var rainbow_left := 0.0
var fog_mi: MultiMeshInstance3D
var fog_mat: ShaderMaterial
var fog_mm: MultiMesh
var fog_amt := 0.0
var fog_seed: Array = []         # [angle, radius, drift speed, scale]
var fog_today := true
var aurora_amt := 0.0
var aurora_tonight := true
var shower_tonight := false
var last_weather := "clear"
var last_day := -1
var night_rolled := false
var horn_done := false
var aurora_p: AudioStreamPlayer
var force := ""
var day_n := 0
var prev_tod := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "WeatherMoments"
	rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--moment="):
			force = a.substr(9)
	_build_rainbow()
	_build_fog()
	aurora_p = AudioStreamPlayer.new()
	aurora_p.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "Master"
	aurora_p.volume_db = -60.0
	add_child(aurora_p)
	_roll_day()
	_roll_night()


func _roll_day() -> void:
	fog_today = rng.randf() < 0.7
	horn_done = false


func _roll_night() -> void:
	# the user wants sky events OFTEN: most clear nights get an aurora, and
	# about half of them a meteor shower on top of the usual shooting stars
	aurora_tonight = rng.randf() < 0.7
	shower_tonight = rng.randf() < 0.5


func _build_rainbow() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 64
	var r0 := 1.0
	var r1 := 0.93
	for i in seg:
		var a0 := PI * float(i) / seg
		var a1 := PI * float(i + 1) / seg
		var u0 := float(i) / seg
		var u1 := float(i + 1) / seg
		var o0 := Vector3(cos(a0), sin(a0), 0) * r0
		var o1 := Vector3(cos(a1), sin(a1), 0) * r0
		var n0 := Vector3(cos(a0), sin(a0), 0) * r1
		var n1 := Vector3(cos(a1), sin(a1), 0) * r1
		for v in [[o0, Vector2(u0, 0)], [o1, Vector2(u1, 0)], [n1, Vector2(u1, 1)], [o0, Vector2(u0, 0)], [n1, Vector2(u1, 1)], [n0, Vector2(u0, 1)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	rainbow = MeshInstance3D.new()
	rainbow.mesh = st.commit()
	var sh := Shader.new()
	sh.code = RAINBOW_SHADER
	rainbow_mat = ShaderMaterial.new()
	rainbow_mat.shader = sh
	rainbow.material_override = rainbow_mat
	rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rainbow.extra_cull_margin = 400.0
	rainbow.visible = false
	add_child(rainbow)


func _build_fog() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.center_offset = Vector3(0, 0.5, 0)
	fog_mm = MultiMesh.new()
	fog_mm.transform_format = MultiMesh.TRANSFORM_3D
	fog_mm.use_custom_data = true
	fog_mm.mesh = q
	fog_mm.instance_count = FOG_N
	for i in FOG_N:
		fog_seed.append(Vector4(rng.randf() * TAU, rng.randf_range(50.0, 170.0), rng.randf_range(0.01, 0.025) * (1.0 if i % 2 else -1.0), rng.randf_range(0.8, 1.4)))
		fog_mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	var sh := Shader.new()
	sh.code = FOG_SHADER
	fog_mat = ShaderMaterial.new()
	fog_mat.shader = sh
	fog_mat.render_priority = 2   # after the (transparent) sea, or it paints over the banks
	fog_mi = MultiMeshInstance3D.new()
	fog_mi.multimesh = fog_mm
	fog_mi.material_override = fog_mat
	fog_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fog_mi.custom_aabb = AABB(Vector3(-200, -5, -200), Vector3(400, 40, 400))
	fog_mi.visible = false
	add_child(fog_mi)


func _process(delta: float) -> void:
	var m = Game.main
	if m == null or m.sky_mat == null:
		return
	var tod: float = m.time_of_day
	var w: String = m.weather
	var cam := get_viewport().get_camera_3d()
	var cp: Vector3 = cam.global_position if cam else Vector3.ZERO
	# new day / new night rolls
	if tod < prev_tod - 12.0:
		day_n += 1
	if prev_tod < 4.0 and tod >= 4.0:
		_roll_day()
	if prev_tod < 19.0 and tod >= 19.0:
		_roll_night()
	prev_tod = tod
	var clear: bool = w == "clear" and m.weather_amt < 0.15
	var in_dungeon: bool = Game.player != null and is_instance_valid(Game.player) and Game.player.global_position.y > 120.0
	# ---------------------------------------------------------------- rainbow
	if last_weather == "rain" and w == "clear" and tod > 7.0 and tod < 17.5:
		rainbow_left = rng.randf_range(60.0, 90.0)
		Sfx.play("chime", 0.0, -10.0)
	last_weather = w
	if force == "rainbow":
		rainbow_left = maxf(rainbow_left, 10.0)
	rainbow_left = maxf(0.0, rainbow_left - delta)
	var rb_t := 1.0 if rainbow_left > 12.0 else rainbow_left / 12.0
	if w == "storm" or tod > 18.5 or tod < 6.5:
		rb_t = 0.0
	rainbow_amt = move_toward(rainbow_amt, rb_t * clampf(1.0 - m.weather_amt * 1.5, 0.0, 1.0), delta * (0.12 if rb_t > rainbow_amt else 0.25))
	if force == "rainbow":
		rainbow_amt = 1.0
	rainbow.visible = rainbow_amt > 0.01 and not in_dungeon
	if rainbow.visible:
		rainbow_mat.set_shader_parameter("amt", rainbow_amt)
		# centred on the antisolar point: opposite the sun's azimuth, 42 deg radius
		var sd: Vector3 = m.sun.global_transform.basis.z   # toward the sun
		var anti := Vector3(-sd.x, 0, -sd.z)
		anti = anti.normalized() if anti.length() > 0.01 else Vector3.FORWARD
		var dist := 330.0
		var rad := dist * tan(deg_to_rad(42.0))
		var sun_el := asin(clampf(sd.y, -1.0, 1.0))
		# (a real bow sinks as the sun climbs; keep at least half of it showing)
		var drop := minf(tan(maxf(sun_el, 0.0)) * dist, rad * 0.5)
		rainbow.global_position = Vector3(cp.x, Game.WATER_Y, cp.z) + anti * dist - Vector3(0, drop, 0)
		rainbow.global_basis = Basis.looking_at(-anti, Vector3.UP).scaled(Vector3.ONE * rad)
	# ---------------------------------------------------------------- dawn fog
	var f := smoothstep(4.4, 5.6, tod) * (1.0 - smoothstep(7.4, 8.8, tod))
	if not fog_today or w == "storm":
		f = 0.0
	if force == "fog":
		f = 1.0
	fog_amt = move_toward(fog_amt, f, delta * 0.08 if force == "" else 1.0)
	fog_mi.visible = fog_amt > 0.01 and not in_dungeon
	if fog_mi.visible:
		if fog_amt > 0.5 and not horn_done:
			horn_done = true
			Sfx.play("foghorn", 0.02, -18.0)
		var dawn := Color(1.0, 0.86, 0.80).lerp(Color(0.96, 0.97, 1.0), smoothstep(6.0, 8.0, tod))
		var fc: Color = m.env.fog_light_color
		fog_mat.set_shader_parameter("col", dawn.lerp(fc, 0.3))
		fog_mat.set_shader_parameter("amt", fog_amt)
		var wd: Vector2 = Game.wind_dir if "wind_dir" in Game else Vector2(1, 0)
		var tt := Time.get_ticks_msec() / 1000.0
		fog_mi.global_position = Vector3(cp.x, 0, cp.z)   # instances are camera-relative (keeps the AABB on screen)
		for i in FOG_N:
			var s: Vector4 = fog_seed[i]
			var a := s.x + tt * s.z * 0.2
			# banks drift with the wind and roll inward toward the camera as fog builds
			var r := s.y * (1.15 - 0.3 * fog_amt)
			var p := Vector3(cos(a) * r + wd.x * fmod(tt * 1.5 + i * 13.0, 40.0), Game.WATER_Y - 0.5, sin(a) * r + wd.y * fmod(tt * 1.5 + i * 13.0, 40.0))
			var sc := s.w
			# face the camera (turn about +Y only); the bank is a soft painted card
			var yaw := atan2(-p.x, -p.z)
			fog_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(70.0 * sc, 11.0 * sc, 1.0)), p))
		m.env.fog_density += 0.0025 * fog_amt
	# ---------------------------------------------------------------- night sky
	var night: float = m.sky_mat.get_shader_parameter("night")
	var calm: bool = not ("wind_strength" in Game) or float(Game.wind_strength) < 0.8
	var au_t := 0.0
	if aurora_tonight and clear and calm and night > 0.6:
		au_t = 1.0
	if force == "aurora":
		au_t = 1.0
	aurora_amt = move_toward(aurora_amt, au_t, delta * (0.04 if force == "" else 1.0))
	m.sky_mat.set_shader_parameter("aurora", aurora_amt)
	var rate := 0.55
	var slot := 7.0
	if clear and night > 0.5:
		rate = 0.8
		slot = 3.5 if shower_tonight else 5.0
	elif w != "clear":
		rate = 0.25
	m.sky_mat.set_shader_parameter("meteor_rate", rate)
	m.sky_mat.set_shader_parameter("meteor_slot", slot)
	_aurora_sound()
	# ---------------------------------------------------------------- lightning
	if m.cloud_mat:
		var fl: float = m.flash
		if fl > 0.01:
			m.cloud_mat.emission_enabled = true
			m.cloud_mat.emission = Color(0.85, 0.9, 1.0)
			m.cloud_mat.emission_energy_multiplier = fl * 2.2
		elif m.cloud_mat.emission_enabled:
			m.cloud_mat.emission_energy_multiplier = 0.0
			m.cloud_mat.emission_enabled = false


func _aurora_sound() -> void:
	if aurora_p.stream == null:
		if Sfx.has_sound("aurora_loop"):
			aurora_p.stream = Sfx._streams.get("aurora_loop")
		else:
			return
	var want := aurora_amt > 0.05
	if want and not aurora_p.playing:
		aurora_p.play()
	elif not want and aurora_p.playing:
		aurora_p.stop()
	aurora_p.volume_db = linear_to_db(maxf(aurora_amt, 0.001)) - 17.0
