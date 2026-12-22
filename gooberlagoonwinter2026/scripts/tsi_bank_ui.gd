extends Control
## TRIVIA SURVIVAL ISLAND — Pastel Interactive Question Bank Browser!
## Browse the entire 1,400-question flat corpus, filter by All / Unanswered / Answered
## and source provenance, search live, click any question to record today's day_seen
## and reveal its 4 shuffled choices, and click a choice to record your local answer.

signal closed
signal hints_changed

const UI := preload("res://scripts/ui_kit.gd")
const P := preload("res://scripts/tsi_pastel_theme.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")

const SOURCE_MODES := [
	{"id": "", "label": "All Sources"},
	{"id": "ai_authored", "label": "AI-Authored"},
	{"id": "open_trivia_db", "label": "Open Trivia DB"},
	{"id": "the_trivia_api", "label": "The Trivia API"},
]

const LIST_RECT := Rect2(56.0, 168.0, 1466.0, 650.0)
const SCROLL_TRACK := Rect2(1534.0, 168.0, 14.0, 650.0)
const BACK_RECT := Rect2(56.0, 28.0, 142.0, 48.0)
const TAB_RECTS := [
	Rect2(56.0, 104.0, 174.0, 46.0),   # All
	Rect2(240.0, 104.0, 222.0, 46.0),  # Unanswered
	Rect2(472.0, 104.0, 186.0, 46.0),  # Answered
]
const SOURCE_RECT := Rect2(674.0, 104.0, 266.0, 46.0)
const SEARCH_RECT := Rect2(956.0, 104.0, 592.0, 46.0)
const CLEAR_RECT := Rect2(1504.0, 108.0, 38.0, 38.0)

const CARD_GAP := 12.0
const PAD_X := 24.0

var bank = null                       # TsiQuestionBank instance (shared or owned)
var filter_mode: String = "all"       # "all" | "unanswered" | "answered"
var source_idx: int = 0
var search_text: String = ""
var search_focused: bool = false

var _items: Array = []                # filtered raw question Dictionaries
var _prepared_cache: Dictionary = {}  # qid -> prepared question Dictionary (deterministic shuffle)
var _expanded: Dictionary = {}        # qid -> true if currently opened
var _session_pinned: Dictionary = {}  # qid -> true (keeps just-answered card visible on Unanswered tab)
var _card_ys: PackedFloat32Array = PackedFloat32Array()
var _card_hs: PackedFloat32Array = PackedFloat32Array()
var _content_h: float = 0.0

var scroll_y: float = 0.0
var _scroll_target: float = 0.0
var _sel_idx: int = 0                 # keyboard/gamepad focused card index
var _choice_sel: int = -1             # 0..3 when navigating choices inside an expanded card
var _hover_card: int = -1
var _hover_choice: int = -1
var _hover_ctrl: String = ""          # "back" | "tab0" | "tab1" | "tab2" | "source" | "search" | "clear"
var _dragging_scroll: bool = false
var _drag_offset: float = 0.0
var _stats: Dictionary = {}
var _feedback_t: Dictionary = {}      # qid -> timestamp of last answer click (for gentle pop)
var _list_clip: Control               # hardware-clipped viewport for scrollable cards


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_list_clip = Control.new()
	_list_clip.clip_contents = true
	_list_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_clip.draw.connect(_draw_cards_clipped)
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
	_session_pinned.clear()
	_choice_sel = -1
	_rebuild_list(true)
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
	if _sel_idx >= 0 and _sel_idx < _items.size():
		var qid: String = str((_items[_sel_idx] as Dictionary).get("id", ""))
		if _expanded.has(qid):
			return [["nav", "Pick A–D / Move"], ["confirm", "Answer" if _choice_sel >= 0 else "Collapse"], ["cancel", "Collapse / Back"]]
	return [["nav", "Scroll questions"], ["confirm", "Reveal 4 choices"], ["cancel", "Back"]]


# ------------------------------------------------------------------ data & layout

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
	var src_want: String = str((SOURCE_MODES[source_idx] as Dictionary)["id"])
	var needle: String = search_text.strip_edges().to_lower()
	_items.clear()
	for q in all_qs:
		var qd: Dictionary = q
		var qid: String = str(qd.get("id", ""))
		if src_want != "" and str(qd.get("source_type", "")) != src_want:
			continue
		var ans_done: bool = bank.is_answered(qid)
		if filter_mode == "answered" and not ans_done:
			continue
		if filter_mode == "unanswered" and ans_done and not _session_pinned.has(qid):
			continue
		if needle != "":
			var hay: String = (str(qd.get("question", "")) + " " + str(qd.get("source_detail", "")) + " " + str(qd.get("source_date", "")) + " " + qid).to_lower()
			if not hay.contains(needle):
				continue
		_items.append(qd)
	_recompute_heights()
	if reset_scroll:
		scroll_y = 0.0
		_scroll_target = 0.0
		_sel_idx = 0 if not _items.is_empty() else -1
		_choice_sel = -1
	else:
		_sel_idx = clampi(_sel_idx, 0, maxi(0, _items.size() - 1)) if not _items.is_empty() else -1
		_clamp_scroll()
	queue_redraw()


