extends Control
## TRIVIA SURVIVAL ISLAND & JohnBOX Party Hub — Pastel Botanical Paradise Edition!
## Completely redesigned with its own sunlit watercolor pastel aesthetic, editorial
## typography, prominent "Start Game" hero card, an interactive "Question Bank" tab
## directly below Start Game (3,010 Jeopardy!-audited questions, double-click to reveal, local
## answer & day-seen tracking), and 4 pastel postcard mini-games.

signal back
signal hints_changed   # the footer's button hints changed; read hints()

const UI := preload("res://scripts/ui_kit.gd")
const P := preload("res://scripts/tsi_pastel_theme.gd")
const TSI_AUDIO := preload("res://scripts/tsi_audio.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")
const BANK_UI_CLS := preload("res://scripts/tsi_bank_ui.gd")
const BACK := 4          # sel value of the Back button
const FEATURED := 5      # sel value of the Start Game / Trivia Survival Island hero card
const BANK_TAB := 6      # sel value of the Question Bank tab directly below Start Game
const MCAT_TOGGLE := 7   # sel value of the Classic <-> MCAT MODE (CA) switcher pill

const CARD := Vector2(640, 158)
const FEAT := Rect2(146, 128, 1308, 194)
const MODE_BTN_RECT := Rect2(648, 265, 344, 44)
const BANK_RECT := Rect2(146, 334, 1308, 66)

const TMP0_LOBBY := preload("res://scripts/tmp0_lobby.gd")
const TMP0_CAST := preload("res://scripts/tmp0_cast.gd")
const TMP0_HOST := preload("res://scripts/tmp0_host.gd")
const REACT := 0.9       # seconds a card wobbles for (then its toy page opens)
const PAGES := ["res://scripts/jb_soup.gd", "res://scripts/jb_horse.gd", "res://scripts/jb_potato.gd", "res://scripts/jb_chat.gd"]
const LINE_T := 3.0      # seconds a card shows its line

const GAMES := [
	{"name": "Is It Soup?", "blurb": "The argument that ended Thanksgiving.", "col": "fee7df", "bd": "fbc1b1", "badge": "e49f8b", "pic": "soup",
		"lines": ["Cereal IS soup. Court adjourned.", "The ocean? Salty soup. Next.", "BUUURP. Objection noted."]},
	{"name": "Draw a Horse", "blurb": "From memory. In nine seconds.", "col": "e4f2fd", "bd": "b9dcf7", "badge": "7fb4e3", "pic": "horse",
		"lines": ["That's a table with feelings.", "Neigh? Nay.", "Five legs. Bold choice."]},
	{"name": "The Potato Knows", "blurb": "Lie to your friends. Not to the potato.", "col": "fff6d6", "bd": "fce49e", "badge": "dfb659", "pic": "potato",
		"lines": ["The potato is disappointed.", "LIAR! (The potato saw you.)", "It has many eyes. All on you."]},
	{"name": "Grandma's Group Chat", "blurb": "Autocorrect picks the winner.", "col": "ddf7ee", "bd": "a3e4cf", "badge": "69bfa3", "pic": "phone",
		"lines": ["OMG, Grandma sent 47 thumbs.", "\"Happy bathday, Dennis.\"", "WHY IS SHE TYPING AGAIN."]},
]

var sel := 0
var pokes: Array = [0, 0, 0, 0]
var _poked_at: Array = [-100.0, -100.0, -100.0, -100.0]
var _noises := {}
var lobby: Control       # tmp0_lobby.gd, built the first time it's chosen
var bank_ui: Control     # tsi_bank_ui.gd, built the first time Question Bank is chosen
var tsi_mode: String = "classic" # "classic" | "mcat"
var _banks_by_mode: Dictionary = {}
var shared_bank = null   # active mode's TsiQuestionBank so live counts stay synced
var page: Control        # the open toy page, if any
var pending := -1        # a poked card whose page opens when its wobble ends
var _pending_left := 0.0
var _pages := {}         # card index -> its page, built the first time
var _bank_stats: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _bank_for(p_mode: String):
	var nm: String = BANK_CLS.norm_mode(p_mode)
	if not _banks_by_mode.has(nm):
		_banks_by_mode[nm] = BANK_CLS.new("", nm)
	return _banks_by_mode[nm]


