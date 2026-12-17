extends RefCounted
## ===================================================================== BIOSLOP KIT (CORE)
## The geometry kit LEVELS build missions with. All functions are static.
##   const Kit = preload("res://scripts/bs_kit.gd")
## `m` is the mission (a bs_mission.gd node). Coordinates are WORLD metres on the
## gameplay plane z = 0 (+X right, +Y up). `st` is a style Dictionary from Kit.style().
## Everything solid is layer 1; jump-through platforms are layer 2 (FOES may mask
## 1|2 to stand on them; players use the group "bs_platform" + plat_top()).
##
## STYLE AND MOOD
##   Kit.style(biome) -> Dictionary        biome: beach, city, trench, launch, station, moon, core
##       keys: sky_top, sky_bot, fog, sun (Colors), sun_energy, ground, top, rock, plat,
##             plat_top, wall, trim, accent, water, bg_near, bg_mid, bg_far, ambient,
##             biome, backdrop (default backdrop kind). Tweak a copy freely: st["top"] = Color(...)
##   Kit.env(m, st)                        WorldEnvironment (sky gradient, depth fog, glow) + 1 sun
##                                         (in a run it re-skins bs_main's one environment + sun)
##   Kit.make_env(st) -> Environment       the Environment alone (for custom setups)
##   Kit.backdrop(m, st, x0, x1, kind="")  sky-side parallax: 3 silhouette layers at z -18/-40/-85
##                                         kind: "" = biome default | hills | city | deco | rocks
##                                         | domes | girders | stars | trench
##
## SOLIDS (layer 1)
##   Kit.ground(m, x0, x1, top_y, st, depth=0.0) -> StaticBody3D
##       a ground run from x0 to x1 with its top at top_y (goes 10 m down, or `depth`)
##   Kit.slope(m, x0, y0, x1, y1, st) -> StaticBody3D   ramp from (x0,y0) to (x1,y1), filled below
##   Kit.block(m, x, y, w, h, st, col=null) -> StaticBody3D   solid box; (x, y) = bottom-left
##   Kit.wall(m, x, y, w, h, st, opts={}) -> StaticBody3D  same as block in the wall colour
##       opts {"walljump": true}: heroes can wall-slide + wall-jump on it (group "bs_walljump")
##   Kit.shaft_wall(m, x, y, w, h, st) -> StaticBody3D     = wall(..., {"walljump": true}),
##       with grip stripes. Build shafts from two of these facing each other.
##   Kit.pit(m, x0, x1, st)   a pit is just a gap between two ground runs; this optional call
##                            adds a dark goo strip far below the gap so it reads as a pit
##   Kit.Z_BACK, Kit.Z_FRONT  the depth ground runs span (-3.5 .. 2.2)
##
## JUMP-THROUGH (layer 2, group "bs_platform")
##   Kit.platform(m, x, y, w, st, thick=0.45) -> Node3D    top surface at y, spans x .. x+w
##       node.plat_top() -> Vector3(x0, x1, top_y)  (works if you move the node: moving platforms)
##   Kit.mover(node, offset: Vector3, period=4.0, phase=0.0) -> Node
##       moves any Node3D back and forth between its spot and spot+offset (smooth ping-pong).
##       Heroes standing on the moved node ride along (platforms AND solid blocks): the node
##       gets meta "bs_mover" + group "bs_mover"; the returned Mover has move_delta().
##
## INTERACTIVE
##   Kit.crate(m, x, y, item="", hp=3.0) -> Node3D   breakable crate (team -1, solid, you can
##       stand on it). (x, y) = bottom centre. On break it drops `item` (a pickup kind) if set.
##   Kit.barrel(m, x, y) -> Node3D                   explosive slop barrel (hp 2, boom r 3)
##   Kit.dummy(m, x, y, opts={}) -> Node3D           goofy slop blob target (team 1, groups
##       bs_hittable + bs_enemy). opts: hp (3), score (100), hop (bool: hops at players),
##       shoot (seconds between shots, 0 = never), touch (bool, default true), big (bool)
##       Used as FOES fallback, in the sandbox and in tests.
##
## MEDIUMS
##   Kit.water(m, x0, x1, top_y, bottom_y, st) -> Node3D   visible water + medium "water"
##   Kit.zone(m, kind, rect: Rect2)                        invisible medium zone
##       kind: "water" | "space" | "lowgrav" | "air" (zones added later win). `m` may be any
##       node under the mission (the zone goes to the nearest bs_mission ancestor).
##   Kit.cam_zone(m, rect: Rect2, zoom) -> Node   camera zoom-out zone (1.5 = 50% wider view)
##
## DECOR (no collision; z < 0 is behind the action, z > 2 is foreground: keep it sparse)
##   Kit.prop(m, kind, x, y, z=-2.5, s=1.0) -> Node3D
##       kinds: palm, rock, barrel, pipe, lamp, girder, coral, antenna, sign_post, column,
##              bubble_jar, cone, tank, crater, flag
##   Kit.label(m, text, x, y, z=-1.0, col=WHITE) -> Label3D  big readable sign
##   Kit.fade_tag(node)   the camera fades node (to ~25%) while it hides a hero (Kit.prop
##                        does this itself); tagged nodes are never baked by finish
##   Kit.finish(m)        bake all plain static meshes under m into a few draw calls (call LAST
##                        in build_steps; crates/platforms/dummies are scripted and stay live)
## ======================================================================================

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const Z_BACK := -3.5      # ground runs go from Z_BACK ...
const Z_FRONT := 2.2      # ... to Z_FRONT


static func _c(h: String) -> Color:
	return Color(h)


