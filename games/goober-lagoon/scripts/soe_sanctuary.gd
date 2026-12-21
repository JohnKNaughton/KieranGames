extends Node3D
## Shard of Eternity — CHAPTER V: THE HIGH CASTLE & SANCTUARY OF THE SUN (4x Expanded!)
## Soaring celestial marble cathedral (220x220m), Wizard Aldric reunion (spoiler-free),
## Mystical Beast: Seraph-Umbra the Winged Eclipse Griffin (Solaris Prism Key!),
## Hall of Four Shards with glowing elemental floor conduits, Twin Sun-Eye Eclipse Seals,
## FINAL PARRY BOSS: Malakor the Eclipse Usurper, and Reforging the Mask of Eternity!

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
var _dawn_curr: float = 0.08
var _dawn_target: float = 0.08
var _flicker_lights: Array[Dictionary] = []
var _floating_props: Array[Dictionary] = []
var _aldric_eyelids: Array = []
var _aldric_blink: float = 3.0
var _aldric_talks: int = 0

var _eclipse_barrier_vis: Node3D
var _eclipse_barrier_body: StaticBody3D
var _seal_lights: Array[OmniLight3D] = []
var _mask_orb_root: Node3D
var _mask_whole_vis: Node3D
var _altar_inter: Node3D
var _celebration_fx: CPUParticles3D

var _wisp_root: Node3D
var _wisp_wing_l: Node3D
var _wisp_wing_r: Node3D
var _wisp_guide_timer: float = 0.0
var _wisp_guide_target: Vector3 = Vector3.ZERO
var _zone_timer: float = 0.0
var _party_dancers: Array[Node3D] = []


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_sanctuary_environment()
	_build_celestial_cathedral()
	_build_arrival_arch_and_aldric()
	_build_seraph_courtyard()
	_build_hall_of_four_shards()
	_build_twin_eclipse_seals()
	_build_altar_and_malakor()
	_build_lumina_wisp()
	DungeonsScr.attach_to_realm(self, state, 5, _env)
	if state != null and state.is_victory_party():
		_build_sanctuary_coronation_party()
	if state != null:
		if bool(state.flags.get("mask_reforged", false)):
			_dawn_target = 1.0
		state.sun_sight_triggered.connect(_on_sun_sight_guide)


func _new_inter() -> Node3D:
	var n: Node3D = InterScr.new()
	n.set("state", state)
	return n


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	if _sky_mat != null and absf(_dawn_curr - _dawn_target) > 0.002:
		_dawn_curr = lerpf(_dawn_curr, _dawn_target, clampf(delta * 0.65, 0.0, 1.0))
		_sky_mat.set_shader_parameter("dawn_progress", _dawn_curr)

	if _env != null and state != null:
		var reforged: bool = bool(state.flags.get("mask_reforged", false))
		if not bool(state.in_dungeon):
			var sight_bonus := 16.0 if float(state.sun_sight_timer) > 0.0 else 0.0
			var lantern_bonus := 10.0 if bool(state.has_frostfire_lantern) else 0.0
			var target_end := 130.0 if reforged else (32.0 + sight_bonus + lantern_bonus)
			_env.fog_depth_end = lerpf(_env.fog_depth_end, target_end, clampf(delta * 1.8, 0.0, 1.0))
			var target_vden := 0.008 if reforged else (0.014 if float(state.sun_sight_timer) > 0.0 else 0.026)
			_env.volumetric_fog_density = lerpf(_env.volumetric_fog_density, target_vden, clampf(delta * 1.8, 0.0, 1.0))

		var sight_on: bool = float(state.sun_sight_timer) > 0.0 or state.has_item("solaris_prism")
		for si in _seal_lights.size():
			var sl := _seal_lights[si]
			if is_instance_valid(sl):
				var broken_k := "eclipse_seal_%d" % si
				if bool(state.flags.get(broken_k, false)):
					sl.light_color = Color(0.42, 1.0, 0.66)
					sl.light_energy = 2.4
				elif sight_on:
					sl.light_color = Color(1.0, 0.88, 0.36)
					sl.light_energy = 3.8 + sin(t * 7.5) * 0.8
				else:
					sl.light_color = Color(0.56, 0.22, 0.88)
					sl.light_energy = 1.4

	_aldric_blink -= delta
	var ab := _aldric_blink <= 0.13
	if _aldric_blink <= 0.0:
		_aldric_blink = randf_range(3.0, 5.4)
	for lid in _aldric_eyelids:
		if is_instance_valid(lid):
			(lid as Node3D).scale.y = 1.45 if ab else 0.05
			(lid as Node3D).position.y = 0.028 if ab else 0.036

	if _mask_orb_root != null:
		_mask_orb_root.rotation.y += delta * (1.8 if bool(state.flags.get("mask_reforged", false)) else 0.85)
		_mask_orb_root.position.y = 3.35 + sin(t * 2.2) * 0.18

	for entry in _flicker_lights:
		var lt: OmniLight3D = entry["light"]
		if is_instance_valid(lt):
			lt.light_energy = float(entry["base"]) + sin(t * 6.0 + float(entry["phase"])) * 0.22
	for fp in _floating_props:
		var nd: Node3D = fp["node"]
		if is_instance_valid(nd) and nd.visible:
			nd.position.y = float(fp["base_y"]) + sin(t * 2.4 + float(fp["phase"])) * 0.14
			nd.rotate_y(delta * float(fp["spin"]))
	for di in _party_dancers.size():
		var dn := _party_dancers[di]
		if is_instance_valid(dn):
			dn.position.y = absf(sin(t * 4.8 + float(di) * 1.1)) * 0.15
			dn.rotation.z = sin(t * 2.4 + float(di)) * 0.05

	_update_lumina_wisp(delta, t)
	_zone_timer += delta
	if _zone_timer >= 0.35:
		_zone_timer = 0.0
		_check_sanctuary_zones()


