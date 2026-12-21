extends Node3D
## Shard of Eternity — CHAPTER IV: THE FROZEN SPIRE OF BOREAS (4x Expanded!)
## Alpine blizzard plateau (220x220m), ~22.5m whiteout fog, realistic GPU Fire Beacons,
## Astronomer Lyra (spoiler-free), Star-Clock with 3D Celestial Sky-Arch Symbols,
## Mystical Beast: Skadi-Fang the Glacier Chimera (drops Frozen Tuning Fork!),
## Singing Ice Chime Organ with 3D Crystal Melody Wave + Audible Wind Echo Stone,
## and Boss: Valkor guarding the Frost-Shard & Ascension Gate to Ch. V!

const Tex := preload("res://scripts/soe_textures.gd")
const Shaders := preload("res://scripts/soe_shaders.gd")
const Sculpt := preload("res://scripts/soe_sculptor.gd")
const Assets := preload("res://scripts/soe_assets.gd")
const InterScr := preload("res://scripts/soe_interactable.gd")
const SprigganScr := preload("res://scripts/soe_spriggan.gd")
const DungeonsScr := preload("res://scripts/soe_dungeons.gd")

# Compass rotation angles (0=East/Dawn, 1=South/Noon, 2=West/Dusk, 3=North/Midnight)
const DIR_ANGLES := [-PI * 0.5, PI, PI * 0.5, 0.0]
const STAR_TARGETS := [0, 3, 2]  # Sol->East(Gold Sun Arch), Luna->North(Violet Moon Arch), Stella->West(Cyan Star Arch)
const CHIME_SOLUTION := [0, 3, 2, 1]

var state: Node = null

var _env: Environment
var _sky_mat: ShaderMaterial
var _flicker_lights: Array[Dictionary] = []
var _floating_props: Array[Dictionary] = []
var _lyra_eyelids: Array = []
var _lyra_blink: float = 3.1
var _lyra_talks: int = 0

var _star_phases: Array[int] = [1, 1, 0]
var _star_lights: Array[OmniLight3D] = []
var _lantern_vault_inter: Node3D

var _chime_step: int = 0
var _chime_lights: Array[OmniLight3D] = []
var _aegis_chest_inter: Node3D
var _echo_playing: bool = false

var _glacier_wall_vis: Node3D
var _glacier_wall_body: StaticBody3D

var _wisp_root: Node3D
var _wisp_wing_l: Node3D
var _wisp_wing_r: Node3D
var _wisp_guide_timer: float = 0.0
var _wisp_guide_target: Vector3 = Vector3.ZERO
var _zone_timer: float = 0.0
var _party_dancers: Array[Node3D] = []


class _FrostCrate extends Node3D:
	var state_ref: Node = null
	var broken: bool = false
	var reward_kind: String = "gold"
	var display_name: String = "Frostbound Supply Crate"
	var visual_node: Node3D
	var static_body: StaticBody3D
	var click_area: Area3D
	var burst_fx: CPUParticles3D

	func smash() -> void:
		if broken:
			return
		broken = true
		remove_from_group("soe_breakables")
		if is_instance_valid(visual_node):
			visual_node.visible = false
		if is_instance_valid(static_body):
			static_body.collision_layer = 0
		if is_instance_valid(click_area):
			click_area.collision_layer = 0
		if is_instance_valid(burst_fx):
			burst_fx.restart()
			burst_fx.emitting = true
		if state_ref != null:
			state_ref.crates_smashed += 1
			state_ref.play_sfx("crate_break", 0.90, 0.08)
			if reward_kind == "tonic":
				state_ref.add_item("hearth_tonic")
				state_ref.narrate("Ice shards burst—inside sits a Vial of Hearth Tonic!", "Narrator", 4.5, global_position + Vector3(0, 1.5, 0))
			else:
				state_ref.add_coins(4)
				state_ref.narrate("Frozen planks crack—4 silver Boreas Crowns chime on the ice!", "Narrator", 4.5, global_position + Vector3(0, 1.5, 0))


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_frost_environment()
	_build_glacier_terrain_and_snow()
	_build_ice_spires_and_lanterns()
	_build_arrival_arch_and_lyra()
	_build_star_clock_puzzle()
	_build_icicle_chime_organ()
	_build_eastern_skadi_basin()
	_build_frozen_fire_beacons()
	_build_glacier_gate_and_valkor()
	_build_frost_crates()
	_build_lumina_wisp()
	DungeonsScr.attach_to_realm(self, state, 4, _env)
	if state != null and state.is_victory_party():
		_build_frost_party_festival()
	if state != null:
		state.sun_sight_triggered.connect(_on_sun_sight_guide)


func _new_inter() -> Node3D:
	var n: Node3D = InterScr.new()
	n.set("state", state)
	return n


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	if _env != null and state != null and not bool(state.in_dungeon):
		var party_on: bool = state.is_victory_party()
		var sight_bonus := 15.0 if float(state.sun_sight_timer) > 0.0 else 0.0
		var lantern_bonus := 10.0 if bool(state.has_frostfire_lantern) else 0.0
		var beacon_bonus := float(int(state.frost_beacons_lit)) * 4.5
		var clear_bonus := 14.0 if bool(state.flags.get("valkor_defeated", false)) else 0.0
		var target_end := 130.0 if party_on else (22.5 + sight_bonus + lantern_bonus + beacon_bonus + clear_bonus)
		_env.fog_depth_end = lerpf(_env.fog_depth_end, target_end, clampf(delta * 2.0, 0.0, 1.0))
		var target_vden := 0.005 if party_on else (0.015 if (float(state.sun_sight_timer) > 0.0 or clear_bonus > 0.0) else maxf(0.016, 0.038 - (0.008 if bool(state.has_frostfire_lantern) else 0.0) - float(int(state.frost_beacons_lit)) * 0.005))
		_env.volumetric_fog_density = lerpf(_env.volumetric_fog_density, target_vden, clampf(delta * 2.0, 0.0, 1.0))
	for di in _party_dancers.size():
		var dn := _party_dancers[di]
		if is_instance_valid(dn):
			dn.position.y = absf(sin(t * 5.0 + float(di) * 1.1)) * 0.16
			dn.rotation.z = sin(t * 2.5 + float(di)) * 0.06

	if state != null:
		var star_done: bool = bool(state.flags.get("star_clock_solved", false))
		for si in _star_lights.size():
			var sl := _star_lights[si]
			if is_instance_valid(sl):
				if star_done or _star_phases[si] == STAR_TARGETS[si]:
					sl.light_energy = 2.8
				else:
					sl.light_energy = 1.0

	_lyra_blink -= delta
	var lb := _lyra_blink <= 0.13
	if _lyra_blink <= 0.0:
		_lyra_blink = randf_range(3.0, 5.4)
	for lid in _lyra_eyelids:
		if is_instance_valid(lid):
			(lid as Node3D).scale.y = 1.45 if lb else 0.05
			(lid as Node3D).position.y = 0.028 if lb else 0.036

	for entry in _flicker_lights:
		var lt: OmniLight3D = entry["light"]
		if is_instance_valid(lt):
			lt.light_energy = float(entry["base"]) + sin(t * 6.5 + float(entry["phase"])) * 0.28
	for fp in _floating_props:
		var nd: Node3D = fp["node"]
		if is_instance_valid(nd) and nd.visible:
			nd.position.y = float(fp["base_y"]) + sin(t * 2.4 + float(fp["phase"])) * 0.14
			nd.rotate_y(delta * float(fp["spin"]))

	_update_lumina_wisp(delta, t)
	_zone_timer += delta
	if _zone_timer >= 0.35:
		_zone_timer = 0.0
		_check_frost_zones()


