extends "res://scripts/bs_vehicle.gd"
## Flapcopter (D1 / D2 desert): an ornithopter dragonfly. 1-2 seats, flies 8-way but sinks
## slowly when you let go. ✕ FLAP (a burst up), □ nose gun, ○ drops a goo bomb.
## Seat 2: tail gunner (stick aims 360°, □ fires blasters).

const BODY_C := Color(0.25, 0.75, 0.65)
const BODY_D := Color(0.15, 0.5, 0.5)
const BELLY := Color(1.0, 0.85, 0.35)
const GLASS := Color(0.6, 0.9, 1.0)
const WING := Color(0.85, 0.95, 1.0)
const VEIN := Color(0.35, 0.55, 0.75)
const METAL := Color(0.4, 0.4, 0.48)

var wings: Array = []      # [pivot, side, front]
var tail_gun: Node3D
var _flap := 0.0
var _flap_cd := 0.0
var flaps := 0             # tests


func _setup() -> void:
	seats = 2
	can_fly = true
	max_hp = 18.0
	box_size = Vector2(3.6, 1.9)
	speed = 9.5
	accel = 30.0
	boom_r = 4.5
	ram_speed = 24.0
	toy_weight = 0.8
	seat_pos = [Vector3(0.75, 1.05, 0.0), Vector3(-0.55, 1.15, 0.0)]
	part(body, "flap_body", _body)
	for front in [true, false]:
		for side in [1.0, -1.0]:
			var w := pivot(body, "Wing", Vector3(0.45 if front else -0.25, 1.75, 0.25 * side))
			var wm := part(w, "flap_wing_f" if front else "flap_wing_b", _wing_fn(front))
			wm.transparency = 0.35   # see-through wings: heroes behind them stay readable
			w.scale = Vector3(1, 1, side)
			wings.append([w, side, front])
	tail_gun = pivot(body, "TailGun", Vector3(-0.6, 1.95, 0))
	part(tail_gun, "flap_tailgun", _tailgun)


func _body(b: Dictionary) -> void:
	# long segmented dragonfly body (head at +x)
	CM.ball(b, 0.85, BODY_C, Vector3(0.2, 1.0, 0), Vector3(1.3, 0.85, 0.85))
	CM.box(b, Vector3(1.6, 0.25, 0.9), BELLY, Vector3(0.2, 0.42, 0))
	for k in 4:
		CM.ball(b, 0.32 - k * 0.04, BODY_D if k % 2 else BODY_C, Vector3(-1.0 - k * 0.5, 1.15 + k * 0.08, 0), Vector3(1.3, 1, 1))
	CM.box(b, Vector3(0.5, 0.5, 0.08), BODY_D, Vector3(-2.75, 1.55, 0), Vector3(0, 0, -30))
	# bubble cockpit
	CM.ball(b, 0.55, GLASS, Vector3(0.75, 1.35, 0), Vector3(1.2, 0.8, 0.9))
	# big compound eyes + grin
	for z in [0.45, -0.45]:
		CM.ball(b, 0.38, Color(0.95, 0.3, 0.4), Vector3(1.35, 1.15, z))
		CM.ball(b, 0.16, INK, Vector3(1.6, 1.2, z * 1.25))
		CM.ball(b, 0.05, Color(1, 1, 1), Vector3(1.7, 1.27, z * 1.4))
	CM.dot(b, Vector3(1.55, 0.78, 0.3), Vector3(0.6, 0, 1).normalized(), 0.2, 0.07, INK, 0.0)
	# nose gun + landing skids
	CM.cyl(b, 0.09, 0.11, 0.7, METAL, Vector3(1.85, 0.75, 0), Vector3(0, 0, -90), 8)
	for z in [0.45, -0.45]:
		CM.box(b, Vector3(1.8, 0.1, 0.1), METAL, Vector3(0.2, 0.05, z))
		CM.box(b, Vector3(0.08, 0.4, 0.08), METAL, Vector3(0.6, 0.25, z))
		CM.box(b, Vector3(0.08, 0.4, 0.08), METAL, Vector3(-0.3, 0.25, z))


