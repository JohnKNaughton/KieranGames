extends RefCounted
## Factory for interactive props. Each prop is a tiny script defined below as
## an inner class, so the whole set lives in one file.

const Toon = preload("res://scripts/toon.gd")
const BombScript = preload("res://scripts/bomb.gd")
const FxScript = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")   # sea mines ride the swell


static func fx_burst(pos: Vector3, c: Color, n: int = 8) -> void:
	var b := Burst.new()
	Game.main.add_child(b)
	b.global_position = pos
	b.start(c, n)


static func drop(pos: Vector3, kind: String = "random") -> void:
	if kind == "random":
		var r := randf()
		# Zelda-style mercy: low on health (1 Gem or less), hearts come up more often
		if Game.health <= 2 and r < 0.3:
			kind = "heart"
		elif r < 0.45:
			kind = "glass"
		elif r < 0.62 and Game.has("bow") and Game.arrows < Game.max_arrows:
			kind = "arrows"
		elif r < 0.8 and Game.health < Game.max_gems * 2:
			kind = "heart"
		elif r < 0.85:
			kind = "glass5"
		elif Game.has("bombs") and Game.bombs < Game.max_bombs:
			kind = "bombs"
		else:
			return
	var p := Pickup.new()
	p.kind = kind
	Game.main.add_child(p)
	p.global_position = pos


static func crate(parent: Node, pos: Vector3, contents: String = "random", pot: bool = false) -> Breakable:
	var b := Breakable.new()
	b.contents = contents
	b.pot = pot
	b.position = pos
	parent.add_child(b)
	return b


static func chest(parent: Node, pos: Vector3, id: String, reward: Dictionary, rot_y: float = 0.0) -> Chest:
	var c := Chest.new()
	c.id = id
	c.reward = reward
	c.position = pos
	c.rotation_degrees.y = rot_y
	parent.add_child(c)
	return c


static func container(parent: Node, pos: Vector3, id: String) -> Node3D:
	if Game.flag(id):
		return null
	var p := Pickup.new()
	p.kind = "container"
	p.id = id
	p.position = pos
	parent.add_child(p)
	return p


static func target(parent: Node, pos: Vector3, face_to: Vector3, on_hit: Callable, pole: float = 3.0) -> Target:
	var t := Target.new()
	t.callback = on_hit
	t.pole = pole
	parent.add_child(t)
	t.global_position = pos
	var d := face_to - pos
	t.rotation.y = atan2(d.x, d.z)
	return t


static func signpost(parent: Node, pos: Vector3, title: String, lines: Array, rot_y: float = 0.0) -> Signpost:
	var s := Signpost.new()
	s.title = title
	s.lines = lines
	s.position = pos
	s.rotation_degrees.y = rot_y
	parent.add_child(s)
	return s


static func sparkle(parent: Node, pos: Vector3, id: String, on_find: Callable) -> Sparkle:
	if Game.flag(id):
		return null
	var s := Sparkle.new()
	s.id = id
	s.callback = on_find
	s.position = pos
	parent.add_child(s)
	return s


## A cracked boulder / wall that only a bomb can break. Returns null (and
## builds nothing) if it's already been blown up (flag `id`).
static func cracked_rock(parent: Node, pos: Vector3, id: String, size: Vector3 = Vector3(3.2, 3.0, 2.2), lines: Array = [], on_break: Callable = Callable()) -> CrackedRock:
	if Game.flag(id):
		return null
	var c := CrackedRock.new()
	c.id = id
	c.size = size
	c.lines = lines
	c.on_break = on_break
	c.position = pos
	parent.add_child(c)
	return c


## A bomb flower: pick its bulb ({interact}) for a free lit bomb, shoot it to
## make it go off where it grows, or yank it with the Claw Glove.
static func bomb_flower(parent: Node, pos: Vector3, big: bool = false, husk: bool = false) -> BombFlower:
	var f := BombFlower.new()
	f.big = big
	f.husk = husk
	f.position = pos
	parent.add_child(f)
	return f


static func sea_mine(parent: Node, pos: Vector3) -> SeaMine:
	var m := SeaMine.new()
	parent.add_child(m)
	m.global_position = pos
	return m


