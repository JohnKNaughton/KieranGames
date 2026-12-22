extends "res://scripts/bs_vehicle.gd"
## Bubble Sub (M2 water): round brass submarine with porthole eyes.
## In water: free 8-way swim. On land / in air it flops along slowly.
## Driver: ✕ bubble dash, □ twin nose guns, ○ torpedo.
## Seat 2: hatch gunner (stick aims 360°, □ fires).

const BRASS := Color(0.93, 0.7, 0.28)
const BRASS_D := Color(0.7, 0.47, 0.18)
const GLASS := Color(0.45, 0.88, 0.95)
const RED := Color(0.9, 0.3, 0.25)

var prop: Node3D
var gun2: Node3D
var _dash_cd := 0.0
var _gun_side := 1.0
var _bub_t := 0.0
var bubbles := 0          # tests
const SETTLE_V := 1.2      # m/s an empty sub sinks at, to rest on the bottom
var _settle := 0.0


func _setup() -> void:
	seats = 2
	can_swim = true
	max_hp = 20.0
	box_size = Vector2(3.6, 2.4)
	speed = 7.0
	accel = 22.0
	jump_v = 5.0
	boom_r = 4.5
	seat_pos = [Vector3(0.35, 1.45, 0.0), Vector3(-0.85, 1.6, 0.0)]
	part(body, "sub_hull", _hull)
	prop = pivot(body, "Prop", Vector3(-2.05, 1.05, 0))
	part(prop, "sub_prop", _prop)
	gun2 = pivot(body, "Gun2", Vector3(-0.85, 2.0, 0.45))
	part(gun2, "sub_gun2", _gun2)


func _hull(b: Dictionary) -> void:
	CM.ball(b, 1.0, BRASS, Vector3(0, 1.05, 0), Vector3(1.75, 1.0, 0.95))
	# rivet band + belly stripe
	CM.torus(b, 0.88, 1.02, BRASS_D, Vector3(-0.55, 1.05, 0), Vector3(0, 0, 90), Vector3(1, 1, 0.95))
	CM.ball(b, 0.9, RED, Vector3(0, 0.55, 0), Vector3(1.55, 0.38, 0.8))
	# conning tower (open top: riders stand in it)
	CM.cyl(b, 0.55, 0.62, 0.7, BRASS_D, Vector3(0.35, 1.95, 0), Vector3.ZERO, 16)
	CM.torus(b, 0.48, 0.64, BRASS, Vector3(0.35, 2.3, 0))
	CM.cyl(b, 0.38, 0.44, 0.35, BRASS_D, Vector3(-0.85, 1.95, 0))
	# periscope
	CM.cyl(b, 0.07, 0.07, 1.0, Color(0.4, 0.4, 0.45), Vector3(0.75, 2.6, -0.2))
	CM.box(b, Vector3(0.35, 0.16, 0.16), Color(0.4, 0.4, 0.45), Vector3(0.88, 3.1, -0.2))
	# fins
	CM.box(b, Vector3(0.7, 0.9, 0.12), RED, Vector3(-1.75, 1.6, 0), Vector3(0, 0, -30))
	CM.box(b, Vector3(0.7, 0.12, 1.4), RED, Vector3(-1.75, 1.0, 0), Vector3(0, 0, 0))
	# nose guns
	for z in [0.55, -0.55]:
		CM.cyl(b, 0.1, 0.12, 0.7, Color(0.3, 0.3, 0.34), Vector3(1.75, 0.85, z), Vector3(0, 0, -90), 10)
	# torpedo tube
	CM.cyl(b, 0.2, 0.22, 0.4, BRASS_D, Vector3(1.55, 0.45, 0), Vector3(0, 0, -90), 12)
	# side portholes
	for x in [-1.1, -0.35]:
		var s := CM.surf(Vector3(0, 1.05, 0), 1.0, Vector3(1.75, 1.0, 0.95), x / 1.75, 0.05)
		CM.dot(b, s[0], s[1], 0.27, 0.27, BRASS_D, 0.0)
		CM.dot(b, s[0], s[1], 0.2, 0.2, GLASS, 0.006)
		CM.dot(b, s[0], s[1], 0.07, 0.05, Color(1, 1, 1), 0.012, 0.07, 0.08)
	# front porthole EYES
	for u in [0.55, 0.8]:
		var s2 := CM.surf(Vector3(0, 1.05, 0), 1.0, Vector3(1.75, 1.0, 0.95), u, 0.2)
		var nn: Vector3 = s2[1]
		CM.dot(b, s2[0], nn, 0.27, 0.3, BRASS_D, 0.0)
		CM.dot(b, s2[0], nn, 0.22, 0.25, Color(1, 1, 1), 0.006)
		CM.dot(b, s2[0], nn, 0.12, 0.14, INK, 0.01, 0.06, -0.02)
		CM.dot(b, s2[0], nn, 0.045, 0.045, Color(1, 1, 1), 0.014, 0.09, 0.05)
	# smile
	var sm := CM.surf(Vector3(0, 1.05, 0), 1.0, Vector3(1.75, 1.0, 0.95), 0.72, -0.2)
	CM.dot(b, sm[0], sm[1], 0.22, 0.06, INK, 0.01, 0, 0, -8)


