extends RefCounted
## Shared UI look: palette, fonts, panels and button glyphs (static helpers).
## Usage: const UI := preload("res://scripts/ui_kit.gd")

const INK := Color(0.08, 0.05, 0.12)
const NAVY := Color(0.06, 0.08, 0.2, 0.93)
const NAVY_SOLID := Color(0.07, 0.09, 0.22)
const CREAM := Color("f4efe2")
const GOLD := Color("ffd23f")
const GOLD_SOFT := Color("fff3a0")
const SKY := Color("9ad7f5")
const SEA := Color("2f7fc8")
const DIM := Color(1, 1, 1, 0.55)
const RED := Color("ff3b5c")

static var _font: SystemFont
static var _font_reg: SystemFont
static var _font_title: SystemFont
static var _rr_sb: StyleBoxFlat
static var _backing_sb: StyleBoxFlat


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Segoe UI", "Segoe UI Symbol", "Arial"])
		_font.font_weight = 700
	return _font


static func font_regular() -> Font:
	if _font_reg == null:
		_font_reg = SystemFont.new()
		_font_reg.font_names = PackedStringArray(["Segoe UI", "Segoe UI Symbol", "Arial"])
		_font_reg.font_weight = 600
	return _font_reg


## Chunky display face for the wordmark and title cards.
static func font_title() -> Font:
	if _font_title == null:
		_font_title = SystemFont.new()
		_font_title.font_names = PackedStringArray(["Trebuchet MS", "Segoe UI Black", "Segoe UI", "Arial"])
		_font_title.font_weight = 800
	return _font_title


