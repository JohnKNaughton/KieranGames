extends Node3D
## BIOSLOP mission base (CORE). LEVELS extend it: `extends "res://scripts/bs_mission.gd"`.
## Override build_steps() to return Callables; bs_main runs one per frame behind the
## mission card, then calls begin(). Fill `events` (any order; sorted by x at begin).
##   var main            the bs_main (set before build_steps runs)
##   title, subtitle, music (bs_music theme id), length (m), spawn (Vector3), events
##   biome (a Kit.style name), cam_floor (camera centre never goes below; default -1e9)
##   checkpoint_x        last checkpoint passed
## Events fire when the camera's right edge passes e.x (see BIOSLOP.md for the table).
## Extra optional event fields CORE understands:
##   wave:  foes[i].delay (s), foes[i].opts (Dictionary passed to Enemies.spawn)
##          foes[i].squad (formation name) + .n (default 5): a flying squadron via
##          Enemies.squadron(kind, squad, Vector3(x, y, 0), n, opts) when bs_enemies has it,
##          else n single foes in a row (1.6 m apart)
##   lock:  "w" (default: current view width), "until": "clear" | "boss" | seconds
##   cam:   "floor" (sets cam_floor); "ceil" (sets cam_ceil: the climb top); "zoom": 1.5 (= 50% wider) for the rest of the mission,
##          or with "x0","x1" only while the players' centre is between them (a zoom zone).
##          (A cam event with "zoom" and no "mode" keeps the current mode.)
##   say:   "who" defaults to "RADIO"
##   call:  {"type": "call", "x": .., "fn": Callable}   run any code at that x
## Vertical sections: an event with "trigger_y" (or a "y" and no "x") fires when the
## camera's TOP edge reaches that height instead (any cam mode; meant for y_up / auto_y).
## Its own x/y fields still place things (e.g. a crate at x, y). Kept in their own queue.
## Hooks you may override: on_begin(), on_event(e) -> bool (return true if you handled
## a custom type), on_clear().
## Helpers: medium_at(pos), ground_y(x), add_medium(kind, rect), spawn_foe(kind, at, opts),
## live_foes() -> int, pending_spawns() -> int.

const Kit = preload("res://scripts/bs_kit.gd")

var main: Node
var title := "SANDBOX"
var subtitle := ""
var music := "m1"
var length := 200.0
var spawn := Vector3(2, 1, 0)
var events: Array = []
var biome := "beach"
var cam_floor := -1.0e9
var cam_ceil := 1.0e9          # camera centre never goes above (y_up/auto_y climb top)
var checkpoint_x := 0.0
var default_medium := "air"

var media: Array = []          # [[kind, Rect2]] later wins
var ev_i := 0
var yev: Array = []            # y-triggered events (sorted by trigger height)
var yev_i := 0
var started := false
var cleared := false
var t := 0.0
var _sched: Array = []         # [{t, kind, at, opts}]
var _lock := {}                # active lock event
var _lock_t := 0.0
var boss: Node = null
var boss_done := false
var _ray := PhysicsRayQueryParameters3D.new()


func build_steps() -> Array:
	return []


static func _trig_y(e: Dictionary) -> float:
	if e.has("trigger_y"):
		return float(e["trigger_y"])
	return float(e.get("y", 0.0))


static func _is_yev(e: Dictionary) -> bool:
	return e.has("trigger_y") or (e.has("y") and not e.has("x"))


func begin() -> void:
	var xs: Array = []
	yev = []
	for e in events:
		if _is_yev(e):
			yev.append(e)
		else:
			xs.append(e)
	events = xs
	events.sort_custom(func(a, b): return float(a.get("x", 0.0)) < float(b.get("x", 0.0)))
	yev.sort_custom(func(a, b): return _trig_y(a) < _trig_y(b))
	ev_i = 0
	yev_i = 0
	started = true
	if main != null and main.cam != null:
		main.cam.floor_y = cam_floor
		main.cam.ceil_y = cam_ceil
	on_begin()


func on_begin() -> void:
	pass


func on_event(_e: Dictionary) -> bool:
	return false


func on_clear() -> void:
	pass


# ---------------------------------------------------------------- queries

func add_medium(kind: String, rect: Rect2) -> void:
	media.append([kind, rect])


func medium_at(pos: Vector3) -> String:
	var p2 := Vector2(pos.x, pos.y)
	for i in range(media.size() - 1, -1, -1):
		var md: Array = media[i]
		if (md[1] as Rect2).has_point(p2):
			return md[0]
	return default_medium


func ground_y(x: float) -> float:
	if not is_inside_tree():
		return 0.0
	_ray.from = Vector3(x, 300.0, 0)
	_ray.to = Vector3(x, -300.0, 0)
	_ray.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return -50.0
	return (hit["position"] as Vector3).y


func live_foes() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		var al = e.get("alive")
		if al == null or bool(al):
			n += 1
	return n


func pending_spawns() -> int:
	return _sched.size()


func spawn_foe(kind: String, at: Vector3, opts: Dictionary = {}) -> Node3D:
	return main.spawn_enemy(kind, at, opts) if main != null else null


## a formation of flying foes (FOES' Enemies.squadron) or n singles as a fallback
func spawn_squad(kind: String, squad: String, at: Vector3, n: int = 5, opts: Dictionary = {}) -> void:
	var path := "res://scripts/bs_enemies.gd"
	if ResourceLoader.exists(path):
		var E = load(path)
		if E is Script and _script_has(E as Script, "squadron"):
			E.squadron(kind, squad, at, n, opts)
			return
	for i in maxi(1, n):
		spawn_foe(kind, at + Vector3(i * 1.6, 0, 0), opts)


