extends "res://scripts/bs_boss.gd"
## Mission 4 boss: THE STATION EYE. The orbital station's reactor brain got
## slopped: now it's one enormous blob-eye in a spinning reactor ring, and it
## would like everyone to stop looking at it, thank you.
## Weak point: the pupil (x1.8) - but only while the eye is OPEN. When the lid
## shuts it's armoured (x0.15). Two ring emitters (x2, breakable) power its
## laser sweep; breaking both stops the sweeps. Ring x0.4.
## Attacks: laser sweep fan; ring burst; stare (aimed triple); summons laser
## drones / floaters; phase 2 blinks less, shoots more.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const SLOP := Color("9be33c")
const INK := Color(0.10, 0.07, 0.13)
const S := 2.3

var rig: Node3D
var ring: Node3D
var eye: Node3D
var pupil: Node3D
var lid: Node3D
var emitters: Array = []
var p_pupil: Node3D
var p_ring: Node3D
var p_emit: Array = []
var home := Vector3.ZERO
var plan: Array = []
var volley := 0
var open_k := 1.0
var want_open := true
var sweep_a := 0.0
var look := Vector2.ZERO


func _init() -> void:
	harm_states = {}   # telegraphed attacks only; other contact = a harmless bump
	boss_name = "THE STATION EYE"
	name = "THE STATION EYE"     # hits report a real name, not "@Node3D@..."
	base_hp = 480.0
	phase_at = [0.66, 0.33]
	intro_time = 2.6


func _build() -> void:
	home = Vector3(arena.end.x - 7.5, arena.position.y + arena.size.y * 0.5, 0)
	global_position = home
	rig = node(self)
	rig.scale = Vector3.ONE * S
	ring = node(rig)
	var rb := GM.begin()
	CM.torus(rb, 1.55, 1.95, Color("c8c8d8"), Vector3.ZERO, Vector3(90, 0, 0))
	for i in 8:
		var a := TAU * float(i) / 8.0
		CM.box(rb, Vector3(0.35, 0.35, 0.5), Color("ff4fa0") if i % 2 == 0 else Color("4fa3ff"), Vector3(cos(a) * 1.75, sin(a) * 1.75, 0), Vector3(0, 0, rad_to_deg(a)))
	bake(ring, rb)
	for i in 2:
		var em := node(rig, Vector3(0, 1.95 if i == 0 else -1.95, 0.2))
		var eb := GM.begin()
		CM.ball(eb, 0.38, Color("ffe14a"), Vector3.ZERO)
		CM.torus(eb, 0.32, 0.45, Color("6a6a78"), Vector3.ZERO, Vector3(90, 0, 0))
		bake(em, eb, "body")
		emitters.append(em)
	eye = node(rig)
	var b := GM.begin()
	CM.ball(b, 1.3, SLOP, Vector3(0, 0, -0.2), Vector3(1.05, 1.0, 0.9))
	CM.ball(b, 1.12, Color(1, 1, 1), Vector3(0, 0, 0.1), Vector3.ONE, Vector3.ZERO, 24)
	for i in 6:   # slop drips off the bottom
		CM.ball(b, 0.2, SLOP.darkened(0.15), Vector3(-0.8 + i * 0.32, -1.25 - (i % 2) * 0.2, 0.2), Vector3(0.8, 1.4, 0.8))
	bake(eye, b)
	pupil = node(eye, Vector3(0, 0, 1.15))
	var pb := GM.begin()
	CM.ball(pb, 0.55, Color("ff4f6a"), Vector3.ZERO, Vector3(1, 1, 0.3))
	CM.ball(pb, 0.3, INK, Vector3(0, 0, 0.1), Vector3(1, 1, 0.3))
	CM.ball(pb, 0.1, Color(1, 1, 1), Vector3(0.15, 0.15, 0.2), Vector3(1, 1, 0.3))
	bake(pupil, pb, "noline")
	lid = node(eye, Vector3(0, 0, 0.12))
	var lb := GM.begin()
	CM.ball(lb, 1.2, SLOP.lightened(0.1), Vector3.ZERO, Vector3(1.02, 1.0, 1.0))
	CM.ball(lb, 0.5, INK, Vector3(0, -0.05, 1.18), Vector3(1.8, 0.08, 0.1))   # closed-lid line
	bake(lid, lb)
	p_ring = add_part("ring", Rect2(-3.6, -3.6, 7.2, 7.2), Vector3.ZERO, 0.4, -1.0, true)
	p_pupil = add_part("pupil", Rect2(-4.2, -1.6, 3.6, 3.2), Vector3.ZERO, 1.8, -1.0, false)
	for i in 2:
		p_emit.append(add_part("emit%d" % i, Rect2(-0.7, -0.7, 1.4, 1.4), Vector3(0, (1.95 if i == 0 else -1.95) * S, 0), 2.0, base_hp * 0.07, false))
	parts.erase(p_ring)
	parts.insert(0, p_ring)


