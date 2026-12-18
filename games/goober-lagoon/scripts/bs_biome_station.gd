extends RefCounted
## BIOSLOP orbital-station decor (LEVELS-B). Static helpers used by bs_m4.gd.
##   const BS = preload("res://scripts/bs_biome_station.gd")
##   BS.corridor(m, x0, x1, y, ceil_y, st, windows=true)  back wall with portholes,
##        a ceiling slab (solid, high), strip lights, floor trim. Floor is NOT made here.
##   BS.ceiling(m, x0, x1, y, st)                    solid ceiling slab (layer 1)
##   BS.door(m, x, y, h, col, text)                 a big (non-solid) bulkhead door frame
##   BS.breach(m, x0, x1, y, h, st)                 a blown-out wall: jagged edges, hazard
##   BS.earth(m, pos, r)                            the big blue marble (decor)
##   BS.veggie(m, kind, x, y, z, s)                 carrot | tomato | cabbage | pea (giant, goofy)
##   BS.vines(m, x0, x1, y_top)                     slop vines drooping from the ceiling
##   BS.debris(m, x, y, z, s, kind)  -> Mover       spinning junk: crate | wrench | duck | panel | rock
##   BS.solar(m, x, y, z, w)                        a solar panel wing (EVA decor)
##   BS.hull_bits(m, x0, x1, y)                     antennas, vents and greebles on the hull
##   BS.dressing(m, x0, x1, y, h, seed)            wall clutter behind the action: consoles with
##                                                  glowing screens, vertical pipes, goofy posters,
##                                                  slop drips, vents, a lost space-sock
##   BS.starfield(m, x0, x1, n, seed)               one MultiMesh of glowing stars far behind
##   BS.drop_floor(m, before)                       frees the backdrop's far floor plane added
##                                                  after child index `before` (space has no floor)

const Toon = preload("res://scripts/toon.gd")
const Kit = preload("res://scripts/bs_kit.gd")
const BL = preload("res://scripts/bs_biome_launch.gd")

const PANEL := Color("b8bfcc")
const PANEL_D := Color("8a93a6")
const CYAN := Color("5af0ff")
const HAZ := Color("ffcf3a")
const INK := Color("23243a")


static func ceiling(m: Node3D, x0: float, x1: float, y: float, st: Dictionary) -> void:
	Kit.block(m, x0, y, x1 - x0, 1.4, st, PANEL_D)


