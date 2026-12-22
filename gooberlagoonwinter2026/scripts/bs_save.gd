extends RefCounted
## BIOSLOP save file (SHELL): user://bioslop.json. Everything is static; the file is
## read on demand and written atomically (temp file, then rename).
##   {"version": 3, "unlocked": 1..8 (chapter POSITIONS; v1/v2 counted ids 1..6 and migrate), "scores": [{name, score, mission, diff}],
##    "runs": [{names: ["JKN", ...], heroes: [...], slots: [...], deaths, score, time, diff, date}],
##    "party": [{slot, hero}], "diff": "easy"}
## "runs" = BEST RUNS OF ALL TIME: finished runs (all 6 missions from Mission 1), fewest total
## deaths first, ties by higher score, then faster time. Top 20. (v1 files simply gain [].)
## Tests point `path` at a scratch file first.

## CORE (Dune chapters): the CAMPAIGN ORDER of mission ids. Ids never change (saves, dares,
## grotto, bots and tests key on them); the cards / HUD / select screen show the POSITION.
## 8 = D1 "THE DUNE SEA", 9 = D2 "SPICE CITADEL". 7 = the TRUE FINALE, after the last one.
const ORDER := [1, 8, 2, 9, 3, 4, 5, 6]
const FINALE := 7
const MAX_ID := 9
const MISSIONS := 8   # = ORDER.size(), built or not (the saved "unlocked" counts these); count() = the built ones
const SLOT_COLORS := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), Color("ffd23f")]
## Fallback mission names (the live mission's own title/subtitle win when it exists).
const MISSION_NAMES := [["Slop Beach", "Sogsworth"], ["The Abyss Trench", "Down, down, down"], ["Launchpad Panic", "Up, up, up"],
	["Orbital Slop Station", "Mind the airlocks"], ["Moon Colony", "Bouncy bouncy"], ["The Slop Core", "The big one"],
	["The Cosmic Cafeteria", "The true finale"], ["The Dune Sea", "Walk without rhythm"], ["Spice Citadel", "The slow shot gets through"]]   # by ID - 1
const TOP := 10
const TOP_RUNS := 20

static var path := "user://bioslop.json"


static func defaults() -> Dictionary:
	return {"version": 3, "unlocked": 1, "scores": [], "runs": [], "party": [], "diff": "easy"}


## A JSON number (or numeric string) as an int; anything else (null, {}, [], "abc") is `def`.
static func _int(v, def: int) -> int:
	if v is int or v is float:
		return int(v)
	if v is String and (v as String).is_valid_float():
		return int(float(v))
	return def


static func _float(v, def: float) -> float:
	if v is int or v is float:
		return float(v)
	if v is String and (v as String).is_valid_float():
		return float(v)
	return def


## A display string; null / objects / arrays become `def` (no "<null>" or "{...}" on the boards).
static func _str(v, def: String) -> String:
	if v is String or v is StringName or v is int or v is float or v is bool:
		return str(v)
	return def


## Initials: blank ("   ") or junk becomes "???".
static func clean_name(v) -> String:
	var nm := _str(v, "").strip_edges().substr(0, 3)
	return "???" if nm == "" else nm


## The first readable save: the file, then a finished temp (a kill between the two renames),
## then the backup.
static func _read_raw():
	for p in [path, path + ".tmp", path + ".bak"]:
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var raw = JSON.parse_string(f.get_as_text())
		f.close()
		if raw is Dictionary:
			return raw
	return null


static func load_data() -> Dictionary:
	var d := defaults()
	var raw = _read_raw()
	if not (raw is Dictionary):
		return d
	var src: Dictionary = raw
	if _int(src.get("version", 1), 1) >= 3:
		d["unlocked"] = clampi(_int(src.get("unlocked", 1), 1), 1, MISSIONS)
	else:   # v1/v2 counted ids 1..6 in the old order: open up to that mission's new position
		d["unlocked"] = clampi(_full_pos(clampi(_int(src.get("unlocked", 1), 1), 1, 6)), 1, MISSIONS)
	var sc: Array = []
	if src.get("scores", []) is Array:
		for e in src.get("scores", []):
			if e is Dictionary:
				sc.append({"name": clean_name(e.get("name", "???")), "score": _int(e.get("score", 0), 0),
					"mission": clampi(_int(e.get("mission", 1), 1), 1, MAX_ID),
					"diff": "arcade" if _str(e.get("diff", "easy"), "easy") == "arcade" else "easy"})
	sc.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["score"]) > int(b["score"]))
	d["scores"] = sc.slice(0, TOP)
	var runs: Array = []
	if src.get("runs", []) is Array:   # v1 files have none: migrate to []
		for e in src.get("runs", []):
			if e is Dictionary:
				runs.append(_clean_run(e))
	runs.sort_custom(_run_better)
	d["runs"] = runs.slice(0, TOP_RUNS)
	if src.get("party", []) is Array:
		var keep: Array = []
		for e in src.get("party", []):
			if e is Dictionary:
				keep.append({"slot": _int(e.get("slot", 0), 0), "hero": _str(e.get("hero", ""), "")})
		d["party"] = keep
	d["diff"] = "arcade" if _str(src.get("diff", "easy"), "easy") == "arcade" else "easy"
	return d