# ============================================================================
# 1. BLIZZARD WHITEOUT (~22.5M) & AURORA SKY
# ============================================================================
func _build_frost_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = Shaders.make_twilight_sky_material()
	_sky_mat.set_shader_parameter("horizon_color", Color(0.32, 0.48, 0.64))
	_sky_mat.set_shader_parameter("mid_sky_color", Color(0.12, 0.22, 0.38))
	_sky_mat.set_shader_parameter("zenith_color", Color(0.05, 0.10, 0.22))
	_sky_mat.set_shader_parameter("halo_violet", Color(0.36, 0.88, 1.0))
	sky.sky_material = _sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.40, 0.56, 0.72)
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96
	env.tonemap_white = 4.8

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.42, 0.56, 0.72)
	env.fog_light_energy = 0.92
	env.fog_depth_begin = 5.5
	env.fog_depth_end = 22.5
	env.fog_depth_curve = 1.16
	env.fog_sky_affect = 0.82

	env.glow_enabled = true
	env.glow_intensity = 0.38
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.35
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.45
	env.ssao_detail = 0.65

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.038
	env.volumetric_fog_albedo = Color(0.62, 0.78, 0.92)
	env.volumetric_fog_emission = Color(0.04, 0.07, 0.10)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 40.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.76, 0.90, 1.0)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.64
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.rotation_degrees = Vector3(-40.0, 32.0, 0.0)
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.50, 0.82, 1.0)
	rim.light_energy = 0.32
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-22.0, -148.0, 0.0)
	add_child(rim)


# ============================================================================
# 2. 4X EXPANDED GLACIER PLATEAU, MIRROR ICE & SNOWFALL (220x220m!)
# ============================================================================
func _build_glacier_terrain_and_snow() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(220.0, 2.0, 220.0)
	col.shape = bs
	col.position = Vector3(0.0, -1.0, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)

	var ice_mat := Tex.make_material("glacier_ice", Color(0.86, 0.94, 1.0), 0.24, 0.14, Vector3(34, 34, 1))
	add_child(_make_flat_decal(Vector3(214.0, 0.12, 214.0), Vector3(0.0, -0.06, 0.0), ice_mat))

	var marble := Tex.make_material("frost_marble", Color(0.84, 0.90, 0.96), 0.68, 0.08, Vector3(0.34, 0.34, 0.34), true, 0.82)
	var path_ns := Tex.make_material("frost_marble", Color(0.80, 0.88, 0.95), 0.70, 0.06, Vector3(2.4, 24, 1))
	var path_ew := Tex.make_material("frost_marble", Color(0.80, 0.88, 0.95), 0.70, 0.06, Vector3(16, 2.4, 1))

	add_child(_make_flat_decal(Vector3(6.0, 0.16, 144.0), Vector3(0.0, 0.08, 3.0), path_ns))
	add_child(_make_flat_decal(Vector3(44.0, 0.16, 4.6), Vector3(-20.0, 0.08, 4.0), path_ew))
	add_child(_make_flat_decal(Vector3(44.0, 0.16, 4.6), Vector3(20.0, 0.08, -4.0), path_ew))

	for isl in [
		[Vector3(0.0, 0.09, 67.0), 9.6],      # Arrival Landing & Lyra's Hearth
		[Vector3(0.0, 0.09, 26.0), 12.6],     # Star-Clock Observatory Plaza!
		[Vector3(-40.0, 0.09, 4.0), 12.2],    # West Singing Ice Chime Organ Canyon
		[Vector3(40.0, 0.09, -4.0), 12.0],    # East Glacier Basin (Skadi-Fang!)
		[Vector3(0.0, 0.11, -64.0), 14.0],    # Boreas Spire Summit (Valkor Boss Arena!)
	]:
		var frd := Assets.instantiate("arena_dais", null, {
			"PrimaryStone": marble,
			"AccentRing": {"albedo": Color(0.76, 0.92, 1.0), "emit": Color(0.45, 0.84, 1.0), "emit_pow": 0.65},
		})
		if frd != null:
			frd.position = Vector3((isl[0] as Vector3).x, 0.0, (isl[0] as Vector3).z)
			var r: float = float(isl[1])
			frd.scale = Vector3(r, 1.0, r)
			add_child(frd)
		else:
			add_child(Sculpt._cyl(float(isl[1]), float(isl[1]) + 0.9, 0.24, isl[0], marble, 20))

	for b in [
		[Vector3(186, 8, 2), Vector3(0, 4, 86)],
		[Vector3(186, 8, 2), Vector3(0, 4, -86)],
		[Vector3(2, 8, 186), Vector3(-86, 4, 0)],
		[Vector3(2, 8, 186), Vector3(86, 4, 0)],
	]:
		add_child(_make_invisible_wall(b[0], b[1]))

	var snow := CPUParticles3D.new()
	snow.position = Vector3(0, 12.0, 4.0)
	snow.amount = 160
	snow.lifetime = 5.4
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(72.0, 2.0, 78.0)
	snow.direction = Vector3(0.32, -1.0, 0.18)
	snow.spread = 16.0
	snow.initial_velocity_min = 2.6
	snow.initial_velocity_max = 4.6
	snow.gravity = Vector3(0.4, -0.8, 0.2)
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	var smat := Sculpt._flat_mat(Color(0.94, 0.98, 1.0), 0.2, 0.0, Color(0.75, 0.90, 1.0), 1.4)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	snow.mesh = sm
	add_child(snow)


# ============================================================================
# 3. JAGGED CRYSTAL MONOLITHS & BLUE LANTERN POSTS
# ============================================================================
func _build_ice_spires_and_lanterns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4407
	var crys := Tex.make_material("glacier_ice", Color(0.70, 0.90, 1.0), 0.18, 0.22)
	var crys_glow := Sculpt._flat_mat(Color(0.46, 0.92, 1.0), 0.12, 0.2, Color(0.34, 0.84, 1.0), 1.8)

	for i in range(74):
		var tx := rng.randf_range(-80.0, 80.0)
		var tz := rng.randf_range(-78.0, 76.0)
		if absf(tx) < 8.5:
			continue
		if Vector2(tx, tz - 26.0).length() < 16.0 or Vector2(tx + 40.0, tz - 4.0).length() < 15.0:
			continue
		if Vector2(tx - 40.0, tz + 4.0).length() < 15.0 or Vector2(tx, tz + 64.0).length() < 17.0:
			continue
		if Vector2(tx, tz - 67.0).length() < 13.0:
			continue
		if absf(tz - 4.0) < 5.5 and tx < 2.0 and tx > -44.0:
			continue
		if absf(tz + 4.0) < 5.5 and tx > -2.0 and tx < 44.0:
			continue
		var use_pine := (i % 3 == 0)
		var sp_glb := Assets.instantiate("tree_pine", null, {
			"Bark": Color(0.28, 0.30, 0.36),
			"FoliageMain": Color(0.56, 0.72, 0.86),
			"FoliageBright": Color(0.82, 0.92, 0.98),
		}) if use_pine else Assets.instantiate("crystal_spire")
		if sp_glb != null:
			sp_glb.position = Vector3(tx, 0.0, tz)
			sp_glb.scale = Vector3.ONE * (rng.randf_range(1.0, 1.65) if use_pine else rng.randf_range(0.75, 1.65))
			sp_glb.rotation_degrees.y = rng.randf_range(0.0, 360.0)
			add_child(sp_glb)
		else:
			var h := rng.randf_range(6.5, 16.5)
			var sp := Sculpt._cyl(0.12, rng.randf_range(1.2, 2.8), h, Vector3(tx, h * 0.5, tz), crys if (i % 4 != 0) else crys_glow, 6)
			add_child(sp)

	for lp in [
		Vector3(-3.4, 0, 56.0), Vector3(3.4, 0, 44.0), Vector3(-3.4, 0, 10.0),
		Vector3(3.4, 0, -14.0), Vector3(-3.4, 0, -28.0), Vector3(3.4, 0, -48.0),
		Vector3(-14.0, 0, 6.8), Vector3(-26.0, 0, 1.2),
		Vector3(14.0, 0, -1.2), Vector3(26.0, 0, -6.8),
	]:
		var post := Node3D.new()
		post.position = lp
		add_child(post)
		var f_lant := Assets.instantiate("gothic_lantern", null, {
			"WroughtIron": Color(0.32, 0.42, 0.54),
			"LanternGlass": {"albedo": Color(0.58, 0.94, 1.0), "emit": Color(0.40, 0.88, 1.0), "emit_pow": 1.55},
		})
		if f_lant != null:
			post.add_child(f_lant)
		else:
			post.add_child(Sculpt._cyl(0.09, 0.13, 2.7, Vector3(0, 1.35, 0), Tex.make_material("frost_marble"), 8))
		var lt := OmniLight3D.new()
		lt.light_color = Color(0.48, 0.90, 1.0)
		lt.light_energy = 1.45
		lt.omni_range = 11.0
		lt.position = Vector3(0, 2.48, -0.62)
		post.add_child(lt)
		_flicker_lights.append({"light": lt, "base": 1.45, "phase": randf() * TAU})


