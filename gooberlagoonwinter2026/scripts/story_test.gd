extends Node
## Automated story / interaction test. Instances the main scene, skips the
## title, auto-answers dialogs and drives the whole flow by teleporting Wren
## and calling interact() / on_hit() directly. Prints PASS/FAIL per step.
## Run: godot --path <project> res://scenes/story_test.tscn [--headless]

const NPCScript = preload("res://scripts/npc.gd")
const PropsScript = preload("res://scripts/props.gd")
const Enemies = preload("res://scripts/enemies.gd")
const HomeScript = preload("res://scripts/home_island.gd")
const GK = preload("res://scripts/keep_galecrag.gd")
const Grapple = preload("res://scripts/grapple.gd")
const TW = preload("res://scripts/keep_thornwood.gd")
const BombScript = preload("res://scripts/bomb.gd")
const Story = preload("res://scripts/story.gd")
const EM = preload("res://scripts/keep_embermaw.gd")


var main
var hud
var home
var world
var player
var boat
var passes := 0
var fails := 0
var answers: Array = []
var auto_frames := 0
var manual := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	_run()


func _process(_delta: float) -> void:
	# auto-answer dialogs
	if hud == null or manual or not hud.dialog_active:
		auto_frames = 0
		return
	auto_frames += 1
	if auto_frames < 2:
		return
	auto_frames = 0
	if hud.choosing:
		var a: int = 0
		if not answers.is_empty():
			a = answers.pop_front()
		hud.chosen.emit(a)
	else:
		hud.advanced.emit()


# ------------------------------------------------------------------ helpers

func check(step: String, cond: bool, detail: String = "") -> void:
	if cond:
		passes += 1
		print("PASS  ", step)
	else:
		fails += 1
		print("FAIL  ", step, ("   -- " + detail) if detail != "" else "")


func frames(n: int) -> void:
	# One "frame" = one game tick: at least one physics step (where Wren, the
	# helpers and sim/Input presses are read) and then a process pass. Headless
	# runs uncapped, so plain process frames often contained NO physics step and
	# a 2-frame button press could go unseen (flaky coop/pose/move checks).
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true).timeout   # physics-time: game seconds, not wall seconds


## Wait until no dialog is running and nothing holds the game lock.
func idle(timeout: float = 15.0) -> bool:
	var t0 := Game.now()
	var calm := 0
	while Game.now() - t0 < timeout:
		await get_tree().process_frame
		if not hud.dialog_active and Game.lock_count == 0:
			calm += 1
			if calm >= 4:
				return true
		else:
			calm = 0
	print("      (idle timeout: dialog_active=", hud.dialog_active, " lock_count=", Game.lock_count, ")")
	return false


func tp(pos: Vector3) -> void:
	if player.in_boat:
		boat.occupied = false
		boat.sail_up = false
		boat.speed = 0.0
		player.exit_boat(pos)
	else:
		player.global_position = pos
	player.velocity = Vector3.ZERO
	Game.rig.snap()


func near(n: Node3D, off: Vector3 = Vector3(0, 0.3, 1.6)) -> void:
	tp(n.global_position + off)


func talk(n, ans: Array = []) -> bool:
	answers = ans.duplicate()
	n.interact()
	var ok: bool = await idle()
	answers.clear()
	return ok


func collect(root: Node, pred: Callable, out: Array = []) -> Array:
	for c in root.get_children():
		if pred.call(c):
			out.append(c)
		collect(c, pred, out)
	return out


func npc_named(root: Node, n: String):
	for c in collect(root, func(x): return x.get_script() == NPCScript):
		if c.npc_name == n:
			return c
	return null


# ------------------------------------------------------------------ the run

