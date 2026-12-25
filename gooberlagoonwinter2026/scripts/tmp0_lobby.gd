extends Control
## TRIVIA SURVIVAL ISLAND — Pastel Botanical Paradise Lobby!
## Pass the controller: players join one at a time with a 3-letter nickname
## (A-Z wheel, or typed on a keyboard) and a character from the pastel cast.
## 1 to 12 players. Includes a "Question Bank" tab directly below START!

signal closed          # left for the hub menu (the players are forgotten)
signal hints_changed   # the footer's button hints changed; read hints()
signal mode_toggled(new_mode: String)

const UI := preload("res://scripts/ui_kit.gd")
const P := preload("res://scripts/tsi_pastel_theme.gd")
const CAST := preload("res://scripts/tmp0_cast.gd")
const HOST := preload("res://scripts/tmp0_host.gd")
const SFX := preload("res://scripts/tmp0_sfx.gd")
const BANK_CLS := preload("res://scripts/tsi_question_bank.gd")
const BANK_UI_CLS := preload("res://scripts/tsi_bank_ui.gd")
const GAME_UI_CLS := preload("res://scripts/tsi_game.gd")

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
const MODE_PILL_RECT := Rect2(1004.0, 38.0, 308.0, 44.0)
const RESUME_PILL_RECT := Rect2(44.0, 694.0, 310.0, 48.0)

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
var game_ui: Control = null
var _bank_stats: Dictionary = {}
var _preview_mood: int = -1     # -1 = auto (hop on select), or explicit CAST animation id
var _preview_t: float = 0.0
var _hover_anim: int = -1
var _hover_mode_pill: bool = false
var _hover_resume_pill: bool = false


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


func in_game() -> bool:
	return game_ui != null and game_ui.visible


func open() -> void:
	_refresh_bank_stats()
	visible = true
	if bank_ui != null:
		bank_ui.visible = false
	if game_ui != null:
		game_ui.visible = false
	_set_mode("lobby")
	sel = players.size() if players.size() < MAX_PLAYERS else START
	_talk(HOST.line("back" if not players.is_empty() else "hello"))


func is_mcat_mode() -> bool:
	return shared_bank != null and shared_bank.is_mcat()


func _toggle_lobby_mode() -> void:
	var nm := "classic" if is_mcat_mode() else "mcat"
	shared_bank = BANK_CLS.new("", nm)
	_refresh_bank_stats()
	if bank_ui != null:
		bank_ui.bind_bank(shared_bank)
	UI.play_ui("open" if nm == "mcat" else "move")
	mode_toggled.emit(nm)
	queue_redraw()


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
		bank_ui.mode_toggled.connect(func(nm: String) -> void:
			shared_bank = BANK_CLS.new("", nm)
			_refresh_bank_stats()
			mode_toggled.emit(nm)
			queue_redraw())
		bank_ui.hints_changed.connect(func() -> void: hints_changed.emit())
	else:
		bank_ui.bind_bank(shared_bank)
	bank_ui.open()
	hints_changed.emit()


## The roster the game will read (a copy).
func roster() -> Array:
	return players.duplicate(true)


func _open_game() -> void:
	_refresh_bank_stats()
	UI.play_ui("confirm")
	if game_ui == null:
		game_ui = GAME_UI_CLS.new()
		game_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(game_ui)
		game_ui.closed.connect(func() -> void:
			_refresh_bank_stats()
			sel = START
			_set_mode("lobby")
			_talk(HOST.line("back"))
			hints_changed.emit()
			queue_redraw())
		game_ui.hints_changed.connect(func() -> void: hints_changed.emit())
	game_ui.start_match(roster(), shared_bank)
	hints_changed.emit()
	queue_redraw()


func _resume_saved_game() -> void:
	_refresh_bank_stats()
	UI.play_ui("confirm")
	if game_ui == null:
		game_ui = GAME_UI_CLS.new()
		game_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(game_ui)
		game_ui.closed.connect(func() -> void:
			_refresh_bank_stats()
			sel = START
			_set_mode("lobby")
			_talk(HOST.line("back"))
			hints_changed.emit()
			queue_redraw())
		game_ui.hints_changed.connect(func() -> void: hints_changed.emit())
	if game_ui.resume_from_autosave(shared_bank):
		hints_changed.emit()
		queue_redraw()


