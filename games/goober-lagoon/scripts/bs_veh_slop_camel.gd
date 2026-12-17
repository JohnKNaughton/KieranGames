extends "res://scripts/bs_vehicle.gd"
## Slop Camel (extra): a goofy robot camel mount (two humps, droopy lips, knobby
## knees, bolted-on antenna). 1 seat, between the humps. Fast runner.
## stick sprints (and aims), ✕ jump + ✕ again in the air = hump-puff double jump,
## □ fires the RIDER'S OWN gun (their weapon + ammo), ○ head-butt dash.

const TAN := Color(0.86, 0.66, 0.38)
const TAN_D := Color(0.66, 0.47, 0.26)
const STEEL := Color(0.55, 0.57, 0.65)
const LIP := Color(0.55, 0.36, 0.24)
const PAD := Color(0.35, 0.27, 0.22)
const BLANKET := Color(0.85, 0.25, 0.35)

var legs: Array = []      # [hip, knee, phase] x4: front near/far, back near/far
var neck: Node3D
var head: Node3D
var _stride := 0.0
var _flaps := 0
var _peck := 0.0
var _pecked: Array = []
var tail: Node3D
var humps: Node3D
var _honk := 0.0
var _fan := 0.0


func _setup() -> void:
	seats = 1
	rider_shoots = true
	max_hp = 12.0
	box_size = Vector2(2.2, 3.0)
	speed = 12.0
	accel = 45.0
	jump_v = 13.0
	boom_r = 4.0
	ram_speed = 24.0
	seat_pos = [Vector3(-0.15, 1.85, 0.0)]
	part(body, "camel_body2", _body)
	humps = pivot(body, "Humps", Vector3(0, 2.2, 0))
	part(humps, "camel_humps", _humps)
	tail = pivot(body, "Tail", Vector3(-1.05, 2.0, 0))
	part(tail, "camel_tail2", _tail)
	neck = pivot(body, "Neck", Vector3(0.95, 1.95, 0))
	part(neck, "camel_neck2", _neck)
	head = pivot(neck, "Head", Vector3(0.62, 0.95, 0))
	part(head, "camel_head2", _head)
	for leg in [[0.62, 0.3, 0.0], [0.62, -0.3, PI], [-0.62, 0.3, PI], [-0.62, -0.3, 0.0]]:
		var hip := pivot(body, "Hip", Vector3(leg[0], 1.5, leg[1]))
		part(hip, "camel_thigh2", _thigh)
		var knee := pivot(hip, "Knee", Vector3(0.0, -0.72, 0))
		part(knee, "camel_shin2", _shin)
		legs.append([hip, knee, leg[2]])


func _body(b: Dictionary) -> void:
	CM.ball(b, 0.85, TAN, Vector3(0, 1.85, 0), Vector3(1.3, 0.62, 0.72))
	# saddle blanket between the humps + bolts (it's a robot)
	CM.box(b, Vector3(0.55, 0.08, 1.12), BLANKET, Vector3(-0.15, 2.3, 0))
	for k in 4:
		CM.ball(b, 0.06, STEEL, Vector3(-0.8 + k * 0.5, 1.6, 0.6))
	CM.box(b, Vector3(1.3, 0.07, 0.04), STEEL, Vector3(0.05, 1.85, 0.62))


func _humps(b: Dictionary) -> void:
	CM.ball(b, 0.46, TAN, Vector3(0.45, 0.15, 0), Vector3(1.0, 0.95, 0.85))
	CM.ball(b, 0.46, TAN, Vector3(-0.78, 0.12, 0), Vector3(1.0, 0.9, 0.85))
	CM.ball(b, 0.08, STEEL, Vector3(0.45, 0.6, 0))
	CM.ball(b, 0.08, STEEL, Vector3(-0.78, 0.56, 0))


func _neck(b: Dictionary) -> void:
	# a long camel neck curving forward and up, steel rings between tan segments
	for k in 5:
		CM.cyl(b, 0.17, 0.2, 0.24, TAN if k % 2 == 0 else STEEL, Vector3(0.12 * k, 0.1 + k * 0.19, 0), Vector3(0, 0, -30), 10)


func _head(b: Dictionary) -> void:
	# long camel head + big droopy lips
	CM.ball(b, 0.3, TAN, Vector3(0.1, 0, 0), Vector3(1.6, 0.85, 0.8))
	CM.ball(b, 0.18, LIP, Vector3(0.56, -0.08, 0), Vector3(1.1, 0.75, 1.1))       # upper lip
	CM.ball(b, 0.15, LIP, Vector3(0.48, -0.25, 0), Vector3(1.25, 0.65, 1.0))      # droopy lower lip
	CM.ball(b, 0.035, PAD, Vector3(0.68, 0.0, 0.1))                               # nostril
	# ears + robot antenna
	CM.cyl(b, 0.02, 0.06, 0.18, TAN_D, Vector3(-0.22, 0.27, 0.13), Vector3(0, 0, 25), 6)
	CM.cyl(b, 0.02, 0.06, 0.18, TAN_D, Vector3(-0.22, 0.27, -0.13), Vector3(0, 0, 25), 6)
	CM.cyl(b, 0.025, 0.025, 0.35, STEEL, Vector3(-0.05, 0.38, 0), Vector3(0, 0, 15))
	CM.ball(b, 0.08, Color(0.4, 1.0, 0.5), Vector3(-0.1, 0.57, 0))
	# one sleepy half-lidded eye (camera side): white, pupil, heavy lid
	var s := CM.surf(Vector3(0.1, 0, 0), 0.3, Vector3(1.6, 0.85, 0.8), -0.05, 0.3)
	CM.dot(b, s[0], s[1], 0.11, 0.1, Color(1, 1, 1), 0.0)
	CM.dot(b, s[0], s[1], 0.05, 0.06, INK, 0.004, 0.02, -0.02)
	CM.dot(b, s[0], s[1], 0.125, 0.055, TAN_D, 0.008, 0.0, 0.05)


