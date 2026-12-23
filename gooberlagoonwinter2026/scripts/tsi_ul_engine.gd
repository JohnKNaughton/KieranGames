extends RefCounted
## TRIVIA SURVIVAL ISLAND — Unsupervised Learning (UL) NLP Topic Mapping Engine!
## Performs genuine unstructured NLP analysis on answered questions (zero manual categories!):
##   1. Tokenizes question text (stopword removal, lightweight stemming, informative bigrams)
##   2. Computes L2-normalized TF-IDF document vectors
##   3. Projects pairwise cosine distances onto a 2D semantic map via Classical MDS
##      (double-centered Gram matrix + power-iteration top-2 eigenvectors + overlap relaxation)
##   4. Clusters documents with K-Means++ in TF-IDF cosine space and auto-extracts
##      emergent top-TF-IDF topic keyword labels for every cluster!
##   5. Persists real-session snapshots locally in user://tsi_ul_snapshot.json so the UI
##      can show what proportion of current answered questions are mapped vs. newly answered.

const SNAPSHOT_PATH := "user://tsi_ul_snapshot.json"

const STOPWORDS := {
	"the": true, "be": true, "to": true, "of": true, "and": true, "a": true, "in": true,
	"that": true, "have": true, "i": true, "it": true, "for": true, "not": true, "on": true,
	"with": true, "he": true, "as": true, "you": true, "do": true, "at": true, "this": true,
	"but": true, "his": true, "by": true, "from": true, "they": true, "we": true, "say": true,
	"her": true, "she": true, "or": true, "an": true, "will": true, "my": true, "one": true,
	"all": true, "would": true, "there": true, "their": true, "what": true, "so": true,
	"up": true, "out": true, "if": true, "about": true, "who": true, "get": true, "which": true,
	"go": true, "me": true, "when": true, "make": true, "can": true, "like": true, "time": true,
	"no": true, "just": true, "him": true, "know": true, "take": true, "into": true, "year": true,
	"your": true, "some": true, "could": true, "them": true, "see": true, "other": true,
	"than": true, "then": true, "now": true, "look": true, "only": true, "come": true,
	"its": true, "over": true, "also": true, "back": true, "after": true, "use": true,
	"two": true, "how": true, "our": true, "first": true, "well": true, "way": true,
	"even": true, "new": true, "want": true, "because": true, "any": true, "these": true,
	"give": true, "day": true, "most": true, "us": true, "is": true, "was": true, "are": true,
	"were": true, "been": true, "has": true, "had": true, "did": true, "does": true,
	"whose": true, "where": true, "why": true, "named": true, "called": true, "known": true,
	"meaning": true, "between": true, "during": true, "before": true, "under": true,
	"through": true, "around": true, "both": true, "each": true, "many": true, "more": true,
	"such": true, "while": true, "being": true, "became": true, "become": true, "made": true,
	"used": true, "name": true, "term": true, "word": true, "following": true, "true": true,
	"false": true, "three": true, "four": true, "five": true, "very": true, "much": true,
	"own": true, "same": true, "still": true, "since": true, "until": true, "though": true,
	"approximately": true, "commonly": true, "usually": true, "typically": true, "originally": true,
	"primarily": true, "actually": true, "generally": true, "often": true,
	"large": true, "small": true, "long": true, "short": true, "high": true, "part": true,
}