# ============================================================================
# 4. ARRIVAL RETURN ARCH & ASTRONOMER LYRA BESIDE REALISTIC FIRE BEACON!
# ============================================================================
func _build_arrival_arch_and_lyra() -> void:
	var mar := Tex.make_material("frost_marble", Color.WHITE, 0.55)
	var iron := Tex.make_material("rune_stone", Color(0.24, 0.28, 0.34), 0.45, 0.80)
	var arch := _new_inter()
	arch.position = Vector3(-6.2, 0.0, 67.6)
	arch.rotation_degrees.y = 62.0
	arch.display_name = "Glacier Return Arch (to Ch. III Forges)"
	arch.action_verb = "Return to Ch. III via"
	arch.interact_range = 4.8
	arch.setup_collider(Vector3(6.0, 5.8, 2.4), Vector3(0, 2.9, 0))
	add_child(arch)
	var fr_ret := Assets.instantiate("realm_gate_arch", null, {"PrimaryStone": mar})
	if fr_ret != null:
		fr_ret.scale = Vector3(1.04, 1.0, 1.0)
		arch.add_child(fr_ret)
	else:
		arch.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(-2.7, 3.0, 0), mar))
		arch.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(2.7, 3.0, 0), mar))
		arch.add_child(_make_static_box(Vector3(7.2, 1.3, 1.4), Vector3(0, 6.2, 0), mar))
	var pm := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(4.4, 5.4)
	pm.mesh = pq
	pm.position = Vector3(0, 3.0, 0)
	var pmat := Shaders.make_portal_material()
	pmat.set_shader_parameter("color_outer", Color(0.90, 0.28, 0.06))
	pmat.set_shader_parameter("color_inner", Color(1.0, 0.78, 0.26))
	pm.material_override = pmat
	arch.add_child(pm)
	arch.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.request_chapter_travel(3, false)
	)

	var lyra := _new_inter()
	lyra.position = Vector3(4.5, 0.16, 62.0)
	lyra.rotation_degrees.y = 146.0
	lyra.display_name = "Astronomer Lyra"
	lyra.action_verb = "Speak with"
	lyra.interact_range = 4.2
	lyra.lore_key = "lyra"
	lyra.setup_collider(Vector3(1.6, 2.4, 1.6), Vector3(0, 1.1, 0))
	add_child(lyra)
	var cloak := Tex.make_material("cloth_weave", Color(0.20, 0.36, 0.58), 0.84)
	var vis := Sculpt.build_npc_sculpture(cloak, "astronomer", false, false)
	if vis.has_meta("head"):
		var lh: Node3D = vis.get_meta("head")
		if lh != null and lh.has_meta("eyelids"):
			_lyra_eyelids = lh.get_meta("eyelids")
	lyra.add_child(vis)

	# Realistic roaring Stone & Iron Fire Beacon crackling beside Lyra!
	var camp := Sculpt.build_fire_beacon(mar, iron, true, 1.05, Color(1.0, 0.52, 0.12), 16.0)
	camp.position = Vector3(6.8, 0.14, 62.6)
	add_child(camp)
	_flicker_lights.append({"light": camp.get_meta("light"), "base": float(camp.get_meta("base_energy")), "phase": 0.4})

	lyra.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags["lyra_met"] = true
		_lyra_talks += 1
		state.restore_all()
		state.play_sfx("fountain", 0.72)
		var is_won: bool = bool(state.flags.get("frost_shard_claimed", false))
		var intro_txt := "The blizzard yields to starlight! Valkor is broken—ascend the golden gate to the High Castle Sanctuary!" if is_won else "Thank the stars, another warm heart upon the summit! The blizzard hides all past twenty paces. Look to the towering Celestial Arches around the Star-Clock ahead to earn my Frostfire Lantern."
		var intro_v := "lyra_victory" if is_won else "lyra_intro"
		var opts := [
			{"label": "What curse freezes this peak?", "reply": "Valkor, the Frost Sovereign, seized the Frost-Shard and froze time across the Spire. Even our observatory bells fell silent beneath his gale.", "voice": "lyra_opt_lore"},
			{"label": "Tell me of the Glacier Chimera.", "reply": "Skadi-Fang hunts the eastern ice basin—a horned frost beast guarding our resonant tuning fork. Stand steady against its charge, parry its claws, and the fork is thine.", "voice": "lyra_opt_beast"},
			{"label": "How do the Star-Clock and Ice Organ work?", "reply": "Each Star-Clock pillar casts a pointer beam—align each emblem toward its matching glowing arch on the horizon. And at the western Ice Organ, strike the Wind Echo Stone to hear the glacier's own song.", "voice": "lyra_opt_secrets"},
			{"label": "Guide me through this blizzard. [Hint]", "kind": "hint"},
			{"label": "Stay warm by the fire, Lyra.", "kind": "bye", "reply": "May the northern stars light thy path, Rowan.", "voice": "lyra_bye"},
		]
		state.open_npc_dialogue("Astronomer Lyra", intro_txt, intro_v, opts, Vector3(4.5, 2.0, 62.0))
	)


