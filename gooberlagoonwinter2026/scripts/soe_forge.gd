extends Node3D
## Shard of Eternity — CHAPTER III: THE EMBER FORGES OF KHAZ-DURN (4x Expanded!)
## Subterranean volcanic foundry (220x220m), realistic GPU Fire Beacons,
## Forgemaster Borin (spoiler-free), 3D Pressure-Bar Sluice Valves,
## Mystical Beast: Pyroclast the Magma Wyrm (drops Wyrm Core for Star-Ore!),
## Great Sun-Anvil (Solaris Runeblade + Ember Key), 4-Step Rising Elemental Reliefs,
## Cross-Realm Backtrack Magma-Glass Vault (requires Ch. IV Frostfire Lantern),
## and Boss: Ignis-Vex guarding the Ember-Shard & Glacier Gate to Ch. IV!

const Tex := preload("res://scripts/soe_textures.gd")
const Shaders := preload("res://scripts/soe_shaders.gd")
const Sculpt := preload("res://scripts/soe_sculptor.gd")
const Assets := preload("res://scripts/soe_assets.gd")
const InterScr := preload("res://scripts/soe_interactable.gd")
const SprigganScr := preload("res://scripts/soe_spriggan.gd")
const DungeonsScr := preload("res://scripts/soe_dungeons.gd")

var state: Node = null

var _env: Environment
var _sky_mat: ShaderMaterial
var _flicker_lights: Array[Dictionary] = []
var _floating_props: Array[Dictionary] = []
var _borin_eyelids: Array = []
var _borin_blink: float = 3.2
var _borin_talks: int = 0

var _valve_step: int = 0
var _valve_glows: Array[OmniLight3D] = []
var _bridge_gate_vis: Node3D
var _bridge_deck_vis: Node3D
var _bridge_blocker: StaticBody3D

var _elem_step: int = 0
var _elem_flames: Array[Node3D] = []
var _ring_reliquary: Node3D

var _vault_door_vis: Node3D
var _vault_door_body: StaticBody3D
var _vault_gate_inter: Node3D

var _wisp_root: Node3D
var _wisp_wing_l: Node3D
var _wisp_wing_r: Node3D
var _wisp_guide_timer: float = 0.0
var _wisp_guide_target: Vector3 = Vector3.ZERO
var _zone_timer: float = 0.0
var _party_dancers: Array[Node3D] = []


class _ForgeCrate extends Node3D:
	var state_ref: Node = null
	var broken: bool = false
	var reward_kind: String = "gold"
	var display_name: String = "Ironbound Foundry Crate"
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
			state_ref.play_sfx("crate_break", 0.92, 0.08)
			if reward_kind == "tonic":
				state_ref.add_item("hearth_tonic")
				state_ref.narrate("Iron straps snap—inside rests a Vial of Hearth Tonic!", "Narrator", 4.5, global_position + Vector3(0, 1.5, 0))
			else:
				state_ref.add_coins(4)
				state_ref.narrate("Foundry boards splinter—4 Dwarven Crowns clatter on the basalt!", "Narrator", 4.5, global_position + Vector3(0, 1.5, 0))


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_forge_environment()
	_build_cavern_floor_and_magma()
	_build_foundry_arches_and_embers()
	_build_arrival_arch_and_borin()
	_build_sluice_valve_puzzle()
	_build_anvil_and_ore_puzzle()
	_build_magma_glass_backtrack_vault()
	_build_elemental_riddle_hall()
	_build_forge_fire_beacons()
	_build_sanctum_vault_and_ignis()
	_build_forge_crates()
	_build_lumina_wisp()
	DungeonsScr.attach_to_realm(self, state, 3, _env)
	if state != null and state.is_victory_party():
		_build_forge_party_festival()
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
		var brazier_bonus := float(int(state.forge_braziers_lit)) * 4.0
		var clear_bonus := 10.0 if bool(state.flags.get("ignis_defeated", false)) else 0.0
		var target_end := 125.0 if party_on else (28.0 + sight_bonus + lantern_bonus + brazier_bonus + clear_bonus)
		_env.fog_depth_end = lerpf(_env.fog_depth_end, target_end, clampf(delta * 2.0, 0.0, 1.0))
		var target_vden := 0.005 if party_on else (0.015 if float(state.sun_sight_timer) > 0.0 else maxf(0.016, 0.032 - float(int(state.forge_braziers_lit)) * 0.004))
		_env.volumetric_fog_density = lerpf(_env.volumetric_fog_density, target_vden, clampf(delta * 2.0, 0.0, 1.0))
	for di in _party_dancers.size():
		var dn := _party_dancers[di]
		if is_instance_valid(dn):
			dn.position.y = absf(sin(t * 5.8 + float(di) * 1.1)) * 0.16
			dn.rotation.z = sin(t * 2.9 + float(di)) * 0.06

	if state != null:
		var sluice_done: bool = bool(state.flags.get("sluice_solved", false))
		for vi in _valve_glows.size():
			var vl := _valve_glows[vi]
			if is_instance_valid(vl):
				if sluice_done or vi < _valve_step:
					vl.light_energy = 2.4
					vl.light_color = Color(0.36, 1.0, 0.62)
				else:
					vl.light_energy = 0.75
					vl.light_color = Color(1.0, 0.45, 0.16)

	_borin_blink -= delta
	var bb := _borin_blink <= 0.13
	if _borin_blink <= 0.0:
		_borin_blink = randf_range(2.8, 5.2)
	for lid in _borin_eyelids:
		if is_instance_valid(lid):
			(lid as Node3D).scale.y = 1.45 if bb else 0.05
			(lid as Node3D).position.y = 0.028 if bb else 0.036

	for entry in _flicker_lights:
		var lt: OmniLight3D = entry["light"]
		if is_instance_valid(lt):
			lt.light_energy = float(entry["base"]) + sin(t * 7.8 + float(entry["phase"])) * 0.28
	for fp in _floating_props:
		var nd: Node3D = fp["node"]
		if is_instance_valid(nd) and nd.visible:
			nd.position.y = float(fp["base_y"]) + sin(t * 2.4 + float(fp["phase"])) * 0.14
			nd.rotate_y(delta * float(fp["spin"]))

	_update_lumina_wisp(delta, t)
	_zone_timer += delta
	if _zone_timer >= 0.35:
		_zone_timer = 0.0
		_check_forge_zones()


# ============================================================================
# 1. VOLCANIC SMOKE FOG (~28M) & MOLTEN CAVERN ATMOSPHERE
# ============================================================================
func _build_forge_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = Shaders.make_twilight_sky_material()
	_sky_mat.set_shader_parameter("horizon_color", Color(0.28, 0.10, 0.05))
	_sky_mat.set_shader_parameter("mid_sky_color", Color(0.10, 0.05, 0.06))
	_sky_mat.set_shader_parameter("zenith_color", Color(0.04, 0.02, 0.03))
	_sky_mat.set_shader_parameter("halo_violet", Color(1.0, 0.44, 0.12))
	sky.sky_material = _sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.32, 0.16, 0.11)
	env.ambient_light_energy = 0.66
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.tonemap_white = 4.8

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.16, 0.07, 0.05)
	env.fog_light_energy = 0.96
	env.fog_depth_begin = 7.0
	env.fog_depth_end = 28.0
	env.fog_depth_curve = 1.15
	env.fog_sky_affect = 0.78

	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.28
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.50
	env.ssao_detail = 0.65

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.032
	env.volumetric_fog_albedo = Color(0.30, 0.14, 0.09)
	env.volumetric_fog_emission = Color(0.05, 0.018, 0.008)
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 42.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var top_glow := DirectionalLight3D.new()
	top_glow.light_color = Color(1.0, 0.68, 0.40)
	top_glow.light_energy = 0.95
	top_glow.shadow_enabled = true
	top_glow.shadow_opacity = 0.70
	top_glow.shadow_blur = 1.6
	top_glow.shadow_bias = 0.04
	top_glow.shadow_normal_bias = 1.5
	top_glow.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	top_glow.rotation_degrees = Vector3(-48.0, 22.0, 0.0)
	add_child(top_glow)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.55, 0.62, 0.85)
	rim.light_energy = 0.30
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-22.0, -150.0, 0.0)
	add_child(rim)


