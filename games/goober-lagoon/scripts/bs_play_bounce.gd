extends "res://scripts/bs_play_base.gd"
## BIOSLOP PLAYGROUND bouncers (PLAYGROUND): "spring" pads, "goo" trampolines, "mushroom"s.
## A jump-through top (group "bs_platform"); a hero that lands on it is launched up at
## once through CORE's p.launch(vel). Press (or hold) ✕ as you land = SUPER bounce
## (`boost` x the height). Hold the stick DOWN as you land = no bounce (stick the landing,
## so you can walk across goo or stand on a spring).
## `height` is roughly how high (m) a plain bounce takes your feet above the top.
## `angle` (deg, + = toward +X) tilts the launch (springs only).
## Node position = the bounce top's centre-x and the ground y it stands on.

const G := 36.0                # CORE's gravity (bs_player GRAV)

var kind := "spring"
var w := 1.4                   # top width
var height := 7.0
var boost := 1.5               # super-bounce height multiplier
var angle := 0.0
var top := 0.8                 # top surface height above the node (spring / mushroom stem)
var launches := 0              # (tests)
var supers := 0

var _sq := 0.0                 # squash 0..1 (decays)
var _sq_x := 0.0               # where the goo was hit (local x)
var _clock := 0.0
var _pad: Node3D               # the part that squashes
var _coil: Node3D
var _bumps: Array = []


func _ready() -> void:
	add_to_group("bs_platform")
	process_physics_priority = 10   # after heroes: they've just landed on us
	_clock = randf() * 10.0
	match kind:
		"goo":
			top = 0.0
			_build_goo()
		"mushroom":
			_build_mushroom()
		_:
			_build_spring()
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(w, 0.2, 3.0)
	cs.shape = bx
	cs.position = Vector3(0, top - 0.1, 0)
	b.add_child(cs)
	add_child(b)


func plat_top() -> Vector3:
	var g := global_position
	return Vector3(g.x - w * 0.5, g.x + w * 0.5, g.y + top)


func launch_speed(super_b: bool) -> float:
	var h := height * (boost if super_b else 1.0)
	return sqrt(2.0 * G * maxf(0.3, h))


func _physics_process(delta: float) -> void:
	_clock += delta
	_sq = maxf(0.0, _sq - delta * 3.2)
	for p in heroes():
		if p.get("plat") != self:
			continue
		if stick(p).y < -0.6:
			continue   # holding down: stick the landing
		var sup := wants_jump(p)
		var v := launch_speed(sup)
		var a := deg_to_rad(angle)
		var pv = p.get("velocity")
		var vx := (pv as Vector3).x if pv is Vector3 else 0.0
		var vel := Vector3(vx + sin(a) * v, cos(a) * v, 0)
		if p.has_method("launch"):
			p.launch(vel)
		else:
			p.set("plat", null)
			p.set("velocity", vel)
		launches += 1
		if sup:
			supers += 1
		_sq = 1.0
		_sq_x = (p as Node3D).global_position.x - global_position.x
		var at := (p as Node3D).global_position + Vector3(0, 0.1, 0.4)
		if kind == "goo":
			sfx("goo_squelch", at)
		elif kind == "mushroom":
			sfx("mush_bonk", at)
		else:
			sfx("spring_super" if sup else "spring_boing", at)
		var f := fx()
		if f != null:
			if kind == "goo":
				f.goo(at, 8 if sup else 5, col("goo", Color(0.5, 0.95, 0.3)))
			else:
				f.puff(at, Color(1, 1, 0.9), 4)
			if sup:
				f.text(at + Vector3(0, 1.8, 0), "BOING!", Color(1, 0.95, 0.4), 0.9)
	_animate()


func _animate() -> void:
	var s := sin(_sq * PI * 2.5) * _sq   # springy wobble
	match kind:
		"spring":
			_pad.position.y = top - 0.12 - 0.35 * maxf(0.0, s) + 0.2 * maxf(0.0, -s)
			_coil.scale.y = clampf((_pad.position.y - 0.12) / (top - 0.24), 0.3, 1.6)
		"mushroom":
			_pad.scale = Vector3(1.0 + 0.18 * s, 1.0 - 0.3 * s, 1.0 + 0.18 * s)
		"goo":
			var idle := sin(_clock * 2.3) * 0.04
			_pad.scale = Vector3(1.0, 1.0 + idle - 0.35 * s, 1.0)
			for i in _bumps.size():
				var bm := _bumps[i] as Node3D
				var bx := bm.position.x
				var near := clampf(1.0 - absf(bx - _sq_x) / 2.5, 0.0, 1.0)
				var base := 1.0 + sin(_clock * 3.1 + float(i) * 1.7) * 0.12
				bm.scale = Vector3(1.0 + 0.3 * s * near, maxf(0.2, base - 0.8 * s * near), 1.0)


