extends "res://scripts/bs_boss.gd"
## Mission 1 boss: THE SLOP BARON'S BATHYSPHERE. A giant brass art-deco diving
## bell on two stompy legs, a rear screw and two goofy top rotors, piloted by
## the Slop Baron himself (top hat, monocle, a moustache you could hang laundry
## on). Two Miracle Slop tanks ride on its back.
## Weak points: the porthole glass (x1.6, cracks as phases pass) and the two
## slop tanks (x2, breakable: each break staggers it and spills goo).
## Phases: 0 stomp + porthole cannon + stomp shockwave
##         1 (glass cracks) + mortar lobs, goons out of the hatch
##         2 (glass shatters, the Slop Itself giggles inside) + rotor hover sweep
##            dropping slop, a faster 5-way cannon
## Arena: the bathysphere stays inside `arena` (feet on arena.position.y).

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")
const Toon = preload("res://scripts/toon.gd")

const BRASS := Color("e8b64a")
const BRASS_D := Color("b07a2a")
const HULL := Color("2e8f8a")       # deco teal plates
const CREAM := Color("f4ead2")
const SLOP := Color("9be33c")
const INK := Color(0.10, 0.07, 0.13)
const YAW := -0.75                  # 3/4 view, porthole toward the heroes (-X)
const S := 1.3                      # overall size (about 10 m tall)

var rig: Node3D
var hullp: Node3D        # bobs
var leg_l: Node3D
var leg_r: Node3D
var screw: Node3D
var rotors: Array = []
var baron: Node3D
var cracks1: Node3D
var cracks2: Node3D
var slop_face: Node3D
var glass_mi: MeshInstance3D
var tank_nodes: Array = []
var p_glass: Node3D
var p_hull: Node3D
var p_legs: Node3D
var p_tanks: Array = []
var vel := Vector3.ZERO
var ground := 0.0
var goal_x := 0.0
var plan: Array = []
var step_t := 0.0
var lift := 0.0           # visual hull drop/raise (crouch)
var rotor_spin := 0.0
var goons_out := 0
var volley := 0
const RISE_V := 13.0      # stomp hop speed (airborne time ~0.87 s)


## Wind-up time before an attack fires. Phase 0 (the first third) is the gentle
## one: longer tells so a fresh squad can read the moves (QA4: 65% of M1 deaths).
func _wind(base: float) -> float:
	return base + (0.4 if phase == 0 else (0.15 if phase == 1 else 0.0))


## Legs/hull only hurt once the stomp is actually in the air (not during the
## crouch tell), so a hero standing by the feet has time to step away.
func is_harmful(p: Node3D) -> bool:
	if not super.is_harmful(p):
		return false
	return state != "stomp" or st >= _wind(0.8)


func _init() -> void:
	harm_states = {"legs": ["stomp"], "hull": ["stomp"]}   # telegraphed attacks only; other contact = a harmless bump
	boss_name = "THE SLOP BARON'S BATHYSPHERE"
	name = "THE SLOP BARON'S BATHYSPHERE"     # hits report a real name, not "@Node3D@..."
	base_hp = 460.0
	phase_at = [0.66, 0.33]
	intro_time = 2.6


func _build() -> void:
	ground = arena.position.y
	global_position = Vector3(arena.end.x - 6.0, ground + 12.0, 0)   # drops in from above
	goal_x = global_position.x
	rig = Node3D.new()
	rig.name = "Rig"
	rig.rotation.y = YAW
	rig.scale = Vector3.ONE * S
	add_child(rig)
	hullp = Node3D.new()
	hullp.name = "Hull"
	rig.add_child(hullp)
	_build_hull()
	_build_legs()
	_build_baron()
	# hit parts (boss-local XY, unrotated)
	p_glass = add_part("glass", _r(Rect2(-2.9, 3.3, 1.4, 2.2)), Vector3.ZERO, 1.6, -1.0, false)
	p_hull = add_part("hull", _r(Rect2(-1.9, 2.3, 4.0, 3.5)), Vector3.ZERO, 0.6, -1.0, true)
	p_legs = add_part("legs", _r(Rect2(-2.0, 0.0, 4.0, 2.3)), Vector3.ZERO, 0.5, -1.0, true)
	p_tanks.append(add_part("tank_a", _r(Rect2(-0.9, 5.7, 1.1, 2.2)), Vector3.ZERO, 2.0, base_hp * 0.07, false))
	p_tanks.append(add_part("tank_b", _r(Rect2(0.5, 5.6, 1.1, 2.2)), Vector3.ZERO, 2.0, base_hp * 0.07, false))
	# parts[0] must be the main body for damage()/death centre
	parts.erase(p_hull)
	parts.insert(0, p_hull)
	go("intro")