# ============================================================================
# 1. CELESTIAL ECLIPSE-TO-DAWN SANCTUARY ENVIRONMENT
# ============================================================================
func _build_sanctuary_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky_mat = Shaders.make_twilight_sky_material()
	_sky_mat.set_shader_parameter("horizon_color", Color(0.28, 0.18, 0.40))
	_sky_mat.set_shader_parameter("mid_sky_color", Color(0.12, 0.09, 0.24))
	_sky_mat.set_shader_parameter("halo_violet", Color(0.96, 0.72, 0.30))
	_sky_mat.set_shader_parameter("dawn_progress", _dawn_curr)
	sky.sky_material = _sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.32, 0.26, 0.44)
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.tonemap_white = 4.8

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.20, 0.14, 0.30)
	env.fog_light_energy = 0.94
	env.fog_depth_begin = 8.0
	env.fog_depth_end = 32.0
	env.fog_depth_curve = 1.15
	env.fog_sky_affect = 0.68

	env.glow_enabled = true
	env.glow_intensity = 0.40
	env.glow_bloom = 0.07
	env.glow_hdr_threshold = 1.32
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.06
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.45
	env.ssao_detail = 0.65

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.026
	env.volumetric_fog_albedo = Color(0.36, 0.26, 0.48)
	env.volumetric_fog_emission = Color(0.05, 0.035, 0.06)
	env.volumetric_fog_anisotropy = 0.66
	env.volumetric_fog_length = 46.0

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.light_energy = 1.08
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.66
	sun.shadow_blur = 1.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.rotation_degrees = Vector3(-42.0, -24.0, 0.0)
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.68, 0.54, 0.96)
	rim.light_energy = 0.34
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-20.0, 152.0, 0.0)
	add_child(rim)


# ============================================================================
# 2. 4X EXPANDED GOLDEN-MARBLE CATHEDRAL NAVE, CLOUD SEA & STAINED GLASS (220x220m!)
# ============================================================================
func _build_celestial_cathedral() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(220.0, 2.0, 220.0)
	col.shape = bs
	col.position = Vector3(0.0, -1.0, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)

	var cloud_m := Sculpt._flat_mat(Color(0.24, 0.18, 0.38), 0.90, 0.0, Color(0.36, 0.22, 0.52), 0.65)
	add_child(_make_flat_decal(Vector3(214.0, 0.12, 214.0), Vector3(0.0, -0.14, 0.0), cloud_m))

	var gmar := Tex.make_material("gold_marble", Color(0.88, 0.84, 0.76), 0.54, 0.12, Vector3(0.32, 0.32, 0.32), true, 0.80)
	var path_ns := Tex.make_material("gold_marble", Color(0.86, 0.82, 0.76), 0.56, 0.12, Vector3(3.0, 26, 1))
	var path_ew := Tex.make_material("gold_marble", Color(0.86, 0.82, 0.76), 0.56, 0.12, Vector3(18, 2.8, 1))
	var gold := Sculpt._flat_mat(Color(0.98, 0.82, 0.34), 0.24, 0.88, Color(0.9, 0.68, 0.20), 0.40)
	var stained := Tex.make_material("stained_glass", Color.WHITE, 0.22, 0.10, Vector3(2, 3, 1))
	stained.emission_enabled = true
	stained.emission_texture = Tex.get_texture("stained_glass")
	stained.emission = Color(1.0, 0.86, 0.60)
	stained.emission_energy_multiplier = 2.15
	stained.disable_fog = true

	# Grand Celestial Nave + Outer Seraph Courtyard + Wide Transept Wings + Altar Dais
	add_child(_make_flat_decal(Vector3(18.0, 0.18, 86.0), Vector3(0.0, 0.09, 32.0), path_ns))
	add_child(_make_flat_decal(Vector3(28.0, 0.18, 5.4), Vector3(-14.0, 0.09, 44.0), path_ew))
	add_child(_make_flat_decal(Vector3(92.0, 0.18, 9.0), Vector3(0.0, 0.09, -8.0), path_ew))
	add_child(_make_flat_decal(Vector3(10.0, 0.18, 48.0), Vector3(0.0, 0.09, -34.0), path_ns))
	for sd in [
		[Vector3(-26.0, 0.0, 44.0), 11.6],
		[Vector3(0.0, 0.0, -64.0), 15.2],
		[Vector3(-42.0, 0.0, -8.0), 10.6],
		[Vector3(42.0, 0.0, -8.0), 10.6],
	]:
		var da := Assets.instantiate("arena_dais", null, {
			"PrimaryStone": gmar,
			"TrimStone": gold,
			"AccentRing": {"albedo": Color(1.0, 0.86, 0.36), "emit": Color(1.0, 0.78, 0.24), "emit_pow": 0.95},
		})
		if da != null:
			da.position = sd[0]
			var r: float = float(sd[1])
			da.scale = Vector3(r, 1.0, r)
			add_child(da)
		else:
			add_child(Sculpt._cyl(float(sd[1]), float(sd[1]) + 0.9, 0.24, (sd[0] as Vector3) + Vector3(0, 0.11, 0), gmar, 20))

	for cz in [62.0, 46.0, 30.0, 14.0, -24.0, -44.0]:
		for sx: float in [-9.4, 9.4]:
			var cpil := Assets.instantiate("dungeon_pillar", null, {"PrimaryStone": gmar, "TrimStone": gold})
			if cpil != null:
				cpil.position = Vector3(sx, 0.0, cz)
				cpil.scale = Vector3(1.15, 1.55, 1.15)
				add_child(cpil)
			else:
				add_child(_make_static_box(Vector3(1.25, 11.5, 1.25), Vector3(sx, 5.75, cz), gmar))
			var lt := OmniLight3D.new()
			lt.light_color = Color(1.0, 0.84, 0.48)
			lt.light_energy = 1.45
			lt.omni_range = 14.0
			lt.position = Vector3(sx * 0.82, 4.8, cz)
			add_child(lt)
			_flicker_lights.append({"light": lt, "base": 1.45, "phase": randf() * TAU})
		add_child(_make_box_mesh(Vector3(20.0, 0.85, 0.95), Vector3(0, 11.6, cz), gold))

	# Giant Sculpted Gothic Stained Glass Windows flanking the Nave & towering behind the Altar!
	for wspec in [
		[Vector3(-10.2, 1.0, 22.0), 90.0, Vector3(1.0, 0.95, 1.0)],
		[Vector3(10.2, 1.0, 22.0), -90.0, Vector3(1.0, 0.95, 1.0)],
		[Vector3(0.0, 1.2, -78.0), 0.0, Vector3(1.62, 1.24, 1.2)],
	]:
		var swin := Assets.instantiate("gothic_stained_window", null, {"PrimaryStone": gmar, "StainedGlass": stained})
		if swin != null:
			swin.position = wspec[0]
			swin.rotation_degrees.y = float(wspec[1])
			swin.scale = wspec[2]
			add_child(swin)
		else:
			add_child(_make_box_mesh(Vector3(12.0, 10.5, 0.45), wspec[0] + Vector3(0, 5.5, 0), stained))
	var rose_lt := OmniLight3D.new()
	rose_lt.light_color = Color(1.0, 0.86, 0.56)
	rose_lt.light_energy = 2.6
	rose_lt.omni_range = 24.0
	rose_lt.position = Vector3(0.0, 7.6, -74.5)
	add_child(rose_lt)

	for b in [
		[Vector3(186, 8, 2), Vector3(0, 4, 86)],
		[Vector3(186, 8, 2), Vector3(0, 4, -86)],
		[Vector3(2, 8, 186), Vector3(-86, 4, 0)],
		[Vector3(2, 8, 186), Vector3(86, 4, 0)],
	]:
		add_child(_make_invisible_wall(b[0], b[1]))


