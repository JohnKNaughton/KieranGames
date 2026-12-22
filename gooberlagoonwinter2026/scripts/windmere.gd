extends Node3D
## Windmere, the big hub island in the middle of the sea (cell 2,2).
## Built by world_islands._hub(). A walled SPIRAL CITY climbs the hill in four
## tiers (windmere_city.gd has the full layout + the geometry builder):
##   T1 Market Ward   Gull Square (well, lamps, Felix, Zola, Toby), Kettle's,
##                    the Salty Gull + pie contest, stalls, Lost & Found, hen run,
##                    the rooftop run, a back alley
##   T2 Hearth Ward   houses, gardens, the windmill (balcony shard), Kick Alley
##   T3 Lantern Ward  Museum of the Grand Adventure, library, observatory, cannon
##   T4 Summit        Saint Zephyr's Cathedral + bell tower (zip line), Lambert's
##                    favourite spot (the highest point on the island)
## Outside the walls: harbour quay (W: Dulcie's Dock, Fish Market, Naval Yard),
## farms + sheep/goat pen (E), Clementine's Stables, paddock + riding loop (SE,
## by the Stable Dock), orchard + Bea's beehives (S).
## The PARKOUR TOWN on top of all that: windmere_parkour.gd (stepping pastel
## rows with terracotta decks, scaffolds, awnings, sky bridges between the
## wards, the Gullwing + Beacon towers, water tower, roof garden, sweep's
## chimney), windmere_landmarks.gd (the High Aqueduct + Cistern Tower,
## battlement catwalks, updraft vents, zip lines) and windmere_rooftops.gd
## (bounce, rooftop rubies, rooftop folk, secret chests). The Old Windmill is a
## giant now: grab a sail and ride it up onto the cap. Tests:
## windmere_parkour_steps.gd (run from windmere_steps.gd).
## Exhibits / shenanigans live in windmere_fun.gd. NPC dialog for the old town
## folk stays in world_islands.gd.

const Toon = preload("res://scripts/toon.gd")
const PropsScript = preload("res://scripts/props.gd")
const NPCScript = preload("res://scripts/npc.gd")
const HorseScript = preload("res://scripts/horse.gd")
const Grass = preload("res://scripts/grass.gd")
const SideScript = preload("res://scripts/side_content.gd")
const Story = preload("res://scripts/story.gd")
const City = preload("res://scripts/windmere_city.gd")
const FunScript = preload("res://scripts/windmere_fun.gd")

const G := 2.2                 # main plateau height
const R := 125.0               # beach radius (sand top)
const SAND := Color("f2dc9b")
const GRASS := Color("54a83c")
const WOOD := Color("a8743f")
const DARKWOOD := Color("6b4423")
const FENCE := Color("f4efe2")
const COBBLE := Color("d8cfc0")
const DIRT := Color("c9a26b")

const CC := City.CC
## The highest walkable point: the summit garden beside the cathedral.
const LOOKOUT := Vector3(-18, 0, -2)        # CC + (-6, 0, 12)
const LOOKOUT_TOP := G + 15.0
const STABLE := Vector3(21.4, 0, 88.7)      # stable building centre (outside the walls, SE)
const PADDOCK := Vector3(77.0, 0, 50.7)     # paddock centre
const PADDOCK_SIZE := Vector2(28, 20)
const PEN := Vector3(76.3, 0, -65.0)        # sheep & goat pen (E farms)
const PEN_SIZE := Vector2(20, 12)
const FARM := Vector3(92, 0, -14)
const ORCHARD := Vector3(-69.4, 0, 67.9)
const WEST_DOCK_Z := 4.0
## direction from Windmere toward Hoofbeat Isle (cell 3,4)
const SE_DIR := Vector3(0.4472136, 0, 0.8944272)

var world
var city                       # windmere_city.gd (spots + helpers)
var fun                        # windmere_fun.gd
var rooftops                   # windmere_rooftops.gd (bounce, roof rubies, rooftop folk)
var dash                       # windmere_dash.gd (the Sky Road Dash rooftop race)
var blades: Node3D
var clementine
var pip
var lamb
var lamb_model: Node3D
var horses: Array = []
var golden_horse
var side           # side_content.gd (landmarks at sea)
var lamps: Array = []          # the 4 Gull Square lamp globes
var lamps_lit := {}            # lamp index -> lit tonight (Lamplighter quest)
var lou                        # Lamplighter Lou (night only)
var night_was := false
var t := 0.0
var loop_pts: Array = []       # the riding loop (local, closed polyline)
var stalls: Array = []         # market stall positions (local)
var sq_in := Vector3.ZERO      # Gull Square: unit vector toward the city centre
var sq_tg := Vector3.ZERO      # ... and along the ring road


func build(w) -> void:
	for st in build_steps(w):
		(st as Callable).call()


## How many pieces build_steps() returns (world_islands.gd queues this many
## staged-boot steps without loading this script first).
const BUILD_STEPS := 14
var _bt: _BootTimer


## Boot time: build() in pieces, each a few tens of ms (a staged boot runs one
## per frame behind the title; tests and --syncboot run them all at once).
func build_steps(w) -> Array:
	world = w
	_bt = _BootTimer.new()
	city = City.new()
	var out: Array = []
	var cs: Array = city.build_steps(self)
	out.append(_b_head.bind(cs[0]))
	for i in range(1, cs.size()):
		out.append(_city_step.bind(cs[i], i))
	out.append(_b_town)
	out.append(_b_outskirts)
	out.append(_b_people)
	out.append(_b_navy)
	out.append(_b_tail.bind(w))
	assert(out.size() == BUILD_STEPS)
	return out


func _b_head(city_head: Callable) -> void:
	Toon.land(self, R + 8.0, R, -5.0, 1.0, SAND)
	Toon.land(self, R - 3.0, R - 8.0, 1.0, G, GRASS)
	city_head.call()
	_bt.lap("city walls + cathedral")


func _city_step(st: Callable, i: int) -> void:
	st.call()
	_bt.lap("city part %d" % i)


func _b_town() -> void:
	var bt := _bt
	fun = FunScript.new()
	add_child(fun)
	fun.setup(self, city)
	_town()
	bt.lap("exhibits + town")
	city.finish()
	bt.lap("city meshes")


func _b_outskirts() -> void:
	var bt := _bt
	_harbor()
	_farms()
	_orchard()
	_stable()
	_riding_loop()
	_shore_trees()
	_meadows()
	bt.lap("outskirts")


func _b_people() -> void:
	var bt := _bt
	_people()
	bt.lap("people")


func _b_navy() -> void:
	var bt := _bt
	_naval_yard()
	# the parkour town's live bits: bouncy awnings, rooftop rubies + folk, chests
	bt.lap("people + naval yard")


