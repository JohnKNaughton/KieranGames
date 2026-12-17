extends RefCounted
## BIOSLOP RIDES tests (bs_test harness: static func run(t)) + the ride
## lineup used by scenes/bs_ride_lineup.tscn for screenshots:
##   Godot --audio-driver Dummy --path <dev> res://scenes/bs_ride_lineup.tscn -- --rideshot=<dir> [--only=<kind>]

const Vehicles = preload("res://scripts/bs_vehicles.gd")
const Toon = preload("res://scripts/toon.gd")


## A stand-in rider: enough of bs_player's surface for boarding tests.
class FakeRider:
	extends Node3D
	var slot := 0
	var team := 0
	var alive := true
	var in_vehicle = null
	var inp: Dictionary = {}
	var facing := 1
	var aim := Vector2(1, 0)
	var weapon := "pistol"
	var ammo := 0
	var ejected := 0
	var velocity := Vector3.ZERO

	func enter_vehicle(v) -> void:
		in_vehicle = v
		if v.has_method("seat_of") and v.seat_of(self) < 0:
			v.board(self)

	func exit_vehicle(eject: bool = false) -> void:
		var v = in_vehicle
		in_vehicle = null
		if eject:
			ejected += 1
			position.y += 3.0
		if v != null and is_instance_valid(v) and v.seat_of(self) >= 0:
			v.unboard(self, eject)

	func bs_box() -> Rect2:
		return Rect2(global_position.x - 0.4, global_position.y, 0.8, 1.7)


## A stand-in slop for bite / chomp tests.
class FakeFoe:
	extends Node3D
	var team := 1
	var alive := true
	var hp := 100.0
	var hits := 0

	func _ready() -> void:
		add_to_group("bs_hittable")

	func bs_box() -> Rect2:
		return Rect2(global_position.x - 0.5, global_position.y, 1.0, 1.6)

	func bs_hit(dmg: float, _at: Vector3, _k: String, _from) -> void:
		hits += 1
		hp -= dmg


static func _foe(parent: Node, at: Vector3) -> Node3D:
	var f := FakeFoe.new()
	parent.add_child(f)
	f.global_position = at
	return f


static func _fake(parent: Node, slot: int) -> Node3D:
	var f := FakeRider.new()
	f.slot = slot
	f.name = "FakeRider%d" % slot
	parent.add_child(f)
	var cols := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]
	Toon.capsule(f, 0.32, 1.6, cols[slot % 4], Vector3(0, 0.8, 0))
	Toon.ball(f, 0.3, Color(1.0, 0.85, 0.7), Vector3(0, 1.55, 0.05))
	return f


# ================================================================ tests

static func run(t) -> void:
	var main: Node = t.main
	if t.has_method("start"):
		await t.start(2, "easy", 0)
		await _real(t)
		await _toys(t)
		await t.start(2, "easy", 0)   # _toys walks the squad down the level: fresh run for the rest
		await _mods(t)
		await _snacks(t)
		await _flair(t)
		await _callin(t)
		await _hud_rides(t)
		await _box_covers_mesh(t)
		await _spread(t)
		await _in_front(t)
		await _desert(t)
	var parent: Node = null
	if main != null:
		var ms = main.get("mission")
		parent = ms if ms != null and is_instance_valid(ms) else main
	if parent == null:
		t.ok(false, "rides: no bs_main / mission to spawn into")
		return
	var base := Vector3(0, 0, 0)
	var sp = main.get("mission").get("spawn") if main.get("mission") != null else null
	if sp is Vector3:
		base = sp
	var gy := base.y
	var m = main.get("mission")
	if m != null and m.has_method("ground_y"):
		gy = float(m.ground_y(base.x + 6.0))
	if main.has_method("screen_rect"):
		var sr: Rect2 = main.screen_rect()
		base.x = sr.position.x + sr.size.x * 0.4
		if m != null and m.has_method("ground_y"):
			gy = float(m.ground_y(base.x + 6.0))
	for kind in Vehicles.ORDER:
		await _one(t, main, parent, String(kind), Vector3(base.x + 6.0, gy + 2.0, 0))
	if m != null and m.has_method("add_medium") and m.get("media") is Array:
		await _media(t, m, parent, Vector3(base.x + 6.0, gy, 0))


## Medium physics: the sub swims in water and flops on land; the buggy jumps
## higher in lowgrav.
static func _media(t, m: Node, parent: Node, at: Vector3) -> void:
	m.add_medium("water", Rect2(at.x - 20.0, at.y - 5.0, 40.0, 30.0))
	var v: Node3D = Vehicles.spawn("bubble_sub", at + Vector3(0, 8.0, 0), parent)
	var r: Node3D = _fake(parent, 0)
	r.global_position = v.global_position
	v.board(r)
	await t.wait_phys(5)
	t.ok(v.medium == "water", "bubble_sub knows it is in water")
	var y0 := v.global_position.y
	await t.wait_phys(30)
	t.ok(absf(v.global_position.y - y0) < 1.0, "bubble_sub hovers in water (no sinking)")
	r.inp = {"move": Vector2(0, -1)}
	await t.wait_phys(30)
	t.ok(v.global_position.y < y0 - 1.0 or v.is_on_floor(), "bubble_sub dives (%.2f -> %.2f)" % [y0, v.global_position.y])
	r.inp = {"move": Vector2(0.7, 0.7)}
	await t.wait_phys(50)
	r.inp = {}
	t.ok(v.velocity.y > 0.5 or v.global_position.y > y0 - 0.5, "bubble_sub swims up diagonally")
	(m.media as Array).pop_back()
	await t.wait_phys(5)
	t.ok(v.medium != "water", "bubble_sub out of water")
	v.unboard(r)
	v.queue_free()
	r.queue_free()
	# lowgrav buggy hangs in the air longer
	var air_t := await _jump_frames(t, parent, at, "")
	m.add_medium("lowgrav", Rect2(at.x - 20.0, at.y - 5.0, 40.0, 60.0))
	var low_t := await _jump_frames(t, parent, at, "lowgrav")
	(m.media as Array).pop_back()
	t.ok(low_t > air_t * 1.5, "moon_buggy floats longer in lowgrav (%d vs %d frames)" % [low_t, air_t])


static func _jump_frames(t, parent: Node, at: Vector3, _md: String) -> int:
	var v: Node3D = Vehicles.spawn("moon_buggy", at + Vector3(0, 1.0, 0), parent)
	var r: Node3D = _fake(parent, 0)
	r.global_position = v.global_position
	v.board(r)
	await t.wait_until(func(): return v.is_on_floor(), 120)
	r.inp = {"jump_p": true, "jump": true}
	await t.wait_phys(1)
	r.inp = {"jump": true}
	await t.wait_phys(3)
	var n := 3
	while not v.is_on_floor() and n < 600:
		await t.wait_phys(1)
		n += 1
	r.inp = {}
	v.unboard(r)
	v.queue_free()
	r.queue_free()
	await t.wait_phys(2)
	return n


static func _gone(id: int) -> bool:
	var o = instance_from_id(id)
	return o == null or not is_instance_valid(o) or o.get("alive") == false


