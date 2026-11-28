extends Node3D
## Windmere, the big hub island in the middle of the sea (cell 2,2).
## Built by world_islands._hub(). Zones (local coords, +x east, +z south):
##   town core     around the origin: plaza, clock tower, fountain, shop, Zola
##   harbor        west, along the road to the wide west dock (faces Gullhaven)
##   hills         north: rolling hill + windmill, Lookout Hill, terraces
##   farms         east: fields, barn, silo, haystacks, sheep & goat pens
##   orchard       south of town, with Bea's beehives
##   stable        south-east: Clementine's Stables + paddock, and the
##                 Stable Dock toward Hoofbeat Isle
## NPC dialog for the old town folk stays in world_islands.gd.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const NPCScript = preload("res://scripts/npc.gd")
const HorseScript = preload("res://scripts/horse.gd")
const Grass = preload("res://scripts/grass.gd")
const SideScript = preload("res://scripts/side_content.gd")
const Story = preload("res://scripts/story.gd")

const G := 2.2                 # main plateau height
const R := 125.0               # beach radius (sand top)
const SAND := Color("f2dc9b")
const GRASS := Color("54a83c")
const WOOD := Color("a8743f")
const DARKWOOD := Color("6b4423")
const FENCE := Color("f4efe2")
const COBBLE := Color("d8cfc0")
const DIRT := Color("c9a26b")

## Hill tops (local). Lookout is the tallest point on the island.
const HILL_A := Vector3(5, 0, -75)          # windmill hill
const HILL_A_TOP := G + 7.0
const LOOKOUT := Vector3(-42, 0, -78)
const LOOKOUT_TOP := G + 15.0
const TERRACE := Vector3(42, 0, -80)
const STABLE := Vector3(18, 0, 84)          # stable building centre
const PADDOCK := Vector3(55, 0, 64)         # paddock centre
const PADDOCK_SIZE := Vector2(34, 24)
const PEN := Vector3(85, 0, -45)
const WEST_DOCK_Z := 4.0
## direction from Windmere toward Hoofbeat Isle (cell 3,4)
const SE_DIR := Vector3(0.4472136, 0, 0.8944272)

var world
var blades: Node3D
var clementine
var pip
var lamb
var lamb_model: Node3D
var horses: Array = []
var golden_horse
var side           # side_content.gd (landmarks at sea)
var lamps: Array = []          # the 4 plaza lamp globes
var lamps_lit := {}            # lamp index -> lit tonight (Lamplighter quest)
var lou                        # Lamplighter Lou (night only)
var night_was := false
var t := 0.0


func build(w) -> void:
	world = w
	Toon.land(self, R + 8.0, R, -5.0, 1.0, SAND)
	Toon.land(self, R - 3.0, R - 8.0, 1.0, G, GRASS)
	_town()
	_harbor()
	_hills()
	_farms()
	_orchard()
	_stable()
	_shore_trees()
	_meadows()
	_people()
	_naval_yard()
	# perf (engine agent): merge the plain static decor parented straight to the
	# island (fences, roads, trees, hay, stalls...) into 1-2 meshes; lamps stay live
	preload("res://scripts/gfx_mesh.gd").bake_direct(self, lamps)
	# side landmarks out at sea (side_content.gd). Built now, parented next to
	# the world node (not inside it, so they don't count as small-island folk).
	side = SideScript.new()
	side.name = "SideContent"
	side.build(w)
	var host: Node = w.get_parent() if w.get_parent() != null else w
	host.add_child.call_deferred(side)


# ====================================================================== helpers

## A flat, non-colliding strip of road from a to b (local, y ignored).
func _road(a: Vector3, b: Vector3, wdt: float = 5.0, c: Color = COBBLE, y: float = G) -> void:
	var d := b - a
	d.y = 0.0
	var m := Toon.box(self, Vector3(wdt, 0.06, d.length() + wdt * 0.5), c, (a + b) * 0.5, Vector3.ZERO, false)
	m.position.y = y + 0.03
	m.rotation.y = atan2(d.x, d.z)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _collider(p: Node3D, pos: Vector3, size: Vector3, rot_y: float = 0.0) -> void:
	var b := StaticBody3D.new()
	b.position = pos
	b.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	p.add_child(b)


## Post-and-rail fence from a to b (local; y = ground height of a).
func _fence(a: Vector3, b: Vector3, h: float = 1.2, collide: bool = true, c: Color = FENCE) -> void:
	var d := b - a
	d.y = 0.0
	var ln := d.length()
	if ln < 0.1:
		return
	var yaw := atan2(d.x, d.z)
	var n := maxi(1, int(ceil(ln / 3.6)))
	for i in n + 1:
		var p := a + d * (float(i) / n)
		Toon.box(self, Vector3(0.22, h + 0.15, 0.22), c, Vector3(p.x, a.y + (h + 0.15) * 0.5, p.z))
	var mid := (a + b) * 0.5
	for ry in [h * 0.45, h * 0.9]:
		var r := Toon.box(self, Vector3(0.1, 0.16, ln), c, Vector3(mid.x, a.y + ry, mid.z))
		r.rotation.y = yaw
	if collide:
		_collider(self, Vector3(mid.x, a.y + h * 0.5, mid.z), Vector3(0.3, h, ln), yaw)


## A rectangular fenced pen; the gate gap (width `gate`) is centred on `gate_side`
## (0 = -z, 1 = +x, 2 = +z, 3 = -x).
func _pen(c: Vector3, size: Vector2, gate_side: int = 3, gate: float = 5.0, h: float = 1.2) -> void:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var y := c.y
	var corners := [Vector3(c.x - hx, y, c.z - hz), Vector3(c.x + hx, y, c.z - hz), Vector3(c.x + hx, y, c.z + hz), Vector3(c.x - hx, y, c.z + hz)]
	for s in 4:
		var a: Vector3 = corners[s]
		var b: Vector3 = corners[(s + 1) % 4]
		if s == gate_side:
			var mid := (a + b) * 0.5
			var dir := (b - a).normalized()
			_fence(a, mid - dir * gate * 0.5, h)
			_fence(mid + dir * gate * 0.5, b, h)
		else:
			_fence(a, b, h)


func tree(p: Vector3, h: float = 4.0, leaf: Color = Color("4fb848"), fruit: Color = Color(0, 0, 0, 0)) -> void:
	Toon.solid(self, Toon.cyl_mesh(0.28, 0.4, h, 8), Color("8a5a2b"), p + Vector3(0, h * 0.5, 0))
	Toon.ball(self, h * 0.42, leaf, p + Vector3(0, h + h * 0.2, 0), Vector3(1, 0.85, 1))
	Toon.ball(self, h * 0.3, leaf.lightened(0.1), p + Vector3(h * 0.25, h + h * 0.45, h * 0.1))
	if fruit.a > 0.0:
		for i in 5:
			var a := i * TAU / 5.0 + 0.4
			Toon.ball(self, 0.22, fruit, p + Vector3(cos(a) * h * 0.38, h + h * 0.05 + (i % 2) * 0.5, sin(a) * h * 0.38), Vector3.ONE, false)


func _hay(p: Vector3, rot_y: float = 0.0) -> void:
	Toon.solid(self, Toon.cyl_mesh(0.85, 0.85, 1.4, 12), Color("e8c45a"), p + Vector3(0, 0.85, 0), Vector3(90, rot_y, 0))


