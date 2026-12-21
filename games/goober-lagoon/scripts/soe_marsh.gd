extends Node3D
## Shard of Eternity — CHAPTER II: THE BLIGHTED MARSHES (4x Expanded!)
## Dense ~26.5m emerald bog fog, vast sunken boardwalks, realistic GPU Fire Beacons,
## Ferryman Corvus (spoiler-free), Mystical Beast: Hydra-Maw the Bog Leviathan,
## Moon-Mirror Pool with etched floor channels & reception lenses, Flooded Crypt,
## Cross-Realm Backtrack Briar Crypt (requires Ch. III Ember-Shard), and
## Boss: Morgrim, the Dredge King guarding the Tide-Shard & Deep-Gate to Ch. III!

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
var _wisps_env: Array[Dictionary] = []
var _corvus_eyelids: Array = []
var _corvus_blink: float = 3.0
var _corvus_talks: int = 0
var _mirror_angles: Array[int] = [1, 2, 1]
var _mirror_nodes: Array[Node3D] = []
var _mirror_lenses: Array[MeshInstance3D] = []
var _prism_crystal: Node3D
var _tide_shard_inter: Node3D
var _wisp_root: Node3D
var _wisp_wing_l: Node3D
var _wisp_wing_r: Node3D
var _wisp_guide_timer: float = 0.0
var _wisp_guide_target: Vector3 = Vector3.ZERO
var _zone_timer: float = 0.0
var _party_dancers: Array[Node3D] = []


class _MarshCrate extends Node3D:
	var state_ref: Node = null
	var broken: bool = false
	var reward_kind: String = "gold"
	var display_name: String = "Waterlogged Crate"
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
			state_ref.play_sfx("crate_break", 0.90, 0.10)
			if reward_kind == "tonic":
				state_ref.add_item("hearth_tonic")
				state_ref.narrate("Splinters fly from the driftwood crate—inside gleams a Vial of Hearth Tonic!", "Narrator", 5.0, global_position + Vector3(0, 1.5, 0))
			else:
				state_ref.add_coins(3)
				state_ref.narrate("Soggy planks burst apart—3 tarnished Marsh Crowns clatter on the boards!", "Narrator", 4.5, global_position + Vector3(0, 1.5, 0))


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_marsh_environment()
	_build_marsh_terrain_and_boardwalks()
	_build_cypress_forest_and_wisps()
	_build_arrival_arch_and_corvus()
	_build_hydra_bayou_and_briar_crypt()
	_build_marsh_fire_beacons()
	_build_moon_mirror_pool()
	_build_flooded_crypt()
	_build_drowned_altar_and_morgrim()
	_build_marsh_crates()
	_build_lumina_wisp()
	DungeonsScr.attach_to_realm(self, state, 2, _env)
	if state != null and state.is_victory_party():
		_build_marsh_party_festival()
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
		var brazier_bonus := float(int(state.marsh_braziers_lit)) * 4.0
		var clear_bonus := 12.0 if bool(state.flags.get("morgrim_defeated", false)) else 0.0
		var target_end := 120.0 if party_on else (26.5 + sight_bonus + lantern_bonus + brazier_bonus + clear_bonus)
		_env.fog_depth_end = lerpf(_env.fog_depth_end, target_end, clampf(delta * 2.0, 0.0, 1.0))
		var target_vden := 0.005 if party_on else (0.016 if (float(state.sun_sight_timer) > 0.0 or clear_bonus > 0.0) else maxf(0.018, 0.036 - float(int(state.marsh_braziers_lit)) * 0.004))
		_env.volumetric_fog_density = lerpf(_env.volumetric_fog_density, target_vden, clampf(delta * 2.0, 0.0, 1.0))
	for di in _party_dancers.size():
		var dn := _party_dancers[di]
		if is_instance_valid(dn):
			dn.position.y = absf(sin(t * 5.2 + float(di) * 1.15)) * 0.16
			dn.rotation.z = sin(t * 2.6 + float(di)) * 0.06
	if _sky_mat != null and state != null and bool(state.flags.get("morgrim_defeated", false)):
		_sky_mat.set_shader_parameter("dawn_progress", 0.85)

	_corvus_blink -= delta
	var cb := _corvus_blink <= 0.13
	if _corvus_blink <= 0.0:
		_corvus_blink = randf_range(3.0, 5.4)
	for lid in _corvus_eyelids:
		if is_instance_valid(lid):
			(lid as Node3D).scale.y = 1.45 if cb else 0.05
			(lid as Node3D).position.y = 0.028 if cb else 0.036

	for entry in _flicker_lights:
		var lt: OmniLight3D = entry["light"]
		if is_instance_valid(lt):
			lt.light_energy = float(entry["base"]) + sin(t * 6.8 + float(entry["phase"])) * 0.28
	for fp in _floating_props:
		var nd: Node3D = fp["node"]
		if is_instance_valid(nd) and nd.visible:
			nd.position.y = float(fp["base_y"]) + sin(t * 2.4 + float(fp["phase"])) * 0.14
			nd.rotate_y(delta * float(fp["spin"]))
	for wp in _wisps_env:
		var wn: Node3D = wp["node"]
		if is_instance_valid(wn):
			var base: Vector3 = wp["base"]
			var ph: float = float(wp["phase"])
			wn.position = base + Vector3(sin(t * 0.9 + ph) * 1.4, sin(t * 1.7 + ph) * 0.45, cos(t * 0.8 + ph) * 1.4)

	_update_lumina_wisp(delta, t)
	_zone_timer += delta
	if _zone_timer >= 0.35:
		_zone_timer = 0.0
		_check_marsh_zones()


# ============================================================================
# 1. DENSE ~26.5M EMERALD BOG FOG & ATMOSPHERE
# ============================================================================
func _build_marsh_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = Shaders.make_twilight_sky_material()
	_sky_mat.set_shader_parameter("horizon_color", Color(0.10, 0.20, 0.22))
	_sky_mat.set_shader_parameter("mid_sky_color", Color(0.06, 0.12, 0.18))
	_sky_mat.set_shader_parameter("halo_violet", Color(0.24, 0.86, 0.72))
	sky.sky_material = _sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.16, 0.26, 0.28)
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 4.8

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.07, 0.15, 0.17)
	env.fog_light_energy = 0.92
	env.fog_depth_begin = 6.5
	env.fog_depth_end = 26.5
	env.fog_depth_curve = 1.18
	env.fog_sky_affect = 0.72

	env.glow_enabled = true
	env.glow_intensity = 0.44
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.28
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.48
	env.ssao_detail = 0.65

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.036
	env.volumetric_fog_albedo = Color(0.12, 0.26, 0.26)
	env.volumetric_fog_emission = Color(0.015, 0.038, 0.036)
	env.volumetric_fog_anisotropy = 0.66
	env.volumetric_fog_length = 42.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.56, 0.86, 0.84)
	moon.light_energy = 0.92
	moon.shadow_enabled = true
	moon.shadow_opacity = 0.68
	moon.shadow_blur = 1.6
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.5
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.rotation_degrees = Vector3(-42.0, -28.0, 0.0)
	add_child(moon)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.32, 0.88, 0.78)
	rim.light_energy = 0.34
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-20.0, 145.0, 0.0)
	add_child(rim)