func set_tsi_mode(new_mode: String, play_sfx: bool = true) -> void:
	var nm: String = BANK_CLS.norm_mode(new_mode)
	if tsi_mode == nm and shared_bank != null:
		return
	tsi_mode = nm
	shared_bank = _bank_for(tsi_mode)
	shared_bank.load_seen()
	_bank_stats = shared_bank.stats()
	if lobby != null:
		lobby.bind_bank(shared_bank)
	if bank_ui != null:
		bank_ui.bind_bank(shared_bank)
	if play_sfx:
		UI.play_ui("open" if nm == "mcat" else "move")
	hints_changed.emit()
	queue_redraw()


func toggle_tsi_mode() -> void:
	set_tsi_mode("classic" if tsi_mode == "mcat" else "mcat", true)


func _ensure_bank() -> void:
	shared_bank = _bank_for(tsi_mode)
	shared_bank.load_seen()
	_bank_stats = shared_bank.stats()


func open() -> void:
	_ensure_bank()
	sel = FEATURED
	visible = true
	pending = -1
	if lobby != null:
		lobby.visible = false
	if bank_ui != null:
		bank_ui.visible = false
	if page != null:
		page.visible = false
	TSI_AUDIO.enter_mode("cabin", "")
	hints_changed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		TSI_AUDIO.leave_tsi()


func _exit_tree() -> void:
	TSI_AUDIO.leave_tsi()


func in_lobby() -> bool:
	return lobby != null and lobby.visible


func in_bank() -> bool:
	return bank_ui != null and bank_ui.visible


func in_page() -> bool:
	return page != null and page.visible


## The screen that gets the input instead of the menu (Question Bank, lobby, or a page).
func _sub() -> Control:
	if in_bank():
		return bank_ui
	if in_lobby():
		return lobby
	if in_page():
		return page
	return null


func hints() -> Array:
	if _sub() != null:
		return _sub().hints()
	var ok_lbl := "Play" if sel == FEATURED else ("Switch Mode" if sel == MCAT_TOGGLE else ("Open Question Bank" if sel == BANK_TAB else ("Back" if sel == BACK else "Poke it")))
	return [["nav", "Choose"], ["confirm", ok_lbl], ["cancel", "Back"]]


func nav(a: String) -> void:
	if _sub() != null:
		_sub().nav(a)
		return
	pending = -1   # moved away mid-wobble: no page
	var s := sel
	match a:
		"nav_left":
			if s == BANK_TAB:
				s = MCAT_TOGGLE
			elif s == MCAT_TOGGLE:
				s = FEATURED
			elif s < BACK and s % 2 == 1:
				s -= 1
		"nav_right":
			if s == FEATURED:
				s = MCAT_TOGGLE
			elif s == MCAT_TOGGLE:
				s = BANK_TAB
			elif s < BACK and s % 2 == 0:
				s += 1
		"nav_up":
			if s == FEATURED:
				pass
			elif s == MCAT_TOGGLE or s == BANK_TAB:
				s = FEATURED
			elif s < 2:
				s = FEATURED
			else:
				s = 2 if s == BACK else s - 2
		"nav_down":
			if s == FEATURED or s == MCAT_TOGGLE or s == BANK_TAB:
				s = 0
			elif s != BACK:
				s = s + 2 if s < 2 else BACK
	_select(s)


func _select(s: int) -> void:
	if s != sel:
		sel = s
		UI.play_ui("move")
		hints_changed.emit()


## Back / cancel: steps back inside sub-screens, otherwise leaves Trivia Survival Island.
func cancel() -> void:
	if _sub() != null:
		_sub().cancel()
	elif pending >= 0:
		pending = -1
	else:
		back.emit()


