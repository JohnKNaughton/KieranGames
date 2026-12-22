extends RefCounted
## Trivia Survival Island — Category-Agnostic Question Bank Engine!
## Loads all flat JSON packs listed in res://assets/trivia/manifest.json,
## preserves full source provenance (open_trivia_db, the_trivia_api, ai_authored,
## jeopardy_clone, other_database), supports optional unsupervised cluster_id filtering,
## shuffles 4-choice options cleanly, and persists seen IDs so game nights stay fresh.

const MANIFEST_PATH := "res://assets/trivia/manifest.json"
const TRIVIA_DIR := "res://assets/trivia/"
const DEFAULT_SEEN_PATH := "user://tsi_seen_questions.json"

static var _cached_manifest: Dictionary = {}
static var _cached_questions: Array = []
static var _loaded: bool = false

var _seen_ids: Dictionary = {}
var _seen_path: String = DEFAULT_SEEN_PATH
var _rng := RandomNumberGenerator.new()


func _init(seen_path: String = DEFAULT_SEEN_PATH) -> void:
	_seen_path = seen_path
	_rng.randomize()
	ensure_loaded()
	load_seen()


static func ensure_loaded(force_reload: bool = false) -> void:
	if _loaded and not force_reload:
		return
	_cached_manifest = {}
	_cached_questions = []
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_warning("TsiQuestionBank: missing manifest at " + MANIFEST_PATH)
		_loaded = true
		return
	var raw_m := FileAccess.get_file_as_string(MANIFEST_PATH)
	var parsed_m = JSON.parse_string(raw_m)
	if not (parsed_m is Dictionary):
		push_warning("TsiQuestionBank: invalid manifest JSON")
		_loaded = true
		return
	_cached_manifest = parsed_m as Dictionary
	var packs: Array = _cached_manifest.get("packs", [])
	for pinfo in packs:
		var fname: String = str((pinfo as Dictionary).get("file", ""))
		if fname == "":
			continue
		var full := TRIVIA_DIR + fname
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
				_cached_questions.append(qd)
	_loaded = true


static func total_count() -> int:
	ensure_loaded()
	return _cached_questions.size()


static func manifest() -> Dictionary:
	ensure_loaded()
	return _cached_manifest


static func all_questions() -> Array:
	ensure_loaded()
	return _cached_questions


static func counts_by_source_type() -> Dictionary:
	ensure_loaded()
	var out: Dictionary = {}
	for q in _cached_questions:
		var st: String = str((q as Dictionary).get("source_type", "unknown"))
		out[st] = int(out.get(st, 0)) + 1
	return out


func load_seen() -> void:
	_seen_ids.clear()
	if _seen_path == "" or not FileAccess.file_exists(_seen_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(_seen_path))
	if parsed is Array:
		for id_v in (parsed as Array):
			_seen_ids[str(id_v)] = true


func save_seen() -> void:
	if _seen_path == "":
		return
	var f := FileAccess.open(_seen_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(_seen_ids.keys()))
	f.close()


func reset_seen() -> void:
	_seen_ids.clear()
	save_seen()


func seen_count() -> int:
	return _seen_ids.size()


func mark_seen(qid: String, persist: bool = true) -> void:
	if qid != "":
		_seen_ids[qid] = true
		if persist:
			save_seen()


## Draw `count` multiple-choice questions, avoiding seen IDs until the matching pool is exhausted.
## Optional `filters` keys:
##   - "source_types": Array[String] (e.g. ["open_trivia_db", "ai_authored"])
##   - "min_difficulty": int (1..5)
##   - "max_difficulty": int (1..5)
##   - "cluster_id": String/int (once unsupervised clusters are imported)
##   - "show_type": String (e.g. "Syndicated", "Masters", "Pop Culture")
##   - "mark_as_seen": bool (default true)
##   - "persist_seen": bool (default false; caller can call save_seen() at round end)
func draw(count: int, filters: Dictionary = {}) -> Array:
	ensure_loaded()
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
			_seen_ids[str(raw.get("id", ""))] = true

	if do_mark and do_persist:
		save_seen()
	return out


## Build a gameplay-ready question dictionary with shuffled `choices` and `correct_index`.
func prepare_question(raw: Dictionary) -> Dictionary:
	var ans: String = str(raw.get("answer", ""))
	var dists: Array = raw.get("distractors", [])
	var choices: Array = [ans]
	for d in dists:
		choices.append(str(d))
	_shuffle_array(choices)
	var correct_idx: int = choices.find(ans)
	return {
		"id": str(raw.get("id", "")),
		"question": str(raw.get("question", "")),
		"answer": ans,
		"choices": choices,
		"correct_index": correct_idx,
		"difficulty": int(raw.get("difficulty", 3)),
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

	var out: Array = []
	for q in _cached_questions:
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
		out.append(qd)
	return out


func _shuffle_array(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
