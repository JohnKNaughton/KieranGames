extends RefCounted
## Windmere's PARKOUR TOWN (geometry). windmere_city._houses() builds one of
## these in place of the old plain house rows; it uses the city's bake helpers
## (bx / bxb / cy / pr), so every wall, deck and awning lands in the same chunk
## meshes and merged collider bodies as the rest of the city.
##
## The visual language (keep it consistent, it's how a newcomer reads the town):
##   TERRACOTTA (flat decks + tiled gables)  you can stand here
##   STRIPED AWNINGS + washing lines         springy: drop onto them to bounce
##   SLATE-BLUE pointy caps                  scenery, too steep to stand on
##   WOODEN sky bridges with rope rails      safe walkways between the wards
##
## Layout: each ward's outer ring is a dense row of pastel townhouses whose
## heights step gently (neighbours differ by <= 1.4 m, alleys 1-2.4 m wide), so
## a rooftop run goes all the way round. SKY BRIDGES link a tall "bridge house"
## on one ward to a roof on the ward above, so the rooftops spiral up to the
## cathedral, the same way the road does:
##   Market Ward roofs -> Hearth Ward roofs at 30, 90, 275 deg
##   Hearth Ward roofs -> Lantern Ward roofs at 150, 240, 320 deg
##   Lantern Ward roofs -> the Summit (cathedral) at 100, 220 deg
## Summit goals: the Gullwing Tower (Market Ward, 330 deg, a spiral of ledges up
## to a kite flyer + a chest), the water tower (Hearth Ward, the sunbather), the
## bell tower. Secret nooks: the Gullwing crown, the hidden roof garden, the
## sweep's big hollow chimney, the cubby under the east sky bridge.
## Runtime bits (bounce, rubies, rooftop folk, chests, windmills, the kite)
## live in windmere_rooftops.gd, which reads the lists recorded here.

const City = preload("res://scripts/windmere_city.gd")

const DECK := Color("d9774a")         # terracotta: stand here
const DECK_LIGHT := Color("e58a5c")
const DECK_RIM := Color("fbf0dc")     # cream fascia under every deck edge
const SLATE := Color("4a5f9a")        # pointy caps: scenery
const PLANK := Color("b07a45")
const ROPE := Color("efe2c4")
const SHUTTERS := [Color("3f8fd9"), Color("4fa83d"), Color("e0453a"), Color("2bb5b0"), Color("8e5bb5"), Color("f2a23a")]
const AWNINGS := [Color("e0453a"), Color("3f6fd9"), Color("4fa83d"), Color("f2a23a"), Color("ff7fb0"), Color("2bb5b0")]
const LAUNDRY := [Color("fbf6ea"), Color("ff9ec4"), Color("9ad7f5"), Color("ffd23f"), Color("b8e986"), Color("e0453a")]
const WALLS := [Color("fbf6ea"), Color("ffe8c2"), Color("ffd9c9"), Color("d9ecff"), Color("dcf3d2"), Color("ffe0ef"), Color("fff3c4"), Color("f7e2bd")]

## Sky bridges: [from ward, angle (deg)]. Deck height = the next ward's top + LIFT.
const BRIDGES := [[0, 30.0], [0, 90.0], [0, 275.0], [1, 150.0], [1, 240.0], [1, 320.0], [2, 100.0], [2, 220.0]]
const LIFT := [4.6, 5.0, 1.6]   # bridge deck above the upper ward's ground (summit: the parapet top)
## Ring rows: [ward, back radius, depth min, depth max, h min, h max, front min]
const RINGS := [[0, 82.5, 6.0, 7.6, 3.8, 9.6, 74.6], [1, 59.8, 5.5, 7.0, 4.6, 10.6, 52.4], [2, 39.2, 5.0, 6.0, 5.0, 9.0, 33.2]]
## Market Ward angles kept open: the rooftop run + back alley (198..250)
const T1_SKIP := [[198.0, 250.0]]
## street spots that must stay clear of step crates (villager routes, hens)
const T1_CLEAR := [[118.0, 132.0], [184.0, 196.0], [86.0, 96.0]]

const GULL_A := 330.0          # the Gullwing Tower
const GULL_R := 77.0
const GULL_H := 25.6
const GARDEN_A := 300.0        # the hidden roof garden (Market Ward)
const LOFT_A := 0.0            # the pigeon loft (Market Ward)
const WATER_A := 120.0         # the water tower (Hearth Ward)
const SWEEP_A := 275.0         # the sweep's chimney (Lantern Ward)
const BEACON_A := 340.0        # the Beacon Tower (Lantern Ward): a lantern on top, ledges round it
const BEACON_H := 20.0

var c                           # windmere_city.gd
var rng := RandomNumberGenerator.new()
## standable surfaces, for tests + reachability: {top: Vector3 (local, the
## centre of the walkable top), yaw, half: Vector2 (x across, z depth), kind, ward}
var plats: Array = []
## springy surfaces: {c: Vector3 (local), yaw, half: Vector2, v: launch speed}
var bouncers: Array = []
var rubies: Array = []          # [Vector3 local, value]
var folk: Array = []            # {who, pos, face}
var chests: Array = []          # {pos, id, glass, yaw}
var windmills: Array = []       # {pos (hub), yaw}
var kite_at := Vector3.ZERO
var slots: Array = []           # every ring building (dict), for tests/views
var bridge_decks: Array = []    # [a, b] local deck ends (top surface)
var spots := {}                 # extra named spots (copied into city.spots)
var vents: Array = []           # updraft vent centres (local) -> glider thermals
var zips: Array = []            # {a, b (cable ends, local), start (ride spot), name}
var fade_caps: Array = []       # belvedere / lantern-room caps: live meshes that fade for the camera
var lanterns: Array = []        # glowing lantern centres (local, live glow in windmere_rooftops.gd)


static func top_of(k: int) -> float:
	return City.top_y(k)


static func bridge_y(k: int) -> float:
	return City.top_y(k + 1) + float(LIFT[k])


func build(city) -> void:
	for st in build_steps(city):
		(st as Callable).call()


## Boot time: build() in pieces (a staged boot runs one per frame).
func build_steps(city) -> Array:
	return [_b_layout.bind(city), _b_buildings.bind(0), _b_buildings.bind(1), _b_buildings.bind(2), _b_finish]


var _lm
var _prof := false


func _b_layout(city) -> void:
	c = city
	rng.seed = 424242
	c.new_body("ParkourTown")
	# keep the Meadow Gate road and the Market Ward hen corner open
	c.reserve(City.pol(75.0, City.MEADOW_A, 0.0), 4.5)
	_lm = load("res://scripts/windmere_landmarks.gd").new()
	_lm.reserve(c)
	_prof = "--boottime" in OS.get_cmdline_user_args()
	var anchors := _anchors()
	for ring in RINGS:
		_ring(ring, anchors)


## A third of the ring buildings per step.
func _b_buildings(part: int) -> void:
	var t0 := Time.get_ticks_usec()
	var n := slots.size()
	for i in range(n * part / 3, n * (part + 1) / 3):
		_building(slots[i])
	if _prof:
		print("BOOT        parkour buildings %d %6.1f ms" % [part, (Time.get_ticks_usec() - t0) / 1000.0])


func _b_finish() -> void:
	var t0 := Time.get_ticks_usec()
	_bridges()
	_street_lines()
	_gap_planks()
	_hay()
	_lm.build(c, self)
	_lm = null
	if _prof:
		print("BOOT        parkour bridges+landmarks %6.1f ms (%d pieces, %d plats)" % [(Time.get_ticks_usec() - t0) / 1000.0, c.pieces, plats.size()])
	for k in spots:
		c.spots[k] = spots[k]
	c = null   # no city <-> parkour reference cycle (RefCounted leak)


# ====================================================================== layout

