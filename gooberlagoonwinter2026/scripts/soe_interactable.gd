extends Node3D
## Shard of Eternity: reusable click-hover & PlayStation proximity-targetable world object.

var display_name: String = "Mysterious Object"
var action_verb: String = "Examine"
var interact_range: float = 3.6
var is_active: bool = true

var examine_text: String = ""
var examine_speaker: String = "Narrator"
var lore_key: String = ""

var state: Node = null
var _target_ring: MeshInstance3D
var _target_ring_mat: StandardMaterial3D
var _is_targeted: bool = false
var _sun_sight_alpha: float = 0.0
var _sun_sight_nodes: Array[Node3D] = []
var _sun_sight_mats: Array[StandardMaterial3D] = []
var _interact_callback: Callable
var _prompt_callback: Callable


func _ready() -> void:
	add_to_group("soe_interactables")
	if state == null:
		state = get_tree().get_first_node_in_group("soe_state")
	_build_target_ring()
	if state != null:
		state.sun_sight_triggered.connect(_on_sun_sight_triggered)


func _build_target_ring() -> void:
	_target_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.65
	torus.outer_radius = 0.78
	torus.rings = 18
	torus.ring_segments = 8
	_target_ring.mesh = torus
	_target_ring.position = Vector3(0.0, 0.08, 0.0)
	_target_ring_mat = StandardMaterial3D.new()
	_target_ring_mat.albedo_color = Color(0.98, 0.80, 0.34, 0.82)
	_target_ring_mat.emission_enabled = true
	_target_ring_mat.emission = Color(1.0, 0.78, 0.28)
	_target_ring_mat.emission_energy_multiplier = 1.6
	_target_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_ring.material_override = _target_ring_mat
	_target_ring.visible = false
	add_child(_target_ring)


func setup_collider(size: Vector3, offset: Vector3 = Vector3(0.0, 0.9, 0.0)) -> Area3D:
	var area := Area3D.new()
	area.name = "InteractArea"
	area.collision_layer = 2
	area.collision_mask = 0
	area.set_meta("soe_interactable", self)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	area.add_child(shape)
	add_child(area)
	return area


func register_sun_sight_node(node: Node3D, mat: StandardMaterial3D = null) -> void:
	node.visible = false
	_sun_sight_nodes.append(node)
	if mat != null:
		_sun_sight_mats.append(mat)


func set_targeted(targeted: bool) -> void:
	_is_targeted = targeted and is_active
	if _target_ring:
		_target_ring.visible = _is_targeted


func set_callbacks(on_interact_cb: Callable, on_prompt_cb: Callable = Callable()) -> void:
	_interact_callback = on_interact_cb
	_prompt_callback = on_prompt_cb


func get_prompt_text(selected_item_id: String) -> String:
	if not is_active:
		return ""
	if _prompt_callback.is_valid():
		var custom := String(_prompt_callback.call(selected_item_id))
		if custom != "":
			return custom
	if selected_item_id != "" and state != null:
		var item_name := String(state.get_item_def(selected_item_id).get("name", selected_item_id))
		return "Use %s on %s" % [item_name, display_name]
	return "%s %s" % [action_verb, display_name]


func interact(player: Node3D, selected_item_id: String) -> void:
	if not is_active or state == null:
		return
	if lore_key != "":
		state.record_lore(lore_key)
	if _interact_callback.is_valid():
		_interact_callback.call(self, player, selected_item_id)
		return
	if selected_item_id != "":
		var item_name := String(state.get_item_def(selected_item_id).get("name", "that"))
		state.narrate("Using %s on %s yields nothing." % [item_name, display_name], "Narrator", 4.0)
	elif examine_text != "":
		state.narrate(examine_text, examine_speaker, 6.5)


func _on_sun_sight_triggered(_origin: Vector3) -> void:
	if not is_active:
		return
	if _sun_sight_nodes.size() > 0:
		_sun_sight_alpha = 1.0
		for n in _sun_sight_nodes:
			if is_instance_valid(n):
				n.visible = true


func _process(delta: float) -> void:
	if _is_targeted and _target_ring:
		_target_ring.rotate_y(delta * 1.4)
		var pulse := 0.94 + 0.08 * sin(Time.get_ticks_msec() * 0.006)
		_target_ring.scale = Vector3(pulse, 1.0, pulse)

	if _sun_sight_alpha > 0.0 and state != null:
		var target := 1.0 if state.sun_sight_timer > 1.2 else clampf(state.sun_sight_timer / 1.2, 0.0, 1.0)
		_sun_sight_alpha = lerpf(_sun_sight_alpha, target, clampf(delta * 4.5, 0.0, 1.0))
		for mat in _sun_sight_mats:
			if is_instance_valid(mat):
				var c := mat.albedo_color
				c.a = _sun_sight_alpha * 0.58
				mat.albedo_color = c
				mat.emission_energy_multiplier = 0.8 + _sun_sight_alpha * 1.6
		if _sun_sight_alpha < 0.03 and state.sun_sight_timer <= 0.0:
			_sun_sight_alpha = 0.0
			for n in _sun_sight_nodes:
				if is_instance_valid(n):
					n.visible = false
