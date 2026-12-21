extends CharacterBody3D
## Shard of Eternity: Rowan's sculpted 3rd-person rig with expressive face, 3-hit melee combo,
## Starlight Blade shockwave cleave, camera micro-shake, and Mouse/Keyboard + PlayStation controls.

signal target_changed(target_name: String, prompt_text: String, is_enemy: bool)

const Tex := preload("res://scripts/soe_textures.gd")
const Shaders := preload("res://scripts/soe_shaders.gd")
const Sculpt := preload("res://scripts/soe_sculptor.gd")
const Assets := preload("res://scripts/soe_assets.gd")

const MOVE_SPEED := 8.4
const BLOCK_SPEED := 3.6
const JUMP_VELOCITY := 6.6
const GRAVITY := 19.5
const STICK_DEADZONE := 0.18

var state: Node = null

var _model_root: Node3D
var _body_pivot: Node3D
var _head_node: Node3D
var _eyelids: Array = []
var _blink_timer: float = 2.8
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _cape: Node3D
var _cape_lower: Node3D
var _amulet_node: Node3D
var _sword_pivot: Node3D
var _sword_rusted: Node3D
var _sword_starlight: Node3D
var _sword_solaris: Node3D
var _honed_particles: CPUParticles3D
var _shield_node: Node3D
var _parry_ring_mesh: MeshInstance3D
var _shard_belt: Node3D
var _shard_light: OmniLight3D
var _hit_spark_particles: CPUParticles3D
var _cam_dist_curr: float = 8.2
var _slash_particles: CPUParticles3D
var _slash_arc_mesh: MeshInstance3D
var _slash_arc_mat: ShaderMaterial
var _slash_arc_timer: float = 0.0
var _parry_particles: CPUParticles3D
var _dodge_particles: CPUParticles3D
var _blessing_particles: CPUParticles3D
var _star_wave_mesh: MeshInstance3D
var _star_wave_time: float = -1.0
var _lock_reticle: Node3D
var _locked_enemy: Node3D = null

var _cam_pivot: Node3D
var _cam_pitch_node: Node3D
var _camera: Camera3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.35
var _cam_dist: float = 8.2
var _cam_shake: float = 0.0
var _right_dragging: bool = false
var _right_drag_pixels: float = 0.0
var _mouse_look_captured: bool = false
var _cursor_peek_held: bool = false
var current_target_pos: Vector3 = Vector3.ZERO
var has_target_pos: bool = false

var _is_blocking: bool = false
var _rmb_blocking: bool = false
var _block_held_time: float = 0.0
var _dodge_timer: float = 0.0
var _dodge_cooldown: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var _hitstop_timer: float = 0.0
var _attack_timer: float = 0.0
var _attack_cooldown: float = 0.0
var _attack_hit_applied: bool = false
var _combo_step: int = 0
var _combo_reset_timer: float = 0.0
var _walk_phase: float = 0.0
var _step_accum: float = 0.0
var _was_on_floor: bool = true
var _respawn_timer: float = 0.0
var _spawn_pos: Vector3 = Vector3(0.0, 0.25, 41.0)

var _current_interactable: Node3D = null
var _current_enemy: Node3D = null
var _auto_walk_target: Node3D = null
var _auto_walk_enemy: Node3D = null
var _auto_walk_item: String = ""

var _sun_wave_mesh: MeshInstance3D
var _sun_wave_mat: ShaderMaterial
var _sun_wave_time: float = -1.0


func _ready() -> void:
	add_to_group("soe_player")
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	collision_layer = 1
	collision_mask = 1
	_build_collision()
	_build_rowan_model()
	_build_camera_rig()
	_build_sun_sight_wave()
	_sync_equipment()

	if state != null:
		state.state_changed.connect(_sync_equipment)
		state.player_died.connect(_on_player_died)
		state.sun_sight_triggered.connect(_on_sun_sight_triggered)
		state.camera_shake_requested.connect(func(amp: float) -> void: _cam_shake = maxf(_cam_shake, amp))
		state.game_reset.connect(_on_game_reset)


func set_spawn_point(pos: Vector3) -> void:
	_spawn_pos = pos
	global_position = pos


func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.72
	shape.shape = cap
	shape.position = Vector3(0.0, 0.88, 0.0)
	add_child(shape)