func _r(r: Rect2) -> Rect2:
	return Rect2(r.position * S, r.size * S)


func _build_hull() -> void:
	var b := GM.begin()
	var c := Vector3(0, 4.2, 0)
	CM.ball(b, 2.4, HULL, c, Vector3(1, 0.95, 1), Vector3.ZERO, 24)
	# deco brass bands and rivets
	CM.torus(b, 2.3, 2.55, BRASS, c, Vector3(0, 0, 0), Vector3(1, 0.5, 1))
	CM.torus(b, 2.3, 2.55, BRASS, c, Vector3(90, 0, 0), Vector3(1, 1, 0.5))
	for i in 10:
		var a := TAU * float(i) / 10.0
		CM.ball(b, 0.13, CREAM, c + Vector3(cos(a) * 2.42, 0.05, sin(a) * 2.42), Vector3.ONE, Vector3.ZERO, 8)
	# sunburst fins on the crown
	for i in 7:
		CM.box(b, Vector3(0.18, 1.2, 0.12), BRASS, c + Vector3(0, 2.35, -0.3), Vector3(0, 0, -60 + i * 20))
	CM.cyl(b, 0.35, 0.5, 0.5, BRASS_D, c + Vector3(0, 2.45, -0.3), Vector3.ZERO, 14)
	# the porthole bezel
	CM.torus(b, 1.15, 1.5, BRASS, c + Vector3(0, 0.2, 2.25), Vector3(90, 0, 0))
	for i in 8:
		var a2 := TAU * float(i) / 8.0
		CM.ball(b, 0.12, BRASS_D, c + Vector3(cos(a2) * 1.33, 0.2 + sin(a2) * 1.33, 2.42), Vector3.ONE, Vector3.ZERO, 8)
	CM.cyl(b, 1.18, 1.18, 0.06, Color("1d3a4a"), c + Vector3(0, 0.2, 2.36), Vector3(90, 0, 0), 24)   # the dim cabin behind the glass
	# cannon snout under the porthole
	CM.cyl(b, 0.32, 0.42, 0.9, BRASS_D, c + Vector3(0, -1.55, 2.0), Vector3(70, 0, 0), 14)
	CM.cyl(b, 0.38, 0.38, 0.2, SLOP, c + Vector3(0, -1.72, 2.45), Vector3(70, 0, 0), 14)
	# headlamps
	for sx in [-1.0, 1.0]:
		CM.cyl(b, 0.3, 0.35, 0.3, BRASS, c + Vector3(sx * 1.6, 1.0, 1.65), Vector3(60, sx * 30, 0), 12)
	# the Baron's crest: a big gold "B" plaque
	CM.box(b, Vector3(1.0, 0.7, 0.12), FEZ_RED, c + Vector3(1.75, -0.6, 1.55), Vector3(0, 45, 0))
	CM.commit(hullp, b)
	var lb := Node3D.new()
	hullp.add_child(lb)
	var lmb := GM.begin()
	for sx in [-1.0, 1.0]:
		CM.ball(lmb, 0.25, Color("fff3a0"), c + Vector3(sx * 1.66, 1.03, 1.78), Vector3(1, 1, 0.5))
	CM.commit(lb, lmb, "flat")
	var lab := Label3D.new()
	lab.text = "B"
	lab.font_size = 96
	lab.pixel_size = 0.008
	lab.modulate = BRASS
	lab.outline_size = 12
	lab.outline_modulate = INK
	lab.position = c + Vector3(1.8, -0.6, 1.63)
	lab.rotation.y = deg_to_rad(45)
	hullp.add_child(lab)
	# glass dome (transparent) over the Baron
	glass_mi = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 1.2
	gm.height = 2.4
	glass_mi.mesh = gm
	glass_mi.scale = Vector3(1, 1, 0.55)
	glass_mi.position = c + Vector3(0, 0.2, 2.15)
	glass_mi.material_override = Toon.flat(Color(0.75, 0.95, 1.0, 0.28))
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hullp.add_child(glass_mi)
	# glass cracks (phases 1 and 2)
	cracks1 = _cracks(c + Vector3(0, 0.2, 2.82), 4, 11)
	cracks2 = _cracks(c + Vector3(0, 0.2, 2.84), 7, 23)
	cracks1.visible = false
	cracks2.visible = false
	# slop tanks on the back
	for i in 2:
		var tn := Node3D.new()
		tn.position = c + Vector3(-0.9 + i * 1.8, 2.2, -0.9)
		hullp.add_child(tn)
		var tb := GM.begin()
		CM.cyl(tb, 0.55, 0.55, 1.7, Color("bfe9ff"), Vector3(0, 0.6, 0), Vector3.ZERO, 16)
		CM.cyl(tb, 0.5, 0.5, 1.2, SLOP, Vector3(0, 0.4, 0), Vector3.ZERO, 16)
		CM.cyl(tb, 0.6, 0.6, 0.18, BRASS, Vector3(0, 1.5, 0), Vector3.ZERO, 16)
		CM.cyl(tb, 0.6, 0.6, 0.18, BRASS, Vector3(0, -0.25, 0), Vector3.ZERO, 16)
		CM.ball(tb, 0.2, Color("ff4f6a"), Vector3(0, 1.72, 0))
		CM.commit(tn, tb)
		var gl := Node3D.new()
		tn.add_child(gl)
		var gb := GM.begin()
		CM.ball(gb, 0.18, Color("d6ff8a"), Vector3(0.25, 0.6, 0.45), Vector3(1, 1.6, 0.5))   # a bright "hit me" shine
		CM.commit(gl, gb, "flat")
		tank_nodes.append(tn)
	# rear screw
	screw = Node3D.new()
	screw.position = c + Vector3(0, -0.4, -2.55)
	hullp.add_child(screw)
	var sb := GM.begin()
	for i in 3:
		CM.ball(sb, 0.9, BRASS, Vector3.ZERO, Vector3(0.28, 1.0, 0.08), Vector3(0, 0, i * 120.0))
	CM.ball(sb, 0.28, BRASS_D, Vector3.ZERO)
	CM.commit(screw, sb)
	# two goofy top rotors (spin up for the hover sweep)
	for sx in [-1.0, 1.0]:
		var r := Node3D.new()
		r.position = c + Vector3(sx * 1.7, 1.7, -0.6)
		hullp.add_child(r)
		var rb := GM.begin()
		CM.cyl(rb, 0.08, 0.08, 0.8, BRASS_D, Vector3(0, 0.4, 0), Vector3.ZERO, 8)
		CM.ball(rb, 1.0, CREAM, Vector3(0, 0.85, 0), Vector3(1.0, 0.04, 0.16))
		CM.ball(rb, 1.0, CREAM, Vector3(0, 0.85, 0), Vector3(0.16, 0.04, 1.0))
		CM.ball(rb, 0.14, FEZ_RED, Vector3(0, 0.88, 0))
		CM.commit(r, rb)
		rotors.append(r)


