extends RefCounted
## Ambient creatures: harmless, cheap, chunky toon critters that make the
## world feel alive. A single Director owns a list of "slots" (spots found at
## world build by grass.gd's auto_scatter) and only spawns critters near the
## camera, pooling them when the camera moves away. Sea life is spawned around
## the boat on timers. Nothing here collides with anything.
##   const Critters = preload("res://scripts/critters.gd")
##   Critters.setup(main, sites)

const Toon = preload("res://scripts/toon.gd")
const Fx = preload("res://scripts/fx.gd")
const Ocean = preload("res://scripts/ocean.gd")   # floaters ride the swell

const NEAR := 62.0      # spawn inside this (metres from camera)
const FAR := 88.0       # pool beyond this
const CAPS := {"butterfly": 6, "firefly": 6, "crab": 8, "frog": 5, "chicken": 8, "sheep": 8, "goat": 3,
	"gull": 6, "turtle": 4, "dog": 1, "cat": 3, "bees": 4, "gullwheel": 2, "fishjump": 2}


static func setup(main: Node3D, sites: Dictionary) -> Node:
	var d := Director.new()
	d.name = "Critters"
	main.add_child(d)
	d.build_slots(sites)
	return d


static func cam_pos() -> Vector3:
	if Game.main == null:
		return Vector3.ZERO
	var cam: Camera3D = Game.main.get_viewport().get_camera_3d()
	return cam.global_position if cam else Vector3.ZERO


# ====================================================================== director

class Director extends Node3D:
	var slots: Array = []       # {type, pos, node, cool}
	var pool := {}              # type -> Array of parked critters
	var active := {}            # type -> int
	var tick_t := 0.0
	var fish_t := 3.0
	var dolphin_t := 20.0
	var fast_t := 0.0
	var whale_t := 45.0
	var flock_t := 12.0
	var sea: Array = []         # live sea critters (fish, dolphins, whale, flocks)
	var rng := RandomNumberGenerator.new()

	func build_slots(sites: Dictionary) -> void:
		rng.seed = 77
		var grass: Array = sites.get("grass", [])
		for p in _sample(grass, 70, 14.0):
			_slot("butterfly", p)
			_slot("firefly", p + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)))
		for p in _sample(sites.get("beach", []), 46, 12.0):
			_slot("crab", p)
		for p in _sample(sites.get("edge", []), 34, 16.0):
			_slot("frog", p)
		for p in _sample(sites.get("dock", []), 14, 6.0):
			_slot("gull", p)
		# Gullhaven: chickens by the village, Wren's dog near the start
		var home: Array = sites.get("home", [])
		var hc := Game.cell_center(0, 4)
		var village: Array = home.filter(func(v): return v.z - hc.z > 0.0 and v.z - hc.z < 40.0 and absf(v.x - hc.x) < 35.0)
		for p in _sample(village, 5, 6.0):
			_slot("chicken", p)
		var sp0 = sites.get("spawn", Vector3.INF)
		if sp0 is Vector3 and sp0 != Vector3.INF:
			var sp: Vector3 = sp0
			var best: Vector3 = sp
			var bd := 1e9
			for v in home:
				var d: float = absf((v as Vector3).distance_to(sp) - 5.0)
				if d < bd:
					bd = d
					best = v
			_slot("dog", best)
		var roof = sites.get("roof", null)
		if roof is Vector3:
			_slot("cat", roof)
		# Windmere: farm animals on the outer ring, away from the plaza
		var hub: Array = sites.get("hub", [])
		var hcen := Game.cell_center(2, 2)
		var outer: Array = hub.filter(func(v): return Vector2(v.x - hcen.x, v.z - hcen.z).length() > 24.0)
		var spots := _sample(outer, 22, 7.0)
		for i in spots.size():
			var t := "sheep"
			if i % 5 == 1:
				t = "goat"
			elif i % 3 == 2:
				t = "chicken"
			_slot(t, spots[i])
		# turtles: just off the beaches
		var space := get_world_3d().direct_space_state
		var n := 0
		for p in _sample(sites.get("beach", []), 60, 30.0):
			if n >= 16:
				break
			var c := Game.cell_center(Game.cell_of(p).x, Game.cell_of(p).y)
			var out := Vector3(p.x - c.x, 0, p.z - c.z).normalized()
			var w := Vector3(p.x, 0, p.z) + out * 14.0
			var q := PhysicsRayQueryParameters3D.create(w + Vector3(0, 20, 0), w - Vector3(0, 0.5, 0), 1)
			if space.intersect_ray(q).is_empty():
				_slot("turtle", Vector3(w.x, Game.WATER_Y, w.z))
				n += 1
		# living world: more roof cats (main.gd raycasts Windmere ridges), bees at
		# the hives and a few flower spots, gull wheels + jumping fish at harbours
		for rp in sites.get("roofs", []):
			_slot("cat", rp)
		for bp in sites.get("hives", []):
			_slot("bees", bp)
		for bq in _sample(grass, 10, 30.0):
			_slot("bees", bq)
		for hp in sites.get("harbours", []):
			_slot("gullwheel", hp)
			_slot("fishjump", Vector3(hp.x, Game.WATER_Y, hp.z))

	func _slot(t: String, p: Vector3) -> void:
		slots.append({"type": t, "pos": p, "node": null, "cool": 0.0})

	func _sample(arr: Array, n: int, spacing: float) -> Array:
		var a := arr.duplicate()
		for i in range(a.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = a[i]
			a[i] = a[j]
			a[j] = tmp
		var out: Array = []
		for v in a:
			if out.size() >= n:
				break
			var ok := true
			for o in out:
				if (o as Vector3).distance_to(v) < spacing:
					ok = false
					break
			if ok:
				out.append(v)
		return out

	func _want(t: String) -> bool:
		var tod: float = Game.main.time_of_day
		var w: String = Game.main.weather
		var day := tod > 6.8 and tod < 18.7
		var night := tod > 19.4 or tod < 5.3
		match t:
			"butterfly":
				return day and w == "clear"
			"bees":
				return day and w == "clear"
			"gullwheel":
				return w != "storm" and tod > 5.8 and tod < 20.0
			"fishjump":
				return w != "storm"
			"firefly":
				return night and w != "storm"
			"frog", "turtle", "gull":
				return w != "storm"
			"chicken", "sheep", "goat", "dog":
				return true
		return true

	func _process(delta: float) -> void:
		tick_t -= delta
		if tick_t <= 0.0:
			tick_t = 0.4
			_land_tick()
		_sea_tick(delta)

	func _land_tick() -> void:
		var cp := cam_pos_()
		var near: Array = []
		for s in slots:
			var p: Vector3 = s["pos"]
			var d := Vector2(p.x - cp.x, p.z - cp.z).length()
			var nd = s["node"]
			s["cool"] = maxf(0.0, float(s["cool"]) - 0.4)
			if nd != null:
				var c = nd
				if d > FAR or not _want(s["type"]) or c.done:
					_release(s)
			elif d < NEAR and float(s["cool"]) <= 0.0 and _want(s["type"]):
				near.append([d, s])
		near.sort_custom(func(a, b): return a[0] < b[0])
		for e in near:
			var s: Dictionary = e[1]
			var t: String = s["type"]
			if int(active.get(t, 0)) >= int(CAPS.get(t, 4)):
				continue
			_acquire(s)

	func cam_pos_() -> Vector3:
		var cam := get_viewport().get_camera_3d()
		return cam.global_position if cam else Vector3.ZERO

	func _acquire(s: Dictionary) -> void:
		var t: String = s["type"]
		var c: Critter = null
		var arr: Array = pool.get(t, [])
		if arr.size() > 0:
			c = arr.pop_back()
		else:
			c = _make(t)
		c.home = s["pos"]
		c.done = false
		c.position = s["pos"]
		add_child(c)
		c.reset()
		s["node"] = c
		active[t] = int(active.get(t, 0)) + 1

	# Parked critters live outside the tree: free them with the director, or every
	# scene reload / quit leaks them (hundreds of orphan meshes at exit).
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			for t in pool:
				for c in pool[t]:
					if is_instance_valid(c) and (c as Node).get_parent() == null:
						(c as Node).free()
			pool.clear()

	func _release(s: Dictionary) -> void:
		var c: Critter = s["node"]
		var t: String = s["type"]
		s["node"] = null
		if c.done:
			s["cool"] = 45.0     # e.g. a gull flew off: come back later
		active[t] = maxi(0, int(active.get(t, 0)) - 1)
		if c.get_parent():
			remove_child(c)
		if not pool.has(t):
			pool[t] = []
		pool[t].append(c)

	func _make(t: String) -> Critter:
		match t:
			"butterfly":
				return Butterflies.new()
			"firefly":
				return Fireflies.new()
			"crab":
				return Crab.new()
			"frog":
				return Frog.new()
			"chicken":
				return Chicken.new()
			"sheep":
				return Sheep.new()
			"goat":
				var g := Sheep.new()
				g.goat = true
				return g
			"gull":
				return Gull.new()
			"turtle":
				return Turtle.new()
			"dog":
				return Dog.new()
			"cat":
				return Cat.new()
			"bees":
				return Bees.new()
			"gullwheel":
				return GullWheel.new()
			"fishjump":
				return FishSpot.new()
		return Critter.new()

	# ------------------------------------------------------------------ sea
	func _sea_tick(delta: float) -> void:
		for c in sea.duplicate():
			if not is_instance_valid(c):
				sea.erase(c)
		var p = Game.player
		if p == null or not is_instance_valid(p):
			return
		var w: String = Game.main.weather
		var tod: float = Game.main.time_of_day
		var boat = Game.boat
		var sailing: bool = p.in_boat and boat != null
		var cp := cam_pos_()
		# gull flocks: daytime, anywhere
		flock_t -= delta
		if flock_t <= 0.0:
			flock_t = rng.randf_range(28.0, 55.0)
			if w != "storm" and tod > 6.5 and tod < 19.0:
				spawn_flock(cp)
		if not sailing:
			return
		var spd: float = absf(boat.speed)
		var fwd := Vector3(sin(boat.rotation.y), 0, cos(boat.rotation.y))
		# jumping fish
		fish_t -= delta
		if fish_t <= 0.0:
			fish_t = rng.randf_range(2.5, 6.0)
			if w != "storm":
				var a := rng.randf() * TAU
				var pos: Vector3 = boat.global_position + Vector3(cos(a), 0, sin(a)) * rng.randf_range(7.0, 15.0) + fwd * spd * 0.6
				if _open_water(pos):
					var f := Fish.new()
					add_child(f)
					f.launch(pos, rng.randf() * TAU)
					sea.append(f)
		# dolphins race alongside when sailing fast
		fast_t = fast_t + delta if spd > 9.0 else 0.0
		dolphin_t -= delta
		if dolphin_t <= 0.0 and fast_t > 2.5 and w != "storm":
			dolphin_t = rng.randf_range(45.0, 80.0)
			spawn_dolphins()
		# a whale spouts far away
		whale_t -= delta
		if whale_t <= 0.0:
			whale_t = rng.randf_range(70.0, 130.0)
			var a2 := rng.randf() * TAU
			var wp: Vector3 = boat.global_position + Vector3(cos(a2), 0, sin(a2)) * rng.randf_range(85.0, 140.0)
			if _open_water(wp):
				var wh := Whale.new()
				add_child(wh)
				wh.global_position = Vector3(wp.x, Game.WATER_Y, wp.z)
				wh.rotation.y = rng.randf() * TAU
				sea.append(wh)

	func spawn_dolphins(n: int = 3) -> void:
		for i in n:
			var d := Dolphin.new()
			d.side = 1.0 if i % 2 == 0 else -1.0
			d.lane = 6.0 + i * 1.6
			d.lead = 3.0 - i * 2.5
			d.phase = i * 0.55
			add_child(d)
			sea.append(d)
		Sfx.play("splash_small", 0.1, -2.0)

	func spawn_flock(around: Vector3) -> void:
		var f := Flock.new()
		add_child(f)
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		f.global_position = around - dir * 70.0 + dir.cross(Vector3.UP) * rng.randf_range(-25, 25) + Vector3(0, 0, 0)
		f.global_position.y = rng.randf_range(24.0, 34.0)
		f.dir = dir
		sea.append(f)

	func _open_water(p: Vector3) -> bool:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 30, p.z), Vector3(p.x, -1.0, p.z), 1)
		return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ====================================================================== base