func _build_rowan_model() -> void:
	_model_root = Node3D.new()
	add_child(_model_root)
	_body_pivot = Node3D.new()
	_model_root.add_child(_body_pivot)

	var tunic_mat := Tex.make_material("cloth_weave", Color(0.24, 0.34, 0.50), 0.84, 0.0, Vector3(2.2, 2.2, 1.0), false, 0.45)
	var cloak_mat := Tex.make_material("cloth_weave", Color(0.15, 0.21, 0.30), 0.90, 0.0, Vector3(2.0, 2.0, 1.0), false, 0.40)
	var leather_mat := Tex.make_material("dark_wood", Color(0.42, 0.28, 0.18), 0.78, 0.0, Vector3.ONE, false, 0.55)
	var steel_mat := Sculpt._flat_mat(Color(0.62, 0.66, 0.74), 0.34, 0.80)
	var gold_mat := Sculpt._flat_mat(Color(0.94, 0.76, 0.28), 0.26, 0.86, Color(0.9, 0.7, 0.2), 0.32)
	var skin_mat := Sculpt._flat_mat(Color(0.80, 0.62, 0.49), 0.78)

	# Sculpted Blender Medieval Riding Boots & Tapered Legs!
	_left_leg = Node3D.new()
	_left_leg.position = Vector3(-0.155, 0.74, 0.0)
	var lb_glb := Assets.instantiate("rowan_boot")
	if lb_glb != null:
		_left_leg.add_child(lb_glb)
	else:
		_left_leg.add_child(Sculpt._cyl(0.10, 0.082, 0.72, Vector3(0, -0.36, 0), leather_mat, 12))
	_right_leg = Node3D.new()
	_right_leg.position = Vector3(0.155, 0.74, 0.0)
	var rb_glb := Assets.instantiate("rowan_boot")
	if rb_glb != null:
		_right_leg.add_child(rb_glb)
	else:
		_right_leg.add_child(Sculpt._cyl(0.10, 0.082, 0.72, Vector3(0, -0.36, 0), leather_mat, 12))
	_body_pivot.add_child(_left_leg)
	_body_pivot.add_child(_right_leg)

	# Sculpted Blender Ranger Surcoat, Leather Cuirass, Baldric, Belt & Layered Steel Pauldrons!
	var torso_glb := Assets.instantiate("rowan_torso")
	if torso_glb != null:
		_body_pivot.add_child(torso_glb)
	else:
		var torso := Sculpt._cyl(0.265, 0.215, 0.68, Vector3(0.0, 1.08, 0.0), tunic_mat, 18)
		torso.scale = Vector3(1.06, 1.0, 0.70)
		_body_pivot.add_child(torso)

	# Flowing Draped Blender Ranger Cloak!
	_cape = Node3D.new()
	_cape.position = Vector3(0.0, 1.39, 0.16)
	_body_pivot.add_child(_cape)
	var cape_glb := Assets.instantiate("rowan_cape")
	if cape_glb != null:
		_cape.add_child(cape_glb)
		_cape_lower = null
	else:
		var cape_top := _make_box(Vector3(0.56, 0.50, 0.055), Vector3(0.0, -0.24, 0.03), cloak_mat)
		cape_top.rotation.x = 0.10
		_cape.add_child(cape_top)
		_cape_lower = Node3D.new()
		_cape_lower.position = Vector3(0.0, -0.46, 0.07)
		_cape.add_child(_cape_lower)
		var cape_bot := _make_box(Vector3(0.62, 0.52, 0.048), Vector3(0.0, -0.25, 0.02), cloak_mat)
		cape_bot.rotation.x = 0.14
		_cape_lower.add_child(cape_bot)

	# Subtle sculpted metallic Sun-Amulet Medallion (sits cleanly on tunic chest, zero neon glare!)
	_amulet_node = Node3D.new()
	_amulet_node.position = Vector3(0.0, 1.18, -0.232)
	_amulet_node.visible = false
	var am_mat := Sculpt._flat_mat(Color(0.90, 0.72, 0.26), 0.26, 0.90)
	_amulet_node.add_child(Sculpt._sphere(0.032, Vector3.ZERO, am_mat, Vector3(1.0, 1.12, 0.28), 14, 10))
	_body_pivot.add_child(_amulet_node)

	# EXPRESSIVE HIGH-RES SCULPTED HERO FACE + BLENDER LAYERED HAIR!
	_head_node = Sculpt.build_head_with_face(skin_mat, "hero", false, false)
	_head_node.position = Vector3(0.0, 1.70, 0.0)
	_body_pivot.add_child(_head_node)
	if _head_node.has_meta("eyelids"):
		_eyelids = _head_node.get_meta("eyelids")

	# Left Arm (Sculpted Blender Ranger Sleeve, Leather Bracer & Gloved Hand) + Curved Sun-Crest Heater Shield!
	_left_arm = Node3D.new()
	_left_arm.position = Vector3(-0.35, 1.36, 0.0)
	var la_glb := Assets.instantiate("rowan_arm")
	if la_glb != null:
		_left_arm.add_child(la_glb)
	else:
		_left_arm.add_child(Sculpt._cyl(0.084, 0.066, 0.55, Vector3(0, -0.275, 0), tunic_mat, 12))
	_body_pivot.add_child(_left_arm)

	_shield_node = Node3D.new()
	_shield_node.position = Vector3(-0.12, -0.40, -0.04)
	_shield_node.quaternion = Quaternion.from_euler(Vector3(0.0, PI * 0.5, 0.0))
	_left_arm.add_child(_shield_node)
	var sh_glb := Assets.instantiate("shield_sun")
	if sh_glb != null:
		_shield_node.add_child(sh_glb)
	else:
		_shield_node.add_child(_make_box(Vector3(0.48, 0.62, 0.07), Vector3.ZERO, Tex.make_material("dark_wood", Color(0.55, 0.44, 0.32), 0.8)))

	# 3D Golden Sun-Parry Window Shimmer Ring right on the front face of Rowan's Heater Shield!
	_parry_ring_mesh = MeshInstance3D.new()
	var prt := TorusMesh.new()
	prt.inner_radius = 0.30
	prt.outer_radius = 0.345
	_parry_ring_mesh.mesh = prt
	_parry_ring_mesh.position = Vector3(0.0, 0.02, -0.10)
	_parry_ring_mesh.rotation_degrees.x = 90.0
	var prm := StandardMaterial3D.new()
	prm.albedo_color = Color(1.0, 0.90, 0.44, 0.78)
	prm.emission_enabled = true
	prm.emission = Color(1.0, 0.78, 0.24)
	prm.emission_energy_multiplier = 2.1
	prm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	prm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_parry_ring_mesh.material_override = prm
	_parry_ring_mesh.visible = false
	_shield_node.add_child(_parry_ring_mesh)

	# Right Arm (Sculpted Blender Ranger Sleeve, Leather Bracer & Gloved Hand) + Blender Forged Swords!
	_right_arm = Node3D.new()
	_right_arm.position = Vector3(0.35, 1.36, 0.0)
	var ra_glb := Assets.instantiate("rowan_arm")
	if ra_glb != null:
		ra_glb.scale.x = -1.0
		_right_arm.add_child(ra_glb)
	else:
		_right_arm.add_child(Sculpt._cyl(0.084, 0.066, 0.55, Vector3(0, -0.275, 0), tunic_mat, 12))
	_body_pivot.add_child(_right_arm)

	_sword_pivot = Node3D.new()
	_sword_pivot.position = Vector3(0.02, -0.55, -0.04)
	_sword_pivot.rotation.x = -0.35
	_right_arm.add_child(_sword_pivot)

	# Tier 1: Rusted Practice Blade (Blender forged tapered broadsword!)
	_sword_rusted = Node3D.new()
	_sword_pivot.add_child(_sword_rusted)
	var sw1 := Assets.instantiate("sword_rusted")
	if sw1 != null:
		_sword_rusted.add_child(sw1)
	else:
		_sword_rusted.add_child(_make_box(Vector3(0.055, 0.022, 0.96), Vector3(0, 0, -0.64), steel_mat))

	# Tier 2: KIERAN'S STARLIGHT BLADE (Blender swept angel-wing guard + sapphire fuller!)
	_sword_starlight = Node3D.new()
	_sword_pivot.add_child(_sword_starlight)
	var sw2 := Assets.instantiate("sword_starlight")
	if sw2 != null:
		_sword_starlight.add_child(sw2)
	else:
		_sword_starlight.add_child(_make_box(Vector3(0.082, 0.026, 1.22), Vector3(0, 0, -0.78), gold_mat))
	var blade_light := OmniLight3D.new()
	blade_light.light_color = Color(0.55, 0.84, 1.0)
	blade_light.light_energy = 0.52
	blade_light.omni_range = 4.0
	blade_light.position = Vector3(0, 0, -0.78)
	_sword_starlight.add_child(blade_light)

	# Tier 3: SOLARIS RUNEBLADE (Blender crowned sun-flare guard + molten fuller!)
	_sword_solaris = Node3D.new()
	_sword_pivot.add_child(_sword_solaris)
	var sw3 := Assets.instantiate("sword_solaris")
	if sw3 != null:
		_sword_solaris.add_child(sw3)
	else:
		_sword_solaris.add_child(_make_box(Vector3(0.095, 0.028, 1.32), Vector3(0, 0, -0.82), gold_mat))
	var solar_light := OmniLight3D.new()
	solar_light.light_color = Color(1.0, 0.68, 0.26)
	solar_light.light_energy = 0.48
	solar_light.omni_range = 4.4
	solar_light.position = Vector3(0, 0, -0.82)
	_sword_solaris.add_child(solar_light)

	# Glowing Faceted Blender Sun-Shard on belt (soft warm hip lantern without blowing out Rowan's face!)
	_shard_belt = Node3D.new()
	_shard_belt.position = Vector3(-0.31, 0.80, 0.04)
	_body_pivot.add_child(_shard_belt)
	var shard_glb := Assets.instantiate("sun_shard_crystal")
	if shard_glb != null:
		shard_glb.scale = Vector3.ONE * 0.36
		_shard_belt.add_child(shard_glb)
	else:
		var shard_mesh := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.14, 0.24, 0.08)
		shard_mesh.mesh = prism
		shard_mesh.material_override = Sculpt._flat_mat(Color(1.0, 0.88, 0.46), 0.24, 0.2, Color(1.0, 0.74, 0.24), 1.45)
		_shard_belt.add_child(shard_mesh)

	# Crisp directional steel impact sparks on melee hit!
	_hit_spark_particles = CPUParticles3D.new()
	_hit_spark_particles.emitting = false
	_hit_spark_particles.one_shot = true
	_hit_spark_particles.amount = 18
	_hit_spark_particles.lifetime = 0.26
	_hit_spark_particles.explosiveness = 0.96
	_hit_spark_particles.direction = Vector3(0.0, 0.45, -1.0)
	_hit_spark_particles.spread = 64.0
	_hit_spark_particles.initial_velocity_min = 4.8
	_hit_spark_particles.initial_velocity_max = 9.4
	_hit_spark_particles.gravity = Vector3(0.0, -9.5, 0.0)
	var hsm := SphereMesh.new()
	hsm.radius = 0.022
	hsm.height = 0.082
	hsm.radial_segments = 4
	hsm.rings = 2
	var hsmat := Sculpt._flat_mat(Color(1.0, 0.90, 0.48), 0.1, 0.0, Color(1.0, 0.72, 0.22), 2.1)
	hsmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hsm.material = hsmat
	_hit_spark_particles.mesh = hsm
	_hit_spark_particles.position = Vector3(0.0, 1.15, -1.25)
	_model_root.add_child(_hit_spark_particles)

	_shard_light = OmniLight3D.new()
	_shard_light.light_color = Color(1.0, 0.82, 0.48)
	_shard_light.light_energy = 0.52
	_shard_light.omni_range = 5.2
	_shard_belt.add_child(_shard_light)

	# Sleek golden-starlight melee swing sparks (crisp diamond shards, zero oversized snowballs!)
	_slash_particles = CPUParticles3D.new()
	_slash_particles.emitting = false
	_slash_particles.one_shot = true
	_slash_particles.amount = 20
	_slash_particles.lifetime = 0.34
	_slash_particles.explosiveness = 0.94
	_slash_particles.direction = Vector3(0.0, 0.25, -1.0)
	_slash_particles.spread = 58.0
	_slash_particles.initial_velocity_min = 3.2
	_slash_particles.initial_velocity_max = 6.6
	_slash_particles.gravity = Vector3(0.0, -4.2, 0.0)
	var sp_mesh := SphereMesh.new()
	sp_mesh.radius = 0.020
	sp_mesh.height = 0.088
	sp_mesh.radial_segments = 4
	sp_mesh.rings = 2
	var spm := Sculpt._flat_mat(Color(1.0, 0.88, 0.48), 0.1, 0.0, Color(1.0, 0.72, 0.24), 1.95)
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sp_mesh.material = spm
	_slash_particles.mesh = sp_mesh
	_slash_particles.position = Vector3(0.0, 1.12, -0.95)
	_model_root.add_child(_slash_particles)

	# Wishing Well Golden Speed-Blessing Aura particles!
	_blessing_particles = CPUParticles3D.new()
	_blessing_particles.emitting = false
	_blessing_particles.amount = 16
	_blessing_particles.lifetime = 0.75
	_blessing_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_blessing_particles.emission_ring_radius = 0.48
	_blessing_particles.gravity = Vector3(0.0, 1.2, 0.0)
	var bp_mesh := SphereMesh.new()
	bp_mesh.radius = 0.045
	bp_mesh.height = 0.09
	bp_mesh.material = Sculpt._flat_mat(Color(1.0, 0.88, 0.42), 0.2, 0.0, Color(1.0, 0.78, 0.26), 2.4)
	_blessing_particles.mesh = bp_mesh
	_blessing_particles.position = Vector3(0.0, 0.4, 0.0)
	_model_root.add_child(_blessing_particles)

	# Starlight 3rd-hit expanding cleave ring!
	_star_wave_mesh = MeshInstance3D.new()
	var tr := TorusMesh.new()
	tr.inner_radius = 0.78
	tr.outer_radius = 1.0
	_star_wave_mesh.mesh = tr
	var swm := StandardMaterial3D.new()
	swm.albedo_color = Color(0.55, 0.88, 1.0, 0.82)
	swm.emission_enabled = true
	swm.emission = Color(0.50, 0.85, 1.0)
	swm.emission_energy_multiplier = 3.2
	swm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	swm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_star_wave_mesh.material_override = swm
	_star_wave_mesh.position = Vector3(0.0, 0.95, 0.0)
	_star_wave_mesh.visible = false
	add_child(_star_wave_mesh)

	# Glowing Honed Blade aura sparks (active after Torin's Whetstone!)
	_honed_particles = CPUParticles3D.new()
	_honed_particles.emitting = false
	_honed_particles.amount = 10
	_honed_particles.lifetime = 0.55
	_honed_particles.gravity = Vector3(0, 0.4, 0)
	var hp_m := SphereMesh.new()
	hp_m.radius = 0.032
	hp_m.height = 0.064
	hp_m.material = Sculpt._flat_mat(Color(0.82, 0.94, 1.0), 0.1, 0.0, Color(0.60, 0.88, 1.0), 2.8)
	_honed_particles.mesh = hp_m
	_honed_particles.position = Vector3(0, -0.52, -0.68)
	_right_arm.add_child(_honed_particles)

	# Curved Crescent Sword Slash Arc VFX!
	_slash_arc_mesh = MeshInstance3D.new()
	var aq := PlaneMesh.new()
	aq.size = Vector2(3.1, 3.1)
	_slash_arc_mesh.mesh = aq
	_slash_arc_mat = Shaders.make_slash_arc_material()
	_slash_arc_mesh.material_override = _slash_arc_mat
	_slash_arc_mesh.position = Vector3(0.0, 1.12, -0.85)
	_slash_arc_mesh.visible = false
	_model_root.add_child(_slash_arc_mesh)

	# Golden Sun-Parry burst sparks (crisp steel clash shards!)
	_parry_particles = CPUParticles3D.new()
	_parry_particles.emitting = false
	_parry_particles.one_shot = true
	_parry_particles.amount = 34
	_parry_particles.lifetime = 0.48
	_parry_particles.explosiveness = 0.95
	_parry_particles.spread = 120.0
	_parry_particles.initial_velocity_min = 4.0
	_parry_particles.initial_velocity_max = 8.2
	_parry_particles.gravity = Vector3(0, -5.5, 0)
	var pm_p := SphereMesh.new()
	pm_p.radius = 0.028
	pm_p.height = 0.11
	pm_p.radial_segments = 4
	pm_p.rings = 2
	var pm_mat := Sculpt._flat_mat(Color(1.0, 0.94, 0.52), 0.1, 0.0, Color(1.0, 0.80, 0.24), 2.8)
	pm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm_p.material = pm_mat
	_parry_particles.mesh = pm_p
	_parry_particles.position = Vector3(-0.25, 1.15, -0.55)
	_model_root.add_child(_parry_particles)

	# Subtle translucent dodge-roll & jump-landing dust puffs (zero glowing white beads!)
	_dodge_particles = CPUParticles3D.new()
	_dodge_particles.emitting = false
	_dodge_particles.one_shot = true
	_dodge_particles.amount = 14
	_dodge_particles.lifetime = 0.38
	_dodge_particles.explosiveness = 0.88
	_dodge_particles.direction = Vector3(0, 0.55, 1.0)
	_dodge_particles.spread = 70.0
	_dodge_particles.initial_velocity_min = 1.1
	_dodge_particles.initial_velocity_max = 2.6
	_dodge_particles.gravity = Vector3(0, -2.5, 0)
	var dp_m := SphereMesh.new()
	dp_m.radius = 0.032
	dp_m.height = 0.064
	var dp_mat := StandardMaterial3D.new()
	dp_mat.albedo_color = Color(0.68, 0.66, 0.62, 0.42)
	dp_mat.roughness = 0.96
	dp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dp_m.material = dp_mat
	_dodge_particles.mesh = dp_m
	_dodge_particles.position = Vector3(0, 0.14, 0)
	_model_root.add_child(_dodge_particles)

	# Target Lock-On Rotating Golden Diamond Compass (floats crisply over locked foe!)
	_lock_reticle = Node3D.new()
	_lock_reticle.visible = false
	var lmat := Sculpt._flat_mat(Color(1.0, 0.86, 0.34), 0.1, 0.0, Color(1.0, 0.78, 0.24), 2.8)
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lt := TorusMesh.new()
	lt.inner_radius = 0.26
	lt.outer_radius = 0.31
	var lmi := MeshInstance3D.new()
	lmi.mesh = lt
	lmi.rotation_degrees.x = 90.0
	lmi.material_override = lmat
	_lock_reticle.add_child(lmi)
	for di in range(4):
		var a := float(di) * PI * 0.5
		var pt := MeshInstance3D.new()
		var pm_d := SphereMesh.new()
		pm_d.radius = 0.065
		pm_d.height = 0.16
		pm_d.radial_segments = 4
		pm_d.rings = 2
		pt.mesh = pm_d
		pt.position = Vector3(cos(a) * 0.40, sin(a) * 0.40, 0.0)
		pt.rotation.z = a + PI * 0.5
		pt.material_override = lmat
		_lock_reticle.add_child(pt)
	add_child(_lock_reticle)


