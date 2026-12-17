extends "res://scripts/bs_boss.gd"
## Mission 2 boss: THE GRAND GULPER. A giant slop anglerfish of the Abyss
## Trench, all teeth and no manners, with a lantern lure that's far too pretty.
## Weak points: the lure bulb (x2, breakable: it goes dark, panics and staggers)
## and its big open mouth while it's spitting (x1.6). Body x0.6.
## Attacks: lure flash -> radial slop burst; telegraphed lunge across the arena;
## bubble volleys; spits jelly mines and torpedo eels (phase 1+); phase 2 faster.
## Swims (no ground needed): stays in the right half of `arena`.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const SKIN := Color("3a4fa8")
const BELLY := Color("9be33c")
const INK := Color(0.10, 0.07, 0.13)
const S := 2.6

var rig: Node3D
var jaw: Node3D
var tail: Node3D
var lure: Node3D
var lure_glow: Node3D
var p_lure: Node3D
var p_mouth: Node3D
var p_body: Node3D
var home := Vector3.ZERO
var plan: Array = []
var volley := 0
var lunge_dir := -1.0
var lure_broken := false
var mouth_open := 0.0


func _init() -> void:
	harm_states = {"body": ["lunge"]}   # telegraphed attacks only; other contact = a harmless bump
	boss_name = "THE GRAND GULPER"
	name = "THE GRAND GULPER"     # hits report a real name, not "@Node3D@..."
	base_hp = 460.0
	phase_at = [0.66, 0.33]
	intro_time = 2.4


func _build() -> void:
	home = Vector3(arena.end.x - 7.0, arena.position.y + maxf(5.0, arena.size.y * 0.45), 0)
	global_position = home + Vector3(14.0, 0, 0)   # swims in from the right
	rig = node(self)
	rig.rotation.y = -1.0
	rig.scale = Vector3.ONE * S
	var b := GM.begin()
	CM.ball(b, 1.0, SKIN, Vector3.ZERO, Vector3(1.25, 1.0, 1.05))
	CM.ball(b, 0.75, BELLY, Vector3(0, -0.3, 0.35), Vector3(1.2, 0.6, 0.8))
	for i in 3:
		CM.ball(b, 0.35, SKIN.darkened(0.25), Vector3(0, 0.95 - i * 0.05, -0.4 - i * 0.35), Vector3(0.15, 1.0, 0.6), Vector3(-20 - i * 10, 0, 0))   # spiky fin
	for sx in [-1.0, 1.0]:
		CM.ball(b, 0.35, SKIN.lightened(0.15), Vector3(sx * 1.05, -0.2, -0.1), Vector3(0.15, 0.7, 0.9), Vector3(0, 0, sx * 30))  # side fins
		CM.ball(b, 0.3, Color(1, 1, 1), Vector3(sx * 0.42, 0.45, 0.8), Vector3.ONE, Vector3.ZERO, 16)           # googly eyes
		CM.ball(b, 0.15, INK, Vector3(sx * 0.46, 0.42, 1.06), Vector3(1, 1, 0.45))
		CM.ball(b, 0.25, SKIN.darkened(0.3), Vector3(sx * 0.42, 0.74, 0.85), Vector3(1.2, 0.3, 0.5), Vector3(0, 0, -25 * sx))   # grumpy brows
	for i in 6:
		CM.cyl(b, 0.0, 0.08, 0.28, Color(1, 1, 1), Vector3(-0.5 + i * 0.2, -0.05, 1.05), Vector3(180, 0, 0), 6)   # upper teeth
	CM.ball(b, 0.7, Color("3a1430"), Vector3(0, -0.2, 0.9), Vector3(1.0, 0.35, 0.25))    # mouth
	CM.cyl(b, 0.05, 0.05, 1.3, SKIN.darkened(0.2), Vector3(0, 1.35, 0.55), Vector3(45, 0, 0), 8)   # lure stalk
	bake(rig, b)
	jaw = node(rig, Vector3(0, -0.35, 0.6))
	var jb := GM.begin()
	CM.ball(jb, 0.8, SKIN.lightened(0.05), Vector3(0, -0.15, 0.2), Vector3(1.05, 0.4, 0.75))
	for i in 5:
		CM.cyl(jb, 0.08, 0.0, 0.26, Color(1, 1, 1), Vector3(-0.4 + i * 0.2, 0.05, 0.6), Vector3.ZERO, 6)
	bake(jaw, jb)
	tail = node(rig, Vector3(0, 0, -1.15))
	var tb := GM.begin()
	CM.ball(tb, 0.7, SKIN.darkened(0.2), Vector3(0, 0, -0.4), Vector3(0.15, 1.0, 0.8))
	bake(tail, tb)
	lure = node(rig, Vector3(0, 1.95, 1.05))
	var lb := GM.begin()
	CM.ball(lb, 0.3, Color("fff27a"), Vector3.ZERO)
	lure_glow = node(lure)
	bake(lure_glow, lb, "flat")
	# hit parts (boss-local XY). The fish faces -X.
	p_body = add_part("body", Rect2(-2.6, -2.4, 5.6, 4.8), Vector3.ZERO, 0.6, -1.0, true)
	p_mouth = add_part("mouth", Rect2(-3.6, -1.6, 1.3, 1.6), Vector3.ZERO, 0.6, -1.0, false)
	p_lure = add_part("lure", Rect2(-0.5, -0.5, 1.0, 1.0), Vector3(-2.2, 5.0, 0), 2.0, base_hp * 0.12, false)


