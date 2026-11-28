extends RefCounted
## Combat juice shared by enemies, bosses and Wren: the boss finishing blow
## (slow-mo + white flash), dizzy stun stars, and fairies that revive Wren
## once when she faints while carrying one (flag "fairy_jar").

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")

static var _slow_depth := 0


## The satisfying last hit on a boss: a flash, a camera kick, and ~0.9 s of
## slow motion. Safe to call from anywhere; does nothing to timing headless.
static func finisher(pos: Vector3, c: Color = Color(1, 1, 0.95)) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	Fx.impact(pos, c, 3.0)
	Fx.light_burst(pos, c)
	Fx.sparks(pos, Color("fff2a8"), 14)
	Game.rumble(1.0, 1.0, 0.5)
	if Game.rig != null and is_instance_valid(Game.rig) and Game.rig.cam != null:
		Fx._shake(Game.rig.cam, 0.3, 0.5)
	Sfx.play("enemy_die", 0.0, -3.0)
	if DisplayServer.get_name() == "headless":
		return
	# white flash over everything
	var layer := CanvasLayer.new()
	layer.layer = 90
	var rect := ColorRect.new()
	rect.color = Color(1, 1, 1, 0.85)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	tree.root.add_child(layer)
	var tw := layer.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(rect, "color:a", 0.0, 0.55)
	tw.tween_callback(layer.queue_free)
	# slow motion (real-time timer)
	_slow_depth += 1
	Engine.time_scale = 0.22
	var t := tree.create_timer(0.9, true, false, true)
	t.timeout.connect(func() -> void:
		_slow_depth = maxi(0, _slow_depth - 1)
		if _slow_depth == 0:
			Engine.time_scale = 1.0)


## Spinning dizzy stars above an enemy. Returns the node; free it to stop.
static func stun_stars(host: Node3D, height: float = 1.6, dur: float = 2.0) -> Node3D:
	if host == null or not is_instance_valid(host):
		return null
	var old: Node = host.get_node_or_null("StunStars")
	if old:
		old.free()
	var s := StunStars.new()
	s.name = "StunStars"
	s.life = dur
	s.position.y = height
	host.add_child(s)
	return s


class StunStars extends Node3D:
	var life := 2.0
	var t := 0.0

	func _ready() -> void:
		for i in 3:
			var a := i * TAU / 3.0
			var st := Toon.ball(self, 0.11, Color("ffe04a"), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45), Vector3(1, 1, 0.4), false)
			st.material_override = Toon.mat(Color("ffe04a"), false, 1.4)

	func _process(delta: float) -> void:
		t += delta
		rotation.y += delta * 7.0
		position.y += sin(t * 6.0) * 0.002
		if t >= life:
			queue_free()


# ------------------------------------------------------------------ fairies

## Drop a fairy at pos (it bobs about; touch it to bottle it).
static func fairy(parent: Node, pos: Vector3) -> Node3D:
	var f := Fairy.new()
	parent.add_child(f)
	f.global_position = pos
	f.base = f.position
	return f


## Called by Game._faint(): if Wren carries a fairy, it revives her on the
## spot with full hearts. Returns true when it did.
static func try_fairy() -> bool:
	if not Game.flag("fairy_jar"):
		return false
	var p = Game.player
	if p == null or p.in_boat:
		return false
	Game.set_flag("fairy_jar", false)
	Game.health = Game.max_gems * 2
	Game.stats_changed.emit()
	p.invuln = maxf(p.invuln, 2.0)
	Fx.light_burst(p.global_position + Vector3(0, 1.2, 0), Color("ffc8f0"))
	Fx.sparks(p.global_position + Vector3(0, 1.2, 0), Color("ffc8f0"), 16)
	Sfx.play("glass", 0.0, 4.0)
	Game.hud.toast("Your fairy springs out and patches you right up!", 3.0)
	return true


class Fairy extends Node3D:
	var t := 0.0
	var base := Vector3.ZERO
	var got := false
	var wings: Array = []

	func _ready() -> void:
		t = randf() * 4.0
		base = position
		var body := Toon.ball(self, 0.16, Color("ffd8f4"), Vector3(0, 1.0, 0), Vector3.ONE, false)
		body.material_override = Toon.mat(Color("ffd8f4"), false, 2.0)
		for sx in [-1.0, 1.0]:
			var w := Toon.ball(self, 0.22, Color("e8f4ff"), Vector3(0.2 * sx, 1.08, -0.04), Vector3(1.0, 0.55, 0.12), false)
			w.material_override = Toon.flat(Color(0.9, 0.95, 1.0, 0.6))
			wings.append(w)
		var l := OmniLight3D.new()
		l.light_color = Color("ffb8ea")
		l.omni_range = 4.0
		l.light_energy = 1.4
		l.position.y = 1.0
		add_child(l)

	func _process(delta: float) -> void:
		t += delta
		if got:
			return
		position = base + Vector3(sin(t * 1.3) * 0.5, sin(t * 2.7) * 0.25, cos(t * 1.1) * 0.5)
		for i in wings.size():
			(wings[i] as Node3D).rotation.y = sin(t * 30.0) * 0.6 * (1.0 if i == 0 else -1.0)
		var p = Game.player
		if p == null or not is_instance_valid(p):
			return
		if p.global_position.distance_to(global_position) < 1.8:
			got = true
			if Game.flag("fairy_jar"):
				Game.heal(Game.max_gems * 2)
				Game.hud.toast("The fairy heals you fully! (You already carry one.)", 2.5)
			else:
				Game.set_flag("fairy_jar", true)
				Game.hud.toast("You caught a fairy! If you faint, it will revive you once.", 3.5)
			Sfx.play("glass", 0.0, 6.0)
			Fx.sparks(global_position + Vector3(0, 1.0, 0), Color("ffc8f0"), 10)
			queue_free()
