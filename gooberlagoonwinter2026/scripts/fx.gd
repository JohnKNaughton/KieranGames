extends RefCounted
## Lightweight visual effects: dust puffs, splashes, sparks, sword trail.
## Everything is procedural and short-lived. Purely cosmetic.

const Toon = preload("res://scripts/toon.gd")
const Ocean = preload("res://scripts/ocean.gd")
const FX_PATH := "res://scripts/fx.gd"  # no self-preload: a script const-referencing itself is a ref cycle that leaks at exit

static var _puff_mesh: SphereMesh
static var _drop_mesh: SphereMesh
static var _spark_mesh: PrismMesh
static var _blade_mesh: BoxMesh


static func _root() -> Node:
	return Game.main if Game.main else null


static func puff_mesh() -> SphereMesh:
	if _puff_mesh == null:
		_puff_mesh = Toon.sphere_mesh(0.5, -1.0, 8, 4)
	return _puff_mesh


## Soft toon dust puffs at feet.
static func dust(pos: Vector3, n: int = 3, c: Color = Color("efe3c8"), size: float = 0.35) -> void:
	var r := _root()
	if r == null:
		return
	for i in n:
		var p := Puff.new()
		r.add_child(p)
		p.global_position = pos + Vector3(randf_range(-0.25, 0.25), 0.1, randf_range(-0.25, 0.25))
		p.vel = Vector3(randf_range(-1.2, 1.2), randf_range(0.6, 1.6), randf_range(-1.2, 1.2))
		p.setup(puff_mesh(), c, size * randf_range(0.8, 1.25), randf_range(0.35, 0.55))


## Water splash: droplets plus a ring on the ocean shader.
static func splash(pos: Vector3, big: bool = false) -> void:
	var r := _root()
	if r == null:
		return
	if r.has_method("add_ring"):
		r.add_ring(pos, 2.2 if big else 1.2)
	var n := 9 if big else 4
	for i in n:
		var p := Puff.new()
		r.add_child(p)
		var a := randf() * TAU
		p.global_position = Vector3(pos.x, Ocean.height_at(pos.x, pos.z) + 0.1, pos.z) + Vector3(cos(a), 0, sin(a)) * 0.3   # on the swell
		p.vel = Vector3(cos(a) * randf_range(1.0, 2.6), randf_range(3.5, 6.5) * (1.2 if big else 0.8), sin(a) * randf_range(1.0, 2.6))
		p.gravity = 16.0
		p.grow = false
		p.setup(puff_mesh(), Color(1, 1, 1), randf_range(0.14, 0.24), randf_range(0.5, 0.75))


## Bright star-shaped hit sparks.
static func sparks(pos: Vector3, c: Color = Color("fff2a8"), n: int = 6) -> void:
	var r := _root()
	if r == null:
		return
	if _spark_mesh == null:
		_spark_mesh = Toon.prism_mesh(Vector3(0.12, 0.5, 0.05))
	for i in n:
		var s := Spark.new()
		r.add_child(s)
		s.global_position = pos
		var d := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized()
		s.setup(_spark_mesh, c, d * randf_range(5.0, 9.0))
	if n >= 5:
		impact(pos, c.lerp(Color.WHITE, 0.6), 0.55 + n * 0.05)


## Cut grass: bright blades fly up and tumble down, plus a little green puff.
static func grass_cut(pos: Vector3, c: Color = Color("5cb83c")) -> void:
	var r := _root()
	if r == null:
		return
	if _blade_mesh == null:
		_blade_mesh = Toon.box_mesh(Vector3(0.07, 0.42, 0.02))
	for i in 5:
		var p := Puff.new()
		r.add_child(p)
		var a := randf() * TAU
		p.global_position = pos + Vector3(cos(a) * 0.15, randf_range(0.0, 0.3), sin(a) * 0.15)
		p.vel = Vector3(cos(a) * randf_range(1.2, 3.0), randf_range(3.5, 6.0), sin(a) * randf_range(1.2, 3.0))
		p.gravity = 13.0
		p.grow = false
		p.spin = Vector3(randf_range(-14, 14), randf_range(-8, 8), randf_range(-14, 14))
		var tip := c.lerp(Color("d9f26a"), randf_range(0.2, 0.7))
		p.setup(_blade_mesh, tip, randf_range(0.8, 1.25), randf_range(0.6, 0.85))
	var d := Puff.new()
	r.add_child(d)
	d.global_position = pos
	d.vel = Vector3(0, 0.8, 0)
	d.setup(puff_mesh(), c.lightened(0.35), 0.55, 0.35)


