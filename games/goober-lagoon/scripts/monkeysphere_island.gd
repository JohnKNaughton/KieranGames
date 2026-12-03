extends Node3D
## Monkeysphere Island (cell 1,5): one huge free-roam rolling course. Past the
## dock's gate everybody pops into a clear ball (monkeysphere_mode.gd: views,
## controls, HUD). This file draws the island (monkeysphere_map.gd is its
## shape), runs every ball, the resident monkeys, the bumper cars and the
## bananas. Nothing here is timed, scored or lost: bananas simply grow back.
## North is -z (the dock, facing Gullhaven). Flags: ms_best, ms_rolled.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Fx = preload("res://scripts/fx.gd")
const Map = preload("res://scripts/monkeysphere_map.gd")
const Ball = preload("res://scripts/monkeysphere_ball.gd")
const Ribbon = preload("res://scripts/monkeysphere_ribbon.gd")
const Snd = preload("res://scripts/monkeysphere_sfx.gd")
const MonkeyIsle = preload("res://scripts/monkey_island.gd")

const ISLAND_NAME := "Monkeysphere Island"
const G := 2.0
const ACTIVE_R := 320.0            # the island sleeps when Wren is further off
const PICK_R := 2.1
const DROP_N := 40
const RIDER_SCALE := 0.95
const RESIDENTS := [
	{"fur": Color("e8c9a0"), "hat": Color("ff6b8b"), "col": Color("ff9ec4")},
	{"fur": Color("8a5a3a"), "hat": Color("49c46a"), "col": Color("9be08a")},
	{"fur": Color("c8b4e0"), "hat": Color("ffc83d"), "col": Color("ffe08a")},
	{"fur": Color("5a4a5e"), "hat": Color("4fa3ff"), "col": Color("8ad0ff")},
]


## One ball with somebody in it.
class Roller:
	var ball
	var kind := ""                 # player | helper | follower | resident
	var who: Node3D = null         # the player / helper / monkey node (null for residents)
	var rider: Node3D = null       # what is drawn inside
	var node: Node3D
	var shell: MeshInstance3D
	var shadow: MeshInstance3D
	var col := Color.WHITE
	var bananas := 0
	var was := Vector3.ZERO        # last tick's position (smooth drawing between ticks)
	var was_up := Vector3.UP
	var pulse := 0.0               # counter bounce
	var squash := 0.0
	var ai := {}
	var run_t := 0.0

	func smooth(f: float) -> Vector3:
		return was.lerp(ball.p, f)


var map
var rollers: Array = []
var mode: Node = null
var awake := false
var eaten := 0                     # (tests) bananas eaten by anyone
var dropped := 0                   # (tests) bananas residents dropped
var bonks := 0                     # (tests) bumper-car bonks

var _ban_mm: Array = []            # MultiMesh per quarter
var _ban_at: Array = []            # per banana: [quarter, index]
var _ban_t := PackedFloat32Array() # > 0: eaten, grows back in that many seconds
var _ban_hash := {}
var _drop_mm: MultiMesh
var _drops: Array = []             # {"p", "age", "v"} live dropped bananas (null = free slot)
var _bump_mm: MultiMesh
var _bump_ids: Array = []
var _car_nodes: Array = []
var _shell_mats := {}
var _shell_mesh: SphereMesh
var _shadow_mat: ShaderMaterial
var _t := 0.0
var _sound_gap := {}
var _world
var _top: Node3D                   # the giant banana: turns slowly, like a rooftop sign


# ====================================================================== build

func build_steps(w) -> Array:
	_world = w
	name = "MonkeysphereIsland"
	return [_b_shape, _b_ground, _b_tracks.bind(0, 2), _b_tracks.bind(2, 5), _b_tracks.bind(5, 99), _b_props, _b_bananas, _b_life]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


func _b_shape() -> void:
	map = Map.new()
	map.build()
	Music.register_theme("monkeysphere", song(), "monkeysphere", 140.0, true)
	_colliders()
	_plan_pillars()
	map.hash_posts()


## Solid ground for Wren's feet, the boat's landing rays and everything else
## that uses physics. The balls don't need it.
func _colliders() -> void:
	var f := PackedVector3Array()
	var st := 4.0
	var half := 30
	for ix in range(-half, half):
		for iz in range(-half, half):
			var x := ix * st
			var z := iz * st
			if Vector2(x + 2.0, z + 2.0).length() > 119.0:
				continue
			var a := Vector3(x, Map.ground(x, z), z)
			var b := Vector3(x + st, Map.ground(x + st, z), z)
			var c := Vector3(x + st, Map.ground(x + st, z + st), z + st)
			var d := Vector3(x, Map.ground(x, z + st), z + st)
			f.append_array([a, b, c, a, c, d])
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