# ============================================================================
# 2. 4X EXPANDED OBSIDIAN FOUNDRY PLATFORMS & MAGMA SEA (220x220m!)
# ============================================================================
func _build_cavern_floor_and_magma() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(220.0, 2.0, 220.0)
	col.shape = bs
	col.position = Vector3(0.0, -1.0, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)

	var lava_mat := Tex.make_material("molten_magma", Color.WHITE, 0.32, 0.0, Vector3(30, 30, 1))
	lava_mat.emission_enabled = true
	lava_mat.emission_texture = Tex.get_texture("molten_magma")
	lava_mat.emission = Color(1.0, 0.45, 0.12)
	lava_mat.emission_energy_multiplier = 1.22
	add_child(_make_flat_decal(Vector3(214.0, 0.12, 214.0), Vector3(0.0, -0.08, 0.0), lava_mat))

	var obs_mat := Tex.make_material("obsidian_brick", Color(0.92, 0.88, 0.86), 0.82, 0.12, Vector3(5.0, 5.0, 1.0))
	var path_ns := Tex.make_material("obsidian_brick", Color(0.94, 0.90, 0.86), 0.80, 0.14, Vector3(2.4, 18.0, 1.0))
	var path_ew := Tex.make_material("obsidian_brick", Color(0.94, 0.90, 0.86), 0.80, 0.14, Vector3(16.0, 2.4, 1.0))

	# South Arrival & Valve Courtyard (z = 24..74)
	add_child(_make_flat_decal(Vector3(22.0, 0.18, 52.0), Vector3(0.0, 0.09, 49.0), obs_mat))
	# Central Anvil Island (z = -10..18) & North Sanctum Causeway (z = -66..-10)
	add_child(_make_flat_decal(Vector3(20.0, 0.18, 28.0), Vector3(0.0, 0.09, 4.0), obs_mat))
	add_child(_make_flat_decal(Vector3(6.8, 0.18, 56.0), Vector3(0.0, 0.09, -34.0), path_ns))
	# West Crystal Vein & NW Hall of Elements Causeways
	add_child(_make_flat_decal(Vector3(46.0, 0.18, 5.0), Vector3(-21.0, 0.09, 8.0), path_ew))
	add_child(_make_flat_decal(Vector3(5.0, 0.18, 40.0), Vector3(-40.0, 0.09, -10.0), path_ns))
	# East Smelter & SE Magma-Glass Vault Causeways
	add_child(_make_flat_decal(Vector3(46.0, 0.18, 5.0), Vector3(21.0, 0.09, 8.0), path_ew))
	add_child(_make_flat_decal(Vector3(5.0, 0.18, 40.0), Vector3(42.0, 0.09, 26.0), path_ns))

	var obs_dais_mat := Tex.make_material("obsidian_brick", Color(0.92, 0.88, 0.86), 0.78, 0.14, Vector3(0.30, 0.30, 0.30), true, 0.85)
	for plat in [
		[Vector3(-42.0, 0.10, 8.0), 12.5],    # West Crystal Vein & Pyroclast Arena
		[Vector3(42.0, 0.10, 8.0), 10.5],     # East Smelter Alcove
		[Vector3(42.0, 0.10, 44.0), 9.6],     # SE Backtrack Magma-Glass Vault!
		[Vector3(-40.0, 0.10, -28.0), 11.2],  # NW Hall of Four Elements
		[Vector3(0.0, 0.12, -64.0), 14.0],    # North Molten Sanctum (Ignis-Vex Arena!)
	]:
		var fd := Assets.instantiate("arena_dais", null, {
			"PrimaryStone": obs_dais_mat,
			"AccentRing": {"albedo": Color(1.0, 0.58, 0.16), "emit": Color(1.0, 0.42, 0.08), "emit_pow": 0.95},
		})
		if fd != null:
			fd.position = Vector3((plat[0] as Vector3).x, 0.0, (plat[0] as Vector3).z)
			var r: float = float(plat[1])
			fd.scale = Vector3(r, 1.0, r)
			add_child(fd)
		else:
			add_child(Sculpt._cyl(float(plat[1]), float(plat[1]) + 0.9, 0.24, plat[0], obs_mat, 20))

	for b in [
		[Vector3(186, 8, 2), Vector3(0, 4, 86)],
		[Vector3(186, 8, 2), Vector3(0, 4, -86)],
		[Vector3(2, 8, 186), Vector3(-86, 4, 0)],
		[Vector3(2, 8, 186), Vector3(86, 4, 0)],
	]:
		add_child(_make_invisible_wall(b[0], b[1]))


# ============================================================================
# 3. TOWERING IRON FOUNDRY ARCHES, BASALT SPIRES & RISING EMBERS
# ============================================================================
func _build_foundry_arches_and_embers() -> void:
	var iron := Tex.make_material("rune_stone", Color(0.24, 0.20, 0.22), 0.44, 0.78)
	var obs := Tex.make_material("obsidian_brick", Color(0.76, 0.70, 0.72), 0.88)

	for az in [64.0, 46.0, 28.0, 12.0, -10.0, -28.0, -46.0]:
		var fa_glb := Assets.instantiate("forge_arch_dwarven", null, {"PrimaryStone": obs})
		if fa_glb != null:
			fa_glb.position = Vector3(0.0, 0.0, az)
			fa_glb.scale = Vector3(2.45, 1.62, 1.15)
			add_child(fa_glb)
			add_child(_make_invisible_wall(Vector3(2.4, 12.0, 2.2), Vector3(-10.2, 6.0, az)))
			add_child(_make_invisible_wall(Vector3(2.4, 12.0, 2.2), Vector3(10.2, 6.0, az)))
		else:
			add_child(_make_static_box(Vector3(1.5, 12.0, 1.5), Vector3(-10.5, 6.0, az), obs))
			add_child(_make_static_box(Vector3(1.5, 12.0, 1.5), Vector3(10.5, 6.0, az), obs))
			add_child(_make_box_mesh(Vector3(22.6, 1.2, 1.3), Vector3(0.0, 12.0, az), iron))
		for sx: float in [-9.2, 9.2]:
			var sconce := Node3D.new()
			sconce.position = Vector3(sx, 4.2, az)
			add_child(sconce)
			sconce.add_child(_make_box_mesh(Vector3(0.95, 0.12, 0.16), Vector3(-0.35 if sx > 0 else 0.35, 0.0, 0.0), iron))
			sconce.add_child(Sculpt._cyl(0.42, 0.24, 0.34, Vector3(0.0, 0.18, 0.0), iron, 10))
			for fi in range(3):
				var fp := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(0.75, 1.25)
				fp.mesh = q
				fp.position = Vector3(0.0, 0.85, 0.0)
				fp.rotation_degrees.y = float(fi) * 60.0
				fp.material_override = Shaders.make_fire_material(Color(1.0, 0.96, 0.70), Color(1.0, 0.46, 0.08), Color(0.92, 0.14, 0.02), float(fi) * 2.1 + az)
				fp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sconce.add_child(fp)
			var lt := OmniLight3D.new()
			lt.light_color = Color(1.0, 0.52, 0.16)
			lt.light_energy = 2.0
			lt.omni_range = 14.5
			lt.position = Vector3(0.0, 0.95, 0.0)
			sconce.add_child(lt)
			_flicker_lights.append({"light": lt, "base": 2.0, "phase": randf() * TAU})

	var rng := RandomNumberGenerator.new()
	rng.seed = 3309
	for i in range(44):
		var a := float(i) * TAU / 44.0 + rng.randf_range(-0.06, 0.06)
		var rad := rng.randf_range(68.0, 84.0)
		var rx := cos(a) * rad
		var rz := sin(a) * rad
		if absf(rx) < 18.0:
			continue
		var h := rng.randf_range(12.0, 24.0)
		add_child(Sculpt._cyl(rng.randf_range(1.6, 3.0), rng.randf_range(3.6, 5.8), h, Vector3(rx, h * 0.5 - 0.5, rz), obs, 7))

	var embers := CPUParticles3D.new()
	embers.position = Vector3(0, 0.6, 4.0)
	embers.amount = 110
	embers.lifetime = 5.2
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(68.0, 0.5, 72.0)
	embers.direction = Vector3(0.0, 1.0, 0.0)
	embers.spread = 22.0
	embers.initial_velocity_min = 0.9
	embers.initial_velocity_max = 2.4
	embers.gravity = Vector3(0.0, 0.18, 0.0)
	var em := SphereMesh.new()
	em.radius = 0.065
	em.height = 0.13
	var em_mat := Sculpt._flat_mat(Color(1.0, 0.72, 0.24), 0.1, 0.0, Color(1.0, 0.54, 0.12), 3.4)
	em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.material = em_mat
	embers.mesh = em
	add_child(embers)


