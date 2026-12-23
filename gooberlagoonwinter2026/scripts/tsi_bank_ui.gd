extends Control
## TRIVIA SURVIVAL ISLAND — Minimal 2-Panel Pastel Question Bank + UL NLP Topic Map!
## Strictly a read-only record of how matches went:
##   - Clean scrollable question list on the left
##   - Calm pastel card on the right popping up the 4 choices as you scroll
##   - Double-click a question to reveal/hide the correct answer (no answering here!)
##   - "UL of Answered questions" tab: unstructured TF-IDF + 2D MDS + K-Means++ NLP topic
##     cluster map with date filter, proportion-on-graph readout, "Run New Clustering",
##     and an optional non-destructive 30-answer Sample Preview toggle.

signal closed
signal hints_changed

const UI := preload("res://scripts/ui_kit.gd")
const P := preload("res://scripts/tsi_pastel_theme.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")
const UL := preload("res://scripts/tsi_ul_engine.gd")

const BACK_RECT := Rect2(56.0, 26.0, 134.0, 44.0)
const TAB_RECTS := [
	Rect2(56.0, 92.0, 146.0, 44.0),   # All
	Rect2(212.0, 92.0, 198.0, 44.0),  # Unanswered
	Rect2(420.0, 92.0, 168.0, 44.0),  # Answered
	Rect2(598.0, 92.0, 274.0, 44.0),  # UL of Answered questions
]
const SEARCH_RECT := Rect2(1070.0, 92.0, 474.0, 44.0)
const CLEAR_RECT := Rect2(1504.0, 96.0, 36.0, 36.0)

# Clean 2-panel reader geometry (All / Unanswered / Answered)
const LEFT_PANEL := Rect2(56.0, 154.0, 844.0, 668.0)
const SCROLL_TRACK := Rect2(908.0, 154.0, 10.0, 668.0)
const RIGHT_PANEL := Rect2(936.0, 154.0, 608.0, 668.0)

# UL of Answered questions geometry (Global 3,010-Question Atlas + Discovery Fog + Show All Toggle!)
const UL_BAR_RECT := Rect2(56.0, 152.0, 1488.0, 56.0)
const UL_DATE_RECT := Rect2(70.0, 160.0, 224.0, 40.0)
const UL_PROP_RECT := Rect2(304.0, 160.0, 344.0, 40.0)
const UL_SHOWALL_RECT := Rect2(660.0, 160.0, 232.0, 40.0)
const UL_SAMPLE_RECT := Rect2(902.0, 160.0, 198.0, 40.0)
const UL_RUN_RECT := Rect2(1110.0, 160.0, 246.0, 40.0)
const UL_ZOOM_RECT := Rect2(1366.0, 160.0, 164.0, 40.0)
const UL_GRAPH_RECT := Rect2(56.0, 222.0, 1488.0, 600.0)
const UL_PLOT_RECT := Rect2(68.0, 234.0, 1464.0, 540.0)

const ROW_H := 64.0

var bank = null                       # TsiQuestionBank (shared or owned)
var active_tab: String = "all"        # "all" | "unanswered" | "answered" | "ul"
var search_text: String = ""
var search_focused: bool = false

var _items: Array = []                # filtered raw question dicts
var _prepared_cache: Dictionary = {}  # qid -> deterministic 4-choice prepared dict
var _revealed: Dictionary = {}        # qid -> true (toggled ONLY by double-click!)
var _stats: Dictionary = {}

var scroll_y: float = 0.0
var _scroll_target: float = 0.0
var _sel_idx: int = 0                 # currently popped-up question on the right card!
var _hover_row: int = -1
var _hover_ctrl: String = ""
var _dragging_scroll: bool = false
var _drag_offset: float = 0.0
var _last_click_qid: String = ""
var _last_click_ms: int = 0
var _list_clip: Control               # hardware-clipped viewport for the left list
var _ul_clip: Control                 # hardware-clipped viewport for zoomed/panned 3,010-dot NLP atlas

# UL NLP state (Global 3,010-Question Atlas by default + Show All toggle + optional session-only re-cluster!)
var ul_show_all: bool = false         # Toggle: reveal ALL 3,010 pre-clustered questions immediately for inspection!
var ul_session_only: bool = false     # False = Global 3,010 Atlas (default); True = Session-only live re-clustering
var ul_sample_mode: bool = false
var ul_date_idx: int = 0              # 0 = "All Days (Ever)", 1..N = specific YYYY-MM-DD
var _ul_dates: Array = ["All Days (Ever)"]
var _ul_real_snap: Dictionary = {}    # persisted snapshot from session-only re-clustering
var _ul_sample_snap: Dictionary = {}  # ephemeral snapshot for 30-answer sample session re-clustering
var _ul_sample_records: Array = []
var _ul_sample_by_id: Dictionary = {}
var _atlas_q_by_id: Dictionary = {}   # qid -> raw question dict for O(1) hover inspection
var _atlas_hulls: Array = []          # cached PackedVector2Array per cluster in normalized [0..1]
var _ul_hover_id: String = ""         # hovered qid on Global Atlas
var _ul_pinned_id: String = ""        # pinned qid on Global Atlas
var _ul_hover_cluster: int = -1       # hovered continent label pill
var _ul_hover_node: int = -1          # hovered index in session-only mode
var _ul_pinned_node: int = -1
var _ul_run_count: int = 1
var _ul_flash_t: float = -100.0
var _ul_zoom: float = 1.0
var _ul_pan: Vector2 = Vector2.ZERO   # pan offset in design-space pixels around UL_PLOT_RECT center
var _ul_dragging: bool = false
var _ul_drag_start: Vector2 = Vector2.ZERO
var _ul_pan_start: Vector2 = Vector2.ZERO
var _ul_drag_moved: bool = false
var _ul_label_rects: Array = []       # clickable continent label pill rects (in design coords)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_list_clip = Control.new()
	_list_clip.clip_contents = true
	_list_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_clip.draw.connect(_draw_left_rows_clipped)
	add_child(_list_clip)
	_ul_clip = Control.new()
	_ul_clip.clip_contents = true
	_ul_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ul_clip.draw.connect(_draw_ul_atlas_clipped)
	add_child(_ul_clip)


func bind_bank(shared_bank) -> void:
	bank = shared_bank


func _ensure_bank() -> void:
	if bank == null:
		bank = BANK_CLS.new()


func open() -> void:
	_ensure_bank()
	bank.load_seen()
	visible = true
	search_focused = false
	_dragging_scroll = false
	_ul_dragging = false
	_ul_hover_node = -1
	_ul_pinned_node = -1
	_ul_hover_id = ""
	_ul_pinned_id = ""
	_ul_hover_cluster = -1
	_ul_zoom = 1.0
	_ul_pan = Vector2.ZERO
	_ul_real_snap = UL.load_snapshot()
	_ensure_atlas_cache()
	_rebuild_list(true)
	_refresh_ul_dates()
	hints_changed.emit()
	queue_redraw()
	_ul_clip.queue_redraw()


func _ensure_atlas_cache() -> void:
	if not _atlas_q_by_id.is_empty():
		return
	for q_v in BANK_CLS.all_questions():
		var qd: Dictionary = q_v
		_atlas_q_by_id[str(qd.get("id", ""))] = qd
	_atlas_hulls.clear()
	var atlas: Dictionary = BANK_CLS.ul_atlas()
	for cl_v in (atlas.get("clusters", []) as Array):
		var cl: Dictionary = cl_v
		var poly := PackedVector2Array()
		for pt_v in (cl.get("hull", []) as Array):
			var pt: Array = pt_v
			if pt.size() >= 2:
				poly.append(Vector2(float(pt[0]), float(pt[1])))
		_atlas_hulls.append(poly)


func close() -> void:
	search_focused = false
	_dragging_scroll = false
	visible = false
	UI.play_ui("back")
	closed.emit()


func hints() -> Array:
	if search_focused:
		return [["confirm", "Done typing"], ["cancel", "Stop search"]]
	if active_tab == "ul":
		return [["nav", "Switch tabs / dates"], ["confirm", "Toggle Show All (3,010)"], ["cancel", "Back"]]
	return [["nav", "Scroll questions"], ["confirm", "Reveal / hide answer"], ["cancel", "Back"]]


# ------------------------------------------------------------------ data helpers

func _get_prepared(raw: Dictionary) -> Dictionary:
	var qid: String = str(raw.get("id", ""))
	if _prepared_cache.has(qid):
		return _prepared_cache[qid] as Dictionary
	var seed_v: int = abs(qid.hash()) + 1337
	if seed_v == 0:
		seed_v = 4242
	var prep: Dictionary = bank.prepare_question(raw, seed_v)
	_prepared_cache[qid] = prep
	return prep


func _rebuild_list(reset_scroll: bool = false) -> void:
	_ensure_bank()
	_stats = bank.stats()
	var all_qs: Array = BANK_CLS.all_questions()
	var needle: String = search_text.strip_edges().to_lower()
	_items.clear()
	if active_tab != "ul":
		for q in all_qs:
			var qd: Dictionary = q
			var qid: String = str(qd.get("id", ""))
			var ans_done: bool = bank.is_answered(qid)
			if active_tab == "answered" and not ans_done:
				continue
			if active_tab == "unanswered" and ans_done:
				continue
			if needle != "":
				var hay: String = (str(qd.get("question", "")) + " " + str(qd.get("source_date", ""))).to_lower()
				if not hay.contains(needle):
					continue
			_items.append(qd)
	if reset_scroll:
		scroll_y = 0.0
		_scroll_target = 0.0
		_sel_idx = 0 if not _items.is_empty() else -1
	else:
		_sel_idx = clampi(_sel_idx, 0, maxi(0, _items.size() - 1)) if not _items.is_empty() else -1
		_clamp_scroll()
	queue_redraw()
	_list_clip.queue_redraw()


