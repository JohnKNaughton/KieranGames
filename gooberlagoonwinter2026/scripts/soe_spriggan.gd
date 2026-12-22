extends CharacterBody3D
## Shard of Eternity: sculpted dark-fantasy Bramble Spriggan, Elder Spriggan & agile Bramble Stalker foes.
## Features grinning wooden skull-mask faces, branching antlers, bell-toll stun reactions, and ember death bursts!

signal defeated(enemy_pos: Vector3)

const Tex := preload("res://scripts/soe_textures.gd")
const Sculpt := preload("res://scripts/soe_sculptor.gd")
const Assets := preload("res://scripts/soe_assets.gd")

var display_name: String = "Bramble Spriggan"
var max_hp: float = 55.0
var attack_damage: float = 16.0
var move_speed: float = 3.55
var aggro_radius: float = 12.0
var leash_radius: float = 19.0
var is_elder: bool = false
var is_stalker: bool = false
var is_mystical_beast: bool = false
var requires_parry: bool = true
var creature_form: String = ""
var enemy_theme: String = ""

var state: Node = null
var hp: float = 55.0
var home_pos: Vector3 = Vector3.ZERO
var _state: String = "patrol"
var _state_timer: float = 0.0
var _stagger_timer: float = 0.0
var _attack_counter: int = 0
var _is_slam_attack: bool = false
var _patrol_angle: float = 0.0
var _combat_registered: bool = false
var _hit_flash: float = 0.0
var _knockback: Vector3 = Vector3.ZERO

var _visual_root: Node3D
var _right_arm: Node3D
var _left_arm: Node3D
var _orbit_ring: Node3D
var _guard_ring: Node3D
var _stagger_halo: Node3D
var _parry_flash: MeshInstance3D
var _slam_ring: MeshInstance3D
var _slam_wave_t: float = -1.0
var _lunge_vel: Vector3 = Vector3.ZERO
var _telegraph_pinged: bool = false
var _body_meshes: Array[MeshInstance3D] = []
var _base_mat: StandardMaterial3D
var _flash_mat: StandardMaterial3D
var _hp_bar_fill: MeshInstance3D
var _hp_bar_root: Node3D
var _death_particles: CPUParticles3D
var _alert_light: OmniLight3D
var _is_happy_animal: bool = false
var _animal_kind: String = "fox"
var _animal_tail: Node3D = null
var _animal_spin_timer: float = 0.0
var _animal_hop_phase: float = 0.0
var _animal_chatter_cd: float = 4.0
var _orig_enemy_name: String = ""
var _boss_aggro_voiced: bool = false
var _boss_parry_voice_cd: float = 0.0
var _boss_slam_cd: float = 0.0
var _boss_hurt_cd: float = 0.0
var _foe_aggro_barked: bool = false
var _foe_atk_cd: float = 0.0
var _foe_hurt_cd: float = 0.0


func _ready() -> void:
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_orig_enemy_name = display_name
	home_pos = global_position
	_patrol_angle = randf() * TAU
	_animal_hop_phase = randf() * TAU
	_animal_chatter_cd = randf_range(3.5, 11.5)

	# POST-VICTORY FESTIVAL MODE: Every bad guy & monster transforms into a happy, pettable animal!
	if state != null and bool(state.flags.get("mask_reforged", false)):
		_setup_happy_animal()
		return

	add_to_group("soe_enemies")
	collision_layer = 1 | 4
	collision_mask = 1
	hp = max_hp
	_build_body()


func _setup_happy_animal() -> void:
	_is_happy_animal = true
	add_to_group("soe_interactables")
	collision_layer = 1
	collision_mask = 1
	var h := absi(hash(display_name + str(int(home_pos.x)) + str(int(home_pos.z))))
	if is_mystical_beast or is_elder:
		_animal_kind = "deer" if (creature_form in ["stag", "griffin"] or h % 2 == 0) else "bear"
	else:
		var small_kinds := ["bunny", "fox", "puppy"]
		_animal_kind = small_kinds[h % small_kinds.size()]
	var pretty := {
		"bunny": "Bouncing Meadow Bunny",
		"fox": "Happy Golden Fox",
		"puppy": "Playful Village Puppy",
		"deer": "Radiant Festival Sun-Deer",
		"bear": "Jolly Honey Bear",
	}
	display_name = String(pretty.get(_animal_kind, "Happy Festival Critter"))

	var col := CollisionShape3D.new()
	var cs := SphereShape3D.new()
	cs.radius = 0.72 if _animal_kind in ["deer", "bear"] else 0.45
	col.shape = cs
	col.position = Vector3(0, cs.radius, 0)
	add_child(col)

	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("soe_interactable", self)
	var ash := CollisionShape3D.new()
	var ab := BoxShape3D.new()
	ab.size = Vector3(1.8, 2.0, 1.8) if _animal_kind in ["deer", "bear"] else Vector3(1.2, 1.3, 1.2)
	ash.shape = ab
	ash.position = Vector3(0, ab.size.y * 0.5, 0)
	area.add_child(ash)
	add_child(area)

	_visual_root = Sculpt.build_happy_animal(_animal_kind)
	if _visual_root.has_meta("tail_pivot"):
		_animal_tail = _visual_root.get_meta("tail_pivot")
	add_child(_visual_root)

	# Joyful golden heart/confetti sparkles when petted!
	_death_particles = CPUParticles3D.new()
	_death_particles.emitting = false
	_death_particles.one_shot = true
	_death_particles.amount = 24
	_death_particles.lifetime = 1.0
	_death_particles.explosiveness = 0.90
	_death_particles.direction = Vector3(0, 1, 0)
	_death_particles.spread = 80.0
	_death_particles.initial_velocity_min = 2.0
	_death_particles.initial_velocity_max = 4.6
	_death_particles.gravity = Vector3(0, -3.2, 0)
	var pm := SphereMesh.new()
	pm.radius = 0.08
	pm.height = 0.16
	pm.material = Sculpt._flat_mat(Color(1.0, 0.86, 0.36), 0.1, 0.0, Color(1.0, 0.52, 0.82), 3.4)
	_death_particles.mesh = pm
	_death_particles.position = Vector3(0, 0.9, 0)
	add_child(_death_particles)