# ============================================================================
# 4. ARRIVAL RETURN ARCH & FORGEMASTER BORIN (Spoiler-Free Lore!)
# ============================================================================
func _build_arrival_arch_and_borin() -> void:
	var obs := Tex.make_material("obsidian_brick", Color(0.80, 0.76, 0.78), 0.85)
	var arch := _new_inter()
	arch.position = Vector3(-6.2, 0.0, 67.6)
	arch.rotation_degrees.y = 62.0
	arch.display_name = "Deep-Gate Return Arch (to Ch. II Marshes)"
	arch.action_verb = "Return to Ch. II via"
	arch.interact_range = 4.8
	arch.setup_collider(Vector3(6.0, 5.8, 2.4), Vector3(0, 2.9, 0))
	add_child(arch)
	var f_ret := Assets.instantiate("forge_arch_dwarven", null, {"PrimaryStone": obs})
	if f_ret != null:
		f_ret.scale = Vector3(0.76, 0.90, 0.78)
		arch.add_child(f_ret)
	else:
		arch.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(-2.7, 3.0, 0), obs))
		arch.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(2.7, 3.0, 0), obs))
		arch.add_child(_make_static_box(Vector3(7.2, 1.3, 1.4), Vector3(0, 6.2, 0), obs))
	var pm := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(4.4, 5.4)
	pm.mesh = pq
	pm.position = Vector3(0, 3.0, 0)
	var pmat := Shaders.make_portal_material()
	pmat.set_shader_parameter("color_outer", Color(0.12, 0.64, 0.52))
	pmat.set_shader_parameter("color_inner", Color(0.56, 0.98, 0.84))
	pm.material_override = pmat
	arch.add_child(pm)
	arch.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.request_chapter_travel(2, false)
	)

	var borin := _new_inter()
	borin.position = Vector3(4.5, 0.16, 62.0)
	borin.rotation_degrees.y = 146.0
	borin.display_name = "Master Forgemaster Borin"
	borin.action_verb = "Speak with"
	borin.interact_range = 4.2
	borin.lore_key = "borin"
	borin.setup_collider(Vector3(1.8, 2.2, 1.8), Vector3(0, 1.1, 0))
	add_child(borin)
	var tunic := Tex.make_material("cloth_weave", Color(0.46, 0.18, 0.10), 0.86)
	var vis := Sculpt.build_npc_sculpture(tunic, "forgemaster", false, false)
	if vis.has_meta("head"):
		var bh: Node3D = vis.get_meta("head")
		if bh != null and bh.has_meta("eyelids"):
			_borin_eyelids = bh.get_meta("eyelids")
	borin.add_child(vis)

	borin.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags["borin_met"] = true
		_borin_talks += 1
		state.restore_all()
		state.play_sfx("anvil_strike", 0.70)
		var is_won: bool = bool(state.flags.get("ember_shard_claimed", false))
		var intro_txt := "Ha! Ignis-Vex is nothing but cooling slag! Take the Glacier Gate past the sanctum and climb into the high snows!" if is_won else "By the Great Sun-Anvil, welcome to Khaz-Durn! The drawbridge chains are locked tight—study the glowing molten pressure bars beside the three sluice wheels to drop it!"
		var intro_v := "borin_victory" if is_won else "borin_intro"
		var opts := [
			{"label": "What happened to Khaz-Durn?", "reply": "When the Ember-Shard fell into our deepest crucible, Ignis-Vex rose from the slag and drove my kin from the halls. Only the Great Sun-Anvil still remembers how to temper true solar steel.", "voice": "borin_opt_lore"},
			{"label": "Tell me of the Magma Wyrm.", "reply": "Pyroclast! A winged magma drake nesting over our meteoric Star-Ore in the western cavern. Break its guard with a true parry, crack its molten core, and bring that ore back to my anvil!", "voice": "borin_opt_beast"},
			{"label": "What of the Hall of Elements and Sealed Vault?", "reply": "In the northwestern hall, four carved relief plinths rise like steps—read their heights from lowest to tallest. And that glowing magma-glass vault to the southeast? Too hot even for dwarven tongs—only eternal glacier frost could cool it.", "voice": "borin_opt_secrets"},
			{"label": "Give me a straight hint, Forgemaster. [Hint]", "kind": "hint"},
			{"label": "Back to the forge, Borin.", "kind": "bye", "reply": "Strike true, lad—and let the hammers ring!", "voice": "borin_bye"},
		]
		state.open_npc_dialogue("Forgemaster Borin", intro_txt, intro_v, opts, Vector3(4.5, 2.0, 62.0))
	)


