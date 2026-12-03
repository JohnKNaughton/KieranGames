extends Node3D
## Fall Dudes (cell 0,6, chart A7): one huge climb up a three-tier cake tower.
## Past the dock's gate everybody puffs up into a jumbo suit and runs, jumps,
## dives, shoves and grabs their way to the bell on top (falldudes_mode.gd:
## controls, views, HUD). This file draws the island (falldudes_map.gd is its
## shape) and runs every dude, the residents and the weapons. Nothing here is
## timed or scored and nobody gets hurt; the first climb pays rubies, then a
## count is kept. North is -z (the dock). Flags: fd_top, fd_summits.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Fx = preload("res://scripts/fx.gd")
const Map = preload("res://scripts/falldudes_map.gd")
const Dude = preload("res://scripts/falldudes_dude.gd")
const Bot = preload("res://scripts/falldudes_bot.gd")
const Suit = preload("res://scripts/falldudes_suit.gd")
const Snd = preload("res://scripts/falldudes_sfx.gd")
const Weapons = preload("res://scripts/falldudes_weapons.gd")

const ISLAND_NAME := "Fall Dudes"
const ACTIVE_R := 340.0            # the island sleeps when Wren is further off
const NEAR_R := 90.0               # residents run, and obstacles animate, this near a player
const FIRST_PRIZE := 100
const RESIDENTS := [
	{"name": "Dumpling", "look": {"species": "penguin", "pants": Color("2b2f45"), "hat": "none"}, "col": Color("ffafcc")},
	{"name": "Waffles", "look": {"species": "capybara", "pants": Color("6b4e3d"), "hat": "none", "body": "round"}, "col": Color("a0c4ff")},
	{"name": "Pickles", "look": {"species": "frog", "pants": Color("4a4e69"), "hat": "none"}, "col": Color("caffbf")},
	{"name": "Sir Bounce", "look": {"species": "rabbit", "pants": Color("7a5a9a"), "hat": "none"}, "col": Color("ffd6a5")},
	{"name": "Toast", "look": {"species": "otter", "pants": Color("5a4a6b"), "hat": "none"}, "col": Color("bdb2ff")},
	{"name": "Gus Jr.", "look": {"species": "human", "skin": Color("c98e6a"), "hair": Color("3a2a1a"), "pants": Color("3f6fd9"), "hat": "none", "hair_style": "spiky"}, "col": Color("fdffb6")},
]


## Somebody in a suit: Wren, a co-op helper or a resident.
class Who:
	var d                          # falldudes_dude.gd
	var kind := ""                 # player | helper | resident
	var who: Node3D = null         # the player / helper node (null for residents)
	var node: Node3D = null        # what is moved (the player / helper itself, or the resident root)
	var model: Node3D = null       # what is posed
	var suit := {}
	var ch: Node3D = null          # the character inside (lifted so the head pokes out)
	var ch_xf := Transform3D.IDENTITY
	var model_xf := Transform3D.IDENTITY
	var hidden: Array = []         # [node, was visible]
	var col := Color.WHITE
	var num := 0
	var name := ""
	var bot = null
	var act := {}                  # attack, grab, grab_held, jump (this tick's presses)
	var cd := 0.0
	var armed := true              # a new climb counts once it reaches the top
	var cheer := 0.0
	var msg := ""
	var msg_t := 0.0
	var hold_t := 0.0
	var mash := 0
	var summits := 0
	var near := true


var map
var whos: Array = []
var mode: Node = null
var weapons: Node3D = null
var awake := false
var clock := 0.0
var summit_count := 0              # (tests) summits reached this session
var bell_rings := 0
var bonk_count := 0
var _stage_awake: Array = []
var _stage_seen: Array = []
var _movers_nodes: Array = []      # [shape, node, extra]
var _fans: Array = []              # [zone, blades node, wind node]
var _bell: Node3D = null
var _bell_swing := 0.0
var _bell_cd := 0.0
var _confetti_t := 0.0
var _sound_gap := {}
var _world
var _belt_mat: ShaderMaterial
var _wind_mat: ShaderMaterial
var _mesh_cache := {}
var _builders := {}


# ====================================================================== build

func build_steps(w) -> Array:
	_world = w
	name = "FallDudesIsland"
	return [_b_map, _b_ground, _b_course.bind(-1, 2), _b_course.bind(3, 6), _b_course.bind(7, 10), _b_movers, _b_life]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


func _b_map() -> void:
	map = Map.new()
	map.build()
	for i in 11:
		_stage_awake.append(false)
		_stage_seen.append(false)
	Music.register_theme("falldudes", song(), "falldudes", 150.0, true)
	process_physics_priority = 10       # after Wren and the helpers have read their pads


