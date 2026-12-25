extends RefCounted
## TRIVIA SURVIVAL ISLAND — Bold Tropical-Jackbox Art & UI Kit!
## Distinct hybrid visual identity between Mid-Century Tropical Postcard & Jackbox Party Pack:
## Rich saturated ocean/jungle/sunset colors, warm cream cardstock, bold comic ink outlines,
## crisp solid hard-offset Jackbox drop shadows, retro sunburst studio backdrops, and punchy display type!

# ---- Signature Tropical-Jackbox Palette (high contrast, bold & unmistakable!) ----
const INK := Color("191528")          # Deep crisp Jackbox comic ink
const INK_SOFT := Color("433a5e")     # Rich twilight plum for subtitles & metadata
const INK_FAINT := Color("6e648c")    # Subtle secondary caption ink

const PAPER := Color("fff8eb")        # Warm vintage cream cardstock
const PAPER_WARM := Color("ffedd0")   # Sun-baked warm parchment tint
const PAPER_ALT := Color("f3e5cc")    # Secondary warm tan cardstock
const BORDER_SOFT := Color("2b2342")  # Crisp dark plum-ink card border

const SKY_TOP := Color("152447")      # Deep midnight-studio teal-indigo
const SKY_MID := Color("1b5273")      # Rich tropical cerulean mid-tone
const SKY_LOW := Color("19828a")      # Vibrant lagoon turquoise base

const MINT := Color("2ec4b6")         # Electric Tiki Teal (Primary / Success)
const MINT_SOFT := Color("cef4ee")
const MINT_DEEP := Color("0a6159")

const PEACH := Color("ff784f")        # Bold Sunset Coral (Highlights / Actions)
const PEACH_SOFT := Color("ffe1d4")
const PEACH_DEEP := Color("a83014")

const BUTTER := Color("ffb703")       # Electric Game-Show Mango Gold (Active Turn / Focus!)
const BUTTER_SOFT := Color("fff0bf")
const BUTTER_DEEP := Color("8a5300")

const LAVENDER := Color("9b5de5")     # Punchy Jackbox Purple (Tags / Twists)
const LAVENDER_SOFT := Color("eadcff")
const LAVENDER_DEEP := Color("4a1c8c")

const PERIWINKLE := Color("3a86ff")   # Vivid Tropical Azure (Info / Weather)
const PERIWINKLE_SOFT := Color("d9e9ff")
const PERIWINKLE_DEEP := Color("15499e")

const ROSE := Color("ff4d6d")         # Hot Hibiscus Crimson (Danger / Alerts)
const ROSE_SOFT := Color("ffdae2")
const ROSE_DEEP := Color("9e1432")

const SAGE := Color("2d9d61")         # Saturated Jungle Leaf Green
const TERRACOTTA := Color("e0563c")   # Vintage Tropical Terracotta

static var _f_display: SystemFont
static var _f_ui: SystemFont
static var _f_body: SystemFont


## Punchy Jackbox-meets-vintage-poster heavy display font!
static func font_display() -> Font:
	if _f_display == null:
		_f_display = SystemFont.new()
		_f_display.font_names = PackedStringArray(["Trebuchet MS", "Arial Black", "Impact", "Georgia"])
		_f_display.font_weight = 900
	return _f_display


## Crisp bold geometric UI font for buttons, pills, and badges.
static func font_ui() -> Font:
	if _f_ui == null:
		_f_ui = SystemFont.new()
		_f_ui.font_names = PackedStringArray(["Segoe UI", "Trebuchet MS", "Arial"])
		_f_ui.font_weight = 800
	return _f_ui


## Clean high-legibility body font for trivia stems, answers, and descriptions.
static func font_body() -> Font:
	if _f_body == null:
		_f_body = SystemFont.new()
		_f_body.font_names = PackedStringArray(["Segoe UI", "Calibri", "Arial"])
		_f_body.font_weight = 600
	return _f_body


## Bold Jackbox cardstock panel with crisp dark ink border & solid hard-offset drop shadow!
static func card_style(bg: Color = PAPER, border: Color = INK, radius: int = 20, bw: int = 3, shadow_a: float = 0.22) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(maxi(bw, 2) if border.a > 0.01 else 0)
	sb.set_corner_radius_all(radius)
	if shadow_a > 0.01:
		sb.shadow_color = Color(INK.r, INK.g, INK.b, minf(0.88, shadow_a * 3.4))
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(5, 6)
	sb.anti_aliasing = true
	return sb


static func draw_card(ci: CanvasItem, r: Rect2, bg: Color = PAPER, border: Color = INK, radius: int = 20, bw: int = 3, shadow_a: float = 0.22) -> void:
	ci.draw_style_box(card_style(bg, border, radius, bw, shadow_a), r)


