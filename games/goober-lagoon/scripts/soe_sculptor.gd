extends RefCounted
## Shard of Eternity: high-resolution 3D character face, blinking eyelids, sculpted clothing,
## weapons & expressive stone-carved villager sculptor.

const Tex := preload("res://scripts/soe_textures.gd")
const Shaders := preload("res://scripts/soe_shaders.gd")
const Assets := preload("res://scripts/soe_assets.gd")


static func _box(sz: Vector3, pos: Vector3, mat: Material, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


static func _sphere(rad: float, pos: Vector3, mat: Material, scale_v := Vector3.ONE, segs := 22, rings := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.position = pos
	mi.scale = scale_v
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


static func _cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


static func _flat_mat(col: Color, rough := 0.72, metal := 0.0, emit := Color.BLACK, emit_pow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_pow > 0.01:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_pow
	return m


## Build a smooth continuous anatomical 3D head mesh (32x20 vertices) facing -Z!
## Features natural cranium, cheekbone taper, strong jawline & chin, recessed eye sockets,
## sculpted brow ridge, and continuous nose bridge — UV-mapped cleanly to Tex.get_face_texture!
static func _build_sculpted_head_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 28
	var cols := 40
	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	verts.resize((rows + 1) * (cols + 1))
	uvs.resize((rows + 1) * (cols + 1))

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var phi := clampf(v * PI, 0.015, PI - 0.015)
		var ny := cos(phi)
		var sp := sin(phi)
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var theta := (u - 0.5) * TAU  # u = 0.5 -> theta = 0 -> front (-Z)!
			var nx := sin(theta) * sp
			var nz := -cos(theta) * sp
			var front := clampf(-nz, 0.0, 1.0)

			# Athletic heroic oval head proportions with sculpted cheekbone-to-jaw taper!
			var rx := 0.172
			var ry := 0.214
			var rz := 0.194

			# Clean cheekbone-to-chin taper on lower half of face (eliminates wide egg jaw!)
			if ny < -0.02:
				var low := clampf((-ny - 0.02) / 0.98, 0.0, 1.0)
				rx *= 1.0 - 0.34 * pow(low, 1.18)
				rz *= 1.0 - 0.14 * pow(low, 1.30)

			var px := nx * rx
			var py := ny * ry + 0.014
			var pz := nz * rz

			if front > 0.15:
				# Natural recessed eye sockets catching soft overhead shadow (ny ~ 0.11, |nx| ~ 0.36)
				var es_l := exp(-pow((nx + 0.36) / 0.18, 2.0) - pow((ny - 0.11) / 0.14, 2.0))
				var es_r := exp(-pow((nx - 0.36) / 0.18, 2.0) - pow((ny - 0.11) / 0.14, 2.0))
				pz += (es_l + es_r) * 0.020 * front

				# Subtle sculpted brow ridge & temple contour (ny ~ 0.27)
				var brow := exp(-pow(nx / 0.50, 2.0) - pow((ny - 0.27) / 0.10, 2.0))
				pz -= brow * 0.014 * front

				# Distinct cheekbones for natural 3D light falloff (ny ~ -0.10, |nx| ~ 0.52)
				var ch_l := exp(-pow((nx + 0.52) / 0.20, 2.0) - pow((ny + 0.10) / 0.16, 2.0))
				var ch_r := exp(-pow((nx - 0.52) / 0.20, 2.0) - pow((ny + 0.10) / 0.16, 2.0))
				pz -= (ch_l + ch_r) * 0.012 * front

				# Continuous sculpted nose bridge, glabella dip & defined nose tip!
				var glabella := exp(-pow(nx / 0.10, 2.0) - pow((ny - 0.16) / 0.07, 2.0))
				pz += glabella * 0.008 * front
				var n_bridge := exp(-pow(nx / 0.095, 2.0) - pow((ny + 0.04) / 0.21, 2.0))
				var n_tip := exp(-pow(nx / 0.095, 2.0) - pow((ny + 0.17) / 0.095, 2.0))
				pz -= (n_bridge * 0.022 + n_tip * 0.030) * front

				# Refined heroic chin & subtle jaw contour (ny ~ -0.68)
				var chin := exp(-pow(nx / 0.21, 2.0) - pow((ny + 0.68) / 0.18, 2.0))
				pz -= chin * 0.020 * front
				py -= chin * 0.010

				# Gentle mouth contour & philtrum plane
				var mouth := exp(-pow(nx / 0.19, 2.0) - pow((ny + 0.41) / 0.085, 2.0))
				pz -= mouth * 0.008 * front

			verts[r * (cols + 1) + c] = Vector3(px, py, pz)
			uvs[r * (cols + 1) + c] = Vector2(u, v)

	for r in range(rows):
		for c in range(cols):
			var i0 := r * (cols + 1) + c
			var i1 := i0 + 1
			var i2 := (r + 1) * (cols + 1) + c
			var i3 := i2 + 1
			# Outward clockwise winding for Godot 4
			st.set_uv(uvs[i0]); st.add_vertex(verts[i0])
			st.set_uv(uvs[i2]); st.add_vertex(verts[i2])
			st.set_uv(uvs[i1]); st.add_vertex(verts[i1])

			st.set_uv(uvs[i1]); st.add_vertex(verts[i1])
			st.set_uv(uvs[i2]); st.add_vertex(verts[i2])
			st.set_uv(uvs[i3]); st.add_vertex(verts[i3])

	st.generate_normals()
	return st.commit()


## Sculpt a natural, handcrafted stylized 3D face attached to a head node facing -Z!
## Uses our continuous anatomical head mesh + painterly 256x256 portrait face texture!
static func build_head_with_face(base_mat: Material, style: String, is_stone := false, is_ghost := false) -> Node3D:
	var head := Node3D.new()

	var stone_crevice := Tex.make_material("petrified_stone", Color(0.46, 0.50, 0.58), 0.90, 0.0, Vector3.ONE, false, 0.65)
	var stone_dark := Tex.make_material("petrified_stone", Color(0.26, 0.30, 0.37), 0.88, 0.0, Vector3.ONE, false, 0.5)
	var hair_col := Color(0.24, 0.15, 0.10) if style == "hero" else (Color(0.84, 0.86, 0.92) if style == "wizard_living" else Color(0.26, 0.18, 0.12))
	var hair_mat: Material = base_mat if is_ghost else (stone_crevice if is_stone else Tex.make_material("dark_wood", hair_col, 0.88, 0.0, Vector3(3.0, 3.0, 1.0), false, 0.35))
	var metal_mat := base_mat if is_ghost else (stone_crevice if is_stone else Tex.make_material("castle_stone", Color(0.58, 0.62, 0.70), 0.36, 0.82))

	var face_mat: Material = base_mat
	var neck_mat: Material = base_mat
	if not is_ghost:
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = Tex.get_face_texture(style, is_stone)
		fm.roughness = 0.88 if is_stone else 0.78
		fm.metallic = 0.0
		fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if is_stone:
			fm.normal_enabled = true
			fm.normal_texture = Tex.get_normal("petrified_stone")
			fm.normal_scale = 0.45
		face_mat = fm
		neck_mat = stone_crevice if is_stone else _flat_mat(Color(0.71, 0.54, 0.43), 0.86)

	# Smooth Tapered Neck & Sculpted Continuous Anatomical Head!
	head.add_child(_cyl(0.082, 0.098, 0.17, Vector3(0.0, -0.172, 0.015), neck_mat, 16))
	var head_mi := MeshInstance3D.new()
	head_mi.mesh = _build_sculpted_head_mesh()
	head_mi.material_override = face_mat
	head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	head.add_child(head_mi)

	# Subtle sculpted ears tucked naturally close to the temples
	head.add_child(_sphere(0.032, Vector3(-0.168, -0.008, 0.022), neck_mat, Vector3(0.36, 1.15, 0.72), 12, 8))
	head.add_child(_sphere(0.032, Vector3(0.168, -0.008, 0.022), neck_mat, Vector3(0.36, 1.15, 0.72), 12, 8))

	# Ultra-thin flush blink shutters matching matte skin tone (completely hidden unless blinking!)
	var lids: Array[Node3D] = []
	if not is_stone and not is_ghost:
		var lid_m := _flat_mat(Color(0.75, 0.58, 0.47), 0.85)
		for sx: float in [-1.0, 1.0]:
			var lid := _box(Vector3(0.056, 0.024, 0.010), Vector3(sx * 0.064, 0.034, -0.176), lid_m, Vector3(0.0, -sx * 18.0, 0.0))
			lid.scale.y = 0.05
			head.add_child(lid)
			lids.append(lid)
	head.set_meta("eyelids", lids)

	# Style-specific sculpted Blender Hair, Open-Front Hoods, Helmets & Crooked Wizard Hat!
	var stone_or_ghost: Material = base_mat if is_ghost else (stone_crevice if is_stone else null)
	match style:
		"hero":
			var hair_glb := Assets.instantiate("rowan_hair", stone_or_ghost)
			if hair_glb != null:
				head.add_child(hair_glb)
			else:
				head.add_child(_sphere(0.184, Vector3(0.0, 0.088, 0.022), hair_mat, Vector3(1.00, 0.78, 1.04), 24, 14))

		"guard":
			var helm_glb := Assets.instantiate("npc_kettle_helm", stone_or_ghost)
			if helm_glb != null:
				head.add_child(helm_glb)
			else:
				head.add_child(_sphere(0.228, Vector3(0.0, 0.102, 0.0), metal_mat, Vector3(1.04, 0.78, 1.06), 20, 12))
			head.add_child(_sphere(0.095, Vector3(0.0, -0.148, -0.132), hair_mat, Vector3(1.15, 0.75, 0.72), 14, 10))

		"baker":
			var cap_glb := Assets.instantiate("prop_baker_hat", stone_or_ghost)
			if cap_glb != null:
				head.add_child(cap_glb)
			else:
				var cap_mat := base_mat if (is_stone or is_ghost) else _flat_mat(Color(0.88, 0.84, 0.76), 0.90)
				head.add_child(_cyl(0.212, 0.205, 0.105, Vector3(0.0, 0.165, 0.0), cap_mat, 18))

		"blacksmith":
			var band_mat := base_mat if is_ghost else (stone_dark if is_stone else _flat_mat(Color(0.45, 0.22, 0.14), 0.88))
			head.add_child(_cyl(0.214, 0.214, 0.056, Vector3(0.0, 0.112, 0.0), band_mat, 18))
			var smith_hair := Assets.instantiate("rowan_hair", stone_or_ghost)
			if smith_hair != null:
				head.add_child(smith_hair)
			head.add_child(_sphere(0.135, Vector3(0.0, -0.155, -0.115), hair_mat, Vector3(1.12, 1.05, 0.85), 16, 10))
			head.add_child(_cyl(0.075, 0.042, 0.19, Vector3(0.0, -0.27, -0.135), hair_mat, 12))

		"ferryman":
			# True OPEN-FRONT Blender bog-cowl framing Ferryman Corvus's weathered face cleanly!
			var beard_mat := _flat_mat(Color(0.56, 0.58, 0.62), 0.88)
			var f_hood := Assets.instantiate("npc_hood_open", stone_or_ghost, {
				"PrimaryCloth": Color(0.14, 0.25, 0.26),
				"AccentGold": Color(0.36, 0.58, 0.54),
			})
			if f_hood != null:
				head.add_child(f_hood)
			head.add_child(_sphere(0.115, Vector3(0.0, -0.14, -0.115), beard_mat, Vector3(1.05, 0.92, 0.75), 14, 10))

		"forgemaster":
			# Master Forgemaster Borin: Blender bronze forge helm + brass goggles + braided fiery beard!
			var red_beard := _flat_mat(Color(0.68, 0.26, 0.10), 0.88)
			var b_helm := Assets.instantiate("npc_forgemaster_helm", stone_or_ghost)
			if b_helm != null:
				head.add_child(b_helm)
			head.add_child(_sphere(0.145, Vector3(0.0, -0.15, -0.12), red_beard, Vector3(1.18, 1.08, 0.88), 16, 10))
			head.add_child(_cyl(0.085, 0.045, 0.24, Vector3(0.0, -0.29, -0.14), red_beard, 12))

		"astronomer":
			# Astronomer Lyra: OPEN-FRONT Blender frost-blue hood + silver starlight circlet framing her face!
			var silver_m := _flat_mat(Color(0.84, 0.90, 0.98), 0.22, 0.85, Color(0.45, 0.82, 1.0), 0.45)
			var star_m := _flat_mat(Color(0.60, 0.96, 1.0), 0.10, 0.2, Color(0.46, 0.92, 1.0), 1.65)
			var l_hood := Assets.instantiate("npc_hood_open", stone_or_ghost, {
				"PrimaryCloth": Color(0.19, 0.34, 0.56),
				"AccentGold": Color(0.82, 0.90, 0.98),
			})
			if l_hood != null:
				head.add_child(l_hood)
			head.add_child(_cyl(0.188, 0.192, 0.026, Vector3(0.0, 0.115, -0.01), silver_m, 20))
			head.add_child(_sphere(0.030, Vector3(0.0, 0.122, -0.195), star_m, Vector3.ONE, 12, 8))

		"wizard", "wizard_living":
			# Flowing wizard beard + Blender crooked pointed star-trimmed wizard hat!
			head.add_child(_sphere(0.130, Vector3(0.0, -0.145, -0.125), hair_mat, Vector3(1.08, 1.05, 0.78), 16, 10))
			head.add_child(_cyl(0.095, 0.018, 0.34, Vector3(0.0, -0.34, -0.150), hair_mat, 14))
			head.add_child(_sphere(0.052, Vector3(-0.054, -0.076, -0.188), hair_mat, Vector3(1.45, 0.52, 0.65), 14, 10))
			head.add_child(_sphere(0.052, Vector3(0.054, -0.076, -0.188), hair_mat, Vector3(1.45, 0.52, 0.65), 14, 10))
			var wiz_hat := Assets.instantiate("npc_wizard_hat", stone_or_ghost)
			if wiz_hat != null:
				head.add_child(wiz_hat)

	return head


## Build a detailed articulated NPC / Statue figure with tapered limbs, sculpted robes & expressive face!
## pose: "pointing" (Garrick), "holding" (Bram), "smithing" (Torin), "casting" (Aldric)
static func build_npc_sculpture(base_mat: Material, pose: String, is_living_wizard := false, is_ghost := false) -> Node3D:
	var root := Node3D.new()
	var living_npc := is_living_wizard or pose in ["ferryman", "forgemaster", "astronomer"]
	var is_stone := not living_npc and not is_ghost
	var stone_crevice := Tex.make_material("petrified_stone", Color(0.52, 0.56, 0.64), 0.90)
	var accent_mat := base_mat if is_ghost else (stone_crevice if is_stone else _flat_mat(Color(0.95, 0.78, 0.30), 0.30, 0.80))
	var skin_mat := base_mat if (is_stone or is_ghost) else _flat_mat(Color(0.86, 0.72, 0.60), 0.70)

	# Octagonal Carved Stone Plinth (for statues)
	if is_stone:
		root.add_child(_cyl(0.49, 0.56, 0.14, Vector3(0, 0.07, 0), stone_crevice, 12))
		root.add_child(_cyl(0.45, 0.49, 0.05, Vector3(0, 0.16, 0), base_mat, 12))

	# Sculpted Blender Robed / Tunic NPC Body (with full stone/ghost override or custom tunic tint!)
	var use_robe := pose in ["casting", "ferryman", "astronomer"]
	var body_override: Material = base_mat if (is_stone or is_ghost) else null
	var body_tints: Dictionary = {}
	if body_override == null:
		body_tints["PrimaryCloth"] = base_mat
	var body_glb := Assets.instantiate("npc_robe_body" if use_robe else "npc_tunic_body", body_override, body_tints)
	if body_glb != null:
		body_glb.position.y = 0.14 if is_stone else 0.0
		root.add_child(body_glb)
	else:
		var torso := _cyl(0.275, 0.225, 0.68, Vector3(0, 1.20, 0), base_mat, 16)
		torso.scale = Vector3(1.06, 1.0, 0.72)
		root.add_child(torso)

	# High-Resolution Expressive Head with Face!
	var face_style := "hero" if pose == "villager" else ("guard" if pose == "pointing" else ("baker" if pose == "holding" else ("blacksmith" if pose == "smithing" else ("ferryman" if pose == "ferryman" else ("forgemaster" if pose == "forgemaster" else ("astronomer" if pose == "astronomer" else ("wizard_living" if is_living_wizard else "wizard")))))))
	var head := build_head_with_face(skin_mat if living_npc else base_mat, face_style, is_stone, is_ghost)
	head.position = Vector3(0, 1.76, 0)
	root.add_child(head)
	root.set_meta("head", head)

	# Sculpted Blender Medieval Sleeved Arms, Cuffs & Hands!
	var arm_override: Material = base_mat if (is_stone or is_ghost) else null
	var arm_tints: Dictionary = {} if arm_override != null else {"PrimaryCloth": base_mat, "Skin": skin_mat}
	var left_a := Node3D.new()
	left_a.position = Vector3(-0.35, 1.43, 0)
	var la_g := Assets.instantiate("npc_arm", arm_override, arm_tints)
	if la_g != null:
		left_a.add_child(la_g)
	else:
		left_a.add_child(_cyl(0.088, 0.072, 0.56, Vector3(0, -0.28, 0), base_mat, 12))
	root.add_child(left_a)

	var right_a := Node3D.new()
	right_a.position = Vector3(0.35, 1.43, 0)
	var ra_g := Assets.instantiate("npc_arm", arm_override, arm_tints)
	if ra_g != null:
		ra_g.scale.x = -1.0
		right_a.add_child(ra_g)
	else:
		right_a.add_child(_cyl(0.088, 0.072, 0.56, Vector3(0, -0.28, 0), base_mat, 12))
	root.add_child(right_a)

	match pose:
		"pointing":
			right_a.rotation_degrees = Vector3(84, -8, 0)
			left_a.rotation_degrees = Vector3(42, -16, 0)
			var halb := Assets.instantiate("prop_halberd", arm_override)
			if halb != null:
				halb.position = Vector3(-0.44, 0.14 if is_stone else 0.0, -0.34)
				root.add_child(halb)
			else:
				root.add_child(_cyl(0.036, 0.04, 2.48, Vector3(-0.44, 1.26, -0.32), accent_mat, 10))
			root.add_child(_box(Vector3(0.56, 0.95, 0.07), Vector3(0, 1.04, 0.20), accent_mat, Vector3(8, 0, 0)))

		"holding":
			left_a.rotation_degrees = Vector3(64, -18, 0)
			right_a.rotation_degrees = Vector3(64, 18, 0)
			root.add_child(_box(Vector3(0.46, 0.62, 0.06), Vector3(0, 0.80, -0.19), accent_mat))
			var loaf := Assets.instantiate("prop_bread_loaf", arm_override)
			if loaf != null:
				loaf.position = Vector3(0, 1.15, -0.44)
				root.add_child(loaf)
			else:
				root.add_child(_sphere(0.22, Vector3(0, 1.12, -0.44), base_mat, Vector3(1.18, 0.58, 0.78), 16, 10))

		"smithing":
			right_a.rotation_degrees = Vector3(128, 10, -14)
			left_a.rotation_degrees = Vector3(54, -14, 0)
			var hammer := Node3D.new()
			hammer.position = Vector3(0, -0.56, 0)
			var hm_g := Assets.instantiate("prop_forge_hammer", arm_override)
			if hm_g != null:
				hammer.add_child(hm_g)
			else:
				hammer.add_child(_box(Vector3(0.14, 0.14, 0.26), Vector3(0, 0, -0.48), accent_mat))
			right_a.add_child(hammer)
			root.add_child(_box(Vector3(0.48, 0.76, 0.06), Vector3(0, 0.86, -0.19), accent_mat))

		"ferryman":
			# Ferryman Corvus holding a glowing hanging marsh lantern aloft!
			right_a.rotation_degrees = Vector3(76, 10, 0)
			left_a.rotation_degrees = Vector3(28, -14, 0)
			var pole_m := Tex.make_material("bog_wood", Color(0.54, 0.44, 0.34), 0.9)
			root.add_child(_cyl(0.032, 0.038, 2.35, Vector3(0.42, 1.20, -0.45), pole_m, 10))
			var l_glow := _flat_mat(Color(1.0, 0.78, 0.32), 0.15, 0.0, Color(1.0, 0.66, 0.20), 2.1)
			root.add_child(_cyl(0.11, 0.09, 0.30, Vector3(0.42, 2.15, -0.70), l_glow, 8))
			var fl := OmniLight3D.new()
			fl.light_color = Color(1.0, 0.72, 0.30)
			fl.light_energy = 1.5
			fl.omni_range = 10.0
			fl.position = Vector3(0.42, 2.15, -0.70)
			root.add_child(fl)

		"forgemaster":
			# Borin with broad dwarven shoulders, heavy leather apron & Blender runesmith warhammer!
			root.scale = Vector3(1.12, 0.86, 1.12)
			right_a.rotation_degrees = Vector3(68, 12, 0)
			left_a.rotation_degrees = Vector3(36, -16, 0)
			var apron_m := Tex.make_material("dark_wood", Color(0.40, 0.24, 0.14), 0.88)
			root.add_child(_box(Vector3(0.52, 0.78, 0.07), Vector3(0, 0.84, -0.20), apron_m))
			var hammer := Node3D.new()
			hammer.position = Vector3(0, -0.56, 0)
			var bh_g := Assets.instantiate("prop_forge_hammer")
			if bh_g != null:
				bh_g.scale = Vector3.ONE * 1.18
				hammer.add_child(bh_g)
			else:
				hammer.add_child(_box(Vector3(0.18, 0.16, 0.30), Vector3(0, 0, -0.54), apron_m))
			right_a.add_child(hammer)

		"astronomer":
			# Lyra holding a sculpted silver-and-brass Celestial Astrolabe Staff!
			right_a.rotation_degrees = Vector3(72, 10, 0)
			left_a.rotation_degrees = Vector3(34, -18, 0)
			var astro := Assets.instantiate("prop_astrolabe_staff")
			if astro != null:
				astro.position = Vector3(0.42, 0.0, -0.45)
				root.add_child(astro)
			else:
				root.add_child(_cyl(0.030, 0.036, 2.35, Vector3(0.42, 1.18, -0.45), accent_mat, 10))
			var al := OmniLight3D.new()
			al.light_color = Color(0.55, 0.90, 1.0)
			al.light_energy = 1.25
			al.omni_range = 9.0
			al.position = Vector3(0.42, 2.35, -0.45)
			root.add_child(al)

		"casting":
			right_a.rotation_degrees = Vector3(70, 8, 0)
			left_a.rotation_degrees = Vector3(44, -18, 0)
			var wstaff := Assets.instantiate("prop_wizard_staff", arm_override)
			if wstaff != null:
				wstaff.position = Vector3(0.42, 0.14 if is_stone else 0.0, -0.46)
				root.add_child(wstaff)
			else:
				var staff_mat := base_mat if (is_stone or is_ghost) else Tex.make_material("bark", Color(0.48, 0.34, 0.22), 0.9)
				root.add_child(_cyl(0.038, 0.048, 2.30, Vector3(0.42, 1.18, -0.46), staff_mat, 12))

	return root


## Build a detailed expressive Petrified Village Cat (ears, face, whiskers, arched tail)!
static func build_cat_sculpture(mat: Material) -> Node3D:
	var cat := Node3D.new()
	var is_stone := (mat is StandardMaterial3D) and ((mat as StandardMaterial3D).albedo_texture != null)
	var cat_glb := Assets.instantiate("animal_cat", mat if is_stone else null, {} if is_stone else {"PrimaryCloth": mat})
	if cat_glb != null:
		cat_glb.position.y = -0.10
		cat.add_child(cat_glb)
		return cat
	cat.add_child(_sphere(0.15, Vector3(0, 0.0, 0), mat, Vector3(0.86, 0.76, 1.66), 18, 12))
	return cat


## Build a realistic sculpted Blender Medieval Stone & Wrought-Iron FIRE BEACON with GPU animated flames,
## stacked charred timber logs, glowing coal bed, rising ember sparks, curling smoke, and warm light!
static func build_fire_beacon(
	stone_mat: Material,
	iron_mat: Material,
	lit: bool = false,
	flame_scale: float = 1.0,
	fire_tint_mid: Color = Color(1.0, 0.46, 0.08),
	light_range: float = 16.0
) -> Node3D:
	var root := Node3D.new()

	var fb_glb := Assets.instantiate("fire_beacon", null, {"PrimaryStone": stone_mat, "WroughtIron": iron_mat})
	if fb_glb != null:
		root.add_child(fb_glb)
	else:
		root.add_child(_cyl(0.68, 0.82, 0.26, Vector3(0, 0.13, 0), stone_mat, 8))
		root.add_child(_cyl(0.46, 0.62, 0.72, Vector3(0, 0.62, 0), stone_mat, 8))
		root.add_child(_cyl(0.84, 0.48, 0.32, Vector3(0, 1.12, 0), stone_mat, 8))

	# Glowing molten coal bed beneath the logs (toggles emissive when lit!)
	var coal_mat := Tex.make_material("molten_magma", Color(0.24, 0.16, 0.14), 0.88).duplicate() as StandardMaterial3D
	coal_mat.emission_enabled = lit
	coal_mat.emission_texture = Tex.get_texture("molten_magma")
	coal_mat.emission = Color(1.0, 0.42, 0.08)
	coal_mat.emission_energy_multiplier = 2.6
	var coal_bed := _cyl(0.64, 0.56, 0.14, Vector3(0, 1.24, 0), coal_mat, 10)
	root.add_child(coal_bed)

	# Multi-layered GPU Animated Flame Tongues (6 crossed curved/angled planes for volumetric 3D fire!)
	var flame_root := Node3D.new()
	flame_root.position = Vector3(0, 1.28, 0)
	flame_root.visible = lit
	root.add_child(flame_root)

	var col_core := Color(1.0, 0.96, 0.74)
	var col_tip := Color(0.86, 0.14, 0.03)
	var fplanes := [
		[Vector2(1.18, 1.85), Vector3(0, 0.82, 0), 0.0, 0.0],
		[Vector2(1.18, 1.85), Vector3(0, 0.82, 0), 60.0, 1.7],
		[Vector2(1.18, 1.85), Vector3(0, 0.82, 0), 120.0, 3.4],
		[Vector2(0.82, 1.40), Vector3(0.14, 0.62, 0.08), 30.0, 4.9],
		[Vector2(0.82, 1.40), Vector3(-0.14, 0.62, -0.08), 95.0, 2.3],
		[Vector2(0.70, 1.20), Vector3(0.0, 0.52, 0.0), 150.0, 5.6],
	]
	for fp in fplanes:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = (fp[0] as Vector2) * flame_scale
		qm.subdivide_width = 3
		qm.subdivide_depth = 8
		mi.mesh = qm
		mi.position = (fp[1] as Vector3) * flame_scale
		mi.rotation_degrees.y = float(fp[2])
		mi.material_override = Shaders.make_fire_material(col_core, fire_tint_mid, col_tip, float(fp[3]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame_root.add_child(mi)

	# Live Rising Glowing Ember Sparks!
	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(0, 1.55, 0)
	sparks.emitting = lit
	sparks.amount = 22
	sparks.lifetime = 1.8
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.42
	sparks.direction = Vector3(0, 1, 0)
	sparks.spread = 28.0
	sparks.initial_velocity_min = 1.6
	sparks.initial_velocity_max = 3.4
	sparks.gravity = Vector3(0.18, 0.25, -0.10)
	var spm := SphereMesh.new()
	spm.radius = 0.036
	spm.height = 0.072
	var spmat := _flat_mat(Color(1.0, 0.80, 0.30), 0.1, 0.0, Color(1.0, 0.56, 0.12), 3.6)
	spmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.material = spmat
	sparks.mesh = spm
	root.add_child(sparks)

	# Soft Curling Dark-Gray Woodsmoke Puffs!
	var smoke := CPUParticles3D.new()
	smoke.position = Vector3(0, 2.35 * flame_scale, 0)
	smoke.emitting = lit
	smoke.amount = 14
	smoke.lifetime = 3.2
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.28
	smoke.direction = Vector3(0.12, 1.0, -0.06)
	smoke.spread = 18.0
	smoke.initial_velocity_min = 0.8
	smoke.initial_velocity_max = 1.6
	smoke.gravity = Vector3(0.10, 0.15, 0.0)
	var skm := SphereMesh.new()
	skm.radius = 0.22 * flame_scale
	skm.height = 0.44 * flame_scale
	var skmat := StandardMaterial3D.new()
	skmat.albedo_color = Color(0.24, 0.22, 0.24, 0.22)
	skmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	skmat.roughness = 1.0
	skm.material = skmat
	smoke.mesh = skm
	root.add_child(smoke)

	# Warm Dancing Firelight!
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.62, 0.22)
	lt.light_energy = (3.4 * flame_scale) if lit else 0.0
	lt.omni_range = light_range
	lt.position = Vector3(0, 2.15 * flame_scale, 0)
	root.add_child(lt)

	root.set_meta("flame_root", flame_root)
	root.set_meta("coal_mat", coal_mat)
	root.set_meta("sparks", sparks)
	root.set_meta("smoke", smoke)
	root.set_meta("light", lt)
	root.set_meta("base_energy", 3.4 * flame_scale)
	return root


static func set_fire_beacon_lit(beacon: Node3D, lit: bool) -> void:
	if beacon == null or not is_instance_valid(beacon):
		return
	var fr: Node3D = beacon.get_meta("flame_root", null)
	if fr != null:
		fr.visible = lit
	var cm: StandardMaterial3D = beacon.get_meta("coal_mat", null)
	if cm != null:
		cm.emission_enabled = lit
	var sp: CPUParticles3D = beacon.get_meta("sparks", null)
	if sp != null:
		sp.emitting = lit
	var sm: CPUParticles3D = beacon.get_meta("smoke", null)
	if sm != null:
		sm.emitting = lit
	var lt: OmniLight3D = beacon.get_meta("light", null)
	if lt != null:
		lt.light_energy = float(beacon.get_meta("base_energy", 3.4)) if lit else 0.0


# ============================================================================
# POST-VICTORY FESTIVAL OF THE RESTORED SUN: HAPPY ANIMALS, PARTY VILLAGERS & DECOR!
# ============================================================================

## Sculpt an adorable, colorful, happy Blender festival animal ("bunny", "fox", "puppy", "deer", "bear")!
static func build_happy_animal(kind: String) -> Node3D:
	var root := Node3D.new()
	var asset_key := "animal_" + (kind if kind in ["bunny", "fox", "deer", "bear", "puppy"] else "puppy")
	var anim_glb := Assets.instantiate(asset_key)
	if anim_glb != null:
		root.add_child(anim_glb)
		var tp := Node3D.new()
		root.add_child(tp)
		root.set_meta("tail_pivot", tp)
		return root
	var eye_m := _flat_mat(Color(0.06, 0.05, 0.08), 0.15, 0.0)
	var shine_m := _flat_mat(Color.WHITE, 0.1, 0.0, Color.WHITE, 2.2)
	var nose_m := _flat_mat(Color(0.16, 0.10, 0.12), 0.35)
	var pink_m := _flat_mat(Color(0.98, 0.64, 0.72), 0.72)
	var wreath_cols := [Color(1.0, 0.84, 0.24), Color(1.0, 0.36, 0.56), Color(0.32, 0.94, 0.76), Color(0.56, 0.74, 1.0)]

	var tail_pivot := Node3D.new()
	if kind == "bunny":
		var fur := _flat_mat(Color(0.96, 0.93, 0.88), 0.84)
		root.add_child(_sphere(0.34, Vector3(0, 0.34, 0.05), fur, Vector3(0.92, 0.88, 1.24), 16, 12))
		root.add_child(_sphere(0.24, Vector3(0, 0.58, -0.26), fur, Vector3(0.95, 0.92, 1.05), 14, 10))
		for sx: float in [-1.0, 1.0]:
			var ear := _cyl(0.055, 0.075, 0.42, Vector3(sx * 0.11, 0.92, -0.22), fur, 10)
			ear.rotation_degrees = Vector3(-12.0, 0.0, -sx * 16.0)
			root.add_child(ear)
			var ein := _cyl(0.032, 0.045, 0.32, Vector3(sx * 0.11, 0.90, -0.26), pink_m, 8)
			ein.rotation_degrees = Vector3(-12.0, 0.0, -sx * 16.0)
			root.add_child(ein)
			root.add_child(_sphere(0.042, Vector3(sx * 0.11, 0.62, -0.45), eye_m, Vector3.ONE, 10, 8))
			root.add_child(_sphere(0.016, Vector3(sx * 0.10, 0.64, -0.48), shine_m, Vector3.ONE, 8, 6))
			root.add_child(_sphere(0.11, Vector3(sx * 0.20, 0.12, 0.18), fur, Vector3(0.9, 0.7, 1.4), 10, 8))
			root.add_child(_sphere(0.09, Vector3(sx * 0.15, 0.12, -0.18), fur, Vector3(0.9, 0.7, 1.2), 10, 8))
		root.add_child(_sphere(0.036, Vector3(0, 0.56, -0.49), pink_m, Vector3(1.2, 0.8, 0.8), 10, 8))
		tail_pivot.position = Vector3(0, 0.34, 0.42)
		tail_pivot.add_child(_sphere(0.14, Vector3.ZERO, _flat_mat(Color.WHITE, 0.90), Vector3.ONE, 12, 8))
	elif kind == "fox":
		var fur := _flat_mat(Color(0.94, 0.44, 0.14), 0.78)
		var cream := _flat_mat(Color(0.98, 0.94, 0.86), 0.84)
		root.add_child(_sphere(0.32, Vector3(0, 0.48, 0.02), fur, Vector3(0.86, 0.80, 1.48), 16, 12))
		root.add_child(_sphere(0.24, Vector3(0, 0.44, -0.22), cream, Vector3(0.88, 0.82, 0.80), 12, 10))
		root.add_child(_sphere(0.24, Vector3(0, 0.74, -0.36), fur, Vector3(0.95, 0.88, 1.15), 14, 10))
		root.add_child(_cyl(0.04, 0.12, 0.22, Vector3(0, 0.70, -0.58), cream, 10))
		root.add_child(_sphere(0.042, Vector3(0, 0.71, -0.68), nose_m, Vector3.ONE, 10, 8))
		for sx: float in [-1.0, 1.0]:
			var ear := _cyl(0.015, 0.085, 0.24, Vector3(sx * 0.14, 0.98, -0.32), fur, 8)
			ear.rotation_degrees.z = -sx * 14.0
			root.add_child(ear)
			root.add_child(_sphere(0.038, Vector3(sx * 0.10, 0.78, -0.54), eye_m, Vector3.ONE, 10, 8))
			root.add_child(_sphere(0.014, Vector3(sx * 0.09, 0.80, -0.57), shine_m, Vector3.ONE, 8, 6))
			root.add_child(_cyl(0.065, 0.055, 0.36, Vector3(sx * 0.16, 0.18, -0.24), fur, 10))
			root.add_child(_cyl(0.065, 0.055, 0.36, Vector3(sx * 0.16, 0.18, 0.26), fur, 10))
		tail_pivot.position = Vector3(0, 0.50, 0.44)
		var bt := _sphere(0.20, Vector3(0, 0.08, 0.28), fur, Vector3(0.85, 0.85, 1.85), 14, 10)
		bt.rotation_degrees.x = 24.0
		tail_pivot.add_child(bt)
		tail_pivot.add_child(_sphere(0.14, Vector3(0, 0.20, 0.54), cream, Vector3(0.85, 0.85, 1.15), 10, 8))
	elif kind == "deer":
		# Majestic Gentle Golden Sun-Deer with blooming flower antlers!
		var fur := _flat_mat(Color(0.88, 0.64, 0.34), 0.76)
		var belly := _flat_mat(Color(0.98, 0.93, 0.80), 0.84)
		var ant := _flat_mat(Color(1.0, 0.86, 0.36), 0.25, 0.4, Color(1.0, 0.78, 0.24), 1.4)
		root.add_child(_sphere(0.50, Vector3(0, 0.95, 0.05), fur, Vector3(0.82, 0.84, 1.46), 16, 12))
		root.add_child(_sphere(0.38, Vector3(0, 0.86, 0.05), belly, Vector3(0.84, 0.62, 1.30), 12, 10))
		var nk := _cyl(0.16, 0.24, 0.72, Vector3(0, 1.42, -0.48), fur, 12)
		nk.rotation_degrees.x = 24.0
		root.add_child(nk)
		root.add_child(_sphere(0.26, Vector3(0, 1.78, -0.66), fur, Vector3(0.88, 0.86, 1.28), 14, 10))
		root.add_child(_sphere(0.05, Vector3(0, 1.74, -0.96), nose_m, Vector3.ONE, 10, 8))
		for sx: float in [-1.0, 1.0]:
			root.add_child(_sphere(0.045, Vector3(sx * 0.13, 1.84, -0.84), eye_m, Vector3.ONE, 10, 8))
			root.add_child(_sphere(0.016, Vector3(sx * 0.12, 1.86, -0.87), shine_m, Vector3.ONE, 8, 6))
			root.add_child(_cyl(0.075, 0.055, 0.78, Vector3(sx * 0.24, 0.39, -0.34), fur, 10))
			root.add_child(_cyl(0.075, 0.055, 0.78, Vector3(sx * 0.24, 0.39, 0.38), fur, 10))
			# Blooming golden flower-antlers!
			var a1 := _cyl(0.032, 0.048, 0.68, Vector3(sx * 0.20, 2.26, -0.62), ant, 8)
			a1.rotation_degrees = Vector3(-16.0, 0.0, -sx * 26.0)
			root.add_child(a1)
			var fl := _flat_mat(wreath_cols[0 if sx < 0 else 1], 0.3, 0.0, wreath_cols[0 if sx < 0 else 1], 1.5)
			root.add_child(_sphere(0.11, Vector3(sx * 0.36, 2.54, -0.68), fl, Vector3.ONE, 10, 8))
		tail_pivot.position = Vector3(0, 1.06, 0.72)
		tail_pivot.add_child(_sphere(0.15, Vector3(0, 0.05, 0.10), belly, Vector3(0.9, 1.1, 1.2), 10, 8))
	elif kind == "bear":
		# Friendly Jolly Honey Bear wearing a rainbow flower crown!
		var fur := _flat_mat(Color(0.56, 0.36, 0.20), 0.84)
		var snout := _flat_mat(Color(0.84, 0.68, 0.48), 0.84)
		root.add_child(_sphere(0.62, Vector3(0, 0.76, 0.0), fur, Vector3(1.05, 1.05, 1.26), 16, 12))
		root.add_child(_sphere(0.42, Vector3(0, 1.24, -0.44), fur, Vector3(1.0, 0.96, 1.0), 16, 12))
		root.add_child(_sphere(0.18, Vector3(0, 1.18, -0.78), snout, Vector3(1.0, 0.85, 1.0), 12, 10))
		root.add_child(_sphere(0.06, Vector3(0, 1.23, -0.94), nose_m, Vector3(1.2, 0.8, 0.9), 10, 8))
		for sx: float in [-1.0, 1.0]:
			root.add_child(_sphere(0.13, Vector3(sx * 0.30, 1.58, -0.36), fur, Vector3.ONE, 10, 8))
			root.add_child(_sphere(0.052, Vector3(sx * 0.16, 1.32, -0.78), eye_m, Vector3.ONE, 10, 8))
			root.add_child(_sphere(0.020, Vector3(sx * 0.15, 1.34, -0.82), shine_m, Vector3.ONE, 8, 6))
			root.add_child(_cyl(0.16, 0.14, 0.48, Vector3(sx * 0.36, 0.24, -0.30), fur, 10))
			root.add_child(_cyl(0.16, 0.14, 0.48, Vector3(sx * 0.36, 0.24, 0.34), fur, 10))
		tail_pivot.position = Vector3(0, 0.76, 0.72)
		tail_pivot.add_child(_sphere(0.14, Vector3.ZERO, fur, Vector3.ONE, 10, 8))
	else:
		# Playful Golden Village Puppy!
		var fur := _flat_mat(Color(0.86, 0.64, 0.36), 0.80)
		var ear_m := _flat_mat(Color(0.58, 0.38, 0.20), 0.84)
		root.add_child(_sphere(0.32, Vector3(0, 0.44, 0.04), fur, Vector3(0.88, 0.84, 1.38), 16, 12))
		root.add_child(_sphere(0.25, Vector3(0, 0.70, -0.30), fur, Vector3(0.96, 0.94, 1.05), 14, 10))
		root.add_child(_sphere(0.12, Vector3(0, 0.64, -0.50), fur, Vector3(1.0, 0.82, 1.05), 10, 8))
		root.add_child(_sphere(0.044, Vector3(0, 0.68, -0.60), nose_m, Vector3.ONE, 10, 8))
		root.add_child(_sphere(0.04, Vector3(0, 0.56, -0.56), pink_m, Vector3(0.8, 1.2, 0.5), 8, 6))  # Happy tongue!
		for sx: float in [-1.0, 1.0]:
			var ear := _sphere(0.11, Vector3(sx * 0.22, 0.68, -0.26), ear_m, Vector3(0.48, 1.45, 0.85), 10, 8)
			ear.rotation_degrees.z = sx * 18.0
			root.add_child(ear)
			root.add_child(_sphere(0.040, Vector3(sx * 0.11, 0.76, -0.50), eye_m, Vector3.ONE, 10, 8))
			root.add_child(_sphere(0.015, Vector3(sx * 0.10, 0.78, -0.53), shine_m, Vector3.ONE, 8, 6))
			root.add_child(_cyl(0.070, 0.060, 0.34, Vector3(sx * 0.16, 0.17, -0.22), fur, 10))
			root.add_child(_cyl(0.070, 0.060, 0.34, Vector3(sx * 0.16, 0.17, 0.26), fur, 10))
		tail_pivot.position = Vector3(0, 0.52, 0.42)
		var pt := _cyl(0.035, 0.060, 0.34, Vector3(0, 0.12, 0.10), fur, 8)
		pt.rotation_degrees.x = -34.0
		tail_pivot.add_child(pt)

	# Festive flower collar around every happy animal's neck!
	var collar_y := 1.44 if kind == "deer" else (1.02 if kind == "bear" else 0.56)
	var collar_z := -0.46 if kind == "deer" else (-0.34 if kind == "bear" else -0.22)
	var collar_r := 0.28 if kind in ["deer", "bear"] else 0.18
	for fi in range(6):
		var a := float(fi) * TAU / 6.0
		var fc: Color = wreath_cols[fi % wreath_cols.size()]
		var fm := _flat_mat(fc, 0.3, 0.0, fc, 1.35)
		root.add_child(_sphere(0.055, Vector3(cos(a) * collar_r, collar_y, collar_z + sin(a) * collar_r * 0.7), fm, Vector3.ONE, 8, 6))

	root.add_child(tail_pivot)
	root.set_meta("tail_pivot", tail_pivot)
	return root


## Build a festive sculpted Blender banquet feast table draped in crimson cloth & piled with loaves, pies, cider & candles!
static func build_feast_table() -> Node3D:
	var root := Node3D.new()
	var tbl_glb := Assets.instantiate("feast_table")
	if tbl_glb != null:
		root.add_child(tbl_glb)
		return root
	var wood := Tex.make_material("dark_wood", Color(0.58, 0.40, 0.26), 0.86)
	var cloth := _flat_mat(Color(0.76, 0.16, 0.22), 0.82)
	var gold := _flat_mat(Color(0.96, 0.78, 0.28), 0.26, 0.82, Color(0.95, 0.72, 0.20), 0.35)
	var bread := _flat_mat(Color(0.86, 0.62, 0.28), 0.76)
	var pie := _flat_mat(Color(0.68, 0.20, 0.42), 0.55)

	for lx in [-1.5, 1.5]:
		for lz in [-0.52, 0.52]:
			root.add_child(_box(Vector3(0.14, 0.82, 0.14), Vector3(lx, 0.41, lz), wood))
	root.add_child(_box(Vector3(3.4, 0.12, 1.28), Vector3(0, 0.84, 0), wood))
	root.add_child(_box(Vector3(3.52, 0.22, 1.36), Vector3(0, 0.82, 0), cloth))
	# Golden loaves, berry pie & goblets!
	root.add_child(_sphere(0.24, Vector3(-0.95, 1.00, 0.0), bread, Vector3(1.25, 0.68, 0.90), 12, 8))
	root.add_child(_cyl(0.32, 0.30, 0.12, Vector3(0.0, 0.98, 0.05), bread, 14))
	root.add_child(_cyl(0.26, 0.26, 0.06, Vector3(0.0, 1.04, 0.05), pie, 14))
	root.add_child(_sphere(0.22, Vector3(0.95, 0.99, -0.05), bread, Vector3(1.15, 0.68, 0.88), 12, 8))
	for gx in [-1.35, -0.48, 0.48, 1.35]:
		root.add_child(_cyl(0.065, 0.050, 0.22, Vector3(gx, 1.02, -0.28 if gx < 0 else 0.28), gold, 10))
	# Warm glowing festival candles on table
	var flame_m := _flat_mat(Color(1.0, 0.92, 0.48), 0.1, 0.0, Color(1.0, 0.74, 0.22), 3.2)
	flame_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for cx in [-0.55, 0.55]:
		root.add_child(_cyl(0.04, 0.045, 0.24, Vector3(cx, 1.04, 0.0), _flat_mat(Color(0.98, 0.94, 0.84), 0.7), 8))
		root.add_child(_sphere(0.055, Vector3(cx, 1.20, 0.0), flame_m, Vector3(0.8, 1.5, 0.8), 8, 6))
	return root


## Build colorful festival bunting garlands, rising sky-lanterns, confetti & celebratory fireworks!
static func build_party_decorations(center_pos: Vector3, radius: float = 16.0, poles: int = 8) -> Node3D:
	var root := Node3D.new()
	root.position = center_pos
	var wood := Tex.make_material("dark_wood", Color(0.56, 0.40, 0.26), 0.86)
	var gold := _flat_mat(Color(1.0, 0.84, 0.30), 0.25, 0.8, Color(1.0, 0.78, 0.24), 1.4)
	var flag_cols := [
		Color(0.98, 0.26, 0.32),
		Color(1.0, 0.84, 0.22),
		Color(0.24, 0.88, 0.62),
		Color(0.32, 0.70, 1.0),
		Color(0.86, 0.44, 1.0),
	]
	var pole_count: int = maxi(8, poles)
	if pole_count % 4 != 0:
		pole_count = ((pole_count + 3) / 4) * 4
	var pole_tops: Array[Vector3] = []
	for i in range(pole_count):
		# Multiple-of-4 poles + half-step angle guarantees symmetric framing with zero pole on N/S/E/W roads!
		var a := (float(i) + 0.5) * TAU / float(pole_count)
		var px := cos(a) * radius
		var pz := sin(a) * radius
		root.add_child(_cyl(0.09, 0.13, 5.2, Vector3(px, 2.6, pz), wood, 8))
		root.add_child(_sphere(0.24, Vector3(px, 5.35, pz), gold, Vector3.ONE, 10, 8))
		# Warm glowing festive paper lantern hanging from each pole!
		var lc: Color = flag_cols[i % flag_cols.size()]
		var lmat := _flat_mat(lc.lightened(0.25), 0.2, 0.0, lc, 2.8)
		lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		root.add_child(_sphere(0.32, Vector3(px * 0.94, 4.55, pz * 0.94), lmat, Vector3(0.95, 1.25, 0.95), 12, 8))
		pole_tops.append(Vector3(px, 4.95, pz))

	# Colorful pennant bunting strings connecting neighboring festival poles!
	for i in range(pole_count):
		var p0 := pole_tops[i]
		var p1 := pole_tops[(i + 1) % pole_count]
		var segs := 7
		for s in range(1, segs):
			var f := float(s) / float(segs)
			var pos := p0.lerp(p1, f)
			pos.y -= sin(f * PI) * 0.85
			var fc: Color = flag_cols[(i + s) % flag_cols.size()]
			var fm := _flat_mat(fc, 0.45, 0.0, fc, 0.75)
			var tri := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.55, 0.68, 0.06)
			tri.mesh = pm
			tri.position = pos + Vector3(0, -0.32, 0)
			var dir := (p1 - p0).normalized()
			tri.rotation.y = atan2(dir.x, dir.z) + PI * 0.5
			tri.rotation.z = PI
			tri.material_override = fm
			root.add_child(tri)

	# Continuous drifting festive confetti & golden sparkles!
	var conf := CPUParticles3D.new()
	conf.position = Vector3(0, 9.5, 0)
	conf.amount = 110
	conf.lifetime = 5.5
	conf.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	conf.emission_box_extents = Vector3(radius * 1.15, 1.5, radius * 1.15)
	conf.direction = Vector3(0.15, -1.0, 0.1)
	conf.spread = 32.0
	conf.initial_velocity_min = 0.8
	conf.initial_velocity_max = 1.9
	conf.gravity = Vector3(0.0, -0.35, 0.0)
	var cm := BoxMesh.new()
	cm.size = Vector3(0.14, 0.14, 0.03)
	var cmat := _flat_mat(Color(1.0, 0.88, 0.36), 0.15, 0.0, Color(1.0, 0.76, 0.30), 2.8)
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.material = cmat
	conf.mesh = cm
	root.add_child(conf)

	# Rising glowing golden/coral floating Sky-Lanterns!
	var sky_l := CPUParticles3D.new()
	sky_l.position = Vector3(0, 1.5, 0)
	sky_l.amount = 28
	sky_l.lifetime = 12.0
	sky_l.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sky_l.emission_ring_radius = radius * 1.1
	sky_l.emission_ring_height = 1.0
	sky_l.direction = Vector3(0.08, 1.0, -0.05)
	sky_l.spread = 16.0
	sky_l.initial_velocity_min = 0.85
	sky_l.initial_velocity_max = 1.65
	sky_l.gravity = Vector3(0.0, 0.08, 0.0)
	var slm := SphereMesh.new()
	slm.radius = 0.24
	slm.height = 0.56
	var slmat := _flat_mat(Color(1.0, 0.82, 0.42), 0.15, 0.0, Color(1.0, 0.60, 0.18), 3.4)
	slmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slm.material = slmat
	sky_l.mesh = slm
	root.add_child(sky_l)

	# Sparkling sky Fireworks Burst Fountain!
	var fw := CPUParticles3D.new()
	fw.position = Vector3(0, 11.5, 0)
	fw.amount = 42
	fw.lifetime = 2.6
	fw.explosiveness = 0.82
	fw.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fw.emission_box_extents = Vector3(radius * 0.75, 2.0, radius * 0.75)
	fw.direction = Vector3(0, 1, 0)
	fw.spread = 180.0
	fw.initial_velocity_min = 3.2
	fw.initial_velocity_max = 7.4
	fw.gravity = Vector3(0, -2.6, 0)
	var fwm := SphereMesh.new()
	fwm.radius = 0.12
	fwm.height = 0.24
	var fwmat := _flat_mat(Color(0.55, 0.96, 1.0), 0.1, 0.0, Color(1.0, 0.58, 0.92), 4.0)
	fwmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fwm.material = fwmat
	fw.mesh = fwm
	root.add_child(fw)

	# Warm golden party glow illuminating the celebration!
	var gl := OmniLight3D.new()
	gl.light_color = Color(1.0, 0.86, 0.52)
	gl.light_energy = 2.4
	gl.omni_range = radius * 1.9
	gl.position = Vector3(0, 6.2, 0)
	root.add_child(gl)

	return root


## Build a cheerful living celebrating villager in bright festive garb!
static func build_party_villager(tunic_col: Color, role: String = "villager") -> Node3D:
	var tunic_mat := Tex.make_material("cloth_weave", tunic_col, 0.84)
	var use_pose := role if role in ["ferryman", "forgemaster", "astronomer", "casting"] else "villager"
	var root := build_npc_sculpture(tunic_mat, use_pose, true, false)
	return root


## Build Lumina, Rowan's sculpted Blender Sun-Sprite Fairy Companion (shared across all 5 realms!)
static func build_lumina_fairy() -> Node3D:
	var root := Node3D.new()
	var body := Assets.instantiate("lumina_body", null, {}, false)
	if body != null:
		root.add_child(body)
	else:
		var cm := _flat_mat(Color(0.84, 0.96, 1.0), 0.1, 0.0, Color(0.48, 0.86, 1.0), 1.6)
		root.add_child(_sphere(0.08, Vector3.ZERO, cm, Vector3.ONE, 12, 8))

	var wl := Node3D.new()
	wl.position = Vector3(-0.04, 0.02, 0.02)
	var wg_l := Assets.instantiate("lumina_wing", null, {}, false)
	if wg_l != null:
		wg_l.scale.x = -1.0
		wl.add_child(wg_l)
	root.add_child(wl)

	var wr := Node3D.new()
	wr.position = Vector3(0.04, 0.02, 0.02)
	var wg_r := Assets.instantiate("lumina_wing", null, {}, false)
	if wg_r != null:
		wr.add_child(wg_r)
	root.add_child(wr)

	var wlight := OmniLight3D.new()
	wlight.light_color = Color(1.0, 0.90, 0.62)
	wlight.light_energy = 0.58
	wlight.omni_range = 4.2
	root.add_child(wlight)

	var trail := CPUParticles3D.new()
	trail.amount = 10
	trail.lifetime = 0.50
	trail.gravity = Vector3(0, 0.14, 0)
	var tsp := SphereMesh.new()
	tsp.radius = 0.017
	tsp.height = 0.034
	var tmat := _flat_mat(Color(1.0, 0.92, 0.62), 0.1, 0.0, Color(1.0, 0.80, 0.34), 1.45)
	tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tsp.material = tmat
	trail.mesh = tsp
	root.add_child(trail)

	root.set_meta("wing_l", wl)
	root.set_meta("wing_r", wr)
	return root
