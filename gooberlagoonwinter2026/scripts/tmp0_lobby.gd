extends Control
## TRIVIA SURVIVAL ISLAND — Pastel Botanical Paradise Lobby!
## Pass the controller: players join one at a time with a 3-letter nickname
## (A-Z wheel, or typed on a keyboard) and a character from the pastel cast.
## 1 to 12 players. Includes a "Question Bank" tab directly below START!

signal closed          # left for the hub menu (the players are forgotten)
signal hints_changed   # the footer's button hints changed; read hints()

const UI := preload("res://scripts/ui_kit.gd")
const P := preload("res://scripts/tsi_pastel_theme.gd")
const CAST := preload("res://scripts/tmp0_cast.gd")
const HOST := preload("res://scripts/tmp0_host.gd")
const SFX := preload("res://scripts/tmp0_sfx.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")
const BANK_UI_CLS := preload("res://scripts/tsi_bank_ui.gd")

const TITLE := "Trivia Survival Island"
const MIN_PLAYERS := 1
const MAX_PLAYERS := 12
const ABC := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const START := 12      # lobby sel: 0..11 are the player slots
const BACK := 13
const BANK_BTN := 14   # Question Bank tab directly below START!
const OK_SLOT := 3     # name: letters 0..2, then OK
const PICK_COLS := 8
const CPS := 40.0      # host typing speed, characters per second
const AUTO_NEXT := 4.0 # greeting: seconds a finished line stays before moving on
const PLAYER_ROWS := ["Change name", "Change character", "Remove", "Done"]

var players: Array = []
var mode := "lobby"    # lobby | name | pick | player | leave | greet
var sel := 0           # lobby: slot 0..11, START, BACK, BANK_BTN
var letters: Array = [0, 0, 0]
var slot := 0          # name: 0..2 letters, OK_SLOT
var pick := 0          # pick: highlighted cast id
var row := 0           # player menu row; leave prompt: 0 Stay, 1 Leave
var edit := -1         # the player being named / edited; -1 = a new player
var greet_i := 0
var _recast := false   # pick screen is changing an existing player's character
var _last_grid := 0
var _fx := {}          # cast_id -> [mood, start time]: reactions
var _roll := [[0.0, 0], [0.0, 0], [0.0, 0]]   # letter wheel roll: [time, dir]
var _pick_t := 0.0     # when the highlighted character changed (it hops)
var _nope_t := -100.0  # when a taken character was tried
var _nope_by := ""
var _greet: Array = [] # [{"text", "cast", "mood"}]
var _say := ""
var _say_t0 := 0.0
var _said := 0
var _done_t := 0.0     # when the current line finished typing
var _blip_t := 0.0
var _wrap_key := ""
var _wrap_lines := PackedStringArray()
var _sfx = SFX.new()
var shared_bank = null
var bank_ui: Control = null
var _bank_stats: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func bind_bank(b) -> void:
	shared_bank = b
	_refresh_bank_stats()


func _refresh_bank_stats() -> void:
	if shared_bank == null:
		shared_bank = BANK_CLS.new()
	else:
		shared_bank.load_seen()
	_bank_stats = shared_bank.stats()


func in_bank() -> bool:
	return bank_ui != null and bank_ui.visible


func open() -> void:
	_refresh_bank_stats()
	visible = true
	if bank_ui != null:
		bank_ui.visible = false
	_set_mode("lobby")
	sel = players.size() if players.size() < MAX_PLAYERS else START
	_talk(HOST.line("back" if not players.is_empty() else "hello"))


func _open_bank() -> void:
	_refresh_bank_stats()
	UI.play_ui("confirm")
	if bank_ui == null:
		bank_ui = BANK_UI_CLS.new()
		bank_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		bank_ui.bind_bank(shared_bank)
		add_child(bank_ui)
		bank_ui.closed.connect(func() -> void:
			_refresh_bank_stats()
			hints_changed.emit()
			queue_redraw())
		bank_ui.hints_changed.connect(func() -> void: hints_changed.emit())
	else:
		bank_ui.bind_bank(shared_bank)
	bank_ui.open()
	hints_changed.emit()


## The roster the game will read (a copy).
func roster() -> Array:
	return players.duplicate(true)


func hints() -> Array:
	if in_bank():
		return bank_ui.hints()
	match mode:
		"name":
			return [["nav", "Letter / slot"], ["confirm", "Next"], ["cancel", "Back"]]
		"pick":
			return [["nav", "Choose"], ["confirm", "Pick"], ["cancel", "Back"]]
		"greet":
			return [["confirm", "Next"], ["cancel", "Skip"]]
	return [["nav", "Choose"], ["confirm", "Select"], ["cancel", "Back"]]


func nick() -> String:
	return ABC[int(letters[0])] + ABC[int(letters[1])] + ABC[int(letters[2])]


## Index of the player using character `id`, or -1.
func taken_by(id: int) -> int:
	for i in players.size():
		if int(players[i]["cast_id"]) == id:
			return i
	return -1


func _set_mode(m: String) -> void:
	mode = m
	hints_changed.emit()


func _react(id: int, mood: int) -> void:
	_fx[id] = [mood, Game.now()]


func _all_react(mood: int, except: int = -1) -> void:
	for p: Dictionary in players:
		if int(p["cast_id"]) != except:
			_react(int(p["cast_id"]), mood)