const FEZ_RED := Color("e0393f")


func _cracks(at: Vector3, n: int, seed_v: int) -> Node3D:
	var nd := Node3D.new()
	nd.position = at
	hullp.add_child(nd)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var b := GM.begin()
	for i in n:
		var a := rng.randf() * TAU
		var l := rng.randf_range(0.5, 1.0)
		CM.box(b, Vector3(l, 0.06, 0.02), Color(1, 1, 1), Vector3(cos(a) * l * 0.5, sin(a) * l * 0.5, 0), Vector3(0, 0, rad_to_deg(a)))
		CM.box(b, Vector3(l * 0.5, 0.05, 0.02), Color(1, 1, 1), Vector3(cos(a) * l, sin(a) * l, 0) + Vector3(cos(a + 0.6), sin(a + 0.6), 0) * l * 0.2, Vector3(0, 0, rad_to_deg(a + 0.6)))
	CM.commit(nd, b, "flat")
	return nd


func _build_legs() -> void:
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		var lg := Node3D.new()
		lg.position = Vector3(sx * 1.4, 2.4, 0.2 * sx)
		rig.add_child(lg)
		var b := GM.begin()
		CM.cyl(b, 0.35, 0.3, 1.0, BRASS_D, Vector3(0, -0.3, 0), Vector3(0, 0, 0), 12)
		CM.ball(b, 0.38, BRASS, Vector3(0, -0.9, 0))                               # knee
		CM.cyl(b, 0.28, 0.4, 1.1, HULL.darkened(0.2), Vector3(0, -1.5, 0), Vector3.ZERO, 12)
		CM.ball(b, 0.75, BRASS, Vector3(0, -2.2, 0.25), Vector3(1.0, 0.45, 1.4))     # big boot
		for k in 3:
			CM.ball(b, 0.2, CREAM, Vector3(-0.35 + k * 0.35, -2.25, 1.15), Vector3(1, 0.8, 0.8))   # toes
		CM.commit(lg, b)
		if i == 0:
			leg_l = lg
		else:
			leg_r = lg


