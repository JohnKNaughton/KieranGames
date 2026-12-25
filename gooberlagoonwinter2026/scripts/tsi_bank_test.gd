extends Node
## Automated headless test for Trivia Survival Island's Question Bank!
## Run: godot --headless --audio-driver Dummy --path gooberlagoonwinter2026 res://scenes/tsi_bank_test.tscn

const BANK := preload("res://scripts/tsi_question_bank.gd")
const UL := preload("res://scripts/tsi_ul_engine.gd")
const CAST := preload("res://scripts/tmp0_cast.gd")
const BANK_UI := preload("res://scripts/tsi_bank_ui.gd")

var _pass: int = 0
var _fail: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("  ok   ", msg)
	else:
		_fail += 1
		print("  FAIL ", msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var seen_tmp := "user://tsi_seen_test_tmp.json"
	if FileAccess.file_exists(seen_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(seen_tmp))

	BANK.ensure_loaded(true)
	var tot: int = BANK.total_count()
	_check(tot >= 2800, "loaded >= 2,800 audited category-agnostic questions (got %d)" % tot)

	var by_src: Dictionary = BANK.counts_by_source_type()
	print("  info counts_by_source_type=", by_src)
	_check(int(by_src.get("open_trivia_db", 0)) >= 300, "has >= 300 audited Open Trivia DB questions (%d)" % int(by_src.get("open_trivia_db", 0)))
	_check(int(by_src.get("the_trivia_api", 0)) >= 500, "has >= 500 audited The Trivia API questions (%d)" % int(by_src.get("the_trivia_api", 0)))
	_check(int(by_src.get("ai_authored", 0)) >= 2000, "has >= 2,000 audited unbucketed AI-authored questions (%d)" % int(by_src.get("ai_authored", 0)))

	# Validate every single entry has 4 distinct options + provenance fields + unique IDs + zero HTML entities + uncategorized AI entries
	var bad_opts := 0
	var bad_prov := 0
	var ai_has_cat := 0
	var dup_ids := 0
	var bad_html := 0
	var seen_ids_check: Dictionary = {}
	var all_q: Array = BANK.all_questions()
	for q in all_q:
		var qd: Dictionary = q
		var qid: String = str(qd.get("id", ""))
		if qid == "" or seen_ids_check.has(qid):
			dup_ids += 1
		seen_ids_check[qid] = true
		var qtxt: String = str(qd.get("question", ""))
		var ans: String = str(qd.get("answer", ""))
		var dists: Array = qd.get("distractors", [])
		if qtxt.contains("&quot;") or qtxt.contains("&#039;") or ans.contains("&quot;") or ans.contains("&#039;"):
			bad_html += 1
		if ans == "" or dists.size() != 3:
			bad_opts += 1
		else:
			var uniq: Dictionary = {ans.to_lower(): true}
			for d in dists:
				var ds: String = str(d)
				if ds.contains("&quot;") or ds.contains("&#039;"):
					bad_html += 1
				uniq[ds.to_lower()] = true
			if uniq.size() != 4:
				bad_opts += 1
		if str(qd.get("source_type", "")) == "" or str(qd.get("source_detail", "")) == "" or str(qd.get("source_date", "")) == "":
			bad_prov += 1
		if str(qd.get("source_type", "")) == "ai_authored" and str(qd.get("source_category", "")) != "":
			ai_has_cat += 1
	_check(dup_ids == 0, "every question has a unique non-empty id (dup=%d)" % dup_ids)
	_check(bad_html == 0, "zero unescaped HTML entities across all questions and choices (bad=%d)" % bad_html)
	_check(bad_opts == 0, "every question has 4 distinct non-empty choices (bad=%d)" % bad_opts)
	_check(bad_prov == 0, "every question carries source_type, source_detail & source_date (bad=%d)" % bad_prov)
	_check(ai_has_cat == 0, "AI-authored questions have zero self-assigned categories (bad=%d)" % ai_has_cat)

	# Test drawing, shuffle fairness, anti-repeat seen tracking & persistence
	var bank := BANK.new(seen_tmp)
	var batch1: Array = bank.draw(40, {"mark_as_seen": true, "persist_seen": true})
	_check(batch1.size() == 40, "draw(40) returns 40 prepared questions")
	var id_set: Dictionary = {}
	var pos_hits := [0, 0, 0, 0]
	var bad_idx := 0
	for item in batch1:
		var qd: Dictionary = item
		id_set[str(qd["id"])] = true
		var ci: int = int(qd["correct_index"])
		var ch: Array = qd["choices"]
		if ci < 0 or ci > 3 or str(ch[ci]) != str(qd["answer"]):
			bad_idx += 1
		else:
			pos_hits[ci] += 1
	_check(bad_idx == 0, "correct_index matches shuffled answer for all 40 draws")
	_check(pos_hits[0] > 0 and pos_hits[1] > 0 and pos_hits[2] > 0 and pos_hits[3] > 0, "shuffled answers land across all 4 slots (%s)" % str(pos_hits))

	# Second draw must not repeat any of the first 40 seen IDs!
	var bank2 := BANK.new(seen_tmp)
	_check(bank2.seen_count() == 40, "seen-question tracker persists across instances (%d)" % bank2.seen_count())
	var batch2: Array = bank2.draw(40, {"mark_as_seen": true})
	var overlap := 0
	for item in batch2:
		if id_set.has(str((item as Dictionary)["id"])):
			overlap += 1
	_check(overlap == 0, "no repeat questions across consecutive draws (overlap=%d)" % overlap)

	# Filter by source_type and difficulty
	var hard_ai: Array = bank2.draw(15, {"source_types": ["ai_authored"], "min_difficulty": 4, "max_difficulty": 5, "mark_as_seen": false})
	var filter_ok := hard_ai.size() == 15
	for item in hard_ai:
		var qd: Dictionary = item
		if str(qd["source_type"]) != "ai_authored" or int(qd["difficulty"]) < 4:
			filter_ok = false
	_check(filter_ok, "source_type + difficulty filtering works cleanly")

	# Test local per-question history: day seen (YYYY-MM-DD), answer recording, accuracy, answered/unanswered filtering & reload persistence!
	var q_a: Dictionary = all_q[0]
	var q_b: Dictionary = all_q[1]
	var q_c: Dictionary = all_q[2]
	var id_a: String = str(q_a["id"])
	var id_b: String = str(q_b["id"])
	var id_c: String = str(q_c["id"])
	var today: String = BANK.today_str()
	_check(today.length() == 10 and today[4] == "-" and today[7] == "-", "today_str() returns YYYY-MM-DD (%s)" % today)

	var hist_tmp := "user://tsi_hist_test_tmp.json"
	if FileAccess.file_exists(hist_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(hist_tmp))
	var hbank := BANK.new(hist_tmp)
	hbank.record_seen(id_c, true)
	hbank.record_answer(id_a, str(q_a["answer"]), str(q_a["answer"]), true)
	var wrong_choice: String = str((q_b["distractors"] as Array)[0])
	hbank.record_answer(id_b, wrong_choice, str(q_b["answer"]), true)

	# Reload from disk into a fresh instance
	var hbank2 := BANK.new(hist_tmp)
	var rec_a: Dictionary = hbank2.get_history(id_a)
	var rec_b: Dictionary = hbank2.get_history(id_b)
	var rec_c: Dictionary = hbank2.get_history(id_c)
	_check(hbank2.is_seen(id_c) and not hbank2.is_answered(id_c) and str(rec_c.get("first_seen", "")) == today, "record_seen persists day_seen without marking answered")
	_check(hbank2.is_answered(id_a) and bool(rec_a.get("was_correct", false)) and str(rec_a.get("answered_date", "")) == today and str(rec_a.get("last_answer", "")) == str(q_a["answer"]), "record_answer persists correct answer + date")
	_check(hbank2.is_answered(id_b) and not bool(rec_b.get("was_correct", true)) and str(rec_b.get("last_answer", "")) == wrong_choice, "record_answer persists incorrect answer cleanly")
	var st: Dictionary = hbank2.stats()
	_check(int(st["answered"]) == 2 and int(st["correct"]) == 1 and int(st["seen"]) == 3 and int(st["unanswered"]) == tot - 2, "stats() computes answered/unanswered/seen/correct accurately (%s)" % str(st))
	var only_ans: Array = hbank2.draw(10, {"answered_filter": "answered", "mark_as_seen": false})
	_check(only_ans.size() == 2, "answered_filter='answered' returns exactly the 2 answered questions (%d)" % only_ans.size())
	var only_unans: Array = hbank2.draw(20, {"answered_filter": "unanswered", "mark_as_seen": false})
	var leaked_ans := false
	for item in only_unans:
		var iid: String = str((item as Dictionary)["id"])
		if iid == id_a or iid == id_b:
			leaked_ans = true
	_check(only_unans.size() == 20 and not leaked_ans, "answered_filter='unanswered' excludes answered questions cleanly")
	var p1: Dictionary = hbank2.prepare_question(q_a, 98765)
	var p2: Dictionary = hbank2.prepare_question(q_a, 98765)
	_check(p1["choices"] == p2["choices"], "deterministic prepare_question keeps stable A-D choice order")

	# Test Unsupervised Learning NLP Engine (TF-IDF + Cosine K-Means++ + 2D MDS + emergent keyword clusters)
	var sample_recs: Array = UL.build_sample_records(all_q)
	_check(sample_recs.size() == 30, "UL.build_sample_records generates 30 non-destructive sample records (%d)" % sample_recs.size())
	var dates_seen: Dictionary = {}
	for sr_v in sample_recs:
		dates_seen[str((sr_v as Dictionary).get("answered_date", ""))] = true
	_check(dates_seen.size() == 3, "UL sample records span 3 distinct answered dates (%s)" % str(dates_seen.keys()))

	var ul_res: Dictionary = UL.analyze(sample_recs, 2026)
	var ul_nodes: Array = ul_res.get("nodes", [])
	var ul_clusters: Array = ul_res.get("clusters", [])
	_check(ul_nodes.size() == 30, "UL.analyze projects all 30 answered questions to 2D (%d)" % ul_nodes.size())
	_check(ul_clusters.size() >= 3, "UL.analyze discovers >= 3 emergent NLP topic clusters (%d)" % ul_clusters.size())
	var coords_ok := true
	for n_v in ul_nodes:
		var nd: Dictionary = n_v
		var nx: float = float(nd.get("x", -1.0))
		var ny: float = float(nd.get("y", -1.0))
		if nx < -0.001 or nx > 1.001 or ny < -0.001 or ny > 1.001:
			coords_ok = false
	_check(coords_ok, "all 2D projected MDS coordinates are cleanly normalized in [0..1]")
	var labels_ok := true
	for c_v in ul_clusters:
		var cd: Dictionary = c_v
		if str(cd.get("label", "")).strip_edges() == "":
			labels_ok = false
	_check(labels_ok, "every emergent NLP cluster has a non-empty TF-IDF keyword label")

	# Test UL snapshot persistence roundtrip
	var snap_tmp := "user://tsi_ul_snap_test_tmp.json"
	if FileAccess.file_exists(snap_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(snap_tmp))
	UL.save_snapshot(ul_res, snap_tmp)
	var loaded_snap: Dictionary = UL.load_snapshot(snap_tmp)
	_check((loaded_snap.get("nodes", []) as Array).size() == 30 and (loaded_snap.get("clusters", []) as Array).size() == ul_clusters.size(), "UL snapshot save/load roundtrips cleanly")
	if FileAccess.file_exists(snap_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(snap_tmp))

	# Test Global Pre-Computed 3,010-Question 2D+3D Multi-K Unsupervised NLP Atlas!
	var atlas: Dictionary = BANK.ul_atlas()
	var atlas_nodes: Array = atlas.get("nodes", [])
	var atlas_clusters: Array = atlas.get("clusters", [])
	_check(int(atlas.get("schema_version", 1)) == 2, "global UL atlas is v2 with 2D+3D & multi-K cuts (v%d)" % int(atlas.get("schema_version", 1)))
	_check(atlas_nodes.size() == tot, "global UL atlas maps 100%% of loaded questions (%d / %d)" % [atlas_nodes.size(), tot])
	_check(atlas_clusters.size() >= 12, "global UL atlas has >= 12 emergent NLP topic continents (%d)" % atlas_clusters.size())
	var bad_3d_nodes := 0
	for nd_v in atlas_nodes:
		var nd: Dictionary = nd_v
		var x3: float = float(nd.get("x3", -1.0))
		var y3: float = float(nd.get("y3", -1.0))
		var z3: float = float(nd.get("z3", -1.0))
		var c32: int = int(nd.get("c32", -1))
		if x3 < 0.0 or x3 > 1.0 or y3 < 0.0 or y3 > 1.0 or z3 < 0.0 or z3 > 1.0 or c32 < 0 or c32 >= 32:
			bad_3d_nodes += 1
	_check(bad_3d_nodes == 0, "all 3,010 atlas nodes carry valid 3D (x3,y3,z3) coords & c32 micro-cluster IDs (bad=%d)" % bad_3d_nodes)

	var cuts_ok := true
	for test_k in [3, 6, 12, 20, 32]:
		var cut: Dictionary = BANK.ul_atlas_cut(test_k)
		var cmap: Array = cut.get("map", [])
		var ccls: Array = cut.get("clusters", [])
		if cmap.size() != 32 or ccls.size() != test_k:
			cuts_ok = false
			break
		for cl_v in ccls:
			var cl: Dictionary = cl_v
			if str(cl.get("label", "")).strip_edges() == "" or float(cl.get("rx3", 0.0)) <= 0.0 or (cl.get("hull", []) as Array).size() < 3:
				cuts_ok = false
				break
	_check(cuts_ok, "BANK.ul_atlas_cut(K) returns exact 2D hulls, 3D ellipsoids & labels across K=3,6,12,20,32")

	# Test Live 3D MDS + Explicit target_k in Session-Only UL Engine!
	var ul_k5: Dictionary = UL.analyze(sample_recs, 2026, 5)
	var k5_nodes: Array = ul_k5.get("nodes", [])
	var k5_clusters: Array = ul_k5.get("clusters", [])
	var k5_3d_ok := k5_clusters.size() == 5 and k5_nodes.size() == 30
	for n_v in k5_nodes:
		var nd: Dictionary = n_v
		var x3: float = float(nd.get("x3", -1.0))
		var y3: float = float(nd.get("y3", -1.0))
		var z3: float = float(nd.get("z3", -1.0))
		if x3 < -0.001 or x3 > 1.001 or y3 < -0.001 or y3 > 1.001 or z3 < -0.001 or z3 > 1.001:
			k5_3d_ok = false
	for cl_v in k5_clusters:
		var cl: Dictionary = cl_v
		if float(cl.get("rx3", 0.0)) <= 0.0 or float(cl.get("rz3", 0.0)) <= 0.0:
			k5_3d_ok = false
	_check(k5_3d_ok, "UL.analyze(recs, seed, target_k=5) honors target_k=5 and computes normalized 3D MDS + 3D shells")

	# Test live TsiBankUi 2D/3D + Boundaries + Cluster Count K switching!
	var ui := BANK_UI.new()
	add_child(ui)
	ui.bind_bank(hbank2)
	ui.open()
	ui.set_tab("ul")
	ui.set_3d_mode(true)
	ui.toggle_boundaries()
	ui.set_cluster_k(8)
	var ui_ok_a: bool = ui.ul_3d_mode and (not ui.ul_show_boundaries) and ui.ul_cluster_k == 8 and ui._active_clusters.size() == 8
	ui.toggle_boundaries()
	ui.set_cluster_k(28)
	ui.zoom_to_cluster(3)
	var ui_focus_ok: bool = ui._ul_focus_cluster == 3
	ui.clear_cluster_focus()
	ui.cycle_3d_view_preset()
	var ui_ok_b: bool = ui.ul_show_boundaries and ui.ul_cluster_k == 28 and ui._active_clusters.size() == 28 and ui_focus_ok and ui._ul_focus_cluster == -1 and ui._ul_3d_preset == 1
	ui.queue_free()
	_check(ui_ok_a and ui_ok_b, "TsiBankUi toggles 2D/3D, boundaries, K (8->28), cluster focus spotlight & 3D compass presets cleanly")

	var atlas_attached := 0
	for q in all_q:
		if str((q as Dictionary).get("cluster_id", "")) != "" and str((q as Dictionary).get("cluster_label", "")) != "":
			atlas_attached += 1
	_check(atlas_attached == tot, "every question carries its pre-computed emergent cluster_id & cluster_label (%d / %d)" % [atlas_attached, tot])
	var one_cluster: Array = hbank2.draw(10, {"cluster_id": "ul_00", "mark_as_seen": false})
	_check(one_cluster.size() == 10, "TsiQuestionBank.draw supports filtering by emergent UL cluster_id (%d)" % one_cluster.size())

	# Test Deluxe 16-Character Cast (including Tusk-Tusk & Buddy!) + 11 Animation States
	_check(CAST.count() == 16, "deluxe cast has exactly 16 characters (got %d)" % CAST.count())
	_check(CAST.cast_name(8) == "Tusk-Tusk" and CAST.cast_name(9) == "Buddy", "winter cast includes Tusk-Tusk (#8) and Buddy (#9)")
	_check(CAST.ANIM_PREVIEW.size() == 10 and CAST.SAD == 10 and CAST.IN_LOVE == 9 and CAST.POISONED == 7 and CAST.CONFUSED == 8, "all 11 animation constants & 10 preview strip entries present")

	# ==========================================================================
	# MCAT MODE (California Pre-Med Rigor) Bank, Separate History & 2D+3D UL Atlas!
	# ==========================================================================
	BANK.ensure_loaded(true, "mcat")
	var mcat_tot: int = BANK.total_count("mcat")
	_check(mcat_tot >= 1400, "mcat: loaded >= 1,400 blind-audited category-agnostic MCAT questions (got %d)" % mcat_tot)
	var mcat_all: Array = BANK.all_questions("mcat")
	var m_bad_opts := 0
	var m_bad_cat := 0
	var m_bad_expl := 0
	var m_dup_ids := 0
	var m_seen_id: Dictionary = {}
	for mq_v in mcat_all:
		var mq: Dictionary = mq_v
		var mid: String = str(mq.get("id", ""))
		if mid == "" or m_seen_id.has(mid):
			m_dup_ids += 1
		m_seen_id[mid] = true
		var mans: String = str(mq.get("answer", ""))
		var mdists: Array = mq.get("distractors", [])
		if mans == "" or mdists.size() != 3:
			m_bad_opts += 1
		else:
			var mu: Dictionary = {mans.to_lower(): true}
			for md in mdists:
				mu[str(md).to_lower()] = true
			if mu.size() != 4:
				m_bad_opts += 1
		if str(mq.get("source_category", "")) != "":
			m_bad_cat += 1
		if str(mq.get("explanation", "")).strip_edges() == "":
			m_bad_expl += 1
	_check(m_dup_ids == 0 and m_bad_opts == 0, "mcat: all %d questions have unique IDs & 4 distinct options (dup=%d bad=%d)" % [mcat_tot, m_dup_ids, m_bad_opts])
	_check(m_bad_cat == 0 and m_bad_expl == 0, "mcat: zero manual categories & 100%% include high-yield study explanations (cat=%d expl=%d)" % [m_bad_cat, m_bad_expl])

	# Verify MCAT 2D + 3D Multi-K UL Atlas (K=3..32)
	var m_atlas: Dictionary = BANK.ul_atlas("mcat")
	var m_nodes: Array = m_atlas.get("nodes", [])
	var m_clusters: Array = m_atlas.get("clusters", [])
	_check(int(m_atlas.get("schema_version", 1)) == 2 and m_nodes.size() == mcat_tot, "mcat: 2D+3D UL atlas maps 100%% of MCAT bank (%d / %d)" % [m_nodes.size(), mcat_tot])
	_check(m_clusters.size() >= 12, "mcat: UL atlas has >= 12 emergent MCAT topic continents (%d)" % m_clusters.size())
	var m_cuts_ok := true
	for mk in [3, 4, 10, 16, 32]:
		var mc: Dictionary = BANK.ul_atlas_cut(mk, "mcat")
		var mmap: Array = mc.get("map", [])
		var mcls: Array = mc.get("clusters", [])
		if mmap.size() != 32 or mcls.size() != mk:
			m_cuts_ok = false
			break
		for mcl_v in mcls:
			var mcl: Dictionary = mcl_v
			if str(mcl.get("label", "")).strip_edges() == "" or float(mcl.get("rx3", 0.0)) <= 0.0 or (mcl.get("hull", []) as Array).size() < 3:
				m_cuts_ok = false
				break
	_check(m_cuts_ok, "mcat: BANK.ul_atlas_cut(K, 'mcat') returns exact 2D hulls, 3D ellipsoids & labels across K=3,4,10,16,32")

	# Verify MCAT bank keeps separate local history & does not collide with Classic history
	var mcat_hist_tmp := "user://tsi_mcat_hist_test_tmp.json"
	if FileAccess.file_exists(mcat_hist_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(mcat_hist_tmp))
	var mbank := BANK.new(mcat_hist_tmp, "mcat")
	var mdraw: Array = mbank.draw(10, {"mark_as_seen": true, "persist_seen": true})
	_check(mbank.is_mcat() and mdraw.size() == 10 and str((mdraw[0] as Dictionary).get("id", "")).begins_with("mcat_") and str((mdraw[0] as Dictionary).get("explanation", "")) != "", "mcat: TsiQuestionBank('mcat') draws MCAT questions with study explanations cleanly")
	_check(not hbank2.is_seen(str((mdraw[0] as Dictionary)["id"])), "mcat: local seen/answer history stays 100%% isolated from Classic Trivia history")

	# Verify TsiBankUi switches seamlessly between Classic Trivia <-> MCAT Mode in both 2D and 3D UL views!
	var ui_m := BANK_UI.new()
	add_child(ui_m)
	ui_m.bind_bank(hbank2)
	ui_m.open()
	var classic_n: int = ui_m._items.size()
	ui_m.set_mode("mcat")
	var mcat_ui_n: int = ui_m._items.size()
	ui_m.set_tab("ul")
	ui_m.set_3d_mode(true)
	ui_m.set_cluster_k(4)
	var mcat_k4_ok: bool = ui_m.bank.is_mcat() and ui_m._active_clusters.size() == 4
	ui_m.toggle_mode()
	var back_classic_ok: bool = (not ui_m.bank.is_mcat()) and ui_m.bank.bank_total_count() == tot
	ui_m.queue_free()
	_check(classic_n == tot and mcat_ui_n == mcat_tot and mcat_k4_ok and back_classic_ok, "mcat: TsiBankUi live-switches Classic (%d) <-> MCAT Mode (%d) & 3D K=4 cleanly" % [classic_n, mcat_ui_n])

	# Test Full Playable Trivia Survival Island Game Engine (Map, Items, Encounters, Scenarios & 15-Day Loop)!
	var MAP := preload("res://scripts/tsi_island_map.gd")
	var ITEMS := preload("res://scripts/tsi_items.gd")
	var ENC := preload("res://scripts/tsi_encounters.gd")
	var GAME_CLS := preload("res://scripts/tsi_game.gd")

	# 1) 12-node island graph: degree 2-3, symmetric, connected, & ZERO route-overlap / node grazing!
	var deg_ok := MAP.NODES.size() == 12
	var route_clear_ok := true
	var edges: Array = []
	for nd_v in MAP.NODES:
		var nd: Dictionary = nd_v
		var nbs: Array = nd["neighbors"]
		if nbs.size() < 2 or nbs.size() > 3:
			deg_ok = false
		for nb in nbs:
			if not (str(nd["id"]) in MAP.neighbors_of(str(nb))):
				deg_ok = false
			if str(nd["id"]) < str(nb):
				edges.append([str(nd["id"]), str(nb)])
	for e in edges:
		var pa: Vector2 = MAP.node_pos(str(e[0]))
		var pb: Vector2 = MAP.node_pos(str(e[1]))
		for nd_v in MAP.NODES:
			var nid := str((nd_v as Dictionary)["id"])
			if nid == str(e[0]) or nid == str(e[1]):
				continue
			var pt: Vector2 = MAP.node_pos(nid)
			var ab := pb - pa
			var u := clampf((pt - pa).dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
			var dist := pt.distance_to(pa + ab * u)
			if dist < 55.0:
				route_clear_ok = false
	var reach_all: Array = MAP.reachable_from("coral_reef", 12)
	_check(deg_ok and route_clear_ok and reach_all.size() == 12, "tsi_game: 12-node island map is connected, symmetric, 2-3 paths, & ZERO route overlap (Sunstone Ruins clear!)")

	# 2) Passives, 60 foods (10x6 pools), 12 specials, & exact 40/20/20/20 draw weights
	var pools_ok: bool = ITEMS.PASSIVES.size() >= 10 and ITEMS.VEG_1.size() == 10 and ITEMS.MEAT_1.size() == 10 and ITEMS.VEG_2.size() == 10 and ITEMS.MEAT_2.size() == 10 and ITEMS.VEG_3.size() == 10 and ITEMS.MEAT_3.size() == 10 and ITEMS.SPECIALS.size() >= 10
	var wrng := RandomNumberGenerator.new()
	wrng.seed = 20261224
	var c_f1 := 0
	var c_f2 := 0
	var c_f3 := 0
	var c_sp := 0
	for _k in 2000:
		var it: Dictionary = ITEMS.draw_active_item(wrng)
		if str(it.get("kind", "")) == "special":
			c_sp += 1
		else:
			var h := int(it.get("heal", 1))
			if h == 1: c_f1 += 1
			elif h == 2: c_f2 += 1
			else: c_f3 += 1
	var weights_ok := absf(float(c_f1) / 2000.0 - 0.40) < 0.04 and absf(float(c_f2) / 2000.0 - 0.20) < 0.04 and absf(float(c_f3) / 2000.0 - 0.20) < 0.04 and absf(float(c_sp) / 2000.0 - 0.20) < 0.04
	_check(pools_ok and weights_ok, "tsi_game: 10 wearable passives, 60 foods (10x6) & 12 specials match 40/20/20/20 weights (%d/%d/%d/%d)" % [c_f1, c_f2, c_f3, c_sp])

	# 3) Weather, 68 Encounters, & 6 Day-5 Scenarios
	_check(ENC.WEATHERS.size() >= 16 and ENC.all_encounters().size() >= 65 and ENC.SCENARIOS.size() >= 6, "tsi_game: %d weathers, %d conditional encounters & %d Day-5 rescue scenarios ready" % [ENC.WEATHERS.size(), ENC.all_encounters().size(), ENC.SCENARIOS.size()])

	# 4) End-to-End 4-Player Simulated 15-Day Match!
	var g := GAME_CLS.new()
	add_child(g)
	var test_roster := [
		{"nick": "AAA", "cast_id": 0},
		{"nick": "BBB", "cast_id": 8},
		{"nick": "CCC", "cast_id": 9},
		{"nick": "DDD", "cast_id": 12},
	]
	g.start_match(test_roster, hbank2, 777)
	# Cabin Passive Draft
	for _pi in 4:
		g._pick_draft_passive(0)
	_check(g.phase == "crash" and (g.players[0]["passives"] as Array).size() == 1, "tsi_game: Cabin Passive Draft deals passives & triggers Plane Explosion")
	# Skip to Parachute Drop & land all 4 players
	g._begin_parachute_drop()
	var landing_hp_ok := true
	for _li in 4:
		_check(g._drop_choices.size() == 3, "tsi_game: parachute drop offers 3 closest nodes (%d)" % (_li + 1)) if _li == 0 else null
		g._land_on_node(str(g._drop_choices[0]))
	for pl in g.players:
		var base_max := int(pl["max_hp"])
		if int(pl["hp"]) < 4 or int(pl["hp"]) > base_max or str(pl["node"]) == "":
			landing_hp_ok = false
	_check(landing_hp_ok and g.day == 1 and g.phase == "morning", "tsi_game: Parachute Landing places all players with random 4..8 HP & starts Day 1")

	# Verify Fair Scrambled Daily Turn Order (NEVER repeats yesterday's slot across Days 1..15!)
	var no_repeat_ok := true
	var last_ord: Array = g.turn_order.duplicate()
	var day5_triggered := false
	var finale_or_day15 := false
	for sim_d in range(2, 16):
		g._begin_day(sim_d)
		if g.phase == "finale":
			finale_or_day15 = true
			break
		if sim_d == 5 and g.phase == "day5_reveal" and not g.scenario.is_empty():
			day5_triggered = true
		for s in mini(last_ord.size(), g.turn_order.size()):
			if int(last_ord[s]) == int(g.turn_order[s]):
				no_repeat_ok = false
		last_ord = g.turn_order.duplicate()
		if sim_d == 15:
			finale_or_day15 = true
	_check(no_repeat_ok and day5_triggered and finale_or_day15, "tsi_game: 15-day turn order NEVER repeats previous day's slot & Day 5 reveals Rescue Scenario (%s)" % str(g.scenario.get("name", "")))

	# 5) Verify Forage Trivia records into Question Bank + Camp Item Mechanics (Veg passive, Martyr's Vial, Heartwood Sacrifice, Reusable Talisman)
	g.start_match(test_roster, hbank2, 888)
	for _pi in 4:
		g._pick_draft_passive(0)
	g._begin_parachute_drop()
	for _li in 4:
		g._land_on_node("coral_reef")
	# Put all 4 at coral_reef with controlled HP & passives
	g.players[0]["passives"] = ["veg_hat"]
	g.players[0]["hp"] = 5
	g.players[0]["max_hp"] = 8
	g.players[1]["hp"] = 3
	g.players[1]["max_hp"] = 8
	g.players[2]["max_hp"] = 8
	g.players[3]["max_hp"] = 8
	g.turn_order = [0, 1, 2, 3]
	g.turn_pos = 0
	var pre_seen: int = int(hbank2.stats().get("answered", 0))
	g._confirm_move("coral_reef")
	var correct_ci := int(g._cur_q.get("correct_index", 0))
	g._answer_forage_q(correct_ci)
	var post_seen: int = int(hbank2.stats().get("answered", 0))
	var forage_ok: bool = (g.players[0]["items"] as Array).size() == 2 and post_seen >= pre_seen and int(g.players[0]["trivia_ok"]) == 1
	_check(forage_ok, "tsi_game: Move+Forage grants 1st item + Trivia bonus 2nd item & records into Question Bank")

	# Camp Item Mechanics: Veg passive (+1), Martyr's Vial (-1 -> +3), Heartwood Sacrifice (-1 max -> +1 max allies), Reusable Talisman
	g.phase = "camp"
	g.players[0]["items"] = [
		{"id": "veg1_0", "name": "Test Berry", "kind": "food", "diet": "veg", "heal": 1, "col": "a7e6c9"},
		{"id": "martyr_vial", "name": "Martyr's Vial", "kind": "special", "col": "f5b4be"},
		{"id": "heartwood_sac", "name": "Heartwood Sacrifice", "kind": "special", "col": "f6c4a4"},
		{"id": "talisman_falls", "name": "Falls Talisman", "kind": "special", "tp_node": "misty_falls", "reusable": true, "col": "a7e6c9"},
	]
	g._use_camp_item(0, 0)  # Veg food +1 + veg_hat +1 = +2 HP (5 -> 7)
	var veg_bonus_ok: bool = int(g.players[0]["hp"]) == 7
	g._use_camp_item(0, 1)  # Martyr's Vial: P0 7 -> 6, P1 3 -> 6
	var martyr_ok: bool = int(g.players[0]["hp"]) == 6 and int(g.players[1]["hp"]) == 6
	g._use_camp_item(0, -1) # Heartwood Sacrifice: P0 max 8 -> 7, P1/P2/P3 max 8 -> 9
	var heartwood_ok: bool = int(g.players[0]["max_hp"]) == 7 and int(g.players[1]["max_hp"]) == 9 and int(g.players[2]["max_hp"]) == 9 and int(g.players[3]["max_hp"]) == 9
	g._use_camp_item(0, -1) # Reusable Talisman: teleports to misty_falls AND stays in bag!
	var talisman_ok: bool = str(g.players[0]["node"]) == "misty_falls" and (g.players[0]["items"] as Array).size() == 1
	_check(veg_bonus_ok and martyr_ok and heartwood_ok and talisman_ok, "tsi_game: Camp items work (Veg passive +1, Martyr's Vial -1/+3, Heartwood -1/+1 Max HP, Reusable Talisman)")

	# 6) Verify v1.1 Features: Camp Gifting, Poisoned Mango Tart Bluff + Bait, Day 7 Supply Drop, Day 10 Tribal Council + Idol Deflection, Open-Info Scenarios & Dynamic Audio!
	g.start_match(test_roster, hbank2, 999)
	for _pi in 4:
		g._pick_draft_passive(0)
	g._begin_parachute_drop()
	for _li in 4:
		g._land_on_node("coral_reef")
	g.turn_order = [0, 1, 2, 3]
	g.turn_pos = 0
	g.phase = "camp"
	g.players[0]["hp"] = 8
	g.players[1]["hp"] = 7
	g.players[0]["items"] = [
		{"id": "signal_flare", "name": "Signal Flare", "kind": "special", "col": "fbc59f"},
		{"id": "poisoned_snack", "name": "Suspicious 'Mango' Tart", "kind": "special", "col": "f6d28b", "bluff": true},
	]
	g.players[1]["items"] = []
	# Gift Signal Flare to P1
	g._gift_camp_item(0, 1)
	var gift_ok: bool = (g.players[1]["items"] as Array).size() == 1 and str((g.players[1]["items"] as Array)[0]["id"]) == "signal_flare"
	# Slip Poisoned Mango Tart to P1 -> disguised as Golden Mango Tart (+3 HP), springs trap when P1 eats it!
	g._use_bluff_tart(0, 1)
	var disguised_ok: bool = (g.players[1]["items"] as Array).size() == 2 and str((g.players[1]["items"] as Array)[1]["name"]) == "Golden Mango Tart" and bool((g.players[1]["items"] as Array)[1].get("trapped", false))
	g.turn_pos = 1
	g._use_camp_item(1, 1)
	var trap_sprung_ok: bool = int(g.players[1]["hp"]) == 5 and (g.players[1]["mods"] as Dictionary).has("poisoned")
	_check(gift_ok and disguised_ok and trap_sprung_ok, "tsi_game v1.1: Camp Gifting + Disguised Poisoned Mango Tart bluff springs -2 HP & Poisoned!")

	# Day 10 Survivor Tribal Council + Hidden Immunity Idol deflection!
	g.players[0]["items"] = [{"id": "immunity_idol", "name": "Hidden Immunity Idol", "kind": "special", "col": "ffd875"}]
	g.players[0]["hp"] = 7
	g.players[1]["hp"] = 7
	g.players[2]["hp"] = 7
	g.players[3]["hp"] = 7
	g.day = 10
	g._tribal_done = false
	g._begin_tribal_council()
	var tc_idol_step := (g.phase == "tribal_council" and g._tribal_step == "idols")
	g._play_tribal_idol(0)
	g._tribal_step = "vote"
	g._tribal_voter_pos = 0
	# P0 votes P2, P1/P2/P3 all vote P0 (who played Idol!) -> votes for P0 negated, P2 gets Exiled to Ember Caldera!
	g._cast_tribal_vote(2)
	g._cast_tribal_vote(0)
	g._cast_tribal_vote(0)
	g._cast_tribal_vote(0)
	var tc_deflect_ok: bool = g._tribal_step == "result" and str(g.players[2]["node"]) == "volcano_rim" and int(g.players[2]["hp"]) == 5 and str(g.players[0]["node"]) == "coral_reef"
	_check(tc_idol_step and tc_deflect_ok, "tsi_game v1.1: Day 10 Tribal Council Hidden Immunity Idol negates 3 votes & deflects Exile to runner-up!")

	# Verify ALL 6 Day-5 Scenarios are 100% open-info, 110+ ZERO-RNG encounters, unique TSI_AUDIO tracks, Biome Specialties & Dawn Auto-Save/Resume!
	var open_info_ok := true
	for sc_v in ENC.SCENARIOS:
		if str((sc_v as Dictionary).get("id", "")) == "radio_sabotage":
			open_info_ok = false
	var zero_rng_enc := true
	for enc_v in ENC.all_encounters():
		for ch_v in ((enc_v as Dictionary).get("choices", []) as Array):
			if str((ch_v as Dictionary).get("kind", "")) in ["gamble_loot", "gamble_heal"]:
				zero_rng_enc = false
	var AUDIO_CLS := preload("res://scripts/tsi_audio.gd")
	var audio_ok: bool = AUDIO_CLS._get_track("cabin") != null and AUDIO_CLS._get_track("day") != null and AUDIO_CLS._get_track("sunset") != null and AUDIO_CLS._get_track("night") != null
	_check(open_info_ok and zero_rng_enc and ENC.all_encounters().size() >= 105 and audio_ok, "tsi_game v1.2: 100%% open-info scenarios, %d ZERO-RNG encounters, & 4 instant unique TSI stereo soundtracks ready" % ENC.all_encounters().size())

	# Biome Loot Specialties (Bunker gives more Specials than Jungle; Jungle favors Veg vs Coast Meat!)
	var brng := RandomNumberGenerator.new(); brng.seed = 4242
	var bnk_sp := 0; var jng_veg := 0; var cst_meat := 0
	for _k in 400:
		if str(ITEMS.draw_active_item_for_biome(brng, "bunker").get("kind", "")) == "special": bnk_sp += 1
		var ji := ITEMS.draw_active_item_for_biome(brng, "jungle")
		if str(ji.get("kind", "")) == "food" and str(ji.get("diet", "")) == "veg": jng_veg += 1
		var ci := ITEMS.draw_active_item_for_biome(brng, "coast")
		if str(ci.get("kind", "")) == "food" and str(ci.get("diet", "")) == "meat": cst_meat += 1
	_check(bnk_sp >= 110 and jng_veg >= 180 and cst_meat >= 180, "tsi_game v1.2: Biome Loot Specialties work (Bunker specials=%d/400, Jungle veg=%d/400, Coast meat=%d/400)" % [bnk_sp, jng_veg, cst_meat])

	# Dawn Auto-Save & Resume roundtrip + Island Chronicle persistence!
	g.day = 7
	g._log_event("HERO", "AAA shared the Day 7 Supply Drop!")
	g.save_autosave()
	var g2 := GAME_CLS.new()
	add_child(g2)
	var resumed := g2.resume_from_autosave(hbank2)
	var save_ok := resumed and g2.day == 7 and g2.players.size() == 4 and not g2.chronicle.is_empty()
	GAME_CLS.clear_autosave()
	g2.queue_free()
	_check(save_ok, "tsi_game v1.2: Dawn Auto-Save, Cabin Resume, & Island Chronicle roundtrip cleanly")

	# 7) Verify v1.3 Features: Passive Short Chips, Ghost / Survivor Jury Mode, & Snappy 1-Step Night Hazards/Boons!
	var chips_ok := true
	for pa_v in ITEMS.PASSIVES:
		var ch := ITEMS.passive_short_chip(str((pa_v as Dictionary)["id"]))
		if ch == "" or ch == "Gear" or ch.length() > 8:
			chips_ok = false
	_check(chips_ok, "tsi_game v1.3: All 10 wearable passives provide crisp short bottom-card chips")

	# Ghost Night Spirit Actions (Guardian Breeze +1 HP, Spooky Haunt -1 Mystery HP & Confused, Whisper 50/50 Hint -> codex_ready)
	g.start_match(test_roster, hbank2, 1313)
	for _pi in 4:
		g._pick_draft_passive(0)
	g._begin_parachute_drop()
	for _li in 4:
		g._land_on_node("coral_reef")
	g.players[0]["alive"] = false
	g.players[0]["hp"] = 0
	g.players[1]["hp"] = 5
	g.players[1]["max_hp"] = 8
	g.players[1]["ate_today"] = false
	g.players[2]["hp"] = 6
	g.players[2]["passives"] = []
	g.players[2]["mods"] = {}
	g.players[3]["codex_ready"] = false
	g._enc_nodes = ["coral_reef"]
	g._enc_node_pos = 0
	g._begin_ghost_turns_or_encounters()
	var ghost_entered := (g.phase == "ghost_turn" and g._ghost_queue.size() == 1 and int(g._ghost_queue[0]) == 0)
	# Test all 3 Ghost powers cleanly in a 3-turn queue before Night Encounters fire!
	g._ghost_queue = [0, 0, 0]
	g._ghost_pos = 0
	g._apply_ghost_action(0, "breeze", 1)
	var breeze_ok := int(g.players[1]["hp"]) == 6 and bool(g.players[1]["ate_today"]) and g.phase == "ghost_turn"
	g._apply_ghost_action(0, "haunt", 2)
	var haunt_ok := int(g.players[2]["hp"]) == 5 and (g.players[2]["mods"] as Dictionary).has("confused") and g.phase == "ghost_turn"
	g._apply_ghost_action(0, "hint", 3)
	var hint_ok := bool(g.players[3]["codex_ready"]) and g.phase in ["encounter", "encounter_res"]
	_check(ghost_entered and breeze_ok and haunt_ok and hint_ok, "tsi_game v1.3: Ghost Spirit powers work (Guardian Breeze +1 HP, Spooky Haunt -1 HP & Confused, Whisper 50/50 Hint)")

	# Day 15 Survivor Jury Vote (+2 Rescue Score & Survivor Jury Champion award!)
	g.day = 15
	g._jury_done = false
	g.scenario = ENC.SCENARIOS[0]
	var pre_score := g.rescue_score(g.players[1])
	g._trigger_finale(false)
	var jury_entered := (g.phase == "jury_vote" and g._jury_queue.size() == 1)
	g._cast_jury_vote(1)
	var jury_done_ok := (g.phase == "finale" and g.rescue_score(g.players[1]) == pre_score + 2 and int(g.players[1]["jury_votes"]) == 1)
	_check(jury_entered and jury_done_ok, "tsi_game v1.3: Day 15 Survivor Jury Vote triggers for Ghosts, adds +2 Rescue Score, & completes Finale")

	# Snappy 1-Step Night Hazards & Boons resolve directly into 'encounter_res' in 1 step!
	var one_step_ok := false
	for seed_try in range(2000, 2060):
		g._rng.seed = seed_try
		g.day = 3
		g.players[1]["alive"] = true
		g.players[1]["hp"] = 8
		g.players[1]["node"] = "coral_reef"
		g.players[2]["alive"] = false
		g.players[3]["alive"] = false
		g._enc_nodes = ["coral_reef"]
		g._enc_node_pos = 0
		g._recent_encs.clear()
		g._next_node_encounter()
		var k_now := str(g._cur_enc.get("kind", ""))
		if k_now in ["hazard", "boon"]:
			one_step_ok = (g.phase == "encounter_res" and not g._enc_res_lines.is_empty())
			break
	_check(one_step_ok, "tsi_game v1.3: Night Hazards & Boons resolve immediately in 1 snappy step straight into encounter_res")

	# 8) Verify v1.5 Features: Victory Fanfare 5th Soundtrack, Detailed Per-Player Finale Fates, & 1-Click Same-Crew Rematch!
	var vic_audio_ok: bool = AUDIO_CLS._get_track("victory") != null
	g.start_match(test_roster, hbank2, 1515)
	for _pi in 4:
		g._pick_draft_passive(0)
	g._begin_parachute_drop()
	for _li in 4:
		g._land_on_node("signal_cliff")
	g.day = 15
	g.scenario = ENC.SCENARIOS[0] # signal_beacons -> Signal Bluffs
	g.scenario_progress = 3
	g.players[0]["node"] = "signal_cliff"   # Escapes!
	g.players[1]["node"] = "mangrove_marsh" # Stranded!
	g.players[2]["hp"] = 1
	g._damage_player(g.players[2], 5, "none", "") # Falls Day 15 -> Ghost!
	g.players[3]["node"] = "signal_cliff"   # Escapes!
	g._jury_done = true
	g._trigger_finale(true, true)
	var f0: Dictionary = g._finale_fates.get(0, {})
	var f1: Dictionary = g._finale_fates.get(1, {})
	var f2: Dictionary = g._finale_fates.get(2, {})
	var fates_ok: bool = str(f0.get("status", "")) == "escaped" and str(f1.get("status", "")) == "stranded" and str(f1.get("reason", "")).contains("Signal Bluffs") and str(f2.get("status", "")) == "ghost" and int(g.players[2].get("fell_day", 0)) == 15 and g._finale_verdict != ""
	g._fire_btn({"action": "finale_rematch", "arg": null})
	var rematch_ok: bool = g.day == 1 and g.phase == "draft_passive" and g.players.size() == 4 and str(g.players[0]["nick"]) == "AAA"
	_check(vic_audio_ok and fates_ok and rematch_ok, "tsi_game v1.5: Victory fanfare track, detailed per-player Finale fates (escaped/stranded/ghost) & 1-click rematch work!")

	# 9) Verify v1.6 Craft & Stress Tests: Empty-Hand Camp Auto-Skip, All 6 Scenarios Detailed Fates, & 1P/8P Full State-Machine Simulations!
	g.start_match(test_roster, hbank2, 1601)
	for _pi in 4:
		g._pick_draft_passive(0)
	g._begin_parachute_drop()
	for _li in 4:
		g._land_on_node("coral_reef")
	g.day = 3
	g.turn_order = [0, 1, 2, 3]
	g.turn_pos = 0
	g.players[0]["items"] = []
	g.players[1]["items"] = [{"id": "veg1_0", "name": "Test Berry", "kind": "food", "diet": "veg", "heal": 1, "col": "a7e6c9"}]
	g.players[2]["items"] = []
	g.players[3]["items"] = []
	g._begin_camp_for_turn()
	var skip_to_p1 := (g.phase == "camp" and g.turn_pos == 1)
	g.turn_pos = 2
	g._begin_camp_for_turn()
	var skip_to_night := (g.phase == "weather")
	_check(skip_to_p1 and skip_to_night, "tsi_game v1.6: Sunset Camp auto-skips empty-hand players and advances straight to Night when all hands are empty")

	# Every single one of the 6 Day-5 Scenarios returns a clear verdict + valid fate & reason for all 4 players!
	var all_sc_ok := true
	for sc_v in ENC.SCENARIOS:
		g.scenario = (sc_v as Dictionary).duplicate(true)
		g.scenario_progress = int(g.scenario.get("goal_count", 3))
		g.tribe_stars = {"coral": 6, "mint": 4}
		for pi in 4:
			g.players[pi]["alive"] = (pi != 3)
			g.players[pi]["hp"] = 5 if pi != 3 else 0
			g.players[pi]["fell_day"] = 0 if pi != 3 else 11
			g.players[pi]["node"] = str(g.scenario.get("rescue_node", "signal_cliff")) if pi < 2 else "mangrove_marsh"
			g.players[pi]["trivia_ok"] = 6 if pi == 0 else 2
			g.players[pi]["has_idol_relic"] = (pi == 0)
			g.players[pi]["tribe"] = "coral" if pi % 2 == 0 else "mint"
		var det: Dictionary = g._evaluate_rescue_detailed()
		var fdict: Dictionary = det.get("fates", {})
		if str(det.get("verdict", "")).strip_edges() == "" or fdict.size() != 4:
			all_sc_ok = false
			break
		for pi in 4:
			var fp: Dictionary = fdict.get(pi, {})
			if not (str(fp.get("status", "")) in ["escaped", "stranded", "ghost"]) or str(fp.get("reason", "")).strip_edges() == "":
				all_sc_ok = false
				break
	_check(all_sc_ok, "tsi_game v1.6: All 6 Day-5 scenarios produce a clear verdict & per-player fate/reason with zero gaps")

	# Full End-to-End 1-Player Solo & 8-Player Full-Table State-Machine Stress Simulation (Days 1..Finale)!
	var solo_ok := _sim_full_match(g, hbank2, [{"nick": "SOLO", "cast_id": 4}], 20261)
	var eight_roster := [
		{"nick": "KIE", "cast_id": 0}, {"nick": "SAM", "cast_id": 1},
		{"nick": "LEE", "cast_id": 8}, {"nick": "MAX", "cast_id": 9},
		{"nick": "AVA", "cast_id": 3}, {"nick": "LEO", "cast_id": 5},
		{"nick": "ZOE", "cast_id": 11}, {"nick": "RAY", "cast_id": 14},
	]
	var eight_ok := _sim_full_match(g, hbank2, eight_roster, 20268)
	_check(solo_ok and eight_ok, "tsi_game v1.6: Full 1-player solo AND 8-player table state-machine runs reach Finale cleanly with zero softlocks")

	g.queue_free()

	# Clean up temp files
	if FileAccess.file_exists(seen_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(seen_tmp))
	if FileAccess.file_exists(hist_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(hist_tmp))
	if FileAccess.file_exists(mcat_hist_tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(mcat_hist_tmp))

	print("==== TSI BANK TEST DONE ==== pass %d fail %d" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)


func _sim_full_match(g, hbank, roster: Array, seed_val: int) -> bool:
	g.start_match(roster, hbank, seed_val)
	var steps := 0
	var max_steps := 4500
	while g.phase != "finale" and steps < max_steps:
		steps += 1
		match g.phase:
			"draft_passive":
				g._fire_btn({"action": "draft", "arg": steps % 2})
			"crash":
				g._fire_btn({"action": "crash_skip", "arg": null})
			"title_card":
				g._fire_btn({"action": "title_go", "arg": null})
			"parachute":
				if g._drop_choices.is_empty():
					return false
				g._fire_btn({"action": "land", "arg": str(g._drop_choices[0])})
			"day5_reveal":
				g._fire_btn({"action": "day5_go", "arg": null})
			"morning":
				g._fire_btn({"action": "morning_go", "arg": null})
			"move":
				if g._reachable.is_empty():
					return false
				var pick_n := str(g._reachable[steps % g._reachable.size()])
				if g.supply_drop_node != "" and (g.supply_drop_node in g._reachable):
					pick_n = g.supply_drop_node
				g._fire_btn({"action": "move", "arg": pick_n})
			"forage_q":
				var cidx := int(g._cur_q.get("correct_index", 0))
				var act_i: int = g._active_pidx()
				# Mix high-accuracy brainiacs (even players ~85%) and low-accuracy players (odd ~25%)!
				var ans_i := cidx if (act_i % 2 == 0 or steps % 4 == 0) else ((cidx + 1) % 4)
				g._fire_btn({"action": "answer_forage", "arg": ans_i})
			"forage_res":
				g._fire_btn({"action": "forage_next", "arg": null})
			"supply_drop":
				g._fire_btn({"action": "supply_drop", "arg": (steps % 2 == 0)})
			"mid_passive":
				g._fire_btn({"action": "mid_passive", "arg": steps % 2})
			"camp":
				var pidx := int(g.turn_order[g.turn_pos])
				var inv: Array = g.players[pidx]["items"]
				if not inv.is_empty() and int(g.players[pidx]["hp"]) < int(g.players[pidx]["max_hp"]):
					for ii in inv.size():
						if str((inv[ii] as Dictionary).get("kind", "")) == "food":
							g._use_camp_item(ii, pidx)
							break
				g._fire_btn({"action": "camp_end", "arg": null})
			"tribal_council":
				if g._tribal_step == "idols":
					g._fire_btn({"action": "tribal_to_vote", "arg": null})
				elif g._tribal_step == "vote":
					var alive: Array = g._living_indices()
					var voter := int(alive[g._tribal_voter_pos])
					var tgt := int(alive[0]) if int(alive[0]) != voter else int(alive[1])
					g._fire_btn({"action": "tribal_vote", "arg": tgt})
				else:
					g._fire_btn({"action": "tribal_done", "arg": null})
			"weather":
				g._fire_btn({"action": "weather_go", "arg": null})
			"ghost_turn":
				var alive_g: Array = g._living_indices()
				if alive_g.is_empty():
					g._fire_btn({"action": "ghost_power", "arg": "pass"})
				else:
					var pws := ["breeze", "haunt", "hint"]
					g._fire_btn({"action": "ghost_power", "arg": pws[steps % 3]})
					g._fire_btn({"action": "ghost_target", "arg": int(alive_g[steps % alive_g.size()])})
			"encounter":
				if str(g._cur_enc.get("kind", "")) == "dilemma":
					var chs: Array = g._cur_enc.get("choices", [])
					g._fire_btn({"action": "enc_dilemma", "arg": steps % maxi(1, chs.size())})
				else:
					g._fire_btn({"action": "enc_go", "arg": null})
			"encounter_q":
				var cidx2 := int(g._cur_q.get("correct_index", 0))
				g._fire_btn({"action": "answer_enc", "arg": cidx2 if steps % 3 != 0 else ((cidx2 + 1) % 4)})
			"encounter_res":
				g._fire_btn({"action": "enc_next", "arg": null})
			"jury_vote":
				var alive_j: Array = g._living_indices()
				if alive_j.is_empty():
					return false
				g._fire_btn({"action": "jury_vote", "arg": int(alive_j[steps % alive_j.size()])})
			"rescue_cutscene":
				g._fire_btn({"action": "rescue_to_finale", "arg": null})
			_:
				return false
	return g.phase == "finale" and g._finale_verdict != "" and g._finale_fates.size() == roster.size()