func _think(dt: float) -> void:
	var lp := lure.global_position
	p_lure.global_position = Vector3(lp.x, lp.y, 0)
	match state:
		"intro":
			global_position = global_position.lerp(home, 2.0 * dt)
			if st > 0.8 and st < 0.82:
				say("GLORP. (Translation: you look delicious.)")
		"fight":
			_next()
		"swim":
			var to := Vector3(clampf(tpos().x + 11.0, arena.position.x + 8.0, arena.end.x - 5.0), clampf(tpos().y + 1.5, arena.position.y + 4.5, arena.end.y - 4.0), 0)
			global_position = global_position.lerp(to, 1.2 * dt)
			if st > 1.8:
				go("fight")
		"burst":
			_burst()
		"lunge":
			_lunge(dt)
		"bubbles":
			_bubbles()
		"spit":
			_spit()
		"stagger":
			global_position.y = lerpf(global_position.y, arena.position.y + 3.0, 2.0 * dt)
			mouth_open = 1.0
			if st > 1.8:
				go("fight")
	_animate(dt)


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				plan = ["swim", "burst", "swim", "bubbles", "lunge"]
			1:
				plan = ["swim", "burst", "spit", "bubbles", "lunge", "swim", "bubbles"]
			_:
				plan = ["burst", "lunge", "spit", "bubbles", "lunge", "burst"]
	volley = 0
	go(plan.pop_front())


func _mouth_pos() -> Vector3:
	return global_position + Vector3(-3.0, -0.8, 0)


func _burst() -> void:
	# the lure flares (tell), then a ring of slop balls from the mouth
	if st < 0.8:
		mouth_open = st
		if st < 0.02:
			warn(lure.global_position + Vector3(0, 1.0, 1.0), 0.75)
		return
	var n := 10 if phase == 0 else 14
	var reps := 1 if phase == 0 else 2
	if volley < reps and st > 0.8 + volley * 0.7:
		var off := 0.5 * float(volley)
		for i in n:
			var a := TAU * (float(i) + off) / float(n)
			shot(_mouth_pos(), Vector3(cos(a), sin(a), 0) * 7.0, "enemy")
		volley += 1
		_shake(0.2)
	if st > 0.8 + reps * 0.7 + 0.4:
		go("fight")