func _active_ul_records() -> Array:
	if ul_sample_mode:
		if _ul_sample_records.is_empty():
			_ul_sample_records = UL.build_sample_records(BANK_CLS.all_questions())
			_ul_sample_by_id.clear()
			for sr_v in _ul_sample_records:
				var sr: Dictionary = sr_v
				_ul_sample_by_id[str(sr.get("id", ""))] = sr
		return _ul_sample_records
	return UL.collect_answered_records(bank, BANK_CLS.all_questions())


func _active_answered_lookup() -> Dictionary:
	# Maps qid -> {was_correct, answered_date, last_answer} filtered by active Date pill!
	var want_day: String = str(_ul_dates[ul_date_idx]) if (ul_date_idx > 0 and ul_date_idx < _ul_dates.size()) else ""
	var out: Dictionary = {}
	var recs: Array = _active_ul_records()
	for r_v in recs:
		var r: Dictionary = r_v
		var dt: String = str(r.get("answered_date", ""))
		if want_day != "" and dt != want_day:
			continue
		out[str(r.get("id", ""))] = r
	return out


func _active_ul_snap() -> Dictionary:
	return _ul_sample_snap if ul_sample_mode else _ul_real_snap


func _refresh_ul_dates() -> void:
	var recs: Array = _active_ul_records()
	var dset: Dictionary = {}
	for r_v in recs:
		var dt: String = str((r_v as Dictionary).get("answered_date", ""))
		if dt != "":
			dset[dt] = true
	var sorted_days: Array = dset.keys()
	sorted_days.sort()
	sorted_days.reverse() # Most recent day first!
	var prev_val: String = str(_ul_dates[ul_date_idx]) if ul_date_idx < _ul_dates.size() else "All Days (Ever)"
	_ul_dates = ["All Days (Ever)"]
	for d in sorted_days:
		_ul_dates.append(str(d))
	var found := _ul_dates.find(prev_val)
	ul_date_idx = found if found >= 0 else 0


func toggle_show_all() -> void:
	ul_show_all = not ul_show_all
	if ul_show_all:
		ul_session_only = false
	_ul_hover_id = ""
	_ul_pinned_id = ""
	UI.play_ui("open" if ul_show_all else "move")
	queue_redraw()
	_ul_clip.queue_redraw()


func reset_ul_view() -> void:
	_ul_zoom = 1.0
	_ul_pan = Vector2.ZERO
	_ul_hover_id = ""
	_ul_pinned_id = ""
	UI.play_ui("move")
	queue_redraw()
	_ul_clip.queue_redraw()


func zoom_to_cluster(cid: int) -> void:
	var atlas: Dictionary = BANK_CLS.ul_atlas()
	var clusters: Array = atlas.get("clusters", [])
	if cid < 0 or cid >= clusters.size():
		return
	var cl: Dictionary = clusters[cid]
	var nx: float = float(cl.get("cx", 0.5))
	var ny: float = float(cl.get("cy", 0.5))
	_ul_zoom = 2.6
	var center := UL_PLOT_RECT.get_center()
	var base_pt := Vector2(UL_PLOT_RECT.position.x + nx * UL_PLOT_RECT.size.x, UL_PLOT_RECT.position.y + ny * UL_PLOT_RECT.size.y)
	_ul_pan = (center - base_pt) * _ul_zoom
	_clamp_ul_pan()
	UI.play_ui("open")
	queue_redraw()
	_ul_clip.queue_redraw()


func _clamp_ul_pan() -> void:
	var max_px: float = UL_PLOT_RECT.size.x * 0.5 * maxf(0.0, _ul_zoom - 1.0) + 40.0
	var max_py: float = UL_PLOT_RECT.size.y * 0.5 * maxf(0.0, _ul_zoom - 1.0) + 30.0
	if _ul_zoom <= 1.01:
		_ul_pan = Vector2.ZERO
	else:
		_ul_pan.x = clampf(_ul_pan.x, -max_px, max_px)
		_ul_pan.y = clampf(_ul_pan.y, -max_py, max_py)


func run_new_clustering() -> void:
	var recs: Array = _active_ul_records()
	if recs.is_empty():
		ul_session_only = false
		_ul_flash_t = Game.now()
		reset_ul_view()
		return
	ul_session_only = true
	_ul_run_count += 1
	var snap: Dictionary = UL.analyze(recs, _ul_run_count * 7919 + recs.size() * 31)
	if ul_sample_mode:
		_ul_sample_snap = snap
	else:
		_ul_real_snap = snap
		UL.save_snapshot(snap)
	_ul_hover_node = -1
	_ul_pinned_node = -1
	_ul_hover_id = ""
	_ul_pinned_id = ""
	_ul_flash_t = Game.now()
	_refresh_ul_dates()
	UI.play_ui("confirm")
	queue_redraw()
	_ul_clip.queue_redraw()


func toggle_sample_preview() -> void:
	ul_sample_mode = not ul_sample_mode
	_ul_hover_node = -1
	_ul_pinned_node = -1
	_ul_hover_id = ""
	_ul_pinned_id = ""
	_refresh_ul_dates()
	if ul_sample_mode and ul_session_only and _ul_sample_snap.is_empty():
		run_new_clustering()
	else:
		UI.play_ui("move")
		queue_redraw()
		_ul_clip.queue_redraw()


func set_tab(tab_name: String) -> void:
	if active_tab == tab_name:
		return
	active_tab = tab_name
	search_focused = false
	_ul_dragging = false
	UI.play_ui("move")
	if active_tab == "ul":
		_ensure_atlas_cache()
		_refresh_ul_dates()
	else:
		_rebuild_list(true)
	hints_changed.emit()
	queue_redraw()
	_ul_clip.queue_redraw()


func toggle_reveal_idx(idx: int) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var qid: String = str((_items[idx] as Dictionary).get("id", ""))
	if qid == "":
		return
	if _revealed.has(qid):
		_revealed.erase(qid)
		UI.play_ui("back")
	else:
		_revealed[qid] = true
		UI.play_ui("open")
	queue_redraw()
	_list_clip.queue_redraw()


func _max_scroll() -> float:
	return maxf(0.0, float(_items.size()) * ROW_H + 16.0 - LEFT_PANEL.size.y)


func _clamp_scroll() -> void:
	var ms: float = _max_scroll()
	scroll_y = clampf(scroll_y, 0.0, ms)
	_scroll_target = clampf(_scroll_target, 0.0, ms)


func _ensure_row_visible(idx: int) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var top: float = float(idx) * ROW_H + 6.0
	var bot: float = top + ROW_H + 10.0
	if top < _scroll_target:
		_scroll_target = top
	elif bot > _scroll_target + LEFT_PANEL.size.y:
		_scroll_target = bot - LEFT_PANEL.size.y
	_clamp_scroll()


## Keep the right-hand preview card synced to the currently scrolled window when wheel-scrolling!
func _sync_preview_to_scroll() -> void:
	if _items.is_empty():
		_sel_idx = -1
		return
	var first_vis: int = clampi(int(floorf((_scroll_target + 16.0) / ROW_H)), 0, _items.size() - 1)
	var last_vis: int = clampi(int(floorf((_scroll_target + LEFT_PANEL.size.y - 24.0) / ROW_H)), 0, _items.size() - 1)
	if _sel_idx < first_vis or _sel_idx > last_vis:
		_sel_idx = first_vis


# ------------------------------------------------------------------ gamepad / keyboard nav

func nav(a: String) -> void:
	if search_focused:
		return
	var tabs := ["all", "unanswered", "answered", "ul"]
	if active_tab == "ul":
		match a:
			"nav_left":
				set_tab(tabs[posmod(tabs.find(active_tab) - 1, tabs.size())])
			"nav_right":
				set_tab(tabs[posmod(tabs.find(active_tab) + 1, tabs.size())])
			"nav_up":
				if _ul_dates.size() > 1:
					ul_date_idx = posmod(ul_date_idx - 1, _ul_dates.size())
					UI.play_ui("move")
					queue_redraw()
			"nav_down":
				if _ul_dates.size() > 1:
					ul_date_idx = posmod(ul_date_idx + 1, _ul_dates.size())
					UI.play_ui("move")
					queue_redraw()
		return
	match a:
		"nav_up":
			if _sel_idx > 0:
				_sel_idx -= 1
				_ensure_row_visible(_sel_idx)
				UI.play_ui("move")
		"nav_down":
			if _sel_idx < _items.size() - 1:
				_sel_idx += 1
				_ensure_row_visible(_sel_idx)
				UI.play_ui("move")
		"nav_left":
			set_tab(tabs[posmod(tabs.find(active_tab) - 1, tabs.size())])
		"nav_right":
			set_tab(tabs[posmod(tabs.find(active_tab) + 1, tabs.size())])
	queue_redraw()
	_list_clip.queue_redraw()


func choose() -> void:
	if search_focused:
		search_focused = false
		hints_changed.emit()
		queue_redraw()
		return
	if active_tab == "ul":
		toggle_show_all()
		return
	if _sel_idx >= 0 and _sel_idx < _items.size():
		toggle_reveal_idx(_sel_idx)