static func style(biome: String) -> Dictionary:
	var s := {
		"biome": biome, "sun": Color(1.0, 0.96, 0.88), "sun_energy": 1.0, "ambient": 0.5,
		"sky_top": _c("3f8ff0"), "sky_bot": _c("ffd9a0"), "fog": _c("b8d4ea"),
		"ground": _c("d9a55e"), "top": _c("7ac25a"), "rock": _c("a07850"), "plat": _c("9a6a42"),
		"plat_top": _c("c89060"), "wall": _c("9a8a7a"), "trim": _c("ffffff"), "accent": _c("ff7a5a"),
		"water": _c("3fa7d6"), "bg_near": _c("6fae6a"), "bg_mid": _c("7fa6bf"), "bg_far": _c("a6bfd8"),
		"backdrop": "hills",
	}
	match biome:
		"city":
			s.merge({"sky_top": _c("082c3a"), "sky_bot": _c("2a7f88"), "fog": _c("1f5e6a"), "sun": Color(0.8, 0.95, 1.0), "sun_energy": 0.9,
				"ground": _c("4c5d68"), "top": _c("d2a952"), "rock": _c("3a4752"), "plat": _c("8a6a2a"), "plat_top": _c("e6c066"),
				"wall": _c("5d6f7a"), "trim": _c("f0d58a"), "accent": _c("ffcf5a"), "water": _c("2a8fa8"),
				"bg_near": _c("3a6a74"), "bg_mid": _c("2f5a66"), "bg_far": _c("2a5260"), "backdrop": "deco", "ambient": 0.6}, true)
		"trench":
			s.merge({"sky_top": _c("030716"), "sky_bot": _c("173a66"), "fog": _c("0e2848"), "sun": Color(0.6, 0.8, 1.0), "sun_energy": 0.7,
				"ground": _c("3c3656"), "top": _c("7a6aa0"), "rock": _c("2c2840"), "plat": _c("4a5a70"), "plat_top": _c("8ab0c8"),
				"wall": _c("343050"), "trim": _c("4fffd0"), "accent": _c("4fffd0"), "water": _c("1a4a80"),
				"bg_near": _c("26305a"), "bg_mid": _c("1c2a50"), "bg_far": _c("152444"), "backdrop": "trench", "ambient": 0.7}, true)
		"launch":
			s.merge({"sky_top": _c("6aaaf5"), "sky_bot": _c("ffd6a0"), "fog": _c("c8c0c0"),
				"ground": _c("8c9198"), "top": _c("ffcf3a"), "rock": _c("6a6e74"), "plat": _c("c24a3a"), "plat_top": _c("ff7a5a"),
				"wall": _c("a8adb5"), "trim": _c("ffcf3a"), "accent": _c("ff8a2a"), "water": _c("3f9ad6"),
				"bg_near": _c("6f7a8c"), "bg_mid": _c("8794aa"), "bg_far": _c("a4b0c6"), "backdrop": "girders"}, true)
		"station":
			s.merge({"sky_top": _c("04040e"), "sky_bot": _c("1a1a40"), "fog": _c("14143a"), "sun": Color(1.0, 1.0, 1.0), "sun_energy": 1.2,
				"ground": _c("c8ccd8"), "top": _c("6f9ccc"), "rock": _c("8a90a0"), "plat": _c("8a96aa"), "plat_top": _c("5af0ff"),
				"wall": _c("aab0c0"), "trim": _c("5af0ff"), "accent": _c("5af0ff"), "water": _c("3a6aa8"),
				"bg_near": _c("3a3f5a"), "bg_mid": _c("2a2d48"), "bg_far": _c("1e2040"), "backdrop": "stars", "ambient": 0.65}, true)
		"moon":
			s.merge({"sky_top": _c("000006"), "sky_bot": _c("1c1a34"), "fog": _c("1a1a2c"), "sun": Color(1.0, 0.98, 0.92), "sun_energy": 1.3,
				"ground": _c("9a968c"), "top": _c("c4c0b2"), "rock": _c("8a867c"), "plat": _c("7a8a9a"), "plat_top": _c("ffd23f"),
				"wall": _c("9a968c"), "trim": _c("ffd23f"), "accent": _c("ffd23f"), "water": _c("5a7aa8"),
				"bg_near": _c("6a6860"), "bg_mid": _c("4a4a50"), "bg_far": _c("34344a"), "backdrop": "domes", "ambient": 0.6}, true)
		"core":
			s.merge({"sky_top": _c("1e0614"), "sky_bot": _c("7a1a40"), "fog": _c("4a1030"), "sun": Color(1.0, 0.8, 0.9), "sun_energy": 1.0,
				"ground": _c("5a2a4c"), "top": _c("9aff4f"), "rock": _c("40203a"), "plat": _c("7a3a6a"), "plat_top": _c("9aff4f"),
				"wall": _c("6a3058"), "trim": _c("9aff4f"), "accent": _c("7dff4f"), "water": _c("6acc3a"),
				"bg_near": _c("5a2048"), "bg_mid": _c("4a1a3c"), "bg_far": _c("3a1230"), "backdrop": "rocks", "ambient": 0.65}, true)
	return s


# ------------------------------------------------------------------ environment

static func env(m: Node3D, st: Dictionary) -> void:
	var mn = m.get("main")
	if mn != null and mn.has_method("apply_env"):
		mn.apply_env(st)   # bs_main owns the one WorldEnvironment + sun
		return
	var we := WorldEnvironment.new()
	we.environment = make_env(st)
	m.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = st["sun"]
	sun.light_energy = float(st["sun_energy"])
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	m.add_child(sun)


## The Environment for a style (Goober's look: linear tonemap, gentle glow, depth fog
## that only touches the far backdrop).
static func make_env(st: Dictionary) -> Environment:
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = st["sky_top"]
	sm.sky_horizon_color = st["sky_bot"]
	sm.ground_horizon_color = st["sky_bot"]
	sm.ground_bottom_color = (st["sky_bot"] as Color).darkened(0.3)
	sm.sun_angle_max = 0.0
	sm.sky_curve = 0.25
	sm.sky_energy_multiplier = 1.0
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = (st["sky_top"] as Color).lerp(Color(0.75, 0.78, 0.95), 0.6)
	e.ambient_light_energy = float(st["ambient"])
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = true
	e.glow_intensity = 0.45
	e.glow_hdr_threshold = 1.25
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.05
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_light_color = st["fog"]
	e.fog_density = 0.85
	e.fog_depth_begin = 60.0
	e.fog_depth_end = 220.0
	e.fog_depth_curve = 1.3
	e.fog_sky_affect = 0.0
	return e