# ============================================================================
# 2. 4X EXPANDED BOG WATER, ISLANDS & TIMBER BOARDWALKS (220x220m!)
# ============================================================================
func _build_marsh_terrain_and_boardwalks() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(220.0, 2.0, 220.0)
	col.shape = bs
	col.position = Vector3(0.0, -1.0, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)

	var mud_mat := Tex.make_material("valley_grass", Color(0.14, 0.22, 0.18), 0.92, 0.0, Vector3(44, 44, 1))
	add_child(_make_flat_decal(Vector3(220.0, 0.2, 220.0), Vector3(0.0, -0.18, 0.0), mud_mat))

	var water := MeshInstance3D.new()
	var wq := PlaneMesh.new()
	wq.size = Vector2(214.0, 214.0)
	wq.subdivide_width = 32
	wq.subdivide_depth = 32
	water.mesh = wq
	water.position = Vector3(0.0, -0.02, 0.0)
	water.material_override = Shaders.make_water_material(Color(0.03, 0.12, 0.11), Color(0.09, 0.28, 0.24))
	add_child(water)

	var board_mat := Tex.make_material("bog_wood", Color(0.85, 0.86, 0.82), 0.86, 0.0, Vector3(2.2, 24.0, 1.0))
	var board_ew := Tex.make_material("bog_wood", Color(0.85, 0.86, 0.82), 0.86, 0.0, Vector3(14.0, 2.2, 1.0))
	var stone_mat := Tex.make_material("marsh_stone", Color(0.86, 0.90, 0.88), 0.84, 0.0, Vector3(0.32, 0.32, 0.32), true, 0.84)

	# Main North-South Timber Boardwalk Spine (z = -68..74)
	add_child(_make_flat_decal(Vector3(4.8, 0.16, 144.0), Vector3(0.0, 0.08, 3.0), board_mat))
	# Southern East-West Bayou Boardwalks (Hydra-Maw SW & Briar Crypt SE!)
	add_child(_make_flat_decal(Vector3(68.0, 0.16, 4.0), Vector3(4.0, 0.08, 42.0), board_ew))
	# Central West Boardwalk (Moon-Mirror Pool) & East Boardwalk (Flooded Crypt)
	add_child(_make_flat_decal(Vector3(40.0, 0.16, 4.2), Vector3(-18.0, 0.08, 8.0), board_ew))
	add_child(_make_flat_decal(Vector3(42.0, 0.16, 4.2), Vector3(19.0, 0.08, -8.0), board_ew))

	for isl in [
		[Vector3(0.0, 0.08, 67.0), 9.4],      # Arrival Landing & Corvus
		[Vector3(-28.0, 0.08, 42.0), 11.0],   # SW Bayou (Mystical Beast: Hydra-Maw!)
		[Vector3(36.0, 0.08, 42.0), 9.2],     # SE Backtrack Briar Crypt!
		[Vector3(0.0, 0.08, 8.0), 7.2],       # Central Crossroads
		[Vector3(-36.0, 0.08, 8.0), 13.0],    # West Moon-Mirror Pool Island
		[Vector3(38.0, 0.08, -8.0), 10.5],    # East Flooded Crypt Island
		[Vector3(0.0, 0.10, -64.0), 13.5],    # North Drowned Altar Boss Arena!
	]:
		var md := Assets.instantiate("arena_dais", null, {"PrimaryStone": stone_mat})
		if md != null:
			md.position = Vector3((isl[0] as Vector3).x, 0.0, (isl[0] as Vector3).z)
			var r: float = float(isl[1])
			md.scale = Vector3(r, 1.0, r)
			add_child(md)
		else:
			add_child(Sculpt._cyl(float(isl[1]), float(isl[1]) + 0.9, 0.24, isl[0], stone_mat, 20))

	# Guiding bog lanterns along all 4x boardwalks!
	for lp in [
		Vector3(-2.8, 0, 56.0), Vector3(2.8, 0, 46.0), Vector3(-2.8, 0, 32.0),
		Vector3(2.8, 0, 18.0), Vector3(-2.8, 0, -4.0), Vector3(2.8, 0, -24.0),
		Vector3(-2.8, 0, -42.0), Vector3(2.8, 0, -52.0),
		Vector3(-14.0, 0, 44.5), Vector3(16.0, 0, 39.5),
		Vector3(-14.0, 0, 10.5), Vector3(-24.0, 0, 5.5),
		Vector3(16.0, 0, -5.5), Vector3(26.0, 0, -10.5),
	]:
		_build_bog_lantern(lp)


func _build_bog_lantern(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var lant := Assets.instantiate("gothic_lantern", null, {
		"LanternGlass": {"albedo": Color(0.42, 1.0, 0.80), "emit": Color(0.24, 0.94, 0.72), "emit_pow": 1.55}
	})
	if lant != null:
		root.add_child(lant)
	else:
		var wood := Tex.make_material("bog_wood", Color(0.55, 0.50, 0.44), 0.90)
		root.add_child(Sculpt._cyl(0.08, 0.11, 2.6, Vector3(0, 1.3, 0), wood, 8))
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.35, 0.96, 0.76)
	lt.light_energy = 1.55
	lt.omni_range = 11.0
	lt.position = Vector3(0, 2.45, -0.62)
	root.add_child(lt)
	_flicker_lights.append({"light": lt, "base": 1.55, "phase": randf() * TAU})


