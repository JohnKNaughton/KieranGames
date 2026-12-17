extends "res://scripts/bs_boss.gd"
## Mission 5 boss: BIG MOONIE. A colossal, cheerful moon worm that has eaten
## a lot of Miracle Slop and wants to give the heroes a big squishy hello.
## It lives under the moon dust: dust puffs + "!" show where it will burst out.
## Weak point: its head (x1.5, it has a little slop crown). Body segments x0.4
## (touching them hurts). While it's underground nothing is hittable.
## Attacks: BURST (erupts under the hero, then arcs over and dives back in);
## REAR UP (stands tall at the side, spits lob rain, a free window on the head);
## SPIN SPIT (phase 1+: a spray of balls while standing); phase 2 bursts twice.

const CM = preload("res://scripts/char_models.gd")
const GM = preload("res://scripts/gfx_mesh.gd")

const SKIN := Color("ff9a5a")
const BAND := Color("ffc07a")
const SLOP := Color("9be33c")
const INK := Color(0.10, 0.07, 0.13)
const SEGS := 9
const SEG_R := 1.0

var segs: Array = []          # Node3D per body segment (0 = head)
var trail: Array = []         # head positions history (for the body to follow)
var head_pos := Vector3.ZERO
var head_vel := Vector3.ZERO
var ground := 0.0
var p_head: Node3D
var p_body: Array = []
var plan: Array = []
var volley := 0
var bursts := 0
var target_x := 0.0
var under := true


func _init() -> void:
	harm_states = {"head": ["burst", "arc"], "seg": ["burst", "arc"]}   # telegraphed attacks only; other contact = a harmless bump
	boss_name = "BIG MOONIE"
	name = "BIG MOONIE"     # hits report a real name, not "@Node3D@..."
	base_hp = 300.0
	phase_at = [0.66, 0.33]
	intro_time = 2.0


func _build() -> void:
	ground = arena.position.y
	global_position = Vector3(arena.get_center().x, ground, 0)
	for i in SEGS:
		var sn := node(self)
		var b := GM.begin()
		var r := SEG_R * (1.25 if i == 0 else (1.0 - float(i) * 0.04))
		CM.ball(b, r, SKIN if i % 2 == 0 else BAND, Vector3.ZERO, Vector3(1, 1, 0.95))
		if i == 0:
			for sx in [-1.0, 1.0]:
				CM.ball(b, 0.38, Color(1, 1, 1), Vector3(sx * 0.42, 0.35, 0.95), Vector3.ONE, Vector3.ZERO, 16)
				CM.ball(b, 0.18, INK, Vector3(sx * 0.46, 0.3, 1.28), Vector3(1, 1, 0.45))
				CM.ball(b, 0.15, Color("ff7a9a"), Vector3(sx * 0.75, -0.15, 0.95), Vector3(1, 0.6, 0.3))   # rosy cheeks
			CM.ball(b, 0.45, Color("3a1430"), Vector3(0, -0.35, 1.05), Vector3(1.2, 0.6, 0.3))           # big grin
			CM.ball(b, 0.25, Color("ff6f8c"), Vector3(0, -0.5, 1.12), Vector3(1.2, 0.5, 0.3))
			for k in 5:   # slop crown
				CM.cyl(b, 0.0, 0.16, 0.5, SLOP, Vector3(-0.5 + k * 0.25, 1.25, 0), Vector3(0, 0, -20 + k * 10), 8)
		else:
			CM.torus(b, r * 0.85, r * 1.02, SKIN.darkened(0.15), Vector3.ZERO, Vector3(90, 0, 0), Vector3(1, 1, 0.3))
		bake(sn, b)
		segs.append(sn)
	p_head = add_part("head", Rect2(-1.3, -1.3, 2.6, 2.6), Vector3.ZERO, 1.5, -1.0, true)
	for i in range(1, SEGS):
		p_body.append(add_part("seg%d" % i, Rect2(-0.9, -0.9, 1.8, 1.8), Vector3.ZERO, 0.4, -1.0, true))
	head_pos = Vector3(arena.get_center().x, ground - 6.0, 0)
	for i in SEGS * 6:
		trail.append(head_pos)
	_set_hittable(false)
	parts.erase(p_head)
	parts.insert(0, p_head)


func _set_hittable(on: bool) -> void:
	under = not on
	for p in parts:
		if is_instance_valid(p):
			p.enabled = on


func _think(dt: float) -> void:
	match state:
		"intro":
			if st < 0.02:
				_tell(arena.get_center().x)
				say("HELLOOOO! WANNA BE FRIENDS? (Squish.)")
			if st > 1.0:
				_erupt(arena.get_center().x, 17.0)
				go("arc")
		"fight":
			_next()
		"burst":
			if st < 0.02:
				target_x = clampf(tpos().x, arena.position.x + 3.0, arena.end.x - 3.0)
				_tell(target_x)
			if st > (1.0 if not easy() else 1.2):
				_erupt(target_x, 17.0 if phase < 2 else 19.0)
				go("arc")
		"arc":
			head_vel.y -= 18.0 * dt
			head_pos += head_vel * dt
			_set_hittable(head_pos.y > ground - 0.5 or _any_seg_up())
			if head_pos.y < ground - 4.0 and head_vel.y < 0.0:
				_set_hittable(false)
				_dust(head_pos.x)
				go("fight")
		"rear":
			_rear(dt)
		"lurk":
			head_pos = head_pos.lerp(Vector3(tpos().x, ground - 6.0, 0), 2.0 * dt)
			if st > 0.8:
				go("fight")
	_follow()


