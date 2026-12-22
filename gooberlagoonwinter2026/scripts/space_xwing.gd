extends Node3D
## TINY X-WING STARFIGHTER ("RED-GOOBER 5") & THE GOOBER SOLAR SYSTEM:
##   - Parked on a glowing sci-fi launchpad on Gullhaven's central-NW meadow right outside Wren's House!
##   - Boarding blasts you straight into starry Orbit (y = 2600 m) inside a twinkling Deep-Space
##     Starfield & Nebula Sky-Dome overlooking 3 planets:
##       1. AQUA GOOBER (your home all-water archipelago planet — return anytime!)
##       2. ASTEROID B-613 (The Little Prince spherical 360-degree central-gravity planet!)
##       3. TATOO-HOTH-ENDOR PRIME (Stitched-together 5-biome Star Wars planet + Cantina!)
##   - Plus an orbiting Mini Death-Orb ("The Goober Star") with a blastable Thermal Exhaust Port!

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")
const PrinceScript = preload("res://scripts/space_prince.gd")
const GalaxyScript = preload("res://scripts/space_galaxy.gd")

const SPACE_Y := 2600.0
const AQUA_POS := Vector3(0.0, 2505.0, 0.0)
const ORBIT_ENTRY := Vector3(0.0, 2608.0, 58.0)
const GOOBER_STAR_POS := Vector3(415.0, 2705.0, -260.0)

const WHITE := Color("f6f2e8")
const CRIMSON := Color("df3632")
const CYAN := Color("66eeff")
const GOLD := Color("ffd23f")
const ION_PINK := Color("ff6cb8")
const DARK := Color("1c202e")

var prince_planet: Node3D
var galaxy_planet: Node3D
var pad_world := Vector3.ZERO

# Space environment dome & celestial bodies
var space_dome: Node3D
var aqua_globe: Node3D
var goober_star: Node3D
var gs_port: MeshInstance3D
var gs_hp := 6
var gs_blown := false

# Tiny X-Wing starfighter craft + animated S-foils & ion engines
var ship_node: Node3D
var craft_root: Node3D
var sfoils: Array = []              # [Node3D wing, target_open_deg]
var engines: Node3D
var lasers: Array = []              # [{node, pos, vel, life}]

# State machine: "" (parked) | "liftoff" | "orbit" | "reentry"
var mode := ""
var phase_t := 0.0
var cam_heading := 0.0
var ship_pitch := 0.0
var ship_bank := 0.0
var cam_speed := 0.0
var cam_len := 11.0
var cam_fov := 76.0
var cam_pitch := -0.14
var roll_t := 0.0
var fire_cd := 0.0
var foil_open := 0.0
var nearest_planet := ""
var t := 0.0

# HUD & Audio
var _hud: CanvasLayer
var _hud_top: Label
var _hud_land: Label
var _hud_bot: Label
var _sfx: AudioStreamPlayer
var _wavs: Dictionary = {}


func _ready() -> void:
	name = "GooberSolarSystem"
	set_meta("no_cull", true)
	add_to_group("chart_marker")
	pad_world = Game.cell_center(0, 4) + Vector3(-14.0, 2.2, -12.0)

	# Build Gullhaven Launchpad + Parked Tiny X-Wing!
	_build_gullhaven_launchpad()
	_build_tiny_xwing()
	# Build Deep-Space Starfield Dome + Aqua Goober Water-World + Mini Death-Orb!
	_build_space_environment()
	# Spawn the two visitable planets in the Goober Solar System!
	prince_planet = PrinceScript.new()
	prince_planet.xwing_mgr = self
	add_child(prince_planet)
	galaxy_planet = GalaxyScript.new()
	galaxy_planet.xwing_mgr = self
	add_child(galaxy_planet)

	_build_hud()
	_build_audio()


func _exit_tree() -> void:
	if _hud and is_instance_valid(_hud):
		_hud.queue_free()


func chart_markers() -> Array:
	return [{"pos": pad_world, "kind": "star", "color": ION_PINK, "label": "Tiny X-Wing Launchpad (Space!)"}]