func _thigh(b: Dictionary) -> void:
	CM.ball(b, 0.17, STEEL, Vector3.ZERO)
	CM.cyl(b, 0.12, 0.16, 0.72, TAN_D, Vector3(0, -0.36, 0), Vector3.ZERO, 8)


func _shin(b: Dictionary) -> void:
	CM.ball(b, 0.16, STEEL, Vector3.ZERO)                                         # big knobby knee
	CM.cyl(b, 0.09, 0.1, 0.68, TAN_D, Vector3(0, -0.36, 0), Vector3.ZERO, 8)
	CM.cyl(b, 0.16, 0.18, 0.08, PAD, Vector3(0.04, -0.7, 0), Vector3.ZERO, 10)      # wide padded foot


func _drive(dt: float, inp: Dictionary) -> void:
	_peck = maxf(0.0, _peck - dt)
	if is_on_floor():
		_flaps = 0
	elif inp.get("jump_p", false) and _flaps == 0:
		_flaps = 1
		_fan = 1.0
		velocity.y = jump_v * 0.8
		_squash = 0.4
		_sfx("jump", 3.0)
	ground_drive(dt, inp, speed, jump_v)
	if _peck > 0.0:
		velocity.x = facing * 20.0
		_do_peck()


func _do_peck() -> void:
	var r := Rect2(global_position.x + (0.6 if facing > 0 else -2.4), global_position.y + 1.2, 1.8, 1.8)
	for n in get_tree().get_nodes_in_group("bs_hittable"):
		if n == self or n in _pecked or n.get("team") != 1 or n.get("alive") == false:
			continue
		if n.has_method("bs_box") and r.intersects(n.bs_box()):
			_pecked.append(n)
			n.bs_hit(6.0, global_position + Vector3(facing * 1.5, 2.0, 0), "peck", driver())


func _seat_gun(i: int, _dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	var mv: Vector2 = inp.get("move", Vector2.ZERO)
	var a := Vector2(facing, 0)
	if mv.length() > 0.4:
		# classic 8-way snap
		var ang := snappedf(mv.angle(), PI / 4.0)
		a = Vector2.from_angle(ang)
		if mv.y < -0.4 and is_on_floor():
			a = Vector2(facing, 0)
	gun_aim[i] = a
	if inp.get("fire", false):
		shoot_own(p, i, a, seat_world(i) + Vector3(a.x * 0.7, 1.1 + a.y * 0.6, 0))
	if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "peck", 0.6):
		_peck = 0.28
		_pecked.clear()
		_squash = 0.3


func _anim(dt: float) -> void:
	_fl_tick(dt)
	var g := is_on_floor()
	if g:
		_stride += velocity.x * facing * dt * 2.6
	var run := g and absf(velocity.x) > 0.4
	for k in legs.size():
		var L: Array = legs[k]
		var ph := _stride + float(L[2])
		(L[0] as Node3D).rotation.z = (sin(ph) * 0.6) if run else (0.5 if not g else 0.0)
		(L[1] as Node3D).rotation.z = (maxf(0.0, cos(ph)) * 0.9) if run else (0.9 if not g else 0.0)
	body.position.y = (absf(sin(_stride)) * 0.12 if run else 0.0)
	neck.rotation.z = lerp_angle(neck.rotation.z, (-0.9 if _peck > 0.0 else (-0.25 if run else 0.0) + sin(_t * 3.0) * 0.06), minf(1.0, dt * 14.0))
	head.rotation.z = -neck.rotation.z * 0.6 + sin(_t * 28.0) * 0.35 * _honk


## Signature: "HONK!" (head-bob honk) when a hero hops on or on victory, and the
## humps puff up (hump-puff) on the double jump. A short tufted robot tail swishes.
func _tail(b: Dictionary) -> void:
	CM.cyl(b, 0.04, 0.05, 0.55, TAN_D, Vector3(-0.1, -0.25, 0), Vector3(0, 0, -20), 6)
	CM.ball(b, 0.12, PAD, Vector3(-0.2, -0.52, 0), Vector3(0.8, 1.3, 0.8))
	CM.ball(b, 0.05, STEEL, Vector3.ZERO)


func _fl_tick(dt: float) -> void:
	_honk = move_toward(_honk, 0.0, dt * 1.6)
	_fan = move_toward(_fan, 0.0, dt * 1.5)
	tail.rotation.z = sin(_t * 5.0) * 0.3 - _fan * 0.6
	humps.scale = Vector3.ONE * (1.0 + _fan * 0.35)


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" or what == "win":
		_honk = 1.0
		_pop_text("HONK!", Color(1.0, 0.7, 0.85))