func _b_tail(w) -> void:
	var bt := _bt
	rooftops = preload("res://scripts/windmere_rooftops.gd").new()
	add_child(rooftops)
	rooftops.setup(self, city.parkour)
	dash = preload("res://scripts/windmere_dash.gd").new()
	add_child(dash)
	dash.setup(self, city.parkour, spot("square") - sq_tg * 8.0 - sq_in * 1.0)
	bt.lap("rooftops + dash")
	# perf (engine agent): merge the plain static decor parented straight to the
	# island (fences, roads, trees, hay, stalls...) into 1-2 meshes; lamps stay live
	preload("res://scripts/gfx_mesh.gd").bake_direct(self, lamps)
	bt.lap("bake_direct")
	# side landmarks out at sea (side_content.gd). Built now, parented next to
	# the world node (not inside it, so they don't count as small-island folk).
	side = w.get("early_side")   # boot time: a staged boot builds it before the title (world_islands.gd)
	if side == null:
		side = make_side(w)
	bt.lap("side content")


## The sea landmarks (side_content.gd), parented next to the world node.
static func make_side(w: Node):
	var s = SideScript.new()
	s.name = "SideContent"
	s.build(w)
	var host: Node = w.get_parent() if w.get_parent() != null else w
	host.add_child.call_deferred(s)
	return s


