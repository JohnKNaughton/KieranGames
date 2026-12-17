extends "res://scripts/bs_vehicle.gd"
## Mega Mech (M6 finale): a huge 4-seat robot; every seat is a gun.
## Driver: stick stomps along, ✕ jump, □ chest cannon, ○ missile volley.
## Seat 2: near-shoulder machine gun, seat 3: far-shoulder laser,
## seat 4: back flak turret. Gunners aim 360° with the stick, □ fires.

const PURP := Color(0.55, 0.35, 0.85)
const PURP_D := Color(0.38, 0.22, 0.62)
const SILVER := Color(0.8, 0.82, 0.9)
const GOLD := Color(1.0, 0.8, 0.25)
const GLOW := Color(0.35, 1.0, 0.75)

var legs: Array = []
var turrets: Array = []   # Node3D per gunner seat (1..3)
var torso: Node3D
var chest: Node3D
var _stride := 0.0
var _recoil := 0.0
var _volley := 0
var lights: Array = []
var _disco := 0.0
var _light_t := 0.0
var _light_i := 0


func _setup() -> void:
	seats = 4
	heavy = true
	always_crush = true
	toy_weight = 0.15
	bounce_k = 0.7
	max_hp = 48.0
	armor = 0.7
	box_size = Vector2(4.6, 6.2)
	speed = 5.5   # QA4: +20% (the Core march was ~155 s of the mission)
	accel = 18.0
	jump_v = 13.0
	boom_r = 7.5
	ram_speed = 14.0
	seat_pos = [Vector3(0.55, 5.0, 0.0), Vector3(-0.95, 5.15, 1.35), Vector3(-0.95, 5.15, -1.35), Vector3(-1.25, 4.9, -0.6)]
	torso = pivot(body, "Torso", Vector3(0, 3.1, 0))
	part(torso, "mega_torso", _torso)
	chest = pivot(torso, "Chest", Vector3(1.55, 0.2, 0))
	part(chest, "mega_chestgun", _chestgun)
	for side in [1.0, -1.0]:
		var hip := pivot(torso, "Hip", Vector3(0, -0.6, 0.95 * side))
		part(hip, "mega_thigh", _thigh)
		var knee := pivot(hip, "Knee", Vector3(0, -1.2, 0))
		part(knee, "mega_shin", _shin)
		legs.append([hip, knee])
	for k in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = Toon.sphere_mesh(0.13, -1.0, 10, 5)
		mi.position = Vector3(-0.9 + k * 0.35, -0.2, 1.25)
		mi.scale = Vector3(1, 1, 0.5)
		mi.material_override = Toon.mat(GLOW, false, 2.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		torso.add_child(mi)
		lights.append(mi)
	var tp := [Vector3(-0.35, 2.15, 1.35), Vector3(-0.35, 2.15, -1.35), Vector3(-1.75, 1.6, 0)]
	for i in 3:
		var t := pivot(torso, "Turret%d" % (i + 1), tp[i] + Vector3(0, 0.25, 0))
		part(t, "mega_turret%d" % (i + 1), _turret_fn(i))
		turrets.append(t)


func _torso(b: Dictionary) -> void:
	CM.box(b, Vector3(3.2, 2.6, 2.4), PURP, Vector3(0, 0.6, 0))
	CM.ball(b, 1.5, PURP, Vector3(0, 1.6, 0), Vector3(1.1, 0.55, 0.85))
	CM.box(b, Vector3(3.35, 0.3, 2.55), PURP_D, Vector3(0, -0.6, 0))
	# shoulders (turret mounts)
	for z in [1.35, -1.35]:
		CM.cyl(b, 0.62, 0.7, 0.45, GOLD, Vector3(-0.35, 1.95, z), Vector3.ZERO, 16)
	# back mount + exhausts
	CM.cyl(b, 0.6, 0.7, 0.5, SILVER, Vector3(-1.75, 1.45, 0))
	for z in [0.6, -0.6]:
		CM.cyl(b, 0.18, 0.22, 1.0, Color(0.35, 0.35, 0.4), Vector3(-1.7, 0.6, z), Vector3(0, 0, 25))
	# cockpit hatch on top front
	CM.torus(b, 0.5, 0.7, GOLD, Vector3(0.55, 1.95, 0))
	# big friendly face on the chest front side
	var n := Vector3(0.35, 0.05, 1.0)
	eyes_on(b, Vector3(0.6, 1.05, 1.22), 0.36, 0.95, n)
	brow(b, Vector3(0.2, 1.6, 1.23), 0.3, -10.0, n)
	brow(b, Vector3(1.05, 1.6, 1.23), 0.3, 10.0, n)
	CM.dot(b, Vector3(0.65, 0.3, 1.22), n.normalized(), 0.5, 0.18, INK, 0.0)
	CM.dot(b, Vector3(0.65, 0.34, 1.22), n.normalized(), 0.42, 0.1, Color(1, 1, 1), 0.005)
	# glowing core lights
	# stripes
	CM.box(b, Vector3(3.25, 0.25, 2.45), GOLD, Vector3(0, -0.25, 0))


func _chestgun(b: Dictionary) -> void:
	CM.cyl(b, 0.42, 0.42, 0.4, SILVER, Vector3(0, 0, 0), Vector3(0, 0, -90), 14)
	CM.cyl(b, 0.3, 0.34, 1.3, PURP_D, Vector3(0.75, 0, 0), Vector3(0, 0, -90), 14)
	CM.cyl(b, 0.42, 0.42, 0.3, GOLD, Vector3(1.4, 0, 0), Vector3(0, 0, -90), 14)
	CM.cyl(b, 0.24, 0.24, 0.32, INK, Vector3(1.42, 0, 0), Vector3(0, 0, -90), 10)


func _thigh(b: Dictionary) -> void:
	CM.ball(b, 0.55, PURP_D.lightened(0.15), Vector3.ZERO)
	CM.box(b, Vector3(0.9, 1.3, 0.8), PURP_D, Vector3(0, -0.6, 0))


func _shin(b: Dictionary) -> void:
	CM.ball(b, 0.45, GOLD, Vector3.ZERO)
	CM.cyl(b, 0.42, 0.55, 1.25, PURP, Vector3(0, -0.65, 0), Vector3.ZERO, 14)
	CM.box(b, Vector3(1.9, 0.5, 1.1), PURP_D, Vector3(0.25, -1.05, 0))
	CM.box(b, Vector3(0.5, 0.35, 1.1), GOLD, Vector3(1.05, -1.1, 0), Vector3(0, 0, 15))


func _turret_fn(i: int) -> Callable:
	var cols := [Color(1.0, 0.45, 0.35), Color(0.35, 0.85, 1.0), Color(0.5, 1.0, 0.4)]
	var col: Color = cols[i]
	return func(b: Dictionary) -> void:
		CM.ball(b, 0.38, col, Vector3.ZERO, Vector3(1, 0.8, 1))
		if i == 2:
			for z in [0.18, -0.18]:
				CM.cyl(b, 0.1, 0.12, 1.0, Color(0.3, 0.3, 0.35), Vector3(0.55, 0, z), Vector3(0, 0, -90), 8)
		else:
			CM.cyl(b, 0.12, 0.14, 1.2, Color(0.3, 0.3, 0.35), Vector3(0.65, 0, 0), Vector3(0, 0, -90), 8)
			CM.cyl(b, 0.18, 0.18, 0.2, col, Vector3(1.2, 0, 0), Vector3(0, 0, -90), 10)


func _drive(dt: float, inp: Dictionary) -> void:
	ground_drive(dt, inp, speed, jump_v)


const GUNS := [["heavy", 0.08], ["beam", 0.22], ["flak", 0.3]]


func _seat_gun(i: int, dt: float, inp: Dictionary) -> void:
	var p = occupants[i]
	if i == 0:
		var dir := Vector2(facing, 0)
		var mv0: Vector2 = inp.get("move", Vector2.ZERO)
		if mv0.y < -0.4:
			dir = Vector2(facing, -0.75).normalized()   # chest cannon tips down at shin-huggers
		elif mv0.y > 0.4:
			dir = Vector2(facing, 0.6).normalized()
		if inp.get("fire", false) and ready_gun(i, "chest", 0.3):
			shoot(local_pt(Vector3(3.2, 3.3, 0)), dir, "shell", p)
			_recoil = 0.35
			if main != null and main.has_method("shake"):
				main.shake(0.12)
		if inp.get("bomb_p", false) and not inp.get("jump_p", false) and ready_gun(i, "volley", 1.2):
			for k in 6:
				shoot(local_pt(Vector3(-1.0 + k * 0.3, 5.4, 0)), Vector2(facing * 0.4, 1.0).rotated(-facing * k * 0.12), "homing", p)
	else:
		var a := stick_aim(i, inp, 9.0, dt)
		var g: Array = GUNS[i - 1]
		if inp.get("fire", false) and ready_gun(i, "gun", float(g[1])):
			var tp: Vector3 = (turrets[i - 1] as Node3D).position + torso.position
			shoot(local_pt(Vector3(tp.x, tp.y, 0)) + Vector3(a.x, a.y, 0) * 1.3, a.rotated(randf_range(-0.03, 0.03)), String(g[0]), p)


func _on_land() -> void:
	super._on_land()
	if main != null and main.has_method("shake"):
		main.shake(0.35)


func _anim(dt: float) -> void:
	_fl_tick(dt)
	var g := is_on_floor()
	if g:
		_stride += velocity.x * facing * dt * 1.2
	var walking := g and absf(velocity.x) > 0.3
	for k in legs.size():
		var L: Array = legs[k]
		var ph := _stride + k * PI
		(L[0] as Node3D).rotation.z = (sin(ph) * 0.35) if walking else (0.25 if not g else 0.0)
		(L[1] as Node3D).rotation.z = (-maxf(0.0, cos(ph)) * 0.45) if walking else (-0.5 if not g else 0.0)
	torso.position.y = 3.1 + (absf(sin(_stride)) * 0.15 if walking else 0.0)
	torso.rotation.z = sin(_stride * 2.0) * 0.03 if walking else 0.0
	_recoil = move_toward(_recoil, 0.0, dt * 1.5)
	chest.position.x = 1.55 - _recoil
	for i in turrets.size():
		var a: Vector2 = gun_aim[i + 1]
		(turrets[i] as Node3D).rotation.z = atan2(a.y, a.x * facing)
	var dy := torso.position.y - 3.1
	seat_pos[0] = Vector3(0.55, 5.0 + dy, 0.0)
	seat_pos[1] = Vector3(-0.95, 5.15 + dy, 1.35)
	seat_pos[2] = Vector3(-0.95, 5.15 + dy, -1.35)
	seat_pos[3] = Vector3(-1.25, 4.9 + dy, -0.6)


## Signature: chest "core" lights that chase in rainbow colours (a full disco
## when the squad's all aboard or on victory), a "FULL SQUAD!" call-out when the
## 4th hero climbs in, and a victory boogie.
const DISCO := [Color(1.0, 0.35, 0.45), Color(1.0, 0.85, 0.3), Color(0.35, 1.0, 0.75), Color(0.4, 0.7, 1.0), Color(0.85, 0.5, 1.0)]


func _fl_tick(dt: float) -> void:
	_disco = move_toward(_disco, 0.0, dt * 0.4)
	_light_t -= dt
	if _light_t <= 0.0:
		var full := free_seat() < 0
		_light_t = 0.12 if (_disco > 0.0 or full) else 0.5
		_light_i += 1
		for k in lights.size():
			var c: Color = DISCO[(_light_i + k) % DISCO.size()] if (_disco > 0.0 or full) else (GLOW if (_light_i + k) % 3 != 0 else GLOW.darkened(0.6))
			(lights[k] as MeshInstance3D).material_override = Toon.mat(c, false, 2.2)
	if _disco > 0.0:
		body.rotation.z = sin(_t * 9.0) * 0.06 * _disco
		body.position.y = absf(sin(_t * 9.0)) * 0.25 * _disco


func _flourish(what: String) -> void:
	super._flourish(what)
	if what == "in" and free_seat() < 0:
		_disco = 1.0
		_pop_text("FULL SQUAD!", Color(0.85, 0.6, 1.0))
	elif what == "win":
		_disco = 1.0
		_pop_text("MEGA!", Color(1.0, 0.85, 0.3))
