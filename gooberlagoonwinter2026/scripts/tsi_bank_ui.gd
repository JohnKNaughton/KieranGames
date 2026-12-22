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

# UL of Answered questions geometry
const UL_BAR_RECT := Rect2(56.0, 152.0, 1488.0, 56.0)
const UL_DATE_RECT := Rect2(70.0, 160.0, 262.0, 40.0)
const UL_PROP_RECT := Rect2(346.0, 160.0, 440.0, 40.0)
const UL_SAMPLE_RECT := Rect2(1010.0, 160.0, 254.0, 40.0)
const UL_RUN_RECT := Rect2(1276.0, 160.0, 254.0, 40.0)
const UL_GRAPH_RECT := Rect2(56.0, 222.0, 1488.0, 600.0)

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

# UL NLP state
var ul_sample_mode: bool = false
var ul_date_idx: int = 0              # 0 = "All Days (Ever)", 1..N = specific YYYY-MM-DD
var _ul_dates: Array = ["All Days (Ever)"]
var _ul_real_snap: Dictionary = {}    # persisted snapshot from real answered history
var _ul_sample_snap: Dictionary = {}  # ephemeral snapshot for 30-answer sample preview
var _ul_sample_records: Array = []
var _ul_hover_node: int = -1
var _ul_pinned_node: int = -1
var _ul_run_count: int = 1
var _ul_flash_t: float = -100.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_list_clip = Control.new()
	_list_clip.clip_contents = true
	_list_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_clip.draw.connect(_draw_left_rows_clipped)
	add_child(_list_clip)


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
	_ul_hover_node = -1
	_ul_pinned_node = -1
	_ul_real_snap = UL.load_snapshot()
	_rebuild_list(true)
	_refresh_ul_dates()
	hints_changed.emit()
	queue_redraw()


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
		return [["nav", "Switch tabs / dates"], ["confirm", "Run new clustering"], ["cancel", "Back"]]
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
		return _ul_sample_records
	return UL.collect_answered_records(bank, BANK_CLS.all_questions())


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


func run_new_clustering() -> void:
	var recs: Array = _active_ul_records()
	_ul_run_count += 1
	var snap: Dictionary = UL.analyze(recs, _ul_run_count * 7919 + recs.size() * 31)
	if ul_sample_mode:
		_ul_sample_snap = snap
	else:
		_ul_real_snap = snap
		UL.save_snapshot(snap)
	_ul_hover_node = -1
	_ul_pinned_node = -1
	_ul_flash_t = Game.now()
	_refresh_ul_dates()
	UI.play_ui("confirm")
	queue_redraw()


func toggle_sample_preview() -> void:
	ul_sample_mode = not ul_sample_mode
	_ul_hover_node = -1
	_ul_pinned_node = -1
	_refresh_ul_dates()
	if ul_sample_mode and _ul_sample_snap.is_empty():
		run_new_clustering()
	else:
		UI.play_ui("move")
		queue_redraw()


func set_tab(tab_name: String) -> void:
	if active_tab == tab_name:
		return
	active_tab = tab_name
	search_focused = false
	UI.play_ui("move")
	if active_tab == "ul":
		_refresh_ul_dates()
		# Auto-run initial clustering if real answered questions exist & no snapshot yet!
		if not ul_sample_mode and _ul_real_snap.is_empty():
			var real_recs := _active_ul_records()
			if not real_recs.is_empty():
				run_new_clustering()
		elif ul_sample_mode and _ul_sample_snap.is_empty():
			run_new_clustering()
	else:
		_rebuild_list(true)
	hints_changed.emit()
	queue_redraw()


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
		run_new_clustering()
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
			elif UL_SAMPLE_RECT.has_point(q):
				_hover_ctrl = "ul_sample"
			elif UL_RUN_RECT.has_point(q):
				_hover_ctrl = "ul_run"
			_ul_hover_node = _hit_ul_node(q)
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
				_dragging_scroll = false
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
					UI.play_ui("move")
					queue_redraw()
				return
			if UL_SAMPLE_RECT.has_point(q):
				toggle_sample_preview()
				return
			if UL_RUN_RECT.has_point(q):
				run_new_clustering()
				return
			var hn := _hit_ul_node(q)
			_ul_pinned_node = hn if hn != _ul_pinned_node else -1
			queue_redraw()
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
	_list_clip.visible = visible and (active_tab != "ul")
	if not _list_clip.visible:
		return
	var fit := _fit()
	var tl: Vector2 = fit * LEFT_PANEL.position
	var br: Vector2 = fit * LEFT_PANEL.end
	_list_clip.position = tl
	_list_clip.size = (br - tl).max(Vector2.ONE)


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


# ------------------------------------------------------------------ UL of Answered Questions Tab