## Build an ephemeral non-destructive 30-question sample session spanning 3 recent dates
## so players can explore the 2D NLP topic clustering & date filter immediately!
static func build_sample_records(all_questions: Array) -> Array:
	var out: Array = []
	if all_questions.is_empty():
		return out
	var n_total: int = all_questions.size()
	var dates := ["2026-12-20", "2026-12-21", "2026-12-22"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	# Deterministically sample 30 diverse questions spread across the flat corpus!
	var step: int = maxi(1, n_total / 30)
	for i in mini(30, n_total):
		var idx: int = (i * step + (i % 3) * 7) % n_total
		var qd: Dictionary = all_questions[idx]
		var correct_ans: String = str(qd.get("answer", ""))
		var dists: Array = qd.get("distractors", [])
		var is_ok: bool = rng.randf() < 0.67
		var picked: String = correct_ans if (is_ok or dists.is_empty()) else str(dists[rng.randi() % dists.size()])
		var dt: String = dates[i % dates.size()]
		out.append({
			"id": str(qd.get("id", "")),
			"question": str(qd.get("question", "")),
			"answer": correct_ans,
			"last_answer": picked,
			"was_correct": is_ok,
			"answered_date": dt,
			"first_seen": dt,
		})
	return out


## Extract answered question records from a live TsiQuestionBank instance.
static func collect_answered_records(bank, all_questions: Array) -> Array:
	var out: Array = []
	if bank == null:
		return out
	for q in all_questions:
		var qd: Dictionary = q
		var qid: String = str(qd.get("id", ""))
		if not bank.is_answered(qid):
			continue
		var h: Dictionary = bank.get_history(qid)
		out.append({
			"id": qid,
			"question": str(qd.get("question", "")),
			"answer": str(qd.get("answer", "")),
			"last_answer": str(h.get("last_answer", "")),
			"was_correct": bool(h.get("was_correct", false)),
			"answered_date": str(h.get("answered_date", str(h.get("last_seen", "")))),
			"first_seen": str(h.get("first_seen", "")),
		})
	return out


## Save / load real-session UL snapshot locally (never used for sample preview).
static func save_snapshot(snap: Dictionary, path: String = SNAPSHOT_PATH) -> void:
	if path == "":
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(snap, "\t"))
	f.close()


static func load_snapshot(path: String = SNAPSHOT_PATH) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


