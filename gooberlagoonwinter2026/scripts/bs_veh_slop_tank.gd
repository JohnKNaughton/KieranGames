extends "res://scripts/bs_vehicle.gd"
## Slop Tank (M1 beach): squat cartoon tank, big 360° turret, hops.
## Driver: stick drives + swings the turret, ✕ hop, □ machine gun, ○ shell.
## Seat 2: top gunner on a swivel gun (stick aims, □ fires).

const OLIVE := Color(0.46, 0.6, 0.27)
const OLIVE_D := Color(0.32, 0.43, 0.2)
const TREAD := Color(0.2, 0.19, 0.24)
const SLOP := Color(0.66, 0.95, 0.22)
const BRASS := Color(0.95, 0.75, 0.3)

var turret: Node3D
var barrel: Node3D
var swivel: Node3D
var wheels: Array = []
var _recoil := 0.0
var pennant: Node3D
var _honk := 0.0


func _setup() -> void:
	seats = 2
	max_hp = 24.0
	box_size = Vector2(3.4, 2.3)
	speed = 7.0
	accel = 34.0
	jump_v = 11.5
	boom_r = 5.0
	seat_pos = [Vector3(-0.95, 0.75, 0.0), Vector3(0.15, 1.95, 0.0)]
	part(body, "tank_hull", _hull)
	for i in 4:
		var w := pivot(body, "Wheel%d" % i, Vector3(-1.05 + i * 0.7, 0.42, 0.9))
		part(w, "tank_wheel", _wheel)
		wheels.append(w)
	turret = pivot(body, "Turret", Vector3(0.25, 1.5, 0))
	part(turret, "tank_turret", _turret)
	barrel = pivot(turret, "Barrel", Vector3(0.35, 0.1, 0))
	part(barrel, "tank_barrel", _barrel)
	swivel = pivot(body, "Swivel", Vector3(-0.45, 1.95, 0.35))
	part(swivel, "tank_swivel", _swivel)
	pennant = pivot(body, "Pennant", Vector3(-1.4, 1.75, -0.5))
	part(pennant, "tank_pennant", _pennant)


func _hull(b: Dictionary) -> void:
	# treads: a long rounded slab with end rollers
	CM.box(b, Vector3(3.0, 0.75, 1.75), TREAD, Vector3(0, 0.42, 0))
	for x in [-1.5, 1.5]:
		CM.cyl(b, 0.38, 0.38, 1.75, TREAD, Vector3(x, 0.42, 0), Vector3(90, 0, 0), 14)
	for i in 9:
		CM.box(b, Vector3(0.12, 0.1, 1.8), TREAD.lightened(0.15), Vector3(-1.4 + i * 0.35, 0.82, 0))
	# chunky hull with a sloped nose
	CM.box(b, Vector3(2.9, 0.8, 1.55), OLIVE, Vector3(-0.1, 1.05, 0))
	CM.box(b, Vector3(0.9, 0.62, 1.5), OLIVE, Vector3(1.25, 1.0, 0), Vector3(0, 0, -28))
	CM.box(b, Vector3(3.1, 0.14, 1.95), OLIVE_D, Vector3(0, 0.84, 0))
	# rear hatch ring + exhaust
	CM.cyl(b, 0.42, 0.46, 0.22, OLIVE_D, Vector3(-0.95, 1.5, 0))
	CM.cyl(b, 0.12, 0.14, 0.5, Color(0.3, 0.3, 0.33), Vector3(-1.45, 1.55, -0.45))
	# slop splats + drips on the side
	CM.ball(b, 0.32, SLOP, Vector3(-0.35, 1.18, 0.74), Vector3(1.3, 0.8, 0.25))
	CM.ball(b, 0.1, SLOP, Vector3(-0.42, 0.88, 0.76), Vector3(0.8, 1.6, 0.6))
	CM.ball(b, 0.09, SLOP, Vector3(-0.15, 0.93, 0.76), Vector3(0.8, 1.5, 0.6))
	CM.ball(b, 0.2, SLOP, Vector3(-1.2, 1.4, 0.3), Vector3(1.4, 0.5, 1.4))
	# big goofy eyes on the nose side + determined brows
	eyes_on(b, Vector3(0.85, 1.12, 0.79), 0.2, 0.5, Vector3(0.35, 0.05, 1.0))
	brow(b, Vector3(0.62, 1.42, 0.8), 0.17, -14.0, Vector3(0.35, 0.05, 1.0))
	brow(b, Vector3(1.12, 1.42, 0.8), 0.17, 14.0, Vector3(0.35, 0.05, 1.0))
	# headlight
	CM.ball(b, 0.14, Color(1.0, 0.95, 0.6), Vector3(1.55, 1.15, 0.55))


func _wheel(b: Dictionary) -> void:
	CM.cyl(b, 0.3, 0.3, 0.1, Color(0.38, 0.37, 0.42), Vector3.ZERO, Vector3(90, 0, 0), 12)
	CM.cyl(b, 0.12, 0.12, 0.14, BRASS, Vector3(0, 0, 0.02), Vector3(90, 0, 0), 8)
	CM.box(b, Vector3(0.5, 0.07, 0.12), Color(0.3, 0.3, 0.34), Vector3(0, 0, 0.01))


