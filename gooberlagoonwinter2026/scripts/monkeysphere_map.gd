extends RefCounted
## Monkeysphere Island's course as data: the ground's shape, the track ribbons,
## decks, bumpers, rails, boost pads, springs, cannons, checkpoints and banana
## spots, plus the few queries the balls need. No nodes, no physics engine:
## monkeysphere_island.gd draws it, monkeysphere_ball.gd rolls on it.
## All positions are local to the island (north = -z, the dock's side).

const Ribbon = preload("res://scripts/monkeysphere_ribbon.gd")

const G := 2.0                 # ground level
const FLAT_R := 94.0           # flat ground out to here, then the beach
const RAIL_R := 101.0          # the island's outer rail
const LAND_R := 106.0
const SEA_Y := -0.4            # a ball whose centre is below this is in the sea
const TOWER_R := 7.0
const SUMMIT_Y := 50.0
const SUMMIT_R := 12.0
const RING_R := 48.0
const RING_Y := 16.0
const BOWL := Vector3(-66, 0, 0)
const ARENA := Vector3(74, 0, 0)
const ARENA_R := 19.0
const GARDEN := Vector3(-28, 0, 64)
const ISLET := Vector3(84, 3, -84)
const CROWN := Vector3(0, 43, 78)
const GATE_Z := -99.0          # the arch at the root of the dock: ball country starts inland of it
const DOCK_W := 3.2            # half width of the dock / gate
const HUMPS := [[Vector2(24, -70), 2.6, 7.0], [Vector2(40, -78), 3.2, 8.0], 
	[Vector2(-14, 74), 3.0, 7.0], [Vector2(24, 72), 2.4, 6.5]]
const CELL := 7.0              # spatial hash cell (bigger than any half width)

var ribbons: Array = []
var decks: Array = []          # {"c": Vector3 (top centre), "r", "rail": bool, "gaps": [[bearing deg, half width deg]], "col"}
var posts: Array = []          # {"p": Vector3 foot, "r", "h", "bounce": m/s (0 = a plain post), "pop": float (visual)}
var rails: Array = []          # {"c": Vector3, "r", "y0", "y1", "gaps": [[bearing deg, half width deg]]}
var gpads: Array = []          # ground boost pads {"p": Vector3, "yaw": deg, "hw", "hl", "speed"}
var springs: Array = []        # {"p": Vector3, "r", "to": Vector3, "apex"}
var cannons: Array = []        # {"p": Vector3, "r", "to": Vector3, "apex", "late"}
var checkpoints: Array = []    # {"p": Vector3, "yaw": deg, "r"}
var bananas: Array = []        # [Vector3, value]
var goals: Array = []          # places aimless monkeys wander to
var cars: Array = []           # {"p", "v", "yaw", "goal", "t", "spin"} bumper cars
var ring
var _hash := {}                # Vector3i -> PackedInt32Array of (ribbon index << 16 | sample)


func build() -> void:
	_tracks()
	_decks()
	_furniture()
	for ri in ribbons.size():
		_register(ri)
	_checkpoints()
	_bananas()


# ====================================================================== ground

static func ground(x: float, z: float) -> float:
	var r := sqrt(x * x + z * z)
	var y := G
	if r > FLAT_R:
		y = lerpf(G, 0.9, smoothstep(FLAT_R, LAND_R, r))
		if r > LAND_R:
			y -= (r - LAND_R) * 1.5
		return y
	for h in HUMPS:
		var c: Vector2 = h[0]
		var dx := x - c.x
		var dz := z - c.y
		var d2 := dx * dx + dz * dz
		var sg: float = h[2]
		if d2 < sg * sg * 9.0:
			y += float(h[1]) * exp(-d2 / (sg * sg))
	var bx := x - BOWL.x
	var bz := z - BOWL.z
	var bd2 := bx * bx + bz * bz
	if bd2 < 900.0:
		var d := sqrt(bd2)
		y += 5.0 * exp(-pow((d - 15.0) / 4.4, 2.0))
	return y


static func ground_n(x: float, z: float) -> Vector3:
	var e := 0.35
	return Vector3(ground(x - e, z) - ground(x + e, z), 2.0 * e, ground(x, z - e) - ground(x, z + e)).normalized()