## Fixed buildings: sky bridge houses (both ends) and the special ones.
func _anchors() -> Array:
	var out: Array = []
	for b in BRIDGES:
		var k: int = b[0]
		var a: float = b[1]
		# the tall house the bridge leaves from (front faces the road)
		out.append({"k": k, "a": a, "h": bridge_y(k) - top_of(k) - 0.35, "w": 6.5, "d": 7.0 if k == 0 else 6.0, "role": "bridge_from"})
		if k < 2:
			out.append({"k": k + 1, "a": a, "h": bridge_y(k) - top_of(k + 1) - 0.35, "w": 7.0, "d": 6.4 if k == 0 else 5.6, "role": "bridge_to"})
	out.append({"k": 0, "a": GULL_A, "h": GULL_H, "w": 7.0, "d": 7.0, "role": "gullwing", "solo": true})
	out.append({"k": 2, "a": BEACON_A, "h": BEACON_H, "w": 6.0, "d": 6.0, "role": "beacon", "solo": true})
	out.append({"k": 0, "a": GARDEN_A, "h": 8.6, "w": 7.5, "d": 7.0, "role": "garden"})
	out.append({"k": 0, "a": LOFT_A, "h": 6.2, "w": 7.0, "d": 7.0, "role": "loft"})
	out.append({"k": 1, "a": WATER_A, "h": 7.0, "w": 7.0, "d": 6.4, "role": "water"})
	out.append({"k": 2, "a": SWEEP_A, "h": 7.2, "w": 7.0, "d": 6.0, "role": "sweep"})
	return out


func _ring_rc(ring: Array, d: float) -> float:
	return float(ring[1]) - d * 0.5


func _ring(ring: Array, anchors: Array) -> void:
	var k: int = ring[0]
	var y := top_of(k)
	var row: Array = []
	# anchors first (reserved so the fill keeps clear of them)
	for an in anchors:
		if int(an["k"]) != k:
			continue
		var d: float = an["d"]
		var rc := _ring_rc(ring, d) if an["role"] != "gullwing" else GULL_R
		if an["role"] == "beacon":
			rc = 35.6
		var p := City.pol(rc, float(an["a"]), y)
		var s := _slot(k, p, float(an["w"]), d, float(an["h"]), float(an["a"]))
		s["role"] = an["role"]
		s["fixed"] = true
		s["solo"] = an.get("solo", false)
		if an["role"] == "gullwing" or an["role"] == "beacon":
			s["style"] = "gullwing"
		row.append(s)
		c.reserve(p, maxf(s["w"], d) * 0.5 + (2.4 if s["solo"] else 0.3))
	# fill the ring
	var a := 0.0
	while a < 360.0:
		if k == 0 and _in_ranges(a, T1_SKIP):
			a += 1.0
			continue
		var w := snappedf(rng.randf_range(5.6, 7.6), 0.5)
		var d := snappedf(rng.randf_range(float(ring[2]), float(ring[3])), 0.5)
		var rc := _ring_rc(ring, d)
		if rc - d * 0.5 < float(ring[6]):
			d = (float(ring[1]) - float(ring[6]))
			rc = _ring_rc(ring, d)
		var gap := rng.randf_range(1.0, 2.2)
		var half := rad_to_deg((w * 0.5 + gap * 0.5) / rc)
		var am := a + half
		var p := City.pol(rc, am, y)
		if am < 360.0 and not (k == 0 and _in_ranges(am + half, T1_SKIP)) and c.is_free(p, minf(w, d) * 0.5 + 0.4):
			var s := _slot(k, p, w, d, 0.0, am)
			row.append(s)
			c.reserve(p, maxf(w, d) * 0.5 - 0.6)
			a += half * 2.0
		else:
			a += 1.0
	row.sort_custom(func(x, z): return float(x["a"]) < float(z["a"]))
	_heights(row, float(ring[4]), float(ring[5]))
	slots.append_array(row)


func _in_ranges(a: float, rs: Array) -> bool:
	for r in rs:
		if a >= float(r[0]) and a <= float(r[1]):
			return true
	return false


func _slot(k: int, p: Vector3, w: float, d: float, h: float, a: float) -> Dictionary:
	return {"k": k, "p": p, "w": w, "d": d, "h": h, "a": a, "yaw": City.yaw_to_cc(p), "role": "", "fixed": false, "solo": false, "style": "deck"}


## Heights: anchors fixed, the rest follow a gentle path between them, so the
## roofs step like stairs (|dh| <= 1.4 m between neighbours where possible).
func _heights(row: Array, hmin: float, hmax: float) -> void:
	var chain: Array = row.filter(func(s): return not s["solo"])
	var n := chain.size()
	if n == 0:
		return
	var fixed_i: Array = []
	for i in n:
		if chain[i]["fixed"]:
			fixed_i.append(i)
	if fixed_i.is_empty():
		var h := rng.randf_range(hmin, hmax)
		for s in chain:
			h = clampf(h + rng.randf_range(-1.3, 1.3), hmin, hmax)
			s["h"] = snappedf(h, 0.1)
	else:
		for fi in fixed_i.size():
			var i0: int = fixed_i[fi]
			var i1: int = fixed_i[(fi + 1) % fixed_i.size()]
			var cnt := (i1 - i0 + n) % n
			if cnt == 0:
				cnt = n
			var h0: float = chain[i0]["h"]
			var h1: float = chain[i1]["h"]
			for j in range(1, cnt):
				var s: Dictionary = chain[(i0 + j) % n]
				var f := float(j) / cnt
				var target := lerpf(h0, h1, f) + rng.randf_range(-1.2, 1.2) + sin(f * PI) * rng.randf_range(-1.0, 1.8)
				s["h"] = clampf(target, hmin, hmax)
		# smooth: neighbours step by <= 1.3 m (anchors stay put); enough passes
		# for the constraint to travel all the way between two anchors
		for it in 40:
			for i in n:
				var s: Dictionary = chain[i]
				if s["fixed"]:
					continue
				var hp: float = chain[(i - 1 + n) % n]["h"]
				var hn: float = chain[(i + 1) % n]["h"]
				var h: float = s["h"]
				h = clampf(h, maxf(hp, hn) - 1.3, minf(hp, hn) + 1.3) if absf(hp - hn) <= 2.6 else (hp + hn) * 0.5
				s["h"] = clampf(h, hmin, hmax)
		for s in chain:
			if not s["fixed"]:
				s["h"] = snappedf(float(s["h"]), 0.1)
	# styles: mostly flat decks, some tiled gables, a few belvedere towers
	for i in n:
		var s: Dictionary = chain[i]
		if s["fixed"]:
			continue
		var r := rng.randf()
		if r < 0.16:
			s["style"] = "gable"
		elif r < 0.26 and float(s["h"]) + 2.6 <= hmax + 2.6:
			s["style"] = "belvedere"
			s["w"] = minf(float(s["w"]), 5.5)


# ====================================================================== buildings

func _plat(top: Vector3, yaw: float, half: Vector2, kind: String, k: int) -> void:
	plats.append({"top": top, "yaw": yaw, "half": half, "kind": kind, "k": k})


func _bounce(center: Vector3, yaw: float, half: Vector2, v: float, fall: float = -1.0) -> void:
	bouncers.append({"c": center, "yaw": yaw, "half": half, "v": v, "fall": fall})


