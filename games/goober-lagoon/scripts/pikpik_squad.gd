extends Node3D
## Pikpik Island: every Pikpik in the game (CORE, agent P). Units are plain
## objects: no nodes, no physics bodies, drawn by MultiMesh (about 14 draws for
## 60). They steer at 15 Hz (staggered), walk on a cached 1 m grid of the
## island's walkable() (class Nav: straight line if clear, else A*), and can
## never step onto a cell that isn't walkable for their type, so never the sea.
##
## Contract: spawn / sprout / count / population / units_near / lose / knock,
## signal task_done. pikpik_mode.gd drives the captains (class Captain).

signal task_done(task)
signal changed                       # counts changed (HUD, Pods)

const Models = preload("res://scripts/pikpik_models.gd")
const Fx = preload("res://scripts/fx.gd")

const TYPES := ["toasty", "soggy", "zippy"]
const CAP := 60                      # most Pikpiks out of their Pods at once
const POP_MAX := 60                  # most there can ever be of one type
const DRAW_MAX := 100                # units drawn per type (sprouts are extra)
const WAKE := 170.0                  # m from Wren: further away everything sleeps
const SPEED := 8.6
const SPEED_FAR := 11.5
const GRAV := 26.0
## Highest a throw rises above the captain's feet. Only Zippies clear a 2.6 m ledge.
const APEX := {"toasty": 1.9, "soggy": 1.9, "zippy": 4.6}
const HOP_HOME_T := 3.0              # no way to the captain for this long: ask island.rescue_point
const FIND_R := 4.5                  # a landed Pikpik looks this far for something to do
const JOIN_R := 2.4
const PANIC_T := 2.0


## One Pikpik. Foes and tasks may READ pos / type / state / task.
class Unit extends RefCounted:
	var type := "toasty"
	var pos := Vector3.ZERO          # world, at the feet
	var vel := Vector3.ZERO
	var state := "idle"              # idle | follow | thrown | go | work | carry | knocked | panic | sprout | seed
	var captain = null               # the Captain it follows / last followed
	var task: Node3D = null
	var slot := -1
	var t := 0.0                     # time in this state
	var yaw := 0.0
	var want := Vector3.ZERO         # wanted velocity (flat)
	var think := 0.0
	var path := PackedVector3Array()
	var path_i := 0
	var direct := true
	var noway := 0.0                 # seconds without any way to the goal
	var path_at := Vector3.INF       # goal the path was made for
	var ph := 0.0                    # walk phase
	var sq := 0.0                    # squash & stretch
	var hop := 0.0                   # little joy hop, seconds left
	var hop_y := 0.0
	var moved := 0.0                 # smoothed speed (animation)
	var home := Vector3.INF          # idle: a spot to stroll to (dismiss)
	var from := Vector3.ZERO         # thrown from / seed start
	var to := Vector3.ZERO           # thrown / seed target
	var join = null                  # thrown: the captain to follow on landing
	var hurt := ""                   # panic: fire | water | shock
	var safe := 0.0                  # no hazard can touch it for this long
	var rest := false                # seed: goes back INTO the Pod instead of sprouting
	var blink := 0.0
	var seed := 0.0
	var rank := -1                   # its place in the crowd
	var settled := false
	var retry := 0.0                 # no new path before this time
	var lost := false                # the last search found no way
	var bub := false                 # thrown: floating home in a bubble


## Somebody with a whistle: Wren or a co-op helper.
class Captain extends RefCounted:
	var node: Node3D
	var helper := false
	var num := 1
	var col := Color("ffe08a")
	var type := "toasty"
	var counts := {"toasty": 0, "soggy": 0, "zippy": 0}
	var n := 0
	var trail := Vector3.ZERO        # the crowd's centre: dragged along behind
	var aim := Vector3(0, 0, 1)      # flat direction of the cursor
	var reach := 6.5
	var cursor := Vector3.ZERO       # drawn position (world)
	var target := Vector3.ZERO       # where a throw goes (world)
	var snap: Node3D = null          # task / foe under the cursor
	var ok := true                   # can this type land there?
	var whistle := 0.0               # 0 = silent, else seconds held
	var whistle_r := 0.0
	var throw_cd := 0.0
	var throwing := false
	var pose := 0.0                  # throwing pose, seconds left
	var btn := {}
	var prev := {}
	var out_t := 0.0


## Workers of one task.
class Job extends RefCounted:
	var task: Node3D
	var kind := "work"
	var units: Array = []
	var slots: Array = []
	var slots_t := 0.0
	var n := 0                       # arrived
	var path := PackedVector3Array()
	var path_i := 0
	var path_t := 0.0
	var blocked := false
	var snd := 0.0


var island: Node3D = null            # the level (contract: G, ground_y, walkable, nav_changed, ...)
var mode: Node = null                # pikpik_mode.gd
var units: Array = []
var captains: Array = []
var jobs := {}                       # task instance id -> Job
var nav: Nav = null
var cost_us := 0.0                   # smoothed cost of one physics tick (tests, perf)

var _tasks: Array = []
var _hazards: Array = []
var _scan := 0.0
var _hash := {}
var _tick := 0
var _time := 0.0
var _mm := {}
var _draw_dirty := true
var _counted := 0.0
var _whoops_toast := 0.0


func _ready() -> void:
	top_level = true
	nav = Nav.new()
	nav.setup(island)
	if island.has_signal("nav_changed"):
		island.connect("nav_changed", _on_nav_changed)
	for ty in TYPES:
		_mm["b_" + ty] = _multi(Models.body_mesh(ty), Models.GM.vmat(true), DRAW_MAX)
		_mm["s_" + ty] = _multi(Models.sprout_mesh(ty), Models.GM.vmat(true), DRAW_MAX)
	_mm["face"] = _multi(Models.face_mesh(), Models.CM.fmat(), DRAW_MAX)
	_mm["disc"] = _multi(Models.disc_mesh(), Models.disc_mat(), DRAW_MAX, true)


func _multi(mesh: Mesh, mat: Material, n: int, colors := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-400, -60, -400), Vector3(800, 200, 800))
	mi.top_level = true
	add_child(mi)
	mi.global_position = island.global_position
	mi.visible = false
	return mi


# ------------------------------------------------------------------ contract

## n new Pikpiks at a world point, hopping out to the nearest captain (or
## standing about). Over the cap they rest in their Pod.
func spawn(type: String, n: int, at: Vector3) -> void:
	n = _grow(type, n)
	for i in n:
		if field() >= CAP:
			break
		_emerge(type, at)
	_recount()


## n sprouts in the ground round a world point, for a captain to pluck. Returns
## how many were planted (a type never grows past POP_MAX).
func sprout(type: String, n: int, at: Vector3) -> int:
	n = _grow(type, n)
	for i in n:
		_plant(type, at)
	_recount()
	return n


## Pikpiks of a type out in the field (sprouts and seeds not counted).
func count(type: String) -> int:
	var c := 0
	for u in units:
		if u.type == type and u.state != "sprout" and u.state != "seed":
			c += 1
	return c


## Everybody of a type: in the field, sprouting and resting in the Pod. Saved.
func population(type: String) -> int:
	return int(Game.flags.get("pik_pop_" + type, 0))


## Resting in the Pod (not out, not a sprout).
func resting(type: String) -> int:
	var c := population(type)
	for u in units:
		if u.type == type:
			c -= 1
	return maxi(0, c)


## Everybody out and about, all types.
func field() -> int:
	var c := 0
	for u in units:
		if u.state != "sprout" and u.state != "seed":
			c += 1
	return c


## Live Pikpiks within r of a world point (flat distance, 3 m height band).
func units_near(at: Vector3, r: float, type: String = "") -> Array:
	var out: Array = []
	var r2 := r * r
	for u in units:
		if (type != "" and u.type != type) or u.state == "sprout" or u.state == "seed":
			continue
		var dx: float = u.pos.x - at.x
		var dz: float = u.pos.z - at.z
		if dx * dx + dz * dz < r2 and absf(u.pos.y - at.y) < 3.0:
			out.append(u)
	return out