static func _one(t, _main: Node, parent: Node, kind: String, at: Vector3) -> void:
	var v: Node3D = Vehicles.spawn(kind, at, parent)
	t.ok(v != null and is_instance_valid(v), "%s spawns" % kind)
	if v == null:
		return
	t.ok(v.is_in_group("bs_vehicle") and v.is_in_group("bs_hittable"), "%s joins groups" % kind)
	t.ok(v.team == -1 and v.max_hp > 0.0 and v.hp == v.max_hp, "%s empty: team -1, full hp" % kind)
	await t.wait_phys(20)
	# board
	var r: Node3D = _fake(parent, 0)
	r.global_position = v.global_position
	t.ok(v.can_board(r), "%s can_board" % kind)
	v.board(r)
	t.ok(r.in_vehicle == v and v.seat_of(r) == 0 and v.team == 0, "%s boarded: driver seat, team 0" % kind)
	t.ok(not v.can_board(r), "%s no double boarding" % kind)
	# extra seats
	var extras: Array = []
	for i in range(1, v.seats):
		var e: Node3D = _fake(parent, i)
		e.global_position = v.global_position
		v.board(e)
		extras.append(e)
	t.ok(v.free_seat() == -1, "%s all %d seats fill" % [kind, v.seats])
	if v.seats > 1:
		var spare: Node3D = _fake(parent, 3)
		t.ok(not v.can_board(spare), "%s full ride refuses" % kind)
		spare.queue_free()
	# drive
	var x0 := v.global_position.x
	var y0 := v.global_position.y
	r.inp = {"move": Vector2(1, 0)}
	await t.wait_phys(40)
	t.ok(v.global_position.x > x0 + 1.0 or v.is_on_wall(), "%s drives right (%.2f -> %.2f, wall %s)" % [kind, x0, v.global_position.x, v.is_on_wall()])
	t.ok(absf(r.global_position.x - v.global_position.x) < 3.0, "%s rider follows the seat" % kind)
	r.inp = {"move": Vector2(-1, 0)}
	await t.wait_phys(25)
	t.ok(v.facing == -1, "%s turns around" % kind)
	r.inp = {}
	if v.can_fly or v.can_swim:
		var yy := v.global_position.y
		r.inp = {"move": Vector2(0, 1)}
		await t.wait_phys(20)
		r.inp = {}
		t.ok(v.can_swim and v.medium != "water" or v.global_position.y > yy + 0.3, "%s rises when steered up" % kind)
	else:
		var fl: bool = await t.wait_until(func(): return v.is_on_floor(), 120)
		var yy := v.global_position.y
		r.inp = {"jump_p": true, "jump": true}
		await t.wait_phys(1)
		r.inp = {"jump": true}
		var ceil: bool = v.is_on_ceiling()
		var vmax: float = v.velocity.y
		for i in 8:
			await t.wait_phys(1)
			ceil = ceil or v.is_on_ceiling()
			vmax = maxf(vmax, v.velocity.y)
		# a low platform overhead can bonk the jump: the take-off still counts
		t.ok(v.global_position.y > yy + 0.5 or ceil or vmax > 4.0, "%s jumps (floor %s, y %.2f -> %.2f, vy %.2f, scr %s)" % [kind, fl, yy, v.global_position.y, v.velocity.y, str(t.main.screen_rect())])
		r.inp = {}
	# fire
	var f0: int = v.fired
	r.inp = {"fire": true, "fire_p": true}
	await t.wait_phys(1)
	r.inp = {"fire": true}
	await t.wait_phys(20)
	r.inp = {}
	t.ok(v.fired > f0, "%s driver fires (%d shots)" % [kind, v.fired - f0])
	f0 = v.fired
	r.inp = {"bomb_p": true}
	await t.wait_phys(1)
	r.inp = {}
	await t.wait_phys(2)
	t.ok(v.fired > f0 or kind in ["slop_camel", "old_mouthy"], "%s ○ special fires" % kind)
	for e in extras:
		f0 = v.fired
		e.inp = {"fire": true, "fire_p": true, "move": Vector2(0, 1)}
		await t.wait_phys(25)
		e.inp = {}
		t.ok(v.fired > f0, "%s gunner seat %d fires" % [kind, v.seat_of(e)])
	# hits: heroes can't hurt it, slop can
	var foe := Node.new()
	foe.set_meta("x", 1)
	var hp0: float = v.hp
	v.bs_hit(2.0, v.global_position, "pistol", r)
	t.ok(v.hp == hp0, "%s ignores friendly fire" % kind)
	v.bs_hit(2.0, v.global_position, "enemy_shot", null)
	t.ok(v.hp < hp0, "%s takes slop damage" % kind)
	foe.free()
	t.ok(v.bs_box().size.x > 0.5, "%s hittable while occupied" % kind)
	# unboard
	v.unboard(r)
	t.ok(r.in_vehicle == null and v.seat_of(r) < 0, "%s unboard frees the rider" % kind)
	if extras.size() > 0:
		t.ok(v.driver() == extras[0], "%s gunner slides into the driver seat" % kind)
		r.global_position = v.global_position
		v.board(r)
	else:
		t.ok(v.team == -1 and v.bs_box().size.x == 0.0, "%s empty again: team -1, not a target" % kind)
		v.board(r)
	# destruction: flash -> eject (pop-up) -> explode
	var riders: Array = [r] + extras
	v.bs_hit(v.max_hp * 10.0, v.global_position, "enemy_shot", null)
	t.ok(v.state == "dying", "%s 0 hp starts dying" % kind)
	var vid := v.get_instance_id()
	var gone: bool = await t.wait_until(func(): return _gone(vid), 120)
	t.ok(gone, "%s explodes" % kind)
	var all_out := true
	for e in riders:
		if e.in_vehicle != null or e.ejected < 1:
			all_out = false
	t.ok(all_out, "%s ejected everyone with the pop-up" % kind)
	for e in riders:
		e.queue_free()
	await t.wait_phys(2)
	# kamikaze: hold ○ + ✕
	var v2: Node3D = Vehicles.spawn(kind, at, parent)
	var vid0 := v2.get_instance_id()
	await t.wait_phys(10)
	var k: Node3D = _fake(parent, 0)
	k.global_position = v2.global_position
	v2.board(k)
	k.inp = {"bomb": true, "bomb_p": true, "jump": true, "jump_p": true}
	await t.wait_phys(1)
	k.inp = {"bomb": true, "jump": true}
	await t.wait_phys(30)
	k.inp = {}
	if kind == "old_mouthy":
		# QA6 F-3: the worm never kamikazes (it chomps "NOT TODAY!"); the driver stays on
		t.ok(not _gone(vid0) and v2.driver() == k and int(v2.refusals) >= 1, "%s refuses the ○+✕ kamikaze" % kind)
		v2.queue_free()
	else:
		t.ok(_gone(vid0) or String(instance_from_id(vid0).get("state")) == "ram", "%s ○+✕ kamikaze launches" % kind)
		t.ok(k.in_vehicle == null and k.ejected >= 1, "%s kamikaze ejects the driver" % kind)
		var boomed: bool = await t.wait_until(func(): return _gone(vid0), 240)
		t.ok(boomed, "%s kamikaze explodes" % kind)
	k.queue_free()
	await t.wait_phys(2)


