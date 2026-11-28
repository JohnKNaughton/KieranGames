extends Node3D
## The tribal step pyramids of Veggie Survival Island (veggie_island.gd builds
## this as a child, in island-local space), east of the hot springs:
##   Sky Temple      (all three tribes, 7 tiers) with the hang-gliding port on top
##   Leafy Ziggurat  (Leafy Tribe, 5 tiers) by the river mouth; warm-stone thermal
##   Pod Pyramid     (Pod Tribe, 4 tiers) on the east shore
## Every tier is a solid stone block (free-climb its faces, mantle the ledges),
## each pyramid has a stair block up one face, tribe banners at the foot and
## big carved veggie faces. The port: wooden deck, launch ramp, a windsock that
## follows Game.wind_dir, a rack of colourful gliders and the glider-master
## Amelia Aubergine. "Take a glider" straps one on Wren (glider.gd).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Glider = preload("res://scripts/glider.gd")
const Folk = preload("res://scripts/veggie_folk.gd")

const MASTER := "Amelia Aubergine"
const PYRAMIDS := [
	{"c": Vector2(65, 25), "n": 7, "th": 2.4, "top": 3.5, "sb": 1.2, "stair": Vector2(0, 1), "tribe": "all", "name": "Sky Temple"},
	{"c": Vector2(44, 48), "n": 5, "th": 2.2, "top": 2.5, "sb": 1.3, "stair": Vector2(0, -1), "tribe": "leafy", "name": "Leafy Ziggurat"},
	{"c": Vector2(76, -4), "n": 4, "th": 2.0, "top": 2.0, "sb": 1.2, "stair": Vector2(-1, 0), "tribe": "pod", "name": "Pod Pyramid"},
]
const STONE_A := Color("dcb47c")
const STONE_B := Color("c99a60")
const STEP_C := Color("e8cc96")
const WOOD := Color("a8743f")
const WOOD_D := Color("7a5230")
const RACK_COLS := [[Color("ff6b3d"), Color("ffd23f")], [Color("3fa9f5"), Color("ffffff")], [Color("6cc04a"), Color("ffd23f")], [Color("a05ad8"), Color("ff8ac8")]]
const STAIR_SLOPE := 0.74          # tan(36.5 deg): walkable (player floor_max_angle is 48)

var isle
var tops: Array = []               # island-local top centre of each pyramid
var deck_y := 0.0
var deck_c := Vector3.ZERO
var ramp_a := Vector3.ZERO         # launch ramp: top (on the deck) ...
var ramp_b := Vector3.ZERO         # ... and the lip
var rack_slots: Array = []
var rack: Node3D
var master
var sock: Node3D
var flock: Node3D
var out_count := 0
var t := 0.0


## True inside a pyramid footprint or its stairs (island-local), for _plants().
static func blocked(x: float, z: float) -> bool:
	for d in PYRAMIDS:
		var c: Vector2 = d["c"]
		var half: float = float(d["top"]) + (int(d["n"]) - 1) * float(d["sb"]) + 2.5
		var q := Vector2(x, z) - c
		if absf(q.x) < half and absf(q.y) < half:
			return true
		var sd: Vector2 = d["stair"]
		var run: float = float(d["top"]) + int(d["n"]) * float(d["th"]) / STAIR_SLOPE + 6.0
		var along := q.dot(sd)
		var side := absf(q.dot(Vector2(-sd.y, sd.x)))
		if along > 0.0 and along < run and side < 4.5:
			return true
	return false


func build(vi) -> void:
	isle = vi
	name = "VeggiePyramids"
	add_to_group("glider_port")
	for d in PYRAMIDS:
		_pyramid(d)
	_port_static()
	GM.bake(self)
	_port_live()
	# warm temple stones and the sea breeze off the Sky Temple ramp: thermals
	var a: Vector3 = to_global(ramp_b + (ramp_b - ramp_a).normalized() * 26.0)
	Glider.add_thermal(Vector2(a.x, a.z), 20.0, 4.2, a.y + 95.0)
	var lz: Vector3 = to_global(tops[1])
	Glider.add_thermal(Vector2(lz.x, lz.z), 13.0, 3.4, lz.y + 60.0)
	flock = load("res://scripts/glider_flock.gd").new()
	flock.name = "VeggieGliders"
	add_child(flock)
	flock.setup(self)