func cancel() -> void:
	if search_focused:
		search_focused = false
		hints_changed.emit()
		queue_redraw()
		return
	close()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not (e is InputEventKey) or not e.pressed:
		return
	var k := e as InputEventKey
	if not search_focused:
		if k.keycode == KEY_SLASH and active_tab != "ul":
			search_focused = true
			get_viewport().set_input_as_handled()
			hints_changed.emit()
			queue_redraw()
			return
		if active_tab != "ul":
			if k.keycode == KEY_PAGEDOWN:
				_scroll_target += LEFT_PANEL.size.y * 0.85
				_clamp_scroll()
				_sync_preview_to_scroll()
				get_viewport().set_input_as_handled()
				return
			if k.keycode == KEY_PAGEUP:
				_scroll_target -= LEFT_PANEL.size.y * 0.85
				_clamp_scroll()
				_sync_preview_to_scroll()
				get_viewport().set_input_as_handled()
				return
		return
	for a in Game.BUFFERED:
		if k.is_action_pressed(a):
			Game._held[a] = true
	if k.keycode == KEY_ESCAPE or k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		search_focused = false
		get_viewport().set_input_as_handled()
		hints_changed.emit()
		queue_redraw()
		return
	if k.keycode == KEY_BACKSPACE:
		if search_text.length() > 0:
			search_text = search_text.substr(0, search_text.length() - 1)
			_rebuild_list(true)
		get_viewport().set_input_as_handled()
		return
	if k.unicode >= 32 and k.unicode < 127 and search_text.length() < 42:
		search_text += char(k.unicode)
		_rebuild_list(true)
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ mouse + scroll

func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600.0, 900.0) * k) * 0.5)


func _design(p: Vector2) -> Vector2:
	return _fit().affine_inverse() * p


func _thumb_rect() -> Rect2:
	var ms: float = _max_scroll()
	if ms <= 1.0:
		return SCROLL_TRACK
	var total_h: float = maxf(LEFT_PANEL.size.y, float(_items.size()) * ROW_H + 16.0)
	var frac: float = clampf(LEFT_PANEL.size.y / total_h, 0.05, 1.0)
	var th: float = maxf(34.0, SCROLL_TRACK.size.y * frac)
	var ty: float = SCROLL_TRACK.position.y + (scroll_y / ms) * (SCROLL_TRACK.size.y - th)
	return Rect2(SCROLL_TRACK.position.x, ty, SCROLL_TRACK.size.x, th)


func _atlas_pt_design(nx: float, ny: float) -> Vector2:
	var center := UL_PLOT_RECT.get_center()
	var base := Vector2(UL_PLOT_RECT.position.x + nx * UL_PLOT_RECT.size.x, UL_PLOT_RECT.position.y + ny * UL_PLOT_RECT.size.y)
	return center + (base - center) * _ul_zoom + _ul_pan


func _hit_atlas_node(q: Vector2) -> String:
	if not UL_PLOT_RECT.has_point(q):
		return ""
	var atlas: Dictionary = BANK_CLS.ul_atlas()
	var nodes: Array = atlas.get("nodes", [])
	var ans_map: Dictionary = _active_answered_lookup()
	var best_ans_id: String = ""
	var best_ans_d2: float = 16.0 * 16.0
	var best_all_id: String = ""
	var pick_r: float = clampf(9.0 + _ul_zoom * 1.4, 9.0, 15.0)
	var best_all_d2: float = pick_r * pick_r

	for nd_v in nodes:
		var nd: Dictionary = nd_v
		var qid: String = str(nd.get("id", ""))
		var is_ans: bool = ans_map.has(qid)
		if not is_ans and not ul_show_all:
			continue # Unencountered fog-of-war specks stay mysterious until uncovered or Show All is ON!
		var pt := _atlas_pt_design(float(nd.get("x", 0.5)), float(nd.get("y", 0.5)))
		if not UL_PLOT_RECT.has_point(pt):
			continue
		var d2 := q.distance_squared_to(pt)
		if is_ans and d2 < best_ans_d2:
			best_ans_d2 = d2
			best_ans_id = qid
		elif ul_show_all and d2 < best_all_d2:
			best_all_d2 = d2
			best_all_id = qid
	return best_ans_id if best_ans_id != "" else best_all_id


func _hit_atlas_cluster_label(q: Vector2) -> int:
	for i in _ul_label_rects.size():
		var item: Dictionary = _ul_label_rects[i]
		if (item["rect"] as Rect2).has_point(q):
			return int(item["id"])
	return -1


func _ul_visible_nodes() -> Array:
	var snap := _active_ul_snap()
	var all_nodes: Array = snap.get("nodes", [])
	if ul_date_idx == 0 or ul_date_idx >= _ul_dates.size():
		return all_nodes
	var want_day: String = str(_ul_dates[ul_date_idx])
	var out: Array = []
	for nd_v in all_nodes:
		var nd: Dictionary = nd_v
		if str(nd.get("answered_date", "")) == want_day:
			out.append(nd)
	return out


func _ul_node_screen_pos(nd: Dictionary) -> Vector2:
	var pad := Vector2(86.0, 68.0)
	var inner := Rect2(UL_GRAPH_RECT.position + pad, UL_GRAPH_RECT.size - pad * 2.0)
	return Vector2(inner.position.x + float(nd.get("x", 0.5)) * inner.size.x, inner.position.y + float(nd.get("y", 0.5)) * inner.size.y)