func _building(s: Dictionary) -> void:
	var k: int = s["k"]
	var p: Vector3 = s["p"]
	var yaw: float = s["yaw"]
	var w: float = s["w"]
	var d: float = s["d"]
	var h: float = s["h"]
	var bs := Basis(Vector3.UP, yaw)
	var fwd := bs.z
	var rt := bs.x
	var wc: Color = WALLS[rng.randi() % WALLS.size()]
	var role: String = s["role"]
	if s["style"] == "gullwing":
		_gullwing(s)
		return
	# body + a darker plinth + corner quoins
	c.bxb(Vector3(w, h, d), p + Vector3(0, h * 0.5, 0), bs, wc, true, true, 999.0)
	c.bxb(Vector3(w + 0.16, 0.55, d + 0.16), p + Vector3(0, 0.27, 0), bs, wc.darkened(0.2), false, false, 40.0)
	for sx: float in [-1.0, 1.0]:
		c.bxb(Vector3(0.28, h, 0.28), p + Vector3(0, h * 0.5, 0) + rt * (sx * (w * 0.5 - 0.06)) + fwd * (d * 0.5 - 0.06), bs, wc.darkened(0.08), false, false, 30.0)
	# door + step
	var door_x := rng.randf_range(-0.25, 0.25) * w
	c.bxb(Vector3(1.2, 2.1, 0.12), p + Vector3(0, 1.05, 0) + rt * door_x + fwd * (d * 0.5 + 0.04), bs, Color("6b4423"), false, false, 30.0)
	c.bxb(Vector3(1.5, 0.3, 0.12), p + Vector3(0, 2.22, 0) + rt * door_x + fwd * (d * 0.5 + 0.05), bs, wc.darkened(0.25), false, false, 25.0)
	# windows with shutters, floor by floor (front + back)
	var shut: Color = SHUTTERS[rng.randi() % SHUTTERS.size()]
	var floors := int((h - 1.2) / 2.6)
	for fl in floors:
		var wy := 1.55 + fl * 2.6 + (0.0 if fl == 0 else 0.25)
		if wy > h - 0.9:
			break
		var cols := [-0.28, 0.28] if w < 6.8 else [-0.32, 0.0, 0.32]
		for cx in cols:
			var wx: float = float(cx) * w
			if fl == 0 and absf(wx - door_x) < 1.3:
				continue
			var wp := p + Vector3(0, wy, 0) + rt * wx + fwd * (d * 0.5 + 0.06)
			c.window(wp, yaw)
			for sd: float in [-1.0, 1.0]:
				c.bxb(Vector3(0.42, 1.0, 0.08), wp + rt * (sd * 0.68) + fwd * 0.02, bs, shut, false, false, 18.0)
			if fl > 0 and rng.randf() < 0.5:
				c.bxb(Vector3(1.0, 0.24, 0.3), wp + Vector3(0, -0.62, 0) + fwd * 0.12, bs, Color("8a5a2b"), false, false, 12.0)
				c.ball(0.17, wp + Vector3(-0.22, -0.42, 0) + fwd * 0.15, [Color("ff8fb1"), Color("ffd23f"), Color("ff7a4d")][rng.randi() % 3], Vector3.ONE, false, 6)
				c.ball(0.17, wp + Vector3(0.22, -0.42, 0) + fwd * 0.15, [Color("fff6e8"), Color("e0453a"), Color("8e5bb5")][rng.randi() % 3], Vector3.ONE, false, 6)
			# back windows (seen from the sea / the ward below)
			c.window(p + Vector3(0, wy, 0) + rt * wx - fwd * (d * 0.5 + 0.06), yaw + PI)
	_front_extras(s, p, bs, w, d, h)
	# roof
	match s["style"]:
		"gable":
			var rh := 1.6 + w * 0.12
			c.pr(Vector3(d + 0.8, rh, w + 0.8), p + Vector3(0, h + rh * 0.5, 0), DECK, Vector3(0, rad_to_deg(yaw) + 90.0, 0), true, true)
			c.bxb(Vector3(w + 0.95, 0.22, 0.32), p + Vector3(0, h + rh, 0), bs, DECK.darkened(0.3), false, false, 40.0)
			c.bxb(Vector3(w + 0.85, 0.14, d + 0.85), p + Vector3(0, h + 0.02, 0), bs, DECK_RIM, false, false, 60.0)
			# a tiled gable is walkable: one plat at the eaves (front + back), one on the ridge
			var slope_y := (d * 0.5 + 0.4 - 0.5) / (d * 0.5 + 0.4) * rh
			_plat(p + Vector3(0, h + rh - slope_y + 0.05, 0) + fwd * (d * 0.5 - 0.1), yaw, Vector2(w * 0.5 + 0.3, 0.5), "gable", k)
			_plat(p + Vector3(0, h + rh - slope_y + 0.05, 0) - fwd * (d * 0.5 - 0.1), yaw, Vector2(w * 0.5 + 0.3, 0.5), "gable", k)
			_plat(p + Vector3(0, h + rh - 0.1, 0), yaw, Vector2(w * 0.5 + 0.3, 0.35), "gable", k)
			if rng.randf() < 0.6:
				c.bxb(Vector3(0.8, 1.4, 0.8), p + Vector3(0, h + rh * 0.55 + 0.5, 0) + rt * (w * 0.28) - fwd * (d * 0.22), bs, Color("c9b9a6"), true, true, 30.0)
			s["top"] = h + rh * 0.5
			return
		"belvedere":
			_deck(s, p, bs, w, d, h)
			# four posts + a slate cap you can stand UNDER (shade for the rubies)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					c.bxb(Vector3(0.3, 2.5, 0.3), p + Vector3(0, h + 0.35 + 1.25, 0) + rt * (sx * (w * 0.5 - 0.3)) + fwd * (sz * (d * 0.5 - 0.3)), bs, Color("fbf6ea"), true, true, 40.0)
			var cap_y := h + 0.35 + 2.5
			# the cap is a live mesh in the camera's fade group (windmere_rooftops.gd):
			# it fades out of the way when Wren stands under it
			fade_caps.append({"pos": p + Vector3(0, cap_y, 0), "yaw": yaw, "size": Vector2(w + 0.4, d + 0.4), "rr": maxf(w, d) * 0.72, "col": SLATE, "seg": 4})
			var rr := maxf(w, d) * 0.72
			if rng.randf() < 0.3:
				c.banner(p + Vector3(0, cap_y + 0.3 + rr * 0.9, 0), City.BANNERS[rng.randi() % City.BANNERS.size()], 1.8, 1.6)
			rubies.append([p + Vector3(0, h + 0.6, 0), 1])
		_:
			_deck(s, p, bs, w, d, h)
	# --- extras by role
	match role:
		"garden":
			_garden(s, p, bs, w, d, h)
		"loft":
			_loft(s, p, bs, w, d, h)
		"water":
			_water_tower(s, p, bs, w, d, h)
		"sweep":
			_sweep(s, p, bs, w, d, h)
		"bridge_from":
			if k == 1:
				_windmill(p + Vector3(0, h + 0.35, 0) - fwd * (d * 0.5 - 1.6) + rt * (w * 0.5 - 1.6), yaw)
		"bridge_to":
			pass
		_:
			_deck_clutter(s, p, bs, w, d, h)


