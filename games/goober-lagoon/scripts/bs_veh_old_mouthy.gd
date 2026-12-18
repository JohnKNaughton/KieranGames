extends "res://scripts/bs_vehicle.gd"
## Old Mouthy (D1 desert): a huge, goofy sandworm. 4 seats, everyone shoots their OWN gun
## from its back (seat 1 aims along the stick's vertical, seats 2-4 aim 360°).
## Driver: stick slithers along, ✕ lunge-hop, ○ CHOMP (a big bite in front of the mouth),
## hold ▼ on the ground = BURROW (dives under the sand: can't be hurt, a bit faster; up to
## 1.6 s), let go of ▼ (or ✕) = SURFACE CHOMP: bursts up and bites everything above it.
##
## LEVELS hooks:
##   v.auto_speed = 5.0   the worm keeps slithering forward (facing) at least this fast while
##                        anyone rides it, even if the driver idles (0 = off)
##   Worm.summon(at, opts) -> Node3D   THUMPERS: no riders. Sand ripples for `warn` s at `at`
##       (ground point), then it erupts, eats every foe within `r` m of the bite (dmg each),
##       sinks and frees itself. Signals on the node: chomped(count), finished.
##       opts: warn (0.9), r (7.0), dmg (60.0), facing (1), parent (Node, default the mission)

signal chomped(count: int)
signal finished

const SKIN := Color(0.93, 0.72, 0.55)
const SKIN_D := Color(0.78, 0.52, 0.42)
const BAND := Color(0.62, 0.38, 0.36)
const LIP := Color(1.0, 0.45, 0.55)
const GUM := Color(0.55, 0.12, 0.2)
const TOOTH := Color(1.0, 0.97, 0.86)
const RUG := Color(0.25, 0.55, 0.95)
const RUG2 := Color(1.0, 0.8, 0.25)
const SAND := Color(0.95, 0.8, 0.5)
const VIS_EXTRA := 1.3     # on top of VIS_BACK: the worm is huge, so it sits deeper behind heroes
const SEGS := 6
const BURROW_MAX := 1.6
const BURROW_Y := -2.3

var auto_speed := 0.0
var no_board := false      # (LEVELS-A, marked) true = nobody can hop on (D1 finale goodbye)
var summoned := false
var head: Node3D
var mouth: Node3D
var segs: Array = []
var burrowing := false
var _burrow := 0.0
var _burrow_cd := 0.0
var _rise := 0.0
var _chomp_t := 0.0
var _grin_t := 0.0         # flourish mouth snap (cosmetic, no cooldown)
var _bite_due := -1.0
var _wig := 0.0
var _puff_t := 0.0
var _fade_list: Array = []
var _fade := 0.0
var bites := 0             # tests: chomps that landed on something
var surfaces := 0          # tests: surface chomps
# summon
var _sum_t := 0.0
var _sum_warn := 0.9
var _sum_r := 7.0
var _sum_dmg := 60.0
var _sum_bit := false
var eaten := 0             # tests: foes the summoned bite hit


func _setup() -> void:
	seats = 4
	rider_shoots = true
	heavy = true
	always_crush = true
	crush_dmg = 5.0
	toy_weight = 0.1
	bounce_k = 0.6
	max_hp = 60.0
	armor = 0.7
	box_size = Vector2(8.0, 3.4)
	speed = 7.5
	accel = 20.0
	jump_v = 11.0
	boom_r = 7.0
	ram_speed = 15.0
	seat_pos = [Vector3(1.6, 3.25, 0.0), Vector3(0.1, 3.0, 0.0), Vector3(-1.4, 2.85, 0.0), Vector3(-2.9, 2.6, 0.0)]
	flip.position.z = -VIS_BACK - VIS_EXTRA
	for i in SEGS:
		var r := _seg_r(i)
		var s := pivot(body, "Seg%d" % i, Vector3(2.0 - i * 1.5, r, 0))
		part(s, "worm_seg%d" % i, _seg_fn(i))
		segs.append(s)
	head = pivot(body, "Head", Vector3(3.1, 1.8, 0))
	part(head, "worm_head", _head)
	mouth = pivot(head, "Mouth", Vector3(1.3, 0.0, 0.55))
	mouth.rotation.y = -0.65   # the ring mouth turns toward the camera: you see the teeth, not its edge
	part(mouth, "worm_mouth", _mouth)