func choose() -> void:
	if _sub() != null:
		_sub().choose()
		return
	if sel == BACK:
		back.emit()
		return
	if sel == FEATURED:
		_open_lobby()
		return
	if sel == MCAT_TOGGLE:
		toggle_tsi_mode()
		return
	if sel == BANK_TAB:
		_open_bank()
		return
	pokes[sel] = int(pokes[sel]) + 1
	_poked_at[sel] = Game.now()
	Sfx.play_ex(_noise(sel), "SFX", 0.07, -2.0)
	pending = sel
	_pending_left = REACT


func _open_bank() -> void:
	pending = -1
	_ensure_bank()
	UI.play_ui("confirm")
	if bank_ui == null:
		bank_ui = BANK_UI_CLS.new()
		bank_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		bank_ui.bind_bank(shared_bank)
		add_child(bank_ui)
		bank_ui.closed.connect(func() -> void:
			_ensure_bank()
			sel = BANK_TAB
			hints_changed.emit()
			queue_redraw())
		bank_ui.mode_toggled.connect(func(nm: String) -> void:
			set_tsi_mode(nm, false))
		bank_ui.hints_changed.connect(func() -> void: hints_changed.emit())
	else:
		bank_ui.bind_bank(shared_bank)
	bank_ui.open()
	hints_changed.emit()


func _open_page(i: int) -> void:
	pending = -1
	if not _pages.has(i):
		var pg: Control = load(PAGES[i]).new()
		add_child(pg)
		pg.closed.connect(func() -> void:
			sel = i
			hints_changed.emit())
		pg.hints_changed.connect(func() -> void: hints_changed.emit())
		_pages[i] = pg
	page = _pages[i]
	UI.play_ui("open")
	page.open()
	hints_changed.emit()


func _open_lobby() -> void:
	pending = -1
	_ensure_bank()
	UI.play_ui("confirm")
	if lobby == null:
		lobby = TMP0_LOBBY.new()
		lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
		lobby.bind_bank(shared_bank)
		add_child(lobby)
		lobby.closed.connect(func() -> void:
			_ensure_bank()
			sel = FEATURED
			hints_changed.emit())
		lobby.mode_toggled.connect(func(nm: String) -> void:
			set_tsi_mode(nm, false))
		lobby.hints_changed.connect(func() -> void: hints_changed.emit())
	else:
		lobby.bind_bank(shared_bank)
	lobby.open()
	hints_changed.emit()


# ------------------------------------------------------------------ layout + mouse

## The screen is laid out at 1600x900 and scaled to fit.
func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600, 900) * k) * 0.5)


func _rect(i: int) -> Rect2:
	if i == BACK:
		return Rect2(600, 766, 400, 56)
	if i == FEATURED:
		return FEAT
	if i == MCAT_TOGGLE:
		return MODE_BTN_RECT
	if i == BANK_TAB:
		return BANK_RECT
	return Rect2(Vector2(146.0 + (i % 2) * 668.0, 416.0 + floorf(i / 2.0) * 172.0), CARD)


func _at(p: Vector2) -> int:
	var q: Vector2 = _fit().affine_inverse() * p
	if MODE_BTN_RECT.has_point(q):
		return MCAT_TOGGLE
	for i in 7:
		if _rect(i).has_point(q):
			return i
	return -1


func _input(e: InputEvent) -> void:
	if not visible or _sub() != null:
		return
	if e is InputEventKey and e.pressed and not e.echo:
		var kc: int = (e as InputEventKey).keycode
		if kc == KEY_M or kc == KEY_TAB:
			toggle_tsi_mode()
			get_viewport().set_input_as_handled()


func _gui_input(e: InputEvent) -> void:
	if _sub() != null:
		return
	if e is InputEventMouseMotion:
		var i := _at(e.position)
		if i >= 0:
			_select(i)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := _at(e.position)
		if i >= 0:
			if Game.hud != null:
				Game.hud._title_ok()   # swallow the click's own confirm press
			sel = i
			choose()