## Treasure light burst (chest opening, big finds): golden shafts fan up out
## of the spot, a soft flash light and a few twinkles.
static func light_burst(pos: Vector3, c: Color = Color("ffe58a")) -> void:
	var r := _root()
	if r == null:
		return
	var lb := LightBurst.new()
	r.add_child(lb)
	lb.global_position = pos
	lb.setup(c)
	sparks(pos + Vector3(0, 0.6, 0), Color("fff6c8"), 8)


## A crisp white four-point impact star that pops at a hit point.
static func impact(pos: Vector3, c: Color = Color(1, 1, 0.9), size: float = 0.9) -> void:
	var r := _root()
	if r == null:
		return
	var f := ImpactStar.new()
	r.add_child(f)
	f.global_position = pos
	f.setup(c, size)


static var _star_mesh: ArrayMesh
static var _shaft_mesh: ArrayMesh
static var _add_mats := {}


static func add_mat(c: Color, billboard: bool) -> StandardMaterial3D:
	var key := "%s|%s" % [c.to_html(), billboard]
	if _add_mats.has(key):
		return _add_mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.no_depth_test = false
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_add_mats[key] = m
	return m


static func star_mesh() -> ArrayMesh:
	if _star_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 4:
			var a := i * TAU / 4.0
			var d := Vector3(cos(a), sin(a), 0)
			var sd := Vector3(-sin(a), cos(a), 0) * 0.16
			for v in [[Vector3.ZERO, 1.0], [d, 0.0], [sd, 0.9], [Vector3.ZERO, 1.0], [-sd, 0.9], [d, 0.0]]:
				st.set_color(Color(1, 1, 1, v[1]))
				st.add_vertex(v[0])
		_star_mesh = st.commit()
	return _star_mesh


static func shaft_mesh() -> ArrayMesh:
	if _shaft_mesh == null:
		# a thin tapering fan blade, bright at the base, fading at the tip
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in [[Vector3(-0.12, 0, 0), 0.9], [Vector3(0.12, 0, 0), 0.9], [Vector3(0.5, 1, 0), 0.0], [Vector3(-0.12, 0, 0), 0.9], [Vector3(0.5, 1, 0), 0.0], [Vector3(-0.5, 1, 0), 0.0]]:
			st.set_color(Color(1, 1, 1, v[1]))
			st.add_vertex(v[0])
		_shaft_mesh = st.commit()
	return _shaft_mesh


class ImpactStar extends MeshInstance3D:
	var t := 0.0
	var sz := 1.0

	func setup(c: Color, size: float) -> void:
		mesh = ResourceLoader.load(FX_PATH).star_mesh()
		material_override = ResourceLoader.load(FX_PATH).add_mat(c, true)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sz = size
		scale = Vector3.ONE * 0.01
		rotation.z = randf() * TAU

	func _process(delta: float) -> void:
		t += delta
		var k := t / 0.16
		if k >= 1.0:
			queue_free()
			return
		scale = Vector3.ONE * maxf(sz * sin(k * PI) * (0.6 + k), 0.01)


class LightBurst extends Node3D:
	var t := 0.0
	var shafts: Array = []
	var light: OmniLight3D

	func setup(c: Color) -> void:
		for i in 9:
			var mi := MeshInstance3D.new()
			mi.mesh = ResourceLoader.load(FX_PATH).shaft_mesh()
			mi.material_override = ResourceLoader.load(FX_PATH).add_mat(c, false)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.rotation = Vector3(0, i * TAU / 9.0 + randf_range(-0.2, 0.2), randf_range(-0.55, 0.55))
			mi.scale = Vector3(1, 0.01, 1)
			add_child(mi)
			shafts.append([mi, randf_range(2.2, 3.6)])
		light = OmniLight3D.new()
		light.light_color = c
		light.omni_range = 7.0
		light.light_energy = 0.0
		light.position.y = 1.0
		add_child(light)

	func _process(delta: float) -> void:
		t += delta
		var life := 1.4
		if t >= life:
			queue_free()
			return
		var grow := clampf(t / 0.35, 0.0, 1.0)
		var fade := 1.0 - clampf((t - 0.7) / 0.7, 0.0, 1.0)
		for s in shafts:
			var mi: MeshInstance3D = s[0]
			mi.scale = Vector3(fade, maxf(float(s[1]) * grow, 0.01), 1)
			mi.rotation.y += delta * 0.6
		light.light_energy = 2.4 * sin(grow * PI * 0.5) * fade


