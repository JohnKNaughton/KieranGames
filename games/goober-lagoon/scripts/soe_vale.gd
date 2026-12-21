extends Node3D
## Shard of Eternity: The Vale of Solmere — enriched high-detail dark-fantasy teaser realm!
## Includes sculpted faces, normal-mapped medieval architecture, wrought-iron lanterns, crossroads signpost,
## Blacksmith Torin's Forge & Whetstone, Village Belltower & spectral ravens, Wishing Well of Echoes,
## Moonlit Fairy Ring, Wizard Aldric's alchemy & un-petrification, Old Watermill & Kieran's Starlight Blade,
## Haunted Watchtower with Spriggans & Bramble Stalker, and the Cliffside Sunstone Gate + High Castle vista!

const Tex := preload("res://scripts/soe_textures.gd")
const Shaders := preload("res://scripts/soe_shaders.gd")
const Sculpt := preload("res://scripts/soe_sculptor.gd")
const Assets := preload("res://scripts/soe_assets.gd")
const InterScr := preload("res://scripts/soe_interactable.gd")
const SprigganScr := preload("res://scripts/soe_spriggan.gd")
const DungeonsScr := preload("res://scripts/soe_dungeons.gd")

var state: Node = null

var _waterwheel: Node3D
var _bell_pivot: Node3D
var _bell_swing_energy: float = 0.0
var _ravens_particles: CPUParticles3D
var _cauldron_brew: MeshInstance3D
var _cauldron_light: OmniLight3D
var _cauldron_steam: CPUParticles3D
var _portal_mesh: MeshInstance3D
var _portal_light: OmniLight3D
var _portal_particles: CPUParticles3D
var _rune_orbs: Array[MeshInstance3D] = []
var _sundial_gnomon_mesh: Node3D
var _sundial_light: OmniLight3D
var _aldric_stone_visual: Node3D
var _aldric_living_visual: Node3D
var _aldric_burst: CPUParticles3D
var _flicker_lights: Array[Dictionary] = []
var _floating_props: Array[Dictionary] = []
var _mist_planes: Array[MeshInstance3D] = []
var _portal_interactable: Node3D
var _secret_chest_lid: Node3D
var _sky_mat: ShaderMaterial
var _env: Environment
var _dawn_target: float = 0.0
var _dawn_curr: float = 0.0
var _sundial_beam_mesh: MeshInstance3D
var _aldric_eyelids: Array = []
var _aldric_blink_timer: float = 3.2
var _wisp_root: Node3D
var _wisp_wing_l: Node3D
var _wisp_wing_r: Node3D
var _wisp_guide_timer: float = 0.0
var _wisp_guide_target: Vector3 = Vector3.ZERO
var _thaw_emitters: Array[CPUParticles3D] = []
var _sway_signs: Array[Node3D] = []
var _stone_seq_step: int = 0
var _stone_reliquary: Node3D
var _zone_check_timer: float = 0.0
var _party_dancers: Array[Node3D] = []


class _BreakableCrate extends Node3D:
	var state_ref: Node = null
	var broken: bool = false
	var reward_kind: String = "gold"
	var reward_note: String = ""
	var visual_node: Node3D
	var static_body: StaticBody3D
	var click_area: Area3D
	var burst_fx: CPUParticles3D
	var display_name: String = "Supply Crate"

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
			if reward_kind == "bread":
				state_ref.add_item("hearth_bread")
				state_ref.narrate(reward_note if reward_note != "" else "Splinters fly! Tucked inside the supply crate is an untouched loaf of Hearth Bread!", "Narrator", 5.0)
			elif reward_kind == "tonic":
				state_ref.add_item("hearth_tonic")
				state_ref.narrate(reward_note if reward_note != "" else "CRACK! Beneath the shattered oak barrel glints an unbroken Vial of Hearth Tonic!", "Narrator", 5.5)
			else:
				state_ref.add_coins(2)
				if reward_note != "":
					state_ref.narrate(reward_note, "Narrator", 5.5)
				else:
					state_ref.narrate("Oak splinters burst across the cobbles! You scoop up 2 Ancient Gold Coins from the broken crate.", "Narrator", 4.0)


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_environment_and_lights()
	_build_terrain_and_roads()
	_build_distant_high_castle()
	_build_perimeter_forest_and_cliffs()
	_build_homestead_and_crater()
	_build_village_square()
	_build_blacksmith_forge()
	_build_village_belltower()
	_build_wishing_well()
	_build_wizards_cottage()
	_build_watermill_and_secret_cache()
	_build_haunted_watchtower()
	_build_moonlit_fairy_ring()
	_build_singing_standing_stones()
	_build_ancient_braziers()
	_build_lore_scrolls()
	_build_sunstone_gate()
	_build_outer_wilds_and_backtracks()
	_build_smashable_crates()
	_build_lumina_wisp()
	_build_valley_mist_and_fireflies()
	DungeonsScr.attach_to_realm(self, state, 1, _env)
	if state != null and state.is_victory_party():
		_build_vale_party_festival()

	if state != null:
		state.rune_placed.connect(_on_rune_placed)
		state.portal_opened.connect(_on_portal_opened)
		state.sun_sight_triggered.connect(_on_sun_sight_guide)


func _new_inter() -> Node3D:
	var n: Node3D = InterScr.new()
	n.set("state", state)
	return n


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	if _waterwheel:
		_waterwheel.rotation.x += delta * 0.90
	if _aldric_living_visual and _aldric_living_visual.visible:
		_aldric_living_visual.position.y = sin(t * 2.2) * 0.035
		_aldric_blink_timer -= delta
		var ablink := _aldric_blink_timer <= 0.14
		if _aldric_blink_timer <= 0.0:
			_aldric_blink_timer = randf_range(3.2, 5.8)
		for lid_n in _aldric_eyelids:
			if is_instance_valid(lid_n):
				(lid_n as Node3D).scale.y = 1.45 if ablink else 0.05
				(lid_n as Node3D).position.y = 0.028 if ablink else 0.036
	if _sky_mat != null and absf(_dawn_curr - _dawn_target) > 0.002:
		_dawn_curr = lerpf(_dawn_curr, _dawn_target, clampf(delta * 0.65, 0.0, 1.0))
		_sky_mat.set_shader_parameter("dawn_progress", _dawn_curr)
	# Dynamic AAA Limited Visibility (~32m fog — OR radiant crystal-clear 135m sunshine during Victory Festival!)
	if _env != null and state != null and not bool(state.in_dungeon):
		var party_on: bool = state.is_victory_party()
		var sight_bonus := 14.0 if float(state.sun_sight_timer) > 0.0 else 0.0
		var lantern_bonus := 10.0 if bool(state.has_frostfire_lantern) else 0.0
		var brazier_bonus := float(int(state.braziers_lit)) * 2.5
		var target_end := 135.0 if party_on else (33.0 + sight_bonus + lantern_bonus + brazier_bonus)
		_env.fog_depth_end = lerpf(_env.fog_depth_end, target_end, clampf(delta * 2.2, 0.0, 1.0))
		var target_vden := 0.005 if party_on else (0.014 if float(state.sun_sight_timer) > 0.0 else 0.026)
		_env.volumetric_fog_density = lerpf(_env.volumetric_fog_density, target_vden, clampf(delta * 2.2, 0.0, 1.0))
	for di in _party_dancers.size():
		var dn := _party_dancers[di]
		if is_instance_valid(dn):
			dn.position.y = absf(sin(t * 5.4 + float(di) * 1.1)) * 0.16
			dn.rotation.z = sin(t * 2.7 + float(di) * 0.9) * 0.06
	_update_lumina_wisp(delta, t)
	if _bell_pivot:
		if _bell_swing_energy > 0.005:
			_bell_pivot.rotation.z = sin(t * 7.2) * _bell_swing_energy
			_bell_swing_energy = maxf(0.0, _bell_swing_energy - delta * 0.14)
		else:
			_bell_pivot.rotation.z = sin(t * 1.1) * 0.03
	for idx in _mist_planes.size():
		var mp := _mist_planes[idx]
		if is_instance_valid(mp):
			mp.position.x += sin(t * 0.22 + idx * 1.7) * delta * 0.35
	for entry in _flicker_lights:
		var light: OmniLight3D = entry["light"]
		if is_instance_valid(light):
			light.light_energy = entry["base"] + sin(t * 7.5 + entry["phase"]) * 0.22 + cos(t * 13.0 + entry["phase"]) * 0.12
	for fp in _floating_props:
		var node: Node3D = fp["node"]
		if is_instance_valid(node) and node.visible:
			node.position.y = fp["base_y"] + sin(t * 2.3 + fp["phase"]) * 0.12
			node.rotate_y(delta * fp["spin"])
	for si in _sway_signs.size():
		var sg := _sway_signs[si]
		if is_instance_valid(sg):
			sg.rotation.z = sin(t * 1.65 + float(si) * 1.4) * 0.08
	_zone_check_timer += delta
	if _zone_check_timer >= 0.35:
		_zone_check_timer = 0.0
		_check_zone_discovery()


func _build_environment_and_lights() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = Shaders.make_twilight_sky_material()
	sky.sky_material = _sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.24, 0.28, 0.42)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 4.8
	# AAA Limited Visibility: crisp close-up, thick brooding twilight mist past ~30-33m!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.11, 0.14, 0.23)
	env.fog_light_energy = 0.88
	env.fog_depth_begin = 8.5
	env.fog_depth_end = 33.0
	env.fog_depth_curve = 1.25
	env.fog_sky_affect = 0.46
	env.glow_enabled = true
	env.glow_intensity = 0.44
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.28
	env.glow_hdr_scale = 1.6
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.08
	# Native Forward Plus desktop SSAO + dense Volumetric Twilight Fog!
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.45
	env.ssao_power = 1.65
	env.ssao_detail = 0.65
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.026
	env.volumetric_fog_albedo = Color(0.20, 0.25, 0.40)
	env.volumetric_fog_emission = Color(0.025, 0.032, 0.065)
	env.volumetric_fog_anisotropy = 0.64
	env.volumetric_fog_length = 42.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Cinematic 3-point Twilight Lighting: Silver-Moon Key + Warm Halo Rim + Cool Bounce Fill!
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.76, 0.84, 1.0)
	moon.light_energy = 1.05
	moon.shadow_enabled = true
	moon.shadow_opacity = 0.68
	moon.shadow_blur = 1.6
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.5
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.rotation_degrees = Vector3(-38.0, 22.0, 0.0)
	add_child(moon)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.95, 0.72, 0.46)
	rim.light_energy = 0.32
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-18.0, -152.0, 0.0)
	add_child(rim)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.40, 0.48, 0.78)
	fill.light_energy = 0.24
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(24.0, 125.0, 0.0)
	add_child(fill)


func _build_valley_mist_and_fireflies() -> void:
	# Golden twilight fireflies drifting across Solmere
	var p := CPUParticles3D.new()
	p.position = Vector3(0.0, 3.0, 5.0)
	p.amount = 85
	p.lifetime = 8.0
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(48.0, 4.2, 48.0)
	p.gravity = Vector3(0.0, 0.06, 0.0)
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.45
	p.direction = Vector3(0.2, 0.5, -0.2)
	p.spread = 180.0
	var sp := SphereMesh.new()
	sp.radius = 0.055
	sp.height = 0.11
	var mat := Sculpt._flat_mat(Color(0.95, 0.85, 0.52), 0.2, 0.0, Color(0.95, 0.78, 0.36), 2.3)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp.material = mat
	p.mesh = sp
	add_child(p)

	# Low-lying haunting valley mist ribbons hovering over graveyard, brook & chasm!
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = Color(0.54, 0.62, 0.78, 0.13)
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mspot in [
		[Vector3(-20.0, 0.55, -19.0), Vector2(22.0, 20.0)],
		[Vector3(21.5, 0.45, 6.0), Vector2(10.0, 38.0)],
		[Vector3(0.0, 0.65, -49.0), Vector2(36.0, 14.0)],
		[Vector3(14.5, 0.50, -24.5), Vector2(14.0, 14.0)],
	]:
		var mp := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = mspot[1]
		mp.mesh = pm
		mp.position = mspot[0]
		mp.material_override = mist_mat
		add_child(mp)
		_mist_planes.append(mp)


func _build_terrain_and_roads() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(220.0, 2.0, 220.0)
	col.shape = box
	col.position = Vector3(0.0, -1.0, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)

	var grass_mat := Tex.make_material("valley_grass", Color(0.88, 0.94, 0.90), 0.95, 0.0, Vector3(46, 46, 1))
	var ground_mesh := _make_box_mesh(Vector3(220.0, 0.2, 220.0), Vector3(0.0, -0.1, 0.0), grass_mat)
	ground_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_mesh)

	var cobble_plaza := Tex.make_material("cobblestone", Color(0.88, 0.90, 0.96), 0.88, 0.0, Vector3(10.5, 10.5, 1), false, 0.80)
	var cobble_road := Tex.make_material("cobblestone", Color(0.84, 0.87, 0.94), 0.88, 0.0, Vector3(3.0, 18.0, 1), false, 0.78)
	var cobble_ew := Tex.make_material("cobblestone", Color(0.84, 0.87, 0.94), 0.88, 0.0, Vector3(14.0, 2.8, 1), false, 0.78)

	add_child(_make_flat_decal(Vector3(21.0, 0.06, 21.0), Vector3(0.0, 0.02, 12.0), cobble_plaza))
	add_child(_make_flat_decal(Vector3(4.6, 0.05, 84.0), Vector3(0.0, 0.015, 0.0), cobble_road))
	add_child(_make_flat_decal(Vector3(54.0, 0.05, 4.2), Vector3(0.0, 0.016, 10.5), cobble_ew))
	var nw_road := _make_flat_decal(Vector3(4.0, 0.05, 28.0), Vector3(-11.0, 0.014, -10.0), cobble_road)
	nw_road.rotation_degrees.y = 32.0
	add_child(nw_road)
	add_child(_make_flat_decal(Vector3(24.0, 0.14, 16.0), Vector3(0.0, 0.06, -40.0), cobble_plaza))

	# Curved gothic wrought-iron street lanterns along every road!
	var lantern_spots: Array[Array] = [
		[Vector3(-3.3, 0, 29.0), 90.0], [Vector3(3.3, 0, 29.0), -90.0],
		[Vector3(-9.6, 0, 19.6), 45.0], [Vector3(9.6, 0, 19.6), -45.0],
		[Vector3(-9.6, 0, 5.4), 135.0], [Vector3(9.6, 0, 5.4), -135.0],
		[Vector3(-18.5, 0, 10.5), 0.0], [Vector3(16.0, 0, 13.0), 180.0],
		[Vector3(-12.5, 0, -10.5), 60.0],
		[Vector3(-7.0, 0, -33.0), 90.0], [Vector3(7.0, 0, -33.0), -90.0],
		[Vector3(-6.2, 0, -42.5), 90.0], [Vector3(6.2, 0, -42.5), -90.0],
	]
	for ls in lantern_spots:
		_build_gothic_lantern(ls[0], float(ls[1]))

	# Wild wind-swaying fern tufts, tall meadow grass & mossy boulders!
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var fern_mat := Shaders.make_foliage_material(Color(0.14, 0.34, 0.20), 0.09)
	var rock_mat := Tex.make_material("castle_stone", Color(0.46, 0.50, 0.56), 0.94)
	# Hand-laid mossy granite Kerbstone Borders framing Solmere's Village Square & approach road!
	for cz in [1.5, 22.5]:
		for cx in [-8.4, -4.6, 4.6, 8.4]:
			var kc := Assets.instantiate("curb_stone_border", null, {}, false)
			if kc != null:
				kc.position = Vector3(cx, 0.0, cz)
				kc.rotation_degrees.y = 90.0
				add_child(kc)
	for rz in [25.0, 29.0, 33.0]:
		for sx: float in [-2.35, 2.35]:
			var rk := Assets.instantiate("curb_stone_border", null, {}, false)
			if rk != null:
				rk.position = Vector3(sx, 0.0, rz)
				add_child(rk)
	for i in range(58):
		var fx := rng.randf_range(-44.0, 44.0)
		var fz := rng.randf_range(-36.0, 42.0)
		if absf(fx) < 11.5 and fz > 1.5 and fz < 23.0:
			continue
		if absf(fx) < 3.6 or (absf(fz - 10.5) < 3.2):
			continue
		var fern := Node3D.new()
		fern.position = Vector3(fx, 0.0, fz)
		fern.rotation.y = rng.randf_range(0.0, TAU)
		var f_glb := Assets.instantiate("fern_cluster", null, {}, false)
		if f_glb != null:
			f_glb.scale = Vector3.ONE * rng.randf_range(0.85, 1.35)
			fern.add_child(f_glb)
		else:
			fern.add_child(_make_box_mesh(Vector3(0.62, 0.10, 0.22), Vector3(0, 0.18, 0), fern_mat))
		if i % 3 == 0:
			var r_glb := Assets.instantiate("moss_boulder")
			if r_glb != null:
				r_glb.position = Vector3(0.55, 0.0, 0.25)
				r_glb.scale = Vector3.ONE * rng.randf_range(0.35, 0.65)
				fern.add_child(r_glb)
			else:
				fern.add_child(Sculpt._sphere(rng.randf_range(0.32, 0.62), Vector3(0.42, 0.18, 0.2), rock_mat, Vector3(1.25, 0.62, 1.0), 12, 8))
		add_child(fern)

	# Rustic wooden split-rail fences framing the Homestead approach (keeping Torin's Shrine walkway wide open!)
	for fp in [
		[Vector3(-4.2, 0.0, 35.8), 90.0],
		[Vector3(4.2, 0.0, 30.2), 90.0], [Vector3(4.2, 0.0, 34.4), 90.0],
		[Vector3(-10.5, 0.0, 12.2), 0.0],
	]:
		var fnc := Assets.instantiate("wooden_fence")
		if fnc != null:
			fnc.position = fp[0]
			fnc.rotation_degrees.y = float(fp[1])
			add_child(fnc)


func _build_gothic_lantern(pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	add_child(root)
	var lant_glb := Assets.instantiate("gothic_lantern")
	if lant_glb != null:
		root.add_child(lant_glb)
	else:
		var iron := Tex.make_material("rune_stone", Color(0.20, 0.22, 0.27), 0.55, 0.70)
		root.add_child(Sculpt._cyl(0.06, 0.08, 2.75, Vector3(0, 1.55, 0), iron, 8))

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.66, 0.30)
	light.light_energy = 1.65
	light.omni_range = 11.5
	light.position = Vector3(0, 2.48, -0.64)
	root.add_child(light)
	_flicker_lights.append({"light": light, "base": 1.65, "phase": randf() * TAU})


func _build_distant_high_castle() -> void:
	var castle := Node3D.new()
	castle.position = Vector3(0.0, -3.5, -162.0)
	add_child(castle)
	var hc_glb := Assets.instantiate("distant_high_castle", null, {}, false)
	if hc_glb != null:
		castle.add_child(hc_glb)
		return
	var crag_mat := Tex.make_material("castle_stone", Color(0.20, 0.22, 0.30), 0.94, 0.0, Vector3(4, 2, 1))
	castle.add_child(_make_box_mesh(Vector3(58.0, 18.0, 26.0), Vector3(0, 7.0, 0), crag_mat))