# ------------------------------------------------------------------ solids

static func _body(m: Node3D, layer: int = 1) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	m.add_child(b)
	return b


static func _shape_box(b: StaticBody3D, size: Vector3, pos: Vector3, rot_z: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation.z = rot_z
	b.add_child(cs)


static func ground(m: Node3D, x0: float, x1: float, top_y: float, st: Dictionary, depth: float = 0.0) -> StaticBody3D:
	var d := depth if depth > 0.0 else 10.0
	var w := x1 - x0
	var b := _body(m)
	b.name = "Ground"
	var zd := Z_FRONT - Z_BACK
	var zc := (Z_FRONT + Z_BACK) * 0.5
	_shape_box(b, Vector3(w, d, zd + 4.0), Vector3((x0 + x1) * 0.5, top_y - d * 0.5, zc))
	Toon.box(b, Vector3(w, d - 0.35, zd), st["ground"], Vector3((x0 + x1) * 0.5, top_y - 0.35 - (d - 0.35) * 0.5, zc))
	Toon.box(b, Vector3(w + 0.1, 0.42, zd + 0.2), st["top"], Vector3((x0 + x1) * 0.5, top_y - 0.2, zc))
	# chunky stripes / blocks on the front face so long runs read as motion
	var n := int(w / 4.0)
	var c2: Color = (st["ground"] as Color).darkened(0.12)
	for i in n:
		var bx := x0 + 2.0 + i * 4.0 + (1.0 if i % 2 == 0 else 0.0)
		if bx > x1 - 1.0:
			break
		var hh := 0.5 + float((i * 7) % 5) * 0.25
		Toon.box(b, Vector3(1.6, hh, 0.12), c2, Vector3(bx, top_y - 1.2 - float((i * 3) % 4) * 0.6, Z_FRONT + 0.04), Vector3.ZERO, false)
	return b


static func slope(m: Node3D, x0: float, y0: float, x1: float, y1: float, st: Dictionary) -> StaticBody3D:
	var b := _body(m)
	b.name = "Slope"
	var yb := minf(y0, y1) - 10.0
	var pts := PackedVector3Array()
	for z in [Z_BACK - 2.0, Z_FRONT + 2.0]:
		pts.append(Vector3(x0, y0, z))
		pts.append(Vector3(x1, y1, z))
		pts.append(Vector3(x1, yb, z))
		pts.append(Vector3(x0, yb, z))
	var cs := CollisionShape3D.new()
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	cs.shape = sh
	b.add_child(cs)
	var bb := GM.begin()
	var gc: Color = st["ground"]
	var zf := Z_FRONT
	var zb := Z_BACK
	var y0d := y0 - 0.38
	var y1d := y1 - 0.38
	# front face
	GM.quad(bb, Vector3(x0, yb, zf), Vector3(x0, y0d, zf), Vector3(x1, y1d, zf), Vector3(x1, yb, zf), gc)
	var mesh := GM.commit(bb)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = GM.vmat(true, true)
	b.add_child(mi)
	# the sloped top strip (a rotated box) in the top colour
	var dx := x1 - x0
	var dy := y1 - y0
	var ln := sqrt(dx * dx + dy * dy)
	var ang := atan2(dy, dx)
	var top := Toon.box(b, Vector3(ln + 0.3, 0.42, Z_FRONT - Z_BACK + 0.2), st["top"], Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.2, (Z_FRONT + Z_BACK) * 0.5))
	top.rotation.z = ang
	return b


static func block(m: Node3D, x: float, y: float, w: float, h: float, st: Dictionary, col = null) -> StaticBody3D:
	var b := _body(m)
	b.name = "Block"
	var c: Color = col if col is Color else st["rock"]
	var zd := 2.6
	_shape_box(b, Vector3(w, h, zd + 3.0), Vector3(x + w * 0.5, y + h * 0.5, 0))
	Toon.box(b, Vector3(w, h, zd), c, Vector3(x + w * 0.5, y + h * 0.5, 0))
	Toon.box(b, Vector3(w + 0.08, 0.3, zd + 0.08), st["top"], Vector3(x + w * 0.5, y + h - 0.15, 0))
	return b


## opts: {"walljump": true} makes it a climbable wall-jump wall (see shaft_wall)
static func wall(m: Node3D, x: float, y: float, w: float, h: float, st: Dictionary, opts: Dictionary = {}) -> StaticBody3D:
	var b := block(m, x, y, w, h, st, st["wall"])
	if bool(opts.get("walljump", false)):
		_walljump_marks(b, x, y, w, h, st)
	return b


## a wall-jump wall for vertical shafts: heroes slide down it slowly and ✕ kicks off it.
## Grip stripes on both faces show it's climbable. (x, y) = bottom-left like block.
static func shaft_wall(m: Node3D, x: float, y: float, w: float, h: float, st: Dictionary) -> StaticBody3D:
	return wall(m, x, y, w, h, st, {"walljump": true})


static func _walljump_marks(b: StaticBody3D, x: float, y: float, w: float, h: float, st: Dictionary) -> void:
	b.add_to_group("bs_walljump")
	var c: Color = (st["accent"] as Color).lerp(Color(1, 1, 1), 0.25)
	var n := int(h / 1.6)
	for i in n:
		var yy := y + 0.8 + i * 1.6
		for sx in [x - 0.03, x + w + 0.03]:
			Toon.box(b, Vector3(0.08, 0.5, 2.0), c, Vector3(sx, yy, 0.0), Vector3(0, 0, 0.6 if sx < x else -0.6), false)


static func pit(m: Node3D, x0: float, x1: float, st: Dictionary) -> void:
	var c: Color = (st["accent"] as Color).lerp(Color(0.3, 0.9, 0.3), 0.5).darkened(0.35)
	var mi := Toon.box(m, Vector3(x1 - x0 + 2.0, 0.5, Z_FRONT - Z_BACK), c, Vector3((x0 + x1) * 0.5, -9.0, (Z_FRONT + Z_BACK) * 0.5), Vector3.ZERO, false)
	mi.name = "PitGoo"