func hints() -> Array:
	if in_game():
		return game_ui.hints()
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
	if in_game():
		game_ui.nav(a)
		return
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
	if in_game():
		game_ui.choose()
		return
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
					_open_game()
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
	if in_game():
		game_ui.cancel()
		return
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
	if in_bank() or in_game():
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
	_preview_mood = -1
	_preview_t = Game.now()
	_hover_anim = -1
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
	if not visible or in_bank() or in_game():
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
	# 2 rows of 6 plush commercial airplane passenger seats separated by a center cabin aisle:
	# Row A (0..5): seats 1A..6A along port windows; Row B (6..11): seats 1B..6B along starboard windows
	var row_i := 0 if i < 6 else 1
	var y_top := 152.0 if row_i == 0 else 426.0
	return Rect2(410.0 + (i % 6) * 196.0, y_top, 178.0, 224.0)


func _seat_code(i: int) -> String:
	return "%d%s" % [(i % 6) + 1, "A" if i < 6 else "B"]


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


func _cell(i: int) -> Rect2:  # pick grid (8x2 deluxe cast)
	return Rect2(70.0 + (i % PICK_COLS) * 184.0, 138.0 + floorf(i / float(PICK_COLS)) * 246.0, 172.0, 232.0)


func _anim_pill_rect(k: int) -> Rect2:
	# 10 clickable animation preview pills inside the Character Select bio card
	var x0 := 284.0
	var gap := 8.0
	var w := 114.0
	return Rect2(x0 + float(k) * (w + gap), 774.0, w, 38.0)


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
	if in_bank() or in_game():
		return
	if e is InputEventMouseMotion:
		var q := _design(e.position)
		if mode == "pick":
			var ha := -1
			for k in CAST.ANIM_PREVIEW.size():
				if _anim_pill_rect(k).has_point(q):
					ha = k
					break
			_hover_anim = ha
		_hover_mode_pill = (mode == "lobby" and MODE_PILL_RECT.has_point(q))
		_hover_resume_pill = (mode == "lobby" and GAME_UI_CLS.has_autosave() and RESUME_PILL_RECT.has_point(q))
		var i := _hit(q)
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
		if mode == "lobby" and MODE_PILL_RECT.has_point(q):
			_toggle_lobby_mode()
			return
		if mode == "lobby" and GAME_UI_CLS.has_autosave() and RESUME_PILL_RECT.has_point(q):
			_resume_saved_game()
			return
		if mode == "pick":
			for k in CAST.ANIM_PREVIEW.size():
				if _anim_pill_rect(k).has_point(q):
					var item: Dictionary = CAST.ANIM_PREVIEW[k]
					var mid: int = int(item["id"])
					_preview_mood = mid
					_preview_t = Game.now()
					_sfx.play("tick", -5.0)
					queue_redraw()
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
	if in_bank() or in_game():
		return
	var t: float = Game.now()
	var fit := _fit()
	P.draw_pastel_backdrop(self, size, fit, t, false)
	draw_set_transform_matrix(fit)
	if mode == "greet":
		_draw_greet(t, fit)
		return
	_draw_airplane_cabin(t)
	_title(t)
	HOST.draw_host(self, fit * Transform2D(0.0, Vector2(0.86, 0.86), 0.0, Vector2(198, 594)), t, not _talk_done(), HOST.SHOCKED if mode == "leave" else HOST.PROUD)
	draw_set_transform_matrix(fit)
	_bubble(Rect2(22, 34, 354, 260), Vector2(198, 348), 23, false)
	for i in MAX_PLAYERS:
		if i != sel or mode != "lobby":
			_draw_tile(i, t, fit)
	if mode == "lobby" and sel < START:
		_draw_tile(sel, t, fit)
	draw_set_transform_matrix(fit)
	_draw_buttons()
	if mode == "lobby" and GAME_UI_CLS.has_autosave():
		var info: Dictionary = GAME_UI_CLS.autosave_summary()
		var rlbl := "RESUME DAY %d (%dP) →" % [int(info.get("day", 1)), int(info.get("count", 1))]
		P.draw_pill(self, RESUME_PILL_RECT, P.BUTTER if _hover_resume_pill else P.MINT, P.INK, 3)
		P.draw_text_centered(self, P.font_ui(), RESUME_PILL_RECT.get_center(), rlbl, 16, P.INK)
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


