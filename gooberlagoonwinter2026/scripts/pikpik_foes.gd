extends Node3D
## Pikpik Island's creatures (LEVEL, agent L). Each is a "fight" task in group
## "pik_task": Pikpiks whack it, it fights back with one clear, slow, telegraphed
## move. They never hurt Wren. Kinds:
##   snicker  Snickerbug  giggling beetle: a spin that bowls Pikpiks over
##   cinder   Cindersnail puffs a cone of fire (Toasties don't mind)
##   blorp    Blorp       jelly with a teacup hat: a splash (Soggies don't mind)
##   zapmoth  Zapmoth     fluffy plug moth: a shock ring (Zippies don't mind)
##   walnut   Walnutter   rolls up and down its lane; stops to catch its breath
##   boss     Old Lintwick, an enormous sleepy dust bunny. Only ever bowls
##            Pikpiks over, and dozes off between moves.
## Beaten foes leave a pellet and stay away until Wren next comes ashore.

const Toon = preload("res://scripts/toon.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const CM = preload("res://scripts/char_models.gd")
const Fx = preload("res://scripts/fx.gd")

## kind -> [hp, body radius, need, reach, wind-up s, cooldown s, immune type, label height]
const KINDS := {
	"snicker": [6.0, 0.7, 1, 2.1, 0.9, 3.2, "", 1.9],
	"cinder": [12.0, 1.0, 2, 4.2, 1.2, 3.8, "toasty", 2.5],
	"blorp": [12.0, 1.0, 2, 2.8, 1.1, 3.4, "soggy", 2.8],
	"zapmoth": [10.0, 0.8, 2, 3.2, 1.2, 3.6, "zippy", 2.8],
	"walnut": [20.0, 1.1, 4, 1.7, 0.0, 0.0, "", 2.6],
	"boss": [150.0, 3.4, 6, 7.0, 1.6, 6.5, "", 7.2],
}
const MAX_LOST := 3               # most Pikpiks one puff can send home

var isle                          # pikpik_island.gd
var kind := "snicker"
var id := ""
var task_kind := "fight"
var need := 1
var max_workers := 8
var workers_now := 0
var hp := 6.0
var hp_max := 6.0
var down := false
var home := Vector3.ZERO          # island-local
var lane_b := Vector3.ZERO        # walnut: the other end of its lane
var state := "wander"             # wander | windup | act | rest | nap
var st := 0.0
var cd := 1.0
var t := 0.0
var goal := Vector3.ZERO
var body: Node3D
var alarm: Label3D
var ring: MeshInstance3D          # the telegraph on the ground
var bar: Label3D
var lost_total := 0               # tests
var moves := 0                    # tests: attacks made
var _lane_dir := 1.0
var _hit_cd := {}


static func make(isle_, kind_: String, id_: String, at: Vector3, lane := Vector3.INF) -> Node3D:
	var f = load("res://scripts/pikpik_foes.gd").new()
	f.isle = isle_
	f.kind = kind_
	f.id = id_
	f.name = "Foe_" + id_
	f.home = Vector3(at.x, isle_.ground_y(at.x, at.z), at.z)
	f.lane_b = lane
	f.position = f.home
	return f


func _ready() -> void:
	add_to_group("pik_task")
	var k: Array = KINDS[kind]
	hp_max = k[0]
	hp = hp_max
	need = k[2]
	max_workers = 24 if kind == "boss" else 10
	goal = home
	t = randf() * 9.0
	body = Node3D.new()
	body.name = "Body"
	body.rotation.y = PI   # faces whoever comes from the dock
	add_child(body)
	var look := _model(kind)
	if kind == "walnut":
		look.position.y = 1.1   # it rolls about its middle
	body.add_child(look)
	alarm = Toon.sign_label(self, "!", Vector3(0, k[7], 0), 150, Color("ffd23f"))
	alarm.visible = false
	bar = Toon.sign_label(self, "", Vector3(0, float(k[7]) + 0.1, 0), 60, Color("ffd8e4"))
	bar.visible = false
	# one ground ring per foe shows where its move will land
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = float(k[3]) - 0.22
	tm.outer_radius = float(k[3])
	tm.rings = 28
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = Toon.flat(Color("ffd23f"))
	ring.scale = Vector3(1, 0.1, 1)
	ring.position.y = 0.12
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	if kind == "boss":
		state = "nap"


func title() -> String:
	return {"snicker": "Snickerbug", "cinder": "Cindersnail", "blorp": "Blorp", "zapmoth": "Zapmoth", "walnut": "Walnutter", "boss": "Old Lintwick"}[kind]


# ------------------------------------------------------------------ contract

func accepts(_type: String) -> bool:
	if down or not visible:
		return false
	return not (kind == "walnut" and state == "act")   # nobody can hold on while it rolls


func is_done() -> bool:
	return down


func slots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var r: float = float(KINDS[kind][1]) + 0.35
	for i in max_workers:
		var a := TAU * i / max_workers
		out.append(global_position + Vector3(cos(a), 0, sin(a)) * r)
	return out


func work(delta: float, n: int) -> void:
	if down or not accepts("") or not isle.mode.active:   # nobody fights while Wren is off the island
		return
	hp -= delta * n
	if state == "nap" and kind == "boss":
		_set_state("wander")
		cd = 2.0
	if hp <= 0.0:
		beaten()


func beaten() -> void:
	down = true
	hp = 0.0
	ring.visible = false
	alarm.visible = false
	bar.visible = false
	Sfx.play_at("pop", global_position)
	Fx.dust(global_position + Vector3(0, 0.6, 0), 7 if kind != "boss" else 16, Color("fff3e0"), 0.5 if kind != "boss" else 1.0)
	if kind == "boss":
		_set_state("sleep")
		isle.boss_beaten()
		return
	visible = false
	isle.foe_beaten(self)


## Back home, fresh (Wren comes ashore again; load).
func revive() -> void:
	down = false
	visible = true
	hp = hp_max
	position = home
	goal = home
	cd = 1.0
	_set_state("nap" if kind == "boss" else "wander")


## The boss was already beaten (load): asleep for good, out of the way.
func retire() -> void:
	down = true
	hp = 0.0
	_set_state("sleep")


# ------------------------------------------------------------------ behaviour

func _set_state(s: String) -> void:
	state = s
	st = 0.0
	if alarm:
		alarm.visible = s == "windup"
		ring.visible = s == "windup"


func _physics_process(delta: float) -> void:
	if isle == null or isle.mode == null or not isle.mode.active:
		return
	if not isle.near_captain(global_position, 42.0):
		return
	t += delta
	st += delta
	cd -= delta
	bar.visible = not down and hp < hp_max - 0.01
	if bar.visible:
		var f := ceili(hp / hp_max * 6.0)
		bar.text = "●".repeat(f) + "○".repeat(6 - f)
	_animate(delta)
	if down:
		return
	match kind:
		"walnut":
			_walnut(delta)
		"boss":
			_boss(delta)
		_:
			_critter(delta)


func _units(r: float) -> Array:
	return isle.mode.squad.units_near(global_position, r)


func _critter(delta: float) -> void:
	var k: Array = KINDS[kind]
	if state == "windup":
		if st >= float(k[4]):
			_attack()
			_set_state("rest")
			cd = k[5]
		return
	if state == "rest":
		if st > 1.1:
			_set_state("wander")
		return
	if cd <= 0.0 and not _units(float(k[3]) * 0.8).is_empty():
		_face_units(float(k[3]))
		_set_state("windup")
		Sfx.play_at("blip", global_position, 0.2, -4.0)
		return
	# stroll round home; amble toward Pikpiks that come close
	var near := _units(7.0)
	if not near.is_empty() and workers_now == 0:
		goal = isle.to_local((near[0].pos as Vector3))
		if Vector2(goal.x - home.x, goal.z - home.z).length() > 7.0:
			goal = home
	elif Vector2(goal.x - position.x, goal.z - position.z).length() < 0.6 or st > 6.0:
		st = 0.0
		var a := randf() * TAU
		goal = home + Vector3(cos(a), 0, sin(a)) * randf_range(1.0, 4.0)
	if workers_now == 0:
		_step(goal, 1.3, delta)


func _step(to: Vector3, speed: float, delta: float) -> bool:
	var d := Vector3(to.x - position.x, 0, to.z - position.z)
	if d.length() < 0.15:
		return true
	var s := d.normalized() * minf(speed * delta, d.length())
	var np := position + s
	var tp := "soggy" if kind == "blorp" else "foe"
	if not isle.walkable(np.x, np.z, tp):
		goal = home
		return true
	np.y = isle.ground_y(np.x, np.z)
	position = np
	body.rotation.y = lerp_angle(body.rotation.y, atan2(d.x, d.z), 1.0 - exp(-6.0 * delta))
	return false


func _face_units(r: float) -> void:
	var u := _units(r)
	if u.is_empty():
		return
	var d: Vector3 = (u[0].pos as Vector3) - global_position
	body.rotation.y = atan2(d.x, d.z)


func _attack() -> void:
	moves += 1
	var k: Array = KINDS[kind]
	var r: float = k[3]
	var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
	match kind:
		"snicker":
			Sfx.play_at("roll", global_position)
			_knock(r, 5.0)
		"blorp":
			Sfx.play_at("splash_small", global_position)
			Fx.impact(global_position + Vector3(0, 0.8, 0), Color("9ff0ff"), 1.6)
			_knock(r, 5.5, "soggy")
		"cinder":
			Sfx.play_at("fuse_light", global_position)
			for i in 5:
				Fx.dust(global_position + fwd * (1.0 + i * 0.7) + Vector3(0, 0.5, 0), 2, Color("ff9a4a"), 0.45)
			_burn(r, "toasty", fwd)
		"zapmoth":
			Sfx.play_at("target", global_position)
			Fx.sparks(global_position + Vector3(0, 1.0, 0), Color("d8b8ff"), 9)
			_burn(r, "zippy", Vector3.ZERO)
		"boss":
			Sfx.play_at("land", global_position)
			Fx.dust(global_position, 12, Color("d8d0e0"), 0.8)
			_knock(r, 8.0)
			Game.rumble(0.3, 0.5, 0.25)


func _knock(r: float, power: float, immune := "") -> void:
	for u in _units(r):
		if u.type == immune:
			continue
		var d: Vector3 = (u.pos as Vector3) - global_position
		d.y = 0.0
		d = d.normalized() if d.length() > 0.05 else Vector3.BACK
		isle.mode.squad.knock(u, d * power + Vector3(0, power * 0.7, 0))


## A puff of fire / a shock: sends a few of the wrong type home as seeds, and
## just bowls the rest of them over.
func _burn(r: float, immune: String, fwd: Vector3) -> void:
	var n := 0
	for u in _units(r):
		if u.type == immune:
			continue
		var d: Vector3 = (u.pos as Vector3) - global_position
		d.y = 0.0
		if fwd != Vector3.ZERO and d.length() > 1.4 and d.normalized().dot(fwd) < 0.55:
			continue
		if n < MAX_LOST:
			n += 1
			lost_total += 1
			isle.mode.squad.lose(u)
		else:
			d = d.normalized() if d.length() > 0.05 else Vector3.BACK
			isle.mode.squad.knock(u, d * 4.0 + Vector3(0, 3.0, 0))


## Rolls to one end of the lane, sits puffing for a while, rolls back.
func _walnut(delta: float) -> void:
	if state == "act":
		var to := lane_b if _lane_dir > 0.0 else home
		if _step(to, 4.2, delta):
			_lane_dir = -_lane_dir
			_set_state("rest")
			return
		for key in _hit_cd.keys():
			_hit_cd[key] -= delta
			if _hit_cd[key] <= 0.0:
				_hit_cd.erase(key)
		var fwd := Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))
		for u in _units(1.7):
			if _hit_cd.has(u):
				continue
			_hit_cd[u] = 1.5
			moves += 1
			var side := fwd.cross(Vector3.UP)
			if side.dot((u.pos as Vector3) - global_position) < 0.0:
				side = -side
			isle.mode.squad.knock(u, side * 4.0 + fwd * 2.0 + Vector3(0, 3.5, 0))
	elif state == "rest":
		# a long breather; a short warning before the next roll
		alarm.visible = st > 4.6
		if st > 5.6:
			_set_state("act")
	else:
		_set_state("rest")