# =================================================================== Gullhaven pad & Tiny X-Wing

func _build_gullhaven_launchpad() -> void:
	var pd := Node3D.new()
	pd.name = "GullhavenSpacePad"
	pd.position = pad_world
	add_child(pd)
	Toon.solid(pd, Toon.cyl_mesh(5.2, 5.8, 0.45, 8), Color("687488"), Vector3(0, 0.22, 0))
	var ring := Toon.add_mesh(pd, Toon.torus_mesh(4.3, 4.7), CYAN, Vector3(0, 0.48, 0), Vector3.ZERO, false)
	ring.material_override = Toon.mat(CYAN, false, 1.9)
	for k in 4:
		var a := float(k) * PI * 0.5 + PI * 0.25
		var b := Toon.ball(pd, 0.28, ION_PINK if k % 2 == 0 else CYAN, Vector3(cos(a) * 5.0, 0.72, sin(a) * 5.0), Vector3.ONE, false)
		b.material_override = Toon.mat(ION_PINK if k % 2 == 0 else CYAN, false, 2.2)
	Toon.sign_label(pd, "RED-GOOBER 5 (ORBIT LAUNCH)", Vector3(0, 4.6, 0), 38, CYAN)


func _build_tiny_xwing() -> void:
	ship_node = Node3D.new()
	ship_node.name = "TinyXWing"
	ship_node.position = pad_world + Vector3(0, 0.55, 0)
	add_child(ship_node)

	craft_root = Node3D.new()
	ship_node.add_child(craft_root)

	# Adorable chunky-sleek Wind Waker Tiny X-Wing Starfighter (facing +Z!)
	Toon.box(craft_root, Vector3(1.12, 0.82, 3.8), WHITE, Vector3(0, 0.85, -0.1))
	Toon.cyl(craft_root, 0.14, 0.56, 2.2, WHITE, Vector3(0, 0.82, 2.85), Vector3(90, 0, 0), true, 8)
	# Iconic crimson Rebel racing stripes along nose & fuselage!
	Toon.box(craft_root, Vector3(1.16, 0.18, 2.6), CRIMSON, Vector3(0, 0.86, 0.7), Vector3.ZERO, false)
	# Clear bubble starfighter canopy + tiny Astro-Goober R2 dome droid whistling behind Wren!
	var canopy := Toon.box(craft_root, Vector3(0.76, 0.50, 1.35), CYAN, Vector3(0, 1.38, 0.40), Vector3(-14, 0, 0), false)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.albedo_color = Color(0.55, 0.94, 1.0, 0.50)
	canopy.material_override = cm
	Toon.ball(craft_root, 0.30, Color("2e6ad8"), Vector3(0, 1.35, -0.68), Vector3.ONE, false)
	Toon.ball(craft_root, 0.08, CRIMSON, Vector3(0, 1.48, -0.42), Vector3.ONE, false)

	# 4 Articulated S-Foils (smoothly open into iconic X shape on liftoff!)
	sfoils.clear()
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(sx * 0.52, 0.85 + sy * 0.18, -0.75)
			craft_root.add_child(w)
			Toon.box(w, Vector3(2.55, 0.13, 1.05), WHITE, Vector3(sx * 1.28, 0, 0))
			Toon.box(w, Vector3(1.2, 0.15, 0.45), CRIMSON, Vector3(sx * 1.1, 0, 0.1), Vector3.ZERO, false)
			# Cylindrical ion intake + glowing crimson wingtip laser cannon!
			Toon.cyl(w, 0.24, 0.26, 1.25, Color("9aa6b8"), Vector3(sx * 0.32, sy * 0.14, -0.35), Vector3(90, 0, 0), false, 8)
			Toon.cyl(w, 0.07, 0.08, 1.85, Color("cfd6e4"), Vector3(sx * 2.52, 0, 0.65), Vector3(90, 0, 0), false, 6)
			var tip := Toon.ball(w, 0.11, CRIMSON, Vector3(sx * 2.52, 0, 1.62), Vector3.ONE, false)
			tip.material_override = Toon.mat(CRIMSON, false, 2.4)
			var open_deg: float = float(sy) * float(sx) * 19.0
			sfoils.append([w, open_deg])

	# Quad glowing pink-orange ion engine thruster plumes!
	engines = Node3D.new()
	engines.position = Vector3(0, 0.85, -1.95)
	for sx in [-0.72, 0.72]:
		for sy in [-0.28, 0.28]:
			var cone := Toon.cyl(engines, 0.0, 0.22, 1.8, ION_PINK, Vector3(sx, sy, -0.85), Vector3(-90, 0, 0), false, 8)
			cone.material_override = Toon.mat(ION_PINK, false, 2.8)
	engines.visible = false
	craft_root.add_child(engines)

	var trig := XWingInteract.new()
	trig.position = Vector3(0, 1.4, 0)
	trig.prompt_text = "Launch Tiny X-Wing!"
	trig.interact_radius = 5.4
	trig.on_use = start_orbital_launch
	ship_node.add_child(trig)