func _draw_ul_view(t: float) -> void:
	var recs: Array = _active_ul_records()
	var total_ans: int = recs.size()
	var snap: Dictionary = _active_ul_snap()
	var all_mapped_nodes: Array = snap.get("nodes", [])
	var vis_nodes: Array = _ul_visible_nodes()
	var clusters: Array = snap.get("clusters", [])
	var trained_ids: Array = snap.get("trained_ids", [])

	# Compute how many current answered questions are currently plotted on the graph!
	var trained_set: Dictionary = {}
	for tid in trained_ids:
		trained_set[str(tid)] = true
	var unmapped_new: int = 0
	for r_v in recs:
		if not trained_set.has(str((r_v as Dictionary).get("id", ""))):
			unmapped_new += 1

	var plotted_n: int = vis_nodes.size()
	var prop_pct: int = int(round(float(plotted_n) * 100.0 / float(maxi(1, total_ans)))) if total_ans > 0 else 0

	# ---- Top UL Control Bar ----
	P.draw_card(self, UL_BAR_RECT, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.92), P.BORDER_SOFT, 20, 2, 0.08)

	# 1. Date Filter Pill
	var date_lbl: String = "Date: " + (str(_ul_dates[ul_date_idx]) if ul_date_idx < _ul_dates.size() else "All Days (Ever)") + " ▾"
	var d_hov := _hover_ctrl == "ul_date"
	P.draw_pill(self, UL_DATE_RECT, P.PERIWINKLE_SOFT if ul_date_idx > 0 else (P.PAPER_WARM if d_hov else P.PAPER), P.PERIWINKLE_DEEP if (ul_date_idx > 0 or d_hov) else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), UL_DATE_RECT.get_center(), date_lbl, 16, P.INK)

	# 2. Proportion of Current Answered Questions on Graph!
	var prop_txt: String
	if total_ans == 0:
		prop_txt = "On Graph: 0 / 0 answered (0%)"
	elif unmapped_new > 0:
		prop_txt = "On Graph: %d / %d answered (%d%%)  •  %d new!" % [plotted_n, total_ans, prop_pct, unmapped_new]
	else:
		prop_txt = "On Graph: %d / %d answered (%d%%)" % [plotted_n, total_ans, prop_pct]
	P.draw_pill(self, UL_PROP_RECT, P.BUTTER_SOFT if unmapped_new > 0 else P.PAPER_ALT, P.BUTTER_DEEP if unmapped_new > 0 else P.BORDER_SOFT, 1)
	P.draw_text_centered(self, P.font_ui(), UL_PROP_RECT.get_center(), prop_txt, 16, P.INK)

	# 3. Non-destructive Sample Session Preview Toggle (30 mock answers)
	var s_hov := _hover_ctrl == "ul_sample"
	var s_lbl := "Sample Preview: ON (30)" if ul_sample_mode else "Preview Sample (30)"
	P.draw_pill(self, UL_SAMPLE_RECT, P.LAVENDER if ul_sample_mode else (P.PAPER_WARM if s_hov else P.PAPER), P.LAVENDER_DEEP if (ul_sample_mode or s_hov) else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), UL_SAMPLE_RECT.get_center(), s_lbl, 16, P.INK)

	# 4. Run New Clustering Button!
	var r_hov := _hover_ctrl == "ul_run"
	var flash := clampf(1.0 - (t - _ul_flash_t) / 0.5, 0.0, 1.0)
	var r_bg: Color = P.BUTTER if (r_hov or flash > 0.1) else P.MINT
	P.draw_pill(self, UL_RUN_RECT, r_bg, P.INK if r_hov else P.MINT_DEEP, 2)
	P.draw_text_centered(self, P.font_ui(), UL_RUN_RECT.get_center(), "↻ Run New Clustering", 17, P.INK)

	# ---- Main 2D Semantic Topic Graph Canvas ----
	P.draw_card(self, UL_GRAPH_RECT, P.PAPER, P.BORDER_SOFT, 26, 2, 0.10)

	# Empty state if 0 answered questions & sample mode OFF
	if total_ans == 0 or all_mapped_nodes.is_empty():
		var c := UL_GRAPH_RECT.get_center()
		P.draw_text_centered(self, P.font_display(), c + Vector2(0, -34), "Unsupervised NLP Topic Map", 32, P.INK)
		var empty_sub := "Answer questions in Trivia Survival Island matches to map your topics here — or click \"Preview Sample (30)\" above to test the 2D clustering right now!"
		var elines := P.wrap_text(empty_sub, P.font_body(), 19, 860.0)
		var ey := c.y + 12.0
		for el in elines:
			P.draw_text_centered(self, P.font_body(), Vector2(c.x, ey), el, 19, P.INK_SOFT)
			ey += 28.0
		return

	# Subtle warm editorial gridlines & axis captions
	var pad := Vector2(86.0, 68.0)
	var inner := Rect2(UL_GRAPH_RECT.position + pad, UL_GRAPH_RECT.size - pad * 2.0)
	for gi in 5:
		var u := float(gi) / 4.0
		var gx := inner.position.x + u * inner.size.x
		var gy := inner.position.y + u * inner.size.y
		draw_line(Vector2(gx, inner.position.y), Vector2(gx, inner.end.y), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.45), 1.0)
		draw_line(Vector2(inner.position.x, gy), Vector2(inner.end.x, gy), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.45), 1.0)
	P.draw_text_centered(self, P.font_ui(), Vector2(inner.get_center().x, UL_GRAPH_RECT.end.y - 18.0), "UNSUPERVISED TF-IDF SEMANTIC DIMENSION 1  →", 13, P.INK_FAINT)
	P.draw_text(self, P.font_ui(), Vector2(UL_GRAPH_RECT.position.x + 22.0, UL_GRAPH_RECT.position.y + 30.0), "↑ SEMANTIC DIM 2", 13, P.INK_FAINT)

	# 1. Translucent Pastel Cluster Halos + Auto-Discovered Emergent Keyword Labels!
	var cl_cols := [P.LAVENDER, P.PEACH, P.PERIWINKLE, P.BUTTER, P.MINT, P.ROSE]
	var cl_deep := [P.LAVENDER_DEEP, P.PEACH_DEEP, P.PERIWINKLE_DEEP, P.BUTTER_DEEP, P.MINT_DEEP, P.ROSE_DEEP]
	for ci in clusters.size():
		var cl: Dictionary = clusters[ci]
		var cc := Vector2(inner.position.x + float(cl.get("cx", 0.5)) * inner.size.x, inner.position.y + float(cl.get("cy", 0.5)) * inner.size.y)
		var rad_x := maxf(72.0, float(cl.get("radius", 0.18)) * inner.size.x * 0.92)
		var rad_y := maxf(54.0, float(cl.get("radius", 0.18)) * inner.size.y * 0.92)
		var pcol: Color = cl_cols[ci % cl_cols.size()]
		var dcol: Color = cl_deep[ci % cl_deep.size()]
		draw_colored_polygon(P._ell(cc, rad_x, rad_y, 28), Color(pcol.r, pcol.g, pcol.b, 0.24))
		var ring := P._ell(cc, rad_x, rad_y, 28)
		ring.append(ring[0])
		draw_polyline(ring, Color(dcol.r, dcol.g, dcol.b, 0.34), 1.8, true)

		# Emergent unsupervised topic keyword pill at top of cluster!
		var klbl: String = str(cl.get("label", "Cluster"))
		var kw: float = P.font_ui().get_string_size(klbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 24.0
		var kr := Rect2(clampf(cc.x - kw * 0.5, inner.position.x, inner.end.x - kw), clampf(cc.y - rad_y - 14.0, UL_GRAPH_RECT.position.y + 12.0, UL_GRAPH_RECT.end.y - 44.0), kw, 26.0)
		P.draw_pill(self, kr, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.92), Color(dcol.r, dcol.g, dcol.b, 0.55), 1)
		P.draw_text_centered(self, P.font_ui(), kr.get_center(), klbl, 14, dcol)

	# 2. Plot Every Answered Question Dot (Mint ✓ = Correct, Dusty Rose × = Missed!)
	for i in vis_nodes.size():
		var nd: Dictionary = vis_nodes[i]
		var pt := _ul_node_screen_pos(nd)
		var ok: bool = bool(nd.get("was_correct", false))
		var active: bool = (i == _ul_hover_node or i == _ul_pinned_node)
		var r: float = 12.5 if active else 9.0
		var fill: Color = P.MINT if ok else P.ROSE
		var bd: Color = P.MINT_DEEP if ok else P.ROSE_DEEP
		if active:
			draw_circle(pt, r + 6.0, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.65))
		draw_circle(pt, r + 1.5, P.PAPER)
		draw_circle(pt, r, fill)
		draw_arc(pt, r, 0.0, TAU, 18, P.INK if active else bd, 2.2 if active else 1.8, true)
		P.draw_text_centered(self, P.font_ui(), pt, "✓" if ok else "×", 12 if not active else 15, P.INK)

	# 3. Clean Legend & Metadata Stamp (bottom-left and bottom-right of graph)
	var leg_y := UL_GRAPH_RECT.end.y - 24.0
	draw_circle(Vector2(UL_GRAPH_RECT.position.x + 32.0, leg_y), 7.0, P.MINT)
	draw_arc(Vector2(UL_GRAPH_RECT.position.x + 32.0, leg_y), 7.0, 0.0, TAU, 14, P.MINT_DEEP, 1.6, true)
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.position.x + 46.0, leg_y + 5.0), "Answered Correctly", 14, P.INK_SOFT)
	draw_circle(Vector2(UL_GRAPH_RECT.position.x + 196.0, leg_y), 7.0, P.ROSE)
	draw_arc(Vector2(UL_GRAPH_RECT.position.x + 196.0, leg_y), 7.0, 0.0, TAU, 14, P.ROSE_DEEP, 1.6, true)
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.position.x + 210.0, leg_y + 5.0), "Missed  •  Hover any dot to inspect", 14, P.INK_SOFT)

	var stamp := ("SAMPLE PREVIEW (NOT SAVED)  •  " if ul_sample_mode else "Last clustered: ") + str(snap.get("trained_at", ""))
	var stw := P.font_body().get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	P.draw_text(self, P.font_body(), Vector2(UL_GRAPH_RECT.end.x - stw - 24.0, leg_y + 5.0), stamp, 13, P.INK_FAINT)

	# 4. Floating Pastel Inspection Tooltip for Hovered / Pinned Dot!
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