func _card_height_for(qd: Dictionary) -> float:
	var qid: String = str(qd.get("id", ""))
	var qtext: String = str(qd.get("question", ""))
	var f_q: Font = P.font_body()
	var lines: PackedStringArray = P.wrap_text(qtext, f_q, 23, LIST_RECT.size.x - 190.0)
	var q_h: float = maxf(30.0, float(lines.size()) * 29.0)
	var base_h: float = 20.0 + q_h + 44.0
	if not _expanded.has(qid):
		return base_h
	# Expanded: 2x2 grid of 4 pastel choices + local record footer bar
	var prep: Dictionary = _get_prepared(qd)
	var choices: Array = prep.get("choices", [])
	var max_choice_lines: int = 1
	var col_w: float = (LIST_RECT.size.x - PAD_X * 2.0 - 18.0) * 0.5 - 64.0
	for ch in choices:
		var cl: PackedStringArray = P.wrap_text(str(ch), f_q, 20, col_w)
		if cl.size() > max_choice_lines:
			max_choice_lines = cl.size()
	var row_h: float = 54.0 if max_choice_lines <= 1 else (54.0 + float(max_choice_lines - 1) * 24.0)
	return base_h + 14.0 + row_h * 2.0 + 12.0 + 38.0


func _recompute_heights() -> void:
	var n: int = _items.size()
	_card_ys.resize(n)
	_card_hs.resize(n)
	var y: float = 8.0
	for i in n:
		_card_ys[i] = y
		var h: float = _card_height_for(_items[i] as Dictionary)
		_card_hs[i] = h
		y += h + CARD_GAP
	_content_h = maxf(0.0, y + 12.0)
	_clamp_scroll()


func _max_scroll() -> float:
	return maxf(0.0, _content_h - LIST_RECT.size.y)


func _clamp_scroll() -> void:
	var ms: float = _max_scroll()
	scroll_y = clampf(scroll_y, 0.0, ms)
	_scroll_target = clampf(_scroll_target, 0.0, ms)


func _ensure_visible(idx: int) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var top: float = _card_ys[idx] - 10.0
	var bot: float = _card_ys[idx] + _card_hs[idx] + 14.0
	if top < _scroll_target:
		_scroll_target = top
	elif bot > _scroll_target + LIST_RECT.size.y:
		_scroll_target = bot - LIST_RECT.size.y
	_clamp_scroll()


func _choice_rects_for(card_r: Rect2, qd: Dictionary) -> Array:
	var qtext: String = str(qd.get("question", ""))
	var f_q: Font = P.font_body()
	var lines: PackedStringArray = P.wrap_text(qtext, f_q, 23, LIST_RECT.size.x - 190.0)
	var q_h: float = maxf(30.0, float(lines.size()) * 29.0)
	var top_y: float = card_r.position.y + 20.0 + q_h + 44.0 + 8.0
	var gap_x: float = 16.0
	var gap_y: float = 12.0
	var col_w: float = (card_r.size.x - PAD_X * 2.0 - gap_x) * 0.5
	var avail_h: float = card_r.end.y - 38.0 - top_y
	var row_h: float = maxf(50.0, (avail_h - gap_y) * 0.5)
	var out: Array = []
	for ci in 4:
		var col_i: int = ci % 2
		var row_i: int = ci / 2
		var rx: float = card_r.position.x + PAD_X + float(col_i) * (col_w + gap_x)
		var ry: float = top_y + float(row_i) * (row_h + gap_y)
		out.append(Rect2(rx, ry, col_w, row_h))
	return out


# ------------------------------------------------------------------ actions

func toggle_card(idx: int, from_pad: bool = false) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var qd: Dictionary = _items[idx]
	var qid: String = str(qd.get("id", ""))
	if _expanded.has(qid):
		_expanded.erase(qid)
		_choice_sel = -1
		UI.play_ui("back")
	else:
		_expanded[qid] = true
		# Record day_seen locally the moment the user opens the question!
		bank.record_seen(qid, true)
		_stats = bank.stats()
		_choice_sel = 0 if from_pad else -1
		UI.play_ui("open")
	_recompute_heights()
	_ensure_visible(idx)
	hints_changed.emit()
	queue_redraw()


