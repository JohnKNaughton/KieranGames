extends RefCounted
## The rooftop route graph for Windmere's parkour town. Nodes are the standable
## surfaces windmere_parkour.gd records (pk.plats); edges follow the player's
## real jump envelope (player.gd: a jump rises 1.74 m, a running jump crosses
## ~3-5 m, drops are free, every static wall is climbable with stamina).
## Used by the tests (reachability) and by the Sky Road Dash (its ring route).

const City = preload("res://scripts/windmere_city.gd")

const UP_JUMP := 1.45          # rise a plain running jump clears with margin
const GAP_JUMP := 3.2          # gap a running jump clears (sprint gives ~5 m)
const GAP_DROP := 4.5          # gap when dropping down (more air time)
const CLIMB_GAP := 2.6         # jump across and grab the wall
const CLIMB_UP := 14.0         # stamina allows ~20 m; keep it modest
const BOUNCE_RISE := 5.8       # awning launch (18 m/s) ~ 6.2 m
## the "easy" envelope the Sky Road Dash keeps to
const EASY_UP := 1.42
const EASY_GAP := 2.4


## distance in xz from point q to plat rect (0 inside)
static func to_rect(q: Vector3, pl: Dictionary) -> float:
	var c: Vector3 = pl["top"]
	var yaw: float = pl["yaw"]
	var hv: Vector2 = pl["half"]
	var d := q - c
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	var dx := maxf(0.0, absf(d.dot(ax)) - hv.x)
	var dz := maxf(0.0, absf(d.dot(az)) - hv.y)
	return Vector2(dx, dz).length()


static func _pts(pl: Dictionary) -> Array:
	var c: Vector3 = pl["top"]
	var yaw: float = pl["yaw"]
	var hv: Vector2 = pl["half"]
	var ax := Vector3(cos(yaw), 0, -sin(yaw)) * hv.x
	var az := Vector3(sin(yaw), 0, cos(yaw)) * hv.y
	return [c, c + ax + az, c - ax + az, c + ax - az, c - ax - az, c + ax, c - ax, c + az, c - az]


## edge-to-edge gap between two plat rects (sampled corners, edges, centres)
static func gap(a: Dictionary, b: Dictionary) -> float:
	var best := INF
	for q in _pts(b):
		best = minf(best, to_rect(q, a))
	for q in _pts(a):
		best = minf(best, to_rect(q, b))
	return best


static func ward_of(p: Vector3) -> int:
	var r := Vector2(p.x - City.CC.x, p.z - City.CC.z).length()
	for k in range(3, -1, -1):
		if r <= City.rim(k) - 0.5:
			return k
	return 0


static func _grid(plats: Array) -> Dictionary:
	var grid := {}
	for i in plats.size():
		var c: Vector3 = plats[i]["top"]
		var key := Vector2i(floori(c.x / 12.0), floori(c.z / 12.0))
		if not grid.has(key):
			grid[key] = []
		(grid[key] as Array).append(i)
	return grid


## Can you get from plat a to plat b? mode: "easy", "jump", "climb"
static func edge(a: Dictionary, b: Dictionary, mode: String) -> bool:
	var dy: float = (b["top"] as Vector3).y - (a["top"] as Vector3).y
	var g := gap(a, b)
	# the eaves and ridge of one tiled roof: walk up the slope
	if a["kind"] == "gable" and b["kind"] == "gable" and g < 2.6 and absf(dy) < 3.5:
		return true
	if mode == "easy":
		# no long run-up on a small platform: keep those hops short
		if (a["kind"] == "scaffold" or a["kind"] == "ledge" or a["kind"] == "balcony") and g > 1.5:
			return false
		return (dy <= EASY_UP and g <= EASY_GAP) or (dy <= 0.0 and dy > -6.0 and g <= 3.0)
	if (dy <= UP_JUMP and g <= GAP_JUMP) or (dy <= 0.0 and g <= GAP_DROP + minf(-dy, 6.0) * 0.4):
		return true
	return mode == "climb" and dy <= CLIMB_UP and g <= CLIMB_GAP


