extends RefCounted
## ===================================================================== BIOSLOP PLAYGROUND (API)
## Platforming toys for LEVELS. All static; every call adds a node under `m` (the mission,
## or any Node3D under it) and returns it.   const Play = preload("res://scripts/bs_play.gd")
## Coordinates are WORLD metres on the gameplay plane (z = 0). `st` is a Kit.style() dict:
## gizmos skin themselves with st.plat / plat_top / accent / rock / wall, plus optional
## extra keys st.goo (bounce goo colour) and st.mush (mushroom cap colour).
## Gizmos are scripted nodes: Kit.finish() leaves them alone (call it as usual).
##
## PLATFORMS (jump-through, group "bs_platform"; (x, y) = top-left corner of the top)
##   Play.mover_platform(m, x, y, w, st, path: Array[Vector2], period=4, phase=0, loop=false)
##       path = offsets from (x, y) it visits in order (start is implied); ping-pong unless
##       loop. Eases at each stop. Heroes ride it (CORE move_delta hook).
##   Play.slider(m, x, y, w, st, dx, period=4, phase=0)    side to side by dx
##   Play.riser(m, x, y, w, st, dy, period=4, phase=0)     up and down by dy (elevator)
##   Play.tipper(m, x, y, w, st)       seesaw: tilts toward riders, dumps them past ~34 deg
##   Play.crumbler(m, x, y, w, st, crumble=1.0, respawn=3.5)  shakes+cracks, falls, pops back
##   Play.conveyor(m, x, y, w, st, speed=3.0)   belt: + pushes right, - left
##
## BOUNCERS (land on them = launch; press/hold ✕ on contact = SUPER bounce x1.5 height;
## hold DOWN on contact = no bounce). `height` = metres a plain bounce lifts your feet.
##   Play.spring(m, x, y, height=7.0, st={}, angle_deg=0.0)   pad on the floor at (x, y)
##   Play.bounce_goo(m, x0, x1, y, st, height=3.5)            goo strip, top at y
##       (also a forgiving pit net: put it at a pit's bottom with height ~= pit depth + 2)
##   Play.mushroom(m, x, y, st, height=5.5, cap_w=2.6, stem=1.8)   cap top = y + stem
##
## HANG TOYS (CORE grab hook; you can shoot while hanging; 4 heroes may share one)
##   Play.swing_bar(m, x, y, rope_len=3.5, st={}, ground_y=-1e9)
##       anchor at (x, y), bar rope_len below it. rope_len 0 = a fixed bar on posts down to
##       ground_y. Jump into it, ←/→ pump, ✕ = fling off (momentum + hop).
##   Play.zipline(m, from: Vector2, to: Vector2, st={}, pole_to=-1e9)
##       ride from the higher end to the lower; let go at the end or with ✕. Posts at both
##       ends reach down to pole_to (default 5 m under each end).
##   Play.chain(m, x, y_top, y_bottom, st={}, look="chain")    look: chain | rope | vine
##       climb ↑/↓; push ↑ at the top to hop onto a ledge whose top is ~y_top.
##
## AIR
##   Play.wind(m, rect: Rect2, force: Vector2, st={}, gust=0.0)
##       x = sideways drift m/s, y = lift m/s^2 (> 36 beats gravity). gust > 0 pulses it.
##   Play.updraft(m, x, y, w, h, st={}, lift=60.0)   a floor fan column you ride up
##
## ROUTES (built from Kit + the toys above; return Arrays of the nodes they made)
##   Play.stairs(m, x, y, n, dx, dy, w, st)   n jump-throughs stepping by (dx, dy)
##   Play.split_route(m, x0, x1, ground_y, high_y, st, kind="plats")
##       a high route over a ground (low) route between x0 and x1: a spring up at x0, then
##       "plats" (static), "movers", "crumblers" or "swings", and stairs back down at x1.
##   Play.tower(m, x, y0, y1, st, side=1)   a solid climbable tower: chain on one face,
##       ledges every 3.2 m on alternating sides, a cap platform on top (top = y1).
##   Play.shaft(m, x, y0, y1, w, st)   vertical shaft x..x+w between two walls (walk in
##       through a doorway at the bottom-left; the right wall's top is y1, so put the exit
##       floor at y1 right of x+w+1): zig-zag ledges every 2.8 m + a rope up the middle.
##   Play.secret(m, x, y, st, item="gem")   a small glinting ledge + crate for a
##       challenge jump (put it somewhere hard to reach).
## Wall-jump: not in CORE yet (requested in BIOSLOP.md Status).
## ======================================================================================

const Kit = preload("res://scripts/bs_kit.gd")
const PlatScr = preload("res://scripts/bs_play_plat.gd")
const BounceScr = preload("res://scripts/bs_play_bounce.gd")
const SwingScr = preload("res://scripts/bs_play_swing.gd")
const ZipScr = preload("res://scripts/bs_play_zip.gd")
const ChainScr = preload("res://scripts/bs_play_chain.gd")
const WindScr = preload("res://scripts/bs_play_wind.gd")


