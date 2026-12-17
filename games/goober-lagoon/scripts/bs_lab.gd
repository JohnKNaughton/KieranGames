extends Control
## THE SLOP LAB (META): the title-menu screen where Goo Jars buy unlocks.
## SHELL wiring (bs_title.gd), all guarded:
##   var lab = load("res://scripts/bs_lab.gd").new(); lab.pads = pads; lab.flow = self; add_child(lab)
##   lab.closed.connect(func(): show_title())   # or set state back to "title"
##   lab.open()          # hide your title screen while it's up; ○ / Esc closes it (emits closed)
## Pages: UNLOCKS (5 columns: snacks / draft / loadouts / heroes / mutators + a detail panel and the
## TRUE FINALE teaser), FEATS, STATS. ▲ from the top row reaches the page tabs; ◀ ▶ there flips pages.
## ✕ on a buyable unlock = goo-pour animation + "UNLOCKED!" stamp (sfx coin/oneup, announcer oneup).
## Draws in a 1600 x 900 design space scaled to fit the viewport.
## Tests: `lab.pads.press(-1, key, 2)`; `lab.page`, `lab.col`, `lab.row`, `lab.select(id)`, `lab.anim`.

signal closed

const UI := preload("res://scripts/ui_kit.gd")
const Meta := preload("res://scripts/bs_meta.gd")
const Unlocks := preload("res://scripts/bs_unlocks.gd")
const Feats := preload("res://scripts/bs_feats.gd")
const PAUSE := preload("res://scripts/bs_pause.gd")
const DESIGN := Vector2(1600, 900)
const SLIME := Color("9bff3a")
const SLIME_DK := Color("16480e")
const GOLD := Color("ffd23f")
const PAGES := ["UNLOCKS", "FEATS", "STATS", "HATS"]   # HATS: bs_hats.gd draws + steers page 3
const HATS_PAGE := 3
const ROWS_VIS := 9
const COL_X := 36.0
const COL_W := 206.0
const ROW_Y := 236.0
const ROW_H := 60.0

var pads
var flow
var page := 0
var col := 0
var row := 0
var on_tabs := false
var scroll := [0, 0, 0, 0, 0]
var t := 0.0
var anim := {}            # buy animation: {id, t, rect}
var _shake := 0.0
var _parts: Array = []    # confetti: {p, v, c, life, r}
var _bubbles: Array = []
var _own_pads := false
var _own_sfx = null
var _xf := Transform2D.IDENTITY


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for i in 34:
		_bubbles.append(_new_bubble(true))


func open() -> void:
	if pads == null:
		pads = PAUSE.Pads.new()
		_own_pads = true
	Meta.reload_profile()
	visible = true
	t = 0.0
	anim = {}
	on_tabs = false
	page = 0
	_clamp_sel()
	_mark_seen()
	_sfx("ui_ok")
	queue_redraw()


func close() -> void:
	visible = false
	Meta.save_profile()
	closed.emit()


func items_in(c: int) -> Array:
	return Unlocks.in_cat(str(Unlocks.CATS[c][0]))


func current_id() -> String:
	var its := items_in(col)
	if its.is_empty():
		return ""
	return str(its[clampi(row, 0, its.size() - 1)]["id"])


## Tests / deep links: put the cursor on an unlock.
func select(id: String) -> void:
	for c in Unlocks.CATS.size():
		var its := items_in(c)
		for r in its.size():
			if str(its[r]["id"]) == id:
				col = c
				row = r
				page = 0
				on_tabs = false
				_clamp_sel()
				return


func _clamp_sel() -> void:
	col = clampi(col, 0, Unlocks.CATS.size() - 1)
	var n := items_in(col).size()
	row = clampi(row, 0, maxi(0, n - 1))
	if row < int(scroll[col]):
		scroll[col] = row
	elif row >= int(scroll[col]) + ROWS_VIS:
		scroll[col] = row - ROWS_VIS + 1


func _mark_seen() -> void:
	var id := current_id()
	if id != "" and Meta.state(id) in ["buyable", "owned"]:
		Meta.mark_seen(id)


# ------------------------------------------------------------------ input + tick

func _process(delta: float) -> void:
	if not visible:
		return
	t += delta
	if _own_pads:
		pads.poll(minf(delta, 0.1))   # a hitch frame mustn't count as a held-key repeat
	_shake = maxf(0.0, _shake - delta * 3.0)
	_tick_parts(delta)
	_tick_bubbles(delta)
	if not anim.is_empty():
		_tick_anim(delta)
	else:
		_pad_input()
	queue_redraw()


func _input_dir(k: String) -> bool:
	return pads.any_p(k) != -99


func _pad_input() -> void:
	if _input_dir("back"):
		_sfx("ui_back")
		close()
		return
	if page == HATS_PAGE and not on_tabs and ResourceLoader.exists("res://scripts/bs_hats.gd"):
		load("res://scripts/bs_hats.gd").lab_input(self)
		return
	if on_tabs or page != 0:
		if _input_dir("left"):
			page = (page - 1 + PAGES.size()) % PAGES.size()
			_sfx("ui_move")
		elif _input_dir("right"):
			page = (page + 1) % PAGES.size()
			_sfx("ui_move")
		elif _input_dir("down") and (page == 0 or page == HATS_PAGE):
			on_tabs = false
			_sfx("ui_move")
		elif _input_dir("ok") and (page == 0 or page == HATS_PAGE):
			on_tabs = false
		return
	if _input_dir("up"):
		if row == 0:
			on_tabs = true
		else:
			row -= 1
		_sfx("ui_move")
	elif _input_dir("down"):
		row = mini(row + 1, items_in(col).size() - 1)
		_sfx("ui_move")
	elif _input_dir("left"):
		col = (col - 1 + Unlocks.CATS.size()) % Unlocks.CATS.size()
		_sfx("ui_move")
	elif _input_dir("right"):
		col = (col + 1) % Unlocks.CATS.size()
		_sfx("ui_move")
	elif _input_dir("ok"):
		try_buy(current_id())
	_clamp_sel()
	_mark_seen()