# ============================================================================
# 3. EXPANSIVE CYPRESS SWAMP, LILY PADS & WILL-O'-WISPS
# ============================================================================
func _build_cypress_forest_and_wisps() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7742
	var bark := Tex.make_material("bark", Color(0.32, 0.38, 0.34), 0.95)
	var canopy := Shaders.make_foliage_material(Color(0.08, 0.24, 0.20), 0.14)
	var pad_mat := Sculpt._flat_mat(Color(0.14, 0.36, 0.22), 0.75)
	var lotus_mat := Sculpt._flat_mat(Color(0.45, 0.96, 0.84), 0.2, 0.0, Color(0.32, 0.94, 0.80), 2.4)
	lotus_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in range(110):
		var tx := rng.randf_range(-82.0, 82.0)
		var tz := rng.randf_range(-80.0, 78.0)
		if absf(tx) < 6.5:
			continue
		if Vector2(tx + 36.0, tz - 8.0).length() < 15.0 or Vector2(tx - 38.0, tz + 8.0).length() < 13.0:
			continue
		if Vector2(tx + 28.0, tz - 42.0).length() < 13.5 or Vector2(tx - 36.0, tz - 42.0).length() < 12.0:
			continue
		if Vector2(tx, tz + 64.0).length() < 16.0 or Vector2(tx, tz - 67.0).length() < 12.0:
			continue
		if absf(tz - 42.0) < 5.0 and tx > -32.0 and tx < 40.0:
			continue
		if absf(tz - 8.0) < 5.0 and tx < 2.0 and tx > -40.0:
			continue
		if absf(tz + 8.0) < 5.0 and tx > -2.0 and tx < 42.0:
			continue
		var root := Node3D.new()
		root.position = Vector3(tx, 0.0, tz)
		root.scale = Vector3.ONE * rng.randf_range(0.95, 1.55)
		root.rotation.y = rng.randf_range(0.0, TAU)
		add_child(root)
		var bog_tree := Assets.instantiate("tree_oak", null, {
			"Bark": Color(0.20, 0.25, 0.22),
			"FoliageMain": Color(0.07, 0.22, 0.19),
			"FoliageBright": Color(0.11, 0.29, 0.23),
		})
		if bog_tree != null:
			root.add_child(bog_tree)
		else:
			root.add_child(Sculpt._cyl(0.28, 0.75, 4.8, Vector3(0, 2.4, 0), bark, 9))
			root.add_child(Sculpt._sphere(2.2, Vector3(0.0, 5.4, 0.0), canopy, Vector3(1.3, 0.75, 1.3), 14, 10))

	for i in range(62):
		var lx := rng.randf_range(-70.0, 70.0)
		var lz := rng.randf_range(-70.0, 70.0)
		if absf(lx) < 4.5:
			continue
		var lp_glb := Assets.instantiate("swamp_lotus" if (i % 3 != 0) else "swamp_reeds", null, {}, false)
		if lp_glb != null:
			lp_glb.position = Vector3(lx, 0.01, lz)
			lp_glb.rotation.y = rng.randf_range(0.0, TAU)
			lp_glb.scale = Vector3.ONE * rng.randf_range(0.85, 1.45)
			add_child(lp_glb)
		else:
			add_child(Sculpt._cyl(0.58, 0.58, 0.04, Vector3(lx, 0.02, lz), pad_mat, 10))
			if i % 3 == 0:
				add_child(Sculpt._sphere(0.12, Vector3(lx, 0.14, lz), lotus_mat, Vector3(1.0, 0.7, 1.0), 10, 8))

	for i in range(22):
		var wpos := Vector3(rng.randf_range(-62.0, 62.0), rng.randf_range(1.4, 2.8), rng.randf_range(-62.0, 62.0))
		var wn := Node3D.new()
		wn.position = wpos
		add_child(wn)
		wn.add_child(Sculpt._sphere(0.14, Vector3.ZERO, lotus_mat, Vector3.ONE, 10, 8))
		var wl := OmniLight3D.new()
		wl.light_color = Color(0.32, 0.96, 0.82)
		wl.light_energy = 1.0
		wl.omni_range = 7.0
		wn.add_child(wl)
		_wisps_env.append({"node": wn, "base": wpos, "phase": rng.randf_range(0.0, TAU)})


# ============================================================================
# 4. ARRIVAL RETURN ARCH & FERRYMAN CORVUS (Spoiler-Free Lore!)
# ============================================================================
func _build_arrival_arch_and_corvus() -> void:
	var st := Tex.make_material("marsh_stone", Color(0.68, 0.74, 0.78), 0.88)
	var arch := _new_inter()
	arch.position = Vector3(-6.2, 0.0, 67.6)
	arch.rotation_degrees.y = 62.0
	arch.display_name = "Sunstone Return Arch (to Solmere)"
	arch.action_verb = "Return to Ch. I via"
	arch.interact_range = 4.8
	arch.setup_collider(Vector3(6.2, 6.0, 2.4), Vector3(0, 3.0, 0))
	add_child(arch)
	var m_ret := Assets.instantiate("realm_gate_arch", null, {"PrimaryStone": st})
	if m_ret != null:
		m_ret.scale = Vector3(1.05, 1.02, 1.0)
		arch.add_child(m_ret)
	else:
		arch.add_child(_make_static_box(Vector3(1.3, 6.4, 1.3), Vector3(-2.9, 3.2, 0), st))
		arch.add_child(_make_static_box(Vector3(1.3, 6.4, 1.3), Vector3(2.9, 3.2, 0), st))
		arch.add_child(_make_static_box(Vector3(7.8, 1.4, 1.5), Vector3(0, 6.6, 0), st))
	var pmesh := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(4.8, 5.8)
	pmesh.mesh = pq
	pmesh.position = Vector3(0, 3.2, 0)
	pmesh.material_override = Shaders.make_portal_material()
	arch.add_child(pmesh)
	arch.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.request_chapter_travel(1, false)
	)

	var corvus := _new_inter()
	corvus.position = Vector3(4.5, 0.14, 62.0)
	corvus.rotation_degrees.y = 146.0
	corvus.display_name = "Ferryman Corvus"
	corvus.action_verb = "Speak with"
	corvus.interact_range = 4.0
	corvus.lore_key = "corvus"
	corvus.setup_collider(Vector3(1.6, 2.4, 1.6), Vector3(0, 1.1, 0))
	add_child(corvus)
	var cloak := Tex.make_material("cloth_weave", Color(0.14, 0.24, 0.26), 0.88)
	var vis := Sculpt.build_npc_sculpture(cloak, "ferryman", false, false)
	if vis.has_meta("head"):
		var ch: Node3D = vis.get_meta("head")
		if ch != null and ch.has_meta("eyelids"):
			_corvus_eyelids = ch.get_meta("eyelids")
	corvus.add_child(vis)

	corvus.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags["corvus_met"] = true
		_corvus_talks += 1
		state.restore_all()
		state.play_sfx("fountain", 0.65)
		var is_won: bool = bool(state.flags.get("morgrim_defeated", false))
		var intro_txt := "By the drowned stars, ye felled the Dredge King! Step through the Deep-Gate beyond his altar—the fires of Khaz-Durn await below!" if is_won else "A living soul out here in the mire! Mind thy footing, lad. Something ancient thrashes in the southern bayou, silver lights flicker out west, and Morgrim broods upon his drowned throne to the north."
		var intro_v := "corvus_victory" if is_won else "corvus_intro"
		var opts := [
			{"label": "What haunts these Blighted Marshes?", "reply": "This was once the King's silver orchard, afore the Tide-Shard sank into the peat. Now Morgrim the Dredge King claims every drowned soul that strays off the boardwalks.", "voice": "corvus_opt_lore"},
			{"label": "Tell me of the Beast in the Bayou.", "reply": "Hydra-Maw! A twin-headed bog leviathan coiled down in the southwestern weeds. She swallowed the Bog-Witch's silver key—parry her snapping lunge and pry it back if ye dare.", "voice": "corvus_opt_beast"},
			{"label": "What of the Mirrors and the Briar Crypt?", "reply": "Out west, the Moon-Mirrors still drink the silver mist—follow the channels etched into the stone floor. And those cursed black briars to the southeast? No marsh flame can touch them; ye'll need volcanic fire from a deeper realm.", "voice": "corvus_opt_secrets"},
			{"label": "I am lost — give me a clear clue. [Hint]", "kind": "hint"},
			{"label": "Farewell, Ferryman.", "kind": "bye", "reply": "Keep thy shield high and thy lantern dry, lad.", "voice": "corvus_bye"},
		]
		state.open_npc_dialogue("Ferryman Corvus", intro_txt, intro_v, opts, Vector3(4.5, 2.0, 62.0))
	)


