extends RefCounted
## CORE (Dune chapters): the campaign ORDER [1, 8, 2, 9, 3, 4, 5, 6] (+7 true finale).
## Positions vs ids, main's next-mission chain, a whole campaign chain visiting 8 and 9,
## the card number, mission select rows, unlocks and old-save migration.

const SAVE := preload("res://scripts/bs_save.gd")
const Meta := preload("res://scripts/bs_meta.gd")
const TEST_PATH := "user://bioslop_campaigntest.json"


static func _write(d: Dictionary) -> void:
	SAVE.erase_files()
	var f := FileAccess.open(SAVE.path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()


static func run(t) -> void:
	SAVE.missing = []
	SAVE.refresh()
	if SAVE.count() == SAVE.ORDER.size():
		await _full(t)
	else:
		t.ok(true, "campaign: not every chapter is built in this copy (%s): the full-order checks are skipped" % str(SAVE.order()))
	await _missing(t)


## A chapter not built yet (D2's bs_m9.gd missing): the campaign skips it everywhere.
static func _missing(t) -> void:
	var main = t.main
	var real_path: String = SAVE.path
	SAVE.missing = [9]
	SAVE.refresh()
	t.ok(SAVE.order() == [1, 8, 2, 3, 4, 5, 6] and SAVE.count() == 7, "missing D2: the order skips id 9 (%s)" % str(SAVE.order()))
	t.ok(SAVE.pos_of(8) == 2 and SAVE.pos_of(2) == 3 and SAVE.pos_of(3) == 4 and SAVE.pos_of(6) == 7 and SAVE.pos_of(7) == 8 and SAVE.id_at(4) == 3, "missing D2: D1 is MISSION 2, M2 is MISSION 3, M3 is MISSION 4, the finale 8")
	var last0 := int(main.last_mission)
	var idx0 := int(main.mission_idx)
	main.last_mission = 6
	var nexts := {}
	for id in [1, 8, 2, 3, 6]:
		main.mission_idx = id
		nexts[id] = main._next_id()
	t.ok(nexts == {1: 8, 8: 2, 2: 3, 3: 4, 6: 0}, "missing D2: next mission goes 1 > 8 > 2 > 3 ... > 6 > end (%s)" % str(nexts))
	main.last_mission = last0
	main.mission_idx = idx0
	t.ok(Meta.mission_value(3) == Meta.mission_value(2) + 5, "missing D2: M3 pays right after M2")
	SAVE.path = TEST_PATH
	SAVE.erase_files()
	SAVE.unlock(3)
	var rows: Array = []
	for i in SAVE.unlocked():
		rows.append(SAVE.id_at(i + 1))
	t.ok(rows == [1, 8, 2, 3], "missing D2: Mission Select lists 1, 8, 2, 3 after reaching M3 (%s)" % str(rows))
	SAVE.missing = []   # D2 lands later: M3 stays open and D2 slots in before it
	SAVE.refresh()
	var rows2: Array = []
	for i in SAVE.unlocked():
		rows2.append(SAVE.id_at(i + 1))
	if SAVE.count() == SAVE.ORDER.size():
		t.ok(rows2 == [1, 8, 2, 9, 3], "D2 lands later: the same save lists 1, 8, 2, 9, 3 (nothing lost) (%s)" % str(rows2))
	SAVE.erase_files()
	SAVE.path = real_path
	SAVE.missing = []
	SAVE.refresh()


static func _full(t) -> void:
	var main = t.main
	# ---------------------------------------------------------------- the order
	t.ok(SAVE.ORDER == [1, 8, 2, 9, 3, 4, 5, 6] and SAVE.FINALE == 7 and SAVE.MISSIONS == SAVE.ORDER.size(), "campaign: ORDER is 1, 8, 2, 9, 3, 4, 5, 6 (+7 finale)")
	var round_trip := true
	for i in SAVE.ORDER.size():
		if SAVE.id_at(i + 1) != int(SAVE.ORDER[i]) or SAVE.pos_of(int(SAVE.ORDER[i])) != i + 1:
			round_trip = false
	t.ok(round_trip and SAVE.pos_of(8) == 2 and SAVE.pos_of(2) == 3 and SAVE.pos_of(9) == 4 and SAVE.pos_of(6) == 8, "campaign: pos_of / id_at round-trip (D1 = MISSION 2, D2 = MISSION 4)")
	t.ok(SAVE.pos_of(7) == 9 and SAVE.id_at(9) == 7 and SAVE.pos_of(0) == 0 and SAVE.id_at(0) == 0, "campaign: the finale is position 9; the sandbox is 0")
	var chain: Array = [1]
	while chain.size() < 12 and SAVE.next_after(int(chain.back())) != 0:
		chain.append(SAVE.next_after(int(chain.back())))
	t.ok(chain == [1, 8, 2, 9, 3, 4, 5, 6], "campaign: next_after chains 1 > 8 > 2 > 9 > 3 > 4 > 5 > 6 > end (%s)" % str(chain))
	t.ok(str(SAVE.name_of(8)[0]) != "" and str(SAVE.name_of(9)[0]) != "" and str(SAVE.name_of(7)[0]) != "", "campaign: fallback names exist for ids 7, 8, 9")

	# ---------------------------------------------------------------- main's next-mission chain (no loads)
	var last0 := int(main.last_mission)
	var idx0 := int(main.mission_idx)
	var nexts := {}
	for id in [1, 8, 2, 9, 3, 4, 5, 6]:
		main.mission_idx = id
		nexts[id] = main._next_id()
	t.ok(nexts == {1: 8, 8: 2, 2: 9, 9: 3, 3: 4, 4: 5, 5: 6, 6: 0}, "main: next mission follows the ORDER and ends after M6 (%s)" % str(nexts))
	main.last_mission = 7
	main.mission_idx = 6
	var to7 := int(main._next_id())
	main.mission_idx = 7
	var after7 := int(main._next_id())
	main.mission_idx = 9
	var nine_to := int(main._next_id())
	t.ok(to7 == 7 and after7 == 0 and nine_to == 3, "main: TRUE FINALE runs go 6 > 7 > end, and D2 still leads to M3 (%d %d %d)" % [to7, after7, nine_to])
	main.last_mission = 8   # a run ending at D1 (tests / custom): 8 is the last one
	main.mission_idx = 8
	t.ok(int(main._next_id()) == 0, "main: last_mission = 8 ends the run after D1")
	main.last_mission = last0
	main.mission_idx = idx0

	# ---------------------------------------------------------------- unlocks + migration (scratch save)
	var real_path: String = SAVE.path
	SAVE.path = TEST_PATH
	SAVE.erase_files()
	t.ok(SAVE.unlocked() == 1, "save: a fresh file opens chapter 1")
	SAVE.unlock(8)
	t.ok(SAVE.unlocked() == 2, "save: reaching D1 (id 8) opens chapter 2")
	SAVE.unlock(9)
	t.ok(SAVE.unlocked() == 4, "save: reaching D2 (id 9) opens chapters 1-4")
	SAVE.unlock(7)
	SAVE.unlock(0)
	t.ok(SAVE.unlocked() == 4, "save: the finale / sandbox don't move the select list")
	_write({"version": 2, "unlocked": 3})
	t.ok(SAVE.unlocked() == 5, "save: an old v2 save with M3 open keeps M3 (and opens D1/D2 before it) (%d)" % SAVE.unlocked())
	var rows: Array = []
	for i in SAVE.unlocked():
		rows.append(SAVE.id_at(i + 1))
	t.ok(rows == [1, 8, 2, 9, 3], "save: mission select rows are ids 1, 8, 2, 9, 3 (%s)" % str(rows))
	_write({"unlocked": 1})
	t.ok(SAVE.unlocked() == 1, "save: an old save with only M1 still opens just M1")
	_write({"version": 2, "unlocked": 2})
	t.ok(SAVE.unlocked() == 3, "save: an old save with M2 open opens 1, D1, 2")
	_write({"version": 2, "unlocked": 6})
	t.ok(SAVE.unlocked() == SAVE.MISSIONS, "save: an old save with everything open opens all 8 chapters")
	_write({"version": 2, "unlocked": 99})
	t.ok(SAVE.unlocked() == SAVE.MISSIONS, "save: a junk old count clamps to all chapters")
	SAVE.add_score("MIG", 5, 1, "easy")   # any save rewrites it as v3: the migrated value sticks, no double migration
	var raw = JSON.parse_string(FileAccess.get_file_as_string(SAVE.path))
	t.ok(raw is Dictionary and int(raw.get("version", 0)) == 3 and int(raw.get("unlocked", 0)) == SAVE.MISSIONS and SAVE.unlocked() == SAVE.MISSIONS, "save: the migrated file is rewritten as v3 (%s)" % str(raw))
	_write({"version": 3, "unlocked": 2})
	t.ok(SAVE.unlocked() == 2, "save: a v3 file is read as positions (no migration)")
	SAVE.add_score("AAA", 10, 9, "easy")
	t.ok(int(SAVE.scores()[0]["mission"]) == 9, "save: a score on D2 keeps its id 9")
	SAVE.erase_files()
	SAVE.path = real_path

	# ---------------------------------------------------------------- meta pays by position
	t.ok(Meta.mission_value(8) == Meta.mission_value(1) + 5 and Meta.mission_value(2) == Meta.mission_value(8) + 5 and Meta.mission_value(6) > Meta.mission_value(9) and Meta.mission_value(7) == 80, "meta: missions pay by chapter position (D1 between M1 and M2); the finale pays 80")

	# ---------------------------------------------------------------- a whole campaign chain, really loading
	SAVE.path = TEST_PATH
	SAVE.erase_files()
	main.last_mission = 6
	await t.start(1, "easy", 1)
	var seen: Array = [int(main.mission_idx)]
	var titles: Array = []
	for i in 7:
		main.next_mission()
		await t.wait_until(func(): return main.state == "playing", 1200)
		await t.wait_phys(2)
		seen.append(int(main.mission_idx))
		if int(main.mission_idx) in [8, 9]:
			titles.append(str(main.mission.title))
	t.ok(seen == [1, 8, 2, 9, 3, 4, 5, 6], "campaign run: next_mission visits 1, 8, 2, 9, 3, 4, 5, 6 (%s)" % str(seen))
	t.ok(titles.size() == 2 and str(titles[0]) != "" and str(titles[1]) != "", "campaign run: ids 8 and 9 load (bs_m8/bs_m9 or the sandbox stand-in) (%s)" % str(titles))
	t.ok(SAVE.unlocked() == SAVE.MISSIONS, "campaign run: reaching M6 opened every chapter (%d)" % SAVE.unlocked())
	main.mission_idx = 6
	t.ok(int(main._next_id()) == 0, "campaign run: after M6 the run ends (no true finale)")
	var sh = main.get("shell")
	if sh != null and is_instance_valid(sh) and sh.has_method("last_mission"):
		t.ok(int(sh.last_mission()) == 6, "shell: last_mission() is the last chapter id 6")
	await t.start(1, "easy", 0)
	SAVE.erase_files()
	SAVE.path = real_path
	main.last_mission = last0