func _next() -> void:
	if plan.is_empty():
		match phase:
			0:
				plan = ["lurk", "burst", "lurk", "burst", "rear"]
			1:
				plan = ["burst", "lurk", "burst", "rear", "burst"]
			_:
				plan = ["burst", "burst", "rear", "burst", "burst", "rear"]
	volley = 0
	go(plan.pop_front())


func _tell(x: float) -> void:
	warn(Vector3(x, ground + 2.5, 1.0), 0.9, 1.2)
	_dust(x)
	_shake(0.3)


func _dust(x: float) -> void:
	var fx = main.get("fx") if main else null
	if fx != null and fx.has_method("puff"):
		fx.puff(Vector3(x, ground + 0.1, 0.8), Color(0.85, 0.85, 0.9), 8)


func _erupt(x: float, vy: float) -> void:
	head_pos = Vector3(x, ground - 1.5, 0)
	var dir := 1.0 if x < arena.get_center().x else -1.0
	head_vel = Vector3(dir * 5.5, vy, 0)
	for i in trail.size():
		trail[i] = Vector3(x, ground - 2.0 - i * 0.05, 0)
	_shake(0.5)
	_sfx("boom_m")
	_dust(x)
	for sx in [-1.0, 1.0]:
		shot(Vector3(x + sx * 1.0, ground + 0.6, 0), Vector3(sx * 4.0, 7.0, 0), "enemy_bomb")


func _any_seg_up() -> bool:
	for s in segs:
		if (s as Node3D).global_position.y > ground - 0.5:
			return true
	return false


func _rear(dt: float) -> void:
	# rises out of the ground at one side and stands tall, spitting
	var side_x := arena.end.x - 5.0 if tpos().x < arena.get_center().x else arena.position.x + 5.0
	if st < 0.02:
		_tell(side_x)
		head_pos = Vector3(side_x, ground - 3.0, 0)
		for i in trail.size():
			trail[i] = Vector3(side_x, ground - 3.0 - i * 0.06, 0)
	if st < 0.8:
		return
	_set_hittable(true)
	var stand := ground + minf(arena.size.y - 4.0, 9.0) + sin(t * 2.0) * 0.4
	head_pos = head_pos.lerp(Vector3(side_x + sin(t * 1.5) * 0.6, stand, 0), 4.0 * dt)
	var n := 5 if phase == 0 else 8
	if volley < n and st > 1.4 + volley * 0.35:
		if phase >= 1 and volley % 2 == 1:
			fan(head_pos, 8.0, 5, 70.0, "enemy")
		else:
			lob_at(head_pos + Vector3(0, 0.5, 0), Vector3(tpos().x + randf_range(-2.5, 2.5), ground + 0.3, 0))
		volley += 1
	if st > 1.4 + n * 0.35 + 1.0:
		head_pos.y -= 18.0 * dt * 2.0
		if head_pos.y < ground - 6.0 or st > 1.4 + n * 0.35 + 2.5:
			_set_hittable(false)
			go("fight")


func _follow() -> void:
	trail.push_front(head_pos)
	trail.pop_back()
	for i in SEGS:
		var p: Vector3 = trail[mini(trail.size() - 1, i * 5)]
		if state == "rear" or dying:
			# standing tall: a wiggly column straight down into the dust
			p = head_pos - Vector3(sin(t * 2.5 + float(i) * 0.6) * 0.35 * float(i) / float(SEGS), float(i) * 1.45, 0)
		var sn: Node3D = segs[i]
		sn.global_position = Vector3(p.x, p.y, 0.0)
		sn.visible = p.y > ground - SEG_R * 1.6
		if i == 0:
			var v := head_vel if state == "arc" else Vector3(0, 1, 0)
			sn.rotation.y = -0.4 if v.x < 0.0 else 0.4
			sn.rotation.z = sin(t * 6.0) * 0.08
		if i < parts.size():
			var pp: Node3D = parts[i]
			pp.global_position = sn.global_position
			if p.y < ground - 0.3:
				pp.enabled = false


func _on_phase(i: int) -> void:
	plan.clear()
	say("HEE HEE! THAT TICKLES!" if i == 1 else "OKAY NOW I'M A LITTLE BIT GRUMPY.")
	plan = ["rear"]


func _death_start() -> void:
	say("Byeee! Call me!")
	head_pos = Vector3(clampf(head_pos.x, arena.position.x + 4.0, arena.end.x - 4.0), ground + 3.0, 0)
	for i in trail.size():
		trail[i] = head_pos - Vector3(0, i * 0.12, 0)
	_follow()


func _center() -> Vector3:
	return head_pos + Vector3(0, 0, 0.5)