func _build_perimeter_forest_and_cliffs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9804
	var bark_mat := Tex.make_material("bark", Color(0.55, 0.48, 0.44), 0.95)
	var pine_mat := Shaders.make_foliage_material(Color(0.11, 0.25, 0.18), 0.11)
	var oak_mat := Shaders.make_foliage_material(Color(0.16, 0.31, 0.18), 0.13)
	var cliff_mat := Tex.make_material("castle_stone", Color(0.36, 0.39, 0.48), 0.96, 0.0, Vector3(3, 3, 1))

	for i in range(60):
		var ang := lerpf(-PI * 0.36, PI * 1.36, float(i) / 59.0)
		var dist := rng.randf_range(88.0, 98.0)
		var pos := Vector3(cos(ang) * dist, rng.randf_range(4.0, 8.5), sin(ang) * dist)
		var sz := Vector3(rng.randf_range(9.0, 16.0), rng.randf_range(11.0, 20.0), rng.randf_range(9.0, 16.0))
		var b := _make_box_mesh(sz, pos, cliff_mat)
		b.rotation_degrees = Vector3(rng.randf_range(-8, 8), rng.randf_range(0, 360), rng.randf_range(-8, 8))
		add_child(b)

	for i in range(135):
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(38.0, 84.0)
		var tx := cos(ang) * dist
		var tz := sin(ang) * dist
		if absf(tx) < 12.0 and tz < -25.0:
			continue
		if tx > 24.0 and tx < 42.0 and tz > 11.0 and tz < 24.0:
			continue
		if tx < -12.0 and tx > -32.0 and tz < -10.0 and tz > -32.0:
			continue
		if absf(tx) < 11.0 and tz > 25.0:
			continue
		if Vector2(tx, tz).distance_to(Vector2(14.5, -24.5)) < 7.0:
			continue
		if Vector2(tx, tz).distance_to(Vector2(31.2, -9.5)) < 7.5:
			continue
		if Vector2(tx, tz).distance_to(Vector2(-56.0, 24.0)) < 14.0:
			continue
		if Vector2(tx, tz).distance_to(Vector2(-54.0, 54.0)) < 13.0:
			continue
		if Vector2(tx, tz).distance_to(Vector2(54.0, -54.0)) < 13.0:
			continue
		if i % 4 == 0:
			_build_gnarled_oak(Vector3(tx, 0.0, tz), rng.randf_range(0.95, 1.45), bark_mat, oak_mat)
		else:
			_build_pine_tree(Vector3(tx, 0.0, tz), rng.randf_range(0.90, 1.55), bark_mat, pine_mat)


func _build_gnarled_oak(pos: Vector3, s: float, bark_mat: Material, leaf_mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * s
	root.rotation.y = fmod(absf(pos.x * 1.7 + pos.z * 2.3), TAU)
	add_child(root)
	var oak_glb := Assets.instantiate("tree_oak")
	if oak_glb != null:
		root.add_child(oak_glb)
		return
	root.add_child(Sculpt._cyl(0.34, 0.56, 3.6, Vector3(0, 1.8, 0), bark_mat, 10))
	root.add_child(Sculpt._sphere(2.05, Vector3(0, 5.7, 0), leaf_mat, Vector3(1.12, 0.85, 1.12), 16, 10))


func _build_pine_tree(pos: Vector3, s: float, bark_mat: Material, pine_mat: Material) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * s
	root.rotation.y = fmod(absf(pos.x * 2.1 - pos.z * 1.3), TAU)
	add_child(root)
	var pine_glb := Assets.instantiate("tree_pine")
	if pine_glb != null:
		root.add_child(pine_glb)
		return
	root.add_child(Sculpt._cyl(0.22, 0.38, 3.2, Vector3(0, 1.6, 0), bark_mat, 8))
	for tier in range(3):
		root.add_child(Sculpt._cyl(0.05, 2.15 - tier * 0.42, 2.8 - tier * 0.25, Vector3(0, 3.1 + tier * 1.45, 0), pine_mat, 9))


# ============================================================================
# 1. THE SHARD CRATER & ROWAN'S HOMESTEAD (South)
# ============================================================================
func _build_homestead_and_crater() -> void:
	var crater_root := Node3D.new()
	crater_root.position = Vector3(0.0, 0.0, 34.0)
	add_child(crater_root)

	var scorch_mat := Tex.make_material("rune_stone", Color(0.18, 0.16, 0.24), 0.96)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 1.6
	torus.outer_radius = 2.45
	rim.mesh = torus
	rim.scale = Vector3(1.0, 0.35, 1.0)
	rim.position = Vector3(0.0, 0.08, 0.0)
	rim.material_override = scorch_mat
	crater_root.add_child(rim)

	var em_mat := Sculpt._flat_mat(Color(0.14, 0.10, 0.20), 0.7, 0.0, Color(0.65, 0.42, 0.95), 0.65)
	crater_root.add_child(Sculpt._cyl(1.75, 1.75, 0.08, Vector3(0, 0.04, 0), em_mat, 18))

	var motes := CPUParticles3D.new()
	motes.amount = 26
	motes.lifetime = 2.4
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 1.3
	motes.gravity = Vector3(0, 0.55, 0)
	var ms := SphereMesh.new()
	ms.radius = 0.05
	ms.height = 0.1
	var mmat := Sculpt._flat_mat(Color(1.0, 0.85, 0.42), 0.2, 0.0, Color(1.0, 0.74, 0.28), 2.8)
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ms.material = mmat
	motes.mesh = ms
	motes.position = Vector3(0, 0.3, 0)
	crater_root.add_child(motes)

	var shard_taken: bool = state != null and bool(state.has_shard)
	var shard_inter := _new_inter()
	shard_inter.position = Vector3(0.0, 0.0, 34.0)
	shard_inter.display_name = "Sun-Shard of Eternity"
	shard_inter.action_verb = "Claim"
	shard_inter.interact_range = 4.0
	shard_inter.lore_key = "sun_shard"
	shard_inter.is_active = not shard_taken
	shard_inter.setup_collider(Vector3(1.8, 2.2, 1.8), Vector3(0, 1.0, 0))
	add_child(shard_inter)

	var shard_vis := Node3D.new()
	shard_vis.position = Vector3(0, 1.18, 0)
	shard_vis.visible = not shard_taken
	var sh_c := Assets.instantiate("sun_shard_crystal")
	if sh_c != null:
		sh_c.scale = Vector3.ONE * 1.25
		shard_vis.add_child(sh_c)
	else:
		var smi := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.45, 0.82, 0.24)
		smi.mesh = prism
		smi.material_override = Sculpt._flat_mat(Color(1.0, 0.92, 0.55), 0.2, 0.2, Color(1.0, 0.78, 0.28), 2.2)
		shard_vis.add_child(smi)
	shard_inter.add_child(shard_vis)

	var s_light := OmniLight3D.new()
	s_light.light_color = Color(1.0, 0.80, 0.36)
	s_light.light_energy = 0.45 if shard_taken else 2.6
	s_light.omni_range = 10.0
	s_light.position = Vector3(0, 1.25, 0)
	shard_inter.add_child(s_light)
	_floating_props.append({"node": shard_vis, "base_y": 1.15, "phase": 0.0, "spin": 1.6})

	shard_inter.set_callbacks(func(self_inter: Node3D, _player: Node3D, _item: String) -> void:
		state.has_shard = true
		state.refresh_objective()
		state.state_changed.emit()
		state.play_sfx("unpetrify", 0.85)
		self_inter.is_active = false
		self_inter.set_targeted(false)
		shard_vis.visible = false
		s_light.light_energy = 0.45
		var key_hint := "Triangle" if state.input_mode == "gamepad" else "Q"
		state.narrate(
			"Warmth floods Rowan's veins as he lifts the fallen Sun-Shard! Its light spared you from the Petrification Curse. Press [%s] to unleash Sun-Sight and pierce the valley's secrets." % key_hint,
			"Narrator", 8.0
		)
	)

	_build_cottage(Vector3(10.5, 0.0, 38.5), -18.0, Vector3(6.2, 3.6, 5.4), true)
	var bench := _make_static_box(Vector3(2.8, 0.78, 0.9), Vector3(5.6, 0.39, 36.8), Tex.make_material("dark_wood", Color(0.6, 0.5, 0.42), 0.9))
	bench.rotation_degrees.y = -18.0
	add_child(bench)

	var sword_taken: bool = state != null and int(state.weapon_tier) >= 1
	var sword_inter := _new_inter()
	sword_inter.position = Vector3(5.1, 0.0, 36.5)
	sword_inter.display_name = "Rusted Practice Blade & Shield"
	sword_inter.action_verb = "Take"
	sword_inter.interact_range = 3.6
	sword_inter.is_active = not sword_taken
	sword_inter.setup_collider(Vector3(1.4, 1.5, 1.4), Vector3(0, 0.9, 0))
	add_child(sword_inter)

	var sw_vis := Node3D.new()
	sw_vis.position = Vector3(0, 0.98, 0)
	sw_vis.visible = not sword_taken
	var sw_glb := Assets.instantiate("sword_rusted")
	if sw_glb != null:
		sw_glb.position = Vector3(0, 0, 0.45)
		sw_vis.add_child(sw_glb)
	else:
		var blade_m := Sculpt._flat_mat(Color(0.68, 0.62, 0.58), 0.4, 0.72, Color(0.5, 0.55, 0.65), 0.4)
		sw_vis.add_child(_make_box_mesh(Vector3(0.08, 0.04, 1.05), Vector3(0, 0, 0), blade_m))
	sword_inter.add_child(sw_vis)
	_floating_props.append({"node": sw_vis, "base_y": 1.08, "phase": 1.2, "spin": 1.1})

	sword_inter.set_callbacks(func(self_inter: Node3D, _player: Node3D, _item: String) -> void:
		if state.weapon_tier < 1:
			state.weapon_tier = 1
		state.play_sfx("pickup")
		self_inter.is_active = false
		self_inter.set_targeted(false)
		sw_vis.visible = false
		state.refresh_objective()
		state.state_changed.emit()
		var atk_hint := "Square to strike, L1/L2 to block" if state.input_mode == "gamepad" else "Left-Click/F to strike, Shift to block"
		state.narrate(
			"Rowan straps on his worn practice sword and Sun-Crest buckler. Not royal steel—yet enough to hold back whatever prowls the mist. (%s)" % atk_hint,
			"Narrator", 7.0
		)
	)

	_spawn_item_pickup(
		Vector3(6.2, 0.0, 37.3), "hearth_bread", Color(0.88, 0.66, 0.32), Vector3(0.46, 0.24, 0.32),
		"A crusty loaf of Hearth Bread, somehow untouched by the stone curse. Placed in your satchel."
	)


# ============================================================================
# 2. VILLAGE SQUARE, CROSSROADS SIGNPOST, BAKERY HEARTH & SUN-DIAL
# ============================================================================
func _build_village_square() -> void:
	_build_cottage(Vector3(-12.5, 0.0, 17.5), 80.0, Vector3(6.8, 3.8, 5.6), true)
	_build_cottage(Vector3(12.8, 0.0, 17.0), -85.0, Vector3(6.8, 3.8, 5.6), true)
	_build_cottage(Vector3(12.2, 0.0, 4.2), -105.0, Vector3(6.0, 3.5, 5.2), false)

	# Readable Wooden Crossroads Signpost!
	var sign_i := _new_inter()
	sign_i.position = Vector3(-4.2, 0.0, 22.2)
	sign_i.display_name = "Solmere Crossroads Signpost"
	sign_i.action_verb = "Read"
	sign_i.interact_range = 3.4
	sign_i.lore_key = "signpost"
	sign_i.examine_text = "Weathered wooden arrows point into the mist:  WEST — Wizard Aldric's Tower & Torin's Forge  |  NORTH — Haunted Watchtower, Belltower & Sunstone Gate  |  EAST — Old Watermill, Brook & Wishing Well.  (Press M / Tab or View/Share for your Valley Map!)"
	sign_i.setup_collider(Vector3(1.2, 2.4, 1.2), Vector3(0, 1.2, 0))
	add_child(sign_i)
	var sign_glb := Assets.instantiate("signpost")
	if sign_glb != null:
		sign_i.add_child(sign_glb)
	else:
		var wood := Tex.make_material("dark_wood", Color(0.66, 0.54, 0.42), 0.9)
		sign_i.add_child(Sculpt._cyl(0.08, 0.11, 2.55, Vector3(0, 1.28, 0), wood, 8))

	# --- THE HEALING SPRING ---
	var spring := _new_inter()
	spring.position = Vector3(0.0, 0.0, 13.0)
	spring.display_name = "Solmere Healing Spring"
	spring.action_verb = "Drink from"
	spring.interact_range = 4.4
	spring.lore_key = "healing_spring"
	spring.setup_collider(Vector3(3.8, 2.2, 3.8), Vector3(0, 1.0, 0))
	add_child(spring)

	var basin_mat := Tex.make_material("castle_stone", Color(0.75, 0.79, 0.86), 0.85, 0.0, Vector3(2, 1, 1))
	var fnt_glb := Assets.instantiate("healing_fountain", null, {"PrimaryStone": basin_mat})
	if fnt_glb != null:
		spring.add_child(fnt_glb)
	else:
		spring.add_child(Sculpt._cyl(2.05, 2.28, 0.84, Vector3(0, 0.42, 0), basin_mat, 10))
		spring.add_child(Sculpt._cyl(0.14, 0.44, 1.95, Vector3(0, 1.32, 0), basin_mat, 10))
	var fcol_body := StaticBody3D.new()
	fcol_body.collision_layer = 1
	var fc := CollisionShape3D.new()
	var fcs := CylinderShape3D.new()
	fcs.radius = 2.15
	fcs.height = 1.2
	fc.shape = fcs
	fc.position = Vector3(0, 0.6, 0)
	fcol_body.add_child(fc)
	spring.add_child(fcol_body)

	var water := Sculpt._cyl(1.80, 1.80, 0.08, Vector3(0, 0.78, 0), Shaders.make_water_material(Color(0.10, 0.34, 0.46), Color(0.32, 0.72, 0.88)), 16)
	spring.add_child(water)
	spring.add_child(Sculpt._sphere(0.22, Vector3(0, 2.38, 0), Sculpt._flat_mat(Color(0.65, 0.94, 1.0), 0.15, 0.2, Color(0.35, 0.85, 1.0), 1.45)))

	var fl := OmniLight3D.new()
	fl.light_color = Color(0.45, 0.86, 1.0)
	fl.light_energy = 1.9
	fl.omni_range = 9.0
	fl.position = Vector3(0, 2.0, 0)
	spring.add_child(fl)

	var fpart := CPUParticles3D.new()
	fpart.amount = 24
	fpart.lifetime = 1.8
	fpart.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fpart.emission_ring_radius = 1.2
	fpart.emission_ring_height = 0.2
	fpart.gravity = Vector3(0, 0.85, 0)
	var fsp := SphereMesh.new()
	fsp.radius = 0.045
	fsp.height = 0.09
	var fsp_m := Sculpt._flat_mat(Color(0.65, 0.95, 1.0), 0.2, 0.0, Color(0.42, 0.90, 1.0), 2.6)
	fsp_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fsp.material = fsp_m
	fpart.mesh = fsp
	fpart.position = Vector3(0, 0.9, 0)
	spring.add_child(fpart)

	spring.set_callbacks(func(_si: Node3D, _p: Node3D, _item: String) -> void:
		state.restore_all()
		state.play_sfx("fountain", 0.9)
		state.narrate("Cool star-touched water trickles from the Healing Spring. Rowan's wounds close and the Sun-Shard's radiance brims anew.", "Narrator", 5.5)
	)

	# --- SCULPTED PETRIFIED VILLAGERS WITH EXPRESSIVE FACES! ---
	var garrick := _build_petrified_human(
		Vector3(-5.2, 0.0, 18.0), 15.0, "Petrified Watchman Garrick", "statue_garrick",
		"Garrick of the Solmere Watch stands frozen mid-shout beneath his iron kettle helm, granite arm thrust toward the northern cliff. His alarmed stone eyes stare straight at the shattered halo above the High Castle.",
		"pointing"
	)
	garrick.set_callbacks(func(_si: Node3D, _p: Node3D, item: String) -> void:
		if state.is_victory_party():
			state.play_sfx("party_pet", 0.72)
			state.speak("Three cheers for Rowan, Champion of Solmere! The Watch lays down its halberds for a grand feast tonight!", "Watchman Garrick", "garrick_party_greet", 7.2, Vector3(-5.2, 1.9, 18.0))
		elif state.flags.get("portal_open", false):
			state.speak("Watchman Garrick's echo rings through cracking stone: 'The stone cracks... warmth returns to mine arms! Go through the Sunstone Gate, lad—save the realm!'", "Watchman Garrick", "garrick_thaw", 7.2, Vector3(-5.2, 1.9, 18.0))
		elif item == "sun_dew_elixir":
			state.narrate("Garrick is a brave guard, yet only Wizard Aldric knows how to reopen the Sunstone Gate. Save the Sun-Dew Elixir for Aldric!", "Narrator", 6.0)
		elif item != "":
			state.narrate("Cold granite does not answer. Only the lingering echo of his warning remains.", "Narrator", 4.5)
		else:
			state.speak("A stern echo lingers around Watchman Garrick: 'Stand firm, Rowan. The Hollow Warden stalks the northern watchtower. Time thy parry when its iron flashes, lad, else its hide turns every blow!'", "Watchman Garrick", "garrick_talk", 8.0, Vector3(-5.2, 1.9, 18.0))
	)

	var bram := _build_petrified_human(
		Vector3(6.8, 0.0, 15.6), -65.0, "Petrified Baker Bram", "statue_bram",
		"Bram the village baker, mustachioed face frozen in wide-eyed surprise while drawing a domed loaf from his outdoor hearth oven. Something bronze glints on the cobbles beside his boots.",
		"holding"
	)
	bram.set_callbacks(func(_si: Node3D, _p: Node3D, item: String) -> void:
		if state.is_victory_party():
			state.restore_all()
			state.play_sfx("party_pet", 0.75)
			state.speak("Hot sweet-berry pies and golden hearth loaves for everyone! Come have a slice, Rowan—ye saved the whole village!", "Baker Bram", "bram_party_greet", 7.2, Vector3(6.8, 1.9, 15.6))
		elif state.flags.get("portal_open", false):
			state.speak("Baker Bram's voice echoes warmly from softening stone: 'Bless the dawn, me fingers are moving again! I'll have a warm loaf waiting when ye return, Rowan!'", "Baker Bram", "bram_thaw", 7.2, Vector3(6.8, 1.9, 15.6))
		elif item == "hearth_bread":
			state.narrate("Bram already holds a solid granite loaf of his own. He does not appear peckish.", "Narrator", 5.0)
		elif item == "sun_dew_elixir":
			state.narrate("You have only one draught of Sun-Dew Elixir. Wizard Aldric in the western tower holds the key to the Sunstone Gate.", "Narrator", 6.0)
		else:
			state.speak("A rustic memory echoes around Baker Bram: 'Blimey... dropped the old bronze sun-pointer right by me boots when the frost of stone hit! Take me bread if ye need strength, Rowan.'", "Baker Bram", "bram_talk", 7.8, Vector3(6.8, 1.9, 15.6))
	)

	# Sculpted Domed Outdoor Stone Bread Oven right behind Baker Bram!
	var oven := Node3D.new()
	oven.position = Vector3(8.8, 0.0, 16.5)
	oven.rotation_degrees.y = -70.0
	add_child(oven)
	var ov_glb := Assets.instantiate("stone_bread_oven")
	if ov_glb != null:
		oven.add_child(ov_glb)
		var ov_sb := StaticBody3D.new()
		ov_sb.collision_layer = 1
		var ov_c := CollisionShape3D.new()
		var ov_b := BoxShape3D.new()
		ov_b.size = Vector3(2.0, 2.2, 2.0)
		ov_c.shape = ov_b
		ov_c.position = Vector3(0, 1.1, 0)
		ov_sb.add_child(ov_c)
		oven.add_child(ov_sb)
		var ov_l := OmniLight3D.new()
		ov_l.light_color = Color(1.0, 0.56, 0.22)
		ov_l.light_energy = 1.25
		ov_l.omni_range = 6.5
		ov_l.position = Vector3(0, 1.4, -1.25)
		oven.add_child(ov_l)
		_flicker_lights.append({"light": ov_l, "base": 1.25, "phase": 2.3})
	else:
		var ov_stone := Tex.make_material("castle_stone", Color(0.68, 0.64, 0.62), 0.92)
		oven.add_child(_make_static_box(Vector3(1.8, 1.0, 1.8), Vector3(0, 0.5, 0), ov_stone))
		oven.add_child(Sculpt._sphere(0.88, Vector3(0, 1.12, 0), ov_stone, Vector3(1.0, 0.85, 1.0)))
		oven.add_child(Sculpt._cyl(0.22, 0.26, 1.5, Vector3(0, 2.0, 0.35), ov_stone, 8))
		oven.add_child(_make_box_mesh(Vector3(0.68, 0.55, 0.16), Vector3(0, 1.18, -0.82), Sculpt._flat_mat(Color(0.08, 0.06, 0.06))))

	_build_petrified_cat(Vector3(-7.4, 0.0, 11.4))

	_spawn_item_pickup(
		Vector3(7.6, 0.0, 13.6), "bronze_gnomon", Color(0.92, 0.72, 0.30), Vector3(0.14, 0.56, 0.36),
		"You recover the Bronze Sun-Pointer! Its notched base matches the ancient Sun-Dial at the north end of the square.", true
	)

	# --- ANCIENT VILLAGE SUN-DIAL (Rune #1) ---
	var sundial := _new_inter()
	sundial.position = Vector3(0.0, 0.0, 3.2)
	sundial.display_name = "Ancient Village Sun-Dial"
	sundial.action_verb = "Examine"
	sundial.interact_range = 3.8
	sundial.lore_key = "sundial"
	sundial.setup_collider(Vector3(2.4, 2.2, 2.4), Vector3(0, 1.0, 0))
	add_child(sundial)

	var dial_mat := Tex.make_material("rune_stone", Color(0.68, 0.70, 0.78), 0.85)
	var sd_glb := Assets.instantiate("sundial_pedestal", null, {"PrimaryStone": dial_mat})
	if sd_glb != null:
		sundial.add_child(sd_glb)
	else:
		sundial.add_child(Sculpt._cyl(0.88, 0.62, 1.15, Vector3(0, 0.58, 0), dial_mat, 12))
		sundial.add_child(Sculpt._cyl(0.98, 0.98, 0.14, Vector3(0, 1.22, 0), Tex.make_material("castle_stone", Color(0.55, 0.52, 0.45), 0.7, 0.3), 16))

	var dial_solved: bool = state != null and bool(state.flags.get("sundial_solved", false))
	var gmat := Sculpt._flat_mat(Color(0.95, 0.74, 0.28), 0.25, 0.88, Color(1.0, 0.78, 0.30), 0.9)
	_sundial_gnomon_mesh = Node3D.new()
	_sundial_gnomon_mesh.position = Vector3(0, 1.30, 0)
	var gn_glb := Assets.instantiate("sundial_gnomon")
	if gn_glb != null:
		_sundial_gnomon_mesh.add_child(gn_glb)
	else:
		_sundial_gnomon_mesh.add_child(_make_box_mesh(Vector3(0.10, 0.55, 0.42), Vector3(0, 0.26, 0), gmat))
	_sundial_gnomon_mesh.visible = dial_solved
	sundial.add_child(_sundial_gnomon_mesh)

	_sundial_light = OmniLight3D.new()
	_sundial_light.light_color = Color(1.0, 0.80, 0.34)
	_sundial_light.light_energy = 2.4 if dial_solved else 0.0
	_sundial_light.omni_range = 8.0
	_sundial_light.position = Vector3(0, 2.0, 0)
	sundial.add_child(_sundial_light)

	var ss_mat := _make_ghost_mat(Color(1.0, 0.82, 0.34))
	var ss_beam := Sculpt._cyl(0.08, 0.42, 3.2, Vector3(0, 2.8, 0), ss_mat, 10)
	sundial.add_child(ss_beam)
	sundial.register_sun_sight_node(ss_beam, ss_mat)

	# Permanent radiant skyward beam once Sun-Dial is restored!
	var perm_bm := _make_ghost_mat(Color(1.0, 0.84, 0.38))
	perm_bm.albedo_color.a = 0.24
	_sundial_beam_mesh = Sculpt._cyl(0.14, 0.52, 24.0, Vector3(0, 13.5, 0), perm_bm, 12)
	_sundial_beam_mesh.visible = dial_solved
	sundial.add_child(_sundial_beam_mesh)

	sundial.set_callbacks(
		func(_si: Node3D, _p: Node3D, item: String) -> void:
			if state.flags.get("sundial_solved", false):
				state.narrate("The restored Sun-Dial hums softly, casting a pale golden shaft toward the shattered sky.", "Narrator", 4.5)
				return
			var use_gnomon: bool = item == "bronze_gnomon" or (item == "" and state.has_item("bronze_gnomon"))
			if use_gnomon:
				state.remove_item("bronze_gnomon")
				state.flags["sundial_solved"] = true
				_sundial_gnomon_mesh.visible = true
				_sundial_beam_mesh.visible = true
				_sundial_light.light_energy = 2.4
				state.add_item("rune_dawn")
				state.play_sfx("rune_slot", 0.9)
				state.narrate("Rowan slides the Bronze Sun-Pointer into the ancient dial. A shaft of pale gold splits the mist, revealing the RUNE OF DAWN! (Resonant Rune 1 of 3)", "Narrator", 7.0)
			elif item != "":
				state.narrate("That does not fit the notched brass groove at the center of the Sun-Dial.", "Narrator", 4.5)
			else:
				state.narrate("An ancient brass Sun-Dial etched with celestial runes—its central pointer has snapped away. Perhaps someone in the square dropped it when the Mask shattered.", "Narrator", 6.5),
		func(item: String) -> String:
			if state.flags.get("sundial_solved", false):
				return "Examine Restored Sun-Dial"
			if item == "bronze_gnomon" or (item == "" and state.has_item("bronze_gnomon")):
				return "Fit Bronze Sun-Pointer into Sun-Dial"
			return "Examine Ancient Sun-Dial"
	)


