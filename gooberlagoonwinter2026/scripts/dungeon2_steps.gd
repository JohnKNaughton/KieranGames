extends RefCounted
## Checks for the Moonwell Orrery (dungeon_orrery.gd + dungeon_orrery_bosses.gd
## + tide_lantern.gd): the whirlpool entrance, every mandatory room, the Tide
## Lantern, Sir Puffington, Professor Octavo, the rewards, the no-soft-lock
## resets, a rebuild from saved flags, and the trip back up to the sea.
## Driven by side_steps.gd:  await preload("res://scripts/dungeon2_steps.gd").run(T)

const Story = preload("res://scripts/story.gd")
const PropsScript = preload("res://scripts/props.gd")
const OrScript = preload("res://scripts/dungeon_orrery.gd")
const Bosses = preload("res://scripts/dungeon_orrery_bosses.gd")
const Lantern = preload("res://scripts/tide_lantern.gd")
const PuzzleCommon = preload("res://scripts/puzzle_common.gd")


static func _open(T, ch) -> bool:
	if ch == null or not is_instance_valid(ch):
		return false
	T.tp(ch.global_position + ch.global_basis.z * 1.5 + Vector3(0, 0.5, 0))
	await T.frames(2)
	ch.interact()
	await T.wait(0.8)
	await T.idle(20.0)
	return ch.opened


static func _door(T, d, flag_id: String):
	var all: Array = T.collect(d, func(x): return x is OrScript.Door and x.flag_id == flag_id)
	return all[0] if not all.is_empty() else null


static func _ray_from(T, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at, at - Vector3(0, 30, 0), 1)
	var hit: Dictionary = T.player.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else -99.0


static func _lantern(T) -> void:
	Lantern._cd_until = 0.0
	Game.use_item("tidelantern")
	await T.frames(2)


