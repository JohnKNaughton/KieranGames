extends RefCounted
## BIOSLOP META-PROGRESSION (META): the persistent profile + THE SLOP LAB economy.
##   const Meta = preload("res://scripts/bs_meta.gd")      (everything is static)
## File: user://bioslop_meta.json (atomic: temp file then rename; a .bak copy of the last good
## file; versioned; a corrupt or missing file falls back to the .bak, then to a fresh profile).
##
## PROFILE
##   Meta.load_profile() -> Dictionary (cached),  Meta.save_profile() -> bool,  Meta.reset() (tests)
##   Meta.reload_profile() (drop the cache; NOT "reload": that name is Script.reload and wipes statics)
##   Meta.path  (static; tests point it elsewhere)
##   Meta.jars() -> int,  Meta.stats() -> Dictionary (runs clears clears_plus true_clears m1_clears
##       deaths kills bosses rescues friends missions jars_earned jars_spent bought best_mission)
##   Meta.clears() -> int
## UNLOCKS (catalog in bs_unlocks.gd)
##   Meta.is_unlocked(id) -> bool,  Meta.unlocked_ids() -> Array
##   Meta.state(id) -> "owned" | "buyable" | "poor" (reqs ok, not enough jars) | "locked" (reqs/needs missing)
##   Meta.can_buy(id) -> bool,  Meta.buy(id) -> bool (spends jars, saves)
##   Meta.unlocked_snacks() -> Array of owned snack-pack ids (UPGRADES: Snacks.pool(Meta.unlocked_snacks()))
##   Meta.draft_opts() -> {unlocked_snacks: [snack ids], cards, rerolls, start_snacks: [ids], luck_rare, luck_sloppy, double_first}
##       (UPGRADES' bs_draft reads this);  Meta.pack_map() -> {pack id: [snack ids]}
##   Meta.has_new() -> bool  (something buyable not yet looked at: a "NEW!" badge on the title's SLOP LAB row)
##   Meta.draft_perks() -> {cards: 3+n, rerolls: n, start: ""|"common"|"rare", luck_rare: f, luck_sloppy: f, double_first: bool}
##   Meta.hero_visible(hero_id) -> bool   (the lobby hides secret heroes until owned)
##   Meta.secret_heroes() -> Array of roster ids that are secret (owned or not)
## FEATS + MILESTONES
##   Meta.is_feat_done(id) -> bool,  Meta.feats_done() -> Array
##   Meta.slop_plus_unlocked() -> bool  (1 clear),  Meta.true_finale_unlocked() -> bool (3 clears)
##   Meta.next_mission_after(idx) -> int  (6, the last chapter in SAVE.ORDER -> 7 when the true finale is unlocked AND bs_m7.gd exists; else 0 = end)
## RUN
##   Meta.mutators_owned() -> Array of mutator ids,  Meta.loadouts_owned() -> Array of unlock ids
##   Meta.run_cfg() -> {mutators: [], loadouts: [], slop_plus: bool}   (last picks, saved)
##   Meta.set_run_cfg(cfg),  Meta.active_mutators() -> Array (the saved picks that are still owned)
##   Meta.begin_run(main, cfg = run_cfg()) -> void   call it RIGHT BEFORE main.start_run(...): adds the
##       feat tracker (bs_feats.gd) + the mutator/loadout/SLOP+ node (bs_mutators.gd) under main
##   Meta.end_run(main) -> Dictionary   call it when the run is over (game over, ending, quit): awards
##       jars, saves, removes the tracker; returns award_run's result (feed it to bs_run_summary)
##   Meta.award_run(summary) -> Dictionary {lines: [[label, jars]], total, jars_before, jars_after,
##       new_feats: [ids], gifts: [unlock ids], milestones: [ids], affordable: [unlock ids], summary}

const Unlocks = preload("res://scripts/bs_unlocks.gd")
const SAVE = preload("res://scripts/bs_save.gd")   # CORE: SAVE.ORDER / pos_of (the Dune chapters' campaign order)
const VERSION := 1
const MILESTONE_SLOP_PLUS := 1
const MILESTONE_TRUE := 3

static var path := "user://bioslop_meta.json"
static var _data = null