## A Pikpik is beaten (hazard, foe): poof, a seed drifts home to its Pod and
## sprouts there. Nobody is lost for good.
func lose(unit) -> void:
	if unit == null or not unit in units or unit.state in ["seed", "sprout"]:
		return
	_leave_job(unit)
	unit.captain = null
	Fx.dust(unit.pos + Vector3(0, 0.4, 0), 4, Models.COLORS[unit.type].lightened(0.4), 0.4)
	Models.play_at("lose", unit.pos, -2.0)
	_to_seed(unit, false)
	if Game.now() - _whoops_toast > 25.0 and mode != null and mode.active:
		_whoops_toast = Game.now()
		Game.hud.toast("Poof! It floats home to its Pod as a seed. Pluck it again there.", 3.0)
	_recount()


## Knock a Pikpik flying (a foe's shake, a stomp): `vel` is a world velocity.
## It tumbles, sits dazed a moment, then waits to be whistled.
func knock(unit, vel: Vector3) -> void:
	if unit == null or unit.state in ["seed", "sprout", "panic"]:
		return
	_leave_job(unit)
	unit.state = "knocked"
	unit.t = 0.0
	unit.vel = vel
	unit.noway = 0.0
	if unit.pos.y < _gy(unit.pos) + 0.1:
		unit.pos.y = _gy(unit.pos) + 0.1


# ------------------------------------------------------------------ growing

func _grow(type: String, n: int) -> int:
	var pop := population(type)
	n = clampi(n, 0, POP_MAX - pop)
	if n > 0:
		Game.flags["pik_pop_" + type] = pop + n
		Game.request_save()
	return n


## Out of a Pod door / the ground at `at` with a hop.
func _emerge(type: String, at: Vector3, cap = null):
	var u := Unit.new()
	u.type = type
	u.pos = at
	u.seed = randf()
	u.ph = randf() * TAU
	units.append(u)
	if cap == null:
		cap = _nearest_captain(at, 18.0)
	var a := randf() * TAU
	var spot: Vector3 = at + Vector3(sin(a), 0, cos(a)) * randf_range(1.6, 3.2)
	spot = nav.open_near(spot, type, at)
	_launch(u, spot, 2.2)
	u.join = cap
	return u


func _plant(type: String, at: Vector3):
	var u := Unit.new()
	u.type = type
	u.state = "sprout"
	u.seed = randf()
	u.pos = _sprout_spot(type, at)
	u.yaw = randf() * TAU
	units.append(u)
	return u


func _sprout_spot(type: String, at: Vector3) -> Vector3:
	var best := at
	for k in 24:
		var a := float(k) * 2.4
		var p: Vector3 = at + Vector3(sin(a), 0, cos(a)) * (1.0 + 0.16 * k)
		if not nav.open(p, type):
			continue
		p.y = _gy(p)
		best = p
		var free := true
		for u in units:
			if u.state == "sprout" and u.pos.distance_squared_to(p) < 0.8:
				free = false
				break
		if free:
			return p
	best.y = _gy(best)
	return best


## Pluck a sprout: it pops out and runs to the captain (or, with 60 already
## out, flies into its Pod to rest).
func pluck(u, cap) -> void:
	if u.state != "sprout":
		return
	Models.play_at("pluck", u.pos, 0.0)
	Fx.dust(u.pos + Vector3(0, 0.2, 0), 2, Color("a97a4c"), 0.3)
	if field() >= CAP:
		_to_seed(u, true)
		if mode != null:
			Game.hud.toast("%d Pikpiks are out already. This one goes to rest in its Pod." % CAP, 2.5)
	else:
		_launch(u, u.pos + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 1.8)
		u.join = cap
		u.safe = 1.0
	_recount()


func sprout_near(at: Vector3, r: float):
	var best = null
	var bd := r
	for u in units:
		if u.state == "sprout":
			var d: float = Vector2(u.pos.x - at.x, u.pos.z - at.z).length()
			if d < bd and absf(u.pos.y - at.y) < 3.0:
				bd = d
				best = u
	return best


func _to_seed(u, rest: bool) -> void:
	u.state = "seed"
	u.rest = rest
	u.t = 0.0
	u.from = u.pos + Vector3(0, 0.6, 0)
	var pod = island.pods.get(u.type)
	u.to = (pod as Node3D).global_position if pod != null and is_instance_valid(pod) else u.pos
	u.task = null


## Let Pikpiks out of their Pods at `at` (the nearest Pod's door), evenly by
## type, up to the cap. `only` = one type. Returns how many came out.
func release(at: Vector3, cap, only := "", most := CAP) -> int:
	var out := 0
	var left := {}
	for ty in TYPES:
		if only == "" or only == ty:
			left[ty] = resting(ty)
	var room := mini(most, CAP - field())
	while room > 0:
		var any := false
		for ty in left:
			if room > 0 and int(left[ty]) > 0:
				left[ty] = int(left[ty]) - 1
				var u = _emerge(ty, at, cap)
				u.t = -0.05 * out
				room -= 1
				out += 1
				any = true
		if not any:
			break
	_recount()
	return out


## Everybody (or one type, or one captain's) goes back into the Pods to rest.
func send_home(only := "") -> int:
	var n := 0
	for u in units.duplicate():
		if u.state in ["sprout", "seed"] or (only != "" and u.type != only):
			continue
		_leave_job(u)
		u.captain = null
		Fx.dust(u.pos + Vector3(0, 0.4, 0), 1, Color("fff6e0"), 0.3)
		_to_seed(u, true)
		n += 1
	_recount()
	return n


func _recount() -> void:
	for c in captains:
		c.n = 0
		for ty in TYPES:
			c.counts[ty] = 0
	for u in units:
		if u.captain != null and u.state == "follow":
			u.captain.n += 1
			u.captain.counts[u.type] += 1
	# everyone keeps their place in the crowd; only gaps get filled
	var taken := {}
	var lack: Array = []
	for u in units:
		if u.captain != null and u.state == "follow":
			if not taken.has(u.captain):
				taken[u.captain] = {}
			if u.rank < 0 or u.rank >= u.captain.n or taken[u.captain].has(u.rank):
				lack.append(u)
			else:
				taken[u.captain][u.rank] = true
	for u in lack:
		var t: Dictionary = taken[u.captain]
		var k: int = int(t.get("free", 0))
		while t.has(k):
			k += 1
		t[k] = true
		t["free"] = k + 1
		u.rank = k
	changed.emit()


func _nearest_captain(at: Vector3, r: float):
	var best = null
	var bd := r
	for c in captains:
		if is_instance_valid(c.node):
			var d: float = c.node.global_position.distance_to(at)
			if d < bd:
				bd = d
				best = c
	return best


# ------------------------------------------------------------------ captains' orders

## Throw one of the captain's current type at `target`. Returns the unit, or
## null if nobody of that type is close enough.
func throw(cap, target: Vector3, snap: Node3D = null):
	var at: Vector3 = cap.node.global_position
	var best = null
	var bd := 9.0
	for u in units:
		if u.captain == cap and u.state == "follow" and u.type == cap.type:
			var d: float = Vector2(u.pos.x - at.x, u.pos.z - at.z).length()
			if d < bd and absf(u.pos.y - at.y) < 4.0:
				bd = d
				best = u
	if best == null:
		return null
	var u = best
	u.captain = null
	u.task = snap
	var hand: Vector3 = at + Vector3(0, 0.9, 0) + cap.aim * 0.4
	Fx.dust(u.pos + Vector3(0, 0.1, 0), 1, Color("fff6e0"), 0.22)
	u.pos = hand
	var spot := throw_spot(at, target, u.type)
	_launch(u, spot, maxf(0.6, float(APEX[u.type]) - 0.9))
	u.from = at
	u.join = null
	u.yaw = atan2(cap.aim.x, cap.aim.z)
	Models.play("throw%d" % TYPES.find(u.type), -5.0, 0.12)
	_recount()
	return u


## Where a throw of this type really lands: the target, or the last good point
## before a wall / ledge it can't clear.
func throw_spot(from: Vector3, target: Vector3, type: String) -> Vector3:
	var to := target
	if can_land(from, to, type):
		return to
	for i in range(9, 0, -1):
		var p := from.lerp(target, i / 10.0)
		p.y = _gy(p)
		if can_land(from, p, type):
			return p
	return Vector3(from.x, _gy(from), from.z)


