extends Control
## Trivia Murder Party 0: the lobby. Pass the controller: players join one at
## a time with a 3-letter arcade nickname (A-Z wheel, or typed on a keyboard)
## and a character from the cast (tmp0_cast.gd). 1 to 12 players.
## johnbox.gd owns this screen and forwards nav() / choose() / cancel();
## keyboard letters are read here directly (_input) while naming.
##
## For the future game: `players` is the clean roster, in join order:
##   [{"nick": "BOB", "cast_id": 3}, ...]   (cast_id indexes tmp0_cast.gd CAST)
## Start currently plays the host's "coming soon" greeting (_begin_greet) and
## comes back here with the players kept; hand `players` to the game there.

signal closed          # left for the JohnBOX menu (the players are forgotten)
signal hints_changed   # the footer's button hints changed; read hints()

const UI := preload("res://scripts/ui_kit.gd")
const CAST := preload("res://scripts/tmp0_cast.gd")
const HOST := preload("res://scripts/tmp0_host.gd")
const SFX := preload("res://scripts/tmp0_sfx.gd")

const TITLE := "Trivia Murder Party 0"
const MIN_PLAYERS := 1
const MAX_PLAYERS := 12
const ABC := "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const START := 12      # lobby sel: 0..11 are the player slots
const BACK := 13
const OK_SLOT := 3     # name: letters 0..2, then OK
const PICK_COLS := 8
const CPS := 40.0      # host typing speed, characters per second
const AUTO_NEXT := 4.0 # greeting: seconds a finished line stays before moving on
const PLAYER_ROWS := ["Change name", "Change character", "Remove", "Done"]

const BG_TOP := Color("2c1752")
const BG_BOT := Color("110820")
const BONE := Color("f6f0ff")
const GREEN := Color("8df57a")

var players: Array = []
var mode := "lobby"    # lobby | name | pick | player | leave | greet
var sel := 0           # lobby: slot 0..11, START, BACK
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
var _greet: Array = [] # [{"text", "cast" (a cast id, or everyone: -2 the gag, -3 cheering), "mood"}]
var _say := ""
var _say_t0 := 0.0
var _said := 0
var _done_t := 0.0     # when the current line finished typing
var _blip_t := 0.0
var _wrap_key := ""
var _wrap_lines := PackedStringArray()
var _sfx = SFX.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func open() -> void:
	visible = true
	_set_mode("lobby")
	sel = players.size() if players.size() < MAX_PLAYERS else START
	_talk(HOST.line("back" if not players.is_empty() else "hello"))


## The roster the game will read (a copy).
func roster() -> Array:
	return players.duplicate(true)


func hints() -> Array:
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
	else:
		match a:
			"nav_left":
				s = BACK
			"nav_right":
				s = START
			"nav_up":
				s = clampi(_last_grid, 0, n - 1)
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


## Back / cancel, one step at a time. On the lobby itself it asks first
## (when there are players to lose) and then closes.
func cancel() -> void:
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
## The key is eaten so it doesn't also act as a button (W is nav_up, E is
## confirm...): marking the actions held stops Game's buffer from seeing it.
func _input(e: InputEvent) -> void:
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


## Start: for now, the host greets everyone and admits the game isn't built.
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
	if not visible:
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
		_sfx.warm()   # build the next sound while nothing is happening
		if mode == "greet" and now - _done_t > AUTO_NEXT:
			_greet_next()
	queue_redraw()


# ------------------------------------------------------------------ layout + mouse

## Laid out at 1600x900 and scaled to fit (like johnbox.gd).
func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600, 900) * k) * 0.5)


func _tile(i: int) -> Rect2:
	return Rect2(410.0 + (i % 6) * 196.0, 148.0 + floorf(i / 6.0) * 282.0, 178, 266)