class Critter extends Node3D:
	var home := Vector3.ZERO
	var done := false            # true = asks the director to park it (e.g. flew away)
	var built := false
	var t := 0.0
	var model: Node3D

	func _ready() -> void:
		if not built:
			built = true
			model = Node3D.new()
			add_child(model)
			build()

	func build() -> void:
		pass

	func reset() -> void:
		t = randf() * 10.0

	func pl():
		var p = Game.player
		return p if p != null and is_instance_valid(p) else null

	func pdist() -> float:
		var p = pl()
		if p == null:
			return 1e9
		return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()

	func away_from_player() -> Vector3:
		var p = pl()
		if p == null:
			return Vector3.FORWARD
		var d: Vector3 = global_position - p.global_position
		d.y = 0.0
		return d.normalized() if d.length() > 0.01 else Vector3.FORWARD

	func ground(x: float, z: float, fallback: float) -> float:
		var y := global_position.y
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, y + 2.5, z), Vector3(x, y - 4.0, z), 1)
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty():
			return fallback
		return h.position.y

	## A walkable target near `want` on the same plateau, or the current spot.
	func step_target(want: Vector3, min_y: float = 1.2) -> Vector3:
		var gy := ground(want.x, want.z, -100.0)
		if gy < min_y or absf(gy - global_position.y) > 0.9:
			return global_position
		return Vector3(want.x, gy, want.z)

	func face(dir: Vector3, delta: float, rate: float = 8.0) -> void:
		if dir.length() < 0.01:
			return
		var want := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, want, minf(1.0, rate * delta))


# ====================================================================== land

## Three butterflies fluttering around a spot of flowers (day).
class Butterflies extends Critter:
	var flies: Array = []
	const COLS := [Color("ffd23f"), Color("ff8fb1"), Color("8fd3ff"), Color("ffffff"), Color("ff7a4d"), Color("b9a3ff")]

	func build() -> void:
		for i in 3:
			var f := Node3D.new()
			model.add_child(f)
			var c: Color = COLS[randi() % COLS.size()]
			Toon.box(f, Vector3(0.05, 0.05, 0.22), Color("2b2233"), Vector3.ZERO, Vector3.ZERO, false)
			for sx in [-1.0, 1.0]:
				var w := Node3D.new()
				f.add_child(w)
				Toon.box(w, Vector3(0.24, 0.015, 0.2), c, Vector3(0.13 * sx, 0, 0.03), Vector3.ZERO, true)
				Toon.box(w, Vector3(0.15, 0.015, 0.13), c.darkened(0.15), Vector3(0.09 * sx, 0, -0.1), Vector3.ZERO, false)
				w.set_meta("sx", sx)
			flies.append(f)

	func _process(delta: float) -> void:
		t += delta
		for i in flies.size():
			var f: Node3D = flies[i]
			var k := t * (0.55 + i * 0.13) + i * 2.1
			var flee := 0.0
			if pdist() < 2.5:
				flee = 1.6
			var pos := Vector3(sin(k) * (1.8 + i * 0.5) + sin(k * 2.3) * 0.4, 0.8 + i * 0.25 + sin(k * 3.1) * 0.35 + flee, cos(k * 0.8) * (1.6 + i * 0.4))
			var prev := f.position
			f.position = pos
			var v := pos - prev
			if v.length() > 0.0001:
				f.rotation.y = atan2(v.x, v.z)
			var flap := sin(t * 22.0 + i) * 1.1
			for w in f.get_children():
				if w.has_meta("sx"):
					(w as Node3D).rotation.z = flap * float(w.get_meta("sx"))