func can_land(from: Vector3, to: Vector3, type: String) -> bool:
	if to.y - from.y > float(APEX[type]) - 0.25:
		return false
	if not nav.inside(to) or (not nav.raw(to, type) and not nav.raw(to, "soggy")):
		return false
	return not island.has_method("throw_ok") or bool(island.throw_ok(from, to, type))


## Ballistic hop to a point, rising `rise` above the higher end.
func _launch(u, to: Vector3, rise: float) -> void:
	u.state = "thrown"
	u.t = 0.0
	u.to = to
	u.path = PackedVector3Array()
	u.noway = 0.0
	u.bub = false
	u.home = Vector3.INF
	var top: float = maxf(u.pos.y + rise, to.y + 0.35)
	var vy := sqrt(2.0 * GRAV * maxf(0.05, top - u.pos.y))
	var tm := vy / GRAV + sqrt(2.0 * maxf(0.02, top - to.y) / GRAV)
	u.vel = Vector3((to.x - u.pos.x) / tm, vy, (to.z - u.pos.z) / tm)
	u.sq = 0.25


## The whistle: everybody not following somebody else comes running.
func call_in(cap, centre: Vector3, r: float) -> int:
	var n := 0
	var near: Vector3 = cap.node.global_position
	for u in units:
		if u.state in ["sprout", "seed", "thrown", "knocked"]:
			continue
		if u.state == "follow":
			continue
		var d := Vector2(u.pos.x - centre.x, u.pos.z - centre.z).length()
		var d2 := Vector2(u.pos.x - near.x, u.pos.z - near.z).length()
		if d > r and d2 > 4.2:              # (always the ones at her feet too)
			continue
		_leave_job(u)
		var wet: bool = u.state == "panic"
		if wet:
			u.safe = 1.5
		if not nav.raw(u.pos, u.type):
			# out of the drink: one leap back to where it was thrown from (or just
			# off a Pod's doorstep)
			var home: Vector3 = u.pos
			if wet:
				home = u.from if u.from != Vector3.ZERO and u.from.distance_to(u.pos) < 16.0 else near
			_launch(u, nav.open_near(home, u.type, near), 2.0 if wet else 0.8)
			u.hurt = ""
			u.join = cap
			n += 1
			continue
		follow(u, cap)
		u.hop = 0.35
		n += 1
		if n <= 3:
			Models.play_at("yip", u.pos, -5.0)
	if n > 0:
		_recount()
	return n


func follow(u, cap) -> void:
	u.state = "follow"
	u.captain = cap
	u.t = 0.0
	u.noway = 0.0
	u.think = 0.0
	u.path = PackedVector3Array()
	u.home = Vector3.INF
	u.hurt = ""
	u.rank = -1
	u.settled = false
	u.lost = false
	u.retry = 0.0


## Dismiss: the captain's squad sorts itself into troops and waits.
func dismiss(cap) -> int:
	var groups := {}
	for u in units:
		if u.captain == cap and u.state == "follow":
			if not groups.has(u.type):
				groups[u.type] = []
			groups[u.type].append(u)
	var at: Vector3 = cap.node.global_position
	var n := 0
	var k := 0
	for ty in TYPES:
		if not groups.has(ty):
			continue
		# the troops fan out behind the captain, one clump each
		var a: float = atan2(-cap.aim.x, -cap.aim.z) + (float(k) - (groups.size() - 1) * 0.5) * 1.15
		var c: Vector3 = at + Vector3(sin(a), 0, cos(a)) * 3.6
		var i := 0
		for u in groups[ty]:
			var b := float(i) * 2.4
			u.home = nav.open_near(c + Vector3(sin(b), 0, cos(b)) * 0.42 * sqrt(float(i)), u.type, u.pos)
			u.state = "idle"
			u.captain = null
			u.t = 0.0
			u.path = PackedVector3Array()
			i += 1
			n += 1
		k += 1
	_recount()
	return n


## A captain is gone (left the island, left the game): the squad just waits.
func drop_captain(cap) -> void:
	for u in units:
		if u.captain == cap:
			u.captain = null
			if u.state == "follow":
				u.state = "idle"
				u.want = Vector3.ZERO
				u.home = Vector3.INF
		if u.join == cap:
			u.join = null
	captains.erase(cap)
	_recount()


## The type after `type` (step +1 / -1) that the captain has any of ("" = none).
func next_type(cap, step: int) -> String:
	var i := TYPES.find(cap.type)
	for k in range(1, TYPES.size() + 1):
		var ty: String = TYPES[posmod(i + step * k, TYPES.size())]
		if int(cap.counts[ty]) > 0:
			return ty
	return ""


# ------------------------------------------------------------------ jobs

func job_of(task: Node3D) -> Job:
	return jobs.get(task.get_instance_id())


func _ok_task(t) -> bool:
	return t != null and is_instance_valid(t) and (t as Node).is_inside_tree() and not t.is_queued_for_deletion() and t.is_visible_in_tree()


## Join a task if it will have this Pikpik. Returns true when it went.
func assign(u, task: Node3D) -> bool:
	if u.state in ["sprout", "seed", "thrown", "knocked", "panic", "gone"]:
		return false
	if not _ok_task(task) or bool(task.is_done()) or not bool(task.accepts(u.type)):
		return false
	var id := task.get_instance_id()
	var j: Job = jobs.get(id)
	if j == null:
		j = Job.new()
		j.task = task
		j.kind = str(task.task_kind)
		jobs[id] = j
	if j.units.size() >= int(task.max_workers):
		return false
	_job_slots(j)
	if j.slots.is_empty():
		return false
	# the free slot nearest to it
	var taken := {}
	for o in j.units:
		taken[o.slot] = true
	var best := -1
	var bd := 1e9
	for i in j.slots.size():
		if taken.has(i):
			continue
		var d: float = (j.slots[i] as Vector3).distance_squared_to(u.pos)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		best = j.units.size() % j.slots.size()
	_leave_job(u)
	j.units.append(u)
	u.task = task
	u.slot = best
	u.state = "go"
	u.captain = null
	u.t = 0.0
	u.noway = 0.0
	u.think = 0.0
	u.path = PackedVector3Array()
	u.home = Vector3.INF
	return true


func _leave_job(u) -> void:
	if u.task != null and is_instance_valid(u.task):
		var j: Job = jobs.get(u.task.get_instance_id())
		if j != null:
			j.units.erase(u)
	u.task = null
	u.slot = -1
	if u.state in ["go", "work", "carry"]:
		u.state = "idle"
		u.t = 0.0


func _job_slots(j: Job) -> void:
	j.slots = j.task.slots()


## The nearest task a Pikpik standing here could help with.
func find_task(u, r: float) -> Node3D:
	var best: Node3D = null
	var bd := r
	for t in _tasks:
		if not _ok_task(t):
			continue
		var tp: Vector3 = (t as Node3D).global_position
		if Vector2(tp.x - u.pos.x, tp.z - u.pos.z).length() > r + 9.0 or bool(t.is_done()) or not bool(t.accepts(u.type)):
			continue
		var j: Job = jobs.get(t.get_instance_id())
		if j != null and j.units.size() >= int(t.max_workers):
			continue
		var d := task_dist(t, u.pos)
		if d < bd:
			bd = d
			best = t
	return best


func task_dist(t: Node3D, p: Vector3) -> float:
	var tp := t.global_position
	var d := Vector2(tp.x - p.x, tp.z - p.z).length() if absf(tp.y - p.y) < 3.5 else 99.0
	for s in t.slots():
		if absf(s.y - p.y) < 2.0:
			d = minf(d, Vector2(s.x - p.x, s.z - p.z).length())
	return d


func _jobs_tick(delta: float) -> void:
	for id in jobs.keys():
		var j: Job = jobs[id]
		if not _ok_task(j.task) or bool(j.task.is_done()):
			_finish(id, j)
			continue
		if j.units.is_empty():
			if "workers_now" in j.task:
				j.task.workers_now = 0
			jobs.erase(id)
			continue
		j.slots_t -= delta
		if j.slots_t <= 0.0 or j.kind != "work":
			j.slots_t = 0.4
			_job_slots(j)
		j.n = 0
		for u in j.units:
			if u.state == "work" or u.state == "carry":
				j.n += 1
		if "workers_now" in j.task:
			j.task.workers_now = j.n
		var need := int(j.task.need)
		match j.kind:
			"carry":
				_carry(j, delta, need)
			_:
				if j.n >= need and need >= 0 and j.n > 0:
					j.task.work(delta, j.n)
					j.snd -= delta
					if j.snd <= 0.0:
						j.snd = randf_range(0.22, 0.4)
						Models.play_at("bash", j.task.global_position, -6.0, 0.3)
		if not _ok_task(j.task) or bool(j.task.is_done()):
			_finish(id, j)


