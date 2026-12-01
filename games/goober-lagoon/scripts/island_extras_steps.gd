extends RefCounted
## Checks for the custom islands' extras (isle_extras_*.gd). Driven by
## side_steps.gd through
##   await preload("res://scripts/island_extras_steps.gd").run(T)

const XT = preload("res://scripts/isle_extras.gd")
const Story = preload("res://scripts/story.gd")
const HD = preload("res://scripts/house_decor.gd")
const Trophies = preload("res://scripts/isle_extras_trophies.gd")


static func run(T) -> void:
	var missing: Array = []
	for k in XT.MODS:
		var x = XT.of(T.world, k)
		if x == null or x.npcs.is_empty():
			missing.append(k)
	T.check("extras: every custom island has its extras (%d)" % XT.MODS.size(), missing.is_empty(), str(missing))
	if not missing.is_empty():
		return
	T.player.invuln = 999.0
	await _hoof(T)
	await _disco(T)
	await _sands(T)
	await _zoo(T)
	await _lullaby(T)
	await _monkey(T)
	await _fort(T)
	await _veggie(T)
	# trophies: every one has a decor row and a model
	var bad: Array = []
	for id in HD.DECOR:
		if not str(id).begins_with("xt_trophy_"):
			continue
		var n := Node3D.new()
		Trophies.model(n, str(id))
		if n.get_child_count() == 0 or not HD.is_trophy(str(id)):
			bad.append(id)
		n.free()
	T.check("extras: trophies have decor rows + models", bad.is_empty(), str(bad))
	for q in ["xt_dig", "xt_zoo"]:
		T.check("extras: journal row '%s' shows as done" % q, Story.side_quests().any(func(x): return x["id"] == q and x["state"] == "done"))
	T.check("extras: no mini-game left running", XT.MODS.keys().all(func(k): return not XT.of(T.world, k).busy()))
	await T.idle()


static func _at(T, x, k: String) -> void:
	var n: Node3D = x.npcs[k]
	T.tp(n.global_position + Vector3(0, 0.6, 1.6))
	await T.frames(3)


# ---------------------------------------------------------------- Hoofbeat
static func _hoof(T) -> void:
	var x = XT.of(T.world, "hoof")
	await _at(T, x, "trixie")
	var ok: bool = await T.talk(x.npcs["trixie"], [0])
	T.check("hoof: Trixie needs you on a horse first", ok and not x.busy())
	x.start_show()
	var seq := ["jump1", "jump2", "jump3", "backflip", "sideflip", "long_jump", "dive", "ground_pound"]
	var pts: Array = []
	for m in seq:
		pts.append(x.on_stunt(m))
	var rep: int = x.on_stunt("ground_pound")
	T.check("hoof: combos multiply (x2 on the 2nd trick, capped x5)", int(pts[1]) == 40 and int(pts[4]) == 200 and int(pts[7]) == 150, str(pts))
	T.check("hoof: the same trick twice in a row scores half", rep == 75, str(rep))
	T.check("hoof: unknown moves score nothing", x.on_stunt("sneeze") == 0)
	var score: int = x.st["score"]
	await x.end_show()
	await T.idle()
	T.check("hoof: gold rosette + medals paid", score >= 1100 and Game.flag("xt_stunt_gold") and Game.flag("xt_stunt_bronze") and Game.flag("xt_trophy_stunt"), str(score))
	T.check("hoof: best score kept", int(Game.flags.get("xt_stunt_best", 0)) == score)