# Shared firefly material. Lives on the OUTER script: a `static var` inside an
# inner class leaks the whole script graph at exit and segfaults Godot 4.6.
static var _firefly_m: StandardMaterial3D

static func firefly_mat() -> StandardMaterial3D:
	if _firefly_m == null:
		_firefly_m = StandardMaterial3D.new()
		_firefly_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_firefly_m.albedo_color = Color(0.85, 1.0, 0.45)
		_firefly_m.emission_enabled = true
		_firefly_m.emission = Color(0.8, 1.0, 0.35)
		_firefly_m.emission_energy_multiplier = 3.0
	return _firefly_m


## A drifting, blinking swarm of fireflies (night). One MultiMesh = 1 draw call.
class Fireflies extends Critter:
	var mm: MultiMesh
	var seeds: Array = []

	func build() -> void:
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Toon.sphere_mesh(0.07, -1.0, 6, 3)
		mm.instance_count = 12
		for i in 12:
			seeds.append(Vector3(randf() * TAU, randf_range(0.5, 1.4), randf_range(1.0, 3.5)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = ResourceLoader.load("res://scripts/critters.gd").firefly_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-5, -1, -5), Vector3(10, 5, 10))
		model.add_child(mi)

	func _process(delta: float) -> void:
		t += delta
		for i in 12:
			var s: Vector3 = seeds[i]
			var k := t * 0.35 + s.x
			var p := Vector3(cos(k + i) * s.z + sin(k * 1.7) * 0.6, s.y + sin(k * 2.2 + i) * 0.4, sin(k * 0.8 + i) * s.z)
			var blink := clampf(sin(t * (1.4 + i * 0.11) + s.x * 3.0) * 2.0 + 0.4, 0.0, 1.0)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * maxf(0.05, blink)), p))


## Tiny beach crab: scuttles sideways, flees when Wren runs near. Some carry
## a stolen piece of sea glass and drop it when caught.
class Crab extends Critter:
	var vel := Vector3.ZERO
	var move_t := 0.0
	var glass := false
	var glass_node: Node3D
	var legs: Array = []

	func build() -> void:
		var shell := Color("ff9a6b")
		Toon.ball(model, 0.22, shell, Vector3(0, 0.17, 0), Vector3(1.25, 0.6, 0.9))
		for sx in [-1.0, 1.0]:
			Toon.ball(model, 0.09, shell.lightened(0.1), Vector3(0.3 * sx, 0.17, 0.14), Vector3(1.0, 0.8, 1.2))
			Toon.cyl(model, 0.018, 0.018, 0.14, shell.darkened(0.2), Vector3(0.07 * sx, 0.3, 0.1), Vector3.ZERO, false, 5)
			Toon.ball(model, 0.045, Color("fffaf0"), Vector3(0.07 * sx, 0.39, 0.1), Vector3.ONE, true)
			preload("res://scripts/char_models.gd").critter_eye(model, Vector3(0.07 * sx, 0.4, 0.2), Vector3(0.07 * sx, 0.39, 0.1), 0.045, 0.028)
			for j in 3:
				var l := Toon.box(model, Vector3(0.16, 0.025, 0.025), shell.darkened(0.25), Vector3(0.25 * sx, 0.08, -0.06 + j * 0.07), Vector3(0, 0, -30 * sx), false)
				legs.append(l)
		glass_node = Node3D.new()
		model.add_child(glass_node)
		var gm := Toon.add_mesh(glass_node, Toon.prism_mesh(Vector3(0.16, 0.26, 0.08)), Color("4fe0b0"), Vector3(0, 0.38, -0.04))
		gm.material_override = Toon.mat(Color("4fe0b0"), true, 0.6)

	func reset() -> void:
		t = randf() * 10.0
		glass = randf() < 0.2
		glass_node.visible = glass
		vel = Vector3.ZERO
		move_t = randf_range(0.5, 2.0)

	func _process(delta: float) -> void:
		t += delta
		var p = pl()
		var d := pdist()
		if glass and d < 0.95:
			glass = false
			glass_node.visible = false
			load("res://scripts/props.gd").drop(global_position + Vector3(0, 0.4, 0) + away_from_player() * 0.4, "glass")
			Fx.sparks(global_position + Vector3(0, 0.5, 0), Color("4fe0b0"), 5)
			Sfx.play("chirp", 0.1, -2.0)
			if randf() < 0.5:
				Game.hud.toast("The crab drops its stolen {cur}!")
		move_t -= delta
		var running: bool = p != null and Vector2(p.velocity.x, p.velocity.z).length() > 3.0
		if d < (4.5 if running else 2.2):
			# flee sideways, crab-style
			var a := away_from_player()
			vel = a * (4.6 if running else 3.0)
			move_t = 0.4
		elif move_t <= 0.0:
			move_t = randf_range(0.8, 2.6)
			if randf() < 0.55:
				var side := Vector3(cos(rotation.y), 0, -sin(rotation.y)) * (1.0 if randf() < 0.5 else -1.0)
				var back := (home - global_position)
				back.y = 0.0
				vel = (side + back * 0.2).normalized() * randf_range(1.0, 1.8)
			else:
				vel = Vector3.ZERO
		vel = vel.move_toward(Vector3.ZERO, delta * 1.2) if move_t <= 0.15 else vel
		if vel.length() > 0.05:
			var np := global_position + vel * delta
			if global_position.distance_to(home) > 9.0 and (np - home).length() > (global_position - home).length():
				vel = -vel
			else:
				var gy := ground(np.x, np.z, -100.0)
				if gy > 0.35 and gy < 1.5:
					global_position = Vector3(np.x, gy, np.z)
				else:
					vel = -vel
			# crabs keep facing "forward" and walk sideways
			var want := atan2(vel.z, -vel.x)
			rotation.y = lerp_angle(rotation.y, want, minf(1.0, 3.0 * delta))
			for i in legs.size():
				(legs[i] as Node3D).rotation.y = sin(t * 26.0 + i * 1.7) * 0.5
			model.position.y = absf(sin(t * 26.0)) * 0.03
		else:
			model.position.y = 0.0