func _b_ground() -> void:
	# grassy plaza disc in soft sectors, sandy beach ring, a skirt into the sea
	var b := GM.begin()
	var seg := 72
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		for k in 10:
			var r0 := Map.LAND_R * k / 10.0
			var r1 := Map.LAND_R * (k + 1) / 10.0
			var cl := Color("9be38a") if (i / 3 + k) % 2 == 0 else Color("b5ee9d")
			var p00 := Vector3(sin(a0) * r0, Map.G, -cos(a0) * r0)
			var p01 := Vector3(sin(a1) * r0, Map.G, -cos(a1) * r0)
			var p10 := Vector3(sin(a0) * r1, Map.G, -cos(a0) * r1)
			var p11 := Vector3(sin(a1) * r1, Map.G, -cos(a1) * r1)
			GM.tri(b, p00, p10, p11, cl, Vector3.UP)
			if k > 0:
				GM.tri(b, p00, p11, p01, cl, Vector3.UP)
		var rr := [Map.LAND_R, 104.0, 108.0, 111.0, Map.BEACH_R, 122.0]
		for k in rr.size() - 1:
			var ra: float = rr[k]
			var rb: float = rr[k + 1]
			var ya := Map.ground(sin(a0) * ra, -cos(a0) * ra) if ra < Map.BEACH_R else -2.2
			var yb := Map.ground(sin(a0) * rb, -cos(a0) * rb) if rb < Map.BEACH_R else -6.0
			var q0 := Vector3(sin(a0) * ra, ya, -cos(a0) * ra)
			var q1 := Vector3(sin(a1) * ra, ya, -cos(a1) * ra)
			var q2 := Vector3(sin(a1) * rb, yb, -cos(a1) * rb)
			var q3 := Vector3(sin(a0) * rb, yb, -cos(a0) * rb)
			var sc := Color("f6e3a8") if k < 4 else Color("e3c98a")
			GM.tri(b, q0, q3, q2, sc)
			GM.tri(b, q0, q2, q1, sc)
	_add_faces(b)
	var mi := GM.place(self, GM.commit(b), Vector3.ZERO, 0.0, false)
	mi.set_meta("_vr", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# dock posts, the gate arch, palms round the beach, a few flags
	var d := GM.begin()
	for k in 7:
		for sx in [-1.0, 1.0]:
			GM.add(d, Toon.cyl_mesh(0.25, 0.25, 4.5, 8), GM.xf(Vector3(3.0 * sx, -0.9, -102.0 - k * 5.6)), Color("7a5232"))
	GM.add(d, Toon.box_mesh(Vector3(13.0, 1.6, 0.6)), GM.xf(Vector3(0, Map.G + 7.4, Map.GATE_Z)), Color("ff6b6b"))
	GM.add(d, Toon.box_mesh(Vector3(13.6, 0.35, 0.8)), GM.xf(Vector3(0, Map.G + 8.3, Map.GATE_Z)), Color("ffd23f"))
	for sx in [-1.0, 1.0]:
		GM.add(d, Toon.sphere_mesh(0.9), GM.xf(Vector3(5.2 * sx, Map.G + 8.4, Map.GATE_Z)), Color("ffd23f"))
	_bake(d, map.shapes.filter(func(s): return s.area == "dock" or (s.stage == -1 and s.kind == Map.CYL and s.h.x < 1.0)), -1)
	_add_faces(d)
	var dm := GM.place(self, GM.commit(d), Vector3.ZERO, 0.0, true)
	dm.set_meta("_vr", true)
	_label("FALL DUDES", Vector3(0, Map.G + 7.4, Map.GATE_Z - 0.34), 180.0, 110, Color("fff6e0"))
	_label("BYE, DUDE!", Vector3(0, Map.G + 7.4, Map.GATE_Z + 0.34), 0.0, 90, Color("fff6e0"))
	for k in 14:
		var a := deg_to_rad(20.0 + k * 24.0)
		if absf(angle_difference(a, 0.0)) < 0.3:
			continue
		var pr := 104.0
		Toon.palm(self, Vector3(sin(a) * pr, Map.ground(sin(a) * pr, -cos(a) * pr), -cos(a) * pr), 5.0 + (k % 3), 12.0)
	Game.add_island_spot(ISLAND_NAME, global_position, 175.0)


## Static course pieces for stages [from, to] (-1 = the cake, decks, ramps).
func _b_course(from: int, to: int) -> void:
	if _belt_mat == null:
		_make_mats()
	for k in range(from, to + 1):
		var b := GM.begin()
		var list: Array = map.shapes.filter(func(s): return s.stage == k and s.mot == Map.M_NONE and s.look != "belt" and s.area != "dock" and not (k == -1 and s.kind == Map.CYL and s.h.x < 1.0))
		_bake(b, list, k)
		for i in map.deco.size():
			if map.deco_stage[i] == k:
				var e: Array = map.deco[i]
				GM.add(b, e[0], e[1], e[2])
		_add_faces(b)
		if (b["v"] as PackedVector3Array).is_empty():
			continue
		var mi := GM.place(self, GM.commit(b), Vector3.ZERO, 0.0, true)
		mi.set_meta("_vr", true)
		if k == -1:
			mi.add_to_group("cam_fade")
		# belts: their own nodes (moving stripes)
		for s in map.shapes:
			if s.stage == k and s.look == "belt":
				var bn := MeshInstance3D.new()
				bn.mesh = _shape_mesh(s, Color("4a4e69"))
				bn.material_override = _belt_mat
				var v: Vector3 = s.vec
				bn.set_instance_shader_parameter("flow", Vector2(v.x, v.z))
				bn.transform = s.xf
				bn.set_meta("_vr", true)
				add_child(bn)
				var trim := GM.begin()
				for sx in [-1.0, 1.0]:
					GM.add(trim, Toon.box_mesh(Vector3(0.2, 0.12, s.h.z * 2.0)), s.xf * Transform3D(Basis.IDENTITY, Vector3(sx * (s.h.x - 0.1), s.h.y + 0.04, 0)), s.alt)
				var tm := GM.place(self, GM.commit(trim), Vector3.ZERO, 0.0, false)
				tm.set_meta("_vr", true)
	for e in map.signs:
		var st: int = -1
		var p: Vector3 = e[1]
		for k2 in map.stage_c.size():
			if (map.stage_c[k2][0] as Vector3).distance_to(p) < float(map.stage_c[k2][1]) + 5.0:
				st = k2
		if st >= from and st <= to or (from == -1 and str(e[0]) == "SHORTCUT?" and get_node_or_null("SignsDone") == null):
			pass
	if to >= 10:
		for e in map.signs:
			var yaw: float = rad_to_deg(float(e[2]))
			_label(str(e[0]), e[1] + Vector3(0, 0, 0), yaw + 180.0, 72, Color.WHITE, str(e[0]) == "SHORTCUT?")
			if str(e[0]) != "SHORTCUT?":
				var bs := Basis(Vector3.UP, float(e[2]))
				_label(str(e[0]), (e[1] as Vector3) + bs.z * 0.36, yaw, 72, Color.WHITE)


func _make_mats() -> void:
	var sh := Shader.new()
	sh.code = BELT_SHADER
	_belt_mat = ShaderMaterial.new()
	_belt_mat.shader = sh
	var sw := Shader.new()
	sw.code = WIND_SHADER
	_wind_mat = ShaderMaterial.new()
	_wind_mat.shader = sw


const BELT_SHADER := "
shader_type spatial;
render_mode diffuse_toon, specular_toon;
instance uniform vec2 flow = vec2(0.0, 1.0);
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	float sp = length(flow);
	vec2 d = sp > 0.01 ? flow / sp : vec2(0.0, 1.0);
	vec2 side = vec2(d.y, -d.x);
	float along = dot(lp.xz, d) - TIME * sp;
	float chev = fract(along * 0.6 + abs(dot(lp.xz, side)) * 0.35);
	float on = step(0.62, chev);
	vec3 base = vec3(0.17, 0.18, 0.27);
	vec3 c = mix(base, vec3(1.0, 0.85, 0.25), on * step(0.9, abs(NORMAL.y) + 0.2));
	ALBEDO = pow(c, vec3(2.2));
	ROUGHNESS = 0.8;
}
"

const WIND_SHADER := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
instance uniform vec3 flow = vec3(1.0, 0.0, 0.0);
instance uniform float strength = 1.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec3 d = normalize(flow + vec3(0.0001));
	float along = dot(lp, d) * 0.7 - TIME * 3.2;
	vec3 ac = abs(d);
	vec2 across = ac.y > 0.5 ? lp.xz : (ac.x > 0.5 ? lp.yz : lp.xy);
	float lane = fract(across.x * 1.7 + floor(across.y * 1.3) * 0.37);
	float streak = smoothstep(0.75, 1.0, fract(along + lane * 3.1)) * step(0.55, fract(across.y * 1.3));
	ALBEDO = vec3(0.85, 0.95, 1.0);
	ALPHA = streak * 0.55 * strength;
}
"