# ============================================================================
# 3. ARRIVAL RETURN ARCH & REUNION WITH WIZARD ALDRIC (Spoiler-Free!)
# ============================================================================
func _build_arrival_arch_and_aldric() -> void:
	var gmar := Tex.make_material("gold_marble", Color.WHITE, 0.45)
	var arch := _new_inter()
	arch.position = Vector3(-6.2, 0.0, 67.6)
	arch.rotation_degrees.y = 62.0
	arch.display_name = "Ascension Return Arch (to Ch. IV Boreas)"
	arch.action_verb = "Return to Ch. IV via"
	arch.interact_range = 4.8
	arch.setup_collider(Vector3(6.0, 5.8, 2.4), Vector3(0, 2.9, 0))
	add_child(arch)
	var ret_arch := Assets.instantiate("realm_gate_arch", null, {"PrimaryStone": gmar})
	if ret_arch != null:
		ret_arch.scale = Vector3(1.05, 1.0, 1.0)
		arch.add_child(ret_arch)
	else:
		arch.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(-2.7, 3.0, 0), gmar))
		arch.add_child(_make_static_box(Vector3(1.2, 6.0, 1.2), Vector3(2.7, 3.0, 0), gmar))
		arch.add_child(_make_static_box(Vector3(7.2, 1.3, 1.4), Vector3(0, 6.2, 0), gmar))
	var pm := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(4.4, 5.4)
	pm.mesh = pq
	pm.position = Vector3(0, 3.0, 0)
	var pmat := Shaders.make_portal_material()
	pmat.set_shader_parameter("color_outer", Color(0.18, 0.56, 0.96))
	pmat.set_shader_parameter("color_inner", Color(0.76, 0.96, 1.0))
	pm.material_override = pmat
	arch.add_child(pm)
	arch.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		state.request_chapter_travel(4, false)
	)

	var aldric := _new_inter()
	aldric.position = Vector3(4.5, 0.16, 62.0)
	aldric.rotation_degrees.y = 146.0
	aldric.display_name = "Wizard Aldric of Solmere"
	aldric.action_verb = "Speak with"
	aldric.interact_range = 4.2
	aldric.lore_key = "aldric"
	aldric.setup_collider(Vector3(1.6, 2.4, 1.6), Vector3(0, 1.1, 0))
	add_child(aldric)
	var robe := Tex.make_material("star_velvet", Color.WHITE, 0.78, 0.0, Vector3(1.6, 1.6, 1.0))
	var vis := Sculpt.build_npc_sculpture(robe, "casting", true, false)
	if vis.has_meta("head"):
		var ah: Node3D = vis.get_meta("head")
		if ah != null and ah.has_meta("eyelids"):
			_aldric_eyelids = ah.get_meta("eyelids")
	aldric.add_child(vis)

	aldric.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		_aldric_talks += 1
		state.restore_all()
		state.play_sfx("fountain", 0.78)
		var is_won: bool = bool(state.flags.get("mask_reforged", false))
		var intro_txt := "Dawn breaks across all five realms! Every stone soul wakes anew—well done, Keeper of the Vale!" if is_won else "Behold the High Castle Sanctuary! Malakor's eclipse griffin patrols the western courtyard, four elemental floor conduits await thy Mask Shards down the nave, and twin violet seals veil the transepts!"
		var intro_v := "aldric_ch5_victory" if is_won else "aldric_ch5_intro"
		var opts := [
			{"label": "Who is Malakor, the Eclipse Usurper?", "reply": "Malakor was once High Keeper of the Sun Mask, consumed by dread of fading light. He shattered the Mask so none could wear it, and bound himself to eternal twilight atop the Altar.", "voice": "aldric_ch5_opt_lore"},
			{"label": "Tell me of the Eclipse Griffin.", "reply": "Seraph-Umbra, forged from stolen solar gold and shadow! Defeat it in the western courtyard to claim the Solaris Prism and lay bare both eclipse seals.", "voice": "aldric_ch5_opt_beast"},
			{"label": "How do we reforge the Mask of Eternity?", "reply": "Follow the glowing conduits in the Nave to set all four Shards onto their pedestals, shatter both Eclipse Seals in the West and East Transepts with Sun-Sight, then face Malakor and reforge the crown.", "voice": "aldric_ch5_opt_secrets"},
			{"label": "Lend me thy final counsel, Aldric. [Hint]", "kind": "hint"},
			{"label": "To the Altar of Eternity!", "kind": "bye", "reply": "Go with the dawn, Rowan. All five realms hold their breath.", "voice": "aldric_ch5_bye"},
		]
		state.open_npc_dialogue("Wizard Aldric", intro_txt, intro_v, opts, Vector3(4.5, 2.0, 62.0))
	)