func _seg_r(i: int) -> float:
	return 1.55 - i * 0.15


func _seg_fn(i: int) -> Callable:
	var r := _seg_r(i)
	return func(b: Dictionary) -> void:
		CM.ball(b, r, SKIN if i % 2 == 0 else SKIN.lerp(SKIN_D, 0.35), Vector3.ZERO, Vector3(0.95, 1.0, 0.75))
		CM.torus(b, r * 0.88, r * 1.02, BAND, Vector3(0.55, 0, 0), Vector3(0, 0, 90), Vector3(1, 0.6, 0.76))
		# freckly spots on the near side
		for k in 3:
			var p := Vector3(-0.4 + k * 0.4, r * 0.35 + (k % 2) * 0.25, r * 0.7)
			CM.dot(b, p, Vector3(0, 0.2, 1).normalized(), 0.18, 0.15, SKIN_D, 0.0)
		if i <= 3:   # saddle rugs for the riders
			CM.box(b, Vector3(1.1, 0.18, r * 1.3), RUG if i % 2 == 0 else RUG2, Vector3(0, r * 0.97, 0), Vector3(0, 0, 0))
		if i == SEGS - 1:   # a silly tail tuft
			for k in 3:
				CM.cyl(b, 0.0, 0.2, 0.8, BAND, Vector3(-r - 0.2, 0.3 + k * 0.2, (k - 1) * 0.25), Vector3(0, 0, 70 + k * 10), 6)


func _head(b: Dictionary) -> void:
	CM.ball(b, 1.85, SKIN, Vector3.ZERO, Vector3(1.0, 1.0, 0.78))
	CM.torus(b, 1.55, 1.8, BAND, Vector3(-0.7, 0, 0), Vector3(0, 0, 90), Vector3(1, 0.6, 0.78))
	# googly eyes on stalks, one big one small
	for e in [[Vector3(-0.1, 1.95, 0.55), 0.5], [Vector3(0.55, 1.75, 0.25), 0.36]]:
		var p: Vector3 = e[0]
		var r: float = e[1]
		CM.cyl(b, 0.12, 0.16, 0.6, SKIN_D, p - Vector3(0, r + 0.1, 0), Vector3.ZERO, 8)
		CM.ball(b, r, Color(1, 1, 1), p)
		CM.ball(b, r * 0.45, INK, p + Vector3(r * 0.5, r * 0.1, r * 0.55))
		CM.ball(b, r * 0.14, Color(1, 1, 1), p + Vector3(r * 0.62, r * 0.3, r * 0.75))
	# drool
	CM.ball(b, 0.22, Color(0.75, 1.0, 0.6), Vector3(1.4, -1.25, 0.7), Vector3(0.8, 1.4, 0.8))


func _mouth(b: Dictionary) -> void:
	CM.torus(b, 0.85, 1.35, LIP, Vector3.ZERO, Vector3(0, 0, 90), Vector3(1, 0.7, 0.8))
	CM.cyl(b, 1.0, 1.0, 0.1, GUM, Vector3(0.05, 0, 0), Vector3(0, 0, 90), 18, Vector3(1, 1, 0.8))
	CM.cyl(b, 0.55, 0.55, 0.12, INK, Vector3(0.08, 0, 0), Vector3(0, 0, 90), 14, Vector3(1, 1, 0.8))
	# ring of goofy teeth pointing in
	for k in 12:
		var a := TAU * k / 12.0
		var p := Vector3(0.14, cos(a) * 0.98, sin(a) * 0.98 * 0.8)
		CM.cyl(b, 0.0, 0.17 if k % 3 else 0.24, 0.42 if k % 3 else 0.6, TOOTH, p, Vector3(rad_to_deg(a) + 180.0, 0, 0), 6)


# ================================================================ boarding / hits

func can_board(p: Node) -> bool:
	if summoned or no_board:   # (LEVELS-A, marked: no_board = D1's goodbye/sink, no HOP IN)
		return false
	return super.can_board(p)