# ============================================================================
# 5. MYSTICAL BEAST: HYDRA-MAW (SW Bayou) & BACKTRACK BRIAR CRYPT (SE Bayou)
# ============================================================================
func _build_hydra_bayou_and_briar_crypt() -> void:
	# MYSTICAL BEAST: HYDRA-MAW, THE BOG LEVIATHAN (drops Bog-Witch's Silver Key for Flooded Crypt!)
	var hpos := Vector3(-28.0, 0.16, 42.0)
	var st := Tex.make_material("marsh_stone", Color(0.62, 0.68, 0.66), 0.88)
	# Carved silver arrow mosaic pointing north toward the Moon-Mirror Pool!
	var arrow_m := Sculpt._flat_mat(Color(0.32, 0.96, 0.88), 0.2, 0.3, Color(0.24, 0.90, 0.82), 1.8)
	add_child(_make_flat_decal(Vector3(0.45, 0.18, 4.2), hpos + Vector3(0, 0.08, -6.5), arrow_m))

	if not bool(state.flags.get("hydra_defeated", false)):
		var hydra: CharacterBody3D = SprigganScr.new()
		hydra.set("state", state)
		hydra.position = hpos + Vector3(0, 0.2, 0)
		hydra.set("display_name", "Hydra-Maw, the Bog Leviathan")
		hydra.set("is_mystical_beast", true)
		hydra.set("creature_form", "hydra")
		hydra.set("enemy_theme", "marsh")
		hydra.set("max_hp", 170.0)
		hydra.set("attack_damage", 24.0)
		hydra.set("move_speed", 4.1)
		hydra.set("aggro_radius", 18.0)
		hydra.set("leash_radius", 28.0)
		hydra.defeated.connect(func(_p: Vector3) -> void:
			state.flags["hydra_defeated"] = true
			if not state.has_item("bog_mirror_key"):
				state.add_item("bog_mirror_key")
			state.add_coins(5)
			state.play_sfx("unpetrify", 0.94)
			state.save_progress()
			state.narrate("HYDRA-MAW SINKS BENEATH THE BOG! From its jaws falls the BOG-WITCH'S SILVER KEY (+5 Gold)—matching the silver crest of the eastern Flooded Crypt!", "Narrator", 8.5, hpos + Vector3(0, 2.0, 0))
		)
		add_child(hydra)

	# CROSS-REALM BACKTRACK PUZZLE #3: SEALED BRIAR CRYPT (SE Bayou -> Requires Ch. III Ember-Shard!)
	var bpos := Vector3(36.0, 0.16, 42.0)
	var crypt := _new_inter()
	crypt.position = bpos
	crypt.display_name = "Briar-Sealed Marsh Crypt"
	crypt.action_verb = "Examine"
	crypt.interact_range = 4.4
	crypt.setup_collider(Vector3(3.6, 3.6, 2.6), Vector3(0, 1.8, 0))
	add_child(crypt)
	crypt.add_child(_make_static_box(Vector3(3.6, 3.4, 1.4), Vector3(0, 1.7, -0.5), st))
	var briar_m := Tex.make_material("bark", Color(0.14, 0.24, 0.12), 0.95)
	var briars := _make_box_mesh(Vector3(3.2, 2.8, 0.55), Vector3(0, 1.4, 0.45), briar_m)
	var opened: bool = bool(state.flags.get("ember_vial_found", false))
	briars.visible = not opened
	crypt.add_child(briars)
	# Glowing Volcanic Ember Glyph embossed on the stone lintel (pure visual clue!)
	var eg_m := Sculpt._flat_mat(Color(1.0, 0.48, 0.14), 0.15, 0.2, Color(1.0, 0.40, 0.10), 2.8)
	crypt.add_child(_make_box_mesh(Vector3(0.85, 0.85, 0.25), Vector3(0, 3.05, 0.35), eg_m))
	crypt.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if bool(state.flags.get("ember_vial_found", false)):
			state.narrate("Charred briar ashes drift across the open Marsh Reliquary.", "Narrator", 4.0)
			return
		if bool(state.flags.get("ember_shard_claimed", false)) or state.has_item("ember_shard"):
			state.grant_ember_vial()
			state.record_puzzle_solved("backtrack_marsh_briars")
			state.add_coins(15)
			briars.visible = false
			state.play_sfx("brazier_ignite", 0.98)
			state.play_sfx("unpetrify", 0.92)
			state.shake_camera(0.36)
			state.narrate("The Ember-Shard incinerates the cursed briars! Inside rests the EMBER-VIAL RELIQUARY (+4s Sun-Sight duration, faster Magic Regen & 15 Gold!)", "Narrator", 8.5)
		else:
			state.narrate("Wet black briars choke a stone crypt crowned by a burning-ember glyph. Ordinary fire fizzles in the bog—it requires true volcanic flame...", "Narrator", 6.5)
	)


