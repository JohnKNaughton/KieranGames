extends Node3D
var banner_tick := 0.0       # island name cards: check a few times a second (see _process)
var last_banner := ""       # the island whose card showed last; reset once Wren is away from every island
## Builds the world: sky, sea, clouds, islands, Wren, camera, boat and HUD.

const Toon = preload("res://scripts/toon.gd")
const PlayerScript = preload("res://scripts/player.gd")
const RigScript = preload("res://scripts/camera_rig.gd")
const BoatScript = preload("res://scripts/boat.gd")
const HudScript = preload("res://scripts/hud.gd")
const HomeScript = preload("res://scripts/home_island.gd")
const WorldScript = preload("res://scripts/world_islands.gd")
const Enemies = preload("res://scripts/enemies.gd")
const PropsScript = preload("res://scripts/props.gd")
const Fx = preload("res://scripts/fx.gd")
const ArrowScript = preload("res://scripts/arrow.gd")
const Grass = preload("res://scripts/grass.gd")
const Critters = preload("res://scripts/critters.gd")
const Ocean = preload("res://scripts/ocean.gd")   # shared swell (water shader + boat)

var water: MeshInstance3D
var home
var world
var last_cell := Vector2i(-99, -99)
var banner_seen := {}
var gull_t := 25.0
# --- visual fx state (graphics only)
var water_mat: ShaderMaterial
var wake_pts: Array = []      # [Vector2 xz, age, strength]
var wake_t := 0.0
var wake_yaw := 0.0
var wake_last := Vector2.ZERO
var spray_t := 0.0
var rings: Array = []         # [Vector2 xz, age, size]
var swim_t := 0.0
var was_swimming := false
var arrows_seen := {}
var clouds_mm: MultiMesh
var cloud_data: Array = []    # [base Vector3, Array of local Transform3D]
var cloud_drift := 0.0
var cloud_drift_z := 0.0   # clouds ride Game.wind_dir (gfx)
var cloud_t := 0.0
# --- ambient life: cuttable grass + critters (built a couple of physics frames in)
var critters: Node
var ambient_sites := {}
var perf_acc: Array = []      # --perf: usec spent in fx / sky / grass ticks

# --- day / night + weather (readable by other scripts, e.g. music)
var time_of_day := 10.0        # 0..24 hours
var weather := "clear"         # "clear" | "rain" | "storm"
const DAY_SECONDS := 840.0     # one full day = 14 real minutes
var env: Environment
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var cloud_mat: StandardMaterial3D
var rain: GPUParticles3D
var weather_t := 180.0
var rain_left := 0.0
var weather_amt := 0.0
var storm_amt := 0.0
var flash := 0.0
var bolt_t := 4.0
var forced_weather := ""
var keep_centers: Array = []
var beam: Node3D
var beam_light: OmniLight3D
# --- horizon impostors + Thornwood atmosphere
var sil_mat: ShaderMaterial
var silhouettes: Array = []    # [MeshInstance3D, Vector3 center]
var sil_t := 0.0
var thorn_amt := 0.0
var spores: GPUParticles3D
const THORN_CELL := Vector2i(0, 0)
const SIL_SHOW := 430.0
const SIL_SHADER := """
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, shadows_disabled;
uniform vec3 sil_col : source_color = vec3(0.36, 0.52, 0.62);
uniform vec3 top_col : source_color = vec3(0.50, 0.66, 0.72);
uniform vec3 fog_col : source_color = vec3(0.74, 0.88, 1.0);
uniform vec3 sky_col : source_color = vec3(0.80, 0.92, 1.0);
uniform float haze = 0.42;
varying float h;
void vertex() { h = COLOR.r; }
void fragment() {
	float d = length(VERTEX);
	float f = clamp(haze + (d - 430.0) / 2200.0, 0.0, 0.85);
	vec3 base = mix(sil_col, top_col, step(0.62, h));
	ALBEDO = mix(base, mix(fog_col, sky_col, 0.5), f);
}
"""

const PALETTES := {
	"day": {"top": Color(0.20, 0.48, 0.92), "mid": Color(0.42, 0.68, 0.98), "hor": Color(0.80, 0.92, 1.0),
		"sun": Color(1.0, 0.97, 0.9), "sun_e": 1.0, "amb": Color(0.70, 0.76, 0.96), "amb_e": 0.55,
		"fog": Color(0.74, 0.88, 1.0), "deep": Color(0.05, 0.30, 0.68), "wmid": Color(0.10, 0.44, 0.82),
		"shallow": Color(0.30, 0.78, 0.86), "night": 0.0, "spark": Color(1, 1, 1)},
	"dusk": {"top": Color(0.24, 0.30, 0.62), "mid": Color(0.86, 0.56, 0.58), "hor": Color(1.0, 0.74, 0.46),
		"sun": Color(1.0, 0.68, 0.42), "sun_e": 0.85, "amb": Color(0.82, 0.62, 0.68), "amb_e": 0.55,
		"fog": Color(0.96, 0.72, 0.58), "deep": Color(0.12, 0.22, 0.52), "wmid": Color(0.30, 0.34, 0.66),
		"shallow": Color(0.62, 0.62, 0.74), "night": 0.15, "spark": Color(1.0, 0.85, 0.6)},
	"night": {"top": Color(0.03, 0.06, 0.18), "mid": Color(0.07, 0.12, 0.30), "hor": Color(0.17, 0.25, 0.46),
		"sun": Color(0.62, 0.72, 1.0), "sun_e": 0.4, "amb": Color(0.40, 0.48, 0.78), "amb_e": 0.55,
		"fog": Color(0.12, 0.18, 0.35), "deep": Color(0.03, 0.10, 0.28), "wmid": Color(0.05, 0.17, 0.40),
		"shallow": Color(0.16, 0.36, 0.52), "night": 1.0, "spark": Color(0.78, 0.88, 1.0)},
}
const DAY_KEYS := [[0.0, "night"], [4.8, "night"], [6.1, "dusk"], [7.5, "day"], [17.2, "day"], [18.5, "dusk"], [19.9, "night"], [24.0, "night"]]