static func draw_pill(ci: CanvasItem, r: Rect2, bg: Color, border: Color = INK, bw: int = 3) -> void:
	var rad := int(minf(r.size.x, r.size.y) * 0.5)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border if border.a > 0.01 else INK
	sb.set_border_width_all(maxi(bw, 2) if border.a > 0.01 else 0)
	sb.set_corner_radius_all(rad)
	sb.shadow_color = Color(INK.r, INK.g, INK.b, 0.72)
	sb.shadow_size = 0
	sb.shadow_offset = Vector2(3, 4)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


## Bold readable typography with crisp Jackbox hard-shadow option!
static func draw_text(ci: CanvasItem, f: Font, pos: Vector2, text: String, fs: int, col: Color = INK, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, soft_shadow: bool = false) -> void:
	if soft_shadow:
		ci.draw_string(f, pos + Vector2(3, 3), text, align, width, fs, Color(INK.r, INK.g, INK.b, 0.65 * col.a))
	ci.draw_string(f, pos, text, align, width, fs, col)


static func draw_text_centered(ci: CanvasItem, f: Font, center: Vector2, text: String, fs: int, col: Color = INK, soft_shadow: bool = false) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc := f.get_ascent(fs)
	var pos := Vector2(center.x - w * 0.5, center.y + asc * 0.36)
	draw_text(ci, f, pos, text, fs, col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, soft_shadow)