static func defaults() -> Dictionary:
	return {"version": VERSION, "jars": 0,
		"stats": {"runs": 0, "clears": 0, "clears_plus": 0, "true_clears": 0, "m1_clears": 0, "deaths": 0, "kills": 0,
			"bosses": 0, "rescues": 0, "friends": 0, "missions": 0, "jars_earned": 0, "jars_spent": 0, "bought": 0,
			"best_mission": 0, "dares_tried": 0, "dares_won": 0},
		"unlocked": {}, "feats": {}, "milestones": {}, "seen": {}, "dares": {},
		"cfg": {"mutators": [], "loadouts": [], "slop_plus": false}}


# ------------------------------------------------------------------ file

static func _read(p: String):
	if not FileAccess.file_exists(p):
		return null
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return null
	var raw = JSON.parse_string(f.get_as_text())
	f.close()
	return raw if raw is Dictionary else null


## Merge whatever survived in `src` onto fresh defaults (types checked; junk dropped).
static func _clean(src: Dictionary) -> Dictionary:
	var d := defaults()
	d["jars"] = maxi(0, int(src.get("jars", 0))) if (src.get("jars", 0) is float or src.get("jars", 0) is int) else 0
	var st_src = src.get("stats", {})
	if st_src is Dictionary:
		for k in (d["stats"] as Dictionary).keys():
			var v = st_src.get(k, 0)
			if v is float or v is int:
				d["stats"][k] = maxi(0, int(v))
	for key in ["unlocked", "feats", "milestones", "seen", "dares"]:   # dares: DARES' cleared dare ids
		var s = src.get(key, {})
		if s is Dictionary:
			for k in s:
				d[key][str(k)] = true
	var c = src.get("cfg", {})
	if c is Dictionary:
		for key in ["mutators", "loadouts"]:
			if c.get(key, []) is Array:
				for v in c.get(key, []):
					d["cfg"][key].append(str(v))
		d["cfg"]["slop_plus"] = bool(c.get("slop_plus", false)) if c.get("slop_plus", false) is bool else false
	return d


static func load_profile() -> Dictionary:
	if _data != null:
		return _data
	var raw = _read(path)
	if raw == null:
		raw = _read(path + ".bak")
	_data = _clean(raw) if raw != null else defaults()
	return _data


static func save_profile() -> bool:
	var d := load_profile()
	d["version"] = VERSION
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, "\t"))
	f.close()
	var dir := DirAccess.open(path.get_base_dir())
	if dir == null:
		return false
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			dir.remove((path + ".bak").get_file())
		dir.rename(path.get_file(), (path + ".bak").get_file())
	return dir.rename(tmp.get_file(), path.get_file()) == OK


## Drop the cache (next call re-reads the file).
static func reload_profile() -> void:
	_data = null


## Tests: wipe the profile at `path` (and its .bak/.tmp).
static func reset() -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p) if p.begins_with("user://") else p)
	_data = defaults()


# ------------------------------------------------------------------ basics

static func jars() -> int:
	return int(load_profile()["jars"])


static func add_jars(n: int) -> void:
	var d := load_profile()
	d["jars"] = maxi(0, int(d["jars"]) + n)


static func stats() -> Dictionary:
	return load_profile()["stats"]


static func clears() -> int:
	return int(stats().get("clears", 0))


static func is_unlocked(id: String) -> bool:
	return (load_profile()["unlocked"] as Dictionary).has(id)


static func unlocked_ids() -> Array:
	return (load_profile()["unlocked"] as Dictionary).keys()


static func is_feat_done(id: String) -> bool:
	return (load_profile()["feats"] as Dictionary).has(id)


static func feats_done() -> Array:
	return (load_profile()["feats"] as Dictionary).keys()


static func slop_plus_unlocked() -> bool:
	return clears() >= MILESTONE_SLOP_PLUS


static func true_finale_unlocked() -> bool:
	return clears() >= MILESTONE_TRUE


static func next_mission_after(idx: int) -> int:
	if idx == 6 and true_finale_unlocked() and ResourceLoader.exists("res://scripts/bs_m7.gd"):
		return 7
	return 0


# ------------------------------------------------------------------ unlock rules

static func needs_met(need: Dictionary) -> bool:
	var st := stats()
	if need.has("clears") and int(st.get("clears", 0)) < int(need["clears"]):
		return false
	if need.has("m1_clears") and int(st.get("m1_clears", 0)) < int(need["m1_clears"]):
		return false
	if need.has("true_clears") and int(st.get("true_clears", 0)) < int(need["true_clears"]):
		return false
	if need.has("owned") and unlocked_ids().size() < int(need["owned"]):
		return false
	if need.has("feat") and not is_feat_done(str(need["feat"])):
		return false
	return true