func _make_cyl_limb(pivot_pos: Vector3, r_top: float, r_bot: float, height: float, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	pivot.add_child(Sculpt._cyl(r_top, r_bot, height, Vector3(0.0, -height * 0.5, 0.0), mat, 12))
	return pivot


func _make_limb(pivot_pos: Vector3, size: Vector3, mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pivot_pos
	pivot.add_child(_make_box(size, Vector3(0.0, -size.y * 0.5, 0.0), mat))
	return pivot


func _make_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _build_camera_rig() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.position = Vector3(0.0, 1.55, 0.0)
	add_child(_cam_pivot)

	_cam_pitch_node = Node3D.new()
	_cam_pitch_node.rotation.x = _cam_pitch
	_cam_pivot.add_child(_cam_pitch_node)

	_camera = Camera3D.new()
	_camera.fov = 56.0
	_camera.near = 0.15
	_camera.far = 260.0
	_camera.position = Vector3(0.0, 0.0, _cam_dist)
	_camera.current = true
	_cam_pitch_node.add_child(_camera)


func _build_sun_sight_wave() -> void:
	_sun_wave_mesh = MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 24
	sp.rings = 14
	_sun_wave_mesh.mesh = sp
	_sun_wave_mat = Shaders.make_sun_sight_material()
	_sun_wave_mesh.material_override = _sun_wave_mat
	_sun_wave_mesh.visible = false
	_sun_wave_mesh.position = Vector3(0.0, 1.0, 0.0)
	add_child(_sun_wave_mesh)


func _sync_equipment() -> void:
	if state == null:
		return
	if _shard_belt:
		_shard_belt.visible = state.has_shard
	if _sword_rusted:
		_sword_rusted.visible = state.weapon_tier == 1
	if _sword_starlight:
		_sword_starlight.visible = state.weapon_tier == 2
	if _sword_solaris:
		_sword_solaris.visible = state.weapon_tier >= 3
	if _shield_node:
		_shield_node.visible = state.weapon_tier >= 1
	if _blessing_particles:
		_blessing_particles.emitting = state.speed_blessing_timer > 0.0
	if _amulet_node:
		_amulet_node.visible = bool(state.has_sun_amulet)
	if _honed_particles:
		_honed_particles.emitting = state.weapon_tier >= 1 and bool(state.blade_sharpened)


func capture_mouse_look(enable: bool) -> void:
	_mouse_look_captured = enable
	_cursor_peek_held = false
	if enable and state != null and not state.in_title_screen and not state.is_paused and not bool(state.dialogue_menu_open):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		# Never let modifier/mouse states stick if Windows ever steals focus!
		_cursor_peek_held = false
		_right_dragging = false
		_rmb_blocking = false
		_is_blocking = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if state != null and not state.in_title_screen and not state.is_paused and not bool(state.dialogue_menu_open) and not state.is_dead:
			_mouse_look_captured = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func get_camera() -> Camera3D:
	return _camera


func _unhandled_input(event: InputEvent) -> void:
	if state == null or state.in_title_screen or state.is_paused or state.is_dead or bool(state.dialogue_menu_open):
		return

	if event is InputEventJoypadButton and event.pressed:
		state.set_input_mode("gamepad")
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.35:
		state.set_input_mode("gamepad")
	elif event is InputEventKey:
		var ke := event as InputEventKey
		# Absorb Alt / Tab / Menu keys cleanly in gameplay so Windows focus or Godot UI focus never triggers!
		if ke.keycode in [KEY_ALT, KEY_TAB, KEY_MENU]:
			get_viewport().set_input_as_handled()
			return
		if ke.pressed:
			state.set_input_mode("kbm")
			if ke.keycode == KEY_F11:
				var cur_m := DisplayServer.window_get_mode()
				var go_fs := cur_m != DisplayServer.WINDOW_MODE_FULLSCREEN and cur_m != DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if go_fs else DisplayServer.WINDOW_MODE_WINDOWED)
				get_viewport().set_input_as_handled()
				return
			# Quick keyboard Satchel keys (1-9) & X to use ration/whetstone without freeing cursor!
			if ke.keycode >= KEY_1 and ke.keycode <= KEY_9:
				var slot_i := ke.keycode - KEY_1
				if slot_i < state.inventory.size():
					var item_id: String = state.inventory[slot_i]
					var info: Dictionary = state.get_item_def(item_id)
					state.play_sfx("ui_click")
					if bool(info.get("consumable", false)) and state.selected_item_id == item_id:
						state.use_item_on_self(item_id)
					else:
						state.select_item(item_id)
				return
			if ke.keycode == KEY_X:
				state.use_item_on_self()
				return
	elif event is InputEventMouseButton and event.pressed:
		state.set_input_mode("kbm")
	elif event is InputEventMouseMotion and event.relative.length() > 2.0:
		state.set_input_mode("kbm")

	# Two-finger laptop trackpad scroll/pan zooms camera cleanly!
	if event is InputEventPanGesture:
		var pg := event as InputEventPanGesture
		_cam_dist = clampf(_cam_dist + pg.delta.y * 0.35, 4.4, 13.0)

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			# RIGHT-CLICK = INSTANT SUN-PARRY / BLOCK (zero Windows Sticky Keys risk!)
			_rmb_blocking = mb.pressed
			if mb.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				capture_mouse_look(true)
			elif not mb.pressed and state.selected_item_id != "" and _block_held_time < 0.22 and _find_nearest_enemy(12.0) == null:
				state.select_item("")
				state.play_sfx("ui_click")
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.65, 4.4, 13.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.65, 4.4, 13.0)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			_toggle_lock_on()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				capture_mouse_look(true)
			_handle_left_click()

	# MODERN TRACKPAD / MOUSE-LOOK: simply sliding finger on trackpad or moving mouse orbits camera!
	if event is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _right_dragging):
		var rel := (event as InputEventMouseMotion).relative
		_right_drag_pixels += rel.length()
		var sens := 0.0048 if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else 0.0065
		_cam_yaw -= rel.x * sens
		_cam_pitch = clampf(_cam_pitch - rel.y * (sens * 0.85), -1.05, -0.06)

	if event.is_action_pressed("soe_sun_sight"):
		state.trigger_sun_sight(global_position)
	elif event.is_action_pressed("soe_interact"):
		_trigger_interact_action()
	elif event.is_action_pressed("soe_attack"):
		_try_attack()
	elif event.is_action_pressed("soe_inv_prev"):
		state.cycle_inventory(-1)
	elif event.is_action_pressed("soe_inv_next"):
		state.cycle_inventory(1)
	elif event.is_action_pressed("soe_inv_use"):
		state.use_item_on_self()
	elif event.is_action_pressed("soe_recenter"):
		_cam_yaw = _model_root.rotation.y + PI
		_cam_pitch = -0.35
	elif event.is_action_pressed("soe_lock"):
		_toggle_lock_on()
	elif event.is_action_pressed("soe_dodge"):
		_try_dodge_roll()
	elif event.is_action_pressed("soe_hop"):
		if state.input_mode == "gamepad" and state.selected_item_id != "":
			state.select_item("")
			state.play_sfx("ui_click")
		elif state.input_mode == "gamepad" and Vector2(velocity.x, velocity.z).length() > 1.8 and _dodge_cooldown <= 0.0:
			_try_dodge_roll()
		elif is_on_floor():
			velocity.y = JUMP_VELOCITY
			state.play_sfx("footstep_grass", 0.55)