func _run() -> void:
	await frames(3)
	hud = Game.hud
	home = main.home
	world = main.world
	player = Game.player
	boat = Game.boat
	check("boot: main scene built", hud != null and home != null and world != null and player != null and boat != null)
	# skip the title like main._autoshot, then start the story
	hud.title_open = false
	hud.title.visible = false
	get_tree().paused = false
	Game.unlock_time = 0.0
	preload("res://scripts/minigame_ui.gd").allow_retry = false   # UX agent: no "Play again?" choice for the auto-answerer
	main.on_game_start()
	await frames(5)
	check("title skipped, story started", Game.objective == "Talk to Grandma Oona", Game.objective)

	await _home_steps()
	await _boat_steps()
	await _hub_steps()
	await _trader_steps()
	await _island_steps()
	# any-order story: Thornwood first, then Galecrag
	await _thornwood_steps()
	await _embermaw_steps()
	await _galecrag_steps()
	await _citadel_steps()
	await _secret_steps()
	await _windmere_steps()
	await _hoofbeat_steps()
	await _misc_steps()
	await preload("res://scripts/side_steps.gd").run(self)   # side content (content agent)
	await preload("res://scripts/veggie_steps.gd").run(self)   # Veggie Survival Island (veggie agent)
	await _final_steps()

	print("")
	print("==== STORY TEST DONE: %d passed, %d failed ====" % [passes, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _home_steps() -> void:
	# --- Oona
	near(home.oona)
	await frames(2)
	var ok: bool = await talk(home.oona)
	check("Oona: gives telescope", ok and Game.has("telescope") and Game.flag("got_telescope") and Game.slot_item == "telescope")
	check("Oona: objective -> Marlo", Game.objective.contains("Marlo"), Game.objective)
	check("Oona: Marlo flagged important", home.marlo.important and not home.oona.important)
	await talk(home.oona)
	check("Oona: repeat line ok", not hud.dialog_active)
	# the opening "Grandma Oona is waving at you!" nudge waited behind
	# Gullhaven's title card; once she's been talked to it must never show
	var waving := func(e: Dictionary) -> bool: return str(e.get("text", "")).contains("waving at you")
	var shown_late := false
	var t_w := game_t()
	while game_t() - t_w < 12.0 and hud._msg_queue.any(waving):
		shown_late = shown_late or waving.call(hud._msg_cur)
		await frames(1)
	shown_late = shown_late or waving.call(hud._msg_cur)
	check("Oona: opening nudge never shows after her talk", not shown_late and not hud._msg_queue.any(waving), "cur '%s'" % str(hud._msg_cur.get("text", "")))

	# --- dummies before sword do nothing
	var dummies := collect(home, func(x): return x is HomeScript.Dummy)
	check("found 3 dummies", dummies.size() == 3, str(dummies.size()))
	dummies[0].on_hit(1, player.global_position, "sword")
	await frames(2)
	check("dummy ignored before sword", home.dummies_hit.is_empty())

	# --- Marlo
	near(home.marlo)
	ok = await talk(home.marlo)
	check("Marlo: gives sword", ok and Game.has("sword"))
	check("Marlo: objective (0/3)", Game.objective == "Strike the 3 training dummies (0/3)", Game.objective)
	for d in dummies:
		near(d, Vector3(0, 0.3, 1.2))
		d.on_hit(1, player.global_position, "sword")
		d.on_hit(1, player.global_position, "sword")   # double hit shouldn't double count
		await idle()
	check("dummies: dummies_done", Game.flag("dummies_done"), str(home.dummies_hit))
	check("dummies: objective -> lighthouse", Game.objective.contains("lighthouse"), Game.objective)
	check("dummies: Gus important", home.gus.important)
	await talk(home.marlo)

	# --- Gus + crates
	near(home.gus)
	await talk(home.gus)
	check("Gus: talked, no longer important", not home.gus.important)
	var path_crates := collect(home, func(x): return x is PropsScript.Breakable and x.on_broken.is_valid())
	check("found 6 lighthouse crates", path_crates.size() == 6, str(path_crates.size()))
	for c in path_crates:
		c.on_hit(1, player.global_position, "sword")
	await frames(3)
	check("crates: path clear (crates_left == 0)", home.crates_left == 0, str(home.crates_left))
	var others := collect(home, func(x): return x is PropsScript.Breakable and not x.is_queued_for_deletion())
	for c in others:
		c.on_hit(1, player.global_position, "sword")
	await frames(3)
	check("pots/dock crates break", collect(home, func(x): return x is PropsScript.Breakable and not x.is_queued_for_deletion()).is_empty())
	await talk(home.gus)

	# --- Pim (buy a pebble)
	if Game.glass < 1:
		Game.add_glass(5)
	var g0 := Game.glass
	near(home.pim)
	ok = await talk(home.pim, [0])
	check("Pim: buys pebble", ok and Game.has("pebble") and Game.glass == g0 - 1, "glass %d->%d" % [g0, Game.glass])
	await talk(home.pim)

	# --- Nettie race
	near(home.nettie)
	ok = await talk(home.nettie, [0])
	check("Nettie: race started", ok and home.racing)
	g0 = Game.glass
	tp(home.to_global(Vector3(78, 1.3, 4)))
	await frames(5)
	await idle()
	check("Nettie: race won (+20)", Game.flag("race_won") and not home.racing and Game.glass == g0 + 20, "glass %d->%d" % [g0, Game.glass])

	# --- Rook
	var rook = home.rook
	tp(home.to_global(Vector3(6, 11.9, -38)))
	await frames(3)
	ok = await talk(rook)
	check("Rook: gives bow", ok and Game.has("bow") and Game.arrows >= 20)
	check("Rook: objective (0/3)", Game.objective.contains("(0/3)"), Game.objective)
	await talk(rook)
	var targets := collect(home, func(x): return x is PropsScript.Target)
	check("found 3 home targets", targets.size() == 3, str(targets.size()))
	targets[0].on_hit(2, targets[0].global_position, "arrow")
	targets[0].on_hit(2, targets[0].global_position, "arrow")
	await frames(2)
	check("target 1 -> (1/3), no double count", Game.objective.contains("(1/3)") and home.targets_hit == 1, Game.objective)
	targets[1].on_hit(2, targets[1].global_position, "sword")
	check("target ignores sword", home.targets_hit == 1)
	targets[1].on_hit(2, targets[1].global_position, "arrow")
	targets[2].on_hit(2, targets[2].global_position, "arrow")
	# Gloamwing cutscene
	var t0 := Game.now()
	while not Game.flag("rook_taken") and Game.now() - t0 < 40.0:
		await get_tree().process_frame
	await idle()
	check("Gloamwing cutscene finished (rook_taken)", Game.flag("rook_taken"), "after %.1fs" % (Game.now() - t0))
	check("cutscene: objective -> boat", Game.objective == "Run to the boat at the east dock!", Game.objective)
	check("cutscene: control restored", Game.lock_count == 0 and player.state == "normal" and Game.rig.cam.current)
	check("cutscene: Rook gone, bird freed", home.rook == null and home.bird == null and not is_instance_valid(rook))
	await frames(2)
	check("Oona standing on the ground at the dock", _ground_gap(home.oona) < 0.15, "gap %.2f" % _ground_gap(home.oona))
	near(home.oona)
	var hp_ok: bool = await talk(home.oona)
	check("Oona after cutscene", hp_ok and Game.health == Game.max_gems * 2)


func _boat_steps() -> void:
	tp(home.to_global(Vector3(78, 1.3, 2)))
	await frames(3)
	check("boat locked before Old Rudder talk", not boat.unlocked)
	var ok: bool = await talk(boat)
	check("Old Rudder: boat unlocked", ok and boat.unlocked)
	check("Old Rudder: objective -> Windmere", Game.objective.begins_with("Sail to Windmere"), Game.objective)
	boat.interact()
	await frames(3)
	check("board: in boat", player.in_boat and boat.occupied)
	var p0: Vector3 = boat.global_position
	boat.sail_up = true
	await wait(4.0)
	var moved: float = Vector2(boat.global_position.x - p0.x, boat.global_position.z - p0.z).length()
	check("sailing: boat moved", moved > 10.0, "moved %.1f m, speed %.1f" % [moved, boat.speed])
	check("sailing: Wren rides along", player.global_position.distance_to(boat.seat.global_position) < 0.5)
	# put the boat next to Windmere's west dock and go ashore
	boat.sail_up = false
	boat.speed = 0.0
	boat.global_position = world.windmere.boat_moor()
	boat.rotation.y = PI * 0.5
	await wait(0.8)
	check("Windmere: shore found", boat.shore_point != null)
	boat.disembark()
	await wait(0.8)
	check("Windmere: disembarked on land", not player.in_boat and not boat.occupied and player.global_position.y > 0.5 and Game.cell_of(player.global_position) == Vector2i(2, 2), str(player.global_position))
	check("Windmere: cell visited", Game.visited.has(Vector2i(2, 2)))


func _hub_steps() -> void:
	var town_folk := ["Harbormaster Dulcie", "Mama Kettle", "Felix the Bard", "Madame Zola", "Toby"]
	var hub_npcs := collect(world, func(x): return x.get_script() == NPCScript and Game.cell_of(x.global_position) == Vector2i(2, 2) and x.npc_name in town_folk)
	check("found 5 hub NPCs", hub_npcs.size() == 5, str(hub_npcs.size()))
	for n in hub_npcs:
		if n.npc_name == "Mama Kettle":
			continue
		near(n)
		var ok: bool = await talk(n, [0])
		check("hub: talk to " + n.npc_name, ok)
		if n.npc_name == "Harbormaster Dulcie":
			check("Dulcie: keeps_open + objective lists all 3 Keeps", Game.flag("met_dulcie") and Game.flag("keeps_open") and Game.objective.contains("Galecrag") and Game.objective.contains("Thornwood") and Game.objective.contains("Embermaw"), Game.objective)
			check("Dulcie: '!' cleared after talking", not n.important)
			await talk(n)
	# --- shop
	var shop = world.shop_npc
	near(shop)
	Game.add_glass(400)
	Game.arrows = 15
	var g0 := Game.glass
	var ok2: bool = await talk(shop, [0])
	check("shop: 10 arrows", ok2 and Game.arrows == 25 and Game.glass == g0 - 10, "arrows %d glass %d->%d" % [Game.arrows, g0, Game.glass])
	g0 = Game.glass
	var mg := Game.max_gems
	await talk(shop, [1])
	check("shop: Gem Container", Game.max_gems == mg + 1 and Game.flag("c_shop") and Game.glass == g0 - 120, "max_gems %d" % Game.max_gems)
	g0 = Game.glass
	await talk(shop, [1])
	check("shop: container sold out", Game.max_gems == mg + 1 and Game.glass == g0)
	Game.set_flag("fairy_jar", false)
	await talk(shop, [2])
	check("shop: bottled fairy (no more Swift Sail; speed is the Naval Yard's job)", Game.flag("fairy_jar") and Game.sail_level == 0 and Game.glass == g0 - world.FAIRY_PRICE, "glass %d->%d" % [g0, Game.glass])
	g0 = Game.glass
	await talk(shop, [2])
	check("shop: only one fairy at a time", Game.glass == g0)
	Game.set_flag("fairy_jar", false)
	Game.arrows = Game.max_arrows
	g0 = Game.glass
	await talk(shop, [0])
	check("shop: no charge for arrows with full quiver", Game.glass == g0, "glass %d->%d" % [g0, Game.glass])
	await talk(shop, [3])
	check("shop: no bombs without a Bomb Bag", Game.bombs == 0 and not hud.dialog_active)
	await talk(shop, [4])
	check("shop: just looking", not hud.dialog_active)


func _trader_steps() -> void:
	# (isles_fun.gd's activity folk live on the small islands too: not traders)
	var traders := collect(world, func(x): return x.get_script() == NPCScript and Game.island_kinds.get(Game.cell_of(x.global_position), "") == "small" and x.npc_name != "Gerald" and x.get_parent().get_script() != preload("res://scripts/isles_fun.gd"))
	check("found 7 small-island traders", traders.size() == 7, str(traders.size()))
	Game.add_glass(100)
	for n in traders:
		var cell: Vector2i = Game.cell_of(n.global_position)
		var id := "isle_%d_%d" % [cell.x, cell.y]
		near(n, Vector3(0, 0.3, 2.0))
		await frames(2)
		var ok: bool = await talk(n, [0])
		if n.npc_name == "The Duck":
			ok = ok and await talk(n)
			ok = ok and await talk(n)
		check("trader: " + n.npc_name + " (" + id + ")", ok and Game.flag(id), "flag=" + str(Game.flag(id)))
		check("trader: " + n.npc_name + " '!' cleared", not n.important)
		await talk(n, [1])
	check("traders: receipt + portrait", Game.has("receipt") and Game.has("portrait"))


func _island_steps() -> void:
	# --- targets islands
	var tgts := collect(world, func(x): return x is PropsScript.Target)
	check("found 6 island targets", tgts.size() == 6, str(tgts.size()))
	for t in tgts:
		t.on_hit(2, t.global_position, "arrow")
	await frames(2)
	# --- crabs on crab islands
	var crabs := collect(world, func(x): return x is Enemies.Crab and x.on_dead.is_valid())
	check("found 7 shoal crabs", crabs.size() == 7, str(crabs.size()))
	for c in crabs:
		c.on_hit(1, c.global_position + Vector3(1, 0, 0), "roll")
		c.on_hit(5, c.global_position + Vector3(1, 0, 0), "sword")
	var other_crabs := collect(home, func(x): return x is Enemies.Crab)
	other_crabs.append_array(collect(world, func(x): return x is Enemies.Crab and not x.on_dead.is_valid()))
	# crabs other content spawns outside world/home (e.g. landmark sandbars)
	for c in collect(main, func(x): return x is Enemies.Crab and not x.is_queued_for_deletion()):
		if c not in other_crabs:
			other_crabs.append(c)
	for c in other_crabs:
		c.on_hit(1, c.global_position + Vector3(1, 0, 0), "sword")
		c.on_hit(1, c.global_position + Vector3(1, 0, 0), "sword")
		c.on_hit(1, c.global_position + Vector3(1, 0, 0), "sword")
	await frames(3)
	check("all crabs dead", collect(main, func(x): return x is Enemies.Crab and not x.is_queued_for_deletion()).is_empty())
	# --- chests (incl. the ones that just appeared)
	# keeps and Monkeyshine (side_steps opens its treetop chest) test their own chests
	var own := [world.galecrag, world.thornwood, world.monkey_isle, world.get_node_or_null("Orrery")]   # + the Moonwell Orrery (dungeon2_steps.gd)
	var chests := collect(world, func(x): return x is PropsScript.Chest and not str(x.id).begins_with("em_") and own.all(func(o): return o == null or not o.is_ancestor_of(x)))
	# 4 high + 2 target + 2 crab, plus any the content/graphics passes add
	check("found 8+ chests (4 high + 2 target + 2 crab + extras)", chests.size() >= 8, str(chests.size()))
	for c in chests:
		if not c.can_interact():
			continue
		near(c, Vector3(0, 0.5, 1.5))
		var g0 := Game.glass
		var ma := Game.max_arrows
		c.interact()
		await wait(0.7)   # lid tween runs before the reward dialog
		var ok: bool = await idle()
		var got: bool = Game.glass > g0 or Game.max_arrows > ma
		check("chest " + c.id + " " + str(c.reward), ok and Game.flag(c.id) and not c.can_interact() and got, "glass %d->%d" % [g0, Game.glass])
	check("Bellbuoy quiver: max_arrows 40", Game.max_arrows == 40, str(Game.max_arrows))
	# --- sparkles
	var sparks := collect(world, func(x): return x is PropsScript.Sparkle)
	check("found 3 sparkles", sparks.size() == 3, str(sparks.size()))
	for s in sparks:
		var id: String = s.id
		near(s, Vector3(0, 0.4, 0.6))
		await frames(2)
		var g0 := Game.glass
		var mg := Game.max_gems
		s.interact()
		await wait(0.4)
		await idle()
		check("sparkle " + id, Game.flag(id) and (Game.glass > g0 or Game.max_gems > mg), "glass %d->%d gems %d->%d" % [g0, Game.glass, mg, Game.max_gems])
	check("Lonely Palm container collected", Game.flag("c_lonely_palm"))
	# --- heart containers on top of things
	var hearts := collect(main, func(x): return x is PropsScript.Pickup and x.kind == "container" and not x.collected)
	check("found 3 placed heart containers", hearts.size() == 3, str(hearts.size()))
	for h in hearts:
		var id: String = h.id
		var mg := Game.max_gems
		tp(h.global_position + Vector3(0, 0.2, 0))
		await wait(0.3)
		await idle()
		check("heart container " + id, Game.flag(id) and Game.max_gems == mg + 1 and Game.health == Game.max_gems * 2, "max_gems %d" % Game.max_gems)


## Game-time clock (physics ticks): under heavy machine load the engine runs
## fewer physics steps per wall-second, so wall-clock timeouts expired before the
## game had actually played that long (glider / northfront "sail north" flakes).
func game_t() -> float:
	return float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second)


func _wait_for(cond: Callable, timeout: float = 8.0) -> bool:
	var t0 := game_t()
	var w0 := Game.now()
	while game_t() - t0 < timeout and Game.now() - w0 < timeout * 4.0:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _galecrag_steps() -> void:
	var gk = world.galecrag
	var eye_mat0 = gk.keep_node.get_meta("eye").material_override
	check("galecrag: keep built", gk != null and gk.gate != null and gk.checkpoints.size() == 8, str(gk.checkpoints.size()) if gk else "null")
	# --- the Gale Feathers are an optional collectible now
	var fs := collect(world, func(x): return x is PropsScript.Pickup and x.kind == "feather")
	check("galecrag: 3 feathers placed (some grabbed while chest-hunting)", fs.size() + GK.feathers() == 3, "%d left, %d got" % [fs.size(), GK.feathers()])
	var fg0 := Game.glass
	for fe in fs:
		tp(fe.global_position + Vector3(0, 0.2, 0))
		await wait(0.3)
		await idle()
	check("galecrag: feathers give sea glass (+50 bonus for all 3)", GK.feathers() == 3 and Game.glass >= fg0 + 15 * fs.size() + (50 if fs.size() > 0 else 0), "%d -> %d" % [fg0, Game.glass])
	# --- gate opens because the Keeps are open (no feathers needed)
	tp(gk.outside_point())
	await frames(3)
	gk.gate.interact()
	await wait(1.2)
	await idle()
	await wait(1.0)
	check("galecrag: gate unsealed (keeps_open)", Game.flag("galecrag_open") and gk.gate.cs.disabled)
	gk.gate.interact()
	await wait(1.8)
	await idle()
	var lp: Vector3 = gk.to_local(player.global_position)
	check("galecrag: warped inside", Game.flag("gk_entered") and lp.distance_to(Vector3(0, 0.4, 3)) < 2.0, str(lp))
	# --- R1 eyes
	tp(gk.to_global(Vector3(0, 0.5, -18)))
	gk.eyes[0].on_hit(1, player.global_position, "sword")
	check("galecrag: eye ignores sword", not gk.eyes[0].lit)
	for e in gk.eyes:
		e.on_hit(2, e.global_position, "arrow")
	await frames(2)
	check("galecrag: both eyes -> door 1 open", gk.door1.opened and Game.flag("gk_door1"))
	# --- R2 Shell Court
	tp(gk.to_global(Vector3(0, 0.5, -50)))
	await frames(2)
	var shells := collect(gk, func(x): return x is Enemies.Shellbrute)
	var puffs := collect(gk, func(x): return x is Enemies.Puffgust and gk.to_local(x.global_position).z < -46 and gk.to_local(x.global_position).z > -72)
	check("galecrag: court has 2 Shellbrutes + 1 Puffgust", shells.size() == 2 and puffs.size() == 1, "%d %d" % [shells.size(), puffs.size()])
	var sb = shells[0]
	var front: Vector3 = sb.global_position + Vector3(sin(sb.model.rotation.y), 0, cos(sb.model.rotation.y)) * 2.0
	sb.on_hit(3, front, "sword")
	check("galecrag: Shellbrute clangs from the front", sb.hp == 4, str(sb.hp))
	for x in shells:
		x.on_hit(1, x.global_position + Vector3(1, 0, 0), "roll")
		check("galecrag: roll flips Shellbrute", x.flipped > 0.0)
		for i in 4:
			x.on_hit(1, front, "sword")
	puffs[0].on_hit(1, player.global_position, "sword")
	await frames(3)
	check("galecrag: court cleared -> door 2 + chest", gk.court_left == 0 and gk.door2.opened and gk.has_node("GloveChest"))
	var chest = gk.get_node("GloveChest")
	near(chest, Vector3(0, 0.5, 1.5))
	chest.interact()
	await wait(0.7)
	await idle()
	await frames(3)
	check("galecrag: Claw Glove from chest, slotted", Game.has("grapple") and Game.slot_item == "grapple", Game.slot_item)
	check("galecrag: claw glove attached to Wren", player.arm_r.has_node("ClawGlove"))
	Game.use_item("grapple")
	await frames(2)
	check("galecrag: firing the Claw Glove spawns a shot", not get_tree().get_nodes_in_group("grapple_shot").is_empty())
	await _wait_for(func(): return get_tree().get_nodes_in_group("grapple_shot").is_empty() and Game.lock_count == 0, 4.0)
	# --- R3 Hook Gap
	tp(gk.to_global(Vector3(0, 0.5, -81)))
	await frames(3)
	gk.timed_eye.on_grapple(player.global_position)
	check("galecrag: yanked timed eye opens far door", gk.timed_eye.lit and gk.door3.opened)
	var rings := collect(gk, func(x): return x is Grapple.HookRing and not (gk.has_node("PuzzleChimney") and gk.get_node("PuzzleChimney").is_ancestor_of(x)))   # the Gale Chimney ring is optional
	check("galecrag: 3 hook rings", rings.size() == 3, str(rings.size()))
	rings.sort_custom(func(a, b): return a.global_position.z > b.global_position.z)
	for r in rings:
		if gk.to_local(r.global_position).x < -5.0:
			continue   # the secret ledge, checked below
		var shot = Grapple.Shot.new()
		main.add_child(shot)
		shot.start(player, r, r.global_position)
		var done: bool = await _wait_for(func(): return get_tree().get_nodes_in_group("grapple_shot").is_empty(), 4.0)
		await frames(3)
		check("galecrag: zip to ring at z %.0f" % gk.to_local(r.global_position).z, done and player.global_position.distance_to(r.landing()) < 1.2 and Game.lock_count == 0, str(gk.to_local(player.global_position)))
	# eye pops open while Wren is still on the near side of the door: it closes.
	# Put her on the near side explicitly (after the last zip she can drift past
	# z -117, where the door rightly stays open), and re-yank the eye if its 14 s
	# window already ran out during the zips.
	tp(gk.to_global(Vector3(0, 0.5, -81)))
	await frames(2)
	if not gk.timed_eye.lit:
		gk.timed_eye.on_grapple(player.global_position)
		await frames(2)
	gk.timed_eye.left = 0.01
	await _wait_for(func(): return not gk.timed_eye.lit, 1.0)   # condition, not a frame count
	await frames(2)
	check("galecrag: timed eye expires -> door closes", not gk.timed_eye.lit and not gk.door3.opened, "lit=%s open=%s wren z=%.1f" % [gk.timed_eye.lit, gk.door3.opened, gk.to_local(player.global_position).z])
	gk.timed_eye.on_hit(2, gk.timed_eye.global_position, "arrow")
	tp(gk.to_global(Vector3(0, 0.5, -120)))
	gk.timed_eye.left = 0.01
	await _wait_for(func(): return not gk.timed_eye.lit, 1.0)
	await frames(2)
	check("galecrag: passed the door -> it stays open", gk.door3.opened and Game.flag("gk_door3"))
	# falling: the updraft returns Wren to the last checkpoint
	tp(gk.to_global(Vector3(0, -15, -100)))
	await _wait_for(func(): return gk.to_local(player.global_position).y > -2.0, 2.0)
	check("galecrag: fall -> back on a checkpoint", gk.to_local(player.global_position).y > -2.0, str(gk.to_local(player.global_position)))
	# secret ledge
	var secret = collect(gk, func(x): return x is PropsScript.Chest and x.id == "gk_secret")[0]
	var g0 := Game.glass
	near(secret, Vector3(0, 0.5, 1.4))
	secret.interact()
	await wait(0.7)
	await idle()
	check("galecrag: secret ledge chest (+60)", Game.glass == g0 + 60, "%d->%d" % [g0, Game.glass])
	# --- R4 Yank Hall
	var b = gk.block
	tp(gk.to_global(Vector3(0, 0.5, -127)))
	await frames(2)
	b.on_hit(1, gk.to_global(b.position + Vector3(3, 0, 0)), "sword")
	await wait(0.4)
	check("galecrag: cornered block won't shove into the wall", b.position.distance_to(Vector3(-11, 0, -146)) < 0.1, str(b.position))
	for i in 4:
		b.on_grapple(gk.to_global(b.position + Vector3(6, 0, 0)))
		await wait(0.35)
	for i in 5:
		b.on_grapple(gk.to_global(b.position + Vector3(0, 0, 6)))
		await wait(0.35)
	check("galecrag: yanked block onto plate -> door 4", gk.door4.opened and Game.flag("gk_door4"), str(b.position))
	# --- R5 the Nest: Thundertum
	var chick = gk.chick
	tp(gk.to_global(Vector3(0, 0.5, -164)))
	await wait(0.3)
	await idle()
	check("galecrag: boss intro, door shut, boss_active", gk.boss_started and not gk.door_nest.opened and Game.flag("boss_active"))
	player.invuln = 999.0
	for rnd in 3:
		var up: bool = await _wait_for(func(): return chick.state == "fly", 6.0)
		if rnd == 1:
			chick.on_grapple(player.global_position)
		else:
			chick.on_hit(2, player.global_position, "arrow")
		var down: bool = await _wait_for(func(): return chick.state == "stunned", 3.0)
		check("galecrag: round %d chick knocked down" % (rnd + 1), up and down, chick.state)
		chick.on_hit(2, player.global_position, "arrow")
		check("galecrag: arrows don't hurt a stunned chick", chick.round_hits == 0)
		chick.on_hit(1, player.global_position, "sword")
		chick.on_hit(2, player.global_position, "sword")
		await idle()
	await wait(1.0)
	await idle()
	player.invuln = 0.0
	check("galecrag: chick beaten", Game.flag("gk_boss") and not Game.flag("boss_active"))
	check("galecrag: Squall freed and joined", Game.flag("squall_joined") and Game.has("squall"))
	check("galecrag: Squall perched on Wren", player.body_pivot.has_node("SquallPerch"))
	var hc := collect(gk, func(x): return x is PropsScript.Pickup and x.kind == "container" and not x.collected)
	check("galecrag: boss Gem Container", hc.size() == 1)
	if hc.size() == 1:
		var mg := Game.max_gems
		tp(hc[0].global_position + Vector3(0, 0.2, 0))
		await wait(0.3)
		await idle()
		check("galecrag: Gem Container collected", Game.max_gems == mg + 1)
	# --- out, victory
	var drafts := collect(gk, func(x): return x is GK.Updraft and gk.to_local(x.global_position).z < -150)
	check("galecrag: exit updraft in the nest", drafts.size() == 1)
	drafts[0].interact()
	await wait(4.0)
	await idle(30.0)
	check("galecrag: victory -> Wind Sigil, objective points at what's left", Game.flag("galecrag_done") and Game.flag("sigil_galecrag") and Story.sigils() >= 2 and Game.objective == Story.objective() and Game.flag("citadel_risen") == (Story.sigils() == 3), Game.objective)
	check("galecrag: back outside the gate", player.global_position.distance_to(gk.outside_point()) < 2.0)
	var eye: MeshInstance3D = gk.keep_node.get_meta("eye")
	check("galecrag: keep's evil eye went dark", eye.material_override != eye_mat0)
	Game.use_item("squall")
	check("galecrag: Squall hint", await idle())
	near(world.dulcie)
	check("galecrag: Dulcie post-keep banter", await talk(world.dulcie))
	# the Claw Glove now offers the neat way to grab Thornwood's Big Bloom
	var big = world.thornwood.get_node("BigBloom")
	await _wait_for(func(): return big.grown, 6.0)
	tp(world.thornwood.to_global(Vector3(-2, 0.5, -91)))
	await frames(2)
	big.on_grapple(player.global_position)
	var caught: bool = await _wait_for(func(): return BombScript.held() != null, 3.0)
	check("thornwood (revisit): Claw Glove yanks the Big Bloom into Wren's hands", caught and BombScript.held().big)
	if BombScript.held():
		BombScript.held().queue_free()
	tp(world.thornwood.outside_point())
	await frames(3)


func _citadel_steps() -> void:
	if not Game.flag("sigil_embermaw"):
		await Story.keep_cleared("embermaw")
		await idle(20.0)
	check("story: all 3 Sigils, Citadel risen", Story.sigils() == 3 and Game.flag("citadel_risen") and Game.objective == Story.CITADEL_OBJECTIVE, Game.objective)
	await Story.keep_cleared("embermaw")
	check("story: clearing a Keep twice is harmless", Story.sigils() == 3)
	Game.use_item("squall")
	check("story: Squall hint after the Citadel", await idle())
	Game.use_item("compass")
	check("story: compass points at the Citadel", await idle())


func _misc_steps() -> void:
	# --- gull
	var g = Enemies.gull(main, player.global_position + Vector3(0, 10, 0))
	await wait(0.5)
	var g0 := Game.glass
	check("gull spawned", is_instance_valid(g) and g.is_inside_tree())
	g.on_hit(2, player.global_position, "arrow")
	await frames(2)
	check("gull killed (+3)", not is_instance_valid(g) and Game.glass == g0 + 3)
	# --- barrel
	var barrels := collect(main, func(x): return "got" in x and x.has_method("on_hit") and not x.got)
	if barrels.size() > 0:
		g0 = Game.glass
		barrels[0].on_hit(1, Vector3.ZERO, "arrow")
		await frames(2)
		check("barrel shot (+5)", Game.glass == g0 + 5)
	# --- signposts
	var signs := collect(main, func(x): return x is PropsScript.Signpost)
	var all_ok := true
	for s in signs:
		s.interact()
		all_ok = (await idle()) and all_ok
	check("read %d signposts" % signs.size(), all_ok)
	# --- items
	for it in ["pebble", "receipt", "portrait"]:
		Game.use_item(it)
	Game.use_item("telescope")
	await frames(2)
	check("telescope on", player.telescope)
	Game.use_item("telescope")
	await frames(2)
	check("telescope off", not player.telescope)
	# --- menu
	await _press("menu")
	check("menu opened", hud.menu_open and get_tree().paused and hud.menu.visible)
	await _press("nav_down")
	await _press("nav_up")
	var idx: int = hud.menu_entries.find("portrait")
	hud.menu_idx = idx
	hud._draw_menu()
	await _press("confirm")
	check("menu: slot portrait", Game.slot_item == "portrait", Game.slot_item)
	hud.menu_idx = hud.menu_entries.find("@controls")
	hud._draw_menu()
	await frames(2)
	await _press("menu")
	check("menu closed", not hud.menu_open and not get_tree().paused and not hud.menu.visible)
	await wait(0.3)
	# --- map
	await _press("map")
	check("map opened", hud.map_open and hud.map_view.visible and get_tree().paused)
	await frames(3)
	await _press("map")
	check("map closed", not hud.map_open and not get_tree().paused)
	# --- real input: interact + advance a dialog with the actual buttons
	manual = true
	var toby = npc_named(world, "Toby")
	near(toby)
	await wait(0.4)
	await _press("interact")
	check("input: E starts Toby's dialog", hud.dialog_active and not hud.choosing)
	for i in 4:
		if not hud.dialog_active:
			break
		await wait(0.3)
		await _press("confirm")
	await wait(0.5)
	check("input: confirm closes dialog, no re-trigger", not hud.dialog_active and Game.lock_count == 0)
	var felix = npc_named(world, "Felix the Bard")
	near(felix)
	await wait(0.4)
	await _press("interact")
	check("input: Felix asks a question", hud.choosing)
	await wait(0.3)
	await _press("nav_down")
	check("input: nav_down moves choice", hud.choice_idx == 1, str(hud.choice_idx))
	await _press("confirm")
	check("input: choice -> follow-up line", hud.dialog_active and not hud.choosing and hud.text_label.text.contains("Polite clapping"), hud.text_label.text)
	for i in 4:
		if not hud.dialog_active:
			break
		await wait(0.3)
		await _press("confirm")
	await wait(0.5)
	check("input: Felix dialog closed", not hud.dialog_active and Game.lock_count == 0)
	manual = false
	# --- faint on land
	player.invuln = 0.0
	Game.health = 1
	Game.damage(2, player.global_position + Vector3(1, 0, 0))
	await wait(2.0)
	await idle()
	check("faint on land: respawned, healed, unlocked", Game.health == Game.max_gems * 2 and Game.lock_count == 0 and player.state == "normal")
	# --- map/menu from the boat
	tp(world.windmere.dock_point())
	boat.global_position = world.windmere.boat_moor()
	boat.interact()
	await frames(3)
	await _press("map")
	await frames(3)
	await _press("map")
	check("map while in boat", player.in_boat and not hud.map_open)
	player.invuln = 0.0
	Game.health = 1
	Game.damage(2)
	await frames(2)
	check("faint in boat: Old Rudder biscuit", Game.health == Game.max_gems * 2 and player.in_boat and Game.lock_count == 0)
	var bad: Array = []
	for n in collect(main, func(x): return x.get_script() == NPCScript):
		var gap := _ground_gap(n)
		if gap > 0.25:
			bad.append("%s %.2f (on %s)" % [n.npc_name, gap, _ground_what(n)])
	check("all NPCs stand on the ground", bad.is_empty(), str(bad))
	print("      final: max_gems=%d glass=%d arrows=%d/%d items=%s" % [Game.max_gems, Game.glass, Game.arrows, Game.max_arrows, str(Game.items)])


## Press an action at the start of a frame (a timer resume comes after the
## HUD has already processed, which would swallow the just_pressed).
func _press(action: String) -> void:
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame
	# gameplay consumes the buffered press on the next physics tick(s)
	for i in 3:
		await get_tree().physics_frame
	await get_tree().process_frame


## Distance between an NPC's feet and the ground directly under/over them.
func _ground_gap(n: Node3D) -> float:
	var p := n.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -10, 0), 1)
	var hit := n.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 99.0
	return absf(float(hit.position.y) - p.y)