# ============================================================================
# NEW LANDMARK: BLACKSMITH TORIN'S FORGE & RUNED WHETSTONE (South-West)
# ============================================================================
func _build_blacksmith_forge() -> void:
	var fpos := Vector3(-11.8, 0.0, 26.8)
	var forge := Node3D.new()
	forge.position = fpos
	add_child(forge)

	var st := Tex.make_material("castle_stone", Color(0.45, 0.44, 0.48), 0.92)
	var iron := Tex.make_material("rune_stone", Color(0.18, 0.19, 0.24), 0.45, 0.80)
	var wood := Tex.make_material("dark_wood", Color(0.54, 0.40, 0.30), 0.9)

	# Sculpted Blender Stone Forge Hearth + Chimney + Bellows + Roaring GPU Hearth Flames!
	var hearth_glb := Assets.instantiate("stone_forge_hearth")
	if hearth_glb != null:
		hearth_glb.position = Vector3(-1.4, 0.0, -1.2)
		forge.add_child(hearth_glb)
		var hsb := StaticBody3D.new()
		hsb.position = Vector3(-1.4, 1.4, -1.2)
		hsb.collision_layer = 1
		var hcol := CollisionShape3D.new()
		var hbs := BoxShape3D.new()
		hbs.size = Vector3(3.2, 2.8, 2.2)
		hcol.shape = hbs
		hsb.add_child(hcol)
		forge.add_child(hsb)
	else:
		forge.add_child(_make_static_box(Vector3(3.2, 1.25, 2.2), Vector3(-1.4, 0.62, -1.2), st))
		forge.add_child(_make_static_box(Vector3(1.6, 3.8, 1.4), Vector3(-1.4, 2.8, -1.5), st))
	for hfi in range(4):
		var hfp := MeshInstance3D.new()
		var hq := QuadMesh.new()
		hq.size = Vector2(0.85, 1.15)
		hfp.mesh = hq
		hfp.position = Vector3(-1.4 + float(hfi - 1.5) * 0.22, 1.88, -0.92)
		hfp.rotation_degrees.y = float(hfi) * 45.0
		hfp.material_override = Shaders.make_fire_material(Color(1.0, 0.96, 0.68), Color(1.0, 0.48, 0.08), Color(0.92, 0.14, 0.02), float(hfi) * 1.7)
		hfp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		forge.add_child(hfp)
	var f_light := OmniLight3D.new()
	f_light.light_color = Color(1.0, 0.48, 0.18)
	f_light.light_energy = 1.9
	f_light.omni_range = 10.5
	f_light.position = Vector3(-1.4, 1.9, -0.7)
	forge.add_child(f_light)
	_flicker_lights.append({"light": f_light, "base": 1.9, "phase": 1.1})

	# Heavy Blender Iron Anvil on Oak Stump!
	var tanv := Assets.instantiate("upgrade_anvil", null, {"PrimaryStone": st})
	if tanv != null:
		tanv.position = Vector3(0.9, 0.0, 0.4)
		tanv.scale = Vector3.ONE * 0.72
		forge.add_child(tanv)
	else:
		forge.add_child(Sculpt._cyl(0.48, 0.55, 0.72, Vector3(0.9, 0.36, 0.4), wood, 10))
		forge.add_child(_make_box_mesh(Vector3(0.85, 0.32, 0.42), Vector3(0.9, 0.88, 0.4), iron))

	# Petrified Blacksmith Torin frozen mid-hammer-swing!
	var torin := _build_petrified_human(
		fpos + Vector3(0.2, 0.0, 1.5), 145.0, "Petrified Blacksmith Torin", "statue_torin",
		"Torin the village smith stands frozen with heavy hammer raised high over his anvil, braided granite beard gleaming in the forge's undying embers. His silver Runed Whetstone still rests beside the anvil!",
		"smithing"
	)
	torin.set_callbacks(func(_si: Node3D, _p: Node3D, item: String) -> void:
		if state.is_victory_party():
			state.play_sfx("party_pet", 0.72)
			state.speak("Ha-ha! No more cursed iron tonight, lad! I've traded me war-hammer for a goblet of warm cider—well struck, Rowan!", "Blacksmith Torin", "torin_party_greet", 7.4, fpos + Vector3(0.2, 1.9, 1.5))
		elif item == "whetstone":
			state.use_item_on_self("whetstone")
		else:
			state.speak("Blacksmith Torin's deep voice echoes over the embers: 'My silver runed whetstone rests right atop the anvil, lad. Hone thy blade with it—and kindle the three village beacons if ye mean to see through this cursed fog!'", "Blacksmith Torin", "torin_talk", 8.2, fpos + Vector3(0.2, 1.9, 1.5))
	)

	# Runed Whetstone Pickup (+8 permanent blade damage!)
	_spawn_item_pickup(
		fpos + Vector3(1.3, 0.35, 0.4), "whetstone", Color(0.68, 0.86, 1.0), Vector3(0.42, 0.14, 0.22),
		"You claim Torin's silver Runed Whetstone! Click it twice in your satchel (or press D-Pad Up) to permanently sharpen your sword (+8 Damage)!", true
	)


# ============================================================================
# NEW LANDMARK: VILLAGE BELLTOWER & VESPERS BELL (North-East of Square)
# ============================================================================
func _build_village_belltower() -> void:
	var bpos := Vector3(13.5, 0.0, -5.8)
	var tower := Node3D.new()
	tower.position = bpos
	add_child(tower)

	var st := Tex.make_material("castle_stone", Color(0.64, 0.66, 0.74), 0.92, 0.0, Vector3(2, 3, 1))
	var roof := Tex.make_material("slate_roof", Color(0.58, 0.62, 0.76), 0.86)
	var bronze := Sculpt._flat_mat(Color(0.86, 0.66, 0.28), 0.30, 0.88, Color(0.95, 0.75, 0.28), 0.35)

	# Carved Blender Stone Belltower + Swinging Flared Bronze Vespers Bell!
	var bt_glb := Assets.instantiate("belltower")
	if bt_glb != null:
		tower.add_child(bt_glb)
		var bsb := StaticBody3D.new()
		bsb.position = Vector3(0, 3.2, 0)
		bsb.collision_layer = 1
		var bcol := CollisionShape3D.new()
		var bbs := BoxShape3D.new()
		bbs.size = Vector3(3.8, 6.4, 3.8)
		bcol.shape = bbs
		bsb.add_child(bcol)
		tower.add_child(bsb)
	else:
		tower.add_child(_make_static_box(Vector3(3.6, 6.4, 3.6), Vector3(0, 3.2, 0), st))
		tower.add_child(Sculpt._cyl(0.12, 2.85, 3.8, Vector3(0, 11.1, 0), roof, 4))

	_bell_pivot = Node3D.new()
	_bell_pivot.position = Vector3(0.0, 8.95, 0.0)
	tower.add_child(_bell_pivot)
	var bell_glb := Assets.instantiate("vespers_bell")
	if bell_glb != null:
		_bell_pivot.add_child(bell_glb)
	else:
		_bell_pivot.add_child(Sculpt._cyl(0.32, 0.72, 1.15, Vector3(0, -0.72, 0), bronze, 12))

	# Spectral Ravens bursting into the twilight sky when bell tolls!
	_ravens_particles = CPUParticles3D.new()
	_ravens_particles.emitting = false
	_ravens_particles.one_shot = true
	_ravens_particles.amount = 14
	_ravens_particles.lifetime = 3.2
	_ravens_particles.explosiveness = 0.85
	_ravens_particles.direction = Vector3(-0.3, 1.0, -0.4)
	_ravens_particles.spread = 55.0
	_ravens_particles.initial_velocity_min = 4.5
	_ravens_particles.initial_velocity_max = 8.5
	_ravens_particles.gravity = Vector3(0, 0.4, 0)
	var rm := BoxMesh.new()
	rm.size = Vector3(0.55, 0.06, 0.22)
	rm.material = Sculpt._flat_mat(Color(0.10, 0.09, 0.16), 0.7, 0.0, Color(0.42, 0.34, 0.72), 1.4)
	_ravens_particles.mesh = rm
	_ravens_particles.position = Vector3(0, 9.2, 0)
	tower.add_child(_ravens_particles)

	var rope := _new_inter()
	rope.position = bpos + Vector3(-2.1, 0.0, 0.6)
	rope.display_name = "Vespers Bell Rope"
	rope.action_verb = "Ring"
	rope.interact_range = 3.6
	rope.lore_key = "belltower"
	rope.setup_collider(Vector3(1.6, 2.4, 1.6), Vector3(0, 1.2, 0))
	add_child(rope)
	rope.add_child(Sculpt._cyl(0.05, 0.05, 3.6, Vector3(0, 1.8, 0), Tex.make_material("dark_wood", Color(0.8, 0.72, 0.56))))

	rope.set_callbacks(func(_si: Node3D, _p: Node3D, _item: String) -> void:
		_bell_swing_energy = 0.52
		state.flags["bell_rung"] = true
		state.bell_stun_timer = 6.5
		state.play_sfx("bell_toll", 0.96, 0.02)
		state.shake_camera(0.30)
		_ravens_particles.restart()
		_ravens_particles.emitting = true
		state.narrate(
			"BONGGG! The ancient Vespers Bell booms across the mist! Spectral ravens wheel from the spire, and the Bramble Spriggans in the ruins reel in disoriented terror!",
			"Narrator", 7.0
		)
	)


# ============================================================================
# NEW LANDMARK: THE WISHING WELL OF ECHOES (South-East Orchard)
# ============================================================================
func _build_wishing_well() -> void:
	var wpos := Vector3(14.5, 0.0, 26.8)
	var well := _new_inter()
	well.position = wpos
	well.display_name = "Wishing Well of Echoes"
	well.action_verb = "Toss Coin into"
	well.interact_range = 3.8
	well.lore_key = "wishing_well"
	well.setup_collider(Vector3(2.4, 2.6, 2.4), Vector3(0, 1.2, 0))
	add_child(well)

	var st := Tex.make_material("castle_stone", Color(0.68, 0.74, 0.78), 0.9)
	var wood := Tex.make_material("dark_wood", Color(0.62, 0.48, 0.36), 0.9)
	var roof_m := Tex.make_material("slate_roof", Color(0.56, 0.64, 0.74), 0.88)

	var ww_glb := Assets.instantiate("wishing_well")
	if ww_glb != null:
		well.add_child(ww_glb)
	else:
		well.add_child(Sculpt._cyl(1.15, 1.28, 1.05, Vector3(0, 0.52, 0), st, 10))
	well.add_child(Sculpt._cyl(0.92, 0.92, 0.08, Vector3(0, 0.94, 0), Shaders.make_water_material(Color(0.08, 0.32, 0.28), Color(0.26, 0.82, 0.62)), 14))

	var wl := OmniLight3D.new()
	wl.light_color = Color(0.36, 0.94, 0.70)
	wl.light_energy = 1.4
	wl.omni_range = 7.5
	wl.position = Vector3(0, 1.6, 0)
	well.add_child(wl)

	var wish_sparks := CPUParticles3D.new()
	wish_sparks.emitting = false
	wish_sparks.one_shot = true
	wish_sparks.amount = 28
	wish_sparks.lifetime = 1.4
	wish_sparks.explosiveness = 0.85
	wish_sparks.direction = Vector3(0, 1, 0)
	wish_sparks.spread = 45.0
	wish_sparks.initial_velocity_min = 2.0
	wish_sparks.initial_velocity_max = 4.6
	var wm := SphereMesh.new()
	wm.radius = 0.06
	wm.height = 0.12
	wm.material = Sculpt._flat_mat(Color(1.0, 0.90, 0.45), 0.2, 0.0, Color(0.5, 1.0, 0.75), 2.8)
	wish_sparks.mesh = wm
	wish_sparks.position = Vector3(0, 1.1, 0)
	well.add_child(wish_sparks)

	well.set_callbacks(
		func(_si: Node3D, _p: Node3D, _item: String) -> void:
			if not state.spend_coin():
				state.narrate("You peer into the shimmering green waters of the Wishing Well. It whispers: 'Offer one Ancient Gold piece from the brook or ruins, traveler, and receive a boon.'", "Wishing Well", 6.5)
				return
			state.wishes_made += 1
			state.flags["wished_in_well"] = true
			state.play_sfx("wish_chime", 0.95)
			wish_sparks.restart()
			wish_sparks.emitting = true
			var roll: int = state.wishes_made % 3
			if roll == 1:
				state.grant_speed_blessing(35.0)
				state.speak("Your gold coin splashes in emerald light! The well bestows the WIND-STEP BLESSING—Rowan runs swiftly with a golden aura for 35 seconds!", "Wishing Well", "well_wish_1", 7.0)
			elif roll == 2:
				state.add_item("hearth_tonic")
				state.speak("A warm crimson Vial of Hearth Tonic rises gently from the well's foam and slips into your satchel!", "Wishing Well", "well_wish_2", 6.5)
			else:
				state.restore_all()
				state.speak("A soft ancient voice echoes from the depths: 'Seek the starlight runes behind the Watermill wheel, and the fairy mushrooms in the northern pines...'", "Wishing Well", "well_wish_3", 7.5),
		func(_item: String) -> String:
			if state.coins > 0:
				return "Toss 1 Gold Coin into Wishing Well (Have %d)" % state.coins
			return "Peer into Wishing Well of Echoes (Needs 1 Gold)"
	)


