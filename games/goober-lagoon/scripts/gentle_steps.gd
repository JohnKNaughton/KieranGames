extends RefCounted
## Checks for the gentle overworld (gentle agent): no fall / drowning / hazard
## damage outside dungeons (a "Whoops!" poof back to the last safe step
## instead), dungeons unchanged, enemy damage unchanged, and goober variety.
## Driven by side_steps.gd:
##   await preload("res://scripts/gentle_steps.gd").run(T)

const Enemies = preload("res://scripts/enemies.gd")
const Goobers = preload("res://scripts/enemy_goobers.gd")


static func _settle(T) -> void:
	await T._wait_for(func(): return not T.player.whoopsing and Game.lock_count == 0, 4.0)
	await T.frames(2)


static func run(T) -> void:
	var p = T.player
	var w = T.world
	await T.idle()
	# --- where the dungeons are
	T.tp(w.windmere.dock_point())
	await T.frames(3)
	T.check("gentle: Windmere's dock is overworld", not Game.in_dungeon())
	var dz := [["Thornwood", w.thornwood], ["Galecrag", w.galecrag], ["Embermaw", w.embermaw], ["Orrery", w.get_node_or_null("Orrery")]]
	for d in dz:
		if d[1] != null:
			T.check("gentle: %s's interior counts as a dungeon" % d[0], Game.in_dungeon(d[1].entry_point()))
			T.check("gentle: outside %s counts as overworld" % d[0], not Game.in_dungeon(d[1].outside_point()))
	# --- a fall into the void: Whoops back to the last safe step, no health lost
	T.tp(w.windmere.dock_point())
	await T.frames(4)
	Game.health = Game.max_gems * 2
	var safe: Vector3 = p.global_position
	p.last_safe = safe
	p.global_position = Vector3(safe.x, -45.0, safe.z)
	await T.frames(2)
	await _settle(T)
	T.check("gentle: falling out of the world: Whoops back to the last safe step", p.global_position.distance_to(safe) < 2.0, str(p.global_position))
	T.check("gentle: ...with no health lost", Game.health == Game.max_gems * 2, str(Game.health))
	T.check("gentle: ...and the game is unlocked again", Game.lock_count == 0 and not p.whoopsing)
	# --- a world hazard in the overworld: never hurts
	await T.wait(1.2)
	p.invuln = 0.0
	Game.health = Game.max_gems * 2
	var did: bool = Game.hazard(2, p.global_position)
	await _settle(T)
	T.check("gentle: an overworld hazard Whoops instead of hurting", did and Game.health == Game.max_gems * 2, "%s %d" % [did, Game.health])
	# drowning (the old code path) in the overworld: no damage either
	p.invuln = 0.0
	p._drown()
	await _settle(T)
	T.check("gentle: no drowning damage in the overworld", Game.health == Game.max_gems * 2, str(Game.health))
	# Veggie Island's volcano lava, if it's there
	var vi = w.get("veggie_isle")
	if vi != null and vi.has_method("_on_lava"):
		p.invuln = 0.0
		vi._on_lava(p)
		await _settle(T)
		T.check("gentle: Veggie Island's lava Whoops instead of burning", Game.health == Game.max_gems * 2, str(Game.health))
	# a trap spot: whoops(older) skips to an older safe step
	T.tp(w.windmere.dock_point())
	await T.frames(3)
	var here: Vector3 = p.global_position
	var older := here + Vector3(6, 0, 0)
	p.safe_trail = [older, here]
	p.last_safe = here
	p.whoops(true)
	await _settle(T)
	T.check("gentle: a soft-lock Whoops goes back to an older safe step", p.global_position.distance_to(older) < 2.0, str(p.global_position - older))
	# --- enemy damage is unchanged (the user likes the difficulty as it is)
	T.tp(w.windmere.dock_point())
	await T.frames(3)
	await T.wait(1.3)
	p.invuln = 0.0
	Game.health = Game.max_gems * 2
	Game.damage(2, p.global_position + Vector3(1, 0, 0))
	T.check("gentle: overworld enemy hits keep their damage", Game.health == Game.max_gems * 2 - 2, str(Game.health))
	await T.wait(1.3)
	# --- dungeons are unchanged: hazards still hurt there
	if w.thornwood != null:
		T.tp(w.thornwood.entry_point())
		await T.frames(3)
		p.invuln = 0.0
		Game.health = Game.max_gems * 2
		var did2: bool = Game.hazard(2, p.global_position)
		T.check("gentle: in a dungeon a hazard still hurts (Classic)", not did2 and Game.health == Game.max_gems * 2 - 2, "%s %d" % [did2, Game.health])
		await T.wait(1.3)
		# a dungeon crab stays the classic Snapjack
		var dc = Enemies.crab(w.thornwood, w.thornwood.to_local(w.thornwood.entry_point()) + Vector3(3, 0.3, -3))
		T.check("gentle: dungeon crabs stay classic", dc.flavour == "classic", dc.flavour)
		dc.queue_free()
		T.tp(w.windmere.dock_point())
		await T.frames(3)
	Game.health = Game.max_gems * 2
	# --- goober variety: every flavour shows up, all at the same difficulty
	var seen := {}
	for i in 60:
		seen[str(Goobers.pick_crab(Vector3(i * 13.7, 2.0, i * 7.3))["flavour"])] = true
	T.check("goobers: all four crab flavours turn up", seen.has("classic") and seen.has("hopper") and seen.has("roller") and seen.has("shy"), str(seen.keys()))
	var holder := Node3D.new()
	w.add_child(holder)
	holder.global_position = p.global_position + Vector3(0, 0, 40)
	var ok := true
	var kinds: Array = []
	for fl in ["classic", "hopper", "roller", "shy"]:
		var c := Enemies.Crab.new()
		c.flavour = fl
		c.position = Vector3(kinds.size() * 3.0, 0.5, 0)
		holder.add_child(c)
		kinds.append(c.flavour)
		if c.hp != 3 or c.claw_l == null or c.claw_r == null or (fl == "roller") != (c.spin != null):
			ok = false
	T.check("goobers: each flavour builds, same 3 HP", ok and kinds.size() == 4, str(kinds))
	var auto := Enemies.crab(holder, Vector3(0, 0.5, 6))
	T.check("goobers: an overworld crab picks a flavour by itself", auto.flavour in ["classic", "hopper", "roller", "shy"], auto.flavour)
	await T.frames(10)
	for c in holder.get_children():
		c.on_hit(5, c.global_position + Vector3(1, 0, 0), "sword")
	await T.frames(2)
	T.check("goobers: every flavour still goes down to a sword", holder.get_children().filter(func(x): return not x.is_queued_for_deletion()).is_empty())
	holder.queue_free()
	var g = Enemies.gull(w, p.global_position + Vector3(0, 30, 0))
	T.check("goobers: a Gloomgull gets dressed", is_instance_valid(g) and g.model != null)
	if is_instance_valid(g):
		g.queue_free()
	Game.health = Game.max_gems * 2
	p.invuln = 0.0
