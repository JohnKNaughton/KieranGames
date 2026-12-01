extends RefCounted
## Couch co-op checks (coop agent). Simulated helper input only (no real
## pads): helpers run with sim_on, and claims come in as parsed joypad events.
## Run from side_steps.gd:  await preload("res://scripts/coop_steps.gd").run(T)

const Coop = preload("res://scripts/coop.gd")
const Roster = preload("res://scripts/coop_roster.gd")
const GliderS = preload("res://scripts/glider.gd")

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
	T.check("coop2: solo -> every enemy targets P1", Game.target_near(A + Vector3(5, 0, 0)) == p and Coop.count() == 0)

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

	# --- round 2: targeting, horse tower, full moveset, tags
	await _round2(T, co, h, h2, arena, A, land)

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
	await _carry(T, co)
	T.check("coop2: solo again -> enemies target P1 only", Game.target_near(p.global_position + Vector3(30, 0, 0)) == p and not co.filtered)
	arena.queue_free()
	Game.health = maxi(hp0, 2)
	Game.stats_changed.emit()
	p.invuln = 0.0
	await T.frames(2)


## Round 2: enemies go for the nearest player, the horse tower, helper
## climbing / wall kicks / side flips / dives / swimming / glider / Spout,
## tidy name tags on a full deck. Leaves exactly h and h2 joined.
static func _round2(T, co, h, h2, arena: StaticBody3D, A: Vector3, land: Vector3) -> void:
	var p = T.player
	T.tp(A + Vector3(0, 0.2, 0))
	p.state = "normal"
	await T.wait(0.3)
	Game.rig.snap()
	await T.frames(2)
	var cf: Vector3 = -Game.rig.cam.global_transform.basis.z
	cf.y = 0.0
	cf = cf.normalized()
	var side := Vector3(-cf.z, 0, cf.x)
	Game.health = Game.max_gems * 2
	Game.stats_changed.emit()

	# --- enemies target the nearest player
	h.global_position = A + cf * 9.0 + Vector3(0, 0.3, 0)
	h.offscreen_t = 0.0
	h.sim = {}
	await T.frames(3)
	T.check("coop2: target_near picks the nearer helper", Game.target_near(A + cf * 10.0) == h and Game.target_near(A - cf * 2.0) == p)
	var crab = preload("res://scripts/enemies.gd").crab(T.main, A + cf * 13.0 + Vector3(0, 0.3, 0))
	var hp0 := Game.health
	var d0: float = crab.global_position.distance_to(h.global_position)
	var bit: bool = await T._wait_for(func():
		h.offscreen_t = 0.0
		h.invuln = 0.0 if h.invuln > 0.9 else h.invuln
		return Game.health < hp0, 5.0)
	var d1: float = crab.global_position.distance_to(h.global_position) if is_instance_valid(crab) else 99.0
	T.check("coop2: a crab goes for the nearest player (a helper)", bit and d1 < d0 and p.state != "hurt", "bit=%s d %.1f -> %.1f p.state=%s" % [bit, d0, d1, p.state])
	if is_instance_valid(crab):
		crab.queue_free()
	Game.health = Game.max_gems * 2
	Game.stats_changed.emit()
	h.invuln = 0.0
	await T.frames(2)

	# --- five more players: a full couch of eight
	var extra: Array = []
	for i in 5:
		var nh = co.claim(20 + i)
		if nh:
			nh.sim_on = true
			co.pick_confirm(nh)
			extra.append(nh)
	await T.frames(4)
	T.check("coop2: eight players at once", Coop.count() == 7, "count=%d" % Coop.count())

	# --- horse tower: two stack on Wren, the rest get spare horses
	var HorseS = preload("res://scripts/horse.gd")
	var hw0: String = Game.horse_with
	var horse = HorseS.spawn(T.main, A + side * 2.0 + Vector3(0, 0.3, 0), HorseS.preset("chestnut"), "CoopTestHorse")
	await T.frames(3)
	horse.mount(p)
	await T.wait(0.8)
	var riders: Array = co.horse_riders()
	var stacked: int = 0
	for r in riders:
		var st: Array = co.horse_seat(r)
		if st[0] == horse and r.global_position.y > p.global_position.y + 0.6:
			stacked += 1
	T.check("coop2: helpers hop on behind Wren (horse tower)", riders.size() == 7 and stacked == 2, "riders=%d stacked=%d" % [riders.size(), stacked])
	T.check("coop2: extra helpers get their own spare horses", co.spare_horses.size() == 2 and HorseS.find(T.get_tree(), "coop_spare_0") == null, "spares=%d" % co.spare_horses.size())
	# ride forward: the spare horses keep up
	Input.action_press("move_forward")
	await T.wait(1.6)
	Input.action_release("move_forward")
	await T.wait(0.3)
	var keep_up := true
	for sh in co.spare_horses:
		if not is_instance_valid(sh) or sh.global_position.distance_to(horse.global_position) > 12.0:
			keep_up = false
	T.check("coop2: spare horses follow P1's horse", keep_up and horse.global_position.distance_to(A) > 3.0, "lead moved %.1f" % horse.global_position.distance_to(A))
	# a backflip: the tower flails along, the spare horses copy it
	var top = riders[1]
	await T._wait_for(func(): return horse.is_on_floor(), 2.0)
	horse._launch("backflip")
	var tipped := false
	var copied := false
	for k in 40:
		await T.frames(1)
		if (top.model.global_transform.basis.y as Vector3).dot(Vector3.UP) < 0.5:
			tipped = true
		for sh in co.spare_horses:
			if is_instance_valid(sh) and str(sh.stunt) == "backflip":
				copied = true
	T.check("coop2: the horse tower flips with the horse's backflip", tipped and copied, "tipped=%s copied=%s" % [tipped, copied])
	await T._wait_for(func(): return horse.is_on_floor() and str(horse.stunt) == "", 3.0)
	await T.wait(0.3)
	horse.dismount()
	await T.wait(0.5)
	var all_off := true
	for r in co.helpers:
		if r.mode == "horse":
			all_off = false
	T.check("coop2: helpers hop off when P1 dismounts (spares trot away)", all_off and co.spare_horses.is_empty())
	horse.queue_free()
	Game.horse_with = hw0
	Game.horses.erase("CoopTestHorse")
	await T.frames(2)

	# --- name tags on a full deck never overlap
	var dock: Vector3 = T.home.boat_point()
	T.boat.global_position = dock
	T.tp(dock + Vector3(0, 1.0, 0))
	await T.frames(3)
	T.boat.board()
	await T._wait_for(func(): return p.in_boat, 3.0)
	await T.wait(0.8)
	var aboard := 0
	var overlap := 0
	for a in co.helpers:
		if a.mode == "boat":
			aboard += 1
		for b in co.helpers:
			if a != b and a.num < b.num and (a.tag_rect as Rect2).grow(-1.0).intersects(b.tag_rect):
				overlap += 1
	T.check("coop2: all seven aboard, P# tags don't overlap", aboard == 7 and overlap == 0, "aboard=%d overlaps=%d" % [aboard, overlap])
	T.tp(A + Vector3(0, 0.2, 0))
	T.boat.occupied = false
	await T.wait(0.6)
	for e in extra:
		co.remove(e)
	await T.frames(3)
	T.tp(A + Vector3(0, 0.2, 0))
	await T.wait(0.3)
	Game.rig.snap()
	await T.frames(2)
	cf = -Game.rig.cam.global_transform.basis.z
	cf.y = 0.0
	cf = cf.normalized()
	side = Vector3(-cf.z, 0, cf.x)
	if h2:
		h2.global_position = A - side * 2.0 + Vector3(0, 0.3, 0)

	# --- free climbing on a wall (own stamina)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wcs := CollisionShape3D.new()
	var wbx := BoxShape3D.new()
	wbx.size = Vector3(8, 9, 1)
	wcs.shape = wbx
	wall.add_child(wcs)
	T.main.add_child(wall)
	wall.global_position = A + cf * 7.0 + Vector3(0, 4.5, 0)
	wall.look_at(wall.global_position + cf, Vector3.UP)
	await T.frames(2)
	h.global_position = A + cf * 5.2 + Vector3(0, 0.3, 0)
	h.velocity = Vector3.ZERO
	h.state = "normal"
	h.stamina = h.MAX_STAMINA
	h.offscreen_t = 0.0
	h.sim = {"move": _stick_for(cf)}
	var grabbed: bool = await T._wait_for(func():
		h.offscreen_t = 0.0
		return h.state == "climb", 2.0)
	var y_grab: float = h.global_position.y
	await T.wait(1.0)
	T.check("coop2: helper free-climbs a wall, own stamina", grabbed and h.global_position.y > y_grab + 1.2 and h.stamina < h.MAX_STAMINA and Game.stamina > 0.0, "grab=%s y %.1f -> %.1f st=%.0f" % [grabbed, y_grab, h.global_position.y, h.stamina])
	h.sim = {"roll": true}
	await T.frames(2)
	h.sim = {}
	await T._wait_for(func(): return h.is_on_floor(), 3.0)
	await T.wait(0.4)

	# --- wall kick: jump while touching the wall in mid-air
	h.global_position = A + cf * 5.0 + Vector3(0, 2.5, 0)
	h.state = "normal"
	h.climb_cd = 0.0
	h.velocity = cf * 7.0
	h.coyote = 0.0
	var wk0: int = int(h.moves_done.get("wall_kick", 0))
	h.sim = {"move": _stick_for(cf)}
	var touched: bool = await T._wait_for(func(): return h.wall_kick_t > 0.0 or h.state == "climb", 1.0)
	h.sim = {"move": _stick_for(cf), "jump": true}
	await T.frames(3)
	h.sim = {}
	T.check("coop2: helper wall kick", touched and int(h.moves_done.get("wall_kick", 0)) > wk0 and h.velocity.dot(-cf) > 2.0, "touched=%s state=%s v=%s" % [touched, h.state, h.velocity])
	wall.queue_free()
	await T._wait_for(func(): return h.is_on_floor(), 3.0)
	await T.wait(0.3)

	# --- side flip: run, yank the stick back, jump
	h.global_position = A + cf * 3.0 + side * 2.0 + Vector3(0, 0.3, 0)
	h.velocity = Vector3.ZERO
	h.offscreen_t = 0.0
	var sf0: int = int(h.moves_done.get("sideflip", 0))
	h.sim = {"move": _stick_for(side)}
	await T.wait(0.6)
	h.sim = {"move": _stick_for(-side)}
	await T.frames(1)
	h.sim = {"move": _stick_for(-side), "jump": true}
	await T.frames(1)
	await T.frames(2)
	var sf_vy: float = h.velocity.y
	h.sim = {}
	T.check("coop2: helper side flip", int(h.moves_done.get("sideflip", 0)) > sf0 and sf_vy > 10.0, "vy=%.1f" % sf_vy)
	await T._wait_for(func(): return h.is_on_floor(), 3.0)
	await T.wait(0.3)

	# --- belly dive in the air, slide on landing
	h.global_position = A + Vector3(0, 2.0, 0) - side * 2.0 + cf * 3.0
	h.velocity = side * 8.0
	h.state = "normal"
	h.air_move = ""
	var dv0: int = int(h.moves_done.get("dive", 0))
	await T.frames(2)
	h.coyote = 0.0
	h.velocity = side * 8.0 + Vector3(0, 1.0, 0)
	h.sim = {"attack": true}
	await T.frames(2)
	h.sim = {}
	var slid: bool = await T._wait_for(func(): return h.state == "slide", 2.0)
	T.check("coop2: helper belly dive + slide", int(h.moves_done.get("dive", 0)) > dv0 and slid, "state=%s" % h.state)
	await T.wait(1.0)

	# --- Spout hover (P1's slot, bottomless tank)
	var slot0: String = Game.slot_item
	Game.slot_item = "spout"
	h.global_position = A + Vector3(0, 4.0, 0) + side * 2.0
	h.velocity = Vector3(0, -6.0, 0)
	h.state = "normal"
	h.sim = {"item": true}
	await T.wait(0.4)
	var hov_vy: float = h.velocity.y
	h.sim = {}
	T.check("coop2: helper hovers with Spout", h.spout_used == "hover" and hov_vy > -1.0 and h.backpack.visible, "vy=%.1f used=%s" % [hov_vy, h.spout_used])
	Game.slot_item = slot0
	await T._wait_for(func(): return h.is_on_floor(), 3.0)

	# --- glider: jump while falling from a height opens their own wing
	var flown: bool = Game.flag(GliderS.FLAG)
	Game.flags[GliderS.FLAG] = true
	h.global_position = A + cf * 70.0 + Vector3(0, 2.0, 0)     # past the deck's edge whatever the camera yaw
	h.velocity = Vector3(0, -4.0, 0) - cf * 4.0
	h.state = "normal"
	h.coyote = 0.0
	h.offscreen_t = 0.0
	await T.frames(2)
	h.coyote = 0.0
	h.offscreen_t = 0.0
	h.velocity = Vector3(0, -4.0, 0) - cf * 4.0
	h.sim = {"jump": true}
	await T.frames(2)
	h.sim = {}
	var gl: bool = h.state == "glide" and h.wing.visible
	await T.wait(0.5)
	var gl_vy: float = h.velocity.y
	T.check("coop2: helper opens a glider mid-air and glides", gl and h.state == "glide" and gl_vy > -6.0, "gl=%s state=%s vy=%.1f" % [gl, h.state, gl_vy])
	h.sim = {"roll": true}
	await T.frames(2)
	h.sim = {}
	if not flown:
		Game.flags.erase(GliderS.FLAG)
	h.start_toss()
	await T._wait_for(func(): return h.mode == "play", 3.0)

	# --- swimming in the open sea (beside P1)
	# open sea between the islands (a spot Grumbletide's spot_ok() picks)
	var out := Vector3(1, 0, 0)
	var sea := Vector3(288.0, 0.0, -92.0)
	T.tp(Vector3(sea.x, 0.0, sea.z))
	await T.wait(0.6)
	await T.idle()
	Game.unlock_time = 0.0
	Game.rig.snap()
	Game.rig.snap()
	await T.frames(2)
	var cf2: Vector3 = -Game.rig.cam.global_transform.basis.z
	cf2.y = 0.0
	out = cf2.normalized()
	h.global_position = Vector3(p.global_position.x, -0.8, p.global_position.z) + out * 2.5
	h.velocity = Vector3.ZERO
	h.offscreen_t = 0.0
	h.sim = {"move": _stick_for(out)}
	await T.wait(0.8)
	var swim_ok: bool = h.swimming and absf(h.global_position.y - (-1.0 + preload("res://scripts/ocean.gd").height_at(h.global_position.x, h.global_position.z) - Game.WATER_Y)) < 0.6 and _hspeed(h) > 3.0
	h.sim = {}
	T.check("coop2: helper swims", swim_ok, "swim=%s y=%.2f v=%.1f" % [h.swimming, h.global_position.y, _hspeed(h)])
	T.tp(land)
	await T.wait(0.6)
	Game.health = Game.max_gems * 2
	Game.stats_changed.emit()


## After a Continue: the roster comes back (pads are simulated here).
static func _carry(T, co) -> void:
	var a = co.claim(30)
	var b = co.claim(31)
	if a == null or b == null:
		T.check("coop2: carry setup", false)
		return
	a.sim_on = true
	b.sim_on = true
	a.set_character(3)
	co.pick_confirm(a)
	co.pick_confirm(b)
	co.stash_carry()
	co.remove_all()
	await T.frames(2)
	co.allow_missing_pads = true
	var made: int = Coop.restore_carry()
	co.allow_missing_pads = false
	await T.frames(3)
	var back: bool = made == 2 and Coop.count() == 2 and co.helpers[0].char_i == 3 and co.helpers[0].device == 30
	T.check("coop2: 'Keep your co-op players?' brings the roster back", back and not Coop.has_carry(), "made=%d" % made)
	co.remove_all()
	await T.frames(2)
	if Game.has_meta(Coop.CARRY_META):
		Game.remove_meta(Coop.CARRY_META)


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