func _b_ground() -> void:
	# 2 m squares in 4 x 4 chunks: checkered lawns, a checkered plaza, sandy rim
	var st := 2.0
	var cells := 60
	var per := 30
	for cx in 4:
		for cz in 4:
			var b := GM.begin()
			var v := PackedVector3Array()
			var n := PackedVector3Array()
			var c := PackedColorArray()
			var idx := PackedInt32Array()
			for ix in range(cx * per - cells, (cx + 1) * per - cells):
				for iz in range(cz * per - cells, (cz + 1) * per - cells):
					var x := ix * st
					var z := iz * st
					if Vector2(x + 1.0, z + 1.0).length() > 117.0:
						continue
					var cl := _ground_col(x + 1.0, z + 1.0)
					var base := v.size()
					for o in [Vector2(0, 0), Vector2(st, 0), Vector2(st, st), Vector2(0, st)]:
						var gx: float = x + o.x
						var gz: float = z + o.y
						v.append(Vector3(gx, Map.ground(gx, gz), gz))
						n.append(Vector3.UP if Map.is_flat(gx, gz) else Map.ground_n(gx, gz))
						c.append(cl)
					for k in [0, 1, 2, 0, 2, 3]:
						idx.append(base + k)
			b["v"] = v
			b["n"] = n
			b["c"] = c
			b["i"] = idx
			var mi := GM.place(self, GM.commit(b), Vector3.ZERO, 0.0, false)
			mi.set_meta("_vr", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _ground_col(x: float, z: float) -> Color:
	var r := Vector2(x, z).length()
	var odd := (floori(x / 6.0) + floori(z / 6.0)) % 2 != 0
	if r > 103.0:
		return Color("f3dfa6")
	if r > 97.0:
		return Color("efdcab") if odd else Color("e4ca88")
	if Vector2(x - Map.BOWL.x, z - Map.BOWL.z).length() < 19.0:
		return Color("58c7c9") if odd else Color("7fdadb")
	if Vector2(x - Map.ARENA.x, z - Map.ARENA.z).length() < Map.ARENA_R + 0.5:
		return Color("8d7bd8") if odd else Color("a392ea")
	if Vector2(x - Map.GARDEN.x, z - Map.GARDEN.z).length() < 17.0:
		return Color("f9a9c4") if odd else Color("fcc0d4")
	if r < 34.0:
		return Color("ecd9ae") if odd else Color("dcb878")
	if absf(x) < 5.0 and z < -30.0:
		return Color("ecd9ae") if odd else Color("dcb878")
	return Color("7cc95c") if odd else Color("8fd86c")


func _b_tracks(from: int, to: int) -> void:
	for i in range(from, mini(to, map.ribbons.size())):
		for m in map.ribbons[i].meshes():
			var mi := GM.place(self, m, Vector3.ZERO, 0.0, false)
			mi.set_meta("_vr", true)


## Slim striped pillars under the high roads, kept off everything that rolls.
func _plan_pillars() -> void:
	for r in map.ribbons:
		var i := 8
		while i < r.n - 4:
			var p: Vector3 = r.P[i]
			if r.U[i].y > 0.75 and p.y > 5.0 and Vector2(p.x, p.z).length() < 96.0 and _pillar_ok(p):
				var gy: float = Map.ground(p.x, p.z)
				map.posts.append({"p": Vector3(p.x, gy, p.z), "r": 0.4, "h": p.y - gy - 0.5, "bounce": 0.0, "pop": 0.0, "kind": "pillar"})
				i += 14
			else:
				i += 2


func _pillar_ok(p: Vector3) -> bool:
	var f := Vector2(p.x, p.z)
	if f.length() < 24.0 or (absf(p.x) < 9.0 and p.z < -28.0):
		return false
	if f.distance_to(Vector2(Map.ARENA.x, Map.ARENA.z)) < ARENA_CLEAR or f.distance_to(Vector2(Map.BOWL.x, Map.BOWL.z)) < 13.0 or f.distance_to(Vector2(Map.GARDEN.x, Map.GARDEN.z)) < 16.0:
		return false
	for g in map.gpads:
		var q: Vector3 = g["p"]
		if f.distance_to(Vector2(q.x, q.z)) < 9.0:
			return false
	for r in map.ribbons:
		for k in r.n:
			var t: Vector3 = r.P[k]
			if t.y < p.y - 1.5 and Vector2(t.x - p.x, t.z - p.z).length_squared() < pow(r.W[k] + 2.2, 2.0):
				return false
	for c in map.cannons + map.springs:
		var q2: Vector3 = c["p"]
		if f.distance_to(Vector2(q2.x, q2.z)) < 5.0:
			return false
	return true

const ARENA_CLEAR := 21.5


func _b_props() -> void:
	var b := GM.begin()
	var nb := GM.begin()   # posts the follow cameras pass: they dither away near the lens
	# --- decks
	for dk in map.decks:
		_disc(b, dk["c"], dk["r"], dk["col"])
		if bool(dk["rail"]):
			_round_rail(b, dk["c"], float(dk["r"]) - 0.2, 0.9, dk["gaps"], Color("ff8a1e"), Color("fffaf0"))
		var dc: Vector3 = dk["c"]
		if dc.length() > 20.0:
			var foot := Map.ground(dc.x, dc.z) if Vector2(dc.x, dc.z).length() < 100.0 else -6.0
			GM.add(nb, Toon.cyl_mesh(minf(1.6, float(dk["r"]) * 0.3), 1.1, dc.y - foot - 0.6, 10), GM.xf(Vector3(dc.x, (dc.y - 0.6 + foot) * 0.5, dc.z)), Color("e9d5b0"))
	# --- the tower
	for k in 10:
		GM.add(b, Toon.cyl_mesh(Map.TOWER_R - 0.25, Map.TOWER_R - 0.25, 4.7, 20), GM.xf(Vector3(0, G + 2.35 + k * 4.7, 0)), Color("ffd98a") if k % 2 == 0 else Color("fff3d6"))
	GM.add(b, Toon.cyl_mesh(11.0, Map.TOWER_R - 0.2, 3.0, 20), GM.xf(Vector3(0, Map.SUMMIT_Y - 2.0, 0)), Color("f2b84a"))
	# --- walls
	for rl in map.rails:
		var c: Vector3 = rl["c"]
		var sand: bool = rl["id"] == "shore"
		_round_rail(b, Vector3(c.x, Map.ground(Map.RAIL_R, 0.0) if sand else G, c.z), rl["r"], 1.3, rl["gaps"], Color("4fb7e8") if sand else Color("ff5a4e"), Color("fffaf0"))
	# --- pillars
	for po in map.posts:
		if po["kind"] == "pillar":
			var f: Vector3 = po["p"]
			var ph: float = po["h"]
			var parts := maxi(2, int(ph / 4.0))
			for k in parts:
				GM.add(nb, Toon.cyl_mesh(0.32, 0.36, ph / parts, 7), GM.xf(f + Vector3(0, ph * (k + 0.5) / parts, 0)), Color("fffaf0") if k % 2 == 0 else Color("8fb7e8"))
	# --- boost pads on the ground
	for g in map.gpads:
		var y := deg_to_rad(float(g["yaw"]))
		var bs := Basis(Vector3.UP, y)
		var o: Vector3 = g["p"] + Vector3(0, 0.04, 0)
		var hw: float = g["hw"]
		var hl: float = g["hl"]
		GM.quad(b, o + bs * Vector3(-hw, 0, -hl), o + bs * Vector3(hw, 0, -hl), o + bs * Vector3(hw, 0, hl), o + bs * Vector3(-hw, 0, hl), Color("ff8a1e"))
		for k in 3:
			var z0 := -hl + 0.5 + k * 2.5
			var tip := o + Vector3(0, 0.02, 0) + bs * Vector3(0, 0, z0 + 2.2)
			GM.tri(b, o + Vector3(0, 0.02, 0) + bs * Vector3(-hw * 0.75, 0, z0), o + Vector3(0, 0.02, 0) + bs * Vector3(hw * 0.75, 0, z0), tip, Color("fff6a8"), Vector3.UP)
	# --- springs
	for sp in map.springs:
		var q: Vector3 = sp["p"]
		GM.add(b, Toon.cyl_mesh(float(sp["r"]), float(sp["r"]) + 0.15, 0.22, 18), GM.xf(q + Vector3(0, 0.11, 0)), Color("49c46a"))
		GM.add(b, Toon.cyl_mesh(float(sp["r"]) * 0.65, float(sp["r"]) * 0.7, 0.12, 18), GM.xf(q + Vector3(0, 0.28, 0)), Color("fffaf0"))
		GM.add(b, Toon.cyl_mesh(float(sp["r"]) * 0.3, float(sp["r"]) * 0.35, 0.12, 14), GM.xf(q + Vector3(0, 0.36, 0)), Color("49c46a"))
	# --- cannons: a fat open tub, tilted the way it fires
	for cn in map.cannons:
		var cq: Vector3 = cn["p"]
		var cb := Basis(Vector3.UP, deg_to_rad(float(cn["yaw"]))) * Basis(Vector3.RIGHT, 0.3)
		var cr: float = cn["r"]
		GM.add(b, Toon.cyl_mesh(cr + 0.5, cr + 0.7, 0.3, 18), GM.xf(cq + Vector3(0, 0.15, 0)), Color("5b4a8a"))
		_tube(b, Transform3D(cb, cq + Vector3(0, 0.3, 0)), cr, cr * 0.95, 2.4, Color("e0352f"))
		_tube(b, Transform3D(cb, cq + cb * Vector3(0, 2.4, 0) + Vector3(0, 0.3, 0)), cr + 0.18, cr + 0.18, 0.5, Color("ffc83d"))
	# --- the dock's gate
	for sx in [-1.0, 1.0]:
		var gx: float = sx * 4.4
		for k in 4:
			GM.add(b, Toon.cyl_mesh(0.5, 0.5, 2.2, 12), GM.xf(Vector3(gx, 1.4 + 1.1 + k * 2.2, Map.GATE_Z)), Color("ffc83d") if k % 2 == 0 else Color("fffaf0"))
		GM.add(b, Toon.sphere_mesh(0.85), GM.xf(Vector3(gx, 10.7, Map.GATE_Z)), Color("8ad0ff"))
	GM.add(b, Toon.box_mesh(Vector3(11.5, 2.4, 0.5)), GM.xf(Vector3(0, 9.2, Map.GATE_Z)), Color("2f6fd0"))
	GM.add(b, Toon.box_mesh(Vector3(12.1, 0.35, 0.7)), GM.xf(Vector3(0, 10.5, Map.GATE_Z)), Color("ffc83d"))
	GM.add(b, Toon.box_mesh(Vector3(12.1, 0.35, 0.7)), GM.xf(Vector3(0, 7.9, Map.GATE_Z)), Color("ffc83d"))
	# --- route arches: colour = the road's colour
	_arch(b, Vector3(20, G, 20), 45.0, 5.6, "LOOP EXPRESS", Color("e0352f"))
	_arch(b, Vector3(sin(deg_to_rad(20.0)) * 34.0, G, cos(deg_to_rad(20.0)) * 34.0), -70.0, 4.6, "RING ROAD", Color("7a3fe0"))
	_arch(b, Vector3(-8, G, -66), -90.0, 5.4, "THE WIGGLE", Color("148a86"))
	_arch(b, Vector3(34, G, -34), 135.0, 6.0, "BIG LEAP", Color("e06a10"))
	_arch(b, Vector3(0, Map.SUMMIT_Y, -11.0), 180.0, 4.4, "PEEL SLIDE", Color("2f6fd0"))
	_arch(b, Vector3(-11.0, Map.SUMMIT_Y, 0), -90.0, 4.8, "THE GULLY", Color("2a9a55"))
	_arch(b, Vector3(11.0, Map.SUMMIT_Y, 0), 90.0, 4.6, "SKI JUMP", Color("d08a00"))
	_arch(b, Vector3(0, Map.SUMMIT_Y, 11.2), 0.0, 3.0, "THE SKINNY", Color("8a7a9a"))
	var mi := GM.place(self, GM.commit(b), Vector3.ZERO, 0.0, true)
	mi.set_meta("_vr", true)
	# the giant banana's pole joins the fading posts (a camera behind it saw only pole)
	GM.add(nb, Toon.cyl_mesh(0.7, 0.9, 7.0, 12), GM.xf(Vector3(0, Map.SUMMIT_Y + 3.5, 0)), Color("fffaf0"))
	var nm := GM.place(self, GM.commit(nb), Vector3.ZERO, 0.0, true)
	nm.material_override = _near_fade_mat()
	nm.set_meta("_vr", true)
	_label("MONKEYSPHERE ISLAND", Vector3(0, 9.2, Map.GATE_Z - 0.32), 180.0, 92, Color("fff6a8"))
	_label("BYE-BYE!", Vector3(0, 9.2, Map.GATE_Z + 0.32), 0.0, 92, Color("fff6a8"))
	_label("SKY CANNON", Vector3(-6.6, 7.2, -13.2), 180.0, 70, Color("fff6a8"), true)
	_label("BUMPER CARS", Vector3(58, 6.4, 0), -90.0, 80, Color("fff6a8"), true)
	_label("BOINGY GARDEN", Vector3(-28, 6.6, 48), 180.0, 70, Color("fff6a8"), true)
	# --- the giant banana on the summit: the island's landmark
	var bb := GM.begin()
	_banana(bb, Transform3D(Basis(Vector3.RIGHT, 0.0).scaled(Vector3.ONE * 13.0), Vector3(0, 12.0, 0)), 10, 10)
	var top := GM.place(self, GM.commit(bb), Vector3(0, Map.SUMMIT_Y, 0), 0.4, true)
	top.set_meta("_vr", true)
	_top = top
	var pole := {"p": Vector3(0, Map.SUMMIT_Y, 0), "r": 0.9, "h": 7.0, "bounce": 0.0, "pop": 0.0, "kind": "pole"}
	map.add_post(pole)
	# --- bumpers: one MultiMesh, only touched when one pops
	var bm := GM.begin()
	GM.add(bm, Toon.cyl_mesh(0.55, 0.75, 1.2, 12), GM.xf(Vector3(0, 0.6, 0)), Color("fff3d6"))
	GM.add(bm, Toon.sphere_mesh(1.0, 1.5, 16, 8), GM.xf(Vector3(0, 1.35, 0)), Color("ff6b8b"))
	for k in 5:
		var a := k * TAU / 5.0
		GM.add(bm, Toon.sphere_mesh(0.24), GM.xf(Vector3(cos(a) * 0.72, 1.75, sin(a) * 0.72), Vector3.ZERO, Vector3(1, 0.6, 1)), Color("fffaf0"))
	for po in map.posts:
		if po["kind"] == "bumper":
			_bump_ids.append(po)
	_bump_mm = _mm(GM.commit(bm), _bump_ids.size(), GM.vmat(true), true)
	for i in _bump_ids.size():
		_bump_xf(i)
	# --- dock (north) and a few palms on the beach outside the rail
	Toon.solid_box(self, Vector3(6.4, 0.5, 34), Color("c79a64"), Vector3(0, 1.12, -117.0))
	for k in 6:
		for sx in [-1.0, 1.0]:
			Toon.box(self, Vector3(0.45, 4.2, 0.45), Color("7a5232"), Vector3(3.2 * sx, 0.2, -105.0 - k * 5.6))
	for k in 12:
		var a := deg_to_rad(195.0 + k * 30.0 + (10.0 if k % 2 == 0 else 0.0))
		var pr := 104.2
		if absf(angle_difference(a, PI)) > 0.15:
			Toon.palm(self, Vector3(sin(a) * pr, Map.ground(sin(a) * pr, cos(a) * pr), cos(a) * pr), 5.0 + (k % 3), 12.0)


func _disc(b: Dictionary, c: Vector3, r: float, col: Color) -> void:
	var seg := 28
	var rings := 4
	var alt := col.lerp(Color.WHITE, 0.35)
	for k in rings:
		var r0 := r * k / rings
		var r1 := r * (k + 1) / rings
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p00 := c + Vector3(sin(a0) * r0, 0, cos(a0) * r0)
			var p01 := c + Vector3(sin(a1) * r0, 0, cos(a1) * r0)
			var p10 := c + Vector3(sin(a0) * r1, 0, cos(a0) * r1)
			var p11 := c + Vector3(sin(a1) * r1, 0, cos(a1) * r1)
			var cl := col if (i / 2 + k) % 2 == 0 else alt
			GM.tri(b, p00, p11, p10, cl, Vector3.UP)
			if k > 0:
				GM.tri(b, p00, p01, p11, cl, Vector3.UP)
	GM.add(b, Toon.cyl_mesh(r, r * 0.86, 1.1, 28), GM.xf(c + Vector3(0, -0.57, 0)), col.darkened(0.15))


func _round_rail(b: Dictionary, c: Vector3, r: float, hgt: float, gaps: Array, c1: Color, c2: Color) -> void:
	var seg := maxi(24, int(TAU * r / 2.2))
	for i in seg:
		var a := TAU * (i + 0.5) / seg
		if Map.in_gap(gaps, rad_to_deg(a)):
			continue
		var len := TAU * r / seg * 1.04
		GM.add(b, Toon.box_mesh(Vector3(len, hgt, 0.4)), Transform3D(Basis(Vector3.UP, a), c + Vector3(sin(a) * r, hgt * 0.5, cos(a) * r)), c1 if i % 2 == 0 else c2)


func _tube(b: Dictionary, xf: Transform3D, r0: float, r1: float, hgt: float, col: Color) -> void:
	var seg := 18
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var lo0 := xf * Vector3(sin(a0) * r0, 0, cos(a0) * r0)
		var lo1 := xf * Vector3(sin(a1) * r0, 0, cos(a1) * r0)
		var hi0 := xf * Vector3(sin(a0) * r1, hgt, cos(a0) * r1)
		var hi1 := xf * Vector3(sin(a1) * r1, hgt, cos(a1) * r1)
		GM.quad(b, lo0, hi0, hi1, lo1, col)
		GM.quad(b, lo1, hi1, hi0, lo0, col.darkened(0.45))


func _arch(b: Dictionary, p: Vector3, yaw: float, hw: float, text: String, col: Color) -> void:
	var bs := Basis(Vector3.UP, deg_to_rad(yaw))
	for sx in [-1.0, 1.0]:
		# the legs are solid: balls bump off them instead of rolling through
		map.add_post({"p": p + bs * Vector3(sx * hw, 0, 0), "r": 0.3, "h": 5.6, "bounce": 0.0, "pop": 0.0, "kind": "arch"})
		for k in 3:
			GM.add(b, Toon.cyl_mesh(0.28, 0.28, 2.0, 10), Transform3D(bs, p + bs * Vector3(sx * hw, 1.0 + k * 2.0, 0)), col if k % 2 == 0 else Color("fffaf0"))
	GM.add(b, Toon.box_mesh(Vector3(hw * 2.0 + 0.9, 1.5, 0.35)), Transform3D(bs, p + Vector3(0, 6.4, 0)), col)
	_label(text, p + bs * Vector3(0, 6.4, -0.22), yaw + 180.0, int(clampf(hw * 17.0, 46.0, 84.0)), Color.WHITE)
	_label(text, p + bs * Vector3(0, 6.4, 0.22), yaw, int(clampf(hw * 17.0, 46.0, 84.0)), Color.WHITE)


## The ordinary toon material (and its ink pass) with a pixel-dither fade close
## to the camera: a pillar the follow camera swings past melts away instead of
## filling the screen. Works per camera, so every split-screen view gets it.
static func _near_fade_mat() -> StandardMaterial3D:
	var m := GM.vmat(true).duplicate() as StandardMaterial3D
	var o := (m.next_pass as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	m.distance_fade_min_distance = 3.0
	m.distance_fade_max_distance = 5.0
	# the ink hull goes first (its far side would show through the dither as
	# dark dots), and is whole again by the time the post is beside the ball
	o.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	o.distance_fade_min_distance = 4.5
	o.distance_fade_max_distance = 6.5
	m.next_pass = o
	return m


func _label(text: String, p: Vector3, yaw: float, size: int, col: Color, bill := false) -> void:
	var l: Label3D = Toon.sign_label(self, text, p, size, col)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED if bill else BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation.y = deg_to_rad(yaw)
	l.no_depth_test = false
	l.double_sided = false
	l.pixel_size = 0.008 if bill else 0.011
	l.visibility_range_end = 170.0


## A banana about 1 m long along Y, curved, baked into b.
static func _banana(b: Dictionary, xf: Transform3D, segs := 6, sides := 6) -> void:
	var pts: Array = []
	for i in segs + 1:
		var t := float(i) / segs
		var a := lerpf(-1.05, 1.05, t)
		var c := Vector3(0.62 - cos(a) * 0.62 - 0.12, sin(a) * 0.55, 0)
		var r := 0.17 * sqrt(maxf(0.02, 1.0 - pow(absf(t * 2.0 - 1.0), 2.6)))
		pts.append([c, Vector3(sin(a), cos(a), 0).normalized(), r])
	for i in segs:
		var p0: Array = pts[i]
		var p1: Array = pts[i + 1]
		var col := Color("ffd92e")
		if i == 0 or i == segs - 1:
			col = Color("8a5a2b") if i == 0 else Color("a8b83a")
		for k in sides:
			var q: Array = []
			for e in [[p0, k], [p1, k], [p1, k + 1], [p0, k + 1]]:
				var pt: Array = e[0]
				var an := TAU * int(e[1]) / sides
				var side := Vector3(0, 0, 1).cross(pt[1]).normalized()
				q.append(xf * ((pt[0] as Vector3) + (side * cos(an) + Vector3(0, 0, 1) * sin(an)) * float(pt[2])))
			GM.quad(b, q[0], q[1], q[2], q[3], col)


func _mm(mesh: Mesh, count: int, mat: Material, shadow := false) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not shadow:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mm


func _bump_xf(i: int) -> void:
	var po: Dictionary = _bump_ids[i]
	var k: float = po["pop"]
	var w := float(po["r"]) * (1.0 + 0.35 * k)
	_bump_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(w, float(po["r"]) * (1.0 - 0.3 * k), w)), po["p"]))