# ============================================================================
# 5. PUZZLE 1 — 3D PRESSURE-GAUGE SLUICE VALVES (1, 2, 3 Glowing Molten Bars — No Text Spoiler!)
# ============================================================================
func _build_sluice_valve_puzzle() -> void:
	var obs := Tex.make_material("obsidian_brick", Color(0.75, 0.72, 0.74), 0.84)
	var iron_m := Sculpt._flat_mat(Color(0.50, 0.56, 0.66), 0.34, 0.82)
	var copper_m := Sculpt._flat_mat(Color(0.88, 0.46, 0.24), 0.30, 0.82)
	var gold_m := Sculpt._flat_mat(Color(0.98, 0.80, 0.28), 0.24, 0.88, Color(0.9, 0.65, 0.18), 0.35)
	var bar_glow := Sculpt._flat_mat(Color(1.0, 0.78, 0.28), 0.1, 0.0, Color(1.0, 0.54, 0.12), 3.4)

	# Drawbridge spanning chasm at z = 19..24
	var already_down: bool = bool(state.flags.get("sluice_solved", false))
	_bridge_deck_vis = _make_flat_decal(Vector3(7.4, 0.22, 8.2), Vector3(0.0, 0.12, 21.0), Tex.make_material("rune_stone", Color(0.76, 0.68, 0.62), 0.72, 0.35))
	_bridge_deck_vis.visible = already_down
	add_child(_bridge_deck_vis)

	_bridge_gate_vis = Node3D.new()
	_bridge_gate_vis.position = Vector3(0.0, 0.15, 22.8)
	_bridge_gate_vis.visible = not already_down
	add_child(_bridge_gate_vis)
	_bridge_gate_vis.add_child(_make_box_mesh(Vector3(7.4, 5.2, 0.60), Vector3(0.0, 2.6, 0.0), iron_m))
	_bridge_gate_vis.add_child(_make_box_mesh(Vector3(7.6, 0.50, 0.72), Vector3(0.0, 4.9, 0.0), gold_m))

	_bridge_blocker = _make_invisible_wall(Vector3(24.0, 5.5, 1.5), Vector3(0.0, 2.7, 23.0))
	if already_down:
		_bridge_blocker.collision_layer = 0
	add_child(_bridge_blocker)

	# 3 Great Sluice Wheels — EACH flanked by a physical 3D Pressure Gauge Pillar with 1, 2, or 3 glowing bars!
	var valves := [
		[Vector3(-7.6, 0.16, 42.0), "Iron Sluice Valve", iron_m, 0, 1],
		[Vector3(7.6, 0.16, 42.0), "Copper Sluice Valve", copper_m, 1, 2],
		[Vector3(0.0, 0.16, 30.0), "Gold Sluice Valve", gold_m, 2, 3],
	]
	for v in valves:
		var vpos: Vector3 = v[0]
		var vname: String = String(v[1])
		var vmat: Material = v[2]
		var vidx: int = int(v[3])
		var bars: int = int(v[4])

		var inter := _new_inter()
		inter.position = vpos
		inter.display_name = vname
		inter.action_verb = "Turn"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(2.0, 2.6, 2.0), Vector3(0, 1.2, 0))
		add_child(inter)

		inter.add_child(Sculpt._cyl(0.46, 0.58, 1.18, Vector3(0, 0.59, 0), obs, 10))
		var wheel := Node3D.new()
		wheel.position = Vector3(0, 1.38, 0)
		inter.add_child(wheel)
		var fv_glb := Assets.instantiate("forge_valve", null, {"ValveMetal": vmat})
		if fv_glb != null:
			wheel.add_child(fv_glb)
		else:
			var tor := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.38
			tm.outer_radius = 0.54
			tor.mesh = tm
			tor.material_override = vmat
			wheel.add_child(tor)

		# Tall 3D Physical Pressure Gauge Totem right behind wheel showing 1, 2, or 3 bright glowing bands!
		var gx := -1.8 if vidx == 0 else (1.8 if vidx == 1 else 0.0)
		var gz := 0.0 if vidx < 2 else -2.0
		inter.add_child(_make_box_mesh(Vector3(0.68, 3.6, 0.68), Vector3(gx, 1.8, gz), obs))
		for bi in range(bars):
			inter.add_child(_make_box_mesh(Vector3(0.80, 0.22, 0.80), Vector3(gx, 0.95 + float(bi) * 0.78, gz), bar_glow))

		var vl := OmniLight3D.new()
		vl.light_color = Color(1.0, 0.45, 0.16)
		vl.light_energy = 0.8
		vl.omni_range = 7.0
		vl.position = Vector3(0, 2.0, 0)
		inter.add_child(vl)
		_valve_glows.append(vl)

		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get("sluice_solved", false)):
				state.narrate("The %s hums smoothly; the drawbridge is down." % vname, "Narrator", 3.5)
				return
			wheel.rotation_degrees.y += 90.0
			if vidx == _valve_step:
				_valve_step += 1
				state.play_sfx("valve_turn", 0.92, 0.04)
				state.rumble(0.24, 0.36, 0.16)
				if _valve_step >= 3:
					state.flags["sluice_solved"] = true
					state.record_puzzle_solved("forge_sluice_valves")
					_bridge_gate_vis.visible = false
					_bridge_deck_vis.visible = true
					_bridge_blocker.collision_layer = 0
					state.play_sfx("bridge_lower", 0.98)
					state.play_sfx("discovery_swell", 0.85)
					state.shake_camera(0.45)
					state.rumble(0.55, 0.85, 0.45)
					state.save_progress()
					state.refresh_objective()
					state.notify_causality("OBSIDIAN DRAWBRIDGE LOWERED!", "Path to the Great Sun-Anvil is now open!")
					state.narrate("THUNDEROUS CHAINS ROAR! The Obsidian Drawbridge slams down across the magma chasm!", "Narrator", 7.0)
				else:
					state.narrate("CLANG! %s locks into pressure! (%d/3)" % [vname, _valve_step], "Narrator", 4.0)
			else:
				_valve_step = 0
				state.play_sfx("steam_hiss", 0.92)
				state.shake_camera(0.20)
				state.narrate("HISS! Scalding steam vents and resets the valves. Count the glowing pressure bars on each gauge pillar...", "Narrator", 5.5)
		)