# ============================================================================
# NEW SECRET: THE MOONLIT FAIRY RING (North-East Pine Grove)
# ============================================================================
func _build_moonlit_fairy_ring() -> void:
	var fpos := Vector3(14.5, 0.0, -24.5)
	var ring := _new_inter()
	ring.position = fpos
	ring.display_name = "Moonlit Fairy Ring"
	ring.action_verb = "Step into"
	ring.interact_range = 4.2
	ring.lore_key = "fairy_ring"
	ring.setup_collider(Vector3(4.2, 1.8, 4.2), Vector3(0, 0.8, 0))
	add_child(ring)

	var stem_m := Sculpt._flat_mat(Color(0.86, 0.84, 0.92), 0.8)
	var cap_a := Sculpt._flat_mat(Color(0.68, 0.44, 1.0), 0.35, 0.0, Color(0.62, 0.38, 1.0), 2.2)
	var cap_b := Sculpt._flat_mat(Color(0.36, 0.88, 1.0), 0.35, 0.0, Color(0.32, 0.84, 1.0), 2.2)
	for i in range(10):
		var a := float(i) * TAU / 10.0
		var mp := Vector3(cos(a) * 2.15, 0.0, sin(a) * 2.15)
		var m_col := Color(0.64, 0.42, 1.0) if i % 2 == 0 else Color(0.32, 0.86, 1.0)
		var mush := Assets.instantiate("glowing_mushroom", null, {
			"CapGlow": {"albedo": m_col, "emit": m_col, "emit_pow": 1.15}
		})
		if mush != null:
			mush.position = mp
			mush.rotation.y = a
			mush.scale = Vector3.ONE * (0.95 if i % 2 == 0 else 1.15)
			ring.add_child(mush)
		else:
			ring.add_child(Sculpt._cyl(0.08, 0.11, 0.34, mp + Vector3(0, 0.17, 0), stem_m, 7))
			ring.add_child(Sculpt._sphere(0.24, mp + Vector3(0, 0.36, 0), cap_a if i % 2 == 0 else cap_b, Vector3(1.1, 0.55, 1.1)))

	var fl := OmniLight3D.new()
	fl.light_color = Color(0.68, 0.52, 1.0)
	fl.light_energy = 2.0
	fl.omni_range = 9.5
	fl.position = Vector3(0, 1.2, 0)
	ring.add_child(fl)

	var fp := CPUParticles3D.new()
	fp.amount = 30
	fp.lifetime = 2.6
	fp.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fp.emission_ring_radius = 2.0
	fp.gravity = Vector3(0, 0.45, 0)
	var sp := SphereMesh.new()
	sp.radius = 0.055
	sp.height = 0.11
	sp.material = cap_b
	fp.mesh = sp
	fp.position = Vector3(0, 0.3, 0)
	ring.add_child(fp)

	ring.set_callbacks(func(_si: Node3D, _p: Node3D, _item: String) -> void:
		state.flags["fairy_ring_found"] = true
		state.restore_all()
		state.play_sfx("wish_chime", 0.92)
		if not state.flags.get("fairy_gold_given", false):
			state.flags["fairy_gold_given"] = true
			state.add_coins(3)
			state.speak("Violet fireflies spiral around Rowan as invisible harp strings laugh in the pines! Your Sun-Shard brims with full magic, and 3 fairy-touched Gold Coins chime into your pouch!", "Moonlit Fairies", "fae_ring_2", 7.5)
		else:
			state.speak("The Moonlit Fairy Ring hums warmly beneath your boots, restoring Rowan's vigor and Sun-Shard radiance.", "Moonlit Fairies", "fae_ring_1", 5.5)
	)


func _build_petrified_human(pos: Vector3, rot_y: float, title: String, lkey: String, text: String, pose: String) -> Node3D:
	var party_alive: bool = state != null and state.is_victory_party()
	var inter := _new_inter()
	inter.position = pos
	inter.rotation_degrees.y = rot_y
	inter.display_name = title.replace("Petrified ", "") if party_alive else title
	inter.action_verb = "Celebrate with" if party_alive else "Examine"
	inter.interact_range = 3.8
	inter.examine_text = text
	inter.lore_key = lkey
	inter.setup_collider(Vector3(1.5, 2.2, 1.5), Vector3(0, 1.0, 0))
	add_child(inter)

	if party_alive:
		var live_col := Color(0.18, 0.34, 0.62) if pose == "pointing" else (Color(0.84, 0.78, 0.66) if pose == "holding" else Color(0.56, 0.28, 0.16))
		var live_mat := Tex.make_material("cloth_weave", live_col, 0.84)
		var live_vis := Sculpt.build_npc_sculpture(live_mat, pose, true, false)
		inter.add_child(live_vis)
		_party_dancers.append(live_vis)
		return inter

	var stone_mat := Tex.make_material("petrified_stone", Color(0.86, 0.90, 0.96), 0.86)
	inter.add_child(Sculpt.build_npc_sculpture(stone_mat, pose, false, false))
	var ghost_mat := _make_ghost_mat(Color(0.55, 0.88, 1.0))
	var echo := Sculpt.build_npc_sculpture(ghost_mat, pose, false, true)
	echo.position = Vector3(0.0, 0.12, -0.22)
	echo.scale = Vector3.ONE * 1.06
	inter.add_child(echo)
	inter.register_sun_sight_node(echo, ghost_mat)

	# Golden thawing sparkles that awaken once the Sunstone Gate opens!
	var thaw := CPUParticles3D.new()
	thaw.emitting = false
	thaw.amount = 14
	thaw.lifetime = 1.6
	thaw.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	thaw.emission_ring_radius = 0.65
	thaw.gravity = Vector3(0, 0.9, 0)
	var tsp := SphereMesh.new()
	tsp.radius = 0.045
	tsp.height = 0.09
	tsp.material = Sculpt._flat_mat(Color(1.0, 0.90, 0.48), 0.2, 0.0, Color(1.0, 0.80, 0.28), 2.5)
	thaw.mesh = tsp
	thaw.position = Vector3(0, 0.5, 0)
	inter.add_child(thaw)
	_thaw_emitters.append(thaw)
	return inter


func _build_petrified_cat(pos: Vector3) -> void:
	var party_alive: bool = state != null and state.is_victory_party()
	var inter := _new_inter()
	inter.position = pos
	inter.display_name = "Purring Ginger Village Cat" if party_alive else "Petrified Village Cat"
	inter.action_verb = "Pet" if party_alive else "Examine"
	inter.interact_range = 3.4
	inter.lore_key = "statue_cat"
	inter.examine_text = "Even the tavern mouser was caught mid-pounce atop an oak barrel, stone ears perked and paws stretched toward a frozen granite moth. Whatever shattered the Mask spared neither crown nor creature."
	inter.setup_collider(Vector3(1.3, 1.6, 1.3), Vector3(0, 0.8, 0))
	add_child(inter)

	inter.add_child(Sculpt._cyl(0.44, 0.44, 0.92, Vector3(0, 0.46, 0), Tex.make_material("dark_wood"), 12))
	var sm := Sculpt._flat_mat(Color(0.92, 0.52, 0.20), 0.78) if party_alive else Tex.make_material("petrified_stone", Color(0.84, 0.88, 0.94))
	var cat := Sculpt.build_cat_sculpture(sm)
	cat.position = Vector3(0, 1.06, 0)
	cat.rotation_degrees = Vector3(-6, 25, 0) if party_alive else Vector3(-16, 25, 0)
	inter.add_child(cat)
	if party_alive:
		_party_dancers.append(cat)
		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			state.play_sfx("animal_cat_meow", 0.96, 0.06)
			state.play_sfx("party_pet", 0.50)
			state.narrate("Mrrrow! The ginger tavern mouser leaps off the barrel in joy and purrs loudly against Rowan's boots!", "Village Cat", 4.5, pos + Vector3(0, 1.4, 0))
		)
		return

	var gm := _make_ghost_mat(Color(1.0, 0.90, 0.55))
	var moth := _make_box_mesh(Vector3(0.22, 0.05, 0.14), Vector3(0.14, 1.68, -0.35), gm)
	inter.add_child(moth)
	inter.register_sun_sight_node(moth, gm)


# ============================================================================
# 3. WIZARD ALDRIC'S TOWER, CAULDRON & UN-PETRIFICATION (West)
# ============================================================================
func _build_wizards_cottage() -> void:
	var wiz_pos := Vector3(-28.0, 0.0, 5.5)
	var stone := Tex.make_material("castle_stone", Color(0.70, 0.68, 0.80), 0.9, 0.0, Vector3(2.5, 2.5, 1))
	var roof := Tex.make_material("slate_roof", Color(0.55, 0.48, 0.72), 0.85)
	var stained := Tex.make_material("stained_glass", Color.WHITE, 0.25, 0.1, Vector3.ONE, false, 0.3)
	stained.emission_enabled = true
	stained.emission = Color(0.68, 0.48, 1.0)
	stained.emission_energy_multiplier = 1.6

	var tower_root := Node3D.new()
	tower_root.position = wiz_pos
	add_child(tower_root)

	var t_body := StaticBody3D.new()
	t_body.collision_layer = 1
	var t_col := CollisionShape3D.new()
	var tc_s := CylinderShape3D.new()
	tc_s.radius = 3.2
	tc_s.height = 8.0
	t_col.shape = tc_s
	t_col.position = Vector3(0, 4.0, 0)
	t_body.add_child(t_col)
	tower_root.add_child(t_body)

	var wt_glb := Assets.instantiate("wizard_tower")
	if wt_glb != null:
		tower_root.add_child(wt_glb)
	else:
		tower_root.add_child(Sculpt._cyl(2.8, 3.25, 7.6, Vector3(0, 3.8, 0), stone, 16))
		tower_root.add_child(Sculpt._cyl(0.08, 3.85, 5.0, Vector3(0, 9.8, 0), roof, 16))

	var tlight := OmniLight3D.new()
	tlight.light_color = Color(0.68, 0.45, 1.0)
	tlight.light_energy = 1.85
	tlight.omni_range = 12.5
	tlight.position = Vector3(4.0, 4.2, 0.5)
	tower_root.add_child(tlight)

	var grimoire := _new_inter()
	grimoire.position = Vector3(-20.8, 0.0, 9.2)
	grimoire.display_name = "Aldric's Open Grimoire"
	grimoire.action_verb = "Read"
	grimoire.interact_range = 3.5
	grimoire.lore_key = "grimoire"
	grimoire.examine_text = "Aldric's trembling ink reads: 'SUN-DEW ELIXIR — Steep ONE Mooncap Mushroom (from the misty eastern brook) with ONE Golden Sun-Herb (by the mossy stones north of this garden) in the cauldron. One draught shatters the Curse of Stone.'"
	grimoire.setup_collider(Vector3(1.4, 1.8, 1.4), Vector3(0, 0.9, 0))
	add_child(grimoire)
	var lec_glb := Assets.instantiate("grimoire_lectern")
	if lec_glb != null:
		grimoire.add_child(lec_glb)
	else:
		grimoire.add_child(_make_box_mesh(Vector3(0.42, 1.15, 0.42), Vector3(0, 0.58, 0), stone))

	var cauldron := _new_inter()
	cauldron.position = Vector3(-22.2, 0.0, 5.8)
	cauldron.display_name = "Bubbling Alchemy Cauldron"
	cauldron.action_verb = "Inspect"
	cauldron.interact_range = 3.8
	cauldron.lore_key = "cauldron"
	cauldron.setup_collider(Vector3(2.2, 1.8, 2.2), Vector3(0, 0.85, 0))
	add_child(cauldron)

	var cauld_glb := Assets.instantiate("alchemy_cauldron")
	if cauld_glb != null:
		cauldron.add_child(cauld_glb)
	else:
		var iron := Tex.make_material("castle_stone", Color(0.18, 0.19, 0.23), 0.55, 0.75)
		cauldron.add_child(Sculpt._sphere(0.82, Vector3(0, 0.68, 0), iron, Vector3(1.0, 0.78, 1.0)))
	var br_mat := Sculpt._flat_mat(Color(0.28, 0.85, 0.55), 0.2, 0.0, Color(0.24, 0.82, 0.52), 1.65)
	br_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cauldron_brew = Sculpt._cyl(0.68, 0.68, 0.08, Vector3(0, 1.06, 0), br_mat, 14)
	cauldron.add_child(_cauldron_brew)

	_cauldron_light = OmniLight3D.new()
	_cauldron_light.light_color = Color(0.32, 0.92, 0.56)
	_cauldron_light.light_energy = 1.9
	_cauldron_light.omni_range = 7.5
	_cauldron_light.position = Vector3(0, 1.5, 0)
	cauldron.add_child(_cauldron_light)

	_cauldron_steam = CPUParticles3D.new()
	_cauldron_steam.amount = 20
	_cauldron_steam.lifetime = 1.6
	_cauldron_steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_cauldron_steam.emission_sphere_radius = 0.45
	_cauldron_steam.gravity = Vector3(0, 0.9, 0)
	var stm := SphereMesh.new()
	stm.radius = 0.07
	stm.height = 0.14
	stm.material = br_mat
	_cauldron_steam.mesh = stm
	_cauldron_steam.position = Vector3(0, 1.12, 0)
	cauldron.add_child(_cauldron_steam)

	cauldron.set_callbacks(
		func(_si: Node3D, _p: Node3D, item: String) -> void:
			if state.flags.get("elixir_brewed", false):
				state.narrate("The cauldron simmers gently with golden residue—its Sun-Dew Elixir has already been drawn.", "Narrator", 5.0)
				return
			var added_any := false
			var try_items: Array[String] = []
			if item in ["mooncap", "sun_herb"]:
				try_items.append(item)
			elif item == "":
				if state.has_item("mooncap"):
					try_items.append("mooncap")
				if state.has_item("sun_herb"):
					try_items.append("sun_herb")
			elif item != "":
				state.narrate("Better not drop that in the cauldron—check Aldric's Grimoire for the Sun-Dew Elixir recipe!", "Narrator", 5.0)
				return
			for herb in try_items:
				if not state.flags.get("cauldron_" + herb, false) and state.remove_item(herb):
					state.flags["cauldron_" + herb] = true
					added_any = true
			var has_m := bool(state.flags.get("cauldron_mooncap", false))
			var has_s := bool(state.flags.get("cauldron_sun_herb", false))
			if has_m and has_s:
				state.flags["elixir_brewed"] = true
				state.add_item("sun_dew_elixir")
				state.play_sfx("cauldron", 0.95)
				br_mat.albedo_color = Color(1.0, 0.86, 0.36)
				br_mat.emission = Color(1.0, 0.78, 0.24)
				_cauldron_light.light_color = Color(1.0, 0.82, 0.32)
				state.narrate("Emerald steam turns blinding gold! Rowan bottles the glowing SUN-DEW ELIXIR. Use it upon Petrified Wizard Aldric to shatter his stone curse!", "Narrator", 7.5)
			elif added_any:
				state.play_sfx("cauldron", 0.8)
				var need := "Golden Sun-Herb (by the mossy stones north of here)" if has_m else "Mooncap Mushroom (beside the eastern Watermill brook)"
				state.narrate("The cauldron hisses with bright sparks! One reagent steeped—still needs a %s." % need, "Narrator", 6.5)
			else:
				var status := " Mooncap Mushroom is steeping; still needs Golden Sun-Herb." if has_m else (" Golden Sun-Herb is steeping; still needs Mooncap Mushroom from the eastern brook." if has_s else " Check Aldric's Grimoire nearby—it requires a Mooncap Mushroom and a Golden Sun-Herb.")
				state.narrate("Aldric's iron cauldron still boils over enchanted embers." + status, "Narrator", 6.5),
		func(item: String) -> String:
			if state.flags.get("elixir_brewed", false):
				return "Examine Golden Cauldron"
			if item in ["mooncap", "sun_herb"]:
				return "Add %s to Cauldron" % String(state.get_item_def(item).get("name", item))
			if item == "" and (state.has_item("mooncap") or state.has_item("sun_herb")):
				return "Brew Ingredients in Cauldron"
			return "Inspect Alchemy Cauldron"
	)

	# --- SCULPTED PETRIFIED -> LIVING WIZARD ALDRIC (EXPRESSIVE BEARDED FACE & CROOKED HAT!) ---
	var aldric := _new_inter()
	aldric.position = Vector3(-23.2, 0.0, 2.5)
	aldric.rotation_degrees.y = -75.0
	aldric.display_name = "Petrified Wizard Aldric"
	aldric.action_verb = "Examine"
	aldric.interact_range = 3.8
	aldric.lore_key = "aldric"
	aldric.setup_collider(Vector3(1.7, 2.6, 1.7), Vector3(0, 1.2, 0))
	add_child(aldric)

	var stone_mat := Tex.make_material("petrified_stone", Color(0.84, 0.88, 0.96), 0.86)
	_aldric_stone_visual = Sculpt.build_npc_sculpture(stone_mat, "casting", false, false)
	aldric.add_child(_aldric_stone_visual)

	var robe_mat := Tex.make_material("star_velvet", Color.WHITE, 0.74, 0.0, Vector3(2.2, 2.2, 1.0), false, 0.45)
	_aldric_living_visual = Sculpt.build_npc_sculpture(robe_mat, "casting", true, false)
	if _aldric_living_visual.has_meta("head"):
		var ah: Node3D = _aldric_living_visual.get_meta("head")
		if ah != null and ah.has_meta("eyelids"):
			_aldric_eyelids = ah.get_meta("eyelids")
	var sgmat := Sculpt._flat_mat(Color(1.0, 0.88, 0.45), 0.2, 0.0, Color(1.0, 0.76, 0.25), 3.0)
	sgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aldric_living_visual.add_child(Sculpt._sphere(0.16, Vector3(0.42, 2.38, -0.46), sgmat))
	var wiz_light := OmniLight3D.new()
	wiz_light.light_color = Color(1.0, 0.82, 0.42)
	wiz_light.light_energy = 1.9
	wiz_light.omni_range = 8.0
	wiz_light.position = Vector3(0.42, 2.2, -0.46)
	_aldric_living_visual.add_child(wiz_light)
	_aldric_living_visual.visible = state != null and (bool(state.flags.get("aldric_restored", false)) or state.is_victory_party())
	_aldric_stone_visual.visible = not _aldric_living_visual.visible
	if _aldric_living_visual.visible:
		aldric.display_name = "Wizard Aldric"
		aldric.action_verb = "Celebrate with" if (state != null and state.is_victory_party()) else "Speak with"
	aldric.add_child(_aldric_living_visual)

	_aldric_burst = CPUParticles3D.new()
	_aldric_burst.emitting = false
	_aldric_burst.one_shot = true
	_aldric_burst.amount = 52
	_aldric_burst.lifetime = 1.5
	_aldric_burst.explosiveness = 0.88
	_aldric_burst.direction = Vector3(0, 1, 0)
	_aldric_burst.spread = 85.0
	_aldric_burst.initial_velocity_min = 2.5
	_aldric_burst.initial_velocity_max = 6.4
	_aldric_burst.gravity = Vector3(0, -4.5, 0)
	var psp := SphereMesh.new()
	psp.radius = 0.085
	psp.height = 0.17
	psp.material = sgmat
	_aldric_burst.mesh = psp
	_aldric_burst.position = Vector3(0, 1.3, 0)
	aldric.add_child(_aldric_burst)

	var ghost_mat := _make_ghost_mat(Color(0.86, 0.65, 1.0))
	var echo := Sculpt.build_npc_sculpture(ghost_mat, "casting", false, true)
	echo.position = Vector3(0, 0.14, -0.25)
	echo.scale = Vector3.ONE * 1.07
	aldric.add_child(echo)
	aldric.register_sun_sight_node(echo, ghost_mat)

	aldric.set_callbacks(
		func(self_inter: Node3D, _p: Node3D, item: String) -> void:
			if state.is_victory_party():
				state.restore_all()
				state.play_sfx("party_pet", 0.78)
				state.speak("Every stone soul in Solmere walks and laughs again, and even the shadowed spriggans have turned into playful woodland creatures! Go visit every realm, lad—they are all celebrating in thy honour!", "Wizard Aldric", "aldric_party_talk", 9.0, Vector3(-23.2, 2.0, 2.5))
				return
			if state.flags.get("aldric_restored", false):
				state.restore_all()
				state.play_sfx("fountain", 0.7)
				var intro_txt := "The Sunstone Gate stands wide, young Rowan! Step into the starlight and brave the realms beyond Solmere." if state.flags.get("portal_open", false) else "Ah, young Rowan! Come close to the warmth, lad. The Sun-Shard burns bright in thy keeping."
				var intro_v := "aldric_ch1_portal" if state.flags.get("portal_open", false) else "aldric_ch1_greet"
				var opts := [
					{"label": "What befell the Vale of Solmere?", "reply": "When the Mask of Eternity shattered above the High Castle, a wave of dead granite rolled through this valley. Only the fallen Sun-Shard at thy homestead spared thee from stone.", "voice": "aldric_ch1_opt_lore"},
					{"label": "Tell me of the Beast in the Western Woods.", "reply": "Aurelion, the Stag-Wraith! Once guardian of these pines, now driven mad by the eclipse. Raise thy buckler at the flash of his antlers to break his stance, and claim his woodland charm.", "voice": "aldric_ch1_opt_beast"},
					{"label": "What secrets lie hidden in the Vale?", "reply": "Three Singing Stones slumber east of the belltower—study the rings carved into their height. Remember too: two ancient vaults in Solmere will only open once thou returnest with relics from realms far beyond the gate.", "voice": "aldric_ch1_opt_secrets"},
					{"label": "I am stuck — lend me thy counsel. [Hint]", "kind": "hint"},
					{"label": "Farewell, Master Aldric.", "kind": "bye", "reply": "May the last ember of Solmere watch over thy steel, lad.", "voice": "aldric_ch1_bye"},
				]
				state.open_npc_dialogue("Wizard Aldric", intro_txt, intro_v, opts, Vector3(-23.2, 2.0, 2.5))
				return
			var use_elixir: bool = item == "sun_dew_elixir" or (item == "" and state.has_item("sun_dew_elixir"))
			if use_elixir:
				state.remove_item("sun_dew_elixir")
				state.flags["aldric_restored"] = true
				self_inter.display_name = "Wizard Aldric"
				self_inter.action_verb = "Speak with"
				_aldric_stone_visual.visible = false
				_aldric_living_visual.visible = true
				_aldric_burst.restart()
				_aldric_burst.emitting = true
				state.restore_all()
				state.add_item("rune_light")
				state.play_sfx("unpetrify", 1.0)
				state.shake_camera(0.28)
				state.speak("By the shattered Sun! Thou hast broken the granite curse, Rowan! Take my Rune of Light, and mend the northern Sunstone Gate before Malakor's shadow swallows the High Castle!", "Wizard Aldric", "aldric_ch1_awaken", 9.0, Vector3(-23.2, 2.0, 2.5))
			else:
				state.speak("Rowan... hear mine echo through the granite... My grimoire lies open by the cauldron. Brew the Sun-Dew, lest the dark take all!", "Wizard Aldric", "aldric_petrified_greet", 8.0, Vector3(-23.2, 2.0, 2.5)),
		func(item: String) -> String:
			if state.flags.get("aldric_restored", false):
				return "Speak with Wizard Aldric"
			if item == "sun_dew_elixir" or (item == "" and state.has_item("sun_dew_elixir")):
				return "Pour Sun-Dew Elixir on Petrified Aldric"
			return "Examine Petrified Wizard Aldric"
	)

	var stone_ring_pos := Vector3(-19.5, 0.0, -4.5)
	for i in range(4):
		var a := float(i) * PI * 0.5 + 0.4
		var menhir := Assets.instantiate("standing_stone")
		if menhir != null:
			menhir.position = stone_ring_pos + Vector3(cos(a) * 2.5, 0.0, sin(a) * 2.5)
			menhir.rotation_degrees.y = rad_to_deg(a)
			menhir.scale = Vector3(0.95, 1.0 + (i % 2) * 0.25, 0.95)
			add_child(menhir)
		else:
			var p_stone := _make_static_box(Vector3(0.75, 2.6 + (i % 2) * 0.7, 0.55), stone_ring_pos + Vector3(cos(a) * 2.5, 1.3, sin(a) * 2.5), Tex.make_material("rune_stone"))
			p_stone.rotation_degrees.y = rad_to_deg(a)
			add_child(p_stone)

	_spawn_item_pickup(
		stone_ring_pos, "sun_herb", Color(1.0, 0.84, 0.28), Vector3(0.32, 0.52, 0.32),
		"You pluck a glowing Golden Sun-Herb! Its petals hum softly—one of the two reagents for Aldric's Sun-Dew Elixir.", true
	)


