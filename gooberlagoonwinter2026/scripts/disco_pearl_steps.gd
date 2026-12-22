extends RefCounted
## Checks for Dolphin Disco Isle's playground and its seven Disco Pearls
## (disco_pearls.gd). Driven by beegee_steps.gd through
##   await preload("res://scripts/disco_pearl_steps.gd").run(T, bi)
## Each challenge is played through programmatically.

const Story = preload("res://scripts/story.gd")


static func run(T, bi) -> void:
	var ds = bi.pearls if "pearls" in bi else null
	T.check("pearls: playground built (tower, bridge, vault, geysers, rings)", ds != null and ds.pearls.size() == 6 and ds.bridge.size() == ds.BRIDGE_N and ds.drums.size() == 4 and ds.geysers.size() == 4 and ds.ring_nodes.size() == 8)
	if ds == null:
		return
	for id in Story.DISCO_PEARLS:
		Game.set_flag("dp_" + id, false)
	for f in ["sq_pearls", "sq_pearls_done", "cos_mirror_cap"]:
		Game.set_flag(f, false)
	var worn := str(Game.flags.get("cosmetic_worn", ""))
	ds._refresh()
	var g0: int = Game.glass
	T.check("pearls: dock sign shows 0 / 7", str(ds.sign_label.text).contains("0 / 7"), str(ds.sign_label.text))
	var base: Vector3 = ds.global_position
	# --- bouncy speaker cone launches Wren
	var l0: int = ds.launches
	var bo: Vector3 = ds.bouncers[0][0]
	T.tp(base + bo + Vector3(0, 0.3, 0))
	var launched: bool = await T._wait_for(func(): return ds.launches > l0, 3.0)
	T.check("pearls: speaker cone launches Wren", launched and T.player.velocity.y > 5.0, "vy %.1f" % T.player.velocity.y)
	await T.wait(1.5)
	# --- 1. Glitter Tower: gold pad starts the clock, top pearl while it runs
	T.check("pearls: tower pearl hidden before the clock", not ds.pearls["tower"].visible)
	T.tp(base + ds.tower_pad + Vector3(0, 0.4, 0))
	var started: bool = await T._wait_for(func(): return ds.tower_t > 0.0, 3.0)
	T.check("pearls: gold pad starts the tower clock", started and ds.pearls["tower"].visible, "t=%.1f" % ds.tower_t)
	T.tp(base + ds.AC + Vector3(0, ds.G + ds.TOWER_TOP + 0.9, 1.2))
	var got: bool = await T._wait_for(func(): return Game.flag("dp_tower"), 4.0)
	T.check("pearls: tower climbed in time -> pearl", got and ds.count() == 1)
	var row: Array = Story.side_quests().filter(func(q): return q["id"] == "pearls")
	T.check("pearls: journal row counts 1/7", row.size() == 1 and str(row[0]["text"]).contains("1/7") and str(ds.sign_label.text).contains("1 / 7"), str(row))
	# --- 2. eight neon rings
	for i in ds.RINGS.size():
		T.tp(base + (ds.RINGS[i] as Vector3) + Vector3(0, -0.6, 0))
		await T._wait_for(func(): return ds.ring_got[i], 1.5)
		T.tp(base + Vector3(0, 6, 40))
		await T.frames(2)
	T.check("pearls: all 8 rings touched, pearl appears", not ds.ring_got.has(false) and ds.pearls["rings"].visible)
	T.tp(base + (ds.pearl_at["rings"] as Vector3) + Vector3(0, -1.0, 0))
	T.check("pearls: ring pearl collected", await T._wait_for(func(): return Game.flag("dp_rings"), 4.0))
	# --- 3. Beat Bridge: the two groups take turns being solid
	var s0: bool = ds.bridge_solid(0)
	var s1: bool = ds.bridge_solid(1)
	var flipped: bool = await T._wait_for(func(): return ds.bridge_solid(0) != s0, 6.0)
	T.check("pearls: beat bridge platforms alternate with the beat", s0 != s1 and flipped and ds.bridge_solid(0) != ds.bridge_solid(1))
	T.tp(base + ds.bridge_end + Vector3(0, 0.8, 0))
	T.check("pearls: beat bridge crossed -> pearl", await T._wait_for(func(): return Game.flag("dp_beat"), 4.0))
	# --- 4. the secret Backstage Grotto
	T.tp(base + (ds.pearl_at["secret"] as Vector3) + Vector3(0, -0.6, 0.6))
	T.check("pearls: secret grotto pearl", await T._wait_for(func(): return Game.flag("dp_secret"), 4.0))
	# --- 5. Spout sprays the four Glitter Geysers
	for k in 4:
		for n in 3:
			ds.geysers[k][0].on_water(T.player)
	T.check("pearls: all four geysers gushing, pearl rises", not ds.geyser_lit.has(false) and ds.pearls["spout"].visible)
	T.tp(base + (ds.pearl_at["spout"] as Vector3) + Vector3(0, -0.6, 0))
	T.check("pearls: geyser pearl collected", await T._wait_for(func(): return Game.flag("dp_spout"), 4.0))
	# --- 6. race Zippy down the boardwalk (a loss first, then a win)
	ds.start_race()
	ds.race_t = ds.RACE_TIME - 0.05
	T.tp(base + Vector3(ds.BW_X0 - 2.0, ds.G + 0.8, ds.BW_Z))
	var lost: bool = await T._wait_for(func(): return ds.race_result == "lost", 3.0)
	T.check("pearls: too slow -> Zippy wins", lost and not Game.flag("dp_race"))
	T.tp(base + Vector3(ds.BW_X0 - 1.0, ds.G + 0.8, ds.BW_Z + 1.0))
	await T.frames(2)
	var sp: Array = T.collect(ds, func(x): return x.has_method("get_prompt") and str(x.get_prompt()) == "Play: Race Zippy")
	T.check("pearls: Zippy offers a race", sp.size() == 1 and await T.talk(sp[0], [0]) and ds.racing)
	T.tp(base + Vector3(ds.BW_X1 + 1.5, ds.G + 0.8, ds.BW_Z))
	await T._wait_for(func(): return ds.race_result == "won", 4.0)
	await T.idle()
	T.check("pearls: beat Zippy to the flag -> pearl", ds.race_result == "won" and Game.flag("dp_race"), ds.race_result)
	# --- 7. ground-pound the four drums in the Bass Drum Vault
	for k in 4:
		var d: Node3D = ds.drums[k][0]
		T.tp(d.global_position + Vector3(0, 3.0, 0))
		await T.frames(2)
		T.player._start_pound()
		await T._wait_for(func(): return ds.drum_on[k], 3.0)
		await T.wait(0.4)
	T.check("pearls: ground pounds press all 4 drums, pearl pops up", not ds.drum_on.has(false) and ds.pearls["pound"].visible, str(ds.drum_on))
	T.tp(base + (ds.pearl_at["pound"] as Vector3) + Vector3(0, -1.0, 0))
	await T._wait_for(func(): return Game.flag("dp_pound"), 4.0)
	await T.idle()
	# --- the counter and the reward
	T.check("pearls: 7/7 -> quest done + Mirror Ball Cap", ds.count() == 7 and Story.quest_state("pearls") == "done" and Game.flag("cos_mirror_cap") and str(ds.sign_label.text).contains("7 / 7"), str(ds.sign_label.text))
	T.check("pearls: each pearl paid rubies", Game.glass >= g0 + 7 * ds.PEARL_PAY, "%d -> %d" % [g0, Game.glass])
	Game.flags["cosmetic_worn"] = worn
	Story.refresh_hat()
	T.tp(base + Vector3(0, 3, 40))
	await T.frames(2)