## ✕ on an item: buy (with the pour animation) or a "nope" shake.
func try_buy(id: String) -> bool:
	if id == "" or not anim.is_empty():
		return false
	if Meta.state(id) != "buyable":
		_shake = 1.0
		_sfx("ui_back")
		return false
	var cost := int(Unlocks.get_item(id).get("cost", 0))
	anim = {"id": id, "t": 0.0, "cost": cost, "jars0": Meta.jars(), "bought": false, "rect": _card_rect(col, row)}
	_sfx("coin")
	return true


func _tick_anim(delta: float) -> void:
	anim["t"] = float(anim["t"]) + delta
	var at := float(anim["t"])
	if at > 0.35 and at - delta <= 0.35:
		_sfx("jar_glug")   # AUDIO: the goo pour
	if at > 0.35 and at < 1.15 and int(at * 14.0) != int((at - delta) * 14.0):
		_sfx("coin")
	if at >= 1.15 and not bool(anim["bought"]):
		anim["bought"] = true
		Meta.buy(str(anim["id"]))
		var r: Rect2 = anim["rect"]
		_burst(r.get_center(), 70)
		_sfx("unlock_fanfare")
		var hid := str(anim["id"])
		_announce(("hero_" + str(Unlocks.HERO_IDS[hid])) if Unlocks.HERO_IDS.has(hid) else "oneup")
	if at >= 2.3 or (at >= 1.5 and (pads.any_p("ok") != -99 or pads.any_p("back") != -99)):
		anim = {}


func shown_jars() -> int:
	if anim.is_empty():
		return Meta.jars()
	var k := clampf((float(anim["t"]) - 0.35) / 0.8, 0.0, 1.0)
	return int(anim["jars0"]) - int(round(float(anim["cost"]) * k)) if not bool(anim["bought"]) else Meta.jars()


# ------------------------------------------------------------------ sound (guarded)

func _sfx(id: String) -> void:
	if flow != null and is_instance_valid(flow) and flow.has_method("sfx"):
		flow.sfx(id)
		return
	if _own_sfx == null and ResourceLoader.exists("res://scripts/bs_sfx.gd"):
		var s = load("res://scripts/bs_sfx.gd")
		if s != null and s.can_instantiate():
			_own_sfx = s.new()
			if _own_sfx is Node:
				add_child(_own_sfx)
	if _own_sfx != null and _own_sfx.has_method("play"):
		_own_sfx.play(id)


func _announce(id: String) -> void:
	if flow != null and is_instance_valid(flow) and flow.has_method("announce"):
		flow.announce(id)


# ------------------------------------------------------------------ particles

func _burst(at: Vector2, n: int) -> void:
	var cols := [Color("ff5a5a"), Color("4fa3ff"), Color("5ed46a"), GOLD, SLIME, Color("ff4fb0"), Color("c77dff")]
	for i in n:
		var a := randf() * TAU
		var sp := randf_range(180.0, 620.0)
		_parts.append({"p": at, "v": Vector2(cos(a), sin(a)) * sp + Vector2(0, -220), "c": cols[i % cols.size()], "life": randf_range(0.8, 1.6), "r": randf_range(4.0, 9.0), "rot": randf() * TAU})


func _tick_parts(delta: float) -> void:
	for p in _parts:
		p["v"] = (p["v"] as Vector2) * (1.0 - delta * 1.2) + Vector2(0, 900.0 * delta)
		p["p"] = (p["p"] as Vector2) + (p["v"] as Vector2) * delta
		p["life"] = float(p["life"]) - delta
		p["rot"] = float(p["rot"]) + delta * 8.0
	_parts = _parts.filter(func(p: Dictionary) -> bool: return float(p["life"]) > 0.0)


func _new_bubble(anywhere: bool) -> Dictionary:
	var tank := randi() % 2
	var x := (randf_range(-6, 1572) if randf() < 0.25 else (randf_range(6, 30) if tank == 0 else randf_range(1570, 1594)))
	return {"x": x, "y": randf_range(0, 900) if anywhere else 910.0, "r": randf_range(3.0, 11.0), "s": randf_range(40.0, 120.0), "w": randf() * TAU}


func _tick_bubbles(delta: float) -> void:
	for i in _bubbles.size():
		var b: Dictionary = _bubbles[i]
		b["y"] = float(b["y"]) - float(b["s"]) * delta
		if float(b["y"]) < -20.0:
			_bubbles[i] = _new_bubble(false)


# ------------------------------------------------------------------ drawing helpers (static: the run summary reuses them)

