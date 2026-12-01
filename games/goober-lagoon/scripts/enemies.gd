extends RefCounted
## Enemies: Snapjack crabs (land; overworld ones come in goober flavours, see
## enemy_goobers.gd), Gloomgulls (sea, dive at the boat),
## Puffgusts + Shellbrutes (Galecrag), Snapbulbs + Puffcaps (Thornwood).

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")


static func crab(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Crab:
	var c := Crab.new()
	c.on_dead = on_dead
	c.position = pos
	parent.add_child(c)
	return c


static func gull(parent: Node, pos: Vector3) -> Gull:
	var g := Gull.new()
	parent.add_child(g)
	g.global_position = pos
	return g


class Crab extends CharacterBody3D:
	var hp := 3
	var home := Vector3.ZERO
	var on_dead: Callable
	var cd := 0.0
	var flash := 0.0
	var lunge := 0.0
	var knock := Vector3.ZERO
	var model: Node3D
	var claw_l: Node3D
	var claw_r: Node3D
	var t := 0.0
	var wander := Vector3.ZERO
	var wander_t := 0.0
	var alerted := false
	var stun := 0.0
	var takes_dive := true
	# goober variety (enemy_goobers.gd): classic | hopper | roller | shy. Same
	# difficulty for all: same HP, same snip, same tell. Set before add_child to force one.
	var flavour := ""
	var look := {}
	var spin: Node3D = null      # the roller's tumble pivot
	var hop_cd := 0.0
	var rolling := false

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 1
		home = global_position
		if flavour == "":
			# dungeons keep the classic Snapjack; so do bare test spawns under main
			if Game.in_dungeon(global_position) or get_parent() == Game.main:
				flavour = "classic"
			else:
				look = preload("res://scripts/enemy_goobers.gd").pick_crab(global_position)
				flavour = str(look["flavour"])
		if look.is_empty():
			look = {"flavour": flavour, "shell": Color("e0533a"), "size": 1.0}
		look["flavour"] = flavour
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.6
		cs.shape = sh
		cs.position.y = 0.6
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		var rig: Dictionary = preload("res://scripts/enemy_goobers.gd").crab_model(model, look)   # classic = char_models.enemy_crab
		claw_l = rig["claw_l"]
		claw_r = rig["claw_r"]
		spin = rig["spin"]
		model.scale = Vector3.ONE * float(look.get("size", 1.0))

	func _physics_process(delta: float) -> void:
		t += delta
		cd -= delta
		flash -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		velocity.y -= 26.0 * delta
		var p = Game.target_near(global_position)
		var move := Vector3.ZERO
		stun -= delta
		if knock.length() > 0.1:
			velocity.x = knock.x
			velocity.z = knock.z
			knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
		elif stun > 0.0:
			# dizzy: legs up wobble, no attacks
			velocity.x = 0.0
			velocity.z = 0.0
			model.rotation.z = sin(t * 9.0) * 0.25
		else:
			model.rotation.z = 0.0
			var to_p := Vector3.ZERO
			var dist := 999.0
			if p and not p.in_boat and not p.swimming:
				to_p = p.global_position - global_position
				to_p.y = 0
				dist = to_p.length()
			if dist < 11.0 and global_position.distance_to(home) < 16.0:
				if not alerted:
					alerted = true
					Sfx.play_at("enemy_alert", global_position + Vector3(0, 1, 0), 0.05, -4.0)
				move = to_p.normalized() * (3.4 if dist > 1.9 else 0.0)
				move = _flavour_move(move, to_p, dist, p, delta)
				if dist < 2.2 and cd <= 0.0 and lunge <= 0.0 and Game.can_act():
					# telegraph: rear back with claws wide (0.4 s), then snap forward
					cd = 1.6
					lunge = 0.62
					Sfx.play_at("crab_snip", global_position, 0.1, -2.0)
				if lunge > 0.0:
					lunge -= delta
					if lunge > 0.22:
						move = Vector3.ZERO
						model.position.z = lerpf(model.position.z, -0.25, 1.0 - exp(-14.0 * delta))
					else:
						move = to_p.normalized() * 4.0
						model.position.z = lerpf(model.position.z, 0.2, 1.0 - exp(-20.0 * delta))
					if lunge <= 0.16 and lunge + delta > 0.16 and dist < 2.4:
						Game.damage_body(p, 1, global_position)
				else:
					model.position.z = lerpf(model.position.z, 0.0, 1.0 - exp(-10.0 * delta))
			else:
				alerted = false
				wander_t -= delta
				if wander_t <= 0.0:
					wander_t = randf_range(1.5, 3.5)
					wander = (home - global_position) * 0.3 + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))
					wander.y = 0
				move = wander.normalized() * 1.6 if wander.length() > 0.5 else Vector3.ZERO
				rolling = false
				if flavour == "hopper":
					move = _hop(move, 1.0, delta)
			velocity.x = move.x
			velocity.z = move.z
			if move.length() > 0.1:
				model.rotation.y = lerp_angle(model.rotation.y, atan2(move.x, move.z), 1.0 - exp(-8.0 * delta))
		move_and_slide()
		var snap_amt := sin(t * 3.0) * 0.1
		if lunge > 0.22:
			snap_amt = 0.9 + sin(t * 30.0) * 0.08   # claws spread wide: the tell
			claw_l.position.y = 0.85
			claw_r.position.y = 0.85
		elif lunge > 0.0:
			snap_amt = -0.3
			claw_l.position.y = 0.6
			claw_r.position.y = 0.6
		claw_l.rotation.y = snap_amt
		claw_r.rotation.y = -snap_amt
		if flavour == "hopper":
			# boing: squash on the ground, stretch in the air
			var sz := float(look.get("size", 1.0))
			var air := not is_on_floor()
			model.scale = model.scale.lerp(Vector3(sz * (0.92 if air else 1.08), sz * (1.15 if air else 0.86), sz * (0.92 if air else 1.08)), 1.0 - exp(-14.0 * delta))
			model.position.y = 0.0
		else:
			model.position.y = absf(sin(t * 10.0)) * 0.05 if move.length() > 0.1 else 0.0
		if spin != null:
			# the roller tumbles while it rolls, and uncurls to fight
			if rolling and move.length() > 0.1:
				spin.rotation.x += move.length() / 0.6 * delta
			else:
				spin.rotation.x = lerp_angle(spin.rotation.x, 0.0, 1.0 - exp(-10.0 * delta))
		if global_position.y < -3.0:
			queue_free()

	## Flavour twists on the chase (same speed budget, same snip as the classic).
	func _flavour_move(move: Vector3, to_p: Vector3, dist: float, p, delta: float) -> Vector3:
		rolling = false
		if lunge > 0.0:
			return move
		match flavour:
			"hopper":
				return _hop(move, 1.25, delta)
			"roller":
				# curled up and rolling while it closes in; uncurls in snipping range
				if dist > 3.0:
					rolling = true
					return move * 1.3
			"shy":
				# Peekjack: eep! scuttles off while you look its way, creeps in when you don't
				var pm = p.get("model") if p != null else null
				if pm is Node3D and dist > 2.0:
					var ry: float = (pm as Node3D).global_rotation.y
					var f := Vector3(sin(ry), 0.0, cos(ry))
					if f.dot(-to_p.normalized()) > 0.45:
						return -to_p.normalized() * 2.8
				return move * 0.9
		return move

	## Boingjack: moves in little hops (only travels while airborne).
	func _hop(move: Vector3, k: float, delta: float) -> Vector3:
		hop_cd -= delta
		if is_on_floor():
			if move.length() > 0.1 and hop_cd <= 0.0:
				hop_cd = 0.5
				velocity.y = 6.0
				return move * 1.4 * k
			return Vector3.ZERO
		return move * 1.4 * k

	func on_hit(dmg: int, from: Vector3, how: String) -> void:
		rolling = false
		var away := global_position - from
		away.y = 0
		knock = away.normalized() * (12.0 if how == "roll" else 8.0)
		velocity.y = 4.0
		if how == "roll":
			return
		if how == "pound":
			stun = 2.2
			knock = away.normalized() * 3.0
			preload("res://scripts/combat_fx.gd").stun_stars(self, 1.3, 2.2)
		hp -= dmg
		flash = 0.3
		lunge = 0.0   # a hit interrupts the wind-up
		cd = maxf(cd, 0.6)
		Sfx.play("hit")
		Sfx.play_at("crab_hurt", global_position, 0.12, -4.0)
		if hp <= 0:
			Sfx.play("enemy_die")
			PropsScript.fx_burst(global_position + Vector3(0, 0.6, 0), Color("e0533a"), 10)
			PropsScript.drop(global_position + Vector3(0, 0.4, 0))
			if on_dead.is_valid():
				on_dead.call()
			queue_free()