func _stall(p: Vector3, awning: Color, rot_y: float) -> void:
	var s := Node3D.new()
	s.position = p
	s.rotation_degrees.y = rot_y
	add_child(s)
	Toon.solid_box(s, Vector3(3.2, 1.0, 1.4), WOOD, Vector3(0, 0.5, 0))
	for sx in [-1.5, 1.5]:
		Toon.cyl(s, 0.07, 0.07, 2.6, DARKWOOD, Vector3(sx, 1.3, -0.6))
		Toon.cyl(s, 0.07, 0.07, 2.2, DARKWOOD, Vector3(sx, 1.1, 0.65))
	for i in 4:
		Toon.box(s, Vector3(0.8, 0.06, 1.8), awning if i % 2 == 0 else Color("fbf6ea"), Vector3(-1.2 + i * 0.8, 2.45, 0.0), Vector3(-14, 0, 0))
	var goods := [Color("e0453a"), Color("ffd23f"), Color("4fa83d"), Color("f28a1e")]
	for i in 5:
		Toon.ball(s, 0.22, goods[(i + int(rot_y)) % 4], Vector3(-1.1 + i * 0.55, 1.15, 0.1), Vector3.ONE, false)


static func look_yaw(from: Vector3, to: Vector3) -> float:
	var d := to - from
	return atan2(-d.x, -d.z)


# ====================================================================== town

func _town() -> void:
	var g := G
	Toon.cyl(self, 15, 15, 0.1, COBBLE, Vector3(0, g + 0.02, 0), Vector3.ZERO, false, 32)
	# central clock tower
	Toon.solid(self, Toon.cyl_mesh(3.2, 4.0, 16.0, 10), Color("e8dcc4"), Vector3(0, g + 8.0, 0))
	Toon.cyl(self, 0.0, 4.4, 4.0, Color("3f6fd9"), Vector3(0, g + 18.0, 0))
	var clock := Toon.cyl(self, 1.4, 1.4, 0.2, Color("fff7e0"), Vector3(0, g + 13.0, 3.3), Vector3(90, 0, 0))
	clock.material_override = Toon.mat(Color("fff7e0"), true, 0.4)
	Toon.box(self, Vector3(0.12, 1.0, 0.1), Color("161018"), Vector3(0, g + 13.4, 3.45), Vector3.ZERO, false)
	Toon.cyl(self, 0.05, 0.05, 2.0, DARKWOOD, Vector3(0, g + 21.0, 0))
	Toon.box(self, Vector3(1.2, 0.7, 0.05), Color("e0453a"), Vector3(0.6, g + 21.6, 0), Vector3.ZERO, false)
	# fountain
	Toon.solid(self, Toon.cyl_mesh(2.4, 2.6, 0.8, 16), Color("c9c3d6"), Vector3(9, g + 0.4, -9))
	Toon.cyl(self, 2.1, 2.1, 0.1, Color("5ac8e6"), Vector3(9, g + 0.75, -9), Vector3.ZERO, false)
	Toon.cyl(self, 0.3, 0.4, 2.2, Color("c9c3d6"), Vector3(9, g + 1.6, -9))
	# buildings (the original five)
	Toon.house(self, Vector3(16, g, 12), 8, 7, 4.5, Color("f7efdc"), Color("e0453a"), -40)
	Toon.sign_label(self, "Kettle's Everything Shop", Vector3(16, g + 8, 12), 46, Color("ffd23f"))
	Toon.house(self, Vector3(-20, g, 14), 6, 6, 4, Color("f2e1c4"), Color("3f6fd9"), 30)
	Toon.house(self, Vector3(22, g, -14), 6, 5, 4, Color("f6d9b8"), Color("4fa83d"), -120)
	Toon.house(self, Vector3(-6, g, 26), 5, 5, 3.5, Color("f7efdc"), Color("f28a1e"), 10)
	Toon.house(self, Vector3(4, g, -28), 7, 5, 4, Color("e8dcc4"), Color("8e5bb5"), 180)
	# more town: a ring of homes around the plaza
	Toon.house(self, Vector3(30, g, 4), 6, 6, 4.5, Color("f2e1c4"), Color("d94848"), -90)
	Toon.house(self, Vector3(-28, g, -24), 7, 6, 4, Color("f6d9b8"), Color("3f6fd9"), 45)
	Toon.house(self, Vector3(20, g, 30), 6, 5, 3.8, Color("e8dcc4"), Color("4fa83d"), -150)
	# Zola's tent
	Toon.solid(self, Toon.cyl_mesh(0.2, 4.0, 4.5, 8), Color("8e5bb5"), Vector3(-16, g + 2.25, -14))
	Toon.cyl(self, 0.0, 0.5, 1.2, Color("ffd23f"), Vector3(-16, g + 5.0, -14))
	# market stalls around the plaza
	_stall(Vector3(-11, g, 6), Color("e0453a"), 90)
	_stall(Vector3(11, g, 2), Color("3f6fd9"), -90)
	_stall(Vector3(-7, g, -16), Color("4fa83d"), 20)
	for p in [Vector3(-3, g, 18), Vector3(3, g, 18), Vector3(-24, g, 4), Vector3(26, g, -3), Vector3(12, g, 20)]:
		PropsScript.crate(self, p, "random", true)
	# lamp posts
	for p in [Vector3(14, g, -2), Vector3(-14, g, -3), Vector3(5, g, 15), Vector3(-6, g, -15)]:
		Toon.cyl(self, 0.09, 0.12, 3.2, Color("3b3b4a"), p + Vector3(0, 1.6, 0))
		var l := Toon.ball(self, 0.28, Color("ffe9a8"), p + Vector3(0, 3.35, 0))
		l.material_override = Toon.mat(Color("ffe9a8"), true, 0.8)
		var li := len(lamps)
		lamps.append(l)
		var sp = SideScript.Spot.new()
		sp.prompt = "Light the lamp"
		sp.interact_radius = 2.2
		sp.position = p
		sp.on_use = _light_lamp.bind(li)
		sp.can = func(): return SideScript.is_night() and Game.flag("sq_lamplighter") and not Game.flag("sq_lamplighter_done") and not lamps_lit.get(li, false)
		add_child(sp)
	# roads out of town: west to the harbor, north to the hills, east to the
	# farms, south-east to the stables
	_road(Vector3(-15, 0, 4), Vector3(-116, 0, WEST_DOCK_Z), 6.0)
	_road(Vector3(0, 0, -15), Vector3(2, 0, -44), 5.0, DIRT)
	_road(Vector3(15, 0, -4), Vector3(56, 0, -6), 5.0, DIRT)
	_road(Vector3(56, 0, -6), Vector3(78, 0, 18), 4.5, DIRT)
	_road(Vector3(8, 0, 14), Vector3(30, 0, 60), 5.0, DIRT)
	_road(Vector3(30, 0, 60), Vector3(SE_DIR.x * 116, 0, SE_DIR.z * 116), 6.0, DIRT)
	Toon.sign_label(self, "Windmere", Vector3(0, g + 25, 0), 96, Color("ffd23f"))
	PropsScript.signpost(self, Vector3(-17, g, 7.5), "Signpost", [
		"WEST: Harbor & Dulcie's Dock (boats to Gullhaven)",
		"NORTH: Windmill Hill, Lookout Hill, the Terraces",
		"EAST: Farms. Mind the goats.",
		"SOUTH-EAST: Clementine's Stables & the Stable Dock (Hoofbeat Isle!)",
	], 90)


# ====================================================================== harbor