func _build_baron() -> void:
	# the Slop Baron in his porthole: pompous, pink, monocled, moustachioed
	baron = Node3D.new()
	baron.position = Vector3(0, 3.75, 2.4)
	baron.scale = Vector3(0.72, 0.72, 0.5)
	hullp.add_child(baron)
	var b := GM.begin()
	var skin := Color("f7b8a0")
	CM.ball(b, 0.6, Color("3d3550"), Vector3(0, -0.15, 0), Vector3(1.3, 0.6, 0.8))     # pinstripe shoulders
	CM.box(b, Vector3(0.22, 0.4, 0.05), CREAM, Vector3(0, -0.05, 0.45))
	CM.ball(b, 0.12, FEZ_RED, Vector3(0, 0.12, 0.5), Vector3(1.7, 0.7, 0.5))          # bow tie
	CM.ball(b, 0.48, skin, Vector3(0, 0.6, 0.1), Vector3(1.05, 1.0, 0.95))            # head
	CM.ball(b, 0.12, Color("ff8f8f"), Vector3(0, 0.55, 0.58))                          # nose
	CM.ball(b, 0.3, Color("f4f0e8"), Vector3(-0.22, 0.42, 0.5), Vector3(1.1, 0.35, 0.4), Vector3(0, 0, 18))   # grand moustache
	CM.ball(b, 0.3, Color("f4f0e8"), Vector3(0.22, 0.42, 0.5), Vector3(1.1, 0.35, 0.4), Vector3(0, 0, -18))
	CM.cyl(b, 0.36, 0.36, 0.6, INK.lightened(0.1), Vector3(0, 1.32, 0.05), Vector3(-8, 0, 0), 16)   # top hat
	CM.cyl(b, 0.55, 0.55, 0.06, INK.lightened(0.1), Vector3(0, 1.04, 0.07), Vector3(-8, 0, 0), 16)
	CM.cyl(b, 0.37, 0.37, 0.1, FEZ_RED, Vector3(0, 1.12, 0.07), Vector3(-8, 0, 0), 16)
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.12, Color(1, 1, 1), Vector3(sx * 0.17, 0.75, 0.48), Vector3(1, 1.1, 0.5))
		CM.ball(b, 0.06, INK, Vector3(sx * 0.17, 0.73, 0.55), Vector3(1, 1, 0.5))
		CM.ball(b, 0.1, INK, Vector3(sx * 0.18, 0.92, 0.46), Vector3(1.3, 0.3, 0.5), Vector3(0, 0, -20 * sx))   # haughty brows
	CM.torus(b, 0.12, 0.155, BRASS, Vector3(0.17, 0.75, 0.56), Vector3(90, 0, 0))     # monocle
	CM.cyl(b, 0.01, 0.01, 0.5, BRASS, Vector3(0.3, 0.5, 0.52), Vector3(0, 0, 20), 4)
	CM.commit(baron, b)
	# The Slop Itself (appears in phase 2, giggling next to him)
	slop_face = Node3D.new()
	slop_face.position = Vector3(0.6, 4.0, 2.45)
	slop_face.scale = Vector3(0.7, 0.7, 0.5)
	hullp.add_child(slop_face)
	var sb := GM.begin()
	CM.ball(sb, 0.5, SLOP, Vector3.ZERO, Vector3(1, 0.9, 0.7))
	for sx in [-1.0, 1.0]:
		CM.ball(sb, 0.13, Color(1, 1, 1), Vector3(sx * 0.16, 0.12, 0.32), Vector3(1, 1, 0.5))
		CM.ball(sb, 0.06, INK, Vector3(sx * 0.16 + 0.03, 0.1, 0.38), Vector3(1, 1, 0.5))
	CM.ball(sb, 0.16, Color("3a1430"), Vector3(0, -0.15, 0.33), Vector3(1.3, 0.7, 0.4))
	CM.commit(slop_face, sb)
	slop_face.visible = false


