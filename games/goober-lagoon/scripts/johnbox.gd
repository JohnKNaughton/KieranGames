extends Control
## JohnBOX Games: the party-game menu behind the title screen (hud.gd opens it
## and passes input on). The featured card on top is a real game, Trivia
## Murder Party 0 (tmp0_*.gd): choosing it opens its lobby, and while the
## lobby is open nav / choose / cancel go to it. The four games below are
## placeholders: poking one makes it react with a wobble, a line and a silly
## noise, and when the wobble ends its toy page opens (jb_soup / jb_horse /
## jb_potato / jb_chat.gd, a silly fake game screen with a Back button).
## Moving away (pad / keys) during the wobble cancels the page.

signal back
signal hints_changed   # the footer's button hints changed; read hints()

const UI := preload("res://scripts/ui_kit.gd")
const BACK := 4          # sel value of the Back button
const FEATURED := 5      # sel value of the Trivia Murder Party 0 card
const CARD := Vector2(640, 180)
const FEAT := Rect2(146, 150, 1308, 196)
const TMP0_LOBBY := preload("res://scripts/tmp0_lobby.gd")
const TMP0_CAST := preload("res://scripts/tmp0_cast.gd")
const TMP0_HOST := preload("res://scripts/tmp0_host.gd")
const REACT := 0.9       # seconds a card wobbles for (then its toy page opens)
const PAGES := ["res://scripts/jb_soup.gd", "res://scripts/jb_horse.gd", "res://scripts/jb_potato.gd", "res://scripts/jb_chat.gd"]
const LINE_T := 3.0      # seconds a card shows its line

const GAMES := [
	{"name": "Is It Soup?", "blurb": "The argument that ended Thanksgiving.", "col": "ff7a59", "pic": "soup",
		"lines": ["Cereal IS soup. Court adjourned.", "The ocean? Salty soup. Next.", "BUUURP. Objection noted."]},
	{"name": "Draw a Horse", "blurb": "From memory. In nine seconds.", "col": "5b8def", "pic": "horse",
		"lines": ["That's a table with feelings.", "Neigh? Nay.", "Five legs. Bold choice."]},
	{"name": "The Potato Knows", "blurb": "Lie to your friends. Not to the potato.", "col": "f2b632", "pic": "potato",
		"lines": ["The potato is disappointed.", "LIAR! (The potato saw you.)", "It has many eyes. All on you."]},
	{"name": "Grandma's Group Chat", "blurb": "Autocorrect picks the winner.", "col": "3fb98a", "pic": "phone",
		"lines": ["OMG, Grandma sent 47 thumbs.", "\"Happy bathday, Dennis.\"", "WHY IS SHE TYPING AGAIN."]},
]

var sel := 0
var pokes: Array = [0, 0, 0, 0]
var _poked_at: Array = [-100.0, -100.0, -100.0, -100.0]
var _noises := {}
var lobby: Control       # tmp0_lobby.gd, built the first time it's chosen
var page: Control        # the open toy page, if any
var pending := -1        # a poked card whose page opens when its wobble ends
var _pending_left := 0.0
var _pages := {}         # card index -> its page, built the first time


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func open() -> void:
	sel = FEATURED
	visible = true
	pending = -1
	if lobby != null:
		lobby.visible = false
	if page != null:
		page.visible = false
	hints_changed.emit()


func in_lobby() -> bool:
	return lobby != null and lobby.visible


func in_page() -> bool:
	return page != null and page.visible


## The screen that gets the input instead of the menu (the lobby or a page).
func _sub() -> Control:
	if in_lobby():
		return lobby
	if in_page():
		return page
	return null


func hints() -> Array:
	if _sub() != null:
		return _sub().hints()
	return [["nav", "Choose"], ["confirm", "Play" if sel == FEATURED else "Poke it"], ["cancel", "Back"]]


func nav(a: String) -> void:
	if _sub() != null:
		_sub().nav(a)
		return
	pending = -1   # moved away mid-wobble: no page
	var s := sel
	match a:
		"nav_left":
			if s < BACK and s % 2 == 1:
				s -= 1
		"nav_right":
			if s < BACK and s % 2 == 0:
				s += 1
		"nav_up":
			if s == FEATURED:
				pass
			elif s < 2:
				s = FEATURED
			else:
				s = 2 if s == BACK else s - 2
		"nav_down":
			if s == FEATURED:
				s = 0
			elif s != BACK:
				s = s + 2 if s < 2 else BACK
	_select(s)


func _select(s: int) -> void:
	if s != sel:
		sel = s
		UI.play_ui("move")
		hints_changed.emit()