## Bakes static shapes into builder b, in their colours, with tidy trims.
func _bake(b: Dictionary, list: Array, k: int) -> void:
	var sc: Color = Map.STAGES[clampi(k, 0, 9)]["col"] if k >= 0 else Color("ffbe0b")
	for s in list:
		var xf: Transform3D = s.xf
		match s.kind:
			Map.BOX:
				if s.look == "net":
					_net_mesh(b, s)
					continue
				GM.add(b, Toon.box_mesh(s.h * 2.0), xf, s.col)
				if xf.basis.y.y > 0.8 and s.h.z > 1.2 and s.h.x > 0.9 and s.surf != Map.S_PAD:
					# coloured edges along the run: lanes read at a glance
					var tc: Color = s.alt if s.alt != s.col.lightened(0.35) else sc
					if s.surf == Map.S_GOO:
						tc = Color("ffd6ef")
					for sx in [-1.0, 1.0]:
						GM.add(b, Toon.box_mesh(Vector3(0.36, 0.08, s.h.z * 2.0 - 0.1)), xf * Transform3D(Basis.IDENTITY, Vector3(sx * (s.h.x - 0.18), s.h.y + 0.03, 0)), tc)
				if s.surf == Map.S_PAD:
					_chevrons(b, xf * Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.03, 0)), s.vec, minf(s.h.x, 2.5), Color("ff3b5c"))
				if s.surf == Map.S_GOO:
					for j in int(s.h.x * s.h.z * 0.25):
						var rp := Vector3(fposmod(j * 2.37, s.h.x * 2.0) - s.h.x, s.h.y + 0.02, fposmod(j * 3.71, s.h.z * 2.0) - s.h.z)
						GM.add(b, Toon.cyl_mesh(0.35, 0.45, 0.06, 10), xf * Transform3D(Basis.IDENTITY, rp), Color("ff8fd0"))
			Map.CYL:
				var big: bool = s.h.x > 12.0
				if big:
					_quilt(b, s)
					continue
				GM.add(b, Toon.cyl_mesh(s.h.x, s.h.x * (0.86 if s.h.x > 3.0 else 1.0), s.h.y * 2.0, 28 if s.h.x > 3.0 else 14), xf, s.col)
				if s.h.x > 3.0:
					# decks and cushions: a coloured rim and a cream middle
					GM.add(b, Toon.cyl_mesh(s.h.x - 0.05, s.h.x - 0.05, 0.08, 28), xf * Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.02, 0)), s.alt)
					GM.add(b, Toon.cyl_mesh(s.h.x * 0.72, s.h.x * 0.72, 0.1, 28), xf * Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.04, 0)), Color("fff6e0") if s.col != Color("fff6e0") else s.col.darkened(0.05))
				if s.surf == Map.S_PAD:
					_chevrons(b, xf * Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.03, 0)), s.vec, s.h.x * 0.8, Color("ff3b5c"))
				elif s.surf == Map.S_BOUNCE:
					GM.add(b, Toon.cyl_mesh(s.h.x * 0.75, s.h.x * 0.75, 0.1, 18), xf * Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.03, 0)), Color("fff6e0"))
					GM.add(b, Toon.cyl_mesh(s.h.x * 0.35, s.h.x * 0.35, 0.12, 14), xf * Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.05, 0)), s.col)
				elif s.bonk > 0.0:
					for j in 3:
						GM.add(b, Toon.cyl_mesh(s.h.x + 0.04, s.h.x + 0.04, 0.16, 14), xf * Transform3D(Basis.IDENTITY, Vector3(0, -s.h.y + (j + 0.5) * s.h.y * 2.0 / 3.0, 0)), Color("fff6e0"))
			Map.CAP:
				GM.add(b, Toon.capsule_mesh(s.h.x, (s.h.y + s.h.x) * 2.0), xf, s.col)
			Map.BALL:
				GM.add(b, Toon.sphere_mesh(s.h.x), xf, s.col)
	if k == 10:
		_throne(b)


## Arrows on a pad / strip, pointing where it throws you.
func _chevrons(b: Dictionary, xf: Transform3D, vec: Vector3, r: float, col: Color) -> void:
	var d := Vector3(vec.x, 0, vec.z)
	var lb := xf.basis.inverse()
	var ld: Vector3 = lb * d
	ld.y = 0.0
	if ld.length() < 0.3:
		GM.add(b, Toon.cyl_mesh(r * 0.5, r * 0.5, 0.06, 16), xf, col)
		return
	ld = ld.normalized()
	var side := Vector3(ld.z, 0, -ld.x)
	for k in 2:
		var o := ld * (k * 0.7 - 0.5) * r
		var tip := o + ld * r * 0.55
		GM.tri(b, xf * (o - side * r * 0.5), xf * tip, xf * (o + side * r * 0.5), col, xf.basis.y)
		GM.tri(b, xf * (o - side * r * 0.5), xf * (o + side * r * 0.5), xf * tip, col, -xf.basis.y)


## A net: a checked top, a coloured frame.
func _net_mesh(b: Dictionary, s) -> void:
	var xf: Transform3D = s.xf
	var nx := maxi(2, int(s.h.x * 2.0 / 1.6))
	var nz := maxi(2, int(s.h.z * 2.0 / 1.6))
	var y: float = s.h.y
	for i in nx:
		for j in nz:
			var x0: float = -s.h.x + s.h.x * 2.0 * i / nx
			var x1: float = -s.h.x + s.h.x * 2.0 * (i + 1) / nx
			var z0: float = -s.h.z + s.h.z * 2.0 * j / nz
			var z1: float = -s.h.z + s.h.z * 2.0 * (j + 1) / nz
			var cl: Color = Color("fff6e0") if (i + j) % 2 == 0 else s.alt.lightened(0.45)
			GM.quad(b, xf * Vector3(x0, y, z0), xf * Vector3(x1, y, z0), xf * Vector3(x1, y, z1), xf * Vector3(x0, y, z1), cl)
			GM.quad(b, xf * Vector3(x0, -y, z0), xf * Vector3(x0, -y, z1), xf * Vector3(x1, -y, z1), xf * Vector3(x1, -y, z0), cl.darkened(0.3))
	for sz in [-1.0, 1.0]:
		GM.add(b, Toon.box_mesh(Vector3(s.h.x * 2.0, 0.3, 0.3)), xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, sz * s.h.z)), s.alt)


## The cake's tiers: soft vertical quilting, a striped icing rim on top.
func _quilt(b: Dictionary, s) -> void:
	var xf: Transform3D = s.xf
	var r: float = s.h.x
	var hy: float = s.h.y
	var seg := 64
	var c1: Color = s.col
	var c2: Color = s.col.darkened(0.08)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var lobe := 0.985 + 0.015 * sin(a0 * seg * 0.5)
		var p0 := Vector3(sin(a0) * r * lobe, -hy, cos(a0) * r * lobe)
		var p1 := Vector3(sin(a1) * r, -hy, cos(a1) * r)
		var cl := c1 if (i / 2) % 2 == 0 else c2
		GM.quad(b, xf * p0, xf * Vector3(p0.x, hy, p0.z), xf * Vector3(p1.x, hy, p1.z), xf * p1, cl)
		# top: rings
		var rings := [r, r - 1.2, r - 2.4, r * 0.55, 0.0]
		for k in rings.size() - 1:
			var ra: float = rings[k]
			var rb: float = rings[k + 1]
			var tc: Color = Color("fff6e0") if k == 1 else (Color("ff9fb2") if k == 0 else s.col.lightened(0.3 if k == 2 else 0.15))
			if (i % 2 == 0) and k == 0:
				tc = Color("ffffff")
			var q0 := Vector3(sin(a0) * ra, hy, cos(a0) * ra)
			var q1 := Vector3(sin(a1) * ra, hy, cos(a1) * ra)
			var q2 := Vector3(sin(a1) * rb, hy, cos(a1) * rb)
			var q3 := Vector3(sin(a0) * rb, hy, cos(a0) * rb)
			GM.tri(b, xf * q0, xf * q2, xf * q1, tc, Vector3.UP)
			if rb > 0.0:
				GM.tri(b, xf * q0, xf * q3, xf * q2, tc, Vector3.UP)
	# icing drips under the rim
	for i in 32:
		var a := TAU * (i + 0.5) / 32.0
		GM.add(b, Toon.sphere_mesh(0.9, 2.6, 8, 4), xf * Transform3D(Basis.IDENTITY, Vector3(sin(a) * r, hy - 0.7 - (i % 3) * 0.35, cos(a) * r)), Color("ff9fb2"))