# ============================================================================
# 4. OLD WATERMILL, SPLASHING WHEEL & KIERAN'S SECRET CACHE (East)
# ============================================================================
func _build_watermill_and_secret_cache() -> void:
	var brook := MeshInstance3D.new()
	var bq := PlaneMesh.new()
	bq.size = Vector2(6.5, 86.0)
	bq.subdivide_width = 8
	bq.subdivide_depth = 32
	brook.mesh = bq
	brook.position = Vector3(21.5, 0.05, 8.0)
	brook.material_override = Shaders.make_water_material()
	add_child(brook)

	var bridge_mat := Tex.make_material("castle_stone", Color(0.76, 0.78, 0.84), 0.9)
	var br_glb := Assets.instantiate("stone_arch_bridge")
	if br_glb != null:
		br_glb.position = Vector3(21.5, 0.0, 10.5)
		add_child(br_glb)
		var bsb := StaticBody3D.new()
		bsb.position = Vector3(21.5, 0.16, 10.5)
		bsb.collision_layer = 1
		var bc := CollisionShape3D.new()
		var bbs := BoxShape3D.new()
		bbs.size = Vector3(9.2, 0.30, 4.0)
		bc.shape = bbs
		bsb.add_child(bc)
		add_child(bsb)
	else:
		add_child(_make_static_box(Vector3(9.0, 0.24, 4.0), Vector3(21.5, 0.14, 10.5), bridge_mat))
		add_child(_make_static_box(Vector3(9.0, 0.85, 0.32), Vector3(21.5, 0.56, 8.6), bridge_mat))
		add_child(_make_static_box(Vector3(9.0, 0.85, 0.32), Vector3(21.5, 0.56, 12.4), bridge_mat))

	_build_cottage(Vector3(29.0, 0.0, 15.0), -90.0, Vector3(6.8, 4.4, 6.2), true)

	_waterwheel = Node3D.new()
	_waterwheel.position = Vector3(25.2, 2.0, 15.0)
	add_child(_waterwheel)
	var ww_wheel := Assets.instantiate("waterwheel")
	if ww_wheel != null:
		_waterwheel.add_child(ww_wheel)
	else:
		var wood := Tex.make_material("dark_wood", Color(0.68, 0.56, 0.44), 0.9)
		for i in range(8):
			var spoke := _make_box_mesh(Vector3(0.48, 3.90, 0.18), Vector3.ZERO, wood)
			spoke.rotation_degrees.x = i * 22.5
			_waterwheel.add_child(spoke)

	# Waterwheel spray splash particles!
	var splash := CPUParticles3D.new()
	splash.position = Vector3(24.7, 0.35, 15.0)
	splash.amount = 18
	splash.lifetime = 0.9
	splash.direction = Vector3(-0.4, 0.9, 0.4)
	splash.spread = 45.0
	splash.initial_velocity_min = 1.2
	splash.initial_velocity_max = 2.6
	splash.gravity = Vector3(0, -6.0, 0)
	var sm_sp := SphereMesh.new()
	sm_sp.radius = 0.06
	sm_sp.height = 0.12
	sm_sp.material = Sculpt._flat_mat(Color(0.70, 0.86, 0.94), 0.2, 0.0, Color(0.45, 0.72, 0.86), 0.6)
	splash.mesh = sm_sp
	add_child(splash)

	_spawn_item_pickup(
		Vector3(17.8, 0.0, 5.2), "mooncap", Color(0.45, 0.58, 1.0), Vector3(0.38, 0.42, 0.38),
		"You gather a luminescent Mooncap Mushroom from the damp mossy bank! Ideal for Aldric's alchemy cauldron.", true
	)
	_spawn_coin_cache(Vector3(24.5, 0.0, 7.0), 3)
	_spawn_coin_cache(Vector3(17.2, 0.0, 15.8), 3)
	_spawn_coin_cache(Vector3(16.8, 0.0, 29.8), 2)

	var trail_spots: Array[Vector3] = [Vector3(28.5, 0.0, 20.0), Vector3(32.5, 0.0, 21.0), Vector3(36.0, 0.0, 19.5)]
	for ts in trail_spots:
		var marker := _new_inter()
		marker.position = ts
		add_child(marker)
		var gmat := _make_ghost_mat(Color(0.46, 0.86, 1.0))
		var rune_disc := Sculpt._cyl(0.55, 0.55, 0.06, Vector3(0, 0.08, 0), gmat, 12)
		marker.add_child(rune_disc)
		marker.register_sun_sight_node(rune_disc, gmat)

	for bspec in [
		[Vector3(36.0, 0.0, 14.5), 1.85, 18.0],
		[Vector3(41.2, 0.0, 18.8), 2.10, 115.0],
		[Vector3(37.2, 0.0, 23.2), 1.80, 240.0],
	]:
		var b_glb := Assets.instantiate("moss_boulder")
		if b_glb != null:
			b_glb.position = bspec[0]
			b_glb.scale = Vector3.ONE * float(bspec[1])
			b_glb.rotation_degrees.y = float(bspec[2])
			add_child(b_glb)
			var bcol := StaticBody3D.new()
			bcol.position = (bspec[0] as Vector3) + Vector3(0, 1.5, 0)
			bcol.collision_layer = 1
			var cs := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(3.2, 3.0, 3.0)
			cs.shape = bx
			bcol.add_child(cs)
			add_child(bcol)
		else:
			var boulder_mat := Tex.make_material("castle_stone", Color(0.38, 0.44, 0.46), 0.95)
			add_child(_make_static_box(Vector3(3.4, 3.2, 3.2), (bspec[0] as Vector3) + Vector3(0, 1.6, 0), boulder_mat))

	var chest := _new_inter()
	chest.position = Vector3(37.6, 0.0, 18.8)
	chest.rotation_degrees.y = -90.0
	chest.display_name = "Ancient Starlight Coffer"
	chest.action_verb = "Open"
	chest.interact_range = 3.6
	chest.lore_key = "kieran_blade"
	chest.setup_collider(Vector3(1.9, 1.8, 1.6), Vector3(0, 0.8, 0))
	add_child(chest)

	var k_found: bool = state != null and bool(state.flags.get("kieran_blade_found", false))
	_secret_chest_lid = Node3D.new()
	_secret_chest_lid.position = Vector3(0, 0.68, 0.42)
	var tc_glb := Assets.instantiate("treasure_chest", null, {
		"AccentGold": {"albedo": Color(0.92, 0.84, 0.52), "emit": Color(0.42, 0.84, 1.0), "emit_pow": 0.45}
	})
	if tc_glb != null:
		tc_glb.scale = Vector3.ONE * 1.12
		chest.add_child(tc_glb)
		var star_glint := Sculpt._sphere(0.16, Vector3(0, 0.55, -0.42), Sculpt._flat_mat(Color(0.65, 0.92, 1.0), 0.1, 0.3, Color(0.48, 0.88, 1.0), 2.2), Vector3(1.0, 1.4, 1.0), 10, 8)
		star_glint.visible = not k_found
		_secret_chest_lid.add_child(star_glint)
		if k_found:
			chest.action_verb = "Examine"
		chest.add_child(_secret_chest_lid)
	else:
		var chest_wood := Tex.make_material("dark_wood", Color(0.44, 0.34, 0.28), 0.8)
		var gold_trim := Sculpt._flat_mat(Color(0.95, 0.78, 0.32), 0.25, 0.88, Color(0.50, 0.82, 1.0), 0.7)
		chest.add_child(_make_box_mesh(Vector3(1.35, 0.68, 0.86), Vector3(0, 0.34, 0), chest_wood))
		chest.add_child(_make_box_mesh(Vector3(1.40, 0.10, 0.90), Vector3(0, 0.66, 0), gold_trim))
		if k_found:
			_secret_chest_lid.rotation_degrees.x = -75.0
			chest.action_verb = "Examine"
		chest.add_child(_secret_chest_lid)
		_secret_chest_lid.add_child(_make_box_mesh(Vector3(1.36, 0.28, 0.86), Vector3(0, 0.14, -0.42), chest_wood))
		_secret_chest_lid.add_child(_make_box_mesh(Vector3(0.24, 0.22, 0.10), Vector3(0, 0.05, -0.86), gold_trim))

	var chest_light := OmniLight3D.new()
	chest_light.light_color = Color(0.55, 0.86, 1.0)
	chest_light.light_energy = 1.7
	chest_light.omni_range = 7.5
	chest_light.position = Vector3(0, 1.25, 0)
	chest.add_child(chest_light)

	var cb_mat := _make_ghost_mat(Color(0.50, 0.88, 1.0))
	var c_beacon := Sculpt._cyl(0.12, 0.42, 6.5, Vector3(0, 3.4, 0), cb_mat, 10)
	chest.add_child(c_beacon)
	chest.register_sun_sight_node(c_beacon, cb_mat)

	chest.set_callbacks(func(self_inter: Node3D, _p: Node3D, _item: String) -> void:
		if state.flags.get("kieran_blade_found", false):
			state.narrate("The Starlight Coffer stands open, its ancient blade already gleaming in Rowan's hand.", "Narrator", 4.5)
			return
		state.flags["kieran_blade_found"] = true
		state.weapon_tier = maxi(state.weapon_tier, 2)
		state.add_coins(5)
		state.save_progress()
		_secret_chest_lid.rotation_degrees.x = -75.0
		chest_light.light_energy = 3.2
		state.play_sfx("unpetrify", 0.95)
		state.rumble(0.42, 0.68, 0.35)
		self_inter.action_verb = "Examine"
		state.refresh_objective()
		state.state_changed.emit()
		state.narrate("Starlight spills across the moss! Rowan lifts KIERAN'S STARLIGHT BLADE—every 3rd combo swing unleashes a radiant Starlight Shockwave that cleaves Spriggans in half!", "Narrator", 8.5)
	)


# ============================================================================
# 5. HAUNTED WATCHTOWER & GRAVEYARD (Spriggans + Bramble Stalker + Rune #2)
# ============================================================================
func _build_haunted_watchtower() -> void:
	var ru_mat := Tex.make_material("castle_stone", Color(0.56, 0.58, 0.66), 0.94, 0.0, Vector3(2, 2, 1))
	var iron := Tex.make_material("rune_stone", Color(0.24, 0.26, 0.32), 0.7, 0.5)

	var rw_glb := Assets.instantiate("ruined_watchtower", null, {"PrimaryStone": ru_mat})
	if rw_glb != null:
		rw_glb.position = Vector3(-20.5, 0.0, -27.4)
		add_child(rw_glb)
		for wcol in [
			[Vector3(1.4, 5.5, 6.4), Vector3(-24.8, 2.75, -27.6)],
			[Vector3(1.4, 4.4, 5.8), Vector3(-16.2, 2.2, -27.6)],
			[Vector3(8.8, 5.0, 1.4), Vector3(-20.5, 2.5, -30.8)],
		]:
			var wsb := StaticBody3D.new()
			wsb.collision_layer = 1
			wsb.position = wcol[1]
			var wcs := CollisionShape3D.new()
			var wbx := BoxShape3D.new()
			wbx.size = wcol[0]
			wcs.shape = wbx
			wsb.add_child(wcs)
			add_child(wsb)
	else:
		add_child(_make_static_box(Vector3(1.2, 6.2, 6.2), Vector3(-24.8, 3.1, -27.5), ru_mat))
		add_child(_make_static_box(Vector3(1.2, 4.4, 5.5), Vector3(-16.2, 2.2, -27.5), ru_mat))
		add_child(_make_static_box(Vector3(8.4, 5.2, 1.2), Vector3(-20.5, 2.6, -30.8), ru_mat))
		add_child(_make_static_box(Vector3(1.3, 3.4, 1.3), Vector3(-16.0, 1.7, -22.8), ru_mat))
		add_child(_make_static_box(Vector3(1.3, 2.6, 1.3), Vector3(-24.8, 1.3, -22.5), ru_mat))

	var grave_spots: Array[Vector3] = [
		Vector3(-14.5, 0, -14.5), Vector3(-18.0, 0, -13.2),
		Vector3(-22.2, 0, -15.4), Vector3(-25.8, 0, -16.8),
		Vector3(-15.8, 0, -19.2), Vector3(-23.8, 0, -20.2),
	]
	for gpos in grave_spots:
		var gr_glb := Assets.instantiate("gravestone")
		if gr_glb != null:
			gr_glb.position = gpos
			gr_glb.rotation_degrees = Vector3(randf_range(-5, 5), randf_range(-20, 20), randf_range(-7, 7))
			add_child(gr_glb)
		else:
			var gstone := _make_static_box(Vector3(0.85, 1.45, 0.26), gpos + Vector3(0, 0.72, 0), ru_mat)
			gstone.rotation_degrees = Vector3(randf_range(-6, 6), randf_range(-20, 20), randf_range(-8, 8))
			add_child(gstone)

	var epitaph := _new_inter()
	epitaph.position = Vector3(-18.0, 0.0, -13.2)
	epitaph.display_name = "Moss-Covered Tombstone"
	epitaph.action_verb = "Read"
	epitaph.interact_range = 3.4
	epitaph.lore_key = "epitaph"
	epitaph.examine_text = "Weathered chiseling reads: 'Here rests Sir Cedric the Indecisive—turned to stone once by a basilisk, twice by a witch, and thrice by forgetting to raise his shield.' Tip: Ring the Village Belltower to stun the Spriggans!"
	epitaph.setup_collider(Vector3(1.4, 1.8, 1.2), Vector3(0, 0.9, 0))
	add_child(epitaph)

	for wp in [Vector3(-17.5, 2.0, -16.5), Vector3(-23.0, 2.2, -23.0)]:
		var wl := OmniLight3D.new()
		wl.light_color = Color(0.32, 0.80, 1.0)
		wl.light_energy = 1.5
		wl.omni_range = 9.5
		wl.position = wp
		add_child(wl)
		_flicker_lights.append({"light": wl, "base": 1.5, "phase": randf() * TAU})

	# 4 Foes: Agile Bramble Stalker + 2 Bramble Spriggans + Towering HOLLOW WARDEN MINI-BOSS!
	var warden_dead: bool = state != null and bool(state.flags.get("warden_defeated", false)) and not state.is_victory_party()
	for spec in [
		[Vector3(-14.2, 0.1, -12.6), "Bramble Stalker", 36.0, 12.0, 4.45, false, true],
		[Vector3(-16.0, 0.1, -17.5), "Bramble Spriggan", 48.0, 14.0, 3.55, false, false],
		[Vector3(-24.2, 0.1, -19.2), "Thorn Spriggan", 52.0, 15.0, 3.55, false, false],
		[Vector3(-20.4, 0.1, -24.5), "Hollow Warden of Solmere", 115.0, 22.0, 3.85, true, false],
	]:
		if bool(spec[5]) and warden_dead:
			continue
		var sp: CharacterBody3D = SprigganScr.new()
		sp.set("state", state)
		sp.position = spec[0]
		sp.set("display_name", spec[1])
		sp.set("max_hp", spec[2])
		sp.set("attack_damage", spec[3])
		sp.set("move_speed", spec[4])
		sp.set("is_elder", spec[5])
		sp.set("is_stalker", spec[6])
		add_child(sp)

	var iron_taken: bool = state != null and bool(state.flags.get("iron_rune_taken", false))
	var altar := _new_inter()
	altar.position = Vector3(-20.5, 0.0, -28.2)
	altar.display_name = "Watchtower Altar" if iron_taken else "Watchtower Altar (Rune of Iron)"
	altar.action_verb = "Examine" if iron_taken else "Claim"
	altar.interact_range = 3.8
	altar.lore_key = "rune_iron"
	altar.setup_collider(Vector3(2.2, 2.4, 2.2), Vector3(0, 1.1, 0))
	add_child(altar)

	altar.add_child(_make_box_mesh(Vector3(1.8, 1.0, 1.2), Vector3(0, 0.5, 0), iron))
	var r_vis := MeshInstance3D.new()
	var rm := SphereMesh.new()
	rm.radius = 0.34
	rm.height = 0.72
	rm.radial_segments = 4
	rm.rings = 2
	r_vis.mesh = rm
	r_vis.position = Vector3(0, 1.55, 0)
	r_vis.material_override = Sculpt._flat_mat(Color(0.66, 0.84, 1.0), 0.2, 0.4, Color(0.45, 0.72, 1.0), 2.8)
	r_vis.visible = not iron_taken
	altar.add_child(r_vis)
	_floating_props.append({"node": r_vis, "base_y": 1.55, "phase": 2.4, "spin": 1.8})

	var rl := OmniLight3D.new()
	rl.light_color = Color(0.48, 0.76, 1.0)
	rl.light_energy = 0.3 if iron_taken else 2.0
	rl.omni_range = 8.0
	rl.position = Vector3(0, 1.7, 0)
	altar.add_child(rl)

	altar.set_callbacks(func(self_inter: Node3D, _p: Node3D, _item: String) -> void:
		if state.flags.get("iron_rune_taken", false):
			state.narrate("The ancient Watchtower plinth stands empty, its iron sigil resting in your satchel.", "Narrator", 4.0)
			return
		state.flags["iron_rune_taken"] = true
		state.add_item("rune_iron")
		r_vis.visible = false
		rl.light_energy = 0.3
		self_inter.display_name = "Watchtower Altar"
		self_inter.action_verb = "Examine"
		state.play_sfx("rune_slot", 0.9)
		state.narrate("Rowan claims the RUNE OF IRON from the ruined altar! Cold steel energy courses into the Sun-Shard. (Resonant Rune 2 of 3)", "Narrator", 7.0)
	)

	_spawn_item_pickup(
		Vector3(-13.8, 0.0, -21.0), "hearth_tonic", Color(0.92, 0.28, 0.36), Vector3(0.24, 0.42, 0.24),
		"You find an unbroken Vial of Hearth Tonic tucked beside the fallen masonry! Press D-Pad Up or click it in your pouch when wounded."
	)