static func corridor(m: Node3D, x0: float, x1: float, y: float, ceil_y: float, st: Dictionary, windows: bool = true) -> void:
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	var h := ceil_y - y
	ceiling(m, x0, x1, ceil_y, st)
	# back wall built from panels with porthole gaps (stars show through)
	var x := x0
	var i := 0
	while x < x1 - 0.1:
		var pw := minf(4.0, x1 - x)
		if windows and i % 3 == 1 and pw >= 3.9:
			Toon.box(m, Vector3(pw, h * 0.32, 0.4), PANEL, Vector3(x + pw * 0.5, y + h * 0.16, -3.8), Vector3.ZERO, false)
			Toon.box(m, Vector3(pw, h * 0.3, 0.4), PANEL, Vector3(x + pw * 0.5, y + h * 0.85, -3.8), Vector3.ZERO, false)
			Toon.box(m, Vector3(0.5, h * 0.4, 0.4), PANEL_D, Vector3(x + 0.25, y + h * 0.52, -3.8), Vector3.ZERO, false)
			Toon.box(m, Vector3(0.5, h * 0.4, 0.4), PANEL_D, Vector3(x + pw - 0.25, y + h * 0.52, -3.8), Vector3.ZERO, false)
		else:
			Toon.box(m, Vector3(pw - 0.08, h, 0.4), PANEL if i % 2 == 0 else PANEL.darkened(0.06), Vector3(x + pw * 0.5, y + h * 0.5, -3.8), Vector3.ZERO, false)
			Toon.box(m, Vector3(pw * 0.6, 0.25, 0.2), PANEL_D, Vector3(x + pw * 0.5, y + h * 0.3, -3.5), Vector3.ZERO, false)
		x += pw
		i += 1
	# ART: structure on the big flat wall (recessed bays, ribs, conduit, plates, grime) and
	# thick bolted frames round the portholes. One merged mesh, behind the play plane.
	var Art = load("res://scripts/bs_art.gd")
	var gaps: Array = []
	var gx := x0
	var gi := 0
	while gx < x1 - 0.1:
		if windows and gi % 3 == 1 and minf(4.0, x1 - gx) >= 3.9:
			gaps.append(Vector2(gx, gx + 4.0))
		gx += minf(4.0, x1 - gx)
		gi += 1
	var ab = Art.panel_wall(x0, x1, y, y + h, -3.6, PANEL, int(x0 * 7.0) + 3, gaps)
	for g in gaps:
		var gv: Vector2 = g
		var fy0 := y + h * 0.32
		var fy1 := y + h * 0.7
		for fr in [[gv.x + 0.35, fy1 - 0.05, gv.y - 0.35, fy1 + 0.3], [gv.x + 0.35, fy0 - 0.3, gv.y - 0.35, fy0 + 0.05]]:
			Art.bevel_box(ab, Vector3((fr[0] + fr[2]) * 0.5, (fr[1] + fr[3]) * 0.5, -3.5), Vector3(fr[2] - fr[0], fr[3] - fr[1], 0.3), PANEL_D.lightened(0.1), PANEL_D, 0.05, 0.0)
		for bx in [gv.x + 0.7, gv.x + 2.0, gv.y - 0.7]:
			Art.bolt(ab, bx, fy1 + 0.13, -3.34, 0.06, PANEL)
			Art.bolt(ab, bx, fy0 - 0.13, -3.34, 0.06, PANEL)
	var wmi: MeshInstance3D = Art.out(m, ab, true, "WallLook")
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# glowing strip lights under the ceiling + floor trim (not baked: emissive)
	var sl := MeshInstance3D.new()
	sl.mesh = Toon.box_mesh(Vector3(w, 0.18, 0.18))
	sl.material_override = Toon.mat(CYAN, false, 1.3)
	sl.position = Vector3(cx, ceil_y - 0.3, -3.3)
	sl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(sl)
	# pipes along the wall
	Toon.cyl(m, 0.18, 0.18, w, Color("d8dce6"), Vector3(cx, y + h * 0.66, -3.4), Vector3(0, 0, 90), false, 8)
	Toon.cyl(m, 0.12, 0.12, w, Color("ff8a2a"), Vector3(cx, y + h * 0.7, -3.3), Vector3(0, 0, 90), false, 8)


static func door(m: Node3D, x: float, y: float, h: float, col: Color, text: String = "") -> void:
	for dx in [-1.6, 1.6]:
		Toon.box(m, Vector3(0.6, h, 1.2), PANEL_D, Vector3(x + dx, y + h * 0.5, -3.2), Vector3.ZERO, true)
	Toon.box(m, Vector3(3.8, 0.7, 1.2), PANEL_D, Vector3(x, y + h - 0.35, -3.2), Vector3.ZERO, true)
	# opened door leaves tucked into the frame + hazard stripes
	for i in 6:
		Toon.box(m, Vector3(0.62, 0.3, 0.06), HAZ if i % 2 == 0 else INK, Vector3(x - 1.6, y + 0.6 + i * 0.55, -2.58), Vector3(0, 0, 35), false)
		Toon.box(m, Vector3(0.62, 0.3, 0.06), HAZ if i % 2 == 0 else INK, Vector3(x + 1.6, y + 0.6 + i * 0.55, -2.58), Vector3(0, 0, -35), false)
	if text != "":
		var l := Kit.label(m, text, x, y + h + 0.6, -2.6, col)
		l.font_size = 56


