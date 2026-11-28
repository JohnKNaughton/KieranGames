extends Node3D
## The Puddlewick Aquarium: a walk-through building on Puddlewick Zoo
## (zoo_island.gd). Origin = the front door sill; the hall runs to -Z.
##   Lobby (z 0..-12):    Sunlit Reef tank on the left (two MultiMesh boid
##                        schools, "Feed the fish"), Kelp Forest tank on the
##                        right (swaying kelp shader, a snoozy sea otter,
##                        garibaldi). Spots stamp "reef" / "kelp".
##   Tunnel (z -12..-28): walk-under glass tube through a big tank: Big
##                        Gulliver the whale shark, three rays and a swirling
##                        bait ball. "Wave at Gulliver" stamps "tunnel".
##   Jelly Room (z -28..-42): dark room, three glass columns + a wall tank
##                        of glowing jellies (one MultiMesh). "Hum to the
##                        jellies" changes their colours; stamps "jellies".
## Glass: one shared translucent toon material (faint tint + specular
## highlight) plus a few additive highlight streaks. No lights: tanks glow.
## Animation runs only while the camera is within ANIM_DIST.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const ZM = preload("res://scripts/zoo_models.gd")
const CM = preload("res://scripts/char_models.gd")
const Spot = preload("res://scripts/zoo_spot.gd")

const W := 13.0               # half width
const D := 42.0               # depth
const H := 7.0                # inside height
const T := 0.6                # wall thickness
const ANIM_DIST := 70.0
const REEF_MIN := Vector3(-12.2, 1.0, -10.6)
const REEF_MAX := Vector3(-8.5, 5.6, -1.8)
const KELP_X := 10.3
const TUN_Z0 := -12.0
const TUN_Z1 := -28.0
const TUN_R := 2.8
const REEF_N := 56
const BAIT_N := 60
const JELLY_COLS := [[Color("ff7ad9"), Color("7af0ff"), Color("c08aff")], [Color("ffd45a"), Color("ff8a5a"), Color("ff5a8a")], [Color("7aff9a"), Color("5ad1ff"), Color("eaffff")]]
const JELLY_TANKS := [Vector3(-6.5, 0, -35.5), Vector3(0, 0, -38.0), Vector3(6.5, 0, -35.5)]

var island
var deco: Node3D
var reef_mm: MultiMesh
var reef_pos: Array = []
var reef_vel: Array = []
var reef_goal := [Vector3.ZERO, Vector3.ZERO]
var feed_left := 0.0
var feed_at := Vector3.ZERO
var bait_mm: MultiMesh
var gari_mm: MultiMesh
var jelly_mm: MultiMesh
var jelly_base: Array = []    # [local pos, phase, tank index]
var jelly_palette := 0
var jelly_flash := 0.0
var whale: Node3D
var whale_t := 0.0
var whale_happy := 0.0
var rays: Array = []          # [Node3D, phase, radius, height, speed]
var otter: Node3D
var otter_t := 0.0
var spots := {}
var t := 0.0
var anim_ticks := 0           # tests: frames animated
var interior: Array = []      # fish, jellies, kelp, swimmers: hidden while the camera is far away
var _shown := true

static var _mats := {}


static func glass_mat() -> StandardMaterial3D:
	if _mats.has("glass"):
		return _mats["glass"]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.72, 0.93, 1.0, 0.13)
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.12
	m.metallic_specular = 1.0
	m.rim_enabled = true
	m.rim = 0.6
	m.rim_tint = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["glass"] = m
	return m


static func flat_mat(c: Color, alpha: float = 1.0, add: bool = false) -> StandardMaterial3D:
	var key := "%s|%.2f|%s" % [c.to_html(), alpha, add]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mats[key] = m
	return m