## Little heart/star pop over a critter's head (bonks, surprise).
static func pop_icon(pos: Vector3, c: Color = Color("fff2a8")) -> void:
	sparks(pos, c, 4)


class Puff extends MeshInstance3D:
	var vel := Vector3.ZERO
	var life := 0.5
	var t := 0.0
	var base := 0.3
	var gravity := 0.0
	var grow := true
	var spin := Vector3.ZERO

	func setup(m: Mesh, c: Color, size: float, l: float) -> void:
		mesh = m
		material_override = Toon.mat(c, false)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base = size
		life = l
		scale = Vector3.ONE * size

	func _process(delta: float) -> void:
		t += delta
		var k := t / life
		if k >= 1.0:
			queue_free()
			return
		vel.y -= gravity * delta
		vel *= 1.0 - (0.0 if gravity > 0.0 else 3.0 * delta)
		global_position += vel * delta
		if spin != Vector3.ZERO:
			rotation += spin * delta
		var s := base * ((1.0 + k * 1.2) if grow else 1.0) * (1.0 - k * k)
		scale = Vector3.ONE * maxf(s, 0.001)
		if gravity > 0.0 and global_position.y < Game.WATER_Y and vel.y < 0.0:
			queue_free()


class Spark extends MeshInstance3D:
	var vel := Vector3.ZERO
	var t := 0.0

	func setup(m: Mesh, c: Color, v: Vector3) -> void:
		mesh = m
		material_override = Toon.flat(c)
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vel = v

	func _process(delta: float) -> void:
		t += delta
		if t > 0.22:
			queue_free()
			return
		global_position += vel * delta
		vel *= 1.0 - 6.0 * delta
		if vel.length() > 0.05:
			look_at(global_position + vel, Vector3.UP if absf(vel.normalized().y) < 0.98 else Vector3.RIGHT)
			rotate_object_local(Vector3.RIGHT, PI * 0.5)
		scale = Vector3.ONE * (1.0 - t / 0.22)


## A ribbon that follows two points (e.g. sword base and tip) while active.
class Trail extends MeshInstance3D:
	var pts: Array = []   # [base, tip] pairs, newest first
	var active := false
	var a_node: Node3D
	var off_base := Vector3.ZERO
	var off_tip := Vector3.ZERO
	var im: ImmediateMesh
	var mat: StandardMaterial3D

	func _ready() -> void:
		top_level = true
		im = ImmediateMesh.new()
		mesh = im
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mat = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_use_as_albedo = true
		material_override = mat
		global_transform = Transform3D.IDENTITY

	func _process(_delta: float) -> void:
		global_transform = Transform3D.IDENTITY
		if active and a_node and a_node.is_visible_in_tree():
			pts.push_front([a_node.to_global(off_base), a_node.to_global(off_tip)])
			if pts.size() > 11:
				pts.pop_back()
		elif pts.size() > 0:
			pts.pop_back()
			if pts.size() > 0:
				pts.pop_back()
		im.clear_surfaces()
		if pts.size() < 2:
			return
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var n := pts.size()
		for i in n:
			var k := float(i) / float(n - 1)
			# bright white edge at the blade tip, cool cyan toward the hilt, fading out
			var fade := pow(1.0 - k, 1.4)
			im.surface_set_color(Color(0.62, 0.9, 1.0, 0.5 * fade))
			im.surface_add_vertex(pts[i][0].lerp(pts[i][1], 0.35 + k * 0.4))
			im.surface_set_color(Color(1.0, 1.0, 0.95, 0.95 * fade))
			im.surface_add_vertex(pts[i][1])
		im.surface_end()