# ============================================================================
# 6. 3 REALISTIC GPU FIRE BEACONS (Pushing back the ~26.5m Bog Fog!)
# ============================================================================
func _build_marsh_fire_beacons() -> void:
	var stone_m := Tex.make_material("marsh_stone", Color(0.66, 0.72, 0.70), 0.88)
	var iron := Tex.make_material("rune_stone", Color(0.18, 0.24, 0.26), 0.45, 0.80)
	var pts := [
		[Vector3(-4.2, 0.14, 34.0), "Southern Causeway Fire Beacon"],
		[Vector3(-22.0, 0.14, 10.6), "Mirror Crossing Fire Beacon"],
		[Vector3(22.0, 0.14, -5.2), "Flooded Crypt Fire Beacon"],
	]
	for idx in pts.size():
		var bpos: Vector3 = pts[idx][0]
		var bname: String = String(pts[idx][1])
		var fk := "marsh_brazier_%d" % idx
		var already: bool = bool(state.flags.get(fk, false))
		var br := _new_inter()
		br.position = bpos
		br.display_name = bname
		br.action_verb = "Warm Hands at" if already else "Ignite"
		br.interact_range = 4.0
		br.setup_collider(Vector3(1.8, 2.4, 1.8), Vector3(0, 1.1, 0))
		add_child(br)

		var beacon := Sculpt.build_fire_beacon(stone_m, iron, already, 1.20, Color(1.0, 0.50, 0.10), 17.0)
		br.add_child(beacon)
		if already:
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})

		br.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get(fk, false)):
				state.narrate("Roaring flames dance inside the %s, holding back the swamp fog." % bname, "Narrator", 4.0)
				return
			state.flags[fk] = true
			state.marsh_braziers_lit += 1
			Sculpt.set_fire_beacon_lit(beacon, true)
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})
			si.action_verb = "Warm Hands at"
			state.play_sfx("brazier_ignite", 0.94)
			state.heal(18.0)
			state.save_progress()
			state.refresh_objective()
			state.narrate("Fire roars over the stacked bog-logs! (%d/3 Marsh Fire Beacons lit — fog retreats!)" % int(state.marsh_braziers_lit), "Narrator", 5.5)
		)


# ============================================================================
# 7. MOON-MIRROR POOL (Pure Environmental Floor Channels & Lenses — Zero Text Spoilers!)
# ============================================================================
func _build_moon_mirror_pool() -> void:
	var center := Vector3(-36.0, 0.16, 8.0)
	var st := Tex.make_material("marsh_stone", Color(0.64, 0.72, 0.76), 0.84)
	var silver := Sculpt._flat_mat(Color(0.84, 0.96, 1.0), 0.12, 0.92, Color(0.42, 0.88, 1.0), 1.6)
	var chan_m := Sculpt._flat_mat(Color(0.28, 0.86, 0.92), 0.2, 0.3, Color(0.22, 0.74, 0.82), 1.5)

	var already_solved: bool = bool(state.flags.get("mirrors_solved", false))
	if already_solved:
		_mirror_angles.assign([0, 0, 0])
	# Central Prism Monolith with 3 physical Reception Lenses!
	var pc := _new_inter()
	pc.position = center
	pc.display_name = "Prism Monolith (Crystal of Tides)"
	pc.action_verb = "Claim"
	pc.interact_range = 4.0
	pc.is_active = bool(state.flags.get("mirrors_solved", false)) and not bool(state.flags.get("tide_crystal_taken", false))
	pc.setup_collider(Vector3(2.2, 3.0, 2.2), Vector3(0, 1.4, 0))
	add_child(pc)
	var pc_ped := Assets.instantiate("shard_pedestal", null, {
		"PrimaryStone": st,
		"AccentGlow": {"albedo": Color(0.32, 0.96, 0.88), "emit": Color(0.24, 0.90, 0.84), "emit_pow": 1.35},
	})
	if pc_ped != null:
		pc_ped.scale = Vector3(1.32, 1.32, 1.32)
		pc.add_child(pc_ped)
	else:
		pc.add_child(Sculpt._cyl(0.85, 1.15, 1.65, Vector3(0, 0.82, 0), st, 8))
	_prism_crystal = pc
	var pgem := Sculpt._sphere(0.45, Vector3(0, 2.45, 0), Sculpt._flat_mat(Color(0.32, 0.96, 0.88), 0.12, 0.3, Color(0.24, 0.94, 0.86), 3.2), Vector3(0.75, 1.45, 0.75), 6, 4)
	pgem.visible = bool(state.flags.get("mirrors_solved", false)) and not bool(state.flags.get("tide_crystal_taken", false))
	pc.add_child(pgem)
	_floating_props.append({"node": pgem, "base_y": 2.45, "phase": 0.4, "spin": 2.0})
	pc.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not state.has_item("tide_crystal"):
			state.add_item("tide_crystal")
		state.flags["tide_crystal_taken"] = true
		state.play_sfx("unpetrify", 0.94)
		si.is_active = false
		si.set_targeted(false)
		pgem.visible = false
		state.save_progress()
		state.refresh_objective()
		state.narrate("Rowan lifts the radiant CRYSTAL OF TIDES! Its silver pulse resonates far to the north—and faintly calls back toward Solmere's western woods...", "Narrator", 7.5)
	)

	var offsets := [
		Vector3(-8.0, 0.0, 4.6),
		Vector3(0.0, 0.0, -9.0),
		Vector3(8.0, 0.0, 4.6),
	]
	for i in range(3):
		var off: Vector3 = offsets[i]
		var mpos := center + off
		var base_ang := atan2(-(center.x - mpos.x), -(center.z - mpos.z))

		# Etched luminous floor channel connecting Obelisk straight to Central Prism (pure visual clue!)
		var ch_len := off.length() - 1.6
		var ch_mesh := _make_flat_decal(Vector3(0.32, 0.12, ch_len), center + off * 0.5 + Vector3(0, 0.06, 0), chan_m)
		ch_mesh.rotation.y = base_ang
		add_child(ch_mesh)

		# Reception lens on central Prism facing this obelisk (glows bright green-cyan when aligned!)
		var lmat := Sculpt._flat_mat(Color(0.24, 0.36, 0.42), 0.2, 0.3, Color(0.42, 1.0, 0.88) if already_solved else Color(0.14, 0.40, 0.46), 3.6 if already_solved else 0.6).duplicate() as StandardMaterial3D
		var lens_m := Sculpt._sphere(0.24, off.normalized() * 0.96 + Vector3(0, 1.45, 0), lmat, Vector3.ONE, 10, 8)
		pc.add_child(lens_m)
		_mirror_lenses.append(lens_m)

		var inter := _new_inter()
		inter.position = mpos
		inter.display_name = "Moon-Mirror Obelisk %d" % (i + 1)
		inter.action_verb = "Rotate"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.8, 2.8, 1.8), Vector3(0, 1.4, 0))
		add_child(inter)
		var m_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": st})
		if m_ped != null:
			m_ped.scale = Vector3(0.90, 0.95, 0.90)
			inter.add_child(m_ped)
		else:
			inter.add_child(Sculpt._cyl(0.55, 0.72, 1.2, Vector3(0, 0.6, 0), st, 8))
		var pivot := Node3D.new()
		pivot.position = Vector3(0, 1.85, 0)
		pivot.rotation.y = base_ang + float(_mirror_angles[i]) * (PI * 0.5)
		inter.add_child(pivot)
		var mm_glb := Assets.instantiate("moon_mirror", null, {"PrimaryStone": st})
		if mm_glb != null:
			pivot.add_child(mm_glb)
		else:
			pivot.add_child(_make_box_mesh(Vector3(1.2, 1.2, 0.18), Vector3.ZERO, st))
			pivot.add_child(_make_box_mesh(Vector3(0.92, 0.92, 0.24), Vector3(0, 0, -0.02), silver))

		var bmat := _make_ghost_mat(Color(0.42, 0.96, 1.0))
		bmat.albedo_color.a = 0.48
		var beam := Sculpt._cyl(0.10, 0.10, 9.2, Vector3(0, 0, -4.6), bmat, 8)
		beam.rotation_degrees.x = 90.0
		pivot.add_child(beam)
		_mirror_nodes.append(pivot)

		var m_idx := i
		var m_base := base_ang
		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get("mirrors_solved", false)):
				state.narrate("Silver light flows steadily down the etched channel into the Prism.", "Narrator", 3.5)
				return
			_mirror_angles[m_idx] = (_mirror_angles[m_idx] + 1) % 4
			_mirror_nodes[m_idx].rotation.y = m_base + float(_mirror_angles[m_idx]) * (PI * 0.5)
			state.play_sfx("mirror_turn", 0.90, 0.03)
			state.rumble(0.18, 0.28, 0.12)
			var aligned_cnt := 0
			for k in range(3):
				var lm := _mirror_lenses[k].material_override as StandardMaterial3D
				if _mirror_angles[k] == 0:
					aligned_cnt += 1
					lm.emission = Color(0.42, 1.0, 0.88)
					lm.emission_energy_multiplier = 3.6
				else:
					lm.emission = Color(0.14, 0.40, 0.46)
					lm.emission_energy_multiplier = 0.6
			if aligned_cnt >= 3:
				state.flags["mirrors_solved"] = true
				state.record_puzzle_solved("moon_mirrors")
				pgem.visible = true
				_prism_crystal.is_active = true
				state.play_sfx("wish_chime", 0.96)
				state.shake_camera(0.30)
				state.refresh_objective()
				state.notify_causality("MOON-MIRRORS CONVERGED!", "The Crystal of Tides rises from the central Prism!")
				state.narrate("ALL THREE SILVER BEAMS CONVERGE! The central Prism splits open, revealing the CRYSTAL OF TIDES!", "Narrator", 6.5)
		)