## A chunky Goo Jar icon: glass, a lid, goo filled to `fill` (0..1).
static func draw_jar(ci: CanvasItem, c: Vector2, h: float, goo: Color = SLIME, fill: float = 0.75, tilt: float = 0.0, base: Transform2D = Transform2D.IDENTITY) -> void:
	var w := h * 0.78
	ci.draw_set_transform_matrix(base * Transform2D(tilt, c))
	var body := Rect2(-w * 0.5, -h * 0.38, w, h * 0.86)
	UI.draw_rr(ci, body.grow(4), Color(0.05, 0.04, 0.1), w * 0.24)
	UI.draw_rr(ci, body, Color(0.75, 0.95, 1.0, 0.35), w * 0.22)
	if fill > 0.0:
		var fh := body.size.y * clampf(fill, 0.0, 1.0)
		UI.draw_rr(ci, Rect2(body.position.x + 3, body.end.y - fh - 1, body.size.x - 6, fh - 2), goo, w * 0.18)
		ci.draw_circle(Vector2(-w * 0.15, body.end.y - fh * 0.45), h * 0.06, goo.lightened(0.5))
		ci.draw_circle(Vector2(w * 0.12, body.end.y - fh * 0.75), h * 0.04, goo.lightened(0.5))
	ci.draw_rect(Rect2(-w * 0.3, -h * 0.3, w * 0.12, h * 0.55), Color(1, 1, 1, 0.35))
	UI.draw_rr(ci, Rect2(-w * 0.42, -h * 0.55, w * 0.84, h * 0.2).grow(3), Color(0.05, 0.04, 0.1), 6)
	UI.draw_rr(ci, Rect2(-w * 0.42, -h * 0.55, w * 0.84, h * 0.2), Color("c44a2a"), 5)
	ci.draw_rect(Rect2(-w * 0.36, -h * 0.52, w * 0.72, h * 0.05), Color("ff8f5a"))
	ci.draw_set_transform_matrix(base)


static func wrap_lines(text: String, fs: int, width: float, f: Font = null) -> Array:
	var font := f if f != null else UI.font()
	var out: Array = []
	var cur := ""
	for w in text.split(" "):
		var tryl := w if cur == "" else cur + " " + w
		if font.get_string_size(tryl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width and cur != "":
			out.append(cur)
			cur = w
		else:
			cur = tryl
	if cur != "":
		out.append(cur)
	return out


static func slime_text(ci: CanvasItem, pos: Vector2, text: String, fs: int, width: float, tt: float, body: Color = SLIME) -> void:
	var f := UI.font_title()
	var total := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := pos.x + (width - total) * 0.5
	for i in text.length():
		var ch := text[i]
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p := Vector2(x, pos.y + sin(tt * 5.0 + i * 0.7) * fs * 0.05)
		ci.draw_string_outline(f, p + Vector2(0, fs * 0.07), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.22), Color(0, 0, 0, 0.45))
		ci.draw_string_outline(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.2), body.darkened(0.72))
		ci.draw_string(f, p + Vector2(-2, -3), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, body.lightened(0.55))
		ci.draw_string(f, p, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, body)
		x += w


## The lab backdrop: gradient wall, tile grid, shelves of glowing jars, pipes, two bubbling tanks.
static func draw_lab_bg(ci: CanvasItem, tt: float, bubbles: Array) -> void:
	var steps := 14
	for i in steps:
		var k := float(i) / float(steps - 1)
		ci.draw_rect(Rect2(0, DESIGN.y * i / steps, DESIGN.x, DESIGN.y / steps + 1), Color(0.07, 0.05, 0.16).lerp(Color(0.03, 0.14, 0.11), k))
	for gx in range(0, 1600, 80):
		ci.draw_line(Vector2(gx, 0), Vector2(gx, 900), Color(1, 1, 1, 0.025), 2)
	for gy in range(0, 900, 80):
		ci.draw_line(Vector2(0, gy), Vector2(1600, gy), Color(1, 1, 1, 0.025), 2)
	# pipes
	ci.draw_line(Vector2(0, 150), Vector2(1600, 150), Color(0.2, 0.26, 0.3), 14)
	ci.draw_line(Vector2(0, 150), Vector2(1600, 150), Color(0.34, 0.42, 0.46), 4)
	for px in [220, 700, 1180]:
		ci.draw_circle(Vector2(px, 150), 13, Color(0.42, 0.5, 0.52))
	# goo drips from the pipe
	for k in 6:
		var dx := 130.0 + k * 263.0
		var dl := fmod(tt * 40.0 + k * 37.0, 60.0)
		ci.draw_circle(Vector2(dx, 160 + dl), 5.0 - dl * 0.04, Color(SLIME, 0.55))
	# side tanks
	for side in [0, 1]:
		var x0 := -10.0 if side == 0 else 1562.0
		UI.draw_rr(ci, Rect2(x0, 180, 48, 700), Color(0.6, 1.0, 0.7, 0.12), 20)
		ci.draw_rect(Rect2(x0 + 4, 260 + sin(tt * 1.5 + side) * 6.0, 40, 610), Color(SLIME, 0.22))
	for b in bubbles:
		ci.draw_arc(Vector2(float(b["x"]) + sin(tt * 3.0 + float(b["w"])) * 4.0, float(b["y"])), float(b["r"]), 0, TAU, 12, Color(0.75, 1.0, 0.6, 0.35), 2.0)


# ------------------------------------------------------------------ draw

