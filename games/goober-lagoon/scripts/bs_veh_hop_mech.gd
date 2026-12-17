extends "res://scripts/bs_vehicle.gd"
## Hop Mech (M3 launchpad): a chunky round two-legged walker with a big happy
## face, stocky chicken legs, round feet and a fat arm cannon. 1 seat.
## stick walks + aims the arm cannon, ✕ huge jump (hold for higher),
## □ arm cannon, ○ airborne = STOMP (dive + shockwave), grounded = shell.
## Flourish: after a big jump it lands with a "TA-DA!" arm pose and a dust ring;
## it waves the cannon when a mission or boss is cleared.

const ORANGE := Color(1.0, 0.56, 0.16)
const ORANGE_D := Color(0.86, 0.4, 0.1)
const CREAM := Color(0.99, 0.91, 0.72)
const STEEL := Color(0.42, 0.45, 0.55)
const TEAL := Color(0.25, 0.75, 0.8)

const POD_Y := 2.55

var legs: Array = []      # [hip, knee, foot] per leg
var arm: Node3D
var cockpit: Node3D
var stomping := false
var _stride := 0.0
var _crouch := 0.0
var _air_t := 0.0
var _tada := 0.0


func _setup() -> void:
	seats = 1
	heavy = true
	toy_weight = 0.45
	bounce_k = 0.9
	max_hp = 22.0
	box_size = Vector2(3.0, 4.3)
	speed = 6.0
	accel = 30.0
	jump_v = 18.0
	boom_r = 5.0
	seat_pos = [Vector3(-0.2, POD_Y + 0.65, 0.0)]
	cockpit = pivot(body, "Cockpit", Vector3(0, POD_Y, 0))
	part(cockpit, "mech2_pod", _pod)
	for side in [1.0, -1.0]:
		var hip := pivot(cockpit, "Hip", Vector3(-0.1, -0.55, 0.62 * side))
		part(hip, "mech2_thigh", _thigh)
		var knee := pivot(hip, "Knee", Vector3(0.38, -0.95, 0))
		part(knee, "mech2_shin", _shin)
		var foot := pivot(knee, "Foot", Vector3(-0.3, -0.9, 0))
		part(foot, "mech2_foot", _foot)
		legs.append([hip, knee, foot])
	arm = pivot(cockpit, "Arm", Vector3(0.95, -0.75, 0.75))
	part(arm, "mech2_arm", _arm)


func _pod(b: Dictionary) -> void:
	var c := Vector3(0, 0.1, 0)
	var hs := Vector3(1.15, 0.95, 1.0)
	CM.ball(b, 1.25, ORANGE, c, hs)
	# cream belly band + bolts
	CM.cyl(b, 1.17, 1.1, 0.34, CREAM, Vector3(0, -0.42, 0), Vector3.ZERO, 22, Vector3(1.12, 1, 1.0))
	for k in 6:
		var a := deg_to_rad(-60.0 + k * 24.0)
		CM.ball(b, 0.07, STEEL, Vector3(sin(a) * 1.3, -0.42, cos(a) * 1.16))
	# open hatch on top (rider sits in it) with a fat rim
	CM.torus(b, 0.5, 0.72, CREAM, Vector3(-0.2, 1.22, 0), Vector3.ZERO, Vector3(1, 1.3, 1))
	CM.cyl(b, 0.52, 0.52, 0.12, ORANGE_D.darkened(0.3), Vector3(-0.2, 1.16, 0))
	# big happy face on the front
	for u in [0.1, 0.55]:
		var e := CM.surf(c, 1.25, hs, u, 0.5)
		eye_at(b, e[0], e[1], 0.25)
		var bw := CM.surf(c, 1.25, hs, u, 0.74)
		CM.dot(b, bw[0], bw[1], 0.18, 0.045, INK, 0.006, 0, 0, -8.0 if u < 0.3 else 8.0)
	var m := CM.surf(c, 1.25, hs, 0.36, 0.2)
	CM.dot(b, m[0], m[1], 0.24, 0.12, INK, 0.01)
	CM.dot(b, m[0], m[1], 0.16, 0.06, Color(1.0, 0.45, 0.5), 0.014, 0, -0.03)
	for u in [-0.08, 0.74]:
		var ck := CM.surf(c, 1.25, hs, u, 0.28)
		CM.dot(b, ck[0], ck[1], 0.13, 0.08, Color(1.0, 0.5, 0.45), 0.008)
	# round side "ears": exhaust cans with a red bulb antenna
	CM.cyl(b, 0.26, 0.3, 0.7, STEEL, Vector3(-1.2, 0.5, 0), Vector3(0, 0, 40), 14)
	CM.cyl(b, 0.18, 0.18, 0.12, INK, Vector3(-1.45, 0.73, 0), Vector3(0, 0, 40), 12)
	CM.cyl(b, 0.04, 0.04, 0.9, STEEL, Vector3(-0.75, 1.5, -0.4), Vector3(0, 0, 12))
	CM.ball(b, 0.15, Color(1.0, 0.25, 0.3), Vector3(-0.85, 1.95, -0.4))
	# teal hip covers
	for z in [0.62, -0.62]:
		CM.ball(b, 0.42, TEAL, Vector3(-0.1, -0.55, z), Vector3(1, 1, 0.7))
	# number plate
	CM.dot(b, Vector3(-0.75, 0.25, 1.0), Vector3(-0.3, 0, 1).normalized(), 0.22, 0.22, CREAM, 0.0)
	CM.dot(b, Vector3(-0.75, 0.25, 1.0), Vector3(-0.3, 0, 1).normalized(), 0.05, 0.15, INK, 0.006)