func _harbor() -> void:
	var g := G
	Toon.house(self, Vector3(-62, g, -12), 9, 7, 5, Color("e8dcc4"), Color("8a5a2b"), 0)
	Toon.sign_label(self, "Fish Market", Vector3(-62, g + 8.5, -12), 46, Color("9ad7f5"))
	Toon.house(self, Vector3(-84, g, 18), 7, 6, 4.2, Color("f7efdc"), Color("3f6fd9"), 180)
	Toon.house(self, Vector3(-98, g, -14), 6, 6, 4, Color("f2e1c4"), Color("e0453a"), 0)
	Toon.house(self, Vector3(-44, g, 20), 6, 5, 4, Color("f6d9b8"), Color("f28a1e"), 180)
	_stall(Vector3(-74, g, -4), Color("5ac8e6"), 0)
	_stall(Vector3(-52, g, 10), Color("ffd23f"), 180)
	for p in [Vector3(-104, g, 10), Vector3(-106, g, 12), Vector3(-90, g, -4), Vector3(-66, g, 10)]:
		PropsScript.crate(self, p, "random")
	# nets drying on poles
	for i in 3:
		var p := Vector3(-80 + i * 4.0, g, -24)
		Toon.cyl(self, 0.08, 0.1, 2.6, DARKWOOD, p + Vector3(0, 1.3, 0))
	Toon.box(self, Vector3(8.4, 1.6, 0.05), Color("cfc6a8"), Vector3(-76, g + 1.7, -24), Vector3.ZERO, false)
	# THE west dock: wide enough to ride a horse to the end where Crankshaw moors
	_dock(Vector3(-115, 0, WEST_DOCK_Z), Vector3(-1, 0, 0), 37.0, 8.0)
	Toon.sign_label(self, "Dulcie's Dock", Vector3(-124, 4.5, WEST_DOCK_Z + 3.0), 52, Color("fff7e0"))
	# south-east "Stable Dock" toward Hoofbeat Isle
	_dock(SE_DIR * 115.0, SE_DIR, 36.0, 8.0)
	Toon.sign_label(self, "Stable Dock  (Hoofbeat Isle ->)", SE_DIR * 124.0 + Vector3(0, 4.5, 0), 48, Color("ffd23f"))
	# a small north-east fishing jetty
	var ne := Vector3(0.7071, 0, -0.7071)
	_dock(ne * 116.0, ne, 22.0, 5.0)


## Dock planks (top at y = 1.0) starting at `start` and running `len` along `dir`.
func _dock(start: Vector3, dir: Vector3, ln: float, wdt: float) -> void:
	var yaw := rad_to_deg(atan2(dir.x, dir.z))
	var mid := start + dir * ln * 0.5
	Toon.solid_box(self, Vector3(wdt, 0.4, ln), WOOD, Vector3(mid.x, 0.8, mid.z), Vector3(0, yaw, 0))
	var side := dir.cross(Vector3.UP)
	var k := 6.0
	while k < ln:
		for s in [-1.0, 1.0]:
			var p: Vector3 = start + dir * k + side * (wdt * 0.5 - 0.3) * s
			Toon.cyl(self, 0.2, 0.22, 4.4, DARKWOOD, Vector3(p.x, -1.2, p.z))
		k += 5.0
	# bollards at the end
	for s in [-1.0, 1.0]:
		var p: Vector3 = start + dir * (ln - 1.0) + side * (wdt * 0.5 - 0.6) * s
		Toon.cyl(self, 0.22, 0.26, 0.7, Color("3b3b4a"), Vector3(p.x, 1.35, p.z))


## Barnacle's Naval Yard (naval_yard.gd): Crankshaw's upgrade shop, on the
## west shore just south of Dulcie's Dock.
var naval_yard: Node3D


func _naval_yard() -> void:
	naval_yard = load("res://scripts/naval_yard.gd").new()
	naval_yard.name = "NavalYard"
	naval_yard.position = Vector3(-112, 0, 30)
	add_child(naval_yard)
	naval_yard.build()


## Where the boat should wait at the west dock (global).
func boat_moor() -> Vector3:
	return to_global(Vector3(-149, 0, WEST_DOCK_Z - 7.5))


## A spot near the end of the west dock to stand on (global).
func dock_point() -> Vector3:
	return to_global(Vector3(-142, 1.5, WEST_DOCK_Z))


# ====================================================================== hills

func _hills() -> void:
	var g := G
	# windmill hill: gentle slopes all round (about 27 degrees)
	Toon.land(self, 30, 18, g - 0.5, HILL_A_TOP, GRASS, HILL_A.x, HILL_A.z)
	_road(Vector3(2, 0, -44), Vector3(4, 0, -50), 5.0, DIRT)
	Toon.ramp(self, Vector3(4, g + 0.05, -46.5), Vector3(5, HILL_A_TOP + 0.02, -57.5), 4.5, DIRT, 0.4)
	_windmill(HILL_A + Vector3(0, HILL_A_TOP, -4))
	# Lookout Hill: the tallest point, about 37 degree slopes, with a gazebo
	Toon.land(self, 30, 10, g - 0.5, LOOKOUT_TOP, GRASS, LOOKOUT.x, LOOKOUT.z)
	# a saddle connecting it to windmill hill
	Toon.land(self, 16, 9, g - 0.5, g + 5.0, GRASS, -18, -74)
	# a switchback path up the lookout
	var p0 := LOOKOUT + Vector3(16.0, g + 3.8, 9.0)
	var p1 := LOOKOUT + Vector3(6.5, LOOKOUT_TOP + 0.02, 6.5)
	Toon.ramp(self, LOOKOUT + Vector3(23.0, g + 0.02, 14.0), p0, 3.5, DIRT, 0.4)
	Toon.ramp(self, p0, p1, 3.5, DIRT, 0.4)
	_gazebo(LOOKOUT + Vector3(0, LOOKOUT_TOP, 0))
	PropsScript.signpost(self, LOOKOUT + Vector3(3.5, LOOKOUT_TOP, 5.5), "Lookout Hill", [
		"LOOKOUT HILL. Highest point in Windmere.",
		"On a clear day you can see Gullhaven, Hoofbeat Isle, and Gerald.",
		"(Gerald is not visible from here. We just like to think he is.)",
	], 30)
	# terraces: three stepped tiers with vines (each riser about 38 degrees)
	var tiers := [[30.0, 25.5, g - 0.5, g + 3.0], [22.0, 17.5, g + 2.5, g + 6.0], [14.0, 9.5, g + 5.5, g + 9.0]]
	for ti in tiers.size():
		var tr: Array = tiers[ti]
		Toon.land(self, tr[0], tr[1], tr[2], tr[3], GRASS.darkened(0.04 * ti), TERRACE.x, TERRACE.z)
		var ring_r: float = float(tr[1]) - 2.5
		var cnt := 14 - ti * 4
		for i in cnt:
			var a := i * TAU / cnt
			Toon.ball(self, 0.55, Color("3f8f3a"), TERRACE + Vector3(cos(a) * ring_r, float(tr[3]) + 0.45, sin(a) * ring_r), Vector3(1, 0.8, 1))
			if i % 2 == 0:
				Toon.ball(self, 0.16, Color("8e5bb5"), TERRACE + Vector3(cos(a) * ring_r, float(tr[3]) + 0.5, sin(a) * ring_r) + Vector3(0.3, 0.1, 0.3), Vector3.ONE, false)
	tree(TERRACE + Vector3(0, g + 9.0, 0), 4.5, Color("ff9ec4"))
	Toon.solid_box(self, Vector3(2.4, 0.5, 0.7), WOOD, TERRACE + Vector3(0, g + 9.25, 3.0))
	# a few smaller rolling hills
	Toon.land(self, 22, 11, g - 0.5, g + 4.5, GRASS, -82, -48)
	Toon.land(self, 18, 8, g - 0.5, g + 3.5, GRASS, -70, 66)
	Toon.land(self, 16, 7, g - 0.5, g + 3.0, GRASS, 95, 62)
	tree(Vector3(-82, g + 4.5, -48), 4.8)
	tree(Vector3(-70, g + 3.5, 66), 4.2, Color("3fa34a"))