# ============================================================================
# 5. PUZZLE 1 — STAR-CLOCK WITH 3D CELESTIAL SKY-ARCH SYMBOLS (Zero Text Spoiler!)
# ============================================================================
func _build_star_clock_puzzle() -> void:
	var center := Vector3(0.0, 0.16, 26.0)
	var mar := Tex.make_material("frost_marble", Color.WHITE, 0.56)
	var silver := Sculpt._flat_mat(Color(0.84, 0.90, 0.98), 0.22, 0.86)

	var col_sol := Color(1.0, 0.84, 0.28)
	var col_luna := Color(0.76, 0.54, 1.0)
	var col_stella := Color(0.42, 0.96, 1.0)

	# 3 TOWERING CELESTIAL SKY-ARCH BEACONS around the Observatory Rim (pure environmental clue!):
	# East Arch (0) = Golden Sun Disc | North Arch (3) = Violet Moon Crescent | West Arch (2) = Cyan Star!
	for arch_def in [
		[Vector3(11.5, 0.0, 0.0), 90.0, col_sol, "sun"],
		[Vector3(0.0, 0.0, -11.5), 0.0, col_luna, "moon"],
		[Vector3(-11.5, 0.0, 0.0), 90.0, col_stella, "star"],
	]:
		var apos: Vector3 = center + (arch_def[0] as Vector3)
		var ar := Node3D.new()
		ar.position = apos
		ar.rotation_degrees.y = float(arch_def[1])
		add_child(ar)
		ar.add_child(_make_static_box(Vector3(0.9, 5.2, 0.9), Vector3(-1.8, 2.6, 0), mar))
		ar.add_child(_make_static_box(Vector3(0.9, 5.2, 0.9), Vector3(1.8, 2.6, 0), mar))
		ar.add_child(_make_box_mesh(Vector3(4.6, 0.85, 1.0), Vector3(0, 5.3, 0), mar))
		var sm := Sculpt._flat_mat(arch_def[2], 0.1, 0.2, arch_def[2], 3.2)
		var kind := String(arch_def[3])
		if kind == "sun":
			ar.add_child(Sculpt._sphere(0.62, Vector3(0, 3.8, 0), sm, Vector3(1.0, 1.0, 0.35), 14, 10))
		elif kind == "moon":
			var mt := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.42
			tm.outer_radius = 0.62
			mt.mesh = tm
			mt.position = Vector3(0, 3.8, 0)
			mt.rotation_degrees.x = 90.0
			mt.material_override = sm
			ar.add_child(mt)
		else:
			var sp := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.85, 1.15, 0.40)
			sp.mesh = pm
			sp.position = Vector3(0, 3.8, 0)
			sp.material_override = sm
			ar.add_child(sp)

	# Central Observatory Vault Pedestal (Frostfire Lantern!)
	var solved: bool = bool(state.flags.get("star_clock_solved", false))
	if solved:
		_star_phases.assign([0, 3, 2])
	var has_lt: bool = bool(state.has_frostfire_lantern)
	var vault := _new_inter()
	vault.position = center
	vault.display_name = "Observatory Vault (Frostfire Lantern)"
	vault.action_verb = "Claim"
	vault.interact_range = 4.0
	vault.is_active = solved and not has_lt
	vault.setup_collider(Vector3(2.2, 2.4, 2.2), Vector3(0, 1.2, 0))
	add_child(vault)
	_lantern_vault_inter = vault
	var v_ped := Assets.instantiate("shard_pedestal", null, {
		"PrimaryStone": mar,
		"AccentGlow": {"albedo": Color(0.58, 0.94, 1.0), "emit": Color(0.42, 0.88, 1.0), "emit_pow": 1.3},
	})
	if v_ped != null:
		v_ped.scale = Vector3(1.08, 0.96, 1.08)
		vault.add_child(v_ped)
	else:
		vault.add_child(Sculpt._cyl(0.82, 1.10, 1.12, Vector3(0, 0.56, 0), mar, 12))
	var lan_vis := Sculpt._sphere(0.38, Vector3(0, 1.80, 0), Sculpt._flat_mat(Color(1.0, 0.86, 0.42), 0.12, 0.3, Color(1.0, 0.72, 0.22), 3.4), Vector3(0.85, 1.25, 0.85), 14, 10)
	lan_vis.visible = solved and not has_lt
	vault.add_child(lan_vis)
	_floating_props.append({"node": lan_vis, "base_y": 1.80, "phase": 0.3, "spin": 2.0})
	vault.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		state.grant_frostfire_lantern()
		lan_vis.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("unpetrify", 0.96)
		state.shake_camera(0.28)
		state.refresh_objective()
		state.narrate("Golden frostfire flares! You claim the FROSTFIRE LANTERN (+10m visibility in fog & blizzards across ALL realms—and capable of cooling superheated vaults back in Khaz-Durn!)", "Narrator", 8.5)
	)

	# 3 Color-Coded Constellation Pillars with long luminous directional pointer beams!
	var pdefs := [
		[Vector3(-6.2, 0.0, 1.5), "Sol Pillar (Golden Sun)", col_sol, 0],
		[Vector3(0.0, 0.0, -5.8), "Luna Pillar (Violet Moon)", col_luna, 1],
		[Vector3(6.2, 0.0, 1.5), "Stella Pillar (Cyan Star)", col_stella, 2],
	]
	for pd in pdefs:
		var ppos: Vector3 = center + (pd[0] as Vector3)
		var pname: String = String(pd[1])
		var pcol: Color = pd[2]
		var pidx: int = int(pd[3])
		var inter := _new_inter()
		inter.position = ppos
		inter.display_name = pname
		inter.action_verb = "Rotate"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.8, 3.0, 1.8), Vector3(0, 1.4, 0))
		add_child(inter)
		var sp_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": mar})
		if sp_ped != null:
			sp_ped.scale = Vector3(0.88, 1.05, 0.88)
			inter.add_child(sp_ped)
		else:
			inter.add_child(Sculpt._cyl(0.48, 0.64, 1.25, Vector3(0, 0.62, 0), mar, 10))
		var rotor := Node3D.new()
		rotor.position = Vector3(0, 2.02, 0)
		rotor.rotation.y = DIR_ANGLES[_star_phases[pidx]]
		inter.add_child(rotor)
		var orr_glb := Assets.instantiate("star_orrery", null, {
			"StarGem": {"albedo": pcol, "emit": pcol, "emit_pow": 2.4},
		})
		if orr_glb != null:
			rotor.add_child(orr_glb)
		else:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.42
			tm.outer_radius = 0.54
			ring.mesh = tm
			ring.rotation_degrees.x = 90.0
			ring.material_override = silver
			rotor.add_child(ring)
			var pm := Sculpt._flat_mat(pcol, 0.1, 0.2, pcol, 3.2)
			rotor.add_child(Sculpt._sphere(0.24, Vector3(0, 0, -0.50), pm, Vector3.ONE, 10, 8))
		# Directional light-beam pointer so you visibly aim straight toward the matching Rim Arch!
		var pbeam := Sculpt._cyl(0.06, 0.06, 4.4, Vector3(0, 0, -2.5), _make_ghost_mat(pcol), 8)
		pbeam.rotation_degrees.x = 90.0
		rotor.add_child(pbeam)

		var sl := OmniLight3D.new()
		sl.light_color = pcol
		sl.light_energy = 1.0
		sl.omni_range = 7.5
		sl.position = Vector3(0, 2.3, 0)
		inter.add_child(sl)
		_star_lights.append(sl)

		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get("star_clock_solved", false)):
				state.narrate("%s hums aligned with its celestial arch." % pname, "Narrator", 3.5)
				return
			_star_phases[pidx] = (_star_phases[pidx] + 1) % 4
			rotor.rotation.y = DIR_ANGLES[_star_phases[pidx]]
			state.play_sfx("mirror_turn", 0.90, 0.03)
			var ok_cnt := 0
			for k in range(3):
				if _star_phases[k] == STAR_TARGETS[k]:
					ok_cnt += 1
			if ok_cnt >= 3:
				state.flags["star_clock_solved"] = true
				state.record_puzzle_solved("frost_star_clock")
				lan_vis.visible = true
				_lantern_vault_inter.is_active = true
				state.play_sfx("wish_chime", 0.96)
				state.shake_camera(0.32)
				state.refresh_objective()
				state.notify_causality("STAR-CLOCK ALIGNED!", "Claim Lyra's Frostfire Lantern from the central vault!")
				state.narrate("THE CELESTIAL ASTROLABE LOCKS IN ECLIPSE! Claim Lyra's FROSTFIRE LANTERN from the center vault!", "Narrator", 7.0, center + Vector3(0, 1.8, 0))
		)