## Run full Unsupervised NLP analysis (TF-IDF -> Cosine Matrix -> 2D & 3D MDS -> K-Means++ -> Topic Labels)!
static func analyze(records: Array, run_seed: int = 0, target_k: int = 0) -> Dictionary:
	var n: int = records.size()
	var now_str: String = Time.get_datetime_string_from_system().replace("T", " ")
	if n == 0:
		return {
			"nodes": [],
			"clusters": [],
			"trained_ids": [],
			"trained_at": now_str,
			"count": 0,
		}

	# 1. Tokenize every question + answer text (unsupervised lexical bag + bigrams!)
	var docs_tokens: Array = []
	var df: Dictionary = {}
	for i in n:
		var rec: Dictionary = records[i]
		# Include question + answer text so short questions share semantic terms cleanly!
		var text: String = str(rec.get("question", "")) + " " + str(rec.get("answer", ""))
		var toks: Array = _tokenize(text)
		docs_tokens.append(toks)
		var seen_doc: Dictionary = {}
		for tok_v in toks:
			var tok: String = str(tok_v)
			if not seen_doc.has(tok):
				seen_doc[tok] = true
				df[tok] = int(df.get(tok, 0)) + 1

	# 2. Build L2-normalized TF-IDF sparse vectors
	var vecs: Array = []
	var nf: float = float(n)
	for i in n:
		var toks: Array = docs_tokens[i]
		var tf: Dictionary = {}
		for tok_v in toks:
			var tok: String = str(tok_v)
			tf[tok] = int(tf.get(tok, 0)) + 1
		var v: Dictionary = {}
		var norm2: float = 0.0
		for tok_k in tf.keys():
			var tok: String = str(tok_k)
			var idf: float = log((nf + 1.0) / (float(int(df.get(tok, 1))) + 1.0)) + 1.0
			var w: float = (1.0 + log(float(int(tf[tok])))) * idf
			v[tok] = w
			norm2 += w * w
		var inv_n: float = 1.0 / sqrt(maxf(1e-9, norm2))
		for tok_k in v.keys():
			v[tok_k] = float(v[tok_k]) * inv_n
		vecs.append(v)

	# 3. Pairwise Cosine Similarity & Distance-Squared Matrix (Array-of-Arrays so writes mutate in place!)
	var sim_mat: Array = []
	var d2_mat: Array = []
	for _i in n:
		var srow: Array = []
		var drow: Array = []
		srow.resize(n)
		drow.resize(n)
		srow.fill(0.0)
		drow.fill(0.0)
		sim_mat.append(srow)
		d2_mat.append(drow)
	for i in n:
		var si_row: Array = sim_mat[i]
		var di_row: Array = d2_mat[i]
		si_row[i] = 1.0
		di_row[i] = 0.0
		var vi: Dictionary = vecs[i]
		for j in range(i + 1, n):
			var cs: float = _cosine_sparse(vi, vecs[j] as Dictionary)
			# Blend character 4-gram Jaccard similarity so morphologically related words cluster even with small N!
			var c4: float = _char_trigram_sim(str((records[i] as Dictionary).get("question", "")), str((records[j] as Dictionary).get("question", "")))
			cs = clampf(cs + c4 * 0.35, 0.0, 1.0)
			var dist2: float = maxf(0.0, 2.0 - 2.0 * cs)
			si_row[j] = cs
			(sim_mat[j] as Array)[i] = cs
			di_row[j] = dist2
			(d2_mat[j] as Array)[i] = dist2

	# 4. Unsupervised Spectral Clustering: Classical MDS 2D Embedding FIRST, then K-Means++ in 2D Semantic Space!
	# Projecting into the top-2 double-centered Gram eigenvectors first eliminates high-dimensional sparse-text
	# hubness and produces genuinely balanced, spatially coherent unsupervised topic neighborhoods!
	var k_clusters: int
	if target_k > 0:
		k_clusters = clampi(target_k, 1, mini(12, n))
	else:
		k_clusters = clampi(int(round(sqrt(float(n) / 2.2))), 1, mini(6, n))
		if n >= 6 and k_clusters < 3:
			k_clusters = 3
	var rng := RandomNumberGenerator.new()
	if run_seed != 0:
		rng.seed = run_seed
	else:
		rng.randomize()

	var mds_pack: Dictionary = _classical_mds_2d_3d(d2_mat, rng)
	var raw_pts: Array = mds_pack["pts2"]
	var raw_pts3: Array = mds_pack["pts3"]
	var assign: PackedInt32Array = _kmeans_2d(raw_pts, k_clusters, rng)
	var coords: Array = _polish_mds_layout(raw_pts, assign, k_clusters)
	var coords3: Array = _polish_mds_layout_3d(raw_pts3, assign, k_clusters)

	# 6. Auto-discover emergent topic keyword labels for each cluster from TF-IDF weights!
	var clusters: Array = []
	var cluster_members: Dictionary = {}
	for i in n:
		var cid: int = assign[i]
		if not cluster_members.has(cid):
			cluster_members[cid] = []
		(cluster_members[cid] as Array).append(i)

	var active_cids: Array = cluster_members.keys()
	active_cids.sort()
	var remap: Dictionary = {}
	for new_idx in active_cids.size():
		var old_cid: int = int(active_cids[new_idx])
		remap[old_cid] = new_idx
		var idxs: Array = cluster_members[old_cid]
		var term_scores: Dictionary = {}
		var cx: float = 0.0
		var cy: float = 0.0
		var cx3: float = 0.0
		var cy3: float = 0.0
		var cz3: float = 0.0
		var corr_n: int = 0
		for mi_v in idxs:
			var mi: int = int(mi_v)
			var pt: Vector2 = coords[mi]
			var pt3: Vector3 = coords3[mi]
			cx += pt.x
			cy += pt.y
			cx3 += pt3.x
			cy3 += pt3.y
			cz3 += pt3.z
			if bool((records[mi] as Dictionary).get("was_correct", false)):
				corr_n += 1
			var v: Dictionary = vecs[mi]
			for tk in v.keys():
				var tstr: String = str(tk)
				if tstr.contains(" ") or not _is_alpha_word(tstr):
					continue # prefer crisp alphabetic topic keywords for cluster pills
				term_scores[tstr] = float(term_scores.get(tstr, 0.0)) + float(v[tk])
		var inv_sz: float = 1.0 / maxf(1.0, float(idxs.size()))
		cx *= inv_sz
		cy *= inv_sz
		cx3 *= inv_sz
		cy3 *= inv_sz
		cz3 *= inv_sz
		var top_words: Array = _top_terms(term_scores, 3)
		var label_s: String = " · ".join(PackedStringArray(top_words)) if not top_words.is_empty() else ("Topic %d" % (new_idx + 1))
		# Compute 2D & 3D cluster visual radii around centroid
		var rad: float = 0.08
		var rx3: float = 0.08
		var ry3: float = 0.08
		var rz3: float = 0.08
		for mi_v in idxs:
			var mi: int = int(mi_v)
			var pt: Vector2 = coords[mi]
			var pt3: Vector3 = coords3[mi]
			rad = maxf(rad, pt.distance_to(Vector2(cx, cy)) + 0.045)
			rx3 = maxf(rx3, absf(pt3.x - cx3) + 0.04)
			ry3 = maxf(ry3, absf(pt3.y - cy3) + 0.04)
			rz3 = maxf(rz3, absf(pt3.z - cz3) + 0.04)
		clusters.append({
			"id": new_idx,
			"label": label_s,
			"keywords": top_words,
			"cx": cx,
			"cy": cy,
			"cx3": cx3,
			"cy3": cy3,
			"cz3": cz3,
			"rx3": minf(rx3, 0.42),
			"ry3": minf(ry3, 0.42),
			"rz3": minf(rz3, 0.42),
			"radius": minf(rad, 0.42),
			"count": idxs.size(),
			"correct": corr_n,
		})

	# 7. Package final nodes & trained IDs
	var nodes: Array = []
	var trained_ids: Array = []
	for i in n:
		var rec: Dictionary = records[i]
		var pt: Vector2 = coords[i]
		var pt3: Vector3 = coords3[i]
		var cid: int = int(remap.get(assign[i], 0))
		var qid: String = str(rec.get("id", ""))
		trained_ids.append(qid)
		nodes.append({
			"id": qid,
			"x": pt.x,
			"y": pt.y,
			"x3": pt3.x,
			"y3": pt3.y,
			"z3": pt3.z,
			"cluster": cid,
			"question": str(rec.get("question", "")),
			"answer": str(rec.get("answer", "")),
			"last_answer": str(rec.get("last_answer", "")),
			"was_correct": bool(rec.get("was_correct", false)),
			"answered_date": str(rec.get("answered_date", "")),
		})

	return {
		"nodes": nodes,
		"clusters": clusters,
		"trained_ids": trained_ids,
		"trained_at": now_str,
		"count": n,
	}