func _windmill(c: Vector3) -> void:
	Toon.solid(self, Toon.cyl_mesh(2.6, 3.6, 10.0, 10), Color("f4efe2"), c + Vector3(0, 5.0, 0))
	Toon.cyl(self, 0.0, 3.4, 3.2, Color("d94848"), c + Vector3(0, 11.6, 0))
	Toon.box(self, Vector3(1.3, 2.2, 0.2), Color("5b3a22"), c + Vector3(0, 1.1, 3.35), Vector3(-6, 0, 0))
	Toon.box(self, Vector3(0.9, 0.9, 0.1), Color("9ad7f5"), c + Vector3(0, 6.0, 3.0), Vector3(-6, 0, 0))
	blades = Node3D.new()
	blades.position = c + Vector3(0, 9.0, 3.4)
	add_child(blades)
	Toon.cyl(blades, 0.4, 0.4, 0.7, DARKWOOD, Vector3.ZERO, Vector3(90, 0, 0))
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		blades.add_child(arm)
		Toon.box(arm, Vector3(0.3, 6.5, 0.15), DARKWOOD, Vector3(0, 3.3, 0.3))
		Toon.box(arm, Vector3(1.4, 4.6, 0.06), Color("fbf6ea"), Vector3(0.75, 4.0, 0.32))
	# a little balcony on the back of the windmill: a secret for climbers
	Toon.solid_box(self, Vector3(3.0, 0.3, 1.8), DARKWOOD, c + Vector3(0, 7.0, -3.6))
	for x in [-1.4, 1.4]:
		Toon.cyl(self, 0.05, 0.05, 0.9, DARKWOOD, c + Vector3(x, 7.6, -4.4))
	Toon.box(self, Vector3(3.0, 0.08, 0.08), DARKWOOD, c + Vector3(0, 8.0, -4.4), Vector3.ZERO, false)
	var wc = SideScript.SideChest.new()
	wc.id = "wm_windmill_ledge"
	wc.on_open = _windmill_chest
	wc.position = c + Vector3(0.6, 7.15, -3.4)
	wc.rotation_degrees.y = 180
	wc.name = "WindmillChest"
	add_child(wc)


func _gazebo(c: Vector3) -> void:
	Toon.cyl(self, 4.2, 4.2, 0.3, Color("e8dcc4"), c + Vector3(0, 0.15, 0), Vector3.ZERO, true, 10)
	for i in 6:
		var a := i * TAU / 6.0
		Toon.solid(self, Toon.cyl_mesh(0.16, 0.18, 3.6, 8), FENCE, c + Vector3(cos(a) * 3.6, 1.9, sin(a) * 3.6))
	# solid roof: the camera boom stops at it instead of ending up inside the outline hull (black screen)
	Toon.solid(self, Toon.cyl_mesh(0.0, 4.8, 2.0, 6), Color("3f6fd9"), c + Vector3(0, 4.7, 0))
	Toon.ball(self, 0.3, Color("ffd23f"), c + Vector3(0, 5.8, 0))
	# a coin-op telescope that's just for show
	Toon.cyl(self, 0.08, 0.1, 1.2, Color("3b3b4a"), c + Vector3(2.2, 0.9, -1.6))
	Toon.cyl(self, 0.16, 0.2, 0.9, Color("c9a23a"), c + Vector3(2.2, 1.6, -1.6), Vector3(70, 30, 0))
	Toon.solid_box(self, Vector3(2.0, 0.45, 0.6), WOOD, c + Vector3(-1.8, 0.6, -1.4), Vector3(0, 30, 0))


# ====================================================================== farms

func _farms() -> void:
	var g := G
	# farmhouse
	Toon.house(self, Vector3(60, g, -26), 8, 7, 4.5, Color("fbf6ea"), Color("d94848"), 180)
	# big red barn + silo
	var barn := Node3D.new()
	barn.position = Vector3(90, g, 24)
	barn.rotation_degrees.y = -90
	add_child(barn)
	Toon.solid_box(barn, Vector3(14, 7, 11), Color("c8402f"), Vector3(0, 3.5, 0))
	Toon.solid(barn, Toon.prism_mesh(Vector3(15, 4.0, 12)), Color("6b4423"), Vector3(0, 9.0, 0))
	Toon.box(barn, Vector3(5, 5, 0.15), Color("fbf6ea"), Vector3(0, 2.5, 5.55), Vector3.ZERO, false)
	Toon.box(barn, Vector3(4.6, 4.6, 0.12), Color("a8322a"), Vector3(0, 2.5, 5.6), Vector3.ZERO, false)
	for s in [-1.0, 1.0]:
		Toon.box(barn, Vector3(0.25, 6.4, 0.1), Color("fbf6ea"), Vector3(0, 2.5, 5.7), Vector3(0, 0, 45 * s), false)
	Toon.box(barn, Vector3(1.6, 1.4, 0.15), Color("fbf6ea"), Vector3(0, 7.6, 5.55), Vector3.ZERO, false)
	Toon.solid(self, Toon.cyl_mesh(2.6, 2.6, 12.0, 14), Color("c9c3d6"), Vector3(98, g + 6.0, 36))
	Toon.ball(self, 2.6, Color("8a8f99"), Vector3(98, g + 12.0, 36), Vector3(1, 0.6, 1))
	Toon.sign_label(self, "Oats Family Farm", Vector3(90, g + 13.5, 24), 50, Color("fff7e0"))
	# haystacks: round bales and a big pile you can climb
	for i in 5:
		_hay(Vector3(76 + (i % 3) * 2.2, g, 34 + (i / 3) * 2.4), 0)
	Toon.solid(self, Toon.cyl_mesh(0.8, 3.0, 3.0, 10), Color("e8c45a"), Vector3(70, g + 1.5, 40))
	# wheat field (east) and a veggie patch (north-east)
	_field(Vector3(72, g, 6), Vector2(22, 14), Color("e8c45a"), Color("d9a83a"))
	_field(Vector3(96, g, -12), Vector2(16, 14), Color("4fa83d"), Color("e0453a"))
	_fence(Vector3(60.5, g, -1.5), Vector3(83.5, g, -1.5), 1.0, false, Color("c9a26b"))
	_fence(Vector3(83.5, g, -1.5), Vector3(83.5, g, 13.5), 1.0, false, Color("c9a26b"))
	# a scarecrow (Crowley's cousin, apparently)
	Toon.cyl(self, 0.08, 0.08, 3.0, DARKWOOD, Vector3(72, g + 1.5, 6))
	Toon.box(self, Vector3(2.2, 0.1, 0.1), DARKWOOD, Vector3(72, g + 2.3, 6), Vector3.ZERO, false)
	Toon.ball(self, 0.4, Color("e8cf7a"), Vector3(72, g + 3.1, 6))
	Toon.cyl(self, 0.55, 0.55, 0.05, Color("e8cf7a"), Vector3(72, g + 3.4, 6))
	Toon.box(self, Vector3(0.9, 1.0, 0.4), Color("6b8a3b"), Vector3(72, g + 2.2, 6), Vector3.ZERO, false)
	# sheep & goat pens, gates left open for wandering critters
	_pen(PEN + Vector3(0, g, 0), Vector2(26, 14), 3, 5.0)
	_fence(PEN + Vector3(0, g, -7), PEN + Vector3(0, g, 3), 1.2)
	Toon.sign_label(self, "Sheep  |  Goats", PEN + Vector3(0, g + 3.0, 7.5), 44, Color("fff7e0"))
	Toon.solid_box(self, Vector3(3.0, 0.6, 0.9), Color("8a8f99"), PEN + Vector3(-6, g + 0.3, -4))
	Toon.box(self, Vector3(2.7, 0.06, 0.7), Color("5ac8e6"), PEN + Vector3(-6, g + 0.62, -4), Vector3.ZERO, false)
	# a little lean-to shed for the goats, which they climb on, obviously
	Toon.solid_box(self, Vector3(5, 2.4, 4), WOOD, PEN + Vector3(8, g + 1.2, -3))
	Toon.solid_box(self, Vector3(5.6, 0.3, 4.6), Color("8a5a2b"), PEN + Vector3(8, g + 2.55, -3), Vector3(0, 0, 8))
	# Lambert's home and Pip's stool
	Toon.solid_box(self, Vector3(0.8, 0.5, 0.8), WOOD, PEN + Vector3(-15, g + 0.25, 3))