func _thigh(b: Dictionary) -> void:
	CM.cyl(b, 0.36, 0.42, 1.05, ORANGE, Vector3(0.19, -0.48, 0), Vector3(0, 0, 22), 14)
	CM.cyl(b, 0.38, 0.44, 0.16, CREAM, Vector3(0.12, -0.3, 0), Vector3(0, 0, 22), 14)


func _shin(b: Dictionary) -> void:
	CM.ball(b, 0.4, STEEL, Vector3.ZERO)
	CM.ball(b, 0.16, TEAL, Vector3(0.05, 0.02, 0.32))
	CM.cyl(b, 0.3, 0.36, 0.95, CREAM, Vector3(-0.15, -0.45, 0), Vector3(0, 0, -18), 14)
	CM.cyl(b, 0.09, 0.09, 0.8, STEEL, Vector3(0.02, -0.42, 0.3), Vector3(0, 0, -18), 8)


func _foot(b: Dictionary) -> void:
	CM.ball(b, 0.26, STEEL, Vector3(0, 0.05, 0))
	CM.ball(b, 0.7, ORANGE_D, Vector3(0.2, -0.02, 0), Vector3(1.0, 0.36, 0.62))
	for z in [-0.26, 0.0, 0.26]:
		CM.ball(b, 0.17, CREAM, Vector3(0.82, -0.08, z), Vector3(1.1, 0.75, 1))


func _arm(b: Dictionary) -> void:
	CM.ball(b, 0.42, TEAL, Vector3.ZERO)
	CM.cyl(b, 0.3, 0.36, 1.2, ORANGE, Vector3(0.65, 0, 0), Vector3(0, 0, -90), 14)
	CM.cyl(b, 0.38, 0.38, 0.18, CREAM, Vector3(0.45, 0, 0), Vector3(0, 0, -90), 14)
	CM.cyl(b, 0.42, 0.42, 0.34, CREAM, Vector3(1.28, 0, 0), Vector3(0, 0, -90), 14)
	CM.cyl(b, 0.22, 0.22, 0.36, INK, Vector3(1.31, 0, 0), Vector3(0, 0, -90), 12)


func _drive(dt: float, inp: Dictionary) -> void:
	ground_drive(dt, inp, speed, jump_v)
	if stomping:
		velocity.x = move_toward(velocity.x, 0.0, 30.0 * dt)
		velocity.y = minf(velocity.y, -24.0)
	_air_t = 0.0 if is_on_floor() else _air_t + dt


func _arm_world() -> Vector3:
	return local_pt(Vector3(0.95, cockpit.position.y - 0.75, 0))


func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	var a := stick_aim(i, inp, 14.0, dt)
	var tip := _arm_world() + Vector3(a.x, a.y, 0) * 1.6
	if inp.get("fire", false) and ready_gun(i, "arm", 0.13):
		shoot(tip, a.rotated(randf_range(-0.04, 0.04)), "mg", p)
	if inp.get("bomb_p", false) and not inp.get("jump_p", false):
		if not is_on_floor() and not stomping:
			stomping = true
			_squash = 0.3
			_sfx("jump", 2.0)
			fired += 1
		elif is_on_floor() and ready_gun(i, "shell", 0.6):
			shoot(tip, a, "shell", p)


func _on_land() -> void:
	super._on_land()
	_crouch = 0.6
	if stomping:
		stomping = false
		_squash = 0.6
		if main != null:
			if main.has_method("explode"):
				main.explode(global_position + Vector3(0, 0.4, 0), 3.8, 10.0 * modf("dmg", 1.0), 0, "m", self)
			if main.has_method("shake"):
				main.shake(0.6)
		_sfx("boom_m", 0.0)
	elif _air_t > 0.6 and occupied():
		_flourish("tada")


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "tada" or what == "win":
		_tada = 1.0
		var f := _fx()
		if f != null and f.has_method("puff"):
			for k in 6:
				f.puff(global_position + Vector3(-1.5 + k * 0.6, 0.15, 0.6), Color(0.95, 0.9, 0.8), 2)
		if what == "tada":
			_pop_text("TA-DA!", Color(1.0, 0.85, 0.3))


func _anim(dt: float) -> void:
	var g := is_on_floor()
	if g:
		_stride += velocity.x * facing * dt * 1.9
	_crouch = move_toward(_crouch, 0.0, dt * 2.5)
	_tada = move_toward(_tada, 0.0, dt * 1.2)
	var air := 0.0 if g else 1.0
	var walking := g and absf(velocity.x) > 0.3
	for k in legs.size():
		var L: Array = legs[k]
		var ph := _stride + k * PI
		var walk := (sin(ph) * 0.42) if walking else 0.0
		var lift := (maxf(0.0, cos(ph)) * 0.5) if walking else 0.0
		var crouch := _crouch + air * (0.5 if stomping else (0.3 if velocity.y > 0.0 else -0.1))
		(L[0] as Node3D).rotation.z = walk - crouch * 0.6
		(L[1] as Node3D).rotation.z = lift + crouch * 1.2
		(L[2] as Node3D).rotation.z = -walk - lift + crouch * -0.6
	cockpit.position.y = POD_Y - _crouch * 0.5 + (absf(sin(_stride)) * 0.12 if walking else 0.0)
	seat_pos[0] = Vector3(-0.2, cockpit.position.y + 0.65, 0.0)
	var a: Vector2 = gun_aim[0]
	var aim_z := atan2(a.y, a.x * facing)
	if _tada > 0.0:
		aim_z = lerp_angle(aim_z, 1.35 + sin(_t * 18.0) * 0.25 * _tada, minf(1.0, _tada * 2.0))
	arm.rotation.z = aim_z
	cockpit.rotation.z = lerp_angle(cockpit.rotation.z, (-0.35 if stomping else clampf(velocity.x * facing * -0.02, -0.12, 0.12)), minf(1.0, dt * 8.0))
