extends RefCounted
## Bombs. From the item slot (Game.use_item("bombs")): pull out a lit bomb,
## hold it over your head, press the item button (or {interact}) again to
## throw. The fuse is ~2.5 s; bombs bounce, roll down slopes, float on water
## and go off early when they hit something with on_hit().
## The blast calls on_hit(dmg, from, "bomb") on everything in its radius,
## and singes Wren too (half a heart) if she's caught in it.
##
## Anything in the group "bomb_eater" with try_swallow(bomb) -> bool gets a
## chance to eat a flying bomb (Petunia, the Thornwood boss).

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")   # floating bombs ride the swell

const FUSE := 2.5
const RADIUS := 3.6
const DMG := 4


## Item-slot use: throw the bomb in hand, or pull out a new one.
static func use() -> void:
	var p = Game.player
	if p == null:
		return
	var h = held()
	if h:
		h.throw()
		return
	if Game.bombs <= 0:
		Game.hud.toast(["Out of bombs! Pots and crates hide more, and Mama Kettle sells them.", "Squall: You're out. Of bombs. The BOMB bag is EMPTY, genius."].pick_random() if Game.flag("squall_joined") else "Out of bombs! Pots and crates hide more, and Mama Kettle sells them.")
		Sfx.play("blip")
		return
	Game.bombs -= 1
	Game.stats_changed.emit()
	var b := spawn(p.global_position + Vector3(0, 2.0, 0), Vector3.ZERO, FUSE)
	b.hold()


static func held():
	var p = Game.player
	if p == null or not p.is_inside_tree():
		return null
	for n in p.get_tree().get_nodes_in_group("held_bomb"):
		if is_instance_valid(n) and not n.is_queued_for_deletion():
			return n
	return null


static func spawn(pos: Vector3, vel: Vector3, fuse: float = FUSE, big: bool = false) -> Bomb:
	var b := Bomb.new()
	b.big = big
	b.fuse = fuse
	b.vel = vel
	Game.main.add_child(b)
	b.global_position = pos
	return b


static func blast(pos: Vector3, radius: float = RADIUS, dmg: int = DMG, hurt_wren: bool = true) -> void:
	Bomb.blast(pos, radius, dmg, hurt_wren)