# ------------------------------------------------------------------ jump-through

static func platform(m: Node3D, x: float, y: float, w: float, st: Dictionary, thick: float = 0.45) -> Node3D:
	var p := Plat.new()
	p.w = w
	p.position = Vector3(x, y, 0)
	p.name = "Plat"
	p.add_to_group("bs_cam_fade")   # fades while a hero is hidden under/behind it
	m.add_child(p)
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	p.add_child(b)
	_shape_box(b, Vector3(w, 0.2, 3.0), Vector3(w * 0.5, -0.1, 0))
	Toon.box(p, Vector3(w, thick, 2.2), st["plat"], Vector3(w * 0.5, -thick * 0.5 - 0.06, 0))
	Toon.box(p, Vector3(w + 0.1, 0.14, 2.3), st["plat_top"], Vector3(w * 0.5, -0.07, 0))
	# little support struts so it doesn't look like it floats (purely visual)
	for sx in [0.4, w - 0.4]:
		Toon.box(p, Vector3(0.18, 0.7, 0.18), (st["plat"] as Color).darkened(0.3), Vector3(sx, -thick - 0.35, -0.8), Vector3(0, 0, 0), false)
	return p


class Plat extends Node3D:
	var w := 4.0
	var delta_pos := Vector3.ZERO   # how far it moved this physics frame (players ride along)
	var _last := Vector3.ZERO

	func _ready() -> void:
		add_to_group("bs_platform")
		process_physics_priority = -20
		_last = global_position

	func _physics_process(_d: float) -> void:
		var g := global_position
		delta_pos = g - _last
		_last = g

	func plat_top() -> Vector3:
		var g := global_position
		return Vector3(g.x, g.x + w, g.y)

	func move_delta() -> Vector3:
		return delta_pos


static func mover(node: Node3D, offset: Vector3, period: float = 4.0, phase: float = 0.0) -> Node:
	var mv := Mover.new()
	mv.target = node
	mv.offset = offset
	mv.period = maxf(0.2, period)
	mv.t = phase * mv.period
	node.add_child(mv)
	node.set_meta("bs_mover", mv)   # heroes standing on it ride along (bs_player)
	node.add_to_group("bs_mover")
	return mv


class Mover extends Node:
	var target: Node3D
	var offset := Vector3.ZERO
	var period := 4.0
	var t := 0.0
	var origin := Vector3.ZERO
	var _started := false
	var _delta := Vector3.ZERO

	func _ready() -> void:
		process_physics_priority = -30

	## how far the target moved this physics frame (heroes standing on it ride along)
	func move_delta() -> Vector3:
		return _delta

	func _physics_process(delta: float) -> void:
		if target == null or not is_instance_valid(target):
			return
		if not _started:
			origin = target.position
			_started = true
		var before := target.global_position
		t += delta
		var k := (1.0 - cos(t / period * TAU)) * 0.5
		target.position = origin + offset * k
		_delta = target.global_position - before


# ------------------------------------------------------------------ interactive

static func crate(m: Node3D, x: float, y: float, item: String = "", hp: float = 3.0) -> Node3D:
	var c := Crate.new()
	c.item = item
	c.hp = hp
	c.position = Vector3(x, y, 0)
	m.add_child(c)
	return c


static func barrel(m: Node3D, x: float, y: float) -> Node3D:
	var c := Crate.new()
	c.hp = 2.0
	c.boom = 3.0
	c.position = Vector3(x, y, 0)
	m.add_child(c)
	return c


class Crate extends Node3D:
	const TN = preload("res://scripts/toon.gd")
	var item := ""
	var hp := 3.0
	var boom := 0.0
	var team := -1
	var alive := true
	var size := 1.3
	var flash := 0.0
	var vis: Node3D
	var body: StaticBody3D

	func _ready() -> void:
		add_to_group("bs_hittable")
		add_to_group("bs_crate")
		body = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		add_child(body)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(size, size, 2.0)
		cs.shape = sh
		cs.position = Vector3(0, size * 0.5, 0)
		body.add_child(cs)
		vis = Node3D.new()
		add_child(vis)
		if boom > 0.0:
			TN.cyl(vis, 0.55, 0.55, 1.2, Color("e84a3a"), Vector3(0, 0.6, 0))
			TN.cyl(vis, 0.57, 0.57, 0.14, Color("ffd23f"), Vector3(0, 0.35, 0))
			TN.cyl(vis, 0.57, 0.57, 0.14, Color("ffd23f"), Vector3(0, 0.85, 0))
			TN.ball(vis, 0.3, Color("7dff4f"), Vector3(0, 1.22, 0), Vector3(1, 0.5, 1))
		else:
			var wood := Color("c98a4a")
			var dark := Color("8a5a2a")
			TN.box(vis, Vector3(size, size, size), wood, Vector3(0, size * 0.5, 0))
			for yy in [0.12, size - 0.12]:
				TN.box(vis, Vector3(size + 0.04, 0.16, size + 0.04), dark, Vector3(0, yy, 0), Vector3.ZERO, false)
			TN.box(vis, Vector3(0.16, size * 1.25, 0.06), dark, Vector3(0, size * 0.5, size * 0.5 + 0.02), Vector3(0, 0, 45), false)
			if item != "":
				var l := Label3D.new()
				l.text = "?"
				l.font_size = 80
				l.pixel_size = 0.008
				l.outline_size = 16
				l.modulate = Color("ffd23f")
				l.outline_modulate = Color(0.1, 0.07, 0.13)
				l.position = Vector3(0, size * 0.5, size * 0.5 + 0.06)
				vis.add_child(l)

	func bs_box() -> Rect2:
		var p := global_position
		return Rect2(p.x - size * 0.5 - 0.05, p.y, size + 0.1, size + 0.05)

	func bs_hit(dmg: float, at: Vector3, kind: String, from: Node) -> void:
		if not alive:
			return
		hp -= dmg
		flash = 0.12
		vis.position.x = 0.08 * (1.0 if randf() < 0.5 else -1.0)
		if hp <= 0.0:
			_break(from)

	func _break(from: Node) -> void:
		alive = false
		var mn := get_tree().get_first_node_in_group("bs_main")
		var c := global_position + Vector3(0, size * 0.5, 0)
		if mn != null:
			if boom > 0.0:
				mn.explode(c, boom, 6.0, 0, "m")
			else:
				mn.play_sfx("crate_break", c)
				if mn.fx != null:
					for i in 10:
						mn.fx.chip(c, Vector3(randf_range(-6, 6), randf_range(3, 9), randf_range(-1, 2)), randf_range(0.2, 0.4), 1.0, Color("c98a4a") if i % 2 == 0 else Color("8a5a2a"), 22.0)
					mn.fx.puff(c, Color(0.9, 0.8, 0.6), 4)
			if item != "":
				mn.spawn_pickup(item, c)
			if mn.has_method("emit_hook"):
				mn.emit_hook("crate", {"crate": self, "by": from, "item": item, "pos": c, "barrel": boom > 0.0})
			var slot := -1
			if from != null and from.get("slot") != null:
				slot = int(from.get("slot"))
			if slot >= 0:
				mn.add_score(slot, 50, c)
		queue_free()

	func _physics_process(delta: float) -> void:
		if flash > 0.0:
			flash -= delta
			if flash <= 0.0:
				vis.position.x = 0.0