## CONTRACT (used by Thornwood/bombs): a cartoon explosion at pos.
## Layered toon fireball, smoke ring, ground shockwave, debris, sparks, a light
## flash, a small camera shake when close, and a splash ring near sea level.
static var _ring_mesh: TorusMesh
static var _chunk_mesh: BoxMesh
static var _ball_mesh: SphereMesh
static var _hs_depth := 0
static var _hs_prev := 1.0

static func explosion(pos: Vector3, radius: float = 3.0) -> void:
	var r := _root()
	if r == null:
		return
	if _ball_mesh == null:
		_ball_mesh = Toon.sphere_mesh(1.0, -1.0, 14, 7)
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.86
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 28
		_ring_mesh.ring_segments = 4
		_chunk_mesh = Toon.box_mesh(Vector3(0.22, 0.16, 0.2))
	var b := Boom.new()
	r.add_child(b)
	b.global_position = pos
	b.setup(radius, _ball_mesh, _ring_mesh)
	# smoke puff ring
	var ns := 10
	for i in ns:
		var a := TAU * i / ns + randf() * 0.3
		var p := Puff.new()
		r.add_child(p)
		p.global_position = pos + Vector3(cos(a), 0.3, sin(a)) * radius * 0.35
		p.vel = Vector3(cos(a) * radius * 2.6, randf_range(0.8, 2.2), sin(a) * radius * 2.6)
		p.setup(puff_mesh(), Color("9a8f88").lerp(Color("d8cfc4"), randf()), radius * randf_range(0.22, 0.32), randf_range(0.7, 1.0))
	# rising smoke column
	for i in 4:
		var p := Puff.new()
		r.add_child(p)
		p.global_position = pos + Vector3(randf_range(-0.4, 0.4), radius * 0.4, randf_range(-0.4, 0.4)) * radius * 0.4
		p.vel = Vector3(randf_range(-0.6, 0.6), randf_range(2.5, 4.5), randf_range(-0.6, 0.6))
		p.setup(puff_mesh(), Color("7d726e"), radius * randf_range(0.3, 0.42), randf_range(0.9, 1.25))
	# flying debris chunks
	for i in 8:
		var p := Puff.new()
		r.add_child(p)
		p.global_position = pos + Vector3(0, 0.4, 0)
		var d := Vector3(randf_range(-1, 1), randf_range(0.6, 1.4), randf_range(-1, 1))
		p.vel = d * randf_range(5.0, 9.0) * clampf(radius / 3.0, 0.6, 1.6)
		p.gravity = 22.0
		p.grow = false
		p.spin = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		p.setup(_chunk_mesh, Color("5b4636") if i % 2 == 0 else Color("3e2f2c"), randf_range(0.8, 1.6), randf_range(0.8, 1.1))
	sparks(pos + Vector3(0, 0.6, 0), Color("ffd25a"), 12)
	sparks(pos + Vector3(0, 0.6, 0), Color("fff6d0"), 6)
	# splash ring if at the sea surface
	if absf(pos.y - Game.WATER_Y) < 1.5:
		splash(pos, true)
		if r.has_method("add_ring"):
			r.add_ring(pos, radius * 1.1)
	# camera shake + a hair of hit-stop when close
	if Game.player != null and is_instance_valid(Game.player):
		var pd: float = Game.player.global_position.distance_to(pos)
		var ra := clampf(1.0 - pd / (radius * 8.0), 0.0, 1.0)
		if ra > 0.0:
			Game.rumble(0.8 * ra, ra, 0.25 + 0.3 * ra)
	var rig = Game.rig
	if rig != null and is_instance_valid(rig) and rig.cam != null:
		var cam: Camera3D = rig.cam
		var dist := cam.global_position.distance_to(pos)
		var amt := clampf(1.0 - dist / (radius * 9.0), 0.0, 1.0)
		if amt > 0.0:
			_shake(cam, 0.35 * amt * clampf(radius / 3.0, 0.5, 1.5), 0.4)
			if amt > 0.5:
				hitstop(0.05)


static func _shake(cam: Camera3D, mag: float, dur: float) -> void:
	var tw := cam.create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(cam):
			return
		var m := mag * (1.0 - k) * (1.0 - k)
		cam.h_offset = sin(k * 71.0) * m
		cam.v_offset = cos(k * 53.0) * m * 0.8
	, 0.0, 1.0, dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(cam):
			cam.h_offset = 0.0
			cam.v_offset = 0.0)