# ============================================================================
# 4. MYSTICAL BEAST: SERAPH-UMBRA, THE WINGED ECLIPSE GRIFFIN (Outer West Courtyard!)
# ============================================================================
func _build_seraph_courtyard() -> void:
	var c := Vector3(-26.0, 0.16, 44.0)
	if not bool(state.flags.get("seraph_defeated", false)):
		var grif: CharacterBody3D = SprigganScr.new()
		grif.set("state", state)
		grif.position = c + Vector3(0, 0.2, 0)
		grif.set("display_name", "Seraph-Umbra, Eclipse Griffin")
		grif.set("is_mystical_beast", true)
		grif.set("creature_form", "griffin")
		grif.set("enemy_theme", "eclipse")
		grif.set("max_hp", 230.0)
		grif.set("attack_damage", 28.0)
		grif.set("move_speed", 4.4)
		grif.set("aggro_radius", 20.0)
		grif.set("leash_radius", 30.0)
		grif.defeated.connect(func(_p: Vector3) -> void:
			state.flags["seraph_defeated"] = true
			if not state.has_item("solaris_prism"):
				state.add_item("solaris_prism")
			state.restore_all()
			state.add_coins(10)
			state.play_sfx("unpetrify", 0.96)
			state.save_progress()
			state.narrate("SERAPH-UMBRA DISSOLVES IN GOLDEN FEATHERS! You claim the SOLARIS PRISM KEY (100% HP/MP restored + permanently exposes both Transept Eclipse Seals!)", "Narrator", 8.5, c + Vector3(0, 2.2, 0))
		)
		add_child(grif)