func _process(d: float) -> void:
	if not visible:
		return
	if pending >= 0 and _sub() == null:
		# capped per frame, so a long hitch can't skip the wobble
		_pending_left -= minf(d, 1.0 / 30.0)
		if _pending_left <= 0.0:
			_open_page(pending)
	if _sub() == null:
		queue_redraw()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if _sub() != null:
		return
	var t: float = Game.now()
	var fit := _fit()
	P.draw_pastel_backdrop(self, size, fit, t, false)
	draw_set_transform_matrix(fit)
	_logo(t)
	_featured(t, fit)
	_bank_tab(t, fit)
	for i in 4:
		if i != sel:
			_card(i, t, fit)
	if sel < 4:
		_card(sel, t, fit)
	draw_set_transform_matrix(fit)
	var r := _rect(BACK)
	var on := sel == BACK
	P.draw_pill(self, r, P.BUTTER if on else P.PAPER, P.INK if on else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), r.get_center(), "← Back to Goober Lagoon", 22, P.INK if on else P.INK_SOFT)


func _logo(t: float) -> void:
	var f: Font = P.font_display()
	var title_s := "TRIVIA SURVIVAL ISLAND"
	var fs := 52
	var tw := f.get_string_size(title_s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cy := 66.0 + sin(t * 1.4) * 1.8
	# Delicate botanical sparkles flanking the editorial title
	for s: float in [-1.0, 1.0]:
		var sx := 800.0 + s * (tw * 0.5 + 34.0)
		var sy := cy - 14.0
		draw_circle(Vector2(sx, sy), 6.0, P.PEACH)
		draw_circle(Vector2(sx + s * 16.0, sy - 6.0), 4.0, P.MINT)
		draw_circle(Vector2(sx + s * 14.0, sy + 8.0), 3.5, P.LAVENDER)
	# Warm cream lift + cocoa-plum editorial serif
	P.draw_text(self, f, Vector2(800.0 - tw * 0.5, cy + 2.0), title_s, fs, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.9))
	P.draw_text(self, f, Vector2(800.0 - tw * 0.5, cy), title_s, fs, P.INK)
	# Pastel ribbon pill beneath title
	var sub_r := Rect2(560.0, 84.0, 480.0, 30.0)
	P.draw_pill(self, sub_r, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.78), P.BORDER_SOFT, 1)
	P.draw_text_centered(self, P.font_ui(), sub_r.get_center(), "Pastel Party Edition  •  JohnBOX Collection", 16, P.INK_SOFT)