func _throne(b: Dictionary) -> void:
	var at := Vector3(0, Map.SUMMIT_Y, -6.5)
	GM.add(b, Toon.sphere_mesh(0.45), GM.xf(at + Vector3(-1.6, 4.2, -1.0)), Color("ffd23f"))
	GM.add(b, Toon.sphere_mesh(0.45), GM.xf(at + Vector3(1.6, 4.2, -1.0)), Color("ffd23f"))
	GM.add(b, Toon.box_mesh(Vector3(0.5, 1.0, 2.2)), GM.xf(at + Vector3(-1.7, 1.4, 0)), Color("ffd23f"))
	GM.add(b, Toon.box_mesh(Vector3(0.5, 1.0, 2.2)), GM.xf(at + Vector3(1.7, 1.4, 0)), Color("ffd23f"))
	GM.add(b, Toon.box_mesh(Vector3(3.0, 0.3, 2.0)), GM.xf(at + Vector3(0, 0.95, 0.1)), Color("ff6b6b"))
	# the bell's crossbar
	GM.add(b, Toon.box_mesh(Vector3(8.2, 0.6, 0.6)), GM.xf(Vector3(0, Map.SUMMIT_Y + 7.2, Map.BELL.z)), Color("ffbe0b"))
	_label("TOP DUDE", Vector3(0, Map.SUMMIT_Y + 8.0, Map.BELL.z), 0.0, 90, Color("fff6e0"), true)


func _add_faces(b: Dictionary) -> void:
	var v: PackedVector3Array = b["v"]
	var ii: PackedInt32Array = b["i"]
	if ii.is_empty():
		return
	var f := PackedVector3Array()
	f.resize(ii.size())
	for k in ii.size():
		f[k] = v[ii[k]]
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("grassy", false)
	body.set_meta("no_climb", true)
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(f)
	cs.shape = sh
	body.add_child(cs)
	add_child(body)


func _label(text: String, p: Vector3, yaw: float, size: int, col: Color, bill := false) -> void:
	var l: Label3D = Toon.sign_label(self, text, p, size, col)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if bill else BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation.y = deg_to_rad(yaw)
	l.no_depth_test = false
	l.double_sided = false
	l.pixel_size = 0.009 if bill else 0.012
	l.visibility_range_end = 150.0


# ---------------------------------------------------------------- movers

func _b_movers() -> void:
	map.set_all(0.0)
	for s in map.movers:
		var n := MeshInstance3D.new()
		var extra: Node3D = null
		match s.look:
			"hammer":
				n.mesh = _cached("hammer|%.2f|%.2f" % [s.loc.origin.y, s.h.x], func(): return _hammer_mesh(s))
			"glove":
				n.mesh = _cached("glove", func(): return _glove_mesh())
				extra = MeshInstance3D.new()
				(extra as MeshInstance3D).mesh = _cached("spring", func(): return _spring_mesh())
				(extra as MeshInstance3D).material_override = GM.vmat(true)
				extra.set_meta("_vr", true)
				add_child(extra)
			"log":
				n.mesh = _cached("log|%.2f|%.2f" % [s.h.x, s.h.y], func(): return _log_mesh(s))
			"ball":
				n.mesh = _cached("ball|%.2f" % s.h.x, func(): return _ball_mesh(s))
			_:
				n.mesh = _shape_mesh(s, s.col)
		n.material_override = GM.vmat(true)
		n.set_meta("_vr", true)
		add_child(n)
		s.node = n
		_movers_nodes.append([s, n, extra])
	for z in map.zones:
		var fan := Node3D.new()
		var blades := MeshInstance3D.new()
		blades.mesh = _cached("blades", func(): return _blade_mesh())
		blades.material_override = GM.vmat(true)
		fan.add_child(blades)
		fan.position = z["fan"]
		var draft: bool = z.get("draft", false)
		if not draft:
			var to_c: Vector3 = (z["xf"] as Transform3D).origin - (z["fan"] as Vector3)
			fan.basis = Basis.looking_at(Vector3(to_c.x, 0, to_c.z).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
		add_child(fan)
		var wind := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = (z["h"] as Vector3) * 2.0
		wind.mesh = bm
		wind.material_override = _wind_mat
		wind.transform = z["xf"]
		wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flow: Vector3 = (z["xf"] as Transform3D).basis.inverse() * ((z["acc"] as Vector3).normalized() if not draft else Vector3.UP)
		wind.set_instance_shader_parameter("flow", flow)
		wind.set_meta("_vr", true)
		add_child(wind)
		_fans.append([z, blades, wind])
	# the bell
	_bell = Node3D.new()
	_bell.position = Vector3(0, Map.SUMMIT_Y + 7.0, Map.BELL.z)
	var bb := GM.begin()
	GM.add(bb, Toon.cyl_mesh(0.9, 2.0, 2.6, 20), GM.xf(Vector3(0, -2.2, 0)), Color("ffd23f"))
	GM.add(bb, Toon.cyl_mesh(2.05, 2.05, 0.3, 20), GM.xf(Vector3(0, -3.4, 0)), Color("ff9f1c"))
	GM.add(bb, Toon.sphere_mesh(0.95), GM.xf(Vector3(0, -0.9, 0)), Color("ffd23f"))
	GM.add(bb, Toon.sphere_mesh(0.4), GM.xf(Vector3(0, -3.7, 0)), Color("ff6b6b"))
	var bmi := GM.place(_bell, GM.commit(bb), Vector3.ZERO, 0.0, true)
	bmi.set_meta("_vr", true)
	add_child(_bell)


func _cached(key: String, make: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make.call()
	return _mesh_cache[key]


func _shape_mesh(s, col: Color) -> Mesh:
	var key := "%d|%s|%s|%s" % [s.kind, str(s.h), col.to_html(), s.look]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var b := GM.begin()
	match s.kind:
		Map.BOX:
			GM.add(b, Toon.box_mesh(s.h * 2.0), Transform3D.IDENTITY, col)
			if s.look == "tile":
				GM.add(b, Toon.box_mesh(Vector3(s.h.x * 2.0 - 0.5, 0.06, s.h.z * 2.0 - 0.5)), Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.02, 0)), s.alt)
			elif s.look == "tilt":
				for j in 5:
					GM.add(b, Toon.box_mesh(Vector3(s.h.x * 2.0 - 0.2, 0.06, 0.4)), Transform3D(Basis.IDENTITY, Vector3(0, s.h.y + 0.02, -s.h.z + (j + 0.5) * s.h.z * 0.4)), s.alt)
			elif s.look == "slam":
				GM.add(b, Toon.box_mesh(Vector3(s.h.x * 2.0 + 0.1, 0.2, s.h.z * 2.0 + 0.1)), Transform3D(Basis.IDENTITY, Vector3(0, -s.h.y + 0.1, 0)), Color("ffd23f"))
			elif s.bonk > 0.0 and s.h.x > 2.0:
				# spinning bars: candy stripes and soft ends
				var n := int(s.h.x * 2.0 / 1.2)
				for j in n:
					if j % 2 == 1:
						GM.add(b, Toon.box_mesh(Vector3(0.6, s.h.y * 2.0 + 0.04, s.h.z * 2.0 + 0.04)), Transform3D(Basis.IDENTITY, Vector3(-s.h.x + (j + 0.5) * s.h.x * 2.0 / n, 0, 0)), Color("fff6e0"))
				for sx in [-1.0, 1.0]:
					GM.add(b, Toon.sphere_mesh(s.h.y * 1.4), Transform3D(Basis.IDENTITY, Vector3(sx * s.h.x, 0, 0)), Color("ffd23f"))
			elif s.mot == Map.M_SLIDE and s.h.y > 1.0:
				# sliding walls: stripes so the motion reads
				for j in 3:
					GM.add(b, Toon.box_mesh(Vector3(s.h.x * 2.0 + 0.04, 0.25, s.h.z * 2.0 + 0.04)), Transform3D(Basis.IDENTITY, Vector3(0, -s.h.y + (j + 0.5) * s.h.y * 2.0 / 3.0, 0)), s.alt)
		Map.CYL:
			GM.add(b, Toon.cyl_mesh(s.h.x, s.h.x, s.h.y * 2.0, 18), Transform3D.IDENTITY, col)
		Map.CAP:
			GM.add(b, Toon.capsule_mesh(s.h.x, (s.h.y + s.h.x) * 2.0), Transform3D.IDENTITY, col)
		Map.BALL:
			GM.add(b, Toon.sphere_mesh(s.h.x), Transform3D.IDENTITY, col)
	_mesh_cache[key] = GM.commit(b)
	return _mesh_cache[key]


