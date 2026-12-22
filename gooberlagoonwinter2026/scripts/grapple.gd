extends RefCounted
## The Claw Glove: a clanky mechanical claw that shoots off Wren's wrist on a
## cable. Fired from the item slot (Game.use_item("grapple")), aimed with the
## camera crosshair (hold aim for precision; there's a little aim assist).
##  - golden HookRings: Wren zips over to them
##  - anything with on_grapple(from): gets yanked (switches, crates, critters)

const Toon = preload("res://scripts/toon.gd")

const RANGE := 32.0
const GOLD := Color("ffc93c")
const METAL := Color("5d6470")

static var last_t := -10.0


static func fire() -> void:
	var p = Game.player
	if p == null or not p.get_tree().get_nodes_in_group("grapple_shot").is_empty() or Game.now() - last_t < 0.35:
		return
	last_t = Game.now()
	if p.in_boat:
		Game.hud.toast(["Old Rudder: Point that claw at my mast and I will capsize us BOTH.", "Old Rudder: No grabbing the seagulls. Even the rude ones."].pick_random())
		return
	attach_visuals()
	var cam: Camera3D = Game.rig.cam
	var center := cam.get_viewport().get_visible_rect().size * 0.5
	var from := cam.project_ray_origin(center)
	var dir := cam.project_ray_normal(center)
	var hand: Vector3 = p.global_position + Vector3(0, 1.2, 0)
	var target: Node3D = null
	var point := Vector3.ZERO
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (RANGE + 12.0), 1 | 4 | 16)
	q.collide_with_areas = true
	q.exclude = [p.get_rid()]
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider and (hit.collider.has_method("on_grapple") or hit.collider is HookRing) and hand.distance_to(hit.position) <= RANGE:
		target = hit.collider
		point = hit.position
	if target == null:
		# aim assist: the grapple target closest to the crosshair direction
		var best := deg_to_rad(14.0)
		for n in p.get_tree().get_nodes_in_group("grapple_target"):
			if not (n is Node3D) or not n.is_visible_in_tree():
				continue
			var tp: Vector3 = n.global_position
			if hand.distance_to(tp) > RANGE or hand.distance_to(tp) < 1.5:
				continue
			var a := dir.angle_to((tp - from).normalized())
			if a < best:
				best = a
				target = n
				point = tp
	var shot := Shot.new()
	Game.main.add_child(shot)
	if target == null:
		var miss: Vector3 = hit.position if hit and hand.distance_to(hit.position) < RANGE else hand + dir * RANGE * 0.6
		shot.start(p, null, miss)
	else:
		shot.start(p, target, point)


## Attach the claw glove (and Squall, once he's joined) to Wren's model.
static func attach_visuals() -> void:
	var p = Game.player
	if p == null or p.arm_r == null:
		return
	if Game.has("grapple") and not p.arm_r.has_node("ClawGlove"):
		var g := Node3D.new()
		g.name = "ClawGlove"
		g.position = Vector3(0, -0.42, 0.02)
		p.arm_r.add_child(g)
		Toon.cyl(g, 0.13, 0.13, 0.22, METAL, Vector3.ZERO)
		Toon.cyl(g, 0.14, 0.14, 0.05, GOLD, Vector3(0, -0.08, 0), Vector3.ZERO, false)
		Toon.box(g, Vector3(0.1, 0.08, 0.12), Color("e0453a"), Vector3(0, 0.02, 0.13), Vector3.ZERO, false)
		for i in 3:
			var a := i * TAU / 3.0
			Toon.box(g, Vector3(0.04, 0.12, 0.04), GOLD, Vector3(cos(a) * 0.08, -0.17, sin(a) * 0.08), Vector3(sin(a) * 20.0, 0, -cos(a) * 20.0), false)
	if Game.flag("squall_joined") and p.body_pivot and not p.body_pivot.has_node("SquallPerch"):
		var s := Node3D.new()
		s.name = "SquallPerch"
		s.position = Vector3(-0.46, 0.36, -0.1)   # on the shoulder, clear of the bob (model agent)
		s.scale = Vector3.ONE * 0.45
		p.body_pivot.add_child(s)
		gull_model(s)


## A small scruffy seagull, facing +Z. Used for Squall.
static func gull_model(root: Node3D) -> void:
	preload("res://scripts/char_models.gd").squall(root)   # model agent