## What the ground ray under an NPC hits (to name the owner of a blocker).
func _ground_what(n: Node3D) -> String:
	var p := n.global_position
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), p + Vector3(0, -10, 0), 1)
	var hit := n.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider == null:
		return "nothing"
	var c: Node = hit.collider
	var sc = c.get_script()
	var par: Node = c.get_parent()
	var psc = par.get_script() if par else null
	return "%s [%s] parent %s [%s]" % [c.name, str(sc.resource_path).get_file() if sc else c.get_class(), str(par.name) if par else "-", str(psc.resource_path).get_file() if psc else "-"]


## Face Wren toward a world point (for real throws).
func face(at: Vector3) -> void:
	var d: Vector3 = at - player.global_position
	player.model.rotation.y = atan2(d.x, d.z)
	player.lock_target = null


## Throws the held bomb and waits for it to actually go off. The fuse runs on
## game time, which can lag far behind real time on a loaded machine.
func _throw_at(at: Vector3, timeout: float = 15.0) -> void:
	face(at)
	var b = BombScript.held()
	if b:
		b.throw()
	await _wait_for(func(): return BombScript.held() == null and get_tree().get_nodes_in_group("bomb").is_empty(), timeout)
	await frames(3)


## Detonate a bomb right at a spot (for checks that aren't about throwing).
func _boom_at(at: Vector3, big: bool = false) -> void:
	var b = BombScript.spawn(at, Vector3.ZERO, 0.01, big)
	await frames(4)
	if is_instance_valid(b):
		b.explode()
	await frames(2)