static func fmt_int(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		if c > 0 and c % 3 == 0:
			out = "," + out
		out = s[i] + out
		c += 1
	return ("-" + out) if neg else out


static func wrap_text(s: String, f: Font, fs: int, max_w: float) -> PackedStringArray:
	var out := PackedStringArray()
	if s.strip_edges() == "":
		return out
	var cur := ""
	for word in s.split(" "):
		var cand := word if cur == "" else (cur + " " + word)
		if cur != "" and f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
			out.append(cur)
			cur = word
		else:
			cur = cand
	if cur != "":
		out.append(cur)
	return out


## Full-screen Tropical-Jackbox Studio Sunburst Backdrop (used in Menu, Lobby, Question Bank & Cutscenes!).
static func draw_pastel_backdrop(ci: CanvasItem, vp: Vector2, fit: Transform2D, t: float, soft_mode: bool = false) -> void:
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	# Rich 3-stop tropical twilight studio gradient (deep navy -> cerulean -> tiki teal)
	var bands := 14
	for i in bands:
		var k0 := float(i) / float(bands)
		var col := SKY_TOP.lerp(SKY_MID, k0 * 2.0) if k0 < 0.5 else SKY_MID.lerp(SKY_LOW, (k0 - 0.5) * 2.0)
		ci.draw_rect(Rect2(0.0, k0 * vp.y, vp.x, vp.y / float(bands) + 2.0), col, true)

	# Switch into 1600x900 design coordinates for bold retro Jackbox sunburst & tropical silhouettes
	ci.draw_set_transform_matrix(fit)
	var alpha_k := 0.50 if soft_mode else 1.0

	# Slow-rotating retro game-show sunburst rays emanating from behind the center horizon!
	var ray_c := Vector2(800.0, 440.0)
	var rays := 16
	for ri in rays:
		var a0 := float(ri) * TAU / float(rays) + t * 0.045
		var a1 := a0 + (TAU / float(rays)) * 0.45
		var tri := PackedVector2Array([
			ray_c,
			ray_c + Vector2(cos(a0), sin(a0)) * 1300.0,
			ray_c + Vector2(cos(a1), sin(a1)) * 1300.0,
		])
		ci.draw_colored_polygon(tri, Color(BUTTER.r, BUTTER.g, BUTTER.b, 0.075 * alpha_k))

	# Bold vintage poster sun & crisp graphic ring in upper-right sky
	var sun_c := Vector2(1410.0, 145.0)
	ci.draw_circle(sun_c, 132.0, Color(PEACH.r, PEACH.g, PEACH.b, 0.20 * alpha_k))
	ci.draw_circle(sun_c, 84.0, Color(BUTTER.r, BUTTER.g, BUTTER.b, 0.85 * alpha_k))
	ci.draw_arc(sun_c, 84.0, 0.0, TAU, 36, Color(INK.r, INK.g, INK.b, 0.55 * alpha_k), 3.0, true)

	# Bold graphic mid-century clouds
	for ci_k in 4:
		var cx := fposmod(float(ci_k) * 460.0 + t * (9.0 + float(ci_k) * 2.0), 1920.0) - 160.0
		var cy := 96.0 + float(ci_k % 2) * 70.0 + sin(t * 0.6 + float(ci_k)) * 5.0
		var c_col := Color(PAPER.r, PAPER.g, PAPER.b, 0.24 * alpha_k)
		ci.draw_colored_polygon(_ell(Vector2(cx, cy), 104.0, 22.0, 18), c_col)
		ci.draw_colored_polygon(_ell(Vector2(cx - 38.0, cy - 11.0), 50.0, 22.0, 14), c_col)
		ci.draw_colored_polygon(_ell(Vector2(cx + 36.0, cy - 13.0), 58.0, 24.0, 14), c_col)

	# Deep plum volcanic ridge silhouette (left horizon)
	var mtn_l := PackedVector2Array([
		Vector2(-120.0, 825.0), Vector2(60.0, 680.0), Vector2(215.0, 725.0),
		Vector2(390.0, 645.0), Vector2(575.0, 760.0), Vector2(700.0, 825.0),
	])
	ci.draw_colored_polygon(mtn_l, Color(INK.r, INK.g, INK.b, 0.34 * alpha_k))

	# Saturated tropical headland & tiki silhouette (right horizon)
	var isl_r := PackedVector2Array([
		Vector2(970.0, 825.0), Vector2(1135.0, 718.0), Vector2(1295.0, 688.0),
		Vector2(1470.0, 712.0), Vector2(1740.0, 825.0),
	])
	ci.draw_colored_polygon(isl_r, Color(MINT_DEEP.r, MINT_DEEP.g, MINT_DEEP.b, 0.55 * alpha_k))
	if not soft_mode:
		var lx := 1315.0
		var ly := 692.0
		ci.draw_rect(Rect2(lx - 11.0, ly - 36.0, 22.0, 38.0), Color(PAPER.r, PAPER.g, PAPER.b, 0.90), true)
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(lx - 17.0, ly - 34.0), Vector2(lx, ly - 56.0), Vector2(lx + 17.0, ly - 34.0),
		]), Color(PEACH.r, PEACH.g, PEACH.b, 0.95))
		var p_sway := sin(t * 1.5) * 6.0
		ci.draw_line(Vector2(lx + 42.0, ly + 2.0), Vector2(lx + 54.0 + p_sway * 0.5, ly - 50.0), Color(INK.r, INK.g, INK.b, 0.55), 5.5, true)
		for a_frond in [-2.6, -1.9, -1.1, -0.35]:
			var fd := Vector2.from_angle(float(a_frond)) * 30.0
			ci.draw_line(Vector2(lx + 54.0 + p_sway * 0.5, ly - 50.0), Vector2(lx + 54.0 + p_sway, ly - 50.0) + fd, Color(INK.r, INK.g, INK.b, 0.55), 4.5, true)

	# Bold rolling turquoise ocean waves along bottom!
	for wi in 3:
		var wy := 788.0 + float(wi) * 40.0
		var wcol := Color(MINT.r, MINT.g, MINT.b, (0.28 + float(wi) * 0.14) * alpha_k)
		if wi == 2:
			wcol = Color(INK.r, INK.g, INK.b, 0.36 * alpha_k)
		var pts := PackedVector2Array()
		pts.append(Vector2(-120.0, 960.0))
		for xi in 22:
			var x := -120.0 + float(xi) * 88.0
			var y := wy + sin(x * 0.008 + t * (1.2 - float(wi) * 0.25) + float(wi) * 1.7) * (10.0 - float(wi) * 2.0)
			pts.append(Vector2(x, y))
		pts.append(Vector2(1740.0, 960.0))
		ci.draw_colored_polygon(pts, wcol)

	# Punchy floating game-show confetti diamonds
	var conf_cols := [BUTTER, PEACH, MINT, ROSE, LAVENDER]
	for pi in 14:
		var px := fposmod(float(pi * 173) + t * (18.0 + float(pi % 4) * 6.0), 1720.0) - 60.0
		var py := fposmod(float(pi * 97) + t * (12.0 + float(pi % 3) * 4.0) + sin(t * 1.5 + float(pi)) * 16.0, 920.0) - 20.0
		var pc: Color = conf_cols[pi % conf_cols.size()]
		var pr := 5.0 + float(pi % 3) * 2.2
		var dm := PackedVector2Array([Vector2(px, py - pr), Vector2(px + pr, py), Vector2(px, py + pr), Vector2(px - pr, py)])
		ci.draw_colored_polygon(dm, Color(pc.r, pc.g, pc.b, 0.42 * alpha_k))


static func _ell(c: Vector2, rx: float, ry: float, n: int = 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in n:
		var a := TAU * float(k) / float(n)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