func get_prompt(_selected_item: String = "") -> String:
	if _is_happy_animal:
		return "Pet " + display_name
	return "Strike " + display_name


func set_targeted(_on: bool) -> void:
	pass


func _get_animal_sfx() -> String:
	if _animal_kind == "puppy":
		return "animal_puppy_bark"
	if _animal_kind == "bunny":
		return "animal_bunny_squeak"
	if _animal_kind == "fox":
		return "animal_fox_yip"
	if _animal_kind == "deer":
		return "animal_deer_call"
	if _animal_kind == "bear":
		return "animal_bear_chuff"
	return "party_pet"


func interact(_player: Node3D = null, _selected_item: String = "") -> void:
	if not _is_happy_animal or state == null:
		return
	_animal_spin_timer = 0.72
	if _death_particles:
		_death_particles.restart()
		_death_particles.emitting = true
	state.play_sfx(_get_animal_sfx(), 0.96, 0.08)
	state.play_sfx("party_pet", 0.52, 0.08)
	_spawn_status_popup("HAPPY!  ♪ ♥ ♪", Color(1.0, 0.90, 0.42))
	state.narrate("The %s leaps and twirls joyfully in the festival confetti! (Restored from: %s)" % [display_name, _orig_enemy_name], display_name, 4.8, global_position + Vector3(0, 1.4, 0))


var is_active: bool = true
var interact_range: float = 4.0
var action_verb: String = "Pet"


func get_prompt_text(_selected_item: String = "") -> String:
	if _is_happy_animal:
		return "Pet %s" % display_name
	return "Strike %s" % display_name