## Pastel Island-Hopper Commercial Airplane Cutaway cruising gently through sunlit clouds!
func _draw_airplane_cabin(t: float) -> void:
	# Distant sunlit miniature pastel island drifting gracefully far below the cruising plane!
	var isl_x := fposmod(1180.0 - t * 9.0, 2100.0) - 260.0
	var isl_y := 708.0 + sin(t * 0.6) * 2.5
	draw_colored_polygon(CAST._ell(Vector2(isl_x, isl_y + 6.0), 116.0, 14.0, 24), Color(P.PERIWINKLE.r, P.PERIWINKLE.g, P.PERIWINKLE.b, 0.24))
	draw_colored_polygon(CAST._ell(Vector2(isl_x, isl_y), 86.0, 18.0, 24), Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.55))
	draw_colored_polygon(CAST._ell(Vector2(isl_x - 8.0, isl_y - 10.0), 48.0, 22.0, 20), Color(P.MINT.r, P.MINT.g, P.MINT.b, 0.58))
	# Tiny pastel lighthouse peeking from the island crest!
	draw_rect(Rect2(isl_x + 22.0, isl_y - 30.0, 7.0, 20.0), Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.85))
	draw_rect(Rect2(isl_x + 22.0, isl_y - 24.0, 7.0, 5.0), Color(P.ROSE.r, P.ROSE.g, P.ROSE.b, 0.85))
	draw_circle(Vector2(isl_x + 25.5, isl_y - 33.0), 4.2, Color(P.BUTTER.r, P.BUTTER.g, P.BUTTER.b, 0.65 + 0.35 * sin(t * 4.0)))

	# Drifting watercolor clouds scrolling past outside the cruising plane
	for k in 7:
		var speed := 28.0 + float(k % 3) * 14.0
		var cx := fposmod(float(k) * 280.0 + t * speed, 1940.0) - 170.0
		var cy := 74.0 + float((k * 137) % 690)
		var sc := 0.72 + float(k % 3) * 0.24
		var c_col := Color(1.0, 0.99, 0.97, 0.56 if k % 2 == 0 else 0.38)
		draw_circle(Vector2(cx, cy), 34.0 * sc, c_col)
		draw_circle(Vector2(cx - 30.0 * sc, cy + 8.0 * sc), 24.0 * sc, c_col)
		draw_circle(Vector2(cx + 32.0 * sc, cy + 6.0 * sc), 26.0 * sc, c_col)

	var bob := sin(t * 1.3) * 2.2
	# Soft cloud shadow underneath the fuselage
	draw_colored_polygon(CAST._ell(Vector2(980, 696.0 + bob * 0.5), 560.0, 18.0, 32), Color(0.24, 0.19, 0.32, 0.08))

	# Port & Starboard Wing Engines with animated spinning pastel propellers!
	var wing_top := PackedVector2Array([
		Vector2(760, 108 + bob), Vector2(822, 76 + bob),
		Vector2(1078, 76 + bob), Vector2(1134, 108 + bob),
	])
	draw_colored_polygon(wing_top, P.PERIWINKLE_SOFT)
	draw_polyline(wing_top, P.BORDER_SOFT, 2.2, true)
	var prop_h := 14.0 + 18.0 * absf(sin(t * 26.0))
	for py_eng in [88.0 + bob, 690.0 + bob]:
		P.draw_pill(self, Rect2(812.0, py_eng - 9.0, 48.0, 18.0), P.PEACH_SOFT, P.INK_SOFT, 2)
		draw_circle(Vector2(812.0, py_eng), 5.5, P.BUTTER)
		draw_line(Vector2(805.0, py_eng - prop_h), Vector2(805.0, py_eng + prop_h), Color(P.INK_SOFT.r, P.INK_SOFT.g, P.INK_SOFT.b, 0.45), 3.4, true)
		draw_line(Vector2(805.0, py_eng - prop_h * 0.65), Vector2(805.0, py_eng + prop_h * 0.65), Color(1.0, 1.0, 1.0, 0.65), 2.0, true)

	# Swept pastel tail fin peeking behind the starboard-aft fuselage (right side)
	var fin := PackedVector2Array([
		Vector2(1476, 114 + bob),
		Vector2(1548, 30 + bob),
		Vector2(1588, 34 + bob),
		Vector2(1576, 128 + bob),
	])
	draw_colored_polygon(fin, P.PERIWINKLE_SOFT)
	draw_colored_polygon(PackedVector2Array([
		Vector2(1514, 70 + bob),
		Vector2(1548, 30 + bob),
		Vector2(1588, 34 + bob),
		Vector2(1582, 74 + bob),
	]), P.PEACH)
	var fin_ol := fin.duplicate()
	fin_ol.append(fin[0])
	draw_polyline(fin_ol, P.INK_SOFT, 2.5, true)

	# Subtle wing tip accent peeking gracefully beneath mid-cabin
	var wing := PackedVector2Array([
		Vector2(760, 676 + bob),
		Vector2(826, 700 + bob),
		Vector2(1078, 700 + bob),
		Vector2(1134, 676 + bob),
	])
	draw_colored_polygon(wing, P.PERIWINKLE_SOFT)
	draw_polyline(wing, P.BORDER_SOFT, 2.5, true)

	# Tapered cockpit nosecone curving gently to the left (behind Captain Gravesby's shoulder)
	var nose := PackedVector2Array([
		Vector2(398, 108 + bob),
		Vector2(336, 140 + bob),
		Vector2(292, 232 + bob),
		Vector2(280, 396 + bob),
		Vector2(294, 558 + bob),
		Vector2(338, 646 + bob),
		Vector2(398, 682 + bob),
	])
	draw_colored_polygon(nose, Color("f6f1fa"))
	draw_polyline(nose, P.BORDER_SOFT, 3.0, true)
	# Curved cockpit windshield glass peeking out on the upper-left nose
	var ws := PackedVector2Array([
		Vector2(376, 152 + bob),
		Vector2(328, 186 + bob),
		Vector2(316, 260 + bob),
		Vector2(376, 248 + bob),
	])
	draw_colored_polygon(ws, Color("cde6fb"))
	draw_line(Vector2(324, 212 + bob), Vector2(368, 174 + bob), Color(1, 1, 1, 0.72), 4.0, true)
	var ws_ol := ws.duplicate()
	ws_ol.append(ws[0])
	draw_polyline(ws_ol, P.INK_SOFT, 2.5, true)
	# Nosecone pastel livery stripes (peach + mint)
	draw_line(Vector2(286, 394 + bob), Vector2(392, 394 + bob), P.PEACH, 7.0, true)
	draw_line(Vector2(288, 405 + bob), Vector2(392, 405 + bob), P.MINT, 5.0, true)

	# Main Commercial Airplane Fuselage Cutaway Shell
	var hull := Rect2(384.0, 102.0 + bob, 1200.0, 588.0)
	P.draw_card(self, hull, Color("f7f3fc"), P.PERIWINKLE_DEEP, 54, 3, 0.14)
	# Warm cream cabin interior wall
	var cabin := Rect2(396.0, 120.0 + bob, 1176.0, 552.0)
	P.draw_card(self, cabin, Color("fdfaf5"), P.BORDER_SOFT, 42, 2, 0.0)

	# Exterior pastel airline stripe along top & bottom hull eaves
	draw_rect(Rect2(438.0, 104.0 + bob, 1094.0, 7.0), P.PEACH)
	draw_rect(Rect2(438.0, 111.0 + bob, 1094.0, 4.0), P.MINT)
	draw_rect(Rect2(438.0, 677.0 + bob, 1094.0, 4.0), P.MINT)
	draw_rect(Rect2(438.0, 681.0 + bob, 1094.0, 7.0), P.PEACH)

	# Overhead illuminated cabin sign cleanly perched atop the fuselage crown (zero window overlap!)
	var sign_r := Rect2(746.0, 86.0 + bob, 476.0, 28.0)
	P.draw_pill(self, sign_r, P.BUTTER_SOFT, P.BUTTER_DEEP, 2)
	var pulse := 0.55 + 0.45 * sin(t * 2.8)
	draw_circle(Vector2(sign_r.position.x + 20.0, sign_r.get_center().y), 5.0, Color(P.PEACH_DEEP.r, P.PEACH_DEEP.g, P.PEACH_DEEP.b, pulse))
	draw_circle(Vector2(sign_r.end.x - 20.0, sign_r.get_center().y), 5.0, Color(P.MINT_DEEP.r, P.MINT_DEEP.g, P.MINT_DEEP.b, pulse))
	var sign_txt := "FLIGHT MCAT-CA  •  CALIFORNIA PRE-MED  •  BOARDING" if is_mcat_mode() else "FLIGHT TSI-26  •  FASTEN SEATBELTS  •  BOARDING"
	P.draw_text_centered(self, P.font_ui(), sign_r.get_center(), sign_txt, 14, P.INK)

	# 12 Oval Commercial Airplane Windows (6 port windows cleanly above Row A, 6 starboard cleanly below Row B!)
	for col in 6:
		var wx := 410.0 + float(col) * 196.0 + 89.0
		for row_w in 2:
			var wy := (136.0 if row_w == 0 else 662.0) + bob * 0.35
			var win_r := Rect2(wx - 42.0, wy - 10.0, 84.0, 20.0)
			P.draw_pill(self, win_r, Color("d4eafc"), P.PERIWINKLE_DEEP, 2)
			# Passing miniature pastel cloud sliver inside each window
			var cloud_x := wx - 22.0 + fposmod(t * 26.0 + float(col) * 19.0 + float(row_w) * 11.0, 44.0)
			draw_circle(Vector2(cloud_x, wy + 1.5), 5.0, Color(1, 1, 1, 0.85))
			draw_circle(Vector2(cloud_x + 6.0, wy + 2.5), 3.8, Color(1, 1, 1, 0.72))

	# Center Commercial Cabin Carpet Aisle running cleanly between Row A and Row B!
	var aisle := Rect2(400.0, 386.0, 1168.0, 34.0)
	draw_rect(aisle, P.LAVENDER_SOFT)
	draw_line(Vector2(aisle.position.x, aisle.position.y), Vector2(aisle.end.x, aisle.position.y), P.LAVENDER, 2.0)
	draw_line(Vector2(aisle.position.x, aisle.end.y), Vector2(aisle.end.x, aisle.end.y), P.LAVENDER, 2.0)
	# Subtle aisle floor emergency-glow stepping lights + center label
	for k in 12:
		var lx := 436.0 + float(k) * 98.0
		draw_circle(Vector2(lx, aisle.position.y + 5.0), 2.6, P.BUTTER_DEEP)
		draw_circle(Vector2(lx, aisle.end.y - 5.0), 2.6, P.BUTTER_DEEP)
	P.draw_text_centered(self, P.font_ui(), aisle.get_center(), "◄  COCKPIT      •      CABIN AISLE      •      1A–6A  /  1B–6B      •      TAIL  ►", 13, P.LAVENDER_DEEP)


