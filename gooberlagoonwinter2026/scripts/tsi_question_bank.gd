extends RefCounted
## Trivia Survival Island — Category-Agnostic Question Bank & Local History Engine!
## Loads all flat JSON packs listed in res://assets/trivia/manifest.json,
## preserves full source provenance (open_trivia_db, the_trivia_api, ai_authored,
## jeopardy_clone, other_database), supports optional unsupervised cluster_id filtering,
## shuffles 4-choice options cleanly, and persists local per-question history
## (day seen, times seen, recorded answer, correctness, answered date) in user://.

const MANIFEST_PATH := "res://assets/trivia/manifest.json"
const UL_ATLAS_PATH := "res://assets/trivia/ul_atlas.json"
const TRIVIA_DIR := "res://assets/trivia/"
const DEFAULT_HISTORY_PATH := "user://tsi_question_history.json"
const LEGACY_SEEN_PATH := "user://tsi_seen_questions.json"

const MCAT_MANIFEST_PATH := "res://assets/trivia_mcat/manifest.json"
const MCAT_UL_ATLAS_PATH := "res://assets/trivia_mcat/ul_atlas.json"
const MCAT_DIR := "res://assets/trivia_mcat/"
const MCAT_HISTORY_PATH := "user://tsi_mcat_history.json"
const MCAT_SNAPSHOT_PATH := "user://tsi_mcat_ul_snapshot.json"
const CLASSIC_SNAPSHOT_PATH := "user://tsi_ul_snapshot.json"

const MODES := {
	"classic": {
		"dir": TRIVIA_DIR,
		"manifest": MANIFEST_PATH,
		"atlas": UL_ATLAS_PATH,
		"history": DEFAULT_HISTORY_PATH,
		"snapshot": CLASSIC_SNAPSHOT_PATH,
		"title": "Trivia Survival Island",
		"short": "Classic Trivia",
	},
	"mcat": {
		"dir": MCAT_DIR,
		"manifest": MCAT_MANIFEST_PATH,
		"atlas": MCAT_UL_ATLAS_PATH,
		"history": MCAT_HISTORY_PATH,
		"snapshot": MCAT_SNAPSHOT_PATH,
		"title": "MCAT Mode (California Pre-Med)",
		"short": "MCAT Mode (CA)",
	},
}

static var _cache_by_mode: Dictionary = {}

var mode: String = "classic"
var _history: Dictionary = {} # qid -> {first_seen, last_seen, times_seen, answered, last_answer, was_correct, answered_date, attempts}
var _seen_ids: Dictionary = {}
var _history_path: String = DEFAULT_HISTORY_PATH
var _rng := RandomNumberGenerator.new()


static func norm_mode(p_mode: String) -> String:
	return "mcat" if p_mode.strip_edges().to_lower() == "mcat" else "classic"


static func mode_cfg(p_mode: String) -> Dictionary:
	return MODES[norm_mode(p_mode)]


func _init(history_path: String = "", p_mode: String = "classic") -> void:
	mode = norm_mode(p_mode)
	var cfg := mode_cfg(mode)
	_history_path = history_path if history_path != "" else str(cfg["history"])
	_rng.randomize()
	ensure_loaded(false, mode)
	load_seen()


static func _mode_cache(p_mode: String) -> Dictionary:
	var m := norm_mode(p_mode)
	if not _cache_by_mode.has(m):
		_cache_by_mode[m] = {"loaded": false, "manifest": {}, "atlas": {}, "questions": []}
	return _cache_by_mode[m] as Dictionary