func _build_body() -> void:
	var scale_f := 1.68 if is_mystical_beast else (1.52 if is_elder else (0.88 if is_stalker else 1.04))

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45 * scale_f
	cap.height = 1.6 * scale_f
	col.shape = cap
	col.position = Vector3(0.0, 0.85 * scale_f, 0.0)
	add_child(col)

	var click_area := Area3D.new()
	click_area.collision_layer = 4
	click_area.collision_mask = 0
	click_area.set_meta("soe_enemy", self)
	var cshape := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(1.25, 1.95, 1.25) * scale_f
	cshape.shape = cbox
	cshape.position = Vector3(0.0, 0.95 * scale_f, 0.0)
	click_area.add_child(cshape)
	add_child(click_area)

	_visual_root = Node3D.new()
	_visual_root.scale = Vector3.ONE * scale_f
	add_child(_visual_root)

	var dn := display_name.to_lower()
	var theme := enemy_theme
	if theme == "":
		if "morgrim" in dn or "bog" in dn or "mire" in dn:
			theme = "marsh"
		elif "ignis" in dn or "cinder" in dn or "ash" in dn or "magma" in dn:
			theme = "forge"
		elif "valkor" in dn or "rime" in dn or "frost" in dn:
			theme = "frost"
		elif "malakor" in dn or "eclipse" in dn:
			theme = "eclipse"
	var bark_tint := Color(0.24, 0.16, 0.24) if is_elder else (Color(0.16, 0.19, 0.24) if is_stalker else Color(0.30, 0.24, 0.19))
	var thorn_tint := Color(0.14, 0.28, 0.14)
	var eye_col := Color(0.95, 0.24, 0.92) if is_elder else (Color(0.32, 0.86, 1.0) if is_stalker else Color(1.0, 0.34, 0.10))
	if theme == "marsh":
		bark_tint = Color(0.12, 0.24, 0.18)
		thorn_tint = Color(0.10, 0.30, 0.24)
		eye_col = Color(0.24, 1.0, 0.74)
	elif theme == "forge":
		bark_tint = Color(0.14, 0.10, 0.10)
		thorn_tint = Color(0.32, 0.14, 0.08)
		eye_col = Color(1.0, 0.52, 0.12)
	elif theme == "frost":
		bark_tint = Color(0.20, 0.34, 0.48)
		thorn_tint = Color(0.56, 0.82, 0.96)
		eye_col = Color(0.46, 0.96, 1.0)
	elif theme == "eclipse":
		bark_tint = Color(0.14, 0.09, 0.22)
		thorn_tint = Color(0.74, 0.58, 0.22)
		eye_col = Color(1.0, 0.82, 0.30)
	var tex_name := "obsidian_brick" if theme == "forge" else ("glacier_ice" if theme == "frost" else ("rune_stone" if theme == "eclipse" else "bark"))
	_base_mat = Tex.make_material(tex_name, bark_tint, 0.82 if theme in ["frost", "eclipse"] else 0.92, 0.25 if theme == "eclipse" else 0.0).duplicate()
	_flash_mat = Sculpt._flat_mat(Color(1.0, 0.72, 0.45), 0.4, 0.0, Color(1.0, 0.45, 0.22), 2.2)

	var thorn_mat := Tex.make_material(tex_name, thorn_tint, 0.78 if theme in ["frost", "eclipse"] else 0.95)
	var fang_mat := Sculpt._flat_mat(Color(0.86, 0.82, 0.72), 0.55)
	var eye_mat := Sculpt._flat_mat(eye_col, 0.18, 0.0, eye_col, 2.2)
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Sculpted Blender Dark-Fantasy Gothic Armored Torso, Pauldrons & Greaves!
	var torso_glb := Assets.instantiate("foe_torso_armor", null, {"PrimaryCloth": _base_mat, "TrimMetal": thorn_mat})
	if torso_glb != null:
		_visual_root.add_child(torso_glb)
		Assets.collect_mesh_instances(torso_glb, _body_meshes)
	else:
		var torso := Sculpt._cyl(0.31, 0.22, 0.74, Vector3(0.0, 0.95, 0.0), _base_mat, 12)
		_visual_root.add_child(torso)
		_body_meshes.append(torso)

	# SCULPTED BLENDER HORNED SKULL-MASK HELM + GLOWING SUNKEN EMBER EYES!
	var head := Node3D.new()
	head.position = Vector3(0.0, 1.48, -0.06)
	_visual_root.add_child(head)
	var helm_glb := Assets.instantiate("foe_skull_helm", null, {"PrimaryCloth": _base_mat, "TrimMetal": thorn_mat})
	if helm_glb != null:
		head.add_child(helm_glb)
		Assets.collect_mesh_instances(helm_glb, _body_meshes)
	else:
		var cranium := Sculpt._sphere(0.24, Vector3(0, 0.02, 0), _base_mat, Vector3(0.95, 1.05, 1.05))
		head.add_child(cranium)
		_body_meshes.append(cranium)
	# Glowing sunken ember eyes nestled under the fierce brow visor!
	head.add_child(Sculpt._sphere(0.048, Vector3(-0.095, 0.04, -0.225), eye_mat, Vector3(1.25, 0.70, 0.6)))
	head.add_child(Sculpt._sphere(0.048, Vector3(0.095, 0.04, -0.225), eye_mat, Vector3(1.25, 0.70, 0.6)))
	if is_elder and creature_form == "":
		var crown_glb := Assets.instantiate("boss_crown_eclipse", null, {
			"PrimaryCloth": _base_mat,
			"AccentGold": {"albedo": eye_col.lightened(0.20), "emit": eye_col, "emit_pow": 0.65, "metallic": 0.85},
		})
		if crown_glb != null:
			head.add_child(crown_glb)
	if is_elder or is_mystical_beast:
		# Boss / Mystical Beast Glowing Heart Core, Orbiting Orbs & Ground Shockwave!
		_visual_root.add_child(Sculpt._sphere(0.15, Vector3(0.0, 0.96, -0.24), eye_mat, Vector3(0.92, 1.15, 0.45), 14, 10))
		_orbit_ring = Node3D.new()
		_orbit_ring.position = Vector3(0.0, 1.38, 0.0)
		_visual_root.add_child(_orbit_ring)
		for oi in range(3):
			var oa := float(oi) * TAU / 3.0
			_orbit_ring.add_child(Sculpt._sphere(0.085, Vector3(cos(oa) * 0.95, 0.0, sin(oa) * 0.95), eye_mat, Vector3.ONE, 10, 8))

		# Ground Shockwave Slam Torus (telegraph + burst!)
		_slam_ring = MeshInstance3D.new()
		var st := TorusMesh.new()
		st.inner_radius = 0.80
		st.outer_radius = 1.0
		_slam_ring.mesh = st
		var srm := StandardMaterial3D.new()
		srm.albedo_color = Color(eye_col.r, eye_col.g, eye_col.b, 0.85)
		srm.emission_enabled = true
		srm.emission = eye_col
		srm.emission_energy_multiplier = 2.0
		srm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		srm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_slam_ring.material_override = srm
		_slam_ring.position = Vector3(0.0, 0.16, 0.0)
		_slam_ring.visible = false
		add_child(_slam_ring)

	# Unique Sculpted Blender Anatomy for Each Realm's Giant Mystical Creature Boss!
	match creature_form:
		"stag":
			# Sweeping 8-tine organic curved celestial stag antlers!
			var ant_glb := Assets.instantiate("boss_stag_antlers", null, {
				"AccentGlow": {"albedo": eye_col.lightened(0.25), "emit": eye_col, "emit_pow": 1.25}
			})
			if ant_glb != null:
				head.add_child(ant_glb)
		"hydra":
			# Twin flanking sculpted horned serpentine Hydra heads & necks!
			for sx: float in [-1.0, 1.0]:
				var hyd := Assets.instantiate("boss_hydra_head", null, {
					"PrimaryCloth": _base_mat,
					"TrimMetal": thorn_mat,
					"AccentGlow": eye_mat,
				})
				if hyd != null:
					hyd.position = Vector3(sx * 0.44, 1.12, -0.06)
					hyd.rotation_degrees = Vector3(0.0, -sx * 24.0, -sx * 14.0)
					_visual_root.add_child(hyd)
		"wyrm", "chimera", "griffin":
			# Sculpted arched mythical Dragon / Griffin wings with bone spars & rich dark-metallic sails!
			var sail_albedo := Color(0.58, 0.42, 0.18) if creature_form == "griffin" else (Color(0.28, 0.56, 0.72) if creature_form == "chimera" else Color(0.46, 0.14, 0.08))
			var wings_glb := Assets.instantiate("boss_dragon_wings", null, {
				"PrimaryCloth": _base_mat,
				"WingSail": {"albedo": sail_albedo, "emit": eye_col, "emit_pow": 0.42, "roughness": 0.55},
				"AccentGold": {"albedo": eye_col.lightened(0.15), "metallic": 0.85, "roughness": 0.25},
			})
			if wings_glb != null:
				_visual_root.add_child(wings_glb)

	# Visible Rotating Guard / Armor Ward Ring (vanishes while STAGGERED by Sun-Parry!)
	_guard_ring = Node3D.new()
	_guard_ring.position = Vector3(0.0, 1.05, 0.0)
	_visual_root.add_child(_guard_ring)
	var gr_mesh := MeshInstance3D.new()
	var gtm := TorusMesh.new()
	gtm.inner_radius = 0.62
	gtm.outer_radius = 0.68
	gr_mesh.mesh = gtm
	var grm := StandardMaterial3D.new()
	grm.albedo_color = Color(1.0, 0.82, 0.34, 0.48)
	grm.emission_enabled = true
	grm.emission = Color(1.0, 0.72, 0.22)
	grm.emission_energy_multiplier = 2.0
	grm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gr_mesh.material_override = grm
	_guard_ring.add_child(gr_mesh)
	_guard_ring.visible = requires_parry

	# Bright Gold-Crimson PARRY TELEGRAPH STAR FLASH above head right before strike!
	_parry_flash = Sculpt._sphere(0.32, Vector3(0.0, 2.05, -0.35), Sculpt._flat_mat(Color(1.0, 0.94, 0.45), 0.05, 0.0, Color(1.0, 0.40, 0.12), 5.0), Vector3.ONE, 12, 8)
	(_parry_flash.material_override as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_parry_flash.visible = false
	_visual_root.add_child(_parry_flash)

	# Spinning Golden Stagger-Stars Halo (visible above head while STAGGERED by Sun-Parry!)
	_stagger_halo = Node3D.new()
	_stagger_halo.position = Vector3(0.0, 2.02, 0.0)
	_stagger_halo.visible = false
	var st_m := Sculpt._flat_mat(Color(1.0, 0.90, 0.34), 0.12, 0.3, Color(1.0, 0.78, 0.18), 2.1)
	st_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for si in range(4):
		var sa := float(si) * TAU / 4.0
		_stagger_halo.add_child(Sculpt._sphere(0.085, Vector3(cos(sa) * 0.42, 0.0, sin(sa) * 0.42), st_m, Vector3(1.0, 1.35, 1.0), 8, 6))
	_visual_root.add_child(_stagger_halo)

	# Sculpted Blender Armored Gauntleted Arms & Bearded Greataxe!
	_left_arm = Node3D.new()
	_left_arm.position = Vector3(-0.37, 1.18, 0.0)
	_visual_root.add_child(_left_arm)
	var fl_glb := Assets.instantiate("foe_arm", null, {"PrimaryCloth": _base_mat, "TrimMetal": thorn_mat})
	if fl_glb != null:
		_left_arm.add_child(fl_glb)
		Assets.collect_mesh_instances(fl_glb, _body_meshes)
	else:
		var la := Sculpt._cyl(0.088, 0.064, 0.68, Vector3(0, -0.32, 0), _base_mat, 10)
		_left_arm.add_child(la)
		_body_meshes.append(la)

	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.37, 1.18, 0.0)
	_visual_root.add_child(_right_arm)
	var fr_glb := Assets.instantiate("foe_arm", null, {"PrimaryCloth": _base_mat, "TrimMetal": thorn_mat})
	if fr_glb != null:
		fr_glb.scale.x = -1.0
		_right_arm.add_child(fr_glb)
		Assets.collect_mesh_instances(fr_glb, _body_meshes)
	else:
		var ra := Sculpt._cyl(0.088, 0.064, 0.68, Vector3(0, -0.32, 0), _base_mat, 10)
		_right_arm.add_child(ra)
		_body_meshes.append(ra)
	if not is_stalker:
		var axe_glb := Assets.instantiate("foe_greataxe")
		if axe_glb != null:
			axe_glb.position = Vector3(0.0, -0.62, -0.06)
			_right_arm.add_child(axe_glb)
		else:
			_right_arm.add_child(_make_box(Vector3(0.16, 0.16, 0.84), Vector3(0, -0.60, -0.36), thorn_mat))

	_alert_light = OmniLight3D.new()
	_alert_light.light_color = eye_col
	_alert_light.light_energy = 1.15
	_alert_light.omni_range = 4.6
	_alert_light.position = Vector3(0, 1.5, -0.35)
	_visual_root.add_child(_alert_light)

	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 2.30 * scale_f, 0.0)
	_hp_bar_root.visible = false
	add_child(_hp_bar_root)

	var bg := MeshInstance3D.new()
	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(1.18, 0.14)
	bg.mesh = bg_q
	var bg_m := StandardMaterial3D.new()
	bg_m.albedo_color = Color(0.08, 0.06, 0.09, 0.85)
	bg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg.material_override = bg_m
	_hp_bar_root.add_child(bg)

	_hp_bar_fill = MeshInstance3D.new()
	var fg_q := QuadMesh.new()
	fg_q.size = Vector2(1.10, 0.08)
	_hp_bar_fill.mesh = fg_q
	var fg_m := StandardMaterial3D.new()
	fg_m.albedo_color = Color(0.92, 0.22, 0.20)
	fg_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fg_m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_bar_fill.material_override = fg_m
	_hp_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_hp_bar_root.add_child(_hp_bar_fill)

	_death_particles = CPUParticles3D.new()
	_death_particles.emitting = false
	_death_particles.one_shot = true
	_death_particles.amount = 30
	_death_particles.lifetime = 0.85
	_death_particles.explosiveness = 0.92
	_death_particles.direction = Vector3(0, 1, 0)
	_death_particles.spread = 80.0
	_death_particles.initial_velocity_min = 2.2
	_death_particles.initial_velocity_max = 5.2
	_death_particles.gravity = Vector3(0, -4.0, 0)
	var pm := SphereMesh.new()
	pm.radius = 0.08
	pm.height = 0.16
	pm.material = eye_mat
	_death_particles.mesh = pm
	_death_particles.position = Vector3(0, 1.0, 0)
	add_child(_death_particles)