func _hit_ul_node(q: Vector2) -> int:
	if not UL_GRAPH_RECT.has_point(q):
		return -1
	var vis := _ul_visible_nodes()
	var best: int = -1
	var best_d2: float = 20.0 * 20.0
	for i in vis.size():
		var p := _ul_node_screen_pos(vis[i] as Dictionary)
		var d2 := q.distance_squared_to(p)
		if d2 < best_d2:
			best_d2 = d2
			best = i
	return best


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var q: Vector2 = _design(e.position)
		if _ul_dragging and active_tab == "ul" and not ul_session_only:
			var delta_p := q - _ul_drag_start
			if delta_p.length() > 4.0:
				_ul_drag_moved = true
			_ul_pan = _ul_pan_start + delta_p
			_clamp_ul_pan()
			queue_redraw()
			_ul_clip.queue_redraw()
			return
		if _dragging_scroll and active_tab != "ul":
			var tr := _thumb_rect()
			var travel: float = maxf(1.0, SCROLL_TRACK.size.y - tr.size.y)
			var u: float = clampf((q.y - _drag_offset - SCROLL_TRACK.position.y) / travel, 0.0, 1.0)
			_scroll_target = u * _max_scroll()
			scroll_y = _scroll_target
			_sync_preview_to_scroll()
			queue_redraw()
			_list_clip.queue_redraw()
			return
		_hover_ctrl = ""
		if BACK_RECT.has_point(q):
			_hover_ctrl = "back"
		else:
			for ti in TAB_RECTS.size():
				if (TAB_RECTS[ti] as Rect2).has_point(q):
					_hover_ctrl = "tab%d" % ti
					break
		if active_tab == "ul":
			if UL_DATE_RECT.has_point(q):
				_hover_ctrl = "ul_date"
			elif UL_SHOWALL_RECT.has_point(q):
				_hover_ctrl = "ul_showall"
			elif UL_SAMPLE_RECT.has_point(q):
				_hover_ctrl = "ul_sample"
			elif UL_RUN_RECT.has_point(q):
				_hover_ctrl = "ul_run"
			elif UL_ZOOM_RECT.has_point(q):
				_hover_ctrl = "ul_zoom"
			if ul_session_only:
				_ul_hover_node = _hit_ul_node(q)
				_ul_hover_id = ""
				_ul_hover_cluster = -1
			else:
				_ul_hover_cluster = _hit_atlas_cluster_label(q)
				_ul_hover_id = "" if _ul_hover_cluster >= 0 else _hit_atlas_node(q)
				_ul_hover_node = -1
			_ul_clip.queue_redraw()
		else:
			if search_text != "" and CLEAR_RECT.has_point(q):
				_hover_ctrl = "clear"
			elif SEARCH_RECT.has_point(q):
				_hover_ctrl = "search"
			if LEFT_PANEL.has_point(q):
				var idx: int = int(floorf((q.y - LEFT_PANEL.position.y + scroll_y - 8.0) / ROW_H))
				if idx >= 0 and idx < _items.size():
					_hover_row = idx
					_sel_idx = idx # Hovering / scrolling pops up the 4 choices on the right cleanly!
				else:
					_hover_row = -1
			else:
				_hover_row = -1
		queue_redraw()
		_list_clip.queue_redraw()

	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		var q: Vector2 = _design(mb.position)
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				var was_drag := _ul_dragging and _ul_drag_moved
				_dragging_scroll = false
				_ul_dragging = false
				_ul_drag_moved = false
				if active_tab == "ul" and not ul_session_only and not was_drag and UL_PLOT_RECT.has_point(q):
					var hc := _hit_atlas_cluster_label(q)
					if hc >= 0:
						zoom_to_cluster(hc)
						return
					var hid := _hit_atlas_node(q)
					_ul_pinned_id = hid if hid != _ul_pinned_id else ""
					queue_redraw()
					_ul_clip.queue_redraw()
			return
		# Mouse-wheel zoom on Global 3,010-Question Atlas!
		if active_tab == "ul" and not ul_session_only and UL_PLOT_RECT.has_point(q) and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var old_z := _ul_zoom
			var factor := 1.25 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8
			_ul_zoom = clampf(_ul_zoom * factor, 1.0, 6.5)
			var center := UL_PLOT_RECT.get_center()
			_ul_pan = (q - center) - ((q - center - _ul_pan) * (_ul_zoom / maxf(0.01, old_z)))
			_clamp_ul_pan()
			queue_redraw()
			_ul_clip.queue_redraw()
			return
		if active_tab == "ul" and not ul_session_only and mb.button_index == MOUSE_BUTTON_RIGHT and UL_PLOT_RECT.has_point(q):
			reset_ul_view()
			return
		if active_tab != "ul" and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_target -= ROW_H * 2.5
			_clamp_scroll()
			_sync_preview_to_scroll()
			queue_redraw()
			_list_clip.queue_redraw()
			return
		if active_tab != "ul" and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_target += ROW_H * 2.5
			_clamp_scroll()
			_sync_preview_to_scroll()
			queue_redraw()
			_list_clip.queue_redraw()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if Game.hud != null:
			Game.hud._title_ok()
		if BACK_RECT.has_point(q):
			close()
			return
		var tab_ids := ["all", "unanswered", "answered", "ul"]
		for ti in TAB_RECTS.size():
			if (TAB_RECTS[ti] as Rect2).has_point(q):
				set_tab(tab_ids[ti])
				return

		if active_tab == "ul":
			if UL_DATE_RECT.has_point(q):
				if _ul_dates.size() > 1:
					ul_date_idx = (ul_date_idx + 1) % _ul_dates.size()
					_ul_hover_node = -1
					_ul_pinned_node = -1
					_ul_hover_id = ""
					_ul_pinned_id = ""
					UI.play_ui("move")
					queue_redraw()
					_ul_clip.queue_redraw()
				return
			if UL_SHOWALL_RECT.has_point(q):
				toggle_show_all()
				return
			if UL_SAMPLE_RECT.has_point(q):
				toggle_sample_preview()
				return
			if UL_RUN_RECT.has_point(q):
				if ul_session_only:
					ul_session_only = false
					UI.play_ui("move")
					queue_redraw()
					_ul_clip.queue_redraw()
				else:
					run_new_clustering()
				return
			if UL_ZOOM_RECT.has_point(q):
				reset_ul_view()
				return
			if ul_session_only:
				var hn := _hit_ul_node(q)
				_ul_pinned_node = hn if hn != _ul_pinned_node else -1
				queue_redraw()
				return
			if UL_PLOT_RECT.has_point(q):
				_ul_dragging = true
				_ul_drag_start = q
				_ul_pan_start = _ul_pan
				_ul_drag_moved = false
			return

		# Left panel scrollbar
		if Rect2(SCROLL_TRACK.position - Vector2(6, 0), SCROLL_TRACK.size + Vector2(12, 0)).has_point(q) and _max_scroll() > 1.0:
			var tr := _thumb_rect()
			if tr.has_point(q):
				_dragging_scroll = true
				_drag_offset = q.y - tr.position.y
			else:
				var u: float = clampf((q.y - SCROLL_TRACK.position.y - tr.size.y * 0.5) / maxf(1.0, SCROLL_TRACK.size.y - tr.size.y), 0.0, 1.0)
				_scroll_target = u * _max_scroll()
				scroll_y = _scroll_target
				_sync_preview_to_scroll()
			queue_redraw()
			_list_clip.queue_redraw()
			return

		if search_text != "" and CLEAR_RECT.has_point(q):
			search_text = ""
			search_focused = false
			UI.play_ui("back")
			_rebuild_list(true)
			return
		if SEARCH_RECT.has_point(q):
			search_focused = true
			UI.play_ui("move")
			hints_changed.emit()
			queue_redraw()
			return
		search_focused = false

		# Left question list: single click selects; DOUBLE-CLICK reveals/hides the correct answer!
		if LEFT_PANEL.has_point(q):
			var idx: int = int(floorf((q.y - LEFT_PANEL.position.y + scroll_y - 8.0) / ROW_H))
			if idx >= 0 and idx < _items.size():
				_sel_idx = idx
				var qid: String = str((_items[idx] as Dictionary).get("id", ""))
				var now_ms: int = Time.get_ticks_msec()
				var is_dbl: bool = mb.double_click or (qid == _last_click_qid and now_ms - _last_click_ms <= 450)
				_last_click_qid = qid
				_last_click_ms = now_ms
				if is_dbl:
					toggle_reveal_idx(idx)
					_last_click_qid = ""
				else:
					UI.play_ui("move")
					queue_redraw()
					_list_clip.queue_redraw()
			return

		# Right preview card: DOUBLE-CLICK also reveals/hides the correct answer (never answers!)
		if RIGHT_PANEL.has_point(q) and _sel_idx >= 0 and _sel_idx < _items.size():
			var qid: String = str((_items[_sel_idx] as Dictionary).get("id", ""))
			var now_ms: int = Time.get_ticks_msec()
			var is_dbl: bool = mb.double_click or (qid == _last_click_qid and now_ms - _last_click_ms <= 450)
			_last_click_qid = qid
			_last_click_ms = now_ms
			if is_dbl:
				toggle_reveal_idx(_sel_idx)
				_last_click_qid = ""


func _process(delta: float) -> void:
	if not visible:
		return
	if absf(scroll_y - _scroll_target) > 0.4:
		scroll_y = lerpf(scroll_y, _scroll_target, minf(1.0, delta * 15.0))
	else:
		scroll_y = _scroll_target
	_sync_clip_rect()
	queue_redraw()
	if active_tab != "ul":
		_list_clip.queue_redraw()


func _sync_clip_rect() -> void:
	var fit := _fit()
	_list_clip.visible = visible and (active_tab != "ul")
	if _list_clip.visible:
		var tl: Vector2 = fit * LEFT_PANEL.position
		var br: Vector2 = fit * LEFT_PANEL.end
		_list_clip.position = tl
		_list_clip.size = (br - tl).max(Vector2.ONE)
	_ul_clip.visible = visible and (active_tab == "ul") and (not ul_session_only)
	if _ul_clip.visible:
		var utl: Vector2 = fit * UL_PLOT_RECT.position
		var ubr: Vector2 = fit * UL_PLOT_RECT.end
		_ul_clip.position = utl
		_ul_clip.size = (ubr - utl).max(Vector2.ONE)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if not visible:
		return
	var t: float = Game.now()
	var fit := _fit()
	_sync_clip_rect()
	P.draw_pastel_backdrop(self, size, fit, t, true)
	draw_set_transform_matrix(fit)
	_draw_header()
	_draw_tabs(t)
	if active_tab == "ul":
		_draw_ul_view(t)
	else:
		_draw_reader_panels()
		_draw_scrollbar()
		_list_clip.queue_redraw()


