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
var sleepy := false        # living_world.gd: dozes at night (zz), wakes up when talked to
var zz: Label3D
var awake_t := 0.0


func _ready() -> void:
	add_to_group("interactable")
	t = randf() * 10.0
	model = preload("res://scripts/char_models.gd").npc_model(npc_name, look)   # model agent
	add_child(model)
	body = model.get_node("Body")
	var s: float = look.get("scale", 1.0)
	var hat_y := 0.35 if str(look.get("hat", "none")) != "none" else 0.0
	tag = Toon.sign_label(self, npc_name, Vector3(0, (2.55 + hat_y) * s, 0), 44)
	bang = Toon.sign_label(self, "!", Vector3(0, 3.0 * s, 0), 170, Color("ffd23f"))   # UX agent: bigger, clearer (was 110)
	# UX agent: activity hosts (activities.gd) wear a little ★ until their game is won
	var acts = load("res://scripts/activities.gd")
	if acts.is_host(npc_name):
		var nm := npc_name
		acts.add_marker(self, (3.4 + hat_y) * s, func() -> bool: return not important and acts.host_pending(nm))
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
	bang.position.y = 3.35 * model.scale.y + sin(t * 4.0) * 0.08   # UX agent: clears the name tag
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
	var asleep := false
	if sleepy:
		asleep = _sleep_tick(delta, d, busy)
	if face_player and d < 6.0 and not asleep:
		var to: Vector3 = p.global_position - global_position
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z) - rotation.y, 1.0 - exp(-6.0 * delta))


## Night-time doze: a drifting "z z Z", head nodding. Talking wakes them for a bit.
func is_asleep() -> bool:
	if not sleepy or awake_t > 0.0 or Game.main == null or not ("time_of_day" in Game.main):
		return false
	var h := float(Game.main.time_of_day)
	return h >= 20.5 or h < 5.0


func _sleep_tick(delta: float, d: float, busy: bool) -> bool:
	awake_t = maxf(0.0, awake_t - delta)
	var asleep := is_asleep()
	if zz == null:
		zz = Toon.sign_label(self, "z z Z", Vector3(0.5, 2.3, 0), 40, Color("e8f0ff"))
	var cyc := fmod(t * 0.35, 1.0)
	var s: float = look.get("scale", 1.0)
	zz.position = Vector3(0.45, (2.2 + cyc * 0.7) * s, 0)
	var near := clampf((16.0 - d) / 5.0, 0.0, 1.0)
	zz.visible = asleep and near > 0.0 and not busy
	zz.modulate.a = (1.0 - cyc) * near
	zz.outline_modulate.a = zz.modulate.a
	body.rotation.x = lerpf(body.rotation.x, 0.16 + sin(t * 0.9) * 0.04 if asleep else 0.0, 1.0 - exp(-3.0 * delta))
	return asleep


func get_prompt() -> String:
	if is_asleep():
		return "Wake: " + npc_name
	return prompt + ": " + npc_name


func interact() -> void:
	if is_asleep():
		awake_t = 40.0
	if on_talk.is_valid():
		Sfx.npc_greet(npc_name)
		on_talk.call()