func _thornwood_steps() -> void:
	var tw = world.thornwood
	check("thornwood: keep built", tw != null and tw.gate != null and tw.gate_flower != null and tw.checkpoints.size() == 6, str(tw.checkpoints.size()) if tw else "null")
	check("thornwood: gate flower awake after Galecrag", not tw.gate_flower.dormant)
	player.invuln = 999.0
	# --- the gate: sword does nothing, a bomb flower burns it
	tp(tw.outside_point())
	await frames(3)
	await idle()
	tw.gate.on_hit(1, player.global_position, "sword")
	check("thornwood: sword doesn't cut the bramble gate", not Game.flag("tw_open"))
	tw.gate.interact()
	await idle()
	near(tw.gate_flower, Vector3(0, 0.3, 1.2))
	await frames(2)
	tw.gate_flower.interact()
	await frames(2)
	var held = BombScript.held()
	check("thornwood: picked the gate bomb flower (lit bomb in hand)", held != null and held.state == "held" and not tw.gate_flower.grown)
	tp(tw.keep_node.to_global(Vector3(0, 0.5, 5.5)))
	await frames(2)
	await _throw_at(tw.gate.global_position + Vector3(0, 3, 0))
	await _wait_for(func(): return Game.flag("tw_open") and tw.gate.cs.disabled, 8.0)
	await wait(1.0)
	await idle()
	check("thornwood: thrown bomb burns the gate (tw_open)", Game.flag("tw_open") and tw.gate.cs.disabled and tw.stalk_out.visible)
	check("thornwood: objective -> climb the stalk", Game.objective.contains("stalk"), Game.objective)
	await wait(4.5)
	check("thornwood: gate flower regrows", tw.gate_flower.grown)
	tw.stalk_out.interact()
	await wait(1.8)
	await idle()
	check("thornwood: climbed inside", Game.flag("tw_entered") and tw.to_local(player.global_position).distance_to(Vector3(0, 0.4, 3)) < 2.0, str(tw.to_local(player.global_position)))
	# --- R0: flower + bramble wall
	var f0 = collect(tw, func(x): return x is PropsScript.BombFlower and tw.to_local(x.global_position).z > -8 and tw.to_local(x.global_position).z < 0)[0]
	near(f0, Vector3(0, 0.3, 1.0))
	await frames(2)
	f0.interact()
	tp(tw.to_global(Vector3(0, 0.5, -4.5)))
	await frames(2)
	await _throw_at(tw.to_global(Vector3(0, 2, -8.3)))
	await _wait_for(func(): return Game.flag("tw_w0") and not is_instance_valid(tw.walls.get("tw_w0")), 8.0)
	check("thornwood: R0 bramble wall burnt", Game.flag("tw_w0") and not is_instance_valid(tw.walls.get("tw_w0")))
	# --- R1: Snapbulbs -> Bomb Bag
	tp(tw.to_global(Vector3(0, 0.5, -16)))
	await frames(3)
	var snaps := collect(tw, func(x): return x is Enemies.Snapbulb and tw.to_local(x.global_position).z > -42)
	check("thornwood: court has 3 Snapbulbs", snaps.size() == 3, str(snaps.size()))
	snaps[0].on_hit(2, player.global_position, "sword")
	check("thornwood: hidden Snapbulb shrugs off the sword", snaps[0].hp == 2 and snaps[0].state == "hide")
	tp(snaps[0].global_position + Vector3(0, 0.5, 3.0))
	var up: bool = await _wait_for(func(): return snaps[0].state == "up" or snaps[0].state == "snap", 3.0)
	check("thornwood: Snapbulb pops up when Wren is close", up, snaps[0].state)
	snaps[0].on_hit(1, player.global_position, "sword")
	snaps[0].on_hit(1, player.global_position, "sword")
	await frames(2)
	check("thornwood: popped-up Snapbulb dies to the sword", not is_instance_valid(snaps[0]) or snaps[0].dead)
	await _boom_at(snaps[1].global_position + Vector3(0, 0.5, 0))
	await _boom_at(snaps[2].global_position + Vector3(0, 0.5, 0))
	await frames(3)
	check("thornwood: bombs blast Snapbulbs out of the ground -> court cleared", Game.flag("tw_court") and tw.has_node("BagChest"))
	var bag = tw.get_node("BagChest")
	near(bag, Vector3(0, 0.5, 1.5))
	bag.interact()
	await wait(0.7)
	await idle()
	await frames(3)
	check("thornwood: Bomb Bag from chest, 10 bombs, slotted", Game.has("bombs") and Game.bombs == 10 and Game.slot_item == "bombs", "%d %s" % [Game.bombs, Game.slot_item])
	check("thornwood: HUD bomb counter", hud.bomb_label.text.contains("10/20"), hud.bomb_label.text)
	tp(tw.to_global(Vector3(0, 0.5, -36)))
	await frames(2)
	Game.use_item("bombs")
	await frames(2)
	check("thornwood: item slot pulls out a lit bomb (-1)", BombScript.held() != null and Game.bombs == 9)
	await _throw_at(tw.to_global(Vector3(0, 2, -40)))
	await _wait_for(func(): return Game.flag("tw_w1"), 8.0)
	check("thornwood: bag bomb burns R1 wall", Game.flag("tw_w1"))
	# self-damage: a bomb at Wren's feet costs half a gem
	player.invuln = 0.0
	player.iframe = 0.0
	var hp := Game.health
	await _boom_at(player.global_position + Vector3(0.5, 0.5, 0))
	check("thornwood: own blast hurts Wren half a gem", Game.health == hp - 1, "%d -> %d" % [hp, Game.health])
	player.invuln = 999.0
	# --- R2: switches
	var s1 = tw.switches[0]
	var s2 = tw.switches[1]
	s1.on_hit(2, player.global_position, "sword")
	s1.on_hit(2, player.global_position, "arrow")
	check("thornwood: buds ignore swords and arrows", not s1.lit)
	var hf = collect(tw, func(x): return x is PropsScript.BombFlower and x.global_position.distance_to(s1.global_position) < 3.0)[0]
	hf.on_hit(2, player.global_position, "arrow")
	await frames(6)
	check("thornwood: arrow -> bomb flower -> high bud blooms", s1.lit and not tw.door2.opened)
	tp(tw.to_global(Vector3(-8, 3.5, -50.5)))
	await frames(3)
	var rb = BombScript.spawn(tw.to_global(Vector3(-8, 3.4, -52.8)), tw.global_basis * Vector3(0, 0, -2.0), 6.0)
	var rolled: bool = await _wait_for(func(): return s2.lit, 6.0)
	check("thornwood: bomb rolls down the ramp, under the bars, into the caged bud", rolled, str(tw.to_local(rb.global_position)) if is_instance_valid(rb) else "exploded")
	check("thornwood: both buds -> door 2 open", tw.door2.opened and Game.flag("tw_door2"))
	var caps := collect(tw, func(x): return x is Enemies.Puffcap and tw.to_local(x.global_position).z < -46 and tw.to_local(x.global_position).z > -72)
	check("thornwood: 2 Puffcaps in the garden", caps.size() == 2, str(caps.size()))
	if caps.size() == 2:
		caps[0].on_hit(1, player.global_position, "sword")
		check("thornwood: Puffcap takes sword hits", caps[0].hp == 2)
		caps[0].on_hit(2, player.global_position, "sword")
		await _boom_at(caps[1].global_position + Vector3(0, 0.5, 0))
		await frames(2)
		check("thornwood: Puffcaps die to sword and bomb", not is_instance_valid(caps[0]) and not is_instance_valid(caps[1]))
	# --- R3: Ironthorn + Big Bloom (Claw Glove)
	tp(tw.to_global(Vector3(0, 0.5, -93)))
	await frames(3)
	var iron = tw.walls.get("tw_w3")
	await _boom_at(iron.global_position + Vector3(0, 1.5, 1.2))
	check("thornwood: a normal bomb doesn't break Ironthorn", is_instance_valid(iron) and not Game.flag("tw_w3"))
	var big = tw.get_node("BigBloom")
	big.on_hit(2, player.global_position, "arrow")
	await frames(2)
	check("thornwood: arrows bounce off the husked Big Bloom", big.grown)
	check("thornwood: no Claw Glove yet (Thornwood first)", not Game.has("grapple"))
	var pillar = tw.get_node("BloomPillar")
	tp(tw.to_global(Vector3(-4, 0.5, -91)))
	await frames(2)
	await _boom_at(pillar.global_position + Vector3(1.9, -2.5, 0))
	var fell: bool = await _wait_for(func(): return collect(main, func(x): return x is BombScript.Bomb and x.big and x.state == "ground").size() > 0, 12.0)
	check("thornwood: bombing the rickety pillar drops the Big Bloom", fell and not big.grown)
	var dropped = collect(main, func(x): return x is BombScript.Bomb and x.big)[0]
	tp(dropped.global_position + Vector3(0, 0.3, 0.8))
	await frames(2)
	dropped.interact()
	check("thornwood: picked up the fallen Big Bloom", BombScript.held() == dropped)
	tp(tw.to_global(Vector3(0, 0.5, -93.5)))
	await frames(2)
	await _throw_at(tw.to_global(Vector3(0, 2, -97.5)))
	await _wait_for(func(): return Game.flag("tw_w3"), 8.0)
	check("thornwood: Big Bloom blasts the Ironthorn", Game.flag("tw_w3"))
	# secret nook
	var rock = collect(tw, func(x): return x is PropsScript.CrackedRock)[0]
	rock.on_hit(2, player.global_position, "sword")
	check("thornwood: cracked rock ignores swords", is_instance_valid(rock) and not Game.flag("tw_secret_rock"))
	await _boom_at(rock.global_position + Vector3(0, 1, 1.5))
	check("thornwood: bomb opens the secret nook", Game.flag("tw_secret_rock") and not is_instance_valid(rock))
	var sc = collect(tw, func(x): return x is PropsScript.Chest and x.id == "tw_secret")[0]
	var g0 := Game.glass
	near(sc, Vector3(0, 0.5, -1.4))
	sc.interact()
	await wait(0.7)
	await idle()
	check("thornwood: secret chest (+50)", Game.glass == g0 + 50, "%d->%d" % [g0, Game.glass])
	# --- R4: Petunia
	var boss = tw.boss
	tp(tw.to_global(Vector3(0, 0.5, -117)))
	await wait(0.3)
	await idle()
	check("thornwood: boss intro, door shut, boss_active", tw.boss_started and not tw.door_arena.opened and Game.flag("boss_active"))
	for ph in 3:
		var open_state := "taunt" if ph == 2 else "open"
		var opened: bool = await _wait_for(func(): return boss.state == open_state, 20.0)
		if ph == 2:
			check("thornwood: phase 3 Petunia spits her own bombs", opened and collect(main, func(x): return x is BombScript.Bomb).size() > 0)
		check("thornwood: phase %d mouth opens" % (ph + 1), opened, boss.state)
		# deterministic: clear Petunia's own spat bombs so only ours gets gulped
		for sb in collect(main, func(x): return x is BombScript.Bomb and x.has_meta("spit")):
			sb.queue_free()
		await frames(1)
		var fb = BombScript.spawn(boss.mouth() + Vector3(0, 1.5, 1.5), Vector3(0, -2, -2), 3.0)
		var gulped: bool = await _wait_for(func(): return boss.state == "gulp" or boss.state == "stunned", 4.0)
		check("thornwood: phase %d bomb swallowed" % (ph + 1), gulped and not is_instance_valid(fb), boss.state)
		# the gulp lasts 1 s of game time; on a loaded machine that can be several real seconds
		var stunned: bool = await _wait_for(func(): return boss.state == "stunned", 8.0)
		boss.hit(2, "arrow")
		check("thornwood: phase %d stunned, arrows don't count" % (ph + 1), stunned and boss.face_hits == 0)
		for i in 3:
			boss.hit_cd = 0.0
			boss.hit(2 if i == 2 else 1, "sword")
		await idle()
		if ph < 2:
			check("thornwood: -> phase %d" % (ph + 2), boss.phase == ph + 2, str(boss.phase))
		if ph == 0:
			check("thornwood: phase 2 summons Snapbulbs", tw.minions.size() == 2)
	await wait(0.5)
	await idle()
	for b in collect(main, func(x): return x is BombScript.Bomb):
		b.queue_free()
	check("thornwood: Petunia beaten (tw_boss), boss_active off", Game.flag("tw_boss") and not Game.flag("boss_active"))
	check("thornwood: exit door open, Fern's cage gone", tw.door_exit.opened and Game.flag("tw_exit"))
	var hc := collect(tw, func(x): return x is PropsScript.Pickup and x.kind == "container" and not x.collected)
	check("thornwood: boss Gem Container", hc.size() == 1)
	if hc.size() == 1:
		var mg := Game.max_gems
		tp(hc[0].global_position + Vector3(0, 0.2, 0))
		await wait(0.3)
		await idle()
		check("thornwood: Gem Container collected", Game.max_gems == mg + 1)
	# --- R5: Rook's cell
	tp(tw.to_global(Vector3(0, 0.5, -149)))
	await wait(0.4)
	await idle(30.0)
	check("thornwood: cell scene + Rook's carving read", Game.flag("tw_cell_seen") and Game.flag("tw_carving"))
	near(tw.fern, Vector3(0, 0.3, -1.6))
	await frames(2)
	check("thornwood: Fern's goodbye", await talk(tw.fern) and Game.flag("tw_fern") and tw.fern == null)
	check("thornwood: Fern is back in Windmere", world.fern_npc != null and is_instance_valid(world.fern_npc))
	var cc = collect(tw, func(x): return x is PropsScript.Chest and x.id == "tw_compass")[0]
	near(cc, Vector3(0, 0.5, 1.5))
	cc.interact()
	await wait(0.7)
	await idle()
	check("thornwood: Grandpa's compass", Game.has("compass"))
	Game.use_item("compass")
	check("thornwood: compass hint", await idle())

	# --- save captures Thornwood state, and a rebuilt keep respects it
	var sp: String = Game.SAVE_PATH
	var st: bool = Game.started
	Game.SAVE_PATH = "user://story_test_save.json"
	Game.started = true
	Game.save_game()
	var d: Dictionary = Game._read_save()
	check("save: bombs + Thornwood flags saved", int(d.get("bombs", -1)) == Game.bombs and d.get("flags", {}).get("tw_boss", false) and "compass" in d.get("items", []))
	Game.delete_save()   # also clears the .bak / .tmp the save leaves behind
	Game.SAVE_PATH = sp
	Game.started = st
	var tw2 = TW.new()
	world.add_child(tw2)
	var dummy_keep := Node3D.new()
	var dummy_isle := Node3D.new()
	world.add_child(dummy_isle)
	dummy_isle.add_child(dummy_keep)
	tw2.setup(dummy_keep)
	await frames(2)
	var no_walls: bool = collect(tw2, func(x): return x is TW.BrambleWall).is_empty()
	check("continue: rebuilt Thornwood has no walls, open doors, no boss", no_walls and tw2.door2.opened and tw2.door_exit.opened and tw2.boss == null and tw2.fern == null and tw2.switches[0].lit and tw2.has_node("BagChest") and tw2.stalk_out.visible and not tw2.gate.can_interact())
	tw2.queue_free()
	dummy_isle.queue_free()
	await frames(2)
	# --- out: victory
	var vines := collect(tw, func(x): return x is TW.Stalk and tw.to_local(x.global_position).z < -140)
	check("thornwood: exit stalk in the cell", vines.size() == 1)
	vines[0].interact()
	await wait(4.0)
	await idle(40.0)
	check("thornwood: victory -> 1st Wind Sigil, objective lists Galecrag + Embermaw", Game.flag("tw_done") and Game.flag("sigil_thornwood") and Story.sigils() == 1 and Game.objective.contains("Galecrag") and Game.objective.contains("Embermaw"), Game.objective)
	check("thornwood: back outside the gate", player.global_position.distance_to(tw.outside_point()) < 2.0)
	near(world.dulcie)
	check("thornwood: Dulcie post-Thornwood", await talk(world.dulcie))
	# --- shop sells bombs now
	near(world.shop_npc)
	Game.add_glass(50)
	Game.bombs = 3
	var b0 := Game.bombs
	g0 = Game.glass
	await talk(world.shop_npc, [3])
	check("shop: 5 bombs for 15 glass", Game.bombs == b0 + 5 and Game.glass == g0 - 15, "%d %d" % [Game.bombs, Game.glass])
	# --- pots drop bombs once you own the bag
	var got_bomb_drop := false
	for i in 40:
		PropsScript.drop(player.global_position + Vector3(0, 0.5, 30), "random")
	for pk in collect(main, func(x): return x is PropsScript.Pickup and x.kind == "bombs"):
		got_bomb_drop = true
		pk.queue_free()
	check("drops: random drops include bombs", got_bomb_drop)
	player.invuln = 0.0