## A bomb: held, flying, rolling, floating or sitting on the ground.
class Bomb extends Node3D:
	var vel := Vector3.ZERO
	var fuse := 2.5
	var big := false
	var state := "fly"          # held | fly | ground | float
	var held_t := 0.0
	var exploded := false
	var model: Node3D
	var body: MeshInstance3D
	var spark: MeshInstance3D
	var dots: Array = []
	var interact_radius := 1.9
	var fuse_snd := 0.0
	var t := 0.0
	var radius := 3.6
	var dmg := 4

	func _ready() -> void:
		add_to_group("bomb")
		process_physics_priority = -20
		radius = 5.2 if big else 3.6
		dmg = 8 if big else 4
		model = Node3D.new()
		add_child(model)
		var r := 0.48 if big else 0.3
		body = Toon.ball(model, r, Color("2b2f45") if not big else Color("c8324a"), Vector3.ZERO)
		Toon.ball(model, r * 0.3, Color.WHITE, Vector3(-r * 0.45, r * 0.45, r * 0.6), Vector3.ONE, false)
		if big:
			for i in 5:
				var a := i * TAU / 5.0
				Toon.ball(model, 0.22, Color("ff7fb0"), Vector3(cos(a) * 0.4, 0.38, sin(a) * 0.4), Vector3(1, 0.4, 1))
		Toon.cyl(model, 0.09, 0.12, 0.14, Color("8a8f99"), Vector3(0, r + 0.05, 0))
		Toon.cyl(model, 0.025, 0.025, 0.22, Color("c49a63"), Vector3(0.04, r + 0.2, 0), Vector3(0, 0, -20), false)
		spark = Toon.ball(model, 0.09, Color("ffd23f"), Vector3(0.08, r + 0.32, 0), Vector3.ONE, false)
		spark.material_override = Toon.mat(Color("ffd23f"), false, 3.0)
		for i in 10:
			var d := Toon.ball(Game.main, 0.07, Color("fff3a0"), Vector3.ZERO, Vector3.ONE, false)
			d.material_override = Toon.flat(Color(1.0, 0.95, 0.6))
			d.top_level = true
			d.visible = false
			dots.append(d)
		Sfx.play("bomb_fuse", 0.05)

	func _exit_tree() -> void:
		for d in dots:
			if is_instance_valid(d):
				d.queue_free()
		dots.clear()

	func hold() -> void:
		state = "held"
		held_t = 0.0
		vel = Vector3.ZERO
		add_to_group("held_bomb")
		remove_from_group("interactable")

	## Claw Glove: the bulb flies to Wren's hands. Anything with on_hit()
	## in the way (brambles, plants...) sets it off early.
	func yank() -> void:
		state = "yank"
		remove_from_group("interactable")

	func get_prompt() -> String:
		return "Pick up the bomb"

	func can_interact() -> bool:
		return state == "ground" and Bomb.held_count(get_tree()) == 0

	func interact() -> void:
		if state == "ground":
			hold()

	static func held_count(tree: SceneTree) -> int:
		return tree.get_nodes_in_group("held_bomb").size()

	func _throw_vel() -> Vector3:
		var p = Game.player
		var f: Vector3 = p._facing()
		if p.lock_target and is_instance_valid(p.lock_target):
			var to: Vector3 = p.lock_target.global_position - p.global_position
			to.y = 0
			if to.length() > 0.5:
				f = to.normalized()
		if p.in_boat:
			var bv: Vector3 = Vector3(sin(Game.boat.rotation.y), 0, cos(Game.boat.rotation.y)) * Game.boat.speed
			return f * 15.0 + Vector3(0, 7.5, 0) + bv
		var fwd := 6.5 if big else 9.0
		var up := 6.5 if big else 8.0
		return f * fwd + Vector3(0, up, 0) + Vector3(p.velocity.x, 0, p.velocity.z) * 0.3

	func throw() -> void:
		if state != "held":
			return
		remove_from_group("held_bomb")
		state = "fly"
		vel = _throw_vel()
		Sfx.play("bomb_throw", 0.1)
		for d in dots:
			d.visible = false

	func _physics_process(delta: float) -> void:
		t += delta
		if exploded:
			return
		fuse -= delta
		fuse_snd -= delta
		var hot := fuse < 0.8
		model.scale = Vector3.ONE * (1.0 + (sin(t * 40.0) * 0.12 if hot else sin(t * 8.0) * 0.04))
		spark.visible = int(t * (24.0 if hot else 10.0)) % 2 == 0
		if body:
			body.material_override = Toon.mat(Color("ff5a3a") if hot and int(t * 14.0) % 2 == 0 else (Color("c8324a") if big else Color("2b2f45")))
		if fuse <= 0.0:
			explode()
			return
		match state:
			"held":
				_held(delta)
			"fly":
				_fly(delta)
			"ground":
				_roll(delta)
			"yank":
				_yank(delta)
			"float":
				vel = vel.move_toward(Vector3.ZERO, 6.0 * delta)
				var fx_ := global_position.x + vel.x * delta
				var fz_ := global_position.z + vel.z * delta
				global_position = Vector3(fx_, Ocean.height_at(fx_, fz_) + 0.12 + sin(t * 4.0) * 0.06, fz_)

	func _held(delta: float) -> void:
		var p = Game.player
		if p == null or not is_instance_valid(p):
			queue_free()
			return
		held_t += delta
		global_position = p.global_position + Vector3(0, 2.05 if not big else 2.3, 0)
		if held_t > 0.15 and Game.can_act() and (Game.pressed("interact") or Game.pressed("item")):
			throw()
			return
		if p.swimming:
			Game.hud.toast("Fssst. The fuse fizzles out in the water.")
			queue_free()
			return
		_preview()

	func _process(_delta: float) -> void:
		if state == "held":
			var p = Game.player
			if p and is_instance_valid(p) and not p.in_boat:
				p.arm_l.rotation = Vector3(-2.9, 0, -0.25)
				p.arm_r.rotation = Vector3(-2.9, 0, 0.25)

	func _preview() -> void:
		var show: bool = Game.can_act() and not Game.hud.dialog_active
		var pos := global_position
		var v := _throw_vel()
		var space := get_world_3d().direct_space_state
		var excl: Array = [Game.player.get_rid()]
		var done := not show
		for i in dots.size():
			var d: MeshInstance3D = dots[i]
			if done:
				d.visible = false
				continue
			for k in 2:
				var np := pos + v * 0.05
				v.y -= 22.0 * 0.05
				var q := PhysicsRayQueryParameters3D.create(pos, np, 1 | 4)
				q.exclude = excl
				q.collide_with_areas = false
				var hit := space.intersect_ray(q)
				if hit:
					np = hit.position
					done = true
				if np.y < Game.WATER_Y:
					done = true
				pos = np
				if done:
					break
			d.global_position = pos
			d.visible = true
			d.scale = Vector3.ONE * (1.6 if done else 1.0)

	func _yank(delta: float) -> void:
		var p = Game.player
		if p == null:
			queue_free()
			return
		var to: Vector3 = p.global_position + Vector3(0, 2.0, 0)
		var np := global_position.move_toward(to, 26.0 * delta)
		var q := PhysicsRayQueryParameters3D.create(global_position, np, 1 | 4)
		q.collide_with_areas = true
		q.exclude = [p.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit and hit.collider and hit.collider.has_method("on_hit") and not hit.collider.has_meta("bomb_bounce"):
			global_position = hit.position
			explode()
			return
		global_position = np
		if np.distance_to(to) < 0.3:
			if held() == null:
				Sfx.play("hit", 0.0, -3.0)
				hold()
			else:
				state = "fly"

	static func held():
		var p = Game.player
		if p == null:
			return null
		for n in p.get_tree().get_nodes_in_group("held_bomb"):
			if is_instance_valid(n) and not n.is_queued_for_deletion():
				return n
		return null

	func _fly(delta: float) -> void:
		vel.y -= 22.0 * delta
		var np := global_position + vel * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, np, 1 | 4)
		q.collide_with_areas = true
		if Game.player:
			q.exclude = [Game.player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		# something with a big hungry mouth nearby?
		for e in get_tree().get_nodes_in_group("bomb_eater"):
			if e.has_method("try_swallow") and e.try_swallow(self):
				queue_free()
				return
		if hit:
			var c: Object = hit.collider
			if c and c.has_method("on_hit") and not (c is StaticBody3D and c.has_meta("bomb_bounce")):
				global_position = hit.position
				explode()
				return
			var n: Vector3 = hit.normal
			global_position = hit.position + n * 0.3
			if n.y > 0.65 and vel.y < 0.0:
				vel = vel.bounce(n) * 0.42
				vel.x *= 0.75
				vel.z *= 0.75
				Sfx.play("land", 0.1, -6.0)
				if absf(vel.y) < 2.2:
					vel.y = 0.0
					state = "ground"
					add_to_group("interactable")
			else:
				vel = vel.bounce(n) * 0.5
			return
		var sea_y := Ocean.height_at(np.x, np.z)
		if np.y < sea_y + 0.1:
			global_position = Vector3(np.x, sea_y + 0.12, np.z)
			Fx.splash(global_position)
			Sfx.play("splash", 0.1, -4.0)
			vel = Vector3(vel.x, 0, vel.z) * 0.3
			state = "float"
			fuse = minf(fuse, 0.7)
			return
		global_position = np

	func _roll(delta: float) -> void:
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.2, 0), global_position - Vector3(0, 0.6, 0), 1)
		if Game.player:
			q.exclude = [Game.player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			state = "fly"
			remove_from_group("interactable")
			return
		var n: Vector3 = hit.normal
		var g := Vector3(0, -22.0, 0)
		var along := g - n * g.dot(n)
		vel += along * delta
		vel = vel - n * vel.dot(n)
		vel *= 1.0 - minf(1.0, (1.6 if n.y > 0.98 else 0.25) * delta)
		var np: Vector3 = hit.position + n * 0.3 + vel * delta
		# bump into walls / switches while rolling
		var q2 := PhysicsRayQueryParameters3D.create(global_position, np + vel.normalized() * 0.3 if vel.length() > 0.1 else np, 1 | 4)
		q2.collide_with_areas = true
		if Game.player:
			q2.exclude = [Game.player.get_rid()]
		var h2 := space.intersect_ray(q2)
		if h2 and vel.length() > 0.5:
			var c: Object = h2.collider
			if c and c.has_method("on_hit"):
				explode()
				return
			if h2.normal.y < 0.6:
				vel = vel.bounce(h2.normal) * 0.4
				return
		global_position = np
		var axis := Vector3.UP.cross(vel)
		if vel.length() > 0.2 and axis.length() > 0.01:
			model.rotate(axis.normalized(), vel.length() * delta / 0.3)

	func explode() -> void:
		if exploded:
			return
		exploded = true
		remove_from_group("held_bomb")
		remove_from_group("interactable")
		remove_from_group("bomb")
		Bomb.blast(global_position, radius, dmg, true)
		queue_free()

	static func blast(pos: Vector3, radius: float, dmg: int, hurt_wren: bool) -> void:
		Fx.explosion(pos, radius)
		Sfx.play("explosion", 0.08)
		Fx.hitstop(0.06)
		if Game.rig and Game.rig.has_method("shake"):
			Game.rig.shake(0.5)
		var world: World3D = Game.main.get_world_3d()
		var sh := SphereShape3D.new()
		sh.radius = radius
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = sh
		q.transform = Transform3D(Basis(), pos)
		q.collision_mask = 1 | 4 | 8 | 16
		q.collide_with_areas = true
		if Game.player:
			q.exclude = [Game.player.get_rid()]
		var hits: Array = []
		for r in world.direct_space_state.intersect_shape(q, 48):
			var c = r.collider
			if c and c.has_method("on_hit") and c not in hits:
				hits.append(c)
		for c in hits:
			if is_instance_valid(c):
				c.on_hit(dmg, pos, "bomb")
		# chain reaction: other bombs nearby go off a moment later
		for b in Game.main.get_tree().get_nodes_in_group("bomb"):
			if is_instance_valid(b) and b.global_position.distance_to(pos) < radius:
				b.fuse = minf(b.fuse, 0.18)
		var p = Game.player
		if hurt_wren and p and not p.in_boat and (p.global_position + Vector3(0, 0.8, 0)).distance_to(pos) < radius * 0.85:
			Game.damage(1, pos)
			if Game.flag("squall_joined") and randf() < 0.5:
				Game.hud.toast(["Squall: My FEATHERS! You singed my FEATHERS!", "Squall: Throw it AWAY from us. AWAY. It's in the name. No it isn't. It should be.", "Squall: Kid. The pointy end of a bomb is ALL of it."].pick_random())
