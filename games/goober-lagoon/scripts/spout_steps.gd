extends RefCounted
## Spout water-pack checks (spout_test.tscn; moves_test covers hover / rocket /
## turbo / spray basics). Runs on a flat test deck high above Gullhaven.
##   controls untouched when not slotted, nozzle switching + HUD chip,
##   the arcing stream (lands, puddles, pooled drops: no node churn),
##   hover puff gauge (lift, slow sink, runs out, refills on landing),
##   tank drain / empty / refill (sea + Pell's trough), turbo spin-up.


static func _phys(t: Node, n: int) -> void:
	for i in n:
		await t.get_tree().physics_frame


static func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint", "crouch", "jump", "attack", "roll", "spout", "item", "nozzle"]:
		Input.action_release(a)


static func _place(t: Node, p, at: Vector3) -> void:
	_release_all()
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.state = "normal"
	p.air_move = ""
	Game.stamina = 100.0
	Game.exhausted = false
	for i in 120:
		await t.get_tree().physics_frame
		if i > 8 and p.is_on_floor() and Game.can_act():
			break


static func _tap(t: Node, a: String) -> void:
	Input.action_press(a)
	await _phys(t, 3)
	Input.action_release(a)
	await _phys(t, 3)


static func run(t: Node) -> void:
	var p = Game.player
	var had: bool = Game.has("spout")
	var slot0: String = Game.slot_item
	if not had:
		Game.items.append("spout")
	# a flat deck high above the island (no terrain, no sea)
	var top: Vector3 = t.home.spawn_point() + Vector3(0, 90, 0)
	var deck := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(60, 1, 60)
	cs.shape = bx
	deck.add_child(cs)
	t.main.add_child(deck)
	deck.global_position = top - Vector3(0, 0.5, 0)
	Game.rig.pitch = -0.3
	# --- 1. not slotted: R1 is plain sprint, Spout stays out of it
	Game.slot_item = ""
	await _place(t, p, top + Vector3(0, 0.3, 0))
	var pk = p.pack
	t.check("spout: pack attached once owned", pk != null and is_instance_valid(pk))
	if pk == null:
		return
	pk.water = 60.0
	Input.action_press("move_forward")
	Input.action_press("sprint")      # R1 is both "sprint" and "spout": press it like the pad does
	Input.action_press("spout")
	await _phys(t, 40)
	var hv: float = Vector2(p.velocity.x, p.velocity.z).length()
	var idle_active: String = pk.active
	_release_all()
	t.check("spout: not slotted -> R1 still sprints (no spray)", hv > 9.0 and idle_active == "" and not pk.worn, "speed %.1f active '%s'" % [hv, idle_active])
	t.check("spout: not slotted -> tank untouched, pack hidden", absf(pk.water - 60.0) < 0.01 and not pk.model.visible, "water %.1f" % pk.water)
	await _phys(t, 10)
	# --- 2. slotted: R1 fires the spray, she plants her feet
	Game.slot_item = "spout"
	await _place(t, p, top + Vector3(0, 0.3, 0))
	pk.set_nozzle("spray")
	pk.water = 100.0
	var root: Node = t.get_tree().current_scene
	var nodes0: int = root.get_child_count() + pk.get_child_count(true) + pk.fx.get_child_count(true)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	Input.action_press("spout")
	var max_hv := 0.0
	var max_drops := 0
	for i in 60:
		await t.get_tree().physics_frame
		if i > 10:
			max_hv = maxf(max_hv, Vector2(p.velocity.x, p.velocity.z).length())
		max_drops = maxi(max_drops, pk.fx.drop_count())
	var sp_active: String = pk.active
	var w_after: float = pk.water
	var hit: bool = pk.stream_hit
	var reach: float = Vector2(pk.stream_end.x - p.global_position.x, pk.stream_end.z - p.global_position.z).length()
	_release_all()
	var nodes1: int = root.get_child_count() + pk.get_child_count(true) + pk.fx.get_child_count(true)
	t.check("spout spray: R1 fires it while slotted", sp_active == "spray", "active '%s'" % sp_active)
	t.check("spout spray: she slows to a walk (no sprint)", max_hv < 4.0, "speed %.1f" % max_hv)
	t.check("spout spray: tank drains", w_after < 95.0 and w_after > 80.0, "water %.1f" % w_after)
	t.check("spout spray: the stream arcs out and lands 4-11 m ahead", hit and reach > 4.0 and reach < 11.0, "hit %s reach %.1f" % [hit, reach])
	t.check("spout spray: droplets drawn from the pool", max_drops > 10 and max_drops <= 180, "drops %d" % max_drops)
	t.check("spout spray: leaves wet puddles where it lands", pk.fx.puddle_count() > 0, "puddles %d" % pk.fx.puddle_count())
	t.check("spout spray: no node churn (pooled effects)", nodes1 == nodes0, "nodes %d -> %d" % [nodes0, nodes1])
	await _phys(t, 30)
	t.check("spout spray: droplets settle when released", pk.fx.drop_count() == 0 and pk.active == "", "drops %d" % pk.fx.drop_count())
	# --- 3. nozzle switch (D-pad down / X) + the HUD chip
	await _place(t, p, top + Vector3(0, 0.3, 0))
	pk.set_nozzle("spray")
	var seq: Array = []
	for i in 4:
		await _tap(t, "nozzle")
		seq.append(pk.nozzle)
	t.check("spout nozzle: D-pad down cycles hover > rocket > turbo > spray", seq == ["hover", "rocket", "turbo", "spray"], str(seq))
	await _tap(t, "nozzle")
	await _phys(t, 12)
	var tip := pk.model.get_node_or_null("SpoutModel/Nozzle/Tip") as MeshInstance3D
	var tip_ok: bool = tip != null and (tip.material_override as StandardMaterial3D).albedo_color.is_equal_approx(preload("res://scripts/waterpack_model.gd").TIP_COLORS["hover"])
	t.check("spout nozzle: the pack's tip changes colour", tip_ok)
	t.check("spout HUD: gauge shows the nozzle after a switch", pk.gauge.visible and pk.gauge.k > 0.5 and pk.gauge._seen_noz == "hover", "k %.2f" % pk.gauge.k)
	# --- 4. hover: rise, slow sink, puff runs out, refills on landing
	pk.water = 100.0
	pk.hover_fuel = 1.0
	Input.action_press("jump")
	await _phys(t, 2)
	Input.action_release("jump")
	await _phys(t, 10)
	p.global_position.y = top.y + 6.0      # high enough to run the puff dry before landing
	p.velocity.y = -2.0
	await _phys(t, 1)
	Input.action_press("spout")
	var vys: Array = []
	var hov := 0
	var gone_at := -1
	var fuel_end := 1.0
	for i in 260:
		await t.get_tree().physics_frame
		vys.append(p.velocity.y)
		if p.is_on_floor():
			break
		if pk.active == "hover":
			hov += 1
		elif hov > 0 and gone_at < 0:
			gone_at = i
			fuel_end = pk.hover_fuel
			break
	Input.action_release("spout")
	var early := -99.0
	for i in range(8, 24):
		early = maxf(early, float(vys[i]))
	var mid: float = vys[mini(100, vys.size() - 1)]
	t.check("spout hover: a little lift when it kicks in", early > 0.8, "vy %.2f" % early)
	t.check("spout hover: then a slow, floaty sink", mid < 0.2 and mid > -2.0, "vy %.2f" % mid)
	t.check("spout hover: limited puff (2-3.5 s), then it runs out", gone_at > 120 and gone_at < 220 and fuel_end <= 0.01, "hover frames %d out at %d fuel %.2f" % [hov, gone_at, fuel_end])
	for i in 200:
		await t.get_tree().physics_frame
		if p.is_on_floor():
			break
	await _phys(t, 30)
	t.check("spout hover: puff refills after landing", pk.hover_fuel > 0.99, "fuel %.2f" % pk.hover_fuel)
	# hover steering: the stick drifts her
	await _place(t, p, top + Vector3(0, 0.3, 0))
	pk.hover_fuel = 1.0
	Input.action_press("jump")
	await _phys(t, 2)
	Input.action_release("jump")
	await _phys(t, 12)
	var h0: Vector3 = p.global_position
	Input.action_press("spout")
	Input.action_press("move_right")
	await _phys(t, 60)
	var drift: Vector3 = p.global_position - h0
	var hsp: float = Vector2(p.velocity.x, p.velocity.z).length()
	_release_all()
	t.check("spout hover: gentle stick steering (drifts, capped speed)", Vector2(drift.x, drift.z).length() > 1.5 and hsp <= 6.3, "drift %.2f speed %.2f" % [Vector2(drift.x, drift.z).length(), hsp])
	await _phys(t, 90)
	# --- 5. turbo spins up first
	await _place(t, p, top + Vector3(0, 0.3, 0))
	pk.set_nozzle("turbo")
	pk.water = 100.0
	Input.action_press("spout")
	await _phys(t, 4)
	var v_early: float = Vector2(p.velocity.x, p.velocity.z).length()
	await _phys(t, 26)
	var v_late: float = Vector2(p.velocity.x, p.velocity.z).length()
	_release_all()
	t.check("spout turbo: spins up, then zooms", v_early < v_late - 3.0 and v_late > 18.0, "%.1f -> %.1f" % [v_early, v_late])
	await _phys(t, 20)
	# --- 6. empty tank: nothing comes out
	await _place(t, p, top + Vector3(0, 0.3, 0))
	pk.set_nozzle("spray")
	pk.water = 0.0
	Input.action_press("spout")
	await _phys(t, 20)
	var empty_active: String = pk.active
	_release_all()
	t.check("spout tank: empty -> no spray", empty_active == "" and pk.water == 0.0, "active '%s'" % empty_active)
	t.check("spout HUD: gauge stays up while the tank is low", pk.gauge.k > 0.5, "k %.2f" % pk.gauge.k)
	# --- 7. refill: Pell's trough, then the sea
	var trough: Node3D = null
	for n in t.get_tree().get_nodes_in_group("spout_refill"):
		trough = n
	t.check("spout tank: Pell's shed has a refill trough", trough != null)
	if trough != null:
		await _place(t, p, trough.global_position + Vector3(0, 0.2, 1.4))
		pk.water = 10.0
		await _phys(t, 40)
		t.check("spout tank: standing by the trough refills", pk.water > 25.0 and pk.refilling, "water %.1f" % pk.water)
	pk.water = 10.0
	p.swimming = true
	pk.drive(p, 1.0, true)
	p.swimming = false
	t.check("spout tank: swimming in the sea refills", pk.water > 50.0, "water %.1f" % pk.water)
	# --- 8. the gauge fades away when Spout is idle and full
	await _place(t, p, top + Vector3(0, 0.3, 0))
	pk.water = 100.0
	pk.hover_fuel = 1.0
	await t.wait(4.0)
	t.check("spout HUD: gauge fades out when idle", pk.gauge.k < 0.1, "k %.2f" % pk.gauge.k)
	# tidy up
	_release_all()
	pk.set_nozzle("spray")
	pk.water = 100.0
	deck.queue_free()
	if not had:
		Game.items.erase("spout")
	Game.slot_item = slot0
	t.tp(t.home.spawn_point())
	await _phys(t, 5)