# ============================================================================
# 5. PUZZLE 1 — HALL OF FOUR SHARDS (Glowing Floor Conduits to the Altar!)
# ============================================================================
func _build_hall_of_four_shards() -> void:
	var gmar := Tex.make_material("gold_marble", Color.WHITE, 0.42, 0.2)
	var pdefs := [
		[Vector3(-6.4, 0.16, 28.0), "Pedestal of Sun", Color(1.0, 0.86, 0.34), "shard_ped_0"],
		[Vector3(6.4, 0.16, 28.0), "Pedestal of Tides", Color(0.32, 0.96, 0.88), "shard_ped_1"],
		[Vector3(-6.4, 0.16, 12.0), "Pedestal of Embers", Color(1.0, 0.54, 0.16), "shard_ped_2"],
		[Vector3(6.4, 0.16, 12.0), "Pedestal of Frost", Color(0.56, 0.92, 1.0), "shard_ped_3"],
	]
	for pd in pdefs:
		var ppos: Vector3 = pd[0]
		var pname: String = String(pd[1])
		var pcol: Color = pd[2]
		var fk: String = String(pd[3])
		var already: bool = bool(state.flags.get(fk, false))

		# Glowing elemental floor conduit connecting pedestal straight toward the center line (blazes bright once placed!)
		var cmat := Sculpt._flat_mat(pcol, 0.15, 0.3, pcol, 3.2 if already else 0.7).duplicate() as StandardMaterial3D
		add_child(_make_flat_decal(Vector3(absf(ppos.x), 0.12, 0.32), Vector3(ppos.x * 0.5, 0.15, ppos.z), cmat))

		var inter := _new_inter()
		inter.position = ppos
		inter.display_name = pname
		inter.action_verb = "Resonate Shard at"
		inter.interact_range = 4.2
		inter.is_active = not already
		inter.setup_collider(Vector3(2.2, 2.6, 2.2), Vector3(0, 1.2, 0))
		add_child(inter)
		var sp_ped := Assets.instantiate("shard_pedestal", null, {"PrimaryStone": gmar, "AccentGlow": cmat})
		if sp_ped != null:
			inter.add_child(sp_ped)
		else:
			inter.add_child(Sculpt._cyl(0.60, 0.80, 1.20, Vector3(0, 0.60, 0), gmar, 10))
			inter.add_child(Sculpt._cyl(0.66, 0.66, 0.14, Vector3(0, 1.15, 0), cmat, 10))
		var s_gem := Sculpt._sphere(0.36, Vector3(0, 1.86, 0), Sculpt._flat_mat(pcol, 0.1, 0.25, pcol, 3.6), Vector3(0.75, 1.45, 0.75), 8, 6)
		s_gem.visible = already
		inter.add_child(s_gem)
		_floating_props.append({"node": s_gem, "base_y": 1.86, "phase": randf() * TAU, "spin": 2.2})

		var bmat := _make_ghost_mat(pcol)
		bmat.albedo_color.a = 0.42
		var beam := Sculpt._cyl(0.16, 0.24, 15.0, Vector3(0, 9.0, 0), bmat, 10)
		beam.visible = already
		inter.add_child(beam)

		var lt := OmniLight3D.new()
		lt.light_color = pcol
		lt.light_energy = 2.8 if already else 0.5
		lt.omni_range = 10.5
		lt.position = Vector3(0, 2.1, 0)
		inter.add_child(lt)

		inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get(fk, false)):
				state.narrate("%s sings toward the Altar of Eternity." % pname, "Narrator", 3.5)
				return
			state.flags[fk] = true
			var cnt := int(state.flags.get("sanctuary_shards_placed", 0)) + 1
			state.flags["sanctuary_shards_placed"] = cnt
			s_gem.visible = true
			beam.visible = true
			cmat.emission_energy_multiplier = 3.4
			lt.light_energy = 2.8
			si.is_active = false
			si.set_targeted(false)
			state.play_sfx("rune_slot", 0.96)
			state.shake_camera(0.28)
			state.rumble(0.36, 0.58, 0.24)
			if cnt >= 4:
				state.record_puzzle_solved("sanctuary_four_shards")
				state.play_sfx("wish_chime", 0.96)
				state.narrate("ALL FOUR MASK SHARDS RESONATE ACROSS THE CATHEDRAL NAVE!", "Narrator", 6.5)
			else:
				state.narrate("%s awakens! (%d/4 Shards placed)" % [pname, cnt], "Narrator", 4.5)
			_check_eclipse_barrier()
			state.save_progress()
			state.refresh_objective()
		)


# ============================================================================
# 6. PUZZLE 2 — TWIN SUN-EYE ECLIPSE MIRROR SEALS (West & East Transepts!)
# ============================================================================
func _build_twin_eclipse_seals() -> void:
	var gmar := Tex.make_material("gold_marble", Color.WHITE, 0.42, 0.2)
	var sun_eye_m := Sculpt._flat_mat(Color(1.0, 0.88, 0.36), 0.12, 0.3, Color(1.0, 0.78, 0.24), 3.0)
	var defs := [
		[Vector3(-42.0, 0.16, -8.0), "West Eclipse Mirror Seal", "West Eclipse Knight", Vector3(-32.0, 0.2, -8.0), 0],
		[Vector3(42.0, 0.16, -8.0), "East Eclipse Mirror Seal", "East Eclipse Knight", Vector3(32.0, 0.2, -8.0), 1],
	]
	for d in defs:
		var pos: Vector3 = d[0]
		var sname: String = String(d[1])
		var kname: String = String(d[2])
		var kpos: Vector3 = d[3]
		var idx: int = int(d[4])
		var fk := "eclipse_seal_%d" % idx
		var broken: bool = bool(state.flags.get(fk, false))

		var inter := _new_inter()
		inter.position = pos
		inter.display_name = sname
		inter.action_verb = "Shatter"
		inter.interact_range = 4.4
		inter.is_active = not broken
		inter.setup_collider(Vector3(2.6, 3.4, 2.6), Vector3(0, 1.5, 0))
		add_child(inter)
		var es_glb := Assets.instantiate("eclipse_seal_stand", null, {"PrimaryStone": gmar})
		if es_glb != null:
			inter.add_child(es_glb)
		else:
			inter.add_child(Sculpt._cyl(0.68, 0.88, 1.18, Vector3(0, 0.59, 0), gmar, 10))
			var eye_ring := MeshInstance3D.new()
			var etm := TorusMesh.new()
			etm.inner_radius = 0.42
			etm.outer_radius = 0.52
			eye_ring.mesh = etm
			eye_ring.position = Vector3(0, 3.6, 0)
			eye_ring.rotation_degrees.x = 90.0
			eye_ring.material_override = sun_eye_m
			inter.add_child(eye_ring)
		var orb := Sculpt._sphere(0.64, Vector3(0, 2.08, 0), Sculpt._flat_mat(Color(0.56, 0.20, 0.90), 0.15, 0.3, Color(0.52, 0.18, 0.96), 3.0), Vector3.ONE, 14, 10)
		orb.visible = not broken
		inter.add_child(orb)
		inter.add_child(Sculpt._sphere(0.20, Vector3(0, 3.6, 0), sun_eye_m, Vector3.ONE, 10, 8))

		var sl := OmniLight3D.new()
		sl.light_color = Color(0.56, 0.22, 0.88)
		sl.light_energy = 1.6
		sl.omni_range = 11.0
		sl.position = Vector3(0, 2.2, 0)
		inter.add_child(sl)
		_seal_lights.append(sl)

		inter.set_callbacks(func(si: Node3D, _p: Node3D, _sel: String) -> void:
			if bool(state.flags.get(fk, false)):
				state.narrate("%s is already shattered." % sname, "Narrator", 3.5)
				return
			if float(state.sun_sight_timer) <= 0.0 and not state.has_item("solaris_prism"):
				state.narrate("Shadow veils the seal beneath a hovering golden Sun-Eye emblem—ordinary blows pass right through...", "Narrator", 6.0)
				return
			state.flags[fk] = true
			orb.visible = false
			si.is_active = false
			si.set_targeted(false)
			state.play_sfx("unpetrify", 0.96)
			state.shake_camera(0.38)
			state.rumble(0.45, 0.72, 0.30)
			var both: bool = bool(state.flags.get("eclipse_seal_0", false)) and bool(state.flags.get("eclipse_seal_1", false))
			if both:
				state.record_puzzle_solved("sanctuary_eclipse_seals")
			state.narrate("SHATTER! Golden solar light breaks the %s!" % sname, "Narrator", 6.0)
			_check_eclipse_barrier()
			state.save_progress()
			state.refresh_objective()
		)

		var kn: CharacterBody3D = SprigganScr.new()
		kn.set("state", state)
		kn.position = kpos
		kn.set("display_name", kname)
		kn.set("enemy_theme", "eclipse")
		kn.set("max_hp", 130.0)
		kn.set("attack_damage", 26.0)
		kn.set("move_speed", 4.1)
		add_child(kn)