# ------------------------------------------------------------------ brain

func _think(dt: float) -> void:
	match state:
		"intro":
			# drop in from above with a huge thud
			vel.y -= 30.0 * dt
			global_position.y = maxf(ground, global_position.y + vel.y * dt)
			if global_position.y <= ground and vel.y < -1.0:
				vel.y = 0.0
				_land(1.0)
				_say("Who dares trespass on MY beach?!")
		"fight":
			_next()
		"walk":
			_walk(dt)
		"cannon":
			_cannon(dt)
		"stomp":
			_stomp(dt)
		"mortar":
			_mortar(dt)
		"goons":
			_goons(dt)
		"hover":
			_hover(dt)
		"rest":
			lift = lerpf(lift, 0.0, 4.0 * dt)
			if st > 1.0:
				go("fight")
		"stagger":
			lift = lerpf(lift, -0.9, 6.0 * dt)
			if st > 1.6:
				go("fight")
	_animate(dt)


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				# one attack at a time with a breather after each (QA4)
				plan = ["walk", "cannon", "rest", "walk", "stomp", "rest", "cannon", "rest"]
			1:
				plan = ["walk", "cannon", "mortar", "walk", "stomp", "goons", "cannon"]
			_:
				plan = ["hover", "cannon", "walk", "mortar", "stomp", "cannon"]
	var nx: String = plan.pop_front()
	if nx == "goons" and (goons_out >= 4 or _live_minions() >= 3):
		nx = "mortar"
	if nx == "walk":
		var lo := arena.position.x + 8.0
		var hi := arena.end.x - 4.5
		var tx := tpos().x
		goal_x = clampf(tx + randf_range(8.0, 12.0) if randf() < 0.6 else randf_range(lo, hi), lo, hi)
		if absf(goal_x - global_position.x) < 2.5:
			goal_x = clampf(global_position.x + (4.0 if global_position.x < (lo + hi) * 0.5 else -4.0), lo, hi)
	volley = 0
	go(nx)


func _live_minions() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("bs_enemy"):
		if e.get("kind") != null and e.get_parent() == get_parent():
			n += 1
	return n


func _walk(dt: float) -> void:
	var d := goal_x - global_position.x
	var sp := 2.6 if phase == 0 else 3.4
	var stp := 0.55 if phase == 0 else 0.42
	step_t += dt
	if step_t > stp:
		step_t = 0.0
		_shake(0.12)
		_sfx("land", -2.0)
	global_position.x += clampf(d, -sp * dt, sp * dt)
	if absf(d) < 0.1 or st > 5.0:
		go("fight")


func _muzzle() -> Vector3:
	# the cannon snout under the porthole (boss-local, after the 3/4 yaw)
	return global_position + Vector3(-2.3, 2.7 + lift, 0) * S


func _cannon(_dt: float) -> void:
	var n := 3 if phase == 0 else (4 if phase == 1 else 5)
	var reps := 2 if phase < 2 else 3
	var w := _wind(0.7)
	if st < w:
		if st < 0.02:
			warn(_muzzle() + Vector3(-0.6, 0.6, 1.0), w - 0.05, 0.8)
		lift = lerpf(lift, -0.25, 0.1)
		return
	var gap := 0.75 if not easy() else 0.95
	if phase == 0:
		gap += 0.2
	var k := int((st - w) / gap)
	if k >= volley and volley < reps:
		volley += 1
		fan(_muzzle(), (7.5 if phase == 0 else 8.5) if phase < 2 else 10.0, n, 40.0 + n * 6.0, "enemy", true)
		_shake(0.15)
	if volley >= reps and st > w + gap * reps:
		go("fight")