func _mood(id: int) -> Array:
	var f: Array = _fx.get(id, [CAST.IDLE, -100.0])
	var since: float = Game.now() - float(f[1])
	var dur := 2.2 if int(f[0]) == CAST.HAPPY else 1.6
	if since > dur:
		return [CAST.IDLE, 0.0]
	return [int(f[0]), since]


# ------------------------------------------------------------------ input

func nav(a: String) -> void:
	if in_bank():
		bank_ui.nav(a)
		return
	match mode:
		"lobby":
			_nav_lobby(a)
		"name":
			match a:
				"nav_up", "nav_down":
					if slot < OK_SLOT:
						_spin(slot, 1 if a == "nav_up" else -1)
				"nav_left":
					_slot_to(slot - 1)
				"nav_right":
					_slot_to(slot + 1)
		"pick":
			var p := pick
			var n := CAST.count()
			match a:
				"nav_left":
					p = pick - 1 if pick % PICK_COLS > 0 else pick
				"nav_right":
					p = pick + 1 if pick % PICK_COLS < PICK_COLS - 1 and pick + 1 < n else pick
				"nav_up":
					p = pick - PICK_COLS if pick >= PICK_COLS else pick
				"nav_down":
					p = pick + PICK_COLS if pick + PICK_COLS < n else pick
			_pick_to(p)
		"player":
			var r := row + (1 if a == "nav_down" else (-1 if a == "nav_up" else 0))
			_row_to(clampi(r, 0, PLAYER_ROWS.size() - 1))
		"leave":
			if a in ["nav_left", "nav_up"]:
				_row_to(0)
			else:
				_row_to(1)


func _nav_lobby(a: String) -> void:
	var n := _slots()
	var s := sel
	if sel < START:
		var col := sel % 6
		match a:
			"nav_left":
				if col > 0:
					s = sel - 1
			"nav_right":
				if col < 5 and sel + 1 < n:
					s = sel + 1
			"nav_up":
				if sel >= 6:
					s = sel - 6
			"nav_down":
				if sel < 6 and sel + 6 < n:
					s = sel + 6
				elif sel < 6 and n > 6:
					s = n - 1
				else:
					_last_grid = sel
					s = START
	elif sel == BANK_BTN:
		match a:
			"nav_up":
				s = START
			"nav_left":
				s = BACK
	else:
		match a:
			"nav_left":
				s = BACK
			"nav_right":
				s = START
			"nav_up":
				s = clampi(_last_grid, 0, n - 1)
			"nav_down":
				if sel == START:
					s = BANK_BTN
	_sel_to(s)


## Selectable grid slots: the players plus the "Add player" tile.
func _slots() -> int:
	return mini(players.size() + 1, MAX_PLAYERS)


func _sel_to(s: int) -> void:
	if s != sel:
		sel = s
		if s < START:
			_last_grid = s
		UI.play_ui("move")


func _slot_to(s: int) -> void:
	s = clampi(s, 0, OK_SLOT)
	if s != slot:
		slot = s
		_sfx.play("tick", -6.0)


func _pick_to(p: int) -> void:
	if p != pick:
		pick = p
		_pick_t = Game.now()
		UI.play_ui("move")


func _row_to(r: int) -> void:
	if r != row:
		row = r
		UI.play_ui("move")


func _spin(i: int, d: int) -> void:
	letters[i] = posmod(int(letters[i]) + d, ABC.length())
	_roll[i] = [Game.now(), d]
	_sfx.play("tick", -4.0)


func choose() -> void:
	if in_bank():
		bank_ui.choose()
		return
	match mode:
		"lobby":
			if sel < players.size():
				edit = sel
				row = 0
				_react(int(players[sel]["cast_id"]), CAST.HAPPY)
				UI.play_ui("confirm")
				_set_mode("player")
			elif sel < START:
				UI.play_ui("confirm")
				_begin_name(-1)
			elif sel == START:
				if players.size() >= MIN_PLAYERS:
					_begin_greet()
				else:
					_sfx.play("nope", -4.0)
					_talk(HOST.line("need_one"))
			elif sel == BANK_BTN:
				_open_bank()
			else:
				_ask_leave()
		"name":
			if slot < OK_SLOT:
				_slot_to(slot + 1)
			else:
				_name_done()
		"pick":
			_pick_done()
		"player":
			match row:
				0:
					UI.play_ui("confirm")
					_begin_name(edit)
				1:
					UI.play_ui("confirm")
					_begin_pick(true)
				2:
					_remove(edit)
				_:
					UI.play_ui("back")
					sel = edit
					_set_mode("lobby")
		"leave":
			if row == 1:
				_leave()
			else:
				UI.play_ui("back")
				_set_mode("lobby")
				_talk(HOST.line("back"))
		"greet":
			_greet_next()


## Back / cancel, one step at a time.
func cancel() -> void:
	if in_bank():
		bank_ui.cancel()
		return
	match mode:
		"lobby":
			_ask_leave()
		"name":
			if slot > 0:
				_slot_to(slot - 1)
			else:
				UI.play_ui("back")
				if edit >= 0:
					sel = edit
				_set_mode("lobby")
		"pick":
			UI.play_ui("back")
			if _recast:
				sel = edit
				_set_mode("lobby")
			else:
				slot = OK_SLOT
				_set_mode("name")
		"player", "leave":
			UI.play_ui("back")
			if mode == "player":
				sel = edit
			_set_mode("lobby")
		"greet":
			_greet_end()