func _check_eclipse_barrier() -> void:
	if state == null:
		return
	var shards_ok: bool = int(state.flags.get("sanctuary_shards_placed", 0)) >= 4
	var seals_ok: bool = bool(state.flags.get("eclipse_seal_0", false)) and bool(state.flags.get("eclipse_seal_1", false))
	if shards_ok and seals_ok and not bool(state.flags.get("eclipse_barrier_broken", false)):
		state.flags["eclipse_barrier_broken"] = true
		if is_instance_valid(_eclipse_barrier_vis):
			_eclipse_barrier_vis.visible = false
		if is_instance_valid(_eclipse_barrier_body):
			_eclipse_barrier_body.collision_layer = 0
		state.play_sfx("portal_open", 1.0)
		state.shake_camera(0.55)
		state.notify_causality("ECLIPSE BARRIER SHATTERED!", "Malakor awaits at the Altar of Eternity!")
		state.narrate("THE ECLIPSE BARRIER SHATTERS IN GOLDEN FIRE! MALAKOR awaits at the Altar of Eternity!", "Narrator", 8.5, Vector3(0, 2.8, -32.0))


# ============================================================================
# 7. ECLIPSE BARRIER, FINAL BOSS MALAKOR & REFORGING THE MASK!
# ============================================================================
func _build_altar_and_malakor() -> void:
	var arena := Vector3(0.0, 0.16, -64.0)
	var gmar := Tex.make_material("gold_marble", Color.WHITE, 0.42, 0.2)
	var gold := Sculpt._flat_mat(Color(1.0, 0.84, 0.34), 0.16, 0.88, Color(1.0, 0.72, 0.22), 2.2)

	var b_broken: bool = bool(state.flags.get("eclipse_barrier_broken", false))
	var bar_m := _make_ghost_mat(Color(0.56, 0.22, 0.94))
	bar_m.albedo_color.a = 0.62
	_eclipse_barrier_vis = Node3D.new()
	_eclipse_barrier_vis.position = Vector3(0.0, 0.16, -32.0)
	_eclipse_barrier_vis.visible = not b_broken
	add_child(_eclipse_barrier_vis)
	_eclipse_barrier_vis.add_child(_make_box_mesh(Vector3(10.6, 6.4, 0.55), Vector3(0, 3.2, 0), bar_m))

	_eclipse_barrier_body = _make_invisible_wall(Vector3(16.0, 6.8, 1.5), Vector3(0, 3.2, -32.0))
	if b_broken:
		_eclipse_barrier_body.collision_layer = 0
	add_child(_eclipse_barrier_body)

	for i in range(6):
		var a := float(i) * TAU / 6.0 + 0.3
		var px := cos(a) * 12.6
		var pz := sin(a) * 12.6
		if absf(px) < 4.6 and pz > 5.0:
			continue
		add_child(_make_static_box(Vector3(1.3, 7.6, 1.3), arena + Vector3(px, 3.8, pz), gmar))

	var reforged: bool = bool(state.flags.get("mask_reforged", false))
	_altar_inter = _new_inter()
	_altar_inter.position = arena + Vector3(0.0, 0.0, -8.0)
	_altar_inter.display_name = "Altar of Eternity (Reforge the Mask!)"
	_altar_inter.action_verb = "Reforge the Mask at"
	_altar_inter.interact_range = 4.8
	_altar_inter.setup_collider(Vector3(3.2, 4.2, 3.2), Vector3(0, 2.0, 0))
	add_child(_altar_inter)

	_altar_inter.add_child(Sculpt._cyl(1.8, 2.4, 0.55, Vector3(0, 0.28, 0), gmar, 16))
	_altar_inter.add_child(Sculpt._cyl(1.1, 1.4, 1.25, Vector3(0, 1.15, 0), gmar, 14))
	_altar_inter.add_child(Sculpt._cyl(1.25, 1.25, 0.16, Vector3(0, 1.82, 0), gold, 14))

	_mask_orb_root = Node3D.new()
	_mask_orb_root.position = Vector3(0, 3.35, 0)
	_altar_inter.add_child(_mask_orb_root)
	var cols := [Color(1.0, 0.86, 0.34), Color(0.32, 0.96, 0.88), Color(1.0, 0.54, 0.16), Color(0.56, 0.92, 1.0)]
	for mi in range(4):
		var ma := float(mi) * TAU / 4.0
		var pm := PrismMesh.new()
		pm.size = Vector3(0.42, 0.78, 0.20)
		var shard_n := MeshInstance3D.new()
		shard_n.mesh = pm
		shard_n.position = Vector3(cos(ma) * 1.15, 0.0, sin(ma) * 1.15)
		shard_n.material_override = Sculpt._flat_mat(cols[mi], 0.1, 0.3, cols[mi], 3.4)
		_mask_orb_root.add_child(shard_n)

	_mask_whole_vis = Node3D.new()
	_mask_whole_vis.visible = reforged
	_mask_orb_root.add_child(_mask_whole_vis)
	var mask_glb := Assets.instantiate("mask_of_eternity")
	if mask_glb != null:
		mask_glb.scale = Vector3.ONE * 1.15
		_mask_whole_vis.add_child(mask_glb)
	else:
		_mask_whole_vis.add_child(Sculpt._sphere(0.68, Vector3.ZERO, gold, Vector3(0.85, 1.15, 0.38), 20, 14))

	var al := OmniLight3D.new()
	al.light_color = Color(1.0, 0.88, 0.46)
	al.light_energy = 3.6
	al.omni_range = 19.0
	al.position = Vector3(0, 3.4, 0)
	_altar_inter.add_child(al)

	_celebration_fx = CPUParticles3D.new()
	_celebration_fx.position = Vector3(0, 3.3, 0)
	_celebration_fx.emitting = reforged
	_celebration_fx.amount = 64
	_celebration_fx.lifetime = 2.6
	_celebration_fx.direction = Vector3(0, 1, 0)
	_celebration_fx.spread = 85.0
	_celebration_fx.initial_velocity_min = 3.0
	_celebration_fx.initial_velocity_max = 7.5
	_celebration_fx.gravity = Vector3(0, -1.8, 0)
	var cp := SphereMesh.new()
	cp.radius = 0.09
	cp.height = 0.18
	cp.material = gold
	_celebration_fx.mesh = cp
	_altar_inter.add_child(_celebration_fx)

	_altar_inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
		if not bool(state.flags.get("malakor_defeated", false)):
			state.narrate("Malakor's dark dominion still grips the Altar of Eternity!", "Narrator", 5.5)
			return
		if bool(state.flags.get("mask_reforged", false)):
			state.finale_shown = true
			state.finale_triggered.emit()
			return
		state.activate_victory_party()
		_mask_whole_vis.visible = true
		_celebration_fx.emitting = true
		_dawn_target = 1.0
		state.play_sfx("mask_reforge", 1.0)
		state.play_sfx("portal_open", 0.90)
		state.shake_camera(0.55)
		state.rumble(0.70, 0.98, 0.70)
		state.finale_shown = true
		state.finale_triggered.emit()
	)

	if not bool(state.flags.get("malakor_defeated", false)):
		var boss: CharacterBody3D = SprigganScr.new()
		boss.set("state", state)
		boss.position = arena + Vector3(0.0, 0.1, -1.0)
		boss.set("display_name", "Malakor, the Eclipse Usurper")
		boss.set("enemy_theme", "eclipse")
		boss.set("max_hp", 320.0)
		boss.set("attack_damage", 32.0)
		boss.set("move_speed", 4.5)
		boss.set("aggro_radius", 18.5)
		boss.set("leash_radius", 28.0)
		boss.set("is_elder", true)
		boss.defeated.connect(func(_p: Vector3) -> void:
			state.flags["malakor_defeated"] = true
			_dawn_target = 0.65
			state.save_progress()
			state.refresh_objective()
			state.narrate("MALAKOR FALLS IN GOLDEN LIGHT! Ascend to the ALTAR OF ETERNITY and REFORGE THE MASK!", "Narrator", 8.5, arena + Vector3(0, 3.0, -8.0))
		)
		add_child(boss)


