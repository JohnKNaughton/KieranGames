extends RefCounted
## Acrobatics checks for engine_test: backflip, side somersault, long jump,
## wall kick, ground pound and dive. Runs on a flat test platform high above
## the island, so terrain never gets in the way.
## Called from engine_test.gd:  await preload("res://scripts/moves_test.gd").run(self, p)


static func _fwd() -> Vector3:
	var f: Vector3 = -Game.rig.global_basis.z
	f.y = 0
	return f.normalized()


static func _box(t: Node, pos: Vector3, size: Vector3, face: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	b.add_child(cs)
	t.main.add_child(b)
	b.global_position = pos
	b.look_at(pos + face, Vector3.UP)
	return b


static func _reset(t: Node, p, at: Vector3) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint", "crouch", "jump", "attack", "roll"]:
		Input.action_release(a)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.state = "normal"
	p.air_move = ""
	p.jump_chain = 0
	Game.stamina = 100.0
	Game.exhausted = false
	for i in 120:
		await t.get_tree().physics_frame
		if i > 10 and p.is_on_floor() and Game.can_act():
			break
	Game.clear_buffer()


## Follow one jump until she lands: returns [peak height, horizontal distance, moves seen].
static func _track(t: Node, p, frames: int = 200) -> Array:
	var base: Vector3 = p.global_position
	var peak := 0.0
	var seen := {}
	var vmin := 0.0
	for i in frames:
		await t.get_tree().physics_frame
		peak = maxf(peak, p.global_position.y - base.y)
		vmin = minf(vmin, p.velocity.y)
		seen[p.air_move] = true
		seen[p.state] = true
		if i > 5 and p.is_on_floor() and p.state != "slide":
			break
	var d: Vector3 = p.global_position - base
	return [peak, Vector2(d.x, d.z).length(), seen, vmin, d]


static func run(t: Node, p) -> void:
	var home: Vector3 = p.global_position
	var moves: Array = []
	var rec := func(m: String) -> void: moves.append(m)
	p.move_performed.connect(rec)
	var top := home + Vector3(0, 60, 0)
	var fwd := _fwd()
	var plat := _box(t, top + Vector3(0, -0.5, 0) + fwd * 10.0, Vector3(70, 1, 70), fwd)
	await t.phys(2)
	# --- backflip: crouch + jump standing still
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	var face0: Vector3 = p._facing()
	Input.action_press("crouch")
	await t.phys(4)
	t.check("crouch: squats while held", p.crouching, p.state)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	var r: Array = await _track(t, p)
	var back: float = -(r[4] as Vector3).dot(face0)
	var txt := "peak %.2f back %.2f seen %s" % [r[0], back, str(r[2].keys())]
	print("      backflip ", txt)
	t.check("backflip: crouch + jump flips", r[2].has("backflip"), txt)
	t.check("backflip: higher than a triple jump's 2nd hop (> 3.8 m)", r[0] > 3.8, txt)
	t.check("backflip: travels backwards", back > 1.0, txt)
	# --- long jump: run, crouch, jump
	await _reset(t, p, top + Vector3(0, 0.3, 0) - fwd * 20.0)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await t.phys(40)
	Input.action_press("crouch")
	await t.phys(2)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	Input.action_release("crouch")
	r = await _track(t, p)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	txt = "peak %.2f dist %.2f seen %s" % [r[0], r[1], str(r[2].keys())]
	print("      long jump ", txt)
	t.check("long jump: run + crouch + jump", r[2].has("long"), txt)
	t.check("long jump: far (> 8 m) and low (< 2 m)", r[1] > 8.0 and r[0] < 2.0, txt)
	# --- side somersault: run, yank the stick back, jump
	await _reset(t, p, top + Vector3(0, 0.3, 0) - fwd * 20.0)
	Input.action_press("move_forward")
	await t.phys(35)
	Input.action_release("move_forward")
	Input.action_press("move_back")
	await t.phys(3)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	r = await _track(t, p)
	Input.action_release("move_back")
	txt = "peak %.2f seen %s" % [r[0], str(r[2].keys())]
	print("      side somersault ", txt)
	t.check("side somersault: reverse + jump", r[2].has("sideflip"), txt)
	t.check("side somersault: high (> 3.5 m)", r[0] > 3.5, txt)
	# --- wall kick: jump at a wall, jump again on contact
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	var wall := _box(t, top + fwd * 5.5 + Vector3(0, 5, 0), Vector3(10, 10, 1), fwd)
	await t.phys(2)
	Input.action_press("move_forward")
	await t.phys(12)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	var touched := false
	var kicked := false
	var kick_y := 0.0
	var kick_peak := 0.0
	var kick_pos := Vector3.ZERO
	for i in 120:
		await t.get_tree().physics_frame
		if not touched and p.wall_kick_t > 0.0:
			touched = true
			kick_y = p.global_position.y
			kick_pos = p.global_position
			Input.action_release("move_forward")
			Input.action_press("jump")
		elif touched and not kicked and p.air_move == "wallkick":
			kicked = true
			Input.action_release("jump")
		if kicked:
			kick_peak = maxf(kick_peak, p.global_position.y - kick_y)
			if p.is_on_floor():
				break
	Input.action_release("jump")
	Input.action_release("move_forward")
	var away: float = (p.global_position - kick_pos).dot(-fwd)
	txt = "touched %s kicked %s rise %.2f away %.2f state %s" % [touched, kicked, kick_peak, away, p.state]
	print("      wall kick ", txt)
	t.check("wall kick: jump off a wall mid-air", touched and kicked, txt)
	t.check("wall kick: rises (> 2 m) and springs away (> 2 m)", kick_peak > 2.0 and away > 2.0, txt)
	t.check("wall kick: does not cling to the wall", p.state != "climb", txt)
	wall.queue_free()
	# --- ground pound: jump, crouch at the top; stuns a crab below
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	var crab = preload("res://scripts/enemies.gd").crab(t.main, p.global_position + fwd * 1.8 + Vector3(0, 0.5, 0))
	crab.cd = 9999.0
	var hp0 = crab.get("hp")
	await t.phys(10)
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	await t.phys(18)
	Input.action_press("crouch")
	await t.phys(2)
	Input.action_release("crouch")
	r = await _track(t, p)
	for i in 4:
		await t.get_tree().physics_frame
		r[2][p.state] = true
	var hurt: bool = not is_instance_valid(crab) or (hp0 != null and crab.get("hp") != hp0)
	txt = "seen %s fall %.1f crab hit %s" % [str(r[2].keys()), r[3], hurt]
	print("      ground pound ", txt)
	t.check("ground pound: crouch in the air slams down", r[2].has("pound") and r[2].has("pound_land"), txt)
	t.check("ground pound: fast drop (> 25 m/s)", r[3] < -25.0, txt)
	t.check("ground pound: shockwave hits a nearby enemy", hurt, txt)
	if is_instance_valid(crab):
		crab.queue_free()
	await t.phys(25)
	# --- ground pound on top of a cracked rock breaks it
	var rock = preload("res://scripts/props.gd").cracked_rock(t.main, top + fwd * 6.0, "etest_pound_rock", Vector3(3.0, 2.0, 3.0))
	if rock != null:
		await t.phys(2)
		p.global_position = rock.global_position + Vector3(0, 4.5, 0)
		p.velocity = Vector3.ZERO
		await t.phys(14)
		Input.action_press("crouch")
		await t.phys(2)
		Input.action_release("crouch")
		for i in 90:
			await t.get_tree().physics_frame
			if not is_instance_valid(rock) or rock.broken:
				break
		t.check("ground pound: breaks a cracked rock underfoot", not is_instance_valid(rock) or rock.broken, "state %s y %.2f" % [p.state, p.global_position.y - top.y])
		Game.flags.erase("etest_pound_rock")
		await t.phys(20)
	# --- dive: run, jump, attack at the top -> belly slide
	await _reset(t, p, top + Vector3(0, 0.3, 0) - fwd * 20.0)
	Input.action_press("move_forward")
	await t.phys(30)
	var d0: Vector3 = p.global_position
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	await t.phys(14)
	Input.action_press("attack")
	await t.phys(2)
	Input.action_release("attack")
	Input.action_release("move_forward")
	var dseen := {}
	for i in 200:
		await t.get_tree().physics_frame
		dseen[p.state] = true
		if dseen.has("slide") and p.state == "normal":
			break
	var dd: Vector3 = p.global_position - d0
	txt = "seen %s dist %.2f" % [str(dseen.keys()), Vector2(dd.x, dd.z).length()]
	print("      dive ", txt)
	t.check("dive: attack mid-jump dives, then belly-slides", dseen.has("dive") and dseen.has("slide"), txt)
	t.check("dive: covers ground (> 7 m)", Vector2(dd.x, dd.z).length() > 7.0, txt)
	t.check("dive: back on her feet", p.state == "normal", txt)
	await _combat(t, p, top)
	await _spout(t, p, top, fwd)
	p.move_performed.disconnect(rec)
	var missing: Array = []
	for m in ["jump1", "backflip", "sideflip", "long_jump", "wall_kick", "ground_pound", "dive", "hover", "rocket"]:
		if not m in moves:
			missing.append(m)
	t.check("move_performed: emitted for every special move", missing.is_empty(), "missing %s" % str(missing))
	# --- tidy up
	plat.queue_free()
	await _reset(t, p, home + Vector3(0, 0.3, 0))
	p.last_safe = home


## Spout, the water pack: equip, hover, rocket, turbo, spray, refill.
static func _spout(t: Node, p, top: Vector3, fwd: Vector3) -> void:
	var had: bool = Game.has("spout")
	var slot0: String = Game.slot_item
	if not had:
		Game.items.append("spout")
	Game.slot_item = "spout"
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	await t.phys(3)
	var pk = p.pack
	t.check("spout: attached when owned", pk != null and is_instance_valid(pk))
	if pk == null:
		return
	t.check("spout: worn when in the item slot", pk.worn and pk.model.visible)
	pk.water = 100.0
	# hover: jump, then hold the nozzle: she should hang in the air
	pk.nozzle = "hover"
	Input.action_press("jump")
	await t.phys(2)
	Input.action_release("jump")
	await t.phys(20)
	Input.action_press("item")
	var y0: float = p.global_position.y
	var low := y0
	for i in 60:
		await t.get_tree().physics_frame
		low = minf(low, p.global_position.y)
	Input.action_release("item")
	var txt := "y0 %.2f low %.2f water %.1f" % [y0, low, pk.water]
	t.check("spout hover: holds her up for a second", low > y0 - 0.6 and not p.is_on_floor(), txt)
	t.check("spout hover: uses water", pk.water < 95.0, txt)
	# rocket: hold to charge on the ground, then blast up
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	pk.water = 100.0
	pk.nozzle = "rocket"
	var base: float = p.global_position.y
	Input.action_press("item")
	var peak := 0.0
	# hold until the charge (game time, ~0.85 s) fires: on a loaded machine
	# that can take many more frames than 70, so wait for the blast itself
	var fired := false
	var after := 0
	for i in 900:
		await t.get_tree().physics_frame
		peak = maxf(peak, p.global_position.y - base)
		if not fired and (p.velocity.y > 8.0 or pk.water < 99.0):
			fired = true
			Input.action_release("item")
		if fired:
			after += 1
			if after > 10 and p.is_on_floor():
				break
	Input.action_release("item")
	txt = "peak %.2f water %.1f" % [peak, pk.water]
	t.check("spout rocket: charge then blast up (> 8 m)", peak > 8.0, txt)
	# turbo: fast dash
	await _reset(t, p, top + Vector3(0, 0.3, 0) - fwd * 20.0)
	pk.water = 100.0
	pk.nozzle = "turbo"
	var s0: Vector3 = p.global_position
	Input.action_press("move_forward")
	Input.action_press("item")
	await t.phys(60)
	Input.action_release("item")
	Input.action_release("move_forward")
	var dd: Vector3 = p.global_position - s0
	txt = "dist %.2f in 1 s" % Vector2(dd.x, dd.z).length()
	t.check("spout turbo: dashes faster than a sprint (> 14 m/s)", Vector2(dd.x, dd.z).length() > 14.0, txt)
	# spray: shoves a crab back
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	pk.water = 100.0
	pk.nozzle = "spray"
	var f: Vector3 = p._facing()
	var crab = preload("res://scripts/enemies.gd").crab(t.main, p.global_position + f * 3.0 + Vector3(0, 0.5, 0))
	crab.cd = 9999.0
	await t.phys(10)
	var c0: Vector3 = crab.global_position
	Input.action_press("item")
	await t.phys(30)
	Input.action_release("item")
	var pushed: float = 0.0
	if is_instance_valid(crab):
		pushed = (crab.global_position - c0).dot(f)
		crab.queue_free()
	t.check("spout spray: knocks an enemy back", pushed > 0.8, "pushed %.2f water %.1f" % [pushed, pk.water])
	# spray (fired with the pad's R1 / "spout" action): douses a fire, crusts lava
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	pk.water = 100.0
	f = p._facing()
	var fire := Node3D.new()
	fire.add_to_group("douse_fire")
	t.main.add_child(fire)
	fire.global_position = p.global_position + f * 3.0 + Vector3(0, 0.5, 0)
	var lava := StaticBody3D.new()
	lava.add_to_group("frostable_lava")
	lava.collision_layer = 32
	var lcs := CollisionShape3D.new()
	var lbx := BoxShape3D.new()
	lbx.size = Vector3(6, 0.2, 3)
	lcs.shape = lbx
	lava.add_child(lcs)
	t.main.add_child(lava)
	lava.global_position = p.global_position + f * 5.5 + Vector3(0, -0.1, 0)
	await t.phys(3)
	Input.action_press("spout")
	var crusted := false
	for i in 30:
		await t.get_tree().physics_frame
		if not t.get_tree().get_nodes_in_group("spout_crust").is_empty():
			crusted = true
	Input.action_release("spout")
	t.check("spout spray (R1 / spout action): puts out a fire", not fire.visible, "visible %s" % fire.visible)
	t.check("spout spray: cools lava into a brief crust", crusted)
	fire.queue_free()
	lava.queue_free()
	await t.phys(2)
	t.check("spout: water level kept in the save flags", Game.flags.has("spout_water"))
	# refill in the sea
	pk.water = 10.0
	p.swimming = true
	pk.drive(p, 1.0, true)
	p.swimming = false
	t.check("spout: refills in the sea", pk.water > 50.0, "water %.1f" % pk.water)
	pk.water = 100.0
	if not had:
		Game.items.erase("spout")
	Game.slot_item = slot0
	await t.phys(2)
	# Pell lends Spout when you talk to him in the Pump Shed
	var pell = null
	for n in t.get_tree().get_nodes_in_group("interactable"):
		if str(n.get("npc_name")) == "Pell":
			pell = n
	t.check("pell: the tinkerer is in his shed on Gullhaven", pell != null)
	if pell != null and not had:
		pell.interact()
		var hud = Game.hud
		for i in 900:
			await t.get_tree().process_frame
			if hud.dialog_active:
				if i % 3 == 0:
					if hud.choosing:
						hud.chosen.emit(0)
					else:
						hud.advanced.emit()
			elif Game.has("spout") and Game.lock_count == 0 and i > 30:
				break
		await t.phys(5)
		t.check("pell: talking to him gives Spout, slotted", Game.has("spout") and Game.slot_item == "spout" and Game.flag("spout_got"), "has %s slot %s" % [Game.has("spout"), Game.slot_item])
		Game.items.erase("spout")
		Game.flags.erase("spout_got")
		Game.slot_item = slot0
		await t.phys(2)


## Combat agent: spin attack, pound stun, and the new Gloam enemies.
static func _combat(t: Node, p, top: Vector3) -> void:
	var had_sword: bool = Game.has("sword")
	if not had_sword:
		Game.items.append("sword")
	var EG = load("res://scripts/enemy_gloam.gd")
	var En = load("res://scripts/enemies.gd")
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	p.invuln = 999.0
	var f: Vector3 = p._facing()
	var crab = En.crab(t.main, p.global_position - f * 2.0 + Vector3(0, 0.5, 0))
	crab.cd = 9999.0
	await t.phys(4)
	# spin: hold attack ~1 s, release -> 360 sweep hits the crab BEHIND her
	Input.action_press("attack")
	await t.phys(70)
	var ready_ok: bool = p.charge_ready
	Input.action_release("attack")
	var seen := {}
	for i in 40:
		await t.get_tree().physics_frame
		seen[p.state] = true
	t.check("spin attack: holding attack charges it", ready_ok, "charge %.2f" % p.charge_t)
	t.check("spin attack: release spins", seen.has("spin"), str(seen.keys()))
	t.check("spin attack: hits an enemy behind her", not is_instance_valid(crab) or crab.hp < 3, "hp %s" % (str(crab.hp) if is_instance_valid(crab) else "gone"))
	if is_instance_valid(crab):
		crab.queue_free()
	# ground pound next to a crab stuns it
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	p.invuln = 999.0
	var c2 = En.crab(t.main, p.global_position + p._facing() * 1.5 + Vector3(0, 0.5, 0))
	c2.hp = 99
	c2.cd = 9999.0
	await t.phys(4)
	p.global_position += Vector3(0, 3.0, 0)
	p.velocity = Vector3.ZERO
	await t.phys(2)
	p._start_pound()
	for i in 90:
		await t.get_tree().physics_frame
		if p.state == "pound_land":
			break
	await t.phys(2)
	t.check("ground pound: stuns a nearby crab", is_instance_valid(c2) and c2.stun > 0.0, "stun %s" % (str(c2.stun) if is_instance_valid(c2) else "gone"))
	if is_instance_valid(c2):
		c2.queue_free()
	# Bulwark: shield blocks the front, a pound knocks it loose
	await _reset(t, p, top + Vector3(0, 0.3, 0))
	var bw = EG.bulwark(t.main, p.global_position + p._facing() * 2.2 + Vector3(0, 0.3, 0))
	await t.phys(3)
	var to_p: Vector3 = p.global_position - bw.global_position
	bw.model.rotation.y = atan2(to_p.x, to_p.z)
	bw.on_hit(1, p.global_position, "sword")
	t.check("bulwark: shield blocks a sword from the front", bw.hp == 4, "hp %d" % bw.hp)
	bw.on_hit(1, p.global_position, "pound")
	bw.on_hit(1, p.global_position, "sword")
	t.check("bulwark: pound knocks the shield loose, then it takes hits", bw.hp == 3 and not bw.shield.visible, "hp %d" % bw.hp)
	bw.queue_free()
	# Blobbit: splits in two on a sword hit, dies with its last bit
	var dead := [0]
	var bl = EG.blobbit(t.main, p.global_position + p._facing() * 4.0 + Vector3(0, 0.3, 0), func() -> void: dead[0] += 1)
	await t.phys(3)
	var bl_script: Script = bl.get_script()
	var bl_home: Vector3 = bl.home
	bl.on_hit(2, p.global_position, "sword")
	await t.phys(3)
	var bits: Array = []
	for e in t.get_tree().get_nodes_in_group("enemy"):
		if is_instance_valid(e) and e.get_script() == bl_script and not e.dead and e.home.distance_to(bl_home) < 0.1:
			bits.append(e)
	t.check("blobbit: splits into two little blobs", bits.size() == 2, "bits %d" % bits.size())
	for b in bits:
		b.on_hit(1, p.global_position, "sword")
	await t.phys(2)
	t.check("blobbit: on_dead fires once, when the last bit pops", dead[0] == 1, "dead %d" % dead[0])
	# Twanglet: 2 hp
	var tw = EG.twanglet(t.main, p.global_position + p._facing() * 8.0 + Vector3(0, 0.3, 0))
	await t.phys(3)
	tw.on_hit(1, p.global_position, "sword")
	tw.on_hit(1, p.global_position, "sword")
	await t.phys(2)
	t.check("twanglet: two hits fell the archer", not is_instance_valid(tw) or tw.dead)
	p.invuln = 0.0
	if not had_sword:
		Game.items.erase("sword")
	await _reset(t, p, top + Vector3(0, 0.3, 0))