func _secret_steps() -> void:
	player.invuln = 999.0
	var orr: Node = world.get_node_or_null("Orrery")   # the Moonwell Orrery tests its own cracks (dungeon2_steps.gd)
	var rocks := collect(main, func(x): return x is PropsScript.CrackedRock and (orr == null or not orr.is_ancestor_of(x)))
	check("secrets: 3 overworld cracked rocks", rocks.size() == 3, str(rocks.size()))
	for r in rocks:
		var id: String = r.id
		near(r, Vector3(0, 0.3, 3.5))
		await frames(2)
		r.interact()
		await idle()
		await _boom_at(r.global_position + Vector3(0, 1, 2.0))
		await wait(0.2)
		await idle()
		check("secret rock " + id + " blown up", Game.flag(id) and not is_instance_valid(r))
	var hc := collect(world, func(x): return x is PropsScript.Pickup and x.kind == "container" and not x.collected and x.id == "c_sec_0_1")
	check("secret: Lantern Rock Gem Container revealed", hc.size() == 1)
	if hc.size() == 1:
		var mg := Game.max_gems
		tp(hc[0].global_position + Vector3(0, 0.2, 0))
		await wait(0.3)
		await idle()
		check("secret: Lantern Rock Gem Container collected", Game.max_gems == mg + 1)
	near(world.gerald, Vector3(0, 0.3, 1.5))
	await frames(2)
	var g0 := Game.glass
	check("secret: Gerald freed and thankful (+40)", await talk(world.gerald) and Game.flag("sec_gerald_thanks") and Game.glass == g0 + 40)
	var stash = collect(home, func(x): return x is PropsScript.Chest and x.id == "rook_stash")[0]
	near(stash, Vector3(0, 0.5, 1.5))
	g0 = Game.glass
	stash.interact()
	await wait(0.7)
	await idle()
	check("secret: Rook's stash chest (+50)", Game.glass == g0 + 50)
	# --- sea mines
	var mines := collect(world, func(x): return x is PropsScript.SeaMine)
	check("sea: 6 bramble mines near Thornwood", mines.size() == 6, str(mines.size()))
	tp(world.windmere.dock_point())
	await _boom_at(mines[0].global_position + Vector3(0, 0.6, 0))
	await frames(2)
	check("sea: a bomb clears a mine", not is_instance_valid(mines[0]))
	# bombs from the boat: lob ahead, splash, go off
	boat.global_position = world.windmere.boat_moor()
	boat.interact()
	await frames(3)
	Game.bombs = 5
	Game.use_item("bombs")
	await frames(2)
	var bb = BombScript.held()
	bb.throw()
	var wr: WeakRef = weakref(bb)
	bb = null
	var floated: bool = await _wait_for(func(): return wr.get_ref() == null or wr.get_ref().state == "float", 3.0)
	var boom: bool = await _wait_for(func(): return wr.get_ref() == null, 3.0)
	check("boat: lobbed bomb lands in the sea and goes off", floated and boom and Game.bombs == 4)
	tp(world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await frames(3)
	player.invuln = 0.0
	print("      thornwood: max_gems=%d bombs=%d glass=%d" % [Game.max_gems, Game.bombs, Game.glass])

# ------------------------------------------------------------------ Windmere (WORLD agent)

func _ray_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 120.0, at.z), Vector3(at.x, -10.0, at.z), 1)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else -99.0