func _draw_header() -> void:
	var back_on := _hover_ctrl == "back"
	P.draw_pill(self, BACK_RECT, P.BUTTER if back_on else P.PAPER, P.INK if back_on else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), BACK_RECT.get_center(), "← Back", 20, P.INK)
	P.draw_text(self, P.font_display(), Vector2(210.0, 56.0), "Question Bank", 38, P.INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)

	var tot: int = int(_stats.get("total", 0))
	var ans_n: int = int(_stats.get("answered", 0))
	var corr_n: int = int(_stats.get("correct", 0))
	var summary := "%s Questions  •  %s Answered in Games" % [P.fmt_int(tot), P.fmt_int(ans_n)]
	if ans_n > 0:
		summary += " (%d%% correct)" % int(round(float(corr_n) * 100.0 / float(ans_n)))
	var f_b: Font = P.font_body()
	var sw: float = f_b.get_string_size(summary, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	P.draw_text(self, f_b, Vector2(1544.0 - sw, 54.0), summary, 17, P.INK_SOFT)


func _draw_tabs(t: float) -> void:
	var tot: int = int(_stats.get("total", 0))
	var ans_n: int = int(_stats.get("answered", 0))
	var un_n: int = int(_stats.get("unanswered", tot))
	var tab_defs := [
		{"id": "all", "label": "All (%s)" % P.fmt_int(tot), "bg": P.LAVENDER, "bd": P.LAVENDER_DEEP},
		{"id": "unanswered", "label": "Unanswered (%s)" % P.fmt_int(un_n), "bg": P.PERIWINKLE, "bd": P.PERIWINKLE_DEEP},
		{"id": "answered", "label": "Answered (%s)" % P.fmt_int(ans_n), "bg": P.PEACH, "bd": P.PEACH_DEEP},
		{"id": "ul", "label": "UL of Answered questions", "bg": P.MINT, "bd": P.MINT_DEEP},
	]
	for ti in tab_defs.size():
		var td: Dictionary = tab_defs[ti]
		var tr: Rect2 = TAB_RECTS[ti]
		var on: bool = active_tab == str(td["id"])
		var hov: bool = _hover_ctrl == ("tab%d" % ti)
		var bg: Color = (td["bg"] as Color) if on else (P.PAPER_WARM if hov else P.PAPER)
		var bd: Color = (td["bd"] as Color) if on else (P.INK_SOFT if hov else P.BORDER_SOFT)
		P.draw_pill(self, tr, bg, bd, 2)
		P.draw_text_centered(self, P.font_ui(), tr.get_center(), str(td["label"]), 17, P.INK if on else P.INK_SOFT)

	# Minimal search bar (hidden on UL tab so UL has zero clutter)
	if active_tab != "ul":
		var s_bd: Color = P.LAVENDER_DEEP if search_focused else (P.INK_SOFT if _hover_ctrl == "search" else P.BORDER_SOFT)
		P.draw_pill(self, SEARCH_RECT, P.PAPER, s_bd, 2)
		var mc := Vector2(SEARCH_RECT.position.x + 24.0, SEARCH_RECT.get_center().y - 1.0)
		draw_arc(mc, 6.5, 0.0, TAU, 14, P.INK_SOFT, 2.0, true)
		draw_line(mc + Vector2(4.5, 4.5), mc + Vector2(9.0, 9.0), P.INK_SOFT, 2.2, true)
		var f_b: Font = P.font_body()
		var ty: float = SEARCH_RECT.get_center().y + f_b.get_ascent(17) * 0.36
		if search_text == "" and not search_focused:
			P.draw_text(self, f_b, Vector2(SEARCH_RECT.position.x + 44.0, ty), "Filter questions... (press /)", 17, P.INK_FAINT)
		else:
			var caret := "|" if (search_focused and fposmod(t * 2.0, 1.0) < 0.55) else ""
			P.draw_text(self, f_b, Vector2(SEARCH_RECT.position.x + 44.0, ty), search_text + caret, 18, P.INK)
		if search_text != "":
			var cl_hov := _hover_ctrl == "clear"
			P.draw_pill(self, CLEAR_RECT, P.ROSE_SOFT if cl_hov else P.PAPER_ALT, P.ROSE if cl_hov else P.BORDER_SOFT, 1)
			P.draw_text_centered(self, P.font_ui(), CLEAR_RECT.get_center(), "×", 20, P.ROSE_DEEP if cl_hov else P.INK_SOFT)


# ------------------------------------------------------------------ Clean 2-Panel Reader

func _draw_reader_panels() -> void:
	# Left minimalist stationery sheet
	P.draw_card(self, LEFT_PANEL, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.94), P.BORDER_SOFT, 24, 2, 0.09)
	# Right calm question & 4-choices reader card
	P.draw_card(self, RIGHT_PANEL, P.PAPER, P.LAVENDER, 24, 2, 0.11)

	if _items.is_empty() or _sel_idx < 0 or _sel_idx >= _items.size():
		var msg := "No questions answered in games yet." if active_tab == "answered" else "No questions match your search."
		P.draw_text_centered(self, P.font_display(), RIGHT_PANEL.get_center() + Vector2(0, -10), "Nothing selected", 28, P.INK_SOFT)
		P.draw_text_centered(self, P.font_body(), RIGHT_PANEL.get_center() + Vector2(0, 26), msg, 18, P.INK_FAINT)
		return

	var qd: Dictionary = _items[_sel_idx]
	var qid: String = str(qd.get("id", ""))
	var prep: Dictionary = _get_prepared(qd)
	var choices: Array = prep.get("choices", [])
	var correct_idx: int = int(prep.get("correct_index", -1))
	var revealed: bool = _revealed.has(qid)
	var hist: Dictionary = bank.get_history(qid)
	var was_played: bool = bool(hist.get("answered", false))
	var was_ok: bool = bool(hist.get("was_correct", false))
	var ans_day: String = str(hist.get("answered_date", ""))
	var last_ans: String = str(hist.get("last_answer", ""))

	var px: float = RIGHT_PANEL.position.x + 32.0
	var pw: float = RIGHT_PANEL.size.x - 64.0
	var py: float = RIGHT_PANEL.position.y + 34.0

	# Top quiet status pill (read-only game record)
	var tag_txt := "UNANSWERED"
	var tag_bg: Color = P.PERIWINKLE_SOFT
	var tag_tc: Color = P.PERIWINKLE_DEEP
	if was_played:
		tag_txt = ("ANSWERED CORRECTLY • " + ans_day) if was_ok else ("MISSED IN GAME • " + ans_day)
		tag_bg = P.MINT_SOFT if was_ok else P.ROSE_SOFT
		tag_tc = P.MINT_DEEP if was_ok else P.ROSE_DEEP
	var tw: float = P.font_ui().get_string_size(tag_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 28.0
	var tag_r := Rect2(px, py, tw, 30.0)
	P.draw_pill(self, tag_r, tag_bg, Color(0, 0, 0, 0), 0)
	P.draw_text_centered(self, P.font_ui(), tag_r.get_center(), tag_txt, 14, tag_tc)

	# Full question text in refined editorial serif
	var f_q: Font = P.font_display()
	var q_lines: PackedStringArray = P.wrap_text(str(qd.get("question", "")), f_q, 24, pw)
	var qy: float = py + 66.0
	for ln in q_lines:
		P.draw_text(self, f_q, Vector2(px, qy), ln, 24, P.INK)
		qy += 33.0

	# Subtle divider
	var div_y: float = clampf(qy + 10.0, RIGHT_PANEL.position.y + 196.0, RIGHT_PANEL.position.y + 286.0)
	draw_line(Vector2(px, div_y), Vector2(px + pw, div_y), P.BORDER_SOFT, 1.5)
	P.draw_text(self, P.font_ui(), Vector2(px, div_y + 26.0), "POSSIBLE ANSWERS", 13, P.INK_FAINT)

	# 4 Clean Read-Only Answer Pills — auto-sized so Choice D always breathes cleanly above the footer pill!
	var foot_r := Rect2(px, RIGHT_PANEL.end.y - 58.0, pw, 38.0)
	var opt_y: float = div_y + 38.0
	var opt_gap: float = 10.0
	var avail_h: float = maxf(212.0, foot_r.position.y - 16.0 - opt_y)
	var opt_h: float = clampf((avail_h - 3.0 * opt_gap) / 4.0, 48.0, 62.0)
	var letters := ["A", "B", "C", "D"]
	var f_b: Font = P.font_body()
	for ci in mini(4, choices.size()):
		var ch_txt: String = str(choices[ci])
		var cr := Rect2(px, opt_y, pw, opt_h)
		var is_true: bool = (ci == correct_idx)
		var is_game_pick: bool = was_played and ch_txt.strip_edges().to_lower() == last_ans.strip_edges().to_lower()

		var c_bg: Color = P.PAPER_WARM
		var c_bd: Color = P.BORDER_SOFT
		var med_bg: Color = P.LAVENDER_SOFT
		var med_tc: Color = P.LAVENDER_DEEP
		var right_tag: String = ""
		var right_col: Color = P.MINT_DEEP

		if revealed and is_true:
			c_bg = P.MINT_SOFT
			c_bd = P.MINT_DEEP
			med_bg = P.MINT
			med_tc = P.INK
			right_tag = "✓ Correct"
			right_col = P.MINT_DEEP
		elif revealed and is_game_pick and not is_true:
			c_bg = P.ROSE_SOFT
			c_bd = P.ROSE_DEEP
			med_bg = P.ROSE
			med_tc = P.INK
			right_tag = "Your game pick"
			right_col = P.ROSE_DEEP
		elif not revealed and is_game_pick:
			right_tag = "Picked in game"
			right_col = P.INK_SOFT

		P.draw_card(self, cr, c_bg, c_bd, 15, 2 if (revealed and (is_true or is_game_pick)) else 1, 0.04)
		var mc := Vector2(cr.position.x + 28.0, cr.get_center().y)
		draw_circle(mc, 14.0, med_bg)
		P.draw_text_centered(self, P.font_ui(), mc, letters[ci], 15, med_tc)

		var reserve := 124.0 if right_tag != "" else 16.0
		var clines: PackedStringArray = P.wrap_text(ch_txt, f_b, 18, cr.size.x - 58.0 - reserve)
		var ly: float = cr.get_center().y - float(clines.size()) * 11.0 + 15.0
		for cl in clines:
			P.draw_text(self, f_b, Vector2(cr.position.x + 54.0, ly), cl, 18, P.INK)
			ly += 22.0

		if right_tag != "":
			var rtw: float = P.font_ui().get_string_size(right_tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			P.draw_text(self, P.font_ui(), Vector2(cr.end.x - rtw - 16.0, cr.get_center().y + 5.0), right_tag, 14, right_col)

		opt_y += opt_h + opt_gap

	# Calm bottom hint ribbon (no way to answer here — double-click reveals/hides!)
	P.draw_pill(self, foot_r, P.MINT_SOFT if revealed else P.PAPER_ALT, P.MINT if revealed else P.BORDER_SOFT, 1)
	var foot_s := "Answer revealed  •  Double-click again to hide" if revealed else "Double-click question to reveal the correct answer"
	P.draw_text_centered(self, P.font_ui(), foot_r.get_center(), foot_s, 15, P.MINT_DEEP if revealed else P.INK_SOFT)


func _draw_left_rows_clipped() -> void:
	if not visible or active_tab == "ul":
		return
	var ci: CanvasItem = _list_clip
	var fit := _fit()
	var sc := Vector2(fit.x.x, fit.y.y)
	ci.draw_set_transform_matrix(Transform2D(0.0, sc, 0.0, -LEFT_PANEL.position * sc))
	if _items.is_empty():
		P.draw_text_centered(ci, P.font_body(), LEFT_PANEL.get_center(), "No questions in this view yet.", 20, P.INK_FAINT)
		return

	var n: int = _items.size()
	var first: int = maxi(0, int(floorf((scroll_y - 20.0) / ROW_H)))
	var last: int = mini(n - 1, int(ceilf((scroll_y + LEFT_PANEL.size.y + 20.0) / ROW_H)))
	var f_b: Font = P.font_body()
	var f_ui: Font = P.font_ui()

	for i in range(first, last + 1):
		var qd: Dictionary = _items[i]
		var qid: String = str(qd.get("id", ""))
		var ry: float = LEFT_PANEL.position.y + 8.0 + float(i) * ROW_H - scroll_y
		var rr := Rect2(LEFT_PANEL.position.x + 12.0, ry, LEFT_PANEL.size.x - 24.0, ROW_H - 4.0)
		var is_sel: bool = (i == _sel_idx)
		var is_rev: bool = _revealed.has(qid)
		var hist: Dictionary = bank.get_history(qid)
		var is_ans: bool = bool(hist.get("answered", false))
		var was_ok: bool = bool(hist.get("was_correct", false))

		if is_sel:
			P.draw_card(ci, rr, P.LAVENDER_SOFT, P.LAVENDER_DEEP, 14, 2, 0.05)
		else:
			# Hairline row divider — ultra clean, zero Reddit box spam!
			ci.draw_line(Vector2(rr.position.x + 12.0, rr.end.y + 2.0), Vector2(rr.end.x - 12.0, rr.end.y + 2.0), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.65), 1.0)

		# Subtle pastel status dot
		var dot_col: Color = P.MINT_DEEP if (is_ans and was_ok) else (P.ROSE_DEEP if is_ans else P.BORDER_SOFT)
		ci.draw_circle(Vector2(rr.position.x + 22.0, rr.get_center().y), 5.0, dot_col)

		# Clean single/two-line question text (truncated politely if super long — full text sits in the right card!)
		var qtext: String = str(qd.get("question", ""))
		var max_tw: float = rr.size.x - (136.0 if (is_ans or is_rev) else 52.0)
		var lines: PackedStringArray = P.wrap_text(qtext, f_b, 17, max_tw)
		if lines.size() <= 1:
			var s1: String = lines[0] if not lines.is_empty() else qtext
			P.draw_text(ci, f_b, Vector2(rr.position.x + 40.0, rr.get_center().y + 6.0), s1, 17, P.INK)
		else:
			var l2: String = lines[1]
			if lines.size() > 2:
				l2 = l2.substr(0, maxi(0, l2.length() - 3)) + "..."
			P.draw_text(ci, f_b, Vector2(rr.position.x + 40.0, rr.position.y + 23.0), lines[0], 17, P.INK)
			P.draw_text(ci, f_b, Vector2(rr.position.x + 40.0, rr.position.y + 45.0), l2, 17, P.INK_SOFT)

		# Quiet right badge only if answered in a game or revealed
		if is_rev:
			var rt := "✓ Shown"
			var rw := f_ui.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			P.draw_text(ci, f_ui, Vector2(rr.end.x - rw - 14.0, rr.get_center().y + 5.0), rt, 13, P.MINT_DEEP)
		elif is_ans:
			var dt := str(hist.get("answered_date", ""))
			var rw := f_b.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			P.draw_text(ci, f_b, Vector2(rr.end.x - rw - 14.0, rr.get_center().y + 5.0), dt, 13, P.INK_SOFT)


func _draw_scrollbar() -> void:
	P.draw_pill(self, SCROLL_TRACK, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.7), P.BORDER_SOFT, 1)
	if _max_scroll() > 1.0:
		var tr := _thumb_rect()
		P.draw_pill(self, tr, P.PEACH if _dragging_scroll else P.LAVENDER, Color(0, 0, 0, 0), 0)


