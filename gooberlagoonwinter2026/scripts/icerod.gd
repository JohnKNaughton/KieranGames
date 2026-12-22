extends RefCounted
## The Rime Rod (item id "icerod"). Use from the item slot. Hold aim for the
## crosshair; otherwise it fires where Wren faces (with a little aim assist).
## The frost bolt calls on_frost(point, dir) on whatever it hits (lava pools,
## enemies, fire jets...). Hitting open sea makes a short-lived ice floe.

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")   # floes ride the swell

const ICE := Color("bdf2ff")
const ICE_DEEP := Color("5cc8ee")
const FROST := Color("f2fdff")
const SPEED := 40.0

static var last_t := -10.0
static var no_melt := false


static func fire() -> void:
	var p = Game.player
	if p == null or Game.now() - last_t < 0.4:
		return
	last_t = Game.now()
	var hand: Vector3 = p.global_position + Vector3(0, 1.3, 0)
	var target: Vector3 = hand + Vector3(sin(p.model.rotation.y), -0.22, cos(p.model.rotation.y)) * 30.0
	if p.aiming and Game.rig and Game.rig.cam:
		var cam: Camera3D = Game.rig.cam
		var center := cam.get_viewport().get_visible_rect().size * 0.5
		var from := cam.project_ray_origin(center)
		var dir := cam.project_ray_normal(center)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * 90.0, 1 | 4 | 32)
		q.collide_with_areas = true
		q.exclude = [p.get_rid()]
		var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
		target = hit.position if hit else from + dir * 60.0
	elif p.lock_target and is_instance_valid(p.lock_target):
		target = p.lock_point(p.lock_target)
	else:
		# aim assist toward frostable things in front of Wren
		var fwd := (target - hand).normalized()
		var best := deg_to_rad(22.0)
		for n in p.get_tree().get_nodes_in_group("frostable"):
			if not (n is Node3D) or not n.is_visible_in_tree():
				continue
			var tp: Vector3 = n.global_position + Vector3(0, 0.5, 0)
			if hand.distance_to(tp) > 26.0:
				continue
			var a := fwd.angle_to((tp - hand).normalized())
			if a < best:
				best = a
				target = tp
	var to := target - hand
	if not p.aiming:
		p.model.rotation.y = atan2(to.x, to.z)
	var b := Bolt.new()
	Game.main.add_child(b)
	b.launch(hand + Vector3(to.x, 0, to.z).normalized() * 0.6, to.normalized() * SPEED, [p.get_rid()])
	Sfx.play("arrow", 0.05, 2.0)
	Sfx.play("glass", 0.1, -4.0)
	if p.in_boat:
		Game.hud.toast("Old Rudder: Careful with that thing! Frostbite is NOT good for varnish.")


## A frosty burst at pos: ice shards, sparkles, a cold puff.
static func burst(pos: Vector3, big: bool = false) -> void:
	Fx.sparks(pos, ICE, 10 if big else 6)
	Fx.dust(pos, 5 if big else 3, FROST, 0.5 if big else 0.32)
	Sfx.play("glass", 0.1, 1.0)
	var r := Shards.new()
	Game.main.add_child(r)
	r.global_position = pos
	r.big = big


static func ice_mat() -> StandardMaterial3D:
	return Toon.mat(ICE, true, 0.35)


class Bolt extends Node3D:
	var vel := Vector3.ZERO
	var life := 1.3
	var exclude: Array = []
	var trail := 0.0
	var core: Node3D

	func launch(p: Vector3, v: Vector3, excl: Array) -> void:
		add_to_group("frost_bolt")
		global_position = p
		vel = v
		exclude = excl
		core = Node3D.new()
		add_child(core)
		var a := Toon.add_mesh(core, Toon.cyl_mesh(0.0, 0.22, 0.6, 6), ICE, Vector3(0, 0, -0.3), Vector3(-90, 0, 0))
		a.material_override = Toon.mat(ICE, true, 1.4)
		var b := Toon.add_mesh(core, Toon.cyl_mesh(0.22, 0.0, 0.35, 6), FROST, Vector3(0, 0, 0.17), Vector3(-90, 0, 0))
		b.material_override = Toon.mat(FROST, true, 1.2)
		var l := OmniLight3D.new()
		l.light_color = ICE
		l.omni_range = 4.0
		l.light_energy = 1.4
		add_child(l)
		if absf(vel.normalized().y) < 0.99:
			look_at(global_position + vel, Vector3.UP)

	func _physics_process(delta: float) -> void:
		life -= delta
		core.rotation.z += delta * 14.0
		trail -= delta
		if trail <= 0.0:
			trail = 0.04
			Fx.dust(global_position, 1, FROST, 0.16)
		if life <= 0.0:
			queue_free()
			return
		var np := global_position + vel * delta
		var q := PhysicsRayQueryParameters3D.create(global_position, np, 1 | 4 | 32)
		q.collide_with_areas = true
		q.exclude = exclude
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			var c: Object = hit.collider
			var n: Node = null
			if c is Node:
				n = (c as Node).get_parent()
			if c and c.has_method("on_frost"):
				c.on_frost(hit.position, vel.normalized())
			elif n and n.has_method("on_frost"):
				n.on_frost(hit.position, vel.normalized())
			IceRodFx.burst(hit.position)
			queue_free()
			return
		if np.y < Game.WATER_Y and global_position.y < 6.0:
			var f := Floe.new()
			Game.main.add_child(f)
			f.global_position = Vector3(np.x, Ocean.height_at(np.x, np.z), np.z)
			IceRodFx.burst(Vector3(np.x, 0.3, np.z), true)
			queue_free()
			return
		global_position = np