func answer_card(idx: int, choice_idx: int, clear_focus: bool = true) -> void:
	if idx < 0 or idx >= _items.size():
		return
	var qd: Dictionary = _items[idx]
	var qid: String = str(qd.get("id", ""))
	var prep: Dictionary = _get_prepared(qd)
	var choices: Array = prep.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return
	var chosen: String = str(choices[choice_idx])
	var correct: String = str(prep.get("answer", ""))
	var rec: Dictionary = bank.record_answer(qid, chosen, correct, true)
	_session_pinned[qid] = true
	_feedback_t[qid] = Game.now()
	if clear_focus:
		_choice_sel = -1
	_stats = bank.stats()
	if bool(rec.get("was_correct", false)):
		UI.play_ui("confirm")
	else:
		UI.play_ui("back")
	_recompute_heights()
	queue_redraw()


func set_filter(mode_name: String) -> void:
	if filter_mode == mode_name:
		return
	filter_mode = mode_name
	_session_pinned.clear()
	UI.play_ui("move")
	_rebuild_list(true)


func cycle_source() -> void:
	source_idx = (source_idx + 1) % SOURCE_MODES.size()
	UI.play_ui("move")
	_rebuild_list(true)


# ------------------------------------------------------------------ gamepad / keyboard nav

func nav(a: String) -> void:
	if search_focused:
		return
	if _items.is_empty():
		return
	var qid: String = str((_items[_sel_idx] as Dictionary).get("id", "")) if (_sel_idx >= 0 and _sel_idx < _items.size()) else ""
	var is_open: bool = qid != "" and _expanded.has(qid)
	match a:
		"nav_up":
			if is_open and _choice_sel >= 2:
				_choice_sel -= 2
				UI.play_ui("move")
			elif _sel_idx > 0:
				_sel_idx -= 1
				_choice_sel = -1
				_ensure_visible(_sel_idx)
				UI.play_ui("move")
		"nav_down":
			if is_open and _choice_sel >= 0 and _choice_sel < 2:
				_choice_sel += 2
				UI.play_ui("move")
			elif _sel_idx < _items.size() - 1:
				_sel_idx += 1
				_choice_sel = -1
				_ensure_visible(_sel_idx)
				UI.play_ui("move")
		"nav_left":
			if is_open:
				_choice_sel = 0 if _choice_sel < 0 else maxi(0, _choice_sel - 1)
				UI.play_ui("move")
			else:
				var order := ["all", "unanswered", "answered"]
				var oi := order.find(filter_mode)
				set_filter(order[posmod(oi - 1, order.size())])
		"nav_right":
			if is_open:
				_choice_sel = 0 if _choice_sel < 0 else mini(3, _choice_sel + 1)
				UI.play_ui("move")
			else:
				var order := ["all", "unanswered", "answered"]
				var oi := order.find(filter_mode)
				set_filter(order[posmod(oi + 1, order.size())])
	hints_changed.emit()
	queue_redraw()


func choose() -> void:
	if search_focused:
		search_focused = false
		hints_changed.emit()
		queue_redraw()
		return
	if _sel_idx < 0 or _sel_idx >= _items.size():
		return
	var qd: Dictionary = _items[_sel_idx]
	var qid: String = str(qd.get("id", ""))
	if _expanded.has(qid) and _choice_sel >= 0:
		answer_card(_sel_idx, _choice_sel, false)
	else:
		toggle_card(_sel_idx, true)


func cancel() -> void:
	if search_focused:
		search_focused = false
		hints_changed.emit()
		queue_redraw()
		return
	if _sel_idx >= 0 and _sel_idx < _items.size():
		var qid: String = str((_items[_sel_idx] as Dictionary).get("id", ""))
		if _expanded.has(qid):
			_expanded.erase(qid)
			_choice_sel = -1
			UI.play_ui("back")
			_recompute_heights()
			hints_changed.emit()
			queue_redraw()
			return
	close()


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not (e is InputEventKey) or not e.pressed:
		return
	var k := e as InputEventKey
	# Shortcut '/' focuses the search box!
	if not search_focused:
		if k.keycode == KEY_SLASH:
			search_focused = true
			get_viewport().set_input_as_handled()
			hints_changed.emit()
			queue_redraw()
			return
		if k.keycode == KEY_PAGEDOWN:
			_scroll_target += LIST_RECT.size.y * 0.85
			_clamp_scroll()
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_PAGEUP:
			_scroll_target -= LIST_RECT.size.y * 0.85
			_clamp_scroll()
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_HOME:
			_scroll_target = 0.0
			_clamp_scroll()
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_END:
			_scroll_target = _max_scroll()
			_clamp_scroll()
			get_viewport().set_input_as_handled()
			return
		return

	# While typing in the search box, swallow buffered actions so WASD/E/Space don't navigate!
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
	if k.unicode >= 32 and k.unicode < 127 and search_text.length() < 48:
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
	var frac: float = clampf(LIST_RECT.size.y / maxf(LIST_RECT.size.y, _content_h), 0.06, 1.0)
	var th: float = maxf(38.0, SCROLL_TRACK.size.y * frac)
	var ty: float = SCROLL_TRACK.position.y + (scroll_y / ms) * (SCROLL_TRACK.size.y - th)
	return Rect2(SCROLL_TRACK.position.x, ty, SCROLL_TRACK.size.x, th)