func _dim(a: float = 0.56) -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.19, 0.30, a))
	draw_set_transform_matrix(_fit())


func _title(t: float) -> void:
	var f: Font = P.font_display()
	var y := 70.0 + sin(t * 1.4) * 1.4
	var ttl := "MCAT Mode • Trivia Island" if is_mcat_mode() else TITLE
	var ttl_fs := 38 if is_mcat_mode() else 48
	P.draw_text(self, f, Vector2(406.0, y + 2.0), ttl, ttl_fs, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.92))
	P.draw_text(self, f, Vector2(406.0, y), ttl, ttl_fs, P.INK)
	if mode == "lobby":
		var mp_bg: Color = P.BUTTER if _hover_mode_pill else (P.MINT if is_mcat_mode() else P.PAPER)
		var mp_bd: Color = P.INK if _hover_mode_pill else (P.MINT_DEEP if is_mcat_mode() else P.BORDER_SOFT)
		P.draw_pill(self, MODE_PILL_RECT, mp_bg, mp_bd, 2)
		var mp_lbl := "MCAT Mode (CA)  •  Switch" if is_mcat_mode() else "Classic Mode  •  MCAT Mode"
		P.draw_text_centered(self, P.font_ui(), MODE_PILL_RECT.get_center(), mp_lbl, 16, P.INK)
	var n := players.size()
	var cnt := "%d / %d boarded" % [n, MAX_PLAYERS]
	var pill_r := Rect2(1328.0, 38.0, 240.0, 44.0)
	P.draw_pill(self, pill_r, P.BUTTER if n >= MAX_PLAYERS else P.PAPER, P.BUTTER_DEEP if n >= MAX_PLAYERS else P.BORDER_SOFT, 2)
	P.draw_text_centered(self, P.font_ui(), pill_r.get_center(), cnt, 20, P.INK)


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
	var x := fit * Transform2D(sin(t * 2.5) * 0.007 if on else 0.0, Vector2(sc, sc), 0.0, c)
	draw_set_transform_matrix(x)
	var seat_lbl := _seat_code(i)
	var occupied := i < players.size()
	var next_open := i == players.size()

	# Plush Commercial Airplane Seat Upholstery Palette
	var seat_fill := Color("e6eefc")       # calm open periwinkle airline fabric
	var seat_border := P.PERIWINKLE_DEEP
	var arm_col := Color("cedcf3")
	if occupied:
		var cid := int(players[i]["cast_id"])
		var cc: Color = CAST.col(cid)
		seat_fill = cc.lightened(0.26)
		seat_border = P.INK if on else cc.darkened(0.24)
		arm_col = cc.darkened(0.08)
	elif next_open:
		seat_fill = P.MINT_SOFT if on else Color("eaf8f2")
		seat_border = P.INK if on else P.MINT_DEEP
		arm_col = P.MINT

	# 1. Sculpted Airplane Seat Backrest (tall rounded cushion)
	var back_r := Rect2(-72.0, -104.0, 144.0, 166.0)
	P.draw_card(self, back_r, seat_fill, seat_border, 26, 3 if on else 2, 0.12 if on else 0.07)
	# Subtle quilted cushion vertical stitch lines
	draw_line(Vector2(-32.0, -64.0), Vector2(-32.0, 44.0), Color(seat_border.r, seat_border.g, seat_border.b, 0.22), 2.0, true)
	draw_line(Vector2(32.0, -64.0), Vector2(32.0, 44.0), Color(seat_border.r, seat_border.g, seat_border.b, 0.22), 2.0, true)

	# 2. White Linen Headrest Antimacassar Cover draped over seatback top!
	var head_r := Rect2(-52.0, -102.0, 104.0, 34.0)
	P.draw_card(self, head_r, P.PAPER, Color(seat_border.r, seat_border.g, seat_border.b, 0.5), 14, 1, 0.0)
	# Stitched airline monogram line across antimacassar
	draw_line(Vector2(-36.0, -76.0), Vector2(36.0, -76.0), Color(P.PEACH_DEEP.r, P.PEACH_DEEP.g, P.PEACH_DEEP.b, 0.45), 2.0, true)

	# 3. Sculpted Side Armrests
	P.draw_card(self, Rect2(-82.0, -12.0, 18.0, 80.0), arm_col, seat_border, 9, 2, 0.05)
	P.draw_card(self, Rect2(64.0, -12.0, 18.0, 80.0), arm_col, seat_border, 9, 2, 0.05)

	# 4. Seat Cushion Pan
	P.draw_card(self, Rect2(-70.0, 42.0, 140.0, 34.0), seat_fill.darkened(0.05), seat_border, 12, 2, 0.04)

	if occupied:
		var p: Dictionary = players[i]
		var id := int(p["cast_id"])
		var m := _mood(id)
		CAST.draw(self, id, x * Transform2D(0.0, Vector2(0.84, 0.84), 0.0, Vector2(0, -14)), t, int(m[0]), float(m[1]))
		draw_set_transform_matrix(x)
		# Buckled Commercial Seatbelt Strap gently hugging passenger's lap!
		draw_line(Vector2(-62.0, 46.0), Vector2(62.0, 46.0), Color("584a68"), 7.0, true)
		P.draw_card(self, Rect2(-13.0, 39.0, 26.0, 14.0), P.BUTTER, P.INK, 4, 2, 0.0)
		draw_line(Vector2(-5.0, 46.0), Vector2(5.0, 46.0), P.INK, 2.0, true)
		# Seat code tag pinned at top-left headrest
		_seat_badge(Vector2(-54.0, -86.0), seat_lbl, true)
		# Crisp Boarding-Pass Nameplate below seat pan
		var tag_r := Rect2(-68.0, 74.0, 136.0, 38.0)
		P.draw_pill(self, tag_r, P.PAPER, P.INK if on else seat_border, 2)
		P.draw_text_centered(self, P.font_display(), tag_r.get_center(), str(p["nick"]), 30, P.INK)
	elif next_open:
		var pulse := 0.5 + 0.5 * sin(t * 3.5)
		_seat_badge(Vector2(-54.0, -86.0), seat_lbl, false)
		var pc := Vector2(0, -14)
		draw_circle(pc, 34.0 + (2.0 * pulse if on else 0.0), P.BUTTER if on else P.PAPER)
		draw_arc(pc, 34.0, 0.0, TAU, 28, P.MINT_DEEP, 2.5, true)
		draw_rect(Rect2(pc - Vector2(18, 4), Vector2(36, 8)), P.INK)
		draw_rect(Rect2(pc - Vector2(4, 18), Vector2(8, 36)), P.INK)
		var tag_r := Rect2(-68.0, 74.0, 136.0, 38.0)
		P.draw_pill(self, tag_r, P.BUTTER if on else P.MINT_SOFT, P.INK if on else P.MINT_DEEP, 2)
		P.draw_text_centered(self, P.font_ui(), tag_r.get_center(), "+ Board %s" % seat_lbl, 19, P.INK)
	else:
		_seat_badge(Vector2(-54.0, -86.0), seat_lbl, false)
		P.draw_text_centered(self, P.font_display(), Vector2(0, -10), seat_lbl, 30, Color(P.INK_SOFT.r, P.INK_SOFT.g, P.INK_SOFT.b, 0.55))
		P.draw_text_centered(self, P.font_ui(), Vector2(0, 22), "Open Seat", 14, Color(P.INK_SOFT.r, P.INK_SOFT.g, P.INK_SOFT.b, 0.62))
		var tag_r := Rect2(-60.0, 76.0, 120.0, 32.0)
		P.draw_pill(self, tag_r, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.72), P.BORDER_SOFT, 1)
		P.draw_text_centered(self, P.font_ui(), tag_r.get_center(), "Seat %s" % seat_lbl, 15, P.INK_FAINT)


