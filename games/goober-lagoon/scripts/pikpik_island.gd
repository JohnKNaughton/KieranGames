extends Node3D
## Pikpik Island (cell 0,5): a small overgrown garden full of giant household
## junk, played from a tilted overhead camera with a crowd of Pikpiks. This is
## the LEVEL (agent L): terrain, nav, gates, treasures, folk, music. The squad,
## camera and controls are the CORE (pikpik_mode.gd, pikpik_squad.gd).
##
## North is -z (the dock, facing Gullhaven). The map, and what opens what:
##   Crumb Cove (dock, Toasty Pod) --wall--> Button Green (Soggy + Zippy Pods)
##   Green --bridge--> Ember Patch: valve (Toasty) -> Soggy Pod seed -> Soggies
##   Green --canal sluice (Soggy)--> Teacup Tides: key -> cage -> Zippy Pod seed
##   Green --spark door (Zippy)--> Cupboard Hub
##     Hub --shock fence (Zippy)--> Fizzwick Copse: ledge -> ribbon ramp
##     Hub --kitchen scale (20)--> Tap Yard: hot + cold taps at once (Toasty +
##     Soggy) --> Lintwick's Den (boss) --stump--> the Great Jar (all three)
##   Shortcuts, each opened from its far side: bramble (Cove-Ember nook), cork
##   (ledge-Ember), drawer (Yard-Tides), sugar wall (Jar-Hub).
## PREREQ below is that graph; pikpik_level_steps.gd checks it against the real
## nav grid in every reachable state.
##
## The ground is one 1 m height grid built from capsules (PRIMS): inside a
## capsule is floor, outside is hedge bank. Nav (walkable / throw_ok / reach)
## is a lookup in the same grid. Flags: pik_start, pik_g_<gate>, pik_t_<treasure>,
## pik_pod_<type>, pik_done, pik_all (the core keeps pik_pop_<type>).

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Fx = preload("res://scripts/fx.gd")
const PropsScript = preload("res://scripts/props.gd")
const Landmarks = preload("res://scripts/landmarks.gd")
const Tasks = preload("res://scripts/pikpik_tasks.gd")
const Foes = preload("res://scripts/pikpik_foes.gd")
const Models = preload("res://scripts/pikpik_models.gd")
const PikMode = preload("res://scripts/pikpik_mode.gd")

signal nav_changed

const ISLAND_NAME := "Pikpik Island"
const G := 2.0
const N := 201                    # grid points per side
const HALF := 100                 # the grid covers -100..100
const ANIM_DIST := 150.0
const BANK := 3.4                 # hedge banks rise this far above the floor beside them
const DOCK_Z := -81.0             # the land starts here; north of it is the dock
const LEDGE_H := 7.2
const RAMP_FLAT := 0.22           # the first part of the ribbon lies flat on the ledge
const RAMP_FOOT := 255            # kid[] mark: land that lies under the open ribbon ramp

## floor capsules: [x1, z1, x2, z2, radius, height 1, height 2, bank, colour key]
const PRIMS := [
	[0, -64, 0, -64, 13.0, 2.0, 2.0, 3.4, "cove"],
	[0, -70, 0, -90, 7.0, 1.9, 0.35, 3.2, "beach"],
	[0, -54, 0, -36, 3.4, 2.0, 3.0, 3.4, "cove"],
	[0, -20, 0, -20, 17.0, 3.0, 3.0, 3.4, "green"],
	[-14, -21, -38, -25, 3.4, 3.0, 3.6, 3.4, "green"],
	[-50, -27, -50, -27, 14.0, 3.6, 3.6, 3.4, "ember"],
	[-53, -38, -57, -50, 3.2, 3.6, 4.0, 3.4, "ember"],
	[-57, -54, -57, -54, 8.0, 4.0, 4.0, 3.4, "ember"],
	[-61, -27, -69, -27, 2.8, 3.6, 3.6, 3.4, "ember"],
	[-71, -27, -71, -27, 5.0, 3.6, 3.6, 3.4, "ember"],
	[-51, -57, -10, -63, 3.0, 4.0, 2.0, 3.4, "cove"],
	[14, -21, 36, -26, 3.8, 3.0, 2.6, 3.4, "tide"],
	[48, -28, 48, -28, 14.0, 2.6, 2.6, 3.4, "tide"],
	[55, -37, 63, -45, 3.0, 2.6, 2.8, 3.4, "tide"],
	[64, -47, 64, -47, 6.5, 2.8, 2.8, 3.4, "tide"],
	[65, -44, 70, -28, 3.4, 2.8, 2.8, 3.4, "tide"],
	[70, -28, 66, -10, 3.4, 2.8, 2.8, 3.4, "tide"],
	[64, -3, 64, -3, 7.0, 2.8, 2.8, 3.4, "tide"],
	[0, -6, 0, 16, 3.6, 3.0, 4.0, 3.4, "hub"],
	[0, 24, 0, 24, 12.0, 4.0, 4.0, 3.4, "hub"],
	[-9, 23, -27, 22, 3.4, 4.0, 4.4, 3.4, "copse"],
	[-37, 21, -37, 21, 13.0, 4.4, 4.4, 3.4, "copse"],
	[-54, 32, -54, 32, 5.2, LEDGE_H, LEDGE_H, 0.5, "copse"],
	[-56, 28, -61, -2, 3.0, LEDGE_H, 7.0, 2.2, "copse"],
	[-61, -2, -54, -16, 3.0, 7.0, 3.6, 2.4, "ember"],
	[10, 24, 28, 24, 3.4, 4.0, 3.8, 3.4, "hub"],
	[37, 24, 37, 24, 12.0, 3.8, 3.8, 3.4, "yard"],
	[45, 15, 60, 2, 3.0, 3.8, 2.8, 3.4, "yard"],
	[34, 33, 30, 47, 3.4, 3.8, 4.2, 3.4, "yard"],
	[27, 56, 27, 56, 11.5, 4.2, 4.2, 3.4, "den"],
	[18, 57, 3, 58, 3.6, 4.2, 4.6, 3.4, "den"],
	[-7, 60, -7, 60, 14.0, 4.6, 4.6, 3.4, "jar"],
	[-4, 49, -2, 33, 3.2, 4.6, 4.0, 3.4, "jar"],
]
const COLS := {
	"cove": Color("e9d49a"), "beach": Color("f4e2b0"), "green": Color("8fce5e"), "ember": Color("e0a868"),
	"tide": Color("a9dccb"), "hub": Color("b7c98a"), "copse": Color("a8a0d8"), "yard": Color("e6dcc8"),
	"den": Color("c7b49a"), "jar": Color("f0cf7a"),
}
const BANK_COL := Color("5fae4e")
const SAND := Color("f0dca8")
const CENTRE := Vector2(0, -2)

## deep pools: id -> [x1, z1, x2, z2, radius, islets [[x, z, r]]]
const POOLS := {
	"canal": [26, -31, 26, -17, 3.0, []],
	"tide": [46, -27, 46, -27, 8.6, [[49, -24, 2.9]]],
	"tap": [44, 30, 44, 30, 4.4, []],
	"pump": [-8, 69, -8, 69, 4.2, []],
}
## live hazards: id -> [kind, immune type, x1, z1, x2, z2, radius, gate that turns it off]
const HAZARDS := {
	"jets": ["fire", "toasty", -51.5, -43.5, -58.5, -43.5, 2.0, "valve"],
	"embers": ["fire", "toasty", -65.5, -30, -65.5, -24, 1.6, ""],
	"fence": ["shock", "zippy", -18, 27, -18, 18, 1.6, "fence"],
	"hotplate": ["fire", "toasty", 30, 17, 30, 17, 3.0, ""],
	"stove": ["fire", "toasty", -15.5, 54.5, -15.5, 54.5, 3.2, ""],
	"coil": ["shock", "zippy", 1, 54, 1, 54, 3.2, ""],
}
## nav gates (closed = not walkable): id -> [x1, z1, x2, z2, radius]
const GATES := {
	"wall": [-5, -43, 5, -43, 2.0],
	"bridge": [-26.6, -28, -25.4, -18, 3.2],
	"bramble": [-41.5, -63, -40.5, -54, 1.8],
	"spark": [-5, 6, 5, 6, 1.8],
	"ramp": [-51.4, 30.3, -42.7, 24.7, 1.8],
	"cork": [-65, 0, -57, 0, 1.8],
	"scale": [20, 19, 20, 29, 1.8],
	"drawer": [48.5, 5, 55.5, 13, 1.8],
	"taps": [27, 41, 37.5, 42.5, 1.8],
	"stump": [11.5, 52, 11.5, 63, 1.8],
	"sugar": [-8, 42, 2, 42, 1.8],
}
## every challenge: id -> [what it needs first (gate ids), types that do the
## work ([] = any), pods it needs]. "seed_*" deliver a Pod.
const PREREQ := {
	"wall": [[], [], []],
	"bridge": [["wall"], [], []],
	"valve": [["bridge"], ["toasty"], []],
	"seed_soggy": [["valve"], [], []],
	"bramble": [["bridge"], ["toasty"], []],
	"canal": [["wall"], ["soggy"], ["soggy"]],
	"cage": [["wall"], [], ["soggy"]],
	"seed_zippy": [["cage", "wall"], [], ["soggy"]],
	"spark": [["wall"], ["zippy"], ["zippy"]],
	"fence": [["spark"], ["zippy"], ["zippy"]],
	"ramp": [["fence"], ["zippy"], ["zippy"]],
	"cork": [["ramp"], [], ["zippy"]],
	"scale": [["spark"], [], ["zippy"]],
	"drawer": [["scale"], [], []],
	"taps": [["scale"], ["toasty", "soggy"], ["soggy"]],
	"boss": [["taps"], [], []],
	"jar": [["boss"], ["toasty", "soggy", "zippy"], ["soggy", "zippy"]],
	"sugar": [["boss"], [], []],
}
const GATE_IDS := ["wall", "bridge", "valve", "bramble", "canal", "cage", "spark", "fence", "ramp", "cork", "scale", "drawer", "taps", "boss", "jar", "sugar"]
const POD_AT := {"toasty": Vector3(8, 0, -60), "soggy": Vector3(-11, 0, -28), "zippy": Vector3(11, 0, -28)}

## treasures: id -> [name, x, z, need, types, rubies, radius, gate that frees it]
const TREASURES := {
	"button": ["Great Big Button", -8, -69, 3, [], 10, 1.0, ""],
	"spoon": ["Bent Teaspoon", 11, -11, 5, [], 15, 1.2, ""],
	"slipper": ["Left Slipper", -30, -60, 8, [], 20, 1.6, ""],
	"clock": ["Very Late Alarm Clock", -70, -27, 5, ["toasty"], 20, 1.2, ""],
	"rack": ["Haunted Toast Rack", -46, -17, 6, [], 20, 1.3, ""],
	"duck": ["Squeaky Duck", 43, -30, 5, ["soggy"], 20, 1.2, ""],
	"soap": ["Half a Soap", 49, -24, 4, ["soggy"], 15, 1.0, ""],
	"thimble": ["Dented Thimble", 72, -25, 6, [], 20, 1.0, ""],
	"bulb": ["Bright Idea (a light bulb)", -36, 27, 6, [], 20, 1.0, ""],
	"remote": ["Remote Control (remote)", -56, 33, 8, [], 25, 1.4, "ramp"],
	"knight": ["Wooden Knight", 33, 59, 10, [], 30, 1.3, "boss"],
	"teapot": ["Golden Teapot", -7, 60, 20, [], 50, 2.2, "jar"],
}
const DONE_RUBIES := 150          # the Golden Teapot
const ALL_RUBIES := 100           # all twelve treasures
const POD_N := 10                 # Pikpiks a new Pod brings

## pellets: [x, z, need (= Pikpiks grown), type]
const PELLETS := [
	[-9, -60, 1, "toasty"], [4, -73, 1, "toasty"], [10, -15, 2, "toasty"], [-12, -18, 3, "toasty"], [5, -32, 2, "toasty"],
	[-42, -36, 3, "toasty"], [-59, -18, 4, "toasty"], [52, -18, 3, "soggy"], [40, -38, 3, "soggy"],
	[60, -48, 4, "soggy"], [67, 0, 3, "soggy"], [-4, 30, 3, "zippy"], [7, 18, 2, "zippy"], [-30, 14, 3, "zippy"], [-44, 14, 4, "zippy"],
	[33, 31, 3, "soggy"], [44, 20, 3, "toasty"], [22, 60, 4, "zippy"], [-14, 66, 4, "toasty"],
]
const PELLET_BACK := 75.0         # seconds before one grows back

## foes: [id, kind, x, z, (lane end x, z)]
const FOES := [
	["f_green", "snicker", -7, -12], ["f_green2", "snicker", 7, -34 + 8],
	["f_ember", "cinder", -44, -21], ["f_ember2", "cinder", -56, -33],
	["f_nook", "snicker", -60, -57],
	["f_tide", "blorp", 50, -38], ["f_tide2", "blorp", 57, -22],
	["f_lane", "walnut", 66.5, -41, 67, -14],
	["f_hub", "snicker", 4, 29],
	["f_copse", "zapmoth", -32, 17], ["f_copse2", "zapmoth", -42, 25],
	["f_yard", "snicker", 34, 21], ["f_yard2", "blorp", 40, 33],
	["boss", "boss", 28, 57],
]

var world
var mode                          # pikpik_mode.gd
var pods: Dictionary = {}
var unlocked: Dictionary = {"toasty": true, "soggy": false, "zippy": false}
var foes: Array = []
var tasks: Dictionary = {}        # id -> task (gates, seeds, treasures)
var treasures: Dictionary = {}    # id -> task
var pellets: Array = []           # [task, seconds until back]
var folk: Array = []
var clock := 0.0                  # game seconds (tasks use it)
var opened: Dictionary = {}       # gate id -> bool
var gate_nodes: Dictionary = {}   # gate id -> Node3D (look + collider)
var gate_anim: Dictionary = {}    # gate id -> Callable(k): how far it is done
var bodies: Dictionary = {}       # gate / hazard id -> StaticBody3D
var guard := true                 # put Wren back when she gets past a closed gate (tests switch it off)
var scale_count := 0              # Pikpiks on the kitchen scale
var group_k := {"scale": 0.0, "taps": 0.0, "jar": 0.0}
var treasure_found := 0

# --- the grid
var sd: PackedFloat32Array        # signed distance to the nearest floor (inside < 0)
var hgt: PackedFloat32Array       # ground height
var flo: PackedFloat32Array       # floor height before banks and pools
var col: PackedColorArray
var kind: PackedByteArray         # 0 blocked, 1 land, 2 deep pool, 3 gate, 4 hazard
var kid: PackedByteArray          # which pool / gate / hazard
var _ws: PackedFloat32Array
var _bk: PackedFloat32Array
var pool_ids: Array = POOLS.keys()
var gate_ids: Array = GATES.keys()
var haz_ids: Array = HAZARDS.keys()
var pool_off: Array = []
var gate_open: Array = []
var haz_off: Array = []
var haz_immune: Array = []
var pool_y: Array = []
var reach: Dictionary = {}        # "" / type -> PackedByteArray flood from the dock / its Pod
var _reach_todo: Array = []

var _water: Dictionary = {}       # pool id -> MeshInstance3D
var _flames: Dictionary = {}      # hazard id -> [MultiMesh, seeds]
var _t := 0.0
var _slow := 0.0
var _lost_t := 0.0
var _last_ok := Vector3.INF
var _decor: Node3D
var _seed_tint := {}


# ================================================================ build

func build(w) -> void:
	for st in build_steps(w):
		(st as Callable).call()


func build_steps(w) -> Array:
	var s: Array = [_b_start.bind(w)]
	for k in 3:
		s.append(_b_field.bind(k))
	for k in 4:
		s.append(_b_heights.bind(k * 51, mini((k + 1) * 51, N)))
	s.append(_b_pools)
	s.append(_b_nav)
	s.append(_b_mesh.bind(0, 2))
	s.append(_b_mesh.bind(2, 4))
	s.append(_b_ground)
	s.append(_b_gates)
	s.append(_b_tasks)
	s.append(_b_pods)
	s.append(_b_foes)
	s.append(_b_folk)
	s.append(_b_decor_a)
	s.append(_b_decor_b)
	s.append(_b_scatter)
	s.append(_b_finish)
	return s


func _b_start(w) -> void:
	set_process(false)
	world = w
	name = "PikpikIsland"
	set_meta("no_climb", true)
	var nn := N * N
	sd.resize(nn)
	sd.fill(99.0)
	hgt.resize(nn)
	flo.resize(nn)
	_ws.resize(nn)
	_bk.resize(nn)
	col.resize(nn)
	kind.resize(nn)
	kid.resize(nn)
	for i in pool_ids.size():
		pool_off.append(false)
		pool_y.append(0.0)
	for i in gate_ids.size():
		gate_open.append(false)
	for i in haz_ids.size():
		haz_off.append(false)
		haz_immune.append(str(HAZARDS[haz_ids[i]][1]))
	for g in GATE_IDS:
		opened[g] = false
	Music.register_theme("pikpik", song(), "pikpik", 112.0, true)
	Sfx.register_voice("Professor Crumbwell", "Gerald")
	Sfx.register_voice("Dot", "Pip")