func _prop(b: Dictionary) -> void:
	CM.cyl(b, 0.12, 0.18, 0.3, BRASS_D, Vector3(0.1, 0, 0), Vector3(0, 0, 90), 10)
	for k in 3:
		CM.box(b, Vector3(0.08, 0.7, 0.24), BRASS, Vector3(-0.05, 0, 0), Vector3(k * 120.0, 0, 0) + Vector3(0, 20, 0))


func _gun2(b: Dictionary) -> void:
	CM.ball(b, 0.2, Color(0.35, 0.35, 0.4), Vector3.ZERO)
	CM.cyl(b, 0.07, 0.08, 0.75, Color(0.25, 0.25, 0.3), Vector3(0.4, 0, 0), Vector3(0, 0, -90), 8)


func swimming() -> bool:
	return medium == "water"


func _drive(dt: float, inp: Dictionary) -> void:
	_dash_cd -= dt
	if swimming():
		free_drive(dt, inp, speed, accel)
		if not occupied():
			# an empty sub settles gently to the seabed (never drifts up into the HUD band)
			_settle = move_toward(_settle, SETTLE_V, 2.0 * dt)
			velocity.y = -_settle
			if is_on_floor():
				_settle = 0.0
		else:
			_settle = 0.0
		if occupied() and (inp.is_empty() or (inp.get("move", Vector2.ZERO) as Vector2).length() < 0.2):
			velocity.y += sin(_t * 2.0) * 0.4 * dt   # lazy bob
		if inp.get("jump_p", false) and _dash_cd <= 0.0:
			var mv: Vector2 = inp.get("move", Vector2.ZERO)
			var d := mv.normalized() if mv.length() > 0.3 else Vector2(facing, 0)
			velocity += Vector3(d.x, d.y, 0) * 11.0
			_dash_cd = 0.7
			_squash = 0.35
			_sfx("splash", -6.0)
		# don't breach: the surface caps upward speed
		if velocity.y > 0.0 and main != null:
			var m = main.get("mission")
			if m != null and m.has_method("medium_at") and String(m.medium_at(global_position + Vector3(0, box_size.y + 0.2, 0))) != "water":
				velocity.y = minf(velocity.y, 0.6)
	else:
		# beached: slow flop-hops
		ground_drive(dt, inp, 2.8, jump_v)
		if is_on_floor() and absf(velocity.x) > 0.5 and int(_t * 3.0) % 2 == 0:
			velocity.y = 3.0
			_squash = 0.25


func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	if i == 0:
		if inp.get("fire", false) and ready_gun(i, "mg", 0.11):
			_gun_side = -_gun_side
			shoot(local_pt(Vector3(2.2, 0.85 + _gun_side * 0.12, 0)), Vector2(facing, 0).rotated(randf_range(-0.03, 0.03)), "mg", p)
		if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "torp", 0.7):
			shoot(local_pt(Vector3(1.9, 0.45, 0)), Vector2(facing, 0), "torpedo", p)
			velocity.x -= facing * 2.0
	else:
		var a := stick_aim(i, inp, 9.0, dt)
		if inp.get("fire", false) and ready_gun(i, "mg", 0.12):
			shoot(local_pt(Vector3(-0.85, 2.0, 0)) + Vector3(a.x, a.y, 0) * 0.8, a, "heavy", p)


func _anim(dt: float) -> void:
	_fl_tick(dt)
	prop.rotation.x += dt * (6.0 + absf(velocity.x) * 3.0)
	var g: Vector2 = gun_aim[1] if seats > 1 else Vector2(1, 0)
	gun2.rotation.z = atan2(g.y, g.x * facing)
	var tilt := clampf(velocity.y * 0.05, -0.3, 0.3) if swimming() else 0.0
	body.rotation.z = lerp_angle(body.rotation.z, tilt, minf(1.0, dt * 5.0))
	body.position.y = sin(_t * 2.2) * 0.08 if swimming() else 0.0


## Signature: a bubble trail streams from the propeller (thick when moving,
## a lazy blub when idle), and a "GLUB GLUB!" burst on hop-in / victory.
func _fl_tick(dt: float) -> void:
	if not swimming():
		return
	_bub_t -= dt
	var fast := velocity.length() > 1.5
	if _bub_t > 0.0:
		return
	_bub_t = 0.05 if fast else 0.4
	var f := _fx()
	if f == null or not f.has_method("blob"):
		return
	var at := local_pt(Vector3(-2.2, 1.05, 0)) + Vector3(randf_range(-0.2, 0.2), randf_range(-0.25, 0.25), 0.5)
	f.blob(at, Vector3(-facing * randf_range(0.5, 1.5), randf_range(0.8, 1.8), 0), randf_range(0.07, 0.16), randf_range(0.9, 1.5), Color(0.85, 0.97, 1.0, 0.4), -2.5, randf_range(0.18, 0.26), 1.2)   # ART (QA7 V-4): faint trail
	bubbles += 1


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" or what == "win":
		_pop_text("GLUB GLUB!", Color(0.6, 0.95, 1.0))
		var f := _fx()
		if f != null and f.has_method("blob"):
			for k in 10:
				f.blob(global_position + Vector3(randf_range(-1.5, 1.5), randf_range(0.5, 2.0), 0.6), Vector3(randf_range(-1, 1), randf_range(1.5, 3.0), 0), randf_range(0.1, 0.2), 1.2, Color(0.85, 0.97, 1.0, 0.4), -2.0, 0.25, 1.0)   # ART (QA7 V-4)