func _add_part(size: Vector3, pos: Vector3, mat: Material, register_flash: bool = true) -> MeshInstance3D:
	var mi := _make_box(size, pos, mat)
	_visual_root.add_child(mi)
	if register_flash:
		_body_meshes.append(mi)
	return mi


func _make_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _set_combat_registered(active: bool) -> void:
	if active == _combat_registered:
		return
	_combat_registered = active
	if state != null and state.audio != null:
		state.audio.register_combatant(active)
	if (is_elder or is_mystical_beast) and state != null and state.has_method("update_boss"):
		state.update_boss(active and _state != "dead", display_name, hp, max_hp)


func _get_boss_voice_profile() -> Dictionary:
	var nm := _orig_enemy_name.to_lower()
	if "malakor" in nm:
		return {
			"id": "malakor", "pitch": 0.92,
			"aggro": "At last, little bearer of the Sun-Shard! The Mask of Eternity belongs to the Eclipse, and thy light dies here!",
			"parry": "No! How dost thou deflect the Eclipse itself?!",
			"defeat": "The shadow... unravels! The Sun returns... Nooo!",
		}
	if "valkor" in nm:
		return {
			"id": "valkor", "pitch": 0.94,
			"aggro": "You ascend Boreas Spire only to freeze in its crown! Kneel before the Frost Sovereign!",
			"parry": "Insolent wretch! My glacial guard shall not shatter!",
			"defeat": "Winter yields... to a warmer dawn... Ascend to the High Castle...",
		}
	if "ignis" in nm:
		return {
			"id": "ignis_vex", "pitch": 0.90,
			"aggro": "Foolish mortal! Step into the Molten Sanctum and be forged to ash by Ignis-Vex!",
			"parry": "Impossible! My molten iron... cracked by a single parry?!",
			"defeat": "The forge... grows cold... Claim the Ember-Shard, champion of steel...",
		}
	if "morgrim" in nm:
		return {
			"id": "morgrim", "pitch": 0.90,
			"aggro": "So! A dry-boned wanderer dares tread the Drowned Altar! Bow to the Dredge King, or sink beneath the mire!",
			"parry": "Curse thy shield! Thou shalt not break the tide!",
			"defeat": "The waters... grow still... The Tide-Shard slips from my drowned grasp...",
		}
	if "hollow warden" in nm:
		return {
			"id": "hollow_warden", "pitch": 0.93,
			"aggro": "Halt, trespasser! None shall claim the Rune of Iron while my hollow watch endures!",
			"parry": "Urgh! What sun-blessed steel turns my iron edge?!",
			"defeat": "My vigil... breaks at last... Take the Rune, mortal...",
		}
	if "aurelion" in nm:
		return {
			"id": "aurelion", "pitch": 0.92,
			"aggro": "Who disturbs the petrified boughs of Solmere? Face the antlers of Aurelion, wraith of the wood!",
			"parry": "Aah! That golden spark stings the ancient roots!",
			"defeat": "The blight fades from my antlers... Carry the Woodland Bell in peace...",
		}
	if "hydra" in nm:
		return {
			"id": "hydra_maw", "pitch": 0.88,
			"aggro": "Fresh prey upon the bayou boards! The Bog Leviathan shall drag thee into the black reeds!",
			"parry": "Hsssh! My fangs shattered against thy guard!",
			"defeat": "Down... into the deep mire... The silver key is thine...",
		}
	if "pyroclast" in nm:
		return {
			"id": "pyroclast", "pitch": 0.87,
			"aggro": "Mortal insect! Thou darest covet the Star-Ore beneath the wings of Pyroclast the Magma Wyrm?!",
			"parry": "Grrrah! No shield should withstand dragon-fire!",
			"defeat": "My molten wings... crumble to cinder... Take my Core Crystal, dragonslayer...",
		}
	if "skadi" in nm:
		return {
			"id": "skadi_fang", "pitch": 0.94,
			"aggro": "The blizzard whispers thy scent, hunter! Skadi-Fang shall tear thy cloak to frost!",
			"parry": "Snarl! Quick steel... thou hast teeth of thine own!",
			"defeat": "The storm quiets... Ring the Ice Organ with my frozen fork...",
		}
	if "seraph" in nm:
		return {
			"id": "seraph_umbra", "pitch": 0.95,
			"aggro": "Turn back, child of Solmere! By oath of eclipse, Seraph-Umbra bars the Celestial Nave!",
			"parry": "Ah! True sun-light flashes from thy blade!",
			"defeat": "My darkened wings are freed... Take the Solaris Prism Key and heal the Mask...",
		}
	if "kaelen" in nm:
		return {
			"id": "kaelen", "pitch": 0.93,
			"aggro": "Thou hast opened the Sunken Barrow! Prove thyself worthy of Old Solmere's Crest, challenger!",
			"parry": "Ha! A master's parry! Show me more!",
			"defeat": "Well fought, true son of Solmere... The Dawn-Breaker Crest is thine...",
		}
	if "vane" in nm:
		return {
			"id": "vane", "pitch": 0.92,
			"aggro": "Welcome to the Drowned Catacombs, thief! Executioner Vane claims every soul who enters!",
			"parry": "Curse it! My cleaver rebounded!",
			"defeat": "The sentence... is lifted... Claim the Heartstone and leave these bones...",
		}
	if "krag" in nm:
		return {
			"id": "krag", "pitch": 0.87,
			"aggro": "Intruders in the Deep Slag-Vault! Obsidian Colossus Krag shall hammer thee flat!",
			"parry": "Grrr! Stone cracks! How strong is thy arm?!",
			"defeat": "Krag... crumbles... Wear the Iron Parrier Ring with honour...",
		}
	if "soren" in nm:
		return {
			"id": "soren", "pitch": 0.94,
			"aggro": "The Star-Watchers' Crypt is sacred ground! Cross blades with Frost-Warden Soren!",
			"parry": "Tch! Precision worthy of the observatory!",
			"defeat": "The stars favour thee... Take the Mantle of the North Wind...",
		}
	if "solarius" in nm:
		return {
			"id": "solarius", "pitch": 0.95,
			"aggro": "Stand and be judged beneath the High Castle! Arch-Templar Solarius tests thy heart!",
			"parry": "Magnificent! Thy guard shines like noon!",
			"defeat": "Thou art the true champion of the Sun... Claim the Crown-Sigil of Eternity...",
		}
	return {}