class Gull extends Area3D:
	var state := "circle"
	var t := 0.0
	var angle := 0.0
	var dive_from := Vector3.ZERO
	var dive_to := Vector3.ZERO
	var wing_l: Node3D
	var wing_r: Node3D
	var model: Node3D
	var life := 60.0

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.9
		cs.shape = sh
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		var rig: Dictionary = preload("res://scripts/char_models.gd").enemy_gull(model)   # model agent
		wing_l = rig["wing_l"]
		wing_r = rig["wing_r"]
		angle = randf() * TAU
		preload("res://scripts/enemy_goobers.gd").dress_gull(model, Vector3(randf() * 997.0, 0.0, randf() * 991.0))   # goober variety: a random hat + size (placed after _ready)

	func _process(delta: float) -> void:
		t += delta
		life -= delta
		var flap := sin(t * 10.0) * 0.6
		wing_l.rotation.z = flap
		wing_r.rotation.z = -flap
		var p = Game.target_near(global_position)
		if p == null or life <= 0.0 or global_position.distance_to(p.global_position) > 140.0:
			queue_free()
			return
		var center: Vector3 = p.global_position
		var prev := global_position
		match state:
			"circle":
				angle += delta * 0.9
				var want := center + Vector3(cos(angle) * 11.0, 7.0 + sin(t) * 1.0, sin(angle) * 11.0)
				global_position = global_position.lerp(want, 1.0 - exp(-2.0 * delta))
				if t > 3.0 and randf() < delta * 0.4:
					state = "dive"
					Sfx.play_at("gull_screech", global_position, 0.1, -2.0)
					t = 0.0
					dive_from = global_position
					dive_to = center + Vector3(0, 1.2, 0)
			"dive":
				var k := clampf(t / 1.1, 0.0, 1.0)
				global_position = dive_from.lerp(dive_to, k)
				if Game.can_act() and global_position.distance_to(p.global_position + Vector3(0, 1.0, 0)) < 1.8:
					Game.damage_body(p, 1, global_position)
					state = "climb"
					t = 0.0
				elif k >= 1.0:
					state = "climb"
					t = 0.0
			"climb":
				global_position += Vector3(0, 6.0, 0) * delta + (global_position - center).normalized() * 6.0 * delta
				if t > 1.2:
					state = "circle"
					t = 0.0
		var v := global_position - prev
		if v.length() > 0.001:
			model.rotation.y = atan2(v.x, v.z)

	func on_hit(_dmg: int, _from: Vector3, _how: String) -> void:
		Sfx.play("enemy_die", 0.08, 1.0)
		Sfx.play("glass")
		PropsScript.fx_burst(global_position, Color("e9e4f2"), 10)
		Game.add_glass(3)
		Game.hud.toast("Gloomgull down! +3 {cur}")
		queue_free()