## The claw flying out, then either zipping Wren to a ring or yanking a target.
class Shot extends Node3D:
	var p
	var target: Node3D
	var point := Vector3.ZERO
	var phase := "out"      # out | zip | back
	var t := 0.0
	var claw: Node3D
	var cable: Node3D
	var zip_from := Vector3.ZERO
	var zip_to := Vector3.ZERO
	var zip_time := 0.4
	var claw_pos := Vector3.ZERO

	func start(player, tgt: Node3D, pt: Vector3) -> void:
		p = player
		target = tgt
		point = pt
		add_to_group("grapple_shot")
		process_physics_priority = 100
		cable = Node3D.new()
		add_child(cable)
		Toon.box(cable, Vector3(0.05, 0.05, 1.0), Color("2b2f45"), Vector3(0, 0, -0.5), Vector3.ZERO, false)
		claw = Node3D.new()
		add_child(claw)
		Toon.box(claw, Vector3(0.22, 0.22, 0.26), METAL, Vector3.ZERO)
		for i in 3:
			var a := i * TAU / 3.0
			Toon.box(claw, Vector3(0.06, 0.06, 0.32), GOLD, Vector3(cos(a) * 0.14, sin(a) * 0.14, -0.2), Vector3(-sin(a) * 25.0, cos(a) * 25.0, 0), false)
		claw_pos = _hand()
		Sfx.play("arrow", 0.0, 2.0)
		if p.has_method("toggle_telescope") and p.telescope:
			p.toggle_telescope()
		var to: Vector3 = point - p.global_position
		p.model.rotation.y = atan2(to.x, to.z)

	func _hand() -> Vector3:
		var g = p.arm_r.get_node_or_null("ClawGlove")
		if g:
			return g.global_position
		return p.global_position + Vector3(0, 1.1, 0)

	func _physics_process(delta: float) -> void:
		t += delta
		if not is_instance_valid(p):
			_end()
			return
		if target != null and not is_instance_valid(target):
			target = null
			if phase == "out":
				phase = "back"
		match phase:
			"out":
				var dest: Vector3 = target.global_position if target and target is HookRing else point
				claw_pos = claw_pos.move_toward(dest, 70.0 * delta)
				if claw_pos.distance_to(dest) < 0.05:
					_arrive()
			"zip":
				var k := clampf(t / zip_time, 0.0, 1.0)
				var e := k * k * (3.0 - 2.0 * k)
				var pos := zip_from.lerp(zip_to, e) + Vector3(0, sin(k * PI) * 1.2, 0)
				p.global_position = pos
				p.velocity = Vector3.ZERO
				if k >= 1.0:
					p.last_safe = zip_to
					p.velocity = Vector3.ZERO
					Game.rig.snap()
					Game.unlock()
					phase = "back"
					t = 0.0
					claw_pos = _hand()
			"back":
				var h := _hand()
				claw_pos = claw_pos.move_toward(h, 60.0 * delta)
				if claw_pos.distance_to(h) < 0.2:
					_end()
					return
		_draw()

	func _arrive() -> void:
		if target and target is HookRing:
			Sfx.play("target", 0.0, -4.0)
			phase = "zip"
			t = 0.0
			zip_from = p.global_position
			zip_to = target.landing()
			zip_time = clampf(zip_from.distance_to(zip_to) / 26.0, 0.25, 0.9)
			Game.lock()
			return
		if target and target.has_method("on_grapple"):
			Sfx.play("hit", 0.0, -3.0)
			target.on_grapple(p.global_position)
		else:
			Sfx.play("blip")
		phase = "back"
		t = 0.0

	func _draw() -> void:
		claw.global_position = claw_pos
		var h := _hand()
		cable.global_position = h
		var d := claw_pos - h
		if d.length() > 0.05:
			if absf(d.normalized().y) < 0.99:
				cable.look_at(claw_pos, Vector3.UP)
				claw.look_at(claw_pos + d, Vector3.UP)
			cable.scale = Vector3(1, 1, d.length())
			cable.visible = true
		else:
			cable.visible = false

	func _end() -> void:
		queue_free()


## A big golden ring you can zip to. `land` is where Wren ends up (local).
class HookRing extends StaticBody3D:
	var land := Vector3(0, -2.6, 0.9)
	var ring: MeshInstance3D
	var t := 0.0

	func _ready() -> void:
		add_to_group("grapple_target")
		collision_layer = 16
		collision_mask = 0
		ring = Toon.add_mesh(self, Toon.torus_mesh(0.45, 0.75), GOLD, Vector3.ZERO, Vector3(90, 0, 0))
		ring.material_override = Toon.mat(GOLD, true, 1.3)
		Toon.box(self, Vector3(0.18, 0.6, 0.18), METAL, Vector3(0, 1.0, 0))
		var l := OmniLight3D.new()
		l.light_color = GOLD
		l.omni_range = 4.0
		l.light_energy = 1.2
		add_child(l)
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.0
		cs.shape = sh
		add_child(cs)

	func _process(delta: float) -> void:
		t += delta
		ring.scale = Vector3.ONE * (1.0 + sin(t * 4.0) * 0.07)
		var p = Game.player
		if p:
			var to: Vector3 = p.global_position - global_position
			rotation.y = atan2(to.x, to.z)

	func landing() -> Vector3:
		return global_position + land