func _windmere_steps() -> void:
	var wm = world.windmere
	check("windmere: built", wm != null and world.hub_node == wm)
	var c: Vector3 = wm.global_position
	check("windmere: much bigger (ground at r=110)", _ray_y(c + Vector3(110, 0, 0)) > 1.5 and _ray_y(c + Vector3(0, 0, -110)) > 1.5, "%.2f" % _ray_y(c + Vector3(110, 0, 0)))
	check("windmere: lookout hill is high", _ray_y(c + wm.LOOKOUT) > wm.LOOKOUT_TOP - 0.5, "%.2f" % _ray_y(c + wm.LOOKOUT))
	check("windmere: west dock end is solid", absf(_ray_y(c + Vector3(-150, 0, wm.WEST_DOCK_Z)) - 1.0) < 0.1)
	check("windmere: stable dock end is solid", absf(_ray_y(c + wm.SE_DIR * 148.0) - 1.0) < 0.1)
	var names := {}
	for h in wm.horses:
		names[h.horse_name] = true
	check("windmere: 5+ stable horses with distinct names", wm.horses.size() >= 5 and names.size() == wm.horses.size(), str(names.keys()))
	var looks := {}
	for h in wm.horses:
		looks[str(h.look)] = true
	check("windmere: every horse looks different", looks.size() == wm.horses.size())
	# Clementine
	var cl = npc_named(world, "Clementine")
	check("windmere: Clementine at the stable", cl != null and cl.important)
	near(cl)
	check("Clementine: intro + tutorial", await talk(cl) and Game.flag("met_clementine") and not cl.important)
	for a in 4:
		check("Clementine: option %d" % a, await talk(cl, [a]))
	# pastoral folk
	var oats = npc_named(world, "Farmer Oats")
	near(oats)
	var g0 := Game.glass
	check("Farmer Oats: +15", await talk(oats) and Game.glass == g0 + 15 and Game.flag("wm_oats"))
	check("Farmer Oats: repeat", await talk(oats) and Game.glass == g0 + 15)
	var bea = npc_named(world, "Bea the Beekeeper")
	near(bea)
	Game.health = 1
	check("Bea: honey heals", await talk(bea) and Game.health == Game.max_gems * 2 and Game.flag("wm_bea"))
	# Lambert the lamb favor
	var pip = npc_named(world, "Pip the Shepherd")
	near(pip)
	check("Pip: asks for Lambert", await talk(pip) and Game.flag("wm_lamb_asked") and wm.lamb.important)
	tp(wm.lamb.global_position + Vector3(0, 0.3, 1.4))
	await frames(2)
	check("Lambert: on Lookout Hill", wm.lamb.global_position.y > c.y + wm.LOOKOUT_TOP - 0.5)
	check("Lambert: found", await talk(wm.lamb) and Game.flag("wm_lamb_found") and wm.lamb.global_position.y < c.y + 4.0)
	near(pip)
	g0 = Game.glass
	check("Pip: reward +30", await talk(pip) and Game.flag("wm_lamb_done") and Game.glass == g0 + 30 and not pip.important)


