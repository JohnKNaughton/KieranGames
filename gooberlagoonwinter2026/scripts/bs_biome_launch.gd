extends RefCounted
## BIOSLOP launch-base decor + gadgets (LEVELS-B). Static helpers used by bs_m3.gd
## (and the generic Mover / Lift classes are reused by bs_m4.gd).
##   const BL = preload("res://scripts/bs_biome_launch.gd")
##   BL.sea(m, x0, x1)                      the bay behind the base (flat, cheap)
##   BL.hangar(m, x0, x1, y, h, st, num)    back wall + roof beams + big hangar number
##   BL.fence(m, x0, x1, y)                 a chain-link-ish fence line behind the action
##   BL.stripes(m, x0, x1, y)               yellow/black hazard stripes on the floor front
##   BL.rocket(parent, x, y, h, col, z, radius)  a chunky cartoon rocket (decor), returns Node3D
##   BL.gantry_frame(m, x0, x1, y0, y1, z)  red girder lattice (decor)
##   BL.crane(m, x, y, h)                   a dock crane silhouette
##   BL.fuel_tank(m, x, y) -> Node3D        explosive hittable tank (non-solid), big boom
##   BL.conveyor(m, x, y, w, speed, st)     solid belt that carries feet (+x = forward)
##   BL.lift(m, x, y0, y1, w, st, period)   jump-through elevator going y0 <-> y1
##   BL.mover(parent) -> Mover              scripted Node3D: vel / spin / bob (not baked)
##   BL.blinker(m, pos, col, r)             a glowing beacon ball (not baked)
##   BL.hangar_dressing(m, x0, x1, y, h, seed)  the inside of a hangar, all behind the action:
##                                          wall stripes, slop drips, a big goofy HANGAR sign,
##                                          overhead crane rail with dangling rocket parts (swaying),
##                                          a half-built rocket on a cradle, crate stacks, carts
##   BL.container_ribs(m, x, y, w, h, col)  shipping-container ribs + doors on a Kit.block's front
##   BL.yard(m, x0, x1, y, seed)            outdoor base clutter behind the action (z -3..-8):
##                                          container stacks, fuel trucks, light towers, a parked mech
##   BL.skyline(m, x0, x1, y, seed)         colourful midground base buildings (z -17..-23):
##                                          control tower, checkered water tower, round-roof
##                                          hangars, radar dish, launch-arm cranes

const Toon = preload("res://scripts/toon.gd")
const Kit = preload("res://scripts/bs_kit.gd")

const RED := Color("c94a3a")
const WHITE := Color("eef0f4")
const ORANGE := Color("ff8a2a")
const YELLOW := Color("ffcf3a")
const INKY := Color("2a2a34")


static func sea(m: Node3D, x0: float, x1: float) -> void:
	var w := x1 - x0
	Toon.box(m, Vector3(w + 80.0, 0.4, 110.0), Color("5aa6d8"), Vector3((x0 + x1) * 0.5, -1.6, -62.0), Vector3.ZERO, false)
	# lazy white wave lines
	for i in int(w / 9.0):
		var x := x0 + 4.0 + i * 9.0
		var z := -10.0 - float((i * 7) % 9) * 6.0
		Toon.box(m, Vector3(3.0 + float(i % 3), 0.08, 0.3), Color("dff2ff"), Vector3(x, -1.36, z), Vector3.ZERO, false)


static func fence(m: Node3D, x0: float, x1: float, y: float) -> void:
	var x := x0
	while x < x1:
		Toon.cyl(m, 0.07, 0.07, 2.4, Color("8a8f98"), Vector3(x, y + 1.2, -3.2), Vector3.ZERO, false, 6)
		x += 3.0
	Toon.box(m, Vector3(x1 - x0, 0.08, 0.08), Color("8a8f98"), Vector3((x0 + x1) * 0.5, y + 2.35, -3.2), Vector3.ZERO, false)
	Toon.box(m, Vector3(x1 - x0, 0.06, 0.06), Color("8a8f98"), Vector3((x0 + x1) * 0.5, y + 1.2, -3.2), Vector3.ZERO, false)