func bs_hit(dmg: float, at: Vector3, kind_id: String, from: Node) -> void:
	if burrowing or summoned:
		return   # under the sand: nothing can touch it
	super.bs_hit(dmg, at, kind_id, from)


## Riders surf the sand while the worm is under it (their seat never sinks).
func seat_world(i: int) -> Vector3:
	var w := super.seat_world(i)
	return w + Vector3(0, -minf(body.position.y, 0.0), 0)


func _cue_tick(dt: float) -> void:
	if summoned or no_board:   # (LEVELS-A, marked: no_board)
		_cue.visible = false
		return
	super._cue_tick(dt)
	if _cue.visible and occupied():
		# riders on its back: the cue floats by the tail (under the worm is sand)
		_cue.position = Vector3(-facing * 5.0, 2.6 + sin(_t * 5.0) * 0.15, 0)


# ================================================================ drive

func _drive(dt: float, inp: Dictionary) -> void:
	_burrow_cd -= dt
	_chomp_t = maxf(0.0, _chomp_t - dt)
	if summoned:
		velocity.x = 0.0
		velocity.y -= GRAV * dt
		_summon_tick(dt)
		return
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var inp2 := inp
	if auto_speed > 0.0 and occupied():
		# LEVELS autopilot: always slithers forward at least this fast. Holding back can't stall or
		# turn it (QA6 L-3); it only swings the driver's gun round to shoot behind.
		inp2 = inp.duplicate()
		inp2["move"] = Vector2(facing * maxf(auto_speed / maxf(speed, 0.1), mv.x * facing), mv.y)
	ground_drive(dt, inp2, speed * (1.35 if burrowing else 1.0), jump_v)
	# burrow: hold ▼ on the ground
	if burrowing:
		_burrow += dt
		if mv.y > -0.5 or _burrow >= BURROW_MAX or inp.get("jump_p", false) or not occupied():
			_surface()
	elif mv.y < -0.6 and is_on_floor() and _burrow_cd <= 0.0 and occupied():
		burrowing = true
		_burrow = 0.0
		_rumble(true)
	# ○ CHOMP (not with ✕: that's the kamikaze)
	if inp.get("bomb_p", false) and not inp.get("jump_p", false) and _chomp_t <= 0.0 and not burrowing:
		_chomp_t = 0.75
		_bite_due = 0.14
		velocity.x += facing * 6.0
		_sfx("worm_chomp", 0.0)
	if _bite_due >= 0.0:
		_bite_due -= dt
		if _bite_due < 0.0:
			var n := _bite(local_pt(Vector3(4.9, 1.9, 0)), 3.0, 9.0 * modf("dmg", 1.0))
			if n > 0:
				bites += 1
			if main != null and main.has_method("shake"):
				main.shake(0.25)
			_pop_text("CHOMP!", LIP)


func _surface() -> void:
	burrowing = false
	_rumble(false)
	_sfx("worm_surface", 0.0)
	_burrow_cd = 0.5
	_rise = 0.45
	surfaces += 1
	velocity.y = maxf(velocity.y, 8.0)
	var n := _bite(global_position + Vector3(facing * 1.5, box_size.y + 0.5, 0), 4.8, 11.0 * modf("dmg", 1.0))
	if n > 0:
		bites += 1
	if main != null and main.has_method("shake"):
		main.shake(0.45)
	_sand_burst(global_position + Vector3(facing * 2.0, 0.3, 0), 14)
	_pop_text("SURPRISE CHOMP!", LIP)


## Hurt every slop (team 1 / unteamed hittables, like main.explode) whose box is within r of at.
func _bite(at: Vector3, r: float, dmg: float) -> int:
	var n_hit := 0
	var by: Node = driver()
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if n == self or not is_instance_valid(n) or not n.has_method("bs_box"):
			continue
		if n.get("alive") != null and not bool(n.get("alive")):
			continue
		var tm = n.get("team")
		if tm != null and int(tm) != 1:
			continue
		var rb: Rect2 = n.bs_box()
		if rb.size == Vector2.ZERO:
			continue
		var cp := Vector2(clampf(at.x, rb.position.x, rb.end.x), clampf(at.y, rb.position.y, rb.end.y))
		if cp.distance_to(Vector2(at.x, at.y)) > r:
			continue
		n.bs_hit(dmg, at, "chomp", by if by != null else self)
		if main != null and main.has_method("after_hit"):
			main.after_hit(n, true, by if by != null else self, "chomp", dmg, at, false)
		n_hit += 1
	return n_hit