# ---------------------------------------------------------------- build

func _build_spring() -> void:
	var acc := col("accent", Color("ff7a5a"))
	var metal := Color(0.75, 0.78, 0.84)
	var b := mb()
	mbox(b, Vector3(w + 0.2, 0.16, 1.5), Vector3(0, 0.08, 0), Color(0.3, 0.3, 0.36))
	commit(b, self)
	_coil = Node3D.new()
	_coil.position = Vector3(0, 0.16, 0)
	add_child(_coil)
	var cb := mb()
	var n := 4
	for i in n:
		var y := (float(i) + 0.5) / float(n) * (top - 0.3)
		GM.add(cb, Toon.torus_mesh(0.22, 0.36), GM.xf(Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.4, 1)), metal)
	commit(cb, _coil)
	_pad = Node3D.new()
	_pad.position = Vector3(0, top - 0.12, 0)
	add_child(_pad)
	var pb := mb()
	mbox(pb, Vector3(w, 0.24, 1.4), Vector3.ZERO, acc)
	mbox(pb, Vector3(w * 0.7, 0.06, 1.45), Vector3(0, 0.12, 0), Color(1, 1, 1))
	commit(pb, _pad)
	glow_ball(_pad, 0.09, Color(1.0, 0.95, 0.5), Vector3(w * 0.5 - 0.15, 0.05, 0.72), 3.0)


func _build_mushroom() -> void:
	var cap := col("mush", Color("ff5a7a"))
	var stem := Color("f4ead2")
	var b := mb()
	mcyl(b, 0.32, 0.45, top - 0.2, Vector3(0, (top - 0.2) * 0.5, 0), stem)
	mball(b, 0.12, Vector3(0.1, top * 0.45, 0.42), INK)   # a sleepy little face
	mball(b, 0.12, Vector3(-0.18, top * 0.45, 0.4), INK)
	mbox(b, Vector3(0.22, 0.05, 0.05), Vector3(-0.04, top * 0.33, 0.44), INK)
	commit(b, self)
	_pad = Node3D.new()
	_pad.position = Vector3(0, top - 0.35, 0)
	add_child(_pad)
	var pb := mb()
	mball(pb, w * 0.5, Vector3(0, 0.0, 0), cap, Vector3(1.0, 0.62, 0.8))
	for s in [Vector3(-0.45, 0.22, 0.6), Vector3(0.35, 0.28, 0.55), Vector3(0.05, 0.36, -0.1), Vector3(0.75, 0.05, 0.2), Vector3(-0.8, 0.04, -0.2)]:
		var sv: Vector3 = s
		mball(pb, 0.16, Vector3(sv.x * w * 0.5 / 1.2, sv.y, sv.z), Color(1, 0.98, 0.92), Vector3(1, 0.45, 1))
	commit(pb, _pad)


func _build_goo() -> void:
	var g := col("goo", Color(0.5, 0.95, 0.3))
	_pad = Node3D.new()
	add_child(_pad)
	var b := mb()
	mbox(b, Vector3(w, 0.55, 2.2), Vector3(0, -0.3, 0), g.darkened(0.15))
	commit(b, _pad)
	var n := maxi(3, int(w / 0.8))
	for i in n:
		var bm := MeshInstance3D.new()
		bm.mesh = Toon.sphere_mesh(0.45, -1.0, 12, 6)
		bm.material_override = Toon.mat(g.lightened(0.08 * float(i % 2)), true, 0.25)
		var bx := -w * 0.5 + (float(i) + 0.5) * w / float(n)
		bm.position = Vector3(bx, -0.08, randf_range(-0.6, 0.6))
		add_child(bm)
		_bumps.append(bm)
	# shiny highlight dots so it reads as wet and bouncy
	for i in maxi(1, n / 2):
		glow_ball(_pad, 0.07, Color(0.9, 1.0, 0.85), Vector3(-w * 0.5 + (float(i) + 0.7) * w / float(maxi(1, n / 2)), 0.02, 1.0), 1.5)