func _do_interact(inter: Node3D, item_id: String) -> void:
	if state != null and state.has_method("set_next_narrate_anchor"):
		state.set_next_narrate_anchor(inter.global_position + Vector3(0.0, 1.9, 0.0))
	inter.call("interact", self, item_id)


func _handle_left_click() -> void:
	if state.audio != null:
		state.audio.start_music()
	var hit := _raycast_under_mouse()
	if hit.has("enemy") and is_instance_valid(hit["enemy"]):
		var enemy: Node3D = hit["enemy"]
		if global_position.distance_to(enemy.global_position) <= 3.6:
			_face_position(enemy.global_position)
			_try_attack()
		else:
			_auto_walk_enemy = enemy
			_auto_walk_target = null
		return

	if hit.has("breakable") and is_instance_valid(hit["breakable"]):
		var brk: Node3D = hit["breakable"]
		if global_position.distance_to(brk.global_position) <= 3.5:
			_face_position(brk.global_position)
			_try_attack()
		else:
			_auto_walk_enemy = brk
			_auto_walk_target = null
		return

	if hit.has("interactable") and is_instance_valid(hit["interactable"]):
		var inter: Node3D = hit["interactable"]
		var dist := global_position.distance_to(inter.global_position)
		if dist <= float(inter.get("interact_range")) + 0.4:
			_face_position(inter.global_position)
			_do_interact(inter, state.selected_item_id)
		elif dist <= 18.0:
			_auto_walk_target = inter
			_auto_walk_enemy = null
			_auto_walk_item = state.selected_item_id
		else:
			state.narrate("That is too far off in the mist—draw a little closer first.", "Narrator", 3.2, inter.global_position + Vector3(0.0, 1.8, 0.0))
		return

	# If near a proximity interactable and no enemy is in melee range, interact; otherwise swing sword!
	if state.weapon_tier >= 1 and _find_nearest_enemy(4.8) != null:
		_try_attack()
	elif _current_interactable != null and is_instance_valid(_current_interactable) and global_position.distance_to(_current_interactable.global_position) <= float(_current_interactable.get("interact_range")) + 0.5:
		_face_position(_current_interactable.global_position)
		_do_interact(_current_interactable, state.selected_item_id)
	elif state.weapon_tier >= 1:
		_try_attack()