func _seat_badge(c: Vector2, s: String, booked: bool) -> void:
	var br := Rect2(c - Vector2(20.0, 13.0), Vector2(40.0, 26.0))
	P.draw_pill(self, br, P.BUTTER if booked else P.PAPER, P.BUTTER_DEEP if booked else P.BORDER_SOFT, 1)
	P.draw_text_centered(self, P.font_ui(), c, s, 14, P.INK if booked else P.INK_SOFT)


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
			var tot: int = int(_bank_stats.get("total", shared_bank.bank_total_count() if shared_bank != null else BANK_CLS.total_count()))
			var ans_n: int = int(_bank_stats.get("answered", 0))
			var b_lbl := ("🩺 MCAT Bank & 2D/3D Atlas • %s/%s →" if is_mcat_mode() else "Question Bank & 2D/3D Atlas • %s/%s →") % [P.fmt_int(ans_n), P.fmt_int(tot)]
			P.draw_text_centered(self, P.font_ui(), Vector2(0, 0), b_lbl, 17, P.INK)
		else:
			P.draw_text_centered(self, P.font_ui(), Vector2(0, 0), "← Back", 28, tc)
	draw_set_transform_matrix(_fit())
	if players.size() < MAX_PLAYERS:
		P.draw_text_centered(self, P.font_ui(), Vector2(930, 748), "Board Flight MCAT-CA!" if is_mcat_mode() else "Board Flight TSI-26!", 22, P.INK)
		P.draw_text_centered(self, P.font_body(), Vector2(930, 780), "Pass the controller  •  1 to 12 seats", 18, P.INK_SOFT)
	else:
		P.draw_text_centered(self, P.font_ui(), Vector2(930, 766), "All 12 cabin seats booked!", 22, P.MINT_DEEP)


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