# ====================================================================== bananas

const BANANA_SHADER := "
shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_back;
varying vec3 tint;
void vertex() {
	float id = float(INSTANCE_ID);
	float a = TIME * 2.2 + id * 0.7;
	float c = cos(a);
	float s = sin(a);
	VERTEX.xz = mat2(vec2(c, s), vec2(-s, c)) * VERTEX.xz;
	NORMAL.xz = mat2(vec2(c, s), vec2(-s, c)) * NORMAL.xz;
	VERTEX.y += sin(TIME * 2.6 + id) * 0.12;
	tint = COLOR.rgb;
}
void fragment() {
	ALBEDO = pow(tint, vec3(2.2));
	ROUGHNESS = 0.6;
	EMISSION = pow(tint, vec3(2.2)) * 0.28;
	RIM = 0.3;
}
"


func _b_bananas() -> void:
	var sh := Shader.new()
	sh.code = BANANA_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var b1 := GM.begin()
	_banana(b1, Transform3D(Basis.from_scale(Vector3.ONE * 1.15), Vector3.ZERO))
	var b5 := GM.begin()
	for k in 3:
		_banana(b5, Transform3D(Basis(Vector3.UP, TAU * k / 3.0) * Basis(Vector3.FORWARD, 0.25) * Basis.from_scale(Vector3.ONE * 2.0), Vector3(0, 0.1, 0)))
	var one := GM.commit(b1)
	var five := GM.commit(b5)
	var groups: Array = [[], [], [], [], []]
	for i in map.bananas.size():
		var e: Array = map.bananas[i]
		var p: Vector3 = e[0]
		var q := 4 if int(e[1]) > 1 else (int(p.x > 0.0) + 2 * int(p.z > 0.0))
		_ban_at.append([q, (groups[q] as Array).size()])
		(groups[q] as Array).append(p)
		_hash_banana(i, p)
	_ban_t.resize(map.bananas.size())
	for q in 5:
		var mm := _mm(five if q == 4 else one, (groups[q] as Array).size(), mat)
		for k in (groups[q] as Array).size():
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, groups[q][k]))
		_ban_mm.append(mm)
	_drop_mm = _mm(one, DROP_N, mat)
	for k in DROP_N:
		_drops.append(null)
		_drop_mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _hash_banana(i: int, p: Vector3) -> void:
	for x in [-PICK_R, PICK_R]:
		for y in [-PICK_R, PICK_R]:
			for z in [-PICK_R, PICK_R]:
				var k := _bcell(p + Vector3(x, y, z))
				if not _ban_hash.has(k):
					_ban_hash[k] = []
				if not i in _ban_hash[k]:
					(_ban_hash[k] as Array).append(i)


