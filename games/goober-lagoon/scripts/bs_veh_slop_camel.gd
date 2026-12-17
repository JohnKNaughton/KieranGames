extends "res://scripts/bs_vehicle.gd"
## Slop Camel (extra): a goofy robot ostrich mount. 1 seat. Fast runner.
## stick sprints (and aims), ✕ jump + ✕ again in the air = flap double jump,
## □ fires the RIDER'S OWN gun (their weapon + ammo), ○ peck dash.

const PINK := Color(1.0, 0.55, 0.7)
const PINK_D := Color(0.85, 0.35, 0.55)
const STEEL := Color(0.55, 0.57, 0.65)
const BEAK := Color(1.0, 0.75, 0.2)

var legs: Array = []
var neck: Node3D
var head: Node3D
var _stride := 0.0
var _flaps := 0
var _peck := 0.0
var _pecked: Array = []
var tail: Node3D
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
	seat_pos = [Vector3(-0.2, 1.75, 0.0)]
	part(body, "camel_body", _body)
	tail = pivot(body, "Tail", Vector3(-0.85, 2.05, 0))
	part(tail, "camel_tail", _tail)
	neck = pivot(body, "Neck", Vector3(0.75, 2.0, 0))
	part(neck, "camel_neck", _neck)
	head = pivot(neck, "Head", Vector3(0.3, 1.0, 0))
	part(head, "camel_head", _head)
	for side in [1.0, -1.0]:
		var hip := pivot(body, "Hip", Vector3(0.0, 1.45, 0.35 * side))
		part(hip, "camel_thigh", _thigh)
		var knee := pivot(hip, "Knee", Vector3(0.0, -0.7, 0))
		part(knee, "camel_shin", _shin)
		legs.append([hip, knee])


func _body(b: Dictionary) -> void:
	CM.ball(b, 0.85, PINK, Vector3(0, 1.85, 0), Vector3(1.15, 0.7, 0.8))
	# saddle
	CM.box(b, Vector3(0.8, 0.18, 1.0), Color(0.45, 0.3, 0.6), Vector3(-0.2, 2.35, 0))
	# bolts + wing stub
	CM.ball(b, 0.35, PINK_D, Vector3(-0.1, 1.9, 0.6), Vector3(1.4, 0.7, 0.4))
	CM.ball(b, 0.07, STEEL, Vector3(0.4, 1.95, 0.66))
	CM.ball(b, 0.07, STEEL, Vector3(0.55, 1.7, 0.62))


func _neck(b: Dictionary) -> void:
	for k in 5:
		CM.cyl(b, 0.16, 0.18, 0.22, STEEL if k % 2 == 0 else PINK_D, Vector3(k * 0.06, 0.1 + k * 0.2, 0), Vector3(0, 0, -15), 10)


func _head(b: Dictionary) -> void:
	CM.ball(b, 0.38, PINK, Vector3.ZERO, Vector3(1.1, 0.95, 0.9))
	CM.cyl(b, 0.0, 0.17, 0.55, BEAK, Vector3(0.55, -0.05, 0), Vector3(0, 0, -95), 10)
	# one huge silly eye each side (camera side shows)
	var s := CM.surf(Vector3.ZERO, 0.38, Vector3(1.1, 0.95, 0.9), 0.25, 0.25)
	CM.dot(b, s[0], s[1], 0.2, 0.22, INK, 0.0)
	CM.dot(b, s[0], s[1], 0.17, 0.19, Color(1, 1, 1), 0.005)
	CM.dot(b, s[0], s[1], 0.07, 0.08, INK, 0.009, 0.06, 0.02)
	CM.dot(b, s[0], s[1], 0.03, 0.03, Color(1, 1, 1), 0.013, 0.08, 0.05)
	# antenna crest
	CM.cyl(b, 0.03, 0.03, 0.4, STEEL, Vector3(-0.1, 0.48, 0), Vector3(0, 0, 20))
	CM.ball(b, 0.09, Color(0.4, 1.0, 0.5), Vector3(-0.17, 0.7, 0))


func _thigh(b: Dictionary) -> void:
	CM.ball(b, 0.2, STEEL, Vector3.ZERO)
	CM.cyl(b, 0.1, 0.13, 0.75, PINK_D, Vector3(0, -0.35, 0), Vector3.ZERO, 8)


func _shin(b: Dictionary) -> void:
	CM.ball(b, 0.13, STEEL, Vector3.ZERO)
	CM.cyl(b, 0.07, 0.08, 0.7, STEEL, Vector3(0, -0.35, 0), Vector3.ZERO, 8)
	CM.box(b, Vector3(0.45, 0.1, 0.25), BEAK, Vector3(0.12, -0.7, 0))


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
		var ph := _stride + k * PI
		(L[0] as Node3D).rotation.z = (sin(ph) * 0.8) if run else (0.6 if not g else 0.0)
		(L[1] as Node3D).rotation.z = (-maxf(0.0, cos(ph)) * 1.1) if run else (-1.2 if not g else 0.0)
	body.position.y = (absf(sin(_stride)) * 0.12 if run else 0.0)
	neck.rotation.z = lerp_angle(neck.rotation.z, (-0.9 if _peck > 0.0 else (-0.25 if run else 0.0) + sin(_t * 3.0) * 0.06), minf(1.0, dt * 14.0))
	head.rotation.z = -neck.rotation.z * 0.6 + sin(_t * 28.0) * 0.35 * _honk


## Signature: "HONK!" (head-bob honk) when a hero hops on or on victory, and
## the metal tail feathers fan out like a peacock on the flap double jump.
func _tail(b: Dictionary) -> void:
	for k in 5:
		var c: Color = [PINK_D, BEAK, PINK, STEEL, PINK_D][k]
		CM.box(b, Vector3(0.95, 0.15, 0.07), c, Vector3(-0.42, 0.05, 0.25 - k * 0.12), Vector3(0, 0, 10 + k * 16))
		CM.ball(b, 0.08, BEAK, Vector3(-0.85, 0.12 + k * 0.12, 0.25 - k * 0.12))


func _fl_tick(dt: float) -> void:
	_honk = move_toward(_honk, 0.0, dt * 1.6)
	_fan = move_toward(_fan, 0.0, dt * 1.5)
	tail.rotation.z = 0.15 + _fan * 0.7 + sin(_t * 4.0) * 0.06
	tail.scale = Vector3(1.0, 1.0 + _fan * 0.5, 1.0 + _fan * 0.8)


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" or what == "win":
		_honk = 1.0
		_pop_text("HONK!", Color(1.0, 0.7, 0.85))