# ============================================================================
# 6. CLIFFSIDE OVERLOOK & THE SUNSTONE GATE (North — Teaser Finale!)
# ============================================================================
func _build_sunstone_gate() -> void:
	var gate_pos := Vector3(0.0, 0.0, -40.5)
	var stone := Tex.make_material("rune_stone", Color(0.62, 0.64, 0.74), 0.88, 0.0, Vector3(2, 2, 1))
	var parapet := Tex.make_material("castle_stone", Color(0.54, 0.56, 0.64), 0.92)
	add_child(_make_static_box(Vector3(24.0, 1.05, 0.75), Vector3(0.0, 0.52, -47.8), parapet))

	var arch_root := Node3D.new()
	arch_root.position = gate_pos
	add_child(arch_root)

	var gate_glb := Assets.instantiate("realm_gate_arch", null, {"PrimaryStone": stone})
	if gate_glb != null:
		gate_glb.scale = Vector3(1.32, 1.28, 1.15)
		arch_root.add_child(gate_glb)
		# Keep clean invisible pillar colliders so player can't walk through pillars!
		for sx in [-3.3, 3.3]:
			var psb := StaticBody3D.new()
			psb.position = Vector3(sx, 3.6, 0.0)
			psb.collision_layer = 1
			var pc := CollisionShape3D.new()
			var pbs := BoxShape3D.new()
			pbs.size = Vector3(1.6, 7.2, 1.8)
			pc.shape = pbs
			psb.add_child(pc)
			arch_root.add_child(psb)
	else:
		arch_root.add_child(_make_static_box(Vector3(1.5, 7.2, 1.5), Vector3(-3.3, 3.6, 0.0), stone))
		arch_root.add_child(_make_static_box(Vector3(1.5, 7.2, 1.5), Vector3(3.3, 3.6, 0.0), stone))
		arch_root.add_child(_make_static_box(Vector3(9.4, 1.65, 1.9), Vector3(0.0, 7.6, 0.0), stone))
		arch_root.add_child(_make_box_mesh(Vector3(2.0, 1.35, 2.1), Vector3(0.0, 8.8, 0.0), stone))

	var socket_offsets: Array[Vector3] = [Vector3(-3.3, 2.3, 0.86), Vector3(0.0, 7.6, 1.02), Vector3(3.3, 2.3, 0.86)]
	var socket_colors: Array[Color] = [Color(1.0, 0.76, 0.28), Color(0.58, 0.82, 1.0), Color(0.84, 0.58, 1.0)]
	for i in range(3):
		var orb := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = 0.36
		om.height = 0.76
		om.radial_segments = 4
		om.rings = 2
		orb.mesh = om
		orb.position = socket_offsets[i]
		var omat := StandardMaterial3D.new()
		omat.albedo_color = Color(0.24, 0.26, 0.32)
		omat.emission_enabled = true
		omat.emission = socket_colors[i]
		omat.emission_energy_multiplier = 0.12
		orb.material_override = omat
		orb.set_meta("active_color", socket_colors[i])
		arch_root.add_child(orb)
		_rune_orbs.append(orb)

	_portal_mesh = MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(5.4, 6.8)
	_portal_mesh.mesh = pq
	_portal_mesh.position = Vector3(0.0, 3.6, 0.0)
	_portal_mesh.material_override = Shaders.make_portal_material()
	_portal_mesh.visible = false
	arch_root.add_child(_portal_mesh)

	_portal_light = OmniLight3D.new()
	_portal_light.light_color = Color(0.95, 0.78, 0.45)
	_portal_light.light_energy = 0.4
	_portal_light.omni_range = 16.0
	_portal_light.position = Vector3(0.0, 3.6, 1.6)
	arch_root.add_child(_portal_light)

	_portal_particles = CPUParticles3D.new()
	_portal_particles.emitting = false
	_portal_particles.amount = 44
	_portal_particles.lifetime = 2.0
	_portal_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_portal_particles.emission_ring_radius = 2.4
	_portal_particles.emission_ring_axis = Vector3(0, 0, 1)
	_portal_particles.gravity = Vector3(0, 0.2, 0.8)
	var psp := SphereMesh.new()
	psp.radius = 0.06
	psp.height = 0.12
	var psp_m := Sculpt._flat_mat(Color(1.0, 0.90, 0.56), 0.2, 0.0, Color(1.0, 0.82, 0.36), 3.0)
	psp_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	psp.material = psp_m
	_portal_particles.mesh = psp
	_portal_particles.position = Vector3(0, 3.6, 0.2)
	arch_root.add_child(_portal_particles)

	_portal_interactable = _new_inter()
	_portal_interactable.position = gate_pos + Vector3(0.0, 0.0, 1.2)
	_portal_interactable.display_name = "The Sunstone Gate"
	_portal_interactable.action_verb = "Examine"
	_portal_interactable.interact_range = 5.2
	_portal_interactable.lore_key = "sunstone_gate"
	_portal_interactable.setup_collider(Vector3(6.8, 6.2, 3.0), Vector3(0, 3.1, -0.6))
	add_child(_portal_interactable)

	_portal_interactable.set_callbacks(
		func(_si: Node3D, _p: Node3D, item: String) -> void:
			if state.flags.get("portal_open", false):
				state.request_chapter_travel(2, true)
				return
			var rune_ids := ["rune_dawn", "rune_iron", "rune_light"]
			var placed_now := false
			if item in rune_ids:
				placed_now = state.place_rune(item)
			elif item == "":
				for rid in rune_ids:
					if state.has_item(rid):
						if state.place_rune(rid):
							placed_now = true
			if placed_now:
				var count: int = state.placed_runes.size()
				if count >= 3:
					state.notify_causality("SUNSTONE GATE AWAKENED!", "Portal to Chapter II: The Blighted Marshes is open!")
					state.narrate("THUNDER ROLLS ACROSS THE CHASM! All three Resonant Runes ignite—tearing open a swirling rift to the Realms Beyond! Step into the awakened Sunstone Portal!", "Narrator", 8.5)
				else:
					state.narrate("The Resonant Rune locks into the basalt arch with a deep cathedral chime! (%d of 3 Runes awakened.)" % count, "Narrator", 6.0)
			else:
				var c: int = state.placed_runes.size()
				state.narrate("The ancient Sunstone Gate frames the distant High Castle beneath the shattered sky. Three hollow rune sockets await (%d/3 placed): seek the Runes of Dawn, Iron, and Light across Solmere." % c, "Narrator", 7.5),
		func(item: String) -> String:
			if state.flags.get("portal_open", false):
				return "Step Through Portal -> Chapter II: The Blighted Marshes"
			if item in ["rune_dawn", "rune_iron", "rune_light"]:
				return "Place %s in Sunstone Gate" % String(state.get_item_def(item).get("name", "Rune"))
			if item == "" and state.count_runes_in_inventory() > 0:
				return "Place Resonant Rune into Sunstone Gate"
			return "Examine The Sunstone Gate (%d/3 Runes)" % state.placed_runes.size()
	)

	var plaque := _new_inter()
	plaque.position = Vector3(5.8, 0.0, -37.0)
	plaque.rotation_degrees.y = -25.0
	plaque.display_name = "Carved Sunstone Monolith"
	plaque.action_verb = "Read"
	plaque.interact_range = 3.8
	plaque.lore_key = "kieran_plaque"
	plaque.examine_text = "Beneath a crest of shattered gold, ancient chiseling endures: 'Beyond this veil lie realms of ash, tide, and sun. Remembered by Kieran, Keeper of the Vale—may curiosity outshine the dark.'"
	plaque.setup_collider(Vector3(1.5, 2.4, 1.0), Vector3(0, 1.2, 0))
	add_child(plaque)
	plaque.add_child(_make_box_mesh(Vector3(1.15, 2.2, 0.36), Vector3(0, 1.1, 0), stone))
	var p_sigil := _make_box_mesh(Vector3(0.55, 0.55, 0.40), Vector3(0, 1.55, 0.02), _make_ghost_mat(Color(1.0, 0.82, 0.35)))
	plaque.add_child(p_sigil)
	plaque.register_sun_sight_node(p_sigil, p_sigil.material_override)

	# Restore already-placed runes & awakened portal state cleanly on backtrack / save-reload!
	if state != null:
		if state.placed_runes.size() > 0:
			_on_rune_placed(state.placed_runes.size())
		if bool(state.flags.get("portal_open", false)):
			_on_portal_opened()


func _on_rune_placed(count: int) -> void:
	for i in range(min(count, _rune_orbs.size())):
		var orb := _rune_orbs[i]
		var mat := orb.material_override as StandardMaterial3D
		var col: Color = orb.get_meta("active_color")
		mat.albedo_color = col
		mat.emission = col
		mat.emission_energy_multiplier = 3.2
	_portal_light.light_energy = 0.8 + count * 1.1
	_dawn_target = clampf(float(count) / 3.0, 0.0, 1.0)


func _on_portal_opened() -> void:
	_portal_mesh.visible = true
	_portal_light.light_energy = 4.2
	_portal_particles.emitting = true
	_dawn_target = 1.0
	for em in _thaw_emitters:
		if is_instance_valid(em):
			em.emitting = true
	if _portal_interactable:
		_portal_interactable.action_verb = "Enter"


# ============================================================================
# SMASHABLE SUPPLY CRATES & BARRELS (Tactile Sword Smashing + Loot!)
# ============================================================================
func _build_smashable_crates() -> void:
	var specs := [
		[Vector3(-8.4, 0.0, 27.6), false, "gold", ""],
		[Vector3(-14.6, 0.0, 24.4), true, "bread", "Oak staves fly! Inside Torin's supply barrel rests a warm loaf of Hearth Bread!"],
		[Vector3(9.4, 0.0, 20.8), false, "gold", ""],
		[Vector3(26.6, 0.0, 11.4), true, "gold", "You shatter the Watermill barrel! 2 Ancient Gold Coins spill across the damp planks."],
		[Vector3(31.2, 0.0, 19.6), false, "gold", ""],
		[Vector3(-17.8, 0.0, -25.4), false, "tonic", "CRACK! Beneath the Watchtower supply crate gleams an unbroken Vial of Hearth Tonic!"],
		[Vector3(-23.2, 0.0, -26.8), true, "gold", ""],
		[Vector3(10.8, 0.0, -4.4), false, "gold", "Splinters scatter near the Belltower! 2 tarnished Gold Crowns roll to Rowan's boots."],
	]
	var crate_mat := Tex.make_material("dark_wood", Color(0.76, 0.58, 0.42), 0.86, 0.0, Vector3.ONE, false, 0.65)
	var iron_mat := Tex.make_material("rune_stone", Color(0.24, 0.26, 0.32), 0.5, 0.72)

	for s in specs:
		var c := _BreakableCrate.new()
		c.state_ref = state
		c.reward_kind = String(s[2])
		c.reward_note = String(s[3])
		c.position = s[0]
		c.add_to_group("soe_breakables")
		add_child(c)

		var is_barrel: bool = bool(s[1])
		c.display_name = "Oak Barrel" if is_barrel else "Supply Crate"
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
		var ccol := CollisionShape3D.new()
		var cbs := BoxShape3D.new()
		cbs.size = Vector3(1.15, 1.15, 1.15)
		ccol.shape = cbs
		ccol.position = Vector3(0, 0.55, 0)
		ca.add_child(ccol)
		c.add_child(ca)
		c.click_area = ca

		var vis := Node3D.new()
		c.add_child(vis)
		c.visual_node = vis
		var prop_glb := Assets.instantiate("oak_barrel" if is_barrel else "supply_crate")
		if prop_glb != null:
			vis.add_child(prop_glb)
		elif is_barrel:
			vis.add_child(Sculpt._cyl(0.42, 0.45, 0.96, Vector3(0, 0.48, 0), crate_mat, 12))
		else:
			vis.add_child(_make_box_mesh(Vector3(0.92, 0.92, 0.92), Vector3(0, 0.46, 0), crate_mat))

		var fx := CPUParticles3D.new()
		fx.emitting = false
		fx.one_shot = true
		fx.amount = 18
		fx.lifetime = 0.75
		fx.explosiveness = 0.95
		fx.direction = Vector3(0, 1, 0)
		fx.spread = 70.0
		fx.initial_velocity_min = 2.4
		fx.initial_velocity_max = 5.4
		fx.gravity = Vector3(0, -11.0, 0)
		var plank := BoxMesh.new()
		plank.size = Vector3(0.26, 0.06, 0.10)
		plank.material = crate_mat
		fx.mesh = plank
		fx.position = Vector3(0, 0.55, 0)
		c.add_child(fx)
		c.burst_fx = fx


# ============================================================================
# LUMINA — THE GUIDING SUN-WISP COMPANION!
# ============================================================================
func _build_lumina_wisp() -> void:
	_wisp_root = Sculpt.build_lumina_fairy()
	_wisp_root.visible = false
	add_child(_wisp_root)
	_wisp_wing_l = _wisp_root.get_meta("wing_l") as Node3D
	_wisp_wing_r = _wisp_root.get_meta("wing_r") as Node3D


func _on_sun_sight_guide(_origin: Vector3) -> void:
	if state == null or not state.has_shard:
		return
	if bool(state.in_dungeon):
		_wisp_guide_target = DungeonsScr.get_dungeon_guide_target(state, 1)
		_wisp_guide_timer = 5.5
		state.play_sfx("wisp_chime", 0.65, 0.06)
		return
	# Pick the next undiscovered objective or secret to point Rowan toward!
	if state.weapon_tier == 0:
		_wisp_guide_target = Vector3(5.1, 1.5, 36.5)
	elif not state.flags.get("sundial_solved", false):
		_wisp_guide_target = Vector3(7.6, 1.5, 13.6) if not state.has_item("bronze_gnomon") else Vector3(0.0, 1.8, 3.2)
	elif not state.flags.get("aldric_restored", false):
		if state.has_item("sun_dew_elixir"):
			_wisp_guide_target = Vector3(-23.2, 2.0, 2.5)
		elif not state.has_item("mooncap") and not state.flags.get("cauldron_mooncap", false):
			_wisp_guide_target = Vector3(17.8, 1.5, 5.2)
		elif not state.has_item("sun_herb") and not state.flags.get("cauldron_sun_herb", false):
			_wisp_guide_target = Vector3(-19.5, 1.5, -4.5)
		else:
			_wisp_guide_target = Vector3(-22.2, 1.8, 5.8)
	elif not state.flags.get("iron_rune_taken", false):
		_wisp_guide_target = Vector3(-20.5, 2.0, -28.2)
	elif not state.flags.get("kieran_blade_found", false) and state.placed_runes.size() >= 3:
		_wisp_guide_target = Vector3(37.6, 1.8, 18.8)
	else:
		_wisp_guide_target = Vector3(0.0, 2.8, -40.5)
	_wisp_guide_timer = 5.5
	state.play_sfx("wisp_chime", 0.62, 0.06)


func _update_lumina_wisp(delta: float, t: float) -> void:
	if _wisp_root == null or state == null:
		return
	var active: bool = bool(state.has_shard) or bool(state.flags.get("fairy_ring_found", false))
	_wisp_root.visible = active
	if not active:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var goal_pos: Vector3
	if _wisp_guide_timer > 0.0:
		_wisp_guide_timer = maxf(0.0, _wisp_guide_timer - delta)
		var to_t := _wisp_guide_target - player.global_position
		var dist := to_t.length()
		var dir := to_t.normalized() if dist > 0.2 else Vector3(0, 0, -1)
		goal_pos = player.global_position + dir * minf(dist, 5.8) + Vector3(sin(t * 5.0) * 0.35, 2.0 + sin(t * 4.0) * 0.25, cos(t * 5.0) * 0.35)
	else:
		var orbit := Vector3(cos(t * 1.4) * 0.95, 2.15 + sin(t * 2.8) * 0.22, sin(t * 1.4) * 0.95)
		goal_pos = player.global_position + orbit
	if _wisp_root.global_position.length() < 0.01:
		_wisp_root.global_position = goal_pos
	else:
		_wisp_root.global_position = _wisp_root.global_position.lerp(goal_pos, clampf(delta * 4.5, 0.0, 1.0))
	var flap := sin(t * 24.0) * 0.55
	if _wisp_wing_l:
		_wisp_wing_l.rotation.z = flap
	if _wisp_wing_r:
		_wisp_wing_r.rotation.z = -flap


# ============================================================================
# ENRICHED MEDIEVAL ARCHITECTURE HELPERS (Corner posts, mullioned windows, smoke!)
# ============================================================================
func _build_cottage(pos: Vector3, rot_y: float, size: Vector3, lit_windows: bool) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	add_child(root)
	var door_mat := Tex.make_material("dark_wood", Color(0.56, 0.44, 0.36), 0.86)
	var beam_mat := Tex.make_material("dark_wood", Color(0.36, 0.26, 0.20), 0.90)

	# Solid building collision box
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	col.position = Vector3(0, size.y * 0.5, 0)
	sb.add_child(col)
	root.add_child(sb)

	# Handcrafted Blender Half-Timbered Medieval Cottage scaled cleanly to requested footprint!
	var cot_tints: Dictionary = {} if lit_windows else {"WindowGlow": {"albedo": Color(0.10, 0.13, 0.20), "emit_off": true}}
	var cot_glb := Assets.instantiate("medieval_cottage", null, cot_tints)
	if cot_glb != null:
		cot_glb.scale = Vector3(size.x / 6.0, size.y / 3.55, size.z / 5.2)
		root.add_child(cot_glb)
		var b_glb := Assets.instantiate("oak_barrel")
		if b_glb != null:
			b_glb.position = Vector3(-size.x * 0.38, 0.0, size.z * 0.5 + 0.52)
			b_glb.scale = Vector3.ONE * 0.82
			root.add_child(b_glb)
	else:
		var wall_mat := Tex.make_material("timber_wall", Color(0.92, 0.90, 0.87), 0.90, 0.0, Vector3(2.0, 1.0, 1.0), false, 0.52)
		root.add_child(_make_box_mesh(size, Vector3(0, size.y * 0.5, 0), wall_mat))

	# Rising hearth chimney smoke wisps & swaying tavern signboard for lit cottages!
	if lit_windows:
		var chim_pos := Vector3(size.x * 0.30, size.y + 3.45, -size.z * 0.24)
		var smoke := CPUParticles3D.new()
		smoke.position = chim_pos
		smoke.amount = 10
		smoke.lifetime = 3.8
		smoke.direction = Vector3(0.2, 1.0, 0.1)
		smoke.spread = 18.0
		smoke.initial_velocity_min = 0.7
		smoke.initial_velocity_max = 1.2
		smoke.gravity = Vector3(0.15, 0.12, 0.0)
		var sm := SphereMesh.new()
		sm.radius = 0.34
		sm.height = 0.68
		var sm_mat := StandardMaterial3D.new()
		sm_mat.albedo_color = Color(0.68, 0.72, 0.80, 0.16)
		sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.material = sm_mat
		smoke.mesh = sm
		root.add_child(smoke)

		var bracket_pos := Vector3(size.x * 0.44, 2.65, size.z * 0.5 + 0.38)
		root.add_child(_make_box_mesh(Vector3(0.08, 0.08, 0.85), bracket_pos, beam_mat))
		var sign_pivot := Node3D.new()
		sign_pivot.position = bracket_pos + Vector3(0.0, -0.05, 0.25)
		root.add_child(sign_pivot)
		sign_pivot.add_child(_make_box_mesh(Vector3(0.08, 0.62, 0.72), Vector3(0.0, -0.36, 0.0), door_mat))
		sign_pivot.add_child(Sculpt._sphere(0.14, Vector3(0.0, -0.36, 0.0), Sculpt._flat_mat(Color(0.95, 0.78, 0.30), 0.28, 0.85, Color(0.95, 0.74, 0.22), 0.35), Vector3(0.45, 1.0, 1.0), 12, 8))
		_sway_signs.append(sign_pivot)