func _field(c: Vector3, size: Vector2, crop: Color, accent: Color) -> void:
	var soil := Toon.box(self, Vector3(size.x, 0.08, size.y), Color("8a5a2b"), c + Vector3(0, 0.04, 0), Vector3.ZERO, false)
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rows := int(size.y / 2.0)
	for i in rows:
		var z := -size.y * 0.5 + 1.0 + i * 2.0
		Toon.box(self, Vector3(size.x - 1.0, 0.7, 0.8), crop, c + Vector3(0, 0.4, z), Vector3.ZERO, false)
		if accent != crop:
			for k in 4:
				Toon.ball(self, 0.22, accent, c + Vector3(-size.x * 0.4 + k * size.x * 0.27, 0.8, z), Vector3.ONE, false)


# ====================================================================== orchard

func _orchard() -> void:
	var g := G
	var fruits := [Color("e0453a"), Color("f28a1e"), Color("ffd23f")]
	for ix in 3:
		for iz in 3:
			var p := Vector3(-8 + ix * 7.5, g, 50 + iz * 7.5)
			tree(p, 3.6 + (ix + iz) % 2 * 0.6, Color("4fb848"), fruits[(ix + iz) % 3])
	# Bea's beehives
	for i in 4:
		var p := Vector3(-24 + i * 2.6, g, 58)
		Toon.solid_box(self, Vector3(1.2, 1.4, 1.2), Color("fbf6ea"), p + Vector3(0, 0.7, 0))
		Toon.box(self, Vector3(1.4, 0.2, 1.4), Color("ffd23f"), p + Vector3(0, 1.5, 0))
	Toon.sign_label(self, "Bea's Bees  (they bite. emotionally.)", Vector3(-20, g + 4.0, 58), 40, Color("ffd23f"))


# ====================================================================== stable

func _stable() -> void:
	var g := G
	var s := Node3D.new()
	s.position = STABLE + Vector3(0, g, 0)
	add_child(s)
	var wall := Color("f2e1c4")
	var roof := Color("2b6b8a")
	var w := 26.0
	var d := 10.0
	var h := 5.0
	# back + side walls, open front facing north toward the paddock (-z)
	Toon.solid_box(s, Vector3(w, h, 0.6), wall, Vector3(0, h * 0.5, d * 0.5))
	for sx in [-1.0, 1.0]:
		Toon.solid_box(s, Vector3(0.6, h, d), wall, Vector3(sx * w * 0.5, h * 0.5, 0))
	Toon.solid(s, Toon.prism_mesh(Vector3(w + 1.2, 2.8, d + 1.6)), roof, Vector3(0, h + 1.4, 0))
	Toon.box(s, Vector3(w + 1.0, 0.3, 0.3), roof.darkened(0.3), Vector3(0, h + 0.05, -d * 0.5 - 0.6), Vector3.ZERO, false)
	# front posts, and stall dividers with half-doors
	var stalls := 5
	for i in stalls + 1:
		var x := -w * 0.5 + i * (w / stalls)
		Toon.solid_box(s, Vector3(0.4, h, 0.4), DARKWOOD, Vector3(x, h * 0.5, -d * 0.5 + 0.2))
		if i > 0 and i < stalls:
			Toon.solid_box(s, Vector3(0.25, 2.2, d - 1.5), WOOD, Vector3(x, 1.1, 0.4))
	for i in stalls:
		var cx := -w * 0.5 + (i + 0.5) * (w / stalls)
		Toon.box(s, Vector3(2.0, 0.25, 0.8), Color("e8c45a"), Vector3(cx, 0.15, d * 0.5 - 1.2), Vector3.ZERO, false)
		var plate := Toon.sign_label(s, ["BISCUIT", "DUCHESS", "SNUGGLES", "MARMY", "VIP"][i], Vector3(cx, h - 0.6, -d * 0.5 - 0.1), 32, Color("fff7e0"))
		plate.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		plate.rotation.y = PI
	Toon.sign_label(self, "Clementine's Stables", STABLE + Vector3(0, g + h + 4.2, 0), 62, Color("ffd23f"))
	# a horse weathervane on the ridge
	Toon.cyl(s, 0.05, 0.05, 1.6, Color("3b3b4a"), Vector3(0, h + 3.4, 0))
	Toon.box(s, Vector3(0.1, 0.5, 1.2), Color("c9a23a"), Vector3(0, h + 4.2, 0), Vector3.ZERO, false)
	Toon.box(s, Vector3(0.1, 0.5, 0.4), Color("c9a23a"), Vector3(0, h + 4.5, 0.6), Vector3(-40, 0, 0), false)
	# trough, saddle rack, hay
	Toon.solid_box(self, Vector3(3.2, 0.7, 1.0), WOOD, STABLE + Vector3(-8, g + 0.35, -9))
	Toon.box(self, Vector3(2.9, 0.06, 0.8), Color("5ac8e6"), STABLE + Vector3(-8, g + 0.72, -9), Vector3.ZERO, false)
	Toon.solid_box(self, Vector3(2.0, 0.2, 0.3), DARKWOOD, STABLE + Vector3(10, g + 1.3, -7))
	for i in 3:
		Toon.box(self, Vector3(0.6, 0.35, 0.7), [Color("e0453a"), Color("3f6fd9"), Color("8e5bb5")][i], STABLE + Vector3(9.4 + i * 0.6, g + 1.55, -7), Vector3.ZERO, false)
	for i in 3:
		_hay(STABLE + Vector3(-15 + i * 0.1, g, -2 + i * 2.0), 90)
	# the paddock: post-and-rail fence with a wide gate facing the stable
	_pen(PADDOCK + Vector3(0, g, 0), PADDOCK_SIZE, 3, 7.0, 1.3)
	Toon.sign_label(self, "Paddock: Geniuses at Work", PADDOCK + Vector3(-PADDOCK_SIZE.x * 0.5, g + 3.2, -6), 40, Color("fff7e0"))
	# jump poles inside the paddock for practice
	for p in [PADDOCK + Vector3(-4, g, -4), PADDOCK + Vector3(8, g, 5)]:
		for sx in [-1.5, 1.5]:
			Toon.box(self, Vector3(0.2, 1.2, 0.2), Color("e0453a"), p + Vector3(sx, 0.6, 0))
		Toon.box(self, Vector3(3.2, 0.14, 0.14), FENCE, p + Vector3(0, 0.7, 0))
		_collider(self, p + Vector3(0, 0.4, 0), Vector3(3.0, 0.8, 0.3))
	_spawn_horses()


## Clementine's babies. Official name -> her nickname for them.
const HORSES := [
	["Biscuit", "the Crumb Professor", {"coat": Color("d9a35a"), "mane": Color("fff2d0"), "blaze": true, "saddle": Color("e0453a")}],
	["Duchess Pickles", "Her Royal Picklyness", {"coat": Color("c9c9cf"), "mane": Color("6a6a78"), "spots": Color("8a8a96"), "saddle": Color("8e5bb5")}],
	["Thunderhoof", "Mister Snuggles", {"coat": Color("2a2430"), "mane": Color("111016"), "socks": Color("fbf6ea"), "size": 1.18, "saddle": Color("3f6fd9")}],
	["Marmalade", "Marmy-Pie", {"coat": Color("c8642a"), "mane": Color("f5d9a8"), "socks": Color("f5d9a8"), "blaze": true, "saddle": Color("4fa83d")}],
	["Sprout", "Little Bean", {"coat": Color("fbf6ea"), "mane": Color("8a5a2b"), "spots": Color("8a5a2b"), "size": 0.8, "saddle": Color("ffd23f")}],
	["Admiral Waffles", "the Waffle Admiral", {"coat": Color("7a4a2a"), "mane": Color("1d140e"), "socks": Color("1d140e"), "saddle": Color("2b4a8a")}],
]
const GOLDEN_LOOK := {"coat": Color("f2c230"), "mane": Color("fff7e0"), "socks": Color("fff7e0"), "blaze": true, "saddle": Color("e0453a"), "fancy": true, "size": 1.05}


static func horse_look(i: int) -> Dictionary:
	var hl: Array = HORSES[i]
	var lk: Dictionary = hl[2]
	return lk