## Back / cancel: steps back inside the lobby, otherwise leaves JohnBOX.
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
	pokes[sel] = int(pokes[sel]) + 1
	_poked_at[sel] = Game.now()
	Sfx.play_ex(_noise(sel), "SFX", 0.07, -2.0)
	pending = sel
	_pending_left = REACT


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
	UI.play_ui("confirm")
	if lobby == null:
		lobby = TMP0_LOBBY.new()
		lobby.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(lobby)
		lobby.closed.connect(func() -> void:
			sel = FEATURED
			hints_changed.emit())
		lobby.hints_changed.connect(func() -> void: hints_changed.emit())
	lobby.open()
	hints_changed.emit()


# ------------------------------------------------------------------ layout + mouse

## The screen is laid out at 1600x900 and scaled to fit.
func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600, 900) * k) * 0.5)


func _rect(i: int) -> Rect2:
	if i == BACK:
		return Rect2(600, 756, 400, 60)
	if i == FEATURED:
		return FEAT
	return Rect2(Vector2(146.0 + (i % 2) * 668.0, 362.0 + floorf(i / 2.0) * 194.0), CARD)


func _at(p: Vector2) -> int:
	var q: Vector2 = _fit().affine_inverse() * p
	for i in 6:
		if _rect(i).has_point(q):
			return i
	return -1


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
	draw_rect(Rect2(Vector2.ZERO, size), Color("3a1d6e"))
	# slow sunburst
	var mid := size * Vector2(0.5, 0.45)
	var far := size.length()
	for i in 12:
		var a := t * 0.06 + TAU * i / 12.0
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a) * far, mid + Vector2.from_angle(a + TAU / 24.0) * far]), Color("472583"))
	var fit := _fit()
	draw_set_transform_matrix(fit)
	_logo(t)
	_featured(t, fit)
	for i in 4:
		if i != sel:
			_card(i, t, fit)
	if sel < 4:
		_card(sel, t, fit)
	draw_set_transform_matrix(fit)
	var r := _rect(BACK)
	var on := sel == BACK
	draw_style_box(UI.panel(Color("ffd23f") if on else Color("241046"), UI.INK if on else UI.CREAM, 30, 4, 0), r)
	_center(UI.font(), "Back to Goober Lagoon", Vector2(r.get_center().x, r.position.y + 40), 26, UI.INK if on else Color.WHITE, 0)


func _logo(t: float) -> void:
	var f: Font = UI.font_title()
	var word := "JohnBOX"
	var fs := 84
	var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := 800.0 - w * 0.5
	for i in word.length():
		var ch := word[i]
		var y := 92.0 + sin(t * 3.0 + i * 0.8) * 6.0
		draw_string_outline(f, Vector2(x, y + 7), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(UI.INK, 0.6))
		UI.draw_text(self, f, Vector2(x, y), ch, fs, UI.GOLD if i < 4 else Color("ff6fae"), 18)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_center(UI.font(), "GAMES", Vector2(800, 134), 26, Color.WHITE, 8)


