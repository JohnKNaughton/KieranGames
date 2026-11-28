extends RefCounted
## Checks for Lullaby Island (lullaby_island.gd) and Scarecrow Isle's move to
## (4,1). Driven by side_steps.gd through
##   await preload("res://scripts/lullaby_steps.gd").run(T)

const NPCScript = preload("res://scripts/npc.gd")


static func run(T) -> void:
	var w = T.world
	var li = w.lullaby_isle if "lullaby_isle" in w else null
	T.check("lullaby: island built at (4,2)", li != null and Game.cell_of(li.global_position) == Vector2i(4, 2) and Game.island_names.get(Vector2i(4, 2), "") == "Lullaby Island" and Game.island_kinds.get(Vector2i(4, 2), "") == "lullaby", str(Game.island_names.get(Vector2i(4, 2), "")))
	# Scarecrow Isle: now shares Giant's Bathtub's cell, Crowley kept
	var nm41: String = str(Game.island_names.get(Vector2i(4, 1), ""))
	var cr: Array = T.collect(w, func(x): return x is NPCScript and x.npc_name == "Crowley")
	T.check("lullaby: Scarecrow Isle moved to (4,1) with Crowley", nm41.contains("Scarecrow Isle") and nm41.contains("Giant's Bathtub") and cr.size() == 1 and Game.cell_of(cr[0].global_position) == Vector2i(4, 1), nm41)
	if li == null:
		return
	T.check("lullaby: sheep spawn (+ stile counter)", li.sheep.size() == li.SHEEP_N and li.sheep.all(func(s): return is_instance_valid(s[0]) and s[0].has_node("Body/Eyes")) and li.counter_sheep != null, "%d sheep" % li.sheep.size())
	T.check("lullaby: theme registered", Music._kind_theme.has("lullaby") and str(Music._kind_theme["lullaby"][0]) == "lullaby")
	# lazy river: drop Wren in the channel and watch her drift along it
	var rr: float = (li.RIVER_IN + li.RIVER_OUT) * 0.5
	var start: Vector3 = li.global_position + Vector3(rr, 0.0, 0.0)
	T.tp(start)
	var swim: bool = await T._wait_for(func(): return T.player.swimming, 4.0)
	var p0: Vector3 = T.player.global_position
	var n0: int = li.river_pushes
	await T.wait(1.5)
	var d: Vector3 = T.player.global_position - p0
	T.check("lullaby: lazy river carries a swimmer along", swim and li.river_pushes > n0 and d.z > 1.0, "swim=%s pushes=%d dz=%.2f" % [swim, li.river_pushes - n0, d.z])
	# polish: the river reads as a channel (flow streaks + drifting floaties), the
	# rainbow is a ground-to-ground arc, ambience emitters are in place
	var f0: Vector3 = (li.floaties[0][0] as Node3D).position
	var s0: int = li.flow_ticks
	await T.wait(0.6)
	var f1: Vector3 = (li.floaties[0][0] as Node3D).position
	var fr := Vector2(f1.x, f1.z).length()
	T.check("lullaby: inflatable rings drift round the lazy river", li.floaties.size() == li.FLOATY_N and f0.distance_to(f1) > 0.4 and fr > li.RIVER_IN and fr < li.RIVER_OUT, "moved %.2f r %.1f" % [f0.distance_to(f1), fr])
	await T._wait_for(func(): return li.flow_ticks > s0 + 10, 4.0)   # frames, not seconds: slow headless frames under load
	T.check("lullaby: flow streaks glide along the channel", li.flow_mm.instance_count == li.FLOW_N and li.flow_ticks > s0 + 10, "%d updates" % (li.flow_ticks - s0))
	var ab: AABB = li.rainbow.mesh.get_aabb()
	T.check("lullaby: rainbow is one arc with its feet at the grass (not sunk in the sea)", ab.position.y > li.G - 1.0 and ab.position.y < li.G and ab.end.y > li.G + 15.0, "y %.2f .. %.2f" % [ab.position.y, ab.end.y])
	var groups_ok := true
	for g in ["audio_sheep", "audio_purr", "audio_owl", "audio_chimes", "audio_brook"]:
		var mine: Array = li.get_tree().get_nodes_in_group(g).filter(func(n): return li.is_ancestor_of(n))
		if mine.is_empty():
			groups_ok = false
	T.check("lullaby: ambience emitters (sheep, purrs, owl, chimes, river trickle)", groups_ok)
	T.check("lullaby: the owl only hoots at night", li.owl_hoot.visible == li._night())