static func _bcell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / 6.0), floori(p.y / 6.0), floori(p.z / 6.0))


func banana_here(i: int) -> bool:
	return _ban_t[i] <= 0.0


func _show_banana(i: int, on: bool) -> void:
	var at: Array = _ban_at[i]
	var p: Vector3 = map.bananas[i][0]
	(_ban_mm[at[0]] as MultiMesh).set_instance_transform(at[1], Transform3D(Basis.IDENTITY if on else Basis.from_scale(Vector3.ZERO), p))


func _bananas_for(r) -> void:
	var p: Vector3 = r.ball.p
	for i in _ban_hash.get(_bcell(p), []):
		if _ban_t[i] <= 0.0 and p.distance_squared_to(map.bananas[i][0]) < PICK_R * PICK_R:
			_ban_t[i] = randf_range(13.0, 20.0)
			_show_banana(i, false)
			_ate(r, int(map.bananas[i][1]), map.bananas[i][0])
	for k in DROP_N:
		var d = _drops[k]
		if d != null and float(d["age"]) > 1.0 and p.distance_squared_to(d["p"]) < PICK_R * PICK_R:
			_drops[k] = null
			_drop_mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			_ate(r, 1, d["p"])


func _ate(r, value: int, at: Vector3) -> void:
	eaten += 1
	r.bananas += value
	r.pulse = 1.0
	r.squash = maxf(r.squash, 0.35)
	var human: bool = r.kind == "player" or r.kind == "helper"
	if human:
		_snd("bunch" if value > 1 else "munch", at, -7.0, 0.05)
		if value > 1 and _seen(at, 60.0):
			Fx.sparks(to_global(at), Color("ffe14d"), 8)
		if mode != null:
			mode.got_bananas(r)
	else:
		_snd("munch", at, -14.0, 0.2)