## --boottime: per-part build times for Windmere.
class _BootTimer:
	var t0 := Time.get_ticks_usec()
	var on := "--boottime" in OS.get_cmdline_user_args()

	func lap(what: String) -> void:
		if on:
			print("BOOT    windmere %-22s %7.1f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0])
		t0 = Time.get_ticks_usec()


## Named spot (local), e.g. "square", "kettle", "tavern", "museum", "belfry".
func spot(key: String) -> Vector3:
	return city.spots.get(key, Vector3.ZERO) if city else Vector3.ZERO


## Where the cathedral bells hang (global): ambience_world rings the hours here.
func bell_pos() -> Vector3:
	return to_global(spot("bell_at"))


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


## Yaw (degrees) that turns a +z-facing thing at p to face the city centre.
static func face_cc_deg(p: Vector3) -> float:
	return rad_to_deg(atan2(CC.x - p.x, CC.z - p.z))


# ====================================================================== town (inside the walls)

func _town() -> void:
	var y0: float = City.top_y(0)
	var sq: Vector3 = spot("square")
	sq_in = Vector3(CC.x - sq.x, 0, CC.z - sq.z).normalized()
	sq_tg = Vector3(sq_in.z, 0, -sq_in.x)
	# Gull Square paving
	city.cy(9.0, 9.0, 0.08, sq + Vector3(0, 0.1, 0), Color("e8d8b8"), 28, Vector3.ZERO, false, false, 60.0)
	city.cy(9.4, 9.4, 0.05, sq + Vector3(0, 0.08, 0), Color("b5a586"), 28, Vector3.ZERO, false, false, 60.0)
	# Kettle's Everything Shop
	var kp: Vector3 = spot("kettle")
	var kyaw := deg_to_rad(face_cc_deg(kp))
	var kf := Vector3(sin(kyaw), 0, cos(kyaw))
	var kr := Vector3(cos(kyaw), 0, -sin(kyaw))
	city.house(kp, kyaw, 8.0, 7.0, 4.6, 0, Color("f7efdc"), Color("e0453a"))
	Toon.sign_label(self, "Kettle's Everything Shop", kp + Vector3(0, 8.4, 0) + kf * 3.6, 46, Color("ffd23f"))
	city.spots["kettle_npc"] = kp + kf * 4.8 + kr * 1.6
	city.spots["kettle_bell"] = kp + kf * 4.4 - kr * 2.4
	city.spots["kettle_sign"] = kp + kf * 3.7 - kr * 2.0 + Vector3(0, 2.4, 0)
	# The Salty Gull (living_world.gd adds its porch, benches + lamp)
	var tp: Vector3 = spot("tavern")
	var tyaw := deg_to_rad(face_cc_deg(tp))
	var tf := Vector3(sin(tyaw), 0, cos(tyaw))
	city.house(tp, tyaw, 8.4, 6.6, 5.4, 0, Color("e8dcc4"), Color("2b6b8a"))
	city.spots["tavern_porch"] = tp + tf * 5.6
	city.spots["tavern_yaw"] = Vector3(rad_to_deg(tyaw), 0, 0)
	# a hanging tavern sign
	city.bx(Vector3(0.12, 0.12, 1.6), tp + Vector3(0, 3.6, 0) + tf * 4.0, Color("6b4423"), Vector3(0, rad_to_deg(tyaw), 0), false, false, 20.0)
	city.bx(Vector3(1.2, 0.8, 0.08), tp + Vector3(0, 3.0, 0) + tf * 4.4, Color("ffd23f"), Vector3(0, rad_to_deg(tyaw) + 90.0, 0), true, false, 20.0)
	# Zola's tent (just off the square)
	var zp: Vector3 = spot("zola")
	Toon.solid(self, Toon.cyl_mesh(0.2, 3.6, 4.2, 8), Color("8e5bb5"), zp + Vector3(0, 2.1, 0))
	Toon.cyl(self, 0.0, 0.5, 1.2, Color("ffd23f"), zp + Vector3(0, 4.7, 0))
	# market stalls along the ring road near the square
	stalls = [City.pol(64.6, 174.0, y0), City.pol(64.6, 183.0, y0), City.pol(64.6, 145.0, y0)]
	var awn := [Color("e0453a"), Color("3f6fd9"), Color("4fa83d")]
	for i in stalls.size():
		var p: Vector3 = stalls[i]
		_stall(p, awn[i], face_cc_deg(p) + 180.0)
	for p in [sq + sq_tg * 8.0 + sq_in * 4.0, sq - sq_tg * 8.2 + sq_in * 3.0, City.pol(66.0, 190.0, y0)]:
		PropsScript.crate(self, p, "random", true)
	# Lou's four lamps round Gull Square
	for k in 4:
		var p: Vector3 = sq + sq_in * (6.0 if k % 2 == 0 else -6.0) + sq_tg * (6.0 if k < 2 else -6.0)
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
	# windmill on the Hearth Ward (the balcony chest still hides a shard)
	_windmill(spot("windmill") + Vector3(0, 0, 0))
	# names + signposts
	Toon.sign_label(self, "Windmere", City.pol(0, 0, City.top_y(3) + 44.0), 110, Color("ffd23f"))
	Toon.sign_label(self, "Gull Square", sq + Vector3(0, 6.6, 0) - sq_in * 7.0, 44, Color("fff7e0"))
	Toon.sign_label(self, "Hearth Ward", City.pol(City.rim(1) - 4.0, City.GATE_A[1], City.top_y(1) + 7.5), 40, Color("fff7e0"))
	Toon.sign_label(self, "Lantern Ward", City.pol(City.rim(2) - 4.0, City.GATE_A[2], City.top_y(2) + 7.5), 40, Color("fff7e0"))
	PropsScript.signpost(self, sq - sq_in * 5.0 + sq_tg * 3.6, "Signpost", [
		"WELCOME TO WINDMERE, the Spiral City. Mind the gulls.",
		"UP: follow the road round and round. Every gate goes up a ward. The cathedral's at the top.",
		"OUT the Harbour Gate: Dulcie's Dock, the Fish Market, Barnacle's Naval Yard.",
		"OUT the Meadow Gate (south-east): Clementine's Stables & the Stable Dock (Hoofbeat Isle!). Farms east, orchard south.",
	], face_cc_deg(sq))
	PropsScript.signpost(self, sq - sq_tg * 7.6 + sq_in * 2.0, "Rooftop runners' guide", [
		"ROOFTOP RUNNERS' GUIDE (by the Pigeon Keeper, who lives up there)",
		"TERRACOTTA roofs and ledges: stand on them. STRIPED awnings and washing lines: drop on them and BOING. Pound down for a bigger boing.",
		"Wooden SKY BRIDGES join the wards, roof to roof, all the way up to the cathedral. The old AQUEDUCT runs down from the top too.",
		"Zip lines on the Gullwing Tower and the Cistern. Grab a sail on the Old Windmill. Glider? Ride the warm air over the vent grates.",
		"Fall off? Hay, awnings and the cistern pool are soft. And nobody's watching. Probably. (The pigeons are watching.)",
	], face_cc_deg(sq))
	PropsScript.signpost(self, sq + sq_tg * 7.6, "Rumour board", [
		"RUMOURS (pinned up by Felix, mostly true)",
		"South: the Glimmer Point light went out. Keeper Wick is grumpy about it.",
		"North-east: a stone needle called the Sentinel Spire. A mountaineer camps at the foot.",
		"South-west: the Hollow Crag hums at night. North: a hermit lives in a cliff on Driftwood Key.",
		"Far west: an old aqueduct. Far east: cliffs with a door for boats. Near Spike Sands: stacks you can hop.",
		"Glowing rings at sea? Sail over them. Ask any boat. Not Old Rudder. He'll complain.",
		"South-west, past Bottle Beach: rings of reef rocks with one way in. A boat-sized puzzle.",
		"Lamplighter Lou does the Gull Square lamps at night. His ladder's broken. Be nice to Lou.",
		"The Human Cannon in the Lantern Ward is PERFECTLY SAFE. Signed, the Human Cannon.",
		"Someone keeps leaving treasure on the rooftops. And down the back alleys. And on top of Kick Alley.",
	], face_cc_deg(sq))


# ====================================================================== harbor (outside the Harbour Gate)

func _harbor() -> void:
	var g := G
	Toon.house(self, Vector3(-106, g, -9), 9, 7, 5, Color("e8dcc4"), Color("8a5a2b"), 0)
	Toon.sign_label(self, "Fish Market", Vector3(-106, g + 8.5, -9), 46, Color("9ad7f5"))
	stalls.append(Vector3(-99.5, g, -3.0))
	_stall(Vector3(-99.5, g, -3.0), Color("5ac8e6"), 0)
	for p in [Vector3(-110, g, 12), Vector3(-108.5, g, 13.5), Vector3(-101, g, 10)]:
		PropsScript.crate(self, p, "random")
	# nets drying on poles
	for i in 3:
		var p := Vector3(-114 + i * 4.0, g, -16)
		Toon.cyl(self, 0.08, 0.1, 2.6, DARKWOOD, p + Vector3(0, 1.3, 0))
	Toon.box(self, Vector3(8.4, 1.6, 0.05), Color("cfc6a8"), Vector3(-110, g + 1.7, -16), Vector3.ZERO, false)
	# quay road: dock -> Harbour Gate
	_road(Vector3(-116, 0, WEST_DOCK_Z), spot("harbour_gate") + Vector3(4, 0, 0), 6.0)
	# THE west dock: wide enough to ride a horse to the end where Old Rudder moors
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


## Barnacle's Naval Yard (naval_yard.gd): Old Rudder's upgrade shop, on the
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


const MILL_S := 1.45            # the Old Windmill, now a GIANT
var mill_hub := Vector3.ZERO    # local: the sail hub
var mill_cap := Vector3.ZERO    # local: the cap deck (where a sail ride drops you)
var mill_r := 0.0               # sail length
var sail_spot


func _windmill(c: Vector3) -> void:
	var S := MILL_S
	var top := 10.0 * S
	Toon.solid(self, Toon.cyl_mesh(2.6 * S, 3.6 * S, top, 14), Color("f4efe2"), c + Vector3(0, top * 0.5, 0))
	for yy in [3.2 * S, 6.6 * S]:
		Toon.cyl(self, 3.6 * S - yy / top * S + 0.12, 3.6 * S - yy / top * S + 0.12, 0.3, Color("e0c9a0"), c + Vector3(0, yy, 0), Vector3.ZERO, false, 14)
	# the cap: a terracotta gallery deck you can stand on, round a red cupola
	Toon.solid(self, Toon.cyl_mesh(2.6 * S + 1.1, 2.6 * S + 1.1, 0.45, 16), Color("d9774a"), c + Vector3(0, top + 0.22, 0))
	Toon.cyl(self, 2.6 * S + 1.15, 2.6 * S + 1.15, 0.14, Color("fbf0dc"), c + Vector3(0, top + 0.02, 0), Vector3.ZERO, false, 16)
	Toon.solid(self, Toon.cyl_mesh(1.7, 1.9, 1.8, 12), Color("f4efe2"), c + Vector3(0, top + 1.35, 0))
	Toon.solid(self, Toon.cyl_mesh(0.0, 2.3, 2.6, 12), Color("d94848"), c + Vector3(0, top + 3.55, 0))
	Toon.ball(self, 0.3, Color("ffd23f"), c + Vector3(0, top + 5.0, 0))
	mill_cap = c + Vector3(0, top + 0.45, 0)
	Toon.box(self, Vector3(1.3 * S, 2.2 * S, 0.2), Color("5b3a22"), c + Vector3(0, 1.1 * S, 3.35 * S), Vector3(-6, 0, 0))
	Toon.box(self, Vector3(0.9 * S, 0.9 * S, 0.1), Color("9ad7f5"), c + Vector3(0, 6.0 * S, 3.0 * S), Vector3(-6, 0, 0))
	blades = Node3D.new()
	blades.position = c + Vector3(0, 9.0 * S, 3.4 * S + 0.3)
	mill_hub = blades.position
	mill_r = 6.4 * S
	add_child(blades)
	Toon.cyl(blades, 0.55, 0.55, 0.9, DARKWOOD, Vector3.ZERO, Vector3(90, 0, 0))
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		blades.add_child(arm)
		Toon.box(arm, Vector3(0.4, 6.5 * S, 0.2), DARKWOOD, Vector3(0, 3.3 * S, 0.3))
		Toon.box(arm, Vector3(1.4 * S, 4.6 * S, 0.06), Color("fbf6ea"), Vector3(0.75 * S, 4.0 * S, 0.34))
		for k in 3:
			Toon.box(arm, Vector3(1.4 * S, 0.08, 0.08), DARKWOOD, Vector3(0.75 * S, (2.2 + k * 1.8) * S, 0.38), Vector3.ZERO, false)
	preload("res://scripts/gfx_mesh.gd").bake(blades)
	# a little balcony on the back of the windmill: a secret for climbers
	Toon.solid_box(self, Vector3(3.0 * S, 0.3, 1.8 * S), DARKWOOD, c + Vector3(0, 7.0 * S, -3.6 * S))
	for x in [-1.4 * S, 1.4 * S]:
		Toon.cyl(self, 0.05, 0.05, 0.9, DARKWOOD, c + Vector3(x, 7.0 * S + 0.6, -4.4 * S))
	Toon.box(self, Vector3(3.0 * S, 0.08, 0.08), DARKWOOD, c + Vector3(0, 7.0 * S + 1.0, -4.4 * S), Vector3.ZERO, false)
	var wc = SideScript.SideChest.new()
	wc.id = "wm_windmill_ledge"
	wc.on_open = _windmill_chest
	wc.position = c + Vector3(0.6, 7.0 * S + 0.15, -3.4 * S)
	wc.rotation_degrees.y = 180
	wc.name = "WindmillChest"
	add_child(wc)
	Toon.sign_label(self, "The Old Windmill", c + Vector3(0, top + 7.0, 0), 44, Color("fff7e0"))
	# ride a sail: grab the lowest sail tip, swing up and over onto the cap deck
	var sp = SideScript.Spot.new()
	sp.prompt = "Grab a sail!"
	sp.interact_radius = 2.6
	sp.position = Vector3(c.x, c.y, mill_hub.z + 1.2)
	sp.on_use = _ride_sail
	add_child(sp)
	sail_spot = sp
	Toon.sign_label(self, "Grab a sail! (hold on tight)", sp.position + Vector3(1.6, 2.4, 0.4), 30, Color("ffd23f"))


func _ride_sail() -> void:
	if fun == null:
		return
	var a0: Vector3 = Game.player.global_position
	var hub := to_global(mill_hub)
	var r := mill_r - 0.6
	var land := to_global(mill_cap + Vector3(0, 0.1, 2.9))
	Sfx.play("swish", 0.05)
	var path := func(k: float) -> Vector3:
		var bottom := hub + Vector3(0, -r - 1.6, 0.7)
		if k < 0.12:
			return a0.lerp(bottom, smoothstep(0.0, 1.0, k / 0.12))
		if k < 0.86:
			var ph := (k - 0.12) / 0.74 * PI
			return hub + Vector3(sin(ph) * r, -cos(ph) * r - 1.6, 0.7)
		var topp := hub + Vector3(0, r - 1.6, 0.7)
		var f := (k - 0.86) / 0.14
		return topp.lerp(land, smoothstep(0.0, 1.0, f)) + Vector3(0, sin(f * PI) * 1.5, 0)
	var done := func() -> void:
		Game.set_flag("wm_sail_ride")
		Game.hud.toast("WHEEE! Round and over, onto the windmill's cap!", 2.5)
	fun.start_ride(path, 4.2, done)


# ====================================================================== farms (east, outside the walls)

func _farms() -> void:
	var g := G
	var f := FARM
	# farmhouse (door facing west, toward the city wall)
	Toon.house(self, f + Vector3(-4, g, 12), 8, 7, 4.5, Color("fbf6ea"), Color("d94848"), -90)
	# big red barn + silo
	var barn := Node3D.new()
	barn.position = f + Vector3(8, g, 30)
	barn.rotation_degrees.y = -90
	add_child(barn)
	Toon.solid_box(barn, Vector3(14, 7, 11), Color("c8402f"), Vector3(0, 3.5, 0))
	Toon.solid(barn, Toon.prism_mesh(Vector3(15, 4.0, 12)), Color("6b4423"), Vector3(0, 9.0, 0))
	Toon.box(barn, Vector3(5, 5, 0.15), Color("fbf6ea"), Vector3(0, 2.5, 5.55), Vector3.ZERO, false)
	Toon.box(barn, Vector3(4.6, 4.6, 0.12), Color("a8322a"), Vector3(0, 2.5, 5.6), Vector3.ZERO, false)
	for s in [-1.0, 1.0]:
		Toon.box(barn, Vector3(0.25, 6.4, 0.1), Color("fbf6ea"), Vector3(0, 2.5, 5.7), Vector3(0, 0, 45 * s), false)
	Toon.box(barn, Vector3(1.6, 1.4, 0.15), Color("fbf6ea"), Vector3(0, 7.6, 5.55), Vector3.ZERO, false)
	Toon.solid(self, Toon.cyl_mesh(2.6, 2.6, 12.0, 14), Color("c9c3d6"), f + Vector3(16, g + 6.0, 20))
	Toon.ball(self, 2.6, Color("8a8f99"), f + Vector3(16, g + 12.0, 20), Vector3(1, 0.6, 1))
	Toon.sign_label(self, "Oats Family Farm", f + Vector3(8, g + 13.5, 30), 50, Color("fff7e0"))
	# haystacks: round bales and a big pile you can climb
	for i in 5:
		_hay(f + Vector3(-2 + (i % 3) * 2.2, g, 40 + (i / 3) * 2.4), 0)
	Toon.solid(self, Toon.cyl_mesh(0.8, 3.0, 3.0, 10), Color("e8c45a"), f + Vector3(-8, g + 1.5, 42))
	# wheat field and a veggie patch
	_field(f + Vector3(6, g, -2), Vector2(16, 12), Color("e8c45a"), Color("d9a83a"))
	_field(f + Vector3(-6, g, -16), Vector2(12, 10), Color("4fa83d"), Color("e0453a"))
	_fence(f + Vector3(-2.5, g, -8.5), f + Vector3(14.5, g, -8.5), 1.0, false, Color("c9a26b"))
	_fence(f + Vector3(14.5, g, -8.5), f + Vector3(14.5, g, 4.5), 1.0, false, Color("c9a26b"))
	# a scarecrow (Crowley's cousin, apparently)
	var sc := f + Vector3(6, g, -2)
	Toon.cyl(self, 0.08, 0.08, 3.0, DARKWOOD, sc + Vector3(0, 1.5, 0))
	Toon.box(self, Vector3(2.2, 0.1, 0.1), DARKWOOD, sc + Vector3(0, 2.3, 0), Vector3.ZERO, false)
	Toon.ball(self, 0.4, Color("e8cf7a"), sc + Vector3(0, 3.1, 0))
	Toon.cyl(self, 0.55, 0.55, 0.05, Color("e8cf7a"), sc + Vector3(0, 3.4, 0))
	Toon.box(self, Vector3(0.9, 1.0, 0.4), Color("6b8a3b"), sc + Vector3(0, 2.2, 0), Vector3.ZERO, false)
	# farm track from the Meadow Gate road
	_road(f + Vector3(-12, 0, 12), f + Vector3(-4, 0, 30), 4.5, DIRT)
	# sheep & goat pens, gates left open for wandering critters
	_pen(PEN + Vector3(0, g, 0), PEN_SIZE, 3, 5.0)
	_fence(PEN + Vector3(0, g, -6), PEN + Vector3(0, g, 2), 1.2)
	Toon.sign_label(self, "Sheep  |  Goats", PEN + Vector3(0, g + 3.0, 6.5), 44, Color("fff7e0"))
	Toon.solid_box(self, Vector3(3.0, 0.6, 0.9), Color("8a8f99"), PEN + Vector3(-5, g + 0.3, -3))
	Toon.box(self, Vector3(2.7, 0.06, 0.7), Color("5ac8e6"), PEN + Vector3(-5, g + 0.62, -3), Vector3.ZERO, false)
	# a little lean-to shed for the goats, which they climb on, obviously
	Toon.solid_box(self, Vector3(5, 2.4, 4), WOOD, PEN + Vector3(6, g + 1.2, -2.5))
	Toon.solid_box(self, Vector3(5.6, 0.3, 4.6), Color("8a5a2b"), PEN + Vector3(6, g + 2.55, -2.5), Vector3(0, 0, 8))
	# Pip's stool
	Toon.solid_box(self, Vector3(0.8, 0.5, 0.8), WOOD, PEN + Vector3(-12.5, g + 0.25, 3))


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


# ====================================================================== orchard (south, outside the walls)

func _orchard() -> void:
	var g := G
	var fruits := [Color("e0453a"), Color("f28a1e"), Color("ffd23f")]
	for ix in 3:
		for iz in 3:
			var p := ORCHARD + Vector3(-7.5 + ix * 7.5, g, -7.5 + iz * 7.5)
			tree(p, 3.6 + (ix + iz) % 2 * 0.6, Color("4fb848"), fruits[(ix + iz) % 3])
	# Bea's beehives
	for i in 4:
		var p := ORCHARD + Vector3(-15 + i * 2.6, g, 7)
		Toon.solid_box(self, Vector3(1.2, 1.4, 1.2), Color("fbf6ea"), p + Vector3(0, 0.7, 0))
		Toon.box(self, Vector3(1.4, 0.2, 1.4), Color("ffd23f"), p + Vector3(0, 1.5, 0))
	Toon.sign_label(self, "Bea's Bees  (they bite. emotionally.)", ORCHARD + Vector3(-11, g + 4.0, 7), 40, Color("ffd23f"))
	_road(City.pol(City.R_WALL + 6.0, 125.0), ORCHARD + Vector3(4, 0, -6), 4.0, DIRT)


## The hive spot (local) for living_world's bees.
func hive_spot() -> Vector3:
	return ORCHARD + Vector3(-11, G + 0.7, 7)


# ====================================================================== stable (south-east, outside the walls)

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
	var stalls_n := 5
	for i in stalls_n + 1:
		var x := -w * 0.5 + i * (w / stalls_n)
		Toon.solid_box(s, Vector3(0.4, h, 0.4), DARKWOOD, Vector3(x, h * 0.5, -d * 0.5 + 0.2))
		if i > 0 and i < stalls_n:
			Toon.solid_box(s, Vector3(0.25, 2.2, d - 1.5), WOOD, Vector3(x, 1.1, 0.4))
	for i in stalls_n:
		var cx := -w * 0.5 + (i + 0.5) * (w / stalls_n)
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
	# roads: Meadow Gate -> stables -> the Stable Dock, and over to the paddock
	var mg: Vector3 = spot("meadow_gate")
	_road(mg, STABLE + Vector3(-4, 0, -10), 5.0, DIRT)
	_road(STABLE + Vector3(6, 0, -10), SE_DIR * 116.0, 5.0, DIRT)
	_road(mg, PADDOCK + Vector3(-PADDOCK_SIZE.x * 0.5 - 2.0, 0, 0), 4.5, DIRT)
	_spawn_horses()


## A dirt riding loop round the stables and paddock, with log jumps.
func _riding_loop() -> void:
	var c := (STABLE + PADDOCK) * 0.5
	var out := Vector3(c.x - CC.x, 0, c.z - CC.z).normalized()
	c += out * 9.0
	var axis := (PADDOCK - STABLE).normalized()
	var perp := Vector3(-axis.z, 0, axis.x)
	loop_pts.clear()
	var n := 40
	for i in n:
		var a := TAU * i / n
		loop_pts.append(c + axis * cos(a) * 46.0 + perp * sin(a) * 19.0)
	for i in n:
		_road(loop_pts[i], loop_pts[(i + 1) % n], 4.0, Color("b8935c"), G + 0.02)
	# log jumps every quarter lap
	for i in [5, 15, 25, 35]:
		var a2: Vector3 = loop_pts[i]
		var b2: Vector3 = loop_pts[(i + 1) % n]
		var d := (b2 - a2).normalized()
		var yaw := atan2(d.x, d.z) + PI * 0.5
		Toon.solid(self, Toon.cyl_mesh(0.32, 0.32, 3.6, 8), Color("8a5a2b"), a2 + Vector3(0, G + 0.35, 0), Vector3(0, rad_to_deg(yaw), 90))
	PropsScript.signpost(self, loop_pts[20] + Vector3(0, G, 0) + out * 3.5, "Riding Loop", [
		"THE RIDING LOOP. Once round = one lap. Four logs to jump.",
		"Clementine times every lap. (She doesn't. She just says 'WOW' at all of them.)",
	], rad_to_deg(atan2(-out.x, -out.z)))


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
	var spots := [Vector3(-9, 0, -5), Vector3(0, 0, -6), Vector3(9, 0, -4), Vector3(-7, 0, 5), Vector3(4, 0, 6)]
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
	for p in [Vector3(-100, G, 40), Vector3(-104, G, -36), Vector3(-98, G, -50), Vector3(60, G, 96), Vector3(104, G, 40), Vector3(-40, G, 100)]:
		Toon.palm(self, p, randf_range(5.0, 7.0))
	for p in [Vector3(-88, G, 56), Vector3(-48, G, 96), Vector3(-10, G, 104), Vector3(108, G, -38), Vector3(100, G, 50), Vector3(52, G, -94), Vector3(-20, G, -108), Vector3(-86, G, -62)]:
		tree(p, randf_range(3.6, 5.0), Color("4fb848").darkened(randf_range(0.0, 0.15)))
	for i in 10:
		var a := randf() * TAU
		Toon.rock(self, Vector3(cos(a) * (R + 2.0), 0.6, sin(a) * (R + 2.0)), randf_range(1.4, 2.6), Color("8d8a99"))


func _meadows() -> void:
	var g := G
	Grass.patch(self, ORCHARD + Vector3(10, g, 12), 9.0, 22)
	Grass.patch(self, Vector3(-40, g, 98), 8.0, 18)
	Grass.patch(self, Vector3(-96, g, 46), 7.0, 14)
	Grass.patch(self, Vector3(PADDOCK.x + 18, g, PADDOCK.z + 18), 7.0, 16)
	Grass.patch(self, FARM + Vector3(16, g, -26), 7.0, 14)
	Grass.patch(self, Vector3(40, g, -90), 7.0, 12)


# ====================================================================== people

func _people() -> void:
	var g := G
	var w = world
	var sq: Vector3 = spot("square")
	w.dulcie = w._npc(self, "Harbormaster Dulcie", {"skin": Color("7a4a2e"), "shirt": Color("2b4a8a"), "pants": Color("e8e2d0"), "hair": Color("1d140e"), "hair_style": "long", "hat": "captain", "hat_color": Color("f7f3ea"), "scale": 1.15}, Vector3(-121, 1.0, WEST_DOCK_Z - 1.5), Callable(w, "_talk_dulcie"))
	w.dulcie.important = not Game.flag("met_dulcie")
	w.dulcie.rotation.y = -PI * 0.5
	var kn: Vector3 = spot("kettle_npc")
	w.shop_npc = w._npc(self, "Mama Kettle", {"skin": Color("f2c6a0"), "shirt": Color("e0453a"), "pants": Color("5a4a6b"), "hair": Color("c9c3d6"), "hair_style": "bun", "apron": Color("ffffff"), "wide": 1.35}, kn, Callable(w, "_talk_shop"))
	w.shop_npc.rotation.y = deg_to_rad(face_cc_deg(kn))
	w._npc(self, "Felix the Bard", {"skin": Color("f5d0b0"), "shirt": Color("4fa83d"), "pants": Color("8a5a2b"), "hair": Color("f2c230"), "hair_style": "short", "hat": "straw"}, sq + sq_in * 3.4 + sq_tg * 3.2, Callable(w, "_talk_felix"))
	var zp: Vector3 = spot("zola")
	w._npc(self, "Madame Zola", {"skin": Color("c98b5e"), "shirt": Color("5b3a7a"), "pants": Color("2b1d3a"), "hair": Color("161018"), "hair_style": "long", "hat": "wizard", "hat_color": Color("8e5bb5"), "glasses": true}, zp - (CC - zp).normalized() * 4.4, Callable(w, "_talk_zola"))
	w._npc(self, "Toby", {"skin": Color("8d5a3b"), "shirt": Color("f28a1e"), "pants": Color("3b5f8a"), "hair": Color("1d140e"), "hair_style": "short", "scale": 0.72}, sq - sq_in * 2.6 - sq_tg * 3.6, Callable(w, "_talk_toby"))
	PropsScript.signpost(self, Vector3(-112, g, WEST_DOCK_Z - 5.0), "Notice board", [
		"WINDMERE NOTICE BOARD",
		"LOST: one (1) parrot. Answers to 'Admiral'. Does NOT answer to 'Admiral'.",
		"{Cur} wanted! Kettle's Everything Shop pays in... goods. Kettle's sells goods.",
		"Have you seen the GLOAMWING? Do NOT approach. Do NOT feed. Do NOT try to ride it, Gerald.",
		"HORSES are NOT boats. Please stop asking Dulcie to moor them. -- Mgmt",
		"ZIP LINE riders: please land ON the haystack, not the Fish Market. -- Brill",
	], 90)
	# --- the pastoral folk (outside the walls)
	clementine = w._npc(self, "Clementine", {"skin": Color("f5d0b0"), "shirt": Color("e86a9a"), "pants": Color("3b5f8a"), "hair": Color("d97a3b"), "hair_style": "long", "hat": "straw", "apron": Color("fbf6ea")}, STABLE + Vector3(0, g, -8.5), talk_clementine)
	clementine.important = not Game.flag("met_clementine")
	w._npc(self, "Farmer Oats", {"skin": Color("e8b896"), "shirt": Color("c8402f"), "pants": Color("3b5f8a"), "hair": Color("c9c3d6"), "beard": Color("e8e2d0"), "hat": "straw", "wide": 1.25}, FARM + Vector3(-9.5, g, 12), talk_oats)
	w._npc(self, "Bea the Beekeeper", {"skin": Color("8d5a3b"), "shirt": Color("ffd23f"), "pants": Color("fbf6ea"), "hair": Color("1d140e"), "hair_style": "bun", "hat": "fisher", "hat_color": Color("fbf6ea"), "glasses": true}, ORCHARD + Vector3(-10, g, 10.5), talk_bea)
	pip = w._npc(self, "Pip the Shepherd", {"skin": Color("f2c6a0"), "shirt": Color("4fa83d"), "pants": Color("8a5a2b"), "hair": Color("f2c230"), "hair_style": "spiky", "scale": 0.75}, PEN + Vector3(-12.5, g + 0.5, 3), talk_pip)
	pip.important = not Game.flag("wm_lamb_done")
	lou = w._npc(self, "Lamplighter Lou", {"skin": Color("e8b896"), "shirt": Color("3b3b4a"), "pants": Color("2b2f45"), "hair": Color("c9c3d6"), "beard": Color("c9c3d6"), "hat": "fisher", "hat_color": Color("2b2f45"), "scale": 0.95}, sq + sq_in * 2.4 - sq_tg * 1.6 + Vector3(0, City.top_y(0) - g, 0) * 0.0, talk_lou)
	lou.important = not Game.flag("sq_lamplighter_done")
	lou.visible = false
	_spawn_lamb()


func _lamb_home() -> Vector3:
	return PEN + Vector3(-9, G, 4)


func _spawn_lamb() -> void:
	var home := _lamb_home()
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
			["Clementine", "And if you want to bring one on a trip, ride it right onto the dock where your boat's moored. Old Rudder will LOVE it."],
			["Old Rudder (from far away)", "I WILL NOT."],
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
			["Pip", "LAMBERT! You found him! At the very TOP of the city, by the CATHEDRAL?! He thinks he's a goat. He's not a goat, Lambert!"],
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
		["Pip", "Can you find him? Try somewhere high. The HIGHEST place in all of Windmere. He's very ambitious."],
	])
	Game.set_flag("wm_lamb_asked")
	if is_instance_valid(lamb):
		lamb.important = true