func _boss(delta: float) -> void:
	if state == "nap":
		# wakes when a troop comes close or Pikpiks start on him
		if _units(9.0).size() >= 6 and st > 1.0:
			_set_state("wander")
			cd = 1.5
			Sfx.play_at("baa", global_position, 0.0, -2.0)
			Game.hud.toast("Old Lintwick stirs. He was having the nicest dream about a cupboard.", 4.0)
		return
	if state == "windup":
		if st >= 1.6:
			_attack()
			_set_state("rest")
		return
	if state == "rest":
		# flops down, puffed out: the moment to pile on (longer the sleepier he gets)
		if st > lerpf(6.0, 3.8, hp / hp_max):
			_set_state("wander")
			cd = lerpf(5.0, 2.5, hp / hp_max)
		return
	if cd <= 0.0:
		if _units(9.0).is_empty():
			if st > 12.0:
				_set_state("nap")
			return
		_set_state("windup")
		Sfx.play_at("whale", global_position, 0.1, -6.0)


# ------------------------------------------------------------------ looks

func _animate(delta: float) -> void:
	var s := Vector3.ONE
	match state:
		"windup":
			var q := clampf(st / maxf(0.2, float(KINDS[kind][4])), 0.0, 1.0)
			s = Vector3(1.0 + 0.22 * q, 1.0 - 0.28 * q, 1.0 + 0.22 * q) + Vector3.ONE * sin(st * 38.0) * 0.02
			ring.scale = Vector3(0.4 + 0.6 * q, 0.1, 0.4 + 0.6 * q)
		"rest":
			var q2 := exp(-st * 4.0)
			s = Vector3(1.0 - 0.25 * q2, 1.0 + 0.35 * q2, 1.0 - 0.25 * q2) if st < 0.5 else Vector3.ONE * (1.0 + 0.04 * sin(t * 7.0))
		"nap", "sleep":
			s = Vector3(1.06, 0.86, 1.06) + Vector3(0.03, -0.05, 0.03) * sin(t * 1.3)
		_:
			s = Vector3.ONE + Vector3(0.04, -0.05, 0.04) * sin(t * 6.0)
	body.scale = s
	var m: Node3D = body.get_child(0)
	if kind == "walnut":
		if state == "act":
			m.rotation.x = fmod(m.rotation.x + delta * 4.2, TAU)
		else:
			m.rotation.x = lerp_angle(m.rotation.x, 0.0, 1.0 - exp(-6.0 * delta))
	elif kind == "zapmoth":
		m.position.y = 0.55 + sin(t * 3.0) * 0.15
		for i in 2:
			(m.get_child(m.get_child_count() - 2 + i) as Node3D).rotation.z = (0.35 + 0.35 * sin(t * 14.0)) * (1.0 if i == 0 else -1.0)
	elif kind == "snicker" and state == "rest" and st < 0.6:
		m.rotation.y = st / 0.6 * TAU * 2.0
	elif kind == "boss" and state == "windup":
		m.rotation.z = sin(st * 18.0) * 0.06
	else:
		m.rotation = Vector3.ZERO