## Keyboard typing for the name: A-Z fills the current slot and moves on.
func _input(e: InputEvent) -> void:
	if in_bank():
		return
	if mode != "name" or not is_visible_in_tree() or not (e is InputEventKey) or not e.pressed:
		return
	var k := e as InputEventKey
	var c := k.unicode
	if c >= 97 and c <= 122:
		c -= 32
	if c < 65 or c > 90:
		if k.keycode >= KEY_A and k.keycode <= KEY_Z and c == 0:
			c = int(k.keycode)
		else:
			return
	for a in Game.BUFFERED:
		if k.is_action_pressed(a):
			Game._held[a] = true
	get_viewport().set_input_as_handled()
	if k.echo:
		return
	type_letter(char(c))


func type_letter(ch: String) -> void:
	var i := ABC.find(ch.to_upper())
	if i < 0 or mode != "name":
		return
	if slot >= OK_SLOT:
		_sfx.play("nope", -10.0)
		return
	letters[slot] = i
	_roll[slot] = [Game.now(), 1]
	_sfx.play("type", -4.0)
	slot += 1


# ------------------------------------------------------------------ flow

func _begin_name(i: int) -> void:
	edit = i
	slot = 0
	if i >= 0:
		var s: String = str(players[i]["nick"])
		for k in 3:
			letters[k] = maxi(0, ABC.find(s[k]))
	else:
		letters = [0, 0, 0]
	_set_mode("name")


func _name_done() -> void:
	if edit >= 0:
		players[edit]["nick"] = nick()
		var id := int(players[edit]["cast_id"])
		_react(id, CAST.HAPPY)
		_sfx.play("pop", -4.0)
		sel = edit
		_set_mode("lobby")
		_talk(HOST.line("rename", nick(), CAST.cast_name(id)))
	else:
		UI.play_ui("confirm")
		_begin_pick(false)


func _begin_pick(recast: bool) -> void:
	_recast = recast
	_nope_t = -100.0
	if recast:
		pick = int(players[edit]["cast_id"])
	else:
		pick = 0
		while pick < CAST.count() - 1 and taken_by(pick) >= 0:
			pick += 1
	_pick_t = Game.now()
	_set_mode("pick")


func _pick_done() -> void:
	var owner := taken_by(pick)
	if owner >= 0 and not (_recast and owner == edit):
		_nope_t = Game.now()
		_nope_by = str(players[owner]["nick"])
		_react(pick, CAST.SCARED)
		_sfx.play("nope", -4.0)
		return
	_react(pick, CAST.HAPPY)
	_sfx.play("pop", -2.0)
	if _recast:
		players[edit]["cast_id"] = pick
		sel = edit
		_set_mode("lobby")
		_talk(HOST.line("recast", str(players[edit]["nick"]), CAST.cast_name(pick)))
		return
	players.append({"nick": nick(), "cast_id": pick})
	sel = players.size() if players.size() < MAX_PLAYERS else START
	_last_grid = mini(sel, players.size() - 1)
	_set_mode("lobby")
	if players.size() >= MAX_PLAYERS:
		_talk(HOST.line("full"))
	else:
		_talk(HOST.line("join", nick(), CAST.cast_name(pick)))


func _remove(i: int) -> void:
	var p: Dictionary = players[i]
	players.remove_at(i)
	_fx.erase(int(p["cast_id"]))
	_all_react(CAST.SCARED)
	_sfx.play("poof", -2.0)
	sel = mini(i, _slots() - 1)
	_last_grid = sel
	_set_mode("lobby")
	_talk(HOST.line("remove", str(p["nick"])) if not players.is_empty() else HOST.line("empty"))


func _ask_leave() -> void:
	if players.is_empty():
		_leave()
		return
	UI.play_ui("open")
	row = 0
	_all_react(CAST.SCARED)
	_set_mode("leave")
	_talk(HOST.line("leave_ask"))


func _leave() -> void:
	UI.play_ui("back")
	players.clear()
	_fx.clear()
	_set_mode("lobby")
	visible = false
	closed.emit()


## Start: the host greets everyone and invites players to browse the Question Bank while live rounds are built.
func _begin_greet() -> void:
	_greet = []
	_greet.append({"text": HOST.line("greet_intro"), "cast": -3, "mood": HOST.PROUD})
	for p: Dictionary in players:
		var id := int(p["cast_id"])
		_greet.append({"text": HOST.line("greet_player", str(p["nick"]), CAST.cast_name(id)), "cast": id, "mood": HOST.PROUD})
	var gag: Array = HOST.lines("greet_gag")
	for k in gag.size():
		_greet.append({"text": str(gag[k]), "cast": -2, "mood": HOST.PROUD if k == 0 else (HOST.SHOCKED if k == 1 else HOST.SHEEPISH)})
	_greet.append({"text": HOST.line("greet_outro"), "cast": -3, "mood": HOST.PROUD})
	greet_i = 0
	_sfx.play("organ", -3.0)
	_set_mode("greet")
	_greet_say()