# =================================================================== Deep-Space Dome, Aqua Goober & Goober Star

func _build_space_environment() -> void:
	# Massive starry deep-space inverted dome wrapping the Goober Solar System!
	space_dome = Node3D.new()
	space_dome.name = "DeepSpaceDome"
	space_dome.position = Vector3(0, SPACE_Y, 0)
	space_dome.visible = false
	add_child(space_dome)

	var sky := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 920.0
	sm.height = 1840.0
	sm.radial_segments = 24
	sm.rings = 16
	sky.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.albedo_color = Color("050816")
	sky.material_override = mat
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	space_dome.add_child(sky)

	# 220 brilliant twinkling stars & glowing pastel nebula bands inside the Deep-Space Dome!
	var rng := RandomNumberGenerator.new()
	rng.seed = 202604
	var star_cols := [Color("ffffff"), Color("ffe89c"), Color("8ef0ff"), Color("ffb3e6")]
	for i in 220:
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		var sr := rng.randf_range(1.6, 4.6)
		var st := Toon.ball(space_dome, sr, star_cols[i % star_cols.size()], dir * 820.0, Vector3.ONE, false)
		var smat := Toon.mat(star_cols[i % star_cols.size()], false, 2.8).duplicate() as StandardMaterial3D
		smat.disable_fog = true
		st.material_override = smat
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for j in 10:
		var nd := Vector3(cos(float(j) * 0.72), sin(float(j) * 1.1) * 0.42, sin(float(j) * 0.72)).normalized()
		var nb := Toon.ball(space_dome, 110.0, Color("6c32b8") if j % 2 == 0 else Color("1d80b8"), nd * 780.0, Vector3(1.9, 0.55, 1.0), false)
		var nm := StandardMaterial3D.new()
		nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nm.disable_fog = true
		nm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		nm.albedo_color = Color(0.55, 0.24, 0.88, 0.24) if j % 2 == 0 else Color(0.16, 0.65, 0.90, 0.22)
		nb.material_override = nm
		nb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# --- PLANET 1: AQUA GOOBER (Home All-Water Archipelago Planet!) ---
	aqua_globe = Node3D.new()
	aqua_globe.name = "AquaGooberPlanet"
	aqua_globe.position = AQUA_POS
	add_child(aqua_globe)
	Toon.ball(aqua_globe, 52.0, Color("1d7ad8"), Vector3.ZERO, Vector3.ONE, false)
	# Tiny green archipelago islands & swirling white clouds dotting the water globe!
	for k in 14:
		var a := float(k) * 1.7
		var lat := sin(float(k) * 0.9) * 0.72
		var dir := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat)).normalized()
		Toon.ball(aqua_globe, 4.2 + float(k % 3) * 1.8, Color("54b848"), dir * 51.0, Vector3(1.2, 0.45, 1.2), false)
	for c in 8:
		var ca := float(c) * TAU / 8.0
		Toon.ball(aqua_globe, 7.5, WHITE, Vector3(cos(ca) * 55.5, sin(ca * 2.0) * 18.0, sin(ca) * 55.5), Vector3(1.5, 0.35, 1.0), false)
	var aring := Toon.add_mesh(aqua_globe, Toon.torus_mesh(62.0, 64.5), CYAN, Vector3.ZERO, Vector3(15, 0, 10), false)
	aring.material_override = Toon.mat(CYAN, false, 1.6)
	Toon.sign_label(aqua_globe, "AQUA GOOBER (HOME WORLD)", Vector3(0, 68.0, 0), 76, CYAN)

	# --- BONUS SPACE BOSS: THE GOOBER STAR (Mini Death-Orb with Blastable Exhaust Port!) ---
	goober_star = Node3D.new()
	goober_star.name = "TheGooberStar"
	goober_star.position = GOOBER_STAR_POS
	add_child(goober_star)
	Toon.ball(goober_star, 28.0, Color("8a94a6"), Vector3.ZERO, Vector3.ONE, true)
	Toon.add_mesh(goober_star, Toon.torus_mesh(27.6, 28.8), DARK, Vector3.ZERO, Vector3.ZERO, false)
	# Concave glowing green superlaser dish!
	var dish := Toon.cyl(goober_star, 9.5, 9.5, 1.6, Color("4a5466"), Vector3(-16.0, 12.0, 18.0), Vector3(42, -40, 0), false, 16)
	var laser_eye := Toon.ball(goober_star, 2.8, Color("66ff66"), Vector3(-16.5, 12.5, 18.8), Vector3.ONE, false)
	laser_eye.material_override = Toon.mat(Color("66ff66"), false, 2.4)
	# Glowing red-gold THERMAL EXHAUST PORT target!
	gs_port = Toon.ball(goober_star, 4.2, CRIMSON, Vector3(0, 28.4, 0), Vector3(1.2, 0.65, 1.2), false)
	gs_port.material_override = Toon.mat(CRIMSON, false, 2.8)
	Toon.sign_label(goober_star, "THE GOOBER STAR (BLAST RED PORT!)", Vector3(0, 38.0, 0), 58, CRIMSON)