# ====================================================================== classes

class Burst extends Node3D:
	var parts: Array = []
	var vels: Array = []
	var life := 0.8

	func start(c: Color, n: int) -> void:
		for i in n:
			var m := Toon.box(self, Vector3(0.22, 0.22, 0.22), c, Vector3.ZERO, Vector3(randf() * 90, randf() * 90, 0))
			parts.append(m)
			vels.append(Vector3(randf_range(-4, 4), randf_range(3, 7), randf_range(-4, 4)))

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		for i in parts.size():
			vels[i].y -= 18.0 * delta
			parts[i].position += vels[i] * delta
			parts[i].rotation.x += delta * 8.0
			parts[i].scale = Vector3.ONE * clampf(life / 0.4, 0.0, 1.0)


class Breakable extends StaticBody3D:
	var contents := "random"
	var pot := false
	var on_broken: Callable
	var broken := false

	func _ready() -> void:
		var cs := CollisionShape3D.new()
		if pot:
			var c := Color("c8733f")
			Toon.cyl(self, 0.3, 0.42, 0.7, c, Vector3(0, 0.35, 0))
			Toon.cyl(self, 0.24, 0.3, 0.15, c.darkened(0.15), Vector3(0, 0.77, 0))
			var sh := CylinderShape3D.new()
			sh.radius = 0.45
			sh.height = 0.9
			cs.shape = sh
			cs.position.y = 0.45
		else:
			Toon.box(self, Vector3(1.25, 1.25, 1.25), Color("b5793e"), Vector3(0, 0.625, 0))
			Toon.box(self, Vector3(1.3, 0.16, 1.3), Color("7a4a24"), Vector3(0, 1.05, 0), Vector3.ZERO, false)
			Toon.box(self, Vector3(1.3, 0.16, 1.3), Color("7a4a24"), Vector3(0, 0.2, 0), Vector3.ZERO, false)
			var sh2 := BoxShape3D.new()
			sh2.size = Vector3(1.25, 1.25, 1.25)
			cs.shape = sh2
			cs.position.y = 0.625
		add_child(cs)

	func on_grapple(from: Vector3) -> void:
		# yanked by the Claw Glove: fly toward Wren and smash at her feet
		if broken:
			return
		var to := from + (global_position - from).normalized() * 1.4
		to.y = global_position.y
		var tw := create_tween()
		tw.tween_property(self, "global_position", to, 0.25).set_trans(Tween.TRANS_QUAD)
		await tw.finished
		on_hit(1, from, "grapple")

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if broken or (how == "arrow" and not pot):
			return
		broken = true
		Sfx.play("break")
		Props.fx_burst(global_position + Vector3(0, 0.6, 0), Color("c8733f") if pot else Color("b5793e"), 9)
		if contents != "none":
			Props.drop(global_position + Vector3(0, 0.5, 0), contents)
		if on_broken.is_valid():
			on_broken.call()
		queue_free()