func _greet_say() -> void:
	var g: Dictionary = _greet[greet_i]
	_talk(str(g["text"]))
	var c := int(g["cast"])
	if c >= 0:
		_react(c, CAST.HAPPY)
		_sfx.play("pop", -4.0)
	elif c == -2 and int(g["mood"]) == HOST.SHOCKED:
		_all_react(CAST.SCARED)
	elif c == -3:
		_all_react(CAST.HAPPY)
	if int(g["mood"]) == HOST.SHEEPISH and greet_i > 0 and int(_greet[greet_i - 1]["mood"]) != HOST.SHEEPISH:
		_sfx.play("sad", -3.0)


func _greet_next() -> void:
	if not _talk_done():
		_finish_talk()
		return
	greet_i += 1
	if greet_i >= _greet.size():
		_greet_end()
		return
	UI.play_ui("page")
	_greet_say()


func _greet_end() -> void:
	UI.play_ui("back")
	sel = START
	_set_mode("lobby")
	_talk(HOST.line("back"))


# ------------------------------------------------------------------ the host talking

func _talk(s: String) -> void:
	_say = s
	_say_t0 = Game.now()
	_said = 0


func _talk_done() -> bool:
	return _said >= _say.length()


func _finish_talk() -> void:
	_said = _say.length()
	_say_t0 = Game.now() - _say.length() / CPS - 0.01
	_done_t = Game.now()


func _process(_d: float) -> void:
	if not visible or in_bank():
		return
	var now: float = Game.now()
	var want := mini(int((now - _say_t0) * CPS), _say.length())
	if want > _said:
		var ch := _say[want - 1]
		_said = want
		if ch.to_upper() != ch.to_lower() and now - _blip_t > 0.11:
			_blip_t = now
			_sfx.blip()
		if _said >= _say.length():
			_done_t = now
	elif _talk_done():
		_sfx.warm()
		if mode == "greet" and now - _done_t > AUTO_NEXT:
			_greet_next()
	queue_redraw()


# ------------------------------------------------------------------ layout + mouse

func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600, 900) * k) * 0.5)


func _tile(i: int) -> Rect2:
	return Rect2(410.0 + (i % 6) * 196.0, 148.0 + floorf(i / 6.0) * 276.0, 178, 260)


func _btn(i: int) -> Rect2:
	if i == START:
		return Rect2(1150, 704, 420, 70)
	if i == BANK_BTN:
		return Rect2(1150, 782, 420, 46)
	return Rect2(410, 716, 300, 96)


func _box(i: int) -> Rect2:   # name: letter boxes and OK
	if i == OK_SLOT:
		return Rect2(1040, 390, 200, 130)
	return Rect2(470.0 + i * 180.0, 360, 150, 190)


func _arrow(i: int, up: bool) -> Rect2:
	var b := _box(i)
	return Rect2(b.position.x + 15, (b.position.y - 70) if up else (b.end.y + 10), 120, 60)


func _cell(i: int) -> Rect2:  # pick grid
	return Rect2(70.0 + (i % PICK_COLS) * 184.0, 150.0 + floorf(i / float(PICK_COLS)) * 250.0, 172, 236)


func _prow(i: int) -> Rect2:   # player menu rows
	return Rect2(560, 492.0 + i * 64.0, 480, 56)


func _lbtn(i: int) -> Rect2:   # leave prompt buttons
	return Rect2(480.0 + i * 340.0, 480, 300, 90)


func _design(p: Vector2) -> Vector2:
	return _fit().affine_inverse() * p


func _hit(q: Vector2) -> int:
	match mode:
		"lobby":
			for i in _slots():
				if _tile(i).has_point(q):
					return i
			for i in [START, BANK_BTN, BACK]:
				if _btn(i).has_point(q):
					return i
		"pick":
			for i in CAST.count():
				if _cell(i).has_point(q):
					return i
		"player":
			for i in PLAYER_ROWS.size():
				if _prow(i).has_point(q):
					return i
		"leave":
			for i in 2:
				if _lbtn(i).has_point(q):
					return i
		"name":
			for i in OK_SLOT + 1:
				if _box(i).has_point(q):
					return i
	return -1