func _spawn_horses() -> void:
	var g := G
	var spots := [Vector3(-10, 0, -6), Vector3(0, 0, -7), Vector3(10, 0, -4), Vector3(-8, 0, 6), Vector3(4, 0, 7)]
	for i in 5:
		var p: Vector3 = PADDOCK + spots[i] + Vector3(0, g, 0)
		var h := HorseScript.spawn(self, p, horse_look(i), str(HORSES[i][0]))
		h.rotation.y = randf() * TAU
		horses.append(h)
	# Admiral Waffles waits saddled by the stable, ready to ride
	var aw := HorseScript.spawn(self, STABLE + Vector3(6, g, -9), horse_look(5), str(HORSES[5][0]))
	aw.rotation.y = PI * 0.5
	horses.append(aw)
	if Game.flag("hb_gold"):
		spawn_golden()


## The golden horse you won on Hoofbeat Isle lives in the VIP stall.
func spawn_golden() -> void:
	if golden_horse != null and is_instance_valid(golden_horse):
		return
	golden_horse = HorseScript.spawn(self, STABLE + Vector3(10.4, G, -1.5), GOLDEN_LOOK, "Sunny Goldbottom")
	golden_horse.rotation.y = PI


# ====================================================================== scenery

func _shore_trees() -> void:
	for i in 26:
		var a := i * TAU / 26.0 + 0.1
		# keep the docks and the stable-dock road clear
		var dir := Vector3(cos(a), 0, sin(a))
		if dir.dot(Vector3(-1, 0, 0)) > 0.97 or dir.dot(SE_DIR) > 0.97 or dir.dot(Vector3(0.7071, 0, -0.7071)) > 0.98:
			continue
		Toon.palm(self, dir * (R - 6.0) + Vector3(0, 1.0, 0), randf_range(5.0, 7.5))
	for p in [Vector3(30, G, 20), Vector3(-34, G, -10), Vector3(38, G, -36), Vector3(-36, G, 36), Vector3(-100, G, 40), Vector3(-104, G, -36)]:
		Toon.palm(self, p, randf_range(5.0, 7.0))
	for p in [Vector3(-60, G, -40), Vector3(-50, G, 46), Vector3(-90, G, 56), Vector3(62, G, 30), Vector3(110, G, 10), Vector3(-30, G, 100), Vector3(70, G, 92)]:
		tree(p, randf_range(3.6, 5.0), Color("4fb848").darkened(randf_range(0.0, 0.15)))
	for i in 10:
		var a := randf() * TAU
		Toon.rock(self, Vector3(cos(a) * (R + 2.0), 0.6, sin(a) * (R + 2.0)), randf_range(1.4, 2.6), Color("8d8a99"))


func _meadows() -> void:
	var g := G
	Grass.patch(self, Vector3(-58, g, 62), 13.0, 34)
	Grass.patch(self, Vector3(-34, g, 88), 10.0, 24)
	Grass.patch(self, Vector3(-88, g, 30), 9.0, 18)
	Grass.patch(self, Vector3(40, g, -48), 8.0, 16)
	Grass.patch(self, Vector3(PADDOCK.x + 24, g, PADDOCK.z + 22), 8.0, 18)
	Grass.patch(self, Vector3(-82, g + 4.5, -48), 7.0, 12)
	Grass.patch(self, HILL_A + Vector3(-10, HILL_A_TOP, 8), 6.0, 12)
	Grass.patch(self, Vector3(105, g, 40), 7.0, 14)


# ====================================================================== people