static func stripes(m: Node3D, x0: float, x1: float, y: float) -> void:
	# ART: one clean framed hazard band on the face just under the lip (was ~1 box per 0.9 m)
	var Art = load("res://scripts/bs_art.gd")
	var ab = Art.begin()
	var z := Kit.Z_FRONT + 0.06
	Art.bevel_box(ab, Vector3((x0 + x1) * 0.5, y - 0.6, z), Vector3(x1 - x0, 0.42, 0.06), INKY, INKY, 0.02, 0.0)
	Art.hazard(ab, x0 + 0.05, y - 0.76, x1 - 0.05, y - 0.44, z + 0.035, YELLOW, INKY, 0.35)
	var mi: MeshInstance3D = Art.out(m, ab, true, "HazardBand")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func hangar(m: Node3D, x0: float, x1: float, y: float, h: float, st: Dictionary, num: String) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var wallc: Color = (st["wall"] as Color).darkened(0.25)
	Toon.box(m, Vector3(w, h, 0.5), wallc, Vector3(cx, y + h * 0.5, -5.0), Vector3.ZERO, false)
	# ribs
	var x := x0 + 2.0
	while x < x1 - 1.0:
		Toon.box(m, Vector3(0.5, h, 0.4), wallc.lightened(0.12), Vector3(x, y + h * 0.5, -4.6), Vector3.ZERO, false)
		x += 6.0
	# ART: recessed bays, plates, a conduit and grime on the big back wall (one mesh)
	var Art = load("res://scripts/bs_art.gd")
	var wmi: MeshInstance3D = Art.out(m, Art.panel_wall(x0, x1, y, y + h, -4.75, wallc, int(x0 * 5.0) + 1, [], 6.0, false), true, "WallLook")
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# roof truss (high, well above the action)
	Toon.box(m, Vector3(w, 0.6, 5.0), wallc.darkened(0.2), Vector3(cx, y + h, -2.6), Vector3.ZERO, false)
	x = x0 + 3.0
	while x < x1 - 1.0:
		Toon.box(m, Vector3(0.3, 0.3, 6.0), YELLOW.darkened(0.2), Vector3(x, y + h - 0.6, -2.0), Vector3.ZERO, false)
		x += 3.0
	var l := Kit.label(m, num, cx, y + h * 0.62, -4.6, Color("ffcf3a"))
	l.font_size = 220
	l.modulate = Color(1.0, 0.81, 0.23, 0.55)
	# hanging hazard lamps (glow, not baked)
	x = x0 + 6.0
	while x < x1 - 2.0:
		Toon.cyl(m, 0.04, 0.04, 2.0, INKY, Vector3(x, y + h - 1.6, -2.0), Vector3.ZERO, false, 4)
		var b := Toon.ball(m, 0.35, Color("ffb03a"), Vector3(x, y + h - 2.7, -2.0), Vector3(1, 0.6, 1), false)
		b.material_override = Toon.mat(Color("ffb03a"), false, 1.4)
		x += 12.0


static func rocket(parent: Node3D, x: float, y: float, h: float, col: Color = RED, z: float = 0.0, radius: float = -1.0) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x, y, z)
	n.name = "Rocket"
	parent.add_child(n)
	var r := h * 0.11 if radius <= 0.0 else radius
	Toon.cyl(n, r, r, h * 0.72, WHITE, Vector3(0, h * 0.36, 0), Vector3.ZERO, true, 18)
	Toon.cyl(n, 0.0, r, h * 0.22, col, Vector3(0, h * 0.72 + h * 0.11, 0), Vector3.ZERO, true, 18)
	for yy in [0.18, 0.45, 0.62]:
		Toon.cyl(n, r * 1.02, r * 1.02, h * 0.035, col, Vector3(0, h * yy, 0), Vector3.ZERO, false, 18)
	# porthole
	Toon.cyl(n, r * 0.3, r * 0.3, 0.5, Color("2a2a34"), Vector3(0, h * 0.54, r * 0.98), Vector3(90, 0, 0), false, 14)
	Toon.cyl(n, r * 0.24, r * 0.24, 0.5, Color("7adfff"), Vector3(0, h * 0.54, r * 1.02), Vector3(90, 0, 0), false, 14)
	for a in [0.0, 120.0, 240.0]:
		var fin := Toon.box(n, Vector3(r * 1.2, h * 0.2, 0.25), col, Vector3(0, h * 0.1, 0), Vector3(0, a + 90.0, 0))
		fin.position += Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a))) * r * 1.2
	Toon.cyl(n, r * 0.55, r * 0.8, h * 0.06, INKY, Vector3(0, -h * 0.02, 0), Vector3.ZERO, true, 12)
	return n


static func gantry_frame(m: Node3D, x0: float, x1: float, y0: float, y1: float, z: float = -2.2) -> void:
	var c := RED.lerp(Color("6e6a72"), 0.7)   # ART (QA7 V-14): steel grey, not the walkable girders' red
	for x in [x0, x1]:
		Toon.box(m, Vector3(0.6, y1 - y0, 0.6), c, Vector3(x, (y0 + y1) * 0.5, z), Vector3.ZERO, true)
	var y := y0 + 2.0
	var flip := false
	while y < y1 - 1.0:
		var w := x1 - x0
		Toon.box(m, Vector3(w, 0.3, 0.3), c.darkened(0.1), Vector3((x0 + x1) * 0.5, y, z), Vector3.ZERO, false)
		var ang := rad_to_deg(atan2(4.0, w)) * (1.0 if flip else -1.0)
		Toon.box(m, Vector3(sqrt(w * w + 16.0), 0.22, 0.22), c.darkened(0.2), Vector3((x0 + x1) * 0.5, y + 2.0, z - 0.1), Vector3(0, 0, ang), false)
		y += 4.0
		flip = not flip