func _ready() -> void:
	var bt := "--boottime" in OS.get_cmdline_user_args()
	var t0 := Time.get_ticks_usec()
	if bt:
		print("BOOT  engine->main._ready      %7.1f ms" % (t0 / 1000.0))
	Game.main = self
	randomize()
	_environment()
	_water()
	_clouds()
	add_child(HudScript.new())
	if bt:
		print("BOOT  env+water+clouds+hud     %7.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	boot_staged = _want_staged()
	world = WorldScript.new()
	world.staged = boot_staged   # staged: only the islands near Gullhaven build now
	if boot_staged:
		world.kinds_hint = _kinds_cache()
	add_child(world)
	if bt:
		print("BOOT  world (%s)             %7.1f ms" % ["near" if boot_staged else "all ", (Time.get_ticks_usec() - t0) / 1000.0])
	var t1 := Time.get_ticks_usec()
	home = HomeScript.new()
	add_child(home)
	if bt:
		print("BOOT  home island              %7.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
		t1 = Time.get_ticks_usec()
	var player = PlayerScript.new()
	add_child(player)
	player.global_position = home.spawn_point()
	var rig = RigScript.new()
	add_child(rig)
	rig.target = player
	rig.snap()
	var boat = BoatScript.new()
	add_child(boat)
	boat.global_position = home.boat_point()
	boat.rotation.y = PI * 0.5
	boat.on_talk = home.talk_crankshaw
	add_child(load("res://scripts/veggie_rescue.gd").new())   # veggie rescue agent: stranded veggies, sidecar, homecoming party (waits for the world itself)
	if bt:
		print("BOOT  player+rig+boat          %7.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
	var args := OS.get_cmdline_user_args()
	if boot_staged:
		# The top launcher only shows Gullhaven's sunset dock flyover: hold off
		# loading the full Goober Lagoon archipelago until the player actually
		# picks Goober Lagoon (begin_goober_load), so picking BIOSLOP, JohnBox,
		# or Shard of Eternity never wastes time building this map.
		add_child(load("res://scripts/sea_giants.gd").new())   # sea creature agent: talkable whales, turtle, manta, sunfish
		_lighthouse_beam()
		_rain()
		_silhouettes()
		_spores()
		add_child(preload("res://scripts/perf_cull.gd").new(self))   # hide far islands
		add_child(preload("res://scripts/eng_safety.gd").new())      # dungeon ammo refills
		add_child(preload("res://scripts/eng_wind.gd").new())        # Game.wind_dir / wind_strength
		add_child(preload("res://scripts/eng_dynres.gd").new())      # resolution scaling for 60 fps
		_boot_near_i = world._step_i
		_boot_est_far = maxi(1, (world._steps.size() - _boot_near_i) + 45)
		_boot_want_ambient = not "--noambient" in args
		if bt:
			begin_goober_load()
	else:
		_barrels()
		add_child(load("res://scripts/naval_encounters.gd").new())   # naval agent: enemy boats + sea critters in open-sea patrol zones
		add_child(load("res://scripts/sea_giants.gd").new())   # sea creature agent: talkable whales, turtle, manta, sunfish
		for cell in Game.island_kinds:
			if Game.island_kinds[cell] == "keep":
				keep_centers.append(Game.cell_center(cell.x, cell.y))
		_lighthouse_beam()
		_rain()
		_silhouettes()
		_spores()
		add_child(preload("res://scripts/perf_cull.gd").new(self))   # hide far islands
		add_child(preload("res://scripts/eng_safety.gd").new())      # dungeon ammo refills
		add_child(preload("res://scripts/eng_wind.gd").new())        # Game.wind_dir / wind_strength
		add_child(preload("res://scripts/eng_dynres.gd").new())      # resolution scaling for 60 fps
		add_child(load("res://scripts/leviathan_edge.gd").new())    # leviathan agent: Grumbletide tosses us back from the chart's edge
		boot_done = true
		ambient_done = "--noambient" in args
		if not ambient_done:
			_ambient(home.spawn_point())
	if bt:
		print("BOOT  main._ready total        %7.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		_boot_frames(t0)
	for a in args:
		if a.begins_with("--shot="):
			_autoshot(a.substr(7))
		elif a == "--perf":
			_perf()


## --boottime: time to the first drawn frames, then quit.
func _boot_frames(t0: int) -> void:
	for i in 3:
		await get_tree().process_frame
		print("BOOT  frame %d at               %7.1f ms after main._ready start (%.1f ms since launch)" % [i, (Time.get_ticks_usec() - t0) / 1000.0, Time.get_ticks_usec() / 1000.0])
	var tw := Time.get_ticks_usec()
	while not boot_done or not ambient_done:
		await get_tree().process_frame
	print("BOOT  staged world done        %7.1f ms later (%.1f ms since launch, longest step %.1f ms)" % [(Time.get_ticks_usec() - tw) / 1000.0, Time.get_ticks_usec() / 1000.0, _boot_worst / 1000.0])
	if "--bootquit" in OS.get_cmdline_user_args():
		get_tree().quit()


# ------------------------------------------------------------------ staged boot
# Normal launches show the title as soon as Gullhaven's corner of the sea is
# built. The far islands, the north front, the Orrery, the Citadel, and the far
# grass and critters follow one piece per frame behind the title (distance
# culling hides them and the horizon silhouettes already stand in for them).
# Starting a game finishes whatever is left at once, behind the title's fade to
# black. Tests (main under a test scene), Continue (a scene reload), --shot,
# --perf and --syncboot build everything in _ready exactly as before.

var boot_staged := false
var boot_started := false
var boot_done := false
var ambient_done := false
var _boot_paused := false
var _boot_want_ambient := true
var _boot_ambient_started := false
var _boot_far_started := false
var _boot_near_done := false
var _boot_near_i := 0
var _boot_est_far := 1
var _boot_grass_frac := 0.0
var _boot_max_frac := 0.0
var _boot_worst := 0
var _ambient_spawn := Vector3.INF
var _near_cells := {}
var _sil_kind := {}            # cell -> kind of its horizon silhouette
var _finishing := false
const SIL_CACHE := "user://cache/boot_islands.cfg"


func _exit_tree() -> void:
	if get_tree() != null and get_tree().process_frame.is_connected(_boot_tick):
		get_tree().process_frame.disconnect(_boot_tick)
	if RenderingServer.frame_pre_draw.is_connected(_boot_hold):
		RenderingServer.frame_pre_draw.disconnect(_boot_hold)


## Called when the player enters the Goober Lagoon sub-menu from the top launcher.
## Starts (or resumes) building the full archipelago one step per frame.
func begin_goober_load() -> void:
	_boot_paused = false
	if not boot_staged or boot_started:
		return
	boot_started = true
	_boot_run(_boot_want_ambient)


## Called when returning to the top multi-game launcher so other games don't pay
## background build cost if the player backs out.
func pause_goober_load() -> void:
	if boot_staged and boot_started and not (boot_done and ambient_done):
		_boot_paused = true


## Monotonic 0.0..1.0 loading progress for the Goober Lagoon corner loading wheel.
func boot_progress() -> float:
	if not boot_staged or (boot_done and ambient_done):
		_boot_max_frac = 1.0
		return 1.0
	if not boot_started:
		return 0.0
	var p := 0.0
	if not _boot_near_done:
		p = 0.02 + 0.05 * clampf(_boot_grass_frac, 0.0, 1.0)
	elif not boot_done:
		var done_far := maxi(0, world._step_i - _boot_near_i)
		var total_far := maxi(_boot_est_far, world._steps.size() - _boot_near_i)
		p = 0.07 + 0.77 * clampf(float(done_far) / float(maxi(1, total_far)), 0.0, 1.0)
	else:
		p = 0.85 + 0.14 * clampf(_boot_grass_frac, 0.0, 1.0)
	_boot_max_frac = maxf(_boot_max_frac, p)
	return _boot_max_frac


func _want_staged() -> bool:
	if get_parent() != get_tree().root or Game.pending_continue:
		return false
	for a in OS.get_cmdline_user_args():
		if a == "--syncboot" or a == "--perf" or a.begins_with("--shot="):
			return false
	return true


func _boot_run(ambient: bool) -> void:
	_ambient_spawn = home.spawn_point()
	_boot_ambient = ambient
	_boot_ambient_started = ambient
	_boot_grass_frac = 0.0
	if ambient:
		# grass on Gullhaven's corner first
		for c in Game.island_kinds:
			_near_cells[c] = true
		ambient_sites = await Grass.auto_scatter(self, _ambient_spawn)
		if not is_inside_tree() or Game.main != self:
			return   # the scene was reloaded meanwhile
	else:
		ambient_done = true
	_boot_near_done = true
	_boot_grass_frac = 0.0
	if boot_done:
		if _boot_ambient and not ambient_done:
			_boot_far_ambient()
		return
	# a step per frame from here: a signal (not an await) so a scene reload
	# (Continue) simply drops it
	get_tree().process_frame.connect(_boot_tick)
	_hold_from = get_child_count()
	RenderingServer.frame_pre_draw.connect(_boot_hold)


var _boot_ambient := false
var _hold_from := 0
var _held: Array = []


## Staged, title showing: horizon stand-ins and other unculled far pieces that
## the steps add straight under main stay hidden until the game starts (behind
## the fade), so nothing pops onto the horizon behind the title.
func _boot_hold() -> void:
	var n := get_child_count()
	for i in range(_hold_from, n):
		var c := get_child(i)
		if (c is MeshInstance3D or c is StaticBody3D) and not c.has_meta("sea_barrel") and not c.has_meta("cull_root") and not c.has_meta("_sil"):
			_held.append(c)
			c.set_meta("_boot_vis", c.visible)
	_hold_from = n
	for c in _held:
		if is_instance_valid(c):
			if c.visible:   # someone showed it since the last frame
				c.set_meta("_boot_vis", true)
			c.visible = false


func _boot_release() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_boot_hold):
		RenderingServer.frame_pre_draw.disconnect(_boot_hold)
		_boot_hold()   # catch the last ones
		for c in _held:
			if is_instance_valid(c):
				c.visible = bool(c.get_meta("_boot_vis", true))
				c.remove_meta("_boot_vis")
		_held.clear()
var _boot_wait := 2            # let the title's first frames draw before the heavy pieces


func _boot_tick() -> void:
	if not is_inside_tree():
		return   # the scene was reloaded: this one is on its way out
	if _boot_paused:
		return
	if _boot_wait > 0:
		_boot_wait -= 1
		return
	if not boot_done:
		var t := Time.get_ticks_usec()
		_boot_step()
		_boot_worst = maxi(_boot_worst, Time.get_ticks_usec() - t)
		return
	if get_tree().process_frame.is_connected(_boot_tick):
		get_tree().process_frame.disconnect(_boot_tick)
	if _boot_ambient:
		_boot_far_ambient()


## The rest of the grass and the critters, once every island exists.
func _boot_far_ambient() -> void:
	if _boot_far_started or ambient_done:
		return
	_boot_far_started = true
	_boot_grass_frac = 0.0
	var sites: Dictionary = await Grass.auto_scatter(self, _ambient_spawn, _near_cells)   # an island per frame
	if not is_inside_tree() or Game.main != self:
		return   # the scene was reloaded meanwhile
	for k in sites:
		if sites[k] is Array and ambient_sites.get(k) is Array:
			(ambient_sites[k] as Array).append_array(sites[k])
		else:
			ambient_sites[k] = sites[k]
	_ambient_finish(ambient_sites)
	_recull()


## One piece of the staged boot.
func _boot_step() -> void:
	if boot_done:
		return
	if world.title_step_next() or (_finishing and not world.is_built()):
		world.build_step()
		if not world.step_was_load():
			_recull()
		return
	_boot_post_world()


## What _ready does after the world in an unstaged boot.
func _boot_post_world() -> void:
	if boot_done:
		return
	boot_done = true
	_barrels(not _finishing)
	var ne: Node = load("res://scripts/naval_encounters.gd").new()   # naval agent: enemy boats + sea critters in open-sea patrol zones
	add_child(ne)
	var sg := get_node_or_null("SeaGiants")
	if sg:
		move_child(ne, sg.get_index())   # same sibling order as an unstaged boot
	for cell in Game.island_kinds:
		if Game.island_kinds[cell] == "keep":
			keep_centers.append(Game.cell_center(cell.x, cell.y))
	_sync_silhouettes()
	if world.north_front:
		world.north_front._hide_silhouettes()   # the secret row stays off the horizon
	_silhouette_tick()
	add_child(load("res://scripts/leviathan_edge.gd").new())    # leviathan agent: Grumbletide tosses us back from the chart's edge
	_recull()


## Game start (or anything else that needs the whole world now): build the rest at once.
func finish_boot() -> void:
	_boot_paused = false
	boot_started = true
	_finishing = true
	if get_tree() != null and get_tree().process_frame.is_connected(_boot_tick):
		get_tree().process_frame.disconnect(_boot_tick)
	while not boot_done:
		_boot_step()
	if not world.is_built():   # the welcome signs + landing flags (held back while the title shows)
		world.ensure_all_built()
		_recull()
	_finishing = false
	_boot_release()
	if boot_staged and _boot_want_ambient and not ambient_done:
		if not _boot_ambient_started:
			_boot_ambient_started = true
			_boot_near_done = true
			_ambient(home.spawn_point())
		elif _boot_near_done and not _boot_far_started:
			_boot_far_ambient()


## New pieces of the world get culled and ranged before they are ever drawn.
func _recull() -> void:
	var pc = get_node_or_null("PerfCull")
	if pc:
		pc.sig = -1
		pc.recheck = 0.0


## Cuttable grass over every grassy island, then critters on the spots it found.
func _ambient(spawn: Vector3) -> void:
	var sites: Dictionary = await Grass.auto_scatter(self, spawn)
	_ambient_finish(sites)


func _ambient_finish(sites: Dictionary) -> void:
	# a cat naps on the ridge of Wren's house
	var q := PhysicsRayQueryParameters3D.create(home.to_global(Vector3(-13, 30, 25)), home.to_global(Vector3(-13, 0, 25)), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		sites["roof"] = hit.position
	load("res://scripts/living_world.gd").add_sites(self, sites)   # living world: roof cats, hives, harbours
	ambient_sites = sites
	critters = Critters.setup(self, sites)
	add_child(load("res://scripts/living_world.gd").new())   # living world: villager routines, night bell
	add_child(load("res://scripts/weather_moments.gd").new())   # living world: rainbow, dawn fog, aurora, meteors
	if OS.get_cmdline_user_args().size() > 0:
		var clumps := 0
		for g in get_tree().get_nodes_in_group("cuttable_grass"):
			clumps += g.clumps.size()
		print("AMBIENT: %d grass patches, %d clumps, %d critter slots" % [sites["patches"].size(), clumps, critters.slots.size()])
	ambient_done = true


func on_game_start() -> void:
	finish_boot()
	home.start_story()


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var psm := ShaderMaterial.new()
	psm.shader = load("res://scripts/sky.gdshader")
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.70, 0.76, 0.96)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.88, 1.0)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.3
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	self.env = env
	sky_mat = psm
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 35, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.97, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	# perf: 2 cascades instead of 4 halves the shadow passes (toon shadows stay crisp)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.25
	sun.shadow_blur = 0.4
	sun.shadow_opacity = 0.85
	add_child(sun)


func _water() -> void:
	water = MeshInstance3D.new()
	water.mesh = Ocean.grid_mesh()   # dense near the camera, coarse far out
	var sm := ShaderMaterial.new()
	sm.shader = load("res://scripts/water.gdshader")
	water.material_override = sm
	water_mat = sm
	Ocean.reset()
	Ocean.register(sm)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _clouds() -> void:
	# All puffs live in a single MultiMesh (1 draw call) and drift with the wind.
	var puff := Toon.sphere_mesh(1.0, -1.0, 12, 6)
	clouds_mm = MultiMesh.new()
	clouds_mm.transform_format = MultiMesh.TRANSFORM_3D
	clouds_mm.mesh = puff
	var all: Array = []
	for i in 70:
		var high_band := i >= 46
		var base := Vector3(randf_range(-950, 950), randf_range(225, 290) if high_band else randf_range(90, 150), randf_range(-950, 950))
		var parts: Array = []
		var n := randi_range(3, 5) if high_band else randi_range(4, 7)
		for j in n:
			var r := randf_range(9, 16) * (1.15 if j == 0 else 1.0) * (1.35 if high_band else 1.0)
			var lp := Vector3(randf_range(-20, 20), randf_range(-1, 5), randf_range(-9, 9))
			if j == 0:
				lp = Vector3.ZERO
			parts.append(Transform3D(Basis.from_scale(Vector3(1.55 if high_band else 1.4, 0.45 if high_band else 0.65, 1.0) * r), lp))
		# a flat, wide base puff gives the classic flat-bottomed toon cloud
		parts.append(Transform3D(Basis.from_scale(Vector3(36 if high_band else 30, 3.8 if high_band else 4.5, 16 if high_band else 14)), Vector3(0, -3.5, 0)))
		cloud_data.append([base, parts])
		all.append_array(parts)
	clouds_mm.instance_count = all.size()
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = clouds_mm
	cloud_mat = Toon.mat(Color(1, 1, 1), false).duplicate()
	mmi.material_override = cloud_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-1100, 50, -1100), Vector3(2200, 310, 2200 + Game.SOUTH))   # the clouds follow the camera into the southern grid and high sky
	add_child(mmi)
	_update_clouds()