# ------------------------------------------------------------------ Hoofbeat Isle (WORLD agent)

func _hoofbeat_steps() -> void:
	var hb = world.hoofbeat
	check("hoofbeat: replaces Gull's Rest at (3,4)", hb != null and Game.island_names.get(Vector2i(3, 4), "") == "Hoofbeat Isle" and Game.cell_of(hb.global_position) == Vector2i(3, 4))
	check("hoofbeat: start, finish, 3 checkpoints", hb.gates.has("start") and hb.gates.has("finish") and hb.gates.has("cp0") and hb.gates.has("cp1") and hb.gates.has("cp2"))
	check("hoofbeat: 8-12 obstacles", hb.OBSTACLES.size() >= 8 and hb.OBSTACLES.size() <= 12)
	check("hoofbeat: rental horses", hb.rentals.size() >= 2)
	check("hoofbeat: dock end is solid", absf(_ray_y(hb.global_position + hb.DOCK_DIR * 100.0) - 1.0) < 0.1)
	near(hb.host)
	check("Colonel Canter: intro", await talk(hb.host) and Game.flag("hb_met") and not hb.host.important)
	for a in 4:
		check("Colonel Canter: option %d" % a, await talk(hb.host, [a]))
	var gate = func(k: String) -> Vector3: return hb.gates[k].global_position + Vector3(0, 0.3, 0)
	var before = func(k: String) -> Vector3: return hb.gates[k].global_position - hb.gates[k].global_basis.z * 8.0 + Vector3(0, 0.3, 0)
	# on foot: nothing happens
	hb.force_riding = false
	tp(before.call("start"))
	await frames(2)
	tp(gate.call("start"))
	await frames(3)
	check("course: on foot doesn't start the clock", not hb.running)
	# mounted: ride through START
	hb.force_riding = true
	tp(before.call("start"))
	await frames(2)
	tp(gate.call("start"))
	await frames(3)
	check("course: riding through START starts the clock", hb.running and hb.next_cp == 0)
	hb.course_checkpoint(1)
	check("course: checkpoints only count in order", hb.next_cp == 0)
	hb.course_finish()
	check("course: finish needs all checkpoints", hb.running)
	for i in 3:
		tp(before.call("cp%d" % i))
		await frames(2)
		tp(gate.call("cp%d" % i))
		await frames(2)
	check("course: 3 checkpoints by riding through", hb.next_cp == 3, str(hb.next_cp))
	check("course: HUD timer shows", hud.timer_label.text.contains("CP 3/3"), hud.timer_label.text)
	hb.elapsed = hb.BRONZE_T - 1.0
	var g0 := Game.glass
	tp(before.call("finish"))
	await frames(2)
	tp(gate.call("finish"))
	await frames(3)
	await idle()
	check("course: bronze (+20)", Game.flag("hb_bronze") and not Game.flag("hb_silver") and Game.glass == g0 + 20 and not hb.running, "glass %d->%d" % [g0, Game.glass])
	check("course: timer cleared", hud.timer_label.text == "")
	# dismounting cancels a run
	hb.course_start()
	hb.force_riding = false
	await frames(3)
	check("course: dismount disqualifies", not hb.running)
	hb.force_riding = true
	# silver, then gold
	hb.course_start()
	for i in 3:
		hb.course_checkpoint(i)
	hb.elapsed = hb.SILVER_T - 1.0
	g0 = Game.glass
	hb.course_finish()
	await idle()
	check("course: silver (+50)", Game.flag("hb_silver") and not Game.flag("hb_gold") and Game.glass == g0 + 50)
	hb.course_start()
	for i in 3:
		hb.course_checkpoint(i)
	hb.elapsed = hb.GOLD_T - 2.0
	g0 = Game.glass
	var mg := Game.max_gems
	hb.course_finish()
	await idle()
	check("course: gold (+100, Gem Container)", Game.flag("hb_gold") and Game.glass == g0 + 100 and Game.max_gems == mg + 1 and Game.flag("c_hoofbeat"), "glass %d->%d gems %d" % [g0, Game.glass, Game.max_gems])
	check("course: golden horse is yours", Game.flag("hb_golden_horse") and hb.golden_horse != null and is_instance_valid(hb.golden_horse) and hb.golden_horse.look.get("fancy", false))
	check("course: 3 trophies on the podium", hb.trophies.size() == 3)
	hb.course_start()
	for i in 3:
		hb.course_checkpoint(i)
	hb.elapsed = 10.0
	g0 = Game.glass
	hb.course_finish()
	await idle()
	check("course: gold again pays nothing", Game.glass == g0 and Game.max_gems == mg + 1)
	check("course: best time kept", absf(float(Game.flags.get("hb_best_time", 0.0)) - 10.0) < 0.01)
	# trick shot: all three targets during one ride
	hb.course_start()
	check("course: targets reset for a new ride", hb.targets.all(func(x): return not x.hit))
	g0 = Game.glass
	for tg in hb.targets:
		tg.on_hit(2, tg.global_position, "arrow")
	check("course: trick shot bonus (+30)", Game.flag("hb_trick") and Game.glass == g0 + 30)
	hb.course_cancel("test")
	hb.force_riding = false
	# Continue rebuilds from flags: a fresh copy shows the trophies and the chest
	var hb2 = hb.get_script().new()
	hb2.position = Vector3(0, -600, 0)
	world.add_child(hb2)
	hb2.build(world)
	check("restore: trophies + target chest rebuilt", hb2.trophies.size() == 3 and hb2.chest_spawned and hb2.golden_horse == null)
	hb2.queue_free()
	var wm = world.windmere
	wm.spawn_golden()
	check("restore: golden horse boards at Windmere's stable", wm.golden_horse != null and is_instance_valid(wm.golden_horse))
	await frames(2)


# ------------------------------------------------------------------ FINAL: citadel, the Gloam, ending

