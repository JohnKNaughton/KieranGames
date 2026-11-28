extends RefCounted
## Checks for Fort Turtlebury (battle_island.gd, cell 2,0) and Frostbite
## Islet's move to (3,0). Driven by side_steps.gd through
##   await preload("res://scripts/battle_steps.gd").run(T)

const PropsScript = preload("res://scripts/props.gd")


static func run(T) -> void:
	var w = T.world
	var bi = w.battle_isle if "battle_isle" in w else null
	var nm20: String = str(Game.island_names.get(Vector2i(2, 0), ""))
	T.check("battle: Fort Turtlebury built at (2,0)", bi != null and Game.cell_of(bi.global_position) == Vector2i(2, 0) and nm20 == "Fort Turtlebury" and Game.island_kinds.get(Vector2i(2, 0), "") == "siege", nm20)
	# Frostbite Islet: now shares Stormwatch Spire's cell, chest + Gerald's secret kept
	var nm30: String = str(Game.island_names.get(Vector2i(3, 0), ""))
	var ch: Array = T.collect(w, func(x): return x is PropsScript.Chest and x.id == "isle_2_0")
	var ch_ok: bool = ch.size() == 1 and Game.cell_of(ch[0].global_position) == Vector2i(3, 0)
	var rk: Array = T.collect(w, func(x): return x is PropsScript.CrackedRock and x.id == "sec_2_0")
	var rk_ok: bool = Game.flag("sec_2_0") or (rk.size() == 1 and Game.cell_of(rk[0].global_position) == Vector2i(3, 0))
	var g_ok: bool = Game.flag("sec_gerald_thanks") or (w.gerald != null and is_instance_valid(w.gerald) and Game.cell_of(w.gerald.global_position) == Vector2i(3, 0))
	T.check("battle: Frostbite Islet moved to (3,0) with chest + Gerald's secret", nm30.contains("Frostbite Islet") and nm30.contains("Stormwatch Spire") and not nm20.contains("Frostbite") and ch_ok and rk_ok and g_ok, nm30)
	if bi == null:
		return
	T.check("battle: fortress, harbour + siege engines", bi.towers.size() >= 12 and bi.trebs.size() == 3 and bi.siege.size() == 2 and bi.chain != null and bi.rafts.size() == 2, "%d towers" % bi.towers.size())
	T.check("battle: fleet + armies spawn", bi.ships.size() >= 6 and bi.atk_mm.instance_count >= 50 and bi.def_mm.instance_count >= 25, "%d ships" % bi.ships.size())
	var s0: int = bi.shots_fired
	var i0: int = bi.impacts
	var peak := 0
	for k in 160:
		bi.tick(0.05)
		peak = maxi(peak, bi.active_flares())
	T.check("battle: flares fly and land (pooled)", bi.shots_fired > s0 + 20 and bi.impacts > i0 + 10 and peak > 3 and peak <= bi.NP, "fired %d, landed %d, peak %d" % [bi.shots_fired - s0, bi.impacts - i0, peak])
	T.check("battle: the sail-through lane is clear", bi.lane_clear())
	T.check("battle: battle theme registered for the island", Music._kind_theme.has("siege"))
	T.near(bi.npcs[0], Vector3(0, 0.3, 1.6))
	await T.frames(2)
	T.check("battle: Castellan Shelby chats (defenders)", await T.talk(bi.npcs[0]) and Game.flag("bt_met_shelby"))
	T.near(bi.npcs[2], Vector3(0, 0.3, 1.6))
	await T.frames(2)
	T.check("battle: Admiral Gooseberry chats (attackers)", await T.talk(bi.npcs[2]) and Game.flag("bt_met_admiral"))
	var wc: Array = T.collect(bi, func(x): return x is PropsScript.Chest and x.id == "battle_wreck")
	T.check("battle: daring chest on the smouldering wreck", Game.flag("battle_wreck") or wc.size() == 1)