func _update_clouds() -> void:
	var idx := 0
	var cam := get_viewport().get_camera_3d()
	var cx := cam.global_position.x if cam else 0.0
	var cz := cam.global_position.z if cam else 0.0
	for c in cloud_data:
		var b: Vector3 = c[0]
		var x := wrapf(b.x + cloud_drift - cx, -1000.0, 1000.0) + cx
		var o := Vector3(x, b.y, wrapf(b.z + cloud_drift_z - cz, -1000.0, 1000.0) + cz)
		for t in c[1]:
			var tr: Transform3D = t
			clouds_mm.set_instance_transform(idx, Transform3D(tr.basis, tr.origin + o))
			idx += 1


func _barrels(unseen: bool = false) -> void:
	# unseen (staged boot, title showing): none may appear in view of the camera
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else Vector3.ZERO
	var placed := 0
	var tries := 0
	while placed < 45 and tries < 1000:
		tries += 1
		var p := Vector3(randf_range(-760, 760), 0, randf_range(-760, 760))
		if unseen and Vector2(p.x - eye.x, p.z - eye.z).length() < 520.0:
			continue
		var cell := Game.cell_of(p)
		var center := Game.cell_center(cell.x, cell.y)
		var min_d := 95.0 if Game.island_kinds.get(cell, "small") == "small" else (150.0 if Game.island_kinds.get(cell, "") == "hub" else 110.0)
		if Vector2(p.x - center.x, p.z - center.z).length() < min_d:
			continue
		var b := Barrel.new()
		b.set_meta("sea_barrel", true)   # perf_cull culls these individually
		add_child(b)
		b.global_position = p
		placed += 1


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		var cp := cam.global_position
		water.global_position = Vector3(snappedf(cp.x, 10.0), Game.WATER_Y, snappedf(cp.z, 10.0))
	var t0 := Time.get_ticks_usec()
	_fx_tick(delta)
	var t1 := Time.get_ticks_usec()
	_sky_tick(delta)
	var t2 := Time.get_ticks_usec()
	Grass.tick()
	if perf_acc.size() == 3:
		perf_acc[0] += t1 - t0
		perf_acc[1] += t2 - t1
		perf_acc[2] += Time.get_ticks_usec() - t2
	var p = Game.player
	if p == null:
		return
	var cell := Game.cell_of(p.global_position)
	if cell != last_cell:
		last_cell = cell
		if cell.x >= 0 and cell.x < 5 and (cell.y >= 0 or (cell.y == -1 and cell.x >= 1 and cell.x <= 3)) and cell.y < Game.GRID_ROWS:   # row -1: northfront.gd; rows 5-9: the southern grid
			Game.visited[cell] = true
	# island name card: only when you pull up close to that island (lead, 2026-11-30), not on entering the map square
	banner_tick -= delta
	if banner_tick <= 0.0 and Game.lock_count == 0 and (Game.hud == null or not Game.hud.title_open):
		banner_tick = 0.25
		var near_name := ""
		var best := INF
		for nm in Game.island_spots:
			var sp: Array = Game.island_spots[nm]
			var c3: Vector3 = sp[0]
			if absf(p.global_position.y - c3.y) > 95.0:
				continue
			var dd := Vector2(p.global_position.x - c3.x, p.global_position.z - c3.z).length()
			if dd < float(sp[1]) and dd < best:
				best = dd
				near_name = str(nm)
		if near_name != "":
			var t: float = banner_seen.get(near_name, -100.0)
			if Game.now() - t > 30.0 and near_name != last_banner:
				banner_seen[near_name] = Game.now()
				last_banner = near_name
				Game.hud.banner(near_name)
		elif best == INF:
			last_banner = ""
	# Gloomgulls harass the boat once the Gloam is stirring
	if Game.flag("rook_taken") and not Game.flag("gloam_beaten") and p.in_boat and absf(Game.boat.speed) > 4.0:
		gull_t -= delta
		if gull_t <= 0.0:
			gull_t = randf_range(28.0, 45.0)
			if get_tree().get_nodes_in_group("enemy").filter(func(e): return e is Area3D).size() < 3:
				for i in randi_range(1, 2):
					Enemies.gull(self, p.global_position + Vector3(randf_range(-30, 30), 18, randf_range(-30, 30)))
				Game.hud.toast("Gloomgulls! " + Game.btn("aim") + " to aim, " + Game.btn("fire") + " to shoot")