# =================================================================== HUD & audio

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	_hud.visible = false
	add_child(_hud)
	var tp := PanelContainer.new()
	tp.anchor_left = 0.5
	tp.anchor_right = 0.5
	tp.offset_left = -330
	tp.offset_right = 330
	tp.offset_top = 14
	tp.offset_bottom = 66
	tp.add_theme_stylebox_override("panel", UI.panel(Color("0a1024"), CYAN, 12))
	_hud.add_child(tp)
	_hud_top = Label.new()
	_hud_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_top.add_theme_font_size_override("font_size", 15)
	_hud_top.add_theme_color_override("font_color", GOLD)
	tp.add_child(_hud_top)

	_hud_land = Label.new()
	_hud_land.anchor_left = 0.5
	_hud_land.anchor_right = 0.5
	_hud_land.anchor_top = 0.72
	_hud_land.anchor_bottom = 0.72
	_hud_land.offset_left = -260
	_hud_land.offset_right = 260
	_hud_land.offset_top = -22
	_hud_land.offset_bottom = 22
	_hud_land.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_land.add_theme_font_size_override("font_size", 22)
	_hud_land.add_theme_color_override("font_color", CYAN)
	_hud_land.add_theme_constant_override("outline_size", 6)
	_hud_land.add_theme_color_override("font_outline_color", Color("060a18"))
	_hud.add_child(_hud_land)

	var bp := PanelContainer.new()
	bp.anchor_left = 0.5
	bp.anchor_right = 0.5
	bp.anchor_top = 1.0
	bp.anchor_bottom = 1.0
	bp.offset_left = -320
	bp.offset_right = 320
	bp.offset_top = -54
	bp.offset_bottom = -14
	bp.add_theme_stylebox_override("panel", UI.panel(Color("0a1024"), ION_PINK, 10))
	_hud.add_child(bp)
	_hud_bot = Label.new()
	_hud_bot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hud_bot.add_theme_font_size_override("font_size", 12)
	_hud_bot.add_theme_color_override("font_color", WHITE)
	_hud_bot.text = "Fly: Move  |  Hyper-Boost: Sprint  |  Barrel Roll: Roll  |  Quad Lasers: Attack  |  Land: Interact  |  Nav: 1/2/3"
	bp.add_child(_hud_bot)