func _btn(i: int) -> Rect2:
	return Rect2(1150, 716, 420, 96) if i == START else Rect2(410, 716, 300, 96)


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
			for i in [START, BACK]:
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
			Game.hud._title_ok()   # swallow the click's own confirm press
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
	var t: float = Game.now()
	_backdrop(t)
	var fit := _fit()
	draw_set_transform_matrix(fit)
	if mode == "greet":
		_draw_greet(t, fit)
		return
	_title(t)
	HOST.draw_host(self, fit * Transform2D(0.0, Vector2(0.88, 0.88), 0.0, Vector2(205, 592)), t, not _talk_done(), HOST.SHOCKED if mode == "leave" else HOST.PROUD)
	draw_set_transform_matrix(fit)
	_bubble(Rect2(22, 36, 372, 262), Vector2(205, 352), 28, false)
	for i in MAX_PLAYERS:
		if i != sel or mode != "lobby":
			_draw_tile(i, t, fit)
	if mode == "lobby" and sel < START:
		_draw_tile(sel, t, fit)
	draw_set_transform_matrix(fit)
	_draw_buttons()
	match mode:
		"name":
			_dim()
			_draw_name(t)
		"pick":
			_dim(0.9)
			_draw_pick(t, fit)
		"player":
			_dim()
			_draw_player(t, fit)
		"leave":
			_dim()
			_draw_leave()


func _backdrop(t: float) -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var s := size
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))
	var fit := _fit()
	draw_set_transform_matrix(fit)
	# a few twinkling stars and drifting fog
	for k in 18:
		var p := Vector2(fposmod(k * 397.0, 1600.0), fposmod(k * 211.0, 420.0))
		var a := 0.25 + 0.25 * sin(t * 1.3 + k * 2.1)
		draw_circle(p, 2.0 + (k % 3), Color(1, 1, 1, a))
	for k in 5:
		var x := fposmod(k * 380.0 + t * (14.0 + k * 3.0), 2000.0) - 200.0
		draw_colored_polygon(CAST._ell(Vector2(x, 840.0 - (k % 2) * 40.0), 260, 46, 24), Color(0.75, 0.9, 1.0, 0.05))


func _dim(a: float = 0.72) -> void:
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.0, 0.08, a))
	draw_set_transform_matrix(_fit())