## In the pivot's frame: an arm down to the head, a striped barrel head.
func _hammer_mesh(s) -> Mesh:
	var b := GM.begin()
	var lo: Vector3 = s.loc.origin
	GM.add(b, Toon.cyl_mesh(0.16, 0.16, absf(lo.y), 8), Transform3D(Basis.IDENTITY, lo * 0.5), Color("fff6e0"))
	GM.add(b, Toon.sphere_mesh(0.45), Transform3D.IDENTITY, Color("ffd23f"))
	var hb: Basis = s.loc.basis
	GM.add(b, Toon.capsule_mesh(s.h.x, (s.h.y + s.h.x) * 2.0), Transform3D(hb, lo), s.col)
	for sy in [-1.0, 0.0, 1.0]:
		GM.add(b, Toon.cyl_mesh(s.h.x + 0.05, s.h.x + 0.05, 0.25, 16), Transform3D(hb, lo + hb.y * (sy * s.h.y * 0.7)), Color("fff6e0"))
	return GM.commit(b)


func _glove_mesh() -> Mesh:
	var b := GM.begin()
	GM.add(b, Toon.sphere_mesh(0.75, 1.3, 16, 8), GM.xf(Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.95, 1.1)), Color("ff3b5c"))
	GM.add(b, Toon.sphere_mesh(0.3, 0.55, 10, 6), GM.xf(Vector3(0.55, 0.25, 0.2)), Color("ff3b5c"))
	GM.add(b, Toon.cyl_mesh(0.55, 0.55, 0.35, 14), GM.xf(Vector3(0, 0, 0), Vector3(0, 0, 90)), Color("fff6e0"))
	return GM.commit(b)


func _spring_mesh() -> Mesh:
	var b := GM.begin()
	for k in 6:
		GM.add(b, Toon.torus_mesh(0.18, 0.3), GM.xf(Vector3(0, 0, (k + 0.5) / 6.0), Vector3(90, 0, 0)), Color("c0c4d6"))
	return GM.commit(b)


func _log_mesh(s) -> Mesh:
	var b := GM.begin()
	GM.add(b, Toon.capsule_mesh(s.h.x, (s.h.y + s.h.x) * 2.0), Transform3D.IDENTITY, s.col)
	for k in 4:
		var a := k * TAU / 4.0
		GM.add(b, Toon.box_mesh(Vector3(0.3, s.h.y * 2.0, 0.12)), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a), 0, cos(a)) * (s.h.x - 0.02)), s.col.darkened(0.35))
	for sy in [-1.0, 1.0]:
		GM.add(b, Toon.cyl_mesh(s.h.x * 0.7, s.h.x * 0.7, 0.1, 14), Transform3D(Basis.IDENTITY, Vector3(0, sy * (s.h.y + s.h.x * 0.75), 0)), Color("f2d8b4"))
	return GM.commit(b)


func _ball_mesh(s) -> Mesh:
	var b := GM.begin()
	GM.add(b, Toon.sphere_mesh(s.h.x, -1.0, 18, 10), Transform3D.IDENTITY, s.col)
	GM.add(b, Toon.torus_mesh(s.h.x - 0.08, s.h.x + 0.06), GM.xf(Vector3.ZERO, Vector3(0, 0, 90)), Color("fff6e0"))
	GM.add(b, Toon.torus_mesh(s.h.x - 0.08, s.h.x + 0.06), GM.xf(Vector3.ZERO, Vector3(90, 0, 0)), Color("fff6e0"))
	return GM.commit(b)


func _blade_mesh() -> Mesh:
	var b := GM.begin()
	GM.add(b, Toon.sphere_mesh(0.4), Transform3D.IDENTITY, Color("ffd23f"))
	for k in 4:
		var a := k * TAU / 4.0
		GM.add(b, Toon.box_mesh(Vector3(0.5, 0.08, 1.5)), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.FORWARD, 0.35), Vector3(sin(a), 0, cos(a)) * 0.9), Color("fff6e0"))
	return GM.commit(b)


# ---------------------------------------------------------------- life

func _b_life() -> void:
	weapons = Weapons.new()
	add_child(weapons)
	weapons.setup(self)
	for i in RESIDENTS.size():
		var e: Dictionary = RESIDENTS[i]
		var root := Node3D.new()
		root.name = "Res%d" % i
		add_child(root)
		var model := Node3D.new()
		root.add_child(model)
		var ch: Node3D = CM.person(e["look"])
		model.add_child(ch)
		var w = _new_who("resident", null, root, model, ch, e["col"], 0, e["name"])
		w.bot = Bot.new(map, 0.45, 100 + i)
		var j := clampi(int(float(i) / RESIDENTS.size() * (map.route.size() - 8)) + 3, 0, map.route.size() - 1)
		w.bot.i = j
		w.d.place(map.route[j].p + Vector3(0, 0.2, 0), 0.0)
		w.bot.resync(w.d)
	mode = load("res://scripts/falldudes_mode.gd").attach(self)


func _new_who(kind: String, who: Node3D, node: Node3D, model: Node3D, ch: Node3D, col: Color, num: int, nm: String):
	var w := Who.new()
	w.kind = kind
	w.who = who
	w.node = node
	w.model = model
	w.ch = ch
	w.col = col
	w.num = num
	w.name = nm
	w.d = Dude.new()
	w.d.map = map
	w.d.num = num
	w.model_xf = model.transform
	if ch != null:
		w.ch_xf = ch.transform
		var f: Array = Suit.fit(ch)
		ch.position.y += float(f[0])
	w.suit = Suit.build(col)
	model.add_child(w.suit["root"])
	whos.append(w)
	return w


## Wren or a helper puffs up. hide: parts of their own model to tuck away.
func add_player(kind: String, who: Node3D, model: Node3D, ch: Node3D, col: Color, num: int, nm: String, hide: Array, at: Vector3, yaw: float):
	var w = _new_who(kind, who, who, model, ch, col, num, nm)
	for n in hide:
		if n != null and is_instance_valid(n):
			w.hidden.append([n, n.visible])
			n.visible = false
	w.d.place(at, yaw)
	Fx.light_burst(to_global(at) + Vector3(0, 1.0, 0), col)
	return w


## Puffs back down: their own model exactly as it was.
func remove_who(w) -> void:
	whos.erase(w)
	if weapons != null:
		weapons.drop_of(w)
	if w.d.holding != null:
		w.d.let_go(Vector3.ZERO)
	if w.d.held_by != null:
		w.d.held_by.let_go(Vector3.ZERO)
	var root = w.suit.get("root")
	if root != null and is_instance_valid(root):
		root.get_parent().remove_child(root)
		root.queue_free()
	if w.model != null and is_instance_valid(w.model):
		w.model.transform = w.model_xf
	if w.ch != null and is_instance_valid(w.ch):
		w.ch.transform = w.ch_xf
	for e in w.hidden:
		if is_instance_valid(e[0]):
			e[0].visible = e[1]
	w.hidden.clear()
	if w.kind == "resident" and is_instance_valid(w.node):
		w.node.queue_free()