func _spawn_item_pickup(pos: Vector3, item_id: String, glow_col: Color, mesh_sz: Vector3, pickup_text: String, sun_beacon: bool = false) -> void:
	var pflag := "pickup_%s_%d_%d" % [item_id, int(pos.x), int(pos.z)]
	if state != null:
		if bool(state.flags.get(pflag, false)):
			return
		if item_id == "bronze_gnomon" and (state.has_item("bronze_gnomon") or bool(state.flags.get("sundial_solved", false))):
			return
		if item_id == "whetstone" and (state.has_item("whetstone") or bool(state.blade_sharpened)):
			return
		if item_id == "mooncap" and (state.has_item("mooncap") or bool(state.flags.get("cauldron_mooncap", false)) or bool(state.flags.get("elixir_brewed", false))):
			return
		if item_id == "sun_herb" and (state.has_item("sun_herb") or bool(state.flags.get("cauldron_sun_herb", false)) or bool(state.flags.get("elixir_brewed", false))):
			return
	var info: Dictionary = state.get_item_def(item_id)
	var inter := _new_inter()
	inter.position = pos
	inter.display_name = String(info.get("name", item_id))
	inter.action_verb = "Take"
	inter.interact_range = 3.6
	inter.setup_collider(Vector3(1.4, 1.6, 1.4), Vector3(0, 0.8, 0))
	add_child(inter)

	var vis: Node3D = null
	if item_id == "mooncap":
		vis = Assets.instantiate("glowing_mushroom")
	elif item_id == "sun_herb":
		vis = Assets.instantiate("sun_herb")
	elif item_id == "hearth_bread":
		vis = Assets.instantiate("prop_bread_loaf")
	elif item_id == "bronze_gnomon":
		vis = Assets.instantiate("sundial_gnomon")
	if vis != null:
		vis.position = Vector3(0, 0.36, 0)
		vis.scale = Vector3.ONE * 1.15
	else:
		var mat := Sculpt._flat_mat(glow_col, 0.35, 0.2, glow_col, 1.4)
		vis = _make_box_mesh(mesh_sz, Vector3(0, 0.58, 0), mat)
	inter.add_child(vis)
	_floating_props.append({"node": vis, "base_y": vis.position.y, "phase": randf() * TAU, "spin": 1.3})

	var lt := OmniLight3D.new()
	lt.light_color = glow_col
	lt.light_energy = 1.15
	lt.omni_range = 4.8
	lt.position = Vector3(0, 0.75, 0)
	inter.add_child(lt)

	if sun_beacon:
		var bmat := _make_ghost_mat(glow_col)
		var beacon := Sculpt._cyl(0.08, 0.32, 5.5, Vector3(0, 2.8, 0), bmat, 10)
		inter.add_child(beacon)
		inter.register_sun_sight_node(beacon, bmat)

	inter.set_callbacks(func(self_inter: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags[pflag] = true
		state.add_item(item_id)
		state.play_sfx("pickup")
		self_inter.is_active = false
		self_inter.set_targeted(false)
		vis.visible = false
		lt.light_energy = 0.0
		state.save_progress()
		state.narrate(pickup_text, "Narrator", 6.0)
	)


func _spawn_coin_cache(pos: Vector3, amount: int) -> void:
	var cflag := "coins_%d_%d" % [int(pos.x), int(pos.z)]
	if state != null and bool(state.flags.get(cflag, false)):
		return
	var inter := _new_inter()
	inter.position = pos
	inter.display_name = "Ancient Gold Coins (%d)" % amount
	inter.action_verb = "Gather"
	inter.interact_range = 3.4
	inter.setup_collider(Vector3(1.2, 1.2, 1.2), Vector3(0, 0.5, 0))
	add_child(inter)

	var cmat := Sculpt._flat_mat(Color(1.0, 0.82, 0.28), 0.22, 0.9, Color(1.0, 0.76, 0.22), 1.1)
	var coin := Sculpt._cyl(0.24, 0.24, 0.08, Vector3(0, 0.55, 0), cmat, 12)
	coin.rotation_degrees.z = 90.0
	inter.add_child(coin)
	_floating_props.append({"node": coin, "base_y": 0.55, "phase": randf() * TAU, "spin": 2.4})

	inter.set_callbacks(func(self_inter: Node3D, _p: Node3D, _sel: String) -> void:
		state.flags[cflag] = true
		state.add_coins(amount)
		self_inter.is_active = false
		self_inter.set_targeted(false)
		coin.visible = false
		state.save_progress()
		state.narrate("You pocket %d tarnished gold pieces bearing the Sun Crown of old." % amount, "Narrator", 4.0)
	)


# ============================================================================
# NEW PUZZLE #4: THE SINGING STANDING STONES (Sun-Amulet of Solmere!)
# ============================================================================
func _build_singing_standing_stones() -> void:
	var center := Vector3(31.2, 0.0, -9.5)
	var st_mat := Tex.make_material("rune_stone", Color(0.54, 0.58, 0.68), 0.88)
	var dais := Sculpt._cyl(3.8, 4.2, 0.22, center + Vector3(0, 0.11, 0), st_mat, 14)
	add_child(dais)

	var stones_solved: bool = state != null and bool(state.flags.get("standing_stones_solved", false))
	var amulet_taken: bool = state != null and bool(state.has_sun_amulet)
	# Hidden Sun-Amulet Reliquary (rises when all 3 stones chime in order!)
	_stone_reliquary = _new_inter()
	_stone_reliquary.position = center
	_stone_reliquary.display_name = "Sun-Amulet of Solmere"
	_stone_reliquary.action_verb = "Claim"
	_stone_reliquary.interact_range = 3.8
	_stone_reliquary.lore_key = "sun_amulet"
	_stone_reliquary.setup_collider(Vector3(1.6, 2.2, 1.6), Vector3(0, 1.0, 0))
	_stone_reliquary.is_active = stones_solved and not amulet_taken
	_stone_reliquary.visible = stones_solved
	add_child(_stone_reliquary)

	var sr_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": st_mat})
	if sr_ped != null:
		sr_ped.scale = Vector3(0.88, 0.90, 0.88)
		_stone_reliquary.add_child(sr_ped)
	else:
		_stone_reliquary.add_child(Sculpt._cyl(0.45, 0.58, 1.05, Vector3(0, 0.52, 0), st_mat, 10))
	var am_mat := Sculpt._flat_mat(Color(1.0, 0.88, 0.36), 0.14, 0.88, Color(1.0, 0.78, 0.24), 3.0)
	var am_vis := Sculpt._sphere(0.28, Vector3(0, 1.48, 0), am_mat, Vector3(1.0, 1.15, 0.42), 16, 12)
	am_vis.visible = not amulet_taken
	_stone_reliquary.add_child(am_vis)
	_floating_props.append({"node": am_vis, "base_y": 1.48, "phase": 0.6, "spin": 1.8})
	var am_light := OmniLight3D.new()
	am_light.light_color = Color(1.0, 0.84, 0.34)
	am_light.light_energy = 0.4 if amulet_taken else 2.4
	am_light.omni_range = 8.5
	am_light.position = Vector3(0, 1.5, 0)
	_stone_reliquary.add_child(am_light)

	_stone_reliquary.set_callbacks(func(self_inter: Node3D, _p: Node3D, _sel: String) -> void:
		state.grant_sun_amulet()
		state.play_sfx("unpetrify", 0.96)
		state.rumble(0.45, 0.72, 0.34)
		self_inter.is_active = false
		self_inter.set_targeted(false)
		am_vis.visible = false
		am_light.light_energy = 0.4
		state.narrate("Radiant warmth clasps around Rowan's collar! You claim the SUN-AMULET OF SOLMERE—Max Health rises to 125 and Sun-Shard Magic regenerates much faster!", "Narrator", 8.0)
	)

	var stone_defs := [
		[Vector3(-3.2, 0.0, 1.4), "Dawn Stone", 0, Color(1.0, 0.78, 0.30), 1],
		[Vector3(0.0, 0.0, -3.4), "Mist Stone", 1, Color(0.45, 0.88, 1.0), 2],
		[Vector3(3.2, 0.0, 1.4), "Star Stone", 2, Color(0.84, 0.55, 1.0), 3],
	]
	var stone_lights: Array[OmniLight3D] = []
	for sd in stone_defs:
		var idx: int = int(sd[2])
		var col: Color = sd[3]
		var sname: String = String(sd[1])
		var num_orbs: int = int(sd[4])
		var inter := _new_inter()
		inter.position = center + (sd[0] as Vector3)
		inter.display_name = "Singing %s" % sname
		inter.action_verb = "Chime"
		inter.interact_range = 3.6
		inter.lore_key = "standing_stones"
		inter.setup_collider(Vector3(1.5, 3.2, 1.5), Vector3(0, 1.5, 0))
		add_child(inter)

		var stone_h := 2.05 + float(idx) * 0.95
		var s_glb := Assets.instantiate("standing_stone", null, {"PrimaryStone": st_mat})
		if s_glb != null:
			s_glb.scale = Vector3(1.0, stone_h / 2.60, 1.0)
			inter.add_child(s_glb)
		else:
			inter.add_child(_make_static_box(Vector3(0.92, stone_h, 0.62), Vector3(0, stone_h * 0.5, 0), st_mat))
		# Physical Carved Glowing Ring Bands (1, 2, or 3 physical bands — pure environmental clue!)
		var band_m := Sculpt._flat_mat(col, 0.25, 0.4, col, 1.45)
		for bi in range(num_orbs):
			inter.add_child(_make_box_mesh(Vector3(1.08, 0.12, 0.74), Vector3(0, 0.72 + float(bi) * 0.52, 0), band_m))
		var sl := OmniLight3D.new()
		sl.light_color = col
		sl.light_energy = 2.6 if stones_solved else 0.25
		sl.omni_range = 6.5
		sl.position = Vector3(0, stone_h * 0.75, 0)
		inter.add_child(sl)
		stone_lights.append(sl)

		# Sun-Sight reveals floating golden constellation orbs showing chime order (1, 2, or 3 orbs!)
		var gmat := _make_ghost_mat(col)
		for oi in range(num_orbs):
			var ox := (float(oi) - float(num_orbs - 1) * 0.5) * 0.42
			var orb := Sculpt._sphere(0.14, Vector3(ox, stone_h + 0.55, 0), gmat, Vector3.ONE, 10, 8)
			inter.add_child(orb)
			inter.register_sun_sight_node(orb, gmat)

		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get("standing_stones_solved", false)):
				state.play_sfx("stone_chime_%d" % (idx + 1), 0.78, 0.01)
				state.narrate("The %s resonates with a peaceful chord across the meadow." % sname, "Narrator", 3.5)
				return
			state.play_sfx("stone_chime_%d" % (idx + 1), 0.92, 0.01)
			if idx == _stone_seq_step:
				sl.light_energy = 2.6
				_stone_seq_step += 1
				if _stone_seq_step >= 3:
					state.flags["standing_stones_solved"] = true
					state.record_puzzle_solved("vale_standing_stones")
					_stone_reliquary.visible = true
					_stone_reliquary.is_active = true
					state.play_sfx("wish_chime", 0.96)
					state.shake_camera(0.28)
					state.rumble(0.38, 0.60, 0.30)
					state.narrate("HARMONY RINGS ACROSS THE VALE! The three Singing Stones awaken the central reliquary!", "Narrator", 6.5)
				else:
					state.narrate("The %s rings pure and bright! (%d of 3)" % [sname, _stone_seq_step], "Narrator", 4.0)
			else:
				_stone_seq_step = 0
				for reset_l in stone_lights:
					reset_l.light_energy = 0.25
				state.narrate("A discordant hum shudders through the moss. Study the carved ring bands and heights of the stones...", "Narrator", 5.0)
		)


# ============================================================================
# 3 UNLIT REALISTIC ANCIENT FIRE BEACONS (GPU Animated Flames, Logs, Sparks & Smoke!)
# ============================================================================
func _build_ancient_braziers() -> void:
	var stone_m := Tex.make_material("castle_stone", Color(0.56, 0.58, 0.66), 0.88)
	var iron := Tex.make_material("rune_stone", Color(0.22, 0.24, 0.30), 0.45, 0.80)
	var spots := [
		[Vector3(-9.2, 0.0, 22.8), "Forge Yard Fire Beacon"],
		[Vector3(-16.2, 0.0, 8.2), "Aldric's Garden Fire Beacon"],
		[Vector3(0.0, 0.0, -34.2), "Sunstone Overlook Fire Beacon"],
	]
	for idx in spots.size():
		var pos: Vector3 = spots[idx][0]
		var bname: String = String(spots[idx][1])
		var flag_k := "brazier_%d" % idx
		var already: bool = bool(state.flags.get(flag_k, false))
		var br := _new_inter()
		br.position = pos
		br.display_name = bname
		br.action_verb = "Warm Hands at" if already else "Ignite"
		br.interact_range = 3.8
		br.lore_key = "brazier"
		br.setup_collider(Vector3(1.8, 2.4, 1.8), Vector3(0, 1.1, 0))
		add_child(br)

		var beacon := Sculpt.build_fire_beacon(stone_m, iron, already, 1.15, Color(1.0, 0.48, 0.08), 16.0)
		br.add_child(beacon)
		if already:
			_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})

		br.set_callbacks(
			func(self_inter: Node3D, _p: Node3D, _sel: String) -> void:
				if bool(state.flags.get(flag_k, false)):
					state.narrate("The %s roars warmly, pushing back the twilight mist." % bname, "Narrator", 4.0)
					return
				if not state.has_shard:
					state.narrate("Charred logs rest cold in the iron cradle. Perhaps a solar spark could kindle them.", "Narrator", 5.0)
					return
				state.flags[flag_k] = true
				state.braziers_lit += 1
				Sculpt.set_fire_beacon_lit(beacon, true)
				_flicker_lights.append({"light": beacon.get_meta("light"), "base": float(beacon.get_meta("base_energy")), "phase": randf() * TAU})
				self_inter.action_verb = "Warm Hands at"
				state.play_sfx("brazier_ignite", 0.94, 0.06)
				state.add_coins(2)
				state.rumble(0.26, 0.42, 0.18)
				if state.braziers_lit >= 3:
					state.restore_all()
					state.grant_speed_blessing(40.0)
					state.notify_causality("ALL 3 FIRE BEACONS LIT!", "Solmere fog recedes & Wind-Step restores your vigor!")
					state.narrate("ALL THREE ANCIENT FIRE BEACONS BLAZE HIGH! Warmth restores Rowan and grants Wind-Step!", "Narrator", 6.5)
				else:
					state.narrate("Flames roar across the stacked logs! (%d/3 Ancient Beacons lit, +2 Gold)" % state.braziers_lit, "Narrator", 5.0),
			func(_sel: String) -> String:
				if bool(state.flags.get(flag_k, false)):
					return "Examine Lit %s" % bname
				return "Ignite %s" % bname
		)