func _wing_fn(front: bool) -> Callable:
	var ln := 1.7 if front else 1.45
	return func(b: Dictionary) -> void:
		CM.ball(b, 0.5, WING, Vector3(0, 0, ln * 0.5), Vector3(0.75 if front else 0.6, 0.06, ln))
		CM.box(b, Vector3(0.05, 0.05, ln), VEIN, Vector3(0.1, 0.04, ln * 0.5))


func _tailgun(b: Dictionary) -> void:
	CM.ball(b, 0.22, BODY_D, Vector3.ZERO)
	CM.cyl(b, 0.07, 0.08, 0.6, METAL, Vector3(0.35, 0, 0), Vector3(0, 0, -90), 8)


func _drive(dt: float, inp: Dictionary) -> void:
	_flap_cd -= dt
	_flap = maxf(0.0, _flap - dt)
	var vy0 := velocity.y
	free_drive(dt, inp, speed, accel)
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	if mv.y > -0.2 and mv.y < 0.3:
		# no climb held: it glides down a little (empty: it settles); a FLAP floats off slowly
		velocity.y = move_toward(vy0, -1.6 if occupied() else -5.0, (7.0 if occupied() else 14.0) * dt)
	if inp.get("jump_p", false) and _flap_cd <= 0.0:
		_flap_cd = 0.3
		_flap = 0.3
		flaps += 1
		velocity.y = maxf(velocity.y, 0.0) + 6.5
		_sfx("jump", -3.0)


func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	if i == 0:
		var mv: Vector2 = inp.get("move", Vector2.ZERO)
		var dir := Vector2(facing, clampf(mv.y, -1.0, 1.0) * 0.3).normalized()
		if inp.get("fire", false) and ready_gun(i, "nose", 0.1):
			shoot(local_pt(Vector3(2.3, 0.75, 0)), dir, "mg", p)
		if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "bomb", 0.8):
			shoot(local_pt(Vector3(0.2, 0.0, 0)), Vector2(facing * 0.25, -1.0), "shell", p)
	else:
		var a := stick_aim(i, inp, 9.0, dt)
		if inp.get("fire", false) and ready_gun(i, "tail", 0.12):
			shoot(local_pt(Vector3(-0.6, 1.95, 0)) + Vector3(a.x, a.y, 0) * 0.8, a, "blaster", p)


func _anim(dt: float) -> void:
	var rate := 26.0 if _flap > 0.0 else (16.0 if occupied() else 3.0)
	var amp := 0.75 if _flap > 0.0 else (0.45 if occupied() else 0.12)
	for w in wings:
		var pv := w[0] as Node3D
		var ph := 0.0 if bool(w[2]) else 1.4
		pv.rotation.x = float(w[1]) * sin(_t * rate + ph) * amp
	var tilt := clampf(velocity.x * facing * -0.02 + velocity.y * 0.03, -0.3, 0.3)
	body.rotation.z = lerp_angle(body.rotation.z, tilt, minf(1.0, dt * 6.0))
	if occupied():
		body.position.y = sin(_t * 4.0) * 0.08
	var a: Vector2 = gun_aim[1] if gun_aim.size() > 1 else Vector2(facing, 0)
	tail_gun.rotation.z = atan2(a.y, a.x * facing)


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" or what == "win":
		_flap = 0.6
		_pop_text("BZZZT!", BODY_C.lightened(0.3))


## AUDIO's wing buzz instead of the engine hum: on while anyone flies it, pitch = flap speed.
var _buzz_on := false


func _engine(_dt: float) -> void:
	var s = main.get("sfx") if main != null else null
	if s == null or not s.has_method("start_loop"):
		return
	var key := "flap%d" % get_instance_id()
	var want := occupied() and alive and state != "dying"
	if want and not _buzz_on:
		_buzz_on = true
		s.start_loop("flapcopter_loop", key, 0.0, self, global_position)
	elif not want and _buzz_on:
		_engine_off()
		return
	if _buzz_on:
		if s.has_method("loop_at"):
			s.loop_at(key, global_position)
		if s.has_method("loop_pitch"):
			s.loop_pitch(key, 1.3 if _flap > 0.0 else 0.8 + clampf(velocity.length() / maxf(speed, 1.0), 0.0, 1.0) * 0.3)


func _engine_off() -> void:
	if not _buzz_on:
		return
	_buzz_on = false
	var s = main.get("sfx") if main != null else null
	if s != null and s.has_method("stop_loop"):
		s.stop_loop("flap%d" % get_instance_id())
