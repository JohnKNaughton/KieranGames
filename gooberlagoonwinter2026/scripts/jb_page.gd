extends Control
## Base for the JohnBOX placeholder "toy pages" (jb_soup.gd, jb_horse.gd,
## jb_potato.gd, jb_chat.gd): one silly fake game screen each, no scoring,
## just things to press that react. johnbox.gd owns the page and forwards
## nav() / choose() / cancel() (pad and keys); the mouse arrives here.
## A page lists its pressable things in `items` ([{"id", "rect"}] laid out at
## 1600x900); "back" is the Back button. Pressing one calls _press(id).

signal closed          # Back: return to the JohnBOX menu
signal hints_changed   # the footer's button hints changed; read hints()

const UI := preload("res://scripts/ui_kit.gd")
const SR := 22050
const BACK_RECT := Rect2(40, 752, 250, 74)

var title := ""
var col := Color.WHITE
var items: Array = []  # [{"id": String, "rect": Rect2}]
var sel := 0
var taps := {}         # id -> times pressed (the tests read this)
var last := ""         # the last thing that reacted
var _tap_t := {}       # id -> when it was last pressed (animations)
var _say := ""         # the page character's current line
var _say_t := -100.0
var _sounds := {}
var _wrap_cache := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open() -> void:
	visible = true
	sel = 0
	_on_open()
	hints_changed.emit()


func hints() -> Array:
	return [["nav", "Choose"], ["confirm", "Press"], ["cancel", "Back"]]


func item_id() -> String:
	return str(items[sel]["id"])


func index_of(id: String) -> int:
	for i in items.size():
		if str(items[i]["id"]) == id:
			return i
	return -1


func is_sel(id: String) -> bool:
	return item_id() == id


## Seconds since `id` was last pressed (large if never).
func since(id: String) -> float:
	return Game.now() - float(_tap_t.get(id, -100.0))


func say(s: String) -> void:
	_say = s
	_say_t = Game.now()


## Picks the next line from a list, cycling so repeats come last.
func pick(lines: Array, n: int) -> String:
	return str(lines[n % lines.size()])


# ------------------------------------------------------------------ input

## Moves the cursor to the nearest item in that direction.
func nav(a: String) -> void:
	var dir: Vector2 = {"nav_left": Vector2.LEFT, "nav_right": Vector2.RIGHT, "nav_up": Vector2.UP, "nav_down": Vector2.DOWN}.get(a, Vector2.ZERO)
	var c: Vector2 = (items[sel]["rect"] as Rect2).get_center()
	var best := -1
	var best_s := INF
	for i in items.size():
		if i == sel:
			continue
		var d: Vector2 = (items[i]["rect"] as Rect2).get_center() - c
		var along := d.dot(dir)
		if along < 8.0:
			continue
		var side := absf(d.dot(Vector2(dir.y, -dir.x)))
		var s := along + side * 2.2
		if s < best_s:
			best_s = s
			best = i
	if best >= 0:
		_hover(best)


func _hover(i: int) -> void:
	if i != sel:
		sel = i
		UI.play_ui("move")


func choose() -> void:
	var id := item_id()
	if id == "back":
		close()
		return
	taps[id] = int(taps.get(id, 0)) + 1
	_tap_t[id] = Game.now()
	last = id
	_press(id)


func cancel() -> void:
	close()


func close() -> void:
	UI.play_ui("back")
	visible = false
	closed.emit()


## Override: what pressing `id` does.
func _press(_id: String) -> void:
	pass


## Override: reset when the page opens.
func _on_open() -> void:
	pass


## Override: a page may take mouse events first (e.g. drawing). Return true if used.
func _mouse(_e: InputEvent, _q: Vector2) -> bool:
	return false


func _fit() -> Transform2D:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	return Transform2D(0.0, Vector2(k, k), 0.0, (size - Vector2(1600, 900) * k) * 0.5)


func _design(p: Vector2) -> Vector2:
	return _fit().affine_inverse() * p