# ------------------------------------------------------------------ visual fx

func add_ring(pos: Vector3, size: float = 1.2) -> void:
	rings.push_front([Vector2(pos.x, pos.z), 0.0, size])
	if rings.size() > 12:
		rings.pop_back()


func _fx_tick(delta: float) -> void:
	var cw: Vector2 = Game.wind_dir * (0.6 + Game.wind_strength) if "wind_dir" in Game else Vector2(1, 0)
	cloud_drift += delta * 2.5 * cw.x
	cloud_drift_z += delta * 2.5 * cw.y
	cloud_t -= delta
	if cloud_t <= 0.0:
		cloud_t = 0.1
		_update_clouds()
	var boat = Game.boat
	var p = Game.player
	var ocam := get_viewport().get_camera_3d()
	Ocean.tick(delta, ocam.global_position if ocam else Vector3.ZERO)
	# boat wake
	for w in wake_pts:
		w[1] += delta
	while wake_pts.size() > 0 and wake_pts[-1][1] > 3.2:
		wake_pts.pop_back()
	if boat:
		var spd: float = absf(boat.speed)
		var fwd := Vector3(sin(boat.rotation.y), 0, cos(boat.rotation.y))
		var stern: Vector3 = boat.global_position - fwd * 3.3
		var ws := clampf((spd - 1.5) / 10.0, 0.0, 1.0)
		# boat teleported or snapped to a new heading (respawn, Continue, cutscene,
		# debug tour): drop the old trail, or it joins up into a zigzag
		var s2 := Vector2(stern.x, stern.z)
		var jump := absf(angle_difference(boat.rotation.y, wake_yaw)) > 0.5 or s2.distance_to(wake_last) > maxf(1.5, spd * delta * 4.0)
		wake_yaw = boat.rotation.y
		wake_last = s2
		if wake_pts.size() > 0 and (jump or s2.distance_to(wake_pts[0][0]) > 12.0):
			wake_pts.clear()
		wake_t -= delta
		if wake_t <= 0.0 and spd > 1.5:
			wake_t = 0.12
			wake_pts.push_front([Vector2(stern.x, stern.z), 0.0, ws])
			if wake_pts.size() > 23:
				wake_pts.pop_back()
		spray_t -= delta
		if spd > 7.0 and spray_t <= 0.0:
			spray_t = 0.09 if spd < 14.0 else 0.05   # bow spray thickens at speed
			var side := fwd.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
			Fx.dust(boat.global_position + fwd * 4.3 + side * 0.75 + Vector3(0, -0.1, 0), 2 if spd > 14.0 else 1, Color(1, 1, 1), 0.38)
		var arr: Array = []
		var cen := Vector2(stern.x, stern.z)
		var rad := 0.0
		if spd > 1.5:
			arr.append(Vector4(stern.x, stern.z, 0.0, ws))
		for w in wake_pts:
			arr.append(Vector4(w[0].x, w[0].y, w[1], w[2]))
			rad = maxf(rad, cen.distance_to(w[0]))
		arr = arr.slice(0, 24)
		while arr.size() < 24:
			arr.append(Vector4.ZERO)
		water_mat.set_shader_parameter("wake", arr)
		water_mat.set_shader_parameter("wake_n", mini(24, wake_pts.size() + (1 if spd > 1.5 else 0)))
		water_mat.set_shader_parameter("wake_bound", Vector3(cen.x, cen.y, rad + 8.0))
		water_mat.set_shader_parameter("boat_info", Vector4(boat.global_position.x, boat.global_position.z, boat.rotation.y, clampf(spd / 20.0, 0.0, 1.0)))
	# swimming splashes
	if p:
		if p.swimming and not was_swimming:
			Fx.splash(p.global_position, true)
		was_swimming = p.swimming
		if p.swimming:
			swim_t -= delta
			if swim_t <= 0.0:
				var hv := Vector2(p.velocity.x, p.velocity.z).length()
				swim_t = 0.45 if hv > 1.0 else 1.4
				add_ring(p.global_position, 0.9 if hv > 1.0 else 0.6)
	# arrows plunging into the sea
	for c in get_children():
		if c.get_script() == ArrowScript and not arrows_seen.has(c):
			arrows_seen[c] = [c.global_position, false]
	for a in arrows_seen.keys():
		if is_instance_valid(a):
			arrows_seen[a] = [a.global_position, a.stuck]
		else:
			var last: Vector3 = arrows_seen[a][0]
			if not arrows_seen[a][1] and last.y < 2.5 and last.y > -1.0:
				Fx.splash(last)
			arrows_seen.erase(a)
	# rings
	for r in rings:
		r[1] += delta
	while rings.size() > 0 and rings[-1][1] > 1.0:
		rings.pop_back()
	var rr: Array = []
	for r in rings:
		rr.append(Vector4(r[0].x, r[0].y, r[1], r[2]))
	while rr.size() < 12:
		rr.append(Vector4.ZERO)
	water_mat.set_shader_parameter("rings", rr)
	water_mat.set_shader_parameter("ring_n", rings.size())


# ------------------------------------------------------------------ day / night + weather

func _lighthouse_beam() -> void:
	beam = Node3D.new()
	add_child(beam)
	beam.global_position = home.to_global(Vector3(0, 11.5 + 12.4, -34))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(1.0, 0.9, 0.55, 0.22)
	for side in [1.0, -1.0]:
		var c := MeshInstance3D.new()
		c.mesh = Toon.cyl_mesh(0.9, 6.0, 46.0, 14)
		c.material_override = m
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.rotation_degrees = Vector3(90 * side, 0, 0)
		c.position = Vector3(0, -0.6, 23.0 * side)
		beam.add_child(c)
	beam_light = OmniLight3D.new()
	beam_light.light_color = Color(1.0, 0.88, 0.55)
	beam_light.omni_range = 26.0
	beam_light.shadow_enabled = false
	beam.add_child(beam_light)
	beam.visible = false


func _rain() -> void:
	rain = GPUParticles3D.new()
	rain.amount = 1600
	rain.lifetime = 0.9
	rain.emitting = false
	rain.local_coords = false
	rain.visibility_aabb = AABB(Vector3(-45, -40, -45), Vector3(90, 60, 90))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(36, 1, 36)
	pm.direction = Vector3(0.12, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 36.0
	pm.initial_velocity_max = 44.0
	pm.gravity = Vector3(0, -12, 0)
	rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 1.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	m.albedo_color = Color(0.85, 0.92, 1.0, 0.55)
	q.material = m
	rain.draw_pass_1 = q
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)


func _palette(t: float) -> Dictionary:
	for i in DAY_KEYS.size() - 1:
		var a: Array = DAY_KEYS[i]
		var b: Array = DAY_KEYS[i + 1]
		if t >= a[0] and t <= b[0]:
			var k: float = (t - a[0]) / maxf(b[0] - a[0], 0.001)
			k = k * k * (3.0 - 2.0 * k)
			var pa: Dictionary = PALETTES[a[1]]
			var pb: Dictionary = PALETTES[b[1]]
			var out := {}
			for key in pa:
				out[key] = lerp(pa[key], pb[key], k)
			return out
	return PALETTES["day"]


func _update_weather(delta: float) -> void:
	var p = Game.player
	var near_keep := false
	if p:
		for c in keep_centers:
			if Vector2(p.global_position.x - c.x, p.global_position.z - c.z).length() < Game.CELL * 0.62:
				near_keep = true
	if rain_left > 0.0:
		rain_left -= delta
	else:
		weather_t -= delta
		if weather_t <= 0.0:
			weather_t = randf_range(160.0, 320.0)
			if randf() < 0.45:
				rain_left = randf_range(40.0, 80.0)
	if forced_weather != "":
		weather = forced_weather
	elif near_keep:
		weather = "storm"
	elif rain_left > 0.0:
		weather = "rain"
	else:
		weather = "clear"
	var target := 0.0
	if weather == "rain":
		target = 0.55
	elif weather == "storm":
		target = 1.0
	var rate := 1.0 - exp(-0.35 * delta)
	weather_amt = lerpf(weather_amt, target, rate)
	storm_amt = lerpf(storm_amt, 1.0 if weather == "storm" else 0.0, rate)
	if weather == "storm":
		bolt_t -= delta
		if bolt_t <= 0.0:
			bolt_t = randf_range(3.5, 9.0)
			flash = 1.0
			_thunder()
	flash = maxf(0.0, flash - delta * 4.0)


