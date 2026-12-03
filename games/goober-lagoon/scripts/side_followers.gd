extends Node
## Monkey followers. Befriended Monkeyshine monkeys can be asked along
## (talk to one: "Want to come along?"). Up to MAX of them trail behind Wren in
## a loose line, copy her fancy moves a beat later, ride Old Rudder's deck with
## her, and wait outside Keeps and the Citadel. Talk to a follower to send it
## home. Flags: mk_follow_<i> (saved, restored on load).
## Spawned by side_content.gd; the Monkey class (monkey_island.gd) calls drive().

const MAX := 4
const TELEPORT_DIST := 25.0
const MOVES := ["triple_jump", "backflip", "sideflip", "long_jump", "wall_kick", "ground_pound", "dive"]

static var inst = null

var followers: Array = []      # Monkey nodes, in trailing order
var _last := {}                # fallback move watcher state
var _was_boat := false
var _hooked := false
var changes := 0               # bumped on recruit/dismiss (perf_cull re-collects its roots)
var idle_t := 0.0              # how long Wren has stood still (followers sit down)
var quip_t := 40.0
const QUIPS := [
	"Ook? (It points at a seagull. It wants that seagull.)",
	"Eee! (It found a shell. It's wearing the shell now.)",
	"Ook ook. (It's homesick for bananas. It'll be fine.)",
	"Hoo-hoo! (It waves at a fish. The fish does not wave back.)",
]


func _ready() -> void:
	inst = self
	call_deferred("_restore")


func _exit_tree() -> void:
	if inst == self:
		inst = null


## Re-recruit the monkeys that were following when the game was saved.
func _restore() -> void:
	var isle = _isle()
	if isle == null:
		return
	for m in isle.monkeys:
		if Game.flag("mk_follow_%d" % m.idx) and m.friend:
			_add(m)
			var p = Game.player
			if p and is_instance_valid(p):
				m.global_position = p.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))


static func _isle():
	var w = Game.main.world if Game.main and "world" in Game.main else null
	return w.monkey_isle if w and "monkey_isle" in w else null


static func count() -> int:
	return inst.followers.size() if inst else 0


static func is_following(m) -> bool:
	return inst != null and m in inst.followers


static func recruit(m) -> bool:
	if inst == null or count() >= MAX or is_following(m):
		return false
	Game.set_flag("mk_follow_%d" % m.idx)
	inst._add(m)
	return true


static func dismiss(m) -> void:
	if inst == null:
		return
	Game.set_flag("mk_follow_%d" % m.idx, false)
	inst.followers.erase(m)
	m.following = false
	if m.isle and m.get_parent() != m.isle:
		m.reparent(m.isle)
	inst.changes += 1
	m.go_home()


func _add(m) -> void:
	if m in followers:
		return
	followers.append(m)
	m.following = true
	# travel under this (never-culled) node, not under Monkeyshine, which is
	# hidden by perf_cull when Wren sails far away
	var host: Node = Game.main if Game.main else self
	if m.get_parent() != host:
		m.reparent(host)
	m.visible = true
	if m.has_meta("_culled"):
		m.remove_meta("_culled")
	changes += 1


# ------------------------------------------------------------------ per frame

func _process(_delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p):
		return
	if not _hooked:
		_hooked = true
		if p.has_signal("move_performed"):
			p.connect("move_performed", _on_move)
	if not p.has_signal("move_performed"):
		_watch(p)
	var hs := Vector2(p.velocity.x, p.velocity.z).length()
	idle_t = idle_t + _delta if hs < 0.3 and not p.in_boat else 0.0
	quip_t -= _delta
	if quip_t <= 0.0:
		quip_t = randf_range(40.0, 70.0)
		var isle = _isle()
		if not followers.is_empty() and Game.lock_count == 0 and Game.hud and (isle == null or not isle.near_player()):
			var m = followers.pick_random()
			var lines: Array = QUIPS.duplicate()
			if isle:
				lines.append_array(isle.MOODS[m.idx][1])
			Game.hud.toast("%s: %s" % [m.monkey_name(), str(lines.pick_random())], 3.0)
	if p.in_boat != _was_boat:
		_was_boat = p.in_boat
		for m in followers:
			m.perform("hop", 0.1 + followers.find(m) * 0.12)