## A round little frog. Hops about; hops away if Wren comes close. Ribbits.
class Frog extends Critter:
	var hop_t := 1.0
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var k := 1.0
	var col := Color("6fcf3f")

	func build() -> void:
		col = [Color("6fcf3f"), Color("4fbf6a"), Color("9bd14a")].pick_random()
		Toon.ball(model, 0.22, col, Vector3(0, 0.18, 0), Vector3(1.1, 0.75, 1.0))
		Toon.ball(model, 0.12, Color("fff3c8"), Vector3(0, 0.12, 0.1), Vector3(1.3, 0.6, 1.0), false)
		for sx in [-1.0, 1.0]:
			Toon.ball(model, 0.075, col, Vector3(0.1 * sx, 0.33, 0.1))
			preload("res://scripts/char_models.gd").critter_eye(model, Vector3(0.1 * sx, 0.35, 0.2), Vector3(0.1 * sx, 0.33, 0.1), 0.075, 0.045)
			Toon.ball(model, 0.07, col.darkened(0.12), Vector3(0.19 * sx, 0.06, -0.08), Vector3(1.0, 0.6, 1.6))

	func reset() -> void:
		t = randf() * 10.0
		k = 1.0
		hop_t = randf_range(0.5, 3.0)

	func _process(delta: float) -> void:
		t += delta
		if k < 1.0:
			k = minf(1.0, k + delta / 0.42)
			var p := from.lerp(to, k)
			p.y += sin(k * PI) * 0.6
			global_position = p
			model.scale = Vector3(0.9, 1.2, 0.9) if k < 0.8 else Vector3(1.15, 0.8, 1.15)
			return
		model.scale = model.scale.lerp(Vector3.ONE, minf(1.0, delta * 8.0))
		model.scale.y = 1.0 + sin(t * 5.0) * 0.04      # throat puffs
		hop_t -= delta
		var scared := pdist() < 3.0
		if hop_t <= 0.0 or scared:
			hop_t = randf_range(1.5, 4.5)
			var dir: Vector3
			if scared:
				dir = (away_from_player() + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))).normalized()
			else:
				var back := home - global_position
				back.y = 0.0
				dir = (Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) + back * 0.15).normalized()
			var tg := step_target(global_position + dir * randf_range(1.0, 1.8), 0.8)
			if tg != global_position:
				from = global_position
				to = tg
				k = 0.0
				rotation.y = atan2(dir.x, dir.z)
			if randf() < 0.35 and pdist() < 25.0:
				Sfx.play("ribbit", 0.15, -6.0)


## Chickens peck about; startle and flap away (with a cluck) when Wren rushes in.
class Chicken extends Critter:
	var head: Node3D
	var wings: Array = []
	var vel := Vector3.ZERO
	var walk_t := 1.0
	var panic := 0.0
	var air := 0.0
	var vy := 0.0

	func build() -> void:
		var white: Color = [Color("fbf7ee"), Color("e8b87a"), Color("fbf7ee")].pick_random()
		Toon.ball(model, 0.26, white, Vector3(0, 0.38, 0), Vector3(0.9, 0.85, 1.15))
		Toon.cyl(model, 0.0, 0.14, 0.26, white, Vector3(0, 0.5, -0.27), Vector3(-60, 0, 0))
		head = Node3D.new()
		head.position = Vector3(0, 0.62, 0.2)
		model.add_child(head)
		Toon.ball(head, 0.13, white, Vector3.ZERO)
		Toon.box(head, Vector3(0.05, 0.1, 0.12), Color("e0453a"), Vector3(0, 0.13, 0.0), Vector3.ZERO, false)
		Toon.cyl(head, 0.0, 0.04, 0.1, Color("ffb52e"), Vector3(0, -0.01, 0.15), Vector3(90, 0, 0), false, 5)
		Toon.box(head, Vector3(0.04, 0.07, 0.03), Color("e0453a"), Vector3(0, -0.08, 0.1), Vector3.ZERO, false)
		for sx in [-1.0, 1.0]:
			preload("res://scripts/char_models.gd").critter_eye(head, Vector3(0.07 * sx, 0.03, 0.1), Vector3.ZERO, 0.13, 0.04)
			Toon.cyl(model, 0.02, 0.02, 0.2, Color("ffb52e"), Vector3(0.08 * sx, 0.1, 0), Vector3.ZERO, false, 5)
			var w := Node3D.new()
			w.position = Vector3(0.22 * sx, 0.42, 0)
			model.add_child(w)
			Toon.ball(w, 0.14, white.darkened(0.06), Vector3(0.03 * sx, 0, -0.02), Vector3(0.35, 0.7, 1.1), false)
			w.set_meta("sx", sx)
			wings.append(w)

	func reset() -> void:
		t = randf() * 10.0
		panic = 0.0
		air = 0.0
		vel = Vector3.ZERO

	func _process(delta: float) -> void:
		t += delta
		var d := pdist()
		var p = pl()
		var rushing: bool = p != null and Vector2(p.velocity.x, p.velocity.z).length() > 4.0
		if panic <= 0.0 and (d < 1.8 or (rushing and d < 3.5)):
			panic = 1.6
			vel = (away_from_player() + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))).normalized() * 4.5
			vy = 3.2
			air = 0.01
			Sfx.play("cluck", 0.12, -1.0)
			Fx.dust(global_position, 2, Color("fbf7ee"), 0.2)
		if panic > 0.0:
			panic -= delta
			for w in wings:
				(w as Node3D).rotation.z = sin(t * 40.0) * 1.0 * float(w.get_meta("sx"))
			head.rotation.x = 0.0
		else:
			for w in wings:
				(w as Node3D).rotation.z = lerpf((w as Node3D).rotation.z, 0.0, delta * 6.0)
			walk_t -= delta
			if walk_t <= 0.0:
				walk_t = randf_range(0.8, 2.5)
				if randf() < 0.5:
					var back := home - global_position
					back.y = 0.0
					vel = (Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) + back * 0.2).normalized() * 1.1
				else:
					vel = Vector3.ZERO
					if randf() < 0.25 and d < 20.0:
						Sfx.play("cluck", 0.2, -9.0)
			# peck, peck
			head.rotation.x = maxf(0.0, sin(t * 7.0)) * 1.0 if vel.length() < 0.1 else 0.0
		if air > 0.0:
			vy -= 14.0 * delta
			air += delta
		if vel.length() > 0.05 or air > 0.0:
			var np := global_position + vel * delta
			var gy := ground(np.x, np.z, -100.0)
			if gy < 1.2 or absf(gy - global_position.y) > 1.2 and air <= 0.0:
				vel = -vel * 0.5
			else:
				var y := global_position.y + vy * delta if air > 0.0 else gy
				if air > 0.0 and y <= gy:
					y = gy
					air = 0.0
					vy = 0.0
				global_position = Vector3(np.x, y, np.z)
			face(vel, delta, 10.0)
			model.rotation.z = sin(t * 18.0) * 0.08
		if panic <= 0.0:
			vel = vel.move_toward(Vector3.ZERO, delta * 0.6) if walk_t < 0.3 else vel


