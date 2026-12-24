extends Node3D
## "Cats of various sizes" (southern cell 1,6): a big two-sided island where
## 100 cats roam, from house cats to cats the size of a very large building.
## Once Wren has landed, every cat she gets a clear look at counts (Cats seen
## N/100, saved per cat); all 100 gives a Gem Container (c_cats), and then she
## may adopt one cat to sail with her (cats_adopt.gd).
##
## North is -z (both docks face Monkeysphere Island). A wide, slow river runs
## north from an oasis to the sea and splits the island in two:
##   west: the JUNGLE (giant buttress trees, palms, ferns, tall grass, vines,
##         meadows for the big cats, a stepped temple, ruins, root arches,
##         hollow logs and a stream),
##   east: the DESERT (cats_desert.gd: dunes, a great step pyramid with a tomb
##         inside, sphinx cats, obelisks, a colonnade, a mesa, reed boats).
## Three crossings: a stone bridge, stepping stones + reed boats, and a fallen
## giant tree. South of the oasis the jungle runs straight into the sand.
## Files: cats_data.gd (the 100 cats), cats_model.gd (mesh + pose shader),
## cats_sfx.gd (meows), cats_desert.gd (the desert half), cats_adopt.gd
## (adopting a cat). Tests: cats_steps.gd (side_test --steps=cats).
## Flags: cats_landed, cat_<id> (seen), c_cats (the Gem Container),
## catpet_<id> (the adopted cat).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Fx = preload("res://scripts/fx.gd")
const UI = preload("res://scripts/ui_kit.gd")
const PropsScript = preload("res://scripts/props.gd")
const Landmarks = preload("res://scripts/landmarks.gd")
const Data = preload("res://scripts/cats_data.gd")
const Model = preload("res://scripts/cats_model.gd")
const CatSfx = preload("res://scripts/cats_sfx.gd")
const Desert = preload("res://scripts/cats_desert.gd")
const Adopt = preload("res://scripts/cats_adopt.gd")
const Play = preload("res://scripts/cats_play.gd")

signal cat_seen(id: int)

const ISLAND_NAME := "Cats of various sizes"
const CELL := Vector2i(1, 6)
const R := 138.0                 # mean coastline radius
const SPOT_R := 190.0            # name card radius (Game.add_island_spot)
const G := 2.0
const ACTIVE_R := 470.0          # the cats sleep when the camera and Wren are further off
const SIGHT_LAYER := 1 << 10     # canopy sight blockers (Areas: only the cat sight rays see them)
const PER_STEP := 3              # unseen cats checked per physics step
const CHUNK := 80.0
const HALF := 85                 # height map: 2 m cells, -170..170

## the river: centre line x(z), half width, the oasis it rises from
const RIVER_W := 8.0
const OASIS := Vector2(10, 76)
const OASIS_R := 14.0
## docks: angle round the coast (radians, atan2(z, x)); jungle first
const DOCK_J := -2.05
const DOCK_D := -0.95

## jungle hills [x, z, radius, height]
const HILLS := [[-62.0, 0.0, 32.0, 7.0], [-102.0, -42.0, 24.0, 4.0], [-98.0, 52.0, 26.0, 4.0], [-38.0, 76.0, 20.0, 3.0], [-44.0, -96.0, 18.0, 3.0]]
const STREAMS := [
	[Vector2(-80, -14), Vector2(-79, -36), Vector2(-81, -60), Vector2(-90, -88), Vector2(-98, -112), Vector2(-104, -140)],
]
const TEMPLE := Vector2(-62, 0)
const PATHS := [
	# jungle (from its dock, the temple, the three crossings)
	[Vector2(-59, -114), Vector2(-60, -80), Vector2(-62, -45), Vector2(-62, -18)],
	[Vector2(-48, 3), Vector2(-28, 8), Vector2(-8, 12)],
	[Vector2(-62, 14), Vector2(-62, 46), Vector2(-50, 86), Vector2(-22, 106), Vector2(4, 108)],
	[Vector2(-62, -45), Vector2(-34, -58), Vector2(-14, -58)],
	[Vector2(-60, -80), Vector2(-38, -98), Vector2(-21, -104)],
	# desert (from its dock, the colonnade, the pyramid)
	[Vector2(68, -95), Vector2(62, -78)],
	[Vector2(40, -62), Vector2(10, -58)],
	[Vector2(78, -48), Vector2(80, -28)],
	[Vector2(10, -95), Vector2(40, -100), Vector2(66, -96)],
	[Vector2(28, 12), Vector2(38, 12)],
	[Vector2(30, 40), Vector2(26, 62), Vector2(24, 80)],
]
## the big cats' yards, glades and sun patios are planned at build time
## (_plan): [Vector2 centre, radius, zone]
## zones: 0 jungle, 1 desert
const BIG_JUNGLE := [94, 96, 97, 98, 83, 85, 87, 89, 91, 92, 93, 119]
const BIG_DESERT := [99, 95, 84, 86, 88, 90]
const PLAY_STATES := {
	"windup": true, "swipe": true, "shoulder": true, "cuddle": true, "zoomies": true,
	"seek_buddy": true, "play_buddy": true, "leapfrog": true, "biscuits": true,
	"spin_tail": true, "skunk_freeze": true, "seek_trough": true, "munch": true,
}
## cats in or at the tomb: id -> [local offset from the pyramid centre (feet), roam, perch, indoor]
const TOMB_CATS := {
	4: [Vector3(-6.0, 7.2, 8.6), 0.0, true, true],
	11: [Vector3(-1.0, 0.95, -1.0), 0.0, true, true],
	19: [Vector3(-2.6, 0.0, -7.6), 1.6, false, true],
	27: [Vector3(0.0, 0.0, -24.0), 0.0, true, true],
	47: [Vector3(4.0, 0.0, -3.0), 2.5, false, true],
	52: [Vector3(3.0, 7.2, 8.6), 0.0, true, true],
	33: [Vector3(-6.0, 1.2, -31.0), 0.0, true, false],
	57: [Vector3(6.0, 1.2, -31.0), 0.0, true, false],
}

const C_SAND := Color("f0dca0")
const C_FLOOR := Color("4f9a3d")
const C_FLOOR2 := Color("5aa846")
const C_MEADOW := Color("82cc5c")
const C_PATH := Color("d6b67a")
const C_BED := Color("6f8f62")
const C_STONE := Color("cfc6b2")
const C_STONE2 := Color("aaa08c")
const C_MOSS := Color("6db04a")
const C_TRUNK := Color("8a6a4a")
const C_WATER := Color("67c6e6")
const C_DUNE := Color("f3d59c")
const C_DUNE2 := Color("e5bd80")
const C_PAVE := Color("e8d2a2")
const C_PAVE2 := Color("d9bd88")
const C_LUSH := Color("8cc256")
const C_DRY := Color("c8c06a")
const C_MUD := Color("b59a6a")


## One cat. (No static vars in inner classes.)
class Cat:
	var id := 0
	var d: Dictionary
	var h := 1.0
	var node: Node3D                 # Node3D, or AnimatableBody3D for climbable cats
	var mi: MeshInstance3D
	var geo: Dictionary
	var pos := Vector3.ZERO          # island-local feet position
	var yaw := 0.0
	var home := Vector3.ZERO
	var roam := 4.0
	var perch := false
	var state := "idle"
	var st_t := 2.0
	var target := Vector3.ZERO
	var speed := 1.0
	var ph := 0.0
	var walk := 0.0
	var loaf := 0.0
	var stretch := 0.0
	var groom := 0.0
	var blink := 0.0
	var blink_t := 2.0
	var look := Vector2.ZERO
	var tail := 0.4
	var tail_rate := 2.0
	var swipe := 0.0
	var react_cd := 0.0
	var bat_cd := 0.0
	var shapes: Array = []           # [torso, head, leg x4] CollisionShape3D
	var shape_rest: Array = []       # their standing local positions
	var len := 1.0
	var anim_on := false
	var shade: MeshInstance3D       # big cats: a cheap shadow-only twin
	var last_xf := Transform3D.IDENTITY
	var zone := 0                    # 0 jungle, 1 desert
	var indoor := false              # lives in the tomb
	var yard := -1                   # index into yards (big cats)
	var away := false                # adopted: riding Old Rudder (cats_adopt.gd)
	var buddy_id := -1               # play-wrestle buddy cat (cats_play.gd)
	var trough_idx := -1             # snack trough target (cats_play.gd)
	var play_center := Vector3.ZERO
	var play_angle := 0.0
	var home_before_ride := Vector3.ZERO
	var munch_fx := 0.0


var world
var cats: Array = []
var frozen := false               # tests / screenshots: no roaming
var bats := 0                     # (tests) paw swipes landed
var carried := 0                  # (tests) climbing steps carried along by a cat
var sight_checks := 0             # (tests) cats tested by the sight check
var tick_usec := 0                # (perf) last physics tick's cost
var counter: Control
var celebrated := false
var sfx: CatSfx
var obstacles: Array = []         # [Vector2 centre, radius] for the cats' walking
var perches: Array = []           # [Vector3 local, kind]
var glades: Array = []            # [Vector2, radius] large jungle cats
var patios: Array = []            # [Vector2, radius] large desert cats (sun-warmed stone)
var yards: Array = []             # [Vector2, radius, zone, cat id] the big cats' open ground
var reserved: Array = []          # [Vector2 centre, Vector2 half extents or radius (float)] keep clear
var perches_d: Array = []         # desert perches [Vector3 local, kind]
var tree_spots: Array = []
var landings: Array = []          # [Vector3 local landing spot, angle] jungle, desert
var adopt: Adopt                  # cats_adopt.gd
var play: Play                    # cats_play.gd (interactions, proximity names, troughs, yarn)
var flames: Array = []            # [Vector3 local] torch flames (cats_desert.gd)
var _rr := 0
var _unseen: Array = []
var _unseen_t := 0.0
var _names: Array = []
var _land_t := 0.0
var _counter_k := 0.0
var _bump := 0.0
var _shown_n := -1
var _rng := RandomNumberGenerator.new()
var _ruins: StaticBody3D
var _trunks: StaticBody3D
var _sight: Area3D
var _mm: Dictionary = {}          # template -> chunk key -> Array[Transform3D]
var _tmpl: Dictionary = {}        # template -> [Mesh, ink, vis range]
var _roster: Array = []
var _celebrating := false
var _t := 0.0
var _climbers: Array = []
var _seen_n := -1
var _seen_t := 0.0
var _stagger := 0
var _glade_n := 0
var _pick := {}                   # zone -> next perch index


# ====================================================================== build

func build_steps(w) -> Array:
	world = w
	name = "CatsIsland"
	return [_b_terrain, _b_layout, _b_ruins, _b_pyramid, _b_desert, _b_trees, _b_undergrowth, _b_desert_flora, _b_jungle_mm,
		_b_cats.bind(0, 25), _b_cats.bind(25, 50), _b_cats.bind(50, 75), _b_cats.bind(75, 100), _b_cats.bind(100, 120), _b_finish]


func build(w) -> void:
	for c in build_steps(w):
		(c as Callable).call()


static func coast(a: float) -> float:
	return R + 5.0 * sin(3.0 * a + 1.0) + 3.5 * sin(5.0 * a + 2.3) + 2.0 * sin(9.0 * a + 0.5)


static func _seg_d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _poly_d(p: Vector2, pts: Array) -> float:
	var best := INF
	for i in pts.size() - 1:
		best = minf(best, _seg_d(p, pts[i], pts[i + 1]))
	return best


static func stream_d(x: float, z: float) -> float:
	var best := INF
	for s in STREAMS:
		best = minf(best, _poly_d(Vector2(x, z), s))
	return best


static func path_d(x: float, z: float) -> float:
	var best := INF
	for s in PATHS:
		best = minf(best, _poly_d(Vector2(x, z), s))
	return best


## The river's centre line (it runs north from the oasis to the sea).
static func river_x(z: float) -> float:
	return 4.0 + 9.0 * sin(0.022 * z + 0.6)


## Signed distance to the water's edge of the river / oasis (negative = in it).
static func water_d(x: float, z: float) -> float:
	var d := Vector2(x, z).distance_to(OASIS) - OASIS_R
	if z <= OASIS.y:
		d = minf(d, absf(x - river_x(z)) - RIVER_W)
	return d


## Where the jungle gives way to the desert (the river, then a sandy seam).
static func border_x(z: float) -> float:
	return river_x(z) + (2.5 * sin(z * 0.11) + 1.6 * sin(z * 0.27 + 1.0)) * smoothstep(50.0, 92.0, z)