## True when the ground around here is simply flat (saves the normal).
static func is_flat(x: float, z: float) -> bool:
	if x * x + z * z > FLAT_R * FLAT_R:
		return false
	for h in HUMPS:
		var c: Vector2 = h[0]
		var sg: float = float(h[2]) * 3.0
		if absf(x - c.x) < sg and absf(z - c.y) < sg:
			return false
	return absf(x - BOWL.x) > 30.0 or absf(z - BOWL.z) > 30.0


# ====================================================================== tracks

func _ribbon(id: String, a: String, b: String, rail: String):
	var r = Ribbon.new()
	r.id = id
	r.col = Color(a)
	r.col2 = Color(b)
	r.rail_col = Color(rail)
	ribbons.append(r)
	return r


func _tracks() -> void:
	# RED: the Loop Express. Two loops, a corkscrew and the long way round the south
	var r = _ribbon("red", "ff5a4e", "ff7a66", "e0352f")
	r.start(Vector3(20, G + 0.04, 20), 45.0, 4.6)
	r.straight(14.0).pad(5.0, 12.0, 24.0)
	r.straight(20.0)
	var s0: float = r.here()
	r.straight(14.0).pad(s0 + 2.0, s0 + 10.0, 27.0)
	r.loop(9.0, 9.4)
	r.straight(6.0)
	r.to(Vector3(34, 7.0, 95), -72.0, 0.02, 1.05)
	s0 = r.here()
	r.to(Vector3(17, 7.6, 100), -90.0)
	r.pad(s0 + 4.0, s0 + 12.0, 28.0)
	r.loop(11.0, 9.6)
	r.straight(7.0)
	s0 = r.here()
	r.straight(6.0).pad(s0, s0 + 5.0, 26.0)
	r.screw(36.0, 5.6)
	r.to(Vector3(-60, 10.5, 66), -150.0, 0.0, 1.1)
	r.to(Vector3(-64, 9.5, 42), 180.0, -0.1)
	r.to(Vector3(-25, G + 0.04, 15.5), 122.0, 0.0, 1.1)
	r.bake()

	# BLUE: the Peel Slide, round and round the tower from the summit
	r = _ribbon("blue", "4fa3ff", "7cbcff", "2f6fd0")
	r.start(Vector3(0, SUMMIT_Y + 0.04, -SUMMIT_R + 1.0), 180.0, 3.5)
	r.to(Vector3(9.0, 46.0, -20.1), 65.8, -0.1)
	s0 = r.here()
	r.helix(Vector3.ZERO, 3.1, 6.0)
	for k in 4:
		r.pad(s0 + 40.0 + k * 100.0, s0 + 47.0 + k * 100.0, 23.0)
	r.to(Vector3(29.0, G + 0.04, 6.0), 25.0, 0.0)
	r.bake()

	# GREEN: the Gully, a half-pipe down the west side into the bowl
	r = _ribbon("green", "49c46a", "6cd88a", "2a9a55")
	r.start(Vector3(-SUMMIT_R + 1.0, SUMMIT_Y + 0.04, 0), -90.0, 4.0)
	r.straight(5.0, -0.06)
	r.pipe = 5.2
	r.w = 5.0
	r.straight(3.0, -0.1)
	r.to(Vector3(-40, 42, -16), -110.0, -0.28)
	r.to(Vector3(-72, 33, -30), -60.0, -0.22)
	s0 = r.here()
	r.to(Vector3(-91, 25, -2), 0.0, -0.26)
	r.pad(s0 + 4.0, s0 + 10.0, 24.0)
	r.to(Vector3(-80, 15, 24), 90.0, -0.28, 1.1)
	r.to(Vector3(-65, 8.6, 13), 180.0, -0.2, 1.1)
	r.bake()

	# PURPLE: the climb from the plaza up to the Ring Road
	r = _ribbon("purple", "a06bff", "ba92ff", "7a3fe0")
	var a0 := deg_to_rad(20.0)
	r.start(Vector3(sin(a0) * 34.0, G + 0.04, cos(a0) * 34.0), -70.0, 3.6)
	r.straight(1.0, 0.04)
	s0 = r.here()
	r.helix(Vector3.ZERO, 0.71, 15.6)
	for k in 3:
		r.pad(s0 + 8.0 + k * 46.0, s0 + 15.0 + k * 46.0, 24.0)
	var a1 := deg_to_rad(100.0)
	r.rail_r = false
	r.to(Vector3(sin(a1) * 45.5, 16.0, cos(a1) * 45.5), 10.0, 0.0)
	r.bake()

	# GOLD: the Ring Road, a banked speedway with gaps to dive out of
	ring = _ribbon("gold", "ffc83d", "ffd86b", "ff8a1e")
	ring.closed = true
	ring.w = 5.0
	var cnt := int(TAU * RING_R / 0.4)
	for i in cnt + 1:
		var a := deg_to_rad(180.0) - TAU * i / cnt
		# (gaps in the outer rail at the four compass points)
		var bearing := fposmod(rad_to_deg(a), 90.0)
		ring.rail_l = not (bearing < 9.0 or bearing > 81.0)
		ring._add(Vector3(sin(a) * RING_R, RING_Y, cos(a) * RING_R))
	for k in 6:
		var q := TAU * RING_R * (k + 0.5) / 6.0
		ring.pad(q - 4.0, q + 4.0, 27.0)
	ring.bake()

	# YELLOW: the ski jump off the summit, over the Ring Road into the bumper cars
	r = _ribbon("yellow", "fff07a", "fff6b0", "ffb020")
	r.start(Vector3(SUMMIT_R - 1.0, SUMMIT_Y + 0.04, 0), 90.0, 3.8)
	r.straight(17.0, -0.04)
	r.to(Vector3(55, 27, 0), 90.0, -0.35)
	r.to(Vector3(65, 27.4, 0), 90.0, 0.4)
	r.end_arc = {"to": Vector3(78, G + 1.2, 0), "apex": 34.0}
	r.bake()

	# WHITE: the Skinny, a bare beam out to the Crown (the hard way)
	r = _ribbon("white", "fffaf0", "e9dcc0", "ffffff")
	r.rail_l = false
	r.rail_r = false
	r.start(Vector3(0, SUMMIT_Y + 0.04, SUMMIT_R - 0.6), 0.0, 2.0)
	r.to(Vector3(0, 47, 38), 0.0, -0.05)
	r.bake()

	# ORANGE: the Big Leap out to Far Banana islet
	r = _ribbon("orange", "ff9a3c", "ffb266", "e06a10")
	r.start(Vector3(34, G + 0.04, -34), 135.0, 5.0)
	r.straight(22.0).pad(6.0, 18.0, 28.0)
	r.straight(9.0, 0.2)
	r.straight(8.0, 0.62)
	r.end_arc = {"to": ISLET + Vector3(0, 1.2, 0), "apex": 22.0}
	r.bake()


	# TEAL: the Wiggle, a banked snake over the north-west lawns to the bowl
	r = _ribbon("teal", "2ec4b6", "5fd8cc", "148a86")
	r.start(Vector3(-8, G + 0.04, -66), -90.0, 4.4)
	r.straight(10.0, 0.03).pad(4.0, 10.0, 25.0)
	r.to(Vector3(-36, 6.0, -78), -90.0, 0.06, 1.1)
	s0 = r.here()
	r.to(Vector3(-58, 8.5, -60), -60.0, 0.0, 1.2)
	r.pad(s0 + 4.0, s0 + 10.0, 25.0)
	r.to(Vector3(-82, 7.5, -50), -20.0, -0.04, 1.2)
	r.to(Vector3(-74, G + 0.04, -25), 25.0, -0.02, 1.0)
	r.bake()