# ---------------------------------------------------------------- Disco
static func _disco(T) -> void:
	var x = XT.of(T.world, "disco")
	await _at(T, x, "fernando")
	x.start_dance(7)
	T.check("disco: dance-off locks Wren on the circle", x.busy() and Game.lock_count > 0)
	var seq: Array = x.st["seq"]
	var wrong := "nav_up" if seq[0] != "nav_up" else "nav_down"
	var g0: int = x.press(wrong, x.step_time(0))
	var early: int = x.press(seq[1], x.step_time(1) - 1.0)
	var grades: Array = []
	for k in range(1, x.STEPS):
		grades.append(x.press(seq[k], x.step_time(k) + (0.2 if k == 2 else 0.0)))
	T.check("disco: wrong arrow = miss, early press ignored, on-beat = perfect, late = good", g0 == 2 and early == -1 and int(grades[0]) == 0 and int(grades[1]) == 1, "%d %d %s" % [g0, early, str(grades)])
	var score: int = x.st["score"]
	await x.end_dance()
	await T.idle()
	T.check("disco: 1400+ beats Fernando (shoes trophy)", score == 1450 and Game.flag("xt_dance_won") and Game.flag("xt_trophy_dance") and Game.lock_count == 0, str(score))


# ---------------------------------------------------------------- Spike Sands
static func _sands(T) -> void:
	var x = XT.of(T.world, "sands")
	await _at(T, x, "bea")
	await T.talk(x.npcs["bea"])
	T.check("sands: Bea lends Clicky (quest starts)", Game.flag("xt_dig_on") and Story.quest_state("xt_dig") == "active")
	var s0: Node3D = x.spots["dig0"]
	T.tp(s0.global_position + Vector3(8, 0.6, 0))
	await T.frames(4)
	var far_d: float = x.st.get("near_d", 99.0)
	T.check("sands: can't dig away from the treasure", not s0.can_interact() or far_d > x.DIG_R)
	var found := 0
	for i in x.SPOTS.size():
		var s: Node3D = x.spots["dig%d" % i]
		T.tp(s.global_position + Vector3(0.5, 0.6, 0))
		await T.frames(4)
		if i == 0:
			T.check("sands: Clicky goes BEEPBEEPBEEP on top of a treasure", float(x.st.get("near_d", 99.0)) < x.DIG_R and str((x.bits["beep"] as Label3D).text).begins_with("BEEPBEEP"), str(x.st.get("near_d")))
		if s.can_interact():
			await T.talk(s)
			found += 1
	await T.idle()
	T.check("sands: all six treasures dug, trophy", found == 6 and x.dug_count() == 6 and Game.flag("sq_xt_dig_done") and Game.flag("xt_trophy_dig"), str(found))


# ---------------------------------------------------------------- Zoo
static func _zoo(T) -> void:
	var x = XT.of(T.world, "zoo")
	await _at(T, x, "pim")
	await T.talk(x.npcs["pim"])
	T.check("zoo: Keeper Pim starts The Escape Artists", Story.quest_state("xt_zoo") == "active")
	var n := 0
	for i in x.RUNAWAYS.size():
		var s: Node3D = x.spots["run%d" % i]
		var y: float = T._ray_y(s.global_position)
		if absf(y - s.global_position.y) > 1.5:
			T.check("zoo: runaway %d stands on open ground" % i, false, "spot y %.1f ground %.1f" % [s.global_position.y, y])
		T.tp(s.global_position + Vector3(0, 0.6, 1.2))
		await T.frames(2)
		await T.talk(s)
		if Game.flag("xt_zoo_%d" % i):
			n += 1
	T.check("zoo: all five runaways sent home", n == 5 and x.home_count() == 5)
	await _at(T, x, "pim")
	await T.talk(x.npcs["pim"])
	T.check("zoo: Pim pays + poster trophy, quest done", Game.flag("xt_zoo_paid") and Game.flag("xt_trophy_zoo") and Story.quest_state("xt_zoo") == "done")


# ---------------------------------------------------------------- Lullaby
static func _lullaby(T) -> void:
	var x = XT.of(T.world, "lullaby")
	var ok := true
	for k in 3:
		for sv in [1, 5, 99]:
			var pl: Array = x.plan(k, sv)
			if (pl[0] as Array).count("sheep") != int(str(pl[1][pl[2]])) or (pl[0] as Array).size() <= (pl[0] as Array).count("sheep"):
				ok = false
	T.check("lullaby: each round has decoys and the right answer among the options", ok)
	await _at(T, x, "doreen")
	x.st["seed"] = 5
	x.st["fast"] = true
	var ans := [0]
	for k in 3:
		ans.append(int(x.plan(k, 5)[2]))
	await T.talk(x.npcs["doreen"], ans)
	await T._wait_for(func(): return not x.busy() and not T.hud.dialog_active, 30.0)
	await T.idle()
	T.check("lullaby: counting all three rounds right sends Doreen to sleep", Game.flag("xt_sheep_won") and Game.flag("xt_trophy_sheep") and (x.bits["zz"] as Label3D).visible)