func talk_lamb() -> void:
	if Game.flag("wm_lamb_found"):
		Game.say([["Lambert", ["Baa.", "Baa. (He is very pleased with himself.)", "Baaa? (He's looking at the goats with envy.)"].pick_random()]])
		return
	await Game.say([["Lambert", "Baa! (A lamb, in the summit garden beside the cathedral. He looks extremely proud of himself.)"], ["Wren", "Come on, Lambert. Pip's worried sick."], ["★", "Lambert trots off home, round and round and down the spiral road. You decide not to ask how he got up here."]])
	Game.set_flag("wm_lamb_found")
	var home := _lamb_home()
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
			await Game.say([["Lamplighter Lou", "All four! Look at Gull Square glow. Here, you've earned this."]])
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
		["Lamplighter Lou", "Four lamps round Gull Square. Could you light them for me? Just touch each globe."],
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


# ====================================================================== for other systems

## living_world.gd: where the tavern, signs, bell and villager routes go (local).
func lw_spots() -> Dictionary:
	var y0: float = City.top_y(0)
	var tp: Vector3 = spot("tavern_porch")
	var tyaw: float = spot("tavern_yaw").x
	var tf := Vector3(sin(deg_to_rad(tyaw)), 0, cos(deg_to_rad(tyaw)))
	var tr := Vector3(cos(deg_to_rad(tyaw)), 0, -sin(deg_to_rad(tyaw)))
	var gate_in := City.pol(80.0, 168.0, y0)
	var gate_out := Vector3(-99, G, 3.5)
	var signs: Array = []
	for p in stalls:
		signs.append((p as Vector3) + Vector3(0, 2.0, 0))
	return {
		"tavern": tp, "tavern_yaw": tyaw, "tavern_sign": tp - tf * 1.8 + Vector3(0, 3.6, 0),
		"benches": [tp - tr * 1.8, tp + tr * 1.8],
		"kettle_sign": spot("kettle_sign"), "kettle_bell": spot("kettle_bell"), "stall_signs": signs,
		# Brill: fish stall on the quay by day, the Salty Gull porch in the evening, home upstairs
		"brill": [Vector3(-100, G, -0.6), gate_out, gate_in, City.pol(70.5, 176.0, y0), tp + tf * 1.4 + tr * 1.2, spot("tavern") + tf * 3.9 - tr * 2.6],
		# Plum: market stalls -> the Salty Gull -> home on the ring road
		"plum": [City.pol(66.8, 145.0, y0), City.pol(67.0, 172.0, y0), City.pol(67.0, 183.0, y0), tp + tf * 1.4 - tr * 1.4, City.pol(74.0, 190.0, y0)],
		# Wynn: her porch bench up the ring road
		"wynn": [City.pol(70.5, 132.0, y0), City.pol(70.5, 127.0, y0), City.pol(72.5, 124.0, y0), City.pol(74.5, 124.0, y0)],
		"wynn_bench": City.pol(72.4, 124.6, y0), "wynn_bench_yaw": 124.0,
		# Jory: dock -> Fish Market -> crates, home on the quay
		"jory": [Vector3(-112, G, 7.0), Vector3(-104, G, 6.5), Vector3(-103, G, -4.5), Vector3(-104, G, 6.5), Vector3(-109, G, 12.0), Vector3(-108, G, 15.5)],
		# Ned: the harbour road at night, quay to gate and in to the square
		"ned": [Vector3(-108, G, 15.0), Vector3(-108, G, 7.0), gate_out, City.pol(76.0, 170.0, y0)],
		"views": {
			"market": [City.pol(58.0, 166.0, y0 + 0.3) + Vector3(0, 0, 0), spot("square")],
			"tavern": [tp + tf * 7.0 + tr * 3.0, spot("tavern") + Vector3(0, 1, 0)],
			"kettle": [spot("kettle_npc") + (CC - spot("kettle_npc")).normalized() * 5.5, spot("kettle_bell") + Vector3(0, 1.5, 0)],
			"bees": [hive_spot() + Vector3(0, 0, -6), hive_spot()],
			"ned": [Vector3(-96, G + 0.3, 12), Vector3(-106, G + 1.0, 4)],
		},
	}