func _decks() -> void:
	decks.append({"id": "summit", "c": Vector3(0, SUMMIT_Y, 0), "r": SUMMIT_R, "rail": true, "col": Color("efc878"),
		"gaps": [[180.0, 22.0], [-90.0, 24.0], [90.0, 22.0], [0.0, 12.0]]})
	decks.append({"id": "islet", "c": ISLET, "r": 11.0, "rail": true, "col": Color("efc878"), "gaps": []})
	decks.append({"id": "step1", "c": Vector3(0, 46.6, 44), "r": 5.4, "rail": false, "col": Color("ffd0e0"), "gaps": []})
	decks.append({"id": "step2", "c": Vector3(0, 44.8, 60.5), "r": 5.0, "rail": false, "col": Color("d0e8ff"), "gaps": []})
	decks.append({"id": "crown", "c": CROWN, "r": 6.5, "rail": true, "col": Color("ffd23f"), "gaps": [[180.0, 60.0]]})


func _furniture() -> void:
	for dk in decks:
		var c: Vector3 = dk["c"]
		if c.length() > 20.0 and c.y > 10.0:
			var f := ground(c.x, c.z)
			posts.append({"p": Vector3(c.x, f, c.z), "r": 1.3, "h": c.y - f - 1.4, "bounce": 0.0, "pop": 0.0, "kind": "column"})
	rails.append({"id": "shore", "c": Vector3.ZERO, "r": RAIL_R, "y0": -1.0, "y1": 2.6, "gaps": [[180.0, rad_to_deg(DOCK_W / RAIL_R)]]})
	rails.append({"id": "arena", "c": Vector3(ARENA.x, G, ARENA.z), "r": ARENA_R, "y0": 1.0, "y1": 3.2, "gaps": [[-90.0, 24.0]]})
	posts.append({"p": Vector3(0, 0, 0), "r": TOWER_R, "h": SUMMIT_Y - 1.0, "bounce": 0.0, "pop": 0.0, "kind": "tower"})
	# the garden: springy mushrooms
	for k in 9:
		var a := k * 2.4
		var rr := 5.0 + sqrt(float(k)) * 2.9
		_bumper(GARDEN + Vector3(cos(a) * rr, 0, sin(a) * rr), 1.5, 13.0)
	# a few on the plaza's edge, round the arena mouth and on the islet
	for a in [-150.0, -20.0, 70.0, 110.0]:
		var d := Ribbon.dir_of(a)
		_bumper(Vector3(d.x * 40.0, 0, d.z * 40.0), 1.3, 12.0)
	for p in [Vector3(66, 0, -8), Vector3(66, 0, 8), Vector3(82, 0, -9), Vector3(82, 0, 9)]:
		_bumper(p, 1.3, 13.0)
	for k in 5:
		var d2 := Ribbon.dir_of(k * 72.0 + 36.0)
		posts.append({"p": ISLET + d2 * 7.5, "r": 1.2, "h": 2.2, "bounce": 12.0, "pop": 0.0, "kind": "bumper"})
	# ground boost pads: the welcome straight and the lanes out of the plaza
	_gpad(Vector3(0, G, -84), 0.0)
	_gpad(Vector3(0, G, -62), 0.0)
	_gpad(Vector3(8, G, 50), 0.0)
	_gpad(Vector3(44, G, -4), 90.0)
	_gpad(Vector3(-44, G, 0), -90.0)
	_gpad(Vector3(20, G, -58), 150.0)
	# springs: back up from the low places
	springs.append({"p": Vector3(BOWL.x, G, BOWL.z), "r": 2.2, "to": Vector3(-47, RING_Y + 2.0, 0), "apex": 26.0})
	springs.append({"p": GARDEN + Vector3(0, G, 0), "r": 2.0, "to": Vector3(-14, RING_Y + 2.0, 44.6), "apex": 27.0})
	springs.append({"p": Vector3(8, G, 84), "r": 2.2, "to": Vector3(8, RING_Y + 2.0, 46.5), "apex": 27.0})
	springs.append({"p": Vector3(-46, G, -58), "r": 2.2, "to": Vector3(-32.5, RING_Y + 2.0, -34), "apex": 26.0})
	# cannons
	cannons.append({"p": Vector3(-6.6, G, -13.2), "r": 2.0, "to": Vector3(-2.5, SUMMIT_Y + 1.2, -4.5), "apex": 59.0, "late": 0.7, "yaw": 180.0})
	cannons.append({"p": ISLET, "r": 2.0, "to": Vector3(34, RING_Y + 2.2, -34), "apex": 32.0, "late": 0.0, "yaw": -45.0})
	cannons.append({"p": Vector3(87, G, 10), "r": 2.0, "to": Vector3(6, SUMMIT_Y + 1.2, 4), "apex": 63.0, "late": 0.0, "yaw": -90.0})
	cannons.append({"p": CROWN + Vector3(0, 0, 2.5), "r": 1.7, "to": Vector3(BOWL.x, G + 1.2, BOWL.z + 8.0), "apex": 56.0, "late": 0.0, "yaw": -130.0})
	for k in 5:
		var d3 := Ribbon.dir_of(k * 72.0)
		cars.append({"p": Vector3(ARENA.x, G, ARENA.z) + d3 * 10.0, "v": Vector3.ZERO, "yaw": deg_to_rad(k * 72.0), "goal": ARENA, "t": 0.0, "bonk": 0.0})
	goals = [Vector3(0, G, -30), Vector3(24, G, -14), Vector3(-26, G, -8), Vector3(-20, G, 24), Vector3(0, G, -70), Vector3(62, G, 0),
		Vector3(74, G, 6), Vector3(-28, G, 56), Vector3(-66, G, 4), Vector3(22, G, -56), Vector3(20, G, 22), Vector3(13, G, 31),
		Vector3(33, G, -33), Vector3(-6.6, G, -13.2), Vector3(-40, G, -34), Vector3(8, G, 60), Vector3(44, G, 22), Vector3(-11, G, -66)]