static func breach(m: Node3D, x0: float, x1: float, y: float, h: float, _st: Dictionary) -> void:
	# jagged wall stubs at both ends, a torn ceiling, hazard lights
	for side in [0, 1]:
		var ex := x0 if side == 0 else x1
		var dir := 1.0 if side == 0 else -1.0
		for k in 5:
			var hh := h * (0.9 - k * 0.15)
			Toon.box(m, Vector3(0.9, hh, 0.4), PANEL.darkened(0.1 + k * 0.05), Vector3(ex + dir * (0.45 + k * 0.85), y + (h - hh) * (0.5 if k % 2 == 0 else 0.1) + hh * 0.5, -3.8), Vector3(0, 0, dir * k * 6.0), false)
		BL.blinker(m, Vector3(ex + dir * 1.2, y + h - 1.0, -3.0), Color("ff3a3a"), 0.35)
	var l := Kit.label(m, "AIRLOCK 3\n(oops)", x0 + 2.5, y + h * 0.6, -3.0, Color("ff5a5a"))
	l.font_size = 64


static func earth(m: Node3D, pos: Vector3, r: float) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.name = "Earth"
	m.add_child(n)
	var sea := Toon.ball(n, r, Color("2f7fe0"), Vector3.ZERO, Vector3.ONE, false)
	sea.mesh = Toon.sphere_mesh(r, -1.0, 40, 20)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 9:
		var a := rng.randf_range(-1.1, 1.1)
		var b := rng.randf_range(-0.9, 0.9)
		var dir := Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b)).normalized()
		var land := Toon.ball(n, r * rng.randf_range(0.18, 0.32), Color("5ec25a") if i % 3 != 0 else Color("d8c07a"), Vector3.ZERO, Vector3.ONE, false)
		land.transform = Transform3D(Basis.looking_at(dir, Vector3.UP) * Basis.from_scale(Vector3(1.0, 0.7, 0.3)), dir * r * 0.97)
	for i in 8:
		var a2 := rng.randf_range(-1.2, 1.2)
		var b2 := rng.randf_range(-1.0, 1.0)
		var dir2 := Vector3(sin(a2) * cos(b2), sin(b2), cos(a2) * cos(b2)).normalized()
		# ART (QA7 V-15): soft sky-blue wisps hugging the globe (bright white lenses read as platforms)
		var cl := Toon.ball(n, r * rng.randf_range(0.12, 0.25), Color("a9c8ea"), Vector3.ZERO, Vector3.ONE, false)
		cl.transform = Transform3D(Basis.looking_at(dir2, Vector3.UP) * Basis.from_scale(Vector3(1.7, 0.4, 0.1)), dir2 * r * 0.985)
	# soft atmosphere halo
	var halo := MeshInstance3D.new()
	halo.mesh = Toon.sphere_mesh(r * 1.06, -1.0, 32, 16)
	halo.material_override = Toon.flat(Color(0.55, 0.8, 1.0, 0.25))
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(halo)
	return n


static func veggie(m: Node3D, kind: String, x: float, y: float, z: float = -2.6, s: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x, y, z)
	n.scale = Vector3(s, s, s)
	m.add_child(n)
	match kind:
		"carrot":
			Toon.cyl(n, 0.7, 0.05, 3.2, Color("ff8a2a"), Vector3(0, 1.6, 0), Vector3(0, 0, 180), true, 12)
			for k in 3:
				Toon.box(n, Vector3(0.25, 1.4, 0.25), Color("4fae4a"), Vector3((k - 1) * 0.3, 3.8, 0), Vector3(0, 0, (k - 1) * 20.0))
		"tomato":
			Toon.ball(n, 1.3, Color("ff4a3a"), Vector3(0, 1.2, 0), Vector3(1, 0.85, 1))
			for k in 5:
				Toon.box(n, Vector3(0.9, 0.1, 0.3), Color("4fae4a"), Vector3(0, 2.25, 0), Vector3(0, k * 72.0, 0))
		"cabbage":
			Toon.ball(n, 1.4, Color("8adc6a"), Vector3(0, 1.3, 0))
			Toon.ball(n, 1.0, Color("bff09a"), Vector3(0.2, 1.6, 0.6))
		_:
			for k in 4:
				Toon.ball(n, 0.55, Color("6ad04a"), Vector3(k * 1.0 - 1.5, 0.6, 0))
			Toon.capsule(n, 0.7, 4.6, Color("4fae4a"), Vector3(0, 0.6, -0.2), Vector3(0, 0, 90))
	# goofy googly eyes so they read as "gone slop"
	var ez: float = {"carrot": 0.62, "tomato": 1.15, "cabbage": 1.35}.get(kind, 0.75)
	var ey: float = {"carrot": 2.3, "tomato": 1.5, "cabbage": 1.6}.get(kind, 1.0)
	var e1 := Toon.ball(n, 0.3, Color(1, 1, 1), Vector3(-0.38, ey, ez))
	var e2 := Toon.ball(n, 0.3, Color(1, 1, 1), Vector3(0.38, ey + 0.1, ez))
	Toon.ball(n, 0.13, INK, e1.position + Vector3(0.05, -0.05, 0.24))
	Toon.ball(n, 0.13, INK, e2.position + Vector3(-0.04, 0.03, 0.24))
	return n


