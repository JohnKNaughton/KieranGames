extends RefCounted
## New Gloam troublemakers (combat agent):
##   Bulwark  - a stubby bean knight behind a huge pot-lid shield. Blocks
##              blades and arrows from the front; circle behind it, bomb it,
##              or ground-pound next to it to knock the shield loose.
##   Blobbit  - a jelly that hops at you. Whack it and it splits in two
##              smaller blobbits (those pop in one hit). A pound squashes all.
##   Twanglet - a twig-legged archer who keeps its distance and lobs slow,
##              glowing thorn darts after a clear wind-up. Close in and bonk.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const CM = preload("res://scripts/char_models.gd")
const CFX = preload("res://scripts/combat_fx.gd")
const Fx = preload("res://scripts/fx.gd")


static func bulwark(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Bulwark:
	var b := Bulwark.new()
	b.on_dead = on_dead
	b.position = pos
	parent.add_child(b)
	return b


static func blobbit(parent: Node, pos: Vector3, on_dead: Callable = Callable(), size: int = 2) -> Blobbit:
	var b := Blobbit.new()
	b.on_dead = on_dead
	b.size = size
	b.position = pos
	parent.add_child(b)
	return b


static func twanglet(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Twanglet:
	var b := Twanglet.new()
	b.on_dead = on_dead
	b.position = pos
	parent.add_child(b)
	return b


static func _eyes(parent: Node3D, y: float, z: float, spread: float, r: float, iris: Color) -> void:
	for sx in [-1.0, 1.0]:
		CM.boss_eye(parent, Vector3(spread * sx, y, z), Vector3(0.25 * sx, 0.1, 1.0), r, r * 1.25, iris, sx)


static func _player_ok() -> bool:
	var p = Game.player
	return p != null and is_instance_valid(p) and not p.in_boat and not p.swimming


# ------------------------------------------------------------------ Bulwark

class Bulwark extends CharacterBody3D:
	var hp := 4
	var on_dead: Callable
	var home := Vector3.ZERO
	var model: Node3D
	var shield: Node3D
	var t := 0.0
	var cd := 1.0
	var wind := 0.0
	var bash := 0.0
	var flash := 0.0
	var clang_t := 0.0
	var stun := 0.0
	var knock := Vector3.ZERO
	var takes_dive := true
	var dead := false
	var lock_height := 1.1

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 1
		home = global_position
		var cs := CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = 0.6
		sh.height = 1.7
		cs.shape = sh
		cs.position.y = 0.85
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		# a round bean body, tiny helmet with a plume, big googly eyes
		Toon.ball(model, 0.62, Color("7a9a3a"), Vector3(0, 0.75, 0), Vector3(1.0, 1.15, 0.95))
		Toon.ball(model, 0.42, Color("d8d2c2"), Vector3(0, 1.38, 0), Vector3(1.15, 0.6, 1.15))
		Toon.ball(model, 0.16, Color("e0533a"), Vector3(0, 1.72, -0.1), Vector3(0.6, 1.3, 1.6))
		for sx in [-1.0, 1.0]:
			CM.boss_eye(model, Vector3(0.2 * sx, 1.0, 0.52), Vector3(0.25 * sx, 0.1, 1.0), 0.13, 0.13 * 1.25, Color("2a1d24"), sx)
		Toon.box(model, Vector3(0.22, 0.05, 0.05), Color("161018"), Vector3(0, 0.72, 0.58), Vector3.ZERO, false)
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.12, 0.14, 0.35, Color("5a7a2a"), Vector3(0.28 * sx, 0.15, 0))
		shield = Node3D.new()
		shield.position = Vector3(0.0, 0.85, 0.75)
		model.add_child(shield)
		Toon.cyl(shield, 0.78, 0.78, 0.14, Color("b8862e"), Vector3.ZERO, Vector3(90, 0, 0), true, 20)
		Toon.cyl(shield, 0.55, 0.55, 0.16, Color("d9a640"), Vector3(0, 0, 0.02), Vector3(90, 0, 0), false, 20)
		Toon.ball(shield, 0.14, Color("f2d27a"), Vector3(0, 0, 0.12), Vector3.ONE, false)

	func _shield_up() -> bool:
		return stun <= 0.0 and shield.visible

	func _pok() -> bool:
		var p = Game.target_near(global_position)
		return p != null and is_instance_valid(p) and not p.in_boat and not p.swimming

	func _physics_process(delta: float) -> void:
		if dead:
			return
		t += delta
		cd -= delta
		flash -= delta
		clang_t -= delta
		stun -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		velocity.y -= 26.0 * delta
		var move := Vector3.ZERO
		if stun > 0.0:
			model.rotation.z = sin(t * 9.0) * 0.2
			if stun - delta <= 0.0:
				shield.visible = true
				Sfx.play_at("brute_grunt", global_position, 0.08, 4.0)
		else:
			model.rotation.z = 0.0
			if _pok() and global_position.distance_to(home) < 14.0:
				var p = Game.target_near(global_position)
				var to: Vector3 = p.global_position - global_position
				to.y = 0
				var dist := to.length()
				if dist < 11.0:
					# turns slowly: circle behind it!
					var want := atan2(to.x, to.z)
					var diff := wrapf(want - model.rotation.y, -PI, PI)
					model.rotation.y += clampf(diff, -1.7 * delta, 1.7 * delta)
					var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
					if wind <= 0.0 and bash <= 0.0:
						move = f * (1.8 if dist > 2.0 else 0.0)
						if dist < 2.6 and cd <= 0.0 and absf(diff) < 0.6 and Game.can_act():
							wind = 0.6
							Sfx.play_at("brute_grunt", global_position, 0.08)
					if wind > 0.0:
						wind -= delta
						shield.position.z = lerpf(shield.position.z, 0.45, 1.0 - exp(-10.0 * delta))
						model.position.y = absf(sin(t * 28.0)) * 0.05
						if wind <= 0.0:
							bash = 0.25
					elif bash > 0.0:
						bash -= delta
						move = f * 9.0
						shield.position.z = 1.05
						if dist < 2.0 and Game.can_act():
							Game.damage_body(p, 1, global_position)
							bash = 0.0
						if bash <= 0.0:
							cd = 1.8
					else:
						shield.position.z = lerpf(shield.position.z, 0.75, 1.0 - exp(-8.0 * delta))
						model.position.y = 0.0
			else:
				var back := home - global_position
				back.y = 0
				if back.length() > 1.0:
					move = back.normalized() * 1.6
		if knock.length() > 0.1:
			move = knock
			knock = knock.move_toward(Vector3.ZERO, 26.0 * delta)
		velocity.x = move.x
		velocity.z = move.z
		move_and_slide()
		if global_position.y < home.y - 20.0:
			_die()

	func _drop_shield(dur: float) -> void:
		stun = dur
		wind = 0.0
		bash = 0.0
		if shield.visible:
			shield.visible = false
			PropsScript.fx_burst(global_position + Vector3(0, 1.0, 0), Color("d9a640"), 8)
			Sfx.play("hit", 0.0, -3.0)
		CFX.stun_stars(self, 2.0, dur)

	func on_hit(dmg: int, from: Vector3, how: String) -> void:
		if dead:
			return
		var away := global_position - from
		away.y = 0
		if how == "bomb" or how == "pound":
			_drop_shield(3.5)
			knock = away.normalized() * 4.0
			if how == "bomb":
				hp -= 1
		else:
			var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
			var front := f.dot(-away.normalized()) > 0.25
			if _shield_up() and front:
				knock = away.normalized() * 2.5
				Fx.sparks(global_position + f * 0.9 + Vector3(0, 0.9, 0), Color("fff2a8"), 5)
				Sfx.play("blip", 0.0, -2.0)
				if clang_t <= 0.0:
					clang_t = 3.0
					Game.hud.toast("BONK! Its shield blocks you. Get behind it, or blast / pound the shield loose!", 3.0)
				return
			if how == "roll":
				knock = away.normalized() * 6.0
				return
			hp -= dmg
			knock = away.normalized() * 5.0
		flash = 0.3
		Sfx.play("hit")
		Sfx.play_at("brute_hurt", global_position, 0.1, 2.0)
		if hp <= 0:
			_die()

	func on_grapple(_from: Vector3) -> void:
		if shield.visible:
			Game.hud.toast("You yank the shield right out of its hands!", 2.5)
		_drop_shield(4.0)

	func _die() -> void:
		if dead:
			return
		dead = true
		remove_from_group("enemy")
		Sfx.play("enemy_die")
		PropsScript.fx_burst(global_position + Vector3(0, 0.9, 0), Color("7a9a3a"), 12)
		PropsScript.drop(global_position + Vector3(0, 0.4, 0))
		if on_dead.is_valid():
			on_dead.call()
		queue_free()


# ------------------------------------------------------------------ Blobbit

class Blobbit extends CharacterBody3D:
	var size := 2
	var hp := 1
	var on_dead: Callable
	var home := Vector3.ZERO
	var model: Node3D
	var body: MeshInstance3D
	var t := 0.0
	var hop_cd := 0.8
	var air := false
	var dead := false
	var takes_dive := true
	var lock_height := 0.5
	var siblings: Array = []   # shared counter so on_dead fires once, when the last bit pops

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 1
		home = global_position
		hp = 2 if size >= 2 else 1
		var s := 1.0 if size >= 2 else 0.6
		lock_height = 0.5 * s
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.6 * s
		cs.shape = sh
		cs.position.y = 0.6 * s
		add_child(cs)
		model = Node3D.new()
		model.scale = Vector3.ONE * s
		add_child(model)
		var c := Color("62c3b8") if size >= 2 else Color("8fe0d4")
		body = Toon.ball(model, 0.62, c, Vector3(0, 0.55, 0), Vector3(1.1, 0.9, 1.1))
		Toon.ball(model, 0.18, c.lightened(0.5), Vector3(-0.22, 0.85, 0.3), Vector3(1, 0.7, 0.6), false)
		for sx in [-1.0, 1.0]:
			CM.boss_eye(model, Vector3(0.22 * sx, 0.7, 0.6), Vector3(0.25 * sx, 0.1, 1.0), 0.13, 0.13 * 1.25, Color("1d3a5a"), sx)
		Toon.ball(model, 0.09, Color("161018"), Vector3(0, 0.45, 0.66), Vector3(1.4, 0.7, 0.5), false)
		if siblings.is_empty():
			siblings.append(1)
		t = randf() * 2.0

	func _pok() -> bool:
		var p = Game.target_near(global_position)
		return p != null and is_instance_valid(p) and not p.in_boat and not p.swimming

	func _physics_process(delta: float) -> void:
		if dead:
			return
		t += delta
		var was_air := air
		velocity.y -= 26.0 * delta
		if is_on_floor():
			if was_air:
				air = false
				model.scale = Vector3(1.35, 0.65, 1.35) * (1.0 if size >= 2 else 0.6)
				velocity.x = 0.0
				velocity.z = 0.0
				if _pok() and Game.can_act() and Game.target_near(global_position).global_position.distance_to(global_position) < (1.5 if size >= 2 else 1.0):
					Game.damage_body(Game.target_near(global_position), 1, global_position)
			hop_cd -= delta
			var sq := 1.0 + sin(t * 5.0) * 0.06
			var s := 1.0 if size >= 2 else 0.6
			model.scale = model.scale.lerp(Vector3(s * sq, s / sq, s * sq), 1.0 - exp(-10.0 * delta))
			if hop_cd <= 0.0:
				hop_cd = randf_range(0.9, 1.4) * (1.0 if size >= 2 else 0.7)
				var dir := Vector3.ZERO
				var p = Game.target_near(global_position)
				if _pok() and p.global_position.distance_to(global_position) < 11.0 and global_position.distance_to(home) < 15.0:
					dir = p.global_position - global_position
				else:
					dir = (home - global_position) + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
				dir.y = 0
				if dir.length() > 0.3:
					dir = dir.normalized()
					model.rotation.y = atan2(dir.x, dir.z)
				velocity = dir * (4.2 if size >= 2 else 5.0) + Vector3.UP * (8.0 if size >= 2 else 7.0)
				air = true
				Sfx.play_at("land", global_position, 0.1, 6.0 if size >= 2 else 10.0)
		else:
			air = true
		move_and_slide()
		if global_position.y < home.y - 20.0:
			_pop(false)

	func on_hit(dmg: int, from: Vector3, how: String) -> void:
		if dead:
			return
		if how == "pound" or how == "bomb":
			hp = 0
		else:
			hp -= maxi(1, dmg)
		Sfx.play("hit", 0.05, 4.0)
		var away := global_position - from
		away.y = 0
		velocity = away.normalized() * 5.0 + Vector3.UP * 4.0
		if hp <= 0:
			_pop(size >= 2 and how != "pound" and how != "bomb")
		else:
			model.scale = Vector3(0.8, 1.3, 0.8)

	func on_grapple(_from: Vector3) -> void:
		_pop(false)

	func _pop(split: bool) -> void:
		if dead:
			return
		dead = true
		remove_from_group("enemy")
		Sfx.play("enemy_die", 0.08, 3.0)
		PropsScript.fx_burst(global_position + Vector3(0, 0.5, 0), Color("62c3b8"), 10)
		siblings[0] = int(siblings[0]) - 1
		if split and is_inside_tree():
			for sx in [-1.0, 1.0]:
				var k := Blobbit.new()
				k.size = 1
				k.on_dead = on_dead
				k.siblings = siblings
				siblings[0] = int(siblings[0]) + 1
				k.position = position + Vector3(0.6 * sx, 0.3, 0)
				get_parent().add_child(k)
				k.home = home
				k.velocity = Vector3(3.0 * sx, 6.0, 0)
		else:
			PropsScript.drop(global_position + Vector3(0, 0.4, 0))
		if int(siblings[0]) <= 0 and on_dead.is_valid():
			on_dead.call()
		queue_free()


# ------------------------------------------------------------------ Twanglet

class Twanglet extends CharacterBody3D:
	var hp := 2
	var on_dead: Callable
	var home := Vector3.ZERO
	var model: Node3D
	var bow: Node3D
	var tip: MeshInstance3D
	var t := 0.0
	var cd := 1.5
	var draw := 0.0
	var flash := 0.0
	var stun := 0.0
	var knock := Vector3.ZERO
	var dead := false
	var takes_dive := true
	var lock_height := 1.2

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 1
		home = global_position
		var cs := CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = 0.45
		sh.height = 1.6
		cs.shape = sh
		cs.position.y = 0.8
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		# a walnut-headed twig fellow with a leaf hat
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.05, 0.06, 0.7, Color("6b4a2b"), Vector3(0.14 * sx, 0.35, 0))
		Toon.ball(model, 0.34, Color("8a5a32"), Vector3(0, 0.9, 0), Vector3(0.9, 1.0, 0.85))
		Toon.ball(model, 0.36, Color("a8743e"), Vector3(0, 1.38, 0), Vector3(1.0, 0.95, 1.0))
		Toon.ball(model, 0.3, Color("4f9a3a"), Vector3(0, 1.72, -0.05), Vector3(1.4, 0.35, 1.2))
		for sx in [-1.0, 1.0]:
			CM.boss_eye(model, Vector3(0.13 * sx, 1.42, 0.3), Vector3(0.25 * sx, 0.1, 1.0), 0.1, 0.1 * 1.25, Color("7a2a8a"), sx)
		Toon.box(model, Vector3(0.16, 0.04, 0.04), Color("161018"), Vector3(0, 1.24, 0.33), Vector3(0, 0, 8), false)
		bow = Node3D.new()
		bow.position = Vector3(0.38, 1.0, 0.25)
		model.add_child(bow)
		Toon.add_mesh(bow, Toon.torus_mesh(0.3, 0.36), Color("c49a63"), Vector3.ZERO, Vector3(0, 0, 90))
		Toon.box(bow, Vector3(0.02, 0.6, 0.02), Color("f4efe2"), Vector3(0, 0, -0.05), Vector3.ZERO, false)
		tip = Toon.ball(bow, 0.1, Color("ff8fd0"), Vector3(0, 0, 0.2), Vector3.ONE, false)
		tip.material_override = Toon.mat(Color("ff8fd0"), false, 2.0)
		tip.visible = false

	func _pok() -> bool:
		var p = Game.target_near(global_position)
		return p != null and is_instance_valid(p) and not p.in_boat and not p.swimming

	func _physics_process(delta: float) -> void:
		if dead:
			return
		t += delta
		cd -= delta
		flash -= delta
		stun -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		velocity.y -= 26.0 * delta
		var move := Vector3.ZERO
		if stun > 0.0:
			draw = 0.0
			tip.visible = false
			model.rotation.z = sin(t * 9.0) * 0.2
		else:
			model.rotation.z = 0.0
			var p = Game.target_near(global_position)
			if _pok() and p.global_position.distance_to(global_position) < 18.0 and global_position.distance_to(home) < 14.0:
				var to: Vector3 = p.global_position - global_position
				to.y = 0
				var dist := to.length()
				model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-6.0 * delta))
				if draw > 0.0:
					# the tell: bow up, glowing tip, a rising twang
					draw -= delta
					tip.visible = int(draw * 12.0) % 2 == 0 or draw < 0.3
					tip.scale = Vector3.ONE * (1.0 + (0.9 - draw))
					if draw <= 0.0:
						tip.visible = false
						cd = randf_range(2.0, 2.8)
						_fire(p)
				elif dist < 4.5:
					# too close for comfort: scurry back
					move = -to.normalized() * 3.2
				elif cd <= 0.0 and Game.can_act():
					draw = 0.9
					Sfx.play_at("crab_snip", global_position, 0.1, 6.0)
			else:
				var back := home - global_position
				back.y = 0
				if back.length() > 1.0:
					move = back.normalized() * 2.0
		if knock.length() > 0.1:
			move = knock
			knock = knock.move_toward(Vector3.ZERO, 26.0 * delta)
		velocity.x = move.x
		velocity.z = move.z
		move_and_slide()
		model.position.y = absf(sin(t * 12.0)) * 0.06 if move.length() > 0.2 else 0.0
		if global_position.y < home.y - 20.0:
			_die()

	func _fire(p: Node3D) -> void:
		var d := Dart.new()
		get_parent().add_child(d)
		var from := global_position + Vector3(0, 1.1, 0) + Vector3(sin(model.rotation.y), 0, cos(model.rotation.y)) * 0.6
		d.global_position = from
		var aim := p.global_position + Vector3(0, 1.0, 0) - from
		d.vel = aim.normalized() * 11.0
		Sfx.play_at("arrow", from, 0.1, 4.0)

	func on_hit(dmg: int, from: Vector3, how: String) -> void:
		if dead:
			return
		var away := global_position - from
		away.y = 0
		knock = away.normalized() * 6.0
		if how == "pound":
			stun = 2.5
			CFX.stun_stars(self, 1.9, 2.5)
		if how == "roll":
			stun = 1.0
			return
		hp -= 99 if how == "bomb" else dmg
		draw = 0.0
		tip.visible = false
		flash = 0.3
		Sfx.play("hit")
		if hp <= 0:
			_die()

	func on_grapple(_from: Vector3) -> void:
		stun = 2.0
		knock = (Game.player.global_position - global_position).normalized() * 8.0
		knock.y = 0

	func _die() -> void:
		if dead:
			return
		dead = true
		remove_from_group("enemy")
		Sfx.play("enemy_die")
		PropsScript.fx_burst(global_position + Vector3(0, 1.0, 0), Color("a8743e"), 12)
		PropsScript.drop(global_position + Vector3(0, 0.4, 0), "arrows" if Game.has("bow") and randf() < 0.5 else "random")
		if on_dead.is_valid():
			on_dead.call()
		queue_free()


## A slow, glowing thorn dart: easy to see, easy to sidestep. A sword swing
## or a roll through it swats it away.
class Dart extends Area3D:
	var vel := Vector3.ZERO
	var life := 3.0

	func _ready() -> void:
		collision_layer = 0
		collision_mask = 0
		monitoring = false
		var m := Toon.ball(self, 0.16, Color("ff8fd0"), Vector3.ZERO, Vector3(0.7, 0.7, 1.6), false)
		m.material_override = Toon.mat(Color("ff8fd0"), false, 2.0)

	func _physics_process(delta: float) -> void:
		life -= delta
		global_position += vel * delta
		if vel.length() > 0.1:
			look_at(global_position + vel, Vector3.UP)
		var p = Game.target_near(global_position)
		if p != null and is_instance_valid(p) and Game.can_act():
			var d: float = global_position.distance_to(p.global_position + Vector3(0, 1.0, 0))
			if d < 0.9:
				if p.state == "attack" or p.state == "spin" or p.state == "roll":
					Sfx.play("blip", 0.0, 3.0)
					Fx.sparks(global_position, Color("ff8fd0"), 4)
				else:
					Game.damage_body(p, 1, global_position)
				queue_free()
				return
		if life <= 0.0:
			queue_free()