# ------------------------------------------------------------------ UL Global 3,010-Question Atlas + Discovery Fog

const ATLAS_FILLS := [
	Color("e3d8fb"), Color("fce0d4"), Color("d4e9fb"), Color("fdf0c7"),
	Color("d3f2e6"), Color("f9d7e0"), Color("dce5fb"), Color("f2e2ce"),
]
const ATLAS_DEEPS := [
	Color("6b5699"), Color("b86b52"), Color("4977a8"), Color("9e7927"),
	Color("2e7d63"), Color("a84c65"), Color("5567a8"), Color("8d6844"),
]


func _draw_ul_view(t: float) -> void:
	_ensure_atlas_cache()
	var atlas: Dictionary = BANK_CLS.ul_atlas()
	var total_bank: int = int(atlas.get("total_questions", BANK_CLS.total_count()))
	var ans_map: Dictionary = _active_answered_lookup()
	var uncovered_n: int = ans_map.size()

	# ---- Top UL Control Bar ----
	P.draw_card(self, UL_BAR_RECT, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.94), P.BORDER_SOFT, 20, 2, 0.08)

	# 1. Date Filter Pill
	var date_lbl: String = "Date: " + (str(_ul_dates[ul_date_idx]) if ul_date_idx < _ul_dates.size() else "All Days") + " ▾"
	var d_hov := _hover_ctrl == "ul_date"
	P.draw_pill(self, UL_DATE_RECT, P.PERIWINKLE_SOFT if ul_date_idx > 0 else (P.PAPER_WARM if d_hov else P.PAPER), P.PERIWINKLE_DEEP if (ul_date_idx > 0 or d_hov) else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), UL_DATE_RECT.get_center(), date_lbl, 15, P.INK)

	# 2. Live Discovery Proportion Pill!
	var prop_txt: String
	if ul_session_only:
		var recs_n: int = _active_ul_records().size()
		var vis_n: int = _ul_visible_nodes().size()
		var pct_s: int = int(round(float(vis_n) * 100.0 / float(maxi(1, recs_n))))
		prop_txt = "Session Cluster: %d / %d answered (%d%%)" % [vis_n, recs_n, pct_s]
	elif ul_show_all:
		prop_txt = "Inspecting All: %s / %s  •  %d uncovered" % [P.fmt_int(total_bank), P.fmt_int(total_bank), uncovered_n]
	else:
		var pct: float = (float(uncovered_n) * 100.0 / float(maxi(1, total_bank)))
		prop_txt = "Uncovered: %s / %s (%.1f%%)" % [P.fmt_int(uncovered_n), P.fmt_int(total_bank), pct]
	P.draw_pill(self, UL_PROP_RECT, P.MINT_SOFT if ul_show_all else P.PAPER_ALT, P.MINT_DEEP if ul_show_all else P.BORDER_SOFT, 1)
	P.draw_text_centered(self, P.font_ui(), UL_PROP_RECT.get_center(), prop_txt, 15, P.INK)

	# 3. Prominent "Show All (3,010)" Toggle Button!
	var sa_hov := _hover_ctrl == "ul_showall"
	var sa_lbl := "Show All (%s): ON" % P.fmt_int(total_bank) if ul_show_all else "Show All (%s): OFF" % P.fmt_int(total_bank)
	P.draw_pill(self, UL_SHOWALL_RECT, P.BUTTER if ul_show_all else (P.PAPER_WARM if sa_hov else P.PAPER), P.INK if ul_show_all else (P.BUTTER_DEEP if sa_hov else P.BORDER_SOFT), 2)
	P.draw_text_centered(self, P.font_ui(), UL_SHOWALL_RECT.get_center(), sa_lbl, 15, P.INK)

	# 4. Non-destructive Sample (30) Demo Overlay
	var s_hov := _hover_ctrl == "ul_sample"
	var s_lbl := "Sample (30): ON" if ul_sample_mode else "Sample (30)"
	P.draw_pill(self, UL_SAMPLE_RECT, P.LAVENDER if ul_sample_mode else (P.PAPER_WARM if s_hov else P.PAPER), P.LAVENDER_DEEP if (ul_sample_mode or s_hov) else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), UL_SAMPLE_RECT.get_center(), s_lbl, 15, P.INK)

	# 5. Re-Cluster Session / Back to Global Atlas Button
	var r_hov := _hover_ctrl == "ul_run"
	var flash := clampf(1.0 - (t - _ul_flash_t) / 0.5, 0.0, 1.0)
	var r_lbl := "← Global Atlas (%s)" % P.fmt_int(total_bank) if ul_session_only else "↻ Re-Cluster Answered"
	var r_bg: Color = P.PEACH if ul_session_only else (P.BUTTER if (r_hov or flash > 0.1) else P.MINT)
	P.draw_pill(self, UL_RUN_RECT, r_bg, P.INK if r_hov else (P.PEACH_DEEP if ul_session_only else P.MINT_DEEP), 2)
	P.draw_text_centered(self, P.font_ui(), UL_RUN_RECT.get_center(), r_lbl, 15, P.INK)

	# 6. Zoom Readout & Reset Pill
	var z_hov := _hover_ctrl == "ul_zoom"
	var z_lbl := "Zoom %.1f× (Reset)" % _ul_zoom if _ul_zoom > 1.05 else "Scroll to Zoom"
	P.draw_pill(self, UL_ZOOM_RECT, P.PERIWINKLE_SOFT if (_ul_zoom > 1.05 or z_hov) else P.PAPER_ALT, P.PERIWINKLE_DEEP if (_ul_zoom > 1.05 or z_hov) else P.BORDER_SOFT, 1)
	P.draw_text_centered(self, P.font_ui(), UL_ZOOM_RECT.get_center(), z_lbl, 14, P.INK if _ul_zoom > 1.05 else P.INK_SOFT)

	# ---- Main 2D Semantic Topic Graph Card ----
	P.draw_card(self, UL_GRAPH_RECT, P.PAPER, P.BORDER_SOFT, 26, 2, 0.10)

	if ul_session_only:
		_draw_ul_session_only(t)
		return

	# Queue hardware-clipped 3,010-dot continent map inside UL_PLOT_RECT!
	_ul_clip.queue_redraw()

	# Clean Legend & Method Stamp along bottom margin of card (outside clip area!)
	var leg_y := UL_GRAPH_RECT.end.y - 22.0
	draw_circle(Vector2(UL_GRAPH_RECT.position.x + 28.0, leg_y), 6.5, P.MINT)
	draw_arc(Vector2(UL_GRAPH_RECT.position.x + 28.0, leg_y), 6.5, 0.0, TAU, 14, P.MINT_DEEP, 1.5, true)
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.position.x + 41.0, leg_y + 5.0), "Correct", 14, P.INK_SOFT)

	draw_circle(Vector2(UL_GRAPH_RECT.position.x + 114.0, leg_y), 6.5, P.ROSE)
	draw_arc(Vector2(UL_GRAPH_RECT.position.x + 114.0, leg_y), 6.5, 0.0, TAU, 14, P.ROSE_DEEP, 1.5, true)
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.position.x + 127.0, leg_y + 5.0), "Missed", 14, P.INK_SOFT)

	draw_circle(Vector2(UL_GRAPH_RECT.position.x + 194.0, leg_y), 4.5, Color(P.LAVENDER_DEEP.r, P.LAVENDER_DEEP.g, P.LAVENDER_DEEP.b, 0.55 if ul_show_all else 0.25))
	var un_lbl := "All %s NLP-mapped questions (hover to inspect • click continent to zoom)" % P.fmt_int(total_bank) if ul_show_all else "Unencountered (fog of war)  •  Click 'Show All (%s)' to inspect entire map" % P.fmt_int(total_bank)
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.position.x + 206.0, leg_y + 5.0), un_lbl, 14, P.INK_SOFT)

	var cl_n: int = int(atlas.get("cluster_count", 20))
	var stamp := "64D LSA + 2D t-SNE  •  %d Emergent Topic Continents" % cl_n
	var stw := P.font_body().get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.end.x - stw - 22.0, leg_y + 5.0), stamp, 13, P.INK_FAINT)