func _people() -> void:
	var g := G
	var w = world
	w.dulcie = w._npc(self, "Harbormaster Dulcie", {"skin": Color("7a4a2e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("1d140e"), "hair_style": "long", "hat": "captain", "hat_color": Color("f7f3ea"), "scale": 1.15}, Vector3(-121, 1.0, WEST_DOCK_Z - 1.5), Callable(w, "_talk_dulcie"))
	w.dulcie.important = not Game.flag("met_dulcie")
	w.dulcie.rotation.y = -PI * 0.5
	w.shop_npc = w._npc(self, "Mama Kettle", {"skin": Color("f2c6a0"), "shirt": Color("e0453a"), "pants": Color("5a4a6b"), "hair": Color("c9c3d6"), "hair_style": "bun", "apron": Color("ffffff"), "wide": 1.35}, Vector3(13.5, g, 16.5), Callable(w, "_talk_shop"))
	w._npc(self, "Felix the Bard", {"skin": Color("f5d0b0"), "shirt": Color("4fa83d"), "pants": Color("8a5a2b"), "hair": Color("f2c230"), "hair_style": "short", "hat": "straw"}, Vector3(4, g, 8), Callable(w, "_talk_felix"))
	w._npc(self, "Madame Zola", {"skin": Color("c98b5e"), "shirt": Color("5b3a7a"), "pants": Color("2b1d3a"), "hair": Color("161018"), "hair_style": "long", "hat": "wizard", "hat_color": Color("8e5bb5"), "glasses": true}, Vector3(-12, g, -10), Callable(w, "_talk_zola"))
	w._npc(self, "Toby", {"skin": Color("8d5a3b"), "shirt": Color("f28a1e"), "pants": Color("3b5f8a"), "hair": Color("1d140e"), "hair_style": "short", "scale": 0.72}, Vector3(7, g, -6), Callable(w, "_talk_toby"))
	PropsScript.signpost(self, Vector3(-112, g, WEST_DOCK_Z - 5.0), "Notice board", [
		"WINDMERE NOTICE BOARD",
		"LOST: one (1) parrot. Answers to 'Admiral'. Does NOT answer to 'Admiral'.",
		"{Cur} wanted! Kettle's Everything Shop pays in... goods. Kettle's sells goods.",
		"Have you seen the GLOAMWING? Do NOT approach. Do NOT feed. Do NOT try to ride it, Gerald.",
		"HORSES are NOT boats. Please stop asking Dulcie to moor them. -- Mgmt",
	], 90)
	PropsScript.signpost(self, Vector3(-17, g, -3.5), "Rumour board", [
		"RUMOURS (pinned up by Felix, mostly true)",
		"South: the Glimmer Point light went out. Keeper Wick is grumpy about it.",
		"North-east: a stone needle called the Sentinel Spire. A mountaineer camps at the foot.",
		"South-west: the Hollow Crag hums at night. North: a hermit lives in a cliff on Driftwood Key.",
		"Far west: an old aqueduct. Far east: cliffs with a door for boats. Near Spike Sands: stacks you can hop.",
		"Glowing rings at sea? Sail over them. Ask any boat. Not Crankshaw. He'll complain.",
		"South-west, past Bottle Beach: rings of reef rocks with one way in. A boat-sized puzzle.",
		"Lamplighter Lou does the plaza lamps at night. His ladder's broken. Be nice to Lou.",
	], 90)
	# --- the pastoral folk
	clementine = w._npc(self, "Clementine", {"skin": Color("f5d0b0"), "shirt": Color("e86a9a"), "pants": Color("3b5f8a"), "hair": Color("d97a3b"), "hair_style": "long", "hat": "straw", "apron": Color("fbf6ea")}, STABLE + Vector3(0, g, -8.5), talk_clementine)
	clementine.important = not Game.flag("met_clementine")
	w._npc(self, "Farmer Oats", {"skin": Color("e8b896"), "shirt": Color("c8402f"), "pants": Color("3b5f8a"), "hair": Color("c9c3d6"), "beard": Color("e8e2d0"), "hat": "straw", "wide": 1.25}, Vector3(66, g, 1.5), talk_oats)
	w._npc(self, "Bea the Beekeeper", {"skin": Color("8d5a3b"), "shirt": Color("ffd23f"), "pants": Color("fbf6ea"), "hair": Color("1d140e"), "hair_style": "bun", "hat": "fisher", "hat_color": Color("fbf6ea"), "glasses": true}, Vector3(-19, g, 61.5), talk_bea)
	pip = w._npc(self, "Pip the Shepherd", {"skin": Color("f2c6a0"), "shirt": Color("4fa83d"), "pants": Color("8a5a2b"), "hair": Color("f2c230"), "hair_style": "spiky", "scale": 0.75}, PEN + Vector3(-15, g + 0.5, 3), talk_pip)
	pip.important = not Game.flag("wm_lamb_done")
	lou = w._npc(self, "Lamplighter Lou", {"skin": Color("e8b896"), "shirt": Color("3b3b4a"), "pants": Color("2b2f45"), "hair": Color("c9c3d6"), "beard": Color("c9c3d6"), "hat": "fisher", "hat_color": Color("2b2f45"), "scale": 0.95}, Vector3(8, g, -5), talk_lou)
	lou.important = not Game.flag("sq_lamplighter_done")
	lou.visible = false
	_spawn_lamb()


func _spawn_lamb() -> void:
	var home := PEN + Vector3(-11, G, 4)
	var hill := LOOKOUT + Vector3(-3.0, LOOKOUT_TOP, 2.5)
	var where := home if Game.flag("wm_lamb_found") else hill
	lamb_model = Node3D.new()
	lamb_model.position = where
	add_child(lamb_model)
	Toon.ball(lamb_model, 0.55, Color("fbf6ea"), Vector3(0, 0.75, 0), Vector3(1.0, 0.85, 1.3))
	Toon.ball(lamb_model, 0.28, Color("2b1d16"), Vector3(0, 1.05, 0.7))
	for sx in [-0.25, 0.25]:
		for sz in [-0.35, 0.35]:
			Toon.cyl(lamb_model, 0.06, 0.06, 0.5, Color("2b1d16"), Vector3(sx, 0.25, sz))
	lamb = NPCScript.new()
	lamb.npc_name = "Lambert"
	lamb.look = {"scale": 0.01}
	lamb.on_talk = talk_lamb
	lamb.interact_radius = 2.6
	lamb.face_player = false
	lamb.position = where + Vector3(0, 0, 0.9)
	lamb.important = Game.flag("wm_lamb_asked") and not Game.flag("wm_lamb_found")
	add_child(lamb)


# ====================================================================== dialog

func _horse_roll() -> String:
	var bits: Array = []
	for hl in HORSES:
		bits.append("%s (\"%s\")" % [hl[0], hl[1]])
	return ", ".join(bits)


func talk_clementine() -> void:
	if not Game.flag("met_clementine"):
		await Game.say([
			["Clementine", "Oh! A visitor! Are you here to meet my BABIES? Of course you are. Everyone is. They're very famous. In my head."],
			["Clementine", "That's Biscuit, the Crumb Professor. He can count to four. He chooses not to."],
			["Clementine", "Duchess Pickles, Her Royal Picklyness. Do NOT look her in the eye before she's had her carrot."],
			["Clementine", "The big black one is Thunderhoof. I call him Mister Snuggles. He hates it. He LOVES it."],
			["Clementine", "Marmalade, my Marmy-Pie. Sprout, my Little Bean. And Admiral Waffles, saddled up by the trough. He's my most decorated waffle."],
			["Clementine", "You can borrow any of them! They're geniuses, they'll bring you back. Probably. Here's how you ride:"],
			["Clementine", "Walk up and press {interact} to climb on. Hold {sprint} to GALLOP. Press {jump} to JUMP. Fences, logs, small sheep. Not big sheep."],
			["Clementine", "And if you want to bring one on a trip, ride it right onto the dock where your boat's moored. Crankshaw will LOVE it."],
			["Crankshaw (from far away)", "I WILL NOT."],
			["Clementine", "Then sail south-east to Hoofbeat Isle! Best jump course on the sea. Win gold and Colonel Canter gives you a GOLDEN horse. I'm not jealous. I'm SO jealous."],
		])
		Game.set_flag("met_clementine")
		clementine.important = false
		return
	var r: int = await Game.ask("Clementine", _clem_hello(), ["Tell me about the horses", "How do I ride again?", "About Hoofbeat Isle...", "Bye!"])
	match r:
		0:
			var i := randi() % HORSES.size()
			var brag := [
				"%s learned to open the oat bin yesterday. Then he closed it again. He's TIDY, too.",
				"%s won 'Best Mane' at the fair. There was no fair. I held one. She still won.",
				"%s is reading now. Well. Looking at books. Upside down. It's a start!",
				"%s sneezed and it sounded like my name. A GENIUS.",
			]
			Game.say([["Clementine", (brag.pick_random() as String) % HORSES[i][0]], ["Clementine", "The whole family: " + _horse_roll() + ". Every one a prodigy."]])
		1:
			Game.say([["Clementine", "{interact} near a horse to hop on. Hold {sprint} to gallop, tap {jump} to jump. Ride onto the dock next to your boat to take your horse sailing!"]])
		2:
			Game.say([["Clementine", _clem_hoofbeat()]])
		_:
			Game.say([["Clementine", ["Bye! Say bye, babies! ...They said bye. You just can't hear it.", "Come back soon! Snuggles will pretend he didn't miss you."].pick_random()]])


func _clem_hello() -> String:
	if Game.flag("hb_gold"):
		return "Sunny Goldbottom has settled into the VIP stall. She says the hay is 'adequate'. A GOLD medal, Wren! I cried. Snuggles cried. Biscuit ate a hat."
	if Game.flag("hb_silver"):
		return "SILVER! On Hoofbeat Isle! I told all my babies. Duchess Pickles says gold is 'right there'. She's very supportive."
	if Game.flag("hb_bronze"):
		return "A bronze medal! That's my bronze medal now too, emotionally. Go back for silver, sweet pea!"
	if Game.flag("tw_done"):
		return "Two Keeps! The horses heard. Duchess Pickles fainted. On purpose, for drama."
	return "Back for a ride? My babies are THRILLED. Look at their faces. That's thrilled."


func _clem_hoofbeat() -> String:
	if Game.flag("hb_gold"):
		return "You did gold! The Colonel sent me a letter about it. It was mostly about him. But YOU were in it!"
	return "Hoofbeat Isle is south-east of here. Take the Stable Dock. Ride every arch, jump every fence, and don't wake Gertrude the cow. NOBODY wakes Gertrude."


func talk_oats() -> void:
	if not Game.flag("wm_oats"):
		await Game.say([
			["Farmer Oats", "Howdy! Mind the wheat. That's WHEAT. Hay is wheat that gave up on its dreams."],
			["Farmer Oats", "Scarecrow out there's called Barley. Barley's cousin Crowley went into the scaring business on some island. Big shot now. Never writes."],
			["Farmer Oats", "Take some {cur}. Found it in the turnips. Don't ask how the turnips found it."],
		])
		Game.add_glass(15)
		Game.hud.toast("+15 {cur}")
		Game.set_flag("wm_oats")
		return
	Game.say([["Farmer Oats", Story.react_or("oats", [
		"The goats climbed the shed again. They don't want anything up there. They just want me to know they CAN.",
		"Clementine calls her horses 'geniuses'. One of 'em ate my hat. While I was wearing it.",
		"Windmill's been turning sixty years. Nobody knows what it grinds. Best not to ask.",
		"Gallop through the tall grass, kid! Horses love it. The grass less so.",
	].pick_random())]])


func talk_bea() -> void:
	if not Game.flag("wm_bea"):
		await Game.say([
			["Bea", "Shh. The bees are in a meeting. They're voting on whether you can pass."],
			["Bea", "...They voted yes! Narrowly. Gerald's cousin Gary voted no. Gary is a bee."],
			["Bea", "Here, a spoonful of honey. Fixes everything. Except bee stings, which are honey's evil twin."],
		])
		Game.heal(99)
		Game.hud.toast("Fully healed!")
		Game.set_flag("wm_bea")
		return
	Game.say([["Bea", Story.react_or("bea", [
		"Each hive has a name. That one's 'Buzzbeard'. That one's 'Tuesday'.",
		"If a bee lands on you, stay calm and compliment its stripes.",
		"Honey tip: horses LOVE it. Clementine's horses also love hats. Mind your hat.",
	].pick_random())]])


func talk_pip() -> void:
	if Game.flag("wm_lamb_done"):
		Game.say([["Pip", Story.react_or("pip", [
			"Forty-three! Forty-three sheep! I counted twice and fell asleep twice.",
			"Lambert says thanks. Well. He said 'baa'. That's thanks in sheep.",
			"When I grow up I want a horse. A small horse. A sheep-sized horse. ...A sheep?",
		].pick_random())]])
		return
	if Game.flag("wm_lamb_found"):
		await Game.say([
			["Pip", "LAMBERT! You found him! On LOOKOUT HILL?! He thinks he's a goat. He's not a goat, Lambert!"],
			["Pip", "Here, my whole savings! It's {cur}. I was saving it for a horse. A small one."],
		])
		Game.add_glass(30)
		Game.hud.toast("+30 {cur}")
		Game.set_flag("wm_lamb_done")
		pip.important = false
		return
	await Game.say([
		["Pip", "Forty-one... forty-two... FORTY-TWO?! I'm supposed to have forty-three!"],
		["Pip", "Lambert's gone! He's the little one. He likes high places. He thinks he's a goat."],
		["Pip", "Can you find him? Try somewhere high. Like a hill. The HIGHEST hill. He's very ambitious."],
	])
	Game.set_flag("wm_lamb_asked")
	if is_instance_valid(lamb):
		lamb.important = true


func talk_lamb() -> void:
	if Game.flag("wm_lamb_found"):
		Game.say([["Lambert", ["Baa.", "Baa. (He is very pleased with himself.)", "Baaa? (He's looking at the goats with envy.)"].pick_random()]])
		return
	await Game.say([["Lambert", "Baa! (A lamb, at the top of Lookout Hill. He looks extremely proud of himself.)"], ["Wren", "Come on, Lambert. Pip's worried sick."], ["★", "Lambert trots off home down the hill. You decide not to ask how he got up here."]])
	Game.set_flag("wm_lamb_found")
	var home := PEN + Vector3(-11, G, 4)
	lamb_model.position = home
	lamb.position = home + Vector3(0, 0, 0.9)
	lamb.important = false
	if is_instance_valid(pip):
		pip.important = true


# ====================================================================== the Lamplighter (night)

func _windmill_chest() -> void:
	Game.add_glass(20)
	await load("res://scripts/story.gd").give_shard("windmill")


func talk_lou() -> void:
	var Story = load("res://scripts/story.gd")
	if Game.flag("sq_lamplighter_done"):
		Game.say([["Lamplighter Lou", Story.react_or("lou", ["Lovely night. Every lamp lit. I can finally sit down.", "The moths love you now. Sorry about that."].pick_random())]])
		return
	if Game.flag("sq_lamplighter"):
		var n := lamps_lit.size()
		if n >= lamps.size():
			await Game.say([["Lamplighter Lou", "All four! Look at the plaza glow. Here, you've earned this."]])
			Game.add_glass(40)
			await Story.give_shard("lamplighter")
			Story.finish_quest("lamplighter")
			lou.important = false
			_set_lamps(true)
			return
		Game.say([["Lamplighter Lou", "%d of 4 lit. Just touch the globes. They're warm, not hot. Mostly." % n]])
		return
	await Game.say([
		["Lamplighter Lou", "Evening. I'm Lou. I light the lamps. Or I did, before my ladder snapped."],
		["Lamplighter Lou", "Four lamps round the plaza. Could you light them for me? Just touch each globe."],
	])
	Story.start_quest("lamplighter")


func _light_lamp(i: int) -> void:
	lamps_lit[i] = true
	if i < lamps.size():
		lamps[i].material_override = Toon.mat(Color("ffe9a8"), true, 2.2)
	Sfx.play("glass")
	Game.hud.toast("Lamp lit! (%d/4)" % lamps_lit.size(), 2.0)


func _set_lamps(on: bool) -> void:
	for i in lamps.size():
		var lit: bool = on or lamps_lit.get(i, false)
		lamps[i].material_override = Toon.mat(Color("ffe9a8"), true, 2.2) if lit else Toon.mat(Color("6b6478"), true, 0.0)


func _night_tick() -> void:
	var night: bool = SideScript.is_night()
	if lou:
		lou.visible = night
	if night == night_was:
		return
	night_was = night
	if night:
		# lamps are dark at night until Lou's errand is done
		_set_lamps(Game.flag("sq_lamplighter_done"))
	else:
		if not Game.flag("sq_lamplighter_done"):
			lamps_lit.clear()
		for l in lamps:
			l.material_override = Toon.mat(Color("ffe9a8"), true, 0.8)


# ====================================================================== per frame

func _process(delta: float) -> void:
	t += delta
	if int(t * 2.0) != int((t - delta) * 2.0):
		_night_tick()
	if blades:
		blades.rotation.z += delta * 0.6
	if lamb_model:
		lamb_model.position.y = (PEN.y + G if Game.flag("wm_lamb_found") else LOOKOUT_TOP) + absf(sin(t * 3.0)) * 0.06


func debug_views() -> Array:
	var c := global_position
	# --only=08n: the Naval Yard, and Crankshaw with every upgrade fitted
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only=08n"):
			for u in load("res://scripts/ship_upgrades.gd").UPGRADES:
				Game.flags["ship_" + str(u[0])] = true
			Game.flags["ship_sail_worn"] = "sunset"
			load("res://scripts/ship_upgrades.gd").refresh()
	return [
		{"name": "08n_naval_yard", "pos": c + Vector3(-96, G + 0.3, 40), "yaw": look_yaw(Vector3(-96, 0, 40), Vector3(-118, 0, 28)), "pitch": -0.18},
		{"name": "08n2_ship_upgrades", "boat": true, "pos": c + Vector3(-150, 0, 40), "heading": PI * 0.5, "yaw": PI * 0.5 + PI * 0.75, "pitch": -0.25},
		{"name": "08n3_ship_night", "boat": true, "pos": c + Vector3(-150, 0, 40), "heading": PI * 0.5, "yaw": PI * 0.5 + PI * 0.75 + PI * 0.4, "pitch": -0.2, "time": 22.0},
		{"name": "08b_wm_harbor", "pos": c + Vector3(-108, G + 0.3, 14), "yaw": look_yaw(Vector3(-108, 0, 14), Vector3(-135, 0, 0)), "pitch": -0.2},
		{"name": "08c_wm_stable", "pos": c + STABLE + Vector3(-14, G + 0.3, -26), "yaw": look_yaw(STABLE + Vector3(-14, 0, -26), PADDOCK + Vector3(0, 0, 10)), "pitch": -0.22},
		{"name": "08d_wm_hills", "pos": c + Vector3(10, G + 0.3, -28), "yaw": look_yaw(Vector3(10, 0, -28), Vector3(-10, 0, -78)), "pitch": -0.05},
		{"name": "08e_wm_lookout", "pos": c + LOOKOUT + Vector3(4, LOOKOUT_TOP + 0.3, 4), "yaw": look_yaw(LOOKOUT + Vector3(4, 0, 4), Vector3(20, 0, 40)), "pitch": -0.3},
		{"name": "08f_wm_farm", "pos": c + Vector3(50, G + 0.3, -8), "yaw": look_yaw(Vector3(50, 0, -8), Vector3(90, 0, 10)), "pitch": -0.18},
		{"name": "08g_wm_town", "pos": c + Vector3(-22, G + 0.3, 24), "yaw": look_yaw(Vector3(-22, 0, 24), Vector3(5, 0, 0)), "pitch": -0.15},
		{"name": "08h_wm_lamps_night", "pos": c + Vector3(10, G + 0.3, 6), "yaw": look_yaw(Vector3(10, 0, 6), Vector3(0, 0, -6)), "pitch": -0.1, "time": 22.0},
	] + (side.debug_views() if side else [])