class Pickup extends Node3D:
	var kind := "glass"
	var id := ""
	var t := 0.0
	var mesh_root: Node3D
	var base_y := 0.0
	var collected := false

	func _ready() -> void:
		mesh_root = Node3D.new()
		add_child(mesh_root)
		t = randf() * 3.0
		match kind:
			"glass", "glass5":
				var c := Color("4fe0b0") if kind == "glass" else Color("4f9bff")
				var m := Toon.add_mesh(mesh_root, Toon.prism_mesh(Vector3(0.3, 0.5, 0.15)), c, Vector3(0, 0.45, 0))
				m.material_override = Toon.mat(c, true, 0.6)
			"heart":
				_gem(0.25, Color("ff3b5c"))
			"feather":
				var f := Toon.add_mesh(mesh_root, Toon.capsule_mesh(0.14, 1.1), Color("f4fbff"), Vector3(0, 0.8, 0), Vector3(0, 0, 25))
				f.material_override = Toon.mat(Color("f4fbff"), true, 0.9)
				Toon.box(mesh_root, Vector3(0.04, 1.0, 0.04), Color("8fe3ef"), Vector3(0.05, 0.78, 0.1), Vector3(0, 0, 25), false)
				var fl := OmniLight3D.new()
				fl.light_color = Color("8fe3ef")
				fl.omni_range = 5.0
				fl.light_energy = 1.5
				fl.position.y = 0.9
				add_child(fl)
			"bombs":
				for i in 2:
					Toon.ball(mesh_root, 0.2, Color("2b2f45"), Vector3(-0.15 + i * 0.3, 0.35, 0))
					Toon.cyl(mesh_root, 0.02, 0.02, 0.18, Color("c49a63"), Vector3(-0.15 + i * 0.3, 0.6, 0), Vector3.ZERO, false)
			"arrows":
				for i in 3:
					Toon.box(mesh_root, Vector3(0.05, 0.05, 0.8), Color("c49a63"), Vector3(-0.1 + i * 0.1, 0.45, 0), Vector3(0, 0, 0))
				Toon.box(mesh_root, Vector3(0.36, 0.1, 0.1), Color("f28a1e"), Vector3(0, 0.45, 0.25))
			"container":
				_gem(0.5, Color("ff3b5c"))
				Toon.add_mesh(mesh_root, Toon.torus_mesh(0.55, 0.7), Color("ffd23f"), Vector3(0, 0.8, 0), Vector3(90, 0, 0))
				var l := OmniLight3D.new()
				l.light_color = Color("ff8fa3")
				l.omni_range = 5.0
				l.light_energy = 1.5
				l.position.y = 0.9
				add_child(l)

	func _gem(s: float, c: Color) -> void:
		var top := Toon.add_mesh(mesh_root, Toon.cyl_mesh(0.0, s, s * 0.9, 6), c, Vector3(0, s * 1.6 + s * 0.45 + 0.1, 0))
		top.material_override = Toon.mat(c, true, 0.5)
		var bot := Toon.add_mesh(mesh_root, Toon.cyl_mesh(s, 0.0, s * 1.4, 6), c, Vector3(0, s * 0.9 + 0.1, 0))
		bot.material_override = Toon.mat(c, true, 0.5)

	var glint_t := 1.0

	func _process(delta: float) -> void:
		t += delta
		mesh_root.rotation.y += delta * 2.0
		mesh_root.position.y = sin(t * 3.0) * 0.12
		# a crisp twinkle glint now and then so treasure catches the eye
		glint_t -= delta
		if glint_t <= 0.0 and not collected:
			glint_t = randf_range(1.2, 2.2)
			if kind == "glass" or kind == "glass5" or kind == "heart" or kind == "container":
				FxScript.impact(global_position + Vector3(randf_range(-0.12, 0.12), 0.75 + mesh_root.position.y, randf_range(-0.12, 0.12)), Color(1, 1, 0.92), 0.5)
		if not is_instance_valid(Game.player):
			return
		var p = Game.player
		if p == null or collected:
			return
		var reach := 1.6 if kind != "container" and kind != "feather" else 1.9
		if p.in_boat:
			reach = 3.5
		if p.global_position.distance_to(global_position) < reach:
			_collect()
		elif kind != "container" and kind != "feather" and get_tree().has_group("coop_helper") and load("res://scripts/coop.gd").near_helper(global_position, reach):
			_collect()   # couch co-op: helpers collect into the shared pool

	func _collect() -> void:
		collected = true
		FxScript.sparks(global_position + Vector3(0, 0.5, 0), Color("bff7e6") if kind.begins_with("glass") else Color("fff2a8"), 5)
		match kind:
			"glass":
				Game.add_glass(1)
				Sfx.play("glass")
			"glass5":
				Game.add_glass(5)
				Sfx.play("glass", 0.03, 2.0)
			"heart":
				Game.heal(2)
				Sfx.play("heart")
			"arrows":
				Game.add_arrows(5)
				Sfx.play("glass", 0.05, -3.0)
			"bombs":
				Game.add_bombs(3)
				Sfx.play("glass", 0.05, -3.0)
			"container":
				Game.set_flag(id)
				Game.add_container()
				Music.stinger("item_get")
				visible = false
				await Game.say([["★ Gem Container!", "Your Health Gems went up by one, and you're fully healed!"]])
			"feather":
				Game.set_flag(id)
				Music.stinger("item_get")
				visible = false
				var w = Game.main.world if Game.main and "world" in Game.main else null
				if w and w.has_method("on_feather"):
					await w.on_feather()
		queue_free()