func _trigger_boss_voice(phase: String) -> void:
	if state == null or _is_happy_animal or not (is_elder or is_mystical_beast):
		return
	var prof := _get_boss_voice_profile()
	if prof.is_empty():
		return
	var bid := String(prof["id"])
	var pitch := float(prof.get("pitch", 0.94))
	var clip := "boss_%s_%s" % [bid, phase]
	var line := String(prof.get(phase, ""))
	if phase == "aggro":
		if _boss_aggro_voiced:
			return
		_boss_aggro_voiced = true
		state.speak(line, display_name, clip, 6.2, global_position + Vector3(0.0, 2.6, 0.0), pitch)
	elif phase == "parry":
		if _boss_parry_voice_cd > 0.0:
			return
		_boss_parry_voice_cd = 9.0
		state.speak(line, display_name, clip, 4.2, global_position + Vector3(0.0, 2.6, 0.0), pitch)
	elif phase == "defeat":
		state.play_voice(clip, 1.24, pitch)


func stagger(dur: float = 3.8) -> void:
	if _state == "dead":
		return
	_stagger_timer = maxf(_stagger_timer, dur)
	_state = "staggered"
	_state_timer = dur
	_is_slam_attack = false
	_lunge_vel = Vector3.ZERO
	if _slam_ring:
		_slam_ring.visible = false
	if _parry_flash:
		_parry_flash.visible = false
	if _guard_ring:
		_guard_ring.visible = false
	_spawn_status_popup("PARRY BREAK! STRIKE!", Color(1.0, 0.90, 0.30))
	_trigger_boss_voice("parry")