static func vc_flat() -> StandardMaterial3D:
	if _mats.has("vcflat"):
		return _mats["vcflat"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	_mats["vcflat"] = m
	return m


static func kelp_mat() -> ShaderMaterial:
	if _mats.has("kelp"):
		return _mats["kelp"]
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
varying vec3 vc;
void vertex() {
	float h = VERTEX.y;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = wp.x * 0.7 + wp.z * 0.5;
	VERTEX.x += sin(TIME * 1.3 + ph + h * 0.6) * 0.05 * h;
	VERTEX.z += cos(TIME * 1.1 + ph + h * 0.5) * 0.04 * h;
	vc = pow(COLOR.rgb, vec3(2.2));
}
void fragment() {
	ALBEDO = vc;
	ROUGHNESS = 0.9;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_mats["kelp"] = m
	return m


func _mi(mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


func _mm(mesh: Mesh, count: int, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	interior.append(mmi)
	return mm


func _wall(s: Vector3, pos: Vector3, c: Color) -> void:
	Toon.solid_box(deco, s, c, pos)


## A pane of glass with collision and two highlight streaks.
func _glass(s: Vector3, pos: Vector3, streaks: bool = true) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	add_child(sb)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = s
	cs.shape = sh
	sb.add_child(cs)
	_mi(Toon.box_mesh(s), glass_mat(), Vector3.ZERO, Vector3.ZERO, sb)
	if not streaks:
		return
	var along_x := s.x > s.z
	var span := s.x if along_x else s.z
	for k in 2:
		var q := QuadMesh.new()
		q.size = Vector2(0.18 + k * 0.2, s.y * 0.8)
		var off := (-0.25 + k * 0.12) * span
		var p := Vector3(off, 0, 0) if along_x else Vector3(0, 0, off)
		var rot := Vector3(0, 0, -18) if along_x else Vector3(0, 90, -18)
		var face := Vector3(0, 0, s.z * 0.5 + 0.02) if along_x else Vector3(s.x * 0.5 + 0.02, 0, 0)
		_mi(q, flat_mat(Color(1, 1, 1), 0.16, true), p + face, rot, sb)
		_mi(q, flat_mat(Color(1, 1, 1), 0.16, true), p - face, rot, sb)


func build(isl) -> void:
	island = isl
	name = "Aquarium"
	deco = Node3D.new()
	deco.name = "Static"
	add_child(deco)
	_shell()
	_reef_tank()
	_kelp_tank()
	_tunnel()
	_jelly_room()
	_lobby_bits()
	GM.bake(deco)
	# muffled tank hum + bubbles in the lobby and tunnel, a soft drone in the jelly room
	for e in [["audio_aquarium", Vector3(0, 3.0, -5.0)], ["audio_aquarium", Vector3(0, 2.0, -20.0)], ["audio_jelly", Vector3(0, 3.0, -35.0)]]:
		var em := Node3D.new()
		em.position = e[1]
		em.add_to_group(str(e[0]))
		add_child(em)


# ------------------------------------------------------------------ building

func _shell() -> void:
	var wall := Color("8fd8e8")
	var trim := Color("2f6fb0")
	var floor_c := Color("d9ccb0")
	# floor slab (also stops the island's lawn from showing through)
	_wall(Vector3(W * 2.0, 0.4, D), Vector3(0, -0.12, -D * 0.5), floor_c)
	# front wall with a door
	_wall(Vector3(W - 2.0, H, T), Vector3(-(W + 2.0) * 0.5, H * 0.5, 0), wall)
	_wall(Vector3(W - 2.0, H, T), Vector3((W + 2.0) * 0.5, H * 0.5, 0), wall)
	_wall(Vector3(4.0, H - 4.0, T), Vector3(0, 4.0 + (H - 4.0) * 0.5, 0), wall)
	# sides + back
	for sx in [-1.0, 1.0]:
		_wall(Vector3(T, H, D), Vector3(sx * W, H * 0.5, -D * 0.5), wall)
	_wall(Vector3(W * 2.0 + T, H, T), Vector3(0, H * 0.5, -D), wall)
	# roof + a wavy trim band + a big smiling fish on top
	_wall(Vector3(W * 2.0 + 1.4, 0.6, D + 1.4), Vector3(0, H + 0.3, -D * 0.5), trim)
	for k in 13:
		Toon.cyl(deco, 0.9, 0.9, 0.3, Color("fbf6ea"), Vector3(-W + k * (W / 6.0), H - 0.3, 0.45), Vector3(90, 0, 0), true, 12)
	_wall(Vector3(4.8, 0.4, 0.8), Vector3(0, 4.2, 0.6), trim)
	var big := ZM.puffer(Color("ffd23f"), 6.0)
	big.position = Vector3(-6, H + 1.9, -6)
	big.rotation.y = 0.5
	add_child(big)
	var ray := ZM.stingray(Color("7fb2e8"), 3.0, Color("fbf6ea"))
	ray.position = Vector3(6, H + 0.8, -10)
	ray.rotation = Vector3(-0.2, -0.6, 0.15)
	add_child(ray)
	var lbl := Toon.sign_label(self, "AQUARIUM", Vector3(0, H + 1.2, 1.2), 150, Color("ffffff"))
	lbl.outline_modulate = Color("2f6fb0")
	# portholes: round windows with a little fish swimming past in each
	var ports := [[Vector3(-8.5, 3.6, 0.32), 0.0], [Vector3(8.5, 3.6, 0.32), 0.0]]
	for k in 5:
		for sx in [-1.0, 1.0]:
			ports.append([Vector3(sx * (W + 0.32), 3.8, -5.0 - k * 8.0), sx * 90.0])
	var fcols := [Color("ffb02e"), Color("ff5d8f"), Color("7fd0ff"), Color("b8f07a")]
	for i in ports.size():
		var pp: Vector3 = ports[i][0]
		var ry: float = ports[i][1]
		Toon.add_mesh(deco, Toon.torus_mesh(0.95, 1.2), Color("2f6fb0"), pp, Vector3(90, ry, 0))
		var disc := CylinderMesh.new()
		disc.top_radius = 0.97
		disc.bottom_radius = 0.97
		disc.height = 0.05
		disc.radial_segments = 18
		_mi(disc, flat_mat(Color("5fd0ee")), pp, Vector3(90, ry, 0))
		var f := MeshInstance3D.new()
		f.mesh = ZM.fish_mesh(i % 2 == 1)
		f.material_override = flat_mat(fcols[i % fcols.size()])
		var out := Vector3(0, 0, 0.06).rotated(Vector3.UP, deg_to_rad(ry))
		f.position = pp + out + Vector3(0, -0.15 + (i % 3) * 0.15, 0)
		f.rotation_degrees = Vector3(0, ry + 90.0, 0)
		f.scale = Vector3.ONE * 2.6
		add_child(f)


func _water_wall(s: Vector3, pos: Vector3, top: Color, bot: Color) -> void:
	# a two-tone unshaded backdrop: tanks look lit from above
	var b := GM.begin()
	CM.box(b, Vector3(s.x, s.y * 0.5, s.z), bot, Vector3(0, -s.y * 0.25, 0))
	CM.box(b, Vector3(s.x, s.y * 0.5, s.z), top, Vector3(0, s.y * 0.25, 0))
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = vc_flat()
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _sunbeams(c: Vector3, n: int, span: Vector3) -> void:
	for k in n:
		var q := QuadMesh.new()
		q.size = Vector2(0.6 + (k % 3) * 0.3, span.y)
		var p := c + Vector3((float(k) / maxf(1.0, n - 1.0) - 0.5) * span.x, 0, (fmod(k * 0.37, 1.0) - 0.5) * span.z)
		_mi(q, flat_mat(Color("e8fbff"), 0.07, true), p, Vector3(0, 20 + k * 37, 14))


# ------------------------------------------------------------------ lobby tanks

func _reef_tank() -> void:
	var lo := REEF_MIN - Vector3(0.3, 0.4, 0.4)
	var hi := REEF_MAX + Vector3(0.0, 0.4, 0.4)
	var c := (lo + hi) * 0.5
	var sz := hi - lo
	_water_wall(Vector3(0.2, sz.y + 0.4, sz.z), Vector3(lo.x - 0.1, c.y, c.z), Color("5fd0ee"), Color("2a7fc0"))
	_water_wall(Vector3(sz.x, 0.2, sz.z), Vector3(c.x, hi.y + 0.1, c.z), Color("bff4ff"), Color("bff4ff"))
	_wall(Vector3(sz.x + 0.6, lo.y + 0.2, sz.z + 0.6), Vector3(c.x, (lo.y + 0.2) * 0.5 - 0.1, c.z), Color("f2dc9b"))
	for k in 2:
		_wall(Vector3(sz.x + 0.6, H, 0.5), Vector3(c.x, H * 0.5, lo.z - 0.25 if k == 0 else hi.z + 0.25), Color("2f6fb0"))
	_wall(Vector3(sz.x + 0.6, H - hi.y - 0.2, sz.z + 0.6), Vector3(c.x, hi.y + 0.2 + (H - hi.y - 0.2) * 0.5, c.z), Color("2f6fb0"))
	_glass(Vector3(0.12, sz.y, sz.z), Vector3(hi.x + 0.1, c.y, c.z))
	# coral garden on the tank floor
	var cols := [Color("ff7a8a"), Color("ffb35a"), Color("b45cff"), Color("5ae0b0"), Color("ffe14a")]
	for k in 12:
		var p := Vector3(lerpf(lo.x + 0.6, hi.x - 0.6, fmod(k * 0.61, 1.0)), lo.y + 0.4, lerpf(lo.z + 0.6, hi.z - 0.6, float(k) / 11.0))
		var cc: Color = cols[k % cols.size()]
		if k % 3 == 0:
			Toon.ball(deco, 0.45, cc, p + Vector3(0, 0.2, 0), Vector3(1, 0.7, 1))
		elif k % 3 == 1:
			for j in 3:
				Toon.cyl(deco, 0.06, 0.1, 0.8 + j * 0.3, cc, p + Vector3(j * 0.15 - 0.15, 0.4 + j * 0.15, 0), Vector3(0, 0, -20 + j * 20), true, 6)
		else:
			Toon.cyl(deco, 0.5, 0.2, 0.5, cc, p + Vector3(0, 0.25, 0), Vector3.ZERO, true, 10)
	_sunbeams(c + Vector3(0, 0, 0), 4, Vector3(2.0, sz.y, sz.z * 0.8))
	# the schools: two colours, one MultiMesh
	reef_mm = _mm(ZM.fish_mesh(), REEF_N, GM.vmat(false))
	for i in REEF_N:
		var p := Vector3(randf_range(REEF_MIN.x, REEF_MAX.x), randf_range(REEF_MIN.y, REEF_MAX.y), randf_range(REEF_MIN.z, REEF_MAX.z))
		reef_pos.append(p)
		reef_vel.append(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized())
		var col := Color("ffb02e") if i < REEF_N / 2 else Color("4fc3ff")
		if i % 9 == 0:
			col = Color("ff5d8f")
		reef_mm.set_instance_color(i, col)
		reef_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
	_info(Vector3(-7.4, 0, -4.0), 90.0, "SUNLIT REEF", "Two schools who refuse to merge. The orange ones think the blue ones are show-offs.")
	var sp = _spot("reef", "Feed the fish", Vector3(-7.3, 0.9, -6.2), _feed)
	sp.interact_radius = 2.4


func _kelp_tank() -> void:
	var lo := Vector3(8.5, 0.6, -10.8)
	var hi := Vector3(12.4, 6.0, -1.6)
	var c := (lo + hi) * 0.5
	var sz := hi - lo
	_water_wall(Vector3(0.2, sz.y + 0.4, sz.z), Vector3(hi.x + 0.1, c.y, c.z), Color("6fd6a8"), Color("1f6a6a"))
	_water_wall(Vector3(sz.x, 0.2, sz.z), Vector3(c.x, hi.y + 0.1, c.z), Color("d4ffe8"), Color("d4ffe8"))
	_wall(Vector3(sz.x + 0.4, lo.y + 0.2, sz.z + 0.6), Vector3(c.x, (lo.y + 0.2) * 0.5 - 0.1, c.z), Color("cdb98a"))
	for k in 2:
		_wall(Vector3(sz.x + 0.6, H, 0.5), Vector3(c.x, H * 0.5, lo.z - 0.25 if k == 0 else hi.z + 0.25), Color("2f6fb0"))
	_wall(Vector3(sz.x + 0.6, H - hi.y - 0.2, sz.z + 0.6), Vector3(c.x, hi.y + 0.2 + (H - hi.y - 0.2) * 0.5, c.z), Color("2f6fb0"))
	_glass(Vector3(0.12, sz.y, sz.z), Vector3(lo.x - 0.1, c.y, c.z))
	for k in 14:
		var p := Vector3(lerpf(lo.x + 0.5, hi.x - 0.4, fmod(k * 0.47, 1.0)), lo.y + 0.15, lerpf(lo.z + 0.5, hi.z - 0.5, float(k) / 13.0))
		var kmi := _mi(ZM.kelp_mesh(4.4 + fmod(k * 0.73, 1.0)), kelp_mat(), p, Vector3(0, k * 47.0, 0))
		kmi.add_to_group("zoo_kelp")
		interior.append(kmi)
		if k % 4 == 0:
			Toon.rock(deco, p + Vector3(0.3, 0.1, 0.3), 0.45, Color("7a7f8a"))
	_sunbeams(c, 3, Vector3(2.0, sz.y, sz.z * 0.8))
	# garibaldi: bright orange, lazy wanderers
	gari_mm = _mm(ZM.fish_mesh(true), 10, GM.vmat(false))
	for i in 10:
		gari_mm.set_instance_color(i, Color("ff7a1a"))
	# the snoozy sea otter floating on its back at the top, wrapped in kelp
	otter = CM.animal("otter", Color("7a5230"), 0.42, Color(0, 0, 0, 0))
	otter.position = Vector3(c.x, hi.y - 0.85, c.z)
	otter.rotation = Vector3(-PI * 0.5, PI * 0.5, 0)
	add_child(otter)
	interior.append(otter)
	_info(Vector3(7.4, 0, -4.0), -90.0, "KELP FOREST", "Home of Kelvin, a sea otter who holds hands with the kelp so he doesn't drift off in his sleep.")
	var sp = _spot("kelp", "Wave at Kelvin", Vector3(7.3, 0.9, -6.2), _wave_otter)
	sp.interact_radius = 2.4


# ------------------------------------------------------------------ tunnel

func _tunnel() -> void:
	var zc := (TUN_Z0 + TUN_Z1) * 0.5
	var tl := TUN_Z0 - TUN_Z1
	# the tank volume: blue walls, bright "surface" ceiling, sandy floor
	for sx in [-1.0, 1.0]:
		_water_wall(Vector3(0.2, H, tl), Vector3(sx * (W - T * 0.5 - 0.15), H * 0.5, zc), Color("4cc4ea"), Color("1d5fa0"))
	_water_wall(Vector3(W * 2.0 - 1.0, 0.2, tl), Vector3(0, H - 0.15, zc), Color("c8f6ff"), Color("c8f6ff"))
	_wall(Vector3(W * 2.0 - 1.0, 0.1, tl), Vector3(0, 0.05, zc), Color("e6d6a6"))
	for k in 10:
		var p := Vector3((5.0 + fmod(k * 0.53, 1.0) * 6.0) * (1.0 if k % 2 == 0 else -1.0), 0.1, lerpf(TUN_Z0 - 1.5, TUN_Z1 + 1.5, float(k) / 9.0))
		Toon.rock(deco, p, 0.6 + fmod(k * 0.31, 1.0) * 0.8, Color("8d8a99"))
		if k % 2 == 1:
			_mi(ZM.kelp_mesh(3.6), kelp_mat(), p + Vector3(0.8, 0, 0.4), Vector3(0, k * 31.0, 0))
	_sunbeams(Vector3(0, H * 0.5, zc), 6, Vector3(20.0, H, tl * 0.8))
	# divider at the lobby end: glass both sides of the tunnel mouth + over it
	for sx in [-1.0, 1.0]:
		var wx := (W - T - 2.7) * 0.5 + 2.7
		_glass(Vector3(W - T - 2.7, H, 0.12), Vector3(sx * wx, H * 0.5, TUN_Z0))
	_glass(Vector3(5.4, H - TUN_R - 0.3, 0.12), Vector3(0, TUN_R + 0.3 + (H - TUN_R - 0.3) * 0.5, TUN_Z0), false)
	# far end: an opaque dark wall into the jelly room
	var dark := Color("1d2340")
	for sx in [-1.0, 1.0]:
		_wall(Vector3(W - 2.7, H, T), Vector3(sx * ((W - 2.7) * 0.5 + 2.7), H * 0.5, TUN_Z1), dark)
	_wall(Vector3(5.4, H - TUN_R - 0.3, T), Vector3(0, TUN_R + 0.3 + (H - TUN_R - 0.3) * 0.5, TUN_Z1), dark)
	# the tube: a glass half-cylinder, ribs every few metres, a walkway strip
	var b := GM.begin()
	var seg := 18
	for k in seg:
		var a0 := PI * float(k) / seg
		var a1 := PI * float(k + 1) / seg
		var p0 := Vector3(cos(a0) * TUN_R, sin(a0) * TUN_R, 0)
		var p1 := Vector3(cos(a1) * TUN_R, sin(a1) * TUN_R, 0)
		GM.quad(b, p0 + Vector3(0, 0, TUN_Z0), p1 + Vector3(0, 0, TUN_Z0), p1 + Vector3(0, 0, TUN_Z1), p0 + Vector3(0, 0, TUN_Z1), Color.WHITE)
	var tube := MeshInstance3D.new()
	tube.mesh = GM.commit(b)
	tube.material_override = glass_mat()
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tube.position.y = 0.2
	add_child(tube)
	for k in 6:
		var z := lerpf(TUN_Z0 - 0.2, TUN_Z1 + 0.2, float(k) / 5.0)
		var rib := TorusMesh.new()
		rib.inner_radius = TUN_R - 0.06
		rib.outer_radius = TUN_R + 0.1
		rib.rings = 24
		rib.ring_segments = 6
		var rmi := _mi(rib, flat_mat(Color("2f6fb0")), Vector3(0, 0.2, z), Vector3(90, 0, 0))
		rmi.scale = Vector3(1, 1, 1)
	# collars at both tube mouths: fill the corners between the square
	# doorway (5.4 x 3.1 hole in the divider / dark wall) and the round tube
	var fb := GM.begin()
	var fr := 4.05     # reaches the doorway's top corners (2.7, 2.9 above the tube axis)
	for zz in [TUN_Z0 + 0.08, TUN_Z1 - 0.08]:
		for k in 24:
			var a0 := PI * float(k) / 24.0
			var a1 := PI * float(k + 1) / 24.0
			var i0 := Vector3(cos(a0) * (TUN_R - 0.04), sin(a0) * (TUN_R - 0.04), zz)
			var i1 := Vector3(cos(a1) * (TUN_R - 0.04), sin(a1) * (TUN_R - 0.04), zz)
			var o0 := Vector3(cos(a0) * fr, sin(a0) * fr, zz)
			var o1 := Vector3(cos(a1) * fr, sin(a1) * fr, zz)
			GM.quad(fb, i0, o0, o1, i1, Color.WHITE)
			GM.quad(fb, i0, i1, o1, o0, Color.WHITE)
	var collar := _mi(GM.commit(fb), flat_mat(Color("2f6fb0")), Vector3(0, 0.2, 0))
	collar.name = "TunnelCollar"
	_wall(Vector3(3.4, 0.04, tl), Vector3(0, 0.12, zc), Color("3f4f8a"))
	# invisible tube walls so Wren stays in the tunnel
	for sx in [-1.0, 1.0]:
		var sb := StaticBody3D.new()
		sb.position = Vector3(sx * (TUN_R - 0.25), 1.5, zc)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.3, 3.0, tl)
		cs.shape = sh
		sb.add_child(cs)
		add_child(sb)
	# Big Gulliver, three rays and a bait ball
	whale = ZM.whale_shark(0.72)
	add_child(whale)
	interior.append(whale)
	for i in 3:
		var r := ZM.stingray([Color("6a8fc8"), Color("8a7ab8"), Color("5aa0a8")][i], 1.5, Color("fbf6ea"))
		add_child(r)
		interior.append(r)
		rays.append([r, i * 2.1, 6.5 + i * 1.3, 1.2 + i * 1.25, 0.32 - i * 0.05])
	bait_mm = _mm(ZM.fish_mesh(), BAIT_N, GM.vmat(false))
	for i in BAIT_N:
		bait_mm.set_instance_color(i, Color("cfe0ea") if i % 5 != 0 else Color("8ab0d0"))
	_info(Vector3(-2.0, 0, TUN_Z0 + 1.2), 0.0, "THE BIG BLUE TUNNEL", "Big Gulliver is a whale shark. He is the size of a bus and eats only tiny shrimp. He is very polite about it.")
	var sp = _spot("tunnel", "Wave at Big Gulliver", Vector3(0, 0.9, zc), _wave_whale)
	sp.interact_radius = 3.0


# ------------------------------------------------------------------ jelly room

func _jelly_room() -> void:
	var dark := Color("1d2340")
	var zc := (TUN_Z1 + -D) * 0.5
	_water_wall(Vector3(W * 2.0 - 1.0, 0.2, D + TUN_Z1), Vector3(0, H - 0.15, zc), Color("101428"), Color("101428"))
	_wall(Vector3(W * 2.0 - 1.0, 0.1, D + TUN_Z1), Vector3(0, 0.05, zc), Color("2a2f55"))
	for sx in [-1.0, 1.0]:
		_water_wall(Vector3(0.2, H, D + TUN_Z1), Vector3(sx * (W - T * 0.5 - 0.15), H * 0.5, zc), Color("1a2048"), Color("0c1024"))
	_water_wall(Vector3(W * 2.0 - 1.0, H, 0.2), Vector3(0, H * 0.5, -D + T * 0.5 + 0.15), Color("1a2048"), Color("0c1024"))
	for sx in [-1.0, 1.0]:
		_water_wall(Vector3(W - 3.2, H, 0.2), Vector3(sx * ((W - 3.2) * 0.5 + 2.7), H * 0.5, TUN_Z1 - T * 0.5 - 0.15), Color("1a2048"), Color("0c1024"))
	_water_wall(Vector3(5.4, H - TUN_R - 0.3, 0.2), Vector3(0, TUN_R + 0.3 + (H - TUN_R - 0.3) * 0.5, TUN_Z1 - T * 0.5 - 0.15), Color("1a2048"), Color("1a2048"))
	var n := 0
	for ti in JELLY_TANKS.size():
		var tp: Vector3 = JELLY_TANKS[ti]
		Toon.solid(deco, Toon.cyl_mesh(1.6, 1.7, 0.6, 20), Color("c9a24a"), tp + Vector3(0, 0.3, 0))
		Toon.cyl(deco, 1.6, 1.6, 0.4, Color("c9a24a"), tp + Vector3(0, 5.9, 0), Vector3.ZERO, true, 20)
		var glow := CylinderMesh.new()
		glow.top_radius = 1.35
		glow.bottom_radius = 1.35
		glow.height = 5.1
		glow.radial_segments = 20
		_mi(glow, flat_mat(Color("1a3a7a"), 0.35, true), tp + Vector3(0, 3.15, 0))
		var gl := CylinderMesh.new()
		gl.top_radius = 1.45
		gl.bottom_radius = 1.45
		gl.height = 5.1
		gl.radial_segments = 20
		var gsb := StaticBody3D.new()
		gsb.position = tp + Vector3(0, 3.15, 0)
		add_child(gsb)
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 1.5
		sh.height = 5.1
		cs.shape = sh
		gsb.add_child(cs)
		_mi(gl, glass_mat(), Vector3.ZERO, Vector3.ZERO, gsb)
		for k in 7:
			jelly_base.append([tp + Vector3(cos(k * 2.3) * 0.7, 1.6 + k * 0.55, sin(k * 2.3) * 0.7), randf() * TAU, ti])
			n += 1
	# back wall tank
	var wl := Vector3(0, 0, -D + 1.6)
	_water_wall(Vector3(14.0, 4.6, 0.2), wl + Vector3(0, 3.3, -0.9), Color("2a3a8a"), Color("0e1a4a"))
	_glass(Vector3(14.0, 4.6, 0.12), wl + Vector3(0, 3.3, 0.6))
	_wall(Vector3(14.6, 1.0, 2.0), wl + Vector3(0, 0.5, -0.2), dark)
	for k in 12:
		jelly_base.append([wl + Vector3(-6.3 + k * 1.15, 1.9 + fmod(k * 0.57, 1.0) * 2.6, -0.2), randf() * TAU, k % 3])
	jelly_mm = _mm(ZM.jelly_mesh(), jelly_base.size(), vc_flat())
	_jelly_colours()
	_info(Vector3(-4.0, 0, TUN_Z1 - 2.0), 180.0, "THE JELLY ROOM", "Jellies have no brain, no heart and no bones. They are still the best dancers here. Hum and see!")
	var sp = _spot("jellies", "Hum to the jellies", Vector3(0, 0.9, -33.5), _hum)
	sp.interact_radius = 3.2


func _jelly_colours() -> void:
	var pal: Array = JELLY_COLS[jelly_palette % JELLY_COLS.size()]
	for i in jelly_base.size():
		jelly_mm.set_instance_color(i, (pal[int(jelly_base[i][2]) % pal.size()] as Color))


# ------------------------------------------------------------------ lobby

func _lobby_bits() -> void:
	# benches + a welcome mat
	for sx in [-1.0, 1.0]:
		Toon.solid_box(deco, Vector3(2.4, 0.45, 0.7), Color("a8743f"), Vector3(sx * 3.2, 0.25, -8.0))
	Toon.box(deco, Vector3(3.2, 0.04, 2.0), Color("e0453a"), Vector3(0, 0.1, -1.6))
	Toon.sign_label(self, "Puddlewick Aquarium  ~  please don't tap the glass (the fish tap back)", Vector3(0, 5.6, -11.6), 40, Color("ffffff"))


func _info(pos: Vector3, rot_y: float, title: String, text: String) -> void:
	Toon.box(deco, Vector3(0.1, 0.9, 0.1), Color("3a3f55"), pos + Vector3(0, 0.45, 0))
	Toon.box(deco, Vector3(1.1, 0.7, 0.08), Color("fbf6ea"), pos + Vector3(0, 1.1, 0), Vector3(-15, rot_y, 0))
	var l := Toon.sign_label(self, title, pos + Vector3(0, 1.75, 0), 34, Color("ffe14a"))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.set_meta("info", text)


func _spot(id: String, prompt: String, pos: Vector3, cb: Callable):
	var s = Spot.new()
	s.prompt_text = prompt
	s.exhibit = id
	s.on_use = cb
	s.position = pos
	add_child(s)
	spots[id] = s
	return s


# ------------------------------------------------------------------ reactions

func _feed() -> void:
	feed_left = 6.0
	feed_at = Vector3(lerpf(REEF_MIN.x, REEF_MAX.x, 0.7), REEF_MAX.y - 0.6, (REEF_MIN.z + REEF_MAX.z) * 0.5)
	Sfx.play_at("splash_small", global_position + feed_at)
	Game.hud.toast("You sprinkle some fish flakes. Both schools forget their feud. Briefly.", 3.0)
	island.stamp("reef")


func _wave_otter() -> void:
	otter_t = 2.5
	CM.emote(otter, "laugh")
	Sfx.play_at("pok", global_position + otter.position)
	Game.hud.toast("Kelvin wakes up, waves a sleepy paw, and taps a clam on his tummy. Tok tok!", 3.0)
	island.stamp("kelp")


func _wave_whale() -> void:
	whale_happy = 4.0
	CM.emote(whale, "laugh")
	Sfx.play_at("whale", global_position + whale.position, 0.05, -6.0)
	Game.hud.toast("Big Gulliver does a slow, happy barrel roll just for you.", 3.0)
	island.stamp("tunnel")


func _hum() -> void:
	jelly_palette += 1
	jelly_flash = 2.0
	_jelly_colours()
	Sfx.play("chirp", 0.05, -6.0)
	Game.hud.toast("You hum a little tune. The jellies change colour to match it!", 3.0)
	island.stamp("jellies")


# ------------------------------------------------------------------ runtime

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var near: bool = cam != null and cam.global_position.distance_to(global_position + Vector3(0, 0, -D * 0.5)) <= ANIM_DIST
	if near != _shown:
		_shown = near
		for n in interior:
			(n as Node3D).visible = near
	if near:
		tick(delta)


## One animation step (public so tests can drive it headless).
func tick(delta: float) -> void:
	t += delta
	anim_ticks += 1
	_reef_tick(delta)
	_tunnel_tick(delta)
	_jelly_tick(delta)
	# garibaldi wander + the otter bob
	for i in 10:
		var a := t * (0.25 + i * 0.03) + i * 1.7
		var p := Vector3(KELP_X + cos(a) * 1.2, 1.4 + i * 0.4 + sin(a * 1.7) * 0.3, -6.2 + sin(a) * 3.8)
		var fwd := Vector3(-sin(a), 0, cos(a))
		gari_mm.set_instance_transform(i, Transform3D(Basis.looking_at(-fwd, Vector3.UP).scaled(Vector3.ONE * 1.6), p))
	otter_t = maxf(0.0, otter_t - delta)
	if otter:
		otter.position.y = 4.55 + sin(t * 1.2) * 0.08 + (sin(t * 12.0) * 0.06 if otter_t > 0.0 else 0.0)


func _reef_tick(delta: float) -> void:
	feed_left = maxf(0.0, feed_left - delta)
	var cen := (REEF_MIN + REEF_MAX) * 0.5
	var half := (REEF_MAX - REEF_MIN) * 0.5
	for s in 2:
		reef_goal[s] = cen + Vector3(sin(t * 0.31 + s * 2.0) * half.x * 0.6, sin(t * 0.43 + s) * half.y * 0.6, cos(t * 0.27 + s * 3.0) * half.z * 0.75)
	var sums := [Vector3.ZERO, Vector3.ZERO]
	var vsum := [Vector3.ZERO, Vector3.ZERO]
	var half_n := REEF_N / 2
	for i in REEF_N:
		var s := 0 if i < half_n else 1
		sums[s] += reef_pos[i]
		vsum[s] += reef_vel[i]
	for i in REEF_N:
		var s := 0 if i < half_n else 1
		var p: Vector3 = reef_pos[i]
		var v: Vector3 = reef_vel[i]
		var centroid: Vector3 = sums[s] / float(half_n)
		var goal: Vector3 = feed_at if feed_left > 0.0 else reef_goal[s]
		var acc := (centroid - p) * 0.6 + ((vsum[s] as Vector3) / float(half_n) - v) * 0.8 + (goal - p).normalized() * (2.2 if feed_left > 0.0 else 0.7)
		# separation against a few neighbours
		for k in range(1, 6):
			var j := (i + k * 7) % REEF_N
			var d: Vector3 = p - reef_pos[j]
			var dl := d.length()
			if dl < 0.45 and dl > 0.001:
				acc += d / dl * (0.45 - dl) * 9.0
		# soft walls
		for ax in 3:
			if p[ax] < REEF_MIN[ax] + 0.3:
				acc[ax] += 6.0
			elif p[ax] > REEF_MAX[ax] - 0.3:
				acc[ax] -= 6.0
		v += acc * delta
		var sp := clampf(v.length(), 0.7, 2.4 if feed_left > 0.0 else 1.6)
		v = v.normalized() * sp
		p += v * delta
		p = p.clamp(REEF_MIN, REEF_MAX)
		reef_pos[i] = p
		reef_vel[i] = v
		var flat := Vector3(v.x, v.y * 0.4, v.z)
		if flat.length() < 0.01:
			flat = Vector3.BACK
		var bs := Basis.looking_at(-flat.normalized(), Vector3.UP).rotated(Vector3.UP, sin(t * 12.0 + i) * 0.12)
		reef_mm.set_instance_transform(i, Transform3D(bs, p))


func _tunnel_tick(delta: float) -> void:
	var zc := (TUN_Z0 + TUN_Z1) * 0.5
	whale_happy = maxf(0.0, whale_happy - delta)
	whale_t += delta * (0.13 if whale_happy <= 0.0 else 0.2)
	var a := whale_t
	var wp := Vector3(cos(a) * 7.6, 4.9 + sin(a * 2.0) * 0.35, zc + sin(a) * 4.0)
	var fwd := Vector3(-sin(a) * 7.6, cos(a * 2.0) * 0.7 * 0.35, cos(a) * 4.0).normalized()
	whale.position = wp
	whale.basis = Basis.looking_at(-fwd, Vector3.UP)
	if whale_happy > 0.0:
		whale.rotate_object_local(Vector3.BACK, (1.0 - whale_happy / 4.0) * TAU)
	var tail: Node3D = whale.get_node("Body/Tail")
	tail.rotation.y = sin(t * 1.6) * 0.35
	for r in rays:
		var n: Node3D = r[0]
		var ra := t * float(r[4]) + float(r[1])
		var rp := Vector3(cos(ra) * float(r[2]), float(r[3]) + sin(ra * 1.3) * 0.3, zc + sin(ra) * 5.0)
		var rf := Vector3(-sin(ra) * float(r[2]), 0, cos(ra) * 5.0).normalized()
		n.position = rp
		n.basis = Basis.looking_at(-rf, Vector3.UP).rotated(rf, -0.25)
		var flap := sin(t * 2.2 + float(r[1])) * 0.35
		var _gn1 := n.get_node("Body/WingL") as Node3D
		_gn1.rotation.z = -flap
		var _gn2 := n.get_node("Body/WingR") as Node3D
		_gn2.rotation.z = flap
	# the bait ball: two swirling rings either side of the tube
	for i in BAIT_N:
		var side := 1.0 if i % 2 == 0 else -1.0
		var k := float(i) / BAIT_N
		var ba := t * (0.9 + k * 0.4) * side + k * TAU * 7.0
		var rr := 1.0 + fmod(k * 13.0, 1.0) * 0.9
		var c := Vector3(side * 7.5, 2.6 + sin(t * 0.4 + side) * 0.5, zc + side * 2.0)
		var p := c + Vector3(cos(ba) * rr, sin(k * 31.0) * 0.8, sin(ba) * rr)
		var f := Vector3(-sin(ba), 0, cos(ba)) * side
		bait_mm.set_instance_transform(i, Transform3D(Basis.looking_at(-f, Vector3.UP), p))


func _jelly_tick(delta: float) -> void:
	jelly_flash = maxf(0.0, jelly_flash - delta)
	for i in jelly_base.size():
		var jb: Array = jelly_base[i]
		var ph: float = jb[1]
		var base: Vector3 = jb[0]
		var pulse := sin(t * 2.0 + ph)
		var p := base + Vector3(sin(t * 0.3 + ph) * 0.15, sin(t * 0.5 + ph) * 0.35 + maxf(0.0, pulse) * 0.1, cos(t * 0.27 + ph) * 0.15)
		var sq := 1.0 + pulse * 0.12 + (jelly_flash * 0.12)
		var bs := Basis.from_scale(Vector3(sq, 2.0 - sq, sq) * 0.9).rotated(Vector3.UP, ph + t * 0.2)
		jelly_mm.set_instance_transform(i, Transform3D(bs, p))


func debug_views() -> Array:
	var vs := [
		["84_aq_lobby", Vector3(0.5, 1.6, -1.0), Vector3(-9.5, 3.0, -6.0), 11.0],
		["85_aq_kelp", Vector3(4.5, 1.6, -4.5), Vector3(11.0, 3.4, -6.5), 11.0],
		["86_aq_tunnel", Vector3(0, 1.5, TUN_Z0 + 0.5), Vector3(0, 2.6, TUN_Z1), 11.0],
		["87_aq_tunnel_up", Vector3(0.3, 1.2, -18.0), Vector3(3.0, 5.0, -22.0), 11.0],
		["88_aq_jellies", Vector3(0, 1.6, TUN_Z1 - 1.0), Vector3(0, 3.0, -D + 1.0), 11.0],
	]
	var out: Array = []
	for v in vs:
		var pos: Vector3 = to_global(v[1])
		var look: Vector3 = to_global(v[2]) - pos
		out.append({"name": str(v[0]), "pos": pos, "yaw": atan2(-look.x, -look.z), "pitch": -0.1, "face": atan2(look.x, look.z), "time": float(v[3])})
	return out