class Chest extends Node3D:
	var id := ""
	var reward := {}
	var opened := false
	var interact_radius := 2.6
	var lid: Node3D

	func _ready() -> void:
		add_to_group("interactable")
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.4, 1.0, 1.0)
		cs.shape = sh
		cs.position.y = 0.5
		body.add_child(cs)
		add_child(body)
		Toon.box(self, Vector3(1.4, 0.8, 1.0), Color("8a5a2b"), Vector3(0, 0.4, 0))
		Toon.box(self, Vector3(1.45, 0.12, 1.05), Color("ffd23f"), Vector3(0, 0.75, 0), Vector3.ZERO, false)
		lid = Node3D.new()
		lid.position = Vector3(0, 0.8, -0.5)
		add_child(lid)
		Toon.box(lid, Vector3(1.4, 0.35, 1.0), Color("9c6a35"), Vector3(0, 0.17, 0.5))
		Toon.box(lid, Vector3(0.22, 0.3, 0.06), Color("ffd23f"), Vector3(0, 0.05, 1.02))
		if Game.flag(id):
			opened = true
			lid.rotation_degrees.x = -100

	func can_interact() -> bool:
		return not opened

	func get_prompt() -> String:
		return "Open"

	func interact() -> void:
		opened = true
		Game.set_flag(id)
		Sfx.play("chest", 0.03)
		Game.rumble(0.35, 0.2, 0.25)
		var tw := create_tween()
		tw.tween_property(lid, "rotation_degrees:x", -100.0, 0.5).set_trans(Tween.TRANS_BACK)
		await tw.finished
		FxScript.light_burst(global_position + Vector3(0, 0.75, 0))
		if reward.has("container"):
			Game.add_container()
			await Game.say([["★ Gem Container!", "Your Health Gems went up by one, and you're fully healed!"]])
		if reward.has("glass"):
			Game.add_glass(reward["glass"])
			await Game.say([["★ Treasure!", "You found %d {cur}!" % reward["glass"]]])
		if reward.has("arrows"):
			Game.max_arrows += 10
			Game.add_arrows(Game.max_arrows)
			await Game.say([["★ Bigger Quiver!", "You can now carry %d arrows. Quiver refilled!" % Game.max_arrows]])
		if reward.has("item"):
			await Game.give_item(reward["item"])


class Target extends StaticBody3D:
	var callback: Callable
	var hit := false
	var pole := 3.0
	var disc: MeshInstance3D
	var ring: MeshInstance3D

	func _ready() -> void:
		Toon.cyl(self, 0.12, 0.15, pole + 4.0, Color("7a4a24"), Vector3(0, pole * 0.5 - 2.0, 0))
		disc = Toon.cyl(self, 0.9, 0.9, 0.18, Color("f4efe2"), Vector3(0, pole + 0.6, 0), Vector3(90, 0, 0))
		ring = Toon.cyl(self, 0.55, 0.55, 0.2, Color("e0453a"), Vector3(0, pole + 0.6, 0.02), Vector3(90, 0, 0), false)
		Toon.cyl(self, 0.22, 0.22, 0.22, Color("f4efe2"), Vector3(0, pole + 0.6, 0.04), Vector3(90, 0, 0), false)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.95
		sh.height = 0.4
		cs.shape = sh
		cs.position = Vector3(0, pole + 0.6, 0)
		cs.rotation_degrees.x = 90
		add_child(cs)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if hit or how != "arrow":
			return
		hit = true
		Sfx.play("target", 0.0)
		ring.material_override = Toon.mat(Color("4fd36a"), false)
		Props.fx_burst(global_position + Vector3(0, pole + 0.6, 0), Color("ffd23f"), 10)
		if callback.is_valid():
			callback.call()