static var _cache := {}


## Baked meshes are shared by every foe of a kind.
static func _model(k: String) -> Node3D:
	if not _cache.has(k):
		_cache[k] = _bake(k)
	var n := Node3D.new()
	var parts: Array = _cache[k]
	CM.place(n, parts[0], "body")
	CM.place(n, parts[1], "flat", "Face", CM.FACE_VIS)
	if parts.size() > 3:   # moth wings
		for sx in [1.0, -1.0]:
			var w := Node3D.new()
			n.add_child(w)
			CM.place(w, parts[3] if sx > 0.0 else parts[4], "body")
	return n


static func _bake(k: String) -> Array:
	var b := GM.begin()
	var fb := GM.begin()
	var extra: Array = []
	match k:
		"snicker":
			var c := Color("6fb1ff")
			CM.ball(b, 0.62, c, Vector3(0, 0.58, -0.1), Vector3(1, 0.85, 1.15))
			for i in 3:
				CM.ball(b, 0.5, Color("fff6d8"), Vector3(0, 0.66, -0.55 + i * 0.4), Vector3(1.06 - absf(i - 1) * 0.16, 0.9, 0.16))
			CM.ball(b, 0.4, Color("ffe2a8"), Vector3(0, 0.55, 0.62))
			for sx in [-1.0, 1.0]:
				CM.cyl(b, 0.03, 0.04, 0.45, Color("3a4a7a"), Vector3(sx * 0.18, 1.02, 0.72), Vector3(20, 0, -sx * 18), 6)
				CM.ball(b, 0.1, Color("ff7aa8"), Vector3(sx * 0.26, 1.25, 0.8))
				for q in 3:
					CM.ball(b, 0.13, Color("3a4a7a"), Vector3(sx * 0.56, 0.13, -0.5 + q * 0.42), Vector3(1, 0.8, 1.2))
			CM.face(fb, fb, Vector3.ZERO, Vector3(0, 0.55, 0.62), 0.4, Vector3.ONE, {"mood": "grin", "bead": true, "ew": 0.15, "blush": Color("ff9fb8")})
		"cinder":
			CM.ball(b, 0.5, Color("ffcf9a"), Vector3(0, 0.36, 0.5), Vector3(0.9, 0.75, 1.5))
			CM.ball(b, 0.42, Color("ffcf9a"), Vector3(0, 0.85, 1.05))
			# a swirl shell like a toasted bun
			CM.ball(b, 0.92, Color("a8562e"), Vector3(0, 0.95, -0.25), Vector3(0.8, 1, 1))
			for i in 3:
				CM.torus(b, 0.32 + i * 0.22, 0.46 + i * 0.22, Color("ffb04a") if i % 2 == 0 else Color("d2703a"), Vector3(0, 0.95, -0.25), Vector3(0, 0, 90), Vector3(1, 3.0 - i * 0.7, 1))
			CM.cyl(b, 0.16, 0.24, 0.3, Color("6a3a2a"), Vector3(0, 1.95, -0.3), Vector3.ZERO, 10)
			for sx in [-1.0, 1.0]:
				CM.cyl(b, 0.05, 0.06, 0.4, Color("ffcf9a"), Vector3(sx * 0.2, 1.3, 1.1), Vector3(0, 0, -sx * 14), 6)
				CM.ball(b, 0.11, Color("ff8a4a"), Vector3(sx * 0.25, 1.52, 1.1))
			CM.face(fb, fb, Vector3.ZERO, Vector3(0, 0.85, 1.05), 0.42, Vector3.ONE, {"mood": "grump", "bead": true, "ew": 0.14, "blush": Color("ff8a5a")})
		"blorp":
			var jc := Color("7fd8ff")
			CM.ball(b, 0.95, jc, Vector3(0, 0.72, 0), Vector3(1, 0.85, 1))
			CM.ball(b, 0.35, jc.lightened(0.35), Vector3(0.45, 1.1, 0.35), Vector3(1, 0.7, 1))
			for i in 6:
				var a := TAU * i / 6.0
				CM.ball(b, 0.3, jc.darkened(0.12), Vector3(cos(a) * 0.75, 0.2, sin(a) * 0.75))
			# teacup hat
			CM.cyl(b, 0.42, 0.28, 0.42, Color("fff6ec"), Vector3(0, 1.68, 0), Vector3.ZERO, 14)
			CM.torus(b, 0.36, 0.44, Color("ff8fb1"), Vector3(0, 1.88, 0))
			CM.torus(b, 0.1, 0.18, Color("fff6ec"), Vector3(0.48, 1.68, 0), Vector3(90, 0, 0))
			CM.face(fb, fb, Vector3.ZERO, Vector3(0, 0.72, 0), 0.95, Vector3(1, 0.85, 1), {"mood": "o", "bead": true, "ew": 0.1, "blush": Color("ff9fc8")})
		"zapmoth":
			CM.ball(b, 0.55, Color("f6e9ff"), Vector3(0, 0.75, 0), Vector3(1, 1.05, 1))
			CM.ball(b, 0.45, Color("c9a0f5"), Vector3(0, 0.45, -0.35), Vector3(1, 1, 1.3))
			CM.ball(b, 0.42, Color("fff6d8"), Vector3(0, 1.12, 0.3))
			for sx in [-1.0, 1.0]:
				CM.cyl(b, 0.04, 0.04, 0.5, Color("5a3a8a"), Vector3(sx * 0.2, 1.65, 0.3), Vector3(0, 0, -sx * 16), 6)
				CM.box(b, Vector3(0.1, 0.22, 0.05), Color("ffd23f"), Vector3(sx * 0.28, 1.98, 0.3))
			for sx in [1.0, -1.0]:
				var wb := GM.begin()
				CM.ball(wb, 0.75, Color("b78bff"), Vector3(sx * 0.95, 0.95, -0.1), Vector3(1.1, 0.1, 0.8))
				CM.ball(wb, 0.35, Color("ffe27a"), Vector3(sx * 1.1, 1.0, -0.1), Vector3(1, 0.14, 0.9))
				CM.ball(wb, 0.5, Color("8a5ae0"), Vector3(sx * 0.75, 0.85, -0.6), Vector3(1, 0.1, 0.8))
				extra.append(GM.commit(wb))
			CM.face(fb, fb, Vector3.ZERO, Vector3(0, 1.12, 0.3), 0.42, Vector3.ONE, {"mood": "smile", "bead": true, "ew": 0.16, "blush": Color("ffa8d0")})
		"walnut":
			var wc := Color("b98a52")
			CM.ball(b, 1.1, wc, Vector3(0, 0, 0), Vector3(1, 1, 1))
			for i in 7:
				var a := TAU * i / 7.0
				CM.ball(b, 0.34, wc.darkened(0.18), Vector3(0.35 * sin(a * 2.0), cos(a) * 0.95, sin(a) * 0.95), Vector3(1.5, 0.8, 0.8), Vector3(rad_to_deg(a), 0, 20))
			CM.torus(b, 1.0, 1.16, wc.darkened(0.35), Vector3.ZERO, Vector3(0, 0, 90))
			CM.ball(b, 0.5, Color("ffe2b0"), Vector3(0, 0.1, 0.78), Vector3(1, 1, 0.6))
			for sx in [-1.0, 1.0]:
				CM.ball(b, 0.2, Color("ffe2b0"), Vector3(sx * 0.5, -0.9, 0.5))
			CM.face(fb, fb, Vector3.ZERO, Vector3(0, 0.1, 0.78), 0.5, Vector3(1, 1, 0.6), {"mood": "grump", "bead": true, "ew": 0.15, "blush": Color("ff9a7a")})
		"boss":
			var fc := Color("b9aecb")
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			CM.ball(b, 2.7, fc, Vector3(0, 2.5, 0), Vector3(1.1, 0.92, 1.05), Vector3.ZERO, 20)
			for i in 26:
				var a := i * 2.4
				var v := rng.randf_range(-0.55, 0.9)
				var rr := sqrt(1.0 - v * v)
				CM.ball(b, rng.randf_range(0.5, 0.95), fc.lightened(rng.randf_range(-0.08, 0.16)), Vector3(cos(a) * rr * 2.75, 2.5 + v * 2.3, sin(a) * rr * 2.6), Vector3.ONE, Vector3.ZERO, 10)
			# an odd sock for each ear, a lost button, a bit of string
			for sx in [-1.0, 1.0]:
				var sc := Color("ff8fb1") if sx < 0.0 else Color("8fe0c0")
				CM.ball(b, 0.62, sc, Vector3(sx * 1.4, 5.3, 0), Vector3(0.75, 1.9, 0.6), Vector3(0, 0, -sx * 18))
				CM.ball(b, 0.55, Color("fff6ec"), Vector3(sx * 1.68, 6.25, 0), Vector3(0.8, 0.5, 0.7), Vector3(0, 0, -sx * 18))
				CM.ball(b, 0.8, fc.lightened(0.1), Vector3(sx * 1.7, 0.5, 1.5), Vector3(1, 0.6, 1.2))
			CM.cyl(b, 0.42, 0.42, 0.16, Color("e0453a"), Vector3(0.95, 3.6, 2.3), Vector3(70, 0, 18), 14)
			CM.torus(b, 2.62, 2.8, Color("ffd23f"), Vector3(0, 1.6, 0), Vector3(8, 0, 4), Vector3(1.06, 1, 1.02))
			CM.face(fb, fb, Vector3.ZERO, Vector3(0, 2.5, 0.35), 2.75, Vector3(1.0, 0.92, 1.0), {"mood": "sleepy", "blush": Color("e88fb0"), "ev": 0.02})
	var out := [GM.commit(b), GM.commit(fb), null]
	if not extra.is_empty():
		out.append_array(extra)
	return out