# ============================================================================
# 6. PUZZLE 2 — ICE CHIME ORGAN (3D Crystal Melody Wave + Audible Wind Echo Stone!)
# ============================================================================
func _build_icicle_chime_organ() -> void:
	var center := Vector3(-40.0, 0.16, 4.0)
	var mar := Tex.make_material("frost_marble", Color.WHITE, 0.55)
	var crys := Sculpt._flat_mat(Color(0.54, 0.92, 1.0), 0.14, 0.25, Color(0.34, 0.82, 1.0), 1.8)

	# 3D VISUAL MELODY WAVE SCULPTED ON THE REAR CANYON CLIFF (Heights mirror Pipe I -> IV -> III -> II!)
	var wave_heights := [3.4, 1.4, 2.1, 2.75]
	var wave_m := Sculpt._flat_mat(Color(0.62, 0.96, 1.0), 0.12, 0.2, Color(0.45, 0.92, 1.0), 2.4)
	for wi in range(4):
		var wh: float = wave_heights[wi]
		var wx := (float(wi) - 1.5) * 1.45
		add_child(_make_static_box(Vector3(0.55, wh, 0.55), center + Vector3(wx, wh * 0.5, -8.5), wave_m))

	# AUDIBLE WIND ECHO STONE (uses Skadi-Fang's Frozen Tuning Fork to play & flash the melody!)
	var echo := _new_inter()
	echo.position = center + Vector3(6.2, 0.0, 0.0)
	echo.display_name = "Wind Echo Resonance Stone"
	echo.action_verb = "Sound Melody at"
	echo.interact_range = 4.0
	echo.setup_collider(Vector3(1.8, 2.2, 1.8), Vector3(0, 1.1, 0))
	add_child(echo)
	var ec_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": mar})
	if ec_ped != null:
		ec_ped.scale = Vector3(0.84, 1.0, 0.84)
		echo.add_child(ec_ped)
	else:
		echo.add_child(Sculpt._cyl(0.45, 0.62, 1.25, Vector3(0, 0.62, 0), mar, 8))
	echo.add_child(Sculpt._sphere(0.28, Vector3(0, 1.55, 0), wave_m, Vector3.ONE, 10, 8))
	echo.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if not state.has_item("tuning_fork") and not bool(state.flags.get("skadi_defeated", false)):
			state.narrate("A silver fork-shaped notch sits atop the Wind Echo Stone. Study the four crystal heights on the northern ledge—or hunt the Chimera in the eastern basin for a tuning relic.", "Narrator", 7.0)
			return
		_play_echo_melody()
	)

	var solved: bool = bool(state.flags.get("chime_organ_solved", false))
	var claimed: bool = bool(state.flags.get("aegis_chest_claimed", false))
	var chest := _new_inter()
	chest.position = center + Vector3(0.0, 0.0, 4.6)
	chest.display_name = "Thawed Crystal Chest (Aegis & Sun-Prism)"
	chest.action_verb = "Open"
	chest.interact_range = 4.0
	chest.is_active = solved and not claimed
	chest.setup_collider(Vector3(2.2, 1.8, 1.8), Vector3(0, 0.9, 0))
	add_child(chest)
	_aegis_chest_inter = chest
	var ic_chest := Assets.instantiate("treasure_chest", null, {
		"ChestWood": mar,
		"AccentGold": {"albedo": Color(0.64, 0.92, 1.0), "emit": Color(0.42, 0.86, 1.0), "emit_pow": 0.65},
	})
	if ic_chest != null:
		ic_chest.scale = Vector3.ONE * 1.15
		chest.add_child(ic_chest)
	else:
		chest.add_child(_make_box_mesh(Vector3(1.5, 0.88, 0.98), Vector3(0, 0.44, 0), mar))
	var gem_vis := Sculpt._sphere(0.34, Vector3(0, 1.38, 0), Sculpt._flat_mat(Color(0.64, 0.96, 1.0), 0.1, 0.2, Color(0.46, 0.92, 1.0), 3.4), Vector3(0.85, 1.3, 0.85), 10, 8)
	gem_vis.visible = solved and not claimed
	chest.add_child(gem_vis)
	_floating_props.append({"node": gem_vis, "base_y": 1.38, "phase": 1.4, "spin": 2.2})
	chest.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags["aegis_chest_claimed"] = true
		state.grant_aegis_boreas()
		if not state.has_item("frost_prism"):
			state.add_item("frost_prism")
		gem_vis.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("unpetrify", 0.96)
		state.refresh_objective()
		state.narrate("You claim the AEGIS OF BOREAS (-25% all incoming damage!) and the SUN-PRISM CRYSTAL!", "Narrator", 7.5)
	)

	var pipes := [
		[Vector3(-4.8, 0.0, -2.4), "Ice Pipe I (Tallest)", 5.0, 0],
		[Vector3(-1.6, 0.0, -3.4), "Ice Pipe II", 4.0, 1],
		[Vector3(1.6, 0.0, -3.4), "Ice Pipe III", 3.1, 2],
		[Vector3(4.8, 0.0, -2.4), "Ice Pipe IV (Shortest)", 2.2, 3],
	]
	for p in pipes:
		var ppos: Vector3 = center + (p[0] as Vector3)
		var pname: String = String(p[1])
		var ph: float = float(p[2])
		var pidx: int = int(p[3])
		var inter := _new_inter()
		inter.position = ppos
		inter.display_name = pname
		inter.action_verb = "Strike"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.6, ph + 0.5, 1.6), Vector3(0, ph * 0.5, 0))
		add_child(inter)
		var ip_glb := Assets.instantiate("ice_organ_pipe", null, {"PrimaryStone": mar})
		if ip_glb != null:
			ip_glb.scale = Vector3(1.05, ph, 1.05)
			inter.add_child(ip_glb)
		else:
			inter.add_child(Sculpt._cyl(0.34, 0.46, ph, Vector3(0, ph * 0.5, 0), crys, 8))
		var pl := OmniLight3D.new()
		pl.light_color = Color(0.55, 0.94, 1.0)
		pl.light_energy = 1.8 if solved else 0.5
		pl.omni_range = 7.0
		pl.position = Vector3(0, ph + 0.3, 0)
		inter.add_child(pl)
		_chime_lights.append(pl)

		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			state.play_sfx("ice_chime_%d" % (pidx + 1), 0.94, 0.0)
			if bool(state.flags.get("chime_organ_solved", false)):
				return
			if pidx == CHIME_SOLUTION[_chime_step]:
				pl.light_energy = 3.2
				pl.light_color = Color(1.0, 0.88, 0.38)
				_chime_step += 1
				if _chime_step >= 4:
					state.flags["chime_organ_solved"] = true
					state.record_puzzle_solved("frost_chime_organ")
					gem_vis.visible = true
					_aegis_chest_inter.is_active = true
					state.play_sfx("wish_chime", 0.98)
					state.shake_camera(0.34)
					state.narrate("A CELESTIAL CHORD THAWS THE CANYON! Claim the AEGIS OF BOREAS and SUN-PRISM CRYSTAL from the Crystal Chest!", "Narrator", 7.5, chest.global_position + Vector3(0, 1.6, 0))
				else:
					state.narrate("HARMONIC! (%d/4)" % _chime_step, "Narrator", 3.0)
			else:
				_chime_step = 0
				for cl in _chime_lights:
					if is_instance_valid(cl):
						cl.light_energy = 0.5
						cl.light_color = Color(0.55, 0.94, 1.0)
				state.narrate("Discordant frost shatters the note. Watch the four crystal heights on the canyon ridge—or sound the Wind Echo Stone.", "Narrator", 5.5)
		)

	var wraith: CharacterBody3D = SprigganScr.new()
	wraith.set("state", state)
	wraith.position = Vector3(-31.0, 0.2, 4.2)
	wraith.set("display_name", "Frost Wraith")
	wraith.set("enemy_theme", "frost")
	wraith.set("is_stalker", true)
	wraith.set("max_hp", 88.0)
	wraith.set("attack_damage", 21.0)
	wraith.set("move_speed", 4.6)
	add_child(wraith)


func _play_echo_melody() -> void:
	if _echo_playing:
		return
	_echo_playing = true
	state.narrate("The Frozen Tuning Fork awakens the canyon wind—listen and watch the crystal pipes flash!", "Narrator", 4.5)
	for step_idx in CHIME_SOLUTION:
		if not is_inside_tree():
			return
		state.play_sfx("ice_chime_%d" % (step_idx + 1), 0.96, 0.0)
		if step_idx < _chime_lights.size() and is_instance_valid(_chime_lights[step_idx]):
			_chime_lights[step_idx].light_color = Color(1.0, 0.90, 0.36)
			_chime_lights[step_idx].light_energy = 4.0
		await get_tree().create_timer(0.75).timeout
		if not is_inside_tree():
			return
		if step_idx < _chime_lights.size() and is_instance_valid(_chime_lights[step_idx]):
			_chime_lights[step_idx].light_color = Color(0.55, 0.94, 1.0)
			_chime_lights[step_idx].light_energy = 0.6
	_echo_playing = false