## The Start Game Hero Card (Trivia Survival Island lobby — Classic or MCAT Mode!)
func _featured(t: float, fit: Transform2D) -> void:
	var is_mcat := (tsi_mode == "mcat")
	var on := sel == FEATURED
	var m_on := sel == MCAT_TOGGLE
	var r := FEAT
	var sc := 1.015 if on else 1.0
	var x := fit * Transform2D(sin(t * 2.2) * 0.003 if on else 0.0, Vector2.ONE * sc, 0.0, r.get_center())
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	# Sunlit cotton paper card with seafoam-mint (Classic) or serene clinical periwinkle (MCAT Mode) wash!
	var accent_bd: Color = P.PERIWINKLE_DEEP if is_mcat else P.MINT_DEEP
	var accent_soft: Color = P.PERIWINKLE_SOFT if is_mcat else P.MINT_SOFT
	P.draw_card(self, b, P.PAPER, accent_bd if (on or m_on) else (P.PERIWINKLE if is_mcat else P.MINT), 28, 3 if (on or m_on) else 2, 0.14 if on else 0.09)
	P.draw_card(self, Rect2(b.position + Vector2(10, 10), Vector2(b.size.x - 20, b.size.y - 20)), accent_soft.lerp(P.PAPER, 0.48), Color(0, 0, 0, 0), 22, 0, 0.0)
	# Soft pastel decorative dots
	var dot_cols := [P.PERIWINKLE, P.MINT, P.LAVENDER, P.BUTTER, P.PEACH] if is_mcat else [P.PEACH, P.BUTTER, P.LAVENDER, P.MINT, P.PERIWINKLE]
	for k in 8:
		var dc: Color = dot_cols[k % dot_cols.size()]
		draw_circle(Vector2(-460.0 + float(k) * 130.0, -76.0 + sin(t * 1.3 + float(k)) * 5.0), 4.0, Color(dc.r, dc.g, dc.b, 0.55))
	# Pastel Host on the left (unobstructed!)
	TMP0_HOST.draw_host(self, x * Transform2D(0.0, Vector2(0.37, 0.37), 0.0, Vector2(-548, 18)), t, on, TMP0_HOST.PROUD)
	draw_set_transform_matrix(x)
	# Editorial eyebrow badge cleanly above "Start Game"
	var badge_r := Rect2(-446.0, -76.0, 224.0 if is_mcat else 128.0, 26.0)
	P.draw_pill(self, badge_r, P.PERIWINKLE if is_mcat else P.PEACH, P.PERIWINKLE_DEEP if is_mcat else P.PEACH_DEEP, 1)
	P.draw_text_centered(self, P.font_ui(), badge_r.get_center(), "🩺 MCAT MODE • CA PRE-MED" if is_mcat else "FEATURED", 13, P.INK)
	# Editorial hero text
	var hero_title := "Start Game — MCAT Mode" if is_mcat else "Start Game"
	P.draw_text(self, P.font_display(), Vector2(-446.0, -8.0), hero_title, 44 if is_mcat else 48, P.INK, HORIZONTAL_ALIGNMENT_LEFT, -1.0, true)
	var hero_sub := "California 515–528 AAMC MCAT Rigor  •  Flight MCAT-CA  •  C/P, CARS, B/B & P/S" if is_mcat else "1 to 12 passengers  •  Board Flight TSI-26  •  Deluxe 16-Character Cast"
	P.draw_text(self, P.font_body(), Vector2(-444.0, 24.0), hero_sub, 19 if is_mcat else 21, P.INK_SOFT)
	# Tactile Primary Start pill button
	var play_r := Rect2(-446.0, 40.0, 276.0, 44.0)
	P.draw_pill(self, play_r, P.BUTTER if on else (P.PERIWINKLE if is_mcat else P.MINT), P.INK if on else accent_bd, 2)
	P.draw_text_centered(self, P.font_ui(), play_r.get_center(), "✈  Board MCAT Flight" if is_mcat else "✈  Board Cabin Lobby", 20, P.INK)
	# Tactile Classic <-> MCAT MODE Switcher Pill directly beside Start Game!
	var mode_r := Rect2(-152.0, 40.0, 344.0, 44.0)
	var m_bg: Color = P.BUTTER if m_on else (P.PEACH_SOFT if is_mcat else P.PERIWINKLE_SOFT)
	var m_bd: Color = P.INK if m_on else (P.PEACH_DEEP if is_mcat else P.PERIWINKLE_DEEP)
	P.draw_pill(self, mode_r, m_bg, m_bd, 2)
	var m_txt := "🏝 Switch to Classic Trivia [M]" if is_mcat else "🩺 Switch to MCAT MODE (CA) [M]"
	P.draw_text_centered(self, P.font_ui(), mode_r.get_center(), m_txt, 17, P.INK)
	# Peeking cozy winter holiday friends along the right (Tusk-Tusk, Buddy, Flurry, Mallow!)
	var ids: Array = [8, 9, 10, 12]
	for k in ids.size():
		var id: int = ids[k]
		TMP0_CAST.draw(self, id, x * Transform2D(0.0, Vector2(0.62, 0.62), 0.0, Vector2(298.0 + k * 96.0, 14)), t, TMP0_CAST.HAPPY if on else TMP0_CAST.IDLE, fposmod(t + k * 0.3, 1.6))
	draw_set_transform_matrix(fit)