func _card_rect(c: int, r: int) -> Rect2:
	return Rect2(COL_X + c * (COL_W + 10.0), ROW_Y + (r - int(scroll[c])) * ROW_H, COL_W, ROW_H - 8.0)


func _draw() -> void:
	var vs := size
	var s := minf(vs.x / DESIGN.x, vs.y / DESIGN.y)
	var off := (vs - DESIGN * s) * 0.5
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.03, 0.05, 0.08))
	var sh := Vector2(sin(t * 70.0), cos(t * 53.0)) * 10.0 * _shake
	_xf = Transform2D(0.0, Vector2(s, s), 0.0, off + sh * s)
	draw_set_transform_matrix(_xf)
	draw_lab_bg(self, t, _bubbles)
	_reset_xf()
	_draw_parts()   # confetti behind the tiles, so it never covers their text (QA)
	slime_text(self, Vector2(0, 92), "THE SLOP LAB", 76, DESIGN.x, t)
	_reset_xf()
	_draw_jar_counter()
	_draw_tabs()
	match page:
		0:
			_draw_unlocks()
		1:
			_draw_feats()
		2:
			_draw_stats()
		HATS_PAGE:
			if ResourceLoader.exists("res://scripts/bs_hats.gd"):
				load("res://scripts/bs_hats.gd").lab_draw(self)
				_reset_xf()
	_draw_anim()
	var hint := "◀ ▶ ▲ ▼ browse     ✕ buy     ○ back" if (page == 0 or page == HATS_PAGE) and not on_tabs else "◀ ▶ page     ▼ unlocks     ○ back"
	UI.draw_text(self, UI.font(), Vector2(0, 888), hint, 26, Color(1, 1, 1, 0.7), 5, HORIZONTAL_ALIGNMENT_CENTER, DESIGN.x)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _reset_xf() -> void:
	draw_set_transform_matrix(_xf)


func _draw_jar_counter() -> void:
	var j := shown_jars()
	var c := Vector2(1352, 64)
	draw_jar(self, c, 74, SLIME, 0.55 + sin(t * 2.0) * 0.08, sin(t * 1.7) * 0.06, _xf)
	_reset_xf()
	UI.draw_text(self, UI.font_title(), Vector2(1392, 86), str(j), 52, GOLD, 10)
	UI.draw_text(self, UI.font(), Vector2(1394, 112), "GOO JARS", 22, Color(1, 1, 1, 0.75), 4)


func _draw_tabs() -> void:
	var x := 470.0
	for i in PAGES.size():
		var on := i == page
		var txt: String = PAGES[i]
		var w := UI.font_title().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 48.0
		var r := Rect2(x, 128, w, 46)
		UI.draw_rr(self, r, Color(SLIME_DK, 0.95) if on else Color(0, 0, 0, 0.45), 22)
		if on and on_tabs or on and page != 0:
			draw_rect(r.grow(3), Color(SLIME, 0.6 + sin(t * 8.0) * 0.3), false, 3)
		UI.draw_text(self, UI.font_title(), Vector2(x, 162), txt, 30, GOLD if on else Color(1, 1, 1, 0.7), 6, HORIZONTAL_ALIGNMENT_CENTER, w)
		x += w + 26.0
	var fd := Meta.feats_done().size()
	UI.draw_text(self, UI.font(), Vector2(36, 164), "FEATS %d/%d" % [fd, Feats.FEATS.size()], 24, Color(1, 1, 1, 0.75), 5)


func _draw_unlocks() -> void:
	for c in Unlocks.CATS.size():
		var cat := str(Unlocks.CATS[c][0])
		var cc: Color = Unlocks.CAT_COL[cat]
		var hx := COL_X + c * (COL_W + 10.0)
		UI.draw_rr(self, Rect2(hx, 190, COL_W, 36), Color(cc.darkened(0.55), 0.9), 12)
		var owned := 0
		var its := items_in(c)
		for it in its:
			if Meta.is_unlocked(str(it["id"])):
				owned += 1
		UI.draw_text(self, UI.font_title(), Vector2(hx, 217), "%s %d/%d" % [str(Unlocks.CATS[c][1]), owned, its.size()], 23, cc.lightened(0.3), 5, HORIZONTAL_ALIGNMENT_CENTER, COL_W)
		var sc := int(scroll[c])
		if sc > 0:
			UI.draw_text(self, UI.font(), Vector2(hx, 240), "▲", 20, Color(1, 1, 1, 0.6), 3, HORIZONTAL_ALIGNMENT_CENTER, COL_W)
		for r in range(sc, mini(its.size(), sc + ROWS_VIS)):
			_draw_card(c, r, its[r])
		if sc + ROWS_VIS < its.size():
			UI.draw_text(self, UI.font(), Vector2(hx, ROW_Y + ROWS_VIS * ROW_H + 6), "▼ %d more" % (its.size() - sc - ROWS_VIS), 20, Color(1, 1, 1, 0.6), 3, HORIZONTAL_ALIGNMENT_CENTER, COL_W)
	_draw_detail()
	_draw_teaser(Rect2(1110, 640, 460, 222))


func _draw_parts() -> void:
	for p in _parts:
		draw_set_transform_matrix(_xf * Transform2D(float(p["rot"]), p["p"]))
		var r := float(p["r"])
		draw_rect(Rect2(-r, -r * 0.5, r * 2.0, r), Color(p["c"], clampf(float(p["life"]) * 2.0, 0.0, 1.0)))
	_reset_xf()