## A third of the floor capsules splatted into the grid (only near themselves).
func _b_field(part: int) -> void:
	for pi in range(part, PRIMS.size(), 3):
		var p: Array = PRIMS[pi]
		var ax := float(p[0])
		var az := float(p[1])
		var bx := float(p[2]) - ax
		var bz := float(p[3]) - az
		var r := float(p[4])
		var h1 := float(p[5])
		var h2 := float(p[6])
		var bank := float(p[7])
		var c: Color = COLS[p[8]]
		var ll := bx * bx + bz * bz
		var pad := r + 25.0
		var x0 := maxi(0, int(minf(ax, ax + bx) - pad) + HALF)
		var x1 := mini(N - 1, int(maxf(ax, ax + bx) + pad) + HALF)
		var z0 := maxi(0, int(minf(az, az + bz) - pad) + HALF)
		var z1 := mini(N - 1, int(maxf(az, az + bz) + pad) + HALF)
		for j in range(z0, z1 + 1):
			var z := float(j - HALF) - az
			for i in range(x0, x1 + 1):
				var x := float(i - HALF) - ax
				var u := 0.0
				if ll > 0.0:
					u = clampf((x * bx + z * bz) / ll, 0.0, 1.0)
				var dx := x - bx * u
				var dz := z - bz * u
				var d := sqrt(dx * dx + dz * dz) - r
				var k := j * N + i
				if d < sd[k]:
					sd[k] = d
				if d < 10.0:
					var q := 1.0 / (maxf(d + 1.5, 0.0) + 0.35)
					var w := q * q * q
					_ws[k] += w
					flo[k] += w * lerpf(h1, h2, u)
					_bk[k] += w * bank
					col[k] += c * w


static func _n2(x: float, z: float) -> float:
	return sin(x * 0.37 + 1.3) * cos(z * 0.41 - 0.7) * 0.6 + sin(x * 0.83 - z * 0.71) * 0.4


## > 0 out at sea.
func _shore(x: float, z: float, d: float) -> float:
	var lx := x - CENTRE.x
	var lz := z - CENTRE.y
	var s := minf(d - 7.5, sqrt(lx * lx + lz * lz) - 64.0) + _n2(x * 0.5, z * 0.5) * 2.2
	return maxf(s, -(z + 85.0) + 0.5 * sin(x * 0.6))


func _b_heights(j0: int, j1: int) -> void:
	for j in range(j0, j1):
		var z := float(j - HALF)
		for i in N:
			var x := float(i - HALF)
			var k := j * N + i
			var d := sd[k]
			var f := 3.4
			var bank := BANK
			var c := BANK_COL
			if _ws[k] > 0.0:
				var iw := 1.0 / _ws[k]
				f = flo[k] * iw
				bank = _bk[k] * iw
				c = col[k] * iw
				# far from any floor: blend to the island's general height
				var far := smoothstep(6.0, 10.0, d)
				f = lerpf(f, 3.4, far)
				bank = lerpf(bank, BANK, far)
			flo[k] = f
			var dn := d + 0.35 * _n2(x * 2.1, z * 2.1)
			var up := smoothstep(0.0, 1.3, dn)
			var h := f + bank * up + (0.5 * _n2(x, z) * smoothstep(1.5, 4.0, d) if d > 1.5 else 0.05 * _n2(x * 1.7, z * 1.7))
			c = c.lerp(BANK_COL.lerp(c, 0.18), smoothstep(0.25, 1.0, dn))
			# a worn, paler middle along paths and clearings
			if d < -1.2:
				c = c.lerp(c.lightened(0.22), smoothstep(-1.2, -3.0, d) * (0.6 + 0.4 * _n2(x * 1.3, z * 1.3)))
			# grassy tongues creeping in from the edges
			if d > -5.0 and d < 0.0:
				c = c.lerp(BANK_COL.lightened(0.2), 0.45 * smoothstep(0.15, 0.4, _n2(x * 0.9 + 5.0, z * 0.9)) * smoothstep(-5.0, -1.5, d))
			var s := _shore(x, z, d)
			if s > -1.0:
				c = c.lerp(SAND, smoothstep(-1.0, 1.2, s)).lerp(Color("4f9f9a"), smoothstep(3.0, 7.0, s) * (0.8 + 0.2 * _n2(x, z)))
			if s > 0.0:
				h = lerpf(h, -0.45, smoothstep(0.0, 2.2, s)) if z > -82.0 else lerpf(h, -0.45, smoothstep(0.0, 4.5, s))
				if s > 13.0:
					h = lerpf(-0.45, -7.0, smoothstep(13.0, 16.0, s))
			hgt[k] = h
			col[k] = Color(c.r, c.g, c.b, 1.0)


func _b_pools() -> void:
	# pools dig into their floors
	for pid in pool_ids.size():
		var p: Array = POOLS[pool_ids[pid]]
		var cy := 0.0
		var cn := 0
		_each_cell(p[0], p[1], p[2], p[3], float(p[4]) + 1.5, func(k: int, x: float, z: float, d0: float):
			if sd[k] < 0.6:
				var d := d0 + 1.5
				for isl in p[5]:
					d = maxf(d, float(isl[2]) - Vector2(x - isl[0], z - isl[1]).length())
				hgt[k] = minf(hgt[k], flo[k] - 1.0 * smoothstep(0.4, -1.3, d) + maxf(0.0, sd[k]) * 2.0)
				if d < 0.2:
					col[k] = col[k].lerp(Color("4f9fb0"), 0.75))
		# surface: a little under the lowest bank
		for k2 in _cells_in(p[0], p[1], p[2], p[3], float(p[4])):
			if sd[k2] < -0.5:
				cy += flo[k2]
				cn += 1
		pool_y[pid] = cy / maxi(1, cn) - 0.22
	# the gully under the stick bridge
	var br: Array = GATES["bridge"]
	_each_cell(br[0], br[1], br[2], br[3], 2.2, func(k: int, _x: float, _z: float, d: float):
		if sd[k] < 0.5:
			hgt[k] = flo[k] - 2.2 * smoothstep(0.3, -1.4, d)
			col[k] = col[k].lerp(Color("8a6a48"), 0.8))
	# a scorched patch under the fire hazards, violet under the shocks
	for hid in HAZARDS:
		var hz: Array = HAZARDS[hid]
		var tint := Color("7a4632") if hz[0] == "fire" else Color("6a52b8")
		_each_cell(hz[2], hz[3], hz[4], hz[5], float(hz[6]) + 0.6, func(k: int, _x: float, _z: float, _d: float):
			if sd[k] < 0.3:
				col[k] = col[k].lerp(tint, 0.65))


## Calls f(k, x, z, d) for each grid point inside a capsule (d < 0).
func _each_cell(ax: float, az: float, bx: float, bz: float, r: float, f: Callable) -> void:
	var a := Vector2(ax, az)
	var ab := Vector2(bx, bz) - a
	var ll := ab.length_squared()
	for j in range(maxi(0, int(floorf(minf(az, bz) - r)) + HALF), mini(N - 1, int(ceilf(maxf(az, bz) + r)) + HALF) + 1):
		for i in range(maxi(0, int(floorf(minf(ax, bx) - r)) + HALF), mini(N - 1, int(ceilf(maxf(ax, bx) + r)) + HALF) + 1):
			var p := Vector2(i - HALF, j - HALF)
			var u := clampf((p - a).dot(ab) / ll, 0.0, 1.0) if ll > 0.0 else 0.0
			var d := p.distance_to(a + ab * u) - r
			if d < 0.0:
				f.call(j * N + i, p.x, p.y, d)


func _cells_in(ax: float, az: float, bx: float, bz: float, r: float) -> PackedInt32Array:
	var a := Vector2(ax, az)
	var ab := Vector2(bx, bz) - a
	var ll := ab.length_squared()
	var out := PackedInt32Array()
	for j in range(maxi(0, int(floorf(minf(az, bz) - r)) + HALF), mini(N - 1, int(ceilf(maxf(az, bz) + r)) + HALF) + 1):
		for i in range(maxi(0, int(floorf(minf(ax, bx) - r)) + HALF), mini(N - 1, int(ceilf(maxf(ax, bx) + r)) + HALF) + 1):
			var p := Vector2(i - HALF, j - HALF)
			var u := clampf((p - a).dot(ab) / ll, 0.0, 1.0) if ll > 0.0 else 0.0
			if p.distance_to(a + ab * u) < r:
				out.append(j * N + i)
	return out


func _b_nav() -> void:
	for k in N * N:
		kind[k] = 0
		if sd[k] < -0.55:
			var z := float(k / N - HALF)
			if z > DOCK_Z - 3.0:
				kind[k] = 1
	for i in pool_ids.size():
		var p: Array = POOLS[pool_ids[i]]
		for k in _cells_in(p[0], p[1], p[2], p[3], float(p[4]) - 0.5):
			if kind[k] != 1:
				continue
			var dry := false
			for isl in p[5]:
				if Vector2(float(k % N - HALF) - isl[0], float(k / N - HALF) - isl[1]).length() < float(isl[2]) - 0.4:
					dry = true
			if not dry:
				kind[k] = 2
				kid[k] = i
	for i in haz_ids.size():
		var h: Array = HAZARDS[haz_ids[i]]
		for k in _cells_in(h[2], h[3], h[4], h[5], h[6]):
			if kind[k] == 1:
				kind[k] = 4
				kid[k] = i
	for i in gate_ids.size():
		var g: Array = GATES[gate_ids[i]]
		for k in _cells_in(g[0], g[1], g[2], g[3], g[4]):
			if gate_ids[i] == "ramp":   # makes new ground over the bank; its foot lies on the copse floor
				if kind[k] == 1 and hgt[k] < 5.5:
					kid[k] = RAMP_FOOT
				elif kind[k] == 0:
					kind[k] = 3
					kid[k] = i
			elif kind[k] == 1:
				kind[k] = 3
				kid[k] = i
	for p in POD_AT.values():   # nobody walks through a Pod
		for k in _cells_in(p.x, p.z, p.x, p.z, 1.1):
			kind[k] = 0
	_ramp_cut()


## The copse bank's lip stood up to 0.8 m proud of the ribbon just past the
## ledge's edge, so the unrolled ramp looked broken in two. Shave the ground
## under it (and a little either side) down below the ribbon. Kinds are already
## set; the lip was never higher than a throw clears, and the cliff below the
## lip stays, so nothing new can be walked or thrown.
func _ramp_cut() -> void:
	var g: Array = GATES["ramp"]
	var a := Vector2(g[0], g[1])
	var ab := Vector2(g[2], g[3]) - a
	_each_cell(g[0], g[1], g[2], g[3], 2.3, func(k: int, x: float, z: float, _d: float):
		var u := (Vector2(x, z) - a).dot(ab) / ab.length_squared()
		if u > RAMP_FLAT - 0.01 and u < 0.6 and kind[k] != 1:
			hgt[k] = minf(hgt[k], _ramp_y(x, z) - 0.15))


# ================================================================ nav (contract)

func _cell(x: float, z: float) -> int:
	var i := roundi(x) + HALF
	var j := roundi(z) + HALF
	if i < 0 or j < 0 or i >= N or j >= N:
		return -1
	return j * N + i


func _pass(k: int, type: String) -> bool:
	match kind[k]:
		1:
			return true
		2:
			return pool_off[kid[k]] or type == "soggy" or type == ""
		3:
			return gate_open[kid[k]]
		4:
			return haz_off[kid[k]] or (type != "" and type == haz_immune[kid[k]])
	return false


## Can this type stand here now? "" = a captain, "foe" = a creature. Local xz.
func walkable(x: float, z: float, type: String) -> bool:
	var k := _cell(x, z)
	return k >= 0 and _pass(k, type)


## Ground height (local). Deep water gives the height swimmers float at.
func ground_y(x: float, z: float) -> float:
	var fx := clampf(x + HALF, 0.0, N - 1.001)
	var fz := clampf(z + HALF, 0.0, N - 1.001)
	var i := int(fx)
	var j := int(fz)
	fx -= i
	fz -= j
	var k := j * N + i
	var h := lerpf(lerpf(hgt[k], hgt[k + 1], fx), lerpf(hgt[k + N], hgt[k + N + 1], fx), fz)
	var c := _cell(x, z)
	if c < 0:
		return h
	if kind[c] == 2 and not pool_off[kid[c]]:
		return maxf(h, float(pool_y[kid[c]]) - 0.2)
	if kind[c] == 1 and kid[c] == RAMP_FOOT and opened["ramp"]:
		return maxf(h, _ramp_y(x, z))
	if kind[c] == 3 and gate_open[kid[c]]:
		match gate_ids[kid[c]]:
			"bridge":
				return lerpf(3.3, 3.45, clampf((-22.0 - x) / 8.0, 0.0, 1.0))
			"ramp":
				return _ramp_y(x, z)
	return h