static func puffgust(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Puffgust:
	var p := Puffgust.new()
	p.on_dead = on_dead
	p.position = pos
	parent.add_child(p)
	return p


static func shellbrute(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Shellbrute:
	var s := Shellbrute.new()
	s.on_dead = on_dead
	s.position = pos
	parent.add_child(s)
	return s


## Puffgust: a grumpy little Gloam cloud that drifts at you and bumps you.
## One hit (sword, arrow, or a yank from the Claw Glove) pops it.
class Puffgust extends Area3D:
	var on_dead: Callable
	var t := 0.0
	var home := Vector3.ZERO
	var cd := 0.0
	var model: Node3D
	var popped := false

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		home = position
		t = randf() * 5.0
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.85
		cs.shape = sh
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		preload("res://scripts/char_models.gd").enemy_puffgust(model)   # model agent

	func _process(delta: float) -> void:
		t += delta
		cd -= delta
		model.position.y = sin(t * 2.5) * 0.25
		model.scale = Vector3.ONE * (1.0 + sin(t * 4.0) * 0.06)
		var p = Game.target_near(global_position)
		if p == null or popped:
			return
		var target: Vector3 = p.global_position + Vector3(0, 1.1, 0)
		var d := target - global_position
		var parent_home: Vector3 = get_parent().to_global(home)
		if d.length() < 12.0 and not p.in_boat and global_position.distance_to(parent_home) < 14.0:
			global_position += d.normalized() * 2.6 * delta
			model.rotation.y = atan2(d.x, d.z)
			if d.length() < 1.3 and cd <= 0.0 and Game.can_act():
				cd = 1.5
				Game.damage_body(p, 1, global_position)
				global_position -= d.normalized() * 2.5
		else:
			global_position = global_position.lerp(parent_home, 1.0 - exp(-0.8 * delta))

	func on_hit(_dmg: int, _from: Vector3, _how: String) -> void:
		pop()

	func on_grapple(_from: Vector3) -> void:
		pop()

	func pop() -> void:
		if popped:
			return
		popped = true
		Sfx.play("enemy_die", 0.08, 2.0)
		PropsScript.fx_burst(global_position, Color("8a7fc0"), 10)
		PropsScript.drop(global_position - Vector3(0, 0.8, 0))
		if on_dead.is_valid():
			on_dead.call()
		queue_free()


## Shellbrute: a stubborn armored beetle-crab. Blades and arrows clang off its
## shell from the front. Roll into it, or yank it with the Claw Glove, to flip
## it over, then bonk the soft belly. (Hits from behind work too.)
class Shellbrute extends CharacterBody3D:
	var hp := 4
	var on_dead: Callable
	var home := Vector3.ZERO
	var flipped := 0.0
	var cd := 0.0
	var flash := 0.0
	var clang_t := 0.0
	var knock := Vector3.ZERO
	var model: Node3D
	var t := 0.0
	var wind := 0.0      # >0: rearing up before the slam (the tell)
	var takes_dive := true

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 1
		home = global_position
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.9
		cs.shape = sh
		cs.position.y = 0.9
		add_child(cs)
		model = Node3D.new()
		model.position.y = 0.0
		add_child(model)
		preload("res://scripts/char_models.gd").enemy_shellbrute(model)   # model agent

	func _physics_process(delta: float) -> void:
		t += delta
		cd -= delta
		flash -= delta
		clang_t -= delta
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		velocity.y -= 26.0 * delta
		var p = Game.target_near(global_position)
		var move := Vector3.ZERO
		if flipped > 0.0:
			flipped -= delta
			model.rotation.z = lerp_angle(model.rotation.z, PI, 1.0 - exp(-12.0 * delta))
			model.position.y = 1.9 + sin(t * 20.0) * 0.04
			if flipped <= 0.0:
				Game.hud.toast("The Shellbrute flops back over. Hmph.")
		else:
			model.rotation.z = lerp_angle(model.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))
			model.position.y = 0.0
			if p and not p.in_boat:
				var to_p: Vector3 = p.global_position - global_position
				to_p.y = 0
				var dist := to_p.length()
				if dist < 12.0 and global_position.distance_to(home) < 14.0:
					move = to_p.normalized() * (2.2 if dist > 1.9 else 0.0)
					model.rotation.y = lerp_angle(model.rotation.y, atan2(to_p.x, to_p.z), 1.0 - exp(-3.0 * delta))
					if dist < 2.3 and cd <= 0.0 and wind <= 0.0 and Game.can_act():
						# telegraph: rear up and grunt, then slam 0.55 s later
						wind = 0.55
						Sfx.play_at("brute_grunt", global_position, 0.08)
				if wind > 0.0:
					wind -= delta
					move = Vector3.ZERO
					model.position.y = 0.5 * sin(clampf(1.0 - wind / 0.55, 0.0, 1.0) * PI * 0.5)
					model.rotation.x = -0.35 * (1.0 - wind / 0.55)
					if wind <= 0.0:
						cd = 1.8
						model.rotation.x = 0.0
						preload("res://scripts/fx.gd").dust(global_position + to_p.normalized() * 1.2, 6, Color("8a7f64"), 0.5)
						if dist < 2.8 and Game.can_act():
							Game.damage_body(p, 2, global_position)
		if knock.length() > 0.1:
			move = knock
			knock = knock.move_toward(Vector3.ZERO, 30.0 * delta)
		velocity.x = move.x
		velocity.z = move.z
		move_and_slide()
		if global_position.y < home.y - 20.0:
			_die()

	func flip() -> void:
		wind = 0.0
		if flipped <= 0.0:
			Sfx.play("hit", 0.0, -2.0)
			Game.hud.toast("Flipped! Its belly is wide open!")
		flipped = 4.0

	func on_grapple(_from: Vector3) -> void:
		flip()

	func on_hit(dmg: int, from: Vector3, how: String) -> void:
		var away := global_position - from
		away.y = 0
		if how == "roll" or how == "pound" or how == "dive":
			flip()
			wind = 0.0
			model.rotation.x = 0.0
			return
		if how == "bomb":
			wind = 0.0
			model.rotation.x = 0.0
			flip()
			knock = away.normalized() * 6.0
			hp -= 2
			flash = 0.3
			Sfx.play("hit")
			if hp <= 0:
				_die()
			return
		var f := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
		var behind := f.dot(-away.normalized()) < -0.3
		if flipped <= 0.0 and not behind:
			if clang_t <= 0.0:
				clang_t = 2.0
				Sfx.play("blip")
				Game.hud.toast("CLANG! Its shell is too tough. Roll into it to flip it over!")
			return
		knock = away.normalized() * 4.0
		hp -= dmg
		flash = 0.3
		Sfx.play("hit")
		Sfx.play_at("brute_hurt", global_position, 0.1, -3.0)
		if hp <= 0:
			_die()

	func _die() -> void:
		if hp < -50:
			return
		hp = -99
		Sfx.play("enemy_die")
		PropsScript.fx_burst(global_position + Vector3(0, 0.8, 0), Color("3d4a6b"), 12)
		PropsScript.drop(global_position + Vector3(0, 0.4, 0))
		if on_dead.is_valid():
			on_dead.call()
		queue_free()


static func snapbulb(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Snapbulb:
	var s := Snapbulb.new()
	s.on_dead = on_dead
	s.position = pos
	parent.add_child(s)
	return s


static func puffcap(parent: Node, pos: Vector3, on_dead: Callable = Callable()) -> Puffcap:
	var s := Puffcap.new()
	s.on_dead = on_dead
	s.position = pos
	parent.add_child(s)
	return s


## Snapbulb: a bramble-pod that hides underground (just a leafy tuft and two
## suspicious eyes). When Wren gets close it bursts up, rears back... and
## SNAPS. Only hittable while it's up. A bomb blasts it out of the ground.
class Snapbulb extends Area3D:
	var on_dead: Callable
	var hp := 2
	var state := "hide"      # hide | rise | snap | up | sink
	var t := 0.0
	var flash := 0.0
	var model: Node3D
	var jaw_t: Node3D
	var jaw_b: Node3D
	var tuft: Node3D
	var dead := false
	var lock_height := 0.6

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		monitoring = false
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 0.9
		cs.shape = sh
		cs.position.y = 0.9
		add_child(cs)
		tuft = Node3D.new()
		add_child(tuft)
		for i in 5:
			var a := i * TAU / 5.0
			Toon.ball(tuft, 0.25, Color("3d6b2c"), Vector3(cos(a) * 0.35, 0.1, sin(a) * 0.35), Vector3(1.3, 0.4, 0.6))
		for sx in [-1.0, 1.0]:
			var e := Toon.ball(tuft, 0.08, Color("ffe04a"), Vector3(0.12 * sx, 0.18, 0.3), Vector3.ONE, false)
			e.material_override = Toon.mat(Color("ffe04a"), false, 1.5)
		model = Node3D.new()
		add_child(model)
		var g := Color("5a8a3a")
		Toon.cyl(model, 0.18, 0.25, 1.2, g.darkened(0.2), Vector3(0, 0.6, 0))
		for i in 4:
			Toon.cyl(model, 0.0, 0.06, 0.3, Color("2b3a22"), Vector3(0.2 if i % 2 == 0 else -0.2, 0.3 + i * 0.22, 0), Vector3(0, 0, 90 if i % 2 == 0 else -90), false)
		var head := Node3D.new()
		head.position = Vector3(0, 1.35, 0)
		model.add_child(head)
		jaw_t = Node3D.new()
		head.add_child(jaw_t)
		jaw_b = Node3D.new()
		head.add_child(jaw_b)
		Toon.ball(jaw_t, 0.55, Color("c8324a"), Vector3(0, 0.18, 0.2), Vector3(1.0, 0.55, 1.1))
		Toon.ball(jaw_b, 0.5, Color("a8243a"), Vector3(0, -0.16, 0.2), Vector3(1.0, 0.45, 1.05))
		for i in 2:
			var x := -0.16 + i * 0.32
			Toon.ball(jaw_t, 0.09, Color("f4efe2"), Vector3(x, -0.02, 0.58), Vector3(1.0, 0.9, 0.8), false)   # two goofy buck nubs (model agent)
		for sx in [-1.0, 1.0]:
			preload("res://scripts/char_models.gd").boss_eye(jaw_t, Vector3(0.22 * sx, 0.47, 0.5), Vector3(0.3 * sx, 0.7, 1.0), 0.12, 0.14, Color("f2c230"), sx, Vector2.ZERO, Color("c8324a"))   # model agent
		model.scale = Vector3(1, 0.01, 1)
		model.visible = false

	func _go(s: String) -> void:
		state = s
		t = 0.0

	func _process(delta: float) -> void:
		t += delta
		flash -= delta
		if dead:
			return
		var p = Game.target_near(global_position)
		var to := Vector3.ZERO
		var d := 99.0
		if p and not p.in_boat:
			to = p.global_position - global_position
			to.y = 0
			d = to.length()
		if d < 8.0 and state != "hide":
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
		var vis := flash <= 0.0 or int(flash * 20.0) % 2 == 0
		match state:
			"hide":
				tuft.visible = true
				model.visible = false
				tuft.position.y = sin(t * 3.0) * 0.03
				if d < 4.5 and t > 0.8 and Game.can_act():
					Sfx.play("plant_chomp", 0.1, -4.0)
					Sfx.play_at("plant_hiss", global_position, 0.1, -3.0)
					_go("rise")
			"rise":
				model.visible = vis
				tuft.visible = false
				model.scale = Vector3(1, clampf(t / 0.25, 0.01, 1.0), 1)
				var open := clampf(t / 0.6, 0.0, 1.0)
				jaw_t.rotation.x = -open * 0.7
				jaw_b.rotation.x = open * 0.5
				model.rotation.x = -open * 0.3
				if t > 0.65:
					_go("snap")
			"snap":
				model.visible = vis
				var k := clampf(t / 0.12, 0.0, 1.0)
				jaw_t.rotation.x = lerpf(-0.7, 0.0, k)
				jaw_b.rotation.x = lerpf(0.5, 0.0, k)
				model.rotation.x = lerpf(-0.3, 0.45, k)
				if k >= 1.0:
					Sfx.play("plant_chomp", 0.1)
					if d < 2.4 and Game.can_act():
						Game.damage_body(p, 1, global_position)
					_go("up")
			"up":
				model.visible = vis
				model.rotation.x = lerpf(model.rotation.x, 0.0, 1.0 - exp(-6.0 * delta))
				jaw_t.rotation.x = sin(t * 8.0) * 0.1 - 0.15
				if t > 1.8:
					_go("sink")
			"sink":
				model.scale = Vector3(1, clampf(1.0 - t / 0.3, 0.01, 1.0), 1)
				if t > 0.3:
					model.visible = false
					_go("hide")

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		if dead:
			return
		if how == "bomb":
			hp = 0
		elif how == "pound" and (state == "hide" or state == "sink"):
			_go("up")
			t = -1.5   # stays up (dazed) a bit longer
			model.visible = true
			tuft.visible = false
			model.scale = Vector3.ONE
			preload("res://scripts/combat_fx.gd").stun_stars(self, 2.2, 3.0)
			Sfx.play("plant_hiss", 0.1, -3.0)
			return
		elif state == "hide" or state == "sink":
			if how != "roll" and how != "arrow":
				Sfx.play("blip")
				Game.hud.toast("It ducked underground! Wait for it to pop up... or blast it out.", 2.5)
			return
		else:
			hp -= dmg
		flash = 0.3
		Sfx.play("hit")
		if hp <= 0:
			_die()

	func on_grapple(_from: Vector3) -> void:
		if state != "hide":
			_die()

	func _die() -> void:
		if dead:
			return
		dead = true
		remove_from_group("enemy")
		Sfx.play("enemy_die")
		PropsScript.fx_burst(global_position + Vector3(0, 1.0, 0), Color("c8324a"), 12)
		PropsScript.drop(global_position + Vector3(0, 0.4, 0))
		if on_dead.is_valid():
			on_dead.call()
		queue_free()


## Puffcap: a grumpy spotted toadstool. Swells up, then PFOOF: a cloud of
## sneezy spores around it. Bonk it between puffs, shoot it, or bomb it.
class Puffcap extends StaticBody3D:
	var on_dead: Callable
	var hp := 3
	var t := 0.0
	var next := 2.5
	var flash := 0.0
	var model: Node3D
	var cap: Node3D
	var cloud: MeshInstance3D
	var dead := false
	var lock_height := 0.8

	func _ready() -> void:
		add_to_group("enemy")
		collision_layer = 4
		collision_mask = 0
		t = randf() * 1.5
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.8
		sh.height = 1.6
		cs.shape = sh
		cs.position.y = 0.8
		add_child(cs)
		model = Node3D.new()
		add_child(model)
		Toon.cyl(model, 0.35, 0.45, 0.9, Color("f4efe2"), Vector3(0, 0.45, 0))
		for sx in [-1.0, 1.0]:
			preload("res://scripts/char_models.gd").boss_eye(model, Vector3(0.15 * sx, 0.56, 0.4), Vector3(0.35 * sx, 0.0, 1.0), 0.11, 0.14, Color("6a3a9a"), sx)   # model agent
			Toon.box(model, Vector3(0.2, 0.05, 0.05), Color("161018"), Vector3(0.15 * sx, 0.72, 0.4), Vector3(0, 0, 25 * sx), false)
		Toon.box(model, Vector3(0.2, 0.05, 0.05), Color("161018"), Vector3(0, 0.38, 0.42), Vector3.ZERO, false)
		cap = Node3D.new()
		cap.position = Vector3(0, 0.95, 0)
		model.add_child(cap)
		Toon.add_mesh(cap, Toon.sphere_mesh(0.85, 0.85, 14, 7), Color("8e5bb5"), Vector3(0, 0.1, 0))
		for i in 3:   # three big spots read cleaner than many small ones (model agent)
			var a := i * TAU / 3.0 + 0.5
			Toon.ball(cap, 0.2, Color("ffe0f4"), Vector3(cos(a) * 0.48, 0.38, sin(a) * 0.48), Vector3(1, 0.45, 1), false)
		cloud = Toon.ball(self, 1.0, Color("d8c0f0"), Vector3(0, 0.9, 0), Vector3.ONE, false)
		cloud.material_override = Toon.flat(Color(0.85, 0.75, 0.95, 0.55))
		cloud.visible = false

	func _process(delta: float) -> void:
		t += delta
		flash -= delta
		if dead:
			return
		model.visible = flash <= 0.0 or int(flash * 20.0) % 2 == 0
		var p = Game.target_near(global_position)
		var near: bool = p != null and not p.in_boat and p.global_position.distance_to(global_position) < 12.0
		var warn := next - t
		if warn < 0.8 and near:
			cap.scale = Vector3.ONE * (1.0 + (0.8 - warn) * 0.35 + sin(t * 30.0) * 0.04)
		else:
			cap.scale = cap.scale.lerp(Vector3.ONE, 1.0 - exp(-8.0 * delta))
		if t >= next:
			t = 0.0
			next = randf_range(2.6, 3.6)
			if near:
				_puff()
		if cloud.visible:
			var k := clampf(t / 0.7, 0.0, 1.0)
			cloud.scale = Vector3.ONE * lerpf(0.6, 2.7, k)
			cloud.transparency = k
			if k >= 1.0:
				cloud.visible = false

	func _puff() -> void:
		Sfx.play("land", 0.1, 2.0)
		cloud.visible = true
		cloud.scale = Vector3.ONE * 0.6
		var p = Game.target_near(global_position)
		if p and p.global_position.distance_to(global_position) < 2.9 and Game.can_act():
			Game.damage_body(p, 1, global_position)
			if randf() < 0.4:
				if Game.flag("squall_joined"):
					Game.hud.toast(["Wren: ACHOO! ...Ugh, spores.", "Squall: Don't breathe that. My cousin breathed that and now he's a pigeon."].pick_random())
				else:
					Game.hud.toast("Wren: ACHOO! ...Ugh, spores.")

	func on_hit(dmg: int, _from: Vector3, how: String) -> void:
		if dead or how == "roll":
			return
		hp -= 99 if how == "bomb" else dmg
		flash = 0.3
		Sfx.play("hit")
		cap.scale = Vector3(1.3, 0.7, 1.3)
		if hp <= 0:
			_die()

	func on_grapple(_from: Vector3) -> void:
		Game.hud.toast("You yank the Puffcap clean out of the ground. It looks deeply offended. Then it pops.")
		_die()

	func _die() -> void:
		if dead:
			return
		dead = true
		remove_from_group("enemy")
		Sfx.play("enemy_die")
		PropsScript.fx_burst(global_position + Vector3(0, 1.0, 0), Color("8e5bb5"), 12)
		PropsScript.drop(global_position + Vector3(0, 0.4, 0))
		if on_dead.is_valid():
			on_dead.call()
		queue_free()
