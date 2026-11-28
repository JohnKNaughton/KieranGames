extends RefCounted
## Checks for Puddlewick Zoo & Aquarium (zoo_island.gd, cell 1,1) and Cactus
## Key's move to (2,1). Driven by side_steps.gd through
##   await preload("res://scripts/zoo_steps.gd").run(T)

const Story = preload("res://scripts/story.gd")
const Enemies = preload("res://scripts/enemies.gd")
const PropsScript = preload("res://scripts/props.gd")
const ZooSpot = preload("res://scripts/zoo_spot.gd")


static func run(T) -> void:
	var w = T.world
	var zi = w.zoo_isle if "zoo_isle" in w else null
	var nm11: String = str(Game.island_names.get(Vector2i(1, 1), ""))
	T.check("zoo: Puddlewick Zoo built at (1,1)", zi != null and Game.cell_of(zi.global_position) == Vector2i(1, 1) and nm11 == "Puddlewick Zoo" and Game.island_kinds.get(Vector2i(1, 1), "") == "zoo", nm11)
	# Cactus Key: now shares Whale Bones' cell, its crab-chest id kept
	var nm21: String = str(Game.island_names.get(Vector2i(2, 1), ""))
	var ck = null
	for e in w.isle_nodes:
		if str(e[0]) == "Cactus Key":
			ck = e[1]
	var ck_ok: bool = ck != null and Game.cell_of((ck as Node3D).global_position) == Vector2i(2, 1)
	var crabs_ok := false
	if ck_ok:
		crabs_ok = Game.flag("isle_1_1") or T.collect(ck, func(x): return x is Enemies.Crab).size() > 0 or T.collect(ck, func(x): return x is PropsScript.Chest and x.id == "isle_1_1").size() == 1
	T.check("zoo: Cactus Key moved to (2,1) intact (crabs/chest)", nm21.contains("Whale Bones") and nm21.contains("Cactus Key") and not nm11.contains("Cactus") and ck_ok and crabs_ok, nm21)
	if zi == null:
		return
	var rp = zi.rays
	T.check("zoo: touch pool with 5 rays + a pen", rp != null and rp.rays.size() == 5)
	T.check("zoo: outdoor exhibits built", zi.otter_stack.size() == 4 and zi.crabs.size() >= 6 and zi.octo != null and zi.walruses.size() >= 4 and zi.horses.size() == 6 and zi.anemones.size() >= 6 and zi.hermits.size() == 2, "%d anemones" % zi.anemones.size())
	# --- pet a ray
	var r0: Dictionary = rp.rays[1]
	var sp = r0["spot"]
	T.near(sp, Vector3(0, 0.3, 1.2))
	await T.frames(2)
	var pets0: int = rp.pets
	sp.interact()
	await T.frames(2)
	var hearts_on := 0
	for h in zi.hearts_pool:
		if (h[0] as Node3D).visible:
			hearts_on += 1
	T.check("zoo: petting a ray -> flutter, hearts, stamp", rp.pets == pets0 + 1 and float(r0["flutter"]) > 0.5 and hearts_on > 0 and Game.flag("zoo_st_rays"), "hearts %d" % hearts_on)
	# --- Ray Wrangle (driven with a fake Wren that gets behind each ray)
	T.tp(zi.global_position + Vector3(0, 3, 46))
	await T.frames(2)
	var g0: int = Game.glass
	rp.start_wrangle()
	var steps := 0
	while rp.game_on and steps < 1600:
		rp.tick(0.05, rp.autopilot_pos())
		steps += 1
	print("      (zoo wrangle: %d steps = %.1f s of %.0f s)" % [steps, steps * 0.05, rp.GAME_TIME])
	T.check("zoo: Ray Wrangle is winnable in time", rp.wins >= 1 and not rp.game_on, "penned %d, %d steps, %.1f s left" % [rp.penned_count(), steps, rp.game_left])
	await T.idle()
	T.check("zoo: wrangle pays out (first win)", Game.flag("zoo_wrangled") and Game.glass >= g0 + zi.WRANGLE_FIRST, "%d -> %d" % [g0, Game.glass])
	# --- aquarium
	var aq = zi.aquarium
	T.check("zoo: aquarium built with fish (reef school, bait ball, jellies, Gulliver)", aq != null and aq.reef_mm.instance_count >= 50 and aq.bait_mm.instance_count >= 50 and aq.jelly_mm.instance_count >= 30 and aq.whale != null and aq.rays.size() == 3)
	var p0: Vector3 = aq.reef_pos[0]
	var w0: Vector3 = aq.whale.position
	for k in 40:
		aq.tick(0.05)
	var inside := true
	for p in aq.reef_pos:
		var v: Vector3 = p
		if v.x < aq.REEF_MIN.x - 0.01 or v.x > aq.REEF_MAX.x + 0.01 or v.y < aq.REEF_MIN.y - 0.01 or v.y > aq.REEF_MAX.y + 0.01:
			inside = false
	T.check("zoo: reef boids swim and stay in their tank", (aq.reef_pos[0] as Vector3).distance_to(p0) > 0.3 and inside and aq.whale.position.distance_to(w0) > 0.2)
	# the tunnel floor is walkable
	var tun: Vector3 = aq.to_global(Vector3(0, 0, -20))
	var y: float = T._ray_y(tun)
	T.check("zoo: aquarium tunnel has a floor + roof", y > tun.y - 0.5 and y < tun.y + 0.6 or y > tun.y + 6.0, "%.2f vs %.2f" % [y, tun.y])
	# --- exhibit reactions
	zi.spots["otters"].interact()
	zi.spots["seal"].interact()
	zi.spots["carousel"].interact()
	var an: Node3D = zi.anemones[0][0]
	var swapped0: bool = zi.swapped
	for s in zi.get_children():
		if s is ZooSpot and s.prompt_text.begins_with("Poke the anemone"):
			s.interact()
			break
	for s in zi.get_children():
		if s is ZooSpot and s.prompt_text.begins_with("Offer the hermit"):
			s.interact()
			break
	for k in 40:
		zi.animate(0.05)
	var tent: Node3D = an.get_node("Body/Tent")
	var pb: Node3D = zi.puffer.get_node("Body")
	T.check("zoo: exhibits react (otters wobble, puffer puffs, anemone closes, crabs swap shells)", zi.otter_wobble > 0.0 and pb.scale.x > 1.4 and tent.scale.x < 0.5 and zi.swapped != swapped0 and zi.carousel_boost > 0.0, "puff %.2f tent %.2f" % [pb.scale.x, tent.scale.x])
	await T.idle()
	# --- Zoo Passport: visit every exhibit, then show Tilly
	var sh0: int = Story.shards()
	var all_spots: Array = []
	for id in zi.spots:
		all_spots.append(zi.spots[id])
	for id in aq.spots:
		all_spots.append(aq.spots[id])
	for s in all_spots:
		T.near(s, Vector3(0, 0.3, 1.0))
		await T.frames(1)
		await T.talk(s)
	T.check("zoo: every exhibit stamps the passport (13/13)", zi.stamps() == zi.STAMPS.size() and zi.STAMPS.size() == 13 and Story.quest_state("zoo") == "active", "%d stamps, missing %s" % [zi.stamps(), str(zi.missing())])
	T.near(zi.tilly, Vector3(0, 0.3, 1.8))
	await T.frames(2)
	var ok: bool = await T.talk(zi.tilly)
	T.check("zoo: full passport -> Gem Shard + quest done", ok and Game.flag("shard_zoo") and Story.shards() == sh0 + 1 and Story.quest_state("zoo") == "done" and "zoo" in Story.SHARDS)
	# chat with the staff + a visitor
	var talked := true
	for n in [zi.gordo, zi.npcs[3]]:
		T.near(n, Vector3(0, 0.3, 1.8))
		await T.frames(2)
		talked = talked and await T.talk(n, [1])
	T.check("zoo: staff + visitors chat", talked)