func _ramp_y(x: float, z: float) -> float:
	var g: Array = GATES["ramp"]
	var a := Vector2(g[0], g[1])
	var ab := Vector2(g[2], g[3]) - a
	var u := clampf((Vector2(x, z) - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return lerpf(LEDGE_H, 4.4, clampf((u - RAMP_FLAT) / (1.0 - RAMP_FLAT), 0.0, 1.0))


## Past the dock, on the island.
func on_land(p: Vector3) -> bool:
	var lp := p - global_position
	if absf(lp.x) > 96.0 or lp.z < DOCK_Z or lp.z > 96.0 or lp.y < -2.0 or lp.y > 40.0:
		return false
	return _shore(lp.x, lp.z, sd[_cell(lp.x, lp.z)]) < 0.5


## May a Pikpik of this type fly from `from` to `to` (world)? Never over a pool,
## live hazard, closed gate or bank it couldn't walk; only a Zippy up a ledge.
func throw_ok(from: Vector3, to: Vector3, type: String) -> bool:
	var a := from - global_position
	var b := to - global_position
	if not walkable(b.x, b.z, type):
		return false
	var ha := ground_y(a.x, a.z)
	var hb := ground_y(b.x, b.z)
	var rise := hb - ha
	if rise > 1.9 and (type != "zippy" or rise > 3.2):
		return false
	var d := Vector2(b.x - a.x, b.z - a.z).length()
	var n := maxi(2, int(d / 0.6))
	for i in range(1, n):
		var u := float(i) / n
		var x := lerpf(a.x, b.x, u)
		var z := lerpf(a.z, b.z, u)
		var k := _cell(x, z)
		if k < 0:
			return false
		if _pass(k, type):
			continue
		if kind[k] == 2 or kind[k] == 4:
			return false
		# a bank, lip or the ribbon's drop: fine on the way up (Zippy) or down a ledge
		if kind[k] == 3 and gate_ids[kid[k]] != "ramp":
			return false
		if absf(rise) < 1.9 or hgt[k] > maxf(ha, hb) + 1.1:
			return false
	return true


## Where to bubble a Pikpik that is cut off from its own Pod (a ledge, an odd
## throw): the nearest connected spot to `toward`. INF when it isn't cut off.
func rescue_point(from: Vector3, type: String, toward: Vector3) -> Vector3:
	_flush_reach()
	var r: PackedByteArray = reach.get(type, PackedByteArray())
	if r.is_empty():
		return Vector3.INF
	var lp := from - global_position
	var k := _near_reached(r, lp, 1)
	if k >= 0:
		if walkable(lp.x, lp.z, type):
			# it could walk there and hasn't: jammed. Float it over (it skips nothing:
			# both ends are ground its type can reach on foot)
			var kt := _near_reached(r, toward - global_position, 2)
			if kt < 0:
				return Vector3.INF
			var qt := Vector3(float(kt % N - HALF), 0, float(kt / N - HALF))
			qt.y = ground_y(qt.x, qt.z)
			return to_global(qt) if Vector2(qt.x - lp.x, qt.z - lp.z).length() > 5.0 else Vector3.INF
		# shoved up against a bank: a bubble sets it down beside where it is
		k = _near_reached(r, lp, 3)
		var q := Vector3(float(k % N - HALF), 0, float(k / N - HALF)) if k >= 0 else lp
		q.y = ground_y(q.x, q.z)
		return to_global(q) if k >= 0 else Vector3.INF
	var lt := toward - global_position
	k = _near_reached(r, lt, 14)
	if k < 0:
		var pp: Vector3 = POD_AT[type]
		k = _near_reached(r, pp, 5)
	if k < 0:
		return Vector3.INF
	var x := float(k % N - HALF)
	var z := float(k / N - HALF)
	return to_global(Vector3(x, ground_y(x, z), z))


## Nearest reached cell within `rad` cells of a local point, or -1.
func _near_reached(r: PackedByteArray, lp: Vector3, rad: int) -> int:
	var ci := roundi(lp.x) + HALF
	var cj := roundi(lp.z) + HALF
	var best := -1
	var bd := 1e9
	for j in range(maxi(0, cj - rad), mini(N - 1, cj + rad) + 1):
		for i in range(maxi(0, ci - rad), mini(N - 1, ci + rad) + 1):
			if r[j * N + i] != 0:
				var d := Vector2(i - ci, j - cj).length_squared()
				if d < bd:
					bd = d
					best = j * N + i
	return best


## Flood from a cell over what `type` can walk.
func flood(start: Vector3, type: String) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(N * N)
	var k0 := _cell(start.x, start.z)
	if k0 < 0 or not _pass(k0, type):
		return out
	# what is passable first, once: cheaper than asking per neighbour
	var ok := PackedByteArray()
	ok.resize(N * N)
	for k in N * N:
		if kind[k] != 0 and _pass(k, type):
			ok[k] = 1
	var q := PackedInt32Array([k0])
	out[k0] = 1
	var head := 0
	while head < q.size():
		var k := q[head]
		head += 1
		for o in [1, -1, N, -N]:
			var m: int = k + o
			if m >= 0 and m < N * N and ok[m] == 1 and out[m] == 0:
				out[m] = 1
				q.append(m)
	return out


func _nav_dirty() -> void:
	_reach_todo = ["", "toasty", "soggy", "zippy"]
	nav_changed.emit()


func _flush_reach() -> void:
	while not _reach_todo.is_empty():
		_reach_step()


func _reach_step() -> void:
	var t: String = _reach_todo.pop_front()
	var from := Vector3(0, 0, -72)
	if t != "":
		from = (POD_AT[t] as Vector3) + Vector3(0, 0, 3)
		if not unlocked[t] and t != "toasty":
			reach[t] = PackedByteArray()
			return
	reach[t] = flood(from, t)


## A captain close enough to bother animating for (world point).
func near_captain(p: Vector3, d: float) -> bool:
	var pl = Game.player
	return pl != null and is_instance_valid(pl) and p.distance_squared_to((pl as Node3D).global_position) < d * d


# ================================================================ ground

static var _gmat: ShaderMaterial
static var _wmat: ShaderMaterial


static func ground_mat() -> ShaderMaterial:
	if _gmat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode diffuse_toon, specular_disabled;
varying vec3 wp;
varying vec3 wn;
varying vec3 vc;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, step(COLOR.rgb, vec3(0.04045)));
}
void fragment() {
	vec3 c = vc;
	float n = vn(wp.xz * 0.28) * 0.65 + vn(wp.xz * 0.9) * 0.35;
	c *= mix(0.93, 1.05, step(0.52, n));
	vec2 cell = floor(wp.xz * 1.6);
	float h = h21(cell);
	vec2 fp = fract(wp.xz * 1.6) - 0.5;
	c *= 1.0 - 0.06 * step(length(fp), 0.1 + h * 0.06) * step(0.86, h);
	// banks: packed earth in bands, with a bright grassy lip
	float band = step(0.5, fract(wp.y * 0.85 + vn(wp.xz * 0.35) * 0.9));
	vec3 earth = mix(vec3(0.36, 0.20, 0.11), vec3(0.45, 0.27, 0.15), band);
	earth = mix(earth, vc * 0.6, 0.22);
	float ragged = wn.y + (vn(wp.xz * 1.7) - 0.5) * 0.18;
	c = mix(earth, c, smoothstep(0.60, 0.68, ragged));
	c *= 1.0 + 0.10 * smoothstep(0.60, 0.68, ragged) * (1.0 - smoothstep(0.70, 0.86, ragged));
	// wet sand
	c *= mix(0.84, 1.0, smoothstep(0.02, 0.4, wp.y));
	ALBEDO = c;
	ROUGHNESS = 0.95;
}
"""
		_gmat = ShaderMaterial.new()
		_gmat.shader = sh
	return _gmat


static func water_mat() -> ShaderMaterial:
	if _wmat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 wp;
uniform float dim = 1.0;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float n = vn(wp.xz * 0.7 + vec2(TIME * 0.25, TIME * 0.12));
	float m = vn(wp.xz * 1.5 - vec2(TIME * 0.2, TIME * 0.31));
	float l = abs(n - m);
	vec3 c = mix(vec3(0.10, 0.50, 0.66), vec3(0.16, 0.62, 0.74), step(0.45, n));
	c = mix(c, vec3(0.72, 0.95, 0.98), step(l, 0.035));
	ALBEDO = c * dim;
	ALPHA = 0.78;
}
"""
		_wmat = ShaderMaterial.new()
		_wmat.shader = sh
	return _wmat


## Terrain chunks, 4 x 4 of 50 m; this builds rows j0..j1 of them.
func _b_mesh(j0: int, j1: int) -> void:
	for cj in range(j0, j1):
		for ci in 4:
			_chunk(ci, cj)


func _chunk(ci: int, cj: int) -> void:
	var x0 := ci * 50
	var z0 := cj * 50
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var any := false
	for j in 51:
		for i in 51:
			var k := (z0 + j) * N + x0 + i
			var h := hgt[k]
			# under the sea the seabed is drawn deeper than the collider, so the
			# shelf reads as a turquoise lagoon and not as a ring of surf
			v.append(Vector3(x0 + i - HALF, h if h >= 0.0 else (h * 4.0 if h >= -0.45 else remap(h, -0.45, -7.0, -1.8, -7.0)), z0 + j - HALF))
			var hl := hgt[k - 1] if x0 + i > 0 else h
			var hr := hgt[k + 1] if x0 + i < N - 1 else h
			var hu := hgt[k - N] if z0 + j > 0 else h
			var hd := hgt[k + N] if z0 + j < N - 1 else h
			n.append(Vector3(hl - hr, 2.0, hu - hd).normalized())
			c.append(col[k])
			if i < 50 and j < 50:
				if h < -6.5 and hgt[k + 1] < -6.5 and hgt[k + N] < -6.5 and hgt[k + N + 1] < -6.5:
					continue
				any = true
				var a := j * 51 + i
				# split along the flatter diagonal: crisper bank edges
				if absf(h - hgt[k + N + 1]) < absf(hgt[k + 1] - hgt[k + N]):
					ix.append_array([a, a + 1, a + 52, a, a + 52, a + 51])
				else:
					ix.append_array([a, a + 1, a + 51, a + 1, a + 52, a + 51])
	if not any:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Ground_%d_%d" % [ci, cj]
	mi.mesh = am
	mi.material_override = ground_mat()
	mi.set_meta("_vr", true)
	add_child(mi)


func _b_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "PikGround"
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = N
	hs.map_depth = N
	hs.map_data = hgt
	cs.shape = hs
	body.add_child(cs)
	add_child(body)
	# pools
	for i in pool_ids.size():
		var p: Array = POOLS[pool_ids[i]]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var y: float = pool_y[i]
		for k in _cells_in(p[0], p[1], p[2], p[3], float(p[4]) + 1.0):
			if sd[k] > 1.2:
				continue
			var x := float(k % N - HALF)
			var z := float(k / N - HALF)
			for q in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(x + q.x - 0.5, y, z + q.y - 0.5))
		var mi := MeshInstance3D.new()
		mi.name = "Pool_" + str(pool_ids[i])
		mi.mesh = st.commit()
		mi.material_override = water_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("_vr", true)
		add_child(mi)
		_water[pool_ids[i]] = mi
	# the dock, north: long enough to clear the reef that rings the island
	Toon.solid_box(self, Vector3(5, 0.4, 24), Color("c79a64"), Vector3(0, 0.8, -94.0))
	for k in 6:
		Toon.box(self, Vector3(5.1, 0.06, 0.12), Color("a87b48"), Vector3(0, 1.02, -84.0 - k * 4.0), Vector3.ZERO, false)
	for pz in [-86.0, -95.0, -105.0]:
		for sx in [-2.3, 2.3]:
			Toon.cyl(self, 0.22, 0.26, 3.4, Color("7a5232"), Vector3(sx, -0.1, pz))
	Landmarks.landing_flag(self, Vector3(-3.6, ground_y(-3.6, -80.0), -80.0))
	var lines: Array = ["Welcome to Pikpik Island! Population: small, and growing.", "Past this sign you lead the Pikpiks. {attack} throws one, {jump} whistles them back, {item_prev} and {item_next} change troop."]
	PropsScript.signpost(self, Vector3(3.6, ground_y(3.6, -81.5), -81.5), "Pikpik Island", lines, PI)
	# the way into the hot / shocking places is shut to Wren herself while live
	for hid in HAZARDS:
		bodies[hid] = _hazard_wall(hid)