## Fluffy sheep (or a cheeky goat) grazing Windmere's pastures. Goats give
## Wren a gentle headbutt if she stands around in their personal space.
class Sheep extends Critter:
	var goat := false
	var head: Node3D
	var legs: Array = []
	var vel := Vector3.ZERO
	var walk_t := 2.0
	var baa_t := 5.0
	var butt := 0.0
	var crowd := 0.0
	var bump_cd := 0.0

	func build() -> void:
		if goat:
			var c: Color = [Color("f2ece0"), Color("c9a77a"), Color("8a6a4a")].pick_random()
			Toon.ball(model, 0.42, c, Vector3(0, 0.82, 0), Vector3(0.85, 0.8, 1.45))
			head = Node3D.new()
			head.position = Vector3(0, 1.12, 0.62)
			model.add_child(head)
			Toon.ball(head, 0.2, c, Vector3(0, 0, 0.08), Vector3(0.85, 0.95, 1.3))
			Toon.ball(head, 0.07, Color("161018"), Vector3(0, -0.04, 0.34), Vector3(1.4, 0.8, 0.6), false)
			for sx in [-1.0, 1.0]:
				Toon.cyl(head, 0.015, 0.055, 0.34, Color("6b5a48"), Vector3(0.09 * sx, 0.24, -0.08), Vector3(-35, 0, 12 * sx), true, 6)
				Toon.box(head, Vector3(0.18, 0.05, 0.08), c.darkened(0.1), Vector3(0.2 * sx, 0.05, -0.02), Vector3(0, 0, -25 * sx), false)
				preload("res://scripts/char_models.gd").critter_eye(head, Vector3(0.12 * sx, 0.07, 0.22), Vector3(0, 0, 0.08), 0.18, 0.05)
			Toon.cyl(head, 0.01, 0.05, 0.18, c.darkened(0.25), Vector3(0, -0.24, 0.2), Vector3.ZERO, false, 5)
		else:
			var wool := Color("fbf8f2")
			for o in [Vector3(0, 0.85, 0), Vector3(0, 0.95, 0.32), Vector3(0, 0.92, -0.32), Vector3(0.22, 0.8, 0), Vector3(-0.22, 0.8, 0)]:
				Toon.ball(model, 0.36, wool, o, Vector3(1.0, 0.95, 1.0))
			head = Node3D.new()
			head.position = Vector3(0, 1.0, 0.72)
			model.add_child(head)
			Toon.ball(head, 0.19, Color("2b2233"), Vector3(0, 0, 0.06), Vector3(0.85, 0.95, 1.25))
			Toon.ball(head, 0.16, wool, Vector3(0, 0.14, -0.02))
			for sx in [-1.0, 1.0]:
				Toon.box(head, Vector3(0.2, 0.06, 0.1), Color("2b2233"), Vector3(0.2 * sx, 0.04, -0.02), Vector3(0, 0, -25 * sx), false)
				preload("res://scripts/char_models.gd").critter_eye(head, Vector3(0.1 * sx, 0.06, 0.22), Vector3(0, 0, 0.06), 0.17, 0.05, Color("8a6a2a"))
		for x in [-0.2, 0.2]:
			for z in [-0.35, 0.35]:
				var l := Toon.cyl(model, 0.06, 0.06, 0.55, Color("2b2233") if not goat else Color("6b5a48"), Vector3(x, 0.28, z), Vector3.ZERO, false, 6)
				legs.append(l)

	func reset() -> void:
		t = randf() * 10.0
		vel = Vector3.ZERO
		butt = 0.0
		crowd = 0.0
		rotation.y = randf() * TAU

	func _process(delta: float) -> void:
		t += delta
		bump_cd = maxf(0.0, bump_cd - delta)
		var d := pdist()
		var p = pl()
		baa_t -= delta
		if baa_t <= 0.0:
			baa_t = randf_range(6.0, 16.0)
			if d < 18.0:
				Sfx.play("baa", 0.18, -4.0 if d < 8.0 else -10.0)
		if goat and p != null:
			crowd = crowd + delta if d < 2.0 else maxf(0.0, crowd - delta)
			if crowd > 1.2 and bump_cd <= 0.0 and butt <= 0.0:
				butt = 0.6
				crowd = 0.0
			if butt > 0.0:
				butt -= delta
				var to_p := -away_from_player()
				face(to_p, delta, 14.0)
				head.rotation.x = 0.6
				if butt < 0.25 and bump_cd <= 0.0:
					bump_cd = 4.0
					_headbutt(p)
				return
		walk_t -= delta
		if walk_t <= 0.0:
			walk_t = randf_range(2.0, 5.0)
			if randf() < 0.4:
				var back := home - global_position
				back.y = 0.0
				vel = (Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) + back * 0.1).normalized() * 0.8
			else:
				vel = Vector3.ZERO
		if d < 2.4 and not goat:
			vel = away_from_player() * 1.6
			walk_t = 0.6
		if vel.length() > 0.05:
			var np := global_position + vel * delta
			var gy := ground(np.x, np.z, -100.0)
			if gy < 1.2 or absf(gy - global_position.y) > 0.6:
				vel = -vel
			else:
				global_position = Vector3(np.x, gy, np.z)
			face(vel, delta, 3.0)
			for i in legs.size():
				(legs[i] as Node3D).rotation.x = sin(t * 9.0 + i * PI * 0.5 + (PI if i % 3 == 0 else 0.0)) * 0.4
			head.rotation.x = lerpf(head.rotation.x, 0.0, delta * 4.0)
		else:
			for l in legs:
				(l as Node3D).rotation.x = 0.0
			# graze: head down, munch
			head.rotation.x = lerpf(head.rotation.x, 0.75 + sin(t * 6.0) * 0.08, delta * 3.0)

	func _headbutt(p) -> void:
		Sfx.play("baa", 0.1, 0.0)
		Fx.sparks(p.global_position + Vector3(0, 1.0, 0), Color("fff2a8"), 4)
		if p.in_boat or p.state != "normal" or not Game.can_act():
			return
		var dir: Vector3 = p.global_position - global_position
		dir.y = 0.0
		p.knock = dir.normalized() * 5.5
		p.velocity.y = 3.5
		p.state = "hurt"
		p.t_state = 0.12        # a short shove, no damage
		if randf() < 0.5:
			Game.hud.toast(["Bonk! The goat looks very pleased with itself.", "The goat headbutts you. Gently. Affectionately?", "Squall would call that 'a love tap'."].pick_random())


## Gull standing on a dock post; takes off when Wren gets close.
class Gull extends Critter:
	var wings: Array = []
	var flying := 0.0
	var fdir := Vector3.ZERO

	func build() -> void:
		Toon.ball(model, 0.2, Color("fbfbf8"), Vector3(0, 0.32, 0), Vector3(0.8, 0.8, 1.3))
		Toon.ball(model, 0.12, Color("fbfbf8"), Vector3(0, 0.5, 0.2))
		Toon.cyl(model, 0.0, 0.035, 0.14, Color("ffc93c"), Vector3(0, 0.49, 0.36), Vector3(90, 0, 0), false, 5)
		preload("res://scripts/char_models.gd").critter_eye(model, Vector3(0.07, 0.54, 0.3), Vector3(0, 0.5, 0.2), 0.12, 0.035)
		preload("res://scripts/char_models.gd").critter_eye(model, Vector3(-0.07, 0.54, 0.3), Vector3(0, 0.5, 0.2), 0.12, 0.035)
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.015, 0.015, 0.16, Color("ff9a3c"), Vector3(0.06 * sx, 0.08, 0), Vector3.ZERO, false, 4)
			var w := Node3D.new()
			w.position = Vector3(0.14 * sx, 0.36, -0.02)
			model.add_child(w)
			Toon.box(w, Vector3(0.5, 0.03, 0.22), Color("aeb6c4"), Vector3(0.24 * sx, 0, 0), Vector3.ZERO, true)
			Toon.box(w, Vector3(0.12, 0.031, 0.2), Color("2b2233"), Vector3(0.44 * sx, 0, 0), Vector3.ZERO, false)
			w.set_meta("sx", sx)
			w.rotation.z = -1.3 * sx
			wings.append(w)

	func reset() -> void:
		t = randf() * 10.0
		flying = 0.0
		rotation.y = randf() * TAU
		for w in wings:
			(w as Node3D).rotation.z = -1.3 * float(w.get_meta("sx"))

	func _process(delta: float) -> void:
		t += delta
		if flying > 0.0:
			flying += delta
			global_position += fdir * 8.0 * delta + Vector3(0, 3.2 * delta, 0)
			face(fdir, delta, 4.0)
			for w in wings:
				(w as Node3D).rotation.z = sin(t * 14.0) * 0.8 * float(w.get_meta("sx"))
			if flying > 7.0:
				done = true
			return
		model.rotation.y = sin(t * 0.7) * 0.6 if fmod(t, 5.0) < 2.5 else 0.0
		var p = pl()
		var r := 7.0 if p != null and p.in_boat else 4.5
		if pdist() < r:
			flying = 0.01
			fdir = (away_from_player() + Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4))).normalized()
			Sfx.play("chirp", 0.2, -4.0)