## A monkey lets a banana go (pooled, gone again after a while).
func drop_banana(p: Vector3) -> void:
	for k in DROP_N:
		if _drops[k] == null:
			_drops[k] = {"p": p, "age": 0.0, "y": p.y}
			_drop_mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, p))
			dropped += 1
			return


func live_drops() -> int:
	var c := 0
	for d in _drops:
		if d != null:
			c += 1
	return c


func _banana_tick(delta: float) -> void:
	for i in _ban_t.size():
		if _ban_t[i] > 0.0:
			_ban_t[i] -= delta
			if _ban_t[i] <= 0.0:
				_show_banana(i, true)
	for k in DROP_N:
		var d = _drops[k]
		if d != null:
			d["age"] += delta
			if float(d["age"]) > 45.0:
				_drops[k] = null
				_drop_mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


# ====================================================================== balls

const SHELL_SHADER := "
shader_type spatial;
render_mode blend_mix, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 q;
void vertex() { q = normalize(VERTEX); }
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.4);
	float belt = 1.0 - smoothstep(0.07, 0.1, abs(q.y));
	float cap = smoothstep(0.80, 0.83, abs(q.y));
	float dots = (1.0 - smoothstep(0.16, 0.2, length(vec2(abs(q.x) - 0.75, q.y)))) + (1.0 - smoothstep(0.16, 0.2, length(vec2(abs(q.z) - 0.75, q.y))));
	float mark = clamp(belt + cap * 0.8, 0.0, 1.0);
	vec3 c = mix(tint.rgb, vec3(1.0), f * 0.55 + clamp(dots, 0.0, 1.0) * 0.5);
	ALBEDO = c;
	ALPHA = clamp(0.09 + f * 0.62 + mark * 0.42, 0.0, 0.92);
}
"

const SHADOW_SHADER := "
shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.03, 0.02, 0.10);
	ALPHA = (1.0 - smoothstep(0.55, 1.0, d)) * 0.42;
}
"


func _shell_mat(c: Color) -> ShaderMaterial:
	var k := c.to_html()
	if not _shell_mats.has(k):
		var sh: Shader
		if _shell_mats.has("_sh"):
			sh = _shell_mats["_sh"]
		else:
			sh = Shader.new()
			sh.code = SHELL_SHADER
			_shell_mats["_sh"] = sh
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tint", c)
		m.render_priority = 2
		_shell_mats[k] = m
	return _shell_mats[k]


func add_roller(kind: String, who: Node3D, rider: Node3D, col: Color, at: Vector3, yaw: float, num := 0):
	if _shell_mesh == null:
		_shell_mesh = SphereMesh.new()
		_shell_mesh.radius = Ball.R
		_shell_mesh.height = Ball.R * 2.0
		_shell_mesh.radial_segments = 24
		_shell_mesh.rings = 12
		_shadow_mat = ShaderMaterial.new()
		_shadow_mat.shader = Shader.new()
		_shadow_mat.shader.code = SHADOW_SHADER
	var r := Roller.new()
	r.ball = Ball.new()
	r.ball.map = map
	r.ball.num = num
	r.ball.place(at, yaw)
	r.kind = kind
	r.who = who
	r.rider = rider
	r.col = col
	r.was = at
	r.node = Node3D.new()
	add_child(r.node)
	r.shell = MeshInstance3D.new()
	r.shell.mesh = _shell_mesh
	r.shell.material_override = _shell_mat(col)
	r.shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.shell.set_meta("_vr", true)
	r.node.add_child(r.shell)
	r.shadow = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2.5, 2.5)
	r.shadow.mesh = q
	r.shadow.material_override = _shadow_mat
	r.shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.shadow.set_meta("_vr", true)
	add_child(r.shadow)
	if kind == "resident":
		r.node.add_child(rider)
	r.node.position = at
	rollers.append(r)
	return r