func _title(t: float) -> void:
	var f: Font = UI.font_title()
	var fs := 64
	var x := 410.0
	var y := 104.0
	for i in TITLE.length():
		var ch := TITLE[i]
		var last := i == TITLE.length() - 1
		var cfs := 84 if last else fs
		var dy := sin(t * 2.4 + i * 0.5) * 3.0
		var col := UI.GOLD if last else BONE
		draw_string_outline(f, Vector2(x, y + dy + 5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, 18, Color(0.2, 0.9, 0.45, 0.35))
		UI.draw_text(self, f, Vector2(x, y + dy), ch, cfs, col, 12)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var n := players.size()
	var cnt := "%d / %d players" % [n, MAX_PLAYERS]
	_text_r(UI.font(), cnt, Vector2(1570, 100), 30, UI.GOLD_SOFT if n < MAX_PLAYERS else UI.GOLD, 8)


## Host speech bubble with the typed-out line. `tail` points at the host.
func _bubble(r: Rect2, tail: Vector2, fs: int, big: bool) -> void:
	if _say == "":
		return
	var tip_base := Vector2(clampf(tail.x, r.position.x + 40, r.end.x - 40), r.end.y - 4)
	var tri := PackedVector2Array([tip_base + Vector2(-38, 0), tail, tip_base + Vector2(38, 0)])
	draw_colored_polygon(tri, Color.WHITE)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2]]), UI.INK, 5.0, true)
	draw_style_box(UI.panel(Color.WHITE, UI.INK, 28, 5, 0), r)
	draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(3, -6), tri[1] + Vector2(0, -9), tri[2] + Vector2(-3, -6)]), Color.WHITE)
	var f: Font = UI.font()
	UI.draw_text(self, UI.font_title(), r.position + Vector2(24, 40 if not big else 48), HOST.NAME, 24 if not big else 30, Color("8f2bd0"), 0)
	var lines := _wrap(_say, f, fs, r.size.x - 48.0)
	var left := _said
	var y := r.position.y + (82.0 if not big else 104.0)
	for ln in lines:
		if left <= 0:
			break
		draw_string(f, Vector2(r.position.x + 24, y), ln.substr(0, left), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.INK)
		left -= ln.length() + 1
		y += fs * 1.22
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
	var sc := 1.05 if on else 1.0
	var x := fit * Transform2D(sin(t * 3.0) * 0.012 if on else 0.0, Vector2(sc, sc), 0.0, c)
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	if i < players.size():
		var p: Dictionary = players[i]
		var id := int(p["cast_id"])
		draw_style_box(UI.panel(Color("2a1b4a"), UI.GOLD if on else CAST.col(id), 24, 8 if on else 5, 0), b)
		draw_style_box(UI.panel(CAST.col(id).darkened(0.45), Color(0, 0, 0, 0), 18, 0, 0), Rect2(b.position + Vector2(10, 10), Vector2(b.size.x - 20, 172)))
		var m := _mood(id)
		CAST.draw(self, id, x * Transform2D(0.0, Vector2(0.95, 0.95), 0.0, Vector2(0, -36)), t, int(m[0]), float(m[1]))
		draw_set_transform_matrix(x)
		_badge(Vector2(b.position.x + 22, b.position.y + 22), str(i + 1))
		_text_c(UI.font_title(), str(p["nick"]), Vector2(0, b.end.y - 22), 52, Color.WHITE, 10)
	elif i == players.size():
		var pulse := 0.5 + 0.5 * sin(t * 4.0)
		draw_style_box(UI.panel(Color(1, 1, 1, 0.1 + 0.06 * pulse if on else 0.06), UI.GOLD if on else Color(1, 1, 1, 0.5), 24, 8 if on else 4, 0), b)
		var pc := Vector2(0, -36)
		draw_circle(pc, 46, Color(UI.GOLD, 0.9) if on else Color(1, 1, 1, 0.25))
		draw_rect(Rect2(pc - Vector2(26, 7), Vector2(52, 14)), UI.INK)
		draw_rect(Rect2(pc - Vector2(7, 26), Vector2(14, 52)), UI.INK)
		_text_c(UI.font_title(), "Add", Vector2(0, b.end.y - 62), 36, Color.WHITE, 8)
		_text_c(UI.font_title(), "player", Vector2(0, b.end.y - 22), 36, Color.WHITE, 8)
	else:
		draw_style_box(UI.panel(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.12), 24, 3, 0), b)
		_text_c(UI.font_title(), str(i + 1), Vector2(0, 16), 44, Color(1, 1, 1, 0.14), 0)


func _badge(c: Vector2, s: String) -> void:
	draw_circle(c, 17, UI.INK)
	draw_circle(c, 14, UI.GOLD)
	_text_c(UI.font(), s, c + Vector2(0, 7), 20, UI.INK, 0)