# ============================================================================
# 7. EASTERN GLACIER BASIN: MYSTICAL BEAST SKADI-FANG, THE GLACIER CHIMERA!
# ============================================================================
func _build_eastern_skadi_basin() -> void:
	var c := Vector3(40.0, 0.16, -4.0)
	var mar := Tex.make_material("frost_marble", Color.WHITE, 0.55)
	for off in [Vector3(-6.2, 2.8, -6.2), Vector3(6.2, 3.0, -6.2), Vector3(-6.2, 2.6, 6.2), Vector3(6.2, 2.8, 6.2)]:
		add_child(_make_static_box(Vector3(1.2, 5.6, 1.2), c + off, mar))

	if not bool(state.flags.get("skadi_defeated", false)):
		var chimera: CharacterBody3D = SprigganScr.new()
		chimera.set("state", state)
		chimera.position = c + Vector3(-1.5, 0.2, 0.5)
		chimera.set("display_name", "Skadi-Fang, the Glacier Chimera")
		chimera.set("is_mystical_beast", true)
		chimera.set("creature_form", "chimera")
		chimera.set("enemy_theme", "frost")
		chimera.set("max_hp", 205.0)
		chimera.set("attack_damage", 26.0)
		chimera.set("move_speed", 4.35)
		chimera.set("aggro_radius", 19.0)
		chimera.set("leash_radius", 28.0)
		chimera.defeated.connect(func(_p: Vector3) -> void:
			state.flags["skadi_defeated"] = true
			if not state.has_item("tuning_fork"):
				state.add_item("tuning_fork")
			state.add_coins(8)
			state.play_sfx("unpetrify", 0.94)
			state.save_progress()
			state.narrate("SKADI-FANG SHATTERS INTO CRYSTAL FROST! You claim the FROZEN TUNING FORK (+8 Gold)—strike it upon the Wind Echo Stone in the western canyon!", "Narrator", 8.0, c + Vector3(0, 2.2, 0))
		)
		add_child(chimera)

	var cache := _new_inter()
	cache.position = c + Vector3(4.2, 0.0, -1.5)
	cache.display_name = "Glacier Explorer's Reliquary"
	cache.action_verb = "Loot"
	cache.interact_range = 3.8
	var looted: bool = bool(state.flags.get("frost_cache_looted", false))
	cache.is_active = not looted
	cache.setup_collider(Vector3(1.8, 1.8, 1.8), Vector3(0, 0.9, 0))
	add_child(cache)
	cache.add_child(_make_box_mesh(Vector3(1.3, 0.82, 0.92), Vector3(0, 0.42, 0), mar))
	cache.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags["frost_cache_looted"] = true
		state.add_item("hearth_tonic")
		state.add_coins(8)
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("pickup", 0.92)
		state.narrate("Inside the frozen expedition chest rest a Vial of Hearth Tonic and 8 Silver Crowns!", "Narrator", 5.5)
	)


# ============================================================================
# 8. 3 REALISTIC GPU FROZEN HEARTH FIRE BEACONS!
# ============================================================================
func _build_frozen_fire_beacons() -> void:
	var mar := Tex.make_material("frost_marble", Color.WHITE, 0.56)
	var iron := Tex.make_material("rune_stone", Color(0.24, 0.28, 0.34), 0.45, 0.80)
	var pts := [
		[Vector3(8.5, 0.16, 40.0), "Observatory Rim Fire Beacon"],
		[Vector3(-22.0, 0.16, 7.2), "Wind-Canyon Fire Beacon"],
		[Vector3(22.0, 0.16, -7.2), "Glacier Basin Fire Beacon"],
	]
	for idx in pts.size():
		var bpos: Vector3 = pts[idx][0]
		var bname: String = String(pts[idx][1])
		var fk := "frost_beacon_%d" % idx
		var already: bool = bool(state.flags.get(fk, false))
		var br := _new_inter()
		br.position = bpos
		br.display_name = bname
		br.action_verb = "Warm Hands at" if already else "Kindle"
		br.interact_range = 4.0
		br.setup_collider(Vector3(1.8, 2.4, 1.8), Vector3(0, 1.1, 0))
		add_child(br)
		var beacon := Sculpt.build_fire_beacon(mar, iron, already, 1.24, Color(1.0, 0.56, 0.12), 18.0)
		br.add_child(beacon)
		if already:
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})
		br.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get(fk, false)):
				state.narrate("Roaring golden flames dance inside the %s, melting the snow around you." % bname, "Narrator", 3.5)
				return
			state.flags[fk] = true
			state.frost_beacons_lit += 1
			Sculpt.set_fire_beacon_lit(beacon, true)
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})
			si.action_verb = "Warm Hands at"
			state.play_sfx("brazier_ignite", 0.94)
			state.heal(20.0)
			state.save_progress()
			state.refresh_objective()
			state.narrate("WHOOSH! %s roars alive—pushing back the howling blizzard (%d/3 Beacons lit)!" % [bname, int(state.frost_beacons_lit)], "Narrator", 5.5)
		)