func _finish(id: int, j: Job) -> void:
	jobs.erase(id)
	var t = j.task
	var real: bool = is_instance_valid(t) and bool(t.is_done())
	for u in j.units:
		u.task = null
		u.slot = -1
		u.state = "idle"
		u.t = 0.0
		if real:
			u.hop = 0.35 + randf() * 0.3
	if is_instance_valid(t) and "workers_now" in t:
		t.workers_now = 0
	if real:
		if not j.units.is_empty():
			Models.play_at("cheer", j.units[0].pos, 0.0, 0.05)
		task_done.emit(t)


## Which grid everybody carrying this can walk: their own type's, or the
## common ground of a mixed crew.
func _crew(j: Job) -> String:
	var ty := ""
	for u in j.units:
		if ty == "":
			ty = u.type
		elif ty != u.type:
			return "all"
	return ty if ty != "" else "all"


func _carry(j: Job, delta: float, need: int) -> void:
	var t := j.task
	if j.n < need or j.n <= 0:
		j.path = PackedVector3Array()
		j.blocked = false
		t.global_position.y = move_toward(t.global_position.y, _gy(t.global_position), delta * 2.0)
		return
	var goal: Vector3 = t.carry_to()
	var p := t.global_position
	if Vector2(goal.x - p.x, goal.z - p.z).length() < 1.3:
		t.delivered()
		return
	j.path_t -= delta
	if j.path.is_empty() or j.path_i >= j.path.size():
		if j.path_t <= 0.0:
			j.path_t = 1.0
			var crew := _crew(j)
			j.path = nav.path(p, goal, crew)
			j.path_i = 0
			# close enough counts: the goal itself may be a Pod's own (solid) cell
			j.blocked = j.path.is_empty() or Vector2(goal.x - j.path[-1].x, goal.z - j.path[-1].z).length() > 3.5
			if j.blocked:
				j.path = PackedVector3Array()
			else:
				j.path.append(goal)
		if j.path.is_empty():
			return
	var w: Vector3 = j.path[j.path_i]
	# cut the corners of the grid path where the way is clear
	if j.path_i + 1 < j.path.size() and _tick % 6 == 0:
		var look := mini(j.path_i + 5, j.path.size() - 1)
		while look > j.path_i:
			if nav.clear(p, j.path[look], _crew(j)):
				j.path_i = look
				w = j.path[look]
				break
			look -= 1
	var d := Vector3(w.x - p.x, 0, w.z - p.z)
	if d.length() < 0.35:
		j.path_i += 1
		return
	var k := clampf(float(j.n) / maxf(1.0, need), 1.0, 2.0)
	var spd := 1.5 + 1.2 * k
	var step := d.normalized() * minf(spd * delta, d.length())
	p += step
	p.y = lerpf(p.y, _gy(p) + 0.32, 1.0 - exp(-10.0 * delta))
	t.global_position = p
	j.snd -= delta
	if j.snd <= 0.0:
		j.snd = 1.1
		Models.play_at("heave", p, -6.0, 0.1)


# ------------------------------------------------------------------ the tick

func awake() -> bool:
	var p = Game.player
	return p != null and is_instance_valid(p) and (p as Node3D).global_position.distance_squared_to(island.global_position) < WAKE * WAKE


func _physics_process(delta: float) -> void:
	if not awake():
		return
	var us := Time.get_ticks_usec()
	_tick += 1
	_time += delta
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		_tasks = []
		for t in get_tree().get_nodes_in_group("pik_task"):
			if island.is_ancestor_of(t):
				_tasks.append(t)
		_hazards = get_tree().get_nodes_in_group("pik_hazard")
	nav.tick(_interest(), 2500 if mode != null and mode.active and not nav.built else 1500)
	_fill_hash()
	for c in captains:
		_trail(c, delta)
	var gone: Array = []
	for i in units.size():
		var u: Unit = units[i]
		_step(u, i, delta)
		if u.state == "gone":
			gone.append(u)
	for u in gone:
		units.erase(u)
	_jobs_tick(delta)
	_counted -= delta
	if _counted <= 0.0 or not gone.is_empty():
		_counted = 0.2
		_recount()
	_draw_dirty = true
	cost_us = lerpf(cost_us, float(Time.get_ticks_usec() - us), 0.05)


func _interest() -> Array:
	var out: Array = []
	for c in captains:
		if is_instance_valid(c.node):
			out.append(c.node.global_position)
	for id in jobs:
		if is_instance_valid(jobs[id].task):
			out.append(jobs[id].task.global_position)
	if out.is_empty() and Game.player != null:
		out.append(Game.player.global_position)
	return out


func _on_nav_changed() -> void:
	nav.dirty()
	for u in units:
		u.noway = minf(u.noway, 1.0)
		u.retry = 0.0


## The crowd's centre trails behind the captain like a dog on a lead.
func _trail(c, delta: float) -> void:
	if not is_instance_valid(c.node):
		return
	var at: Vector3 = c.node.global_position
	var d: Vector3 = c.trail - at
	d.y = 0.0
	var want := 1.0 + 0.4 * sqrt(float(c.n))
	var l := d.length()
	if l > 30.0:
		c.trail = at
	elif l > want:
		c.trail = at + d / l * want
	elif l < want * 0.5 and c.n > 0:
		# standing on top of the crowd's middle: ease it back out behind
		var back: Vector3 = -c.aim if l < 0.05 else d / l
		c.trail += back * delta * 1.2
	c.trail.y = at.y
	if not nav.raw(c.trail, "all"):
		c.trail = c.trail.lerp(at, 1.0 - exp(-6.0 * delta))


func _fill_hash() -> void:
	_hash.clear()
	for u in units:
		if u.state == "follow" or u.state == "idle" or u.state == "go":
			var k := Vector2i(floori(u.pos.x), floori(u.pos.z))
			if _hash.has(k):
				_hash[k].append(u)
			else:
				_hash[k] = [u]


func _gy(p: Vector3) -> float:
	return nav.ground(p)


func _step(u: Unit, i: int, delta: float) -> void:
	u.t += delta
	u.safe = maxf(0.0, u.safe - delta)
	u.hop = maxf(0.0, u.hop - delta)
	u.sq = lerpf(u.sq, 0.0, 1.0 - exp(-9.0 * delta))
	u.blink -= delta
	if u.blink < -0.12:
		u.blink = randf_range(1.5, 5.0)
	match u.state:
		"sprout":
			return
		"seed":
			_seed(u)
			return
		"thrown", "knocked":
			_fly(u, delta)
			return
		"work":
			_work(u, delta)
		"carry":
			_work(u, delta)
		"panic":
			_panic(u, delta)
		_:
			_walk(u, i, delta)
	if u.safe <= 0.0 and u.state != "panic" and (i + _tick) % 10 == 0:
		_hazard(u)


# --- walking about: follow, go, idle

