extends RefCounted
## Open-sea dressing between the islands: lonely rock outcrops (some with a
## grassy tuft and a perched gull-white streak) and bobbing red/white buoys
## that mark island approaches. All MultiMesh: a handful of draw calls total.

const GfxMesh = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")
const LandIsles = preload("res://scripts/land_isles.gd")

static var _bob_mat: ShaderMaterial


static func build(world: Node3D, isles: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	_rocks(world, rng)
	_buoys(world, isles, rng)
	_landmarks(world)


## Staged boot (world_islands.gd): the rocks and landmarks before the title,
## the buoys once every island exists. Same layout as build().
static func build_early(world: Node3D) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	_rocks(world, rng)
	_landmarks(world)
	return rng


static func build_late(world: Node3D, isles: Array, rng: RandomNumberGenerator) -> void:
	_buoys(world, isles, rng)


## Six climbable beacons at cell corners away from the hub: arches, twin
## spires and tall stacks, so open water has things to steer by.
static func _landmarks(world: Node3D) -> void:
	var picks := [[Vector2i(0, 1), "arch"], [Vector2i(3, 0), "teeth"], [Vector2i(3, 1), "stack"], [Vector2i(2, 3), "arch"], [Vector2i(1, 0), "stack"], [Vector2i(0, 3), "teeth"]]
	var i := 0
	for pk in picks:
		var c: Vector2i = pk[0]
		var p := Vector3((c.x - 2) * Game.CELL + Game.CELL * 0.5, 0.0, (c.y - 2) * Game.CELL + Game.CELL * 0.5)
		var n := Node3D.new()
		n.name = "SeaLandmark%d" % i
		world.add_child(n)
		n.global_position = p
		LandIsles.sea_landmark(n, str(pk[1]), 4242 + i * 17)
		i += 1


static var _side_spots: Array = []


## Open-sea spots other scripts already use (side_content.gd *_POS consts).
static func _side() -> Array:
	if _side_spots.is_empty() and ResourceLoader.exists("res://scripts/side_content.gd"):
		var sc: Script = load("res://scripts/side_content.gd")
		var cm := sc.get_script_constant_map()
		for k in cm:
			if str(k).ends_with("_POS") and cm[k] is Vector3:
				_side_spots.append(cm[k])
		_side_spots.append(Vector3(1e6, 0, 1e6))   # non-empty marker
	return _side_spots


static func _clear_of_islands(p: Vector3) -> bool:
	for q in _side():
		if Vector2(p.x - q.x, p.z - q.z).length() < 70.0:
			return false
	var cell := Game.cell_of(p)
	var c := Game.cell_center(cell.x, cell.y)
	var kind: String = Game.island_kinds.get(cell, "small")
	var min_d := 110.0 if kind == "small" else (175.0 if kind == "hub" or kind == "cats" else 140.0)   # cats: the big two-sided island (cats_island.gd)
	return Vector2(p.x - c.x, p.z - c.z).length() > min_d


static func _rock_mesh(seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var b := GfxMesh.begin()
	var grey := Color("9a93a0")
	GfxMesh.add(b, Toon.sphere_mesh(1.0, 1.5, 7, 4), GfxMesh.xf(Vector3(0, 0.1, 0), Vector3(0, rng.randf() * 360.0, rng.randf_range(-12, 12)), Vector3(1.3, 1.25, 1.0)), grey)
	for i in 3:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.45, 0.75)
		GfxMesh.add(b, Toon.sphere_mesh(1.0, 1.4, 6, 3), GfxMesh.xf(Vector3(cos(a) * 1.1, -0.1, sin(a) * 1.0), Vector3(0, rng.randf() * 360.0, 0), Vector3(s * 1.2, s, s)), grey.darkened(0.08 * i))
	# grassy tuft on top and a bird-white streak
	GfxMesh.add(b, Toon.sphere_mesh(0.55, 0.35, 6, 3), GfxMesh.xf(Vector3(0.1, 0.98, 0)), Color("5fb348"))
	GfxMesh.add(b, Toon.box_mesh(Vector3(0.35, 0.6, 0.06)), GfxMesh.xf(Vector3(0.6, 0.55, 0.75), Vector3(0, 40, 0)), Color("f4f1ea"))
	return GfxMesh.commit(b)


static func _rocks(world: Node3D, rng: RandomNumberGenerator) -> void:
	var xfs: Array = []
	var body := StaticBody3D.new()
	body.name = "SeaRocks"
	body.set_meta("grassy", false)
	var tries := 0
	while xfs.size() < 54 and tries < 3000:
		tries += 1
		var p := Vector3(rng.randf_range(-780, 780), 0, rng.randf_range(-780, 780))
		if not _clear_of_islands(p):
			continue
		# outcrops come in little clusters
		var n := rng.randi_range(1, 3)
		for k in n:
			var q := p + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)) * (0.0 if k == 0 else 1.0)
			var s := rng.randf_range(1.6, 3.4) * (1.0 if k == 0 else 0.6)
			var t := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.4), s)), Vector3(q.x, Game.WATER_Y - 0.4 * s, q.z))
			xfs.append(t)
			var cs := CollisionShape3D.new()
			var sh := SphereShape3D.new()
			sh.radius = s * 1.15
			cs.shape = sh
			cs.position = t.origin
			body.add_child(cs)
	world.add_child(body)
	var variants := 3
	for v in variants:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(1000 + v)
		var mine: Array = []
		for i in xfs.size():
			if i % variants == v:
				mine.append(xfs[i])
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, mine[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = GfxMesh.vmat(true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)


# ------------------------------------------------------------------ buoys

static func bob_mat() -> ShaderMaterial:
	if _bob_mat == null:
		_bob_mat = ShaderMaterial.new()
		_bob_mat.shader = load("res://scripts/gfx_bob.gdshader")
		var ink := ShaderMaterial.new()
		ink.shader = load("res://scripts/gfx_bob_ink.gdshader")
		_bob_mat.next_pass = ink
		# ride the shared ocean swell (ocean.gd feeds both passes)
		var Ocean = load("res://scripts/ocean.gd")
		Ocean.register(_bob_mat)
		Ocean.register(ink)
	return _bob_mat


static func _buoy_mesh() -> ArrayMesh:
	var b := GfxMesh.begin()
	var red := Color("e0453a")
	var white := Color("fbf6ea")
	GfxMesh.add(b, Toon.cyl_mesh(0.75, 0.95, 0.7, 10), GfxMesh.xf(Vector3(0, 0.1, 0)), red)
	GfxMesh.add(b, Toon.cyl_mesh(0.42, 0.62, 0.7, 10), GfxMesh.xf(Vector3(0, 0.8, 0)), white)
	GfxMesh.add(b, Toon.cyl_mesh(0.28, 0.42, 0.6, 10), GfxMesh.xf(Vector3(0, 1.45, 0)), red)
	GfxMesh.add(b, Toon.cyl_mesh(0.06, 0.06, 0.7, 6), GfxMesh.xf(Vector3(0, 2.05, 0)), Color("4a4458"))
	GfxMesh.add(b, Toon.sphere_mesh(0.2, -1.0, 8, 4), GfxMesh.xf(Vector3(0, 2.45, 0)), Color("ffd23f"))
	return GfxMesh.commit(b)


static func _buoys(world: Node3D, isles: Array, rng: RandomNumberGenerator) -> void:
	var xfs: Array = []
	for e in isles:
		var n: Node3D = e[1]
		var r: float = e[2]
		var a := rng.randf() * TAU
		for k in 2:
			var aa := a + k * 0.32
			var p := n.global_position + Vector3(cos(aa), 0, sin(aa)) * (r + 38.0)
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, Game.WATER_Y - 0.15, p.z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _buoy_mesh()
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = bob_mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(mi)
