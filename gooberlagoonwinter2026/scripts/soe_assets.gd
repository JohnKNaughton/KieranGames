extends RefCounted
## Shard of Eternity: Fast, zero-leak runtime Blender .glb asset loader & material customizer.
## Loads handcrafted Blender 5.3 .glb meshes via Godot's built-in GLTFDocument (works without .import files!),
## caches pure GPU Mesh resources (zero orphan Nodes), and supports instant per-slot PBR tinting & overrides!

const ASSET_DIR := "res://assets/soe/"

static var _mesh_cache: Dictionary = {}  # name -> Array[Dictionary{mesh, xform}]
static var _tint_mat_cache: Dictionary = {}


static func has_asset(asset_name: String) -> bool:
	if _mesh_cache.has(asset_name):
		return not (_mesh_cache[asset_name] as Array).is_empty()
	var path := ASSET_DIR + asset_name + ".glb"
	return FileAccess.file_exists(path) or ResourceLoader.exists(path)


static func _collect_meshes(node: Node, parent_xf: Transform3D, out: Array) -> void:
	var cur_xf := parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append({"mesh": mi.mesh, "xform": cur_xf})
	for ch in node.get_children():
		_collect_meshes(ch, cur_xf, out)


static func _load_entries(asset_name: String) -> Array:
	if _mesh_cache.has(asset_name):
		return _mesh_cache[asset_name] as Array
	var out: Array = []
	var path := ASSET_DIR + asset_name + ".glb"
	if FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		if not bytes.is_empty():
			var doc := GLTFDocument.new()
			var gstate := GLTFState.new()
			var err := doc.append_from_buffer(bytes, "", gstate)
			if err == OK:
				var scene_root := doc.generate_scene(gstate)
				if scene_root != null:
					_collect_meshes(scene_root, Transform3D.IDENTITY, out)
					scene_root.free()
			else:
				push_warning("SoeAssets: failed to parse %s (err=%d)" % [path, err])
	if out.is_empty() and ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			var inst := ps.instantiate()
			if inst != null:
				_collect_meshes(inst, Transform3D.IDENTITY, out)
				inst.free()
	_mesh_cache[asset_name] = out
	return out


static func _get_tinted_material(base_mat: Material, spec: Variant) -> Material:
	if base_mat == null:
		return null
	var key := "%d|%s" % [base_mat.get_instance_id(), str(spec)]
	if _tint_mat_cache.has(key):
		return _tint_mat_cache[key] as Material
	var dup := base_mat.duplicate() as BaseMaterial3D
	if dup == null:
		return base_mat
	if spec is Color:
		dup.albedo_color = spec as Color
	elif spec is Dictionary:
		var d := spec as Dictionary
		if d.has("albedo"):
			dup.albedo_color = d["albedo"] as Color
		if d.has("roughness"):
			dup.roughness = float(d["roughness"])
		if d.has("metallic"):
			dup.metallic = float(d["metallic"])
		if d.has("emit"):
			dup.emission_enabled = true
			dup.emission = d["emit"] as Color
			dup.emission_energy_multiplier = float(d.get("emit_pow", 1.2))
		elif d.has("emit_off") and bool(d["emit_off"]):
			dup.emission_enabled = false
			dup.emission_energy_multiplier = 0.0
	_tint_mat_cache[key] = dup
	return dup


## Instantiate a cached Blender .glb as a lightweight Node3D sharing GPU Mesh buffers!
## - override_mat: optional single Material overriding all surfaces (stone statue, ghost echo, etc.)
## - slot_tints: optional Dictionary mapping Blender material name (e.g. "PrimaryCloth", "WindowGlow")
##   -> Color, Material, or Dictionary{"albedo", "emit", "emit_pow", "emit_off", "roughness", "metallic"}!
static func instantiate(
	asset_name: String,
	override_mat: Material = null,
	slot_tints: Dictionary = {},
	cast_shadow: bool = true
) -> Node3D:
	var entries := _load_entries(asset_name)
	if entries.is_empty():
		return null
	var root := Node3D.new()
	root.name = asset_name
	for entry_raw in entries:
		var entry := entry_raw as Dictionary
		var mesh := entry["mesh"] as Mesh
		var xf := entry["xform"] as Transform3D
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.transform = xf
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if override_mat != null:
			mi.material_override = override_mat
		elif not slot_tints.is_empty():
			var scount := mesh.get_surface_count()
			for si in range(scount):
				var smat := mesh.surface_get_material(si)
				if smat == null:
					continue
				var mname := smat.resource_name
				if slot_tints.has(mname):
					var spec: Variant = slot_tints[mname]
					if spec is Material:
						mi.set_surface_override_material(si, spec as Material)
					else:
						mi.set_surface_override_material(si, _get_tinted_material(smat, spec))
		root.add_child(mi)
	return root


static func collect_mesh_instances(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out.append(node as MeshInstance3D)
	for ch in node.get_children():
		collect_mesh_instances(ch, out)
