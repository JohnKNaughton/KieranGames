extends RefCounted
## Economy / progression invariants (balance pass). Driven by side_steps.gd:
##   await preload("res://scripts/economy_steps.gd").run(T)
## Static checks: they scan the game scripts' source text, so they keep
## holding as content is added. What they guard:
##   * every Gem Shard id in Story.SHARDS has a place in the world that gives it,
##     and the shard count divides into whole Health Gems (4 shards = 1 Gem);
##   * every side quest can be started and finished;
##   * the rubies you can pick up add up to well over the cost of everything
##     permanent in the shops (Naval Yard upgrades + sail colours + Kettle);
##   * prices stay modest, and boat speed is sold in exactly one place.

const Story = preload("res://scripts/story.gd")
const Ship = preload("res://scripts/ship_upgrades.gd")

## Scripts that are tests / tools, not game content.
const SKIP := ["_test.gd", "_steps.gd", "_shots.gd", "_lineup.gd", "_probe.gd", "zoo_perf.gd", "story.gd"]


static func _sources() -> Dictionary:
	var out := {}
	var d := DirAccess.open("res://scripts")
	if d == null:
		return out
	for f in d.get_files():
		if not f.ends_with(".gd"):
			continue
		var skip := false
		for s in SKIP:
			if f.ends_with(s):
				skip = true
		if skip:
			continue
		out[f] = FileAccess.get_file_as_string("res://scripts/" + f)
	return out


static func _sum(re: RegEx, text: String) -> int:
	var n := 0
	for m in re.search_all(text):
		n += int(m.get_string(1))
	return n


static func run(T) -> void:
	var src := _sources()
	T.check("economy: game scripts readable", src.size() > 40, str(src.size()))
	if src.is_empty():
		return
	var all_text := "\n".join(src.values())
	# --- Gem Shards: each id has a source; the total makes whole Gems
	var missing: Array = []
	for id in Story.SHARDS:
		var re := RegEx.new()
		re.compile("give_shard\\(\"%s\"\\)|bind\\(\"%s\"\\)|shard_chest\\([^\\n]*\"%s\"" % [id, id, id])
		if re.search(all_text) == null:
			missing.append(id)
	T.check("economy: every Gem Shard has a source in the world", missing.is_empty(), str(missing))
	T.check("economy: Gem Shards make whole Health Gems (multiple of 4)", Story.SHARDS.size() % 4 == 0, str(Story.SHARDS.size()))
	var dup := {}
	for id in Story.SHARDS:
		dup[id] = int(dup.get(id, 0)) + 1
	T.check("economy: no duplicate shard ids", dup.size() == Story.SHARDS.size())
	# --- side quests: each can start and finish
	var stuck: Array = []
	for q in Story.SIDE_QUESTS:
		var id := str(q[0])
		var starts := all_text.contains("start_quest(\"%s\")" % id)
		var ends := all_text.contains("finish_quest(\"%s\")" % id) or all_text.contains("\"sq_%s_done\"" % id)
		if not (starts and ends):
			stuck.append(id)
	T.check("economy: every side quest can start and finish", stuck.is_empty(), str(stuck))
	# --- rubies in vs. rubies out
	var re_add := RegEx.new()
	re_add.compile("add_glass\\((\\d+)\\)")            # positive literal payouts
	var re_chest := RegEx.new()
	re_chest.compile("\"glass\":\\s*(\\d+)")           # chest rewards + island chest table
	var income := _sum(re_add, all_text) + _sum(re_chest, all_text)
	var hb = load("res://scripts/horse_island.gd")
	for k in hb.PRIZE:
		income += int(hb.PRIZE[k])
	income += int(load("res://scripts/zoo_island.gd").WRANGLE_FIRST)
	var naval := 0
	var top := 0
	for u in Ship.UPGRADES:
		naval += int(u[1])
		top = maxi(top, int(u[1]))
	var sails := 0
	for k in Ship.SAILS:
		sails += int(Ship.SAILS[k][1])
	var fairy := int(load("res://scripts/world_islands.gd").FAIRY_PRICE)
	var spend := naval + sails + 120 + fairy        # + Kettle's Gem Container and a fairy
	print("      economy: one-time rubies ~%d, permanent shop costs %d (naval %d, sails %d)" % [income, spend, naval, sails])
	T.check("economy: rubies obtainable >= every Naval Yard upgrade", income >= naval, "%d vs %d" % [income, naval])
	T.check("economy: rubies obtainable cover all permanent shop items with room to spare (x1.5)", income * 2 >= spend * 3, "%d vs %d" % [income, spend])
	T.check("economy: modest prices (no upgrade over 150)", top <= 150, str(top))
	# --- one source of boat speed: Kettle no longer sells a Swift Sail
	T.check("economy: boat speed is only sold at the Naval Yard (Swift Canvas)", not all_text.contains("sail_level +=") and Ship.price("sails") > 0)
	await T.idle()
