extends RefCounted
## Checks for Old Rudder's hops (boat_jump.gd): single / double / triple hop,
## Circle (roll) = sail up/down, Cross hops with the sail down too, the
## telescope, the safety gates, a hop into an island, a teleport
## mid-hop, and co-op helpers staying aboard through a triple hop.
## Driven by side_steps.gd:
##   await preload("res://scripts/boat_jump_steps.gd").run(T)

const Coop = preload("res://scripts/coop.gd")


static func _phys(T, n: int) -> void:
	for i in n:
		await T.get_tree().physics_frame


static func _press(T, acts: Array) -> void:
	for a in acts:
		Input.action_press(a)
	await _phys(T, 2)
	for a in acts:
		Input.action_release(a)
	await _phys(T, 2)


static func _tap(T) -> void:
	Input.action_press("jump")
	await _phys(T, 2)
	Input.action_release("jump")
	await _phys(T, 1)


## Fly one hop that is already in the air: track its peak and the riders, then
## (if `again`) press as it touches down so the next hop chains.
static func _ride(T, hop, again: bool, watch: Dictionary) -> void:
	var b = T.boat
	var pressed := false
	var last_pf := -10
	for i in 150:
		await T.get_tree().physics_frame
		# riders are re-seated in boat_jump's late _process. On a loaded machine
		# several physics steps can run back to back with no process frame in
		# between, so the hull has moved on and the riders haven't been re-seated
		# yet. Only judge the riders right after they were re-seated (or when
		# they're not being re-seated at all).
		var fresh: bool = int(hop.seat_pf) >= last_pf or not (hop.airborne or absf(float(hop.wob)) > 0.003 or absf(float(hop.sq)) > 0.003)
		last_pf = Engine.get_physics_frames()
		watch["peak"] = maxf(float(watch.get("peak", 0.0)), float(hop.air_y))
		watch["roll"] = maxf(float(watch.get("roll", 0.0)), absf(float(hop.roll)))
		watch["flip"] = maxf(float(watch.get("flip", 0.0)), absf(float(hop.flip)))
		watch["sail_flip"] = maxf(float(watch.get("sail_flip", 0.0)), absf(float(hop.sail_flip)))
		# riders are re-seated in boat_jump's late _process, so compare Wren with
		# the flip she was last seated at (on a loaded machine several physics
		# steps can run between two process frames, and hop.flip runs ahead)
		if fresh and absf(float(hop.seated_flip)) > 0.5:
			watch["wren_flip"] = maxf(float(watch.get("wren_flip", 0.0)), absf(angle_difference(float(T.player.model.rotation.x), float(hop.seated_flip))))
		if fresh:
			watch["seat"] = maxf(float(watch.get("seat", 0.0)), T.player.global_position.distance_to(b.seat.global_position))
		if b._land_at(b.global_position):
			watch["over_land"] = int(watch.get("over_land", 0)) + 1
		if hop.airborne and b.shore_point != null:
			watch["shore_mid_air"] = true
		for h in watch.get("helpers", []):
			if not is_instance_valid(h) or str(h.mode) != "boat":
				watch["helper_off"] = true
			elif fresh and h.global_position.distance_to(h.deck_pos()) > 1.0:
				watch["helper_far"] = maxf(float(watch.get("helper_far", 0.0)), h.global_position.distance_to(h.deck_pos()))
		if not hop.airborne:
			if again and not pressed:
				# press on touch-down (inside CHAIN_WINDOW; robust to slow frames,
				# unlike the real-time press buffer)
				pressed = true
				Input.action_press("jump")
				await _phys(T, 2)
				Input.action_release("jump")
				await _phys(T, 1)
			return


static func _triple(T, hop, watch: Dictionary) -> Array:
	var chains: Array = []
	var peaks: Array = []
	await _tap(T)
	for k in 3:
		var w := {"helpers": watch.get("helpers", [])}
		var c: int = hop.chain
		await _ride(T, hop, k < 2, w)
		chains.append(c)
		peaks.append(float(w.get("peak", 0.0)))
		for key in w:
			if key == "helpers":
				continue
			var v = w[key]
			if v is float:
				watch[key] = maxf(float(watch.get(key, 0.0)), v)
			elif v is int:
				watch[key] = int(watch.get(key, 0)) + v
			else:
				watch[key] = v
		await _phys(T, 2)
	return [chains, peaks]