func _spawn_status_popup(msg: String, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = msg
	lbl.font_size = 50
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	var parent_n := get_parent()
	if parent_n == null:
		return
	parent_n.add_child(lbl)
	lbl.global_position = global_position + Vector3(0.0, 2.85 if (is_elder or is_mystical_beast) else 2.25, 0.0)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.0, 0.95).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.95).set_ease(Tween.EASE_IN)
	tw.finished.connect(lbl.queue_free)


func _spawn_damage_popup(amount: float, is_crit: bool) -> void:
	var lbl := Label3D.new()
	lbl.text = ("CRIT %d!" if is_crit else "%d") % int(round(amount))
	lbl.font_size = 56 if is_crit else 42
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.88, 0.30) if is_crit else Color(0.96, 0.94, 0.90)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	var parent_n := get_parent()
	if parent_n == null:
		return
	parent_n.add_child(lbl)
	lbl.global_position = global_position + Vector3(randf_range(-0.4, 0.4), 2.25 if is_elder else 1.85, randf_range(-0.3, 0.3))
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.15, 0.78).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.78).set_ease(Tween.EASE_IN)
	tw.finished.connect(lbl.queue_free)


func _physics_process(delta: float) -> void:
	if _is_happy_animal:
		_tick_happy_animal(delta)
		return
	if _state == "dead" or state == null or state.in_title_screen or state.is_paused or bool(state.dialogue_menu_open):
		return

	if _hit_flash > 0.0:
		_hit_flash = max(0.0, _hit_flash - delta)
		for m in _body_meshes:
			if is_instance_valid(m):
				if _hit_flash > 0.0:
					m.material_override = _flash_mat
				elif m.mesh != null and m.mesh.get_surface_count() > 1:
					m.material_override = null
				else:
					m.material_override = _base_mat

	if _orbit_ring:
		_orbit_ring.rotation.y += delta * 2.8
	if _guard_ring:
		_guard_ring.visible = requires_parry and _stagger_timer <= 0.0 and _state != "dead"
		_guard_ring.rotation.y -= delta * 2.2
		_guard_ring.rotation.x = sin(Time.get_ticks_msec() * 0.003) * 0.18
	if _stagger_halo:
		var stunned := (_stagger_timer > 0.0 or (state != null and float(state.bell_stun_timer) > 0.0)) and _state != "dead"
		_stagger_halo.visible = stunned
		if stunned:
			_stagger_halo.rotation.y += delta * 5.2

	if _slam_wave_t >= 0.0 and _slam_ring:
		_slam_wave_t += delta
		var sdur := 0.55
		if _slam_wave_t >= sdur:
			_slam_wave_t = -1.0
			_slam_ring.visible = false
		else:
			var st := _slam_wave_t / sdur
			var srad := lerpf(1.0, 6.2, 1.0 - pow(1.0 - st, 2.0))
			_slam_ring.scale = Vector3(srad, 0.32, srad)
			var sm := _slam_ring.material_override as StandardMaterial3D
			if sm:
				sm.albedo_color.a = (1.0 - st) * 0.88

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
	if _boss_parry_voice_cd > 0.0:
		_boss_parry_voice_cd = maxf(0.0, _boss_parry_voice_cd - delta)
	if _boss_slam_cd > 0.0:
		_boss_slam_cd = maxf(0.0, _boss_slam_cd - delta)
	if _boss_hurt_cd > 0.0:
		_boss_hurt_cd = maxf(0.0, _boss_hurt_cd - delta)
	if _foe_atk_cd > 0.0:
		_foe_atk_cd = maxf(0.0, _foe_atk_cd - delta)
	if _foe_hurt_cd > 0.0:
		_foe_hurt_cd = maxf(0.0, _foe_hurt_cd - delta)

	# Disoriented by the tolling of Solmere's Vespers Bell!
	if state.bell_stun_timer > 0.0:
		velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
		velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
		_visual_root.rotation.y += delta * 2.5
		_right_arm.rotation.x = 1.55 + sin(Time.get_ticks_msec() * 0.02) * 0.35
		move_and_slide()
		return

	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player == null or state.is_dead:
		_set_combat_registered(false)
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var dist_player := to_player.length()
	var dist_home := global_position.distance_to(home_pos)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.1

	var is_boss_like := is_elder or is_mystical_beast
	var fast_speed := move_speed * (1.62 if is_stalker else (1.52 if is_boss_like else 1.56))
	match _state:
		"patrol":
			_set_combat_registered(false)
			if _parry_flash:
				_parry_flash.visible = false
			_patrol_angle += delta * (1.05 if is_stalker else 0.72)
			var patrol_pt := home_pos + Vector3(cos(_patrol_angle) * 4.5, 0.0, sin(_patrol_angle) * 4.5)
			var to_pt := patrol_pt - global_position
			to_pt.y = 0.0
			if to_pt.length() > 0.25:
				var dir := to_pt.normalized()
				velocity.x = dir.x * (fast_speed * 0.45)
				velocity.z = dir.z * (fast_speed * 0.45)
				_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(-dir.x, -dir.z), delta * 7.0)
			else:
				velocity.x = 0.0
				velocity.z = 0.0
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.24 + sin(Time.get_ticks_msec() * 0.004) * 0.12, delta * 8.0)
			if dist_player < aggro_radius and dist_home < leash_radius:
				_state = "chase"
				_hp_bar_root.visible = not is_boss_like
				_set_combat_registered(true)
				state.play_sfx("spriggan_alert", 0.78)
				if is_boss_like:
					_trigger_boss_voice("aggro")
				else:
					_trigger_foe_aggro_bark()

		"chase":
			_set_combat_registered(true)
			if _parry_flash:
				_parry_flash.visible = false
			if dist_player > leash_radius + 8.0 or dist_home > leash_radius + 10.0:
				_state = "patrol"
				_set_combat_registered(false)
			elif dist_player <= (4.6 if is_boss_like else (4.0 if is_stalker else 3.6)):
				_state = "windup"
				_telegraph_pinged = false
				_attack_counter += 1
				_is_slam_attack = is_boss_like and (_attack_counter % 3 == 0)
				_state_timer = 0.68 if _is_slam_attack else (0.38 if is_stalker else 0.46)
				velocity.x = 0.0
				velocity.z = 0.0
				if _is_slam_attack and _slam_ring:
					_slam_ring.visible = true
					_slam_ring.scale = Vector3(1.8, 0.25, 1.8)
					var sm2 := _slam_ring.material_override as StandardMaterial3D
					if sm2:
						sm2.albedo_color.a = 0.50
			else:
				var dir := to_player.normalized()
				velocity.x = dir.x * fast_speed
				velocity.z = dir.z * fast_speed
				_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(-dir.x, -dir.z), delta * 12.0)
				_right_arm.rotation.x = 0.42 + sin(Time.get_ticks_msec() * 0.018) * 0.44
				_left_arm.rotation.x = 0.42 - sin(Time.get_ticks_msec() * 0.018) * 0.44

		"staggered":
			_state_timer -= delta
			if _parry_flash:
				_parry_flash.visible = false
			velocity.x = lerpf(velocity.x, 0.0, delta * 9.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 9.0)
			_visual_root.rotation.x = lerpf(_visual_root.rotation.x, 0.28, delta * 10.0)
			_right_arm.rotation.x = 1.15 + sin(Time.get_ticks_msec() * 0.020) * 0.22
			if _state_timer <= 0.0:
				_visual_root.rotation.x = 0.0
				_state = "chase"

		"windup":
			_state_timer -= delta
			if dist_player > 0.1:
				_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, atan2(-to_player.x, -to_player.z), delta * 12.0)
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 2.55 if _is_slam_attack else 2.35, delta * 15.0)
			_alert_light.light_energy = 4.6 if _is_slam_attack else 3.8
			# Crisp PARRY TELEGRAPH FLASH + metallic warning glint!
			if _parry_flash:
				_parry_flash.visible = _state_timer <= 0.42
				var pf_s := 1.0 + sin(Time.get_ticks_msec() * 0.04) * 0.28
				_parry_flash.scale = Vector3.ONE * pf_s
			if not _telegraph_pinged and _state_timer <= 0.36:
				_telegraph_pinged = true
				state.play_sfx("whetstone", 0.55, 0.06)
			velocity.x = lerpf(velocity.x, 0.0, delta * 10.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 10.0)
			if _state_timer <= 0.0:
				if _parry_flash:
					_parry_flash.visible = false
				_alert_light.light_energy = 1.35
				_right_arm.rotation.x = 0.35
				# Fast aggressive forward dash-lunge on strike!
				if dist_player > 0.4:
					_lunge_vel = to_player.normalized() * (13.5 if is_boss_like else 11.5)
				if _is_slam_attack:
					_slam_wave_t = 0.0
					if _slam_ring:
						_slam_ring.visible = true
					state.play_sfx("boss_slam", 0.96, 0.04)
					if _boss_slam_cd <= 0.0:
						_boss_slam_cd = 5.2
						if creature_form == "griffin":
							state.play_sfx("animal_bird_squawk", 0.96, 0.08)
						elif is_mystical_beast:
							state.play_sfx("animal_beast_growl", 0.96, 0.08)
						else:
							state.play_bark_random(["boss_slam_1", "boss_slam_2", "boss_slam_3"], 0.94, 0.92, 0.05)
					state.shake_camera(0.45)
					state.rumble(0.55, 0.85, 0.32)
					if dist_player <= 6.2 and player.global_position.y < 1.15 and player.has_method("receive_enemy_attack"):
						player.receive_enemy_attack(attack_damage * 1.30, global_position, self)
				else:
					if not is_boss_like and _foe_atk_cd <= 0.0 and randf() < 0.48:
						_foe_atk_cd = 3.4
						state.play_bark_random(["foe_atk_1", "foe_atk_2", "foe_atk_3", "foe_atk_4"], 0.82, 1.0, 0.08)
					if dist_player <= (4.8 if is_boss_like else 4.0) and player.has_method("receive_enemy_attack"):
						player.receive_enemy_attack(attack_damage, global_position, self)
				_is_slam_attack = false
				_state = "recover"
				_state_timer = 0.52 if is_boss_like else (0.40 if is_stalker else 0.48)

		"recover":
			_state_timer -= delta
			_right_arm.rotation.x = lerpf(_right_arm.rotation.x, 0.26, delta * 9.0)
			velocity.x = lerpf(velocity.x, 0.0, delta * 8.0)
			velocity.z = lerpf(velocity.z, 0.0, delta * 8.0)
			if _state_timer <= 0.0:
				_state = "chase"

	if _lunge_vel.length() > 0.15:
		velocity.x += _lunge_vel.x
		velocity.z += _lunge_vel.z
		_lunge_vel = _lunge_vel.lerp(Vector3.ZERO, delta * 12.0)

	if _knockback.length() > 0.1:
		velocity.x += _knockback.x
		velocity.z += _knockback.z
		_knockback = _knockback.lerp(Vector3.ZERO, delta * 9.0)

	move_and_slide()