# ---------------------------------------------------------------- Monkeyshine
static func _monkey(T) -> void:
	var x = XT.of(T.world, "monkey")
	await _at(T, x, "bongo")
	x.st["fast"] = true
	await T.talk(x.npcs["bongo"], [0, 0, 1, 2])
	await T._wait_for(func(): return not x.busy() and not T.hud.dialog_active, 30.0)
	await T.idle()
	T.check("monkey: the talent show runs, you judge each act", str(x.st.get("last", [])) == str([10, 7, 4]), str(x.st.get("last")))
	T.check("monkey: judge's fee + Golden Banana", Game.flag("xt_talent_done") and Game.flag("xt_trophy_talent") and Game.lock_count == 0)
	# banana boat race: the start gate only arms after meeting Admiral Nanners
	x.race_step(x.gate_pos(0), true)
	T.check("monkey race: start gate is unarmed until you meet Nanners", not x.busy())
	await _at(T, x, "nanners")
	await T.talk(x.npcs["nanners"])
	x.race_step(x.gate_pos(0), false)
	T.check("monkey race: on foot doesn't start it", not x.busy())
	x.race_step(x.gate_pos(0) + Vector3(3, 0, 2), true)
	T.check("monkey race: sailing the start gate starts it", x.busy() and int(x.st["next"]) == 1)
	x.race_step(x.gate_pos(3), true)
	T.check("monkey race: gates must be taken in order", int(x.st["next"]) == 1)
	for k in range(1, x.GATES):
		x.race_step(x.gate_pos(k), true)
	x.st["pt"] = 41.0
	x.race_step(x.gate_pos(0), true)
	await T.idle()
	T.check("monkey race: finish under par pays + Banana Boat Cup", not x.busy() and Game.flag("xt_race_done") and Game.flag("xt_race_par") and Game.flag("xt_trophy_race") and int(Game.flags.get("xt_race_best", 0)) == 410)
	x.race_step(x.gate_pos(0), true)
	T.check("monkey race: no instant restart at the finish line", not x.busy())


# ---------------------------------------------------------------- Fort Turtlebury
static func _fort(T) -> void:
	var x = XT.of(T.world, "fort")
	await _at(T, x, "gertie")
	x.start_gallery()
	x.st["fast"] = true
	T.check("fort: a shot between decoys splashes", x.hit_index(-0.85) == -1 and x.hit_index(x.DECOYS[2][0]) == 2)
	await x.fire(-0.85)
	for i in x.DECOYS.size():
		await x.fire(float(x.DECOYS[i][0]))
	await T._wait_for(func(): return not x.busy() and not T.hud.dialog_active, 15.0)
	await T.idle()
	T.check("fort: five hits in six shots wins the Golden Glitter Ball", Game.flag("xt_cannon_won") and Game.flag("xt_trophy_cannon") and int(Game.flags.get("xt_cannon_best", 0)) == 5)


# ---------------------------------------------------------------- Veggie
static func _veggie(T) -> void:
	var x = XT.of(T.world, "veggie")
	await _at(T, x, "capo")
	await T.talk(x.npcs["capo"], [0, 3, 3, 2, 2])
	T.check("veggie: a plain dish loses", int(x.st.get("last", 0)) < x.WIN and not Game.flag("xt_cook_won"), str(x.st.get("last")))
	await T.talk(x.npcs["capo"], [0, 2, 0, 0, 0])
	T.check("veggie: pea pods + tomato + corn + flowers wins the Golden Ladle", int(x.st.get("last", 0)) == 25 and Game.flag("xt_cook_won") and Game.flag("xt_trophy_cook"), str(x.st.get("last")))