func _trigger_interact_action() -> void:
	if state.audio != null:
		state.audio.start_music()
	if _current_interactable != null and is_instance_valid(_current_interactable):
		var dist := global_position.distance_to(_current_interactable.global_position)
		if dist <= float(_current_interactable.get("interact_range")) + 0.6:
			_face_position(_current_interactable.global_position)
			_do_interact(_current_interactable, state.selected_item_id)
			return
	var nearest := _find_best_proximity_interactable(4.4)
	if nearest != null:
		_face_position(nearest.global_position)
		_do_interact(nearest, state.selected_item_id)


func _toggle_lock_on() -> void:
	if is_instance_valid(_locked_enemy):
		_locked_enemy = null
		state.play_sfx("ui_click", 0.55)
		return
	var cand := _find_nearest_enemy(17.0)
	if cand != null:
		_locked_enemy = cand
		state.play_sfx("ui_click", 0.75, 0.04)


func _try_dodge_roll() -> void:
	if _dodge_timer > 0.0 or _dodge_cooldown > 0.0:
		return
	var mv := Vector2(
		Input.get_action_strength("soe_right") - Input.get_action_strength("soe_left"),
		Input.get_action_strength("soe_back") - Input.get_action_strength("soe_forward")
	)
	if mv.length() > 0.15:
		var cb := Basis(Vector3.UP, _cam_yaw)
		_dodge_dir = (cb.x * mv.x + cb.z * mv.y)
		_dodge_dir.y = 0.0
		_dodge_dir = _dodge_dir.normalized()
	else:
		_dodge_dir = (-_model_root.global_transform.basis.z).normalized()
	_dodge_timer = 0.36
	_dodge_cooldown = float(state.call("get_dodge_cooldown"))
	_attack_timer = 0.0
	_is_blocking = false
	_model_root.rotation.y = atan2(-_dodge_dir.x, -_dodge_dir.z)
	state.play_sfx("dodge_whoosh", 0.82, 0.08)
	if randf() < 0.42:
		state.play_bark("rowan_dodge_1", 0.72, 1.0, 0.06)
	state.rumble(0.16, 0.22, 0.10)
	if _dodge_particles:
		_dodge_particles.restart()
		_dodge_particles.emitting = true


func _try_attack() -> void:
	if _attack_cooldown > 0.0 or _dodge_timer > 0.08:
		return
	if state.weapon_tier == 0:
		state.narrate("You have no blade drawn! Claim the rusted sword beside the homestead.", "Narrator", 4.0)
		return
	var near_enemy: Node3D = _locked_enemy if (is_instance_valid(_locked_enemy) and global_position.distance_to(_locked_enemy.global_position) < 6.0) else _find_nearest_enemy(4.8)
	if near_enemy != null:
		_face_position(near_enemy.global_position)
	_combo_step = (_combo_step % 3) + 1  # 1 -> 2 -> 3 (overhead cleave!)
	_combo_reset_timer = 1.15
	_attack_timer = 0.36 if _combo_step == 3 else 0.30
	_attack_cooldown = 0.42 if _combo_step == 3 else 0.36
	_attack_hit_applied = false
	state.play_sfx("sword_swing", 0.90, 0.08)
	if _combo_step == 3 and randf() < 0.65:
		state.play_bark_random(["rowan_cleave_1", "rowan_cleave_2"], 0.82, 1.0, 0.05)
	elif randf() < 0.36:
		state.play_bark_random(["rowan_swing_1", "rowan_swing_2", "rowan_swing_3"], 0.74, 1.0, 0.06)
	# Trigger curved glowing Crescent Slash Arc!
	_slash_arc_timer = 0.24
	if _slash_arc_mesh and _slash_arc_mat:
		_slash_arc_mesh.visible = true
		var is_frostfire: bool = bool(state.flags.get("frostfire_edge_found", false))
		var is_solaris: bool = state.weapon_tier >= 3
		var is_star: bool = state.weapon_tier == 2
		if is_frostfire:
			_slash_arc_mat.set_shader_parameter("inner_col", Color(0.70, 0.98, 1.0))
			_slash_arc_mat.set_shader_parameter("outer_col", Color(1.0, 0.62, 0.18))
			_slash_arc_mesh.scale = Vector3.ONE * 1.56
		elif is_solaris:
			_slash_arc_mat.set_shader_parameter("inner_col", Color(1.0, 0.96, 0.72))
			_slash_arc_mat.set_shader_parameter("outer_col", Color(1.0, 0.44, 0.14))
			_slash_arc_mesh.scale = Vector3.ONE * 1.48
		elif is_star:
			_slash_arc_mat.set_shader_parameter("inner_col", Color(0.88, 0.96, 1.0))
			_slash_arc_mat.set_shader_parameter("outer_col", Color(0.45, 0.72, 1.0))
			_slash_arc_mesh.scale = Vector3.ONE * 1.35
		else:
			_slash_arc_mat.set_shader_parameter("inner_col", Color(1.0, 0.92, 0.66))
			_slash_arc_mat.set_shader_parameter("outer_col", Color(0.95, 0.62, 0.26))
			_slash_arc_mesh.scale = Vector3.ONE * 0.95
		if _combo_step == 1:
			_slash_arc_mesh.rotation_degrees = Vector3(12, 0, -18)
		elif _combo_step == 2:
			_slash_arc_mesh.rotation_degrees = Vector3(14, 180, 18)
		else:
			_slash_arc_mesh.rotation_degrees = Vector3(0, 0, 88)
	if state.weapon_tier >= 2 and _slash_particles:
		_slash_particles.restart()
		_slash_particles.emitting = true