## Hit-stop: freeze time for a few real-time frames (strong hits, explosions).
## Safe to overlap; time scale is restored by a timer that ignores time scale.
static func hitstop(dur := 0.06) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or DisplayServer.get_name() == "headless":
		return
	Game.rumble(0.6, minf(1.0, dur * 10.0), dur + 0.12)
	if _hs_depth == 0:
		_hs_prev = Engine.time_scale
	_hs_depth += 1
	Engine.time_scale = 0.05
	var t := tree.create_timer(dur, true, false, true)
	t.timeout.connect(func() -> void:
		_hs_depth = maxi(0, _hs_depth - 1)
		if _hs_depth == 0:
			Engine.time_scale = _hs_prev)


class Boom extends Node3D:
	var t := 0.0
	var rad := 3.0
	var balls: Array = []    # [MeshInstance3D, delay, peak scale, life]
	var ring: MeshInstance3D
	var light: OmniLight3D
	var smoke_mat: StandardMaterial3D

	func setup(radius: float, ball: Mesh, torus: Mesh) -> void:
		rad = radius
		# outer fireball cools from orange to sooty grey (own material, one per boom)
		smoke_mat = Toon.mat(Color("ff8a2a"), true, 0.6).duplicate()
		smoke_mat.next_pass = Toon.outline_mat()
		var layers := [
			[Toon.mat(Color("fffbe8"), false, 2.6), 0.0, 0.5, 0.16],
			[Toon.mat(Color("ffc93c"), false, 1.6), 0.04, 0.56, 0.4],
			[smoke_mat, 0.09, 0.64, 0.6],
		]
		for L in layers:
			var m := MeshInstance3D.new()
			m.mesh = ball
			m.material_override = L[0]
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.scale = Vector3.ONE * 0.01
			add_child(m)
			balls.append([m, L[1], rad * L[2], L[3]])
		# a few lumpy side puffs on the outer fireball
		for i in 4:
			var a := TAU * i / 4.0 + randf() * 0.6
			var m := MeshInstance3D.new()
			m.mesh = ball
			m.material_override = smoke_mat
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.position = Vector3(cos(a), randf_range(0.1, 0.5), sin(a)) * rad * 0.42
			m.scale = Vector3.ONE * 0.01
			add_child(m)
			balls.append([m, 0.1 + randf() * 0.05, rad * 0.34, 0.5])
		ring = MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = Toon.flat(Color(1.0, 0.95, 0.8, 0.85))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(0, 0.12, 0)
		ring.scale = Vector3(0.1, 0.4, 0.1)
		add_child(ring)
		light = OmniLight3D.new()
		light.light_color = Color(1.0, 0.72, 0.35)
		light.omni_range = rad * 5.0
		light.light_energy = 6.0
		light.shadow_enabled = false
		light.position = Vector3(0, rad * 0.4, 0)
		add_child(light)

	func _process(delta: float) -> void:
		t += delta
		if t > 0.8:
			queue_free()
			return
		for b in balls:
			var m: MeshInstance3D = b[0]
			var k: float = (t - float(b[1])) / float(b[3])
			if k <= 0.0:
				continue
			if k >= 1.0:
				m.visible = false
				continue
			# fast pop out, then a slow squash and shrink
			var grow := 1.0 - pow(1.0 - minf(k * 3.0, 1.0), 3.0)
			var s: float = float(b[2]) * grow * (1.0 - pow(k, 3.0)) + 0.001
			m.scale = Vector3(s, s * (1.0 - 0.25 * k), s)
			m.position.y += delta * rad * 0.5 * k
		smoke_mat.albedo_color = Color("ff8a2a").lerp(Color("6e6260"), clampf((t - 0.15) / 0.4, 0.0, 1.0))
		smoke_mat.emission_energy_multiplier = maxf(0.0, 0.8 - t * 2.0)
		var rk := clampf(t / 0.35, 0.0, 1.0)
		var rs := rad * (0.2 + 2.0 * (1.0 - pow(1.0 - rk, 2.0)))
		ring.scale = Vector3(rs, 0.5 * (1.0 - rk) + 0.05, rs)
		ring.visible = rk < 1.0
		light.light_energy = 6.0 * maxf(0.0, 1.0 - t / 0.3)
