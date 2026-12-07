extends RefCounted
## Checks for the side content (side_content.gd, monkey/volley additions,
## Story side-quest API). Driven by story_test.gd (T = the test node) through
##   await preload("res://scripts/side_steps.gd").run(self)
## and runnable alone with scenes/side_test.tscn.

const Story = preload("res://scripts/story.gd")
const Side = preload("res://scripts/side_content.gd")
const PropsScript = preload("res://scripts/props.gd")


static func _find(T, root: Node, pred: Callable):
	var all: Array = T.collect(root, pred)
	return all[0] if not all.is_empty() else null


static func _spot(T, root: Node, prompt: String):
	return _find(T, root, func(x): return "on_use" in x and x.prompt == prompt)


static func _chest(T, root: Node, id: String):
	return _find(T, root, func(x): return "on_open" in x and x.id == id)


static func _ray_from(T, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 30, 0), 1)
	var hit: Dictionary = T.player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else -99.0


static func _use(T, n, delay: float = 0.9) -> bool:
	n.interact()
	await T.wait(delay)
	return await T.idle()


## New opening: Old Rudder is rideable from the start; sailing out of
## Gullhaven's waters before the abduction plays it and points at Windmere.
## Replays the pre-abduction state on top of a finished run.
static func _sail_away_steps(T) -> void:
	var home = T.home
	var obj0: String = Game.objective
	Game.flags.erase("rook_taken")
	T.boat.unlocked = false
	home.start_story()
	T.check("opening: Old Rudder rideable from the start", T.boat.unlocked)
	T.boat.global_position = home.boat_point()
	if not T.player.in_boat:
		T.boat.board()
	await T._wait_for(func(): return T.player.in_boat, 3.0)
	await T.wait(0.5)
	var out: Vector3 = (home.boat_point() - home.global_position)
	out.y = 0.0
	out = out.normalized()
	for k in 12:
		T.boat.global_position = home.boat_point() + out * (4.0 * k)
		await T.frames(2)
	var hit: bool = await T._wait_for(func(): return home.abducting or Game.flag("rook_taken"), 3.0)
	var done: bool = await T._wait_for(func(): return Game.flag("rook_taken") and not home.abducting, 30.0)
	await T.idle()
	T.check("opening: sailing away triggers the Gloamwing", hit and done, "hit=%s done=%s in_boat=%s inside=%s" % [hit, done, T.player.in_boat, home.sail_inside])
	T.check("opening: end state matches the tutorial", Game.flag("rook_taken") and Game.flag("got_telescope") and Game.has("sword") and Game.has("bow") and Game.has("telescope") and T.boat.unlocked and Game.objective.begins_with("Sail to Windmere"), Game.objective)
	Game.set_objective(obj0)
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(3)