static func vines(m: Node3D, x0: float, x1: float, y_top: float) -> void:
	var x := x0 + 1.0
	var i := 0
	while x < x1:
		var l := 2.0 + float((i * 5) % 4)
		Toon.cyl(m, 0.12, 0.2, l, Color("5ec23a"), Vector3(x, y_top - l * 0.5, -2.8 + float(i % 3) * 0.3), Vector3(0, 0, float((i * 13) % 20) - 10.0), false, 6)
		# ART (QA7 V-15): a drooping leaf, not a glowing green bulb (read as a goo grenade)
		Toon.ball(m, 0.32, Color("3e8a32"), Vector3(x + 0.18, y_top - l - 0.05, -2.6), Vector3(1.4, 0.35, 0.6), false)
		x += 2.6 + float((i * 3) % 3)
		i += 1


static func debris(m: Node3D, x: float, y: float, z: float, s: float, kind: String) -> Node3D:
	var mv := BL.mover(m)
	mv.position = Vector3(x, y, z)
	mv.scale = Vector3(s, s, s)
	match kind:
		"crate":
			# ART: a proper framed supply crate (was a plain orange cube)
			var Art = load("res://scripts/bs_art.gd")
			Art.place(mv, Art.crate_mesh(1.0), Vector3(0, -0.5, 0), true, "CrateLook")
		"wrench":
			Toon.box(mv, Vector3(2.0, 0.3, 0.2), Color("b8bfcc"))
			Toon.cyl(mv, 0.4, 0.4, 0.2, Color("b8bfcc"), Vector3(1.0, 0, 0), Vector3(90, 0, 0), true, 8)
		"duck":
			Toon.ball(mv, 0.6, Color("ffd23f"), Vector3.ZERO, Vector3(1.2, 0.9, 0.9))
			Toon.ball(mv, 0.38, Color("ffd23f"), Vector3(0.5, 0.6, 0))
			Toon.box(mv, Vector3(0.35, 0.12, 0.25), Color("ff8a2a"), Vector3(0.9, 0.55, 0))
		"panel":
			# ART: a torn-off hull plate: bevelled, riveted, with a hazard band and a scorch
			var Art = load("res://scripts/bs_art.gd")
			var pb = Art.begin()
			Art.bevel_box(pb, Vector3.ZERO, Vector3(2.2, 1.4, 0.15), PANEL.lightened(0.05), PANEL.darkened(0.1), 0.05, 0.2)
			Art.hazard(pb, -0.8, 0.2, 0.8, 0.42, 0.08, HAZ, INK, 0.18)
			for bx in [-0.95, -0.3, 0.3, 0.95]:
				for by in [-0.58, 0.58]:
					Art.bolt(pb, bx, by, 0.08, 0.045, PANEL_D)
			Art.rect(pb, -0.4, -0.45, 0.5, -0.1, 0.081, PANEL.darkened(0.45))
			Art.out(mv, pb, true, "PanelLook")
		_:
			Toon.ball(mv, 1.0, Color("8a867c"), Vector3.ZERO, Vector3(1.2, 0.85, 1.0))
			Toon.ball(mv, 0.4, Color("6a665c"), Vector3(0.5, 0.45, 0.6))
	mv.set("spin", Vector3(0.3, 0.5, 0.8) * (1.0 + fmod(x, 3.0) * 0.3))
	mv.set("bob", 0.4)
	return mv