## A flat terracotta deck with an overhanging eave + cream fascia.
func _deck(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	c.bxb(Vector3(w + 0.7, 0.35, d + 0.7), p + Vector3(0, h + 0.175, 0), bs, DECK, true, true, 999.0)
	c.bxb(Vector3(w + 0.76, 0.14, d + 0.76), p + Vector3(0, h + 0.02, 0), bs, DECK_RIM, false, false, 60.0)
	c.bxb(Vector3(w - 0.5, 0.02, d - 0.5), p + Vector3(0, h + 0.36, 0), bs, DECK_LIGHT, false, false, 40.0)
	s["top"] = h + 0.35
	_plat(p + Vector3(0, h + 0.35, 0), s["yaw"], Vector2(w * 0.5 + 0.35, d * 0.5 + 0.35), "deck", s["k"])


## Chimneys, planters and a parasol: things to hop onto (and rubies).
func _deck_clutter(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	var top := p + Vector3(0, h + 0.35, 0)
	var fwd := bs.z
	var rt := bs.x
	var nch := rng.randi_range(0, 2)
	for i in nch:
		var cp := top + rt * ((-0.3 if i == 0 else 0.3) * w) - fwd * (d * 0.3)
		var chh := rng.randf_range(0.9, 1.5)
		c.bxb(Vector3(0.8, chh, 0.8), cp + Vector3(0, chh * 0.5, 0), bs, Color("c9b9a6"), true, true, 30.0)
		c.bxb(Vector3(1.0, 0.2, 1.0), cp + Vector3(0, chh + 0.1, 0), bs, Color("8a7a6a"), false, true, 25.0)
	var r := rng.randf()
	if r < 0.25:
		# a parasol + a little table
		var pp := top + rt * (w * 0.2) + fwd * (d * 0.15)
		c.cy(0.05, 0.05, 2.0, pp + Vector3(0, 1.0, 0), Color("fbf6ea"), 6, Vector3.ZERO, false, false, 25.0)
		c.cy(0.0, 1.4, 0.55, pp + Vector3(0, 2.1, 0), AWNINGS[rng.randi() % AWNINGS.size()], 8, Vector3.ZERO, true, false, 40.0)
		c.cy(0.45, 0.45, 0.08, pp + Vector3(0, 0.7, 0), Color("fbf6ea"), 8, Vector3.ZERO, false, false, 15.0)
	elif r < 0.5:
		# planters with flowers (a knee-high step)
		c.bxb(Vector3(2.4, 0.5, 0.8), top + Vector3(0, 0.25, 0) - fwd * (d * 0.5 - 0.7), bs, Color("a8743f"), true, true, 25.0)
		for i in 4:
			c.ball(0.22, top + Vector3(0, 0.6, 0) - fwd * (d * 0.5 - 0.7) + rt * (-0.9 + i * 0.6), [Color("ff8fb1"), Color("ffd23f"), Color("8e5bb5"), Color("ff7a4d")][i], Vector3.ONE, false, 6)
	if rng.randf() < 0.55:
		rubies.append([top + Vector3(0, 0.5, 0) + fwd * (d * 0.15), 1])


## Awnings (bounce), balconies (ledges), crate steps, roof-to-roof planks.
func _front_extras(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	var k: int = s["k"]
	var fwd := bs.z
	var rt := bs.x
	var role: String = s["role"]
	var want_awning := rng.randf() < (0.55 if k == 0 else 0.45) and h <= 9.0 and role != "bridge_from"
	var street_ok := k > 0 or not _in_ranges(float(s["a"]), T1_CLEAR)
	if role == "bridge_from" or role == "gullwing":
		pass
	elif want_awning:
		_awning(p, bs, d * 0.5, minf(w - 0.8, 4.4), 2.8, 2.1, AWNINGS[rng.randi() % AWNINGS.size()])
	elif h >= 4.6 and street_ok and s["style"] != "gable" and rng.randf() < 0.6 and not _near_bridge(k, float(s["a"]), 9.0) and not (k > 0 and _near_bridge(k - 1, float(s["a"]), 9.0)):
		_climb_stack(s, p, bs, w, d, h, "scaffold")
	elif h >= 5.6:
		# a balcony ledge halfway up (a stepping stone on the way down)
		var by := snappedf(h * 0.5, 0.1)
		var bx_off := rng.randf_range(-0.2, 0.2) * w
		var bp := p + Vector3(0, by, 0) + fwd * (d * 0.5 + 0.6) + rt * bx_off
		c.bxb(Vector3(2.6, 0.24, 1.2), bp, bs, Color("a8743f"), true, true, 40.0)
		c.bxb(Vector3(2.6, 0.08, 0.08), bp + Vector3(0, 0.8, 0) + fwd * 0.55, bs, Color("fbf6ea"), false, false, 20.0)
		for i in 5:
			c.bxb(Vector3(0.07, 0.7, 0.07), bp + Vector3(0, 0.45, 0) + fwd * 0.55 + rt * (-1.2 + i * 0.6), bs, Color("fbf6ea"), false, false, 15.0)
		c.ball(0.22, bp + Vector3(0, 0.35, 0) + rt * 1.0 - fwd * 0.2, Color("4fa83d"), Vector3(1, 1.2, 1), false, 6)
		_plat(bp + Vector3(0, 0.12, 0), s["yaw"], Vector2(1.3, 0.6), "balcony", k)
		if rng.randf() < 0.5:
			rubies.append([bp + Vector3(0, 0.6, 0), 1])
	# Market Ward: crate + barrel steps up to the low roofs
	if k == 0 and h <= 4.4 and rng.randf() < 0.7 and street_ok and role == "":
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var cp := p + rt * (side * (w * 0.5 - 0.7)) + fwd * (d * 0.5 + 0.75)
		c.bxb(Vector3(1.3, 1.3, 1.3), cp + Vector3(0, 0.65, 0), bs, Color("b5793e"), true, true, 30.0)
		c.bxb(Vector3(1.35, 0.14, 1.35), cp + Vector3(0, 1.18, 0), bs, Color("7a4a24"), false, false, 20.0)
		c.bxb(Vector3(1.35, 0.14, 1.35), cp + Vector3(0, 0.15, 0), bs, Color("7a4a24"), false, false, 20.0)
		var cp2 := cp - rt * (side * 1.4)
		c.cy(0.55, 0.55, 2.6, cp2 + Vector3(0, 1.3, 0), Color("8a5a2b"), 10, Vector3.ZERO, true, true, 30.0)
		c.cy(0.58, 0.58, 0.12, cp2 + Vector3(0, 2.0, 0), Color("3b3b4a"), 10, Vector3.ZERO, false, false, 15.0)
		_plat(cp + Vector3(0, 1.3, 0), s["yaw"], Vector2(0.65, 0.65), "crate", k)
		_plat(cp2 + Vector3(0, 2.6, 0), s["yaw"], Vector2(0.5, 0.5), "crate", k)


## A zig-zag of platforms up a facade, street to roof: timber scaffolding on
## ordinary houses, terracotta ledges on the sky-bridge houses. Each step
## rises <= 1.4 m, so plain jumps go all the way up.
func _climb_stack(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float, style: String) -> void:
	var k: int = s["k"]
	var fwd := bs.z
	var rt := bs.x
	var yaw: float = s["yaw"]
	var total := h + 0.35
	# the last platform sits 0.9 m under the eave: an easy hop up onto the roof
	var n := maxi(1, int(ceil((total - 0.9) / 1.38)))
	var sp := (total - 0.9) / n
	var dep := 1.75 if style == "scaffold" else 1.35
	var lw := minf(2.4, w * 0.38)
	var xo := w * 0.5 - lw * 0.5 - 0.25
	var first := -1.0 if rng.randf() < 0.5 else 1.0
	for i in range(1, n + 1):
		var y := i * sp
		var sx := first * (1.0 if i % 2 == 1 else -1.0)
		var lp := p + Vector3(0, y, 0) + fwd * (d * 0.5 + dep * 0.5) + rt * (sx * xo)
		if style == "scaffold":
			c.bxb(Vector3(lw, 0.2, dep), lp - Vector3(0, 0.1, 0), bs, PLANK, true, true, 60.0)
			c.bxb(Vector3(lw, 0.06, 0.12), lp + Vector3(0, 0.02, 0) + fwd * (dep * 0.5 - 0.06), bs, PLANK.darkened(0.25), false, false, 25.0)
		else:
			c.bxb(Vector3(lw, 0.3, dep), lp - Vector3(0, 0.15, 0), bs, DECK, true, true, 90.0)
			c.bxb(Vector3(lw + 0.1, 0.12, dep + 0.1), lp - Vector3(0, 0.3, 0), bs, DECK_RIM, false, false, 40.0)
			c.bxb(Vector3(0.3, 0.6, dep - 0.3), lp - Vector3(0, 0.6, 0) - fwd * 0.1, bs, Color("8a5a2b"), false, false, 30.0)
		_plat(lp, yaw, Vector2(lw * 0.5, dep * 0.5), "scaffold" if style == "scaffold" else "ledge", k)
		if i % 3 == 0:
			rubies.append([lp + Vector3(0, 0.5, 0), 1])
	if style == "scaffold":
		# poles at the outer corners of both columns + diagonal braces
		for sx: float in [-1.0, 1.0]:
			for e: float in [-1.0, 1.0]:
				var pp := p + fwd * (d * 0.5 + dep - 0.08) + rt * (sx * xo + e * (lw * 0.5 - 0.08))
				c.bxb(Vector3(0.14, total + 0.9, 0.14), pp + Vector3(0, (total + 0.9) * 0.5, 0), bs, PLANK.darkened(0.3), true, false, 60.0)
			var bp := p + fwd * (d * 0.5 + dep - 0.06) + rt * (sx * xo) + Vector3(0, total * 0.5, 0)
			c.bxb(Vector3(0.08, total * 1.05, 0.08), bp, bs * Basis(Vector3.BACK, (lw / total) * sx), PLANK.darkened(0.15), false, false, 30.0)


## A striped canvas awning on a facade. Drop onto it from above: BOING.
func _awning(p: Vector3, bs: Basis, dd: float, aw: float, ah: float, depth: float, col: Color) -> void:
	var fwd := bs.z
	var rt := bs.x
	var tilt := 0.24
	var tb := bs * Basis(Vector3.RIGHT, tilt)
	var cen := p + Vector3(0, ah - sin(tilt) * depth * 0.5, 0) + fwd * (dd + cos(tilt) * depth * 0.5)
	var n := 5
	for i in n:
		var cx := -aw * 0.5 + (i + 0.5) * aw / n
		c.bxb(Vector3(aw / n + 0.01, 0.1, depth), cen + rt * cx, tb, col if i % 2 == 0 else Color("fbf6ea"), i == 0 or i == n - 1, false, 60.0)
	# scalloped valance along the front edge
	var edge := cen + fwd * (cos(tilt) * depth * 0.5) - Vector3(0, sin(tilt) * depth * 0.5 + 0.18, 0)
	for i in n * 2:
		var cx2 := -aw * 0.5 + (i + 0.5) * aw / (n * 2)
		c.bxb(Vector3(aw / (n * 2) - 0.04, 0.32, 0.06), edge + rt * cx2, bs, col if i % 2 == 0 else Color("fbf6ea"), false, false, 25.0)
	# thin poles to the street
	for sx: float in [-1.0, 1.0]:
		var pp: Vector3 = edge + rt * (sx * (aw * 0.5 - 0.1))
		var ph: float = pp.y - p.y
		c.cy(0.05, 0.05, ph, Vector3(pp.x, p.y + ph * 0.5, pp.z), Color("6b4423"), 6, Vector3.ZERO, false, false, 25.0)
	_bounce(cen + Vector3(0, 0.05, 0), atan2(bs.z.x, bs.z.z), Vector2(aw * 0.5, depth * 0.5), 18.0)


# ====================================================================== sky bridges

func _bridges() -> void:
	for b in BRIDGES:
		var k: int = b[0]
		var a: float = b[1]
		var from_s := _slot_at(k, a, "bridge_from")
		if from_s.is_empty():
			continue
		var y := bridge_y(k)
		var r0: float = Vector2(from_s["p"].x - City.CC.x, from_s["p"].z - City.CC.z).length() - float(from_s["d"]) * 0.5 - 0.1
		var r1: float
		if k < 2:
			var to_s := _slot_at(k + 1, a, "bridge_to")
			if to_s.is_empty():
				continue
			r1 = Vector2(to_s["p"].x - City.CC.x, to_s["p"].z - City.CC.z).length() + float(to_s["d"]) * 0.5 + 0.1
		else:
			r1 = City.rim(3) - 1.2
		var pa := City.pol(r0, a, y)
		var pb := City.pol(r1, a, y)
		_sky_bridge(pa, pb, k)
		if k == 2:
			# landing on the summit: over the parapet, then a step down
			var st := City.pol(City.rim(3) - 2.2, a, City.top_y(3) + 0.4)
			c.bxb(Vector3(2.6, 0.8, 2.6), st, Basis(Vector3.UP, -deg_to_rad(a)), Color("d9cbb0"), true, true, 30.0)
			_plat(st + Vector3(0, 0.4, 0), -deg_to_rad(a), Vector2(1.2, 1.3), "step", 3)
		spots["bridge_%d_%d" % [k, int(a)]] = (pa + pb) * 0.5


func _slot_at(k: int, a: float, role: String) -> Dictionary:
	for s in slots:
		if int(s["k"]) == k and s["role"] == role and absf(float(s["a"]) - a) < 0.5:
			return s
	return {}


## A wooden walkway with rope rails, bunting and a stone arch rib underneath.
func _sky_bridge(a: Vector3, b: Vector3, k: int) -> void:
	var d := b - a
	d.y = 0.0
	var ln := d.length()
	var dir := d / ln
	var yaw := atan2(dir.x, dir.z)
	var bs := Basis(Vector3.UP, yaw)
	var rt := bs.x
	var mid := (a + b) * 0.5
	var wd := 2.6
	c.bxb(Vector3(wd, 0.35, ln + 0.6), mid - Vector3(0, 0.175, 0), bs, PLANK, true, true, 999.0)
	var np := int(ln / 0.9)
	for i in np:
		c.bxb(Vector3(wd - 0.1, 0.03, 0.08), a + dir * ((i + 0.5) * ln / np) + Vector3(0, 0.01, 0), bs, PLANK.darkened(0.25), false, false, 25.0)
	for sx: float in [-1.0, 1.0]:
		var rp: Vector3 = mid + rt * (sx * (wd * 0.5 - 0.08)) + Vector3(0, 0.5, 0)
		c.bxb(Vector3(0.14, 1.0, ln + 0.4), rp, bs, ROPE, false, true, 60.0)   # invisible-ish rail collider (rope colour)
		var nposts := int(ln / 2.5) + 1
		for i in nposts + 1:
			var pp: Vector3 = a + dir * (i * ln / nposts) + rt * (sx * (wd * 0.5 - 0.08))
			c.bxb(Vector3(0.2, 1.15, 0.2), pp + Vector3(0, 0.55, 0), bs, PLANK.darkened(0.15), true, false, 40.0)
			if i % 2 == 0:
				# a little lantern on every other post (the city's window glow: lit at night)
				c.window(pp + Vector3(0, 1.3, 0), yaw, Vector2(0.28, 0.34))
				c.window(pp + Vector3(0, 1.3, 0), yaw + PI * 0.5, Vector2(0.28, 0.34))
		# bunting: little flags hanging from the rail line
		var nb := int(ln / 0.9)
		for i in nb:
			var fp: Vector3 = a + dir * ((i + 0.5) * ln / nb) + rt * (sx * (wd * 0.5 - 0.06)) + Vector3(0, 0.9, 0)
			c.bxb(Vector3(0.06, 0.32, 0.36), fp, bs * Basis(Vector3.RIGHT, PI * 0.25), City.BANNERS[i % City.BANNERS.size()], false, false, 30.0)
	# a stone pier under the long Market Ward bridges, in the strip by the
	# Hearth Ward wall (climbable: one more way up)
	if k == 0:
		var pr := City.pol(64.9, rad_to_deg(atan2(mid.z - City.CC.z, mid.x - City.CC.x)), top_of(0))
		var ph := a.y - 0.35 - pr.y
		c.reserve(pr, 1.8)
		c.bxb(Vector3(1.8, ph, 1.8), pr + Vector3(0, ph * 0.5, 0), bs, City.STONE, true, true, 999.0)
		c.bxb(Vector3(2.2, 0.5, 2.2), pr + Vector3(0, 0.25, 0), bs, City.STONE_D, false, false, 90.0)
		c.bxb(Vector3(2.6, 0.4, 2.2), pr + Vector3(0, ph - 0.2, 0), bs, City.STONE_D, false, false, 120.0)
	bridge_decks.append([a, b])
	var nr := int(ln / 2.6)
	for i in nr:
		rubies.append([a + dir * ((i + 1.0) * ln / (nr + 1)) + Vector3(0, 0.5, 0), 1])
	var seg := 2.0
	var ns := int(ceil(ln / seg))
	for i in ns:
		_plat(a + dir * ((i + 0.5) * ln / ns), yaw, Vector2(wd * 0.5 - 0.2, ln / ns * 0.5 + 0.05), "bridge", k)


# ====================================================================== hay mounds

## Big soft hay mounds on the Market Ward's inner strip: drop onto them from
## the roofs and bridges (a soft, low bounce). Reserved before the trees go in.
func _hay() -> void:
	for a: float in [22.0, 82.0, 288.0, 318.0, 340.0]:
		var hp := City.pol(64.4, a, top_of(0))
		if not c.is_free(hp, 1.6):
			continue
		c.reserve(hp, 2.4)
		c.cy(1.0, 2.0, 1.3, hp + Vector3(0, 0.65, 0), Color("e8c45a"), 12, Vector3.ZERO, true, true, 120.0)
		c.cy(0.5, 1.05, 0.5, hp + Vector3(0, 1.5, 0), Color("f2d77a"), 12, Vector3.ZERO, false, true, 60.0)
		for i in 5:
			var ang := i * TAU / 5.0
			c.bxb(Vector3(0.08, 0.5, 0.08), hp + Vector3(cos(ang) * 1.3, 1.2, sin(ang) * 1.3), Basis(Vector3(sin(ang), 0, -cos(ang)), 0.5), Color("d9b44a"), false, false, 25.0)
		_bounce(hp + Vector3(0, 1.75, 0), 0.0, Vector2(1.1, 1.1), 8.0, -9.0)
		_plat(hp + Vector3(0, 1.75, 0), 0.0, Vector2(0.9, 0.9), "hay", 0)
		spots["hay_%d" % int(a)] = hp


# ====================================================================== gap planks

## Where a ward's roof row is broken by something in the street (a tower
## footing, Kick Alley, a gate), a plank walkway spans the gap so the rooftop
## run carries on. Skipped when anything reserved sits on the line.
func _gap_planks() -> void:
	for i in slots.size():
		var a: Dictionary = slots[i]
		var b: Dictionary = slots[(i + 1) % slots.size()]
		if int(a["k"]) != int(b["k"]) or a["solo"] or b["solo"] or not a.has("top") or not b.has("top"):
			continue
		var k: int = a["k"]
		var y := top_of(k)
		var pa: Vector3 = a["p"]
		var pb: Vector3 = b["p"]
		var d := pb - pa
		d.y = 0
		var ln := d.length()
		var ga := ln - float(a["w"]) * 0.5 - float(b["w"]) * 0.5 - 0.7
		if ga < 2.0 or ga > 11.0:
			continue
		var dir := d / ln
		var ea := pa + dir * (float(a["w"]) * 0.5 + 0.1)
		var eb := pb - dir * (float(b["w"]) * 0.5 + 0.1)
		ea.y = y + float(a["top"])
		eb.y = y + float(b["top"])
		var span := Vector2(eb.x - ea.x, eb.z - ea.z).length()
		if absf(eb.y - ea.y) > span * 0.45:
			continue
		var clear := true
		for rv in c.reserved:
			var q: Vector3 = rv[0]
			if Vector2(q.x - pa.x, q.z - pa.z).length() < 0.6 or Vector2(q.x - pb.x, q.z - pb.z).length() < 0.6:
				continue
			var t := clampf((q - ea).dot(dir) / span, 0.0, 1.0)
			var on := ea.lerp(eb, t)
			if Vector2(q.x - on.x, q.z - on.z).length() < float(rv[1]) + 0.9:
				clear = false
				break
		if not clear:
			continue
		c.ramp(ea, eb, 1.5, PLANK, 0.25)
		var bs := Basis(Vector3.UP, atan2(dir.x, dir.z))
		for sx: float in [-1.0, 1.0]:
			var r0 := ea + bs.x * (sx * 0.7) + Vector3(0, 0.85, 0)
			var r1 := eb + bs.x * (sx * 0.7) + Vector3(0, 0.85, 0)
			c.bxb(Vector3(0.07, 0.07, r0.distance_to(r1)), (r0 + r1) * 0.5, Basis.looking_at((r1 - r0).normalized(), Vector3.UP), ROPE, false, false, 60.0)
			for e in [ea, eb]:
				c.bxb(Vector3(0.16, 1.0, 0.16), (e as Vector3) + bs.x * (sx * 0.7) + Vector3(0, 0.45, 0), bs, PLANK.darkened(0.2), true, false, 40.0)
		var ns := maxi(1, int(ceil(span / 2.0)))
		for j in ns:
			var q := ea.lerp(eb, (j + 0.5) / ns)
			_plat(q, atan2(dir.x, dir.z), Vector2(0.6, span / ns * 0.5 + 0.1), "plank", k)
		rubies.append([ea.lerp(eb, 0.5) + Vector3(0, 0.5, 0), 1])


# ====================================================================== washing lines across the streets

func _street_lines() -> void:
	# Market Ward: lines from a house front across the road to the Hearth Ward wall
	for s in slots:
		if int(s["k"]) != 0 or s["role"] != "" or float(s["h"]) < 5.0:
			continue
		if int(float(s["a"])) % 3 != 0:
			continue
		if _near_bridge(0, float(s["a"]), 9.0) or _near_bridge(-1, float(s["a"]), 6.0):
			continue
		var a: float = s["a"]
		var y := top_of(0) + 4.3
		var pa := City.pol(Vector2(s["p"].x - City.CC.x, s["p"].z - City.CC.z).length() - float(s["d"]) * 0.5, a, y)
		var pb := City.pol(City.rim(1) + 0.3, a, y)
		_line(pa, pb, 0)
	# Hearth Ward: lines between neighbouring roofs across the alleys
	for i in slots.size() - 1:
		var s0: Dictionary = slots[i]
		var s1: Dictionary = slots[i + 1]
		if int(s0["k"]) != 1 or int(s1["k"]) != 1 or rng.randf() > 0.45:
			continue
		var yl := top_of(1) + minf(float(s0["h"]), float(s1["h"])) - 1.0
		if yl < top_of(1) + 3.2:
			continue
		var p0: Vector3 = s0["p"]
		var p1: Vector3 = s1["p"]
		var t := (p1 - p0)
		t.y = 0
		if t.length() > float(s0["w"]) * 0.5 + float(s1["w"]) * 0.5 + 3.0:
			continue
		var fw := Basis(Vector3.UP, float(s0["yaw"])).z
		var ea := Vector3(p0.x, yl, p0.z) + t.normalized() * float(s0["w"]) * 0.5 + fw * (float(s0["d"]) * 0.3)
		var eb := Vector3(p1.x, yl, p1.z) - t.normalized() * float(s1["w"]) * 0.5 + fw * (float(s1["d"]) * 0.3)
		_line(ea, eb, 1)


func _near_bridge(k: int, a: float, tol: float) -> bool:
	for b in BRIDGES:
		if (k < 0 or int(b[0]) == k) and absf(wrapf(a - float(b[1]), -180.0, 180.0)) < tol:
			return true
	return false


## A washing line with laundry. It's springy too (a narrow bouncer).
func _line(a: Vector3, b: Vector3, k: int) -> void:
	var d := b - a
	var ln := d.length()
	if ln < 1.0:
		return
	var bs := Basis.looking_at(d.normalized(), Vector3.UP)
	c.bxb(Vector3(0.05, 0.05, ln), (a + b) * 0.5, bs, ROPE, false, false, 60.0)
	var n := int(ln / 1.1)
	var flat := Basis(Vector3.UP, atan2(d.x, d.z))
	for i in n:
		if i % 4 == 3:
			continue
		var cp := a + d * ((i + 0.5) / n) - Vector3(0, 0.45, 0)
		var col: Color = LAUNDRY[rng.randi() % LAUNDRY.size()]
		if i % 2 == 0:
			c.bxb(Vector3(0.05, 0.8, 0.7), cp, flat, col, false, false, 40.0)          # a sheet
		else:
			c.bxb(Vector3(0.05, 0.5, 0.55), cp + Vector3(0, 0.12, 0), flat, col, false, false, 30.0)   # a shirt
			c.bxb(Vector3(0.05, 0.16, 0.9), cp + Vector3(0, 0.3, 0), flat, col, false, false, 30.0)
	_bounce((a + b) * 0.5, atan2(d.x, d.z), Vector2(0.45, ln * 0.5 - 0.3), 15.5)


# ====================================================================== the special buildings

## The Gullwing Tower: a tall clock tower with ledges spiralling up two laps
## round it, a crown deck (chest + the kite flyer) and a slate belvedere cap.
func _gullwing(s: Dictionary) -> void:
	var p: Vector3 = s["p"]
	var yaw: float = s["yaw"]
	var bs := Basis(Vector3.UP, yaw)
	var fwd := bs.z
	var rt := bs.x
	var beacon: bool = s["role"] == "beacon"
	var k: int = s["k"]
	var w: float = s["w"]
	var hw := w * 0.5
	var h: float = s["h"]
	var wall := Color("e9f3ff") if beacon else Color("fff2d6")
	var band := Color("6fa8dc") if beacon else Color("e8c9a0")
	c.bxb(Vector3(w, h, w), p + Vector3(0, h * 0.5, 0), bs, wall, true, true, 999.0)
	c.bxb(Vector3(w + 0.3, 1.2, w + 0.3), p + Vector3(0, 0.6, 0), bs, City.STONE, true, false, 90.0)
	for yy: float in [h * 0.32, h * 0.64]:
		c.bxb(Vector3(w + 0.25, 0.35, w + 0.25), p + Vector3(0, yy, 0), bs, band, false, false, 90.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			c.bxb(Vector3(0.45, h, 0.45), p + Vector3(0, h * 0.5, 0) + rt * (sx * (hw - 0.1)) + fwd * (sz * (hw - 0.1)), bs, band, false, false, 90.0)
	# the door + windows up the faces
	c.bxb(Vector3(1.6, 2.6, 0.12), p + Vector3(0, 1.3, 0) + fwd * (hw + 0.04), bs, Color("6b4423"), false, false, 30.0)
	for face in 4:
		var fb := Basis(Vector3.UP, yaw + face * PI * 0.5)
		for wy: float in [h * 0.2, h * 0.43, h * 0.55, h * 0.76]:
			c.window(p + Vector3(0, wy, 0) + fb.z * (hw + 0.06), yaw + face * PI * 0.5, Vector2(0.7, 1.2))
		if beacon:
			continue
		# clock faces near the top
		var cc := p + Vector3(0, h - 2.6, 0) + fb.z * (hw + 0.08)
		c.cy(1.5, 1.5, 0.12, cc, Color("fbf6ea"), 18, Vector3(90, rad_to_deg(yaw + face * PI * 0.5), 0), true, false, 200.0)
		c.cy(1.65, 1.65, 0.08, cc - fb.z * 0.03, Color("c9a23a"), 18, Vector3(90, rad_to_deg(yaw + face * PI * 0.5), 0), false, false, 200.0)
		c.bxb(Vector3(0.12, 1.0, 0.06), cc + fb.z * 0.08 + Vector3(0, 0.4, 0), fb, Color("2b2f45"), false, false, 60.0)
		c.bxb(Vector3(0.7, 0.12, 0.06), cc + fb.z * 0.08 + fb.x * 0.3, fb, Color("2b2f45"), false, false, 60.0)
	# the crown deck (standable) with a low crenellated rim
	var top := h + 0.4
	c.bxb(Vector3(w + 1.2, 0.4, w + 1.2), p + Vector3(0, h + 0.2, 0), bs, DECK, true, true, 999.0)
	c.bxb(Vector3(w + 1.26, 0.16, w + 1.26), p + Vector3(0, h + 0.02, 0), bs, DECK_RIM, false, false, 120.0)
	_plat(p + Vector3(0, top, 0), yaw, Vector2(w * 0.5 + 0.6, w * 0.5 + 0.6), "deck", k)
	s["top"] = top
	_tower_ledges(p, yaw, w, top, k)
	if beacon:
		_beacon_crown(s, p, bs, w, top)
		return
	# a crenellated rim, a slate spire on a corner pedestal (a last hop up) and a tall mast
	for sx: float in [-1.0, 1.0]:
		for q in 3:
			c.bxb(Vector3(0.5, 0.6, 0.5), p + Vector3(0, top + 0.3, 0) + rt * (sx * (hw + 0.5)) + fwd * (-2.4 + q * 2.4), bs, DECK_RIM, true, false, 200.0)
			c.bxb(Vector3(0.5, 0.6, 0.5), p + Vector3(0, top + 0.3, 0) + fwd * (sx * (hw + 0.5)) + rt * (-2.4 + q * 2.4), bs, DECK_RIM, true, false, 200.0)
	var sp := p + Vector3(0, top, 0) - rt * 2.6 - fwd * 2.6
	c.bxb(Vector3(1.8, 1.4, 1.8), sp + Vector3(0, 0.7, 0), bs, wall, true, true, 999.0)
	c.bxb(Vector3(2.0, 0.2, 2.0), sp + Vector3(0, 1.5, 0), bs, DECK, true, true, 200.0)
	c.cy(0.0, 1.0, 3.2, sp + Vector3(0, 3.2, 0), SLATE, 4, Vector3(0, rad_to_deg(yaw) + 45.0, 0), true, true, 999.0)
	_plat(sp + Vector3(0, 1.6, 0), yaw, Vector2(0.9, 0.9), "step", 0)
	c.banner(p + Vector3(0, top, 0) + rt * 2.6 - fwd * 2.6, Color("ffd23f"), 4.5, 2.6)
	spots["gullwing_top"] = p + Vector3(0, top, 0)
	chests.append({"pos": p + Vector3(0, top, 0) - fwd * 2.2, "id": "wm_pk_gullwing", "glass": 40, "yaw": yaw})
	folk.append({"who": "kite", "pos": p + Vector3(0, top, 0) + fwd * 2.0 + rt * 1.6, "face": p + fwd * 20.0})
	kite_at = p + Vector3(0, top + 16.0, 0) + fwd * 10.0
	rubies.append([p + Vector3(0, top + 0.5, 0) + rt * 2.0 - fwd * 0.5, 5])


## Ledges spiralling round a square tower: 1.42 m rise each, 3.2 m apart along
## the faces, the last one a single hop below the crown.
func _tower_ledges(p: Vector3, yaw: float, w: float, top: float, k: int) -> void:
	var n := int(ceil((top - 1.3 - 1.4) / 1.42)) + 1
	var rise := (top - 1.3 - 1.2) / (n - 1)
	for i in n:
		var u := 2.0 + i * 3.2
		var face := int(floor(u / w)) % 4
		var t := clampf(fmod(u, w), 1.3, w - 1.3) - w * 0.5
		var fb := Basis(Vector3.UP, yaw - face * PI * 0.5)
		var ly := 1.3 + i * rise
		var lp := p + Vector3(0, ly, 0) + fb.z * (w * 0.5 + 0.7) + fb.x * (-t)
		c.bxb(Vector3(2.4, 0.3, 1.4), lp - Vector3(0, 0.15, 0), fb, DECK, true, true, 200.0)
		c.bxb(Vector3(2.5, 0.12, 1.5), lp - Vector3(0, 0.3, 0), fb, DECK_RIM, false, false, 60.0)
		c.bxb(Vector3(0.25, 0.7, 1.1), lp - Vector3(0, 0.65, 0) - fb.z * 0.1, fb, Color("8a5a2b"), false, false, 40.0)
		_plat(lp, yaw - face * PI * 0.5, Vector2(1.2, 0.7), "ledge", k)
		if i % 2 == 1:
			rubies.append([lp + Vector3(0, 0.5, 0), 1])


## The Beacon Tower's crown: an open lantern room (glowing at night), a chest.
func _beacon_crown(s: Dictionary, p: Vector3, bs: Basis, w: float, top: float) -> void:
	var fwd := bs.z
	var rt := bs.x
	var yaw: float = s["yaw"]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			c.bxb(Vector3(0.35, 3.2, 0.35), p + Vector3(0, top + 1.6, 0) + rt * (sx * 1.6) + fwd * (sz * 1.6), bs, Color("fbf6ea"), true, true, 200.0)
	fade_caps.append({"pos": p + Vector3(0, top + 3.2, 0), "yaw": yaw, "size": Vector2(4.2, 4.2), "rr": 2.9, "col": Color("3f6fd9"), "seg": 8})
	c.ball(0.4, p + Vector3(0, top + 7.5, 0), Color("ffd23f"), Vector3.ONE, true, 10)
	c.cy(0.9, 1.1, 0.5, p + Vector3(0, top + 2.85, 0), Color("c9a23a"), 10, Vector3.ZERO, true, false, 90.0)
	lanterns.append(p + Vector3(0, top + 2.0, 0))
	spots["beacon_top"] = p + Vector3(0, top, 0)
	chests.append({"pos": p + Vector3(0, top, 0) - fwd * 2.1 + rt * 1.0, "id": "wm_pk_beacon", "glass": 40, "yaw": yaw})
	rubies.append([p + Vector3(0, top + 0.5, 0) + fwd * 2.0, 5])


## The hidden roof garden: walled all round (climb over), flowers, a chest.
func _garden(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	var top := p + Vector3(0, h + 0.35, 0)
	var fwd := bs.z
	var rt := bs.x
	var gw := Color("f4e4f0")
	for sz: float in [-1.0, 1.0]:
		c.bxb(Vector3(w + 0.7, 1.9, 0.4), top + Vector3(0, 0.95, 0) + fwd * (sz * (d * 0.5 + 0.15)), bs, gw, true, true, 90.0)
	for sx: float in [-1.0, 1.0]:
		c.bxb(Vector3(0.4, 1.9, d + 0.7), top + Vector3(0, 0.95, 0) + rt * (sx * (w * 0.5 + 0.15)), bs, gw, true, true, 90.0)
	# flower beds + a little tree + a bench
	for i in 3:
		var bp := top + rt * (-w * 0.3 + i * w * 0.3) - fwd * (d * 0.3)
		c.bxb(Vector3(1.6, 0.4, 1.0), bp + Vector3(0, 0.2, 0), bs, Color("8a5a2b"), true, true, 30.0)
		for j in 3:
			c.ball(0.25, bp + Vector3(0, 0.55, 0) + rt * (-0.5 + j * 0.5), [Color("ff8fb1"), Color("ffd23f"), Color("ff7a4d"), Color("8e5bb5")][(i + j) % 4], Vector3.ONE, false, 6)
	c.tree(top + rt * (w * 0.3) + fwd * (d * 0.15), 2.6, Color("ff9ec4"))
	chests.append({"pos": top + fwd * (d * 0.15) - rt * (w * 0.15), "id": "wm_pk_garden", "glass": 25, "yaw": s["yaw"]})
	rubies.append([top + Vector3(0, 0.5, 0) + fwd * (d * 0.2) + rt * 0.8, 5])
	spots["garden"] = top


## The pigeon loft: a hut on the roof, pigeons on its ridge, and Pidge.
func _loft(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	var top := p + Vector3(0, h + 0.35, 0)
	var fwd := bs.z
	var rt := bs.x
	var hp := top - fwd * (d * 0.22) - rt * (w * 0.15)
	c.bxb(Vector3(3.0, 1.8, 2.0), hp + Vector3(0, 0.9, 0), bs, Color("a8743f"), true, true, 60.0)
	c.pr(Vector3(2.4, 0.9, 3.4), hp + Vector3(0, 2.25, 0), DECK, Vector3(0, rad_to_deg(float(s["yaw"])) + 90.0, 0), true, true)
	for i in 3:
		for j in 2:
			c.bxb(Vector3(0.6, 0.5, 0.06), hp + rt * (-0.9 + i * 0.9) + Vector3(0, 0.6 + j * 0.65, 0) + fwd * 1.02, bs, Color("3b2a1a"), false, false, 20.0)
	for i in 5:
		var pp := hp + Vector3(0, 2.75, 0) + rt * (-1.4 + i * 0.7)
		c.ball(0.2, pp, Color("9aa3b5") if i % 2 == 0 else Color("e8e8f0"), Vector3(1.0, 0.9, 1.3), true, 8)
		c.ball(0.11, pp + fwd * 0.2 + Vector3(0, 0.15, 0), Color("6b7a99"), Vector3.ONE, false, 6)
	folk.append({"who": "pigeon", "pos": top + fwd * (d * 0.2) + rt * (w * 0.2), "face": hp})
	spots["loft"] = hp + Vector3(0, 2.75, 0)
	rubies.append([top + Vector3(0, 0.5, 0) + rt * (w * 0.3) - fwd * (d * 0.1), 1])


## The water tower: crate steps -> a catwalk -> stepping blocks -> the tank lid,
## where Marguerite sunbathes under a parasol.
func _water_tower(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	var top := p + Vector3(0, h + 0.35, 0)
	var fwd := bs.z
	var rt := bs.x
	var tc := top - fwd * 0.3
	var legh := 3.6
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			c.cy(0.22, 0.28, legh, tc + Vector3(0, legh * 0.5, 0) + rt * (sx * 1.5) + fwd * (sz * 1.5), Color("8a5a2b"), 8, Vector3.ZERO, true, true, 200.0)
	c.bxb(Vector3(4.2, 0.12, 0.12), tc + Vector3(0, legh * 0.5, 0) + fwd * 1.6, bs, Color("8a5a2b"), false, false, 60.0)
	c.bxb(Vector3(4.2, 0.12, 0.12), tc + Vector3(0, legh * 0.5, 0) - fwd * 1.6, bs, Color("8a5a2b"), false, false, 60.0)
	# catwalk round the tank's base
	var cw := tc + Vector3(0, legh, 0)
	c.cy(2.9, 2.9, 0.25, cw + Vector3(0, -0.12, 0), PLANK, 16, Vector3.ZERO, true, true, 200.0)
	var tank_h := 3.2
	c.cy(2.3, 2.3, tank_h, cw + Vector3(0, tank_h * 0.5, 0), Color("6fb7d9"), 16, Vector3.ZERO, true, true, 999.0)
	for yy: float in [0.6, 1.6, 2.6]:
		c.cy(2.36, 2.36, 0.14, cw + Vector3(0, yy, 0), Color("4a7fa0"), 16, Vector3.ZERO, false, false, 120.0)
	c.cy(2.5, 2.5, 0.25, cw + Vector3(0, tank_h + 0.12, 0), DECK, 16, Vector3.ZERO, true, true, 999.0)
	var lid_y := cw.y + tank_h + 0.25
	_plat(Vector3(cw.x, lid_y, cw.z), s["yaw"], Vector2(1.6, 1.6), "tank", 1)
	_plat(cw + Vector3(0, 0.02, 0) - rt * 2.6, s["yaw"], Vector2(0.25, 0.8), "catwalk", 1)
	c.bxb(Vector3(1.8, 0.4, 1.0), cw + Vector3(0, tank_h + 0.45, 0) + fwd * 0.6, bs, Color("e8e2d0"), false, false, 40.0)   # a towel
	# the way up: a crate + a tall crate in the deck's front corner, hop to the catwalk
	var c2 := top + rt * (w * 0.5 - 0.7) + fwd * (d * 0.5 - 0.7)
	c.bxb(Vector3(1.3, 2.5, 1.3), c2 + Vector3(0, 1.25, 0), bs, Color("b5793e"), true, true, 40.0)
	var c1 := c2 - rt * 1.5
	c.bxb(Vector3(1.3, 1.3, 1.3), c1 + Vector3(0, 0.65, 0), bs, Color("b5793e"), true, true, 40.0)
	_plat(c1 + Vector3(0, 1.3, 0), s["yaw"], Vector2(0.65, 0.65), "crate", 1)
	_plat(c2 + Vector3(0, 2.5, 0), s["yaw"], Vector2(0.65, 0.65), "crate", 1)
	for i in 3:
		var ang := float(s["yaw"]) + PI * 0.5 + i * 0.9
		var sp := cw + Vector3(sin(ang), 0, cos(ang)) * 2.75 + Vector3(0, 1.0 + i * 1.05, 0)
		c.bxb(Vector3(1.2, 0.25, 1.0), sp, Basis(Vector3.UP, ang), PLANK, true, true, 120.0)
		_plat(sp + Vector3(0, 0.12, 0), ang, Vector2(0.6, 0.5), "step", 1)
	# parasol on the lid
	var pp := Vector3(cw.x, lid_y, cw.z) - rt * 1.1
	c.cy(0.05, 0.05, 2.2, pp + Vector3(0, 1.1, 0), Color("fbf6ea"), 6, Vector3.ZERO, false, false, 60.0)
	c.cy(0.0, 1.5, 0.6, pp + Vector3(0, 2.3, 0), Color("ff7fb0"), 8, Vector3.ZERO, true, false, 120.0)
	c.banner(Vector3(cw.x, lid_y, cw.z) + rt * 1.6 - fwd * 1.0, Color("2bb5b0"), 2.4, 1.8)
	folk.append({"who": "sunbather", "pos": Vector3(cw.x, lid_y, cw.z) + fwd * 0.9, "face": Vector3(cw.x, lid_y, cw.z) + fwd * 10.0})
	rubies.append([Vector3(cw.x, lid_y + 0.5, cw.z) - fwd * 1.0 + rt * 0.6, 5])
	spots["water_top"] = Vector3(cw.x, lid_y, cw.z)


## The sweep's roof: a forest of chimneys and one BIG hollow one with a chest
## inside (climb the rim, drop in, climb out).
func _sweep(s: Dictionary, p: Vector3, bs: Basis, w: float, d: float, h: float) -> void:
	var top := p + Vector3(0, h + 0.35, 0)
	var fwd := bs.z
	var rt := bs.x
	var cc := top - fwd * (d * 0.12) + rt * (w * 0.18)
	var ch := 2.3
	var brick := Color("c97a5a")
	for sz: float in [-1.0, 1.0]:
		c.bxb(Vector3(2.9, ch, 0.4), cc + Vector3(0, ch * 0.5, 0) + fwd * (sz * 1.25), bs, brick, true, true, 90.0)
	for sx: float in [-1.0, 1.0]:
		c.bxb(Vector3(0.4, ch, 2.1), cc + Vector3(0, ch * 0.5, 0) + rt * (sx * 1.25), bs, brick, true, true, 90.0)
	c.bxb(Vector3(3.1, 0.2, 3.1), cc + Vector3(0, ch + 0.1, 0) - Vector3(0, 0, 0), bs, Color("8a5a4a"), false, false, 60.0)
	c.bxb(Vector3(2.1, 0.04, 2.1), cc + Vector3(0, 0.02, 0), bs, Color("2b2228"), false, false, 20.0)   # soot
	chests.append({"pos": cc, "id": "wm_pk_chimney", "glass": 30, "yaw": s["yaw"]})
	for i in 3:
		var sp := top - fwd * (d * 0.3) - rt * (w * 0.32 - i * 1.0)
		var shh := 1.0 + i * 0.45
		c.bxb(Vector3(0.7, shh, 0.7), sp + Vector3(0, shh * 0.5, 0), bs, Color("c9b9a6"), true, true, 40.0)
		c.bxb(Vector3(0.9, 0.18, 0.9), sp + Vector3(0, shh + 0.09, 0), bs, Color("8a7a6a"), false, false, 25.0)
	folk.append({"who": "sweep", "pos": top + fwd * (d * 0.3) - rt * (w * 0.15), "face": cc})
	spots["sweep_chimney"] = cc


## A little rooftop windmill (tower baked, blades live in windmere_rooftops.gd).
func _windmill(at: Vector3, yaw: float) -> void:
	c.cy(0.9, 1.2, 3.2, at + Vector3(0, 1.6, 0), Color("fbf6ea"), 10, Vector3.ZERO, true, true, 200.0)
	c.cy(0.0, 1.2, 1.4, at + Vector3(0, 3.9, 0), Color("e0453a"), 10, Vector3.ZERO, true, true, 200.0)
	windmills.append({"pos": at + Vector3(0, 3.0, 0) + Basis(Vector3.UP, yaw).z * 1.05, "yaw": yaw})