func _draw_buttons() -> void:
	var ok := players.size() >= MIN_PLAYERS
	for i in [BACK, START]:
		var r := _btn(i)
		var on: bool = mode == "lobby" and sel == i
		var bg := Color("241046")
		if i == START and ok:
			bg = Color("3fb98a")
		if on:
			bg = UI.GOLD
		if i == START and not ok:
			bg = Color("3a3150") if not on else Color("9a90b0")
		var x := _fit() * Transform2D(0.0, Vector2.ONE * (1.04 if on else 1.0), 0.0, r.get_center())
		draw_set_transform_matrix(x)
		var b := Rect2(-r.size * 0.5, r.size)
		draw_style_box(UI.panel(bg, UI.INK if on else UI.CREAM, 30, 5, 0), b)
		var tc := UI.INK if on else Color.WHITE
		if i == START:
			_text_c(UI.font_title(), "START!", Vector2(0, 17 if ok else -4), 46, tc, 0 if on else 8)
			if not ok:
				_text_c(UI.font(), "Add a player first", Vector2(0, 34), 22, tc, 0 if on else 5)
		else:
			_text_c(UI.font_title(), "Back", Vector2(0, 14), 40, tc, 0 if on else 8)
	draw_set_transform_matrix(_fit())
	if players.size() < MAX_PLAYERS:
		_text_c(UI.font(), "Pass the controller!", Vector2(930, 758), 26, Color(1, 1, 1, 0.8), 6)
		_text_c(UI.font(), "1 to 12 players", Vector2(930, 794), 24, Color(1, 1, 1, 0.6), 6)
	else:
		_text_c(UI.font(), "The lobby is full!", Vector2(930, 774), 26, UI.GOLD_SOFT, 6)


# ---- name: the letter wheel

func _draw_name(t: float) -> void:
	var pr := Rect2(250, 110, 1100, 680)
	draw_style_box(UI.panel(Color("2a1b4a"), UI.GOLD, 34, 6, 0), pr)
	var who := edit + 1 if edit >= 0 else players.size() + 1
	_text_c(UI.font_title(), "PLAYER %d" % who, Vector2(800, 172), 34, UI.GOLD, 8)
	_text_c(UI.font_title(), "Make your 3-letter name!", Vector2(800, 236), 50, Color.WHITE, 10)
	var f: Font = UI.font_title()
	for i in OK_SLOT + 1:
		var b := _box(i)
		var on := i == slot
		if i == OK_SLOT:
			var bg := UI.GOLD if on else Color("3fb98a")
			draw_style_box(UI.panel(bg, UI.INK if on else UI.CREAM, 26, 7 if on else 4, 0), b)
			_text_c(f, "OK", b.get_center() + Vector2(0, 22), 64, UI.INK if on else Color.WHITE, 0 if on else 10)
			continue
		draw_style_box(UI.panel(Color("fff7e8") if on else Color("d9d0e8"), UI.GOLD if on else UI.INK, 22, 8 if on else 5, 0), b)
		var rl: Array = _roll[i]
		var since: float = t - float(rl[0])
		var dy := 0.0
		if since < 0.14:
			dy = (1.0 - since / 0.14) * 40.0 * float(rl[1])
		var ch := ABC[int(letters[i])]
		_text_c(f, ch, b.get_center() + Vector2(0, 46 + dy), 136, UI.INK, 0)
		# an underline cursor under the active letter
		if on:
			var a := 0.5 + 0.5 * sin(t * 6.0)
			draw_rect(Rect2(b.position.x + 30, b.end.y - 18, 90, 8), Color(UI.INK, a))
		for up: bool in [true, false]:
			var ar := _arrow(i, up)
			var col := Color(UI.GOLD, 1.0) if on else Color(1, 1, 1, 0.25)
			var cx := ar.get_center()
			var tri := PackedVector2Array([cx + Vector2(-34, 16), cx + Vector2(34, 16), cx + Vector2(0, -18)]) if up else PackedVector2Array([cx + Vector2(-34, -16), cx + Vector2(34, -16), cx + Vector2(0, 18)])
			draw_colored_polygon(tri, col)
			tri.append(tri[0])
			draw_polyline(tri, UI.INK, 4.0, true)
	_text_c(UI.font(), "Up / down changes the letter.  Keyboard?  Just type it!", Vector2(800, 690), 28, UI.SKY, 6)


# ---- pick: the character select