func _gui_input(e: InputEvent) -> void:
	if in_bank():
		return
	if e is InputEventMouseMotion:
		var i := _hit(_design(e.position))
		if i < 0:
			return
		match mode:
			"lobby":
				_sel_to(i)
			"pick":
				_pick_to(i)
			"player", "leave":
				_row_to(i)
	elif e is InputEventMouseButton and e.pressed:
		var q := _design(e.position)
		if mode == "name" and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var b := _hit(q)
			if b >= 0 and b < OK_SLOT:
				slot = b
				_spin(b, 1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			return
		if e.button_index != MOUSE_BUTTON_LEFT:
			return
		if Game.hud != null:
			Game.hud._title_ok()
		if mode == "greet":
			choose()
			return
		if mode == "name":
			for k in OK_SLOT:
				for up: bool in [true, false]:
					if _arrow(k, up).has_point(q):
						slot = k
						_spin(k, 1 if up else -1)
						return
		var i := _hit(q)
		if i < 0:
			return
		match mode:
			"lobby":
				sel = i
			"pick":
				pick = i
			"player", "leave":
				row = i
			"name":
				slot = i
				if i < OK_SLOT:
					_sfx.play("tick", -6.0)
					return
		choose()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	if in_bank():
		return
	var t: float = Game.now()
	var fit := _fit()
	P.draw_pastel_backdrop(self, size, fit, t, false)
	draw_set_transform_matrix(fit)
	if mode == "greet":
		_draw_greet(t, fit)
		return
	_title(t)
	HOST.draw_host(self, fit * Transform2D(0.0, Vector2(0.88, 0.88), 0.0, Vector2(205, 592)), t, not _talk_done(), HOST.SHOCKED if mode == "leave" else HOST.PROUD)
	draw_set_transform_matrix(fit)
	_bubble(Rect2(22, 36, 372, 262), Vector2(205, 352), 24, false)
	for i in MAX_PLAYERS:
		if i != sel or mode != "lobby":
			_draw_tile(i, t, fit)
	if mode == "lobby" and sel < START:
		_draw_tile(sel, t, fit)
	draw_set_transform_matrix(fit)
	_draw_buttons()
	match mode:
		"name":
			_dim(0.55)
			_draw_name(t)
		"pick":
			_dim(0.68)
			_draw_pick(t, fit)
		"player":
			_dim(0.55)
			_draw_player(t, fit)
		"leave":
			_dim(0.55)
			_draw_leave()


func _dim(a: float = 0.56) -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.19, 0.30, a))
	draw_set_transform_matrix(_fit())


func _title(t: float) -> void:
	var f: Font = P.font_display()
	var y := 96.0 + sin(t * 1.4) * 1.5
	P.draw_text(self, f, Vector2(410.0, y + 2.0), TITLE, 54, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.9))
	P.draw_text(self, f, Vector2(410.0, y), TITLE, 54, P.INK)
	var n := players.size()
	var cnt := "%d / %d players" % [n, MAX_PLAYERS]
	var pill_r := Rect2(1356.0, 56.0, 214.0, 44.0)
	P.draw_pill(self, pill_r, P.BUTTER if n >= MAX_PLAYERS else P.PAPER, P.BUTTER_DEEP if n >= MAX_PLAYERS else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), pill_r.get_center(), cnt, 22, P.INK)


## Host speech bubble in sunlit stationery cotton paper.
func _bubble(r: Rect2, tail: Vector2, fs: int, big: bool) -> void:
	if _say == "":
		return
	var tip_base := Vector2(clampf(tail.x, r.position.x + 40, r.end.x - 40), r.end.y - 4)
	var tri := PackedVector2Array([tip_base + Vector2(-34, 0), tail, tip_base + Vector2(34, 0)])
	draw_colored_polygon(tri, P.PAPER)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2]]), P.LAVENDER_DEEP, 3.0, true)
	P.draw_card(self, r, P.PAPER, P.LAVENDER, 28, 2, 0.11)
	draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(3, -5), tri[1] + Vector2(0, -8), tri[2] + Vector2(-3, -5)]), P.PAPER)
	# Host name pill tag inside speech card
	var tag_r := Rect2(r.position.x + 22.0, r.position.y + 18.0, 172.0 if not big else 210.0, 32.0 if not big else 38.0)
	P.draw_pill(self, tag_r, P.LAVENDER_SOFT, P.LAVENDER, 1)
	P.draw_text_centered(self, P.font_display(), tag_r.get_center(), HOST.NAME, 18 if not big else 22, P.LAVENDER_DEEP)
	var f: Font = P.font_body()
	var lines := _wrap(_say, f, fs, r.size.x - 48.0)
	var left := _said
	var y := r.position.y + (84.0 if not big else 104.0)
	for ln in lines:
		if left <= 0:
			break
		P.draw_text(self, f, Vector2(r.position.x + 24.0, y), ln.substr(0, left), fs, P.INK)
		left -= ln.length() + 1
		y += fs * 1.28
	if _talk_done() and mode == "greet":
		var a := 0.6 + 0.4 * sin(Game.now() * 6.0)
		UI.draw_glyph(self, "confirm", r.end - Vector2(UI.glyph_width("confirm", 38) + 26, 36), 38, a)


