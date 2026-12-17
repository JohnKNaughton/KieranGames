extends "res://scripts/bs_vehicle.gd"
## Jet Pod (M4 zero-g station): a flying gumdrop. 1 seat, 8-way free flight.
## ✕ boost roll (short dodge, can't be hit), □ twin blasters, ○ homing pair.

const WHITE := Color(0.96, 0.95, 0.92)
const RED := Color(0.95, 0.3, 0.32)
const NAVY := Color(0.2, 0.25, 0.45)
const FLAME := Color(1.0, 0.62, 0.15)

var flame: Node3D
var _roll := 0.0
var _roll_cd := 0.0
var _loop := 0.0       # cosmetic loop-the-loop (flourish): no i-frames, no boost
var _gun_side := 1.0
var _trail_t := 0.0
var sparkles := 0         # tests


func _setup() -> void:
	seats = 1
	can_fly = true
	max_hp = 14.0
	box_size = Vector2(2.8, 1.9)
	speed = 10.0
	accel = 42.0
	boom_r = 4.5
	ram_speed = 26.0
	seat_pos = [Vector3(-0.15, 1.0, 0.0)]
	part(body, "pod_body", _pod)
	flame = pivot(body, "Flame", Vector3(-1.55, 0.95, 0))
	var fm := MeshInstance3D.new()
	fm.mesh = Toon.cyl_mesh(0.0, 0.32, 1.0, 10)
	fm.material_override = Toon.mat(FLAME, false, 2.5)
	fm.rotation_degrees = Vector3(0, 0, 90)
	fm.position = Vector3(-0.45, 0, 0)
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.add_child(fm)