func _draw_pick(t: float, fit: Transform2D) -> void:
	var nk := nick() if not _recast else str(players[edit]["nick"])
	_text_c(UI.font_title(), "%s, pick your character!" % nk, Vector2(800, 112), 52, Color.WHITE, 10)
	for i in CAST.count():
		if i != pick:
			_draw_cell(i, t, fit)
	_draw_cell(pick, t, fit)
	draw_set_transform_matrix(fit)
	var ir := Rect2(250, 666, 1100, 150)
	draw_style_box(UI.panel(Color("2a1b4a"), UI.CREAM, 28, 5, 0), ir)
	if t - _nope_t < 1.8:
		_text_c(UI.font_title(), "Taken by %s! Pick another." % _nope_by, Vector2(800, 754), 46, UI.RED, 10)
	else:
		_text_c(UI.font_title(), CAST.cast_name(pick), Vector2(800, 726), 48, UI.GOLD, 10)
		_text_c(UI.font(), CAST.blurb(pick), Vector2(800, 784), 30, Color.WHITE, 6)


func _draw_cell(i: int, t: float, fit: Transform2D) -> void:
	var r := _cell(i)
	var on := i == pick
	var owner := taken_by(i)
	var taken := owner >= 0 and not (_recast and owner == edit)
	var x := fit * Transform2D(0.0, Vector2.ONE * (1.07 if on else 1.0), 0.0, r.get_center())
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	draw_style_box(UI.panel(CAST.col(i).darkened(0.5) if not taken else Color("221a30"), UI.GOLD if on else Color(1, 1, 1, 0.35), 22, 8 if on else 3, 0), b)
	var m := _mood(i)
	var mood := int(m[0])
	var mt := float(m[1])
	if on and mood == CAST.IDLE and not taken:
		mood = CAST.HAPPY
		mt = t - _pick_t
	CAST.draw(self, i, x * Transform2D(0.0, Vector2(0.9, 0.9), 0.0, Vector2(0, -24)), t, mood, mt)
	draw_set_transform_matrix(x)
	var fs := 26
	var nm := CAST.cast_name(i)
	while UI.font_title().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 160.0:
		fs -= 1
	if taken:
		draw_style_box(UI.panel(Color(0.05, 0.02, 0.1, 0.4), Color(0, 0, 0, 0), 22, 0, 0), b)
		draw_set_transform_matrix(x * Transform2D(-0.22, Vector2(0.85, 0.85), 0.0, Vector2(0, 46)))
		draw_style_box(UI.panel(Color(0, 0, 0, 0), UI.RED, 10, 5, 0), Rect2(-70, -28, 140, 50))
		_text_c(UI.font_title(), "TAKEN", Vector2(0, 11), 34, UI.RED, 0)
		draw_set_transform_matrix(x)
		_text_c(UI.font_title(), "by " + str(players[owner]["nick"]), Vector2(0, b.end.y - 18), 30, Color.WHITE, 8)
	else:
		_text_c(UI.font_title(), nm, Vector2(0, b.end.y - 18), fs, Color.WHITE, 8)


# ---- a player's menu

func _draw_player(t: float, fit: Transform2D) -> void:
	var p: Dictionary = players[edit]
	var id := int(p["cast_id"])
	draw_style_box(UI.panel(Color("2a1b4a"), CAST.col(id), 34, 6, 0), Rect2(500, 120, 600, 680))
	var m := _mood(id)
	CAST.draw(self, id, fit * Transform2D(0.0, Vector2(1.25, 1.25), 0.0, Vector2(800, 262)), t, int(m[0]), float(m[1]))
	draw_set_transform_matrix(fit)
	_text_c(UI.font_title(), str(p["nick"]), Vector2(800, 418), 64, Color.WHITE, 10)
	_text_c(UI.font(), "as " + CAST.cast_name(id), Vector2(800, 460), 28, UI.GOLD_SOFT, 6)
	for i in PLAYER_ROWS.size():
		var r := _prow(i)
		var on := i == row
		var bg := UI.GOLD if on else Color("3a2a63")
		if i == 2 and not on:
			bg = Color("6a2340")
		draw_style_box(UI.panel(bg, UI.INK if on else UI.CREAM, 20, 4, 0), r)
		_text_c(UI.font(), PLAYER_ROWS[i], r.get_center() + Vector2(0, 11), 30, UI.INK if on else Color.WHITE, 0 if on else 6)