static func dummy(m: Node3D, x: float, y: float, opts: Dictionary = {}) -> Node3D:
	var d := Dummy.new()
	d.opts = opts
	d.position = Vector3(x, y, 0)
	m.add_child(d)
	return d


class Dummy extends Node3D:
	const TN = preload("res://scripts/toon.gd")
	var opts := {}
	var team := 1
	var alive := true
	var hp := 3.0
	var touch_dmg := 1.0
	var r := 0.6
	var vy := 0.0
	var t := 0.0
	var shot_t := 0.0
	var hop_t := 0.0
	var vx := 0.0
	var flash := 0.0
	var body_mi: MeshInstance3D
	var vis: Node3D
	var last_from: Node
	var _ray := PhysicsRayQueryParameters3D.new()

	func _ready() -> void:
		add_to_group("bs_hittable")
		add_to_group("bs_enemy")
		hp = float(opts.get("hp", 3.0))
		if not bool(opts.get("touch", true)):
			touch_dmg = 0.0
		if bool(opts.get("big", false)):
			r = 1.6
		t = randf() * 6.0
		shot_t = float(opts.get("shoot", 0.0)) * randf_range(0.5, 1.0)
		hop_t = randf_range(0.5, 1.5)
		vis = Node3D.new()
		add_child(vis)
		var c: Color = opts.get("color", Color("8ee04a"))
		body_mi = TN.ball(vis, r, c, Vector3(0, r, 0), Vector3(1.1, 0.9, 1.0))
		for sx in [-1.0, 1.0]:
			TN.ball(vis, r * 0.28, Color.WHITE, Vector3(sx * r * 0.35, r * 1.25, r * 0.72))
			TN.ball(vis, r * 0.13, Color(0.1, 0.07, 0.13), Vector3(sx * r * 0.33, r * 1.25, r * 0.95), Vector3.ONE, false)
		TN.box(vis, Vector3(r * 0.6, r * 0.1, 0.05), Color(0.25, 0.08, 0.12), Vector3(0, r * 0.8, r * 0.98), Vector3(0, 0, 0), false)
		_ray.collision_mask = 1 | 2

	func bs_box() -> Rect2:
		var p := global_position
		return Rect2(p.x - r * 1.05, p.y, r * 2.1, r * 1.9)

	func bs_hit(dmg: float, at: Vector3, kind: String, from: Node) -> void:
		if not alive:
			return
		hp -= dmg
		flash = 0.08
		last_from = from
		body_mi.material_override = TN.mat(Color(1, 1, 1), true, 0.4)
		if hp <= 0.0:
			_die()

	func _die() -> void:
		alive = false
		var mn := get_tree().get_first_node_in_group("bs_main")
		var c := global_position + Vector3(0, r, 0)
		if mn != null:
			mn.play_sfx("goo_pop", c)
			if mn.fx != null:
				mn.fx.goo(c, int(10 + r * 8), opts.get("color", Color("8ee04a")))
				mn.fx.confetti(c, 10)
			var slot := -1
			if last_from != null and is_instance_valid(last_from) and last_from.get("slot") != null:
				slot = int(last_from.get("slot"))
			if slot >= 0:
				mn.add_score(slot, int(opts.get("score", 100)), c + Vector3(0, r, 0))
				if last_from.get("kills") != null:
					last_from.kills += 1
			if r > 1.0:
				mn.shake(0.5)
		queue_free()

	func _physics_process(delta: float) -> void:
		if not alive:
			return
		t += delta
		if flash > 0.0:
			flash -= delta
			if flash <= 0.0:
				body_mi.material_override = TN.mat(opts.get("color", Color("8ee04a")), true)
		var mn := get_tree().get_first_node_in_group("bs_main")
		# gravity + ground
		vy -= 30.0 * delta
		var p := global_position
		var np := p + Vector3(vx, vy, 0) * delta
		_ray.from = p + Vector3(0, 0.6, 0)
		_ray.to = np + Vector3(0, -0.02, 0)
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray) if vy <= 0.0 else {}
		if not hit.is_empty():
			np.y = (hit["position"] as Vector3).y
			vy = 0.0
			vx = move_toward(vx, 0.0, delta * 20.0)
		global_position = np
		var sq := 1.0 + sin(t * 5.0) * 0.06
		vis.scale = Vector3(1.0 / sq, sq, 1.0)
		if mn == null:
			return
		var pl = mn.nearest_player(global_position)
		if pl == null:
			return
		var pp: Vector3 = (pl as Node3D).global_position
		vis.rotation.y = lerp_angle(vis.rotation.y, (PI * 0.5 - 0.4) if pp.x > p.x else (-PI * 0.5 + 0.4), delta * 6.0)
		var on_screen: bool = (mn.screen_rect() as Rect2).grow(-1.0).has_point(Vector2(p.x, p.y + r))
		if bool(opts.get("hop", false)) and vy == 0.0 and on_screen:
			hop_t -= delta
			if hop_t <= 0.0:
				hop_t = randf_range(0.8, 1.6)
				vy = 9.0
				vx = signf(pp.x - p.x) * 4.0
		var every := float(opts.get("shoot", 0.0))
		if every > 0.0 and on_screen:
			shot_t -= delta
			if shot_t <= 0.0:
				shot_t = every
				var from := global_position + Vector3(0, r * 1.2, 0.0)
				var dir := (pp + Vector3(0, 1.0, 0) - from).normalized()
				mn.fire(from, dir, "enemy", 1, self)


