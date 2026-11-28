extends RefCounted
## Horse stunt checks for engine_test: the ridden horse's triple jump (spin +
## front flip), backflip, side flip, long jump, belly-flop ground pound and
## superhero dive. Runs on a big flat platform high above the test field.
## Called from engine_test._horse_tests:  await preload("res://scripts/horse_moves_test.gd").run(self, p, horse)

const ACTS := ["move_forward", "move_back", "move_left", "move_right", "sprint", "crouch", "jump", "attack"]


static func _reset(t: Node, h, at: Vector3) -> void:
	for a in ACTS:
		Input.action_release(a)
	h.global_position = at
	h.velocity = Vector3.ZERO
	h.speed = 0.0
	h.gallop_t = 0.0
	h.spurs = float(h.MAX_SPURS)
	h.heading = 0.0
	h.jump_chain = 0
	h.chain_window = 0.0
	h._set_stunt("")
	Game.rig.yaw = PI
	Game.rig.snap()
	for i in 90:
		await t.get_tree().physics_frame
		if i > 12 and h.is_on_floor() and h.stunt == "":
			break
	Game.clear_buffer()


## Follow one airborne stunt until the horse lands (and its landing resolves).
## Returns {peak, dist, back, turns, angle, seen, vmin, cheer, stagger}.
static func _track(t: Node, h, frames: int = 220) -> Dictionary:
	var base: Vector3 = h.global_position
	var f0 := Vector3(sin(h.heading), 0, cos(h.heading))
	var o := {"peak": 0.0, "turns": 0.0, "angle": 0.0, "seen": {}, "vmin": 0.0, "cheer": false, "stagger": false}
	var left := false
	for i in frames:
		await t.get_tree().physics_frame
		o.peak = maxf(o.peak, h.global_position.y - base.y)
		o.turns = maxf(o.turns, h.stunt_turns if h.stunt != "settle" else 0.0)
		o.angle = maxf(o.angle, h.stunt_rot.orthonormalized().get_rotation_quaternion().get_angle())
		o.vmin = minf(o.vmin, h.velocity.y)
		o.seen[h.stunt] = true
		if h.cheer_t > 0.0:
			o.cheer = true
		if h.stunt == "stagger":
			o.stagger = true
		if not h.is_on_floor():
			left = true
		if left and i > 5 and h.is_on_floor() and h.stunt in ["", "settle", "stagger"]:
			for k in 3:
				await t.get_tree().physics_frame
				if h.cheer_t > 0.0:
					o.cheer = true
			break
	var d: Vector3 = h.global_position - base
	o["dist"] = Vector2(d.x, d.z).length()
	o["back"] = -d.dot(f0)
	return o


static func _txt(o: Dictionary) -> String:
	return "peak %.2f dist %.2f back %.2f turns %.2f angle %.2f vmin %.1f cheer %s stagger %s seen %s" % [o.peak, o.dist, o.back, o.turns, o.angle, o.vmin, o.cheer, o.stagger, str(o.seen.keys())]


static func _tap(t: Node, a: String) -> void:
	Input.action_press(a)
	await t.phys(2)
	Input.action_release(a)