## 0 = jungle .. 1 = desert.
static func desert_k(x: float, z: float) -> float:
	return smoothstep(-6.0, 10.0, x - border_x(z))


## 0 at the coastline, 1 from 16 m inland.
static func inland(x: float, z: float) -> float:
	return clampf((coast(atan2(z, x)) - Vector2(x, z).length()) / 16.0, -1.0, 1.0)


static func _hills(x: float, z: float) -> float:
	var h := G + 0.5 * sin(x * 0.083 + 1.3) * sin(z * 0.071 + 0.4) + 0.3 * sin(x * 0.19 - z * 0.13)
	for hl in HILLS:
		var dd := Vector2(x - float(hl[0]), z - float(hl[1])).length() / float(hl[2])
		if dd < 1.0:
			var k := 1.0 - dd * dd
			h += float(hl[3]) * k * k * (3.0 - 2.0 * k)
	var sd := stream_d(x, z)
	if sd < 3.4:
		var k2 := 1.0 - (sd / 3.4) * (sd / 3.4)
		h -= 1.5 * k2
	return h


## River banks: gentle enough to walk out of, deep enough to swim.
static func bank(w: float) -> float:
	if w < 0.0:
		return -0.5 - 1.7 * smoothstep(0.0, 5.0, -w)
	return -0.5 + 0.42 * w