func _hit_card_at(q: Vector2) -> Array:
	# Returns [card_index, choice_index (-1 if card body/header)]
	if not LIST_RECT.has_point(q):
		return [-1, -1]
	var local_y: float = q.y - LIST_RECT.position.y + scroll_y
	var n: int = _items.size()
	if n == 0:
		return [-1, -1]
	# Binary search for the first card whose bottom > local_y
	var lo: int = 0
	var hi: int = n - 1
	var found: int = -1
	while lo <= hi:
		var mid: int = (lo + hi) / 2
		var cy: float = _card_ys[mid]
		var ch: float = _card_hs[mid]
		if local_y < cy:
			hi = mid - 1
		elif local_y > cy + ch:
			lo = mid + 1
		else:
			found = mid
			break
	if found < 0:
		return [-1, -1]
	var card_r := Rect2(LIST_RECT.position.x, LIST_RECT.position.y + _card_ys[found] - scroll_y, LIST_RECT.size.x, _card_hs[found])
	var qd: Dictionary = _items[found]
	var qid: String = str(qd.get("id", ""))
	if _expanded.has(qid):
		var crects: Array = _choice_rects_for(card_r, qd)
		for ci in crects.size():
			var cr: Rect2 = crects[ci]
			if cr.has_point(q):
				return [found, ci]
	return [found, -1]


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var q: Vector2 = _design(e.position)
		if _dragging_scroll:
			var tr := _thumb_rect()
			var travel: float = maxf(1.0, SCROLL_TRACK.size.y - tr.size.y)
			var u: float = clampf((q.y - _drag_offset - SCROLL_TRACK.position.y) / travel, 0.0, 1.0)
			_scroll_target = u * _max_scroll()
			scroll_y = _scroll_target
			queue_redraw()
			return
		_hover_ctrl = ""
		if BACK_RECT.has_point(q):
			_hover_ctrl = "back"
		elif (TAB_RECTS[0] as Rect2).has_point(q):
			_hover_ctrl = "tab0"
		elif (TAB_RECTS[1] as Rect2).has_point(q):
			_hover_ctrl = "tab1"
		elif (TAB_RECTS[2] as Rect2).has_point(q):
			_hover_ctrl = "tab2"
		elif SOURCE_RECT.has_point(q):
			_hover_ctrl = "source"
		elif search_text != "" and CLEAR_RECT.has_point(q):
			_hover_ctrl = "clear"
		elif SEARCH_RECT.has_point(q):
			_hover_ctrl = "search"
		var hit := _hit_card_at(q)
		_hover_card = int(hit[0])
		_hover_choice = int(hit[1])
		queue_redraw()
	elif e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		var q: Vector2 = _design(mb.position)
		if not mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging_scroll = false
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_target -= 110.0
			_clamp_scroll()
			queue_redraw()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_target += 110.0
			_clamp_scroll()
			queue_redraw()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if Game.hud != null:
			Game.hud._title_ok()
		# Check scrollbar drag/jump
		var tr := _thumb_rect()
		if Rect2(SCROLL_TRACK.position - Vector2(6, 0), SCROLL_TRACK.size + Vector2(12, 0)).has_point(q) and _max_scroll() > 1.0:
			if tr.has_point(q):
				_dragging_scroll = true
				_drag_offset = q.y - tr.position.y
			else:
				var u: float = clampf((q.y - SCROLL_TRACK.position.y - tr.size.y * 0.5) / maxf(1.0, SCROLL_TRACK.size.y - tr.size.y), 0.0, 1.0)
				_scroll_target = u * _max_scroll()
				scroll_y = _scroll_target
			queue_redraw()
			return
		# Header & toolbar buttons
		if BACK_RECT.has_point(q):
			close()
			return
		if (TAB_RECTS[0] as Rect2).has_point(q):
			search_focused = false
			set_filter("all")
			return
		if (TAB_RECTS[1] as Rect2).has_point(q):
			search_focused = false
			set_filter("unanswered")
			return
		if (TAB_RECTS[2] as Rect2).has_point(q):
			search_focused = false
			set_filter("answered")
			return
		if SOURCE_RECT.has_point(q):
			search_focused = false
			cycle_source()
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
		var hit := _hit_card_at(q)
		var ci: int = int(hit[0])
		var chi: int = int(hit[1])
		if ci >= 0:
			_sel_idx = ci
			if chi >= 0:
				answer_card(ci, chi, true)
			else:
				toggle_card(ci, false)


func _process(delta: float) -> void:
	if not visible:
		return
	if absf(scroll_y - _scroll_target) > 0.4:
		scroll_y = lerpf(scroll_y, _scroll_target, minf(1.0, delta * 14.0))
	else:
		scroll_y = _scroll_target
	_sync_clip_rect()
	queue_redraw()
	_list_clip.queue_redraw()