# ============================================================================
# 9. SUMMIT GLACIER GATE, BOSS VALKOR & ASCENSION GATE TO CHAPTER V!
# ============================================================================
func _build_glacier_gate_and_valkor() -> void:
	var arena := Vector3(0.0, 0.16, -64.0)
	var mar := Tex.make_material("frost_marble", Color.WHITE, 0.54)
	var ice_wall_m := Sculpt._flat_mat(Color(0.56, 0.88, 1.0), 0.14, 0.2, Color(0.28, 0.74, 0.96), 1.2)

	var gate_open: bool = bool(state.flags.get("glacier_gate_open", false))
	var lens := _new_inter()
	lens.position = Vector3(0.0, 0.16, -34.0)
	lens.display_name = "Summit Sun-Lens Glacier Gate"
	lens.action_verb = "Focus Sun-Prism at"
	lens.interact_range = 4.6
	lens.is_active = not gate_open
	lens.setup_collider(Vector3(7.0, 5.4, 2.0), Vector3(0, 2.6, 0))
	add_child(lens)

	_glacier_wall_vis = Node3D.new()
	_glacier_wall_vis.visible = not gate_open
	lens.add_child(_glacier_wall_vis)
	_glacier_wall_vis.add_child(_make_box_mesh(Vector3(7.2, 5.4, 0.90), Vector3(0, 2.7, 0), ice_wall_m))

	_glacier_wall_body = _make_invisible_wall(Vector3(16.0, 5.8, 1.6), Vector3(0, 2.8, -34.0))
	if gate_open:
		_glacier_wall_body.collision_layer = 0
	add_child(_glacier_wall_body)

	lens.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not state.has_item("frost_prism"):
			state.narrate("Solid glacier ice seals the Spire Summit around an empty crystal prism housing...", "Narrator", 6.0)
			return
		state.remove_item("frost_prism")
		state.flags["glacier_gate_open"] = true
		state.record_puzzle_solved("frost_glacier_lens")
		_glacier_wall_vis.visible = false
		_glacier_wall_body.collision_layer = 0
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("portal_open", 0.96)
		state.play_sfx("bridge_lower", 0.90)
		state.shake_camera(0.45)
		state.save_progress()
		state.refresh_objective()
		state.notify_causality("GLACIER BARRIER SHATTERED!", "Path to Valkor atop Boreas Summit is open!")
		state.narrate("A SOLAR BEAM SHATTERS THE GLACIER BARRIER! VALKOR awaits atop the Spire Summit!", "Narrator", 7.0)
	)

	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.3
		var px := cos(a) * 12.2
		var pz := sin(a) * 12.2
		if absf(px) < 4.2 and pz > 5.0:
			continue
		add_child(_make_static_box(Vector3(1.25, 6.4 + (i % 2) * 1.4, 1.25), arena + Vector3(px, 3.2, pz), mar))

	var ch5_gate := _new_inter()
	ch5_gate.position = arena + Vector3(0.0, 0.0, -11.4)
	ch5_gate.display_name = "Ascension Gate (to Ch. V: High Castle Sanctuary)"
	ch5_gate.action_verb = "Ascend to Ch. V via"
	ch5_gate.interact_range = 4.8
	ch5_gate.setup_collider(Vector3(5.8, 6.0, 2.4), Vector3(0, 3.0, 0))
	add_child(ch5_gate)
	var gold_mar := Tex.make_material("gold_marble", Color.WHITE, 0.42, 0.25)
	ch5_gate.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(-2.6, 3.0, 0), gold_mar))
	ch5_gate.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(2.6, 3.0, 0), gold_mar))
	ch5_gate.add_child(_make_static_box(Vector3(6.8, 1.2, 1.4), Vector3(0, 6.1, 0), gold_mar))
	var ch5_pm := MeshInstance3D.new()
	var ch5_pq := QuadMesh.new()
	ch5_pq.size = Vector2(4.2, 5.4)
	ch5_pm.mesh = ch5_pq
	ch5_pm.position = Vector3(0, 3.0, 0)
	ch5_pm.material_override = Shaders.make_portal_material()
	var gate5_open: bool = bool(state.flags.get("frost_shard_claimed", false))
	ch5_pm.visible = gate5_open
	ch5_gate.add_child(ch5_pm)
	var ch5_lt := OmniLight3D.new()
	ch5_lt.light_color = Color(1.0, 0.86, 0.44)
	ch5_lt.light_energy = 3.0 if gate5_open else 0.0
	ch5_lt.omni_range = 15.0
	ch5_lt.position = Vector3(0, 3.0, 1.4)
	ch5_gate.add_child(ch5_lt)
	ch5_gate.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("frost_shard_claimed", false)):
			state.narrate("The golden Ascension Gate awaits the final Shard.", "Narrator", 5.0)
			return
		state.request_chapter_travel(5, true)
	)

	var shard_inter := _new_inter()
	shard_inter.position = arena + Vector3(0.0, 0.0, -7.0)
	shard_inter.display_name = "Frost-Shard of Eternity"
	shard_inter.action_verb = "Claim"
	shard_inter.interact_range = 4.2
	shard_inter.setup_collider(Vector3(2.2, 2.8, 2.2), Vector3(0, 1.3, 0))
	add_child(shard_inter)
	shard_inter.add_child(Sculpt._cyl(0.9, 1.15, 1.25, Vector3(0, 0.62, 0), mar, 10))
	var fs_mesh := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.56, 1.04, 0.28)
	fs_mesh.mesh = pm
	fs_mesh.position = Vector3(0, 2.05, 0)
	fs_mesh.material_override = Sculpt._flat_mat(Color(0.70, 0.94, 1.0), 0.10, 0.28, Color(0.42, 0.88, 1.0), 3.6)
	fs_mesh.visible = not gate5_open
	shard_inter.is_active = not gate5_open
	shard_inter.add_child(fs_mesh)
	_floating_props.append({"node": fs_mesh, "base_y": 2.05, "phase": 0.0, "spin": 2.1})
	var fl := OmniLight3D.new()
	fl.light_color = Color(0.52, 0.92, 1.0)
	fl.light_energy = 2.6
	fl.omni_range = 13.0
	fl.position = Vector3(0, 2.1, 0)
	shard_inter.add_child(fl)

	shard_inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("valkor_defeated", false)):
			state.narrate("Crystalline frost wards the Shard while Valkor lives!", "Narrator", 5.0)
			return
		state.flags["frost_shard_claimed"] = true
		if not state.has_item("frost_shard"):
			state.add_item("frost_shard")
		fs_mesh.visible = false
		si.is_active = false
		si.set_targeted(false)
		ch5_pm.visible = true
		ch5_lt.light_energy = 3.0
		state.play_sfx("portal_open", 1.0)
		state.shake_camera(0.48)
		state.rumble(0.60, 0.90, 0.55)
		state.save_progress()
		state.refresh_objective()
		state.notify_causality("ASCENSION GATE AWAKENED!", "Final passage to Chapter V: High Castle Sanctuary is open!")
		state.narrate("FROST-SHARD CLAIMED (4/4 MASK PIECES UNITED!) Golden light pours through the Ascension Gate to the High Castle!", "Narrator", 8.5, ch5_gate.global_position + Vector3(0, 2.8, 0))
	)

	if not bool(state.flags.get("valkor_defeated", false)):
		var boss: CharacterBody3D = SprigganScr.new()
		boss.set("state", state)
		boss.position = arena + Vector3(0.0, 0.1, -1.2)
		boss.set("display_name", "Valkor, the Frost Sovereign")
		boss.set("enemy_theme", "frost")
		boss.set("max_hp", 250.0)
		boss.set("attack_damage", 30.0)
		boss.set("move_speed", 4.35)
		boss.set("aggro_radius", 17.5)
		boss.set("leash_radius", 26.0)
		boss.set("is_elder", true)
		boss.defeated.connect(func(_p: Vector3) -> void:
			state.flags["valkor_defeated"] = true
			state.save_progress()
			state.refresh_objective()
			state.narrate("VALKOR SHATTERS INTO STARLIT SNOW! Claim the FROST-SHARD OF ETERNITY!", "Narrator", 7.5, arena + Vector3(0, 2.2, -7.0))
		)
		add_child(boss)


# ============================================================================
# 10. SMASHABLE CRATES, LUMINA & ZONE BANNERS
# ============================================================================
func _build_frost_crates() -> void:
	var cmat := Tex.make_material("dark_wood", Color(0.68, 0.78, 0.88), 0.78)
	var ice_band := Tex.make_material("glacier_ice", Color(0.76, 0.92, 1.0), 0.35, 0.2)
	for s in [
		[Vector3(-7.0, 0.16, 54.0), "gold"],
		[Vector3(8.5, 0.16, 30.0), "tonic"],
		[Vector3(-28.0, 0.16, 1.5), "gold"],
		[Vector3(28.0, 0.16, -1.5), "tonic"],
		[Vector3(-7.0, 0.16, -54.0), "gold"],
		[Vector3(7.0, 0.16, -54.0), "tonic"],
	]:
		var c := _FrostCrate.new()
		c.state_ref = state
		c.reward_kind = String(s[1])
		c.position = s[0]
		c.add_to_group("soe_breakables")
		add_child(c)
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.95, 1.0, 0.95)
		col.shape = bs
		col.position = Vector3(0, 0.5, 0)
		sb.add_child(col)
		c.add_child(sb)
		c.static_body = sb

		var ca := Area3D.new()
		ca.collision_layer = 4
		ca.collision_mask = 0
		ca.set_meta("soe_breakable", c)
		var cc := CollisionShape3D.new()
		var cbs := BoxShape3D.new()
		cbs.size = Vector3(1.15, 1.15, 1.15)
		cc.shape = cbs
		cc.position = Vector3(0, 0.55, 0)
		ca.add_child(cc)
		c.add_child(ca)
		c.click_area = ca

		var vis := Node3D.new()
		c.add_child(vis)
		c.visual_node = vis
		vis.add_child(_make_box_mesh(Vector3(0.90, 0.90, 0.90), Vector3(0, 0.45, 0), cmat))
		vis.add_child(_make_box_mesh(Vector3(0.94, 0.10, 0.94), Vector3(0, 0.84, 0), ice_band))

		var fx := CPUParticles3D.new()
		fx.emitting = false
		fx.one_shot = true
		fx.amount = 16
		fx.lifetime = 0.7
		fx.explosiveness = 0.95
		fx.direction = Vector3(0, 1, 0)
		fx.spread = 70.0
		fx.initial_velocity_min = 2.2
		fx.initial_velocity_max = 5.0
		fx.gravity = Vector3(0, -10.5, 0)
		var pm := BoxMesh.new()
		pm.size = Vector3(0.24, 0.06, 0.10)
		pm.material = ice_band
		fx.mesh = pm
		fx.position = Vector3(0, 0.55, 0)
		c.add_child(fx)
		c.burst_fx = fx


