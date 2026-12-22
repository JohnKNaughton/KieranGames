extends "res://scripts/bs_vehicle.gd"
## Moon Buggy (M5 lowgrav): bouncy 6-wheel buggy, long floaty jumps.
## Driver: stick drives, ✕ jump, □ forward gun, ○ up-cannon flak.
## Seats 2-3: stand in the back and shoot THEIR OWN gun (stick aims).

const YEL := Color(1.0, 0.82, 0.2)
const BLUE := Color(0.25, 0.5, 0.95)
const TIRE := Color(0.22, 0.21, 0.26)
const SILVER := Color(0.78, 0.8, 0.86)

var wheels: Array = []
var upgun: Node3D
var _bounce := 0.0
var _bv := 0.0
var dice: Node3D
var _dice_a := 0.0
var _dice_v := 0.0
var _last_vx := 0.0


func _setup() -> void:
	seats = 3
	max_hp = 18.0
	box_size = Vector2(3.8, 1.9)
	speed = 9.0
	accel = 26.0
	jump_v = 10.5
	boom_r = 5.0
	seat_pos = [Vector3(0.45, 1.1, 0.0), Vector3(-0.55, 1.3, 0.2), Vector3(-1.3, 1.3, -0.2)]
	part(body, "buggy_body", _chassis)
	for i in 3:
		var w := pivot(body, "Wheel%d" % i, Vector3(-1.3 + i * 1.3, 0.5, 0))
		part(w, "buggy_wheel", _wheel)
		wheels.append(w)
	upgun = pivot(body, "UpGun", Vector3(-0.15, 2.25, 0))
	part(upgun, "buggy_upgun", _upgun)
	dice = pivot(body, "Dice", Vector3(-0.15, 2.32, 0.55))
	part(dice, "buggy_dice", _dice)


func _chassis(b: Dictionary) -> void:
	CM.box(b, Vector3(3.6, 0.75, 1.6), YEL, Vector3(0, 1.05, 0))
	CM.box(b, Vector3(0.9, 0.4, 1.5), YEL, Vector3(1.85, 0.9, 0), Vector3(0, 0, -22))
	CM.box(b, Vector3(3.7, 0.12, 1.75), BLUE, Vector3(0, 0.72, 0))
	# fenders over each wheel
	for i in 3:
		CM.cyl(b, 0.62, 0.62, 0.3, BLUE, Vector3(-1.3 + i * 1.3, 0.85, 0.92), Vector3(90, 0, 0), 14, Vector3(1, 1, 0.55))
	# roll bar
	for x in [-0.15, -1.5]:
		for z in [0.7, -0.7]:
			CM.cyl(b, 0.07, 0.07, 1.2, SILVER, Vector3(x, 1.75, z))
	CM.cyl(b, 0.07, 0.07, 1.4, SILVER, Vector3(-0.15, 2.35, 0), Vector3(90, 0, 0))
	CM.cyl(b, 0.07, 0.07, 1.4, SILVER, Vector3(-1.5, 2.35, 0), Vector3(90, 0, 0))
	CM.cyl(b, 0.07, 0.07, 1.35, SILVER, Vector3(-0.83, 2.35, 0.7), Vector3(0, 0, 90))
	# antenna with a flag
	CM.cyl(b, 0.03, 0.03, 1.4, SILVER, Vector3(-1.75, 1.9, -0.6))
	CM.box(b, Vector3(0.5, 0.3, 0.04), Color(1.0, 0.35, 0.5), Vector3(-1.5, 2.45, -0.6))
	# nose gun
	CM.cyl(b, 0.11, 0.13, 0.8, Color(0.3, 0.3, 0.35), Vector3(2.3, 1.1, 0.3), Vector3(0, 0, -90), 8)
	# headlights + big goofy eyes on the nose side
	for z in [0.45, -0.45]:
		CM.cyl(b, 0.2, 0.2, 0.14, SILVER, Vector3(2.15, 1.2, z), Vector3(0, 0, -90), 12)
		CM.ball(b, 0.15, Color(1, 1, 0.8), Vector3(2.22, 1.2, z), Vector3(0.5, 1, 1))
	eyes_on(b, Vector3(1.35, 1.32, 0.82), 0.2, 0.5, Vector3(0.3, 0.05, 1.0))
	brow(b, Vector3(1.12, 1.6, 0.83), 0.15, -12.0, Vector3(0.3, 0.05, 1.0))
	brow(b, Vector3(1.6, 1.6, 0.83), 0.15, 12.0, Vector3(0.3, 0.05, 1.0))