## A spot whose whole test area (x -60..+50, z -20..+95 around it) is open water.
static func _open_sea(T, b) -> Vector3:
	var cands: Array = []
	for cx in [1, 2, 3]:
		for cz in [1, 2, 3]:
			for o in [Vector3(150, 0, 150), Vector3(-150, 0, 150), Vector3(150, 0, -150), Vector3(-150, 0, -150), Vector3(0, 0, 150), Vector3(150, 0, 0)]:
				cands.append(Game.cell_center(cx, cz) + o)
	for c in cands:
		var ok := true
		for x in range(-60, 51, 10):
			for z in range(-20, 96, 10):
				if b._land_at(c + Vector3(x, 0, z)):
					ok = false
					break
			if not ok:
				break
		if ok and Vector2(c.x, c.z).distance_to(Vector2(160, 160)) > 200.0:
			return c
	return Game.cell_center(2, 2) + Vector3(150, 0, 150)


static func run(T) -> void:
	var b = T.boat
	var p = T.player
	var hop = b.get("hop")
	T.check("boat hop: BoatJump node built", hop != null and is_instance_valid(hop) and b.get_node_or_null("BoatJump") == hop)
	if hop == null:
		return
	var back: Vector3 = p.global_position
	var had_rook: bool = Game.flag("rook_taken")
	var had_wl: bool = Game.has_meta("wind_lock")
	var wind0: Vector2 = Game.wind_dir
	Game.flags["rook_taken"] = true    # no opening "sail away" cutscene mid-test
	if p.in_boat:
		T.tp(back + Vector3(0, 0.5, 0))
	var spot: Vector3 = _open_sea(T, b)   # clear water all over the test area (the world changes as the story runs)
	b.unlocked = true
	b.rotation = Vector3(0, 0, 0)
	b.global_position = spot
	b.board()
	await _phys(T, 10)
	Game.set_meta("wind_lock", true)
	Game.wind_dir = Vector2(0, 1)
	await T.idle()
	b.sail_up = true
	b.speed = 14.0
	Game.unlock_time = 0.0
	await _phys(T, 20)
	T.check("boat hop: open sea test spot", not b._land_at(b.global_position) and p.in_boat)

	# --- single hop
	var h0: int = hop.hops
	await _tap(T)
	var w1 := {}
	var c1: int = hop.chain
	await _ride(T, hop, false, w1)
	T.check("boat hop: tap with the sail up hops (sail stays up)", hop.hops == h0 + 1 and c1 == 1 and b.sail_up, "hops %d chain %d sail %s" % [hop.hops - h0, c1, b.sail_up])
	T.check("boat hop: single hop ~0.9 m and lands", float(w1.get("peak", 0.0)) > 0.6 and float(w1.get("peak", 0.0)) < 1.4 and not hop.airborne and hop.last_chain == 1, str(w1))
	T.check("boat hop: Wren stays in her seat", float(w1.get("seat", 9.0)) < 0.5 and p.in_boat, str(w1.get("seat")))
	T.check("boat hop: no 'go ashore' mid-air", not w1.has("shore_mid_air"))
	# a late press doesn't chain: back to hop 1
	await _phys(T, 40)
	await _tap(T)
	T.check("boat hop: a late press starts a fresh hop 1", hop.chain == 1 and hop.airborne, "chain %d" % hop.chain)
	await _ride(T, hop, false, {})
	await _phys(T, 40)

	# --- triple hop
	var ww := {}
	var res: Array = await _triple(T, hop, ww)
	var ch: Array = res[0]
	var pk: Array = res[1]
	var txt := "chains %s peaks %.2f / %.2f / %.2f" % [str(ch), pk[0], pk[1], pk[2]]
	print("      boat triple hop ", txt)
	T.check("boat hop: triple hop chains 1-2-3 on good timing", ch == [1, 2, 3], txt)
	T.check("boat hop: hops climb (big third hop, over 4 m)", pk[1] > pk[0] + 0.4 and pk[2] > pk[1] + 1.5 and pk[2] > 4.0, txt)
	T.check("boat hop: third hop is a full front flip, end over end (no barrel roll)", float(ww.get("flip", 0.0)) > TAU - 0.15 and float(ww.get("roll", 0.0)) < 0.01 and float(ww.get("sail_flip", 0.0)) < 0.01, "flip %.2f roll %.2f sail %.2f" % [float(ww.get("flip", 0.0)), float(ww.get("roll", 0.0)), float(ww.get("sail_flip", 0.0))])
	T.check("boat hop: Wren flips with the hull", float(ww.get("wren_flip", 9.0)) < 0.05, "off by %.3f" % float(ww.get("wren_flip", 9.0)))
	T.check("boat hop: everyone is upright again after the flip", absf(T.player.model.rotation.x) < 0.01 and absf(angle_difference(T.boat.rotation.x, 0.0)) < 0.3, "wren %.3f boat %.3f" % [T.player.model.rotation.x, T.boat.rotation.x])
	T.check("boat hop: Wren holds on through the roll", float(ww.get("seat", 9.0)) < 1.0 and p.in_boat and b.occupied, str(ww.get("seat")))
	T.check("boat hop: never over land on open sea", int(ww.get("over_land", 0)) == 0)
	await _phys(T, 90)
	T.check("boat hop: after the triple hop the chain resets", hop.chain == 0 and not hop.airborne and hop.air_y == 0.0, "chain %d" % hop.chain)
	T.check("boat hop: settles upright, normal size, riders straight", absf(b.rotation.z) < 0.3 and absf(b.rotation.x) < 0.3 and b.scale.distance_to(Vector3.ONE) < 0.02 and absf(p.model.rotation.z) < 0.05,"rot %s scale %s wren z %.2f" % [str(b.rotation), str(b.scale), p.model.rotation.z])
	T.check("boat hop: still sailing under wind afterwards", b.sail_up and b.speed > 8.0 and b.air_height == 0.0, "speed %.1f" % b.speed)

	# --- Circle / Ctrl (roll) raises and lowers the sail; it never hops
	var hd: int = hop.hops
	await _press(T, ["roll"])
	T.check("boat hop: Circle (roll) lowers the sail, no hop", not b.sail_up and hop.hops == hd and not hop.airborne, "sail %s" % b.sail_up)
	await _press(T, ["roll"])
	T.check("boat hop: Circle (roll) raises it again", b.sail_up and hop.hops == hd)
	# --- with the sail down, Cross still hops (slow and silly); the sail stays down
	b.sail_up = false
	await _phys(T, 30)
	await _tap(T)
	var sd_air: bool = hop.airborne
	await _ride(T, hop, false, {})
	T.check("boat hop: Cross hops with the sail down too (sail stays down)", sd_air and hop.hops == hd + 1 and not b.sail_up, "air %s sail %s" % [sd_air, b.sail_up])
	# --- telescope up: Circle puts it away and leaves the sail alone
	b.sail_up = true
	await _phys(T, 5)
	p.toggle_telescope()
	await _phys(T, 3)
	await _press(T, ["roll", "cancel"])      # a real Circle press fires both actions
	await _phys(T, 20)
	T.check("boat hop: Circle at the telescope puts it away, sail stays up", not p.telescope and b.sail_up, "tele %s sail %s" % [p.telescope, b.sail_up])
	if p.telescope:
		p.toggle_telescope()

	# --- gates: locked (cutscene/dialog) or hop_blocked -> no hop; the sail still works
	b.speed = 12.0
	hd = hop.hops
	Game.lock()
	await _tap(T)
	Game.unlock()
	Game.unlock_time = 0.0
	Game.clear_buffer()
	b.hop_blocked = true
	await _tap(T)
	T.check("boat hop: no hop while locked or hop_blocked", hop.hops == hd and not hop.airborne)
	Game.clear_buffer()   # that refused press would still hop once unblocked (0.15 s buffer)
	await _press(T, ["roll"])
	T.check("boat hop: hop_blocked leaves Circle's sail toggle working", not b.sail_up)
	b.hop_blocked = false
	b.sail_up = true
	await _phys(T, 5)

	# --- teleport mid-hop cancels cleanly
	# (the 0.15 s press buffer is wall-clock: on a loaded machine several
	# physics steps run back to back, and a press still in it would hop again
	# the step after the cancel. Start clean, and clear it before the teleport.)
	await _phys(T, 2)
	Game.clear_buffer()
	await _tap(T)
	for i in 30:
		if hop.airborne and hop.flight_t > 0.05:
			break
		await _phys(T, 1)
	var was_air: bool = hop.airborne
	Game.clear_buffer()
	b.global_position = spot + Vector3(30, 0, 0)
	await _phys(T, 3)
	T.check("boat hop: a teleport mid-hop cancels it", was_air and not hop.airborne and hop.air_y == 0.0 and b.scale.distance_to(Vector3.ONE) < 0.001, "was_air %s air %s" % [was_air, hop.airborne])
	await _phys(T, 20)

	# --- hop straight at an island: never strands, ends afloat
	var isle := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(40, 6, 40)
	cs.shape = bx
	isle.add_child(cs)
	T.main.add_child(isle)
	var ic: Vector3 = spot + Vector3(0, 0, 60)
	isle.global_position = ic + Vector3(0, 0.5, 0)          # top at y 3.5, near edge at z = ic.z - 20
	b.rotation = Vector3.ZERO
	b.global_position = Vector3(ic.x, 0.0, ic.z - 20.0 - 13.0)  # bow ~8 m off the beach, heading at it
	b.sail_up = true
	b.speed = 15.0
	await _phys(T, 30)    # placed: let the swell settle (and the teleport guard pass)
	b.global_position = Vector3(ic.x, b.global_position.y, ic.z - 20.0 - 13.0)
	b.speed = 15.0
	var wi := {}
	await _triple(T, hop, wi)
	await _phys(T, 60)
	var bp: Vector3 = b.global_position
	T.check("boat hop: hopping into an island never puts him over land", int(wi.get("over_land", 0)) == 0 and not b._land_at(bp), "over_land %d pos %s" % [int(wi.get("over_land", 0)), str(bp - ic)])
	T.check("boat hop: ...and he ends afloat, upright, Wren aboard", p.in_boat and b.occupied and not hop.airborne and absf(bp.y) < 1.5 and absf(b.rotation.z) < 0.3 and bp.z < ic.z - 20.0, "pos %s rot %s" % [str(bp - ic), str(b.rotation)])
	T.check("boat hop: bumping land mid-hop boings back (or stops)", hop.bounced > 0 or absf(b.speed) < 3.0, "bounced %d speed %.1f" % [hop.bounced, b.speed])
	b.sail_up = false
	b.speed = 0.0
	await _phys(T, 30)
	T.check("boat hop: can still go ashore after hopping at the beach", b.shore_point != null, "pos %s" % str(b.global_position - ic))
	isle.queue_free()
	await _phys(T, 2)

	# --- co-op helpers on deck ride the hops
	var co = Coop.ensure()
	var hs: Array = []
	for dev in [12, 13]:
		var h = co.claim(dev)
		if h != null:
			h.sim_on = true
			h.sim = {}
			co.pick_confirm(h)
			hs.append(h)
	b.rotation = Vector3.ZERO
	b.global_position = spot + Vector3(-40, 0, 0)
	b.sail_up = true
	b.speed = 13.0
	Game.unlock_time = 0.0
	await _phys(T, 30)
	var aboard := true
	for h in hs:
		aboard = aboard and str(h.mode) == "boat"
	T.check("boat hop: co-op helpers board with Wren", hs.size() == 2 and aboard, "helpers %d" % hs.size())
	var wc := {"helpers": hs}
	var rc: Array = await _triple(T, hop, wc)
	await _phys(T, 30)
	# on their deck spots (judged on a step right after re-seating, see _ride)
	var still := false
	var lpf := -10
	for i in 20:
		await T.get_tree().physics_frame
		var fr: bool = int(hop.seat_pf) >= lpf or not (hop.airborne or absf(float(hop.wob)) > 0.003 or absf(float(hop.sq)) > 0.003)
		lpf = Engine.get_physics_frames()
		if not fr:
			continue
		var ok := true
		for h in hs:
			ok = ok and is_instance_valid(h) and str(h.mode) == "boat" and h.global_position.distance_to(h.deck_pos()) < 0.8
		if ok:
			still = true
			break
	var straight := true
	for h in hs:
		straight = straight and is_instance_valid(h) and absf(h.model.rotation.z) < 0.05
	T.check("boat hop: helpers stay aboard (on their deck spots) through a triple hop", rc[0] == [1, 2, 3] and not wc.has("helper_off") and float(wc.get("helper_far", 0.0)) < 1.0 and still, "chains %s far %.2f off %s" % [str(rc[0]), float(wc.get("helper_far", 0.0)), wc.has("helper_off")])
	await _phys(T, 90)    # let the wobbly landing settle
	straight = true
	var zs: Array = []
	for h in hs:
		if is_instance_valid(h):
			zs.append(snappedf(h.model.rotation.z, 0.01))
			straight = straight and absf(h.model.rotation.z) < 0.05
	T.check("boat hop: helpers roll with him and come out upright", straight and not hop.airborne, "z %s wob %.3f" % [str(zs), hop.wob])
	for h in hs:
		co.remove(h)
	await _phys(T, 3)

	# --- tidy up
	b.sail_up = false
	b.speed = 0.0
	if not had_wl:
		Game.remove_meta("wind_lock")
	Game.wind_dir = wind0
	if not had_rook:
		Game.flags.erase("rook_taken")
	T.tp(back)
	await _phys(T, 10)
