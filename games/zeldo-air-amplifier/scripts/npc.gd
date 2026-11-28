extends Node3D
## A talkable character. Set npc_name, look (Toon.person dict) and on_talk
## before adding to the tree.

const Toon = preload("res://scripts/toon.gd")

var npc_name := ""
var look := {}
var on_talk: Callable
var prompt := "Talk"
var interact_radius := 3.2
var important := false
var face_player := true
var model: Node3D
var body: Node3D
var tag: Label3D
var bang: Label3D
var t := 0.0
var spin_body := false


func _ready() -> void:
	add_to_group("interactable")
	t = randf() * 10.0
	model = preload("res://scripts/char_models.gd").npc_model(npc_name, look)   # model agent
	add_child(model)
	body = model.get_node("Body")
	var s: float = look.get("scale", 1.0)
	var hat_y := 0.35 if str(look.get("hat", "none")) != "none" else 0.0
	tag = Toon.sign_label(self, npc_name, Vector3(0, (2.55 + hat_y) * s, 0), 44)
	bang = Toon.sign_label(self, "!", Vector3(0, 3.0 * s, 0), 110, Color("ffd23f"))
	var sb := StaticBody3D.new()
	sb.collision_layer = 8
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.45 * s
	sh.height = 1.9 * s
	cs.shape = sh
	cs.position.y = 0.95 * s
	sb.add_child(cs)
	add_child(sb)


func _process(delta: float) -> void:
	t += delta
	body.position.y = absf(sin(t * 2.2)) * 0.03
	bang.visible = important
	bang.position.y = 3.0 * model.scale.y + sin(t * 4.0) * 0.08
	var p = Game.player
	if p == null:
		return
	var d: float = global_position.distance_to(p.global_position)
	# name tags only up close, fading in, and never over dialog / cutscenes
	var busy: bool = Game.hud != null and (Game.hud.dialog_active or Game.hud.title_open or not Game.can_act())
	tag.visible = d < 8.0 and not busy
	tag.modulate.a = clampf((8.0 - d) / 2.5, 0.0, 1.0)
	tag.outline_modulate.a = tag.modulate.a
	bang.visible = important and not (Game.hud != null and Game.hud.dialog_active)
	if face_player and d < 6.0:
		var to: Vector3 = p.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z) - rotation.y, 1.0 - exp(-6.0 * delta))


func get_prompt() -> String:
	return prompt + ": " + npc_name


func interact() -> void:
	if on_talk.is_valid():
		Sfx.npc_greet(npc_name)
		on_talk.call()