static func label(text: String, size: int, color: Color = Color.WHITE, outline: int = 8, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	var ls := LabelSettings.new()
	ls.font = f if f != null else font()
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = outline
	ls.outline_color = INK
	if outline >= 8:
		# TV pass: chunky drop shadow under big HUD text (reads on bright sky / sea)
		ls.shadow_size = maxi(outline / 2, 3)
		ls.shadow_color = Color(INK, 0.55)
		ls.shadow_offset = Vector2(0, 3)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func panel(bg: Color = NAVY, border: Color = CREAM, radius: int = 18, bw: int = 4, margin: int = 24) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.7
	sb.content_margin_bottom = margin * 0.7
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


static func anchor(c: Control, ax: float, ay: float, ox: float, oy: float, w: float, h: float) -> void:
	c.anchor_left = ax
	c.anchor_right = ax
	c.anchor_top = ay
	c.anchor_bottom = ay
	c.offset_left = ox
	c.offset_top = oy
	c.offset_right = ox + w
	c.offset_bottom = oy + h


static func play_ui(n: String) -> void:
	if Sfx.has_method("ui"):
		Sfx.call("ui", n)
		return
	match n:
		"move", "tick":
			Sfx.play("menu", 0.0, -2.0)
		"confirm", "open":
			Sfx.play("menu", 0.0, 2.0)
		"back", "close":
			Sfx.play("menu", 0.05, -4.0)
		"page":
			Sfx.play("menu", 0.0, 0.0)
		"error":
			Sfx.play("menu", 0.0, -8.0)
		_:
			Sfx.play("menu")


# ------------------------------------------------------------------ glyphs

## Button label for an action without the [brackets] Game.btn() adds.
static func glyph_text(action: String) -> String:
	var s: String = Game.btn(action)
	if s.begins_with("[") and s.ends_with("]"):
		s = s.substr(1, s.length() - 2)
	# HUD badges: "D-pad ↑ / R3" -> "D-pad ↑", "R / Middle Click" -> "R"
	if s.contains(" / "):
		s = s.split(" / ")[0]
	if s == "Touchpad/Share":
		s = "Touchpad"
	if s == "Left Click":
		s = "LMB"
	elif s == "Right Click":
		s = "RMB"
	return s


## Width a glyph will take when drawn at height `h`.
static func glyph_width(action: String, h: float) -> float:
	var t := glyph_text(action)
	if _is_round(t):
		return h
	var fs := int(h * 0.5)
	return maxf(h, font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + h * 0.5)


static func _is_round(t: String) -> bool:
	return t in ["✕", "○", "□", "△", "A", "B", "X", "Y", "Left stick", "Right stick", "D-pad ↑", "D-pad ↓", "D-pad ←", "D-pad →", "D-pad"]


## Draws a controller face button (PlayStation shapes / Xbox letters) or a
## keyboard keycap for `action`, left edge at `pos`, vertically centred.
## Returns the width used.
static func draw_glyph(ci: CanvasItem, action: String, pos: Vector2, h: float, alpha: float = 1.0) -> float:
	var t := glyph_text(action)
	var w := glyph_width(action, h)
	var c := pos + Vector2(w * 0.5, 0)
	var r := h * 0.5
	if t.begins_with("D-pad"):
		var arm := r * 0.36
		var ln := r * 0.95
		ci.draw_rect(Rect2(c - Vector2(arm + 2, ln + 2), Vector2(arm * 2 + 4, ln * 2 + 4)), Color(INK, alpha))
		ci.draw_rect(Rect2(c - Vector2(ln + 2, arm + 2), Vector2(ln * 2 + 4, arm * 2 + 4)), Color(INK, alpha))
		ci.draw_rect(Rect2(c - Vector2(arm, ln), Vector2(arm * 2, ln * 2)), Color(0.85, 0.85, 0.9, alpha))
		ci.draw_rect(Rect2(c - Vector2(ln, arm), Vector2(ln * 2, arm * 2)), Color(0.85, 0.85, 0.9, alpha))
		var hi := Color(GOLD, alpha)
		if t.ends_with("↑"):
			ci.draw_rect(Rect2(c - Vector2(arm, ln), Vector2(arm * 2, ln - arm)), hi)
		elif t.ends_with("↓"):
			ci.draw_rect(Rect2(c + Vector2(-arm, arm), Vector2(arm * 2, ln - arm)), hi)
		elif t.ends_with("←"):
			ci.draw_rect(Rect2(c - Vector2(ln, arm), Vector2(ln - arm, arm * 2)), hi)
		elif t.ends_with("→"):
			ci.draw_rect(Rect2(c + Vector2(arm, -arm), Vector2(ln - arm, arm * 2)), hi)
		return w
	if t.ends_with(" stick"):
		ci.draw_circle(c, r + 2.0, Color(INK, alpha))
		ci.draw_circle(c, r, Color(0.3, 0.32, 0.42, alpha))
		ci.draw_circle(c, r * 0.62, Color(0.18, 0.19, 0.27, alpha))
		var fs3 := int(h * 0.46)
		var lt := t.substr(0, 1)
		var f3 := font()
		var sz3 := f3.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3)
		ci.draw_string(f3, c + Vector2(-sz3.x * 0.5, f3.get_ascent(fs3) * 0.5 - fs3 * 0.1), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs3, Color(1, 1, 1, alpha))
		return w
	if _is_round(t):
		ci.draw_circle(c, r + 2.0, Color(INK, alpha))
		ci.draw_circle(c, r, Color(0.16, 0.17, 0.26, alpha))
		var col := Color.WHITE
		match t:
			"✕", "A":
				col = Color("7fb2ff") if t == "✕" else Color("6fd36f")
			"○", "B":
				col = Color("ff6b6b")
			"□", "X":
				col = Color("f08ee8") if t == "□" else Color("6fa8ff")
			"△", "Y":
				col = Color("5fe0c0") if t == "△" else Color("ffd23f")
		col.a = alpha
		var k := r * 0.42
		match t:
			"✕":
				ci.draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, maxf(2.0, h * 0.09), true)
				ci.draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, maxf(2.0, h * 0.09), true)
			"○":
				ci.draw_arc(c, k * 1.05, 0, TAU, 24, col, maxf(2.0, h * 0.08), true)
			"□":
				ci.draw_rect(Rect2(c - Vector2(k, k) * 0.9, Vector2(k, k) * 1.8), col, false, maxf(2.0, h * 0.08))
			"△":
				var pts := PackedVector2Array([c + Vector2(0, -k * 1.1), c + Vector2(k * 1.05, k * 0.75), c + Vector2(-k * 1.05, k * 0.75), c + Vector2(0, -k * 1.1)])
				ci.draw_polyline(pts, col, maxf(2.0, h * 0.08), true)
			_:
				var fs := int(h * 0.58)
				var f := font()
				var sz := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
				ci.draw_string(f, c + Vector2(-sz.x * 0.5, f.get_ascent(fs) * 0.5 - fs * 0.08), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		return w
	# keycap / long pad label
	var rect := Rect2(pos + Vector2(0, -r), Vector2(w, h))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.92, 0.86, alpha)
	sb.border_color = Color(INK, alpha)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 5
	sb.set_corner_radius_all(int(h * 0.22))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, rect)
	var fs2 := int(h * 0.46)
	var f2 := font()
	var sz2 := f2.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2)
	ci.draw_string(f2, Vector2(c.x - sz2.x * 0.5, pos.y + f2.get_ascent(fs2) * 0.5 - fs2 * 0.12 - 1.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(INK, alpha))
	return w


## Text with an ink outline.
static func draw_text(ci: CanvasItem, f: Font, pos: Vector2, text: String, fs: int, col: Color, outline: int = 6, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	if outline >= 8:
		# TV pass: drop shadow under big outlined text
		ci.draw_string_outline(f, pos + Vector2(0, 3), text, align, width, fs, outline, Color(INK, col.a * 0.5))
	if outline > 0:
		ci.draw_string_outline(f, pos, text, align, width, fs, outline, Color(INK, col.a))
	ci.draw_string(f, pos, text, align, width, fs, col)


## Faceted red ruby (the currency icon; distinct from the teal Health Gems).
static func draw_ruby(ci: CanvasItem, c: Vector2, r: float, alpha: float = 1.0) -> void:
	var o := r + 3.0
	var outer := PackedVector2Array([c + Vector2(-o * 0.5, -o * 0.62), c + Vector2(o * 0.5, -o * 0.62), c + Vector2(o * 0.95, -o * 0.18), c + Vector2(0, o), c + Vector2(-o * 0.95, -o * 0.18)])
	ci.draw_colored_polygon(outer, Color(INK, alpha))
	var tl := c + Vector2(-r * 0.5, -r * 0.62)
	var tr := c + Vector2(r * 0.5, -r * 0.62)
	var rs := c + Vector2(r * 0.95, -r * 0.18)
	var ls := c + Vector2(-r * 0.95, -r * 0.18)
	var bt := c + Vector2(0, r)
	var gl := c + Vector2(-r * 0.32, -r * 0.18)
	var gr := c + Vector2(r * 0.32, -r * 0.18)
	ci.draw_colored_polygon(PackedVector2Array([tl, tr, rs, bt, ls]), Color(Color("e0304a"), alpha))
	ci.draw_colored_polygon(PackedVector2Array([tl, tr, gr, gl]), Color(Color("ff8a9a"), alpha))         # table
	ci.draw_colored_polygon(PackedVector2Array([tl, gl, ls]), Color(Color("ff5a70"), alpha))
	ci.draw_colored_polygon(PackedVector2Array([gr, rs, bt]), Color(Color("a81830"), alpha))
	ci.draw_colored_polygon(PackedVector2Array([gl, gr, bt]), Color(Color("c8203a"), alpha))
	ci.draw_circle(c + Vector2(-r * 0.22, -r * 0.42), r * 0.1, Color(1, 1, 1, 0.85 * alpha))
	# a thin gold setting so it never reads as a Health Gem
	var rim := PackedVector2Array([tl, tr, rs, bt, ls, tl])
	ci.draw_polyline(rim, Color(Color("ffd23f"), alpha), maxf(1.5, r * 0.09), true)


## Rounded 4-point gem (health gem silhouette).
static func gem_points(c: Vector2, h: float) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.78, 0), c + Vector2(0, h), c + Vector2(-h * 0.78, 0)])