## Real bs_player bodies (virtual pads): △ boards, drive, shoot, share, leave,
## kamikaze, destruction ejects with invuln. Also the per-ride screenshots.
static func _real(t) -> void:
	var main: Node = t.main
	var p0: Node3D = t.player(0)
	var p1: Node3D = t.player(1)
	if p0 == null or p1 == null or main.get("mission") == null:
		t.ok(false, "rides: t.start gave two players and a mission")
		return
	var ms: Node = main.mission
	var x: float = p0.global_position.x + 4.0
	var gy: float = float(ms.ground_y(x)) if ms.has_method("ground_y") else 0.0
	var v: Node3D = Vehicles.spawn("slop_tank", Vector3(x, gy + 1.0, 0))
	t.ok(v != null and v.get_parent() == ms, "real: Vehicles.spawn parents to the mission")
	await t.wait_until(func(): return v.is_on_floor(), 120)
	t.put(0, Vector3(x - 1.0, gy + 0.2, 0))
	await t.wait_phys(40)
	var cue := v.get_node_or_null("HopCue") as Label3D
	t.ok(cue != null and cue.visible, "real: a '△ HOP IN' cue shows when a hero is close")
	await t.shot("rides_cue")
	t.press(0, "act", 2)
	var ok_in: bool = await t.wait_until(func(): return p0.in_vehicle == v, 30)
	t.ok(ok_in and v.driver() == p0, "real: △ next to the tank hops in as driver")
	await t.wait_phys(6)
	t.ok(p0.in_vehicle == v, "real: the boarding △ doesn't hop straight back out")
	t.put(1, Vector3(x + 1.0, gy + 0.2, 0))
	await t.wait_phys(3)
	t.press(1, "act", 2)
	await t.wait_until(func(): return p1.in_vehicle == v, 30)
	t.ok(v.seat_of(p1) == 1, "real: P2 shares the tank as top gunner")
	var x0: float = v.global_position.x
	t.hold(0, "right", true)
	await t.wait_phys(30)
	t.hold(0, "right", false)
	t.ok(v.global_position.x > x0 + 1.0, "real: driving with the stick moves the tank")
	t.ok(absf(p0.global_position.x - v.global_position.x) < 2.5, "real: the driver rides along")
	var f0: int = v.fired
	var bl = main.get("bullets")
	t.hold(0, "fire", true)
	t.hold(1, "fire", true)
	await t.wait_phys(12)
	t.hold(0, "fire", false)
	t.hold(1, "fire", false)
	t.ok(v.fired >= f0 + 4, "real: driver + gunner shoot (%d)" % (v.fired - f0))
	if bl != null and bl.has_method("count"):
		t.ok(int(bl.count()) > 0, "real: ride bullets are live in bs_bullets")
	await t.shot("rides_real_tank")
	t.press(0, "act", 2)
	await t.wait_until(func(): return p0.in_vehicle == null, 30)
	await t.wait_phys(6)
	t.ok(p0.in_vehicle == null and v.driver() == p1, "real: △ leaves; P2 slides into the driver seat")
	t.put(0, v.global_position + Vector3(-1.0, 0.2, 0))
	await t.wait_phys(2)
	t.press(0, "act", 2)
	await t.wait_until(func(): return p0.in_vehicle == v, 30)
	# kamikaze by the (new) driver P2: hold ○ + ✕
	t.hold(1, "bomb", true)
	t.hold(1, "jump", true)
	var vid := v.get_instance_id()
	var launched: bool = await t.wait_until(func(): return _gone(vid) or String(instance_from_id(vid).get("state")) == "ram", 60)
	t.hold(1, "bomb", false)
	t.hold(1, "jump", false)
	t.ok(launched, "real: hold ○+✕ launches the kamikaze")
	t.ok(p0.in_vehicle == null and p1.in_vehicle == null, "real: kamikaze ejects both riders")
	t.ok(float(p1.invuln) > 0.5, "real: ejected riders get invuln")
	var boomed: bool = await t.wait_until(func(): return _gone(vid), 240)
	t.ok(boomed, "real: the empty tank explodes")
	await t.wait_phys(30)
	# destruction while occupied
	x = p0.global_position.x + 3.0
	gy = float(ms.ground_y(x)) if ms.has_method("ground_y") else gy
	var v2: Node3D = Vehicles.spawn("moon_buggy", Vector3(x, gy + 1.0, 0))
	await t.wait_until(func(): return v2.is_on_floor(), 120)
	v2.board(p0)
	v2.board(p1)
	t.ok(p0.in_vehicle == v2 and p1.in_vehicle == v2, "real: board() seats real players")
	t.ok(p0.bs_box().size.x >= 0.0 and v2.team == 0, "real: occupied ride is team 0")
	var hp0: float = float(p0.hp)
	v2.bs_hit(999.0, v2.global_position, "enemy_shot", null)
	var vid2 := v2.get_instance_id()
	var gone2: bool = await t.wait_until(func(): return _gone(vid2), 120)
	t.ok(gone2, "real: 0 hp -> flash -> explode")
	t.ok(p0.in_vehicle == null and p1.in_vehicle == null and float(p0.invuln) > 0.5, "real: everyone popped out with invuln")
	t.ok(float(p0.hp) == hp0 and bool(p0.alive), "real: riders unhurt by their own ride's blast")
	await t.wait_phys(20)
	# a photo of every ride with real heroes aboard
	if t.shooting:
		for kind in Vehicles.ORDER:
			x = p0.global_position.x + 3.0
			gy = float(ms.ground_y(x)) if ms.has_method("ground_y") else gy
			var r: Node3D = Vehicles.spawn(String(kind), Vector3(x, gy + 1.5, 0))
			await t.wait_phys(30)
			r.board(p0)
			if r.seats > 1:
				r.board(p1)
			await t.wait_phys(20)
			await t.shot("rides_" + String(kind))
			r.eject_all()
			r.queue_free()
			await t.wait_phys(40)
		x = p0.global_position.x + 3.0
		gy = float(ms.ground_y(x)) if ms.has_method("ground_y") else gy
		var rc: Node3D = Vehicles.spawn("slop_camel", Vector3(x, gy + 1.5, 0))
		await t.wait_phys(30)
		t.put(0, rc.global_position + Vector3(-2.0, 0.3, 0))
		await t.wait_phys(20)
		await t.shot("rides_cue_camel")
		rc.queue_free()


# ================================================================ round 2: toys, mods, snacks, call-ins, flourishes

const Play = preload("res://scripts/bs_play.gd")
const Kit = preload("res://scripts/bs_kit.gd")


## A FakeRider-driven ride dropped at `at`; returns [ride, rider].
static func _ride(parent: Node, kind: String, at: Vector3) -> Array:
	var v: Node3D = Vehicles.spawn(kind, at, parent)
	var r: Node3D = _fake(parent, 0)
	r.global_position = v.global_position
	v.board(r)
	return [v, r]


static func _drop(pair: Array) -> void:
	var v: Node3D = pair[0]
	var r: Node3D = pair[1]
	if is_instance_valid(v):
		if is_instance_valid(r) and v.seat_of(r) >= 0:
			v.unboard(r)
		v.queue_free()
	if is_instance_valid(r):
		r.queue_free()


static func _why(v: Node3D) -> String:
	var s := "y %.2f floor %s mask2 %s" % [v.global_position.y, v.is_on_floor(), v.get_collision_mask_value(2)]
	for i in v.get_slide_collision_count():
		var c = v.get_slide_collision(i).get_collider()
		if c is Node:
			s += " on %s layer %d at %s x %.1f" % [str((c as Node).name), int(c.get("collision_layer")), str((c as Node3D).global_position) if c is Node3D else "?", v.global_position.x]
			for ch in (c as Node).get_children():
				if ch is CollisionShape3D and (ch as CollisionShape3D).shape != null:
					s += " shape %s @ %s" % [(ch as CollisionShape3D).shape.get_class(), str((ch as Node3D).global_position)]
					if (ch as CollisionShape3D).shape is BoxShape3D:
						s += " size %s" % str(((ch as CollisionShape3D).shape as BoxShape3D).size)
	return s


static func _ray_y(ms: Node, x: float, from_y: float, mask: int) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, from_y, 0), Vector3(x, from_y - 40.0, 0), mask)
	var hit: Dictionary = ms.get_viewport().find_world_3d().direct_space_state.intersect_ray(q)
	return float((hit["position"] as Vector3).y) if not hit.is_empty() else -1.0e9


## A flat open patch for toy tests, found by looking (never assumed from the squad's
## start): solid flat floor across x±6 sampled every 0.5 m, no level platforms (layer 2)
## overhead, and no crates / signs / props (any static body) in the box above the floor.
## Searches outward from x0 both ways (up to ~90 m), then falls back to x0. The caller
## frames the patch with the camera, so it needn't be near the squad.
static func _open_x(ms: Node, x0: float, ref_y: float) -> float:
	if not ms.is_inside_tree():
		return x0
	for k in 240:
		var x := x0 + (k / 2) * 0.75 * (1.0 if k % 2 == 0 else -1.0)
		if _patch_clear(ms, x, ref_y):
			return x
	return x0


static func _patch_clear(ms: Node, x: float, ref_y: float) -> bool:
	var g0 := _ray_y(ms, x, ref_y + 14.0, 1)
	if g0 < -1.0e8:
		return false
	var dx := -6.5
	while dx <= 6.51:
		var g1 := _ray_y(ms, x + dx, ref_y + 14.0, 1)
		var g3 := _ray_y(ms, x + dx, ref_y + 14.0, 3)
		if absf(g1 - g0) > 0.3 or absf(g3 - g1) > 0.2:
			return false
		dx += 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(13.0, 9.0, 3.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis(), Vector3(x, g0 + 0.25 + 4.5, 0))
	q.collision_mask = 3
	q.collide_with_areas = false
	for h in ms.get_viewport().find_world_3d().direct_space_state.intersect_shape(q, 16):
		var c = h.get("collider")
		if c is StaticBody3D or c is RigidBody3D or c is AnimatableBody3D:
			return false
	return true


## Rides are kept on screen: frame the patch at x with the camera (whatever the squad's
## start) and stand the squad just left of it, out of the way.
static func _frame_patch(t, ms: Node, x: float, gy: float) -> void:
	var main: Node = t.main
	var cam = main.get("cam")
	if cam != null and cam.has_method("snap_lock"):
		cam.snap_lock(x - 15.0, x + 15.0)
	var squad: Array = main.get("players") if main.get("players") != null else []
	for i in squad.size():
		var hx := x - 11.0 - i * 0.7
		t.put(i, Vector3(hx, _gy(ms, hx, gy) + 0.6, 0))
	await t.wait_phys(30)