func _think(dt: float) -> void:
	match state:
		"intro":
			want_open = st > 1.2
			if st > 1.2 and st < 1.22:
				say("WHO TURNED ON THE LIGHTS. STOP LOOKING AT ME.")
		"fight":
			_next()
		"drift":
			want_open = true
			var to := Vector3(home.x + sin(t * 0.7) * 3.0, clampf(tpos().y + 3.0, arena.position.y + 5.0, arena.end.y - 5.5), 0)
			global_position = global_position.lerp(to, 1.0 * dt)
			if st > 1.6:
				go("fight")
		"blink":
			want_open = false
			if st > (1.4 if phase < 2 else 0.8):
				go("fight")
		"sweep":
			_sweep(dt)
		"ring":
			_ring()
		"stare":
			_stare()
		"summon":
			_summon()
		"stagger":
			want_open = true
			if st > 1.8:
				go("fight")
	_animate(dt)


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				plan = ["drift", "stare", "blink", "sweep", "drift", "ring", "blink"]
			1:
				plan = ["drift", "stare", "summon", "sweep", "blink", "ring", "stare"]
			_:
				plan = ["sweep", "ring", "stare", "summon", "blink", "sweep", "stare"]
	volley = 0
	var nx: String = plan.pop_front()
	if nx == "sweep" and p_emit.all(func(p): return not p.alive):
		nx = "ring"
	if nx == "summon" and live_minions() >= 3:
		nx = "stare"
	go(nx)


func _eye_pos() -> Vector3:
	return global_position + Vector3(-1.2, 0, 0)


func _sweep(dt: float) -> void:
	# a fan of pink laser streaks that sweeps top -> bottom (gaps to slip through)
	if st < 0.9:
		if st < 0.02:
			warn(global_position + Vector3(-2, 4.5, 1.0), 0.8)
			sweep_a = deg_to_rad(150.0)
		return
	var stp := 0.12 if not easy() else 0.16
	if st > 0.9 + volley * stp and sweep_a < deg_to_rad(215.0):
		var d := Vector3(cos(sweep_a), sin(sweep_a), 0)
		for em in emitters:
			if (em as Node3D).visible:
				shot((em as Node3D).global_position, d * 15.0, "enemy_laser")
		sweep_a += deg_to_rad(7.0 if phase < 2 else 5.5)
		volley += 1
	if sweep_a >= deg_to_rad(215.0) and st > 1.2:
		go("fight")


## QA4: the ring burst used to wipe a whole easy squad in 7 s. Now:
## - a 0.6+ s warning: the ring flashes and swells before it fires;
## - every ring has a clear GAP aimed at the middle of the squad (wider on easy),
##   and it stays put between rings on easy (on arcade it creeps one slot);
## - slower orbs, and one ring per burst on easy before the last phase.
var ring_gap := 0.0
const RING_N := 12