# ============================================================================
# 8. LUMINA & ZONE BANNERS
# ============================================================================
func _build_lumina_wisp() -> void:
	_wisp_root = Sculpt.build_lumina_fairy()
	add_child(_wisp_root)
	_wisp_wing_l = _wisp_root.get_meta("wing_l") as Node3D
	_wisp_wing_r = _wisp_root.get_meta("wing_r") as Node3D


func _on_sun_sight_guide(_origin: Vector3) -> void:
	if state == null:
		return
	if bool(state.in_dungeon):
		_wisp_guide_target = DungeonsScr.get_dungeon_guide_target(state, 5)
		_wisp_guide_timer = 5.5
		state.play_sfx("wisp_chime", 0.65, 0.06)
		return
	if not bool(state.flags.get("seraph_defeated", false)):
		_wisp_guide_target = Vector3(-26.0, 2.2, 44.0)
	elif int(state.flags.get("sanctuary_shards_placed", 0)) < 4:
		_wisp_guide_target = Vector3(0.0, 2.2, 20.0)
	elif not bool(state.flags.get("eclipse_seal_0", false)):
		_wisp_guide_target = Vector3(-42.0, 2.2, -8.0)
	elif not bool(state.flags.get("eclipse_seal_1", false)):
		_wisp_guide_target = Vector3(42.0, 2.2, -8.0)
	else:
		_wisp_guide_target = Vector3(0.0, 3.0, -64.0)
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