func _bumper(p: Vector3, r: float, bounce: float) -> void:
	posts.append({"p": Vector3(p.x, ground(p.x, p.z), p.z), "r": r, "h": 2.2, "bounce": bounce, "pop": 0.0, "kind": "bumper"})


func _gpad(p: Vector3, yaw: float) -> void:
	gpads.append({"p": p, "yaw": yaw, "hw": 2.6, "hl": 4.0, "speed": 25.0})


func _register(ri: int) -> void:
	var r = ribbons[ri]
	for i in r.n:
		var c := _cell(r.P[i])
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					var k := c + Vector3i(dx, dy, dz)
					var arr: PackedInt32Array = _hash.get(k, PackedInt32Array())
					arr.append(ri << 16 | i)
					_hash[k] = arr


var _post_hash := {}

func hash_posts() -> void:
	_post_hash.clear()
	for po in posts:
		_hash_post(po)


func add_post(po: Dictionary) -> void:
	posts.append(po)
	_hash_post(po)


func _hash_post(po: Dictionary) -> void:
	var f: Vector3 = po["p"]
	var r: float = float(po["r"]) + 2.0
	for x in range(floori((f.x - r) / 8.0), floori((f.x + r) / 8.0) + 1):
		for z in range(floori((f.z - r) / 8.0), floori((f.z + r) / 8.0) + 1):
			var k := Vector2i(x, z)
			if not _post_hash.has(k):
				_post_hash[k] = []
			(_post_hash[k] as Array).append(po)