# ==============================================================================
# INTERNAL MATH & NLP HELPERS
# ==============================================================================

static func _tokenize(s: String) -> Array:
	var clean := ""
	var low := s.to_lower()
	for i in low.length():
		var code := low.unicode_at(i)
		if (code >= 97 and code <= 122) or (code >= 48 and code <= 57):
			clean += low[i]
		else:
			clean += " "
	var raw_words := clean.split(" ", false)
	var unigrams: Array = []
	for w in raw_words:
		if w.length() < 3 or STOPWORDS.has(w):
			continue
		# Lightweight plural/gerund normalization for cleaner unsupervised grouping
		var stem := w
		if stem.length() > 5 and stem.ends_with("ies"):
			stem = stem.substr(0, stem.length() - 3) + "y"
		elif stem.length() > 5 and stem.ends_with("ing"):
			stem = stem.substr(0, stem.length() - 3)
		elif stem.length() > 4 and stem.ends_with("es") and not stem.ends_with("ses"):
			stem = stem.substr(0, stem.length() - 2)
		elif stem.length() > 4 and stem.ends_with("s") and not stem.ends_with("ss"):
			stem = stem.substr(0, stem.length() - 1)
		if not STOPWORDS.has(stem) and stem.length() >= 3:
			unigrams.append(stem)
	var out: Array = unigrams.duplicate()
	# Add adjacent bigrams so phrases like "world war", "solar system", "human body" pull tightly together!
	for i in range(unigrams.size() - 1):
		out.append(str(unigrams[i]) + " " + str(unigrams[i + 1]))
	return out