## `text` cut to fit `w` px at size `fs` (with "…"), so tile text never runs off its tile.
## The biggest font size from fs down to min_fs at which text fits width w.
static func fit_fs(f: Font, text: String, fs: int, w: float, min_fs: int) -> int:
	var k := fs
	while k > min_fs and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, k).x > w:
		k -= 1
	return k


static func fit_text(text: String, fs: int, w: float) -> String:
	var f := UI.font()
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return text
	var s := text
	while s.length() > 1 and f.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		s = s.substr(0, s.length() - 1)
	return s.strip_edges() + "…"


func _draw_card(c: int, r: int, it: Dictionary) -> void:
	var id := str(it["id"])
	var st := Meta.state(id)
	var rect := _card_rect(c, r)
	var sel := c == col and r == row and not on_tabs
	var cc: Color = Unlocks.CAT_COL[str(it["cat"])]
	var bg := Color(0.1, 0.1, 0.16, 0.92)
	match st:
		"owned":
			bg = Color(cc.darkened(0.45), 0.95)
		"buyable":
			bg = Color(0.12, 0.2, 0.1, 0.95)
		"locked":
			bg = Color(0.06, 0.06, 0.09, 0.85)
	if sel:
		var bob := sin(t * 7.0) * 2.0
		rect = rect.grow(3.0 + bob * 0.5)
	UI.draw_rr(self, rect.grow(3), Color(0, 0, 0, 0.6), 14)
	UI.draw_rr(self, rect, bg, 12)
	if sel:
		draw_rect(rect.grow(3), GOLD, false, 5)   # a thick bright frame: reads on every tile colour
	var name_col := Color.WHITE if st != "locked" else Color(1, 1, 1, 0.38)
	var nm := str(it["name"])
	var fs := 22
	while fs > 18 and UI.font().get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rect.size.x - 20:
		fs -= 1
	UI.draw_text(self, UI.font(), rect.position + Vector2(10, 23), fit_text(nm, fs, rect.size.x - 20), fs, name_col, 4, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 16)
	var y2 := rect.position.y + 47
	match st:
		"owned":
			UI.draw_text(self, UI.font_title(), Vector2(rect.position.x + 10, y2), "✔ OWNED", 20, SLIME, 4)
		"buyable", "poor":
			var cost := int(it.get("cost", 0))
			draw_jar(self, Vector2(rect.position.x + 20, y2 - 6), 20, SLIME if st == "buyable" else Color(0.5, 0.5, 0.5), 0.7, 0.0, _xf)
			_reset_xf()
			UI.draw_text(self, UI.font_title(), Vector2(rect.position.x + 34, y2), str(cost), 22, GOLD if st == "buyable" else Color(1, 0.5, 0.5), 4)
			if st == "buyable" and not Meta.is_seen(id):
				UI.draw_text(self, UI.font_title(), Vector2(rect.end.x - 62, y2), "NEW!", 19, Color("ff4fb0").lerp(Color.WHITE, 0.5 + sin(t * 9.0) * 0.5), 4)
		"locked":
			_draw_lock(Vector2(rect.position.x + 18, y2 - 7), 9)
			var need: Dictionary = it.get("need", {})
			var why := "needs " + str(Unlocks.get_item(str((it.get("req", []) as Array)[0])).get("name", "?")) if not (it.get("req", []) as Array).is_empty() and not Meta.reqs_met(id) and _missing_req(it) != "" else ""
			if why == "" and not need.is_empty():
				why = Unlocks.need_text(need)
			UI.draw_text(self, UI.font(), Vector2(rect.position.x + 32, y2), fit_text(why, 17, rect.size.x - 40), 17, Color(1, 1, 1, 0.6), 3, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 38)


func _missing_req(it: Dictionary) -> String:
	for rq in it.get("req", []):
		if not Meta.is_unlocked(str(rq)):
			return str(rq)
	return ""


func _draw_lock(c: Vector2, r: float) -> void:
	draw_arc(c + Vector2(0, -r * 0.5), r * 0.62, PI, TAU, 10, Color(0.75, 0.75, 0.8), 3)
	UI.draw_rr(self, Rect2(c.x - r * 0.85, c.y - r * 0.5, r * 1.7, r * 1.3), Color(0.75, 0.75, 0.8), 3)