# ============================================================================
# 6. MYSTICAL BEAST PYROCLAST + STAR-ORE + COAL -> GREAT SUN-ANVIL
# ============================================================================
func _build_anvil_and_ore_puzzle() -> void:
	var obs := Tex.make_material("obsidian_brick", Color(0.75, 0.72, 0.74), 0.85)
	var gold_m := Sculpt._flat_mat(Color(1.0, 0.80, 0.28), 0.22, 0.86, Color(1.0, 0.56, 0.14), 1.4)
	var ore_m := Sculpt._flat_mat(Color(1.0, 0.76, 0.26), 0.16, 0.7, Color(1.0, 0.58, 0.14), 2.8)
	var coal_m := Sculpt._flat_mat(Color(0.95, 0.30, 0.08), 0.4, 0.2, Color(1.0, 0.36, 0.06), 3.0)

	# WEST CRYSTAL VEIN (x = -42, z = 8): Guarded by MYSTICAL BEAST PYROCLAST, THE MAGMA WYRM!
	var ore_pos := Vector3(-46.0, 0.16, 8.0)
	var ore_inter := _new_inter()
	ore_inter.position = ore_pos
	ore_inter.display_name = "Meteoric Star-Ore Vein"
	ore_inter.action_verb = "Mine"
	ore_inter.interact_range = 4.0
	ore_inter.setup_collider(Vector3(2.4, 2.6, 2.4), Vector3(0, 1.2, 0))
	add_child(ore_inter)
	ore_inter.add_child(Sculpt._cyl(0.7, 1.2, 1.4, Vector3(0, 0.7, 0), obs, 7))
	var ore_crys := Sculpt._sphere(0.46, Vector3(0, 1.60, 0), ore_m, Vector3(0.85, 1.45, 0.85), 6, 4)
	var ore_done: bool = bool(state.flags.get("star_ore_taken", false))
	ore_crys.visible = not ore_done
	ore_inter.is_active = not ore_done
	ore_inter.add_child(ore_crys)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.72, 0.26)
	ol.light_energy = 2.0
	ol.omni_range = 10.0
	ol.position = Vector3(0, 1.8, 0)
	ore_inter.add_child(ol)
	ore_inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("pyroclast_defeated", false)) and not state.has_item("wyrm_core"):
			state.narrate("Hardened volcanic slag encases the Star-Ore! Defeat Pyroclast the Magma Wyrm to shatter it with its Core Crystal.", "Narrator", 6.0)
			return
		state.remove_item("wyrm_core")
		state.flags["star_ore_taken"] = true
		if not state.has_item("star_ore"):
			state.add_item("star_ore")
		ore_crys.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("anvil_strike", 0.86)
		state.narrate("Pyroclast's Core splits the basalt shell—you claim blazing RAW STAR-ORE!", "Narrator", 6.5)
	)

	if not bool(state.flags.get("pyroclast_defeated", false)):
		var wyrm: CharacterBody3D = SprigganScr.new()
		wyrm.set("state", state)
		wyrm.position = Vector3(-40.0, 0.2, 8.2)
		wyrm.set("display_name", "Pyroclast, the Magma Wyrm")
		wyrm.set("is_mystical_beast", true)
		wyrm.set("creature_form", "wyrm")
		wyrm.set("enemy_theme", "forge")
		wyrm.set("max_hp", 195.0)
		wyrm.set("attack_damage", 25.0)
		wyrm.set("move_speed", 4.1)
		wyrm.set("aggro_radius", 18.0)
		wyrm.set("leash_radius", 28.0)
		wyrm.defeated.connect(func(_p: Vector3) -> void:
			state.flags["pyroclast_defeated"] = true
			if not state.has_item("wyrm_core"):
				state.add_item("wyrm_core")
			state.add_coins(6)
			state.play_sfx("unpetrify", 0.94)
			state.save_progress()
			state.narrate("PYROCLAST CRASHES TO THE OBSIDIAN! You claim PYROCLAST'S CORE CRYSTAL (+6 Gold)—use it to split open the Star-Ore Vein!", "Narrator", 8.0, ore_pos + Vector3(0, 2.0, 0))
		)
		add_child(wyrm)

	# EAST SMELTER ALCOVE (x = 42, z = 8): Ember-Heart Coal (guarded by Ash Stalker & Cinder Golem!)
	var coal_pos := Vector3(45.5, 0.16, 8.0)
	var coal_inter := _new_inter()
	coal_inter.position = coal_pos
	coal_inter.display_name = "Smelter Ember-Heart Coal Hopper"
	coal_inter.action_verb = "Gather"
	coal_inter.interact_range = 4.0
	coal_inter.setup_collider(Vector3(2.4, 2.2, 2.4), Vector3(0, 1.0, 0))
	add_child(coal_inter)
	var cruc_glb := Assets.instantiate("forge_crucible", null, {"PrimaryStone": obs})
	if cruc_glb != null:
		coal_inter.add_child(cruc_glb)
	else:
		coal_inter.add_child(_make_box_mesh(Vector3(1.8, 1.0, 1.8), Vector3(0, 0.5, 0), obs))
	var coal_pile := Sculpt._sphere(0.68, Vector3(0, 1.05, 0), coal_m, Vector3(1.1, 0.65, 1.1), 10, 8)
	var coal_done: bool = bool(state.flags.get("coal_taken", false))
	coal_pile.visible = not coal_done
	coal_inter.is_active = not coal_done
	coal_inter.add_child(coal_pile)
	coal_inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags["coal_taken"] = true
		if not state.has_item("bellows_coal"):
			state.add_item("bellows_coal")
		coal_pile.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("brazier_ignite", 0.88)
		state.narrate("You scoop white-hot EMBER-HEART COAL from the smelter hopper!", "Narrator", 5.5)
	)

	var stalker: CharacterBody3D = SprigganScr.new()
	stalker.set("state", state)
	stalker.position = Vector3(38.0, 0.2, 8.5)
	stalker.set("display_name", "Ash Stalker")
	stalker.set("enemy_theme", "forge")
	stalker.set("is_stalker", true)
	stalker.set("max_hp", 84.0)
	stalker.set("attack_damage", 20.0)
	stalker.set("move_speed", 4.6)
	add_child(stalker)

	# CENTRAL GREAT SUN-ANVIL (x = 0, z = 4)
	var anvil := _new_inter()
	anvil.position = Vector3(0.0, 0.16, 4.0)
	anvil.display_name = "The Great Sun-Anvil of Khaz-Durn"
	anvil.action_verb = "Forge at"
	anvil.interact_range = 4.4
	anvil.setup_collider(Vector3(2.8, 2.6, 2.2), Vector3(0, 1.2, 0))
	add_child(anvil)
	var g_anv := Assets.instantiate("upgrade_anvil", null, {
		"PrimaryStone": obs,
		"PolishedSteel": gold_m,
		"AccentGold": {"albedo": Color(1.0, 0.80, 0.28), "emit": Color(1.0, 0.58, 0.14), "emit_pow": 1.4},
	})
	if g_anv != null:
		g_anv.scale = Vector3(1.38, 1.32, 1.38)
		anvil.add_child(g_anv)
	else:
		anvil.add_child(Sculpt._cyl(1.4, 1.8, 0.45, Vector3(0, 0.22, 0), obs, 12))
		anvil.add_child(_make_box_mesh(Vector3(1.8, 0.78, 0.92), Vector3(0, 0.84, 0), Tex.make_material("rune_stone", Color(0.28, 0.26, 0.30), 0.35, 0.85)))
		anvil.add_child(_make_box_mesh(Vector3(2.4, 0.32, 1.05), Vector3(0, 1.32, 0), gold_m))
	var al := OmniLight3D.new()
	al.light_color = Color(1.0, 0.68, 0.24)
	al.light_energy = 2.6
	al.omni_range = 13.0
	al.position = Vector3(0, 2.1, 0)
	anvil.add_child(al)
	_flicker_lights.append({"light": al, "base": 2.6, "phase": 1.2})

	anvil.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if bool(state.flags.get("solaris_forged", false)):
			state.narrate("The Great Sun-Anvil still rings faintly from forging the Solaris Runeblade!", "Narrator", 4.5)
			return
		if not state.has_item("star_ore") or not state.has_item("bellows_coal"):
			state.narrate("Two recessed molds sit cold atop the Great Sun-Anvil—one shaped for Meteoric Ore, the other for volcanic Smelter Coal.", "Narrator", 6.5)
			return
		state.remove_item("star_ore")
		state.remove_item("bellows_coal")
		state.flags["solaris_forged"] = true
		state.record_puzzle_solved("forge_sun_anvil")
		state.weapon_tier = maxi(state.weapon_tier, 3)
		state.add_item("ember_key")
		state.play_sfx("anvil_strike", 1.0)
		state.play_sfx("unpetrify", 0.92)
		state.shake_camera(0.45)
		state.rumble(0.60, 0.88, 0.45)
		state.save_progress()
		state.refresh_objective()
		state.narrate("CLANG! GOLDEN SPARKS ERUPT! You forge the SOLARIS RUNEBLADE and the RUNED EMBER KEY—a blade hot enough even to melt sealed volcanic vaults back in Solmere!", "Narrator", 8.5)
	)


# ============================================================================
# 7. CROSS-REALM BACKTRACK VAULT #4: MAGMA-GLASS VAULT (SE -> Requires Ch. IV Frostfire Lantern!)
# ============================================================================
func _build_magma_glass_backtrack_vault() -> void:
	var vp := Vector3(42.0, 0.16, 44.0)
	var obs := Tex.make_material("obsidian_brick", Color(0.75, 0.72, 0.74), 0.85)
	var heat_m := _make_ghost_mat(Color(1.0, 0.46, 0.12))
	heat_m.albedo_color.a = 0.65
	var frost_glyph := Sculpt._flat_mat(Color(0.56, 0.94, 1.0), 0.12, 0.2, Color(0.42, 0.90, 1.0), 3.0)

	var vault := _new_inter()
	vault.position = vp
	vault.display_name = "Superheated Magma-Glass Vault"
	vault.action_verb = "Examine"
	vault.interact_range = 4.4
	vault.setup_collider(Vector3(3.8, 3.8, 2.6), Vector3(0, 1.8, 0))
	add_child(vault)
	vault.add_child(_make_static_box(Vector3(3.8, 3.6, 1.4), Vector3(0, 1.8, -0.6), obs))
	var wall_vis := _make_box_mesh(Vector3(3.4, 3.0, 0.45), Vector3(0, 1.5, 0.45), heat_m)
	var done: bool = bool(state.flags.get("frostfire_edge_found", false))
	wall_vis.visible = not done
	vault.add_child(wall_vis)
	# Glacial Star-Lantern Glyph mounted above the superheated wall (environmental clue!)
	vault.add_child(Sculpt._sphere(0.38, Vector3(0, 3.3, 0.35), frost_glyph, Vector3(0.85, 1.25, 0.45), 10, 8))

	vault.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if bool(state.flags.get("frostfire_edge_found", false)):
			state.narrate("Cooled crystalline magma glass sparkles across the Vault of Eternal Temper.", "Narrator", 4.0)
			return
		if bool(state.has_frostfire_lantern):
			state.grant_frostfire_edge()
			state.record_puzzle_solved("backtrack_magma_glass")
			wall_vis.visible = false
			state.play_sfx("unpetrify", 0.98)
			state.play_sfx("anvil_strike", 0.92)
			state.shake_camera(0.42)
			state.narrate("Lyra's FROSTFIRE LANTERN cools the blazing wall into clear glass! Your blade drinks the dual quench: ETERNAL FROSTFIRE EDGE (+14 Permanent Damage & Gold-Cyan Slash Arcs!)", "Narrator", 9.0)
		else:
			state.narrate("Blistering magma-glass blocks this dwarven vault beneath an etched cyan lantern-star emblem. Only an enchanted alpine frost-flame could temper its heat...", "Narrator", 6.5)
	)