# ------------------------------------------------------------------ mediums

static func water(m: Node3D, x0: float, x1: float, top_y: float, bottom_y: float, st: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Water"
	m.add_child(n)
	var c: Color = st["water"]
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(x1 - x0, top_y - bottom_y, 7.0)
	body.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(c.r, c.g, c.b, 0.38)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	body.material_override = mat
	body.position = Vector3((x0 + x1) * 0.5, (top_y + bottom_y) * 0.5, -0.8)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(body)
	var surf := MeshInstance3D.new()
	var sbm := BoxMesh.new()
	sbm.size = Vector3(x1 - x0, 0.12, 7.1)
	surf.mesh = sbm
	surf.material_override = Toon.flat(c.lerp(Color.WHITE, 0.55))
	surf.position = Vector3((x0 + x1) * 0.5, top_y - 0.06, -0.8)
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(surf)
	zone(m, "water", Rect2(x0, bottom_y, x1 - x0, top_y - bottom_y))
	return n


## camera zoom zone: while the players' centre is inside rect the view zooms out to `zoom`
## (1 = default, 1.5 = 50% wider). Freed with the mission.
static func cam_zone(m: Node3D, rect: Rect2, zoom: float) -> Node:
	var n := Node.new()
	n.name = "CamZone"
	n.set_meta("rect", rect)
	n.set_meta("zoom", zoom)
	n.add_to_group("bs_cam_zone")
	m.add_child(n)
	return n


static func zone(m: Node3D, kind: String, rect: Rect2) -> void:
	var n: Node = m
	while n != null and not n.has_method("add_medium"):
		n = n.get_parent()
	if n != null:
		n.add_medium(kind, rect)


# ------------------------------------------------------------------ backdrop

static func backdrop(m: Node3D, st: Dictionary, x0: float, x1: float, kind: String = "") -> void:
	var k := kind if kind != "" else String(st.get("backdrop", "hills"))
	var fog: Color = st["fog"]
	var layers := [[-18.0, st["bg_near"], 1.0, 0.12], [-40.0, st["bg_mid"], 1.7, 0.3], [-85.0, st["bg_far"], 3.0, 0.5]]
	for li in layers.size():
		var L: Array = layers[li]
		var z: float = L[0]
		var col: Color = (L[1] as Color).lerp(fog, float(L[3]))
		var sc: float = L[2]
		# parallax: farther layers span a wider x range so they cover the view
		var span0 := x0 - 20.0 * sc
		var span1 := x1 + 20.0 * sc
		var b := GM.begin()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(k) + li * 977
		var x := span0
		while x < span1:
			var w := rng.randf_range(4.0, 9.0) * sc
			_silhouette(b, k, x, w, z, sc, col, rng)
			x += w * rng.randf_range(0.7, 1.15)
		var mi := MeshInstance3D.new()
		mi.mesh = GM.commit(b)
		mi.material_override = GM.vmat(false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Backdrop%d" % li
		m.add_child(mi)
		mi.set_meta("no_bake", true)
	# a low far "floor" so the horizon doesn't show the sky under backgrounds. It lives
	# entirely BEHIND the play plane (world z from BACKDROP_FLOOR_Z1 back to -240), whatever
	# the parent's offset, so it can never cut across the action or hide heroes.
	var fl := BackFloor.new()
	fl.name = "BackdropFloor"
	var pm := PlaneMesh.new()
	var depth := 240.0 + BACKDROP_FLOOR_Z1   # z from -240 to BACKDROP_FLOOR_Z1
	fl.zc = -240.0 + depth * 0.5
	pm.size = Vector2(x1 - x0 + 600.0, depth)
	fl.mesh = pm
	fl.material_override = Toon.flat((st["bg_far"] as Color).lerp(fog, 0.5).darkened(0.1))
	fl.position = Vector3((x0 + x1) * 0.5, -6.0, -240.0 + depth * 0.5)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fl.set_meta("no_bake", true)
	m.add_child(fl)


const BACKDROP_FLOOR_Z1 := -16.0   # the backdrop floor's front edge (world z), well behind Z_BACK


## the backdrop floor plane: keeps its WORLD z (behind the play plane) and stays flat even
## if a mission moves/rotates its parent (y offsets still apply, so trench drops work)
class BackFloor extends MeshInstance3D:
	var zc := -128.0

	func _ready() -> void:
		set_notify_transform(true)
		_fix()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			_fix()

	func _fix() -> void:
		if not is_inside_tree():
			return
		var g := global_transform
		var want := Transform3D(Basis.IDENTITY, Vector3(g.origin.x, g.origin.y, zc))
		if not g.is_equal_approx(want):
			set_notify_transform(false)
			global_transform = want
			set_notify_transform(true)


static func _silhouette(b: Dictionary, k: String, x: float, w: float, z: float, sc: float, col: Color, rng: RandomNumberGenerator) -> void:
	var c := col.lerp(col.lightened(0.15), rng.randf())
	var base := -6.0
	match k:
		"city", "deco":
			var h := rng.randf_range(8.0, 22.0) * sc
			GM.add(b, Toon.box_mesh(Vector3(w * 0.8, h, 3.0)), GM.xf(Vector3(x, base + h * 0.5, z)), c)
			GM.add(b, Toon.box_mesh(Vector3(w * 0.55, h * 0.18, 3.0)), GM.xf(Vector3(x, base + h + h * 0.09, z)), c.lightened(0.06))
			if k == "deco":
				GM.add(b, Toon.cyl_mesh(0.0, w * 0.22, h * 0.25, 8), GM.xf(Vector3(x, base + h * 1.18 + h * 0.125, z)), c.lightened(0.1))
				for wy in 3:
					if rng.randf() < 0.6:
						GM.add(b, Toon.box_mesh(Vector3(w * 0.12, h * 0.06, 0.3)), GM.xf(Vector3(x + rng.randf_range(-0.25, 0.25) * w, base + h * (0.35 + wy * 0.18), z + 1.55)), c.lerp(Color("ffd27a"), 0.55))
		"girders":
			var h2 := rng.randf_range(10.0, 26.0) * sc
			GM.add(b, Toon.box_mesh(Vector3(w * 0.25, h2, 1.5)), GM.xf(Vector3(x, base + h2 * 0.5, z)), c)
			GM.add(b, Toon.box_mesh(Vector3(w * 0.9, 0.6 * sc, 1.5)), GM.xf(Vector3(x, base + h2 * 0.7, z)), c)
			GM.add(b, Toon.box_mesh(Vector3(w * 0.25, h2 * 0.75, 1.5)), GM.xf(Vector3(x, base + h2 * 0.5, z), Vector3(0, 0, 18)), c.darkened(0.05))
		"stars", "station":
			var h3 := rng.randf_range(3.0, 9.0) * sc
			GM.add(b, Toon.box_mesh(Vector3(w * 0.9, h3, 3.0)), GM.xf(Vector3(x, base + 4.0 + rng.randf_range(0.0, 16.0) * sc, z)), c)
			if rng.randf() < 0.5:
				GM.add(b, Toon.sphere_mesh(0.3 * sc, -1.0, 6, 3), GM.xf(Vector3(x + rng.randf_range(-w, w), base + rng.randf_range(10, 40) * sc, z - 2.0)), Color(1.4, 1.4, 1.3))
		"domes":
			var h4 := rng.randf_range(2.0, 6.0) * sc
			GM.add(b, Toon.sphere_mesh(w * 0.5, -1.0, 16, 8), GM.xf(Vector3(x, base + h4 * 0.2, z), Vector3.ZERO, Vector3(1, h4 / (w * 0.5), 0.6)), c)
			if rng.randf() < 0.3:
				GM.add(b, Toon.sphere_mesh(w * 0.25, -1.0, 12, 6), GM.xf(Vector3(x, base + h4 + 1.0, z), Vector3.ZERO, Vector3(1, 0.6, 1)), c.lerp(Color("ffd23f"), 0.3))
		"trench":
			var h5 := rng.randf_range(10.0, 30.0) * sc
			GM.add(b, Toon.cyl_mesh(w * 0.15, w * 0.45, h5, 7), GM.xf(Vector3(x, base + h5 * 0.5, z), Vector3(0, rng.randf() * 60.0, rng.randf_range(-6, 6))), c)
			if rng.randf() < 0.4:
				GM.add(b, Toon.sphere_mesh(0.25 * sc, -1.0, 6, 3), GM.xf(Vector3(x, base + h5 * 0.9, z + 1.0)), c.lerp(Color("4fffd0"), 0.7) * 1.4)
		"rocks":
			var h6 := rng.randf_range(4.0, 16.0) * sc
			GM.add(b, Toon.cyl_mesh(w * 0.1, w * 0.5, h6, 6), GM.xf(Vector3(x, base + h6 * 0.5, z), Vector3(0, rng.randf() * 60.0, rng.randf_range(-10, 10))), c)
		_:   # hills
			var h7 := rng.randf_range(4.0, 11.0) * sc
			GM.add(b, Toon.sphere_mesh(w * 0.75, -1.0, 16, 8), GM.xf(Vector3(x, base, z), Vector3.ZERO, Vector3(1, h7 / (w * 0.75), 0.5)), c)


# ------------------------------------------------------------------ decor

## tag any node so the camera fades it (to ~25%) while it hides a hero. Its meshes stay
## live (Kit.finish won't bake them). Use it for foreground props, porches, toy visuals.
static func fade_tag(node: Node) -> void:
	if node != null:
		node.add_to_group("bs_cam_fade")


static func prop(m: Node3D, kind: String, x: float, y: float, z: float = -2.5, s: float = 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x, y, z)
	n.scale = Vector3(s, s, s)
	n.name = "Prop_" + kind
	n.add_to_group("bs_cam_fade")   # fades if it ever hides a hero (only matters in front)
	m.add_child(n)
	match kind:
		"palm":
			Toon.cyl(n, 0.16, 0.26, 5.0, Color("a07a4a"), Vector3(0.3, 2.5, 0), Vector3(0, 0, -7))
			for i in 6:
				var a := float(i) / 6.0 * 360.0
				var leaf := Toon.box(n, Vector3(2.6, 0.12, 0.7), Color("4fae4a"), Vector3(0.6, 5.0, 0), Vector3(0, a, -22))
				leaf.position += Vector3(cos(deg_to_rad(a)) * 1.1, 0, -sin(deg_to_rad(a)) * 1.1)
			Toon.ball(n, 0.25, Color("6a4a2a"), Vector3(0.55, 4.8, 0.2))
		"rock":
			Toon.ball(n, 1.0, Color("8a8478"), Vector3(0, 0.45, 0), Vector3(1.3, 0.75, 1.0))
		"barrel":
			Toon.cyl(n, 0.45, 0.45, 1.1, Color("4a8ac8"), Vector3(0, 0.55, 0))
			Toon.cyl(n, 0.47, 0.47, 0.12, Color("2a4a6a"), Vector3(0, 0.3, 0))
			Toon.cyl(n, 0.47, 0.47, 0.12, Color("2a4a6a"), Vector3(0, 0.8, 0))
		"pipe":
			Toon.cyl(n, 0.4, 0.4, 6.0, Color("7a8a8a"), Vector3(0, 3.0, 0))
			Toon.cyl(n, 0.5, 0.5, 0.3, Color("c9a45a"), Vector3(0, 1.2, 0))
			Toon.cyl(n, 0.5, 0.5, 0.3, Color("c9a45a"), Vector3(0, 4.8, 0))
		"lamp":
			Toon.cyl(n, 0.08, 0.12, 3.6, Color("3a3a40"), Vector3(0, 1.8, 0))
			var bulb := Toon.ball(n, 0.32, Color("ffe08a"), Vector3(0, 3.7, 0))
			bulb.material_override = Toon.mat(Color("ffe08a"), true, 1.6)
		"girder":
			Toon.box(n, Vector3(0.4, 8.0, 0.4), Color("c24a3a"), Vector3(-0.8, 4.0, 0))
			Toon.box(n, Vector3(0.4, 8.0, 0.4), Color("c24a3a"), Vector3(0.8, 4.0, 0))
			for i in 4:
				Toon.box(n, Vector3(2.2, 0.22, 0.22), Color("c24a3a"), Vector3(0, 1.0 + i * 2.0, 0), Vector3(0, 0, 40 if i % 2 == 0 else -40))
		"coral":
			for i in 4:
				Toon.cyl(n, 0.08, 0.18, 1.2 + i * 0.3, Color("ff7a9a").lerp(Color("ffb05a"), i / 4.0), Vector3(i * 0.3 - 0.45, 0.6 + i * 0.15, 0), Vector3(0, 0, -20 + i * 14))
				Toon.ball(n, 0.2, Color("ffd0e0"), Vector3(i * 0.3 - 0.45 - sin(deg_to_rad(-20 + i * 14)) * (0.6 + i * 0.15), 1.2 + i * 0.3, 0))
		"antenna":
			Toon.cyl(n, 0.06, 0.14, 5.0, Color("a8adb5"), Vector3(0, 2.5, 0))
			Toon.cyl(n, 1.0, 0.1, 0.5, Color("e0e4ea"), Vector3(0, 5.0, 0), Vector3(30, 0, 0))
			var tip := Toon.ball(n, 0.14, Color("ff4a4a"), Vector3(0, 5.4, 0))
			tip.material_override = Toon.mat(Color("ff4a4a"), true, 2.0)
		"sign_post":
			Toon.cyl(n, 0.08, 0.08, 2.0, Color("8a5a2a"), Vector3(0, 1.0, 0))
			Toon.box(n, Vector3(1.6, 0.8, 0.12), Color("e8d0a0"), Vector3(0, 2.0, 0))
		"column":
			Toon.cyl(n, 0.55, 0.65, 7.0, Color("d8c9a0"), Vector3(0, 3.5, 0), Vector3.ZERO, true, 10)
			Toon.box(n, Vector3(1.6, 0.4, 1.6), Color("c9a45a"), Vector3(0, 7.1, 0))
			Toon.box(n, Vector3(1.6, 0.4, 1.6), Color("c9a45a"), Vector3(0, 0.2, 0))
		"bubble_jar":
			Toon.cyl(n, 0.7, 0.7, 2.0, Color("2a3a40"), Vector3(0, 0.25, 0))
			var g := Toon.ball(n, 0.75, Color("7adfff"), Vector3(0, 1.8, 0), Vector3(1, 1.4, 1))
			g.material_override = Toon.mat(Color("7adfff"), true, 0.5)
		"cone":
			Toon.cyl(n, 0.05, 0.35, 0.8, Color("ff7a2a"), Vector3(0, 0.4, 0))
			Toon.cyl(n, 0.2, 0.26, 0.14, Color("ffffff"), Vector3(0, 0.4, 0))
		"tank":
			Toon.cyl(n, 1.2, 1.2, 4.0, Color("dfe3ea"), Vector3(0, 2.0, 0))
			Toon.ball(n, 1.2, Color("dfe3ea"), Vector3(0, 4.0, 0), Vector3(1, 0.5, 1))
			Toon.cyl(n, 1.22, 1.22, 0.4, Color("ff8a2a"), Vector3(0, 2.6, 0))
		"crater":
			Toon.cyl(n, 2.0, 2.4, 0.3, Color("8a867c"), Vector3(0, 0.1, 0))
			Toon.cyl(n, 1.5, 1.6, 0.32, Color("6a665c"), Vector3(0, 0.12, 0))
		"flag":
			Toon.cyl(n, 0.05, 0.05, 3.0, Color("e0e0e0"), Vector3(0, 1.5, 0))
			Toon.box(n, Vector3(1.2, 0.8, 0.04), Color("ff5a5a"), Vector3(0.6, 2.6, 0))
	return n


static func label(m: Node3D, text: String, x: float, y: float, z: float = -1.0, col: Color = Color.WHITE) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 72
	l.pixel_size = 0.012
	l.outline_size = 20
	l.modulate = col
	l.outline_modulate = Color(0.1, 0.07, 0.13)
	l.position = Vector3(x, y, z)
	m.add_child(l)
	return l


static func finish(m: Node3D) -> void:
	# fade-tagged things stay live meshes (the camera fades them): lift them out while baking
	var lifted: Array = []
	for n in m.get_tree().get_nodes_in_group("bs_cam_fade") if m.is_inside_tree() else []:
		if n != m and m.is_ancestor_of(n):
			var par: Node = n.get_parent()
			lifted.append([n, par, n.get_index()])
	for e in lifted:
		(e[1] as Node).remove_child(e[0])
	GM.bake(m)
	for e in lifted:
		(e[1] as Node).add_child(e[0])
		(e[1] as Node).move_child(e[0], mini(int(e[2]), (e[1] as Node).get_child_count() - 1))