## Prominent "Question Bank" tab DIRECTLY BELOW Start Game!
func _bank_tab(t: float, fit: Transform2D) -> void:
	var is_mcat := (tsi_mode == "mcat")
	var on := sel == BANK_TAB
	var r := BANK_RECT
	var sc := 1.012 if on else 1.0
	var x := fit * Transform2D(0.0, Vector2.ONE * sc, 0.0, r.get_center())
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	var bar_bg: Color = (P.PERIWINKLE if on else P.PERIWINKLE_SOFT) if is_mcat else (P.PEACH if on else P.PEACH_SOFT)
	var bar_bd: Color = P.INK if on else (P.PERIWINKLE_DEEP if is_mcat else P.PEACH)
	P.draw_card(self, b, bar_bg, bar_bd, 24, 3 if on else 2, 0.13 if on else 0.08)

	# Drawn pastel book / archive medallion on the left
	var ic := Vector2(-606.0, 0.0)
	draw_circle(ic, 23.0, P.PAPER)
	draw_arc(ic, 23.0, 0.0, TAU, 24, P.PERIWINKLE_DEEP if is_mcat else P.PEACH_DEEP, 2.0, true)
	# Cute open-book icon inside medallion
	draw_colored_polygon(PackedVector2Array([ic + Vector2(-13, -7), ic + Vector2(0, -10), ic + Vector2(0, 9), ic + Vector2(-13, 11)]), P.LAVENDER_SOFT)
	draw_colored_polygon(PackedVector2Array([ic + Vector2(13, -7), ic + Vector2(0, -10), ic + Vector2(0, 9), ic + Vector2(13, 11)]), P.MINT_SOFT)
	draw_polyline(PackedVector2Array([ic + Vector2(-13, -7), ic + Vector2(0, -10), ic + Vector2(13, -7), ic + Vector2(13, 11), ic + Vector2(0, 9), ic + Vector2(-13, 11), ic + Vector2(-13, -7)]), P.INK, 2.0, true)
	draw_line(ic + Vector2(0, -10), ic + Vector2(0, 9), P.INK, 1.8, true)

	# Title & live local stats with generous editorial spacing
	P.draw_text(self, P.font_display(), Vector2(-564.0, 10.0), "MCAT Bank" if is_mcat else "Question Bank", 30, P.INK)
	var tot: int = int(_bank_stats.get("total", BANK_CLS.total_count(tsi_mode)))
	var ans_n: int = int(_bank_stats.get("answered", 0))
	var meta_s := "%s Audited MCAT Qs  •  %s Answered  •  2D & 3D UL Topic Atlas" % [P.fmt_int(tot), P.fmt_int(ans_n)] if is_mcat else "%s Questions  •  %s Answered  •  Double-click to reveal  •  UL Topic Map" % [P.fmt_int(tot), P.fmt_int(ans_n)]
	P.draw_text(self, P.font_body(), Vector2(-312.0, 7.0), meta_s, 18, P.INK if on else P.INK_SOFT)

	# Right-aligned interactive pill
	var btn_r := Rect2(442.0, -21.0, 188.0, 42.0)
	var pulse := sin(t * 3.0) * 2.0 if on else 0.0
	P.draw_pill(self, btn_r, P.BUTTER if on else P.PAPER, P.INK if on else (P.PERIWINKLE_DEEP if is_mcat else P.PEACH_DEEP), 2)
	P.draw_text_centered(self, P.font_ui(), btn_r.get_center() + Vector2(pulse, 0.0), "Browse MCAT →" if is_mcat else "Browse Bank →", 18, P.INK)
	draw_set_transform_matrix(fit)