func take_damage(amount: float, push_dir: Vector3) -> void:
	if _is_happy_animal:
		interact()
		return
	if _state == "dead":
		return
	var is_boss_like := is_elder or is_mystical_beast
	var staggered: bool = _stagger_timer > 0.0 or (state != null and float(state.bell_stun_timer) > 0.0)
	var guarded: bool = requires_parry and not staggered
	var final_dmg := amount
	var is_crit := false
	if staggered:
		var parry_bonus := 1.12 if (state != null and bool(state.flags.get("crown_crest_found", false))) else 1.0
		final_dmg = amount * 2.55 * parry_bonus
		is_crit = true
	elif guarded:
		# Guarded armor drastically reduces unparried spam — forces crisp Sun-Parry timing!
		final_dmg = maxf(3.0, amount * (0.20 if is_boss_like else 0.28))
		if state != null:
			state.play_sfx("shield_block", 0.78, 0.08)
		_spawn_status_popup("GUARDED! PARRY [Right-Click / Shift]", Color(0.85, 0.88, 0.96))

	hp = max(0.0, hp - final_dmg)
	_hit_flash = 0.16
	_knockback = push_dir * (2.2 if guarded else (4.2 if is_boss_like else 6.8))
	_hp_bar_root.visible = not is_boss_like
	if _hp_bar_fill:
		_hp_bar_fill.scale.x = max(0.01, hp / max_hp)
	_spawn_damage_popup(final_dmg, is_crit)
	if is_boss_like and state != null and state.has_method("update_boss"):
		state.update_boss(hp > 0.0, display_name, hp, max_hp)
	if _state == "patrol":
		_state = "chase"
		_set_combat_registered(true)
		if is_boss_like:
			_trigger_boss_voice("aggro")
		else:
			_trigger_foe_aggro_bark()
	if hp > 0.0 and state != null:
		if is_boss_like and is_crit and _boss_hurt_cd <= 0.0:
			_boss_hurt_cd = 2.6
			if is_mystical_beast:
				state.play_sfx("animal_bird_squawk" if creature_form == "griffin" else "animal_beast_growl", 0.84, 0.09)
			else:
				state.play_bark_random(["boss_hurt_1", "boss_hurt_2", "boss_hurt_3"], 0.88, 0.92, 0.05)
		elif not is_boss_like and _foe_hurt_cd <= 0.0 and randf() < 0.65:
			_foe_hurt_cd = 1.6
			state.play_bark_random(["foe_hurt_1", "foe_hurt_2", "foe_hurt_3", "foe_hurt_4", "foe_hurt_5"], 0.82, 1.0, 0.08)
	if hp <= 0.0:
		_die()