## Ground height (island-local).
static func height(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var c := coast(atan2(z, x))
	if r >= c:
		return maxf(-6.0, -0.4 - (r - c) * 0.45)
	var t := clampf((c - r) / 16.0, 0.0, 1.0)
	var dk := desert_k(x, z)
	var h := 0.0
	if dk < 0.999:
		h = _hills(x, z)
	if dk > 0.001:
		h = lerpf(h, Desert.ground(x, z, water_d(x, z)), dk)
	var hb := lerpf(-0.4, 1.0, smoothstep(0.0, 1.0, t / 0.3))
	h = lerpf(hb, h, smoothstep(0.3, 1.0, t))
	return minf(h, bank(water_d(x, z)))


func _b_terrain() -> void:
	_rng.seed = 61616
	_roster = Data.roster()
	sfx = CatSfx.new()
	sfx.start()
	_plan()
	var half := HALF        # grid covers -170..170 at 2 m
	var st := 2.0
	var n := half * 2 + 1
	# collision: one height map
	var hgt := PackedFloat32Array()
	hgt.resize(n * n)
	for iz in n:
		for ix in n:
			hgt[iz * n + ix] = height((ix - half) * st, (iz - half) * st)
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = n
	hs.map_depth = n
	hs.map_data = hgt
	cs.shape = hs
	cs.scale = Vector3(st, 1.0, st)
	body.add_child(cs)
	add_child(body)
	# render: 4 x 4 chunks, vertex coloured
	var terr := Node3D.new()
	terr.name = "Terrain"
	add_child(terr)
	var span := half * st * 2.0
	var cw := span / 4.0
	var per := 22
	for cz in 4:
		for cx in 4:
			var b := GM.begin()
			var x0 := -half * st + cx * cw
			var z0 := -half * st + cz * cw
			var any := false
			var s := cw / per
			for jz in per:
				for jx in per:
					var xa := x0 + jx * s
					var za := z0 + jz * s
					if Vector2(xa + s * 0.5, za + s * 0.5).length() > coast(atan2(za, xa)) + 22.0:
						continue
					any = true
					var p00 := Vector3(xa, height(xa, za), za)
					var p10 := Vector3(xa + s, height(xa + s, za), za)
					var p11 := Vector3(xa + s, height(xa + s, za + s), za + s)
					var p01 := Vector3(xa, height(xa, za + s), za + s)
					_ground_tri(b, p00, p10, p11)
					_ground_tri(b, p00, p11, p01)
			if any:
				var mi := MeshInstance3D.new()
				mi.mesh = GM.commit(b)
				mi.material_override = GM.vmat(false)
				terr.add_child(mi)


func _ground_col(p: Vector3) -> Color:
	var t := inland(p.x, p.z)
	var wd := water_d(p.x, p.z)
	if wd < 1.2:
		return C_MUD.darkened(clampf(-p.y * 0.25, 0.0, 0.4))
	if t < 0.42:
		return C_SAND.lerp(C_SAND.darkened(0.25), clampf(-p.y, 0.0, 1.0))
	var dk := desert_k(p.x, p.z)
	var jc := _jungle_col(p) if dk < 0.98 else C_FLOOR
	if dk <= 0.02:
		return jc
	var dc := C_DUNE
	if Desert.paved(p.x, p.z):
		dc = C_PAVE if (int(floor(p.x / 4.0)) + int(floor(p.z / 4.0))) % 2 == 0 else C_PAVE2
	elif path_d(p.x, p.z) < 2.2:
		dc = C_PAVE2
	else:
		var k := clampf((p.y - G - 0.3) / 2.6, 0.0, 1.0)
		dc = C_DUNE2.lerp(C_DUNE, k)
		if wd < 9.0:
			dc = C_LUSH.lerp(dc, smoothstep(4.0, 9.0, wd))   # the green strip along the river
	# the seam: dry grass between the jungle floor and the sand
	var mid := 1.0 - absf(dk - 0.5) * 2.0
	return jc.lerp(dc, dk).lerp(C_DRY, mid * 0.45)


func _jungle_col(p: Vector3) -> Color:
	if stream_d(p.x, p.z) < 2.6:
		return C_BED
	if path_d(p.x, p.z) < 1.8:
		return C_PATH
	for m in yards:
		if int(m[2]) == 0 and Vector2(p.x, p.z).distance_to(m[0]) < float(m[1]) - 2.0:
			return C_MEADOW
	var k := 0.5 + 0.5 * sin(p.x * 0.31 + sin(p.z * 0.23) * 2.0)
	return C_FLOOR.lerp(C_FLOOR2, k)


func _ground_tri(b: Dictionary, a: Vector3, c: Vector3, e: Vector3) -> void:
	var nrm := (e - a).cross(c - a).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var col := _ground_col((a + c + e) / 3.0)
	GM.tri(b, a, c, e, col, nrm)


# ------------------------------------------------------------------ plan

## Landing spots, kept-clear areas, and the big cats' yards (procedural but
## seeded, so the layout is the same every run).
func _plan() -> void:
	landings.clear()
	for a in [DOCK_J, DOCK_D]:
		var rr := coast(a) - 12.0
		var lp := Vector2(cos(a), sin(a)) * rr
		landings.append([Vector3(lp.x, height(lp.x, lp.y), lp.y), a])
		reserved.append([lp, 15.0])
	reserved.append([TEMPLE, 22.0])
	for r in Desert.RESERVED:
		reserved.append(r)
	# bridge / crossing ends
	for e in Desert.crossing_ends():
		reserved.append([e, 6.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	yards.clear()
	# the colossal cat lounging by the pyramid
	yards.append([Desert.LOUNGE, 27.0, 1, 99])
	for id in BIG_JUNGLE + BIG_DESERT:
		if id == 99:
			continue
		var zone := 0 if id in BIG_JUNGLE else 1
		var h := Data.height_of(id)
		var yr := 6.0 + 0.5 * h
		var at := _find_open(rng, yr, zone, 3.0)
		while at == Vector2.INF and yr > 8.0:
			yr *= 0.9
			at = _find_open(rng, yr, zone, 3.0)
		if at == Vector2.INF:
			at = Vector2(-70.0 if zone == 0 else 70.0, 100.0)
		yards.append([at, yr, zone, id])
	glades.clear()
	patios.clear()
	for k in 11:
		var g := _find_open(rng, 8.5, 0, 2.0)
		if g != Vector2.INF:
			glades.append([g, 8.5])
	for k in 10:
		var g2 := _find_open(rng, 8.0, 1, 2.0)
		if g2 != Vector2.INF:
			patios.append([g2, 8.0])
	_glade_n = glades.size()


## A free circle of radius `r` in a zone (Vector2.INF if none).
func _find_open(rng: RandomNumberGenerator, r: float, zone: int, pad: float) -> Vector2:
	for k in 2500:
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * 130.0
		var p := Vector2(cos(a), sin(a)) * rr
		if rr > coast(a) - 16.0 - r * 0.55:
			continue
		var dk := desert_k(p.x, p.y)
		if (zone == 0 and dk > 0.05) or (zone == 1 and dk < 0.95):
			continue
		if water_d(p.x, p.y) < r * 0.6 + 4.0:
			continue
		if _reserved_hit(p, r + pad):
			continue
		var clash := false
		for y in yards:
			if p.distance_to(y[0]) < float(y[1]) + r + pad:
				clash = true
				break
		if not clash:
			for g in glades + patios:
				if p.distance_to(g[0]) < float(g[1]) + r + pad:
					clash = true
					break
		if clash:
			continue
		return p
	return Vector2.INF


func _reserved_hit(p: Vector2, pad: float) -> bool:
	for rv in reserved:
		var c: Vector2 = rv[0]
		if rv[1] is Vector2:
			var hx: Vector2 = rv[1]
			if absf(p.x - c.x) < hx.x + pad and absf(p.y - c.y) < hx.y + pad:
				return true
		elif p.distance_to(c) < float(rv[1]) + pad:
			return true
	return false


# ------------------------------------------------------------------ layout

## Free ground for props / trees in a zone (0 jungle, 1 desert, -1 either).
func _open_at(p: Vector2, pad: float, zone: int = 0) -> bool:
	if inland(p.x, p.y) < 0.55:
		return false
	if zone == 0 and desert_k(p.x, p.y) > 0.25:
		return false
	if zone == 1 and desert_k(p.x, p.y) < 0.75:
		return false
	if _in_meadow(p, pad):
		return false
	if _reserved_hit(p, pad):
		return false
	if stream_d(p.x, p.y) < 3.6 + pad * 0.5 or water_d(p.x, p.y) < 2.0 + pad * 0.5:
		return false
	if path_d(p.x, p.y) < 2.6 + pad * 0.5:
		return false
	for g in glades + patios:
		if p.distance_to(g[0]) < float(g[1]) + pad:
			return false
	return true


func _in_meadow(p: Vector2, pad: float) -> bool:
	for m in yards:
		if p.distance_to(m[0]) < float(m[1]) + pad:
			return true
	return false


func _blocked(p: Vector2, r: float) -> bool:
	for o in obstacles:
		if p.distance_to(o[0]) < float(o[1]) + r:
			return true
	return false


func _b_layout() -> void:
	_ruins = StaticBody3D.new()
	_ruins.name = "Ruins"
	_ruins.collision_layer = 1
	_ruins.collision_mask = 0
	add_child(_ruins)
	_trunks = StaticBody3D.new()
	_trunks.name = "Trunks"
	_trunks.collision_layer = 1
	_trunks.collision_mask = 0
	add_child(_trunks)
	_sight = Area3D.new()
	_sight.name = "Canopy"
	_sight.collision_layer = SIGHT_LAYER
	_sight.collision_mask = 0
	_sight.monitoring = false
	_sight.monitorable = true
	add_child(_sight)
	# two docks so Old Rudder can pull in on either side, each with a flag + sign
	var signs := [
		["Welcome to Cats of various sizes!", "120 cats (mostly!) roam this island, from teeny to ENORMOUS. Walk close to see their names, pet them, ring Snack Trough bells, and spot 100 to adopt a forever best friend!"],
		["Welcome to the sunny side!", "The desert half of Cats of various sizes. Mind the pyramid — some cats think it's a scratching post. Try ringing a Snack Trough bell or kicking a yarn ball!"],
	]
	for k in 2:
		var a: float = landings[k][1]
		_dock(a, signs[k])
	Adopt.booths(self)


## A pier sticking straight out to sea at angle `a`, a landing flag, a sign.
func _dock(a: float, lines: Array) -> void:
	var dir := Vector3(cos(a), 0, sin(a))
	var rc := coast(a)
	var yaw := atan2(dir.x, dir.z)
	var bs := Basis(Vector3.UP, yaw)
	var mid := dir * (rc + 5.0)
	_rbox(Vector3(5, 0.4, 22), Vector3(mid.x, 0.8, mid.z), yaw, Color("c79a64"))
	for k in 5:
		var q := dir * (rc + 13.0 - k * 4.0)
		Toon.box(self, Vector3(5.1, 0.06, 0.12), Color("a87b48"), Vector3(q.x, 1.02, q.z), Vector3(0, rad_to_deg(yaw), 0), false)
	for pz in [3.0, 10.0, 17.0]:
		for sx in [-2.3, 2.3]:
			var q2: Vector3 = dir * (rc + float(pz)) + bs * Vector3(float(sx), 0, 0)
			Toon.cyl(self, 0.22, 0.26, 3.4, Color("7a5232"), Vector3(q2.x, -0.1, q2.z))
	var side := bs * Vector3(3.8, 0, 0)
	var lp := dir * (rc - 9.0)
	var f := lp - side
	Landmarks.landing_flag(self, Vector3(f.x, height(f.x, f.z), f.z))
	var sp := lp + side - dir * 1.0
	PropsScript.signpost(self, Vector3(sp.x, height(sp.x, sp.z), sp.z), ISLAND_NAME, lines, rad_to_deg(yaw) + 180.0)


# ------------------------------------------------------------------ ruins

func _rbox(size: Vector3, pos: Vector3, rot_y: float, col: Color, moss: bool = false) -> void:
	Toon.box(self, size, col, pos, Vector3(0, rad_to_deg(rot_y), 0))
	if moss:
		Toon.box(self, Vector3(size.x * 0.9, 0.12, size.z * 0.9), C_MOSS, pos + Vector3(0, size.y * 0.5 + 0.03, 0), Vector3(0, rad_to_deg(rot_y), 0), false)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(Basis(Vector3.UP, rot_y), pos)
	_ruins.add_child(cs)


func _rcyl(r: float, hh: float, pos: Vector3, col: Color) -> void:
	Toon.cyl(self, r, r * 1.08, hh, col, pos, Vector3.ZERO, true, 12)
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r * 1.04
	sh.height = hh
	cs.shape = sh
	cs.position = pos
	_ruins.add_child(cs)


func _b_ruins() -> void:
	# the stepped temple on the central mound, stairs up its north face
	var ty := height(TEMPLE.x, TEMPLE.y)
	var tc := Vector3(TEMPLE.x, ty, TEMPLE.y)
	for k in 3:
		var w := 22.0 - k * 7.0
		var hh := 3.0 + (4.0 if k == 0 else 0.0)
		_rbox(Vector3(w, hh, w), tc + Vector3(0, 3.0 * k + 3.0 - hh * 0.5, 0), 0.0, C_STONE.darkened(0.04 * k), true)
		# stairs on the north face of this tier
		for s in 6:
			var sy := 3.0 * k + 0.5 * (s + 1)
			_rbox(Vector3(4.2, 0.5, 0.9), tc + Vector3(0, sy - 0.25, -w * 0.5 - 5.4 + s * 0.9 + 0.45), 0.0, C_STONE2)
		obstacles.append([TEMPLE, 11.0 + 6.0])
	# shrine on top: pillars, roof, a stone cat
	var top := tc + Vector3(0, 9.0, 0)
	for p in [Vector3(-3, 0, -3), Vector3(3, 0, -3), Vector3(-3, 0, 3), Vector3(3, 0, 3)]:
		_rcyl(0.45, 4.0, top + p + Vector3(0, 2.0, 0), C_STONE)
	_rbox(Vector3(8.0, 0.7, 8.0), top + Vector3(0, 4.35, 0), 0.0, C_STONE2, true)
	perches.append([top + Vector3(1.5, 4.7, 1.5), "roof"])
	var b := GM.begin()
	CM.ball(b, 0.9, C_STONE, Vector3(0, 0.9, 0), Vector3(1.0, 1.1, 1.1))
	CM.ball(b, 0.62, C_STONE, Vector3(0, 2.1, 0.25))
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.0, 0.22, 0.4, C_STONE, Vector3(0.32 * sx, 2.65, 0.2), Vector3(0, 0, -18 * sx))
	CM.ball(b, 0.14, Color("ffcf26"), Vector3(0.22, 2.2, 0.82))
	CM.ball(b, 0.14, Color("ffcf26"), Vector3(-0.22, 2.2, 0.82))
	CM.cyl(b, 0.25, 0.3, 2.0, C_STONE, Vector3(0, 1.0, -0.9), Vector3(-60, 0, 0))
	CM.commit(self, b, "body", "StoneCat").position = top
	# scattered ruins: pillars, broken walls with a step, arches, rock ledges
	var spots := 0
	var tries := 0
	while spots < 26 and tries < 3000:
		tries += 1
		var a := _rng.randf() * TAU
		var rr := _rng.randf_range(18.0, 128.0)
		var p := Vector2(cos(a) * rr, sin(a) * rr)
		if not _open_at(p, 4.0) or _blocked(p, 5.0):
			continue
		var gy := height(p.x, p.y)
		var rot := _rng.randf() * PI
		var kind := spots % 4
		if kind == 0:
			var hh := _rng.randf_range(3.0, 5.5)
			_rcyl(0.7, hh, Vector3(p.x, gy + hh * 0.5 - 0.3, p.y), C_STONE)
			_rbox(Vector3(1.8, 0.5, 1.8), Vector3(p.x, gy + hh - 0.05, p.y), rot, C_STONE2, true)
			perches.append([Vector3(p.x, gy + hh + 0.2, p.y), "pillar"])
			obstacles.append([p, 1.3])
		elif kind == 1:
			var dir := Vector3(cos(rot), 0, sin(rot))
			_rbox(Vector3(6.0, 2.4, 1.2), Vector3(p.x, gy + 0.9, p.y), -rot, C_STONE, true)
			_rbox(Vector3(3.0, 1.4, 1.2), Vector3(p.x, gy + 2.6, p.y) + dir * 1.5, -rot, C_STONE2, true)
			perches.append([Vector3(p.x, gy + 2.2, p.y) - dir * 1.8, "wall"])
			obstacles.append([p, 3.4])
		elif kind == 2:
			var dir := Vector3(cos(rot), 0, sin(rot))
			for sx in [-1.0, 1.0]:
				_rcyl(0.55, 4.6, Vector3(p.x, gy + 2.0, p.y) + dir * 2.2 * sx, C_STONE)
			_rbox(Vector3(6.2, 0.9, 1.4), Vector3(p.x, gy + 4.5, p.y), -rot, C_STONE2, true)
			perches.append([Vector3(p.x, gy + 5.0, p.y), "arch"])
			obstacles.append([p + Vector2(dir.x, dir.z) * 2.2, 1.0])
			obstacles.append([p - Vector2(dir.x, dir.z) * 2.2, 1.0])
		else:
			# rock ledges: a little staircase of flat slabs
			var dir := Vector3(cos(rot), 0, sin(rot))
			for s in 3:
				var hh := 1.2 + s * 1.3
				_rbox(Vector3(3.6 - s * 0.6, hh, 3.0), Vector3(p.x, gy + hh * 0.5 - 0.4, p.y) + dir * (s * 2.4 - 2.4), -rot + _rng.randf_range(-0.15, 0.15), Color("b4ab9c").darkened(0.05 * s), true)
			perches.append([Vector3(p.x, gy + 3.75, p.y) + dir * 2.4, "ledge"])
			obstacles.append([p, 4.4])
		spots += 1
	# hollow logs
	var logs := 0
	tries = 0
	while logs < 10 and tries < 3000:
		tries += 1
		var a := _rng.randf() * TAU
		var rr := _rng.randf_range(16.0, 126.0)
		var p := Vector2(cos(a) * rr, sin(a) * rr)
		if not _open_at(p, 3.0) or _blocked(p, 5.0):
			continue
		_log(p, _rng.randf() * PI, _rng.randf_range(6.0, 9.0), _rng.randf_range(1.35, 1.7))
		logs += 1


## A hollow log lying on the ground, open at both ends (Wren can walk through).
func _log(p: Vector2, rot: float, length: float, ro: float) -> void:
	var ri := ro - 0.32
	var gy := minf(height(p.x, p.y), minf(height(p.x + cos(rot) * length * 0.5, p.y + sin(rot) * length * 0.5), height(p.x - cos(rot) * length * 0.5, p.y - sin(rot) * length * 0.5)))
	var c := Vector3(p.x, gy + ro - 0.25, p.y)
	var bs := Basis(Vector3.UP, -rot)
	var b := GM.begin()
	var seg := 14
	var hl := length * 0.5
	var bark := Color("7a5a3c")
	var wood := Color("d9b07a")
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var o0 := Vector3(0, sin(a0), cos(a0))
		var o1 := Vector3(0, sin(a1), cos(a1))
		var xa := Vector3(-hl, 0, 0)
		var xb := Vector3(hl, 0, 0)
		var bc := bark.darkened(0.08 * (i % 2))
		GM.quad(b, bs * (xa + o0 * ro) + c, bs * (xb + o0 * ro) + c, bs * (xb + o1 * ro) + c, bs * (xa + o1 * ro) + c, bc)
		GM.quad(b, bs * (xa + o1 * ri) + c, bs * (xb + o1 * ri) + c, bs * (xb + o0 * ri) + c, bs * (xa + o0 * ri) + c, bark.darkened(0.35))
		GM.quad(b, bs * (xb + o0 * ri) + c, bs * (xb + o1 * ri) + c, bs * (xb + o1 * ro) + c, bs * (xb + o0 * ro) + c, wood)
		GM.quad(b, bs * (xa + o1 * ri) + c, bs * (xa + o0 * ri) + c, bs * (xa + o0 * ro) + c, bs * (xa + o1 * ro) + c, wood)
	for k in 3:
		var at := c + bs * Vector3(_rng.randf_range(-hl * 0.7, hl * 0.7), ro - 0.05, 0.0)
		CM.ball(b, 0.6, C_MOSS, at, Vector3(1.2, 0.35, 0.9))
	var mi := MeshInstance3D.new()
	mi.mesh = GM.commit(b)
	mi.material_override = GM.vmat(true, true)
	mi.name = "Log"
	add_child(mi)
	# ring of boxes for collision
	var n := 10
	for i in n:
		var a := TAU * (i + 0.5) / n
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(length, 0.32, 2.0 * PI * ro / n + 0.05)
		cs.shape = sh
		var off := Vector3(0, sin(a), cos(a)) * (ro - 0.16)
		cs.transform = Transform3D(bs * Basis(Vector3.RIGHT, a), c + bs * off)
		_ruins.add_child(cs)
	var ax := Vector2(cos(rot), sin(rot))
	for k in [-0.35, 0.0, 0.35]:
		obstacles.append([p + ax * length * float(k), ro + 0.2])
	perches.append([c + Vector3(0, -ri + 0.02, 0), "log_in"])
	perches.append([c + Vector3(0, ro, 0) + bs * Vector3(hl * 0.4, 0, 0), "log_top"])


func _append(b: Dictionary, o: Dictionary) -> void:
	var base := (b["v"] as PackedVector3Array).size()
	var v: PackedVector3Array = b["v"]
	var n: PackedVector3Array = b["n"]
	var c: PackedColorArray = b["c"]
	var ii: PackedInt32Array = b["i"]
	v.append_array(o["v"])
	n.append_array(o["n"])
	c.append_array(o["c"])
	for k in (o["i"] as PackedInt32Array):
		ii.append(base + k)
	b["v"] = v
	b["n"] = n
	b["c"] = c
	b["i"] = ii


# ------------------------------------------------------------------ jungle

func _mm_add(tmpl: String, xf: Transform3D) -> void:
	var key := "%d_%d" % [floori(xf.origin.x / CHUNK), floori(xf.origin.z / CHUNK)]
	if not _mm.has(tmpl):
		_mm[tmpl] = {}
	var per: Dictionary = _mm[tmpl]
	if not per.has(key):
		per[key] = []
	(per[key] as Array).append(xf)


func _sight_ball(p: Vector3, r: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	cs.shape = sh
	cs.position = p
	_sight.add_child(cs)


func _trunk_col(p: Vector3, r: float, hh: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = hh
	cs.shape = sh
	cs.position = p + Vector3(0, hh * 0.5 - 0.5, 0)
	_trunks.add_child(cs)


func _templates() -> void:
	# giant buttress tree (2 variants): trunk, fins, layered canopy
	for v in 2:
		var b := GM.begin()
		var th := 20.0 + v * 4.0
		CM.cyl(b, 0.95, 1.45, th, C_TRUNK, Vector3(0, th * 0.5, 0), Vector3.ZERO, 12)
		for k in 5:
			var a := TAU * k / 5.0 + v * 0.4
			var fin := Toon.prism_mesh(Vector3(3.6, 4.2, 0.45))
			GM.add(b, fin, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.FORWARD, 0.0), Vector3(cos(a) * 1.6, 1.6, sin(a) * 1.6)).rotated_local(Vector3.UP, 0.0), C_TRUNK.darkened(0.08))
		var leaf := [Color("3f9a3a"), Color("4caf43"), Color("57ba48")]
		var blobs := [[Vector3(0, th + 1.0, 0), 6.5], [Vector3(4.5, th - 1.0, 1.5), 5.0], [Vector3(-4.0, th - 0.5, -2.0), 5.2], [Vector3(1.0, th - 1.5, -4.5), 4.6], [Vector3(-1.5, th - 1.8, 4.2), 4.6], [Vector3(2.0, th * 0.62, 3.0), 3.2]]
		for k in blobs.size():
			var bp: Vector3 = blobs[k][0]
			var br: float = blobs[k][1]
			CM.ball(b, br, leaf[k % 3], bp, Vector3(1.0, 0.62, 1.0), Vector3.ZERO, 8)
			if k < 3:
				CM.ball(b, br * 0.7, Color("74c95a"), bp + Vector3(0, br * 0.3, 0), Vector3(1.0, 0.5, 1.0), Vector3.ZERO, 8)
		CM.cyl(b, 0.35, 0.5, 6.0, C_TRUNK, Vector3(1.5, th * 0.6, 1.5), Vector3(40, 0, -30), 8)
		_tmpl["giant%d" % v] = [GM.commit(b), true, 0.0]
	# mid canopy tree (2 variants)
	for v in 2:
		var b := GM.begin()
		var th := 9.0 + v * 2.5
		CM.cyl(b, 0.32, 0.5, th, C_TRUNK.lightened(0.08), Vector3(0, th * 0.5, 0), Vector3(0, 0, 3), 8)
		CM.ball(b, 3.6, Color("48a83f"), Vector3(0.4, th + 0.6, 0), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 8)
		CM.ball(b, 2.7, Color("5cbf4a"), Vector3(-2.2, th - 0.5, 1.0), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 8)
		CM.ball(b, 2.5, Color("3f9a3a"), Vector3(1.6, th - 0.8, -1.8), Vector3(1.0, 0.7, 1.0), Vector3.ZERO, 8)
		_tmpl["mid%d" % v] = [GM.commit(b), true, 0.0]
	# palm
	var pb := GM.begin()
	for k in 6:
		var t := float(k) / 6.0
		CM.cyl(pb, 0.26, 0.32, 1.7, Color("b08a5a") if k % 2 == 0 else Color("9a7648"), Vector3(t * t * 1.6, 0.85 + k * 1.55, 0), Vector3(0, 0, -t * 18.0), 8)
	for k in 7:
		var a := TAU * k / 7.0
		CM.ball(pb, 1.0, Color("5cbf4a") if k % 2 == 0 else Color("4caf43"), Vector3(1.6 + cos(a) * 2.0, 9.6 - 0.6, sin(a) * 2.0), Vector3(2.4, 0.18, 0.7), Vector3(0, -rad_to_deg(a), -22), 8)
	CM.ball(pb, 0.4, Color("8a6a3a"), Vector3(1.6, 9.2, 0.0), Vector3.ONE, Vector3.ZERO, 8)
	_tmpl["palm"] = [GM.commit(pb), true, 0.0]
	# bushes, ferns, tall grass, vines, flowers
	for v in 2:
		var b := GM.begin()
		for k in 4:
			var a := TAU * k / 4.0 + v
			CM.ball(b, 0.9 + 0.2 * float(k % 2), Color("4a9e3e").lightened(0.06 * k), Vector3(cos(a) * 0.7, 0.6 + 0.15 * k, sin(a) * 0.7), Vector3(1.0, 0.75, 1.0), Vector3.ZERO, 6)
		_tmpl["bush%d" % v] = [GM.commit(b), true, 85.0]
	var fb := GM.begin()
	for k in 5:
		var a := TAU * k / 5.0
		CM.ball(fb, 1.0, Color("3f8f3a") if k % 2 == 0 else Color("4fa646"), Vector3(cos(a) * 0.9, 0.55, sin(a) * 0.9), Vector3(1.1, 0.12, 0.35), Vector3(0, -rad_to_deg(a), 25), 6)
	_tmpl["fern"] = [GM.commit(fb), true, 60.0]
	var gb := GM.begin()
	for k in 5:
		var a := TAU * k / 5.0
		CM.cyl(gb, 0.0, 0.08, 1.6 + 0.2 * (k % 3), Color("6cc04a").darkened(0.05 * (k % 3)), Vector3(cos(a) * 0.18, 0.8, sin(a) * 0.18), Vector3(cos(a) * 14, 0, sin(a) * 14), 3)
	_tmpl["grass"] = [GM.commit(gb), false, 55.0]
	var vb := GM.begin()
	CM.cyl(vb, 0.06, 0.06, 8.0, Color("3f8a34"), Vector3(0, -4.0, 0), Vector3.ZERO, 5)
	for k in 6:
		CM.ball(vb, 0.28, Color("57ba48"), Vector3(0.12 * (1 if k % 2 == 0 else -1), -1.0 - k * 1.2, 0), Vector3(1.0, 0.6, 0.4), Vector3.ZERO, 6)
	_tmpl["vine"] = [GM.commit(vb), false, 75.0]
	var flb := GM.begin()
	for k in 3:
		var a := TAU * k / 3.0
		CM.cyl(flb, 0.02, 0.02, 0.5, Color("4fa646"), Vector3(cos(a) * 0.25, 0.25, sin(a) * 0.25), Vector3.ZERO, 4)
		CM.ball(flb, 0.14, [Color("ff6b8b"), Color("ffcf26"), Color("b78cff")][k], Vector3(cos(a) * 0.25, 0.55, sin(a) * 0.25), Vector3.ONE, Vector3.ZERO, 6)
	_tmpl["flower"] = [GM.commit(flb), false, 60.0]


func _b_trees() -> void:
	_templates()
	var giants: Array = []
	var cell := 7.0
	for iz in range(-21, 22):
		for ix in range(-21, 22):
			var p := Vector2(ix * cell + _rng.randf_range(-2.6, 2.6), iz * cell + _rng.randf_range(-2.6, 2.6))
			if not _open_at(p, 1.5):
				continue
			if _blocked(p, 1.6):
				continue
			# groves and glades: a soft density field
			var dens := 0.55 + 0.3 * sin(p.x * 0.05 + 0.7) * sin(p.y * 0.06 - 0.3)
			if _rng.randf() > dens:
				continue
			var gy := height(p.x, p.y)
			var roll := _rng.randf()
			var far_g := true
			for q in giants:
				if p.distance_to(q) < 15.0:
					far_g = false
					break
			var sc := _rng.randf_range(0.85, 1.2)
			var yaw := _rng.randf() * TAU
			var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(p.x, gy - 0.2, p.y))
			if roll < 0.3 and far_g and inland(p.x, p.y) > 0.8:
				giants.append(p)
				var v := _rng.randi() % 2
				_mm_add("giant%d" % v, xf)
				var th := (20.0 + v * 4.0) * sc
				_trunk_col(Vector3(p.x, gy, p.y), 1.25 * sc, th)
				_sight_ball(Vector3(p.x, gy + th + 0.5, p.y), 6.5 * sc)
				_sight_ball(xf * Vector3(4.5, th / sc - 1.0, 1.5), 4.6 * sc)
				_sight_ball(xf * Vector3(-4.0, th / sc - 0.5, -2.0), 4.8 * sc)
				obstacles.append([p, 3.2 * sc])
				tree_spots.append([p, "giant", sc, th])
				# vines from the canopy rim
				for k in 3:
					var a := _rng.randf() * TAU
					var vp := Vector3(p.x + cos(a) * 4.6 * sc, gy + th - 2.5, p.y + sin(a) * 4.6 * sc)
					var len_k := clampf((vp.y - height(vp.x, vp.z) - 2.6) / 8.0, 0.3, 1.6)
					_mm_add("vine", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, len_k, 1)), vp))
				# a giant root arch
				if _rng.randf() < 0.55:
					_root_arch(Vector3(p.x, gy, p.y), _rng.randf() * TAU, sc)
			elif roll < 0.72 or inland(p.x, p.y) > 0.9:
				var v2 := _rng.randi() % 2
				_mm_add("mid%d" % v2, xf)
				var th2 := (9.0 + v2 * 2.5) * sc
				_trunk_col(Vector3(p.x, gy, p.y), 0.45 * sc, th2)
				_sight_ball(Vector3(p.x, gy + th2 + 0.3, p.y), 3.4 * sc)
				obstacles.append([p, 0.7 * sc])
				tree_spots.append([p, "mid", sc, th2])
				if _rng.randf() < 0.35:
					var a2 := _rng.randf() * TAU
					var vp2 := Vector3(p.x + cos(a2) * 2.6 * sc, gy + th2 - 1.0, p.y + sin(a2) * 2.6 * sc)
					_mm_add("vine", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1, 0.6, 1)), vp2))
			else:
				_mm_add("palm", xf)
				_trunk_col(Vector3(p.x, gy, p.y), 0.32 * sc, 9.0 * sc)
				obstacles.append([p, 0.5 * sc])
				tree_spots.append([p, "palm", sc, 9.0 * sc])
	# palms along the beach too
	for k in 60:
		var a := TAU * k / 60.0 + _rng.randf_range(-0.04, 0.04)
		var rr := coast(a) - _rng.randf_range(10.0, 15.0)
		var p := Vector2(cos(a) * rr, sin(a) * rr)
		if desert_k(p.x, p.y) > 0.5 or water_d(p.x, p.y) < 4.0 or _reserved_hit(p, 1.0) or _in_meadow(p, 1.5):
			continue   # keep the landings clear; the desert has its own palms
		if not _open_at(p, -0.5) and inland(p.x, p.y) > 0.55:
			continue
		if _blocked(p, 1.0):
			continue
		var gy := height(p.x, p.y)
		var sc := _rng.randf_range(0.8, 1.1)
		var lean := Basis(Vector3.UP, atan2(-p.x, -p.y) + PI * 0.5)
		_mm_add("palm", Transform3D(lean.scaled(Vector3.ONE * sc), Vector3(p.x, gy - 0.2, p.y)))
		_trunk_col(Vector3(p.x, gy, p.y), 0.32 * sc, 9.0 * sc)
		obstacles.append([p, 0.5 * sc])