static func _plat(m: Node3D, kind: String, x: float, y: float, w: float, st: Dictionary) -> Node3D:
	var p = PlatScr.new()
	p.kind = kind
	p.w = w
	p.st = st
	p.position = Vector3(x, y, 0)
	p.name = "Play_" + kind
	Kit.fade_tag(p)   # CORE: the camera fades it while it hides a hero
	return p


# ------------------------------------------------------------------ platforms

static func mover_platform(m: Node3D, x: float, y: float, w: float, st: Dictionary, path: Array, period: float = 4.0, phase: float = 0.0, loop: bool = false) -> Node3D:
	var p := _plat(m, "mover", x, y, w, st)
	var pts: Array = [Vector2.ZERO]
	for o in path:
		if o is Vector2:
			pts.append(o)
		elif o is Vector3:
			pts.append(Vector2((o as Vector3).x, (o as Vector3).y))
	p.path = pts
	p.period = period
	p.phase = phase
	p.loop = loop
	m.add_child(p)
	return p


static func slider(m: Node3D, x: float, y: float, w: float, st: Dictionary, dx: float, period: float = 4.0, phase: float = 0.0) -> Node3D:
	return mover_platform(m, x, y, w, st, [Vector2(dx, 0)], period, phase)


static func riser(m: Node3D, x: float, y: float, w: float, st: Dictionary, dy: float, period: float = 4.0, phase: float = 0.0) -> Node3D:
	return mover_platform(m, x, y, w, st, [Vector2(0, dy)], period, phase)


static func tipper(m: Node3D, x: float, y: float, w: float, st: Dictionary) -> Node3D:
	var p := _plat(m, "tipper", x, y, w, st)
	m.add_child(p)
	return p


static func crumbler(m: Node3D, x: float, y: float, w: float, st: Dictionary, crumble: float = 1.0, respawn: float = 3.5) -> Node3D:
	var p := _plat(m, "crumbler", x, y, w, st)
	p.crumble = crumble
	p.respawn = respawn
	m.add_child(p)
	return p


static func conveyor(m: Node3D, x: float, y: float, w: float, st: Dictionary, speed: float = 3.0) -> Node3D:
	var p := _plat(m, "conveyor", x, y, w, st)
	p.speed = speed
	m.add_child(p)
	return p


# ------------------------------------------------------------------ bouncers

static func spring(m: Node3D, x: float, y: float, height: float = 7.0, st: Dictionary = {}, angle_deg: float = 0.0) -> Node3D:
	var b = BounceScr.new()
	b.kind = "spring"
	b.st = st
	b.height = height
	b.angle = angle_deg
	b.w = 1.4
	b.top = 0.8
	b.position = Vector3(x, y, 0)
	b.name = "Play_spring"
	m.add_child(b)
	return b


static func bounce_goo(m: Node3D, x0: float, x1: float, y: float, st: Dictionary, height: float = 3.5) -> Node3D:
	var b = BounceScr.new()
	b.kind = "goo"
	b.st = st
	b.height = height
	b.w = absf(x1 - x0)
	b.position = Vector3((x0 + x1) * 0.5, y, 0)
	b.name = "Play_goo"
	m.add_child(b)
	return b


static func mushroom(m: Node3D, x: float, y: float, st: Dictionary, height: float = 5.5, cap_w: float = 2.6, stem: float = 1.8) -> Node3D:
	var b = BounceScr.new()
	b.kind = "mushroom"
	b.st = st
	b.height = height
	b.w = cap_w
	b.top = stem
	b.position = Vector3(x, y, 0)
	b.name = "Play_mushroom"
	Kit.fade_tag(b)   # CORE: the camera fades it while it hides a hero
	m.add_child(b)
	return b


# ------------------------------------------------------------------ hang toys

static func swing_bar(m: Node3D, x: float, y: float, rope_len: float = 3.5, st: Dictionary = {}, ground_y: float = -1.0e9) -> Node3D:
	var s = SwingScr.new()
	s.rope_len = maxf(0.0, rope_len)
	s.ground_y = ground_y
	s.st = st
	s.position = Vector3(x, y, 0)
	s.name = "Play_swing"
	m.add_child(s)
	return s


static func zipline(m: Node3D, from: Vector2, to: Vector2, st: Dictionary = {}, pole_to: float = -1.0e9) -> Node3D:
	var z = ZipScr.new()
	z.a = from
	z.b = to
	z.pole_to = pole_to
	z.st = st
	z.name = "Play_zip"
	m.add_child(z)
	return z