# ============================================================================
# 8. FLOODED CRYPT (Bog Wraiths + Sun-Forged Shield unlocked by Hydra-Maw's Key!)
# ============================================================================
func _build_flooded_crypt() -> void:
	var c := Vector3(38.0, 0.16, -8.0)
	var st := Tex.make_material("marsh_stone", Color(0.56, 0.62, 0.64), 0.90)
	for off in [Vector3(-5.2, 2.4, -5.2), Vector3(5.2, 2.8, -5.2), Vector3(-5.2, 2.2, 5.2), Vector3(5.2, 2.6, 5.2)]:
		add_child(_make_static_box(Vector3(1.1, 5.0, 1.1), c + off, st))

	for sp in [
		[c + Vector3(-2.8, 0.1, -1.8), "Bog Wraith", true, 74.0],
		[c + Vector3(1.8, 0.1, 2.6), "Mire Spriggan", false, 88.0],
	]:
		var foe: CharacterBody3D = SprigganScr.new()
		foe.set("state", state)
		foe.position = sp[0]
		foe.set("display_name", String(sp[1]))
		foe.set("enemy_theme", "marsh")
		foe.set("is_stalker", bool(sp[2]))
		foe.set("max_hp", float(sp[3]))
		foe.set("attack_damage", 20.0)
		foe.set("move_speed", 4.1)
		add_child(foe)

	var shrine := _new_inter()
	shrine.position = c + Vector3(3.2, 0.0, 0.0)
	shrine.display_name = "Silver-Locked Sun-Forged Shield Vault"
	shrine.action_verb = "Unlock"
	shrine.interact_range = 3.8
	shrine.setup_collider(Vector3(2.0, 2.4, 2.0), Vector3(0, 1.2, 0))
	add_child(shrine)
	var sh_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": st})
	if sh_ped != null:
		sh_ped.scale = Vector3(0.92, 0.92, 0.92)
		shrine.add_child(sh_ped)
	else:
		shrine.add_child(Sculpt._cyl(0.62, 0.80, 1.05, Vector3(0, 0.52, 0), st, 8))
	var sh_vis: Node3D = Assets.instantiate("shield_sun")
	if sh_vis != null:
		sh_vis.position = Vector3(0, 1.62, 0)
		sh_vis.scale = Vector3.ONE * 1.45
	else:
		sh_vis = _make_box_mesh(Vector3(0.14, 0.85, 0.68), Vector3(0, 1.55, 0), Sculpt._flat_mat(Color(1.0, 0.84, 0.32), 0.18, 0.88, Color(1.0, 0.72, 0.22), 2.2))
	var taken: bool = bool(state.has_sun_shield)
	sh_vis.visible = not taken
	shrine.is_active = not taken
	shrine.add_child(sh_vis)
	_floating_props.append({"node": sh_vis, "base_y": 1.55, "phase": 1.1, "spin": 1.6})

	shrine.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not state.has_item("bog_mirror_key") and not bool(state.flags.get("hydra_defeated", false)):
			state.narrate("A serpent-etched silver lock seals the shield pedestal. Something coiled in the southwestern bayou bears the matching silver crest...", "Narrator", 6.5)
			return
		state.remove_item("bog_mirror_key")
		state.grant_sun_shield()
		sh_vis.visible = false
		si.is_active = false
		si.set_targeted(false)
		state.play_sfx("unpetrify", 0.96)
		state.rumble(0.45, 0.72, 0.32)
		state.narrate("The silver lock springs open! You claim the SUN-FORGED SHIELD—widening your Sun-Parry window and cutting blocked blows!", "Narrator", 7.5)
	)