## A giant root arching out of a buttress tree: a walkable bridge of capsules.
func _root_arch(base: Vector3, a: float, sc: float) -> void:
	var dir := Vector3(cos(a), 0, sin(a))
	var len_r := _rng.randf_range(9.0, 13.0) * sc
	var end := base + dir * len_r
	end.y = height(end.x, end.z)
	var p2 := Vector2(end.x, end.z)
	var pm := Vector2(base.x, base.z).lerp(p2, 0.5)
	if not _open_at(p2, 0.0) or _blocked(p2, 1.0) or not _open_at(pm, 1.0):
		return
	var pts: Array = []
	for k in 7:
		var t := float(k) / 6.0
		var p := base.lerp(end, t) + dir * 1.2
		p.y = lerpf(base.y + 2.0, end.y, t) + sin(t * PI) * 3.2 - 0.2
		pts.append(p)
	for k in 6:
		var a0: Vector3 = pts[k]
		var a1: Vector3 = pts[k + 1]
		var mid := (a0 + a1) * 0.5
		var seg := a1 - a0
		var r := lerpf(0.85, 0.5, float(k) / 5.0)
		var bs := Basis.looking_at(seg.normalized(), Vector3.UP if absf(seg.normalized().y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)
		var mi := Toon.cyl(self, r, r * 1.05, seg.length() + r * 0.6, C_TRUNK.darkened(0.05), mid)
		mi.basis = bs
		var cs := CollisionShape3D.new()
		var sh := CapsuleShape3D.new()
		sh.radius = r
		sh.height = seg.length() + r * 2.0
		cs.shape = sh
		cs.transform = Transform3D(bs, mid)
		_ruins.add_child(cs)
	obstacles.append([p2, 1.0])
	var top: Vector3 = pts[3]
	perches.append([top + Vector3(0, 0.75, 0), "root"])


func _b_undergrowth() -> void:
	var placed := 0
	for k in 2000:
		var a := _rng.randf() * TAU
		var rr := sqrt(_rng.randf()) * 134.0
		var p := Vector2(cos(a) * rr, sin(a) * rr)
		var t := inland(p.x, p.y)
		if t < 0.5 or stream_d(p.x, p.y) < 3.0 or path_d(p.x, p.y) < 2.0 or p.distance_to(TEMPLE) < 13.0:
			continue
		if desert_k(p.x, p.y) > 0.3 or water_d(p.x, p.y) < 2.5 or _reserved_hit(p, 0.0):
			continue
		var gy := height(p.x, p.y)
		var in_meadow := false
		for m in yards:
			if int(m[2]) == 0 and p.distance_to(m[0]) < float(m[1]) - 3.0:
				in_meadow = true
				break
		var roll := _rng.randf()
		var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.3)), Vector3(p.x, gy - 0.05, p.y))
		if in_meadow:
			if roll < 0.18:
				_mm_add("flower", xf)
			elif roll < 0.3:
				_mm_add("grass", xf)
			continue
		if _blocked(p, 0.4):
			continue
		if roll < 0.32:
			_mm_add("fern", xf)
		elif roll < 0.55:
			_mm_add("bush%d" % (k % 2), xf)
		elif roll < 0.92:
			# tall grass in clumps: a few tufts together
			for j in 3:
				var q := p + Vector2(_rng.randf_range(-1.4, 1.4), _rng.randf_range(-1.4, 1.4))
				_mm_add("grass", Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(1.0, _rng.randf_range(0.9, 1.4), 1.0)), Vector3(q.x, height(q.x, q.y) - 0.05, q.y)))
		else:
			_mm_add("flower", xf)
		placed += 1
	# streams: shallow water ribbons
	for s in STREAMS:
		var b := GM.begin()
		var pts: Array = s
		for i in pts.size() - 1:
			var a0: Vector2 = pts[i]
			var a1: Vector2 = pts[i + 1]
			var steps := int(ceil(a0.distance_to(a1) / 2.0))
			for k in steps:
				var p0 := a0.lerp(a1, float(k) / steps)
				var p1 := a0.lerp(a1, float(k + 1) / steps)
				var dir := (p1 - p0).normalized()
				var side := Vector2(-dir.y, dir.x) * 2.5
				var y0 := height(p0.x, p0.y) + 0.65
				var y1 := height(p1.x, p1.y) + 0.65
				if inland(p0.x, p0.y) < 0.2:
					continue
				var q0 := Vector3(p0.x + side.x, y0, p0.y + side.y)
				var q1 := Vector3(p0.x - side.x, y0, p0.y - side.y)
				var q2 := Vector3(p1.x - side.x, y1, p1.y - side.y)
				var q3 := Vector3(p1.x + side.x, y1, p1.y + side.y)
				GM.tri(b, q0, q3, q2, C_WATER, Vector3.UP)
				GM.tri(b, q0, q2, q1, C_WATER, Vector3.UP)
		var mi := MeshInstance3D.new()
		mi.mesh = GM.commit(b)
		var wm := StandardMaterial3D.new()
		wm.vertex_color_use_as_albedo = true
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wm.albedo_color = Color(1, 1, 1, 0.8)
		wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = wm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Stream"
		add_child(mi)
	# stepping stones where the paths cross the streams
	for pth in PATHS:
		var pts2: Array = pth
		for i in pts2.size() - 1:
			var a0: Vector2 = pts2[i]
			var a1: Vector2 = pts2[i + 1]
			var steps := int(ceil(a0.distance_to(a1) / 1.4))
			for k in steps:
				var p := a0.lerp(a1, float(k) / steps)
				if stream_d(p.x, p.y) < 3.0:
					var y := height(p.x, p.y)
					_rcyl(0.6, 1.2, Vector3(p.x, y + 0.45, p.y), C_STONE2)