func _stomp(dt: float) -> void:
	# crouch (tell) -> hop -> THUD + two ground shockwaves the heroes jump over
	var w := _wind(0.8)
	if st < w:
		if st < 0.02:
			warn(global_position + Vector3(0, 8.6 * S, 1.0), w - 0.05, 1.2)
		lift = lerpf(lift, -0.8, 8.0 * dt)
		return
	if vel.y == 0.0 and global_position.y <= ground + 0.01 and st < w + 0.1:
		vel.y = RISE_V
		lift = 0.2
		_sfx("jump")
	vel.y -= 30.0 * dt
	global_position.y += vel.y * dt
	if global_position.y <= ground and st > w + 0.1:
		global_position.y = ground
		vel.y = 0.0
		_land(0.8)
		var y := ground + 0.55
		for sx in [-1.0, 1.0]:
			shot(Vector3(global_position.x + sx * 2.6 * S, y, 0), Vector3(sx * 7.0, 0, 0), "enemy_big", {"life": 3.2})
		go("fight")


func _land(k: float) -> void:
	_shake(0.6 * k)
	_sfx("boom_m")
	lift = -0.6 * k
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("puff"):
		for sx in [-1.0, 1.0]:
			fx.puff(global_position + Vector3(sx * 1.8, 0.1, 0.8), Color(0.9, 0.85, 0.7), 6)


func _mortar(_dt: float) -> void:
	var w := _wind(0.6)
	if st < w:
		if st < 0.02:
			warn(global_position + Vector3(0.3, 8.2 * S, 1.0), w - 0.05, 0.9)
		return
	var n := 3 if phase < 2 else 4
	var gap := 0.35
	var k := int((st - w) / gap)
	if k >= volley and volley < n:
		var tx := tpos().x + (float(volley) - float(n - 1) * 0.5) * 2.6
		warn(Vector3(tx, ground + 0.4, 1.0), 0.9, 0.7)   # QA4: mark where each lob lands
		lob_at(global_position + Vector3(0.3, 7.6 + lift, 0) * S, Vector3(tx, ground + 0.3, 0))
		volley += 1
		_sfx("enemy_shot")
	if volley >= n and st > w + gap * n + 0.4:
		go("fight")


func _goons(_dt: float) -> void:
	if st < 0.5:
		lift = lerpf(lift, 0.3, 0.2)
		return
	if volley == 0:
		volley = 1
		_say("Goons! Earn your fezzes!")
		for i in 2:
			var g := minion("goon_grunt", global_position + Vector3(-1.0 + i * 2.0, 8.0 * S, 0), {"facing": -1})
			if g and g.has_method("launch"):
				g.launch(Vector3(-4.0 - i * 3.0, 6.0, 0))
			goons_out += 1
	if st > 1.2:
		go("fight")


func _hover(dt: float) -> void:
	# rotors whirr: it lifts to the top of the arena, sweeps across dropping slop
	# blobs, then THUDs down on the far side
	var top := ground + minf(arena.size.y - 11.0, 4.5)
	if volley == 0:
		volley = 1
		goal_x = arena.position.x + 7.0 if global_position.x > arena.get_center().x else arena.end.x - 5.0
		_say("Up, up and AWAY! Ha ha!")
	if st < 1.2:
		global_position.y = lerpf(global_position.y, top, 2.5 * dt)
		return
	if absf(goal_x - global_position.x) > 0.2:
		global_position.x = move_toward(global_position.x, goal_x, 5.5 * dt)
		global_position.y = top + sin(t * 3.0) * 0.3
		if fmod(st, 0.55) < dt:
			shot(global_position + Vector3(0, 1.6, 0), Vector3(randf_range(-1, 1), -2.0, 0), "enemy_bomb")
		return
	vel.y -= 30.0 * dt
	global_position.y = maxf(ground, global_position.y + vel.y * dt)
	if global_position.y <= ground:
		vel.y = 0.0
		_land(1.0)
		go("fight")


func _say(s: String) -> void:
	var h = main.get("hud") if main else null
	if h != null and h.has_method("say"):
		h.say(s, "SLOP BARON")