func _sky_tick(delta: float) -> void:
	time_of_day = fmod(time_of_day + delta * 24.0 / DAY_SECONDS, 24.0)
	_update_weather(delta)
	var pal := _palette(time_of_day)
	var w := weather_amt
	var night: float = pal["night"]
	# sun by day, moon by night (one directional light keeps it cheap)
	var t := time_of_day
	var is_day := t >= 5.6 and t < 18.9
	var ph: float = (t - 5.6) / 13.3 if is_day else fmod(t - 18.9 + 24.0, 24.0) / 10.7
	var elev := sin(ph * PI) * (60.0 if is_day else 46.0) + 7.0
	sun.rotation_degrees = Vector3(-elev, lerpf(-70.0, 70.0, ph) + 35.0, 0)
	var grey := Color(0.55, 0.58, 0.66)
	sun.light_color = pal["sun"]
	sun.light_energy = pal["sun_e"] * (1.0 - 0.5 * w)
	sun.shadow_opacity = 0.85 * (1.0 - 0.5 * w)
	env.ambient_light_color = (pal["amb"] as Color).lerp(grey, w * 0.4)
	env.ambient_light_energy = pal["amb_e"] + flash * 1.6
	env.fog_light_color = (pal["fog"] as Color).lerp(grey * (1.0 - night * 0.6), w * 0.6)
	env.fog_density = 0.0016 + 0.0035 * w
	_thornwood_tick(delta, night)
	if sil_mat:
		sil_mat.set_shader_parameter("fog_col", env.fog_light_color)
		sil_mat.set_shader_parameter("sky_col", (pal["hor"] as Color).lerp(grey, w * 0.5))
		sil_mat.set_shader_parameter("sil_col", Color(0.36, 0.52, 0.62).lerp(Color(0.10, 0.15, 0.28), night))
		sil_mat.set_shader_parameter("top_col", Color(0.50, 0.66, 0.72).lerp(Color(0.16, 0.22, 0.36), night))
		sil_mat.set_shader_parameter("haze", 0.42 + 0.3 * w)
	sky_mat.set_shader_parameter("top_color", (pal["top"] as Color))
	sky_mat.set_shader_parameter("mid_color", (pal["mid"] as Color))
	sky_mat.set_shader_parameter("horizon_color", (pal["hor"] as Color))
	sky_mat.set_shader_parameter("sun_color", (pal["sun"] as Color))
	sky_mat.set_shader_parameter("below_color", (pal["deep"] as Color))
	sky_mat.set_shader_parameter("night", night)
	sky_mat.set_shader_parameter("storm", w)
	sky_mat.set_shader_parameter("flash", flash * 0.6)
	var wgrey := Color(0.16, 0.28, 0.40)
	water_mat.set_shader_parameter("deep_color", (pal["deep"] as Color).lerp(wgrey * (1.0 - night * 0.5), w * 0.45))
	water_mat.set_shader_parameter("mid_color", (pal["wmid"] as Color).lerp(wgrey * 1.3 * (1.0 - night * 0.5), w * 0.45))
	water_mat.set_shader_parameter("shallow_color", (pal["shallow"] as Color).lerp(Color(0.42, 0.6, 0.66), w * 0.4))
	water_mat.set_shader_parameter("sparkle_tint", pal["spark"])
	water_mat.set_shader_parameter("sparkle_amt", 1.0 - w * 0.85)
	water_mat.set_shader_parameter("chop", w * 0.45 + storm_amt * 0.55)
	cloud_mat.albedo_color = Color(1, 1, 1).lerp(Color(0.56, 0.58, 0.66), w * 0.85)
	# lighthouse sweeps the sea at night
	beam.visible = night > 0.3
	if beam.visible:
		beam.rotation.y += delta * 0.9
		beam_light.light_energy = night * 2.0
	# rain follows the camera
	var cam := get_viewport().get_camera_3d()
	rain.emitting = weather_amt > 0.3
	if cam and rain.emitting:
		rain.global_position = cam.global_position + Vector3(0, 18, 0)
		rain.amount_ratio = clampf(weather_amt, 0.3, 1.0)


# ------------------------------------------------------------------ thunder, horizon, Thornwood air

## Rolling thunder after each lightning flash; the delay stands in for distance.
func _thunder() -> void:
	var dist := randf_range(0.15, 1.0)
	var vol := lerpf(-1.0, -11.0, dist)
	get_tree().create_timer(0.15 + dist * 1.9, false).timeout.connect(func() -> void:
		Sfx.play("thunder", 0.12, vol))


## Flat, two-tone toon silhouettes for every island cell. They show only past
## SIL_SHOW metres so the horizon reads as a sea of islands instead of empty fog.
func _silhouettes() -> void:
	var sh := Shader.new()
	sh.code = SIL_SHADER
	sil_mat = ShaderMaterial.new()
	sil_mat.shader = sh
	if not boot_staged:
		_sync_silhouettes()
		return
	# staged boot: most islands aren't built yet, so put up the silhouettes the
	# last full boot saw (minus the secret northern row) and sync them later
	var hint := _kinds_cache()
	for cell in hint:
		if cell.y >= 0:
			_add_silhouette(cell, str(hint[cell]))


## Game.island_kinds as the last full (staged) boot saw it, {} if unknown.
func _kinds_cache() -> Dictionary:
	var out := {}
	var cf := ConfigFile.new()
	if cf.load(SIL_CACHE) != OK or not cf.has_section("kinds"):
		return out
	for key in cf.get_section_keys("kinds"):
		var parts := key.split("_")
		if parts.size() == 2:
			out[Vector2i(int(parts[0]), int(parts[1]))] = str(cf.get_value("kinds", key, "small"))
	return out


## A silhouette for every island cell (and none for cells that have no island).
func _sync_silhouettes() -> void:
	for e in silhouettes.duplicate():
		var cell := Game.cell_of(e[1])
		if _sil_kind.get(cell, "") != Game.island_kinds.get(cell, ""):
			(e[0] as Node).queue_free()
			silhouettes.erase(e)
			_sil_kind.erase(cell)
	for cell in Game.island_kinds:
		if not _sil_kind.has(cell):
			_add_silhouette(cell, Game.island_kinds[cell])
	if boot_staged:
		var cf := ConfigFile.new()
		for cell in Game.island_kinds:
			cf.set_value("kinds", "%d_%d" % [cell.x, cell.y], Game.island_kinds[cell])
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SIL_CACHE.get_base_dir()))
		cf.save(SIL_CACHE)


func _add_silhouette(cell: Vector2i, kind: String) -> void:
	var c: Vector3 = Game.cell_center(cell.x, cell.y)
	var r := 44.0 if kind == "small" else (128.0 if kind == "hub" else (80.0 if kind == "horse" else 60.0))
	var hgt := 12.0 if kind == "small" else 18.0
	var m := MeshInstance3D.new()
	m.mesh = _sil_mesh(r, hgt, kind, hash(cell))
	m.material_override = sil_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(c.x, Game.WATER_Y - 0.6, c.z)
	m.visible = false
	m.set_meta("_sil", true)
	add_child(m)
	silhouettes.append([m, c])
	_sil_kind[cell] = kind