func _body(nm: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = nm
	add_child(b)
	return b


static func _col_box(b: StaticBody3D, size: Vector3, pos: Vector3, rot_y: float = 0.0) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation.y = rot_y
	b.add_child(cs)


func _capsule_wall(b: StaticBody3D, x1: float, z1: float, x2: float, z2: float, w: float, h: float) -> void:
	var y := ground_y((x1 + x2) * 0.5, (z1 + z2) * 0.5)
	var d := Vector2(x2 - x1, z2 - z1)
	_col_box(b, Vector3(w, h + 3.0, maxf(w, d.length() + w * 0.5)), Vector3((x1 + x2) * 0.5, y + h * 0.5 - 1.5, (z1 + z2) * 0.5), atan2(d.x, d.y))


func _hazard_wall(hid: String) -> StaticBody3D:
	var h: Array = HAZARDS[hid]
	var b := _body("Wall_" + hid)
	if h[2] == h[4] and h[3] == h[5]:
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = float(h[6]) - 0.2
		sh.height = 6.0
		cs.shape = sh
		cs.position = Vector3(h[2], ground_y(h[2], h[3]) + 1.5, h[3])
		b.add_child(cs)
	else:
		_capsule_wall(b, h[2], h[3], h[4], h[5], float(h[6]) * 1.2, 4.0)
	return b


# ================================================================ gates and tasks

func _at(x: float, z: float, up: float = 0.0) -> Vector3:
	return Vector3(x, ground_y(x, z) + up, z)


## A gate's look: everything hangs under one node at `at`.
func _gate_node(id: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "Gate_" + id
	n.position = at
	add_child(n)
	gate_nodes[id] = n
	return n


func _gate_wall(id: String, h: float = 3.4) -> void:
	var g: Array = GATES[id]
	var b := _body("GateBody_" + id)
	_capsule_wall(b, g[0], g[1], g[2], g[3], 1.8, h)
	bodies[id] = b


static func _bake_into(parent: Node3D, b: Dictionary, outline := true) -> MeshInstance3D:
	return GM.place(parent, GM.commit(b), Vector3.ZERO, 0.0, outline)


func _b_gates() -> void:
	# --- the crumb wall: a stale biscuit wedged across the path
	var n := _gate_node("wall", _at(0, -43))
	for lay in 3:
		var b := GM.begin()
		for i in 5:
			var x := -3.6 + i * 1.8
			CM.box(b, Vector3(1.75, 1.0, 1.5), Color("d9a760").lerp(Color("b97f42"), float((i + lay) % 3) * 0.4), Vector3(x, 0.5 + lay * 1.02, 0.05 * (i % 2)), Vector3(0, (i * 7 + lay * 11) % 9 - 4, 0))
			CM.ball(b, 0.16, Color("6a3f22"), Vector3(x + 0.3, 0.7 + lay * 1.02, 0.75))
			CM.ball(b, 0.14, Color("6a3f22"), Vector3(x - 0.4, 0.4 + lay * 1.02, -0.75))
		_bake_into(n, b)
	_gate_wall("wall")
	gate_anim["wall"] = func(k: float): _crumble("wall", k)
	# --- the stick bridge: lolly sticks laid one by one over a gully
	n = _gate_node("bridge", Vector3(-26, 0, -23.1))
	n.rotation.y = 0.165
	for i in 7:
		var b2 := GM.begin()
		CM.box(b2, Vector3(1.12, 0.22, 5.6), Color("f0d8a8").lerp(Color("d8b47a"), (i % 3) * 0.4), Vector3(3.6 - i * 1.2, 3.22, 0), Vector3(0, (i * 5) % 7 - 3, 0))
		_bake_into(n, b2)
	_gate_wall("bridge")
	var deck := _body("Deck_bridge")
	_col_box(deck, Vector3(9.4, 0.4, 5.6), Vector3(-26, 3.2, -23.1), 0.165)
	gate_anim["bridge"] = func(k: float): _planks(k)
	# a spare pile to build from
	var pile := GM.begin()
	for i in 5:
		CM.box(pile, Vector3(0.9, 0.2, 3.4), Color("e8cc96"), Vector3(0.1 * i, 0.12 + i * 0.22, 0), Vector3(0, i * 17 - 30, 0))
	var pn := Node3D.new()
	pn.position = _at(-19.5, -19.5)
	add_child(pn)
	_bake_into(pn, pile)
	# --- the valve in the ember nook, and the glass cloche over the Pod seed
	n = _gate_node("valve", _at(-57.6, -48.6))
	var vb := GM.begin()
	CM.cyl(vb, 0.5, 0.6, 1.2, Color("8a8fa0"), Vector3(0, 0.6, 0))
	CM.torus(vb, 0.75, 1.05, Color("e0453a"), Vector3(0, 1.35, 0))
	for i in 3:
		CM.box(vb, Vector3(1.7, 0.16, 0.2), Color("c23a30"), Vector3(0, 1.35, 0), Vector3(0, i * 60, 0))
	_bake_into(n, vb)
	gate_anim["valve"] = func(k: float): (gate_nodes["valve"] as Node3D).rotation.y = k * TAU * 1.5
	# --- the bramble shortcut
	n = _gate_node("bramble", _at(-41, -58.5))
	for i in 4:
		var bb := GM.begin()
		for q in 5:
			var a := q * 1.3 + i
			CM.torus(bb, 0.5 + 0.12 * (q % 3), 0.78 + 0.12 * (q % 3), Color("5a7a3a").darkened(0.1 * (q % 2)), Vector3(sin(a) * 0.5, 0.8 + 0.5 * (q % 3), -3.0 + i * 2.0 + cos(a) * 0.5), Vector3(a * 40.0, a * 70.0, 0))
			CM.cyl(bb, 0.0, 0.1, 0.35, Color("e8d8b0"), Vector3(sin(a) * 1.0, 1.0 + 0.5 * (q % 3), -3.0 + i * 2.0 + cos(a)), Vector3(a * 50.0, 0, a * 90.0), 5)
			CM.ball(bb, 0.17, Color("c2305a"), Vector3(cos(a) * 0.9, 1.4 + 0.4 * (q % 2), -3.0 + i * 2.0 + sin(a) * 0.6))
		_bake_into(n, bb)
	_gate_wall("bramble")
	gate_anim["bramble"] = func(k: float): _crumble("bramble", k)
	# --- the canal sluice: a cork on a chain
	n = _gate_node("canal", _at(33, -26.6))
	var cb := GM.begin()
	CM.cyl(cb, 0.6, 0.7, 0.9, Color("7a808e"), Vector3(0, 0.45, 0))
	CM.cyl(cb, 0.42, 0.34, 0.7, Color("c99a62"), Vector3(0, 1.15, 0))
	for i in 5:
		CM.torus(cb, 0.1, 0.19, Color("d8dce6"), Vector3(0, 1.6, -0.2 - i * 0.25), Vector3(90.0 * (i % 2), 0, 90))
	_bake_into(n, cb)
	gate_anim["canal"] = func(k: float): (gate_nodes["canal"] as Node3D).position.y = _at(33, -26.6).y + k * 0.5
	# --- the cage (a tea strainer) over the Zippy Pod's seed
	n = _gate_node("cage", _at(64, -2))
	var gb := GM.begin()
	for i in 10:
		var a := TAU * i / 10.0
		for s in 4:
			var v0 := s * 0.36
			var v1 := (s + 1) * 0.36
			var p0 := Vector3(cos(a) * cos(v0), sin(v0), sin(a) * cos(v0)) * 2.2
			var p1 := Vector3(cos(a) * cos(v1), sin(v1), sin(a) * cos(v1)) * 2.2
			var mid := (p0 + p1) * 0.5
			var dir := (p1 - p0)
			CM.cyl(gb, 0.07, 0.07, dir.length(), Color("e0e4ee"), mid, Vector3(rad_to_deg(acos(clampf(dir.normalized().y, -1.0, 1.0))), rad_to_deg(atan2(dir.x, dir.z)), 0), 6)
	CM.torus(gb, 2.1, 2.3, Color("c8ccd8"), Vector3(0, 0.1, 0))
	CM.ball(gb, 0.3, Color("ffd23f"), Vector3(0, 2.3, 0))
	_bake_into(n, gb)
	gate_anim["cage"] = func(k: float): _lift("cage", k, 5.0)
	var lk := GM.begin()   # the lock the key is for
	CM.box(lk, Vector3(1.3, 1.1, 0.6), Color("ffd23f"), Vector3(0, 0.7, 0))
	CM.torus(lk, 0.34, 0.52, Color("c8ccd8"), Vector3(0, 1.35, 0), Vector3(90, 0, 0))
	CM.cyl(lk, 0.16, 0.16, 0.1, Color("4a3020"), Vector3(0, 0.8, 0.31), Vector3(90, 0, 0), 10)
	CM.box(lk, Vector3(0.12, 0.35, 0.1), Color("4a3020"), Vector3(0, 0.6, 0.31))
	var ln := Node3D.new()
	ln.position = _at(66, -7)
	ln.rotation.y = PI
	ln.name = "Lock"
	add_child(ln)
	_bake_into(ln, lk)
	# --- the spark door: a zip fastener closed across the passage
	n = _gate_node("spark", _at(0, 6))
	for sx in [-1.0, 1.0]:
		var zb := GM.begin()
		CM.box(zb, Vector3(4.2, 3.2, 0.4), Color("6a4fb0"), Vector3(sx * 2.15, 1.6, 0))
		for i in 7:
			CM.box(zb, Vector3(0.32, 0.28, 0.62), Color("ffd23f"), Vector3(sx * 0.2, 0.3 + i * 0.44, 0))
		CM.ball(zb, 0.3, Color("d8c8ff"), Vector3(sx * 2.4, 2.1, 0.22), Vector3(1, 1, 0.4))
		_bake_into(n, zb)
	_gate_wall("spark")
	gate_anim["spark"] = func(k: float): _part("spark", k)
	# the broken cable beside it: two sockets with a gap for Zippies to bridge
	var sb := GM.begin()
	for q in [Vector3(-9.5, 0, -8.5), Vector3(-2.6, 0, -4.4)]:
		var gp := _at(q.x, q.z)
		CM.cyl(sb, 0.45, 0.6, 0.9, Color("5a4a8a"), gp + Vector3(0, 0.45, 0))
		CM.ball(sb, 0.34, Color("ffd23f"), gp + Vector3(0, 1.1, 0))
		CM.ball(sb, 0.2, Color("c79bff"), gp + Vector3(0, 1.5, 0))
	for seg in [[Vector3(-2.6, 0, -4.4), Vector3(-3.0, 0, 1.0)], [Vector3(-3.0, 0, 1.0), Vector3(-3.4, 0, 5.6)], [Vector3(-9.5, 0, -8.5), Vector3(-13.0, 0, -8.8)]]:
		var c0 := _at(seg[0].x, seg[0].z, 0.16)
		var c1 := _at(seg[1].x, seg[1].z, 0.16)
		var cd: Vector3 = c1 - c0
		CM.box(sb, Vector3(0.3, 0.26, cd.length()), Color("3a3050"), (c0 + c1) * 0.5, Vector3(0, rad_to_deg(atan2(cd.x, cd.z)), 0))
	CM.box(sb, Vector3(2.2, 1.6, 1.2), Color("ffd23f"), _at(-13.4, -8.8, 0.8), Vector3(0, 90, 0))
	CM.cyl(sb, 0.25, 0.25, 0.3, Color("c8ccd8"), _at(-13.4, -8.8, 1.75))
	var sn := Node3D.new()
	sn.name = "Cable"
	add_child(sn)
	_bake_into(sn, sb)
	# --- the shock fence's generator: a doorbell
	n = _gate_node("fence", _at(-23.6, 22.4))
	var db := GM.begin()
	CM.cyl(db, 0.9, 1.1, 0.5, Color("5a4a8a"), Vector3(0, 0.25, 0))
	CM.ball(db, 0.75, Color("ffd23f"), Vector3(0, 0.55, 0), Vector3(1, 0.75, 1))
	CM.ball(db, 0.16, Color("e0453a"), Vector3(0, 1.2, 0))
	CM.torus(db, 0.9, 1.15, Color("c79bff"), Vector3(0, 0.45, 0))
	_bake_into(n, db)
	gate_anim["fence"] = func(k: float): (gate_nodes["fence"] as Node3D).scale = Vector3(1, 1.0 - 0.35 * k, 1)
	# --- the ribbon ramp, rolled up on its ledge
	n = _gate_node("ramp", Vector3.ZERO)
	var g: Array = GATES["ramp"]
	var ra := Vector3(g[0], LEDGE_H, g[1])
	var rb := Vector3(g[2], 4.4, g[3])
	var rk := ra.lerp(rb, RAMP_FLAT)   # where it tips over the edge
	rk.y = LEDGE_H
	for i in 8:
		var b3 := GM.begin()
		var pa := ra if i < 2 else rk
		var pb := rk if i < 2 else rb
		var cnt := 2 if i < 2 else 6
		var mid2 := pa.lerp(pb, ((i if i < 2 else i - 2) + 0.5) / cnt)
		var dv := pb - pa
		CM.box(b3, Vector3(3.4, 0.18, dv.length() / cnt + 0.06), Color("ff8fb1") if i % 2 == 0 else Color("fff2f6"), mid2, Vector3(rad_to_deg(asin(-dv.normalized().y)), rad_to_deg(atan2(dv.x, dv.z)), 0))
		_bake_into(n, b3)
	var roll := GM.begin()
	CM.cyl(roll, 0.8, 0.8, 3.2, Color("ff8fb1"), Vector3.ZERO, Vector3(0, 0, 90))
	CM.cyl(roll, 0.35, 0.35, 3.4, Color("fff2f6"), Vector3.ZERO, Vector3(0, 0, 90))
	var rn := Node3D.new()
	rn.name = "Roll"
	rn.position = Vector3(-51.6, LEDGE_H + 0.8, 30.4)
	rn.rotation.y = atan2(rb.x - ra.x, rb.z - ra.z)
	add_child(rn)
	_bake_into(rn, roll)
	var rd := _body("Deck_ramp")
	for seg in [[ra, rk], [rk, rb]]:
		var rs := CollisionShape3D.new()
		var rbx := BoxShape3D.new()
		var dvv: Vector3 = seg[1] - seg[0]
		rbx.size = Vector3(3.6, 0.3, dvv.length() + 0.3)
		rs.shape = rbx
		rs.transform = Transform3D(Basis.looking_at(dvv.normalized(), Vector3.UP), (seg[0] + seg[1]) * 0.5 + Vector3(0, -0.1, 0))
		rd.add_child(rs)
	gate_anim["ramp"] = func(k: float): _unroll(k)
	# --- the cork plug
	n = _gate_node("cork", _at(-61, 0))
	var kb := GM.begin()
	CM.cyl(kb, 2.5, 2.2, 3.0, Color("c99a62"), Vector3(0, 1.5, 0), Vector3.ZERO, 18)
	for i in 7:
		CM.ball(kb, 0.22, Color("8a6038"), Vector3(cos(i * 2.1) * 2.2, 0.5 + (i % 4) * 0.65, sin(i * 2.1) * 2.2), Vector3(1, 0.7, 1))
	CM.cyl(kb, 2.0, 2.0, 0.1, Color("e0b880"), Vector3(0, 3.03, 0), Vector3.ZERO, 18)
	_bake_into(n, kb)
	_gate_wall("cork")
	gate_anim["cork"] = func(k: float): _crumble("cork", k)
	# --- the kitchen scale and the portcullis (a fork and a spatula) it lifts
	n = _gate_node("scale", _at(20, 24))
	var fb := GM.begin()
	for i in 6:
		CM.box(fb, Vector3(0.34, 3.2, 0.5), Color("d8dce6"), Vector3(0, 1.6, -4.0 + i * 1.6))
		CM.ball(fb, 0.3, Color("d8dce6"), Vector3(0, 3.2, -4.0 + i * 1.6), Vector3(0.6, 1, 0.8))
	CM.box(fb, Vector3(0.5, 0.4, 9.2), Color("b8bcc8"), Vector3(0, 2.2, 0))
	_bake_into(n, fb)
	_gate_wall("scale")
	gate_anim["scale"] = func(k: float): _sink("scale", k, 3.6)
	var pan := Node3D.new()
	pan.name = "Pan"
	pan.position = _at(5, 24)
	add_child(pan)
	var pb := GM.begin()
	CM.cyl(pb, 3.7, 3.4, 0.16, Color("f6efe2"), Vector3(0, 0.1, 0), Vector3.ZERO, 26)
	CM.torus(pb, 3.45, 3.75, Color("e0453a"), Vector3(0, 0.18, 0))
	_bake_into(pan, pb)
	var dial := Toon.sign_label(self, "0/20", _at(9.8, 29.5, 3.4), 120, Color("fff3cf"))
	dial.name = "ScaleDial"
	dial.visibility_range_end = 46.0
	# --- the matchbox drawer shortcut
	n = _gate_node("drawer", _at(52, 9))
	n.rotation.y = atan2(15.0, -13.0)
	var mb := GM.begin()
	CM.box(mb, Vector3(6.4, 2.8, 1.8), Color("e8a24a"), Vector3(0, 1.4, 0))
	CM.box(mb, Vector3(5.6, 2.2, 0.2), Color("fff3cf"), Vector3(0, 1.4, -0.95))
	CM.ball(mb, 0.5, Color("e0453a"), Vector3(0, 1.5, 0.95))
	_bake_into(n, mb)
	_gate_wall("drawer")
	gate_anim["drawer"] = func(k: float): _sink("drawer", k, 3.2)
	# --- the taps, and the plughole door they float open
	n = _gate_node("taps", _at(32, 41.5))
	n.rotation.y = -0.14
	var tb := GM.begin()
	CM.cyl(tb, 3.9, 3.9, 0.5, Color("c8ccd8"), Vector3(0, 1.6, 0), Vector3(90, 0, 0), 24)
	for i in 6:
		var a := TAU * i / 6.0
		CM.cyl(tb, 0.5, 0.5, 0.56, Color("3a4050"), Vector3(cos(a) * 2.2, 1.6 + sin(a) * 1.4, 0), Vector3(90, 0, 0), 10)
	CM.box(tb, Vector3(8.6, 0.5, 0.7), Color("a8aeba"), Vector3(0, 0.2, 0))
	_bake_into(n, tb)
	_gate_wall("taps")
	gate_anim["taps"] = func(k: float): _sink("taps", k, 4.6)
	for q in [[30.0, 17.0, Color("ff6f4e")], [44.0, 30.0, Color("22b5a6")]]:
		var tn := Node3D.new()
		tn.name = "Tap"
		var fl: float = hgt[_cell(q[0], q[1])]
		tn.position = Vector3(q[0], fl, q[1])
		add_child(tn)
		var tb2 := GM.begin()
		CM.cyl(tb2, 0.3, 0.4, 2.2, Color("d8dce6"), Vector3(0, 1.1, 0))
		CM.ball(tb2, 0.42, Color("d8dce6"), Vector3(0, 2.2, 0))
		CM.cyl(tb2, 0.2, 0.24, 0.9, Color("d8dce6"), Vector3(0, 2.0, 0.5), Vector3(70, 0, 0))
		for i in 2:
			CM.box(tb2, Vector3(1.5, 0.22, 0.3), q[2], Vector3(0, 2.65, 0), Vector3(0, i * 90, 0))
		CM.ball(tb2, 0.24, Color("fff6ec"), Vector3(0, 2.8, 0))
		_bake_into(tn, tb2)
	# --- the boss's stump door
	n = _gate_node("boss", _at(11.5, 57.4))
	var ub := GM.begin()
	for i in 5:
		CM.cyl(ub, 0.75, 0.95, 2.6 + 0.4 * (i % 2), Color("8a6a48").lightened(0.06 * (i % 3)), Vector3(0, 1.4, -3.8 + i * 1.9), Vector3.ZERO, 10)
		CM.cyl(ub, 0.6, 0.6, 0.1, Color("e6cf9e"), Vector3(0, 2.76 + 0.2 * (i % 2), -3.8 + i * 1.9), Vector3.ZERO, 10)
	_bake_into(n, ub)
	_gate_wall("stump")
	gate_anim["boss"] = func(k: float): _sink("boss", k, 3.6)
	# --- the sugar-cube wall
	n = _gate_node("sugar", _at(-3, 42))
	for lay in 3:
		var qb := GM.begin()
		for i in 5:
			CM.box(qb, Vector3(1.6, 1.0, 1.6), Color("fffaf4") if (i + lay) % 2 == 0 else Color("f3e6ef"), Vector3(-3.4 + i * 1.7, 0.5 + lay * 1.03, 0), Vector3(0, (i * 13 + lay * 7) % 11 - 5, 0))
		_bake_into(n, qb)
	_gate_wall("sugar")
	gate_anim["sugar"] = func(k: float): _crumble("sugar", k)
	# --- the Great Jar
	n = _gate_node("jar", _at(-7, 60))
	var jb := GM.begin()
	CM.cyl(jb, 3.3, 3.5, 0.4, Color("d8f0f2"), Vector3(0, 0.2, 0), Vector3.ZERO, 22)
	for i in 10:
		var a := TAU * i / 10.0
		CM.cyl(jb, 0.1, 0.1, 3.6, Color("cfeef2"), Vector3(cos(a) * 3.3, 2.0, sin(a) * 3.3), Vector3.ZERO, 6)
	for yy in [1.4, 3.0]:
		CM.torus(jb, 3.2, 3.42, Color("e8fafa"), Vector3(0, yy, 0))
	_bake_into(n, jb)
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 3.8, 0)
	n.add_child(lid)
	var lb := GM.begin()
	CM.cyl(lb, 3.5, 3.7, 0.7, Color("e0453a"), Vector3(0, 0.35, 0), Vector3.ZERO, 22)
	for i in 4:
		CM.box(lb, Vector3(0.7, 0.04, 6.4), Color("fff6ec"), Vector3(-2.2 + i * 1.5, 0.72, 0))
	CM.ball(lb, 0.5, Color("ffd23f"), Vector3(0, 1.0, 0))
	_bake_into(lid, lb)
	gate_anim["jar"] = func(k: float): _jar_anim(k)
	# the three machines round it
	var mk := GM.begin()
	var p1 := _at(-15.5, 54.5)
	CM.cyl(mk, 1.2, 1.5, 1.6, Color("6a4038"), p1 + Vector3(0, 0.8, 0))
	CM.cyl(mk, 0.5, 0.6, 1.6, Color("8a5a4a"), p1 + Vector3(0, 2.2, 0))
	CM.torus(mk, 1.0, 1.35, Color("ff8a4a"), p1 + Vector3(0, 1.0, 0))
	var pf := Vector3(-8, hgt[_cell(-8, 69)], 69)
	CM.cyl(mk, 0.7, 0.9, 2.2, Color("4a8a98"), pf + Vector3(0, 1.1, 0))
	CM.box(mk, Vector3(3.2, 0.3, 0.4), Color("d8dce6"), pf + Vector3(0, 2.3, 0), Vector3(0, 20, 12))
	var p3 := _at(1, 54)
	CM.cyl(mk, 1.0, 1.3, 1.2, Color("5a4a8a"), p3 + Vector3(0, 0.6, 0))
	for i in 4:
		CM.torus(mk, 0.5, 0.75, Color("ffd23f"), p3 + Vector3(0, 1.4 + i * 0.3, 0))
	var mn := Node3D.new()
	mn.name = "Machines"
	add_child(mn)
	_bake_into(mn, mk)
	for id in GATE_IDS:
		_anim(id, 0.0)


# --- how gates move (k = 0 shut .. 1 open)

func _anim(id: String, k: float) -> void:
	if gate_anim.has(id):
		(gate_anim[id] as Callable).call(k)


## Layers pop out one after another.
func _crumble(id: String, k: float) -> void:
	var n: Node3D = gate_nodes[id]
	var c := n.get_child_count()
	for i in c:
		var ch: Node3D = n.get_child(c - 1 - i)
		ch.visible = k < (i + 1.0) / c
	if c == 1:
		n.position.y = _at(n.position.x, n.position.z).y - 3.2 * k
	n.rotation.z = sin(k * 60.0) * 0.015 if k > 0.0 and k < 1.0 else 0.0


func _planks(k: float) -> void:
	var n: Node3D = gate_nodes["bridge"]
	for i in n.get_child_count():
		(n.get_child(i) as Node3D).visible = k >= (i + 1.0) / n.get_child_count() - 0.001


func _unroll(k: float) -> void:
	var n: Node3D = gate_nodes["ramp"]
	for i in n.get_child_count():
		(n.get_child(i) as Node3D).visible = k > 0.35 and k >= 0.35 + 0.65 * float(i + 1) / n.get_child_count() - 0.001
	var r: Node3D = get_node("Roll")
	r.scale = Vector3.ONE * maxf(0.02, 1.0 - k)
	r.visible = k < 0.99


func _part(id: String, k: float) -> void:
	var n: Node3D = gate_nodes[id]
	(n.get_child(0) as Node3D).position.x = -4.2 * k
	(n.get_child(1) as Node3D).position.x = 4.2 * k
	n.visible = k < 0.995


func _sink(id: String, k: float, d: float) -> void:
	var n: Node3D = gate_nodes[id]
	n.position.y = _at(n.position.x, n.position.z).y - d * k
	n.visible = k < 0.995


func _lift(id: String, k: float, d: float) -> void:
	var n: Node3D = gate_nodes[id]
	n.position.y = _at(n.position.x, n.position.z).y + d * k
	n.visible = k < 0.995


func _jar_anim(k: float) -> void:
	var lid: Node3D = (gate_nodes["jar"] as Node3D).get_node("Lid")
	lid.position = Vector3(5.2 * smoothstep(0.5, 1.0, k), 3.8 + 2.0 * sin(clampf(k, 0.0, 1.0) * PI) - 3.7 * smoothstep(0.5, 1.0, k), 0)
	lid.rotation.z = -1.1 * smoothstep(0.5, 1.0, k)


# ------------------------------------------------------------------ tasks

func _task(id: String, at: Vector3, need: int, types: Array, pts: Array, effort := 4.0) -> Node3D:
	var t = Tasks.worker(self, id, at, need, types, pts, effort)
	tasks[id] = t
	t.on_progress = func(k: float): _anim(id, k)
	t.on_done = func(): open_gate(id)
	add_child(t)
	return t


func _b_tasks() -> void:
	var V := func(x: float, z: float) -> Vector3: return Vector3(x, 0, z)
	var rows := func(a: Vector3, b: Vector3, n: int, back: Vector3, deep: int) -> Array: return Tasks.rows(a, b, n, back, deep)
	_task("wall", _at(0, -46, 0.3), 4, [], rows.call(V.call(-2.2, -45.9), V.call(2.2, -45.9), 5, V.call(0, -1.1), 2), 5.0)
	_task("bridge", _at(-20.5, -22, 0.3), 5, [], rows.call(V.call(-21.4, -24.0), V.call(-21.0, -20.6), 5, V.call(1.1, 0.1), 2), 6.0)
	_task("valve", _at(-57.6, -48.6), 4, ["toasty"], Tasks.ring(V.call(-57.6, -48.6), 1.5, 8), 4.0)
	var brm := _task("bramble", _at(-44.5, -58, 0.3), 5, ["toasty"], rows.call(V.call(-44.6, -59.6), V.call(-44.6, -56.4), 4, V.call(-1.1, 0), 2), 6.0)
	brm.label.position.y = 2.6
	_task("canal", _at(33, -26.6), 5, ["soggy"], Tasks.ring(V.call(33, -26.6), 1.4, 8), 5.0)
	# the spark chain: Zippies stand in a line between the two sockets
	var sp: Array = []
	for i in 6:
		var u := (i + 0.8) / 6.6
		sp.append(Vector3(lerpf(-9.5, -2.6, u), 0, lerpf(-8.5, -4.4, u)))
	var spt := _task("spark", _at(-6, -6.5), 5, ["zippy"], sp, 5.0)
	spt.max_workers = 6
	_task("fence", _at(-23.6, 22.4), 5, ["zippy"], Tasks.ring(V.call(-23.6, 22.4), 1.6, 8), 4.0)
	_task("ramp", Vector3(-52.4, LEDGE_H, 30.8), 3, ["zippy"], Tasks.ring(V.call(-53.2, 31.2), 1.5, 8), 4.0)
	_task("cork", _at(-60.2, 4), 6, [], rows.call(V.call(-61.2, 3.4), V.call(-58.4, 3.2), 4, V.call(0, 1.1), 3), 6.0)
	_task("drawer", _at(48.8, 11.8), 6, [], rows.call(V.call(47.2, 10.6), V.call(50.0, 13.6), 4, V.call(-0.9, 0.85), 3), 6.0)
	_task("sugar", _at(-3.4, 45.5), 8, [], rows.call(V.call(-5.2, 45.0), V.call(-1.4, 45.0), 5, V.call(0, 1.1), 3), 6.0)
	# hold switches: the scale, the twin taps, the Great Jar's three machines
	var sc := _hold("scale", "scale", _at(5, 24), 20, [], _disc(5, 24, 3.0, 36))
	sc.label.position.y = 4.0
	_hold("tap_hot", "taps", _at(30, 17), 4, ["toasty"], Tasks.ring(V.call(30, 17), 1.5, 8))
	_hold("tap_cold", "taps", _at(44, 30), 4, ["soggy"], Tasks.ring(V.call(44, 30), 1.7, 8))
	_hold("stove", "jar", _at(-15.5, 54.5), 6, ["toasty"], Tasks.ring(V.call(-15.5, 54.5), 2.3, 12))
	_hold("pump", "jar", _at(-8, 69), 6, ["soggy"], Tasks.ring(V.call(-8, 69), 2.1, 12))
	_hold("coil", "jar", _at(1, 54), 6, ["zippy"], Tasks.ring(V.call(1, 54), 2.2, 12))
	# the key, the two Pod seeds
	var key = _cargo("key", 64, -48, 4, [], 0.9, "")
	_key_model(key)
	key.dest = func() -> Vector3: return to_global(_at(65, -8.6))
	key.on_deliver = func(): open_gate("cage")
	var s1 = _cargo("seed_soggy", -58, -56, 6, [], 1.1, "valve")
	_seed_model(s1, "soggy")
	s1.dest = func() -> Vector3: return to_global(_at(POD_AT["soggy"].x + 2.2, POD_AT["soggy"].z + 1.0))
	s1.on_deliver = func(): win_pod("soggy")
	var s2 = _cargo("seed_zippy", 64, -2, 8, [], 1.1, "cage")
	_seed_model(s2, "zippy")
	s2.dest = func() -> Vector3: return to_global(_at(POD_AT["zippy"].x - 2.2, POD_AT["zippy"].z + 1.0))
	s2.on_deliver = func(): win_pod("zippy")
	for tid in TREASURES:
		var tr: Array = TREASURES[tid]
		var t = _cargo("t_" + tid, tr[1], tr[2], tr[3], tr[4], tr[6], tr[7])
		treasures[tid] = t
		_treasure_model(t, tid)
		t.dest = func() -> Vector3: return _pod_spot(t.global_position, "")
		t.on_deliver = func(): _got_treasure(tid)
	for i in PELLETS.size():
		var pl: Array = PELLETS[i]
		_add_pellet("pellet%d" % i, pl[0], pl[1], pl[2], pl[3], true)


func _disc(x: float, z: float, r: float, n: int) -> Array:
	var out: Array = []
	for i in n:
		var a := i * 2.399963
		var q := sqrt((i + 0.5) / n) * r
		out.append(Vector3(x + cos(a) * q, 0, z + sin(a) * q))
	return out


func _hold(id: String, group: String, at: Vector3, need: int, types: Array, pts: Array) -> Node3D:
	var t = Tasks.worker(self, id, at, need, types, pts)
	t.hold = true
	t.set_meta("group", group)
	tasks[id] = t
	add_child(t)
	return t


func _cargo(id: String, x: float, z: float, need: int, types: Array, r: float, gate: String) -> Node3D:
	var t = Tasks.cargo(self, id, Vector3(x, 0, z), need, types, r)
	if gate != "":
		t.enabled = func() -> bool: return opened.get(gate, false)
	tasks[id] = t
	add_child(t)
	return t


func _add_pellet(id: String, x: float, z: float, need: int, type: String, regrow: bool) -> Node3D:
	var t = Tasks.cargo(self, id, Vector3(x, 0, z), need, [], 0.5 + need * 0.12)
	t.max_workers = need + 3
	var b := GM.begin()
	var r := 0.38 + need * 0.12
	CM.ball(b, r, Models.COLORS[type], Vector3(0, r, 0), Vector3(1, 0.8, 1))
	CM.ball(b, r * 0.72, Color("fff6ec"), Vector3(0, r * 1.35, 0), Vector3(1, 0.55, 1))
	for i in 5:
		var a := TAU * i / 5.0
		CM.ball(b, r * 0.3, Models.COLORS[type].lightened(0.25), Vector3(cos(a) * r * 0.95, r * 0.45, sin(a) * r * 0.95))
	add_child(t)
	_bake_into(t, b)
	t.dest = func() -> Vector3: return _pod_spot(t.global_position, type)
	t.on_deliver = func(): _got_pellet(t, type, need)
	pellets.append([t, 0.0, regrow])
	return t


## Where to bring things: the Pod of `type` if it is open, else the nearest one.
func _pod_spot(from: Vector3, type: String) -> Vector3:
	var best := type if type != "" and unlocked[type] else ""
	if best == "":
		var bd := 1e9
		for k in POD_AT:
			if unlocked[k]:
				var d := from.distance_to(to_global(POD_AT[k]))
				if d < bd:
					bd = d
					best = k
	var p: Vector3 = POD_AT[best]
	# a step in front of the Pod, on its open side
	var off: Vector3 = {"toasty": Vector3(-2.2, 0, 1.0), "soggy": Vector3(2.2, 0, 1.0), "zippy": Vector3(-2.2, 0, 1.0)}[best]
	return to_global(_at(p.x + off.x, p.z + off.z))


func _b_pods() -> void:
	for t in POD_AT:
		pods[t] = Models.pod(self, t, _at(POD_AT[t].x, POD_AT[t].z))


func _b_foes() -> void:
	for f in FOES:
		var lane := Vector3.INF
		if f.size() > 4:
			lane = Vector3(f[4], 0, f[5])
		var foe = Foes.make(self, f[1], f[0], Vector3(f[2], 0, f[3]), lane)
		add_child(foe)
		foes.append(foe)
	for hid in HAZARDS:
		var hz := Hazard.new()
		hz.isle = self
		hz.hid = hid
		hz.name = "Hazard_" + hid
		add_child(hz)
		_flame(hid)
	var dw := Hazard.new()
	dw.isle = self
	dw.name = "Hazard_water"
	add_child(dw)


func _b_folk() -> void:
	# folk: a host on the beach and a treasure-tallier on the Green
	var a = world._npc(self, "Professor Crumbwell", {"species": "mouse", "shirt": Color("7fb8d8"), "pants": Color("6a4a3a"), "hat": "straw", "glasses": true}, _at(-5.5, -72.5), _talk_prof)
	a.rotation.y = 2.6
	folk.append(a)
	var d = world._npc(self, "Dot", {"species": "rabbit", "shirt": Color("ff8fb1"), "pants": Color("fff6ec"), "scale": 0.85}, _at(-3.5, -31.5), _talk_dot)
	folk.append(d)


class Hazard extends Node3D:
	var isle
	var hid := ""

	func _ready() -> void:
		add_to_group("pik_hazard")

	## "" | "fire" | "shock" | "water" at a world point.
	func hits(p: Vector3) -> String:
		return isle.hazard_at(p, hid)


## The core's cells are ours (centred on whole metres), so this agrees with nav; and
## a toe over the edge is forgiven (carriers brush past pools), only well inside
## counts.
func hazard_at(p: Vector3, hid: String) -> String:
	var lp := p - global_position
	for o in [Vector2.ZERO, Vector2(0.7, 0), Vector2(-0.7, 0), Vector2(0, 0.7), Vector2(0, -0.7)]:
		var k := _cell(lp.x + o.x, lp.z + o.y)
		if k < 0:
			return ""
		if hid == "":
			if kind[k] != 2 or pool_off[kid[k]] or lp.y >= float(pool_y[kid[k]]) + 0.25:
				return ""
		elif kind[k] != 4 or haz_ids[kid[k]] != hid or haz_off[kid[k]]:
			return ""
	if hid == "":
		return "water"
	return str(HAZARDS[hid][0]) if lp.y < ground_y(lp.x, lp.z) + 1.2 else ""


# ================================================================ progress

## A gate is done: open it for good (fresh = just now, with a fanfare).
func open_gate(id: String, fresh: bool = true) -> void:
	if opened.get(id, false):
		return
	opened[id] = true
	if tasks.has(id) and not tasks[id].done:
		tasks[id].done = true
		tasks[id]._label()
	var i := gate_ids.find("stump" if id == "boss" else id)
	if i >= 0:
		gate_open[i] = true
	if id == "canal":
		pool_off[pool_ids.find("canal")] = true
	for h in haz_ids.size():
		if str(HAZARDS[haz_ids[h]][7]) == id:
			haz_off[h] = true
	for hid in HAZARDS:
		if str(HAZARDS[hid][7]) == id:
			_set_wall(hid, false)
			_flame_show(hid, false)
	_set_wall("stump" if id == "boss" else id, false)
	_set_wall("Deck_" + id, true)
	if id == "cage" and tasks.has("key"):
		tasks["key"].done = true
		tasks["key"].visible = false
	for hk in tasks:
		var ht = tasks[hk]
		if ht.hold and str(ht.get_meta("group")) == id:
			ht.done = true
			ht._label()
	if fresh:
		Game.set_flag("pik_g_" + id)
		_fanfare(id)
		_nav_dirty()
		if id == "canal":
			_drain()
	else:
		_anim(id, 1.0)
		if id == "canal":
			_water["canal"].visible = false


func _set_wall(id: String, on: bool) -> void:
	var b: StaticBody3D = bodies.get(id)
	if b == null and has_node(id):
		b = get_node(id) as StaticBody3D
	if b == null:
		return
	for c in b.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", not on)


func _drain() -> void:
	var w: MeshInstance3D = _water["canal"]
	var tw := create_tween()
	tw.tween_property(w, "position:y", -1.2, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		w.visible = false
		w.position.y = 0.0)


const LINES := {
	"wall": "The crumb wall crumbles! Button Green lies ahead.",
	"bridge": "The stick bridge is up!",
	"valve": "The fire jets splutter out, and the glass lifts off that seed!",
	"bramble": "The bramble burns away: a shortcut back to the cove!",
	"canal": "Gurgle! The canal drains away.",
	"cage": "Click! The strainer lifts off the seed.",
	"spark": "Zzzip! The big door unfastens.",
	"fence": "Ding-dong! The fence fizzles out.",
	"ramp": "The ribbon rolls down to the copse!",
	"cork": "Pop! The cork is out: a shortcut to the Ember Patch!",
	"scale": "Twenty on the scale! The forks go down.",
	"drawer": "The matchbox slides away: a shortcut to the Tides!",
	"taps": "Hot and cold together! The plughole door floats open.",
	"boss": "Old Lintwick rolls over and the stumps sink away.",
	"jar": "The lid is off! There's the Golden Teapot!",
	"sugar": "The sugar wall tumbles: a shortcut back to the hub!",
}


func _fanfare(id: String) -> void:
	var n: Node3D = gate_nodes.get(id)
	if n:
		Fx.dust(n.global_position + Vector3(0, 1, 0), 8, Color("fff6e0"), 0.7)
		Fx.light_burst(n.global_position + Vector3(0, 1.2, 0))
	Sfx.play("chest" if id in ["cage", "jar", "spark", "taps"] else "break")
	if LINES.has(id) and Game.hud:
		Game.hud.toast(LINES[id], 3.5)
	if id in ["boss", "spark", "scale", "jar", "taps"] and n:   # these weren't animated by work: do it now
		var tw := create_tween()
		tw.tween_method(func(k: float): _anim(id, k), 0.0, 1.0, 1.3)
	else:
		_anim(id, 1.0)


## A Pod's seed reached its stand.
func win_pod(type: String, fresh: bool = true) -> void:
	if unlocked[type]:
		return
	unlocked[type] = true
	if fresh:
		Game.set_flag("pik_pod_" + type)
		_reach_todo = ["", "toasty", "soggy", "zippy"]
		Sfx.play("item_get")
		Fx.light_burst((pods[type] as Node3D).global_position + Vector3(0, 2, 0))
		if Game.hud:
			Game.hud.banner("%s Pod" % Models.NAMES[type], {"soggy": "Soggies swim.", "zippy": "Zippies carry sparks, and fly the highest."}.get(type, ""))
	if mode:
		mode.pod_unlocked(type)
		if fresh:
			mode.squad.sprout(type, POD_N, to_global(_at(POD_AT[type].x, POD_AT[type].z + 4.5)))


func _got_treasure(tid: String) -> void:
	var tr: Array = TREASURES[tid]
	var t = treasures[tid]
	t.visible = false
	if Game.flag("pik_t_" + tid):
		return
	Game.set_flag("pik_t_" + tid)
	treasure_found += 1
	Game.add_glass(int(tr[5]))
	Sfx.play("item_get")
	Fx.light_burst(t.global_position + Vector3(0, 1.5, 0))
	if Game.hud:
		Game.hud.toast("%s! %s. Treasure %d of %d." % [tr[0], Game.cur(int(tr[5])), treasure_found, TREASURES.size()], 4.0)
	if tid == "teapot" and not Game.flag("pik_done"):
		Game.set_flag("pik_done")
		Game.add_glass(DONE_RUBIES)
		if Game.hud:
			Game.hud.banner("The Golden Teapot!", "The Pikpiks put the kettle on.")
	if treasure_found >= TREASURES.size() and not Game.flag("pik_all"):
		Game.set_flag("pik_all")
		Game.add_glass(ALL_RUBIES)
		if Game.hud:
			Game.hud.toast("Every treasure on the island! The Professor is beside herself. %s." % Game.cur(ALL_RUBIES), 5.0)
	Game.request_save()


func _got_pellet(t: Node3D, type: String, n: int) -> void:
	t.visible = false
	var tp := type if unlocked[type] else "toasty"
	mode.squad.sprout(tp, n, to_global(_at(POD_AT[tp].x, POD_AT[tp].z + 4.0)))
	Sfx.play("pop")
	for e in pellets:
		if e[0] == t:
			e[1] = PELLET_BACK


func foe_beaten(f: Node3D) -> void:
	var lp := f.position
	if not walkable(lp.x, lp.z, "toasty"):
		return   # it sank in a pool
	var t := _add_pellet("drop%d" % Time.get_ticks_usec(), lp.x, lp.z, 3, {"cinder": "toasty", "blorp": "soggy", "zapmoth": "zippy"}.get(f.kind, "toasty"), false)
	t.reset(true)


func boss_beaten() -> void:
	open_gate("boss")
	treasures["knight"]._label()


func _boss() -> Node3D:
	for f in foes:
		if f.kind == "boss":
			return f
	return null


## Everything as Game.flags says (build, load, tests).
func apply_flags() -> void:
	for id in GATE_IDS:
		var on := Game.flag("pik_g_" + id)
		opened[id] = false
		if tasks.has(id):
			tasks[id].reset(not on)
		_anim(id, 0.0)
		var gid: String = "stump" if id == "boss" else id
		var gi := gate_ids.find(gid)
		if gi >= 0:
			gate_open[gi] = false
		_set_wall(gid, true)
		_set_wall("Deck_" + id, false)
	for i in pool_off.size():
		pool_off[i] = false
	for i in haz_off.size():
		haz_off[i] = false
		_set_wall(haz_ids[i], true)
		_flame_show(haz_ids[i], true)
	_water["canal"].visible = true
	for hk in tasks:
		if tasks[hk].hold:
			tasks[hk].reset(true)
	for g in group_k:
		group_k[g] = 0.0
	tasks["key"].reset(true)
	for t in ["soggy", "zippy"]:
		unlocked[t] = Game.flag("pik_pod_" + t)
		tasks["seed_" + t].reset(not unlocked[t])
		if unlocked[t] and mode:
			mode.pod_unlocked(t)
	treasure_found = 0
	for tid in TREASURES:
		var got := Game.flag("pik_t_" + tid)
		treasures[tid].reset(not got)
		if got:
			treasure_found += 1
	for id in GATE_IDS:
		if Game.flag("pik_g_" + id):
			open_gate(id, false)
	for e in pellets.duplicate():
		if e[2]:
			e[0].reset(true)
			e[1] = 0.0
		else:
			pellets.erase(e)
			e[0].queue_free()
	for f in foes:
		f.revive()
		if f.kind == "boss" and Game.flag("pik_g_boss"):
			f.retire()
	for tk in tasks:
		tasks[tk]._label()
	_nav_dirty()


func _on_entered() -> void:
	if not Game.flag("pik_start"):
		Game.set_flag("pik_start")
		mode.squad.sprout("toasty", POD_N, to_global(_at(POD_AT["toasty"].x - 4.0, POD_AT["toasty"].z - 1.0)))
	for f in foes:
		if f.kind != "boss" and f.down:
			f.revive()
	# anything left lying where nobody could pick it up again goes back home
	for id in tasks:
		var t = tasks[id]
		if t.task_kind == "carry" and not t.done:
			var lp := to_local(t.global_position)
			if not walkable(lp.x, lp.z, str(t.types[0]) if not t.types.is_empty() else "toasty"):
				t.position = t.home


## Wren left (dock, boat, Reset island), maybe in the middle of something: foes
## calm down and the hold switches spring back. Loads stay where they were put.
func _on_left() -> void:
	for f in foes:
		if not f.down:
			f.revive()
	for g in group_k:
		group_k[g] = 0.0
	if not opened["taps"]:
		_anim("taps", 0.0)
	for id in tasks:
		tasks[id].workers_now = 0


# ================================================================ tick

func _process(delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	var pp: Vector3 = p.global_position
	var lp := pp - global_position
	if Vector2(lp.x, lp.z).length() > ANIM_DIST:
		return
	clock += delta
	_t += delta
	water_mat().set_shader_parameter("dim", _daylight())
	if not _reach_todo.is_empty():
		_reach_step()   # one flood a frame after a gate opens
	_animate()
	if mode == null or not mode.active:
		_lost_t = 0.0
		return
	_groups(delta)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.4
		_guard(p, lp)
		for e in pellets.duplicate():
			if e[0].done and not e[2]:
				pellets.erase(e)
				e[0].queue_free()
			elif e[0].done:
				e[1] -= 0.4
				if e[1] <= 0.0:
					e[0].reset(true)


## 1 by day .. 0.34 at night, for the unshaded pool water.
func _daylight() -> float:
	var h: float = Game.main.time_of_day if is_instance_valid(Game.main) else 12.0
	return lerpf(0.34, 1.0, smoothstep(5.0, 7.5, h) * (1.0 - smoothstep(17.4, 19.9, h)))


## Hold switches: everything in a group must be worked at the same time.
func _groups(delta: float) -> void:
	if not opened["scale"] and near_captain(to_global(_at(5, 24)), 45.0):
		var pan: Vector3 = to_global(_at(5, 24))
		scale_count = mode.squad.units_near(pan, 3.8).size()
		var dial: Label3D = get_node("ScaleDial")
		dial.text = "%d/20" % scale_count
		(get_node("Pan") as Node3D).position.y = _at(5, 24).y - 0.12 * clampf(scale_count / 20.0, 0.0, 1.0)
		_group_step("scale", scale_count >= 20, 1.2, delta)
	if not opened["taps"]:
		_group_step("taps", tasks["tap_hot"].held() and tasks["tap_cold"].held(), 3.0, delta)
	if not opened["jar"]:
		_group_step("jar", tasks["stove"].held() and tasks["pump"].held() and tasks["coil"].held(), 4.0, delta)


func _group_step(id: String, on: bool, secs: float, delta: float) -> void:
	group_k[id] = clampf(float(group_k[id]) + (delta / secs if on else -delta / secs * 0.5), 0.0, 1.0)
	if group_k[id] >= 1.0:
		open_gate(id)
	elif id == "taps":
		_anim("taps", float(group_k[id]) * 0.4)


## Wren got somewhere she can't have walked to (glided over a bank, say): back
## to the last place she could.
func _guard(p, lp: Vector3) -> void:
	if not guard or p.in_boat or not Game.can_act() or lp.z < DOCK_Z + 1.0 or not p.is_on_floor():
		_lost_t = 0.0
		return
	var r: PackedByteArray = reach.get("", PackedByteArray())
	if r.is_empty():
		return
	if _near_reached(r, lp, 2) >= 0:
		_lost_t = 0.0
		_last_ok = p.global_position
		return
	_lost_t += 0.4
	if _lost_t > 1.1:
		_lost_t = 0.0
		p.last_safe = _last_ok if _last_ok.is_finite() else to_global(_at(0, -74, 0.2))
		p.whoops()


func _flame(hid: String) -> void:
	var h: Array = HAZARDS[hid]
	var fire: bool = h[0] == "fire"
	var m: Mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	if fire:
		m = Toon.cyl_mesh(0.0, 0.5, 2.1, 7)
	else:
		m = Toon.box_mesh(Vector3(0.14, 1.9, 0.14))
	var a := Vector2(h[2], h[3])
	var b := Vector2(h[4], h[5])
	var seeds: Array = []
	var ring: bool = a == b
	var n := 14 if ring else maxi(8, int(a.distance_to(b) * 1.6))
	for i in n:
		var q: Vector2
		if ring:
			var an := TAU * i / n
			q = a + Vector2(cos(an), sin(an)) * (float(h[6]) - 0.35)
		else:
			q = a.lerp(b, (i + 0.5) / n) + Vector2(0.0, 0.5 if i % 2 == 0 else -0.5).rotated((b - a).angle())
		if sd[_cell(q.x, q.y)] < 0.2:
			seeds.append([Vector3(q.x, hgt[_cell(q.x, q.y)], q.y), i * 1.7])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = m
	mm.instance_count = seeds.size()
	for i in seeds.size():
		mm.set_instance_color(i, [Color("ff7a2e"), Color("ffd23f"), Color("ff9f3a")][i % 3] if fire else [Color("d8b8ff"), Color("fff6a0")][i % 2])
		mm.set_instance_transform(i, Transform3D(Basis(), seeds[i][0]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Flames_" + hid
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 120.0
	add_child(mi)
	# posts / grates they come out of, so the line still reads when it is off
	var pb := GM.begin()
	for s in seeds:
		if fire:
			CM.cyl(pb, 0.34, 0.42, 0.22, Color("5a4038"), (s[0] as Vector3) + Vector3(0, 0.08, 0), Vector3.ZERO, 8)
	if not fire and not ring:
		for q in [a.lerp(b, 0.08), a.lerp(b, 0.5), a.lerp(b, 0.92)]:
			var gy: float = hgt[_cell(q.x, q.y)]
			CM.cyl(pb, 0.2, 0.28, 2.4, Color("5a4a8a"), Vector3(q.x, gy + 1.2, q.y), Vector3.ZERO, 8)
			CM.ball(pb, 0.34, Color("ffd23f"), Vector3(q.x, gy + 2.5, q.y))
	if (pb["v"] as PackedVector3Array).size() > 0:
		GM.place(self, GM.commit(pb), Vector3.ZERO)
	_flames[hid] = [mm, seeds, mi, Vector3(a.lerp(b, 0.5).x, 0, a.lerp(b, 0.5).y), fire]


func _flame_show(hid: String, on: bool) -> void:
	if _flames.has(hid):
		(_flames[hid][2] as Node3D).visible = on


func _animate() -> void:
	for hid in _flames:
		var f: Array = _flames[hid]
		if not (f[2] as Node3D).visible or not near_captain(to_global(f[3]), 50.0):
			continue
		var mm: MultiMesh = f[0]
		for i in mm.instance_count:
			var s: Array = f[1][i]
			var ph: float = s[1]
			var base: Vector3 = s[0]
			if f[4]:
				var k := 0.75 + 0.3 * sin(_t * 9.0 + ph * 3.0) + 0.15 * sin(_t * 17.0 + ph)
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, ph).scaled(Vector3(1.0, k, 1.0)), base + Vector3(sin(_t * 6.0 + ph) * 0.06, 1.05 * k, 0)))
			else:
				var on := fmod(_t * 5.0 + ph * 2.3, 1.0) < 0.7
				var bs := Basis(Vector3(0, 0, 1), sin(_t * 23.0 + ph * 5.0) * 0.9) * Basis(Vector3(1, 0, 0), cos(_t * 19.0 + ph * 3.0) * 0.9)
				mm.set_instance_transform(i, Transform3D(bs if on else Basis().scaled(Vector3.ONE * 0.01), base + Vector3(0, 0.9, 0)))
	# treasures twinkle and bob a little until somebody carries them
	for tid in treasures:
		var t: Node3D = treasures[tid]
		if t.visible and t.get_child_count() > 1 and near_captain(t.global_position, 40.0):
			var m: Node3D = t.get_node_or_null("Look")
			if m:
				m.position.y = 0.08 + 0.08 * sin(_t * 2.2 + t.home.x)
				m.rotation.z = 0.03 * sin(_t * 1.7 + t.home.z)
	for k in ["soggy", "zippy"]:
		var s: Node3D = tasks.get("seed_" + k)
		if s and s.visible and near_captain(s.global_position, 40.0):
			(s.get_node("Look") as Node3D).rotation.y = _t * 0.8


# ================================================================ folk

func next_hint() -> String:
	for h in [["wall", "That stale biscuit in the path? Four Pikpiks could chew through it."], ["bridge", "West of here is a gully and a pile of lolly sticks. Five of them could bridge it."],
		["valve", "The Ember Patch spits fire, but Toasties love that. There's a red valve at the back."]]:
		if not opened[h[0]]:
			return h[1]
	if not unlocked["soggy"]:
		return "There's a teal seed in the ember nook. Six to carry it, and I'll save it a spot by the sundial."
	for h in [["canal", "East, over the canal. Soggies swim, so let them pull the plug."], ["cage", "A key lies at the far end of the Tides, and a Walnutter rolls up and down the lane. Go while he's puffing."]]:
		if not opened[h[0]]:
			return h[1]
	if not unlocked["zippy"]:
		return "The violet seed is free! Eight to carry it home."
	for h in [["spark", "That zip door south wants a spark. Line five Zippies up between the sockets."], ["fence", "West of the hub, a shock fence. Zippies hardly notice."],
		["scale", "The kitchen scale in the hub wants twenty. Just stand them all on it."], ["taps", "Hot tap, cold tap, both at once. Two troops, two jobs."],
		["boss", "Old Lintwick naps in the den. Pile on when he flops, and back off when he wobbles."], ["jar", "The Great Jar! Toasties on the stove, Soggies on the pump, Zippies on the coil. All together now."]]:
		if not opened[h[0]]:
			return h[1]
	if not Game.flag("pik_done"):
		return "Twenty to lift that teapot. Can you feel it? I can feel it."
	if treasure_found < TREASURES.size():
		return "%d treasures still out there. Have you looked behind the fire? And up on the ledge?" % (TREASURES.size() - treasure_found)
	return "Every last treasure. I've run out of shelf. And of words. Goodbye, words."


func _talk_prof() -> void:
	if treasure_found >= TREASURES.size():
		Game.say([["Professor Crumbwell", "All twelve! I shall write a paper. It will be called 'Look At All This Stuff'."]])
		return
	Game.say([
		["Professor Crumbwell", "Ah, a tall one! The Pikpiks will follow anybody tall. I've tried standing on a box."],
		["Professor Crumbwell", "{attack} throws one, {jump} whistles them back, {roll} sends them off in troops. The bigger the number on a thing, the more of them it takes."],
		["Professor Crumbwell", "And don't you fret if one goes pop. It drifts home as a seed and grows right back, quite cross."],
	])


func _talk_dot() -> void:
	Game.say([["Dot", "I count the treasures! That's %d of %d. I can count to %d." % [treasure_found, TREASURES.size(), TREASURES.size() + 1]], ["Dot", next_hint()]])


# ================================================================ music

## A cosy little march for small feet (original): pizzicato and clarinet-ish
## flute over a walking bass, with a warmer middle.
static func song() -> Dictionary:
	var A := "G4:0.5 A4:0.5 B4:1 D5:0.5 B4:0.5 A4:1 | G4:0.5 B4:0.5 D5:1 E5:1 D5:1 | C5:0.5 D5:0.5 E5:1 D5:0.5 C5:0.5 A4:1 | B4:1.5 A4:0.5 G4:1 -:1 | G4:0.5 A4:0.5 B4:1 D5:0.5 B4:0.5 A4:1 | G4:0.5 B4:0.5 E5:1 F#5:1 G5:1 | E5:0.5 D5:0.5 C5:1 A4:0.5 B4:0.5 C5:1 | B4:0.5 A4:0.5 F#4:1 G4:2"
	var B := "E5:1.5 D5:0.5 C5:1 E5:1 | D5:1.5 C5:0.5 B4:2 | A4:1 B4:1 C5:1 A4:1 | B4:3 -:1 | E5:1.5 F#5:0.5 G5:1 E5:1 | D5:1 B4:1 G4:2 | A4:0.5 B4:0.5 C5:1 B4:1 A4:1 | D5:1 -:1 D5:0.5 C5:0.5 B4:0.5 A4:0.5"
	return {
		"bpm": 104, "bpb": 4, "echo": 0.22, "gain": 0.85,
		"chords": "G Em C D | G Em Am:2 D:2 G | C G Am G | C G Am D",
		"parts": [
			{"inst": "pizz", "vol": 0.42, "pan": 0.2, "notes": A + " -:32", "oct": 0},
			{"inst": "flute", "vol": 0.34, "pan": -0.2, "attack": 0.04, "notes": "-:16 " + "G4:0.5 A4:0.5 B4:1 D5:0.5 B4:0.5 A4:1 | G4:0.5 B4:0.5 E5:1 F#5:1 G5:1 | E5:0.5 D5:0.5 C5:1 A4:0.5 B4:0.5 C5:1 | B4:0.5 A4:0.5 F#4:1 G4:2 | " + B},
			{"inst": "glock", "vol": 0.12, "pan": 0.45, "notes": "-:32 " + B, "oct": 1},
			{"inst": "xylo", "vol": 0.16, "pan": -0.45, "seq": "-:0.5 1:0.5 -:0.5 2:0.5", "low": 55},
			{"inst": "bass", "vol": 0.42, "seq": "0:1 -:1 2:1 -:1", "low": 31},
			{"inst": "pad", "vol": 0.08, "seq": "c*", "low": 55, "bars": [[8, 16]]},
			{"kit": "k.t.k.tt", "step": 0.5, "vol": 0.16},
			{"kit": "w.......", "step": 0.5, "vol": 0.1, "bars": [[3, 4], [7, 8], [11, 12], [15, 16]]},
		],
	}


# ================================================================ looks of things

func _look(t: Node3D, b: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = "Look"
	t.add_child(n)
	_bake_into(n, b)
	return n


func _key_model(t: Node3D) -> void:
	var b := GM.begin()
	var c := Color("ffd23f")
	CM.torus(b, 0.35, 0.62, c, Vector3(0, 0.55, -0.9), Vector3(0, 0, 0))
	CM.cyl(b, 0.14, 0.14, 1.9, c, Vector3(0, 0.55, 0.3), Vector3(90, 0, 0), 8)
	CM.box(b, Vector3(0.6, 0.16, 0.2), c, Vector3(0.3, 0.55, 1.1))
	CM.box(b, Vector3(0.45, 0.16, 0.2), c, Vector3(0.22, 0.55, 0.7))
	_look(t, b)


func _seed_model(t: Node3D, type: String) -> void:
	var c: Color = Models.COLORS[type]
	var b := GM.begin()
	CM.ball(b, 0.95, c, Vector3(0, 1.0, 0), Vector3(1, 1.1, 1))
	for i in 6:
		var a := TAU * i / 6.0
		CM.ball(b, 0.42, c.lightened(0.3), Vector3(cos(a) * 0.75, 0.55, sin(a) * 0.75), Vector3(0.7, 1.2, 0.7))
	CM.ball(b, 0.3, Color("fff6ec"), Vector3(0, 2.1, 0))
	for i in 3:
		var a := TAU * i / 3.0
		CM.ball(b, 0.36, Color("8fd14f"), Vector3(cos(a) * 0.4, 2.1, sin(a) * 0.4), Vector3(1.2, 0.3, 0.7), Vector3(0, -rad_to_deg(a), 20))
	_look(t, b)
	if type == "soggy":   # the glass cloche over it, until the valve is turned
		var gb := GM.begin()
		for i in 12:
			var a := TAU * i / 12.0
			CM.cyl(gb, 0.05, 0.05, 2.6, Color("dff6fa"), Vector3(cos(a) * 1.5, 1.3, sin(a) * 1.5), Vector3.ZERO, 5)
		for y in [0.2, 1.4, 2.6]:
			CM.torus(gb, 1.42, 1.58, Color("e8fafa"), Vector3(0, y, 0))
		CM.ball(gb, 0.35, Color("ffd23f"), Vector3(0, 2.9, 0))
		var n := Node3D.new()
		n.name = "Cloche"
		n.position = t.home
		add_child(n)
		_bake_into(n, gb)
		gate_nodes["cloche"] = n
		var turn: Callable = gate_anim["valve"]
		gate_anim["valve"] = func(k: float):
			turn.call(k)
			n.position.y = t.home.y + 4.0 * smoothstep(0.9, 1.0, k)
			n.visible = k < 1.0


func _treasure_model(t: Node3D, tid: String) -> void:
	var b := GM.begin()
	match tid:
		"button":
			CM.cyl(b, 1.0, 1.0, 0.35, Color("4fa8e0"), Vector3(0, 0.35, 0), Vector3.ZERO, 20)
			CM.torus(b, 0.82, 1.06, Color("7fc8f5"), Vector3(0, 0.5, 0))
			for i in 4:
				CM.cyl(b, 0.14, 0.14, 0.4, Color("2a4a70"), Vector3(0.3 if i % 2 else -0.3, 0.36, 0.3 if i < 2 else -0.3), Vector3.ZERO, 8)
		"spoon":
			CM.ball(b, 0.8, Color("d8dce6"), Vector3(0, 0.4, -0.8), Vector3(0.8, 0.25, 1.1))
			CM.cyl(b, 0.12, 0.16, 1.8, Color("d8dce6"), Vector3(0, 0.55, 0.7), Vector3(70, 0, 0), 8)
			CM.ball(b, 0.26, Color("eef0f6"), Vector3(0, 0.95, 1.5), Vector3(0.9, 0.4, 1))
		"slipper":
			CM.ball(b, 0.9, Color("e0607a"), Vector3(0, 0.6, 0.6), Vector3(0.9, 0.65, 1.2))
			CM.ball(b, 0.85, Color("c24a64"), Vector3(0, 0.25, -0.5), Vector3(0.9, 0.3, 1.5))
			CM.ball(b, 0.4, Color("fff6ec"), Vector3(0, 1.15, 0.9))
			CM.torus(b, 0.55, 0.85, Color("fff6ec"), Vector3(0, 0.6, -0.1), Vector3(30, 0, 0))
		"clock":
			CM.cyl(b, 0.95, 0.95, 0.6, Color("e0453a"), Vector3(0, 1.1, 0), Vector3(90, 0, 0), 18)
			CM.cyl(b, 0.78, 0.78, 0.66, Color("fff6ec"), Vector3(0, 1.1, 0), Vector3(90, 0, 0), 18)
			CM.box(b, Vector3(0.1, 0.55, 0.72), Color("2a2030"), Vector3(0, 1.3, 0))
			CM.box(b, Vector3(0.42, 0.1, 0.72), Color("2a2030"), Vector3(0.18, 1.1, 0))
			for sx in [-1.0, 1.0]:
				CM.ball(b, 0.36, Color("ffd23f"), Vector3(sx * 0.6, 2.0, 0), Vector3(1, 0.8, 1))
				CM.cyl(b, 0.1, 0.14, 0.5, Color("8a8fa0"), Vector3(sx * 0.55, 0.22, 0), Vector3(0, 0, sx * 18), 8)
		"rack":
			CM.box(b, Vector3(1.3, 0.14, 2.4), Color("c8ccd8"), Vector3(0, 0.3, 0))
			for i in 4:
				CM.torus(b, 0.5, 0.62, Color("d8dce6"), Vector3(0, 0.8, -0.9 + i * 0.6), Vector3(90, 0, 0))
			for i in 2:
				CM.box(b, Vector3(1.1, 1.1, 0.22), Color("d9a760"), Vector3(0, 0.95, -0.6 + i * 1.2))
				CM.box(b, Vector3(0.9, 0.9, 0.26), Color("f3d79a"), Vector3(0, 0.95, -0.6 + i * 1.2))
		"duck":
			CM.ball(b, 0.85, Color("ffd23f"), Vector3(0, 0.6, 0), Vector3(1, 0.75, 1.2))
			CM.ball(b, 0.5, Color("ffd23f"), Vector3(0, 1.35, 0.5))
			CM.ball(b, 0.26, Color("ff8a3a"), Vector3(0, 1.28, 1.02), Vector3(1.1, 0.5, 1))
			for sx in [-1.0, 1.0]:
				CM.ball(b, 0.1, Color("2a1d24"), Vector3(sx * 0.2, 1.5, 0.92))
				CM.ball(b, 0.4, Color("f2bd2e"), Vector3(sx * 0.75, 0.65, -0.1), Vector3(0.4, 0.6, 1.1))
		"soap":
			CM.box(b, Vector3(1.4, 0.6, 1.0), Color("ffb8d0"), Vector3(0, 0.4, 0), Vector3(0, 15, 0))
			CM.ball(b, 0.5, Color("ffd8e6"), Vector3(0, 0.72, 0), Vector3(1.1, 0.3, 0.8))
			for i in 4:
				CM.ball(b, 0.2 + 0.05 * i, Color("f2fbff"), Vector3(-0.6 + i * 0.4, 0.85, 0.35 * (1 if i % 2 else -1)))
		"thimble":
			CM.cyl(b, 0.5, 0.8, 1.4, Color("b8c4d8"), Vector3(0, 0.75, 0), Vector3.ZERO, 16)
			CM.ball(b, 0.5, Color("c8d2e4"), Vector3(0, 1.45, 0), Vector3(1, 0.6, 1))
			CM.torus(b, 0.74, 0.92, Color("ffd23f"), Vector3(0, 0.15, 0))
			for i in 10:
				CM.ball(b, 0.08, Color("8a96ac"), Vector3(cos(i * 1.26) * (0.6 + 0.05 * (i % 2)), 0.75 + 0.35 * (i % 2), sin(i * 1.26) * 0.62))
		"bulb":
			CM.ball(b, 0.8, Color("fff3a0"), Vector3(0, 1.3, 0))
			CM.cyl(b, 0.45, 0.36, 0.7, Color("b8bcc8"), Vector3(0, 0.45, 0))
			for i in 3:
				CM.torus(b, 0.34, 0.46, Color("8a8fa0"), Vector3(0, 0.25 + i * 0.2, 0))
		"remote":
			CM.box(b, Vector3(1.0, 0.4, 2.6), Color("3a3f52"), Vector3(0, 0.4, 0))
			for i in 9:
				CM.ball(b, 0.14, [Color("e0453a"), Color("8fd14f"), Color("ffd23f")][i % 3], Vector3(-0.3 + (i % 3) * 0.3, 0.62, -0.6 + (i / 3) * 0.45), Vector3(1, 0.5, 1))
			CM.cyl(b, 0.2, 0.2, 0.14, Color("ff6a5a"), Vector3(0, 0.62, -1.05), Vector3.ZERO, 10)
		"knight":
			CM.cyl(b, 0.8, 0.95, 0.4, Color("6a3f22"), Vector3(0, 0.2, 0))
			CM.cyl(b, 0.4, 0.7, 1.1, Color("8a5a32"), Vector3(0, 0.9, 0))
			CM.ball(b, 0.6, Color("a86f42"), Vector3(0, 1.7, 0.15), Vector3(0.7, 1, 1))
			CM.ball(b, 0.4, Color("a86f42"), Vector3(0, 1.75, 0.65), Vector3(0.7, 0.7, 1.2))
			for sx in [-1.0, 1.0]:
				CM.cyl(b, 0.0, 0.14, 0.4, Color("8a5a32"), Vector3(sx * 0.2, 2.35, 0), Vector3.ZERO, 6)
				CM.ball(b, 0.09, Color("2a1d24"), Vector3(sx * 0.3, 1.9, 0.45))
			for i in 4:
				CM.ball(b, 0.22, Color("6a3f22"), Vector3(0, 2.2 - i * 0.3, -0.35 - 0.05 * i))
		"teapot":
			var g := Color("ffd23f")
			CM.ball(b, 1.5, g, Vector3(0, 1.4, 0), Vector3(1.1, 0.95, 1.1))
			CM.cyl(b, 0.8, 1.0, 0.3, Color("e8a82a"), Vector3(0, 0.15, 0))
			CM.cyl(b, 0.5, 0.9, 0.35, Color("ffe58a"), Vector3(0, 2.75, 0))
			CM.ball(b, 0.35, Color("e0453a"), Vector3(0, 3.1, 0))
			CM.cyl(b, 0.2, 0.42, 1.6, g, Vector3(1.9, 1.9, 0), Vector3(0, 0, -45), 10)
			CM.torus(b, 0.55, 0.85, Color("e8a82a"), Vector3(-1.8, 1.5, 0), Vector3(90, 0, 0))
			for i in 8:
				var a := TAU * i / 8.0
				CM.ball(b, 0.16, Color("7fe0ff") if i % 2 else Color("ff8fb1"), Vector3(cos(a) * 1.62, 1.4, sin(a) * 1.62))
	_look(t, b)


# ================================================================ decor

func _solid_cyl(x: float, z: float, r: float, h: float) -> void:
	var b: StaticBody3D = get_node_or_null("PikProps")
	if b == null:
		b = _body("PikProps")
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	cs.position = _at(x, z, h * 0.5)
	b.add_child(cs)


## Giant junk stuck in the banks and dotted round the clearings (never on paths).
func _b_decor_a() -> void:
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	var n: Node3D
	# pencils planted like fence posts beside the cove path and the green
	var pc := [Color("ffd23f"), Color("e0607a"), Color("5fc7a8"), Color("6fb1ff")]
	var pencils := [[-5.2, -50], [5.2, -50], [-5.4, -38.5], [5.4, -38.5], [-19, -17], [19.4, -17], [-18.5, -25.5], [18.5, -26], [-5.6, -3.5], [5.6, -3.5], [-14, 16], [13, 15], [-5.6, 37], [5.2, 36], [43, 37.5], [26, 35], [15, 62.5], [14.5, 52]]
	for i in pencils.size():
		var h := 2.2 + 0.5 * (i % 3)
		n = _dn(pencils[i][0], pencils[i][1])
		n.rotation_degrees = Vector3(((i * 37) % 9) - 4, 0, ((i * 53) % 13) - 6)
		Toon.cyl(n, 0.34, 0.34, h, pc[i % 4], Vector3(0, h * 0.5 - 0.6, 0), Vector3.ZERO, true, 6)
		Toon.cyl(n, 0.0, 0.34, 0.55, Color("f0d8a8"), Vector3(0, h - 0.33, 0), Vector3.ZERO, true, 6)
		Toon.cyl(n, 0.0, 0.11, 0.18, Color("2a2030"), Vector3(0, h - 0.1, 0), Vector3.ZERO, false, 6)
	# cotton reels, dice, marbles, bottle caps, a book and a teacup on the banks
	for r in [[-13, -38, Color("ff8fb1")], [14, -36, Color("6fb1ff")], [-24, -8, Color("ffd23f")], [24, -9, Color("8fd14f")], [-20, 38, Color("c79bff")], [52, 40, Color("ff8fb1")], [-26, 52, Color("5fc7a8")]]:
		n = _dn(r[0], r[1])
		Toon.cyl(n, 1.3, 1.3, 0.3, Color("d8b47a"), Vector3(0, 0.15, 0))
		Toon.cyl(n, 0.95, 0.95, 1.3, r[2], Vector3(0, 0.9, 0))
		Toon.cyl(n, 1.3, 1.3, 0.3, Color("d8b47a"), Vector3(0, 1.65, 0))
	for d in [[-9, -80, 1.6], [34, -44, 1.5], [-26, -40, 1.7], [23, 10, 1.4], [-24, 34, 1.5], [46, 48, 1.7], [-28, 66, 1.6], [58, -54, 1.4], [-72, -14, 1.4]]:
		n = _dn(d[0], d[1])
		n.rotation_degrees = Vector3(8, d[0] * 13, 6)
		var s: float = d[2]
		Toon.box(n, Vector3(s, s, s), Color("fffaf4"), Vector3(0, s * 0.45, 0))
		for q in [Vector3(0, s * 0.96, 0), Vector3(s * 0.28, s * 0.96, s * 0.28), Vector3(-s * 0.28, s * 0.96, -s * 0.28), Vector3(0, s * 0.45, s * 0.51), Vector3(s * 0.51, s * 0.65, 0.2), Vector3(s * 0.51, s * 0.25, -0.2)]:
			Toon.ball(n, 0.14, Color("e0453a"), q, Vector3.ONE, false)
	var caps := [[-12, -70], [11.5, -71], [13.5, -13], [-14.5, -11], [-62, -33], [-38, -17], [58, -31], [37, -33], [-10.8, 20], [-48, 13], [-28, 30], [46, 18], [27, 29], [36, 52], [18, 48.5], [-19, 63], [5, 66], [70, -5], [60, -50]]
	for i in caps.size():   # bottle caps, flat: pellets are the only round things on the floor
		n = _dn(caps[i][0], caps[i][1])
		n.rotation_degrees = Vector3(((i * 31) % 17) - 8, i * 40, ((i * 23) % 15) - 7)
		Toon.cyl(n, 0.72, 0.86, 0.24, [Color("e0453a"), Color("d8dce6"), Color("4fa8e0"), Color("ffd23f")][i % 4], Vector3(0, 0.14, 0), Vector3.ZERO, true, 12)
		Toon.cyl(n, 0.5, 0.5, 0.06, Color("fffaf4"), Vector3(0, 0.28, 0), Vector3.ZERO, false, 10)
	# flat litter on the floors: stamps, coins, paper clips, cards, a ruler or two
	var lit := [[-6, -58], [5, -67], [-11, -62], [9, -74], [-4, -80], [2, -50], [-8, -24], [7, -22], [-12, -16], [6, -9], [13, -19], [-4, -34], [-45, -30], [-52, -22], [-57, -28], [-48, -36], [-54, -56], [-40, -26], [39, -31], [55, -27], [47, -39], [53, -18], [66, -45], [68, -33], [69, -18], [62, 1], [-6, 21], [2, 32], [-8, 28], [-32, 24], [-40, 18], [-36, 14], [-44, 28], [-56, 36], [-58, 18], [33, 18], [41, 17], [39, 32], [31, 27], [32, 50], [22, 54], [30, 64], [20, 61], [-12, 62], [0, 60], [-14, 64], [-4, 52], [2, 66], [-25, -61], [-34, -58]]
	for i in lit.size():
		if kind[_cell(lit[i][0], lit[i][1])] != 1:
			continue
		n = _dn(lit[i][0], lit[i][1])
		n.rotation_degrees.y = i * 67
		match i % 5:
			0:
				Toon.box(n, Vector3(1.5, 0.06, 1.8), Color("fffaf4"), Vector3(0, 0.06, 0), Vector3.ZERO, false)
				Toon.box(n, Vector3(1.15, 0.04, 1.4), [Color("5fc7a8"), Color("ff8fb1"), Color("6fb1ff")][i % 3], Vector3(0, 0.1, 0), Vector3.ZERO, false)
			1:
				Toon.cyl(n, 0.7, 0.7, 0.12, Color("e0a83a"), Vector3(0, 0.08, 0), Vector3.ZERO, true, 14)
				Toon.cyl(n, 0.5, 0.5, 0.06, Color("ffd76a"), Vector3(0, 0.15, 0), Vector3.ZERO, false, 12)
			2:
				for q in 2:
					Toon.add_mesh(n, Toon.torus_mesh(0.3 + q * 0.16, 0.42 + q * 0.16), Color("c8ccd8"), Vector3(0, 0.1, q * 0.3), Vector3.ZERO, false)
			3:
				Toon.box(n, Vector3(1.4, 0.07, 2.0), Color("fffaf4"), Vector3(0, 0.06, 0))
				Toon.ball(n, 0.3, Color("e0453a") if i % 2 else Color("2a2030"), Vector3(0, 0.1, 0), Vector3(1, 0.1, 1), false)
			4:
				Toon.box(n, Vector3(0.7, 0.07, 3.0), Color("f0d27a"), Vector3(0, 0.06, 0))
				for q in 6:
					Toon.box(n, Vector3(0.3, 0.03, 0.06), Color("6a4a2a"), Vector3(0.2, 0.11, -1.2 + q * 0.48), Vector3.ZERO, false)
	# a stack of books on the west bank, a fallen mug on the east
	n = _dn(-32, -2)
	for i in 4:
		Toon.box(n, Vector3(6.0 - i * 0.4, 0.8, 4.2), [Color("c24a64"), Color("4fa8a0"), Color("e8a24a"), Color("6a5ab0")][i], Vector3(0, 0.4 + i * 0.82, 0), Vector3(0, i * 14 - 20, 0))
		Toon.box(n, Vector3(5.7 - i * 0.4, 0.6, 4.3), Color("fff6ec"), Vector3(0.1, 0.4 + i * 0.82, 0), Vector3(0, i * 14 - 20, 0), false)
	n = _dn(31, 2)
	n.rotation_degrees = Vector3(0, 30, 78)
	Toon.cyl(n, 2.3, 2.1, 4.2, Color("f3f0e6"), Vector3(1.4, 0, 0))
	Toon.cyl(n, 1.9, 1.9, 0.2, Color("8a5a3a"), Vector3(1.4, 2.1, 0), Vector3.ZERO, false)
	Toon.add_mesh(n, Toon.torus_mesh(0.9, 1.4), Color("f3f0e6"), Vector3(-1.2, 0, 0), Vector3(90, 0, 0))
	# the sundial on the Green (a plate and a candle stub), bottle-cap stepping stones
	n = _dn(0, -20)
	Toon.cyl(n, 2.6, 2.8, 0.24, Color("fff6ec"), Vector3(0, 0.1, 0))
	Toon.cyl(n, 1.9, 1.9, 0.1, Color("7fb8d8"), Vector3(0, 0.22, 0), Vector3.ZERO, false)
	Toon.cyl(n, 0.4, 0.5, 1.7, Color("ffe9c0"), Vector3(0, 1.0, 0))
	Toon.ball(n, 0.22, Color("ffb03a"), Vector3(0, 2.05, 0), Vector3(1, 1.6, 1), false)
	_solid_cyl(0, -20, 0.7, 2.0)


func _dn(x: float, z: float) -> Node3D:
	var n := Node3D.new()
	n.position = _at(x, z)
	_decor.add_child(n)
	return n


func _b_decor_b() -> void:
	var n: Node3D
	# toadstools (small on the floor edges, big on the banks)
	var shrooms := [[-15, -27, 1.0], [15.5, -30, 1.0], [-13, 31, 1.2], [-47, 24, 1.1], [-29, 10, 1.3], [-41, 9.5, 1.0], [-34, 34.5, 1.4], [-24, 26.5, 1.0], [-64, 20, 1.5], [-50, 44, 1.6], [12, 34, 1.2], [38, 10, 1.4], [51, 26, 1.2], [18, 68, 1.5], [40, 62, 1.6], [-22, 70, 1.5], [8, 46, 1.4], [-12, 46, 1.4], [33, -10, 1.3], [-8, -48, 1.2], [8.5, -46, 1.3], [16, -58, 1.5], [-17, -70, 1.4], [-35, -50, 1.4], [-70, -50, 1.5], [-58, -10, 1.2], [52, -8, 1.4], [75, -14, 1.3], [74, -44, 1.4], [40, -48, 1.4]]
	for i in shrooms.size():
		var s: Array = shrooms[i]
		n = _dn(s[0], s[1])
		var k: float = s[2]
		var cap: Color = [Color("e0453a"), Color("ff9a5a"), Color("b78bff"), Color("6fc7d8")][i % 4]
		Toon.cyl(n, 0.28 * k, 0.4 * k, 1.1 * k, Color("fff6ec"), Vector3(0, 0.5 * k, 0), Vector3.ZERO, true, 10)
		Toon.ball(n, 0.9 * k, cap, Vector3(0, 1.1 * k, 0), Vector3(1, 0.6, 1))
		for q in 4:
			Toon.ball(n, 0.15 * k, Color("fffaf0"), Vector3(cos(q * 1.6 + i) * 0.5 * k, 1.45 * k, sin(q * 1.6 + i) * 0.5 * k), Vector3.ONE, false)
	# ember patch: matchsticks, half-buried; a toaster on the bank
	for m in [[-40, -38], [-62, -20], [-45, -12.5], [-64, -38], [-66, -52], [-49, -58.5], [-54, -62]]:
		n = _dn(m[0], m[1])
		n.rotation_degrees = Vector3(m[0] * 3 % 20, m[1] * 7, 14)
		Toon.box(n, Vector3(0.3, 2.8, 0.3), Color("f0d8a8"), Vector3(0, 1.0, 0))
		Toon.ball(n, 0.34, Color("e0453a"), Vector3(0, 2.5, 0), Vector3(1, 1.3, 1))
	n = _dn(-63, -8)
	n.rotation_degrees.y = 35
	Toon.box(n, Vector3(5.0, 3.0, 3.2), Color("c8ccd8"), Vector3(0, 1.4, 0))
	Toon.box(n, Vector3(4.0, 0.2, 0.6), Color("3a3f52"), Vector3(0, 2.95, 0.6), Vector3.ZERO, false)
	Toon.box(n, Vector3(4.0, 0.2, 0.6), Color("3a3f52"), Vector3(0, 2.95, -0.6), Vector3.ZERO, false)
	Toon.box(n, Vector3(0.3, 0.8, 0.7), Color("e0453a"), Vector3(2.6, 1.6, 0))
	# tides: straws as reeds, a sponge, teacups
	for r in [[38, -20], [39, -22], [58, -36], [56, -18], [34, -32], [60, -27], [69, -36], [61, -12], [70, 2]]:
		n = _dn(r[0], r[1])
		n.rotation_degrees = Vector3(r[0] % 14 - 7, 0, r[1] % 12)
		var h := 2.4 + (int(absf(r[1])) % 3) * 0.5
		for q in 4:
			Toon.cyl(n, 0.22, 0.22, h / 4.0, Color("ff8fb1") if q % 2 else Color("fffaf4"), Vector3(0, h * (q + 0.5) / 4.0 - 0.4, 0), Vector3.ZERO, false, 8)
	for s in [[60, -20, 0.0], [34, -18, 40.0]]:
		n = _dn(s[0], s[1])
		n.rotation_degrees.y = s[2]
		Toon.box(n, Vector3(2.6, 1.2, 1.8), Color("ffe27a"), Vector3(0, 0.5, 0))
		Toon.box(n, Vector3(2.6, 0.4, 1.8), Color("6fc28a"), Vector3(0, 1.3, 0))
	n = _dn(53, -44)
	Toon.cyl(n, 2.0, 1.3, 2.0, Color("fffaf4"), Vector3(0, 1.0, 0))
	Toon.cyl(n, 1.75, 1.75, 0.1, Color("7fd8e0"), Vector3(0, 1.9, 0), Vector3.ZERO, false)
	Toon.add_mesh(n, Toon.torus_mesh(0.5, 0.8), Color("fffaf4"), Vector3(2.1, 1.1, 0), Vector3(90, 0, 0))
	# copse: spring coils and glow puffs (violet / mint domes)
	for g in [[-47, 14, 0], [-40, 33, 1], [-26, 18, 0], [-31, 31, 1], [-49, 20, 1], [-60, 10, 0], [-63, 30, 1], [-58, 40, 0], [-35, 8.5, 0]]:
		n = _dn(g[0], g[1])
		for q in 4:
			Toon.ball(n, 0.75 - q * 0.12, Color("c79bff") if g[2] == 0 else Color("8ff0c8"), Vector3(cos(q * 2.2) * 0.7, 0.35 + q * 0.12, sin(q * 2.2) * 0.7), Vector3(1, 0.8, 1), q == 0)
	for c in [[-28, 38], [-46, 6], [-12, 14]]:
		n = _dn(c[0], c[1])
		for q in 6:
			Toon.add_mesh(n, Toon.torus_mesh(0.8, 1.0), Color("b8c0d8"), Vector3(0, 0.3 + q * 0.36, 0), Vector3(6, 0, 0), false)
	# tap yard: tiles and a plug; den: odd socks and fluff; jar: sweets
	for t in [[30, 22], [33, 26], [38, 20], [40, 26], [36, 30], [42, 24], [35, 16]]:
		n = _dn(t[0], t[1])
		Toon.box(n, Vector3(2.2, 0.06, 2.2), Color("bfe0e6") if int(t[0]) % 2 == 0 else Color("fffaf4"), Vector3(0, 0.05, 0), Vector3(0, 12, 0), false)
	for s in [[17, 50, Color("8fe0c0")], [36, 48.5, Color("ff8fb1")], [38, 61, Color("ffd23f")], [24, 66.5, Color("6fb1ff")]]:
		n = _dn(s[0], s[1])
		n.rotation_degrees.y = s[0] * 20
		Toon.ball(n, 0.8, s[2], Vector3(0, 0.45, 0), Vector3(1.0, 0.55, 1.9))
		Toon.ball(n, 0.75, s[2].lightened(0.2), Vector3(0.7, 0.45, 1.5), Vector3(1.4, 0.55, 0.9))
		Toon.ball(n, 0.5, Color("fffaf4"), Vector3(0, 0.5, -1.4), Vector3(1.3, 0.9, 0.5))
	for s in [[-20, 57], [-18, 52], [4, 63], [-1, 70.5], [-16, 70], [6, 54], [-12, 48.5]]:
		n = _dn(s[0], s[1])
		var wc: Color = [Color("ff8fb1"), Color("8fd14f"), Color("6fb1ff"), Color("ffb04a")][int(absf(s[0])) % 4]
		Toon.ball(n, 0.7, wc, Vector3(0, 0.5, 0), Vector3(1, 0.8, 0.8))
		for sx in [-1.0, 1.0]:
			Toon.cyl(n, 0.5, 0.05, 0.5, wc.lightened(0.35), Vector3(sx * 0.9, 0.5, 0), Vector3(0, 0, -sx * 90), false, 8)
	GM.bake(_decor)


## Bushes on the banks, grass and flowers everywhere: MultiMeshes in quarters.
func _b_scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var bushes: Array = [[], [], [], []]
	var tufts: Array = [[], [], [], []]
	var flowers: Array = [[], [], [], []]
	for k in range(0, N * N):
		var d := sd[k]
		if hgt[k] < 1.2:
			continue
		var x := float(k % N - HALF)
		var z := float(k / N - HALF)
		var s := _shore(x, z, d)
		if s > -1.2:
			continue
		var q := (0 if x < 0.0 else 1) + (0 if z < -8.0 else 2)
		var r := rng.randf()
		var px := x + rng.randf_range(-0.45, 0.45)
		var pz := z + rng.randf_range(-0.45, 0.45)
		if d > 1.9:
			if r < 0.075:
				bushes[q].append(Vector3(px, hgt[k] - 0.1, pz))
			elif r < 0.30:
				tufts[q].append([Vector3(px, hgt[k] - 0.05, pz), rng.randf_range(1.4, 2.4), Color("4f9e3a").lerp(Color("9ad25a"), rng.randf())])
			elif r < 0.33:
				flowers[q].append([Vector3(px, hgt[k] - 0.03, pz), rng.randf_range(1.6, 2.6), Color.WHITE])
		elif d < -0.2 and d > -3.2 and kind[k] == 1:
			if r < 0.13:
				tufts[q].append([Vector3(px, hgt[k] - 0.03, pz), rng.randf_range(0.6, 1.0), col[k].darkened(0.22)])
			elif r < 0.15:
				flowers[q].append([Vector3(px, hgt[k] - 0.02, pz), rng.randf_range(0.8, 1.1), Color.WHITE])
	var bb := GM.begin()
	CM.ball(bb, 0.8, Color("ffffff"), Vector3(0, 0.45, 0), Vector3(1, 0.8, 1), Vector3.ZERO, 10)
	CM.ball(bb, 0.6, Color("f0f0f0"), Vector3(0.65, 0.35, 0.2), Vector3(1, 0.8, 1), Vector3.ZERO, 8)
	CM.ball(bb, 0.55, Color("e8e8e8"), Vector3(-0.5, 0.3, 0.45), Vector3(1, 0.8, 1), Vector3.ZERO, 8)
	var bm := GM.commit(bb)
	var bmat := StandardMaterial3D.new()
	bmat.vertex_color_use_as_albedo = true
	bmat.vertex_color_is_srgb = true
	bmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	bmat.roughness = 0.9
	var bcols := [Color("4f9e3a"), Color("63b548"), Color("3f8a4a"), Color("7cc25a"), Color("5a9e6a")]
	var fcols := [Color("fff6e8"), Color("ffd23f"), Color("ff8fb1"), Color("b9a3ff"), Color("ff7a4d")]
	for q in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = bm
		mm.instance_count = bushes[q].size()
		for i in bushes[q].size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.25)), bushes[q][i]))
			mm.set_instance_color(i, bcols[rng.randi() % 5])
		_mmi(mm, bmat, 170.0)
		for e in [[tufts[q], Toon.tuft_mesh(), 80.0], [flowers[q], Toon.flower_mesh(), 80.0]]:
			var m2 := MultiMesh.new()
			m2.transform_format = MultiMesh.TRANSFORM_3D
			m2.use_custom_data = true
			m2.mesh = e[1]
			m2.instance_count = e[0].size()
			for i in e[0].size():
				var f: Array = e[0][i]
				m2.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(f[1])), f[0]))
				m2.set_instance_custom_data(i, f[2] if e[1] != Toon.flower_mesh() else fcols[i % 5])
			_mmi(m2, Toon.scatter_mat(), e[2])