func _physics_process(delta: float) -> void:
	if state == null or state.in_title_screen or state.is_paused:
		_update_camera_transform(delta)
		return

	if state.is_dead:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			state.is_dead = false
			state.restore_all()
			if bool(state.in_dungeon):
				state.in_dungeon = false
				state.active_dungeon_name = ""
				var rpos: Vector3 = state.dungeon_return_pos
				global_position = rpos if rpos.length() > 0.5 else _spawn_pos
			else:
				global_position = _spawn_pos
			velocity = Vector3.ZERO
			state.narrate("Rowan gasps awake at the threshold, the Sun-Shard's ember warming his cloak.", "Narrator", 5.0)
		return

	if bool(state.dialogue_menu_open):
		velocity.x = lerpf(velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		if not is_on_floor():
			velocity.y -= GRAVITY * delta
		move_and_slide()
		_animate_rowan(delta, 0.0)
		_update_camera_transform(delta)
		return

	if _hitstop_timer > 0.0:
		_hitstop_timer = maxf(0.0, _hitstop_timer - delta)
		_update_camera_transform(delta)
		return

	_poll_gamepad_camera(delta)

	# Validate lock-on target & smoothly orient camera toward locked enemy
	if is_instance_valid(_locked_enemy):
		if not _locked_enemy.visible or global_position.distance_to(_locked_enemy.global_position) > 20.0:
			_locked_enemy = null
		else:
			var to_lk := _locked_enemy.global_position - global_position
			to_lk.y = 0.0
			if to_lk.length() > 0.5:
				var desired_yaw := atan2(-to_lk.x, -to_lk.z)
				_cam_yaw = lerp_angle(_cam_yaw, desired_yaw, clampf(delta * 4.5, 0.0, 1.0))
			if _lock_reticle:
				_lock_reticle.visible = true
				_lock_reticle.global_position = _locked_enemy.global_position + Vector3(0.0, 2.55, 0.0)
				_lock_reticle.rotation.y += delta * 3.5
	elif _lock_reticle:
		_lock_reticle.visible = false

	# Keep mouse strictly captured inside window during active combat so clicks never escape to Windows!
	if _mouse_look_captured and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.window_is_focused():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	var l2_pressed := false
	for dev in Input.get_connected_joypads():
		if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.35:
			l2_pressed = true
			break
	var wants_block: bool = (_rmb_blocking or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_action_pressed("soe_block") or l2_pressed) and int(state.weapon_tier) >= 1 and _attack_timer <= 0.0 and _dodge_timer <= 0.0
	if wants_block:
		_block_held_time += delta
	else:
		_block_held_time = 0.0
	_is_blocking = wants_block

	if _dodge_cooldown > 0.0:
		_dodge_cooldown = maxf(0.0, _dodge_cooldown - delta)
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)

	var move_vec := Vector2(
		Input.get_action_strength("soe_right") - Input.get_action_strength("soe_left"),
		Input.get_action_strength("soe_back") - Input.get_action_strength("soe_forward")
	)
	if move_vec.length() > 0.12:
		_auto_walk_target = null
		_auto_walk_enemy = null
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var move_dir := Vector3.ZERO
	if move_vec.length() > 0.05:
		var cam_basis := Basis(Vector3.UP, _cam_yaw)
		move_dir = (cam_basis.x * move_vec.x + cam_basis.z * move_vec.y)
		move_dir.y = 0.0
		if move_dir.length() > 0.01:
			move_dir = move_dir.normalized()
	elif _auto_walk_target != null and is_instance_valid(_auto_walk_target) and bool(_auto_walk_target.get("is_active")):
		var to_t := _auto_walk_target.global_position - global_position
		to_t.y = 0.0
		if to_t.length() <= float(_auto_walk_target.get("interact_range")) * 0.88:
			_face_position(_auto_walk_target.global_position)
			var t := _auto_walk_target
			_auto_walk_target = null
			_do_interact(t, _auto_walk_item)
		else:
			move_dir = to_t.normalized()
	elif _auto_walk_enemy != null and is_instance_valid(_auto_walk_enemy):
		var to_e := _auto_walk_enemy.global_position - global_position
		to_e.y = 0.0
		if to_e.length() <= 2.75:
			_face_position(_auto_walk_enemy.global_position)
			_auto_walk_enemy = null
			_try_attack()
		else:
			move_dir = to_e.normalized()

	var base_spd := MOVE_SPEED * float(state.call("get_move_speed_mult")) * (1.28 if state.speed_blessing_timer > 0.0 else 1.0)
	if _dodge_timer > 0.0:
		var roll_spd := base_spd * 1.85
		velocity.x = _dodge_dir.x * roll_spd
		velocity.z = _dodge_dir.z * roll_spd
	else:
		var speed := BLOCK_SPEED if _is_blocking else base_spd
		velocity.x = lerpf(velocity.x, move_dir.x * speed, clampf(delta * 11.5, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, move_dir.z * speed, clampf(delta * 11.5, 0.0, 1.0))

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -0.1

	var pre_vy := velocity.y
	move_and_slide()
	var on_fl := is_on_floor()
	if on_fl and not _was_on_floor and pre_vy < -4.2 and _dodge_particles != null:
		_dodge_particles.restart()
		_dodge_particles.emitting = true
		state.play_sfx("footstep_stone" if (absf(global_position.x) < 12.0 and absf(global_position.z) < 18.0) else "footstep_grass", 0.50, 0.08)
	_was_on_floor = on_fl
	if bool(state.in_dungeon):
		global_position.x = clampf(global_position.x, 144.0, 176.0)
		global_position.z = clampf(global_position.z, -48.0, 10.6)
	else:
		global_position.x = clampf(global_position.x, -98.0, 98.0)
		global_position.z = clampf(global_position.z, -98.0, 98.0)

	if move_dir.length() > 0.08 and _attack_timer <= 0.0:
		var target_yaw := atan2(-move_dir.x, -move_dir.z)
		_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, clampf(delta * 12.0, 0.0, 1.0))

	if _combo_reset_timer > 0.0:
		_combo_reset_timer = maxf(0.0, _combo_reset_timer - delta)
		if _combo_reset_timer == 0.0:
			_combo_step = 0
	if _attack_cooldown > 0.0:
		_attack_cooldown = max(0.0, _attack_cooldown - delta)
	if _attack_timer > 0.0:
		_attack_timer = max(0.0, _attack_timer - delta)
		if not _attack_hit_applied and _attack_timer < 0.20:
			_attack_hit_applied = true
			_apply_melee_hit()

	_animate_rowan(delta, Vector2(velocity.x, velocity.z).length())
	_update_camera_transform(delta)
	_update_targeting()
	_update_sun_wave(delta)
	_update_star_wave(delta)

	var near_shrine := global_position.z < -26.0 or global_position.distance_to(Vector3(-25.0, 0.0, 6.0)) < 11.0 or global_position.distance_to(Vector3(14.5, 0.0, -24.5)) < 8.0
	if state.audio != null:
		state.audio.set_near_shrine(near_shrine)


func _poll_gamepad_camera(delta: float) -> void:
	for dev in Input.get_connected_joypads():
		var rx := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X)
		var ry := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
		if absf(rx) > STICK_DEADZONE:
			state.set_input_mode("gamepad")
			_cam_yaw -= (rx - signf(rx) * STICK_DEADZONE) * 2.5 * delta
		if absf(ry) > STICK_DEADZONE:
			state.set_input_mode("gamepad")
			_cam_pitch = clampf(_cam_pitch - (ry - signf(ry) * STICK_DEADZONE) * 1.8 * delta, -1.05, -0.08)


func _update_camera_transform(delta: float) -> void:
	if _cam_pivot == null:
		return
	_cam_pivot.rotation.y = _cam_yaw
	var in_dng: bool = state != null and bool(state.in_dungeon)
	_cam_pitch_node.rotation.x = clampf(_cam_pitch, -0.42, -0.06) if in_dng else _cam_pitch
	var shake_off := Vector3.ZERO
	if _cam_shake > 0.005:
		shake_off = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _cam_shake * 0.45
		_cam_shake = maxf(0.0, _cam_shake - delta * 1.8)
	var target_dist := minf(_cam_dist, 6.2) if in_dng else _cam_dist
	if absf(_cam_dist_curr - target_dist) > 2.2:
		_cam_dist_curr = target_dist
	else:
		_cam_dist_curr = lerpf(_cam_dist_curr, target_dist, clampf(delta * 12.0, 0.0, 1.0))
	_camera.position = Vector3(0.0, 0.0, _cam_dist_curr) + shake_off


