extends RefCounted
## Checks for the naval encounters (naval_encounters.gd, naval_kit.gd):
## patrol zones, an enemy raft sunk by the bow cannon, loot the harpoon reels
## in, arrows, ramming, the foghorn, mines and respawning.
## Driven by side_steps.gd:
##   await preload("res://scripts/naval_combat_steps.gd").run(T)

const NE = preload("res://scripts/naval_encounters.gd")
const Kit = preload("res://scripts/naval_kit.gd")
const Ocean = preload("res://scripts/ocean.gd")
const ArrowScript = preload("res://scripts/arrow.gd")


static func _loot_near(T, at: Vector3, r: float) -> Array:
	return T.main.get_tree().get_nodes_in_group("ship_loot").filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion() and Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length() < r)


static func _shoot(T, from: Vector3, at: Vector3) -> void:
	var a: Node3D = ArrowScript.new()
	T.main.add_child(a)
	var ex: Array = [T.player.get_rid()]
	a.launch(from, (at - from).normalized() * 45.0, ex)


static func run(T) -> void:
	var ne = NE.find()
	T.check("naval: encounters manager built", ne != null and ne.zones.size() >= 5, str(ne.zones.size() if ne else -1))
	if ne == null:
		return
	# --- where they patrol
	var near_home := 0
	var in_lane := 0
	var bc: Vector3 = Game.cell_center(2, 0)
	var lane := Rect2(bc.x + 84.0 - 70.0, bc.z - 110.0 - 70.0, 32.0 + 140.0, 240.0 + 140.0)
	for z in NE.ZONES:
		var c: Vector2 = z[0]
		if c.distance_to(NE.GULLHAVEN) < NE.SAFE_HOME_R:
			near_home += 1
		if lane.grow(float(z[2])).has_point(c):
			in_lane += 1
	T.check("naval: no patrol zone near Gullhaven", near_home == 0)
	T.check("naval: none in Fort Turtlebury's sail-through lane", in_lane == 0)
	await T._wait_for(func(): return Ocean._shore_row >= Ocean.SHORE_RES, 10.0)
	var wet := 0
	for z in NE.ZONES:
		var c: Vector2 = z[0]
		var ok := NE.water_ok(Vector3(c.x, 0, c.y))
		for i in 8:
			var a := i * TAU / 8.0
			ok = ok and NE.water_ok(Vector3(c.x + cos(a) * float(z[2]), 0, c.y + sin(a) * float(z[2])))
		if ok:
			wet += 1
		else:
			print("      zone not open water: ", c)
	T.check("naval: every zone is open water (outside the shore-flattened band)", wet == NE.ZONES.size(), "%d/%d" % [wet, NE.ZONES.size()])
	var foes_home: Array = T.main.get_tree().get_nodes_in_group("naval_foe").filter(func(f): return Vector2(f.global_position.x, f.global_position.z).distance_to(NE.GULLHAVEN) < NE.SAFE_HOME_R)
	T.check("naval: no enemies near Gullhaven at the start", foes_home.is_empty())

	# --- out to sea at the (160, 400) zone with the zone logic paused
	ne.set_process(false)
	ne.clear_all()
	var h0: int = Game.health
	var boat = T.boat
	T.tp(Vector3(160, 3.0, 380))
	await T.frames(2)
	boat.global_position = Vector3(160, 0.1, 380)
	boat.rotation = Vector3.ZERO
	boat.speed = 0.0
	boat.board()
	await T.frames(3)
	var su: Node = boat.get_node_or_null("ShipUpgrades")
	var fwd := Vector3(0, 0, 1)
	var raft = ne.spawn_foe("raft", boat.global_position + fwd * 24.0)
	raft.frozen = true
	await T.frames(3)
	T.check("naval: an enemy raft spawns (enemy + naval_foe groups)", is_instance_valid(raft) and raft.is_in_group("enemy") and raft.is_in_group("naval_foe") and raft.hp == 6)
	if su == null:
		T.check("naval: ShipUpgrades on the boat", false)
		return
	su.cannon_cd = 0.0
	su.fire_cannon()
	var wr: WeakRef = weakref(raft)
	var sunk: bool = await T._wait_for(func(): return wr.get_ref() == null or wr.get_ref().sinking, 3.0)
	T.check("naval: one bow cannonball sinks a raft", sunk, "hp %s" % (str(raft.hp) if is_instance_valid(raft) else "freed"))
	var rp: Vector3 = boat.global_position + fwd * 24.0
	await T._wait_for(func(): return wr.get_ref() == null, 4.0)
	await T.wait(1.4)
	var loot: Array = _loot_near(T, rp, 16.0)
	T.check("naval: sinking drops floating ship_loot", loot.size() >= 3, str(loot.size()))
	var n0 := loot.size()
	var g0: int = Game.glass
	su.harpoon_cd = 0.0
	su.fire_harpoon()
	await T.wait(2.6)
	var n1: int = _loot_near(T, rp, 16.0).size()
	T.check("naval: the harpoon reels loot in and Wren collects it", n1 < n0, "%d -> %d (rubies %d -> %d)" % [n0, n1, g0, Game.glass])
	# sail over the rest
	for l in _loot_near(T, rp, 16.0):
		if not is_instance_valid(l):
			continue
		boat.global_position = Vector3(l.global_position.x, boat.global_position.y, l.global_position.z)
		await T.frames(2)
	T.check("naval: sailing over loot collects it", _loot_near(T, rp, 16.0).is_empty())
	boat.global_position = Vector3(160, 0.1, 380)
	boat.rotation = Vector3.ZERO
	await T.frames(2)

	# --- arrows also work (2 damage each: three arrows)
	var r2 = ne.spawn_foe("raft", boat.global_position + fwd * 16.0)
	r2.frozen = true
	await T.frames(3)
	for i in 3:
		_shoot(T, boat.global_position + Vector3(0, 3.0, 5.5), r2.global_position + Vector3(0, 1.0, 0))
		await T.wait(0.6)
	T.check("naval: three arrows sink a raft", not is_instance_valid(r2) or r2.sinking, "hp %s" % (str(r2.hp) if is_instance_valid(r2) else "freed"))
	await T.wait(2.5)

	# --- ramming at speed hurts it; the foghorn scares it
	var r3 = ne.spawn_foe("raft", boat.global_position + fwd * 4.0)
	r3.frozen = true
	for i in 4:
		boat.speed = 14.0
		await T.get_tree().physics_frame
	T.check("naval: ramming at speed hurts a raft", is_instance_valid(r3) and r3.hp < 6, str(r3.hp) if is_instance_valid(r3) else "freed")
	boat.speed = 0.0
	if is_instance_valid(r3):
		NE.scare_all(boat.global_position, 30.0)
		T.check("naval: the foghorn scares sea foes", r3.scared > 0.0)
		r3.queue_free()

	# --- a raft's bomb lob hurts Wren aboard (via Game.damage)
	boat.global_position = Vector3(160, 0.1, 380)
	await T.frames(2)
	Game.health = Game.max_gems * 2
	T.player.invuln = 0.0
	T.player.iframe = 0.0
	var hb: int = Game.health
	Kit.lob(boat.global_position + Vector3(15, 3, 0), boat.global_position, 0.5, 1, 3.0)
	await T.wait(0.9)
	T.check("naval: a lobbed bomb hurts Wren aboard", Game.health < hb or Game.flag("ship_hull"), "%d -> %d" % [hb, Game.health])

	# --- a mine popped from afar with an arrow
	var m = ne.spawn_foe("mine", boat.global_position + fwd * 20.0)
	await T.frames(3)
	_shoot(T, boat.global_position + Vector3(0, 3.0, 5.5), m.global_position + Vector3(0, 1.0, 0))
	var wm: WeakRef = weakref(m)
	var popped: bool = await T._wait_for(func(): return wm.get_ref() == null, 2.0)
	T.check("naval: an arrow pops a Puffmine from a safe distance", popped)

	# --- squid and galleon build; the galleon is tough
	var sq = ne.spawn_foe("squid", boat.global_position + Vector3(30, 0, 30))
	var gal = ne.spawn_foe("galleon", boat.global_position + Vector3(-40, 0, 40))
	gal.frozen = true
	sq.frozen = true
	await T.frames(3)
	T.check("naval: Grabbletoot hides underwater (not targetable)", is_instance_valid(sq) and sq.collision_layer == 0 and not sq.is_in_group("enemy"))
	T.check("naval: The Soggy Grin galleon has 30 HP", is_instance_valid(gal) and gal.hp == 30)
	if is_instance_valid(gal):
		gal.on_hit(3, gal.global_position, "bomb")
		T.check("naval: a cannonball takes 6 off the galleon", gal.hp == 24, str(gal.hp))

	# --- respawn: a cleared zone waits, then refills when Wren is near
	ne.clear_all()
	await T.frames(2)
	var zi := 1
	var z: Dictionary = ne.zones[zi]
	z["foes"] = [Node3D.new()]
	z["foes"][0].free()
	z["sunk"] = 1
	ne.tick_t = 0.0
	ne.force = true
	ne._process(0.1)
	T.check("naval: a cleared zone goes on a respawn cooldown", float(z["cd"]) > 100.0, str(z["cd"]))
	z["cd"] = 0.0
	ne.tick_t = 0.0
	ne._process(0.1)
	T.check("naval: the zone refills when Wren sails near", (z["foes"] as Array).size() == 2, str((z["foes"] as Array).size()))
	ne.force = false
	ne.clear_all()
	ne.set_process(true)
	for l in T.main.get_tree().get_nodes_in_group("ship_loot"):
		l.queue_free()
	Game.health = maxi(h0, Game.health)
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(3)
	await T.idle()