func _script_has(sc: Script, fn: String) -> bool:
	for m in sc.get_script_method_list():
		if String((m as Dictionary).get("name", "")) == fn:
			return true
	return false


func _spawn_entry(fd: Dictionary, at: Vector3) -> void:
	if fd.has("squad"):
		spawn_squad(String(fd.get("kind", "")), String(fd["squad"]), at, int(fd.get("n", 5)), fd.get("opts", {}))
	else:
		spawn_foe(String(fd.get("kind", "")), at, fd.get("opts", {}))


# ---------------------------------------------------------------- runner

func _physics_process(delta: float) -> void:
	if not started or main == null or cleared:
		return
	t += delta
	var edge: float = main.cam.right_edge() if main.cam != null else 0.0
	while ev_i < events.size() and float((events[ev_i] as Dictionary).get("x", 0.0)) <= (edge if _lock.is_empty() else minf(edge, float(main.cam.lock_x1) + 0.5)):
		var e: Dictionary = events[ev_i]
		ev_i += 1
		run_event(e)
		if cleared:
			return
	if main.cam != null:
		var top: float = main.cam.top_edge()
		while yev_i < yev.size() and _trig_y(yev[yev_i]) <= top:
			var ye: Dictionary = yev[yev_i]
			yev_i += 1
			run_event(ye)
			if cleared:
				return
	# scheduled spawns
	if not _sched.is_empty():
		var keep: Array = []
		for s in _sched:
			if t >= float(s["t"]):
				_spawn_entry(s["fd"], s["at"])
			else:
				keep.append(s)
		_sched = keep
	# lock release
	if not _lock.is_empty():
		var until = _lock.get("until", "clear")
		var done := false
		if until is String and until == "clear":
			done = _sched.is_empty() and live_foes() == 0 and t - _lock_t > 0.5
		elif until is String and until == "boss":
			done = boss_done
		else:
			done = t - _lock_t >= float(until)
		if done:
			_lock = {}
			main.cam.unlock()
			main.on_unlock()


func run_event(e: Dictionary) -> void:
	var typ := String(e.get("type", ""))
	if on_event(e):
		return
	match typ:
		"wave":
			for f in e.get("foes", []):
				var fd: Dictionary = f
				var at := Vector3(float(fd.get("x", e.get("x", 0.0))), float(fd.get("y", 0.0)), 0)
				var d := float(fd.get("delay", 0.0))
				if d <= 0.0:
					_spawn_entry(fd, at)
				else:
					_sched.append({"t": t + d, "fd": fd, "at": at})
		"lock":
			var r: Rect2 = main.screen_rect()
			var x1 := float(e.get("x", r.end.x))
			var w := float(e.get("w", r.size.x))
			_lock = e
			_lock_t = t
			main.cam.lock(x1 - w, x1)
			main.on_lock(e)
		"vehicle":
			main.spawn_vehicle(String(e.get("kind", "")), Vector3(float(e.get("x", 0.0)), float(e.get("y", 0.0)), 0))
		"crate":
			Kit.crate(self, float(e.get("x", 0.0)), float(e.get("y", ground_y(float(e.get("x", 0.0))))), String(e.get("item", "")))
		"captive":
			main.spawn_captive(String(e.get("item", "")), Vector3(float(e.get("x", 0.0)), float(e.get("y", 0.0)), 0))
		"checkpoint":
			checkpoint_x = float(e.get("x", 0.0))
			main.on_checkpoint(checkpoint_x)
		"medium":
			add_medium(String(e.get("kind", "air")), Rect2(float(e.get("x0", 0.0)), -10000.0, float(e.get("x1", 0.0)) - float(e.get("x0", 0.0)), 20000.0))
		"cam":
			if e.has("mode") or not e.has("zoom"):
				main.cam.set_mode(String(e.get("mode", "x")), float(e.get("speed", 0.0)))
			if e.has("zoom"):
				if e.has("x0") and e.has("x1"):
					var zx0 := float(e["x0"])
					Kit.cam_zone(self, Rect2(zx0, -1.0e5, float(e["x1"]) - zx0, 2.0e5), float(e["zoom"]))
				else:
					main.cam.zoom = float(e["zoom"])
			if e.has("floor"):
				cam_floor = float(e["floor"])
				main.cam.floor_y = cam_floor
			if e.has("ceil"):
				cam_ceil = float(e["ceil"])
				main.cam.ceil_y = cam_ceil
		"boss":
			var arena: Rect2 = e.get("arena", Rect2(float(e.get("x", 0.0)) - 30.0, 0.0, 30.0, 17.0))
			if _lock.is_empty():
				_lock = {"type": "lock", "until": "boss"}
				_lock_t = t
				main.cam.lock(arena.position.x, arena.end.x)
				main.on_lock(_lock)
			elif String(str(_lock.get("until", ""))) == "clear":
				_lock["until"] = "boss"
			boss_done = false
			boss = main.spawn_boss(String(e.get("id", "")), arena)
			if boss == null:
				_lock["until"] = "clear"   # stand-in big dummy: unlock when it pops
			elif boss.has_signal("defeated"):
				boss.connect("defeated", _on_boss_defeated)
		"say":
			main.say(String(e.get("text", "")), String(e.get("who", "RADIO")))
		"call":
			var fn = e.get("fn")
			if fn is Callable and (fn as Callable).is_valid():
				(fn as Callable).call()
		"end":
			cleared = true
			on_clear()
			main.mission_clear()


func _on_boss_defeated(_a = null, _b = null) -> void:
	boss_done = true
	if main != null:
		main.on_boss_defeated(boss)