func _animate_rowan(delta: float, horiz_speed: float) -> void:
	var t_anim := Time.get_ticks_msec() * 0.001
	if _dodge_timer > 0.0:
		var rprog := 1.0 - (_dodge_timer / 0.36)
		_body_pivot.rotation.x = -rprog * TAU
		_body_pivot.position.y = sin(rprog * PI) * 0.35
	else:
		# Athletic forward stride lean while moving, gentle idle breathing bob when standing!
		var target_lean := -clampf(horiz_speed / MOVE_SPEED, 0.0, 1.0) * 0.095 if (horiz_speed > 0.4 and is_on_floor()) else 0.0
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, target_lean, clampf(delta * 12.0, 0.0, 1.0))
		if horiz_speed > 0.35 and is_on_floor():
			_walk_phase += delta * horiz_speed * 1.65
			_step_accum += delta * horiz_speed
			if _step_accum >= 2.6:
				_step_accum = 0.0
				var on_stone := absf(global_position.x) < 12.0 and absf(global_position.z) < 18.0
				state.play_sfx("footstep_stone" if on_stone else "footstep_grass", 0.42, 0.10)
			var swing := sin(_walk_phase) * 0.55
			_left_leg.rotation.x = swing
			_right_leg.rotation.x = -swing
			_body_pivot.position.y = absf(cos(_walk_phase)) * 0.065
			_cape.rotation.x = 0.12 + horiz_speed * 0.042 + sin(_walk_phase * 2.0) * 0.05
			if _cape_lower:
				_cape_lower.rotation.x = 0.10 + horiz_speed * 0.035 + cos(_walk_phase * 2.0) * 0.08
		else:
			_left_leg.rotation.x = lerpf(_left_leg.rotation.x, 0.0, delta * 10.0)
			_right_leg.rotation.x = lerpf(_right_leg.rotation.x, 0.0, delta * 10.0)
			_body_pivot.position.y = lerpf(_body_pivot.position.y, sin(t_anim * 2.2) * 0.014, delta * 8.0)
			var breeze := sin(t_anim * 2.2) * 0.045
			_cape.rotation.x = lerpf(_cape.rotation.x, 0.06 + breeze, delta * 6.0)
			if _cape_lower:
				_cape_lower.rotation.x = lerpf(_cape_lower.rotation.x, 0.06 - breeze * 1.4, delta * 6.0)

	# Fade & sweep Crescent Sword Slash Arc VFX
	if _slash_arc_timer > 0.0 and _slash_arc_mesh and _slash_arc_mat:
		_slash_arc_timer = maxf(0.0, _slash_arc_timer - delta)
		var ap := _slash_arc_timer / 0.24
		_slash_arc_mat.set_shader_parameter("alpha_mult", ap)
		_slash_arc_mesh.rotate_y(delta * (10.5 if _combo_step != 2 else -10.5))
		if _slash_arc_timer <= 0.0:
			_slash_arc_mesh.visible = false

	# Shield Block: raise left arm FORWARD (+X rot) & tuck shield upright dead-center IN FRONT of chest (-Z)!
	if _is_blocking:
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, 1.35, clampf(delta * 18.0, 0.0, 1.0))
		_left_arm.rotation.y = lerpf(_left_arm.rotation.y, -0.64, clampf(delta * 18.0, 0.0, 1.0))
		_left_arm.rotation.z = lerpf(_left_arm.rotation.z, 0.14, clampf(delta * 18.0, 0.0, 1.0))
		if _shield_node != null:
			_shield_node.position = _shield_node.position.lerp(Vector3(-0.08, -0.44, -0.08), clampf(delta * 18.0, 0.0, 1.0))
			var guard_q: Quaternion = _left_arm.quaternion.inverse() * Quaternion.from_euler(Vector3(0.06, 0.10, 0.0))
			_shield_node.quaternion = _shield_node.quaternion.slerp(guard_q.normalized(), clampf(delta * 18.0, 0.0, 1.0))
	else:
		_left_arm.rotation.x = lerpf(_left_arm.rotation.x, -_left_leg.rotation.x * 0.45 + 0.14, clampf(delta * 12.0, 0.0, 1.0))
		_left_arm.rotation.y = lerpf(_left_arm.rotation.y, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		_left_arm.rotation.z = lerpf(_left_arm.rotation.z, 0.08, clampf(delta * 12.0, 0.0, 1.0))
		if _shield_node != null:
			_shield_node.position = _shield_node.position.lerp(Vector3(-0.12, -0.40, -0.04), clampf(delta * 14.0, 0.0, 1.0))
			var rest_q: Quaternion = Quaternion.from_euler(Vector3(0.0, PI * 0.5, 0.0))
			_shield_node.quaternion = _shield_node.quaternion.slerp(rest_q, clampf(delta * 14.0, 0.0, 1.0))

	# 3-hit distinct FORWARD melee combo animations (+X rotates downward arm FORWARD toward -Z)!
	if _attack_timer > 0.0:
		var dur := 0.36 if _combo_step == 3 else 0.30
		var prog := clampf(1.0 - (_attack_timer / dur), 0.0, 1.0)
		var ease_p := 1.0 - pow(1.0 - prog, 2.2)
		if _combo_step == 1:
			# Combo 1: Wide horizontal forehand slash IN FRONT (right -> dead-ahead -Z -> left)!
			_right_arm.rotation.x = lerpf(1.44, 1.24, ease_p)
			_right_arm.rotation.y = lerpf(-1.24, 0.96, ease_p)
			_right_arm.rotation.z = lerpf(-0.92, -1.20, ease_p)
			if _sword_pivot != null:
				_sword_pivot.rotation.x = lerpf(-1.12, -1.28, ease_p)
			_body_pivot.rotation.y = lerpf(-0.32, 0.34, ease_p)
		elif _combo_step == 2:
			# Combo 2: Snappy backhand return slash IN FRONT (left -> center -Z -> right)!
			_right_arm.rotation.x = lerpf(1.26, 1.48, ease_p)
			_right_arm.rotation.y = lerpf(1.18, -1.18, ease_p)
			_right_arm.rotation.z = lerpf(0.84, 1.12, ease_p)
			if _sword_pivot != null:
				_sword_pivot.rotation.x = -1.22
			_body_pivot.rotation.y = lerpf(0.34, -0.34, ease_p)
		else:
			# Combo 3: Dramatic overhead Starlight Cleave (high overhead +2.68 -> crushing forward slam +0.52)!
			if prog < 0.34:
				var w := prog / 0.34
				_right_arm.rotation.x = lerpf(1.20, 2.68, w)
				_right_arm.rotation.y = lerpf(0.0, -0.16, w)
				_right_arm.rotation.z = lerpf(0.0, -0.10, w)
				if _sword_pivot != null:
					_sword_pivot.rotation.x = lerpf(-0.55, -0.32, w)
				_body_pivot.rotation.y = lerpf(0.0, -0.18, w)
			else:
				var se := 1.0 - pow(1.0 - ((prog - 0.34) / 0.66), 2.5)
				_right_arm.rotation.x = lerpf(2.68, 0.52, se)
				_right_arm.rotation.y = lerpf(-0.16, 0.34, se)
				_right_arm.rotation.z = lerpf(-0.10, -0.22, se)
				if _sword_pivot != null:
					_sword_pivot.rotation.x = lerpf(-0.32, -1.16, se)
				_body_pivot.rotation.y = lerpf(-0.18, 0.30, se)
	else:
		var ready_rx := 0.52 if _is_blocking else (_left_leg.rotation.x * 0.45 + 0.24)
		var ready_ry := -0.24 if _is_blocking else 0.0
		_right_arm.rotation.x = lerpf(_right_arm.rotation.x, ready_rx, clampf(delta * 12.0, 0.0, 1.0))
		_right_arm.rotation.y = lerpf(_right_arm.rotation.y, ready_ry, clampf(delta * 12.0, 0.0, 1.0))
		_right_arm.rotation.z = lerpf(_right_arm.rotation.z, -0.08, clampf(delta * 12.0, 0.0, 1.0))
		if _sword_pivot != null:
			_sword_pivot.rotation.x = lerpf(_sword_pivot.rotation.x, -0.38, clampf(delta * 12.0, 0.0, 1.0))
		var target_torso_y := 0.22 if _is_blocking else 0.0
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, target_torso_y, clampf(delta * 12.0, 0.0, 1.0))

	if _parry_ring_mesh != null:
		var parry_win: float = float(state.call("get_parry_window_total")) if (state != null and state.has_method("get_parry_window_total")) else 0.40
		var show_parry := _is_blocking and _block_held_time <= parry_win
		_parry_ring_mesh.visible = show_parry
		if show_parry:
			var p_s := 1.0 + sin(t_anim * 22.0) * 0.08
			_parry_ring_mesh.scale = Vector3(p_s, p_s, p_s)

	if _shard_belt and _shard_belt.visible:
		_shard_belt.rotation.y += delta * 1.6
		_shard_light.light_energy = 0.36 + 0.10 * sin(Time.get_ticks_msec() * 0.005)

	# Subtle living idle breathing & natural eyelid blinking on Rowan's face!
	var t_now := Time.get_ticks_msec() * 0.001
	if _head_node:
		_head_node.rotation.y = sin(t_now * 0.85) * 0.045 if horiz_speed < 0.2 else lerpf(_head_node.rotation.y, 0.0, delta * 8.0)
	_blink_timer -= delta
	var blinking := _blink_timer <= 0.13
	if _blink_timer <= 0.0:
		_blink_timer = randf_range(3.0, 5.4)
	for lid_node in _eyelids:
		if is_instance_valid(lid_node):
			(lid_node as Node3D).scale.y = 1.45 if blinking else 0.05
			(lid_node as Node3D).position.y = 0.028 if blinking else 0.036


func _apply_melee_hit() -> void:
	var star_cleave: bool = state.weapon_tier >= 2 and _combo_step == 3
	var fin_mult: float = float(state.call("get_combo_finisher_mult"))
	var dmg: float = state.get_weapon_damage() * (fin_mult if star_cleave else (1.15 if _combo_step == 3 else 1.0))
	var hit_range := 5.2 if star_cleave else 3.45
	var forward := -_model_root.global_transform.basis.z
	var hit_any := false

	if star_cleave:
		_star_wave_time = 0.0
		_star_wave_mesh.visible = true
		_star_wave_mesh.scale = Vector3(0.4, 0.4, 0.4)
		state.play_sfx("sun_sight", 0.55, 0.12)
		_cam_shake = maxf(_cam_shake, 0.24)
		state.rumble(0.45, 0.72, 0.24)

	for node in get_tree().get_nodes_in_group("soe_enemies"):
		if not is_instance_valid(node) or not node.has_method("take_damage"):
			continue
		var offset: Vector3 = node.global_position - global_position
		offset.y = 0.0
		var d := offset.length()
		if d <= hit_range:
			var dir := offset.normalized() if d > 0.01 else forward
			if star_cleave or dir.dot(forward) > -0.15 or d < 1.55:
				node.take_damage(dmg, dir)
				hit_any = true

	# Smash nearby breakable crates & barrels!
	var smashed_any := false
	for brk in get_tree().get_nodes_in_group("soe_breakables"):
		if not is_instance_valid(brk) or not brk.has_method("smash"):
			continue
		var boff: Vector3 = (brk as Node3D).global_position - global_position
		boff.y = 0.0
		var bd := boff.length()
		if bd <= hit_range * 0.92:
			var bdir := boff.normalized() if bd > 0.01 else forward
			if star_cleave or bdir.dot(forward) > -0.1 or bd < 1.8:
				brk.call("smash")
				smashed_any = true

	if hit_any:
		state.play_sfx("sword_hit", 0.92)
		if _hit_spark_particles != null:
			_hit_spark_particles.restart()
			_hit_spark_particles.emitting = true
		_cam_shake = maxf(_cam_shake, 0.22 if _combo_step == 3 else 0.16)
		_hitstop_timer = 0.042 if _combo_step == 3 else 0.026
		state.rumble(0.32, 0.56, 0.14)
	elif smashed_any:
		_cam_shake = maxf(_cam_shake, 0.14)
		_hitstop_timer = 0.022
		state.rumble(0.24, 0.40, 0.12)