static func run(T) -> void:
	await _sail_away_steps(T)
	var world = T.world
	var side = world.windmere.side if world.windmere else null
	T.check("side: landmarks built", side != null and side.landmarks.has("GlimmerPoint") and side.landmarks.has("SentinelSpire") and side.landmarks.has("HollowCrag") and side.landmarks.has("DriftwoodKey") and side.landmarks.has("SkullSandbar"))
	if side == null:
		return
	T.player.invuln = 999.0
	var shards0: int = Story.shards()
	var gems0: int = Game.max_gems
	# --- Glimmer Point: stairs are solid all the way up
	var lp: Vector3 = Side.LIGHT_POS
	var top_y := 2.0 + Side.TOWER_H
	var stair_ok := true
	for i in [19, 25, 30, 35]:
		var a: float = i * Side.STAIR_DA + PI * 0.5
		var want: float = 2.0 + Side.STAIR_RISE * (i + 1)
		var y: float = T._ray_y(lp + Vector3(cos(a) * Side.STAIR_R, 0, sin(a) * Side.STAIR_R))
		if absf(y - want) > 0.3:
			stair_ok = false
	T.check("lighthouse: spiral stair is walkable", stair_ok)
	T.check("lighthouse: gallery at the top", absf(T._ray_y(lp + Vector3(0, 0, 4.0)) - (top_y + 0.2)) < 0.3)
	var wick = side.wick
	T.near(wick)
	await T.frames(2)
	T.check("Keeper Wick: gives the lighthouse quest", await T.talk(wick) and Story.quest_state("lighthouse") == "active")
	var qs: Array = Story.side_quests()
	T.check("journal: side_quests() lists it", qs.size() >= 1 and str(qs.filter(func(q): return q["id"] == "lighthouse")[0]["state"]) == "active")
	# --- Sentinel Spire: top + Glowshroom + chest
	var sp: Vector3 = Side.SPIRE_POS
	var stop: float = 2.0 + Side.SPIRE_TOP
	T.check("spire: tall, flat top", absf(T._ray_y(sp + Vector3(0.5, 0, 0.5)) - stop) < 0.3, "%.2f" % T._ray_y(sp + Vector3(0.5, 0, 0.5)))
	T.check("spire: tier ledges to rest on", absf(T._ray_y(sp + Vector3(5.0, 0, 5.0)) - 12.0) < 0.3 and absf(T._ray_y(sp + Vector3(3.3, 0, 3.3)) - (12.0 + Side.SPIRE_T2)) < 0.6)
	var climb_s: float = Side.SPIRE_T2 / 2.7 * (11.0 + 2.0)
	T.check("spire: long face needs a Stamina Vessel", climb_s > 100.0 and climb_s < 125.0, "%.0f stamina" % climb_s)
	var alc = _chest(T, side, "schest_alcove")
	T.tp(alc.global_position + Vector3(-1.0, 0.5, 0))
	await T.frames(2)
	var al0 := Game.glass
	T.check("spire: sky alcove chest (+30)", await _use(T, alc) and Game.glass == al0 + 30)
	var gs = _spot(T, side, "Pick the Glowshroom")
	T.check("spire: Glowshroom on top", gs != null)
	if gs:
		T.tp(gs.global_position + Vector3(0, 0.5, 1.0))
		await T.frames(2)
		T.check("spire: picked the Glowshroom", await _use(T, gs) and Game.flag("side_glowshroom"))
	var sc = _chest(T, side, "schest_sentinel")
	T.tp(sc.global_position + Vector3(0, 0.5, 1.5))
	await T.frames(2)
	T.check("spire: top chest has a Gem Shard", await _use(T, sc) and Game.flag("shard_sentinel"))
	T.near(wick)
	await T.frames(2)
	T.check("Keeper Wick: lamp relit, shard + Keeper's Cap", await T.talk(wick) and Game.flag("side_lamp_lit") and Game.flag("shard_lighthouse") and Game.flag("cos_keeper_cap") and Story.quest_state("lighthouse") == "done")
	T.check("lighthouse: beam on", side.beam.visible and side.lamp_light.visible)
	T.check("hats: Keeper's Cap on Wren's head", T.player.body_pivot.get_node_or_null("SideHat") != null)
	# --- Maple + Hollow Crag bell -> stamina vessel
	T.near(side.maple)
	await T.frames(2)
	T.check("Maple: gives the climb quest", await T.talk(side.maple) and Story.quest_state("climb") == "active")
	var cp: Vector3 = Side.CRAG_POS
	T.check("crag: hollow inside, walls round it", T._ray_y(cp + Vector3(0, 0, 0)) < 3.0 and T._ray_y(cp + Vector3(0, 0, -9.5)) > 19.0)
	T.check("crag: doorway on the south side", T._ray_y(cp + Vector3(0, 0, 9.5)) > 19.0)
	var bs = _spot(T, side, "Ring the bell")
	T.tp(bs.global_position + Vector3(0, 0.5, 1.0))
	await T.frames(2)
	T.check("crag: rang the summit bell", await _use(T, bs) and Game.flag("side_bell"))
	T.near(side.maple)
	await T.frames(2)
	T.check("Maple: Stamina Vessel (+25 stamina)", await T.talk(side.maple) and Story.stamina_vessels() == 1 and Game.max_stamina > 124.0 and Story.quest_state("climb") == "done")
	# --- Whispering Cave: bomb the cracked wall
	var cw = side.landmarks.get("CaveWall")
	T.check("cave: cracked wall inside the crag", cw != null and is_instance_valid(cw))
	if cw and is_instance_valid(cw):
		T.tp(cp + Vector3(4.0, 2.4, 0))
		await T.frames(2)
		await T._boom_at(cw.global_position + Vector3(-1.8, 1.0, 0))
		await T.wait(0.2)
		await T.idle()
		T.check("cave: a bomb opens it", Game.flag("side_crag_wall") and not is_instance_valid(cw))
	var cc = _chest(T, side, "schest_cave")
	T.tp(cc.global_position + Vector3(-1.5, 0.5, 0))
	await T.frames(2)
	T.check("cave: chest has a Gem Shard", await _use(T, cc) and Game.flag("shard_cave") and Story.quest_state("cave") == "done")
	# --- Driftwood Key: riddle, chart, hidden ledge
	var bp: Vector3 = Side.BRINE_POS
	T.check("driftwood: cliff cave floor under the overhang", absf(_ray_from(T, bp + Vector3(0, 10.5, 5.0)) - 9.0) < 0.3, "%.2f" % _ray_from(T, bp + Vector3(0, 10.5, 5.0)))
	T.check("driftwood: plank steps up the face", absf(T._ray_y(bp + Vector3(1.6, 0, 7.9)) - 8.0) < 0.3 and absf(T._ray_y(bp + Vector3(-4.5, 0, 7.9)) - 5.6) < 0.3, "%.2f %.2f" % [T._ray_y(bp + Vector3(1.6, 0, 7.9)), T._ray_y(bp + Vector3(-1.3, 0, 7.9))])
	T.near(side.brine)
	await T.frames(2)
	if not Game.flag("side_chart"):
		T.check("Brine: wrong answer, no chart", await T.talk(side.brine, [2]) and not Game.flag("side_chart"))
	T.check("Brine: right answer gives the chart", await T.talk(side.brine, [0]) and Game.flag("side_chart") and Story.quest_state("dig") == "active")
	var lc = _chest(T, side, "schest_ledge")
	T.tp(lc.global_position + Vector3(1.6, 0.5, -0.3))
	await T.frames(2)
	T.check("driftwood: hidden ledge chest on the back", await _use(T, lc) and Game.flag("shard_ledge"))
	# clifftop chime puzzle (wrong order resets, right order -> chest + hat)
	var cspots: Array = T.collect(side, func(x): return "on_use" in x and x.prompt == "Ring the chime")
	T.check("driftwood: three chimes on the clifftop", cspots.size() == 3)
	if cspots.size() == 3:
		cspots.sort_custom(func(x, y): return x.global_position.x < y.global_position.x)
		cspots[1].interact()
		await T.frames(2)
		T.check("chimes: wrong first note resets", side.chime_seq.is_empty() and not Game.flag("side_chimes"))
		for k in side.CHIME_ORDER:
			cspots[k].interact()
			await T.frames(2)
		await T.wait(1.0)
		T.check("chimes: right order solves it", Game.flag("side_chimes"))
		var chc = _chest(T, side, "schest_chimes")
		if chc:
			T.tp(chc.global_position + Vector3(0, 0.5, 1.4))
			await T.frames(2)
			T.check("chimes: chest has the Gull Feather Cap", await _use(T, chc) and Game.flag("cos_feather_cap"))
	# --- Skull Sandbar dig
	var ds = _spot(T, side, "Dig")
	T.tp(ds.global_position + Vector3(0, 0.5, 1.4))
	await T.frames(2)
	var g0 := Game.glass
	T.check("skull: dug up the treasure (+100, shard)", await _use(T, ds, 2.0) and Game.flag("side_dug") and Game.glass == g0 + 100 and Game.flag("shard_dig") and Story.quest_state("dig") == "done")
	T.check("shards: 4 shards made a Health Gem", Story.shards() >= shards0 + 5 and Game.max_gems >= gems0 + 1, "shards=%d gems=%d->%d" % [Story.shards(), gems0, Game.max_gems])
	# --- letters between Brine and Wick (needs the dig done)
	T.near(side.brine)
	await T.frames(2)
	T.check("letters: Brine hands over a letter", await T.talk(side.brine) and Game.flag("side_letter1") and Story.quest_state("letters") == "active")
	T.near(side.wick)
	await T.frames(2)
	T.check("letters: Wick writes back", await T.talk(side.wick) and Game.flag("side_letter2"))
	T.near(side.brine)
	await T.frames(2)
	var mb0: int = Game.max_bombs
	T.check("letters: bigger bomb bag", await T.talk(side.brine) and Game.max_bombs == mb0 + 10 and Story.quest_state("letters") == "done")
	# --- Sunken lights from the boat
	var b = T.boat
	b.global_position = Side.SUNKEN[0] + Vector3(0, 0, 20)
	if not T.player.in_boat:
		b.board()
	await T.frames(3)
	var hauled := 0
	for i in Side.SUNKEN.size():
		b.global_position = Side.SUNKEN[i] + Vector3(1.0, 0, 0)
		b.speed = 0.0
		await T._wait_for(func(): return Game.flag("sunk_%d" % i), 3.0)
		await T.idle()
		if Game.flag("sunk_%d" % i):
			hauled += 1
	await T.wait(0.5)
	await T.idle()
	T.check("sunken: all three hauled up, shard", hauled == 3 and Game.flag("shard_sunken") and Story.quest_state("sunken") == "done", "hauled=%d" % hauled)
	# --- Gullstep Stacks
	var st_ok := true
	for i in [0, 5, 10, Side.STACK_N - 1]:
		var tp: Vector3 = Side.stack_top(i)
		if absf(T._ray_y(tp) - tp.y) > 0.3:
			st_ok = false
	T.check("stacks: a rising spiral of pillars", st_ok)
	var gap_ok := true
	for i in Side.STACK_N:
		var sa: Vector3 = Side.stack_top(i)
		var sb: Vector3 = Side.stack_top(i + 1)
		if Vector2(sa.x - sb.x, sa.z - sb.z).length() > 4.6 or sb.y - sa.y > 1.0:
			gap_ok = false
	T.check("stacks: every jump is makeable", gap_ok)
	var sk = _chest(T, side, "schest_stacks")
	var sv0: int = Story.stamina_vessels()
	T.tp(sk.global_position + Vector3(0, 0.5, 0) + (Side.stack_top(Side.STACK_N - 1) - Side.stack_top(Side.STACK_N)).normalized() * 1.6)
	await T.frames(2)
	T.check("stacks: last chest has a Stamina Vessel", await _use(T, sk) and Story.stamina_vessels() == sv0 + 1)
	# --- Old Aqueduct
	var aq: Vector3 = Side.AQUA_POS
	T.check("aqueduct: deck, broken span, high goal stack", absf(T._ray_y(aq + Vector3(0, 0, 0)) - Side.AQUA_Y) < 0.3 and T._ray_y(aq + Vector3(5.0, 0, 0)) < 5.0 and absf(T._ray_y(aq + Vector3(26, 0, -2.5)) - (Side.AQUA_Y + 4.0)) < 0.3)
	var aqc = _chest(T, side, "schest_aqueduct")
	T.tp(aqc.global_position + Vector3(-1.4, 0.5, 0))
	await T.frames(2)
	var ag0 := Game.glass
	T.check("aqueduct: goal chest (+30, shard)", await _use(T, aqc) and Game.glass == ag0 + 30 and Game.flag("shard_aqueduct"))
	# --- Reefring: each ring has one boat-sized gap
	var rp: Vector3 = Side.REEF_POS
	var reef_ok := true
	for ring in Side.REEF_RINGS:
		var rr: float = ring[0]
		var ga: float = ring[1]
		var gap_pt := rp + Vector3(cos(ga) * rr, 0, sin(ga) * rr)
		var wall_pt := rp + Vector3(cos(ga + PI) * rr, 0, sin(ga + PI) * rr)
		if T._ray_y(gap_pt) > -0.7 or T._ray_y(wall_pt) < -0.7:
			reef_ok = false
	T.check("reefring: three rings, one gap each", reef_ok)
	var rc = T.collect(side, func(x): return x is PropsScript.Chest and x.id == "schest_reef")
	T.check("reefring: chest on the middle islet", rc.size() == 1)
	if rc.size() == 1:
		var qa: int = Game.max_arrows
		T.tp(rc[0].global_position + Vector3(0, 0.5, 1.4))
		await T.frames(2)
		T.check("reefring: bigger quiver", await _use(T, rc[0]) and Game.max_arrows == qa + 10)
	# --- Where's Whiskers? (Nettie on Gullhaven -> cat on the aqueduct)
	var nt = T.home.nettie
	T.near(nt)
	await T.frames(2)
	T.check("whiskers: Nettie's cat is missing", await T.talk(nt) and Story.quest_state("whiskers") == "active")
	var cats = _spot(T, side, "Pick up the cat")
	T.check("whiskers: cat on top of the aqueduct", cats != null and cats.global_position.y > Side.AQUA_Y + 3.0)
	if cats:
		T.tp(cats.global_position + Vector3(0, 0.5, 1.0))
		await T.frames(2)
		T.check("whiskers: picked up", await _use(T, cats, 0.3) and Game.flag("side_cat_found"))
	T.near(nt)
	await T.frames(2)
	T.check("whiskers: home, Whisker Ears", await T.talk(nt) and Game.flag("cos_cat_ears") and Story.quest_state("whiskers") == "done" and T.home.home_cat != null)
	# --- Echo Grotto: the arch is open at the waterline, a chest waits on the hidden beach
	var gp: Vector3 = Side.GROTTO_POS
	T.check("grotto: boat-sized arch, walls round the lagoon", T._ray_y(gp + Vector3(-14.5, 0, 0)) < -0.7 and T._ray_y(gp + Vector3(-14.5, 0, 7.0)) > 14.0 and T._ray_y(gp + Vector3(0, 0, -14.5)) > 14.0 and T._ray_y(gp) < -0.7, "arch %.1f" % T._ray_y(gp + Vector3(-14.5, 0, 0)))
	var gc = _chest(T, side, "schest_grotto")
	T.tp(gc.global_position + Vector3(-1.2, 0.5, 1.2))
	await T.frames(2)
	T.check("grotto: beach chest has the Sea Dog Cap", await _use(T, gc) and Game.flag("cos_pennant"))
	T.tp(world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(3)
	# --- Old Moonbeam only at night
	var mb = side.moonbeam
	T.main.time_of_day = 12.0
	await T.frames(2)
	var day_hidden: bool = not mb.visible
	T.main.time_of_day = 22.5
	await T.frames(2)
	T.check("Moonbeam: only at night", day_hidden and mb.visible)
	T.near(mb)
	await T.frames(2)
	T.check("Moonbeam: friendly ghost, +40", await T.talk(mb) and Game.flag("side_moon_met"))
	T.check("Moonbeam: tips on repeat", await T.talk(mb))
	# --- Lamplighter Lou (night, Windmere plaza) + windmill balcony secret
	var wm = T.world.windmere
	T.check("Lou: only at night", await T._wait_for(func(): return wm.lou.visible, 2.0))
	T.near(wm.lou)
	await T.frames(2)
	T.check("Lou: asks you to light the lamps", await T.talk(wm.lou) and Story.quest_state("lamplighter") == "active")
	var lamp_spots: Array = T.collect(wm, func(x): return "on_use" in x and x.prompt == "Light the lamp")
	for ls in lamp_spots:
		T.tp(ls.global_position + Vector3(1.0, 0.5, 0))
		await T.frames(2)
		if ls.can_interact():
			ls.interact()
		await T.idle()
	T.check("Lou: four lamps lit", lamp_spots.size() == 4 and wm.lamps_lit.size() == 4)
	T.near(wm.lou)
	await T.frames(2)
	T.check("Lou: shard reward", await T.talk(wm.lou) and Game.flag("shard_lamplighter") and Story.quest_state("lamplighter") == "done")
	var wch = wm.get_node_or_null("WindmillChest")
	if wch:
		T.tp(wch.global_position + Vector3(0, 0.5, -1.0))
		await T.frames(2)
		T.check("windmill: balcony chest has a shard", await _use(T, wch) and Game.flag("shard_windmill"))
	# --- Gale Conch: two Sigils -> Moonbeam's errand -> Echo Grotto -> wind-call item
	var had := {}
	for k in ["galecrag", "thornwood"]:
		had[k] = Game.flag("sigil_" + k)
		Game.set_flag("sigil_" + k)
	T.near(mb)
	await T.frames(2)
	if not Game.has("conch"):
		T.check("conch: Moonbeam sends you to the grotto", await T.talk(mb) and Story.quest_state("conch") == "active")
		var cs = _spot(T, side, "Take the conch")
		T.tp(cs.global_position + Vector3(-1.2, 0.5, 0))
		await T.frames(2)
		T.check("conch: taken from the Echo Grotto", await _use(T, cs, 0.4) and Game.flag("side_conch_shell"))
		T.near(mb)
		await T.frames(2)
		T.check("conch: Moonbeam tunes it (item)", await T.talk(mb) and Game.has("conch") and Story.quest_state("conch") == "done")
	for k in had:
		Game.set_flag("sigil_" + k, had[k])
	T.check("conch: in the item list + slottable", Game.ITEMS.has("conch") and "conch" in Game.SLOTTABLE)
	var Conch = load("res://scripts/side_conch.gd")
	Game.wind_dir = -Conch.camera_dir()
	Game.use_item("conch")
	await T.wait(2.2)
	T.check("conch: the wind turns where the camera looks", Game.wind_dir.dot(Conch.camera_dir()) > 0.9, "%s vs %s" % [str(Game.wind_dir), str(Conch.camera_dir())])
	T.main.time_of_day = 11.0
	# --- Monkeyshine: Bandit, peels, hat thieves
	await _monkey_steps(T)
	# --- Spike Sands: challenge court
	await _volley_steps(T)
	# --- Dolphin Disco Isle: band, disco theme, stones, Glow Tiles (beegee_steps.gd)
	await preload("res://scripts/beegee_steps.gd").run(T)
	await preload("res://scripts/battle_steps.gd").run(T)   # Fort Turtlebury + Frostbite move (battle agent)
	await preload("res://scripts/trivia_steps.gd").run(T)   # Brain Sprouts! quiz + content_*.gd (veggie/content agent)
	await preload("res://scripts/naval_steps.gd").run(T)   # Naval Yard, ship upgrades, world bombs (naval yard agent)
	await preload("res://scripts/naval_combat_steps.gd").run(T)   # enemy boats, mines, squid, galleon (naval agent)
	await preload("res://scripts/economy_steps.gd").run(T)   # shard sources, ruby totals vs. shop prices (balance agent)
	await preload("res://scripts/zoo_steps.gd").run(T)   # Puddlewick Zoo & Aquarium + Cactus Key move (zoo agent)
	await preload("res://scripts/leviathan_steps.gd").run(T)   # Grumbletide at the chart's edge (leviathan agent)
	await preload("res://scripts/south_grid_steps.gd").run(T)   # the southern sea grid (0..4,5..9)
	await preload("res://scripts/chart_steps.gd").run(T)   # the Sea Chart: one growing chart, pointer + hover names, pan / zoom (chart agent)
	await preload("res://scripts/boat_jump_steps.gd").run(T)   # Old Rudder's single / double / triple hop (boat jump agent)
	await preload("res://scripts/northfront_steps.gd").run(T)   # the secret northern row (1..3,-1) (northfront agent)
	await preload("res://scripts/seacreature_steps.gd").run(T)   # friendly sea giants + Friends of the Deep (sea creature agent)
	await preload("res://scripts/lullaby_steps.gd").run(T)   # Lullaby Island + Scarecrow Isle move (lullaby agent)
	await preload("res://scripts/glider_steps.gd").run(T)   # Veggie pyramids, Sky Port + hang glider (glider agent)
	await preload("res://scripts/isles_steps.gd").run(T)   # small islands' mini-activities (isles agent)
	await preload("res://scripts/windmere_steps.gd").run(T)   # Windmere's spiral city: cathedral, tiers, exhibits (windmere agent)
	await preload("res://scripts/dungeon2_steps.gd").run(T)   # the Moonwell Orrery dungeon (dungeon2 agent)
	await preload("res://scripts/coop_steps.gd").run(T)   # couch co-op drop-in helpers (coop agent)
	await preload("res://scripts/photo_steps.gd").run(T)   # Photo Mode + gallery (photo agent)
	await preload("res://scripts/decor_steps.gd").run(T)   # Wren's house + Decorate mode + catalogue (photo agent)
	await preload("res://scripts/island_extras_steps.gd").run(T)   # custom islands' extra activities (islandcontent agent)
	await preload("res://scripts/ux_steps.gd").run(T)   # shared minigame UI, activities, prompts, go-ashore at every custom island (UX agent)
	await preload("res://scripts/gentle_steps.gd").run(T)   # no fall/drown/hazard damage overworld ("Whoops!"), goober variety (gentle agent)
	await preload("res://scripts/bubble_bath_steps.gd").run(T)   # Bubble Bath at Giant's Bathtub (bubble bath agent)
	await preload("res://scripts/pikpik_core_steps.gd").run(T)   # Pikpik Island core: camera, squad, captains (pikpik core agent)
	await preload("res://scripts/pikpik_level_steps.gd").run(T)   # Pikpik Island level: gates, graph, treasures (pikpik level agent)
	await preload("res://scripts/monkeysphere_steps.gd").run(T)   # Monkeysphere Island: balls, views, bananas (monkeysphere agent)
	await preload("res://scripts/falldudes_steps.gd").run(T)   # Fall Dudes: the climb, suits, weapons, views (falldudes agent)
	await preload("res://scripts/veggie_rescue_steps.gd").run(T)   # stranded veggies, sidecar, homecoming party (veggie rescue agent)
	await preload("res://scripts/cats_steps.gd").run(T)   # Cats of various sizes: 100 cats to spot, jungle + desert halves, adopting (cats agent)
	# --- completion
	var comp: Dictionary = Story.completion()
	T.check("completion: percent + parts", int(comp["percent"]) > 0 and int(comp["percent"]) <= 100 and (comp["parts"] as Array).size() >= 8, str(comp["percent"]))
	T.player.invuln = 0.0
	print("      side: shards=%d gems=%d completion=%d%%" % [Story.shards(), Game.max_gems, Story.completion_percent()])


static func _monkey_steps(T) -> void:
	var mk = T.world.monkey_isle
	T.check("monkey: Bandit is on the island", mk != null and mk.bandit != null)
	if mk == null:
		return
	T.tp(mk.global_position + Vector3(-16, mk.G + 0.3, 24.5))
	await T.frames(3)
	T.check("Queen: asks you to catch Bandit", await T.talk(mk.queen) and Story.quest_state("bandit") == "active")
	T.tp(mk.bandit.global_position + Vector3(0, 0.3, 0))
	var caught: bool = await T._wait_for(func(): return Game.flag("mk_bandit"), 3.0)
	await T.idle()
	T.check("Bandit: caught, crown back", caught and not mk.bandit.crown.visible)
	T.tp(mk.global_position + Vector3(-16, mk.G + 0.3, 24.5))
	await T.frames(3)
	T.check("Queen: Monkey Crown + Gem Shard", await T.talk(mk.queen) and Game.flag("cos_monkey_hat") and Game.flag("shard_bandit") and Story.quest_state("bandit") == "done")
	T.check("Bandit: tame after", mk.bandit.tame)
	# banana peel slip
	var pl = mk.drop_peel(T.player.global_position + Vector3(3, 0, 0))
	T.check("peel: a banana peel lands", pl != null and is_instance_valid(pl))
	T.player.velocity = Vector3(6, 0, 0)
	mk.slip(T.player)
	T.check("peel: Wren slips", T.player.state == "hurt")
	await T.wait(1.0)
	# hat thief: a rude monkey swipes the worn hat, befriending returns it
	Game.flags["cosmetic_worn"] = "monkey_hat"
	Story.refresh_hat()
	var rude: Array = mk.monkeys.filter(func(m): return not m.friend)
	if not rude.is_empty():
		var m = rude[0]
		m.steal_hat()
		T.check("monkey: swiped Wren's hat", Story.worn_hat() == "" and str(Game.flags.get("mk_hat_%d" % m.idx, "")) == "monkey_hat" and T.player.body_pivot.get_node_or_null("SideHat") == null)
		mk.has_banana = true
		T.tp(m.global_position + Vector3(0, -6.0, 2.0))
		await T.frames(2)
		T.check("monkey: befriended, hat returned", await T.talk(m, [0]) and m.friend and Story.worn_hat() == "monkey_hat")
	T.check("monkey: friend quips have moods", mk.MOODS.size() == 6)
	await _follower_steps(T, mk)
	# night: rude monkeys dance round the bonfire
	T.tp(mk.global_position + Vector3(-4, mk.G + 0.4, 20))
	await T.frames(2)
	T.main.time_of_day = 23.0
	await T.wait(0.7)
	T.check("monkey: bonfire party at night", mk.party and mk.bonfire != null, "party=%s vis=%s night=%s tod=%.1f" % [mk.party, mk.bonfire.visible, Side.is_night(), T.main.time_of_day])
	T.main.time_of_day = 11.0
	await T.wait(0.7)
	T.check("monkey: party over by day", not mk.party)
	# treetop trail: decks on every trail tree, chest at the end
	var deck_ok := true
	for ti in mk.TRAIL:
		var tc: Vector3 = mk.global_position + mk.TREES[ti]
		if absf(T._ray_y(tc + Vector3(1.6, 0, 1.6)) - (mk.global_position.y + mk.G + mk.DECK_Y)) > 0.3:
			deck_ok = false
	T.check("monkey: treetop decks", deck_ok)
	var tch = mk.get_node_or_null("TreetopChest")
	if tch:
		T.tp(tch.global_position + Vector3(-1.2, 0.5, -0.6))
		await T.frames(2)
		var tg0 := Game.glass
		tch.interact()
		await T.wait(0.9)
		await T.idle()
		T.check("monkey: treetop chest has a shard", Game.flag("shard_treetop"), "glass %d -> %d" % [tg0, Game.glass])


static func _volley_steps(T) -> void:
	var vb = T.world.volley
	T.check("volley: 3 AI courts, 8 teams", vb != null and vb.courts.size() == 3 and vb.TEAMS.size() == 8)
	if vb == null:
		return
	T.near(vb.announcer)
	await T.frames(2)
	T.check("Coach Honk: challenge The Walrus Wall", await T.talk(vb.announcer, [2]) and not vb.ch.is_empty() and Story.quest_state("volley") == "active")
	vb.ch_skill_override = 0.0
	var t0: float = Game.now()
	while not vb.ch.is_empty() and Game.now() - t0 < 60.0:
		if str(vb.ch.get("recv", "")) == "wren":
			var to: Vector3 = vb.to_global(vb.ch["to"])
			T.player.global_position = Vector3(to.x, vb.global_position.y + vb.G + 0.3, to.z)
			T.player.velocity = Vector3.ZERO
		if Game.lock_count > 0:
			await T.idle()
		await T.frames(1)
	await T.idle()
	vb.ch_skill_override = -1.0
	T.check("volley: Wren & Otto win the match", vb.ch_wins >= 1, "wins=%d" % vb.ch_wins)
	T.check("volley: shard + Champion's Visor", Game.flag("shard_volley") and Game.flag("cos_visor") and Story.quest_state("volley") == "done")
	await _resort_pickle_steps(T, vb)
	await _join_steps(T, vb)


static func _follower_steps(T, mk) -> void:
	var Fol = load("res://scripts/side_followers.gd")
	var pals: Array = mk.monkeys.filter(func(x): return x.friend)
	T.check("followers: manager running", Fol.inst != null)
	if pals.is_empty() or Fol.inst == null:
		return
	var m = pals[0]
	T.tp(m.global_position + Vector3(0, 0.3, 1.0))
	await T.frames(2)
	T.check("followers: recruit a monkey", await T.talk(m, [0]) and m.following and Game.flag("mk_follow_%d" % m.idx) and Fol.count() >= 1)
	# follows across the island
	T.tp(mk.global_position + Vector3(0, mk.G + 0.4, 30))
	await T.wait(2.0)
	T.check("followers: trails behind Wren", m.global_position.distance_to(T.player.global_position) < 6.0, "%.1f m" % m.global_position.distance_to(T.player.global_position))
	# far away (warp): teleports to her
	var dock: Vector3 = T.world.windmere.dock_point() + Vector3(0, 0.9, 0)
	T.tp(dock)
	await T.wait(0.6)
	T.check("followers: catch up after a warp", m.global_position.distance_to(T.player.global_position) < 8.0, "%.1f m" % m.global_position.distance_to(T.player.global_position))
	await T.wait(1.3)
	T.check("followers: still visible far from Monkeyshine (not culled with it)", m.visible and m.get_parent() == T.main and T.main.visible, "vis=%s parent=%s" % [m.visible, str(m.get_parent().name) if m.get_parent() else "-"])
	# mirrors moves
	Fol.inst._on_move("backflip")
	T.check("followers: copy Wren's backflip", m.anim_kind == "backflip")
	# rides the boat
	T.boat.global_position = T.world.windmere.boat_moor()
	T.boat.speed = 0.0
	if not T.player.in_boat:
		T.boat.board()
	await T.wait(1.0)
	T.check("followers: hop aboard Old Rudder", m.global_position.distance_to(T.boat.global_position) < 3.0, "%.1f m" % m.global_position.distance_to(T.boat.global_position))
	T.tp(dock)
	await T.wait(1.5)
	T.check("followers: hop off with Wren", m.global_position.distance_to(T.player.global_position) < 8.0)
	# send home
	T.near(m, Vector3(0, 0.3, 0.8))
	await T.frames(2)
	T.check("followers: sent home to Monkeyshine", await T.talk(m, [0]) and not m.following and not Game.flag("mk_follow_%d" % m.idx))
	await T.wait(0.8)
	T.check("followers: back on Monkeyshine", Vector2(m.global_position.x - mk.global_position.x, m.global_position.z - mk.global_position.z).length() < mk.R)


static func _resort_pickle_steps(T, vb) -> void:
	var rs = vb.resort
	T.check("resort: built (pool, bungalows, tiki bar, guests)", rs != null and rs.swimmers.size() >= 3 and rs.bartender != null and rs.guests.size() >= 3)
	if rs == null:
		return
	var bw: Vector3 = vb.global_position + Vector3(-143, 0, 2)
	T.check("resort: stilt bungalow deck stands over the water", T._ray_y(bw + Vector3(1.0, 0, 1.0)) > 2.0, "%.2f" % T._ray_y(bw))
	var tony = rs.guests[0] if not rs.guests.is_empty() else null
	for g in rs.guests:
		if str(g.prompt).contains("Tiki Tony"):
			tony = g
	T.near(tony, Vector3(0, 0.3, 0.6))
	await T.frames(2)
	T.check("resort: Tiki Tony serves gossip", await T.talk(tony, [1]))
	var pk = vb.pickle
	T.check("pickleball: three courts, eight pairs", pk != null and pk.courts.size() == 3 and pk.TEAMS.size() == 8)
	if pk == null:
		return
	var d: Dictionary = pk.courts[0]
	var b0: int = d["b"]
	var m0: int = pk.matches_done
	for i in pk.WIN:
		pk.score(d, true)
	T.check("pickleball: winners stay on, the next pair rotates in", pk.matches_done == m0 + 1 and int(d["b"]) != b0 and b0 in pk.queue)
	var pete_spot = pk.get_node_or_null("PeteSpot")
	T.near(pete_spot, Vector3(0, 0.3, 0.8))
	await T.frames(2)
	T.check("pickleball: Pete starts a challenge", await T.talk(pete_spot, [0]) and not pk.ch.is_empty())
	pk.ch_skill_override = 0.0
	var t0: float = Game.now()
	while not pk.ch.is_empty() and Game.now() - t0 < 60.0:
		if str(pk.ch.get("recv", "")) == "wren":
			var to: Vector3 = pk.to_global(pk.ch["to"])
			T.player.global_position = Vector3(to.x, vb.global_position.y + vb.G + 0.3, to.z)
			T.player.velocity = Vector3.ZERO
		if Game.lock_count > 0:
			await T.idle()
		await T.frames(1)
	await T.idle()
	pk.ch_skill_override = -1.0
	T.check("pickleball: Wren wins the challenge (+40, quest, shard)", pk.ch_wins >= 1 and Story.quest_state("pickle") == "done" and Game.flag("shard_pickle"))


## Join a live tournament match (side_joinplay.gd).
static func _join_steps(T, vb) -> void:
	var JP = load("res://scripts/side_joinplay.gd")
	var d: Dictionary = vb.courts[0]
	var post = d.get("post")
	T.check("join: sign-up post at every court", post != null and vb.courts.all(func(x): return x.get("post") != null) and vb.pickle.courts.all(func(x): return x.get("post") != null))
	if post == null:
		return
	T.near(post, Vector3(0, 0.3, 0.8))
	await T.frames(2)
	T.check("join: signed up for the next game", await T.talk(post, [0]) and d.get("wren_q", false) and post.prompt == "Leave the queue")
	# the current match ends: Wren takes the court with a partner
	var guard := 0
	while not d.get("wren", false) and guard < 40:
		guard += 1
		vb.score(d, true)
	T.check("join: takes the court, partnering one animal", d.get("wren", false) and d["players"][2] == null and is_instance_valid(d["players"][3]) and post.prompt == "Leave game")
	JP.ai_skill_override = 0.0
	var sb0: int = d["sb"]
	var t0: float = Game.now()
	while d.get("wren", false) and d["sb"] <= sb0 and Game.now() - t0 < 20.0:
		if str(d.get("recv", "")) == "wren":
			var to: Vector3 = vb.to_global(d["to"])
			T.player.global_position = Vector3(to.x, vb.global_position.y + vb.G + 0.3, to.z)
			T.player.velocity = Vector3.ZERO
		if Game.lock_count > 0:
			await T.idle()
		await T.frames(1)
	JP.ai_skill_override = -1.0
	T.check("join: wins a point", d["sb"] > sb0, "%d -> %d" % [sb0, d["sb"]])
	T.near(post, Vector3(0, 0.3, 0.8))
	await T.frames(2)
	T.check("join: leave game, AI fills in", await T.talk(post, [0]) and not d.get("wren", false) and is_instance_valid(d["players"][2]) and not JP.is_busy())
	var m0: int = vb.matches_done
	for i in vb.WIN_PTS * 2:
		if vb.matches_done > m0:
			break
		vb.score(d, true)
	T.check("join: rotation resumes after leaving", vb.matches_done > m0 and d["players"].size() == 4 and not d.get("wren", false))
	# pickleball: join, then walk off mid-match
	var pk = vb.pickle
	var pd: Dictionary = pk.courts[1]
	var pp = pd.get("post")
	T.near(pp, Vector3(0, 0.3, 0.8))
	await T.frames(2)
	await T.talk(pp, [0])
	guard = 0
	while not pd.get("wren", false) and guard < 40:
		guard += 1
		pk.score(pd, true)
	T.check("join: pickleball doubles with Wren", pd.get("wren", false))
	T.tp(vb.global_position + Vector3(0, vb.G + 0.5, 30))
	await T._wait_for(func(): return not pd.get("wren", false), 3.0)
	T.check("join: walking off the court leaves cleanly", not pd.get("wren", false) and is_instance_valid(pd["players"][2]) and not JP.is_busy())