static func solar(m: Node3D, x: float, y: float, z: float, w: float) -> void:
	Toon.box(m, Vector3(0.25, 0.25, absf(z) + 1.0), PANEL_D, Vector3(x, y, z * 0.5), Vector3.ZERO, false)
	var k := 0
	var xx := x - w * 0.5
	while xx < x + w * 0.5 - 0.1:
		Toon.box(m, Vector3(1.9, 3.4, 0.1), Color("2a3a8a") if k % 2 == 0 else Color("33489a"), Vector3(xx + 1.0, y, z), Vector3(0, 0, 0), false)
		xx += 2.0
		k += 1


static func _g(m: Node3D, mesh: Mesh, c: Color, pos: Vector3, rot: Vector3 = Vector3.ZERO, g: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Toon.mat(c, false, g)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.add_child(mi)
	return mi


const POSTERS := ["SLOP-FREE SINCE\nLAST TUESDAY", "ZERO-G\nNO RUNNING\n(FLOATING OK)", "HAVE YOU SEEN\nMY SOCK?", "SMILE!\nYOU'RE IN\nSPACE", "HYDRATE\n(NOT WITH SLOP)"]


static func dressing(m: Node3D, x0: float, x1: float, y: float, h: float, seed_v: int = 3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var x := x0 + rng.randf_range(3.0, 6.0)
	var i := 0
	while x < x1 - 3.0:
		match i % 5:
			0:   # console with glowing screen + blinky buttons
				Toon.box(m, Vector3(3.0, 1.6, 1.0), PANEL_D, Vector3(x, y + 0.8, -3.0), Vector3.ZERO, true)
				Toon.box(m, Vector3(3.0, 0.3, 1.3), PANEL, Vector3(x, y + 1.7, -2.9), Vector3(-15, 0, 0), true)
				_g(m, Toon.box_mesh(Vector3(2.4, 1.4, 0.1)), Color("3affb0") if rng.randf() < 0.5 else Color("5af0ff"), Vector3(x, y + 2.9, -3.45), Vector3.ZERO, 0.8)
				for b in 4:
					_g(m, Toon.box_mesh(Vector3(0.22, 0.08, 0.22)), [Color("ff5a5a"), Color("ffcf3a"), Color("5ed46a"), Color("4fa3ff")][b], Vector3(x - 0.9 + b * 0.6, y + 1.88, -2.75), Vector3(-15, 0, 0), 1.5)
			1:   # vertical pipes bundle
				for k in 3:
					Toon.cyl(m, 0.16, 0.16, h, [Color("d8dce6"), Color("ff8a2a"), Color("8a93a6")][k], Vector3(x + k * 0.4, y + h * 0.5, -3.4), Vector3.ZERO, false, 8)
				Toon.cyl(m, 0.3, 0.3, 0.3, HAZ, Vector3(x + 0.4, y + h * 0.4, -3.3), Vector3(90, 0, 0), false, 10)
			2:   # goofy poster
				Toon.box(m, Vector3(2.4, 2.8, 0.06), Color("f4f0e8"), Vector3(x, y + 4.4, -3.55), Vector3(0, 0, rng.randf_range(-4, 4)), false)
				var l := Kit.label(m, POSTERS[rng.randi() % POSTERS.size()], x, y + 4.4, -3.45, Color("2a4a8a"))
				l.font_size = 30
				l.outline_size = 0
			3:   # slop drip down the wall + puddle
				var dl := rng.randf_range(2.0, h * 0.7)
				_g(m, Toon.cyl_mesh(0.1, 0.28, dl, 6), Color("7dff4f"), Vector3(x, y + h - dl * 0.5, -3.5), Vector3.ZERO, 0.7)
				_g(m, Toon.sphere_mesh(0.32, -1.0, 8, 4), Color("9aff4f"), Vector3(x, y + h - dl, -3.45), Vector3.ZERO, 0.9)
				var pd := _g(m, Toon.cyl_mesh(0.9, 1.0, 0.05, 12), Color("7dff4f"), Vector3(x + 0.4, y + 0.03, -2.6), Vector3.ZERO, 0.5)
				pd.scale = Vector3(1.3, 1, 0.5)
			4:   # vent + a lost sock
				Toon.box(m, Vector3(1.8, 1.2, 0.1), INK, Vector3(x, y + h * 0.75, -3.55), Vector3.ZERO, false)
				for k in 4:
					Toon.box(m, Vector3(1.7, 0.08, 0.06), PANEL_D, Vector3(x, y + h * 0.75 - 0.45 + k * 0.3, -3.48), Vector3.ZERO, false)
				if rng.randf() < 0.6:
					Toon.box(m, Vector3(0.35, 0.9, 0.2), Color("ff7ad9"), Vector3(x + 1.6, y + 0.45, -2.6), Vector3(0, 0, 70), true)
		x += rng.randf_range(4.5, 8.0)
		i += 1


static func starfield(m: Node3D, x0: float, x1: float, n: int = 400, seed_v: int = 7) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Toon.sphere_mesh(0.22, -1.0, 6, 3)
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in n:
		var z := rng.randf_range(-150.0, -60.0)
		var k := -z / 27.0 + 1.0
		var p := Vector3(rng.randf_range(x0 - 30.0 * k, x1 + 30.0 * k), rng.randf_range(-20.0, 16.0 * k + 10.0), z)
		var sc := rng.randf_range(0.6, 2.2) * (k * 0.35)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(sc, sc, sc)), p))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Toon.mat(Color(1.0, 0.98, 0.9), false, 2.4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Stars"
	m.add_child(mi)


static func drop_floor(m: Node3D, before: int) -> void:
	var kids := m.get_children()
	for i in range(before, kids.size()):
		var c = kids[i]
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is PlaneMesh:
			c.queue_free()


static func hull_bits(m: Node3D, x0: float, x1: float, y: float) -> void:
	var x := x0 + 3.0
	var i := 0
	while x < x1 - 2.0:
		match i % 4:
			0:
				Kit.prop(m, "antenna", x, y, -2.6, 0.8)
			1:
				Toon.box(m, Vector3(2.4, 0.8, 1.6), PANEL_D, Vector3(x, y + 0.4, -2.4), Vector3.ZERO, false)
				Toon.box(m, Vector3(1.8, 0.1, 1.2), INK, Vector3(x, y + 0.82, -2.4), Vector3.ZERO, false)
			2:
				Toon.cyl(m, 0.9, 0.9, 0.6, PANEL, Vector3(x, y + 0.3, -2.2), Vector3.ZERO, false, 12)
			3:
				# ART: a little hazard-striped supply case (was a plain yellow cube)
				var Art = load("res://scripts/bs_art.gd")
				var hb = Art.begin()
				Art.bevel_box(hb, Vector3(x, y + 0.3, -2.0), Vector3(0.9, 0.6, 0.6), PANEL_D, PANEL_D.darkened(0.15), 0.05, 0.2)
				Art.hazard(hb, x - 0.42, y + 0.36, x + 0.42, y + 0.5, -1.69, HAZ, INK, 0.12)
				Art.bolt(hb, x - 0.32, y + 0.15, -1.69, 0.04, PANEL)
				Art.bolt(hb, x + 0.32, y + 0.15, -1.69, 0.04, PANEL)
				Art.out(m, hb, true, "CaseLook")
		x += 7.0 + float(i % 3) * 2.0
		i += 1