func _ring() -> void:
	var wind := 0.75
	if st < wind:
		if st < 0.02:
			warn(global_position + Vector3(0, 5.0, 1.0), wind - 0.05, 1.3)
			ring_gap = _squad_angle()
		# flash + swell: a clear "here it comes"
		if fmod(st, 0.16) < 0.08:
			_flash = maxf(_flash, 0.06)
		ring.scale = Vector3.ONE * (1.0 + 0.18 * sin(st / wind * PI))
		return
	ring.scale = Vector3.ONE
	var reps := (1 if phase < 2 else 2) if easy() else (2 if phase < 2 else 3)
	var gap_w := 4 if easy() else 3            # orbs left out around the gap
	var spd := 5.0 if easy() else 5.8
	if volley < reps and st > wind + volley * 0.7:
		var g0 := int(round(ring_gap / (TAU / RING_N)))
		if not easy():
			g0 += volley                              # arcade: the gap creeps, keep moving
		for i in RING_N:
			var off := posmod(i - g0 + RING_N / 2, RING_N) - RING_N / 2   # slot distance from the gap
			if absi(off) * 2 < gap_w or (gap_w % 2 == 0 and off == gap_w / 2):
				continue
			var a := TAU * float(i) / float(RING_N)
			shot(global_position + Vector3(cos(a), sin(a), 0) * 3.5, Vector3(cos(a), sin(a), 0) * spd, "enemy")
		volley += 1
	if st > wind + reps * 0.7 + 0.4:
		go("fight")


## Direction (radians) from the eye to the middle of the living squad.
func _squad_angle() -> float:
	var sum := Vector3.ZERO
	var n := 0
	if main and main.has_method("living_players"):
		for p in main.living_players():
			if p is Node3D:
				sum += (p as Node3D).global_position + Vector3(0, 0.9, 0)
				n += 1
	var c := sum / float(n) if n > 0 else tpos()
	var d := c - global_position
	return atan2(d.y, d.x)


func _stare() -> void:
	if st < 0.5:
		return
	var n := 3 if phase == 0 else 5
	if volley < n and st > 0.5 + volley * 0.4:
		fan(_eye_pos(), 10.0, 3, 24.0, "enemy_big" if volley % 2 else "enemy")
		volley += 1
	if volley >= n and st > 0.5 + n * 0.4 + 0.3:
		go("fight")


func _summon() -> void:
	if volley == 0 and st > 0.5:
		volley = 1
		say("DRONES. ESCORT THESE GUESTS TO THE AIRLOCK.")
		minion("laser_drone", global_position + Vector3(-3, 4, 0), {"home_y": global_position.y + 4.0})
		minion("zerog_floater" if phase < 2 else "laser_drone", global_position + Vector3(-3, -4, 0), {"home_y": global_position.y - 3.0})
	if st > 1.4:
		go("fight")


func _on_phase(i: int) -> void:
	plan.clear()
	say("OW. MY EYE. MY ONLY EYE." if i == 1 else "I CAN SEE THE SLOP. THE SLOP CAN SEE YOU.")
	go("stagger")


func _on_part_broken(p: Node3D) -> void:
	var i := p_emit.find(p)
	if i >= 0:
		(emitters[i] as Node3D).visible = false
		hp = maxf(1.0, hp - max_hp * 0.06)
		_bar()
		say("EMITTER OFFLINE. THAT WAS MY FAVOURITE.")
		plan.clear()
		go("stagger")


func _death_start() -> void:
	say("SYSTEM... NAP... TIME...")
	want_open = false


func _animate(dt: float) -> void:
	open_k = move_toward(open_k, 1.0 if want_open else 0.0, 5.0 * dt)
	lid.scale = Vector3(1, maxf(0.02, 1.0 - open_k), 1)
	lid.visible = open_k < 0.97
	p_pupil.mul = 1.8 if open_k > 0.6 else 0.15
	ring.rotation.z += dt * (0.6 + phase * 0.5)
	if state != "ring":
		ring.scale = Vector3.ONE   # (a stagger can cut the ring wind-up short)
	var d := tpos() - global_position
	look = look.lerp(Vector2(clampf(d.x * 0.03, -0.35, 0.35), clampf(d.y * 0.03, -0.3, 0.3)), 4.0 * dt)
	pupil.position = Vector3(look.x, look.y, 1.15)
	eye.rotation.y = -0.35
	rig.position.y = sin(t * 1.3) * 0.3