func _sync_clip_rect() -> void:
	var fit := _fit()
	var tl: Vector2 = fit * LIST_RECT.position
	var br: Vector2 = fit * LIST_RECT.end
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
	_draw_toolbar(t)
	_draw_list_frame()
	_draw_scrollbar()
	_list_clip.queue_redraw()


func _draw_header() -> void:
	# Back pill
	var back_on := _hover_ctrl == "back"
	P.draw_pill(self, BACK_RECT, P.BUTTER if back_on else P.PAPER, P.INK if back_on else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), BACK_RECT.get_center(), "← Back", 22, P.INK)

	# Editorial serif title & caption
	P.draw_text(self, P.font_display(), Vector2(218.0, 56.0), "Question Bank", 40, P.INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var tot: int = int(_stats.get("total", 0))
	var ans_n: int = int(_stats.get("answered", 0))
	var un_n: int = int(_stats.get("unanswered", tot))
	var corr_n: int = int(_stats.get("correct", 0))
	var seen_n: int = int(_stats.get("seen", 0))
	var sub := "Browse all %s questions  •  Click any question to reveal its 4 choices" % P.fmt_int(tot)
	P.draw_text(self, P.font_body(), Vector2(220.0, 82.0), sub, 17, P.INK_SOFT)

	# Three airy pastel stat pills on the right
	var pill_defs := [
		{"text": "Answered  %s" % P.fmt_int(ans_n), "bg": P.PEACH_SOFT, "bd": P.PEACH, "col": P.PEACH_DEEP, "x": 990.0, "w": 176.0},
		{"text": "Unanswered  %s" % P.fmt_int(un_n), "bg": P.PERIWINKLE_SOFT, "bd": P.PERIWINKLE, "col": P.PERIWINKLE_DEEP, "x": 1178.0, "w": 200.0},
		{"text": ("Accuracy  %d%%" % int(round(float(corr_n) * 100.0 / float(ans_n)))) if ans_n > 0 else ("Seen  %s" % P.fmt_int(seen_n)),
			"bg": P.MINT_SOFT, "bd": P.MINT, "col": P.MINT_DEEP, "x": 1390.0, "w": 158.0},
	]
	for pd in pill_defs:
		var d: Dictionary = pd
		var r := Rect2(float(d["x"]), 28.0, float(d["w"]), 46.0)
		P.draw_pill(self, r, d["bg"] as Color, d["bd"] as Color, 2)
		P.draw_text_centered(self, P.font_ui(), r.get_center(), str(d["text"]), 18, d["col"] as Color)


func _draw_toolbar(t: float) -> void:
	var tot: int = int(_stats.get("total", 0))
	var ans_n: int = int(_stats.get("answered", 0))
	var un_n: int = int(_stats.get("unanswered", tot))
	var tabs := [
		{"id": "all", "label": "All (%s)" % P.fmt_int(tot), "bg": P.LAVENDER, "bd": P.LAVENDER_DEEP, "tc": P.INK},
		{"id": "unanswered", "label": "Unanswered (%s)" % P.fmt_int(un_n), "bg": P.PERIWINKLE, "bd": P.PERIWINKLE_DEEP, "tc": P.INK},
		{"id": "answered", "label": "Answered (%s)" % P.fmt_int(ans_n), "bg": P.PEACH, "bd": P.PEACH_DEEP, "tc": P.INK},
	]
	for ti in 3:
		var td: Dictionary = tabs[ti]
		var tr: Rect2 = TAB_RECTS[ti]
		var active: bool = filter_mode == str(td["id"])
		var hov: bool = _hover_ctrl == ("tab%d" % ti)
		var bg: Color = (td["bg"] as Color) if active else (P.PAPER_WARM if hov else P.PAPER)
		var bd: Color = (td["bd"] as Color) if active else (P.INK_SOFT if hov else P.BORDER_SOFT)
		P.draw_pill(self, tr, bg, bd, 2)
		P.draw_text_centered(self, P.font_ui(), tr.get_center(), str(td["label"]), 19, P.INK if active else P.INK_SOFT)

	# Source cycler pill
	var src_on := _hover_ctrl == "source" or source_idx > 0
	var src_lbl: String = "Source: " + str((SOURCE_MODES[source_idx] as Dictionary)["label"])
	P.draw_pill(self, SOURCE_RECT, P.MINT_SOFT if source_idx > 0 else (P.PAPER_WARM if src_on else P.PAPER), P.MINT_DEEP if source_idx > 0 else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), SOURCE_RECT.get_center(), src_lbl + " ▾", 18, P.MINT_DEEP if source_idx > 0 else P.INK_SOFT)

	# Search pill
	var s_bd: Color = P.LAVENDER_DEEP if search_focused else (P.INK_SOFT if _hover_ctrl == "search" else P.BORDER_SOFT)
	P.draw_pill(self, SEARCH_RECT, P.PAPER, s_bd, 2)
	# Soft magnifying glass icon
	var mc := Vector2(SEARCH_RECT.position.x + 26.0, SEARCH_RECT.get_center().y - 1.0)
	draw_arc(mc, 7.0, 0.0, TAU, 16, P.INK_SOFT, 2.2, true)
	draw_line(mc + Vector2(5.0, 5.0), mc + Vector2(10.0, 10.0), P.INK_SOFT, 2.4, true)
	var f_b: Font = P.font_body()
	var ty: float = SEARCH_RECT.get_center().y + f_b.get_ascent(19) * 0.36
	if search_text == "" and not search_focused:
		P.draw_text(self, f_b, Vector2(SEARCH_RECT.position.x + 48.0, ty), "Search questions, dates, or press [/]  (%s shown)" % P.fmt_int(_items.size()), 18, P.INK_FAINT)
	else:
		var caret := "|" if (search_focused and fposmod(t * 2.0, 1.0) < 0.55) else ""
		P.draw_text(self, f_b, Vector2(SEARCH_RECT.position.x + 48.0, ty), search_text + caret, 19, P.INK)
		# Result count on right side of search bar
		var cnt_s := "%d matches" % _items.size()
		var cw := f_b.get_string_size(cnt_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		P.draw_text(self, f_b, Vector2(CLEAR_RECT.position.x - cw - 12.0, ty), cnt_s, 16, P.INK_SOFT)
	if search_text != "":
		var cl_hov := _hover_ctrl == "clear"
		P.draw_pill(self, CLEAR_RECT, P.ROSE_SOFT if cl_hov else P.PAPER_ALT, P.ROSE if cl_hov else P.BORDER_SOFT, 1)
		P.draw_text_centered(self, P.font_ui(), CLEAR_RECT.get_center(), "×", 22, P.ROSE_DEEP if cl_hov else P.INK_SOFT)


func _draw_list_frame() -> void:
	# Soft frosted cotton tray behind the scrollable question cards
	var tray := Rect2(LIST_RECT.position - Vector2(10.0, 8.0), LIST_RECT.size + Vector2(36.0, 16.0))
	P.draw_card(self, tray, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.52), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.8), 26, 2, 0.06)