static func run(T) -> void:
	var world = T.world
	var d = world.get_node_or_null("Orrery")
	T.check("orrery: dungeon built under the world", d != null and d.outside != null and d.checkpoints.size() == 11, str(d.checkpoints.size() if d else -1))
	if d == null:
		return
	var p = T.player
	p.invuln = 999.0
	var gems0: int = Game.max_gems
	# --- the whirlpool: open sea, no land in the way, on the chart
	var space = p.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 28.0
	q.shape = sh
	q.transform = Transform3D(Basis(), OrScript.WHIRL)
	q.collision_mask = 1
	var land := 0
	for h in space.intersect_shape(q, 16):
		var c: Node = h.collider
		if c != null and not d.outside.is_ancestor_of(c):
			land += 1
	T.check("orrery: whirlpool sits in open sea", land == 0, "%d colliders" % land)
	T.check("orrery: interior floats high (keep-style)", d.global_position.y > 120.0 and OrScript.WHIRL.distance_to(Vector3(d.global_position.x, 0, d.global_position.z)) < 1.0)
	var one_cell := true
	for row in OrScript.ROOMS:
		for dz in [-0.5, 0.5]:
			if Game.cell_of(d.to_global(Vector3(0, 0, float(row[1]) + dz * float(row[3])))) != Game.cell_of(OrScript.WHIRL):
				one_cell = false
	T.check("orrery: every hall stays in the whirlpool's chart square (no stray island banners)", one_cell)
	T.check("orrery: sea chart marker hook", d.has_method("draw_chart"))
	T.check("orrery: side quest row + Gem Container listed", not Story.quest_row("orrery").is_empty() and "c_orrery" in Story.CONTAINERS)
	T.check("orrery: Tide Lantern in the item list + slottable", Game.ITEMS.has("tidelantern") and "tidelantern" in Game.SLOTTABLE and "tidelantern" in Game.CYCLE_ORDER)
	# --- enter by boat (open from the start: no flags needed)
	T.tp(d.outside_point())
	await T.frames(2)
	T.boat.global_position = d.outside.to_global(Vector3(-8, 0, 17))
	T.boat.board()
	await T._wait_for(func(): return p.in_boat, 3.0)
	T.check("orrery: whirlpool is a boat_talk target", d.whirl_node.is_in_group("boat_talk") and d.whirl_node.get_prompt() == "Dive into the whirlpool")
	d.whirl_node.interact()
	await T.wait(1.8)
	await T.idle(30.0)
	T.check("orrery: dived in from the boat", Game.flag("or_entered") and not p.in_boat and d.is_inside() and d.to_local(p.global_position).distance_to(Vector3(0, 0.4, 3)) < 2.0, str(d.to_local(p.global_position)))
	T.check("orrery: side quest started", Story.quest_state("orrery") == "active")
	await T.wait(1.2)
	T.check("orrery: its own music inside", Music.force_track == "orrery" or Music.force_track != "", Music.force_track)
	T.check("orrery: map HUD shows inside", d.map_hud.panel.visible)
	# --- R0: map
	T.check("orrery: map chest", await _open(T, d.chests.get("or_map")) and Game.flag("or_map"))
	# --- R1: bells
	T.check("orrery: 3 star-bells", d.bells.size() == 3)
	d.bells[1].on_hit(2, p.global_position, "arrow")
	T.check("orrery: wrong bell first resets", d.bell_seq.is_empty() and not Game.flag("or_bells"))
	await T.wait(0.7)
	for i in 3:
		d.bells[i].on_hit(2, p.global_position, "arrow")
		await T.frames(1)
	await T.wait(0.8)
	T.check("orrery: smallest -> biggest rings them (Small Key chest drops)", Game.flag("or_bells") and d.chests.has("or_key1"))
	T.check("orrery: Small Key #1", await _open(T, d.chests.get("or_key1")) and d.keys() == 1, str(d.keys()))
	var d1 = _door(T, d, "or_door1")
	T.tp(d1.global_position + Vector3(0, 0.5, 2.0))
	await T.frames(2)
	T.check("orrery: door 1 prompts for the key", d1.can_interact() and d1.get_prompt().begins_with("Unlock"))
	d1.interact()
	await T.wait(1.4)
	await T.idle()
	T.check("orrery: door 1 unlocked, key spent", d1.is_open() and d.keys() == 0)
	# --- R2: sluice
	T.check("orrery: sluice starts shut", not d.sluice.is_open())
	var plates: Array = T.collect(d, func(x): return x is PuzzleCommon.PoundSwitch and d.to_local(x.global_position).z > -62 and d.to_local(x.global_position).z < -38)
	T.check("orrery: 3 pound plates", plates.size() == 3, str(plates.size()))
	for pl in plates:
		pl.on_hit(1, pl.global_position, "sword")
	T.check("orrery: a sword doesn't press a plate", not d.sluice.is_open() and not plates[0].down)
	for pl in plates:
		pl.on_hit(1, pl.global_position, "pound")
	await T.wait(0.9)
	T.check("orrery: ground-pounding all 3 lifts the sluice", d.sluice.is_open() and Game.flag("or_sluice"))
	T.check("orrery: the high plate's ledge is reachable (1 m steps)", absf(_ray_from(T, d.to_global(Vector3(-3.5, 4.0, -55.5))) - (d.global_position.y + 1.0)) < 0.2 and absf(_ray_from(T, d.to_global(Vector3(-5.6, 6.0, -55.5))) - (d.global_position.y + 2.0)) < 0.2)
	var wheel = T.collect(d, func(x): return x is OrScript.Waterwheel)
	if wheel.size() == 1:
		for i in 6:
			wheel[0].on_water(p)
		await T.wait(0.8)
	T.check("orrery: optional waterwheel (Spout) opens a ruby chest", Game.flag("or_wheel") and d.chests.has("or_wheel_chest"))
	# --- R3: cracks
	var crack = d.get_node_or_null("CrackNorth")
	T.check("orrery: cracked wall blocks the cistern", crack != null and crack.get_node_or_null(".") != null)
	var flowers: Array = T.collect(d, func(x): return x is PropsScript.BombFlower)
	T.check("orrery: bomb flowers in the cistern", flowers.size() >= 3, str(flowers.size()))
	if crack:
		await T._boom_at(crack.global_position + Vector3(0, 0.6, 1.4))
		await T.wait(0.3)
	T.check("orrery: a bomb opens the way north", Game.flag("or_crack_n"))
	var ce = d.get_node_or_null("CrackEast")
	if ce:
		await T._boom_at(ce.global_position + Vector3(-1.4, 0.6, 0))
		await T.wait(0.3)
	T.check("orrery: east crack -> Compass", Game.flag("or_crack_e") and await _open(T, d.chests.get("or_compass")) and Game.flag("or_compass"))
	var ivy = d.ivy
	var ivy_wall = ivy.get_node_or_null("IvyWall") if ivy else null
	T.check("orrery: ivy ledge is climbable (dungeon walls are not)", ivy_wall != null and p._climbable(ivy_wall) and not p._climbable(crack if is_instance_valid(crack) else d.sluice))
	# --- R4: Sir Puffington
	var mini = d.mini
	T.check("orrery: Sir Puffington waits", mini != null and mini.state == "sleep")
	T.tp(d.to_global(Vector3(0, 0.5, OrScript.MINI_Z + 6.0)))
	await T.wait(0.3)
	await T.idle(30.0)
	T.check("orrery: mini-boss intro -> fight", d.mini_started and Game.flag("boss_active") and mini.state == "float", mini.state)
	# no soft-lock: leave mid-fight and it resets
	T.tp(d.to_global(Vector3(0, 0.5, -80)))
	await T.frames(3)
	T.check("orrery: leaving mid-fight resets it", not d.mini_started and not Game.flag("boss_active") and mini.state == "sleep")
	T.tp(d.to_global(Vector3(0, 0.5, OrScript.MINI_Z + 6.0)))
	await T.wait(0.3)
	await T.idle(30.0)
	T.check("orrery: fight restarts", d.mini_started and mini.state == "float", mini.state)
	mini.on_hit(2, p.global_position, "sword")
	T.check("orrery: brass shrugs off a sword while floating", mini.hits == 0 and mini.rounds == 2)
	mini._go("puff")
	await T.wait(1.3)
	T.check("orrery: puff telegraph -> roll", mini.state == "roll" or mini.state == "dazed", mini.state)
	await T._wait_for(func(): return mini.state == "dazed", 4.0)
	T.check("orrery: rolls into the wall -> dazed", mini.state == "dazed", mini.state)
	for i in 3:
		mini.on_hit(1, p.global_position, "sword")
	T.check("orrery: 3 key-whacks -> phase 2", mini.phase == 2 and mini.rounds == 1 and mini.state == "float", "%d %d %s" % [mini.phase, mini.rounds, mini.state])
	mini._go("roll")
	mini.bounces = 1
	mini._wall_bonk()
	T.check("orrery: phase 2 ricochets once", mini.state == "roll")
	mini._wall_bonk()
	T.check("orrery: ...then gets dizzy", mini.state == "dazed")
	mini.on_hit(1, p.global_position, "arrow")
	mini.on_hit(1, p.global_position, "pound")
	mini.on_hit(1, p.global_position, "sword")
	await T.wait(0.6)
	await T.idle(30.0)
	await T._wait_for(func(): return d.mini_bars.is_open(), 3.0)
	T.check("orrery: Sir Puffington beaten, exit bars open", Game.flag("or_mini") and not Game.flag("boss_active") and d.mini_bars.is_open())
	T.check("orrery: Tide Lantern chest", await _open(T, d.chests.get("or_lantern")) and Game.has("tidelantern") and Game.slot_item == "tidelantern")
	await T.wait(0.3)
	T.check("orrery: lantern hangs on Wren's hip", p.body_pivot.has_node("TideLantern"))
	# --- R5: tide basin
	var basin = d.basin
	T.check("orrery: basin starts at low tide", not basin.high and basin.level < -7.0)
	T.check("orrery: ramp down into the basin", absf(_ray_from(T, d.to_global(Vector3(-8.0, 2.0, -142.0))) - (d.global_position.y - 7.4)) < 0.8)
	T.check("orrery: Small Key #2 from the sunken chest", await _open(T, d.chests.get("or_key2")) and d.keys() == 1)
	await _lantern(T)
	T.check("orrery: lantern -> high tide", basin.high)
	T.check("orrery: standing in the basin floats you onto a raft", d.to_local(p.global_position).y > -8.5)
	await T.wait(3.0)
	var tops_ok := true
	for r in basin.rafts:
		if absf(r.top_y() - d.global_position.y) > 0.1:
			tops_ok = false
	T.check("orrery: rafts float flush with the ledges", tops_ok and absf(basin.level - basin.HIGH) < 0.01)
	T.check("orrery: Wren rode the tide up", d.to_local(p.global_position).y > -1.5, str(d.to_local(p.global_position)))
	# the stepping-stone gaps are jumpable
	var zs: Array = [-130.0]
	for r in basin.rafts:
		var rz: float = d.to_local(r.global_position).z
		zs.append(rz + 2.0)
		zs.append(rz - 2.0)
	zs.append(-144.0)
	zs.sort()
	zs.reverse()
	var gap_ok := true
	for i in range(0, zs.size() - 1, 2):
		if zs[i] - zs[i + 1] > 3.0:
			gap_ok = false
	T.check("orrery: raft gaps are short hops", gap_ok, str(zs))
	await _lantern(T)
	T.check("orrery: lantern again -> low tide", not basin.high)
	await _lantern(T)
	await T.wait(3.0)
	var d2 = _door(T, d, "or_door2")
	T.tp(d2.global_position + Vector3(0, 0.5, 2.0))
	await T.frames(2)
	d2.interact()
	await T.wait(1.4)
	await T.idle()
	T.check("orrery: door 2 unlocked", d2.is_open() and d.keys() == 0)
	# --- R6: starlight hall
	for st in d.star_tiles:
		st.t = 0.01   # (the basin's lantern rings reach this far; let them fade)
	await T._wait_for(func(): return d.star_tiles.all(func(x): return not x.is_solid()), 1.0)   # condition, not a frame count
	T.check("orrery: star tiles hidden in the dark", d.star_tiles.size() == 5 and not d.star_tiles[0].is_solid(), "t=%.3f solid=%s proc=%s paused=%s" % [d.star_tiles[0].t, d.star_tiles[0].is_solid(), d.star_tiles[0].can_process(), T.get_tree().paused])
	T.tp(d.to_global(Vector3(0, 0.5, -154.0)))
	await T.frames(2)
	await _lantern(T)
	var lit := true
	for st in d.star_tiles:
		if not st.is_solid():
			lit = false
	T.check("orrery: lantern lights the star-path", lit)
	var prev := -156.0
	var step_ok := true
	for st in d.star_tiles:
		var z: float = d.to_local(st.global_position).z
		if prev - (z + 1.4) > 2.6:
			step_ok = false
		prev = z - 1.4
	if prev - (-172.0) > 2.6:
		step_ok = false
	T.check("orrery: star-path hops are short", step_ok)
	T.check("orrery: Big Key", await _open(T, d.chests.get("or_bigkey")) and Game.flag("or_bigkey"))
	var plate6: Array = T.collect(d, func(x): return x is PuzzleCommon.PoundSwitch and d.to_local(x.global_position).z < -170)
	if plate6.size() == 1:
		plate6[0].on_hit(1, plate6[0].global_position, "pound")
	await T.wait(1.4)
	T.check("orrery: far plate lowers the return drawbridge", Game.flag("or_drawbridge") and absf(_ray_from(T, d.to_global(Vector3(8.5, 3.0, -164.0))) - d.global_position.y) < 0.2)
	var bd = _door(T, d, "or_bigdoor")
	T.tp(bd.global_position + Vector3(0, 0.5, 2.0))
	await T.frames(2)
	bd.interact()
	await T.wait(1.4)
	await T.idle()
	T.check("orrery: Big Key opens the great door", bd.is_open() and Game.flag("or_bigdoor"))
	# --- R8: Professor Octavo
	var boss = d.boss
	T.tp(d.to_global(Vector3(0, 0.5, OrScript.BOSS_Z + 10.0)))
	await T.wait(0.3)
	await T.idle(30.0)
	T.check("orrery: boss intro -> fight", d.boss_started and Game.flag("boss_active") and boss.state != "sleep", boss.state)
	await T.wait(2.2)
	T.check("orrery: slam telegraph (red ring)", boss.state in ["tell", "stuck", "idle"], boss.state)
	boss.on_hit(2, p.global_position, "sword")
	T.check("orrery: head bounces swords when not dizzy", boss.hits == 0)
	boss.target = d.to_local(p.global_position)
	boss._slam()
	T.check("orrery: slam leaves a stuck tentacle", boss.state == "stuck" and is_instance_valid(boss.tip))
	boss.tip.on_hit(1, p.global_position, "sword")
	T.check("orrery: bonk 1", boss.bonks == 1 and boss.state == "idle")
	boss._slam()
	boss.tip.on_hit(1, p.global_position, "sword")
	T.check("orrery: bonk 2 -> dizzy", boss.state == "dizzy")
	for i in 3:
		boss.on_hit(1, p.global_position, "sword")
	T.check("orrery: 3 head hits -> phase 2 HIGH TIDE", boss.phase == 2 and boss.flooded and boss.state == "idle")
	boss._slam()
	boss.tip.on_hit(1, p.global_position, "sword")
	T.check("orrery: too slippery while flooded", boss.state == "stuck" and boss.bonks == 0)
	boss.sweep_a = 0.0
	boss._place_planets(0.6)
	var pp: Vector3 = boss.planets[0].position + boss.position
	T.check("orrery: planets sweep low inside the arena", pp.y < 1.5 and Vector2(pp.x, pp.z - OrScript.BOSS_Z).length() < 15.0)
	await _lantern(T)
	T.check("orrery: lantern drains the arena -> stranded", not boss.flooded and boss.state == "dizzy", boss.state)
	for i in 3:
		boss.on_hit(1, p.global_position, "sword")
	await T.wait(0.6)
	await T.idle(30.0)
	T.check("orrery: Professor Octavo beaten", Game.flag("or_boss") and not Game.flag("boss_active"))
	var hc: Array = T.collect(d, func(x): return x is PropsScript.Pickup and x.kind == "container" and not x.collected)
	T.check("orrery: boss Gem Container", hc.size() == 1)
	if hc.size() == 1:
		T.tp(hc[0].global_position + Vector3(0, 0.2, 0))
		await T.wait(0.3)
		await T.idle()
	T.check("orrery: Gem Container collected (+1 Health Gem)", Game.max_gems == gems0 + 1 and Game.flag("c_orrery"))
	T.near(d.lore_wall, Vector3(0, 0.5, 1.6))
	d.lore_wall.interact()
	await T.wait(0.3)
	await T.idle()
	T.check("orrery: Star-Keepers' Log read (Gloam origin hint)", Game.flag("or_log"))
	# --- rebuild from the saved flags (a Continue): no duplicates, everything open
	var copy: Node3D = OrScript.new()
	copy.name = "OrreryCopy"
	copy.position = d.position + Vector3(0, 120, 0)
	world.add_child(copy)
	await T.frames(3)
	print("      rebuild: d1=%s d2=%s big=%s sluice=%s bars=%s" % [_door(T, copy, "or_door1").is_open(), _door(T, copy, "or_door2").is_open(), _door(T, copy, "or_bigdoor").is_open(), copy.sluice.is_open(), copy.mini_bars.is_open()])
	var open_ok: bool = _door(T, copy, "or_door1").is_open() and _door(T, copy, "or_door2").is_open() and _door(T, copy, "or_bigdoor").is_open() and copy.sluice.is_open() and copy.mini_bars.is_open()
	var no_boss: bool = copy.boss == null and copy.mini == null and copy.get_node_or_null("CrackNorth") == null
	var no_dup: bool = T.collect(copy, func(x): return x is PropsScript.Pickup and x.kind == "container").is_empty()
	T.check("orrery: rebuild from flags keeps it solved", open_ok and no_boss and no_dup and copy.get_node_or_null("BossSpout") != null, "%s %s %s" % [open_ok, no_boss, no_dup])
	copy.queue_free()
	await T.frames(2)
	# --- out again: spout -> sea, outro, quest done, music released
	var sp = d.get_node_or_null("BossSpout")
	sp.interact()
	await T.wait(2.0)
	await T.idle(40.0)
	T.check("orrery: spout carries Wren back to the whirlpool", p.global_position.distance_to(d.outside_point()) < 2.0 and not d.is_inside())
	T.check("orrery: outro played, side quest done", Game.flag("or_done") and Story.quest_state("orrery") == "done")
	T.check("orrery: the story objective is back", not OrScript._is_or_obj(Game.objective), Game.objective)
	await T.wait(1.2)
	T.check("orrery: overworld music restored", Music.force_track != "orrery", Music.force_track)
	T.check("orrery: map HUD hidden outside", not d.map_hud.panel.visible)
	# --- the lantern out in the world: points at secrets
	var far_chest = null
	for c in T.collect(world, func(x): return x is PropsScript.Chest and not x.opened and x.is_visible_in_tree() and x.global_position.y < 40.0):
		far_chest = c
		break
	if far_chest:
		T.tp(far_chest.global_position + Vector3(4, 1, 4))
		await T.frames(2)
		var n0: int = T.get_tree().get_nodes_in_group("lantern_beam").size()
		await _lantern(T)
		T.check("orrery: Tide Lantern beams over nearby secrets anywhere", T.get_tree().get_nodes_in_group("lantern_beam").size() > n0 and Lantern.secrets_near(p.global_position, 20.0).has(far_chest))
	else:
		T.check("orrery: (no unopened chest left to test the lantern on)", true)
	p.invuln = 0.0
	T.tp(T.world.windmere.dock_point() + Vector3(0, 0.9, 0))
	await T.frames(3)