func _final_steps() -> void:
	var cit = world.get_node_or_null("Citadel")
	check("citadel: node exists, hidden (whirlpool only)", cit != null and (Game.flag("citadel_up") or cit.fort == null))
	if cit == null:
		return
	player.invuln = 999.0
	for k in ["galecrag", "thornwood", "embermaw"]:
		Game.set_flag("sigil_" + k)
	Game.set_flag("citadel_risen")
	for it in ["bow", "sword", "grapple", "bombs"]:
		Game.give_item(it, false)
	Game.bombs = 10
	Game.arrows = 20
	boat.unlocked = true
	tp(cit.CENTER + Vector3(-100, 0, -100))
	boat.global_position = cit.CENTER + Vector3(-100, 0, -100)
	boat.board()
	await frames(3)
	await _wait_for(func(): return Game.flag("citadel_up"), 40.0)
	await idle(20.0)
	check("citadel: rose out of the sea", Game.flag("citadel_up") and cit.fort != null and absf(cit.fort.position.y) < 0.01, "up=%s y=%s" % [Game.flag("citadel_up"), str(cit.fort.position.y) if cit.fort else "none"])
	check("citadel: boat parked outside the walls", Vector2(boat.global_position.x - cit.CENTER.x, boat.global_position.z - cit.CENTER.z).length() > 55.0)
	# sail in from the dock until Old Rudder bumps the island: there must be a beach to step onto
	var dk: Vector3 = cit.dock_point()
	var shore = null
	for r in [60.0, 58.0, 56.0, 54.0]:
		boat.global_position = cit.CENTER + (dk - cit.CENTER).normalized() * r
		await frames(2)
		shore = boat._find_shore()
		if shore != null:
			break
	check("citadel: a beach to go ashore near the dock", shore != null)
	boat.global_position = dk
	# --- gate court: shoot both eyes
	tp(cit.gate_point())
	await frames(3)
	for e in cit.eyes:
		e.on_hit(2, player.global_position, "arrow")
	await frames(3)
	await idle()
	check("citadel: eyes open the gate", Game.flag("cit_gate") and cit.gate_door.opened)
	# --- the Gloam
	tp(cit.arena_point())
	await frames(4)
	if cit.boss.phase == 0:
		cit.start_boss()
	await idle(20.0)
	var b = cit.boss
	check("gloam: phase 1 (shadow Gloamwing)", b.phase == 1 and Game.flag("boss_active") and Game.flag("final_boss_active"))
	b.on_hit(2, player.global_position, "arrow")
	check("gloam: arrow knocks it down", b.state == "down")
	for i in 3:
		b.hit_cd = 0.0
		b.on_hit(2, player.global_position, "sword")
	await idle(20.0)
	await _wait_for(func(): return b.phase == 2 and not b.busy, 5.0)
	check("gloam: phase 2 (shadow Old Rudder)", b.phase == 2 and Game.flag("cit_boss1") and b.is_in_group("bomb_eater"))
	b.mouth_open = true
	b.t = 3.5
	var bomb = BombScript.spawn(b.mouth.global_position, Vector3.ZERO, 5.0)
	var sw1: bool = b.try_swallow(bomb)
	bomb.queue_free()
	await frames(2)
	b.debug_clear_phase()
	await idle(20.0)
	await _wait_for(func(): return b.phase == 3 and not b.busy, 5.0)
	check("gloam: bomb swallowed, phase 3 (storm heart)", sw1 and b.phase == 3 and Game.flag("cit_boss2"))
	b.on_hit(2, player.global_position, "sword")
	check("gloam: heart shielded until seals break", b.hits == 0)
	b.on_hit(2, player.global_position, "arrow")
	b.on_grapple(player.global_position)
	b.on_hit(4, player.global_position, "bomb")
	b.on_frost(b.global_position, Vector3.DOWN)   # what the Rime Rod's bolt calls
	for i in 3:
		b.hit_cd = 0.0
		b.on_hit(2, player.global_position, "sword")
	await _wait_for(func(): return Game.flag("gloam_beaten"), 5.0)
	await idle(30.0)
	check("gloam: beaten, boss flags cleared", Game.flag("gloam_beaten") and not Game.flag("boss_active") and not Game.flag("final_boss_active"))
	# --- Rook + ending (credits sped up)
	# the victory explosions + dialog run before the cocoon drifts down
	await _wait_for(func(): return collect(cit, func(x): return x.has_method("get_prompt") and x.get_prompt() == "Free Rook!").size() > 0, 20.0)
	await idle(20.0)
	var spots := collect(cit, func(x): return x.has_method("get_prompt") and x.get_prompt() == "Free Rook!")
	check("rook: cocoon spot appears", spots.size() == 1)
	if spots.size() == 1:
		spots[0].interact()
	await _wait_for(func(): return Game.flag("rook_rescued"), 5.0)
	check("rook: rescued", Game.flag("rook_rescued"))
	await _wait_for(func(): return home.has_node("Homecoming"), 30.0)
	check("ending: homecoming party built with guests", home.has_node("Homecoming") and collect(home.get_node("Homecoming"), func(x): return x.get_script() == NPCScript).size() >= 10)
	await _wait_for(func(): return Game.flag("ending_done"), 240.0)
	await idle(10.0)
	check("ending: credits rolled, back to free play", Game.flag("ending_done") and Game.lock_count == 0 and player.state == "normal" and Music.force_track == "", "lock=%d state=%s track=%s" % [Game.lock_count, player.state, Music.force_track])
	check("ending: Rook waits at the lighthouse", home.has_node("PostgameRook") and not home.has_node("Homecoming"))
	await frames(2)
	check("ending: Rook left the Citadel arena", npc_named(cit, "Rook") == null)
	check("ending: no boss flags or boss music left over", not Game.flag("boss_active") and not Game.flag("final_boss_active") and Music.force_track == "")
	check("climb: dungeons + Citadel are no-climb zones", world.galecrag.has_meta("no_climb") and world.thornwood.has_meta("no_climb") and world.embermaw.has_meta("no_climb") and cit.fort.has_meta("no_climb"))
	# optional Keep puzzle annexes (puzzle fork): built, rewarded, switches work
	for pz in [[world.galecrag, "PuzzleChimney", "ChimneyChest", "gk_chimney"], [world.thornwood, "PuzzleTerrace", "TerraceChest", "tw_sprouts"], [world.embermaw, "PuzzleVault", "VaultChest", "em_vault"]]:
		var pr: Node = pz[0].get_node_or_null(pz[1])
		var pch: Node = pr.get_node_or_null(pz[2]) if pr else null
		check("puzzle: %s built with its shard chest" % pz[1], pch != null and str(pch.get("shard")) == pz[3] and pz[3] in preload("res://scripts/story.gd").SHARDS)
	var terr: Node = world.thornwood.get_node_or_null("PuzzleTerrace")
	if terr:
		var psw: Array = collect(terr, func(x): return x.is_in_group("pound_switch"))
		if psw.size() > 0:
			psw[0].on_hit(1, psw[0].global_position + Vector3(0, 1, 0), "pound")
		check("puzzle: thumping a Terrace stump raises its pillar", psw.size() == 3 and Game.flag("tw_pz_p0"))
		terr.sprout.on_water(player)
		terr.sprout.on_water(player)
		terr.sprout.on_water(player)
		terr.sprout.on_water(player)
		check("puzzle: soaking the Thirsty Sprout grows the beanstalk", Game.flag("tw_pz_sprout") and terr.leaves[0].collision_layer == 1)
	var vlt: Node = world.embermaw.get_node_or_null("PuzzleVault")
	if vlt:
		vlt.switches[0].on_hit(1, vlt.switches[0].global_position + Vector3(0, 1, 0), "pound")
		check("puzzle: thumping the Vault stump raises the stepping stones", vlt.up and vlt.switches[1].down)
	player.invuln = 0.0


# ------------------------------------------------------------------ Embermaw (EMBERMAW agent)

func _embermaw_steps() -> void:
	var em = world.embermaw
	check("embermaw: keep built", em != null and em.gate != null and em.lava_hall != null and em.checkpoints.size() == 4)
	if em == null:
		return
	var was_open: bool = Game.flag("keeps_open")
	Game.set_flag("keeps_open", false)
	em.gate._refresh()
	check("embermaw: gate sealed before keeps_open", not em.gate.cs.disabled and em.gate.seal.visible and em.gate.get_prompt() == "Examine the seal")
	tp(em.outside_point())
	em.gate.interact()
	await idle()
	Game.set_flag("keeps_open", true)
	await frames(2)
	check("embermaw: gate opens with keeps_open", em.gate.cs.disabled and not em.gate.seal.visible)
	em.gate.interact()
	await wait(1.8)
	await idle()
	check("embermaw: warped inside", Game.flag("em_entered") and em.to_local(player.global_position).distance_to(Vector3(0, 0.4, 3)) < 2.0, str(em.to_local(player.global_position)))
	var chest = em.get_node("RodChest")
	near(chest, Vector3(0, 0.5, 1.5))
	chest.interact()
	await wait(0.7)
	await idle()
	check("embermaw: Rime Rod from chest", Game.has("icerod"))
	Game.slot_item = "icerod"
	Game.use_item("icerod")
	await frames(2)
	check("embermaw: firing the rod spawns a frost bolt", not get_tree().get_nodes_in_group("frost_bolt").is_empty())
	await wait(1.5)
	check("embermaw: rod visual on Wren", player.body_pivot.has_node("RimeRod"))
	# --- lava hall
	var lava = em.lava_hall
	for s in lava.slabs():
		s.queue_free()
	await frames(2)
	lava.on_frost(lava.global_position + Vector3(0, -1.2, 0), Vector3.DOWN)
	var sl: Array = lava.slabs()
	check("embermaw: frost freezes lava into an ice slab", sl.size() == 1 and sl[0].collision_layer == 1)
	if sl.size() == 1:
		sl[0].life = 0.2
		await wait(0.5)
		check("embermaw: ice slab melts back", not is_instance_valid(sl[0]))
	var h0 := Game.health
	em.reached = 1
	tp(lava.global_position + Vector3(0, -1.0, 0))
	em.burn(player)
	await frames(2)
	check("embermaw: lava burns + back to checkpoint", Game.health < h0 and em.to_local(player.global_position).distance_to(Vector3(0, 0.4, -17)) < 1.0, str(em.to_local(player.global_position)))
	Game.heal(20)
	# --- Magma Slugs
	var slugs := collect(em, func(x): return x is EM.MagmaSlug)
	check("embermaw: 2 Magma Slugs", slugs.size() == 2, str(slugs.size()))
	player.invuln = 999.0
	for sg in slugs:
		sg.on_hit(2, player.global_position, "sword")
		check("embermaw: hot slug shrugs off the sword", not sg.dead)
		sg.on_frost(sg.global_position, Vector3.DOWN)
		check("embermaw: frost freezes slug into a solid block", sg.is_frozen() and sg.collision_layer == 1)
		sg.on_hit(1, player.global_position, "sword")
		check("embermaw: frozen slug smashes", sg.dead)
	await frames(2)
	check("embermaw: slugs cleared flag", Game.flag("em_slugs"))
	# --- boss
	var boss = em.boss
	tp(em.to_global(Vector3(0, 0.5, -60)))
	await wait(0.3)
	await idle()
	check("embermaw: boss intro, boss_active", em.boss_started and Game.flag("boss_active") and boss.state == "walk", boss.state)
	boss.on_hit(2, player.global_position, "sword")
	check("embermaw: hot boss clangs off the sword", boss.rounds == 2 and boss.state != "flipped")
	boss.on_frost(boss.global_position, Vector3.DOWN)
	check("embermaw: P1 one frost freezes the boss", boss.state == "frozen", boss.state)
	boss.on_hit(1, player.global_position, "sword")
	check("embermaw: bonk flips the frozen boss", boss.state == "flipped", boss.state)
	boss.on_hit(1, player.global_position, "sword")
	boss.on_hit(2, player.global_position, "sword")
	check("embermaw: belly hits -> phase 2", boss.phase == 2 and boss.rounds == 1 and boss.state == "walk", "%d %d %s" % [boss.phase, boss.rounds, boss.state])
	boss.on_frost(boss.global_position, Vector3.DOWN)
	check("embermaw: P2 one frost only steams", boss.state == "walk" or boss.state == "slam", boss.state)
	boss.on_frost(boss.global_position, Vector3.DOWN)
	check("embermaw: P2 second frost freezes", boss.state == "frozen", boss.state)
	boss.on_hit(1, player.global_position, "sword")
	boss.on_hit(3, player.global_position, "sword")
	await wait(0.5)
	await idle()
	check("embermaw: boss beaten", Game.flag("em_boss") and not Game.flag("boss_active"))
	player.invuln = 0.0
	var hc := collect(em, func(x): return x is PropsScript.Pickup and x.kind == "container" and not x.collected)
	check("embermaw: boss Gem Container", hc.size() == 1)
	if hc.size() == 1:
		var mg := Game.max_gems
		tp(hc[0].global_position + Vector3(0, 0.2, 0))
		await wait(0.3)
		await idle()
		check("embermaw: Gem Container collected", Game.max_gems == mg + 1)
	near(em.rook_wall, Vector3(0, 0.5, 0))
	em.rook_wall.interact()
	await wait(0.3)
	await idle()
	check("embermaw: Rook's message read", Game.flag("em_read"))
	var vents := collect(em, func(x): return x is EM.SteamVent and em.to_local(x.global_position).z < -60)
	check("embermaw: exit vent in arena", vents.size() == 1)
	var n0: int = load("res://scripts/story.gd").sigils()
	if vents.size() == 1:
		vents[0].interact()
		await wait(4.0)
		await idle(30.0)
	check("embermaw: victory -> em_done + Wind Sigil", Game.flag("em_done") and Game.flag("sigil_embermaw") and load("res://scripts/story.gd").sigils() == n0 + 1)
	check("embermaw: back outside", player.global_position.distance_to(em.outside_point()) < 2.0)
	if not was_open:
		pass