## Roof probe points (local) for living_world's roof cats.
func roof_probes() -> Array:
	return [spot("kettle"), spot("tavern"), City.pol(56.0, 100.0, 0.0)]


func debug_views() -> Array:
	var c := global_position
	# --only=08n: the Naval Yard, and Old Rudder with every upgrade fitted
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only=08n"):
			for u in load("res://scripts/ship_upgrades.gd").UPGRADES:
				Game.flags["ship_" + str(u[0])] = true
			Game.flags["ship_sail_worn"] = "sunset"
			load("res://scripts/ship_upgrades.gd").refresh()
	var y0: float = City.top_y(0)
	var sq: Vector3 = spot("square")
	var K: Vector3 = City.pol(0, 0, City.top_y(3))
	var views := [
		{"name": "08n_naval_yard", "pos": c + Vector3(-96, G + 0.3, 40), "yaw": look_yaw(Vector3(-96, 0, 40), Vector3(-118, 0, 28)), "pitch": -0.18},
		{"name": "08n2_ship_upgrades", "boat": true, "pos": c + Vector3(-150, 0, 40), "heading": PI * 0.5, "yaw": PI * 0.5 + PI * 0.75, "pitch": -0.25},
		{"name": "08n3_ship_night", "boat": true, "pos": c + Vector3(-150, 0, 40), "heading": PI * 0.5, "yaw": PI * 0.5 + PI * 0.75 + PI * 0.4, "pitch": -0.2, "time": 22.0},
		{"name": "08b_wm_harbor", "pos": c + Vector3(-112, G + 0.3, 16), "yaw": look_yaw(Vector3(-112, 0, 16), Vector3(-90, 0, -4)), "pitch": 0.05},
		{"name": "08c_wm_stable", "pos": c + STABLE + Vector3(30, G + 0.3, 4), "yaw": look_yaw(STABLE + Vector3(30, 0, 4), Vector3(40, 0, 62)), "pitch": -0.12},
		{"name": "08d_wm_sea", "boat": true, "pos": c + Vector3(-200, 0, 30), "heading": PI * 0.5, "yaw": look_yaw(Vector3(-200, 0, 30), CC), "pitch": 0.05},
		{"name": "08e_wm_summit", "pos": c + K + Vector3(-16, 0.3, 6), "yaw": look_yaw(K + Vector3(-16, 0, 6), K), "pitch": 0.12},
		{"name": "08f_wm_farm", "pos": c + FARM + Vector3(-16, G + 0.3, 20), "yaw": look_yaw(FARM + Vector3(-16, 0, 20), FARM + Vector3(6, 0, 0)), "pitch": -0.18},
		{"name": "08g_wm_town", "pos": c + sq - sq_in * 2.0 + sq_tg * 8.0 + Vector3(0, 0.3, 0), "yaw": look_yaw(sq + sq_tg * 8.0, sq + sq_in * 6.0), "pitch": -0.05},
		{"name": "08h_wm_lamps_night", "pos": c + sq - sq_in * 7.0 + Vector3(0, 0.3, 0), "yaw": look_yaw(sq - sq_in * 7.0, sq), "pitch": -0.1, "time": 22.0},
		{"name": "08i_wm_nave", "pos": c + K + Vector3(-8, 0.3, 0), "yaw": look_yaw(K + Vector3(-8, 0, 0), K + Vector3(10, 0, 0)), "pitch": 0.1},
		{"name": "08j_wm_rose_night", "pos": c + K + Vector3(-24, 0.3, 0), "yaw": look_yaw(K + Vector3(-24, 0, 0), K), "pitch": 0.25, "time": 22.5},
		{"name": "08k_wm_hearth", "pos": c + City.pol(50.0, 262.0, City.top_y(1) + 0.3), "yaw": look_yaw(City.pol(50.0, 262.0), City.pol(50.0, 300.0)), "pitch": 0.0},
		{"name": "08l_wm_lantern", "pos": c + City.pol(30.0, 50.0, City.top_y(2) + 0.3), "yaw": look_yaw(City.pol(30.0, 50.0), City.pol(34.0, 82.0)), "pitch": 0.0},
		{"name": "08m_wm_aerial", "pos": c + City.pol(150.0, 200.0, 70.0), "yaw": look_yaw(City.pol(150.0, 200.0), CC), "pitch": -0.38},
		{"name": "08o_wm_belfry", "pos": c + spot("belfry") + Vector3(0, 0.3, 0), "yaw": look_yaw(spot("belfry"), Vector3(-104, 0, -20)), "pitch": -0.3},
		# the parkour town (windmere_parkour.gd)
		{"name": "08q_pk_street", "pos": c + City.pol(68.6, 70.0, y0 + 0.3), "yaw": look_yaw(City.pol(68.6, 70.0), City.pol(76.0, 95.0)), "pitch": 0.15},
		{"name": "08r_pk_roofs", "pos": c + City.pol(79.0, 95.0, y0 + 9.6), "yaw": look_yaw(City.pol(79.0, 95.0), City.pol(79.0, 130.0)), "pitch": -0.1},
		{"name": "08s_pk_bridge", "pos": c + City.pol(72.0, 90.0, City.top_y(1) + 4.7), "yaw": look_yaw(City.pol(72.0, 90.0), City.pol(50.0, 90.0)), "pitch": 0.05},
		{"name": "08t_pk_gullwing", "pos": c + City.pol(68.6, 350.0, y0 + 0.3), "yaw": look_yaw(City.pol(68.6, 350.0), City.pol(77.0, 330.0)), "pitch": 0.4},
		{"name": "08u_pk_gull_top", "pos": c + City.pol(73.0, 330.0, y0 + 26.0), "yaw": look_yaw(City.pol(77.0, 330.0), CC), "pitch": -0.35},
		{"name": "08v_pk_water", "pos": c + City.pol(50.0, 112.0, City.top_y(1) + 0.3), "yaw": look_yaw(City.pol(50.0, 112.0), City.pol(56.0, 120.0)), "pitch": 0.4},
		{"name": "08w_pk_aerial", "pos": c + City.pol(60.0, 120.0, 55.0), "yaw": look_yaw(City.pol(60.0, 120.0), CC), "pitch": -0.55},
		{"name": "08y_pk_aqueduct", "pos": c + City.pol(50.0, 75.0, City.top_y(1) + 0.3), "yaw": look_yaw(City.pol(50.0, 75.0), City.pol(40.0, 55.0)), "pitch": 0.3},
		{"name": "08z_pk_windmill", "pos": c + spot("windmill") + Vector3(4, 0.3, 16), "yaw": look_yaw(spot("windmill") + Vector3(4, 0, 16), spot("windmill")), "pitch": 0.35},
		{"name": "08za_pk_cistern", "pos": c + City.pol(69.0, 48.0, y0 + 0.3), "yaw": look_yaw(City.pol(69.0, 48.0), City.pol(63.9, 55.0)), "pitch": 0.45},
		{"name": "08zb_pk_battlements", "pos": c + City.pol(83.6, 100.0, y0 + 7.3), "yaw": look_yaw(City.pol(83.6, 100.0), City.pol(83.6, 125.0)), "pitch": -0.05},
		{"name": "08zc_pk_aq_walk", "pos": c + City.pol(30.0, 55.0, 19.2), "yaw": look_yaw(City.pol(30.0, 55.0), City.pol(60.0, 55.0)), "pitch": -0.2},
		{"name": "08zd_pk_sea_north", "boat": true, "pos": c + City.pol(190.0, 300.0, 0.0), "heading": 0.0, "yaw": look_yaw(City.pol(190.0, 300.0), CC), "pitch": 0.08},
		{"name": "08zf_pk_night", "pos": c + City.pol(30.0, 55.0, 19.2), "yaw": look_yaw(City.pol(30.0, 55.0), City.pol(70.0, 75.0)), "pitch": -0.25, "time": 21.5},
		{"name": "08zg_pk_loft", "pos": c + City.pol(74.0, 15.0, y0 + 6.8), "yaw": look_yaw(City.pol(74.0, 15.0), City.pol(79.0, 0.0)), "pitch": 0.1},
		{"name": "08x_pk_summit_bridge", "pos": c + City.pol(30.0, 100.0, City.top_y(2) + 6.4), "yaw": look_yaw(City.pol(30.0, 100.0), CC), "pitch": 0.1},
		{"name": "08p_wm_ring_road", "pos": c + City.pol(68.9, 140.0, y0 + 0.3), "yaw": look_yaw(City.pol(68.9, 140.0), City.pol(68.9, 115.0)), "pitch": 0.0},
	]
	return views + (side.debug_views() if side else [])
