extends Node3D
## Pikpik Island: one task the Pikpiks can do (LEVEL, agent L). Group "pik_task".
## The contract with the core (pikpik_squad.gd): task_kind, need, max_workers,
## accepts(type), slots(), work(delta, n), is_done(); carry tasks also have
## carry_to() and delivered(). The island builds these with the static makers
## and hangs its own look and callbacks on them.

const Toon = preload("res://scripts/toon.gd")

const TYPE_COL := {"toasty": Color("ff8a68"), "soggy": Color("4fe0d0"), "zippy": Color("c79bff"), "": Color("fff3cf")}

var isle                          # pikpik_island.gd
var id := ""
var task_kind := "work"           # carry | work | fight
var need := 1
var max_workers := 8
var types: Array = []             # empty = any Pikpik
var workers_now := 0              # core sets it
var done := false

# work
var effort := 4.0                 # seconds of `need` Pikpiks working
var progress := 0.0               # 0..1
var hold := false                 # a switch: only counts while it is being worked
var last_work := -100.0           # isle.clock when work() last ran
var last_tick := -100             # physics frame when work() last ran (hold switches)
var pts: Array = []               # slots, island-local
var on_progress: Callable         # (k)
var on_done: Callable
var enabled: Callable             # extra condition for accepts()

# carry
var home := Vector3.ZERO          # island-local start
var radius := 0.8                 # carriers stand round it
var dest: Callable                # () -> Vector3 (world)
var on_deliver: Callable

var label: Label3D
var label_h := 2.0
var _lab_t := 0.0
var _lab_key := ""


func _ready() -> void:
	add_to_group("pik_task")
	label = Toon.sign_label(self, "", Vector3(0, label_h, 0), 190, tint())
	label.outline_size = 44
	label.visibility_range_end = 46.0
	label.no_depth_test = true
	_label()


## The label / cue colour: the type's own, or cream when any Pikpik will do.
func tint() -> Color:
	return TYPE_COL[types[0]] if types.size() == 1 else TYPE_COL[""]


func accepts(type: String) -> bool:
	if done or not visible:
		return false
	if not types.is_empty() and not type in types:
		return false
	return not enabled.is_valid() or bool(enabled.call())


func is_done() -> bool:
	return done


func slots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if task_kind == "carry":
		for i in max_workers:
			var a := TAU * i / max_workers
			var r := Vector3(cos(a), 0, sin(a)) * radius
			# against a bank or a pool: stand closer in, where there is ground
			var k := 1.0
			while k > 0.1 and not _ground(position + r * k):
				k -= 0.25
			out.append(global_position + r * maxf(k, 0.0))
		return out
	for q in pts:
		if _ground(q):
			out.append(isle.to_global(q))
	return out


## Can this task's own Pikpiks stand here (local)?
func _ground(q: Vector3) -> bool:
	for ty in (types if not types.is_empty() else ["toasty", "soggy", "zippy"]):
		if not isle.walkable(q.x, q.z, str(ty)):
			return false
	return true


## Called by the core while n >= need Pikpiks are at work.
func work(delta: float, n: int) -> void:
	if done:
		return
	last_work = isle.clock
	last_tick = Engine.get_physics_frames()
	if hold:
		return
	progress = minf(1.0, progress + delta / effort * clampf(float(n) / need, 1.0, 1.8))
	if on_progress.is_valid():
		on_progress.call(progress)
	if progress >= 1.0:
		finish()


func finish() -> void:
	if done:
		return
	done = true
	progress = 1.0
	_label()
	if on_done.is_valid():
		on_done.call()


## Being worked right now (hold switches): worked on this physics tick or the
## last couple, so a long frame can't make a switch look let go.
func held() -> bool:
	return not done and Engine.get_physics_frames() - last_tick <= 3


func carry_to() -> Vector3:
	return dest.call() if dest.is_valid() else global_position


func delivered() -> void:
	if done:
		return
	done = true
	_label()
	if on_deliver.is_valid():
		on_deliver.call()


## Put it back as it was (load, tests): open = still to do.
func reset(is_open: bool) -> void:
	done = not is_open
	progress = 0.0 if is_open else 1.0
	last_work = -100.0
	last_tick = -100
	if task_kind == "carry":
		position = home
		visible = is_open
	if on_progress.is_valid():
		on_progress.call(progress)
	_label()


func _label() -> void:
	if label == null:
		return
	var open := not done and (not enabled.is_valid() or bool(enabled.call()))
	label.visible = open
	if open:
		var n := mini(workers_now, 99)
		label.text = ("%d/%d" % [n, need]) if n > 0 else str(need)


func _process(delta: float) -> void:
	_lab_t -= delta
	if _lab_t > 0.0:
		return
	_lab_t = 0.2
	var key := "%d|%s|%s" % [workers_now, done, not enabled.is_valid() or bool(enabled.call())]
	if key != _lab_key:
		_lab_key = key
		_label()


# ------------------------------------------------------------------ makers

## Slots in a ring.
static func ring(c: Vector3, r: float, n: int) -> Array:
	var out: Array = []
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector3(cos(a), 0, sin(a)) * r)
	return out


## Slots along a line, in rows stepping back by `back`.
static func rows(a: Vector3, b: Vector3, n: int, back: Vector3 = Vector3.ZERO, deep: int = 1) -> Array:
	var out: Array = []
	for k in deep:
		for i in n:
			var u := 0.5 if n == 1 else float(i) / (n - 1)
			out.append(a.lerp(b, u) + back * k)
	return out


static func worker(isle_, id_: String, at: Vector3, need_: int, types_: Array, pts_: Array, effort_ := 4.0) -> Node3D:
	var t = load("res://scripts/pikpik_tasks.gd").new()
	t.isle = isle_
	t.id = id_
	t.name = "Task_" + id_
	t.need = need_
	t.max_workers = pts_.size()
	t.types = types_
	t.effort = effort_
	t.position = at
	t.home = at
	for q in pts_:
		t.pts.append(Vector3(q.x, isle_.ground_y(q.x, q.z), q.z))
	return t


static func cargo(isle_, id_: String, at: Vector3, need_: int, types_: Array, radius_: float) -> Node3D:
	var t = load("res://scripts/pikpik_tasks.gd").new()
	t.isle = isle_
	t.id = id_
	t.name = "Cargo_" + id_
	t.task_kind = "carry"
	t.need = need_
	t.max_workers = need_ * 2
	t.types = types_
	t.radius = radius_
	t.home = Vector3(at.x, isle_.ground_y(at.x, at.z), at.z)
	t.position = t.home
	t.label_h = radius_ * 1.6 + 1.0
	return t