func _mmi(mm: MultiMesh, mat: Material, vis: float) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = vis
	add_child(mi)


func _b_finish() -> void:
	_ws = PackedFloat32Array()
	_bk = PackedFloat32Array()
	mode = PikMode.attach(self)
	mode.entered.connect(_on_entered)
	mode.left.connect(_on_left)
	apply_flags()
	set_process(true)


# ================================================================ views

## --only=PK : the island's areas from about the core's camera angle.
func debug_views() -> Array:
	var out: Array = []
	for v in [["PK1_cove", 0, -64], ["PK2_green", 0, -20], ["PK3_ember", -50, -27], ["PK4_nook", -57, -53], ["PK5_tide", 48, -28], ["PK6_lane", 66, -24], ["PK7_hub", 0, 24], ["PK8_copse", -38, 22], ["PK9_yard", 37, 24], ["PKa_den", 27, 56], ["PKb_jar", -7, 60]]:
		var at := global_position + _at(v[1], v[2], 0.3)
		out.append({"name": v[0], "pos": at, "yaw": PI, "pitch": -0.95, "time": 11.0})
	out.append({"name": "PKc_sea", "boat": true, "pos": global_position + Vector3(14, 0, -128), "yaw": PI, "pitch": -0.15, "heading": 0.0, "time": 11.0})
	out.append({"name": "PKd_green_night", "pos": global_position + _at(0, -20, 0.3), "yaw": PI, "pitch": -0.95, "time": 22.5})
	return out