## The real solid floor under x (a down ray on layer 1; the mission's ground_y()
## doesn't know about steps / blocks), falling back to ground_y().
static func _gy(ms: Node, x: float, dflt: float) -> float:
	var g := float(ms.ground_y(x)) if ms.has_method("ground_y") else dflt
	if ms.is_inside_tree():
		var y := _ray_y(ms, x, maxf(g, dflt) + 12.0, 1)
		if y > -1.0e8:
			return y
	return g


## Every ride's screen-clamp half-width (bs_vehicle._clamp_screen: box_size or the measured
## mesh, whichever is wider) covers its own mesh sideways in both facings, so the mesh never
## leaves the screen edge (the M5 moon buggy was cut off at the left).
static func _box_covers_mesh(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	if ms == null or p0 == null or not main.has_method("screen_rect"):
		return
	# every ride, ridden and pushed into each screen edge: the clamp keeps the WHOLE mesh in
	for kind in Vehicles.KINDS.keys():
		var bad := ""
		for side in [-1, 1]:
			var sr: Rect2 = main.screen_rect()
			var ex: float = minf(sr.position.x, sr.end.x) if side < 0 else maxf(sr.position.x, sr.end.x)
			var pr := _ride(ms, String(kind), Vector3(ex, _gy(ms, ex - side * 3.0, p0.global_position.y) + 1.5, 0))
			var v: Node3D = pr[0]
			pr[1].inp = {"move": Vector2(side, 0)}
			await t.wait_phys(40)
			pr[1].inp = {}
			await t.wait_phys(10)
			var lo := 1.0e9
			var hi := -1.0e9
			for mi in v.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.is_visible_in_tree() and m.mesh != null and not (m.get_parent() is Label3D):
					var ab: AABB = m.global_transform * m.get_aabb()
					lo = minf(lo, ab.position.x)
					hi = maxf(hi, ab.end.x)
			var r2: Rect2 = main.screen_rect()
			var out := (minf(r2.position.x, r2.end.x) - lo) if side < 0 else (hi - maxf(r2.position.x, r2.end.x))
			if out > 0.1:
				bad += " %s edge %.2f m off" % ["left" if side < 0 else "right", out]
			_drop(pr)
			await t.wait_phys(3)
		t.ok(bad == "", "box: %s stays fully on screen at both screen edges%s" % [kind, bad])


## Same-kind rides dropped on one spot spread apart with a soft nudge (no stacking), never
## launch each other upward, and a driven ride still rolls straight through a parked one.
static func _spread(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	if ms == null or p0 == null:
		return
	var x: float = _open_x(ms, p0.global_position.x + 5.0, p0.global_position.y)
	var gy := _gy(ms, x, p0.global_position.y)
	await _frame_patch(t, ms, x, gy)
	for kind in ["bubble_sub", "jet_pod", "moon_buggy"]:
		var vs: Array = []
		var n := 4 if kind == "bubble_sub" else 2
		for i in n:
			vs.append(Vehicles.spawn(kind, Vector3(x, gy + 0.3, 0), ms))
		var y0: Array = []
		await t.wait_phys(10)
		for v in vs:
			y0.append((v as Node3D).global_position.y)
		var top := -1.0e9
		for f in 150:
			await t.wait_phys(1)
			for v in vs:
				top = maxf(top, (v as Node3D).global_position.y - gy)
		var xs: Array = []
		for v in vs:
			xs.append((v as Node3D).global_position.x)
		xs.sort()
		var gap := 1.0e9
		for i in xs.size() - 1:
			gap = minf(gap, float(xs[i + 1]) - float(xs[i]))
		var bw: float = (vs[0].box_size as Vector2).x
		t.ok(gap > bw * 0.6, "spread: %d %s on one spot drift apart (closest %.2f m, box %.1f)" % [n, kind, gap, bw])
		var cap: float = 4.0 if kind == "jet_pod" else float(vs[0].box_size.y) + 1.0
		t.ok(top < cap, "spread: no %s is launched (highest +%.2f m)" % [kind, top])
		if kind == "bubble_sub":
			await t.shot("rides_spread_subs")
		for v in vs:
			v.queue_free()
		await t.wait_phys(3)
	# a driven buggy rolls through a parked one (soft nudge, not a wall)
	var parked: Node3D = Vehicles.spawn("moon_buggy", Vector3(x + 2.0, gy + 0.3, 0), ms)
	var pr := _ride(ms, "moon_buggy", Vector3(x - 4.0, gy + 0.5, 0))
	await t.wait_phys(10)
	pr[1].inp = {"move": Vector2(1, 0)}
	var passed: bool = await t.wait_until(func(): return pr[0].global_position.x > parked.global_position.x + 1.0, 240)
	pr[1].inp = {}
	t.ok(passed, "spread: a driven buggy rolls past a parked one (x %.1f vs %.1f)" % [pr[0].global_position.x, parked.global_position.x])
	_drop(pr)
	parked.queue_free()
	await t.wait_phys(3)
	# underwater: an EMPTY sub settles to the bottom (not up into the HUD band), a ridden one holds depth
	if ms.has_method("add_medium") and ms.get("media") is Array:
		ms.add_medium("water", Rect2(x - 20.0, gy - 5.0, 40.0, 40.0))
		var empty: Node3D = Vehicles.spawn("bubble_sub", Vector3(x + 3.0, gy + 7.0, 0), ms)
		var rp := _ride(ms, "bubble_sub", Vector3(x - 3.0, gy + 5.0, 0))
		await t.wait_phys(20)
		var ry: float = rp[0].global_position.y
		var hi := -1.0e9
		for f in 480:
			await t.wait_phys(1)
			hi = maxf(hi, empty.global_position.y)
		t.ok(empty.global_position.y < gy + 0.6 and hi < gy + 7.3, "spread: an empty sub settles to the seabed (y +%.2f, peak +%.2f)" % [empty.global_position.y - gy, hi - gy])
		t.ok(absf(rp[0].global_position.y - ry) < 0.6, "spread: a ridden idle sub holds its depth (%.2f -> %.2f)" % [ry - gy, rp[0].global_position.y - gy])
		_drop(rp)
		empty.queue_free()
		(ms.media as Array).pop_back()
		await t.wait_phys(3)

## Rides draw a little behind the play plane, so heroes on foot beside a big ride show in
## FRONT of it (not swallowed); riders sit in the ride and get z 0 back when they hop off.
static func _in_front(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	await t.start(4, "easy", 0)
	ms = main.get("mission")
	var p0: Node3D = t.player(0)
	if ms == null or p0 == null:
		return
	var x: float = _open_x(ms, p0.global_position.x + 5.0, p0.global_position.y)
	var gy := _gy(ms, x, p0.global_position.y)
	await _frame_patch(t, ms, x, gy)
	var mech: Node3D = Vehicles.spawn("hop_mech", Vector3(x - 3.0, gy + 0.3, 0), ms)
	var tank: Node3D = Vehicles.spawn("slop_tank", Vector3(x + 3.5, gy + 0.3, 0), ms)
	var camel: Node3D = Vehicles.spawn("slop_camel", Vector3(x + 8.5, gy + 0.3, 0), ms)
	await t.wait_phys(20)
	t.put(2, Vector3(x - 3.0, gy + 0.6, 0))
	t.put(3, Vector3(x + 3.5, gy + 0.6, 0))
	await t.wait_phys(20)
	var fl: Node3D = mech.get("flip")
	t.ok(fl != null and fl.global_position.z < t.player(2).global_position.z - 0.5, "front: the hop mech model sits behind a hero on foot (z %.2f vs %.2f)" % [fl.global_position.z if fl else 0.0, t.player(2).global_position.z])
	await t.shot("rides_heroes_in_front")
	# ride + hop off: in the ride at its depth, back on the play plane after
	var p1 = t.player(1)
	p1.enter_vehicle(tank)
	await t.wait_phys(5)
	var rz: float = p1.global_position.z
	p1.exit_vehicle(false)
	await t.wait_phys(10)
	t.ok(rz < -0.5 and absf(p1.global_position.z) < 0.01, "front: a rider sits in the ride (z %.2f) and is back on z 0 after hopping off (%.2f)" % [rz, p1.global_position.z])
	for v in [mech, tank, camel]:
		if is_instance_valid(v):
			v.queue_free()
	await t.wait_phys(3)

## Rides vs the PLAYGROUND toys: springs bounce, heavy rides crunch crumblers, belts carry,
## jump-throughs are one-way (↓+✕ drops), updrafts lift, wind pushes, tippers don't trap.
static func _toys(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	if ms == null or p0 == null:
		t.ok(false, "toys: need a mission + player")
		return
	var st: Dictionary = Kit.style("")
	var x: float = _open_x(ms, p0.global_position.x + 5.0, p0.global_position.y)
	var gy := _gy(ms, x, p0.global_position.y)
	t.ok(true, "toys: test patch at x %.1f, floor %.2f (squad at %.1f, open %s)" % [x, gy, p0.global_position.x, x != p0.global_position.x + 5.0])
	await _frame_patch(t, ms, x, gy)
	# spring: the tank goes BOING, and can still drive away (no trap)
	var sp: Node3D = Play.spring(ms, x, gy, 7.0, st)
	var pr := _ride(ms, "slop_tank", Vector3(x, gy + 3.0, 0))
	var v: Node3D = pr[0]
	var top := -1.0e9
	var bounced: bool = await t.wait_until(func(): return int(v.toy_bounces) > 0, 150)
	for i in 60:
		await t.wait_phys(1)
		top = maxf(top, v.global_position.y)
	t.ok(bounced and top > gy + 4.0, "toys: the tank bounces on a spring (%d bounces, peak +%.1f m)" % [int(v.toy_bounces), top - gy])
	t.ok(int(v.flourishes.get("bounce", 0)) > 0, "toys: spring bounce counts as a flourish")
	pr[1].inp = {"move": Vector2(1, 0)}
	await t.wait_phys(90)
	pr[1].inp = {}
	t.ok(absf(v.global_position.x - x) > 2.5, "toys: tank drives off the spring (%.1f m away)" % absf(v.global_position.x - x))
	_drop(pr)
	sp.queue_free()
	await t.wait_phys(3)
	# heavy mechs crunch crumblers and fall through; light rides set them shaking
	for kind in ["hop_mech", "mega_mech", "moon_buggy"]:
		var cr: Node3D = Play.crumbler(ms, x - 2.5, gy + 4.0, 5.0, st, 1.0, 30.0)
		pr = _ride(ms, kind, Vector3(x, gy + 8.0, 0))
		v = pr[0]
		var touched: bool = await t.wait_until(func(): return int(v.crumbled) > 0, 150)
		var st0 := String(cr.state)
		if kind == "moon_buggy":
			t.ok(touched and st0 == "shake", "toys: %s on a crumbler starts the shake (%s)" % [kind, st0])
		else:
			t.ok(touched and st0 in ["fall", "gone"], "toys: heavy %s crunches a crumbler at once (%s; %s; plat top %.2f)" % [kind, st0, _why(v), cr.global_position.y])
		var fell: bool = await t.wait_until(func(): return v.is_on_floor() and v.global_position.y < gy + 3.0, 180)
		t.ok(fell, "toys: %s falls through the broken crumbler to the ground (y +%.1f)" % [kind, v.global_position.y - gy])
		_drop(pr)
		cr.queue_free()
		await t.wait_phys(3)
	# conveyor belt carries a parked-stick ride
	var cv: Node3D = Play.conveyor(ms, x - 4.0, gy + 3.0, 8.0, st, 3.0)
	pr = _ride(ms, "moon_buggy", Vector3(x - 1.0, gy + 5.0, 0))
	v = pr[0]
	await t.wait_until(func(): return v.is_on_floor(), 120)
	var cx: float = v.global_position.x
	await t.wait_phys(40)
	t.ok(v.global_position.x > cx + 1.0, "toys: a conveyor carries the buggy (%.2f m; %s)" % [v.global_position.x - cx, _why(v)])
	_drop(pr)
	cv.queue_free()
	await t.wait_phys(3)
	# jump-through: the tank hops up through a platform from below, lands on top, ↓+✕ drops back
	var py := gy + 1.3
	var pl: Node3D = Play.slider(ms, x - 3.0, py, 6.0, st, 0.0)
	pr = _ride(ms, "slop_tank", Vector3(x, gy + 0.6, 0))
	v = pr[0]
	var r: Node3D = pr[1]
	await t.wait_until(func(): return v.is_on_floor(), 120)
	t.ok(v.global_position.y < py - 1.0, "toys: tank starts under the jump-through (%s; top %.2f)" % [_why(v), py])
	r.inp = {"jump_p": true, "jump": true}
	await t.wait_phys(1)
	r.inp = {"jump": true}
	await t.wait_phys(12)
	r.inp = {}
	var up_on: bool = await t.wait_until(func(): return v.is_on_floor() and v.velocity.y <= 0.1, 120)
	t.ok(up_on and v.global_position.y > py - 0.4, "toys: tank jumps UP through a platform and lands on top (y %.2f, top %.2f)" % [v.global_position.y, py])
	await t.wait_phys(10)
	r.inp = {"move": Vector2(0, -1), "jump_p": true, "jump": true}
	await t.wait_phys(1)
	r.inp = {"move": Vector2(0, -1)}
	await t.wait_phys(4)
	r.inp = {}
	var down: bool = await t.wait_until(func(): return v.is_on_floor() and v.global_position.y < py - 1.0, 120)
	t.ok(down, "toys: ↓+✕ drops the tank back through (y %.2f)" % v.global_position.y)
	_drop(pr)
	pl.queue_free()
	await t.wait_phys(3)
	# sideways: a ride drives straight through a jump-through slab at body height
	var sl: Node3D = Kit.platform(ms, x - 1.0, gy + 1.4, 2.5, st)
	pr = _ride(ms, "slop_tank", Vector3(x - 5.0, gy + 0.6, 0))
	v = pr[0]
	await t.wait_until(func(): return v.is_on_floor(), 120)
	var sx0: float = v.global_position.x
	pr[1].inp = {"move": Vector2(1, 0)}
	await t.wait_until(func(): return v.global_position.x > x + 3.5, 150)
	pr[1].inp = {}
	t.ok(v.global_position.x > x + 3.5 and v.global_position.y < gy + 1.0, "toys: tank drives sideways through a jump-through (%.1f -> %.1f, %d skips)" % [sx0, v.global_position.x, int(v.pass_throughs)])
	_drop(pr)
	# ... and through a spring from the side
	var sp2: Node3D = Play.spring(ms, x, gy, 6.0, st)
	pr = _ride(ms, "moon_buggy", Vector3(x - 5.0, gy + 0.6, 0))
	v = pr[0]
	await t.wait_until(func(): return v.is_on_floor(), 120)
	pr[1].inp = {"move": Vector2(1, 0)}
	var past: bool = await t.wait_until(func(): return v.global_position.x > x + 2.5, 150)
	pr[1].inp = {}
	t.ok(past, "toys: buggy isn't walled by a spring from the side (x %.1f)" % v.global_position.x)
	_drop(pr)
	sp2.queue_free()
	await t.wait_phys(3)
	# a Kit platform (no 'kind' / 'state' vars): stand on it, no script error (old String() crash)
	pr = _ride(ms, "hop_mech", Vector3(x, gy + 4.0, 0))
	v = pr[0]
	var stood: bool = await t.wait_until(func(): return v.is_on_floor(), 120)
	await t.wait_phys(20)
	t.ok(stood and absf(v.global_position.y - (gy + 1.4)) < 0.3 and v.alive, "toys: hop mech lands on a Kit jump-through and stands there (%s)" % _why(v))
	_drop(pr)
	sl.queue_free()
	await t.wait_phys(3)
	# updraft lifts a ride; wind pushes it sideways
	var ud: Node3D = Play.updraft(ms, x - 2.0, gy - 1.0, 4.0, 9.0, st, 60.0)
	pr = _ride(ms, "moon_buggy", Vector3(x, gy + 1.0, 0))
	v = pr[0]
	var hi := v.global_position.y
	for i in 90:
		await t.wait_phys(1)
		hi = maxf(hi, v.global_position.y)
	t.ok(hi > gy + 2.0, "toys: an updraft lifts the buggy (+%.1f m)" % (hi - gy))
	_drop(pr)
	ud.queue_free()
	await t.wait_phys(3)
	var wd: Node3D = Play.wind(ms, Rect2(x - 5.0, gy - 1.0, 10.0, 8.0), Vector2(8.0, 0), st)
	pr = _ride(ms, "slop_camel", Vector3(x - 2.0, gy + 1.0, 0))
	v = pr[0]
	await t.wait_until(func(): return v.is_on_floor(), 90)
	var wx: float = v.global_position.x
	await t.wait_phys(45)
	t.ok(v.global_position.x > wx + 0.8, "toys: wind pushes the camel (%.2f m)" % (v.global_position.x - wx))
	_drop(pr)
	wd.queue_free()
	await t.wait_phys(3)
	# tipper: the tank lands on a seesaw and can drive off it
	var tp: Node3D = Play.tipper(ms, x - 2.0, gy + 2.5, 4.0, st)
	pr = _ride(ms, "slop_tank", Vector3(x, gy + 5.0, 0))
	v = pr[0]
	await t.wait_until(func(): return v.is_on_floor(), 120)
	var tx: float = v.global_position.x
	pr[1].inp = {"move": Vector2(1, 0)}
	await t.wait_phys(80)
	pr[1].inp = {}
	t.ok(v.global_position.x > tx + 2.0, "toys: tank drives off a tipper (%.2f m)" % (v.global_position.x - tx))
	_drop(pr)
	tp.queue_free()
	await t.wait_phys(3)


## main.mods: fire_rate speeds every ride gun, dmg scales ride damage.
static func _mods(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	var keep: Dictionary = (main.mods as Dictionary).duplicate()
	var x: float = p0.global_position.x + 5.0
	var gy := _gy(ms, x, p0.global_position.y)
	var counts: Array = []
	for fr in [1.0, 2.5]:
		main.mods["fire_rate"] = fr
		var pr := _ride(ms, "moon_buggy", Vector3(x, gy + 1.5, 0))
		var v: Node3D = pr[0]
		await t.wait_phys(10)
		var f0: int = v.fired
		pr[1].inp = {"fire": true}
		await t.wait_phys(60)
		counts.append(v.fired - f0)
		_drop(pr)
		await t.wait_phys(3)
	t.ok(int(counts[1]) > int(counts[0]) * 1.5, "mods: fire_rate x2.5 fires faster (%d vs %d shots)" % [counts[1], counts[0]])
	main.mods["dmg"] = 2.0
	var pr2 := _ride(ms, "hop_mech", Vector3(x, gy + 2.0, 0))
	await t.wait_phys(2)
	t.ok(is_equal_approx(float(pr2[0].modf("dmg", 1.0)), 2.0), "mods: rides read main.mod('dmg')")
	_drop(pr2)
	main.mods = keep
	await t.wait_phys(3)


## UPGRADES' vehicle snacks on every ride, with a real hero (CORE's vehicle_in/out hooks).
static func _snacks(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	var Snacks = load("res://scripts/bs_snacks.gd")
	var fx: Node = Snacks.fx(main) if Snacks != null else null
	if fx == null or not fx.has_method("give"):
		t.ok(false, "snacks: no snack fx")
		return
	fx.reset()
	fx.give("monster_truck_muffin")   # veh_armour 1.0 + veh_regen 4 + exit_boom
	var outs: Array = [0]
	var cb := func(nm: String, _d: Dictionary) -> void:
		if nm == "vehicle_out":
			outs[0] += 1
	main.hook.connect(cb)
	for kind in Vehicles.ORDER:
		var x: float = p0.global_position.x + 3.0
		var gy := _gy(ms, x, p0.global_position.y)
		var v: Node3D = Vehicles.spawn(String(kind), Vector3(x, gy + 1.5, 0))
		await t.wait_phys(5)
		var base_hp: float = v.max_hp
		v.board(p0)
		await t.wait_phys(2)
		t.ok(is_equal_approx(float(v.max_hp), base_hp * 2.0) and is_equal_approx(float(v.hp), base_hp * 2.0), "snacks: %s gets 2x armour (%.0f -> %.0f)" % [kind, base_hp, v.max_hp])
		v.hp = v.max_hp * 0.5
		var h0: float = v.hp
		await t.wait_phys(45)
		t.ok(float(v.hp) > h0 + 0.5, "snacks: %s self-repairs (%.1f -> %.1f)" % [kind, h0, v.hp])
		var o0: int = outs[0]
		v.unboard(p0)
		await t.wait_phys(2)
		t.ok(int(outs[0]) > o0 and p0.in_vehicle == null, "snacks: %s exit fires vehicle_out (Espresso boom)" % kind)
		v.queue_free()
		await t.wait_phys(20)
	main.hook.disconnect(cb)
	# a parked (empty) ride doesn't self-repair
	var xp: float = p0.global_position.x + 3.0
	var vp: Node3D = Vehicles.spawn("slop_tank", Vector3(xp, _gy(ms, xp, p0.global_position.y) + 1.5, 0))
	await t.wait_phys(5)
	vp.hp = vp.max_hp * 0.5
	var hp_p: float = vp.hp
	await t.wait_phys(45)
	t.ok(is_equal_approx(float(vp.hp), hp_p), "snacks: veh_regen leaves parked rides alone (%.1f -> %.1f)" % [hp_p, vp.hp])
	vp.queue_free()
	await t.wait_phys(3)
	# road trip mix: a heart back every 6 s while riding
	fx.reset()
	fx.give("road_trip_mix")
	var x2: float = p0.global_position.x + 3.0
	var v2: Node3D = Vehicles.spawn("moon_buggy", Vector3(x2, _gy(ms, x2, p0.global_position.y) + 1.5, 0))
	await t.wait_phys(5)
	v2.board(p0)
	p0.hp = maxi(1, int(p0.max_hp) - 2) if p0.get("max_hp") != null else 1
	var hh: int = int(p0.hp)
	await t.wait_phys(400)
	t.ok(int(p0.hp) > hh, "snacks: Road Trip Mix heals the rider (%d -> %d)" % [hh, int(p0.hp)])
	v2.unboard(p0)
	v2.queue_free()
	fx.reset()
	await t.wait_phys(5)


## META loadouts: Camel / Tank Call-In park a ride by the spawn at run start.
static func _callin(t) -> void:
	var main: Node = t.main
	var Meta = load("res://scripts/bs_meta.gd")
	if Meta == null:
		t.ok(false, "callin: no bs_meta")
		return
	var last = main.get("last_mission")
	for pair in [["load_tank", "slop_tank"], ["load_camel", "slop_camel"]]:
		main.reset_mods()
		Meta.begin_run(main, {"mutators": [], "loadouts": [pair[0]], "slop_plus": false})
		await t.start(2, "easy", 0)
		await t.wait_phys(20)
		var found: Node3D = null
		for v in main.get_tree().get_nodes_in_group("bs_vehicle"):
			if str(v.get("kind")) == pair[1] and v.alive:
				found = v
		t.ok(found != null, "callin: %s parks a %s at the start" % [pair[0], pair[1]])
		if found != null:
			await t.wait_until(func(): return found.is_on_floor(), 120)
			var p0: Node3D = t.player(0)
			t.ok(found.is_on_floor() and absf(found.global_position.x - p0.global_position.x) < 12.0, "callin: the %s sits on the floor near the squad" % pair[1])
			t.put(0, found.global_position + Vector3(-1.0, 0.3, 0))
			await t.wait_phys(3)
			t.press(0, "act", 2)
			var inn: bool = await t.wait_until(func(): return p0.in_vehicle == found, 30)
			t.ok(inn, "callin: △ hops into the called-in %s" % pair[1])
	# both Call-Ins owned: both rides park, side by side
	main.reset_mods()
	Meta.begin_run(main, {"mutators": [], "loadouts": ["load_camel", "load_tank"], "slop_plus": false})
	await t.start(2, "easy", 0)
	await t.wait_phys(30)
	var xs: Dictionary = {}
	for v in main.get_tree().get_nodes_in_group("bs_vehicle"):
		if v.alive and str(v.get("kind")) in ["slop_tank", "slop_camel"]:
			xs[str(v.get("kind"))] = v.global_position.x
	t.ok(xs.size() == 2 and absf(float(xs.get("slop_tank", 0.0)) - float(xs.get("slop_camel", 0.0))) > 3.0, "callin: both Call-Ins owned -> tank + camel parked side by side (%s)" % str(xs))
	for n in ["BsFeats", "BsMutators"]:
		var old: Node = main.get_node_or_null(n)
		if old != null:
			main.remove_child(old)
			old.queue_free()
	main.reset_mods()
	if last != null:
		main.set("last_mission", last)
	await t.start(2, "easy", 0)


## Signature flourishes: hop-in honks, victory hooks, sub bubbles, jet sparkles.
static func _flair(t) -> void:
	var main: Node = t.main
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	for kind in Vehicles.ORDER:
		var x: float = p0.global_position.x + 5.0
		var gy := _gy(ms, x, p0.global_position.y)
		var pr := _ride(ms, String(kind), Vector3(x, gy + 1.5, 0))
		var v: Node3D = pr[0]
		await t.wait_phys(20)
		t.ok(int(v.flourishes.get("in", 0)) > 0, "flair: %s does its hop-in flourish" % kind)
		main.emit_hook("boss_kill", {"test": true})
		await t.wait_phys(2)
		t.ok(int(v.flourishes.get("win", 0)) > 0, "flair: %s celebrates on boss_kill / mission_clear" % kind)
		if kind == "jet_pod":
			var s0: int = v.sparkles
			pr[1].inp = {"move": Vector2(1, 0.3)}
			await t.wait_phys(40)
			pr[1].inp = {}
			t.ok(int(v.sparkles) > s0, "flair: jet pod leaves a sparkle trail (%d)" % (int(v.sparkles) - s0))
		if kind == "bubble_sub":
			var b0: int = v.bubbles
			if ms.has_method("add_medium") and ms.get("media") is Array:
				ms.add_medium("water", Rect2(x - 10.0, gy - 5.0, 20.0, 20.0))
				pr[1].inp = {"move": Vector2(1, 0)}
				await t.wait_phys(40)
				pr[1].inp = {}
				(ms.media as Array).pop_back()
				t.ok(int(v.bubbles) > b0, "flair: bubble sub leaves a bubble trail (%d)" % (int(v.bubbles) - b0))
		_drop(pr)
		await t.wait_phys(5)
	# hop mech TA-DA after big air
	var x3: float = _open_x(ms, p0.global_position.x + 5.0, p0.global_position.y)
	await _frame_patch(t, ms, x3, _gy(ms, x3, p0.global_position.y))
	var pr3 := _ride(ms, "hop_mech", Vector3(x3, _gy(ms, x3, p0.global_position.y) + 2.0, 0))
	await t.wait_until(func(): return pr3[0].is_on_floor(), 120)
	pr3[1].inp = {"jump_p": true, "jump": true}
	await t.wait_phys(1)
	pr3[1].inp = {"jump": true}
	await t.wait_phys(30)
	pr3[1].inp = {}
	var landed: bool = await t.wait_until(func(): return pr3[0].is_on_floor(), 150)
	await t.wait_phys(2)
	t.ok(landed and int(pr3[0].flourishes.get("tada", 0)) > 0, "flair: hop mech lands a big drop with TA-DA!")
	_drop(pr3)
	await t.wait_phys(5)


## QA: with 4 heroes and rides, the ride HP bars + names stay clear of the skull pill and the
## radio box; a downed hero's "BRB!" sits in the hearts row, not on the bomb count.
static func _hud_rides(t) -> void:
	var main: Node = t.main
	await t.start(4, "easy", 0)
	var hud = main.get("hud")
	if hud == null or not hud.has_method("deaths_rect"):
		t.ok(true, "hud rides: (no HUD in this build)")
		return
	var vs: Vector2 = hud.root.size if hud.get("root") != null else Vector2(1600, 900)
	var rides: Array = []
	var kinds := ["slop_tank", "bubble_sub", "jet_pod", "moon_buggy"]
	for i in 4:
		var p: Node3D = t.player(i)
		if p == null:
			continue
		var v: Node3D = Vehicles.spawn(kinds[i], p.global_position + Vector3(0, 1.5, 0))
		rides.append(v)
	await t.wait_phys(10)
	for i in rides.size():
		rides[i].board(t.player(i))
	await t.wait_phys(10)
	var pill: Rect2 = hud.deaths_rect(vs)
	var clear := true
	for i in 4:
		var pr: Rect2 = hud.panel_rect(i, vs)
		var bar := Rect2(pr.position.x + 7, pr.end.y + 3, pr.size.x - 14, 28)
		if bar.intersects(pill):
			clear = false
	t.ok(clear, "hud rides: the skull pill sits below every ride bar (pill y %.0f)" % pill.position.y)
	if hud.has_method("bark_rect"):
		t.ok(not hud.bark_rect(vs).intersects(pill), "hud rides: the radio box clears the pill")
	var shell_n = t.main.get("shell")
	var cards_n = shell_n.get("cards") if shell_n != null else null
	if cards_n != null:
		if cards_n.visible and str(cards_n.kind) == "mission_start":
			await t.wait_phys(20)
			t.ok(bool(cards_n.sign_up), "hud rides: the BIOSLOP SANDBOX sign is on screen, so the start banner is the short MISSION + GO! one")
			await t.shot("rides_short_banner")
		await t.wait_until(func(): return not cards_n.visible, 300)
	await t.shot("rides_hud_bars")
	for v in rides:
		if is_instance_valid(v):
			v.eject_all()
			v.queue_free()
	await t.wait_phys(5)


# ================================================================ lineup (pixels)

static func lineup_main(root: Node3D) -> void:
	var dir := ""
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rideshot="):
			dir = a.substr(11)
		elif a.begins_with("--only="):
			only = a.substr(7)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.8, 0.92)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.8)
	e.ambient_light_energy = 0.6
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	root.add_child(sun)
	var g := StaticBody3D.new()
	g.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(400, 2, 10)
	cs.shape = bx
	g.add_child(cs)
	g.position = Vector3(0, -1, 0)
	root.add_child(g)
	Toon.box(g, Vector3(400, 2, 10), Color(0.93, 0.83, 0.58))
	var cam := Camera3D.new()
	cam.fov = 35
	root.add_child(cam)
	var kinds: Array = Vehicles.ORDER.duplicate()
	if only != "":
		kinds = kinds.filter(func(k): return String(k).begins_with(only))
	var shots := []
	var x := 0.0
	for k in kinds:
		var v: Node3D = Vehicles.spawn(String(k), Vector3(x, 1.0, 0), root)
		if v == null:
			continue
		var seats: int = v.seats
		var riders := []
		for i in seats:
			var f := _fake(root, i)
			f.global_position = v.global_position
			v.board(f)
			riders.append(f)
		shots.append([String(k), v, riders])
		x += 16.0
	var tree := root.get_tree()
	for i in 40:
		await tree.physics_frame
	for s in shots:
		var v: Node3D = s[1]
		for f in s[2]:
			(f as Node3D).inp = {"move": Vector2(0.5, 0.5)}
	for i in 30:
		await tree.physics_frame
	for s in shots:
		for f in s[2]:
			(f as Node3D).inp = {}
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	for s in shots:
		var v: Node3D = s[1]
		var big: bool = (v.box_size as Vector2).x > 4.0
		cam.global_position = v.global_position + Vector3(0, 2.4 if not big else 4.0, 13.0 if not big else 20.0)
		cam.look_at(v.global_position + Vector3(0, 1.4 if not big else 3.0, 0))
		for i in 4:
			await RenderingServer.frame_post_draw
		if dir != "":
			var img := root.get_viewport().get_texture().get_image()
			img.save_png(dir.path_join("ride_%s.png" % s[0]))
			print("rideshot ", s[0])
	# a wide group shot
	cam.global_position = Vector3(x * 0.5 - 8.0, 8.0, 100.0)
	cam.look_at(Vector3(x * 0.5 - 8.0, 2.0, 0))
	for i in 4:
		await RenderingServer.frame_post_draw
	if dir != "":
		root.get_viewport().get_texture().get_image().save_png(dir.path_join("ride_all.png"))
	print("==== RIDE LINEUP DONE ====")
	tree.quit()


## Dune rides: Old Mouthy (behind the play plane, fades over heroes on foot, CHOMP, burrow =
## can't be hurt, SURPRISE CHOMP on surfacing, autopilot, THUMPER summon) and the Flapcopter
## (FLAP climbs, letting go glides down, nose gun + goo bomb + tail gunner).
static func _desert(t) -> void:
	var main: Node = t.main
	await t.start(4, "easy", 0)
	var ms: Node = main.get("mission")
	var p0: Node3D = t.player(0)
	if ms == null or p0 == null:
		return
	var x: float = _open_x(ms, p0.global_position.x + 8.0, p0.global_position.y)
	var gy := _gy(ms, x, p0.global_position.y)
	await _frame_patch(t, ms, x, gy)
	var w: Node3D = Vehicles.spawn("old_mouthy", Vector3(x, gy + 0.5, 0), ms)
	t.ok(w != null and Vehicles.KINDS.has("old_mouthy") and int(Vehicles.KINDS["old_mouthy"]["seats"]) == 4 and w.seats == 4, "mouthy: spawns with 4 seats")
	await t.wait_until(func(): return w.is_on_floor(), 120)
	# draws well behind a hero on foot, and fades while one stands in front of it
	t.put(1, Vector3(x + 1.0, gy + 0.3, 0))
	await t.wait_phys(40)
	var fl: Node3D = w.get("flip")
	t.ok(fl.global_position.z < -2.0 and fl.global_position.z < t.player(1).global_position.z - 2.0, "mouthy: the worm sits deep behind the play plane (z %.2f)" % fl.global_position.z)
	t.ok(w.faded(), "mouthy: it goes see-through while a hero on foot stands over it")
	await t.shot("rides_mouthy_fade")
	t.put(1, Vector3(x - 14.0, gy + 0.3, 0))
	await t.wait_phys(30)
	t.ok(not w.faded(), "mouthy: solid again when nobody's in front of it")
	# the whole squad hops in
	for i in 4:
		t.player(i).enter_vehicle(w)
	await t.wait_phys(10)
	t.ok(w.free_seat() == -1 and w.driver() == p0, "mouthy: all four heroes ride it")
	await t.shot("rides_mouthy_squad")
	var by_z := true
	for i in 4:
		if t.player(i).global_position.z < fl.global_position.z:
			by_z = false
	t.ok(by_z, "mouthy: riders sit in front of the worm's body (on its back)")
	# CHOMP
	var foe := _foe(ms, w.local_pt(Vector3(5.0, 0.6, 0)))
	t.press(0, "bomb", 2)
	await t.wait_phys(30)
	t.ok(foe.hits >= 1 and w.bites >= 1, "mouthy: ○ CHOMP bites the slop in front of its mouth (%d hits)" % foe.hits)
	await t.shot("rides_mouthy_chomp")
	foe.queue_free()
	# burrow: hold ▼ -> under the sand, can't be hurt, riders surf; let go -> SURPRISE CHOMP
	t.hold(0, "down", true)
	var dug: bool = await t.wait_until(func(): return bool(w.burrowing), 30)
	await t.wait_phys(20)
	var hp0: float = w.hp
	w.bs_hit(5.0, w.global_position, "enemy_shot", null)
	t.ok(dug and w.hp == hp0, "mouthy: ▼ burrows and nothing can hurt it under the sand")
	t.ok((w.body as Node3D).position.y < -1.0 and p0.global_position.y > w.global_position.y + 2.0, "mouthy: it dives (body y %.2f) while its riders surf on top" % (w.body as Node3D).position.y)
	await t.shot("rides_mouthy_burrow")
	var above := _foe(ms, w.global_position + Vector3(0, w.box_size.y + 0.6, 0))
	t.hold(0, "down", false)
	var up: bool = await t.wait_until(func(): return not bool(w.burrowing), 20)
	await t.wait_phys(3)
	t.ok(up and w.surfaces >= 1 and above.hits >= 1, "mouthy: letting go surfaces with a chomp that hits what's above (%d)" % above.hits)
	await t.wait_phys(8)
	await t.shot("rides_mouthy_surface")
	above.queue_free()
	t.hold(0, "down", true)
	await t.wait_until(func(): return bool(w.burrowing), 30)
	var auto_up: bool = await t.wait_until(func(): return not bool(w.burrowing), int(60 * 2.2))
	t.hold(0, "down", false)
	t.ok(auto_up, "mouthy: a long burrow surfaces by itself (max %.1f s)" % w.BURROW_MAX)
	# autopilot for the D1 convoy finale
	await t.wait_phys(40)
	w.set("auto_speed", 5.0)
	w.facing = 1
	var ax: float = w.global_position.x
	await t.wait_phys(60)
	t.ok(w.global_position.x > ax + 2.0 or w.is_on_wall(), "mouthy: auto_speed keeps it slithering with an idle driver (%.1f m)" % (w.global_position.x - ax))
	# QA6 L-3: holding ◀ on autopilot can't stall or turn it (the driver's gun swings round instead)
	w.global_position = Vector3(x - 6.0, gy + 0.5, 0)   # back on the open patch
	await t.wait_until(func(): return w.is_on_floor(), 60)
	ax = w.global_position.x
	t.hold(0, "left", true)
	await t.wait_phys(90)
	t.ok(w.facing == 1 and w.global_position.x > ax + 3.0, "mouthy: holding ◀ on autopilot keeps it going forward (%.1f m, facing %d)" % [w.global_position.x - ax, w.facing])
	var wf0: int = w.fired
	t.hold(0, "fire", true)
	await t.wait_phys(20)
	t.hold(0, "fire", false)
	t.hold(0, "left", false)
	t.ok(w.fired > wf0, "mouthy: ◀ + □ on autopilot shoots behind")
	# QA6 F-3: no kamikaze on autopilot (it chomps instead and stays a ride)
	var wid := w.get_instance_id()
	t.hold(0, "jump", true)
	t.hold(0, "bomb", true)
	await t.wait_phys(60)
	t.hold(0, "jump", false)
	t.hold(0, "bomb", false)
	await t.wait_phys(10)
	t.ok(not _gone(wid) and str(w.state) == "ride" and w.driver() == p0 and w.refusals >= 1, "mouthy: ○+✕ is refused (a NOT TODAY! chomp, riders stay on)")
	# the hop-in cue is big (TV) and shows from a few metres away
	var cue := w.get_node_or_null("HopCue") as Label3D
	t.ok(cue != null and cue.pixel_size * cue.font_size >= 0.8, "rides: the △ HOP IN cue is TV-sized (%.2f m)" % (cue.pixel_size * cue.font_size if cue else 0.0))
	w.set("auto_speed", 0.0)
	for i in 4:
		t.player(i).exit_vehicle(false)
	await t.wait_phys(10)
	w.queue_free()
	await t.wait_phys(3)
	# THUMPER summon: no riders, eats nearby slop, leaves by itself
	var sx: float = x
	var near := _foe(ms, Vector3(sx + 3.0, gy + 0.1, 0))
	var far := _foe(ms, Vector3(sx + 15.0, gy + 0.1, 0))
	var W = load("res://scripts/bs_veh_old_mouthy.gd")
	var sw: Node3D = W.summon(Vector3(sx, gy, 0), {"warn": 0.6, "r": 7.0, "dmg": 60.0})
	t.ok(sw != null and not sw.can_board(t.player(0)), "summon: Old Mouthy erupts on its own (not boardable)")
	await t.wait_phys(int(60 * 1.05))
	t.ok(near.hits >= 1 and far.hits == 0 and int(sw.eaten) >= 1, "summon: it eats the slop next to it, not the far one")
	await t.wait_phys(4)
	await t.shot("rides_mouthy_summon")
	var sid := sw.get_instance_id()
	var left: bool = await t.wait_until(func(): return _gone(sid), 180)
	t.ok(left, "summon: it sinks and frees itself")
	near.queue_free()
	far.queue_free()
	# Flapcopter
	var fc: Node3D = Vehicles.spawn("flapcopter", Vector3(x, gy + 3.0, 0), ms)
	t.ok(fc != null and fc.can_fly and fc.seats == 2, "flapcopter: a 2-seat flyer")
	await t.wait_phys(10)
	p0.enter_vehicle(fc)
	t.player(1).enter_vehicle(fc)
	await t.wait_phys(10)
	var y0: float = fc.global_position.y
	await t.wait_phys(60)
	t.ok(fc.global_position.y < y0 - 0.3 or fc.is_on_floor(), "flapcopter: hands off, it glides down (%.2f -> %.2f)" % [y0, fc.global_position.y])
	var y1: float = fc.global_position.y
	for k in 3:
		t.press(0, "jump", 2)
		await t.wait_phys(20)
	t.ok(fc.flaps >= 3 and fc.global_position.y > y1 + 1.5, "flapcopter: ✕ FLAP climbs (%.2f -> %.2f)" % [y1, fc.global_position.y])
	await t.shot("rides_flapcopter")
	var f0: int = fc.fired
	t.press(0, "bomb", 2)
	t.hold(1, "fire", true)
	await t.wait_phys(20)
	t.hold(1, "fire", false)
	t.ok(fc.fired >= f0 + 2, "flapcopter: goo bomb + tail gunner fire (%d)" % (fc.fired - f0))
	p0.exit_vehicle(false)
	t.player(1).exit_vehicle(false)
	await t.wait_phys(5)
	fc.queue_free()
	await t.wait_phys(3)