# ---- pick: the pastel character select + live 11-animation preview strip!

func _active_pick_mood(t: float) -> Array:
	if _preview_mood >= 0:
		return [_preview_mood, t - _preview_t]
	var m := _mood(pick)
	if int(m[0]) != CAST.IDLE:
		return m
	return [CAST.HAPPY, t - _pick_t]


func _draw_pick(t: float, fit: Transform2D) -> void:
	var nk := nick() if not _recast else str(players[edit]["nick"])
	var hdr := Rect2(440, 42, 720, 62)
	P.draw_pill(self, hdr, P.PAPER, P.LAVENDER, 2)
	P.draw_text_centered(self, P.font_display(), hdr.get_center(), "%s, choose your passenger!" % nk, 34, P.INK)
	for i in CAST.count():
		if i != pick:
			_draw_cell(i, t, fit)
	_draw_cell(pick, t, fit)
	draw_set_transform_matrix(fit)

	# Bottom deluxe character bio + live animation preview stage
	var ir := Rect2(70, 646, 1460, 186)
	P.draw_card(self, ir, P.PAPER, P.LAVENDER, 28, 3, 0.16)
	# Live enlarged character stage medallion on the left of the bio card
	var stage_c := Vector2(174.0, 742.0)
	draw_circle(stage_c, 74.0, CAST.col(pick).lightened(0.32))
	draw_arc(stage_c, 74.0, 0.0, TAU, 36, CAST.col(pick).darkened(0.16), 2.5, true)
	var pm: Array = _active_pick_mood(t)
	CAST.draw(self, pick, fit * Transform2D(0.0, Vector2(0.86, 0.86), 0.0, stage_c + Vector2(0.0, 12.0)), t, int(pm[0]), float(pm[1]))
	draw_set_transform_matrix(fit)

	if t - _nope_t < 1.8:
		P.draw_text(self, P.font_display(), Vector2(284.0, 718.0), "Taken by %s! Pick another passenger." % _nope_by, 34, P.ROSE_DEEP)
	else:
		var nm: String = CAST.cast_name(pick)
		P.draw_text(self, P.font_display(), Vector2(284.0, 696.0), nm, 34, P.INK)
		var nw: float = P.font_display().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		var cast_tag := Rect2(298.0 + nw, 668.0, 198.0 if pick >= 8 else 148.0, 30.0)
		P.draw_pill(self, cast_tag, P.PERIWINKLE_SOFT if pick >= 8 else P.PEACH_SOFT, P.PERIWINKLE_DEEP if pick >= 8 else P.PEACH_DEEP, 1)
		P.draw_text_centered(self, P.font_ui(), cast_tag.get_center(), "❄ Winter Holiday Cast" if pick >= 8 else "✦ Classic Cast", 14, P.INK)
		P.draw_text(self, P.font_body(), Vector2(284.0, 732.0), CAST.blurb(pick), 21, P.INK_SOFT)

	# Animation Preview Strip (click any pill to watch live animations!)
	P.draw_text(self, P.font_ui(), Vector2(284.0, 764.0), "PREVIEW ANIMATION (click to test on %s):" % CAST.cast_name(pick), 13, P.INK_SOFT)
	var cur_m: int = _preview_mood if _preview_mood >= 0 else CAST.IDLE
	for k in CAST.ANIM_PREVIEW.size():
		var item: Dictionary = CAST.ANIM_PREVIEW[k]
		var mid: int = int(item["id"])
		var pr := _anim_pill_rect(k)
		var active := mid == cur_m and _preview_mood >= 0
		var hov := k == _hover_anim
		var bg := P.BUTTER if active else (P.MINT_SOFT if hov else P.PAPER_ALT)
		var bd := P.INK if active else (P.MINT_DEEP if hov else P.BORDER_SOFT)
		P.draw_pill(self, pr, bg, bd, 2 if (active or hov) else 1)
		P.draw_text_centered(self, P.font_ui(), pr.get_center(), str(item["label"]), 15, P.INK if (active or hov) else P.INK_SOFT)