## Inner classes can't call outer statics, so this bridges to burst().
class IceRodFx:
	static func burst(pos: Vector3, big: bool = false) -> void:
		load("res://scripts/icerod.gd").burst(pos, big)


class Shards extends Node3D:
	var t := 0.0
	var big := false
	var parts: Array = []

	func _ready() -> void:
		var n := 7 if big else 5
		for i in n:
			var a := i * TAU / n
			var m := Toon.add_mesh(self, Toon.cyl_mesh(0.0, 0.16, 0.7, 5), ICE, Vector3(cos(a) * 0.25, 0.2, sin(a) * 0.25), Vector3(cos(a) * 50.0, 0, -sin(a) * 50.0 + 0.0))
			m.material_override = Toon.mat(ICE, true, 0.8)
			parts.append(m)
		scale = Vector3.ONE * 0.1

	func _process(delta: float) -> void:
		t += delta
		var k := clampf(t / 0.12, 0.0, 1.0)
		var s := (1.4 if big else 1.0) * (k if t < 0.12 else maxf(0.0, 1.0 - (t - 0.12) / 0.5))
		scale = Vector3.ONE * maxf(s, 0.01)
		if t > 0.65:
			queue_free()


## A slab of ice frozen out of lava: walkable, wobbles when about to melt.
class IceSlab extends StaticBody3D:
	var radius := 2.3
	var life := 12.0
	var t := 0.0
	var mesh: MeshInstance3D
	var base_y := 0.0

	func _ready() -> void:
		add_to_group("ice_slab")
		collision_layer = 1
		collision_mask = 0
		base_y = position.y
		mesh = Toon.add_mesh(self, Toon.cyl_mesh(radius, radius * 0.85, 1.4, 10), ICE, Vector3(0, -0.7, 0))
		mesh.material_override = Toon.mat(ICE, true, 0.35)
		for i in 4:
			var a := randf() * TAU
			Toon.box(mesh, Vector3(0.12, 0.05, radius * 0.9), FROST, Vector3(cos(a) * 0.6, 0.71, sin(a) * 0.6), Vector3(0, rad_to_deg(a), 0), false)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = radius
		sh.height = 1.4
		cs.shape = sh
		cs.position.y = -0.7
		add_child(cs)
		mesh.scale = Vector3(0.2, 1, 0.2)
		var tw := create_tween()
		tw.tween_property(mesh, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)

	func _process(delta: float) -> void:
		if IceRodFlags.frozen_forever():
			return
		t += delta
		var left := life - t
		if left < 3.0:
			var w := (3.0 - left) / 3.0
			mesh.rotation.z = sin(t * 40.0) * 0.04 * w
			mesh.rotation.x = cos(t * 33.0) * 0.04 * w
			mesh.transparency = w * 0.5
		if left <= 0.0:
			Sfx.play("splash", 0.1, -4.0)
			Fx_.dust(global_position, 4, Color("9a8f88"), 0.5)
			queue_free()


class IceRodFlags:
	static func frozen_forever() -> bool:
		return load("res://scripts/icerod.gd").no_melt


class Fx_:
	static func dust(pos: Vector3, n: int, c: Color, s: float) -> void:
		Fx.dust(pos, n, c, s)


## A floating floe on the sea. Wren can hop on it, but it sinks under her fast.
class Floe extends StaticBody3D:
	var t := 0.0
	var stood := 0.0
	var mesh: MeshInstance3D

	func _ready() -> void:
		collision_layer = 1
		collision_mask = 0
		mesh = Toon.add_mesh(self, Toon.cyl_mesh(1.8, 1.5, 0.6, 9), ICE, Vector3(0, 0.1, 0))
		mesh.material_override = Toon.mat(ICE, true, 0.3)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.8
		sh.height = 0.6
		cs.shape = sh
		cs.position.y = 0.1
		add_child(cs)

	func _physics_process(delta: float) -> void:
		t += delta
		var p = Game.player
		if p and p.is_on_floor() and Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() < 1.9 and absf(p.global_position.y - global_position.y - 0.4) < 0.8:
			stood += delta
		var sink := stood / 1.6
		var gp := global_position
		position.y = Ocean.height_at(gp.x, gp.z) + sin(t * 2.0) * 0.05 - sink * 1.2
		mesh.rotation.z = sin(t * 30.0) * 0.05 * sink
		if sink >= 1.0 or t > 10.0:
			Sfx.play("splash", 0.1, -2.0)
			queue_free()