func _draw_ul_atlas_clipped() -> void:
	if not visible or active_tab != "ul" or ul_session_only:
		return
	_ensure_atlas_cache()
	var ci: CanvasItem = _ul_clip
	var fit := _fit()
	var sc := Vector2(fit.x.x, fit.y.y)
	# Transform so drawing in design coords lands pixel-exact inside _ul_clip!
	ci.draw_set_transform_matrix(Transform2D(0.0, sc, 0.0, -UL_PLOT_RECT.position * sc))

	var atlas: Dictionary = BANK_CLS.ul_atlas()
	var clusters: Array = atlas.get("clusters", [])
	var nodes: Array = atlas.get("nodes", [])
	var ans_map: Dictionary = _active_answered_lookup()

	# Subtle warm cartographic gridlines
	for gi in 5:
		var u := float(gi) / 4.0
		var gx := UL_PLOT_RECT.position.x + u * UL_PLOT_RECT.size.x
		var gy := UL_PLOT_RECT.position.y + u * UL_PLOT_RECT.size.y
		ci.draw_line(Vector2(gx, UL_PLOT_RECT.position.y), Vector2(gx, UL_PLOT_RECT.end.y), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.35), 1.0)
		ci.draw_line(Vector2(UL_PLOT_RECT.position.x, gy), Vector2(UL_PLOT_RECT.end.x, gy), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.35), 1.0)

	# 1. Draw all 20 Organic Pastel Topic Continents (smoothed convex hull polygons!)
	for i in clusters.size():
		var cl: Dictionary = clusters[i]
		var cidx: int = int(cl.get("color_idx", i)) % ATLAS_FILLS.size()
		var fcol: Color = ATLAS_FILLS[cidx]
		var dcol: Color = ATLAS_DEEPS[cidx]
		var hov_c: bool = (i == _ul_hover_cluster)
		if i < _atlas_hulls.size():
			var raw_poly: PackedVector2Array = _atlas_hulls[i]
			if raw_poly.size() >= 3:
				var screen_poly := PackedVector2Array()
				screen_poly.resize(raw_poly.size())
				for pi in raw_poly.size():
					var rp: Vector2 = raw_poly[pi]
					screen_poly[pi] = _atlas_pt_design(rp.x, rp.y)
				ci.draw_colored_polygon(screen_poly, Color(fcol.r, fcol.g, fcol.b, 0.42 if hov_c else (0.30 if ul_show_all else 0.22)))
				var ring := screen_poly.duplicate()
				ring.append(screen_poly[0])
				ci.draw_polyline(ring, Color(dcol.r, dcol.g, dcol.b, 0.52 if hov_c else 0.28), 2.0 if hov_c else 1.4, true)

	# 2. Draw all 3,010 Unencountered Dots (fog-of-war subtle specks when OFF, vibrant cluster dots when Show All is ON!)
	var inspect_id: String = _ul_hover_id if _ul_hover_id != "" else _ul_pinned_id
	var dot_r: float = clampf((2.7 if ul_show_all else 1.8) * sqrt(_ul_zoom), 1.8, 5.4)
	var dot_alpha: float = 0.72 if ul_show_all else 0.24
	var ans_nodes_to_draw: Array = []
	var inspect_nd: Dictionary = {}

	for nd_v in nodes:
		var nd: Dictionary = nd_v
		var qid: String = str(nd.get("id", ""))
		var pt := _atlas_pt_design(float(nd.get("x", 0.5)), float(nd.get("y", 0.5)))
		if qid == inspect_id:
			inspect_nd = nd
		if ans_map.has(qid):
			ans_nodes_to_draw.append([nd, pt])
			continue
		if pt.x < UL_PLOT_RECT.position.x - 10.0 or pt.x > UL_PLOT_RECT.end.x + 10.0 or pt.y < UL_PLOT_RECT.position.y - 10.0 or pt.y > UL_PLOT_RECT.end.y + 10.0:
			continue
		var cid: int = int(nd.get("c", 0))
		var dcol: Color = ATLAS_DEEPS[cid % ATLAS_DEEPS.size()]
		ci.draw_circle(pt, dot_r, Color(dcol.r, dcol.g, dcol.b, dot_alpha))

	# 3. Draw Emergent c-TF-IDF Continent Labels (clickable to zoom cleanly into that topic!)
	_ul_label_rects.clear()
	var f_ui: Font = P.font_ui()
	var fs_lbl: int = 12 if _ul_zoom < 1.8 else 14
	for i in clusters.size():
		var cl: Dictionary = clusters[i]
		var cid: int = int(cl.get("id", i))
		var cidx: int = int(cl.get("color_idx", i)) % ATLAS_DEEPS.size()
		var dcol: Color = ATLAS_DEEPS[cidx]
		var cc := _atlas_pt_design(float(cl.get("cx", 0.5)), float(cl.get("cy", 0.5)))
		if cc.x < UL_PLOT_RECT.position.x - 80.0 or cc.x > UL_PLOT_RECT.end.x + 80.0 or cc.y < UL_PLOT_RECT.position.y - 30.0 or cc.y > UL_PLOT_RECT.end.y + 30.0:
			continue
		var klbl: String = str(cl.get("label", ""))
		if _ul_zoom >= 1.8:
			klbl += " (%d)" % int(cl.get("count", 0))
		var kw: float = f_ui.get_string_size(klbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs_lbl).x + 18.0
		var kh: float = 22.0 if _ul_zoom < 1.8 else 26.0
		var kr := Rect2(
			clampf(cc.x - kw * 0.5, UL_PLOT_RECT.position.x + 6.0, UL_PLOT_RECT.end.x - kw - 6.0),
			clampf(cc.y - kh * 0.5, UL_PLOT_RECT.position.y + 6.0, UL_PLOT_RECT.end.y - kh - 6.0),
			kw, kh
		)
		var hov_c: bool = (cid == _ul_hover_cluster)
		var pill_bg := P.BUTTER_SOFT if hov_c else Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.86 if ul_show_all else 0.92)
		P.draw_pill(ci, kr, pill_bg, dcol if hov_c else Color(dcol.r, dcol.g, dcol.b, 0.55), 2 if hov_c else 1)
		P.draw_text_centered(ci, f_ui, kr.get_center(), klbl, fs_lbl, P.INK if hov_c else dcol)
		_ul_label_rects.append({"id": cid, "rect": kr})

	# 4. Draw Uncovered / Answered Beacons BRIGHTLY on Top (Seafoam Mint ✓ / Dusty Rose ×!)
	var br: float = clampf(7.5 + _ul_zoom * 0.9, 8.0, 12.0)
	for entry_v in ans_nodes_to_draw:
		var entry: Array = entry_v
		var nd: Dictionary = entry[0]
		var pt: Vector2 = entry[1]
		if pt.x < UL_PLOT_RECT.position.x - 16.0 or pt.x > UL_PLOT_RECT.end.x + 16.0 or pt.y < UL_PLOT_RECT.position.y - 16.0 or pt.y > UL_PLOT_RECT.end.y + 16.0:
			continue
		var qid: String = str(nd.get("id", ""))
		var rec: Dictionary = ans_map[qid]
		var ok: bool = bool(rec.get("was_correct", false))
		var act: bool = (qid == inspect_id)
		var r: float = br + (3.0 if act else 0.0)
		if act:
			ci.draw_circle(pt, r + 5.5, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.72))
		ci.draw_circle(pt, r + 1.5, P.PAPER)
		ci.draw_circle(pt, r, P.MINT if ok else P.ROSE)
		ci.draw_arc(pt, r, 0.0, TAU, 18, P.INK if act else (P.MINT_DEEP if ok else P.ROSE_DEEP), 2.0 if act else 1.6, true)
		P.draw_text_centered(ci, f_ui, pt, "✓" if ok else "×", 11 if not act else 14, P.INK)

	# 5. Highlight Active Hovered / Pinned Dot & Draw Floating Inspection Tooltip!
	if not inspect_nd.is_empty() and _atlas_q_by_id.has(inspect_id):
		var qd: Dictionary = _atlas_q_by_id[inspect_id]
		var pt := _atlas_pt_design(float(inspect_nd.get("x", 0.5)), float(inspect_nd.get("y", 0.5)))
		var cid: int = int(inspect_nd.get("c", 0))
		var cidx: int = cid % ATLAS_DEEPS.size()
		var dcol: Color = ATLAS_DEEPS[cidx]
		var is_ans: bool = ans_map.has(inspect_id)
		var ok: bool = bool((ans_map[inspect_id] as Dictionary).get("was_correct", false)) if is_ans else false
		if not is_ans:
			ci.draw_circle(pt, dot_r + 5.5, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.75))
			ci.draw_circle(pt, dot_r + 2.0, P.PAPER)
			ci.draw_circle(pt, dot_r + 1.0, dcol)

		var cl_lbl: String = str(qd.get("cluster_label", "Topic"))
		var tip_w: float = 440.0
		var qlines := P.wrap_text(str(qd.get("question", "")), P.font_body(), 15, tip_w - 36.0)
		var tip_h: float = 88.0 + float(qlines.size()) * 20.0
		var tx := clampf(pt.x + 18.0, UL_PLOT_RECT.position.x + 12.0, UL_PLOT_RECT.end.x - tip_w - 12.0)
		if tx < pt.x + 10.0 and pt.x - tip_w - 18.0 > UL_PLOT_RECT.position.x + 12.0:
			tx = pt.x - tip_w - 18.0
		var ty := clampf(pt.y - tip_h * 0.5, UL_PLOT_RECT.position.y + 12.0, UL_PLOT_RECT.end.y - tip_h - 12.0)
		var tr := Rect2(tx, ty, tip_w, tip_h)
		var bd_col: Color = (P.MINT_DEEP if ok else P.ROSE_DEEP) if is_ans else dcol
		P.draw_card(ci, tr, Color("fffdf9"), bd_col, 16, 2, 0.16)
		var hdr: String
		if is_ans:
			var rec: Dictionary = ans_map[inspect_id]
			hdr = "%s  •  %s  •  %s" % ["✓ Correct" if ok else "× Missed", str(rec.get("answered_date", "")), cl_lbl]
		else:
			hdr = "Unencountered  •  Diff %d/5  •  %s" % [int(qd.get("difficulty", 3)), cl_lbl]
		P.draw_text(ci, f_ui, Vector2(tr.position.x + 16.0, tr.position.y + 24.0), hdr, 13, bd_col)
		var qy := tr.position.y + 46.0
		for ql in qlines:
			P.draw_text(ci, P.font_body(), Vector2(tr.position.x + 16.0, qy), ql, 15, P.INK)
			qy += 20.0
		var ans_line := "Answer: %s" % str(qd.get("answer", ""))
		if is_ans and not ok:
			ans_line = "Your pick: %s   •   Answer: %s" % [str((ans_map[inspect_id] as Dictionary).get("last_answer", "")), str(qd.get("answer", ""))]
		P.draw_text(ci, f_ui, Vector2(tr.position.x + 16.0, tr.end.y - 14.0), ans_line, 13, P.INK_SOFT)