## Sea turtle paddling slowly near the shore.
class Turtle extends Critter:
	var flips: Array = []
	var ang := 0.0

	func build() -> void:
		Toon.ball(model, 0.55, Color("4f8f4a"), Vector3(0, 0.0, 0), Vector3(1.0, 0.42, 1.2))
		Toon.ball(model, 0.42, Color("7cbf5a"), Vector3(0, 0.08, 0), Vector3(1.0, 0.35, 1.15), false)
		Toon.ball(model, 0.18, Color("a8d68a"), Vector3(0, 0.02, 0.72), Vector3(0.9, 0.8, 1.1))
		preload("res://scripts/char_models.gd").critter_eye(model, Vector3(0.09, 0.08, 0.86), Vector3(0, 0.02, 0.72), 0.16, 0.04)
		preload("res://scripts/char_models.gd").critter_eye(model, Vector3(-0.09, 0.08, 0.86), Vector3(0, 0.02, 0.72), 0.16, 0.04)
		for sx in [-1.0, 1.0]:
			for z in [0.35, -0.4]:
				var f := Node3D.new()
				f.position = Vector3(0.5 * sx, -0.05, z)
				model.add_child(f)
				Toon.ball(f, 0.14, Color("a8d68a"), Vector3(0.14 * sx, 0, 0), Vector3(1.6, 0.3, 0.8 if z > 0 else 0.6), false)
				f.set_meta("sx", sx)
				flips.append(f)

	func reset() -> void:
		t = randf() * 10.0
		ang = randf() * TAU

	func _process(delta: float) -> void:
		t += delta
		ang += delta * 0.09
		var p := home + Vector3(cos(ang), 0, sin(ang)) * 6.0
		var tangent := Vector3(-sin(ang), 0, cos(ang))
		global_position = Vector3(p.x, Ocean.height_at(p.x, p.z) - 0.12 + sin(t * 1.1) * 0.05, p.z)
		rotation.y = atan2(tangent.x, tangent.z)
		for f in flips:
			(f as Node3D).rotation.y = sin(t * 2.0) * 0.6 * float(f.get_meta("sx"))


## Gullhaven's dog: trots after Wren for a few steps, then sits and wags.
class Dog extends Critter:
	var tail: Node3D
	var follow := 0.0
	var cd := 0.0
	var legs: Array = []

	func build() -> void:
		var c := Color("d99a5b")
		Toon.ball(model, 0.28, c, Vector3(0, 0.48, 0), Vector3(0.85, 0.8, 1.4))
		var head := Node3D.new()
		head.position = Vector3(0, 0.78, 0.4)
		model.add_child(head)
		Toon.ball(head, 0.2, c, Vector3.ZERO)
		Toon.ball(head, 0.11, Color("f4e2c8"), Vector3(0, -0.05, 0.17), Vector3(1.0, 0.8, 1.1), false)
		Toon.ball(head, 0.045, Color("161018"), Vector3(0, -0.0, 0.29), Vector3.ONE, false)
		for sx in [-1.0, 1.0]:
			preload("res://scripts/char_models.gd").critter_eye(head, Vector3(0.08 * sx, 0.07, 0.2), Vector3.ZERO, 0.2, 0.05)
			Toon.box(head, Vector3(0.09, 0.2, 0.05), c.darkened(0.3), Vector3(0.16 * sx, 0.06, -0.02), Vector3(0, 0, 20 * sx), false)
		for x in [-0.13, 0.13]:
			for z in [-0.25, 0.25]:
				legs.append(Toon.cyl(model, 0.05, 0.05, 0.36, c.darkened(0.1), Vector3(x, 0.18, z), Vector3.ZERO, false, 6))
		tail = Node3D.new()
		tail.position = Vector3(0, 0.6, -0.36)
		model.add_child(tail)
		Toon.cyl(tail, 0.02, 0.05, 0.3, c, Vector3(0, 0.12, -0.05), Vector3(-30, 0, 0), false, 5)
		Toon.box(model, Vector3(0.3, 0.05, 0.05), Color("e0453a"), Vector3(0, 0.66, 0.3), Vector3.ZERO, false)

	func _process(delta: float) -> void:
		t += delta
		cd = maxf(0.0, cd - delta)
		var p = pl()
		var d := pdist()
		var moving: bool = p != null and Vector2(p.velocity.x, p.velocity.z).length() > 1.0
		# living world: once Wren comes close he adopts her and tags along all over
		# Gullhaven (on foot), sitting whenever she stops; he waits at the dock
		var hc := Game.cell_center(0, 4)
		var on_isle: bool = p != null and not p.in_boat and Vector2(p.global_position.x - hc.x, p.global_position.z - hc.z).length() < 58.0
		if follow <= 0.0 and cd <= 0.0 and d < 7.0 and d > 2.0 and moving and on_isle:
			follow = 9999.0
			Sfx.play_at("woof", global_position, 0.1, -3.0)
		if follow > 0.0 and not on_isle:
			follow = 0.0
			cd = 3.0
		if follow > 0.0 and d > 30.0:
			follow = 0.0     # lost her (teleport / cutscene): trot back later
			cd = 6.0
		if follow > 0.0 and moving and randf() < delta * 0.05:
			Sfx.play_at("woof", global_position, 0.1, -5.0)
		tail.rotation.y = sin(t * (18.0 if d < 8.0 else 5.0)) * 0.7
		var chatting: bool = Game.hud != null and Game.hud.dialog_active
		if follow > 0.0 and p != null:
			var to_p: Vector3 = p.global_position - global_position
			to_p.y = 0.0
			if not chatting and to_p.length() > 2.2 and Vector2(global_position.x - hc.x, global_position.z - hc.z).length() < 58.0:
				var v := to_p.normalized() * minf(5.5 if to_p.length() < 9.0 else 8.0, to_p.length() * 1.5)
				var np := global_position + v * delta
				var gy := ground(np.x, np.z, -100.0)
				if gy > 1.2 and absf(gy - global_position.y) < 0.8:
					global_position = Vector3(np.x, gy, np.z)
				face(v, delta, 10.0)
				for i in legs.size():
					(legs[i] as Node3D).rotation.x = sin(t * 16.0 + (PI if i % 3 == 0 else 0.0)) * 0.6
				model.position.y = absf(sin(t * 16.0)) * 0.05
				model.rotation.x = 0.0
				return
			face(to_p, delta, 6.0)
		for l in legs:
			(l as Node3D).rotation.x = 0.0
		model.position.y = 0.0
		model.rotation.x = -0.18      # sitting


## A cat snoozing on a roof ridge. Zzz.
class Cat extends Critter:
	var zz: Label3D

	func build() -> void:
		var c := Color("4a4a5a")
		Toon.ball(model, 0.26, c, Vector3(0, 0.2, 0), Vector3(1.3, 0.6, 1.0))
		Toon.ball(model, 0.16, c, Vector3(0.28, 0.24, 0.1))
		for sx in [-1.0, 1.0]:
			Toon.cyl(model, 0.0, 0.06, 0.12, c, Vector3(0.28 + 0.07 * sx, 0.4, 0.1), Vector3(0, 0, -15 * sx), false, 4)
		Toon.box(model, Vector3(0.06, 0.012, 0.012), Color("161018"), Vector3(0.36, 0.27, 0.2), Vector3.ZERO, false)
		Toon.box(model, Vector3(0.06, 0.012, 0.012), Color("161018"), Vector3(0.24, 0.27, 0.23), Vector3.ZERO, false)
		Toon.capsule(model, 0.05, 0.5, c.lightened(0.1), Vector3(-0.1, 0.1, 0.25), Vector3(0, 0, 90))
		zz = Label3D.new()
		zz.text = "z z Z"
		zz.font_size = 48
		zz.outline_size = 10
		zz.modulate = Color("e8f0ff")
		zz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		zz.position = Vector3(0.4, 0.8, 0)
		zz.pixel_size = 0.006
		model.add_child(zz)

	func _process(delta: float) -> void:
		t += delta
		model.scale = Vector3(1.0, 1.0 + sin(t * 1.6) * 0.06, 1.0)
		var pd := pdist()
		zz.position.y = 0.8 + fmod(t * 0.3, 0.6)
		# fades out with distance like the NPC name tags (no pop at the edge)
		var near := clampf((22.0 - pd) / 8.0, 0.0, 1.0)
		zz.modulate.a = (1.0 - fmod(t * 0.3, 0.6) / 0.6) * near
		zz.outline_modulate.a = zz.modulate.a
		if randf() < delta * 0.1 and pd < 12.0:
			Sfx.play_at("purr", global_position, 0.08, -6.0)
		zz.visible = near > 0.0