# ================================================================ pyramids

func _pyramid(d: Dictionary) -> void:
	var c: Vector2 = d["c"]
	var n: int = d["n"]
	var th: float = d["th"]
	var top: float = d["top"]
	var sb: float = d["sb"]
	var tribe: String = d["tribe"]
	var g0: float = isle.height(c.x, c.y)
	var half0 := top + (n - 1) * sb
	var minh := g0
	for i in 5:
		for j in 5:
			minh = minf(minh, isle.height(c.x - half0 + i * half0 * 0.5, c.y - half0 + j * half0 * 0.5))
	var ybot := minh - 1.5
	var tribes := ["root", "leafy", "pod"] if tribe == "all" else [tribe]
	for k in n:
		var hk := top + (n - 1 - k) * sb
		var y1 := g0 + (k + 1) * th
		var y0 := ybot if k == 0 else g0 + k * th - 0.5
		Toon.solid_box(self, Vector3(hk * 2.0, y1 - y0, hk * 2.0), STONE_A if k % 2 == 0 else STONE_B, Vector3(c.x, (y0 + y1) * 0.5, c.y))
		# painted tribe band round the lip of each tier
		var tc: Dictionary = isle.TRIBES[tribes[k % tribes.size()]]
		Toon.box(self, Vector3(hk * 2.0 + 0.14, 0.3, hk * 2.0 + 0.14), tc["a"], Vector3(c.x, y1 - 0.11, c.y))
	var yt := g0 + n * th
	tops.append(Vector3(c.x, yt, c.y))
	# the stair block up one face
	var sd: Vector2 = d["stair"]
	var dir := Vector3(sd.x, 0, sd.y)
	var e := Vector3(c.x, 0, c.y) + dir * top
	var run := 10.0
	var gs := g0
	for it in 4:
		var sp := e + dir * run
		gs = isle.height(sp.x, sp.z)
		run = maxf(4.0, (yt - gs) / STAIR_SLOPE)
	var s := e + dir * run
	var rise := yt - gs
	var m := maxi(4, ceili(rise / 0.42))
	var low := minf(gs, minh) - 1.2
	for i in m:
		var u0 := float(i) / m
		var u1 := float(i + 1) / m
		var hy := gs + rise * u1
		var p0 := s.lerp(e, u0)
		var p1 := s.lerp(e, u1)
		var mid := (p0 + p1) * 0.5
		var depth := p0.distance_to(p1) + 0.02
		var sz := Vector3(3.6, hy - low, depth) if absf(sd.y) > 0.5 else Vector3(depth, hy - low, 3.6)
		Toon.box(self, sz, STEP_C if i % 2 == 0 else STEP_C.darkened(0.06), Vector3(mid.x, (hy + low) * 0.5, mid.z))
	# side cheeks of the stair block
	var side := Vector3(-sd.y, 0, sd.x)
	for sx in [-1.0, 1.0]:
		var a: Vector3 = s + side * 2.05 * sx
		var b: Vector3 = e + side * 2.05 * sx
		var ch := Toon.box(self, Vector3(0.5, 0.5, a.distance_to(b) + 0.4), STONE_B, Vector3.ZERO)
		var ay := Vector3(a.x, gs + 0.45, a.z)
		var by := Vector3(b.x, yt + 0.45, b.z)
		ch.position = (ay + by) * 0.5
		ch.basis = Basis.looking_at((by - ay).normalized(), Vector3.UP)
		# finial posts at the foot
		Toon.box(self, Vector3(0.8, 1.4, 0.8), STONE_A, Vector3(a.x, gs + 0.7, a.z))
		Toon.ball(self, 0.42, isle.TRIBES[tribes[0 if sx < 0.0 else (tribes.size() - 1)]]["a"], Vector3(a.x, gs + 1.75, a.z))
	# one walkable slope under the steps (the steps are visual)
	var body := StaticBody3D.new()
	body.name = "Stairs"
	add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var from := Vector3(s.x, gs + 0.2, s.z)
	var to := Vector3(e.x, yt + 0.02, e.z) - dir * 0.8
	var dv := to - from
	bs.size = Vector3(3.6, 0.6, dv.length() + 0.6)
	cs.shape = bs
	var bb := Basis.looking_at(dv.normalized(), Vector3.UP)
	cs.transform = Transform3D(bb, (from + to) * 0.5 - bb.y * 0.3)
	body.add_child(cs)
	# carved veggie faces on the other three sides
	var fk := maxi(0, n - 3)
	var hf := top + (n - 1 - fk) * sb
	var fy := g0 + fk * th + th * 0.5 + 0.1
	var fi := 0
	for fd in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if fd == sd:
			continue
		var nrm := Vector3(fd.x, 0, fd.y)
		_face(Vector3(c.x, fy, c.y) + nrm * (hf + 0.06), nrm, tribes[fi % tribes.size()], th)
		fi += 1
	# banners at the foot of the stairs
	for k in tribes.size():
		var off: float = (k - (tribes.size() - 1) * 0.5) * 3.2
		var bp := s + dir * 2.5 + side * (off if tribes.size() > 1 else 3.4)
		if tribes.size() > 1 and k == 1:
			bp = s + dir * 3.6
		isle._banner(Vector3(bp.x, isle.height(bp.x, bp.z), bp.z), tribes[k])
	if tribe != "all":
		isle._banner(Vector3(s.x - side.x * 3.4, isle.height(s.x - side.x * 3.4, s.z - side.z * 3.4), s.z - side.z * 3.4), tribe)
		_shrine(Vector3(c.x, yt, c.y), tribe, top)