# ============================================================================
# 8. PUZZLE 3 — HALL OF FOUR ELEMENTS (3D Rising Sculpted Relief Altar — Zero Text Spoiler!)
# ============================================================================
func _build_elemental_riddle_hall() -> void:
	var center := Vector3(-40.0, 0.16, -28.0)
	var obs := Tex.make_material("obsidian_brick", Color(0.75, 0.72, 0.74), 0.85)

	# 4-STEP RISING SCULPTED RELIEF MONUMENT (North Wall — purely visual ascending height sequence!)
	# Step 1 (Short: Stone) -> Step 2 (Mid-Low: Tide) -> Step 3 (Mid-High: Ember) -> Step 4 (Tall: Gale)
	var relief_cols := [Color(0.76, 0.62, 0.36), Color(0.28, 0.86, 1.0), Color(1.0, 0.44, 0.14), Color(0.72, 1.0, 0.78)]
	for ri in range(4):
		var rh := 1.0 + float(ri) * 0.75
		var rx := (float(ri) - 1.5) * 1.45
		add_child(_make_static_box(Vector3(0.95, rh, 0.85), center + Vector3(rx, rh * 0.5, -7.8), obs))
		var rmat := Sculpt._flat_mat(relief_cols[ri], 0.15, 0.2, relief_cols[ri], 2.4)
		add_child(Sculpt._sphere(0.30, center + Vector3(rx, rh + 0.38, -7.8), rmat, Vector3.ONE, 10, 8))

	var rel := _new_inter()
	rel.position = center
	rel.display_name = "Reliquary of the Golem-Heart Ring"
	rel.action_verb = "Claim"
	rel.interact_range = 3.8
	rel.setup_collider(Vector3(1.8, 2.2, 1.8), Vector3(0, 1.1, 0))
	var solved: bool = bool(state.flags.get("forge_riddle_solved", false))
	var ring_taken: bool = bool(state.has_golem_ring)
	rel.is_active = solved and not ring_taken
	add_child(rel)
	_ring_reliquary = rel
	var rel_ped := Assets.instantiate("shard_pedestal", null, {
		"PrimaryStone": obs,
		"AccentGlow": {"albedo": Color(1.0, 0.64, 0.18), "emit": Color(1.0, 0.48, 0.10), "emit_pow": 1.3},
	})
	if rel_ped != null:
		rel_ped.scale = Vector3(0.95, 0.92, 0.95)
		rel.add_child(rel_ped)
	else:
		rel.add_child(Sculpt._cyl(0.65, 0.85, 1.0, Vector3(0, 0.5, 0), obs, 8))
	var ring_vis := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.22
	rtm.outer_radius = 0.34
	ring_vis.mesh = rtm
	ring_vis.position = Vector3(0, 1.55, 0)
	ring_vis.material_override = Sculpt._flat_mat(Color(1.0, 0.72, 0.24), 0.14, 0.88, Color(1.0, 0.52, 0.14), 3.0)
	ring_vis.visible = solved and not ring_taken
	rel.add_child(ring_vis)
	_floating_props.append({"node": ring_vis, "base_y": 1.55, "phase": 0.9, "spin": 2.2})
	rel.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		state.grant_golem_ring()
		state.add_coins(10)
		ring_vis.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("unpetrify", 0.95)
		state.narrate("You claim the GOLEM-HEART RING (+35 Max HP & rapid dodge-roll recovery!) and 10 Gold Crowns!", "Narrator", 7.5)
	)

	var elems := [
		[Vector3(-4.8, 0.0, -3.4), "Pedestal of Stone", Color(0.76, 0.62, 0.36), 0],
		[Vector3(4.8, 0.0, -3.4), "Pedestal of Tide", Color(0.28, 0.86, 1.0), 1],
		[Vector3(-4.8, 0.0, 2.8), "Pedestal of Ember", Color(1.0, 0.44, 0.14), 2],
		[Vector3(4.8, 0.0, 2.8), "Pedestal of Gale", Color(0.72, 1.0, 0.78), 3],
	]
	for e in elems:
		var epos: Vector3 = center + (e[0] as Vector3)
		var ename: String = String(e[1])
		var ecol: Color = e[2]
		var eidx: int = int(e[3])
		var p_inter := _new_inter()
		p_inter.position = epos
		p_inter.display_name = ename
		p_inter.action_verb = "Kindle"
		p_inter.interact_range = 3.6
		p_inter.setup_collider(Vector3(1.6, 2.2, 1.6), Vector3(0, 1.1, 0))
		add_child(p_inter)
		p_inter.add_child(Sculpt._cyl(0.36, 0.48, 1.05, Vector3(0, 0.52, 0), obs, 8))
		# Colored ring collar matching the northern relief monument!
		p_inter.add_child(Sculpt._cyl(0.44, 0.44, 0.16, Vector3(0, 0.98, 0), Sculpt._flat_mat(ecol, 0.2, 0.2, ecol, 1.5), 10))
		var orb := Sculpt._sphere(0.32, Vector3(0, 1.46, 0), Sculpt._flat_mat(ecol, 0.12, 0.1, ecol, 3.2), Vector3.ONE, 12, 8)
		orb.visible = solved
		p_inter.add_child(orb)
		_elem_flames.append(orb)

		p_inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get("forge_riddle_solved", false)):
				state.narrate("The %s glows in eternal harmony." % ename, "Narrator", 3.5)
				return
			if eidx == _elem_step:
				orb.visible = true
				_elem_step += 1
				state.play_sfx("stone_chime_%d" % mini(_elem_step, 3), 0.90)
				if _elem_step >= 4:
					state.flags["forge_riddle_solved"] = true
					state.record_puzzle_solved("forge_elemental_riddle")
					ring_vis.visible = true
					_ring_reliquary.is_active = true
					state.play_sfx("wish_chime", 0.96)
					state.shake_camera(0.32)
					state.narrate("ALL FOUR ELEMENTS RESONATE! The central Reliquary unlocks, revealing the GOLEM-HEART RING!", "Narrator", 7.0, center + Vector3(0, 1.8, 0))
				else:
					state.narrate("%s ignites! (%d/4)" % [ename, _elem_step], "Narrator", 3.5)
			else:
				_elem_step = 0
				for fl in _elem_flames:
					if is_instance_valid(fl):
						fl.visible = false
				state.play_sfx("steam_hiss", 0.85)
				state.narrate("The flames die out. Study the four rising colored pillars along the northern rim...", "Narrator", 5.5)
		)


# ============================================================================
# 9. 3 REALISTIC GPU FORGE FIRE BEACONS
# ============================================================================
func _build_forge_fire_beacons() -> void:
	var stone_m := Tex.make_material("obsidian_brick", Color(0.75, 0.72, 0.74), 0.86)
	var iron := Tex.make_material("rune_stone", Color(0.24, 0.20, 0.22), 0.44, 0.80)
	var pts := [
		[Vector3(-7.6, 0.16, 33.0), "South Foundry Fire Beacon"],
		[Vector3(-22.0, 0.16, 10.6), "Crystal Vein Fire Beacon"],
		[Vector3(22.0, 0.16, 10.6), "Smelter Crossing Fire Beacon"],
	]
	for idx in pts.size():
		var bpos: Vector3 = pts[idx][0]
		var bname: String = String(pts[idx][1])
		var fk := "forge_brazier_%d" % idx
		var already: bool = bool(state.flags.get(fk, false))
		var br := _new_inter()
		br.position = bpos
		br.display_name = bname
		br.action_verb = "Warm Hands at" if already else "Ignite"
		br.interact_range = 4.0
		br.setup_collider(Vector3(1.8, 2.4, 1.8), Vector3(0, 1.1, 0))
		add_child(br)
		var beacon := Sculpt.build_fire_beacon(stone_m, iron, already, 1.24, Color(1.0, 0.42, 0.06), 18.0)
		br.add_child(beacon)
		if already:
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})
		br.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get(fk, false)):
				state.narrate("Forge-flame roars inside the %s." % bname, "Narrator", 3.5)
				return
			state.flags[fk] = true
			state.forge_braziers_lit += 1
			Sculpt.set_fire_beacon_lit(beacon, true)
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})
			si.action_verb = "Warm Hands at"
			state.play_sfx("brazier_ignite", 0.94)
			state.heal(18.0)
			state.save_progress()
			state.refresh_objective()
			state.narrate("WHOOSH! %s roars alive—pushing back the volcanic haze (%d/3 lit)!" % [bname, int(state.forge_braziers_lit)], "Narrator", 5.5)
		)