func _wheel(b: Dictionary) -> void:
	for z in [0.95, -0.95]:
		CM.cyl(b, 0.5, 0.5, 0.36, TIRE, Vector3(0, 0, z), Vector3(90, 0, 0), 16)
		CM.cyl(b, 0.25, 0.25, 0.4, SILVER, Vector3(0, 0, z), Vector3(90, 0, 0), 10)
		CM.box(b, Vector3(0.9, 0.1, 0.42), TIRE.lightened(0.2), Vector3(0, 0, z))
		CM.box(b, Vector3(0.1, 0.9, 0.42), TIRE.lightened(0.2), Vector3(0, 0, z))


func _upgun(b: Dictionary) -> void:
	CM.ball(b, 0.25, BLUE, Vector3.ZERO)
	CM.cyl(b, 0.12, 0.15, 0.7, Color(0.3, 0.3, 0.35), Vector3(0, 0.35, 0), Vector3.ZERO, 8)


func _drive(dt: float, inp: Dictionary) -> void:
	ground_drive(dt, inp, speed, jump_v)


func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	if i == 0:
		if inp.get("fire", false) and ready_gun(i, "mg", 0.1):
			shoot(local_pt(Vector3(2.8, 1.1, 0)), Vector2(facing, 0).rotated(randf_range(-0.03, 0.03)), "mg", p)
		if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "flak", 0.45):
			for k in [-0.25, 0.0, 0.25]:
				shoot(local_pt(Vector3(-0.15, 2.7, 0)), Vector2(0, 1).rotated(k), "flak", p)
			_bv -= 2.0
	else:
		var a := stick_aim(i, inp, 12.0, dt)
		if inp.get("fire", false):
			shoot_own(p, i, a, seat_world(i) + Vector3(a.x * 0.6, 1.1 + a.y * 0.5, 0))


func _on_land() -> void:
	super._on_land()
	_bv = -absf(velocity.y) * 0.3 - 2.0


func _anim(dt: float) -> void:
	_fl_tick(dt)
	# spring bounce on the chassis
	_bv += (-_bounce * 120.0 - _bv * 8.0) * dt
	_bounce += _bv * dt
	body.position.y = clampf(_bounce, -0.3, 0.3) + (sin(_t * 25.0) * 0.02 if absf(velocity.x) > 1.0 and is_on_floor() else 0.0)
	var roll := velocity.x * facing * dt / 0.5
	for w in wheels:
		(w as Node3D).rotation.z -= roll
		(w as Node3D).position.y = 0.5 - body.position.y * 0.8
	body.rotation.z = lerp_angle(body.rotation.z, clampf(velocity.y * 0.02, -0.25, 0.25) if not is_on_floor() else 0.0, minf(1.0, dt * 6.0))
	upgun.rotation.z = sin(_t * 1.5) * 0.15


## Signature: a pair of fluffy pink dice hanging off the roll bar, swinging with
## every lurch, bounce and landing. Victory = a "VROOM!" wheelie bounce.
func _dice(b: Dictionary) -> void:
	CM.cyl(b, 0.02, 0.02, 0.5, Color(1, 1, 1), Vector3(0.06, -0.25, 0), Vector3(0, 0, 8), 5)
	CM.cyl(b, 0.02, 0.02, 0.62, Color(1, 1, 1), Vector3(-0.08, -0.31, 0.05), Vector3(0, 0, -10), 5)
	var pink := Color(1.0, 0.55, 0.8)
	for d in [[Vector3(0.1, -0.62, 0.0), 15.0], [Vector3(-0.14, -0.78, 0.08), -20.0]]:
		var c: Vector3 = d[0]
		CM.box(b, Vector3(0.3, 0.3, 0.3), pink, c, Vector3(10, float(d[1]), 12))
		CM.ball(b, 0.2, pink.lightened(0.15), c, Vector3(1, 1, 1))
		for o in [Vector3(-0.07, 0.07, 0.17), Vector3(0.07, -0.07, 0.17), Vector3(0, 0, 0.18)]:
			CM.ball(b, 0.035, Color(1, 1, 1), c + o, Vector3(1, 1, 0.4))


func _fl_tick(dt: float) -> void:
	var ax := (velocity.x - _last_vx) / maxf(dt, 0.001) * facing
	_last_vx = velocity.x
	# dice pendulum: shoved back by acceleration, kicked by bounces
	_dice_v += (-_dice_a * 40.0 - _dice_v * 2.5 + ax * 0.12 - _bv * 0.4) * dt
	_dice_a = clampf(_dice_a + _dice_v * dt, -1.1, 1.1)
	dice.rotation.z = _dice_a


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "win" or what == "in":
		_dice_v += 6.0
		_bv -= 3.0
		if what == "win":
			_pop_text("VROOM!", Color(1.0, 0.85, 0.3))