func _b_jungle_mm() -> void:
	var holder := Node3D.new()
	holder.name = "Jungle"
	add_child(holder)
	for tn in _mm:
		var tm: Array = _tmpl[tn]
		var per: Dictionary = _mm[tn]
		for key in per:
			var xfs: Array = per[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = tm[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "%s_%s" % [tn, key]
			mmi.multimesh = mm
			mmi.material_override = GM.vmat(bool(tm[1]))
			var vr: float = tm[2]
			if vr > 0.0:
				mmi.visibility_range_end = vr
				mmi.visibility_range_end_margin = vr * 0.1
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			else:
				mmi.set_meta("_vr", true)
			holder.add_child(mmi)
	_mm.clear()


# ------------------------------------------------------------------ desert (cats_desert.gd)

func _b_pyramid() -> void:
	Desert.pyramid(self)


func _b_desert() -> void:
	Desert.monuments(self)
	Desert.crossings(self)


func _b_desert_flora() -> void:
	Desert.flora(self)


# ------------------------------------------------------------------ cats

func _b_cats(from: int, to: int) -> void:
	for i in range(from, mini(to, _roster.size())):
		var c := _make_cat(_roster[i])
		cats.append(c)
		if bool(c.d["climb"]):
			_climbers.append(c)


## Somewhere free for a roaming cat in a zone (0 jungle, 1 desert).
func _free_spot(rad: float, roam: float, beach: bool, zone: int = 0) -> Vector3:
	for k in 700:
		var a := _rng.randf() * TAU
		var p: Vector2
		if beach:
			var rr := coast(a) - _rng.randf_range(4.0, 7.0)
			p = Vector2(cos(a) * rr, sin(a) * rr)
		else:
			var rr2 := sqrt(_rng.randf()) * 128.0
			p = Vector2(cos(a) * rr2, sin(a) * rr2)
			if inland(p.x, p.y) < 0.6 or stream_d(p.x, p.y) < 3.0 or p.distance_to(TEMPLE) < 16.0:
				continue
		var dk := desert_k(p.x, p.y)
		if (zone == 0 and dk > 0.3) or (zone == 1 and dk < 0.7):
			continue
		if water_d(p.x, p.y) < 3.0 + rad or Desert.in_pyramid(p, 3.0 + rad):
			continue
		if _reserved_hit(p, -6.0) and k < 600:
			continue   # (the middle of the landings, the plazas)
		if _in_meadow(p, roam + 3.0):
			continue
		var in_glade := false
		for g in glades + patios:   # the medium cats (built later) live there
			if p.distance_to(g[0]) < float(g[1]) + roam + 1.5:
				in_glade = true
				break
		if in_glade and k < 650:
			continue
		if _blocked(p, rad + 0.3):
			continue
		var crowded := false
		for c in cats:
			if not (c as Cat).perch and Vector2((c as Cat).home.x, (c as Cat).home.z).distance_to(p) < roam + (c as Cat).roam * 0.5 + 2.0:
				crowded = true
				break
		if crowded and k < 550:
			continue
		return Vector3(p.x, height(p.x, p.y), p.y)
	var fb: Vector3 = landings[zone][0]
	return fb


## The next free perch in a zone.
func _next_perch(zone: int) -> Array:
	var list: Array = perches if zone == 0 else perches_d
	var k: int = _pick.get(zone, 0)
	if k >= list.size():
		return []
	_pick[zone] = k + 1
	return list[k]


func _make_cat(d: Dictionary) -> Cat:
	var c := Cat.new()
	c.id = int(d["id"])
	c.d = d
	c.h = float(d["h"])
	c.geo = Model.build(d)
	c.len = float(c.geo["len"]) * c.h
	var band: int = d["band"]
	var i := c.id
	c.zone = i % 2
	# where it lives
	var yi := -1
	for k in yards.size():
		if int(yards[k][3]) == i:
			yi = k
	if TOMB_CATS.has(i):
		var tc: Array = TOMB_CATS[i]
		c.home = Desert.pyr_local(tc[0])
		c.roam = float(tc[1])
		c.perch = bool(tc[2])
		c.indoor = bool(tc[3])
		c.zone = 1
	elif yi >= 0:
		var y: Array = yards[yi]
		var yc: Vector2 = y[0]
		c.yard = yi
		c.zone = int(y[2])
		c.home = Vector3(yc.x, height(yc.x, yc.y), yc.y)
		c.roam = maxf(3.0, float(y[1]) - c.len * 0.4)
	elif band == 2:
		if i >= 116:
			c.zone = 0 if i < 118 else 1
		else:
			c.zone = 0 if i < 74 else 1
		var list: Array = glades if c.zone == 0 else patios
		var gi := (i - 65) if (i < 100 and c.zone == 0) else ((i - 74) if i < 100 else ((9 + i - 116) if c.zone == 0 else 9))
		if gi < list.size():
			var g: Array = list[gi]
			var gp: Vector2 = g[0]
			c.home = Vector3(gp.x, height(gp.x, gp.y), gp.y)
			c.roam = maxf(2.0, float(g[1]) - c.len * 0.4)
			if c.zone == 1:
				Desert.patio(self, c.home, c.len)
		else:
			c.home = _free_spot(c.len * 0.5, 8.0, true, c.zone)
			c.roam = 8.0
	elif band == 1:
		c.home = _free_spot(c.len * 0.5, 7.0, i % 4 == 0, c.zone)
		c.roam = _rng.randf_range(5.0, 9.0)
	else:
		var pe: Array = _next_perch(c.zone) if i % 3 == 0 else []
		if not pe.is_empty():
			c.home = pe[0]
			c.perch = true
			c.roam = 0.0
		else:
			c.home = _free_spot(0.4, 4.0, i % 9 == 4, c.zone)
			c.roam = _rng.randf_range(3.0, 6.0)
	c.pos = c.home
	c.yaw = _rng.randf() * TAU
	c.speed = minf(3.0, 0.75 + 0.75 * pow(c.h, 0.45))
	c.st_t = _rng.randf_range(0.5, 4.0)
	c.blink_t = _rng.randf_range(1.0, 4.0)
	c.target = c.pos
	# nodes
	if bool(d["climb"]):
		var body := AnimatableBody3D.new()
		body.sync_to_physics = true
		body.collision_layer = 1
		body.collision_mask = 0
		c.node = body
		var tor: Array = c.geo["torso"]
		var tc: Vector3 = (tor[0] as Vector3) * c.h
		var tr: Vector3 = (tor[1] as Vector3) * c.h
		var cs := CollisionShape3D.new()
		# a box for the body: flat flanks to climb (a capsule of the narrower
		# radius left Wren wedged under a chubby cat's rounded belly)
		var tbox := BoxShape3D.new()
		tbox.size = Vector3(tr.x * 1.7, tr.y * 1.9, tr.z * 1.8)
		cs.shape = tbox
		cs.position = tc
		body.add_child(cs)
		c.shapes.append(cs)
		var hd: Array = c.geo["head"]
		var hs := CollisionShape3D.new()
		var sp := SphereShape3D.new()
		sp.radius = float(hd[1]) * c.h * 0.95
		hs.shape = sp
		hs.position = (hd[0] as Vector3) * c.h
		body.add_child(hs)
		c.shapes.append(hs)
		var hip: float = float(c.geo["hip"]) * c.h
		for lp in c.geo["legs"]:
			var ls := CollisionShape3D.new()
			var bx := BoxShape3D.new()
			bx.size = Vector3(0.09 * c.h, hip, 0.09 * c.h)
			ls.shape = bx
			ls.position = Vector3((lp as Vector3).x * c.h, hip * 0.5, (lp as Vector3).z * c.h)
			body.add_child(ls)
			c.shapes.append(ls)
		for s in c.shapes:
			c.shape_rest.append((s as CollisionShape3D).position)
	else:
		c.node = Node3D.new()
	c.node.name = "Cat%02d" % i
	c.node.set_meta("cat_id", i)
	c.mi = MeshInstance3D.new()
	c.mi.mesh = c.geo["mesh"]
	c.mi.material_override = Model.plain_material(c.indoor)
	c.mi.scale = Vector3.ONE * c.h
	var vis := clampf(40.0 + 40.0 * c.h, 50.0, 900.0)
	c.mi.visibility_range_end = vis
	c.mi.visibility_range_end_margin = vis * 0.1
	c.mi.set_meta("_vr", true)
	c.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.node.add_child(c.mi)
	if c.h >= 3.0:
		c.shade = MeshInstance3D.new()
		c.shade.mesh = c.geo["shadow"]
		c.shade.material_override = Model.plain_material()
		c.shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		c.shade.scale = c.mi.scale
		c.shade.visibility_range_end = minf(vis, 400.0)
		c.shade.set_meta("_vr", true)
		c.node.add_child(c.shade)
		c.shade.set_instance_shader_parameter("g1", c.geo["g1"])
		c.shade.set_instance_shader_parameter("g2", c.geo["g2"])
	add_child(c.node)
	c.mi.set_instance_shader_parameter("g1", c.geo["g1"])
	c.mi.set_instance_shader_parameter("g2", c.geo["g2"])
	c.mi.set_instance_shader_parameter("a3", Vector4(0.4, 2.0, 0.0, float(i) * 1.7))
	_place(c)
	return c


func _place(c: Cat) -> void:
	c.node.transform = Transform3D(Basis(Vector3.UP, c.yaw), c.pos)


func _b_finish() -> void:
	Desert.finish(self)
	GM.bake_direct(self)
	adopt = Adopt.new()
	adopt.isle = self
	add_child(adopt)
	play = Play.new()
	play.isle = self
	add_child(play)
	set_physics_process(true)


func _ready() -> void:
	set_physics_process(not cats.is_empty())


# ====================================================================== queries (tests use these)

func cat_global(i: int) -> Vector3:
	return (cats[i] as Cat).node.global_position


## World points a viewer may see the cat by: body + head; big cats a few more.
func sample_points(i: int) -> Array:
	var c: Cat = cats[i]
	var xf := c.node.global_transform
	var hh := c.h
	var drop: float = 0.85 * float(c.geo["hip"]) * c.loaf
	var tor: Array = c.geo["torso"]
	var tc: Vector3 = tor[0]
	var tr: Vector3 = tor[1]
	var hd: Array = c.geo["head"]
	var hc: Vector3 = hd[0]
	var pts: Array = [xf * (Vector3(tc.x, tc.y - drop, tc.z) * hh), xf * (Vector3(hc.x, hc.y - drop, hc.z) * hh)]
	if hh >= 2.0:
		pts.append(xf * (Vector3(0, tc.y + tr.y * 0.9 - drop, -tr.z * 0.7) * hh))
		pts.append(xf * (Vector3(0, tc.y + tr.y * 0.9 - drop, tr.z * 0.6) * hh))
		pts.append(xf * (Vector3(0, 0.98 - drop, hc.z) * hh))
		pts.append(xf * (Vector3(0, tc.y + 0.3 - drop, -tr.z - 0.1) * hh))
	return pts


static func see_dist(h: float) -> float:
	return clampf(34.0 + 26.0 * h, 34.0, 520.0)


func is_seen(i: int) -> bool:
	return Game.flag("cat_%d" % i)


func seen_count() -> int:
	return _count_seen()


func _count_seen() -> int:
	var n := 0
	for i in cats.size():
		if Game.flag("cat_%d" % i):
			n += 1
	return n


func on_island(p: Vector3, pad: float = 0.0) -> bool:
	var l := to_local(p)
	return Vector2(l.x, l.z).length() < coast(atan2(l.z, l.x)) + pad


## Counting runs once Wren has landed here, while she is around the island.
func counting() -> bool:
	if not Game.flag("cats_landed") or Game.player == null or not is_instance_valid(Game.player):
		return false
	return on_island(Game.player.global_position, 60.0)


## The sighting rules: on screen, a clear line from the camera (terrain,
## trees and canopy block it) and close enough for the cat's size.
func can_see(i: int, cam: Camera3D) -> bool:
	if cam == null:
		return false
	var c: Cat = cats[i]
	var eye := cam.global_position
	var lim := minf(see_dist(c.h), cam.far)
	if eye.distance_to(c.node.global_position) > lim + c.len:
		return false
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = []
	if c.node is CollisionObject3D:
		excl.append((c.node as CollisionObject3D).get_rid())
	if Game.player != null and is_instance_valid(Game.player):
		excl.append((Game.player as CollisionObject3D).get_rid())
	for pt in sample_points(i):
		var p: Vector3 = pt
		if eye.distance_to(p) > lim:
			continue
		if not cam.is_position_in_frustum(p) or cam.is_position_behind(p):
			continue
		var to := p.lerp(eye, clampf(0.05 * c.h / maxf(1.0, eye.distance_to(p)), 0.0, 0.2))
		var q := PhysicsRayQueryParameters3D.create(eye, to, 1 | SIGHT_LAYER, excl)
		q.collide_with_areas = true
		if space.intersect_ray(q).is_empty():
			return true
	return false


# ====================================================================== tick

func _physics_process(delta: float) -> void:
	if cats.size() < Data.COUNT or not visible:
		_counter_tick(delta, false)
		return
	var cam := get_viewport().get_camera_3d()
	var p = Game.player
	var pv: bool = p != null and is_instance_valid(p)
	var ref := cam.global_position if cam else global_position
	if global_position.distance_to(ref) > ACTIVE_R and not (pv and global_position.distance_to(p.global_position) < ACTIVE_R):
		_counter_tick(delta, false)
		return
	var t0 := Time.get_ticks_usec()
	_t += delta
	var pl := to_local(p.global_position) if pv else Vector3(1e6, 0, 1e6)
	var on_cat := _cat_under(p) if pv else -1
	_seen_t -= delta
	if _seen_t <= 0.0:
		_seen_t = 0.5
		_seen_n = _count_seen()   # flags can change under us (load, new game, tests)
	_stagger = (_stagger + 1) % 4
	for c in cats:
		var cat := c as Cat
		if cat.away:
			continue
		# far from the camera: a quarter of them per step, with 4x the time
		var active_play: bool = PLAY_STATES.has(cat.state)
		if cat.anim_on or cat.id % 4 == _stagger or active_play:
			_cat_tick(cat, delta if (cat.anim_on or active_play) else delta * 4.0, pl, pv, ref, on_cat)
	if pv:
		_carry(p)
		_land_check(p, delta)
	if counting():
		_sight_tick(cam)
	_names_tick()
	_celebrate_check()
	_counter_tick(delta, pv and Game.flag("cats_landed") and on_island(p.global_position, 20.0))
	tick_usec = Time.get_ticks_usec() - t0


func _land_check(p, delta: float) -> void:
	if Game.flag("cats_landed"):
		return
	_land_t -= delta
	if _land_t > 0.0:
		return
	_land_t = 0.25
	if not p.in_boat and p.is_on_floor() and on_island(p.global_position, -3.0) and p.global_position.y > global_position.y + 0.3:
		Game.set_flag("cats_landed")
		if Game.hud:
			Game.hud.toast("So many cats! Walk close to learn their names, pet them, and spot 100 of the 120!", 4.5)


## The climbable cat Wren is standing on (-1 if none).
func _cat_under(p) -> int:
	if p.in_boat or not p.is_on_floor():
		return -1
	var col = p.get_last_slide_collision()
	for k in p.get_slide_collision_count():
		var cc = p.get_slide_collision(k).get_collider()
		if cc is AnimatableBody3D and (cc as Node).has_meta("cat_id"):
			return int((cc as Node).get_meta("cat_id"))
	return -1


func _pick_target(c: Cat) -> bool:
	for k in 8:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * c.roam
		var tp := c.home + Vector3(cos(a) * r, 0, sin(a) * r)
		if _walk_ok(c, c.pos, tp) and _path_clear(c, c.pos, tp):
			tp.y = _floor_y(c, tp)
			c.target = tp
			return true
	return false


var _ball := SphereShape3D.new()

## Little cats: a physics check along the way (ruins, rocks, trunks, the big
## cats' bodies), as the obstacle list doesn't know every stone.
func _path_clear(c: Cat, from: Vector3, to: Vector3) -> bool:
	if bool(c.d["climb"]):
		return true
	var space := get_world_3d().direct_space_state
	var tor: Array = c.geo["torso"]
	var ty: float = (tor[0] as Vector3).y * c.h
	_ball.radius = maxf(0.12, c.len * 0.32)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.collision_mask = 1
	var terr: Node = get_node_or_null("Terrain")
	for k in range(1, 5):
		var pt := from.lerp(to, k / 4.0)
		pt.y = _floor_y(c, pt) + maxf(ty, _ball.radius + 0.12)
		q.transform = Transform3D(Basis(), to_global(pt))
		for h in space.intersect_shape(q, 4):
			var n := h["collider"] as Node
			if n == null or n == Game.player or (terr != null and (n == terr or terr.is_ancestor_of(n))):
				continue
			return false
	return true


func _walk_ok(c: Cat, from: Vector3, to: Vector3) -> bool:
	var rad := c.len * 0.35
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	if c.indoor:
		return Desert.in_chamber(b, 0.6 + rad) and not _blocked(b, rad)
	if inland(to.x, to.z) < (0.12 if c.h < 8.0 else 0.3):
		return false
	if water_d(to.x, to.z) < 0.8 + rad * 0.5:
		return false
	var dk := desert_k(to.x, to.z)
	if (c.zone == 0 and dk > 0.65) or (c.zone == 1 and dk < 0.35):
		return false
	if Desert.in_pyramid(b, rad + 1.0):
		return false
	if c.yard < 0 and _in_meadow(b, rad + 1.0):
		return false
	if c.yard >= 0:
		for k in yards.size():
			if k != c.yard and b.distance_to(yards[k][0]) < float(yards[k][1]) + rad:
				return false
	if c.h < 8.0:
		for o in obstacles:
			if _seg_d(o[0], a, b) < float(o[1]) + rad:
				return false
	else:
		# big cats keep to their yards, but never step a body into a trunk or rock
		for o in obstacles:
			if b.distance_to(o[0]) < float(o[1]) + c.len * 0.3:
				return false
	if bool(c.d["climb"]):
		for other in _climbers:
			var oc := other as Cat
			if oc == c or not bool(oc.d["climb"]) or oc.away:
				continue
			var need := (oc.len + c.len) * 0.6
			if Vector2(oc.pos.x, oc.pos.z).distance_to(b) < need or Vector2(oc.target.x, oc.target.z).distance_to(b) < need:
				return false
		# never step onto a little cat (it would end up inside the big one)
		for other in cats:
			var sc := other as Cat
			if sc == c or bool(sc.d["climb"]) or sc.away or sc.indoor:
				continue
			if Vector2(sc.pos.x, sc.pos.z).distance_to(b) < c.len * 0.6 + sc.len * 0.5:
				return false
	else:
		# little cats walk round the big ones, not into them
		for other in _climbers:
			var oc2 := other as Cat
			if oc2.away:
				continue
			var need2 := oc2.len * 0.6 + c.len * 0.5
			var op := Vector2(oc2.pos.x, oc2.pos.z)
			if _seg_d(op, a, b) < need2 or Vector2(oc2.target.x, oc2.target.z).distance_to(b) < need2:
				return false
	return true


func _floor_y(c: Cat, p: Vector3) -> float:
	return c.home.y if c.indoor else height(p.x, p.z)


func _set_state(c: Cat, s: String, t: float) -> void:
	c.state = s
	c.st_t = t


func _cat_tick(c: Cat, delta: float, pl: Vector3, pv: bool, cam_ref: Vector3, on_cat: int) -> void:
	var near_cam := c.node.global_position.distance_to(cam_ref) < clampf(26.0 + 22.0 * c.h, 30.0, 420.0)
	c.react_cd = maxf(0.0, c.react_cd - delta)
	c.bat_cd = maxf(0.0, c.bat_cd - delta)
	c.st_t -= delta
	var dp := Vector2(pl.x - c.pos.x, pl.z - c.pos.z)
	var dist := dp.length()
	var riding := on_cat == c.id
	# --- reactions to Wren
	var in_play: bool = PLAY_STATES.has(c.state)
	if pv and not frozen and not riding and c.react_cd <= 0.0 and not in_play:
		var react_r := 3.0 + 2.2 * c.h
		if dist < react_r and absf(pl.y - c.pos.y) < 2.0 + c.h:
			if bool(c.d["batter"]) and c.bat_cd <= 0.0 and on_cat < 0 and dist < 1.0 + c.len * 0.75 and _facing(c, dp) and not (Game.player.in_boat or Game.player.is_climbing):
				_set_state(c, "windup", 0.38)
				c.react_cd = 1.0
			elif bool(c.d["shy"]):
				if c.perch:
					_set_state(c, "hide", _rng.randf_range(3.0, 6.0))
				else:
					var away := Vector3(-dp.x, 0, -dp.y).normalized()
					var tp := c.pos + away * _rng.randf_range(3.0, 6.0)
					if (tp - c.home).length() > c.roam:
						tp = c.home + (tp - c.home).limit_length(c.roam)
					if _walk_ok(c, c.pos, tp) and _path_clear(c, c.pos, tp):
						tp.y = _floor_y(c, tp)
						c.target = tp
						_set_state(c, "dart", 3.0)
					else:
						_set_state(c, "hide", _rng.randf_range(3.0, 5.0))
				c.react_cd = 6.0
			elif c.h >= 2.0 and c.state != "walk":
				_set_state(c, "glance", _rng.randf_range(2.5, 4.0))
				c.react_cd = 5.0
	# --- states
	var want_walk := 0.0
	var want_loaf := 0.0
	var want_stretch := 0.0
	var want_groom := 0.0
	var want_look := Vector2(sin(_t * 0.4 + c.id) * 0.25, 0.0)
	var want_tail := 0.35
	var tail_rate := 1.6
	var want_swipe := 0.0
	var moving := false
	var spd := c.speed
	match c.state:
		"walk", "dart":
			if frozen:
				_set_state(c, "idle", 1.0)
			else:
				if c.state == "dart":
					spd = c.speed * 3.2
				var to := Vector3(c.target.x - c.pos.x, 0, c.target.z - c.pos.z)
				if to.length() < 0.25 + c.len * 0.1 or c.st_t <= 0.0:
					if c.state == "dart":
						_set_state(c, "hide", _rng.randf_range(2.5, 5.0))
					else:
						_set_state(c, "idle", _rng.randf_range(1.0, 3.0))
				else:
					var want_yaw := atan2(to.x, to.z)
					var tr := (8.0 if c.state == "dart" else 3.0) / sqrt(maxf(1.0, c.h))
					c.yaw = lerp_angle(c.yaw, want_yaw, clampf(tr * delta, 0.0, 1.0))
					var fwd := Vector3(sin(c.yaw), 0, cos(c.yaw))
					var face := fwd.dot(to.normalized())
					var step := fwd * spd * clampf(face, 0.15, 1.0) * delta
					var np := c.pos + step
					if bool(c.d["climb"]) and not _walk_ok(c, c.pos, np + fwd * c.len * 0.2):
						_set_state(c, "idle", 1.5)
					else:
						np.y = _floor_y(c, np)
						c.pos = np
						moving = true
						want_walk = 1.25 if c.state == "dart" else 1.0
						want_tail = 0.25
		"windup":
			want_swipe = 0.65
			want_look = _look_at(c, dp)
			want_tail = 1.0
			tail_rate = 7.0
			if c.st_t <= 0.0:
				_set_state(c, "swipe", 0.35)
				_bat(c)
		"swipe":
			want_swipe = 1.0
			want_look = _look_at(c, dp)
			if c.st_t <= 0.0:
				c.bat_cd = 6.0
				_set_state(c, "idle", 1.5)
		"glance":
			want_look = _look_at(c, dp)
			want_tail = 1.1
			tail_rate = 5.5
			if c.st_t <= 0.0:
				_set_state(c, "idle", 1.0)
		"nap":
			want_loaf = 1.0
			want_tail = 0.1
			if c.st_t <= 0.0:
				_set_state(c, "stretch", 1.6)
		"hide":
			want_loaf = 1.0
			want_tail = 0.05
			want_look = Vector2(0, 0.2)
			if c.st_t <= 0.0:
				_set_state(c, "idle", 1.0)
		"groom":
			want_groom = 1.0
			want_look = Vector2(0.3 * sin(_t * 3.0), 0.0)
			if c.st_t <= 0.0:
				_set_state(c, "idle", 1.0)
		"stretch":
			want_stretch = 1.0
			want_tail = 0.8
			if c.st_t <= 0.0:
				_set_state(c, "idle", 1.0)
		"shoulder", "cuddle":
			want_loaf = 0.75 if c.state == "shoulder" else 0.45
			want_tail = 1.15
			tail_rate = 5.0
			want_look = Vector2(sin(_t * 2.2 + c.id) * 0.25, -0.15)
		"zoomies":
			c.play_angle += delta * 6.8
			var rad := 1.45 + 0.35 * sin(c.play_angle * 2.0)
			var np := c.play_center + Vector3(cos(c.play_angle) * rad, 0.0, sin(c.play_angle) * rad)
			if _walk_ok(c, c.pos, np):
				var tang := Vector3(-sin(c.play_angle), 0.0, cos(c.play_angle))
				c.yaw = atan2(tang.x, tang.z)
				np.y = _floor_y(c, np)
				c.pos = np
				moving = true
				spd = c.speed * 3.4
				want_walk = 1.35
			want_tail = 1.25
			tail_rate = 8.0
			if c.st_t <= 0.0:
				_set_state(c, "nap", 2.2)
		"seek_buddy":
			if c.buddy_id >= 0 and c.buddy_id < cats.size() and not cats[c.buddy_id].away:
				var bd: Cat = cats[c.buddy_id]
				var to_b := Vector3(bd.pos.x - c.pos.x, 0.0, bd.pos.z - c.pos.z)
				var stop_d := maxf(1.0, (c.len + bd.len) * 0.48)
				if to_b.length() <= stop_d + 0.4 or c.st_t <= 0.0:
					c.yaw = atan2(to_b.x, to_b.z)
					bd.yaw = atan2(-to_b.x, -to_b.z)
					bd.buddy_id = c.id
					_set_state(c, "play_buddy", 4.2)
					_set_state(bd, "play_buddy", 4.2)
					if sfx:
						sfx.meow(bd.d, 5.0)
					Fx.sparks((c.node.global_position + bd.node.global_position) * 0.5 + Vector3(0, c.h * 0.8 + 0.3, 0), Color("ff93c4"), 10)
				else:
					var want_yaw := atan2(to_b.x, to_b.z)
					c.yaw = lerp_angle(c.yaw, want_yaw, clampf(6.5 * delta, 0.0, 1.0))
					var fwd := Vector3(sin(c.yaw), 0.0, cos(c.yaw))
					spd = c.speed * 2.5
					var np2 := c.pos + fwd * spd * delta
					if _walk_ok(c, c.pos, np2):
						np2.y = _floor_y(c, np2)
						c.pos = np2
						moving = true
						want_walk = 1.25
					else:
						_set_state(c, "idle", 1.2)
			else:
				_set_state(c, "idle", 1.0)
		"play_buddy":
			var ph_b := _t * 6.5 + float(c.id)
			want_swipe = 0.85 if sin(ph_b) > 0.15 else 0.0
			want_stretch = 0.55 if sin(ph_b) < -0.35 else 0.0
			want_tail = 1.3
			tail_rate = 7.5
			if c.buddy_id >= 0 and c.buddy_id < cats.size():
				var bd2: Cat = cats[c.buddy_id]
				var dv_b := Vector2(bd2.pos.x - c.pos.x, bd2.pos.z - c.pos.z)
				c.yaw = lerp_angle(c.yaw, atan2(dv_b.x, dv_b.y) + sin(ph_b * 0.5) * 0.35, clampf(7.0 * delta, 0.0, 1.0))
				want_look = Vector2(sin(ph_b) * 0.4, 0.0)
			if c.st_t <= 0.0:
				c.buddy_id = -1
				_set_state(c, "stretch", 1.5)
		"leapfrog":
			var dur := 1.15
			var u := clampf(1.0 - c.st_t / dur, 0.0, 1.0)
			var across := c.play_center + (c.play_center - c.home_before_ride).normalized() * 2.2
			var lp := c.home_before_ride.lerp(across, u)
			if _walk_ok(c, c.pos, Vector3(lp.x, _floor_y(c, lp), lp.z)):
				lp.y = _floor_y(c, lp) + sin(u * PI) * 2.35
				c.pos = lp
			want_stretch = 0.65
			want_tail = 1.2
			tail_rate = 7.0
			if c.st_t <= 0.0:
				c.pos.y = _floor_y(c, c.pos)
				_set_state(c, "stretch", 1.4)
		"biscuits":
			want_groom = 0.65 + 0.35 * sin(_t * 8.0)
			want_swipe = 0.55 + 0.45 * cos(_t * 8.0)
			want_tail = 0.9
			tail_rate = 4.0
			want_look = _look_at(c, dp)
			if c.st_t <= 0.0:
				_set_state(c, "nap", 2.4)
		"spin_tail":
			c.yaw += delta * 11.5
			want_walk = 1.35
			moving = true
			spd = c.speed * 2.2
			want_tail = 1.4
			tail_rate = 10.0
			want_look = Vector2(1.05, 0.15)
			if c.st_t <= 0.0:
				_set_state(c, "nap", 2.0)
		"skunk_freeze":
			want_tail = 1.45
			tail_rate = 11.0
			want_look = Vector2(sin(_t * 14.0) * 0.45, -0.15)
			if c.st_t <= 0.0:
				_set_state(c, "dart", 2.2)
				var away_s := Vector3(-dp.x, 0, -dp.y).normalized()
				var tp_s := c.pos + away_s * 5.0
				if _walk_ok(c, c.pos, tp_s):
					tp_s.y = _floor_y(c, tp_s)
					c.target = tp_s
		"seek_trough":
			if frozen or c.trough_idx < 0 or play == null or c.trough_idx >= play.troughs.size():
				_set_state(c, "idle", 1.0)
			else:
				var to_t := Vector3(c.target.x - c.pos.x, 0.0, c.target.z - c.pos.z)
				if to_t.length() < 0.45 + c.len * 0.15 or c.st_t <= 0.0:
					var tr_p: Vector3 = play.troughs[c.trough_idx]["pos"]
					c.yaw = atan2(tr_p.x - c.pos.x, tr_p.z - c.pos.z)
					c.munch_fx = 0.4
					_set_state(c, "munch", _rng.randf_range(5.0, 8.5))
				else:
					var want_yaw := atan2(to_t.x, to_t.z)
					c.yaw = lerp_angle(c.yaw, want_yaw, clampf(4.5 * delta, 0.0, 1.0))
					var fwd := Vector3(sin(c.yaw), 0.0, cos(c.yaw))
					spd = c.speed * 1.9
					var np3 := c.pos + fwd * spd * delta
					if _walk_ok(c, c.pos, np3):
						np3.y = _floor_y(c, np3)
						c.pos = np3
						moving = true
						want_walk = 1.15
						want_tail = 0.85
						tail_rate = 4.0
					else:
						_set_state(c, "idle", 1.4)
		"munch":
			want_look = Vector2(sin(_t * 6.0) * 0.15, 0.42 + 0.16 * sin(_t * 9.0))
			want_tail = 0.75
			tail_rate = 3.5
			c.munch_fx -= delta
			if c.munch_fx <= 0.0:
				c.munch_fx = 1.1
				if near_cam:
					Fx.dust(c.node.global_position + Vector3(sin(c.yaw) * c.len * 0.45, c.h * 0.45, cos(c.yaw) * c.len * 0.45), 3, Color("f0b45a"), 0.25)
			if c.st_t <= 0.0:
				c.trough_idx = -1
				_set_state(c, "groom", 2.5)
		_:
			if c.st_t <= 0.0:
				var r := _rng.randf()
				var tr_id := play.nearest_trough_for(c) if (play != null and not frozen and r < 0.14) else -1
				if tr_id >= 0:
					var tp_tr: Vector3 = play.troughs[tr_id]["pos"]
					var ang_tr := atan2(c.pos.z - tp_tr.z, c.pos.x - tp_tr.x) + _rng.randf_range(-0.5, 0.5)
					var spot_tr := tp_tr + Vector3(cos(ang_tr), 0.0, sin(ang_tr)) * (2.25 + c.len * 0.45)
					if _walk_ok(c, c.pos, spot_tr):
						spot_tr.y = _floor_y(c, spot_tr)
						c.target = spot_tr
						c.trough_idx = tr_id
						_set_state(c, "seek_trough", 12.0)
					else:
						_set_state(c, "idle", 2.0)
				elif not frozen and not c.perch and r < 0.46 and _pick_target(c):
					_set_state(c, "walk", 8.0 + c.roam / maxf(0.5, c.speed) * 1.5)
				elif r < 0.64:
					_set_state(c, "nap", _rng.randf_range(5.0, 12.0))
				elif r < 0.80:
					_set_state(c, "groom", _rng.randf_range(2.0, 4.0))
				elif r < 0.90:
					_set_state(c, "stretch", 1.6)
				else:
					_set_state(c, "idle", _rng.randf_range(1.5, 4.0))
	if riding and c.state == "nap":
		pass
	# --- pose (eased)
	var k := clampf(delta * 3.0, 0.0, 1.0)
	c.walk = move_toward(c.walk, want_walk, delta * 4.0)
	c.loaf = move_toward(c.loaf, want_loaf, delta * 0.9)
	c.stretch = move_toward(c.stretch, want_stretch, delta * 1.6)
	c.groom = move_toward(c.groom, want_groom, delta * 2.0)
	c.swipe = move_toward(c.swipe, want_swipe, delta * (9.0 if want_swipe > c.swipe else 3.0))
	c.look = c.look.lerp(want_look, k)
	c.tail = lerpf(c.tail, want_tail, k)
	c.tail_rate = lerpf(c.tail_rate, tail_rate, k)
	c.blink_t -= delta
	var want_blink := 1.0 if c.state == "nap" or c.state == "hide" and c.h < 1.2 else 0.0
	if c.blink_t <= 0.0:
		c.blink_t = _rng.randf_range(2.0, 5.0)
	if c.blink_t < 0.12:
		want_blink = 1.0
	c.blink = move_toward(c.blink, want_blink, delta * 9.0)
	if moving:
		c.ph += delta * spd / maxf(0.05, c.h * 0.42) * 2.2
	_place(c)
	if bool(c.d["climb"]):
		_shapes_pose(c)
	if near_cam:
		if not c.anim_on:
			c.mi.material_override = Model.material(c.indoor)
		c.anim_on = true
		c.mi.set_instance_shader_parameter("a1", Vector4(c.ph, c.walk, c.loaf, c.stretch))
		c.mi.set_instance_shader_parameter("a2", Vector4(c.groom, c.look.x, c.look.y, c.blink))
		c.mi.set_instance_shader_parameter("a3", Vector4(c.tail, c.tail_rate, c.swipe, float(c.id) * 1.7))
		if c.shade:
			c.shade.set_instance_shader_parameter("a1", Vector4(c.ph, c.walk, c.loaf, c.stretch))
	elif c.anim_on:
		c.anim_on = false
		c.mi.material_override = Model.plain_material(c.indoor)
		c.mi.set_instance_shader_parameter("a1", Vector4(0.0, 0.0, c.loaf, 0.0))
		if c.shade:
			c.shade.set_instance_shader_parameter("a1", Vector4(0.0, 0.0, c.loaf, 0.0))
		c.mi.set_instance_shader_parameter("a3", Vector4(0.2, 1.0, 0.0, float(c.id) * 1.7))


func _facing(c: Cat, dp: Vector2) -> bool:
	var fwd := Vector2(sin(c.yaw), cos(c.yaw))
	return fwd.dot(dp.normalized()) > 0.2


func _look_at(c: Cat, dp: Vector2) -> Vector2:
	var rel := wrapf(atan2(dp.x, dp.y) - c.yaw, -PI, PI)
	var p = Game.player
	var up := 0.0
	if p != null and is_instance_valid(p):
		var dy: float = to_local(p.global_position).y - (c.pos.y + c.h * 0.8)
		up = clampf(atan2(dy, maxf(0.5, dp.length())), -0.6, 0.5)
	return Vector2(clampf(rel, -1.1, 1.1), up)


## Climbable cats: lying down lowers the body collider, folds the legs away.
func _shapes_pose(c: Cat) -> void:
	var drop: float = 0.85 * float(c.geo["hip"]) * c.h * c.loaf
	for k in c.shapes.size():
		var cs: CollisionShape3D = c.shapes[k]
		var rest: Vector3 = c.shape_rest[k]
		if k < 2:
			cs.position = rest - Vector3(0, drop, 0)
		else:
			cs.disabled = c.loaf > 0.5


## A playful paw swipe: Wren tumbles back, cartoon style, no damage.
func _bat(c: Cat) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or p.in_boat or p.is_climbing:
		return
	var pl := to_local(p.global_position)
	var dp := Vector3(pl.x - c.pos.x, 0, pl.z - c.pos.z)
	if dp.length() > 1.6 + c.len * 0.8:
		return   # she moved away during the wind-up
	var dir := dp.normalized()
	if dir.length() < 0.1:
		dir = Vector3(sin(c.yaw), 0, cos(c.yaw))
	var side := Vector3(dir.z, 0, -dir.x) * 0.35
	var power := 9.0 + minf(c.h, 6.0) * 1.2
	p.knock = global_transform.basis * (dir + side).normalized() * power
	p.velocity.y = 6.5 + minf(c.h, 6.0) * 0.4
	p.state = "hurt"
	p.t_state = 0.0
	p.aiming = false
	bats += 1
	Sfx.play("pop", 0.1, -2.0)
	Sfx.play("swish", 0.08, -4.0)
	Fx.impact(p.global_position + Vector3(0, 0.9, 0), Color(1, 1, 0.9), 0.6)
	Game.rumble(0.3, 0.2, 0.15)


## Climbing a moving cat: Wren is carried along with it.
func _carry(p) -> void:
	for cc in _climbers:
		var c := cc as Cat
		if c.away:
			continue
		var xf := c.node.global_transform
		if c.last_xf != xf and c.last_xf != Transform3D.IDENTITY and (p.state == "climb" or p.state == "mantle"):
			var lp: Vector3 = c.last_xf.affine_inverse() * p.global_position
			var r := c.len * 0.75 + 1.5
			if Vector2(lp.x, lp.z).length() < r and lp.y < c.h * 1.1 + 1.0:
				var dxf := xf * c.last_xf.affine_inverse()
				p.global_position = dxf * p.global_position
				p.climb_n = (dxf.basis * p.climb_n).normalized()
				if p.state == "mantle":
					p.mantle_from = dxf * p.mantle_from
					p.mantle_to = dxf * p.mantle_to
				carried += 1
		c.last_xf = xf


# ------------------------------------------------------------------ seeing

func _sight_tick(cam: Camera3D) -> void:
	_unseen_t -= get_physics_process_delta_time()
	if _unseen_t <= 0.0 or _unseen.is_empty():
		_unseen_t = 1.0
		_unseen.clear()
		for i in cats.size():
			if not is_seen(i):
				_unseen.append(i)
	if _unseen.is_empty() or cam == null:
		return
	for k in mini(PER_STEP, _unseen.size()):
		_rr = (_rr + 1) % _unseen.size()
		var i: int = _unseen[_rr]
		if is_seen(i):
			continue
		sight_checks += 1
		if can_see(i, cam):
			mark_seen(i, cam.global_position.distance_to(cat_global(i)))


func mark_seen(i: int, dist: float = 20.0) -> void:
	if is_seen(i):
		return
	Game.set_flag("cat_%d" % i)
	_unseen.erase(i)
	_seen_n = _count_seen()
	var c: Cat = cats[i]
	# Names now display via proximity (cats_play.gd Nearby Cats panel + 3D tag) instead of sight-toast spam!
	if sfx:
		sfx.meow(c.d, dist)
	# a little "seen!" sparkle over the cat
	var top := c.node.global_position + Vector3(0, c.h * 1.15 + 0.4, 0)
	Fx.sparks(top, Color("9dff8a"), 6)
	var lb := Label3D.new()
	lb.text = "✓"
	lb.font = UI.font()
	lb.font_size = 96
	lb.outline_size = 18
	lb.modulate = Color("7dff7a")
	lb.outline_modulate = Color(0.1, 0.07, 0.13)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.fixed_size = true
	lb.pixel_size = 0.0007
	add_child(lb)
	lb.global_position = top
	var tw := lb.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lb, "global_position", top + Vector3(0, 0.6 + c.h * 0.2, 0), 1.2)
	tw.tween_property(lb, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tw.chain().tween_callback(lb.queue_free)
	cat_seen.emit(i)


## Names go through the HUD's one message queue, one at a time, so several
## cats seen together still each get their moment.
func _names_tick() -> void:
	if _names.is_empty() or Game.hud == null:
		return
	var hud = Game.hud
	if not (hud._msg_queue as Array).is_empty() or hud._msg_hold():
		return
	var cur := str(hud._msg_cur.get("text", ""))
	if cur != "" and float(hud._msg_age) < 1.0:
		return
	hud.toast(str(_names.pop_front()), 2.6, 1)


func _celebrate_check() -> void:
	if _celebrating or Game.flag("c_cats") or _seen_n < Data.GOAL:
		return
	if not Game.can_act() or (Game.hud != null and Game.hud.dialog_active):
		return
	_celebrate()


## 100 cats spotted (out of 120): a cat chorus, sparkles, the Gem Container, and Cat Adoption!
func _celebrate() -> void:
	_celebrating = true
	Game.set_flag("c_cats")
	Game.add_container()
	celebrated = true
	Music.stinger("item_get")
	var p = Game.player
	if p != null and is_instance_valid(p):
		for k in 6:
			Fx.sparks(p.global_position + Vector3(cos(k) * 1.5, 1.5 + k * 0.3, sin(k) * 1.5), [Color("ffcf26"), Color("ff8ac4"), Color("7dff7a")][k % 3], 8)
		var pl := to_local(p.global_position)
		for cc in cats:
			var c := cc as Cat
			if Vector2(c.pos.x - pl.x, c.pos.z - pl.z).length() < 60.0 + c.h * 3.0 and c.state != "walk" and c.state != "dart":
				_set_state(c, "glance", 3.5)
	if sfx and sfx.ready_now():
		for b in [0, 2, 5]:
			sfx.meow({"h": [0.5, 2.0, 30.0][[0, 2, 5].find(b)], "id": b}, 30.0)
	await Game.say([["★ Gem Container!", "You spotted 100 cats (out of %d!), from the teeny ones to the ENORMOUS ones! Your Health Gems went up by one, you're fully healed, and the Cat Adoption Office is now open!" % Data.COUNT]])
	if adopt != null:
		await adopt.offer()
	_celebrating = false


# ------------------------------------------------------------------ counter

func _counter_tick(delta: float, show: bool) -> void:
	if Game.hud == null:
		return
	if counter == null or not is_instance_valid(counter):
		if not show:
			return
		_make_counter()
	var n := maxi(0, _seen_n) if show or _shown_n < 0 else _shown_n
	if n != _shown_n:
		if _shown_n >= 0 and n > _shown_n:
			_bump = 1.0
		_shown_n = n
		if n < Data.GOAL:
			(counter.get_node("L") as Label).text = "Cats seen %d/%d" % [n, Data.GOAL]
		else:
			(counter.get_node("L") as Label).text = "Cats seen %d/%d ★" % [n, Data.COUNT]
	var want: bool = show and not Game.hud.dialog_active
	_counter_k = move_toward(_counter_k, 1.0 if want else 0.0, delta * (5.0 if want else 2.0))
	counter.modulate.a = _counter_k
	counter.visible = _counter_k > 0.01
	_bump = move_toward(_bump, 0.0, delta * 2.5)
	counter.scale = Vector2.ONE * (1.0 + 0.18 * _bump)


func _make_counter() -> void:
	var layer: Control = Game.hud.hud_layer
	var pill := PanelContainer.new()
	pill.name = "CatsCounter"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.16, 0.72)
	sb.set_corner_radius_all(22)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.name = "L"
	l.add_theme_font_override("font", UI.font_title())
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color("ffe9a8"))
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.13))
	l.add_theme_constant_override("outline_size", 8)
	l.text = "Cats seen 0/100"
	pill.add_child(l)
	pill.anchor_left = 1.0
	pill.anchor_right = 1.0
	pill.offset_left = -360
	pill.offset_right = -24
	pill.offset_top = 150
	pill.offset_bottom = 206
	pill.pivot_offset = Vector2(168, 28)
	pill.modulate.a = 0.0
	layer.add_child(pill)
	counter = pill
	_shown_n = -1