func _lunge(dt: float) -> void:
	# rears back (tell), then charges across the arena at the hero's height
	if st < 0.9:
		if st < 0.02:
			lunge_dir = -1.0 if global_position.x > arena.get_center().x else 1.0
			warn(global_position + Vector3(lunge_dir * 4.0, 3.0, 1.0), 0.85, 1.2)
		global_position.x -= lunge_dir * 2.0 * dt
		global_position.y = lerpf(global_position.y, clampf(tpos().y + 0.5, arena.position.y + 2.8, arena.end.y - 4.0), 3.0 * dt)
		mouth_open = 1.0
		return
	var sp := 16.0 if phase < 2 else 20.0
	if easy():
		sp *= 0.85
	global_position.x += lunge_dir * sp * dt
	var lim_l := arena.position.x + 5.0
	var lim_r := arena.end.x - 5.0
	if (lunge_dir < 0.0 and global_position.x <= lim_l) or (lunge_dir > 0.0 and global_position.x >= lim_r):
		_shake(0.3)
		home.x = lim_l + 2.0 if lunge_dir < 0.0 else lim_r - 2.0
		go("swim")


func _bubbles() -> void:
	if st < 0.4:
		mouth_open = 0.6
		return
	var n := 5 if phase == 0 else 7
	if volley < n and st > 0.4 + volley * 0.3:
		aimed(_mouth_pos(), 8.0 if phase == 0 else 9.5, "enemy_big" if volley % 2 == 0 else "enemy", randf_range(-8, 8))
		volley += 1
	if volley >= n and st > 0.4 + n * 0.3 + 0.3:
		go("fight")


func _spit() -> void:
	if st < 0.6:
		mouth_open = 1.0
		return
	if volley == 0:
		volley = 1
		if live_minions() < 4:
			minion("jelly_mine", _mouth_pos() + Vector3(-1.5, 2.0, 0), {"home_y": _mouth_pos().y + 2.0})
			minion("torpedo_eel", Vector3(arena.end.x + 2.0, tpos().y, 0), {"facing": -1})
			if phase >= 2:
				minion("jelly_mine", _mouth_pos() + Vector3(-2.0, -2.0, 0), {"home_y": _mouth_pos().y - 2.0})
		say("Hork!")
	if st > 1.3:
		go("fight")


func _on_phase(i: int) -> void:
	plan.clear()
	say("GLORP GLORP! (It's getting cross.)" if i == 1 else "GLOOOORP! (Very cross now.)")
	go("stagger")


func _on_part_broken(p: Node3D) -> void:
	if p == p_lure:
		lure_broken = true
		lure.visible = false
		hp = maxf(1.0, hp - max_hp * 0.06)
		_bar()
		say("Glorp?! (Who turned out the lights?)")
		plan.clear()
		go("stagger")


func _death_start() -> void:
	say("Gloooorp... (Tell my mum I was scary.)")


func _animate(dt: float) -> void:
	if state != "burst" and state != "lunge" and state != "stagger" and state != "spit":
		mouth_open = lerpf(mouth_open, 0.0, 4.0 * dt)
	jaw.rotation.x = mouth_open * 0.45
	p_mouth.mul = 1.6 if mouth_open > 0.4 else 0.6
	tail.rotation.y = sin(t * (5.0 if state == "lunge" else 2.5)) * 0.5
	rig.position.y = sin(t * 1.6) * 0.25
	rig.rotation.z = sin(t * 1.1) * 0.06
	if state == "lunge" and st > 0.9:
		rig.rotation.y = -1.0 if lunge_dir < 0.0 else 1.0
	elif state == "swim" or state == "fight":
		rig.rotation.y = lerp_angle(rig.rotation.y, -1.0, 3.0 * dt)
	if lure_glow and not lure_broken:
		var g := 1.0 + sin(t * 5.0) * 0.15 + (0.8 if state == "burst" and st < 0.8 else 0.0)
		lure_glow.scale = Vector3.ONE * g
	# keep hit parts in step with the facing
	var f := 1.0 if rig.rotation.y > 0.0 else -1.0
	p_mouth.box = Rect2(-3.6, -1.6, 1.3, 1.6) if f < 0.0 else Rect2(2.3, -1.6, 1.3, 1.6)
