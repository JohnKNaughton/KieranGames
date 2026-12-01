extends RefCounted
## The Moonwell Orrery's two bosses (dungeon_orrery.gd builds them).
##
## SIR PUFFINGTON (mini-boss, R4 Clockwork Pool): a brass wind-up pufferfish,
## Keeper of the Lantern. Loop: bobs after Wren -> PUFFS UP (spikes out, red
## glow, tick-tick-tick: the telegraph) -> rolls in a straight line. If he
## rolls into the wall he's dazed: whack his wind-up key 3 times (sword,
## arrow, bomb or a ground pound). Round 2: faster, and he bounces off the
## wall once before he gets dizzy.
##
## PROFESSOR OCTAVO (boss, R8 The Great Orrery): a vain astronomer octopus
## in a star robe and a monocle, who has been counting the stars "forever".
##  Phase 1: red ring under Wren = a tentacle SLAM is coming. Dodge; the
##           tentacle tip gets stuck in the floor: bonk it (twice in total)
##           and he slumps, dizzy: hit his head 3 times. Every third attack
##           he spins two brass planets low round the arena: JUMP them.
##  Phase 2: HIGH TIDE. He floods the arena and is too slippery to hurt.
##           Ring the Tide Lantern: the water drains, he's stranded and
##           flopping: hit his head 3 times. (Re-floods if you dawdle.)

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const CombatFx = preload("res://scripts/combat_fx.gd")
const PropsScript = preload("res://scripts/props.gd")

const BRASS := Color("d9a84a")
const BRASS_D := Color("9a7230")
const STAR := Color("fff3a0")
const MOON := Color("cfe6ff")
const RED := Color("ff5a4a")
const WATER := Color("2f6fb0")
const MINI_Z := -106.0
const BOSS_Z := -216.0


static func _pl(keep: Node3D) -> Vector3:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return Vector3(0, 0, 0)
	return keep.to_local(p.global_position)


# ====================================================================== mini-boss