# ---- leave prompt

func _draw_leave() -> void:
	draw_style_box(UI.panel(Color("2a1b4a"), UI.RED, 34, 6, 0), Rect2(400, 250, 800, 380))
	_text_c(UI.font_title(), "Leave the lobby?", Vector2(800, 345), 56, Color.WHITE, 10)
	var n := players.size()
	_text_c(UI.font(), ("Your %d players will be forgotten." % n) if n != 1 else "Your player will be forgotten.", Vector2(800, 410), 30, UI.GOLD_SOFT, 6)
	for i in 2:
		var r := _lbtn(i)
		var on := i == row
		var bg := UI.GOLD if on else (Color("3fb98a") if i == 0 else Color("6a2340"))
		draw_style_box(UI.panel(bg, UI.INK if on else UI.CREAM, 26, 5, 0), r)
		_text_c(UI.font_title(), "Stay" if i == 0 else "Leave", r.get_center() + Vector2(0, 15), 42, UI.INK if on else Color.WHITE, 0 if on else 8)


# ---- the Start greeting

func _draw_greet(t: float, fit: Transform2D) -> void:
	var g: Dictionary = _greet[greet_i]
	var c := int(g["cast"])
	# spotlight
	var sp := Vector2(1170, 600)
	for k in 5:
		draw_colored_polygon(CAST._ell(sp + Vector2(0, 120), 260.0 - k * 30.0, 60.0 - k * 7.0, 32), Color(1, 0.95, 0.7, 0.05 + k * 0.02))
	draw_colored_polygon(PackedVector2Array([Vector2(1050, 0), Vector2(1290, 0), Vector2(1430, 720), Vector2(910, 720)]), Color(1, 0.95, 0.7, 0.06))
	HOST.draw_host(self, fit * Transform2D(0.0, Vector2(1.2, 1.2), 0.0, Vector2(330, 600)), t, not _talk_done(), int(g["mood"]))
	draw_set_transform_matrix(fit)
	_bubble(Rect2(560, 40, 1000, 290), Vector2(470, 380), 42, true)
	if c >= 0:
		var m := _mood(c)
		CAST.draw(self, c, fit * Transform2D(0.0, Vector2(2.0, 2.0), 0.0, Vector2(1170, 600)), t, int(m[0]), float(m[1]))
		draw_set_transform_matrix(fit)
		var who := -1
		for i in players.size():
			if int(players[i]["cast_id"]) == c:
				who = i
		if who >= 0:
			_text_c(UI.font_title(), str(players[who]["nick"]), Vector2(1170, 806), 76, UI.GOLD, 12)
	else:
		# everyone, in a row along the bottom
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
			_text_c(UI.font_title(), str(players[i]["nick"]), pos + Vector2(0, 108 * s + 36), int(36 * maxf(s, 0.75)), Color.WHITE, 8)
	# progress dots
	var total := _greet.size()
	for i in total:
		var on := i == greet_i
		draw_circle(Vector2(800 - (total - 1) * 14.0 + i * 28.0, 868 - 40), 8 if on else 5, UI.GOLD if on else Color(1, 1, 1, 0.35))


# ------------------------------------------------------------------ text helpers

func _text_c(f: Font, s: String, p: Vector2, fs: int, col: Color, outline: int) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	UI.draw_text(self, f, p - Vector2(w * 0.5, 0), s, fs, col, outline)


func _text_r(f: Font, s: String, p: Vector2, fs: int, col: Color, outline: int) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	UI.draw_text(self, f, p - Vector2(w, 0), s, fs, col, outline)