# ============================================================================
# 9. DROWNED ALTAR, BOSS MORGRIM & DEEP-GATE TO CHAPTER III!
# ============================================================================
func _build_drowned_altar_and_morgrim() -> void:
	var arena := Vector3(0.0, 0.16, -64.0)
	var st := Tex.make_material("marsh_stone", Color(0.52, 0.56, 0.64), 0.90, 0.0, Vector3(2, 2, 1))
	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.3
		var px := cos(a) * 11.4
		var pz := sin(a) * 11.4
		if absf(px) < 4.0 and pz > 5.0:
			continue
		add_child(_make_static_box(Vector3(1.25, 5.6 + (i % 2) * 1.4, 1.25), arena + Vector3(px, 2.8, pz), st))

	var ch3_gate := _new_inter()
	ch3_gate.position = arena + Vector3(0.0, 0.0, -10.8)
	ch3_gate.display_name = "Sunken Deep-Gate (to Ch. III: Ember Forges)"
	ch3_gate.action_verb = "Descend into Ch. III via"
	ch3_gate.interact_range = 4.8
	ch3_gate.setup_collider(Vector3(5.8, 5.8, 2.4), Vector3(0, 2.9, 0))
	add_child(ch3_gate)
	var obs := Tex.make_material("obsidian_brick", Color(0.75, 0.72, 0.74), 0.85)
	ch3_gate.add_child(_make_static_box(Vector3(1.2, 5.8, 1.2), Vector3(-2.6, 2.9, 0), obs))
	ch3_gate.add_child(_make_static_box(Vector3(1.2, 5.8, 1.2), Vector3(2.6, 2.9, 0), obs))
	ch3_gate.add_child(_make_static_box(Vector3(6.8, 1.2, 1.4), Vector3(0, 5.9, 0), obs))
	var ch3_pm := MeshInstance3D.new()
	var ch3_pq := QuadMesh.new()
	ch3_pq.size = Vector2(4.2, 5.2)
	ch3_pm.mesh = ch3_pq
	ch3_pm.position = Vector3(0, 2.9, 0)
	var ch3_mat := Shaders.make_portal_material()
	ch3_mat.set_shader_parameter("color_outer", Color(0.88, 0.24, 0.06))
	ch3_mat.set_shader_parameter("color_inner", Color(1.0, 0.76, 0.22))
	ch3_pm.material_override = ch3_mat
	var gate_unlocked: bool = bool(state.flags.get("tide_shard_claimed", false))
	ch3_pm.visible = gate_unlocked
	ch3_gate.add_child(ch3_pm)
	var ch3_lt := OmniLight3D.new()
	ch3_lt.light_color = Color(1.0, 0.56, 0.18)
	ch3_lt.light_energy = 2.8 if gate_unlocked else 0.0
	ch3_lt.omni_range = 15.0
	ch3_lt.position = Vector3(0, 2.9, 1.4)
	ch3_gate.add_child(ch3_lt)
	ch3_gate.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("tide_shard_claimed", false)):
			state.narrate("The Sunken Deep-Gate lies dormant—claim the Tide-Shard of Eternity to awaken the passage.", "Narrator", 5.5)
			return
		state.request_chapter_travel(3, true)
	)

	_tide_shard_inter = _new_inter()
	_tide_shard_inter.position = arena + Vector3(0.0, 0.0, -6.6)
	_tide_shard_inter.display_name = "Tide-Shard of Eternity"
	_tide_shard_inter.action_verb = "Claim"
	_tide_shard_inter.interact_range = 4.2
	_tide_shard_inter.setup_collider(Vector3(2.2, 2.8, 2.2), Vector3(0, 1.3, 0))
	add_child(_tide_shard_inter)
	_tide_shard_inter.add_child(Sculpt._cyl(0.9, 1.15, 1.25, Vector3(0, 0.62, 0), st, 10))
	var ts_mesh := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.55, 1.02, 0.28)
	ts_mesh.mesh = pm
	ts_mesh.position = Vector3(0, 2.05, 0)
	ts_mesh.material_override = Sculpt._flat_mat(Color(0.45, 0.96, 1.0), 0.12, 0.25, Color(0.28, 0.92, 1.0), 3.4)
	ts_mesh.visible = not gate_unlocked
	_tide_shard_inter.is_active = not gate_unlocked
	_tide_shard_inter.add_child(ts_mesh)
	_floating_props.append({"node": ts_mesh, "base_y": 2.05, "phase": 0.0, "spin": 2.0})
	var tl := OmniLight3D.new()
	tl.light_color = Color(0.38, 0.96, 1.0)
	tl.light_energy = 2.6
	tl.omni_range = 13.0
	tl.position = Vector3(0, 2.1, 0)
	_tide_shard_inter.add_child(tl)

	_tide_shard_inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("morgrim_defeated", false)):
			state.narrate("An emerald ward shields the Tide-Shard while Morgrim lives.", "Narrator", 5.0)
			return
		state.flags["tide_shard_claimed"] = true
		if not state.has_item("tide_shard"):
			state.add_item("tide_shard")
		ts_mesh.visible = false
		si.is_active = false
		si.set_targeted(false)
		ch3_pm.visible = true
		ch3_lt.light_energy = 2.8
		state.play_sfx("portal_open", 0.96)
		state.shake_camera(0.45)
		state.rumble(0.55, 0.85, 0.50)
		state.save_progress()
		state.refresh_objective()
		state.notify_causality("SUNKEN DEEP-GATE AWAKENED!", "Passage to Chapter III: The Ember Forges is open!")
		state.narrate("TIDE-SHARD CLAIMED (2/4 MASK PIECES)! Behind the altar, a fiery magma rift tears open inside the Sunken Deep-Gate!", "Narrator", 8.0, ch3_gate.global_position + Vector3(0, 2.6, 0))
	)

	if not bool(state.flags.get("morgrim_defeated", false)):
		var boss: CharacterBody3D = SprigganScr.new()
		boss.set("state", state)
		boss.position = arena + Vector3(0.0, 0.1, -1.2)
		boss.set("display_name", "Morgrim, the Dredge King")
		boss.set("enemy_theme", "marsh")
		boss.set("max_hp", 185.0)
		boss.set("attack_damage", 26.0)
		boss.set("move_speed", 4.2)
		boss.set("aggro_radius", 16.5)
		boss.set("leash_radius", 26.0)
		boss.set("is_elder", true)
		boss.defeated.connect(func(_p: Vector3) -> void:
			state.flags["morgrim_defeated"] = true
			state.save_progress()
			state.refresh_objective()
			state.narrate("MORGRIM COLLAPSES INTO THE BOG! Claim the TIDE-SHARD OF ETERNITY from the Drowned Altar!", "Narrator", 7.5, arena + Vector3(0, 2.2, -6.6))
		)
		add_child(boss)