func _trigger_foe_aggro_bark() -> void:
	if _foe_aggro_barked or state == null:
		return
	_foe_aggro_barked = true
	var clips: Array = ["foe_vale_aggro_1", "foe_vale_aggro_2", "foe_vale_aggro_3"]
	if enemy_theme == "marsh":
		clips = ["foe_marsh_aggro_1", "foe_marsh_aggro_2"]
	elif enemy_theme == "forge":
		clips = ["foe_forge_aggro_1", "foe_forge_aggro_2"]
	elif enemy_theme == "frost":
		clips = ["foe_frost_aggro_1", "foe_frost_aggro_2"]
	elif enemy_theme == "sanctuary" or enemy_theme == "eclipse":
		clips = ["foe_sanc_aggro_1", "foe_sanc_aggro_2"]
	state.play_bark_random(clips, 0.88, 1.0, 0.07)


func _tick_happy_animal(delta: float) -> void:
	if state == null or state.is_paused:
		return
	_animal_hop_phase += delta * (6.8 if _animal_kind == "bunny" else 5.2)
	_patrol_angle += delta * 0.72
	var target := home_pos + Vector3(cos(_patrol_angle) * 3.4, 0.0, sin(_patrol_angle * 1.15) * 3.4)
	var player := get_tree().get_first_node_in_group("soe_player") as Node3D
	if player != null and is_instance_valid(player) and not state.in_title_screen:
		var dp := player.global_position - global_position
		dp.y = 0.0
		if dp.length() < 9.5 and dp.length() > 2.4:
			target = player.global_position
		_animal_chatter_cd -= delta
		if _animal_chatter_cd <= 0.0 and dp.length() < 11.5:
			_animal_chatter_cd = randf_range(9.5, 18.0)
			state.play_sfx(_get_animal_sfx(), 0.44, 0.10)
	var to_t := target - global_position
	to_t.y = 0.0
	if to_t.length() > 0.4:
		var dir := to_t.normalized()
		velocity.x = lerpf(velocity.x, dir.x * 2.4, clampf(delta * 5.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, dir.z * 2.4, clampf(delta * 5.0, 0.0, 1.0))
		if _animal_spin_timer <= 0.0:
			var yaw := atan2(-dir.x, -dir.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, yaw, clampf(delta * 7.0, 0.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 6.0, 0.0, 1.0))
	if not is_on_floor():
		velocity.y -= 18.0 * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if _animal_spin_timer > 0.0:
		_animal_spin_timer = maxf(0.0, _animal_spin_timer - delta)
		_visual_root.rotation.y += delta * 14.0
		_visual_root.position.y = sin((_animal_spin_timer / 0.72) * PI) * 0.85
	else:
		_visual_root.position.y = absf(sin(_animal_hop_phase)) * (0.34 if _animal_kind == "bunny" else 0.14)
	if _animal_tail != null and is_instance_valid(_animal_tail):
		_animal_tail.rotation.y = sin(_animal_hop_phase * 2.4) * 0.55


func _die() -> void:
	_state = "dead"
	_set_combat_registered(false)
	var is_boss_like := is_elder or is_mystical_beast
	if is_boss_like and state != null and state.has_method("update_boss"):
		state.update_boss(false, display_name, 0.0, max_hp)
	_trigger_boss_voice("defeat")
	if state != null:
		if not is_boss_like:
			state.play_bark_random(["foe_die_1", "foe_die_2", "foe_die_3"], 0.82, 1.0, 0.08)
		state.play_sfx("spriggan_defeat", 0.90)
		state.spriggans_defeated += 1
		state.add_coins(8 if is_elder else (3 if is_stalker else 2))
		if "hollow warden" in _orig_enemy_name.to_lower():
			state.flags["warden_defeated"] = true
			state.shake_camera(0.45)
			state.rumble(0.55, 0.85, 0.45)
			state.narrate("THE HOLLOW WARDEN SHATTERS INTO GOLDEN-VIOLET ASH! The curse over the Haunted Watchtower lifts—claim the Rune of Iron from its altar!", "Narrator", 7.0)
		elif is_boss_like:
			state.shake_camera(0.45)
			state.rumble(0.55, 0.85, 0.45)
		elif is_stalker:
			state.narrate("The agile Bramble Stalker dissolves into violet mist, leaving tarnished gold behind.", "Narrator", 4.5)
		else:
			state.narrate("The Bramble Spriggan collapses into scorched twigs and dark ash, spilling ancient coins.", "Narrator", 4.5)
	_visual_root.visible = false
	_hp_bar_root.visible = false
	collision_layer = 0
	for child in get_children():
		if child is Area3D:
			child.collision_layer = 0
	_death_particles.restart()
	_death_particles.emitting = true
	defeated.emit(global_position)
	await get_tree().create_timer(1.2).timeout
	queue_free()


func _exit_tree() -> void:
	_set_combat_registered(false)