func receive_enemy_attack(damage: float, attacker_pos: Vector3, attacker: Node = null) -> void:
	# Invulnerable combat dodge-roll i-frames!
	if _dodge_timer > 0.06:
		return
	var blocked := _is_blocking
	if blocked:
		var to_atk := (attacker_pos - global_position).normalized()
		var fwd := -_model_root.global_transform.basis.z
		if to_atk.dot(fwd) < -0.2:
			blocked = false
	# PERFECT SUN-PARRY (exact single source of truth shared with HUD's live SUN-PARRY READY badge!)
	var parry_win: float = float(state.call("get_parry_window_total"))
	if blocked and _block_held_time <= parry_win:
		state.trigger_parry_success()
		if randf() < 0.78:
			state.play_bark_random(["rowan_parry_1", "rowan_parry_2"], 0.86, 1.0, 0.05)
		if _parry_particles:
			_parry_particles.restart()
			_parry_particles.emitting = true
		if attacker != null and is_instance_valid(attacker):
			if attacker.has_method("stagger"):
				attacker.call("stagger", 3.8)
			var counter_dmg: float = float(state.call("get_parry_counter_damage"))
			if counter_dmg > 0.0 and attacker.has_method("take_damage"):
				var cdir: Vector3 = ((attacker as Node3D).global_position - global_position).normalized()
				attacker.call("take_damage", counter_dmg, cdir)
		_hitstop_timer = 0.065
		return
	state.take_damage(damage, blocked)


func _face_position(world_pos: Vector3) -> void:
	var d := world_pos - global_position
	d.y = 0.0
	if d.length() > 0.05:
		_model_root.rotation.y = atan2(-d.x, -d.z)


func _raycast_under_mouse() -> Dictionary:
	if _camera == null:
		return {}
	var aim_pos := (get_viewport().get_visible_rect().size * 0.5) if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else get_viewport().get_mouse_position()
	var origin := _camera.project_ray_origin(aim_pos)
	var end := origin + _camera.project_ray_normal(aim_pos) * 52.0
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	query.collide_with_areas = true
	query.collide_with_bodies = true
	query.collision_mask = 2 | 4
	var res := get_world_3d().direct_space_state.intersect_ray(query)
	if res.is_empty():
		return {}
	var col = res.get("collider")
	if col != null:
		if col.has_meta("soe_enemy"):
			return {"enemy": col.get_meta("soe_enemy")}
		if col.has_meta("soe_breakable"):
			return {"breakable": col.get_meta("soe_breakable")}
		if col.has_meta("soe_interactable"):
			return {"interactable": col.get_meta("soe_interactable")}
		if col.is_in_group("soe_enemies"):
			return {"enemy": col}
	return {}


func _find_best_proximity_interactable(max_dist: float) -> Node3D:
	var fwd := -_model_root.global_transform.basis.z
	var best: Node3D = null
	var best_score := -999.0
	for node in get_tree().get_nodes_in_group("soe_interactables"):
		if not (node is Node3D) or not bool(node.get("is_active")) or not node.has_node("InteractArea"):
			continue
		var inter := node as Node3D
		var delta_v := inter.global_position - global_position
		delta_v.y = 0.0
		var dist := delta_v.length()
		if dist > minf(max_dist, float(inter.get("interact_range")) + 1.4):
			continue
		var facing := fwd.dot(delta_v.normalized()) if dist > 0.05 else 1.0
		var score := facing * 2.2 - dist * 0.55
		if score > best_score:
			best_score = score
			best = inter
	return best


func _find_nearest_enemy(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d := max_dist
	for node in get_tree().get_nodes_in_group("soe_enemies"):
		if not is_instance_valid(node) or not node.visible:
			continue
		var d := global_position.distance_to(node.global_position)
		if d < best_d:
			best_d = d
			best = node
	return best


func _update_targeting() -> void:
	var next_inter: Node3D = null
	var next_enemy: Node3D = null

	if state.input_mode == "kbm":
		var hit := _raycast_under_mouse()
		if hit.has("enemy") and is_instance_valid(hit["enemy"]):
			next_enemy = hit["enemy"]
		elif hit.has("breakable") and is_instance_valid(hit["breakable"]):
			next_enemy = hit["breakable"]
		elif hit.has("interactable") and is_instance_valid(hit["interactable"]):
			var inter: Node3D = hit["interactable"]
			if bool(inter.get("is_active")):
				next_inter = inter
		if next_inter == null and next_enemy == null:
			next_inter = _find_best_proximity_interactable(3.6)
	else:
		next_inter = _find_best_proximity_interactable(4.3)
		if next_inter == null:
			next_enemy = _find_nearest_enemy(4.6)

	if next_inter != _current_interactable:
		if is_instance_valid(_current_interactable):
			_current_interactable.call("set_targeted", false)
		_current_interactable = next_inter
		if is_instance_valid(_current_interactable):
			_current_interactable.call("set_targeted", true)

	_current_enemy = next_enemy

	if is_instance_valid(_current_enemy):
		var ename: String = String(_current_enemy.get("display_name"))
		var verb := "Smash" if _current_enemy.is_in_group("soe_breakables") else "Strike"
		current_target_pos = _current_enemy.global_position + Vector3(0.0, 2.0, 0.0)
		has_target_pos = true
		target_changed.emit(ename, "%s %s" % [verb, ename], true)
	elif is_instance_valid(_current_interactable):
		current_target_pos = _current_interactable.global_position + Vector3(0.0, 2.05, 0.0)
		has_target_pos = true
		target_changed.emit(
			String(_current_interactable.get("display_name")),
			String(_current_interactable.call("get_prompt_text", state.selected_item_id)),
			false
		)
	else:
		has_target_pos = false
		target_changed.emit("", "", false)


func _on_sun_sight_triggered(_origin: Vector3) -> void:
	_sun_wave_time = 0.0
	_sun_wave_mesh.visible = true
	_sun_wave_mesh.scale = Vector3.ONE * 0.5


func _update_sun_wave(delta: float) -> void:
	if _sun_wave_time < 0.0:
		return
	_sun_wave_time += delta
	var dur := 1.65
	if _sun_wave_time >= dur:
		_sun_wave_time = -1.0
		_sun_wave_mesh.visible = false
		return
	var t := _sun_wave_time / dur
	var rad := lerpf(0.6, 44.0, 1.0 - pow(1.0 - t, 2.2))
	_sun_wave_mesh.scale = Vector3(rad, rad * 0.45, rad)
	_sun_wave_mat.set_shader_parameter("opacity", (1.0 - t) * 0.72)


func _update_star_wave(delta: float) -> void:
	if _star_wave_time < 0.0:
		return
	_star_wave_time += delta
	var dur := 0.42
	if _star_wave_time >= dur:
		_star_wave_time = -1.0
		_star_wave_mesh.visible = false
		return
	var t := _star_wave_time / dur
	var rad := lerpf(0.6, 5.4, 1.0 - pow(1.0 - t, 2.0))
	_star_wave_mesh.scale = Vector3(rad, 0.35, rad)
	var m := _star_wave_mesh.material_override as StandardMaterial3D
	if m:
		m.albedo_color.a = (1.0 - t) * 0.82


func _on_player_died() -> void:
	_respawn_timer = 2.4
	_auto_walk_target = null
	_auto_walk_enemy = null


func _on_game_reset() -> void:
	global_position = _spawn_pos
	velocity = Vector3.ZERO
	_cam_yaw = 0.0
	_cam_pitch = -0.35
	_cam_dist = 8.2
	_auto_walk_target = null
	_auto_walk_enemy = null
	_sync_equipment()