# ====================================================================== sea

## A fish leaping out of the water in a little arc.
class Fish extends Node3D:
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var k := 0.0
	var dur := 0.9
	var h := 1.6

	func launch(pos: Vector3, yaw: float) -> void:
		var c: Color = [Color("ffb03b"), Color("c9d7e8"), Color("5ac8e6"), Color("ff7a8a")].pick_random()
		Toon.ball(self, 0.15, c, Vector3.ZERO, Vector3(0.6, 0.9, 1.5))
		Toon.box(self, Vector3(0.03, 0.22, 0.16), c.darkened(0.2), Vector3(0, 0, -0.26), Vector3(0, 0, 0), false)
		Toon.ball(self, 0.025, Color("161018"), Vector3(0.07, 0.04, 0.12), Vector3.ONE, false)
		Toon.ball(self, 0.025, Color("161018"), Vector3(-0.07, 0.04, 0.12), Vector3.ONE, false)
		var dir := Vector3(sin(yaw), 0, cos(yaw))
		a = Vector3(pos.x, Ocean.height_at(pos.x, pos.z) - 0.2, pos.z)
		b = a + dir * randf_range(2.0, 3.5)
		h = randf_range(1.0, 2.0)
		dur = 0.65 + h * 0.18
		global_position = a
		Fx.splash(a)
		Sfx.play("splash_small", 0.2, -8.0)

	func _process(delta: float) -> void:
		k += delta / dur
		if k >= 1.0:
			Fx.splash(b)
			Sfx.play("splash_small", 0.2, -9.0)
			queue_free()
			return
		var p := a.lerp(b, k)
		p.y += sin(k * PI) * h
		var d := b - a
		global_position = p
		rotation.y = atan2(d.x, d.z)
		rotation.x = -cos(k * PI) * 1.0
		rotation.z = sin(k * 12.0) * 0.3


## A dolphin that races alongside Old Rudder, arcing in and out of the waves.
class Dolphin extends Node3D:
	var side := 1.0
	var lane := 6.0
	var lead := 0.0
	var phase := 0.0
	var t := 0.0
	var life := 14.0
	var was_up := false
	var peel := 0.0

	func _ready() -> void:
		var c := Color("6f8fb0")
		Toon.ball(self, 0.45, c, Vector3.ZERO, Vector3(0.75, 0.7, 2.2))
		Toon.ball(self, 0.32, Color("dfe8f0"), Vector3(0, -0.14, 0.15), Vector3(0.8, 0.5, 2.0), false)
		Toon.cyl(self, 0.04, 0.09, 0.42, c, Vector3(0, 0.03, 1.08), Vector3(90, 0, 0), true, 8)
		Toon.add_mesh(self, Toon.prism_mesh(Vector3(0.08, 0.42, 0.5)), c.darkened(0.12), Vector3(0, 0.42, -0.1), Vector3(-20, 0, 0))
		Toon.box(self, Vector3(0.7, 0.05, 0.22), c.darkened(0.12), Vector3(0, 0, -1.0), Vector3.ZERO, true)
		for sx in [-1.0, 1.0]:
			Toon.ball(self, 0.04, Color("161018"), Vector3(0.22 * sx, 0.06, 0.62), Vector3.ONE, false)
			Toon.box(self, Vector3(0.35, 0.04, 0.16), c, Vector3(0.36 * sx, -0.2, 0.25), Vector3(0, 0, -25 * sx), false)

	func _process(delta: float) -> void:
		t += delta
		life -= delta
		var boat = Game.boat
		var p = Game.player
		if boat == null or p == null or not p.in_boat:
			life = minf(life, 1.0)
		if life <= 0.0:
			queue_free()
			return
		if boat == null:
			return
		var fwd := Vector3(sin(boat.rotation.y), 0, cos(boat.rotation.y))
		var right := fwd.cross(Vector3.UP)
		if life < 2.5:
			peel += delta * 6.0
		var spd: float = maxf(absf(boat.speed), 6.0)
		var tgt: Vector3 = boat.global_position + right * side * (lane + peel) + fwd * (lead + sin(t * 0.6 + phase) * 1.2 - peel * 0.5)
		var cur := global_position
		var np := Vector3(cur.x, 0, cur.z).lerp(Vector3(tgt.x, 0, tgt.z), minf(1.0, delta * 3.0))
		if t < 0.05:
			np = Vector3(tgt.x, 0, tgt.z) - fwd * 8.0
		var arc := sin((t + phase) * TAU / 1.7)
		var y := Ocean.height_at(np.x, np.z) - 0.9 + maxf(0.0, arc) * 1.9
		var up := arc > 0.0
		if up != was_up:
			Fx.splash(Vector3(np.x, 0, np.z))
			if up:
				Sfx.play("splash_small", 0.2, -7.0)
				if randf() < 0.35:
					Sfx.play_at("dolphin", global_position, 0.12, -5.0)
		was_up = up
		global_position = Vector3(np.x, y, np.z)
		rotation.y = atan2(fwd.x, fwd.z)
		rotation.x = -cos((t + phase) * TAU / 1.7) * 0.55 if up else 0.4
		var _s := spd


## Far-off whale: a hump rolls up, a spout puffs, the tail waves goodbye.
class Whale extends Node3D:
	var t := 0.0
	var body: Node3D
	var tail: Node3D
	var spouted := false

	func _ready() -> void:
		body = Node3D.new()
		add_child(body)
		Toon.ball(body, 3.0, Color("3d5f8a"), Vector3.ZERO, Vector3(1.0, 0.55, 2.4))
		Toon.ball(body, 2.2, Color("c9d7e8"), Vector3(0, -0.8, 0.5), Vector3(1.0, 0.4, 2.2), false)
		tail = Node3D.new()
		add_child(tail)
		Toon.box(tail, Vector3(4.0, 0.3, 1.4), Color("3d5f8a"), Vector3(0, 1.4, 0), Vector3.ZERO, true)
		Toon.box(tail, Vector3(0.8, 2.0, 0.6), Color("3d5f8a"), Vector3(0, 0.3, 0), Vector3.ZERO, true)
		tail.position = Vector3(0, -4.0, -6.5)
		body.position.y = -3.0

	func _process(delta: float) -> void:
		t += delta
		if t < 3.0:
			body.position.y = lerpf(-3.0, -0.9, t / 3.0)
		elif t < 6.0:
			if not spouted:
				spouted = true
				Sfx.play("splash", 0.1, -16.0)
				Sfx.play("whale", 0.06, -12.0)
			if fmod(t, 0.08) < delta:
				var pf = Fx.Puff.new()
				Game.main.add_child(pf)
				pf.global_position = global_position + Vector3(randf_range(-0.3, 0.3), 1.0, 2.2)
				pf.vel = Vector3(randf_range(-1, 1), randf_range(9, 13), randf_range(-1, 1))
				pf.gravity = 9.0
				pf.grow = true
				pf.setup(Fx.puff_mesh(), Color(1, 1, 1), randf_range(0.9, 1.4), 1.4)
		elif t < 9.0:
			body.position.y = lerpf(-0.9, -4.0, (t - 6.0) / 3.0)
			tail.position.y = lerpf(-4.0, 0.2, clampf((t - 6.5) / 1.5, 0.0, 1.0))
		elif t < 12.0:
			tail.position.y = lerpf(0.2, -4.5, (t - 9.0) / 3.0)
			tail.rotation.x = (t - 9.0) * 0.3
		else:
			queue_free()