func _card(i: int, t: float, fit: Transform2D) -> void:
	var g: Dictionary = GAMES[i]
	var r := _rect(i)
	var since: float = t - float(_poked_at[i])
	var rot := 0.0
	var off := Vector2.ZERO
	var sc := Vector2.ONE
	if i == sel:
		sc *= 1.03
		rot = sin(t * 3.0) * 0.012
	if since < REACT:
		var k := 1.0 - since / REACT
		match i:
			0:   # a burp: swells up and settles
				sc *= 1.0 + 0.1 * k * absf(sin(since * 14.0))
			1:   # a horse: bucks
				off.y = -absf(sin(since * 12.0)) * 34.0 * k
				rot += sin(since * 12.0) * 0.1 * k
			2:   # the potato: shakes its head
				off.x = sin(since * 42.0) * 22.0 * k
			_:   # jelly
				sc *= Vector2(1.0 + sin(since * 24.0) * 0.1 * k, 1.0 - sin(since * 24.0) * 0.1 * k)
	var c := r.get_center() + off
	draw_set_transform_matrix(fit * Transform2D(rot, sc, 0.0, c))
	var b := Rect2(-CARD * 0.5, CARD)
	draw_style_box(UI.panel(Color(str(g["col"])), UI.GOLD if i == sel else UI.INK, 28, 8 if i == sel else 5, 0), b)
	var card := fit * Transform2D(rot, sc, 0.0, c)
	draw_set_transform_matrix(card * Transform2D(0.0, Vector2(0.76, 0.76), 0.0, Vector2(-216, 0)))
	draw_circle(Vector2.ZERO, 92, Color(1, 1, 1, 0.25))
	_pic(str(g["pic"]), Vector2.ZERO, since < REACT)
	draw_set_transform_matrix(card)
	var f: Font = UI.font_title()
	var fs := 42
	while f.get_string_size(str(g["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 410.0:
		fs -= 2
	UI.draw_text(self, f, Vector2(-112, -26), str(g["name"]), fs, Color.WHITE, 12)
	if since < LINE_T:
		var lines: Array = g["lines"]
		var line: String = lines[(int(pokes[i]) - 1) % lines.size()]
		draw_style_box(UI.panel(Color.WHITE, UI.INK, 20, 4, 0), Rect2(-116, -6, 420, 72))
		_center(UI.font(), line, Vector2(94, 38), 23, UI.INK, 0)
	else:
		UI.draw_text(self, UI.font(), Vector2(-112, 18), str(g["blurb"]), 21, Color.WHITE, 6)
		UI.draw_text(self, UI.font(), Vector2(-112, 58), "Coming soon-ish", 20, UI.GOLD_SOFT, 6)


## The featured card: Trivia Murder Party 0, a real game (its lobby).
func _featured(t: float, fit: Transform2D) -> void:
	var on := sel == FEATURED
	var r := FEAT
	var x := fit * Transform2D(sin(t * 3.0) * 0.006 if on else 0.0, Vector2.ONE * (1.025 if on else 1.0), 0.0, r.get_center())
	draw_set_transform_matrix(x)
	var b := Rect2(-r.size * 0.5, r.size)
	draw_style_box(UI.panel(Color("1c0f33"), UI.GOLD if on else Color("8df57a"), 30, 8 if on else 5, 0), b)
	# a faint green glow strip and a few stars
	draw_style_box(UI.panel(Color(0.55, 1.0, 0.6, 0.07), Color(0, 0, 0, 0), 24, 0, 0), Rect2(b.position + Vector2(12, 12), Vector2(b.size.x - 24, b.size.y - 24)))
	for k in 9:
		draw_circle(Vector2(-600.0 + fposmod(k * 157.0, 1200.0), -80.0 + fposmod(k * 61.0, 160.0)), 2.0, Color(1, 1, 1, 0.25 + 0.2 * sin(t * 1.4 + k)))
	TMP0_HOST.draw_host(self, x * Transform2D(0.0, Vector2(0.36, 0.36), 0.0, Vector2(-548, 12)), t, on, TMP0_HOST.PROUD)
	draw_set_transform_matrix(x)
	var f: Font = UI.font_title()
	UI.draw_text(self, f, Vector2(-450, -10), "Trivia Murder Party", 60, Color("f6f0ff"), 12)
	var w := f.get_string_size("Trivia Murder Party ", HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	UI.draw_text(self, f, Vector2(-450 + w, -4 + sin(t * 4.0) * 4.0), "0", 80, UI.GOLD, 12)
	UI.draw_text(self, UI.font(), Vector2(-448, 44), "1 to 12 players. Pass the controller!", 26, UI.GOLD_SOFT if on else Color.WHITE, 6)
	if on:
		UI.draw_text(self, UI.font(), Vector2(-448, 80), "Play!", 24, UI.GOLD, 6)
	# NEW! badge
	draw_set_transform_matrix(x * Transform2D(-0.2, Vector2.ONE * (1.0 + 0.06 * sin(t * 5.0)), 0.0, Vector2(-612, -76)))
	var star := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0
		star.append(Vector2.from_angle(a) * (40.0 if k % 2 == 0 else 30.0))
	draw_colored_polygon(star, UI.RED)
	star.append(star[0])
	draw_polyline(star, UI.INK, 4.0, true)
	_center(f, "NEW!", Vector2(0, 8), 22, Color.WHITE, 5)
	# a few of the cast, peeking along the right
	var ids: Array = [0, 2, 3, 14]
	for k in ids.size():
		var id: int = ids[k]
		TMP0_CAST.draw(self, id, x * Transform2D(0.0, Vector2(0.62, 0.62), 0.0, Vector2(300.0 + k * 96.0, 14)), t, TMP0_CAST.HAPPY if on else TMP0_CAST.IDLE, fposmod(t + k * 0.3, 1.6))
	draw_set_transform_matrix(fit)


func _center(f: Font, s: String, p: Vector2, fs: int, col: Color, outline: int) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	UI.draw_text(self, f, p - Vector2(w * 0.5, 0), s, fs, col, outline)


func _eyes(c: Vector2, gap: float, r: float, shocked: bool) -> void:
	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(gap * s, 0)
		draw_circle(e, r + 3, UI.INK)
		draw_circle(e, r, Color.WHITE)
		draw_circle(e, r * (0.3 if shocked else 0.55), UI.INK)


func _pic(kind: String, c: Vector2, shocked: bool) -> void:
	var t: float = Game.now()
	match kind:
		"soup":
			var bowl := PackedVector2Array()
			for k in 17:
				bowl.append(c + Vector2(cos(PI * k / 16.0) * 66.0, sin(PI * k / 16.0) * 58.0))
			draw_colored_polygon(bowl, Color("fff3d6"))
			bowl.append(bowl[0])
			draw_polyline(bowl, UI.INK, 6.0, true)
			draw_rect(Rect2(c + Vector2(-60, -8), Vector2(120, 14)), Color("e0542f"))
			_eyes(c + Vector2(0, 22), 22, 11, shocked)
			for k in 3:
				var sx := c.x - 30.0 + k * 30.0
				var pts := PackedVector2Array()
				for j in 9:
					pts.append(Vector2(sx + sin(t * 4.0 + j * 0.9 + k) * 6.0, c.y - 18.0 - j * 6.0))
				draw_polyline(pts, Color(1, 1, 1, 0.8), 5.0, true)
		"horse":
			# exactly as well drawn as the game deserves
			for lx: float in [-40.0, -22.0, 18.0, 34.0, 48.0]:
				draw_line(c + Vector2(lx, 16), c + Vector2(lx - 4, 66), UI.INK, 7.0)
			draw_rect(Rect2(c + Vector2(-54, -22), Vector2(106, 42)), UI.INK)
			draw_rect(Rect2(c + Vector2(-48, -16), Vector2(94, 30)), Color("c98a4b"))
			draw_line(c + Vector2(40, -16), c + Vector2(58, -54), UI.INK, 22.0)
			draw_line(c + Vector2(40, -16), c + Vector2(58, -54), Color("c98a4b"), 12.0)
			draw_line(c + Vector2(-52, -14), c + Vector2(-76, 16), UI.INK, 6.0)
			_eyes(c + Vector2(58, -54), 14, 10, shocked)
		"potato":
			var pot := PackedVector2Array()
			for k in 24:
				var a := TAU * k / 24.0
				pot.append(c + Vector2(cos(a) * (52.0 + sin(a * 3.0) * 5.0), sin(a) * (68.0 + cos(a * 2.0) * 5.0)))
			draw_colored_polygon(pot, Color("b98a52"))
			pot.append(pot[0])
			draw_polyline(pot, UI.INK, 6.0, true)
			_eyes(c + Vector2(0, -16), 22, 15, shocked)
			draw_line(c + Vector2(-18, 28), c + Vector2(18, 22 if shocked else 28), UI.INK, 6.0)
			for d: Vector2 in [Vector2(-28, 40), Vector2(24, 46), Vector2(6, -50)]:
				draw_circle(c + d, 4, Color("7a5630"))
		_:
			draw_style_box(UI.panel(Color("2b2f4a"), UI.INK, 16, 6, 0), Rect2(c + Vector2(-42, -74), Vector2(84, 148)))
			draw_rect(Rect2(c + Vector2(-32, -60), Vector2(64, 114)), Color("d9f2ff"))
			_eyes(c + Vector2(0, -32), 14, 9, shocked)
			draw_arc(c + Vector2(0, -8), 12, 0.2, PI - 0.2, 12, UI.INK, 5.0)
			for k in 3:
				draw_circle(c + Vector2(-16.0 + k * 16.0, 34.0 + sin(t * 5.0 + k) * 3.0), 6, Color("3fb98a"))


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
			0:   # burp: low, fluttery and wet
				f = 92.0 - 34.0 * u + 9.0 * sin(TAU * 23.0 * t)
				amp = 0.55 + 0.45 * sin(TAU * 31.0 * t)
			1:   # whinny by someone who has never met a horse
				f = (720.0 - 420.0 * u) * (1.0 + 0.16 * sin(TAU * 13.0 * t))
				amp = 0.75 + 0.25 * sin(TAU * 13.0 * t)
			2:   # sad trombone
				var step := mini(int(u * 4.0), 3)
				f = notes[step]
				if step == 3:
					f *= 1.0 + 0.05 * sin(TAU * 6.0 * t)
				amp = minf(1.0, fposmod(u * 4.0, 1.0) * 14.0)
			_:   # boing, then a tiny ding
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