func remove_roller(r) -> void:
	rollers.erase(r)
	if is_instance_valid(r.node):
		r.node.queue_free()
	if is_instance_valid(r.shadow):
		r.shadow.queue_free()


func _b_life() -> void:
	for i in RESIDENTS.size():
		var e: Dictionary = RESIDENTS[i]
		var holder := Node3D.new()
		CM.monkey(holder, e["fur"], e["hat"], i)
		var g: Vector3 = map.goals[(i * 4 + 1) % map.goals.size()]
		var r = add_roller("resident", null, holder, e["col"], g + Vector3(0, Ball.R + 0.1, 0), 90.0 * i)
		r.ai = {"goal": g, "t": 2.0, "drop": randf_range(3.0, 8.0), "stay": 0.0}
	# bumper cars
	var b := GM.begin()
	GM.add(b, Toon.cyl_mesh(1.35, 1.45, 0.5, 18), GM.xf(Vector3(0, 0.4, 0)), Color("2b2f45"))
	GM.add(b, Toon.sphere_mesh(1.15, 1.5, 16, 8), GM.xf(Vector3(0, 0.75, 0), Vector3.ZERO, Vector3(0.95, 1, 1.05)), Color("ff8a1e"))
	GM.add(b, Toon.box_mesh(Vector3(0.5, 0.06, 1.6)), GM.xf(Vector3(0, 1.4, 0.0)), Color("fffaf0"))
	for sx in [-1.0, 1.0]:
		GM.add(b, Toon.sphere_mesh(0.3), GM.xf(Vector3(0.42 * sx, 1.2, 0.85)), Color.WHITE)
		GM.add(b, Toon.sphere_mesh(0.15), GM.xf(Vector3(0.42 * sx, 1.22, 1.1)), Color("2b2f45"))
	GM.add(b, Toon.cyl_mesh(0.05, 0.05, 1.6, 6), GM.xf(Vector3(0, 2.0, -0.8)), Color("5b4a8a"))
	GM.add(b, Toon.sphere_mesh(0.2), GM.xf(Vector3(0, 2.8, -0.8)), Color("ffd92e"))
	var cm := GM.commit(b)
	for c in map.cars:
		var n := GM.place(self, cm, c["p"], c["yaw"], true, 170.0)
		n.set_meta("_vr", true)
		_car_nodes.append(n)
	mode = load("res://scripts/monkeysphere_mode.gd").attach(self)
	process_physics_priority = 10       # after Wren and the helpers have set their sticks


func roller_of(node):
	for r in rollers:
		if r.who == node:
			return r
	return null


func players() -> Array:
	var out: Array = []
	for r in rollers:
		if r.kind == "player" or r.kind == "helper":
			out.append(r)
	out.sort_custom(func(a, b): return a.ball.num < b.ball.num)
	return out


# ====================================================================== every tick