## Chunky little vector icon for an inventory item, centred at `c`, radius `r`.
static func draw_item_icon(ci: CanvasItem, id: String, c: Vector2, r: float, alpha: float = 1.0) -> void:
	var ink := Color(INK, alpha)
	var w := maxf(2.0, r * 0.14)
	match id:
		"sword":
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.6), c + Vector2(r * 0.6, -r * 0.6), ink, w * 2.6, true)
			ci.draw_line(c + Vector2(-r * 0.5, r * 0.5), c + Vector2(r * 0.6, -r * 0.6), Color(Color("c8a877"), alpha), w * 1.4, true)
			ci.draw_line(c + Vector2(-r * 0.55, r * 0.15), c + Vector2(-r * 0.15, r * 0.55), ink, w * 2.2, true)
		"bow":
			ci.draw_arc(c + Vector2(r * 0.25, 0), r * 0.75, PI * 0.6, PI * 1.4, 16, ink, w * 2.6, true)
			ci.draw_arc(c + Vector2(r * 0.25, 0), r * 0.75, PI * 0.6, PI * 1.4, 16, Color(Color("b5793a"), alpha), w * 1.4, true)
			ci.draw_line(c + Vector2(-r * 0.12, -r * 0.7), c + Vector2(-r * 0.12, r * 0.7), Color(1, 1, 1, alpha), 2.0, true)
		"telescope":
			ci.draw_line(c + Vector2(-r * 0.7, r * 0.4), c + Vector2(r * 0.7, -r * 0.4), ink, r * 0.62, true)
			ci.draw_line(c + Vector2(-r * 0.6, r * 0.34), c + Vector2(r * 0.1, -r * 0.06), Color(Color("c8843a"), alpha), r * 0.36, true)
			ci.draw_line(c + Vector2(r * 0.1, -r * 0.06), c + Vector2(r * 0.62, -r * 0.36), Color(Color("ffd23f"), alpha), r * 0.48, true)
		"pebble":
			ci.draw_circle(c, r * 0.62, ink)
			ci.draw_circle(c, r * 0.52, Color(Color("a7a2b0"), alpha))
			ci.draw_circle(c + Vector2(-r * 0.18, -r * 0.18), r * 0.16, Color(1, 1, 1, 0.6 * alpha))
		"receipt":
			ci.draw_rect(Rect2(c - Vector2(r * 0.45, r * 0.65), Vector2(r * 0.9, r * 1.3)), Color(Color("fbf6ea"), alpha))
			ci.draw_rect(Rect2(c - Vector2(r * 0.45, r * 0.65), Vector2(r * 0.9, r * 1.3)), ink, false, 2.0)
			for i in 3:
				ci.draw_line(c + Vector2(-r * 0.28, -r * 0.3 + i * r * 0.3), c + Vector2(r * 0.28, -r * 0.3 + i * r * 0.3), ink, 2.0)
		"portrait":
			ci.draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.7), Vector2(r * 1.2, r * 1.4)), Color(Color("c8843a"), alpha))
			ci.draw_rect(Rect2(c - Vector2(r * 0.42, r * 0.52), Vector2(r * 0.84, r * 1.04)), Color(Color("9ad7f5"), alpha))
			ci.draw_circle(c + Vector2(0, -r * 0.1), r * 0.22, Color(Color("f5d0b0"), alpha))
			ci.draw_rect(Rect2(c - Vector2(r * 0.6, r * 0.7), Vector2(r * 1.2, r * 1.4)), ink, false, 2.0)
		"grapple":
			ci.draw_circle(c + Vector2(-r * 0.15, r * 0.15), r * 0.42, ink)
			ci.draw_circle(c + Vector2(-r * 0.15, r * 0.15), r * 0.32, Color(Color("8d96a8"), alpha))
			for k in [-0.5, 0.0, 0.5]:
				var d := Vector2(cos(-PI * 0.25 + k), sin(-PI * 0.25 + k))
				ci.draw_line(c + d * r * 0.2, c + d * r * 0.85, ink, w * 2.2, true)
				ci.draw_line(c + d * r * 0.2, c + d * r * 0.8, Color(Color("d8dde8"), alpha), w, true)
		"squall":
			var pts := PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.1), c + Vector2(-r * 0.3, -r * 0.4), c + Vector2(0, 0), c + Vector2(r * 0.3, -r * 0.4), c + Vector2(r * 0.8, -r * 0.1)])
			ci.draw_polyline(pts, ink, w * 3.0, true)
			ci.draw_polyline(pts, Color(1, 1, 1, alpha), w * 1.5, true)
			ci.draw_circle(c + Vector2(0, r * 0.1), r * 0.12, Color(Color("ffb02e"), alpha))
		"bombs":
			ci.draw_circle(c + Vector2(0, r * 0.12), r * 0.56, ink)
			ci.draw_circle(c + Vector2(0, r * 0.12), r * 0.48, Color(Color("2d3a6a"), alpha))
			ci.draw_circle(c + Vector2(-r * 0.16, -r * 0.04), r * 0.13, Color(1, 1, 1, 0.5 * alpha))
			ci.draw_line(c + Vector2(r * 0.2, -r * 0.35), c + Vector2(r * 0.45, -r * 0.7), ink, w * 1.5)
			ci.draw_circle(c + Vector2(r * 0.48, -r * 0.74), r * 0.13, Color(Color("ffb02e"), alpha))
		"compass":
			ci.draw_circle(c, r * 0.7, ink)
			ci.draw_circle(c, r * 0.6, Color(Color("e9d9ae"), alpha))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.5), c + Vector2(r * 0.13, 0), c + Vector2(-r * 0.13, 0)]), Color(Color("e0453a"), alpha))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, r * 0.5), c + Vector2(r * 0.13, 0), c + Vector2(-r * 0.13, 0)]), Color(Color("3a4a6a"), alpha))
		"spout":
			draw_rr(ci, Rect2(c - Vector2(r * 0.45, r * 0.6), Vector2(r * 0.9, r * 1.2)), Color(INK, alpha), r * 0.25)
			draw_rr(ci, Rect2(c - Vector2(r * 0.36, r * 0.5), Vector2(r * 0.72, r * 1.0)), Color(Color("3fb8b0"), alpha), r * 0.2)
			ci.draw_rect(Rect2(c + Vector2(-r * 0.2, -r * 0.1), Vector2(r * 0.4, r * 0.45)), Color(Color("5fd3ff"), alpha))
			ci.draw_line(c + Vector2(r * 0.36, -r * 0.3), c + Vector2(r * 0.7, -r * 0.6), Color(Color("d9a84a"), alpha), w * 1.6)
		"icerod":
			ci.draw_line(c + Vector2(-r * 0.55, r * 0.6), c + Vector2(r * 0.25, -r * 0.2), ink, w * 2.6, true)
			ci.draw_line(c + Vector2(-r * 0.55, r * 0.6), c + Vector2(r * 0.25, -r * 0.2), Color(Color("7a8ab8"), alpha), w * 1.3, true)
			var g := gem_points(c + Vector2(r * 0.38, -r * 0.36), r * 0.36)
			ci.draw_colored_polygon(g, Color(Color("aef3ff"), alpha))
			g.append(g[0])
			ci.draw_polyline(g, ink, 2.0, true)
		"tidelantern":
			# a brass lantern with a little moon inside (dungeon_orrery.gd)
			ci.draw_line(c + Vector2(0, -r * 0.75), c + Vector2(0, -r * 0.5), ink, w * 1.4, true)
			ci.draw_arc(c + Vector2(0, -r * 0.78), r * 0.16, PI, TAU, 8, ink, w, true)
			draw_rr(ci, Rect2(c - Vector2(r * 0.42, r * 0.52), Vector2(r * 0.84, r * 1.12)), Color(INK, alpha), r * 0.18)
			draw_rr(ci, Rect2(c - Vector2(r * 0.33, r * 0.42), Vector2(r * 0.66, r * 0.92)), Color(Color("d9a84a"), alpha), r * 0.14)
			ci.draw_circle(c + Vector2(0, r * 0.04), r * 0.26, Color(Color("cfe6ff"), alpha))
			ci.draw_circle(c + Vector2(r * 0.1, -r * 0.02), r * 0.2, Color(Color("d9a84a"), alpha))
		"ship", "ship_cannon", "ship_harpoon", "ship_broadside", "ship_sails", "ship_hull", "ship_lantern", "ship_nest", "ship_horn":
			# a tiny sailboat (ship upgrades, naval yard)
			var hull := PackedVector2Array([c + Vector2(-r * 0.75, r * 0.2), c + Vector2(r * 0.75, r * 0.2), c + Vector2(r * 0.45, r * 0.6), c + Vector2(-r * 0.45, r * 0.6)])
			ci.draw_colored_polygon(hull, Color(Color("c4443a"), alpha))
			hull.append(hull[0])
			ci.draw_polyline(hull, ink, 2.0, true)
			ci.draw_line(c + Vector2(0, r * 0.2), c + Vector2(0, -r * 0.75), ink, w * 1.2, true)
			var sl := PackedVector2Array([c + Vector2(r * 0.06, -r * 0.7), c + Vector2(r * 0.6, r * 0.05), c + Vector2(r * 0.06, r * 0.05)])
			ci.draw_colored_polygon(sl, Color(Color("f4efe2"), alpha))
			sl.append(sl[0])
			ci.draw_polyline(sl, ink, 2.0, true)
		_:
			var g2 := gem_points(c, r * 0.6)
			ci.draw_colored_polygon(g2, Color(GOLD, alpha))
			g2.append(g2[0])
			ci.draw_polyline(g2, ink, 2.0, true)


## TV pass: the solid, high-contrast pill behind HUD messages and hint rows.
static func draw_backing(ci: CanvasItem, r: Rect2) -> void:
	if _backing_sb == null:
		_backing_sb = StyleBoxFlat.new()
		_backing_sb.bg_color = Color(0.05, 0.06, 0.17, 0.86)
		_backing_sb.border_color = Color(INK, 0.95)
		_backing_sb.set_border_width_all(4)
		_backing_sb.anti_aliasing = true
	_backing_sb.set_corner_radius_all(int(minf(r.size.y * 0.5, 30.0)))
	ci.draw_style_box(_backing_sb, r)


static func draw_rr(ci: CanvasItem, r: Rect2, col: Color, rad: float) -> void:
	if _rr_sb == null:
		_rr_sb = StyleBoxFlat.new()
		_rr_sb.anti_aliasing = true
	_rr_sb.bg_color = col
	_rr_sb.set_corner_radius_all(int(rad))
	ci.draw_style_box(_rr_sb, r)