func _draw_cards_clipped() -> void:
	if not visible:
		return
	var ci: CanvasItem = _list_clip
	var t: float = Game.now()
	var fit := _fit()
	var sc := Vector2(fit.x.x, fit.y.y)
	# Transform design coords into _list_clip local coords (origin at LIST_RECT.position)
	ci.draw_set_transform_matrix(Transform2D(0.0, sc, 0.0, -LIST_RECT.position * sc))
	if _items.is_empty():
		var empty_msg := "No answered questions yet! Click any question in 'All' or 'Unanswered' to test yourself." if filter_mode == "answered" else "No questions match your current filter."
		P.draw_text_centered(ci, P.font_display(), LIST_RECT.get_center() + Vector2(0, -14), "Nothing here yet", 32, P.INK_SOFT)
		P.draw_text_centered(ci, P.font_body(), LIST_RECT.get_center() + Vector2(0, 26), empty_msg, 20, P.INK_FAINT)
		return

	var n: int = _items.size()
	var view_top: float = scroll_y - 40.0
	var view_bot: float = scroll_y + LIST_RECT.size.y + 40.0

	var lo: int = 0
	var hi: int = n - 1
	var first: int = n
	while lo <= hi:
		var mid: int = (lo + hi) / 2
		if _card_ys[mid] + _card_hs[mid] >= view_top:
			first = mid
			hi = mid - 1
		else:
			lo = mid + 1

	for i in range(first, n):
		var cy: float = _card_ys[i]
		if cy > view_bot:
			break
		var ch: float = _card_hs[i]
		var r := Rect2(LIST_RECT.position.x + 6.0, LIST_RECT.position.y + cy - scroll_y, LIST_RECT.size.x - 12.0, ch)
		_draw_single_card(ci, i, r, t)