func _on_phase(i: int) -> void:
	plan.clear()
	if i == 1:
		cracks1.visible = true
		_say("My beautiful bathysphere! You'll pay for that! I'll bill you!")
	elif i >= 2:
		cracks2.visible = true
		slop_face.visible = true
		glass_mi.material_override = Toon.flat(Color(0.7, 1.0, 0.6, 0.35))
		_say("Hee hee hee! (That wasn't me. Who's in here?!)")
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("goo"):
		fx.goo(global_position + Vector3(-2.3, 4.4, 1.0) * S, 16, SLOP)
	go("stagger")


func _on_part_broken(p: Node3D) -> void:
	var i := p_tanks.find(p)
	if i >= 0 and i < tank_nodes.size():
		var tn: Node3D = tank_nodes[i]
		var fx = main.get("fx") if main else null
		if fx != null and fx.has_method("goo"):
			fx.goo(tn.global_position + Vector3(0, 1, 0.5), 24, SLOP)
		tn.visible = false
		# a broken tank costs it dearly, and it staggers (a free punish window)
		hp = maxf(1.0, hp - max_hp * 0.06)
		_bar()
		_say("My Miracle Slop! Do you know what that COSTS?!")
		plan.clear()
		go("stagger")


func _death_start() -> void:
	_say("This isn't over! Probably! Possibly! Ta-ta!")
	# the Baron ejects in a little escape pod with a propeller hat
	var pod := Node3D.new()
	get_parent().add_child(pod)
	pod.global_position = global_position + Vector3(-1.0, 7.5 * S, 0.5)
	var b := GM.begin()
	CM.ball(b, 0.7, BRASS, Vector3.ZERO)
	CM.ball(b, 0.45, Color("bfe9ff"), Vector3(0, 0.1, 0.4), Vector3(1, 1, 0.5))
	CM.ball(b, 0.22, Color("f7b8a0"), Vector3(0, 0.1, 0.55), Vector3(1, 1, 0.5))
	CM.cyl(b, 0.2, 0.2, 0.3, INK, Vector3(0, 0.85, 0), Vector3.ZERO, 10)
	CM.ball(b, 0.7, FEZ_RED, Vector3(0, 1.05, 0), Vector3(1, 0.05, 0.15))
	CM.commit(pod, b)
	var tw := pod.create_tween()
	tw.tween_property(pod, "global_position", pod.global_position + Vector3(-6, 16, 0), 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(pod, "rotation:z", 6.0, 2.6)
	tw.tween_callback(pod.queue_free)
	baron.visible = false


# ------------------------------------------------------------------ looks

func _animate(dt: float) -> void:
	if state != "stagger" and state != "cannon" and state != "stomp":
		lift = lerpf(lift, 0.0, 5.0 * dt)
	var walking := state == "walk"
	var ph := t * (11.0 if phase == 0 else 14.0)
	hullp.position.y = lift + (absf(sin(ph)) * 0.18 if walking else sin(t * 2.0) * 0.06)
	hullp.rotation.z = sin(ph) * 0.04 if walking else 0.0
	leg_l.position.y = 2.4 + lift * 0.5 + (maxf(0.0, sin(ph)) * 0.45 if walking else 0.0)
	leg_r.position.y = 2.4 + lift * 0.5 + (maxf(0.0, -sin(ph)) * 0.45 if walking else 0.0)
	leg_l.scale.y = clampf(1.0 + lift * 0.35, 0.6, 1.2)
	leg_r.scale.y = leg_l.scale.y
	screw.rotation.z += dt * (6.0 if walking else 2.0)
	var spin := 25.0 if state == "hover" else (3.0 if phase >= 1 else 0.0)
	rotor_spin = lerpf(rotor_spin, spin, 2.0 * dt)
	for r in rotors:
		(r as Node3D).rotation.y += rotor_spin * dt
	if baron and baron.visible:
		baron.rotation.z = sin(t * (3.0 if phase == 0 else 9.0)) * (0.05 if phase == 0 else 0.15)
		baron.position.y = 3.75 + (sin(t * 12.0) * 0.05 if phase >= 2 else 0.0)
	if slop_face and slop_face.visible:
		slop_face.scale = Vector3(0.7, 0.7, 0.5) * (1.0 + sin(t * 10.0) * 0.08)
	for tn in tank_nodes:
		(tn as Node3D).rotation.z = sin(t * 4.0 + (tn as Node3D).position.x) * 0.05