func _exit_tree() -> void:
	if counter != null and is_instance_valid(counter):
		counter.queue_free()
	if sfx:
		sfx.finish()


# ------------------------------------------------------------------ views

## A spot where Wren can stand and see cat `i`: {"pos" (feet), "eye", "ok"}.
func view_spot(i: int) -> Dictionary:
	var c: Cat = cats[i]
	var cp := cat_global(i)
	var space := get_world_3d().direct_space_state
	var dd := clampf(5.0 + c.len * 1.4, 5.0, see_dist(c.h) * 0.7)
	var probe := SphereShape3D.new()
	probe.radius = 0.45
	var rings: Array = [3.0, 5.0, 7.0, 9.0, 12.0] if c.indoor else [dd, dd * 0.6, dd * 1.5, dd * 2.5, dd * 4.0]
	for ring in rings:
		for k in 16:
			var a := TAU * k / 16.0
			var lp := to_local(cp) + Vector3(cos(a), 0, sin(a)) * float(ring)
			if inland(lp.x, lp.z) < 0.15:
				continue
			if c.indoor and not Desert.in_chamber(Vector2(lp.x, lp.z), 0.8) and not Desert.in_corridor(Vector2(lp.x, lp.z)):
				continue
			var feet := to_global(Vector3(lp.x, height(lp.x, lp.z), lp.z))
			var from := feet + Vector3(0, 60, 0)
			if c.indoor:
				from = Vector3(feet.x, maxf(feet.y, cp.y) + 2.5, feet.z)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, feet - Vector3(0, 5, 0), 1))
			if not hit.is_empty():
				feet = hit.position
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = probe
			sq.collision_mask = 1
			sq.transform = Transform3D(Basis(), feet + Vector3(0, 0.9, 0))
			if not space.intersect_shape(sq, 1).is_empty():
				continue
			var eye := feet + Vector3(0, 2.4, 0)
			for pt in sample_points(i):
				var excl: Array[RID] = []
				if c.node is CollisionObject3D:
					excl.append((c.node as CollisionObject3D).get_rid())
				var q := PhysicsRayQueryParameters3D.create(eye, pt, 1 | SIGHT_LAYER, excl)
				q.collide_with_areas = true
				if space.intersect_ray(q).is_empty():
					return {"pos": feet, "eye": eye, "at": pt, "ok": true}
	return {"pos": cp, "eye": cp, "at": cp, "ok": false}