static func ensure_loaded(force_reload: bool = false, p_mode: String = "classic") -> void:
	var m := norm_mode(p_mode)
	var entry := _mode_cache(m)
	if bool(entry["loaded"]) and not force_reload:
		return
	var cfg := mode_cfg(m)
	var dir_path: String = str(cfg["dir"])
	var man_path: String = str(cfg["manifest"])
	var atl_path: String = str(cfg["atlas"])
	var c_manifest: Dictionary = {}
	var c_atlas: Dictionary = {}
	var c_questions: Array = []

	var atlas_nodes_by_id: Dictionary = {}
	var atlas_cluster_labels: Dictionary = {}
	if FileAccess.file_exists(atl_path):
		var parsed_a = JSON.parse_string(FileAccess.get_file_as_string(atl_path))
		if parsed_a is Dictionary:
			c_atlas = parsed_a as Dictionary
			for cl_v in (c_atlas.get("clusters", []) as Array):
				var cl: Dictionary = cl_v
				atlas_cluster_labels[int(cl.get("id", 0))] = str(cl.get("label", ""))
			for nd_v in (c_atlas.get("nodes", []) as Array):
				var nd: Dictionary = nd_v
				atlas_nodes_by_id[str(nd.get("id", ""))] = nd

	if not FileAccess.file_exists(man_path):
		push_warning("TsiQuestionBank: missing manifest at " + man_path)
		entry["manifest"] = c_manifest
		entry["atlas"] = c_atlas
		entry["questions"] = c_questions
		entry["loaded"] = true
		return
	var raw_m := FileAccess.get_file_as_string(man_path)
	var parsed_m = JSON.parse_string(raw_m)
	if not (parsed_m is Dictionary):
		push_warning("TsiQuestionBank: invalid manifest JSON at " + man_path)
		entry["manifest"] = c_manifest
		entry["atlas"] = c_atlas
		entry["questions"] = c_questions
		entry["loaded"] = true
		return
	c_manifest = parsed_m as Dictionary
	var packs: Array = c_manifest.get("packs", [])
	for pinfo in packs:
		var fname: String = str((pinfo as Dictionary).get("file", ""))
		if fname == "":
			continue
		var full := dir_path + fname
		if not FileAccess.file_exists(full):
			continue
		var raw_p := FileAccess.get_file_as_string(full)
		var parsed_p = JSON.parse_string(raw_p)
		if not (parsed_p is Dictionary):
			continue
		var pack_id: String = str((parsed_p as Dictionary).get("pack_id", fname))
		var qs: Array = (parsed_p as Dictionary).get("questions", [])
		for q in qs:
			if q is Dictionary:
				var qd: Dictionary = (q as Dictionary).duplicate(true)
				qd["pack_id"] = pack_id
				var qid: String = str(qd.get("id", ""))
				if atlas_nodes_by_id.has(qid):
					var nd: Dictionary = atlas_nodes_by_id[qid]
					var cid: int = int(nd.get("c", 0))
					qd["cluster_id"] = "ul_%02d" % cid
					qd["cluster_label"] = str(atlas_cluster_labels.get(cid, ""))
					qd["atlas_x"] = float(nd.get("x", 0.5))
					qd["atlas_y"] = float(nd.get("y", 0.5))
					qd["atlas_x3"] = float(nd.get("x3", float(nd.get("x", 0.5))))
					qd["atlas_y3"] = float(nd.get("y3", float(nd.get("y", 0.5))))
					qd["atlas_z3"] = float(nd.get("z3", 0.5))
					qd["atlas_c32"] = int(nd.get("c32", cid))
				c_questions.append(qd)
	entry["manifest"] = c_manifest
	entry["atlas"] = c_atlas
	entry["questions"] = c_questions
	entry["loaded"] = true


static func today_str() -> String:
	return Time.get_date_string_from_system()


static func total_count(p_mode: String = "classic") -> int:
	ensure_loaded(false, p_mode)
	return (_mode_cache(p_mode)["questions"] as Array).size()


static func manifest(p_mode: String = "classic") -> Dictionary:
	ensure_loaded(false, p_mode)
	return _mode_cache(p_mode)["manifest"] as Dictionary


static func ul_atlas(p_mode: String = "classic") -> Dictionary:
	ensure_loaded(false, p_mode)
	return _mode_cache(p_mode)["atlas"] as Dictionary


static func ul_atlas_cut(k: int, p_mode: String = "classic") -> Dictionary:
	ensure_loaded(false, p_mode)
	var atlas := ul_atlas(p_mode)
	var cuts: Dictionary = atlas.get("cuts", {})
	var min_k: int = int(atlas.get("min_k", 3))
	var max_k: int = int(atlas.get("max_k", 32))
	var ck: int = clampi(k, min_k, max_k)
	var key := str(ck)
	if cuts.has(key):
		return cuts[key] as Dictionary
	var cls: Array = atlas.get("clusters", [])
	var fmap: Array = []
	for i in maxi(32, cls.size()):
		fmap.append(i % maxi(1, cls.size()))
	return {"map": fmap, "clusters": cls}


static func all_questions(p_mode: String = "classic") -> Array:
	ensure_loaded(false, p_mode)
	return _mode_cache(p_mode)["questions"] as Array


static func counts_by_source_type(p_mode: String = "classic") -> Dictionary:
	ensure_loaded(false, p_mode)
	var out: Dictionary = {}
	for q in all_questions(p_mode):
		var st: String = str((q as Dictionary).get("source_type", "unknown"))
		out[st] = int(out.get(st, 0)) + 1
	return out


func is_mcat() -> bool:
	return mode == "mcat"


func mode_title() -> String:
	return str(mode_cfg(mode)["title"])


func mode_short() -> String:
	return str(mode_cfg(mode)["short"])


func snapshot_path() -> String:
	return str(mode_cfg(mode)["snapshot"])


func bank_total_count() -> int:
	return total_count(mode)


func bank_manifest() -> Dictionary:
	return manifest(mode)