static func reqs_met(id: String) -> bool:
	var it: Dictionary = Unlocks.get_item(id)
	if it.is_empty():
		return false
	for r in it.get("req", []):
		if not is_unlocked(str(r)):
			return false
	return needs_met(it.get("need", {}))


static func state(id: String) -> String:
	if is_unlocked(id):
		return "owned"
	if not reqs_met(id):
		return "locked"
	return "buyable" if jars() >= int(Unlocks.get_item(id).get("cost", 0)) else "poor"


static func can_buy(id: String) -> bool:
	return state(id) == "buyable"


static func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	var cost := int(Unlocks.get_item(id).get("cost", 0))
	var d := load_profile()
	d["jars"] = int(d["jars"]) - cost
	d["unlocked"][id] = true
	d["stats"]["jars_spent"] = int(d["stats"]["jars_spent"]) + cost
	d["stats"]["bought"] = int(d["stats"]["bought"]) + 1
	_lab_feats()
	save_profile()
	return true


## Lab-side feats (Lab Rat, Mad Scientist, Jar Hoarder): returns the newly done ids (jars added).
static func _lab_feats() -> Array:
	var F = load("res://scripts/bs_feats.gd")
	var d := load_profile()
	var got: Array = []
	var cand: Array = []
	if int(d["stats"]["bought"]) >= 10:
		cand.append("lab_rat")
	if unlocked_ids().size() >= Unlocks.ITEMS.size():
		cand.append("mad_scientist")
	if int(d["jars"]) >= 800:
		cand.append("jar_hoarder")
	for fid in cand:
		if not is_feat_done(fid):
			d["feats"][fid] = true
			var j := int(F.get_feat(fid).get("jars", 0))
			d["jars"] = int(d["jars"]) + j
			d["stats"]["jars_earned"] = int(d["stats"]["jars_earned"]) + j
			got.append(fid)
	return got


## Free unlocks whose `need` is now met (cost 0) + feat gifts. Returns the new ids.
static func _grant_gifts() -> Array:
	var F = load("res://scripts/bs_feats.gd")
	var d := load_profile()
	var out: Array = []
	for it in Unlocks.ITEMS:
		var id := str(it["id"])
		if is_unlocked(id):
			continue
		if int(it.get("cost", 0)) == 0 and reqs_met(id):
			d["unlocked"][id] = true
			out.append(id)
	for fid in feats_done():
		var g := str(F.get_feat(fid).get("gift", ""))
		if g != "" and not is_unlocked(g) and Unlocks.get_item(g).size() > 0:
			d["unlocked"][g] = true
			out.append(g)
	return out


static func draft_perks() -> Dictionary:
	var p := {"cards": 3, "rerolls": 0, "start": "", "luck_rare": 0.0, "luck_sloppy": 0.0, "double_first": false}
	for id in unlocked_ids():
		var it: Dictionary = Unlocks.get_item(str(id))
		if str(it.get("cat", "")) != "draft":
			continue
		var dd: Dictionary = it.get("data", {})
		p["cards"] = int(p["cards"]) + int(dd.get("cards", 0))
		p["rerolls"] = int(p["rerolls"]) + int(dd.get("rerolls", 0))
		p["luck_rare"] = float(p["luck_rare"]) + float(dd.get("luck_rare", 0.0))
		p["luck_sloppy"] = float(p["luck_sloppy"]) + float(dd.get("luck_sloppy", 0.0))
		if dd.has("start") and (str(dd["start"]) == "rare" or str(p["start"]) == ""):
			p["start"] = str(dd["start"])
		if bool(dd.get("double_first", false)):
			p["double_first"] = true
	return p


static func unlocked_snacks() -> Array:
	var out: Array = []
	for id in Unlocks.SNACK_PACKS:
		if is_unlocked(id):
			out.append(id)
	return out


static func _snacks():
	if ResourceLoader.exists("res://scripts/bs_snacks.gd"):
		var s = load("res://scripts/bs_snacks.gd")
		if s != null:
			return s
	return null


static func _snack_rank(S, id: String) -> int:
	var e = S.get_s(id) if S.has_method("get_s") else {}
	var r := str(e.get("rarity", "common")) if e is Dictionary else "common"
	return {"common": 0, "rare": 1, "sloppy": 2, "legendary": 2}.get(r, 1)