## A big carved and painted veggie face set into a tier wall.
func _face(pos: Vector3, nrm: Vector3, tribe: String, th: float) -> void:
	var f := Node3D.new()
	add_child(f)
	f.position = pos
	f.basis = Basis.looking_at(-nrm, Vector3.UP)   # +Z points out of the wall
	var tc: Dictionary = isle.TRIBES[tribe]
	var hh := th * 0.84
	var body_c: Color = (tc["a"] as Color).lerp(STONE_A, 0.25)
	match tribe:
		"root":   # carrot: tapered orange face, leafy top
			Toon.box(f, Vector3(2.4, hh, 0.22), body_c, Vector3(0, 0, 0.05))
			for k in 3:
				Toon.cyl(f, 0.0, 0.22, 0.9, Color("4f9e3a"), Vector3((k - 1) * 0.45, hh * 0.5 + 0.38, 0.1), Vector3(0, 0, (k - 1) * -22.0))
		"leafy":  # broccoli: green face with floret crown
			Toon.box(f, Vector3(2.4, hh, 0.22), body_c, Vector3(0, 0, 0.05))
			for k in 4:
				Toon.ball(f, 0.42, Color("3f8f3a") if k % 2 == 0 else Color("5fb348"), Vector3((k - 1.5) * 0.6, hh * 0.5 + 0.2, 0.08), Vector3(1, 0.8, 0.5))
		_:        # pod: pea-pod face with three peas on top
			Toon.box(f, Vector3(2.4, hh, 0.22), body_c, Vector3(0, 0, 0.05))
			for k in 3:
				Toon.ball(f, 0.3, Color("8fd14f"), Vector3((k - 1) * 0.62, hh * 0.5 + 0.22, 0.08))
	# eyes, brows, cheeks and a big grin, carved Wind Waker simple
	for sx in [-1.0, 1.0]:
		Toon.ball(f, 0.3, Color("fff8ea"), Vector3(sx * 0.55, hh * 0.12, 0.2), Vector3(0.85, 1.0, 0.35))
		Toon.ball(f, 0.15, Color("2a1a2a"), Vector3(sx * 0.5, hh * 0.1, 0.3), Vector3(1, 1, 0.4), false)
		Toon.box(f, Vector3(0.5, 0.1, 0.1), Color("3a2416"), Vector3(sx * 0.55, hh * 0.38, 0.22), Vector3(0, 0, sx * -12.0), false)
		Toon.ball(f, 0.16, Color("ff8a8a"), Vector3(sx * 0.85, -hh * 0.12, 0.2), Vector3(1, 0.7, 0.3), false)
	Toon.box(f, Vector3(0.9, 0.14, 0.1), Color("3a2416"), Vector3(0, -hh * 0.26, 0.22), Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		Toon.box(f, Vector3(0.22, 0.12, 0.1), Color("3a2416"), Vector3(sx * 0.5, -hh * 0.2, 0.22), Vector3(0, 0, sx * 30.0), false)


## A tiny open shrine with a veggie idol on top of the smaller pyramids.
func _shrine(c: Vector3, tribe: String, top: float) -> void:
	var tc: Dictionary = isle.TRIBES[tribe]
	var r := top * 0.62
	for k in 4:
		var a := k * TAU / 4.0 + PI * 0.25
		Toon.cyl(self, 0.16, 0.2, 2.2, WOOD, c + Vector3(cos(a) * r, 1.1, sin(a) * r))
	Toon.solid(self, Toon.cyl_mesh(0.0, r * 1.5, 1.5, 4), tc["a"], c + Vector3(0, 2.95, 0), Vector3(0, 45, 0))
	Toon.ball(self, 0.22, tc["b"], c + Vector3(0, 3.85, 0))
	Toon.cyl(self, 0.6, 0.7, 0.5, STONE_B, c + Vector3(0, 0.25, 0))
	Toon.ball(self, 0.5, Color("8fd14f") if tribe == "pod" else Color("3f8f3a"), c + Vector3(0, 1.0, 0), Vector3(1, 1.15, 1))
	for sx in [-1.0, 1.0]:
		Toon.ball(self, 0.08, Color("2a1a2a"), c + Vector3(sx * 0.16, 1.08, 0.46), Vector3.ONE, false)


# ================================================================ the port

func _port_static() -> void:
	var c: Vector3 = tops[0]
	deck_y = c.y + 0.3
	deck_c = Vector3(c.x, deck_y, c.z)
	Toon.solid_box(self, Vector3(8.6, 0.3, 8.6), WOOD, c + Vector3(0, 0.15, 0))
	for k in 6:
		Toon.box(self, Vector3(8.62, 0.04, 0.08), WOOD_D, c + Vector3(0, 0.31, -3.6 + k * 1.44), Vector3.ZERO, false)
	# railings: north and west edges (stairs arrive from the south, the ramp leaves east)
	for side in [[Vector3(0, 0, -4.15), Vector3(8.6, 0, 0)], [Vector3(-4.15, 0, 0), Vector3(0, 0, 8.6)], [Vector3(2.6, 0, 4.15), Vector3(3.4, 0, 0)], [Vector3(-2.6, 0, 4.15), Vector3(3.4, 0, 0)]]:
		var o: Vector3 = side[0]
		var ext: Vector3 = side[1]
		var sz := Vector3(maxf(ext.x, 0.16), 0.14, maxf(ext.z, 0.16))
		Toon.box(self, sz, WOOD_D, c + o + Vector3(0, 1.25, 0))
		var rb := StaticBody3D.new()
		add_child(rb)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(sz.x, 1.0, sz.z)
		cs.shape = bs
		cs.position = c + o + Vector3(0, 0.8, 0)
		rb.add_child(cs)
		var npost := int(maxf(ext.x, ext.z) / 1.7) + 1
		for k in npost:
			var u := float(k) / maxf(1.0, npost - 1)
			var pp := c + o - ext * 0.5 + ext * u
			Toon.cyl(self, 0.09, 0.1, 1.3, WOOD_D, pp + Vector3(0, 0.95, 0), Vector3.ZERO, true, 8)
	# launch ramp off the east edge, with a little kicker lip
	ramp_a = Vector3(c.x + 4.3, deck_y, c.z)
	ramp_b = Vector3(c.x + 13.5, deck_y - 1.8, c.z)
	Toon.ramp(self, ramp_a, ramp_b, 3.2, WOOD, 0.3)
	Toon.ramp(self, ramp_b, ramp_b + Vector3(1.2, 0.35, 0), 3.2, WOOD.lightened(0.1), 0.3)
	for k in 7:
		var u := float(k) / 6.0
		var pp := ramp_a.lerp(ramp_b, u)
		Toon.box(self, Vector3(0.1, 0.04, 3.22), WOOD_D, pp + Vector3(0, 0.01, 0), Vector3(0, 0, -rad_to_deg(atan2(1.8, 9.2))), false)
	for sz in [-1.0, 1.0]:
		var ra := ramp_a + Vector3(0, 0.75, 1.62 * sz)
		var rbp := ramp_b + Vector3(0, 0.75, 1.62 * sz)
		var rail := Toon.box(self, Vector3(0.1, 0.1, ra.distance_to(rbp)), Color("e0453a"), (ra + rbp) * 0.5)
		rail.basis = Basis.looking_at((rbp - ra).normalized(), Vector3.UP)
		for u in [0.0, 0.5, 1.0]:
			Toon.cyl(self, 0.06, 0.07, 0.8, WOOD_D, ramp_a.lerp(ramp_b, u) + Vector3(0, 0.38, 1.62 * sz), Vector3.ZERO, true, 6)
		# long stilts from the lip down to the beach
		var foot := Vector3(ramp_b.x - 0.6, 0, ramp_b.z + 1.3 * sz)
		var gy: float = isle.height(foot.x, foot.z) - 0.5
		var top_y := ramp_b.y - 0.3
		Toon.cyl(self, 0.22, 0.28, top_y - gy, WOOD_D, Vector3(foot.x, (top_y + gy) * 0.5, foot.z), Vector3.ZERO, true, 8)
		var bf := Vector3(foot.x - 5.0, isle.height(foot.x - 5.0, foot.z) - 0.3, foot.z)
		var bt := Vector3(foot.x, top_y - 1.0, foot.z)
		var brace := Toon.cyl(self, 0.12, 0.12, bf.distance_to(bt), WOOD, (bf + bt) * 0.5, Vector3.ZERO, true, 6)
		brace.basis = Basis.looking_at((bt - bf).normalized(), Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	# launch arch with bunting
	for sz in [-1.0, 1.0]:
		Toon.cyl(self, 0.14, 0.16, 3.4, WOOD_D, ramp_a + Vector3(0.3, 1.7, 1.75 * sz), Vector3.ZERO, true, 8)
	Toon.box(self, Vector3(0.3, 0.5, 4.0), Color("e0453a"), ramp_a + Vector3(0.3, 3.5, 0))
	for k in 7:
		var col: Color = [Color("ffd23f"), Color("6cc04a"), Color("3fa9f5"), Color("ff6b3d")][k % 4]
		Toon.cyl(self, 0.0, 0.2, 0.42, col, ramp_a + Vector3(0.35, 3.05, -1.5 + k * 0.5), Vector3(180, 0, 0), false, 3)
	# striped awning over the glider rack (north side)
	for sx in [-3.6, 2.2]:
		Toon.cyl(self, 0.11, 0.13, 3.3, WOOD_D, c + Vector3(sx, 1.95, -1.9), Vector3.ZERO, true, 8)
	for k in 6:
		var col2: Color = Color("ffffff") if k % 2 == 0 else Color("ff6b3d")
		Toon.box(self, Vector3(0.98, 0.1, 2.6), col2, c + Vector3(-3.1 + k * 0.97, 3.55, -2.95), Vector3(-14, 0, 0))
	# the rack itself: a long rail on two A-frames
	for sx in [-3.3, 1.9]:
		for sz in [-0.35, 0.35]:
			Toon.cyl(self, 0.07, 0.08, 1.9, WOOD, c + Vector3(sx, 1.15, -3.3 + sz), Vector3(sz * 30.0, 0, 0), true, 6)
	Toon.cyl(self, 0.08, 0.08, 5.6, WOOD_D, c + Vector3(-0.7, 2.0, -3.3), Vector3(0, 0, 90), true, 8)
	# sign: a painted board on two posts, lettered on both faces
	var sp := c + Vector3(-4.22, 2.0, 1.8)
	Toon.box(self, Vector3(0.14, 1.05, 4.7), WOOD, sp)
	Toon.box(self, Vector3(0.1, 1.25, 4.9), WOOD_D, sp)
	for sz in [-2.1, 2.1]:
		Toon.cyl(self, 0.09, 0.1, 2.2, WOOD_D, sp + Vector3(0, -0.6, sz), Vector3.ZERO, true, 6)
	for face in [1.0, -1.0]:
		var sg := Label3D.new()
		sg.name = "PortSign" + ("Front" if face > 0.0 else "Back")
		sg.text = "SKY PORT
Gliders: free.  Landings: your problem."
		sg.font_size = 46
		sg.outline_size = 12
		sg.modulate = Color("fff4d6")
		sg.outline_modulate = Color(0.1, 0.07, 0.13)
		sg.pixel_size = 0.0044
		sg.position = sp + Vector3(0.1 * face, 0.0, 0.0)
		sg.rotation_degrees.y = 90.0 if face > 0.0 else -90.0
		sg.visibility_range_end = 40.0
		sg.double_sided = false
		add_child(sg)


func _port_live() -> void:
	var c: Vector3 = tops[0]
	# gliders on the rack (they vanish while Wren has one out)
	for k in RACK_COLS.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Glider.wing_mesh(RACK_COLS[k][0], RACK_COLS[k][1])
		mi.material_override = GM.vmat(true)
		mi.position = c + Vector3(-2.9 + k * 1.3, 2.35, -3.0)
		mi.rotation = Vector3(-1.2, 0, 0)
		mi.scale = Vector3.ONE * 0.62
		add_child(mi)
		rack_slots.append(mi)
	# the rack spot: "Take a glider"
	rack = RackSpot.new()
	rack.port = self
	rack.position = c + Vector3(-0.7, 0.3, -2.2)
	add_child(rack)
	# windsock on the north-east corner: points downwind, droops in a calm
	var pole := c + Vector3(3.9, 0.3, -3.9)
	Toon.cyl(self, 0.07, 0.09, 5.0, Color("e8e4dc"), pole + Vector3(0, 2.5, 0), Vector3.ZERO, true, 8)
	Toon.ball(self, 0.14, Color("ffd23f"), pole + Vector3(0, 5.05, 0))
	sock = Node3D.new()
	sock.name = "Windsock"
	sock.position = pole + Vector3(0, 4.8, 0)
	add_child(sock)
	Toon.add_mesh(sock, Toon.torus_mesh(0.34, 0.42), Color("e8e4dc"), Vector3(0, 0, 0.05), Vector3(90, 0, 0))
	for k in 4:
		var r0 := 0.4 - k * 0.07
		var seg := Toon.cyl(sock, r0 - 0.07, r0, 0.55, Color("ff5a2a") if k % 2 == 0 else Color("ffffff"), Vector3(0, 0, 0.3 + k * 0.55), Vector3(90, 0, 0), true, 12)
		seg.name = "Seg%d" % k
	# the glider-master
	master = isle._spawn("eggplant", MASTER, "wander", Vector3(c.x - 1.2, 0, c.z + 0.8), {"rad": 1.4, "acc": "headband", "acc_col": Color("3fa9f5"), "mood": "grin", "yaw": PI * 0.5})
	master.fixed_y = deck_y
	master.on_talk = _talk_master
	master.home = Vector3(c.x - 1.2, deck_y, c.z + 0.8)
	var top := Folk.height_of("eggplant")
	var wdt := Folk.width_of("eggplant")
	# flight goggles pushed up on her forehead
	for sx in [-1.0, 1.0]:
		Toon.add_mesh(master.model, Toon.torus_mesh(0.07, 0.12), Color("d9a84a"), Vector3(sx * 0.15, top * 0.82, wdt * 0.42), Vector3(90, 0, 0))
		Toon.ball(master.model, 0.08, Color("9fe0ff"), Vector3(sx * 0.15, top * 0.82, wdt * 0.44), Vector3(1, 1, 0.5), false)


func _process(delta: float) -> void:
	t += delta
	var p = Game.player
	if p == null or not is_instance_valid(p) or sock == null:
		return
	if p.global_position.distance_to(sock.global_position) > 180.0:
		return
	var w := Glider.wind_vec()
	var ws := clampf(w.length() / Glider.WIND_PUSH, 0.0, 1.0)
	if w.length() > 0.01:
		var want := atan2(w.x, w.z)
		sock.rotation.y = lerp_angle(sock.rotation.y, want, 1.0 - exp(-2.0 * delta))
	sock.rotation.x = lerpf(sock.rotation.x, lerpf(1.1, 0.08, ws), 1.0 - exp(-2.0 * delta))
	sock.rotation.z = sin(t * (5.0 + ws * 6.0)) * 0.08 * ws
	for k in 4:
		var seg := sock.get_node_or_null("Seg%d" % k) as Node3D
		if seg:
			seg.rotation.y = sin(t * 8.0 - k * 0.9) * 0.05 * k * (0.4 + ws)


# ================================================================ glider service

func can_take() -> bool:
	var p = Game.player
	if p == null or p.in_boat or p.riding != null:
		return false
	var g = p.get("glider")
	return g == null or not bool(g.worn)


## Strap a glider on Wren and send her off the end of the ramp.
func take_glider() -> bool:
	if not can_take():
		return false
	var p = Game.player
	var g = Glider.attach(p)
	if g == null:
		return false
	var dir := (ramp_b - ramp_a)
	dir.y = 0.0
	dir = dir.normalized()
	p.global_position = to_global(ramp_b + dir * 1.6 + Vector3(0, 0.9, 0))
	p.velocity = Vector3.ZERO
	Game.rig.yaw = atan2(dir.x, dir.z) + PI
	Game.rig.pitch = -0.2
	Game.rig.snap()
	g.launch(global_basis * dir, 15.0)
	out_count += 1
	_refresh_rack()
	if master:
		master.shout(["Clear skies!", "Wheee! I mean: good luck!", "Lean into it!"].pick_random(), 2.2)
		Sfx.babble(MASTER, 3)
	return true


## glider.gd: the glider is flying home to the rack.
func glider_away() -> void:
	await get_tree().create_timer(2.2).timeout
	out_count = maxi(0, out_count - 1)
	_refresh_rack()


func _refresh_rack() -> void:
	for i in rack_slots.size():
		(rack_slots[i] as Node3D).visible = i >= mini(out_count, 1)


func _talk_master(_f) -> void:
	var S := MASTER
	if not Game.flag("glider_met"):
		Game.set_flag("glider_met")
		await Game.say([[S, "Ahoy, groundling! Amelia Aubergine, glider-master of the Sky Port. Purple, proud, and VERY aerodynamic."],
			[S, "The Tribes built this temple to be closer to the sun. I built a ramp off it to be closer to EVERYTHING."]])
	var r: int = await Game.ask(S, "Fancy a flight?", ["Take a glider!", "How do I fly?", "Not today"])
	match r:
		0:
			take_glider()
		1:
			await Game.say([[S, "Left and right to steer. Push forward to dive: fast! Pull back to climb, but you'll slow down."],
				[S, "Warm air rises. Circle in it over the volcano, off the end of my ramp, or above any sunny island, and up you go!"],
				[S, "Crouch or interact to let go. Land on anything and the glider comes home to me by itself. It's very loyal. More loyal than the Pod Tribe."],
				[S, "Flown once? Then jump while falling from anywhere high, and your glider pops open. Don't ask how. Aeronautics."]])
		_:
			await Game.say([[S, "Suit yourself! The sky will wait. The sky is VERY patient. Unlike me."]])


func debug_views() -> Array:
	var c: Vector3 = tops[0]
	var out := []
	out.append(_view("98_veggie_pyramids", Vector2(c.x - 40, c.z + 46), Vector2(c.x - 6, c.z + 4), -0.18))
	out.append(_view("98_veggie_stairs", Vector2(c.x + 3, c.z + 34), Vector2(c.x, c.z + 8), 0.12))
	out.append({"name": "98_veggie_port", "pos": to_global(deck_c + Vector3(-2.6, 0.2, 2.8)), "yaw": atan2(-1.0, 1.0), "pitch": -0.25, "face": atan2(1.0, -1.0)})
	out.append({"name": "98_veggie_ramp", "pos": to_global(deck_c + Vector3(-2.5, 0.2, 0.5)), "yaw": -PI * 0.5 + 0.35, "pitch": -0.2, "face": PI * 0.5})
	var l: Vector3 = tops[1]
	out.append(_view("98_veggie_ziggurat", Vector2(l.x - 14, l.z - 26), Vector2(l.x, l.z), -0.05))
	var q: Vector3 = tops[2]
	out.append(_view("98_veggie_podpyr", Vector2(q.x - 26, q.z - 10), Vector2(q.x, q.z), -0.05))
	return out


func _view(nm: String, from: Vector2, to: Vector2, pitch: float) -> Dictionary:
	var l := to - from
	return {"name": nm, "pos": to_global(Vector3(from.x, isle.height(from.x, from.y) + 0.5, from.y)), "yaw": atan2(-l.x, -l.y), "pitch": pitch, "face": atan2(l.x, l.y)}


## The rack spot Wren talks to: "Take a glider".
class RackSpot extends Node3D:
	var port
	var interact_radius := 3.4

	func _ready() -> void:
		add_to_group("interactable")
		add_to_group("glider_port_spot")

	func get_prompt() -> String:
		return "Take a glider"

	func can_interact() -> bool:
		return port != null and port.can_take()

	func interact() -> void:
		Sfx.ui("confirm")
		port.take_glider()