func bank_ul_atlas() -> Dictionary:
	return ul_atlas(mode)


func bank_ul_atlas_cut(k: int) -> Dictionary:
	return ul_atlas_cut(k, mode)


func bank_all_questions() -> Array:
	return all_questions(mode)


func load_seen() -> void:
	_history.clear()
	_seen_ids.clear()
	if _history_path == "":
		return
	if FileAccess.file_exists(_history_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(_history_path))
		if parsed is Dictionary:
			var d: Dictionary = parsed as Dictionary
			for k in d.keys():
				var qid := str(k)
				var rec = d[k]
				if rec is Dictionary:
					_history[qid] = (rec as Dictionary).duplicate(true)
					_seen_ids[qid] = true
		elif parsed is Array:
			# Legacy array of seen IDs
			var today := today_str()
			for id_v in (parsed as Array):
				var qid := str(id_v)
				_seen_ids[qid] = true
				_history[qid] = {
					"first_seen": today,
					"last_seen": today,
					"times_seen": 1,
					"answered": false,
					"last_answer": "",
					"was_correct": false,
					"answered_date": "",
					"attempts": [],
				}
	elif _history_path == DEFAULT_HISTORY_PATH and FileAccess.file_exists(LEGACY_SEEN_PATH):
		var parsed_l = JSON.parse_string(FileAccess.get_file_as_string(LEGACY_SEEN_PATH))
		if parsed_l is Array:
			var today := today_str()
			for id_v in (parsed_l as Array):
				var qid := str(id_v)
				_seen_ids[qid] = true
				_history[qid] = {
					"first_seen": today,
					"last_seen": today,
					"times_seen": 1,
					"answered": false,
					"last_answer": "",
					"was_correct": false,
					"answered_date": "",
					"attempts": [],
				}


func save_seen() -> void:
	if _history_path == "":
		return
	var f := FileAccess.open(_history_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_history, "\t"))
	f.close()


func reset_seen() -> void:
	_history.clear()
	_seen_ids.clear()
	save_seen()


func seen_count() -> int:
	return _seen_ids.size()


func is_seen(qid: String) -> bool:
	return _seen_ids.has(qid)


func is_answered(qid: String) -> bool:
	if not _history.has(qid):
		return false
	return bool((_history[qid] as Dictionary).get("answered", false))


func get_history(qid: String) -> Dictionary:
	if not _history.has(qid):
		return {}
	return _history[qid] as Dictionary


func stats() -> Dictionary:
	ensure_loaded(false, mode)
	var qs := all_questions(mode)
	var tot: int = qs.size()
	var seen_n: int = 0
	var ans_n: int = 0
	var corr_n: int = 0
	for q in qs:
		var qid: String = str((q as Dictionary).get("id", ""))
		if _history.has(qid):
			seen_n += 1
			var rec: Dictionary = _history[qid]
			if bool(rec.get("answered", false)):
				ans_n += 1
				if bool(rec.get("was_correct", false)):
					corr_n += 1
	return {
		"total": tot,
		"seen": seen_n,
		"answered": ans_n,
		"unanswered": maxi(0, tot - ans_n),
		"correct": corr_n,
		"accuracy": (float(corr_n) / float(ans_n)) if ans_n > 0 else 0.0,
	}


## Record that a question was seen today (YYYY-MM-DD), preserving any existing answer record.
func record_seen(qid: String, persist: bool = true) -> Dictionary:
	if qid == "":
		return {}
	var today := today_str()
	var rec: Dictionary
	if _history.has(qid):
		rec = _history[qid] as Dictionary
		rec["last_seen"] = today
		rec["times_seen"] = int(rec.get("times_seen", 0)) + 1
		if str(rec.get("first_seen", "")) == "":
			rec["first_seen"] = today
	else:
		rec = {
			"first_seen": today,
			"last_seen": today,
			"times_seen": 1,
			"answered": false,
			"last_answer": "",
			"was_correct": false,
			"answered_date": "",
			"attempts": [],
		}
	_history[qid] = rec
	_seen_ids[qid] = true
	if persist:
		save_seen()
	return rec


## Record the player's answer locally along with today's date and correctness!
func record_answer(qid: String, chosen_answer: String, correct_answer: String, persist: bool = true) -> Dictionary:
	if qid == "":
		return {}
	var today := today_str()
	var rec: Dictionary
	if _history.has(qid):
		rec = _history[qid] as Dictionary
		rec["last_seen"] = today
		if str(rec.get("first_seen", "")) == "":
			rec["first_seen"] = today
		if int(rec.get("times_seen", 0)) <= 0:
			rec["times_seen"] = 1
	else:
		rec = {
			"first_seen": today,
			"last_seen": today,
			"times_seen": 1,
			"answered": false,
			"last_answer": "",
			"was_correct": false,
			"answered_date": "",
			"attempts": [],
		}
	var is_ok: bool = chosen_answer.strip_edges().to_lower() == correct_answer.strip_edges().to_lower()
	rec["answered"] = true
	rec["last_answer"] = chosen_answer
	rec["was_correct"] = is_ok
	rec["answered_date"] = today
	var atts: Array = rec.get("attempts", [])
	atts.append({"date": today, "answer": chosen_answer, "correct": is_ok})
	if atts.size() > 12:
		atts = atts.slice(atts.size() - 12, atts.size())
	rec["attempts"] = atts
	_history[qid] = rec
	_seen_ids[qid] = true
	if persist:
		save_seen()
	return rec