func posts_near(p: Vector3) -> Array:
	return _post_hash.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), [])


static func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))


## Ribbon samples near p: (ribbon index << 16 | sample).
func near(p: Vector3) -> PackedInt32Array:
	return _hash.get(_cell(p), PackedInt32Array())


## Is a bearing (degrees) inside one of a rail's gaps?
static func in_gap(gaps: Array, bearing: float) -> bool:
	for g in gaps:
		if absf(rad_to_deg(angle_difference(deg_to_rad(bearing), deg_to_rad(float(g[0]))))) < float(g[1]):
			return true
	return false


func ribbon(id: String):
	for r in ribbons:
		if r.id == id:
			return r
	return null


func deck(id: String):
	for d in decks:
		if d["id"] == id:
			return d
	return null


# ====================================================================== checkpoints, bananas

func _cp(p: Vector3, yaw: float, r := 8.0) -> void:
	checkpoints.append({"p": p, "yaw": yaw, "r": r})


func _cp_on(id: String, s: float) -> void:
	var r = ribbon(id)
	r.at(s)
	_cp(r.fp + r.fu * 0.1, rad_to_deg(atan2(r.ft.x, r.ft.z)), r.fw + 1.5)


func _checkpoints() -> void:
	_cp(Vector3(0, G, -90), 0.0, 10.0)
	_cp(Vector3(0, G, -44), 0.0, 10.0)
	_cp(Vector3(20, G, 14), 45.0, 7.0)
	_cp(Vector3(-32, G, 4), 90.0, 8.0)
	_cp(Vector3(36, G, -28), 135.0, 8.0)
	_cp(Vector3(3, SUMMIT_Y, 3), 0.0, 9.0)
	_cp(Vector3(62, G, 0), 90.0, 8.0)
	_cp(BOWL + Vector3(0, G, 6), 0.0, 8.0)
	_cp(GARDEN + Vector3(0, G, -15), 0.0, 8.0)
	_cp(ISLET + Vector3(3, 0, 3), -45.0, 8.0)
	_cp(CROWN + Vector3(0, 0, -2), 0.0, 5.0)
	_cp(Vector3(8, G, 70), 0.0, 8.0)
	_cp(Vector3(-13, G, -62), -90.0, 7.0)
	for k in 4:
		_cp_on("gold", TAU * RING_R * (k + 0.28) / 4.0)
	var red = ribbon("red")
	_cp_on("red", 112.0)
	_cp_on("red", 150.0)
	_cp_on("red", red.length - 100.0)
	_cp_on("red", red.length - 50.0)
	_cp_on("teal", 70.0)
	_cp_on("green", 62.0)
	_cp_on("blue", 130.0)
	_cp_on("blue", 290.0)