func _hit(q: Vector2) -> int:
	for i in items.size():
		if (items[i]["rect"] as Rect2).has_point(q):
			return i
	return -1


func _gui_input(e: InputEvent) -> void:
	var q := _design(e.position) if (e is InputEventMouse) else Vector2.ZERO
	if (e is InputEventMouse) and _mouse(e, q):
		return
	if e is InputEventMouseMotion:
		var i := _hit(q)
		if i >= 0:
			_hover(i)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := _hit(q)
		if i < 0:
			return
		if Game.hud != null:
			Game.hud._title_ok()   # swallow the click's own confirm press
		sel = i
		choose()


func _process(_d: float) -> void:
	if visible:
		_tick(_d)
		queue_redraw()


## Override: per-frame updates.
func _tick(_d: float) -> void:
	pass


# ------------------------------------------------------------------ drawing

func _draw() -> void:
	var t: float = Game.now()
	draw_rect(Rect2(Vector2.ZERO, size), col.darkened(0.55))
	var mid := size * Vector2(0.5, 0.5)
	var far := size.length()
	for i in 12:
		var a := t * 0.05 + TAU * i / 12.0
		draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a) * far, mid + Vector2.from_angle(a + TAU / 24.0) * far]), col.darkened(0.45))
	var fit := _fit()
	draw_set_transform_matrix(fit)
	# title banner
	var f: Font = UI.font_title()
	var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 60).x
	draw_style_box(UI.panel(col, UI.INK, 30, 6, 0), Rect2(800 - w * 0.5 - 40, 22, w + 80, 92))
	UI.draw_text(self, f, Vector2(800 - w * 0.5, 90), title, 60, Color.WHITE, 12)
	_draw_page(t, fit)
	draw_set_transform_matrix(fit)
	button("back", BACK_RECT, "Back", Color("241046"))


## Override: the page's own drawing (in 1600x900 coordinates).
func _draw_page(_t: float, _fit_xf: Transform2D) -> void:
	pass


## A chunky button that bounces when pressed and glows gold when selected.
func button(id: String, r: Rect2, label: String, bg: Color, fs: int = 34) -> void:
	var on := is_sel(id)
	var k := maxf(0.0, 1.0 - since(id) / 0.35)
	var sc := (1.05 if on else 1.0) - 0.08 * k * absf(sin(since(id) * 20.0))
	draw_set_transform_matrix(_fit() * Transform2D(0.0, Vector2(sc, sc), 0.0, r.get_center()))
	var b := Rect2(-r.size * 0.5, r.size)
	draw_style_box(UI.panel(UI.GOLD if on else bg, UI.INK if on else UI.CREAM, 24, 5, 0), b)
	var f: Font = UI.font_title()
	while fs > 16 and f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 24:
		fs -= 2
	text_c(f, label, Vector2(0, fs * 0.36), fs, UI.INK if on else Color.WHITE, 0 if on else 8)
	draw_set_transform_matrix(_fit())


## Gold selection outline around a non-button item.
func cursor(r: Rect2, t: float) -> void:
	var g := 6.0 + sin(t * 6.0) * 2.0
	draw_style_box(UI.panel(Color(0, 0, 0, 0), UI.GOLD, 26, 6, 0), r.grow(g))


func text_c(f: Font, s: String, p: Vector2, fs: int, c: Color, outline: int) -> void:
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	UI.draw_text(self, f, p - Vector2(w * 0.5, 0), s, fs, c, outline)


func wrap_text(s: String, f: Font, fs: int, w: float) -> PackedStringArray:
	var key := "%s|%d|%d" % [s, fs, int(w)]
	if _wrap_cache.has(key):
		return _wrap_cache[key]
	var out := PackedStringArray()
	var cur := ""
	for word in s.split(" "):
		var t := word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			out.append(cur)
			cur = word
		else:
			cur = t
	out.append(cur)
	if _wrap_cache.size() > 64:
		_wrap_cache.clear()
	_wrap_cache[key] = out
	return out