static func _cosine_sparse(a: Dictionary, b: Dictionary) -> float:
	if a.is_empty() or b.is_empty():
		return 0.0
	var small := a if a.size() <= b.size() else b
	var large := b if a.size() <= b.size() else a
	var dot: float = 0.0
	for k in small.keys():
		if large.has(k):
			dot += float(small[k]) * float(large[k])
	return clampf(dot, 0.0, 1.0)


static func _char_trigram_sim(a: String, b: String) -> float:
	var la := a.to_lower()
	var lb := b.to_lower()
	if la.length() < 4 or lb.length() < 4:
		return 0.0
	var sa: Dictionary = {}
	for i in range(0, mini(la.length() - 3, 64), 2):
		sa[la.substr(i, 4)] = true
	var inter: int = 0
	var sb_n: int = 0
	var seen_b: Dictionary = {}
	for i in range(0, mini(lb.length() - 3, 64), 2):
		var g := lb.substr(i, 4)
		if seen_b.has(g):
			continue
		seen_b[g] = true
		sb_n += 1
		if sa.has(g):
			inter += 1
	var uni: int = sa.size() + sb_n - inter
	return float(inter) / float(maxi(1, uni))


static func _is_alpha_word(s: String) -> bool:
	if s.length() < 3:
		return false
	for i in s.length():
		var code := s.unicode_at(i)
		if code < 97 or code > 122:
			return false
	return true