func _card(i: int, t: float, fit: Transform2D) -> void:
	var g: Dictionary = GAMES[i]
	var r := _rect(i)
	var since: float = t - float(_poked_at[i])
	var rot := 0.0
	var off := Vector2.ZERO
	var sc := Vector2.ONE
	if i == sel:
		sc *= 1.022
		rot = sin(t * 2.5) * 0.008
	if since < REACT:
		var k := 1.0 - since / REACT
		match i:
			0:
				sc *= 1.0 + 0.09 * k * absf(sin(since * 14.0))
			1:
				off.y = -absf(sin(since * 12.0)) * 28.0 * k
				rot += sin(since * 12.0) * 0.09 * k
			2:
				off.x = sin(since * 42.0) * 18.0 * k
			_:
				sc *= Vector2(1.0 + sin(since * 24.0) * 0.09 * k, 1.0 - sin(since * 24.0) * 0.09 * k)
	var c := r.get_center() + off
	var card := fit * Transform2D(rot, sc, 0.0, c)
	draw_set_transform_matrix(card)
	var b := Rect2(-CARD * 0.5, CARD)
	var bg := Color(str(g["col"]))
	var bd := P.INK if i == sel else Color(str(g["bd"]))
	P.draw_card(self, b, bg, bd, 24, 3 if i == sel else 2, 0.13 if i == sel else 0.08)

	# Soft cream medallion behind each illustrated postcard icon
	draw_set_transform_matrix(card * Transform2D(0.0, Vector2(0.68, 0.68), 0.0, Vector2(-218, 0)))
	draw_circle(Vector2.ZERO, 92, P.PAPER)
	draw_arc(Vector2.ZERO, 92, 0.0, TAU, 36, Color(str(g["bd"])), 4.0, true)
	_pic(str(g["pic"]), Vector2.ZERO, since < REACT)
	draw_set_transform_matrix(card)

	var f: Font = P.font_display()
	var fs := 32
	while f.get_string_size(str(g["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 400.0:
		fs -= 2
	P.draw_text(self, f, Vector2(-118.0, -24.0), str(g["name"]), fs, P.INK)
	if since < LINE_T:
		var lines: Array = g["lines"]
		var line: String = lines[(int(pokes[i]) - 1) % lines.size()]
		var sb_r := Rect2(-120.0, -6.0, 418.0, 62.0)
		P.draw_card(self, sb_r, P.PAPER, P.INK, 16, 2, 0.06)
		P.draw_text_centered(self, P.font_ui(), sb_r.get_center(), line, 20, P.INK)
	else:
		P.draw_text(self, P.font_body(), Vector2(-118.0, 12.0), str(g["blurb"]), 19, P.INK_SOFT)
		var tag_r := Rect2(-118.0, 30.0, 178.0, 28.0)
		P.draw_pill(self, tag_r, P.PAPER, Color(str(g["bd"])), 1)
		P.draw_text_centered(self, P.font_ui(), tag_r.get_center(), "Postcard Mini-Game", 14, P.INK_SOFT)


func _eyes(c: Vector2, gap: float, r: float, shocked: bool) -> void:
	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(gap * s, 0)
		draw_circle(e, r + 2.5, P.INK)
		draw_circle(e, r, P.PAPER)
		draw_circle(e, r * (0.3 if shocked else 0.52), P.INK)


func _pic(kind: String, c: Vector2, shocked: bool) -> void:
	var t: float = Game.now()
	match kind:
		"soup":
			var bowl := PackedVector2Array()
			for k in 17:
				bowl.append(c + Vector2(cos(PI * k / 16.0) * 66.0, sin(PI * k / 16.0) * 58.0))
			draw_colored_polygon(bowl, P.PAPER_WARM)
			bowl.append(bowl[0])
			draw_polyline(bowl, P.INK, 5.0, true)
			draw_rect(Rect2(c + Vector2(-60, -8), Vector2(120, 14)), P.TERRACOTTA)
			_eyes(c + Vector2(0, 22), 22, 11, shocked)
			for k in 3:
				var sx := c.x - 30.0 + k * 30.0
				var pts := PackedVector2Array()
				for j in 9:
					pts.append(Vector2(sx + sin(t * 4.0 + j * 0.9 + k) * 6.0, c.y - 18.0 - j * 6.0))
				draw_polyline(pts, Color(P.PEACH.r, P.PEACH.g, P.PEACH.b, 0.9), 4.5, true)
		"horse":
			for lx: float in [-40.0, -22.0, 18.0, 34.0, 48.0]:
				draw_line(c + Vector2(lx, 16), c + Vector2(lx - 4, 66), P.INK, 6.0)
			draw_rect(Rect2(c + Vector2(-54, -22), Vector2(106, 42)), P.INK)
			draw_rect(Rect2(c + Vector2(-48, -16), Vector2(94, 30)), Color("e3b992"))
			draw_line(c + Vector2(40, -16), c + Vector2(58, -54), P.INK, 20.0)
			draw_line(c + Vector2(40, -16), c + Vector2(58, -54), Color("e3b992"), 12.0)
			draw_line(c + Vector2(-52, -14), c + Vector2(-76, 16), P.INK, 5.5)
			_eyes(c + Vector2(58, -54), 14, 10, shocked)
		"potato":
			var pot := PackedVector2Array()
			for k in 24:
				var a := TAU * k / 24.0
				pot.append(c + Vector2(cos(a) * (52.0 + sin(a * 3.0) * 5.0), sin(a) * (68.0 + cos(a * 2.0) * 5.0)))
			draw_colored_polygon(pot, Color("dfc196"))
			pot.append(pot[0])
			draw_polyline(pot, P.INK, 5.0, true)
			_eyes(c + Vector2(0, -16), 22, 15, shocked)
			draw_line(c + Vector2(-18, 28), c + Vector2(18, 22 if shocked else 28), P.INK, 5.0)
			for d: Vector2 in [Vector2(-28, 40), Vector2(24, 46), Vector2(6, -50)]:
				draw_circle(c + d, 4, Color("b48d63"))
		_:
			P.draw_card(self, Rect2(c + Vector2(-42, -74), Vector2(84, 148)), P.LAVENDER, P.INK, 16, 4, 0.0)
			draw_rect(Rect2(c + Vector2(-32, -60), Vector2(64, 114)), P.PERIWINKLE_SOFT)
			_eyes(c + Vector2(0, -32), 14, 9, shocked)
			draw_arc(c + Vector2(0, -8), 12, 0.2, PI - 0.2, 12, P.INK, 4.5)
			for k in 3:
				draw_circle(c + Vector2(-16.0 + k * 16.0, 34.0 + sin(t * 5.0 + k) * 3.0), 6, P.MINT_DEEP)


# ------------------------------------------------------------------ noises

const SR := 22050


## Built the first time each is needed.
func _noise(i: int) -> AudioStreamWAV:
	if not _noises.has(i):
		_noises[i] = _build_noise(i)
	return _noises[i]


func _build_noise(i: int) -> AudioStreamWAV:
	var durs: Array = [0.9, 1.0, 1.1, 0.9]
	var notes: Array = [233.0, 220.0, 208.0, 196.0]
	var dur: float = durs[i]
	var n := int(dur * SR)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var ph := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + i
	for k in n:
		var t := float(k) / SR
		var u := t / dur
		var f := 100.0
		var amp := 1.0
		match i:
			0:
				f = 92.0 - 34.0 * u + 9.0 * sin(TAU * 23.0 * t)
				amp = 0.55 + 0.45 * sin(TAU * 31.0 * t)
			1:
				f = (720.0 - 420.0 * u) * (1.0 + 0.16 * sin(TAU * 13.0 * t))
				amp = 0.75 + 0.25 * sin(TAU * 13.0 * t)
			2:
				var step := mini(int(u * 4.0), 3)
				f = notes[step]
				if step == 3:
					f *= 1.0 + 0.05 * sin(TAU * 6.0 * t)
				amp = minf(1.0, fposmod(u * 4.0, 1.0) * 14.0)
			_:
				f = 170.0 + 150.0 * absf(sin(TAU * 4.5 * t)) * (1.0 - u) + (900.0 if u > 0.78 else 0.0)
		ph += f / SR
		var x := 0.0
		match i:
			0:
				x = tanh(3.0 * sin(TAU * ph)) * 0.8 + rng.randf_range(-0.12, 0.12)
			2:
				x = sin(TAU * ph) * 0.6 + sin(TAU * ph * 2.0) * 0.3 + sin(TAU * ph * 3.0) * 0.2
			_:
				x = tanh(1.8 * sin(TAU * ph))
		var env := minf(1.0, t / 0.015) * minf(1.0, (dur - t) / 0.12)
		bytes.encode_s16(k * 2, int(clampf(x * amp * env * 0.55, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = bytes
	return w