func _build_audio() -> void:
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_wavs["launch"] = _synth_launch()
	_wavs["laser"] = _synth_laser()
	_wavs["boom"] = _synth_boom()


func _play_sfx(key: String, db: float = -3.0) -> void:
	if _sfx and _wavs.has(key):
		_sfx.stream = _wavs[key]
		_sfx.volume_db = db
		_sfx.pitch_scale = randf_range(0.95, 1.06)
		_sfx.play()


func _pcm_wav(samples: PackedFloat32Array, sr: int = 22050) -> AudioStreamWAV:
	var raw := PackedByteArray()
	raw.resize(samples.size() * 2)
	for i in samples.size():
		raw.encode_s16(i * 2, clampi(int(samples[i] * 32767.0), -32767, 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = false
	w.data = raw
	return w


func _synth_launch() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 1.6)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8801
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		ph += TAU * lerpf(160.0, 920.0, u * u) / sr
		lp += 0.25 * (rng.randf_range(-1.0, 1.0) - lp)
		out[i] = clampf((lp * 0.65 + sin(ph) * 0.45) * minf(1.0, u * 8.0) * minf(1.0, (1.0 - u) * 5.0), -0.95, 0.95)
	return _pcm_wav(out, sr)


func _synth_laser() -> AudioStreamWAV:
	# Iconic Star Wars pew-pew descending laser zap!
	var sr := 22050
	var n := int(sr * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	var ph := 0.0
	for i in n:
		var u := float(i) / float(n)
		var f := lerpf(1950.0, 260.0, pow(u, 0.55))
		ph += TAU * f / sr
		out[i] = clampf((sin(ph) * 0.6 + sin(ph * 2.0) * 0.3) * exp(-u * 5.5), -0.95, 0.95)
	return _pcm_wav(out, sr)


func _synth_boom() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 1.1)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8803
	var lp := 0.0
	var ph := 0.0
	for i in n:
		var tt := float(i) / sr
		ph += TAU * (110.0 * exp(-tt * 7.0) + 32.0) / sr
		lp += 0.20 * (rng.randf_range(-1.0, 1.0) - lp)
		out[i] = clampf(sin(ph) * exp(-tt * 3.5) * 0.8 + lp * exp(-tt * 4.5) * 0.6, -0.95, 0.95)
	return _pcm_wav(out, sr)


# =================================================================== launch, orbit flight & planet landings

func start_orbital_launch() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or mode != "":
		return
	if p.get("plane_ref") != null or p.get("zip_ref") != null or p.get("vehicle_ref") != null or p.in_boat:
		return
	mode = "liftoff"
	phase_t = 0.0
	p.vehicle_ref = self
	p.state = "normal"
	p.velocity = Vector3.ZERO
	engines.visible = true
	_play_sfx("launch", -1.5)
	Fx.dust(pad_world, 16, WHITE, 1.0)
	Fx.sparks(pad_world + Vector3(0, 1.0, 0), ION_PINK, 18)
	Game.hud.toast("Lock S-foils in attack position! Launching into ORBIT!!", 3.0)


func launch_from_planet(from_world: Vector3) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	mode = "orbit"
	p.vehicle_ref = self
	p.state = "normal"
	p.velocity = Vector3.ZERO
	p.global_transform.basis = Basis.IDENTITY
	ship_node.visible = true
	ship_node.position = from_world
	cam_heading = PI
	ship_pitch = 0.0
	ship_bank = 0.0
	foil_open = 1.0
	engines.visible = true
	space_dome.visible = true
	_hud.visible = true
	_play_sfx("launch", -3.0)
	Game.hud.toast("Back in the Goober Solar System! Fly to any planet or press 1/2/3 to steer!", 3.2)


func _enter_orbit(p: CharacterBody3D) -> void:
	mode = "orbit"
	phase_t = 0.0
	ship_node.position = ORBIT_ENTRY
	cam_heading = PI
	ship_pitch = 0.0
	ship_bank = 0.0
	foil_open = 1.0
	space_dome.visible = true
	_hud.visible = true
	Game.hud.toast("WELCOME TO OUTER SPACE!! Visit Asteroid B-613, Tatoo-Hoth-Endor Prime, or return to Aqua Goober!", 4.5)


func _return_to_gullhaven(p: CharacterBody3D) -> void:
	mode = ""
	p.vehicle_ref = null
	p.state = "normal"
	p.velocity = Vector3.ZERO
	p.global_transform.basis = Basis.IDENTITY
	space_dome.visible = false
	_hud.visible = false
	engines.visible = false
	foil_open = 0.0
	ship_node.visible = true
	ship_node.position = pad_world + Vector3(0, 0.55, 0)
	ship_node.rotation = Vector3.ZERO
	craft_root.rotation = Vector3.ZERO
	p.global_position = pad_world + Vector3(5.8, 1.0, 0.0)
	p.last_safe = p.global_position
	for h in get_tree().get_nodes_in_group("coop_helper"):
		if is_instance_valid(h) and h is Node3D:
			(h as Node3D).global_position = pad_world + Vector3(5.8 + randf_range(-2.0, 2.0), 1.0, randf_range(-2.0, 2.0))
	if Music and Music.force_track in ["little_prince", "space_cantina"]:
		Music.force_track = ""
	Game.hud.toast("Touchdown back on Gullhaven! Welcome home, Star Pilot!", 3.0)


func drive_player(p: CharacterBody3D, delta: float) -> void:
	if mode == "liftoff":
		phase_t += delta
		var k := clampf(phase_t / 1.9, 0.0, 1.0)
		foil_open = move_toward(foil_open, 1.0, delta * 1.4)
		ship_node.position = pad_world + Vector3(0, 0.55 + pow(k, 2.3) * 260.0, 0)
		craft_root.rotation = Vector3(-lerpf(0.0, PI * 0.48, minf(1.0, k * 2.2)), 0, 0)
		cam_heading = 0.0
		cam_speed = 90.0 * k
		cam_fov = 76.0 + 18.0 * k
		p.global_position = craft_root.to_global(Vector3(0, 0.9, 0.25))
		if k >= 1.0:
			_enter_orbit(p)
		return

	if mode != "orbit":
		return

	var can: bool = Game.can_act() and (Game.hud == null or not (Game.hud.title_open or Game.hud.menu_open or Game.hud.map_open or Game.hud.dialog_active))
	var mv := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if can else Vector2.ZERO
	var boost: bool = can and Input.is_action_pressed("sprint")
	var firing: bool = can and (Input.is_action_pressed("attack") or Input.is_action_pressed("fire"))
	if can and Input.is_action_just_pressed("roll") and roll_t <= 0.0:
		roll_t = 0.52

	# Quick-Nav Autopilot aim (Keys 1 = Aqua Goober, 2 = Little Prince, 3 = Star Wars Planet)
	var nav_tgt := Vector3.INF
	if can and Input.is_key_pressed(KEY_1):
		nav_tgt = AQUA_POS
	elif can and Input.is_key_pressed(KEY_2):
		nav_tgt = PrinceScript.PLANET_CENTER
	elif can and Input.is_key_pressed(KEY_3):
		nav_tgt = GalaxyScript.GALAXY_CENTER
	if nav_tgt != Vector3.INF:
		var to := (nav_tgt - ship_node.position).normalized()
		cam_heading = lerp_angle(cam_heading, atan2(to.x, to.z), clampf(delta * 5.0, 0.0, 1.0))
		ship_pitch = lerpf(ship_pitch, clampf(asin(clampf(to.y, -0.85, 0.85)), -0.95, 0.95), clampf(delta * 5.0, 0.0, 1.0))
	else:
		cam_heading -= mv.x * 2.1 * delta
		var py := mv.y
		if bool(Game.settings.get("invert_y", false)):
			py = -py
		if absf(py) > 0.12:
			ship_pitch = clampf(ship_pitch + py * 1.65 * delta, -1.05, 1.05)
		else:
			ship_pitch = lerpf(ship_pitch, 0.0, clampf(delta * 1.2, 0.0, 1.0))

	ship_bank = lerpf(ship_bank, clampf(mv.x * 0.85, -0.9, 0.9), clampf(delta * 6.0, 0.0, 1.0))
	var spd := 142.0 if boost else 68.0
	var vel_dir := Vector3(sin(cam_heading) * cos(ship_pitch), sin(ship_pitch), cos(cam_heading) * cos(ship_pitch)).normalized()
	ship_node.position += vel_dir * spd * delta
	# Keep softly inside the 800 m solar system radius
	var rel_c := ship_node.position - Vector3(0, SPACE_Y, 0)
	if rel_c.length() > 740.0:
		ship_node.position = Vector3(0, SPACE_Y, 0) + rel_c.normalized() * 740.0

	roll_t = maxf(0.0, roll_t - delta)
	var roll_extra := (1.0 - roll_t / 0.52) * TAU if roll_t > 0.0 else 0.0
	ship_node.rotation = Vector3(0, cam_heading, 0)
	craft_root.rotation = Vector3(-ship_pitch, 0, -ship_bank + roll_extra)
	engines.scale = Vector3(1, 1, 1.8 if boost else 0.95)
	cam_speed = spd
	cam_fov = lerpf(cam_fov, 90.0 if boost else 76.0, clampf(delta * 6.0, 0.0, 1.0))
	cam_pitch = clampf(-0.14 + ship_pitch * 0.4, -0.55, 0.35)
	p.global_position = craft_root.to_global(Vector3(0, 0.9, 0.25))
	p.model.rotation.y = cam_heading

	# Quad Wingtip Laser Cannons!
	fire_cd = maxf(0.0, fire_cd - delta)
	if firing and fire_cd <= 0.0:
		_fire_quad_lasers(vel_dir)

	# Check proximity to all 3 planets for instant one-button landing!
	var d_aqua := ship_node.position.distance_to(AQUA_POS)
	var d_prince := ship_node.position.distance_to(PrinceScript.PLANET_CENTER)
	var d_galaxy := ship_node.position.distance_to(GalaxyScript.GALAXY_CENTER)
	nearest_planet = ""
	if d_aqua < 135.0:
		nearest_planet = "aqua"
		_hud_land.text = "%s  RETURN TO GOOBER LAGOON (AQUA GOOBER)!" % Game.btn("interact")
	elif d_prince < 92.0:
		nearest_planet = "prince"
		_hud_land.text = "%s  LAND ON ASTEROID B-613 (THE LITTLE PRINCE)!" % Game.btn("interact")
	elif d_galaxy < 195.0:
		nearest_planet = "galaxy"
		_hud_land.text = "%s  LAND ON TATOO-HOTH-ENDOR PRIME (CANTINA)!" % Game.btn("interact")
	else:
		_hud_land.text = ""

	_hud_top.text = "RED-GOOBER 5  |  [1] Home: %dm  |  [2] B-613: %dm  |  [3] Star Wars: %dm" % [int(d_aqua), int(d_prince), int(d_galaxy)]

	if can and nearest_planet != "" and Game.pressed("interact"):
		land_on_planet(nearest_planet, p)


func land_on_planet(which: String, p: CharacterBody3D) -> void:
	match which:
		"aqua":
			_return_to_gullhaven(p)
		"prince":
			mode = "landed_prince"
			_hud.visible = false
			ship_node.visible = false
			space_dome.visible = true
			prince_planet.call("land_player", p)
		"galaxy":
			mode = "landed_galaxy"
			_hud.visible = false
			ship_node.visible = false
			space_dome.visible = true
			galaxy_planet.call("land_player", p)


func _fire_quad_lasers(dir: Vector3) -> void:
	fire_cd = 0.14
	_play_sfx("laser", -4.0)
	for entry in sfoils:
		var w: Node3D = entry[0]
		var sp := w.to_global(Vector3(signf(w.position.x) * 2.52, 0, 1.7))
		var b := MeshInstance3D.new()
		b.mesh = Toon.box_mesh(Vector3(0.22, 0.22, 3.2))
		b.material_override = Toon.mat(CRIMSON, false, 3.0)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
		b.global_position = sp
		b.look_at(sp + dir * 20.0, Vector3.UP)
		lasers.append({"node": b, "pos": sp, "vel": dir * 280.0, "life": 1.6})


# =================================================================== process

func _process(delta: float) -> void:
	t += delta
	# Keep Deep-Space Dome centered & toggle atmospheric distance fog cleanly off while in outer space!
	var p = Game.player
	if p != null and is_instance_valid(p):
		var in_space := (p as Node3D).global_position.y > 1500.0
		space_dome.visible = in_space
		if in_space:
			space_dome.position = (p as Node3D).global_position
		if Game.main != null and "env" in Game.main and Game.main.env != null:
			var we_env: Environment = Game.main.env
			if in_space and we_env.fog_enabled:
				we_env.fog_enabled = false
			elif not in_space and not we_env.fog_enabled:
				we_env.fog_enabled = true
	# Rotate Aqua Goober & Goober Star majestically!
	if is_instance_valid(aqua_globe):
		aqua_globe.rotation.y += delta * 0.08
	if is_instance_valid(goober_star) and not gs_blown:
		goober_star.rotation.y += delta * 0.15
	# Animate S-foils smoothly!
	for entry in sfoils:
		var w: Node3D = entry[0]
		var deg: float = float(entry[1]) * foil_open
		w.rotation_degrees.z = lerpf(w.rotation_degrees.z, deg, clampf(delta * 8.0, 0.0, 1.0))
	# Tick Quad Lasers -> blast The Goober Star's glowing Thermal Exhaust Port!
	for i in range(lasers.size() - 1, -1, -1):
		var l: Dictionary = lasers[i]
		l["life"] = float(l["life"]) - delta
		var np: Vector3 = l["pos"] + l["vel"] * delta
		l["pos"] = np
		var ln: Node3D = l["node"]
		ln.global_position = np
		var hit := false
		if not gs_blown and is_instance_valid(gs_port) and np.distance_to(gs_port.global_position) < 9.5:
			hit = true
			gs_hp -= 1
			Fx.sparks(gs_port.global_position, GOLD, 16)
			if gs_hp <= 0:
				gs_blown = true
				goober_star.visible = false
				_play_sfx("boom", -0.5)
				Game.glass += 100
				Game.stats_changed.emit()
				Music.stinger("victory")
				Fx.sparks(GOOBER_STAR_POS, GOLD, 32)
				Fx.sparks(GOOBER_STAR_POS, CRIMSON, 26)
				Game.hud.toast("DIRECT HIT ON THE EXHAUST PORT!! THE GOOBER STAR EXPLODED!! (+100 {cur})", 5.0)
				Game.request_save()
			else:
				Game.hud.toast("PEW!! Hit The Goober Star's Thermal Exhaust Port! (%d hits left!)" % gs_hp, 1.8)
		if hit or float(l["life"]) <= 0.0:
			ln.queue_free()
			lasers.remove_at(i)


class XWingInteract extends Node3D:
	var prompt_text := "Launch Tiny X-Wing!"
	var interact_radius := 5.4
	var on_use: Callable

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("cue", "Space")

	func can_interact() -> bool:
		var p = Game.player
		return p != null and is_instance_valid(p) and p.get("plane_ref") == null and p.get("zip_ref") == null and p.get("vehicle_ref") == null and not p.in_boat

	func get_prompt() -> String:
		return prompt_text

	func interact() -> void:
		if on_use.is_valid():
			on_use.call()