func _physics_process(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or map == null or mode == null:
		return
	var d: Vector3 = p.global_position - global_position
	awake = Vector2(d.x, d.z).length() < ACTIVE_R
	if not awake:
		return
	Snd.warm()
	_t += delta
	_banana_tick(delta)
	for r in rollers:
		r.was = r.ball.p
		r.was_up = r.ball.up
		if r.kind == "resident" or r.kind == "follower":
			_think(r, delta)
	for r in rollers:
		r.ball.step(delta)
		r.pulse = maxf(0.0, r.pulse - delta * 3.0)
		r.squash = maxf(0.0, r.squash - delta * 3.5)
	_bump_balls()
	_cars(delta)
	for r in rollers:
		if r.ball.state != "bubble" and r.ball.state != "hold":
			_bananas_for(r)
		_events(r)
	for i in _bump_ids.size():
		var po: Dictionary = _bump_ids[i]
		if float(po["pop"]) > 0.0:
			po["pop"] = maxf(0.0, float(po["pop"]) - delta * 4.0)
			_bump_xf(i)
	mode.after_balls(delta)


func _bump_balls() -> void:
	for i in rollers.size():
		var a = rollers[i].ball
		if a.state != "free" and a.state != "track":
			continue
		for j in range(i + 1, rollers.size()):
			var b = rollers[j].ball
			if b.state != "free" and b.state != "track":
				continue
			var d: Vector3 = b.p - a.p
			var l2 := d.length_squared()
			if l2 > 4.0 * Ball.R * Ball.R or l2 < 0.0001:
				continue
			var l := sqrt(l2)
			var n := d / l
			var push := (2.0 * Ball.R - l) * 0.5
			a.push_out(n * -push)
			b.push_out(n * push)
			var rel: float = (b.v - a.v).dot(n)
			if rel < 0.0:
				var k := -rel * 0.9 + (2.0 if rel < -2.0 else 0.0)
				a.shove(n * -k, -rel)
				b.shove(n * k, -rel)


func _cars(delta: float) -> void:
	var near := false
	for r in rollers:
		if absf(r.ball.p.x - Map.ARENA.x) < 60.0 and absf(r.ball.p.z - Map.ARENA.z) < 60.0 and r.kind != "resident":
			near = true
	var ac := Vector3(Map.ARENA.x, G, Map.ARENA.z)
	for i in map.cars.size():
		var c: Dictionary = map.cars[i]
		c["t"] -= delta
		c["bonk"] = maxf(0.0, float(c["bonk"]) - delta)
		var cp: Vector3 = c["p"]
		if float(c["t"]) <= 0.0:
			c["t"] = randf_range(1.2, 2.8)
			var goal := ac + Ribbon.dir_of(randf() * 360.0) * randf_range(2.0, Map.ARENA_R - 4.0)
			if near and randf() < 0.55:
				for r in rollers:
					if r.ball.p.distance_to(ac) < Map.ARENA_R:
						goal = Vector3(r.ball.p.x, G, r.ball.p.z)
						break
			c["goal"] = goal
		var to: Vector3 = c["goal"] - cp
		to.y = 0.0
		var cv: Vector3 = c["v"]
		if to.length() > 1.0:
			cv += to.normalized() * 11.0 * delta
		cv = cv.limit_length(9.0) * exp(-0.5 * delta)
		cp += cv * delta
		# walls
		var o := cp - ac
		o.y = 0.0
		if o.length() > Map.ARENA_R - 1.7:
			var n := o.normalized()
			cp = ac + n * (Map.ARENA_R - 1.7)
			if cv.dot(n) > 0.0:
				cv -= n * cv.dot(n) * 1.8
		# the arena's bumpers and each other
		for po in map.posts_near(cp):
			var f: Vector3 = po["p"]
			var q := Vector3(cp.x - f.x, 0, cp.z - f.z)
			var rr: float = float(po["r"]) + 1.4
			if q.length() < rr and q.length() > 0.01:
				cp = Vector3(f.x, cp.y, f.z) + q.normalized() * rr
				cv = q.normalized() * 6.0
		for j in i:
			var c2: Dictionary = map.cars[j]
			var d2: Vector3 = cp - c2["p"]
			d2.y = 0.0
			if d2.length() < 2.8 and d2.length() > 0.01:
				var n2 := d2.normalized()
				cp += n2 * (2.8 - d2.length())
				cv += n2 * 5.0
				c2["v"] = (c2["v"] as Vector3) - n2 * 5.0
		for r in rollers:
			var b = r.ball
			if b.state != "free":
				continue
			var d: Vector3 = b.p - (cp + Vector3(0, 0.9, 0))
			if absf(d.y) > 2.0:
				continue
			d.y = 0.0
			if d.length() < 1.4 + Ball.R and d.length() > 0.01:
				var n3 := d.normalized()
				b.p += n3 * (1.4 + Ball.R - d.length())
				var rel: float = (b.v - cv).dot(n3)
				b.v += n3 * (maxf(0.0, -rel) + 11.0) + Vector3(0, 4.5, 0)
				cv -= n3 * 4.0
				if float(c["bonk"]) <= 0.0:
					c["bonk"] = 0.3
					bonks += 1
					b._ev("bonk", b.p - n3, 1.2)
		c["p"] = cp
		c["v"] = cv
		if cv.length() > 0.6:
			c["yaw"] = lerp_angle(float(c["yaw"]), atan2(cv.x, cv.z), 1.0 - exp(-5.0 * delta))
		var nd: Node3D = _car_nodes[i]
		nd.position = cp + Vector3(0, 0.05 + float(c["bonk"]) * 0.9, 0)
		nd.rotation = Vector3(0, c["yaw"], 0)


## Aimless: wander to somewhere, chase a banana, bonk somebody, ride a road.
func _think(r, delta: float) -> void:
	var b = r.ball
	var ai: Dictionary = r.ai
	ai["t"] -= delta
	b.stick = Vector3.ZERO
	b.hop = false
	b.boost = false
	var chase = null
	if r.kind == "follower":
		var lead = roller_of(Game.player)
		if lead != null:
			chase = lead.ball
			var far: float = b.p.distance_to(chase.p)
			ai["lost"] = float(ai.get("lost", 0.0)) + delta if far > 45.0 else 0.0
			if float(ai["lost"]) > 5.0 and (chase.state == "free" or chase.state == "track"):
				ai["lost"] = 0.0
				b.bubble()
				b.to = chase.p + chase.up * 2.0 - chase.face * 3.0
				return
	if b.state == "track":
		var along := 1.0 if absf(b.vs) < 1.0 else signf(b.vs)
		if chase != null and b.rib.id != "gold" and absf(b.vs) < 4.0:
			along = 1.0
		b.stick = b.rib.ft * along
		ai["road"] = float(ai.get("road", 0.0)) + delta
		if b.rib.id == "gold" and float(ai["road"]) > 9.0:
			b.stick = (b.rib.ft * along * 0.6 - b.rib.fr * 0.8).normalized()
		return
	ai["road"] = 0.0
	if b.state != "free":
		return
	var goal: Vector3 = ai.get("goal", Vector3.ZERO)
	if chase != null:
		goal = chase.p - chase.face * 4.0
	elif float(ai["t"]) <= 0.0 or Vector2(b.p.x - goal.x, b.p.z - goal.z).length() < 2.5:
		goal = _goal_for(b)
		ai["goal"] = goal
		ai["t"] = randf_range(5.0, 11.0)
	if r.kind == "resident":
		ai["drop"] -= delta
		if float(ai["drop"]) <= 0.0 and b.grounded:
			ai["drop"] = randf_range(9.0, 18.0)
			drop_banana(b.p + Vector3(0, 0.15, 0))
	var to := Vector3(goal.x - b.p.x, 0, goal.z - b.p.z)
	var dist := to.length()
	if dist < 2.0 and chase != null:
		return
	to = to.normalized()
	# round the tower, not into it
	if b.p.y < 40.0 and Vector2(b.p.x, b.p.z).length() < 16.0 and dist > 8.0:
		var out := Vector3(b.p.x, 0, b.p.z).normalized()
		if to.dot(out) < 0.2:
			var tang := Vector3(out.z, 0, -out.x)
			if tang.dot(to) < 0.0:
				tang = -tang
			to = (tang + out * (0.6 if Vector2(b.p.x, b.p.z).length() < 11.0 else 0.0)).normalized()
	b.stick = to * (1.0 if chase != null else 0.75)
	if chase == null and randf() < delta * 0.12:
		b.boost = true
	elif chase != null and dist > 25.0:
		b.boost = true
	if randf() < delta * 0.15:
		b.hop = true


func _goal_for(b) -> Vector3:
	if b.p.y > 40.0:
		return [Vector3(0, 0, -18), Vector3(-20, 0, 0), Vector3(20, 0, 0)].pick_random() if b.p.length() < 60.0 else Map.CROWN + Vector3(0, 0, 2.5)
	if b.p.distance_to(Map.ISLET) < 16.0:
		return Map.ISLET
	var roll := randf()
	if roll < 0.35:
		var best := Vector3.ZERO
		var bd := 900.0
		for k in 30:
			var i: int = randi() % map.bananas.size()
			var q: Vector3 = map.bananas[i][0]
			var d: float = q.distance_squared_to(b.p)
			if _ban_t[i] <= 0.0 and absf(q.y - b.p.y) < 3.0 and d < bd:
				bd = d
				best = q
		if best != Vector3.ZERO:
			return best
	elif roll < 0.55:
		for r in rollers:
			if r.ball != b and absf(r.ball.p.y - b.p.y) < 4.0 and r.ball.p.distance_to(b.p) < 40.0:
				return r.ball.p
	return map.goals.pick_random()


## Is this spot near enough to any player's view to bother with effects?
func _seen(at: Vector3, d: float) -> bool:
	for r in rollers:
		if (r.kind == "player" or r.kind == "helper") and r.ball.p.distance_to(at) < d:
			return true
	return not mode.active and Game.player.global_position.distance_to(to_global(at)) < d


func _snd(n: String, at: Vector3, db: float, jitter := 0.08) -> void:
	if not _seen(at, 45.0):
		return
	var now := _t
	if now - float(_sound_gap.get(n, -1.0)) < 0.07:
		return
	_sound_gap[n] = now
	Snd.play(n, db, jitter)


func _events(r) -> void:
	var human: bool = r.kind == "player" or r.kind == "helper"
	var q := 0.0 if human else -8.0
	for e in r.ball.events:
		var at: Vector3 = e[1]
		var k: float = clampf(float(e[2]), 0.0, 1.5)
		match str(e[0]):
			"boost", "pad":
				_snd("zoom", at, -9.0 + q)
				if _seen(at, 40.0):
					Fx.dust(to_global(at - r.ball.up * 0.9), 4, Color("fff2c0"), 0.4)
				r.squash = 0.6
			"hop":
				_snd("wheel", at, -10.0 + q)
				r.squash = 0.5
			"land":
				if k > 0.35:
					_snd("fwump", at, -16.0 + q + k * 5.0)
					r.squash = minf(1.0, k)
					if _seen(at, 35.0):
						Fx.dust(to_global(at - r.ball.up * 0.9), 4, Color("efe3c8"), 0.35)
			"rail":
				if k > 0.35:
					_snd("wheel", at, -17.0 + q + k * 4.0)
			"bonk":
				_snd("bonk", at, -8.0 + q)
				r.squash = 1.0
				if _seen(at, 35.0):
					Fx.impact(to_global(at), Color("fff6c0"), 0.7)
				if human:
					mode.rumble(r, 0.35)
			"bumper":
				_snd("boing", at, -7.0 + q)
				r.squash = 1.0
				if human:
					mode.rumble(r, 0.25)
			"spring":
				_snd("spring", at, -6.0 + q)
			"launch", "cannon":
				_snd("fwump", at, -4.0 + q)
				_snd("zoom", at, -8.0 + q)
				if _seen(at, 60.0):
					Fx.dust(to_global(at), 8, Color("fffaf0"), 0.8)
				if human:
					mode.rumble(r, 0.5)
			"load":
				_snd("wheel", at, -8.0 + q)
			"splash":
				if _seen(at, 60.0):
					Fx.splash(to_global(Vector3(at.x, 0, at.z)))
				_snd("fwump", at, -10.0 + q)
			"bubble":
				if human:
					_snd("pop_out", at, -9.0)
			"check":
				if human:
					_snd("check", at, -16.0)
			"loop":
				if human:
					_snd("check", at, -12.0)
	r.ball.events.clear()


# ====================================================================== drawing

func _process(delta: float) -> void:
	if not awake or mode == null:
		return
	if _top != null:
		_top.rotation.y = fmod(_top.rotation.y + delta * 0.3, TAU)
	var f := Engine.get_physics_interpolation_fraction()
	for r in rollers:
		var p: Vector3 = r.smooth(f)
		r.node.position = p
		var sq: float = r.squash * 0.16 * absf(sin(r.squash * 9.0))
		r.shell.basis = Basis(r.ball.spin).scaled(Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq))
		_draw_rider(r, p, delta)
		_draw_shadow(r, p)