# ============================================================================
# 10. OBSIDIAN VAULT GATE, BOSS IGNIS-VEX & GLACIER GATE TO CHAPTER IV!
# ============================================================================
func _build_sanctum_vault_and_ignis() -> void:
	var arena := Vector3(0.0, 0.16, -64.0)
	var obs := Tex.make_material("obsidian_brick", Color(0.76, 0.72, 0.74), 0.86)
	var gold_m := Sculpt._flat_mat(Color(1.0, 0.74, 0.24), 0.26, 0.85, Color(1.0, 0.45, 0.10), 0.8)

	var vault_open: bool = bool(state.flags.get("forge_vault_open", false))
	_vault_gate_inter = _new_inter()
	_vault_gate_inter.position = Vector3(0.0, 0.16, -34.0)
	_vault_gate_inter.display_name = "Obsidian Sanctum Vault Gate"
	_vault_gate_inter.action_verb = "Unlock"
	_vault_gate_inter.interact_range = 4.6
	_vault_gate_inter.is_active = not vault_open
	_vault_gate_inter.setup_collider(Vector3(7.0, 5.4, 2.0), Vector3(0, 2.6, 0))
	add_child(_vault_gate_inter)

	_vault_door_vis = Node3D.new()
	_vault_door_vis.visible = not vault_open
	_vault_gate_inter.add_child(_vault_door_vis)
	_vault_door_vis.add_child(_make_box_mesh(Vector3(6.8, 5.2, 0.65), Vector3(0, 2.6, 0), obs))
	_vault_door_vis.add_child(_make_box_mesh(Vector3(1.2, 1.6, 0.82), Vector3(0, 2.4, 0), gold_m))

	_vault_door_body = _make_invisible_wall(Vector3(14.0, 5.8, 1.5), Vector3(0, 2.8, -34.0))
	if vault_open:
		_vault_door_body.collision_layer = 0
	add_child(_vault_door_body)

	_vault_gate_inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not state.has_item("ember_key"):
			state.narrate("A molten keyhole seals the Obsidian Sanctum Gate. Forge the Runed Ember Key at the Great Sun-Anvil.", "Narrator", 6.0)
			return
		state.remove_item("ember_key")
		state.flags["forge_vault_open"] = true
		_vault_door_vis.visible = false
		_vault_door_body.collision_layer = 0
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("bridge_lower", 0.96)
		state.play_sfx("portal_open", 0.78)
		state.shake_camera(0.42)
		state.save_progress()
		state.refresh_objective()
		state.notify_causality("OBSIDIAN SANCTUM UNSEALED!", "Ignis-Vex awaits beyond the northern gate!")
		state.narrate("The Obsidian Sanctum Gate grinds open—IGNIS-VEX awaits ahead!", "Narrator", 6.5)
	)

	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.3
		var px := cos(a) * 12.2
		var pz := sin(a) * 12.2
		if absf(px) < 4.2 and pz > 5.0:
			continue
		add_child(_make_static_box(Vector3(1.3, 6.4 + (i % 2) * 1.4, 1.3), arena + Vector3(px, 3.2, pz), obs))

	var ch4_gate := _new_inter()
	ch4_gate.position = arena + Vector3(0.0, 0.0, -11.4)
	ch4_gate.display_name = "Glacier Gate (to Ch. IV: Frozen Spire)"
	ch4_gate.action_verb = "Ascend to Ch. IV via"
	ch4_gate.interact_range = 4.8
	ch4_gate.setup_collider(Vector3(5.8, 5.8, 2.4), Vector3(0, 2.9, 0))
	add_child(ch4_gate)
	var ice_st := Tex.make_material("glacier_ice", Color(0.84, 0.94, 1.0), 0.35, 0.15)
	ch4_gate.add_child(_make_static_box(Vector3(1.2, 5.8, 1.2), Vector3(-2.6, 2.9, 0), ice_st))
	ch4_gate.add_child(_make_static_box(Vector3(1.2, 5.8, 1.2), Vector3(2.6, 2.9, 0), ice_st))
	ch4_gate.add_child(_make_static_box(Vector3(6.8, 1.2, 1.4), Vector3(0, 5.9, 0), ice_st))
	var ch4_pm := MeshInstance3D.new()
	var ch4_pq := QuadMesh.new()
	ch4_pq.size = Vector2(4.2, 5.2)
	ch4_pm.mesh = ch4_pq
	ch4_pm.position = Vector3(0, 2.9, 0)
	var ch4_mat := Shaders.make_portal_material()
	ch4_mat.set_shader_parameter("color_outer", Color(0.18, 0.56, 0.96))
	ch4_mat.set_shader_parameter("color_inner", Color(0.76, 0.96, 1.0))
	ch4_pm.material_override = ch4_mat
	var gate4_open: bool = bool(state.flags.get("ember_shard_claimed", false))
	ch4_pm.visible = gate4_open
	ch4_gate.add_child(ch4_pm)
	var ch4_lt := OmniLight3D.new()
	ch4_lt.light_color = Color(0.45, 0.88, 1.0)
	ch4_lt.light_energy = 2.8 if gate4_open else 0.0
	ch4_lt.omni_range = 15.0
	ch4_lt.position = Vector3(0, 2.9, 1.4)
	ch4_gate.add_child(ch4_lt)
	ch4_gate.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("ember_shard_claimed", false)):
			state.narrate("The Glacier Gate lies dormant—claim the Ember-Shard of Eternity to awaken it.", "Narrator", 5.5)
			return
		state.request_chapter_travel(4, true)
	)

	var shard_inter := _new_inter()
	shard_inter.position = arena + Vector3(0.0, 0.0, -7.0)
	shard_inter.display_name = "Ember-Shard of Eternity"
	shard_inter.action_verb = "Claim"
	shard_inter.interact_range = 4.2
	shard_inter.setup_collider(Vector3(2.2, 2.8, 2.2), Vector3(0, 1.3, 0))
	add_child(shard_inter)
	shard_inter.add_child(Sculpt._cyl(0.9, 1.15, 1.25, Vector3(0, 0.62, 0), obs, 10))
	var es_mesh := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.56, 1.04, 0.28)
	es_mesh.mesh = pm
	es_mesh.position = Vector3(0, 2.05, 0)
	es_mesh.material_override = Sculpt._flat_mat(Color(1.0, 0.64, 0.20), 0.10, 0.25, Color(1.0, 0.44, 0.10), 3.6)
	es_mesh.visible = not gate4_open
	shard_inter.is_active = not gate4_open
	shard_inter.add_child(es_mesh)
	_floating_props.append({"node": es_mesh, "base_y": 2.05, "phase": 0.0, "spin": 2.1})
	var el := OmniLight3D.new()
	el.light_color = Color(1.0, 0.54, 0.16)
	el.light_energy = 2.6
	el.omni_range = 13.0
	el.position = Vector3(0, 2.1, 0)
	shard_inter.add_child(el)

	shard_inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("ignis_defeated", false)):
			state.narrate("Molten fire wards the Ember-Shard while Ignis-Vex stands!", "Narrator", 5.0)
			return
		state.flags["ember_shard_claimed"] = true
		if not state.has_item("ember_shard"):
			state.add_item("ember_shard")
		es_mesh.visible = false
		si.is_active = false
		si.set_targeted(false)
		ch4_pm.visible = true
		ch4_lt.light_energy = 2.8
		state.play_sfx("portal_open", 0.98)
		state.shake_camera(0.48)
		state.rumble(0.58, 0.88, 0.50)
		state.save_progress()
		state.refresh_objective()
		state.notify_causality("GLACIER GATE AWAKENED!", "Passage to Chapter IV: The Frozen Spire is open!")
		state.narrate("EMBER-SHARD CLAIMED (3/4 MASK PIECES)! Crisp mountain wind rushes through the Glacier Gate—and the Shard's volcanic heat could even burn through cursed briars back in the Marshes!", "Narrator", 8.5, ch4_gate.global_position + Vector3(0, 2.6, 0))
	)

	if not bool(state.flags.get("ignis_defeated", false)):
		var boss: CharacterBody3D = SprigganScr.new()
		boss.set("state", state)
		boss.position = arena + Vector3(0.0, 0.1, -1.2)
		boss.set("display_name", "Ignis-Vex, the Molten Warden")
		boss.set("enemy_theme", "forge")
		boss.set("max_hp", 225.0)
		boss.set("attack_damage", 28.0)
		boss.set("move_speed", 4.2)
		boss.set("aggro_radius", 17.0)
		boss.set("leash_radius", 26.0)
		boss.set("is_elder", true)
		boss.defeated.connect(func(_p: Vector3) -> void:
			state.flags["ignis_defeated"] = true
			state.save_progress()
			state.refresh_objective()
			state.narrate("IGNIS-VEX SHATTERS INTO COOLING OBSIDIAN! Claim the EMBER-SHARD OF ETERNITY!", "Narrator", 7.5, arena + Vector3(0, 2.2, -7.0))
		)
		add_child(boss)


