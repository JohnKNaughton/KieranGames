extends RefCounted
## Checks for Veggie Survival Island (veggie_island.gd), its asparagus islet
## and the Old Watchtower's move to (0,1). Driven by story_test.gd through
##   await preload("res://scripts/veggie_steps.gd").run(self)

const Story = preload("res://scripts/story.gd")
const Folk = preload("res://scripts/veggie_folk.gd")
const PropsScript = preload("res://scripts/props.gd")


static func run(T) -> void:
	var w = T.world
	var vi = w.veggie_isle if "veggie_isle" in w else null
	T.check("veggie: island built at (0,2)", vi != null and Game.cell_of(vi.global_position) == Vector2i(0, 2) and Game.island_names.get(Vector2i(0, 2), "") == "Veggie Survival Island", str(Game.island_names.get(Vector2i(0, 2), "")))
	if vi == null:
		return
	# Old Watchtower: now shares Lantern Rock's cell, heart container id kept
	var nm01: String = str(Game.island_names.get(Vector2i(0, 1), ""))
	var hearts: Array = T.collect(w, func(x): return x is PropsScript.Pickup and x.kind == "container" and x.id == "c_isle_0_2")
	var heart_ok: bool = Game.flag("c_isle_0_2") or (hearts.size() == 1 and Game.cell_of(hearts[0].global_position) == Vector2i(0, 1))
	T.check("veggie: Old Watchtower moved to (0,1) and keeps its heart", nm01.contains("Old Watchtower") and nm01.contains("Lantern Rock") and heart_ok, nm01)
	# the folk
	var folk: Array = T.collect(vi, func(x): return x is Folk)
	var kinds := {}
	for f in folk:
		kinds[f.kind] = true
	T.check("veggie: villagers spawned (25+, 10+ kinds)", folk.size() >= 25 and kinds.size() >= 10, "%d folk, %d kinds" % [folk.size(), kinds.size()])
	# the asparagus islet
	var ai = vi.asparagus
	var asp: Array = T.collect(ai, func(x): return x is Folk and x.kind == "asparagus") if ai else []
	T.check("veggie: asparagus islet with posh asparagus (6+)", ai != null and Game.cell_of(ai.global_position) == Vector2i(0, 2) and asp.size() >= 6, str(asp.size()))
	# the volcano is solid (and climbable): ray down onto the rim
	var rim: Vector3 = vi.to_global(Vector3(vi.VC.x, 80.0, vi.VC.y + vi.RIM_R + 1.0))
	var q := PhysicsRayQueryParameters3D.create(rim, rim - Vector3(0, 90, 0), 1)
	var hit: Dictionary = T.player.get_world_3d().direct_space_state.intersect_ray(q)
	T.check("veggie: volcano rim has collision (y > 40)", hit and hit.position.y > 40.0, str(hit.position.y if hit else -1.0))
	# the rope bridge over the gorge is walkable (planks above the river)
	var br: Array = vi.get_meta("bridge", [])
	var bridge_ok := false
	if br.size() == 2:
		var bm: Vector3 = vi.to_global((br[0] + br[1]) * 0.5 + Vector3(0, 6, 0))
		var bq := PhysicsRayQueryParameters3D.create(bm, bm - Vector3(0, 20, 0), 1)
		var bh: Dictionary = T.player.get_world_3d().direct_space_state.intersect_ray(bq)
		bridge_ok = bh and bh.position.y > bm.y - 9.0
	T.check("veggie: rope bridge planks have collision", bridge_ok)
	# every villager can be talked to
	var talked := true
	for f in [folk[1], folk[5], asp[0] if not asp.is_empty() else folk[2]]:
		T.near(f, Vector3(0, 0.3, 1.8))
		await T.frames(2)
		talked = talked and await T.talk(f)
	T.check("veggie: villagers chat", talked)
	# quest: The Ember Feast
	var sv0: int = Story.stamina_vessels()
	T.near(vi.chief, Vector3(0, 0.3, 1.8))
	await T.frames(2)
	var ok: bool = await T.talk(vi.chief)
	T.check("veggie: chief starts the Ember Feast", ok and Game.flag("vg_quest") and vi.morel.important)
	T.near(vi.morel, Vector3(0, 0.3, -1.6))
	await T.frames(2)
	ok = await T.talk(vi.morel)
	T.check("veggie: Lookout Morel hands over the Ember Pot", ok and Game.flag("vg_ember") and vi.chief.important)
	T.near(vi.chief, Vector3(0, 0.3, 1.8))
	await T.frames(2)
	ok = await T.talk(vi.chief)
	T.check("veggie: feast fire lit, Stamina Vessel", ok and Game.flag("vg_done") and Story.stamina_vessels() == sv0 + 1 and not vi.chief.important, "%d -> %d" % [sv0, Story.stamina_vessels()])
	# the butler's tea heals
	var butler = ai.butler if ai else null
	if butler:
		Game.health = maxi(1, Game.health - 3)
		var h0: int = Game.health
		T.near(butler, Vector3(0, 0.3, 1.8))
		await T.frames(2)
		ok = await T.talk(butler, [0])
		T.check("veggie: Spindleton's tea heals", ok and Game.health > h0, "%d -> %d" % [h0, Game.health])