func _walk(u: Unit, i: int, delta: float) -> void:
	u.think -= delta
	if u.think <= 0.0:
		u.think = 0.066
		u.want = _decide(u)
		if not u.state in ["follow", "go", "idle"]:
			return                    # off on a hop, or just got to work
	var wl := u.want.length()
	var acc := 40.0 if wl > 0.1 else 30.0
	u.vel.x = move_toward(u.vel.x, u.want.x, acc * delta)
	u.vel.z = move_toward(u.vel.z, u.want.z, acc * delta)
	u.vel.y = 0.0
	var push := _push(u) if (i + _tick) % 2 == 0 or wl > 0.1 else Vector3.ZERO
	var p0 := u.pos
	var step := u.vel * delta + push * delta
	_move(u, step)
	var real := Vector2(u.pos.x - p0.x, u.pos.z - p0.z).length() / delta
	u.moved = lerpf(u.moved, real, 1.0 - exp(-10.0 * delta))
	if wl > 0.5:
		u.yaw = lerp_angle(u.yaw, atan2(u.want.x, u.want.z), 1.0 - exp(-12.0 * delta))
		# pushing against something without getting anywhere: go by the map
		if real < wl * 0.25:
			if not u.lost:
				u.noway += delta * 0.5
			# (a path is stale too, once the crowd has pushed it round a corner)
			if u.noway > 0.35 and (u.direct or (not u.path.is_empty() and _time >= u.retry)):
				u.direct = false
				u.path = PackedVector3Array()
				u.path_at = Vector3.INF
		elif not u.lost:
			u.noway = maxf(0.0, u.noway - delta)
	elif u.state == "follow" and u.captain != null and is_instance_valid(u.captain.node):
		# waiting: look at the captain
		var to: Vector3 = u.captain.node.global_position - u.pos
		u.yaw = lerp_angle(u.yaw, atan2(to.x, to.z), 1.0 - exp(-4.0 * delta))
	elif u.state == "idle" and fmod(_time + u.seed * 9.0, 6.0) < delta:
		u.yaw += randf_range(-1.2, 1.2)
	u.ph += u.moved * delta * 3.4


func _decide(u: Unit) -> Vector3:
	match u.state:
		"follow":
			var c = u.captain
			if c == null or not is_instance_valid(c.node):
				u.state = "idle"
				u.captain = null
				return Vector3.ZERO
			# everyone has a place in a sunflower behind the captain
			var rk := maxi(0, u.rank)
			var a := rk * 2.4
			var goal: Vector3 = c.trail + Vector3(sin(a), 0, cos(a)) * 0.44 * sqrt(float(rk))
			var near := 0.35
			if not nav.open(goal, u.type):
				# no room there (a wall, the shore): anywhere near the middle will do
				goal = c.trail
				near = 0.6 + 0.4 * sqrt(float(c.n))
			var d := Vector2(goal.x - u.pos.x, goal.z - u.pos.z).length()
			if d < (maxf(1.1, near + 0.4) if u.settled else near) and absf(c.node.global_position.y - u.pos.y) < 1.6:
				u.settled = true
				u.lost = false
				u.noway = 0.0
				return Vector3.ZERO
			u.settled = false
			if u.noway > HOP_HOME_T:
				if _rescue(u):
					return Vector3.ZERO
				u.noway = 0.5                 # it can't come, but isn't cut off: wait here
			return _steer(u, goal) * clampf(d * 4.5, 0.6, SPEED if d < 9.0 else SPEED_FAR)
		"go":
			var j: Job = jobs.get(u.task.get_instance_id()) if u.task != null and is_instance_valid(u.task) else null
			if j == null or j.slots.is_empty():
				_leave_job(u)
				u.state = "idle"
				return Vector3.ZERO
			var s: Vector3 = j.slots[u.slot % j.slots.size()]
			var to := Vector3(s.x - u.pos.x, 0, s.z - u.pos.z)
			var d := to.length()
			if d < (1.0 if j.kind == "fight" else 0.4) and absf(s.y - u.pos.y) < 2.6:
				u.state = "carry" if j.kind == "carry" else "work"
				u.t = 0.0
				u.want = Vector3.ZERO
				return Vector3.ZERO
			if u.noway > 3.0 or u.t > 25.0:
				_leave_job(u)
				u.state = "idle"
				u.want = Vector3.ZERO
				Models.play_at("nope", u.pos, -8.0)
				return Vector3.ZERO
			if d < 2.2:
				return to / maxf(d, 0.01) * clampf(d * 5.0, 1.5, 6.5)     # last steps: straight in
			return _steer(u, s) * SPEED
	# idle
	if u.home != Vector3.INF:
		var h := Vector3(u.home.x - u.pos.x, 0, u.home.z - u.pos.z)
		if h.length() < 0.3 or u.t > 4.0:
			u.home = Vector3.INF
			return Vector3.ZERO
		return _steer(u, u.home) * 4.5
	return Vector3.ZERO


## Direction to walk to reach `goal`: straight if nothing is in the way,
## otherwise along an A* path (asked for, shared, and corner-cut).
func _steer(u: Unit, goal: Vector3) -> Vector3:
	var flat := Vector3(goal.x - u.pos.x, 0, goal.z - u.pos.z)
	var n := int(_time * 15.0)
	if u.direct or (n + int(u.seed * 100.0)) % 4 == 0:
		if nav.clear(u.pos, goal, u.type) and u.noway < 0.35:
			u.direct = true
			u.path = PackedVector3Array()
			u.noway = 0.0
			return flat.normalized()
	u.direct = false
	if u.path.is_empty() or u.path_at.distance_squared_to(goal) > 6.0:
		if _time >= u.retry and nav.budget_ok():
			u.retry = _time + 0.2 + u.seed * 0.2
			var pts := nav.path(u.pos, goal, u.type)
			u.path = pts
			u.path_i = 0
			u.path_at = goal
			var end_ok: bool = not pts.is_empty() and Vector2(pts[-1].x - goal.x, pts[-1].z - goal.z).length() < 3.2
			u.lost = not end_ok
			if u.lost:
				u.retry = _time + 0.9 + u.seed * 0.5     # searching in vain is the dear kind
			else:
				u.noway = maxf(0.0, u.noway - 0.6)
	if u.lost:
		u.noway += 0.066
	if u.path.is_empty():
		return Vector3.ZERO
	# skip to the furthest point in plain sight
	var look := mini(u.path_i + 6, u.path.size() - 1)
	while look > u.path_i:
		if nav.clear(u.pos, u.path[look], u.type):
			u.path_i = look
			break
		look -= 1
	var w: Vector3 = u.path[u.path_i]
	var d := Vector3(w.x - u.pos.x, 0, w.z - u.pos.z)
	if d.length() < 0.5:
		if u.path_i < u.path.size() - 1:
			u.path_i += 1
			w = u.path[u.path_i]
			d = Vector3(w.x - u.pos.x, 0, w.z - u.pos.z)
		else:
			u.path = PackedVector3Array()
			u.path_at = Vector3.INF
			return Vector3.ZERO if u.lost else flat.normalized() * 0.4
	return d.normalized()