func _turret(b: Dictionary) -> void:
	CM.ball(b, 0.92, OLIVE, Vector3(0, 0.05, 0), Vector3(1.0, 0.66, 0.9))
	CM.cyl(b, 0.8, 0.85, 0.12, OLIVE_D, Vector3(0, -0.15, 0))
	CM.ball(b, 0.24, SLOP, Vector3(-0.2, 0.42, 0.3), Vector3(1.2, 0.5, 1.1))
	CM.ball(b, 0.2, BRASS, Vector3(0.0, 0.45, -0.1), Vector3(1, 0.5, 1))


func _barrel(b: Dictionary) -> void:
	CM.cyl(b, 0.19, 0.22, 1.5, OLIVE_D, Vector3(0.75, 0, 0), Vector3(0, 0, -90), 12)
	CM.cyl(b, 0.28, 0.28, 0.32, OLIVE, Vector3(1.5, 0, 0), Vector3(0, 0, -90), 12)
	CM.cyl(b, 0.16, 0.16, 0.34, INK, Vector3(1.53, 0, 0), Vector3(0, 0, -90), 10)


func _swivel(b: Dictionary) -> void:
	CM.cyl(b, 0.07, 0.07, 0.4, Color(0.3, 0.3, 0.34), Vector3(0, -0.2, 0))
	CM.box(b, Vector3(0.36, 0.22, 0.2), Color(0.3, 0.3, 0.34), Vector3(0.05, 0, 0))
	CM.cyl(b, 0.06, 0.06, 0.6, INK.lightened(0.15), Vector3(0.45, 0.02, 0), Vector3(0, 0, -90), 8)


func _drive(dt: float, inp: Dictionary) -> void:
	ground_drive(dt, inp, speed, jump_v)


func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	var a := stick_aim(i, inp, 7.5 if i == 0 else 10.0, dt)
	if i == 0:
		var tip := _turret_tip(a)
		if inp.get("fire", false) and ready_gun(i, "mg", 0.09):
			var spread := a.rotated(randf_range(-0.05, 0.05))
			shoot(tip, spread, "mg", p)
			_recoil = maxf(_recoil, 0.08)
		if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "shell", 0.55):
			shoot(tip, a, "shell", p)
			_recoil = 0.35
			_squash = maxf(_squash, 0.18)
			velocity.x -= a.x * 3.0
			if main != null and main.has_method("shake"):
				main.shake(0.2)
	else:
		if inp.get("fire", false) and ready_gun(i, "mg", 0.1):
			shoot(local_pt(Vector3(-0.45, 1.97, 0)) + Vector3(a.x, a.y, 0) * 0.6, a, "heavy", p)


func _turret_tip(a: Vector2) -> Vector3:
	var c := local_pt(Vector3(0.25, 1.6, 0))
	return c + Vector3(a.x, a.y, 0) * 1.75


func _anim(dt: float) -> void:
	_fl_tick(dt)
	var a: Vector2 = gun_aim[0]
	var la := atan2(a.y, a.x * facing)
	turret.rotation.z = lerp_angle(turret.rotation.z, la, minf(1.0, dt * 20.0))
	_recoil = move_toward(_recoil, 0.0, dt * 1.5)
	barrel.position.x = 0.35 - _recoil
	if seats > 1:
		var g: Vector2 = gun_aim[1]
		swivel.rotation.z = atan2(g.y, g.x * facing)
	var roll := velocity.x * facing * dt / 0.3
	for w in wheels:
		(w as Node3D).rotation.z -= roll
	body.position.y = (sin(_t * 30.0) * 0.025 if absf(velocity.x) > 0.5 and is_on_floor() else 0.0)
	body.rotation.z = lerp_angle(body.rotation.z, clampf(-velocity.y * 0.015, -0.2, 0.2) if not is_on_floor() else 0.0, minf(1.0, dt * 8.0))


## Signature: a waving slop pennant, and a goofy HONK HONK! (barrel boings)
## when someone hops in or a mission / boss is cleared.
func _pennant(b: Dictionary) -> void:
	CM.cyl(b, 0.035, 0.035, 1.4, Color(0.35, 0.35, 0.4), Vector3(0, 0.7, 0), Vector3.ZERO, 6)
	CM.ball(b, 0.07, BRASS, Vector3(0, 1.42, 0))
	CM.box(b, Vector3(0.62, 0.36, 0.05), SLOP, Vector3(-0.33, 1.2, 0))
	CM.dot(b, Vector3(-0.33, 1.2, 0.03), Vector3(0, 0, 1), 0.1, 0.1, Color(1.0, 0.95, 0.5), 0.0)


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" or what == "win":
		_honk = 1.0
		_pop_text("HONK HONK!", Color(1.0, 0.9, 0.3))


func _fl_tick(dt: float) -> void:
	_honk = move_toward(_honk, 0.0, dt * 1.4)
	var bo := sin(_honk * PI * 6.0) * _honk
	barrel.scale = Vector3(1.0 + bo * 0.25, 1.0 + absf(bo) * 0.35, 1.0 + absf(bo) * 0.35)
	pennant.rotation.y = sin(_t * 7.0) * 0.35
	pennant.rotation.z = clampf(velocity.x * facing * 0.03, -0.3, 0.3) + sin(_t * 3.0) * 0.05