## {pack unlock id: [snack ids]}. A snack's own "pack" field wins; the rest are dealt out over the
## packs in catalog order, commons first, SLOPPIES last (so later packs are wilder).
static func pack_map() -> Dictionary:
	var out := {}
	for p in Unlocks.SNACK_PACKS:
		out[p] = []
	var S = _snacks()
	if S == null or not S.has_method("unlockables"):
		return out
	var loose: Array = []
	for e in S.unlockables():
		var sid := str(e.get("id", "")) if e is Dictionary else str(e)
		if sid == "":
			continue
		var se = S.get_s(sid) if S.has_method("get_s") else {}
		var pk := str(se.get("pack", "")) if se is Dictionary else ""
		if out.has(pk):
			(out[pk] as Array).append(sid)
		else:
			loose.append(sid)
	var ranked: Array = []
	for i in loose.size():
		ranked.append([_snack_rank(S, str(loose[i])), i, str(loose[i])])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var n := Unlocks.SNACK_PACKS.size()
	for i in ranked.size():
		var k := mini(n - 1, int(floor(float(i) * n / maxf(1.0, float(ranked.size())))))
		(out[Unlocks.SNACK_PACKS[k]] as Array).append(str(ranked[i][2]))
	return out


## The META-locked snack ids the squad has unlocked (owned packs).
static func unlocked_snack_ids() -> Array:
	var pm := pack_map()
	var out: Array = []
	for p in unlocked_snacks():
		out.append_array(pm.get(p, []))
	return out


## UPGRADES' draft asks for this (see BIOSLOP.md Status, 12:17 UPGRADES).
static func draft_opts() -> Dictionary:
	var dp := draft_perks()
	var ul := unlocked_snack_ids()
	var start: Array = []
	var want := str(dp.get("start", ""))
	var S = _snacks()
	if want != "" and S != null and S.has_method("pool"):
		var cands: Array = []
		for sid in S.pool([], ul, 1):
			if _snack_rank(S, str(sid)) == (1 if want == "rare" else 0):
				cands.append(str(sid))
		if not cands.is_empty():
			start.append(cands[randi() % cands.size()])
	return {"unlocked_snacks": ul, "cards": int(dp["cards"]), "rerolls": int(dp["rerolls"]), "start_snacks": start,
		"luck_rare": float(dp["luck_rare"]), "luck_sloppy": float(dp["luck_sloppy"]), "double_first": bool(dp["double_first"])}


static func secret_heroes() -> Array:
	return Unlocks.HERO_IDS.values()


static func hero_visible(hero_id: String) -> bool:
	var u: String = Unlocks.unlock_for_hero(hero_id)
	return u == "" or is_unlocked(u)


static func mutators_owned() -> Array:
	var out: Array = []
	for it in Unlocks.in_cat("mutator"):
		if is_unlocked(str(it["id"])):
			out.append(str(it["data"]["mut"]))
	return out


static func loadouts_owned() -> Array:
	var out: Array = []
	for it in Unlocks.in_cat("loadout"):
		if is_unlocked(str(it["id"])):
			out.append(str(it["id"]))
	return out


## True when the run-start picker has anything to show.
static func picker_needed() -> bool:
	return not mutators_owned().is_empty() or not loadouts_owned().is_empty() or slop_plus_unlocked()


static func run_cfg() -> Dictionary:
	var c: Dictionary = load_profile()["cfg"]
	var muts: Array = []
	for m in c.get("mutators", []):
		if mutators_owned().has(str(m)):
			muts.append(str(m))
	var lo: Array = []
	for l in c.get("loadouts", []):
		if is_unlocked(str(l)):
			lo.append(str(l))
	return {"mutators": muts, "loadouts": lo, "slop_plus": bool(c.get("slop_plus", false)) and slop_plus_unlocked()}


static func set_run_cfg(cfg: Dictionary) -> void:
	var d := load_profile()
	d["cfg"] = {"mutators": (cfg.get("mutators", []) as Array).duplicate(), "loadouts": (cfg.get("loadouts", []) as Array).duplicate(),
		"slop_plus": bool(cfg.get("slop_plus", false))}
	save_profile()


static func active_mutators() -> Array:
	return run_cfg()["mutators"]


# ------------------------------------------------------------------ run glue

static func begin_run(main: Node, cfg = null) -> void:
	if main == null:
		return
	var c: Dictionary = run_cfg() if cfg == null else cfg
	for n in ["BsFeats", "BsMutators"]:
		var old := main.get_node_or_null(n)
		if old != null:
			main.remove_child(old)
			old.queue_free()
	var trk: Node = load("res://scripts/bs_feats.gd").new()
	main.add_child(trk)
	trk.setup(main, c)
	var mu: Node = load("res://scripts/bs_mutators.gd").new()
	main.add_child(mu)
	mu.setup(main, c)
	if "last_mission" in main:   # CORE: next_mission() ends the run after main.last_mission
		main.set("last_mission", 7 if next_mission_after(6) == 7 else 6)


