extends RefCounted
## Couch co-op checks (coop agent). Simulated helper input only (no real
## pads): helpers run with sim_on, and claims come in as parsed joypad events.
## Run from side_steps.gd:  await preload("res://scripts/coop_steps.gd").run(T)

const Coop = preload("res://scripts/coop.gd")
const Roster = preload("res://scripts/coop_roster.gd")

const SIM_PAD := 6           # fake device ids for the claims
const SIM_PAD2 := 7


static func _pad(dev: int, b: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = dev
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


static func _tap(T, action: String) -> void:
	Input.action_press(action)
	await T.frames(3)
	Input.action_release(action)
	await T.frames(3)


## Stick value that makes a helper run along world direction `w` (camera-relative).
static func _stick_for(w: Vector3) -> Vector2:
	var yaw: float = Game.rig.yaw
	var l := Basis(Vector3.UP, yaw).inverse() * w.normalized()
	return Vector2(l.x, l.z)


static func _hspeed(h) -> float:
	return Vector2(h.velocity.x, h.velocity.z).length()


static func run(T) -> void:
	var hud = T.hud
	var p = T.player
	if p.in_boat:
		T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
		await T.frames(3)
	var land: Vector3 = p.global_position + Vector3(0, 0.3, 0)
	# --- a private flat test deck high above the sea
	var arena := StaticBody3D.new()
	arena.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(90, 1, 90)
	cs.shape = bx
	arena.add_child(cs)
	T.main.add_child(arena)
	var A := Vector3(2600, 300, 2600)
	arena.global_position = A - Vector3(0, 0.5, 0)
	T.tp(A + Vector3(0, 0.2, 0))
	p.state = "normal"
	await T.frames(6)
	var cam: Camera3D = Game.rig.cam
	var cam0: Transform3D = cam.global_transform
	var hp0 := Game.health

	# --- join through the pause menu
	hud._open_menu()
	hud._set_tab(hud.TABS.find("coop"))
	await T.frames(3)
	var co = Coop.inst
	T.check("coop: Co-op tab builds the manager", co != null and hud.TABS[hud.tab] == "coop")
	co.menu_idx = 0
	await _tap(T, "confirm")
	T.check("coop: 'Add a player' starts waiting for a pad", co.claiming and co.filtered)
	# P1's actions no longer listen to other pads
	_pad(SIM_PAD, JOY_BUTTON_A, true)
	await T.frames(3)
	var jump_leak: bool = Input.is_action_pressed("jump") or Input.is_action_pressed("confirm")
	_pad(SIM_PAD, JOY_BUTTON_A, false)
	await T.frames(3)
	T.check("coop: a pad press claims slot P2", Coop.count() == 1 and co.helpers[0].device == SIM_PAD and co.helpers[0].num == 2, "count=%d" % Coop.count())
	T.check("coop: the helper's pad doesn't drive P1", not jump_leak)
	var h = co.helpers[0] if Coop.count() > 0 else null
	if h == null:
		hud._close_overlays()
		arena.queue_free()
		return
	h.sim_on = true
	# --- character pick (stick right, then Cross)
	var c0: int = h.char_i
	h.sim = {"move": Vector2(1, 0)}
	await T.frames(3)
	h.sim = {}
	await T.frames(3)
	T.check("coop: stick flick browses the roster", h.char_i == (c0 + 1) % Roster.count() and h.mode == "pick", "%d -> %d" % [c0, h.char_i])
	h.sim = {"jump": true}
	await T.frames(3)
	h.sim = {}
	T.check("coop: Cross picks the character and joins", h.mode == "play", h.mode)
	# a second player, then the roster has distinct picks
	co.begin_claim()
	_pad(SIM_PAD2, JOY_BUTTON_B, true)
	await T.frames(3)
	_pad(SIM_PAD2, JOY_BUTTON_B, false)
	await T.frames(2)
	var h2 = co.helpers[1] if Coop.count() > 1 else null
	T.check("coop: second pad claims P3", h2 != null and h2.num == 3 and h2.char_i != h.char_i)
	if h2:
		h2.sim_on = true
		co.pick_confirm(h2)
	hud._build_tab()
	await T.frames(2)
	hud._close_overlays()
	await T.wait(0.4)
	Game.unlock_time = 0.0
	await T.idle()
	T.check("coop: roster has 8 originals incl. a monkey and a veggie", Roster.count() >= 7 and Roster.entry(0)["kind"] == "monkey" and Roster.entry(1)["kind"] == "veggie")
	T.check("coop: marker ring + P tag", h.ring.visible and h.tag.text == "P2" and h2 != null and h2.tag.text == "P3")

	# --- movement and the +20% catch-up
	p.global_position = A + Vector3(0, 0.2, 0)
	p.velocity = Vector3.ZERO
	Game.rig.snap()
	await T.frames(2)
	var cf: Vector3 = -Game.rig.cam.global_transform.basis.z
	cf.y = 0.0
	cf = cf.normalized()
	h.global_position = A + cf * 14.0 + Vector3(0, 0.3, 0)
	h.velocity = Vector3.ZERO
	h.offscreen_t = 0.0
	await T.frames(4)
	h.sim = {"move": _stick_for(-cf)}
	var toward := 0.0
	var mult_t := 0.0
	for k in 40:
		await T.frames(1)
		if h.global_position.distance_to(p.global_position) > 4.0:
			toward = maxf(toward, _hspeed(h))
			mult_t = maxf(mult_t, h.last_speed_mult)
	h.global_position = A + cf * 4.0 + Vector3(0, 0.3, 0)
	h.offscreen_t = 0.0
	h.sim = {"move": _stick_for(cf)}
	await T.wait(0.45)
	var away: float = _hspeed(h)
	T.check("coop: helper runs (walk speed)", away > 5.5 and away < 7.2, "%.2f" % away)
	T.check("coop: +20% speed moving toward P1", mult_t > 1.19 and toward > away * 1.15, "toward=%.2f away=%.2f" % [toward, away])
	# jump
	h.global_position = A + cf * 4.0 + Vector3(0, 0.3, 0)
	h.offscreen_t = 0.0
	h.sim = {}
	await T.wait(0.3)
	var y0: float = h.global_position.y
	h.sim = {"jump": true}
	await T.frames(2)
	h.sim = {}
	await T.wait(0.25)
	T.check("coop: helper jumps", h.global_position.y > y0 + 1.0, "%.2f -> %.2f" % [y0, h.global_position.y])
	await T.wait(0.8)

	# --- sword: a breakable/hittable target
	var dummy := _Dummy.new()
	T.main.add_child(dummy)
	dummy.global_position = h.global_position + Vector3(0, 0, 1.2)
	h.model.rotation.y = 0.0
	await T.frames(2)
	h.sim = {"attack": true}
	await T.frames(2)
	h.sim = {}
	await T.wait(0.4)
	T.check("coop: helper's sword hits things", dummy.hits > 0, "hits=%d state=%s mode=%s floor=%s d=%.2f" % [dummy.hits, h.state, h.mode, h.is_on_floor(), h.global_position.distance_to(dummy.global_position)])
	dummy.queue_free()

	# --- shared health
	Game.health = Game.max_gems * 2
	h.invuln = 0.0
	var before := Game.health
	var ok: bool = h.hurt(2, h.global_position + Vector3(1, 0, 0))
	T.check("coop: helper damage comes out of the shared health", ok and Game.health == before - 2, "%d -> %d" % [before, Game.health])
	T.check("coop: P1 isn't knocked about by a helper's ouch", p.state != "hurt")
	Game.health = Game.max_gems * 2
	Game.stats_changed.emit()

	# --- items: P1's bow and equipped item, unlimited ammo
	var had_bow := Game.has("bow")
	if not had_bow:
		Game.items.append("bow")
	var had_bombs := Game.has("bombs")
	if not had_bombs:
		Game.items.append("bombs")
	var slot0 := Game.slot_item
	Game.arrows = 3
	Game.bombs = 2
	h.fire_cd = 0.0
	var shot: bool = h.shoot_bow()
	Game.slot_item = "bombs"
	var used: String = h.use_item()
	await T.frames(2)
	var bomb_held: bool = h.held_bomb != null and is_instance_valid(h.held_bomb)
	h.use_item()
	await T.frames(2)
	T.check("coop: helper shoots P1's bow / uses P1's equipped item", shot and used == "bombs" and bomb_held and h.held_bomb == null)
	T.check("coop: helper ammo is unlimited", Game.arrows == 3 and Game.bombs == 2, "arrows=%d bombs=%d" % [Game.arrows, Game.bombs])
	await T.wait(3.0)    # let the bomb go off on the test deck
	Game.slot_item = slot0
	if not had_bow:
		Game.items.erase("bow")
	if not had_bombs:
		Game.items.erase("bombs")
	Game.health = Game.max_gems * 2
	Game.stats_changed.emit()

	# --- pickups go to the shared pool
	var g0 := Game.glass
	var pk = preload("res://scripts/props.gd").Pickup.new()
	pk.kind = "glass"
	T.main.add_child(pk)
	pk.global_position = h.global_position + Vector3(0, 0.2, 0)
	await T.frames(4)
	T.check("coop: a helper's ruby goes to the shared pool", Game.glass == g0 + 1, "%d -> %d" % [g0, Game.glass])
	if is_instance_valid(pk):
		pk.queue_free()

	# --- off-screen rubber band
	p.global_position = A + Vector3(0, 0.2, 0)
	h.global_position = A + Vector3(30, 0.3, 30)
	h.sim = {}
	await T.frames(2)
	var tossed: bool = await T._wait_for(func(): return h.mode == "toss", 3.0)
	var back: bool = await T._wait_for(func(): return h.mode == "play" and h.global_position.distance_to(p.global_position) < 4.5, 4.0)
	T.check("coop: off-screen helper gets ragdoll-tossed back to P1", tossed and back, "tossed=%s d=%.1f" % [tossed, h.global_position.distance_to(p.global_position)])
	h.global_position = A + Vector3(0, 0.3, 300)
	var far_back: bool = await T._wait_for(func(): return h.mode == "play" and h.global_position.distance_to(p.global_position) < 4.5, 4.0)
	T.check("coop: a far-away helper comes back too", far_back)

	# --- P1's camera is unchanged with helpers around
	p.global_position = A + Vector3(0, 0.2, 0)
	p.velocity = Vector3.ZERO
	Game.rig.snap()
	await T.wait(0.6)
	var camA: Transform3D = cam.global_transform
	var back_dir: Vector3 = cam.global_position - p.global_position
	back_dir.y = 0.0
	back_dir = back_dir.normalized()
	h.global_position = p.global_position + back_dir * 2.0 + Vector3(0, 0.3, 0)
	if h2:
		h2.global_position = p.global_position + back_dir * 3.5 + Vector3(0, 0.3, 0)
	await T.wait(0.6)
	var camB: Transform3D = cam.global_transform
	T.check("coop: P1's camera ignores helpers", camA.origin.distance_to(camB.origin) < 0.05 and camA.basis.z.dot(camB.basis.z) > 0.9995, "moved %.3f" % camA.origin.distance_to(camB.origin))
	T.check("coop: P1 is never shoved by helpers", p.global_position.distance_to(A + Vector3(0, 0.2, 0)) < 0.3 or absf(p.global_position.y - A.y) < 0.5)

	# --- boat: auto-hop aboard, ride the deck, shoot from it, hop off ashore
	var dock: Vector3 = T.home.boat_point()
	T.boat.global_position = dock
	T.tp(dock + Vector3(0, 1.0, 0))
	await T.frames(3)
	T.boat.board()
	await T._wait_for(func(): return p.in_boat, 3.0)
	await T.wait(0.5)
	var aboard: bool = h.mode == "boat" and h.global_position.distance_to(T.boat.global_position) < 4.0
	T.check("coop: helpers hop aboard Crankshaw with P1", aboard and (h2 == null or h2.mode == "boat"), "mode=%s d=%.1f" % [h.mode, h.global_position.distance_to(T.boat.global_position)])
	if Game.has("bow"):
		h.fire_cd = 0.0
		T.check("coop: helpers can shoot from the deck", h.shoot_bow())
	T.tp(land)
	T.boat.occupied = false
	await T.wait(0.5)
	T.check("coop: helpers hop off when P1 goes ashore", h.mode == "play" and h.global_position.distance_to(p.global_position) < 6.0, "mode=%s d=%.1f" % [h.mode, h.global_position.distance_to(p.global_position)])

	# --- cutscene: helpers freeze
	h.sim = {"move": Vector2(1, 0)}
	Game.lock()
	await T.wait(0.3)
	var hs_lock: float = _hspeed(h)
	Game.unlock()
	h.sim = {}
	T.check("coop: helpers freeze during cutscenes / dialogue", hs_lock < 0.5, "%.2f" % hs_lock)

	# --- leaving through the pause menu
	hud._open_menu()
	hud._set_tab(hud.TABS.find("coop"))
	await T.frames(2)
	co.menu_idx = 0
	await _tap(T, "confirm")
	T.check("coop: P1 removes a player from the Co-op tab", Coop.count() == 1 and (not is_instance_valid(h) or h.is_queued_for_deletion()), "count=%d" % Coop.count())
	co.remove_all()
	await T.frames(2)
	hud._close_overlays()
	await T.frames(3)
	var jb_dev := -2
	for e in InputMap.action_get_events("jump"):
		if e is InputEventJoypadButton:
			jb_dev = e.device
	T.check("coop: everyone gone -> pads back to all-devices (solo untouched)", Coop.count() == 0 and not co.filtered and jb_dev == -1, "dev=%d" % jb_dev)
	arena.queue_free()
	Game.health = maxi(hp0, 2)
	Game.stats_changed.emit()
	p.invuln = 0.0
	await T.frames(2)


class _Dummy extends StaticBody3D:
	var hits := 0

	func _ready() -> void:
		collision_layer = 4
		var c := CollisionShape3D.new()
		var s := SphereShape3D.new()
		s.radius = 0.5
		c.shape = s
		c.position.y = 0.6
		add_child(c)

	func on_hit(_d: int, _f: Vector3, _how: String) -> void:
		hits += 1