func _draw_rider(r, p: Vector3, delta: float) -> void:
	if r.rider == null or not is_instance_valid(r.rider):
		return
	var b = r.ball
	var sp: float = minf(b.speed(), 20.0) if b.state != "bubble" else 0.0
	r.run_t += delta * (5.0 + sp * 0.9)
	var bob := absf(sin(r.run_t)) * 0.09 * clampf(sp / 6.0, 0.0, 1.0)
	var bs: Basis = b.stand()
	if b.state == "fly" or (b.state == "free" and not b.grounded):
		bs = bs * Basis(Vector3.RIGHT, 0.18 + sin(r.run_t * 0.4) * 0.12)
	elif r.kind != "player" and sp > 1.0:
		bs = bs * Basis(Vector3.RIGHT, clampf(sp * 0.012, 0.0, 0.2)) * Basis(Vector3.BACK, sin(r.run_t) * 0.1)
	var at: Vector3 = p + b.up * (-Ball.R + 0.1 + bob)
	var xf := Transform3D(bs.scaled_local(Vector3.ONE * RIDER_SCALE), at)
	match r.kind:
		"resident":
			r.rider.transform = Transform3D(xf.basis, xf.origin - r.node.position)
		"follower":
			r.rider.global_transform = global_transform * xf
		_:
			r.rider.global_transform = global_transform * xf


func _draw_shadow(r, p: Vector3) -> void:
	var b = r.ball
	var n: Vector3 = b.up
	var at: Vector3
	if b.state == "track":
		at = p - n * (Ball.R + b.h - 0.07)
	elif b.grounded:
		at = p - n * (Ball.R - 0.07)
	else:
		n = Vector3.UP
		at = Vector3(p.x, Map.ground(p.x, p.z) + 0.08, p.z)
		if p.y > Map.SUMMIT_Y and Vector2(p.x, p.z).length() < Map.SUMMIT_R:
			at.y = Map.SUMMIT_Y + 0.08
	r.shadow.visible = b.state != "hold" and (b.grounded or at.y > 0.2)
	var x := n.cross(b.face).normalized()
	if x.length() < 0.5:
		x = n.cross(Vector3.RIGHT).normalized()
	r.shadow.transform = Transform3D(Basis(x, n, x.cross(n)), at)


# ====================================================================== music

## A bright, bouncy romp in F (original).
static func song() -> Dictionary:
	var A := "F5:0.5 A5:0.5 C6:0.5 A5:0.5 F5:0.5 A5:0.5 G5:1 | Bb5:0.5 A5:0.5 G5:0.5 F5:0.5 G5:1 C5:1 | F5:0.5 A5:0.5 C6:0.5 D6:0.5 C6:1 A5:1 | G5:0.5 A5:0.5 Bb5:0.5 G5:0.5 C6:2 | D6:0.5 C6:0.5 Bb5:0.5 A5:0.5 Bb5:1 D5:1 | C6:0.5 Bb5:0.5 A5:0.5 G5:0.5 A5:1 F5:1 | G5:0.5 Bb5:0.5 A5:0.5 G5:0.5 E5:1 G5:1 | F5:1 C5:0.5 F5:0.5 F5:1 -:1"
	var B := "D5:1 F5:0.5 A5:0.5 D6:1 A5:1 | C6:0.5 A5:0.5 F5:1 C5:2 | Bb4:1 D5:0.5 F5:0.5 Bb5:1 F5:1 | A5:0.5 G5:0.5 E5:1 G5:2 | D5:1 F5:0.5 A5:0.5 D6:1 F6:1 | E6:0.5 C6:0.5 A5:1 C6:2 | Bb5:0.5 C6:0.5 Bb5:0.5 A5:0.5 G5:1 Bb5:1 | C6:1 G5:1 E5:1 C5:1"
	return {
		"bpm": 142, "bpb": 4, "echo": 0.14, "gain": 0.9,
		"chords": "F C F C | Bb F C F | Dm F Bb C | Dm Am Gm C",
		"parts": [
			{"inst": "flute", "vol": 0.4, "pan": 0.15, "notes": A + " " + B},
			{"inst": "glock", "vol": 0.2, "pan": 0.45, "notes": A + " -:32"},
			{"inst": "brass", "vol": 0.22, "pan": -0.3, "notes": "-:32 " + B, "oct": -1},
			{"inst": "guitar", "vol": 0.26, "pan": -0.45, "seq": "-:0.5 c:0.5 -:0.5 c:0.5 -:0.5 c:0.5 c:0.5 c:0.5", "low": 55},
			{"inst": "bass", "vol": 0.5, "seq": "0:1 2:0.5 0:0.5 2:1 1:1", "low": 36},
			{"kit": "k...k...k...k.k.", "step": 0.25, "vol": 0.34},
			{"kit": "....x.......x..x", "step": 0.25, "vol": 0.28},
			{"kit": "t.t.t.t.", "step": 0.5, "vol": 0.16},
			{"kit": "c...............", "step": 0.25, "vol": 0.26, "bars": [[0, 1], [8, 9]]},
		],
	}