func _b(p: Vector3, v := 1) -> void:
	bananas.append([p, v])


func _bananas() -> void:
	var every := {"red": 7.5, "blue": 9.5, "green": 8.0, "purple": 9.0, "gold": 9.0, "yellow": 8.0, "white": 6.0, "orange": 6.0, "teal": 8.0}
	for r in ribbons:
		var st: float = every[r.id]
		var s := 6.0
		var k := 0
		while s < r.length - 3.0:
			r.at(s)
			var u: float = sin(k * 0.8) * (r.fw - 2.0) * 0.7
			if r.fc > 0.0:
				u = sin(k * 1.1) * 2.6
			if r.id == "white":
				u = 0.0
			_b(r.point(s, u, 1.25))
			s += st
			k += 1
	# the plaza, and the welcome straight
	for k in 14:
		var d := Ribbon.dir_of(k * 360.0 / 14.0 + 8.0)
		_b(Vector3(d.x * 17.0, G + 1.25, d.z * 17.0))
	for k in 12:
		_b(Vector3(sin(k * 0.9) * 2.0, G + 1.25, -92.0 + k * 4.6))
	# the arena, the bowl, the garden
	for k in 12:
		var d := Ribbon.dir_of(k * 30.0)
		_b(Vector3(ARENA.x + d.x * 13.0, G + 1.25, ARENA.z + d.z * 13.0))
	for k in 12:
		var d := Ribbon.dir_of(k * 30.0)
		var bp := BOWL + d * 9.5
		_b(Vector3(bp.x, ground(bp.x, bp.z) + 1.25, bp.z))
	for k in 10:
		var d := Ribbon.dir_of(k * 36.0)
		var gp := GARDEN + d * 15.0
		_b(Vector3(gp.x, ground(gp.x, gp.z) + 1.25, gp.z))
	# the humps
	for h in HUMPS:
		var c: Vector2 = h[0]
		for k in 5:
			var d := Ribbon.dir_of(k * 72.0)
			var hp := Vector3(c.x + d.x * 4.0, 0, c.y + d.z * 4.0)
			_b(Vector3(hp.x, ground(hp.x, hp.z) + 1.25, hp.z))
	# the summit and the islet; the hard places get big bunches
	for k in 8:
		var d := Ribbon.dir_of(k * 45.0 + 22.5)
		_b(Vector3(d.x * 8.0, SUMMIT_Y + 1.25, d.z * 8.0))
		_b(ISLET + Vector3(d.x * 5.0, 1.25, d.z * 5.0))
	for off in [Vector3(0, 0, -3.4), Vector3(-3, 0, 0), Vector3(3, 0, 0)]:
		_b(CROWN + off + Vector3(0, 1.5, 0), 5)
	_b(Vector3(0, 46.6 + 1.5, 44), 5)
	_b(Vector3(0, 44.8 + 1.5, 60.5), 5)
	_b(ISLET + Vector3(-7, 1.5, 0), 5)
	_b(GARDEN + Vector3(7, G + 1.5, 7), 5)
	# bananas hang in the air along the flights
	for f in [[ribbon("orange"), ribbon("orange").end_arc], [ribbon("yellow"), ribbon("yellow").end_arc]]:
		var a: Vector3 = f[0].point(f[0].length, 0.0, 1.1)
		var arc: Dictionary = make_arc(a, f[1]["to"], f[1]["apex"])
		for k in 5:
			_b(arc_pos(arc, arc["T"] * (k + 1) / 7.0))


# ====================================================================== flights

const ARC_G := 30.0

static func make_arc(a: Vector3, b: Vector3, apex: float, late := 0.0) -> Dictionary:
	var top := maxf(apex, maxf(a.y, b.y) + 1.0)
	var t1 := sqrt(2.0 * (top - a.y) / ARC_G)
	var t2 := sqrt(2.0 * (top - b.y) / ARC_G)
	return {"a": a, "b": b, "vy": ARC_G * t1, "T": t1 + t2, "late": late}


static func arc_pos(arc: Dictionary, t: float) -> Vector3:
	var a: Vector3 = arc["a"]
	var b: Vector3 = arc["b"]
	var k := clampf(t / float(arc["T"]), 0.0, 1.0)
	var late: float = arc["late"]
	if late > 0.0:
		k = smoothstep(late, 1.0, k)
	return Vector3(lerpf(a.x, b.x, k), a.y + float(arc["vy"]) * t - 0.5 * ARC_G * t * t, lerpf(a.z, b.z, k))