func _check_sanctuary_zones() -> void:
	if state == null or state.in_title_screen:
		return
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or not is_instance_valid(player):
		return
	var p := player.global_position
	if Vector2(p.x + 26.0, p.z - 44.0).length() < 12.0:
		state.enter_zone("sanc_seraph", "SERAPH-UMBRA'S COURTYARD", "Roost of the Winged Eclipse Griffin")
	elif absf(p.x) < 11.0 and p.z < 34.0 and p.z > 6.0:
		state.enter_zone("sanc_nave", "HALL OF FOUR SHARDS", "Celestial Nave of the High Castle")
	elif Vector2(p.x + 42.0, p.z + 8.0).length() < 11.5:
		state.enter_zone("sanc_west", "WESTERN ECLIPSE TRANSEPT", "Mirror Seal of Shadow")
	elif Vector2(p.x - 42.0, p.z + 8.0).length() < 11.5:
		state.enter_zone("sanc_east", "EASTERN ECLIPSE TRANSEPT", "Mirror Seal of Dusk")
	elif Vector2(p.x, p.z + 64.0).length() < 15.0:
		state.enter_zone("sanc_altar", "THE ALTAR OF ETERNITY", "Throne of Malakor, the Eclipse Usurper")
	# Era-accented Spoken Proximity Greeting from Wizard Aldric!
	if state.is_victory_party():
		state.try_proximity_greeting("aldric_ch5_party", Vector3(4.5, 0.16, 62.0), p, 11.5, "Wizard Aldric", "Welcome to the Coronation of the Eternal Sun, Rowan! All five realms rejoice—step through any gate or open thy menu to join every festival across the kingdom!", "aldric_ch5_party_greet")
	else:
		state.try_proximity_greeting("aldric_ch5", Vector3(4.5, 0.16, 62.0), p, 10.5, "Wizard Aldric", "Rowan... at last we stand upon the threshold of Eternity. Step forward, champion.", "aldric_ch5_greet")


func _build_sanctuary_coronation_party() -> void:
	_dawn_target = 1.0
	_dawn_curr = 1.0
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("dawn_progress", 1.0)
	if _env != null:
		_env.ambient_light_color = Color(0.72, 0.64, 0.44)
		_env.ambient_light_energy = 1.15
		_env.fog_light_color = Color(0.88, 0.76, 0.48)
		_env.fog_depth_end = 140.0
		_env.volumetric_fog_density = 0.004
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 56.0), 12.0, 8))
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, 20.0), 14.0, 8))
	add_child(Sculpt.build_party_decorations(Vector3(0.0, 0.16, -64.0), 15.0, 10))
	for fx in [-5.6, 5.6]:
		var ft := Sculpt.build_feast_table()
		ft.position = Vector3(fx, 0.16, 54.0)
		ft.rotation_degrees.y = 90.0
		add_child(ft)
	# Reunite Corvus, Borin & Lyra right in the Royal Cathedral for the Coronation Party!
	for guest in [
		[Vector3(-4.5, 0.16, 60.5), 34.0, Color(0.14, 0.34, 0.36), "ferryman", "Ferryman Corvus", "corvus_party_greet", "Look at the silver bayou now, lad! Not a drop of blight left—just lanterns, music, and dancing critters on the pier!"],
		[Vector3(-4.2, 0.16, 48.0), 56.0, Color(0.62, 0.22, 0.14), "forgemaster", "Forgemaster Borin", "borin_party_greet", "Raise your tankards, lads! The Ember Forges sing with feast and firelight! Khaz-Durn will tell tales of Rowan for a thousand years!"],
		[Vector3(4.2, 0.16, 48.0), -56.0, Color(0.24, 0.44, 0.74), "astronomer", "Astronomer Lyra", "lyra_party_greet", "Look up at the aurora, Rowan! The blizzard has melted into starlight carnival, and the snow-bunnies are dancing beneath the arches!"],
	]:
		var inter := _new_inter()
		inter.position = guest[0]
		inter.rotation_degrees.y = float(guest[1])
		inter.display_name = String(guest[4])
		inter.action_verb = "Celebrate with"
		inter.interact_range = 4.0
		inter.setup_collider(Vector3(1.5, 2.2, 1.5), Vector3(0, 1.0, 0))
		add_child(inter)
		var v := Sculpt.build_party_villager(guest[2], String(guest[3]))
		inter.add_child(v)
		_party_dancers.append(v)
		var gnm := String(guest[4])
		var gvid := String(guest[5])
		var gmsg := String(guest[6])
		var gp: Vector3 = guest[0]
		inter.set_callbacks(func(_si: Node3D, _p: Node3D, _sel: String) -> void:
			state.play_sfx("party_pet", 0.78)
			state.speak(gmsg, gnm, gvid, 7.8, gp + Vector3(0, 1.9, 0))
		)
	for ap in [
		[Vector3(-2.4, 0.2, 52.0), "Eclipse Sentinel", false, ""],
		[Vector3(2.4, 0.2, 52.0), "Shadow Stalker", false, ""],
		[Vector3(-26.0, 0.2, 44.0), "Seraph-Umbra, Eclipse Griffin", true, "griffin"],
		[Vector3(0.0, 0.2, -58.0), "Malakor, the Eclipse Usurper", true, ""],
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