func _build_lumina_wisp() -> void:
	_wisp_root = Sculpt.build_lumina_fairy()
	add_child(_wisp_root)
	_wisp_wing_l = _wisp_root.get_meta("wing_l") as Node3D
	_wisp_wing_r = _wisp_root.get_meta("wing_r") as Node3D


func _on_sun_sight_guide(_origin: Vector3) -> void:
	if state == null:
		return
	if bool(state.in_dungeon):
		_wisp_guide_target = DungeonsScr.get_dungeon_guide_target(state, 4)
		_wisp_guide_timer = 5.5
		state.play_sfx("wisp_chime", 0.65, 0.06)
		return
	if not bool(state.flags.get("star_clock_solved", false)):
		_wisp_guide_target = Vector3(0.0, 2.0, 26.0)
	elif not bool(state.flags.get("skadi_defeated", false)):
		_wisp_guide_target = Vector3(40.0, 2.2, -4.0)
	elif not bool(state.flags.get("chime_organ_solved", false)):
		_wisp_guide_target = Vector3(-40.0, 2.2, 4.0)
	elif not bool(state.flags.get("glacier_gate_open", false)):
		_wisp_guide_target = Vector3(0.0, 2.2, -34.0)
	else:
		_wisp_guide_target = Vector3(0.0, 2.4, -64.0)
	_wisp_guide_timer = 5.5
	state.play_sfx("wisp_chime", 0.65, 0.06)


func _update_lumina_wisp(delta: float, t: float) -> void:
	if _wisp_root == null:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var goal: Vector3
	if _wisp_guide_timer > 0.0:
		_wisp_guide_timer = maxf(0.0, _wisp_guide_timer - delta)
		var to_t := _wisp_guide_target - player.global_position
		var dist := minf(to_t.length(), 7.5)
		goal = player.global_position + to_t.normalized() * dist + Vector3(0.0, 1.9 + sin(t * 5.0) * 0.25, 0.0)
	else:
		goal = player.global_position + Vector3(cos(t * 1.45) * 1.05, 1.78 + sin(t * 2.8) * 0.16, sin(t * 1.45) * 1.05)
	_wisp_root.global_position = _wisp_root.global_position.lerp(goal, clampf(delta * 4.2, 0.0, 1.0))
	if _wisp_wing_l and _wisp_wing_r:
		var flap := sin(t * 22.0) * 0.55
		_wisp_wing_l.rotation.z = flap
		_wisp_wing_r.rotation.z = -flap


func _check_frost_zones() -> void:
	if state == null or state.in_title_screen:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var p := player.global_position
	if Vector2(p.x, p.z - 26.0).length() < 13.0:
		state.enter_zone("frost_observatory", "STAR-CLOCK OBSERVATORY", "Celestial Sky-Arches of Boreas")
	elif Vector2(p.x + 40.0, p.z - 4.0).length() < 13.0:
		state.enter_zone("frost_canyon", "WIND-CANYON CHIME ORGAN", "Singing Ice Pipes of the Frost Bard")
	elif Vector2(p.x - 40.0, p.z + 4.0).length() < 13.0:
		state.enter_zone("frost_ruins", "SKADI-FANG'S GLACIER BASIN", "Hunting Ground of the Glacier Chimera")
	elif Vector2(p.x, p.z + 64.0).length() < 14.5:
		state.enter_zone("frost_summit", "BOREAS SPIRE SUMMIT", "Throne of Valkor, the Frost Sovereign")
	# Era-accented Spoken Proximity Greeting from Astronomer Lyra!
	if state.is_victory_party():
		state.try_proximity_greeting("lyra_party", Vector3(4.5, 0.16, 62.0), p, 11.5, "Astronomer Lyra", "Look up at the aurora, Rowan! The blizzard has melted into starlight carnival, and the snow-bunnies are dancing beneath the arches!", "lyra_party_greet")
	else:
		state.try_proximity_greeting("lyra_ch4", Vector3(4.5, 0.16, 62.0), p, 10.5, "Astronomer Lyra", "Wanderer! Over here by the fire beacon—do not lose thyself in the whiteout!", "lyra_greet")


func _build_frost_party_festival() -> void:
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("dawn_progress", 1.0)
	if _env != null:
		_env.ambient_light_color = Color(0.56, 0.68, 0.86)
		_env.ambient_light_energy = 1.08
		_env.fog_light_color = Color(0.62, 0.78, 0.96)
		_env.fog_depth_end = 130.0
		_env.volumetric_fog_density = 0.005
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 60.0), 11.5, 8))
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 26.0), 13.5, 8))
	var ft := Sculpt.build_feast_table()
	ft.position = Vector3(-4.6, 0.16, 58.5)
	ft.rotation_degrees.y = 30.0
	add_child(ft)
	for fd in [
		[Vector3(-2.8, 0.16, 56.5), 35.0, Color(0.32, 0.56, 0.88), "Star-Gazer Ori", "The snowstorm has turned into a sparkling aurora sleigh-bell carnival!", "npc_ori"],
		[Vector3(3.2, 0.16, 55.0), -42.0, Color(0.84, 0.34, 0.62), "Chime-Keeper Freya", "Listen to the Ice Organ playing our winter waltz!", "npc_freya"],
		[Vector3(-3.6, 0.16, 29.0), 50.0, Color(0.28, 0.76, 0.72), "Scholar Soren", "Even Skadi-Fang is prancing around as a friendly festival deer now!", "npc_soren_scholar"],
	]:
		var inter := _new_inter()
		inter.position = fd[0]
		inter.rotation_degrees.y = float(fd[1])
		inter.display_name = String(fd[3])
		inter.action_verb = "Celebrate with"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.4, 2.2, 1.4), Vector3(0, 1.0, 0))
		add_child(inter)
		var v := Sculpt.build_party_villager(fd[2], "astronomer")
		inter.add_child(v)
		_party_dancers.append(v)
		var msg := String(fd[4])
		var nm := String(fd[3])
		var vid := String(fd[5])
		var vp: Vector3 = fd[0]
		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			state.play_sfx("party_pet", 0.64, 0.08)
			state.speak(msg, nm, vid, 6.0, vp + Vector3(0, 1.8, 0))
		)
	for ap in [
		[Vector3(-1.8, 0.2, 54.0), "Rime Spriggan", false, ""],
		[Vector3(2.4, 0.2, 52.0), "Frost Stalker", false, ""],
		[Vector3(40.0, 0.2, -4.0), "Skadi-Fang, the Glacier Chimera", true, "chimera"],
		[Vector3(0.0, 0.2, -62.0), "Valkor, the Frost Sovereign", true, ""],
	]:
		var crit: CharacterBody3D = SprigganScr.new()
		crit.set("state", state)
		crit.position = ap[0]
		crit.set("display_name", ap[1])
		crit.set("is_mystical_beast", ap[2])
		crit.set("creature_form", ap[3])
		add_child(crit)


func _make_box_mesh(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _make_static_box(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var mi := _make_box_mesh(size, Vector3.ZERO, mat)
	sb.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)
	return sb


func _make_invisible_wall(size: Vector3, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	sb.add_child(col)
	return sb


func _make_flat_decal(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := _make_box_mesh(size, pos, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_ghost_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, 0.65)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.4
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