static func run(t: Node, p, h) -> void:
	var moves: Array = []
	var rec := func(m: String) -> void: moves.append(m)
	p.move_performed.connect(rec)
	var top: Vector3 = h.global_position + Vector3(0, 70, 0)
	var plat := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(200, 1, 200)
	cs.shape = bx
	plat.add_child(cs)
	t.main.add_child(plat)
	plat.global_position = top + Vector3(0, -0.5, 0)
	var start := top + Vector3(0, 0.3, -60)
	await t.phys(2)
	# --- triple jump: hop 2 spins, hop 3 front-flips
	await _reset(t, h, start)
	Input.action_press("move_forward")
	await t.phys(80)
	var hops: Array = []
	for hop in 3:
		Input.action_press("jump")
		await t.phys(2)
		Input.action_release("jump")
		hops.append(await _track(t, h))
	Input.action_release("move_forward")
	var ttxt := "hop2 %s | hop3 %s" % [_txt(hops[1]), _txt(hops[2])]
	print("      horse triple ", ttxt)
	t.check("horse stunt: hop 2 is a full spin", hops[1].seen.has("spin") and hops[1].turns > 0.99 and hops[1].angle > 2.8, ttxt)
	t.check("horse stunt: hop 3 is a full front flip, lands happy", hops[2].seen.has("flip") and hops[2].turns > 0.99 and hops[2].angle > 2.8 and hops[2].cheer and not hops[2].stagger, ttxt)
	t.check("horse stunt: triple jump still climbs (> 5 m on hop 3)", hops[2].peak > 5.0, ttxt)
	# --- backflip: crouch + jump standing still
	await _reset(t, h, start)
	Input.action_press("crouch")
	await t.phys(6)
	var squat: bool = h.crouch_k > 0.3
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	var o: Dictionary = await _track(t, h)
	var txt := _txt(o)
	print("      horse backflip ", txt)
	t.check("horse stunt: crouch squats the horse", squat, "crouch_k %.2f" % h.crouch_k)
	t.check("horse backflip: crouch + jump stopped flips backwards", o.seen.has("backflip") and o.turns > 0.99 and o.angle > 2.8, txt)
	t.check("horse backflip: highest horse jump (> 5.9 m)", o.peak > 5.9, txt)
	t.check("horse backflip: travels backwards (> 1.5 m)", o.back > 1.5, txt)
	t.check("horse backflip: lands happy (cheer, no stagger)", o.cheer and not o.stagger, txt)
	# --- long jump: gallop, crouch, jump
	await _reset(t, h, start)
	Input.action_press("move_forward")
	await t.phys(40)
	Input.action_press("sprint")
	await t.phys(30)
	Input.action_press("crouch")
	await t.phys(2)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	o = await _track(t, h)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	txt = _txt(o)
	print("      horse long jump ", txt)
	t.check("horse long jump: gallop + crouch + jump", o.seen.has("long"), txt)
	t.check("horse long jump: huge (> 13 m) and low (< 2.5 m)", o.dist > 13.0 and o.peak < 2.5, txt)
	# --- side flip: trot, yank the stick back, jump
	await _reset(t, h, start)
	Input.action_press("move_forward")
	await t.phys(70)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await t.phys(3)
	var skid: bool = h.skid_t > 0.0
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	o = await _track(t, h)
	Input.action_release("move_back")
	txt = _txt(o) + " skid %s" % skid
	print("      horse side flip ", txt)
	t.check("horse side flip: reverse + jump cartwheels", o.seen.has("sideflip") and o.turns > 0.99 and o.angle > 2.8, txt)
	t.check("horse side flip: high (> 5 m), lands happy", o.peak > 5.0 and o.cheer and not o.stagger, txt)
	# --- bad landing: a backflip cut short by a ledge staggers (no damage)
	await _reset(t, h, start)
	var hp0: float = float(Game.health)
	Input.action_press("crouch")
	await t.phys(4)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	await t.phys(8)
	h.velocity.y = -25.0     # shoved back down mid-flip: lands far too early
	o = await _track(t, h)
	txt = _txt(o)
	print("      horse botched flip ", txt)
	var hp1: float = float(Game.health)
	t.check("horse stunt: a botched flip lands in a funny stagger, no damage", o.stagger and hp1 == hp0 and p.riding == h, txt)
	await t.phys(60)
	# --- ground pound: jump, crouch at the top; belly-flop hits a crab and breaks a cracked rock
	await _reset(t, h, start)
	var crab = preload("res://scripts/enemies.gd").crab(t.main, h.global_position + Vector3(2.4, 0.5, 0))
	crab.cd = 9999.0
	var chp = crab.get("hp")
	await t.phys(10)
	await _tap(t, "jump")
	await t.phys(18)
	await _tap(t, "crouch")
	o = await _track(t, h)
	for i in 6:
		await t.get_tree().physics_frame
		o.seen[h.stunt] = true
	var hurt: bool = not is_instance_valid(crab) or (chp != null and crab.get("hp") != chp)
	txt = _txt(o) + " crab hit %s" % hurt
	print("      horse ground pound ", txt)
	t.check("horse ground pound: hang-flip then belly-flop slam", o.seen.has("pound") and o.seen.has("splat") and o.turns > 0.99, txt)
	t.check("horse ground pound: fast drop (> 28 m/s)", o.vmin < -28.0, txt)
	t.check("horse ground pound: shockwave hits a nearby enemy", hurt, txt)
	if is_instance_valid(crab):
		crab.queue_free()
	for i in 60:
		await t.get_tree().physics_frame
		if h.stunt == "":
			break
	var rock = preload("res://scripts/props.gd").cracked_rock(t.main, start + Vector3(0, -0.3, 12), "etest_hpound_rock", Vector3(3.0, 2.0, 3.0))
	if rock != null:
		await t.phys(2)
		h.global_position = rock.global_position + Vector3(0, 5.0, 0)
		h.velocity = Vector3.ZERO
		await t.phys(14)
		await _tap(t, "crouch")
		for i in 120:
			await t.get_tree().physics_frame
			if not is_instance_valid(rock) or rock.broken:
				break
		t.check("horse ground pound: breaks a cracked rock underfoot", not is_instance_valid(rock) or rock.broken, "stunt %s y %.2f" % [h.stunt, h.global_position.y - top.y])
		Game.flags.erase("etest_hpound_rock")
		await t.phys(20)
	# --- dive: trot, jump, attack at the top -> superhero stretch, belly slide
	await _reset(t, h, start)
	Input.action_press("move_forward")
	await t.phys(70)
	var d0: Vector3 = h.global_position
	await _tap(t, "jump")
	await t.phys(12)
	var swung: bool = p.state == "attack"
	await _tap(t, "attack")
	Input.action_release("move_forward")
	var dseen := {}
	var cheer := false
	for i in 200:
		await t.get_tree().physics_frame
		dseen[h.stunt] = true
		cheer = cheer or h.cheer_t > 0.0
		if dseen.has("slide") and h.stunt == "":
			break
	var dd: Vector3 = h.global_position - d0
	txt = "seen %s dist %.2f swung %s rider %s cheer %s" % [str(dseen.keys()), Vector2(dd.x, dd.z).length(), swung or p.state == "attack", p.state, cheer]
	print("      horse dive ", txt)
	t.check("horse dive: attack mid-jump dives, then belly-slides", dseen.has("dive") and dseen.has("slide") and cheer, txt)
	t.check("horse dive: covers ground (> 14 m)", Vector2(dd.x, dd.z).length() > 14.0, txt)
	t.check("horse dive: no sword swing instead", not swung and p.state != "attack", txt)
	# --- Wren stays glued in the saddle through all of it
	t.check("horse stunts: Wren still riding, seated", p.riding == h and p.global_position.distance_to(h.seat_point()) < 0.3, str(p.global_position - h.seat_point()))
	p.move_performed.disconnect(rec)
	var missing: Array = []
	for m in ["jump2", "jump3", "backflip", "sideflip", "long_jump", "ground_pound", "dive"]:
		if not m in moves:
			missing.append(m)
	t.check("horse stunts: move_performed emitted for each (monkeys copy)", missing.is_empty(), "missing %s" % str(missing))
	# --- tidy up: back down to the field
	for a in ACTS:
		Input.action_release(a)
	h._set_stunt("")
	h.global_position = top + Vector3(0, -69.7, 0)
	h.velocity = Vector3.ZERO
	h.speed = 0.0
	plat.queue_free()
	await t.phys(30)