## Shoulder each other aside, and let captains through.
func _push(u: Unit) -> Vector3:
	var out := Vector3.ZERO
	var cx := floori(u.pos.x)
	var cz := floori(u.pos.z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var l = _hash.get(Vector2i(cx + dx, cz + dz))
			if l == null:
				continue
			for o in l:
				if o == u:
					continue
				var ox: float = u.pos.x - o.pos.x
				var oz: float = u.pos.z - o.pos.z
				var d2 := ox * ox + oz * oz
				if d2 < 0.56 and d2 > 0.00001:
					var d := sqrt(d2)
					var k := (0.75 - d) / d * 10.0
					out.x += ox * k
					out.z += oz * k
				elif d2 <= 0.00001:
					out += Vector3(u.seed - 0.5, 0, o.seed - 0.5) * 4.0
	for c in captains:
		if is_instance_valid(c.node):
			var v: Vector3 = u.pos - c.node.global_position
			if absf(v.y) < 1.6:
				v.y = 0.0
				var l := v.length()
				if l < 1.0:
					out += (v / l if l > 0.02 else Vector3(0, 0, 1)) * (1.0 - l) * 16.0
	return out.limit_length(7.0)


## Step onto walkable ground only, sliding along whatever is in the way.
func _move(u: Unit, step: Vector3) -> void:
	if step.x * step.x + step.z * step.z < 0.0000001:
		return
	var p := u.pos + Vector3(step.x, 0, step.z)
	if not nav.can_step(u.pos, p, u.type):
		var a := u.pos + Vector3(step.x, 0, 0)
		var b := u.pos + Vector3(0, 0, step.z)
		if absf(step.x) > 0.0001 and nav.can_step(u.pos, a, u.type):
			p = a
		elif absf(step.z) > 0.0001 and nav.can_step(u.pos, b, u.type):
			p = b
		else:
			return
	var g := _gy(p)
	p.y = lerpf(u.pos.y, g, 0.35)
	u.pos = p


## No way to its captain for a while. The island says whether it's cut off from
## its Pod (then a bubble floats it to a safe point) or just can't reach that
## captain: then it waits, and never hops.
func _rescue(u: Unit) -> bool:
	if not island.has_method("rescue_point"):
		return false
	var cap = u.captain
	var to: Vector3 = island.rescue_point(u.pos, u.type, cap.node.global_position)
	if not to.is_finite():
		return false
	var from := u.pos
	_launch(u, nav.open_near(to, u.type, to), 4.0)
	u.from = from
	u.bub = true
	u.join = cap
	u.safe = 1.5
	Models.play_at("yip", u.pos, -3.0)
	Fx.dust(u.pos + Vector3(0, 0.2, 0), 2, Color("e9f6ff"), 0.35)
	return true


# --- flying: throws, hops, knock-backs

func _fly(u: Unit, delta: float) -> void:
	if u.t < 0.0:
		return                        # a queue at the Pod door
	if u.bub:
		var k := clampf(u.t / 1.5, 0.0, 1.0)
		u.pos = u.from.lerp(u.to, smoothstep(0.0, 1.0, k)) + Vector3(0, sin(k * PI) * 5.0, 0)
		if fmod(u.t, 0.12) < delta:
			Fx.dust(u.pos + Vector3(0, 0.5, 0), 1, Color("bfeaff"), 0.4)
		if k >= 1.0:
			u.bub = false
			_land(u)
		return
	if u.state == "knocked" and u.vel == Vector3.ZERO:
		# sitting dazed
		u.moved = 0.0
		if u.t > 1.2:
			u.state = "idle"
			u.t = 0.0
		return
	u.vel.y -= GRAV * delta
	var p := u.pos + u.vel * delta
	var g := _gy(p)
	var flat: bool = absf(u.vel.x) + absf(u.vel.z) > 0.01
	if flat and p.y < g - 0.05 and g > _gy(u.pos) + 0.6 and u.vel.y < 4.0:
		# smacked into a cliff / wall: slide down its face
		u.vel.x *= -0.25
		u.vel.z *= -0.25
		p = u.pos + Vector3(0, u.vel.y * delta, 0)
		g = _gy(p)
	if u.state == "knocked" and flat and not nav.raw(p, u.type) and not nav.raw(p, "all"):
		u.vel.x = 0.0
		u.vel.z = 0.0
		p.x = u.pos.x
		p.z = u.pos.z
		g = _gy(p)
	u.pos = p
	if flat:
		u.yaw = atan2(u.vel.x, u.vel.z)
	if u.vel.y < 0.0 and p.y <= g:
		u.pos.y = g
		u.sq = -0.35
		_land(u)


func _land(u: Unit) -> void:
	u.vel = Vector3.ZERO
	u.moved = 0.0
	Fx.dust(u.pos, 1, Color("efe3c8"), 0.22)
	if not nav.raw(u.pos, u.type):
		if nav.raw(u.pos, "soggy") and u.type != "soggy" and not nav.raw(u.pos, "zippy") and not nav.raw(u.pos, "toasty"):
			_start_panic(u, "water")
			return
		# against a wall, on a pod, a hot vent...: step to the nearest good ground
		var why := _hazard_at(u)
		if why != "":
			_start_panic(u, why)
			return
		var q := nav.open_near(u.pos, u.type, u.from if u.state == "thrown" else u.pos)
		u.pos = Vector3(q.x, _gy(q), q.z)
	if u.state == "knocked":
		u.t = 0.0
		return
	if u.join != null and u.join in captains:
		var c = u.join
		u.join = null
		follow(u, c)
		_counted = 0.0
		return
	u.join = null
	u.state = "idle"
	u.t = 0.0
	u.home = Vector3.INF
	var want: Node3D = u.task if u.task != null and is_instance_valid(u.task) else null
	u.task = null
	if want != null and _ok_task(want) and task_dist(want, u.pos) < FIND_R + 2.0 and assign(u, want):
		return
	var t := find_task(u, FIND_R)
	if t != null:
		assign(u, t)


func _seed(u: Unit) -> void:
	var k := clampf(u.t / (2.4 if not u.rest else 1.4), 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, k)
	u.pos = u.from.lerp(u.to + Vector3(0, 2.4, 0), e) + Vector3(sin(u.t * 5.0 + u.seed * 9.0) * 0.5, sin(k * PI) * 6.0, 0)
	u.yaw = u.t * 4.0
	if k >= 1.0:
		if u.rest:
			u.state = "gone"
		else:
			u.state = "sprout"
			u.t = 0.0
			u.pos = _sprout_spot(u.type, u.to)
			u.yaw = u.seed * TAU


# --- working

func _work(u: Unit, delta: float) -> void:
	var j: Job = jobs.get(u.task.get_instance_id()) if u.task != null and is_instance_valid(u.task) else null
	if j == null or j.slots.is_empty():
		u.task = null
		u.state = "idle"
		return
	var s: Vector3 = j.slots[u.slot % j.slots.size()]
	var d := Vector2(s.x - u.pos.x, s.z - u.pos.z).length()
	if d > 2.6 and j.kind != "carry":
		u.state = "go"
		u.t = 0.0
		u.think = 0.0
		return
	var g := s.y
	if j.kind != "carry":
		g = _gy(s) if j.kind == "work" else s.y
	var rate := 16.0 if j.kind == "carry" else 9.0
	var prev := u.pos
	u.pos = u.pos.lerp(Vector3(s.x, g, s.z), 1.0 - exp(-rate * delta))
	if j.kind == "carry":
		u.pos.y = lerpf(prev.y, _gy(u.pos), 1.0 - exp(-14.0 * delta))
	var sp := Vector2(u.pos.x - prev.x, u.pos.z - prev.z).length() / delta
	u.moved = lerpf(u.moved, sp, 1.0 - exp(-10.0 * delta))
	var c: Vector3 = j.task.global_position
	u.yaw = lerp_angle(u.yaw, atan2(c.x - u.pos.x, c.z - u.pos.z), 1.0 - exp(-10.0 * delta))
	u.ph += delta * (2.0 + u.moved * 3.0) if j.kind == "carry" else delta * 9.0
	u.vel = Vector3.ZERO


# --- hazards

func _hazard_at(u: Unit) -> String:
	for h in _hazards:
		if is_instance_valid(h) and (h as Node).is_inside_tree():
			var k: String = h.hits(u.pos)
			if k != "" and not immune(u.type, k):
				return k
	return ""


static func immune(type: String, kind: String) -> bool:
	return (kind == "fire" and type == "toasty") or (kind == "water" and type == "soggy") or (kind == "shock" and type == "zippy")


func _hazard(u: Unit) -> void:
	if _hazards.is_empty():
		return
	var k := _hazard_at(u)
	if k != "":
		_start_panic(u, k)


## Caught out: a couple of seconds to whistle it back before it poofs.
func _start_panic(u: Unit, why: String) -> void:
	_leave_job(u)
	u.state = "panic"
	u.hurt = why
	u.t = 0.0
	u.captain = null
	u.join = null
	u.hop = 0.0
	Models.play_at("nope", u.pos, -2.0)
	if why == "water":
		Fx.splash(u.pos)
	_recount()


func _panic(u: Unit, delta: float) -> void:
	u.ph += delta * 22.0
	u.moved = 4.0
	u.yaw += delta * 7.0
	if u.hurt != "water":
		_move(u, Vector3(sin(u.yaw), 0, cos(u.yaw)) * 3.0 * delta)
	if fmod(u.t, 0.35) < delta:
		var c := Color("ff9b2e") if u.hurt == "fire" else (Color("fff27a") if u.hurt == "shock" else Color("cfeaff"))
		Fx.dust(u.pos + Vector3(0, 0.8, 0), 1, c, 0.3)
	if u.t > PANIC_T:
		lose(u)


# ------------------------------------------------------------------ drawing

func _process(delta: float) -> void:
	var show := awake()
	for k in _mm:
		(_mm[k] as MultiMeshInstance3D).visible = show
	if not show or not _draw_dirty:
		return
	_draw_dirty = false
	_draw(delta)


func _draw(_delta: float) -> void:
	var o := island.global_position
	var n := {"toasty": 0, "soggy": 0, "zippy": 0}
	var ns := {"toasty": 0, "soggy": 0, "zippy": 0}
	var nf := 0
	var nd := 0
	var mface: MultiMesh = _mm["face"].multimesh
	var mdisc: MultiMesh = _mm["disc"].multimesh
	for u in units:
		var ty: String = u.type
		if u.state == "sprout" or u.state == "seed":
			if ns[ty] >= DRAW_MAX:
				continue
			var ms: MultiMesh = _mm["s_" + ty].multimesh
			var sway := sin(_time * 2.2 + u.seed * 20.0) * 0.12
			var b := Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, sway)
			var k := 1.0
			if u.state == "seed":
				k = 0.6
			else:
				k = minf(1.0, 0.2 + u.t * 2.0) if u.t < 0.4 and u.t > 0.0 else 1.0
			ms.set_instance_transform(ns[ty], Transform3D(b.scaled(Vector3.ONE * k), u.pos - o))
			ns[ty] += 1
			continue
		if n[ty] >= DRAW_MAX or nf >= DRAW_MAX:
			continue
		var tr := _pose(u)
		var ground: float = u.pos.y
		tr.origin += u.pos - o
		_mm["b_" + ty].multimesh.set_instance_transform(n[ty], tr)
		n[ty] += 1
		var ft := tr
		if u.blink < 0.0:
			# a blink squeezes the face round eye height
			ft = tr * Transform3D(Basis.from_scale(Vector3(1, 0.12, 1)), Vector3(0, 0.46, 0))
		mface.set_instance_transform(nf, ft)
		nf += 1
		# the ground disc: squad colour while following, a plain shadow otherwise
		if u.state == "thrown" or u.state == "knocked":
			ground = _gy(u.pos)
		var dc := Color(0.05, 0.05, 0.12, 0.35)
		var ds := 0.95
		if u.captain != null and u.state == "follow":
			dc = u.captain.col
			dc.a = 0.55
			ds = 1.05
		elif u.state == "idle":
			var pulse := 0.5 + 0.5 * sin(_time * 3.0 + u.seed * 6.0)
			dc = Color(1, 1, 1, 0.22 + 0.2 * pulse)      # waiting: whistle me!
		mdisc.set_instance_transform(nd, Transform3D(Basis.from_scale(Vector3(ds, 1, ds)), Vector3(u.pos.x, ground + 0.06, u.pos.z) - o))
		mdisc.set_instance_color(nd, dc)
		nd += 1
	for ty in TYPES:
		_mm["b_" + ty].multimesh.visible_instance_count = n[ty]
		_mm["s_" + ty].multimesh.visible_instance_count = ns[ty]
	mface.visible_instance_count = nf
	mdisc.visible_instance_count = nd
	for k in _mm:
		var mi: MultiMeshInstance3D = _mm[k]
		if mi.global_position != o:
			mi.global_position = o