## Riders: seat 0 fires along the facing (stick ▲/▼ tilts it), seats 1-3 aim 360°.
func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	var dir := Vector2(facing, 0)
	if i == 0:
		var mv: Vector2 = inp.get("move", Vector2.ZERO)
		if mv.y > 0.4:
			dir = Vector2(facing, 0.7).normalized()
		if auto_speed > 0.0 and mv.x * facing < -0.4:
			dir = Vector2(-facing, dir.y).normalized()   # autopilot: ◀ shoots behind instead of turning
	else:
		dir = stick_aim(i, inp, 10.0, dt)
	if inp.get("fire", false):
		shoot_own(p, i, dir, seat_world(i) + Vector3(dir.x, 1.1 + dir.y * 0.6, 0))


# ================================================================ summon (THUMPERS)

static func summon(at: Vector3, opts: Dictionary = {}) -> Node3D:
	var V = load("res://scripts/bs_vehicles.gd")
	var w: Node3D = V.spawn("old_mouthy", at, opts.get("parent", null))
	if w != null and w.has_method("summon_chomp"):
		w.summon_chomp(opts)
	return w


func summon_chomp(opts: Dictionary = {}) -> void:
	summoned = true
	_sum_t = 0.0
	_sum_bit = false
	_sum_warn = float(opts.get("warn", 0.9))
	_sum_r = float(opts.get("r", 7.0))
	_sum_dmg = float(opts.get("dmg", 60.0))
	facing = int(opts.get("facing", 1))
	_face_now()
	collision_layer = 0
	remove_from_group("bs_hittable")
	body.position.y = -8.0
	flip.visible = false


func _summon_tick(dt: float) -> void:
	_sum_t += dt
	var rise_end := _sum_warn + 0.35
	if _sum_t < _sum_warn:
		_puff_t -= dt
		if _puff_t <= 0.0:
			_puff_t = 0.07
			_sand_burst(global_position + Vector3(randf_range(-3.0, 3.0), 0.2, 0.3), 2)
			_rumble(true)
			if main != null and main.has_method("shake"):
				main.shake(0.06)
	elif _sum_t < rise_end:
		if _rum_on:
			_rumble(false)
			_sfx("worm_surface", 0.0)
		var k := (_sum_t - _sum_warn) / 0.35
		body.position.y = lerpf(-8.0, 0.4, ease(k, 0.4))
	elif not _sum_bit:
		_sum_bit = true
		body.position.y = 0.4
		eaten = _bite(global_position + Vector3(0, 3.0, 0), _sum_r, _sum_dmg)
		_sand_burst(global_position + Vector3(0, 0.3, 0.3), 24)
		if main != null and main.has_method("shake"):
			main.shake(0.7)
		_sfx("worm_chomp", 0.0)
		_pop_text("OLD MOUTHY!", LIP)
		chomped.emit(eaten)
	elif _sum_t < rise_end + 0.5:
		pass   # chew
	elif _sum_t < rise_end + 1.2:
		var k2 := (_sum_t - rise_end - 0.5) / 0.7
		body.position.y = lerpf(0.4, -8.0, ease(k2, 2.0))
	else:
		alive = false
		finished.emit()
		queue_free()


# ================================================================ anim