## A loose V of gulls crossing the sky.
class Flock extends Node3D:
	var dir := Vector3.FORWARD
	var t := 0.0
	var birds: Array = []

	func _ready() -> void:
		var n := randi_range(4, 7)
		for i in n:
			var b := Node3D.new()
			add_child(b)
			var row := (i + 1) / 2
			var sx := 1.0 if i % 2 == 0 else -1.0
			b.position = Vector3(sx * row * 1.8, randf_range(-0.4, 0.4), -row * 1.6) if i > 0 else Vector3.ZERO
			Toon.ball(b, 0.22, Color("fbfbf8"), Vector3.ZERO, Vector3(0.7, 0.7, 1.5), false)
			for s in [-1.0, 1.0]:
				var w := Node3D.new()
				b.add_child(w)
				Toon.box(w, Vector3(0.9, 0.04, 0.3), Color("dfe3ea"), Vector3(0.45 * s, 0, 0), Vector3.ZERO, false)
				w.set_meta("sx", s)
			birds.append(b)

	func _process(delta: float) -> void:
		t += delta
		if t > 22.0:
			queue_free()
			return
		global_position += dir * 7.5 * delta
		rotation.y = atan2(dir.x, dir.z)
		for i in birds.size():
			var b: Node3D = birds[i]
			b.position.y += sin(t * 1.3 + i) * 0.004
			for w in b.get_children():
				if w.has_meta("sx"):
					(w as Node3D).rotation.z = sin(t * 6.0 + i * 0.7) * 0.55 * float(w.get_meta("sx"))


# ====================================================================== living world

## A little cloud of bees bobbing round a hive or a flower patch (day). Two
## MultiMeshes (striped bodies + wing flickers) = 2 draw calls per swarm.
class Bees extends Critter:
	var body_mm: MultiMesh
	var wing_mm: MultiMesh
	var seeds: Array = []
	var buzz: Node3D
	const N := 8

	func build() -> void:
		body_mm = MultiMesh.new()
		body_mm.transform_format = MultiMesh.TRANSFORM_3D
		body_mm.mesh = Toon.sphere_mesh(0.09, -1.0, 6, 4)
		body_mm.instance_count = N
		wing_mm = MultiMesh.new()
		wing_mm.transform_format = MultiMesh.TRANSFORM_3D
		wing_mm.mesh = Toon.box_mesh(Vector3(0.16, 0.01, 0.07))
		wing_mm.instance_count = N
		for i in N:
			seeds.append(Vector3(randf() * TAU, randf_range(0.5, 1.6), randf_range(0.6, 2.2)))
		var bm := Toon.mat(Color("ffc21a"), false)
		var wm := Toon.mat(Color("f4fbff"), false)
		for pair in [[body_mm, bm], [wing_mm, wm]]:
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = pair[0]
			mi.material_override = pair[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-3, -0.5, -3), Vector3(6, 3, 6))
			model.add_child(mi)
		# the buzz loop rides ambience_world's emitter groups (living_sfx.gd)
		buzz = Node3D.new()
		buzz.position.y = 1.0
		buzz.add_to_group("audio_bees")
		model.add_child(buzz)

	func _process(delta: float) -> void:
		t += delta
		var scare := 1.0 if pdist() < 1.8 else 0.0
		for i in N:
			var s: Vector3 = seeds[i]
			var k := t * (1.1 + i * 0.07) + s.x
			var p := Vector3(cos(k) * s.z + sin(k * 3.3) * 0.25, s.y + sin(k * 2.7 + i) * 0.25 + scare * 0.8, sin(k * 1.3) * s.z)
			var yaw := k + PI * 0.5
			var b := Basis(Vector3.UP, yaw)
			body_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(0.8, 0.8, 1.4)), p))
			var flap := 0.6 + 0.4 * sin(t * 60.0 + i)
			wing_mm.set_instance_transform(i, Transform3D(b * Basis().scaled(Vector3(flap, 1.0, 1.0)), p + Vector3(0, 0.06, 0)))


## Gulls wheeling in slow circles over a harbour (dawn to dusk), crying now
## and then. Bodies + wings are 2 MultiMeshes (2 draw calls for the flock).
class GullWheel extends Critter:
	var body_mm: MultiMesh
	var wing_mm: MultiMesh
	var seeds: Array = []
	var cry := 4.0
	const N := 7

	func build() -> void:
		body_mm = MultiMesh.new()
		body_mm.transform_format = MultiMesh.TRANSFORM_3D
		body_mm.mesh = Toon.sphere_mesh(0.22, -1.0, 8, 4)
		body_mm.instance_count = N
		wing_mm = MultiMesh.new()
		wing_mm.transform_format = MultiMesh.TRANSFORM_3D
		wing_mm.mesh = Toon.box_mesh(Vector3(0.9, 0.04, 0.3))
		wing_mm.instance_count = N * 2
		for i in N:
			# radius, height, speed (signed: some wheel the other way), phase
			seeds.append(Vector4(randf_range(7.0, 16.0), randf_range(9.0, 17.0), randf_range(0.18, 0.32) * (1.0 if i % 3 else -1.0), randf() * TAU))
		var pairs := [[body_mm, Toon.mat(Color("fbfbf8"), false)], [wing_mm, Toon.mat(Color("dfe3ea"), false)]]
		for pair in pairs:
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = pair[0]
			mi.material_override = pair[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.custom_aabb = AABB(Vector3(-20, 0, -20), Vector3(40, 24, 40))
			model.add_child(mi)

	func reset() -> void:
		t = randf() * 30.0

	func _process(delta: float) -> void:
		t += delta
		for i in N:
			var s: Vector4 = seeds[i]
			var a := s.w + t * s.z
			var r := s.x + sin(t * 0.2 + i) * 2.0
			var p := Vector3(cos(a) * r, s.y + sin(t * 0.5 + i * 1.7) * 1.2, sin(a) * r)
			# fly along the tangent, banking into the turn
			var tang := Vector3(-sin(a), 0, cos(a)) * signf(s.z)
			var yaw := atan2(tang.x, tang.z)
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -0.35 * signf(s.z))
			body_mm.set_instance_transform(i, Transform3D(b.scaled(Vector3(0.7, 0.7, 1.5)), p))
			var glide := fmod(t * 0.4 + i * 0.37, 1.0) < 0.6
			var flap := 0.12 if glide else sin(t * 7.0 + i) * 0.55
			for sx in [-1.0, 1.0]:
				var wb := b * Basis(Vector3.BACK, flap * sx)
				var off: Vector3 = wb * Vector3(0.45 * sx, 0.02, 0.0)
				wing_mm.set_instance_transform(i * 2 + (0 if sx < 0.0 else 1), Transform3D(wb, p + off))
		cry -= delta
		if cry <= 0.0:
			cry = randf_range(5.0, 11.0)
			if pdist() < 45.0:
				Sfx.play_at("gull", global_position + Vector3(0, 12, 0), 0.15, -6.0)


## A harbour spot where fish leap now and then while Wren is about on foot
## (sailing has its own fish around the boat).
class FishSpot extends Critter:
	var cd := 2.0

	func _process(delta: float) -> void:
		cd -= delta
		if cd > 0.0:
			return
		cd = randf_range(3.0, 7.0)
		var p = pl()
		if p == null or p.in_boat or pdist() > 40.0:
			return
		var a := randf() * TAU
		var pos := global_position + Vector3(cos(a), 0, sin(a)) * randf_range(4.0, 14.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, 30, pos.z), Vector3(pos.x, -1.0, pos.z), 1)
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return
		var f := Fish.new()
		get_parent().add_child(f)
		f.launch(pos, randf() * TAU)