func _wrap(s: String, f: Font, fs: int, w: float) -> PackedStringArray:
	var key := "%s|%d|%d" % [s, fs, int(w)]
	if key == _wrap_key:
		return _wrap_lines
	var out := PackedStringArray()
	var cur := ""
	for word in s.split(" "):
		var tryit := word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(tryit, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			out.append(cur)
			cur = word
		else:
			cur = tryit
	out.append(cur)
	_wrap_key = key
	_wrap_lines = out
	return out


func _draw_tile(i: int, t: float, fit: Transform2D) -> void:
	var r := _tile(i)
	var on := mode == "lobby" and i == sel
	var c := r.get_center()
	var sc := 1.045 if on else 1.0
	var x := fit * Transform2D(sin(t * 2.5) * 0.008 if on else 0.0, Vector2(sc, sc), 0.0, c)
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	if i < players.size():
		var p: Dictionary = players[i]
		var id := int(p["cast_id"])
		var cc: Color = CAST.col(id)
		P.draw_card(self, b, P.PAPER, P.INK if on else cc.darkened(0.18), 24, 3 if on else 2, 0.14 if on else 0.08)
		P.draw_card(self, Rect2(b.position + Vector2(10, 10), Vector2(b.size.x - 20, 168)), cc.lightened(0.28), Color(0, 0, 0, 0), 18, 0, 0.0)
		var m := _mood(id)
		CAST.draw(self, id, x * Transform2D(0.0, Vector2(0.92, 0.92), 0.0, Vector2(0, -36)), t, int(m[0]), float(m[1]))
		draw_set_transform_matrix(x)
		_badge(Vector2(b.position.x + 24, b.position.y + 24), str(i + 1))
		P.draw_text_centered(self, P.font_display(), Vector2(0, b.end.y - 36), str(p["nick"]), 40, P.INK)
	elif i == players.size():
		var pulse := 0.5 + 0.5 * sin(t * 3.5)
		var bg := P.MINT_SOFT if on else Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.85)
		P.draw_card(self, b, bg, P.MINT_DEEP if on else P.MINT, 24, 3 if on else 2, 0.12 if on else 0.06)
		var pc := Vector2(0, -34)
		draw_circle(pc, 42.0 + (2.0 * pulse if on else 0.0), P.BUTTER if on else P.MINT_SOFT)
		draw_arc(pc, 42.0, 0.0, TAU, 28, P.MINT_DEEP, 2.5, true)
		draw_rect(Rect2(pc - Vector2(22, 5), Vector2(44, 10)), P.INK)
		draw_rect(Rect2(pc - Vector2(5, 22), Vector2(10, 44)), P.INK)
		P.draw_text_centered(self, P.font_display(), Vector2(0, b.end.y - 68), "Add", 28, P.INK)
		P.draw_text_centered(self, P.font_display(), Vector2(0, b.end.y - 34), "player", 28, P.INK)
	else:
		P.draw_card(self, b, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.42), Color(P.BORDER_SOFT.r, P.BORDER_SOFT.g, P.BORDER_SOFT.b, 0.65), 24, 1, 0.0)
		P.draw_text_centered(self, P.font_display(), Vector2(0, 6), str(i + 1), 36, P.INK_FAINT)


func _badge(c: Vector2, s: String) -> void:
	draw_circle(c, 16, P.BUTTER)
	draw_arc(c, 16, 0.0, TAU, 20, P.BUTTER_DEEP, 2.0, true)
	P.draw_text_centered(self, P.font_ui(), c, s, 17, P.INK)


func _draw_buttons() -> void:
	var ok := players.size() >= MIN_PLAYERS
	for i in [BACK, START, BANK_BTN]:
		var r := _btn(i)
		var on: bool = mode == "lobby" and sel == i
		var bg := P.PAPER
		var bd := P.BORDER_SOFT
		var tc := P.INK
		if i == START:
			if ok:
				bg = P.BUTTER if on else P.MINT
				bd = P.INK if on else P.MINT_DEEP
			else:
				bg = P.PAPER_ALT if not on else P.BUTTER_SOFT
				bd = P.BORDER_SOFT if not on else P.INK_SOFT
				tc = P.INK_SOFT if not on else P.INK
		elif i == BANK_BTN:
			bg = P.PEACH if on else P.PEACH_SOFT
			bd = P.INK if on else P.PEACH_DEEP
		else:
			bg = P.BUTTER if on else P.PAPER
			bd = P.INK if on else P.BORDER_SOFT
			tc = P.INK if on else P.INK_SOFT
		var x := _fit() * Transform2D(0.0, Vector2.ONE * (1.03 if on else 1.0), 0.0, r.get_center())
		draw_set_transform_matrix(x)
		var b := Rect2(-r.size * 0.5, r.size)
		P.draw_card(self, b, bg, bd, 24 if i != BANK_BTN else 20, 3 if on else 2, 0.12 if on else 0.07)
		if i == START:
			P.draw_text_centered(self, P.font_display(), Vector2(0, 0 if ok else -11), "START!", 34, tc)
			if not ok:
				P.draw_text_centered(self, P.font_body(), Vector2(0, 18), "Add a player first", 17, tc)
		elif i == BANK_BTN:
			var tot: int = int(_bank_stats.get("total", BANK_CLS.total_count()))
			var ans_n: int = int(_bank_stats.get("answered", 0))
			P.draw_text_centered(self, P.font_ui(), Vector2(0, 0), "Question Bank  •  %s / %s answered →" % [P.fmt_int(ans_n), P.fmt_int(tot)], 18, P.INK)
		else:
			P.draw_text_centered(self, P.font_ui(), Vector2(0, 0), "← Back", 28, tc)
	draw_set_transform_matrix(_fit())
	if players.size() < MAX_PLAYERS:
		P.draw_text_centered(self, P.font_ui(), Vector2(930, 750), "Pass the controller!", 22, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(930, 782), "1 to 12 players", 19, P.INK_SOFT)
	else:
		P.draw_text_centered(self, P.font_ui(), Vector2(930, 766), "The island lounge is full!", 22, P.MINT_DEEP)


# ---- name: the pastel letter wheel