func _draw_detail() -> void:
	var id := current_id()
	var it := Unlocks.get_item(id)
	var r := Rect2(1110, 190, 460, 436)
	UI.draw_rr(self, r.grow(4), Color(0, 0, 0, 0.6), 22)
	UI.draw_rr(self, r, Color(0.08, 0.1, 0.18, 0.95), 20)
	if it.is_empty():
		return
	var cc: Color = Unlocks.CAT_COL[str(it["cat"])]
	UI.draw_rr(self, Rect2(r.position, Vector2(r.size.x, 10)), cc, 5)
	UI.draw_text(self, UI.font(), r.position + Vector2(22, 44), Unlocks.cat_label(str(it["cat"])) + "  ·  TIER " + str(int(it.get("tier", 1))), 22, cc.lightened(0.3), 4)
	var y := r.position.y + 90
	for ln in wrap_lines(str(it["name"]).to_upper(), 36, r.size.x - 44, UI.font_title()):
		UI.draw_text(self, UI.font_title(), Vector2(r.position.x + 22, y), ln, 36, Color.WHITE, 8)
		y += 40
	y += 6
	for ln in wrap_lines(str(it["blurb"]), 24, r.size.x - 44):
		UI.draw_text(self, UI.font(), Vector2(r.position.x + 22, y), ln, 24, Color(1, 1, 1, 0.9), 4)
		y += 30
	# snack pack contents (when UPGRADES' catalog is in)
	if str(it["cat"]) == "snack":
		var pm := Meta.pack_map()
		var sids: Array = pm.get(id, [])
		if not sids.is_empty():
			var S = Meta._snacks()
			var names: Array = []
			for sid in sids:
				var se = S.get_s(str(sid)) if S != null and S.has_method("get_s") else {}
				names.append(str(se.get("name", sid)) if se is Dictionary else str(sid))
			y += 6
			for ln in wrap_lines("Snacks: " + ", ".join(names), 21, r.size.x - 44):
				UI.draw_text(self, UI.font(), Vector2(r.position.x + 22, y), ln, 21, Color("ffcf8a"), 4)
				y += 26
	var st := Meta.state(id)
	var by := r.end.y - 34
	match st:
		"owned":
			UI.draw_text(self, UI.font_title(), Vector2(r.position.x, by), "✔ OWNED", 36, SLIME, 8, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"buyable":
			var pulse := 1.0 + sin(t * 6.0) * 0.04
			var br := Rect2(r.position.x + 60, by - 46, r.size.x - 120, 62)
			UI.draw_rr(self, br.grow(4.0 * pulse), Color(0, 0, 0, 0.6), 30)
			UI.draw_rr(self, br, Color(SLIME_DK.lerp(SLIME, 0.25 + sin(t * 6.0) * 0.1), 1.0), 28)
			UI.draw_text(self, UI.font_title(), Vector2(br.position.x, by - 2), "✕  BUY  %d" % int(it.get("cost", 0)), 34, GOLD, 8, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		"poor":
			UI.draw_text(self, UI.font_title(), Vector2(r.position.x, by - 6), "%d JARS" % int(it.get("cost", 0)), 32, Color(1, 0.55, 0.55), 8, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			UI.draw_text(self, UI.font(), Vector2(r.position.x, by + 20), "need %d more" % (int(it.get("cost", 0)) - Meta.jars()), 22, Color(1, 1, 1, 0.7), 4, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"locked":
			var lines: Array = []
			for rq in it.get("req", []):
				if not Meta.is_unlocked(str(rq)):
					lines.append("Own: " + str(Unlocks.get_item(str(rq)).get("name", rq)))
			var need: Dictionary = it.get("need", {})
			if not need.is_empty() and not Meta.needs_met(need):
				lines.append(Unlocks.need_text(need))
			var yy := by - 26.0 * (lines.size() - 1) - 8
			_draw_lock(Vector2(r.position.x + 36, yy - 30), 14)
			UI.draw_text(self, UI.font_title(), Vector2(r.position.x + 58, yy - 22), "LOCKED" if int(it.get("cost", 0)) > 0 else "GIFT (free when earned)", 22, Color(1, 1, 1, 0.6), 4)
			for ln in lines:
				UI.draw_text(self, UI.font(), Vector2(r.position.x + 30, yy + 6), "• " + str(ln), 22, Color("ffcf8a"), 4, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 50)
				yy += 26


## The TRUE FINALE teaser: a looming silhouette with many eyes until 3 clears.
func _draw_teaser(r: Rect2) -> void:
	var cl := Meta.clears()
	var open := Meta.true_finale_unlocked()
	UI.draw_rr(self, r.grow(4), Color(0, 0, 0, 0.7), 22)
	UI.draw_rr(self, r, Color(0.12, 0.02, 0.06, 0.96) if open else Color(0.03, 0.02, 0.05, 0.96), 20)
	var c := r.position + Vector2(110, 132)
	var pulse := 1.0 + sin(t * 2.2) * 0.05
	var body := Color(0.0, 0.0, 0.0) if not open else Color(0.25, 0.02, 0.12)
	# blobby silhouette with tendrils
	for k in 7:
		var a := -PI * 0.95 + k * PI * 0.32
		var tl := Vector2(cos(a), sin(a) * 0.55) * 86.0 * pulse
		draw_line(c, c + tl + Vector2(sin(t * 2.0 + k) * 6.0, 0), body.lightened(0.08), 16)
		draw_circle(c + tl, 10, body.lightened(0.08))
	draw_circle(c, 64 * pulse, body.lightened(0.1))
	draw_circle(c + Vector2(0, 30), 74 * pulse, body.lightened(0.1))
	draw_rect(Rect2(c.x - 74, c.y + 30, 148, 60), body.lightened(0.1))
	# eyes
	var eye := Color(1.0, 0.2, 0.35) if open else Color(0.75, 0.9, 0.2)
	var eyes := [Vector2(-26, -14), Vector2(24, -20), Vector2(0, 14), Vector2(-46, 22), Vector2(44, 18), Vector2(-14, -42), Vector2(20, 46)]
	for i in eyes.size():
		var blink := 0.15 if fmod(t * 0.9 + i * 0.37, 3.0) < 0.12 else 1.0
		var er := (9.0 if i < 3 else 6.0) * pulse
		draw_set_transform_matrix(_xf * Transform2D(0.0, Vector2(1.0, blink), 0.0, c + eyes[i]))
		draw_circle(Vector2.ZERO, er, Color(eye, 0.85 if open or cl > i % 3 else 0.35))
		draw_circle(Vector2(sin(t + i) * er * 0.3, 0), er * 0.4, Color(0, 0, 0))
	_reset_xf()
	var tx := r.position.x + 226
	if open:
		UI.draw_text(self, UI.font_title(), Vector2(tx, r.position.y + 42), "THE TRUE", 28, Color("ff4f7a"), 8)
		UI.draw_text(self, UI.font_title(), Vector2(tx, r.position.y + 72), "FINALE", 28, Color("ff4f7a"), 8)
		UI.draw_text(self, UI.font(), Vector2(tx, r.position.y + 102), "AWAITS...", 22, Color(1, 1, 1, 0.85), 5)
		UI.draw_text(self, UI.font(), Vector2(tx, r.position.y + 128), "Beat Mission 6", 20, Color(1, 1, 1, 0.65), 4)
		UI.draw_text(self, UI.font(), Vector2(tx, r.position.y + 148), "and keep going.", 20, Color(1, 1, 1, 0.65), 4)
	else:
		UI.draw_text(self, UI.font_title(), Vector2(tx, r.position.y + 62), "? ? ?", 44, Color(0.75, 0.9, 0.2, 0.8 + sin(t * 3.0) * 0.2), 8)
		UI.draw_text(self, UI.font(), Vector2(tx, r.position.y + 98), "Beat the game", 22, Color(1, 1, 1, 0.75), 4)
		UI.draw_text(self, UI.font(), Vector2(tx, r.position.y + 122), "3 times...", 22, Color(1, 1, 1, 0.75), 4)
	for i in 3:
		var pc := Vector2(tx + 16 + i * 44, r.position.y + 190)
		draw_circle(pc, 17, Color(0, 0, 0, 0.8))
		if i < cl:
			draw_circle(pc, 14, SLIME if not open else Color("ff4f7a"))
			UI.draw_text(self, UI.font_title(), pc + Vector2(-9, 8), "✔", 20, Color(0.05, 0.05, 0.05), 0)
		else:
			draw_arc(pc, 14, 0, TAU, 16, Color(1, 1, 1, 0.35), 2)
	UI.draw_text(self, UI.font(), Vector2(tx + 140, r.position.y + 197), "CLEARS %d" % cl, 20, Color(1, 1, 1, 0.7), 4)


func _draw_feats() -> void:
	var cols := 3
	var w := 500.0
	var h := 62.0
	for i in Feats.FEATS.size():
		var f: Dictionary = Feats.FEATS[i]
		var cx := 40.0 + (i % cols) * (w + 16.0)
		var cy := 196.0 + int(i / cols) * h
		var done := Meta.is_feat_done(str(f["id"]))
		var r := Rect2(cx, cy, w, h - 6)
		UI.draw_rr(self, r, Color(0.14, 0.24, 0.1, 0.95) if done else Color(0.06, 0.06, 0.1, 0.85), 12)
		var bc := r.position + Vector2(28, h * 0.45)
		draw_circle(bc, 19, Color(0, 0, 0, 0.7))
		if done:
			draw_circle(bc, 16, GOLD)
			UI.draw_text(self, UI.font_title(), bc + Vector2(-10, 9), "★", 22, Color("7a4a00"), 0)
		else:
			draw_arc(bc, 15, 0, TAU, 16, Color(1, 1, 1, 0.3), 2)
		UI.draw_text(self, UI.font_title(), r.position + Vector2(58, 25), str(f["name"]), 23, Color.WHITE if done else Color(1, 1, 1, 0.8), 4)
		var g := str(f.get("gift", ""))
		var reward := "+%d" % int(f["jars"]) + ("  +" + str(Unlocks.get_item(g).get("name", "")) if g != "" else "")
		UI.draw_text(self, UI.font_title(), Vector2(r.end.x - 312, r.position.y + 25), reward, 20, GOLD if not done else Color(GOLD, 0.6), 4, HORIZONTAL_ALIGNMENT_RIGHT, 300)
		var bfs := fit_fs(UI.font(), str(f["blurb"]), 19, w - 70, 15)
		UI.draw_text(self, UI.font(), r.position + Vector2(58, 48), str(f["blurb"]), bfs, Color(1, 1, 1, 0.75), 3, HORIZONTAL_ALIGNMENT_LEFT, w - 70)


func _draw_stats() -> void:
	var st := Meta.stats()
	var G = Feats._grotto()
	var friends := "%d/%d" % [G.found_count(), G.total()] if G != null else str(st.get("friends", 0))
	var tiles := [["RUNS", str(st.get("runs", 0))], ["GAME CLEARS", str(st.get("clears", 0))], ["MISSIONS CLEARED", str(st.get("missions", 0))],
		["FOES POPPED", str(st.get("kills", 0))], ["BOSSES POPPED", str(st.get("bosses", 0))], ["INTERNS RESCUED", str(st.get("rescues", 0))],
		["SPIN-OUTS", str(st.get("deaths", 0))], ["GROTTO FRIENDS", friends], ["BEST MISSION", str(st.get("best_mission", 0))],
		["JARS EARNED", str(st.get("jars_earned", 0))], ["JARS SPENT", str(st.get("jars_spent", 0))], ["UNLOCKS", "%d/%d" % [Meta.unlocked_ids().size(), Unlocks.ITEMS.size()]]]
	for i in tiles.size():
		var cx := 60.0 + (i % 4) * 376.0
		var cy := 200.0 + int(i / 4) * 150.0
		var r := Rect2(cx, cy, 350, 130)
		UI.draw_rr(self, r.grow(3), Color(0, 0, 0, 0.6), 18)
		UI.draw_rr(self, r, Color(0.08, 0.1, 0.18, 0.95), 16)
		UI.draw_text(self, UI.font_title(), Vector2(cx, cy + 74), str(tiles[i][1]), 54, GOLD, 10, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		UI.draw_text(self, UI.font(), Vector2(cx, cy + 110), str(tiles[i][0]), 23, Color(1, 1, 1, 0.8), 4, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var my := 690.0
	var sp := Meta.slop_plus_unlocked()
	var tf := Meta.true_finale_unlocked()
	UI.draw_rr(self, Rect2(60, my, 730, 150), Color(0.1, 0.2, 0.08, 0.95) if sp else Color(0.06, 0.06, 0.1, 0.9), 18)
	slime_text(self, Vector2(60, my + 64), "SLOP+", 50, 730, t, SLIME if sp else Color(0.5, 0.5, 0.55))
	_reset_xf()
	UI.draw_text(self, UI.font(), Vector2(60, my + 112), "UNLOCKED: toggle it at run start for elite foes + bonus jars" if sp else "Beat the game once to unlock the remix", 22, Color(1, 1, 1, 0.8), 4, HORIZONTAL_ALIGNMENT_CENTER, 730)
	UI.draw_rr(self, Rect2(810, my, 730, 150), Color(0.2, 0.03, 0.08, 0.95) if tf else Color(0.06, 0.06, 0.1, 0.9), 18)
	slime_text(self, Vector2(810, my + 64), "TRUE FINALE" if tf else "? ? ?", 50, 730, t, Color("ff4f7a") if tf else Color(0.5, 0.5, 0.55))
	_reset_xf()
	UI.draw_text(self, UI.font(), Vector2(810, my + 112), "Beat Mission 6 and the story continues..." if tf else "Beat the game 3 times  (%d/3)" % mini(Meta.clears(), 3), 22, Color(1, 1, 1, 0.8), 4, HORIZONTAL_ALIGNMENT_CENTER, 730)


## The goo pour: a big jar tips over the bought card, goo streams in, the card fills, UNLOCKED! slams.
func _draw_anim() -> void:
	if anim.is_empty():
		return
	var at := float(anim["t"])
	var r: Rect2 = anim["rect"]
	var jc := Vector2(r.get_center().x + 60, maxf(r.position.y - 150, 70.0))
	var tilt := clampf(at / 0.35, 0.0, 1.0) * -1.9
	var drop_in := clampf(at / 0.25, 0.0, 1.0)
	jc.y -= (1.0 - drop_in) * 300.0
	if at < 1.4:
		# stream
		if at > 0.3 and at < 1.2:
			var mouth := jc + Vector2(0, -66).rotated(tilt)
			var wob := sin(t * 30.0) * 4.0
			draw_line(mouth, Vector2(r.get_center().x + wob, r.position.y + 10), Color(SLIME, 0.95), 16)
			draw_line(mouth + Vector2(-3, 0), Vector2(r.get_center().x + wob - 3, r.position.y + 10), Color(SLIME.lightened(0.5), 0.8), 4)
			for k in 4:
				var dy := fmod(t * 600.0 + k * 40.0, 160.0)
				draw_circle(mouth.lerp(Vector2(r.get_center().x, r.position.y), dy / 160.0) + Vector2(sin(k + t * 20.0) * 8.0, 0), 6, SLIME)
		draw_jar(self, jc, 120, SLIME, clampf(1.0 - (at - 0.3) / 0.9, 0.05, 1.0), tilt, _xf)
		_reset_xf()
	# fill the card
	var fill := clampf((at - 0.35) / 0.8, 0.0, 1.0)
	if fill > 0.0:
		UI.draw_rr(self, Rect2(r.position.x, r.end.y - r.size.y * fill, r.size.x, r.size.y * fill), Color(SLIME, 0.75), 10)
	if at >= 1.15:
		var k := clampf((at - 1.15) / 0.25, 0.0, 1.0)
		var sc := 2.6 - 1.6 * k + (sin(k * PI) * 0.3 if k < 1.0 else 0.0)
		var c := Vector2(DESIGN.x * 0.5 - 200, 520)
		draw_set_transform_matrix(_xf * Transform2D(-0.08, Vector2(sc, sc), 0.0, c))
		var w := 560.0
		UI.draw_rr(self, Rect2(-w * 0.5, -70, w, 130), Color(0, 0, 0, 0.75), 24)
		UI.draw_rr(self, Rect2(-w * 0.5 + 8, -62, w - 16, 114), Color(SLIME_DK, 0.95), 20)
		UI.draw_text(self, UI.font_title(), Vector2(-w * 0.5, 10), "UNLOCKED!", 64, GOLD, 12, HORIZONTAL_ALIGNMENT_CENTER, w)
		UI.draw_text(self, UI.font(), Vector2(-w * 0.5, 44), str(Unlocks.get_item(str(anim["id"])).get("name", "")).to_upper(), 24, Color.WHITE, 5, HORIZONTAL_ALIGNMENT_CENTER, w)
		_reset_xf()