func _anim(dt: float) -> void:
	flip.rotation.y = -0.12 * signf(_flip_vis if _flip_vis != 0.0 else 1.0)   # a long body: less 3/4 swing
	_wig += dt * (2.0 + absf(velocity.x) * 0.6)
	for i in segs.size():
		var s := segs[i] as Node3D
		s.position.y = _seg_r(i) + sin(_wig - i * 0.9) * 0.18
		s.rotation.z = cos(_wig - i * 0.9) * 0.08
	var open := 0.0
	_grin_t = maxf(0.0, _grin_t - dt)
	var ct := maxf(_chomp_t, _grin_t)
	if ct > 0.0:
		open = sin(clampf((0.75 - ct) / 0.3, 0.0, 1.0) * PI)
	mouth.scale = Vector3(1.0, 1.0 + open * 0.45, 1.0 + open * 0.45)
	head.rotation.z = open * 0.25 + sin(_t * 2.2) * 0.04
	if summoned:
		var up := 1.2 if _sum_t > _sum_warn else 0.0
		body.rotation.z = up
		mouth.scale = Vector3.ONE * (1.0 + (0.4 * absf(sin(_t * 14.0)) if _sum_bit else 0.3))
		flip.visible = _sum_t >= _sum_warn
	else:
		_rise = maxf(0.0, _rise - dt)
		var target_y := BURROW_Y if burrowing else 0.0
		body.position.y = move_toward(body.position.y, target_y, dt * (9.0 if burrowing else 14.0))
		body.rotation.z = sin(_rise / 0.45 * PI) * 0.35
		if burrowing:
			_rumble(true)
			_puff_t -= dt
			if _puff_t <= 0.0:
				_puff_t = 0.06
				_sand_burst(global_position + Vector3(facing * 3.5, 0.2, 0.3), 2)
	_fade_tick(dt)


## Heroes on foot behind / inside the worm: it goes see-through so they never vanish.
func _fade_tick(dt: float) -> void:
	if _fade_list.is_empty():
		for n in flip.find_children("*", "MeshInstance3D", true, false):
			_fade_list.append(n)
	var want := 0.0
	if main != null and main.get("players") is Array:
		var r := ride_rect().grow(0.4)
		r.position.y += minf(body.position.y, 0.0)
		for p in main.get("players"):
			if is_instance_valid(p) and p.get("in_vehicle") == null and p.get("alive") != false:
				var pp: Vector3 = (p as Node3D).global_position
				if r.has_point(Vector2(pp.x, pp.y + 0.8)):
					want = 0.55
					break
	_fade = move_toward(_fade, want, dt * 4.0)
	for m in _fade_list:
		if is_instance_valid(m):
			(m as GeometryInstance3D).transparency = _fade


func faded() -> bool:
	return _fade > 0.3


func _sand_burst(at: Vector3, n: int) -> void:
	var f := _fx()
	if f == null or not f.has_method("blob"):
		return
	for k in n:
		f.blob(at + Vector3(randf_range(-0.6, 0.6), 0, 0), Vector3(randf_range(-4, 4), randf_range(4, 10), 0), randf_range(0.18, 0.4), 0.7, SAND, 18.0, 0.02, 1.0)


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" and free_seat() < 0:
		_grin_t = 0.75
		_pop_text("ALL ABOARD THE WORM!", RUG2)
	elif what == "win":
		_grin_t = 0.75
		_pop_text("BURP!", LIP)


## AUDIO's "worm_rumble" loop while it's under the sand (burrowing / a summon's ripples).
var _rum_on := false


func _rumble(on: bool) -> void:
	var s = main.get("sfx") if main != null else null
	if s == null or not s.has_method("start_loop"):
		return
	var key := "worm%d" % get_instance_id()
	if on and not _rum_on:
		_rum_on = true
		s.start_loop("worm_rumble", key, 0.0, self, global_position)
	elif on and s.has_method("loop_at"):
		s.loop_at(key, global_position)
	elif not on and _rum_on:
		_rum_on = false
		if s.has_method("stop_loop"):
			s.stop_loop(key)



## Hold ○+✕ (the ride kamikaze): Old Mouthy is a friend, not a bomb. He never blows up that way
## (also while the D1 finale is still boarding) and does a huge chomp instead, so a mashing kid
## can't skip the convoy ride (QA6 F-3).
var _no_kami_t := 0.0
var refusals := 0   # tests


func kamikaze() -> void:
	if summoned or not alive or state == "dying":
		return
	if _no_kami_t <= 0.0:
		_no_kami_t = 1.2
		refusals += 1
		_chomp_t = 0.75
		_bite_due = 0.14
		_sfx("worm_chomp", 0.0)
		_pop_text("NOT TODAY!", RUG2)


func _physics_process(dt: float) -> void:
	_no_kami_t = maxf(0.0, _no_kami_t - dt)
	super._physics_process(dt)