func _draw_name(t: float) -> void:
	var pr := Rect2(250, 110, 1100, 680)
	P.draw_card(self, pr, P.PAPER, P.LAVENDER, 34, 3, 0.18)
	var who := edit + 1 if edit >= 0 else players.size() + 1
	var pill := Rect2(710, 140, 180, 38)
	P.draw_pill(self, pill, P.LAVENDER_SOFT, P.LAVENDER, 1)
	P.draw_text_centered(self, P.font_ui(), pill.get_center(), "PLAYER %d" % who, 20, P.LAVENDER_DEEP)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 224), "Make your 3-letter name!", 42, P.INK)
	var f: Font = P.font_display()
	for i in OK_SLOT + 1:
		var b := _box(i)
		var on := i == slot
		if i == OK_SLOT:
			var bg := P.BUTTER if on else P.MINT
			P.draw_card(self, b, bg, P.INK if on else P.MINT_DEEP, 26, 3 if on else 2, 0.12)
			P.draw_text_centered(self, f, b.get_center(), "OK", 50, P.INK)
			continue
		P.draw_card(self, b, P.BUTTER_SOFT if on else P.PAPER_ALT, P.INK if on else P.BORDER_SOFT, 22, 3 if on else 2, 0.08)
		var rl: Array = _roll[i]
		var since: float = t - float(rl[0])
		var dy := 0.0
		if since < 0.14:
			dy = (1.0 - since / 0.14) * 34.0 * float(rl[1])
		var ch := ABC[int(letters[i])]
		P.draw_text_centered(self, f, b.get_center() + Vector2(0, dy), ch, 108, P.INK)
		if on:
			var a := 0.45 + 0.45 * sin(t * 6.0)
			draw_rect(Rect2(b.position.x + 30, b.end.y - 18, 90, 6), Color(P.PEACH_DEEP.r, P.PEACH_DEEP.g, P.PEACH_DEEP.b, a))
		for up: bool in [true, false]:
			var ar := _arrow(i, up)
			var col := P.PEACH if on else P.PAPER_ALT
			var cx := ar.get_center()
			var tri := PackedVector2Array([cx + Vector2(-30, 14), cx + Vector2(30, 14), cx + Vector2(0, -16)]) if up else PackedVector2Array([cx + Vector2(-30, -14), cx + Vector2(30, -14), cx + Vector2(0, 16)])
			draw_colored_polygon(tri, col)
			tri.append(tri[0])
			draw_polyline(tri, P.INK if on else P.BORDER_SOFT, 2.5, true)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 694), "Up / down changes the letter.   Keyboard?  Just type it!", 22, P.INK_SOFT)


# ---- pick: the pastel character select

func _draw_pick(t: float, fit: Transform2D) -> void:
	var nk := nick() if not _recast else str(players[edit]["nick"])
	var hdr := Rect2(440, 48, 720, 66)
	P.draw_pill(self, hdr, P.PAPER, P.LAVENDER, 2)
	P.draw_text_centered(self, P.font_display(), hdr.get_center(), "%s, pick your character!" % nk, 36, P.INK)
	for i in CAST.count():
		if i != pick:
			_draw_cell(i, t, fit)
	_draw_cell(pick, t, fit)
	draw_set_transform_matrix(fit)
	var ir := Rect2(250, 666, 1100, 148)
	P.draw_card(self, ir, P.PAPER, P.LAVENDER, 28, 3, 0.16)
	if t - _nope_t < 1.8:
		P.draw_text_centered(self, P.font_display(), Vector2(800, 740), "Taken by %s! Pick another." % _nope_by, 38, P.ROSE_DEEP)
	else:
		P.draw_text_centered(self, P.font_display(), Vector2(800, 718), CAST.cast_name(pick), 38, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(800, 770), CAST.blurb(pick), 24, P.INK_SOFT)


func _draw_cell(i: int, t: float, fit: Transform2D) -> void:
	var r := _cell(i)
	var on := i == pick
	var owner := taken_by(i)
	var taken := owner >= 0 and not (_recast and owner == edit)
	var x := fit * Transform2D(0.0, Vector2.ONE * (1.06 if on else 1.0), 0.0, r.get_center())
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	var bg := CAST.col(i).lightened(0.28) if not taken else P.PAPER_ALT
	P.draw_card(self, b, bg, P.INK if on else P.BORDER_SOFT, 22, 3 if on else 2, 0.15 if on else 0.08)
	var m := _mood(i)
	var mood := int(m[0])
	var mt := float(m[1])
	if on and mood == CAST.IDLE and not taken:
		mood = CAST.HAPPY
		mt = t - _pick_t
	CAST.draw(self, i, x * Transform2D(0.0, Vector2(0.88, 0.88), 0.0, Vector2(0, -24)), t, mood, mt)
	draw_set_transform_matrix(x)
	var fs := 22
	var nm := CAST.cast_name(i)
	while P.font_ui().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 154.0:
		fs -= 1
	if taken:
		P.draw_card(self, b, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.45), Color(0, 0, 0, 0), 22, 0, 0.0)
		draw_set_transform_matrix(x * Transform2D(-0.18, Vector2(0.86, 0.86), 0.0, Vector2(0, 40)))
		P.draw_pill(self, Rect2(-66, -22, 132, 42), P.ROSE_SOFT, P.ROSE_DEEP, 2)
		P.draw_text_centered(self, P.font_ui(), Vector2.ZERO, "TAKEN", 24, P.ROSE_DEEP)
		draw_set_transform_matrix(x)
		P.draw_text_centered(self, P.font_ui(), Vector2(0, b.end.y - 24), "by " + str(players[owner]["nick"]), 20, P.INK_SOFT)
	else:
		P.draw_text_centered(self, P.font_ui(), Vector2(0, b.end.y - 24), nm, fs, P.INK)