## Can you get from the street of ward k onto plat pl?
static func from_street(pk, k: int, pl: Dictionary, mode: String) -> bool:
	if ward_of(pl["top"]) != k and pl["kind"] != "step":
		return false
	var gy := City.top_y(k)
	var dy: float = (pl["top"] as Vector3).y - gy
	if dy <= (EASY_UP + 0.3 if mode == "easy" else UP_JUMP + 0.3):
		return true
	for bo in pk.bouncers:
		var bc: Vector3 = bo["c"]
		if absf(bc.y - gy) < 5.0 and dy <= bc.y - gy + BOUNCE_RISE and to_rect(bc, pl) < 3.4 and float(bo["v"]) >= 17.0:
			return true
	return mode == "climb" and dy <= CLIMB_UP


## BFS over the plats from the given streets. Node -1-k = the street of ward k.
## Returns {node: parent}.
static func reach(pk, mode: String, streets: Array, drop_to_street: bool = true) -> Dictionary:
	var plats: Array = pk.plats
	var n := plats.size()
	var seen := {}
	var queue: Array = []
	for k in streets:
		seen[-1 - int(k)] = -99
		queue.append(-1 - int(k))
	var grid := _grid(plats)
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		if cur < 0:
			var k := -1 - cur
			for i in n:
				if not seen.has(i) and from_street(pk, k, plats[i], mode):
					seen[i] = cur
					queue.append(i)
			continue
		var a: Dictionary = plats[cur]
		var ac: Vector3 = a["top"]
		var kd := ward_of(ac)
		if drop_to_street and not seen.has(-1 - kd):
			seen[-1 - kd] = cur
			queue.append(-1 - kd)
		var key0 := Vector2i(floori(ac.x / 12.0), floori(ac.z / 12.0))
		for gx in range(-1, 2):
			for gz in range(-1, 2):
				for j in grid.get(Vector2i(key0.x + gx, key0.y + gz), []):
					if not seen.has(j) and edge(a, plats[j], mode):
						seen[j] = cur
						queue.append(j)
	return seen


## The rooftop route from the street of ward 0 near `near` to the summit
## (Dijkstra on walking distance, easy edges only; you may run along the
## Market Ward street to the first roof, never touch the ground after that).
## Returns a list of plat indices.
static func summit_route(pk, near: Vector3) -> Array:
	var plats: Array = pk.plats
	var n := plats.size()
	var cost := PackedFloat32Array()
	cost.resize(n)
	cost.fill(INF)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var done := PackedByteArray()
	done.resize(n)
	for i in n:
		var pl: Dictionary = plats[i]
		if from_street(pk, 0, pl, "easy"):
			var tp: Vector3 = pl["top"]
			cost[i] = Vector2(tp.x - near.x, tp.z - near.z).length() * 1.3   # street running counts a bit more
	var grid := _grid(plats)
	var goal := -1
	while true:
		var cur := -1
		var best := INF
		for i in n:
			if done[i] == 0 and cost[i] < best:
				best = cost[i]
				cur = i
		if cur < 0:
			break
		done[cur] = 1
		var a: Dictionary = plats[cur]
		if a["kind"] == "step" and int(a["k"]) == 3:
			goal = cur
			break
		var ac: Vector3 = a["top"]
		var key0 := Vector2i(floori(ac.x / 12.0), floori(ac.z / 12.0))
		for gx in range(-1, 2):
			for gz in range(-1, 2):
				for j in grid.get(Vector2i(key0.x + gx, key0.y + gz), []):
					if done[j] == 1:
						continue
					var nc := best + ac.distance_to(plats[j]["top"]) + 1.0
					if nc < cost[j] and edge(a, plats[j], "easy"):
						cost[j] = nc
						parent[j] = cur
	if goal < 0:
		return []
	var path: Array = []
	var at := goal
	while at >= 0:
		path.push_front(at)
		at = parent[at]
	return path