func _pod(b: Dictionary) -> void:
	var c := Vector3(0, 0.95, 0)
	var hs := Vector3(1.3, 0.85, 0.95)
	CM.ball(b, 1.0, WHITE, c, hs)
	CM.ball(b, 0.5, RED, Vector3(1.05, 0.9, 0), Vector3(0.9, 0.9, 0.9))
	CM.torus(b, 0.55, 0.72, RED, Vector3(-0.15, 1.55, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	# stubby wings with blasters
	for z in [1.0, -1.0]:
		CM.box(b, Vector3(1.1, 0.14, 0.7), RED, Vector3(0.0, 0.65, z * 0.95), Vector3(0, 0, -6))
		CM.cyl(b, 0.1, 0.12, 0.8, NAVY, Vector3(0.55, 0.62, z * 1.15), Vector3(0, 0, -90), 8)
	# tail fin + engine
	CM.box(b, Vector3(0.6, 0.7, 0.12), RED, Vector3(-1.05, 1.6, 0), Vector3(0, 0, -35))
	CM.cyl(b, 0.42, 0.32, 0.45, NAVY, Vector3(-1.3, 0.95, 0), Vector3(0, 0, 90), 14)
	# racing stripe + number dot
	CM.box(b, Vector3(1.6, 0.16, 0.08), NAVY, Vector3(-0.2, 0.7, 0.9))
	var s0 := CM.surf(c, 1.0, hs, -0.35, 0.15)
	CM.dot(b, s0[0], s0[1], 0.22, 0.22, NAVY, 0.0)
	CM.dot(b, s0[0], s0[1], 0.16, 0.16, Color(1.0, 0.85, 0.3), 0.005)
	# eyes + grin on the nose
	for u in [0.45, 0.75]:
		var s := CM.surf(c, 1.0, hs, u, 0.2)
		CM.dot(b, s[0], s[1], 0.19, 0.23, INK, 0.0)
		CM.dot(b, s[0], s[1], 0.16, 0.2, Color(1, 1, 1), 0.005)
		CM.dot(b, s[0], s[1], 0.09, 0.12, INK, 0.009, 0.05, 0.0)
		CM.dot(b, s[0], s[1], 0.035, 0.035, Color(1, 1, 1), 0.013, 0.07, 0.06)
	var m := CM.surf(c, 1.0, hs, 0.62, -0.18)
	CM.dot(b, m[0], m[1], 0.17, 0.07, INK, 0.01)


func _drive(dt: float, inp: Dictionary) -> void:
	_roll = maxf(0.0, _roll - dt)
	_roll_cd -= dt
	free_drive(dt, inp, speed * (1.6 if _roll > 0.0 else 1.0), accel)
	if inp.is_empty():
		velocity.y = move_toward(velocity.y, sin(_t * 2.0) * 0.5, 8.0 * dt)
	if inp.get("jump_p", false) and _roll_cd <= 0.0:
		_roll = 0.45
		_roll_cd = 0.9
		var mv: Vector2 = inp.get("move", Vector2.ZERO)
		var d := mv.normalized() if mv.length() > 0.3 else Vector2(facing, 0)
		velocity = Vector3(d.x, d.y, 0) * speed * 1.8
		_sfx("jump", 0.0)


func bs_hit(dmg: float, at: Vector3, kind_id: String, from: Node) -> void:
	if _roll > 0.0:
		return
	super.bs_hit(dmg, at, kind_id, from)


func _seat_gun(i: int, _dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	# blasters lean a little toward the stick's vertical
	var dir := Vector2(facing, clampf(mv.y, -1.0, 1.0) * 0.25).normalized()
	if inp.get("fire", false) and ready_gun(i, "blast", 0.09):
		_gun_side = -_gun_side
		shoot(local_pt(Vector3(1.1, 0.62 + _gun_side * 0.15, 0)), dir, "blaster", p)
	if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "homing", 0.9):
		shoot(local_pt(Vector3(0.6, 1.2, 0)), Vector2(facing, 0.6), "homing", p)
		shoot(local_pt(Vector3(0.6, 0.4, 0)), Vector2(facing, -0.6), "homing", p)


func _anim(dt: float) -> void:
	_fl_tick(dt)
	var tilt := clampf(velocity.y * 0.04, -0.35, 0.35)
	body.rotation.z = lerp_angle(body.rotation.z, tilt, minf(1.0, dt * 6.0))
	_loop = maxf(0.0, _loop - dt)
	if _roll > 0.0:
		body.rotation.x = (1.0 - _roll / 0.45) * TAU
	elif _loop > 0.0:
		body.rotation.x = (1.0 - _loop / 0.45) * TAU
	else:
		body.rotation.x = 0.0
	var push := clampf(absf(velocity.x) / speed, 0.3, 1.4)
	flame.scale = Vector3(push * (0.85 + 0.3 * sin(_t * 47.0)), 1, 1) if occupied() else Vector3(0.25, 0.6, 0.6)
	body.position.y = sin(_t * 3.0) * 0.06


## Signature: a rainbow sparkle contrail while boosting / zooming fast, and a
## "ZOOM!" loop-the-loop on hop-in / victory.
const SPARK_COLS := [Color(1.0, 0.45, 0.5), Color(1.0, 0.85, 0.3), Color(0.45, 1.0, 0.6), Color(0.45, 0.8, 1.0), Color(0.8, 0.55, 1.0)]


func _fl_tick(dt: float) -> void:
	_trail_t -= dt
	if _trail_t > 0.0 or not occupied():
		return
	var fast := _roll > 0.0 or _loop > 0.0 or velocity.length() > speed * 0.85
	if not fast:
		return
	_trail_t = 0.035
	var f := _fx()
	if f == null or not f.has_method("blob"):
		return
	var c: Color = SPARK_COLS[sparkles % SPARK_COLS.size()]
	f.blob(local_pt(Vector3(-1.9, 0.95, 0)) + Vector3(0, randf_range(-0.2, 0.2), 0.4), -velocity * 0.15 + Vector3(0, randf_range(-0.5, 0.5), 0), 0.16, 0.5, c * 1.3, 0.0, 0.02, 1.0)
	sparkles += 1


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" or what == "win":
		_loop = 0.45
		_pop_text("ZOOM!", Color(0.6, 0.95, 1.0))