# ============================================================================
# 10. SMASHABLE CRATES, LUMINA & ZONE BANNERS
# ============================================================================
func _build_marsh_crates() -> void:
	var cmat := Tex.make_material("bog_wood", Color(0.76, 0.72, 0.62), 0.88)
	var iron := Tex.make_material("rune_stone", Color(0.22, 0.26, 0.28), 0.5, 0.72)
	for s in [
		[Vector3(-3.8, 0.16, 52.0), "gold"],
		[Vector3(-22.0, 0.16, 46.0), "tonic"],
		[Vector3(-26.0, 0.16, 4.0), "gold"],
		[Vector3(32.0, 0.16, -12.0), "tonic"],
		[Vector3(-6.2, 0.16, -54.0), "gold"],
		[Vector3(6.2, 0.16, -54.0), "tonic"],
	]:
		var c := _MarshCrate.new()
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
		var c_glb := Assets.instantiate("supply_crate")
		if c_glb != null:
			vis.add_child(c_glb)
		else:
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
		_wisp_guide_target = DungeonsScr.get_dungeon_guide_target(state, 2)
		_wisp_guide_timer = 5.5
		state.play_sfx("wisp_chime", 0.65, 0.06)
		return
	if not bool(state.flags.get("hydra_defeated", false)):
		_wisp_guide_target = Vector3(-28.0, 2.0, 42.0)
	elif not bool(state.flags.get("mirrors_solved", false)):
		_wisp_guide_target = Vector3(-36.0, 2.0, 8.0)
	elif not bool(state.has_sun_shield):
		_wisp_guide_target = Vector3(38.0, 1.8, -8.0)
	else:
		_wisp_guide_target = Vector3(0.0, 2.2, -64.0)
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


func _check_marsh_zones() -> void:
	if state == null or state.in_title_screen:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var p := player.global_position
	if Vector2(p.x + 28.0, p.z - 42.0).length() < 12.0:
		state.enter_zone("marsh_bayou", "HYDRA-MAW'S BAYOU", "Lair of the Mystical Bog Leviathan")
	elif Vector2(p.x - 36.0, p.z - 42.0).length() < 11.0:
		state.enter_zone("marsh_briar", "BRIAR-SEALED CRYPT", "Ancient Volcanic Ember Glyph")
	elif Vector2(p.x + 36.0, p.z - 8.0).length() < 13.5:
		state.enter_zone("marsh_mirrors", "THE MOON-MIRROR POOL", "Silver Channels of the Ancient Marshes")
	elif Vector2(p.x - 38.0, p.z + 8.0).length() < 11.5:
		state.enter_zone("marsh_crypt", "FLOODED CRYPT RUINS", "Sunken Vault of the Sun-Forged Shield")
	elif Vector2(p.x, p.z + 64.0).length() < 14.0:
		state.enter_zone("marsh_altar", "THE DROWNED ALTAR", "Domain of Morgrim, the Dredge King")
	# Era-accented Spoken Proximity Greeting from Ferryman Corvus!
	if state.is_victory_party():
		state.try_proximity_greeting("corvus_party", Vector3(4.5, 0.14, 62.0), p, 11.5, "Ferryman Corvus", "Look at the silver bayou now, lad! Not a drop of blight left—just lanterns, music, and dancing critters on the pier!", "corvus_party_greet")
	else:
		state.try_proximity_greeting("corvus_ch2", Vector3(4.5, 0.14, 62.0), p, 10.5, "Ferryman Corvus", "Easy now, traveller... tread lightly on the rot-planks, or the black bog will swallow ye whole.", "corvus_greet")


func _build_marsh_party_festival() -> void:
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("dawn_progress", 1.0)
	if _env != null:
		_env.ambient_light_color = Color(0.46, 0.66, 0.62)
		_env.ambient_light_energy = 1.05
		_env.fog_light_color = Color(0.32, 0.68, 0.64)
		_env.fog_depth_end = 120.0
		_env.volumetric_fog_density = 0.005
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 61.0), 11.5, 8))
	add_child(Sculpt.build_party_decorations(Vector3(-36.0, 0.16, 8.0), 12.5, 8))
	var ft := Sculpt.build_feast_table()
	ft.position = Vector3(-4.2, 0.16, 58.0)
	ft.rotation_degrees.y = 25.0
	add_child(ft)
	for fd in [
		[Vector3(-2.6, 0.16, 60.5), 40.0, Color(0.24, 0.72, 0.66), "Lantern-Keeper Mae", "The marsh water runs sweet and silver again! Look at the happy critters dancing on the boardwalk!", "npc_mae"],
		[Vector3(3.2, 0.16, 56.5), -50.0, Color(0.92, 0.64, 0.24), "Bayou Boatman Ned", "Raising a lantern to Rowan—not a single blight-fog left in the mire!", "npc_ned"],
		[Vector3(-3.8, 0.16, 54.0), 75.0, Color(0.76, 0.34, 0.72), "Reed-Singer Bess", "Hear our Silver Bayou jig echoing over the lily pads!", "npc_bess"],
	]:
		var inter := _new_inter()
		inter.position = fd[0]
		inter.rotation_degrees.y = float(fd[1])
		inter.display_name = String(fd[3])
		inter.action_verb = "Celebrate with"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.4, 2.2, 1.4), Vector3(0, 1.0, 0))
		add_child(inter)
		var v := Sculpt.build_party_villager(fd[2])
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
		[Vector3(-2.0, 0.2, 55.0), "Bog Spriggan", false, ""],
		[Vector3(2.4, 0.2, 53.0), "Mire Stalker", false, ""],
		[Vector3(-28.0, 0.2, 42.0), "Hydra-Maw, the Bog Leviathan", true, "hydra"],
		[Vector3(0.0, 0.2, -62.0), "Morgrim, the Dredge King", true, ""],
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