func _draw_single_card(ci: CanvasItem, idx: int, r: Rect2, t: float) -> void:
	var qd: Dictionary = _items[idx]
	var qid: String = str(qd.get("id", ""))
	var is_open: bool = _expanded.has(qid)
	var is_hov: bool = _hover_card == idx
	var is_sel: bool = _sel_idx == idx
	var hist: Dictionary = bank.get_history(qid)
	var is_ans: bool = bool(hist.get("answered", false))
	var was_ok: bool = bool(hist.get("was_correct", false))
	var seen_day: String = str(hist.get("last_seen", ""))
	var ans_day: String = str(hist.get("answered_date", ""))
	var last_ans: String = str(hist.get("last_answer", ""))

	var bg: Color = P.PAPER
	if is_open:
		bg = Color("fffdf9")
	elif is_ans:
		bg = P.MINT_SOFT.lerp(P.PAPER, 0.62) if was_ok else P.ROSE_SOFT.lerp(P.PAPER, 0.62)
	elif is_hov:
		bg = P.PAPER_WARM
	var bd: Color = P.LAVENDER_DEEP if is_open else (P.PEACH_DEEP if is_sel else (P.LAVENDER if is_hov else P.BORDER_SOFT))
	var bw: int = 2 if (is_open or is_sel or is_hov) else 1
	P.draw_card(ci, r, bg, bd, 20, bw, 0.09)

	# Left accent ribbon bar (pastel status indicator)
	var strip_col: Color = P.MINT if (is_ans and was_ok) else (P.ROSE if is_ans else (P.BUTTER if seen_day != "" else P.PERIWINKLE))
	ci.draw_rect(Rect2(r.position.x + 8.0, r.position.y + 14.0, 5.0, r.size.y - 28.0), strip_col, true)

	# Question index pill (#1 .. #1400)
	var num_r := Rect2(r.position.x + 24.0, r.position.y + 16.0, 68.0, 30.0)
	P.draw_pill(ci, num_r, P.LAVENDER_SOFT, P.LAVENDER, 1)
	P.draw_text_centered(ci, P.font_ui(), num_r.get_center(), "#%d" % (idx + 1), 15, P.LAVENDER_DEEP)

	# Question text (always visible; answers remain hidden until expanded!)
	var f_q: Font = P.font_body()
	var q_lines: PackedStringArray = P.wrap_text(str(qd.get("question", "")), f_q, 23, LIST_RECT.size.x - 190.0)
	var qy: float = r.position.y + 38.0
	for ln in q_lines:
		P.draw_text(ci, f_q, Vector2(r.position.x + 106.0, qy), ln, 23, P.INK)
		qy += 29.0

	# Expand/collapse chevron badge on top-right
	var chev_r := Rect2(r.end.x - 54.0, r.position.y + 16.0, 34.0, 30.0)
	P.draw_pill(ci, chev_r, P.PAPER_ALT, P.BORDER_SOFT, 1)
	P.draw_text_centered(ci, P.font_ui(), chev_r.get_center(), "▴" if is_open else "▾", 18, P.INK_SOFT)

	# Metadata footer line beneath the question text
	var meta_y: float = r.position.y + 20.0 + maxf(30.0, float(q_lines.size()) * 29.0) + 18.0
	# Difficulty pearls (1..5)
	var diff: int = clampi(int(qd.get("difficulty", 3)), 1, 5)
	for di in 5:
		var dc: Color = P.TERRACOTTA if di < diff else P.BORDER_SOFT
		ci.draw_circle(Vector2(r.position.x + 112.0 + float(di) * 14.0, meta_y - 5.0), 4.5, dc)

	# Provenance text (source + date — deduplicated if date is already in source_detail!)
	var src_d: String = str(qd.get("source_detail", str(qd.get("source_type", ""))))
	var src_dt: String = str(qd.get("source_date", ""))
	var prov := ("%s  •  %s" % [src_d, src_dt]) if (src_dt != "" and not src_d.contains(src_dt)) else src_d
	P.draw_text(ci, P.font_body(), Vector2(r.position.x + 190.0, meta_y), prov, 15, P.INK_SOFT)

	# Right-aligned local status pill (hidden answers prompt / day seen / answered state)
	var status_txt := "Click to reveal 4 choices"
	var st_bg: Color = P.PERIWINKLE_SOFT
	var st_bd: Color = P.PERIWINKLE
	var st_tc: Color = P.PERIWINKLE_DEEP
	if is_ans:
		if was_ok:
			status_txt = "✓ Correct  •  Answered %s" % ans_day
			st_bg = P.MINT_SOFT
			st_bd = P.MINT
			st_tc = P.MINT_DEEP
		else:
			status_txt = "× Answered %s  •  Seen %s" % [ans_day, seen_day]
			st_bg = P.ROSE_SOFT
			st_bd = P.ROSE
			st_tc = P.ROSE_DEEP
	elif seen_day != "":
		status_txt = "Seen %s  •  Unanswered" % seen_day
		st_bg = P.BUTTER_SOFT
		st_bd = P.BUTTER
		st_tc = P.BUTTER_DEEP
	elif is_open:
		status_txt = "Pick an answer below"
		st_bg = P.LAVENDER_SOFT
		st_bd = P.LAVENDER
		st_tc = P.LAVENDER_DEEP
	var st_w: float = P.font_ui().get_string_size(status_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28.0
	var st_r := Rect2(r.end.x - st_w - 22.0, meta_y - 20.0, st_w, 28.0)
	P.draw_pill(ci, st_r, st_bg, st_bd, 1)
	P.draw_text_centered(ci, P.font_ui(), st_r.get_center(), status_txt, 15, st_tc)

	# ---- Expanded 4 Choices (ONLY drawn when this question has been clicked open!) ----
	if not is_open:
		return

	# Delicate divider hairline
	ci.draw_line(Vector2(r.position.x + PAD_X, meta_y + 14.0), Vector2(r.end.x - PAD_X, meta_y + 14.0), P.BORDER_SOFT, 1.5)

	var prep: Dictionary = _get_prepared(qd)
	var choices: Array = prep.get("choices", [])
	var correct_idx: int = int(prep.get("correct_index", -1))
	var crects: Array = _choice_rects_for(r, qd)
	var letters := ["A", "B", "C", "D"]
	var pop_since: float = t - float(_feedback_t.get(qid, -100.0))

	for opt_i in mini(4, choices.size()):
		var cr: Rect2 = crects[opt_i]
		var ch_txt: String = str(choices[opt_i])
		var is_chosen: bool = is_ans and ch_txt.strip_edges().to_lower() == last_ans.strip_edges().to_lower()
		var is_true: bool = opt_i == correct_idx
		var ch_hov: bool = (_hover_card == idx and _hover_choice == opt_i) or (is_sel and _choice_sel == opt_i)

		var c_bg: Color = P.PAPER_WARM if ch_hov else P.PAPER
		var c_bd: Color = P.LAVENDER_DEEP if ch_hov else P.BORDER_SOFT
		var badge_bg: Color = P.LAVENDER_SOFT
		var badge_tc: Color = P.LAVENDER_DEEP
		var tag_s: String = ""
		var tag_col: Color = P.MINT_DEEP

		if is_ans:
			if is_true:
				c_bg = P.MINT_SOFT
				c_bd = P.MINT_DEEP
				badge_bg = P.MINT
				badge_tc = P.INK
				tag_s = "✓ Correct" if is_chosen else "✓ Answer"
				tag_col = P.MINT_DEEP
			elif is_chosen:
				c_bg = P.ROSE_SOFT
				c_bd = P.ROSE_DEEP
				badge_bg = P.ROSE
				badge_tc = P.INK
				tag_s = "× Your pick"
				tag_col = P.ROSE_DEEP

		var draw_cr := cr
		if is_chosen and pop_since >= 0.0 and pop_since < 0.25:
			var bump: float = sin((pop_since / 0.25) * PI) * 3.0
			draw_cr = cr.grow(bump)

		P.draw_card(ci, draw_cr, c_bg, c_bd, 16, 2 if (ch_hov or is_chosen or (is_ans and is_true)) else 1, 0.05)

		# Letter medallion A/B/C/D
		var med_c := Vector2(draw_cr.position.x + 28.0, draw_cr.get_center().y)
		ci.draw_circle(med_c, 16.0, badge_bg)
		P.draw_text_centered(ci, P.font_ui(), med_c, letters[opt_i], 17, badge_tc)

		# Choice label (wrapped cleanly if long)
		var tag_reserve: float = 112.0 if tag_s != "" else 16.0
		var clines: PackedStringArray = P.wrap_text(ch_txt, f_q, 19, draw_cr.size.x - 56.0 - tag_reserve)
		var block_h: float = float(clines.size()) * 23.0
		var ly: float = draw_cr.get_center().y - block_h * 0.5 + 17.0
		for cl in clines:
			P.draw_text(ci, f_q, Vector2(draw_cr.position.x + 54.0, ly), cl, 19, P.INK)
			ly += 23.0

		if tag_s != "":
			var tw: float = P.font_ui().get_string_size(tag_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			P.draw_text(ci, P.font_ui(), Vector2(draw_cr.end.x - tw - 16.0, draw_cr.get_center().y + 5.0), tag_s, 15, tag_col)

	# Local tracking footer line inside the expanded card
	var rec_y: float = r.end.y - 13.0
	var first_day: String = str(hist.get("first_seen", seen_day))
	var times_n: int = int(hist.get("times_seen", 1))
	var rec_line: String
	if is_ans:
		rec_line = "Saved locally  •  Your answer: \"%s\" (%s)  •  First seen %s  •  Views: %d" % [last_ans, "Correct" if was_ok else "Incorrect", first_day, times_n]
	else:
		rec_line = "Saved locally  •  Day seen: %s  •  Views: %d  •  Click any option above to record your answer" % [first_day, times_n]
	P.draw_text(ci, P.font_body(), Vector2(r.position.x + PAD_X, rec_y), rec_line, 15, P.INK_SOFT)


func _draw_scrollbar() -> void:
	P.draw_pill(self, SCROLL_TRACK, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.65), P.BORDER_SOFT, 1)
	if _max_scroll() > 1.0:
		var tr := _thumb_rect()
		P.draw_pill(self, tr, P.PEACH if _dragging_scroll else P.LAVENDER, P.LAVENDER_DEEP if _dragging_scroll else Color(0, 0, 0, 0), 1)