func _draw_cell(i: int, t: float, fit: Transform2D) -> void:
	var r := _cell(i)
	var on := i == pick
	var owner := taken_by(i)
	var taken := owner >= 0 and not (_recast and owner == edit)
	var x := fit * Transform2D(0.0, Vector2.ONE * (1.055 if on else 1.0), 0.0, r.get_center())
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	var bg := CAST.col(i).lightened(0.28) if not taken else P.PAPER_ALT
	P.draw_card(self, b, bg, P.INK if on else P.BORDER_SOFT, 22, 3 if on else 2, 0.15 if on else 0.08)
	# Subtle snowflake sparkle in top-right corner of Winter Holiday Cast cards
	if i >= 8 and not taken:
		P.draw_text_centered(self, P.font_ui(), Vector2(b.end.x - 18.0, b.position.y + 18.0), "❄", 15, P.PERIWINKLE_DEEP)
	var m := _mood(i)
	var mood := int(m[0])
	var mt := float(m[1])
	if on and not taken:
		if _preview_mood >= 0:
			mood = _preview_mood
			mt = t - _preview_t
		elif mood == CAST.IDLE:
			mood = CAST.HAPPY
			mt = t - _pick_t
	CAST.draw(self, i, x * Transform2D(0.0, Vector2(0.86, 0.86), 0.0, Vector2(0, -24)), t, mood, mt)
	draw_set_transform_matrix(x)
	var fs := 21
	var nm := CAST.cast_name(i)
	while P.font_ui().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 154.0:
		fs -= 1
	if taken:
		P.draw_card(self, b, Color(P.PAPER.r, P.PAPER.g, P.PAPER.b, 0.45), Color(0, 0, 0, 0), 22, 0, 0.0)
		draw_set_transform_matrix(x * Transform2D(-0.18, Vector2(0.86, 0.86), 0.0, Vector2(0, 40)))
		P.draw_pill(self, Rect2(-66, -22, 132, 42), P.ROSE_SOFT, P.ROSE_DEEP, 2)
		P.draw_text_centered(self, P.font_ui(), Vector2.ZERO, "TAKEN", 24, P.ROSE_DEEP)
		draw_set_transform_matrix(x)
		P.draw_text_centered(self, P.font_ui(), Vector2(0, b.end.y - 22), "by " + str(players[owner]["nick"]), 19, P.INK_SOFT)
	else:
		P.draw_text_centered(self, P.font_ui(), Vector2(0, b.end.y - 22), nm, fs, P.INK)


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