## Wrapped text, centred on x, from baseline y. Returns the y after it.
func para(s: String, x: float, y: float, w: float, fs: int, c: Color, outline: int = 0) -> float:
	var f: Font = UI.font()
	for ln in wrap_text(s, f, fs, w):
		text_c(f, ln, Vector2(x, y), fs, c, outline)
		y += fs * 1.25
	return y


## Speech bubble with the current line; pops in when the line changes.
func bubble(r: Rect2, tail: Vector2, fs: int = 30) -> void:
	if _say == "":
		return
	var k := clampf((Game.now() - _say_t) / 0.18, 0.0, 1.0)
	var sc := 0.85 + 0.15 * k + 0.05 * sin(k * PI)
	draw_set_transform_matrix(_fit() * Transform2D(0.0, Vector2(sc, sc), 0.0, r.get_center()))
	var b := Rect2(-r.size * 0.5, r.size)
	var tl := tail - r.get_center()
	var bx := clampf(tl.x, b.position.x + 40, b.end.x - 40)
	var by := b.end.y - 4 if tl.y > 0 else b.position.y + 4
	var tri := PackedVector2Array([Vector2(bx - 30, by), tl, Vector2(bx + 30, by)])
	draw_colored_polygon(tri, Color.WHITE)
	draw_polyline(tri, UI.INK, 5.0, true)
	draw_style_box(UI.panel(Color.WHITE, UI.INK, 26, 5, 0), b)
	draw_colored_polygon(PackedVector2Array([tri[0] + Vector2(4, -6 if tl.y > 0 else 6), tri[1] * 0.92 + Vector2(bx, by) * 0.08, tri[2] + Vector2(-4, -6 if tl.y > 0 else 6)]), Color.WHITE)
	var lines := wrap_text(_say, UI.font(), fs, r.size.x - 44)
	var y := -lines.size() * fs * 1.25 * 0.5 + fs * 0.9
	for ln in lines:
		text_c(UI.font(), ln, Vector2(0, y), fs, UI.INK, 0)
		y += fs * 1.25
	draw_set_transform_matrix(_fit())


## Cartoon eyes (shared look with johnbox.gd's pictures).
func eyes(c: Vector2, gap: float, r: float, look: Vector2 = Vector2.ZERO, shocked: bool = false) -> void:
	for s: float in [-1.0, 1.0]:
		var e := c + Vector2(gap * s, 0)
		draw_circle(e, r + 3, UI.INK)
		draw_circle(e, r, Color.WHITE)
		draw_circle(e + look * r * 0.35, r * (0.3 if shocked else 0.55), UI.INK)


func ellipse(c: Vector2, rx: float, ry: float, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func blob(pts: PackedVector2Array, fill: Color, w: float = 5.0) -> void:
	draw_colored_polygon(pts, fill)
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, UI.INK, w, true)


func disc(c: Vector2, r: float, fill: Color, w: float = 5.0) -> void:
	draw_circle(c, r, fill)
	draw_arc(c, r, 0.0, TAU, 32, UI.INK, w, true)


# ------------------------------------------------------------------ noises

## Plays a silly noise, built the first time it's needed.
func noise(id: String, vol: float = -3.0) -> void:
	if not _sounds.has(id):
		_sounds[id] = _build(id)
	Sfx.play_ex(_sounds[id], "SFX", 0.06, vol)