static func crane(m: Node3D, x: float, y: float, h: float, z: float = -14.0) -> void:
	var c := Color("e8a23a")
	Toon.box(m, Vector3(0.8, h, 0.8), c, Vector3(x, y + h * 0.5, z), Vector3.ZERO, false)
	Toon.box(m, Vector3(h * 0.8, 0.6, 0.6), c, Vector3(x + h * 0.25, y + h, z), Vector3.ZERO, false)
	Toon.box(m, Vector3(2.0, 1.4, 1.4), INKY, Vector3(x - h * 0.12, y + h - 0.2, z), Vector3.ZERO, false)
	Toon.cyl(m, 0.04, 0.04, h * 0.4, INKY, Vector3(x + h * 0.55, y + h * 0.8, z), Vector3.ZERO, false, 4)
	Toon.box(m, Vector3(1.6, 1.2, 1.2), Color("4a8ac8"), Vector3(x + h * 0.55, y + h * 0.58, z), Vector3.ZERO, false)


static func _glow(m: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, g: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.mat(c, false, g)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(mi)
	return mi


static func hangar_dressing(m: Node3D, x0: float, x1: float, y: float, h: float, seed_v: int = 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	# wall: dark wainscot + a hazard band + a painted stripe higher up
	Toon.box(m, Vector3(w, 2.2, 0.2), Color("3a3f4c"), Vector3(cx, y + 1.1, -4.65), Vector3.ZERO, false)
	var x := x0
	var i := 0
	while x < x1:
		Toon.box(m, Vector3(0.8, 0.45, 0.08), YELLOW if i % 2 == 0 else INKY, Vector3(x + 0.4, y + 2.4, -4.55), Vector3(0, 0, 32), false)
		x += 0.8
		i += 1
	Toon.box(m, Vector3(w, 0.35, 0.08), Color("ff8a2a"), Vector3(cx, y + h * 0.52, -4.55), Vector3.ZERO, false)
	# floor: a yellow lane line along the back edge
	Toon.box(m, Vector3(w, 0.03, 0.18), YELLOW, Vector3(cx, y + 0.02, -2.6), Vector3.ZERO, false)
	# slop dripping down the wall (glowing green streaks + blobs + puddles)
	x = x0 + rng.randf_range(3.0, 7.0)
	while x < x1 - 2.0:
		var dl := rng.randf_range(3.0, h * 0.6)
		var top := y + h - 0.8
		_glow(m, Toon.cyl_mesh(0.12, 0.3, dl, 6), Color("7dff4f"), Vector3(x, top - dl * 0.5, -4.5), Vector3.ZERO, 0.7)
		_glow(m, Toon.sphere_mesh(0.35, -1.0, 8, 4), Color("9aff4f"), Vector3(x, top - dl, -4.45), Vector3.ZERO, 0.9)
		if rng.randf() < 0.5:
			var pud := _glow(m, Toon.cyl_mesh(1.0, 1.1, 0.05, 12), Color("7dff4f"), Vector3(x + 0.3, y + 0.03, -3.6), Vector3.ZERO, 0.5)
			pud.scale = Vector3(1.2, 1, 0.5)
		x += rng.randf_range(7.0, 13.0)
	# the big sign with a goofy logo: a grinning rocket
	var sx := x0 + 14.0
	var sy := y + h * 0.43   # (low enough to read under the hero panels)
	Toon.box(m, Vector3(15.0, 4.4, 0.3), INKY, Vector3(sx, sy, -4.45), Vector3.ZERO, true)
	Toon.box(m, Vector3(14.4, 3.8, 0.1), Color("f4f0e8"), Vector3(sx, sy, -4.28), Vector3.ZERO, false)
	var lg := rocket(m, sx - 5.2, sy - 1.6, 3.4, RED, -4.1, 0.55)
	lg.rotation_degrees = Vector3(0, 0, -20)
	Toon.ball(m, 0.13, INKY, Vector3(sx - 5.15, sy + 0.25, -3.5))
	Toon.ball(m, 0.13, INKY, Vector3(sx - 4.75, sy + 0.4, -3.5))
	Toon.box(m, Vector3(0.45, 0.08, 0.05), INKY, Vector3(sx - 4.95, sy - 0.05, -3.5), Vector3(0, 0, -20))
	var l := Kit.label(m, "HANGAR 7", sx + 1.2, sy + 0.55, -4.15, Color("c94a3a"))
	l.font_size = 150
	var l2 := Kit.label(m, "we go UP! (mostly)", sx + 1.2, sy - 1.05, -4.15, Color("2a4a6a"))
	l2.font_size = 64
	# overhead crane rail with trolleys and dangling rocket parts (gently swaying)
	Toon.box(m, Vector3(w, 0.6, 0.6), YELLOW.darkened(0.15), Vector3(cx, y + h - 1.6, -3.9), Vector3.ZERO, true)
	var parts := ["cone", "bell", "tank", "fin", "cone", "bell"]
	x = x0 + 30.0
	var k := 0
	while x < x1 - 8.0:
		Toon.box(m, Vector3(1.4, 0.8, 1.0), INKY, Vector3(x, y + h - 2.2, -3.9), Vector3.ZERO, false)
		var mv := mover(m)
		mv.position = Vector3(x, y + h - 2.6, -3.9)
		mv.set("bob", 0.12)
		mv.set("bob_speed", 0.9 + k * 0.2)
		var drop := rng.randf_range(4.0, 5.5)
		Toon.cyl(mv, 0.04, 0.04, drop, INKY, Vector3(0, -drop * 0.5, 0), Vector3.ZERO, false, 4)
		var py := -drop - 1.0
		match String(parts[k % parts.size()]):
			"cone":
				Toon.cyl(mv, 0.0, 1.3, 2.4, WHITE, Vector3(0, py, 0), Vector3.ZERO, true, 14)
				Toon.cyl(mv, 1.32, 1.32, 0.3, RED, Vector3(0, py - 1.1, 0), Vector3.ZERO, false, 14)
			"bell":
				Toon.cyl(mv, 0.5, 1.3, 1.8, Color("6a6e78"), Vector3(0, py, 0), Vector3.ZERO, true, 14)
				Toon.cyl(mv, 0.55, 0.55, 0.4, Color("ff8a2a"), Vector3(0, py + 1.0, 0), Vector3.ZERO, false, 10)
			"tank":
				Toon.cyl(mv, 0.9, 0.9, 2.6, WHITE, Vector3(0, py, 0), Vector3(0, 0, 90), true, 14)
				Toon.cyl(mv, 0.92, 0.92, 0.4, RED, Vector3(0, py, 0), Vector3(0, 0, 90), false, 14)
			_:
				Toon.box(mv, Vector3(2.2, 1.8, 0.2), RED, Vector3(0, py, 0), Vector3(0, 0, 25), true)
		x += rng.randf_range(16.0, 24.0)
		k += 1
	# a half-built rocket lying on its cradle against the far wall
	var rx := x0 + w * 0.62
	var rk := rocket(m, rx, y + 2.4, 14.0, Color("4a8ac8"), -4.0, 1.5)
	rk.rotation_degrees = Vector3(0, 0, -90)
	rk.position.x -= 5.0
	for dx in [-3.0, 3.0]:
		Toon.box(m, Vector3(0.6, 1.0, 2.4), INKY, Vector3(rx + dx + 2.0, y + 0.5, -4.0), Vector3.ZERO, false)
	var wip := Kit.label(m, "UNDER CONSTRUCTION\n(do not lick)", rx + 2.0, y + 7.6, -3.9, Color("ffcf3a"))
	wip.font_size = 48
	# crate stacks + tool carts along the back (z ~ -3), never on the play plane
	x = x0 + rng.randf_range(5.0, 9.0)
	while x < x1 - 3.0:
		if absf(x - rx) > 9.0:
			var n := 1 + rng.randi() % 3
			for j in n:
				for q in n - j:
					Toon.box(m, Vector3(1.2, 1.2, 1.2), Color("c98a4a") if (j + q) % 2 == 0 else Color("b07a40"), Vector3(x + q * 1.25 + j * 0.6, y + 0.6 + j * 1.2, -3.2), Vector3(0, rng.randf_range(-8, 8), 0), true)
			if rng.randf() < 0.4:
				Toon.box(m, Vector3(1.6, 0.9, 0.9), RED, Vector3(x + 4.5, y + 0.75, -2.9), Vector3.ZERO, true)
				Toon.cyl(m, 0.2, 0.2, 0.1, INKY, Vector3(x + 3.9, y + 0.2, -2.5), Vector3(90, 0, 0), false, 8)
				Toon.cyl(m, 0.2, 0.2, 0.1, INKY, Vector3(x + 5.1, y + 0.2, -2.5), Vector3(90, 0, 0), false, 8)
		x += rng.randf_range(9.0, 15.0)


static func container_ribs(m: Node3D, x: float, y: float, w: float, h: float, col: Color) -> void:
	var zf := 1.32
	var rx := x + 0.3
	while rx < x + w - 0.2:
		Toon.box(m, Vector3(0.12, h - 0.2, 0.08), col.darkened(0.25), Vector3(rx, y + h * 0.5, zf), Vector3.ZERO, false)
		rx += 0.45
	Toon.box(m, Vector3(w, 0.14, 0.1), col.darkened(0.35), Vector3(x + w * 0.5, y + h - 0.07, zf + 0.02), Vector3.ZERO, false)
	Toon.box(m, Vector3(0.08, h * 0.7, 0.1), INKY, Vector3(x + w - 0.6, y + h * 0.45, zf + 0.04), Vector3.ZERO, false)


static func yard(m: Node3D, x0: float, x1: float, y: float, seed_v: int = 5) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var cols := [Color("4a8ac8"), Color("c94a3a"), Color("5ed46a"), Color("ff8a2a"), Color("b98aff"), Color("ffcf3a")]
	var x := x0 + rng.randf_range(2.0, 6.0)
	var i := 0
	while x < x1 - 4.0:
		var z := -4.0 - rng.randf_range(0.0, 3.5)
		match i % 4:
			0:   # container stack
				var n := 1 + rng.randi() % 3
				for j in n:
					var c: Color = cols[rng.randi() % cols.size()]
					var cx := x + j * rng.randf_range(-0.8, 0.8)
					Toon.box(m, Vector3(6.0, 2.4, 2.4), c, Vector3(cx, y + 1.2 + j * 2.4, z), Vector3.ZERO, true)
					for r in 6:
						Toon.box(m, Vector3(0.1, 2.2, 0.06), c.darkened(0.25), Vector3(cx - 2.6 + r * 1.05, y + 1.2 + j * 2.4, z + 1.22), Vector3.ZERO, false)
			1:   # fuel truck
				Toon.box(m, Vector3(2.2, 2.0, 2.0), RED, Vector3(x - 2.8, y + 1.3, z), Vector3.ZERO, true)
				Toon.box(m, Vector3(1.2, 0.8, 1.9), Color("7adfff"), Vector3(x - 2.6, y + 1.8, z + 0.1), Vector3.ZERO, false)
				Toon.cyl(m, 1.0, 1.0, 5.0, WHITE, Vector3(x + 0.8, y + 1.5, z), Vector3(0, 0, 90), true, 14)
				Toon.cyl(m, 1.02, 1.02, 0.5, ORANGE, Vector3(x + 0.8, y + 1.5, z), Vector3(0, 0, 90), false, 14)
				for wx in [-2.8, -0.6, 2.2]:
					Toon.cyl(m, 0.45, 0.45, 0.4, INKY, Vector3(x + wx, y + 0.45, z + 1.0), Vector3(90, 0, 0), false, 10)
			2:   # light tower
				Toon.cyl(m, 0.15, 0.25, 11.0, Color("8a8f98"), Vector3(x, y + 5.5, z - 1.0), Vector3.ZERO, false, 6)
				Toon.box(m, Vector3(2.6, 1.0, 0.4), INKY, Vector3(x, y + 11.2, z - 1.0), Vector3.ZERO, false)
				for lx in [-0.8, 0.0, 0.8]:
					_glow(m, Toon.box_mesh(Vector3(0.6, 0.6, 0.1)), Color("fff2b0"), Vector3(x + lx, y + 11.2, z - 0.75), Vector3.ZERO, 1.6)
			3:   # a parked (sleeping) big mech, goofy face, in the back
				var mc := Color("ffcf3a")
				Toon.box(m, Vector3(3.2, 2.6, 2.4), mc, Vector3(x, y + 5.0, z - 2.0), Vector3.ZERO, true)
				for lx in [-1.0, 1.0]:
					Toon.box(m, Vector3(0.7, 3.8, 0.7), INKY, Vector3(x + lx, y + 1.9, z - 2.0), Vector3(0, 0, lx * 8.0), true)
					Toon.box(m, Vector3(1.4, 0.5, 1.6), mc.darkened(0.2), Vector3(x + lx * 1.2, y + 0.25, z - 2.0), Vector3.ZERO, true)
				Toon.box(m, Vector3(1.6, 0.18, 0.1), INKY, Vector3(x, y + 5.4, z - 0.75), Vector3.ZERO, false)
				var zz := Kit.label(m, "z z z", x + 1.8, y + 7.2, z - 1.0, Color("eef0f4"))
				zz.font_size = 48
		x += rng.randf_range(11.0, 18.0)
		i += 1


static func skyline(m: Node3D, x0: float, x1: float, y: float = 0.0, seed_v: int = 3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var x := x0 + rng.randf_range(4.0, 10.0)
	var i := 0
	var roofs := [Color("4a8ac8"), Color("c94a3a"), Color("5ed46a"), Color("ff8a2a"), Color("b98aff")]
	while x < x1:
		var z := -17.0 - rng.randf_range(0.0, 6.0)
		match i % 5:
			0:   # control tower
				Toon.cyl(m, 1.0, 1.4, 14.0, Color("e8e4da"), Vector3(x, y + 7.0, z), Vector3.ZERO, false, 10)
				Toon.cyl(m, 2.6, 2.0, 2.4, Color("2a4a6a"), Vector3(x, y + 15.2, z), Vector3.ZERO, false, 10)
				Toon.cyl(m, 2.9, 2.9, 0.4, Color("c94a3a"), Vector3(x, y + 16.6, z), Vector3.ZERO, false, 10)
				blinker(m, Vector3(x, y + 17.4, z), Color("ff4a4a"), 0.35)
			1:   # checkered water tower
				for k in 4:
					Toon.box(m, Vector3(0.3, 9.0, 0.3), Color("8a8f98"), Vector3(x + (1.6 if k % 2 == 0 else -1.6), y + 4.5, z + (1.6 if k < 2 else -1.6)), Vector3.ZERO, false)
				for k in 4:
					Toon.cyl(m, 2.6, 2.6, 1.0, Color("c94a3a") if k % 2 == 0 else Color("f4f0e8"), Vector3(x, y + 9.5 + k * 1.0, z), Vector3.ZERO, false, 12)
				Toon.ball(m, 2.6, Color("c94a3a"), Vector3(x, y + 13.0, z), Vector3(1, 0.35, 1), false)
			2:   # round-roof hangar
				var col: Color = roofs[rng.randi() % roofs.size()]
				Toon.box(m, Vector3(12.0, 5.0, 6.0), Color("d8d4ca"), Vector3(x, y + 2.5, z), Vector3.ZERO, false)
				var roof := Toon.cyl(m, 6.0, 6.0, 6.0, col, Vector3(x, y + 5.0, z), Vector3(90, 0, 0), false, 16)
				roof.scale = Vector3(1, 1, 0.45)
				Toon.box(m, Vector3(7.0, 4.2, 0.2), Color("4a4e58"), Vector3(x, y + 2.1, z + 3.05), Vector3.ZERO, false)
			3:   # radar dish
				Toon.cyl(m, 0.4, 0.6, 6.0, Color("8a8f98"), Vector3(x, y + 3.0, z), Vector3.ZERO, false, 8)
				Toon.cyl(m, 3.2, 0.4, 1.2, Color("f4f0e8"), Vector3(x, y + 7.0, z), Vector3(35, 20, 0), false, 14)
				blinker(m, Vector3(x, y + 8.4, z + 0.8), Color("ffcf3a"), 0.25)
			4:   # stubby launch tower with a swing arm
				Toon.box(m, Vector3(2.4, 18.0, 2.4), Color("c94a3a"), Vector3(x, y + 9.0, z), Vector3.ZERO, false)
				Toon.box(m, Vector3(7.0, 0.8, 0.8), Color("ffcf3a"), Vector3(x + 4.0, y + 15.0, z), Vector3.ZERO, false)
				Toon.box(m, Vector3(5.0, 0.6, 0.6), Color("ffcf3a"), Vector3(x + 3.0, y + 10.0, z), Vector3.ZERO, false)
		x += rng.randf_range(16.0, 26.0)
		i += 1


static func blinker(m: Node3D, pos: Vector3, col: Color = Color("ff4a4a"), r: float = 0.25) -> MeshInstance3D:
	var b := Toon.ball(m, r, col, pos, Vector3.ONE, false)
	b.material_override = Toon.mat(col, false, 2.2)
	return b


# ------------------------------------------------------------------ gadgets

static func fuel_tank(m: Node3D, x: float, y: float) -> Node3D:
	var t := FuelTank.new()
	t.position = Vector3(x, y, 0)
	m.add_child(t)
	return t


static func conveyor(m: Node3D, x: float, y: float, w: float, speed: float, st: Dictionary) -> Node3D:
	var c := Conveyor.new()
	c.w = w
	c.speed = speed
	c.position = Vector3(x, y, 0)
	m.add_child(c)
	Kit.block(m, x, y - 1.0, w, 1.0, st, Color("4a4e58"))
	# rollers on the front face (static, baked)
	var rx := x + 0.5
	while rx < x + w - 0.3:
		Toon.cyl(m, 0.42, 0.42, 0.2, Color("8a8f98"), Vector3(rx, y - 0.5, 1.35), Vector3(90, 0, 0), false, 10)
		rx += 1.2
	return c


static func lift(m: Node3D, x: float, y0: float, y1: float, w: float, st: Dictionary, period: float = 5.0) -> Node3D:
	var p := Kit.platform(m, x, y0, w, st)
	var lf := Lift.new()
	lf.target = p
	lf.y0 = y0
	lf.y1 = y1
	lf.period = period
	m.add_child(lf)
	# guide rails behind it (decor)
	Toon.box(m, Vector3(0.25, y1 - y0 + 2.0, 0.25), YELLOW.darkened(0.25), Vector3(x + 0.2, (y0 + y1) * 0.5, -1.3), Vector3.ZERO, false)
	Toon.box(m, Vector3(0.25, y1 - y0 + 2.0, 0.25), YELLOW.darkened(0.25), Vector3(x + w - 0.2, (y0 + y1) * 0.5, -1.3), Vector3.ZERO, false)
	return p


static func mover(parent: Node3D) -> Node3D:
	var mv := Mover.new()
	parent.add_child(mv)
	return mv


class Mover extends Node3D:
	## scripted, so Kit.finish / GM.bake leave it (and its children) alone
	var vel := Vector3.ZERO
	var spin := Vector3.ZERO
	var bob := 0.0
	var bob_speed := 1.5
	var _t := 0.0
	var _base := Vector3.ZERO
	var _based := false

	func _process(delta: float) -> void:
		if not _based:
			_base = position
			_based = true
		_t += delta
		if vel != Vector3.ZERO:
			_base += vel * delta
		position = _base + Vector3(0, sin(_t * bob_speed) * bob, 0)
		if spin != Vector3.ZERO:
			rotation += spin * delta

	func shift(d: Vector3) -> void:
		if not _based:
			_base = position
			_based = true
		_base += d


class Lift extends Node:
	var target: Node3D
	var y0 := 0.0
	var y1 := 4.0
	var period := 5.0
	var _t := 0.0

	func _physics_process(delta: float) -> void:
		if target == null or not is_instance_valid(target):
			return
		_t += delta
		# ease in/out with short rests at each end
		var k := 0.5 - 0.5 * cos(_t * TAU / period)
		k = clampf((k - 0.1) / 0.8, 0.0, 1.0)
		target.position.y = lerpf(y0, y1, k)


class Conveyor extends Node3D:
	const TN = preload("res://scripts/toon.gd")
	var w := 6.0
	var speed := 2.0
	var _belt: Array = []
	var _t := 0.0

	func _ready() -> void:
		var n := int(w / 0.9)
		for i in n:
			var b := TN.box(self, Vector3(0.45, 0.06, 2.4), Color("ffcf3a") if i % 2 == 0 else Color("2a2a34"), Vector3(0.3 + i * 0.9, 0.02, 0), Vector3.ZERO, false)
			_belt.append(b)
		var l := Label3D.new()
		l.text = ">>>" if speed > 0.0 else "<<<"
		l.font_size = 64
		l.pixel_size = 0.01
		l.modulate = Color(1, 0.85, 0.3, 0.8)
		l.outline_size = 12
		l.position = Vector3(w * 0.5, -0.5, 1.5)
		add_child(l)

	func _physics_process(delta: float) -> void:
		_t += delta
		var off := fposmod(_t * speed, 0.9)
		for i in _belt.size():
			(_belt[i] as Node3D).position.x = fposmod(0.3 + i * 0.9 + off, w - 0.2) + 0.1
		var mn := get_tree().get_first_node_in_group("bs_main")
		if mn == null:
			return
		var g := global_position
		for p in mn.players:
			var pl := p as CharacterBody3D
			if pl == null or pl.get("in_vehicle") != null or not bool(pl.get("alive")):
				continue
			var pp := pl.global_position
			if pp.x >= g.x and pp.x <= g.x + w and absf(pp.y - g.y) < 0.25 and pl.is_on_floor():
				pl.global_position.x += speed * delta


class FuelTank extends Node3D:
	const TN = preload("res://scripts/toon.gd")
	var hp := 5.0
	var team := -1
	var alive := true
	var vis: Node3D
	var _flash := 0.0

	func _ready() -> void:
		add_to_group("bs_hittable")
		vis = Node3D.new()
		add_child(vis)
		TN.cyl(vis, 0.95, 0.95, 2.6, Color("eef0f4"), Vector3(0, 1.3, 0), Vector3.ZERO, true, 16)
		TN.ball(vis, 0.95, Color("eef0f4"), Vector3(0, 2.6, 0), Vector3(1, 0.45, 1))
		TN.cyl(vis, 0.97, 0.97, 0.5, Color("ff8a2a"), Vector3(0, 1.6, 0), Vector3.ZERO, false, 16)
		TN.ball(vis, 0.35, Color("7dff4f"), Vector3(0.0, 3.0, 0), Vector3(1.4, 0.6, 1.4))
		var l := Label3D.new()
		l.text = "FUEL\n(SLOPPY)"
		l.font_size = 40
		l.pixel_size = 0.01
		l.outline_size = 10
		l.modulate = Color("2a2a34")
		l.outline_modulate = Color("ffffff")
		l.position = Vector3(0, 0.9, 0.98)
		vis.add_child(l)

	func bs_box() -> Rect2:
		var p := global_position
		return Rect2(p.x - 1.0, p.y, 2.0, 3.1)

	func bs_hit(dmg: float, _at: Vector3, _kind: String, from: Node) -> void:
		if not alive:
			return
		hp -= dmg
		_flash = 0.1
		vis.position.x = 0.1 * (1.0 if randf() < 0.5 else -1.0)
		if hp <= 0.0:
			alive = false
			var mn := get_tree().get_first_node_in_group("bs_main")
			var c := global_position + Vector3(0, 1.5, 0)
			if mn != null:
				mn.explode(c, 5.0, 10.0, 0, "l")
				if mn.fx != null:
					mn.fx.goo(c, 18)
					mn.fx.text(c + Vector3(0, 2, 0), "KA-FWOOM!", Color("ffcf3a"), 1.4)
				if from != null and from.get("slot") != null:
					mn.add_score(int(from.get("slot")), 200, c)
			queue_free()

	func _physics_process(delta: float) -> void:
		if _flash > 0.0:
			_flash -= delta
			if _flash <= 0.0:
				vis.position.x = 0.0


# ------------------------------------------------------------------ playground dressing (decor only)

## A yellow crane jib that the swing-bar hooks hang from: a lattice beam x0..x1 at height y
## (just behind the play plane) on a mast at post_x down to ground_y.
static func crane_arm(m: Node3D, x0: float, x1: float, y: float, post_x: float, ground_y: float) -> void:
	var c := Color("e8a23a")
	var w := x1 - x0
	Toon.box(m, Vector3(w, 0.5, 0.5), c, Vector3((x0 + x1) * 0.5, y + 0.25, -0.9), Vector3.ZERO, false)
	Toon.box(m, Vector3(w, 0.25, 0.25), c.darkened(0.2), Vector3((x0 + x1) * 0.5, y + 1.3, -0.9), Vector3.ZERO, false)
	var x := x0 + 0.6
	var k := 0
	while x < x1 - 0.4:
		Toon.box(m, Vector3(0.18, 1.4, 0.18), c.darkened(0.15), Vector3(x, y + 0.8, -0.9), Vector3(0, 0, 0.6 if k % 2 == 0 else -0.6), false)
		x += 1.2
		k += 1
	Toon.box(m, Vector3(0.7, y - ground_y + 1.4, 0.7), c, Vector3(post_x, (y + ground_y) * 0.5 + 0.7, -1.4), Vector3.ZERO, false)
	Toon.box(m, Vector3(2.0, 1.4, 1.2), INKY, Vector3(post_x, y + 1.0, -1.4), Vector3.ZERO, false)
	stripes_v(m, post_x, ground_y, 2.4, -1.0)


## Short vertical hazard stripes (a post base).
static func stripes_v(m: Node3D, x: float, y: float, h: float, z: float) -> void:
	var n := int(h / 0.4)
	for i in n:
		Toon.box(m, Vector3(0.8, 0.2, 0.1), YELLOW if i % 2 == 0 else INKY, Vector3(x, y + 0.1 + i * 0.4, z), Vector3.ZERO, false)


## A fuel-line pylon for a zip line: an orange-and-white mast with a pipe running up it.
static func fuel_pylon(m: Node3D, x: float, y0: float, y1: float) -> void:
	Toon.box(m, Vector3(1.0, y1 - y0, 1.0), WHITE, Vector3(x, (y0 + y1) * 0.5, -1.6), Vector3.ZERO, false)
	var y := y0 + 1.0
	while y < y1:
		Toon.box(m, Vector3(1.06, 0.5, 1.06), ORANGE, Vector3(x, y, -1.6), Vector3.ZERO, false)
		y += 2.0
	Toon.cyl(m, 0.25, 0.25, y1 - y0, Color("c9cdd4"), Vector3(x + 0.8, (y0 + y1) * 0.5, -1.9), Vector3.ZERO, false, 8)
	# (low on the mast, on a dark plate: up top it sat under the hero panels / bark box, and
	# halfway up the zip's platform crate covered it)
	var l := Kit.label(m, "FUEL LINE\n(zip responsibly)", x - 2.4, y0 + 1.9, -0.9, YELLOW)   # (left of the mast: a chain hangs just right of it)
	Toon.box(m, Vector3(5.2, 1.3, 0.1), INKY, Vector3(x - 2.4, y0 + 1.9, -1.05), Vector3.ZERO, false)
	l.font_size = 40


## A rocket exhaust vent: a glowing grate on the floor (the updraft toy does the lifting).
static func exhaust_vent(m: Node3D, x: float, y: float, w: float) -> void:
	_glow(m, Toon.box_mesh(Vector3(w, 0.12, 1.6)), Color("ff8a2a"), Vector3(x + w * 0.5, y + 0.06, 0.0), Vector3.ZERO, 1.6)
	var l := Kit.label(m, "EXHAUST VENT\nwheee!", x + w * 0.5, y + 2.6, -1.2, Color("ff8a2a"))
	l.font_size = 40


## Rickety scaffold legs under a crumbling platform (decor).
static func scaffold_legs(m: Node3D, x: float, w: float, y_top: float, ground_y: float) -> void:
	for lx in [x + 0.3, x + w - 0.3]:
		Toon.box(m, Vector3(0.14, y_top - ground_y, 0.14), Color("b0a48a"), Vector3(lx, (y_top + ground_y) * 0.5, -0.5), Vector3.ZERO, false)
	Toon.box(m, Vector3(w, 0.12, 0.12), Color("b0a48a"), Vector3(x + w * 0.5, (y_top + ground_y) * 0.5, -0.5), Vector3(0, 0, 0.35), false)