class Puffington extends Area3D:
	var keep
	var state := "sleep"     # sleep | float | puff | roll | dazed | gone
	var t := 0.0
	var phase := 1
	var rounds := 2
	var hits := 0
	var bounces := 0
	var flash := 0.0
	var roll_dir := Vector3.FORWARD
	var hint_t := -10.0
	var home := Vector3.ZERO
	var model: Node3D
	var body: MeshInstance3D
	var spikes: Node3D
	var wkey: Node3D
	var stars: Node3D
	var hurt_cd := 0.0

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		home = position
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.7
		cs.shape = sh
		cs.position.y = 1.5
		add_child(cs)
		model = Node3D.new()
		model.position.y = 1.5
		add_child(model)
		body = Toon.ball(model, 1.4, BRASS, Vector3.ZERO, Vector3(1.0, 0.9, 1.1))
		Toon.ball(model, 1.1, Color("f4efe2"), Vector3(0, -0.45, 0.25), Vector3(1.0, 0.6, 1.0))   # cream belly
		# googly eyes + a tiny moustache
		for sx in [-1.0, 1.0]:
			Toon.ball(model, 0.42, Color("fff6e8"), Vector3(0.6 * sx, 0.45, 1.1))
			preload("res://scripts/char_models.gd").boss_eye(model, Vector3(0.6 * sx, 0.45, 1.4), Vector3(0.1 * sx, 0.0, 1.0), 0.22, 0.26, Color("3a8ad0"), sx, Vector2.ZERO)
			Toon.box(model, Vector3(0.5, 0.12, 0.12), Color("2b2f45"), Vector3(0.3 * sx, -0.05, 1.5), Vector3(0, 0, 15 * sx), false)
			# little fins
			Toon.ball(model, 0.4, BRASS_D, Vector3(1.4 * sx, 0, 0.2), Vector3(0.3, 1, 0.8))
		Toon.ball(model, 0.25, Color("c8402a"), Vector3(0, -0.3, 1.45), Vector3(1.2, 0.8, 0.6))   # pouty lips
		Toon.ball(model, 0.5, BRASS_D, Vector3(0, 0.1, -1.55), Vector3(0.4, 1.2, 0.6))         # tail
		spikes = Node3D.new()
		model.add_child(spikes)
		for i in 16:
			var a := i * TAU / 8.0
			var up := -0.6 if i < 8 else 0.5
			var d := Vector3(cos(a), up, sin(a)).normalized()
			var s := Toon.cyl(spikes, 0.0, 0.16, 0.8, Color("fff3e0"), d * 1.45, Vector3.ZERO, false)
			s.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.9 else Vector3.FORWARD) * Basis(Vector3.RIGHT, -PI * 0.5)
		spikes.visible = false
		wkey = Node3D.new()
		wkey.position = Vector3(0, 1.25, -0.4)
		model.add_child(wkey)
		Toon.cyl(wkey, 0.12, 0.12, 0.7, BRASS_D, Vector3(0, 0.3, 0))
		for sx in [-1.0, 1.0]:
			Toon.ball(wkey, 0.42, BRASS, Vector3(0.45 * sx, 0.75, 0), Vector3(1.0, 0.7, 0.25))
		Toon.sign_label(self, "Sir Puffington", Vector3(0, 4.6, 0), 52, Color("ffe0a0"))

	func wake() -> void:
		if state == "sleep":
			_go("float")

	func reset() -> void:
		position = home
		phase = 1
		rounds = 2
		hits = 0
		model.scale = Vector3.ONE
		spikes.visible = false
		var ss: Node = get_node_or_null("StunStars")
		if ss:
			ss.queue_free()
		_go("sleep")

	func _go(s: String) -> void:
		state = s
		t = 0.0

	func _bar() -> void:
		if Game.hud:
			Game.hud.boss_bar("Sir Puffington", (float(rounds - 1) * 3.0 + float(3 - hits)) / 6.0)

	func _process(delta: float) -> void:
		t += delta
		flash -= delta
		hurt_cd -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		var pl: Vector3 = Bosses_pl()
		var to := pl - position
		to.y = 0.0
		var center := Vector3(0, 0, MINI_Z)
		match state:
			"sleep":
				model.position.y = 1.2 + sin(t * 1.5) * 0.15
				wkey.rotation.y += delta * 0.5
			"float":
				var spd := 2.2 if phase == 1 else 3.2
				if to.length() > 2.5:
					position += to.normalized() * spd * delta
				model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-4.0 * delta))
				model.position.y = 1.5 + sin(t * 3.0) * 0.2
				model.scale = model.scale.lerp(Vector3.ONE, 1.0 - exp(-6.0 * delta))
				wkey.rotation.y += delta * 3.0
				if t > (2.4 if phase == 1 else 1.5):
					_go("puff")
					Sfx.play("blip", 0.0, 2.0)
			"puff":
				var tell := 1.1 if phase == 1 else 0.8
				var k := clampf(t / tell, 0.0, 1.0)
				model.scale = Vector3.ONE * (1.0 + 0.6 * k)
				spikes.visible = true
				model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
				body.material_override = Toon.mat(BRASS.lerp(RED, 0.5 + 0.5 * sin(t * 18.0)), true, 0.6)
				if int(t * 4.0) != int((t - delta) * 4.0):
					Sfx.play("blip", 0.05, -2.0)   # tick... tick...
				_contact(2)
				if t >= tell:
					roll_dir = Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
					bounces = 1 if phase == 2 else 0
					_go("roll")
			"roll":
				var rs := 12.0 if phase == 1 else 15.0
				position += roll_dir * rs * delta
				model.rotate_object_local(Vector3.RIGHT, delta * 10.0)
				_contact(2)
				if int(t * 6.0) != int((t - delta) * 6.0):
					Fx.dust(get_parent().to_global(position + Vector3(0, 0.2, 0)), 2, Color("e8e0dc"), 0.5)
				var off := position - center
				off.y = 0.0
				if off.length() > 10.2 or t > 2.0:
					position = center + off.normalized() * minf(off.length(), 10.2)
					_wall_bonk()
			"dazed":
				model.scale = model.scale.lerp(Vector3(1.1, 0.8, 1.1), 1.0 - exp(-8.0 * delta))
				model.position.y = lerpf(model.position.y, 0.9, 1.0 - exp(-6.0 * delta))
				wkey.rotation.y += delta * 0.8
				if t > 4.0:
					var ss: Node = get_node_or_null("StunStars")
					if ss:
						ss.queue_free()
					hits = 0
					_bar()
					Game.hud.toast("Sir Puffington: I'm WOUND UP again! Hah!", 2.0)
					_go("float")
			"gone":
				model.position.y += delta * 3.0
				model.scale = model.scale.lerp(Vector3.ONE * 0.2, 1.0 - exp(-1.5 * delta))
				if t > 3.0:
					queue_free()

	func Bosses_pl() -> Vector3:
		var p = Game.target_near(global_position)
		if p == null or not is_instance_valid(p) or keep == null:
			return position
		return keep.to_local(p.global_position)

	func _contact(dmg: int) -> void:
		var p = Game.target_near(global_position)
		if p == null or not is_instance_valid(p) or hurt_cd > 0.0:
			return
		var gp: Vector3 = get_parent().to_global(position + Vector3(0, 1.0, 0))
		if p.global_position.distance_to(gp) < 2.0 * model.scale.x and Game.can_act():
			hurt_cd = 1.0
			Game.damage_body(p, dmg, gp)

	func _wall_bonk() -> void:
		Sfx.play("explosion", 0.1, -6.0)
		Fx.dust(get_parent().to_global(position + Vector3(0, 0.6, 0)), 8, Color("e8e0dc"), 0.7)
		if Game.rig and Game.rig.cam:
			Fx._shake(Game.rig.cam, 0.15, 0.25)
		if bounces > 0:
			bounces -= 1
			var to := Bosses_pl() - position
			to.y = 0.0
			roll_dir = to.normalized() if to.length() > 0.5 else -roll_dir
			t = 0.0
			Game.hud.toast("BOING! He ricochets off the wall!", 1.5)
			return
		spikes.visible = false
		body.material_override = null
		model.rotation = Vector3(0, model.rotation.y, 0)
		CombatFx.stun_stars(self, 3.4, 4.0)
		Game.hud.toast("CLONK! He's dizzy! Whack that wind-up key!", 2.0)
		_go("dazed")

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		match state:
			"dazed":
				if not how in ["sword", "arrow", "bomb", "pound", "roll"]:
					return
				flash = 0.25
				Sfx.play("hit")
				Fx.sparks(get_parent().to_global(position + Vector3(0, 2.5, 0)), STAR, 6)
				hits += maxi(1, mini(dmg, 2)) if how != "arrow" else 1
				wkey.rotation.y += 2.0
				_bar()
				if hits >= 3:
					Fx.hitstop(0.1)
					rounds -= 1
					hits = 0
					var ss: Node = get_node_or_null("StunStars")
					if ss:
						ss.queue_free()
					if rounds <= 0:
						_beaten()
					else:
						phase = 2
						_bar()
						Game.hud.toast("Sir Puffington: You've UNWOUND me! ...So I'll wind myself TIGHTER! (He's faster now, and he bounces!)", 4.0)
						_go("float")
			"puff", "roll":
				if how == "sword" and Game.now() - hint_t > 3.0:
					hint_t = Game.now()
					Sfx.play("blip")
					Game.hud.toast("BOING! Ow, spikes! Let him roll into a wall first.", 2.0)
			"float":
				if how == "sword" and Game.now() - hint_t > 3.0:
					hint_t = Game.now()
					Sfx.play("blip")
					Game.hud.toast("Clang! Brass is hard. Make him dizzy first!", 2.0)

	func _beaten() -> void:
		CombatFx.finisher(get_parent().to_global(position + Vector3(0, 1.5, 0)), Color("ffe0a0"))
		Fx.explosion(get_parent().to_global(position + Vector3(0, 1.5, 0)), 2.5)
		remove_from_group("enemy")
		collision_layer = 0
		_go("gone")
		keep.on_mini_beaten()


