extends RefCounted
## Pause menu > System > "Reset island": the universal way out of anything stuck.
## Game.reset_island() saves, moves the save to Old Rudder's deck on open water
## just off the nearest island, then reloads that run (the Load Runs path). The
## whole world is rebuilt, so stuck cutscenes, minigames, locks and cameras go.

const Edge = preload("res://scripts/leviathan_edge.gd")
const HULL := 9.0        # clear radius the boat needs
const STEP := 4.0
const WHIRL := preload("res://scripts/dungeon_orrery.gd").WHIRL
const WHIRL_CLEAR := 40.0


## [boat position, heading away from the island]. `from` is where Wren is.
static func spot(from: Vector3, space: PhysicsDirectSpaceState3D) -> Array:
	var c := from if from.is_finite() else Vector3.ZERO
	var r := 60.0
	var best := INF
	for nm in Game.island_spots:
		var sp: Array = Game.island_spots[nm]
		var d: float = Vector2(c.x - sp[0].x, c.z - sp[0].z).length() - float(sp[1])
		if d < best:
			best = d
			r = float(sp[1])
	if best < INF:
		for nm in Game.island_spots:
			var sp: Array = Game.island_spots[nm]
			if is_equal_approx(Vector2(c.x - sp[0].x, c.z - sp[0].z).length() - float(sp[1]), best):
				c = sp[0]
				r = float(sp[1])
				break
	var base := atan2(from.x - c.x, from.z - c.z) if from.is_finite() else 0.0
	for k in 16:
		# the side Wren is on first, then further and further round
		var a := base + ceilf(k / 2.0) * (TAU / 16.0) * (1.0 if k % 2 == 0 else -1.0)
		var dir := Vector3(sin(a), 0.0, cos(a))
		var at := _along(c, dir, r, space)
		if at.is_finite():
			return [at, atan2(dir.x, dir.z)]
	var mz: float = Edge.mid_z(c)
	return [Edge.pick_landing(RandomNumberGenerator.new(), space, mz), base]


## Walk in from well offshore: the last clear water before the island (so never
## a pond or lagoon inside it). Open sea further out if the near ring is busy.
static func _along(c: Vector3, dir: Vector3, r: float, space: PhysicsDirectSpaceState3D) -> Vector3:
	var d := r + 40.0
	while not clear(c + dir * d, space):
		d += STEP
		if d > r + 160.0:
			return Vector3.INF
	while d > 24.0 and clear(c + dir * (d - STEP), space):
		d -= STEP
	var p := c + dir * d
	return Vector3(p.x, 0.0, p.z)


static func clear(p: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if Vector2(p.x - WHIRL.x, p.z - WHIRL.z).length() < WHIRL_CLEAR:   # not in the Orrery's whirlpool
		return false
	if Edge.outside(p) or not Edge.water_at(space, p):
		return false
	for k in 12:
		var a := k * TAU / 12.0
		if not Edge.water_at(space, p + Vector3(cos(a), 0.0, sin(a)) * HULL):
			return false
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = HULL
	cyl.height = 6.0
	q.shape = cyl
	q.transform = Transform3D(Basis(), Vector3(p.x, 0.0, p.z))
	q.collision_mask = 1
	var ex: Array[RID] = []
	for n in [Game.player, Game.boat]:
		if n != null and is_instance_valid(n) and n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	return space.intersect_shape(q, 1).is_empty()
