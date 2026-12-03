extends Control
## JohnBOX Games: the party-game menu behind the title screen (hud.gd opens it
## and passes input on). The four games are placeholders: poking one makes it
## react with a wobble, a line and a silly noise. To make one real, start it
## from choose().

signal back

const UI := preload("res://scripts/ui_kit.gd")
const BACK := 4          # sel value of the Back button
const CARD := Vector2(640, 256)
const REACT := 0.9       # seconds a card wobbles for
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


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func open() -> void:
	sel = 0
	visible = true


func nav(a: String) -> void:
	var s := sel
	match a:
		"nav_left":
			if s != BACK and s % 2 == 1:
				s -= 1
		"nav_right":
			if s != BACK and s % 2 == 0:
				s += 1
		"nav_up":
			s = 2 if s == BACK else (s - 2 if s >= 2 else s)
		"nav_down":
			s = s + 2 if s < 2 else BACK
	_select(s)


func _select(s: int) -> void:
	if s != sel:
		sel = s
		UI.play_ui("move")


func choose() -> void:
	if sel == BACK:
		back.emit()
		return
	pokes[sel] = int(pokes[sel]) + 1
	_poked_at[sel] = Game.now()
	Sfx.play_ex(_noise(sel), "SFX", 0.07, -2.0)


# ------------------------------------------------------------------ layout + mouse

## The screen is laid out at 1600x900 and scaled to fit.
func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600, 900) * k) * 0.5)


func _rect(i: int) -> Rect2:
	if i == BACK:
		return Rect2(600, 752, 400, 60)
	return Rect2(Vector2(146.0 + (i % 2) * 668.0, 190.0 + floorf(i / 2.0) * 280.0), CARD)


func _at(p: Vector2) -> int:
	var q: Vector2 = _fit().affine_inverse() * p
	for i in 5:
		if _rect(i).has_point(q):
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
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


func _process(_d: float) -> void:
	if visible:
		queue_redraw()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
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
	var fs := 104
	var w := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := 800.0 - w * 0.5
	for i in word.length():
		var ch := word[i]
		var y := 118.0 + sin(t * 3.0 + i * 0.8) * 7.0
		draw_string_outline(f, Vector2(x, y + 7), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 22, Color(UI.INK, 0.6))
		UI.draw_text(self, f, Vector2(x, y), ch, fs, UI.GOLD if i < 4 else Color("ff6fae"), 18)
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_center(UI.font(), "GAMES", Vector2(800, 168), 32, Color.WHITE, 8)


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
	draw_circle(Vector2(-210, 0), 92, Color(1, 1, 1, 0.25))
	_pic(str(g["pic"]), Vector2(-210, 0), since < REACT)
	var f: Font = UI.font_title()
	var fs := 44
	while f.get_string_size(str(g["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 400.0:
		fs -= 2
	UI.draw_text(self, f, Vector2(-100, -30), str(g["name"]), fs, Color.WHITE, 12)
	if since < LINE_T:
		var lines: Array = g["lines"]
		var line: String = lines[(int(pokes[i]) - 1) % lines.size()]
		draw_style_box(UI.panel(Color.WHITE, UI.INK, 20, 4, 0), Rect2(-104, 8, 408, 76))
		_center(UI.font(), line, Vector2(100, 54), 23, UI.INK, 0)
	else:
		UI.draw_text(self, UI.font(), Vector2(-100, 22), str(g["blurb"]), 21, Color.WHITE, 6)
		UI.draw_text(self, UI.font(), Vector2(-100, 80), "Coming soon-ish", 20, UI.GOLD_SOFT, 6)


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