class Signpost extends Node3D:
	var title := ""
	var lines: Array = []
	var interact_radius := 2.6

	func _ready() -> void:
		add_to_group("interactable")
		Toon.cyl(self, 0.09, 0.1, 1.5, Color("7a4a24"), Vector3(0, 0.75, 0))
		Toon.box(self, Vector3(1.3, 0.75, 0.1), Color("c89b62"), Vector3(0, 1.45, 0))
		var body := StaticBody3D.new()
		body.collision_layer = 8
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.3, 1.9, 0.3)
		cs.shape = sh
		cs.position.y = 0.95
		body.add_child(cs)
		add_child(body)

	func get_prompt() -> String:
		return "Read"

	func interact() -> void:
		var out: Array = []
		for l in lines:
			out.append([title, Game.fmt(l)])
		Game.say(out)


class Sparkle extends Node3D:
	var id := ""
	var callback: Callable
	var interact_radius := 2.2
	var star: MeshInstance3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("interactable")
		star = Toon.add_mesh(self, Toon.prism_mesh(Vector3(0.3, 0.3, 0.05)), Color("fff3a0"), Vector3(0, 0.5, 0), Vector3.ZERO, false)
		star.material_override = Toon.mat(Color("fff3a0"), false, 2.5)

	func _process(delta: float) -> void:
		t += delta
		star.rotation.y += delta * 5.0
		star.scale = Vector3.ONE * (0.6 + absf(sin(t * 3.0)) * 0.8)

	func get_prompt() -> String:
		return "Dig"

	func interact() -> void:
		Game.set_flag(id)
		Props.fx_burst(global_position + Vector3(0, 0.3, 0), Color("f2dc9b"), 10)
		visible = false
		remove_from_group("interactable")
		if callback.is_valid():
			callback.call()
		queue_free()


class Props:
	static func fx_burst(pos: Vector3, c: Color, n: int = 8) -> void:
		var b := Burst.new()
		Game.main.add_child(b)
		b.global_position = pos
		b.start(c, n)

	static func drop(pos: Vector3, kind: String = "random") -> void:
		if kind == "random":
			var r := randf()
			# Zelda-style mercy: low on health (1 Gem or less), hearts come up more often
			if Game.health <= 2 and r < 0.3:
				kind = "heart"
			elif r < 0.45:
				kind = "glass"
			elif r < 0.62 and Game.has("bow") and Game.arrows < Game.max_arrows:
				kind = "arrows"
			elif r < 0.8 and Game.health < Game.max_gems * 2:
				kind = "heart"
			elif r < 0.85:
				kind = "glass5"
			elif Game.has("bombs") and Game.bombs < Game.max_bombs:
				kind = "bombs"
			else:
				return
		var p := Pickup.new()
		p.kind = kind
		Game.main.add_child(p)
		p.global_position = pos