func _build(id: String) -> AudioStreamWAV:
	var dur: float = {"boing": 0.6, "ding": 0.5, "buzz": 0.45, "splash": 0.5, "stamp": 0.3, "pop": 0.15, "trombone": 1.1,
		"gasp": 0.45, "whinny": 0.9, "giggle": 0.7, "ring": 1.2, "blip": 0.09, "scribble": 0.12, "tada": 0.8, "slurp": 0.6, "whoosh": 0.4}.get(id, 0.3)
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var ph := 0.0
	var lp := 0.0
	for k in n:
		var t := float(k) / SR
		var u := t / dur
		var x := 0.0
		var f := 440.0
		match id:
			"boing":
				f = 170.0 + 170.0 * absf(sin(TAU * 4.5 * t)) * (1.0 - u)
				ph += f / SR
				x = tanh(1.8 * sin(TAU * ph)) * (1.0 - u)
			"ding":
				x = (sin(TAU * 1320.0 * t) + 0.4 * sin(TAU * 2640.0 * t)) * exp(-t * 7.0)
			"buzz":
				ph += (110.0 if u < 0.45 or u > 0.55 else 0.0) / SR
				x = tanh(5.0 * sin(TAU * ph)) * (0.0 if (u > 0.45 and u < 0.55) else 0.6)
			"splash":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
				x = lp * 2.0 * exp(-t * 6.0) * minf(1.0, t / 0.01)
			"stamp":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.5)
				x = sin(TAU * (90.0 - 40.0 * u) * t) * exp(-t * 18.0) * 1.2 + lp * exp(-t * 60.0)
			"pop":
				ph += (400.0 + 1400.0 * u) / SR
				x = sin(TAU * ph) * (1.0 - u)
			"trombone":
				var notes: Array = [233.0, 220.0, 208.0, 196.0]
				var st := mini(int(u * 4.0), 3)
				f = notes[st] * (1.0 + (0.05 * sin(TAU * 6.0 * t) if st == 3 else 0.0))
				ph += f / SR
				x = (sin(TAU * ph) * 0.6 + sin(TAU * ph * 2.0) * 0.3 + sin(TAU * ph * 3.0) * 0.2) * minf(1.0, fposmod(u * 4.0, 1.0) * 14.0)
			"gasp":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.15 + 0.5 * u)
				x = lp * 2.2 * sin(PI * u)
			"whinny":
				f = (720.0 - 420.0 * u) * (1.0 + 0.16 * sin(TAU * 13.0 * t))
				ph += f / SR
				x = tanh(1.8 * sin(TAU * ph)) * (0.75 + 0.25 * sin(TAU * 13.0 * t))
			"giggle":
				var hk := int(u * 6.0)
				var on := fposmod(u * 6.0, 1.0) < 0.6
				ph += (520.0 + 90.0 * ((hk * 3) % 4)) / SR
				x = sin(TAU * ph) * (1.0 if on else 0.0) * 0.8
			"ring":
				var on2 := fposmod(t, 0.6) < 0.4
				x = (sin(TAU * 880.0 * t) + sin(TAU * 1100.0 * t)) * 0.4 * (1.0 if on2 else 0.0) * (0.6 + 0.4 * signf(sin(TAU * 20.0 * t)))
			"blip":
				ph += (600.0 + rng.randf_range(-40, 40)) / SR
				x = sin(TAU * ph) * (1.0 - u)
			"scribble":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.6)
				x = lp * 0.8 * sin(PI * u)
			"tada":
				var nt: Array = [523.25, 659.25, 783.99, 1046.5]
				var s2 := mini(int(u * 5.0), 3)
				ph += float(nt[s2]) / SR
				x = (sin(TAU * ph) + 0.3 * sin(TAU * ph * 2.0)) * 0.6
			"slurp":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.2)
				ph += (200.0 + 500.0 * u) / SR
				x = lp * 1.2 * sin(TAU * ph * 0.5) + sin(TAU * ph) * 0.2
			"whoosh":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.05 + 0.4 * sin(PI * u))
				x = lp * 2.5 * sin(PI * u)
		var env := minf(1.0, t / 0.004) * minf(1.0, (dur - t) / 0.04)
		out[k] = x * env
	var peak := 0.001
	for v in out:
		peak = maxf(peak, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for k in n:
		bytes.encode_s16(k * 2, int(clampf(out[k] / peak * 0.5, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.data = bytes
	return w