static func _kmeans_2d(pts: Array, k: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var n: int = pts.size()
	var assign := PackedInt32Array()
	assign.resize(n)
	if k <= 1 or n <= 1:
		for i in n:
			assign[i] = 0
		return assign

	# K-Means++ initialization in Euclidean 2D spectral space
	var centroids: Array = []
	centroids.append(pts[rng.randi() % n] as Vector2)
	for _c in range(1, k):
		var weights := PackedFloat32Array()
		weights.resize(n)
		var sum_w: float = 0.0
		for i in n:
			var p: Vector2 = pts[i]
			var best_d2: float = INF
			for cent_v in centroids:
				best_d2 = minf(best_d2, p.distance_squared_to(cent_v as Vector2))
			weights[i] = maxf(1e-6, best_d2)
			sum_w += weights[i]
		var pick_v := rng.randf() * sum_w
		var acc_v: float = 0.0
		var chosen: int = n - 1
		for i in n:
			acc_v += weights[i]
			if acc_v >= pick_v:
				chosen = i
				break
		centroids.append(pts[chosen] as Vector2)

	# 20 Lloyd refinement iterations in 2D spectral space
	for _it in 20:
		var changed := false
		for i in n:
			var p: Vector2 = pts[i]
			var best_c: int = 0
			var best_d2: float = INF
			for ci in centroids.size():
				var d2 := p.distance_squared_to(centroids[ci] as Vector2)
				if d2 < best_d2:
					best_d2 = d2
					best_c = ci
			if assign[i] != best_c:
				assign[i] = best_c
				changed = true
		if not changed and _it > 1:
			break
		var counts := PackedInt32Array()
		counts.resize(k)
		var sums: Array = []
		for _ci in k:
			sums.append(Vector2.ZERO)
		for i in n:
			var cid: int = assign[i]
			counts[cid] += 1
			sums[cid] = (sums[cid] as Vector2) + (pts[i] as Vector2)
		for ci in k:
			if counts[ci] == 0:
				centroids[ci] = pts[rng.randi() % n] as Vector2
			else:
				centroids[ci] = (sums[ci] as Vector2) / float(counts[ci])
	return assign


static func _classical_mds_2d_3d(d2_mat: Array, rng: RandomNumberGenerator) -> Dictionary:
	var n: int = d2_mat.size()
	if n == 1:
		return {"pts2": [Vector2(0.5, 0.5)], "pts3": [Vector3(0.5, 0.5, 0.5)]}
	if n == 2:
		return {"pts2": [Vector2(0.32, 0.5), Vector2(0.68, 0.5)], "pts3": [Vector3(0.32, 0.5, 0.42), Vector3(0.68, 0.5, 0.58)]}

	# Double-centered Gram matrix B = -0.5 * J * D^2 * J
	var row_means := PackedFloat32Array()
	row_means.resize(n)
	var grand_mean: float = 0.0
	for i in n:
		var s: float = 0.0
		var dr: Array = d2_mat[i]
		for j in n:
			s += float(dr[j])
		row_means[i] = s / float(n)
		grand_mean += row_means[i]
	grand_mean /= float(n)

	var b_mat: Array = []
	for i in n:
		var brow := PackedFloat32Array()
		brow.resize(n)
		var dr: Array = d2_mat[i]
		for j in n:
			brow[j] = -0.5 * (float(dr[j]) - row_means[i] - row_means[j] + grand_mean)
		b_mat.append(brow)

	# Power iteration for top 3 orthogonal eigenvectors (genuine 2D + 3D Classical MDS!)
	var v1 := _power_eigvec(b_mat, [], rng)
	var v2 := _power_eigvec(b_mat, [v1], rng)
	var v3 := _power_eigvec(b_mat, [v1, v2], rng)
	var s1 := sqrt(maxf(0.001, _rayleigh(b_mat, v1)))
	var s2 := sqrt(maxf(0.001, _rayleigh(b_mat, v2)))
	var s3 := sqrt(maxf(0.001, _rayleigh(b_mat, v3)))

	var pts2: Array = []
	var pts3: Array = []
	for i in n:
		pts2.append(Vector2(v1[i] * s1, v2[i] * s2))
		pts3.append(Vector3(v1[i] * s1, v2[i] * s2, v3[i] * s3))
	_normalize_pts(pts2)
	_normalize_pts3(pts3)
	return {"pts2": pts2, "pts3": pts3}


static func _polish_mds_layout_3d(raw_pts3: Array, assign: PackedInt32Array, k_clusters: int) -> Array:
	var n: int = raw_pts3.size()
	var pts: Array = []
	for p_v in raw_pts3:
		pts.append(p_v as Vector3)
	if n <= 2:
		return pts
	var counts := PackedInt32Array()
	counts.resize(k_clusters)
	var cents: Array = []
	for _c in k_clusters:
		cents.append(Vector3.ZERO)
	for i in n:
		var cid: int = assign[i]
		counts[cid] += 1
		cents[cid] = (cents[cid] as Vector3) + (pts[i] as Vector3)
	for ci in k_clusters:
		if counts[ci] > 0:
			cents[ci] = (cents[ci] as Vector3) / float(counts[ci])
	for i in n:
		var cid: int = assign[i]
		pts[i] = (pts[i] as Vector3).lerp(cents[cid] as Vector3, 0.16)
	_normalize_pts3(pts)
	return pts


static func _polish_mds_layout(raw_pts: Array, assign: PackedInt32Array, k_clusters: int) -> Array:
	var n: int = raw_pts.size()
	var pts: Array = []
	for p_v in raw_pts:
		pts.append(p_v as Vector2)
	if n <= 2:
		return pts

	# Compute each spectral cluster centroid and apply a subtle 14% visual cohesion pull
	var counts := PackedInt32Array()
	counts.resize(k_clusters)
	var cents: Array = []
	for _c in k_clusters:
		cents.append(Vector2.ZERO)
	for i in n:
		var cid: int = assign[i]
		counts[cid] += 1
		cents[cid] = (cents[cid] as Vector2) + (pts[i] as Vector2)
	for ci in k_clusters:
		if counts[ci] > 0:
			cents[ci] = (cents[ci] as Vector2) / float(counts[ci])
	for i in n:
		var cid: int = assign[i]
		pts[i] = (pts[i] as Vector2).lerp(cents[cid] as Vector2, 0.14)

	# Gentle anti-overlap relaxation so every single dot is cleanly hoverable & legible!
	var min_d := clampf(0.082 - float(n) * 0.0005, 0.028, 0.070)
	for _step in 16:
		for i in n:
			for j in range(i + 1, n):
				var pi: Vector2 = pts[i]
				var pj: Vector2 = pts[j]
				var diff := pj - pi
				var dist := diff.length()
				if dist < min_d:
					var push_dir := (diff / dist) if dist > 0.0001 else Vector2.from_angle(float(i * 17 + j * 31))
					var push := push_dir * ((min_d - dist) * 0.45)
					pts[i] = pi - push
					pts[j] = pj + push
	_normalize_pts(pts)
	return pts


static func _power_eigvec(mat: Array, ortho_list: Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var n: int = mat.size()
	var v := PackedFloat32Array()
	v.resize(n)
	for i in n:
		v[i] = rng.randf_range(-1.0, 1.0)
	v = _norm_vec(v)
	var nxt := PackedFloat32Array()
	nxt.resize(n)
	for _it in 28:
		for i in n:
			var row: PackedFloat32Array = mat[i]
			var s: float = 0.0
			for j in n:
				s += row[j] * v[j]
			nxt[i] = s
		for ov_v in ortho_list:
			var ov: PackedFloat32Array = ov_v
			if ov.size() == n:
				var dot: float = 0.0
				for i in n:
					dot += nxt[i] * ov[i]
				for i in n:
					nxt[i] -= dot * ov[i]
		# Keep zero-mean
		var mean: float = 0.0
		for i in n:
			mean += nxt[i]
		mean /= float(n)
		for i in n:
			nxt[i] -= mean
		nxt = _norm_vec(nxt)
		for i in n:
			v[i] = nxt[i]
	return v


static func _rayleigh(mat: Array, v: PackedFloat32Array) -> float:
	var n: int = mat.size()
	var s: float = 0.0
	for i in n:
		var row: PackedFloat32Array = mat[i]
		var rs: float = 0.0
		for j in n:
			rs += row[j] * v[j]
		s += v[i] * rs
	return s


static func _norm_vec(v: PackedFloat32Array) -> PackedFloat32Array:
	var n2: float = 0.0
	for x in v:
		n2 += x * x
	var inv := 1.0 / sqrt(maxf(1e-9, n2))
	var out := PackedFloat32Array()
	out.resize(v.size())
	for i in v.size():
		out[i] = v[i] * inv
	return out


static func _normalize_pts(pts: Array) -> void:
	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF
	for p_v in pts:
		var p: Vector2 = p_v
		min_x = minf(min_x, p.x)
		max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var rx := maxf(0.001, max_x - min_x)
	var ry := maxf(0.001, max_y - min_y)
	for i in pts.size():
		var p: Vector2 = pts[i]
		pts[i] = Vector2(
			0.10 + ((p.x - min_x) / rx) * 0.80,
			0.14 + ((p.y - min_y) / ry) * 0.72
		)


static func _normalize_pts3(pts: Array) -> void:
	var min_x := INF; var max_x := -INF
	var min_y := INF; var max_y := -INF
	var min_z := INF; var max_z := -INF
	for p_v in pts:
		var p: Vector3 = p_v
		min_x = minf(min_x, p.x); max_x = maxf(max_x, p.x)
		min_y = minf(min_y, p.y); max_y = maxf(max_y, p.y)
		min_z = minf(min_z, p.z); max_z = maxf(max_z, p.z)
	var rx := maxf(0.001, max_x - min_x)
	var ry := maxf(0.001, max_y - min_y)
	var rz := maxf(0.001, max_z - min_z)
	for i in pts.size():
		var p: Vector3 = pts[i]
		pts[i] = Vector3(
			0.10 + ((p.x - min_x) / rx) * 0.80,
			0.10 + ((p.y - min_y) / ry) * 0.80,
			0.10 + ((p.z - min_z) / rz) * 0.80
		)


static func _top_terms(scores: Dictionary, take_n: int) -> Array:
	var pairs: Array = []
	for k in scores.keys():
		pairs.append({"w": str(k), "s": float(scores[k])})
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) > float(b["s"]))
	var out: Array = []
	for i in mini(take_n, pairs.size()):
		out.append(str((pairs[i] as Dictionary)["w"]))
	return out