## Write the temp, move the old file to .bak, move the temp in. A hard kill at any point leaves
## a readable file, temp or backup (load_data tries them in that order). If the swap fails
## (Windows: a file held open), write in place like bs_grotto._save.
static func save_data(d: Dictionary) -> bool:
	var txt := JSON.stringify(d, "\t")
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()
		var dir := DirAccess.open(path.get_base_dir())
		if dir != null:
			var moved := true
			if FileAccess.file_exists(path):
				if FileAccess.file_exists(bak):
					dir.remove(bak.get_file())
				moved = dir.rename(path.get_file(), bak.get_file()) == OK
			if moved and dir.rename(tmp.get_file(), path.get_file()) == OK:
				return true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w == null:
		return false
	w.store_string(txt)
	w.close()
	return true


## Deletes the file, its temp and its backup (tests and resets: removing only `path` would let
## load_data fall back to the .bak).
static func erase_files() -> void:
	for p in [path, path + ".tmp", path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Chapters BUILT in this copy of the game: ORDER minus any id whose bs_m<id>.gd is missing
## (so D1 can ship before D2). Tests simulate a missing id with `missing` (then refresh()).
static var missing: Array = []
static var _built: Array = []


static func order() -> Array:
	if _built.is_empty():
		for id in ORDER:
			if not missing.has(int(id)) and ResourceLoader.exists("res://scripts/bs_m%d.gd" % int(id)):
				_built.append(int(id))
		if _built.is_empty():
			_built = [1]
	return _built


static func refresh() -> void:
	_built = []


## How many chapters Mission Select can list (the built ones).
static func count() -> int:
	return order().size()


## The last built chapter's id (6).
static func last_id() -> int:
	return int(order().back())


## The chapter POSITION (1-based) of mission id `id` among the BUILT chapters: 1 -> 1, 8 -> 2,
## 2 -> 3 ... The true finale (7) comes after the last one. 0 / sandbox -> 0; an id not built /
## unknown -> itself.
static func pos_of(id: int) -> int:
	var o := order()
	if id == FINALE:
		return o.size() + 1
	var i := o.find(id)
	return i + 1 if i >= 0 else maxi(id, 0)


## The mission id at chapter position `pos` (1-based; count()+1 = the finale); 0 if none.
static func id_at(pos: int) -> int:
	var o := order()
	if pos >= 1 and pos <= o.size():
		return int(o[pos - 1])
	return FINALE if pos == o.size() + 1 else 0


## The next built chapter's id after id `id`; 0 after the last one (the finale is META's call:
## Meta.next_mission_after / main.last_mission) or for an id not built.
static func next_after(id: int) -> int:
	var o := order()
	var i := o.find(id)
	return int(o[i + 1]) if i >= 0 and i + 1 < o.size() else 0


## The SAVED count is a position in the FULL ORDER (so a chapter that lands later slots in
## without hiding anything already open).
static func _full_pos(id: int) -> int:
	return ORDER.find(id) + 1


## The fallback [title, subtitle] for mission id `id` (["", ""] if none).
static func name_of(id: int) -> Array:
	return MISSION_NAMES[id - 1] if id >= 1 and id <= MISSION_NAMES.size() else ["", ""]


## Chapters open in Mission Select: a count of BUILT chapters (1 = M1, 2 = + D1, ...). The file
## stores a FULL-ORDER position; this counts the built ids inside it.
static func unlocked() -> int:
	var full := int(load_data()["unlocked"])
	var n := 0
	for i in mini(full, ORDER.size()):
		if order().has(int(ORDER[i])):
			n += 1
	return maxi(n, 1)


## Reaching mission id n (CORE's mission_idx) unlocks it, and every chapter before it in the
## campaign ORDER, in Mission Select. (The true finale / unknown ids open nothing new.)
static func unlock(n_mission: int) -> void:
	var d := load_data()
	if not ORDER.has(n_mission):
		return
	var n := clampi(_full_pos(n_mission), 1, MISSIONS)
	if n > int(d["unlocked"]):
		d["unlocked"] = n
		save_data(d)


static func _clean_run(e: Dictionary) -> Dictionary:
	var names: Array = []
	for n in (e.get("names", []) if e.get("names", []) is Array else []):
		names.append(clean_name(n))
	var heroes: Array = []
	for h in (e.get("heroes", []) if e.get("heroes", []) is Array else []):
		heroes.append(_str(h, ""))
	var slots: Array = []
	for sl in (e.get("slots", []) if e.get("slots", []) is Array else []):
		slots.append(_int(sl, 0))
	return {"names": names, "heroes": heroes, "slots": slots, "deaths": _int(e.get("deaths", 0), 0),
		"score": _int(e.get("score", 0), 0), "time": _float(e.get("time", 0.0), 0.0),
		"diff": "arcade" if _str(e.get("diff", "easy"), "easy") == "arcade" else "easy", "date": _int(e.get("date", 0), 0)}


## Sort order for best runs: fewest deaths, then higher score, then faster.
static func _run_better(a: Dictionary, b: Dictionary) -> bool:
	if int(a["deaths"]) != int(b["deaths"]):
		return int(a["deaths"]) < int(b["deaths"])
	if int(a["score"]) != int(b["score"]):
		return int(a["score"]) > int(b["score"])
	return float(a["time"]) < float(b["time"])


static func runs() -> Array:
	return load_data()["runs"]


## Where a finished run would land (0-based), or -1 if it misses the top 20.
static func run_rank(deaths: int, score: int, time: float) -> int:
	var probe := {"deaths": deaths, "score": score, "time": time}
	var rs: Array = runs()
	for i in rs.size():
		if _run_better(probe, rs[i]):
			return i if i < TOP_RUNS else -1
	return rs.size() if rs.size() < TOP_RUNS else -1


## Adds a finished run; returns its rank (0-based) or -1.
static func add_run(e: Dictionary) -> int:
	var d := load_data()
	var rs: Array = d["runs"]
	var run := _clean_run(e)
	if run["date"] == 0:
		run["date"] = int(Time.get_unix_time_from_system())
	var at := rs.size()
	for i in rs.size():
		if _run_better(run, rs[i]):
			at = i
			break
	if at >= TOP_RUNS:
		return -1
	rs.insert(at, run)
	d["runs"] = rs.slice(0, TOP_RUNS)
	save_data(d)
	return at


static func scores() -> Array:
	return load_data()["scores"]


## True if `score` would make the top 10.
static func is_high(score: int) -> bool:
	if score <= 0:
		return false
	var sc: Array = scores()
	return sc.size() < TOP or score > int(sc[sc.size() - 1]["score"])


## Adds an entry; returns its rank (0-based) or -1 if it didn't make the table.
static func add_score(nm: String, score: int, mission: int, diff: String) -> int:
	var d := load_data()
	var sc: Array = d["scores"]
	var e := {"name": clean_name(nm), "score": score, "mission": mission, "diff": diff}
	var at := sc.size()
	for i in sc.size():
		if score > int(sc[i]["score"]):
			at = i
			break
	if at >= TOP:
		return -1
	sc.insert(at, e)
	d["scores"] = sc.slice(0, TOP)
	save_data(d)
	return at


static func last_party() -> Array:
	return load_data()["party"]


static func last_diff() -> String:
	return str(load_data()["diff"])


## party: the lobby's entries ({slot, hero, ...}); only slot + hero are kept.
static func remember_party(party: Array, diff: String) -> void:
	var d := load_data()
	var keep: Array = []
	for e in party:
		keep.append({"slot": int(e.get("slot", 0)), "hero": str(e.get("hero", ""))})
	d["party"] = keep
	d["diff"] = diff
	save_data(d)


## The hero slot N picked last time ("" if none).
static func last_hero(slot: int) -> String:
	for e in last_party():
		if e is Dictionary and int(e.get("slot", -1)) == slot:
			return str(e.get("hero", ""))
	return ""