func who_of(node):
	for w in whos:
		if w.who == node:
			return w
	return null


func players() -> Array:
	var out: Array = []
	for w in whos:
		if w.kind == "player" or w.kind == "helper":
			out.append(w)
	out.sort_custom(func(a, b): return a.num < b.num)
	return out


## Where a hand is, for holding a weapon (world).
func hand_xf(w) -> Transform3D:
	var arm = w.suit.get("arm_r")
	if arm != null and is_instance_valid(arm) and arm.is_inside_tree():
		var face: Vector3 = w.d.face
		var at: Vector3 = (arm as Node3D).global_transform * Vector3(0, -0.5, 0.1)
		return Transform3D(Basis.looking_at(-face, Vector3.UP), at)
	return Transform3D(Basis.IDENTITY, to_global(w.d.p + Vector3(0, 1.0, 0)))


func say(w, text: String, t := 2.0) -> void:
	w.msg = text
	w.msg_t = t


# ====================================================================== every tick

func _physics_process(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or map == null or mode == null:
		return
	var dd: Vector3 = p.global_position - global_position
	awake = Vector2(dd.x, dd.z).length() < ACTIVE_R
	if not awake:
		return
	Snd.warm()
	step_all(delta)


## Everything for one tick (tests call it directly).
func step_all(dt: float) -> void:
	clock += dt
	map.clock = clock
	var eyes := _eyes()
	# which stages anyone is near
	for k in _stage_awake.size():
		var c: Vector3 = map.stage_c[k][0]
		var r: float = float(map.stage_c[k][1]) + 6.0
		var on := false
		for e in eyes:
			if (e as Vector3).distance_to(c) < r + NEAR_R * 0.5:
				on = true
				break
		_stage_awake[k] = on
	for w in whos:
		w.near = w.kind != "resident"
		if not w.near:
			for e in eyes:
				if (e as Vector3).distance_to(w.d.p) < NEAR_R:
					w.near = true
					break
		if w.near and w.kind == "resident":
			for k in _stage_awake.size():
				if (map.stage_c[k][0] as Vector3).distance_to(w.d.p) < float(map.stage_c[k][1]) + 6.0:
					_stage_awake[k] = true
	map.tick(clock, _stage_awake)
	map.tilt_tick(dt)
	_bell_cd = maxf(0.0, _bell_cd - dt)
	for w in whos:
		if not w.near:
			continue
		if w.bot != null:
			w.bot.drive(w.d, clock, dt)
			_resident_mischief(w)
		_actions(w, dt)
		if w.d.holding != null:
			w.d.stick *= 0.55
	for w in whos:
		if w.near:
			w.d.step(dt)
	_holds(dt)
	_bump_dudes()
	if weapons != null:
		weapons.tick(dt)
	for w in whos:
		w.msg_t = maxf(0.0, w.msg_t - dt)
		w.cheer = maxf(0.0, w.cheer - dt)
		if w.near:
			_events(w)
			_summit(w)
	if mode != null:
		mode.after_step(dt)


## Where the players are (local): the views' eyes for animating and waking.
func _eyes() -> Array:
	var out: Array = []
	for w in whos:
		if w.kind != "resident":
			out.append(w.d.p)
	if out.is_empty() and Game.player != null and is_instance_valid(Game.player):
		out.append(to_local(Game.player.global_position))
	return out


func _actions(w, dt: float) -> void:
	var d = w.d
	w.cd = maxf(0.0, w.cd - dt)
	var a: Dictionary = w.act
	if d.held_by != null:
		if a.get("jump", false):
			w.mash += 1
			if w.mash >= 3:
				w.mash = 0
				var h = d.held_by
				h.let_go(Vector3.ZERO)
				d.v = d.face * -4.0 + Vector3(0, 6.0, 0)
		return
	w.mash = 0
	if d.state != "run":
		w.act = {}
		return
	if a.get("attack", false):
		if d.weapon != null:
			weapons.use(w)
		elif w.cd <= 0.0:
			w.cd = 0.4
			d._ev("shove")
			for o in whos:
				if o == w or not o.near:
					continue
				var q: Vector3 = o.d.p - d.p
				if absf(q.y) > 1.5:
					continue
				q.y = 0.0
				if q.length() < 1.9 and (q.length() < 0.3 or q.normalized().dot(d.face) > 0.35):
					o.d.shove(d.face * 8.5 + Vector3(0, 3.0, 0))
					bonked(o, w)
	if a.get("grab", false):
		if d.weapon != null:
			weapons.throw(w)
		elif d.holding == null and w.cd <= 0.0:
			var best = null
			var bd := 1.9
			for o in whos:
				if o == w or not o.near or o.d.held_by != null or o.d.holding != null:
					continue
				var q2: Vector3 = o.d.p - d.p
				if absf(q2.y) > 1.4:
					continue
				q2.y = 0.0
				if q2.length() < bd and (q2.length() < 0.3 or q2.normalized().dot(d.face) > 0.2):
					bd = q2.length()
					best = o
			if best != null:
				d.holding = best.d
				best.d.held_by = d
				best.d.state = "held"
				best.d.t_state = 0.0
				w.hold_t = 0.0
				Snd.play("pop", -10.0)
	if d.holding != null and not a.get("grab_held", false) and w.hold_t > 0.15:
		d.let_go(d.face * 9.0 + Vector3(0, 6.0, 0))
		w.cd = 0.6
		Snd.play("whoosh", -8.0)
	w.act = {}


func _resident_mischief(w) -> void:
	var d = w.d
	if d.state != "run" or randf() > 0.006:
		return
	for o in whos:
		if o != w and o.near and o.d.p.distance_to(d.p) < 1.8:
			w.act = {"attack": true}
			return


func _holds(dt: float) -> void:
	for w in whos:
		var d = w.d
		if d.holding == null:
			continue
		w.hold_t += dt
		var t = d.holding
		t.p = d.p + d.face * 1.25 + Vector3(0, 0.35, 0)
		t.v = d.v
		t.face = -d.face
		if w.hold_t > 2.2 or d.state != "run":
			d.let_go(d.face * 4.0 + Vector3(0, 4.0, 0))
			w.cd = 0.6


func _bump_dudes() -> void:
	for i in whos.size():
		var a = whos[i].d
		if not whos[i].near or a.state == "held":
			continue
		for j in range(i + 1, whos.size()):
			var b = whos[j].d
			if not whos[j].near or b.state == "held":
				continue
			var dy: float = b.p.y - a.p.y
			if absf(dy) > 1.9:
				continue
			var q := Vector3(b.p.x - a.p.x, 0, b.p.z - a.p.z)
			var l := q.length()
			if l > 1.3:
				continue
			# landing on a head: boing
			if absf(dy) > 1.2 and l < 1.1:
				var top = b if dy > 0.0 else a
				var low = a if dy > 0.0 else b
				if top.v.y < 0.0:
					top.v.y = 9.5
					top._ev("boing")
					low.shove(Vector3(0, -1.0, 0))
				continue
			var n := q / l if l > 0.01 else Vector3(1, 0, 0)
			var push := (1.3 - l) * 0.5
			a.p -= n * push
			b.p += n * push
			var rel: float = (b.v - a.v).dot(n)
			if rel < 0.0:
				a.v += n * rel * 0.5
				b.v -= n * rel * 0.5
			# a dive into somebody bowls them over
			if a.state == "dive" and a.speed() > 6.0 and n.dot(a.v.normalized()) > 0.3:
				b.flop(Vector3(a.v.x, 0, a.v.z) * 0.8 + Vector3(0, 5.0, 0), 0.6)
				bonked(whos[j], whos[i])
			elif b.state == "dive" and b.speed() > 6.0 and -n.dot(b.v.normalized()) > 0.3:
				a.flop(Vector3(b.v.x, 0, b.v.z) * 0.8 + Vector3(0, 5.0, 0), 0.6)
				bonked(whos[i], whos[j])


## Somebody got bonked by somebody (counts, a little sound).
func bonked(o, _by) -> void:
	bonk_count += 1
	if o.kind == "resident" and randf() < 0.3:
		say(o, ["Oof!", "Hey!", "Wheee!", "Rude!", "My suit!"].pick_random(), 1.2)


func _summit(w) -> void:
	var d = w.d
	# the bell: anybody can ring it, any time
	if _bell_cd <= 0.0 and (d.p + Vector3(0, 1.3, 0)).distance_to(Map.BELL) < 2.4:
		_bell_cd = 1.0
		_bell_swing = 1.0
		bell_rings += 1
		if _seen(Map.BELL, 120.0):
			Snd.play("ding", -4.0, 0.02)
	if w.kind == "resident":
		if d.grounded and d.area == "summit" and w.armed:
			w.armed = false
			w.cheer = 3.0
		if not w.armed and w.cheer <= 0.0 and d.state == "run":
			# off for another go: back down by the plaza
			w.armed = true
			w.bot.i = 0
			d.place(Vector3(randf_range(-12.0, 12.0), Map.G + 0.2, -80.0 + randf_range(-6.0, 6.0)), randf() * TAU)
		return
	if d.p.y < Map.TER1_Y + 1.5:
		w.armed = true
	if d.grounded and d.area == "summit" and w.armed:
		w.armed = false
		reach_top(w)


## Somebody made it! The bell, confetti, and the first time rubies.
func reach_top(w) -> void:
	summit_count += 1
	w.summits += 1
	w.cheer = 3.5
	_bell_swing = 1.0
	_confetti_t = 2.5
	Snd.play("ding", -2.0, 0.0)
	Snd.play("cheer", -6.0, 0.0)
	Fx.light_burst(to_global(w.d.p) + Vector3(0, 1.5, 0), w.col)
	Game.flags["fd_summits"] = int(Game.flags.get("fd_summits", 0)) + 1
	if not Game.flag("fd_top"):
		Game.set_flag("fd_top")
		Game.add_glass(FIRST_PRIZE)
		say(w, "TOP DUDE!  +%s" % Game.cur(FIRST_PRIZE), 4.0)
	else:
		say(w, "TOP DUDE!  Summit no. %d" % int(Game.flags["fd_summits"]), 4.0)
	Game.request_save()


func _seen(at: Vector3, d: float) -> bool:
	for e in _eyes():
		if (e as Vector3).distance_to(at) < d:
			return true
	return false


func _snd(n: String, at: Vector3, db: float, jitter := 0.08) -> void:
	if not _seen(at, 45.0):
		return
	if clock - float(_sound_gap.get(n, -1.0)) < 0.06:
		return
	_sound_gap[n] = clock
	Snd.play(n, db, jitter)


func _events(w) -> void:
	var human: bool = w.kind != "resident"
	var q := 0.0 if human else -7.0
	for e in w.d.events:
		var at: Vector3 = e[1]
		var k: float = clampf(float(e[2]), 0.0, 1.5)
		match str(e[0]):
			"jump":
				_snd("hop", at, -14.0 + q)
			"dive":
				_snd("whoosh", at, -9.0 + q)
			"pad":
				_snd("boing", at, -6.0 + q)
				_snd("whoosh", at, -10.0 + q)
				if _seen(at, 40.0):
					Fx.dust(to_global(at), 5, Color("fff2c0"), 0.5)
			"boing", "net":
				_snd("boing", at, -9.0 + q)
			"bumper":
				_snd("boing", at, -8.0 + q, 0.15)
			"bonk":
				_snd("bonk", at, -6.0 + q)
				if _seen(at, 35.0):
					Fx.impact(to_global(at + Vector3(0, 1.2, 0)), Color("fff6c0"), 0.8)
				if human:
					mode.rumble(w, 0.4)
			"shoved":
				_snd("flump", at, -10.0 + q)
			"land":
				if k > 0.5:
					_snd("flump", at, -14.0 + q + k * 4.0)
					if _seen(at, 30.0):
						Fx.dust(to_global(at), 3, Color("efe3c8"), 0.35)
			"splash":
				if _seen(at, 60.0):
					Fx.splash(to_global(Vector3(at.x, 0, at.z)))
				_snd("splat", at, -8.0 + q)
			"recover":
				_snd("pop", at, -8.0 + q)
				if human:
					say(w, "Back to the bottom!", 1.6)
			"up":
				_snd("puff", at, -16.0 + q)
			"shove":
				_snd("flump", at, -13.0 + q, 0.2)
	w.d.events.clear()


# ====================================================================== drawing

func _process(delta: float) -> void:
	if not awake or map == null:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var tr := clock - (1.0 - f) * (1.0 / float(Engine.physics_ticks_per_second))
	var eyes := _eyes()
	if mode != null:
		eyes.append_array(mode.cam_eyes())
	for k in _stage_seen.size():
		var c: Vector3 = map.stage_c[k][0]
		var r: float = float(map.stage_c[k][1]) + NEAR_R
		var on := false
		for e in eyes:
			if (e as Vector3).distance_to(c) < r:
				on = true
				break
		_stage_seen[k] = on
	for e in _movers_nodes:
		var s = e[0]
		if s.stage >= 0 and not _stage_seen[clampi(s.stage, 0, 10)]:
			continue
		var n: Node3D = e[1]
		var xf: Transform3D = s.pose_at(tr) if s.mot != Map.M_TILT else s.xf
		match s.mot:
			Map.M_BLINK:
				var on2: bool = s.blink_on(tr)
				n.visible = on2
				var wn: float = s.warn_at(tr)
				if wn > 0.0:
					xf.origin += Vector3(sin(tr * 47.0), 0, cos(tr * 39.0)) * 0.07 * wn
					xf.basis = xf.basis.scaled(Vector3.ONE * (1.0 - 0.12 * wn))
			Map.M_SLAM:
				var ws: float = s.warn_at(tr)
				if ws > 0.0:
					xf.origin += Vector3(sin(tr * 53.0), 0, cos(tr * 41.0)) * 0.12 * ws
			Map.M_ROLL:
				n.visible = s.phase(tr) > 0.02 and s.phase(tr) < 0.97
		if s.look == "hammer":
			xf = xf * s.loc.affine_inverse()
		n.transform = xf
		if e[2] != null:
			# the glove's spring from its wall to the glove
			var sp: Node3D = e[2]
			var from: Vector3 = s.base.origin - s.base.basis * (s.dir * 0.4)
			var to: Vector3 = xf.origin
			var dist := maxf(0.2, from.distance_to(to))
			sp.transform = Transform3D(Basis.looking_at(to - from + Vector3(0, 0.0001, 0), Vector3.UP, true).scaled(Vector3(1, 1, dist)), from)
	for e in _fans:
		var z: Dictionary = e[0]
		var draft: bool = z.get("draft", false)
		var st: int = int(z["stage"])
		if not _stage_seen[st]:
			continue
		var u := fposmod(clock * float(z["w"]) + float(z["ph"]), 1.0)
		var on3: bool = draft or u < float(z["duty"])
		var soon: bool = not on3 and u > 0.85
		(e[1] as Node3D).rotate_y(delta * (16.0 if on3 else (5.0 if soon else 0.8)))
		(e[2] as GeometryInstance3D).set_instance_shader_parameter("strength", 1.0 if on3 else 0.0)
		(e[2] as Node3D).visible = on3
	# the bell
	_bell_swing = maxf(0.0, _bell_swing - delta * 0.5)
	if _bell != null:
		_bell.rotation.x = sin(clock * 7.0) * 0.45 * _bell_swing
	if _confetti_t > 0.0:
		_confetti_t -= delta
		if randf() < 0.5:
			var cols := [Color("ff6b6b"), Color("ffd23f"), Color("2ec4b6"), Color("9b5de5"), Color("3a86ff")]
			Fx.sparks(to_global(Vector3(randf_range(-9, 9), Map.SUMMIT_Y + randf_range(3, 7), randf_range(-9, 9))), cols.pick_random(), 6)
	for w in whos:
		_draw_who(w, f, delta)


func _draw_who(w, f: float, delta: float) -> void:
	var d = w.d
	if not is_instance_valid(w.node) or not is_instance_valid(w.model):
		return
	if not w.near and w.kind == "resident":
		return
	var pos: Vector3 = d.was.lerp(d.p, f)
	var lag := Vector3.ZERO
	if w.kind == "resident":
		w.node.position = pos
	else:
		# the body stays where the physics tick put it (so a script moving it
		# is noticed); only the model is drawn in between
		lag = w.node.global_basis.inverse() * (to_global(pos) - w.node.global_position)
		if lag.length() > 3.0:
			lag = Vector3.ZERO
	var yaw := atan2(d.face.x, d.face.z)
	var bs := Basis(Vector3.UP, yaw)
	var sp: float = minf(d.speed(), 12.0)
	var k := clampf(sp / 7.0, 0.0, 1.0)
	var c := Vector3(0, 0.85, 0)
	match d.state:
		"dive":
			bs = bs * Basis(Vector3.RIGHT, 1.3)
		"flop":
			bs = d.roll * bs
		"held":
			bs = bs * Basis(Vector3.FORWARD, sin(clock * 14.0) * 0.3) * Basis(Vector3.RIGHT, -0.3)
		_:
			bs = bs * Basis(Vector3.RIGHT, 0.12 * k)
			if not d.grounded:
				bs = bs * Basis(Vector3.RIGHT, -0.1)
	if w.cheer > 0.0 and d.state == "run":
		bs = Basis(Vector3.UP, yaw + sin(clock * 9.0) * 0.4)
	var sq: float = d.squash * 0.22 * absf(sin(d.squash * 7.0))
	var wob := sin(clock * 9.0 + w.num) * 0.015 * (1.0 + k)
	var sc := Vector3(1.0 + sq + wob, 1.0 - sq - wob, 1.0 + sq + wob)
	var xf := Transform3D(Basis.IDENTITY, c) * Transform3D(bs.scaled_local(sc) if false else bs * Basis.from_scale(sc), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -c)
	xf.origin += lag
	w.model.transform = xf
	# little arms and legs
	var s: Dictionary = w.suit
	var al: Node3D = s["arm_l"]
	var ar: Node3D = s["arm_r"]
	var ll: Node3D = s["leg_l"]
	var lr: Node3D = s["leg_r"]
	var sw: float = sin(d.run_t) * k
	if w.cheer > 0.0:
		al.rotation = Vector3(0, 0, -2.6 + sin(clock * 12.0) * 0.3)
		ar.rotation = Vector3(0, 0, 2.6 - sin(clock * 12.0) * 0.3)
	elif d.state == "dive":
		al.rotation = Vector3(-2.8, 0, -0.3)
		ar.rotation = Vector3(-2.8, 0, 0.3)
	elif d.state == "flop" or d.state == "held" or not d.grounded:
		var fl := sin(clock * 16.0 + w.num) * 0.5
		al.rotation = Vector3(fl, 0, -1.6 - fl * 0.5)
		ar.rotation = Vector3(-fl, 0, 1.6 + fl * 0.5)
	else:
		al.rotation = Vector3(sw * 0.9, 0, -0.5)
		ar.rotation = Vector3(-sw * 0.9 - (0.8 if d.weapon != null else 0.0), 0, 0.5)
	if d.grounded and d.state == "run":
		ll.rotation = Vector3(sw * 0.9, 0, 0)
		lr.rotation = Vector3(-sw * 0.9, 0, 0)
	else:
		ll.rotation = Vector3(-0.5, 0, -0.2)
		lr.rotation = Vector3(0.3, 0, 0.2)
	var _u = delta


# ====================================================================== music

## A bouncy, slightly silly gallop in Bb (original).
static func song() -> Dictionary:
	var A := "Bb5:0.5 D6:0.5 F6:0.5 D6:0.5 Eb6:0.5 C6:0.5 F5:1 | G5:0.5 Bb5:0.5 D6:0.5 Bb5:0.5 C6:1 F5:1 | Bb5:0.5 D6:0.5 F6:0.5 G6:0.5 F6:0.5 D6:0.5 Bb5:1 | C6:0.5 D6:0.5 Eb6:0.5 C6:0.5 Bb5:2 | G5:0.5 A5:0.5 Bb5:0.5 G5:0.5 D6:1 Bb5:1 | Eb6:0.5 D6:0.5 C6:0.5 Bb5:0.5 A5:1 F5:1 | G5:0.5 Bb5:0.5 Eb6:0.5 D6:0.5 C6:0.5 A5:0.5 F5:1 | Bb5:1 F5:0.5 D5:0.5 Bb4:1 -:1"
	var B := "F5:1 A5:0.5 C6:0.5 F6:1 C6:1 | Eb6:0.5 D6:0.5 C6:1 A5:2 | Bb5:1 D6:0.5 F6:0.5 Bb6:1 F6:1 | G6:0.5 F6:0.5 Eb6:1 D6:2 | Eb6:1 G6:0.5 Eb6:0.5 C6:1 Eb6:1 | D6:0.5 C6:0.5 Bb5:1 D6:2 | C6:0.5 D6:0.5 Eb6:0.5 F6:0.5 G6:1 A6:1 | Bb6:1 F6:1 D6:1 Bb5:1"
	return {
		"bpm": 152, "bpb": 4, "echo": 0.12, "gain": 0.9,
		"chords": "Bb Eb Bb F | Gm Cm F Bb | F Cm Bb Eb | Cm Gm F Bb",
		"parts": [
			{"inst": "flute", "vol": 0.38, "pan": -0.15, "notes": A + " " + B},
			{"inst": "glock", "vol": 0.2, "pan": 0.4, "notes": "-:32 " + B},
			{"inst": "brass", "vol": 0.24, "pan": 0.25, "notes": A + " -:32", "oct": -1},
			{"inst": "guitar", "vol": 0.24, "pan": -0.45, "seq": "c:0.5 -:0.5 c:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5", "low": 55},
			{"inst": "bass", "vol": 0.5, "seq": "0:0.5 0:0.5 2:0.5 0:0.5 1:1 2:1", "low": 36},
			{"kit": "k.k...k.k...k...", "step": 0.25, "vol": 0.34},
			{"kit": "....x.......x.xx", "step": 0.25, "vol": 0.28},
			{"kit": "t.t.t.t.", "step": 0.5, "vol": 0.16},
			{"kit": "c...............", "step": 0.25, "vol": 0.26, "bars": [[0, 1], [8, 9]]},
		],
	}