# ============================================================================
# 4X EXPANDED SOLMERE WILDS: MYSTICAL BEAST AURELION + 2 CROSS-REALM BACKTRACK VAULTS!
# ============================================================================
func _build_outer_wilds_and_backtracks() -> void:
	var stone := Tex.make_material("castle_stone", Color(0.60, 0.64, 0.72), 0.86, 0.0, Vector3(0.32, 0.32, 0.32), true, 0.84)
	var obs := Tex.make_material("obsidian_brick", Color(0.78, 0.72, 0.74), 0.84, 0.0, Vector3(0.32, 0.32, 0.32), true, 0.84)
	var cobble_ew := Tex.make_material("cobblestone", Color(0.80, 0.84, 0.90), 0.88, 0.0, Vector3(11.0, 1.4, 1.0))
	var cobble_ns := Tex.make_material("cobblestone", Color(0.80, 0.84, 0.90), 0.88, 0.0, Vector3(1.4, 11.0, 1.0))

	# Lantern-lit forest roads leading out into the 4x expanded Solmere wilderness!
	add_child(_make_flat_decal(Vector3(36.0, 0.05, 4.0), Vector3(-42.0, 0.015, 18.0), cobble_ew))
	add_child(_make_flat_decal(Vector3(4.0, 0.05, 36.0), Vector3(-54.0, 0.015, 36.0), cobble_ns))
	add_child(_make_flat_decal(Vector3(44.0, 0.05, 4.0), Vector3(32.0, 0.015, -42.0), cobble_ew))
	for lp in [
		[Vector3(-36.0, 0, 16.0), 0.0], [Vector3(-50.0, 0, 22.0), 90.0],
		[Vector3(-52.0, 0, 42.0), 90.0], [Vector3(24.0, 0, -40.0), 180.0],
		[Vector3(42.0, 0, -46.0), 180.0],
	]:
		_build_gothic_lantern(lp[0], float(lp[1]))

	# 1. GIANT MYSTICAL CREATURE BOSS: AURELION, THE STAG-WRAITH OF SOLMERE (Far West Woods!)
	var stag_pos := Vector3(-56.0, 0.0, 24.0)
	var stag_dais := Assets.instantiate("arena_dais", null, {"PrimaryStone": stone})
	if stag_dais != null:
		stag_dais.position = stag_pos
		stag_dais.scale = Vector3(9.2, 1.0, 9.2)
		add_child(stag_dais)
	else:
		add_child(Sculpt._cyl(8.5, 9.2, 0.16, stag_pos + Vector3(0, 0.08, 0), stone, 16))
	var clue_monolith := Node3D.new()
	clue_monolith.position = stag_pos + Vector3(0.0, 0.0, -5.5)
	add_child(clue_monolith)
	var cm_vis: bool = bool(state.flags.get("aurelion_defeated", false))
	clue_monolith.visible = cm_vis
	var gcol := [Color(1.0, 0.78, 0.30), Color(0.45, 0.88, 1.0), Color(0.84, 0.55, 1.0)]
	for mi in range(3):
		var mh := 1.2 + float(mi) * 0.75
		clue_monolith.add_child(_make_box_mesh(Vector3(0.55, mh, 0.55), Vector3(float(mi - 1) * 1.15, mh * 0.5, 0), Sculpt._flat_mat(gcol[mi], 0.25, 0.3, gcol[mi], 2.0)))

	if not cm_vis:
		var stag: CharacterBody3D = SprigganScr.new()
		stag.set("state", state)
		stag.position = stag_pos + Vector3(0, 0.2, 0)
		stag.set("display_name", "Aurelion, the Stag-Wraith")
		stag.set("is_mystical_beast", true)
		stag.set("creature_form", "stag")
		stag.set("enemy_theme", "marsh")
		stag.set("max_hp", 150.0)
		stag.set("attack_damage", 22.0)
		stag.set("move_speed", 4.1)
		stag.set("aggro_radius", 18.0)
		stag.set("leash_radius", 28.0)
		stag.defeated.connect(func(_p: Vector3) -> void:
			state.flags["aurelion_defeated"] = true
			state.flags["woodland_charm_found"] = true
			state.add_coins(6)
			clue_monolith.visible = true
			state.play_sfx("unpetrify", 0.94)
			state.save_progress()
			state.narrate("AURELION DISSOLVES IN STARLIGHT! You claim the WOODLAND SUN-BELL CHARM (wider Sun-Parry window + 6 Gold)—and a 3-pillar harmonic glyph rises beside the glade!", "Narrator", 8.0, stag_pos + Vector3(0, 2.2, -5.5))
		)
		add_child(stag)

	# 2. BACKTRACK OPTIONAL PUZZLE #1: THE SUNKEN MOON-GROTTO (Requires Ch. II Crystal of Tides!)
	var grotto := Vector3(-54.0, 0.0, 54.0)
	var gr_dais := Assets.instantiate("arena_dais", null, {"PrimaryStone": stone})
	if gr_dais != null:
		gr_dais.position = grotto
		gr_dais.scale = Vector3(8.8, 1.0, 8.8)
		add_child(gr_dais)
	else:
		add_child(Sculpt._cyl(8.2, 9.0, 0.22, grotto + Vector3(0, 0.11, 0), stone, 16))
	var wave_m := Sculpt._flat_mat(Color(0.24, 0.92, 0.86), 0.18, 0.3, Color(0.20, 0.88, 0.84), 2.2)
	for wi in range(4):
		var wa := float(wi) * TAU / 4.0 + 0.4
		add_child(Sculpt._cyl(0.45, 0.55, 3.6, grotto + Vector3(cos(wa) * 6.5, 1.8, sin(wa) * 6.5), stone, 8))
		add_child(Sculpt._sphere(0.26, grotto + Vector3(cos(wa) * 6.5, 3.85, sin(wa) * 6.5), wave_m, Vector3.ONE, 10, 8))

	var g_inter := _new_inter()
	g_inter.position = grotto
	g_inter.display_name = "Sealed Moon-Grotto Basin"
	g_inter.action_verb = "Examine"
	g_inter.interact_range = 4.2
	g_inter.setup_collider(Vector3(2.8, 2.6, 2.8), Vector3(0, 1.2, 0))
	add_child(g_inter)
	g_inter.add_child(Sculpt._cyl(1.6, 2.0, 0.85, Vector3(0, 0.42, 0), stone, 8))
	var g_water := Sculpt._cyl(1.35, 1.35, 0.12, Vector3(0, 0.86, 0), wave_m, 12)
	g_water.visible = bool(state.flags.get("tide_cloak_found", false))
	g_inter.add_child(g_water)
	g_inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if bool(state.flags.get("tide_cloak_found", false)):
			state.narrate("Luminous tide-water shimmers inside the restored Moon-Grotto.", "Narrator", 4.0)
			return
		if state.has_item("tide_crystal") or bool(state.flags.get("tide_crystal_taken", false)):
			state.grant_tide_cloak()
			state.record_puzzle_solved("backtrack_moon_grotto")
			g_water.visible = true
			state.play_sfx("portal_open", 0.94)
			state.shake_camera(0.32)
			state.notify_causality("MOON-GROTTO RESTORED!", "Claimed Tide-Woven Cloak (+20% Move Speed)!")
			state.narrate("The Crystal of Tides floods the dry basin in glowing turquoise light! From the waves rises the TIDE-WOVEN CLOAK (+20% permanent movement speed across all realms!)", "Narrator", 8.5)
		else:
			state.narrate("Carved ocean-wave glyphs encircle an empty octagonal turquoise crystal socket. No stone in Solmere fits this tidal recess...", "Narrator", 6.5)
	)

	# 3. BACKTRACK OPTIONAL PUZZLE #2: SEALED OBSIDIAN VAULT (Requires Ch. III Solaris Runeblade!)
	var vault_p := Vector3(54.0, 0.0, -54.0)
	var ov_dais := Assets.instantiate("arena_dais", null, {"PrimaryStone": obs})
	if ov_dais != null:
		ov_dais.position = vault_p
		ov_dais.scale = Vector3(8.6, 1.0, 8.6)
		add_child(ov_dais)
	else:
		add_child(Sculpt._cyl(8.0, 8.8, 0.22, vault_p + Vector3(0, 0.11, 0), obs, 14))
	var v_inter := _new_inter()
	v_inter.position = vault_p
	v_inter.display_name = "Volcanic Obsidian Vault"
	v_inter.action_verb = "Examine"
	v_inter.interact_range = 4.4
	v_inter.setup_collider(Vector3(3.6, 3.8, 2.4), Vector3(0, 1.8, 0))
	add_child(v_inter)
	var v_door := _make_box_mesh(Vector3(3.4, 3.6, 1.2), Vector3(0, 1.8, 0), obs)
	var v_opened: bool = bool(state.flags.get("crown_crest_found", false))
	v_door.visible = not v_opened
	v_inter.add_child(v_door)
	var anvil_glyph := Sculpt._flat_mat(Color(1.0, 0.56, 0.14), 0.15, 0.4, Color(1.0, 0.46, 0.10), 2.8)
	v_door.add_child(_make_box_mesh(Vector3(1.2, 0.55, 1.32), Vector3(0, 0.2, 0), anvil_glyph))
	v_inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if bool(state.flags.get("crown_crest_found", false)):
			state.narrate("The melted volcanic vault stands open beneath the northern crags.", "Narrator", 4.0)
			return
		if state.weapon_tier >= 3:
			state.grant_crown_crest()
			state.record_puzzle_solved("backtrack_obsidian_vault")
			v_door.visible = false
			state.play_sfx("anvil_strike", 0.96)
			state.play_sfx("unpetrify", 0.90)
			state.shake_camera(0.36)
			state.notify_causality("OBSIDIAN VAULT UNSEALED!", "Claimed King Solmere's Crown-Crest (+30 HP & +12% Parry Crit)!")
			state.narrate("Rowan's blazing SOLARIS RUNEBLADE melts the volcanic seal! Inside gleams KING SOLMERE'S CROWN-CREST (+30 Max HP & +12% Critical Parry Damage!)", "Narrator", 8.5)
		else:
			state.narrate("Heavy black volcanic iron stamped with a glowing Sun-Anvil emblem seals this mountain vault. Ordinary steel cannot pierce its heat-forged lock...", "Narrator", 6.5)
	)


# ============================================================================
# 4 COLLECTIBLE WHISPERING LORE SCROLLS (Deepen the Mask of Eternity Story!)
# ============================================================================
func _build_lore_scrolls() -> void:
	var scrolls := [
		[Vector3(24.8, 0.0, 19.2), "Miller's Journal", "scroll_mill", "A damp parchment tucked near the Watermill: 'The old smith swears a fallen star-knight hid Kieran's blade behind the millstones a century ago. Only Sun-Sight reveals the stepping runes in the reeds.'"],
		[Vector3(-12.2, 0.0, -18.5), "Watchman's Final Dispatch", "scroll_watch", "Scrawled hurriedly before the curse: 'The Hollow Warden crept out of the bramble mist the moment the Mask cracked! Remember the old drill: raise your shield the instant it strikes to Sun-Parry and stagger it open!'"],
		[Vector3(17.5, 0.0, -21.5), "Fae-Touched Verse", "scroll_fae", "Silver ink shimmers on birch bark: 'East of the Belltower stand three Singing Stones. Let the smallest ring answer first, climbing toward the highest spire.'"],
		[Vector3(-6.2, 0.0, -37.2), "Royal Astronomer's Note", "scroll_gate", "Sealed with cracked gold wax: 'When the Mask of Eternity shatters, its shards seek hearts untouched by greed. Bear the Runes of Dawn, Iron, and Light to the Sunstone Arch to bridge the chasm to the High Castle.'"],
	]
	var paper_m := Sculpt._flat_mat(Color(0.95, 0.88, 0.68), 0.5, 0.0, Color(0.95, 0.80, 0.36), 1.3)
	for sc in scrolls:
		var spos: Vector3 = sc[0]
		var stitle: String = String(sc[1])
		var skey: String = String(sc[2])
		var stext: String = String(sc[3])
		var sc_found: bool = state != null and bool(state.flags.get(skey, false))
		var inter := _new_inter()
		inter.position = spos
		inter.display_name = "Chronicle Scroll: %s" % stitle
		inter.action_verb = "Read"
		inter.interact_range = 3.5
		inter.lore_key = skey
		inter.is_active = not sc_found
		inter.setup_collider(Vector3(1.3, 1.5, 1.3), Vector3(0, 0.75, 0))
		add_child(inter)

		var roll := Sculpt._cyl(0.08, 0.08, 0.44, Vector3(0, 0.62, 0), paper_m, 10)
		roll.rotation_degrees = Vector3(24, 0, 72)
		roll.visible = not sc_found
		inter.add_child(roll)
		_floating_props.append({"node": roll, "base_y": 0.62, "phase": randf() * TAU, "spin": 1.4})

		inter.set_callbacks(func(self_inter: Node3D, _p: Node3D, _sel: String) -> void:
			if not bool(state.flags.get(skey, false)):
				state.flags[skey] = true
				state.lore_scrolls_found += 1
				state.add_coins(1)
			state.play_sfx("pickup", 0.75)
			self_inter.is_active = false
			self_inter.set_targeted(false)
			roll.visible = false
			state.narrate(stext, "Chronicle (%d/4)" % state.lore_scrolls_found, 8.5)
		)


# ============================================================================
# ZONE DISCOVERY BANNERS (AAA Landmarks Pop-In Title Cards!)
# ============================================================================
func _check_zone_discovery() -> void:
	if state == null or state.in_title_screen:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var p := player.global_position
	var zones := [
		["village_square", Vector3(0.0, 0.0, 13.0), 10.5, "SOLMERE VILLAGE SQUARE", "Petrified Heart of the Vale"],
		["torin_forge", Vector3(-11.8, 0.0, 26.8), 7.5, "BLACKSMITH TORIN'S FORGE", "Undying Embers & Runed Steel"],
		["wishing_well", Vector3(14.5, 0.0, 26.8), 6.5, "WISHING WELL OF ECHOES", "Offer Ancient Gold for a Boon"],
		["aldric_tower", Vector3(-25.0, 0.0, 5.5), 9.5, "WIZARD ALDRIC'S SANCTUM", "Stained-Glass Tower of Alchemy"],
		["belltower", Vector3(13.5, 0.0, -5.8), 7.0, "SOLMERE VESPERS BELLTOWER", "Its Toll Shakes the Bramble Curse"],
		["watermill", Vector3(28.5, 0.0, 15.0), 8.5, "THE OLD WATERMILL", "Whispering Brook & Hidden Cache"],
		["standing_stones", Vector3(31.2, 0.0, -9.5), 7.5, "THE SINGING STANDING STONES", "Three Chords of the Ancient Vale"],
		["watchtower", Vector3(-20.0, 0.0, -21.0), 11.5, "HAUNTED WATCHTOWER RUINS", "Domain of the Hollow Warden"],
		["fairy_ring", Vector3(14.5, 0.0, -24.5), 6.8, "MOONLIT FAIRY RING", "Sanctuary of the Northern Pines"],
		["sunstone_gate", Vector3(0.0, 0.0, -39.5), 9.5, "THE SUNSTONE GATE", "Threshold to the High Castle"],
		["aurelion_glade", Vector3(-56.0, 0.0, 24.0), 12.0, "STAG-WRAITH'S GLADE", "Territory of Aurelion, Spirit of the Woods"],
		["moon_grotto", Vector3(-54.0, 0.0, 54.0), 11.0, "SUNKEN MOON-GROTTO", "Ancient Tidal Socket of the Old Kingdom"],
		["obsidian_vault", Vector3(54.0, 0.0, -54.0), 11.0, "SEALED OBSIDIAN VAULT", "Volcanic Crest of King Solmere"],
	]
	for z in zones:
		var center: Vector3 = z[1]
		if Vector2(p.x - center.x, p.z - center.z).length() <= float(z[2]):
			state.enter_zone(String(z[0]), String(z[3]), String(z[4]))
			break
	# Era-accented Spoken Proximity Greetings when walking near Solmere's major NPCs!
	if state.is_victory_party():
		state.try_proximity_greeting("aldric_party", Vector3(-23.2, 0.0, 2.5), p, 11.0, "Wizard Aldric", "Huzzah, Rowan! The Sun Mask shines whole once more! Look how Solmere dances in golden light!", "aldric_party_greet")
		state.try_proximity_greeting("garrick_party", Vector3(-5.2, 0.0, 18.0), p, 9.5, "Watchman Garrick", "Three cheers for Rowan, Champion of Solmere! The Watch lays down its halberds for a grand feast tonight!", "garrick_party_greet")
		state.try_proximity_greeting("bram_party", Vector3(6.8, 0.0, 15.6), p, 9.5, "Baker Bram", "Hot sweet-berry pies and golden hearth loaves for everyone! Come have a slice, Rowan—ye saved the whole village!", "bram_party_greet")
		state.try_proximity_greeting("torin_party", Vector3(-11.6, 0.0, 28.3), p, 9.5, "Blacksmith Torin", "Ha-ha! No more cursed iron tonight, lad! I've traded me war-hammer for a goblet of warm cider—well struck, Rowan!", "torin_party_greet")
	elif bool(state.flags.get("aldric_restored", false)):
		state.try_proximity_greeting("aldric_ch1", Vector3(-23.2, 0.0, 2.5), p, 10.5, "Wizard Aldric", "Ah, young Rowan! Come close to the warmth, lad. The Sun-Shard burns bright in thy keeping.", "aldric_ch1_greet")
	else:
		state.try_proximity_greeting("aldric_pet", Vector3(-23.2, 0.0, 2.5), p, 10.5, "Wizard Aldric", "Rowan... hear mine echo through the granite... My grimoire lies open by the cauldron. Brew the Sun-Dew, lest the dark take all!", "aldric_petrified_greet")
	if not state.is_victory_party():
		state.try_proximity_greeting("garrick_ch1", Vector3(-5.2, 0.0, 18.0), p, 8.2, "Watchman Garrick", "Hold the northern road! Look to the High Castle—the sky itself is splitting!", "garrick_greet")
		state.try_proximity_greeting("bram_ch1", Vector3(6.8, 0.0, 15.6), p, 8.2, "Baker Bram", "Fresh hearth loaves from the stone oven—wait, what's that dreadful rumble in the clouds?", "bram_greet")
		state.try_proximity_greeting("torin_ch1", Vector3(-11.6, 0.0, 28.3), p, 8.5, "Blacksmith Torin", "Strike the iron while it glows! Cold steel won't bite the shadows out in the mist!", "torin_greet")


# ============================================================================
# POST-VICTORY SOLMERE MIDSUMMER FESTIVAL (LIVING VILLAGE, FEAST & HAPPY ANIMALS!)
# ============================================================================
func _build_vale_party_festival() -> void:
	_dawn_target = 1.0
	_dawn_curr = 1.0
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("dawn_progress", 1.0)
	if _env != null:
		_env.ambient_light_color = Color(0.62, 0.56, 0.44)
		_env.ambient_light_energy = 1.12
		_env.fog_light_color = Color(0.76, 0.64, 0.42)
		_env.fog_depth_end = 135.0
		_env.volumetric_fog_density = 0.005

	# Grand Festival Bunting Garlands, Floating Sky-Lanterns, Rainbow Confetti & Fireworks!
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.0, 13.0), 15.2, 10))
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.0, 34.0), 10.5, 6))

	# Festive Banquet Tables piled with golden loaves, pies & warm candles!
	var t1 := Sculpt.build_feast_table()
	t1.position = Vector3(-6.2, 0.0, 12.2)
	t1.rotation_degrees.y = 75.0
	add_child(t1)
	var t2 := Sculpt.build_feast_table()
	t2.position = Vector3(6.4, 0.0, 11.4)
	t2.rotation_degrees.y = -72.0
	add_child(t2)

	# 8 Living Celebrating Solmere Villagers dancing & cheering around the Square (each with their own regional voice!)
	var folk := [
		[Vector3(-3.6, 0.0, 15.8), 25.0, Color(0.84, 0.24, 0.28), "Festive Villager Clara", "Huzzah for Rowan! The stone melted right off my rose garden—come dance by the fountain!", "npc_clara"],
		[Vector3(3.8, 0.0, 16.2), -30.0, Color(0.22, 0.64, 0.36), "Fiddler Finn", "Hear that Midsummer Jig, Rowan? Even the Singing Stones are humming along!", "npc_finn"],
		[Vector3(-4.4, 0.0, 9.8), 115.0, Color(0.92, 0.66, 0.18), "Miller Owen", "The Watermill's turning sweet golden flour for the whole kingdom's feast!", "npc_owen"],
		[Vector3(4.5, 0.0, 9.2), -125.0, Color(0.32, 0.48, 0.86), "Tavernkeeper Maeve", "Free spiced cider and berry tarts for the Hero of the Vale!", "npc_maeve"],
		[Vector3(-8.4, 0.0, 14.0), 82.0, Color(0.66, 0.32, 0.78), "Herbalist Nora", "My sun-herbs and mooncaps are blooming twice as bright under the restored Mask!", "npc_nora"],
		[Vector3(8.5, 0.0, 13.5), -88.0, Color(0.24, 0.68, 0.68), "Shepherd Tom", "Look over yonder—even those wicked bramble monsters turned into bouncing bunnies and foxes!", "npc_tom"],
		[Vector3(-2.6, 0.0, 32.0), 15.0, Color(0.88, 0.42, 0.22), "Neighbour Pip", "Welcome home to Solmere, Rowan! The whole village is alive again!", "npc_pip"],
		[Vector3(3.2, 0.0, 31.8), -20.0, Color(0.42, 0.72, 0.30), "Orchardist Meg", "Visit the Marshes, Forges, and Boreas too—every land is throwing a festival!", "npc_meg"],
	]
	for fd in folk:
		var inter := _new_inter()
		inter.position = fd[0]
		inter.rotation_degrees.y = float(fd[1])
		inter.display_name = String(fd[3])
		inter.action_verb = "Cheer with"
		inter.interact_range = 3.8
		inter.setup_collider(Vector3(1.4, 2.2, 1.4), Vector3(0, 1.0, 0))
		add_child(inter)
		var v := Sculpt.build_party_villager(fd[2])
		inter.add_child(v)
		_party_dancers.append(v)
		var msg := String(fd[4])
		var nm := String(fd[3])
		var vid := String(fd[5])
		var vpos: Vector3 = fd[0]
		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			state.play_sfx("party_pet", 0.64, 0.08)
			state.speak(msg, nm, vid, 6.0, vpos + Vector3(0, 1.8, 0))
		)

	# Extra Happy Festival Animals right in Solmere Square & Aurelion's Restored Glade!
	for ap in [
		[Vector3(-2.4, 0.1, 20.5), "Bramble Spriggan", false, ""],
		[Vector3(2.8, 0.1, 19.8), "Bramble Stalker", false, ""],
		[Vector3(0.0, 0.1, 7.2), "Meadow Spriggan", false, ""],
		[Vector3(-56.0, 0.1, 24.0), "Aurelion, the Stag-Wraith", true, "stag"],
	]:
		var crit: CharacterBody3D = SprigganScr.new()
		crit.set("state", state)
		crit.position = ap[0]
		crit.set("display_name", ap[1])
		crit.set("is_mystical_beast", ap[2])
		crit.set("creature_form", ap[3])
		add_child(crit)


func _make_ghost_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _make_box_mesh(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _make_flat_decal(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := _make_box_mesh(size, pos, mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_static_box(size: Vector3, pos: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	body.add_child(_make_box_mesh(size, Vector3.ZERO, mat))
	return body