## Fallback when the player has no move_performed signal: watch her state.
func _watch(p) -> void:
	var am := str(p.get("air_move")) if "air_move" in p else ""
	var jc := int(p.get("jump_chain")) if "jump_chain" in p else 0
	var st := str(p.state)
	if am != str(_last.get("am", "")) and am != "":
		_on_move({"backflip": "backflip", "sideflip": "sideflip", "long": "long_jump", "wallkick": "wall_kick"}.get(am, am))
	if jc == 3 and int(_last.get("jc", 0)) != 3:
		_on_move("triple_jump")
	if st != str(_last.get("st", "")):
		if st == "pound":
			_on_move("ground_pound")
		elif st == "dive":
			_on_move("dive")
	_last = {"am": am, "jc": jc, "st": st}


## Names from player.gd's move_performed -> the mini move a monkey copies.
const MOVE_MAP := {"jump3": "triple_jump", "jump2": "hop", "long": "long_jump", "wallkick": "wall_kick", "pound": "ground_pound", "hover": "hop", "rocket": "triple_jump"}


func _on_move(move: String) -> void:
	move = str(MOVE_MAP.get(move, move))
	if move == "jump1":
		return
	for i in followers.size():
		followers[i].perform(move, 0.25 + i * 0.18)


## Where follower `m` wants to be, and whether it should hold still (Wren is
## inside a Keep or the Citadel: it waits outside).
static func target_for(m) -> Dictionary:
	var p = Game.player
	var rank: int = inst.followers.find(m) if inst else 0
	if p.in_boat and Game.boat:
		var b: Node3D = Game.boat
		var slot := Vector3(-0.6 + 0.6 * (rank % 3), 0.75, 2.0 + 0.65 * float(rank / 3))   # floorboards forward of the mast
		return {"pos": b.to_global(slot), "yaw": b.global_rotation.y, "snap": true}
	if _inside_dungeon(p):
		return {"hold": true}
	var fwd := Vector3(sin(p.model.global_rotation.y), 0, cos(p.model.global_rotation.y)) if "model" in p and p.model else Vector3.FORWARD
	var side := Vector3(fwd.z, 0, -fwd.x)
	var want: Vector3 = p.global_position - fwd * (1.8 + 1.3 * rank) + side * (0.7 if rank % 2 == 0 else -0.7)
	return {"pos": want}


static func _inside_dungeon(p) -> bool:
	var pos: Vector3 = p.global_position
	if str(Game.island_kinds.get(Game.cell_of(pos), "")) == "keep" and pos.y > 25.0:
		return true
	if Game.flag("final_boss_active") or (Game.flag("citadel_up") and Vector2(pos.x - 160.0, pos.z - 160.0).length() < 140.0 and pos.y > 20.0):
		return true
	return false


## Called by Monkey._process while following.
static func drive(m, delta: float) -> void:
	var p = Game.player
	if p == null or not is_instance_valid(p) or inst == null:
		return
	if m.has_meta("ms_ball"):
		return   # Monkeysphere Island: rolling in its own ball
	var tgt := target_for(m)
	if tgt.get("hold", false):
		return
	var want: Vector3 = tgt["pos"]
	if tgt.get("snap", false):
		m.global_position = m.global_position.lerp(want, 1.0 - exp(-18.0 * delta))
		m.rotation.y = lerp_angle(m.rotation.y, float(tgt["yaw"]), 1.0 - exp(-8.0 * delta))
		return
	# stand on the ground (or bob in the sea)
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(want + Vector3(0, 3.0, 0), want - Vector3(0, 8.0, 0), 1)
	var hit := space.intersect_ray(q)
	want.y = float(hit.position.y) if hit else maxf(Game.WATER_Y - 0.3, want.y - 2.0)
	var d: float = m.global_position.distance_to(want)
	if d > TELEPORT_DIST:
		m.global_position = want
		m.perform("hop", 0.0)
		return
	# Wren standing still for a while: sit down and wait
	if inst.idle_t > 2.5 and d < 1.5:
		m.model.scale = m.model.scale.lerp(Vector3(1.1, 0.8, 1.1), 1.0 - exp(-6.0 * delta)) if m.anim_t < 0.0 else m.model.scale
	elif m.anim_t < 0.0:
		m.model.scale = m.model.scale.lerp(Vector3.ONE, 1.0 - exp(-8.0 * delta))
	var k := 1.0 - exp(-(3.0 if d < 6.0 else 6.0) * delta)
	var np: Vector3 = m.global_position.lerp(want, k)
	m.global_position = np
	var mv := Vector2(want.x - np.x, want.z - np.z)
	if mv.length() > 0.2:
		m.rotation.y = lerp_angle(m.rotation.y, atan2(mv.x, mv.y), 1.0 - exp(-8.0 * delta))