# ============================================================================
# 11. SMASHABLE CRATES, LUMINA & ZONE BANNERS
# ============================================================================
func _build_forge_crates() -> void:
	var cmat := Tex.make_material("dark_wood", Color(0.68, 0.52, 0.42), 0.86)
	var iron := Tex.make_material("rune_stone", Color(0.32, 0.28, 0.28), 0.45, 0.78)
	for s in [
		[Vector3(-8.2, 0.18, 54.0), "gold"],
		[Vector3(8.2, 0.18, 48.0), "tonic"],
		[Vector3(-32.0, 0.18, 4.0), "gold"],
		[Vector3(34.0, 0.18, 4.0), "tonic"],
		[Vector3(-7.0, 0.18, -54.0), "gold"],
		[Vector3(7.0, 0.18, -54.0), "tonic"],
	]:
		var c := _ForgeCrate.new()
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
		vis.add_child(_make_box_mesh(Vector3(0.94, 0.10, 0.94), Vector3(0, 0.84, 0), iron))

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
		pm.material = cmat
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
		_wisp_guide_target = DungeonsScr.get_dungeon_guide_target(state, 3)
		_wisp_guide_timer = 5.5
		state.play_sfx("wisp_chime", 0.65, 0.06)
		return
	if not bool(state.flags.get("sluice_solved", false)):
		_wisp_guide_target = Vector3(0.0, 2.0, 36.0)
	elif not bool(state.flags.get("star_ore_taken", false)):
		_wisp_guide_target = Vector3(-42.0, 2.0, 8.0)
	elif not bool(state.flags.get("coal_taken", false)):
		_wisp_guide_target = Vector3(45.5, 1.8, 8.0)
	elif not bool(state.flags.get("solaris_forged", false)):
		_wisp_guide_target = Vector3(0.0, 2.0, 4.0)
	elif not bool(state.flags.get("forge_vault_open", false)):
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


func _check_forge_zones() -> void:
	if state == null or state.in_title_screen:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var p := player.global_position
	if Vector2(p.x + 42.0, p.z - 8.0).length() < 13.0:
		state.enter_zone("forge_vein", "PYROCLAST'S CRYSTAL VEIN", "Nest of the Winged Magma Wyrm")
	elif Vector2(p.x - 42.0, p.z - 8.0).length() < 11.5:
		state.enter_zone("forge_smelter", "EASTERN SMELTER ALCOVE", "Roaring Coal Furnaces of Khaz-Durn")
	elif Vector2(p.x - 42.0, p.z - 44.0).length() < 11.0:
		state.enter_zone("forge_glass", "SUPERHEATED MAGMA-GLASS VAULT", "Sealed Beneath a Frost-Lantern Glyph")
	elif Vector2(p.x + 40.0, p.z + 28.0).length() < 12.0:
		state.enter_zone("forge_echoes", "HALL OF FOUR ELEMENTS", "Rising Sculpted Relief Chamber")
	elif Vector2(p.x, p.z + 64.0).length() < 14.5:
		state.enter_zone("forge_sanctum", "THE MOLTEN SANCTUM", "Lair of Ignis-Vex, the Molten Warden")
	# Era-accented Spoken Proximity Greeting from Master Forgemaster Borin!
	if state.is_victory_party():
		state.try_proximity_greeting("borin_party", Vector3(4.5, 0.16, 62.0), p, 11.5, "Forgemaster Borin", "Raise your tankards, lads! The Ember Forges sing with feast and firelight! Khaz-Durn will tell tales of Rowan for a thousand years!", "borin_party_greet")
	else:
		state.try_proximity_greeting("borin_ch3", Vector3(4.5, 0.16, 62.0), p, 10.5, "Forgemaster Borin", "Ho there, surface-walker! Step out of the soot and warm thy bones by the foundry!", "borin_greet")


func _build_forge_party_festival() -> void:
	if _env != null:
		_env.ambient_light_color = Color(0.68, 0.44, 0.24)
		_env.ambient_light_energy = 1.05
		_env.fog_light_color = Color(0.76, 0.46, 0.22)
		_env.fog_depth_end = 125.0
		_env.volumetric_fog_density = 0.005
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 56.0), 12.0, 8))
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 4.0), 13.0, 8))
	var ft := Sculpt.build_feast_table()
	ft.position = Vector3(-5.0, 0.16, 58.0)
	ft.rotation_degrees.y = 32.0
	add_child(ft)
	for fd in [
		[Vector3(-3.2, 0.16, 56.0), 42.0, Color(0.78, 0.24, 0.16), "Dwarven Smith Dori", "Strike up the Anvil Polka! The forge fires are roasting feast pies tonight!", "npc_dori"],
		[Vector3(3.4, 0.16, 54.0), -46.0, Color(0.92, 0.68, 0.18), "Dwarven Piper Kili", "Even the lava-monsters turned into playful pups and honey bears!", "npc_kili"],
		[Vector3(-4.5, 0.16, 51.0), 75.0, Color(0.28, 0.62, 0.44), "Brewmaster Nori", "A mug of golden ember-cider for the Champion of Khaz-Durn!", "npc_nori"],
	]:
		var inter := _new_inter()
		inter.position = fd[0]
		inter.rotation_degrees.y = float(fd[1])
		inter.display_name = String(fd[3])
		inter.action_verb = "Toast with"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.4, 2.2, 1.4), Vector3(0, 1.0, 0))
		add_child(inter)
		var v := Sculpt.build_party_villager(fd[2], "forgemaster")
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
		[Vector3(-1.8, 0.2, 53.0), "Cinder Stalker", false, ""],
		[Vector3(2.2, 0.2, 51.0), "Ash Guard", false, ""],
		[Vector3(-40.0, 0.2, 8.0), "Pyroclast, the Magma Wyrm", true, "wyrm"],
		[Vector3(0.0, 0.2, -62.0), "Ignis-Vex, the Molten Warden", true, ""],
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