# ====================================================================== boss

## A tentacle tip stuck in the floor after a slam. Bonk it!
class StuckTip extends Area3D:
	var boss
	var life := 3.0

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.0
		cs.shape = sh
		cs.position.y = 0.8
		add_child(cs)
		Toon.cyl(self, 0.35, 0.7, 2.6, Color("8a4ac0"), Vector3(0, 1.3, 0))
		for i in 4:
			var s := Toon.ball(self, 0.18, Color("ffd8f0"), Vector3(0.45, 0.4 + i * 0.5, 0.2), Vector3(0.6, 1, 1), false)
			s.material_override = Toon.mat(Color("ffe08a"), false, 1.6)

	func _process(delta: float) -> void:
		life -= delta
		scale = Vector3.ONE * (1.0 + sin(Game.now() * 14.0) * 0.04)
		if life <= 0.0:
			if boss and is_instance_valid(boss):
				boss.on_tip_gone(self)
			queue_free()

	func on_hit(_dmg: int, _from: Vector3, how: String) -> void:
		if boss and is_instance_valid(boss) and how in ["sword", "arrow", "bomb", "pound", "roll"]:
			boss.on_tip_hit(self)


class Octavo extends Area3D:
	var keep
	var state := "sleep"     # sleep | idle | tell | stuck | sweep_tell | sweep | dizzy | gone
	var t := 0.0
	var phase := 1
	var hits := 0
	var bonks := 0
	var attacks := 0
	var flash := 0.0
	var flooded := false
	var hint_t := -10.0
	var home := Vector3.ZERO
	var target := Vector3.ZERO
	var model: Node3D
	var head: Node3D
	var arms: Array = []
	var slam_arm: Node3D
	var ring: MeshInstance3D
	var planets: Array = []
	var tip
	var water: MeshInstance3D
	var tide_ctl: Node3D
	var sweep_a := 0.0
	var hurt_cd := 0.0

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		home = position
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 2.6
		cs.shape = sh
		cs.position.y = 3.2
		add_child(cs)
		set_meta("cs", cs)
		model = Node3D.new()
		add_child(model)
		head = Node3D.new()
		head.position.y = 3.4
		model.add_child(head)
		var violet := Color("8a4ac0")
		Toon.ball(head, 2.6, violet, Vector3(0, 0.6, -0.3), Vector3(1.0, 1.15, 1.0))
		# star robe collar
		var robe := Toon.cyl(model, 2.4, 3.2, 2.0, Color("2a2a6a"), Vector3(0, 1.0, 0))
		robe.material_override = Toon.mat(Color("2a2a6a"), true, 0.2)
		for i in 9:
			var a := i * TAU / 9.0
			var st := Toon.add_mesh(model, Toon.prism_mesh(Vector3(0.4, 0.4, 0.06)), STAR, Vector3(cos(a) * 2.85, 1.0 + (i % 2) * 0.5, sin(a) * 2.85), Vector3(0, -rad_to_deg(a) + 90, 0), false)
			st.material_override = Toon.mat(STAR, false, 1.6)
		for sx in [-1.0, 1.0]:
			Toon.ball(head, 0.6, Color("fff6e8"), Vector3(0.95 * sx, 0.9, 2.0))
			preload("res://scripts/char_models.gd").boss_eye(head, Vector3(0.95 * sx, 0.9, 2.5), Vector3(0.12 * sx, -0.1, 1.0), 0.32, 0.4, Color("ffb02e"), sx, Vector2.ZERO)
			Toon.box(head, Vector3(0.9, 0.16, 0.16), Color("2b1640"), Vector3(0.95 * sx, 1.75, 2.15), Vector3(0, 0, -12 * sx), false)
		# the monocle (left eye) on a little chain
		Toon.add_mesh(head, Toon.torus_mesh(0.62, 0.78), BRASS, Vector3(-0.95, 0.9, 2.62), Vector3(90, 0, 0), false)
		Toon.box(head, Vector3(0.05, 1.2, 0.05), BRASS, Vector3(-1.5, 0.2, 2.4), Vector3(0, 0, 20), false)
		# a tiny astronomer's cap
		Toon.cyl(head, 0.0, 0.9, 1.6, Color("2a2a6a"), Vector3(0.3, 3.4, -0.4), Vector3(0, 0, -15))
		var tipstar := Toon.add_mesh(head, Toon.prism_mesh(Vector3(0.5, 0.5, 0.1)), STAR, Vector3(0.75, 4.25, -0.4), Vector3.ZERO, false)
		tipstar.material_override = Toon.mat(STAR, false, 2.0)
		Toon.ball(head, 0.4, Color("5a2a80"), Vector3(0, -0.2, 2.3), Vector3(1.2, 0.6, 0.6))   # mouth
		# curly tentacles round the base
		for i in 6:
			var a := i * TAU / 6.0 + 0.3
			var arm := Node3D.new()
			arm.position = Vector3(cos(a) * 2.4, 0.4, sin(a) * 2.4)
			arm.rotation.y = -a + PI * 0.5
			model.add_child(arm)
			for j in 4:
				Toon.ball(arm, 0.55 - j * 0.1, violet.lightened(0.05 * j), Vector3(0, 0.05 * j, 0.6 + j * 0.75))
			arms.append(arm)
		slam_arm = Node3D.new()
		add_child(slam_arm)
		Toon.cyl(slam_arm, 0.5, 0.8, 3.0, violet, Vector3(0, 1.5, 0))
		Toon.ball(slam_arm, 0.8, violet.lightened(0.1), Vector3(0, 3.2, 0))
		slam_arm.visible = false
		ring = Toon.add_mesh(self, Toon.torus_mesh(2.0, 2.4), RED, Vector3.ZERO, Vector3.ZERO, false)
		ring.material_override = Toon.mat(RED, false, 1.6)
		ring.visible = false
		for i in 2:
			var pn := Node3D.new()
			add_child(pn)
			var col: Color = [Color("e0453a"), Color("5fb8ff")][i]
			var b := Toon.ball(pn, 1.0, col, Vector3.ZERO)
			b.material_override = Toon.mat(col, true, 0.5)
			Toon.add_mesh(pn, Toon.torus_mesh(1.3, 1.6), BRASS, Vector3.ZERO, Vector3(20, 0, 0), false)
			pn.visible = false
			planets.append(pn)
		water = Toon.cyl(self, 16.6, 16.6, 0.2, WATER, Vector3(0, -0.3, BOSS_Z - position.z), Vector3.ZERO, false, 32)
		water.material_override = Toon.mat(WATER.lightened(0.2), false, 0.5)
		water.transparency = 0.35
		water.visible = false
		tide_ctl = ArenaTide.new()
		tide_ctl.boss = self
		tide_ctl.position = Vector3(0, 0, BOSS_Z - position.z)
		add_child(tide_ctl)
		Toon.sign_label(self, "Professor Octavo", Vector3(0, 9.4, 0), 60, Color("e0c8ff"))

	func wake() -> void:
		if state == "sleep":
			_bar()
			_go("idle")

	func reset() -> void:
		phase = 1
		hits = 0
		bonks = 0
		attacks = 0
		_set_flood(false)
		_clear_tip()
		ring.visible = false
		slam_arm.visible = false
		for pn in planets:
			(pn as Node3D).visible = false
		head.position.y = 3.4
		_go("sleep")

	func _go(s: String) -> void:
		state = s
		t = 0.0

	func _bar() -> void:
		if Game.hud:
			Game.hud.boss_bar("Professor Octavo", (float(2 - phase) * 3.0 + float(3 - hits)) / 6.0)

	func _plv() -> Vector3:
		var p = Game.target_near(global_position)
		if p == null or not is_instance_valid(p) or keep == null:
			return Vector3(0, 0, BOSS_Z)
		return keep.to_local(p.global_position)

	func _process(delta: float) -> void:
		t += delta
		flash -= delta
		hurt_cd -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		for i in arms.size():
			(arms[i] as Node3D).rotation.x = sin(Game.now() * 2.0 + i) * 0.25
		var pl := _plv()
		var to := pl - position
		to.y = 0.0
		if state != "dizzy" and state != "gone":
			model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-2.0 * delta))
			head.position.y = lerpf(head.position.y, 3.4 + sin(Game.now() * 1.5) * 0.2, 1.0 - exp(-4.0 * delta))
		if flooded and Game.now() - hint_t > 10.0 and state != "dizzy":
			hint_t = Game.now()
			Game.hud.toast("He's too slippery while the arena's flooded! Ring the Tide Lantern (%s)!" % Game.btn("item"), 3.5)
		match state:
			"sleep":
				pass
			"idle":
				if t > (1.8 if phase == 1 else 1.1):
					attacks += 1
					if attacks % 3 == 0:
						_go("sweep_tell")
						for pn in planets:
							(pn as Node3D).visible = true
						Game.hud.toast("Professor Octavo: ORBIT TIME! Wheeee! (Jump the planets!)", 2.0)
					else:
						target = Vector3(pl.x, 0.0, pl.z)
						var off := target - Vector3(0, 0, BOSS_Z)
						if off.length() > 14.5:
							target = Vector3(0, 0, BOSS_Z) + off.normalized() * 14.5
						ring.position = target - position + Vector3(0, 0.08, 0)
						ring.visible = true
						slam_arm.visible = true
						_go("tell")
						Sfx.play("blip", 0.0, -1.0)
			"tell":
				var tell := 1.1 if phase == 1 else 0.8
				var k := clampf(t / tell, 0.0, 1.0)
				slam_arm.position = target - position + Vector3(0, 6.0 - k * 1.5, 0)
				ring.scale = Vector3.ONE * (1.25 - 0.25 * k)
				if t >= tell:
					_slam()
			"stuck":
				if tip == null or not is_instance_valid(tip):
					_go("idle")
			"sweep_tell":
				sweep_a = 0.0
				_place_planets(lerpf(3.0, 0.6, clampf(t / 1.0, 0.0, 1.0)))
				if t >= 1.0:
					_go("sweep")
			"sweep":
				var dur := 3.0 if phase == 1 else 2.4
				sweep_a = (t / dur) * TAU
				_place_planets(0.6)
				_planet_hit()
				if t >= dur:
					for pn in planets:
						(pn as Node3D).visible = false
					_go("idle")
			"dizzy":
				head.position.y = lerpf(head.position.y, 1.3, 1.0 - exp(-6.0 * delta))
				var limit := 5.0 if phase == 1 else 6.5
				if t > limit:
					var ss: Node = get_node_or_null("StunStars")
					if ss:
						ss.queue_free()
					hits = 0
					bonks = 0
					_bar()
					if phase == 2:
						_set_flood(true)
						Game.hud.toast("Professor Octavo: HIGH TIDE, AGAIN! Splish-splosh!", 2.5)
					else:
						Game.hud.toast("Professor Octavo: Ahem. Where was I? Ah yes: SMASHING.", 2.0)
					_go("idle")
			"gone":
				model.position.y -= delta * 2.0
				if t > 3.0:
					queue_free()

	func _place_planets(h: float) -> void:
		for i in planets.size():
			var a := sweep_a + i * PI
			var pn: Node3D = planets[i]
			pn.position = Vector3(cos(a) * 8.0, h + 0.4, BOSS_Z + sin(a) * 8.0) - position
			pn.rotation.y += 0.1

	func _planet_hit() -> void:
		var pl := _plv()
		if hurt_cd > 0.0 or not Game.can_act():
			return
		for pn in planets:
			var pp: Vector3 = (pn as Node3D).position + position
			if Vector2(pl.x - pp.x, pl.z - pp.z).length() < 1.6 and pl.y < 1.1:
				hurt_cd = 1.2
				Game.damage_body(Game.target_near(global_position), 2, keep.to_global(pp))
				return

	func _slam() -> void:
		ring.visible = false
		slam_arm.visible = false
		var gp: Vector3 = keep.to_global(target)
		Sfx.play("explosion", 0.1, -5.0)
		Fx.dust(gp, 10, Color("e8e0dc"), 0.8)
		Fx.impact(gp + Vector3(0, 0.3, 0), Color(1, 1, 0.9), 1.6)
		if Game.rig and Game.rig.cam:
			Fx._shake(Game.rig.cam, 0.2, 0.3)
		var pl := _plv()
		if Vector2(pl.x - target.x, pl.z - target.z).length() < 2.4 and Game.can_act() and hurt_cd <= 0.0:
			hurt_cd = 1.0
			Game.damage_body(Game.target_near(global_position), 2, gp)
		_clear_tip()
		tip = StuckTip.new()
		tip.boss = self
		tip.life = 3.0 if phase == 1 else 2.4
		tip.position = target
		get_parent().add_child(tip)
		_go("stuck")

	func _clear_tip() -> void:
		if tip != null and is_instance_valid(tip):
			tip.queue_free()
		tip = null

	func on_tip_gone(_tp) -> void:
		tip = null

	func on_tip_hit(tp) -> void:
		if state != "stuck":
			return
		if flooded:
			Sfx.play("blip")
			Fx.dust(tp.global_position + Vector3(0, 1, 0), 4, MOON, 0.5)
			Game.hud.toast("Squelch! Too slippery in the water. Drain it with the Tide Lantern!", 2.0)
			return
		bonks += 1
		Sfx.play("hit")
		Fx.sparks(tp.global_position + Vector3(0, 1.2, 0), STAR, 8)
		_clear_tip()
		if bonks >= 2:
			bonks = 0
			_daze("YOWCH! My SUCKERS! He slumps, seeing stars. Hit his head!")
		else:
			Game.hud.toast("Professor Octavo: OW! That's my COUNTING tentacle!", 2.0)
			_go("idle")

	func _daze(msg: String) -> void:
		ring.visible = false
		slam_arm.visible = false
		for pn in planets:
			(pn as Node3D).visible = false
		_clear_tip()
		CombatFx.stun_stars(self, 6.0, 6.0 if phase == 1 else 7.0)
		Game.hud.toast(msg, 2.5)
		_go("dizzy")

	## Phase 2: the arena floods (he's slippery) until the Tide Lantern drains it.
	func _set_flood(v: bool) -> void:
		flooded = v
		water.visible = true
		var tw := water.create_tween()
		tw.tween_property(water, "position:y", 0.45 if v else -0.3, 1.2)
		if not v:
			tw.tween_callback(func(): water.visible = false)
		Sfx.play("splash", 0.0, 3.0)

	func on_lantern() -> void:
		if not flooded or state == "gone" or state == "sleep":
			return
		_set_flood(false)
		_daze("The tide drains away... and Professor Octavo flops about, stranded! Hit his head!")

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		if state != "dizzy":
			if how == "sword" and Game.now() - hint_t > 3.0 and not flooded:
				hint_t = Game.now()
				Sfx.play("blip")
				Game.hud.toast("Boing! His head's way too bouncy right now. Bonk a stuck tentacle first!", 2.0)
			return
		if not how in ["sword", "arrow", "bomb", "pound", "roll"]:
			return
		flash = 0.25
		Sfx.play("hit")
		Fx.sparks(get_parent().to_global(position + Vector3(0, 2.0, 1.0)), STAR, 8)
		hits += 1 if how == "arrow" else maxi(1, mini(dmg, 2))
		_bar()
		if hits < 3:
			return
		Fx.hitstop(0.12)
		hits = 0
		var ss: Node = get_node_or_null("StunStars")
		if ss:
			ss.queue_free()
		if phase == 1:
			phase = 2
			attacks = 0
			_bar()
			_set_flood(true)
			keep.on_boss_phase2()
			_go("idle")
		else:
			_beaten()

	func _beaten() -> void:
		CombatFx.finisher(get_parent().to_global(position + Vector3(0, 2.5, 0)), Color("e0c8ff"))
		Fx.explosion(get_parent().to_global(position + Vector3(0, 2.5, 0)), 3.5)
		remove_from_group("enemy")
		collision_layer = 0
		_set_flood(false)
		_clear_tip()
		for pn in planets:
			(pn as Node3D).visible = false
		if is_instance_valid(tide_ctl):
			tide_ctl.queue_free()
		_go("gone")
		keep.on_boss_beaten()


## The arena counts as a tide basin, so the Tide Lantern can drain it.
class ArenaTide extends Node3D:
	var boss

	func _ready() -> void:
		add_to_group("tide_basin")

	func toggle_tide() -> void:
		if boss and is_instance_valid(boss):
			if boss.flooded:
				boss.on_lantern()
			elif Game.hud:
				Game.hud.toast("The arena's already dry. The little moon shrugs.", 1.5)