## Waddle, bounce, squash: a whole little performance from one transform.
func _pose(u: Unit) -> Transform3D:
	var sc: Vector3 = Models.SHAPE[u.type]
	var y := 0.0
	var roll := 0.0
	var lean := 0.0
	var sq: float = u.sq
	match u.state:
		"thrown":
			lean = clampf(-u.vel.y * 0.05, -0.5, 0.6)
			roll = 0.0
			if u.join == null:
				lean += u.t * 9.0 if u.t < 0.7 else 0.0
		"knocked":
			if u.vel != Vector3.ZERO:
				lean = u.t * 11.0
			else:
				roll = sin(u.t * 9.0) * 0.16
				sq = -0.2
		"work":
			# headbutt, headbutt
			var b := sin(u.ph + u.seed * 6.0)
			lean = 0.25 + 0.45 * maxf(0.0, b)
			y = maxf(0.0, -b) * 0.18
		"carry":
			lean = -0.12
			y = absf(sin(u.ph)) * 0.06
			roll = sin(u.ph) * 0.1
		"panic":
			y = absf(sin(u.ph)) * 0.3
			roll = sin(u.ph * 0.5) * 0.35
			if u.hurt == "water":
				y = -0.45 + sin(u.t * 9.0) * 0.12
		_:
			var k := clampf(u.moved / 5.0, 0.0, 1.0)
			if k > 0.05:
				roll = sin(u.ph) * 0.2 * k
				y = absf(sin(u.ph)) * 0.14 * k
				lean = 0.16 * k
			else:
				# idling: breathe, sway, now and then a little hop
				var t: float = _time * (1.6 + u.seed * 0.5) + u.seed * 30.0
				sq += sin(t * 1.7) * 0.03
				roll = sin(t) * 0.07
				if u.state == "idle":
					var h := fmod(t, 7.0)
					if h < 0.4:
						y = sin(h / 0.4 * PI) * 0.35
	if u.hop > 0.0:
		y += absf(sin(u.hop * 12.0)) * 0.3
	sc = Vector3(sc.x * (1.0 - sq * 0.5), sc.y * (1.0 + sq), sc.z * (1.0 - sq * 0.5))
	var pivot := Vector3(0, 0.4, 0)
	var bas := Basis(Vector3.UP, u.yaw) * Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, roll) * Basis.from_scale(sc)
	if u.state == "thrown" or u.state == "knocked":
		return Transform3D(bas, pivot - bas * pivot + Vector3(0, y, 0))
	return Transform3D(bas, Vector3(0, y, 0))


# ------------------------------------------------------------------ the map