static func chain(m: Node3D, x: float, y_top: float, y_bottom: float, st: Dictionary = {}, look: String = "chain") -> Node3D:
	var c = ChainScr.new()
	c.y_top = maxf(y_top, y_bottom)
	c.y_bottom = minf(y_top, y_bottom)
	c.look = look
	c.st = st
	c.position = Vector3(x, c.y_top, 0)
	c.name = "Play_chain"
	m.add_child(c)
	return c


# ------------------------------------------------------------------ air

static func wind(m: Node3D, rect: Rect2, force: Vector2, st: Dictionary = {}, gust: float = 0.0) -> Node3D:
	var w = WindScr.new()
	w.rect = rect.abs()
	w.force = force
	w.gust = gust
	w.st = st
	w.name = "Play_wind"
	m.add_child(w)
	return w


static func updraft(m: Node3D, x: float, y: float, w: float, h: float, st: Dictionary = {}, lift: float = 60.0) -> Node3D:
	return wind(m, Rect2(x, y, w, h), Vector2(0, lift), st)


# ------------------------------------------------------------------ routes

static func stairs(m: Node3D, x: float, y: float, n: int, dx: float, dy: float, w: float, st: Dictionary) -> Array:
	var out: Array = []
	for i in n:
		out.append(Kit.platform(m, x + dx * i, y + dy * i, w, st))
	return out


static func split_route(m: Node3D, x0: float, x1: float, ground_y: float, high_y: float, st: Dictionary, kind: String = "plats") -> Array:
	var out: Array = []
	var rise := high_y - ground_y
	out.append(spring(m, x0, ground_y, rise + 1.5, st))
	var x := x0 + 1.2
	var i := 0
	while x < x1 - 6.0:
		match kind:
			"movers":
				out.append(slider(m, x, high_y, 3.0, st, 2.5, 3.2, float(i) * 0.37))
				x += 7.0
			"crumblers":
				out.append(crumbler(m, x, high_y, 2.6, st))
				x += 4.4
			"swings":
				out.append(Kit.platform(m, x, high_y, 2.5, st))
				out.append(swing_bar(m, x + 6.0, high_y + 5.0, 3.2, st))
				x += 11.0
			_:
				out.append(Kit.platform(m, x, high_y, 4.0, st))
				x += 6.0
		i += 1
	out.append(Kit.platform(m, x, high_y, 3.0, st))
	var steps := int(ceil(rise / 2.4))
	for k in range(1, steps):
		out.append(Kit.platform(m, x + 3.5 * k, high_y - 2.4 * k, 2.8, st))
	return out


static func tower(m: Node3D, x: float, y0: float, y1: float, st: Dictionary, side: int = 1) -> Array:
	var out: Array = []
	var w := 2.4
	out.append(Kit.block(m, x, y0, w, y1 - y0 - 0.5, st, st.get("wall", Color(0.6, 0.55, 0.5))))
	var cx := x - 0.55 if side < 0 else x + w + 0.55
	out.append(chain(m, cx, y1 - 0.2, y0 + 0.6, st))
	var y := y0 + 3.2
	var k := 0
	while y < y1 - 1.5:
		var left := k % 2 == 0
		out.append(Kit.platform(m, (x - 2.4) if left else (x + w), y, 2.4, st))
		y += 3.2
		k += 1
	out.append(Kit.platform(m, x - 1.0, y1, w + 2.0, st))
	return out


static func shaft(m: Node3D, x: float, y0: float, y1: float, w: float, st: Dictionary) -> Array:
	var out: Array = []
	var h := y1 - y0
	out.append(Kit.wall(m, x - 1.0, y0 + 3.4, 1.0, h - 3.4, st))   # a doorway at the bottom-left
	out.append(Kit.wall(m, x + w, y0, 1.0, h, st))
	var y := y0 + 2.8
	var k := 0
	var lw := minf(2.6, w * 0.4)
	while y < y1 - 1.0:
		out.append(Kit.platform(m, x if k % 2 == 0 else x + w - lw, y, lw, st))
		y += 2.8
		k += 1
	out.append(chain(m, x + w * 0.5, y1 - 0.3, y0 + 0.6, st, "rope"))
	return out


static func secret(m: Node3D, x: float, y: float, st: Dictionary, item: String = "gem") -> Array:
	var out: Array = []
	var p := Kit.platform(m, x - 1.2, y, 2.4, st)
	out.append(p)
	out.append(Kit.crate(m, x, y, item))
	var g := MeshInstance3D.new()
	g.mesh = BoxMesh.new()
	(g.mesh as BoxMesh).size = Vector3(0.22, 0.22, 0.22)
	g.material_override = preload("res://scripts/toon.gd").mat(Color(1, 0.95, 0.5), false, 3.0)
	g.position = Vector3(x + 1.0, y + 1.9, 0.6)
	g.rotation = Vector3(0.6, 0.6, 0.6)
	m.add_child(g)
	out.append(g)
	return out