class CrackedRock extends StaticBody3D:
	var id := ""
	var size := Vector3(3.2, 3.0, 2.2)
	var lines: Array = []
	var on_break: Callable
	var interact_radius := 3.0
	var hint_t := -10.0
	var broken := false

	func _ready() -> void:
		add_to_group("interactable")
		set_meta("bomb_bounce", true)
		var c := Color("9a93a6")
		Toon.ball(self, 0.5, c, Vector3(0, size.y * 0.5, 0), size)
		Toon.ball(self, 0.5, c.lightened(0.08), Vector3(size.x * 0.22, size.y * 0.3, size.z * 0.1), size * 0.75)
		# dark zig-zag cracks on the front face
		for i in 4:
			Toon.box(self, Vector3(0.14, size.y * 0.22, 0.1), Color("2b2238"), Vector3(-0.3 + (i % 2) * 0.35, size.y * (0.22 + i * 0.15), size.z * 0.46), Vector3(0, 0, 35 if i % 2 == 0 else -35), false)
		Toon.box(self, Vector3(0.12, size.y * 0.3, 0.1), Color("2b2238"), Vector3(size.x * 0.25, size.y * 0.55, size.z * 0.42), Vector3(0, 0, 20), false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size * Vector3(0.9, 1.0, 0.9)
		cs.shape = sh
		cs.position.y = size.y * 0.5
		add_child(cs)

	func can_interact() -> bool:
		return not broken

	func get_prompt() -> String:
		return "Examine"

	func interact() -> void:
		var out: Array = []
		var ls: Array = lines if not lines.is_empty() else ["The rock is riddled with cracks. It sounds hollow when you knock on it.", "A good BOOM would probably do it."]
		for l in ls:
			out.append(["Cracked Rock", Game.fmt(l)])
		Game.say(out)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if broken:
			return
		if how != "bomb":
			if Game.now() - hint_t > 4.0 and how != "arrow":
				hint_t = Game.now()
				Sfx.play("blip")
				Game.hud.toast("Tink. The cracks just laugh at you. Something BOOMIER might work.")
			return
		broken = true
		Game.set_flag(id)
		Sfx.play("break", 0.0, 2.0)
		Props.fx_burst(global_position + Vector3(0, size.y * 0.5, 0), Color("9a93a6"), 16)
		Props.fx_burst(global_position + Vector3(0, size.y * 0.3, 0), Color("6b6478"), 10)
		Sfx.play("target", 0.0, -3.0)
		Music.stinger("secret")
		if on_break.is_valid():
			on_break.call()
		queue_free()


class BombFlower extends StaticBody3D:
	var big := false
	var husk := false
	var regrow := 6.0
	var dormant := false        # the sleeping flower at Thornwood's gate
	var grown := true
	var grow_t := 0.0
	var interact_radius := 2.2
	var bulb: Node3D
	var bud: Node3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("interactable")
		add_to_group("grapple_target")
		set_meta("bomb_bounce", true)
		var s := 1.5 if big else 1.0
		var g := Color("4fa83d")
		Toon.cyl(self, 0.06 * s, 0.09 * s, 0.9 * s, g.darkened(0.15), Vector3(0, 0.45 * s, 0))
		for i in 4:
			var a := i * TAU / 4.0 + 0.4
			Toon.ball(self, 0.32 * s, g, Vector3(cos(a) * 0.38 * s, 0.12, sin(a) * 0.38 * s), Vector3(1.4, 0.25, 0.7))
		bulb = Node3D.new()
		bulb.position = Vector3(0, 1.05 * s, 0)
		add_child(bulb)
		for i in 5:
			var a := i * TAU / 5.0
			Toon.ball(bulb, 0.2 * s, Color("ff7fb0") if not big else Color("ffd23f"), Vector3(cos(a) * 0.3 * s, -0.12 * s, sin(a) * 0.3 * s), Vector3(1.2, 0.35, 1.2))
		Toon.ball(bulb, 0.3 * s, Color("2b2f45") if not big else Color("c8324a"), Vector3(0, 0.12 * s, 0))
		if husk:
			for i in 6:
				var a := i * TAU / 6.0
				Toon.cyl(bulb, 0.0, 0.07 * s, 0.35 * s, Color("5a4a30"), Vector3(cos(a) * 0.32 * s, 0.15 * s, sin(a) * 0.32 * s), Vector3(0, -rad_to_deg(a), 90), false)
		Toon.cyl(bulb, 0.03, 0.03, 0.18 * s, Color("c49a63"), Vector3(0, 0.48 * s, 0), Vector3.ZERO, false)
		bud = Node3D.new()
		bud.position = bulb.position
		add_child(bud)
		Toon.ball(bud, 0.24 * s, Color("6b8a5a"), Vector3.ZERO, Vector3(0.8, 1.2, 0.8))
		bud.visible = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.5 * s
		cs.shape = sh
		cs.position = bulb.position
		add_child(cs)
		_refresh()

	func _refresh() -> void:
		bulb.visible = grown and not dormant
		bud.visible = not grown or dormant

	func set_dormant(v: bool) -> void:
		dormant = v
		_refresh()

	func _process(delta: float) -> void:
		t += delta
		if bulb.visible:
			bulb.scale = bulb.scale.lerp(Vector3.ONE * (1.0 + sin(t * 3.0) * 0.04), 1.0 - exp(-6.0 * delta))
		if not grown:
			grow_t -= delta
			if grow_t <= 0.0:
				grown = true
				bulb.scale = Vector3.ONE * 0.1
				_refresh()
				Props.fx_burst(global_position + bulb.position, Color("ff7fb0"), 5)

	func can_interact() -> bool:
		return grown and not dormant and BombScript.held() == null

	func get_prompt() -> String:
		return "Pick the bomb flower" if not big else "Pick the Big Bloom"

	func _take() -> Vector3:
		grown = false
		grow_t = regrow
		_refresh()
		if Sfx.has_method("has_sound") and Sfx.has_sound("bulb_pick"):
			Sfx.play("bulb_pick", 0.08, -2.0)
			Sfx.play("fuse_light", 0.08, -3.0)
		else:
			Sfx.play("break", 0.1, -6.0)
		return to_global(bulb.position)

	func interact() -> void:
		if not can_interact():
			return
		var b = BombScript.spawn(_take(), Vector3.ZERO, 4.0 if big else BombScript.FUSE, big)
		b.hold()

	func on_grapple(_from: Vector3) -> void:
		if not grown or dormant:
			return
		if BombScript.held() != null:
			Game.hud.toast("Your hands are full! (Throw the bomb first.)")
			return
		var b = BombScript.spawn(_take(), Vector3.ZERO, 4.0 if big else BombScript.FUSE, big)
		b.yank()

	func on_hit(_dmg: int, from: Vector3, how: String) -> void:
		if not grown or dormant:
			if dormant and how != "bomb":
				Game.hud.toast("The bud is shut tight. The Gloam's got it sleeping.")
			return
		match how:
			"arrow":
				if husk:
					Sfx.play("blip")
					Game.hud.toast("Plink! The arrow bounces off the thorny husk. Something GRABBIER, maybe?")
					return
				BombScript.spawn(_take(), Vector3.ZERO, 0.02, big)
			"bomb":
				BombScript.spawn(_take(), Vector3.ZERO, 0.2, big)
			"sword", "roll":
				var away := global_position - from
				away.y = 0
				var b = BombScript.spawn(_take(), away.normalized() * 2.0 + Vector3(0, 3.0, 0), BombScript.FUSE, big)
				b.state = "fly"
				Game.hud.toast("Pop! The bulb comes loose, fizzing. Pick it up with " + Game.btn("interact") + "!")


## A spiky floating bramble-mine near Thornwood. Bump it with the boat and it
## goes off; lob a bomb at it (or shoot it) to clear the way.
class SeaMine extends Area3D:
	var t := 0.0
	var model: Node3D
	var gone := false

	func _ready() -> void:
		add_to_group("sea_mine")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		t = randf() * 5.0
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.3
		cs.shape = sh
		cs.position.y = 0.6
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		Toon.ball(model, 0.9, Color("3d5a3a"), Vector3(0, 0.6, 0))
		for i in 10:
			var a := i * TAU / 10.0
			var e := 0.5 if i % 2 == 0 else -0.3
			Toon.cyl(model, 0.0, 0.14, 0.7, Color("2b3a22"), Vector3(cos(a) * 0.9, 0.6 + e, sin(a) * 0.9), Vector3(0, -rad_to_deg(a), 90 - e * 60), false)
		var core := Toon.ball(model, 0.3, Color("8e5bb5"), Vector3(0, 1.45, 0))
		core.material_override = Toon.mat(Color("b58ae0"), false, 1.6)

	func _process(delta: float) -> void:
		t += delta
		model.rotation.y += delta * 0.4
		if not is_instance_valid(Game.player):
			return
		var p = Game.player
		var gp := global_position
		var swell := 0.0
		if p and absf(p.global_position.x - gp.x) + absf(p.global_position.z - gp.z) < 260.0:
			swell = Ocean.height_at(gp.x, gp.z) - Game.WATER_Y
		model.position.y = swell + sin(t * 1.5) * 0.15
		if p and not gone and p.global_position.distance_to(global_position) < 3.4:
			_boom(true)

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if how == "bomb" or how == "arrow":
			_boom(false)

	func _boom(touched: bool) -> void:
		if gone:
			return
		gone = true
		BombScript.blast(global_position + Vector3(0, 0.6, 0), 2.5, 2, false)
		if touched:
			Game.damage(2, global_position)
			Game.hud.toast(["Old Rudder: OW! MY HULL! Those are MINES, Wren! Lob a bomb at them from a distance!", "Old Rudder: Splinters! SPLINTERS EVERYWHERE! Bomb them FIRST, then sail!"].pick_random(), 4.0)
		else:
			Props.drop(global_position + Vector3(0, 0.6, 0), "glass5")
		queue_free()