# ---- a player's menu

func _draw_player(t: float, fit: Transform2D) -> void:
	var p: Dictionary = players[edit]
	var id := int(p["cast_id"])
	P.draw_card(self, Rect2(500, 120, 600, 680), P.PAPER, CAST.col(id).darkened(0.18), 34, 3, 0.18)
	draw_circle(Vector2(800, 260), 96.0, CAST.col(id).lightened(0.3))
	var m := _mood(id)
	CAST.draw(self, id, fit * Transform2D(0.0, Vector2(1.22, 1.22), 0.0, Vector2(800, 262)), t, int(m[0]), float(m[1]))
	draw_set_transform_matrix(fit)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 406), str(p["nick"]), 50, P.INK)
	P.draw_text_centered(self, P.font_body(), Vector2(800, 452), "as " + CAST.cast_name(id), 24, P.INK_SOFT)
	for i in PLAYER_ROWS.size():
		var r := _prow(i)
		var on := i == row
		var bg := P.BUTTER if on else P.PAPER_ALT
		var bd := P.INK if on else P.BORDER_SOFT
		if i == 2 and not on:
			bg = P.ROSE_SOFT
			bd = P.ROSE
		elif i == 3 and not on:
			bg = P.MINT_SOFT
			bd = P.MINT
		P.draw_pill(self, r, bg, bd, 2)
		P.draw_text_centered(self, P.font_ui(), r.get_center(), PLAYER_ROWS[i], 24, P.ROSE_DEEP if (i == 2 and not on) else P.INK)


# ---- leave prompt

func _draw_leave() -> void:
	P.draw_card(self, Rect2(400, 250, 800, 380), P.PAPER, P.ROSE, 34, 3, 0.18)
	P.draw_text_centered(self, P.font_display(), Vector2(800, 336), "Leave the lobby?", 46, P.INK)
	var n := players.size()
	P.draw_text_centered(self, P.font_body(), Vector2(800, 400), ("Your %d players will be forgotten." % n) if n != 1 else "Your player will be forgotten.", 24, P.INK_SOFT)
	for i in 2:
		var r := _lbtn(i)
		var on := i == row
		var bg := P.BUTTER if on else (P.MINT_SOFT if i == 0 else P.ROSE_SOFT)
		var bd := P.INK if on else (P.MINT_DEEP if i == 0 else P.ROSE_DEEP)
		P.draw_pill(self, r, bg, bd, 2)
		P.draw_text_centered(self, P.font_display(), r.get_center(), "Stay" if i == 0 else "Leave", 32, P.INK)


# ---- the Start greeting

func _draw_greet(t: float, fit: Transform2D) -> void:
	var g: Dictionary = _greet[greet_i]
	var c := int(g["cast"])
	# sunlit pastel spotlight beam
	var sp := Vector2(1170, 600)
	for k in 5:
		draw_colored_polygon(CAST._ell(sp + Vector2(0, 120), 260.0 - k * 30.0, 60.0 - k * 7.0, 32), Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.12 + k * 0.04))
	draw_colored_polygon(PackedVector2Array([Vector2(1050, 0), Vector2(1290, 0), Vector2(1430, 720), Vector2(910, 720)]), Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.18))
	HOST.draw_host(self, fit * Transform2D(0.0, Vector2(1.2, 1.2), 0.0, Vector2(330, 600)), t, not _talk_done(), int(g["mood"]))
	draw_set_transform_matrix(fit)
	_bubble(Rect2(560, 40, 1000, 290), Vector2(470, 380), 34, true)
	if c >= 0:
		var m := _mood(c)
		CAST.draw(self, c, fit * Transform2D(0.0, Vector2(2.0, 2.0), 0.0, Vector2(1170, 600)), t, int(m[0]), float(m[1]))
		draw_set_transform_matrix(fit)
		var who := -1
		for i in players.size():
			if int(players[i]["cast_id"]) == c:
				who = i
		if who >= 0:
			var np := Rect2(1030, 760, 280, 66)
			P.draw_pill(self, np, P.PAPER, P.BUTTER_DEEP, 2)
			P.draw_text_centered(self, P.font_display(), np.get_center(), str(players[who]["nick"]), 46, P.INK)
	else:
		var n := players.size()
		var gap := minf(150.0, 960.0 / maxf(1.0, n))
		var s := clampf(gap / 150.0, 0.55, 0.9)
		var x0 := 1080.0 - gap * (n - 1) * 0.5
		for i in n:
			var id := int(players[i]["cast_id"])
			var m := _mood(id)
			var pos := Vector2(x0 + i * gap, 640)
			CAST.draw(self, id, fit * Transform2D(0.0, Vector2(s, s), 0.0, pos), t, int(m[0]), float(m[1]))
			draw_set_transform_matrix(fit)
			P.draw_text_centered(self, P.font_display(), pos + Vector2(0, 108 * s + 24), str(players[i]["nick"]), int(30 * maxf(s, 0.78)), P.INK)
	# pastel progress pearls
	var total := _greet.size()
	for i in total:
		var on := i == greet_i
		draw_circle(Vector2(800 - (total - 1) * 14.0 + i * 28.0, 824), 7 if on else 5, P.PEACH_DEEP if on else P.BORDER_SOFT)