## A cached 1 m grid of the island's walkable() and ground_y(), one layer per
## type plus "all" (ground everybody can walk). Native A* over it. Re-sampled
## a little per frame, nearest to the captains first, after nav_changed.
class Nav extends RefCounted:
	const CH := 10                   # chunk size in cells
	const KINDS := ["toasty", "soggy", "zippy", "all"]
	const STEP := 0.8                # biggest height step between neighbour cells
	var isle: Node3D
	var r := 100
	var w := 200
	var org := Vector3.ZERO
	var h := PackedFloat32Array()
	var ok := {}                     # kind -> PackedByteArray: walkable() here
	var astar := {}                  # kind -> AStarGrid2D
	var queue: Array = []            # chunks waiting to be sampled
	var built := false
	var sampled := 0
	var _order_t := 0
	var _spent := 0                  # path usec this frame
	var _frame := -1
	var _cache := {}
	var paths_made := 0

	func setup(i: Node3D) -> void:
		isle = i
		if "NAV_R" in i:
			r = int(i.NAV_R)
		w = r * 2
		h.resize(w * w)
		h.fill(0.0)
		for k in KINDS:
			var b := PackedByteArray()
			b.resize(w * w)
			ok[k] = b
			var a := AStarGrid2D.new()
			a.region = Rect2i(0, 0, w, w)
			a.cell_size = Vector2.ONE
			a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
			a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
			a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
			a.update()
			a.fill_solid_region(Rect2i(0, 0, w, w), true)
			astar[k] = a
		dirty()

	func dirty() -> void:
		queue.clear()
		var n := w / CH
		for cz in n:
			for cx in n:
				queue.append(Vector2i(cx, cz))
		_order_t = 0
		_cache.clear()

	## Sample everything now (entering in a hurry, tests).
	func finish() -> void:
		org = isle.global_position - Vector3(0.5, 0, 0.5)      # cell centres on whole metres, as the island's own grid
		while not queue.is_empty():
			_chunk(queue.pop_back())
		built = true

	func tick(near: Array, budget_us: int) -> void:
		org = isle.global_position - Vector3(0.5, 0, 0.5)      # cell centres on whole metres, as the island's own grid
		if queue.is_empty():
			return
		if _order_t <= 0:
			_order_t = 30
			var at: Array = []
			for p in near:
				at.append((p - org + Vector3(r, 0, r)) / float(CH))
			var key := func(c: Vector2i) -> float:
				var d := 1e9
				for p in at:
					d = minf(d, Vector2(c.x + 0.5 - p.x, c.y + 0.5 - p.z).length_squared())
				return d
			queue.sort_custom(func(a, b): return key.call(a) > key.call(b))   # nearest last (pop_back)
		_order_t -= 1
		var t0 := Time.get_ticks_usec()
		while not queue.is_empty() and Time.get_ticks_usec() - t0 < budget_us:
			_chunk(queue.pop_back())
		if queue.is_empty():
			built = true
			_cache.clear()

	func _chunk(c: Vector2i) -> void:
		sampled += 1
		var bt: PackedByteArray = ok["toasty"]
		var bs: PackedByteArray = ok["soggy"]
		var bz: PackedByteArray = ok["zippy"]
		var ba: PackedByteArray = ok["all"]
		var x0 := c.x * CH
		var z0 := c.y * CH
		for z in range(z0, z0 + CH):
			for x in range(x0, x0 + CH):
				var i := z * w + x
				var lx := float(x - r)
				var lz := float(z - r)
				var a := bool(isle.walkable(lx, lz, "toasty"))
				var b := bool(isle.walkable(lx, lz, "soggy"))
				var d := bool(isle.walkable(lx, lz, "zippy"))
				bt[i] = 1 if a else 0
				bs[i] = 1 if b else 0
				bz[i] = 1 if d else 0
				ba[i] = 1 if a and b and d else 0
				h[i] = float(isle.ground_y(lx, lz))
		ok["toasty"] = bt
		ok["soggy"] = bs
		ok["zippy"] = bz
		ok["all"] = ba
		# a cell is closed to walking if it isn't walkable, or sits at the foot of
		# a step too high to climb (checked one cell past the chunk's edges too)
		for z in range(maxi(0, z0 - 1), mini(w, z0 + CH + 1)):
			for x in range(maxi(0, x0 - 1), mini(w, x0 + CH + 1)):
				var i := z * w + x
				for k in KINDS:
					var arr: PackedByteArray = ok[k]
					var solid := arr[i] == 0
					if not solid:
						var y := h[i] + STEP
						if (x > 0 and arr[i - 1] == 1 and h[i - 1] > y) or (x < w - 1 and arr[i + 1] == 1 and h[i + 1] > y) or (z > 0 and arr[i - w] == 1 and h[i - w] > y) or (z < w - 1 and arr[i + w] == 1 and h[i + w] > y):
							solid = true
					(astar[k] as AStarGrid2D).set_point_solid(Vector2i(x, z), solid)

	func cell(p: Vector3) -> Vector2i:
		return Vector2i(floori(p.x - org.x) + r, floori(p.z - org.z) + r)

	func inside(p: Vector3) -> bool:
		var c := cell(p)
		return c.x >= 0 and c.y >= 0 and c.x < w and c.y < w

	## walkable() for this type here (world point), from the cache.
	func raw(p: Vector3, kind: String) -> bool:
		var x := floori(p.x - org.x) + r
		var z := floori(p.z - org.z) + r
		if x < 0 or z < 0 or x >= w or z >= w:
			return false
		return ok[kind][z * w + x] == 1

	## Open for walking (A*): walkable and not against a step.
	func open(p: Vector3, kind: String) -> bool:
		var c := cell(p)
		if c.x < 0 or c.y < 0 or c.x >= w or c.y >= w:
			return false
		return not (astar[kind] as AStarGrid2D).is_point_solid(c)

	func ground(p: Vector3) -> float:
		return org.y + float(isle.ground_y(p.x - org.x - 0.5, p.z - org.z - 0.5))

	func _hy(p: Vector3) -> float:
		return h[(floori(p.z - org.z) + r) * w + floori(p.x - org.x) + r]

	## May a Pikpik step from a to b? Walkable, and no big step up or down.
	## (Someone standing on bad ground may shuffle to anywhere that's no worse.)
	func can_step(a: Vector3, b: Vector3, kind: String) -> bool:
		if not inside(b):
			return false
		if cell(a) == cell(b):
			return true
		if not raw(b, kind):
			return false
		return absf(_hy(b) - _hy(a)) < 1.0 or not raw(a, kind)

	## Is the straight line a -> b clear for a body about 0.6 m wide?
	func clear(a: Vector3, b: Vector3, kind: String) -> bool:
		var dx := b.x - a.x
		var dz := b.z - a.z
		var l := sqrt(dx * dx + dz * dz)
		if l < 0.3:
			return true
		if l > 45.0:
			return false
		var g: AStarGrid2D = astar[kind]
		var n := int(ceil(l / 0.6))
		var ox := -dz / l * 0.28
		var oz := dx / l * 0.28
		var ax := a.x - org.x + r
		var az := a.z - org.z + r
		var last := h[_idx(cell(a))]           # its own height: a step up out of a hollow counts too
		for i in range(1, n + 1):
			var t := float(i) / n
			var x := ax + dx * t
			var z := az + dz * t
			var c1 := Vector2i(floori(x + ox), floori(z + oz))
			var c2 := Vector2i(floori(x - ox), floori(z - oz))
			if c1.x < 0 or c1.y < 0 or c1.x >= w or c1.y >= w or c2.x < 0 or c2.y < 0 or c2.x >= w or c2.y >= w:
				return false
			if g.is_point_solid(c1) or (c1 != c2 and g.is_point_solid(c2)):
				return false
			var y := h[c1.y * w + c1.x]
			if absf(y - last) > STEP + 0.2:
				return false
			last = y
		return true

	## The nearest open spot to p for this type (rings outward), preferring the
	## side `from` is on. Falls back to `from`.
	func open_near(p: Vector3, kind: String, from: Vector3) -> Vector3:
		if open(p, kind):
			return Vector3(p.x, ground(p), p.z)
		var best := from
		var bd := 1e9
		for ring in range(1, 9):
			for k in 8 + ring * 4:
				var a := TAU * k / (8 + ring * 4)
				var q := p + Vector3(sin(a), 0, cos(a)) * float(ring)
				if open(q, kind):
					var d := q.distance_squared_to(p) + q.distance_squared_to(from) * 0.25
					if d < bd:
						bd = d
						best = q
			if bd < 1e8:
				break
		return Vector3(best.x, ground(best), best.z)

	## Paths are shared and rationed (about 1 ms of searching per frame).
	func budget_ok() -> bool:
		var f := Engine.get_physics_frames()
		if f != _frame:
			_frame = f
			_spent = 0
		return _spent < 1000

	## A* from a to b (world points, at cell centres). Ends as near as it can.
	func path(a: Vector3, b: Vector3, kind: String) -> PackedVector3Array:
		budget_ok()
		var g: AStarGrid2D = astar[kind]
		var ca := _free_cell(cell(a), g, h[_idx(cell(a))])
		var cb := _free_cell(cell(b), g, b.y - org.y)
		var out := PackedVector3Array()
		if ca.x < 0 or cb.x < 0:
			return out
		var key := [kind, ca / 2, cb / 2]
		var now := Time.get_ticks_msec()
		var hit = _cache.get(key)
		if hit != null and now - int(hit[1]) < 500:
			return hit[0]
		var bad := [kind, ca / 4, cb / 4, "no way"]
		hit = _cache.get(bad)
		if hit != null and now - int(hit[1]) < 1500:
			return hit[0]
		var t0 := Time.get_ticks_usec()
		var ids := g.get_id_path(ca, cb, true)
		for c in ids:
			out.append(Vector3(c.x - r + 0.5 + org.x, 0.0, c.y - r + 0.5 + org.z))
		if ids.is_empty() or ids[-1] != cb:
			_cache[bad] = [out, now]
		_spent += Time.get_ticks_usec() - t0
		paths_made += 1
		if _cache.size() > 200:
			_cache.clear()
		_cache[key] = [out, now]
		return out

	func _idx(c: Vector2i) -> int:
		return clampi(c.y, 0, w - 1) * w + clampi(c.x, 0, w - 1)

	## c itself, or the nearest open cell within 4, about the same height.
	func _free_cell(c: Vector2i, g: AStarGrid2D, y: float) -> Vector2i:
		c = Vector2i(clampi(c.x, 0, w - 1), clampi(c.y, 0, w - 1))
		if not g.is_point_solid(c):
			return c
		var best := Vector2i(-1, -1)
		var bd := 1e9
		for dz in range(-4, 5):
			for dx in range(-4, 5):
				var q := c + Vector2i(dx, dz)
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= w or g.is_point_solid(q):
					continue
				var d := float(dx * dx + dz * dz) + absf(h[q.y * w + q.x] - y) * 6.0
				if d < bd:
					bd = d
					best = q
		return best