func _sil_mesh(r: float, hgt: float, kind: String, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 20
	var prof := [[1.0, 0.0], [0.86, 0.35], [0.55, 0.8], [0.0, 1.0]]
	var bump := PackedFloat32Array()
	for i in seg:
		bump.append(rng.randf_range(0.75, 1.25))
	var rings: Array = []
	for pr in prof:
		var ring: Array = []
		var pr0: float = pr[0]
		var pr1: float = pr[1]
		for i in seg:
			var a := TAU * i / seg
			var rr: float = r * pr0 * (1.0 if pr1 == 0.0 else bump[i] * 0.9)
			ring.append(Vector3(cos(a) * rr, hgt * pr1 * (0.8 + 0.4 * bump[(i + 3) % seg]), sin(a) * rr))
		rings.append(ring)
	for k in prof.size() - 1:
		var r0: Array = rings[k]
		var r1: Array = rings[k + 1]
		var c0 := Color(float(prof[k][1]), 0, 0)
		var c1 := Color(float(prof[k + 1][1]), 0, 0)
		for i in seg:
			var j := (i + 1) % seg
			_sil_tri(st, r0[i], c0, r1[j], c1, r1[i], c1)
			_sil_tri(st, r0[i], c0, r0[j], c0, r1[j], c1)
	# keeps get a tall jagged tower; the hub and home a smaller nub
	if kind == "keep" or kind == "hub" or kind == "home":
		var th := hgt * (2.6 if kind == "keep" else 1.5)
		var tw := r * (0.14 if kind == "keep" else 0.08)
		var by := hgt * 0.8
		var top := Vector3(0, by + th, 0)
		var cd := Color(0.3, 0, 0)
		var cu := Color(1, 0, 0)
		for i in 6:
			var a0 := TAU * i / 6.0
			var a1 := TAU * (i + 1) / 6.0
			var p0 := Vector3(cos(a0) * tw, by, sin(a0) * tw)
			var p1 := Vector3(cos(a1) * tw, by, sin(a1) * tw)
			var q0 := Vector3(cos(a0) * tw * 0.7, by + th * 0.85, sin(a0) * tw * 0.7)
			var q1 := Vector3(cos(a1) * tw * 0.7, by + th * 0.85, sin(a1) * tw * 0.7)
			_sil_tri(st, p0, cd, q1, cd, q0, cd)
			_sil_tri(st, p0, cd, p1, cd, q1, cd)
			_sil_tri(st, q0, cu, q1, cu, top, cu)
	return st.commit()


func _sil_tri(st: SurfaceTool, a: Vector3, ca: Color, b: Vector3, cb: Color, c: Vector3, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


func _silhouette_tick() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	for e in silhouettes:
		var c: Vector3 = e[1]
		var d := Vector2(cp.x - c.x, cp.z - c.z).length()
		var m: MeshInstance3D = e[0]
		m.visible = d > (SIL_SHOW - 15.0 if m.visible else SIL_SHOW)


## Drifting spores/pollen near the camera (Thornwood only).
func _spores() -> void:
	spores = GPUParticles3D.new()
	spores.amount = 90
	spores.lifetime = 6.0
	spores.emitting = false
	spores.local_coords = false
	spores.visibility_aabb = AABB(Vector3(-30, -15, -30), Vector3(60, 30, 60))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 5, 16)
	pm.direction = Vector3(0.3, 1, 0.1)
	pm.spread = 60.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.7
	pm.gravity = Vector3(0.15, 0.08, 0.05)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.15
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.15, 1.0))
	fade.add_point(Vector2(0.8, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = fade
	pm.scale_curve = ct
	var grad := Gradient.new()
	grad.set_color(0, Color(0.92, 1.0, 0.55))
	grad.set_color(1, Color(0.86, 0.66, 1.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_initial_ramp = gt
	spores.process_material = pm
	var q := SphereMesh.new()
	q.radius = 0.07
	q.height = 0.14
	q.radial_segments = 6
	q.rings = 3
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.emission_enabled = true
	m.emission = Color(0.9, 0.85, 0.7)
	m.emission_energy_multiplier = 1.4
	q.material = m
	spores.draw_pass_1 = q
	spores.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spores)


func _thornwood_tick(delta: float, night: float) -> void:
	sil_t -= delta
	if sil_t <= 0.0:
		sil_t = 0.25
		_silhouette_tick()
	var cam := get_viewport().get_camera_3d()
	var want := 0.0
	if cam:
		var c := Game.cell_center(THORN_CELL.x, THORN_CELL.y)
		var d := Vector2(cam.global_position.x - c.x, cam.global_position.z - c.z).length()
		want = clampf(1.0 - (d - 90.0) / 110.0, 0.0, 1.0)
	thorn_amt = move_toward(thorn_amt, want, delta * 0.5)
	if thorn_amt > 0.001:
		# soft moss-green fog with a lilac lean; brighter than gloomy
		var tint := Color(0.66, 0.80, 0.62).lerp(Color(0.74, 0.66, 0.86), 0.35) * (1.0 - night * 0.6)
		tint.a = 1.0
		env.fog_light_color = env.fog_light_color.lerp(tint, thorn_amt * 0.75)
		env.fog_density += 0.0022 * thorn_amt
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.74, 0.80, 0.70), thorn_amt * 0.3)
	spores.emitting = thorn_amt > 0.25
	if cam and spores.emitting:
		spores.global_position = cam.global_position - cam.global_transform.basis.z * 9.0
		spores.amount_ratio = clampf(thorn_amt, 0.3, 1.0)


# ------------------------------------------------------------------ test hook

func _autoshot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().process_frame
	Game.hud.title_open = false
	Game.hud.title.visible = false
	get_tree().paused = false
	# let the HUD end its live title flyover first: it restores the saved time
	# of day, which would otherwise undo the first view's "time" (night shot = day)
	await get_tree().process_frame
	await get_tree().process_frame
	var p = Game.player
	var shots: Array = home.debug_views()
	shots.append_array(world.debug_views())
	# graphics views: time-of-day and weather
	var n1: Dictionary = shots[0].duplicate()
	n1["name"] = "10_night"
	n1["time"] = 22.5
	shots.append(n1)
	var n2: Dictionary = shots[0].duplicate()
	n2["name"] = "11_sunset"
	n2["time"] = 18.3
	shots.append(n2)
	for s in shots.duplicate():
		if s.has("boat"):
			var st: Dictionary = s.duplicate()
			st["name"] = "12_storm"
			st["weather"] = "storm"
			shots.append(st)
			var ra: Dictionary = s.duplicate()
			ra["name"] = "13_rain_dusk"
			ra["weather"] = "rain"
			ra["time"] = 18.0
			shots.append(ra)
			break
	if shots.size() > 3:
		var lh: Dictionary = shots[3].duplicate()
		lh["name"] = "14_lighthouse_night"
		lh["time"] = 23.5
		shots.append(lh)
	# art views: bramble close-up, a bomb blast, Thornwood air and the horizon
	var art: Dictionary = shots[5 if shots.size() > 5 else 0].duplicate()
	art["name"] = "15_bramble"
	art["spawn"] = "bramble"
	shots.append(art)
	var bm: Dictionary = shots[0].duplicate()
	bm["name"] = "16_explosion"
	bm["spawn"] = "boom"
	shots.append(bm)
	shots.append({"name": "17_thornwood_air", "boat": true, "pos": Game.cell_center(0, 0) + Vector3(72, 0, 72), "yaw": PI * 1.25, "pitch": -0.12, "thorn": true})
	shots.append({"name": "18_horizon", "boat": true, "pos": Game.cell_center(2, 3) + Vector3(0, 0, -150), "yaw": PI * 0.5, "pitch": -0.04})
	shots.append({"name": "N1_naval_foes", "boat": true, "pos": Vector3(160, 0, 380), "yaw": PI + 0.25, "pitch": -0.16, "heading": 0.0, "spawn": "naval"})   # naval agent: --only=N
	# --only=W : the friendly sea giants (sea_giants.gd), boat parked beside each
	for gw in [["W1_humpback", "humpback", 24.0, 11.0], ["W2_blue", "blue", 34.0, 11.0], ["W3_turtle", "turtle", 18.0, 11.0], ["W4_manta", "manta", 16.0, 11.0], ["W5_sunfish", "sunfish", 13.0, 11.0], ["W6_talk", "humpback", 13.0, 11.0], ["W7_turtle_night", "turtle", 18.0, 22.0], ["W8_humpback_far", "humpback", 90.0, 17.5]]:
		shots.append({"name": gw[0], "boat": true, "pos": Vector3.ZERO, "giant": gw[1], "giant_d": gw[2], "time": gw[3], "pitch": -0.16, "spawn": "talk" if gw[0] == "W6_talk" else ""})
	# --only=B : Old Rudder close-ups (heading 0 = +Z; wind from astern unless set)
	var bsea: Vector3 = home.to_global(Vector3(150, 0, 30))
	shots.append({"name": "B1_boat_quarter", "boat": true, "pos": bsea, "yaw": PI + 0.7, "pitch": -0.28, "heading": 0.0, "wind": Vector2(0, 1)})
	shots.append({"name": "B2_boat_side", "boat": true, "pos": bsea, "yaw": PI * 0.5, "pitch": -0.12, "heading": 0.0, "wind": Vector2(0, 1)})
	shots.append({"name": "B3_boat_bow", "boat": true, "pos": bsea, "yaw": 0.6, "pitch": -0.18, "heading": 0.0, "wind": Vector2(0, 1)})
	shots.append({"name": "B4_boat_cross", "boat": true, "pos": bsea, "yaw": PI * 0.5 + 0.5, "pitch": -0.2, "heading": 0.0, "wind": Vector2(1, 0)})
	shots.append({"name": "B5_boat_headon", "boat": true, "pos": bsea, "yaw": PI * 0.5 + 0.4, "pitch": -0.2, "heading": 0.0, "wind": Vector2(0, -1)})
	shots.append({"name": "B6_boat_night", "boat": true, "pos": bsea, "yaw": PI + 0.5, "pitch": -0.2, "heading": 0.0, "wind": Vector2(0, 1), "time": 22.5})
	shots.append({"name": "B7_boat_top", "boat": true, "pos": bsea, "yaw": PI + 0.3, "pitch": -0.75, "heading": 0.0, "wind": Vector2(0.6, 0.8)})
	# ocean swell: a storm and a flat-calm day (B8/B9)
	shots.append({"name": "B8_boat_storm", "boat": true, "pos": bsea, "yaw": PI * 0.5 + 0.6, "pitch": -0.16, "heading": 0.0, "wind": Vector2(0.8, 0.6), "weather": "storm", "wind_s": 1.0})
	shots.append({"name": "B9_boat_calm", "boat": true, "pos": bsea, "yaw": PI + 0.9, "pitch": -0.2, "heading": 0.0, "wind": Vector2(0, 1), "wind_s": 0.25})
	# --only=LV : Grumbletide at the chart's edge (leviathan_edge.gd), "lev_t" s into the toss
	for lv in [["LV1_rise", 2.2, 11.0, ""], ["LV2_scoop", 3.3, 11.0, ""], ["LV3_toss", 4.6, 11.0, ""], ["LV4_night", 2.4, 22.5, ""], ["LV5_storm", 2.5, 15.0, "storm"], ["LV6_land", 6.0, 11.0, ""]]:
		shots.append({"name": lv[0], "boat": true, "pos": Vector3(820, 0, -150), "yaw": PI * 0.5, "pitch": -0.2, "heading": PI * 0.5, "spawn": "leviathan", "lev_t": lv[1], "time": lv[2], "weather": lv[3]})
	# ambient views: cut grass, butterflies, dolphins, pastures, fireflies, a crab
	var tries := 0
	while critters == null and tries < 240:
		tries += 1
		await get_tree().process_frame
	if critters:
		var cut_p := _nearest_patch(home.spawn_point())
		if cut_p:
			shots.append(_look_at_view("40_grass_cut", cut_p.global_position, 4.2, 0.6, {"spawn": "grasscut"}))
		var bf = _slot_near("butterfly", home.spawn_point())
		if bf:
			shots.append(_look_at_view("41_butterflies", bf["pos"] + Vector3(0, 0.6, 0), 4.5, 2.2))
		shots.append({"name": "42_dolphins", "boat": true, "pos": home.to_global(Vector3(150, 0, 30)), "yaw": PI * 0.5 + PI + 0.5, "pitch": -0.12, "spawn": "dolphins"})
		var hub_c := Game.cell_center(2, 2)
		var sh = _slot_near("sheep", hub_c + Vector3(-40, 2, 0))
		if sh:
			shots.append(_look_at_view("43_pasture", sh["pos"], 8.0, 1.5, {"pitch": -0.32}))
		var ff = _slot_near("firefly", home.spawn_point())
		if ff:
			shots.append(_look_at_view("44_fireflies", ff["pos"] + Vector3(0, 0.8, 0), 4.5, 2.0, {"time": 22.0}))
		var cr = _slot_near("crab", home.spawn_point())
		if cr:
			shots.append(_look_at_view("45_beach_crab", cr["pos"], 3.2, 1.2, {"pitch": -0.38}))
		shots.append_array(load("res://scripts/living_world.gd").debug_views(self))   # --only=LW : living world
	shots.append_array(preload("res://scripts/isle_extras.gd").debug_views(self))   # --only=XT : island extras (islandcontent agent)
	shots.append_array(load("res://scripts/ux_views.gd").debug_views(self))   # --only=UX : arrival views at every custom island (UX agent)
	# --only=4 renders just the views whose names start with "4" (ambient views)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			var pre := a.substr(7)
			shots = shots.filter(func(v): return str(v["name"]).begins_with(pre))
	var spawned: Array = []
	for s in shots:
		for n in spawned:
			if is_instance_valid(n):
				n.queue_free()
		spawned.clear()
		# click through any story dialog a previous view triggered (it would
		# otherwise cover the bottom of every later shot)
		for k in 40:
			if not Game.hud.dialog_active or Game.hud.choosing:
				break
			Game.hud.advanced.emit()
			await get_tree().process_frame
		time_of_day = s.get("time", 11.0)
		forced_weather = s.get("weather", "")
		if has_node("WeatherMoments"):
			get_node("WeatherMoments").force = s.get("moment", "")
		if forced_weather == "storm":
			weather_amt = 1.0
			storm_amt = 1.0
			flash = 0.0
		elif forced_weather == "rain":
			weather_amt = 0.55
			storm_amt = 0.0
		else:
			weather_amt = 0.0
			storm_amt = 0.0
		if s.has("giant") and has_node("SeaGiants"):   # park beside a sea giant, looking at it
			var gv: Dictionary = get_node("SeaGiants").shot_view(str(s["giant"]), float(s["giant_d"]))
			s["pos"] = gv["pos"]
			s["heading"] = gv["heading"]
			s["yaw"] = gv["yaw"]
		if s.has("boat"):
			Game.boat.unlocked = true
			Game.boat.global_position = s["pos"]
			Game.boat.rotation.y = s.get("heading", s.get("yaw", 0.0))
			if not p.in_boat:
				Game.boat.board()
			Game.boat.sail_up = true
			if s.has("wind"):
				Game.set_meta("wind_lock", true)
				Game.wind_dir = s["wind"]
				Game.wind_strength = s.get("wind_s", 0.7)
		else:
			if p.in_boat:
				Game.boat.occupied = false
				p.exit_boat(s["pos"])
			p.global_position = s["pos"]
			p.velocity = Vector3.ZERO
		p.model.rotation.y = s.get("face", 0.0)
		Game.rig.yaw = s.get("yaw", PI)
		Game.rig.pitch = s.get("pitch", -0.3)
		Game.rig.snap()
		if s.has("items"):
			for it in s["items"]:
				Game.give_item(it, false)
		if s.has("aim"):
			p.aiming = true
		thorn_amt = 1.0 if s.get("thorn", false) else 0.0
		var sp: String = s.get("spawn", "")
		var base: Vector3 = p.global_position
		if sp != "":
			await get_tree().process_frame
		var cf := Vector3(-sin(Game.rig.yaw), 0, -cos(Game.rig.yaw))
		if Game.rig.cam:
			cf = -Game.rig.cam.global_transform.basis.z
			cf.y = 0.0
			cf = cf.normalized()
		var side := cf.cross(Vector3.UP)
		if sp == "bramble":
			spawned.append(Toon.bramble(self, base + cf * 2.5 + side * 1.5 + Vector3(0, -0.1, 0), Vector3(3, 2, 1)))
			spawned.append(Toon.bramble(self, base + cf * 4.5 - side * 2.0 + Vector3(0, -0.1, 0), Vector3(2, 3, 2)))
		for i in 50:
			await get_tree().process_frame
			if s.has("heading"):   # boat close-ups: drift slowly so the camera holds its angle
				Game.boat.speed = minf(Game.boat.speed, 2.5)
			if i == 41 and sp == "boom":
				Fx.explosion(base + cf * 7.0 + Vector3(0, 0.3, 0), 3.0)
			if i == 1 and s.get("setup") is Callable:   # a view can stage its own scene (e.g. battle truce crews)
				(s["setup"] as Callable).call()
			if i == 1 and sp == "naval" and has_node("NavalEncounters"):
				get_node("NavalEncounters").call("shot_lineup", base, cf, side)
			if i == 1 and sp == "leviathan" and has_node("LeviathanEdge"):
				get_node("LeviathanEdge").call("debug_start", float(s.get("lev_t", 2.0)))
			if i == 30 and sp == "talk" and has_node("SeaGiants"):
				var sgm = get_node("SeaGiants")
				sgm.talk(sgm.giant(str(s["giant"])))
			if i == 1 and sp == "dolphins" and critters:
				critters.spawn_dolphins()
			if i == 43 and sp == "grasscut":
				var gp := _nearest_patch(base)
				if gp:
					gp.on_hit(1, gp.global_position + (base - gp.global_position).normalized() * 1.2, "horse")
		var img := get_viewport().get_texture().get_image()
		img.save_png(dir + "/" + s["name"] + ".png")
		print("shot ", s["name"])
		if sp == "leviathan" and has_node("LeviathanEdge"):
			get_node("LeviathanEdge").call("debug_abort")
	get_tree().quit()


func _nearest_patch(p: Vector3) -> Node3D:
	var best: Node3D = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("cuttable_grass"):
		var d: float = (n as Node3D).global_position.distance_to(p)
		if d < bd:
			bd = d
			best = n
	return best


func _slot_near(type: String, p: Vector3):
	var best = null
	var bd := 1e9
	for s in critters.slots:
		if s["type"] == type:
			var d: float = (s["pos"] as Vector3).distance_to(p)
			if d < bd:
				bd = d
				best = s
	return best


## A screenshot view with Wren `dist` metres from `target`, camera looking at it.
func _look_at_view(n: String, target: Vector3, dist: float, side: float, extra: Dictionary = {}) -> Dictionary:
	var c := Game.cell_center(Game.cell_of(target).x, Game.cell_of(target).y)
	var d := Vector3(target.x - c.x, 0, target.z - c.z)
	d = -d.normalized() if d.length() > 0.1 else Vector3.FORWARD
	# stand on the inland side, looking outward at the target
	var right := d.cross(Vector3.UP)
	var pos := target - d * dist + right * side
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 20, 0), pos - Vector3(0, 10, 0), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		pos.y = hit.position.y + 0.3
	var look := target - pos
	var v := {"name": n, "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": -0.22, "face": atan2(look.x, look.z)}
	v.merge(extra, true)
	return v