func _draw_ul_session_only(_t: float) -> void:
	var recs: Array = _active_ul_records()
	var total_ans: int = recs.size()
	var snap: Dictionary = _active_ul_snap()
	var all_mapped_nodes: Array = snap.get("nodes", [])
	var vis_nodes: Array = _ul_visible_nodes()
	var clusters: Array = snap.get("clusters", [])

	if total_ans == 0 or all_mapped_nodes.is_empty():
		var c := UL_GRAPH_RECT.get_center()
		P.draw_text_centered(self, P.font_display(), c + Vector2(0, -24), "No Session Answers Clustered Yet", 30, P.INK)
		P.draw_text_centered(self, P.font_body(), c + Vector2(0, 18), "Click '← Global Atlas' above to explore all 3,010 pre-clustered questions!", 18, P.INK_SOFT)
		return

	var pad := Vector2(86.0, 68.0)
	var inner := Rect2(UL_GRAPH_RECT.position + pad, UL_GRAPH_RECT.size - pad * 2.0)
	for gi in 5:
		var u := float(gi) / 4.0
		var gx := inner.position.x + u * inner.size.x
		var gy := inner.position.y + u * inner.size.y
		draw_line(Vector2(gx, inner.position.y), Vector2(gx, inner.end.y), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.45), 1.0)
		draw_line(Vector2(inner.position.x, gy), Vector2(inner.end.x, gy), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.45), 1.0)
	P.draw_text_centered(self, P.font_ui(), Vector2(inner.get_center().x, UL_GRAPH_RECT.end.y - 18.0), "SESSION-ONLY TF-IDF SEMANTIC DIMENSION 1  →", 13, P.INK_FAINT)

	for ci in clusters.size():
		var cl: Dictionary = clusters[ci]
		var cc := Vector2(inner.position.x + float(cl.get("cx", 0.5)) * inner.size.x, inner.position.y + float(cl.get("cy", 0.5)) * inner.size.y)
		var rad_x := maxf(72.0, float(cl.get("radius", 0.18)) * inner.size.x * 0.92)
		var rad_y := maxf(54.0, float(cl.get("radius", 0.18)) * inner.size.y * 0.92)
		var pcol: Color = ATLAS_FILLS[ci % ATLAS_FILLS.size()]
		var dcol: Color = ATLAS_DEEPS[ci % ATLAS_DEEPS.size()]
		draw_colored_polygon(P._ell(cc, rad_x, rad_y, 28), Color(pcol.r, pcol.g, pcol.b, 0.34))
		var ring := P._ell(cc, rad_x, rad_y, 28)
		ring.append(ring[0])
		draw_polyline(ring, Color(dcol.r, dcol.g, dcol.b, 0.38), 1.8, true)
		var klbl: String = str(cl.get("label", "Cluster"))
		var kw: float = P.font_ui().get_string_size(klbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.0
		var kr := Rect2(clampf(cc.x - kw * 0.5, inner.position.x, inner.end.x - kw), clampf(cc.y - rad_y - 14.0, UL_GRAPH_RECT.position.y + 12.0, UL_GRAPH_RECT.end.y - 44.0), kw, 26.0)
		P.draw_pill(self, kr, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.92), Color(dcol.r, dcol.g, dcol.b, 0.55), 1)
		P.draw_text_centered(self, P.font_ui(), kr.get_center(), klbl, 14, dcol)

	for i in vis_nodes.size():
		var nd: Dictionary = vis_nodes[i]
		var pt := _ul_node_screen_pos(nd)
		var ok: bool = bool(nd.get("was_correct", false))
		var active: bool = (i == _ul_hover_node or i == _ul_pinned_node)
		var r: float = 12.5 if active else 9.0
		if active:
			draw_circle(pt, r + 6.0, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.65))
		draw_circle(pt, r + 1.5, P.PAPER)
		draw_circle(pt, r, P.MINT if ok else P.ROSE)
		draw_arc(pt, r, 0.0, TAU, 18, P.INK if active else (P.MINT_DEEP if ok else P.ROSE_DEEP), 2.2 if active else 1.8, true)
		P.draw_text_centered(self, P.font_ui(), pt, "✓" if ok else "×", 12 if not active else 15, P.INK)

	var inspect_i: int = _ul_hover_node if _ul_hover_node >= 0 else _ul_pinned_node
	if inspect_i >= 0 and inspect_i < vis_nodes.size():
		var nd: Dictionary = vis_nodes[inspect_i]
		var pt := _ul_node_screen_pos(nd)
		var ok: bool = bool(nd.get("was_correct", false))
		var cid: int = int(nd.get("cluster", 0))
		var cl_lbl := str((clusters[cid] as Dictionary).get("label", "Topic")) if cid < clusters.size() else "Topic"
		var tip_w := 430.0
		var qlines := P.wrap_text(str(nd.get("question", "")), P.font_body(), 16, tip_w - 36.0)
		var tip_h := 94.0 + float(qlines.size()) * 21.0
		var tx := clampf(pt.x + 18.0, UL_GRAPH_RECT.position.x + 16.0, UL_GRAPH_RECT.end.x - tip_w - 16.0)
		if tx < pt.x + 12.0 and pt.x - tip_w - 18.0 > UL_GRAPH_RECT.position.x + 16.0:
			tx = pt.x - tip_w - 18.0
		var ty := clampf(pt.y - tip_h * 0.5, UL_GRAPH_RECT.position.y + 14.0, UL_GRAPH_RECT.end.y - tip_h - 38.0)
		var tr := Rect2(tx, ty, tip_w, tip_h)
		P.draw_card(self, tr, Color("fffdf9"), P.MINT_DEEP if ok else P.ROSE_DEEP, 18, 2, 0.16)
		var hdr := ("%s  •  %s  •  Topic: %s" % ["✓ Correct" if ok else "× Missed", str(nd.get("answered_date", "")), cl_lbl])
		P.draw_text(self, P.font_ui(), Vector2(tr.position.x + 18.0, tr.position.y + 26.0), hdr, 13, P.MINT_DEEP if ok else P.ROSE_DEEP)
		var qy := tr.position.y + 50.0
		for ql in qlines:
			P.draw_text(self, P.font_body(), Vector2(tr.position.x + 18.0, qy), ql, 16, P.INK)
			qy += 21.0
		var ans_line := "Answer: %s" % str(nd.get("answer", ""))
		if not ok:
			ans_line = "Your pick: %s   •   Answer: %s" % [str(nd.get("last_answer", "")), str(nd.get("answer", ""))]
		P.draw_text(self, P.font_ui(), Vector2(tr.position.x + 18.0, tr.end.y - 16.0), ans_line, 14, P.INK_SOFT)
