extends RefCounted
## The Tide Lantern (item "tidelantern"), found in the Moonwell Orrery
## (dungeon_orrery.gd). A brass lantern with a little captured moon inside.
## Put it in the item slot and press {item}: a ring of moonlight rolls out.
##   - Tide basins (group "tide_basin", marked with a moon ring) within
##     BASIN_R flip between high and low tide: toggle_tide().
##   - Star tiles (group "star_reveal") within STAR_R light up and turn
##     solid for a while: reveal(sec).
##   - Anywhere: unopened chests, dig spots and cracked rocks within
##     SECRET_R get a tall starlight beam for a few seconds. Fun on every island.
##   - At night the lantern glows on Wren's hip while it's in the slot.

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")

const MOON := Color("cfe6ff")
const BRASS := Color("d9a84a")
const BASIN_R := 26.0
const STAR_R := 34.0
const SECRET_R := 90.0
const BEAM_SEC := 6.0

static var _cd_until := 0.0


static func use() -> void:
	if Game.now() < _cd_until:
		return
	_cd_until = Game.now() + 1.0
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var at: Vector3 = p.global_position
	Sfx.play("glass", 0.05, 3.0)
	Sfx.play("target", 0.0, -6.0)
	Game.rumble(0.25, 0.15, 0.2)
	_ring(at + Vector3(0, 0.6, 0))
	Fx.light_burst(at + Vector3(0, 1.4, 0), MOON)
	var tree: SceneTree = p.get_tree()
	# 1) tide basins
	var flipped := 0
	for b in tree.get_nodes_in_group("tide_basin"):
		if b is Node3D and is_instance_valid(b) and (b as Node3D).global_position.distance_to(at) < BASIN_R and b.has_method("toggle_tide"):
			b.toggle_tide()
			flipped += 1
	# 2) star tiles
	var stars := 0
	for s in tree.get_nodes_in_group("star_reveal"):
		if s is Node3D and is_instance_valid(s) and (s as Node3D).global_position.distance_to(at) < STAR_R and s.has_method("reveal"):
			s.reveal()
			stars += 1
	# 3) secrets nearby
	var found := secrets_near(at, SECRET_R)
	for n in found:
		_beam((n as Node3D).global_position)
	if Game.hud == null:
		return
	if flipped > 0:
		return   # the basin says its own line
	if stars > 0:
		Game.hud.toast("The moonlight finds the old star-path. Quick, before it fades!", 2.5)
	elif found.size() > 0:
		Game.hud.toast(("The lantern hums. %d secret%s nearby. Follow the starlight!" % [found.size(), "" if found.size() == 1 else "s"]), 3.0)
	else:
		Game.hud.toast(["The moonlight rolls out... and finds nothing. It looks a bit disappointed.", "Nothing hidden here. The little moon in the lantern yawns.", "All clear! (The lantern sounds smug about it.)"].pick_random(), 2.5)


## Unopened chests, dig sparkles and cracked rocks within r of at.
static func secrets_near(at: Vector3, r: float) -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return out
	for n in tree.get_nodes_in_group("interactable"):
		if not (n is Node3D) or not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree():
			continue
		var d: float = (n as Node3D).global_position.distance_to(at)
		if d > r:
			continue
		var secret := false
		if "opened" in n and "reward" in n:
			secret = not bool(n.opened)
		elif "callback" in n and "id" in n and n.has_method("get_prompt") and str(n.get_prompt()) == "Dig":
			secret = true
		elif "broken" in n and "size" in n:
			secret = not bool(n.broken)
		if secret:
			out.append(n)
	return out


## A ring of moonlight that rolls outward along the ground.
static func _ring(at: Vector3) -> void:
	var root: Node = Game.main if Game.main else null
	if root == null:
		return
	var n := Node3D.new()
	root.add_child(n)
	n.global_position = at
	var m := Toon.add_mesh(n, Toon.torus_mesh(0.85, 1.0), MOON, Vector3.ZERO, Vector3.ZERO, false)
	m.material_override = Toon.mat(MOON, false, 2.2)
	m.transparency = 0.2
	var tw := n.create_tween()
	tw.set_parallel(true)
	tw.tween_property(n, "scale", Vector3(16, 1, 16), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "transparency", 1.0, 0.9)
	tw.chain().tween_callback(n.queue_free)


## A tall, slowly fading starlight pillar over a secret.
static func _beam(at: Vector3) -> void:
	var root: Node = Game.main if Game.main else null
	if root == null:
		return
	var n := Node3D.new()
	n.name = "LanternBeam"
	root.add_child(n)
	n.global_position = at
	n.add_to_group("lantern_beam")
	var col := Toon.cyl(n, 0.35, 0.6, 30.0, MOON, Vector3(0, 15, 0), Vector3.ZERO, false, 10)
	col.material_override = Toon.mat(MOON, false, 2.0)
	col.transparency = 0.55
	var star := Toon.add_mesh(n, Toon.prism_mesh(Vector3(0.9, 0.9, 0.2)), Color("fff3a0"), Vector3(0, 31, 0), Vector3.ZERO, false)
	star.material_override = Toon.mat(Color("fff3a0"), false, 2.5)
	var tw := n.create_tween()
	tw.tween_interval(BEAM_SEC - 1.0)
	tw.tween_property(col, "transparency", 1.0, 1.0)
	tw.tween_callback(n.queue_free)


## The little lantern on Wren's hip (while it's in the slot), glowing at night.
static func attach_visual() -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.body_pivot == null:
		return
	var l: Node3D = p.body_pivot.get_node_or_null("TideLantern")
	if l == null:
		if not Game.has("tidelantern"):
			return
		l = Node3D.new()
		l.name = "TideLantern"
		l.position = Vector3(-0.3, 0.75, 0.05)
		p.body_pivot.add_child(l)
		Toon.cyl(l, 0.09, 0.11, 0.05, BRASS, Vector3(0, 0.17, 0))
		var glass := Toon.cyl(l, 0.1, 0.1, 0.24, MOON, Vector3(0, 0.03, 0), Vector3.ZERO, false)
		glass.material_override = Toon.mat(MOON, false, 1.8)
		Toon.cyl(l, 0.11, 0.09, 0.05, BRASS, Vector3(0, -0.11, 0))
		Toon.add_mesh(l, Toon.torus_mesh(0.04, 0.06), BRASS, Vector3(0, 0.25, 0), Vector3(90, 0, 0), false)
		var light := OmniLight3D.new()
		light.name = "Glow"
		light.light_color = MOON
		light.omni_range = 7.0
		light.light_energy = 0.0
		l.add_child(light)
	l.visible = Game.slot_item == "tidelantern"
	var g: OmniLight3D = l.get_node_or_null("Glow")
	if g:
		var night := false
		var m = Game.main
		if m and "time_of_day" in m:
			var tod: float = float(m.get("time_of_day"))
			night = tod >= 19.5 or tod < 5.5
		var inside: bool = p.global_position.y > 60.0
		g.light_energy = 1.6 if (night or inside) and l.visible else 0.0