## --perf: average frame time / draw calls over 300 frames at a few views.
func _perf() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().process_frame
	Game.hud.title_open = false
	Game.hud.title.visible = false
	get_tree().paused = false
	for i in 30:
		await get_tree().process_frame
	var lt := Time.get_ticks_msec()
	var GM = load("res://scripts/gfx_mesh.gd")
	while GM.lods_pending() > 0:   # background LOD generation (gfx_mesh.gd) loads the CPU
		await get_tree().process_frame
	print("PERF   LODs: %d meshes, finished %d ms after measuring began" % [GM.lods_done, Time.get_ticks_msec() - lt])
	if has_node("PerfCull"):
		get_node("PerfCull").dump_processing()
		get_node("PerfCull").dump_roots()
	var p = Game.player
	var views := [
		["gullhaven", home.spawn_point(), PI, -0.3, false],
		["windmere", Game.cell_center(2, 2) + Vector3(-84, 2.9, 4), -1.33, -0.05, false],   # Gull Square, looking up the spiral city
		["sailing", home.to_global(Vector3(150, 0, 30)), PI * 1.5, -0.12, true],
	]
	if world.galecrag and world.galecrag.has_method("entry_point"):
		views.append(["galecrag_keep", world.galecrag.entry_point(), PI, -0.2, false])
	# the newer islands (on foot; ground found by a ray once their colliders exist)
	views.append(["veggie", _perf_ground(Game.cell_center(0, 2) + Vector3(0, 0, 40)), PI, -0.2, false])
	views.append(["beegee", _perf_ground(Game.cell_center(2, 3) + Vector3(0, 0, 40)), PI, -0.2, false])
	views.append(["spike_resort", _perf_ground(Game.cell_center(1, 3) + Vector3(-100, 0, 22)), PI, -0.2, false])
	views.append(["spike_pickleball", _perf_ground(Game.cell_center(1, 3) + Vector3(104, 0, 14)), PI, -0.2, false])
	views.append(["battle_isle", _perf_ground(Game.cell_center(2, 0) + Vector3(0, 0, 45)), PI, -0.2, false])
	var nfront = world.get_node_or_null("NorthFront") if world else null   # northfront agent: the secret northern row
	if nfront and nfront.has_method("perf_views"):
		for nv in nfront.perf_views():
			var nva: Array = nv
			nva.append(_nf_perf_pre.bind(22.5 if str(nva[0]) == "nf_field_night" else 11.0))
			views.append(nva)
	# today's content: [name, pos, yaw, pitch, boat, pre (after placing), hold (every measured frame)]
	views.append(["lullaby", _perf_ground(Game.cell_center(4, 2) + Vector3(0, 0, 40)), 0.0, -0.2, false])
	views.append(["lullaby_sea", Game.cell_center(4, 2) + Vector3(0, 0, 150), 0.0, -0.1, true])
	var cats_c: Vector3 = Game.cell_center(1, 6)   # Cats of various sizes: each dock looking inland, 100 cats
	var cats_isle = load("res://scripts/cats_island.gd")
	for ck in [["cats", cats_isle.DOCK_J], ["cats_desert", cats_isle.DOCK_D]]:
		var ca: float = ck[1]
		var cp: Vector3 = cats_c + Vector3(cos(ca), 0, sin(ca)) * (float(cats_isle.coast(ca)) - 12.0)
		views.append([ck[0], _perf_ground(cp), atan2(cos(ca), sin(ca)), -0.15, false])
	views.append(["cats_pyramid", _perf_ground(cats_c + Vector3(40, 0, 12)), -PI * 0.5, 0.05, false])   # the pyramid from the sphinx avenue
	var sg = get_node_or_null("SeaGiants")
	if sg:
		var sv: Dictionary = sg.shot_view("humpback", 30.0)
		views.append(["sea_giants", sv["pos"], sv["yaw"], -0.1, true, func(): Game.boat.rotation.y = sv["heading"]])
	views.append(["glide_veggie", _perf_ground(Game.cell_center(0, 2)), PI, -0.25, false, _perf_glide_pre, _perf_glide_hold])
	var lev = get_node_or_null("LeviathanEdge")
	if lev:
		views.append(["leviathan", Vector3(825, 0, -150), PI * 0.5, -0.1, true, func(): lev.debug_start(2.3), func(): lev.st = 2.3])
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perfview="):
			only = a.substr(11)
	if only != "":
		views = views.filter(func(v): return str(v[0]) in only.split(","))
	for v in views:
		if v[4]:
			Game.boat.unlocked = true
			Game.boat.global_position = v[1]
			if not p.in_boat:
				Game.boat.board()
		else:
			if p.in_boat:
				Game.boat.occupied = false
				p.exit_boat(v[1])
			p.global_position = v[1]
			p.velocity = Vector3.ZERO
		Game.rig.yaw = v[2]
		Game.rig.pitch = v[3]
		Game.rig.snap()
		if v.size() > 5:
			await v[5].call()
		var hold: Callable = v[6] if v.size() > 6 else Callable()
		for i in 60:
			await get_tree().process_frame
			if hold.is_valid():
				hold.call()
		var t0 := Time.get_ticks_usec()
		perf_acc = [0, 0, 0]
		var vrid := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vrid, true)
		var gpu := 0.0
		var rcpu := 0.0
		var dc := 0.0
		var objs := 0.0
		var cpu := 0.0
		var phy := 0.0
		var prims := 0.0
		for i in 300:
			await get_tree().process_frame
			if hold.is_valid():
				hold.call()
			dc +=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
			prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
			cpu += Performance.get_monitor(Performance.TIME_PROCESS)
			phy += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
			rcpu += RenderingServer.viewport_get_measured_render_time_cpu(vrid)
		var ms := (Time.get_ticks_usec() - t0) / 300000.0
		print("PERF   main ticks: fx %.2f ms, sky %.2f ms, grass %.2f ms; render cpu %.2f ms, gpu %.2f ms" % [perf_acc[0] / 300000.0, perf_acc[1] / 300000.0, perf_acc[2] / 300000.0, rcpu / 300.0, gpu / 300.0])
		print("PERF %s: %.2f ms/frame (%.0f fps), %.0f draw calls, %.0f objects, %.0fk tris, cpu process %.2f ms, physics %.2f ms, %d nodes" % [v[0], ms, 1000.0 / ms, dc / 300.0, objs / 300.0, prims / 300000.0, cpu / 300.0 * 1000.0, phy / 300.0 * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--perfshot="):   # a screenshot per view (visual A/B of perf changes)
				get_viewport().get_texture().get_image().save_png(a.substr(11).path_join(str(v[0]) + ".png"))
		if "--perfgpu" in OS.get_cmdline_user_args() and v[0] == "sailing":
			print("PERFGPU at ", v[0])
			await _perf_gpu_knobs()
		if v[0] == "leviathan" and has_node("LeviathanEdge"):
			get_node("LeviathanEdge").debug_abort()
		if v[0] == "glide_veggie" and Game.player.glider and Game.player.glider.worn:
			Game.player.glider.stow("")
	get_tree().quit()


## --perfview=glide_veggie: strap on a Sky Port glider and glide in over Veggie
## Island from the south, 95 m up (the camera follows her, the flock is near).
func _perf_glide_pre() -> void:
	var vi = world.veggie_isle if "veggie_isle" in world else null
	var pyr = vi.pyramids if vi != null and "pyramids" in vi else null
	if pyr == null:
		return
	Game.player.global_position = pyr.rack.global_position + Vector3(0, 0.3, 0.8)
	await get_tree().process_frame
	Game.unlock_time = 0.0
	pyr.rack.interact()
	await get_tree().process_frame
	var g = Game.player.glider
	if g == null:
		return
	Game.player.global_position = vi.global_position + Vector3(0, 95, 170)
	g.launch(Vector3(0, 0, -1), 13.0)
	g.test_input = Vector2(0, 0.3)


func _perf_glide_hold() -> void:
	var g = Game.player.glider
	if g != null and not g.worn:
		_perf_glide_pre()


## --perfview=nf_* (northfront agent): open the secret northern row, set the hour.
func _nf_perf_pre(hour: float) -> void:
	Game.set_flag("north_front_open")
	time_of_day = hour


## Highest collider under (x, z) (mask 1), else sea level + 2 m.
func _perf_ground(at: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 400.0, at.z), Vector3(at.x, -5.0, at.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position + Vector3(0, 1.0, 0)) if hit else Vector3(at.x, 2.0, at.z)


## --perf --perfgpu: GPU ms at the current view with one feature off at a time.
func _perf_gpu_knobs() -> void:
	var vp := get_viewport()
	var vrid := vp.get_viewport_rid()
	var knobs := [
		["baseline", func(): pass, func(): pass],
		["no msaa", func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = Viewport.MSAA_2X],
		["no sun shadow", func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true],
		["no glow", func(): env.glow_enabled = false, func(): env.glow_enabled = true],
		["no water", func(): water.visible = false, func(): water.visible = true],
		["water half grid", func(): water.mesh = Ocean.grid_mesh(2.5, 60.0, 1.16), func(): water.mesh = Ocean.grid_mesh()],
		["half res 3d", func(): vp.scaling_3d_scale = 0.5, func(): vp.scaling_3d_scale = 1.0],
	]
	for k in knobs:
		k[1].call()
		for i in 30:
			await get_tree().process_frame
		var g := 0.0
		for i in 120:
			await get_tree().process_frame
			g += RenderingServer.viewport_get_measured_render_time_gpu(vrid)
		print("PERFGPU %s: gpu %.2f ms" % [k[0], g / 120.0])
		k[2].call()


class Barrel extends Area3D:
	var t := 0.0
	var model: Node3D
	var got := false

	func _ready() -> void:
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.0
		cs.shape = sh
		cs.position.y = 0.4
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		Toon.cyl(model, 0.55, 0.55, 1.1, Color("b5793e"), Vector3(0, 0.3, 0), Vector3(0, 0, 80))
		Toon.cyl(model, 0.58, 0.58, 0.1, Color("6b4423"), Vector3(0.35, 0.3, 0), Vector3(0, 0, 80), false)
		Toon.cyl(model, 0.58, 0.58, 0.1, Color("6b4423"), Vector3(-0.35, 0.3, 0), Vector3(0, 0, 80), false)
		var flag := Node3D.new()
		model.add_child(flag)
		Toon.cyl(flag, 0.03, 0.03, 1.4, Color("7a4a24"), Vector3(0, 1.3, 0))
		Toon.box(flag, Vector3(0.5, 0.35, 0.03), Color("ffd23f"), Vector3(0.26, 1.8, 0))
		t = randf() * 10.0

	func _process(delta: float) -> void:
		t += delta
		model.position.y = sin(t * 1.6) * 0.15
		model.rotation.y += delta * 0.3
		var p = Game.player
		if p and not got:
			var r := 4.0 if p.in_boat else 1.8
			if p.global_position.distance_to(global_position) < r:
				_collect()

	func on_hit(_d: int, _f: Vector3, _h: String) -> void:
		_collect()

	func _collect() -> void:
		if got:
			return
		got = true
		Game.add_glass(5)
		Game.hud.toast("Floating barrel! +5 {cur}")
		PropsScript.fx_burst(global_position + Vector3(0, 0.5, 0), Color("b5793e"), 8)
		queue_free()