static func tracker(main: Node) -> Node:
	return main.get_node_or_null("BsFeats") if main != null else null


static func end_run(main: Node) -> Dictionary:
	var trk := tracker(main)
	var s: Dictionary = trk.summary() if trk != null else {}
	var dn := main.get_node_or_null("BsDares") if main != null else null   # DARES: the run's dare results
	if dn != null and dn.has_method("results"):
		s["dares"] = dn.results()
	var res := award_run(s)
	if trk != null:
		main.remove_child(trk)
		trk.queue_free()
	var mu := main.get_node_or_null("BsMutators") if main != null else null
	if mu != null:
		if mu.has_method("clear"):
			mu.clear()
		main.remove_child(mu)
		mu.queue_free()
	return res


static func mission_value(idx: int) -> int:
	# by chapter POSITION (1, 8, 2, 9, 3 ... pay 15, 20, 25 ...); the true finale (7) pays 80
	return 80 if idx == SAVE.FINALE else 10 + 5 * clampi(SAVE.pos_of(idx), 1, SAVE.count())


## The jar economy. Updates lifetime stats, feats, milestones and gifts; saves.
static func award_run(s: Dictionary) -> Dictionary:
	var F = load("res://scripts/bs_feats.gd")
	var d := load_profile()
	var st: Dictionary = d["stats"]
	var before := int(d["jars"])
	var affordable_before: Array = []
	for it in Unlocks.ITEMS:
		if state(str(it["id"])) == "buyable":
			affordable_before.append(str(it["id"]))
	var lines: Array = []
	var cleared: Array = s.get("cleared", [])
	var base := 5
	lines.append(["Showed up", 5])
	var mj := 0
	for idx in cleared:
		if int(idx) >= 1:
			mj += mission_value(int(idx))
	if mj > 0:
		lines.append(["Missions cleared x%d" % cleared.size(), mj])
	base += mj
	var reached := int(s.get("reached", 0))
	var prog := float(s.get("progress", 0.0))
	if reached >= 1 and not cleared.has(reached) and prog > 0.0:
		var pj := int(prog * mission_value(reached) * 0.6)
		if pj > 0:
			lines.append(["Mission %d progress %d%%" % [SAVE.pos_of(reached), int(prog * 100.0)], pj])
			base += pj
	var bj := int(s.get("bosses", 0)) * 15
	if bj > 0:
		lines.append(["Bosses popped x%d" % int(s.get("bosses", 0)), bj])
		base += bj
	var rj := int(s.get("rescues", 0)) * 2
	if rj > 0:
		lines.append(["Interns rescued x%d" % int(s.get("rescues", 0)), rj])
		base += rj
	var kj := int(float(s.get("kills", 0)) / 20.0)
	if kj > 0:
		lines.append(["Foes popped x%d" % int(s.get("kills", 0)), kj])
		base += kj
	var fn := int(s.get("friends_new", 0))
	var fo := maxi(0, int(s.get("friends_met", 0)) - fn)
	if fn > 0:
		lines.append(["New grotto friends x%d" % fn, fn * 10])
		base += fn * 10
	if fo > 0:
		lines.append(["Old friends visited x%d" % fo, fo * 2])
		base += fo * 2
	if bool(s.get("cleared_game", false)):
		lines.append(["GAME CLEAR BONUS", 60])
		base += 60
	if bool(s.get("true_clear", false)):
		lines.append(["TRUE FINALE BONUS", 150])
		base += 150
	# multipliers on the run part
	var mul := 1.0
	# DARES (bs_dares.gd): cleared dares pay their goo after the multipliers (fixed bonus)
	var dare_lines: Array = []
	for dr in s.get("dares", []):
		if dr is Dictionary:
			st["dares_tried"] = int(st.get("dares_tried", 0)) + 1
			if bool(dr.get("ok", false)):
				st["dares_won"] = int(st.get("dares_won", 0)) + 1
				d["dares"][str(dr.get("id", ""))] = true
				dare_lines.append(["DARE: %s" % str(dr.get("name", "")), int(dr.get("jars", 0))])
	if str(s.get("difficulty", "easy")) == "arcade":
		mul += 0.25
	if bool(s.get("slop_plus", false)):
		mul += 0.5
	var M = load("res://scripts/bs_mutators.gd")
	var mb := 0.0
	for m in s.get("mutators", []):
		mb += float(M.jar_bonus(str(m)))
	mul += minf(mb, 0.4)
	var total := base
	if mul > 1.001:
		var extra := int(round(base * (mul - 1.0)))
		var why: Array = []
		if str(s.get("difficulty", "easy")) == "arcade":
			why.append("ARCADE")
		if bool(s.get("slop_plus", false)):
			why.append("SLOP+")
		if mb > 0.0:
			why.append("MUTATORS")
		lines.append(["%s bonus x%.2f" % [" + ".join(why), mul], extra])
		total += extra
	for dl in dare_lines:
		lines.append(dl)
		total += int(dl[1])
	# lifetime stats
	st["runs"] = int(st["runs"]) + 1
	st["deaths"] = int(st["deaths"]) + int(s.get("deaths", 0))
	st["kills"] = int(st["kills"]) + int(s.get("kills", 0))
	st["bosses"] = int(st["bosses"]) + int(s.get("bosses", 0))
	st["rescues"] = int(st["rescues"]) + int(s.get("rescues", 0))
	st["friends"] = int(st["friends"]) + fn
	st["missions"] = int(st["missions"]) + cleared.size()
	st["best_mission"] = maxi(int(st["best_mission"]), SAVE.pos_of(reached))   # a chapter POSITION
	if cleared.has(1):
		st["m1_clears"] = int(st["m1_clears"]) + 1
	var clears_before := int(st["clears"])
	if bool(s.get("cleared_game", false)):
		st["clears"] = int(st["clears"]) + 1
		if bool(s.get("slop_plus", false)):
			st["clears_plus"] = int(st["clears_plus"]) + 1
	if bool(s.get("true_clear", false)):
		st["true_clears"] = int(st["true_clears"]) + 1
	# milestones
	var miles: Array = []
	if clears_before < MILESTONE_SLOP_PLUS and int(st["clears"]) >= MILESTONE_SLOP_PLUS:
		miles.append("slop_plus")
		lines.append(["FIRST CLEAR!", 100])
		total += 100
	if clears_before < MILESTONE_TRUE and int(st["clears"]) >= MILESTONE_TRUE:
		miles.append("true_finale")
		lines.append(["THIRD CLEAR!", 150])
		total += 150
	if bool(s.get("true_clear", false)) and not (d["milestones"] as Dictionary).has("true_clear"):
		miles.append("true_clear")
	for m in miles:
		d["milestones"][m] = true
	# feats
	var new_feats: Array = []
	for fid in F.evaluate(s, d):
		if not is_feat_done(str(fid)) and not F.get_feat(str(fid)).is_empty():
			new_feats.append(str(fid))
			d["feats"][str(fid)] = true
			var fj := int(F.get_feat(str(fid)).get("jars", 0))
			lines.append(["FEAT: %s" % str(F.get_feat(str(fid))["name"]), fj])
			total += fj
	d["jars"] = int(d["jars"]) + total
	st["jars_earned"] = int(st["jars_earned"]) + total
	for fid in _lab_feats():
		new_feats.append(fid)
		lines.append(["FEAT: %s" % str(F.get_feat(fid)["name"]), int(F.get_feat(fid).get("jars", 0))])
		total += int(F.get_feat(fid).get("jars", 0))
	var gifts := _grant_gifts()
	var affordable: Array = []
	for it in Unlocks.ITEMS:
		var id := str(it["id"])
		if state(id) == "buyable" and not affordable_before.has(id):
			affordable.append(id)
	save_profile()
	return {"lines": lines, "total": total, "jars_before": before, "jars_after": int(d["jars"]), "new_feats": new_feats,
		"gifts": gifts, "milestones": miles, "affordable": affordable, "summary": s.duplicate(true),
		"clears": int(st["clears"])}


## True when the Lab has something buyable the squad hasn't looked at yet (title "NEW!" badge).
static func has_new() -> bool:
	for it in Unlocks.ITEMS:
		var id := str(it["id"])
		if state(id) == "buyable" and not is_seen(id):
			return true
	return false


## "New!" badges in the Lab: unlocks that became buyable/owned and haven't been looked at.
static func is_seen(id: String) -> bool:
	return (load_profile()["seen"] as Dictionary).has(id)


static func mark_seen(id: String) -> void:
	load_profile()["seen"][id] = true