func mark_seen(qid: String, persist: bool = true) -> void:
	record_seen(qid, persist)


## Draw `count` multiple-choice questions, avoiding seen IDs until the matching pool is exhausted.
func draw(count: int, filters: Dictionary = {}) -> Array:
	ensure_loaded(false, mode)
	var matching: Array = _filter_pool(filters)
	if matching.is_empty():
		return []

	var unseen: Array = []
	var seen_fallback: Array = []
	for q in matching:
		var qid: String = str((q as Dictionary).get("id", ""))
		if _seen_ids.has(qid):
			seen_fallback.append(q)
		else:
			unseen.append(q)

	_shuffle_array(unseen)
	_shuffle_array(seen_fallback)

	var combined: Array = []
	for u in unseen:
		combined.append(u)
	for s in seen_fallback:
		combined.append(s)

	var do_mark: bool = bool(filters.get("mark_as_seen", true))
	var do_persist: bool = bool(filters.get("persist_seen", false))
	var out: Array = []
	var take_n: int = mini(count, combined.size())
	for i in take_n:
		var raw: Dictionary = combined[i]
		var prepared: Dictionary = prepare_question(raw)
		out.append(prepared)
		if do_mark:
			record_seen(str(raw.get("id", "")), false)

	if do_mark and do_persist:
		save_seen()
	return out


## Build a gameplay-ready question dictionary with shuffled `choices` and `correct_index`.
## If `stable_seed != 0`, produces a deterministic choice order for that question (great for browser inspection).
func prepare_question(raw: Dictionary, stable_seed: int = 0) -> Dictionary:
	var ans: String = str(raw.get("answer", ""))
	var dists: Array = raw.get("distractors", [])
	var choices: Array = [ans]
	for d in dists:
		choices.append(str(d))
	if stable_seed != 0:
		var srng := RandomNumberGenerator.new()
		srng.seed = stable_seed
		for i in range(choices.size() - 1, 0, -1):
			var j: int = srng.randi_range(0, i)
			var tmp = choices[i]
			choices[i] = choices[j]
			choices[j] = tmp
	else:
		_shuffle_array(choices)
	var correct_idx: int = choices.find(ans)
	return {
		"id": str(raw.get("id", "")),
		"question": str(raw.get("question", "")),
		"answer": ans,
		"choices": choices,
		"correct_index": correct_idx,
		"difficulty": int(raw.get("difficulty", 3)),
		"explanation": str(raw.get("explanation", "")),
		"source_type": str(raw.get("source_type", "")),
		"source_detail": str(raw.get("source_detail", "")),
		"source_date": str(raw.get("source_date", "")),
		"show_type": str(raw.get("show_type", "")),
		"source_category": str(raw.get("source_category", "")),
		"cluster_id": str(raw.get("cluster_id", "")),
		"cluster_label": str(raw.get("cluster_label", "")),
		"pack_id": str(raw.get("pack_id", "")),
	}


func _filter_pool(filters: Dictionary) -> Array:
	var src_types: Array = filters.get("source_types", [])
	var min_d: int = int(filters.get("min_difficulty", 1))
	var max_d: int = int(filters.get("max_difficulty", 5))
	var want_cluster: String = str(filters.get("cluster_id", ""))
	var want_show: String = str(filters.get("show_type", ""))
	var ans_filter: String = str(filters.get("answered_filter", "all")) # "all" | "answered" | "unanswered"

	var out: Array = []
	for q in all_questions(mode):
		var qd: Dictionary = q
		var d: int = int(qd.get("difficulty", 3))
		if d < min_d or d > max_d:
			continue
		if not src_types.is_empty() and not src_types.has(str(qd.get("source_type", ""))):
			continue
		if want_cluster != "" and str(qd.get("cluster_id", "")) != want_cluster:
			continue
		if want_show != "" and str(qd.get("show_type", "")) != want_show:
			continue
		var qid: String = str(qd.get("id", ""))
		if ans_filter == "answered" and not is_answered(qid):
			continue
		if ans_filter == "unanswered" and is_answered(qid):
			continue
		out.append(qd)
	return out


func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
